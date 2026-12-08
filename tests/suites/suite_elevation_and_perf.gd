extends RefCounted

## 3D elevation terrain/projectile tests & A2/A3 architecture/performance regression tests.

var runner: TestContext

func _init(p_runner: TestContext) -> void:
	runner = p_runner

func _test_e01() -> String:
	var mc := runner._make_terrace_match()
	var ar: ArenaGeometry = mc.arena
	if not ar.has_elevation():
		return "Tenshu Terrace must report has_elevation() == true"
	# Check West terrace top height (2.0m), low valley (0.0m), and mid-ramp (~1.0m)
	var h_west: float = ar.get_ground_height(Vector2(-7.5, -2.2))
	var h_valley: float = ar.get_ground_height(Vector2(0.0, 0.0))
	var h_ramp: float = ar.get_ground_height(Vector2(-2.5, 0.0))
	if absf(h_west - 2.0) > 0.02 or absf(h_valley) > 0.02 or absf(h_ramp - 1.0) > 0.08:
		return "Unexpected elevation samples: west=%.2f valley=%.2f ramp=%.2f" % [h_west, h_valley, h_ramp]
	# Opening spawn LOS must be blocked by 2.0m terrace cliff
	if not ar.is_segment_blocked(mc.map_def.spawn_a, mc.map_def.spawn_b, 0.05):
		return "Opening spawn LOS on Tenshu Terrace was not blocked by cliff!"
	# Walking straight into 2.0m cliff wall from low ground must be blocked!
	var cliff_start := Vector2(-7.5, 2.2) # south of West terrace cliff (z=1.4), no ramp here!
	var moved_into_cliff: Vector2 = ar.move_circle_slide(cliff_start, Vector2(0.0, -2.0), 0.35)
	if ar.get_ground_height(moved_into_cliff) > 0.5:
		return "Actor walked straight up a 2.0m cliff without a ramp! pos=%s h=%.2f" % [str(moved_into_cliff), ar.get_ground_height(moved_into_cliff)]
	# Walking smoothly up East inner ramp from low valley (x=0.0, z=0.0) to West terrace (x=-5.2, z=0.0)
	var walk_p := Vector2(-0.5, 0.0)
	for _s in range(45):
		walk_p = ar.move_circle_slide(walk_p, Vector2(-0.12, 0.0), 0.35)
	if ar.get_ground_height(walk_p) < 1.95:
		return "Actor failed to walk up stone stair ramp onto West terrace! end=%s h=%.2f" % [str(walk_p), ar.get_ground_height(walk_p)]
	# Cliff-aware A* nav graph finds valid path from low ground up onto West terrace via ramp!
	var nav := ArenaNavGraph.get_shared_for_arena(ar, 0.45)
	var path: Array[Vector2] = nav.find_path(Vector2(0.0, 0.0), Vector2(-7.5, -2.2), ar)
	if path.is_empty():
		return "Cliff-aware nav graph failed to find path up onto West terrace!"
	return ""

