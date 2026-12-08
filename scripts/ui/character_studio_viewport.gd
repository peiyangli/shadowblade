class_name CharacterStudioViewport
extends SubViewportContainer

## Self-contained 3D Character Spotlight Viewport for the right-hand Lobby Inspector.
## Uses an isolated World3D so the character stands crisp & prominent on a dark ink pedestal,
## supports live skin/weapon preview, mystery shadow silhouette for random AI, and mouse-drag 360° rotation.

const NINJA_SCENE: PackedScene = preload("res://scenes/actors/Ninja.tscn")

var _vp: SubViewport
var _world_root: Node3D
var _camera: Camera3D
var _ninja: NinjaVisual
var _ring_mesh: MeshInstance3D
var _yaw: float = 0.32
var _dragging: bool = false
var _last_drag_x: float = 0.0
var _auto_spin_pause: float = 0.0

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.world_3d = World3D.new()
	_vp.transparent_bg = false
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	_world_root = Node3D.new()
	_vp.add_child(_world_root)

	# Dark Sumi-e studio environment
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.032, 0.042, 0.062, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.80, 1.0)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	_world_root.add_child(we)

	# Key + Rim + Warm Fill lights for crisp sculpted silhouette
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	key_light.light_color = Color(0.95, 0.96, 1.0, 1.0)
	key_light.light_energy = 1.65
	_world_root.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-25.0, -145.0, 0.0)
	rim_light.light_color = Color(0.45, 0.82, 0.95, 1.0)
	rim_light.light_energy = 1.15
	_world_root.add_child(rim_light)

	var warm_fill := OmniLight3D.new()
	warm_fill.position = Vector3(-1.8, 1.6, 1.6)
	warm_fill.light_color = Color(0.95, 0.72, 0.42, 1.0)
	warm_fill.light_energy = 0.85
	warm_fill.omni_range = 6.0
	_world_root.add_child(warm_fill)

	# Subtle dark slate pedestal + glowing accent ring
	var ped := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.15
	cyl.bottom_radius = 1.28
	cyl.height = 0.14
	cyl.radial_segments = 36
	ped.mesh = cyl
	ped.position = Vector3(0.0, -0.07, 0.0)
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color(0.065, 0.078, 0.105, 1.0)
	ped_mat.roughness = 0.65
	ped_mat.metallic = 0.18
	ped.material_override = ped_mat
	_world_root.add_child(ped)

	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.08
	torus.outer_radius = 1.14
	torus.rings = 32
	torus.ring_segments = 12
	_ring_mesh.mesh = torus
	_ring_mesh.position = Vector3(0.0, 0.01, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = UISumieArt.CYAN_BRIGHT
	rmat.emission_enabled = true
	rmat.emission = UISumieArt.CYAN_BRIGHT
	rmat.emission_energy_multiplier = 1.4
	_ring_mesh.material_override = rmat
	_world_root.add_child(_ring_mesh)

	# Studio Camera framing the full ninja hero cleanly
	_camera = Camera3D.new()
	_camera.fov = 34.0
	_camera.current = true
	_world_root.add_child(_camera)
	_camera.look_at_from_position(Vector3(0.0, 1.35, 3.95), Vector3(0.0, 0.88, 0.0), Vector3.UP)

	# Ninja Visual inside isolated studio
	_ninja = NINJA_SCENE.instantiate() as NinjaVisual
	_ninja.name = "StudioNinja"
	_world_root.add_child(_ninja)
	_ninja.set_combat_hud_visible(false)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		if _vp != null:
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if _vp != null and _vp.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _auto_spin_pause > 0.0:
		_auto_spin_pause = maxf(0.0, _auto_spin_pause - delta)
	elif not _dragging:
		_yaw += delta * 0.42
	if _ninja != null and _ninja.rig_root != null:
		_ninja.rig_root.rotation.y = _yaw

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_drag_x = mb.position.x
			if mb.pressed:
				_auto_spin_pause = 2.5
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var dx: float = mm.position.x - _last_drag_x
		_last_drag_x = mm.position.x
		_yaw += dx * 0.014
		_auto_spin_pause = 2.5

func display_slot(
	skin_id: StringName,
	weapon_id: StringName,
	team_id: int,
	tint_mode: StringName,
	show_tint: bool,
	is_player: bool,
	player_tid: int,
	is_mystery_shadow: bool,
	accent_col: Color
) -> void:
	if _ninja == null:
		return
	_ninja.visible = true
	_ninja.set_combat_hud_visible(false)
	_ninja.configure_all(1 if is_player else 2, not is_player, skin_id, team_id, tint_mode, show_tint, is_player, player_tid, weapon_id, false, false)
	_ninja.set_combat_hud_visible(false)
	_ninja.is_shadow_silhouette = is_mystery_shadow
	_ninja.set_skin(skin_id)
	_ninja.set_equipped_weapon(weapon_id)
	if _ring_mesh != null and _ring_mesh.material_override is StandardMaterial3D:
		var rm := _ring_mesh.material_override as StandardMaterial3D
		rm.albedo_color = accent_col
		rm.emission = accent_col
