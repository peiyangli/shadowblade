extends RefCounted

## Multi-faction, large-map scaling, fog-of-war, and UI / codex layout tests.

var runner: TestContext

func _init(p_runner: TestContext) -> void:
	runner = p_runner

func _test_u01() -> String:
	var prev_free: bool = AppSettings.free_unlock_all_skins
	var prev_budget: int = AppSettings.build_budget
	var prev_size: Vector2i = runner.root.size
	runner.root.size = Vector2i(1920, 1080)

	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.show_lobby_step(GameUI.LOBBY_STEP_TEAM, false)

	# Worst-case long titles / descriptions: locked heavy weapon + locked shogun skin + 18 budget
	AppSettings.free_unlock_all_skins = false
	gui._p_preview_weapon = &"heavy"
	gui._a_preview_weapon = &"heavy"
	gui._p_preview_skin = NinjaSkinDefinition.SKIN_SHOGUN_KABUTO
	gui._a_preview_skin = NinjaSkinDefinition.SKIN_SHOGUN_KABUTO
	gui._set_budget(BuildConfig.BUDGET_TURBO)
	gui._refresh_skin_buttons()
	gui._refresh_weapon_buttons()
	gui._refresh_build_ui()

	var checks: Array[Dictionary] = [
		{"id": &"player_weapon", "node": gui._drawer_p_weapon, "max_w": 686.0, "max_h": 752.0, "ai_tab": -1},
		{"id": &"player_skin", "node": gui._drawer_p_skin, "max_w": 616.0, "max_h": 752.0, "ai_tab": -1},
		{"id": &"ai_skin", "node": gui._drawer_a_skin, "max_w": 616.0, "max_h": 752.0, "ai_tab": -1},
		{"id": &"player_build", "node": gui._drawer_p_build, "max_w": 712.0, "max_h": 752.0, "ai_tab": -1},
		{"id": &"ai_custom", "node": gui._drawer_ai_custom, "max_w": 500.0, "max_h": 752.0, "ai_tab": 0},
		{"id": &"ai_custom", "node": gui._drawer_ai_custom, "max_w": 500.0, "max_h": 752.0, "ai_tab": 1},
	]
	var err_msg: String = ""
	for c: Dictionary in checks:
		var did: StringName = c["id"]
		var drawer: Control = c["node"] as Control
		gui.open_prep_drawer(did, false)
		if int(c["ai_tab"]) >= 0:
			gui._set_ai_drawer_tab(int(c["ai_tab"]))
		await runner.tree.process_frame
		await runner.tree.process_frame
		if not (drawer is PanelContainer):
			err_msg = "Drawer %s frame should be PanelContainer so background matches content!" % String(did)
			break
		var max_w: float = float(c["max_w"])
		var max_h: float = float(c["max_h"])
		var d_rect: Rect2 = drawer.get_global_rect()
		if d_rect.size.x > max_w + 1.5 or d_rect.size.y > max_h + 1.5:
			err_msg = "Drawer %s (tab=%d) laid-out size %s exceeds design frame (%.0fx%.0f)!" % [
				String(did), int(c["ai_tab"]), str(d_rect.size), max_w, max_h
			]
			break
		var bg_node: Control = drawer.get_child(0) as Control
		var margin_node: Control = drawer.get_child(drawer.get_child_count() - 1) as Control
		var bg_rect: Rect2 = bg_node.get_global_rect()
		var m_rect: Rect2 = margin_node.get_global_rect()
		if m_rect.size.x > bg_rect.size.x + 1.0 or m_rect.size.y > bg_rect.size.y + 1.0:
			err_msg = "Drawer %s MarginContainer %s overflows background %s!" % [String(did), str(m_rect), str(bg_rect)]
			break
		var overflow_node: String = runner._find_overflowing_control(margin_node, bg_rect)
		if not overflow_node.is_empty():
			err_msg = "Drawer %s (tab=%d) descendant overflows background: %s" % [String(did), int(c["ai_tab"]), overflow_node]
			break

	# Also verify 0-point pure mode banner + longest weapon name inside player_build drawer
	if err_msg.is_empty():
		gui._set_budget(BuildConfig.BUDGET_PURE)
		gui.selected_player_weapon = &"heavy"
		gui._refresh_build_ui()
		gui.open_prep_drawer(&"player_build", false)
		await runner.tree.process_frame
		await runner.tree.process_frame
		var b_rect: Rect2 = gui._drawer_p_build.get_global_rect()
		if b_rect.size.x > 713.5 or b_rect.size.y > 753.5:
			err_msg = "player_build drawer in 0-point heavy mode size %s exceeds 712x752!" % str(b_rect.size)

	gui.clear_kill_feed()
	gui.get_parent().remove_child(gui)
	gui.free()
	await runner.tree.process_frame
	runner.root.size = prev_size
	AppSettings.free_unlock_all_skins = prev_free
	AppSettings.build_budget = prev_budget
	return err_msg

func _test_p01() -> String:
	var bcfg := BuildConfig.load_default()
	var empty_b := ActorBuild.create_empty(0)
	var expected_counts: Dictionary = {
		MatchModeConfig.MODE_DUEL_1V1: 2,
		MatchModeConfig.MODE_TEAM_2V2: 4,
		MatchModeConfig.MODE_TEAM_3V3: 6,
		MatchModeConfig.MODE_TEAM_2V2V2: 6,
		MatchModeConfig.MODE_FFA_4: 4,
		MatchModeConfig.MODE_FFA_6: 6,
	}
	for pid: StringName in expected_counts.keys():
		var cfg := MatchModeConfig.create_preset(
			pid, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_b,
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", empty_b,
			&"chunin", 0, bcfg
		)
		if cfg.slots.size() != int(expected_counts[pid]):
			return "Preset %s expected %d slots, got %d" % [String(pid), int(expected_counts[pid]), cfg.slots.size()]
		if cfg.slots[0].actor_id != 1 or cfg.slots[0].is_ai:
			return "Preset %s slot 0 must be local player actor_id=1!" % String(pid)
	# Dynamic asymmetric team creation: start 1v1, add 2 enemies -> 1v3 asymmetric!
	var asym := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_DUEL_1V1, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_b,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", empty_b, &"chunin", 0, bcfg
	)
	asym.add_ai_slot(2, &"chunin", 0, bcfg, 101)
	asym.add_ai_slot(2, &"chunin", 0, bcfg, 102)
	if asym.slots.size() != 4 or not asym.is_asymmetric():
		return "Adding 2 enemies to 1v1 should create 1v3 asymmetric config! size=%d asym=%s" % [asym.slots.size(), str(asym.is_asymmetric())]
	if not asym.get_roster_summary_label().contains("1v3"):
		return "Expected 1v3 in roster label, got %s" % asym.get_roster_summary_label()
	# Player cannot be removed from Team 1
	if asym.remove_last_ai_from_team(1):
		return "Should never remove local player from Team 1!"
	# Max 6 actors cap enforced
	asym.add_ai_slot(3, &"chunin", 0, bcfg, 103)
	asym.add_ai_slot(3, &"chunin", 0, bcfg, 104)
	if asym.slots.size() != 6 or asym.add_ai_slot(3, &"chunin", 0, bcfg, 105) != null:
		return "MAX_TOTAL_ACTORS (6) cap not enforced!"
	return ""

func _test_p02() -> String:
	var bcfg := BuildConfig.load_default()
	var empty_b := ActorBuild.create_empty(0)
	var test_modes: Array[StringName] = [
		MatchModeConfig.MODE_TEAM_3V3,
		MatchModeConfig.MODE_TEAM_2V2V2,
		MatchModeConfig.MODE_FFA_6,
	]
	for mid: StringName in MapDefinition.ALL_MAP_IDS:
		var mdef := MapDefinition.load_map(mid)
		var geo := ArenaGeometry.new()
		geo.load_from_map(mdef)
		for pid: StringName in test_modes:
			var cfg := MatchModeConfig.create_preset(
				pid, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_b,
				NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", empty_b, &"chunin", 0, bcfg
			)
			for r in [1, 2, 3]:
				var sp_map: Dictionary = mdef.get_multi_spawn_slots(cfg, r, geo)
				if sp_map.size() != cfg.slots.size():
					return "Map %s mode %s round %d returned %d spawns for %d slots" % [String(mid), String(pid), r, sp_map.size(), cfg.slots.size()]
				for aid: int in sp_map.keys():
					var p: Vector2 = sp_map[aid]["pos"]
					if geo.is_point_inside_solid(p, 0.35):
						return "Map %s mode %s r=%d actor %d spawn %s inside solid/water!" % [String(mid), String(pid), r, aid, str(p)]
	return ""

func _test_p03() -> String:
	var bcfg := BuildConfig.load_default()
	var empty_b := ActorBuild.create_empty(0)
	var cfg := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_TEAM_2V2, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_b,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"straight", empty_b, &"chunin", 0, bcfg, false
	)
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_custom_match(cfg, 401)
	mc.force_active_phase()
	var a1 := mc.get_actor_by_id(1) # Team 1 player
	var a2 := mc.get_actor_by_id(2) # Team 1 ally
	var a3 := mc.get_actor_by_id(3) # Team 2 enemy 1
	var a4 := mc.get_actor_by_id(4) # Team 2 enemy 2
	if a1 == null or a2 == null or a3 == null or a4 == null or a1.team_id != 1 or a2.team_id != 1 or a3.team_id != 2 or a4.team_id != 2:
		return "2v2 team assignment invalid!"

	# 1. Friendly Fire OFF: player fires through ally (a2) into enemy (a3) -> ally survives, a3 dies, round STILL ACTIVE because a4 lives!
	a1.pos = Vector2(-4.0, 0.0); a1.prev_pos = a1.pos; a1.facing_dir = Vector2(1.0, 0.0)
	a2.pos = Vector2(-1.0, 0.0); a2.prev_pos = a2.pos; a2.facing_dir = Vector2(1.0, 0.0)
	a3.pos = Vector2(2.0, 0.0); a3.prev_pos = a3.pos; a3.facing_dir = Vector2(-1.0, 0.0)
	a4.pos = Vector2(8.0, 6.0); a4.prev_pos = a4.pos; a4.facing_dir = Vector2(-1.0, 0.0)
	var fire := CombatCommand.new(); fire.aim = Vector2(1.0, 0.0); fire.throw_pressed = true
	for t in range(35):
		mc.step_tick({1: fire if t == 0 else CombatCommand.new()})
		if not a3.is_alive():
			break
	if not a2.is_alive():
		return "Friendly fire OFF should NOT kill teammate a2!"
	if a3.is_alive():
		return "Shot passing ally failed to kill hostile a3!"
	if mc.phase != CombatTypes.MatchPhase.ACTIVE:
		return "2v2 round should stay ACTIVE while enemy a4 is still alive!"

	# Kill remaining enemy a4 -> Team 1 wins round!
	a1.pos = Vector2(5.5, 6.0); a1.prev_pos = a1.pos; a1.facing_dir = Vector2(1.0, 0.0); a1.next_throw_allowed_tick = 0
	for t2 in range(30):
		mc.step_tick({1: fire if t2 == 0 else CombatCommand.new()})
		if mc.phase == CombatTypes.MatchPhase.ROUND_RESULT:
			break
	if mc.phase != CombatTypes.MatchPhase.ROUND_RESULT or int(mc.team_scores.get(1, 0)) != 1:
		return "Team 1 should win round after wiping both Team 2 members! phase=%d score=%s" % [int(mc.phase), str(mc.team_scores)]

	# 2. Friendly Fire ON: player fires at ally a2 -> ally dies!
	cfg.friendly_fire = true
	mc.start_custom_match(cfg, 402)
	mc.force_active_phase()
	var b1 := mc.get_actor_by_id(1)
	var b2 := mc.get_actor_by_id(2)
	var b3 := mc.get_actor_by_id(3)
	var b4 := mc.get_actor_by_id(4)
	b1.pos = Vector2(-3.0, 0.0); b1.prev_pos = b1.pos; b1.facing_dir = Vector2(1.0, 0.0)
	b2.pos = Vector2(0.0, 0.0); b2.prev_pos = b2.pos; b2.facing_dir = Vector2(1.0, 0.0)
	b3.pos = Vector2(8.0, 6.0); b3.prev_pos = b3.pos
	b4.pos = Vector2(8.0, -6.0); b4.prev_pos = b4.pos
	for t3 in range(30):
		mc.step_tick({1: fire if t3 == 0 else CombatCommand.new()})
		if not b2.is_alive():
			break
	if b2.is_alive():
		return "Friendly fire ON should allow player projectile to kill teammate b2!"
	return ""

func _test_p04() -> String:
	var bcfg := BuildConfig.load_default()
	var empty_b := ActorBuild.create_empty(0)
	var cfg := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_TEAM_2V2V2, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_b,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"straight", empty_b, &"chunin", 0, bcfg, false
	)
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_custom_match(cfg, 501)
	mc.force_active_phase()
	# Jump to 45s altar contest window: place Team 1 + Team 3 inside altar -> contested (0 ticks awarded!)
	mc.active_tick = mc.tuning.get_altar_start_ticks()
	var t1_a := mc.get_actor_by_id(1)
	var t3_a: NinjaController = null
	for a: NinjaController in mc.actors:
		if a.team_id == 3:
			t3_a = a
			break
	if t1_a == null or t3_a == null:
		return "2v2v2 missing Team 1 or Team 3 actor!"
	for a2: NinjaController in mc.actors:
		a2.pos = Vector2(8.5, 8.5)
		a2.prev_pos = a2.pos
	t1_a.pos = Vector2(-0.8, 0.0); t1_a.prev_pos = t1_a.pos
	t3_a.pos = Vector2(0.8, 0.0); t3_a.prev_pos = t3_a.pos
	for _i in range(20):
		mc.step_tick({})
	if int(mc.party_altar_ticks.get(1, 0)) != 0 or int(mc.party_altar_ticks.get(3, 0)) != 0:
		return "Multi-faction contested altar should award 0 ticks! got=%s" % str(mc.party_altar_ticks)
	# Move Team 1 out -> Team 3 holds altar exclusively and wins on 60s timeout!
	t1_a.pos = Vector2(-8.0, 8.0); t1_a.prev_pos = t1_a.pos
	mc.active_tick = mc.tuning.get_round_ticks() - 10
	for _j in range(12):
		mc.step_tick({})
		if mc.phase == CombatTypes.MatchPhase.ROUND_RESULT:
			break
	if mc.phase != CombatTypes.MatchPhase.ROUND_RESULT or int(mc.last_round_summary.get("winner_party_id", 0)) != 3:
		return "Team 3 should win 2v2v2 altar timeout! summary=%s" % str(mc.last_round_summary)
	return ""

