class_name AIController
extends RefCounted

## Tactical AI controller for "赤牙" (docs/05_AI_DESIGN.md).
## Strictly fair: shares CombatCommand, stamina, ammo, recovery, and wall-occluded perception.
## Uses finite reaction delay (0.25-0.40s), memory decay, hearing noise, utility scoring, and A* nav.

var profile: AIProfile
var nav_graph: ArenaNavGraph = ArenaNavGraph.new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

# Perception memory
var enemy_visible: bool = false
var last_seen_pos: Vector2 = Vector2.ZERO
var last_seen_vel: Vector2 = Vector2.ZERO
var last_seen_tick: int = -10000
var heard_pos: Vector2 = Vector2.ZERO
var heard_tick: int = -10000

# Observed projectile threats: attack_id -> { "first_seen_tick": int, "react_tick": int, "pos": Vector2, "dir": Vector2, "speed": float }
var observed_threats: Dictionary = {}

# Observed melee threat reaction timestamp
var melee_threat_seen_tick: int = -10000
var melee_threat_react_tick: int = -10000

# Decision & behavior state
var current_behavior: StringName = &"search"
var target_source: StringName = &"patrol"
var last_perception_tick: int = -10000
var last_decision_tick: int = -10000
var last_engagement_tick: int = 0
var desired_aim: Vector2 = Vector2(0.0, 1.0)
var desired_aim_distance: float = 6.0
var desired_curve_dir: CombatTypes.CurveDirection = CombatTypes.CurveDirection.RIGHT
var pending_melee: bool = false
var pending_throw: bool = false
var pending_dodge: bool = false
var pending_dodge_dir: Vector2 = Vector2.ZERO
var guard_hold_until_tick: int = -1
var guard_aim_dir: Vector2 = Vector2(0.0, 1.0)
var _wire_anchor_seen_tick: int = -10000
var _ai_charge_plan: bool = false
var _ai_charge_bait_ticks: int = 0
var _ai_wire_grapple_plan: bool = false
var pending_combo_dash: bool = false
var pending_combo_dash_dir: Vector2 = Vector2.ZERO
var pending_weapon_slot: int = -1
var _last_weapon_switch_tick: int = -10000

# Navigation state
var nav_path: Array[Vector2] = []
var nav_goal: Vector2 = Vector2.ZERO
var patrol_index: int = 0
var stuck_check_tick: int = 0
var stuck_best_dist: float = 1e9

# Debug telemetry (visible only when F3 debug overlay enabled)
var debug_info: Dictionary = {}
var _tracked_enemy_id: int = -1
var _cached_hostile_target: NinjaController = null
var _last_hostile_select_tick: int = -10000

func setup(p_profile: AIProfile, arena: ArenaGeometry, seed_val: int = 4242) -> void:
	profile = p_profile if p_profile != null else AIProfile.new()
	nav_graph = ArenaNavGraph.get_shared_for_arena(arena, 0.48)
	rng.seed = seed_val
	reset_for_round(0)

func reset_for_round(current_tick: int = 0, seed_override: int = -1) -> void:
	if seed_override >= 0:
		rng.seed = seed_override
	enemy_visible = false
	last_seen_pos = Vector2.ZERO
	last_seen_vel = Vector2.ZERO
	last_seen_tick = -10000
	heard_pos = Vector2.ZERO
	heard_tick = -10000
	observed_threats.clear()
	melee_threat_seen_tick = -10000
	melee_threat_react_tick = -10000
	current_behavior = &"search"
	target_source = &"patrol"
	last_perception_tick = current_tick - 100
	last_decision_tick = current_tick - 100
	last_engagement_tick = current_tick
	pending_melee = false
	pending_throw = false
	pending_dodge = false
	pending_combo_dash = false
	pending_combo_dash_dir = Vector2.ZERO
	pending_weapon_slot = -1
	_last_weapon_switch_tick = current_tick - 120
	guard_hold_until_tick = -1
	_ai_charge_plan = false
	_ai_charge_bait_ticks = 0
	_ai_wire_grapple_plan = false
	nav_path.clear()
	nav_goal = Vector2.ZERO
	patrol_index = rng.randi() % maxi(1, nav_graph.patrol_points.size())
	stuck_check_tick = current_tick
	stuck_best_dist = 1e9
	_tracked_enemy_id = -1
	_cached_hostile_target = null
	_last_hostile_select_tick = current_tick - 100
	debug_info.clear()

## Multi-actor & FFA entry point: fairly selects the best hostile target (respecting walls & team splitting)
## and delegates to the exact same 60Hz CombatCommand pipeline as 1v1!
func compute_command_multi(
	me: NinjaController,
	match_ctrl: MatchController
) -> CombatCommand:
	var tick: int = match_ctrl.sim_tick
	var p_ticks: int = profile.get_perception_ticks()
	var need_reselect: bool = (
		_cached_hostile_target == null
		or not _cached_hostile_target.is_alive()
		or (tick - _last_hostile_select_tick) >= p_ticks
		or (_last_hostile_select_tick < 0 and (tick + me.actor_id) % maxi(1, p_ticks) == 0)
	)
	if need_reselect and me.is_alive() and match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE:
		_cached_hostile_target = _select_best_hostile(me, match_ctrl)
		# Stagger subsequent target sweeps across actors so 20 AIs never spike on the same tick!
		_last_hostile_select_tick = tick - (me.actor_id % maxi(1, p_ticks)) if _last_hostile_select_tick < 0 else tick
	var target: NinjaController = _cached_hostile_target
	var cmd: CombatCommand = compute_command(me, target, match_ctrl)
	if not me.is_alive() or match_ctrl.phase != CombatTypes.MatchPhase.ACTIVE:
		return cmd
	# Gentle teammate spacing so AI allies don't clump on top of the player or block doorways
	if me.team_id > 0 and cmd.move.length_squared() > 0.01 and not cmd.dodge_pressed:
		var repel := Vector2.ZERO
		for other: NinjaController in match_ctrl.actors:
			if other == null or other.actor_id == me.actor_id or not other.is_alive():
				continue
			if other.team_id == me.team_id:
				var diff: Vector2 = me.pos - other.pos
				var d: float = diff.length()
				if d > 0.01 and d < 1.65:
					repel += (diff / d) * ((1.65 - d) / 1.65) * 0.65
		if repel.length_squared() > 0.001:
			cmd.move = (cmd.move + repel).normalized()
	# Friendly-fire safety discipline: when FF is enabled, hold shot if an ally stands right in the line of fire!
	if match_ctrl.friendly_fire_enabled and me.team_id > 0 and (cmd.throw_pressed or cmd.throw_released):
		if _is_ally_in_fire_line(me, cmd.aim, minf(cmd.aim_distance, 10.0), match_ctrl):
			cmd.throw_pressed = false
			cmd.throw_released = false
			cmd.throw_held = false
	return cmd

func _is_ally_in_fire_line(me: NinjaController, aim_dir: Vector2, max_d: float, match_ctrl: MatchController) -> bool:
	var dir_n: Vector2 = aim_dir.normalized()
	if dir_n.length_squared() < 0.01:
		return false
	for other: NinjaController in match_ctrl.actors:
		if other == null or other.actor_id == me.actor_id or not other.is_alive():
			continue
		if other.team_id != me.team_id:
			continue
		var rel: Vector2 = other.pos - me.pos
		var along: float = rel.dot(dir_n)
		if along > 0.25 and along < max_d:
			var perp: float = absf(rel.dot(Vector2(-dir_n.y, dir_n.x)))
			if perp < 0.62:
				return true
	return false

func _select_best_hostile(me: NinjaController, match_ctrl: MatchController) -> NinjaController:
	var arena: ArenaGeometry = match_ctrl.arena
	var best: NinjaController = null
	var best_score: float = -1e12
	var allies: Array[NinjaController] = []
	for a: NinjaController in match_ctrl.actors:
		if a != null and a.actor_id != me.actor_id and a.is_alive() and me.team_id > 0 and a.team_id == me.team_id:
			allies.append(a)

	for cand: NinjaController in match_ctrl.actors:
		if cand == null or cand.actor_id == me.actor_id or not cand.is_alive():
			continue
		if me.team_id > 0 and cand.team_id == me.team_id:
			continue
		var d: float = me.pos.distance_to(cand.pos)
		var sc: float = -d * 1.25
		# Fair LOS check: prefer enemies we or our teammates can actually see!
		var vis: bool = false
		if match_ctrl.vision_sys != null and match_ctrl.vision_sys.enabled:
			var my_party: int = match_ctrl.get_actor_party_id(me)
			vis = match_ctrl.vision_sys.can_party_see_actor(my_party, cand, match_ctrl.actors, arena, match_ctrl.proj_sys, match_ctrl.is_ffa_mode, match_ctrl.sim_tick)
		else:
			vis = (
				d <= profile.vision_range
				and not arena.is_segment_blocked(me.pos, cand.pos, 0.05)
			)
		if vis:
			sc += 7.5
		if cand.actor_id == _tracked_enemy_id:
			sc += 1.6 # Slight target hysteresis prevents rapid jittering
		# Team pincer split: if a teammate (especially human player) is much closer to this target,
		# mildly prefer flanking a different hostile unless this one threatens us closely (< 4.5m)!
		if not allies.is_empty() and d > 4.5:
			for al: NinjaController in allies:
				var d_al: float = al.pos.distance_to(cand.pos)
				if d_al < d - 1.5:
					sc -= 3.2 if not al.is_ai else 1.8
		if sc > best_score:
			best_score = sc
			best = cand

	if best != null:
		_tracked_enemy_id = best.actor_id
	return best

## Fair multi-weapon tactical slot selector (uses only AI's own ammo & perceived enemy state, never cheats).
func _choose_best_weapon_slot(me: NinjaController, _enemy: NinjaController, arena: ArenaGeometry, tick: int) -> int:
	if me == null or me.weapon_slots.size() <= 1:
		return -1
	if me.is_charging or me.state == CombatTypes.ActionState.STAGGER or me.state == CombatTypes.ActionState.DEAD:
		return -1

	var cur_idx: int = me.active_weapon_slot
	var cur_ammo: int = me.get_slot_ammo(cur_idx)
	var forced_empty_switch: bool = (cur_ammo <= 0)
	if not forced_empty_switch and (tick - _last_weapon_switch_tick) < 60:
		return -1

	var has_recent_target: bool = enemy_visible or ((tick - last_seen_tick) <= 90)
	var target_pos: Vector2 = last_seen_pos if has_recent_target else (me.pos + me.facing_dir * 7.0)
	var dist: float = me.pos.distance_to(target_pos)
	var los_blocked: bool = has_recent_target and arena != null and arena.is_segment_blocked(me.pos, target_pos, 0.08)

	var best_idx: int = -1
	var best_score: float = -1e9
	for i in range(me.weapon_slots.size()):
		var w: WeaponDefinition = me.weapon_slots[i]
		if w == null:
			continue
		var a_cnt: int = me.get_slot_ammo(i)
		if a_cnt <= 0:
			continue
		var sc: float = 0.0
		if i == cur_idx:
			sc += 1.6 # Hysteresis so AI doesn't flicker between similar slots
		if los_blocked:
			match w.weapon_id:
				&"curve", &"pincer", &"ricochet", &"meteor":
					sc += 3.2
				&"smoke", &"split", &"delay":
					sc += 1.4
		elif dist < 5.5:
			match w.weapon_id:
				&"spread", &"heavy", &"pincer", &"boomerang":
					sc += 3.0
				&"smoke", &"straight", &"split":
					sc += 1.5
		else:
			match w.weapon_id:
				&"straight", &"delay", &"wire", &"ricochet":
					sc += 2.8
				&"curve", &"split", &"meteor":
					sc += 1.6
		if sc > best_score:
			best_score = sc
			best_idx = i
	return best_idx

func compute_command(
	me: NinjaController,
	enemy: NinjaController,
	match_ctrl: MatchController
) -> CombatCommand:
	var cmd := CombatCommand.new()
	var tick: int = match_ctrl.sim_tick
	var arena: ArenaGeometry = match_ctrl.arena

	if not me.is_alive() or match_ctrl.phase != CombatTypes.MatchPhase.ACTIVE:
		cmd.aim = me.facing_dir
		return cmd
	nav_graph.ensure_up_to_date(arena)

	# 1. Perception Update: sound & visible projectile sighting run every tick (reaction delay still strictly 0.25-0.40s!),
	# while full vision/memory sweep runs every 0.10s (6 ticks).
	_ingest_sounds(me, match_ctrl, match_ctrl.tick_sound_events, tick)
	_scan_visible_projectiles(me, match_ctrl, tick)
	if tick - last_perception_tick >= profile.get_perception_ticks():
		last_perception_tick = tick
		_update_perception(me, enemy, match_ctrl, tick)

	# 2. Check immediate reaction-ready threats (strictly respects reaction_delay!)
	var threat_response: Dictionary = _evaluate_reactive_defense(me, enemy, arena, tick)
	if threat_response["active"]:
		current_behavior = &"defend"
		if threat_response["action"] == &"dodge":
			cmd.dodge_pressed = true
			cmd.move = threat_response["move_dir"]
			cmd.aim = threat_response["aim_dir"]
			_update_debug_info(tick, threat_response)
			return cmd
		elif threat_response["action"] == &"sidestep":
			# Against unblockable heavy shuriken when out of dash stamina: evade laterally instead of parrying!
			cmd.move = threat_response["move_dir"]
			cmd.aim = threat_response["aim_dir"]
			_update_debug_info(tick, threat_response)
			return cmd
		elif threat_response["action"] == &"melee_parry":
			# 4-key minimal rule: face incoming projectile/attack and slash (LMB) to perfect-parry!
			cmd.melee_pressed = true
			cmd.aim = threat_response["aim_dir"]
			cmd.move = _compute_nav_move(me, arena, tick) * 0.5
			_update_debug_info(tick, threat_response)
			return cmd

	# 3. Periodic Utility Decision Update (every 0.15s = 9 ticks)
	if tick - last_decision_tick >= profile.get_decision_ticks():
		last_decision_tick = tick
		var want_slot: int = _choose_best_weapon_slot(me, enemy, arena, tick)
		if want_slot >= 0 and want_slot != me.active_weapon_slot:
			pending_weapon_slot = want_slot
			_last_weapon_switch_tick = tick
		_update_decision(me, enemy, match_ctrl, tick)

	if pending_weapon_slot >= 0:
		cmd.switch_weapon_slot = pending_weapon_slot
		pending_weapon_slot = -1

	# 4. Assemble CombatCommand respecting all action & resource rules
	cmd.aim = desired_aim.normalized() if desired_aim.length_squared() > 0.0001 else me.facing_dir
	cmd.aim_distance = desired_aim_distance
	if current_behavior == &"wire_claim_high_ground" and arena != null:
		cmd.aim_world_pos = nav_goal
		cmd.aim_world_y = arena.get_ground_height(nav_goal)
		cmd.has_aim_world_pos = true
	elif enemy_visible or (last_seen_tick >= 0 and tick - last_seen_tick <= 120):
		cmd.aim_world_pos = last_seen_pos
		cmd.aim_world_y = arena.get_ground_height(last_seen_pos) if arena != null else 0.0
		cmd.has_aim_world_pos = true
	else:
		cmd.aim_world_y = me.pos_y

	# Smart 2nd actions for AI (Wire early reel/grapple, Delay E fire, & Split E burst!)
	if _should_trigger_second_click(me, match_ctrl, tick):
		cmd.throw_pressed = true
		pending_throw = false

	# Movement along navigation path (no Sprint under 4-key minimal controls)
	cmd.move = _compute_nav_move(me, arena, tick)

	# Option A: Katana 4-step combo dash-extend (RMB dash toward enemy to chain next combo step!)
	if pending_combo_dash and me.has_dash_boots and me.stamina >= me.get_effective_dodge_stamina_cost():
		cmd.dodge_pressed = true
		cmd.move = pending_combo_dash_dir if pending_combo_dash_dir.length_squared() > 0.001 else cmd.aim
		pending_combo_dash = false
	elif pending_combo_dash:
		pending_combo_dash = false

	# Auto-charging via RMB/Q (shuriken or katana Iaijutsu): keep tracking aim while charging!
	if me.is_charging or me.is_melee_charging:
		if enemy_visible:
			cmd.aim = _apply_aim_error((last_seen_pos - me.pos).normalized())
		_update_debug_info(tick, threat_response)
		return cmd

	# Fair AI Katana Iaijutsu ("居合·一闪") opportunity at mid-close open range when stamina is ample
	if (
		match_ctrl.melee_enabled
		and me.has_charge_seal
		and me.state == CombatTypes.ActionState.FREE
		and enemy_visible
		and me.stamina >= 48.0
		and not pending_dodge
		and not pending_melee
		and (profile == null or profile.difficulty_id != &"genin")
	):
		var dist_ia: float = me.pos.distance_to(last_seen_pos)
		if dist_ia >= 3.1 and dist_ia <= 4.9 and not arena.is_segment_blocked(me.pos, last_seen_pos, 0.25):
			var ia_chance: float = 0.032 if (profile != null and profile.difficulty_id == &"jonin") else 0.016
			if rng.randf() < ia_chance:
				cmd.melee_charge_pressed = true
				cmd.aim = _apply_aim_error((last_seen_pos - me.pos).normalized())
				_update_debug_info(tick, threat_response)
				return cmd

	# Consume one-shot planned actions
	if pending_dodge:
		if me.has_dash_boots and me.stamina >= me.get_effective_dodge_stamina_cost():
			cmd.dodge_pressed = true
			if pending_dodge_dir.length_squared() > 0.01:
				cmd.move = pending_dodge_dir.normalized()
		pending_dodge = false
	elif pending_melee:
		cmd.melee_pressed = true
		pending_melee = false
	elif pending_throw:
		if _ai_charge_plan and me.has_charge_seal:
			cmd.charge_pressed = true
			_ai_charge_plan = false
		else:
			_ai_charge_plan = false
			cmd.throw_pressed = true
		pending_throw = false

	_update_debug_info(tick, threat_response)
	return cmd

# --- Perception (Strictly Fair & Wall-Occluded) ---

func _ingest_sounds(me: NinjaController, match_ctrl: MatchController, sounds: Array[Dictionary], tick: int) -> void:
	for s: Dictionary in sounds:
		var sid: int = int(s["source_id"])
		if sid == me.actor_id:
			continue
		if me.team_id > 0 and sid > 0:
			var src_a: NinjaController = match_ctrl.get_actor_by_id(sid)
			if src_a != null and src_a.team_id == me.team_id:
				continue
		var spos: Vector2 = s["pos"]
		var srad: float = float(s["radius"])
		var dist: float = me.pos.distance_to(spos)
		if dist <= srad:
			# Coarse sound region with deterministic seeded noise (cannot wallhack exact coords!)
			var angle: float = rng.randf_range(0.0, TAU)
			var err_r: float = rng.randf_range(0.4, profile.hearing_noise_radius)
			heard_pos = spos + Vector2(cos(angle), sin(angle)) * err_r
			heard_tick = tick

func _update_perception(me: NinjaController, enemy: NinjaController, match_ctrl: MatchController, tick: int) -> void:
	var arena: ArenaGeometry = match_ctrl.arena

	# 1. Vision check: strictly obeys Fog of War, Shared Team Vision, Stealth Brush, Curtains & Solid Walls!
	enemy_visible = false
	if enemy != null and enemy.is_alive():
		var can_see: bool = false
		if match_ctrl.vision_sys != null and match_ctrl.vision_sys.enabled:
			var my_party: int = match_ctrl.get_actor_party_id(me)
			can_see = match_ctrl.vision_sys.can_party_see_actor(my_party, enemy, match_ctrl.actors, arena, match_ctrl.proj_sys, match_ctrl.is_ffa_mode, tick)
		else:
			var to_enemy: Vector2 = enemy.pos - me.pos
			var dist: float = to_enemy.length()
			var in_range: bool = false
			if dist <= profile.close_sense_range:
				in_range = true
			elif dist <= profile.vision_range and dist > 0.001:
				var cos_half_fov: float = cos(deg_to_rad(profile.vision_fov_deg * 0.5))
				if me.facing_dir.normalized().dot(to_enemy / dist) >= cos_half_fov:
					in_range = true
			if in_range and not arena.is_segment_blocked(me.pos, enemy.pos, 0.05):
				can_see = true

		if can_see:
			enemy_visible = true
			last_seen_pos = enemy.pos
			last_seen_vel = enemy.velocity
			last_seen_tick = tick
			last_engagement_tick = tick

	# Track visible melee or throw windup threat with full fair reaction delay (0.25-0.40s)
	if enemy_visible and enemy != null and enemy.state == CombatTypes.ActionState.ATTACK_WINDUP:
		var dist_e: float = me.pos.distance_to(enemy.pos)
		if (enemy.attack_kind == CombatTypes.AttackKind.MELEE and dist_e <= match_ctrl.tuning.melee_range + 0.9) or (enemy.attack_kind == CombatTypes.AttackKind.THROW and dist_e <= profile.threat_sense_range):
			if tick - melee_threat_seen_tick > 30:
				melee_threat_seen_tick = tick
				melee_threat_react_tick = tick + rng.randi_range(profile.get_reaction_min_ticks(), profile.get_reaction_max_ticks())
	else:
		melee_threat_seen_tick = -10000

func _scan_visible_projectiles(me: NinjaController, match_ctrl: MatchController, tick: int) -> void:
	var arena: ArenaGeometry = match_ctrl.arena
	# Visible projectile threats within 8m with unobstructed LOS (only observes current pos/dir, NO future curve!)
	var active_ids: Dictionary = {}
	for p: ProjectileSystem.ProjectileData in match_ctrl.proj_sys.projectiles:
		if not p.alive:
			continue
		if p.current_owner_id == me.actor_id and not p.has_left_owner:
			continue
		# Ignore harmless ally projectiles when friendly fire is OFF!
		if not match_ctrl.friendly_fire_enabled and p.current_owner_id != me.actor_id and me.team_id > 0 and p.owner_team_id == me.team_id:
			continue
		if p.is_lob_aoe:
			# Fair awareness of high-arc Meteor blade & its public ground landing ring (still strictly obeys reaction delay!)
			var d_tgt: float = me.pos.distance_to(p.lob_target_pos)
			var can_see_ring: bool = d_tgt <= p.blast_radius + 3.2 and not arena.is_segment_blocked(me.pos, p.lob_target_pos, 0.05)
			var can_see_air: bool = me.pos.distance_to(p.pos) <= profile.threat_sense_range
			if not can_see_ring and not can_see_air:
				continue
			active_ids[p.attack_id] = true
			var rem_t: int = maxi(0, p.lob_total_ticks - p.lob_elapsed_ticks)
			if not observed_threats.has(p.attack_id):
				var delay_l: int = rng.randi_range(profile.get_reaction_min_ticks(), profile.get_reaction_max_ticks())
				observed_threats[p.attack_id] = {
					"first_seen_tick": tick,
					"react_tick": tick + delay_l,
					"is_lob": true,
					"blast_pos": p.lob_target_pos,
					"blast_radius": p.blast_radius,
					"rem_ticks": rem_t,
					"pos": p.pos,
					"dir": p.dir,
					"speed": p.speed,
				}
			else:
				var rec_l: Dictionary = observed_threats[p.attack_id]
				rec_l["blast_pos"] = p.lob_target_pos
				rec_l["blast_radius"] = p.blast_radius
				rec_l["rem_ticks"] = rem_t
				rec_l["pos"] = p.pos
			continue
		var dist_p: float = me.pos.distance_to(p.pos)
		if dist_p > profile.threat_sense_range:
			continue
		if arena.is_segment_blocked(me.pos, p.pos, 0.04):
			continue
		if match_ctrl.vision_sys != null and match_ctrl.vision_sys.enabled and dist_p > 1.85:
			var my_occ: StringName = match_ctrl.vision_sys.actor_occluder_id.get(me.actor_id, &"")
			var p_occ_o: ArenaGeometry.SightOccluder = arena.get_occluder_at(p.pos, 0.05)
			var p_oid: StringName = p_occ_o.id if p_occ_o != null else &""
			if arena.is_segment_sight_blocked_by_occluders(me.pos, p.pos, my_occ, p_oid):
				continue
		active_ids[p.attack_id] = true
		if not observed_threats.has(p.attack_id):
			var delay: int = rng.randi_range(profile.get_reaction_min_ticks(), profile.get_reaction_max_ticks())
			observed_threats[p.attack_id] = {
				"first_seen_tick": tick,
				"react_tick": tick + delay,
				"pos": p.pos,
				"dir": p.dir,
				"speed": p.speed,
				"unblockable": p.unblockable,
			}
		else:
			var rec: Dictionary = observed_threats[p.attack_id]
			rec["pos"] = p.pos
			rec["dir"] = p.dir
			rec["speed"] = p.speed
			rec["unblockable"] = p.unblockable

	# Prune disappeared or out-of-sight projectiles
	for aid: int in observed_threats.keys():
		if not active_ids.has(aid):
			observed_threats.erase(aid)

func _evaluate_reactive_defense(me: NinjaController, enemy: NinjaController, arena: ArenaGeometry, tick: int) -> Dictionary:
	var none := {"active": false, "action": &"", "move_dir": Vector2.ZERO, "aim_dir": me.facing_dir, "react_delay_rem": 0}
	# Cannot defend during un-cancellable states (windup, active, stagger, dodge)
	if me.state != CombatTypes.ActionState.FREE and me.state != CombatTypes.ActionState.GUARD:
		return none

	# Check reaction-ready projectile threats (both horizontal darts & lobbed AOE landing rings!)
	var most_urgent_tti: float = 99.0
	var urgent_incoming: Vector2 = Vector2.ZERO
	var urgent_proj_dir: Vector2 = Vector2.ZERO
	var urgent_is_lob: bool = false
	var urgent_unblockable: bool = false
	var urgent_lob_away: Vector2 = Vector2.ZERO
	var min_delay_rem: int = 0

	for aid: int in observed_threats.keys():
		var rec: Dictionary = observed_threats[aid]
		var react_t: int = int(rec["react_tick"])
		if tick < react_t:
			min_delay_rem = maxi(min_delay_rem, react_t - tick)
			continue
		if bool(rec.get("is_lob", false)):
			var bpos: Vector2 = rec["blast_pos"]
			var brad: float = float(rec["blast_radius"])
			var rem_t: int = int(rec["rem_ticks"])
			var d_b: float = me.pos.distance_to(bpos)
			if d_b <= brad + 0.55 and not arena.is_segment_blocked(bpos, me.pos, 0.05):
				var tti_l: float = CombatTypes.ticks_to_sec(rem_t)
				if tti_l < 0.65 and tti_l < most_urgent_tti:
					most_urgent_tti = tti_l
					var away_v: Vector2 = (me.pos - bpos)
					urgent_lob_away = away_v.normalized() if away_v.length_squared() > 1e-4 else me.facing_dir.normalized()
					urgent_incoming = -urgent_lob_away
					urgent_proj_dir = urgent_lob_away
					urgent_is_lob = true
					urgent_unblockable = false
			continue
		var ppos: Vector2 = rec["pos"]
		var pdir: Vector2 = (rec["dir"] as Vector2).normalized()
		var pspeed: float = float(rec["speed"])
		var to_me: Vector2 = me.pos - ppos
		var proj_along: float = to_me.dot(pdir)
		if proj_along <= 0.0:
			continue
		var closest_pt: Vector2 = ppos + pdir * proj_along
		var perp_dist: float = me.pos.distance_to(closest_pt)
		if perp_dist <= 0.85:
			var tti: float = proj_along / maxf(pspeed, 1.0)
			if tti < 0.55 and tti < most_urgent_tti:
				most_urgent_tti = tti
				urgent_incoming = -pdir
				urgent_proj_dir = pdir
				urgent_is_lob = false
				urgent_unblockable = bool(rec.get("unblockable", false))

	if most_urgent_tti < 90.0:
		var can_dodge: bool = me.has_dash_boots and me.stamina >= me.get_effective_dodge_stamina_cost()
		var can_parry: bool = (not urgent_unblockable) and me.has_guard_bracer and (me.stamina >= me.tuning.parry_stamina_cost)
		if urgent_is_lob:
			# Against Meteor AOE landing ring: prefer escaping out of blast radius via dodge, else time LMB slash-parry!
			if can_dodge and most_urgent_tti > 0.06:
				for ang_off: float in [0.0, 0.65, -0.65, 1.35, -1.35]:
					var esc_d: Vector2 = urgent_lob_away.rotated(ang_off).normalized()
					if not arena.is_segment_walk_blocked(me.pos, me.pos + esc_d * 2.2, 0.36):
						return {"active": true, "action": &"dodge", "move_dir": esc_d, "aim_dir": urgent_incoming, "react_delay_rem": 0}
			if can_parry and most_urgent_tti <= 0.24:
				return {"active": true, "action": &"melee_parry", "move_dir": Vector2.ZERO, "aim_dir": urgent_incoming, "react_delay_rem": 0}
			return {"active": true, "action": &"sidestep", "move_dir": urgent_lob_away, "aim_dir": urgent_incoming, "react_delay_rem": 0}
		if urgent_unblockable or not me.has_guard_bracer:
			# Unblockable projectile OR AI without 御镖护腕: prioritize dodging or lateral sidestep!
			var side_u1 := Vector2(-urgent_proj_dir.y, urgent_proj_dir.x)
			var side_u2 := -side_u1
			var evade_candidates: Array[Vector2] = [
				side_u1, side_u2,
				side_u1.rotated(0.52), side_u2.rotated(-0.52),
				side_u1.rotated(-0.52), side_u2.rotated(0.52),
			]
			var chosen_evade: Vector2 = side_u1
			for cand: Vector2 in evade_candidates:
				if not arena.is_segment_walk_blocked(me.pos, me.pos + cand * 2.2, 0.36):
					chosen_evade = cand
					break
			if can_dodge:
				return {"active": true, "action": &"dodge", "move_dir": chosen_evade, "aim_dir": urgent_incoming, "react_delay_rem": 0}
			return {"active": true, "action": &"sidestep", "move_dir": chosen_evade, "aim_dir": urgent_incoming, "react_delay_rem": 0}
		# Time LMB katana slash-parry when projectile arrives within parry window (~0.24s), else side-dash!
		if can_parry and most_urgent_tti <= 0.24:
			return {"active": true, "action": &"melee_parry", "move_dir": Vector2.ZERO, "aim_dir": urgent_incoming, "react_delay_rem": 0}
		if can_dodge:
			var side_a := Vector2(-urgent_proj_dir.y, urgent_proj_dir.x)
			var side_b := -side_a
			var clear_a: bool = not arena.is_segment_walk_blocked(me.pos, me.pos + side_a * 2.2, 0.36)
			var clear_b: bool = not arena.is_segment_walk_blocked(me.pos, me.pos + side_b * 2.2, 0.36)
			if clear_a or clear_b:
				var chosen_side: Vector2 = side_a if clear_a else side_b
				return {"active": true, "action": &"dodge", "move_dir": chosen_side, "aim_dir": urgent_incoming, "react_delay_rem": 0}
		if can_parry:
			return {"active": true, "action": &"melee_parry", "move_dir": Vector2.ZERO, "aim_dir": urgent_incoming, "react_delay_rem": 0}

	# Check reaction-ready melee threat (katana-vs-katana clash works even without 御镖护腕!)
	if enemy_visible and enemy != null and melee_threat_seen_tick > 0 and tick >= melee_threat_react_tick:
		if enemy.state == CombatTypes.ActionState.ATTACK_WINDUP or enemy.state == CombatTypes.ActionState.ATTACK_ACTIVE:
			var to_enemy: Vector2 = (enemy.pos - me.pos).normalized()
			if me.stamina >= me.tuning.parry_stamina_cost:
				return {"active": true, "action": &"melee_parry", "move_dir": Vector2.ZERO, "aim_dir": to_enemy, "react_delay_rem": 0}
			elif me.has_dash_boots and me.stamina >= me.get_effective_dodge_stamina_cost():
				var away: Vector2 = -to_enemy
				return {"active": true, "action": &"dodge", "move_dir": away, "aim_dir": to_enemy, "react_delay_rem": 0}

	none["react_delay_rem"] = min_delay_rem
	return none

# --- Tactical Utility Decision ---

