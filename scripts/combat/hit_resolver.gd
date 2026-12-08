class_name HitResolver
extends RefCounted

## Sole authority for resolving contacts, directional guard, perfect parry,
## stamina budgets, projectile reflections (including volley grace, heavy guard-break,
## non-stealable wire stagger, and smoke payloads), melee stagger, and lethal deaths.

var tuning: CombatTuning
var friendly_fire: bool = false

func setup(p_tuning: CombatTuning, p_friendly_fire: bool = false) -> void:
	tuning = p_tuning
	friendly_fire = p_friendly_fire

func collect_melee_contacts(
	actors: Array[NinjaController],
	arena: ArenaGeometry
) -> Array[Dictionary]:
	var contacts: Array[Dictionary] = []
	for attacker: NinjaController in actors:
		if not attacker.is_alive():
			continue
		if attacker.state != CombatTypes.ActionState.ATTACK_ACTIVE:
			continue
		if attacker.attack_kind != CombatTypes.AttackKind.MELEE:
			continue

		var step: MeleeComboStep = attacker.get_current_melee_step()
		for target: NinjaController in actors:
			if target.actor_id == attacker.actor_id or not target.is_alive():
				continue
			if not friendly_fire and attacker.team_id > 0 and target.team_id == attacker.team_id:
				continue
			if arena.has_elevation() and absf(attacker.pos_y - target.pos_y) > ArenaGeometry.MELEE_MAX_HEIGHT_DIFF:
				continue
			if attacker.melee_hit_targets.has(target.actor_id):
				continue
			var check: Dictionary
			if step.shape == CombatTypes.MeleeShape.THRUST:
				check = arena.check_melee_thrust_hit(
					attacker.pos,
					attacker.locked_attack_dir,
					step.hit_range,
					step.thrust_width,
					target.pos,
					tuning.actor_radius
				)
			else:
				var arc_val: float = 360.0 if step.shape == CombatTypes.MeleeShape.RING else step.arc_deg
				check = arena.check_melee_sector_hit(
					attacker.pos,
					attacker.locked_attack_dir,
					step.hit_range,
					arc_val,
					target.pos,
					tuning.actor_radius
				)
			if check["hit"]:
				attacker.melee_hit_targets[target.actor_id] = true
				var incoming: Vector2 = (attacker.pos - target.pos)
				var incoming_dir: Vector2 = incoming.normalized() if incoming.length_squared() > 1e-8 else -attacker.locked_attack_dir
				contacts.append({
					"kind": &"melee",
					"tick_t": 0.0,
					"attack_id": attacker.current_attack_id,
					"attacker": attacker,
					"source_id": attacker.actor_id,
					"original_shooter_id": attacker.actor_id,
					"target": target,
					"weapon_id": &"katana",
					"contact_point": check["contact_point"],
					"incoming_dir": incoming_dir,
					"attack_dir": check["direction"],
					"melee_step": step,
					"clash_tier": step.clash_tier,
					"combo_step_idx": attacker.melee_combo_step,
				})
	return contacts