func _test_p05() -> String:
	var bcfg := BuildConfig.load_default()
	var empty_b := ActorBuild.create_empty(0)
	var cfg := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_FFA_4, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_b,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"straight", empty_b, &"chunin", 0, bcfg
	)
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_custom_match(cfg, 601)
	mc.force_active_phase()
	for a: NinjaController in mc.actors:
		if a.team_id != 0:
			return "FFA actor %d should have team_id=0, got %d" % [a.actor_id, a.team_id]
	# Eliminate actors 3 and 4 -> 2 remain (1 and 2), round stays ACTIVE
	mc.get_actor_by_id(3).apply_death(mc.sim_tick)
	mc.get_actor_by_id(4).apply_death(mc.sim_tick)
	mc.step_tick({})
	if mc.phase != CombatTypes.MatchPhase.ACTIVE:
		return "FFA should stay ACTIVE with 2 survivors!"
	# Actor 2 kills Actor 1 -> Actor 2 is last survivor and wins round!
	var a1 := mc.get_actor_by_id(1)
	var a2 := mc.get_actor_by_id(2)
	a1.pos = Vector2(-2.0, 0.0); a1.prev_pos = a1.pos
	a2.pos = Vector2(1.0, 0.0); a2.prev_pos = a2.pos; a2.facing_dir = Vector2(-1.0, 0.0)
	var shot2 := CombatCommand.new(); shot2.aim = Vector2(-1.0, 0.0); shot2.throw_pressed = true
	for t in range(30):
		mc.step_tick({2: shot2 if t == 0 else CombatCommand.new()})
		if mc.phase == CombatTypes.MatchPhase.ROUND_RESULT:
			break
	if mc.phase != CombatTypes.MatchPhase.ROUND_RESULT or int(mc.last_round_summary.get("winner_party_id", 0)) != 2:
		return "FFA Actor 2 should win as sole survivor! got=%s" % str(mc.last_round_summary)
	var msum: Dictionary = mc.build_match_summary()
	var roster: Array = msum.get("roster", [])
	if roster.size() != 4 or not bool(msum.get("is_ffa", false)):
		return "FFA match summary missing 4-actor roster!"
	return ""

func _test_p06() -> String:
	var nin_scn: PackedScene = load("res://scenes/actors/Ninja.tscn")
	var nv_p1: NinjaVisual = nin_scn.instantiate() as NinjaVisual
	nv_p1.configure_character(1, false, NinjaSkinDefinition.SKIN_SHADOW_MOON)
	runner.root.add_child(nv_p1)
	for mode_t: StringName in FactionPalette.ALL_TINT_MODES:
		nv_p1.configure_faction_visual(1, mode_t, true, true)
		if nv_p1.shadow_blob_mesh == null or nv_p1.shadow_blob_mat == null:
			nv_p1.get_parent().remove_child(nv_p1); nv_p1.free()
			return "Missing FactionInkShadow on tint mode %s!" % String(mode_t)
		if nv_p1.player_crown_ring == null:
			nv_p1.get_parent().remove_child(nv_p1); nv_p1.free()
			return "Local player P1 missing golden PlayerCrownRing!"
		if nv_p1.enemy_spike_ring != null:
			nv_p1.get_parent().remove_child(nv_p1); nv_p1.free()
			return "Local player P1 should not have EnemySpikeMarkers!"
	var nv_en: NinjaVisual = nin_scn.instantiate() as NinjaVisual
	nv_en.configure_character(3, true, NinjaSkinDefinition.SKIN_SHADOW_MOON) # Mirror same skin!
	runner.root.add_child(nv_en)
	nv_en.configure_faction_visual(2, FactionPalette.TINT_UNIFORM, true, false)
	if nv_en.enemy_spike_ring == null or nv_en.shadow_blob_mesh == null:
		nv_p1.get_parent().remove_child(nv_p1); nv_p1.free()
		nv_en.get_parent().remove_child(nv_en); nv_en.free()
		return "Hostile Team-2 mirror ninja missing EnemySpikeMarkers or FactionInkShadow!"
	var col_dist: float = Vector3(nv_en.accent_color.r, nv_en.accent_color.g, nv_en.accent_color.b).distance_to(Vector3(nv_p1.accent_color.r, nv_p1.accent_color.g, nv_p1.accent_color.b))
	if col_dist < 0.5:
		nv_p1.get_parent().remove_child(nv_p1); nv_p1.free()
		nv_en.get_parent().remove_child(nv_en); nv_en.free()
		return "Mirror Team-1 vs Team-2 faction colors too close! p1=%s en=%s" % [str(nv_p1.accent_color), str(nv_en.accent_color)]
	# Verify 0.35m collision capsule untouched
	var fair_ok: bool = false
	for ch in nv_en.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is CapsuleShape3D:
			var cap := (ch as CollisionShape3D).shape as CapsuleShape3D
			if absf(cap.radius - 0.35) < 0.001:
				fair_ok = true
	nv_p1.get_parent().remove_child(nv_p1); nv_p1.free()
	nv_en.get_parent().remove_child(nv_en); nv_en.free()
	if not fair_ok:
		return "Faction chroma altered fair 0.35m capsule collider!"
	return ""

func _test_p07() -> String:
	var bcfg := BuildConfig.load_default()
	var empty_b := ActorBuild.create_empty(0)
	var prof: AIProfile = load("res://data/ai/chunin_akakiba.tres")
	var cases: Array[Dictionary] = [
		{"name": "2v2", "preset": MatchModeConfig.MODE_TEAM_2V2, "map": MapDefinition.MAP_CRESCENT_SHRINE, "asym_add": 0},
		{"name": "1v3_asym", "preset": MatchModeConfig.MODE_DUEL_1V1, "map": MapDefinition.MAP_GALE_CANYON, "asym_add": 2},
		{"name": "2v2v2", "preset": MatchModeConfig.MODE_TEAM_2V2V2, "map": MapDefinition.MAP_ABYSS_BRIDGES, "asym_add": 0},
		{"name": "ffa_6", "preset": MatchModeConfig.MODE_FFA_6, "map": MapDefinition.MAP_FROZEN_LAKE, "asym_add": 0},
	]
	for cs: Dictionary in cases:
		var cfg := MatchModeConfig.create_preset(
			cs["preset"], NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_b,
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"curve", empty_b, &"chunin", 0, bcfg, false
		)
		for k in range(int(cs["asym_add"])):
			cfg.add_ai_slot(2, &"chunin", 0, bcfg, 880 + k)
		var mc := MatchController.new()
		mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(cs["map"]))
		mc.start_custom_match(cfg, 9001 + int(cs["asym_add"]))
		var brains: Dictionary = {}
		for a: NinjaController in mc.actors:
			var b := AIController.new()
			b.setup(prof, mc.arena, 3300 + a.actor_id * 41)
			brains[a.actor_id] = b
		var last_r: int = 1
		var safety: int = 0
		while mc.phase != CombatTypes.MatchPhase.MATCH_RESULT and safety < 32000:
			safety += 1
			if mc.round_id != last_r:
				last_r = mc.round_id
				for aid_k: int in brains.keys():
					(brains[aid_k] as AIController).reset_for_round(mc.sim_tick, 3300 + aid_k * 41 + last_r * 17)
			var cmds: Dictionary = {}
			if mc.phase == CombatTypes.MatchPhase.ACTIVE:
				for a2: NinjaController in mc.actors:
					cmds[a2.actor_id] = (brains[a2.actor_id] as AIController).compute_command_multi(a2, mc)
			mc.step_tick(cmds)
		if mc.phase != CombatTypes.MatchPhase.MATCH_RESULT:
			return "Multi-AI stability case %s did not finish within 32000 ticks!" % String(cs["name"])
	return ""

func _test_p08() -> String:
	var prev_size: Vector2i = runner.root.size
	var prev_mode: StringName = AppSettings.match_mode_preset
	runner.root.size = Vector2i(1280, 720)
	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.show_lobby_step(GameUI.LOBBY_STEP_TEAM, false)

	var err_msg: String = ""
	for pid: StringName in [MatchModeConfig.MODE_TEAM_2V2, MatchModeConfig.MODE_TEAM_3V3, MatchModeConfig.MODE_TEAM_2V2V2, MatchModeConfig.MODE_FFA_6]:
		gui.select_mode_preset(pid)
		await runner.tree.process_frame
		await runner.tree.process_frame
		for card: Control in [gui._hub_left_card, gui._hub_right_card]:
			var bg: Control = card.get_child(0) as Control
			var margin: Control = card.get_child(card.get_child_count() - 1) as Control
			var ov: String = runner._find_overflowing_control(margin, bg.get_global_rect())
			if not ov.is_empty():
				err_msg = "Mode %s side card overflow at 720p: %s" % [String(pid), ov]
				break
		if not err_msg.is_empty():
			break

	# Verify kill feed, spectator bar & multi-combatant match result scoreboard
	if err_msg.is_empty():
		gui.show_hud()
		gui.push_kill_feed("无名", FactionPalette.get_team_color(1), "弧月镖", "赤牙", FactionPalette.get_team_color(2))
		if gui._kill_feed_entries.size() != 1:
			err_msg = "Kill feed did not record entry!"
		var mc := MatchController.new()
		mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
		mc.start_custom_match(gui.get_active_match_config(), 777)
		mc.force_active_phase()
		mc.player_actor.apply_death(mc.sim_tick)
		gui.update_hud(mc, null, true)
		if not gui._hud_spectator_pill.visible:
			err_msg = "Spectator pill should appear when player dies in active multi-actor round!"
		gui.show_match_result(mc.build_match_summary())
		if not gui._mr_multi_scroll.visible or gui._mr_multi_list.get_child_count() != 6:
			err_msg = "Multi-actor match result scoreboard failed to render 6 combatants!"

	gui.clear_kill_feed()
	gui.get_parent().remove_child(gui)
	gui.free()
	await runner.tree.process_frame
	runner.root.size = prev_size
	AppSettings.match_mode_preset = prev_mode
	return err_msg

func _test_p09() -> String:
	var bcfg := BuildConfig.load_default()
	var empty_b := ActorBuild.create_empty(0)
	var cfg := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_DUEL_1V1, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_b,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", empty_b, &"chunin", 0, bcfg
	)
	# 1. Select 4 factions and add 4 combatants using balanced auto-assignment -> must fill 3, 4, 1, 2!
	cfg.set_faction_count(4)
	var expected_tids: Array[int] = [3, 4, 1, 2]
	for idx_a in range(expected_tids.size()):
		var next_t: int = cfg.pick_balanced_team_id()
		if next_t != expected_tids[idx_a]:
			return "Balanced team pick #%d expected %d, got %d" % [idx_a, expected_tids[idx_a], next_t]
		var added := cfg.add_ai_slot_balanced(&"chunin", 0, bcfg, 1200 + idx_a)
		if added == null or added.team_id != expected_tids[idx_a]:
			return "Balanced add #%d assigned team %s instead of %d" % [idx_a, str(added.team_id if added != null else -1), expected_tids[idx_a]]
	if cfg.slots.size() != 6 or cfg.can_add_slot():
		return "Expected 6/6 full roster after 4 balanced adds!"

	# 2. Verify sorted roster strictly follows team_id ASC with local player first in their faction
	var sorted: Array[MatchModeConfig.ActorSlot] = cfg.get_sorted_slots_by_faction()
	var prev_tid: int = 0
	for sl: MatchModeConfig.ActorSlot in sorted:
		if sl.team_id < prev_tid:
			return "Sorted slots violated faction order! %d < %d" % [sl.team_id, prev_tid]
		prev_tid = sl.team_id
	if sorted[0].actor_id != 1 or sorted[0].is_ai:
		return "Local player should appear first in their faction group!"

	# 3. Split standard-map baseline (5 official maps keep 6 actors / 4 factions) from per-map declared capacity check!
	var standard_ids: Array[StringName] = [
		MapDefinition.MAP_CRESCENT_SHRINE,
		MapDefinition.MAP_SHOJI_MANOR,
		MapDefinition.MAP_ABYSS_BRIDGES,
		MapDefinition.MAP_FROZEN_LAKE,
		MapDefinition.MAP_GALE_CANYON,
	]
	for mid: StringName in standard_ids:
		var mdef := MapDefinition.load_map(mid)
		if mdef.max_actors != 6 or mdef.max_factions != 4:
			return "Standard map %s baseline expected max_actors=6 & max_factions=4, got %d/%d" % [String(mid), mdef.max_actors, mdef.max_factions]
		var geo := ArenaGeometry.new()
		geo.load_from_map(mdef)
		var v_std: Dictionary = mdef.validate_roster_for_map(cfg, geo)
		if not bool(v_std.get("ok", false)):
			return "Standard map %s failed full 4-faction 6-actor validation: %s" % [String(mid), String(v_std.get("reason", ""))]
	for mid_any: StringName in MapDefinition.get_available_map_ids():
		var m_any := MapDefinition.load_map(mid_any)
		if m_any.max_actors < 2 or m_any.max_factions < 2:
			return "Map %s declared invalid capacity %d/%d" % [String(mid_any), m_any.max_actors, m_any.max_factions]
		if m_any.get_recommended_formations().is_empty():
			return "Map %s has no recommended formations!" % String(mid_any)

	# 4. Player switches to Team 3, then shrink faction_count 4 -> 2 (must keep all 6 actors, migrating overflow!)
	if not cfg.set_slot_team(1, 3) or cfg.get_player_team_id() != 3:
		return "Local player should be allowed to switch to Team 3!"
	cfg.set_faction_count(2)
	if cfg.slots.size() != 6:
		return "Shrinking faction count must not delete combatants! size=%d" % cfg.slots.size()
	for s_chk: MatchModeConfig.ActorSlot in cfg.slots:
		if s_chk.team_id < 1 or s_chk.team_id > 2:
			return "Overflow member team_id=%d not migrated into 1..2!" % s_chk.team_id

	# 5. Put everyone in Team 1 -> launch validation blocks cleanly; rebalance fixes it!
	for s_all: MatchModeConfig.ActorSlot in cfg.slots:
		s_all.team_id = 1
	var v_bad: Dictionary = cfg.validate_ready_to_start()
	if bool(v_bad.get("ok", true)):
		return "All-same-team roster should fail validate_ready_to_start()!"
	cfg.rebalance_teams()
	var v_ok: Dictionary = cfg.validate_ready_to_start()
	if not bool(v_ok.get("ok", false)) or cfg.get_slots_in_team(1).size() != 3 or cfg.get_slots_in_team(2).size() != 3:
		return "rebalance_teams() should produce balanced 3v3 ready roster!"

	# 6. FFA toggle preserves all 6 combatants & map-limit clamp trims gracefully while keeping player
	cfg.set_ffa_mode(true)
	if not cfg.is_ffa or cfg.slots.size() != 6:
		return "Switching to FFA lost combatants!"
	cfg.set_ffa_mode(false)
	if cfg.is_ffa or cfg.slots.size() != 6 or cfg.get_distinct_team_ids().size() < 2:
		return "Switching back from FFA failed to rebalance!"
	var lim: Dictionary = cfg.enforce_map_limits(4, 2)
	if int(lim.get("trimmed", 0)) != 2 or cfg.slots.size() != 4 or cfg.get_slot_by_id(1) == null:
		return "enforce_map_limits(4, 2) failed to trim 6 -> 4 safely! res=%s" % str(lim)
	return ""