func _update_decision(me: NinjaController, enemy: NinjaController, match_ctrl: MatchController, tick: int) -> void:
	var arena: ArenaGeometry = match_ctrl.arena
	var altar_active: bool = match_ctrl.is_altar_active()
	var memory_age: int = tick - last_seen_tick
	var has_fresh_memory: bool = enemy_visible or (last_seen_tick >= 0 and memory_age <= profile.get_memory_decay_ticks())
	var has_heard: bool = heard_tick >= 0 and (tick - heard_tick) <= profile.get_memory_decay_ticks()

	# Determine perceived target point (never uses enemy.pos directly unless enemy_visible!)
	var perceived_pos: Vector2 = Vector2.ZERO
	var has_target: bool = false
	if enemy_visible:
		perceived_pos = last_seen_pos
		target_source = &"vision"
		has_target = true
	elif has_fresh_memory:
		perceived_pos = last_seen_pos
		target_source = &"memory"
		has_target = true
	elif has_heard:
		perceived_pos = heard_pos
		target_source = &"sound"
		has_target = true
	else:
		target_source = &"patrol"

	# 1. Low stamina recovery: fall back toward cover if safe
	if me.stamina < profile.low_stamina_threshold and (not enemy_visible or me.pos.distance_to(perceived_pos) > 3.5):
		current_behavior = &"recover_stamina"
		var cover_pt: Vector2 = _find_cover_point(me.pos, perceived_pos if has_target else Vector2.ZERO, arena)
		_set_nav_goal(me.pos, cover_pt, arena, tick)
		desired_aim = (perceived_pos - me.pos).normalized() if has_target else me.facing_dir
		return

	# 2. Close-range combat: 4-Step Katana Combo (LMB, always enabled under 4-key minimal rules!)
	var dist_to_perceived: float = me.pos.distance_to(perceived_pos) if has_target else 99.0
	var next_step_idx: int = me.melee_combo_next_step if tick <= me.melee_combo_expire_tick else 0
	var next_step: MeleeComboStep = match_ctrl.tuning.get_melee_step(next_step_idx)
	var eff_melee_reach: float = maxf(profile.melee_engage_range, next_step.hit_range + 0.25)
	if enemy_visible and enemy != null and profile.allow_melee_finish and dist_to_perceived <= eff_melee_reach and absf(me.pos_y - enemy.pos_y) <= ArenaGeometry.MELEE_MAX_HEIGHT_DIFF:
		if not arena.is_segment_blocked(me.pos, perceived_pos, 0.06):
			var can_chain_now: bool = (
				me.state == CombatTypes.ActionState.FREE
				or (me.state == CombatTypes.ActionState.ATTACK_RECOVERY and me.attack_kind == CombatTypes.AttackKind.MELEE and me.melee_combo_step < 3)
				or (me.state == CombatTypes.ActionState.DODGE_RECOVERY and next_step_idx > 0)
			)
			var enemy_vulnerable: bool = (
				me.ammo == 0
				or enemy.state in [CombatTypes.ActionState.ATTACK_RECOVERY, CombatTypes.ActionState.DODGE_RECOVERY, CombatTypes.ActionState.STAGGER]
				or (next_step_idx == 2 and dist_to_perceived <= 2.85) # Step 3 long thrust punish
				or rng.randf() < (0.32 if next_step_idx == 3 else 0.48)
			)
			if enemy_vulnerable and can_chain_now:
				current_behavior = &"melee_finish"
				desired_aim = _apply_aim_error((perceived_pos - me.pos).normalized())
				pending_melee = true
				return
	elif enemy_visible and enemy != null and profile.allow_melee_finish and profile.use_terrain_tactics \
			and next_step_idx > 0 and dist_to_perceived > eff_melee_reach and dist_to_perceived <= eff_melee_reach + 2.35 \
			and absf(me.pos_y - enemy.pos_y) <= ArenaGeometry.MELEE_MAX_HEIGHT_DIFF \
			and me.stamina >= me.get_effective_dodge_stamina_cost() + 12.0 \
			and (me.state == CombatTypes.ActionState.FREE or (me.state == CombatTypes.ActionState.ATTACK_RECOVERY and me.attack_kind == CombatTypes.AttackKind.MELEE)):
		var chase_d: Vector2 = (perceived_pos - me.pos).normalized()
		if not arena.is_segment_walk_blocked(me.pos, me.pos + chase_d * 2.1, 0.36) and rng.randf() < 0.55:
			current_behavior = &"combo_dash_chase"
			desired_aim = _apply_aim_error(chase_d)
			pending_combo_dash = true
			pending_combo_dash_dir = chase_d
			return

	if enemy_visible and dist_to_perceived <= 2.4 and me.ammo > 0:
		current_behavior = &"skirmish_close"
		var dir_to: Vector2 = (perceived_pos - me.pos).normalized()
		desired_aim = _apply_aim_error(dir_to)
		var move_pt: Vector2 = _find_skirmish_point(me.pos, perceived_pos, arena) if rng.randf() < 0.48 else arena.find_nearest_legal_point(me.pos - dir_to * 3.2, 0.45)
		_set_nav_goal(me.pos, move_pt, arena, tick)
		if tick >= me.next_throw_allowed_tick and me.state == CombatTypes.ActionState.FREE:
			var close_shot: Dictionary = _evaluate_weapon_shot(me, perceived_pos, last_seen_vel, true, arena, match_ctrl.active_tick)
			if close_shot["valid"]:
				desired_aim = _apply_aim_error(close_shot["dir"])
				pending_throw = true
		return

	# 3. Altar contest priority after 45s
	if altar_active:
		var dist_altar: float = me.pos.distance_to(arena.altar_center)
		if dist_altar > arena.altar_radius * 0.72:
			current_behavior = &"contest"
			_set_nav_goal(me.pos, arena.altar_center, arena, tick)
			if enemy_visible:
				desired_aim = _apply_aim_error((perceived_pos - me.pos).normalized())
				_try_plan_weapon_shot(me, perceived_pos, last_seen_vel, arena, tick)
			else:
				desired_aim = _look_along_nav(me)
			return

	# 4. Ammo recovery: actively retrieve dropped shurikens whenever ammo is low or empty!
	if me.ranged_weapon != null and (me.ammo == 0 or me.ammo <= 2):
		var best_pk: ProjectileSystem.PickupData = null
		var best_d: float = 24.0 if me.ammo == 0 else 11.0
		for pk: ProjectileSystem.PickupData in match_ctrl.proj_sys.pickups:
			if pk.alive and pk.weapon_id == me.ranged_weapon.weapon_id:
				var d: float = me.pos.distance_to(pk.pos)
				if d < best_d:
					best_d = d
					best_pk = pk
		if best_pk != null:
			current_behavior = &"recover_ammo"
			_set_nav_goal(me.pos, best_pk.pos, arena, tick)
			desired_aim = (perceived_pos - me.pos).normalized() if has_target else (best_pk.pos - me.pos).normalized()
			return

	# 4.5 Arena Random Relic Contest ("残月降符", fair public telegraph awareness!)
	if match_ctrl.item_sys != null:
		var relic: ArenaItemSystem.ArenaItemData = match_ctrl.item_sys.get_primary_visible_item()
		if relic != null:
			var my_d_it: float = me.pos.distance_to(relic.pos)
			var enemy_d_it: float = perceived_pos.distance_to(relic.pos) if has_target else 999.0
			var urgent_spring: bool = (relic.item_id == ArenaItemConfig.ITEM_SPRING and (me.ammo <= 1 or me.stamina < 50.0))
			var good_contest: bool = urgent_spring or (my_d_it <= enemy_d_it + 1.5) or (not enemy_visible)
			if good_contest and my_d_it > 0.45:
				current_behavior = &"contest_item"
				_set_nav_goal(me.pos, relic.pos, arena, tick)
				if enemy_visible:
					desired_aim = _apply_aim_error((perceived_pos - me.pos).normalized())
					_try_plan_weapon_shot(me, perceived_pos, last_seen_vel, arena, tick)
				else:
					desired_aim = (relic.pos - me.pos).normalized()
				return

	# 5. Ranged attack (supports all 11 weapons + terrain tactics!)
	if has_target and me.ammo > 0 and tick >= me.next_throw_allowed_tick:
		var shot: Dictionary = _evaluate_weapon_shot(me, perceived_pos, last_seen_vel if enemy_visible else Vector2.ZERO, enemy_visible, arena, match_ctrl.active_tick)
		if shot["valid"]:
			current_behavior = &"throw"
			desired_aim = _apply_aim_error(shot["dir"])
			desired_aim_distance = float(shot.get("aim_distance", clampf(me.pos.distance_to(perceived_pos), 1.5, 14.0)))
			if shot.has("curve_dir"):
				desired_curve_dir = shot["curve_dir"]
			if me.state == CombatTypes.ActionState.FREE:
				pending_throw = true
				var d_en: float = me.pos.distance_to(perceived_pos)
				var force_ch: bool = bool(shot.get("prefer_charge", false))
				_ai_charge_plan = force_ch or (d_en >= 4.8 and rng.randf() < profile.charge_prob)
				_ai_charge_bait_ticks = 0
			# Prefer stepping into nearby active Ink Mist when available for +30% speed & extended parry!
			var smoke_pt: Vector2 = _find_nearby_smoke_point(me.pos, perceived_pos, match_ctrl.proj_sys, arena) if profile.use_terrain_tactics else Vector2.ZERO
			var strafe_pt: Vector2 = smoke_pt if smoke_pt != Vector2.ZERO else _find_skirmish_point(me.pos, perceived_pos, arena)
			_set_nav_goal(me.pos, strafe_pt, arena, tick)
			return

	# 5.5 High-Ground Tactical Claim & Wire-Grapple Ascent (fair elevation awareness on 3D height maps!)
	if profile.use_terrain_tactics and arena.has_elevation() and me.pos_y < 0.8:
		var enemy_on_high: bool = has_target and arena.get_ground_height(perceived_pos) >= 1.2
		var want_high: bool = enemy_on_high or (not enemy_visible and rng.randf() < 0.65)
		if want_high:
			var hg_pt: Vector2 = _find_high_ground_point(me.pos, perceived_pos, has_target, arena)
			if hg_pt != Vector2.ZERO:
				# If wielding Wire Shuriken with enough stamina & clear 3D climb angle, grapple straight onto the terrace!
				if me.ranged_weapon != null and me.ranged_weapon.weapon_id == &"wire" and me.ammo > 0 \
						and tick >= me.next_throw_allowed_tick and me.state == CombatTypes.ActionState.FREE \
						and me.stamina >= NinjaController.WIRE_GRAPPLE_STAMINA_COST + 10.0 \
						and match_ctrl.proj_sys.has_active_wire_for(me.actor_id) == null:
					var d_hg: float = me.pos.distance_to(hg_pt)
					if d_hg >= 3.2 and d_hg <= 15.5:
						current_behavior = &"wire_claim_high_ground"
						desired_aim = (hg_pt - me.pos).normalized()
						desired_aim_distance = d_hg
						pending_throw = true
						_ai_charge_plan = true
						_set_nav_goal(me.pos, hg_pt, arena, tick)
						return
				current_behavior = &"claim_high_ground"
				_set_nav_goal(me.pos, hg_pt, arena, tick)
				desired_aim = (perceived_pos - me.pos).normalized() if has_target else _look_along_nav(me)
				return

	# 6. Flank / Advance toward perceived enemy
	if has_target:
		current_behavior = &"flank"
		var flank_goal: Vector2 = _pick_flank_point(me.pos, perceived_pos, arena)
		_set_nav_goal(me.pos, flank_goal, arena, tick)
		desired_aim = (perceived_pos - me.pos).normalized()
		return

	# 7. Search / Patrol (anti-camp after 8s ensures AI always actively hunts)
	current_behavior = &"search"
	if nav_path.is_empty() or me.pos.distance_to(nav_goal) < 1.2 or (tick - last_engagement_tick) > profile.get_anti_camp_ticks():
		patrol_index = (patrol_index + 1 + (rng.randi() % 2)) % nav_graph.patrol_points.size()
		var next_pt: Vector2 = nav_graph.patrol_points[patrol_index]
		_set_nav_goal(me.pos, next_pt, arena, tick)
		last_engagement_tick = tick - profile.get_anti_camp_ticks() / 2
	desired_aim = _look_along_nav(me)