func resolve_contacts(
	contacts: Array[Dictionary],
	current_tick: int,
	round_id: int,
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem,
	actors: Array[NinjaController] = []
) -> Dictionary:
	contacts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta: float = float(a["tick_t"])
		var tb: float = float(b["tick_t"])
		if absf(ta - tb) > 1e-6:
			return ta < tb
		var aid_a: int = int(a["attack_id"])
		var aid_b: int = int(b["attack_id"])
		if aid_a != aid_b:
			return aid_a < aid_b
		var tid_a: int = (a["target"] as NinjaController).actor_id
		var tid_b: int = (b["target"] as NinjaController).actor_id
		return tid_a < tid_b
	)

	var events: Array[CombatEvent] = []
	var pending_lethal: Dictionary = {}
	var pending_stagger: Dictionary = {}
	var clash_points: Array[Vector2] = []

	for c: Dictionary in contacts:
		var target: NinjaController = c["target"]
		var target_tuning: CombatTuning = target.tuning if target.tuning != null else tuning
		var guard_cos_limit: float = cos(deg_to_rad(target.get_effective_guard_arc_deg() * 0.5)) - 1e-5
		var kind: StringName = c["kind"]
		var is_proj: bool = (kind == &"projectile")
		var is_aoe: bool = (kind == &"aoe_blast")
		var proj: ProjectileSystem.ProjectileData = c.get("projectile", null)

		if pending_lethal.has(target.actor_id):
			if is_proj and proj != null:
				if proj.is_wire:
					if proj.wire_phase == 0:
						proj_sys.anchor_wire_projectile(proj, c["contact_point"], arena)
				else:
					proj.alive = false
			continue

		var incoming_dir: Vector2 = (c["incoming_dir"] as Vector2).normalized()
		var stamina_before: float = target.stamina

		var ev := CombatEvent.new()
		ev.tick = current_tick
		ev.round_id = round_id
		ev.attack_id = int(c["attack_id"])
		ev.source_id = int(c["source_id"])
		ev.target_id = target.actor_id
		ev.weapon_id = c["weapon_id"]
		ev.original_shooter_id = int(c["original_shooter_id"])
		ev.contact_point = c["contact_point"]
		ev.attack_direction = c["attack_dir"]
		ev.stamina_before = stamina_before
		if is_proj and proj != null:
			ev.bounce_count = proj.bounce_count
			ev.parry_count = proj.parry_count

		var is_melee_contact: bool = (not is_proj and not is_aoe)
		var is_unblockable_proj: bool = (is_proj and proj != null and proj.unblockable)
		var def_step: MeleeComboStep = target.get_current_melee_step()
		var def_mode: CombatTypes.MeleeDeflectMode = target.get_active_melee_deflect_mode(current_tick)
		var melee_parry_arc: float = target.get_effective_melee_deflect_arc_deg()
		var melee_parry_cos_limit: float = -2.0 if melee_parry_arc >= 359.5 else (cos(deg_to_rad(melee_parry_arc * 0.5)) - 1e-5)
		var clash_mode: CombatTypes.MeleeDeflectMode = target.get_melee_clash_deflect_mode(current_tick)
		var clash_arc: float = target.get_melee_clash_arc_deg()
		var clash_cos_limit: float = -2.0 if clash_arc >= 359.5 else (cos(deg_to_rad(clash_arc * 0.5)) - 1e-5)
		var is_sibling_volley_parry: bool = (
			is_proj and proj != null and not is_unblockable_proj
			and proj.volley_group_id > 0
			and target.guard_parry_group_id == proj.volley_group_id
			and current_tick <= target.guard_parry_group_expire_tick
			and (target.state == CombatTypes.ActionState.ATTACK_WINDUP or target.state == CombatTypes.ActionState.ATTACK_ACTIVE)
			and target.attack_kind == CombatTypes.AttackKind.MELEE
		)
		var melee_facing: Vector2 = target.locked_attack_dir.normalized() if target.locked_attack_dir.length_squared() > 1e-6 else target.facing_dir.normalized()
		var in_melee_angle: bool = melee_facing.dot(incoming_dir) >= melee_parry_cos_limit
		var in_clash_angle: bool = melee_facing.dot(incoming_dir) >= clash_cos_limit
		var can_melee_clash: bool = (clash_mode != CombatTypes.MeleeDeflectMode.NONE) and in_clash_angle
		var can_melee_clash_parry: bool = (
			(clash_mode == CombatTypes.MeleeDeflectMode.PARRY or clash_mode == CombatTypes.MeleeDeflectMode.PRECISE_PARRY)
			and in_clash_angle
		)
		var can_melee_parry: bool = (
			not is_unblockable_proj
			and (target.is_in_melee_parry_window(current_tick) or is_sibling_volley_parry)
			and in_melee_angle
		)
		var can_melee_deflect_drop: bool = (
			not is_unblockable_proj
			and def_mode == CombatTypes.MeleeDeflectMode.DEFLECT_DROP
			and in_melee_angle
		)
		var can_melee_active_shatter: bool = (
			not is_unblockable_proj
			and def_mode == CombatTypes.MeleeDeflectMode.ACTIVE_SHATTER_LIGHT
			and in_melee_angle
		)
		var throw_facing: Vector2 = target.locked_base_aim_dir.normalized() if target.locked_base_aim_dir.length_squared() > 1e-6 else target.facing_dir.normalized()
		var can_throw_block: bool = (
			(is_proj or is_aoe)
			and not is_unblockable_proj
			and target.is_in_throw_block_window(current_tick)
			and throw_facing.dot(incoming_dir) >= guard_cos_limit
		)

		if is_melee_contact and can_melee_clash:
			# 4-Tier Melee Clash Resolution (Tier 1: 2nd sweep < Tier 2: 1st slash < Tier 3: 3rd thrust < Tier 4: 4th 360 finisher)
			# Preserved even without 御镖护腕 so katana-vs-katana clashes stay fair!
			var attacker: NinjaController = c["attacker"]
			var atk_step: MeleeComboStep = c.get("melee_step", null) as MeleeComboStep
			if atk_step == null:
				atk_step = attacker.get_current_melee_step()
			var atk_tier: int = atk_step.clash_tier
			var def_tier: int = def_step.clash_tier

			if atk_tier >= 4 and def_tier < 4:
				# Step 4 (残月回旋斩) Guard Crush! Only 1st/3rd parry windows can endure with 20 stamina + knockback + stagger; 2nd light sweep is cut down!
				if can_melee_clash_parry:
					var crush_cost: float = atk_step.crush_guard_stamina_cost
					if target.spend_stamina(crush_cost, current_tick):
						target.guard_parry_used = true
						target.guard_blocked_this_hold = true
						ev.outcome = CombatTypes.HitOutcome.BLOCKED
						ev.stamina_after = target.stamina
						ev.extra_tag = &"melee_crush_block"
						clash_points.append(ev.contact_point)
						target.pos = arena.move_circle_slide(target.pos, (c["attack_dir"] as Vector2).normalized() * atk_step.crush_knockback_dist, tuning.actor_radius, [])
						_queue_stagger(pending_stagger, target, atk_step.get_clash_win_stagger_ticks())
						events.append(ev)
					else:
						ev.outcome = CombatTypes.HitOutcome.LETHAL
						ev.stamina_after = target.stamina
						ev.required_stamina = crush_cost
						ev.extra_tag = &"melee_crush_stamina_fail"
						pending_lethal[target.actor_id] = target
						events.append(ev)
				else:
					ev.outcome = CombatTypes.HitOutcome.LETHAL
					ev.stamina_after = target.stamina
					ev.extra_tag = &"melee_crush_break"
					pending_lethal[target.actor_id] = target
					events.append(ev)
			elif atk_tier > def_tier:
				# Higher-tier clash (e.g., Step 3 Thrust vs Step 1/2, or Step 1 vs Step 2): overpowers defender into stagger!
				target.guard_blocked_this_hold = true
				ev.outcome = CombatTypes.HitOutcome.BLOCKED
				ev.stamina_after = target.stamina
				ev.extra_tag = &"melee_clash_overpower"
				clash_points.append(ev.contact_point)
				target.pos = arena.move_circle_slide(target.pos, (c["attack_dir"] as Vector2).normalized() * 0.30, tuning.actor_radius, [])
				_queue_stagger(pending_stagger, target, atk_step.get_clash_win_stagger_ticks())
				events.append(ev)
			else:
				# Equal or higher defender tier: defender parries/clashes attacker into stagger!
				var p_cost_m: float = 0.0 if (def_mode == CombatTypes.MeleeDeflectMode.PRECISE_PARRY or def_mode == CombatTypes.MeleeDeflectMode.ACTIVE_SHATTER_LIGHT or target.has_mirror_empowered_parry()) else def_step.deflect_stamina_cost
				if target.spend_stamina(p_cost_m, current_tick):
					if target.has_mirror_empowered_parry():
						target.consume_mirror_empowered_parry()
					target.guard_parry_used = true
					target.guard_parry_succeeded_this_hold = true
					ev.outcome = CombatTypes.HitOutcome.PARRIED
					ev.stamina_after = target.stamina
					ev.extra_tag = &"melee_clash_parry"
					clash_points.append(ev.contact_point)
					_queue_stagger(pending_stagger, attacker, def_step.get_clash_win_stagger_ticks())
					events.append(ev)
				else:
					ev.outcome = CombatTypes.HitOutcome.LETHAL
					ev.stamina_after = target.stamina
					ev.required_stamina = p_cost_m
					ev.extra_tag = &"parry_stamina_fail"
					pending_lethal[target.actor_id] = target
					events.append(ev)
		elif can_melee_parry:
			if is_sibling_volley_parry:
				# Sibling dart from same spread/pincer volley parried for 0 extra stamina!
				target.guard_parry_succeeded_this_hold = true
				ev.outcome = CombatTypes.HitOutcome.PARRIED
				ev.stamina_after = target.stamina
				clash_points.append(ev.contact_point)
				_apply_projectile_parry(proj, target, current_tick, arena, proj_sys, incoming_dir, actors, pending_stagger, ev, def_step.reflect_speed_mult)
				events.append(ev)
			else:
				var mirror_emp: bool = target.has_mirror_empowered_parry()
				var is_heavy_threat: bool = (
					(is_proj and proj != null and proj.block_stamina_cost_override >= 45.0)
					or is_aoe
				)
				var is_precise: bool = (def_mode == CombatTypes.MeleeDeflectMode.PRECISE_PARRY)
				var base_p_cost: float = 0.0 if is_precise else (target_tuning.heavy_parry_stamina_cost if is_heavy_threat else def_step.deflect_stamina_cost)
				var p_cost: float = 0.0 if mirror_emp else base_p_cost
				if target.spend_stamina(p_cost, current_tick):
					var reflect_spd_mult: float = def_step.reflect_speed_mult * (target.consume_mirror_empowered_parry() if mirror_emp else 1.0)
					target.guard_parry_used = true
					target.guard_parry_succeeded_this_hold = true
					if is_proj and proj != null and proj.volley_group_id > 0:
						target.guard_parry_group_id = proj.volley_group_id
						target.guard_parry_group_expire_tick = current_tick + 8
					ev.outcome = CombatTypes.HitOutcome.PARRIED
					ev.stamina_after = target.stamina
					clash_points.append(ev.contact_point)
					if is_proj and proj != null:
						_apply_projectile_parry(proj, target, current_tick, arena, proj_sys, incoming_dir, actors, pending_stagger, ev, reflect_spd_mult)
						if is_precise and ev.extra_tag == &"parry_reflect":
							ev.extra_tag = &"precise_parry_reflect"
						if is_heavy_threat:
							target.pos = arena.move_circle_slide(target.pos, (c["attack_dir"] as Vector2).normalized() * 0.35, tuning.actor_radius, [])
						if arena.is_point_on_ice(target.pos):
							target.trigger_ice_parry_slide(-incoming_dir)
					elif is_aoe:
						_apply_aoe_parry_counter(c, target, current_tick, arena, proj_sys, ev, reflect_spd_mult)
						target.pos = arena.move_circle_slide(target.pos, (c["attack_dir"] as Vector2).normalized() * 0.35, tuning.actor_radius, [])
						if arena.is_point_on_ice(target.pos):
							target.trigger_ice_parry_slide(-incoming_dir)
					events.append(ev)
				else:
					ev.outcome = CombatTypes.HitOutcome.LETHAL
					ev.stamina_after = target.stamina
					ev.required_stamina = p_cost
					ev.extra_tag = &"parry_stamina_fail"
					_capture_lethal_trail(ev, proj)
					pending_lethal[target.actor_id] = target
					if is_proj and proj != null:
						_finish_lethal_projectile(proj, ev.contact_point, current_tick, arena, proj_sys)
					events.append(ev)
		elif can_melee_deflect_drop and (is_proj or is_aoe):
			# Step 2 (反手横薙) OR bare-blade emergency swat (without 御镖护腕): knocks projectile down into pickup (never reflects!)
			var is_heavy_d: bool = (is_proj and proj != null and proj.block_stamina_cost_override >= 40.0) or is_aoe
			var base_deflect_cost: float = def_step.deflect_stamina_cost if target.has_guard_bracer else LoadoutGear.NO_BRACER_DEFLECT_STAMINA_COST
			var req_d_stam: float = (25.0 if is_heavy_d else base_deflect_cost)
			if is_aoe:
				req_d_stam = float(c.get("block_stamina_cost", 45.0))
			if target.spend_stamina(req_d_stam, current_tick):
				target.guard_blocked_this_hold = true
				ev.outcome = CombatTypes.HitOutcome.BLOCKED
				ev.stamina_after = target.stamina
				ev.extra_tag = &"melee_sweep_deflect" if target.has_guard_bracer else &"bare_blade_deflect"
				clash_points.append(ev.contact_point)
				if is_proj and proj != null:
					if is_heavy_d:
						target.pos = arena.move_circle_slide(target.pos, (c["attack_dir"] as Vector2).normalized() * 0.35, tuning.actor_radius, [])
					if proj.is_wire:
						var safe_d_dist: float = tuning.actor_radius + proj.radius + 0.12
						proj_sys.anchor_wire_projectile(proj, target.pos + incoming_dir * safe_d_dist, arena)
					else:
						proj.alive = false
						var pk_d_pos: Vector2 = arena.find_nearest_legal_point(ev.contact_point + incoming_dir * 0.36, 0.32)
						if proj.smoke_radius > 0.1:
							proj_sys.spawn_smoke_cloud(pk_d_pos, proj.smoke_start_radius, proj.smoke_radius, proj.smoke_duration_ticks, current_tick, proj.current_owner_id, proj.smoke_speed_mult, proj.smoke_parry_bonus_ticks)
						proj_sys.spawn_pickup(proj.weapon_id, pk_d_pos, current_tick)
				elif is_aoe:
					target.pos = arena.move_circle_slide(target.pos, (c["attack_dir"] as Vector2).normalized() * 0.55, tuning.actor_radius, [])
					ev.extra_tag = &"aoe_blocked"
				events.append(ev)
			else:
				ev.outcome = CombatTypes.HitOutcome.LETHAL
				ev.stamina_after = target.stamina
				ev.required_stamina = req_d_stam
				ev.extra_tag = &"block_stamina_fail"
				_capture_lethal_trail(ev, proj)
				pending_lethal[target.actor_id] = target
				if is_proj and proj != null:
					_finish_lethal_projectile(proj, ev.contact_point, current_tick, arena, proj_sys)
				events.append(ev)
		elif can_melee_active_shatter and is_proj and proj != null and proj.block_stamina_cost_override < 40.0:
			# Step 4 (残月回旋斩) ACTIVE-only 360° blade wheel shatters light projectiles into floor pickups (0 stamina; heavy/AOE bypasses!)
			ev.outcome = CombatTypes.HitOutcome.BLOCKED
			ev.stamina_after = target.stamina
			ev.extra_tag = &"melee_ring_shatter"
			clash_points.append(ev.contact_point)
			if proj.is_wire:
				var safe_s_dist: float = tuning.actor_radius + proj.radius + 0.12
				proj_sys.anchor_wire_projectile(proj, target.pos + incoming_dir * safe_s_dist, arena)
			else:
				proj.alive = false
				var pk_s_pos: Vector2 = arena.find_nearest_legal_point(ev.contact_point + incoming_dir * 0.42, 0.32)
				if proj.smoke_radius > 0.1:
					proj_sys.spawn_smoke_cloud(pk_s_pos, proj.smoke_start_radius, proj.smoke_radius, proj.smoke_duration_ticks, current_tick, proj.current_owner_id, proj.smoke_speed_mult, proj.smoke_parry_bonus_ticks)
				proj_sys.spawn_pickup(proj.weapon_id, pk_s_pos, current_tick)
			events.append(ev)
		elif can_throw_block:
			var req_stam: float = target_tuning.block_stamina_cost
			if is_proj and proj != null and proj.block_stamina_cost_override > 0.0:
				req_stam = proj.block_stamina_cost_override
			elif is_aoe:
				req_stam = float(c.get("block_stamina_cost", 45.0))
			if target.spend_stamina(req_stam, current_tick):
				target.guard_blocked_this_hold = true
				ev.outcome = CombatTypes.HitOutcome.BLOCKED
				ev.stamina_after = target.stamina
				clash_points.append(ev.contact_point)
				if is_proj and proj != null:
					# Heavy fuma shuriken knocks defender back on throw-deflect block
					if proj.block_stamina_cost_override >= 40.0:
						var kb_dist: float = 0.55 if proj.block_stamina_cost_override >= 60.0 else 0.35
						target.pos = arena.move_circle_slide(target.pos, (c["attack_dir"] as Vector2).normalized() * kb_dist, tuning.actor_radius, [])
					if proj.is_wire:
						var safe_b_dist: float = tuning.actor_radius + proj.radius + 0.12
						proj_sys.anchor_wire_projectile(proj, target.pos + incoming_dir * safe_b_dist, arena)
					else:
						proj.alive = false
						var pk_pos: Vector2 = arena.find_nearest_legal_point(
							ev.contact_point + incoming_dir * 0.36,
							0.32
						)
						if proj.smoke_radius > 0.1:
							proj_sys.spawn_smoke_cloud(pk_pos, proj.smoke_start_radius, proj.smoke_radius, proj.smoke_duration_ticks, current_tick, proj.current_owner_id, proj.smoke_speed_mult, proj.smoke_parry_bonus_ticks)
						proj_sys.spawn_pickup(proj.weapon_id, pk_pos, current_tick)
				elif is_aoe:
					var kb_aoe: float = 0.65 if bool(c.get("is_charged", false)) else 0.50
					target.pos = arena.move_circle_slide(target.pos, (c["attack_dir"] as Vector2).normalized() * kb_aoe, tuning.actor_radius, [])
					ev.extra_tag = &"aoe_blocked"
				events.append(ev)
			else:
				ev.outcome = CombatTypes.HitOutcome.LETHAL
				ev.stamina_after = target.stamina
				ev.required_stamina = req_stam
				ev.extra_tag = &"block_stamina_fail"
				_capture_lethal_trail(ev, proj)
				pending_lethal[target.actor_id] = target
				if is_proj and proj != null:
					_finish_lethal_projectile(proj, ev.contact_point, current_tick, arena, proj_sys)
				events.append(ev)
		else:
			ev.outcome = CombatTypes.HitOutcome.LETHAL
			ev.stamina_after = target.stamina
			if is_unblockable_proj and (def_mode != CombatTypes.MeleeDeflectMode.NONE or target.is_in_throw_block_window(current_tick) or target.state == CombatTypes.ActionState.GUARD):
				ev.extra_tag = &"unblockable_bypass"
			elif def_mode != CombatTypes.MeleeDeflectMode.NONE or target.is_in_throw_block_window(current_tick):
				ev.extra_tag = &"guard_angle_bypass"
				var active_f: Vector2 = melee_facing if def_mode != CombatTypes.MeleeDeflectMode.NONE else throw_facing
				var active_arc: float = melee_parry_arc if def_mode != CombatTypes.MeleeDeflectMode.NONE else target.get_effective_guard_arc_deg()
				var ang_deg: float = rad_to_deg(acos(clampf(active_f.dot(incoming_dir), -1.0, 1.0)))
				ev.guard_angle_error_deg = maxf(0.0, ang_deg - active_arc * 0.5)
			elif is_aoe:
				ev.extra_tag = &"aoe_blast"
			_capture_lethal_trail(ev, proj)
			pending_lethal[target.actor_id] = target
			if is_proj and proj != null:
				_finish_lethal_projectile(proj, ev.contact_point, current_tick, arena, proj_sys)
			events.append(ev)

	# Batch commit: Death ALWAYS takes priority over Stagger
	# Exception: Substitute Doll (替身木偶) item auto-negates a lethal hit inside this authoritative resolver!
	var lethal_ids: Array[int] = []
	var substituted_ids: Dictionary = {}
	for aid: int in pending_lethal.keys():
		var dead_actor: NinjaController = pending_lethal[aid]
		if dead_actor.is_in_substitute_grace(current_tick):
			substituted_ids[aid] = true
			continue
		if dead_actor.substitute_dolls > 0:
			var sub_res: Dictionary = dead_actor.consume_substitute_doll(current_tick, arena)
			if bool(sub_res.get("triggered", false)):
				substituted_ids[aid] = true
				continue
		dead_actor.apply_death(current_tick)
		lethal_ids.append(aid)

	if not substituted_ids.is_empty():
		for ev_sub: CombatEvent in events:
			if ev_sub != null and ev_sub.outcome == CombatTypes.HitOutcome.LETHAL and substituted_ids.has(ev_sub.target_id):
				ev_sub.outcome = CombatTypes.HitOutcome.BLOCKED
				ev_sub.extra_tag = &"substitute_doll"

	for aid: int in pending_stagger.keys():
		if pending_lethal.has(aid):
			continue
		var stag_entry: Dictionary = pending_stagger[aid]
		var stag_actor: NinjaController = stag_entry["actor"]
		var stag_ticks: int = int(stag_entry["ticks"])
		stag_actor.apply_stagger(current_tick, stag_ticks)

	proj_sys.prune_dead()
	return {
		"events": events,
		"lethal_actor_ids": lethal_ids,
		"clash_points": clash_points,
	}