func _test_p10() -> String:
	var prev_size: Vector2i = runner.root.size
	var prev_mode: StringName = AppSettings.match_mode_preset
	runner.root.size = Vector2i(1280, 720)
	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.show_lobby_step(GameUI.LOBBY_STEP_TEAM, false)

	var err_msg: String = ""
	var cfg := gui.get_active_match_config()
	cfg.set_faction_count(4)
	for _i in range(4):
		cfg.add_ai_slot_balanced(&"chunin", gui.selected_budget, gui.build_config, 5100 + _i)
	gui.select_prep_slot(3, false)
	gui._faction_picker_slot_id = 3
	gui.set_rules_popover_open(true)
	gui._refresh_mode_and_roster_ui()
	await runner.tree.process_frame
	await runner.tree.process_frame

	# 1. Verify Left Roster Board, Right Inspector Card & Rules Popover have ZERO overflow at 720p!
	for panel_n: Control in [gui._hub_left_card, gui._hub_right_card, gui._rules_popover]:
		var bg: Control = panel_n.get_child(0) as Control
		var margin: Control = panel_n.get_child(panel_n.get_child_count() - 1) as Control
		var ov: String = runner._find_overflowing_control(margin, bg.get_global_rect())
		if not ov.is_empty():
			err_msg = "Unified Lobby panel %s overflowed at 720p: %s" % [panel_n.name, ov]
			break

	# 2. Verify per-slot AI difficulty edit does not overwrite sibling AI slots
	if err_msg.is_empty():
		var sl3 := cfg.get_slot_by_id(3)
		var sl4 := cfg.get_slot_by_id(4)
		sl3.ai_difficulty = &"jonin"
		sl4.ai_difficulty = &"genin"
		var synced_cfg := gui.get_active_match_config()
		if synced_cfg.get_slot_by_id(3).ai_difficulty != &"jonin" or synced_cfg.get_slot_by_id(4).ai_difficulty != &"genin":
			err_msg = "Per-slot AI difficulty was overwritten by get_active_match_config()!"

	# 3. Verify launch button disables cleanly when all slots are placed into Team 1 and recovers on rebalance
	if err_msg.is_empty():
		for sl_all: MatchModeConfig.ActorSlot in cfg.slots:
			sl_all.team_id = 1
		gui._refresh_mode_and_roster_ui()
		if not gui._btn_launch_match.disabled:
			err_msg = "Launch button should be disabled when only 1 faction has combatants!"
		cfg.rebalance_teams()
		gui._refresh_mode_and_roster_ui()
		if gui._btn_launch_match.disabled:
			err_msg = "Launch button should re-enable after rebalance_teams()!"

	gui.clear_kill_feed()
	gui.get_parent().remove_child(gui)
	gui.free()
	await runner.tree.process_frame
	runner.root.size = prev_size
	AppSettings.match_mode_preset = prev_mode
	return err_msg

func _test_l01() -> String:
	LargeTestMaps.register_all()
	var m_trapped := LargeTestMaps.create_trapped_neg_map()
	var m_open := LargeTestMaps.create_open_los_neg_map()
	MapDefinition.register_runtime_map(m_trapped)
	MapDefinition.register_runtime_map(m_open)

	var err_msg: String = ""
	var bcfg := BuildConfig.load_default()
	var eb := ActorBuild.create_empty(0)

	# 1. 16p 2-team (8v8) + asymmetric (3v7) on test_twin_banks_16 (strict full-map LOS + water + exits)
	var m_tb := MapDefinition.load_map(LargeTestMaps.MAP_TWIN_BANKS_16)
	var geo_tb := ArenaGeometry.new()
	geo_tb.load_from_map(m_tb)
	var cfg_8v8 := MatchModeConfig.create_from_formation(
		m_tb.get_recommended_formations()[0], m_tb,
		NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", eb,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", eb, &"chunin", 0, bcfg
	)
	if cfg_8v8.slots.size() != 16 or cfg_8v8.get_slots_in_team(1).size() != 8 or cfg_8v8.get_slots_in_team(2).size() != 8:
		err_msg = "Expected 8v8=16 slots on twin_banks_16, got %d" % cfg_8v8.slots.size()
	if err_msg.is_empty():
		var v8 := m_tb.validate_roster_for_map(cfg_8v8, geo_tb)
		if not bool(v8.get("ok", false)):
			err_msg = "16p 8v8 failed twin_banks_16 validation: %s" % String(v8.get("reason", ""))
	# Asymmetric 3v7
	if err_msg.is_empty():
		var cfg_3v7 := MatchModeConfig.create_from_formation(
			{"id": &"asym_3v7", "is_ffa": false, "faction_count": 2, "team_sizes": [3, 7], "total_actors": 10}, m_tb,
			NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", eb,
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"curve", eb, &"chunin", 0, bcfg
		)
		var v37 := m_tb.validate_roster_for_map(cfg_3v7, geo_tb)
		if not bool(v37.get("ok", false)):
			err_msg = "Asymmetric 3v7 failed twin_banks_16 validation: %s" % String(v37.get("reason", ""))
	# Negative: 9v7 overflows single bank zone cap (8)
	if err_msg.is_empty():
		var cfg_9v7 := cfg_8v8.duplicate_config()
		cfg_9v7.slots[8].team_id = 1
		var v97 := m_tb.validate_roster_for_map(cfg_9v7, geo_tb)
		if bool(v97.get("ok", true)) or String(v97.get("reason", "")).is_empty():
			err_msg = "9v7 should fail twin_banks_16 zone capacity (8) with clear reason!"

	# 2. 12p 6-team (6x2), asymmetric 6-team (3v2v2v2v1v2), 10-FFA, 12-FFA on test_six_gates_12
	if err_msg.is_empty():
		var m_sg := MapDefinition.load_map(LargeTestMaps.MAP_SIX_GATES_12)
		var geo_sg := ArenaGeometry.new()
		geo_sg.load_from_map(m_sg)
		var cfg_6x2 := MatchModeConfig.create_from_formation(
			m_sg.get_recommended_formations()[0], m_sg,
			NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", eb,
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", eb, &"chunin", 0, bcfg
		)
		var v62 := m_sg.validate_roster_for_map(cfg_6x2, geo_sg)
		if not bool(v62.get("ok", false)):
			err_msg = "12p 6x2 failed six_gates_12 validation: %s" % String(v62.get("reason", ""))
		if err_msg.is_empty():
			var cfg_asym6 := MatchModeConfig.create_from_formation(
				{"id": &"asym_6f", "is_ffa": false, "faction_count": 6, "team_sizes": [3, 2, 2, 2, 1, 2], "total_actors": 12}, m_sg,
				NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", eb,
				NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", eb, &"chunin", 0, bcfg
			)
			var va6 := m_sg.validate_roster_for_map(cfg_asym6, geo_sg)
			if not bool(va6.get("ok", false)):
				err_msg = "Asymmetric 3v2v2v2v1v2 failed six_gates_12 validation: %s" % String(va6.get("reason", ""))
		if err_msg.is_empty():
			var cfg_ffa12 := MatchModeConfig.create_from_formation(
				{"id": &"ffa12", "is_ffa": true, "total_actors": 12}, m_sg,
				NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", eb,
				NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", eb, &"chunin", 0, bcfg
			)
			var vf12 := m_sg.validate_roster_for_map(cfg_ffa12, geo_sg)
			if not bool(vf12.get("ok", false)):
				err_msg = "12-player FFA failed six_gates_12 validation: %s" % String(vf12.get("reason", ""))

	# 3. >8 Factions: 10x1 & 20p 10x2 on test_ten_clans_20 (NO 8-faction truncation!)
	if err_msg.is_empty():
		var m_tc := MapDefinition.load_map(LargeTestMaps.MAP_TEN_CLANS_20)
		var geo_tc := ArenaGeometry.new()
		geo_tc.load_from_map(m_tc)
		var cfg_10x2 := MatchModeConfig.create_from_formation(
			m_tc.get_recommended_formations()[1], m_tc,
			NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", eb,
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", eb, &"chunin", 0, bcfg
		)
		if cfg_10x2.faction_count != 10 or cfg_10x2.get_distinct_team_ids().size() != 10 or cfg_10x2.slots.size() != 20:
			err_msg = "10-clan formation truncated! factions=%d distinct=%d slots=%d" % [cfg_10x2.faction_count, cfg_10x2.get_distinct_team_ids().size(), cfg_10x2.slots.size()]
		else:
			var v10 := m_tc.validate_roster_for_map(cfg_10x2, geo_tc)
			if not bool(v10.get("ok", false)):
				err_msg = "20p 10-faction failed ten_clans_20 validation: %s" % String(v10.get("reason", ""))

	# 4. Negative: FFA >6 on a 6-anchor standard map MUST fail (no modulo reuse!)
	if err_msg.is_empty():
		var m_std := MapDefinition.load_map(MapDefinition.MAP_CRESCENT_SHRINE)
		var geo_std := ArenaGeometry.new()
		geo_std.load_from_map(m_std)
		var cfg_ffa7 := MatchModeConfig.create_from_formation(
			{"id": &"ffa7", "is_ffa": true, "total_actors": 7}, MapDefinition.load_map(LargeTestMaps.MAP_SIX_GATES_12),
			NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", eb,
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", eb, &"chunin", 0, bcfg
		)
		var vf7 := m_std.validate_roster_for_map(cfg_ffa7, geo_std)
		if bool(vf7.get("ok", true)):
			err_msg = "7-player FFA must be rejected on 6-anchor standard map (no modulo point reuse)!"

	# 5. Negative: sealed-off spawn zone -> trapped_spawn; unobstructed opening LOS -> enemy_opening_los
	if err_msg.is_empty():
		var geo_tr := ArenaGeometry.new()
		geo_tr.load_from_map(m_trapped)
		var cfg_tr := MatchModeConfig.create_from_formation(
			{"id": &"tr2", "is_ffa": false, "faction_count": 2, "team_sizes": [2, 2], "total_actors": 4}, m_trapped,
			NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", eb,
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", eb, &"chunin", 0, bcfg
		)
		var vtr := m_trapped.validate_roster_for_map(cfg_tr, geo_tr)
		if bool(vtr.get("ok", true)) or vtr.get("code", &"") != &"trapped_spawn":
			err_msg = "Sealed-off spawn map should fail with trapped_spawn! got=%s" % str(vtr)
	if err_msg.is_empty():
		var geo_op := ArenaGeometry.new()
		geo_op.load_from_map(m_open)
		var cfg_op := MatchModeConfig.create_from_formation(
			{"id": &"op2", "is_ffa": false, "faction_count": 2, "team_sizes": [2, 2], "total_actors": 4}, m_open,
			NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", eb,
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", eb, &"chunin", 0, bcfg
		)
		var vop := m_open.validate_roster_for_map(cfg_op, geo_op)
		if bool(vop.get("ok", true)) or vop.get("code", &"") != &"enemy_opening_los":
			err_msg = "Unobstructed LOS map should fail with enemy_opening_los! got=%s" % str(vop)

	LargeTestMaps.unregister_all()
	return err_msg

