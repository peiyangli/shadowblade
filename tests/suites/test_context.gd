class_name TestContext
extends RefCounted

## Shared strongly-typed test context & helpers for all modular test suites.

var tree: SceneTree
var root: Window

func _init(p_tree: SceneTree) -> void:
	tree = p_tree
	root = p_tree.root

func _make_match(p_w: StringName = &"straight", a_w: StringName = &"straight", p_seed: int = 100) -> MatchController:
	var mc := MatchController.new()
	mc.load_resources(
		load("res://data/combat/default_combat_tuning.tres"),
		load("res://data/maps/crescent_shrine.tres")
	)
	mc.start_match(p_w, a_w, p_seed)
	mc.force_active_phase()
	return mc

func _place_clear(mc: MatchController, p1: Vector2, f1: Vector2, p2: Vector2, f2: Vector2) -> void:
	mc.player_actor.pos = p1
	mc.player_actor.prev_pos = p1
	mc.player_actor.facing_dir = f1.normalized()
	mc.ai_actor.pos = p2
	mc.ai_actor.prev_pos = p2
	mc.ai_actor.facing_dir = f2.normalized()

func _idle_cmds(mc: MatchController) -> Dictionary:
	var c1 := CombatCommand.new(); c1.aim = mc.player_actor.facing_dir
	var c2 := CombatCommand.new(); c2.aim = mc.ai_actor.facing_dir
	return {1: c1, 2: c2}

func _perform_full_charge_throw(mc: MatchController, aim_dir: Vector2, aim_dist: float = 6.0, move_dir: Vector2 = Vector2.ZERO) -> void:
	var req: int = mc.player_actor.get_charge_required_ticks()
	for i in range(req + 1):
		var cmd := CombatCommand.new()
		cmd.aim = aim_dir
		cmd.aim_distance = aim_dist
		cmd.aim_world_pos = mc.player_actor.pos + aim_dir.normalized() * aim_dist
		cmd.has_aim_world_pos = true
		cmd.use_cursor_curve_aim = true
		cmd.move = move_dir
		if i == 0:
			cmd.charge_pressed = true
		mc.step_tick({1: cmd, 2: CombatCommand.new()})
	# Step through 5-tick charged release windup so projectiles spawn!
	for _w in range(6):
		mc.step_tick(_idle_cmds(mc))

# MULTI-MAP SUITE (M01 - M08)

# Q01 - Q08: Optional Novice Story Quest ("影流试炼 · 入门主线 & 百镖秘传")

func _find_overflowing_control(node: Control, bounds: Rect2) -> String:
	if not node.visible:
		return ""
	var r: Rect2 = node.get_global_rect()
	if r.position.x < bounds.position.x - 1.5 or r.position.y < bounds.position.y - 1.5 or r.end.x > bounds.end.x + 1.5 or r.end.y > bounds.end.y + 1.5:
		return "%s rect=%s vs bounds=%s" % [node.get_class(), str(r), str(bounds)]
	# Stop descending into ScrollContainer children because scrolled content is clipped by ScrollContainer itself
	if node is ScrollContainer:
		return ""
	for ch in node.get_children():
		if ch is Control:
			var sub: String = _find_overflowing_control(ch as Control, bounds)
			if not sub.is_empty():
				return sub
	return ""

# P01 - P08: Single-Player Multi-Actor Factions, Asymmetric Teams, FFA & Chroma