func _queue_stagger(pending_stagger: Dictionary, actor: NinjaController, ticks: int) -> void:
	if actor == null:
		return
	if pending_stagger.has(actor.actor_id):
		var prev_ticks: int = int((pending_stagger[actor.actor_id] as Dictionary)["ticks"])
		if ticks > prev_ticks:
			(pending_stagger[actor.actor_id] as Dictionary)["ticks"] = ticks
	else:
		pending_stagger[actor.actor_id] = {"actor": actor, "ticks": ticks}

func _capture_lethal_trail(ev: CombatEvent, proj: ProjectileSystem.ProjectileData) -> void:
	if proj == null:
		return
	ev.lethal_trail = proj.trail_points.duplicate()
	if ev.lethal_trail.is_empty() or ev.lethal_trail[ev.lethal_trail.size() - 1].distance_squared_to(ev.contact_point) > 0.001:
		ev.lethal_trail.append(ev.contact_point)

func _finish_lethal_projectile(
	proj: ProjectileSystem.ProjectileData,
	contact_pt: Vector2,
	current_tick: int,
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem
) -> void:
	if proj == null:
		return
	if proj.is_wire:
		# Wire kunai NEVER drops on kill: outbound anchors at kill site for instant 2nd-press grapple/reel;
		# reeling wire continues cleanly back into thrower's hand!
		if proj.wire_phase == 0:
			proj_sys.anchor_wire_projectile(proj, contact_pt, arena)
		return
	_drop_lethal_pickup(proj, contact_pt, current_tick, arena, proj_sys)
	proj.alive = false