func _test_l02() -> String:
	LargeTestMaps.register_all()
	var prev_map: StringName = AppSettings.selected_map_id
	var prev_budget: int = AppSettings.build_budget
	AppSettings.build_budget = 10
	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.refresh_available_maps()
	gui.show_weapon_select(false)
	await runner.tree.process_frame

	var err_msg: String = ""
	# 1. Map cards exist for runtime large maps and display capacity labels
	if not gui.map_btns.has(LargeTestMaps.MAP_TWIN_BANKS_16) or not gui.map_btns.has(LargeTestMaps.MAP_SIX_GATES_12):
		err_msg = "Map gallery did not render registered large test maps!"
	if err_msg.is_empty():
		var tb_entry: Dictionary = gui.map_btns[LargeTestMaps.MAP_TWIN_BANKS_16]
		var tb_btn: Button = tb_entry["btn"]
		var tb_cap: Label = tb_entry["cap"]
		if tb_btn.tooltip_text.find("16") < 0 or tb_cap.text != "16人·2阵":
			err_msg = "Twin-bank map card missing 16-actor/2-faction capacity badge! cap='%s'" % tb_cap.text

	# 2. Switch to twin_banks_16, create custom asymmetric 1v3 with distinct skins/weapons/builds/difficulties,
	#    then run fill_roster_to_target(12) -> MUST preserve existing 4 slots' teams & loadouts (NOT rebalance!)
	if err_msg.is_empty():
		gui.request_select_map(LargeTestMaps.MAP_TWIN_BANKS_16)
		await runner.tree.process_frame
		var cfg := gui.get_active_match_config()
		cfg.set_faction_count(2, MapDefinition.load_map(LargeTestMaps.MAP_TWIN_BANKS_16))
		var bcfg := gui.build_config
		var s_a := cfg.add_ai_slot(2, &"jonin", 10, bcfg, 801)
		var s_b := cfg.add_ai_slot(2, &"genin", 10, bcfg, 802)
		if s_a == null or s_b == null:
			err_msg = "Failed to build initial 1v3 roster!"
		else:
			var sl2 := cfg.get_slot_by_id(2)
			sl2.skin_id = NinjaSkinDefinition.SKIN_RONIN_KASA
			sl2.weapon_id = &"curve"
			sl2.ai_difficulty = &"jonin"
			s_a.skin_id = NinjaSkinDefinition.SKIN_WOLF_FANG
			s_a.weapon_id = &"heavy"
			s_a.build = ActorBuild.create_empty(10)
			s_a.build.points[BuildConfig.STAT_MOVE_SPEED] = 5
			s_b.skin_id = NinjaSkinDefinition.SKIN_SNOW_KITSUNE
			s_b.weapon_id = &"wire"
			var snap_before: Array[Dictionary] = []
			for sl_b: MatchModeConfig.ActorSlot in cfg.slots:
				snap_before.append({
					"uid": sl_b.slot_uid, "tid": sl_b.team_id, "skin": sl_b.skin_id,
					"w": sl_b.weapon_id, "diff": sl_b.ai_difficulty,
					"spd": int(sl_b.build.points.get(BuildConfig.STAT_MOVE_SPEED, 0)) if sl_b.build != null else 0,
				})
			gui.fill_roster_to_target(12)
			cfg = gui.get_active_match_config()
			if cfg.slots.size() != 12:
				err_msg = "fill_roster_to_target(12) produced %d slots instead of 12!" % cfg.slots.size()
			else:
				for sb: Dictionary in snap_before:
					var found := cfg.get_slot_by_uid(int(sb["uid"]))
					if found == null or found.team_id != int(sb["tid"]) or found.skin_id != sb["skin"] or found.weapon_id != sb["w"] or found.ai_difficulty != sb["diff"] or int(found.build.points.get(BuildConfig.STAT_MOVE_SPEED, 0)) != int(sb["spd"]):
						err_msg = "fill_roster_to_target mutated existing slot uid=%d! expected=%s" % [int(sb["uid"]), str(sb)]
						break

	# 3. Independent rebalance_teams produces 6v6, then fill to 16 -> switch to small map (crescent_shrine) ->
	#    verify preview modal opens, cancelling restores 100% of original map & all 16 slots & loadouts,
	#    and confirming applies clean 6-actor trim!
	if err_msg.is_empty():
		var m_tb := MapDefinition.load_map(LargeTestMaps.MAP_TWIN_BANKS_16)
		var cfg2 := gui.get_active_match_config()
		cfg2.rebalance_teams(m_tb)
		if cfg2.get_slots_in_team(1).size() != 6 or cfg2.get_slots_in_team(2).size() != 6:
			err_msg = "Independent rebalance_teams failed to produce 6v6!"
		gui.fill_roster_to_target(16)
		cfg2 = gui.get_active_match_config()
		if cfg2.slots.size() != 16:
			err_msg = "Expected 16 slots after fill_roster_to_target(16), got %d" % cfg2.slots.size()
		var full_snap: Array[Dictionary] = []
		for sl16: MatchModeConfig.ActorSlot in cfg2.slots:
			full_snap.append({
				"uid": sl16.slot_uid, "tid": sl16.team_id, "skin": sl16.skin_id,
				"w": sl16.weapon_id, "diff": sl16.ai_difficulty,
				"pts": sl16.build.points.duplicate() if sl16.build != null else {},
			})
		gui.request_select_map(MapDefinition.MAP_CRESCENT_SHRINE)
		await runner.tree.process_frame
		if not gui._map_switch_preview_panel.visible:
			err_msg = "Switching 16p roster to 6p map did not open preview modal!"
		elif gui.selected_map_id != LargeTestMaps.MAP_TWIN_BANKS_16:
			err_msg = "Map changed prematurely before confirming preview modal!"
		elif (gui._pending_switch_preview.get("removed_slots", []) as Array).size() != 10:
			err_msg = "Expected 10 leaving members in 16->6 preview, got %d" % (gui._pending_switch_preview.get("removed_slots", []) as Array).size()
		if err_msg.is_empty():
			gui.cancel_map_switch_preview()
			await runner.tree.process_frame
			var cfg_after_cancel := gui.get_active_match_config()
			if gui._map_switch_preview_panel.visible or gui.selected_map_id != LargeTestMaps.MAP_TWIN_BANKS_16 or cfg_after_cancel.slots.size() != 16:
				err_msg = "Cancelling map switch preview failed to restore map & 16 slots!"
			else:
				for sp: Dictionary in full_snap:
					var fs := cfg_after_cancel.get_slot_by_uid(int(sp["uid"]))
					if fs == null or fs.team_id != int(sp["tid"]) or fs.skin_id != sp["skin"] or fs.weapon_id != sp["w"] or fs.ai_difficulty != sp["diff"] or fs.build.points != sp["pts"]:
						err_msg = "Cancel map switch corrupted slot uid=%d!" % int(sp["uid"])
						break
		if err_msg.is_empty():
			gui.request_select_map(MapDefinition.MAP_CRESCENT_SHRINE)
			await runner.tree.process_frame
			gui.confirm_map_switch_preview()
			await runner.tree.process_frame
			if gui.selected_map_id != MapDefinition.MAP_CRESCENT_SHRINE or gui.get_active_match_config().slots.size() != 6:
				err_msg = "Confirming map switch preview failed to switch to 6p crescent_shrine!"

	gui.clear_kill_feed()
	gui.get_parent().remove_child(gui)
	gui.free()
	await runner.tree.process_frame
	AppSettings.selected_map_id = prev_map
	AppSettings.build_budget = prev_budget
	LargeTestMaps.unregister_all()
	return err_msg

func _test_l03() -> String:
	LargeTestMaps.register_all()
	var prev_map: StringName = AppSettings.selected_map_id
	var prev_budget: int = AppSettings.build_budget
	AppSettings.build_budget = 10
	var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_scn.instantiate() as MainScene
	runner.root.add_child(main_inst)
	await runner.tree.process_frame
	main_inst.ui.refresh_available_maps()
	main_inst.ui.show_lobby_step(GameUI.LOBBY_STEP_TEAM, false)
	main_inst.ui.request_select_map(LargeTestMaps.MAP_TWIN_BANKS_16)
	var m_tb := MapDefinition.load_map(LargeTestMaps.MAP_TWIN_BANKS_16)
	main_inst.ui.apply_recommended_formation(m_tb.get_recommended_formations()[0]) # 8v8 = 16 seats
	await runner.tree.process_frame

	var err_msg: String = ""
	var cfg := main_inst.ui.get_active_match_config()
	var last_slot := cfg.slots[cfg.slots.size() - 1]
	var tracked_uid: int = last_slot.slot_uid
	main_inst.ui.select_prep_slot_by_uid(tracked_uid, true)
	last_slot.skin_id = NinjaSkinDefinition.SKIN_WOLF_FANG
	last_slot.weapon_id = &"heavy"
	last_slot.ai_difficulty = &"jonin"
	last_slot.build = ActorBuild.create_empty(10)
	last_slot.build.points[BuildConfig.STAT_MOVE_SPEED] = 5
	last_slot.build.points[BuildConfig.STAT_STAMINA] = 5
	main_inst.ui._refresh_mode_and_roster_ui()

	# 1. Delete an earlier seat (#3) AND reorder/rebalance -> inspector selection MUST stay bound to tracked_uid!
	var del_uid: int = cfg.slots[2].slot_uid
	if del_uid == tracked_uid:
		del_uid = cfg.slots[1].slot_uid
	cfg.remove_slot_by_uid(del_uid)
	cfg.rebalance_teams(m_tb)
	main_inst.ui._refresh_mode_and_roster_ui()
	var sel_now := main_inst.ui._get_selected_slot()
	if sel_now == null or sel_now.slot_uid != tracked_uid or sel_now.skin_id != NinjaSkinDefinition.SKIN_WOLF_FANG or sel_now.weapon_id != &"heavy":
		err_msg = "Deleting earlier slot & rebalancing drifted selected slot! expected uid=%d got=%s" % [tracked_uid, str(sel_now.slot_uid if sel_now != null else -1)]

	# 2. Test faction fold/quick-jump, targeted add back to 16, and batch_move_team!
	if err_msg.is_empty():
		main_inst.ui.focus_stage_faction(2, false)
		if not bool(main_inst.ui._expanded_factions.get(2, false)):
			err_msg = "focus_stage_faction(2) failed to expand team 2!"
		var target_tid: int = 1 if cfg.get_slots_in_team(1).size() < 8 else 2
		var readded := cfg.add_ai_slot(target_tid, &"chunin", 10, main_inst.ui.build_config, 9301)
		if readded == null or cfg.slots.size() != 16:
			err_msg = "Targeted add into team %d failed! size=%d" % [target_tid, cfg.slots.size()]
		# Batch move test on a duplicate 6-faction config
		var m_sg := MapDefinition.load_map(LargeTestMaps.MAP_SIX_GATES_12)
		var cfg_bm := MatchModeConfig.create_from_formation(
			m_sg.get_recommended_formations()[0], m_sg,
			NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", ActorBuild.create_empty(0),
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", ActorBuild.create_empty(0), &"chunin", 0, main_inst.ui.build_config
		)
		var moved_cnt: int = cfg_bm.batch_move_team(6, 5)
		if moved_cnt != 2 or cfg_bm.get_slots_in_team(6).size() != 0 or cfg_bm.get_slots_in_team(5).size() != 4:
			err_msg = "batch_move_team(6->5) failed! moved=%d t6=%d t5=%d" % [moved_cnt, cfg_bm.get_slots_in_team(6).size(), cfg_bm.get_slots_in_team(5).size()]

	# 3. Launch live 16-actor match via MainScene & verify tracked last-seat actor matches heavy + speed=5 + jonin AI on launch AND rematch!
	if err_msg.is_empty():
		cfg.reassign_actor_ids()
		var tracked_aid: int = cfg.get_slot_by_uid(tracked_uid).actor_id
		main_inst._start_custom_match(cfg.duplicate_config())
		await runner.tree.process_frame
		var act_live := main_inst.match_ctrl.get_actor_by_id(tracked_aid)
		var ai_live: AIController = main_inst._match_ai_ctrls.get(tracked_aid, null)
		if act_live == null or act_live.ranged_weapon == null or act_live.ranged_weapon.weapon_id != &"heavy" or int(act_live.build.points.get(BuildConfig.STAT_MOVE_SPEED, 0)) != 5:
			err_msg = "Live combat actor for tracked last seat (aid=%d) mismatched loadout!" % tracked_aid
		elif ai_live == null or ai_live.profile == null or ai_live.profile.difficulty_id != &"jonin":
			err_msg = "Live combat AI for tracked last seat (aid=%d) did not receive jonin difficulty!" % tracked_aid
		if err_msg.is_empty():
			main_inst.ui.rematch_requested.emit()
			await runner.tree.process_frame
			var act_rm := main_inst.match_ctrl.get_actor_by_id(tracked_aid)
			var ai_rm: AIController = main_inst._match_ai_ctrls.get(tracked_aid, null)
			if act_rm == null or act_rm.ranged_weapon == null or act_rm.ranged_weapon.weapon_id != &"heavy" or int(act_rm.build.points.get(BuildConfig.STAT_MOVE_SPEED, 0)) != 5 or ai_rm == null or ai_rm.profile.difficulty_id != &"jonin":
				err_msg = "Rematch did not preserve tracked last seat's loadout & jonin difficulty!"

	main_inst.presentation.clear_round_fx()
	main_inst.get_parent().remove_child(main_inst)
	main_inst.free()
	await runner.tree.process_frame
	AppSettings.selected_map_id = prev_map
	AppSettings.build_budget = prev_budget
	LargeTestMaps.unregister_all()
	return err_msg

func _test_l04() -> String:
	var prev_diff: StringName = AppSettings.ai_difficulty_id
	var prev_map: StringName = AppSettings.selected_map_id
	AppSettings.selected_map_id = MapDefinition.MAP_CRESCENT_SHRINE
	var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_scn.instantiate() as MainScene
	runner.root.add_child(main_inst)
	await runner.tree.process_frame
	main_inst.ui.select_mode_preset(MatchModeConfig.MODE_DUEL_1V1)
	main_inst.ui.show_weapon_select(false)
	await runner.tree.process_frame

	var err_msg: String = ""
	# 1. Standard 1v1: set single AI difficulty to jonin -> launch -> verify profile == jonin -> rematch -> still jonin!
	var cfg1 := main_inst.ui.get_active_match_config()
	cfg1.get_slot_by_id(2).ai_difficulty = &"jonin"
	main_inst.ui._launch_configured_match()
	for _wf1 in range(20):
		await runner.tree.process_frame
		if not main_inst._is_loading_match and main_inst._in_match:
			break
	if main_inst.ai_ctrl == null or main_inst.ai_ctrl.profile == null or main_inst.ai_ctrl.profile.difficulty_id != &"jonin":
		err_msg = "Standard 1v1 launch ignored per-slot jonin difficulty! got=%s" % String(main_inst.ai_ctrl.profile.difficulty_id if main_inst.ai_ctrl != null and main_inst.ai_ctrl.profile != null else &"null")
	if err_msg.is_empty():
		main_inst.ui.rematch_requested.emit()
		await runner.tree.process_frame
		if main_inst.ai_ctrl.profile.difficulty_id != &"jonin":
			err_msg = "Standard 1v1 rematch lost jonin difficulty! got=%s" % String(main_inst.ai_ctrl.profile.difficulty_id)

	# 2. Switch single AI difficulty to genin -> launch -> verify genin -> rematch -> still genin!
	if err_msg.is_empty():
		main_inst.ui.show_weapon_select(false)
		var cfg2 := main_inst.ui.get_active_match_config()
		cfg2.get_slot_by_id(2).ai_difficulty = &"genin"
		main_inst.ui._launch_configured_match()
		for _wf2 in range(20):
			await runner.tree.process_frame
			if not main_inst._is_loading_match and main_inst._in_match:
				break
		if main_inst.ai_ctrl.profile.difficulty_id != &"genin":
			err_msg = "Standard 1v1 launch ignored genin difficulty! got=%s" % String(main_inst.ai_ctrl.profile.difficulty_id)
		else:
			main_inst.ui.rematch_requested.emit()
			await runner.tree.process_frame
			if main_inst.ai_ctrl.profile.difficulty_id != &"genin":
				err_msg = "Standard 1v1 rematch lost genin difficulty! got=%s" % String(main_inst.ai_ctrl.profile.difficulty_id)

	# 3. Multi-actor mixed difficulties (genin / chunin / jonin) across launch & rematch
	if err_msg.is_empty():
		main_inst.ui.select_mode_preset(MatchModeConfig.MODE_TEAM_2V2)
		var cfg_m := main_inst.ui.get_active_match_config()
		cfg_m.get_slot_by_id(2).ai_difficulty = &"genin"
		cfg_m.get_slot_by_id(3).ai_difficulty = &"chunin"
		cfg_m.get_slot_by_id(4).ai_difficulty = &"jonin"
		main_inst.ui._launch_configured_match()
		for _wf3 in range(20):
			await runner.tree.process_frame
			if not main_inst._is_loading_match and main_inst._in_match:
				break
		var expected_m: Dictionary = {2: &"genin", 3: &"chunin", 4: &"jonin"}
		for aid_m: int in expected_m.keys():
			var c_ai: AIController = main_inst._match_ai_ctrls.get(aid_m, null)
			if c_ai == null or c_ai.profile == null or c_ai.profile.difficulty_id != expected_m[aid_m]:
				err_msg = "Multi-actor launch aid=%d expected %s!" % [aid_m, String(expected_m[aid_m])]
				break
		if err_msg.is_empty():
			main_inst.ui.rematch_requested.emit()
			await runner.tree.process_frame
			for aid_m2: int in expected_m.keys():
				var c_ai2: AIController = main_inst._match_ai_ctrls.get(aid_m2, null)
				if c_ai2 == null or c_ai2.profile == null or c_ai2.profile.difficulty_id != expected_m[aid_m2]:
					err_msg = "Multi-actor rematch aid=%d lost difficulty %s!" % [aid_m2, String(expected_m[aid_m2])]
					break

	main_inst.presentation.clear_round_fx()
	main_inst.get_parent().remove_child(main_inst)
	main_inst.free()
	await runner.tree.process_frame
	AppSettings.ai_difficulty_id = prev_diff
	AppSettings.selected_map_id = prev_map
	return err_msg

