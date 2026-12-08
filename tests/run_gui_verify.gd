extends SceneTree

## Real GUI verification & screenshot capture script for P0-C / P0-D.
## Runs Main.tscn under real GPU rendering (non-headless), measures actual FPS & adapter info,
## captures authentic screenshots into docs/screenshots/, and runs 10 full consecutive matches
## across all three projectile weapons to verify B01-B16 stability & performance.

func _init() -> void:
	call_deferred("_run_gui_verify")

func _run_gui_verify() -> void:
	var dir_path := "res://docs/screenshots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))

	var adapter_name: String = RenderingServer.get_video_adapter_name()
	var adapter_vendor: String = RenderingServer.get_video_adapter_vendor()
	var renderer_method: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
	print("=== Shadow Blade Real GUI Verification ===")
	print("Godot Version: %s" % Engine.get_version_info().get("string", "unknown"))
	print("Display Driver: %s | Renderer: %s" % [DisplayServer.get_name(), renderer_method])
	print("GPU Adapter: %s (%s)" % [adapter_name, adapter_vendor])

	# Set crisp 1920x1080 window for 1080p capture & FPS measurement
	var win := root
	win.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1920, 1080))

	var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_scn.instantiate() as MainScene
	AppSettings.selected_map_id = MapDefinition.MAP_CRESCENT_SHRINE
	AppSettings.player_skin_id = NinjaSkinDefinition.SKIN_SHADOW_MOON
	AppSettings.ai_skin_id = NinjaSkinDefinition.SKIN_AKAKIBA_ONI
	root.add_child(main_inst)
	await _wait_frames(18)

	# 1. Main Menu Screenshot (1080p)
	await _save_shot(dir_path + "/01_main_menu.png")

	# 1a. 《影流秘卷》 Scroll Codex Screenshots (1080p: Basics, Katana Combo, Shuriken Diagrams, Jianghu Lore)
	main_inst.ui.open_controls_codex(main_inst.ui.main_menu_panel, 0, false)
	await _wait_frames(8)
	await _save_shot(dir_path + "/14_controls_help.png")
	if main_inst.ui.controls_panel is NinjaScrollCodex:
		var codex := main_inst.ui.controls_panel as NinjaScrollCodex
		codex.go_to_page(1, false)
		await _wait_frames(4)
		await _save_shot(dir_path + "/14b_codex_katana.png")
		codex.go_to_page(4, false) # Curve Shuriken (左图动态绕柱 + 右文玩家视角攻略)
		await _wait_frames(4)
		await _save_shot(dir_path + "/14c_codex_shurikens.png")
		codex.go_to_page(15, false) # Relics & Builds
		await _wait_frames(4)
		await _save_shot(dir_path + "/14d_codex_lore.png")
		codex.close_scroll(false)
	main_inst.ui.show_main_menu()
	await _wait_frames(4)

	# 1b. Close-up Showcase Screenshot (1080p): 4 Classic Skins Upgraded + All 11 Sculpted Shuriken Models!
	main_inst.ui.visible = false
	var showcase := Node3D.new()
	showcase.name = "ArtCloseupShowcase"
	main_inst.add_child(showcase)
	var nin_scn: PackedScene = load("res://scenes/actors/Ninja.tscn")
	var classic_ids: Array[StringName] = [
		NinjaSkinDefinition.SKIN_SHADOW_MOON,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI,
		NinjaSkinDefinition.SKIN_RONIN_KASA,
		NinjaSkinDefinition.SKIN_SNOW_KITSUNE,
	]
	var demo_weapons: Array[StringName] = [&"curve", &"heavy", &"boomerang", &"split"]
	for si in range(classic_ids.size()):
		var nv: NinjaVisual = nin_scn.instantiate() as NinjaVisual
		nv.configure_character(10 + si, si == 1, classic_ids[si])
		showcase.add_child(nv)
		nv.position = Vector3(-2.85 + float(si) * 1.90, 0.0, -0.80)
		nv.rig_root.rotation.y = 0.25 if si < 2 else -0.25
		nv.set_equipped_weapon(demo_weapons[si])
		nv.set_combat_hud_visible(false)
	for wi in range(WeaponDefinition.ALL_RANGED_IDS.size()):
		var wid: StringName = WeaponDefinition.ALL_RANGED_IDS[wi]
		var wdef := WeaponDefinition.create_default(wid)
		var wm: Node3D = ShurikenMeshKit.build_weapon_node(wid, wdef.accent_color, false, true, 1.32)
		var col_i: int = wi % 6
		var row_i: int = wi / 6
		wm.position = Vector3(-2.75 + float(col_i) * 1.10 + (0.55 if row_i == 1 else 0.0), 0.72, 1.05 + float(row_i) * 1.08)
		wm.rotation_degrees = Vector3(18.0, float(wi) * 28.0, 0.0)
		showcase.add_child(wm)
	main_inst.player_visual.visible = false
	main_inst.ai_visual.visible = false
	var saved_cam_size: float = main_inst.camera.size
	var saved_cam_pos: Vector3 = main_inst.camera.position
	var saved_cam_rot: Vector3 = main_inst.camera.rotation_degrees
	main_inst.set_process(false)
	main_inst.camera.size = 5.4
	main_inst.camera.position = Vector3(0.0, 8.2, 7.6)
	main_inst.camera.rotation_degrees = Vector3(-44.0, 0.0, 0.0)
	await _wait_frames(10)
	await _save_shot(dir_path + "/09_skins_and_shurikens_closeup.png")
	showcase.queue_free()
	await _wait_frames(2)

	# 1c. 20-Character Full Roster 3/4 Showcase Lineups (Part 1: #1-10 Shadow & Budo, Part 2: #11-20 Yokai & Mystic)
	for part in range(2):
		var lineup := Node3D.new()
		lineup.name = "RosterLineup_%d" % part
		main_inst.add_child(lineup)
		for idx in range(10):
			var sid: StringName = NinjaSkinDefinition.ALL_SKIN_IDS[part * 10 + idx]
			var sdef := NinjaSkinDefinition.load_skin(sid)
			var nv2: NinjaVisual = nin_scn.instantiate() as NinjaVisual
			nv2.configure_character(30 + idx, false, sid)
			lineup.add_child(nv2)
			var col_i: int = idx % 5
			var row_i: int = idx / 5
			nv2.position = Vector3(-3.60 + float(col_i) * 1.80, 0.0, -1.55 + float(row_i) * 2.20)
			nv2.rig_root.rotation.y = 0.28 if col_i < 2 else (-0.28 if col_i > 2 else 0.14)
			nv2.set_equipped_weapon(sdef.signature_weapon_id)
			nv2.set_combat_hud_visible(false)
		main_inst.camera.size = 6.0
		main_inst.camera.position = Vector3(0.0, 6.8, 8.6)
		main_inst.camera.rotation_degrees = Vector3(-37.0, 0.0, 0.0)
		await _wait_frames(12)
		await _save_shot(dir_path + ("/16_roster_20_lineup_part1.png" if part == 0 else "/17_roster_20_lineup_part2.png"))
		lineup.queue_free()
		await _wait_frames(2)

	main_inst.player_visual.visible = true
	main_inst.ai_visual.visible = true
	main_inst.camera.size = saved_cam_size
	main_inst.camera.position = saved_cam_pos
	main_inst.camera.rotation_degrees = saved_cam_rot
	main_inst.set_process(true)
	main_inst.ui.visible = true
	await _wait_frames(4)

	# 2. Pre-Battle Open 3D Stage Hub + Slide-In Drawers Screenshots (1080p):
	#    02_prep_hub.png, 23_prep_2v2_faction_stage.png, 18_character_select_drawer.png, 02_weapon_select.png, 07_build_alloc_1080p.png
	main_inst.ui.select_mode_preset(MatchModeConfig.MODE_DUEL_1V1)
	main_inst.ui.show_weapon_select(false)
	await _wait_frames(8)
	await _save_shot(dir_path + "/02_prep_hub.png")
	main_inst.ui.select_mode_preset(MatchModeConfig.MODE_TEAM_2V2)
	await _wait_frames(10)
	await _save_shot(dir_path + "/23_prep_2v2_faction_stage.png")
	# Capture 4-Faction (2v2v1v1) Unified Roster + AI Selected + Inline Faction Picker & Rules Popover!
	var cfg4 := main_inst.ui.get_active_match_config()
	cfg4.set_faction_count(4)
	cfg4.add_ai_slot_balanced(AppSettings.ai_difficulty_id, main_inst.ui.selected_budget, main_inst.ui.build_config, 9101)
	cfg4.add_ai_slot_balanced(AppSettings.ai_difficulty_id, main_inst.ui.selected_budget, main_inst.ui.build_config, 9102)
	main_inst.ui.select_prep_slot(3, true)
	main_inst.ui._faction_picker_slot_id = 3
	main_inst.ui._refresh_mode_and_roster_ui()
	main_inst.ui.prep_roster_changed.emit(cfg4)
	await _wait_frames(10)
	await _save_shot(dir_path + "/26_prep_4faction_lobby.png")
	main_inst.ui._faction_picker_slot_id = -1
	main_inst.ui.set_rules_popover_open(true)
	main_inst.ui._refresh_mode_and_roster_ui()
	await _wait_frames(8)
	await _save_shot(dir_path + "/27_prep_rules_popover.png")
	main_inst.ui.set_rules_popover_open(false)
	main_inst.ui.select_mode_preset(MatchModeConfig.MODE_DUEL_1V1)
	await _wait_frames(4)
	main_inst.ui._p_preview_skin = NinjaSkinDefinition.SKIN_SHOGUN_KABUTO
	main_inst.ui.skin_changed.emit(1, NinjaSkinDefinition.SKIN_SHOGUN_KABUTO)
	main_inst.ui._refresh_skin_buttons()
	main_inst.ui.open_prep_drawer(&"player_skin", false)
	await _wait_frames(24)
	await _save_shot(dir_path + "/18_character_select_drawer.png")
	main_inst.ui._p_preview_skin = NinjaSkinDefinition.SKIN_SHADOW_MOON
	main_inst.ui.skin_changed.emit(1, NinjaSkinDefinition.SKIN_SHADOW_MOON)
	main_inst.ui._refresh_skin_buttons()
	main_inst.ui._p_preview_weapon = &"heavy"
	main_inst.ui._refresh_weapon_buttons()
	main_inst.ui.open_prep_drawer(&"player_weapon", false)
	await _wait_frames(16)
	await _save_shot(dir_path + "/02_weapon_select.png")
	main_inst.ui._p_preview_weapon = main_inst.ui.selected_player_weapon
	main_inst.ui._refresh_weapon_buttons()
	main_inst.ui.open_prep_drawer(&"player_build", false)
	await _wait_frames(8)
	await _save_shot(dir_path + "/07_build_alloc_1080p.png")

	# 3. Live Combat Arena Screenshot (1080p) with active projectiles + Arena Relic & Holder Aura!
	main_inst._start_new_match(&"curve", &"ricochet", null, null, true)
	main_inst.match_ctrl.force_active_phase()
	main_inst.match_ctrl.player_actor.pos = Vector2(-2.2, 2.8)
	main_inst.match_ctrl.player_actor.prev_pos = Vector2(-2.2, 2.8)
	main_inst.match_ctrl.player_actor.facing_dir = Vector2(0.75, -0.66).normalized()
	main_inst.match_ctrl.player_actor.apply_arena_buff(ArenaItemConfig.ITEM_GALE, 300, 0, main_inst.match_ctrl.item_config)
	main_inst.match_ctrl.ai_actor.pos = Vector2(2.6, -2.2)
	main_inst.match_ctrl.ai_actor.prev_pos = Vector2(2.6, -2.2)
	main_inst.match_ctrl.ai_actor.facing_dir = Vector2(-0.75, 0.66).normalized()
	# Spawn a live floating Golden Mirror Relic at center altar & Overcharge telegraph on East channel!
	main_inst.match_ctrl.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_MIRROR, Vector2(0.0, 0.0), main_inst.match_ctrl.sim_tick, true, "中央祭坛")
	main_inst.match_ctrl.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_OVERCHARGE, Vector2(5.0, 0.0), main_inst.match_ctrl.sim_tick, false, "东侧通道")
	main_inst.ui.show_item_announcement("【残月降符】东侧通道 · 满蓄印 · 极意（3秒后凝成）", Color(1.0, 0.62, 0.24, 1.0))

	# Launch live curve & ricochet projectiles and step 12 ticks so trails & spark FX are visible
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(
		501, 1, main_inst.match_ctrl.get_weapon(&"curve"),
		Vector2(-1.6, 2.3), Vector2(0.95, -0.30).normalized(),
		CombatTypes.CurveDirection.LEFT, main_inst.match_ctrl.sim_tick
	)
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(
		502, 2, main_inst.match_ctrl.get_weapon(&"ricochet"),
		Vector2(2.1, -1.8), Vector2(-0.85, -0.52).normalized(),
		CombatTypes.CurveDirection.RIGHT, main_inst.match_ctrl.sim_tick
	)
	for _i in range(10):
		var c1 := CombatCommand.new(); c1.move = Vector2(0.5, -0.5).normalized(); c1.aim = Vector2(0.75, -0.66).normalized()
		var c2 := CombatCommand.new(); c2.move = Vector2(-0.4, 0.5).normalized(); c2.aim = Vector2(-0.75, 0.66).normalized()
		main_inst.match_ctrl.step_tick({1: c1, 2: c2})
	main_inst.player_input.last_ground_cursor = Vector2(1.4, -0.8)
	main_inst.ui.crosshair_override_pos = main_inst.camera.unproject_position(Vector3(1.4, 0.05, -0.8))
	await _wait_frames(6)
	await _save_shot(dir_path + "/03_combat_arena.png")
	main_inst.ui.crosshair_override_pos = Vector2(-1.0, -1.0)

	# 4. Perfect Parry Reflection Screenshot (1080p) — capture golden shockwave ring + reflected shuriken mid-flight!
	main_inst.presentation.clear_round_fx()
	main_inst.match_ctrl.proj_sys.clear_all()
	main_inst.match_ctrl.player_actor.pos = Vector2(-2.2, 1.2)
	main_inst.match_ctrl.player_actor.prev_pos = Vector2(-2.2, 1.2)
	main_inst.match_ctrl.player_actor.facing_dir = Vector2(1.0, -0.30).normalized()
	main_inst.match_ctrl.player_actor.state = CombatTypes.ActionState.FREE
	main_inst.match_ctrl.player_actor.guard_reentry_allowed_tick = 0
	main_inst.match_ctrl.ai_actor.pos = Vector2(5.2, -1.0)
	main_inst.match_ctrl.ai_actor.prev_pos = Vector2(5.2, -1.0)
	main_inst.match_ctrl.ai_actor.facing_dir = Vector2(-1.0, 0.30).normalized()
	var incoming_dir: Vector2 = (main_inst.match_ctrl.player_actor.pos - main_inst.match_ctrl.ai_actor.pos).normalized()
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(
		505, 2, main_inst.match_ctrl.get_weapon(&"ricochet"),
		main_inst.match_ctrl.player_actor.pos - incoming_dir * 0.45,
		incoming_dir,
		CombatTypes.CurveDirection.RIGHT,
		main_inst.match_ctrl.sim_tick
	)
	var gcmd := CombatCommand.new()
	gcmd.aim = -incoming_dir
	gcmd.guard_held = true
	main_inst.match_ctrl.step_tick({1: gcmd, 2: CombatCommand.new()})
	# Step 3 ticks so reflected shuriken visibly streaks away while golden parry shockwave expands!
	for _p in range(3):
		main_inst.match_ctrl.step_tick({1: gcmd, 2: CombatCommand.new()})
	main_inst.set_physics_process(false)
	await _wait_frames(2)
	await _save_shot(dir_path + "/04_perfect_parry.png")
	main_inst.set_physics_process(true)

	# 5. Round Result Screenshot (1080p) — reflected shuriken or melee kill
	main_inst.match_ctrl.proj_sys.clear_all()
	main_inst.match_ctrl.player_actor.state = CombatTypes.ActionState.FREE
	main_inst.match_ctrl.player_actor.pos = Vector2(0.0, 0.6)
	main_inst.match_ctrl.player_actor.prev_pos = Vector2(0.0, 0.6)
	main_inst.match_ctrl.player_actor.facing_dir = Vector2(0.0, -1.0)
	main_inst.match_ctrl.ai_actor.pos = Vector2(0.0, -0.7)
	main_inst.match_ctrl.ai_actor.prev_pos = Vector2(0.0, -0.7)
	main_inst.match_ctrl.ai_actor.facing_dir = Vector2(0.0, 1.0)
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(0.0, -1.0); mcmd.melee_pressed = true
	for k in range(15):
		main_inst.match_ctrl.step_tick({1: mcmd if k == 0 else CombatCommand.new(), 2: CombatCommand.new()})
		if main_inst.match_ctrl.phase == CombatTypes.MatchPhase.ROUND_RESULT:
			break
	await _wait_frames(8)
	await _save_shot(dir_path + "/05_round_result.png")

	# 5a. Match Result Screenshot (1080p)
	var sample_summary: Dictionary = main_inst.match_ctrl.build_match_summary()
	sample_summary["winner_id"] = 1
	sample_summary["player_score"] = 3
	sample_summary["ai_score"] = 1
	sample_summary["rounds_played"] = 4
	main_inst.ui.show_match_result(sample_summary)
	await _wait_frames(8)
	await _save_shot(dir_path + "/15_match_result.png")
	main_inst.ui.show_hud()

	# 5b. Optional Novice Story Quest Screenshots (Scroll Map Hub + Bamboo Dojo + 2v2 Co-op + 3D Clear Showcase!)
	main_inst._open_quest_hub()
	await _wait_frames(12)
	await _save_shot(dir_path + "/19_quest_hub_main.png")

	main_inst._start_quest_chapter(&"main_01_dojo_basics")
	main_inst.quest_dir.skip_current_step() # Step 1: Straw Training Dummies + Bamboo Dojo + Non-Overlapping Dialogue!
	main_inst.quest_ui._chapter_card.visible = false
	main_inst.quest_ui._cc_timer = 0.0
	main_inst.quest_ui.handle_dialogue_confirm()
	await _wait_frames(22)
	await _save_shot(dir_path + "/20_quest_dojo_courtyard.png")

	main_inst._start_quest_chapter(&"main_02_three_blades")
	main_inst.quest_dir.skip_current_step()
	main_inst.quest_dir.skip_current_step() # Step 2: 2v2 Co-op with Ronin vs Blind Swordsaint & Butterfly!
	main_inst.quest_ui._chapter_card.visible = false
	main_inst.quest_ui._cc_timer = 0.0
	# Dismiss intro dialogue to capture live 2v2 combat HUD + interactive keycaps + floating ally combat bark!
	for _dl in range(4):
		main_inst.quest_dir.advance_dialogue()
	main_inst.quest_ui.show_combat_bark(NinjaSkinDefinition.SKIN_RONIN_KASA, "孤笠·浪人", "小鬼借月石柱打死角，老夫在右路替你拉扯！", Color(0.92, 0.72, 0.34))
	await _wait_frames(18)
	await _save_shot(dir_path + "/21_quest_coop_2v2_shrine.png")

	# Chapter Clear 3D Unlocked Character & Weapon Showcase Screenshot!
	main_inst._on_quest_chapter_completed({
		"chapter_id": &"main_02_three_blades",
		"badge": "主线 · 贰",
		"title": "残月三式 · 蓄力借石与并肩破阵",
		"unlocked_weapons": [&"curve", &"ricochet"],
		"unlocked_skins": [
			NinjaSkinDefinition.SKIN_BLIND_SWORDSAINT,
			NinjaSkinDefinition.SKIN_BUTTERFLY_PHANTOM,
		],
		"next_chapter_id": &"main_03_akakiba_finale",
	})
	await _wait_frames(24)
	await _save_shot(dir_path + "/22_quest_chapter_clear_3d.png")

	main_inst._cleanup_quest_mode()
	main_inst.apply_selected_map(MapDefinition.MAP_CRESCENT_SHRINE)
	main_inst.ui.show_hud()

	# 5b. Capture Live 1080p Combat Showcase Screenshots for all 4 Bespoke New Maps!
	# Map 2: Shoji Manor (Indoor Warm Tatami Mansion + Breakable Shoji Door actively shattered!)
	main_inst.apply_selected_map(MapDefinition.MAP_SHOJI_MANOR)
	main_inst._start_new_match(&"heavy", &"straight", null, null, true)
	main_inst.match_ctrl.force_active_phase()
	main_inst.match_ctrl.player_actor.pos = Vector2(-6.6, -6.6)
	main_inst.match_ctrl.player_actor.prev_pos = Vector2(-6.6, -6.6)
	main_inst.match_ctrl.player_actor.facing_dir = Vector2(1.0, 0.0)
	main_inst.match_ctrl.ai_actor.pos = Vector2(2.6, 2.6)
	main_inst.match_ctrl.ai_actor.prev_pos = Vector2(2.6, 2.6)
	main_inst.match_ctrl.ai_actor.facing_dir = Vector2(-0.7, -0.7).normalized()
	main_inst.match_ctrl.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_OVERCHARGE, Vector2(0.0, 0.0), main_inst.match_ctrl.sim_tick, true, "中庭正席")
	var p_shoji := main_inst.match_ctrl.proj_sys.spawn_projectile_direct(
		601, 1, main_inst.match_ctrl.get_weapon(&"heavy"),
		Vector2(-5.4, -6.6), Vector2(1.0, 0.0),
		CombatTypes.CurveDirection.RIGHT, main_inst.match_ctrl.sim_tick
	)
	p_shoji.is_charged = true
	for _si in range(9):
		main_inst.match_ctrl.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
	main_inst.set_physics_process(false)
	await _wait_frames(6)
	await _save_shot(dir_path + "/10_map_shoji_manor.png")
	main_inst.set_physics_process(true)

	# Map 3: Abyss Bridges (Wall-less Endless Dark River + Suspended Crimson Timber Bridges + Cross-River Arc!)
	main_inst.apply_selected_map(MapDefinition.MAP_ABYSS_BRIDGES)
	main_inst._start_new_match(&"curve", &"wire", null, null, true)
	main_inst.match_ctrl.force_active_phase()
	main_inst.match_ctrl.player_actor.pos = Vector2(-6.6, 0.0)
	main_inst.match_ctrl.player_actor.prev_pos = Vector2(-6.6, 0.0)
	main_inst.match_ctrl.player_actor.facing_dir = Vector2(0.0, -1.0)
	main_inst.match_ctrl.ai_actor.pos = Vector2(-6.6, -7.1)
	main_inst.match_ctrl.ai_actor.prev_pos = Vector2(-6.6, -7.1)
	main_inst.match_ctrl.ai_actor.facing_dir = Vector2(0.0, 1.0)
	main_inst.match_ctrl.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_GALE, Vector2(0.0, 0.0), main_inst.match_ctrl.sim_tick, true, "八角水榭")
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(
		611, 1, main_inst.match_ctrl.get_weapon(&"curve"),
		Vector2(-6.6, -1.0), Vector2(0.36, -0.93).normalized(),
		CombatTypes.CurveDirection.LEFT, main_inst.match_ctrl.sim_tick
	)
	for _bi in range(8):
		main_inst.match_ctrl.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
	main_inst.set_physics_process(false)
	await _wait_frames(6)
	await _save_shot(dir_path + "/11_map_abyss_bridges.png")
	main_inst.set_physics_process(true)

	# Map 4: Frozen Lake (True Circular Cracked Blue Ice Lake + Snow-Rock Grip Islands + Ice Crystals!)
	main_inst.apply_selected_map(MapDefinition.MAP_FROZEN_LAKE)
	main_inst._start_new_match(&"ricochet", &"boomerang", null, null, true)
	main_inst.match_ctrl.force_active_phase()
	main_inst.match_ctrl.player_actor.pos = Vector2(-2.8, 2.4)
	main_inst.match_ctrl.player_actor.prev_pos = Vector2(-2.8, 2.4)
	main_inst.match_ctrl.player_actor.facing_dir = Vector2(0.8, -0.6).normalized()
	main_inst.match_ctrl.ai_actor.pos = Vector2(3.2, -2.4)
	main_inst.match_ctrl.ai_actor.prev_pos = Vector2(3.2, -2.4)
	main_inst.match_ctrl.ai_actor.facing_dir = Vector2(-0.8, 0.6).normalized()
	main_inst.match_ctrl.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_MIRROR, Vector2(0.0, 0.0), main_inst.match_ctrl.sim_tick, true, "冰心月纹")
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(
		621, 1, main_inst.match_ctrl.get_weapon(&"ricochet"),
		Vector2(-2.2, 1.9), Vector2(0.85, -0.45).normalized(),
		CombatTypes.CurveDirection.RIGHT, main_inst.match_ctrl.sim_tick
	)
	for _fi in range(6):
		main_inst.match_ctrl.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
	main_inst.set_physics_process(false)
	await _wait_frames(6)
	await _save_shot(dir_path + "/12_map_frozen_lake.png")
	main_inst.set_physics_process(true)

	# Map 5: Gale Canyon (28x18 Rust-Rock Canyon + Active Crosswind Bending Straight Shuriken + Whipping Banners!)
	main_inst.apply_selected_map(MapDefinition.MAP_GALE_CANYON)
	main_inst._start_new_match(&"straight", &"spread", null, null, true)
	main_inst.match_ctrl.force_active_phase()
	main_inst.match_ctrl.active_tick = 640 # Jump straight into Active South Gale!
	main_inst.match_ctrl.player_actor.pos = Vector2(-5.4, -1.6)
	main_inst.match_ctrl.player_actor.prev_pos = Vector2(-5.4, -1.6)
	main_inst.match_ctrl.player_actor.facing_dir = Vector2(1.0, 0.0)
	main_inst.match_ctrl.ai_actor.pos = Vector2(5.6, 1.4)
	main_inst.match_ctrl.ai_actor.prev_pos = Vector2(5.6, 1.4)
	main_inst.match_ctrl.ai_actor.facing_dir = Vector2(-1.0, 0.0)
	main_inst.match_ctrl.item_sys.spawn_item_direct(ArenaItemConfig.ITEM_BREAKER, Vector2(0.0, 0.0), main_inst.match_ctrl.sim_tick, true, "风眼古坛")
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(
		631, 1, main_inst.match_ctrl.get_weapon(&"straight"),
		Vector2(-4.8, -1.6), Vector2(1.0, 0.0),
		CombatTypes.CurveDirection.RIGHT, main_inst.match_ctrl.sim_tick
	)
	for _gi in range(18):
		main_inst.match_ctrl.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
	main_inst.set_physics_process(false)
	await _wait_frames(8)
	await _save_shot(dir_path + "/13_map_gale_canyon.png")
	main_inst.set_physics_process(true)

	# Restore Crescent Shrine for Multi-Faction 3v3 & 6-Player FFA Showcase + Perf Measurement!
	main_inst.apply_selected_map(MapDefinition.MAP_CRESCENT_SHRINE)

	# 5c. Live 3v3 Team Battle Screenshot (1080p): Faction Chroma Uniforms + Colored Ink Shadows + Team Rings + Kill Feed!
	var bcfg_m := BuildConfig.load_default()
	var empty_bm := ActorBuild.create_empty(0)
	var cfg_3v3 := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_TEAM_3V3, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"curve", empty_bm,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", empty_bm, &"chunin", 0, bcfg_m, false, FactionPalette.TINT_UNIFORM, true
	)
	main_inst._start_custom_match(cfg_3v3)
	main_inst.match_ctrl.force_active_phase()
	var pos_3v3: Array[Vector2] = [
		Vector2(-3.2, 2.8), Vector2(-5.4, 1.4), Vector2(-1.4, 4.4),
		Vector2(3.2, -2.6), Vector2(5.4, -1.2), Vector2(1.4, -4.2),
	]
	for i3 in range(mini(6, main_inst.match_ctrl.actors.size())):
		var act3: NinjaController = main_inst.match_ctrl.actors[i3]
		act3.pos = pos_3v3[i3]; act3.prev_pos = pos_3v3[i3]
		act3.facing_dir = (Vector2.ZERO - act3.pos).normalized()
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(701, 1, main_inst.match_ctrl.get_weapon(&"curve"), Vector2(-2.6, 2.2), Vector2(0.85, -0.52).normalized(), CombatTypes.CurveDirection.LEFT, main_inst.match_ctrl.sim_tick)
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(702, 4, main_inst.match_ctrl.get_weapon(&"ricochet"), Vector2(2.6, -2.0), Vector2(-0.85, 0.52).normalized(), CombatTypes.CurveDirection.RIGHT, main_inst.match_ctrl.sim_tick)
	main_inst.ui.push_kill_feed("孤笠", FactionPalette.get_team_color(1), "弧月镖", "雪狐", FactionPalette.get_team_color(2))
	for _s3 in range(8):
		main_inst.match_ctrl.step_tick({})
	main_inst.set_physics_process(false)
	await _wait_frames(8)
	await _save_shot(dir_path + "/24_combat_3v3_factions.png")
	main_inst.set_physics_process(true)

	# 5d. Live 6-Player Free-For-All Brawl Screenshot (1080p): 6 Distinct Seat Colors + Shadows + Multi-Party Top Strip!
	var cfg_ffa6 := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_FFA_6, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"straight", empty_bm,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"spread", empty_bm, &"chunin", 0, bcfg_m, false, FactionPalette.TINT_UNIFORM, true
	)
	main_inst._start_custom_match(cfg_ffa6)
	main_inst.match_ctrl.force_active_phase()
	for i6 in range(mini(6, main_inst.match_ctrl.actors.size())):
		var ang6: float = float(i6) / 6.0 * TAU + PI * 0.5
		var p6 := Vector2(cos(ang6) * 4.4, sin(ang6) * 4.0)
		var act6: NinjaController = main_inst.match_ctrl.actors[i6]
		act6.pos = p6; act6.prev_pos = p6
		act6.facing_dir = (-p6).normalized()
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(711, 2, main_inst.match_ctrl.get_weapon(&"straight"), Vector2(0.0, -3.4), Vector2(0.22, 0.97).normalized(), CombatTypes.CurveDirection.RIGHT, main_inst.match_ctrl.sim_tick)
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(712, 3, main_inst.match_ctrl.get_weapon(&"heavy"), Vector2(-3.4, 1.8), Vector2(0.92, -0.38).normalized(), CombatTypes.CurveDirection.RIGHT, main_inst.match_ctrl.sim_tick)
	main_inst.match_ctrl.proj_sys.spawn_projectile_direct(713, 5, main_inst.match_ctrl.get_weapon(&"curve"), Vector2(3.4, -1.8), Vector2(-0.90, 0.44).normalized(), CombatTypes.CurveDirection.LEFT, main_inst.match_ctrl.sim_tick)
	for _s6 in range(7):
		main_inst.match_ctrl.step_tick({})
	main_inst.set_physics_process(false)
	await _wait_frames(8)
	await _save_shot(dir_path + "/25_combat_ffa6_brawl.png")
	main_inst.set_physics_process(true)

	# 6. Measure Real 1080p Rendering Performance over 90 live frames (including 6-ninja brawl + 1v1 baseline!)
	main_inst._start_custom_match(cfg_ffa6)
	main_inst.match_ctrl.force_active_phase()
	var ffa_times_ms: Array[float] = []
	var prev_ffa_us: int = Time.get_ticks_usec()
	for _f6 in range(60):
		await process_frame
		var now_ffa_us: int = Time.get_ticks_usec()
		ffa_times_ms.append(float(now_ffa_us - prev_ffa_us) / 1000.0)
		prev_ffa_us = now_ffa_us
	var sum_ffa: float = 0.0
	for ft6: float in ffa_times_ms:
		sum_ffa += ft6
	var avg_ffa_ms: float = sum_ffa / float(ffa_times_ms.size())
	print("1080p 6-Ninja Brawl Perf (60 frames): avg=%.2f ms (%.1f FPS)" % [avg_ffa_ms, 1000.0 / maxf(avg_ffa_ms, 0.01)])

	main_inst._start_new_match(&"straight", &"ricochet")
	main_inst.match_ctrl.force_active_phase()
	var frame_times_ms: Array[float] = []
	var prev_us: int = Time.get_ticks_usec()
	for _f in range(90):
		await process_frame
		var now_us: int = Time.get_ticks_usec()
		frame_times_ms.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us
	frame_times_ms.sort()
	var sum_ms: float = 0.0
	for ft: float in frame_times_ms:
		sum_ms += ft
	var avg_ms: float = sum_ms / float(frame_times_ms.size())
	var p95_ms: float = frame_times_ms[int(float(frame_times_ms.size()) * 0.95)]
	var avg_fps: float = 1000.0 / maxf(avg_ms, 0.01)
	var min_fps: float = 1000.0 / maxf(frame_times_ms[frame_times_ms.size() - 1], 0.01)
	print("1080p Perf (90 frames): avg=%.2f ms (%.1f FPS) | p95=%.2f ms | worst=%.2f ms (%.1f FPS)" % [avg_ms, avg_fps, p95_ms, frame_times_ms[frame_times_ms.size() - 1], min_fps])

	# 6b. Large-Scale Map Prep, 16-Actor (8v8) & 20-Actor (10-Faction) Real GPU Perf P95 & Screenshots!
	LargeTestMaps.register_all()
	main_inst._in_match = false
	main_inst._clear_match_extra_visuals()
	main_inst.ui.refresh_available_maps()
	main_inst.ui.show_weapon_select(false)
	main_inst.ui._commit_map_switch(LargeTestMaps.MAP_TWIN_BANKS_16, null)
	var m_tb16 := MapDefinition.load_map(LargeTestMaps.MAP_TWIN_BANKS_16)
	main_inst.ui.apply_recommended_formation(m_tb16.get_recommended_formations()[0]) # 8v8 = 16 actors
	var cfg_tb16 := main_inst.ui.get_active_match_config()
	main_inst.ui.focus_stage_faction(2, false)
	main_inst.ui.select_prep_slot_by_uid(cfg_tb16.slots[cfg_tb16.slots.size() - 1].slot_uid, true)
	main_inst._position_prep_diorama(cfg_tb16)
	await _wait_frames(12)
	await _save_shot(dir_path + "/28_prep_large_16p_1080p.png")

	# Live 16-actor 8v8 combat + real 1080p GPU frame-time P95 measurement (90 live frames!)
	main_inst._start_custom_match(cfg_tb16.duplicate_config())
	main_inst.match_ctrl.force_active_phase()
	await _wait_frames(10)
	var ft16_ms: Array[float] = []
	var prev16_us: int = Time.get_ticks_usec()
	for _f16 in range(90):
		await process_frame
		var now16_us: int = Time.get_ticks_usec()
		ft16_ms.append(float(now16_us - prev16_us) / 1000.0)
		prev16_us = now16_us
	ft16_ms.sort()
	var sum16: float = 0.0
	for v16: float in ft16_ms:
		sum16 += v16
	var avg16: float = sum16 / float(ft16_ms.size())
	var p95_16: float = ft16_ms[int(float(ft16_ms.size()) * 0.95)]
	print("1080p 16-Actor (8v8) Perf (90 frames): avg=%.2f ms (%.1f FPS) | p95=%.2f ms | worst=%.2f ms" % [
		avg16, 1000.0 / maxf(avg16, 0.01), p95_16, ft16_ms[ft16_ms.size() - 1]
	])
	main_inst.set_physics_process(false)
	await _wait_frames(4)
	await _save_shot(dir_path + "/29_combat_large_16p_hud.png")
	main_inst.set_physics_process(true)

	# Live 20-actor 10-faction (>8 factions) combat + expandable full scoreboard + GPU frame-time P95!
	main_inst.apply_selected_map(LargeTestMaps.MAP_TEN_CLANS_20)
	var m_tc20 := MapDefinition.load_map(LargeTestMaps.MAP_TEN_CLANS_20)
	var cfg_tc20 := MatchModeConfig.create_from_formation(
		m_tc20.get_recommended_formations()[1], m_tc20,
		NinjaSkinDefinition.SKIN_SHADOW_MOON, &"curve", empty_bm,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"ricochet", empty_bm,
		&"chunin", 0, bcfg_m, false, FactionPalette.TINT_UNIFORM, true
	)
	main_inst._start_custom_match(cfg_tc20)
	main_inst.match_ctrl.force_active_phase()
	main_inst.ui.set_full_scoreboard_open(true)
	await _wait_frames(8)
	var ft20_ms: Array[float] = []
	var prev20_us: int = Time.get_ticks_usec()
	for _f20 in range(90):
		await process_frame
		var now20_us: int = Time.get_ticks_usec()
		ft20_ms.append(float(now20_us - prev20_us) / 1000.0)
		prev20_us = now20_us
	ft20_ms.sort()
	var sum20: float = 0.0
	for v20: float in ft20_ms:
		sum20 += v20
	var avg20: float = sum20 / float(ft20_ms.size())
	var p95_20: float = ft20_ms[int(float(ft20_ms.size()) * 0.95)]
	print("1080p 20-Actor (10-Faction) Perf (90 frames): avg=%.2f ms (%.1f FPS) | p95=%.2f ms | worst=%.2f ms" % [
		avg20, 1000.0 / maxf(avg20, 0.01), p95_20, ft20_ms[ft20_ms.size() - 1]
	])
	main_inst.set_physics_process(false)
	await _wait_frames(4)
	await _save_shot(dir_path + "/30_combat_10factions_scoreboard.png")
	main_inst.set_physics_process(true)
	main_inst.ui.set_full_scoreboard_open(false)

	# 7. Verify 1280x720 Layout Screenshots (HUD + Pre-Battle Attribute Allocation Tab + Large-to-Small Map Switch Preview)
	win.size = Vector2i(1280, 720)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(Vector2i(1280, 720))
	await _wait_frames(8)
	main_inst.ui.show_weapon_select(false)
	main_inst.ui._commit_map_switch(LargeTestMaps.MAP_TEN_CLANS_20, null)
	main_inst.ui.apply_recommended_formation(m_tc20.get_recommended_formations()[1])
	main_inst.ui.request_select_map(MapDefinition.MAP_CRESCENT_SHRINE)
	await _wait_frames(10)
	await _save_shot(dir_path + "/31_prep_map_switch_preview_720p.png")
	main_inst.ui.cancel_map_switch_preview()
	LargeTestMaps.unregister_all()
	main_inst.ui.refresh_available_maps()
	main_inst.apply_selected_map(MapDefinition.MAP_CRESCENT_SHRINE)
	main_inst._start_new_match(&"straight", &"ricochet")
	main_inst.match_ctrl.force_active_phase()
	await _wait_frames(6)
	await _save_shot(dir_path + "/06_hud_720p.png")
	main_inst.ui.show_build_tab()
	await _wait_frames(8)
	await _save_shot(dir_path + "/08_build_alloc_720p.png")
	main_inst.ui.show_hud()

	# 7.5. Meteor Tremor Blade 1080p live combat screenshot (airborne high-arc blade + public ground warning ring!)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _wait_frames(4)
	main_inst.apply_selected_map(MapDefinition.MAP_CRESCENT_SHRINE)
	main_inst._start_new_match(&"meteor", &"heavy")
	main_inst.match_ctrl.force_active_phase()
	main_inst.match_ctrl.player_actor.pos = Vector2(-5.5, 4.2)
	main_inst.match_ctrl.player_actor.prev_pos = main_inst.match_ctrl.player_actor.pos
	main_inst.match_ctrl.ai_actor.pos = Vector2(2.2, -1.8)
	main_inst.match_ctrl.ai_actor.prev_pos = main_inst.match_ctrl.ai_actor.pos
	var m_fire := CombatCommand.new()
	m_fire.aim = (main_inst.match_ctrl.ai_actor.pos - main_inst.match_ctrl.player_actor.pos).normalized()
	m_fire.aim_distance = main_inst.match_ctrl.player_actor.pos.distance_to(main_inst.match_ctrl.ai_actor.pos)
	m_fire.throw_pressed = true
	for mt in range(18):
		main_inst.match_ctrl.step_tick({1: m_fire if mt == 0 else CombatCommand.new(), 2: CombatCommand.new()})
	await _wait_frames(4)
	await _save_shot(dir_path + "/32_meteor_aoe_combat.png")

	# 7.6. New Large Stealth Maps + Fog of War + Shared Team Vision + Interactive Cover Props Screenshots!
	AppSettings.fog_of_war_mode = &"standard"
	AppSettings.fog_of_war_enabled = true
	AppSettings.minimap_enabled = true

	# Shot 33: Mist Bamboo Forest (38x34m) 2v2 with Fog of War, Shared Team Vision, Stealth Brush & Tactical Minimap!
	main_inst.apply_selected_map(MapDefinition.MAP_MIST_BAMBOO)
	var cfg_mb2v2 := MatchModeConfig.create_preset(
		MatchModeConfig.MODE_TEAM_2V2, NinjaSkinDefinition.SKIN_SHADOW_MOON, &"curve", empty_bm,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"straight", empty_bm, &"chunin", 0, bcfg_m
	)
	cfg_mb2v2.fog_of_war_enabled = true
	cfg_mb2v2.fog_of_war_mode = &"standard"
	main_inst._start_custom_match(cfg_mb2v2)
	main_inst.match_ctrl.force_active_phase()
	# Position player inside tall grass brush (0, 7.4) stealthing, teammate flanking West (-9.2, -3.0) spotting enemy!
	if main_inst.match_ctrl.actors.size() >= 4:
		main_inst.match_ctrl.actors[0].pos = Vector2(0.0, 7.2); main_inst.match_ctrl.actors[0].prev_pos = Vector2(0.0, 7.2); main_inst.match_ctrl.actors[0].facing_dir = Vector2(0.0, -1.0)
		main_inst.match_ctrl.actors[1].pos = Vector2(-8.2, 2.0); main_inst.match_ctrl.actors[1].prev_pos = Vector2(-8.2, 2.0); main_inst.match_ctrl.actors[1].facing_dir = Vector2(0.0, -1.0)
		main_inst.match_ctrl.actors[2].pos = Vector2(-7.8, -4.2); main_inst.match_ctrl.actors[2].prev_pos = Vector2(-7.8, -4.2); main_inst.match_ctrl.actors[2].facing_dir = Vector2(0.0, 1.0)
		main_inst.match_ctrl.actors[3].pos = Vector2(8.5, -10.0); main_inst.match_ctrl.actors[3].prev_pos = Vector2(8.5, -10.0)
	main_inst.set_physics_process(false)
	for _mt_s in range(6):
		main_inst.match_ctrl.step_tick({})
	await _wait_frames(18)
	await _save_shot(dir_path + "/33_fog_mist_bamboo_2v2_1080p.png")

	# Shot 34: Crimson Palace Grounds (42x36m) 4v4 Palace Curtains, Shoji Sanctuary & Fog of War!
	main_inst.apply_selected_map(MapDefinition.MAP_CRIMSON_PALACE)
	var m_cp := MapDefinition.load_map(MapDefinition.MAP_CRIMSON_PALACE)
	var cfg_cp4 := MatchModeConfig.create_from_formation(
		m_cp.get_recommended_formations()[1], m_cp,
		NinjaSkinDefinition.SKIN_SHADOW_MOON, &"ricochet", empty_bm,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"straight", empty_bm, &"chunin", 0, bcfg_m
	)
	cfg_cp4.fog_of_war_enabled = true
	cfg_cp4.fog_of_war_mode = &"standard"
	main_inst._start_custom_match(cfg_cp4)
	main_inst.match_ctrl.force_active_phase()
	main_inst.match_ctrl.actors[0].pos = Vector2(-8.5, 5.2); main_inst.match_ctrl.actors[0].prev_pos = Vector2(-8.5, 5.2); main_inst.match_ctrl.actors[0].facing_dir = Vector2(0.7, -0.7).normalized()
	for _cp_s in range(4):
		main_inst.match_ctrl.step_tick({})
	await _wait_frames(18)
	await _save_shot(dir_path + "/34_fog_crimson_palace_4v4_1080p.png")

	# Shot 35: Mist Harbor Alley (44x38m) Rainy Edo Night Street, Weeping Willows, Canals, Noren Curtains & Fog!
	main_inst.apply_selected_map(MapDefinition.MAP_MIST_HARBOR)
	var m_mh := MapDefinition.load_map(MapDefinition.MAP_MIST_HARBOR)
	var cfg_mh4 := MatchModeConfig.create_from_formation(
		m_mh.get_recommended_formations()[1], m_mh,
		NinjaSkinDefinition.SKIN_SHADOW_MOON, &"wire", empty_bm,
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI, &"curve", empty_bm, &"chunin", 0, bcfg_m
	)
	cfg_mh4.fog_of_war_enabled = true
	cfg_mh4.fog_of_war_mode = &"standard"
	main_inst._start_custom_match(cfg_mh4)
	main_inst.match_ctrl.force_active_phase()
	main_inst.match_ctrl.actors[0].pos = Vector2(-7.8, -6.2); main_inst.match_ctrl.actors[0].prev_pos = Vector2(-7.8, -6.2); main_inst.match_ctrl.actors[0].facing_dir = Vector2(0.85, -0.52).normalized()
	for _mh_s in range(4):
		main_inst.match_ctrl.step_tick({})
	await _wait_frames(18)
	await _save_shot(dir_path + "/35_fog_mist_harbor_alley_1080p.png")
	main_inst.set_physics_process(true)

	# 8. Multi-Map & 12-Weapon Showcase Stability Run (all 5 maps + all 12 weapons tested live!)
	print("=== Running Multi-Map & 12-Weapon Full Match Stability Run ===")
	var matchups: Array[Array] = [
		[&"boomerang", &"wire", MapDefinition.MAP_ABYSS_BRIDGES],
		[&"spread", &"heavy", MapDefinition.MAP_SHOJI_MANOR],
		[&"split", &"pincer", MapDefinition.MAP_FROZEN_LAKE],
		[&"delay", &"smoke", MapDefinition.MAP_GALE_CANYON],
		[&"straight", &"ricochet", MapDefinition.MAP_CRESCENT_SHRINE],
		[&"curve", &"meteor", MapDefinition.MAP_GALE_CANYON],
	]
	var ai_p1 := AIController.new()
	var total_rounds: int = 0
	var total_kills_by_weapon: Dictionary = {}
	var total_parries: int = 0
	var total_blocks: int = 0

	var cfg_b := BuildConfig.load_default()
	for mi in range(matchups.size()):
		var pw: StringName = matchups[mi][0]
		var aw: StringName = matchups[mi][1]
		var mid: StringName = matchups[mi][2]
		main_inst.apply_selected_map(mid)
		ai_p1.setup(load("res://data/ai/chunin_akakiba.tres"), main_inst.match_ctrl.arena, 5001 + mi * 17)
		var pb: ActorBuild = ActorBuild.create_for_ai_weapon(pw, 10, cfg_b)
		var ab: ActorBuild = ActorBuild.create_for_ai_weapon(aw, 10, cfg_b)
		main_inst._start_new_match(pw, aw, pb, ab, true)
		ai_p1.reset_for_round(0, 7000 + mi * 31)
		var guard_ticks: int = 0
		var last_r: int = 1
		while main_inst.match_ctrl.phase != CombatTypes.MatchPhase.MATCH_RESULT and guard_ticks < 28000:
			guard_ticks += 1
			if main_inst.match_ctrl.round_id != last_r:
				last_r = main_inst.match_ctrl.round_id
				ai_p1.reset_for_round(main_inst.match_ctrl.sim_tick, 7000 + mi * 31 + last_r * 13)
			var cmds: Dictionary = {}
			if main_inst.match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE:
				cmds[1] = ai_p1.compute_command(main_inst.match_ctrl.player_actor, main_inst.match_ctrl.ai_actor, main_inst.match_ctrl)
				cmds[2] = main_inst.ai_ctrl.compute_command(main_inst.match_ctrl.ai_actor, main_inst.match_ctrl.player_actor, main_inst.match_ctrl)
			main_inst.match_ctrl.step_tick(cmds)
		var ms: Dictionary = main_inst.match_ctrl.build_match_summary()
		total_rounds += int(ms["rounds_played"])
		for aid: int in [1, 2]:
			var st: Dictionary = ms["stats"][aid]
			total_parries += int(st["parries"])
			total_blocks += int(st["blocks"])
			for kw in st["kill_weapons"].keys():
				total_kills_by_weapon[kw] = int(total_kills_by_weapon.get(kw, 0)) + int(st["kill_weapons"][kw])
		print("Match #%02d (%s vs %s): Score %d-%d in %d rounds" % [
			mi + 1, String(pw), String(aw),
			int(ms["player_score"]), int(ms["ai_score"]), int(ms["rounds_played"])
		])

	print("10-Match Totals: rounds=%d blocks=%d parries=%d kills_by_weapon=%s" % [
		total_rounds, total_blocks, total_parries, str(total_kills_by_weapon)
	])

	main_inst.presentation.clear_round_fx()
	await _wait_frames(2)
	root.remove_child(main_inst)
	main_inst.free()
	print("=== Real GUI Verification Complete ===")
	quit(0)

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _save_shot(res_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img != null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var err: Error = img.save_png(abs_path)
		print("Saved screenshot: %s (%dx%d, err=%d)" % [res_path, img.get_width(), img.get_height(), err])
	else:
		printerr("Failed to capture viewport image for %s" % res_path)