func _run_production_scale_acceptance(
	label: String,
	map_id: StringName,
	formation: Dictionary,
	measure_perf: bool
) -> Dictionary:
	var mdef := MapDefinition.load_map(map_id)
	var bcfg := BuildConfig.load_default()
	var eb := ActorBuild.create_empty(0)
	var cfg := MatchModeConfig.create_from_formation(
		formation, mdef,
		NinjaSkinDefinition.SKIN_SHADOW_MOON, &"curve", eb,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", eb,
		&"chunin", 0, bcfg, false, FactionPalette.TINT_UNIFORM, true
	)
	var mc := MatchController.new()
	mc.load_resources(null, mdef)
	cfg.rounds_to_win = 2
	cfg.max_rounds = 12
	var v_pre := mdef.validate_roster_for_map(cfg, mc.arena)
	if not bool(v_pre.get("ok", false)):
		return {"ok": false, "err": "%s pre-launch validation failed: %s" % [label, String(v_pre.get("reason", ""))]}

	mc.start_custom_match(cfg, 6200 + cfg.slots.size() * 19)
	var prof_chunin: AIProfile = load("res://data/ai/chunin_akakiba.tres")
	var ais: Dictionary = {}
	for act: NinjaController in mc.actors:
		var ai := AIController.new()
		ai.setup(prof_chunin, mc.arena, 7100 + act.actor_id * 37)
		ais[act.actor_id] = ai

	var check_round_spawns := func(tag: String) -> String:
		var min_sp: float = mdef.min_spawn_spacing - 0.05
		for i in range(mc.actors.size()):
			var a: NinjaController = mc.actors[i]
			if mc.arena.is_point_inside_solid(a.pos, 0.35, true):
				return "%s (%s) actor %d spawned in invalid/solid/water spot %s" % [label, tag, a.actor_id, str(a.pos)]
			for j in range(i + 1, mc.actors.size()):
				var b: NinjaController = mc.actors[j]
				var d := a.pos.distance_to(b.pos)
				if d < min_sp:
					return "%s (%s) spawn overlap between %d & %d: dist=%.3f < %.2f" % [label, tag, a.actor_id, b.actor_id, d, min_sp]
		return ""

	var sp_err: String = check_round_spawns.call("R1")
	if not sp_err.is_empty():
		return {"ok": false, "err": sp_err}

	var tick_times_ms: Array[float] = []
	var last_round: int = mc.round_id
	var rounds_seen: int = 1
	var max_ticks: int = 24000
	for _t in range(max_ticks):
		if mc.phase == CombatTypes.MatchPhase.MATCH_RESULT:
			break
		if mc.round_id != last_round:
			last_round = mc.round_id
			rounds_seen += 1
			for aid_r: int in ais.keys():
				(ais[aid_r] as AIController).reset_for_round(mc.sim_tick, 8100 + aid_r * 17 + last_round * 29)
			var r_err: String = check_round_spawns.call("R%d" % last_round)
			if not r_err.is_empty():
				return {"ok": false, "err": r_err}
		var cmds: Dictionary = {}
		var t0: int = Time.get_ticks_usec()
		if mc.phase == CombatTypes.MatchPhase.ACTIVE:
			for act_c: NinjaController in mc.actors:
				if act_c.is_alive():
					var ai_c: AIController = ais[act_c.actor_id]
					cmds[act_c.actor_id] = ai_c.compute_command_multi(act_c, mc)
		mc.step_tick(cmds)
		if measure_perf and mc.phase == CombatTypes.MatchPhase.ACTIVE:
			var alive_n: int = 0
			for a_cnt: NinjaController in mc.actors:
				if a_cnt.is_alive():
					alive_n += 1
			if alive_n >= 10 and tick_times_ms.size() < 480:
				tick_times_ms.append(float(Time.get_ticks_usec() - t0) / 1000.0)

	if mc.phase != CombatTypes.MatchPhase.MATCH_RESULT:
		return {"ok": false, "err": "%s did not reach MATCH_RESULT within %d ticks (phase=%d round=%d)" % [label, max_ticks, mc.phase, mc.round_id]}
	if rounds_seen < 2:
		return {"ok": false, "err": "%s completed in only %d round (expected >=2 rotated rounds)" % [label, rounds_seen]}

	var summary := mc.build_match_summary()
	if int(summary.get("rounds_played", 0)) < 2:
		return {"ok": false, "err": "%s summary rounds_played invalid: %s" % [label, str(summary.get("rounds_played", 0))]}

	# Verify Rematch preserves exact roster & spawns cleanly!
	var orig_sig: Array[String] = []
	for a_o: NinjaController in mc.actors:
		var base_wid: StringName = a_o.weapon_slots[0].weapon_id if not a_o.weapon_slots.is_empty() and a_o.weapon_slots[0] != null else a_o.ranged_weapon.weapon_id
		orig_sig.append("%d:%d:%s" % [a_o.actor_id, a_o.team_id, String(base_wid)])
	mc.start_custom_match(cfg.duplicate_config(), 9500 + cfg.slots.size())
	var rm_err: String = check_round_spawns.call("Rematch-R1")
	if not rm_err.is_empty():
		return {"ok": false, "err": rm_err}
	if mc.actors.size() != orig_sig.size():
		return {"ok": false, "err": "%s rematch actor count mismatch!" % label}
	for k in range(mc.actors.size()):
		var a_rm: NinjaController = mc.actors[k]
		var rm_wid: StringName = a_rm.weapon_slots[0].weapon_id if not a_rm.weapon_slots.is_empty() and a_rm.weapon_slots[0] != null else a_rm.ranged_weapon.weapon_id
		if "%d:%d:%s" % [a_rm.actor_id, a_rm.team_id, String(rm_wid)] != orig_sig[k]:
			return {"ok": false, "err": "%s rematch roster mismatch at idx %d!" % [label, k]}

	var perf_avg: float = 0.0
	var perf_p95: float = 0.0
	if not tick_times_ms.is_empty():
		tick_times_ms.sort()
		for v: float in tick_times_ms:
			perf_avg += v
		perf_avg /= float(tick_times_ms.size())
		perf_p95 = tick_times_ms[mini(tick_times_ms.size() - 1, int(float(tick_times_ms.size()) * 0.95))]
	return {"ok": true, "rounds": rounds_seen, "samples": tick_times_ms.size(), "avg_ms": perf_avg, "p95_ms": perf_p95}