func _test_l05() -> String:
	LargeTestMaps.register_all()
	var err_msg: String = ""
	# 1. Verify >8 factions (1..12) have unique names, unique number/crest displays, and distinct colors
	var seen_disp: Dictionary = {}
	var seen_short: Dictionary = {}
	var cols: Array[Color] = []
	for tid in range(1, 13):
		var dn := FactionPalette.get_team_display_with_num(tid)
		var sn := FactionPalette.get_team_short_with_num(tid)
		if seen_disp.has(dn) or seen_short.has(sn):
			err_msg = "Duplicate faction identity at tid=%d: %s / %s" % [tid, dn, sn]
			break
		seen_disp[dn] = true
		seen_short[sn] = true
		if tid > 8 and FactionPalette.get_faction_crest(tid).is_empty():
			err_msg = "Extended faction tid=%d missing crest symbol!" % tid
			break
		var col := FactionPalette.get_team_color(tid)
		for prev_c: Color in cols:
			if absf(col.r - prev_c.r) + absf(col.g - prev_c.g) + absf(col.b - prev_c.b) < 0.08:
				err_msg = "Extended faction tid=%d color too close to earlier faction!" % tid
				break
		if not err_msg.is_empty():
			break
		cols.append(col)

	# 2. Live 10-faction match HUD (always-visible summary + expandable full scoreboard) & Match Result (all factions + all members)
	var prev_map: StringName = AppSettings.selected_map_id
	var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_scn.instantiate() as MainScene
	runner.root.add_child(main_inst)
	await runner.tree.process_frame

	if err_msg.is_empty():
		main_inst.apply_selected_map(LargeTestMaps.MAP_TEN_CLANS_20)
		var m_tc := MapDefinition.load_map(LargeTestMaps.MAP_TEN_CLANS_20)
		var cfg10 := MatchModeConfig.create_from_formation(
			m_tc.get_recommended_formations()[1], m_tc, # 10x2 = 20 actors, 10 factions!
			NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", ActorBuild.create_empty(0),
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", ActorBuild.create_empty(0),
			&"chunin", 0, BuildConfig.load_default()
		)
		main_inst._start_custom_match(cfg10)
		main_inst.match_ctrl.force_active_phase()
		main_inst.ui.update_hud(main_inst.match_ctrl, null, false)
		await runner.tree.process_frame
		if not main_inst.ui._hud_multi_strip.visible:
			err_msg = "Multi-faction compact HUD strip not visible in 10-faction match!"
		else:
			var strip_texts: Array[String] = []
			for ch_s in main_inst.ui._hud_multi_strip_row.get_children():
				if ch_s is PanelContainer and ch_s.get_child_count() > 0 and ch_s.get_child(0) is Label:
					strip_texts.append((ch_s.get_child(0) as Label).text)
			var joined_strip: String = " | ".join(strip_texts)
			if joined_strip.find("我方") < 0 or joined_strip.find("领先") < 0 or joined_strip.find("10/10 阵") < 0:
				err_msg = "Always-visible HUD overview text missing expected info: '%s'" % joined_strip
		if err_msg.is_empty():
			main_inst.ui.set_full_scoreboard_open(true)
			main_inst.ui.update_hud(main_inst.match_ctrl, null, false)
			await runner.tree.process_frame
			if not main_inst.ui._hud_full_scoreboard_panel.visible or main_inst.ui._hud_full_scoreboard_list.get_child_count() != 10:
				err_msg = "Expandable full scoreboard should show all 10 factions, got %d" % main_inst.ui._hud_full_scoreboard_list.get_child_count()
		if err_msg.is_empty():
			var summary := main_inst.match_ctrl.build_match_summary()
			main_inst.ui.show_match_result(summary)
			await runner.tree.process_frame
			# Expect 10 faction headers + 20 member rows = 30 entries in _mr_multi_list!
			if main_inst.ui._mr_multi_list.get_child_count() < 30:
				err_msg = "Match Result for 20p 10-faction should list all 10 factions & 20 members (30 rows), got %d" % main_inst.ui._mr_multi_list.get_child_count()

	main_inst.presentation.clear_round_fx()
	main_inst.get_parent().remove_child(main_inst)
	main_inst.free()
	await runner.tree.process_frame
	AppSettings.selected_map_id = prev_map
	LargeTestMaps.unregister_all()
	return err_msg

func _test_l06() -> String:
	LargeTestMaps.register_all()
	var err_msg: String = ""
	var cases: Array[Dictionary] = [
		{
			"label": "16人双阵营(8v8)",
			"map": LargeTestMaps.MAP_TWIN_BANKS_16,
			"form": {"id": &"banks_8v8", "is_ffa": false, "faction_count": 2, "team_sizes": [8, 8], "total_actors": 16},
			"perf": true,
		},
		{
			"label": "12人六阵营(6×2)",
			"map": LargeTestMaps.MAP_SIX_GATES_12,
			"form": {"id": &"gates_6x2", "is_ffa": false, "faction_count": 6, "team_sizes": [2, 2, 2, 2, 2, 2], "total_actors": 12},
			"perf": false,
		},
		{
			"label": "10阵营大混斗(10×1)",
			"map": LargeTestMaps.MAP_TEN_CLANS_20,
			"form": {"id": &"clans_10x1", "is_ffa": false, "faction_count": 10, "team_sizes": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1], "total_actors": 10},
			"perf": false,
		},
		{
			"label": "非对称双岸(3v7)",
			"map": LargeTestMaps.MAP_TWIN_BANKS_16,
			"form": {"id": &"banks_3v7", "is_ffa": false, "faction_count": 2, "team_sizes": [3, 7], "total_actors": 10},
			"perf": false,
		},
		{
			"label": "10人自由混战(>6人FFA)",
			"map": LargeTestMaps.MAP_SIX_GATES_12,
			"form": {"id": &"gates_ffa10", "is_ffa": true, "total_actors": 10},
			"perf": false,
		},
	]
	for cs: Dictionary in cases:
		var res := runner._run_production_scale_acceptance(
			String(cs["label"]), cs["map"], cs["form"], bool(cs["perf"])
		)
		if not bool(res.get("ok", false)):
			err_msg = String(res.get("err", "Unknown scale acceptance error"))
			break
		if bool(cs["perf"]):
			print("  [PERF-SIM] %s 60Hz tick (n=%d): avg=%.3f ms | p95=%.3f ms (budget 16.67ms)" % [
				String(cs["label"]), int(res["samples"]), float(res["avg_ms"]), float(res["p95_ms"])
			])
			if float(res["p95_ms"]) > 16.67:
				err_msg = "16p 60Hz sim tick P95 %.3f ms exceeded 16.67ms frame budget!" % float(res["p95_ms"])
				break
	LargeTestMaps.unregister_all()
	return err_msg

func _test_l07() -> String:
	LargeTestMaps.register_all()
	var prev_size: Vector2i = runner.root.size
	var prev_scale_size: Vector2i = runner.root.content_scale_size
	var prev_map: StringName = AppSettings.selected_map_id
	var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_scn.instantiate() as MainScene
	runner.root.add_child(main_inst)
	await runner.tree.process_frame
	main_inst.ui.refresh_available_maps()
	main_inst.ui.show_lobby_step(GameUI.LOBBY_STEP_TEAM, false)

	var err_msg: String = ""
	var resolutions: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]
	var scenarios: Array[Dictionary] = [
		{"map": LargeTestMaps.MAP_TWIN_BANKS_16, "form_idx": 0, "expect_factions": 2, "expect_actors": 16},
		{"map": LargeTestMaps.MAP_TEN_CLANS_20, "form_idx": 1, "expect_factions": 10, "expect_actors": 20},
	]

	for vp_sz: Vector2i in resolutions:
		if not err_msg.is_empty():
			break
		runner.root.content_scale_size = vp_sz
		runner.root.size = vp_sz
		await runner.tree.process_frame
		await runner.tree.process_frame
		var vp_rect := main_inst.ui.get_viewport().get_visible_rect()
		for sc: Dictionary in scenarios:
			var m_sc := MapDefinition.load_map(sc["map"])
			main_inst.ui._commit_map_switch(sc["map"], null)
			main_inst.ui.apply_recommended_formation(m_sc.get_recommended_formations()[int(sc["form_idx"])])
			var cfg_sc := main_inst.ui.get_active_match_config()
			var last_tid: int = int(sc["expect_factions"])
			var last_slots := cfg_sc.get_slots_in_team(last_tid)
			var last_sl := last_slots[last_slots.size() - 1]
			# Focus LAST faction & select LAST seat!
			main_inst.ui.focus_stage_faction(last_tid, false)
			main_inst.ui.select_prep_slot_by_uid(last_sl.slot_uid, true)
			main_inst.ui.set_rules_popover_open(false)
			await runner.tree.process_frame
			await runner.tree.process_frame

			# 1. Verify Left Card & Right Card have ZERO overflow
			for panel_n: Control in [main_inst.ui._hub_left_card, main_inst.ui._hub_right_card]:
				var bg: Control = panel_n.get_child(0) as Control
				var margin: Control = panel_n.get_child(panel_n.get_child_count() - 1) as Control
				var ov: String = runner._find_overflowing_control(margin, bg.get_global_rect())
				if not ov.is_empty():
					err_msg = "%dx%d map=%s panel=%s overflowed: %s" % [vp_sz.x, vp_sz.y, String(sc["map"]), panel_n.name, ov]
					break
			if not err_msg.is_empty():
				break

			# 2. Verify Step 2 Next Button is visible, enabled, and completely inside viewport!
			var lb: Button = main_inst.ui._step_team_next_btn
			var lb_rect: Rect2 = lb.get_global_rect()
			if not lb.visible or lb.disabled or not vp_rect.grow(1.0).encloses(lb_rect):
				err_msg = "%dx%d map=%s step2 next button unusable: vis=%s dis=%s rect=%s vp=%s" % [
					vp_sz.x, vp_sz.y, String(sc["map"]), str(lb.visible), str(lb.disabled), str(lb_rect), str(vp_rect)
				]
				break

			# 3. Verify Last Faction & Last Seat are expanded, selected, and visible inside roster tree!
			if main_inst.ui.get_selected_slot_uid() != last_sl.slot_uid:
				err_msg = "%dx%d map=%s failed to select last seat uid=%d" % [vp_sz.x, vp_sz.y, String(sc["map"]), last_sl.slot_uid]
				break
			if not main_inst.ui._roster_group_nodes.has(last_tid):
				err_msg = "%dx%d map=%s last faction %d missing from roster tree!" % [vp_sz.x, vp_sz.y, String(sc["map"]), last_tid]
				break
			var last_grp: Control = main_inst.ui._roster_group_nodes[last_tid]
			if not is_instance_valid(last_grp) or not last_grp.visible:
				err_msg = "%dx%d map=%s last faction group %d not visible!" % [vp_sz.x, vp_sz.y, String(sc["map"]), last_tid]
				break

			# 4. Verify 2-step Geo Faction Board renders all factions cleanly (and if any 3D stage badges exist, they stay inside stage rect)
			if main_inst.ui._geo_faction_board == null or not main_inst.ui._geo_faction_board.visible or main_inst.ui._geo_faction_board.get_child_count() == 0:
				err_msg = "%dx%d map=%s large roster did not render geo faction board!" % [vp_sz.x, vp_sz.y, String(sc["map"])]
				break
			var st_rect := main_inst.ui.get_central_stage_rect()
			for bk: String in main_inst.ui._prep_stage_badges.keys():
				var b_node: Button = main_inst.ui._prep_stage_badges[bk]
				if is_instance_valid(b_node) and b_node.visible:
					var br: Rect2 = b_node.get_global_rect()
					if br.position.x < st_rect.position.x - 2.0 or br.end.x > st_rect.end.x + 2.0 or br.position.y < st_rect.position.y - 2.0 or br.end.y > st_rect.end.y + 2.0:
						err_msg = "%dx%d map=%s stage badge %s escaped central stage! br=%s stage=%s" % [vp_sz.x, vp_sz.y, String(sc["map"]), bk, str(br), str(st_rect)]
						break
			if not err_msg.is_empty():
				break

			# 5. Also verify Map-Switch Preview Modal zero overflow at this resolution (20/16 -> 6p crescent_shrine)!
			main_inst.ui.request_select_map(MapDefinition.MAP_CRESCENT_SHRINE)
			await runner.tree.process_frame
			if not main_inst.ui._map_switch_preview_panel.visible:
				err_msg = "%dx%d map=%s map switch preview modal failed to open!" % [vp_sz.x, vp_sz.y, String(sc["map"])]
				break
			var m_bg: Control = main_inst.ui._map_switch_preview_panel.get_child(0) as Control
			var m_mg: Control = main_inst.ui._map_switch_preview_panel.get_child(main_inst.ui._map_switch_preview_panel.get_child_count() - 1) as Control
			var m_ov: String = runner._find_overflowing_control(m_mg, m_bg.get_global_rect())
			main_inst.ui.cancel_map_switch_preview()
			await runner.tree.process_frame
			if not m_ov.is_empty():
				err_msg = "%dx%d map switch preview modal overflowed: %s" % [vp_sz.x, vp_sz.y, m_ov]
				break

	main_inst.presentation.clear_round_fx()
	main_inst.get_parent().remove_child(main_inst)
	main_inst.free()
	await runner.tree.process_frame
	runner.root.content_scale_size = prev_scale_size
	runner.root.size = prev_size
	AppSettings.selected_map_id = prev_map
	LargeTestMaps.unregister_all()
	return err_msg

