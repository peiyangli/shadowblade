class_name MapEditorScene
extends Node3D

## Standalone 3D Visual Map Editor for Shadow Blade (runnable standalone via F6 or from Main Menu).
## Stage 1 + Stage 2 Enhanced:
## - 3D Ghost placement preview with direction arrow, bounds/collision tint & 180-deg mirror ghost
## - 3D Selection highlight box, left-click drag move (0.5m snap, Alt free), Ctrl+D duplicate, R rotate
## - World-space Label3D markers (Spawns, Altar, Relics, Trigger Zones, Gates)
## - Smooth delta-normalized sculpting without per-frame terrain cloning, Two-point Ramp brush,
##   selectable falloff curves & terrace step height, bracket/Ctrl+Wheel radius & Shift+Wheel strength
## - Structured MapValidator check with click-to-focus camera tween & unreachable island 3D overlay
## - Dirty-state guard, template / official-map cloning, thumbnail capture, and One-Click Playtest (F5)

signal exit_editor_requested(last_saved_map_id: StringName)
signal playtest_requested(map_def: MapDefinition)

const ARENA_SCENE: PackedScene = preload("res://scenes/arena/Arena.tscn")
const MapEditorIcons := preload("res://scripts/editor/map_editor_icons.gd")

var map_def: MapDefinition
var arena_geom: ArenaGeometry = ArenaGeometry.new()
var arena_node: ArenaBuilder
var camera: Camera3D
var ui: MapEditorUI
var history: MapEditorHistory = MapEditorHistory.new()

# 3D Editor visual overlays
var _overlay_root: Node3D
var _reach_overlay_root: Node3D
var _grid_overlay_root: Node3D
var _trigger_link_root: Node3D
var _symmetry_axis_node: Node3D
var _sfx_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {} # StringName -> AudioStream
var _brush_ring: MeshInstance3D
var _brush_ring_mat: StandardMaterial3D
var _mirror_ring: MeshInstance3D
var _mirror_ring_mat: StandardMaterial3D

# 3D Ghost placement preview (real 3D translucent prefab mesh + ground footprint + up to 3 symmetry mirrors)
var _ghost_root: Node3D
var _ghost_body: MeshInstance3D
var _ghost_cyl: MeshInstance3D
var _ghost_arrow: MeshInstance3D
var _ghost_model_holder: Node3D
var _ghost_mat: StandardMaterial3D
var _ghost_invalid_mat: StandardMaterial3D
var _ghost_cache_key: String = ""
var _ghost_last_invalid: bool = false
var _mirror_ghosts: Array[Dictionary] = [] # [{root, body, cyl, arrow, model_holder}]

# 3D Selection highlight & Ramp stroke preview & Focus ping
var _sel_highlight_root: Node3D
var _sel_box: MeshInstance3D
var _sel_ring: MeshInstance3D
var _ramp_preview_root: Node3D
var _ramp_bar: MeshInstance3D
var _ramp_bar_mat: StandardMaterial3D
var _focus_ping_ring: MeshInstance3D
var _focus_ping_timer: float = 0.0

# Camera orbit/pan state & smooth focus target
var _cam_focus: Vector3 = Vector3.ZERO
var _cam_target_focus: Vector3 = Vector3.ZERO
var _cam_focus_tweening: bool = false
var _cam_yaw: float = 0.0
var _cam_pitch_deg: float = -55.0
var _cam_distance: float = 28.0
var _is_orbiting: bool = false
var _is_panning_mouse: bool = false

# Tool & Brush state
var tool_mode: StringName = &"sculpt" # &"sculpt" | &"place" | &"select"
var active_brush: StringName = &"raise" # &"raise"|&"lower"|&"flatten"|&"smooth"|&"ramp"|&"terrace"|&"paint"|&"noise"
var brush_radius: float = 3.0
var brush_strength: float = 0.35
var brush_falloff: StringName = TerrainHeightfield.FALLOFF_SMOOTH
var flatten_target_height: float = 2.0
var flatten_auto_pick: bool = true
var terrace_step_height: float = 1.5
var noise_scale: float = 0.22
var noise_seed: int = 1337
var ramp_clamp_slope: bool = true
var paint_surface_id: int = TerrainHeightfield.SURFACE_STONE
var symmetry_180: bool = false
var symmetry_mode: StringName = &"none" # &"none"|&"rot180"|&"mirror_x"|&"mirror_z"|&"quad"
var slope_heatmap_on: bool = false
var show_world_labels: bool = true
var show_grid_overlay: bool = true
var show_reachability_overlay: bool = false
var ui_hidden_preview: bool = false

var active_prefab_id: StringName = &"pillar_stone"
var placement_yaw_deg: float = 0.0
var rotation_step_deg: float = 45.0 # 90.0 | 45.0 | 15.0 | 5.0 | 1.0
var placement_rot_quarter: int:
	get:
		return posmod(int(roundf(placement_yaw_deg / 90.0)), 4)
	set(v):
		placement_yaw_deg = fposmod(float(v) * 90.0, 360.0)
var placement_snap_step: float = 0.5 # 0.0 (off) | 0.25 | 0.5 | 1.0 | 2.0
var keep_placing_after_place: bool = false # false = single-shot (return to select), true = continuous placement
var continuous_place_enabled: bool = false
# Random transform controls for vegetation, rocks & scenic props
var random_scale_enabled: bool = false
var random_scale_min: float = 0.75
var random_scale_max: float = 1.35
var random_scale_y_jitter: float = 0.12
var random_rot_enabled: bool = false
var random_rot_mode: StringName = &"full_360" # &"full_360" | &"step_snap" | &"jitter_30"
var random_seed_enabled: bool = true
var _rng_place: RandomNumberGenerator = RandomNumberGenerator.new()
var _pending_scale_xz: float = 1.0
var _pending_scale_y: float = 1.0
var _pending_yaw_deg: float = 0.0
var _pending_seed: int = 0
# Ecological scatter brush (Phase 2: batch paint/erase vegetation & rocks in circular radius)
var scatter_enabled: bool = false
var scatter_radius: float = 5.0
var scatter_density: int = 5
var scatter_min_spacing: float = 1.6
var scatter_avoid_water: bool = true
var scatter_avoid_steep: bool = true
var scatter_avoid_obstacles: bool = true
var scatter_pool_ids: Array[StringName] = []
var _is_scattering: bool = false
var _scatter_erase_mode: bool = false
var _last_scatter_pos: Vector2 = Vector2(1e9, 1e9)
var recent_prefab_ids: Array[StringName] = []
var selected_obj_ref: Dictionary = {}
var selected_trigger_idx: int = -1
var show_trigger_links: bool = true
var last_validation: Dictionary = {}

# Interactive drag states
var _is_sculpting: bool = false
var _has_last_stroke_pos: bool = false
var _last_stroke_pos_2d: Vector2 = Vector2.ZERO
var _stroke_pre_pages: Dictionary = {"height_pages": {}, "surface_pages": {}}
var _is_dragging_ramp: bool = false
var _ramp_start_2d: Vector2 = Vector2.ZERO
var _is_dragging_selected: bool = false
var _drag_undo_pushed: bool = false
var _drag_offset_2d: Vector2 = Vector2.ZERO
var _dragging_waypoint_idx: int = -1
var _is_continuous_placing: bool = false
var _last_continuous_place_pos: Vector2 = Vector2(1e9, 1e9)
var _last_insp_undo_ms: int = 0
var _last_insp_undo_sig: String = ""
var editor_fog_on: bool = true
var editor_preview_hour: float = -1.0 # < 0 shows all; 0..24 previews 24h NPC/enemy schedule visibility
var patrol_pick_mode: bool = false

var _cursor_world_2d: Vector2 = Vector2.ZERO
var _cursor_valid: bool = false
var _last_saved_map_id: StringName = &""
var is_dirty: bool = false
var defer_boot_init: bool = false
var standalone_mode: bool = false
var _standalone_playtest_host: Node = null

func _ready() -> void:
	if defer_boot_init:
		set_process(false)
		set_process_unhandled_input(false)
		return
	run_boot_stage(0)
	run_boot_stage(1)
	run_boot_stage(2)
	run_boot_stage(3)

func _exit_tree() -> void:
	MapEditorIcons.clear_cache()
	if _standalone_playtest_host != null and is_instance_valid(_standalone_playtest_host):
		var host: Node = _standalone_playtest_host
		_standalone_playtest_host = null
		host.queue_free()

## Staged boot entry driven by BootLoadingScreen when launched with CLI `editor` mode.
func run_boot_stage(stage_idx: int) -> void:
	match stage_idx:
		0:
			_setup_world_base()
		1:
			_setup_editor_overlays()
		2:
			_setup_ui()
		3:
			MapDefinition.reload_map_catalog()
			# Start in empty workspace state: load/create a map only when explicitly requested
			close_current_map(false)
			set_process(true)
			set_process_unhandled_input(true)

func _setup_world_base() -> void:
	_rng_place.randomize()
	arena_node = ARENA_SCENE.instantiate() as ArenaBuilder
	arena_node.defer_build = true
	arena_node.editor_visual_mode = true
	add_child(arena_node)

	camera = Camera3D.new()
	camera.name = "EditorCamera"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 48.0
	camera.near = 0.2
	camera.far = 2400.0
	camera.current = true
	add_child(camera)
	_reset_camera()

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "EditorSfxPlayer"
	_sfx_player.volume_db = -8.0
	add_child(_sfx_player)

func _setup_editor_overlays() -> void:
	_overlay_root = Node3D.new()
	_overlay_root.name = "EditorOverlays"
	add_child(_overlay_root)

	_reach_overlay_root = Node3D.new()
	_reach_overlay_root.name = "ReachabilityOverlay"
	add_child(_reach_overlay_root)

	_grid_overlay_root = Node3D.new()
	_grid_overlay_root.name = "GridOverlay"
	add_child(_grid_overlay_root)

	_trigger_link_root = Node3D.new()
	_trigger_link_root.name = "TriggerLinkOverlay"
	add_child(_trigger_link_root)

	_symmetry_axis_node = _create_symmetry_axis_visual()
	_symmetry_axis_node.visible = false
	add_child(_symmetry_axis_node)

	# Primary & Mirror brush cursor rings
	_brush_ring_mat = _make_unshaded_mat(Color(0.95, 0.80, 0.34, 0.90), 1.2)
	_brush_ring = _create_torus_ring("BrushCursorRing", _brush_ring_mat)
	add_child(_brush_ring)

	_mirror_ring_mat = _make_unshaded_mat(Color(0.36, 0.84, 0.96, 0.72), 0.9)
	_mirror_ring = _create_torus_ring("MirrorBrushRing", _mirror_ring_mat)
	_mirror_ring.visible = false
	add_child(_mirror_ring)

	# 3D Ghost placement preview (primary + up to 3 symmetry mirrors)
	_ghost_mat = _make_unshaded_mat(Color(0.35, 0.92, 0.56, 0.28), 0.55, true)
	_ghost_invalid_mat = _make_unshaded_mat(Color(0.96, 0.24, 0.22, 0.58), 0.75, true)
	var g_primary: Dictionary = _create_ghost_pair("PlacementGhost", _ghost_mat)
	_ghost_root = g_primary["root"]
	_ghost_body = g_primary["body"]
	_ghost_cyl = g_primary["cyl"]
	_ghost_arrow = g_primary["arrow"]
	_ghost_model_holder = g_primary["model_holder"]
	_ghost_root.visible = false
	add_child(_ghost_root)

	_mirror_ghosts.clear()
	var mirror_mat := _make_unshaded_mat(Color(0.36, 0.82, 0.98, 0.24), 0.45, true)
	for mi in range(3):
		var gm: Dictionary = _create_ghost_pair("MirrorPlacementGhost_%d" % mi, mirror_mat)
		(gm["root"] as Node3D).visible = false
		add_child(gm["root"])
		_mirror_ghosts.append(gm)

	# 3D Selection highlight box + ground ring
	_sel_highlight_root = Node3D.new()
	_sel_highlight_root.name = "SelectionHighlight"
	_sel_highlight_root.visible = false
	_sel_box = MeshInstance3D.new()
	_sel_box.mesh = BoxMesh.new()
	_sel_box.material_override = _make_unshaded_mat(Color(0.98, 0.82, 0.28, 0.24), 0.85, true)
	_sel_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sel_highlight_root.add_child(_sel_box)
	_sel_ring = _create_torus_ring("SelectionRing", _make_unshaded_mat(Color(1.0, 0.86, 0.30, 0.96), 1.4))
	_sel_highlight_root.add_child(_sel_ring)
	add_child(_sel_highlight_root)

	# Two-point Ramp drag preview bar
	_ramp_preview_root = Node3D.new()
	_ramp_preview_root.name = "RampPreview"
	_ramp_preview_root.visible = false
	_ramp_bar = MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(1.0, 0.14, 1.0)
	_ramp_bar.mesh = rb
	_ramp_bar_mat = _make_unshaded_mat(Color(0.28, 0.88, 0.48, 0.58), 1.1, true)
	_ramp_bar.material_override = _ramp_bar_mat
	_ramp_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ramp_preview_root.add_child(_ramp_bar)
	add_child(_ramp_preview_root)

	# Validation focus ping ring
	_focus_ping_ring = _create_torus_ring("FocusPingRing", _make_unshaded_mat(Color(0.98, 0.26, 0.22, 0.92), 1.6, true))
	_focus_ping_ring.visible = false
	add_child(_focus_ping_ring)

func _make_unshaded_mat(col: Color, energy: float = 0.8, transparent: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b, 1.0)
	mat.emission_energy_multiplier = energy
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if transparent or col.a < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat

func _create_torus_ring(node_name: String, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var torus := TorusMesh.new()
	torus.inner_radius = 0.93
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 8
	mi.mesh = torus
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _create_ghost_pair(root_name: String, mat: StandardMaterial3D) -> Dictionary:
	var r := Node3D.new()
	r.name = root_name
	var model_holder := Node3D.new()
	model_holder.name = "ModelPreview"
	r.add_child(model_holder)

	var body := MeshInstance3D.new()
	body.mesh = BoxMesh.new()
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(body)

	var cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.radial_segments = 24
	cyl.mesh = cm
	cyl.material_override = mat
	cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cyl.visible = false
	r.add_child(cyl)

	var arrow := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.35
	cone.height = 0.9
	arrow.mesh = cone
	arrow.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	arrow.material_override = _make_unshaded_mat(Color(1.0, 0.88, 0.35, 0.92), 1.3, true)
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(arrow)
	return {"root": r, "body": body, "cyl": cyl, "arrow": arrow, "model_holder": model_holder}

func _create_symmetry_axis_visual() -> Node3D:
	var r := Node3D.new()
	r.name = "SymmetryAxis"
	var mat := _make_unshaded_mat(Color(0.36, 0.84, 0.98, 0.42), 0.7, true)
	for i in range(2):
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(40.0, 0.05, 0.08) if i == 0 else Vector3(0.08, 0.05, 40.0)
		bar.mesh = bm
		bar.material_override = mat
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(bar)
	var center_dot := _create_torus_ring("SymCenter", _make_unshaded_mat(Color(0.36, 0.84, 0.98, 0.85), 1.1))
	center_dot.scale = Vector3(0.65, 1.0, 0.65)
	r.add_child(center_dot)
	return r

func _setup_ui() -> void:
	ui = MapEditorUI.new()
	add_child(ui)
	ui.setup(self)

func _get_max_cam_distance() -> float:
	if map_def == null:
		return 120.0
	var hs: Vector2 = map_def.get_effective_half_size()
	return clampf(maxf(hs.x, hs.y) * 2.5, 90.0, 1800.0)

func _reset_camera() -> void:
	_cam_focus = Vector3.ZERO
	_cam_target_focus = Vector3.ZERO
	_cam_focus_tweening = false
	_cam_yaw = 0.0
	_cam_pitch_deg = -55.0
	var hs: Vector2 = map_def.get_effective_half_size() if map_def != null else Vector2(14.0, 14.0)
	_cam_distance = clampf(maxf(hs.x, hs.y) * 1.8, 16.0, 120.0)
	_update_camera_transform()

func focus_camera_on(world_pos: Vector2) -> void:
	var gy: float = arena_geom.get_ground_height(world_pos)
	_cam_target_focus = Vector3(world_pos.x, gy, world_pos.y)
	_cam_focus_tweening = true
	if _focus_ping_ring != null:
		_focus_ping_ring.position = Vector3(world_pos.x, gy + 0.16, world_pos.y)
		_focus_ping_ring.scale = Vector3(1.6, 1.0, 1.6)
		_focus_ping_ring.visible = true
		_focus_ping_timer = 2.4

func _update_camera_transform() -> void:
	if camera == null:
		return
	var max_hs: float = maxf(map_def.get_effective_half_size().x, map_def.get_effective_half_size().y) if map_def != null else 32.0
	camera.far = clampf(_cam_distance * 3.5 + max_hs * 2.2, 400.0, 6000.0)
	var pitch_rad: float = deg_to_rad(_cam_pitch_deg)
	var cos_p: float = cos(pitch_rad)
	var offset := Vector3(
		sin(_cam_yaw) * cos_p * _cam_distance,
		-sin(pitch_rad) * _cam_distance,
		cos(_cam_yaw) * cos_p * _cam_distance
	)
	camera.position = _cam_focus + offset
	camera.look_at(_cam_focus, Vector3.UP)
	if arena_node != null and map_def != null:
		arena_node.update_editor_fog_for_altitude(_cam_distance)

func _mark_dirty() -> void:
	is_dirty = true
	if ui != null:
		ui.sync_header_dirty()

func play_editor_sfx(sfx_id: StringName) -> void:
	if DisplayServer.get_name() == "headless" or _sfx_player == null:
		return
	var stream: AudioStream = _sfx_cache.get(sfx_id, null) as AudioStream
	if stream == null:
		var path_map: Dictionary = {
			&"click": "res://assets/audio/ui_click.wav",
			&"place": "res://assets/audio/pickup.wav",
			&"stamp": "res://assets/audio/sfx_chapter_stamp.wav",
			&"warn": "res://assets/audio/low_stamina.wav",
		}
		var p: String = String(path_map.get(sfx_id, "res://assets/audio/ui_click.wav"))
		if ResourceLoader.exists(p):
			stream = load(p) as AudioStream
			if stream != null:
				_sfx_cache[sfx_id] = stream
	if stream != null:
		_sfx_player.stream = stream
		_sfx_player.play()

# ==============================================================================
# MAP LIFECYCLE, TEMPLATES, SIZING & FILE SAVE/LOAD
# ==============================================================================

func has_open_map() -> bool:
	return map_def != null

func close_current_map(show_toast: bool = true) -> void:
	map_def = null
	selected_obj_ref.clear()
	selected_trigger_idx = -1
	history.clear()
	last_validation.clear()
	is_dirty = false
	_is_sculpting = false
	_has_last_stroke_pos = false
	_is_dragging_ramp = false
	_is_dragging_selected = false
	_cursor_valid = false
	if arena_node != null:
		arena_node.clear_arena()
	_clear_node_children(_overlay_root)
	_clear_node_children(_reach_overlay_root)
	_clear_node_children(_grid_overlay_root)
	_clear_node_children(_trigger_link_root)
	if _brush_ring != null:
		_brush_ring.visible = false
	if _mirror_ring != null:
		_mirror_ring.visible = false
	_hide_all_placement_ghosts()
	if _sel_highlight_root != null:
		_sel_highlight_root.visible = false
	if _ramp_preview_root != null:
		_ramp_preview_root.visible = false
	if _symmetry_axis_node != null:
		_symmetry_axis_node.visible = false
	if _focus_ping_ring != null:
		_focus_ping_ring.visible = false
	if ui != null:
		ui.sync_from_editor()
		if show_toast:
			ui.set_toast("已关闭当前地图，回到欢迎页")

func create_new_map(
	p_id: StringName = &"custom_arena_01",
	p_name: String = "自定义秘境",
	p_half_size: Vector2 = Vector2(14.0, 14.0),
	p_cell_size: float = 0.5,
	p_theme_id: StringName = &"shrine"
) -> void:
	var t0: int = Time.get_ticks_usec()
	map_def = MapDefinition.create_blank_custom(p_id, p_name, p_half_size, true, p_cell_size)
	map_def.theme_id = p_theme_id
	selected_obj_ref.clear()
	selected_trigger_idx = -1
	history.clear()
	last_validation.clear()
	is_dirty = false
	_rebuild_all()
	_reset_camera()
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) * 0.001
	if ui != null:
		var hs: Vector2 = map_def.get_effective_half_size()
		var cs_used: float = map_def.terrain.cell_size if map_def.terrain != null else p_cell_size
		ui.set_toast("已新建地图: %s (%.0fm × %.0fm · 格距 %.2fm · %.1fms)" % [p_name, hs.x * 2.0, hs.y * 2.0, cs_used, elapsed_ms])

