extends RefCounted

## Core combat, weapons, charges, builds, arena items, maps, meteor & 4-hit katana combo tests.

var runner: TestContext

func _init(p_runner: TestContext) -> void:
	runner = p_runner

func _test_a01() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(-3.0, 0.0), Vector2(1.0, 0.0), Vector2(3.0, 0.0), Vector2(-1.0, 0.0))
	var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0); c1.throw_pressed = true
	var c2 := CombatCommand.new(); c2.aim = Vector2(-1.0, 0.0)
	var lethal_events: Array[CombatEvent] = []
	for i in range(45):
		var evs := mc.step_tick({1: c1 if i == 0 else CombatCommand.new(), 2: c2})
		for ev in evs:
			if ev.outcome == CombatTypes.HitOutcome.LETHAL:
				lethal_events.append(ev)
		if mc.phase == CombatTypes.MatchPhase.ROUND_RESULT:
			break
	if mc.ai_actor.is_alive():
		return "AI survived straight shuriken hit"
	if lethal_events.size() != 1:
		return "Expected exactly 1 lethal event, got %d" % lethal_events.size()
	if lethal_events[0].target_id != 2 or lethal_events[0].source_id != 1:
		return "Wrong source/target in lethal event"
	return ""

func _test_a02() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	# Stone screen A is at (0, -5), size 4x0.8. Put shooter at (0, -8), target at (0, -2)
	runner._place_clear(mc, Vector2(0.0, -8.0), Vector2(0.0, 1.0), Vector2(0.0, -2.0), Vector2(0.0, -1.0))
	var c1 := CombatCommand.new(); c1.aim = Vector2(0.0, 1.0); c1.throw_pressed = true
	var hit_wall := false
	for i in range(40):
		var evs := mc.step_tick({1: c1 if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
		for ev in evs:
			if ev.outcome == CombatTypes.HitOutcome.TERRAIN:
				hit_wall = true
			if ev.outcome == CombatTypes.HitOutcome.LETHAL:
				return "Projectile killed enemy behind solid wall!"
	if not hit_wall:
		return "Projectile did not register wall impact"
	if not mc.ai_actor.is_alive():
		return "AI died behind wall"
	return ""

func _test_a03() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	# Add a 0.05m thin wall at x=0 (much thinner than a 60m/s = 1.0m/tick step!)
	mc.arena.add_box(&"thin_wall", Vector2(0.0, 0.0), Vector2(0.05, 4.0), false)
	# Place AI cleanly behind the thin wall (x=0.55 -> left edge at 0.20, wall ends at 0.025)
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(0.55, 0.0), Vector2(-1.0, 0.0))
	var fast_w := WeaponDefinition.create_default(&"straight")
	fast_w.speed = 60.0 # 1.0m per tick, would cross both thin wall and target if not swept!
	mc.proj_sys.spawn_projectile_direct(900, 1, fast_w, Vector2(-0.20, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	var evs := mc.step_tick(runner._idle_cmds(mc))
	var wall_stopped := false
	for ev in evs:
		if ev.outcome == CombatTypes.HitOutcome.TERRAIN:
			wall_stopped = true
		if ev.outcome == CombatTypes.HitOutcome.LETHAL:
			return "Tunneled through thin wall to hit enemy!"
	if not wall_stopped:
		return "High-speed projectile tunneled through 0.05m thin wall!"
	# Also verify high-speed 60m/s dart hits target in a single tick without tunneling
	var mc2 := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc2, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc2.proj_sys.spawn_projectile_direct(901, 1, fast_w, Vector2(-0.6, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc2.sim_tick)
	mc2.step_tick(runner._idle_cmds(mc2))
	if mc2.ai_actor.is_alive():
		return "Fast 60m/s projectile tunneled past target in single tick!"
	return ""

func _test_a04() -> String:
	# Pure relative-motion test where neither start nor end positions overlap,
	# yet paths cross at t=0.5 inside the single tick!
	var p0 := Vector2(-0.8, 0.0)
	var p1 := Vector2(0.8, 0.0)
	var q0 := Vector2(0.0, -0.8)
	var q1 := Vector2(0.0, 0.8)
	# Verify endpoints do not overlap (dist = 1.13m > 0.43m)
	if p0.distance_to(q0) <= 0.43 or p1.distance_to(q1) <= 0.43:
		return "Bad test geometry"
	var res := ArenaGeometry.sweep_circle_moving_circle(p0, p1, 0.08, q0, q1, 0.35)
	if not res["hit"]:
		return "Relative sweep missed crossing moving target!"
	if absf(float(res["t"]) - 0.31) > 0.25:
		return "Unexpected intersection time t=%.3f" % float(res["t"])

	# Integration check inside MatchController with active dodge crossing fast projectile
	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(-5.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -0.50), Vector2(0.0, 1.0))
	var c2 := CombatCommand.new(); c2.move = Vector2(0.0, 1.0); c2.aim = Vector2(0.0, 1.0); c2.dodge_pressed = true
	var fast_w := WeaponDefinition.create_default(&"straight"); fast_w.speed = 45.0
	mc.proj_sys.spawn_projectile_direct(902, 1, fast_w, Vector2(-0.50, -0.35), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	mc.step_tick({1: CombatCommand.new(), 2: c2})
	if mc.ai_actor.is_alive():
		return "Dodging target passed right across fast projectile without being hit!"
	return ""

func _test_a05() -> String:
	# 1. Inside range (1.5m) & angle (0 deg) -> hit once across full 6-tick active window
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.5, 0.0), Vector2(-1.0, 0.0))
	# Put defender in guard so we can verify ONLY 1 contact over all 6 active ticks!
	var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0); c1.melee_pressed = true
	var c2 := CombatCommand.new(); c2.aim = Vector2(-1.0, 0.0); c2.guard_held = true
	# Pre-enter guard past perfect window so it's normal guard
	for _k in range(mc.tuning.perfect_guard_ticks + 2):
		mc.step_tick({1: CombatCommand.new(), 2: c2})
	var contact_cnt: int = 0
	for i in range(25):
		var evs := mc.step_tick({1: c1 if i == 0 else CombatCommand.new(), 2: c2})
		for ev in evs:
			if ev.weapon_id == &"katana":
				contact_cnt += 1
	if contact_cnt != 1:
		return "Expected 1 melee contact per swing, got %d" % contact_cnt

	# 2. Outside angle (60 deg > 50 deg) -> miss
	var mc_ang := runner._make_match()
	runner._place_clear(mc_ang, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(cos(deg_to_rad(60.0)), sin(deg_to_rad(60.0))) * 1.4, Vector2(-1.0, 0.0))
	for i in range(20):
		mc_ang.step_tick({1: c1 if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if not mc_ang.ai_actor.is_alive():
		return "Melee hit target outside 100 deg arc (at 60 deg)!"

	# 3. Out of range (2.75m > Step 1 hit_range 1.90 + target_radius 0.35 + lunge 0.35) -> miss
	var mc_rng := runner._make_match()
	runner._place_clear(mc_rng, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(2.75, 0.0), Vector2(-1.0, 0.0))
	for i in range(20):
		mc_rng.step_tick({1: c1 if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if not mc_rng.ai_actor.is_alive():
		return "Melee hit target beyond Step 1 effective reach (2.75m)!"

	# 4. Behind solid wall (stone screen A at z=-5, thickness 0.8) -> miss
	var mc_wall := runner._make_match()
	runner._place_clear(mc_wall, Vector2(0.0, -5.8), Vector2(0.0, 1.0), Vector2(0.0, -4.2), Vector2(0.0, -1.0))
	var cw := CombatCommand.new(); cw.aim = Vector2(0.0, 1.0); cw.melee_pressed = true
	for i in range(20):
		mc_wall.step_tick({1: cw if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if not mc_wall.ai_actor.is_alive():
		return "Melee hit target through solid stone screen!"
	return ""

func _test_a06() -> String:
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(4.0, 0.0), Vector2(-1.0, 0.0))
	var start_m := CombatCommand.new(); start_m.aim = Vector2(1.0, 0.0); start_m.melee_pressed = true
	mc.step_tick({1: start_m, 2: CombatCommand.new()})
	if mc.player_actor.state != CombatTypes.ActionState.ATTACK_WINDUP:
		return "Failed to enter ATTACK_WINDUP"

	# Try guard + dodge during windup -> must stay ATTACK_WINDUP
	var illegal := CombatCommand.new(); illegal.aim = Vector2(1.0, 0.0); illegal.guard_held = true; illegal.dodge_pressed = true
	mc.step_tick({1: illegal, 2: CombatCommand.new()})
	if mc.player_actor.state != CombatTypes.ActionState.ATTACK_WINDUP:
		return "Windup cancelled illegally into %s" % CombatTypes.state_name(mc.player_actor.state)

	# Clear buffer and advance to early ATTACK_RECOVERY (14 ticks total recovery)
	mc.player_actor.clear_input_buffer()
	while mc.player_actor.state != CombatTypes.ActionState.ATTACK_RECOVERY:
		mc.step_tick(runner._idle_cmds(mc))

	# Early recovery (14 ticks remaining > 6 ticks): dodge must NOT cancel yet
	var early_dodge := CombatCommand.new(); early_dodge.aim = Vector2(1.0, 0.0); early_dodge.dodge_pressed = true
	mc.step_tick({1: early_dodge, 2: CombatCommand.new()})
	if mc.player_actor.state != CombatTypes.ActionState.ATTACK_RECOVERY:
		return "Early recovery allowed illegal dodge cancel!"

	# Clear buffer, step until <= 6 ticks remain in recovery, then dodge MUST cancel!
	mc.player_actor.clear_input_buffer()
	while (mc.player_actor.state_end_tick - mc.sim_tick) > 6:
		mc.step_tick(runner._idle_cmds(mc))
	var late_dodge := CombatCommand.new(); late_dodge.aim = Vector2(1.0, 0.0); late_dodge.dodge_pressed = true
	mc.step_tick({1: late_dodge, 2: CombatCommand.new()})
	if mc.player_actor.state != CombatTypes.ActionState.DODGE:
		return "Late recovery (last 0.10s) failed to allow dodge cancel!"
	return ""

func _test_a07() -> String:
	var cases: Array[Dictionary] = [
		{"deg": 0.0, "expect_alive": true},
		{"deg": 45.0, "expect_alive": true},
		{"deg": 46.0, "expect_alive": false},
		{"deg": 180.0, "expect_alive": false},
	]
	for cs in cases:
		var mc := runner._make_match()
		runner._place_clear(mc, Vector2(-8.0, -8.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(1.0, 0.0))
		var tcmd := CombatCommand.new(); tcmd.aim = Vector2(1.0, 0.0); tcmd.throw_pressed = true
		var inc_dir: Vector2 = Vector2(1.0, 0.0).rotated(deg_to_rad(float(cs["deg"]))).normalized()
		var spawn_pt: Vector2 = inc_dir * 0.50
		mc.proj_sys.spawn_projectile_direct(700, 1, mc.get_weapon(&"straight"), spawn_pt, -inc_dir, CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
		for i in range(5):
			mc.step_tick({1: CombatCommand.new(), 2: tcmd if i == 0 else CombatCommand.new()})
			if mc.phase == CombatTypes.MatchPhase.ROUND_RESULT:
				break
		if mc.ai_actor.is_alive() != bool(cs["expect_alive"]):
			return "Angle %.0f deg failed: alive=%s expected=%s" % [float(cs["deg"]), str(mc.ai_actor.is_alive()), str(cs["expect_alive"])]
	return ""

func _test_a08() -> String:
	# 1. LMB melee windup tick 0 & active tick -> PARRIED; recovery tick -> LETHAL
	var melee_cases: Array[Dictionary] = [
		{"wait_ticks": 0, "expect": CombatTypes.HitOutcome.PARRIED},
		{"wait_ticks": 12, "expect": CombatTypes.HitOutcome.PARRIED},
		{"wait_ticks": 18, "expect": CombatTypes.HitOutcome.LETHAL},
	]
	for cs in melee_cases:
		var mc := runner._make_match()
		runner._place_clear(mc, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
		var mcmd := CombatCommand.new(); mcmd.aim = Vector2(-1.0, 0.0); mcmd.melee_pressed = true
		var wt: int = int(cs["wait_ticks"])
		for t in range(wt):
			mc.step_tick({1: CombatCommand.new(), 2: mcmd if t == 0 else CombatCommand.new()})
		mc.proj_sys.spawn_projectile_direct(800 + wt, 1, mc.get_weapon(&"straight"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
		var evs := mc.step_tick({1: CombatCommand.new(), 2: mcmd if wt == 0 else CombatCommand.new()})
		var got := CombatTypes.HitOutcome.NONE
		for ev in evs:
			if ev.target_id == 2:
				got = ev.outcome
		if got != cs["expect"]:
			return "Melee parry tick %d: got %s expected %s" % [wt, CombatTypes.outcome_name(got), CombatTypes.outcome_name(cs["expect"])]
	# 2. E normal throw start tick 0 -> BLOCKED (knocked down as pickup, not reflected)
	var mc_b := runner._make_match()
	runner._place_clear(mc_b, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var tcmd := CombatCommand.new(); tcmd.aim = Vector2(-1.0, 0.0); tcmd.throw_pressed = true
	mc_b.proj_sys.spawn_projectile_direct(805, 1, mc_b.get_weapon(&"straight"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc_b.sim_tick)
	var evs_b := mc_b.step_tick({1: CombatCommand.new(), 2: tcmd})
	var got_b := CombatTypes.HitOutcome.NONE
	for ev in evs_b:
		if ev.target_id == 2:
			got_b = ev.outcome
	if got_b != CombatTypes.HitOutcome.BLOCKED:
		return "Throw-start block tick 0: got %s expected BLOCKED" % CombatTypes.outcome_name(got_b)
	return ""

func _test_a09() -> String:
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(-1.0, 0.0); mcmd.melee_pressed = true
	mc.proj_sys.spawn_projectile_direct(810, 1, mc.get_weapon(&"straight"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	mc.proj_sys.spawn_projectile_direct(811, 1, mc.get_weapon(&"straight"), Vector2(-0.55, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	var evs := mc.step_tick({1: CombatCommand.new(), 2: mcmd})
	var outcomes: Array[CombatTypes.HitOutcome] = []
	for ev in evs:
		if ev.target_id == 2:
			outcomes.append(ev.outcome)
	if outcomes.size() != 2:
		return "Expected 2 hits, got %d" % outcomes.size()
	if outcomes[0] != CombatTypes.HitOutcome.PARRIED or outcomes[1] != CombatTypes.HitOutcome.LETHAL:
		return "Expected [PARRIED, LETHAL], got [%s, %s]" % [CombatTypes.outcome_name(outcomes[0]), CombatTypes.outcome_name(outcomes[1])]
	if absf(mc.ai_actor.stamina - 95.0) > 0.01:
		return "Expected stamina 95.0 (100 - 5), got %.2f" % mc.ai_actor.stamina
	return ""

func _test_a10() -> String:
	# Normal guard with 19 stamina
	var mc1 := runner._make_match()
	runner._place_clear(mc1, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var gcmd := CombatCommand.new(); gcmd.aim = Vector2(-1.0, 0.0); gcmd.guard_held = true
	for _t in range(mc1.tuning.perfect_guard_ticks + 2):
		mc1.step_tick({1: CombatCommand.new(), 2: gcmd})
	mc1.ai_actor.stamina = 19.0
	mc1.proj_sys.spawn_projectile_direct(820, 1, mc1.get_weapon(&"straight"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc1.sim_tick)
	mc1.step_tick({1: CombatCommand.new(), 2: gcmd})
	if mc1.ai_actor.is_alive() or mc1.ai_actor.stamina < 0.0:
		return "Stamina 19 normal guard should die without negative stamina (alive=%s, stam=%.2f)" % [str(mc1.ai_actor.is_alive()), mc1.ai_actor.stamina]

	# Perfect guard with 4 stamina -> MUST die (no fallback!)
	var mc2 := runner._make_match()
	runner._place_clear(mc2, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc2.ai_actor.stamina = 4.0
	mc2.proj_sys.spawn_projectile_direct(821, 1, mc2.get_weapon(&"straight"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc2.sim_tick)
	mc2.step_tick({1: CombatCommand.new(), 2: gcmd})
	if mc2.ai_actor.is_alive() or mc2.ai_actor.stamina < 0.0:
		return "Stamina 4 perfect guard should die without negative stamina (alive=%s, stam=%.2f)" % [str(mc2.ai_actor.is_alive()), mc2.ai_actor.stamina]
	return ""

func _test_a11() -> String:
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))
	mc.player_actor.stamina = 34.0
	var dcmd := CombatCommand.new(); dcmd.move = Vector2(1.0, 0.0); dcmd.aim = Vector2(1.0, 0.0); dcmd.dodge_pressed = true
	mc.step_tick({1: dcmd, 2: CombatCommand.new()})
	if mc.player_actor.state == CombatTypes.ActionState.DODGE:
		return "Dodge succeeded with only 34 stamina!"

	mc.player_actor.stamina = 35.0
	mc.player_actor.last_stamina_spend_tick = mc.sim_tick
	mc.step_tick({1: dcmd, 2: CombatCommand.new()})
	if mc.player_actor.state != CombatTypes.ActionState.DODGE:
		return "Dodge rejected with 35 stamina!"
	if absf(mc.player_actor.stamina) > 0.01:
		return "Expected 0 stamina after 35-cost dodge, got %.2f" % mc.player_actor.stamina
	return ""

func _test_a12() -> String:
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(11.4, 0.0), Vector2(1.0, 0.0), Vector2(-6.0, 0.0), Vector2(1.0, 0.0))
	var dcmd := CombatCommand.new(); dcmd.move = Vector2(1.0, 0.0); dcmd.aim = Vector2(1.0, 0.0); dcmd.dodge_pressed = true
	for i in range(15):
		mc.step_tick({1: dcmd if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if mc.player_actor.pos.x > (12.0 - 0.35 + 0.005):
		return "Dodge clipped into East wall! x=%.3f" % mc.player_actor.pos.x

	# Dodge directly into incoming projectile -> must die (no i-frames!)
	var mc2 := runner._make_match()
	runner._place_clear(mc2, Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))
	mc2.proj_sys.spawn_projectile_direct(830, 2, mc2.get_weapon(&"straight"), Vector2(0.0, 0.0), Vector2(-1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc2.sim_tick)
	for i in range(6):
		mc2.step_tick({1: dcmd if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
		if not mc2.player_actor.is_alive():
			break
	if mc2.player_actor.is_alive():
		return "Dodging player had invulnerability frames against projectile!"
	return ""

func _test_a13() -> String:
	for reverse_order: bool in [false, true]:
		var mc := runner._make_match()
		if reverse_order:
			mc.actors = [mc.ai_actor, mc.player_actor]
		runner._place_clear(mc, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(4.0, 0.0), Vector2(-1.0, 0.0))
		mc.proj_sys.spawn_projectile_direct(835, 1, mc.get_weapon(&"straight"), Vector2(3.55, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
		mc.proj_sys.spawn_projectile_direct(836, 2, mc.get_weapon(&"straight"), Vector2(-3.55, 0.0), Vector2(-1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
		mc.step_tick(runner._idle_cmds(mc))
		if mc.player_actor.is_alive() or mc.ai_actor.is_alive():
			return "Same-tick mutual kill failed (reverse=%s)" % str(reverse_order)
		if mc.player_score != 0 or mc.ai_score != 0 or int(mc.last_round_summary.get("winner_id", -1)) != 0:
			return "Expected draw with 0-0 score on mutual kill (reverse=%s)" % str(reverse_order)
	return ""

func _test_a14() -> String:
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var tcmd := CombatCommand.new(); tcmd.aim = Vector2(-1.0, 0.0); tcmd.throw_pressed = true
	mc.ai_actor.stamina = 35.0
	mc.proj_sys.spawn_projectile_direct(840, 1, mc.get_weapon(&"straight"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	mc.proj_sys.spawn_projectile_direct(841, 1, mc.get_weapon(&"straight"), Vector2(-0.56, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	var evs := mc.step_tick({1: CombatCommand.new(), 2: tcmd})
	var outs: Array[CombatTypes.HitOutcome] = []
	for ev in evs:
		if ev.target_id == 2:
			outs.append(ev.outcome)
	if outs.size() != 2 or outs[0] != CombatTypes.HitOutcome.BLOCKED or outs[1] != CombatTypes.HitOutcome.LETHAL:
		return "Expected [BLOCKED, LETHAL], got %s" % str(outs)
	if mc.ai_actor.is_alive() or absf(mc.ai_actor.stamina - 15.0) > 0.01:
		return "Expected dead with 15.0 remaining stamina, alive=%s stam=%.2f" % [str(mc.ai_actor.is_alive()), mc.ai_actor.stamina]
	return ""

func _test_a15() -> String:
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(-3.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(-1.0, 0.0); mcmd.melee_pressed = true
	var p := mc.proj_sys.spawn_projectile_direct(850, 1, mc.get_weapon(&"straight"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	mc.step_tick({1: CombatCommand.new(), 2: mcmd})
	if not p.alive:
		return "Parried projectile was destroyed instead of reflected!"
	if p.current_owner_id != 2 or p.original_shooter_id != 1:
		return "Ownership mismatch after parry: owner=%d orig=%d" % [p.current_owner_id, p.original_shooter_id]
	if p.dir.dot(Vector2(-1.0, 0.0)) < 0.99:
		return "Reflected projectile did not fly along defender facing!"
	for _i in range(20):
		mc.step_tick(runner._idle_cmds(mc))
		if not mc.player_actor.is_alive():
			break
	if mc.player_actor.is_alive():
		return "Reflected projectile failed to kill original shooter!"
	return ""

func _test_a16() -> String:
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.2, 0.0), Vector2(-1.0, 0.0))
	var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0); c1.melee_pressed = true
	var c2 := CombatCommand.new(); c2.aim = Vector2(-1.0, 0.0); c2.melee_pressed = true
	for i in range(14):
		var p1c := c1 if i == 0 else CombatCommand.new()
		var p2c := c2 if i == 6 else CombatCommand.new()
		mc.step_tick({1: p1c, 2: p2c})
		if mc.player_actor.state == CombatTypes.ActionState.STAGGER:
			break
	if mc.player_actor.state != CombatTypes.ActionState.STAGGER:
		return "Attacker did not enter STAGGER after melee parry!"
	if not mc.ai_actor.is_alive():
		return "Parrying defender died!"
	var dur: int = mc.player_actor.state_end_tick - mc.player_actor.state_start_tick
	if dur != 15:
		return "Expected 15-tick (0.25s) stagger, got %d ticks" % dur
	return ""

func _test_a17() -> String:
	# 1. Outer east wall (vertical) + north wall (horizontal)
	var mc := runner._make_match(&"ricochet", &"ricochet")
	runner._place_clear(mc, Vector2(-8.0, 8.0), Vector2(1.0, 0.0), Vector2(-8.0, -8.0), Vector2(1.0, 0.0))
	var p := mc.proj_sys.spawn_projectile_direct(870, 1, mc.get_weapon(&"ricochet"), Vector2(11.6, -11.4), Vector2(1.0, -1.0).normalized(), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	for _i in range(12):
		mc.step_tick(runner._idle_cmds(mc))
	if p.bounce_count != 2 or p.wall_bounces_remaining != 0:
		return "Expected 2 bounces near NE corner, got bounces=%d rem=%d" % [p.bounce_count, p.wall_bounces_remaining]
	if p.dir.x >= 0.0 or p.dir.y <= 0.0:
		return "Expected reflected dir (-X, +Z), got %s" % str(p.dir)

	# 2. Exact 45-deg corner impact: must merge normals cleanly without infinite loop or escape
	var mc_c := runner._make_match(&"ricochet", &"ricochet")
	runner._place_clear(mc_c, Vector2(-8.0, 8.0), Vector2(1.0, 0.0), Vector2(-8.0, -8.0), Vector2(1.0, 0.0))
	var pc := mc_c.proj_sys.spawn_projectile_direct(871, 1, mc_c.get_weapon(&"ricochet"), Vector2(11.7, 11.7), Vector2(1.0, 1.0).normalized(), CombatTypes.CurveDirection.RIGHT, mc_c.sim_tick)
	for _i in range(5):
		mc_c.step_tick(runner._idle_cmds(mc_c))
	if pc.pos.x > 12.0 or pc.pos.y > 12.0:
		return "Corner projectile escaped arena bounds!"
	if pc.dir.dot(Vector2(-1.0, -1.0).normalized()) < 0.95:
		return "Exact corner reflection normal wrong: dir=%s" % str(pc.dir)

	# 3. Diagonal reflective segment (45 deg)
	var mc_d := runner._make_match(&"ricochet", &"ricochet")
	mc_d.arena.add_segment(&"diag", Vector2(-2.0, 2.0), Vector2(2.0, -2.0), true)
	runner._place_clear(mc_d, Vector2(-8.0, 8.0), Vector2(1.0, 0.0), Vector2(-8.0, -8.0), Vector2(1.0, 0.0))
	var pd := mc_d.proj_sys.spawn_projectile_direct(872, 1, mc_d.get_weapon(&"ricochet"), Vector2(-1.0, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc_d.sim_tick)
	for _i in range(10):
		mc_d.step_tick(runner._idle_cmds(mc_d))
	if pd.bounce_count != 1 or pd.dir.dot(Vector2(0.0, -1.0)) < 0.95:
		return "Diagonal wall bounce wrong: bounces=%d dir=%s" % [pd.bounce_count, str(pd.dir)]
	return ""

func _test_a18() -> String:
	var mc := runner._make_match(&"curve", &"curve")
	runner._place_clear(mc, Vector2(-10.0, -10.0), Vector2(1.0, 0.0), Vector2(10.0, 10.0), Vector2(-1.0, 0.0))
	var p_left := mc.proj_sys.spawn_projectile_direct(880, 1, mc.get_weapon(&"curve"), Vector2(0.0, 0.0), Vector2(0.0, -1.0), CombatTypes.CurveDirection.LEFT, mc.sim_tick)
	var p_right := mc.proj_sys.spawn_projectile_direct(881, 1, mc.get_weapon(&"curve"), Vector2(0.0, 0.0), Vector2(0.0, -1.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	for _t in range(45):
		mc.step_tick(runner._idle_cmds(mc))
	# After 0.75s at +-90 deg/s = +-67.5 deg turn, positions must be exact X-mirrors!
	if absf(p_left.pos.x + p_right.pos.x) > 0.005 or absf(p_left.pos.y - p_right.pos.y) > 0.005:
		return "L/R curve not mirror symmetric! L=%s R=%s" % [str(p_left.pos), str(p_right.pos)]
	if p_left.pos.x >= -1.0 or p_right.pos.x <= 1.0:
		return "Curve directions wrong! L=%s R=%s" % [str(p_left.pos), str(p_right.pos)]
	var dir_after_curve: Vector2 = p_right.dir
	for _t2 in range(10):
		mc.step_tick(runner._idle_cmds(mc))
	if p_right.dir.distance_to(dir_after_curve) > 0.001:
		return "Curve did not hold straight tangent after 0.75s!"

	# Verify cursor-targeted curve aiming bends accurately onto target point (open central horizontal lane) for both LEFT & RIGHT wraps
	var target_pt := Vector2(7.5, 0.0)
	for cdir_e: CombatTypes.CurveDirection in [CombatTypes.CurveDirection.LEFT, CombatTypes.CurveDirection.RIGHT]:
		var mc_c := runner._make_match(&"curve", &"curve")
		runner._place_clear(mc_c, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(-10.0, -10.0), Vector2(1.0, 0.0))
		var cmd := CombatCommand.new()
		cmd.aim = Vector2(1.0, 0.0)
		cmd.aim_distance = 7.5
		cmd.use_cursor_curve_aim = true
		cmd.throw_pressed = true
		mc_c.player_actor.curve_direction = cdir_e
		var min_d: float = 999.0
		for step_i in range(60):
			mc_c.step_tick({1: cmd if step_i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
			for pr in mc_c.proj_sys.projectiles:
				min_d = minf(min_d, pr.pos.distance_to(target_pt))
		if min_d > 0.18:
			return "Cursor-targeted curve aim missed target (cdir=%d, min_dist=%.2f)" % [int(cdir_e), min_d]
	return ""

func _test_a19() -> String:
	# Curve parry via LMB melee-start
	var mc1 := runner._make_match(&"curve", &"curve")
	runner._place_clear(mc1, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(-1.0, 0.0); mcmd.melee_pressed = true
	var pc := mc1.proj_sys.spawn_projectile_direct(890, 1, mc1.get_weapon(&"curve"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc1.sim_tick)
	pc.remaining_distance = 12.0
	mc1.step_tick({1: CombatCommand.new(), 2: mcmd})
	if pc.curve_ticks_remaining != 0:
		return "Parried curve did not cancel remaining curvature!"
	if pc.remaining_distance > 12.0:
		return "Parried curve reset remaining distance!"

	# Ricochet parry keeps remaining bounces (1) & remaining distance
	var mc2 := runner._make_match(&"ricochet", &"ricochet")
	runner._place_clear(mc2, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var pr := mc2.proj_sys.spawn_projectile_direct(891, 1, mc2.get_weapon(&"ricochet"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc2.sim_tick)
	pr.wall_bounces_remaining = 1
	pr.remaining_distance = 15.0
	mc2.step_tick({1: CombatCommand.new(), 2: mcmd})
	if pr.wall_bounces_remaining != 1:
		return "Parried ricochet did not preserve remaining bounce budget (got %d)" % pr.wall_bounces_remaining
	if pr.remaining_distance > 15.0:
		return "Parried ricochet reset remaining distance!"
	return ""

func _test_a20() -> String:
	var mc := runner._make_match(&"ricochet", &"ricochet")
	# Place player near East wall facing East; fire ricochet straight into East wall so it bounces right back!
	runner._place_clear(mc, Vector2(9.5, 0.0), Vector2(1.0, 0.0), Vector2(-9.0, 0.0), Vector2(1.0, 0.0))
	var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0); c1.throw_pressed = true
	for i in range(45):
		mc.step_tick({1: c1 if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
		if not mc.player_actor.is_alive():
			break
	if mc.player_actor.is_alive():
		return "Own reflected ricochet failed to self-kill shooter after bouncing off wall!"
	return ""

func _test_a21() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(8.0, 8.0), Vector2(-1.0, 0.0))
	mc.player_actor.ammo = 0
	var th := CombatCommand.new(); th.aim = Vector2(1.0, 0.0); th.throw_pressed = true
	mc.step_tick({1: th, 2: CombatCommand.new()})
	if mc.player_actor.state != CombatTypes.ActionState.FREE:
		return "Entered throw windup with 0 ammo!"

	# Test 650ms cooldown (39 ticks between actual projectile spawns)
	mc.player_actor.ammo = 3
	var spawn_ticks: Array[int] = []
	for t in range(100):
		var cmd := CombatCommand.new(); cmd.aim = Vector2(1.0, 0.0)
		# Attempt throw every tick via edge press to stress cooldown enforcement
		cmd.throw_pressed = true
		var before_ammo: int = mc.player_actor.ammo
		mc.step_tick({1: cmd, 2: CombatCommand.new()})
		if mc.player_actor.ammo < before_ammo:
			spawn_ticks.append(mc.sim_tick)
	if spawn_ticks.size() < 2:
		return "Expected at least 2 throws in 100 ticks, got %d" % spawn_ticks.size()
	var gap: int = spawn_ticks[1] - spawn_ticks[0]
	if gap < 39:
		return "Throw interval violated 650ms (39 ticks): gap=%d" % gap
	return ""

func _test_a22() -> String:
	# Plan C (Auto-Recharge CD + Parry/Kill Refund): zero ground clutter pickups, automatic per-slot recharge, & instant parry/kill refund!
	var mc := runner._make_match(&"straight", &"curve")
	runner._place_clear(mc, Vector2(8.0, 0.0), Vector2(1.0, 0.0), Vector2(-8.0, 0.0), Vector2(1.0, 0.0))
	mc.player_actor.ammo = 4
	mc.player_actor.slot_ammo[0] = 4
	mc.ai_actor.ammo = 2
	mc.ai_actor.slot_ammo[0] = 2

	# 1. Wall stop must NOT litter ground with pickups!
	mc.proj_sys.spawn_projectile_direct(920, 1, mc.get_weapon(&"straight"), Vector2(11.4, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	for _i in range(5):
		mc.step_tick(runner._idle_cmds(mc))
	if not mc.proj_sys.pickups.is_empty():
		return "Plan C should NOT spawn ground shuriken pickups on wall stop! got=%d" % mc.proj_sys.pickups.size()

	# 2. Automatic background recharge restores +1 straight shuriken after recharge_sec (~2.6s = 156t)
	var req_t: int = mc.player_actor.get_slot_recharge_ticks_required(0)
	if req_t <= 0:
		return "Straight shuriken missing recharge ticks!"
	for _r in range(req_t + 2):
		mc.step_tick(runner._idle_cmds(mc))
	if mc.player_actor.ammo != 5:
		return "Auto-recharge failed to restore +1 straight shuriken after %d ticks! ammo=%d" % [req_t, mc.player_actor.ammo]

	# 3. Skill reward: Perfect Parry grants +1 charge & Kill grants +2 charges immediately!
	mc.player_actor.ammo = 1
	mc.player_actor.slot_ammo[0] = 1
	var ref_p: int = mc.player_actor.grant_bonus_charge(1)
	if ref_p != 1 or mc.player_actor.ammo != 2:
		return "Parry bonus charge refund failed! added=%d ammo=%d" % [ref_p, mc.player_actor.ammo]
	var ref_k: int = mc.player_actor.grant_bonus_charge(2)
	if ref_k != 2 or mc.player_actor.ammo != 4:
		return "Kill bonus charge refund failed! added=%d ammo=%d" % [ref_k, mc.player_actor.ammo]
	return ""

func _test_a23() -> String:
	var mc := runner._make_match(&"curve", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(0.0, -1.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))
	# 1. Stationary RMB dash -> dashes along last facing_dir (0, -1) and costs 35 stamina
	var dcmd := CombatCommand.new(); dcmd.move = Vector2.ZERO; dcmd.aim = Vector2(1.0, 0.0); dcmd.dodge_pressed = true
	mc.step_tick({1: dcmd, 2: CombatCommand.new()})
	if mc.player_actor.state != CombatTypes.ActionState.DODGE:
		return "Stationary RMB dash failed to start!"
	if mc.player_actor.dodge_dir.dot(Vector2(0.0, -1.0)) < 0.99:
		return "Stationary RMB dash did not use last facing_dir! got=%s" % str(mc.player_actor.dodge_dir)
	var after_dash: float = mc.player_actor.stamina
	if absf(after_dash - 65.0) > 0.15:
		return "Dash stamina drain incorrect: %.2f (expected 65.0)" % after_dash

	# 2. Wait 35 ticks -> must NOT have regenerated yet (delay = 36 ticks)
	for _i in range(35):
		mc.step_tick(runner._idle_cmds(mc))
	if mc.player_actor.stamina > after_dash + 0.01:
		return "Stamina regenerated before 0.6s delay!"
	# Step 10 more ticks -> must regenerate (~20/s)
	for _i in range(10):
		mc.step_tick(runner._idle_cmds(mc))
	if mc.player_actor.stamina <= after_dash + 2.5:
		return "Stamina failed to regenerate after 0.6s delay!"

	# 3. Curve shuriken auto-alternates RIGHT -> LEFT -> RIGHT after each throw!
	var init_dir: CombatTypes.CurveDirection = mc.player_actor.curve_direction
	var tcmd := CombatCommand.new(); tcmd.aim = Vector2(1.0, 0.0); tcmd.throw_pressed = true
	for i in range(12):
		mc.step_tick({1: tcmd if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if mc.player_actor.curve_direction == init_dir:
		return "Curve shuriken did not auto-alternate direction after throwing!"
	return ""

func _test_a24() -> String:
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(8.0, 0.0), Vector2(-1.0, 0.0))
	mc.active_tick = 2699 # Right before 45s (2700)
	mc.step_tick(runner._idle_cmds(mc)) # active_tick becomes 2700 -> Player exclusively inside altar!
	if mc.player_altar_ticks != 1 or mc.ai_altar_ticks != 0:
		return "Altar exclusive tick not counted at 45s!"
	# Both inside altar -> neither scores!
	mc.ai_actor.pos = Vector2(1.0, 0.0)
	mc.step_tick(runner._idle_cmds(mc))
	if mc.player_altar_ticks != 1 or mc.ai_altar_ticks != 0:
		return "Altar counted when both ninjas inside!"
	# Jump to timeout (3599 -> 3600) with Player ahead in altar ticks -> Player wins by timeout!
	mc.active_tick = 3599
	mc.step_tick(runner._idle_cmds(mc))
	if mc.phase != CombatTypes.MatchPhase.ROUND_RESULT or mc.player_score != 1:
		return "Timeout failed to award win to altar leader!"

	# Kill on exact final tick (3600) MUST override altar score!
	var mc2 := runner._make_match()
	runner._place_clear(mc2, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))
	mc2.player_altar_ticks = 500 # Player leads altar massively
	mc2.active_tick = 3599
	mc2.proj_sys.spawn_projectile_direct(940, 2, mc2.get_weapon(&"straight"), Vector2(0.45, 0.0), Vector2(-1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc2.sim_tick)
	mc2.step_tick(runner._idle_cmds(mc2))
	if mc2.ai_score != 1 or mc2.player_score != 0:
		return "Kill on final tick did not override altar score! p=%d a=%d" % [mc2.player_score, mc2.ai_score]
	return ""

func _test_a25() -> String:
	var mc := runner._make_match()
	var ai := AIController.new()
	ai.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 555)
	var weapons_list: Array[StringName] = [&"straight", &"curve", &"ricochet"]
	for m in range(10):
		var pw: StringName = weapons_list[m % 3]
		var aw: StringName = weapons_list[(m + 1) % 3]
		mc.start_match(pw, aw, 1000 + m)
		mc.force_active_phase()
		ai.reset_for_round(mc.sim_tick, 2000 + m)
		if mc.player_score != 0 or mc.ai_score != 0 or not mc.proj_sys.projectiles.is_empty() or not mc.proj_sys.pickups.is_empty():
			return "Dirty state after rematch #%d" % m
		if mc.player_actor.ammo != mc.get_weapon(pw).max_ammo or absf(mc.player_actor.stamina - 100.0) > 0.01:
			return "Resources not reset on rematch #%d" % m
		# Run 180 ticks of live AI vs AI simulation to verify stability and clean reset
		var ai2 := AIController.new()
		ai2.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 3000 + m)
		for _t in range(180):
			if mc.phase == CombatTypes.MatchPhase.ACTIVE:
				var c1 := ai2.compute_command(mc.player_actor, mc.ai_actor, mc)
				var c2 := ai.compute_command(mc.ai_actor, mc.player_actor, mc)
				mc.step_tick({1: c1, 2: c2})
			else:
				mc.step_tick({})
	return ""

func _test_a26() -> String:
	var main_packed: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_packed.instantiate() as MainScene
	runner.root.add_child(main_inst)
	main_inst._start_new_match(&"straight", &"ricochet")
	main_inst.match_ctrl.force_active_phase()
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(960, 1, main_inst.match_ctrl.get_weapon(&"straight"), Vector2(0.0, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, main_inst.match_ctrl.sim_tick)
	main_inst._set_paused(true)
	var snap_tick: int = main_inst.match_ctrl.sim_tick
	var snap_ppos: Vector2 = main_inst.match_ctrl.player_actor.pos
	var snap_proj: Vector2 = main_inst.match_ctrl.proj_sys.projectiles[0].pos
	var snap_stam: float = main_inst.match_ctrl.player_actor.stamina
	# Simulate 300 paused frames (5 seconds at 60Hz)
	for _i in range(300):
		main_inst._physics_process(1.0 / 60.0)
	var changed: bool = (
		main_inst.match_ctrl.sim_tick != snap_tick
		or main_inst.match_ctrl.player_actor.pos != snap_ppos
		or main_inst.match_ctrl.proj_sys.projectiles[0].pos != snap_proj
		or main_inst.match_ctrl.player_actor.stamina != snap_stam
	)
	main_inst._set_paused(false)
	main_inst._physics_process(1.0 / 60.0)
	var resumed_ok: bool = main_inst.match_ctrl.sim_tick == snap_tick + 1
	runner.root.remove_child(main_inst)
	main_inst.free()
	if changed:
		return "Simulation state mutated while paused!"
	if not resumed_ok:
		return "Simulation did not resume cleanly after unpause!"
	return ""

func _test_a27() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	var ai := AIController.new()
	ai.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 777)
	# Screen A is at (0, -5). Put AI at (0, -7) looking South, Player hidden behind screen at (0, -3)
	runner._place_clear(mc, Vector2(0.0, -3.0), Vector2(0.0, -1.0), Vector2(0.0, -7.0), Vector2(0.0, 1.0))
	for _t in range(15):
		var ac := ai.compute_command(mc.ai_actor, mc.player_actor, mc)
		mc.step_tick({1: CombatCommand.new(), 2: ac})
	if ai.enemy_visible:
		return "AI saw player directly through solid stone screen!"
	if ai.target_source == &"vision":
		return "AI target_source claimed vision while player was occluded!"
	return ""

func _test_a28() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	var ai := AIController.new()
	ai.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 888)
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	# Spawn visible projectile 5.5m away heading toward AI at 15m/s
	mc.proj_sys.spawn_projectile_direct(980, 1, mc.get_weapon(&"curve"), Vector2(-5.5, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	# Check first 12 ticks (< 0.25s = 15 ticks): AI MUST NOT instant-defend before reaction delay!
	for _t in range(12):
		var ac := ai.compute_command(mc.ai_actor, mc.player_actor, mc)
		if ac.guard_held or ac.dodge_pressed:
			return "AI reacted instantaneously before 0.25s reaction delay! tick=%d" % mc.sim_tick
		mc.step_tick({1: CombatCommand.new(), 2: ac})

	# Low stamina (10) -> AI must NOT bypass stamina check to dodge
	mc.ai_actor.stamina = 10.0
	var ac2 := ai.compute_command(mc.ai_actor, mc.player_actor, mc)
	if ac2.dodge_pressed:
		return "AI attempted illegal dodge with only 10 stamina!"
	return ""

func _test_a29() -> String:
	var arena_scn: PackedScene = load("res://scenes/arena/Arena.tscn")
	if arena_scn == null:
		return "Failed to load Arena.tscn"
	var arena_inst := arena_scn.instantiate()
	if arena_inst == null:
		return "Failed to instantiate Arena.tscn"
	runner.root.add_child(arena_inst)

	var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
	if main_scn == null:
		return "Failed to load Main.tscn"
	var main_inst := main_scn.instantiate()
	if main_inst == null:
		return "Failed to instantiate Main.tscn"
	runner.root.add_child(main_inst)

	runner.root.remove_child(arena_inst)
	arena_inst.free()
	runner.root.remove_child(main_inst)
	main_inst.free()
	return ""

func _test_a30() -> String:
	var run_sim := func(fps_step_batch: int) -> Dictionary:
		var mc := runner._make_match(&"curve", &"ricochet", 4242)
		var ai1 := AIController.new(); ai1.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 111)
		var ai2 := AIController.new(); ai2.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 222)
		var total_ticks: int = 120
		var done: int = 0
		while done < total_ticks:
			var batch: int = mini(fps_step_batch, total_ticks - done)
			for _b in range(batch):
				if mc.phase == CombatTypes.MatchPhase.ACTIVE:
					var c1 := ai1.compute_command(mc.player_actor, mc.ai_actor, mc)
					var c2 := ai2.compute_command(mc.ai_actor, mc.player_actor, mc)
					mc.step_tick({1: c1, 2: c2})
				else:
					mc.step_tick({})
				done += 1
		return {
			"p_pos": mc.player_actor.pos,
			"a_pos": mc.ai_actor.pos,
			"p_stam": mc.player_actor.stamina,
			"a_stam": mc.ai_actor.stamina,
			"p_ammo": mc.player_actor.ammo,
			"a_ammo": mc.ai_actor.ammo,
			"tick": mc.sim_tick,
		}
	var r_30fps: Dictionary = run_sim.call(2) # 2 physics ticks per 30fps render frame
	var r_120fps: Dictionary = run_sim.call(1) # 1 physics tick per step
	if r_30fps["p_pos"] != r_120fps["p_pos"] or r_30fps["a_pos"] != r_120fps["a_pos"] or r_30fps["p_stam"] != r_120fps["p_stam"]:
		return "Simulation diverged between frame batching rates!"
	return ""

func _test_w01() -> String:
	var mc := runner._make_match(&"boomerang", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 9.0), Vector2(0.0, -1.0))
	var th := CombatCommand.new(); th.aim = Vector2(1.0, 0.0); th.throw_pressed = true
	for i in range(130):
		mc.step_tick({1: th if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
		if i > 30 and mc.player_actor.ammo == 2 and mc.proj_sys.projectiles.is_empty():
			break
	if not mc.player_actor.is_alive():
		return "Boomerang self-killed its own shooter on return!"
	if mc.player_actor.ammo != 2:
		return "Boomerang failed to return safely to shooter hand! ammo=%d" % mc.player_actor.ammo
	return ""

func _test_w02() -> String:
	var mc := runner._make_match(&"spread", &"straight")
	# Distance 1.45m so all 3 darts of the 24 deg fan hit the defender's front LMB parry cone!
	runner._place_clear(mc, Vector2(-1.45, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var th := CombatCommand.new(); th.aim = Vector2(1.0, 0.0); th.throw_pressed = true
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(-1.0, 0.0); mcmd.melee_pressed = true
	var parried_cnt: int = 0
	for i in range(30):
		var evs := mc.step_tick({1: th if i == 0 else CombatCommand.new(), 2: mcmd if i == 8 else CombatCommand.new()})
		for ev in evs:
			if ev.target_id == 2 and ev.outcome == CombatTypes.HitOutcome.PARRIED:
				parried_cnt += 1
	if mc.player_actor.ammo != 6:
		return "Expected 6 ammo left after 3-dart spread volley, got %d" % mc.player_actor.ammo
	if not mc.ai_actor.is_alive():
		return "Defender died while perfect-parrying spread volley!"
	if parried_cnt != 3:
		return "Expected all 3 spread darts parried together, got %d" % parried_cnt
	if absf(mc.ai_actor.stamina - 95.0) > 0.01:
		return "Expected only 5 total stamina spent for whole spread volley parry, got %.2f" % mc.ai_actor.stamina
	return ""

func _test_w03() -> String:
	# Part 1A: Standard wire auto-reels at max range and kills enemy crossing the return line!
	var mc := runner._make_match(&"wire", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 3.0), Vector2(0.0, -1.0))
	var th := CombatCommand.new(); th.aim = Vector2(1.0, 0.0); th.throw_pressed = true
	var saw_reel: bool = false
	for i in range(85):
		mc.step_tick({1: th if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
		var wp := mc.proj_sys.has_active_wire_for(1)
		if wp != null and wp.wire_phase == 2 and not saw_reel:
			saw_reel = true
			# Place enemy onto return wire line once reeling begins!
			mc.ai_actor.pos = Vector2(-1.0, 0.0)
			mc.ai_actor.prev_pos = Vector2(-1.0, 0.0)
		if not mc.ai_actor.is_alive():
			break
	if not saw_reel:
		return "Standard wire kunai did not auto-reel back at max range!"
	if mc.ai_actor.is_alive():
		return "Wire auto-reel failed to kill enemy crossing the return line!"

	# Part 1B: Standard wire mid-flight E press triggers early reel-back immediately!
	var mc_early := runner._make_match(&"wire", &"straight")
	runner._place_clear(mc_early, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 5.0), Vector2(0.0, -1.0))
	var th_e := CombatCommand.new(); th_e.aim = Vector2(1.0, 0.0); th_e.throw_pressed = true
	for i in range(20):
		mc_early.step_tick({1: th_e if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	var wp_mid := mc_early.proj_sys.has_active_wire_for(1)
	if wp_mid == null or wp_mid.wire_phase != 0:
		return "Wire should still be outbound before mid-flight E press!"
	var reel_early := CombatCommand.new(); reel_early.aim = Vector2(1.0, 0.0); reel_early.throw_pressed = true
	mc_early.step_tick({1: reel_early, 2: CombatCommand.new()})
	if wp_mid.wire_phase != 2:
		return "Mid-flight E press on standard wire did not trigger immediate early reel-back!"

	# Part 2: LMB melee-start perfect parry on Wire CANNOT steal ownership; stays tethered & auto-reels back & staggers thrower!
	var mc2 := runner._make_match(&"wire", &"straight")
	runner._place_clear(mc2, Vector2(-3.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(-1.0, 0.0); mcmd.melee_pressed = true
	var p := mc2.proj_sys.spawn_projectile_direct(1903, 1, mc2.get_weapon(&"wire"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc2.sim_tick)
	mc2.step_tick({1: CombatCommand.new(), 2: mcmd})
	if not p.alive or p.wire_phase != 1 or p.current_owner_id == 2:
		return "Wire kunai must stay tethered (never drop or change ownership) on perfect parry! alive=%s phase=%d owner=%d" % [str(p.alive), p.wire_phase, p.current_owner_id]
	if mc2.player_actor.state != CombatTypes.ActionState.STAGGER:
		return "Wire thrower was not staggered on perfect parry deflect!"
	if not mc2.proj_sys.pickups.is_empty():
		return "Wire kunai should NEVER drop a loose pickup on perfect parry!"
	return ""

func _test_w10() -> String:
	# 1. Charged Wire across river kills dummy AND auto-grapples cleanly onto dry island with 0 loose pickups!
	var mc_k := MatchController.new()
	mc_k.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(MapDefinition.MAP_ABYSS_BRIDGES))
	mc_k.start_quest_stage(MapDefinition.load_map(MapDefinition.MAP_ABYSS_BRIDGES), &"wire", Vector2(-11.2, -4.2), Vector2(1.0, 0.0), 901, false, false, -1, 1)
	mc_k.add_quest_actor(101, "测试靶A", 2, &"straight", Vector2(-2.2, -4.2), Vector2(-1.0, 0.0), true)
	mc_k.add_quest_actor(102, "测试靶B", 2, &"straight", Vector2(9.2, 0.0), Vector2(-1.0, 0.0), true)
	# Press Q to launch charged Wire Grapple!
	var th_k := CombatCommand.new(); th_k.aim = Vector2(1.0, 0.0); th_k.charge_pressed = true
	var grappled_k: bool = false
	for i in range(110):
		var c1 := th_k if i == 0 else CombatCommand.new()
		c1.aim = Vector2(1.0, 0.0)
		mc_k.step_tick({1: c1, 101: CombatCommand.new(), 102: CombatCommand.new()})
		if mc_k.player_actor.is_grappling:
			grappled_k = true
	if mc_k.actors[1].is_alive():
		return "Charged outbound wire failed to kill dummy across river!"
	if not grappled_k or mc_k.player_actor.ammo != 1:
		return "Charged wire did not auto-grapple & restore ammo after enemy kill! grappled=%s ammo=%d" % [str(grappled_k), mc_k.player_actor.ammo]
	if not mc_k.proj_sys.pickups.is_empty():
		return "Wire dropped a loose pickup on enemy kill instead of staying tethered!"
	if mc_k.player_actor.pos.x < -3.6 or mc_k.arena.is_point_in_water(mc_k.player_actor.pos, 0.30):
		return "Wire auto-grapple after kill failed to land safely on dry island! pos=%s" % str(mc_k.player_actor.pos)

	# 2. Wall-less Abyss Bridges outer boundary: standard wire auto-reels cleanly back to hand with 0 loose pickups!
	var mc_b := MatchController.new()
	mc_b.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(MapDefinition.MAP_ABYSS_BRIDGES))
	mc_b.start_match(&"wire", &"straight", 902)
	mc_b.force_active_phase()
	runner._place_clear(mc_b, Vector2(-6.6, 0.0), Vector2(0.0, -1.0), Vector2(11.8, 0.0), Vector2(-1.0, 0.0))
	var th_n := CombatCommand.new(); th_n.aim = Vector2(0.0, -1.0); th_n.throw_pressed = true
	for i in range(85):
		mc_b.step_tick({1: th_n if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if mc_b.player_actor.ammo != 1 or not mc_b.proj_sys.pickups.is_empty():
		return "Standard wire shot off wall-less Abyss Bridges edge failed to auto-reel cleanly! ammo=%d pickups=%d" % [mc_b.player_actor.ammo, mc_b.proj_sys.pickups.size()]

	# 3. Spawn-blocked against wall: auto-reels straight back into hand (never drops pickup, never wastes grapple stamina)!
	var mc_s := runner._make_match(&"wire", &"straight")
	runner._place_clear(mc_s, Vector2(-11.55, 0.0), Vector2(-1.0, 0.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))
	var th_w := CombatCommand.new(); th_w.aim = Vector2(-1.0, 0.0); th_w.throw_pressed = true
	for i in range(25):
		mc_s.step_tick({1: th_w if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if mc_s.player_actor.ammo != 1 or not mc_s.proj_sys.pickups.is_empty():
		return "Nose-to-wall wire throw failed to return cleanly! ammo=%d pickups=%d" % [mc_s.player_actor.ammo, mc_s.proj_sys.pickups.size()]

	# 4. Reel-back snagged on pillar returns cleanly to owner's hand (never infinite-loops or drops pickup)!
	var mc_r := runner._make_match(&"wire", &"straight")
	runner._place_clear(mc_r, Vector2(-5.0, -0.5), Vector2(0.0, -1.0), Vector2(6.0, 6.0), Vector2(-1.0, 0.0))
	mc_r.player_actor.ammo = 0
	var pr := mc_r.proj_sys.spawn_projectile_direct(2904, 1, mc_r.get_weapon(&"wire"), Vector2(-5.0, -5.5), Vector2(0.0, -1.0), CombatTypes.CurveDirection.RIGHT, mc_r.sim_tick)
	pr.wire_phase = 1
	for _i in range(25):
		mc_r.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
	if mc_r.player_actor.ammo != 1 or not mc_r.proj_sys.pickups.is_empty():
		return "Reeling wire snagged on stone pillar failed to return cleanly! ammo=%d pickups=%d" % [mc_r.player_actor.ammo, mc_r.proj_sys.pickups.size()]

	# 5. Breakable Shoji paper door: breaks door AND auto-reels cleanly back to hand (never drops pickup)!
	var mc_d := MatchController.new()
	mc_d.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(MapDefinition.MAP_SHOJI_MANOR))
	mc_d.start_match(&"wire", &"straight", 905)
	mc_d.force_active_phase()
	runner._place_clear(mc_d, Vector2(0.5, -5.6), Vector2(1.0, 0.0), Vector2(-6.0, 6.0), Vector2(1.0, 0.0))
	var th_d := CombatCommand.new(); th_d.aim = Vector2(1.0, 0.0); th_d.throw_pressed = true
	for i in range(45):
		mc_d.step_tick({1: th_d if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if not mc_d.arena.is_wall_broken(&"shoji_ne_w") or mc_d.player_actor.ammo != 1 or not mc_d.proj_sys.pickups.is_empty():
		return "Wire hitting Shoji door failed to break & return! broken=%s ammo=%d pickups=%d" % [str(mc_d.arena.is_wall_broken(&"shoji_ne_w")), mc_d.player_actor.ammo, mc_d.proj_sys.pickups.size()]

	# 6. Quest Scroll 01 Step 0 ("影索飞钩跨江"): R toggle -> E charged throw auto-grapples across river & credits objective!
	var qmc := MatchController.new()
	qmc.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(MapDefinition.MAP_ABYSS_BRIDGES))
	var qd := QuestDirector.new()
	qmc.feedback_emitted.connect(qd.on_feedback_event)
	qd.start_chapter(&"scroll_01_bridges_wire_boomerang", qmc)
	qd.advance_dialogue()
	var sp_p: Vector2 = qmc.player_actor.pos
	if qmc.arena.is_segment_blocked(sp_p, sp_p + Vector2(2.0, 0.0), 0.08):
		return "Wire Mastery quest spawn is blocked immediately to the East! pos=%s" % str(sp_p)
	var q_th := CombatCommand.new(); q_th.aim = Vector2(1.0, 0.0); q_th.charge_pressed = true
	for i in range(95):
		var cmds: Dictionary = qd.compute_npc_commands()
		var pcmd := q_th if i == 0 else CombatCommand.new()
		pcmd.aim = Vector2(1.0, 0.0)
		cmds[1] = pcmd
		qmc.step_tick(cmds)
		qd.step_tick()
		if qd.count_wire_grapple >= 1:
			break
	if qd.count_wire_grapple < 1:
		return "Wire Mastery quest Q charged wire did not auto-grapple & credit count_wire_grapple!"
	return ""

func _test_w04() -> String:
	var mc := runner._make_match(&"split", &"straight")
	runner._place_clear(mc, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -2.6), Vector2(0.0, 1.0))
	var th := CombatCommand.new(); th.aim = Vector2(1.0, 0.0); th.throw_pressed = true
	var triggered := false
	for i in range(60):
		var cmd := CombatCommand.new()
		if i == 0:
			cmd = th
		elif not triggered:
			var mother := mc.proj_sys.has_active_split_mother_for(1)
			if mother != null and mother.pos.x >= -0.15:
				cmd.throw_pressed = true
				triggered = true
		mc.step_tick({1: cmd, 2: CombatCommand.new()})
		if not mc.ai_actor.is_alive():
			break
	if not triggered:
		return "Failed to trigger mid-air split!"
	if mc.ai_actor.is_alive():
		return "Split perpendicular child blade failed to kill lateral target!"
	return ""

func _test_w05() -> String:
	var mc := runner._make_match(&"pincer", &"straight")
	# Pillar NW is at (-5, -3), size 1.6x1.6. Place shooter at (-5, -7.2), target behind pillar at (-5, 0.8)
	runner._place_clear(mc, Vector2(-5.0, -7.2), Vector2(0.0, 1.0), Vector2(-5.0, 0.8), Vector2(0.0, -1.0))
	var th := CombatCommand.new()
	th.aim = Vector2(0.0, 1.0)
	th.aim_distance = 8.0
	th.use_cursor_curve_aim = true
	th.throw_pressed = true
	for i in range(60):
		mc.step_tick({1: th if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
		if not mc.ai_actor.is_alive():
			break
	if mc.ai_actor.is_alive():
		return "Pincer dual-curve failed to wrap around pillar and converge on target behind cover!"
	return ""

func _test_w06() -> String:
	# 1. Full stamina E throw-block CANNOT knock down Heavy Fuma Shuriken -> LETHAL with unblockable_bypass!
	var mc := runner._make_match(&"heavy", &"straight")
	runner._place_clear(mc, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var tcmd := CombatCommand.new(); tcmd.aim = Vector2(-1.0, 0.0); tcmd.throw_pressed = true
	mc.ai_actor.stamina = 100.0
	mc.proj_sys.spawn_projectile_direct(1906, 1, mc.get_weapon(&"heavy"), Vector2(-0.55, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	var evs_tb := mc.step_tick({1: CombatCommand.new(), 2: tcmd})
	if mc.ai_actor.is_alive():
		return "Heavy shuriken should NOT be knockable by E throw-block!"
	var got_unblockable_tb := false
	for ev in evs_tb:
		if ev.target_id == 2 and ev.outcome == CombatTypes.HitOutcome.LETHAL and ev.extra_tag == &"unblockable_bypass":
			got_unblockable_tb = true
	if not got_unblockable_tb:
		return "Expected unblockable_bypass tag when E throw-blocking Heavy Fuma Shuriken!"

	# 2. Full stamina Katana Step 1 Perfect Parry CANNOT reflect Heavy Fuma Shuriken -> LETHAL!
	var mc2 := runner._make_match(&"heavy", &"straight")
	runner._place_clear(mc2, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(-1.0, 0.0); mcmd.melee_pressed = true
	mc2.ai_actor.stamina = 100.0
	mc2.proj_sys.spawn_projectile_direct(1907, 1, mc2.get_weapon(&"heavy"), Vector2(-0.55, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc2.sim_tick)
	var evs_mp := mc2.step_tick({1: CombatCommand.new(), 2: mcmd})
	if mc2.ai_actor.is_alive():
		return "Heavy shuriken should NOT be parried/reflected by Katana Step 1!"
	var got_unblockable_mp := false
	for ev in evs_mp:
		if ev.target_id == 2 and ev.outcome == CombatTypes.HitOutcome.LETHAL and ev.extra_tag == &"unblockable_bypass":
			got_unblockable_mp = true
	if not got_unblockable_mp:
		return "Expected unblockable_bypass tag when Katana-parrying Heavy Fuma Shuriken!"

	# 3. Full stamina Katana Step 2 Wide Sweep (DEFLECT_DROP) CANNOT knock down Heavy Fuma Shuriken -> LETHAL!
	var mc2b := runner._make_match(&"heavy", &"straight")
	runner._place_clear(mc2b, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc2b.ai_actor.melee_combo_next_step = 1 # Force Step 2 (index 1, DEFLECT_DROP)
	mc2b.ai_actor.melee_combo_expire_tick = mc2b.sim_tick + 30
	mc2b.step_tick({1: CombatCommand.new(), 2: mcmd})
	if mc2b.ai_actor.melee_combo_step != 1 or mc2b.ai_actor.get_active_melee_deflect_mode(mc2b.sim_tick) != CombatTypes.MeleeDeflectMode.DEFLECT_DROP:
		return "Failed to enter Katana Step 2 DEFLECT_DROP window! step=%d" % mc2b.ai_actor.melee_combo_step
	mc2b.proj_sys.spawn_projectile_direct(1910, 1, mc2b.get_weapon(&"heavy"), Vector2(mc2b.ai_actor.pos.x - 0.55, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc2b.sim_tick)
	mc2b.step_tick(runner._idle_cmds(mc2b))
	if mc2b.ai_actor.is_alive():
		return "Heavy shuriken should NOT be knocked down by Katana Step 2 sweep!"

	# 4. Full stamina Katana Step 3 Precise Parry CANNOT reflect Heavy Fuma Shuriken -> LETHAL!
	var mc2c := runner._make_match(&"heavy", &"straight")
	runner._place_clear(mc2c, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc2c.ai_actor.melee_combo_next_step = 2 # Force Step 3 (index 2, PRECISE_PARRY)
	mc2c.ai_actor.melee_combo_expire_tick = mc2c.sim_tick + 30
	mc2c.step_tick({1: CombatCommand.new(), 2: mcmd})
	if mc2c.ai_actor.melee_combo_step != 2 or mc2c.ai_actor.get_active_melee_deflect_mode(mc2c.sim_tick) != CombatTypes.MeleeDeflectMode.PRECISE_PARRY:
		return "Failed to enter Katana Step 3 PRECISE_PARRY window! step=%d" % mc2c.ai_actor.melee_combo_step
	mc2c.proj_sys.spawn_projectile_direct(1911, 1, mc2c.get_weapon(&"heavy"), Vector2(mc2c.ai_actor.pos.x - 0.55, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc2c.sim_tick)
	mc2c.step_tick(runner._idle_cmds(mc2c))
	if mc2c.ai_actor.is_alive():
		return "Heavy shuriken should NOT be reflected by Katana Step 3 precise parry!"

	# 5. Side dash dodge cleanly evades Heavy Fuma Shuriken!
	var mc_ev := runner._make_match(&"heavy", &"straight")
	runner._place_clear(mc_ev, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc_ev.proj_sys.spawn_projectile_direct(1912, 1, mc_ev.get_weapon(&"heavy"), Vector2(-2.2, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc_ev.sim_tick)
	var dcmd := CombatCommand.new(); dcmd.move = Vector2(0.0, 1.0); dcmd.aim = Vector2(-1.0, 0.0); dcmd.dodge_pressed = true
	for i in range(18):
		mc_ev.step_tick({1: CombatCommand.new(), 2: dcmd if i == 0 else CombatCommand.new()})
	if not mc_ev.ai_actor.is_alive():
		return "Side-dashing defender should survive Heavy Fuma Shuriken!"

	# 6. Heavy Fuma wheel still crushes incoming enemy light shuriken mid-air and continues forward!
	var mc3 := runner._make_match(&"heavy", &"straight")
	runner._place_clear(mc3, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(8.0, 0.0), Vector2(-1.0, 0.0))
	var hp := mc3.proj_sys.spawn_projectile_direct(1908, 1, mc3.get_weapon(&"heavy"), Vector2(-1.0, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc3.sim_tick)
	var lp := mc3.proj_sys.spawn_projectile_direct(1909, 2, mc3.get_weapon(&"straight"), Vector2(1.0, 0.0), Vector2(-1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc3.sim_tick)
	for _k in range(10):
		mc3.step_tick(runner._idle_cmds(mc3))
	if not hp.alive or lp.alive:
		return "Heavy Fuma wheel failed to crush opposing light shuriken! heavy_alive=%s light_alive=%s" % [str(hp.alive), str(lp.alive)]
	return ""

func _test_w07() -> String:
	var mc := runner._make_match(&"delay", &"straight")
	# Player at (-4, 0) deploys blade east to (0, 0), then pivots mouse north to (0, -4) where AI stands, and clicks LMB!
	runner._place_clear(mc, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -4.0), Vector2(0.0, 1.0))
	var th := CombatCommand.new()
	th.aim = Vector2(1.0, 0.0)
	th.aim_distance = 4.0
	th.aim_world_pos = Vector2(0.0, 0.0)
	th.has_aim_world_pos = true
	th.throw_pressed = true
	var fired_second := false
	for i in range(60):
		var cmd := CombatCommand.new()
		if i == 0:
			cmd = th
		else:
			cmd.aim = Vector2(1.0, -1.0).normalized()
			cmd.aim_world_pos = Vector2(0.0, -4.0)
			cmd.has_aim_world_pos = true
			var dp := mc.proj_sys.has_active_delay_for(1)
			if not fired_second and dp != null and dp.delay_phase == 1:
				cmd.throw_pressed = true
				fired_second = true
		mc.step_tick({1: cmd, 2: CombatCommand.new()})
		if not mc.ai_actor.is_alive():
			break
	if not fired_second:
		return "Delay moonblade never entered hover phase for manual trigger!"
	if mc.ai_actor.is_alive():
		return "Delay moonblade failed to pivot toward live mouse & kill off-angle target on 2nd click!"
	return ""

func _test_w08() -> String:
	var mc := runner._make_match(&"smoke", &"straight")
	# Put AI safely out of the line of fire so round stays ACTIVE during path-smoke & speed checks
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 9.0), Vector2(0.0, -1.0))
	# 1. Fire smoke kunai east across courtyard -> leaves multiple expanding smoke puffs along path!
	var th := CombatCommand.new(); th.aim = Vector2(1.0, 0.0); th.throw_pressed = true
	for i in range(30):
		mc.step_tick({1: th if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if mc.proj_sys.smoke_clouds.size() < 3:
		return "Expected multiple path-trail smoke puffs along flight path, got %d" % mc.proj_sys.smoke_clouds.size()

	# 2. Verify smoke expands smoothly over time
	var sc0 := mc.proj_sys.smoke_clouds[0]
	var r_initial: float = sc0.radius
	for _e in range(25):
		mc.step_tick(runner._idle_cmds(mc))
	if sc0.radius <= r_initial + 0.15:
		return "Smoke puff did not expand over time! initial=%.2f later=%.2f" % [r_initial, sc0.radius]

	# 3. Verify +30% movement speed boost inside smoke mist (~6.5 m/s vs 5.0 m/s normal)
	mc.player_actor.pos = sc0.pos
	mc.player_actor.prev_pos = sc0.pos
	var mv := CombatCommand.new(); mv.move = Vector2(1.0, 0.0); mv.aim = Vector2(1.0, 0.0)
	for _m in range(8):
		mc.step_tick({1: mv, 2: CombatCommand.new()})
	if not mc.player_actor.in_smoke_mist or mc.player_actor.velocity.length() < 6.2:
		return "Expected +30%% speed boost inside smoke (>=6.2 m/s), got %.2f (in_smoke=%s)" % [mc.player_actor.velocity.length(), str(mc.player_actor.in_smoke_mist)]

	# 4. Verify extended perfect parry window inside smoke (+12 ticks -> 30 ticks) & LMB melee parry works!
	var mc2 := runner._make_match(&"smoke", &"straight")
	runner._place_clear(mc2, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(8.0, 6.0), Vector2(-1.0, 0.0))
	var sc_p := mc2.proj_sys.spawn_smoke_cloud(Vector2(0.0, 0.0), 1.5, 2.0, 200, mc2.sim_tick, 1, 1.30, 12)
	mc2.step_tick(runner._idle_cmds(mc2))
	if mc2.player_actor.get_effective_parry_window_ticks() < 30:
		return "Smoke mist did not extend effective parry window to >=30 ticks! got=%d" % mc2.player_actor.get_effective_parry_window_ticks()
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(1.0, 0.0); mcmd.melee_pressed = true
	mc2.proj_sys.spawn_projectile_direct(1988, 2, mc2.get_weapon(&"straight"), Vector2(0.46, 0.0), Vector2(-1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc2.sim_tick)
	var evs := mc2.step_tick({1: mcmd, 2: CombatCommand.new()})
	var got_parry := false
	for ev in evs:
		if ev.target_id == 1 and ev.outcome == CombatTypes.HitOutcome.PARRIED:
			got_parry = true
	if not got_parry:
		return "Smoke mist LMB melee parry failed!"

	# 5. Verify smoke dissipates cleanly on expiry
	for _x in range(210):
		mc2.step_tick(runner._idle_cmds(mc2))
	if sc_p.alive:
		return "Expanding smoke cloud did not disappear cleanly at expiry!"
	return ""

func _test_c01() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 6.0), Vector2(-1.0, 0.0))
	# Verify Q tap enters auto-charge and RMB dash cancels cleanly
	var qtap := CombatCommand.new(); qtap.aim = Vector2(1.0, 0.0); qtap.charge_pressed = true
	mc.step_tick({1: qtap, 2: CombatCommand.new()})
	if not mc.player_actor.is_charging:
		return "Failed to enter Q auto-charge state!"
	var dcancel := CombatCommand.new(); dcancel.aim = Vector2(1.0, 0.0); dcancel.move = Vector2(-1.0, 0.0); dcancel.dodge_pressed = true
	mc.step_tick({1: dcancel, 2: CombatCommand.new()})
	if mc.player_actor.is_charging or mc.player_actor.state != CombatTypes.ActionState.DODGE:
		return "RMB dash did not cancel charging cleanly!"
	# Wait dodge + recovery, then fire full charged sniper via Q!
	for _c in range(25):
		mc.step_tick(runner._idle_cmds(mc))
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.0), 8.0)
	if mc.proj_sys.projectiles.is_empty():
		return "Charged straight projectile did not spawn!"
	var p := mc.proj_sys.projectiles[0]
	if not p.is_charged or p.speed < 31.5 or absf(p.block_stamina_cost_override - 40.0) > 0.01:
		return "Charged straight stats mismatch: speed=%.1f blk=%.1f" % [p.speed, p.block_stamina_cost_override]
	return ""

func _test_c02() -> String:
	var mc := runner._make_match(&"curve", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 6.0), Vector2(-1.0, 0.0))
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.0), 7.5)
	if mc.proj_sys.projectiles.is_empty():
		return "Charged curve projectile did not spawn!"
	var p := mc.proj_sys.projectiles[0]
	if absf(rad_to_deg(p.curve_angular_speed_rad) - 185.0) > 1.0:
		return "Expected 185 deg/s charged curve angular speed, got %.1f" % rad_to_deg(p.curve_angular_speed_rad)
	return ""

func _test_c03() -> String:
	var mc := runner._make_match(&"ricochet", &"straight")
	runner._place_clear(mc, Vector2(9.5, 0.0), Vector2(1.0, 0.25).normalized(), Vector2(-9.0, -9.0), Vector2(1.0, 0.0))
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.25).normalized(), 6.0)
	if mc.proj_sys.projectiles.is_empty():
		return "Charged ricochet did not spawn!"
	var p := mc.proj_sys.projectiles[0]
	if p.wall_bounces_remaining != 5:
		return "Expected 5 bounce budget on charged ricochet, got %d" % p.wall_bounces_remaining
	var initial_spd: float = p.speed
	for _t in range(25):
		mc.step_tick(runner._idle_cmds(mc))
		if p.bounce_count >= 1:
			break
	if p.bounce_count < 1 or p.speed <= initial_spd + 1.0:
		return "Charged ricochet did not accelerate on wall bounce! bounces=%d spd=%.2f" % [p.bounce_count, p.speed]
	return ""

func _test_c04() -> String:
	var mc := runner._make_match(&"boomerang", &"straight")
	runner._place_clear(mc, Vector2(-5.0, 0.0), Vector2(1.0, 0.0), Vector2(8.0, 8.0), Vector2(-1.0, 0.0))
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.0), 4.0)
	if mc.proj_sys.projectiles.is_empty():
		return "Charged boomerang did not spawn!"
	var p := mc.proj_sys.projectiles[0]
	if p.boomerang_hover_ticks < 70 or absf(p.boomerang_saw_radius - 0.24) > 0.01:
		return "Charged boomerang hover/radius mismatch: ticks=%d r=%.2f" % [p.boomerang_hover_ticks, p.boomerang_saw_radius]
	return ""

func _test_c05() -> String:
	var mc := runner._make_match(&"spread", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 6.0), Vector2(-1.0, 0.0))
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.0), 8.0)
	if mc.proj_sys.projectiles.size() != 3:
		return "Expected 3 sequential burst darts, got %d" % mc.proj_sys.projectiles.size()
	var p0 := mc.proj_sys.projectiles[0]
	var p2 := mc.proj_sys.projectiles[2]
	if absf(p0.speed - 21.0) > 0.1 or (p2.defer_move_until_tick - p0.defer_move_until_tick) != 8:
		return "Charged spread speed/burst stagger mismatch! spd=%.1f gap=%d" % [p0.speed, p2.defer_move_until_tick - p0.defer_move_until_tick]
	return ""

func _test_c06() -> String:
	# Part 1: Charged wire auto-grapples at max range and restores kunai ammo!
	var mc := runner._make_match(&"wire", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 8.0), Vector2(0.0, -1.0))
	var start_x: float = mc.player_actor.pos.x
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.0), 12.0)
	var grappled: bool = false
	for _s in range(95):
		mc.step_tick(runner._idle_cmds(mc))
		if mc.player_actor.is_grappling:
			grappled = true
	if not grappled:
		return "Charged wire did not auto-grapple at max range!"
	if mc.player_actor.ammo != 1:
		return "Wire grapple did not restore kunai ammo!"
	if mc.player_actor.pos.x <= start_x + 4.0:
		return "Wire grapple did not pull player across arena! dx=%.2f" % (mc.player_actor.pos.x - start_x)

	# Part 2: Charged wire mid-flight E press triggers immediate early grapple!
	var mc2 := runner._make_match(&"wire", &"straight")
	runner._place_clear(mc2, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 8.0), Vector2(0.0, -1.0))
	var sx2: float = mc2.player_actor.pos.x
	runner._perform_full_charge_throw(mc2, Vector2(1.0, 0.0), 12.0)
	for _s in range(12):
		mc2.step_tick(runner._idle_cmds(mc2))
	var early_g := CombatCommand.new(); early_g.aim = Vector2(1.0, 0.0); early_g.throw_pressed = true
	mc2.step_tick({1: early_g, 2: CombatCommand.new()})
	if not mc2.player_actor.is_grappling:
		return "Mid-flight E press on charged wire did not trigger immediate early Wire Grapple!"
	for _s in range(25):
		mc2.step_tick(runner._idle_cmds(mc2))
	if mc2.player_actor.pos.x <= sx2 + 2.5 or mc2.player_actor.ammo != 1:
		return "Early mid-flight Wire Grapple failed to pull player & restore ammo! dx=%.2f ammo=%d" % [mc2.player_actor.pos.x - sx2, mc2.player_actor.ammo]

	# Part 3: Low stamina (<20) on charged wire safely falls back to fast reel (never loses kunai)!
	var mc3 := runner._make_match(&"wire", &"straight")
	runner._place_clear(mc3, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 8.0), Vector2(0.0, -1.0))
	mc3.player_actor.stamina = 5.0
	mc3.player_actor.last_stamina_spend_tick = mc3.sim_tick
	runner._perform_full_charge_throw(mc3, Vector2(1.0, 0.0), 12.0)
	mc3.player_actor.stamina = 5.0
	mc3.player_actor.last_stamina_spend_tick = mc3.sim_tick
	for _s in range(12):
		mc3.step_tick(runner._idle_cmds(mc3))
	mc3.player_actor.stamina = 5.0
	var eg3 := CombatCommand.new(); eg3.aim = Vector2(1.0, 0.0); eg3.throw_pressed = true
	mc3.step_tick({1: eg3, 2: CombatCommand.new()})
	if mc3.player_actor.is_grappling:
		return "Charged wire with <20 stamina should fall back to reel, not grapple!"
	for _s in range(45):
		mc3.step_tick(runner._idle_cmds(mc3))
	if mc3.player_actor.ammo != 1:
		return "Low-stamina charged wire fallback failed to return kunai to hand! ammo=%d" % mc3.player_actor.ammo
	return ""

func _test_c07() -> String:
	var mc := runner._make_match(&"split", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.0), 6.0)
	if mc.player_actor.ammo != 1:
		return "Charged split should consume 2 ammo (leaving 1), got %d" % mc.player_actor.ammo
	var trig := CombatCommand.new(); trig.aim = Vector2(1.0, 0.0); trig.throw_pressed = true
	mc.step_tick({1: trig, 2: CombatCommand.new()})
	var child_cnt: int = 0
	for pr in mc.proj_sys.projectiles:
		if pr.is_split_child:
			child_cnt += 1
	if child_cnt != 6:
		return "Expected 6 radial starburst child blades, got %d" % child_cnt
	return ""

func _test_c08() -> String:
	var mc := runner._make_match(&"pincer", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.0), 5.0)
	if mc.proj_sys.projectiles.size() != 2:
		return "Expected 2 charged pincer blades, got %d" % mc.proj_sys.projectiles.size()
	var p0 := mc.proj_sys.projectiles[0]
	var orig_cdir: int = p0.curve_direction
	for _t in range(30):
		mc.step_tick(runner._idle_cmds(mc))
	if p0.curve_direction != -orig_cdir:
		return "Charged pincer did not flip curvature for figure-8 second scissor!"
	return ""

func _test_c09() -> String:
	var mc := runner._make_match(&"heavy", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.0), 8.0)
	if mc.proj_sys.projectiles.is_empty():
		return "Charged heavy shuriken did not spawn!"
	var p := mc.proj_sys.projectiles[0]
	if absf(p.block_stamina_cost_override - 65.0) > 0.01 or p.wall_bounces_remaining != 1 or p.heavy_saw_linger_ticks < 58:
		return "Charged heavy mismatch: blk=%.1f bounce=%d saw=%d" % [p.block_stamina_cost_override, p.wall_bounces_remaining, p.heavy_saw_linger_ticks]
	return ""

func _test_c10() -> String:
	var mc := runner._make_match(&"delay", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.0), 5.0)
	if mc.proj_sys.projectiles.size() != 3 or mc.player_actor.ammo != 0:
		return "Charged delay should deploy 3 blades (0 ammo left), got projs=%d ammo=%d" % [mc.proj_sys.projectiles.size(), mc.player_actor.ammo]
	for _t in range(18):
		mc.step_tick(runner._idle_cmds(mc))
	var fire := CombatCommand.new()
	fire.aim = Vector2(1.0, 0.0)
	fire.aim_world_pos = Vector2(6.0, 0.0)
	fire.has_aim_world_pos = true
	fire.throw_pressed = true
	mc.step_tick({1: fire, 2: CombatCommand.new()})
	var dashing: int = 0
	for pr in mc.proj_sys.projectiles:
		if pr.delay_phase == 2:
			dashing += 1
	if dashing != 3:
		return "Expected all 3 hovering delay blades to fire together, got %d" % dashing
	return ""

func _test_c11() -> String:
	var mc := runner._make_match(&"smoke", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	var before_stam: float = mc.player_actor.stamina
	runner._perform_full_charge_throw(mc, Vector2(1.0, 0.0), 6.0, Vector2(1.0, 0.0))
	var start_x: float = mc.player_actor.pos.x
	for _s in range(10):
		mc.step_tick(runner._idle_cmds(mc))
	var found_wide := false
	for sc in mc.proj_sys.smoke_clouds:
		if sc.max_radius >= 2.7:
			found_wide = true
	if not found_wide:
		return "Charged smoke did not spawn wide 2.75m ink mist!"
	if mc.player_actor.pos.x <= start_x + 0.8 or mc.player_actor.stamina < before_stam - 0.1:
		return "Charged smoke did not grant free shadow-mist slide! dx=%.2f stam=%.1f" % [mc.player_actor.pos.x - start_x, mc.player_actor.stamina]
	return ""

func _test_c12() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	var start_ammo: int = mc.player_actor.ammo
	var auto_fired_tick: int = -1
	for i in range(40):
		var cmd := CombatCommand.new()
		cmd.aim = Vector2(1.0, 0.0)
		cmd.charge_pressed = (i == 0)
		mc.step_tick({1: cmd, 2: CombatCommand.new()})
		if auto_fired_tick < 0 and not mc.proj_sys.projectiles.is_empty():
			auto_fired_tick = i
	if auto_fired_tick < 0:
		return "Q auto-charge did not auto-fire upon reaching 100%!"
	var p := mc.proj_sys.projectiles[0]
	if not p.is_charged or p.speed < 31.5:
		return "Auto-fired straight shot was not charged! charged=%s spd=%.1f" % [str(p.is_charged), p.speed]
	if mc.player_actor.ammo != start_ammo - 1 or mc.player_actor.is_charging:
		return "Ammo/state mismatch after Q auto-fire! ammo=%d charging=%s" % [mc.player_actor.ammo, str(mc.player_actor.is_charging)]

	# Pressing Q a 2nd time mid-charge cancels cleanly without spending ammo!
	var mc2 := runner._make_match(&"ricochet", &"straight")
	runner._place_clear(mc2, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	var a2_before: int = mc2.player_actor.ammo
	var q1 := CombatCommand.new(); q1.aim = Vector2(1.0, 0.0); q1.charge_pressed = true
	mc2.step_tick({1: q1, 2: CombatCommand.new()})
	for _t in range(8):
		mc2.step_tick(runner._idle_cmds(mc2))
	if not mc2.player_actor.is_charging:
		return "Ricochet Q auto-charge did not stay active!"
	mc2.step_tick({1: q1, 2: CombatCommand.new()})
	if mc2.player_actor.is_charging or mc2.player_actor.ammo != a2_before:
		return "2nd Q press did not cancel auto-charge cleanly! charging=%s ammo=%d" % [str(mc2.player_actor.is_charging), mc2.player_actor.ammo]
	return ""

func _test_s01() -> String:
	var cfg := BuildConfig.load_default()
	var base_t: CombatTuning = load("res://data/combat/default_combat_tuning.tres")
	var base_w: WeaponDefinition = load("res://data/weapons/straight.tres")
	var empty_b := ActorBuild.create_empty(0)
	var baked := empty_b.bake_for_actor(base_t, base_w, cfg)
	var et: CombatTuning = baked["tuning"]
	var ew: WeaponDefinition = baked["weapon"]
	if absf(et.move_speed - base_t.move_speed) > 1e-5 or absf(et.max_stamina - base_t.max_stamina) > 1e-5:
		return "0-point tuning drifted from baseline!"
	if et.perfect_guard_ticks != base_t.perfect_guard_ticks or absf(ew.speed - base_w.speed) > 1e-5 or ew.max_ammo != base_w.max_ammo:
		return "0-point weapon or parry window drifted from baseline!"
	return ""

func _test_s02() -> String:
	var cfg := BuildConfig.load_default()
	var b := ActorBuild.create_from_dict({
		BuildConfig.STAT_MOVE_SPEED: 99,
		BuildConfig.STAT_PROJ_SPEED: 99,
		BuildConfig.STAT_AMMO: -5,
		BuildConfig.STAT_PARRY_WINDOW: 4,
	}, 10, cfg)
	if b.get_level(BuildConfig.STAT_MOVE_SPEED) > cfg.max_move_speed:
		return "Exceeded per-stat max level for move_speed!"
	if b.get_level(BuildConfig.STAT_AMMO) < 0:
		return "Negative stat level was not clamped to 0!"
	if b.get_total_spent() > 10:
		return "Total spent %d exceeded budget 10!" % b.get_total_spent()
	if b.try_add(BuildConfig.STAT_STAMINA, cfg):
		return "Allowed adding points when budget was already full!"
	b.set_budget_and_clamp(0, cfg)
	if b.get_total_spent() != 0:
		return "Clamping to 0-point pure mode left %d spent points!" % b.get_total_spent()
	return ""

func _test_s03() -> String:
	var cfg := BuildConfig.load_default()
	var b := ActorBuild.create_from_dict({
		BuildConfig.STAT_MOVE_SPEED: 5,
		BuildConfig.STAT_STAMINA: 5,
		BuildConfig.STAT_DODGE: 4,
	}, 18, cfg)
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 301, b, ActorBuild.create_empty(0))
	mc.force_active_phase()
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))

	if absf(mc.player_actor.stamina - 150.0) > 0.1:
		return "Stamina +5 expected 150 max_stamina, got %.1f" % mc.player_actor.stamina

	# Walk 30 ticks right: baseline 5.0 m/s (~2.5m), +25% = 6.25 m/s (~3.0m after 3-tick accel)
	var start_x: float = mc.player_actor.pos.x
	for _i in range(30):
		var c := CombatCommand.new(); c.move = Vector2(1.0, 0.0); c.aim = Vector2(1.0, 0.0)
		mc.step_tick({1: c, 2: CombatCommand.new()})
	var moved_dx: float = mc.player_actor.pos.x - start_x
	if moved_dx < 2.85:
		return "Move speed +5 moved too little over 30 ticks: %.3fm" % moved_dx

	# Dodge +4 -> distance 2.5 * 1.32 = 3.30m, recovery reduced from 7 -> 3 ticks
	var dodge_start_x: float = mc.player_actor.pos.x
	for i in range(16):
		var dc := CombatCommand.new(); dc.move = Vector2(1.0, 0.0); dc.aim = Vector2(1.0, 0.0); dc.dodge_pressed = (i == 0)
		mc.step_tick({1: dc, 2: CombatCommand.new()})
	var dodge_dx: float = mc.player_actor.pos.x - dodge_start_x
	if dodge_dx < 3.15:
		return "Dodge +4 distance too short: %.3fm (expected ~3.30m)" % dodge_dx
	if mc.player_actor.state != CombatTypes.ActionState.FREE:
		return "Dodge +4 should have finished reduced recovery by tick 16, state=%s" % CombatTypes.state_name(mc.player_actor.state)

	# Verify dodge STILL has NO i-frames!
	runner._place_clear(mc, Vector2(-2.0, 0.0), Vector2(1.0, 0.0), Vector2(4.0, 0.0), Vector2(-1.0, 0.0))
	mc.proj_sys.spawn_projectile_direct(9001, 2, mc.get_weapon(&"straight"), Vector2(-0.5, 0.0), Vector2(-1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	for i in range(6):
		var d2 := CombatCommand.new(); d2.move = Vector2(1.0, 0.0); d2.aim = Vector2(1.0, 0.0); d2.dodge_pressed = (i == 0)
		mc.step_tick({1: d2, 2: CombatCommand.new()})
	if mc.player_actor.is_alive():
		return "Dodge with stat bonuses unexpectedly granted i-frames!"
	return ""

func _test_s04() -> String:
	var cfg := BuildConfig.load_default()
	var b := ActorBuild.create_from_dict({BuildConfig.STAT_PROJ_SPEED: 5}, 10, cfg) # +25%
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 304, b, ActorBuild.create_empty(0))
	mc.force_active_phase()
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))

	# Standard throw -> 20 * 1.25 = 25.0 m/s
	for i in range(14):
		var c := CombatCommand.new(); c.aim = Vector2(1.0, 0.0); c.throw_pressed = (i == 0)
		mc.step_tick({1: c, 2: CombatCommand.new()})
	if mc.proj_sys.projectiles.is_empty() or absf(mc.proj_sys.projectiles[0].speed - 25.0) > 0.1:
		return "Straight +5 proj_speed expected 25.0 m/s!"
	mc.proj_sys.clear_all()
	for _wait in range(30):
		mc.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
	mc.player_actor.next_throw_allowed_tick = 0

	# Charged Straight Sniper via Q -> 32 * 1.25 = 40.0 m/s
	for i in range(40):
		var c2 := CombatCommand.new(); c2.aim = Vector2(1.0, 0.0)
		c2.charge_pressed = (i == 0)
		mc.step_tick({1: c2, 2: CombatCommand.new()})
		if not mc.proj_sys.projectiles.is_empty():
			break
	if mc.proj_sys.projectiles.is_empty() or absf(mc.proj_sys.projectiles[0].speed - 40.0) > 0.1:
		return "Charged Straight +5 proj_speed expected 40.0 m/s!"

	# Curve +5 proj_speed must STILL converge accurately through target cursor!
	var mc2 := MatchController.new()
	mc2.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc2.start_match(&"curve", &"straight", 305, b, ActorBuild.create_empty(0))
	mc2.force_active_phase()
	runner._place_clear(mc2, Vector2(-3.0, 0.0), Vector2(1.0, 0.0), Vector2(3.0, 0.0), Vector2(-1.0, 0.0))
	for i in range(60):
		var c3 := CombatCommand.new(); c3.aim = Vector2(1.0, 0.0); c3.aim_distance = 6.0; c3.use_cursor_curve_aim = true; c3.throw_pressed = (i == 0)
		mc2.step_tick({1: c3, 2: CombatCommand.new()})
		if not mc2.ai_actor.is_alive():
			break
	if mc2.ai_actor.is_alive():
		return "Accelerated Curve Shuriken missed cursor-converged target!"
	return ""

func _test_s05() -> String:
	var cfg := BuildConfig.load_default()
	var b := ActorBuild.create_from_dict({BuildConfig.STAT_AMMO: 3}, 10, cfg)

	# Spread: 9 + 3*3 = 18
	var mc_sp := MatchController.new()
	mc_sp.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc_sp.start_match(&"spread", &"pincer", 306, b, b)
	if mc_sp.player_actor.ammo != 18:
		return "Spread ammo +3 expected 18, got %d" % mc_sp.player_actor.ammo
	if mc_sp.ai_actor.ammo != 12:
		return "Pincer ammo +3 expected 12, got %d" % mc_sp.ai_actor.ammo

	# Wire: 1 + 3 = 4 reserve ammo, strictly max 1 active wire, backup throwable after parry-snap!
	var mc_w := MatchController.new()
	mc_w.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc_w.start_match(&"wire", &"straight", 307, b, ActorBuild.create_empty(0))
	mc_w.force_active_phase()
	runner._place_clear(mc_w, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	if mc_w.player_actor.ammo != 4:
		return "Wire ammo +3 expected 4, got %d" % mc_w.player_actor.ammo

	# Throw wire #1 -> AI perfect-parries -> staggers thrower while keeping wire tethered & auto-reeling back to restore ammo to 4!
	var snapped := false
	for i in range(30):
		var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0); c1.throw_pressed = (i == 0)
		var c2 := CombatCommand.new(); c2.aim = Vector2(-1.0, 0.0); c2.melee_pressed = (i == 10)
		var evs := mc_w.step_tick({1: c1, 2: c2})
		for ev in evs:
			if ev.extra_tag == &"wire_parry_snap":
				snapped = true
	if not snapped:
		return "Wire #1 was not parry-deflected as expected!"
	if mc_w.proj_sys.has_active_wire_for(1) != null or mc_w.player_actor.ammo != 4 or not mc_w.proj_sys.pickups.is_empty():
		return "Parry-deflected standard wire did not auto-reel cleanly back to hand! ammo=%d pickups=%d" % [mc_w.player_actor.ammo, mc_w.proj_sys.pickups.size()]
	return ""

func _test_s06() -> String:
	var cfg := BuildConfig.load_default()
	var b_size := ActorBuild.create_from_dict({BuildConfig.STAT_PROJ_SIZE: 4}, 10, cfg) # +60%

	# Grazing shot offset by y=0.455m: baseline actor(0.35)+proj(0.08)=0.43m -> MISS; +60% proj(0.128)->0.478m -> HIT!
	var mc0 := MatchController.new()
	mc0.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc0.start_match(&"straight", &"straight", 308, ActorBuild.create_empty(0), ActorBuild.create_empty(0))
	mc0.force_active_phase()
	runner._place_clear(mc0, Vector2(-3.0, 0.0), Vector2(1.0, 0.0), Vector2(2.0, 0.455), Vector2(-1.0, 0.0))
	for i in range(35):
		var c := CombatCommand.new(); c.aim = Vector2(1.0, 0.0); c.throw_pressed = (i == 0)
		mc0.step_tick({1: c, 2: CombatCommand.new()})
	if not mc0.ai_actor.is_alive():
		return "0-point grazing shot unexpectedly hit at y=0.455m!"

	var mc1 := MatchController.new()
	mc1.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc1.start_match(&"straight", &"straight", 309, b_size, ActorBuild.create_empty(0))
	mc1.force_active_phase()
	runner._place_clear(mc1, Vector2(-3.0, 0.0), Vector2(1.0, 0.0), Vector2(2.0, 0.455), Vector2(-1.0, 0.0))
	var saw_scale: float = 0.0
	for i in range(35):
		var c := CombatCommand.new(); c.aim = Vector2(1.0, 0.0); c.throw_pressed = (i == 0)
		mc1.step_tick({1: c, 2: CombatCommand.new()})
		if saw_scale <= 0.0 and not mc1.proj_sys.projectiles.is_empty():
			saw_scale = mc1.proj_sys.projectiles[0].radius_scale
		if not mc1.ai_actor.is_alive():
			break
	if mc1.ai_actor.is_alive():
		return "ProjSize +4 failed to hit at y=0.455m!"
	if absf(saw_scale - 1.60) > 0.05:
		return "Expected 1:1 visual radius_scale ~1.60, got %.2f" % saw_scale

	# Heavy Fuma +4 size must respect hard cap <= 0.28m, and Smoke +4 must widen smoke radius!
	var baked_h := b_size.bake_for_actor(load("res://data/combat/default_combat_tuning.tres"), load("res://data/weapons/heavy.tres"), cfg)
	if (baked_h["weapon"] as WeaponDefinition).projectile_radius > cfg.hard_max_proj_radius + 1e-5:
		return "Heavy radius exceeded hard cap 0.28m!"
	var baked_sm := b_size.bake_for_actor(load("res://data/combat/default_combat_tuning.tres"), load("res://data/weapons/smoke.tres"), cfg)
	if (baked_sm["weapon"] as WeaponDefinition).smoke_radius <= 2.5:
		return "ProjSize +4 did not enlarge Smoke Kunai mist radius!"
	return ""

func _test_s07() -> String:
	var cfg := BuildConfig.load_default()
	var b_parry := ActorBuild.create_from_dict({BuildConfig.STAT_PARRY_WINDOW: 5}, 10, cfg) # 18 + 10 = 28 ticks
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 310, b_parry, ActorBuild.create_empty(0))
	mc.force_active_phase()
	runner._place_clear(mc, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))

	# Check effective parry window: 18 + 10 = 28 ticks; inside Ink Mist (+12 -> 40) hard-capped to 36 ticks!
	if mc.player_actor.get_effective_parry_window_ticks() != 28:
		return "Parry +5 should yield 28 effective parry ticks! got=%d" % mc.player_actor.get_effective_parry_window_ticks()
	mc.player_actor.env_parry_bonus_ticks = 12
	if mc.player_actor.get_effective_parry_window_ticks() != 36:
		return "Parry +5 + Smoke should be hard-capped to 36 ticks! got=%d" % mc.player_actor.get_effective_parry_window_ticks()
	return ""

func _test_s08() -> String:
	var cfg := BuildConfig.load_default()
	var p_b := ActorBuild.create_from_dict({BuildConfig.STAT_MOVE_SPEED: 5, BuildConfig.STAT_PROJ_SPEED: 5}, 10, cfg)
	var a_b := ActorBuild.create_for_ai_weapon(&"heavy", 10, cfg)
	if a_b.get_total_spent() != 10:
		return "AI synergy build did not spend exact 10 budget: %d" % a_b.get_total_spent()

	var mc := MatchController.new()
	var base_t: CombatTuning = load("res://data/combat/default_combat_tuning.tres")
	mc.load_resources(base_t, load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"heavy", 311, p_b, a_b)
	mc.force_active_phase()

	if absf(mc.player_actor.tuning.move_speed - base_t.move_speed * 1.25) > 0.05:
		return "Player move speed not baked to %.2f! got %.2f" % [base_t.move_speed * 1.25, mc.player_actor.tuning.move_speed]
	if absf(mc.ai_actor.tuning.move_speed - base_t.move_speed) > 0.05:
		return "AI move speed polluted by player build! got %.2f" % mc.ai_actor.tuning.move_speed
	if absf(base_t.move_speed - 5.8) > 1e-5:
		return "Shared base CombatTuning was mutated!"
	if mc.ai_actor.ranged_weapon.projectile_radius <= 0.20:
		return "AI heavy synergy build did not enlarge heavy shuriken radius!"
	if mc.player_actor.ranged_weapon.projectile_radius > 0.09:
		return "Player straight shuriken radius polluted by AI build!"

	# Run 180 ticks of fair AI vs AI combat with asymmetric builds to verify zero crashes
	var ai1 := AIController.new(); ai1.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 811)
	var ai2 := AIController.new(); ai2.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 812)
	for _t in range(180):
		if mc.phase != CombatTypes.MatchPhase.ACTIVE:
			break
		var c1 := ai1.compute_command(mc.player_actor, mc.ai_actor, mc)
		var c2 := ai2.compute_command(mc.ai_actor, mc.player_actor, mc)
		mc.step_tick({1: c1, 2: c2})
	return ""

func _test_i01() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 401, null, null, false)
	mc.force_active_phase()
	runner._place_clear(mc, Vector2(0.0, 9.0), Vector2(0.0, -1.0), Vector2(0.0, -9.0), Vector2(0.0, 1.0))
	for _i in range(900):
		mc.step_tick(runner._idle_cmds(mc))
		if not mc.item_sys.items.is_empty():
			return "Disabled arena_items_enabled spawned an item at tick %d!" % mc.active_tick
	return ""

func _test_i02() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 402, null, null, true)
	mc.force_active_phase()
	# Place Player near West (-9, 0) and AI near South (0, 9) so West anchor should be avoided when fairer anchors exist
	runner._place_clear(mc, Vector2(-9.0, 0.5), Vector2(1.0, 0.0), Vector2(0.0, -9.0), Vector2(0.0, 1.0))
	for _i in range(599):
		mc.step_tick(runner._idle_cmds(mc))
	if not mc.item_sys.items.is_empty():
		return "Item telegraphed before 10.0s (600 ticks)!"
	mc.step_tick(runner._idle_cmds(mc)) # active_tick == 600
	if mc.item_sys.items.size() != 1:
		return "Expected exactly 1 item telegraph at 10.0s, got %d" % mc.item_sys.items.size()
	var it: ArenaItemSystem.ArenaItemData = mc.item_sys.items[0]
	if it.state != ArenaItemSystem.ItemState.TELEGRAPH:
		return "Item did not start in TELEGRAPH state!"
	if it.pos.distance_to(mc.player_actor.pos) < 2.5:
		return "Fair anchor check failed: item spawned right next to player at %s" % str(it.pos)

	# Step 180 ticks (3.0s) -> must become ACTIVE
	for _j in range(180):
		mc.step_tick(runner._idle_cmds(mc))
	if it.state != ArenaItemSystem.ItemState.ACTIVE:
		return "Item did not materialize to ACTIVE after 3.0s telegraph!"

	# Advance to 45s altar start -> unpicked items must clear cleanly
	mc.active_tick = mc.tuning.get_altar_start_ticks() - 1
	mc.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_GALE, Vector2(5.0, 0.0), mc.sim_tick, true, "东侧通道")
	mc.step_tick(runner._idle_cmds(mc))
	if not mc.item_sys.items.is_empty():
		return "Altar contest start (45s) did not clear unpicked arena items!"
	return ""

func _test_i03() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 403, null, null, true)
	mc.force_active_phase()
	runner._place_clear(mc, Vector2(-3.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	mc.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_GALE, Vector2(-3.0, 0.0), mc.sim_tick, true)
	mc.step_tick(runner._idle_cmds(mc))
	if mc.player_actor.active_buff_id != ArenaItemConfig.ITEM_GALE:
		return "Player did not pick up Gale relic!"

	# Walk 30 ticks right: 5.0 * 1.30 = 6.5 m/s -> ~3.1m (vs baseline ~2.4m)
	var sx: float = mc.player_actor.pos.x
	for _i in range(30):
		var c := CombatCommand.new(); c.move = Vector2(1.0, 0.0); c.aim = Vector2(1.0, 0.0)
		mc.step_tick({1: c, 2: CombatCommand.new()})
	if mc.player_actor.pos.x - sx < 2.95:
		return "Gale +30%% speed did not apply! dx=%.3f" % (mc.player_actor.pos.x - sx)

	# Dodge stamina cost halved: 35 -> 17.5
	mc.player_actor.stamina = 20.0
	var dcmd := CombatCommand.new(); dcmd.move = Vector2(1.0, 0.0); dcmd.aim = Vector2(1.0, 0.0); dcmd.dodge_pressed = true
	mc.step_tick({1: dcmd, 2: CombatCommand.new()})
	if mc.player_actor.state != CombatTypes.ActionState.DODGE or absf(mc.player_actor.stamina - 2.5) > 0.2:
		return "Gale half dodge stamina cost failed! state=%s stam=%.1f" % [CombatTypes.state_name(mc.player_actor.state), mc.player_actor.stamina]

	# Expire after 6.0s (360 ticks) -> buff clears cleanly
	for _k in range(340):
		mc.step_tick(runner._idle_cmds(mc))
	if mc.player_actor.active_buff_id != &"":
		return "Gale buff failed to expire after 6.0s!"
	return ""

func _test_i04() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 404, null, null, true)
	mc.force_active_phase()
	runner._place_clear(mc, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))
	mc.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_MIRROR, Vector2(0.0, 0.0), mc.sim_tick, true)
	mc.step_tick(runner._idle_cmds(mc))
	if mc.player_actor.active_buff_id != ArenaItemConfig.ITEM_MIRROR:
		return "Player did not pick up Mirror relic!"

	# LMB melee slash facing (1, 0) with 0 stamina! Incoming projectile from 58° angle (inside 130° Mirror arc!)
	mc.player_actor.stamina = 0.0
	var m := CombatCommand.new(); m.aim = Vector2(1.0, 0.0); m.melee_pressed = true
	mc.step_tick({1: m, 2: CombatCommand.new()})
	var inc_from: Vector2 = Vector2(1.0, 0.0).rotated(deg_to_rad(58.0)).normalized()
	var p := mc.proj_sys.spawn_projectile_direct(
		9401, 2, mc.get_weapon(&"straight"),
		inc_from * 0.55, -inc_from, CombatTypes.CurveDirection.RIGHT, mc.sim_tick
	)
	mc.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
	if not mc.player_actor.is_alive():
		return "Mirror relic failed to parry 58° shot at 0 stamina!"
	if p.current_owner_id != 1 or p.speed < 24.5:
		return "Mirror empowered parry did not reflect with +25%% speed! owner=%d spd=%.1f" % [p.current_owner_id, p.speed]
	if mc.player_actor.active_buff_charges != 0:
		return "Mirror empowered parry charge was not consumed!"
	return ""

func _test_i05() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"split", &"straight", 405, null, null, true)
	mc.force_active_phase()
	runner._place_clear(mc, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	mc.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_OVERCHARGE, Vector2(-4.0, 0.0), mc.sim_tick, true)
	mc.step_tick(runner._idle_cmds(mc))
	var start_ammo: int = mc.player_actor.ammo # 3

	# Single-tick tap Q -> must fire instant charged 6-ray Starburst Split costing only 1 ammo (not 2)!
	for i in range(10):
		var c := CombatCommand.new(); c.aim = Vector2(1.0, 0.0); c.charge_pressed = (i == 0)
		mc.step_tick({1: c, 2: CombatCommand.new()})
		if not mc.proj_sys.projectiles.is_empty():
			break
	if mc.proj_sys.projectiles.is_empty():
		return "Overcharge tap did not fire projectile!"
	var p := mc.proj_sys.projectiles[0]
	if not p.is_charged or p.split_star_rays != 6:
		return "Overcharge tap did not upgrade Split to 6-ray charged starburst! charged=%s rays=%d" % [str(p.is_charged), p.split_star_rays]
	if mc.player_actor.ammo != start_ammo - 1:
		return "Overcharge charged split should cost only 1 ammo, spent %d" % (start_ammo - mc.player_actor.ammo)
	if mc.player_actor.active_buff_charges != 1:
		return "Expected 1 overcharge charge left, got %d" % mc.player_actor.active_buff_charges
	return ""

func _test_i06() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 406, null, null, true)
	mc.force_active_phase()
	runner._place_clear(mc, Vector2(-2.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	mc.player_actor.apply_arena_buff(ArenaItemConfig.ITEM_GALE, 300, 0, mc.item_config)
	mc.player_actor.stamina = 12.0
	mc.player_actor.ammo = 2
	mc.proj_sys.spawn_pickup(&"straight", Vector2(2.0, 2.0), mc.sim_tick)
	mc.proj_sys.spawn_pickup(&"straight", Vector2(3.0, 2.0), mc.sim_tick)

	mc.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_SPRING, Vector2(-2.0, 0.0), mc.sim_tick, true)
	mc.step_tick(runner._idle_cmds(mc))
	if absf(mc.player_actor.stamina - mc.player_actor.tuning.max_stamina) > 0.1 or mc.player_actor.ammo != 6:
		return "Spring did not refill stamina & ammo! stam=%.1f ammo=%d" % [mc.player_actor.stamina, mc.player_actor.ammo]
	if not mc.proj_sys.pickups.is_empty():
		return "Spring did not recall matching floor pickups!"
	if mc.player_actor.active_buff_id != ArenaItemConfig.ITEM_GALE:
		return "Instant Spring relic overwrote existing Gale duration buff!"
	return ""

func _test_i07() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 407, null, null, true)
	mc.force_active_phase()
	runner._place_clear(mc, Vector2(-3.0, 0.0), Vector2(1.0, 0.0), Vector2(3.0, 0.0), Vector2(-1.0, 0.0))

	# 1. Ink Jar spawns wide 3.4m smoke cloud + shadow slide
	mc.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_INK_JAR, Vector2(-3.0, 0.0), mc.sim_tick, true)
	mc.step_tick(runner._idle_cmds(mc))
	if mc.proj_sys.smoke_clouds.is_empty() or mc.proj_sys.smoke_clouds[0].max_radius < 3.3:
		return "Ink Jar did not spawn 3.4m Ink Domain!"

	# 2. Breaker relic: normal block with 40 stamina fails (needs 50!), but perfect parry reflects!
	mc.proj_sys.smoke_clouds.clear()
	runner._place_clear(mc, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.0), Vector2(-1.0, 0.0))
	mc.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_BREAKER, Vector2(-4.0, 0.0), mc.sim_tick, true)
	mc.step_tick(runner._idle_cmds(mc))
	mc.ai_actor.stamina = 40.0
	# Put AI in normal guard (past perfect parry window)
	var g2 := CombatCommand.new(); g2.aim = Vector2(-1.0, 0.0); g2.guard_held = true
	for _w in range(22):
		mc.step_tick({1: CombatCommand.new(), 2: g2})
	mc.ai_actor.stamina = 40.0
	var saw_breaker_rad: float = 0.0
	for i in range(30):
		var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0); c1.throw_pressed = (i == 0)
		mc.step_tick({1: c1, 2: g2})
		if saw_breaker_rad <= 0.0 and not mc.proj_sys.projectiles.is_empty():
			saw_breaker_rad = mc.proj_sys.projectiles[0].radius
		if not mc.ai_actor.is_alive():
			break
	if saw_breaker_rad < 0.11:
		return "Breaker did not enlarge projectile radius! got %.3f" % saw_breaker_rad
	if mc.ai_actor.is_alive():
		return "Breaker 50-stamina guard break failed against 40-stamina normal guard!"
	return ""

func _test_i08() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 408, null, null, true)
	mc.force_active_phase()
	# AI is closer (0.25m) than Player (0.70m) -> AI must win same-tick pickup!
	runner._place_clear(mc, Vector2(-0.70, 0.0), Vector2(1.0, 0.0), Vector2(0.25, 0.0), Vector2(-1.0, 0.0))
	mc.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_GALE, Vector2(0.0, 0.0), mc.sim_tick, true)
	mc.step_tick(runner._idle_cmds(mc))
	if mc.ai_actor.active_buff_id != ArenaItemConfig.ITEM_GALE or mc.player_actor.active_buff_id != &"":
		return "Closer actor (AI) did not win same-tick relic pickup!"

	# Duration buff overwrite: AI picks Mirror -> cleanly replaces Gale
	mc.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_MIRROR, Vector2(0.25, 0.0), mc.sim_tick, true)
	mc.step_tick(runner._idle_cmds(mc))
	if mc.ai_actor.active_buff_id != ArenaItemConfig.ITEM_MIRROR:
		return "New duration relic did not replace previous duration relic!"

	# AI actively navigates to contest a telegraphed relic
	runner._place_clear(mc, Vector2(0.0, 9.0), Vector2(0.0, -1.0), Vector2(0.0, -8.0), Vector2(0.0, 1.0))
	mc.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_OVERCHARGE, Vector2(0.0, 0.0), mc.sim_tick, false)
	var ai := AIController.new(); ai.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 908)
	var saw_contest := false
	for _t in range(25):
		var ac := ai.compute_command(mc.ai_actor, mc.player_actor, mc)
		mc.step_tick({1: CombatCommand.new(), 2: ac})
		if ai.current_behavior == &"contest_item":
			saw_contest = true
			break
	if not saw_contest:
		return "AI did not adopt contest_item behavior for public relic telegraph!"
	return ""

func _test_m01() -> String:
	for mid: StringName in MapDefinition.ALL_MAP_IDS:
		var md := MapDefinition.load_map(mid)
		if md == null or md.map_id != mid:
			return "Failed to load MapDefinition for %s" % String(mid)
		if (md.spawn_a + md.spawn_b).length() > 0.01:
			return "Map %s spawns are not 180-deg symmetric!" % String(mid)
		var arena := ArenaGeometry.new()
		arena.load_from_map(md)
		if arena.is_point_inside_solid(md.spawn_a, 0.42, true) or arena.is_point_inside_solid(md.spawn_b, 0.42, true):
			return "Map %s spawn point is inside solid or water!" % String(mid)
		if not arena.is_segment_blocked(md.spawn_a, md.spawn_b, 0.08):
			return "Map %s has unobstructed direct LOS between spawn_a and spawn_b!" % String(mid)
		if md.item_spawn_points.size() < 5:
			return "Map %s has fewer than 5 item spawn anchors!" % String(mid)
		for anc: Dictionary in md.item_spawn_points:
			var ap: Vector2 = anc["pos"]
			if arena.is_point_inside_solid(ap, 0.45, true):
				return "Map %s item anchor %s is blocked or in water!" % [String(mid), str(ap)]
		for obs: Dictionary in md.obstacles:
			var oc: Vector2 = obs["center"]
			var osz: Vector2 = obs["size"]
			var found_mirror := false
			for obs2: Dictionary in md.obstacles:
				if (obs2["center"] as Vector2).distance_to(-oc) < 0.01 and (obs2["size"] as Vector2).distance_to(osz) < 0.01 and bool(obs2["reflective"]) == bool(obs["reflective"]):
					found_mirror = true
					break
			if not found_mirror:
				return "Map %s obstacle %s lacks 180-deg symmetric counterpart!" % [String(mid), String(obs["id"])]
		for bw: Dictionary in md.breakable_walls:
			var bc: Vector2 = bw["center"]
			var bsz: Vector2 = bw["size"]
			var found_bm := false
			for bw2: Dictionary in md.breakable_walls:
				if (bw2["center"] as Vector2).distance_to(-bc) < 0.01 and (bw2["size"] as Vector2).distance_to(bsz) < 0.01:
					found_bm = true
					break
			if not found_bm:
				return "Map %s breakable_wall %s lacks 180-deg symmetric counterpart!" % [String(mid), String(bw["id"])]
		for wz: Dictionary in md.water_zones:
			var wc: Vector2 = wz["center"]
			var wsz: Vector2 = wz["size"]
			var found_wm := false
			for wz2: Dictionary in md.water_zones:
				if (wz2["center"] as Vector2).distance_to(-wc) < 0.01 and (wz2["size"] as Vector2).distance_to(wsz) < 0.01:
					found_wm = true
					break
			if not found_wm:
				return "Map %s water_zone %s lacks 180-deg symmetric counterpart!" % [String(mid), String(wz["id"])]
	return ""

func _test_m02() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(MapDefinition.MAP_SHOJI_MANOR))
	mc.start_match(&"straight", &"straight", 502)
	mc.force_active_phase()
	if mc.arena.get_intact_breakable_count() != 8:
		return "Expected 8 intact Shoji doors at start, got %d" % mc.arena.get_intact_breakable_count()

	# 1. Intact shoji_nw_e at (-4.4, -6.6) blocks LOS between (-6.2, -6.6) and (-2.4, -6.6)
	var left_p := Vector2(-6.2, -6.6)
	var right_p := Vector2(-2.4, -6.6)
	if not mc.arena.is_segment_blocked(left_p, right_p, 0.08):
		return "Intact Shoji door did not block LOS!"

	# 2. Normal light shuriken breaks door & drops pickup beside it (without piercing)
	runner._place_clear(mc, left_p, Vector2(1.0, 0.0), Vector2(8.0, 8.0), Vector2(-1.0, 0.0))
	var rev_before: int = mc.arena.nav_revision
	mc.proj_sys.spawn_projectile_direct(910, 1, mc.get_weapon(&"straight"), Vector2(-5.4, -6.6), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	for _t in range(15):
		mc.step_tick(runner._idle_cmds(mc))
	if not mc.arena.is_wall_broken(&"shoji_nw_e"):
		return "Normal shuriken failed to break shoji_nw_e!"
	if mc.arena.nav_revision <= rev_before:
		return "Breaking Shoji door did not increment nav_revision!"
	if mc.arena.is_segment_blocked(left_p, right_p, 0.08):
		return "Broken Shoji door still blocked LOS!"
	if not mc.proj_sys.pickups.is_empty():
		return "Plan C should keep floor clean after breaking Shoji door!"

	# 3. Heavy Fuma / Charged projectile pierces straight through intact shoji_ne_w at (4.4, -6.6) and kills enemy behind it!
	mc.proj_sys.clear_all()
	runner._place_clear(mc, Vector2(2.0, -6.6), Vector2(1.0, 0.0), Vector2(6.5, -6.6), Vector2(-1.0, 0.0))
	var p_pierce := mc.proj_sys.spawn_projectile_direct(911, 1, mc.get_weapon(&"heavy"), Vector2(2.6, -6.6), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	p_pierce.is_charged = true
	for _t in range(25):
		mc.step_tick(runner._idle_cmds(mc))
		if not mc.ai_actor.is_alive():
			break
	if not mc.arena.is_wall_broken(&"shoji_ne_w"):
		return "Heavy/charged projectile did not break shoji_ne_w!"
	if mc.ai_actor.is_alive():
		return "Heavy/charged projectile failed to pierce Shoji paper door and kill enemy behind it!"

	# 4. Round reset restores all 8 Shoji doors!
	mc.start_round(2)
	if mc.arena.get_intact_breakable_count() != 8:
		return "Round reset did not restore all 8 Shoji doors!"
	return ""

func _test_m03() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(MapDefinition.MAP_ABYSS_BRIDGES))
	mc.start_match(&"straight", &"straight", 503)
	mc.force_active_phase()

	# River bay NW is center (-6.6, -3.7), size (6.4, 4.0) -> x in [-9.8, -3.4], z in [-5.7, -1.7]
	# Player on Main Bridge (-6.6, 0.0), AI on North Bridge (-6.6, -7.1) -> across river bay!
	var p_pos := Vector2(-6.6, 0.0)
	var a_pos := Vector2(-6.6, -7.1)
	runner._place_clear(mc, p_pos, Vector2(0.0, -1.0), a_pos, Vector2(0.0, 1.0))

	if mc.arena.is_segment_blocked(p_pos, a_pos, 0.08):
		return "Abyss river bay erroneously blocked projectile/LOS!"
	if not mc.arena.is_segment_walk_blocked(p_pos, a_pos, 0.38):
		return "Abyss river bay did not block walk-path!"

	# 1. Normal dodge North into river stops cleanly at bridge edge
	for i in range(18):
		var c1 := CombatCommand.new(); c1.move = Vector2(0.0, -1.0); c1.aim = Vector2(0.0, -1.0); c1.dodge_pressed = (i == 0)
		mc.step_tick({1: c1, 2: CombatCommand.new()})
		if mc.arena.is_point_in_water(mc.player_actor.pos, mc.player_actor.tuning.actor_radius - 0.02):
			return "Actor fell into river during dodge! pos=%s" % str(mc.player_actor.pos)

	# 2. Shuriken fired North off outer bridge edge (no outer walls!) does NOT bounce and returns pickup to dry North bridge!
	mc.proj_sys.clear_all()
	runner._place_clear(mc, Vector2(-6.6, -7.1), Vector2(0.0, -1.0), Vector2(11.8, 0.0), Vector2(-1.0, 0.0))
	var p_edge := mc.proj_sys.spawn_projectile_direct(920, 1, mc.get_weapon(&"ricochet"), Vector2(-6.6, -7.8), Vector2(0.0, -1.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	for _t in range(20):
		mc.step_tick(runner._idle_cmds(mc))
		if not p_edge.alive:
			break
	if p_edge.alive or p_edge.bounce_count > 0:
		return "Wall-less river bridge bounced an outer-edge ricochet! alive=%s bounces=%d" % [str(p_edge.alive), p_edge.bounce_count]
	if not mc.proj_sys.pickups.is_empty():
		return "Plan C should not clutter bridge with ground pickups!"

	# 3. Wire grapple crosses river bay from Main Bridge (-6.6, -0.5) to North Bridge (-6.6, -6.8) cleanly!
	mc.proj_sys.clear_all()
	runner._place_clear(mc, Vector2(-6.6, -0.5), Vector2(0.0, -1.0), Vector2(11.8, 0.0), Vector2(-1.0, 0.0))
	mc.player_actor.start_wire_grapple(Vector2(-6.6, -6.8), mc.sim_tick)
	for _t in range(30):
		mc.step_tick(runner._idle_cmds(mc))
		if not mc.player_actor.is_grappling:
			break
	if mc.player_actor.pos.y > -5.5 or mc.arena.is_point_in_water(mc.player_actor.pos, 0.30):
		return "Wire grapple failed to cross river bay onto North Bridge! end_pos=%s" % str(mc.player_actor.pos)
	return ""

func _test_m04() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(MapDefinition.MAP_FROZEN_LAKE))
	mc.start_match(&"straight", &"straight", 504)
	mc.force_active_phase()

	# 1. Circular boundary containment: trying to walk to corner (11.5, 11.5) clamps cleanly to r <= 12.0 - actor_radius!
	var pushed: Vector2 = mc.arena.resolve_circle_position(Vector2(11.5, 11.5), 0.38)
	if pushed.length() > 12.0 - 0.37:
		return "Circular Frozen Lake boundary failed to clamp diagonal corner! r=%.3f" % pushed.length()

	# 2. Ice vs Grip Island surface detection & low-friction glide inertia
	if not mc.arena.is_point_on_ice(Vector2(0.0, 0.0)):
		return "Lake center (0,0) should be ice surface!"
	if mc.arena.is_point_on_ice(Vector2(0.0, -9.0)):
		return "Spawn snow-rock grip island (0,-9) should NOT be slippery ice!"

	# Accelerate East on open ice, then release keys -> must keep sliding smoothly on ice!
	runner._place_clear(mc, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 9.0), Vector2(0.0, -1.0))
	for _t in range(18):
		var c1 := CombatCommand.new(); c1.move = Vector2(1.0, 0.0); c1.aim = Vector2(1.0, 0.0)
		mc.step_tick({1: c1, 2: CombatCommand.new()})
	var x_release: float = mc.player_actor.pos.x
	for _t in range(10):
		mc.step_tick(runner._idle_cmds(mc))
	var slide_dist: float = mc.player_actor.pos.x - x_release
	if slide_dist < 0.28:
		return "Ice surface did not exhibit low-friction coasting glide! slide=%.3f" % slide_dist

	# 3. Dodge distance on ice (+20% longer than standard 2.5m -> ~3.0m!)
	runner._place_clear(mc, Vector2(-1.5, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 9.0), Vector2(0.0, -1.0))
	mc.player_actor.on_ice_surface = true
	var d_start: float = mc.player_actor.pos.x
	for i in range(18):
		var c1 := CombatCommand.new(); c1.move = Vector2(1.0, 0.0); c1.aim = Vector2(1.0, 0.0); c1.dodge_pressed = (i == 0)
		mc.step_tick({1: c1, 2: CombatCommand.new()})
	var ice_dodge_dist: float = mc.player_actor.pos.x - d_start
	if ice_dodge_dist < 2.80:
		return "Ice dodge did not gain +20%% glide distance! dist=%.3f" % ice_dodge_dist
	return ""

func _test_m05() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(MapDefinition.MAP_GALE_CANYON))
	mc.start_match(&"straight", &"straight", 505)
	mc.force_active_phase()

	# 1. Verify deterministic calm -> telegraph -> active schedule
	var w_calm: Dictionary = mc.arena.get_wind_state(100)
	var w_tele: Dictionary = mc.arena.get_wind_state(520)
	var w_act: Dictionary = mc.arena.get_wind_state(650)
	var w_act2: Dictionary = mc.arena.get_wind_state(650 + 900)
	if w_calm["phase"] != &"calm" or w_tele["phase"] != &"telegraph" or w_act["phase"] != &"active":
		return "Gale Canyon wind schedule phases invalid!"
	if (w_act["dir"] as Vector2).dot(w_act2["dir"] as Vector2) > -0.9:
		return "Gale Canyon wind direction did not alternate South/North across cycles!"

	# 2. During Active South Wind (+Z), straight shuriken fired pure East (1, 0) bends visibly South (+Z)!
	mc.active_tick = 640
	runner._place_clear(mc, Vector2(-5.0, 0.0), Vector2(1.0, 0.0), Vector2(11.0, 5.0), Vector2(-1.0, 0.0))
	var p := mc.proj_sys.spawn_projectile_direct(930, 1, mc.get_weapon(&"straight"), Vector2(-4.4, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	for _t in range(25):
		mc.step_tick(runner._idle_cmds(mc))
	if p.pos.y < 0.70 or p.dir.y < 0.15:
		return "Gale Canyon active South wind failed to deflect Eastbound straight shuriken! pos=%s dir=%s" % [str(p.pos), str(p.dir)]

	# 3. Downwind actor movement gains +15% speed boost!
	mc.active_tick = 640
	runner._place_clear(mc, Vector2(0.0, -3.0), Vector2(0.0, 1.0), Vector2(11.0, 5.0), Vector2(-1.0, 0.0))
	for _t in range(15):
		var c1 := CombatCommand.new(); c1.move = Vector2(0.0, 1.0); c1.aim = Vector2(0.0, 1.0)
		mc.step_tick({1: c1, 2: CombatCommand.new()})
	if mc.player_actor.velocity.y < mc.player_actor.tuning.move_speed * 1.10:
		return "Gale Canyon downwind speed boost (+15%%) did not apply! vel_y=%.2f base=%.2f" % [mc.player_actor.velocity.y, mc.player_actor.tuning.move_speed]
	return ""

func _test_m06() -> String:
	for mid: StringName in MapDefinition.ALL_MAP_IDS:
		var md := MapDefinition.load_map(mid)
		var arena := ArenaGeometry.new()
		arena.load_from_map(md)
		var nav := ArenaNavGraph.new()
		nav.build_from_arena(arena, 0.45)

		var targets: Array[Vector2] = [md.altar_center, md.spawn_b]
		for anc: Dictionary in md.item_spawn_points:
			targets.append(anc["pos"])
		for tg: Vector2 in targets:
			var path := nav.find_path(md.spawn_a, tg, arena)
			if path.is_empty():
				return "NavGraph failed to find path on %s to %s" % [String(mid), str(tg)]
			for wp: Vector2 in path:
				if arena.is_point_in_water(wp, 0.20):
					return "NavGraph waypoint entered river on %s: %s" % [String(mid), str(wp)]
		if mid == MapDefinition.MAP_ABYSS_BRIDGES:
			var wp_bridge := nav.find_path(Vector2(-6.6, 0.0), Vector2(-6.6, -7.1), arena)
			if wp_bridge.size() < 2:
				return "Abyss Bridges NavGraph attempted straight shortcut across river bay!"
	return ""

func _test_m07() -> String:
	var arena_scn: PackedScene = load("res://scenes/arena/Arena.tscn")
	if arena_scn == null:
		return "Failed to load Arena.tscn!"
	var ab: ArenaBuilder = arena_scn.instantiate() as ArenaBuilder
	runner.root.add_child(ab)
	for mid: StringName in MapDefinition.ALL_MAP_IDS:
		var md := MapDefinition.load_map(mid)
		ab.set_map_definition(md)
		if ab.map_def.map_id != mid:
			ab.get_parent().remove_child(ab); ab.free()
			return "ArenaBuilder failed to switch map_def to %s" % String(mid)
		if ab.altar_ring_mesh == null or ab.get_node_or_null("SolidWalls") == null:
			ab.get_parent().remove_child(ab); ab.free()
			return "ArenaBuilder missing essential nodes on %s" % String(mid)
	ab.get_parent().remove_child(ab)
	ab.free()
	return ""

func _test_m08() -> String:
	var test_configs: Array[Dictionary] = [
		{"map": MapDefinition.MAP_SHOJI_MANOR, "w1": &"heavy", "w2": &"straight"},
		{"map": MapDefinition.MAP_ABYSS_BRIDGES, "w1": &"curve", "w2": &"wire"},
		{"map": MapDefinition.MAP_FROZEN_LAKE, "w1": &"ricochet", "w2": &"boomerang"},
		{"map": MapDefinition.MAP_GALE_CANYON, "w1": &"straight", "w2": &"spread"},
	]
	var ai_prof: AIProfile = load("res://data/ai/chunin_akakiba.tres")
	var tuning: CombatTuning = load("res://data/combat/default_combat_tuning.tres")
	for idx in range(test_configs.size()):
		var cfg: Dictionary = test_configs[idx]
		var md := MapDefinition.load_map(cfg["map"])
		var mc := MatchController.new()
		mc.load_resources(tuning, md)
		mc.start_match(cfg["w1"], cfg["w2"], 8800 + idx * 17, null, null, true)
		var ai1 := AIController.new(); ai1.setup(ai_prof, mc.arena, 8900 + idx * 11)
		var ai2 := AIController.new(); ai2.setup(ai_prof, mc.arena, 8950 + idx * 13)
		var ticks: int = 0
		var last_r: int = 1
		while mc.phase != CombatTypes.MatchPhase.MATCH_RESULT and ticks < 26000:
			ticks += 1
			if mc.round_id != last_r:
				last_r = mc.round_id
				ai1.reset_for_round(mc.sim_tick, 8900 + last_r * 19)
				ai2.reset_for_round(mc.sim_tick, 8950 + last_r * 23)
			var cmds: Dictionary = {}
			if mc.phase == CombatTypes.MatchPhase.ACTIVE:
				cmds[1] = ai1.compute_command(mc.player_actor, mc.ai_actor, mc)
				cmds[2] = ai2.compute_command(mc.ai_actor, mc.player_actor, mc)
			mc.step_tick(cmds)
			for a: NinjaController in [mc.player_actor, mc.ai_actor]:
				if mc.arena.is_point_outside_bounds(a.pos, 0.05):
					return "Actor went out-of-bounds on %s! pos=%s" % [String(cfg["map"]), str(a.pos)]
				if not a.is_grappling and mc.arena.is_point_in_water(a.pos, a.tuning.actor_radius - 0.05):
					return "Non-grappling actor trapped in water on %s! pos=%s" % [String(cfg["map"]), str(a.pos)]
		if mc.phase != CombatTypes.MatchPhase.MATCH_RESULT:
			return "AI vs AI match did not finish within tick limit on %s!" % String(cfg["map"])
	return ""

func _test_k01() -> String:
	NinjaSkinDefinition.clear_cache()
	if NinjaSkinDefinition.ALL_SKIN_IDS.size() != 20:
		return "Expected 20 skins in ALL_SKIN_IDS, got %d" % NinjaSkinDefinition.ALL_SKIN_IDS.size()
	var seen_names: Dictionary = {}
	var seen_heads: Dictionary = {}
	var seen_quests: Dictionary = {}
	var faction_counts: Dictionary = {}
	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		var path := "res://data/skins/%s.tres" % String(sid)
		if not ResourceLoader.exists(path):
			return "Missing character resource file: %s" % path
		var def := NinjaSkinDefinition.load_skin(sid)
		if def == null or def.skin_id != sid:
			return "Failed loading skin %s" % String(sid)
		if def.display_name.is_empty() or def.title_tag.is_empty() or def.subtitle.is_empty():
			return "Empty metadata on skin %s" % String(sid)
		if seen_names.has(def.display_name):
			return "Duplicate display_name %s" % def.display_name
		seen_names[def.display_name] = true
		if seen_heads.has(def.headgear_style):
			return "Duplicate headgear_style %s on %s" % [String(def.headgear_style), String(sid)]
		seen_heads[def.headgear_style] = true
		if def.unlock_quest_id == &"" or seen_quests.has(def.unlock_quest_id):
			return "Invalid or duplicate unlock_quest_id on %s" % String(sid)
		seen_quests[def.unlock_quest_id] = true
		if not (def.signature_weapon_id in WeaponDefinition.ALL_RANGED_IDS):
			return "Invalid signature_weapon_id %s on %s" % [String(def.signature_weapon_id), String(sid)]
		faction_counts[def.faction_id] = int(faction_counts.get(def.faction_id, 0)) + 1
	for fid: StringName in [NinjaSkinDefinition.FACTION_SHADOW, NinjaSkinDefinition.FACTION_BUDO, NinjaSkinDefinition.FACTION_YOKAI, NinjaSkinDefinition.FACTION_MYSTIC]:
		if int(faction_counts.get(fid, 0)) != 5:
			return "Faction %s expected 5 characters, got %d" % [String(fid), int(faction_counts.get(fid, 0))]
	return ""

func _test_k02() -> String:
	var nin_scn: PackedScene = load("res://scenes/actors/Ninja.tscn")
	if nin_scn == null:
		return "Failed to load Ninja.tscn"
	var nv: NinjaVisual = nin_scn.instantiate() as NinjaVisual
	nv.configure_character(1, false, NinjaSkinDefinition.SKIN_SHADOW_MOON)
	runner.root.add_child(nv)
	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		nv.set_skin(sid)
		if nv.skin_def == null or nv.skin_def.skin_id != sid:
			nv.get_parent().remove_child(nv); nv.free()
			return "NinjaVisual failed applying skin %s" % String(sid)
		if nv.rig_root == null or nv.head == null or nv.torso == null or nv.pelvis == null:
			nv.get_parent().remove_child(nv); nv.free()
			return "Missing articulated rig nodes on skin %s" % String(sid)
		var found_fair_capsule: bool = false
		for c in nv.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is CapsuleShape3D:
				var cap := (c as CollisionShape3D).shape as CapsuleShape3D
				if absf(cap.radius - 0.35) < 0.001 and absf(cap.height - 1.7) < 0.01:
					found_fair_capsule = true
		if not found_fair_capsule:
			nv.get_parent().remove_child(nv); nv.free()
			return "Collision capsule altered on skin %s!" % String(sid)
	nv.get_parent().remove_child(nv)
	nv.free()
	return ""

func _test_k03() -> String:
	NinjaMeshKit.clear_cache()
	var meshes: Array[ArrayMesh] = [
		NinjaMeshKit.create_sculpted_head(),
		NinjaMeshKit.create_sculpted_torso(&"slender"),
		NinjaMeshKit.create_sculpted_torso(&"heavy"),
		NinjaMeshKit.create_sculpted_tabi_boot(),
		NinjaMeshKit.create_sculpted_obi_knot(),
		NinjaMeshKit.create_curved_scabbard(),
		NinjaMeshKit.create_kimono_collar(),
		NinjaMeshKit.create_straw_mino_cloak(),
		NinjaMeshKit.create_wide_hakama_leg(),
		NinjaMeshKit.create_kusazuri_tasset(),
		NinjaMeshKit.create_komuso_tengai(),
		NinjaMeshKit.create_samurai_kabuto(),
		NinjaMeshKit.create_stag_antler(1.0),
		NinjaMeshKit.create_tate_eboshi(),
		NinjaMeshKit.create_hannya_mask(),
		NinjaMeshKit.create_crow_beak_mask(),
		NinjaMeshKit.create_wolf_hood(),
		NinjaMeshKit.create_wine_gourd(),
		NinjaMeshKit.create_oil_parasol_canopy(),
		NinjaMeshKit.create_tengu_wing(1.0),
		NinjaMeshKit.create_war_banner_cloth(),
		NinjaMeshKit.create_paper_lantern(),
	]
	for i in range(meshes.size()):
		if meshes[i] == null or meshes[i].get_surface_count() == 0:
			return "Sculpted mesh #%d is empty!" % i
	return ""

func _test_k04() -> String:
	var cur: StringName = NinjaSkinDefinition.ALL_SKIN_IDS[0]
	for _i in range(20):
		cur = NinjaSkinDefinition.get_next_skin_id(cur)
	if cur != NinjaSkinDefinition.ALL_SKIN_IDS[0]:
		return "get_next_skin_id did not cycle back after 20 steps!"
	if NinjaSkinDefinition.get_prev_skin_id(cur) != NinjaSkinDefinition.ALL_SKIN_IDS[19]:
		return "get_prev_skin_id wrap-around failed!"
	var ui := GameUI.new()
	runner.root.add_child(ui)
	ui.show_weapon_select(false)
	ui.open_prep_drawer(&"player_skin", false)
	if not ui._drawer_p_skin.visible:
		ui.get_parent().remove_child(ui); ui.free()
		return "Player character gallery drawer failed to open!"
	var p_card_sm: Dictionary = ui._p_skin_cards.get(NinjaSkinDefinition.SKIN_SHADOW_MOON, {})
	var p_port_sm: UISumieWidgets.CharacterPortraitIcon = p_card_sm.get("portrait", null)
	if p_port_sm == null or p_port_sm.is_locked:
		ui.get_parent().remove_child(ui); ui.free()
		return "Starter shadow_moon card should show unlocked CharacterPortraitIcon!"
	var p_card_yk: Dictionary = ui._p_skin_cards.get(NinjaSkinDefinition.SKIN_YAKSHA_IRON, {})
	var p_port_yk: UISumieWidgets.CharacterPortraitIcon = p_card_yk.get("portrait", null)
	if p_port_yk == null:
		ui.get_parent().remove_child(ui); ui.free()
		return "Character gallery card missing CharacterPortraitIcon!"
	ui.open_prep_drawer(&"ai_skin", false)
	if not ui._drawer_a_skin.visible:
		ui.get_parent().remove_child(ui); ui.free()
		return "AI character gallery drawer failed to open!"
	ui.get_parent().remove_child(ui)
	ui.free()
	return ""

func _test_k05() -> String:
	var pbr_sets: Array[String] = [
		"cloth_linen", "silk_brocade", "lacquer_armor", "bamboo_weave",
		"hair_strands", "fur_feather", "bandage_wrap", "iron_worn", "gold_emboss",
	]
	for pname: String in pbr_sets:
		for suf: String in ["_albedo.png", "_normal.png"]:
			var p := "res://assets/textures/char/%s%s" % [pname, suf]
			if not ResourceLoader.exists(p):
				return "Missing character PBR texture: %s" % p
			if load(p) == null:
				return "Failed to load character PBR texture: %s" % p
	for mask_name: String in ["mask_kitsune.png", "mask_hannya.png", "mask_tengu.png"]:
		var mp := "res://assets/textures/char/faces/%s" % mask_name
		if not ResourceLoader.exists(mp) or load(mp) == null:
			return "Missing or unreadable sculpted mask UV texture: %s" % mp
	for arch: StringName in [&"standard", &"slender", &"heavy", &"masked"]:
		var hm: ArrayMesh = NinjaMeshKit.create_sculpted_head(arch)
		if hm == null or hm.get_surface_count() == 0:
			return "Sculpted head archetype %s failed to build!" % String(arch)
	for bstyle: StringName in [&"swept", &"parted", &"hime", &"spiky"]:
		var bm: ArrayMesh = NinjaMeshKit.create_layered_bangs(bstyle)
		if bm == null or bm.get_surface_count() == 0:
			return "Layered bangs style %s failed to build!" % String(bstyle)
	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		var fp := "res://assets/textures/char/faces/%s_face.png" % String(sid)
		if not ResourceLoader.exists(fp) or load(fp) == null:
			return "Missing character face UV texture: %s" % fp
		var pt_ok: Texture2D = UISumieWidgets.CharacterPortraitIcon._load_portrait_tex(sid, false)
		var pt_lk: Texture2D = UISumieWidgets.CharacterPortraitIcon._load_portrait_tex(sid, true)
		if pt_ok == null:
			return "Missing unlocked portrait texture for %s!" % String(sid)
		if pt_lk == null:
			return "Missing locked shadow silhouette portrait texture for %s!" % String(sid)
	return ""

func _test_w09() -> String:
	var mc := runner._make_match(&"meteor", &"straight")
	# Place Player & AI on opposite sides of South stone screen_b (center=(0,5), size=(4,0.8))
	mc.player_actor.pos = Vector2(0.0, 8.0)
	mc.player_actor.prev_pos = mc.player_actor.pos
	mc.ai_actor.pos = Vector2(0.0, 2.0)
	mc.ai_actor.prev_pos = mc.ai_actor.pos
	if not mc.arena.is_segment_blocked(mc.player_actor.pos, mc.ai_actor.pos, 0.05):
		return "Test setup error: expected screen_b to block direct LOS between (0,8) and (0,2)!"

	var cmd_p := CombatCommand.new()
	cmd_p.aim = Vector2(0.0, -1.0)
	cmd_p.aim_distance = 6.0 # Lands at (0.0, 2.0) directly behind the stone screen!
	cmd_p.throw_pressed = true
	var saw_arc_y: bool = false
	var saw_impact_ev: bool = false
	for t in range(55):
		var evs: Array[CombatEvent] = mc.step_tick({1: cmd_p if t == 0 else CombatCommand.new(), 2: CombatCommand.new()})
		for pr in mc.proj_sys.projectiles:
			if pr.is_lob_aoe and pr.lob_current_y > 2.5:
				saw_arc_y = true
		for ev in evs:
			if ev.extra_tag == &"meteor_impact":
				saw_impact_ev = true
		if not mc.ai_actor.is_alive():
			break
	if not saw_arc_y:
		return "Meteor blade did not arc cleanly over cover (lob_current_y never exceeded 2.5m)!"
	if not saw_impact_ev:
		return "Meteor blade never emitted meteor_impact event on landing!"
	if mc.ai_actor.is_alive():
		return "Expected Meteor lob over stone screen to kill target at landing point (-3,0)!"
	if not mc.proj_sys.pickups.is_empty():
		return "Plan C should not litter ground with meteor pickup after impact!"
	return ""

func _test_c13() -> String:
	# 1. Test 13.5m charged range, 2.55m blast radius & 4 diagonal shrapnel blades
	var mc := runner._make_match(&"meteor", &"straight")
	mc.player_actor.pos = Vector2(-6.5, 6.0)
	mc.player_actor.prev_pos = mc.player_actor.pos
	# Target sits 2.35m from blast center (outside normal 1.95+0.35=2.30m, inside charged 2.55+0.35=2.90m!)
	mc.ai_actor.pos = Vector2(6.5, 6.0 + 2.35)
	mc.ai_actor.prev_pos = mc.ai_actor.pos
	var hold_c := CombatCommand.new()
	hold_c.aim = Vector2(1.0, 0.0)
	hold_c.aim_distance = 13.0
	hold_c.throw_pressed = true
	hold_c.throw_held = true
	for t in range(32):
		var c := CombatCommand.new()
		c.aim = Vector2(1.0, 0.0)
		c.aim_distance = 13.0
		if t == 0:
			c.charge_pressed = true
		mc.step_tick({1: c, 2: CombatCommand.new()})
	var shrapnel_seen: int = 0
	for _f in range(70):
		mc.step_tick(runner._idle_cmds(mc))
		var cur_sh: int = 0
		for pr in mc.proj_sys.projectiles:
			if pr.is_split_child and pr.weapon_id == &"meteor":
				cur_sh += 1
		shrapnel_seen = maxi(shrapnel_seen, cur_sh)
		if not mc.ai_actor.is_alive() and shrapnel_seen >= 4:
			break
	if mc.ai_actor.is_alive():
		return "Charged Meteor【陨星天坠】failed to kill enemy at 13.0m range / 2.35m offset from crater!"
	if shrapnel_seen < 4:
		return "Charged Meteor【陨星天坠】expected 4 diagonal shrapnel blades, saw %d!" % shrapnel_seen

	# 2. Test 60-stamina guard break (50 stamina survives normal 45-stam blast, dies to charged 60-stam blast!)
	var mc2 := runner._make_match(&"meteor", &"straight")
	mc2.player_actor.pos = Vector2(0.0, 5.0); mc2.player_actor.prev_pos = mc2.player_actor.pos
	mc2.ai_actor.pos = Vector2(0.0, 0.0); mc2.ai_actor.prev_pos = mc2.ai_actor.pos
	mc2.ai_actor.stamina = 50.0
	for t in range(32):
		var c2 := CombatCommand.new(); c2.aim = Vector2(0.0, -1.0); c2.aim_distance = 5.0
		if t == 0:
			c2.charge_pressed = true
		mc2.step_tick({1: c2, 2: CombatCommand.new()})
	for _f2 in range(45):
		var blk_ai := CombatCommand.new()
		for pr in mc2.proj_sys.projectiles:
			if pr.is_lob_aoe and (pr.lob_total_ticks - pr.lob_elapsed_ticks) <= 4:
				blk_ai.aim = Vector2(0.0, 1.0)
				blk_ai.throw_pressed = true
		mc2.step_tick({1: CombatCommand.new(), 2: blk_ai})
		if not mc2.ai_actor.is_alive():
			break
	if mc2.ai_actor.is_alive():
		return "Charged Meteor (60 stam guard break) should have killed 50-stamina normal-guarding target!"

	# 3. Test Shoji Manor breakable paper door shatter & charged penetration
	var mc3 := MatchController.new()
	mc3.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(MapDefinition.MAP_SHOJI_MANOR))
	mc3.start_match(&"meteor", &"straight", 1313)
	mc3.force_active_phase()
	var door_box: ArenaGeometry.BoxObstacle = null
	for b in mc3.arena.boxes:
		if b.breakable:
			door_box = b
			break
	if door_box == null:
		return "Shoji Manor missing breakable paper door!"
	var n_axis := Vector2(1.0, 0.0) if door_box.half_size.x < door_box.half_size.y else Vector2(0.0, 1.0)
	var impact_side: Vector2 = door_box.center - n_axis * 0.9
	var behind_door: Vector2 = door_box.center + n_axis * 0.9
	mc3.player_actor.pos = mc3.arena.find_nearest_legal_point(impact_side - n_axis * 3.5, 0.36)
	mc3.player_actor.prev_pos = mc3.player_actor.pos
	mc3.ai_actor.pos = mc3.arena.find_nearest_legal_point(behind_door, 0.36)
	mc3.ai_actor.prev_pos = mc3.ai_actor.pos
	var to_imp: Vector2 = impact_side - mc3.player_actor.pos
	for t in range(32):
		var c3 := CombatCommand.new()
		c3.aim = to_imp.normalized()
		c3.aim_distance = to_imp.length()
		if t == 0:
			c3.charge_pressed = true
		mc3.step_tick({1: c3, 2: CombatCommand.new()})
	for _f3 in range(45):
		mc3.step_tick(runner._idle_cmds(mc3))
		if not mc3.ai_actor.is_alive():
			break
	if not door_box.broken or mc3.ai_actor.is_alive():
		return "Charged Meteor failed to shatter Shoji paper door & kill behind it! broken=%s alive=%s" % [str(door_box.broken), str(mc3.ai_actor.is_alive())]
	return ""

func _test_b01() -> String:
	# 1. Solid stone screen_b (center=(0,5), size=(4,0.8)) blocks shockwave even when target is within 1.95m radial distance!
	var mc := runner._make_match(&"meteor", &"straight")
	mc.player_actor.pos = Vector2(0.0, 8.8); mc.player_actor.prev_pos = mc.player_actor.pos
	mc.ai_actor.pos = Vector2(0.0, 4.0); mc.ai_actor.prev_pos = mc.ai_actor.pos
	# Land at (0, 6.0): dist to AI = 2.0m <= 1.95+0.35=2.30m, but solid stone screen_b sits strictly in between!
	var cmd_w := CombatCommand.new(); cmd_w.aim = Vector2(0.0, -1.0); cmd_w.aim_distance = 2.8; cmd_w.throw_pressed = true
	for t in range(45):
		mc.step_tick({1: cmd_w if t == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if not mc.ai_actor.is_alive():
		return "Meteor blast illegally killed target through solid stone screen!"

	# 2. Fair self-hit + simultaneous multi-kill atomic resolution (both shooter & enemy inside crater die same tick!)
	var mc2 := runner._make_match(&"meteor", &"straight")
	mc2.player_actor.pos = Vector2(0.0, 2.0); mc2.player_actor.prev_pos = mc2.player_actor.pos
	mc2.ai_actor.pos = Vector2(0.0, -0.5); mc2.ai_actor.prev_pos = mc2.ai_actor.pos
	var cmd_s := CombatCommand.new(); cmd_s.aim = Vector2(0.0, -1.0); cmd_s.aim_distance = 2.0; cmd_s.throw_pressed = true
	# Player steps forward into own crater (0, 0) while blade is airborne
	for t in range(40):
		var cp := CombatCommand.new()
		if t == 0:
			cp = cmd_s
		elif t >= 6 and mc2.player_actor.pos.y > 0.35:
			cp.move = Vector2(0.0, -1.0)
		mc2.step_tick({1: cp, 2: CombatCommand.new()})
		if not mc2.player_actor.is_alive() and not mc2.ai_actor.is_alive():
			break
	if mc2.player_actor.is_alive() or mc2.ai_actor.is_alive():
		return "Expected fair self-hit & simultaneous double KO inside crater! p1_alive=%s ai_alive=%s" % [str(mc2.player_actor.is_alive()), str(mc2.ai_actor.is_alive())]
	return ""

func _test_b02() -> String:
	# 1. Facing crater with 100 stamina and pressing E right as Meteor lands -> BLOCKED, loses 45 stamina, knocked back!
	var mc := runner._make_match(&"meteor", &"straight")
	mc.player_actor.pos = Vector2(0.0, 5.0); mc.player_actor.prev_pos = mc.player_actor.pos
	mc.ai_actor.pos = Vector2(0.0, 0.0); mc.ai_actor.prev_pos = mc.ai_actor.pos
	var start_y: float = mc.ai_actor.pos.y
	var fire := CombatCommand.new(); fire.aim = Vector2(0.0, -1.0); fire.aim_distance = 4.2; fire.throw_pressed = true
	var got_blocked: bool = false
	var triggered_block_t: bool = false
	for t in range(45):
		var c2 := CombatCommand.new()
		if not triggered_block_t:
			for pr in mc.proj_sys.projectiles:
				if pr.is_lob_aoe and (pr.lob_total_ticks - pr.lob_elapsed_ticks) <= 4:
					c2.aim = Vector2(0.0, 1.0)
					c2.throw_pressed = true
					triggered_block_t = true
		var evs := mc.step_tick({1: fire if t == 0 else CombatCommand.new(), 2: c2})
		for ev in evs:
			if ev.outcome == CombatTypes.HitOutcome.BLOCKED and ev.extra_tag == &"aoe_blocked":
				got_blocked = true
	if not got_blocked or not mc.ai_actor.is_alive():
		return "Expected E throw-block facing Meteor crater to survive with BLOCKED! got_blocked=%s alive=%s" % [str(got_blocked), str(mc.ai_actor.is_alive())]
	if mc.ai_actor.pos.y >= start_y - 0.35:
		return "Expected Meteor normal block to knock defender back ~0.50m! dy=%.2f" % (mc.ai_actor.pos.y - start_y)

	# 2. Facing AWAY from crater while throwing E -> guard_angle_bypass LETHAL!
	var mc2 := runner._make_match(&"meteor", &"straight")
	mc2.player_actor.pos = Vector2(0.0, 5.0); mc2.player_actor.prev_pos = mc2.player_actor.pos
	mc2.ai_actor.pos = Vector2(0.0, 0.0); mc2.ai_actor.prev_pos = mc2.ai_actor.pos
	var fire2 := CombatCommand.new(); fire2.aim = Vector2(0.0, -1.0); fire2.aim_distance = 4.2; fire2.throw_pressed = true
	var saw_bypass: bool = false
	var triggered_away_t: bool = false
	for t in range(45):
		var c2 := CombatCommand.new()
		if not triggered_away_t:
			for pr in mc2.proj_sys.projectiles:
				if pr.is_lob_aoe and (pr.lob_total_ticks - pr.lob_elapsed_ticks) <= 4:
					c2.aim = Vector2(0.0, -1.0)
					c2.throw_pressed = true
					triggered_away_t = true
		var evs2 := mc2.step_tick({1: fire2 if t == 0 else CombatCommand.new(), 2: c2})
		for ev in evs2:
			if ev.outcome == CombatTypes.HitOutcome.LETHAL and ev.extra_tag == &"guard_angle_bypass":
				saw_bypass = true
		if not mc2.ai_actor.is_alive():
			break
	if mc2.ai_actor.is_alive() or not saw_bypass:
		return "Expected throwing away from crater to die via guard_angle_bypass!"
	return ""

func _test_b03() -> String:
	var mc := runner._make_match(&"meteor", &"straight")
	mc.player_actor.pos = Vector2(0.0, 4.5); mc.player_actor.prev_pos = mc.player_actor.pos
	mc.ai_actor.pos = Vector2(0.0, 0.0); mc.ai_actor.prev_pos = mc.ai_actor.pos
	var fire := CombatCommand.new(); fire.aim = Vector2(0.0, -1.0); fire.aim_distance = 3.8; fire.throw_pressed = true
	var saw_parry_counter: bool = false
	var triggered_parry: bool = false
	for t in range(80):
		var c1 := fire if t == 0 else CombatCommand.new()
		var c2 := CombatCommand.new()
		if not triggered_parry:
			for pr in mc.proj_sys.projectiles:
				if pr.is_lob_aoe and (pr.lob_total_ticks - pr.lob_elapsed_ticks) <= 6:
					c2.aim = Vector2(0.0, 1.0)
					c2.melee_pressed = true
					triggered_parry = true
		var evs := mc.step_tick({1: c1, 2: c2})
		for ev in evs:
			if ev.outcome == CombatTypes.HitOutcome.PARRIED and ev.extra_tag == &"aoe_parry_counter":
				saw_parry_counter = true
		if not mc.player_actor.is_alive():
			break
	if not saw_parry_counter:
		return "Perfect parrying Meteor AOE did not emit aoe_parry_counter!"
	if not mc.ai_actor.is_alive():
		return "Defender who perfect-parried Meteor AOE should survive!"
	if mc.player_actor.is_alive():
		return "22m/s counter blade from Meteor perfect parry should have killed original thrower!"
	# Ammo conservation: total meteor pickups + player ammo + active meteor projectiles must not exceed starting 3!
	var meteor_pk: int = 0
	for pk in mc.proj_sys.pickups:
		if pk.alive and pk.weapon_id == &"meteor":
			meteor_pk += 1
	var meteor_air: int = 0
	for pr in mc.proj_sys.projectiles:
		if pr.alive and pr.weapon_id == &"meteor" and not pr.is_split_child:
			meteor_air += 1
	if mc.player_actor.ammo + meteor_pk + meteor_air > 3:
		return "Meteor perfect parry duplicated ammo! ammo=%d pk=%d air=%d" % [mc.player_actor.ammo, meteor_pk, meteor_air]
	return ""

func _test_b04() -> String:
	var cfg := BuildConfig.load_default()
	var b_max := ActorBuild.create_from_dict({BuildConfig.STAT_PROJ_SIZE: 4, BuildConfig.STAT_AMMO: 3}, 18, cfg)
	var baked := b_max.bake_for_actor(load("res://data/combat/default_combat_tuning.tres"), load("res://data/weapons/meteor.tres"), cfg)
	var mw: WeaponDefinition = baked["weapon"]
	if mw.blast_radius <= 2.3 or mw.blast_radius > cfg.hard_max_blast_radius + 1e-4:
		return "Meteor +4 size blast_radius out of expected bounds: %.2f" % mw.blast_radius
	if mw.charged_blast_radius > cfg.hard_max_blast_radius + 1e-4:
		return "Meteor +4 size charged_blast_radius exceeded hard cap %.2f! got %.2f" % [cfg.hard_max_blast_radius, mw.charged_blast_radius]
	if mw.max_ammo != 6:
		return "Meteor +3 ammo expected 6 ammo, got %d" % mw.max_ammo

	# AI Meteor vs Meteor full 60Hz combat stability (no crash, valid throws, respects reaction delay)
	var mc := runner._make_match(&"meteor", &"meteor", 2027)
	var ai1 := AIController.new()
	var ai2 := AIController.new()
	var prof: AIProfile = load("res://data/ai/chunin_akakiba.tres")
	ai1.setup(prof, mc.arena, 101)
	ai2.setup(prof, mc.arena, 202)
	ai1.reset_for_round(0, 101)
	ai2.reset_for_round(0, 202)
	var lobs_launched: int = 0
	for _t in range(420):
		var c1 := ai1.compute_command(mc.player_actor, mc.ai_actor, mc)
		var c2 := ai2.compute_command(mc.ai_actor, mc.player_actor, mc)
		var evs := mc.step_tick({1: c1, 2: c2})
		for ev in evs:
			if ev.extra_tag == &"meteor_impact":
				lobs_launched += 1
		if mc.phase != CombatTypes.MatchPhase.ACTIVE:
			break
	if lobs_launched < 1:
		return "AI equipped with Meteor never landed a single lobbed impact in 7s!"
	return ""

func _test_k06() -> String:
	# 1. Verify 1 -> 2 -> 3 -> 4 -> 1 full combo progression & distinct step timings
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))
	var seen_steps: Array[int] = []
	var last_started_tick: int = -100
	for i in range(140):
		var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0)
		var wants_press: bool = (i == 0) or (
			mc.player_actor.state == CombatTypes.ActionState.ATTACK_RECOVERY
			and mc.player_actor.attack_kind == CombatTypes.AttackKind.MELEE
			and (mc.sim_tick - mc.player_actor.state_start_tick) == mc.player_actor.get_current_melee_step().get_chain_cancel_ticks()
		) or (mc.player_actor.state == CombatTypes.ActionState.FREE and seen_steps.size() == 4 and i > last_started_tick + 2)
		if wants_press and seen_steps.size() < 5:
			c1.melee_pressed = true
		mc.step_tick({1: c1, 2: CombatCommand.new()})
		if mc.player_actor.state == CombatTypes.ActionState.ATTACK_WINDUP and mc.player_actor.attack_start_tick == mc.sim_tick:
			seen_steps.append(mc.player_actor.melee_combo_step)
			last_started_tick = mc.sim_tick
	if seen_steps != [0, 1, 2, 3, 0]:
		return "Expected 4-step combo cycle [0,1,2,3,0], got %s" % str(seen_steps)

	# 2. Step 2 (155° wide sweep) hits target at 65° off-axis where Step 1 (100°) misses!
	var mc_s2 := runner._make_match()
	runner._place_clear(mc_s2, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(cos(deg_to_rad(65.0)), sin(deg_to_rad(65.0))) * 1.45, Vector2(-1.0, 0.0))
	var press_m := CombatCommand.new(); press_m.aim = Vector2(1.0, 0.0); press_m.melee_pressed = true
	for i in range(40):
		var cmd1 := CombatCommand.new(); cmd1.aim = Vector2(1.0, 0.0)
		if i == 0:
			cmd1.melee_pressed = true
		elif mc_s2.player_actor.state == CombatTypes.ActionState.ATTACK_RECOVERY and mc_s2.player_actor.melee_combo_step == 0 and (mc_s2.sim_tick - mc_s2.player_actor.state_start_tick) == 4:
			if not mc_s2.ai_actor.is_alive():
				return "Step 1 (100 deg) should NOT have hit target at 65 deg!"
			# Reposition enemy relative to post-Step-1 lunge pos so 65° angle is tested cleanly for Step 2!
			var p2_s2: Vector2 = mc_s2.player_actor.pos + Vector2(cos(deg_to_rad(65.0)), sin(deg_to_rad(65.0))) * 1.45
			mc_s2.ai_actor.pos = p2_s2
			mc_s2.ai_actor.prev_pos = p2_s2
			cmd1.melee_pressed = true
		mc_s2.step_tick({1: cmd1, 2: CombatCommand.new()})
	if mc_s2.ai_actor.is_alive():
		return "Step 2 (155 deg wide sweep) failed to hit target at 65 deg!"

	# 3. Step 3 (2.65m narrow thrust + 0.85m lunge) hits distant inline target at 3.2m, misses off-lane at y=1.3m!
	var mc_s3 := runner._make_match()
	runner._place_clear(mc_s3, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(-0.8, 0.0), Vector2(-1.0, 0.0))
	mc_s3.player_actor.melee_combo_next_step = 2
	mc_s3.player_actor.melee_combo_expire_tick = mc_s3.sim_tick + 20
	for i in range(20):
		mc_s3.step_tick({1: press_m if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if mc_s3.ai_actor.is_alive():
		return "Step 3 (2.65m thrust + 0.85m lunge) failed to reach inline enemy at 3.2m!"

	var mc_s3_miss := runner._make_match()
	runner._place_clear(mc_s3_miss, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(-2.2, 1.3), Vector2(-1.0, 0.0))
	mc_s3_miss.player_actor.melee_combo_next_step = 2
	mc_s3_miss.player_actor.melee_combo_expire_tick = mc_s3_miss.sim_tick + 20
	var start_x3: float = mc_s3_miss.player_actor.pos.x
	for i in range(20):
		mc_s3_miss.step_tick({1: press_m if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if not mc_s3_miss.ai_actor.is_alive():
		return "Step 3 narrow thrust (0.70m width) should NOT hit target 1.3m laterally off-axis!"
	if (mc_s3_miss.player_actor.pos.x - start_x3) < 0.80:
		return "Step 3 full thrust lunge expected >=0.80m, got %.2fm" % (mc_s3_miss.player_actor.pos.x - start_x3)

	# 4. Step 4 (360° Crimson Moon Finisher) hits enemy directly behind (180°) at 1.9m!
	var mc_s4 := runner._make_match()
	runner._place_clear(mc_s4, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(-1.8, 0.0), Vector2(1.0, 0.0))
	mc_s4.player_actor.melee_combo_next_step = 3
	mc_s4.player_actor.melee_combo_expire_tick = mc_s4.sim_tick + 20
	for i in range(25):
		mc_s4.step_tick({1: press_m if i == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	if mc_s4.ai_actor.is_alive():
		return "Step 4 (360 deg ring finisher) failed to hit enemy behind attacker!"
	return ""

func _test_k07() -> String:
	var mc := runner._make_match()
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))
	# Execute Step 1 -> late-recovery Dash -> immediately press Melee after Dash -> must trigger Step 2 (index 1)!
	var triggered_step2: int = -1
	var dashed := false
	for i in range(80):
		var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0); c1.move = Vector2(1.0, 0.0)
		if i == 0:
			c1.melee_pressed = true
		elif not dashed and mc.player_actor.state == CombatTypes.ActionState.ATTACK_RECOVERY and (mc.player_actor.state_end_tick - mc.sim_tick) <= 5:
			c1.dodge_pressed = true
			dashed = true
		elif dashed and mc.player_actor.state == CombatTypes.ActionState.DODGE_RECOVERY and triggered_step2 < 0:
			c1.melee_pressed = true
		mc.step_tick({1: c1, 2: CombatCommand.new()})
		if dashed and triggered_step2 < 0 and mc.player_actor.state == CombatTypes.ActionState.ATTACK_WINDUP and mc.player_actor.attack_kind == CombatTypes.AttackKind.MELEE:
			triggered_step2 = mc.player_actor.melee_combo_step
	if triggered_step2 != 1:
		return "Option A dash-chain expected Step 2 (index 1) after Step 1 + Dash, got %d" % triggered_step2

	# Now wait beyond 0.35s grace after recovery -> next melee must reset to Step 1 (index 0)
	for _w in range(60):
		mc.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
	var cm := CombatCommand.new(); cm.aim = Vector2(1.0, 0.0); cm.melee_pressed = true
	mc.step_tick({1: cm, 2: CombatCommand.new()})
	if mc.player_actor.melee_combo_step != 0:
		return "Combo did not reset to Step 1 after grace window expired! got %d" % mc.player_actor.melee_combo_step

	# Throw resets combo back to Step 1
	mc.player_actor.melee_combo_next_step = 2
	mc.player_actor.melee_combo_expire_tick = mc.sim_tick + 30
	mc.player_actor.state = CombatTypes.ActionState.FREE
	var ct := CombatCommand.new(); ct.aim = Vector2(1.0, 0.0); ct.throw_pressed = true
	mc.step_tick({1: ct, 2: CombatCommand.new()})
	if mc.player_actor.melee_combo_next_step != 0:
		return "Throwing shuriken did not reset melee combo!"
	return ""

func _test_k08() -> String:
	# 1. Step 2 (反手横薙): 150° wide sweep knocks down projectile at 62° off-axis (10 stamina) into pickup, NOT reflected
	var mc2 := runner._make_match()
	runner._place_clear(mc2, Vector2(-5.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc2.ai_actor.melee_combo_next_step = 1
	mc2.ai_actor.melee_combo_expire_tick = mc2.sim_tick + 20
	var ang62: Vector2 = Vector2(cos(deg_to_rad(62.0)), sin(deg_to_rad(62.0)))
	var p2 := mc2.proj_sys.spawn_projectile_direct(9601, 1, mc2.get_weapon(&"straight"), -ang62 * 0.9, ang62, CombatTypes.CurveDirection.RIGHT, mc2.sim_tick)
	p2.has_left_owner = true
	var c2_s2 := CombatCommand.new(); c2_s2.aim = Vector2(-1.0, 0.0); c2_s2.melee_pressed = true
	var saw_sweep_deflect := false
	for i in range(8):
		var evs := mc2.step_tick({1: CombatCommand.new(), 2: c2_s2 if i == 0 else CombatCommand.new()})
		for ev in evs:
			if ev.extra_tag == &"melee_sweep_deflect" and ev.outcome == CombatTypes.HitOutcome.BLOCKED:
				saw_sweep_deflect = true
	if not saw_sweep_deflect or not mc2.ai_actor.is_alive():
		return "Step 2 wide 150 deg sweep failed to deflect-drop projectile at 62 deg!"
	if absf(mc2.ai_actor.stamina - 90.0) > 0.5:
		return "Step 2 deflect-drop expected 10 stamina cost (90 left), got %.1f" % mc2.ai_actor.stamina

	# 2. Step 3 (疾风突刺): 45° precise parry costs 0 stamina & boosts reflected speed by +25%!
	var mc3 := runner._make_match()
	runner._place_clear(mc3, Vector2(-5.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc3.ai_actor.melee_combo_next_step = 2
	mc3.ai_actor.melee_combo_expire_tick = mc3.sim_tick + 20
	var p3 := mc3.proj_sys.spawn_projectile_direct(9602, 1, mc3.get_weapon(&"straight"), Vector2(-0.85, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc3.sim_tick)
	var base_spd3: float = p3.speed
	p3.has_left_owner = true
	var saw_precise := false
	for i in range(8):
		var evs := mc3.step_tick({1: CombatCommand.new(), 2: c2_s2 if i == 0 else CombatCommand.new()})
		for ev in evs:
			if ev.extra_tag == &"precise_parry_reflect" and ev.outcome == CombatTypes.HitOutcome.PARRIED:
				saw_precise = true
	if not saw_precise or absf(mc3.ai_actor.stamina - 100.0) > 0.1 or p3.speed < base_spd3 * 1.24:
		return "Step 3 precise parry failed! saw=%s stam=%.1f spd=%.1f (base %.1f)" % [str(saw_precise), mc3.ai_actor.stamina, p3.speed, base_spd3]

	# Step 3 off-angle (35° > 22.5° half-arc) MUST be LETHAL!
	var mc3_fail := runner._make_match()
	runner._place_clear(mc3_fail, Vector2(-5.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc3_fail.ai_actor.melee_combo_next_step = 2
	mc3_fail.ai_actor.melee_combo_expire_tick = mc3_fail.sim_tick + 20
	var ang35: Vector2 = Vector2(cos(deg_to_rad(35.0)), sin(deg_to_rad(35.0)))
	var p3f := mc3_fail.proj_sys.spawn_projectile_direct(9603, 1, mc3_fail.get_weapon(&"straight"), -ang35 * 0.85, ang35, CombatTypes.CurveDirection.RIGHT, mc3_fail.sim_tick)
	p3f.has_left_owner = true
	for i in range(8):
		mc3_fail.step_tick({1: CombatCommand.new(), 2: c2_s2 if i == 0 else CombatCommand.new()})
	if mc3_fail.ai_actor.is_alive():
		return "Step 3 narrow 45 deg precise parry should NOT block projectile at 35 deg!"

	# 3. Step 4 (残月回旋斩): NO windup defense -> killed during windup!
	var mc4_w := runner._make_match()
	runner._place_clear(mc4_w, Vector2(-5.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc4_w.ai_actor.melee_combo_next_step = 3
	mc4_w.ai_actor.melee_combo_expire_tick = mc4_w.sim_tick + 20
	var p4w := mc4_w.proj_sys.spawn_projectile_direct(9604, 1, mc4_w.get_weapon(&"straight"), Vector2(-0.85, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc4_w.sim_tick)
	p4w.has_left_owner = true
	for i in range(6):
		mc4_w.step_tick({1: CombatCommand.new(), 2: c2_s2 if i == 0 else CombatCommand.new()})
	if mc4_w.ai_actor.is_alive():
		return "Step 4 windup MUST have no projectile defense, yet defender survived!"

	# 4. Step 4 ACTIVE shatters light projectile from behind (360°) for 0 stamina!
	var mc4_a := runner._make_match()
	runner._place_clear(mc4_a, Vector2(-5.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc4_a.ai_actor.melee_combo_next_step = 3
	mc4_a.ai_actor.melee_combo_expire_tick = mc4_a.sim_tick + 20
	mc4_a.step_tick({1: CombatCommand.new(), 2: c2_s2})
	for _k in range(13):
		mc4_a.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
	# Now AI is entering ATTACK_ACTIVE of Step 4; spawn light dart from behind (+X -> -X)
	var p4a := mc4_a.proj_sys.spawn_projectile_direct(9605, 1, mc4_a.get_weapon(&"straight"), Vector2(0.80, 0.0), Vector2(-1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc4_a.sim_tick)
	p4a.has_left_owner = true
	var saw_shatter := false
	for _j in range(6):
		var evs := mc4_a.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
		for ev in evs:
			if ev.extra_tag == &"melee_ring_shatter":
				saw_shatter = true
	if not saw_shatter or not mc4_a.ai_actor.is_alive():
		return "Step 4 ACTIVE 360 blade wheel failed to shatter light projectile!"
	return ""

func _test_k09() -> String:
	# 1. Step 3 Thrust (Tier 3) overpowers Step 1 (Tier 2) -> defender enters 0.35s (21t) stagger!
	var mc31 := runner._make_match()
	runner._place_clear(mc31, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.6, 0.0), Vector2(-1.0, 0.0))
	mc31.player_actor.melee_combo_next_step = 2
	mc31.player_actor.melee_combo_expire_tick = mc31.sim_tick + 20
	var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0); c1.melee_pressed = true
	var c2 := CombatCommand.new(); c2.aim = Vector2(-1.0, 0.0); c2.melee_pressed = true
	var saw_overpower := false
	for i in range(15):
		var evs := mc31.step_tick({1: c1 if i == 0 else CombatCommand.new(), 2: c2 if i == 6 else CombatCommand.new()})
		for ev in evs:
			if ev.extra_tag == &"melee_clash_overpower":
				saw_overpower = true
	if not saw_overpower or mc31.ai_actor.state != CombatTypes.ActionState.STAGGER:
		return "Step 3 (Tier 3) failed to overpower Step 1 (Tier 2) into stagger! saw=%s state=%s" % [str(saw_overpower), CombatTypes.state_name(mc31.ai_actor.state)]

	# 2. Step 4 Finisher (Tier 4) vs Step 1 with 100 stamina -> 20 stam crush-block + stagger; with 15 stamina -> LETHAL!
	var mc41 := runner._make_match()
	runner._place_clear(mc41, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.6, 0.0), Vector2(-1.0, 0.0))
	mc41.player_actor.melee_combo_next_step = 3
	mc41.player_actor.melee_combo_expire_tick = mc41.sim_tick + 20
	var saw_crush := false
	for i in range(18):
		var evs := mc41.step_tick({1: c1 if i == 0 else CombatCommand.new(), 2: c2 if i == 10 else CombatCommand.new()})
		for ev in evs:
			if ev.extra_tag == &"melee_crush_block":
				saw_crush = true
	if not saw_crush or not mc41.ai_actor.is_alive() or absf(mc41.ai_actor.stamina - 80.0) > 0.5:
		return "Step 4 vs Step 1 (full stam) expected crush_block costing 20 stam! saw=%s alive=%s stam=%.1f" % [str(saw_crush), str(mc41.ai_actor.is_alive()), mc41.ai_actor.stamina]

	var mc41_low := runner._make_match()
	runner._place_clear(mc41_low, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.6, 0.0), Vector2(-1.0, 0.0))
	mc41_low.player_actor.melee_combo_next_step = 3
	mc41_low.player_actor.melee_combo_expire_tick = mc41_low.sim_tick + 20
	mc41_low.ai_actor.stamina = 15.0
	for i in range(18):
		mc41_low.step_tick({1: c1 if i == 0 else CombatCommand.new(), 2: c2 if i == 10 else CombatCommand.new()})
	if mc41_low.ai_actor.is_alive():
		return "Step 4 vs Step 1 with only 15 stamina should guard-crush kill defender!"
	return ""