func _test_u02() -> String:
	if BootLoadingScreen.KNOWLEDGE_TIPS.size() < 20:
		return "Expected at least 20 curated knowledge tips, got %d" % BootLoadingScreen.KNOWLEDGE_TIPS.size()
	for i in range(BootLoadingScreen.KNOWLEDGE_TIPS.size()):
		var tip: Dictionary = BootLoadingScreen.KNOWLEDGE_TIPS[i]
		if String(tip.get("cat", "")).strip_edges().is_empty() or String(tip.get("text", "")).strip_edges().length() < 12:
			return "Knowledge tip #%d has empty category or text" % i

	var boot_scn: PackedScene = load("res://scenes/boot/BootSplash.tscn")
	if boot_scn == null:
		return "Failed to load BootSplash.tscn"
	var boot_inst: BootLoadingScreen = boot_scn.instantiate() as BootLoadingScreen
	if boot_inst == null:
		return "Failed to instantiate BootLoadingScreen"
	boot_inst.preview_only = true
	runner.root.add_child(boot_inst)
	await runner.tree.process_frame
	await runner.tree.process_frame

	boot_inst.set_preview_state(0.64, 3, 5)
	if boot_inst._pct_label.text != "64%":
		boot_inst.free()
		return "Expected progress label 64%%, got '%s'" % boot_inst._pct_label.text
	var first_tip: String = boot_inst._tip_body_label.text
	if first_tip.is_empty():
		boot_inst.free()
		return "Tip label empty after initialization"
	boot_inst._cycle_next_tip()
	if boot_inst._tip_idx == 5:
		boot_inst.free()
		return "_cycle_next_tip failed to pick a different tip"
	boot_inst.queue_free()
	await runner.tree.process_frame

	# Verify staged MainScene boot (stages 0..4) produces identical fully-wired scene
	var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_scn.instantiate() as MainScene
	main_inst.defer_boot_init = true
	runner.root.add_child(main_inst)
	if main_inst.arena_node != null or main_inst.ui != null:
		main_inst.free()
		return "Deferred MainScene initialized eagerly before run_boot_stage!"
	for st in range(5):
		main_inst.run_boot_stage(st)
		await runner.tree.process_frame
	var ok_wired: bool = (
		main_inst.arena_node != null
		and main_inst.camera != null
		and main_inst.presentation != null
		and main_inst.player_visual != null
		and main_inst.ai_visual != null
		and main_inst.match_ctrl != null
		and main_inst.ui != null
		and main_inst.quest_ui != null
	)
	main_inst.queue_free()
	await runner.tree.process_frame
	await runner.tree.process_frame
	if not ok_wired:
		return "Staged MainScene boot left one or more core subsystems null!"
	return ""

func _test_g01() -> String:
	var bcfg := BuildConfig.load_default()
	var empty_b := ActorBuild.create_empty(0)
	for mid: StringName in [MapDefinition.MAP_MIST_BAMBOO, MapDefinition.MAP_CRIMSON_PALACE, MapDefinition.MAP_MIST_HARBOR]:
		var md := MapDefinition.load_map(mid)
		if md == null or md.map_id != mid:
			return "Failed to load large official map %s" % String(mid)
		if md.half_size.x < 18.0 or md.half_size.y < 16.0:
			return "Large map %s size too small: %s" % [String(mid), str(md.half_size)]
		var occs: Array[Dictionary] = md.get_effective_sight_occluders()
		if occs.size() < 14:
			return "Large map %s expected >=14 sight occluders, got %d" % [String(mid), occs.size()]
		var ambs: Array[Dictionary] = md.get_effective_ambient_triggers()
		if ambs.size() < 6:
			return "Large map %s expected >=6 ambient micro-triggers, got %d" % [String(mid), ambs.size()]
		var geo := ArenaGeometry.new()
		geo.load_from_map(md)
		# Verify EVERY sight occluder has ZERO physical collision for movement and projectile sweeps!
		for occ: ArenaGeometry.SightOccluder in geo.sight_occluders:
			if geo.is_point_inside_solid(occ.center, 0.35, true):
				return "SightOccluder %s on %s overlaps solid terrain!" % [String(occ.id), String(mid)]
			var p_from := occ.center - Vector2(0.8, 0.0)
			var p_to := occ.center + Vector2(0.8, 0.0)
			if not geo.is_point_inside_solid(p_from, 0.25, true) and not geo.is_point_inside_solid(p_to, 0.25, true):
				var sw := geo.sweep_circle_terrain(p_from, p_to, 0.14)
				if sw.hit:
					return "Projectile sweep was physically blocked by decorative occluder %s on %s!" % [String(occ.id), String(mid)]
		# Verify full recommended formations pass authoritative cross-round spawn validation!
		for form: Dictionary in md.get_recommended_formations():
			var cfg := MatchModeConfig.create_from_formation(
				form, md, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_b,
				NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"straight", empty_b,
				&"chunin", 0, bcfg, false, FactionPalette.TINT_UNIFORM, true, -1, true, 777
			)
			var vr: Dictionary = md.validate_roster_for_map(cfg, geo)
			if not bool(vr.get("ok", false)):
				return "Large map %s formation %s failed spawn validation: %s" % [String(mid), String(form.get("label", "")), String(vr.get("reason", ""))]
	return ""

func _test_g02() -> String:
	var md := MapDefinition.load_map(MapDefinition.MAP_MIST_BAMBOO)
	var bcfg := BuildConfig.load_default()
	var empty_b := ActorBuild.create_empty(0)
	var cfg := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_TEAM_2V2, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_b,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"straight", empty_b, &"chunin", 0, bcfg
	)
	cfg.fog_of_war_enabled = true
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), md)
	mc.start_custom_match(cfg, 888)
	mc.force_active_phase()

	# Place Team 1 Player at South-West (-10, 14), Team 1 Ally far away at (-10, -8),
	# and Team 2 Enemy at (10, -14) out of everyone's sight!
	var p1: NinjaController = mc.actors[0]
	var t1_ally: NinjaController = null
	var t2_enemy: NinjaController = null
	for a: NinjaController in mc.actors:
		if a.actor_id != 1 and a.team_id == p1.team_id and t1_ally == null:
			t1_ally = a
		elif a.team_id != p1.team_id and t2_enemy == null:
			t2_enemy = a
	if t1_ally == null or t2_enemy == null:
		return "2v2 match missing ally or enemy actor!"

	p1.pos = Vector2(-10.0, 14.0); p1.facing_dir = Vector2(0.0, -1.0)
	t1_ally.pos = Vector2(-10.0, 13.0); t1_ally.facing_dir = Vector2(0.0, -1.0)
	t2_enemy.pos = Vector2(10.0, -14.0); t2_enemy.facing_dir = Vector2(0.0, 1.0)
	mc.step_tick({})
	if mc.vision_sys.is_actor_visible_to_viewer(t2_enemy.actor_id):
		return "Distant enemy across 38x34m fog-of-war map should NOT be visible!"

	# Solid wall occlusion test: put p1 and t2_enemy on opposite sides of solid center pillar/wall -> blocked fairly for Player & AI!
	p1.pos = Vector2(-10.0, 14.0); p1.facing_dir = Vector2(0.0, -1.0)
	t1_ally.pos = Vector2(-10.0, 13.0); t1_ally.facing_dir = Vector2(0.0, -1.0)
	t2_enemy.pos = Vector2(10.0, -14.0); t2_enemy.facing_dir = Vector2(0.0, 1.0)
	mc.step_tick({})
	var ai_c := AIController.new()
	ai_c.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 321)
	ai_c._update_perception(t2_enemy, p1, mc, mc.sim_tick)
	if ai_c.enemy_visible:
		return "AI saw distant enemy across fog-of-war map! Vision must be strictly fair for Player & AI!"

	# Shared Team Vision test: move Team 1 Ally near t2_enemy -> Team 1 Player now sees enemy!
	t1_ally.pos = Vector2(10.0, -10.5); t1_ally.facing_dir = Vector2(0.0, -1.0)
	mc.step_tick({})
	if not mc.vision_sys.is_actor_visible_to_viewer(t2_enemy.actor_id):
		return "Shared Team Vision failed! Teammate sees enemy clearly, yet viewer team could not see enemy!"
	return ""

func _test_g03() -> String:
	var md := MapDefinition.load_map(MapDefinition.MAP_MIST_BAMBOO)
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), md)
	mc.start_match(&"straight", &"straight", 909, null, null, false, -1, true, true)
	mc.force_active_phase()

	# Place Enemy inside tall grass mb_grass_n (0, -7.4, r=2.15), Player outside at (0, -2.5) facing North!
	# Decorative brush no longer grants invisibility (character remains visible, while still rustling foliage!)
	mc.player_actor.pos = Vector2(0.0, -2.5); mc.player_actor.facing_dir = Vector2(0.0, -1.0)
	mc.ai_actor.pos = Vector2(0.0, -7.4); mc.ai_actor.facing_dir = Vector2(0.0, 1.0)
	mc.step_tick({})
	if not mc.vision_sys.is_actor_in_brush(mc.ai_actor.actor_id):
		return "Actor inside mb_grass_n was not detected as in brush!"
	if mc.vision_sys.is_actor_stealthed(mc.ai_actor.actor_id, mc.sim_tick):
		return "Decorative brush should no longer make actors invisible/stealthed!"
	if not mc.vision_sys.is_actor_visible_to_viewer(mc.ai_actor.actor_id):
		return "Enemy inside decorative tall grass should remain visible within clear sight range!"

	# 3. Moving through tall grass must still trigger interactive prop disturbance + hit_pos!
	mc.vision_sys.occluder_disturbances.clear()
	var walk_cmd := CombatCommand.new()
	walk_cmd.move = Vector2(1.0, 0.0)
	walk_cmd.aim = Vector2(1.0, 0.0)
	mc.ai_actor.pos = Vector2(0.0, -7.4)
	mc.step_tick({2: walk_cmd})
	var dist_rec: Dictionary = mc.vision_sys.occluder_disturbances.get(&"mb_grass_n", {})
	if float(dist_rec.get("strength", 0.0)) <= 0.1:
		return "Walking inside mb_grass_n failed to register interactive foliage disturbance!"

	# 3.5 Ambient micro-trigger check: slow walk over dry leaves stays silent; sprinting triggers disturbance!
	mc.vision_sys.ambient_states.clear()
	mc.ai_actor.pos = Vector2(-6.2, 0.0) # mb_leaf_w dry leaf pile
	mc.step_tick({2: walk_cmd})
	if mc.vision_sys.ambient_states.has(&"mb_leaf_w"):
		return "Slow walking across dry leaves should remain silent!"
	var rush_cmd := CombatCommand.new()
	rush_cmd.move = Vector2(1.0, 0.0)
	rush_cmd.dodge_pressed = true
	rush_cmd.aim = Vector2(1.0, 0.0)
	mc.ai_actor.pos = Vector2(-6.2, 0.0)
	mc.step_tick({2: rush_cmd})
	if not mc.vision_sys.ambient_states.has(&"mb_leaf_w"):
		return "Sprinting across dry leaves failed to trigger ambient sound/VFX state!"

	# 3.8 Deep Hunt fog mode shrinks vision radius cleanly vs Standard mode!
	mc.vision_sys.setup(true, mc.arena, 123, &"deep_hunt")
	if mc.vision_sys.vision_360_radius >= VisionSystem.VISION_STD_360:
		return "Deep Hunt mode did not shrink 360 vision radius!"
	mc.vision_sys.setup(true, mc.arena, 123, &"standard")

	# 4. Hidden enemy dashing nearby must generate a Fog-of-War sound ripple!
	mc.player_actor.pos = Vector2(-8.0, 0.0); mc.player_actor.facing_dir = Vector2(0.0, -1.0)
	mc.ai_actor.reset_for_round(Vector2(-8.0, -9.5), Vector2(1.0, 0.0), mc.sim_tick)
	mc.vision_sys.viewer_sound_ripples.clear()
	var sp_cmd := CombatCommand.new()
	sp_cmd.move = Vector2(1.0, 0.0)
	sp_cmd.dodge_pressed = true
	sp_cmd.aim = Vector2(1.0, 0.0)
	mc.step_tick({2: sp_cmd})
	if mc.vision_sys.viewer_sound_ripples.is_empty():
		return "Hidden enemy dashing within hearing range did not produce a Fog-of-War sound ripple!"
	return ""

func _test_g04() -> String:
	var prev_size: Vector2i = runner.root.size
	var prev_map: StringName = AppSettings.selected_map_id
	var prev_fog: bool = AppSettings.fog_of_war_enabled
	runner.root.size = Vector2i(1280, 720)
	AppSettings.selected_map_id = MapDefinition.MAP_MIST_BAMBOO
	AppSettings.fog_of_war_enabled = true

	var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_scn.instantiate() as MainScene
	runner.root.add_child(main_inst)
	await runner.tree.process_frame
	await runner.tree.process_frame

	var err_msg: String = ""

	# Check Rules Popover Fog toggle & zero overflow at 720p
	if err_msg.is_empty():
		main_inst.ui.show_weapon_select(false)
		main_inst.ui.set_rules_popover_open(true)
		await runner.tree.process_frame
		await runner.tree.process_frame
		if main_inst.ui._btn_toggle_fog == null:
			err_msg = "Rules Popover missing Fog of War toggle button!"
		else:
			var pop_bg: Control = main_inst.ui._rules_popover.get_child(0) as Control
			var pop_m: Control = main_inst.ui._rules_popover.get_child(main_inst.ui._rules_popover.get_child_count() - 1) as Control
			var ov_pop: String = runner._find_overflowing_control(pop_m, pop_bg.get_global_rect())
			if not ov_pop.is_empty():
				err_msg = "Rules Popover overflowed at 720p after adding Fog toggle: %s" % ov_pop

	# Launch 2v2 on Mist Bamboo Forest with Fog ON -> verify ArenaBuilder FogOfWarVeil, occluders, tactical follow camera, and minimap!
	if err_msg.is_empty():
		main_inst.ui.set_rules_popover_open(false)
		var bcfg := BuildConfig.load_default()
		var cfg := MatchModeConfig.create_preset(
			MatchModeConfig.MODE_TEAM_2V2, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", ActorBuild.create_empty(0),
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"curve", ActorBuild.create_empty(0), &"chunin", 0, bcfg
		)
		cfg.fog_of_war_enabled = true
		main_inst._start_custom_match(cfg)
		main_inst.match_ctrl.force_active_phase()
		await runner.tree.process_frame
		await runner.tree.process_frame
		if main_inst.arena_node.fog_of_war_mesh == null:
			err_msg = "ArenaBuilder did not build FogOfWarVeil mesh!"
		elif main_inst.arena_node.occluder_visuals.size() < 12:
			err_msg = "Mist Bamboo Forest built too few interactive occluder visuals: %d" % main_inst.arena_node.occluder_visuals.size()
		elif not main_inst.arena_node.fog_of_war_mesh.visible:
			err_msg = "FogOfWarVeil mesh is not visible during active Fog-of-War match!"
		elif main_inst.ui._hud_minimap == null or not main_inst.ui._hud_minimap.visible:
			err_msg = "TacticalMinimap is not visible during Fog-of-War large-map match!"
		elif main_inst.camera.size > 19.0:
			err_msg = "Tactical follow camera failed to zoom into immersive view! size=%.2f" % main_inst.camera.size

	main_inst.queue_free()
	await runner.tree.process_frame
	await runner.tree.process_frame
	runner.root.size = prev_size
	AppSettings.selected_map_id = prev_map
	AppSettings.fog_of_war_enabled = prev_fog
	return err_msg