func create_from_template(
	template_id: StringName,
	p_id: StringName = &"custom_arena_01",
	p_name: String = "自定义秘境",
	p_half_size: Vector2 = Vector2(14.0, 14.0),
	p_cell_size: float = 0.5,
	p_theme_id: StringName = &"shrine"
) -> void:
	# Official map clone support
	if MapDefinition.ALL_MAP_IDS.has(template_id):
		var src: MapDefinition = MapDefinition.load_map(template_id)
		if src != null:
			var snap: Dictionary = MapFileSerializer.map_to_dict(src)
			var cloned: MapDefinition = MapFileSerializer.dict_to_map(snap)
			if cloned != null:
				cloned.map_id = p_id
				cloned.display_name = p_name if not p_name.is_empty() else ("%s · 二创" % src.display_name)
				cloned.map_category = &"custom"
				if cloned.terrain == null or not cloned.terrain.is_valid():
					var tf := TerrainHeightfield.new()
					tf.initialize_for_half_size(cloned.get_effective_half_size(), 0.5)
					cloned.terrain = tf
				map_def = cloned
				selected_obj_ref.clear()
				selected_trigger_idx = -1
				history.clear()
				last_validation.clear()
				is_dirty = true
				_rebuild_all()
				_reset_camera()
				if ui != null:
					ui.set_toast("已基于官方地图「%s」创建副本" % src.display_name)
				return

	match template_id:
		&"rpg_village":
			var v_name: String = p_name if not p_name.is_empty() else "青岚忍村 · 启程箱庭"
			map_def = MapDefinition.create_adventure_village_template(p_id, v_name, Vector2(80.0, 80.0), 1.0)
			selected_obj_ref.clear()
			selected_trigger_idx = -1
			history.clear()
			last_validation.clear()
			is_dirty = true
			_rebuild_all()
			_reset_camera()
			if ui != null:
				ui.set_toast("已新建 RPG 启程箱庭「%s」(160m × 160m) · 按 F5 可直接试玩村口闭环！" % v_name)
		&"twin_terrace":
			create_new_map(p_id, p_name if not p_name.is_empty() else "双台对峙", Vector2(15.0, 15.0), 0.5, &"shrine")
			map_def.terrain.apply_brush_flatten(Vector2(-7.0, 0.0), 4.2, 1.0, 2.0)
			map_def.terrain.apply_brush_flatten(Vector2(7.0, 0.0), 4.2, 1.0, 2.0)
			map_def.terrain.apply_brush_ramp(Vector2(-7.0, 4.0), Vector2(-7.0, 8.5), 2.8, true)
			map_def.terrain.apply_brush_ramp(Vector2(7.0, -4.0), Vector2(7.0, -8.5), 2.8, true)
			MapPrefabCatalog.place_prefab(map_def, &"pillar_stone", Vector2(-2.5, -3.5), 0)
			MapPrefabCatalog.place_prefab(map_def, &"pillar_stone", Vector2(2.5, 3.5), 0)
			MapPrefabCatalog.place_prefab(map_def, &"item_anchor", Vector2.ZERO, 0)
			is_dirty = true
			_rebuild_all()
		&"river_bridge":
			create_new_map(p_id, p_name if not p_name.is_empty() else "寒川断桥", Vector2(16.0, 14.0), 0.5, &"abyss_bridges")
			map_def.terrain.water_level = -0.35
			for gx in range(-15, 16, 2):
				map_def.terrain.apply_brush_flatten(Vector2(float(gx), 0.0), 2.8, 1.0, -1.6)
			MapPrefabCatalog.place_prefab(map_def, &"wood_bridge", Vector2(-6.0, 0.0), 0)
			MapPrefabCatalog.place_prefab(map_def, &"wood_bridge", Vector2(6.0, 0.0), 0)
			MapPrefabCatalog.place_prefab(map_def, &"wall_reflective", Vector2(0.0, -5.5), 0)
			MapPrefabCatalog.place_prefab(map_def, &"wall_reflective", Vector2(0.0, 5.5), 0)
			MapPrefabCatalog.place_prefab(map_def, &"item_anchor", Vector2(-6.0, 0.0), 0)
			MapPrefabCatalog.place_prefab(map_def, &"item_anchor", Vector2(6.0, 0.0), 0)
			is_dirty = true
			_rebuild_all()
		&"mist_bamboo":
			create_new_map(p_id, p_name if not p_name.is_empty() else "幽篁影院", Vector2(16.0, 16.0), 0.5, &"shrine")
			map_def.terrain.paint_surface(Vector2.ZERO, 16.0, TerrainHeightfield.SURFACE_GRASS)
			map_def.terrain.paint_surface(Vector2.ZERO, 5.5, TerrainHeightfield.SURFACE_STONE)
			for pt: Vector2 in [Vector2(-5.5, -4.0), Vector2(5.5, 4.0), Vector2(-6.0, 4.5), Vector2(6.0, -4.5)]:
				MapPrefabCatalog.place_prefab(map_def, &"tall_grass", pt, 0)
			MapPrefabCatalog.place_prefab(map_def, &"maple_tree", Vector2(-9.0, 0.0), 0)
			MapPrefabCatalog.place_prefab(map_def, &"maple_tree", Vector2(9.0, 0.0), 0)
			MapPrefabCatalog.place_prefab(map_def, &"shoji_door", Vector2(0.0, -4.5), 1)
			MapPrefabCatalog.place_prefab(map_def, &"shoji_door", Vector2(0.0, 4.5), 1)
			MapPrefabCatalog.place_prefab(map_def, &"item_anchor", Vector2.ZERO, 0)
			is_dirty = true
			_rebuild_all()
		_:
			create_new_map(p_id, p_name if not p_name.is_empty() else "自定义秘境", p_half_size, p_cell_size, p_theme_id)

func apply_map_resize(new_half_size: Vector2) -> void:
	if map_def == null:
		return
	var clamped := Vector2(
		clampf(new_half_size.x, MapFileSerializer.MIN_HALF_EXTENT, MapFileSerializer.MAX_HALF_EXTENT),
		clampf(new_half_size.y, MapFileSerializer.MIN_HALF_EXTENT, MapFileSerializer.MAX_HALF_EXTENT)
	)
	history.push_snapshot(map_def)
	map_def.half_size = clamped
	map_def.half_extent = maxf(clamped.x, clamped.y)
	map_def.circle_radius = map_def.half_extent
	if map_def.terrain == null or not map_def.terrain.is_valid():
		var tf := TerrainHeightfield.new()
		tf.initialize_for_half_size(clamped, 0.5)
		map_def.terrain = tf
	else:
		map_def.terrain.resize_to_half_size(clamped)
	map_def.spawn_a = Vector2(clampf(map_def.spawn_a.x, -clamped.x + 1.5, clamped.x - 1.5), clampf(map_def.spawn_a.y, -clamped.y + 1.5, clamped.y - 1.5))
	map_def.spawn_b = Vector2(clampf(map_def.spawn_b.x, -clamped.x + 1.5, clamped.x - 1.5), clampf(map_def.spawn_b.y, -clamped.y + 1.5, clamped.y - 1.5))
	_mark_dirty()
	_rebuild_all()
	if ui != null:
		ui.set_toast("地图尺寸已更新为 %.0fm × %.0fm" % [clamped.x * 2.0, clamped.y * 2.0])

func set_map_theme(theme_id: StringName) -> void:
	if map_def == null or map_def.theme_id == theme_id:
		return
	history.push_snapshot(map_def)
	map_def.theme_id = theme_id
	_mark_dirty()
	_rebuild_all()

func set_max_walkable_slope_deg(deg_val: float, push_undo: bool = false) -> void:
	if map_def == null or map_def.terrain == null:
		return
	var clamped: float = clampf(deg_val, TerrainHeightfield.MIN_SLOPE_DEG, TerrainHeightfield.MAX_SLOPE_DEG)
	if push_undo and not is_equal_approx(map_def.terrain.max_walkable_slope_deg, clamped):
		history.push_snapshot(map_def)
	map_def.terrain.max_walkable_slope_deg = clamped
	arena_geom.load_from_map(map_def)
	_mark_dirty()
	if arena_node != null and map_def.terrain.is_valid():
		arena_node.update_all_materialized_chunks()

func set_water_level(lvl: float, push_undo: bool = false) -> void:
	if map_def == null or map_def.terrain == null:
		return
	if push_undo and not is_equal_approx(map_def.terrain.water_level, lvl):
		history.push_snapshot(map_def)
	map_def.terrain.water_level = lvl
	arena_geom.load_from_map(map_def)
	_mark_dirty()
	if arena_node != null:
		if arena_node.terrain_water_mesh != null:
			arena_node.terrain_water_mesh.position.y = lvl
		arena_node.update_all_materialized_chunks()

func set_height_bounds(new_min: float, new_max: float) -> void:
	if map_def == null or map_def.terrain == null or not map_def.terrain.is_valid():
		return
	history.push_snapshot(map_def)
	var dirty: Rect2i = map_def.terrain.set_height_bounds(new_min, new_max)
	arena_geom.load_from_map(map_def)
	_mark_dirty()
	if arena_node != null:
		if dirty.size.x > 0 and dirty.size.y > 0:
			arena_node.update_terrain_region(dirty)
		else:
			arena_node.update_all_materialized_chunks()
		if arena_node.terrain_water_mesh != null:
			arena_node.terrain_water_mesh.position.y = map_def.terrain.water_level
	_sync_objects_after_terrain_edit()
	_rebuild_editor_markers()
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("地形高度范围已更新: %.1fm ~ %.1fm" % [map_def.terrain.min_height, map_def.terrain.max_height])

func run_auto_paint_terrain() -> int:
	if map_def == null or map_def.terrain == null or not map_def.terrain.is_valid():
		return 0
	var tf: TerrainHeightfield = map_def.terrain
	var keys: Array[Vector2i] = []
	for pk_v: Variant in tf._height_pages.keys():
		keys.append(pk_v as Vector2i)
	if keys.is_empty():
		var max_px: int = (tf.grid_w - 1) >> TerrainHeightfield.PAGE_SHIFT
		var max_pz: int = (tf.grid_h - 1) >> TerrainHeightfield.PAGE_SHIFT
		if (max_px + 1) * (max_pz + 1) <= 64:
			for pz in range(max_pz + 1):
				for px in range(max_px + 1):
					keys.append(Vector2i(px, pz))
	if keys.is_empty():
		if ui != null:
			ui.set_toast("当前为未雕刻平地，请先雕刻地形后再自动涂绘", true)
		return 0
	var pre_snap: Dictionary = tf.capture_page_snapshot(keys)
	var dirty: Rect2i = tf.auto_paint_by_slope_and_height(true)
	if dirty.size.x <= 0 or dirty.size.y <= 0:
		if ui != null:
			ui.set_toast("地表已与坡度/水位匹配，无需修改")
		return 0
	history.push_terrain_patch(pre_snap)
	arena_geom.terrain = tf
	_mark_dirty()
	var updated: int = arena_node.update_terrain_region(dirty) if arena_node != null else 0
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("已按坡度与水位自动涂绘地表 (刷新 %d 块)" % updated)
	return updated

func reset_terrain_flat() -> int:
	if map_def == null or map_def.terrain == null or not map_def.terrain.is_valid():
		return 0
	var tf: TerrainHeightfield = map_def.terrain
	if tf.get_allocated_page_count() == 0:
		if ui != null:
			ui.set_toast("地形已是平地")
		return 0
	var seen: Dictionary = {}
	var keys: Array[Vector2i] = []
	for pk_v: Variant in tf._height_pages.keys():
		seen[pk_v as Vector2i] = true
	for pk_v: Variant in tf._surface_pages.keys():
		seen[pk_v as Vector2i] = true
	for pk: Vector2i in seen.keys():
		keys.append(pk)
	var pre_snap: Dictionary = tf.capture_page_snapshot(keys)
	var dirty: Rect2i = tf.reset_to_flat()
	history.push_terrain_patch(pre_snap)
	arena_geom.terrain = tf
	_mark_dirty()
	var updated: int = arena_node.update_all_materialized_chunks() if arena_node != null else 0
	_sync_objects_after_terrain_edit()
	_rebuild_editor_markers()
	_update_selection_highlight()
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("已一键重置地形为平地 (可 Ctrl+Z 撤销)")
	return updated

func save_current_map(custom_path: String = "") -> Error:
	if map_def == null:
		return ERR_INVALID_PARAMETER
	var val: Dictionary = MapValidator.validate(map_def)
	last_validation = val
	_try_capture_thumbnail(custom_path)
	var err: Error = MapFileSerializer.save_sbmap(map_def, custom_path)
	if err == OK:
		_last_saved_map_id = map_def.map_id
		is_dirty = false
		MapDefinition.reload_map_catalog()
		play_editor_sfx(&"stamp" if bool(val.get("ok", false)) else &"warn")
		if ui != null:
			ui.sync_header_dirty()
			ui.update_validation_drawer(val, false)
			if bool(val.get("ok", false)):
				ui.set_toast("保存成功: user://maps/%s.sbmap (体检通过)" % String(map_def.map_id))
			else:
				var errs: Array = val.get("errors", [])
				ui.set_toast("已保存草稿，但存在 %d 项体检问题: %s" % [errs.size(), String(errs[0])], true)
	elif ui != null:
		ui.set_toast("保存失败 (错误码 %d)" % int(err), true)
	return err

func _try_capture_thumbnail(custom_path: String = "") -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vp := get_viewport()
	if vp == null:
		return
	var tex := vp.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	img.resize(320, 180, Image.INTERPOLATE_BILINEAR)
	DirAccess.make_dir_recursive_absolute(MapDefinition.USER_MAP_DIR)
	var target_sbmap: String = custom_path if not custom_path.is_empty() else MapDefinition.USER_MAP_DIR.path_join("%s.sbmap" % String(map_def.map_id))
	var thumb_path: String = target_sbmap.get_basename() + ".png"
	if img.save_png(thumb_path) == OK:
		map_def.preview_image_path = thumb_path

func load_map_from_file(file_path: String) -> bool:
	var loaded: MapDefinition = MapFileSerializer.load_sbmap(file_path)
	if loaded == null:
		if ui != null:
			ui.set_toast("加载失败: 无效或损坏的 .sbmap 文件", true)
		return false
	map_def = loaded
	selected_obj_ref.clear()
	history.clear()
	last_validation.clear()
	is_dirty = false
	_rebuild_all()
	_reset_camera()
	if ui != null:
		ui.set_toast("已加载地图: %s" % map_def.display_name)
	return true

func duplicate_saved_map(file_path: String) -> String:
	var loaded: MapDefinition = MapFileSerializer.load_sbmap(file_path)
	if loaded == null:
		return ""
	var suffix: int = 2
	var base_id: String = String(loaded.map_id)
	var new_id: String = "%s_copy" % base_id
	while FileAccess.file_exists(MapDefinition.USER_MAP_DIR.path_join("%s.sbmap" % new_id)):
		new_id = "%s_copy%d" % [base_id, suffix]
		suffix += 1
	loaded.map_id = StringName(new_id)
	loaded.display_name = "%s 副本" % loaded.display_name
	var new_path: String = MapDefinition.USER_MAP_DIR.path_join("%s.sbmap" % new_id)
	if MapFileSerializer.save_sbmap(loaded, new_path) == OK:
		MapDefinition.reload_map_catalog()
		if ui != null:
			ui.set_toast("已复制地图: %s" % new_id)
		return new_path
	return ""