func _try_plan_weapon_shot(me: NinjaController, target_pos: Vector2, target_vel: Vector2, arena: ArenaGeometry, tick: int) -> void:
	if me.ammo <= 0 or tick < me.next_throw_allowed_tick or me.state != CombatTypes.ActionState.FREE:
		return
	var shot: Dictionary = _evaluate_weapon_shot(me, target_pos, target_vel, true, arena, tick)
	if shot["valid"]:
		desired_aim = _apply_aim_error(shot["dir"])
		desired_aim_distance = float(shot.get("aim_distance", clampf(me.pos.distance_to(target_pos), 1.5, 14.0)))
		pending_throw = true

func _evaluate_weapon_shot(
	me: NinjaController,
	target_pos: Vector2,
	target_vel: Vector2,
	is_visible: bool,
	arena: ArenaGeometry,
	active_tick: int = 0
) -> Dictionary:
	if me.ranged_weapon == null:
		return {"valid": false}
	var wid: StringName = me.ranged_weapon.weapon_id
	var dist: float = me.pos.distance_to(target_pos)
	if dist < 0.7 or dist > profile.throw_max_range:
		return {"valid": false}

	# Fair linear lead prediction + Gale Canyon upwind compensation!
	var t_flight: float = clampf(dist / maxf(me.ranged_weapon.speed, 1.0), 0.0, 0.55)
	var lead_pos: Vector2 = target_pos + target_vel * (t_flight * profile.lead_factor) if is_visible else target_pos
	if profile.use_terrain_tactics and arena.wind_enabled:
		var wst: Dictionary = arena.get_wind_state(active_tick)
		if wst["phase"] == &"active":
			var wdir: Vector2 = wst["dir"]
			var wacc: float = float(wst["strength"])
			lead_pos -= wdir * (0.42 * wacc * t_flight * t_flight)
	var direct_dir: Vector2 = (lead_pos - me.pos).normalized()

	# 1. Curve shuriken: test finite left/right curved candidate launch angles (even around cover if target known!)
	if wid == &"curve":
		var best_curve: Dictionary = _search_curve_shot(me, lead_pos, arena)
		if best_curve["valid"]:
			return best_curve
		return {"valid": false}

	# 2. Ricochet shuriken: direct LOS if visible, else mirror-image 1-bounce off visible reflective walls!
	if wid == &"ricochet":
		if is_visible and not arena.is_segment_blocked(me.pos, lead_pos, 0.10):
			return {"valid": true, "dir": direct_dir}
		var bounce_shot: Dictionary = _search_ricochet_shot(me, target_pos, arena)
		if bounce_shot["valid"]:
			return bounce_shot
		return {"valid": false}

	# 3. Pincer dual-curve: fires straight at known/visible target so both left & right arcs wrap obstacles!
	if wid == &"pincer":
		if dist >= 2.2 and dist <= 13.0:
			return {"valid": true, "dir": direct_dir}
		return {"valid": false}

	# 4. Split shuriken: can fire parallel past cover edge or straight at visible target
	if wid == &"split":
		if is_visible and not arena.is_segment_blocked(me.pos, lead_pos, 0.10):
			return {"valid": true, "dir": direct_dir}
		# Aim just past cover edge so mid-air split hits behind obstacle
		var perp := Vector2(-direct_dir.y, direct_dir.x)
		for side_s: float in [-2.0, 2.0]:
			var flank_pt: Vector2 = target_pos + perp * side_s
			if not arena.is_segment_blocked(me.pos, flank_pt, 0.10):
				return {"valid": true, "dir": (flank_pt - me.pos).normalized()}
		return {"valid": false}

	# 4.5. Meteor Lobbed AOE Blade: can lob cleanly OVER low cover onto visible or remembered targets!
	if wid == &"meteor":
		var min_m: float = maxf(2.4, me.ranged_weapon.lob_min_distance + 0.35) # Avoid self-blasting at point-blank!
		var max_m: float = me.ranged_weapon.lob_charged_max_distance
		if dist >= min_m and dist <= max_m:
			var lob_d: float = clampf(me.pos.distance_to(lead_pos), me.ranged_weapon.lob_min_distance, max_m)
			var need_ch: bool = lob_d > me.ranged_weapon.lob_max_distance - 0.25 or (rng.randf() < profile.charge_prob * 1.15)
			return {"valid": true, "dir": direct_dir, "aim_distance": lob_d, "prefer_charge": need_ch}
		return {"valid": false}

	# 5. All other ranged weapons (straight, boomerang, spread, wire, heavy, delay, smoke):
	var max_eff: float = minf(profile.throw_max_range, me.ranged_weapon.max_distance + 1.5)
	if wid == &"delay":
		max_eff = 13.0
	if dist <= max_eff and is_visible:
		var shot_clear: bool = false
		if arena.has_elevation():
			var ty_lead: float = arena.get_ground_height(lead_pos) + ArenaGeometry.ACTOR_CHEST_HEIGHT
			var sy_me: float = me.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
			var h3d := arena.sweep_circle_terrain_3d(me.pos, sy_me, lead_pos, ty_lead, 0.10)
			shot_clear = not h3d.hit
		else:
			shot_clear = not arena.is_segment_blocked(me.pos, lead_pos, 0.10)
		if shot_clear:
			return {"valid": true, "dir": direct_dir}
	# Shoji Manor tactical breach: shoot breakable paper doors blocking LOS to remembered enemy!
	if profile.use_terrain_tactics and dist <= max_eff and not is_visible:
		var shoji_hit := arena.sweep_circle_terrain(me.pos, target_pos, 0.08)
		if shoji_hit.hit and shoji_hit.breakable:
			return {"valid": true, "dir": (target_pos - me.pos).normalized(), "prefer_charge": (wid != &"heavy" and rng.randf() < 0.55)}
	# Smoke can also be thrown near cover edge to obscure enemy when memory is fresh
	if wid == &"smoke" and not is_visible and dist <= 10.0:
		return {"valid": true, "dir": direct_dir}

	return {"valid": false}