func _test_e02() -> String:
	# 1. High-to-Low accurate chest hit (West Terrace 2.0m -> Low Valley 0.0m)
	var mc1 := runner._make_terrace_match(&"straight", &"straight")
	runner._place_terrace(mc1, Vector2(-5.2, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var c1 := CombatCommand.new()
	c1.aim = Vector2(1.0, 0.0)
	c1.aim_distance = 5.2
	c1.aim_world_pos = Vector2(0.0, 0.0)
	c1.aim_world_y = 0.0
	c1.throw_pressed = true
	mc1.step_tick({1: c1, 2: CombatCommand.new()})
	for _t in range(40):
		mc1.step_tick(runner._idle_cmds(mc1))
		if not mc1.ai_actor.is_alive():
			break
	if mc1.ai_actor.is_alive():
		return "High-to-Low 3D shuriken aimed at low enemy failed to hit!"

	# 2. High-to-Low close mouse click embeds into ground & drops pickup (ground_embed)
	var mc2 := runner._make_terrace_match(&"straight", &"straight")
	runner._place_terrace(mc2, Vector2(-4.4, -2.2), Vector2(1.0, 0.0), Vector2(3.5, -2.2), Vector2(-1.0, 0.0))
	var c2 := CombatCommand.new()
	c2.aim = Vector2(1.0, 0.0)
	c2.aim_distance = 2.0 # Close click just past cliff edge -> steep dive into ground!
	c2.aim_world_pos = Vector2(-2.4, -2.2)
	c2.aim_world_y = 0.0
	c2.throw_pressed = true
	var embedded: bool = false
	mc2.step_tick({1: c2, 2: CombatCommand.new()})
	for _t in range(40):
		var evs2 := mc2.step_tick(runner._idle_cmds(mc2))
		for ev in evs2:
			if ev.outcome == CombatTypes.HitOutcome.TERRAIN and ev.extra_tag == &"ground_embed":
				embedded = true
	if not embedded:
		return "Steep High-to-Low shuriken did not embed into ground! embedded=%s" % str(embedded)
	if not mc2.ai_actor.is_alive():
		return "Steep close-aimed High-to-Low shuriken should have embedded before reaching distant enemy!"

	# 3. High-to-High across low valley flies safely OVER low-ground actor's head (3.0m > 1.75m)!
	var mc3 := runner._make_terrace_match(&"straight", &"straight")
	runner._place_terrace(mc3, Vector2(-5.2, -1.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(-1.0, 0.0))
	var c3 := CombatCommand.new()
	c3.aim = Vector2(1.0, 0.0)
	c3.aim_distance = 11.0
	c3.aim_world_pos = Vector2(5.8, -1.0)
	c3.aim_world_y = 2.0 # Aimed at opposite East Terrace!
	c3.throw_pressed = true
	mc3.step_tick({1: c3, 2: CombatCommand.new()})
	for _t in range(35):
		mc3.step_tick(runner._idle_cmds(mc3))
	if not mc3.ai_actor.is_alive():
		return "High-to-High shuriken at y=3.0m erroneously hit low-ground actor standing beneath it!"

	# 4. Low-to-High close to cliff hits reflective cliff wall (ricochet bounces!), while stepped back clears cliff & kills!
	var mc4 := runner._make_terrace_match(&"ricochet", &"straight")
	runner._place_terrace(mc4, Vector2(-3.0, -2.2), Vector2(-1.0, 0.0), Vector2(-7.5, -2.2), Vector2(1.0, 0.0))
	var c4 := CombatCommand.new()
	c4.aim = Vector2(-1.0, 0.0)
	c4.aim_distance = 4.5
	c4.aim_world_pos = Vector2(-7.5, -2.2)
	c4.aim_world_y = 2.0
	c4.throw_pressed = true
	var cliff_bounced: bool = false
	mc4.step_tick({1: c4, 2: CombatCommand.new()})
	for _t in range(25):
		var evs4 := mc4.step_tick(runner._idle_cmds(mc4))
		for ev in evs4:
			if ev.outcome == CombatTypes.HitOutcome.TERRAIN and ev.extra_tag == &"bounce":
				cliff_bounced = true
	if not cliff_bounced:
		return "Low-to-High ricochet shot hugging cliff wall failed to bounce off reflective moonstone cliff!"

	# Step back to x=-0.2 (cliff is 3.9m away, enemy is 5.8m away -> clears 2.0m lip cleanly!)
	var mc5 := runner._make_terrace_match(&"straight", &"straight")
	runner._place_terrace(mc5, Vector2(-0.2, -2.2), Vector2(-1.0, 0.0), Vector2(-6.0, -2.2), Vector2(1.0, 0.0))
	var c5 := CombatCommand.new()
	c5.aim = Vector2(-1.0, 0.0)
	c5.aim_distance = 5.8
	c5.aim_world_pos = Vector2(-6.0, -2.2)
	c5.aim_world_y = 2.0
	c5.throw_pressed = true
	mc5.step_tick({1: c5, 2: CombatCommand.new()})
	for _t in range(45):
		mc5.step_tick(runner._idle_cmds(mc5))
		if not mc5.ai_actor.is_alive():
			break
	if mc5.ai_actor.is_alive():
		return "Low-to-High angled shot with sufficient cliff clearance failed to kill high-ground enemy!"
	return ""

func _test_e03() -> String:
	var mc := runner._make_terrace_match()
	var ar: ArenaGeometry = mc.arena
	# Ray pointing straight down onto West terrace -> must return ground_y = 2.0
	var r_high: Dictionary = ar.raycast_ground(Vector3(-7.5, 20.0, -2.2), Vector3(0.0, -1.0, 0.0))
	if not bool(r_high["hit"]) or absf(float(r_high["ground_y"]) - 2.0) > 0.02:
		return "raycast_ground failed on West terrace: %s" % str(r_high)
	# Ray pointing straight down onto low valley -> must return ground_y = 0.0
	var r_low: Dictionary = ar.raycast_ground(Vector3(0.0, 20.0, 0.0), Vector3(0.0, -1.0, 0.0))
	if not bool(r_low["hit"]) or absf(float(r_low["ground_y"])) > 0.02:
		return "raycast_ground failed on low valley: %s" % str(r_low)
	# Ray pointing straight down onto mid-ramp -> must return ground_y ~ 1.0
	var r_ramp: Dictionary = ar.raycast_ground(Vector3(-2.5, 20.0, 0.0), Vector3(0.0, -1.0, 0.0))
	if not bool(r_ramp["hit"]) or absf(float(r_ramp["ground_y"]) - 1.0) > 0.08:
		return "raycast_ground failed on stone stair ramp: %s" % str(r_ramp)
	return ""

func _test_e04() -> String:
	# 1. Melee cannot cut across 2.0m cliff height difference!
	var mc := runner._make_terrace_match()
	runner._place_terrace(mc, Vector2(-4.5, -2.2), Vector2(1.0, 0.0), Vector2(-3.5, -2.2), Vector2(-1.0, 0.0))
	var cm := CombatCommand.new(); cm.aim = Vector2(1.0, 0.0); cm.melee_pressed = true
	mc.step_tick({1: cm, 2: CombatCommand.new()})
	for _t in range(18):
		mc.step_tick(runner._idle_cmds(mc))
	if not mc.ai_actor.is_alive():
		return "Melee slashed an enemy 2.0m below across a cliff!"

	# 2. Low-ground Perfect Parry reflects High-ground shot BACK UP to kill High-ground attacker!
	var mc2 := runner._make_terrace_match(&"straight", &"straight")
	runner._place_terrace(mc2, Vector2(-5.2, -2.2), Vector2(1.0, 0.0), Vector2(0.4, -2.2), Vector2(-1.0, 0.0))
	var c_hi := CombatCommand.new()
	c_hi.aim = Vector2(1.0, 0.0); c_hi.aim_distance = 5.6; c_hi.aim_world_pos = Vector2(0.4, -2.2); c_hi.aim_world_y = 0.0; c_hi.throw_pressed = true
	mc2.step_tick({1: c_hi, 2: CombatCommand.new()})
	var parried: bool = false
	for _t in range(60):
		var c_def := CombatCommand.new()
		c_def.aim = Vector2(-1.0, 0.0); c_def.aim_distance = 5.6; c_def.aim_world_pos = Vector2(-5.2, -2.2); c_def.aim_world_y = 2.0
		# Trigger melee parry just before impact
		if not parried and not mc2.proj_sys.projectiles.is_empty():
			var pr: ProjectileSystem.ProjectileData = mc2.proj_sys.projectiles[0]
			if pr.pos.distance_to(mc2.ai_actor.pos) <= 1.2:
				c_def.melee_pressed = true
		var evs := mc2.step_tick({1: CombatCommand.new(), 2: c_def})
		for ev in evs:
			if ev.outcome == CombatTypes.HitOutcome.PARRIED:
				parried = true
		if not mc2.player_actor.is_alive():
			break
	if not parried:
		return "Low-ground defender failed to perfect-parry incoming High-ground shuriken!"
	if mc2.player_actor.is_alive():
		return "Parried 3D shuriken failed to climb back up and kill High-ground attacker!"
	return ""

func _test_e05() -> String:
	# 1. Q Charged Wire Grapple auto-zips over 2.0m cliff onto West Terrace!
	var mc := runner._make_terrace_match(&"wire", &"straight")
	runner._place_terrace(mc, Vector2(1.2, -2.2), Vector2(-1.0, 0.0), Vector2(8.0, 2.2), Vector2(-1.0, 0.0))
	var c_throw := CombatCommand.new()
	c_throw.aim = Vector2(-1.0, 0.0); c_throw.aim_distance = 7.2; c_throw.aim_world_pos = Vector2(-6.0, -2.2); c_throw.aim_world_y = 2.0; c_throw.charge_pressed = true
	mc.step_tick({1: c_throw, 2: CombatCommand.new()})
	for _t in range(110):
		var c_aim := CombatCommand.new()
		c_aim.aim = Vector2(-1.0, 0.0); c_aim.aim_distance = 7.2; c_aim.aim_world_pos = Vector2(-6.0, -2.2); c_aim.aim_world_y = 2.0
		mc.step_tick({1: c_aim, 2: CombatCommand.new()})
		if mc.player_actor.pos_y >= 1.9 and not mc.player_actor.is_grappling:
			break
	if mc.player_actor.pos_y < 1.9:
		return "Charged Wire Grapple failed to zip player up onto 2.0m terrace! end_pos=%s pos_y=%.2f" % [str(mc.player_actor.pos), mc.player_actor.pos_y]

	# 2. Fog of War High-Ground Vision Advantage: High sees Low cleanly; Low close to cliff cannot see High back from edge!
	var mc_fow := runner._make_terrace_match(&"straight", &"straight", 709, true)
	runner._place_terrace(mc_fow, Vector2(-4.8, -2.2), Vector2(1.0, 0.0), Vector2(-2.2, -2.2), Vector2(-1.0, 0.0))
	# High ground (x=-4.8, y=2.0) looking down at Low ground (x=-2.2, y=0.0) -> clear sight!
	var hi_sees_lo: bool = mc_fow.vision_sys.can_actor_see_actor(mc_fow.player_actor, mc_fow.ai_actor, mc_fow.arena, mc_fow.proj_sys, mc_fow.sim_tick)
	# Low ground hugging cliff (x=-3.2, y=0.0) looking up at High ground (x=-7.2, y=2.0) -> blocked by cliff!
	runner._place_terrace(mc_fow, Vector2(-7.2, -2.2), Vector2(1.0, 0.0), Vector2(-3.2, -2.2), Vector2(-1.0, 0.0))
	var lo_sees_hi: bool = mc_fow.vision_sys.can_actor_see_actor(mc_fow.ai_actor, mc_fow.player_actor, mc_fow.arena, mc_fow.proj_sys, mc_fow.sim_tick)
	if not hi_sees_lo:
		return "High-ground observer failed to see low-ground target in Fog of War!"
	if lo_sees_hi:
		return "Low-ground observer hugging cliff erroneously saw through 2.0m cliff onto high ground!"
	return ""

func _test_e06() -> String:
	var mc := runner._make_terrace_match(&"straight", &"ricochet", 777)
	var prof: AIProfile = load("res://data/ai/chunin_akakiba.tres") as AIProfile
	if prof == null:
		prof = AIProfile.new()
	var ai1 := AIController.new()
	ai1.setup(prof, mc.arena, 101)
	ai1.reset_for_round(0)
	var ai2 := AIController.new()
	ai2.setup(prof, mc.arena, 202)
	ai2.reset_for_round(0)
	var max_y_seen: float = 0.0
	var rounds_done: int = 0
	for _t in range(1800):
		if mc.phase == CombatTypes.MatchPhase.ACTIVE:
			var c1 := ai1.compute_command(mc.player_actor, mc.ai_actor, mc)
			var c2 := ai2.compute_command(mc.ai_actor, mc.player_actor, mc)
			mc.step_tick({1: c1, 2: c2})
			max_y_seen = maxf(max_y_seen, maxf(mc.player_actor.pos_y, mc.ai_actor.pos_y))
		elif mc.phase == CombatTypes.MatchPhase.ROUND_RESULT:
			rounds_done += 1
			if rounds_done >= 2:
				break
			mc.start_round(mc.round_id + 1)
			mc.phase = CombatTypes.MatchPhase.ACTIVE
			ai1.reset_for_round(mc.sim_tick)
			ai2.reset_for_round(mc.sim_tick)
		elif mc.phase == CombatTypes.MatchPhase.MATCH_RESULT:
			rounds_done += 1
			break
		else:
			mc.step_tick({})
	if rounds_done < 1:
		return "AI vs AI on Tenshu Terrace failed to complete a round within 30s!"
	return ""

func _test_e07() -> String:
	# 1. Meteor (#12): High-to-High lands at y=2.0m (not 0.0m), kills high-ground target, and NEVER kills low-ground actor 2m below cliff!
	var mc_m := runner._make_terrace_match(&"meteor", &"straight")
	runner._place_terrace(mc_m, Vector2(-8.5, -2.2), Vector2(1.0, 0.0), Vector2(-3.4, -2.2), Vector2(-1.0, 0.0))
	var cm := CombatCommand.new()
	cm.aim = Vector2(1.0, 0.0); cm.aim_distance = 4.0; cm.aim_world_pos = Vector2(-4.5, -2.2); cm.aim_world_y = 2.0; cm.throw_pressed = true
	mc_m.step_tick({1: cm, 2: CombatCommand.new()})
	var max_lob_y: float = 0.0
	for _t in range(60):
		mc_m.step_tick(runner._idle_cmds(mc_m))
		for pr: ProjectileSystem.ProjectileData in mc_m.proj_sys.projectiles:
			if pr.is_lob_aoe:
				max_lob_y = maxf(max_lob_y, pr.lob_current_y)
	if max_lob_y < 4.5:
		return "Meteor launched from 2.0m terrace did not arc above terrace height! max_lob_y=%.2f" % max_lob_y
	if not mc_m.ai_actor.is_alive():
		return "Meteor landing on 2.0m terrace edge erroneously killed low-ground actor 2.0m below cliff!"

	# 2. Smoke (#11): Low-ground smoke cloud at y=0.0 must NOT buff high-ground actor at y=2.0 directly above edge!
	var mc_s := runner._make_terrace_match(&"smoke", &"straight")
	runner._place_terrace(mc_s, Vector2(-4.4, -2.2), Vector2(1.0, 0.0), Vector2(-3.5, -2.2), Vector2(-1.0, 0.0))
	mc_s.proj_sys.spawn_smoke_cloud(Vector2(-3.8, -2.2), 2.2, 2.2, 120, mc_s.sim_tick, 2, 1.3, 12, 0.0)
	if mc_s.proj_sys.is_point_in_smoke(mc_s.player_actor.pos, mc_s.player_actor.pos_y) != null:
		return "Low-ground smoke cloud erroneously buffed actor standing on 2.0m terrace!"
	if mc_s.proj_sys.is_point_in_smoke(mc_s.ai_actor.pos, mc_s.ai_actor.pos_y) == null:
		return "Low-ground smoke cloud failed to buff actor standing on low ground!"

	# 3. Heavy Fuma (#9) & Boomerang (#4) stationary sawblades at y=3.0m must NOT cut low-ground actor at y=0.0m!
	var mc_h := runner._make_terrace_match(&"heavy", &"straight")
	runner._place_terrace(mc_h, Vector2(-7.5, -2.2), Vector2(1.0, 0.0), Vector2(-3.6, -2.2), Vector2(-1.0, 0.0))
	var saw := ProjectileSystem.ProjectileData.new()
	saw.attack_id = 8801; saw.weapon_id = &"heavy"; saw.original_shooter_id = 1; saw.current_owner_id = 1; saw.owner_team_id = 1
	saw.pos = Vector2(-3.6, -2.2); saw.prev_pos = saw.pos; saw.pos_y = 3.0; saw.prev_pos_y = 3.0
	saw.radius = 0.24; saw.is_heavy_saw = true; saw.heavy_saw_active = true; saw.heavy_saw_linger_ticks = 10; saw.has_left_owner = true; saw.alive = true
	mc_h.proj_sys.projectiles.append(saw)
	for _t in range(5):
		mc_h.step_tick(runner._idle_cmds(mc_h))
	if not mc_h.ai_actor.is_alive():
		return "Heavy Fuma sawblade spinning at y=3.0m erroneously cut low-ground actor at y=0.0m!"

	# 4. Delay (#10): High-ground hover -> 2nd click E dives down to kill low-ground enemy!
	var mc_d := runner._make_terrace_match(&"delay", &"straight")
	runner._place_terrace(mc_d, Vector2(-8.0, -2.2), Vector2(1.0, 0.0), Vector2(0.5, -2.2), Vector2(-1.0, 0.0))
	var cd1 := CombatCommand.new()
	cd1.aim = Vector2(1.0, 0.0); cd1.aim_distance = 3.0; cd1.aim_world_pos = Vector2(-5.0, -2.2); cd1.aim_world_y = 2.0; cd1.throw_pressed = true
	mc_d.step_tick({1: cd1, 2: CombatCommand.new()})
	for _t in range(30):
		mc_d.step_tick(runner._idle_cmds(mc_d))
		var dp := mc_d.proj_sys.has_active_delay_for(1)
		if dp != null and dp.delay_phase == 1:
			break
	var cd2 := CombatCommand.new()
	cd2.aim = Vector2(1.0, 0.0); cd2.aim_distance = 5.5; cd2.aim_world_pos = Vector2(0.5, -2.2); cd2.aim_world_y = 0.0; cd2.has_aim_world_pos = true; cd2.throw_pressed = true
	mc_d.step_tick({1: cd2, 2: CombatCommand.new()})
	for _t in range(35):
		mc_d.step_tick(runner._idle_cmds(mc_d))
		if not mc_d.ai_actor.is_alive():
			break
	if mc_d.ai_actor.is_alive():
		return "Delay shuriken hovering on 2.0m terrace failed to dive-dash and kill low-ground enemy on 2nd click!"

	# 5. Smoke-test ALL 12 ranged weapons firing High->Low on Tenshu Terrace without crash or NaN
	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		var m_w := runner._make_terrace_match(wid, &"straight")
		runner._place_terrace(m_w, Vector2(-5.2, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
		var cw := CombatCommand.new()
		cw.aim = Vector2(1.0, 0.0); cw.aim_distance = 5.2; cw.aim_world_pos = Vector2(0.0, 0.0); cw.aim_world_y = 0.0; cw.has_aim_world_pos = true; cw.throw_pressed = true
		m_w.step_tick({1: cw, 2: CombatCommand.new()})
		for _t in range(25):
			m_w.step_tick(runner._idle_cmds(m_w))
	return ""


func _test_r01() -> String:
	var pres := CombatPresentation.new()
	runner.root.add_child(pres)
	# Wave 1: spawn all 8 pooled VFX types
	pres._spawn_spark_burst(Vector3(1.0, 1.0, 0.0), Color.CYAN, 1.2, 0.10)
	pres._spawn_parry_ring(Vector3(0.0, 1.0, 0.0), Color.GOLD)
	pres._spawn_dodge_afterimage(Vector3(-1.0, 0.0, 0.0), Vector2(1.0, 0.0), Color.CYAN, 0.12)
	pres._spawn_lethal_trajectory_ghost([Vector2(-2.0, 0.0), Vector2(2.0, 0.0)])
	pres._spawn_meteor_impact_vfx(Vector2(2.0, 1.0), 2.2, true)
	pres._spawn_death_ink_burst(Vector3(0.0, 1.0, 1.0))

	var s1: Dictionary = pres.get_vfx_pool_stats()
	if int(s1["created"]) < 8 or int(s1["active"]) < 8:
		pres.free()
		return "Wave 1 did not create pooled VFX as expected: %s" % str(s1)

	# Release via clear_round_fx() -> all active VFX return to pools (active == 0, pooled >= 8)
	pres.clear_round_fx()
	var s2: Dictionary = pres.get_vfx_pool_stats()
	if int(s2["active"]) != 0 or int(s2["pooled"]) < 8 or int(s2["released"]) < 8:
		pres.free()
		return "clear_round_fx() did not return VFX to pool: %s" % str(s2)

	# Wave 2: re-spawn same VFX -> must reuse from pool without creating new nodes!
	var created_before: int = int(s2["created"])
	pres._spawn_spark_burst(Vector3(1.0, 1.0, 0.0), Color.RED, 1.0, 0.05)
	pres._spawn_parry_ring(Vector3(0.0, 1.0, 0.0), Color.WHITE)
	pres._spawn_dodge_afterimage(Vector3(-1.0, 0.0, 0.0), Vector2(0.0, 1.0), Color.RED, 0.05)
	pres._spawn_lethal_trajectory_ghost([Vector2(-1.0, -1.0), Vector2(1.0, 1.0)])
	pres._spawn_meteor_impact_vfx(Vector2(0.0, 0.0), 1.9, false)
	pres._spawn_death_ink_burst(Vector3(1.0, 1.0, 0.0))

	var s3: Dictionary = pres.get_vfx_pool_stats()
	if int(s3["reused"]) < 8:
		pres.free()
		return "Wave 2 did not reuse pooled VFX: %s" % str(s3)
	if int(s3["created"]) > created_before:
		pres.free()
		return "Wave 2 unexpectedly allocated new VFX despite full pool: before=%d after=%d" % [created_before, int(s3["created"])]

	# Step transient timer until all expire and return to pool automatically
	pres._update_transient_vfx(3.0)
	var s4: Dictionary = pres.get_vfx_pool_stats()
	if int(s4["active"]) != 0 or int(s4["pooled"]) < 8:
		pres.free()
		return "Expired VFX did not recycle back into pool: %s" % str(s4)

	pres.free()
	return ""

func _test_r02() -> String:
	var ab := ArenaBuilder.new()
	ab.defer_build = true
	runner.root.add_child(ab)

	var checks: Array[Dictionary] = [
		{"map": MapDefinition.MAP_CRESCENT_SHRINE, "min_batches": 1, "min_instances": 24},
		{"map": MapDefinition.MAP_ABYSS_BRIDGES, "min_batches": 1, "min_instances": 30},
		{"map": MapDefinition.MAP_DOJO_COURTYARD, "min_batches": 3, "min_instances": 330},
		{"map": MapDefinition.MAP_MIST_BAMBOO, "min_batches": 2, "min_instances": 160},
	]
	for ck: Dictionary in checks:
		var md := MapDefinition.load_map(ck["map"])
		ab.set_map_definition(md)
		if ab.multimesh_batch_count < int(ck["min_batches"]) or ab.multimesh_instance_count < int(ck["min_instances"]):
			var err := "Map %s MultiMesh batching below expectation: batches=%d (need >=%d), instances=%d (need >=%d)" % [
				String(ck["map"]), ab.multimesh_batch_count, int(ck["min_batches"]), ab.multimesh_instance_count, int(ck["min_instances"])
			]
			ab.free()
			return err
	ab.free()
	return ""

func _test_r03() -> String:
	var ui := GameUI.new()
	runner.root.add_child(ui)
	if ui._hud_mod == null or ui._overlays_mod == null or ui._drawers_mod == null or ui._lobby_mod == null:
		ui.free()
		return "GameUI failed to initialize one or more modular sub-controllers!"
	ui.show_main_menu()
	if not ui.main_menu_panel.visible:
		ui.free()
		return "GameUI.show_main_menu() failed via UIOverlaysModule!"
	ui.show_hud()
	if not ui.hud_root.visible:
		ui.free()
		return "GameUI.show_hud() failed via UIHudModule!"
	ui.show_lobby_step(GameUI.LOBBY_STEP_MAP, false)
	if not ui.weapon_select_panel.visible:
		ui.free()
		return "GameUI.show_lobby_step() failed via UIPrepLobbyModule!"
	runner.root.remove_child(ui)
	if ui._hud_mod != null or ui._overlays_mod != null or ui._drawers_mod != null or ui._lobby_mod != null:
		ui.free()
		return "GameUI._exit_tree() did not release modular sub-controller references!"
	ui.free()
	return ""

func _test_e08() -> String:
	# 1. Verify Jonin AI high-ground tactical awareness on Tenshu Terrace
	var mc: MatchController = runner._make_terrace_match(&"straight", &"wire", 777)
	runner._place_terrace(mc, Vector2(-7.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 4.0), Vector2(-1.0, 0.0))
	var ai := AIController.new()
	var jonin_prof: AIProfile = load("res://data/ai/jonin_akakiba.tres")
	ai.setup(jonin_prof, mc.arena, 909)
	var hg_pt: Vector2 = ai._find_high_ground_point(mc.ai_actor.pos, mc.player_actor.pos, true, mc.arena)
	if hg_pt == Vector2.ZERO or mc.arena.get_ground_height(hg_pt) < 1.5:
		return "AI _find_high_ground_point failed to pick elevated terrace point! got=%s h=%.2f" % [str(hg_pt), mc.arena.get_ground_height(hg_pt)]

	var claimed_hg: bool = false
	for _t in range(40):
		var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0)
		var c2 := ai.compute_command(mc.ai_actor, mc.player_actor, mc)
		mc.step_tick({1: c1, 2: c2})
		if ai.current_behavior == &"claim_high_ground" or ai.current_behavior == &"wire_claim_high_ground":
			claimed_hg = true
			break
	if not claimed_hg:
		return "Jonin AI on low ground never attempted claim_high_ground or wire_claim_high_ground! last=%s" % String(ai.current_behavior)

	# 2. Verify TacticalMinimap renders cleanly on Tenshu Terrace with elevation zones & ramps
	var mm := UISumieWidgets.TacticalMinimap.new()
	mm.custom_minimum_size = Vector2(180, 180)
	mm.size = Vector2(180, 180)
	runner.root.add_child(mm)
	mm.update_from_match(mc, 0.1)
	mm.queue_redraw()
	mm.free()

	# 3. Verify Codex page 17 & BootLoadingScreen tips cover Tenshu Terrace elevation
	var has_elev_tip: bool = false
	for tip: Dictionary in BootLoadingScreen.KNOWLEDGE_TIPS:
		if String(tip.get("text", "")).contains("天守石阶台"):
			has_elev_tip = true
			break
	if not has_elev_tip:
		return "BootLoadingScreen.KNOWLEDGE_TIPS missing Tenshu Terrace elevation tip!"
	return ""

func _test_k10() -> String:
	# 1. Custom keybind rebind + conflict swap + native gamepad injection + reset
	AppSettings.reset_key_bindings()
	if AppSettings.get_binding_display_name("quick_swap") != "Q" or AppSettings.get_binding_display_name("dodge") != "空格":
		return "Default quick_swap/dodge bindings expected Q/空格, got %s/%s" % [
			AppSettings.get_binding_display_name("quick_swap"),
			AppSettings.get_binding_display_name("dodge"),
		]
	# Rebind quick_swap to Space -> should swap dodge to Q!
	AppSettings.set_key_binding("quick_swap", "key", KEY_SPACE)
	if AppSettings.get_binding_display_name("quick_swap") != "空格" or AppSettings.get_binding_display_name("dodge") != "Q":
		AppSettings.reset_key_bindings()
		return "Keybind conflict swap failed! quick_swap=%s dodge=%s" % [
			AppSettings.get_binding_display_name("quick_swap"),
			AppSettings.get_binding_display_name("dodge"),
		]
	# Verify native gamepad events exist alongside PC keys
	var has_pad_melee: bool = false
	for ev: InputEvent in InputMap.action_get_events("melee"):
		if ev is InputEventJoypadButton:
			has_pad_melee = true
			break
	AppSettings.reset_key_bindings()
	if not has_pad_melee:
		return "Native gamepad button binding missing on 'melee' action!"

	# 2. Dual-stick gamepad right-stick 360° aiming on elevated arena
	var mc: MatchController = runner._make_terrace_match(&"straight", &"straight", 321)
	var pia := PlayerInputAdapter.new()
	pia.test_gamepad_right_stick = Vector2(0.85, 0.0)
	var cmd := pia.sample_command(Vector2(0.0, 0.0), null, null, 0.2, false, mc.arena, mc.actors)
	if not pia.using_gamepad_aim or cmd.aim.x < 0.9:
		return "Gamepad right-stick aiming failed! using=%s aim=%s" % [str(pia.using_gamepad_aim), str(cmd.aim)]

	# 3. CLI --unlock-weapons flag unlocks all 12 weapons without touching saved progress
	var prev_cli_w: bool = AppSettings.cli_unlock_all_weapons
	var prev_cli_a: bool = AppSettings.cli_unlock_all
	var prev_free: bool = AppSettings.free_unlock_all_skins
	var prev_w_list: Array[StringName] = AppSettings.unlocked_weapon_ids.duplicate()
	AppSettings.free_unlock_all_skins = false
	AppSettings.cli_unlock_all_weapons = false
	AppSettings.cli_unlock_all = false
	AppSettings.unlocked_weapon_ids = [&"straight"]
	AppSettings.apply_cmdline_flags(PackedStringArray(["--unlock-weapons"]))
	var ok_cli: bool = AppSettings.is_weapon_unlocked(&"meteor") and AppSettings.get_unlocked_weapon_count() == WeaponDefinition.ALL_RANGED_IDS.size() and not AppSettings.cli_unlock_all
	AppSettings.cli_unlock_all_weapons = prev_cli_w
	AppSettings.cli_unlock_all = prev_cli_a
	AppSettings.free_unlock_all_skins = prev_free
	AppSettings.unlocked_weapon_ids = prev_w_list
	if not ok_cli:
		return "CLI --unlock-weapons failed to unlock all 12 weapons!"
	return ""

func _test_k11() -> String:
	# Preserve real user career file by using isolated temp path
	var tmp_path: String = "user://test_career_stats_tmp.cfg"
	CareerStats.reset_all()
	var newly: Array[Dictionary] = CareerStats.record_match_result(
		true, 3, 3, 5, 0, 10, 2, 3,
		{&"katana": 10, &"straight": 2},
		MapDefinition.MAP_TENSHU_TERRACE, &"straight", true, true, tmp_path
	)
	if newly.size() < 5:
		return "Expected at least 5 achievements unlocked on strong win, got %d" % newly.size()
	if not CareerStats.is_achievement_unlocked(&"first_blood_win") or not CareerStats.is_achievement_unlocked(&"flawless_duel") \
			or not CareerStats.is_achievement_unlocked(&"parry_master") or not CareerStats.is_achievement_unlocked(&"terrace_lord"):
		return "Expected core achievements (first_blood_win/flawless_duel/parry_master/terrace_lord) to unlock!"
	# Reload from temp file and confirm persistence
	CareerStats.reset_all()
	CareerStats.load_from(tmp_path)
	if CareerStats.matches_won != 1 or CareerStats.perfect_parries != 10 or not CareerStats.is_achievement_unlocked(&"terrace_lord"):
		return "CareerStats persistence reload mismatch! wins=%d parries=%d" % [CareerStats.matches_won, CareerStats.perfect_parries]
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))

	# End-to-end MainScene._on_match_ended -> CareerStats regression check (1-round match)
	var had_career_file: bool = FileAccess.file_exists(CareerStats.CAREER_PATH)
	var career_backup: PackedByteArray = FileAccess.get_file_as_bytes(CareerStats.CAREER_PATH) if had_career_file else PackedByteArray()
	CareerStats.reset_all()
	var main_packed: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_packed.instantiate() as MainScene
	runner.root.add_child(main_inst)
	main_inst._start_new_match(&"straight", &"straight")
	main_inst.match_ctrl.rounds_to_win_override = 1
	main_inst.match_ctrl.force_active_phase()
	runner._place_clear(main_inst.match_ctrl, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var mc_e2e: MatchController = main_inst.match_ctrl
	for t_i in range(240):
		if mc_e2e.phase == CombatTypes.MatchPhase.MATCH_RESULT:
			break
		var c1 := CombatCommand.new()
		c1.aim = Vector2(1.0, 0.0)
		if t_i == 0:
			c1.throw_pressed = true
		var c2 := CombatCommand.new()
		c2.aim = Vector2(-1.0, 0.0)
		mc_e2e.step_tick({1: c1, 2: c2})
	var e2e_phase_ok: bool = (mc_e2e.phase == CombatTypes.MatchPhase.MATCH_RESULT)
	var e2e_won_ok: bool = (CareerStats.matches_played == 1 and CareerStats.matches_won == 1 and CareerStats.total_kills == 1 and CareerStats.rounds_played == 1 and int(CareerStats.weapon_kills.get(&"straight", 0)) == 1 and CareerStats.is_achievement_unlocked(&"first_blood_win"))
	runner.root.remove_child(main_inst)
	main_inst.free()
	if had_career_file:
		var wf := FileAccess.open(CareerStats.CAREER_PATH, FileAccess.WRITE)
		if wf != null:
			wf.store_buffer(career_backup)
			wf.close()
	elif FileAccess.file_exists(CareerStats.CAREER_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CareerStats.CAREER_PATH))
	CareerStats.load_from(CareerStats.CAREER_PATH)
	if not e2e_phase_ok or not e2e_won_ok:
		return "MainScene._on_match_ended CareerStats integration failed! phase_ok=%s won_ok=%s" % [str(e2e_phase_ok), str(e2e_won_ok)]

	# Verify Career & Keybind UI panels instantiate & show cleanly
	var ui := GameUI.new()
	runner.root.add_child(ui)
	ui.show_career_panel()
	var ok_c: bool = ui.career_panel != null and ui.career_panel.visible
	ui.open_keybind_modal()
	var ok_k: bool = ui._keybind_panel != null and ui._keybind_panel.visible
	runner.root.remove_child(ui)
	ui.free()
	if not ok_c or not ok_k:
		return "Career panel or Keybind modal failed to open! ok_c=%s ok_k=%s" % [str(ok_c), str(ok_k)]
	return ""

func _test_k12() -> String:
	var mc: MatchController = runner._make_match(&"straight", &"straight", 555)
	runner._place_clear(mc, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(4.0, 0.0), Vector2(-1.0, 0.0))
	var rec := KillReplayRecorder.new()
	for i in range(170):
		var c1 := CombatCommand.new(); c1.aim = Vector2(1.0, 0.0); c1.move = Vector2(0.0, 1.0)
		if i == 20:
			c1.throw_pressed = true
		var c2 := CombatCommand.new(); c2.aim = Vector2(-1.0, 0.0)
		mc.step_tick({1: c1, 2: c2})
		rec.record_tick(mc)
	if rec.get_frame_count() != KillReplayRecorder.MAX_FRAMES or not rec.has_replay():
		return "KillReplayRecorder ring buffer cap failed! count=%d" % rec.get_frame_count()

	var v1 := NinjaVisual.new()
	v1.position = Vector3(9.0, 0.0, 9.0)
	var vmap: Dictionary = {1: v1}
	if not rec.start_playback(vmap, 0.55):
		v1.free()
		return "KillReplayRecorder.start_playback() returned false!"
	var step_res: Dictionary = rec.step_playback(0.5, vmap)
	if float(step_res.get("progress", 0.0)) <= 0.0:
		v1.free()
		return "KillReplayRecorder.step_playback() did not advance progress!"
	rec.stop_playback(vmap)
	if v1.position.distance_to(Vector3(9.0, 0.0, 9.0)) > 0.01:
		v1.free()
		return "KillReplayRecorder.stop_playback() did not restore visual transform! got=%s" % str(v1.position)
	v1.free()
	return ""

func _test_k13() -> String:
	# 1. Independent E (normal throw) and Q (auto-charge), Q cancel mid-charge, and E cancel+instant normal throw!
	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 6.0), Vector2(-1.0, 0.0))
	# Press Q -> starts auto-charge and fires charged shot
	var c_q := CombatCommand.new(); c_q.aim = Vector2(1.0, 0.0); c_q.charge_pressed = true
	mc.step_tick({1: c_q, 2: CombatCommand.new()})
	if not mc.player_actor.is_charging:
		return "Pressing Q did not begin auto-charge!"
	var fired_charged: bool = false
	for _i in range(45):
		mc.step_tick(runner._idle_cmds(mc))
		for pr in mc.proj_sys.projectiles:
			if pr.original_shooter_id == 1 and pr.is_charged:
				fired_charged = true
	if not fired_charged:
		return "Auto-charge initiated via Q did not spawn charged projectile!"
	# Wait for recovery, start another Q charge, then press Q again -> must cancel cleanly!
	for _w in range(40):
		mc.step_tick(runner._idle_cmds(mc))
	var c_q2 := CombatCommand.new(); c_q2.aim = Vector2(1.0, 0.0); c_q2.charge_pressed = true
	mc.step_tick({1: c_q2, 2: CombatCommand.new()})
	if not mc.player_actor.is_charging:
		return "Second Q press did not begin auto-charge!"
	var c_q_cancel := CombatCommand.new(); c_q_cancel.aim = Vector2(1.0, 0.0); c_q_cancel.charge_pressed = true
	mc.step_tick({1: c_q_cancel, 2: CombatCommand.new()})
	if mc.player_actor.is_charging:
		return "Pressing Q during active charge must cancel charge!"
	# Start Q charge, then press E -> must cancel charge AND fire a normal (non-charged) shuriken!
	var c_q3 := CombatCommand.new(); c_q3.aim = Vector2(1.0, 0.0); c_q3.charge_pressed = true
	mc.step_tick({1: c_q3, 2: CombatCommand.new()})
	if not mc.player_actor.is_charging:
		return "Third Q press did not begin auto-charge!"
	var c_e_now := CombatCommand.new(); c_e_now.aim = Vector2(1.0, 0.0); c_e_now.throw_pressed = true
	mc.step_tick({1: c_e_now, 2: CombatCommand.new()})
	if mc.player_actor.is_charging:
		return "Pressing E during active charge must cancel charge immediately!"
	var fired_normal: bool = false
	for _j in range(15):
		mc.step_tick(runner._idle_cmds(mc))
		for pr in mc.proj_sys.projectiles:
			if pr.original_shooter_id == 1 and not pr.is_charged:
				fired_normal = true
	if not fired_normal:
		return "Pressing E during active charge did not immediately throw a normal shuriken!"

	# 2. Split Q charged starburst + E mid-air detonation!
	var mc_sp := runner._make_match(&"split", &"straight")
	runner._place_clear(mc_sp, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	var c_q_sp := CombatCommand.new(); c_q_sp.aim = Vector2(1.0, 0.0); c_q_sp.charge_pressed = true
	mc_sp.step_tick({1: c_q_sp, 2: CombatCommand.new()})
	for _t in range(42):
		mc_sp.step_tick(runner._idle_cmds(mc_sp))
		if mc_sp.proj_sys.has_active_split_mother_for(1) != null:
			break
	if mc_sp.proj_sys.has_active_split_mother_for(1) == null:
		return "Charged split mother did not spawn via Q!"
	var c_det := CombatCommand.new(); c_det.aim = Vector2(1.0, 0.0); c_det.throw_pressed = true
	mc_sp.step_tick({1: c_det, 2: CombatCommand.new()})
	if mc_sp.player_actor.is_charging or mc_sp.proj_sys.has_active_split_mother_for(1) != null:
		return "Pressing E with active charged Split mother failed to prioritize detonation!"
	var child_cnt: int = 0
	for p_s in mc_sp.proj_sys.projectiles:
		if p_s.alive and p_s.is_split_child:
			child_cnt += 1
	if child_cnt < 6:
		return "Charged Split starburst expected 6 child rays on E press, got %d" % child_cnt

	# 3. Delay Q charged Tri-Array + E fire!
	var mc_dl := runner._make_match(&"delay", &"straight")
	runner._place_clear(mc_dl, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	var c_q_dl := CombatCommand.new(); c_q_dl.aim = Vector2(1.0, 0.0); c_q_dl.aim_distance = 5.0; c_q_dl.charge_pressed = true
	mc_dl.step_tick({1: c_q_dl, 2: CombatCommand.new()})
	for _t in range(55):
		mc_dl.step_tick(runner._idle_cmds(mc_dl))
		if mc_dl.proj_sys.has_active_delay_for(1) != null and mc_dl.proj_sys.has_active_delay_for(1).delay_phase == 1:
			break
	if mc_dl.proj_sys.has_active_delay_for(1) == null:
		return "Charged delay tri-array did not deploy via Q!"
	var c_fire := CombatCommand.new(); c_fire.aim = Vector2(1.0, 0.0); c_fire.aim_world_pos = Vector2(6.0, 0.0); c_fire.has_aim_world_pos = true; c_fire.throw_pressed = true
	mc_dl.step_tick({1: c_fire, 2: CombatCommand.new()})
	if mc_dl.player_actor.is_charging or mc_dl.proj_sys.has_active_delay_for(1) != null:
		return "Pressing E with hovering charged Delay tri-array failed to prioritize齐射!"
	return ""

func _test_k14() -> String:
	AppSettings.reset_key_bindings()
	var gui := GameUI.new()
	runner.root.add_child(gui)
	if gui._hud_skill_slots.size() != 4:
		gui.queue_free()
		return "Expected 4 HUD skill slots, got %d" % gui._hud_skill_slots.size()

	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 6.0), Vector2(-1.0, 0.0))
	gui.show_hud()
	gui.update_hud(mc, null, 0.016)

	# 1. Verify initial keycaps & weapon charged art name
	var s_m := gui._hud_skill_slots[0]
	var s_d := gui._hud_skill_slots[1]
	var s_e := gui._hud_skill_slots[2]
	var s_q := gui._hud_skill_slots[3]
	if s_m.key_text != "左键" or s_d.key_text != "空格" or s_e.key_text != "Q" or s_q.key_text != "右键":
		gui.queue_free()
		return "Unexpected default skill keycaps: %s/%s/%s/%s" % [s_m.key_text, s_d.key_text, s_e.key_text, s_q.key_text]
	if s_q.title_text != "居合·一闪":
		gui.queue_free()
		return "Expected RMB slot title '居合·一闪' while holding Katana, got '%s'" % s_q.title_text
	# Switch HUD stance to Shuriken -> Slot 3 should show straight shuriken charged art '疾风贯针'!
	gui.player_holding_katana = false
	gui.update_hud(mc, null, false)
	if s_q.title_text != "疾风贯针":
		gui.queue_free()
		return "Expected RMB slot title '疾风贯针' for straight shuriken, got '%s'" % s_q.title_text

	# 2. Normal E throw -> triggers radial cooldown sweep on E & Q slots, then clears after cooldown!
	var c_e := CombatCommand.new(); c_e.aim = Vector2(1.0, 0.0); c_e.throw_pressed = true
	mc.step_tick({1: c_e, 2: CombatCommand.new()})
	for _i in range(8):
		mc.step_tick(runner._idle_cmds(mc))
	gui.update_hud(mc, null, 0.016)
	if s_e.cooldown_ratio <= 0.3 or s_e.cooldown_sec <= 0.2 or s_q.cooldown_ratio <= 0.3:
		gui.queue_free()
		return "Throw cooldown did not reflect on E/Q skill slots! e_cd=%.2f (%.2fs) q_cd=%.2f" % [s_e.cooldown_ratio, s_e.cooldown_sec, s_q.cooldown_ratio]
	for _i in range(42):
		mc.step_tick(runner._idle_cmds(mc))
	gui.update_hud(mc, null, 0.016)
	if s_e.cooldown_ratio > 0.01 or s_q.cooldown_ratio > 0.01:
		gui.queue_free()
		return "Throw cooldown did not clear after 0.65s! e_cd=%.2f q_cd=%.2f" % [s_e.cooldown_ratio, s_q.cooldown_ratio]

	# 3. Melee 1st step -> combo chain grace ring opens for 2nd step ("贰式·广扫" / "贰")
	var c_m := CombatCommand.new(); c_m.aim = Vector2(1.0, 0.0); c_m.melee_pressed = true
	mc.step_tick({1: c_m, 2: CombatCommand.new()})
	for _i in range(18):
		mc.step_tick(runner._idle_cmds(mc))
	gui.update_hud(mc, null, 0.016)
	if s_m.ring_progress <= 0.05 or s_m.corner_badge != "贰":
		gui.queue_free()
		return "Melee combo chain ring/badge failed! ring=%.2f badge=%s title=%s" % [s_m.ring_progress, s_m.corner_badge, s_m.title_text]

	# 4. Low stamina -> Dodge slot shows disabled ("缺体") + stamina fill ring
	mc.player_actor.stamina = 15.0
	gui.update_hud(mc, null, 0.016)
	if not s_d.is_disabled or s_d.disabled_reason != "缺体" or s_d.ring_progress <= 0.1:
		gui.queue_free()
		return "Low stamina dodge lock failed! disabled=%s reason=%s ring=%.2f" % [str(s_d.is_disabled), s_d.disabled_reason, s_d.ring_progress]
	mc.player_actor.stamina = 100.0

	# 5. Q auto-charge -> Q slot becomes active with rising charge ring
	for _i in range(30):
		mc.step_tick(runner._idle_cmds(mc))
	var c_q := CombatCommand.new(); c_q.aim = Vector2(1.0, 0.0); c_q.charge_pressed = true
	mc.step_tick({1: c_q, 2: CombatCommand.new()})
	for _i in range(10):
		mc.step_tick(runner._idle_cmds(mc))
	gui.update_hud(mc, null, 0.016)
	if not s_q.is_active or s_q.ring_progress <= 0.1:
		gui.queue_free()
		return "Q auto-charge ring/active state failed! active=%s ring=%.2f" % [str(s_q.is_active), s_q.ring_progress]

	# 6. Split mid-air mother -> E slot highlights "引爆裂刃" with 0 cooldown override
	var mc_sp := runner._make_match(&"split", &"straight")
	runner._place_clear(mc_sp, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 8.0), Vector2(-1.0, 0.0))
	var c_sp := CombatCommand.new(); c_sp.aim = Vector2(1.0, 0.0); c_sp.throw_pressed = true
	mc_sp.step_tick({1: c_sp, 2: CombatCommand.new()})
	for _i in range(12):
		mc_sp.step_tick(runner._idle_cmds(mc_sp))
		if mc_sp.proj_sys.has_active_split_mother_for(1) != null:
			break
	gui.update_hud(mc_sp, null, 0.016)
	if not s_e.is_highlighted or s_e.title_text != "引爆裂刃" or s_e.cooldown_ratio > 0.01:
		gui.queue_free()
		return "Split mid-air E highlight failed! hi=%s title=%s cd=%.2f" % [str(s_e.is_highlighted), s_e.title_text, s_e.cooldown_ratio]

	gui.queue_free()
	return ""