func _drop_lethal_pickup(
	proj: ProjectileSystem.ProjectileData,
	contact_pt: Vector2,
	current_tick: int,
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem
) -> void:
	if proj == null or proj.is_split_child:
		return
	var pk_pos: Vector2 = arena.find_nearest_legal_point(contact_pt, 0.32)
	if proj.smoke_radius > 0.1:
		proj_sys.spawn_smoke_cloud(pk_pos, proj.smoke_start_radius, proj.smoke_radius, proj.smoke_duration_ticks, current_tick, proj.current_owner_id, proj.smoke_speed_mult, proj.smoke_parry_bonus_ticks)
	proj_sys.spawn_pickup(proj.weapon_id, pk_pos, current_tick)

func _apply_projectile_parry(
	proj: ProjectileSystem.ProjectileData,
	defender: NinjaController,
	current_tick: int,
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem,
	incoming_dir: Vector2,
	actors: Array[NinjaController],
	pending_stagger: Dictionary,
	ev: CombatEvent,
	reflect_speed_mult: float = 1.0
) -> void:
	# Non-stealable tethered weapons (Wire Kunai): CANNOT change ownership and NEVER drop!
	# Perfect parry pins kunai safely onto the ground still tethered, and jolts thrower into 0.25s stagger!
	if not proj.can_be_parry_reflected:
		if proj.is_wire:
			var safe_p_dist: float = tuning.actor_radius + proj.radius + 0.12
			proj_sys.anchor_wire_projectile(proj, defender.pos + incoming_dir * safe_p_dist, arena)
		else:
			proj.alive = false
			var pk_w: Vector2 = arena.find_nearest_legal_point(defender.pos + incoming_dir * 0.42, 0.32)
			proj_sys.spawn_pickup(proj.weapon_id, pk_w, current_tick)
		for a: NinjaController in actors:
			if a.actor_id == proj.original_shooter_id and a.is_alive():
				_queue_stagger(pending_stagger, a, tuning.get_melee_stagger_ticks())
				break
		ev.extra_tag = &"wire_parry_snap"
		return

	proj.parry_count += 1
	ev.parry_count = proj.parry_count
	if proj.parry_count > tuning.max_parry_reflections:
		proj.alive = false
		var pk_pos: Vector2 = arena.find_nearest_legal_point(defender.pos + incoming_dir * 0.42, 0.32)
		proj_sys.spawn_pickup(proj.weapon_id, pk_pos, current_tick)
		ev.extra_tag = &"parry_limit_destroy"
		return

	var reflect_dir: Vector2 = defender.facing_dir.normalized()
	if proj.volley_group_id > 0 and absf(proj.volley_angle_offset_rad) > 0.001:
		reflect_dir = reflect_dir.rotated(proj.volley_angle_offset_rad).normalized()

	var spawn_dist: float = tuning.actor_radius + proj.radius + 0.04
	var reflect_pos: Vector2 = defender.pos + reflect_dir * spawn_dist

	if arena.is_segment_blocked(defender.pos, reflect_pos, proj.radius) or arena.is_point_inside_solid(reflect_pos, proj.radius):
		proj.alive = false
		var pk_pos2: Vector2 = arena.find_nearest_legal_point(defender.pos + incoming_dir * 0.42, 0.32)
		proj_sys.spawn_pickup(proj.weapon_id, pk_pos2, current_tick)
		ev.extra_tag = &"parry_wall_destroy"
		return

	proj.current_owner_id = defender.actor_id
	proj.owner_team_id = defender.team_id
	proj.dir = reflect_dir
	proj.pos = reflect_pos
	proj.prev_pos = reflect_pos
	proj.pos_y = defender.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
	proj.prev_pos_y = proj.pos_y
	if arena.has_elevation():
		var target_py: float = defender.live_aim_world_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
		var parry_dist: float = maxf(defender.live_aim_distance, 1.0)
		proj.slope_y = clampf((target_py - proj.pos_y) / parry_dist, -1.0, 1.0)
	else:
		proj.slope_y = 0.0
	if reflect_speed_mult > 1.001:
		proj.speed = minf(44.0, proj.speed * reflect_speed_mult)
	# Reflected special projectiles become clean direct counter-shots while preserving speed, heavy power, & ricochet bounces!
	proj.curve_ticks_remaining = 0
	proj.curve_angular_speed_rad = 0.0
	proj.is_boomerang = false
	proj.is_delayed = false
	proj.is_split = false
	if proj.is_heavy_saw:
		proj.heavy_saw_active = false
		proj.heavy_saw_linger_ticks = 33
		proj.speed = maxf(proj.speed, 15.5)
		proj.remaining_distance = maxf(proj.remaining_distance, 10.0)
	proj.has_left_owner = false
	proj.defer_move_until_tick = current_tick + 1
	proj.trail_points.clear()
	proj.trail_heights.clear()
	proj.trail_points.append(reflect_pos)
	proj.trail_heights.append(proj.pos_y)
	ev.extra_tag = &"parry_reflect"

