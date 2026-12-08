extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.content_scale_size = Vector2i(1920, 1080)
	root.size = Vector2i(1920, 1080)
	var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_scn.instantiate() as MainScene
	root.add_child(main_inst)
	await _wait_frames(8)

	# 1. Verify switching maps in Step 1 does NOT rebuild the 3D arena (instant!)
	main_inst.ui.show_lobby_step(GameUI.LOBBY_STEP_MAP, false)
	var initial_3d_map: StringName = main_inst.arena_node.map_def.map_id
	var t0: int = Time.get_ticks_usec()
	for mid: StringName in MapDefinition.ALL_MAP_IDS:
		main_inst.ui.request_select_map(mid)
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var after_browse_3d_map: StringName = main_inst.arena_node.map_def.map_id
	print("Switched all %d maps in Step 1 in %.2f ms (3D arena before=%s, after=%s)" % [
		MapDefinition.ALL_MAP_IDS.size(), elapsed_ms, String(initial_3d_map), String(after_browse_3d_map)
	])
	assert(after_browse_3d_map == initial_3d_map, "3D arena should NOT rebuild while browsing Step 1 2D Map Gallery!")

	# 2. Select Mist Harbor Alley & capture the Match Loading Progress Overlay, then complete staged match launch!
	main_inst.ui.request_select_map(MapDefinition.MAP_MIST_HARBOR)
	main_inst.ui.show_lobby_step(GameUI.LOBBY_STEP_TEAM, false)
	main_inst.ui.select_mode_preset(MatchModeConfig.MODE_TEAM_2V2)
	var out_dir: String = ProjectSettings.globalize_path("res://docs/screenshots")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# Show loading progress at 62% for visual verification screenshot
	var mh_def := MapDefinition.load_map(MapDefinition.MAP_MIST_HARBOR)
	main_inst.ui.show_match_loading(mh_def, "2v2 影刃阵营战", 0.62, "构建 3D 决斗境域「雾港夜街」...")
	await _wait_frames(4)
	await _save_shot(out_dir.path_join("43_match_loading_progress_1080p.png"))
	main_inst.ui.hide_match_loading()

	# 3. Trigger real staged match launch & verify 3D arena switches to Mist Harbor Alley and enters match!
	main_inst.ui._launch_configured_match()
	for _w in range(25):
		await process_frame
		if main_inst._in_match and not main_inst.ui.is_match_loading_visible():
			break
	print("After staged launch: in_match=%s | 3D arena=%s | loading_visible=%s" % [
		str(main_inst._in_match), String(main_inst.arena_node.map_def.map_id), str(main_inst.ui.is_match_loading_visible())
	])
	assert(main_inst._in_match, "Match failed to enter active state after staged launch!")
	assert(main_inst.arena_node.map_def.map_id == MapDefinition.MAP_MIST_HARBOR, "3D arena did not load selected map on launch!")
	assert(not main_inst.ui.is_match_loading_visible(), "Loading overlay remained visible after match start!")

	main_inst.queue_free()
	await _wait_frames(4)
	AiCharacterPreset.clear_cache()
	print("Deferred map load + staged match loading verified cleanly!")
	quit(0)

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame

func _save_shot(abs_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var err: Error = img.save_png(abs_path)
	print("Saved %s (err=%d)" % [abs_path, int(err)])