func delete_saved_map(file_path: String) -> bool:
	if file_path.is_empty() or not FileAccess.file_exists(file_path):
		return false
	var err: Error = DirAccess.remove_absolute(file_path)
	var thumb: String = file_path.get_basename() + ".png"
	if FileAccess.file_exists(thumb):
		DirAccess.remove_absolute(thumb)
	if err == OK:
		MapDefinition.reload_map_catalog()
		if ui != null:
			ui.set_toast("已删除地图文件: %s" % file_path.get_file())
		return true
	return false

func list_saved_sbmap_files() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(MapDefinition.USER_MAP_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(MapFileSerializer.FILE_EXTENSION):
			out.append(MapDefinition.USER_MAP_DIR.path_join(fname))
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out

func get_saved_map_metadata(file_path: String) -> Dictionary:
	var m: MapDefinition = MapFileSerializer.load_sbmap(file_path)
	var thumb: String = file_path.get_basename() + ".png"
	if m == null:
		return {"path": file_path, "file": file_path.get_file(), "name": file_path.get_file(), "size_text": "?", "theme": "?", "thumb": thumb if FileAccess.file_exists(thumb) else ""}
	var hs: Vector2 = m.get_effective_half_size()
	return {
		"path": file_path,
		"file": file_path.get_file(),
		"map_id": String(m.map_id),
		"name": m.display_name,
		"size_text": "%.0fm × %.0fm" % [hs.x * 2.0, hs.y * 2.0],
		"theme": String(m.theme_id),
		"thumb": thumb if FileAccess.file_exists(thumb) else "",
	}

func run_validation_check(open_drawer: bool = true) -> Dictionary:
	var res: Dictionary = MapValidator.validate(map_def)
	last_validation = res
	if show_reachability_overlay:
		_rebuild_reachability_overlay()
	if ui != null:
		ui.update_validation_drawer(res, open_drawer)
		if bool(res.get("ok", false)):
			var ratio: float = float(res.get("walkable_ratio", 0.0)) * 100.0
			var wcnt: int = (res.get("warnings", []) as Array).size()
			ui.set_toast("体检通过! 可行走占比 %.0f%%%s" % [ratio, (" · %d条建议" % wcnt) if wcnt > 0 else ""])
		else:
			var errs: Array = res.get("errors", [])
			ui.set_toast("体检发现 %d 项错误: %s" % [errs.size(), String(errs[0])], true)
	return res

func build_playtest_clone(spawn_override: Vector2 = Vector2.INF) -> MapDefinition:
	if map_def == null:
		return null
	var play_copy: MapDefinition = MapFileSerializer.dict_to_map(MapFileSerializer.map_to_dict(map_def))
	if play_copy == null:
		return null
	if spawn_override.is_finite():
		var hs: Vector2 = play_copy.get_effective_half_size()
		var clamped := Vector2(clampf(spawn_override.x, -hs.x + 1.0, hs.x - 1.0), clampf(spawn_override.y, -hs.y + 1.0, hs.y - 1.0))
		var tmp_ag := ArenaGeometry.new()
		tmp_ag.load_from_map(play_copy)
		clamped = tmp_ag.find_nearest_legal_point(clamped, 0.5)
		play_copy.spawn_a = clamped
	return play_copy

func request_playtest(spawn_override: Vector2 = Vector2.INF) -> void:
	if map_def == null:
		return
	var res: Dictionary = run_validation_check(false)
	if not bool(res.get("ok", false)):
		if ui != null:
			ui.update_validation_drawer(res, true)
			ui.set_toast("存在致命体检错误，请修复后再试玩", true)
		return
	var play_copy: MapDefinition = build_playtest_clone(spawn_override)
	if play_copy == null:
		return
	if playtest_requested.get_connections().size() > 0:
		playtest_requested.emit(play_copy)
	else:
		_start_standalone_playtest(play_copy)

## Drops directly into playtest at the current camera focus (Shift+F5) for rapid large RPG map iteration.
func request_playtest_at_camera_focus() -> void:
	request_playtest(Vector2(_cam_focus.x, _cam_focus.z))

func _start_standalone_playtest(play_copy: MapDefinition) -> void:
	if _standalone_playtest_host != null and is_instance_valid(_standalone_playtest_host):
		return
	var main_packed := load("res://scenes/main/Main.tscn") as PackedScene
	if main_packed == null:
		if ui != null:
			ui.set_toast("无法加载试玩主场景 Main.tscn", true)
		return
	visible = false
	set_process(false)
	set_process_unhandled_input(false)
	if ui != null:
		ui.visible = false
	_standalone_playtest_host = main_packed.instantiate()
	get_tree().root.add_child(_standalone_playtest_host)
	_standalone_playtest_host.call("start_standalone_editor_playtest", play_copy, Callable(self, "_on_standalone_playtest_closed"))

func _on_standalone_playtest_closed() -> void:
	if _standalone_playtest_host != null and is_instance_valid(_standalone_playtest_host):
		var host: Node = _standalone_playtest_host
		_standalone_playtest_host = null
		host.queue_free()
		if host.get_parent() != null:
			host.get_parent().remove_child(host)
	_standalone_playtest_host = null
	visible = true
	set_process(true)
	set_process_unhandled_input(true)
	if ui != null:
		ui.visible = true
		ui.set_toast("已从试玩返回地图工坊 (保留全部编辑与撤销栈)")
	if camera != null:
		camera.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ==============================================================================
# TOOLS, BRUSHES, PREFABS, OBJECT EDITING, TRIGGERS & UNDO/REDO
# ==============================================================================

func set_tool_mode(mode: StringName, brush_id: StringName = &"") -> void:
	tool_mode = mode
	if brush_id != &"":
		active_brush = brush_id
	_is_dragging_ramp = false
	if _ramp_preview_root != null:
		_ramp_preview_root.visible = false
	if ui != null:
		ui.sync_from_editor()

func set_prefab_placement(prefab_id: StringName) -> void:
	tool_mode = &"place"
	active_prefab_id = prefab_id
	_record_recent_prefab(prefab_id)
	roll_next_placement_variation()
	if ui != null:
		ui.sync_from_editor()

func set_rotation_step_deg(step_deg: float) -> void:
	rotation_step_deg = clampf(step_deg, 1.0, 90.0)
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("旋转步进: %d°" % int(roundf(rotation_step_deg)))

func set_random_scale_params(enabled: bool, min_s: float, max_s: float, y_jitter: float = 0.12) -> void:
	random_scale_enabled = enabled
	random_scale_min = clampf(minf(min_s, max_s), 0.25, 3.5)
	random_scale_max = clampf(maxf(min_s, max_s), random_scale_min, 4.0)
	random_scale_y_jitter = clampf(y_jitter, 0.0, 0.5)
	roll_next_placement_variation()
	if ui != null:
		ui.sync_from_editor()

func set_random_rot_params(enabled: bool, mode: StringName = &"full_360") -> void:
	random_rot_enabled = enabled
	random_rot_mode = mode
	roll_next_placement_variation()
	if ui != null:
		ui.sync_from_editor()

func is_active_prefab_scalable() -> bool:
	var p: Dictionary = MapPrefabCatalog.get_prefab_by_id(active_prefab_id)
	if p.is_empty():
		return false
	var target: StringName = p.get("target_array", &"")
	return target in [&"sight_occluders", &"decor_props", &"obstacles", &"ambient_triggers", &"grip_zones"]

func roll_next_placement_variation() -> void:
	if random_scale_enabled and is_active_prefab_scalable():
		_pending_scale_xz = snappedf(_rng_place.randf_range(random_scale_min, random_scale_max), 0.01)
		var y_mul: float = 1.0 + _rng_place.randf_range(-random_scale_y_jitter, random_scale_y_jitter)
		_pending_scale_y = clampf(snappedf(_pending_scale_xz * y_mul, 0.01), 0.25, 4.0)
	else:
		_pending_scale_xz = 1.0
		_pending_scale_y = 1.0

	if random_rot_enabled:
		match random_rot_mode:
			&"step_snap":
				var steps: int = maxi(1, int(roundf(360.0 / maxf(1.0, rotation_step_deg))))
				_pending_yaw_deg = fposmod(float(_rng_place.randi_range(0, steps - 1)) * rotation_step_deg, 360.0)
			&"jitter_30":
				_pending_yaw_deg = fposmod(placement_yaw_deg + _rng_place.randf_range(-30.0, 30.0), 360.0)
			_:
				_pending_yaw_deg = fposmod(snappedf(_rng_place.randf_range(0.0, 360.0), 1.0), 360.0)
	else:
		_pending_yaw_deg = fposmod(placement_yaw_deg, 360.0)

	_pending_seed = _rng_place.randi_range(100, 999999) if random_seed_enabled else 0
	_ghost_cache_key = ""

func get_effective_placement_yaw_deg() -> float:
	return _pending_yaw_deg if random_rot_enabled else fposmod(placement_yaw_deg, 360.0)

func _record_recent_prefab(prefab_id: StringName) -> void:
	if prefab_id == &"":
		return
	var idx: int = recent_prefab_ids.find(prefab_id)
	if idx >= 0:
		recent_prefab_ids.remove_at(idx)
	recent_prefab_ids.push_front(prefab_id)
	if recent_prefab_ids.size() > 6:
		recent_prefab_ids.resize(6)

func set_placement_snap_step(step_m: float) -> void:
	placement_snap_step = maxf(0.0, step_m)
	if ui != null:
		ui.set_toast("网格吸附: %s" % ("关" if placement_snap_step <= 0.001 else "%.2fm" % placement_snap_step))

func snap_world_pos(pos: Vector2, snap_enabled: bool = true) -> Vector2:
	if not snap_enabled or placement_snap_step <= 0.001:
		return pos
	return Vector2(
		roundf(pos.x / placement_snap_step) * placement_snap_step,
		roundf(pos.y / placement_snap_step) * placement_snap_step
	)

func set_keep_placing_after_place(enabled: bool) -> void:
	keep_placing_after_place = enabled
	if not enabled:
		continuous_place_enabled = false
		_is_continuous_placing = false
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("放置模式: %s" % ("连续放置 (放后保持放置)" if enabled else "单次放置 (放后自动回到点选)"))

func set_continuous_place_enabled(enabled: bool) -> void:
	continuous_place_enabled = enabled
	if enabled and not keep_placing_after_place:
		keep_placing_after_place = true
	if enabled:
		scatter_enabled = false
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("拖拽连续铺设: %s" % ("开" if enabled else "关"))

func set_scatter_enabled(enabled: bool) -> void:
	scatter_enabled = enabled
	if enabled:
		tool_mode = &"place"
		keep_placing_after_place = true
		continuous_place_enabled = false
		if not random_scale_enabled:
			random_scale_enabled = true
		if not random_rot_enabled:
			random_rot_enabled = true
		_hide_all_placement_ghosts()
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("生态散布画刷: %s (左键撒播 · Shift+左键擦除)" % ("开" if enabled else "关"))

func set_scatter_params(radius: float, density: int, min_spacing: float, avoid_water: bool, avoid_steep: bool, avoid_obs: bool) -> void:
	scatter_radius = clampf(radius, 1.5, 48.0)
	scatter_density = clampi(density, 1, 24)
	scatter_min_spacing = clampf(min_spacing, 0.4, 12.0)
	scatter_avoid_water = avoid_water
	scatter_avoid_steep = avoid_steep
	scatter_avoid_obstacles = avoid_obs
	if ui != null:
		ui.sync_from_editor()

func toggle_scatter_pool_prefab(prefab_id: StringName) -> void:
	var idx: int = scatter_pool_ids.find(prefab_id)
	if idx >= 0:
		scatter_pool_ids.remove_at(idx)
	else:
		scatter_pool_ids.append(prefab_id)
	if ui != null:
		ui.sync_from_editor()

func clear_scatter_pool() -> void:
	scatter_pool_ids.clear()
	if ui != null:
		ui.sync_from_editor()

func _is_scatter_eligible(prefab_id: StringName) -> bool:
	var p: Dictionary = MapPrefabCatalog.get_prefab_by_id(prefab_id)
	if p.is_empty():
		return false
	var target: StringName = p.get("target_array", &"")
	return target in [&"decor_props", &"sight_occluders", &"ambient_triggers"]

## Batch-scatters vegetation/rocks inside a circle of scatter_radius with spacing & environment filters.
func apply_scatter_at(center: Vector2, push_undo: bool = true) -> int:
	if map_def == null:
		return 0
	var pool: Array[StringName] = []
	for pid: StringName in scatter_pool_ids:
		if _is_scatter_eligible(pid):
			pool.append(pid)
	if pool.is_empty():
		if _is_scatter_eligible(active_prefab_id):
			pool.append(active_prefab_id)
		else:
			pool.append(&"prop_garden_rock")

	var hs: Vector2 = map_def.get_effective_half_size()
	var min_sp_sq: float = scatter_min_spacing * scatter_min_spacing
	var existing_pts: Array[Vector2] = []
	for dp: Dictionary in map_def.decor_props:
		existing_pts.append(dp.get("center", Vector2.ZERO))
	for occ: Dictionary in map_def.sight_occluders:
		existing_pts.append(occ.get("center", Vector2.ZERO))

	var placed_cnt: int = 0
	var undo_done: bool = false
	var max_attempts: int = scatter_density * 5
	for _ai in range(max_attempts):
		if placed_cnt >= scatter_density:
			break
		var a: float = _rng_place.randf_range(0.0, TAU)
		var r: float = sqrt(_rng_place.randf()) * scatter_radius
		var cand: Vector2 = center + Vector2(cos(a) * r, sin(a) * r)
		if absf(cand.x) > hs.x - 0.5 or absf(cand.y) > hs.y - 0.5:
			continue
		if scatter_avoid_water and arena_geom.is_point_in_water(cand, 0.30):
			continue
		if scatter_avoid_steep and not arena_geom.is_point_walkable_terrain(cand, false):
			continue
		if scatter_avoid_obstacles and arena_geom.is_point_inside_wall_only(cand, 0.40):
			continue
		var too_close: bool = false
		for ep: Vector2 in existing_pts:
			if cand.distance_squared_to(ep) < min_sp_sq:
				too_close = true
				break
		if too_close:
			continue

		if push_undo and not undo_done:
			history.push_snapshot(map_def)
			undo_done = true

		var chosen_id: StringName = pool[_rng_place.randi_range(0, pool.size() - 1)]
		var sc_xz: float = snappedf(_rng_place.randf_range(random_scale_min, random_scale_max), 0.01) if random_scale_enabled else 1.0
		var y_mul: float = (1.0 + _rng_place.randf_range(-random_scale_y_jitter, random_scale_y_jitter)) if random_scale_enabled else 1.0
		var sc_y: float = clampf(snappedf(sc_xz * y_mul, 0.01), 0.25, 4.0)
		var yaw_d: float = fposmod(snappedf(_rng_place.randf_range(0.0, 360.0), 1.0), 360.0) if random_rot_enabled else fposmod(placement_yaw_deg, 360.0)
		var vseed: int = _rng_place.randi_range(100, 999999)

		MapPrefabCatalog.place_prefab_ex(map_def, chosen_id, cand, yaw_d, Vector2.ZERO, sc_xz, sc_y, vseed)
		existing_pts.append(cand)
		placed_cnt += 1

		var mxs: Array[Dictionary] = get_symmetry_mirror_transforms_deg(cand, yaw_d)
		for mi in range(mxs.size()):
			var mp: Vector2 = mxs[mi]["pos"] as Vector2
			if absf(mp.x) <= hs.x - 0.5 and absf(mp.y) <= hs.y - 0.5:
				MapPrefabCatalog.place_prefab_ex(map_def, chosen_id, mp, float(mxs[mi]["yaw_deg"]), mxs[mi]["dir"] as Vector2, sc_xz, sc_y, vseed + (mi + 1) * 7919)
				existing_pts.append(mp)

	if placed_cnt > 0:
		_mark_dirty()
		_rebuild_objects_and_markers()
		play_editor_sfx(&"place")
	return placed_cnt

## Erases decor_props & circular foliage sight_occluders inside scatter_radius (Shift+Click in scatter mode).
func erase_scatter_at(center: Vector2, push_undo: bool = true) -> int:
	if map_def == null:
		return 0
	var centers: Array[Vector2] = get_symmetry_points(center)
	var r_sq: float = scatter_radius * scatter_radius
	var removed: int = 0
	var undo_done: bool = false

	for i in range(map_def.decor_props.size() - 1, -1, -1):
		var c: Vector2 = map_def.decor_props[i].get("center", Vector2.ZERO)
		var hit: bool = false
		for sc: Vector2 in centers:
			if c.distance_squared_to(sc) <= r_sq:
				hit = true
				break
		if hit:
			if push_undo and not undo_done:
				history.push_snapshot(map_def)
				undo_done = true
			map_def.decor_props.remove_at(i)
			removed += 1

	for i in range(map_def.sight_occluders.size() - 1, -1, -1):
		var occ: Dictionary = map_def.sight_occluders[i]
		if StringName(String(occ.get("shape", "circle"))) != &"circle":
			continue
		var c2: Vector2 = occ.get("center", Vector2.ZERO)
		var hit2: bool = false
		for sc2: Vector2 in centers:
			if c2.distance_squared_to(sc2) <= r_sq:
				hit2 = true
				break
		if hit2:
			if push_undo and not undo_done:
				history.push_snapshot(map_def)
				undo_done = true
			map_def.sight_occluders.remove_at(i)
			removed += 1

	if removed > 0:
		selected_obj_ref = {}
		_mark_dirty()
		_rebuild_objects_and_markers()
		play_editor_sfx(&"click")
	return removed

## Unified mouse-click placement entry used by viewport left-click & automated tests.
## In single-shot mode (keep_placing_after_place == false), returns to select mode after placing
## unless Shift is held to temporarily chain placements.
func handle_place_click(world_pos: Vector2, snap_on: bool = true, shift_held: bool = false) -> Dictionary:
	if scatter_enabled:
		_is_scattering = true
		_scatter_erase_mode = shift_held
		_last_scatter_pos = world_pos
		if shift_held:
			erase_scatter_at(world_pos, true)
		else:
			apply_scatter_at(world_pos, true)
		return {}
	var placed_pos: Vector2 = snap_world_pos(world_pos, snap_on)
	var ref: Dictionary = place_active_prefab_at(placed_pos, false, true)
	if keep_placing_after_place:
		if continuous_place_enabled and active_prefab_id != &"spawn_a" and active_prefab_id != &"spawn_b" and active_prefab_id != &"altar_anchor":
			_is_continuous_placing = true
			_last_continuous_place_pos = placed_pos
	elif not shift_held:
		tool_mode = &"select"
		_hide_all_placement_ghosts()
		_update_selection_highlight()
		if ui != null:
			ui.sync_from_editor()
	return ref

func eyedropper_pick_at(world_pos: Vector2) -> bool:
	if map_def == null:
		return false
	var picked: Dictionary = MapPrefabCatalog.pick_object_at(map_def, world_pos, 1.8)
	if picked.is_empty():
		return false
	var resolved: Dictionary = MapPrefabCatalog.resolve_prefab_for_object(map_def, picked)
	if resolved.is_empty():
		return false
	var pid: StringName = resolved["prefab_id"]
	placement_yaw_deg = fposmod(float(resolved.get("yaw_deg", float(int(resolved.get("rot_quarter", 0))) * 90.0)), 360.0)
	set_prefab_placement(pid)
	var pd: Dictionary = MapPrefabCatalog.get_prefab_by_id(pid)
	if ui != null:
		ui.set_toast("吸管取样: %s (%.0f°)" % [String(pd.get("label", pid)), placement_yaw_deg])
	play_editor_sfx(&"click")
	return true

func select_object_ref(obj_ref: Dictionary, focus_cam: bool = true) -> bool:
	if map_def == null or obj_ref.is_empty():
		return false
	var info: Dictionary = MapPrefabCatalog.get_object_info(map_def, obj_ref)
	if info.is_empty():
		return false
	tool_mode = &"select"
	selected_obj_ref = obj_ref.duplicate(true)
	_update_selection_highlight()
	if focus_cam:
		focus_camera_on(info.get("pos", Vector2.ZERO) as Vector2)
	if ui != null:
		ui.sync_from_editor()
	return true

func rotate_placement_90() -> void:
	rotate_placement(1.0)

func rotate_placement(sign_dir: float = 1.0) -> void:
	var delta_deg: float = rotation_step_deg * (1.0 if sign_dir >= 0.0 else -1.0)
	if tool_mode == &"select" and not selected_obj_ref.is_empty():
		rotate_selected_object(sign_dir)
		return
	placement_yaw_deg = fposmod(placement_yaw_deg + delta_deg, 360.0)
	if not random_rot_enabled or random_rot_mode == &"jitter_30":
		_pending_yaw_deg = placement_yaw_deg
	_ghost_cache_key = ""
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("放置朝向: %.0f° (步进 %d°)" % [placement_yaw_deg, int(roundf(rotation_step_deg))])

func get_effective_symmetry_mode() -> StringName:
	if symmetry_mode == &"none" and symmetry_180:
		return &"rot180"
	return symmetry_mode

func set_symmetry_mode(mode: StringName) -> void:
	symmetry_mode = mode
	symmetry_180 = (mode != &"none")
	_update_symmetry_axis_visibility()
	if ui != null:
		ui.sync_from_editor()

func toggle_symmetry() -> void:
	if get_effective_symmetry_mode() == &"none":
		set_symmetry_mode(&"rot180")
	else:
		set_symmetry_mode(&"none")

func cycle_symmetry_mode() -> void:
	var order: Array[StringName] = [&"none", &"rot180", &"mirror_x", &"mirror_z", &"quad"]
	var cur: StringName = get_effective_symmetry_mode()
	var idx: int = order.find(cur)
	var next_mode: StringName = order[(idx + 1) % order.size()]
	set_symmetry_mode(next_mode)
	if ui != null:
		var labels: Dictionary = {
			&"none": "对称: 关",
			&"rot180": "对称: 180° 中心旋转",
			&"mirror_x": "对称: 左右镜像 (X轴)",
			&"mirror_z": "对称: 前后镜像 (Z轴)",
			&"quad": "对称: 四象限对称",
		}
		ui.set_toast(String(labels.get(next_mode, "对称已切换")))

func _update_symmetry_axis_visibility() -> void:
	if _symmetry_axis_node == null:
		return
	var mode: StringName = get_effective_symmetry_mode()
	_symmetry_axis_node.visible = (mode != &"none")
	var ch: Array[Node] = _symmetry_axis_node.get_children()
	if ch.size() >= 3:
		# ch[0] = X-axis horizontal bar (Z=0 mirror line), ch[1] = Z-axis vertical bar (X=0 mirror line), ch[2] = center dot
		(ch[0] as Node3D).visible = (mode == &"rot180" or mode == &"mirror_z" or mode == &"quad")
		(ch[1] as Node3D).visible = (mode == &"rot180" or mode == &"mirror_x" or mode == &"quad")
		(ch[2] as Node3D).visible = (mode == &"rot180" or mode == &"quad")

func get_symmetry_points(pt: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = [pt]
	var mode: StringName = get_effective_symmetry_mode()
	if mode == &"none":
		return out
	var candidates: Array[Vector2] = []
	match mode:
		&"rot180":
			candidates.append(Vector2(-pt.x, -pt.y))
		&"mirror_x":
			candidates.append(Vector2(-pt.x, pt.y))
		&"mirror_z":
			candidates.append(Vector2(pt.x, -pt.y))
		&"quad":
			candidates.append(Vector2(-pt.x, pt.y))
			candidates.append(Vector2(pt.x, -pt.y))
			candidates.append(Vector2(-pt.x, -pt.y))
	for c: Vector2 in candidates:
		var dup: bool = false
		for e: Vector2 in out:
			if c.distance_squared_to(e) < 0.04:
				dup = true
				break
		if not dup:
			out.append(c)
	return out

func get_symmetry_mirrors_only(pt: Vector2) -> Array[Vector2]:
	var all_pts: Array[Vector2] = get_symmetry_points(pt)
	var out: Array[Vector2] = []
	for i in range(1, all_pts.size()):
		out.append(all_pts[i])
	return out

static func _dir_to_rot_quarter(d: Vector2) -> int:
	if absf(d.x) >= absf(d.y):
		return 1 if d.x >= 0.0 else 3
	return 2 if d.y >= 0.0 else 0

## Returns mirror placement transforms (excluding primary) matching all 5 symmetry modes,
## preserving exact orientation at arbitrary yaw_deg under rot180 / mirror_x / mirror_z / quad.
func get_symmetry_mirror_transforms_deg(pt: Vector2, yaw_deg: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var mode: StringName = get_effective_symmetry_mode()
	if mode == &"none":
		return out
	var d0: Vector2 = Vector2(0.0, -1.0).rotated(deg_to_rad(yaw_deg))
	var yaw_180: float = fposmod(yaw_deg + 180.0, 360.0)
	var yaw_mx: float = fposmod(-yaw_deg, 360.0)
	var yaw_mz: float = fposmod(180.0 - yaw_deg, 360.0)
	var candidates: Array[Dictionary] = []
	match mode:
		&"rot180":
			var d180: Vector2 = -d0
			candidates.append({"pos": Vector2(-pt.x, -pt.y), "dir": d180, "yaw_deg": yaw_180, "rot_q": _dir_to_rot_quarter(d180)})
		&"mirror_x":
			var dx: Vector2 = Vector2(-d0.x, d0.y)
			candidates.append({"pos": Vector2(-pt.x, pt.y), "dir": dx, "yaw_deg": yaw_mx, "rot_q": _dir_to_rot_quarter(dx)})
		&"mirror_z":
			var dz: Vector2 = Vector2(d0.x, -d0.y)
			candidates.append({"pos": Vector2(pt.x, -pt.y), "dir": dz, "yaw_deg": yaw_mz, "rot_q": _dir_to_rot_quarter(dz)})
		&"quad":
			var dx_q: Vector2 = Vector2(-d0.x, d0.y)
			var dz_q: Vector2 = Vector2(d0.x, -d0.y)
			var d180_q: Vector2 = -d0
			candidates.append({"pos": Vector2(-pt.x, pt.y), "dir": dx_q, "yaw_deg": yaw_mx, "rot_q": _dir_to_rot_quarter(dx_q)})
			candidates.append({"pos": Vector2(pt.x, -pt.y), "dir": dz_q, "yaw_deg": yaw_mz, "rot_q": _dir_to_rot_quarter(dz_q)})
			candidates.append({"pos": Vector2(-pt.x, -pt.y), "dir": d180_q, "yaw_deg": yaw_180, "rot_q": _dir_to_rot_quarter(d180_q)})
	var seen: Array[Vector2] = [pt]
	for cand: Dictionary in candidates:
		var cp: Vector2 = cand["pos"]
		var dup: bool = false
		for sp: Vector2 in seen:
			if cp.distance_squared_to(sp) < 0.04:
				dup = true
				break
		if not dup:
			seen.append(cp)
			out.append(cand)
	return out

func get_symmetry_mirror_transforms(pt: Vector2, rot_q: int) -> Array[Dictionary]:
	return get_symmetry_mirror_transforms_deg(pt, float(posmod(rot_q, 4)) * 90.0)

func toggle_slope_heatmap() -> void:
	slope_heatmap_on = not slope_heatmap_on
	if arena_node != null:
		arena_node.set_slope_heatmap_alpha(0.62 if slope_heatmap_on else 0.0)
	if ui != null:
		ui.sync_from_editor()

func toggle_world_labels() -> void:
	show_world_labels = not show_world_labels
	_rebuild_editor_markers()
	if ui != null:
		ui.sync_from_editor()

func toggle_grid_overlay() -> void:
	show_grid_overlay = not show_grid_overlay
	if _grid_overlay_root != null:
		_grid_overlay_root.visible = show_grid_overlay
	if ui != null:
		ui.sync_from_editor()

func toggle_reachability_overlay() -> void:
	show_reachability_overlay = not show_reachability_overlay
	if show_reachability_overlay:
		if last_validation.is_empty():
			last_validation = MapValidator.validate(map_def)
		_rebuild_reachability_overlay()
	else:
		_clear_node_children(_reach_overlay_root)
	if ui != null:
		ui.sync_from_editor()

func toggle_ui_preview() -> void:
	ui_hidden_preview = not ui_hidden_preview
	if ui != null:
		ui.set_preview_hidden(ui_hidden_preview)

func get_max_brush_radius() -> float:
	if map_def == null:
		return 16.0
	var hs: Vector2 = map_def.get_effective_half_size()
	return clampf(maxf(hs.x, hs.y) * 0.16, 16.0, 128.0)

func adjust_brush_radius(delta_r: float) -> void:
	brush_radius = clampf(brush_radius + delta_r, 0.8, get_max_brush_radius())
	if ui != null:
		ui.sync_from_editor()

func scale_brush_radius(factor: float) -> void:
	if tool_mode == &"place" and scatter_enabled:
		var next_s: float = scatter_radius * factor
		if absf(next_s - scatter_radius) < 0.3:
			next_s = scatter_radius + (0.3 if factor > 1.0 else -0.3)
		scatter_radius = clampf(snappedf(next_s, 0.1), 1.5, 48.0)
		if ui != null:
			ui.sync_from_editor()
		return
	var max_r: float = get_max_brush_radius()
	var next_r: float = brush_radius * factor
	if absf(next_r - brush_radius) < 0.2:
		next_r = brush_radius + (0.2 if factor > 1.0 else -0.2)
	brush_radius = clampf(snappedf(next_r, 0.1), 0.8, max_r)
	if ui != null:
		ui.sync_from_editor()

func adjust_brush_strength(delta_s: float) -> void:
	brush_strength = clampf(brush_strength + delta_s, 0.05, 1.5)
	if ui != null:
		ui.sync_from_editor()

func toggle_editor_fog() -> void:
	editor_fog_on = not editor_fog_on
	if arena_node != null:
		arena_node.set_editor_fog_enabled(editor_fog_on)
		if editor_fog_on:
			arena_node.update_editor_fog_for_altitude(_cam_distance)
	if ui != null:
		ui.sync_from_editor()

func undo() -> bool:
	if map_def == null:
		return false
	var res: Dictionary = history.undo_action(map_def)
	if not bool(res.get("ok", false)):
		return false
	if res.get("kind", &"") == &"terrain_patch":
		var dirty: Rect2i = res.get("dirty_rect", Rect2i())
		arena_geom.terrain = map_def.terrain
		_mark_dirty()
		if arena_node != null and dirty.size.x > 0 and dirty.size.y > 0:
			arena_node.update_terrain_region(dirty)
		_sync_objects_after_terrain_edit()
		_rebuild_editor_markers()
		_update_selection_highlight()
		if ui != null:
			ui.sync_from_editor()
			ui.set_toast("已撤销地形雕刻")
		return true
	map_def = res.get("map", null) as MapDefinition
	selected_obj_ref.clear()
	_mark_dirty()
	_rebuild_all()
	if ui != null:
		ui.set_toast("已撤销")
	return true

func redo() -> bool:
	if map_def == null:
		return false
	var res: Dictionary = history.redo_action(map_def)
	if not bool(res.get("ok", false)):
		return false
	if res.get("kind", &"") == &"terrain_patch":
		var dirty: Rect2i = res.get("dirty_rect", Rect2i())
		arena_geom.terrain = map_def.terrain
		_mark_dirty()
		if arena_node != null and dirty.size.x > 0 and dirty.size.y > 0:
			arena_node.update_terrain_region(dirty)
		_sync_objects_after_terrain_edit()
		_rebuild_editor_markers()
		_update_selection_highlight()
		if ui != null:
			ui.sync_from_editor()
			ui.set_toast("已重做地形雕刻")
		return true
	map_def = res.get("map", null) as MapDefinition
	selected_obj_ref.clear()
	_mark_dirty()
	_rebuild_all()
	if ui != null:
		ui.set_toast("已重做")
	return true

func _record_stroke_pre_pages(tf: TerrainHeightfield, center: Vector2, radius: float) -> void:
	if tf == null or not tf.is_valid():
		return
	var r: float = maxf(tf.cell_size * 0.5, radius) + tf.cell_size
	var min_g: Vector2 = tf.world_to_grid_f(center - Vector2(r, r))
	var max_g: Vector2 = tf.world_to_grid_f(center + Vector2(r, r))
	var x0: int = clampi(int(floor(min_g.x)), 0, tf.grid_w - 1)
	var z0: int = clampi(int(floor(min_g.y)), 0, tf.grid_h - 1)
	var x1: int = clampi(int(ceil(max_g.x)), 0, tf.grid_w - 1)
	var z1: int = clampi(int(ceil(max_g.y)), 0, tf.grid_h - 1)
	var keys: Array[Vector2i] = tf.get_page_keys_in_rect(Rect2i(x0, z0, maxi(1, x1 - x0 + 1), maxi(1, z1 - z0 + 1)))
	var hp_map: Dictionary = _stroke_pre_pages["height_pages"]
	var sp_map: Dictionary = _stroke_pre_pages["surface_pages"]
	var new_keys: Array[Vector2i] = []
	for pk: Vector2i in keys:
		if not hp_map.has(pk) and not sp_map.has(pk):
			new_keys.append(pk)
	if new_keys.is_empty():
		return
	var snap: Dictionary = tf.capture_page_snapshot(new_keys)
	for pk: Vector2i in new_keys:
		hp_map[pk] = (snap["height_pages"] as Dictionary).get(pk, null)
		sp_map[pk] = (snap["surface_pages"] as Dictionary).get(pk, null)

func _has_placed_objects() -> bool:
	if map_def == null:
		return false
	return (
		not map_def.obstacles.is_empty()
		or not map_def.breakable_walls.is_empty()
		or not map_def.elevated_zones.is_empty()
		or not map_def.ramps.is_empty()
		or not map_def.sight_occluders.is_empty()
		or not map_def.water_zones.is_empty()
		or not map_def.grip_zones.is_empty()
		or not map_def.ambient_triggers.is_empty()
	)

func _sync_objects_after_terrain_edit() -> void:
	if map_def == null or arena_node == null:
		return
	if _has_placed_objects():
		arena_node.rebuild_objects_only()

func _apply_brush_point_no_rebuild(tf: TerrainHeightfield, world_pos: Vector2, invert: bool, eff_strength: float) -> Rect2i:
	var targets: Array[Vector2] = get_symmetry_points(world_pos)
	if _is_sculpting:
		for pt_pre: Vector2 in targets:
			_record_stroke_pre_pages(tf, pt_pre, brush_radius)
	var merged := Rect2i()
	for pt: Vector2 in targets:
		var dirty := Rect2i()
		match active_brush:
			&"raise":
				var s: float = -eff_strength if invert else eff_strength
				dirty = tf.apply_brush_raise(pt, brush_radius, s, brush_falloff)
			&"lower":
				var s2: float = eff_strength if invert else -eff_strength
				dirty = tf.apply_brush_raise(pt, brush_radius, s2, brush_falloff)
			&"flatten":
				dirty = tf.apply_brush_flatten(pt, brush_radius, clampf(eff_strength, 0.04, 1.0), flatten_target_height, brush_falloff)
			&"smooth":
				dirty = tf.apply_brush_smooth(pt, brush_radius, clampf(eff_strength, 0.04, 1.0), brush_falloff)
			&"terrace":
				dirty = tf.apply_brush_terrace(pt, brush_radius, clampf(eff_strength, 0.04, 1.0), terrace_step_height, brush_falloff)
			&"noise":
				var sn: float = -eff_strength if invert else eff_strength
				dirty = tf.apply_brush_noise(pt, brush_radius, sn, noise_scale, noise_seed, brush_falloff)
			&"paint":
				dirty = tf.paint_surface(pt, brush_radius, paint_surface_id)
		if dirty.size.x > 0 and dirty.size.y > 0:
			merged = dirty if (merged.size.x == 0) else merged.merge(dirty)
	return merged

func apply_brush_at(world_pos: Vector2, invert: bool = false, delta_scale: float = 1.0) -> Rect2i:
	if map_def == null or map_def.terrain == null or not map_def.terrain.is_valid():
		return Rect2i()
	var tf: TerrainHeightfield = map_def.terrain
	var eff_strength: float = brush_strength * clampf(delta_scale, 0.05, 2.0)
	var merged: Rect2i = _apply_brush_point_no_rebuild(tf, world_pos, invert, eff_strength)
	if merged.size.x > 0 and merged.size.y > 0:
		# Share terrain reference directly during live stroke to avoid O(N) per-frame array cloning
		arena_geom.terrain = tf
		_mark_dirty()
		if arena_node != null:
			arena_node.update_terrain_region(merged)
	return merged

## Continuous spacing-interpolated brush stroke segment (prevents beaded/gapped strokes on fast drags).
func apply_brush_stroke_segment(from_pos: Vector2, to_pos: Vector2, invert: bool = false, delta_scale: float = 1.0) -> Rect2i:
	if map_def == null or map_def.terrain == null or not map_def.terrain.is_valid():
		return Rect2i()
	var tf: TerrainHeightfield = map_def.terrain
	var dist: float = from_pos.distance_to(to_pos)
	var spacing: float = maxf(tf.cell_size * 0.5, brush_radius * 0.28)
	var steps: int = clampi(int(ceilf(dist / maxf(0.1, spacing))), 1, 16)
	var base_strength: float = brush_strength * clampf(delta_scale, 0.05, 2.0)
	# For additive raise/lower brushes, distribute step strength smoothly when interpolating multiple steps
	var step_strength: float = base_strength
	if steps > 1 and (active_brush == &"raise" or active_brush == &"lower"):
		step_strength = base_strength / pow(float(steps), 0.65)
	var merged := Rect2i()
	for i in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		var pt: Vector2 = from_pos.lerp(to_pos, t)
		var d: Rect2i = _apply_brush_point_no_rebuild(tf, pt, invert, step_strength)
		if d.size.x > 0 and d.size.y > 0:
			merged = d if (merged.size.x == 0) else merged.merge(d)
	if merged.size.x > 0 and merged.size.y > 0:
		arena_geom.terrain = tf
		_mark_dirty()
		if arena_node != null:
			arena_node.update_terrain_region(merged)
	return merged

func apply_ramp_stroke(start_pt: Vector2, end_pt: Vector2) -> Rect2i:
	if map_def == null or map_def.terrain == null or not map_def.terrain.is_valid():
		return Rect2i()
	if start_pt.distance_to(end_pt) < 0.35:
		return Rect2i()
	var tf: TerrainHeightfield = map_def.terrain
	var width: float = maxf(1.2, brush_radius * 1.4)
	_stroke_pre_pages = {"height_pages": {}, "surface_pages": {}}
	var pad_r: float = start_pt.distance_to(end_pt) * 0.5 + width
	var start_pts: Array[Vector2] = get_symmetry_points(start_pt)
	var end_pts: Array[Vector2] = get_symmetry_points(end_pt)
	var pair_cnt: int = mini(start_pts.size(), end_pts.size())
	for pi in range(pair_cnt):
		_record_stroke_pre_pages(tf, (start_pts[pi] + end_pts[pi]) * 0.5, pad_r)
	history.push_terrain_patch(_stroke_pre_pages)
	_stroke_pre_pages = {"height_pages": {}, "surface_pages": {}}
	var merged := Rect2i()
	for pi in range(pair_cnt):
		var d: Rect2i = tf.apply_brush_ramp(start_pts[pi], end_pts[pi], width, ramp_clamp_slope)
		if d.size.x > 0 and d.size.y > 0:
			merged = d if merged.size.x == 0 else merged.merge(d)
	if merged.size.x > 0 and merged.size.y > 0:
		arena_geom.terrain = tf
		_mark_dirty()
		if arena_node != null:
			arena_node.update_terrain_region(merged)
		_sync_objects_after_terrain_edit()
		_rebuild_editor_markers()
		if ui != null:
			ui.sync_from_editor()
			ui.set_toast("已雕刻斜坡 (宽 %.1fm · %s)" % [width, "自动限坡" if ramp_clamp_slope else "自由坡度"])
	return merged

func place_active_prefab_at(world_pos: Vector2, snap_enabled: bool = true, push_undo: bool = true) -> Dictionary:
	if map_def == null:
		return {}
	if push_undo:
		history.push_snapshot(map_def)
	var snapped: Vector2 = snap_world_pos(world_pos, snap_enabled)
	var eff_yaw: float = get_effective_placement_yaw_deg()
	var sc_xz: float = _pending_scale_xz if (random_scale_enabled and is_active_prefab_scalable()) else 1.0
	var sc_y: float = _pending_scale_y if (random_scale_enabled and is_active_prefab_scalable()) else 1.0
	var vseed: int = _pending_seed if random_seed_enabled else 0
	var ref: Dictionary = MapPrefabCatalog.place_prefab_ex(map_def, active_prefab_id, snapped, eff_yaw, Vector2.ZERO, sc_xz, sc_y, vseed)
	if active_prefab_id != &"spawn_a" and active_prefab_id != &"spawn_b" and active_prefab_id != &"altar_anchor":
		var mirror_xforms: Array[Dictionary] = get_symmetry_mirror_transforms_deg(snapped, eff_yaw)
		for mi in range(mirror_xforms.size()):
			var mx: Dictionary = mirror_xforms[mi]
			MapPrefabCatalog.place_prefab_ex(
				map_def,
				active_prefab_id,
				mx["pos"] as Vector2,
				float(mx["yaw_deg"]),
				mx["dir"] as Vector2,
				sc_xz,
				sc_y,
				(vseed + (mi + 1) * 7919) if vseed != 0 else 0
			)
	selected_obj_ref = ref
	_mark_dirty()
	_rebuild_objects_and_markers()
	roll_next_placement_variation()
	play_editor_sfx(&"place")
	return ref

func move_selected_object(new_pos: Vector2, push_undo: bool = true) -> bool:
	if map_def == null or selected_obj_ref.is_empty():
		return false
	if push_undo:
		history.push_snapshot(map_def)
	var ok: bool = MapPrefabCatalog.move_object_ref(map_def, selected_obj_ref, new_pos)
	if ok:
		_mark_dirty()
		_rebuild_objects_and_markers()
	return ok

func rotate_selected_object(sign_dir: float = 1.0) -> bool:
	if map_def == null or selected_obj_ref.is_empty():
		return false
	history.push_snapshot(map_def)
	var delta_deg: float = rotation_step_deg * (1.0 if sign_dir >= 0.0 else -1.0)
	var ok: bool = MapPrefabCatalog.rotate_object_ref(map_def, selected_obj_ref, delta_deg)
	if ok:
		_mark_dirty()
		_rebuild_objects_and_markers()
		if ui != null:
			var info: Dictionary = MapPrefabCatalog.get_object_info(map_def, selected_obj_ref)
			ui.set_toast("已旋转选中物体至 %.0f°" % float(info.get("yaw_deg", 0.0)))
	return ok

func duplicate_selected_object() -> Dictionary:
	if map_def == null or selected_obj_ref.is_empty():
		return {}
	history.push_snapshot(map_def)
	var new_ref: Dictionary = MapPrefabCatalog.duplicate_object_ref(map_def, selected_obj_ref, Vector2(1.5, 1.5))
	if not new_ref.is_empty():
		selected_obj_ref = new_ref
		_mark_dirty()
		_rebuild_objects_and_markers()
		if ui != null:
			ui.set_toast("已复制物体: %s" % String(new_ref.get("id", "")))
	return new_ref

func update_selected_object(patch: Dictionary) -> bool:
	if map_def == null or selected_obj_ref.is_empty():
		return false
	# Coalesce rapid repeated SpinBox tweaks on the same object & key set within 600ms
	var now_ms: int = Time.get_ticks_msec()
	var keys_arr: Array = patch.keys()
	keys_arr.sort()
	var sig: String = "%s:%d:%s" % [String(selected_obj_ref.get("array", &"")), int(selected_obj_ref.get("index", -1)), str(keys_arr)]
	var should_push: bool = (sig != _last_insp_undo_sig) or ((now_ms - _last_insp_undo_ms) > 600) or patch.has("id") or patch.has("kind") or patch.has("shape")
	if should_push:
		history.push_snapshot(map_def)
	_last_insp_undo_ms = now_ms
	_last_insp_undo_sig = sig
	selected_obj_ref.erase("_last_synced_triggers")
	var ok: bool = MapPrefabCatalog.update_object_fields(map_def, selected_obj_ref, patch)
	if ok:
		var synced_trigs: int = int(selected_obj_ref.get("_last_synced_triggers", 0))
		selected_obj_ref.erase("_last_synced_triggers")
		_mark_dirty()
		_rebuild_objects_and_markers()
		if synced_trigs > 0 and ui != null:
			ui.set_toast("已同步更新 %d 条关联机关触发器的 ID 引用" % synced_trigs)
	return ok

func snap_selected_to_ground() -> bool:
	if map_def == null or selected_obj_ref.is_empty():
		return false
	var ok: bool = update_selected_object({"snap_to_ground": true})
	if ok and ui != null:
		ui.set_toast("已将选中物体重新贴合地形高度")
	return ok

func pair_selected_building_collider() -> bool:
	if map_def == null or selected_obj_ref.get("array", &"") != &"decor_props":
		return false
	var idx: int = int(selected_obj_ref.get("index", -1))
	history.push_snapshot(map_def)
	var cid: StringName = MapPrefabCatalog.ensure_building_collider(map_def, idx)
	if cid == &"":
		if ui != null:
			ui.set_toast("当前造景不支持自动配对碰撞盒（门洞/树木默认畅通）", true)
		return false
	_mark_dirty()
	_rebuild_objects_and_markers()
	play_editor_sfx(&"place")
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("已配对隐形碰撞盒 [%s]（移动/旋转/删除建筑将同步跟随）" % String(cid))
	return true

func delete_selected_object() -> bool:
	if map_def == null or selected_obj_ref.is_empty():
		return false
	history.push_snapshot(map_def)
	var ok: bool = MapPrefabCatalog.remove_object_ref(map_def, selected_obj_ref)
	if ok:
		selected_obj_ref.clear()
		_mark_dirty()
		_rebuild_objects_and_markers()
		if ui != null:
			ui.set_toast("已删除选中物体")
	return ok

func add_trigger_rule(ev_dict: Dictionary, act_dict: Dictionary, extra_opts: Dictionary = {}) -> void:
	if map_def == null:
		return
	history.push_snapshot(map_def)
	var tid := StringName("trig_%02d" % (map_def.map_triggers.size() + 1))
	map_def.map_triggers.append({
		"id": tid,
		"enabled": bool(extra_opts.get("enabled", true)),
		"once": bool(extra_opts.get("once", false)),
		"cooldown_ticks": maxi(0, int(extra_opts.get("cooldown_ticks", 30))),
		"event": ev_dict,
		"conditions": [],
		"actions": [act_dict],
	})
	selected_trigger_idx = map_def.map_triggers.size() - 1
	_mark_dirty()
	_rebuild_trigger_links()
	play_editor_sfx(&"place")
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("已添加触发器: %s" % String(tid))

func update_trigger_rule(idx: int, ev_dict: Dictionary, act_dict: Dictionary, extra_opts: Dictionary = {}) -> bool:
	if map_def == null or idx < 0 or idx >= map_def.map_triggers.size():
		return false
	history.push_snapshot(map_def)
	var old_t: Dictionary = map_def.map_triggers[idx]
	var new_acts: Array = [act_dict]
	var old_acts: Variant = old_t.get("actions", [])
	if old_acts is Array:
		for ai in range(1, (old_acts as Array).size()):
			new_acts.append((old_acts as Array)[ai])
	map_def.map_triggers[idx] = {
		"id": old_t.get("id", StringName("trig_%02d" % (idx + 1))),
		"enabled": bool(extra_opts.get("enabled", old_t.get("enabled", true))),
		"once": bool(extra_opts.get("once", old_t.get("once", false))),
		"cooldown_ticks": maxi(0, int(extra_opts.get("cooldown_ticks", old_t.get("cooldown_ticks", 30)))),
		"event": ev_dict,
		"conditions": old_t.get("conditions", []),
		"actions": new_acts,
	}
	selected_trigger_idx = idx
	_mark_dirty()
	_rebuild_trigger_links()
	play_editor_sfx(&"click")
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("已更新触发器 #%d" % (idx + 1))
	return true

func set_selected_trigger_idx(idx: int) -> void:
	selected_trigger_idx = idx
	_rebuild_trigger_links()

func toggle_trigger_links() -> void:
	show_trigger_links = not show_trigger_links
	_rebuild_trigger_links()
	if ui != null:
		ui.sync_from_editor()

func remove_trigger_rule(idx: int) -> void:
	if map_def == null or idx < 0 or idx >= map_def.map_triggers.size():
		return
	history.push_snapshot(map_def)
	map_def.map_triggers.remove_at(idx)
	if selected_trigger_idx >= map_def.map_triggers.size():
		selected_trigger_idx = map_def.map_triggers.size() - 1
	_mark_dirty()
	_rebuild_trigger_links()
	play_editor_sfx(&"click")
	if ui != null:
		ui.sync_from_editor()

func upsert_rpg_quest(idx: int, quest_dict: Dictionary) -> int:
	if map_def == null:
		return -1
	history.push_snapshot(map_def)
	var out_idx: int = idx
	if idx >= 0 and idx < map_def.rpg_quests.size():
		map_def.rpg_quests[idx] = quest_dict.duplicate(true)
	else:
		map_def.rpg_quests.append(quest_dict.duplicate(true))
		out_idx = map_def.rpg_quests.size() - 1
	_mark_dirty()
	play_editor_sfx(&"place")
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("已保存 RPG 任务：%s" % String(quest_dict.get("title", "")))
	return out_idx

func remove_rpg_quest(idx: int) -> void:
	if map_def == null or idx < 0 or idx >= map_def.rpg_quests.size():
		return
	history.push_snapshot(map_def)
	map_def.rpg_quests.remove_at(idx)
	_mark_dirty()
	play_editor_sfx(&"click")
	if ui != null:
		ui.sync_from_editor()

func upsert_rpg_dialogue(idx: int, dlg_dict: Dictionary) -> int:
	if map_def == null:
		return -1
	history.push_snapshot(map_def)
	var out_idx: int = idx
	if idx >= 0 and idx < map_def.rpg_dialogues.size():
		map_def.rpg_dialogues[idx] = dlg_dict.duplicate(true)
	else:
		map_def.rpg_dialogues.append(dlg_dict.duplicate(true))
		out_idx = map_def.rpg_dialogues.size() - 1
	_mark_dirty()
	play_editor_sfx(&"place")
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("已保存 RPG 对话：%s" % String(dlg_dict.get("id", "")))
	return out_idx

func remove_rpg_dialogue(idx: int) -> void:
	if map_def == null or idx < 0 or idx >= map_def.rpg_dialogues.size():
		return
	history.push_snapshot(map_def)
	map_def.rpg_dialogues.remove_at(idx)
	_mark_dirty()
	play_editor_sfx(&"click")
	if ui != null:
		ui.sync_from_editor()

func upsert_rpg_item(idx: int, item_dict: Dictionary) -> int:
	if map_def == null:
		return -1
	history.push_snapshot(map_def)
	var out_idx: int = idx
	if idx >= 0 and idx < map_def.rpg_items.size():
		map_def.rpg_items[idx] = item_dict.duplicate(true)
	else:
		map_def.rpg_items.append(item_dict.duplicate(true))
		out_idx = map_def.rpg_items.size() - 1
	_mark_dirty()
	play_editor_sfx(&"place")
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("已保存自定义物品：%s" % String(item_dict.get("name", "")))
	return out_idx

func remove_rpg_item(idx: int) -> void:
	if map_def == null or idx < 0 or idx >= map_def.rpg_items.size():
		return
	history.push_snapshot(map_def)
	map_def.rpg_items.remove_at(idx)
	_mark_dirty()
	play_editor_sfx(&"click")
	if ui != null:
		ui.sync_from_editor()

func set_editor_preview_hour(hour_val: float) -> void:
	editor_preview_hour = -1.0 if hour_val < 0.0 else clampf(hour_val, 0.0, 24.0)
	if arena_node != null:
		arena_node.editor_preview_hour = editor_preview_hour
		arena_node.apply_time_of_day(editor_preview_hour)
		arena_node.rebuild_objects_only()
	_rebuild_editor_markers()
	if ui != null:
		ui.sync_from_editor()

func toggle_patrol_pick_mode(force_off: bool = false) -> bool:
	if force_off:
		patrol_pick_mode = false
	else:
		patrol_pick_mode = not patrol_pick_mode
	if patrol_pick_mode and (selected_obj_ref.is_empty() or selected_obj_ref.get("array", &"") != &"rpg_entities"):
		patrol_pick_mode = false
	if ui != null:
		ui.sync_from_editor()
		if patrol_pick_mode:
			ui.set_toast("巡逻点拾取模式：左键点击地面追加巡逻点，Esc 结束")
	return patrol_pick_mode

func add_patrol_waypoint_to_selected(world_pos: Vector2) -> bool:
	if map_def == null or selected_obj_ref.get("array", &"") != &"rpg_entities":
		return false
	var idx: int = int(selected_obj_ref.get("index", -1))
	if idx < 0 or idx >= map_def.rpg_entities.size():
		return false
	history.push_snapshot(map_def)
	var ent: Dictionary = map_def.rpg_entities[idx]
	var wps: Array = (ent.get("patrol_waypoints", []) as Array).duplicate()
	if wps.is_empty():
		wps.append(ent.get("pos", Vector2.ZERO))
	wps.append(world_pos)
	ent["patrol_waypoints"] = wps
	if StringName(String(ent.get("move_mode", "fixed"))) == &"fixed":
		ent["move_mode"] = &"patrol_loop"
	_mark_dirty()
	_rebuild_editor_markers()
	play_editor_sfx(&"place")
	if ui != null:
		ui.sync_from_editor()
		ui.set_toast("已添加巡逻点 #%d (%.1f, %.1f)" % [wps.size(), world_pos.x, world_pos.y])
	return true

func pop_patrol_waypoint_from_selected() -> bool:
	if map_def == null or selected_obj_ref.get("array", &"") != &"rpg_entities":
		return false
	var idx: int = int(selected_obj_ref.get("index", -1))
	if idx < 0 or idx >= map_def.rpg_entities.size():
		return false
	var ent: Dictionary = map_def.rpg_entities[idx]
	var wps: Array = (ent.get("patrol_waypoints", []) as Array).duplicate()
	if wps.is_empty():
		return false
	history.push_snapshot(map_def)
	wps.pop_back()
	ent["patrol_waypoints"] = wps
	_mark_dirty()
	_rebuild_editor_markers()
	play_editor_sfx(&"click")
	if ui != null:
		ui.sync_from_editor()
	return true

func clear_patrol_waypoints_on_selected() -> bool:
	if map_def == null or selected_obj_ref.get("array", &"") != &"rpg_entities":
		return false
	var idx: int = int(selected_obj_ref.get("index", -1))
	if idx < 0 or idx >= map_def.rpg_entities.size():
		return false
	history.push_snapshot(map_def)
	var ent: Dictionary = map_def.rpg_entities[idx]
	ent["patrol_waypoints"] = []
	ent["move_mode"] = &"fixed"
	patrol_pick_mode = false
	_mark_dirty()
	_rebuild_editor_markers()
	play_editor_sfx(&"click")
	if ui != null:
		ui.sync_from_editor()
	return true

func request_exit() -> void:
	MapDefinition.reload_map_catalog()
	if exit_editor_requested.get_connections().size() > 0:
		exit_editor_requested.emit(_last_saved_map_id)
	elif get_tree() != null:
		get_tree().quit()

func request_exit_checked() -> void:
	if is_dirty and ui != null:
		ui.ask_unsaved_confirm(&"exit")
		return
	request_exit()

# ==============================================================================
# 3D REBUILD, VISUAL MARKERS, SELECTION HIGHLIGHT & GHOST PREVIEW
# ==============================================================================

func _clear_node_children(parent: Node) -> void:
	if parent == null:
		return
	for ch in parent.get_children():
		parent.remove_child(ch)
		ch.free()

func _rebuild_all() -> void:
	if map_def == null:
		return
	arena_geom.load_from_map(map_def)
	if arena_node != null:
		arena_node.set_editor_fog_enabled(editor_fog_on)
		arena_node.set_map_definition(map_def)
		arena_node.set_slope_heatmap_alpha(0.62 if slope_heatmap_on else 0.0)
		arena_node.update_editor_fog_for_altitude(_cam_distance)
	_update_symmetry_axis_scale()
	_rebuild_grid_overlay()
	_rebuild_editor_markers()
	_rebuild_trigger_links()
	_update_selection_highlight()
	if show_reachability_overlay:
		last_validation = MapValidator.validate(map_def)
		_rebuild_reachability_overlay()
	if ui != null:
		ui.sync_from_editor()

## Fast decoupled rebuild when editing objects/prefabs without touching terrain chunks (< 1ms on 1024m+ maps).
func _rebuild_objects_and_markers() -> void:
	if map_def == null:
		return
	arena_geom.load_from_map(map_def)
	if arena_node != null:
		arena_node.rebuild_objects_only()
	_rebuild_editor_markers()
	_rebuild_trigger_links()
	_update_selection_highlight()
	if ui != null:
		ui.sync_from_editor()

func _update_symmetry_axis_scale() -> void:
	if _symmetry_axis_node == null or map_def == null:
		return
	var hs: Vector2 = map_def.get_effective_half_size()
	var ch: Array[Node] = _symmetry_axis_node.get_children()
	if ch.size() >= 2:
		var bar_x: MeshInstance3D = ch[0] as MeshInstance3D
		var bar_z: MeshInstance3D = ch[1] as MeshInstance3D
		if bar_x != null and bar_x.mesh is BoxMesh:
			(bar_x.mesh as BoxMesh).size = Vector3(hs.x * 2.0, 0.05, maxf(0.08, hs.x * 0.002))
		if bar_z != null and bar_z.mesh is BoxMesh:
			(bar_z.mesh as BoxMesh).size = Vector3(maxf(0.08, hs.y * 0.002), 0.05, hs.y * 2.0)

func _rebuild_trigger_links() -> void:
	_clear_node_children(_trigger_link_root)
	if not show_trigger_links or map_def == null or _trigger_link_root == null:
		return
	var zone_pos: Dictionary = {}
	for tz: Dictionary in map_def.trigger_zones:
		zone_pos[StringName(String(tz.get("id", "")))] = tz.get("center", Vector2.ZERO)
	var obs_pos: Dictionary = {}
	for obs: Dictionary in map_def.obstacles:
		obs_pos[StringName(String(obs.get("id", "")))] = obs.get("center", Vector2.ZERO)
	for bw: Dictionary in map_def.breakable_walls:
		obs_pos[StringName(String(bw.get("id", "")))] = bw.get("center", Vector2.ZERO)

	for i in range(map_def.map_triggers.size()):
		var t: Dictionary = map_def.map_triggers[i]
		var ev: Dictionary = t.get("event", {})
		var ev_z: StringName = StringName(String(ev.get("zone_id", "")))
		var ev_o: StringName = StringName(String(ev.get("obstacle_id", "")))
		var src_2d: Vector2 = zone_pos.get(ev_z, obs_pos.get(ev_o, map_def.altar_center))
		var acts: Array = t.get("actions", [])
		var is_sel: bool = (i == selected_trigger_idx)
		var col: Color = Color(1.0, 0.86, 0.28, 0.95) if is_sel else Color(0.88, 0.66, 0.26, 0.45)

		for act_v: Variant in acts:
			if not (act_v is Dictionary):
				continue
			var act: Dictionary = act_v as Dictionary
			var atype: StringName = StringName(String(act.get("type", "")))
			var dst_2d: Vector2 = src_2d
			var has_dst: bool = false
			if atype == &"set_obstacle_active":
				var oid: StringName = StringName(String(act.get("obstacle_id", "")))
				if obs_pos.has(oid):
					dst_2d = obs_pos[oid]
					has_dst = true
			elif atype == &"hazard_strike" or atype == &"teleport_actor":
				var tzid: StringName = StringName(String(act.get("zone_id", act.get("target_zone_id", ""))))
				if zone_pos.has(tzid):
					dst_2d = zone_pos[tzid]
					has_dst = true
			if not has_dst or src_2d.distance_to(dst_2d) < 0.25:
				continue
			_add_trigger_arc_visual(src_2d, dst_2d, col, is_sel)

	# RPG puzzle_target / quest_object -> linked_obstacle_id 3D arcs
	var sel_rpg_idx: int = int(selected_obj_ref.get("index", -1)) if selected_obj_ref.get("array", &"") == &"rpg_entities" else -1
	for ri in range(map_def.rpg_entities.size()):
		var rent: Dictionary = map_def.rpg_entities[ri]
		var l_obs: StringName = StringName(String(rent.get("linked_obstacle_id", "")))
		if l_obs == &"" or not obs_pos.has(l_obs):
			continue
		var rsrc: Vector2 = rent.get("pos", Vector2.ZERO) as Vector2
		var rdst: Vector2 = obs_pos[l_obs] as Vector2
		if rsrc.distance_to(rdst) < 0.25:
			continue
		var rsel: bool = (ri == sel_rpg_idx)
		var rcol: Color = Color(0.98, 0.62, 0.24, 0.95) if rsel else Color(0.96, 0.56, 0.22, 0.52)
		_add_trigger_arc_visual(rsrc, rdst, rcol, rsel)

func _add_trigger_arc_visual(src_2d: Vector2, dst_2d: Vector2, col: Color, highlighted: bool) -> void:
	var y0: float = arena_geom.get_ground_height(src_2d) + 0.85
	var y1: float = arena_geom.get_ground_height(dst_2d) + 0.85
	var p0 := Vector3(src_2d.x, y0, src_2d.y)
	var p1 := Vector3(dst_2d.x, y1, dst_2d.y)
	var arc_h: float = clampf(src_2d.distance_to(dst_2d) * 0.22, 1.0, 3.6)
	var mid := (p0 + p1) * 0.5 + Vector3(0.0, arc_h, 0.0)

	var im := ImmediateMesh.new()
	var mat := _make_unshaded_mat(col, 1.35 if highlighted else 0.75, true)
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, mat)
	const SEGS: int = 16
	for s in range(SEGS + 1):
		var u: float = float(s) / float(SEGS)
		var q0: Vector3 = p0.lerp(mid, u)
		var q1: Vector3 = mid.lerp(p1, u)
		im.surface_add_vertex(q0.lerp(q1, u))
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trigger_link_root.add_child(mi)

	# Arrow head at destination
	var cone_mi := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.24 if highlighted else 0.16
	cone.height = 0.55 if highlighted else 0.40
	cone_mi.mesh = cone
	cone_mi.material_override = mat
	cone_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tangent: Vector3 = (p1 - mid).normalized()
	var cone_pos: Vector3 = p1 - tangent * 0.25
	if tangent.length_squared() > 0.001:
		var up_ref := Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		cone_mi.look_at_from_position(cone_pos, p1 + tangent, up_ref)
		cone_mi.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	else:
		cone_mi.position = cone_pos
	_trigger_link_root.add_child(cone_mi)

func _rebuild_grid_overlay() -> void:
	_clear_node_children(_grid_overlay_root)
	if map_def == null or _grid_overlay_root == null:
		return
	_grid_overlay_root.visible = show_grid_overlay
	var hs: Vector2 = map_def.get_effective_half_size()
	var max_hs: float = maxf(hs.x, hs.y)
	# Adaptive grid spacing so 1024m+ maps show crisp chunk-aligned lines without white-out
	var step: float = 2.0
	if max_hs > 512.0:
		step = 64.0
	elif max_hs > 256.0:
		step = 32.0
	elif max_hs > 64.0:
		step = 16.0
	var gy_off: float = 0.05
	var im := ImmediateMesh.new()
	var mat := _make_unshaded_mat(Color(0.84, 0.78, 0.62, 0.20), 0.35, true)
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var x: float = -floorf(hs.x / step) * step
	while x <= hs.x + 0.01:
		im.surface_add_vertex(Vector3(x, gy_off, -hs.y))
		im.surface_add_vertex(Vector3(x, gy_off, hs.y))
		x += step
	var z: float = -floorf(hs.y / step) * step
	while z <= hs.y + 0.01:
		im.surface_add_vertex(Vector3(-hs.x, gy_off, z))
		im.surface_add_vertex(Vector3(hs.x, gy_off, z))
		z += step
	# Outer boundary outline
	im.surface_add_vertex(Vector3(-hs.x, gy_off + 0.02, -hs.y)); im.surface_add_vertex(Vector3(hs.x, gy_off + 0.02, -hs.y))
	im.surface_add_vertex(Vector3(hs.x, gy_off + 0.02, -hs.y)); im.surface_add_vertex(Vector3(hs.x, gy_off + 0.02, hs.y))
	im.surface_add_vertex(Vector3(hs.x, gy_off + 0.02, hs.y)); im.surface_add_vertex(Vector3(-hs.x, gy_off + 0.02, hs.y))
	im.surface_add_vertex(Vector3(-hs.x, gy_off + 0.02, hs.y)); im.surface_add_vertex(Vector3(-hs.x, gy_off + 0.02, -hs.y))
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grid_overlay_root.add_child(mi)

func _rebuild_reachability_overlay() -> void:
	_clear_node_children(_reach_overlay_root)
	if not show_reachability_overlay or last_validation.is_empty():
		return
	var pts: Array = last_validation.get("unreachable_points", [])
	if pts.is_empty():
		return
	var cell_sz: float = float(last_validation.get("nav_cell_size", 0.75)) * 0.85
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(cell_sz, 0.09, cell_sz)
	mm.mesh = bm
	mm.instance_count = pts.size()
	for i in range(pts.size()):
		var p: Vector2 = pts[i]
		var gy: float = arena_geom.get_ground_height(p)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, gy + 0.10, p.y)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _make_unshaded_mat(Color(0.96, 0.22, 0.18, 0.56), 0.9, true)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reach_overlay_root.add_child(mmi)

func _rebuild_editor_markers() -> void:
	_clear_node_children(_overlay_root)
	if map_def == null or _overlay_root == null:
		return

	# Spawn A / B markers
	_add_marker_pillar(map_def.spawn_a, Color(0.95, 0.28, 0.24, 0.92), 0.48, 1.8, "出生点 A")
	_add_marker_pillar(map_def.spawn_b, Color(0.26, 0.78, 0.98, 0.92), 0.48, 1.8, "出生点 B")
	_add_world_label(map_def.altar_center, 1.2, "中央祭坛", Color(0.96, 0.84, 0.46))

	# Item anchors
	for i in range(map_def.item_spawn_points.size()):
		var item_d: Dictionary = map_def.item_spawn_points[i]
		_add_marker_pillar(item_d.get("pos", Vector2.ZERO), Color(0.78, 0.50, 0.98, 0.85), 0.30, 1.1, "降符 %d" % (i + 1))

	# FFA spawn anchors
	for fi in range(map_def.ffa_spawn_points.size()):
		_add_marker_pillar(map_def.ffa_spawn_points[fi], Color(0.96, 0.52, 0.30, 0.88), 0.36, 1.45, "混战 %d" % (fi + 1))

	# AI patrol points
	for pi in range(map_def.patrol_points.size()):
		_add_marker_pillar(map_def.patrol_points[pi], Color(0.36, 0.90, 0.78, 0.82), 0.26, 1.15, "巡逻 %d" % (pi + 1))

	# Ambient micro-trigger labels
	for amb: Dictionary in map_def.ambient_triggers:
		var ac: Vector2 = amb.get("center", Vector2.ZERO)
		var ak: String = String(amb.get("kind", "ambient"))
		var albl: String = "风铃" if ak == "wind_chime" else ("水洼" if ak == "shallow_puddle" else ("枯叶" if ak == "dry_leaves" else "流萤"))
		_add_world_label(ac, 1.35, "%s (%s)" % [albl, String(amb.get("id", ""))], Color(0.78, 0.94, 0.72))

	# Snow-rock grip island labels
	for gz: Dictionary in map_def.grip_zones:
		var gc: Vector2 = gz.get("center", Vector2.ZERO)
		_add_world_label(gc, 0.95, "防滑岛 (%s)" % String(gz.get("id", "grip")), Color(0.72, 0.88, 0.98))

	# Named obstacle labels (gates / reflective walls / pillars)
	for obs: Dictionary in map_def.obstacles:
		var oid: String = String(obs.get("id", ""))
		if oid.begins_with("gate_") or not bool(obs.get("active", true)):
			var c_o: Vector2 = obs.get("center", Vector2.ZERO)
			var h_o: float = float(obs.get("height", 2.4))
			var state_tag: String = "" if bool(obs.get("active", true)) else " [关]"
			_add_world_label(c_o, h_o + 0.55, "%s%s" % [oid, state_tag], Color(0.96, 0.72, 0.32))

	# Trigger zone translucent volumes + ID labels
	for tz: Dictionary in map_def.trigger_zones:
		var c: Vector2 = tz.get("center", Vector2.ZERO)
		var y0: float = arena_geom.get_ground_height(c)
		var mi := MeshInstance3D.new()
		if StringName(String(tz.get("shape", "box"))) == &"circle":
			var cyl := CylinderMesh.new()
			var r: float = float(tz.get("radius", 1.7))
			cyl.top_radius = r
			cyl.bottom_radius = r
			cyl.height = 0.55
			mi.mesh = cyl
		else:
			var bm := BoxMesh.new()
			var sz: Vector2 = tz.get("size", Vector2(3.4, 3.4))
			bm.size = Vector3(sz.x, 0.55, sz.y)
			mi.mesh = bm
		mi.position = Vector3(c.x, y0 + 0.30, c.y)
		mi.material_override = _make_unshaded_mat(Color(0.96, 0.78, 0.20, 0.30), 0.7, true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_overlay_root.add_child(mi)
		_add_world_label(c, 1.15, String(tz.get("id", "zone")), Color(0.98, 0.84, 0.32))

	# RPG adventure entity 3D labels, radius gizmos & terrain-conforming patrol lines
	var sel_rpg_ent_idx: int = int(selected_obj_ref.get("index", -1)) if selected_obj_ref.get("array", &"") == &"rpg_entities" else -1
	for ri in range(map_def.rpg_entities.size()):
		var rent: Dictionary = map_def.rpg_entities[ri]
		var rpos: Vector2 = rent.get("pos", Vector2.ZERO) as Vector2
		var rtype: StringName = StringName(String(rent.get("entity_type", "npc")))
		var rname: String = String(rent.get("display_name", String(rent.get("id", ""))))
		var rcol: Color = Color(0.36, 0.88, 0.72)
		var prefix: String = "NPC"
		if rtype == &"enemy_spawner":
			rcol = Color(0.96, 0.36, 0.28)
			prefix = "敌"
		elif rtype == &"collectible":
			rcol = Color(0.46, 0.94, 0.58)
			prefix = "采"
		elif rtype == &"quest_object":
			rcol = Color(0.98, 0.84, 0.38)
			prefix = "任"
		elif rtype == &"checkpoint":
			rcol = Color(0.98, 0.84, 0.36)
			prefix = "龛"
		elif rtype == &"puzzle_target":
			rcol = Color(0.96, 0.58, 0.22)
			prefix = "靶"
		var sched_hidden: bool = false
		if editor_preview_hour >= 0.0 and bool(rent.get("schedule_enabled", false)):
			var sh: float = float(rent.get("schedule_start_hour", 6.0))
			var eh: float = float(rent.get("schedule_end_hour", 20.0))
			sched_hidden = not AdventureDirector.is_hour_in_schedule(editor_preview_hour, sh, eh)
		var lbl_txt: String = "[%s] %s" % [prefix, rname]
		if sched_hidden:
			rcol = Color(0.45, 0.45, 0.48, 0.72)
			lbl_txt += " [时段隐藏]"
		_add_world_label(rpos, 2.05 if (rtype == &"npc" or rtype == &"enemy_spawner") else 1.45, lbl_txt, rcol)

		# Selected entity 3D radius gizmos (aggro / interact / target radius)
		if ri == sel_rpg_ent_idx:
			if rtype == &"enemy_spawner":
				var agg_r: float = float(rent.get("aggro_radius", 11.0))
				if agg_r > 0.3:
					_add_terrain_ring_gizmo(rpos, agg_r, Color(0.96, 0.30, 0.26, 0.72))
			elif rtype == &"puzzle_target":
				var trad: float = float(rent.get("target_radius", 0.95))
				_add_terrain_ring_gizmo(rpos, trad, Color(0.98, 0.72, 0.24, 0.85))
			elif rtype in [&"npc", &"collectible", &"quest_object", &"checkpoint"]:
				_add_terrain_ring_gizmo(rpos, AdventureDirector.INTERACT_RANGE, Color(0.38, 0.90, 0.80, 0.65))

		# Draw 3D patrol waypoint markers & terrain-conforming path segments
		var wps_raw: Array = rent.get("patrol_waypoints", [])
		if wps_raw.size() >= 2 and (rtype == &"npc" or rtype == &"enemy_spawner"):
			var pcol: Color = Color(0.36, 0.90, 0.76, 0.85) if rtype == &"npc" else Color(0.96, 0.44, 0.34, 0.85)
			if ri == sel_rpg_ent_idx:
				pcol = Color(0.98, 0.86, 0.42, 0.95)
			for wi in range(wps_raw.size()):
				if not (wps_raw[wi] is Vector2):
					continue
				var wp2: Vector2 = wps_raw[wi] as Vector2
				_add_marker_pillar(wp2, pcol, 0.20 if ri == sel_rpg_ent_idx else 0.16, 0.62 if ri == sel_rpg_ent_idx else 0.55)
				_add_world_label(wp2, 0.88, "%s·%d" % [prefix, wi + 1], pcol)
				if wi + 1 < wps_raw.size() and wps_raw[wi + 1] is Vector2:
					_add_patrol_segment(wp2, wps_raw[wi + 1] as Vector2, pcol)
			if StringName(String(rent.get("move_mode", "patrol_loop"))) == &"patrol_loop" and wps_raw[0] is Vector2 and wps_raw[wps_raw.size() - 1] is Vector2:
				_add_patrol_segment(wps_raw[wps_raw.size() - 1] as Vector2, wps_raw[0] as Vector2, pcol)

	# RPG named region boxes + terrain-conforming perimeter edges + labels
	var sel_reg_idx: int = int(selected_obj_ref.get("index", -1)) if selected_obj_ref.get("array", &"") == &"rpg_regions" else -1
	for rgi in range(map_def.rpg_regions.size()):
		var reg: Dictionary = map_def.rpg_regions[rgi]
		var rc: Vector2 = reg.get("center", Vector2.ZERO) as Vector2
		var rsz: Vector2 = reg.get("size", Vector2(18.0, 14.0)) as Vector2
		var hx: float = rsz.x * 0.5
		var hz: float = rsz.y * 0.5
		var reg_col: Color = Color(0.98, 0.84, 0.40, 0.85) if rgi == sel_reg_idx else Color(0.45, 0.78, 0.98, 0.62)
		var c0 := Vector2(rc.x - hx, rc.y - hz)
		var c1 := Vector2(rc.x + hx, rc.y - hz)
		var c2 := Vector2(rc.x + hx, rc.y + hz)
		var c3 := Vector2(rc.x - hx, rc.y + hz)
		_add_patrol_segment(c0, c1, reg_col)
		_add_patrol_segment(c1, c2, reg_col)
		_add_patrol_segment(c2, c3, reg_col)
		_add_patrol_segment(c3, c0, reg_col)
		_add_world_label(rc, 2.35, "[域] %s" % String(reg.get("name", "")), reg_col)

func _add_terrain_ring_gizmo(center: Vector2, radius: float, col: Color) -> void:
	var segs: int = clampi(int(roundf(radius * 4.0)), 20, 48)
	var prev_pt: Vector2 = center + Vector2(radius, 0.0)
	for si in range(1, segs + 1):
		var ang: float = TAU * float(si) / float(segs)
		var cur_pt: Vector2 = center + Vector2(cos(ang) * radius, sin(ang) * radius)
		_add_patrol_segment(prev_pt, cur_pt, col, 0.07)
		prev_pt = cur_pt

func _add_patrol_segment(a: Vector2, b: Vector2, col: Color, width: float = 0.08) -> void:
	var total_dist: float = a.distance_to(b)
	if total_dist < 0.05:
		return
	var steps: int = clampi(int(ceilf(total_dist / 3.0)), 1, 24)
	var mat := _make_unshaded_mat(col, 0.85, true)
	for si in range(steps):
		var t0: float = float(si) / float(steps)
		var t1: float = float(si + 1) / float(steps)
		var p0_2d: Vector2 = a.lerp(b, t0)
		var p1_2d: Vector2 = a.lerp(b, t1)
		var y0: float = arena_geom.get_ground_height(p0_2d) + 0.24
		var y1: float = arena_geom.get_ground_height(p1_2d) + 0.24
		var p0 := Vector3(p0_2d.x, y0, p0_2d.y)
		var p1 := Vector3(p1_2d.x, y1, p1_2d.y)
		var delta: Vector3 = p1 - p0
		var seg_len: float = delta.length()
		if seg_len < 0.02:
			continue
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width, 0.06, seg_len)
		seg.mesh = bm
		seg.position = (p0 + p1) * 0.5
		if Vector3(delta.x, 0.0, delta.z).length_squared() > 0.0001:
			seg.look_at_from_position(seg.position, p1, Vector3.UP)
		seg.material_override = mat
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_overlay_root.add_child(seg)

func _add_marker_pillar(pos_2d: Vector2, col: Color, radius: float, height: float, label_text: String = "") -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	mi.mesh = cyl
	var gy: float = arena_geom.get_ground_height(pos_2d)
	mi.position = Vector3(pos_2d.x, gy + height * 0.5, pos_2d.y)
	mi.material_override = _make_unshaded_mat(col, 0.75, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_overlay_root.add_child(mi)
	if not label_text.is_empty():
		_add_world_label(pos_2d, height + 0.5, label_text, col)

func _add_world_label(pos_2d: Vector2, y_offset: float, text: String, col: Color) -> void:
	if not show_world_labels or _overlay_root == null:
		return
	var lbl := Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 38
	lbl.pixel_size = 0.011
	lbl.modulate = Color(col.r, col.g, col.b, 0.96)
	lbl.outline_modulate = Color(0.04, 0.05, 0.07, 0.95)
	lbl.outline_size = 8
	var gy: float = arena_geom.get_ground_height(pos_2d)
	lbl.position = Vector3(pos_2d.x, gy + y_offset, pos_2d.y)
	_overlay_root.add_child(lbl)

func _update_selection_highlight() -> void:
	if _sel_highlight_root == null:
		return
	if map_def == null or selected_obj_ref.is_empty():
		_sel_highlight_root.visible = false
		return
	var info: Dictionary = MapPrefabCatalog.get_object_info(map_def, selected_obj_ref)
	if info.is_empty():
		_sel_highlight_root.visible = false
		return
	var pos_2d: Vector2 = info.get("pos", Vector2.ZERO)
	var sz: Vector2 = info.get("size", Vector2(1.4, 1.4))
	var h: float = maxf(0.5, float(info.get("height", 2.0)))
	var yaw_d: float = float(info.get("yaw_deg", 0.0))
	var gy: float = arena_geom.get_ground_height(pos_2d)
	_sel_highlight_root.visible = true
	_sel_highlight_root.position = Vector3(pos_2d.x, gy, pos_2d.y)
	var bm := _sel_box.mesh as BoxMesh
	if bm != null:
		bm.size = Vector3(sz.x + 0.24, h + 0.20, sz.y + 0.24)
	_sel_box.position = Vector3(0.0, h * 0.5 + 0.08, 0.0)
	_sel_box.rotation.y = -deg_to_rad(yaw_d)
	var rr: float = maxf(sz.x, sz.y) * 0.58 + 0.25
	_sel_ring.scale = Vector3(rr, 1.0, rr)
	_sel_ring.position = Vector3(0.0, 0.10, 0.0)

func _hide_all_placement_ghosts() -> void:
	if _ghost_root != null:
		_ghost_root.visible = false
	for gm: Dictionary in _mirror_ghosts:
		var mr: Node3D = gm.get("root", null) as Node3D
		if mr != null:
			mr.visible = false

func _rebuild_ghost_models_if_needed(p: Dictionary, mirror_xforms: Array[Dictionary], eff_yaw: float, sc_xz: float, sc_y: float, vseed: int) -> void:
	if _ghost_model_holder == null or map_def == null:
		return
	var theme_s: String = String(map_def.theme_id)
	var sym_s: String = String(get_effective_symmetry_mode())
	var m_sig: String = ""
	for mx: Dictionary in mirror_xforms:
		m_sig += ",%.1f" % float(mx["yaw_deg"])
	var key: String = "%s|%.1f|%.2f|%.2f|%d|%s|%s|%s" % [String(active_prefab_id), eff_yaw, sc_xz, sc_y, vseed, theme_s, sym_s, m_sig]
	if key == _ghost_cache_key:
		return
	_ghost_cache_key = key
	_ghost_last_invalid = false
	_clear_node_children(_ghost_model_holder)
	var main_preview: Node3D = ArenaBuilder.build_prefab_preview_node(active_prefab_id, eff_yaw, map_def.theme_id, false, Vector2.ZERO, sc_xz, sc_y, vseed)
	_ghost_model_holder.add_child(main_preview)
	for mi in range(_mirror_ghosts.size()):
		var gm: Dictionary = _mirror_ghosts[mi]
		var mh: Node3D = gm.get("model_holder", null) as Node3D
		if mh == null:
			continue
		_clear_node_children(mh)
		if mi < mirror_xforms.size():
			var mx: Dictionary = mirror_xforms[mi]
			var m_prev: Node3D = ArenaBuilder.build_prefab_preview_node(
				active_prefab_id,
				float(mx["yaw_deg"]),
				map_def.theme_id,
				true,
				mx["dir"] as Vector2,
				sc_xz,
				sc_y,
				(vseed + (mi + 1) * 7919) if vseed != 0 else 0
			)
			mh.add_child(m_prev)

func _update_placement_ghost(world_pos: Vector2, valid_cursor: bool) -> void:
	if _ghost_root == null:
		return
	if not valid_cursor or tool_mode != &"place" or scatter_enabled or map_def == null:
		_hide_all_placement_ghosts()
		return
	var p: Dictionary = MapPrefabCatalog.get_prefab_by_id(active_prefab_id)
	if p.is_empty():
		_hide_all_placement_ghosts()
		return
	var snap_on: bool = not Input.is_key_pressed(KEY_ALT)
	var pos_2d: Vector2 = snap_world_pos(world_pos, snap_on)
	var eff_yaw: float = get_effective_placement_yaw_deg()
	var sc_xz: float = _pending_scale_xz if (random_scale_enabled and is_active_prefab_scalable()) else 1.0
	var sc_y: float = _pending_scale_y if (random_scale_enabled and is_active_prefab_scalable()) else 1.0
	var vseed: int = _pending_seed if random_seed_enabled else 0
	var raw_sz: Vector2 = p.get("size", Vector2(1.6, 1.6)) * sc_xz
	var h: float = maxf(0.45, float(p.get("height", p.get("high_height", 1.4))) * sc_y)
	var hs: Vector2 = map_def.get_effective_half_size()
	var in_bounds: bool = absf(pos_2d.x) <= hs.x - 0.3 and absf(pos_2d.y) <= hs.y - 0.3
	_ghost_mat.albedo_color = Color(0.35, 0.92, 0.56, 0.28) if in_bounds else Color(0.96, 0.25, 0.22, 0.52)
	_ghost_mat.emission = Color(0.35, 0.92, 0.56) if in_bounds else Color(0.96, 0.25, 0.22)

	var can_mirror: bool = (active_prefab_id != &"spawn_a" and active_prefab_id != &"spawn_b" and active_prefab_id != &"altar_anchor")
	var mirror_xforms: Array[Dictionary] = get_symmetry_mirror_transforms_deg(pos_2d, eff_yaw) if can_mirror else ([] as Array[Dictionary])
	_rebuild_ghost_models_if_needed(p, mirror_xforms, eff_yaw, sc_xz, sc_y, vseed)

	var is_invalid: bool = not in_bounds
	if is_invalid != _ghost_last_invalid:
		_ghost_last_invalid = is_invalid
		ArenaBuilder.set_preview_invalid_tint(_ghost_model_holder, is_invalid, _ghost_invalid_mat)

	_apply_ghost_transform(_ghost_root, _ghost_body, _ghost_cyl, _ghost_arrow, pos_2d, raw_sz, h, eff_yaw, p, sc_xz)
	_ghost_root.visible = true

	for mi in range(_mirror_ghosts.size()):
		var gm: Dictionary = _mirror_ghosts[mi]
		var mr: Node3D = gm["root"] as Node3D
		if mi < mirror_xforms.size():
			var mx: Dictionary = mirror_xforms[mi]
			_apply_ghost_transform(mr, gm["body"] as MeshInstance3D, gm["cyl"] as MeshInstance3D, gm["arrow"] as MeshInstance3D, mx["pos"] as Vector2, raw_sz, h, float(mx["yaw_deg"]), p, sc_xz)
			mr.visible = true
		else:
			mr.visible = false

func _apply_ghost_transform(
	root: Node3D,
	body: MeshInstance3D,
	cyl: MeshInstance3D,
	arrow: MeshInstance3D,
	pos_2d: Vector2,
	sz: Vector2,
	h: float,
	yaw_deg: float,
	p: Dictionary,
	sc_xz: float = 1.0
) -> void:
	var gy: float = arena_geom.get_ground_height(pos_2d)
	root.position = Vector3(pos_2d.x, gy, pos_2d.y)
	# Thin ground footprint pad beneath the real 3D preview mesh so exact bounds stay crisp without obstructing the model
	var is_circle: bool = (StringName(String(p.get("shape", "box"))) == &"circle")
	body.visible = not is_circle
	if cyl != null:
		cyl.visible = is_circle
	if is_circle and cyl != null:
		var rad: float = maxf(0.45, float(p.get("radius", maxf(sz.x, sz.y) * 0.5)) * sc_xz)
		cyl.scale = Vector3(rad, 0.04, rad)
		cyl.position = Vector3(0.0, 0.025, 0.0)
	else:
		var bm := body.mesh as BoxMesh
		if bm != null:
			bm.size = Vector3(sz.x, 0.04, sz.y)
		body.position = Vector3(0.0, 0.025, 0.0)
		body.rotation.y = -deg_to_rad(yaw_deg)
	var show_dir: bool = (p.get("target_array", &"") == &"ramps" or (not is_circle and absf(sz.x - sz.y) > 0.35))
	arrow.visible = show_dir
	if show_dir:
		var d2: Vector2 = Vector2(0.0, -1.0).rotated(deg_to_rad(yaw_deg))
		arrow.position = Vector3(d2.x * (maxf(sz.x, sz.y) * 0.5 + 0.55), h * 0.5 + 0.1, d2.y * (maxf(sz.x, sz.y) * 0.5 + 0.55))
		arrow.rotation = Vector3(PI * 0.5, atan2(d2.x, d2.y), 0.0)

func _update_ramp_preview(end_pt: Vector2) -> void:
	if _ramp_preview_root == null or _ramp_bar == null:
		return
	var seg: Vector2 = end_pt - _ramp_start_2d
	var seg_len: float = seg.length()
	if seg_len < 0.25:
		_ramp_preview_root.visible = false
		return
	var mid: Vector2 = (_ramp_start_2d + end_pt) * 0.5
	var y0: float = arena_geom.get_ground_height(_ramp_start_2d)
	var y1: float = arena_geom.get_ground_height(end_pt)
	var raw_slope_deg: float = rad_to_deg(atan2(absf(y1 - y0), seg_len))
	var max_deg: float = map_def.terrain.max_walkable_slope_deg if (map_def != null and map_def.terrain != null) else 35.0
	var clamped: bool = false
	var eff_y1: float = y1
	if ramp_clamp_slope and map_def != null and map_def.terrain != null:
		var max_dh: float = tan(map_def.terrain.get_max_walkable_slope_rad() * 0.92) * seg_len
		if absf(y1 - y0) > max_dh + 0.001:
			eff_y1 = clampf(y1, y0 - max_dh, y0 + max_dh)
			clamped = true
	var eff_slope_deg: float = rad_to_deg(atan2(absf(eff_y1 - y0), seg_len))
	var width: float = maxf(1.2, brush_radius * 1.4)
	_ramp_preview_root.visible = true
	_ramp_preview_root.position = Vector3(mid.x, (y0 + eff_y1) * 0.5 + 0.14, mid.y)
	var yaw: float = atan2(seg.x, seg.y)
	var pitch: float = -atan2(eff_y1 - y0, seg_len)
	_ramp_preview_root.rotation = Vector3(pitch, yaw, 0.0)
	_ramp_bar.scale = Vector3(width, 1.0, seg_len)
	if _ramp_bar_mat != null:
		var bar_col: Color
		if raw_slope_deg > max_deg:
			bar_col = Color(0.98, 0.62, 0.18, 0.64) if clamped else Color(0.95, 0.24, 0.20, 0.68)
		elif raw_slope_deg > max_deg * 0.75:
			bar_col = Color(0.96, 0.80, 0.24, 0.60)
		else:
			bar_col = Color(0.28, 0.88, 0.48, 0.58)
		_ramp_bar_mat.albedo_color = bar_col
		_ramp_bar_mat.emission = Color(bar_col.r, bar_col.g, bar_col.b, 1.0)
	if ui != null:
		var tag: String = "已自动限坡 %.1f°" % eff_slope_deg if clamped else ("可通行" if raw_slope_deg <= max_deg else "超坡不可走")
		ui.set_ramp_status(seg_len, width, raw_slope_deg, tag, raw_slope_deg <= max_deg or clamped)

# ==============================================================================
# INPUT & REAL-TIME FRAME LOOP
# ==============================================================================

func _process(delta: float) -> void:
	if map_def == null:
		return

	# Smooth focus camera tween
	if _cam_focus_tweening:
		_cam_focus = _cam_focus.lerp(_cam_target_focus, clampf(delta * 8.0, 0.0, 1.0))
		if _cam_focus.distance_to(_cam_target_focus) < 0.08:
			_cam_focus = _cam_target_focus
			_cam_focus_tweening = false
		_update_camera_transform()

	# Validation focus ping animation
	if _focus_ping_timer > 0.0 and _focus_ping_ring != null:
		_focus_ping_timer -= delta
		var pulse: float = 1.2 + sin(_focus_ping_timer * 10.0) * 0.35
		_focus_ping_ring.scale = Vector3(pulse, 1.0, pulse)
		if _focus_ping_timer <= 0.0:
			_focus_ping_ring.visible = false

	# WASD camera panning relative to yaw (hold Shift for 3x fast fly across 1024m+ worlds)
	var pan := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): pan.y -= 1.0
	if Input.is_key_pressed(KEY_S): pan.y += 1.0
	if Input.is_key_pressed(KEY_A): pan.x -= 1.0
	if Input.is_key_pressed(KEY_D): pan.x += 1.0
	if pan.length_squared() > 0.01 and not _is_text_input_focused():
		_cam_focus_tweening = false
		pan = pan.normalized()
		var fwd := Vector3(-sin(_cam_yaw), 0.0, -cos(_cam_yaw))
		var right := Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw))
		var boost: float = 3.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0
		var speed: float = maxf(10.0, _cam_distance * 0.72) * boost
		_cam_focus += (right * pan.x - fwd * pan.y) * speed * delta
		_update_camera_transform()

	# Update streaming LOD terrain chunks around camera focus (budgeted per frame)
	if arena_node != null:
		arena_node.update_terrain_streaming(Vector2(_cam_focus.x, _cam_focus.z), _cam_distance * 1.4, 4)

	# Raycast mouse onto terrain for live cursor, ghost preview, drag move & continuous brush stroke
	var vp := get_viewport()
	if vp == null or camera == null:
		return
	var mpos: Vector2 = vp.get_mouse_position()
	var over_ui: bool = ui != null and ui.is_mouse_over_ui(mpos)
	if not over_ui:
		var ro: Vector3 = camera.project_ray_origin(mpos)
		var rd: Vector3 = camera.project_ray_normal(mpos)
		var hit: Dictionary = arena_geom.raycast_ground(ro, rd)
		_cursor_valid = bool(hit.get("hit", false))
		if _cursor_valid:
			_cursor_world_2d = hit["pos_2d"]
			var gy: float = float(hit["ground_y"])
			var slope_deg: float = rad_to_deg(arena_geom.get_ground_slope_rad(_cursor_world_2d))
			var walk_ok: bool = arena_geom.is_point_walkable_terrain(_cursor_world_2d, false)
			if ui != null:
				ui.update_cursor_status(_cursor_world_2d, gy, slope_deg, walk_ok)

			var is_scatter_ring: bool = (tool_mode == &"place" and scatter_enabled)
			var show_ring: bool = (tool_mode == &"sculpt") or is_scatter_ring
			var eff_ring_rad: float = scatter_radius if is_scatter_ring else brush_radius
			var use_shader_ring: bool = show_ring and arena_node != null and arena_node.has_terrain_shader()
			var invert_held: bool = Input.is_key_pressed(KEY_SHIFT)
			var ring_col: Color
			if is_scatter_ring:
				ring_col = Color(0.95, 0.28, 0.24, 0.92) if invert_held else Color(0.32, 0.92, 0.56, 0.90)
			else:
				ring_col = Color(0.95, 0.25, 0.22, 0.92) if not walk_ok else (Color(0.38, 0.78, 0.98, 0.92) if invert_held else Color(0.95, 0.80, 0.34, 0.90))
			var mirror_pts: Array[Vector2] = get_symmetry_mirrors_only(_cursor_world_2d) if show_ring else ([] as Array[Vector2])
			var show_mirror_ring: bool = not mirror_pts.is_empty()
			if arena_node != null:
				if use_shader_ring:
					arena_node.set_editor_brush_preview(true, _cursor_world_2d, eff_ring_rad, TerrainHeightfield.FALLOFF_FLAT if is_scatter_ring else brush_falloff, ring_col, show_mirror_ring, mirror_pts[0] if show_mirror_ring else Vector2.ZERO, mirror_pts)
				else:
					arena_node.set_editor_brush_preview(false)
			_brush_ring.visible = show_ring and not use_shader_ring
			if _brush_ring.visible:
				_brush_ring.scale = Vector3(eff_ring_rad, 1.0, eff_ring_rad)
				_brush_ring.position = Vector3(_cursor_world_2d.x, gy + 0.08, _cursor_world_2d.y)
				_brush_ring_mat.albedo_color = ring_col
			_mirror_ring.visible = show_mirror_ring and not use_shader_ring
			if _mirror_ring.visible:
				var m_pt: Vector2 = mirror_pts[0]
				var m_gy: float = arena_geom.get_ground_height(m_pt)
				_mirror_ring.scale = Vector3(eff_ring_rad, 1.0, eff_ring_rad)
				_mirror_ring.position = Vector3(m_pt.x, m_gy + 0.08, m_pt.y)

			_update_placement_ghost(_cursor_world_2d, true)

			if _is_sculpting and tool_mode == &"sculpt" and active_brush != &"ramp":
				# Delta-normalized continuous stroke with spacing interpolation (prevents beaded strokes on fast drags)
				var dscale: float = clampf(delta * 14.0, 0.08, 0.45)
				if _has_last_stroke_pos:
					apply_brush_stroke_segment(_last_stroke_pos_2d, _cursor_world_2d, invert_held, dscale)
				else:
					apply_brush_at(_cursor_world_2d, invert_held, dscale)
				_last_stroke_pos_2d = _cursor_world_2d
				_has_last_stroke_pos = true
			elif _is_dragging_ramp and tool_mode == &"sculpt" and active_brush == &"ramp":
				_update_ramp_preview(_cursor_world_2d)
			elif _is_scattering and tool_mode == &"place" and scatter_enabled:
				var step_s: float = maxf(1.2, scatter_radius * 0.55)
				if _cursor_world_2d.distance_to(_last_scatter_pos) >= step_s:
					if _scatter_erase_mode:
						erase_scatter_at(_cursor_world_2d, false)
					else:
						apply_scatter_at(_cursor_world_2d, false)
					_last_scatter_pos = _cursor_world_2d
			elif _is_continuous_placing and tool_mode == &"place":
				var p_cont: Dictionary = MapPrefabCatalog.get_prefab_by_id(active_prefab_id)
				var psz: Vector2 = p_cont.get("size", Vector2(2.0, 2.0))
				var min_step: float = maxf(1.25, maxf(psz.x, psz.y) * 0.92)
				var snapped_c: Vector2 = snap_world_pos(_cursor_world_2d, not Input.is_key_pressed(KEY_ALT))
				if snapped_c.distance_to(_last_continuous_place_pos) >= min_step:
					place_active_prefab_at(snapped_c, false, false)
					_last_continuous_place_pos = snapped_c
			elif _dragging_waypoint_idx >= 0 and tool_mode == &"select" and selected_obj_ref.get("array", &"") == &"rpg_entities":
				var r_idx: int = int(selected_obj_ref.get("index", -1))
				if r_idx >= 0 and r_idx < map_def.rpg_entities.size():
					var rent_w: Dictionary = map_def.rpg_entities[r_idx]
					var wps_w: Array = rent_w.get("patrol_waypoints", [])
					if _dragging_waypoint_idx < wps_w.size():
						var wp_dst: Vector2 = snap_world_pos(_cursor_world_2d, not Input.is_key_pressed(KEY_ALT))
						var old_wp: Vector2 = wps_w[_dragging_waypoint_idx] as Vector2
						if wp_dst.distance_squared_to(old_wp) > 0.0025:
							if not _drag_undo_pushed:
								history.push_snapshot(map_def)
								_drag_undo_pushed = true
							wps_w[_dragging_waypoint_idx] = wp_dst
							rent_w["patrol_waypoints"] = wps_w
							_mark_dirty()
							_rebuild_editor_markers()
			elif _is_dragging_selected and tool_mode == &"select" and not selected_obj_ref.is_empty():
				var raw_target: Vector2 = _cursor_world_2d + _drag_offset_2d
				var snap_on: bool = not Input.is_key_pressed(KEY_ALT)
				var dst: Vector2 = snap_world_pos(raw_target, snap_on)
				var cur_info: Dictionary = MapPrefabCatalog.get_object_info(map_def, selected_obj_ref)
				var cur_pos: Vector2 = cur_info.get("pos", Vector2.ZERO)
				if dst.distance_squared_to(cur_pos) > 0.0025:
					if not _drag_undo_pushed:
						history.push_snapshot(map_def)
						_drag_undo_pushed = true
					MapPrefabCatalog.move_object_ref(map_def, selected_obj_ref, dst)
					# Keep patrol_waypoints[0] anchored when dragging an RPG entity whose first waypoint matched its origin
					if selected_obj_ref.get("array", &"") == &"rpg_entities":
						var ri_d: int = int(selected_obj_ref.get("index", -1))
						if ri_d >= 0 and ri_d < map_def.rpg_entities.size():
							var wps_d: Array = map_def.rpg_entities[ri_d].get("patrol_waypoints", [])
							if not wps_d.is_empty() and wps_d[0] is Vector2 and (wps_d[0] as Vector2).distance_to(cur_pos) < 0.65:
								wps_d[0] = dst
								map_def.rpg_entities[ri_d]["patrol_waypoints"] = wps_d
					_mark_dirty()
					# Fast preview during drag (zero full-scene rebuilds per frame); commit full 3D rebuild on mouse release.
					_update_selection_highlight()
					if ui != null:
						ui.sync_inspector_position_only(dst)
		else:
			if arena_node != null:
				arena_node.set_editor_brush_preview(false)
			_brush_ring.visible = false
			_mirror_ring.visible = false
			_hide_all_placement_ghosts()
	else:
		if arena_node != null:
			arena_node.set_editor_brush_preview(false)
		_brush_ring.visible = false
		_mirror_ring.visible = false
		_hide_all_placement_ghosts()

func _unhandled_input(event: InputEvent) -> void:
	if map_def == null:
		if event is InputEventKey and event.pressed and not event.echo:
			var ke0 := event as InputEventKey
			if ke0.keycode == KEY_ESCAPE:
				request_exit_checked()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if _is_text_input_focused():
			return
		var ke := event as InputEventKey
		if ke.ctrl_pressed and ke.keycode == KEY_Z:
			undo()
			return
		if ke.ctrl_pressed and (ke.keycode == KEY_Y or (ke.shift_pressed and ke.keycode == KEY_Z)):
			redo()
			return
		if ke.ctrl_pressed and ke.keycode == KEY_S:
			save_current_map()
			return
		if ke.ctrl_pressed and ke.keycode == KEY_D:
			duplicate_selected_object()
			return
		match ke.keycode:
			KEY_F5:
				if ke.shift_pressed:
					request_playtest_at_camera_focus()
				else:
					request_playtest()
			KEY_G: toggle_slope_heatmap()
			KEY_F: _reset_camera()
			KEY_R: rotate_placement(-1.0 if ke.shift_pressed else 1.0)
			KEY_T:
				if tool_mode == &"place":
					roll_next_placement_variation()
					if ui != null:
						ui.set_toast("已重随预览变化 (%.0f° · %.2f×)" % [get_effective_placement_yaw_deg(), _pending_scale_xz])
			KEY_H: toggle_ui_preview()
			KEY_BRACKETLEFT: scale_brush_radius(1.0 / 1.18)
			KEY_BRACKETRIGHT: scale_brush_radius(1.18)
			KEY_1: set_tool_mode(&"sculpt", &"raise")
			KEY_2: set_tool_mode(&"sculpt", &"lower")
			KEY_3: set_tool_mode(&"sculpt", &"flatten")
			KEY_4: set_tool_mode(&"sculpt", &"smooth")
			KEY_5: set_tool_mode(&"sculpt", &"ramp")
			KEY_6: set_tool_mode(&"sculpt", &"terrace")
			KEY_7: set_tool_mode(&"sculpt", &"paint")
			KEY_8: set_tool_mode(&"sculpt", &"noise")
			KEY_V: set_tool_mode(&"select")
			KEY_DELETE, KEY_BACKSPACE: delete_selected_object()
			KEY_ESCAPE:
				if patrol_pick_mode:
					toggle_patrol_pick_mode(true)
				else:
					request_exit_checked()

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if ui != null and ui.is_mouse_over_ui(mb.position):
			if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
				_end_left_mouse_actions()
			return
		var max_dist: float = _get_max_cam_distance()
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if Input.is_key_pressed(KEY_CTRL):
				scale_brush_radius(1.18)
			elif Input.is_key_pressed(KEY_SHIFT):
				adjust_brush_strength(0.05)
			else:
				_cam_distance = clampf(_cam_distance * 0.88, 6.0, max_dist)
				_update_camera_transform()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if Input.is_key_pressed(KEY_CTRL):
				scale_brush_radius(1.0 / 1.18)
			elif Input.is_key_pressed(KEY_SHIFT):
				adjust_brush_strength(-0.05)
			else:
				_cam_distance = clampf(_cam_distance * 1.14, 6.0, max_dist)
				_update_camera_transform()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_is_orbiting = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_panning_mouse = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _cursor_valid:
					if patrol_pick_mode:
						add_patrol_waypoint_to_selected(snap_world_pos(_cursor_world_2d, not Input.is_key_pressed(KEY_ALT)))
						return
					if tool_mode == &"sculpt":
						if Input.is_key_pressed(KEY_ALT):
							flatten_target_height = arena_geom.get_ground_height(_cursor_world_2d)
							if ui != null:
								ui.flatten_h_spin.set_value_no_signal(flatten_target_height)
								ui.set_toast("已吸取目标高度: %.2fm" % flatten_target_height)
						elif active_brush == &"ramp":
							_is_dragging_ramp = true
							_ramp_start_2d = _cursor_world_2d
						else:
							if active_brush == &"flatten" and flatten_auto_pick:
								flatten_target_height = arena_geom.get_ground_height(_cursor_world_2d)
								if ui != null and ui.flatten_h_spin != null:
									ui.flatten_h_spin.set_value_no_signal(flatten_target_height)
							_stroke_pre_pages = {"height_pages": {}, "surface_pages": {}}
							_is_sculpting = true
							_last_stroke_pos_2d = _cursor_world_2d
							_has_last_stroke_pos = true
							apply_brush_at(_cursor_world_2d, Input.is_key_pressed(KEY_SHIFT), 0.35)
							if ui != null:
								ui.sync_from_editor()
					elif tool_mode == &"place":
						handle_place_click(_cursor_world_2d, not Input.is_key_pressed(KEY_ALT), Input.is_key_pressed(KEY_SHIFT))
					elif tool_mode == &"select":
						if Input.is_key_pressed(KEY_ALT) and eyedropper_pick_at(_cursor_world_2d):
							return
						# Check if user clicked an existing patrol waypoint of the currently selected RPG entity
						_dragging_waypoint_idx = -1
						if selected_obj_ref.get("array", &"") == &"rpg_entities":
							var sel_ri: int = int(selected_obj_ref.get("index", -1))
							if sel_ri >= 0 and sel_ri < map_def.rpg_entities.size():
								var sel_wps: Array = map_def.rpg_entities[sel_ri].get("patrol_waypoints", [])
								var best_wp_d: float = 0.85
								for wi in range(sel_wps.size()):
									if sel_wps[wi] is Vector2:
										var wd: float = _cursor_world_2d.distance_to(sel_wps[wi] as Vector2)
										if wd < best_wp_d:
											best_wp_d = wd
											_dragging_waypoint_idx = wi
						if _dragging_waypoint_idx >= 0:
							_drag_undo_pushed = false
							return
						selected_obj_ref = MapPrefabCatalog.pick_object_at(map_def, _cursor_world_2d, 1.8)
						_update_selection_highlight()
						_rebuild_editor_markers()
						_rebuild_trigger_links()
						if not selected_obj_ref.is_empty():
							var info: Dictionary = MapPrefabCatalog.get_object_info(map_def, selected_obj_ref)
							_drag_offset_2d = (info.get("pos", _cursor_world_2d) as Vector2) - _cursor_world_2d
							_is_dragging_selected = true
							_drag_undo_pushed = false
						if ui != null:
							ui.sync_from_editor()
			else:
				_end_left_mouse_actions()

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _is_orbiting:
			_cam_yaw -= mm.relative.x * 0.006
			_cam_pitch_deg = clampf(_cam_pitch_deg - mm.relative.y * 0.25, -85.0, -20.0)
			_update_camera_transform()
		elif _is_panning_mouse:
			_cam_focus_tweening = false
			var fwd := Vector3(-sin(_cam_yaw), 0.0, -cos(_cam_yaw))
			var right := Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw))
			var scale_pan: float = _cam_distance * 0.0018
			_cam_focus += (-right * mm.relative.x + fwd * mm.relative.y) * scale_pan
			_update_camera_transform()

func _end_left_mouse_actions() -> void:
	if _is_sculpting:
		_is_sculpting = false
		_has_last_stroke_pos = false
		var touched_keys: Array[Vector2i] = []
		var hp_pre: Dictionary = _stroke_pre_pages.get("height_pages", {})
		var sp_pre: Dictionary = _stroke_pre_pages.get("surface_pages", {})
		if not hp_pre.is_empty() or not sp_pre.is_empty():
			for pk_v: Variant in hp_pre.keys():
				touched_keys.append(pk_v as Vector2i)
			for pk_v: Variant in sp_pre.keys():
				if not hp_pre.has(pk_v):
					touched_keys.append(pk_v as Vector2i)
			history.push_terrain_patch(_stroke_pre_pages)
		_stroke_pre_pages = {"height_pages": {}, "surface_pages": {}}
		if map_def != null and map_def.terrain != null and not touched_keys.is_empty():
			map_def.terrain.prune_flat_pages(touched_keys)
		_sync_objects_after_terrain_edit()
		_rebuild_editor_markers()
		_update_selection_highlight()
		if ui != null:
			ui.sync_from_editor()
	if _is_dragging_ramp:
		_is_dragging_ramp = false
		if _ramp_preview_root != null:
			_ramp_preview_root.visible = false
		if _cursor_valid:
			apply_ramp_stroke(_ramp_start_2d, _cursor_world_2d)
	if _is_scattering:
		_is_scattering = false
		_scatter_erase_mode = false
	if _is_continuous_placing:
		_is_continuous_placing = false
	if _dragging_waypoint_idx >= 0:
		_dragging_waypoint_idx = -1
		_drag_undo_pushed = false
		_rebuild_editor_markers()
		if ui != null:
			ui.sync_from_editor()
	if _is_dragging_selected:
		var did_move: bool = _drag_undo_pushed
		_is_dragging_selected = false
		_drag_undo_pushed = false
		if did_move:
			_rebuild_objects_and_markers()

func _is_text_input_focused() -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var foc := vp.gui_get_focus_owner()
	return foc is LineEdit or foc is TextEdit or foc is SpinBox
