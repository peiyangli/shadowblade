extends SceneTree

## Captures clean 960x540 2D preview PNGs for all 8 official lobby maps into res://assets/textures/map_previews/
## and updates each persistent res://data/maps/*.tres with its preview_image_path.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.content_scale_size = Vector2i(960, 540)
	root.size = Vector2i(960, 540)
	var main_scn: PackedScene = load("res://scenes/main/Main.tscn")
	var main_inst: MainScene = main_scn.instantiate() as MainScene
	root.add_child(main_inst)
	await _wait_frames(8)

	main_inst.ui.hide_all_screens()
	if main_inst.player_visual != null:
		main_inst.player_visual.visible = false
	if main_inst.ai_visual != null:
		main_inst.ai_visual.visible = false

	var out_dir: String = ProjectSettings.globalize_path("res://assets/textures/map_previews")
	DirAccess.make_dir_recursive_absolute(out_dir)

	for mid: StringName in MapDefinition.ALL_MAP_IDS:
		main_inst.apply_selected_map(mid)
		if main_inst.player_visual != null:
			main_inst.player_visual.visible = false
		if main_inst.ai_visual != null:
			main_inst.ai_visual.visible = false
		await _wait_frames(10)
		await RenderingServer.frame_post_draw
		var img: Image = root.get_viewport().get_texture().get_image()
		var png_abs: String = out_dir.path_join("%s.png" % String(mid))
		var err: Error = img.save_png(png_abs)
		print("Captured map preview %s -> %s (err=%d)" % [String(mid), png_abs, int(err)])

		# Persist preview_image_path directly into res://data/maps/<id>.tres
		var mdef: MapDefinition = MapDefinition.create_builtin(mid)
		mdef.preview_image_path = "res://assets/textures/map_previews/%s.png" % String(mid)
		var tres_path: String = "res://data/maps/%s.tres" % String(mid)
		ResourceSaver.save(mdef, tres_path)

	main_inst.queue_free()
	await _wait_frames(4)
	quit(0)

func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame
