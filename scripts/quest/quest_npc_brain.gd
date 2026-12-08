class_name QuestNpcBrain
extends RefCounted

## Fair CombatCommand-driven brains for Quest dummies, rhythmic instructors,
## tactical co-op allies (Sakura / Ronin), and skirmish enemies.
## Strictly obeys identical 60Hz rules, stamina, ammo, reaction delay, and one-hit-kill!

var actor_id: int = 2
var brain_kind: StringName = &"dummy_static"
var patrol_a: Vector2 = Vector2.ZERO
var patrol_b: Vector2 = Vector2.ZERO
var _patrol_to_b: bool = true
var guard_dir: Vector2 = Vector2(0.0, 1.0)
var fire_interval_ticks: int = 110
var _last_fire_tick: int = -1000
var _ai_ctrl: AIController = null
var _ally_suppressive_cooldown_tick: int = 0

func setup(spec: Dictionary, arena: ArenaGeometry, seed_val: int) -> void:
	actor_id = int(spec.get("id", 2))
	brain_kind = spec.get("brain", &"dummy_static")
	patrol_a = spec.get("patrol_a", spec.get("pos", Vector2.ZERO))
	patrol_b = spec.get("patrol_b", patrol_a)
	guard_dir = (spec.get("guard_dir", Vector2(0.0, 1.0)) as Vector2).normalized()
	fire_interval_ticks = int(spec.get("fire_interval_ticks", 110))
	_last_fire_tick = -40
	_patrol_to_b = true
	_ally_suppressive_cooldown_tick = 0

	if brain_kind == &"ally_coop" or brain_kind == &"enemy_skirmish":
		var base_prof: AIProfile = load("res://data/ai/chunin_akakiba.tres") if ResourceLoader.exists("res://data/ai/chunin_akakiba.tres") else AIProfile.new()
		var prof: AIProfile = base_prof.duplicate() as AIProfile
		# Co-op ally stays sharp defensively so they don't die instantaneously on open
		var mult: float = float(spec.get("reaction_mult", 1.05 if brain_kind == &"ally_coop" else 1.32))
		prof.reaction_delay_min_sec = clampf(prof.reaction_delay_min_sec * mult, 0.25, 0.65)
		prof.reaction_delay_max_sec = clampf(prof.reaction_delay_max_sec * mult, prof.reaction_delay_min_sec + 0.05, 0.80)
		_ai_ctrl = AIController.new()
		_ai_ctrl.setup(prof, arena, seed_val + actor_id * 37)

func reset_for_round(current_tick: int, seed_val: int) -> void:
	_last_fire_tick = current_tick - 35
	_patrol_to_b = true
	_ally_suppressive_cooldown_tick = current_tick
	if _ai_ctrl != null:
		_ai_ctrl.reset_for_round(current_tick, seed_val + actor_id * 53)

func compute_command(me: NinjaController, match_ctrl: MatchController) -> CombatCommand:
	var cmd := CombatCommand.new()
	if me == null or not me.is_alive() or match_ctrl.phase != CombatTypes.MatchPhase.ACTIVE:
		return cmd

	match brain_kind:
		&"dummy_static", &"idle_watch":
			var p: NinjaController = match_ctrl.player_actor
			if p != null and p.is_alive():
				var d: Vector2 = p.pos - me.pos
				cmd.aim = d.normalized() if d.length_squared() > 0.001 else me.facing_dir
			else:
				cmd.aim = me.facing_dir
			return cmd

		&"dummy_patrol":
			var target_pt: Vector2 = patrol_b if _patrol_to_b else patrol_a
			var to_pt: Vector2 = target_pt - me.pos
			if to_pt.length() < 0.35:
				_patrol_to_b = not _patrol_to_b
				target_pt = patrol_b if _patrol_to_b else patrol_a
				to_pt = target_pt - me.pos
			if to_pt.length_squared() > 0.001:
				cmd.move = to_pt.normalized() * 0.58
			var p2: NinjaController = match_ctrl.player_actor
			if p2 != null and p2.is_alive():
				var d2: Vector2 = p2.pos - me.pos
				cmd.aim = d2.normalized() if d2.length_squared() > 0.001 else Vector2(0.0, 1.0)
			else:
				cmd.aim = Vector2(0.0, 1.0)
			return cmd

		&"dummy_guard":
			cmd.aim = guard_dir
			if match_ctrl.sim_tick % 48 == 0:
				cmd.melee_pressed = true
			return cmd

		&"instructor_shoot":
			var p3: NinjaController = match_ctrl.player_actor
			if p3 == null or not p3.is_alive():
				cmd.aim = Vector2(0.0, 1.0)
				return cmd
			var to_p: Vector2 = p3.pos - me.pos
			var dir_p: Vector2 = to_p.normalized() if to_p.length_squared() > 0.001 else Vector2(0.0, 1.0)
			cmd.aim = dir_p
			cmd.aim_distance = to_p.length()
			# Keep instructor stocked with training shurikens while firing rhythmic telegraphed shots
			if me.ammo <= 0:
				me.ammo = 2
			if match_ctrl.sim_tick - _last_fire_tick >= fire_interval_ticks:
				_last_fire_tick = match_ctrl.sim_tick
				cmd.throw_pressed = true
			return cmd

		&"ally_coop":
			return _compute_ally_coop(me, match_ctrl)

		&"enemy_skirmish":
			if _ai_ctrl == null:
				return cmd
			var best_target: NinjaController = _pick_nearest_hostile(me, match_ctrl)
			if best_target == null:
				return cmd
			return _ai_ctrl.compute_command(me, best_target, match_ctrl)

	return cmd

## Tactical Co-op Ally:
## 1) Splits targets cleanly when 2 hostiles are alive (pincer pressure instead of crowding player's target)
## 2) When only 1 hostile remains & player is alive and within 10.5m, adopts a flanking/suppressive cadence
##    so the player gets the heroic finishing kill rather than watching the AI steal every final blow!
func _compute_ally_coop(me: NinjaController, match_ctrl: MatchController) -> CombatCommand:
	var cmd := CombatCommand.new()
	if _ai_ctrl == null:
		return cmd
	var hostiles: Array[NinjaController] = _get_live_hostiles(me, match_ctrl)
	var player: NinjaController = match_ctrl.player_actor
	if hostiles.is_empty():
		# Regroup gracefully beside player after victory
		if player != null and player.is_alive():
			var to_p: Vector2 = player.pos - me.pos
			cmd.aim = to_p.normalized() if to_p.length_squared() > 0.01 else me.facing_dir
			if to_p.length() > 2.8:
				cmd.move = to_p.normalized() * 0.65
		return cmd

	# Pick flank target: if 2+ hostiles exist and player is alive, prefer the hostile FURTHER from player
	# (unless one is actively threatening the ally at < 4.5m).
	var target: NinjaController = hostiles[0]
	if hostiles.size() >= 2 and player != null and player.is_alive():
		var best_score: float = -1e9
		for h: NinjaController in hostiles:
			var d_me: float = me.pos.distance_to(h.pos)
			var d_pl: float = player.pos.distance_to(h.pos)
			var sc: float = d_pl * 1.15 - d_me * 0.65
			if d_me < 4.2:
				sc += 8.0 # Self-defense priority
			if sc > best_score:
				best_score = sc
				target = h
	else:
		target = _pick_nearest_hostile(me, match_ctrl)

	var ai_cmd: CombatCommand = _ai_ctrl.compute_command(me, target, match_ctrl)

	# Hero Spotlight Restraint: on final remaining enemy while player is healthy & nearby,
	# throttle ally lethal throws so ally flanks/distracts and lets player land the hero kill
	# (unless target gets dangerously close < 3.6m to ally or player!).
	if hostiles.size() == 1 and player != null and player.is_alive():
		var d_pl_enemy: float = player.pos.distance_to(target.pos)
		var d_me_enemy: float = me.pos.distance_to(target.pos)
		if d_pl_enemy < 11.0 and d_me_enemy > 3.6:
			if ai_cmd.throw_pressed and match_ctrl.sim_tick < _ally_suppressive_cooldown_tick:
				ai_cmd.throw_pressed = false
				ai_cmd.throw_held = false
			elif ai_cmd.throw_pressed:
				_ally_suppressive_cooldown_tick = match_ctrl.sim_tick + 135 # ~2.25s suppressive spacing
	return ai_cmd

func _get_live_hostiles(me: NinjaController, match_ctrl: MatchController) -> Array[NinjaController]:
	var out: Array[NinjaController] = []
	for other: NinjaController in match_ctrl.actors:
		if other == null or other.actor_id == me.actor_id or not other.is_alive():
			continue
		if me.team_id > 0 and other.team_id == me.team_id:
			continue
		out.append(other)
	return out

func _pick_nearest_hostile(me: NinjaController, match_ctrl: MatchController) -> NinjaController:
	var best: NinjaController = null
	var best_d2: float = 1e18
	for other: NinjaController in match_ctrl.actors:
		if other == null or other.actor_id == me.actor_id or not other.is_alive():
			continue
		if me.team_id > 0 and other.team_id == me.team_id:
			continue
		var d2: float = me.pos.distance_squared_to(other.pos)
		if d2 < best_d2:
			best_d2 = d2
			best = other
	return best