## Converts a perfect-parried Meteor AOE shockwave into a blazing 22m/s horizontal counter blade
## fired straight along defender.facing_dir, conserving total round ammo by reclaiming the crater pickup!
func _apply_aoe_parry_counter(
	c: Dictionary,
	defender: NinjaController,
	current_tick: int,
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem,
	ev: CombatEvent,
	reflect_speed_mult: float = 1.0
) -> void:
	ev.parry_count = 1
	ev.extra_tag = &"aoe_parry_counter"
	var reflect_dir: Vector2 = defender.facing_dir.normalized()
	var counter_r: float = 0.11
	var spawn_dist: float = tuning.actor_radius + counter_r + 0.04
	var reflect_pos: Vector2 = defender.pos + reflect_dir * spawn_dist
	if arena.is_segment_blocked(defender.pos, reflect_pos, counter_r) or arena.is_point_inside_solid(reflect_pos, counter_r):
		return

	var wid: StringName = c.get("weapon_id", &"meteor")
	var blast_center: Vector2 = c.get("blast_center", ev.contact_point)
	# Reclaim the freshly dropped crater pickup so total blade count stays strictly conserved
	var reclaimed: bool = proj_sys.consume_pickup_near(wid, blast_center, 0.85)

	var cp := ProjectileSystem.ProjectileData.new()
	cp.attack_id = int(c.get("attack_id", 0)) * 100 + defender.actor_id
	cp.weapon_id = wid
	cp.original_shooter_id = int(c.get("original_shooter_id", 0))
	cp.current_owner_id = defender.actor_id
	cp.owner_team_id = defender.team_id
	cp.pos = reflect_pos
	cp.prev_pos = reflect_pos
	cp.pos_y = defender.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
	cp.prev_pos_y = cp.pos_y
	if arena.has_elevation():
		var target_py_a: float = defender.live_aim_world_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
		var parry_dist_a: float = maxf(defender.live_aim_distance, 1.0)
		cp.slope_y = clampf((target_py_a - cp.pos_y) / parry_dist_a, -1.0, 1.0)
	else:
		cp.slope_y = 0.0
	cp.dir = reflect_dir
	cp.trail_heights.append(cp.pos_y)
	cp.speed = minf(42.0, 22.0 * reflect_speed_mult)
	cp.radius = counter_r
	cp.base_flight_radius = counter_r
	cp.radius_scale = 1.25
	cp.remaining_distance = 18.0
	cp.max_distance = 18.0
	cp.block_stamina_cost_override = 45.0
	cp.parry_count = 1
	cp.is_lob_aoe = false
	cp.is_charged = bool(c.get("is_charged", false))
	# If multiple defenders simultaneously parried the same blast, only the first one owns the real pickup blade
	cp.is_split_child = not reclaimed
	cp.has_left_owner = false
	cp.defer_move_until_tick = current_tick + 1
	cp.alive = true
	cp.trail_points.append(reflect_pos)
	proj_sys.projectiles.append(cp)