# FOG OF WAR, SHARED TEAM VISION, STEALTH COVER PROPS & LARGE MAPS (G01 - G04)

func _find_topmost_hit_control(node: Node, pt: Vector2) -> Control:
	if node is Control:
		var c := node as Control
		if not c.visible:
			return null
	var count: int = node.get_child_count()
	for i in range(count - 1, -1, -1):
		var hit := _find_topmost_hit_control(node.get_child(i), pt)
		if hit != null:
			return hit
	if node is Control:
		var ctrl := node as Control
		if ctrl.mouse_filter != Control.MOUSE_FILTER_IGNORE and ctrl.get_global_rect().has_point(pt):
			return ctrl
	return null

func _find_button_by_text(node: Node, needle: String) -> Button:
	if node is Button:
		var b := node as Button
		if b.text.contains(needle):
			return b
	for ch in node.get_children():
		var found := _find_button_by_text(ch, needle)
		if found != null:
			return found
	return null

# E01-E06: 3D High/Low Ground Elevation & True-3D Shuriken Combat Suite

func _make_terrace_match(p_w: StringName = &"straight", a_w: StringName = &"straight", p_seed: int = 701, fow: bool = false) -> MatchController:
	var mc := MatchController.new()
	mc.load_resources(
		load("res://data/combat/default_combat_tuning.tres"),
		MapDefinition.create_builtin(MapDefinition.MAP_TENSHU_TERRACE)
	)
	mc.start_match(p_w, a_w, p_seed, null, null, false, -1, true, fow, &"standard")
	mc.phase = CombatTypes.MatchPhase.ACTIVE
	mc.phase_tick = 0
	mc.active_tick = 0
	return mc

func _place_terrace(mc: MatchController, p_pos: Vector2, p_face: Vector2, a_pos: Vector2, a_face: Vector2) -> void:
	mc.player_actor.reset_for_round(p_pos, p_face, mc.sim_tick, mc.arena.get_ground_height(p_pos))
	mc.ai_actor.reset_for_round(a_pos, a_face, mc.sim_tick, mc.arena.get_ground_height(a_pos))
	mc.proj_sys.clear_all()