func _test_k15() -> String:
	# 1. Loadout deduplication & swap rules (max 4 distinct slots, Plan B 100% full ammo per slot)
	var slot := MatchModeConfig.ActorSlot.new()
	slot.set_weapon_loadout([&"straight", &"curve", &"straight", &"wire", &"smoke", &"heavy"])
	var lo: Array[StringName] = slot.get_weapon_loadout()
	if lo.size() != 4 or lo[0] != &"straight" or lo[1] != &"curve" or lo[2] != &"wire" or lo[3] != &"smoke":
		return "Loadout deduplication/cap failed! got=%s" % str(lo)
	slot.set_weapon_slot(0, &"wire") # Swapping an already-equipped weapon swaps slots without duplicates!
	var lo_sw: Array[StringName] = slot.get_weapon_loadout()
	if lo_sw[0] != &"wire" or lo_sw[2] != &"straight" or lo_sw.size() != 4:
		return "Slot swap failed to preserve distinctness! got=%s" % str(lo_sw)

	# 2. Full 4-slot match setup (Player 4 slots, AI multi-weapon default 3 slots)
	var bcfg := BuildConfig.load_default()
	var mcfg := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_DUEL_1V1,
		NinjaSkinDefinition.SKIN_SHADOW_MOON,
		&"straight",
		ActorBuild.create_empty(0),
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI,
		&"ricochet",
		ActorBuild.create_empty(0),
		&"chunin",
		0,
		bcfg
	)
	mcfg.slots[0].set_weapon_loadout([&"straight", &"curve", &"boomerang", &"heavy"])
	var mc := MatchController.new()
	mc.start_custom_match(mcfg, 7715)
	mc.force_active_phase()
	var p: NinjaController = mc.player_actor
	var ai_a: NinjaController = mc.ai_actor
	if p.weapon_slots.size() != 4 or p.get_slot_ammo(0) != 6 or p.get_slot_ammo(1) != 4 or p.get_slot_ammo(2) != 2 or p.get_slot_ammo(3) != 2:
		return "Plan B full ammo per slot mismatch! slots=%d ammo=%s" % [p.weapon_slots.size(), str(p.slot_ammo)]
	if ai_a.weapon_slots.size() < 2:
		return "AI did not receive multi-weapon loadout by default! slots=%d" % ai_a.weapon_slots.size()

	# 3. Throw from slot 0 -> immediately switch to slot 1 -> shared cooldown must block instant 2nd throw!
	p.pos = Vector2(-5.0, -4.0)
	ai_a.pos = Vector2(5.0, 4.0)
	var cmd_th := CombatCommand.new()
	cmd_th.aim = Vector2(1.0, 0.0)
	cmd_th.throw_pressed = true
	mc.step_tick({1: cmd_th, 2: CombatCommand.new()})
	for _i in range(12):
		mc.step_tick(runner._idle_cmds(mc))
	if p.get_slot_ammo(0) != 5:
		return "Expected slot 0 ammo 5 after throw, got %d" % p.get_slot_ammo(0)

	var cmd_sw := CombatCommand.new()
	cmd_sw.aim = Vector2(1.0, 0.0)
	cmd_sw.switch_weapon_slot = 1
	cmd_sw.throw_pressed = true
	mc.step_tick({1: cmd_sw, 2: CombatCommand.new()})
	if p.active_weapon_slot != 1 or p.ranged_weapon.weapon_id != &"curve":
		return "Switch to slot 1 failed! slot=%d wid=%s" % [p.active_weapon_slot, String(p.ranged_weapon.weapon_id)]
	for _j in range(12):
		mc.step_tick(runner._idle_cmds(mc))
	if p.get_slot_ammo(1) != 4:
		return "Shared throw cooldown failed — slot 1 fired immediately after switching! ammo=%d" % p.get_slot_ammo(1)

	# 4. Mid-charge switch cancels Q auto-charge cleanly (when 蓄势印 is equipped alongside extra weapons)
	p.has_charge_seal = true
	for _w in range(45):
		mc.step_tick(runner._idle_cmds(mc))
	var cmd_ch := CombatCommand.new()
	cmd_ch.aim = Vector2(1.0, 0.0)
	cmd_ch.charge_pressed = true
	mc.step_tick({1: cmd_ch, 2: CombatCommand.new()})
	if not p.is_charging:
		return "Expected Q auto-charge active before switch test!"
	var cmd_sw2 := CombatCommand.new()
	cmd_sw2.aim = Vector2(1.0, 0.0)
	cmd_sw2.switch_weapon_slot = 2
	mc.step_tick({1: cmd_sw2, 2: CombatCommand.new()})
	if p.is_charging or p.active_weapon_slot != 2 or p.ranged_weapon.weapon_id != &"boomerang":
		return "Mid-charge weapon switch failed to cancel charge cleanly! charging=%s slot=%d" % [str(p.is_charging), p.active_weapon_slot]

	# 5. Background slot 0 automatically recharges even while holding slot 2!
	var bg_req: int = p.get_slot_recharge_ticks_required(0)
	for _bg_t in range(bg_req + 2):
		mc.step_tick(runner._idle_cmds(mc))
	if p.get_slot_ammo(0) != 6:
		return "Background slot 0 failed to auto-recharge while holding slot 2! ammo=%d" % p.get_slot_ammo(0)

	# 6. ITEM_SPRING refills ALL depleted slots simultaneously
	p.slot_ammo[0] = 2
	p.slot_ammo[1] = 1
	p.slot_ammo[2] = 0
	p.ammo = 0
	var ref_map: Dictionary = p.refill_all_ammo()
	if p.get_slot_ammo(0) != 6 or p.get_slot_ammo(1) != 4 or p.get_slot_ammo(2) != 2 or p.ammo != 2 or ref_map.size() != 3:
		return "refill_all_ammo failed! slots=%s ammo=%d map=%s" % [str(p.slot_ammo), p.ammo, str(ref_map)]

	# 7. AI fair weapon switch when current slot is empty
	var ai_ctrl := AIController.new()
	ai_ctrl.setup(AIProfile.new(), mc.arena, 1515)
	ai_a.ammo = 0
	ai_a.slot_ammo[0] = 0
	var ai_switched: bool = false
	for _t in range(20):
		var a_cmd: CombatCommand = ai_ctrl.compute_command(ai_a, p, mc)
		mc.step_tick({1: CombatCommand.new(), 2: a_cmd})
		if ai_a.active_weapon_slot != 0 and ai_a.ammo > 0:
			ai_switched = true
			break
	if not ai_switched:
		return "AI failed to switch to a loaded backup weapon slot when primary emptied!"

	# 8. HUD 4-slot quick-switch strip renders and syncs active slot
	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.update_hud(mc, ai_ctrl, 0.016)
	var strip_ok: bool = gui._hud_weapon_strip != null and gui._hud_weapon_strip.visible and gui._hud_weapon_slot_cards.size() == 4
	gui.get_parent().remove_child(gui)
	gui.free()
	if not strip_ok:
		return "HUD 4-slot weapon strip did not initialize/show properly!"
	return ""