func _find_high_ground_point(my_pos: Vector2, perceived_pos: Vector2, has_target: bool, arena: ArenaGeometry) -> Vector2:
	if arena == null or arena.elevated_zones.is_empty():
		return Vector2.ZERO
	var best_pt: Vector2 = Vector2.ZERO
	var best_score: float = -1e9
	for ez: ArenaGeometry.ElevatedZone in arena.elevated_zones:
		var cand: Vector2 = ez.center
		if has_target:
			# Bias toward the terrace edge facing the perceived enemy for clean high-to-low line of fire
			var to_en: Vector2 = (perceived_pos - ez.center)
			if to_en.length_squared() > 0.01:
				var d_n: Vector2 = to_en.normalized()
				var edge_pt := Vector2(
					clampf(ez.center.x + d_n.x * maxf(0.0, ez.half_size.x - 1.15), ez.center.x - ez.half_size.x + 0.9, ez.center.x + ez.half_size.x - 0.9),
					clampf(ez.center.y + d_n.y * maxf(0.0, ez.half_size.y - 1.15), ez.center.y - ez.half_size.y + 0.9, ez.center.y + ez.half_size.y - 0.9)
				)
				if not arena.is_point_inside_solid(edge_pt, 0.48, true):
					cand = edge_pt
		var d_me: float = my_pos.distance_to(cand)
		var score: float = ez.height * 4.0 - d_me * 0.45
		if has_target:
			var d_en: float = cand.distance_to(perceived_pos)
			if d_en >= 3.5 and d_en <= 13.0:
				score += 3.5
		if score > best_score:
			best_score = score
			best_pt = cand
	return best_pt

func _find_nearby_smoke_point(my_pos: Vector2, enemy_pos: Vector2, proj_sys: ProjectileSystem, arena: ArenaGeometry) -> Vector2:
	if proj_sys == null or proj_sys.smoke_clouds.is_empty():
		return Vector2.ZERO
	var best_pt: Vector2 = Vector2.ZERO
	var best_d: float = 4.6
	for sc: ProjectileSystem.SmokeCloudData in proj_sys.smoke_clouds:
		if not sc.alive:
			continue
		var d: float = my_pos.distance_to(sc.pos)
		if d < best_d and sc.pos.distance_to(enemy_pos) > 2.2 and not arena.is_point_inside_solid(sc.pos, 0.42):
			best_d = d
			best_pt = sc.pos
	return best_pt

func _should_trigger_second_click(me: NinjaController, match_ctrl: MatchController, tick: int) -> bool:
	if me.ranged_weapon == null or me.state == CombatTypes.ActionState.STAGGER:
		return false
	var wid: StringName = me.ranged_weapon.weapon_id
	if wid == &"wire":
		var wp := match_ctrl.proj_sys.has_active_wire_for(me.actor_id)
		if wp != null and wp.wire_phase == 0:
			if wp.is_charged:
				# Trigger early grapple once charged wire clears cliff onto high ground or reaches target area!
				if current_behavior == &"wire_claim_high_ground" and match_ctrl.arena.get_ground_height(wp.pos) >= 1.2:
					return true
			elif enemy_visible:
				# Trigger early fast reel-back if perceived enemy crosses behind the outbound standard wire!
				var seg: Vector2 = me.pos - wp.pos
				var seg_sq: float = seg.length_squared()
				if seg_sq > 0.25 and me.pos.distance_to(wp.pos) >= 3.5:
					var t_p: float = clampf((last_seen_pos - wp.pos).dot(seg) / seg_sq, 0.0, 1.0)
					if (wp.pos + seg * t_p).distance_to(last_seen_pos) <= 0.95:
						return true
		_wire_anchor_seen_tick = -10000
	elif wid == &"delay":
		var dp := match_ctrl.proj_sys.has_active_delay_for(me.actor_id)
		if dp != null and dp.delay_phase == 1:
			# Fire hovering moonblade straight at perceived enemy as soon as line from blade is clear!
			if (enemy_visible or (tick - last_seen_tick) <= 90) and not match_ctrl.arena.is_segment_blocked(dp.pos, last_seen_pos, 0.08):
				return true
			if dp.delay_hover_ticks <= 180:
				return true
	elif wid == &"split":
		var sp := match_ctrl.proj_sys.has_active_split_mother_for(me.actor_id)
		if sp != null and (enemy_visible or (tick - last_seen_tick) <= 90):
			var to_t: Vector2 = last_seen_pos - sp.pos
			var along: float = to_t.dot(sp.dir)
			var perp_d: float = absf(to_t.dot(Vector2(-sp.dir.y, sp.dir.x)))
			if absf(along) <= 0.65 and perp_d <= 6.0:
				return true
	return false

func _search_curve_shot(me: NinjaController, target_pos: Vector2, arena: ArenaGeometry) -> Dictionary:
	var base_dir: Vector2 = (target_pos - me.pos).normalized()
	var w: WeaponDefinition = me.ranged_weapon
	var ang_vel: float = deg_to_rad(w.curve_angular_speed_deg)
	var curve_ticks: int = w.get_curve_duration_ticks()
	var step_dist: float = w.speed * CombatTypes.TICK_DT

	# Candidate launch offsets to curve left (-1) or right (+1) around cover
	var candidates: Array[Dictionary] = []
	for cdir: int in [-1, 1]:
		for offset_deg: float in [-42.0, -28.0, -16.0, 16.0, 28.0, 42.0]:
			# Offset opposite to curve direction so arc bends back onto target
			if signf(offset_deg) == float(cdir):
				continue
			var launch_dir: Vector2 = base_dir.rotated(deg_to_rad(offset_deg)).normalized()
			var p: Vector2 = me.pos + launch_dir * 0.42
			if arena.is_segment_blocked(me.pos, p, 0.08):
				continue
			var d: Vector2 = launch_dir
			var blocked: bool = false
			var min_dist: float = 999.0
			for t in range(55):
				var half_r: float = float(cdir) * ang_vel * CombatTypes.TICK_DT * 0.5 if t < curve_ticks else 0.0
				if half_r != 0.0:
					d = d.rotated(half_r).normalized()
				var p_next: Vector2 = p + d * step_dist
				var wh := arena.sweep_circle_terrain(p, p_next, 0.08)
				if wh.hit:
					blocked = true
					break
				var dist_t: float = p_next.distance_to(target_pos)
				if dist_t < min_dist:
					min_dist = dist_t
				if dist_t <= 0.55:
					candidates.append({"dir": launch_dir, "curve_dir": cdir, "score": dist_t})
					break
				p = p_next
				if half_r != 0.0:
					d = d.rotated(half_r).normalized()
			if not blocked and min_dist <= 0.65 and candidates.is_empty():
				candidates.append({"dir": launch_dir, "curve_dir": cdir, "score": min_dist})

	if candidates.is_empty():
		return {"valid": false}
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) < float(b["score"]))
	var best: Dictionary = candidates[0]
	var c_enum: CombatTypes.CurveDirection = CombatTypes.CurveDirection.LEFT if int(best["curve_dir"]) < 0 else CombatTypes.CurveDirection.RIGHT
	return {"valid": true, "dir": best["dir"], "curve_dir": c_enum}