func _test_l08() -> String:
	var prev_size: Vector2i = runner.root.size
	var prev_map: StringName = AppSettings.selected_map_id
	var err_msg: String = ""

	# 1. Verify persistent map catalog loads all 8 official lobby maps from res://data/maps/*.tres (excluding dojo)
	MapDefinition.reload_map_catalog()
	var lobby_maps: Array[StringName] = MapDefinition.get_all_map_ids()
	if lobby_maps.size() < 8:
		return "Persistent map catalog discovered fewer than 8 lobby maps! got=%d" % lobby_maps.size()
	if MapDefinition.MAP_DOJO_COURTYARD in lobby_maps:
		return "Training dojo should not appear in lobby map catalog!"
	for mid: StringName in MapDefinition.ALL_MAP_IDS:
		var mpath := "res://data/maps/%s.tres" % String(mid)
		if not ResourceLoader.exists(mpath):
			return "Missing persistent map file: %s" % mpath
		var md := MapDefinition.load_map(mid)
		if md == null or md.map_id != mid:
			return "Failed to load persistent map %s" % String(mid)

	# 2. Verify all 20 AI character presets exist as persistent .tres files & produce valid builds across 0/10/18 budgets
	var bcfg := BuildConfig.load_default()
	var all_pids := AiCharacterPreset.get_all_preset_ids()
	if all_pids.size() != 20:
		return "Expected 20 AI presets, got %d" % all_pids.size()
	for pid: StringName in all_pids:
		var ppath := "res://data/ai_presets/%s.tres" % String(pid)
		if not ResourceLoader.exists(ppath):
			return "Missing persistent AI preset file: %s" % ppath
		var pr := AiCharacterPreset.load_preset(pid)
		if pr == null or pr.skin_id != pid or not (pr.weapon_id in WeaponDefinition.ALL_RANGED_IDS):
			return "Invalid AI preset %s" % String(pid)
		for bdg: int in [0, 10, 18]:
			var ab := pr.create_build(bdg, bcfg)
			if ab.get_total_spent() > bdg:
				return "AI preset %s exceeded budget %d (spent=%d)" % [String(pid), bdg, ab.get_total_spent()]

	# 3. Verify 3-step UI flow (Step 1 Map -> Step 2 Team -> Step 3 Hero) with 0 overflow at 720p & 1080p
	var gui := GameUI.new()
	runner.root.add_child(gui)
	for vp_sz: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		if not err_msg.is_empty():
			break
		runner.root.content_scale_size = vp_sz
		runner.root.size = vp_sz

		# Step 1: Map Select
		gui.show_lobby_step(GameUI.LOBBY_STEP_MAP, false)
		await runner.tree.process_frame
		await runner.tree.process_frame
		if not gui._step_map_root.visible or gui._step_team_root.visible or (gui._step_hero_root != null and gui._step_hero_root.visible):
			err_msg = "Step 1 visibility mismatch!"
			break
		for c1: Control in [gui._step_map_left_card, gui._step_map_info_card]:
			var bg1: Control = c1.get_child(0) as Control
			var m1: Control = c1.get_child(c1.get_child_count() - 1) as Control
			var ov1: String = runner._find_overflowing_control(m1, bg1.get_global_rect())
			if not ov1.is_empty():
				err_msg = "%dx%d Step 1 %s overflow: %s" % [vp_sz.x, vp_sz.y, c1.name, ov1]
				break
		if not err_msg.is_empty():
			break

		# Step 2: Team Config (with 1 fixed AI preset + 3 mystery random AI slots)
		gui.show_lobby_step(GameUI.LOBBY_STEP_TEAM, false)
		gui.select_mode_preset(MatchModeConfig.MODE_TEAM_2V2)
		var cfg := gui.get_active_match_config()
		cfg.set_all_ai_random()
		cfg.slots[1].apply_ai_preset(NinjaSkinDefinition.SKIN_SHOGUN_KABUTO, gui.selected_budget, bcfg)
		gui.select_prep_slot_by_uid(cfg.slots[1].slot_uid, false)
		await runner.tree.process_frame
		await runner.tree.process_frame
		for c2: Control in [gui._hub_left_card, gui._hub_right_card]:
			var bg2: Control = c2.get_child(0) as Control
			var m2: Control = c2.get_child(c2.get_child_count() - 1) as Control
			var ov2: String = runner._find_overflowing_control(m2, bg2.get_global_rect())
			if not ov2.is_empty():
				err_msg = "%dx%d Step 2 %s overflow: %s" % [vp_sz.x, vp_sz.y, c2.name, ov2]
				break
		if not err_msg.is_empty():
			break

		# Step 3: Hero Select (verify mystery random AI remain is_random_ai=true, and all 3 sub-tabs fit)
		gui.show_lobby_step(GameUI.LOBBY_STEP_HERO, false)
		for tab_i in range(3):
			gui._step_hero_tab = tab_i
			gui._refresh_step_hero_ui()
			await runner.tree.process_frame
			await runner.tree.process_frame
			for c3: Control in [gui._step_hero_left_card, gui._step_hero_right_card]:
				if c3 == null:
					continue
				var bg3: Control = c3.get_child(0) as Control
				var m3: Control = c3.get_child(c3.get_child_count() - 1) as Control
				var ov3: String = runner._find_overflowing_control(m3, bg3.get_global_rect())
				if not ov3.is_empty():
					err_msg = "%dx%d Step 3 tab=%d %s overflow: %s" % [vp_sz.x, vp_sz.y, tab_i, c3.name, ov3]
					break
			if not err_msg.is_empty():
				break

	# 4. Verify mystery AI slots stay untouched in lobby config, and resolve into unique presets at launch!
	if err_msg.is_empty():
		var lobby_cfg := gui.get_active_match_config()
		if not lobby_cfg.slots[2].is_random_ai or not lobby_cfg.slots[3].is_random_ai:
			err_msg = "Lobby random AI slots should remain is_random_ai=true in Step 3!"
		elif lobby_cfg.slots[1].is_random_ai or lobby_cfg.slots[1].ai_preset_id != NinjaSkinDefinition.SKIN_SHOGUN_KABUTO:
			err_msg = "Fixed AI preset slot was overwritten!"
		else:
			var launched := lobby_cfg.resolve_random_ai_slots(gui.selected_budget, bcfg, 20261130)
			if not lobby_cfg.slots[2].is_random_ai:
				err_msg = "resolve_random_ai_slots mutated original lobby config!"
			elif launched.slots[2].is_random_ai or launched.slots[3].is_random_ai:
				err_msg = "Launched match config still has unresolved mystery AI!"
			elif launched.slots[2].skin_id == launched.slots[3].skin_id or launched.slots[2].skin_id == launched.slots[1].skin_id:
				err_msg = "Resolved mystery AI produced duplicate character skins!"

	gui.get_parent().remove_child(gui)
	gui.free()
	await runner.tree.process_frame
	runner.root.size = prev_size
	AppSettings.selected_map_id = prev_map
	return err_msg

func _test_u03() -> String:
	var prev_size: Vector2i = runner.root.size
	var err_msg: String = ""
	var gui := GameUI.new()
	runner.root.add_child(gui)
	runner.root.content_scale_size = Vector2i(1280, 720)
	runner.root.size = Vector2i(1280, 720)

	# 1. Main menu primary button is not occluded
	gui.show_main_menu()
	await runner.tree.process_frame
	await runner.tree.process_frame
	var btn_start := runner._find_button_by_text(gui.main_menu_panel, "开始决斗")
	if btn_start == null:
		err_msg = "Main menu primary button not found!"
	else:
		var pt_s: Vector2 = btn_start.get_global_rect().get_center()
		var hit_s: Control = runner._find_topmost_hit_control(gui, pt_s)
		if hit_s != btn_start:
			err_msg = "Main menu button occluded by %s!" % (hit_s.name if hit_s != null else "null")

	# 2. Lobby Step 1 & Step 2 top bar (← 主菜单, ① 选地图, ② 阵营与选人, ⚙ 规则) must not be occluded by step roots
	if err_msg.is_empty():
		var btn_home := runner._find_button_by_text(gui.weapon_select_panel, "← 主菜单")
		if btn_home == null:
			err_msg = "Lobby '← 主菜单' button not found!"
		else:
			for step_i: int in [GameUI.LOBBY_STEP_MAP, GameUI.LOBBY_STEP_TEAM]:
				gui.show_lobby_step(step_i, false)
				await runner.tree.process_frame
				await runner.tree.process_frame
				var targets: Array[Control] = [btn_home, gui._btn_rules_toggle]
				for sb: Button in gui._step_nav_btns:
					targets.append(sb)
				for t: Control in targets:
					var pt_t: Vector2 = t.get_global_rect().get_center()
					var hit_t: Control = runner._find_topmost_hit_control(gui, pt_t)
					if hit_t != t:
						err_msg = "Lobby step %d top_bar button '%s' occluded by '%s'!" % [step_i, (t as Button).text if t is Button else t.name, hit_t.name if hit_t != null else "null"]
						break
				if not err_msg.is_empty():
					break

			# Clicking ← 主菜单 must return to main menu (standalone fallback & signal emission)
			if err_msg.is_empty():
				gui.show_lobby_step(GameUI.LOBBY_STEP_TEAM, false)
				await runner.tree.process_frame
				btn_home.pressed.emit()
				await runner.tree.process_frame
				if not gui.main_menu_panel.visible or gui.weapon_select_panel.visible:
					err_msg = "Clicking '← 主菜单' (standalone) did not return to main menu!"
			if err_msg.is_empty():
				var got_sig := [false]
				gui.return_to_menu_requested.connect(func() -> void: got_sig[0] = true)
				gui.show_lobby_step(GameUI.LOBBY_STEP_MAP, false)
				await runner.tree.process_frame
				btn_home.pressed.emit()
				if not got_sig[0]:
					err_msg = "Clicking '← 主菜单' did not emit return_to_menu_requested when connected!"

	gui.get_parent().remove_child(gui)
	gui.free()
	await runner.tree.process_frame
	runner.root.size = prev_size
	return err_msg

func _test_u04() -> String:
	var err_msg: String = ""
	var main_packed := load("res://scenes/main/Main.tscn") as PackedScene
	if main_packed == null:
		return "Failed to load Main.tscn!"
	var ms := main_packed.instantiate() as MainScene
	runner.root.add_child(ms)
	await runner.tree.process_frame
	await runner.tree.process_frame

	# 1. Startup must use dedicated MenuDiorama and keep battle ArenaBuilder empty
	if ms.menu_diorama == null or not is_instance_valid(ms.menu_diorama):
		err_msg = "MainScene did not instantiate dedicated MenuDiorama at startup!"
	elif ms._has_active_battle_arena:
		err_msg = "MainScene should not have _has_active_battle_arena=true at startup!"
	elif ms.arena_node.get_child_count() != 0:
		err_msg = "Battle arena_node should remain empty at startup (got %d children)!" % ms.arena_node.get_child_count()
	elif not (ms.ui._ml_progress_bar is UISumieWidgets.ShurikenProgressBar):
		err_msg = "GameUI loading overlay does not use ShurikenProgressBar!"

	# 2. Entering Lobby -> switching maps -> returning to Main Menu must NOT rebuild arena or recreate MenuDiorama
	var initial_diorama_id: int = ms.menu_diorama.get_instance_id() if ms.menu_diorama != null else 0
	if err_msg.is_empty():
		ms.ui.start_weapon_select_requested.emit()
		await runner.tree.process_frame
		ms._on_lobby_map_changed(MapDefinition.MAP_GALE_CANYON)
		ms._on_lobby_map_changed(MapDefinition.MAP_FROZEN_LAKE)
		await runner.tree.process_frame
		if ms._has_active_battle_arena or ms.arena_node.get_child_count() != 0:
			err_msg = "Browsing maps in lobby unexpectedly triggered 3D battle arena build!"
		else:
			ms._return_to_main_menu()
			await runner.tree.process_frame
			if ms._is_returning_to_menu or ms.ui.is_match_loading_visible():
				err_msg = "Returning from lobby to main menu unexpectedly triggered async reload screen!"
			elif ms.menu_diorama == null or ms.menu_diorama.get_instance_id() != initial_diorama_id:
				err_msg = "Returning from lobby unnecessarily recreated MenuDiorama!"
			elif not ms.ui.main_menu_panel.visible:
				err_msg = "Returning from lobby did not show main_menu_panel!"

	# 3. Entering an active battle unloads MenuDiorama and builds arena_node; exiting battle reloads MenuDiorama asynchronously
	if err_msg.is_empty():
		ms._start_new_match(&"straight", &"straight")
		await runner.tree.process_frame
		if ms.menu_diorama != null:
			err_msg = "Entering battle did not unload MenuDiorama!"
		elif not ms._has_active_battle_arena or ms.arena_node.get_child_count() == 0:
			err_msg = "Entering battle did not build battle arena_node!"
		else:
			ms._return_to_main_menu()
			if not ms._is_returning_to_menu or not ms.ui.is_match_loading_visible():
				err_msg = "Exiting from active battle did not open async return-to-menu loading overlay!"
			else:
				for _f in range(12):
					await runner.tree.process_frame
					if not ms._is_returning_to_menu:
						break
				if ms._is_returning_to_menu:
					err_msg = "Async return-to-menu did not finish within 12 frames!"
				elif ms._has_active_battle_arena or ms.arena_node.get_child_count() != 0:
					err_msg = "Exiting battle did not clear battle arena_node!"
				elif ms.menu_diorama == null or not is_instance_valid(ms.menu_diorama):
					err_msg = "Exiting battle did not reload dedicated MenuDiorama!"
				elif not ms.ui.main_menu_panel.visible or ms.ui.is_match_loading_visible():
					err_msg = "Exiting battle did not cleanly reveal main_menu_panel and hide loading overlay!"

	# 4. Verify BootLoadingScreen also uses ShurikenProgressBar
	if err_msg.is_empty():
		var boot_packed := load("res://scenes/boot/BootSplash.tscn") as PackedScene
		var boot_inst := boot_packed.instantiate() as BootLoadingScreen
		boot_inst.preview_only = true
		runner.root.add_child(boot_inst)
		await runner.tree.process_frame
		if not (boot_inst._progress_bar is UISumieWidgets.ShurikenProgressBar):
			err_msg = "BootLoadingScreen does not use ShurikenProgressBar!"
		else:
			boot_inst.set_preview_state(0.65, 3, 0)
			if absf(boot_inst._progress_bar.progress - 0.65) > 0.01:
				err_msg = "BootLoadingScreen ShurikenProgressBar progress mismatch!"
		boot_inst.get_parent().remove_child(boot_inst)
		boot_inst.free()

	ms.get_parent().remove_child(ms)
	ms.free()
	await runner.tree.process_frame
	return err_msg