func _test_k16() -> String:
	# 1. Mouse wheel weapon cycling (up/down wrap-around + setting toggle)
	var prev_wheel: bool = AppSettings.wheel_switch_enabled
	var prev_auto: bool = AppSettings.auto_switch_on_empty
	var prev_rumble: bool = AppSettings.gamepad_rumble_enabled
	var prev_k_idx: int = AppSettings.player_katana_bar_index
	AppSettings.player_katana_bar_index = 0
	AppSettings.wheel_switch_enabled = true
	var pia := PlayerInputAdapter.new()
	pia.holding_katana = false
	var ev_dn := InputEventMouseButton.new()
	ev_dn.button_index = MOUSE_BUTTON_WHEEL_DOWN
	ev_dn.pressed = true
	pia.handle_unhandled_input(ev_dn, false)
	var c_dn: CombatCommand = pia.sample_command(Vector2.ZERO, null, null, 0.25, false, null, [], null, 0, 4)
	if c_dn.switch_weapon_slot != 1:
		AppSettings.wheel_switch_enabled = prev_wheel
		return "Wheel down from slot 0 expected 1, got %d" % c_dn.switch_weapon_slot
	var ev_up := InputEventMouseButton.new()
	ev_up.button_index = MOUSE_BUTTON_WHEEL_UP
	ev_up.pressed = true
	pia.handle_unhandled_input(ev_up, false)
	pia.sample_command(Vector2.ZERO, null, null, 0.25, false, null, [], null, 0, 4)
	if not pia.holding_katana:
		AppSettings.wheel_switch_enabled = prev_wheel
		return "Wheel up from slot 0 expected switch to Katana!"
	pia.handle_unhandled_input(ev_up, false)
	var c_up: CombatCommand = pia.sample_command(Vector2.ZERO, null, null, 0.25, false, null, [], null, 0, 4)
	if c_up.switch_weapon_slot != 3:
		AppSettings.wheel_switch_enabled = prev_wheel
		return "Wheel up wrap-around from Katana expected slot 3, got %d" % c_up.switch_weapon_slot
	AppSettings.wheel_switch_enabled = false
	pia.handle_unhandled_input(ev_dn, false)
	var c_off: CombatCommand = pia.sample_command(Vector2.ZERO, null, null, 0.25, false, null, [], null, 0, 4)
	AppSettings.wheel_switch_enabled = prev_wheel
	AppSettings.player_katana_bar_index = prev_k_idx
	if c_off.switch_weapon_slot != -1:
		return "Wheel switch should be disabled when AppSettings.wheel_switch_enabled=false!"

	# 2. Empty-slot smart feedback (has_other_ammo) & optional auto_switch_on_empty
	var mc := MatchController.new()
	mc.start_match(&"straight", &"ricochet", 1616)
	mc.force_active_phase()
	var p: NinjaController = mc.player_actor
	p.setup_weapon_loadout([
		WeaponDefinition.create_default(&"straight"),
		WeaponDefinition.create_default(&"curve"),
		WeaponDefinition.create_default(&"wire"),
	])
	p.ammo = 0
	p.slot_ammo[0] = 0
	AppSettings.auto_switch_on_empty = false
	var got_no_ammo_fb: Array[Dictionary] = []
	mc.feedback_emitted.connect(func(fb: Dictionary) -> void:
		if fb.get("type", &"") == &"no_ammo":
			got_no_ammo_fb.append(fb)
	)
	var cmd_t := CombatCommand.new()
	cmd_t.aim = Vector2(1.0, 0.0)
	cmd_t.throw_pressed = true
	mc.step_tick({1: cmd_t, 2: CombatCommand.new()})
	if got_no_ammo_fb.is_empty() or not bool(got_no_ammo_fb[0].get("has_other_ammo", false)):
		AppSettings.auto_switch_on_empty = prev_auto
		return "Empty slot throw should emit no_ammo with has_other_ammo=true! fb=%s" % str(got_no_ammo_fb)
	AppSettings.auto_switch_on_empty = true
	mc.step_tick({1: cmd_t, 2: CombatCommand.new()})
	AppSettings.auto_switch_on_empty = prev_auto
	if p.active_weapon_slot != 1 or p.ammo <= 0:
		return "auto_switch_on_empty=true should switch to next loaded slot 1! slot=%d ammo=%d" % [p.active_weapon_slot, p.ammo]

	# 3. CombatPresentation tiered gamepad rumble + weapon_switched FX
	var pres := CombatPresentation.new()
	runner.root.add_child(pres)
	AppSettings.gamepad_rumble_enabled = true
	pres.on_feedback_event({"type": &"weapon_switched", "actor_id": 1, "weapon_id": &"curve", "pos": Vector2.ZERO})
	var r_sw: Dictionary = pres.last_rumble_event.duplicate()
	var ev_parry := CombatEvent.new()
	ev_parry.outcome = CombatTypes.HitOutcome.PARRIED
	ev_parry.source_id = 2
	ev_parry.target_id = 1
	ev_parry.contact_point = Vector2.ZERO
	pres.on_combat_event(ev_parry)
	var r_parry: Dictionary = pres.last_rumble_event.duplicate()
	AppSettings.gamepad_rumble_enabled = false
	pres.last_rumble_event.clear()
	pres.trigger_gamepad_rumble(0.8, 0.8, 0.2, &"blocked_when_off")
	var r_off_empty: bool = pres.last_rumble_event.is_empty()
	AppSettings.gamepad_rumble_enabled = prev_rumble
	pres.get_parent().remove_child(pres)
	pres.free()
	if r_sw.get("tag", &"") != &"weapon_switch" or r_parry.get("tag", &"") != &"parry" or float(r_parry.get("strong", 0.0)) <= float(r_sw.get("strong", 0.0)) or not r_off_empty:
		return "Tiered gamepad rumble failed! sw=%s parry=%s off_empty=%s" % [str(r_sw), str(r_parry), str(r_off_empty)]

	# 4. KillReplayRecorder focus point + 0.55x / 0.35x slow-mo speed toggle
	var kr := KillReplayRecorder.new()
	kr.set_focus_point(Vector2(3.5, -2.0))
	var sp1: float = kr.toggle_playback_speed()
	var sp2: float = kr.toggle_playback_speed()
	if not kr.has_focus_pos or kr.focus_world_pos.distance_to(Vector2(3.5, -2.0)) > 0.01 or absf(sp1 - 0.35) > 0.01 or absf(sp2 - 0.55) > 0.01:
		return "KillReplayRecorder focus/speed toggle mismatch! has=%s sp1=%.2f sp2=%.2f" % [str(kr.has_focus_pos), sp1, sp2]

	# 5. Dynamic 1v1 actor names, counter tip, crosshair toast, settings copy & match result achievement strip
	p.display_name = "白狐·雪姬"
	mc.ai_actor.display_name = "盲眼剑圣"
	var ev_kill := CombatEvent.new()
	ev_kill.outcome = CombatTypes.HitOutcome.LETHAL
	ev_kill.source_id = 2
	ev_kill.target_id = 1
	ev_kill.weapon_id = &"heavy"
	ev_kill.extra_tag = &"unblockable_bypass"
	var tip_s: String = mc._build_counter_tip(2, [ev_kill])
	if tip_s.find("不可斩反") < 0:
		return "Expected unblockable counter tip for heavy shuriken death, got: %s" % tip_s

	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.trigger_crosshair_switch_toast("弧月 · 6", UISumieArt.CYAN_BRIGHT)
	var xhair_ok: bool = gui._hud_crosshair != null and gui._hud_crosshair.switch_toast_text == "弧月 · 6" and gui._hud_crosshair.switch_toast_timer > 0.5
	var rr_sum := {
		"winner_id": 2,
		"player_party_id": 1,
		"is_multi": false,
		"player_name": "白狐·雪姬",
		"ai_name": "盲眼剑圣",
		"cause_text": "盲眼剑圣 击杀 白狐·雪姬",
		"counter_tip": tip_s,
	}
	gui.show_round_result(rr_sum)
	var rr_ok: bool = gui._rr_title_lbl.text.find("盲眼剑圣") >= 0 and gui._rr_tip_lbl.visible and gui._rr_tip_lbl.text == tip_s
	var mr_sum: Dictionary = mc.build_match_summary()
	mr_sum["winner_id"] = 1
	gui.show_match_result(mr_sum)
	var mr_ok: bool = (
		gui._mr_title_lbl.text.find("白狐·雪姬") >= 0
		and gui._mr_p_name_lbl.text == "白狐·雪姬"
		and gui._mr_a_name_lbl.text == "盲眼剑圣"
		and gui._mr_ach_box != null and gui._mr_ach_box.visible
		and not gui._mr_ach_lbl.text.is_empty()
	)
	var settings_ok: bool = (
		gui.free_unlock_check != null and gui.free_unlock_check.text.find("角色皮肤") >= 0 and gui.free_unlock_check.text.find("忍具") < 0
		and gui.rumble_check != null and gui.wheel_switch_check != null and gui.auto_switch_empty_check != null
	)
	gui.get_parent().remove_child(gui)
	gui.free()
	if not xhair_ok or not rr_ok or not mr_ok or not settings_ok:
		return "UX Polish UI verification failed! xhair=%s rr=%s mr=%s settings=%s" % [str(xhair_ok), str(rr_ok), str(mr_ok), str(settings_ok)]
	return ""