func _search_ricochet_shot(me: NinjaController, target_pos: Vector2, arena: ArenaGeometry) -> Dictionary:
	# Mirror target across reflective outer walls AND any 45-degree reflective mirror wall segments!
	var h: float = arena.half_extent - 0.08
	var mirrors: Array[Vector2] = []
	if arena.outer_walls_reflective:
		mirrors.append(Vector2(-2.0 * h - target_pos.x, target_pos.y)) # West wall
		mirrors.append(Vector2(2.0 * h - target_pos.x, target_pos.y))  # East wall
		mirrors.append(Vector2(target_pos.x, -2.0 * h - target_pos.y)) # North wall
		mirrors.append(Vector2(target_pos.x, 2.0 * h - target_pos.y))  # South wall
	for s: ArenaGeometry.SegmentObstacle in arena.segments:
		if not s.reflective:
			continue
		var sn: Vector2 = s.inward_normal
		if sn.length_squared() < 0.01:
			var ab: Vector2 = (s.b - s.a).normalized()
			sn = Vector2(-ab.y, ab.x)
		var dist_plane: float = (target_pos - s.a).dot(sn)
		mirrors.append(target_pos - sn * (2.0 * dist_plane))
	for m_pt: Vector2 in mirrors:
		var aim_dir: Vector2 = (m_pt - me.pos).normalized()
		var p_start: Vector2 = me.pos + aim_dir * 0.42
		if arena.is_segment_blocked(me.pos, p_start, 0.08):
			continue
		var first_hit := arena.sweep_circle_terrain(p_start, p_start + aim_dir * 26.0, 0.08)
		if not first_hit.hit or not first_hit.reflective:
			continue
		var refl_dir: Vector2 = (aim_dir - 2.0 * aim_dir.dot(first_hit.normal) * first_hit.normal).normalized()
		var bounce_pt: Vector2 = first_hit.point + first_hit.normal * 0.02
		var to_target: Vector2 = target_pos - bounce_pt
		var d_after: float = to_target.length()
		if d_after > 0.2 and d_after < 20.0:
			if refl_dir.dot(to_target / d_after) > 0.96:
				if not arena.is_segment_blocked(bounce_pt, target_pos, 0.08):
					return {"valid": true, "dir": aim_dir}
	return {"valid": false}

func _apply_aim_error(dir: Vector2) -> Vector2:
	var err_rad: float = deg_to_rad(rng.randf_range(-profile.aim_error_deg, profile.aim_error_deg))
	return dir.rotated(err_rad).normalized()

func _find_cover_point(my_pos: Vector2, threat_pos: Vector2, arena: ArenaGeometry) -> Vector2:
	var best_pt: Vector2 = my_pos
	var best_score: float = -1e9
	for b: ArenaGeometry.BoxObstacle in arena.boxes:
		var away: Vector2 = (b.center - threat_pos).normalized()
		var candidate: Vector2 = b.center + away * (maxf(b.half_size.x, b.half_size.y) + 0.9)
		if arena.is_point_inside_solid(candidate, 0.42):
			continue
		var dist_me: float = my_pos.distance_to(candidate)
		var blocks_los: bool = arena.is_segment_blocked(candidate, threat_pos, 0.1)
		var sc: float = (10.0 if blocks_los else 0.0) - dist_me
		if sc > best_score:
			best_score = sc
			best_pt = candidate
	return best_pt

func _find_skirmish_point(my_pos: Vector2, target_pos: Vector2, arena: ArenaGeometry) -> Vector2:
	var to_t: Vector2 = (target_pos - my_pos).normalized()
	var perp := Vector2(-to_t.y, to_t.x) * (1.0 if (rng.randi() % 2 == 0) else -1.0)
	var cand: Vector2 = my_pos + perp * 3.0
	if not arena.is_point_inside_solid(cand, 0.45):
		return cand
	var cand2: Vector2 = my_pos - perp * 3.0
	if not arena.is_point_inside_solid(cand2, 0.45):
		return cand2
	return my_pos

func _pick_flank_point(my_pos: Vector2, target_pos: Vector2, arena: ArenaGeometry) -> Vector2:
	if not arena.is_segment_walk_blocked(my_pos, target_pos, 0.35):
		var ideal_dist: float = 5.5
		var d: float = my_pos.distance_to(target_pos)
		if d > ideal_dist:
			return target_pos
		return _find_skirmish_point(my_pos, target_pos, arena)
	# Choose left or right flank around obstacle
	var to_t: Vector2 = (target_pos - my_pos).normalized()
	var side_l := Vector2(-to_t.y, to_t.x)
	var mid: Vector2 = (my_pos + target_pos) * 0.5
	var flank_l: Vector2 = arena.find_nearest_legal_point(mid + side_l * 4.5, 0.5)
	var flank_r: Vector2 = arena.find_nearest_legal_point(mid - side_l * 4.5, 0.5)
	return flank_l if my_pos.distance_to(flank_l) <= my_pos.distance_to(flank_r) else flank_r

func _set_nav_goal(my_pos: Vector2, goal: Vector2, arena: ArenaGeometry, tick: int) -> void:
	var legal_goal: Vector2 = arena.find_nearest_legal_point(goal, 0.45)
	if legal_goal.distance_to(nav_goal) > 1.0 or nav_path.is_empty():
		nav_goal = legal_goal
		nav_path = nav_graph.find_path(my_pos, nav_goal, arena)
		stuck_check_tick = tick
		stuck_best_dist = my_pos.distance_to(nav_goal)

func _compute_nav_move(me: NinjaController, arena: ArenaGeometry, tick: int) -> Vector2:
	if nav_path.is_empty():
		return Vector2.ZERO

	# Pop reached waypoints
	while not nav_path.is_empty() and me.pos.distance_to(nav_path[0]) < 0.55:
		nav_path.remove_at(0)
	if nav_path.is_empty():
		return Vector2.ZERO

	var dist_goal: float = me.pos.distance_to(nav_goal)
	if dist_goal < stuck_best_dist - 0.3:
		stuck_best_dist = dist_goal
		stuck_check_tick = tick
	elif tick - stuck_check_tick >= profile.get_stuck_ticks():
		# Reroute to reachable patrol point if stuck > 1s
		patrol_index = (patrol_index + 1) % nav_graph.patrol_points.size()
		nav_goal = nav_graph.patrol_points[patrol_index]
		nav_path = nav_graph.find_path(me.pos, nav_goal, arena)
		stuck_check_tick = tick
		stuck_best_dist = me.pos.distance_to(nav_goal)
		if nav_path.is_empty():
			return Vector2.ZERO

	var to_wp: Vector2 = nav_path[0] - me.pos
	return to_wp.normalized() if to_wp.length_squared() > 0.001 else Vector2.ZERO

func _look_along_nav(me: NinjaController) -> Vector2:
	if not nav_path.is_empty():
		var d: Vector2 = nav_path[0] - me.pos
		if d.length_squared() > 0.01:
			return d.normalized()
	return me.facing_dir

func _update_debug_info(tick: int, threat_resp: Dictionary) -> void:
	if not AppSettings.debug_overlay_enabled:
		return
	debug_info = {
		"behavior": String(current_behavior),
		"target_source": String(target_source),
		"enemy_visible": enemy_visible,
		"last_seen_pos": last_seen_pos,
		"last_seen_age_sec": CombatTypes.ticks_to_sec(maxi(0, tick - last_seen_tick)) if last_seen_tick >= 0 else -1.0,
		"heard_pos": heard_pos,
		"threat_count": observed_threats.size(),
		"react_delay_rem_ticks": int(threat_resp.get("react_delay_rem", 0)),
		"nav_path": nav_path.duplicate(),
	}