func _test_u05() -> String:
	var ui := GameUI.new()
	runner.root.add_child(ui)
	await runner.tree.process_frame

	var err_msg := ""
	if not (ui.controls_panel is NinjaScrollCodex):
		err_msg = "controls_panel is not NinjaScrollCodex!"
	else:
		var codex := ui.controls_panel as NinjaScrollCodex
		if codex.get_chapter_count() != 5:
			err_msg = "Expected 5 chapters in NinjaScrollCodex, got %d" % codex.get_chapter_count()
		elif codex.get_page_count() != 17:
			err_msg = "Expected 17 pages in NinjaScrollCodex, got %d" % codex.get_page_count()
		else:
			# Verify all 12 ranged weapons are covered with zero omissions (1 dedicated page each)
			var covered: Dictionary = {}
			for wid: StringName in NinjaScrollCodex.WEAPON_ORDER:
				covered[wid] = true
			for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
				if not covered.has(wid):
					err_msg = "Weapon %s missing from NinjaScrollCodex WEAPON_ORDER!" % String(wid)
					break

			# Walk every single page (0..16) and verify clean render, unroll/roll-up & navigation
			if err_msg.is_empty():
				ui.show_main_menu()
				ui.open_controls_codex(ui.main_menu_panel, 0, true)
				await runner.tree.process_frame
				if not codex.visible or ui.main_menu_panel.visible:
					err_msg = "open_controls_codex did not show codex and hide main_menu_panel!"
				else:
					codex.open_scroll(0, false)
					for p in range(codex.get_page_count()):
						codex.go_to_page(p, false)
						await runner.tree.process_frame
						if codex.get_current_page() != p:
							err_msg = "go_to_page(%d) failed, current=%d" % [p, codex.get_current_page()]
							break
						if codex.get_page_title(p).is_empty():
							err_msg = "Page %d has empty title!" % p
							break
					if err_msg.is_empty():
						codex.go_to_page(1, false)
						if codex.get_current_page() != 1:
							err_msg = "go_to_page(1) expected 1, got %d" % codex.get_current_page()
						# Closing from main menu returns to main menu
						codex.close_scroll(false)
						await runner.tree.process_frame
						if codex.visible or not ui.main_menu_panel.visible:
							err_msg = "Closing codex did not return to main_menu_panel!"
						# Opening from pause menu and closing returns to pause menu
						if err_msg.is_empty():
							ui.show_pause(true, false)
							ui.open_controls_codex(ui.pause_panel, 3, false)
							await runner.tree.process_frame
							if not codex.visible or ui.pause_panel.visible:
								err_msg = "Opening codex from pause_panel failed!"
							else:
								codex.close_scroll(false)
								await runner.tree.process_frame
								if codex.visible or not ui.pause_panel.visible:
									err_msg = "Closing codex opened from pause_panel did not return to pause_panel!"

	ui.get_parent().remove_child(ui)
	ui.free()
	await runner.tree.process_frame
	return err_msg

func _test_g05() -> String:
	var prev_fog_en: bool = AppSettings.fog_of_war_enabled
	var prev_fog_mode: StringName = AppSettings.fog_of_war_mode
	var prev_map: StringName = AppSettings.selected_map_id
	var err_msg: String = ""

	# 1. Settings cycle includes &"blind_back" ("孤影盲背") & flags first-person arena mode
	AppSettings.fog_of_war_mode = &"deep_hunt"
	AppSettings.fog_of_war_enabled = true
	AppSettings.cycle_fog_mode()
	if AppSettings.fog_of_war_mode != &"blind_back" or not AppSettings.fog_of_war_enabled or not AppSettings.is_first_person_fog_mode():
		err_msg = "cycle_fog_mode after deep_hunt should enter blind_back! got=%s" % String(AppSettings.fog_of_war_mode)
	elif AppSettings.get_fog_mode_label(&"blind_back") != "孤影盲背":
		err_msg = "Unexpected blind_back label: %s" % AppSettings.get_fog_mode_label(&"blind_back")

	# 2. VisionSystem &"blind_back" fairness: sees enemy ahead up to 22m, blind behind beyond 1.35m (fair for both Player & AI!)
	if err_msg.is_empty():
		var md := MapDefinition.load_map(MapDefinition.MAP_CRESCENT_SHRINE)
		var mc := MatchController.new()
		mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), md)
		mc.start_match(&"straight", &"straight", 551, null, null, false, -1, true, true, &"blind_back")
		mc.force_active_phase()
		mc.player_actor.pos = Vector2(0.0, 2.0)
		mc.player_actor.facing_dir = Vector2(0.0, -1.0) # facing North (-Z)
		# Enemy 4.5m BEHIND player (South +Z) -> must NOT be visible in blind_back!
		mc.ai_actor.pos = Vector2(0.0, 6.5)
		mc.ai_actor.facing_dir = Vector2(0.0, 1.0) # AI facing South (away from player!)
		mc.step_tick({})
		if mc.vision_sys.fog_mode != &"blind_back":
			err_msg = "VisionSystem did not keep fog_mode == blind_back!"
		elif mc.vision_sys.is_actor_visible_to_viewer(mc.ai_actor.actor_id):
			err_msg = "blind_back should hide enemy 4.5m behind player!"
		else:
			# AI also has blind back: AI facing South must NOT see player 4.5m behind AI!
			var ai_c := AIController.new()
			ai_c.setup(load("res://data/ai/chunin_akakiba.tres"), mc.arena, 552)
			ai_c._update_perception(mc.ai_actor, mc.player_actor, mc, mc.sim_tick)
			if ai_c.enemy_visible:
				err_msg = "AI saw player 4.5m behind its back in blind_back mode!"
		# Enemy 7.0m IN FRONT of player (East +X) along clear center axis (y=0) -> MUST be visible!
		if err_msg.is_empty():
			mc.player_actor.pos = Vector2(-3.5, 0.0)
			mc.player_actor.facing_dir = Vector2(1.0, 0.0)
			mc.ai_actor.pos = Vector2(3.5, 0.0)
			var look_e := CombatCommand.new()
			look_e.aim = Vector2(1.0, 0.0)
			mc.step_tick({1: look_e})
			if not mc.vision_sys.is_actor_visible_to_viewer(mc.ai_actor.actor_id):
				err_msg = "blind_back failed to see enemy 7.0m directly in front of player!"

	# 3. PlayerInputAdapter first-person yaw/pitch mouse rotation & center-ray aim
	if err_msg.is_empty():
		var pia := PlayerInputAdapter.new()
		pia.first_person_mode = true
		pia.set_fp_look_dir_2d(Vector2(0.0, -1.0))
		if pia.get_fp_forward_2d().distance_to(Vector2(0.0, -1.0)) > 0.01:
			err_msg = "set_fp_look_dir_2d failed to align forward to North!"
		else:
			var yaw_before: float = pia.fp_yaw
			pia.apply_fp_mouse_motion(Vector2(100.0, -50.0))
			if pia.fp_yaw >= yaw_before:
				err_msg = "Moving mouse right should turn fp_yaw right (decrease yaw)!"
			var cmd_fp := pia.sample_command(Vector2.ZERO, null, null, 0.3, false, null, [], null, 0, 1)
			if cmd_fp.aim.distance_to(pia.get_fp_forward_2d()) > 0.01:
				err_msg = "First-person sampled CombatCommand.aim did not match fp_forward!"

	# 4. MainScene live launch in blind_back -> Perspective camera + hidden self body + overhead fog veil disabled + clean restore to Ortho on menu return!
	if err_msg.is_empty():
		var prev_k_idx_g05: int = AppSettings.player_katana_bar_index
		AppSettings.player_katana_bar_index = 0
		AppSettings.selected_map_id = MapDefinition.MAP_CRESCENT_SHRINE
		AppSettings.fog_of_war_mode = &"blind_back"
		AppSettings.fog_of_war_enabled = true
		var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
		var main_inst: MainScene = main_scn.instantiate() as MainScene
		runner.root.add_child(main_inst)
		await runner.tree.process_frame
		AppSettings.player_katana_bar_index = 0
		main_inst._start_new_match(&"straight", &"straight", ActorBuild.create_empty(0), ActorBuild.create_empty(0), false)
		main_inst.match_ctrl.force_active_phase()
		await runner.tree.process_frame
		await runner.tree.process_frame
		if main_inst.camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
			err_msg = "blind_back arena did not switch camera to PROJECTION_PERSPECTIVE!"
		elif not main_inst.player_input.first_person_mode:
			err_msg = "blind_back arena did not enable player_input.first_person_mode!"
		elif not main_inst.player_visual._first_person_hidden:
			err_msg = "blind_back arena did not hide player's own 3D body mesh!"
		elif main_inst.arena_node.fog_of_war_mesh != null and main_inst.arena_node.fog_of_war_mesh.visible:
			err_msg = "Overhead 2D FogOfWarVeil should be hidden in first-person camera mode!"
		elif not main_inst.ui.first_person_cursor_capture:
			err_msg = "blind_back arena did not enable first_person_cursor_capture on GameUI!"
		elif main_inst.ui._hud_minimap == null or not main_inst.ui._hud_minimap.visible:
			err_msg = "First-person radar minimap should be visible in blind_back arena mode!"
		elif main_inst.fp_viewmodel == null or not main_inst.fp_viewmodel.visible or not main_inst.fp_viewmodel.katana_rig.visible:
			err_msg = "First-person ViewModel should be visible holding Katana by default!"
		elif main_inst.ui._fp_sens_slider == null or main_inst.ui._fp_fov_slider == null:
			err_msg = "Settings modal missing First-Person sensitivity or FOV sliders!"
		else:
			# Verify switching to shuriken swaps ViewModel to ShurikenRig & enables 3D trajectory preview in FPV while hiding ground ring!
			main_inst.player_input.holding_katana = false
			main_inst.fp_viewmodel.sync_state(true, main_inst.match_ctrl.player_actor, false, main_inst.match_ctrl.sim_tick, 0.016)
			main_inst.presentation.update_visuals(main_inst.match_ctrl, main_inst.ai_ctrl, Vector2(0.0, -4.0), true, 0.016, 1.0, false, true)
			if not main_inst.fp_viewmodel.shuriken_rig.visible or main_inst.fp_viewmodel.katana_rig.visible:
				err_msg = "First-person ViewModel did not switch to ShurikenRig when holding_katana=false!"
			elif main_inst.presentation.reticle_root.visible or not main_inst.presentation.aim_line_inst.visible:
				err_msg = "FPV shuriken stance should hide ground ring while keeping 3D aim_line_inst visible!"
			# Verify FPV nearby foliage anti-clipping fade activates when standing next to shrine_grass_w (-8.5, 1.5)
			if err_msg.is_empty():
				for _ff in range(12):
					main_inst.arena_node.sync_interactive_occluders(main_inst.match_ctrl.vision_sys, Vector2(-8.5, 1.5), true, 0.05, true)
				var g_rec: Dictionary = main_inst.arena_node.occluder_visuals.get(&"shrine_grass_w", {})
				if float(g_rec.get("fp_fade", 0.0)) < 0.5:
					err_msg = "FPV nearby foliage failed to fade! fp_fade=%.2f" % float(g_rec.get("fp_fade", 0.0))
			# Verify approximate enemy radar blip is generated even when enemy is behind player!
			main_inst.match_ctrl.player_actor.pos = Vector2(0.0, 2.0)
			main_inst.match_ctrl.player_actor.facing_dir = Vector2(0.0, -1.0)
			main_inst.match_ctrl.ai_actor.pos = Vector2(0.0, 6.5)
			main_inst.match_ctrl.step_tick({})
			main_inst.ui._hud_minimap.update_from_match(main_inst.match_ctrl, 0.06)
			# Verify first-person presentation visibility stays TRUE when enemy is in open arena even if facing_dir flipped during dodge!
			var fp_vis_open: bool = main_inst.match_ctrl.vision_sys.is_actor_visible_in_first_person(
				main_inst.match_ctrl.player_actor, main_inst.match_ctrl.ai_actor, main_inst.match_ctrl.arena, main_inst.match_ctrl.proj_sys, main_inst.match_ctrl.sim_tick
			)
			var blips: Array[Dictionary] = main_inst.ui._hud_minimap.get_fpv_radar_blips()
			if not err_msg.is_empty():
				pass
			elif not fp_vis_open:
				err_msg = "First-person presentation visibility should NOT hide open-field enemy when facing_dir turns!"
			elif blips.is_empty():
				err_msg = "First-person radar minimap failed to emit approximate enemy radar blip!"
			elif bool(blips[0].get("exact", true)):
				err_msg = "Unseen enemy behind player should emit approximate (non-exact) radar blip!"
			elif (blips[0]["pos"] as Vector2).distance_to(main_inst.match_ctrl.ai_actor.pos) > 3.5:
				err_msg = "Approximate enemy radar blip drifted too far from actual position!"
			else:
				# Return to menu -> must cleanly restore Orthogonal camera, visible player body & hidden ViewModel!
				main_inst._position_menu_diorama()
				await runner.tree.process_frame
				if main_inst.camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
					err_msg = "Returning to menu from blind_back failed to restore PROJECTION_ORTHOGONAL!"
				elif main_inst.player_visual._first_person_hidden:
					err_msg = "Returning to menu from blind_back failed to restore player body visibility!"
				elif main_inst.fp_viewmodel.visible:
					err_msg = "Returning to menu from blind_back failed to hide FirstPersonViewModel!"
		main_inst.presentation.clear_round_fx()
		main_inst.get_parent().remove_child(main_inst)
		main_inst.free()
		AppSettings.player_katana_bar_index = prev_k_idx_g05
		await runner.tree.process_frame

	AppSettings.fog_of_war_enabled = prev_fog_en
	AppSettings.fog_of_war_mode = prev_fog_mode
	AppSettings.selected_map_id = prev_map
	return err_msg