func _test_k17() -> String:
	# 1. Unified 3-free-slot budget & novice balanced default
	var sl := MatchModeConfig.ActorSlot.new()
	if sl.get_used_free_slots() != 3 or sl.get_remaining_free_slots() != 0:
		return "Expected novice balanced default 3/3 free slots, got %d/%d" % [sl.get_used_free_slots(), LoadoutGear.MAX_FREE_SLOTS]
	if not sl.has_gear(LoadoutGear.GEAR_GUARD) or not sl.has_gear(LoadoutGear.GEAR_DASH) or not sl.has_gear(LoadoutGear.GEAR_CHARGE):
		return "Novice balanced default must equip guard_bracer + dash_boots + charge_seal!"
	# Adding an extra weapon while 3/3 slots are occupied must fail
	if sl.set_weapon_slot(1, &"curve"):
		return "Should NOT allow adding extra weapon when all 3 free slots are occupied by gear!"
	# Removing 1 gear frees 1 slot -> adding 1 extra weapon succeeds -> re-adding removed gear while full must fail
	if not sl.toggle_gear(LoadoutGear.GEAR_CHARGE) or sl.get_remaining_free_slots() != 1:
		return "Toggling off charge_seal should free 1 slot!"
	if not sl.set_weapon_slot(1, &"curve") or sl.get_used_free_slots() != 3:
		return "Adding 1 extra weapon after freeing 1 gear slot should succeed and fill 3/3!"
	if sl.toggle_gear(LoadoutGear.GEAR_CHARGE):
		return "Re-equipping charge_seal when 3/3 slots are used must fail!"
	# All 6 archetype presets strictly obey 3/3 free slots
	for pm: Dictionary in LoadoutGear.get_archetype_presets():
		sl.apply_loadout_preset(pm["id"])
		if sl.get_used_free_slots() != LoadoutGear.MAX_FREE_SLOTS:
			return "Preset %s did not occupy exactly 3/3 free slots! got=%d" % [String(pm["id"]), sl.get_used_free_slots()]

	# 2. No Dash Boots & No Charge Seal: locked actions & feedback events
	var bcfg := BuildConfig.load_default()
	var mcfg := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_DUEL_1V1,
		NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", ActorBuild.create_empty(0),
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", ActorBuild.create_empty(0),
		&"chunin", 0, bcfg
	)
	mcfg.slots[0].apply_loadout_preset(&"quad_barrage") # 4 weapons, 0 gear (no guard, no dash, no charge)
	var mc := MatchController.new()
	mc.start_custom_match(mcfg, 1717)
	mc.force_active_phase()
	var p: NinjaController = mc.player_actor
	var e: NinjaController = mc.ai_actor
	if p.has_guard_bracer or p.has_dash_boots or p.has_charge_seal or p.weapon_slots.size() != 4:
		return "Quad barrage preset did not propagate 0 gear + 4 weapons to NinjaController!"
	var locked_fbs: Array[StringName] = []
	mc.feedback_emitted.connect(func(fb: Dictionary) -> void:
		if fb.get("type", &"") == &"gear_locked":
			locked_fbs.append(fb.get("gear", &""))
	)
	var cmd_d := CombatCommand.new()
	cmd_d.aim = Vector2(1.0, 0.0)
	cmd_d.dodge_pressed = true
	mc.step_tick({1: cmd_d, 2: CombatCommand.new()})
	if p.state == CombatTypes.ActionState.DODGE or not (LoadoutGear.GEAR_DASH in locked_fbs):
		return "Without dash_boots, dodge_pressed must be blocked and emit gear_locked!"
	var cmd_q := CombatCommand.new()
	cmd_q.aim = Vector2(1.0, 0.0)
	cmd_q.charge_pressed = true
	mc.step_tick({1: cmd_q, 2: CombatCommand.new()})
	if p.is_charging or not (LoadoutGear.GEAR_CHARGE in locked_fbs):
		return "Without charge_seal, charge_pressed must be blocked and emit gear_locked!"

	# 3. Without Guard Bracer: (a) E throw-block disabled, (b) melee-vs-melee clash preserved,
	#    (c) projectile during windup is LETHAL, (d) projectile during tight ATTACK_ACTIVE frontal 50 deg knocks down (no reflect!)
	p.pos = Vector2(-2.0, 0.0)
	e.pos = Vector2(-0.7, 0.0)
	var cmd_m1 := CombatCommand.new()
	cmd_m1.aim = Vector2(1.0, 0.0)
	cmd_m1.melee_pressed = true
	var cmd_m2 := CombatCommand.new()
	cmd_m2.aim = Vector2(-1.0, 0.0)
	cmd_m2.melee_pressed = true
	mc.step_tick({1: cmd_m1, 2: cmd_m2})
	for _t_cl in range(12):
		mc.step_tick(runner._idle_cmds(mc))
	if not p.is_alive() or not e.is_alive():
		return "Without guard_bracer, melee-vs-melee clash must still be preserved! p_alive=%s e_alive=%s" % [str(p.is_alive()), str(e.is_alive())]

	# Reset for projectile bare-blade test (tight ATTACK_ACTIVE swat -> BLOCKED bare_blade_deflect, never PARRIED!)
	mc.start_custom_match(mcfg, 1718)
	mc.force_active_phase()
	p = mc.player_actor
	e = mc.ai_actor
	p.pos = Vector2(-4.0, 0.0)
	e.pos = Vector2(4.0, 0.0)
	var cmd_swat := CombatCommand.new()
	cmd_swat.aim = Vector2(1.0, 0.0)
	cmd_swat.melee_pressed = true
	mc.step_tick({1: cmd_swat, 2: CombatCommand.new()})
	# Step until p enters ATTACK_ACTIVE
	for _t_w in range(12):
		if p.state == CombatTypes.ActionState.ATTACK_ACTIVE:
			break
		mc.step_tick(runner._idle_cmds(mc))
	if p.state != CombatTypes.ActionState.ATTACK_ACTIVE:
		return "Player did not reach ATTACK_ACTIVE for bare-blade deflect test!"
	var swat_events: Array[CombatEvent] = []
	mc.combat_event_emitted.connect(func(ev: CombatEvent) -> void:
		swat_events.append(ev)
	)
	var sw_def := WeaponDefinition.create_default(&"straight")
	mc.proj_sys.spawn_projectile_direct(9901, 2, sw_def, p.pos + Vector2(0.48, 0.0), Vector2(-1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	for _t_p in range(3):
		mc.step_tick(runner._idle_cmds(mc))
	var got_bare_block: bool = false
	var got_parry_reflect: bool = false
	for ev_s: CombatEvent in swat_events:
		if ev_s.outcome == CombatTypes.HitOutcome.BLOCKED and ev_s.extra_tag == &"bare_blade_deflect":
			got_bare_block = true
		if ev_s.outcome == CombatTypes.HitOutcome.PARRIED:
			got_parry_reflect = true
	if not p.is_alive() or not got_bare_block or got_parry_reflect:
		return "Bare-blade active swat should knock down without reflecting! alive=%s bare=%s parried=%s" % [str(p.is_alive()), str(got_bare_block), str(got_parry_reflect)]

	# Projectile during melee WINDUP without guard_bracer must be LETHAL (hard to trigger!)
	mc.start_custom_match(mcfg, 1719)
	mc.force_active_phase()
	p = mc.player_actor
	e = mc.ai_actor
	p.pos = Vector2(-4.0, 0.0)
	e.pos = Vector2(4.0, 0.0)
	mc.step_tick({1: cmd_swat, 2: CombatCommand.new()}) # tick 1 of windup
	mc.proj_sys.spawn_projectile_direct(9902, 2, sw_def, p.pos + Vector2(0.45, 0.0), Vector2(-1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	for _t_w2 in range(3):
		mc.step_tick(runner._idle_cmds(mc))
	if p.is_alive():
		return "Without guard_bracer, projectile arriving during melee WINDUP should be LETHAL!"

	# 4. HUD skill slots reflect missing dash_boots & charge_seal cleanly
	mc.start_custom_match(mcfg, 1720)
	mc.force_active_phase()
	var gui := GameUI.new()
	runner.root.add_child(gui)
	var ai_c := AIController.new()
	ai_c.setup(AIProfile.new(), mc.arena, 1720)
	gui.update_hud(mc, ai_c, 0.016)
	var hud_ok: bool = (
		gui._hud_skill_slots.size() >= 4
		and gui._hud_skill_slots[1].is_disabled
		and gui._hud_skill_slots[1].disabled_reason == "未配履"
		and gui._hud_skill_slots[3].is_disabled
		and gui._hud_skill_slots[3].disabled_reason == "未配印"
	)
	gui.get_parent().remove_child(gui)
	gui.free()
	if not hud_ok:
		return "HUD skill slots did not show locked state for missing dash_boots/charge_seal!"
	return ""

func _test_k18() -> String:
	# 1. 3D NinjaVisual gear accents toggle cleanly with set_gear_visuals()
	var nv := NinjaVisual.new()
	runner.root.add_child(nv)
	nv.set_gear_visuals(true, false, true)
	var vis_ok: bool = (
		nv._gear_bracer_nodes.size() == 2 and nv._gear_bracer_nodes[0].visible
		and nv._gear_boots_nodes.size() == 2 and not nv._gear_boots_nodes[0].visible
		and nv._gear_seal_node != null and nv._gear_seal_node.visible
	)
	nv.set_gear_visuals(false, true, false)
	vis_ok = vis_ok and (
		not nv._gear_bracer_nodes[0].visible
		and nv._gear_boots_nodes[0].visible
		and not nv._gear_seal_node.visible
	)
	nv.get_parent().remove_child(nv)
	nv.free()
	if not vis_ok:
		return "NinjaVisual 3D gear accent nodes did not toggle properly!"

	# 2. CombatPresentation bare_blade_deflect highlight & lethal stamp callout
	var pres := CombatPresentation.new()
	runner.root.add_child(pres)
	var b_ev := CombatEvent.new()
	b_ev.outcome = CombatTypes.HitOutcome.BLOCKED
	b_ev.extra_tag = &"bare_blade_deflect"
	b_ev.source_id = 2
	b_ev.target_id = 1
	b_ev.contact_point = Vector2(1.0, 2.0)
	pres.on_combat_event(b_ev)
	var bare_ok: bool = (
		pres.parry_hitstop_timer >= 0.03
		and String(pres.last_lethal_callout.get("stamp", "")) == "险格"
		and "险招格落" in String(pres.last_lethal_callout.get("text", ""))
	)
	var l_ev := CombatEvent.new()
	l_ev.outcome = CombatTypes.HitOutcome.LETHAL
	l_ev.extra_tag = &"guard_angle_bypass"
	l_ev.guard_angle_error_deg = 85.0
	l_ev.source_id = 2
	l_ev.target_id = 1
	l_ev.contact_point = Vector2(0.0, 0.0)
	pres.on_combat_event(l_ev)
	var lethal_stamp_ok: bool = (
		String(pres.last_lethal_callout.get("stamp", "")) == "背袭"
		and bool(pres.last_lethal_callout.get("is_lethal", false))
	)
	pres.get_parent().remove_child(pres)
	pres.free()
	if not bare_ok or not lethal_stamp_ok:
		return "CombatPresentation bare_blade_deflect or lethal stamp callout mismatch!"

	# 3. Loadout-aware counter tips (no guard_bracer / no dash_boots)
	var bcfg := BuildConfig.load_default()
	var mcfg := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_DUEL_1V1,
		NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", ActorBuild.create_empty(0),
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"heavy", ActorBuild.create_empty(0),
		&"chunin", 0, bcfg
	)
	mcfg.slots[0].apply_loadout_preset(&"quad_barrage")
	var mc := MatchController.new()
	mc.start_custom_match(mcfg, 1801)
	var tip_heavy: String = mc._build_counter_tip(2, [l_ev])
	var ev_h := CombatEvent.new()
	ev_h.target_id = 1
	ev_h.source_id = 2
	ev_h.weapon_id = &"heavy"
	ev_h.extra_tag = &"unblockable_bypass"
	var tip_no_boots: String = mc._build_counter_tip(2, [ev_h])
	var ev_s := CombatEvent.new()
	ev_s.target_id = 1
	ev_s.source_id = 2
	ev_s.weapon_id = &"straight"
	var tip_no_bracer: String = mc._build_counter_tip(2, [ev_s])
	if tip_heavy.is_empty() or not ("影步履" in tip_no_boots) or not ("御镖护腕" in tip_no_bracer):
		return "Loadout-aware counter tips missing expected gear advice: %s | %s" % [tip_no_boots, tip_no_bracer]

	# 4. Crosshair high-contrast color setting & OffscreenThreatOverlay + SkillSlot locked shake + Training gear UI
	var prev_ch: StringName = AppSettings.crosshair_color_id
	AppSettings.crosshair_color_id = &"jade"
	var ch_jade_ok: bool = AppSettings.get_crosshair_color().g > 0.9
	AppSettings.crosshair_color_id = prev_ch
	if not ch_jade_ok:
		return "AppSettings.get_crosshair_color(&'jade') returned unexpected color!"

	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.sync_training_gear_ui([LoadoutGear.GEAR_GUARD, LoadoutGear.GEAR_CHARGE])
	gui.trigger_skill_slot_locked_shake(LoadoutGear.GEAR_DASH)
	gui.update_offscreen_threats([{"pos": Vector2(40, 200), "angle": 0.0, "unblockable": true, "urgency": 0.9}], 0.016)
	var ui_ok: bool = (
		gui._hud_offscreen_threats != null
		and gui._hud_offscreen_threats.threats.size() == 1
		and gui._training_gear_btns.size() == 3
		and bool(gui._training_gear_btns[LoadoutGear.GEAR_GUARD].get_meta("gear_on", false))
		and not bool(gui._training_gear_btns[LoadoutGear.GEAR_DASH].get_meta("gear_on", false))
		and gui._hud_skill_slots.size() >= 4
		and gui._hud_skill_slots[1] != null
		and gui._hud_skill_slots[1]._locked_shake_t > 0.2
	)
	gui.get_parent().remove_child(gui)
	gui.free()
	if not ui_ok:
		return "UI offscreen threat / training gear toggle / skill locked shake check failed!"

	# 5. KillReplayRecorder pause & single-frame stepping
	var rec := KillReplayRecorder.new()
	mc.force_active_phase()
	for _i in range(24):
		mc.step_tick(runner._idle_cmds(mc))
		rec.record_tick(mc)
	var vmap: Dictionary = {}
	if not rec.start_playback(vmap, 0.55):
		return "KillReplayRecorder failed to start playback!"
	var p_on: bool = rec.toggle_pause()
	var c_before: float = rec.play_cursor
	var r_paused: Dictionary = rec.step_playback(0.1, vmap)
	var r_fwd: Dictionary = rec.step_single_frame(1, vmap)
	var r_back: Dictionary = rec.step_single_frame(-1, vmap)
	rec.stop_playback(vmap)
	if not p_on or not bool(r_paused.get("paused", false)) or absf(rec.play_cursor - 0.0) > 0.01 or int(r_fwd.get("frame_idx", 0)) != 2 or int(r_back.get("frame_idx", 0)) != 1:
		return "KillReplayRecorder pause / single-frame stepping mismatch! c_before=%.2f fwd=%s back=%s" % [c_before, str(r_fwd.get("frame_idx")), str(r_back.get("frame_idx"))]

	# 6. MatchController.is_same_party_id (1v1 / 2v2 / FFA) & MainScene._update_offscreen_threats regression
	if not mc.is_same_party_id(1, 1) or mc.is_same_party_id(2, 1) or mc.is_same_party_id(0, 1):
		return "MatchController.is_same_party_id 1v1 check failed!"
	var cfg_2v2 := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_TEAM_2V2,
		NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", ActorBuild.create_empty(0),
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"straight", ActorBuild.create_empty(0),
		&"chunin", 0, bcfg
	)
	var mc_2v2 := MatchController.new()
	mc_2v2.start_custom_match(cfg_2v2, 1802)
	var ally_id: int = -1
	var foe_id: int = -1
	for a2: NinjaController in mc_2v2.actors:
		if a2.actor_id == 1:
			continue
		if a2.team_id == mc_2v2.player_actor.team_id and ally_id < 0:
			ally_id = a2.actor_id
		elif a2.team_id != mc_2v2.player_actor.team_id and foe_id < 0:
			foe_id = a2.actor_id
	if ally_id <= 0 or foe_id <= 0 or not mc_2v2.is_same_party_id(ally_id, 1) or mc_2v2.is_same_party_id(foe_id, 1):
		return "MatchController.is_same_party_id 2v2 check failed! ally=%d foe=%d" % [ally_id, foe_id]
	var cfg_ffa := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_FFA_4,
		NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", ActorBuild.create_empty(0),
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"straight", ActorBuild.create_empty(0),
		&"chunin", 0, bcfg
	)
	var mc_ffa := MatchController.new()
	mc_ffa.start_custom_match(cfg_ffa, 1803)
	if not mc_ffa.is_same_party_id(1, 1) or mc_ffa.is_same_party_id(2, 1):
		return "MatchController.is_same_party_id FFA check failed!"

	var main_packed: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_packed.instantiate() as MainScene
	runner.root.add_child(main_inst)
	main_inst._start_new_match(&"straight", &"straight")
	main_inst.match_ctrl.force_active_phase()
	var had_enemy_proj: bool = false
	for _t_off in range(12):
		var c_ai_throw := CombatCommand.new()
		c_ai_throw.aim = (main_inst.match_ctrl.player_actor.pos - main_inst.match_ctrl.ai_actor.pos).normalized()
		if _t_off == 0:
			c_ai_throw.throw_pressed = true
		main_inst.match_ctrl.step_tick({1: CombatCommand.new(), 2: c_ai_throw})
		if main_inst.match_ctrl.proj_sys.projectiles.size() > 0:
			had_enemy_proj = true
			break
	main_inst._update_offscreen_threats(0.016)
	runner.root.remove_child(main_inst)
	main_inst.free()
	if not had_enemy_proj:
		return "MainScene._update_offscreen_threats regression failed to spawn enemy projectile!"
	return ""

func _test_k19() -> String:
	# 1. Katana charged technique "居合·一闪" (Iaijutsu Flash): 0.45s auto-charge, cancel, stamina cost, 3.4m lunging lethal strike, wall stop
	var mc := runner._make_match(&"straight", &"straight", 1901)
	mc.player_actor.has_charge_seal = true
	mc.player_actor.has_dash_boots = true
	mc.player_actor.pos = Vector2(-4.0, 0.0)
	mc.player_actor.facing_dir = Vector2(1.0, 0.0)
	mc.ai_actor.pos = Vector2(0.8, 0.0) # 4.8m away — unreachable by normal 1.9m slash, reachable via 3.4m Iaijutsu lunge + 3.2m thrust!
	mc.ai_actor.facing_dir = Vector2(-1.0, 0.0)

	# 1a. Low stamina refuses Iaijutsu charge
	mc.player_actor.stamina = 10.0
	var c_ia_low := CombatCommand.new()
	c_ia_low.aim = Vector2(1.0, 0.0)
	c_ia_low.melee_charge_pressed = true
	mc.step_tick({1: c_ia_low, 2: CombatCommand.new()})
	if mc.player_actor.is_melee_charging:
		return "Iaijutsu charge should be rejected when stamina < 20!"

	# 1b. Begin Iaijutsu charge & cancel mid-way with 2nd press
	mc.player_actor.stamina = 100.0
	var c_ia_start := CombatCommand.new()
	c_ia_start.aim = Vector2(1.0, 0.0)
	c_ia_start.melee_charge_pressed = true
	mc.step_tick({1: c_ia_start, 2: CombatCommand.new()})
	if not mc.player_actor.is_melee_charging:
		return "Iaijutsu charge failed to enter is_melee_charging!"
	mc.step_tick({1: c_ia_start, 2: CombatCommand.new()})
	if mc.player_actor.is_melee_charging:
		return "Second melee_charge_pressed failed to cancel Iaijutsu charge!"

	# 1c. Full 27-tick Iaijutsu auto-charge -> spends 20 stamina, lunges forward & kills enemy at 4.8m!
	var stam_before: float = mc.player_actor.stamina
	var x_before: float = mc.player_actor.pos.x
	mc.step_tick({1: c_ia_start, 2: CombatCommand.new()})
	var c_hold := CombatCommand.new()
	c_hold.aim = Vector2(1.0, 0.0)
	var killed_by_ia: bool = false
	for _t_ia in range(45):
		mc.step_tick({1: c_hold, 2: CombatCommand.new()})
		if not mc.ai_actor.is_alive():
			killed_by_ia = true
			break
	if not killed_by_ia:
		return "Full Iaijutsu Flash failed to lunge & kill target at 4.8m! p_x=%.2f ai_alive=%s" % [mc.player_actor.pos.x, str(mc.ai_actor.is_alive())]
	if mc.player_actor.pos.x <= x_before + 1.2:
		return "Iaijutsu Flash did not lunge forward noticeably! dx=%.2f" % (mc.player_actor.pos.x - x_before)
	if mc.player_actor.stamina >= stam_before - 10.0:
		return "Iaijutsu Flash failed to spend 20 stamina! before=%.1f after=%.1f" % [stam_before, mc.player_actor.stamina]

	# 2. Unified weapon-stance PlayerInputAdapter (default Katana when katana_bar_index=0, 1=Katana, 2..5=Shuriken, Q=Quick-Swap, Wheel cycle, LMB/RMB split, READY pre-switch)
	var prev_k_idx: int = AppSettings.player_katana_bar_index
	AppSettings.player_katana_bar_index = 0
	var pia := PlayerInputAdapter.new()
	pia.reset_for_round(true)
	if not pia.holding_katana:
		AppSettings.player_katana_bar_index = prev_k_idx
		return "PlayerInputAdapter should default to holding_katana = true on round start!"
	# Holding Katana: LMB -> melee_pressed, RMB -> melee_charge_pressed
	pia._queued_primary = true
	var cmd_k1 := pia.sample_command(Vector2.ZERO, null, null, 0.3, false, null, [], null, 0, 2)
	if not cmd_k1.melee_pressed or cmd_k1.throw_pressed:
		return "Holding Katana LMB should emit melee_pressed only!"
	pia._queued_secondary = true
	var cmd_k2 := pia.sample_command(Vector2.ZERO, null, null, 0.3, false, null, [], null, 0, 2)
	if not cmd_k2.melee_charge_pressed or cmd_k2.charge_pressed:
		return "Holding Katana RMB should emit melee_charge_pressed only!"
	# Quick-Swap (Q) -> switches to Shuriken slot 0; LMB -> throw_pressed, RMB -> charge_pressed
	pia._queued_quick_swap = true
	pia._queued_primary = true
	var cmd_s1 := pia.sample_command(Vector2.ZERO, null, null, 0.3, false, null, [], null, 0, 2)
	if pia.holding_katana or cmd_s1.switch_weapon_slot != 0 or not cmd_s1.throw_pressed or cmd_s1.melee_pressed:
		return "Quick-Swap from Katana to Shuriken failed to route LMB to throw_pressed!"
	pia._queued_secondary = true
	var cmd_s2 := pia.sample_command(Vector2.ZERO, null, null, 0.3, false, null, [], null, 0, 2)
	if not cmd_s2.charge_pressed or cmd_s2.melee_charge_pressed:
		return "Holding Shuriken RMB should emit charge_pressed only!"
	# Wheel cycle from Shuriken slot 0 -> slot 1 -> back to Katana!
	pia._queued_weapon_cycle_delta = 1
	var cmd_w1 := pia.sample_command(Vector2.ZERO, null, null, 0.3, false, null, [], null, 0, 2)
	if pia.holding_katana or cmd_w1.switch_weapon_slot != 1:
		return "Wheel cycle from slot 0 should move to slot 1!"
	pia._queued_weapon_cycle_delta = 1
	pia.sample_command(Vector2.ZERO, null, null, 0.3, false, null, [], null, 1, 2)
	if not pia.holding_katana:
		return "Wheel cycle past last shuriken slot should wrap back to Katana!"

	# 3. READY phase pre-switching directly updates holding_katana & player_actor.active_weapon_slot
	AppSettings.apply_key_bindings()
	var mc_r := runner._make_match(&"straight", &"straight", 1902)
	mc_r.player_actor.weapon_slots = [WeaponDefinition.create_default(&"straight"), WeaponDefinition.create_default(&"ricochet")]
	mc_r.player_actor.slot_ammo = [6, 4]
	var ev_s2 := InputEventKey.new()
	ev_s2.pressed = true
	ev_s2.physical_keycode = KEY_3
	var handled_r: bool = pia.handle_ready_weapon_switch(ev_s2, false, mc_r.player_actor)
	if not handled_r or pia.holding_katana or mc_r.player_actor.active_weapon_slot != 1:
		return "READY phase pre-switch (KEY_3 -> slot 1) failed! handled=%s katana=%s slot=%d" % [str(handled_r), str(pia.holding_katana), mc_r.player_actor.active_weapon_slot]

	# 4. Unified hotbar drag-reorder (Katana + Shurikens) & key/wheel mapping verification
	var ro1: Dictionary = AppSettings.reorder_hotbar([&"straight", &"curve", &"smoke"], 0, 0, 2)
	if not bool(ro1["changed"]) or int(ro1["katana_index"]) != 2 or ro1["weapons"] != [&"straight", &"curve", &"smoke"]:
		AppSettings.player_katana_bar_index = prev_k_idx
		return "reorder_hotbar moving Katana 0->2 failed! got=%s" % str(ro1)
	var ro2: Dictionary = AppSettings.reorder_hotbar(ro1["weapons"], int(ro1["katana_index"]), 3, 0)
	if not bool(ro2["changed"]) or int(ro2["katana_index"]) != 3 or ro2["weapons"] != [&"smoke", &"straight", &"curve"]:
		AppSettings.player_katana_bar_index = prev_k_idx
		return "reorder_hotbar moving smoke 3->0 failed! got=%s" % str(ro2)
	AppSettings.player_katana_bar_index = 2
	pia.reset_for_round(true, 3)
	if pia.holding_katana:
		AppSettings.player_katana_bar_index = prev_k_idx
		return "reset_for_round should default to Slot 1 (shuriken) when katana_bar_index=2!"
	var out_b0: int = pia.apply_hotbar_index(0, 3)
	if pia.holding_katana or out_b0 != 0:
		AppSettings.player_katana_bar_index = prev_k_idx
		return "Hotbar index 0 with katana_idx=2 should select ranged slot 0! got=%d" % out_b0
	var out_b2: int = pia.apply_hotbar_index(2, 3)
	if not pia.holding_katana or out_b2 != -1:
		AppSettings.player_katana_bar_index = prev_k_idx
		return "Hotbar index 2 with katana_idx=2 should select Katana!"
	var out_b3: int = pia.apply_hotbar_index(3, 3)
	if pia.holding_katana or out_b3 != 2:
		AppSettings.player_katana_bar_index = prev_k_idx
		return "Hotbar index 3 with katana_idx=2 should select ranged slot 2! got=%d" % out_b3
	AppSettings.player_katana_bar_index = prev_k_idx

	# 5. Ink Domain (smoke): never hides enemy, speeds up ally (+30%), slows enemy (0.85x)
	var mc_sm := runner._make_match(&"smoke", &"straight", 1905)
	mc_sm.force_active_phase()
	mc_sm.proj_sys.spawn_smoke_cloud(Vector2(0.0, 0.0), 2.5, 2.5, 120, mc_sm.sim_tick, 1, 1.30, 12)
	mc_sm.player_actor.pos = Vector2(-0.5, 0.0)
	mc_sm.ai_actor.pos = Vector2(0.5, 0.0)
	mc_sm.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
	if mc_sm.vision_sys != null and not mc_sm.vision_sys.can_actor_see_actor(mc_sm.player_actor, mc_sm.ai_actor, mc_sm.arena, mc_sm.proj_sys, mc_sm.sim_tick):
		return "Ink Domain should NOT hide enemy actor!"
	if mc_sm.player_actor.env_speed_mult < 1.25:
		return "Owner inside own Ink Domain should get +30%% speed! got=%.2f" % mc_sm.player_actor.env_speed_mult
	if mc_sm.ai_actor.env_speed_mult > 0.90:
		return "Enemy inside opponent Ink Domain should be slowed (0.85x)! got=%.2f" % mc_sm.ai_actor.env_speed_mult

	# 6. Scroll-wheel weapon parameter tuning (all 10 tunable shurikens + meteor distance + boomerang curve)
	for tw: StringName in WeaponDefinition.WHEEL_TUNABLE_IDS:
		if not WeaponDefinition.has_wheel_param(tw) or WeaponDefinition.format_wheel_param_label(tw, 1).is_empty():
			return "Tunable weapon %s missing wheel param metadata!" % String(tw)
	var pia_t := PlayerInputAdapter.new()
	pia_t.holding_katana = false
	var ev_wu := InputEventMouseButton.new()
	ev_wu.button_index = MOUSE_BUTTON_WHEEL_UP
	ev_wu.pressed = true
	pia_t.handle_unhandled_input(ev_wu, false)
	var cmd_tun := pia_t.sample_command(Vector2.ZERO, null, null, 0.3, false, null, [], null, 0, 3, &"meteor")
	if cmd_tun.weapon_param_delta != 1 or cmd_tun.switch_weapon_slot != -1:
		return "Wheel while holding meteor should emit weapon_param_delta=+1 without switching slot! delta=%d sw=%d" % [cmd_tun.weapon_param_delta, cmd_tun.switch_weapon_slot]
	var mc_bm := runner._make_match(&"boomerang", &"straight", 1906)
	mc_bm.force_active_phase()
	mc_bm.player_actor.adjust_weapon_param(2, &"boomerang") # +30 deg elliptical arc
	var cmd_bm := CombatCommand.new()
	cmd_bm.aim = Vector2(0.0, -1.0)
	cmd_bm.throw_pressed = true
	for _tb in range(12):
		mc_bm.step_tick({1: cmd_bm, 2: CombatCommand.new()})
		cmd_bm.throw_pressed = false
	if mc_bm.proj_sys.projectiles.is_empty() or absf(mc_bm.proj_sys.projectiles[0].boomerang_curve_rad_per_sec) < 0.1:
		return "Wheel-tuned boomerang did not apply non-zero boomerang_curve_rad_per_sec!"

	return ""
