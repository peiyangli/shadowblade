class_name ArenaBuilder
extends Node3D

const NatureMeshKit := preload("res://scripts/world/nature_mesh_kit.gd")
const BuildingMeshKit := preload("res://scripts/world/building_mesh_kit.gd")

## Builds 5 radically distinct Dark Sumi-e 3D arenas directly from MapDefinition so
## visual contours, terrain zones, and ArenaGeometry collisions always match 1:1:
##   1. &"shrine"        (残月神社: 24x24 outdoor red-maple stone courtyard)
##   2. &"shoji_manor"   (鬼邸障子屋: 22x22 indoor warm Tatami Edo mansion + 8 breakable paper Shoji doors)
##   3. &"abyss_bridges" (无边断桥: 28x18 wall-less suspended timber bridges & octagon island over endless river)
##   4. &"frozen_lake"   (镜冰寒潭: Ø24m true circular cracked-ice alpine lake + snow-rock grip islands)
##   5. &"gale_canyon"   (朔风裂谷: 28x18 rust-rock canyon + fluttering banners + live crosswind streaks)

@export var map_def: MapDefinition

var altar_ring_mesh: MeshInstance3D
var altar_pulse_mat: StandardMaterial3D
var lantern_lights: Array[OmniLight3D] = []
var maple_particles: GPUParticles3D
var firefly_particles: GPUParticles3D

# Dynamic map visual handles
var shoji_door_nodes: Dictionary = {} # StringName -> Node3D (intact paper panel group)
var canyon_floor_mat: ShaderMaterial = null
var canyon_banner_pivots: Array[Node3D] = []
var fog_of_war_mesh: MeshInstance3D = null
var fog_of_war_mat: ShaderMaterial = null
# Chunked sculpted terrain rendering handles (for custom heightfield maps & live editor brushes)
const TERRAIN_CHUNK_CELLS: int = 32
const TERRAIN_STREAMING_THRESHOLD_CHUNKS: int = 64
var terrain_chunk_nodes: Dictionary = {} # Vector2i -> MeshInstance3D
var terrain_chunk_lods: Dictionary = {} # Vector2i -> int (1, 2, or 4)
var terrain_root_node: Node3D = null
var terrain_base_plane: MeshInstance3D = null
var terrain_shader_mat: ShaderMaterial = null
var terrain_water_mesh: MeshInstance3D = null
var _terrain_streaming_enabled: bool = false
var _last_stream_chunk: Vector2i = Vector2i(-99999, -99999)
var _last_stream_view_dist: float = -1.0
var _last_stream_alloc_pages: int = -1
var _terrain_stream_settled: bool = false
var _terrain_chunks_x: int = 0
var _terrain_chunks_z: int = 0
var _terrain_chunk_mask_img: Image = null
var _terrain_chunk_mask_tex: ImageTexture = null
var _terrain_chunk_mask_dirty: bool = false
var _terrain_last_focus: Vector2 = Vector2(1e9, 1e9)
var _terrain_last_view_dist: float = -1.0
var _world_env_node: WorldEnvironment = null
var _moon_light_node: DirectionalLight3D = null
var _rim_light_node: DirectionalLight3D = null
var _base_env_state: Dictionary = {}
var _current_tod_hour: float = -1.0
var _decor_lantern_lights: Array[OmniLight3D] = []
const MAX_DECOR_LANTERN_LIGHTS: int = 24
var _base_fog_density: float = 0.0055
var _editor_fog_enabled: bool = true
# Interactive non-colliding sight occluders: id -> { "root": Node3D, "kind": StringName, "mode": StringName,
#   "center": Vector2, "radius": float, "angle": float, "pivots": Array[Node3D], "canopy": Node3D,
#   "phase": float, "cur_sway": Vector2, "cur_open": float }
var occluder_visuals: Dictionary = {}
var ambient_visuals: Dictionary = {}
var rpg_collectible_nodes: Dictionary = {} # entity_id (StringName) -> Node3D
var rpg_quest_object_nodes: Dictionary = {} # entity_id (StringName) -> MeshInstance3D (seal talisman)
var rpg_puzzle_target_nodes: Dictionary = {} # entity_id (StringName) -> MeshInstance3D (gong disc)

var _altar_active: bool = false
var _time: float = 0.0
var _wind_phase: StringName = &"calm"
var _wind_dir: Vector2 = Vector2(0.0, 1.0)
## A3 MultiMesh batching telemetry (reset per rebuild_arena)
var multimesh_batch_count: int = 0
var multimesh_instance_count: int = 0
## When true (used by MainScene at startup while MenuDiorama is active), skip building
## any battle map in _ready() until set_map_definition() / rebuild_arena() is called.
var defer_build: bool = false
## When true (MapEditorScene / preview), renders editor-only helper geometry such as invisible colliders.
var editor_visual_mode: bool = false
## Optional 24h preview hour in editor (-1.0 = show all). Entities outside their schedule become ghosted.
var editor_preview_hour: float = -1.0

func _ready() -> void:
	if defer_build:
		return
	if map_def == null:
		map_def = MapDefinition.load_map(MapDefinition.MAP_CRESCENT_SHRINE)
	rebuild_arena()

func set_map_definition(new_map: MapDefinition) -> void:
	if new_map == null:
		return
	defer_build = false
	map_def = new_map
	if is_inside_tree():
		rebuild_arena()

func clear_arena() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	lantern_lights.clear()
	shoji_door_nodes.clear()
	canyon_banner_pivots.clear()
	occluder_visuals.clear()
	ambient_visuals.clear()
	canyon_floor_mat = null
	fog_of_war_mesh = null
	fog_of_war_mat = null
	terrain_chunk_nodes.clear()
	terrain_chunk_lods.clear()
	terrain_root_node = null
	terrain_base_plane = null
	terrain_shader_mat = null
	terrain_water_mesh = null
	_terrain_streaming_enabled = false
	_terrain_stream_settled = false
	_last_stream_chunk = Vector2i(-99999, -99999)
	_last_stream_alloc_pages = -1
	_terrain_chunks_x = 0
	_terrain_chunks_z = 0
	_terrain_chunk_mask_img = null
	_terrain_chunk_mask_tex = null
	_terrain_chunk_mask_dirty = false
	_terrain_last_focus = Vector2(1e9, 1e9)
	_terrain_last_view_dist = -1.0
	_world_env_node = null
	altar_ring_mesh = null
	altar_pulse_mat = null
	maple_particles = null
	firefly_particles = null
	_wind_phase = &"calm"
	multimesh_batch_count = 0
	multimesh_instance_count = 0

func rebuild_arena() -> void:
	clear_arena()

	if map_def == null:
		map_def = MapDefinition.load_map(MapDefinition.MAP_CRESCENT_SHRINE)

	_build_environment_and_lights()
	_build_floor_and_altar()
	_build_water_and_grip_zones()
	_build_walls_and_obstacles()
	_build_sight_occluders()
	_build_ambient_triggers()
	_build_decor_props()
	_build_rpg_entities()
	_build_outer_scenery()
	_build_fog_of_war_plane()

## Decoupled fast rebuild for placing/moving/editing objects in the Map Editor without
## rebuilding the sculpted terrain chunks or environment (< 1ms on 1024m+ worlds).
func rebuild_objects_only() -> void:
	if map_def == null:
		return
	for grp_name: String in ["WaterAndGripZones", "SolidWalls", "InteractiveSightOccluders", "AmbientMicroTriggers", "ScenicDecorProps", "RpgEntities"]:
		var old_n: Node = get_node_or_null(grp_name)
		if old_n != null:
			remove_child(old_n)
			old_n.free()
	shoji_door_nodes.clear()
	canyon_banner_pivots.clear()
	occluder_visuals.clear()
	ambient_visuals.clear()
	rpg_collectible_nodes.clear()
	rpg_quest_object_nodes.clear()
	rpg_puzzle_target_nodes.clear()
	_build_water_and_grip_zones()
	_build_walls_and_obstacles()
	_build_sight_occluders()
	_build_ambient_triggers()
	_build_decor_props()
	_build_rpg_entities()

## Builds a lightweight, collision-free, translucent 3D visual preview for any MapPrefabCatalog item
## by reusing ArenaBuilder's exact procedural 3D meshes & materials (zero duplicate model code).
static func build_prefab_preview_node(
	prefab_id: StringName,
	yaw_deg: float = 0.0,
	theme_id: StringName = &"shrine",
	is_mirror: bool = false,
	override_dir: Vector2 = Vector2.ZERO,
	scale_xz: float = 1.0,
	scale_y: float = 1.0,
	visual_seed: int = 0
) -> Node3D:
	var preview_root := Node3D.new()
	preview_root.name = "PrefabPreview_%s" % String(prefab_id)
	var p: Dictionary = MapPrefabCatalog.get_prefab_by_id(prefab_id)
	if p.is_empty():
		return preview_root
	var target: StringName = p.get("target_array", &"")
	var col: Color = p.get("color", Color(0.95, 0.80, 0.36))
	if is_mirror:
		col = col.lerp(Color(0.36, 0.84, 0.98), 0.45)

	# Logic zones, point anchors & RPG entity markers: clean translucent volumes/beacons
	if target in [&"trigger_zones", &"spawn_a", &"spawn_b", &"altar_center", &"item_spawn_points", &"ffa_spawn_points", &"patrol_points", &"rpg_entities"]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(col.r, col.g, col.b, 0.42 if is_mirror else 0.56)
		mat.emission_enabled = true
		mat.emission = Color(col.r, col.g, col.b, 1.0)
		mat.emission_energy_multiplier = 0.75
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mi := MeshInstance3D.new()
		if target == &"trigger_zones" and StringName(String(p.get("shape", "box"))) == &"box":
			var raw_sz: Vector2 = p.get("size", Vector2(3.4, 3.4))
			var bm := BoxMesh.new()
			bm.size = Vector3(raw_sz.x * scale_xz, 0.55, raw_sz.y * scale_xz)
			mi.mesh = bm
			mi.position = Vector3(0.0, 0.28, 0.0)
			mi.rotation.y = -deg_to_rad(yaw_deg)
		else:
			var cyl := CylinderMesh.new()
			var r: float = float(p.get("radius", 0.5)) * scale_xz
			var h_c: float = 0.55 if target == &"trigger_zones" else (0.30 if target == &"altar_center" else 1.55)
			cyl.top_radius = r
			cyl.bottom_radius = r
			cyl.height = h_c
			cyl.radial_segments = 24
			mi.mesh = cyl
			mi.position = Vector3(0.0, h_c * 0.5, 0.0)
		mi.material_override = mat
		mi.set_meta("_preview_base_mat", mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		preview_root.add_child(mi)
		return preview_root

	# All 3D physical / structural / stealth / ambient / decor prefabs: reuse real ArenaBuilder geometry
	var tmp_map: MapDefinition = MapDefinition.create_blank_custom(&"_preview_tmp", "", Vector2(14.0, 14.0), false, 0.5)
	tmp_map.theme_id = theme_id
	tmp_map.item_spawn_points.clear()
	tmp_map.ffa_spawn_points.clear()
	tmp_map.patrol_points.clear()
	MapPrefabCatalog.place_prefab_ex(tmp_map, prefab_id, Vector2.ZERO, yaw_deg, override_dir, scale_xz, scale_y, visual_seed)

	var builder := ArenaBuilder.new()
	builder.map_def = tmp_map
	builder.editor_visual_mode = true
	match target:
		&"obstacles", &"breakable_walls", &"elevated_zones", &"ramps":
			builder._build_walls_and_obstacles(false)
		&"water_zones", &"grip_zones":
			builder._build_water_and_grip_zones()
		&"sight_occluders":
			builder._build_sight_occluders()
		&"ambient_triggers":
			builder._build_ambient_triggers()
		&"decor_props":
			builder._build_decor_props()

	var built_children: Array[Node] = builder.get_children()
	for ch: Node in built_children:
		builder.remove_child(ch)
		preview_root.add_child(ch)
	builder.free()

	_prepare_preview_subtree(preview_root, is_mirror)
	return preview_root

static func _prepare_preview_subtree(node: Node, is_mirror: bool) -> void:
	if node is StaticBody3D:
		var sb := node as StaticBody3D
		sb.collision_layer = 0
		sb.collision_mask = 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var src_mat: Material = mi.material_override
		if src_mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			src_mat = mi.mesh.surface_get_material(0)
		var base_mat: StandardMaterial3D
		if src_mat is StandardMaterial3D:
			base_mat = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			base_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			base_mat.albedo_color.a = minf(base_mat.albedo_color.a, 0.52 if is_mirror else 0.72)
			if is_mirror:
				base_mat.albedo_color = base_mat.albedo_color.lerp(Color(0.36, 0.84, 0.98, base_mat.albedo_color.a), 0.34)
		else:
			base_mat = StandardMaterial3D.new()
			base_mat.albedo_color = Color(0.36, 0.84, 0.98, 0.48) if is_mirror else Color(0.74, 0.86, 0.78, 0.68)
			base_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = base_mat
		mi.set_meta("_preview_base_mat", base_mat)
	var children: Array[Node] = node.get_children()
	for ch: Node in children:
		if ch is CollisionShape3D:
			node.remove_child(ch)
			ch.free()
			continue
		_prepare_preview_subtree(ch, is_mirror)

static func set_preview_invalid_tint(node: Node, invalid: bool, invalid_mat: Material) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if invalid:
			mi.material_override = invalid_mat
		elif mi.has_meta("_preview_base_mat"):
			mi.material_override = mi.get_meta("_preview_base_mat") as Material
	for ch: Node in node.get_children():
		set_preview_invalid_tint(ch, invalid, invalid_mat)

## Incrementally rebuildable 3D water pools (water_zones) and snow-rock traction islands (grip_zones)
## so placing/editing them in the Map Editor shows up immediately without rebuilding terrain chunks.
func _build_water_and_grip_zones() -> void:
	if map_def == null:
		return
	var has_terrain: bool = (map_def.terrain != null and map_def.terrain.enabled and map_def.terrain.is_valid())
	var build_water: bool = (not map_def.water_zones.is_empty()) and (has_terrain or (map_def.theme_id != &"abyss_bridges" and map_def.theme_id != &"mist_harbor"))
	var build_grip: bool = (not map_def.grip_zones.is_empty()) and (has_terrain or map_def.theme_id != &"frozen_lake")
	if not build_water and not build_grip:
		return

	var root := Node3D.new()
	root.name = "WaterAndGripZones"
	add_child(root)

	if build_water:
		var w_mat := StandardMaterial3D.new()
		w_mat.albedo_color = Color(0.06, 0.16, 0.24, 0.90)
		w_mat.roughness = 0.16
		w_mat.metallic = 0.28
		w_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var rim_mat := StandardMaterial3D.new()
		rim_mat.albedo_color = Color(0.22, 0.25, 0.29, 1.0)
		rim_mat.roughness = 0.88
		for wz: Dictionary in map_def.water_zones:
			var wc: Vector2 = wz.get("center", Vector2.ZERO)
			var wsz: Vector2 = wz.get("size", Vector2(4.0, 4.0))
			var wyaw_rad: float = -deg_to_rad(float(wz.get("yaw_deg", 0.0)))
			var gy: float = _sample_map_ground_height(wc)
			var wy: float = gy + 0.03
			var wm := MeshInstance3D.new()
			var wp := PlaneMesh.new()
			wp.size = wsz
			wm.mesh = wp
			wm.position = Vector3(wc.x, wy, wc.y)
			wm.rotation.y = wyaw_rad
			wm.material_override = w_mat
			wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(wm)
			# Subtle recessed dark stone edge frame around pool
			var rim := MeshInstance3D.new()
			rim.mesh = ShrineMeshKit.create_beveled_box(Vector3(wsz.x + 0.22, 0.06, wsz.y + 0.22), 0.02)
			rim.position = Vector3(wc.x, wy - 0.035, wc.y)
			rim.rotation.y = wyaw_rad
			rim.material_override = rim_mat
			rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rim)

	if build_grip:
		var snow_grip_mat := StandardMaterial3D.new()
		snow_grip_mat.albedo_color = Color(0.58, 0.64, 0.72, 1.0)
		snow_grip_mat.roughness = 0.90
		var rock_rim_mat := StandardMaterial3D.new()
		rock_rim_mat.albedo_color = Color(0.20, 0.24, 0.30, 1.0)
		rock_rim_mat.roughness = 0.92
		for gz: Dictionary in map_def.grip_zones:
			var gc: Vector2 = gz.get("center", Vector2.ZERO)
			var gr: float = maxf(0.4, float(gz.get("radius", 2.0)))
			var gy: float = _sample_map_ground_height(gc)
			var rim_mi := MeshInstance3D.new()
			var rcm := CylinderMesh.new()
			rcm.top_radius = gr * 1.03
			rcm.bottom_radius = gr * 1.08
			rcm.height = 0.06
			rcm.radial_segments = 20
			rim_mi.mesh = rcm
			rim_mi.position = Vector3(gc.x, gy + 0.03, gc.y)
			rim_mi.material_override = rock_rim_mat
			rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rim_mi)
			var top_mi := MeshInstance3D.new()
			var tcm := CylinderMesh.new()
			tcm.top_radius = gr * 0.95
			tcm.bottom_radius = gr * 0.98
			tcm.height = 0.08
			tcm.radial_segments = 20
			top_mi.mesh = tcm
			top_mi.position = Vector3(gc.x, gy + 0.05, gc.y)
			top_mi.material_override = snow_grip_mat
			top_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(top_mi)

func set_editor_fog_enabled(enabled: bool) -> void:
	_editor_fog_enabled = enabled
	if _world_env_node != null and is_instance_valid(_world_env_node) and _world_env_node.environment != null:
		_world_env_node.environment.fog_enabled = enabled

func update_editor_fog_for_altitude(cam_distance: float) -> void:
	if _world_env_node == null or not is_instance_valid(_world_env_node) or _world_env_node.environment == null:
		return
	var env: Environment = _world_env_node.environment
	if not _editor_fog_enabled:
		env.fog_enabled = false
		return
	env.fog_enabled = true
	# Gently attenuate exponential fog when zoomed high above 1024m+ worlds so the map stays readable
	var atten: float = 1.0 if cam_distance <= 80.0 else clampf(80.0 / cam_distance, 0.08, 1.0)
	env.fog_density = _base_fog_density * atten

func set_altar_active(active: bool) -> void:
	_altar_active = active

func sync_breakable_walls(arena: ArenaGeometry) -> void:
	if shoji_door_nodes.is_empty() or arena == null:
		return
	for b: ArenaGeometry.BoxObstacle in arena.boxes:
		if not b.breakable:
			continue
		if shoji_door_nodes.has(b.id):
			var panel: Node3D = shoji_door_nodes[b.id]
			if is_instance_valid(panel):
				panel.visible = not b.broken

func reset_shoji_doors() -> void:
	for k in shoji_door_nodes.keys():
		var panel: Node3D = shoji_door_nodes[k]
		if is_instance_valid(panel):
			panel.visible = true

func update_wind_visuals(wind_state: Dictionary) -> void:
	_wind_phase = wind_state.get("phase", &"calm")
	_wind_dir = wind_state.get("dir", Vector2(0.0, 1.0))
	if canyon_floor_mat != null:
		var vis_i: float = 0.0
		if _wind_phase == &"telegraph":
			vis_i = 0.42
		elif _wind_phase == &"active":
			vis_i = 1.0
		canyon_floor_mat.set_shader_parameter("wind_dir", _wind_dir)
		canyon_floor_mat.set_shader_parameter("wind_visual_intensity", vis_i)

func _process(delta: float) -> void:
	_time += delta
	if altar_pulse_mat != null:
		if _altar_active:
			var pulse: float = 0.72 + 0.28 * sin(_time * 4.8)
			altar_pulse_mat.albedo_color = Color(0.92, 0.30, 0.22, 0.94)
			altar_pulse_mat.emission_enabled = true
			altar_pulse_mat.emission = Color(0.95, 0.32, 0.20)
			altar_pulse_mat.emission_energy_multiplier = 2.0 * pulse
		else:
			var breathe: float = 0.85 + 0.15 * sin(_time * 1.8)
			var idle_col := Color(0.84, 0.74, 0.48, 0.72)
			var idle_em := Color(0.68, 0.56, 0.32)
			if map_def != null:
				match map_def.theme_id:
					&"shoji_manor":
						idle_col = Color(0.95, 0.76, 0.42, 0.76)
						idle_em = Color(0.85, 0.58, 0.22)
					&"abyss_bridges":
						idle_col = Color(0.58, 0.88, 0.78, 0.78)
						idle_em = Color(0.32, 0.72, 0.60)
					&"frozen_lake":
						idle_col = Color(0.70, 0.90, 1.0, 0.82)
						idle_em = Color(0.42, 0.76, 1.0)
					&"gale_canyon":
						idle_col = Color(0.96, 0.62, 0.34, 0.80)
						idle_em = Color(0.88, 0.44, 0.18)
			altar_pulse_mat.albedo_color = idle_col
			altar_pulse_mat.emission_enabled = true
			altar_pulse_mat.emission = idle_em
			altar_pulse_mat.emission_energy_multiplier = 0.55 * breathe

	for i in range(lantern_lights.size()):
		var l: OmniLight3D = lantern_lights[i]
		if is_instance_valid(l):
			var base_e: float = float(l.get_meta("base_energy", 4.35))
			l.light_energy = base_e + 0.38 * sin(_time * 5.8 + float(i) * 1.7) + 0.16 * cos(_time * 12.4 + float(i))

	# Animate canyon banners pivoting & whipping violently in wind!
	if not canyon_banner_pivots.is_empty():
		var target_yaw: float = 0.0 if _wind_dir.y >= 0.0 else PI
		var flutter_amp: float = 0.06
		var flutter_spd: float = 3.2
		var tilt_x: float = 0.08
		if _wind_phase == &"telegraph":
			flutter_amp = 0.18
			flutter_spd = 9.5
			tilt_x = 0.26
		elif _wind_phase == &"active":
			flutter_amp = 0.32
			flutter_spd = 17.0
			tilt_x = 0.52
		for bi in range(canyon_banner_pivots.size()):
			var piv: Node3D = canyon_banner_pivots[bi]
			if is_instance_valid(piv):
				piv.rotation.y = lerp_angle(piv.rotation.y, target_yaw + sin(_time * flutter_spd + float(bi)) * flutter_amp, minf(1.0, delta * 8.0))
				piv.rotation.x = lerpf(piv.rotation.x, -tilt_x + cos(_time * flutter_spd * 1.3 + float(bi)) * flutter_amp * 0.4, minf(1.0, delta * 8.0))

func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

# ==============================================================================
# 1. ENVIRONMENT & LIGHTING (5 Distinct Color Palettes!)
# ==============================================================================

func _build_environment_and_lights() -> void:
	var theme: StringName = map_def.theme_id
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.16
	env.glow_hdr_threshold = 1.10
	env.fog_enabled = true
	env.fog_height = -0.2
	env.fog_height_density = 0.12

	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.shadow_enabled = true
	# Fixed 55-deg orthographic top-down camera needs only 1 orthogonal shadow map on standard arenas;
	# On large worlds (> 128m), switch to 4-split PSSM capped at 220m so shadows stay crisp at any scale.
	var hs_max: float = maxf(map_def.get_effective_half_size().x, map_def.get_effective_half_size().y)
	if hs_max > 64.0:
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		moon.directional_shadow_max_distance = 220.0
	else:
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		moon.directional_shadow_max_distance = maxf(64.0, hs_max * 2.8 + 16.0)
	moon.shadow_bias = 0.035
	moon.shadow_normal_bias = 1.35
	moon.shadow_blur = 1.85
	moon.rotation_degrees = Vector3(-50.0, 32.0, 0.0)

	var rim := DirectionalLight3D.new()
	rim.name = "WarmRimFill"
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-32.0, -148.0, 0.0)

	match theme:
		&"shoji_manor":
			# Warm amber candlelit Edo castle interior!
			env.background_color = Color(0.052, 0.036, 0.028, 1.0)
			env.ambient_light_color = Color(0.68, 0.50, 0.32, 1.0)
			env.ambient_light_energy = 0.46
			env.tonemap_exposure = 1.12
			env.fog_light_color = Color(0.11, 0.075, 0.05, 1.0)
			env.fog_light_energy = 0.65
			env.fog_density = 0.0045
			moon.light_color = Color(1.0, 0.86, 0.66, 1.0)
			moon.light_energy = 1.38
			rim.light_color = Color(0.55, 0.68, 0.92, 1.0)
			rim.light_energy = 0.34
		&"abyss_bridges":
			# Deep nocturnal teal river mist + glowing crimson-gold lanterns!
			env.background_color = Color(0.022, 0.052, 0.064, 1.0)
			env.ambient_light_color = Color(0.30, 0.54, 0.58, 1.0)
			env.ambient_light_energy = 0.44
			env.tonemap_exposure = 1.14
			env.fog_light_color = Color(0.045, 0.115, 0.130, 1.0)
			env.fog_light_energy = 0.82
			env.fog_density = 0.0075
			moon.light_color = Color(0.72, 0.90, 0.98, 1.0)
			moon.light_energy = 1.56
			rim.light_color = Color(1.0, 0.68, 0.34, 1.0)
			rim.light_energy = 0.38
		&"frozen_lake":
			# Crisp sapphire-cyan glacial moonlight over natural alpine lake!
			env.background_color = Color(0.032, 0.052, 0.092, 1.0)
			env.ambient_light_color = Color(0.40, 0.58, 0.80, 1.0)
			env.ambient_light_energy = 0.45
			env.tonemap_exposure = 1.08
			env.glow_hdr_threshold = 1.18
			env.fog_light_color = Color(0.075, 0.125, 0.21, 1.0)
			env.fog_light_energy = 0.80
			env.fog_density = 0.0062
			moon.light_color = Color(0.76, 0.90, 1.0, 1.0)
			moon.light_energy = 1.58
			rim.light_color = Color(0.88, 0.78, 0.98, 1.0)
			rim.light_energy = 0.28
		&"gale_canyon":
			# Dramatic crimson-amber twilight dusk over wind-carved rust canyon!
			env.background_color = Color(0.075, 0.038, 0.035, 1.0)
			env.ambient_light_color = Color(0.62, 0.38, 0.30, 1.0)
			env.ambient_light_energy = 0.44
			env.tonemap_exposure = 1.12
			env.fog_light_color = Color(0.18, 0.095, 0.075, 1.0)
			env.fog_light_energy = 0.85
			env.fog_density = 0.0068
			moon.light_color = Color(1.0, 0.78, 0.60, 1.0)
			moon.light_energy = 1.58
			moon.rotation_degrees = Vector3(-42.0, 48.0, 0.0)
			rim.light_color = Color(0.66, 0.80, 1.0, 1.0)
			rim.light_energy = 0.38
		&"dojo":
			# Serene moonlit emerald-jade bamboo courtyard with warm veranda lantern light!
			env.background_color = Color(0.026, 0.048, 0.046, 1.0)
			env.ambient_light_color = Color(0.36, 0.56, 0.50, 1.0)
			env.ambient_light_energy = 0.44
			env.tonemap_exposure = 1.13
			env.fog_light_color = Color(0.055, 0.11, 0.098, 1.0)
			env.fog_light_energy = 0.78
			env.fog_density = 0.0060
			moon.light_color = Color(0.84, 0.96, 0.90, 1.0)
			moon.light_energy = 1.56
			rim.light_color = Color(1.0, 0.76, 0.44, 1.0)
			rim.light_energy = 0.38
		&"mist_bamboo":
			# Deep nocturnal emerald-indigo mist bamboo forest with haunting cold moonlight!
			env.background_color = Color(0.018, 0.036, 0.042, 1.0)
			env.ambient_light_color = Color(0.28, 0.48, 0.46, 1.0)
			env.ambient_light_energy = 0.42
			env.tonemap_exposure = 1.12
			env.fog_light_color = Color(0.040, 0.088, 0.092, 1.0)
			env.fog_light_energy = 0.80
			env.fog_density = 0.0055
			moon.light_color = Color(0.76, 0.94, 0.90, 1.0)
			moon.light_energy = 1.58
			rim.light_color = Color(1.0, 0.62, 0.34, 1.0)
			rim.light_energy = 0.36
		&"crimson_palace":
			# Dramatic moonlit vermilion Sengoku palace courtyard with warm inner candlelight!
			env.background_color = Color(0.045, 0.028, 0.036, 1.0)
			env.ambient_light_color = Color(0.56, 0.40, 0.36, 1.0)
			env.ambient_light_energy = 0.44
			env.tonemap_exposure = 1.12
			env.fog_light_color = Color(0.11, 0.062, 0.068, 1.0)
			env.fog_light_energy = 0.74
			env.fog_density = 0.0052
			moon.light_color = Color(0.98, 0.84, 0.72, 1.0)
			moon.light_energy = 1.54
			rim.light_color = Color(0.60, 0.76, 0.98, 1.0)
			rim.light_energy = 0.34
		&"mist_harbor":
			# Rainy Edo night harbor alleyway: deep slate-blue wet stone + warm amber shop lanterns!
			env.background_color = Color(0.018, 0.030, 0.048, 1.0)
			env.ambient_light_color = Color(0.32, 0.44, 0.60, 1.0)
			env.ambient_light_energy = 0.43
			env.tonemap_exposure = 1.12
			env.fog_light_color = Color(0.045, 0.082, 0.120, 1.0)
			env.fog_light_energy = 0.82
			env.fog_density = 0.0062
			moon.light_color = Color(0.72, 0.86, 1.0, 1.0)
			moon.light_energy = 1.52
			rim.light_color = Color(1.0, 0.70, 0.34, 1.0)
			rim.light_energy = 0.40
		_:
			env.background_color = Color(0.038, 0.050, 0.072, 1.0)
			env.ambient_light_color = Color(0.36, 0.46, 0.62, 1.0)
			env.ambient_light_energy = 0.38
			env.tonemap_exposure = 1.12
			env.fog_light_color = Color(0.065, 0.088, 0.125, 1.0)
			env.fog_light_energy = 0.75
			env.fog_density = 0.0065
			moon.light_color = Color(0.72, 0.84, 1.0, 1.0)
			moon.light_energy = 1.62
			rim.light_color = Color(0.98, 0.68, 0.42, 1.0)
			rim.light_energy = 0.32

	_base_fog_density = env.fog_density
	env.fog_enabled = _editor_fog_enabled
	world_env.environment = env
	_world_env_node = world_env
	_moon_light_node = moon
	_rim_light_node = rim
	_base_env_state = {
		"bg": env.background_color,
		"amb_col": env.ambient_light_color,
		"amb_e": env.ambient_light_energy,
		"fog_col": env.fog_light_color,
		"fog_e": env.fog_light_energy,
		"moon_col": moon.light_color,
		"moon_e": moon.light_energy,
		"moon_rot": moon.rotation_degrees,
		"rim_col": rim.light_color,
		"rim_e": rim.light_energy,
	}
	add_child(world_env)
	add_child(moon)
	add_child(rim)
	if _current_tod_hour >= 0.0:
		apply_time_of_day(_current_tod_hour)

## Dynamically updates sun/moon angle, light palette, fog tint, and lantern glow for 24h RPG cycle.
## Pass hour < 0.0 to restore the map theme's static default lighting.
func apply_time_of_day(world_hour: float) -> void:
	_current_tod_hour = -1.0 if world_hour < 0.0 else fposmod(world_hour, 24.0)
	if _world_env_node == null or _world_env_node.environment == null or _moon_light_node == null or _rim_light_node == null:
		return
	var env: Environment = _world_env_node.environment
	if _current_tod_hour < 0.0:
		if not _base_env_state.is_empty():
			env.background_color = _base_env_state["bg"]
			env.ambient_light_color = _base_env_state["amb_col"]
			env.ambient_light_energy = float(_base_env_state["amb_e"])
			env.fog_light_color = _base_env_state["fog_col"]
			env.fog_light_energy = float(_base_env_state["fog_e"])
			_moon_light_node.light_color = _base_env_state["moon_col"]
			_moon_light_node.light_energy = float(_base_env_state["moon_e"])
			_moon_light_node.rotation_degrees = _base_env_state["moon_rot"]
			_rim_light_node.light_color = _base_env_state["rim_col"]
			_rim_light_node.light_energy = float(_base_env_state["rim_e"])
		_set_all_lantern_energy(1.45)
		return

	var h: float = _current_tod_hour
	# 4 keyframes: 0h midnight -> 6h dawn -> 12h noon -> 18h dusk -> 24h midnight
	var k_bg: Array[Color] = [
		Color(0.022, 0.034, 0.062), Color(0.11, 0.072, 0.064),
		Color(0.12, 0.17, 0.22), Color(0.14, 0.065, 0.052), Color(0.022, 0.034, 0.062)
	]
	var k_amb: Array[Color] = [
		Color(0.28, 0.40, 0.62), Color(0.76, 0.58, 0.44),
		Color(0.74, 0.80, 0.84), Color(0.78, 0.46, 0.34), Color(0.28, 0.40, 0.62)
	]
	var k_ambe: Array[float] = [0.36, 0.52, 0.68, 0.48, 0.36]
	var k_fog: Array[Color] = [
		Color(0.045, 0.075, 0.125), Color(0.22, 0.14, 0.10),
		Color(0.24, 0.28, 0.32), Color(0.26, 0.11, 0.085), Color(0.045, 0.075, 0.125)
	]
	var k_mcol: Array[Color] = [
		Color(0.68, 0.82, 1.0), Color(1.0, 0.78, 0.54),
		Color(1.0, 0.97, 0.90), Color(1.0, 0.62, 0.38), Color(0.68, 0.82, 1.0)
	]
	var k_me: Array[float] = [1.32, 1.55, 1.88, 1.48, 1.32]
	var k_lan: Array[float] = [2.15, 0.65, 0.12, 1.55, 2.15]

	var seg: int = clampi(int(floorf(h / 6.0)), 0, 3)
	var t: float = clampf((h - float(seg) * 6.0) / 6.0, 0.0, 1.0)
	var st: float = t * t * (3.0 - 2.0 * t)
	env.background_color = k_bg[seg].lerp(k_bg[seg + 1], st)
	env.ambient_light_color = k_amb[seg].lerp(k_amb[seg + 1], st)
	env.ambient_light_energy = lerpf(k_ambe[seg], k_ambe[seg + 1], st)
	env.fog_light_color = k_fog[seg].lerp(k_fog[seg + 1], st)
	_moon_light_node.light_color = k_mcol[seg].lerp(k_mcol[seg + 1], st)
	_moon_light_node.light_energy = lerpf(k_me[seg], k_me[seg + 1], st)

	# Sun/moon arc: pitch highest at noon (-68 deg), lower at dawn/dusk (-34 deg)
	var day_sin: float = sin(clampf((h - 6.0) / 12.0, 0.0, 1.0) * PI) if (h >= 6.0 and h <= 18.0) else 0.45
	var pitch_deg: float = lerpf(-34.0, -68.0, day_sin)
	var yaw_deg: float = fposmod(h * 15.0 - 90.0, 360.0)
	_moon_light_node.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
	_rim_light_node.light_color = Color(1.0, 0.72, 0.44) if (h < 6.5 or h > 17.5) else Color(0.66, 0.80, 0.96)
	_rim_light_node.light_energy = 0.34
	_set_all_lantern_energy(lerpf(k_lan[seg], k_lan[seg + 1], st))

func _set_all_lantern_energy(energy: float) -> void:
	for lt: OmniLight3D in lantern_lights:
		if is_instance_valid(lt):
			lt.light_energy = energy
	for dlt: OmniLight3D in _decor_lantern_lights:
		if is_instance_valid(dlt):
			dlt.light_energy = energy
			dlt.visible = (energy > 0.16)

# ==============================================================================
# 2. FLOOR, WORLD GROUND & ALTAR (Zero Recycled Brick Floors on New Maps!)
# ==============================================================================

func _build_floor_and_altar() -> void:
	var floor_root := Node3D.new()
	floor_root.name = "Floor"
	add_child(floor_root)

	if map_def.terrain != null and map_def.terrain.is_valid():
		_build_sculpted_terrain_chunks(floor_root)
		if not map_def.is_adventure_mode():
			_build_central_altar(floor_root)
		return

	match map_def.theme_id:
		&"shoji_manor":
			_build_floor_shoji_manor(floor_root)
		&"abyss_bridges":
			_build_floor_abyss_bridges(floor_root)
		&"frozen_lake":
			_build_floor_frozen_lake(floor_root)
		&"gale_canyon":
			_build_floor_gale_canyon(floor_root)
		&"mist_bamboo":
			_build_floor_mist_bamboo(floor_root)
		&"crimson_palace":
			_build_floor_crimson_palace(floor_root)
		&"mist_harbor":
			_build_floor_mist_harbor(floor_root)
		&"dojo":
			_build_floor_dojo(floor_root)
		_:
			_build_floor_shrine(floor_root)

	_build_central_altar(floor_root)

func _build_central_altar(floor_root: Node3D) -> void:
	var theme: StringName = map_def.theme_id
	var altar_y: float = 0.0
	if map_def.terrain != null and map_def.terrain.is_valid():
		altar_y = map_def.terrain.sample_height(map_def.altar_center)
	var altar_base := MeshInstance3D.new()
	altar_base.name = "CentralAltarBase"
	var altar_plane := PlaneMesh.new()
	altar_plane.size = Vector2(map_def.altar_radius * 2.04, map_def.altar_radius * 2.04)
	altar_base.mesh = altar_plane
	altar_base.position = Vector3(map_def.altar_center.x, altar_y + 0.032, map_def.altar_center.y)
	var altar_mat := StandardMaterial3D.new()
	match theme:
		&"shoji_manor":
			altar_mat.albedo_color = Color(0.96, 0.82, 0.56, 0.88)
		&"abyss_bridges":
			altar_mat.albedo_color = Color(0.82, 0.96, 0.90, 0.92)
		&"frozen_lake":
			altar_mat.albedo_color = Color(0.76, 0.92, 1.0, 0.90)
		&"gale_canyon":
			altar_mat.albedo_color = Color(0.96, 0.72, 0.48, 0.90)
		_:
			altar_mat.albedo_color = Color(0.96, 0.94, 0.88, 1.0)
	var altar_tex := _load_tex("res://assets/textures/altar_rune_albedo.png")
	if altar_tex != null:
		altar_mat.albedo_texture = altar_tex
		altar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	altar_mat.roughness = 0.58
	altar_mat.metallic = 0.18
	altar_base.material_override = altar_mat
	altar_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(altar_base)

	altar_ring_mesh = MeshInstance3D.new()
	altar_ring_mesh.name = "AltarContestRing"
	var torus := TorusMesh.new()
	torus.inner_radius = map_def.altar_radius - 0.075
	torus.outer_radius = map_def.altar_radius + 0.055
	torus.rings = 56
	torus.ring_segments = 12
	altar_ring_mesh.mesh = torus
	altar_ring_mesh.position = Vector3(map_def.altar_center.x, altar_y + 0.042, map_def.altar_center.y)
	altar_ring_mesh.scale = Vector3(1.0, 0.32, 1.0)
	altar_pulse_mat = StandardMaterial3D.new()
	altar_pulse_mat.albedo_color = Color(0.84, 0.74, 0.48, 0.72)
	altar_pulse_mat.roughness = 0.30
	altar_pulse_mat.metallic = 0.45
	altar_ring_mesh.material_override = altar_pulse_mat
	altar_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(altar_ring_mesh)

## Builds chunked 3D Dark Sumi-e sculpted terrain directly from map_def.terrain.
## Standard arenas (<= 64 chunks) build immediately; large worlds (> 64 chunks, e.g. 1024m+)
## use a full-world base horizon plane + hysteresis camera-centered streaming LOD chunks
## so untouched 1024m+ maps instantiate in < 5ms with zero black holes at any altitude.
func _build_sculpted_terrain_chunks(floor_root: Node3D) -> void:
	var tf: TerrainHeightfield = map_def.terrain
	if tf == null or not tf.is_valid():
		return
	terrain_chunk_nodes.clear()
	terrain_chunk_lods.clear()
	var terrain_root := Node3D.new()
	terrain_root.name = "SculptedTerrain"
	floor_root.add_child(terrain_root)
	terrain_root_node = terrain_root

	var t_shader: Shader = load("res://shaders/sumie_terrain.gdshader") if ResourceLoader.exists("res://shaders/sumie_terrain.gdshader") else null
	if t_shader != null:
		terrain_shader_mat = ShaderMaterial.new()
		terrain_shader_mat.shader = t_shader
		terrain_shader_mat.set_shader_parameter("u_slope_heatmap_alpha", 0.0)
	else:
		terrain_shader_mat = null

	_terrain_chunks_x = ceili(float(tf.grid_w - 1) / float(TERRAIN_CHUNK_CELLS))
	_terrain_chunks_z = ceili(float(tf.grid_h - 1) / float(TERRAIN_CHUNK_CELLS))
	var total_chunks: int = _terrain_chunks_x * _terrain_chunks_z
	_terrain_streaming_enabled = total_chunks > TERRAIN_STREAMING_THRESHOLD_CHUNKS
	_terrain_last_focus = Vector2(1e9, 1e9)
	_terrain_last_view_dist = -1.0

	var hs: Vector2 = map_def.get_effective_half_size()
	if _terrain_streaming_enabled:
		# Per-chunk occupancy mask (FORMAT_R8: 1 byte per chunk, e.g. 64x64 = 4KB for 1024m map)
		# Cuts out materialized chunk footprints from TerrainBasePlane so sunken pits/rivers are never occluded.
		_terrain_chunk_mask_img = Image.create(_terrain_chunks_x, _terrain_chunks_z, false, Image.FORMAT_R8)
		_terrain_chunk_mask_img.fill(Color(0.0, 0.0, 0.0, 1.0))
		_terrain_chunk_mask_tex = ImageTexture.create_from_image(_terrain_chunk_mask_img)
		_terrain_chunk_mask_dirty = false
		if terrain_shader_mat != null:
			terrain_shader_mat.set_shader_parameter("u_chunk_mask_enabled", 1.0)
			terrain_shader_mat.set_shader_parameter("u_chunk_mask", _terrain_chunk_mask_tex)
			terrain_shader_mat.set_shader_parameter("u_terrain_origin", tf.origin)
			terrain_shader_mat.set_shader_parameter("u_chunk_world_size", float(TERRAIN_CHUNK_CELLS) * tf.cell_size)
			terrain_shader_mat.set_shader_parameter("u_chunk_grid_size", Vector2(float(_terrain_chunks_x), float(_terrain_chunks_z)))

		# Full-world flat base horizon plane using the same sumi-e terrain shader:
		# covers untouched flat regions across 1024m-4096m with 2 triangles and zero visual holes!
		terrain_base_plane = MeshInstance3D.new()
		terrain_base_plane.name = "TerrainBasePlane"
		terrain_base_plane.mesh = _build_flat_region_mesh(
			tf.origin.x, tf.origin.y,
			tf.origin.x + float(tf.grid_w - 1) * tf.cell_size,
			tf.origin.y + float(tf.grid_h - 1) * tf.cell_size,
			tf.base_height,
			tf.base_surface,
			tf.water_level,
			true
		)
		if terrain_shader_mat != null:
			terrain_base_plane.material_override = terrain_shader_mat
		terrain_base_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		terrain_root.add_child(terrain_base_plane)
		# Prime initial streaming around origin
		update_terrain_streaming(Vector2.ZERO, 160.0, 32)
	else:
		_terrain_chunk_mask_img = null
		_terrain_chunk_mask_tex = null
		_terrain_chunk_mask_dirty = false
		if terrain_shader_mat != null:
			terrain_shader_mat.set_shader_parameter("u_chunk_mask_enabled", 0.0)
		for cz in range(_terrain_chunks_z):
			for cx in range(_terrain_chunks_x):
				_spawn_or_update_terrain_chunk(tf, cx, cz, 1)

	# Water surface plane at tf.water_level for sunken basins
	terrain_water_mesh = MeshInstance3D.new()
	terrain_water_mesh.name = "TerrainWaterPlane"
	var wp := PlaneMesh.new()
	wp.size = Vector2(hs.x * 2.0, hs.y * 2.0)
	terrain_water_mesh.mesh = wp
	terrain_water_mesh.position = Vector3(0.0, tf.water_level, 0.0)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.06, 0.14, 0.19, 0.84)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.18
	wmat.metallic = 0.22
	terrain_water_mesh.material_override = wmat
	terrain_water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain_root.add_child(terrain_water_mesh)

func _set_chunk_mask_cell(cx: int, cz: int, occupied: bool) -> void:
	if _terrain_chunk_mask_img == null:
		return
	if cx < 0 or cz < 0 or cx >= _terrain_chunks_x or cz >= _terrain_chunks_z:
		return
	_terrain_chunk_mask_img.set_pixel(cx, cz, Color(1.0 if occupied else 0.0, 0.0, 0.0, 1.0))
	_terrain_chunk_mask_dirty = true

func _flush_chunk_mask_texture() -> void:
	if _terrain_chunk_mask_dirty and _terrain_chunk_mask_tex != null and _terrain_chunk_mask_img != null:
		_terrain_chunk_mask_tex.update(_terrain_chunk_mask_img)
		_terrain_chunk_mask_dirty = false

func _spawn_or_update_terrain_chunk(tf: TerrainHeightfield, cx: int, cz: int, lod_step: int) -> void:
	if terrain_root_node == null or not is_instance_valid(terrain_root_node):
		return
	var key := Vector2i(cx, cz)
	var mi: MeshInstance3D = terrain_chunk_nodes.get(key) as MeshInstance3D
	if mi == null or not is_instance_valid(mi):
		mi = MeshInstance3D.new()
		mi.name = "TerrainChunk_%d_%d" % [cx, cz]
		if terrain_shader_mat != null:
			mi.material_override = terrain_shader_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod_step == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		terrain_root_node.add_child(mi)
		terrain_chunk_nodes[key] = mi
	else:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod_step == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.mesh = _build_terrain_chunk_mesh(tf, cx, cz, lod_step)
	terrain_chunk_lods[key] = lod_step
	if _terrain_streaming_enabled:
		_set_chunk_mask_cell(cx, cz, true)

func _build_flat_region_mesh(wx0: float, wz0: float, wx1: float, wz1: float, h: float, surface_id: int, water_lvl: float, is_base_plane: bool = false) -> ArrayMesh:
	var submerge: float = clampf((water_lvl - h) / 1.5, 0.0, 1.0)
	var col := Color(
		1.0 if surface_id == TerrainHeightfield.SURFACE_GRASS else 0.0,
		1.0 if surface_id == TerrainHeightfield.SURFACE_DIRT else 0.0,
		1.0 if surface_id == TerrainHeightfield.SURFACE_ICE else 0.0,
		1.0 if surface_id == TerrainHeightfield.SURFACE_SHALLOW_WATER else 0.0
	)
	var w_wood: float = 1.0 if surface_id == TerrainHeightfield.SURFACE_WOOD else 0.0
	var uv_pack := Vector2(submerge, 1.0 if is_base_plane else 0.0)
	var uv2_pack := Vector2(w_wood, 0.0)
	var verts := PackedVector3Array([
		Vector3(wx0, h, wz0),
		Vector3(wx1, h, wz0),
		Vector3(wx0, h, wz1),
		Vector3(wx1, h, wz1),
	])
	var norms := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var cols := PackedColorArray([col, col, col, col])
	var uvs := PackedVector2Array([uv_pack, uv_pack, uv_pack, uv_pack])
	var uv2s := PackedVector2Array([uv2_pack, uv2_pack, uv2_pack, uv2_pack])
	var indices := PackedInt32Array([0, 1, 3, 0, 3, 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

func _build_terrain_chunk_mesh(tf: TerrainHeightfield, cx: int, cz: int, lod_step: int = 1) -> ArrayMesh:
	var x0: int = cx * TERRAIN_CHUNK_CELLS
	var z0: int = cz * TERRAIN_CHUNK_CELLS
	var x1: int = mini(tf.grid_w - 1, x0 + TERRAIN_CHUNK_CELLS)
	var z1: int = mini(tf.grid_h - 1, z0 + TERRAIN_CHUNK_CELLS)

	# Ultra-fast 2-triangle quad when this chunk has zero sculpted/painted pages
	if tf.is_region_flat(x0, z0, x1, z1):
		var p0: Vector2 = tf.grid_to_world(x0, z0)
		var p1: Vector2 = tf.grid_to_world(x1, z1)
		return _build_flat_region_mesh(p0.x, p0.y, p1.x, p1.y, tf.base_height, tf.base_surface, tf.water_level, false)

	var step: int = maxi(1, lod_step)
	var xs: PackedInt32Array = PackedInt32Array()
	var gx_cur: int = x0
	while gx_cur < x1:
		xs.append(gx_cur)
		gx_cur += step
	xs.append(x1)

	var zs: PackedInt32Array = PackedInt32Array()
	var gz_cur: int = z0
	while gz_cur < z1:
		zs.append(gz_cur)
		gz_cur += step
	zs.append(z1)

	var vw: int = xs.size()
	var vh: int = zs.size()
	var vcount: int = vw * vh

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	verts.resize(vcount)
	norms.resize(vcount)
	cols.resize(vcount)
	uvs.resize(vcount)
	uv2s.resize(vcount)

	var max_slope: float = maxf(0.05, tf.get_max_walkable_slope_rad())
	var vi: int = 0
	for iz in range(vh):
		var gz: int = zs[iz]
		for ix in range(vw):
			var gx: int = xs[ix]
			var wp: Vector2 = tf.grid_to_world(gx, gz)
			var h: float = tf.get_vertex_height(gx, gz)
			var grad: Vector2 = tf.get_vertex_gradient_fast(gx, gz)
			var n: Vector3 = Vector3(-grad.x, 1.0, -grad.y).normalized()
			var slope_rad: float = atan(grad.length())
			var steep_ratio: float = clampf(slope_rad / max_slope, 0.0, 1.5)
			var submerge: float = clampf((tf.water_level - h) / 1.5, 0.0, 1.0)
			var sid: int = tf.get_vertex_surface(gx, gz)
			verts[vi] = Vector3(wp.x, h, wp.y)
			norms[vi] = n
			cols[vi] = Color(
				1.0 if sid == TerrainHeightfield.SURFACE_GRASS else 0.0,
				1.0 if sid == TerrainHeightfield.SURFACE_DIRT else 0.0,
				1.0 if sid == TerrainHeightfield.SURFACE_ICE else 0.0,
				1.0 if sid == TerrainHeightfield.SURFACE_SHALLOW_WATER else 0.0
			)
			uvs[vi] = Vector2(submerge, 0.0)
			uv2s[vi] = Vector2(1.0 if sid == TerrainHeightfield.SURFACE_WOOD else 0.0, steep_ratio)
			vi += 1

	var indices := PackedInt32Array()
	var cell_count: int = (vw - 1) * (vh - 1)
	indices.resize(cell_count * 6)
	var ii: int = 0
	for lz in range(vh - 1):
		var row0: int = lz * vw
		var row1: int = (lz + 1) * vw
		for lx in range(vw - 1):
			var i00: int = row0 + lx
			var i10: int = row0 + lx + 1
			var i01: int = row1 + lx
			var i11: int = row1 + lx + 1
			indices[ii] = i00
			indices[ii + 1] = i10
			indices[ii + 2] = i11
			indices[ii + 3] = i00
			indices[ii + 4] = i11
			indices[ii + 5] = i01
			ii += 6

	# For coarse LOD chunks (step > 1), append downward perimeter skirts to hide T-junction seams against finer neighbors
	if step > 1 and vw >= 2 and vh >= 2:
		var skirt_drop: float = maxf(0.45, tf.cell_size * float(step) * 0.65)
		var border_edges: Array[Array] = []
		# Top edge (iz=0, ix=0..vw-1, outward -Z)
		var top_e: Array[int] = []
		for ix in range(vw): top_e.append(ix)
		border_edges.append(top_e)
		# Right edge (ix=vw-1, iz=0..vh-1, outward +X)
		var right_e: Array[int] = []
		for iz in range(vh): right_e.append(iz * vw + (vw - 1))
		border_edges.append(right_e)
		# Bottom edge (iz=vh-1, ix=vw-1..0, outward +Z)
		var bot_e: Array[int] = []
		for ix in range(vw - 1, -1, -1): bot_e.append((vh - 1) * vw + ix)
		border_edges.append(bot_e)
		# Left edge (ix=0, iz=vh-1..0, outward -X)
		var left_e: Array[int] = []
		for iz in range(vh - 1, -1, -1): left_e.append(iz * vw)
		border_edges.append(left_e)

		for edge: Array in border_edges:
			var base_s: int = verts.size()
			for k in range(edge.size()):
				var src_i: int = int(edge[k])
				var sv: Vector3 = verts[src_i]
				verts.append(Vector3(sv.x, sv.y - skirt_drop, sv.z))
				norms.append(norms[src_i])
				cols.append(cols[src_i])
				uvs.append(uvs[src_i])
				uv2s.append(uv2s[src_i])
			for k in range(edge.size() - 1):
				var t0: int = int(edge[k])
				var t1: int = int(edge[k + 1])
				var b0: int = base_s + k
				var b1: int = base_s + k + 1
				indices.append(t0); indices.append(b0); indices.append(b1)
				indices.append(t0); indices.append(b1); indices.append(t1)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

## Camera-centered hysteresis streaming + LOD updater for large worlds (> 64 chunks).
## Only materializes sculpted/painted chunks near focus (untouched flat ground is covered by TerrainBasePlane).
func update_terrain_streaming(focus_2d: Vector2, view_distance: float = 160.0, max_builds_per_frame: int = 4) -> int:
	if not _terrain_streaming_enabled or map_def == null or map_def.terrain == null or not map_def.terrain.is_valid():
		return 0
	var tf: TerrainHeightfield = map_def.terrain
	var chunk_world_sz: float = float(TERRAIN_CHUNK_CELLS) * tf.cell_size
	if chunk_world_sz <= 0.01:
		return 0

	var f_grid: Vector2 = tf.world_to_grid_f(focus_2d)
	var center_cx: int = clampi(int(floor(f_grid.x / float(TERRAIN_CHUNK_CELLS))), 0, _terrain_chunks_x - 1)
	var center_cz: int = clampi(int(floor(f_grid.y / float(TERRAIN_CHUNK_CELLS))), 0, _terrain_chunks_z - 1)
	var alloc_pages: int = tf.get_allocated_page_count()
	if (
		_terrain_stream_settled
		and center_cx == _last_stream_chunk.x
		and center_cz == _last_stream_chunk.y
		and absf(view_distance - _last_stream_view_dist) <= 1.0
		and alloc_pages == _last_stream_alloc_pages
	):
		return 0

	var lod0_r: int = clampi(int(ceilf(maxf(80.0, view_distance * 0.85) / chunk_world_sz)), 2, 5)
	var lod1_r: int = clampi(int(ceilf(maxf(180.0, view_distance * 1.65) / chunk_world_sz)), lod0_r + 1, 9)
	var lod2_r: int = clampi(int(ceilf(maxf(380.0, view_distance * 2.8) / chunk_world_sz)), lod1_r + 1, 16)
	var unload_r: int = lod2_r + 2 # Hysteresis margin prevents boundary thrashing

	# 1. Unload chunks outside hysteresis radius
	var to_unload: Array[Vector2i] = []
	for key: Vector2i in terrain_chunk_nodes.keys():
		var cheb: int = maxi(absi(key.x - center_cx), absi(key.y - center_cz))
		if cheb > unload_r:
			to_unload.append(key)
	for key: Vector2i in to_unload:
		var mi: MeshInstance3D = terrain_chunk_nodes[key] as MeshInstance3D
		if mi != null and is_instance_valid(mi):
			if mi.get_parent() != null:
				mi.get_parent().remove_child(mi)
			mi.free()
		terrain_chunk_nodes.erase(key)
		terrain_chunk_lods.erase(key)
		_set_chunk_mask_cell(key.x, key.y, false)

	# 2. Stream in / update LOD for non-flat sculpted chunks within lod2_r (budgeted per frame)
	if alloc_pages == 0:
		_flush_chunk_mask_texture()
		_last_stream_chunk = Vector2i(center_cx, center_cz)
		_last_stream_view_dist = view_distance
		_last_stream_alloc_pages = 0
		_terrain_stream_settled = true
		return 0

	var builds: int = 0
	var cx_min: int = maxi(0, center_cx - lod2_r)
	var cx_max: int = mini(_terrain_chunks_x - 1, center_cx + lod2_r)
	var cz_min: int = maxi(0, center_cz - lod2_r)
	var cz_max: int = mini(_terrain_chunks_z - 1, center_cz + lod2_r)

	for cz in range(cz_min, cz_max + 1):
		for cx in range(cx_min, cx_max + 1):
			var x0: int = cx * TERRAIN_CHUNK_CELLS
			var z0: int = cz * TERRAIN_CHUNK_CELLS
			var x1: int = mini(tf.grid_w - 1, x0 + TERRAIN_CHUNK_CELLS)
			var z1: int = mini(tf.grid_h - 1, z0 + TERRAIN_CHUNK_CELLS)
			if tf.is_region_flat(x0, z0, x1, z1):
				continue
			var cheb: int = maxi(absi(cx - center_cx), absi(cz - center_cz))
			var want_lod: int = 1 if cheb <= lod0_r else (2 if cheb <= lod1_r else 4)
			var key := Vector2i(cx, cz)
			var cur_lod: int = int(terrain_chunk_lods.get(key, -1))
			if cur_lod != want_lod:
				_spawn_or_update_terrain_chunk(tf, cx, cz, want_lod)
				builds += 1
				if builds >= max_builds_per_frame:
					_terrain_stream_settled = false
					_flush_chunk_mask_texture()
					return builds
	_last_stream_chunk = Vector2i(center_cx, center_cz)
	_last_stream_view_dist = view_distance
	_last_stream_alloc_pages = alloc_pages
	_terrain_stream_settled = true
	_flush_chunk_mask_texture()
	return builds

## Rebuilds only the TerrainChunks overlapped by dirty_rect (grid vertex coords) for 60 FPS brush sculpting.
func update_terrain_region(dirty_rect: Rect2i) -> int:
	if map_def == null or map_def.terrain == null or not map_def.terrain.is_valid():
		return 0
	if dirty_rect.size.x <= 0 or dirty_rect.size.y <= 0:
		return 0
	var tf: TerrainHeightfield = map_def.terrain
	# Expand by 1 vertex for central-difference normal neighbors
	var gx0: int = maxi(0, dirty_rect.position.x - 1)
	var gz0: int = maxi(0, dirty_rect.position.y - 1)
	var gx1: int = mini(tf.grid_w - 1, dirty_rect.end.x + 1)
	var gz1: int = mini(tf.grid_h - 1, dirty_rect.end.y + 1)
	var cx0: int = gx0 / TERRAIN_CHUNK_CELLS
	var cz0: int = gz0 / TERRAIN_CHUNK_CELLS
	var cx1: int = gx1 / TERRAIN_CHUNK_CELLS
	var cz1: int = gz1 / TERRAIN_CHUNK_CELLS
	var updated: int = 0
	for cz in range(cz0, cz1 + 1):
		for cx in range(cx0, cx1 + 1):
			var key := Vector2i(cx, cz)
			if terrain_chunk_nodes.has(key):
				var cur_lod: int = int(terrain_chunk_lods.get(key, 1))
				_spawn_or_update_terrain_chunk(tf, cx, cz, cur_lod)
				updated += 1
			elif _terrain_streaming_enabled:
				# Sculpting a previously untouched flat chunk materializes it immediately at LOD0!
				_spawn_or_update_terrain_chunk(tf, cx, cz, 1)
				updated += 1
	_terrain_stream_settled = false
	_flush_chunk_mask_texture()
	return updated

## Rebuilds ONLY currently materialized chunks (never forces untouched flat streaming chunks to materialize).
func update_all_materialized_chunks() -> int:
	if map_def == null or map_def.terrain == null or not map_def.terrain.is_valid():
		return 0
	var tf: TerrainHeightfield = map_def.terrain
	var updated: int = 0
	for key: Vector2i in terrain_chunk_nodes.keys():
		var cur_lod: int = int(terrain_chunk_lods.get(key, 1))
		_spawn_or_update_terrain_chunk(tf, key.x, key.y, cur_lod)
		updated += 1
	_terrain_stream_settled = false
	_flush_chunk_mask_texture()
	return updated

func set_slope_heatmap_alpha(alpha: float) -> void:
	if terrain_shader_mat != null:
		terrain_shader_mat.set_shader_parameter("u_slope_heatmap_alpha", clampf(alpha, 0.0, 1.0))

func has_terrain_shader() -> bool:
	return terrain_shader_mat != null

func set_editor_brush_preview(
	active: bool,
	center_2d: Vector2 = Vector2.ZERO,
	radius: float = 3.0,
	falloff: StringName = TerrainHeightfield.FALLOFF_SMOOTH,
	col: Color = Color(0.95, 0.80, 0.34),
	mirror_active: bool = false,
	mirror_2d: Vector2 = Vector2.ZERO,
	extra_mirrors: Array[Vector2] = []
) -> void:
	if terrain_shader_mat == null:
		return
	terrain_shader_mat.set_shader_parameter("u_brush_active", 1.0 if active else 0.0)
	if not active:
		terrain_shader_mat.set_shader_parameter("u_brush_mirror_count", 0)
		return
	var ftype: int = 0
	match falloff:
		TerrainHeightfield.FALLOFF_GAUSSIAN: ftype = 1
		TerrainHeightfield.FALLOFF_LINEAR: ftype = 2
		TerrainHeightfield.FALLOFF_FLAT: ftype = 3
		_: ftype = 0
	terrain_shader_mat.set_shader_parameter("u_brush_center", center_2d)
	terrain_shader_mat.set_shader_parameter("u_brush_radius", maxf(0.25, radius))
	terrain_shader_mat.set_shader_parameter("u_brush_falloff_type", ftype)
	terrain_shader_mat.set_shader_parameter("u_brush_color", Vector3(col.r, col.g, col.b))
	var m_pts: Array[Vector2] = []
	if not extra_mirrors.is_empty():
		for mp: Vector2 in extra_mirrors:
			m_pts.append(mp)
	elif mirror_active:
		m_pts.append(mirror_2d)
	var m_cnt: int = mini(3, m_pts.size())
	terrain_shader_mat.set_shader_parameter("u_brush_mirror_count", m_cnt)
	if m_cnt >= 1:
		terrain_shader_mat.set_shader_parameter("u_brush_mirror_0", m_pts[0])
	if m_cnt >= 2:
		terrain_shader_mat.set_shader_parameter("u_brush_mirror_1", m_pts[1])
	if m_cnt >= 3:
		terrain_shader_mat.set_shader_parameter("u_brush_mirror_2", m_pts[2])

func _build_floor_shrine(floor_root: Node3D) -> void:
	var hs: Vector2 = map_def.get_effective_half_size()
	var h: float = maxf(hs.x, hs.y)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "CourtyardFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(hs.x * 2.0, hs.y * 2.0)
	floor_mesh.mesh = plane
	var tile_tex := _load_tex("res://assets/textures/stone_floor_albedo.png")
	var tile_nrm := _load_tex("res://assets/textures/stone_floor_normal.png")
	var tile_rough := _load_tex("res://assets/textures/stone_floor_roughness.png")
	var floor_shader: Shader = load("res://shaders/sumie_floor.gdshader") if ResourceLoader.exists("res://shaders/sumie_floor.gdshader") else null
	if floor_shader != null and tile_tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = floor_shader
		sm.set_shader_parameter("albedo_tex", tile_tex)
		if tile_nrm != null: sm.set_shader_parameter("normal_tex", tile_nrm)
		if tile_rough != null: sm.set_shader_parameter("roughness_tex", tile_rough)
		sm.set_shader_parameter("tile_repeat", 4.5 * (h / 12.0))
		sm.set_shader_parameter("normal_strength", 1.05)
		sm.set_shader_parameter("arena_half_extent", h)
		sm.set_shader_parameter("tint_color", Color(0.95, 0.98, 1.02, 1.0))
		sm.set_shader_parameter("moss_color", Color(0.11, 0.21, 0.15, 1.0))
		sm.set_shader_parameter("moss_strength", 0.44)
		sm.set_shader_parameter("puddle_strength", 0.62)
		floor_mesh.material_override = sm
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(floor_mesh)

	var outer_ground := MeshInstance3D.new()
	outer_ground.name = "OuterGround"
	var outer_plane := PlaneMesh.new()
	outer_plane.size = Vector2(maxf(76.0, hs.x * 3.4), maxf(76.0, hs.y * 3.4))
	outer_ground.mesh = outer_plane
	outer_ground.position = Vector3(0.0, -0.08, 0.0)
	var outer_mat := StandardMaterial3D.new()
	var gravel_tex := _load_tex("res://assets/textures/outer_gravel_albedo.png")
	if gravel_tex != null:
		outer_mat.albedo_texture = gravel_tex
		outer_mat.albedo_color = Color(0.82, 0.86, 0.94, 1.0)
		outer_mat.uv1_scale = Vector3(14.0, 14.0, 1.0)
	outer_mat.roughness = 0.94
	outer_ground.material_override = outer_mat
	outer_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(outer_ground)

	var path_mat := StandardMaterial3D.new()
	var path_tex := _load_tex("res://assets/textures/stone_path_albedo.png")
	var path_nrm := _load_tex("res://assets/textures/stone_path_normal.png")
	if path_tex != null:
		path_mat.albedo_texture = path_tex
		path_mat.uv1_scale = Vector3(1.0, 2.2, 1.0)
	if path_nrm != null:
		path_mat.normal_enabled = true; path_mat.normal_texture = path_nrm; path_mat.normal_scale = 1.05
	path_mat.roughness = 0.72
	for z_sign: float in [-1.0, 1.0]:
		var strip := MeshInstance3D.new()
		var pm := PlaneMesh.new(); pm.size = Vector2(2.45, 5.8)
		strip.mesh = pm
		strip.position = Vector3(0.0, 0.012, z_sign * 8.65)
		strip.material_override = path_mat
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		floor_root.add_child(strip)

	var curb_mat := StandardMaterial3D.new()
	curb_mat.albedo_color = Color(0.18, 0.20, 0.24, 1.0); curb_mat.roughness = 0.85
	for side: float in [-1.0, 1.0]:
		_add_decor_box(floor_root, Vector3(0.0, 0.025, side * (h - 0.16)), Vector3(h * 2.0, 0.05, 0.30), curb_mat, false)
		_add_decor_box(floor_root, Vector3(side * (h - 0.16), 0.025, 0.0), Vector3(0.30, 0.05, h * 2.0 - 0.6), curb_mat, false)

	var single_leaf := _load_tex("res://assets/textures/maple_leaf_single.png")
	if single_leaf != null:
		var leaf_floor_mat := StandardMaterial3D.new()
		leaf_floor_mat.albedo_texture = single_leaf
		leaf_floor_mat.albedo_color = Color(0.85, 0.72, 0.68, 0.92)
		leaf_floor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		leaf_floor_mat.alpha_scissor_threshold = 0.35
		var lq := PlaneMesh.new(); lq.size = Vector2(0.36, 0.36)
		var rng := RandomNumberGenerator.new(); rng.seed = 4096
		var leaf_xforms: Array[Transform3D] = []
		for cc: Vector2 in [Vector2(-10.2, -10.2), Vector2(10.2, -10.2), Vector2(-10.2, 10.2), Vector2(10.2, 10.2), Vector2(-10.8, -1.5), Vector2(10.8, 1.2)]:
			for _k in range(4):
				var p2 := cc + Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.4, 1.4))
				var pos := Vector3(clampf(p2.x, -h + 0.6, h - 0.6), 0.016, clampf(p2.y, -h + 0.6, h - 0.6))
				var sc: float = rng.randf_range(0.75, 1.25)
				var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, 1.0, sc))
				leaf_xforms.append(Transform3D(b, pos))
		_add_multimesh_batch(floor_root, "ShrineFloorLeavesBatch", lq, leaf_floor_mat, leaf_xforms, false)

func _build_floor_shoji_manor(floor_root: Node3D) -> void:
	var hs: Vector2 = map_def.get_effective_half_size()
	# 1. Warm woven Tatami & dark lacquer wood engawa floor (ZERO stone bricks!)
	var tatami_mi := MeshInstance3D.new()
	tatami_mi.name = "TatamiMansionFloor"
	var pm := PlaneMesh.new()
	pm.size = hs * 2.0
	tatami_mi.mesh = pm
	var t_shader: Shader = load("res://shaders/sumie_tatami.gdshader") if ResourceLoader.exists("res://shaders/sumie_tatami.gdshader") else null
	if t_shader != null:
		var tsm := ShaderMaterial.new()
		tsm.shader = t_shader
		tsm.set_shader_parameter("arena_half_size", hs)
		tatami_mi.material_override = tsm
	else:
		var tfb := StandardMaterial3D.new()
		tfb.albedo_color = Color(0.42, 0.35, 0.21, 1.0)
		tatami_mi.material_override = tfb
	tatami_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(tatami_mi)

	# 2. Dark night Edo mansion surrounding roof eaves & dark garden floor (replaces Zen gravel!)
	var outer := MeshInstance3D.new()
	outer.name = "ManorOuterVoid"
	var opm := PlaneMesh.new(); opm.size = Vector2(76.0, 76.0)
	outer.mesh = opm
	outer.position = Vector3(0.0, -0.15, 0.0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.055, 0.042, 0.036, 1.0)
	omat.roughness = 0.92
	outer.material_override = omat
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(outer)

	# 3. Dark raised wooden sliding-door tracks on the floor beneath all 8 Shoji doors
	var track_mat := StandardMaterial3D.new()
	track_mat.albedo_color = Color(0.09, 0.055, 0.042, 1.0)
	track_mat.roughness = 0.65
	for bw: Dictionary in map_def.breakable_walls:
		var bc: Vector2 = bw["center"]
		var bsz: Vector2 = bw["size"]
		_add_decor_box(floor_root, Vector3(bc.x, 0.015, bc.y), Vector3(bsz.x + 0.14, 0.03, bsz.y + 0.14), track_mat, false)

func _build_floor_abyss_bridges(floor_root: Node3D) -> void:
	# 1. ENDLESS DARK FLOWING RIVER covering the entire 76x76m world (NO stone courtyard, NO Zen gravel!)
	var river_mi := MeshInstance3D.new()
	river_mi.name = "EndlessAbyssRiver"
	var rpm := PlaneMesh.new()
	rpm.size = Vector2(76.0, 76.0)
	river_mi.mesh = rpm
	river_mi.position = Vector3(0.0, -0.22, 0.0)
	var water_shader: Shader = load("res://shaders/sumie_water.gdshader") if ResourceLoader.exists("res://shaders/sumie_water.gdshader") else null
	if water_shader != null:
		var wsm := ShaderMaterial.new()
		wsm.shader = water_shader
		wsm.set_shader_parameter("deep_color", Color(0.020, 0.068, 0.088, 1.0))
		wsm.set_shader_parameter("shallow_color", Color(0.055, 0.155, 0.175, 1.0))
		wsm.set_shader_parameter("ripple_color", Color(0.38, 0.68, 0.76, 1.0))
		wsm.set_shader_parameter("edge_foam_color", Color(0.18, 0.34, 0.38, 1.0))
		wsm.set_shader_parameter("shore_rim_strength", 0.0)
		river_mi.material_override = wsm
	else:
		var wfb := StandardMaterial3D.new()
		wfb.albedo_color = Color(0.03, 0.10, 0.13, 1.0)
		river_mi.material_override = wfb
	river_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(river_mi)

	# 2. Suspended Crimson-Lacquer & Dark-Cedar Timber Bridge Decks (matching exact dry walkways 1:1!)
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.24, 0.15, 0.11, 1.0)
	var path_nrm := _load_tex("res://assets/textures/stone_path_normal.png")
	if path_nrm != null:
		deck_mat.normal_enabled = true; deck_mat.normal_texture = path_nrm; deck_mat.normal_scale = 0.85
	deck_mat.roughness = 0.66

	var island_deck_mat := StandardMaterial3D.new()
	island_deck_mat.albedo_color = Color(0.28, 0.19, 0.14, 1.0)
	if path_nrm != null:
		island_deck_mat.normal_enabled = true; island_deck_mat.normal_texture = path_nrm; island_deck_mat.normal_scale = 0.90
	island_deck_mat.roughness = 0.60

	var lacquer_rail_mat := StandardMaterial3D.new()
	lacquer_rail_mat.albedo_color = Color(0.68, 0.18, 0.13, 1.0)
	lacquer_rail_mat.roughness = 0.42
	lacquer_rail_mat.metallic = 0.12

	var dark_piling_mat := StandardMaterial3D.new()
	dark_piling_mat.albedo_color = Color(0.10, 0.07, 0.06, 1.0)
	dark_piling_mat.roughness = 0.85

	var seam_mat := StandardMaterial3D.new()
	seam_mat.albedo_color = Color(0.09, 0.055, 0.042, 1.0)
	seam_mat.roughness = 0.90

	# Exact dry bridge deck segments (leaving 4 giant open 6.4x4.0m river bays untouched!)
	# West Pier: x in [-14.0, -9.8], z in [-8.5, 8.5]
	_add_decor_box(floor_root, Vector3(-11.9, -0.06, 0.0), Vector3(4.2, 0.16, 17.0), deck_mat, true)
	# East Pier: x in [9.8, 14.0], z in [-8.5, 8.5]
	_add_decor_box(floor_root, Vector3(11.9, -0.06, 0.0), Vector3(4.2, 0.16, 17.0), deck_mat, true)
	# North Long Bridge: x in [-9.8, 9.8], z in [-8.5, -5.7]
	_add_decor_box(floor_root, Vector3(0.0, -0.06, -7.1), Vector3(19.6, 0.16, 2.8), deck_mat, true)
	# South Long Bridge: x in [-9.8, 9.8], z in [5.7, 8.5]
	_add_decor_box(floor_root, Vector3(0.0, -0.06, 7.1), Vector3(19.6, 0.16, 2.8), deck_mat, true)
	# Central Main Bridge: x in [-9.8, 9.8], z in [-1.7, 1.7]
	_add_decor_box(floor_root, Vector3(0.0, -0.055, 0.0), Vector3(19.6, 0.16, 3.4), deck_mat, true)
	# Central Water Pavilion Island: x in [-3.4, 3.4], z in [-5.7, 5.7]
	_add_decor_box(floor_root, Vector3(0.0, -0.05, 0.0), Vector3(6.8, 0.17, 11.4), island_deck_mat, true)

	# Plank seam ribs along the 3 long bridges (A3 MultiMesh batched)
	var seam_xforms: Array[Transform3D] = []
	for xp in range(-9, 10):
		if absf(float(xp)) > 3.5:
			seam_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.06, 0.008, 2.7)), Vector3(float(xp), 0.026, -7.1)))
			seam_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.06, 0.008, 2.7)), Vector3(float(xp), 0.026, 7.1)))
			seam_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.06, 0.008, 3.3)), Vector3(float(xp), 0.028, 0.0)))
	var seam_unit_box := BoxMesh.new()
	seam_unit_box.size = Vector3.ONE
	_add_multimesh_batch(floor_root, "BridgePlankSeamsBatch", seam_unit_box, seam_mat, seam_xforms, false)

	# Low decorative vermilion bridge railings (height 0.28m — clearly below y=1.0m projectiles!)
	# Outer bridge perimeter rails (North z=-8.5, South z=8.5, West x=-14, East x=14)
	_add_decor_box(floor_root, Vector3(0.0, 0.15, -8.52), Vector3(28.2, 0.22, 0.14), lacquer_rail_mat, false)
	_add_decor_box(floor_root, Vector3(0.0, 0.15, 8.52), Vector3(28.2, 0.22, 0.14), lacquer_rail_mat, false)
	_add_decor_box(floor_root, Vector3(-14.02, 0.15, 0.0), Vector3(0.14, 0.22, 17.1), lacquer_rail_mat, false)
	_add_decor_box(floor_root, Vector3(14.02, 0.15, 0.0), Vector3(0.14, 0.22, 17.1), lacquer_rail_mat, false)

	# Low vermilion railings framing each of the 4 giant river bays + floating water lanterns!
	var pad_mat := StandardMaterial3D.new(); pad_mat.albedo_color = Color(0.10, 0.28, 0.19, 1.0); pad_mat.roughness = 0.72
	var blos_mat := StandardMaterial3D.new(); blos_mat.albedo_color = Color(0.96, 0.86, 0.88, 1.0); blos_mat.emission_enabled = true; blos_mat.emission = Color(0.88, 0.68, 0.74); blos_mat.emission_energy_multiplier = 0.45
	var lglow_mat := StandardMaterial3D.new(); lglow_mat.albedo_color = Color(1.0, 0.86, 0.50, 1.0); lglow_mat.emission_enabled = true; lglow_mat.emission = Color(1.0, 0.68, 0.28); lglow_mat.emission_energy_multiplier = 3.2

	for idx in range(map_def.water_zones.size()):
		var wz: Dictionary = map_def.water_zones[idx]
		var wc: Vector2 = wz["center"]
		var wsz: Vector2 = wz["size"]
		var hx: float = wsz.x * 0.5
		var hz: float = wsz.y * 0.5
		_add_decor_box(floor_root, Vector3(wc.x, 0.14, wc.y - hz), Vector3(wsz.x + 0.14, 0.20, 0.12), lacquer_rail_mat, false)
		_add_decor_box(floor_root, Vector3(wc.x, 0.14, wc.y + hz), Vector3(wsz.x + 0.14, 0.20, 0.12), lacquer_rail_mat, false)
		_add_decor_box(floor_root, Vector3(wc.x - hx, 0.14, wc.y), Vector3(0.12, 0.20, wsz.y + 0.14), lacquer_rail_mat, false)
		_add_decor_box(floor_root, Vector3(wc.x + hx, 0.14, wc.y), Vector3(0.12, 0.20, wsz.y + 0.14), lacquer_rail_mat, false)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_add_decor_box(floor_root, Vector3(wc.x + sx * hx, 0.20, wc.y + sz * hz), Vector3(0.22, 0.42, 0.22), lacquer_rail_mat, false)
				_add_decor_cyl(floor_root, Vector3(wc.x + sx * hx, -0.35, wc.y + sz * hz), 0.16, 0.6, dark_piling_mat, 8)
		var bay_decor := ShrineMeshKit.build_lotus_pond_decor(wsz, pad_mat, blos_mat, lglow_mat, dark_piling_mat, 910 + idx * 23)
		bay_decor.position = Vector3(wc.x, -0.20, wc.y)
		floor_root.add_child(bay_decor)
		var wl := OmniLight3D.new()
		wl.position = Vector3(wc.x, 0.75, wc.y)
		wl.light_color = Color(1.0, 0.74, 0.38, 1.0)
		wl.light_energy = 2.0
		wl.omni_range = 8.0
		wl.omni_attenuation = 1.25
		wl.shadow_enabled = false
		wl.set_meta("base_energy", 2.0)
		floor_root.add_child(wl)
		lantern_lights.append(wl)

func _build_floor_frozen_lake(floor_root: Node3D) -> void:
	var r: float = map_def.circle_radius
	# 1. TRUE CIRCULAR CRACKED GLACIAL ICE LAKE (zero square courtyard, zero stone tiles!)
	var lake_mi := MeshInstance3D.new()
	lake_mi.name = "CircularFrozenLake"
	var cm := CylinderMesh.new()
	cm.top_radius = r + 0.25
	cm.bottom_radius = r + 0.35
	cm.height = 0.08
	cm.radial_segments = 64
	lake_mi.mesh = cm
	lake_mi.position = Vector3(0.0, -0.04, 0.0)
	var ice_shader: Shader = load("res://shaders/sumie_ice.gdshader") if ResourceLoader.exists("res://shaders/sumie_ice.gdshader") else null
	if ice_shader != null:
		var ism := ShaderMaterial.new()
		ism.shader = ice_shader
		ism.set_shader_parameter("lake_radius", r)
		lake_mi.material_override = ism
	else:
		var ifb := StandardMaterial3D.new()
		ifb.albedo_color = Color(0.14, 0.28, 0.42, 1.0)
		ifb.roughness = 0.14
		lake_mi.material_override = ifb
	lake_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(lake_mi)

	# 2. Dark snow-covered rocky alpine basin surrounding the circular ice lake
	var outer := MeshInstance3D.new()
	outer.name = "AlpineSnowBasin"
	var opm := PlaneMesh.new(); opm.size = Vector2(76.0, 76.0)
	outer.mesh = opm
	outer.position = Vector3(0.0, -0.14, 0.0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.13, 0.16, 0.22, 1.0)
	omat.roughness = 0.94
	outer.material_override = omat
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(outer)

	# 3. 4 Irregular Snow-Covered Grip Islands (matching grip_zones 1:1 so players clearly see where instant traction is!)
	var snow_grip_mat := StandardMaterial3D.new()
	snow_grip_mat.albedo_color = Color(0.56, 0.62, 0.70, 1.0)
	snow_grip_mat.roughness = 0.90
	var rock_rim_mat := StandardMaterial3D.new()
	rock_rim_mat.albedo_color = Color(0.20, 0.24, 0.30, 1.0)
	rock_rim_mat.roughness = 0.92
	for gi in range(map_def.grip_zones.size()):
		var gz: Dictionary = map_def.grip_zones[gi]
		var gc: Vector2 = gz["center"]
		var gr: float = float(gz["radius"])
		var rim_mi := MeshInstance3D.new()
		var rcm := CylinderMesh.new()
		rcm.top_radius = gr * 1.02; rcm.bottom_radius = gr * 1.08; rcm.height = 0.03; rcm.radial_segments = 16
		rim_mi.mesh = rcm
		rim_mi.position = Vector3(gc.x, 0.008, gc.y)
		rim_mi.material_override = rock_rim_mat
		rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		floor_root.add_child(rim_mi)

		var patch := MeshInstance3D.new()
		var pcm := CylinderMesh.new()
		pcm.top_radius = gr * 0.94; pcm.bottom_radius = gr * 0.98; pcm.height = 0.025; pcm.radial_segments = 16
		patch.mesh = pcm
		patch.position = Vector3(gc.x, 0.018, gc.y)
		patch.material_override = snow_grip_mat
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		floor_root.add_child(patch)

func _build_floor_gale_canyon(floor_root: Node3D) -> void:
	var hs: Vector2 = map_def.get_effective_half_size()
	# 1. Wide 28x18m wind-scoured rust-slate canyon sandstone floor with live wind streak shader!
	var can_mi := MeshInstance3D.new()
	can_mi.name = "GaleCanyonFloor"
	var pm := PlaneMesh.new()
	pm.size = hs * 2.0
	can_mi.mesh = pm
	var c_shader: Shader = load("res://shaders/sumie_canyon.gdshader") if ResourceLoader.exists("res://shaders/sumie_canyon.gdshader") else null
	if c_shader != null:
		canyon_floor_mat = ShaderMaterial.new()
		canyon_floor_mat.shader = c_shader
		canyon_floor_mat.set_shader_parameter("arena_half_size", hs)
		canyon_floor_mat.set_shader_parameter("wind_dir", Vector2(0.0, 1.0))
		canyon_floor_mat.set_shader_parameter("wind_visual_intensity", 0.0)
		can_mi.material_override = canyon_floor_mat
	else:
		var cfb := StandardMaterial3D.new()
		cfb.albedo_color = Color(0.28, 0.18, 0.15, 1.0)
		can_mi.material_override = cfb
	can_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(can_mi)

	# 2. Deep shadowy canyon gorge abyss outside the pass (zero Zen gravel!)
	var abyss := MeshInstance3D.new()
	abyss.name = "CanyonGorgeDepths"
	var apm := PlaneMesh.new(); apm.size = Vector2(84.0, 84.0)
	abyss.mesh = apm
	abyss.position = Vector3(0.0, -1.2, 0.0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.08, 0.045, 0.042, 1.0)
	amat.roughness = 0.96
	abyss.material_override = amat
	abyss.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(abyss)

# ==============================================================================
# 3. WALLS, BREAKABLE SHOJI DOORS & INTERIOR OBSTACLES
# ==============================================================================

func _build_walls_and_obstacles(include_outer_walls: bool = true) -> void:
	var solids := Node3D.new()
	solids.name = "SolidWalls"
	add_child(solids)

	var hs: Vector2 = map_def.get_effective_half_size()
	var wt: float = map_def.wall_thickness
	var wh: float = map_def.obstacle_height
	var theme: StringName = map_def.theme_id

	var refl_mat := _make_reflective_mat()
	var gold_trim_mat := _make_gold_trim_mat()
	var pillar_crest_mat := _make_pillar_crest_mat()
	var abs_mat := _make_absorbing_mat()
	var roof_mat := _make_roof_material()

	var dark_wood_mat := StandardMaterial3D.new()
	dark_wood_mat.albedo_color = Color(0.13, 0.08, 0.065, 1.0)
	dark_wood_mat.roughness = 0.72

	var lacquer_red_mat := StandardMaterial3D.new()
	lacquer_red_mat.albedo_color = Color(0.56, 0.15, 0.12, 1.0)
	lacquer_red_mat.roughness = 0.42
	lacquer_red_mat.metallic = 0.10

	var canyon_rock_mat := StandardMaterial3D.new()
	canyon_rock_mat.albedo_color = Color(0.28, 0.16, 0.13, 1.0)
	var abs_nrm := _load_tex("res://assets/textures/absorbing_stone_normal.png")
	if abs_nrm != null:
		canyon_rock_mat.normal_enabled = true; canyon_rock_mat.normal_texture = abs_nrm; canyon_rock_mat.normal_scale = 1.4
	canyon_rock_mat.roughness = 0.94

	var snow_rock_mat := StandardMaterial3D.new()
	snow_rock_mat.albedo_color = Color(0.20, 0.25, 0.32, 1.0)
	if abs_nrm != null:
		snow_rock_mat.normal_enabled = true; snow_rock_mat.normal_texture = abs_nrm; snow_rock_mat.normal_scale = 1.25
	snow_rock_mat.roughness = 0.90

	var snow_cap_mat := StandardMaterial3D.new()
	snow_cap_mat.albedo_color = Color(0.62, 0.69, 0.78, 1.0)
	snow_cap_mat.roughness = 0.86

	var ice_crystal_mat := StandardMaterial3D.new()
	ice_crystal_mat.albedo_color = Color(0.36, 0.68, 0.88, 0.90)
	ice_crystal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_crystal_mat.roughness = 0.14
	ice_crystal_mat.metallic = 0.32
	ice_crystal_mat.emission_enabled = true
	ice_crystal_mat.emission = Color(0.24, 0.54, 0.78)
	ice_crystal_mat.emission_energy_multiplier = 0.24

	# 1. Outer Boundary Architecture (completely different per theme!)
	if not include_outer_walls:
		pass
	elif theme == &"shrine":
		_build_shrine_outer_walls(solids, hs.x, wt, wh, refl_mat, roof_mat, dark_wood_mat, gold_trim_mat)
	elif theme == &"mist_bamboo" or theme == &"crimson_palace" or theme == &"mist_harbor":
		_build_rect_outer_walls(solids, hs, wt, wh, refl_mat if map_def.outer_walls_reflective else dark_wood_mat, roof_mat, gold_trim_mat if map_def.outer_walls_reflective else lacquer_red_mat, map_def.outer_walls_reflective)
	elif theme == &"shoji_manor":
		# Indoor Edo castle dark-cedar walls with top wooden crown beams (absorbing, NO gold mirror strips!)
		var wall_specs: Array[Dictionary] = [
			{"name": "ManorNorth", "pos": Vector3(0.0, wh * 0.46, -(hs.y + wt * 0.5)), "size": Vector3(hs.x * 2.0 + wt * 2.0, wh * 0.92, wt)},
			{"name": "ManorSouth", "pos": Vector3(0.0, wh * 0.46, (hs.y + wt * 0.5)), "size": Vector3(hs.x * 2.0 + wt * 2.0, wh * 0.92, wt)},
			{"name": "ManorWest", "pos": Vector3(-(hs.x + wt * 0.5), wh * 0.46, 0.0), "size": Vector3(wt, wh * 0.92, hs.y * 2.0)},
			{"name": "ManorEast", "pos": Vector3((hs.x + wt * 0.5), wh * 0.46, 0.0), "size": Vector3(wt, wh * 0.92, hs.y * 2.0)},
		]
		for ws: Dictionary in wall_specs:
			var b := _create_static_box(ws["name"], ws["pos"], ws["size"], dark_wood_mat, false, false)
			solids.add_child(b)
			var sz: Vector3 = ws["size"]
			_add_decor_box(b, Vector3(0.0, sz.y * 0.5 + 0.06, 0.0), Vector3(sz.x + 0.20, 0.14, sz.z + 0.20), lacquer_red_mat, false)
	elif theme == &"abyss_bridges":
		# NO OUTER SOLID WALLS! Open suspended river bridges!
		pass
	elif theme == &"frozen_lake":
		# Natural ring of 28 jagged snow-capped alpine rock cliff boulders framing the Ø24m circular lake!
		var rad: float = map_def.circle_radius
		for ci in range(28):
			var a: float = (float(ci) / 28.0) * TAU
			var pos_c := Vector3(cos(a) * (rad + 0.85), -0.10, sin(a) * (rad + 0.85))
			var rock := MeshInstance3D.new()
			rock.mesh = ShrineMeshKit.create_garden_rock(1.75, 1.95 + 0.35 * sin(float(ci) * 1.9), 1.65, 300 + ci * 7)
			rock.position = pos_c
			rock.rotation.y = a + 0.5
			rock.material_override = snow_rock_mat
			solids.add_child(rock)

			var cap := MeshInstance3D.new()
			cap.mesh = ShrineMeshKit.create_garden_rock(1.25, 0.55, 1.15, 400 + ci * 7)
			cap.position = pos_c + Vector3(0.0, 1.45, 0.0)
			cap.rotation.y = a
			cap.material_override = snow_cap_mat
			solids.add_child(cap)
	elif theme == &"gale_canyon":
		# Towering sculpted rust-red sandstone canyon cliff ledges along North/South + rocky pass rim West/East!
		for z_s: float in [-1.0, 1.0]:
			var body := _create_static_box("CanyonCliff_" + ("N" if z_s < 0.0 else "S"), Vector3(0.0, 1.35, z_s * (hs.y + 0.55)), Vector3(hs.x * 2.0 + 2.4, 2.7, 1.1), canyon_rock_mat, false, false)
			solids.add_child(body)
			for rx in range(-13, 14, 3):
				var crag := MeshInstance3D.new()
				crag.mesh = ShrineMeshKit.create_garden_rock(2.4, 2.6 + 0.5 * absf(sin(float(rx))), 1.7, 600 + abs(rx) * 13 + (0 if z_s < 0.0 else 99))
				crag.position = Vector3(float(rx), -0.1, z_s * (hs.y + 1.15))
				crag.material_override = canyon_rock_mat
				solids.add_child(crag)
		for x_s: float in [-1.0, 1.0]:
			var eb := _create_static_box("CanyonPass_" + ("W" if x_s < 0.0 else "E"), Vector3(x_s * (hs.x + 0.45), 0.95, 0.0), Vector3(0.9, 1.9, hs.y * 2.0), canyon_rock_mat, false, false)
			solids.add_child(eb)
	elif theme == &"dojo":
		# Low bamboo-timber dojo training perimeter wall with golden inner mirror rails!
		var d_walls: Array[Dictionary] = [
			{"name": "DojoNorth", "pos": Vector3(0.0, 0.82, -(hs.y + wt * 0.5)), "size": Vector3(hs.x * 2.0 + wt * 2.0, 1.64, wt)},
			{"name": "DojoSouth", "pos": Vector3(0.0, 0.82, (hs.y + wt * 0.5)), "size": Vector3(hs.x * 2.0 + wt * 2.0, 1.64, wt)},
			{"name": "DojoWest", "pos": Vector3(-(hs.x + wt * 0.5), 0.82, 0.0), "size": Vector3(wt, 1.64, hs.y * 2.0)},
			{"name": "DojoEast", "pos": Vector3((hs.x + wt * 0.5), 0.82, 0.0), "size": Vector3(wt, 1.64, hs.y * 2.0)},
		]
		for dw: Dictionary in d_walls:
			var db := _create_static_box(dw["name"], dw["pos"], dw["size"], dark_wood_mat, false, false)
			solids.add_child(db)
			var dsz: Vector3 = dw["size"]
			_add_decor_box(db, Vector3(0.0, dsz.y * 0.5 + 0.05, 0.0), Vector3(dsz.x + 0.14, 0.12, dsz.z + 0.14), gold_trim_mat, false)
		for cx_s: float in [-1.0, 1.0]:
			for cz_s: float in [-1.0, 1.0]:
				_add_decor_box(solids, Vector3(cx_s * (hs.x + 0.25), 1.15, cz_s * (hs.y + 0.25)), Vector3(0.65, 2.3, 0.65), dark_wood_mat, false)
				_add_decor_box(solids, Vector3(cx_s * (hs.x + 0.25), 2.34, cz_s * (hs.y + 0.25)), Vector3(0.84, 0.12, 0.84), gold_trim_mat, false)

	# 2. Breakable Shoji Paper Sliding Doors (Shoji Manor signature interactive walls!)
	var shoji_paper_mat := StandardMaterial3D.new()
	shoji_paper_mat.albedo_color = Color(0.96, 0.90, 0.74, 0.94)
	shoji_paper_mat.roughness = 0.78
	shoji_paper_mat.emission_enabled = true
	shoji_paper_mat.emission = Color(0.95, 0.76, 0.42)
	shoji_paper_mat.emission_energy_multiplier = 0.58 # Warm candlelit backlit rice paper!

	for bw: Dictionary in map_def.breakable_walls:
		var bid: StringName = bw.get("id", &"shoji_door")
		var bc: Vector2 = bw.get("center", Vector2.ZERO)
		var bsz: Vector2 = bw.get("size", Vector2(0.36, 3.4))
		var b_base_y: float = _sample_map_ground_height(bc)
		var b_yaw_rad: float = -deg_to_rad(float(bw.get("yaw_deg", 0.0)))
		var sh_h: float = 2.18
		var door_root := Node3D.new()
		door_root.name = "Shoji_" + String(bid)
		door_root.position = Vector3(bc.x, b_base_y, bc.y)
		door_root.rotation.y = b_yaw_rad
		solids.add_child(door_root)

		var intact_grp := Node3D.new()
		intact_grp.name = "IntactPanel"
		door_root.add_child(intact_grp)
		shoji_door_nodes[bid] = intact_grp

		# Translucent backlit rice-paper panel (warm luminous top strip so vertical doors glow cleanly from 55-deg top-down!)
		var p_mi := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(bsz.x * 0.72, sh_h - 0.10, bsz.y * 0.96) if bsz.y > bsz.x else Vector3(bsz.x * 0.96, sh_h - 0.10, bsz.y * 0.72)
		p_mi.mesh = pbm
		p_mi.position = Vector3(0.0, sh_h * 0.5, 0.0)
		p_mi.material_override = shoji_paper_mat
		intact_grp.add_child(p_mi)

		# Authentic wooden kumiko lattice grid framing the paper door!
		var is_z_wall: bool = bsz.y > bsz.x
		var span: float = bsz.y if is_z_wall else bsz.x
		var thick: float = (bsz.x if is_z_wall else bsz.y) * 0.78
		# Outer perimeter frame rails (slim top frame so backlit paper remains clearly visible!)
		_add_decor_box(intact_grp, Vector3(0.0, sh_h - 0.03, 0.0), Vector3(thick * 0.65, 0.07, span) if is_z_wall else Vector3(span, 0.07, thick * 0.65), dark_wood_mat, false)
		_add_decor_box(intact_grp, Vector3(0.0, 0.10, 0.0), Vector3(thick, 0.20, span) if is_z_wall else Vector3(span, 0.20, thick), dark_wood_mat, false)
		for hs_i: float in [-0.48, -0.16, 0.16, 0.48]:
			var off: float = hs_i * span
			_add_decor_box(
				intact_grp,
				Vector3(0.0, sh_h * 0.5, off) if is_z_wall else Vector3(off, sh_h * 0.5, 0.0),
				Vector3(thick * 0.9, sh_h, 0.06) if is_z_wall else Vector3(0.06, sh_h, thick * 0.9),
				dark_wood_mat, false
			)
		for vy: float in [0.72, 1.38]:
			_add_decor_box(
				intact_grp,
				Vector3(0.0, vy, 0.0),
				Vector3(thick * 0.85, 0.05, span) if is_z_wall else Vector3(span, 0.05, thick * 0.85),
				dark_wood_mat, false
			)

	# 2.5 Elevated Stone Terraces & Stair Ramps (3D elevation arenas!)
	if not map_def.elevated_zones.is_empty() or not map_def.ramps.is_empty():
		_build_elevation_terraces_and_ramps(solids, refl_mat, abs_mat, dark_wood_mat, gold_trim_mat, pillar_crest_mat)

	# 3. Interior Obstacles (customized per obstacle kind!)
	var invis_mat_abs := StandardMaterial3D.new()
	invis_mat_abs.albedo_color = Color(0.96, 0.56, 0.16, 0.28)
	invis_mat_abs.emission_enabled = true
	invis_mat_abs.emission = Color(0.96, 0.58, 0.18)
	invis_mat_abs.emission_energy_multiplier = 0.55
	invis_mat_abs.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	invis_mat_abs.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	invis_mat_abs.cull_mode = BaseMaterial3D.CULL_DISABLED

	var invis_mat_refl := StandardMaterial3D.new()
	invis_mat_refl.albedo_color = Color(0.32, 0.86, 0.98, 0.28)
	invis_mat_refl.emission_enabled = true
	invis_mat_refl.emission = Color(0.38, 0.88, 1.0)
	invis_mat_refl.emission_energy_multiplier = 0.65
	invis_mat_refl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	invis_mat_refl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	invis_mat_refl.cull_mode = BaseMaterial3D.CULL_DISABLED

	var invis_edge_abs := StandardMaterial3D.new()
	invis_edge_abs.albedo_color = Color(1.0, 0.72, 0.24, 0.88)
	invis_edge_abs.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	invis_edge_abs.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var invis_edge_refl := StandardMaterial3D.new()
	invis_edge_refl.albedo_color = Color(0.54, 0.94, 1.0, 0.88)
	invis_edge_refl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	invis_edge_refl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for obs: Dictionary in map_def.obstacles:
		var oid: String = String(obs.get("id", "obs"))
		var c: Vector2 = obs.get("center", Vector2.ZERO)
		var sz2: Vector2 = obs.get("size", Vector2.ONE)
		var is_refl: bool = bool(obs.get("reflective", false))
		var kind: StringName = obs.get("kind", &"box")
		var obs_base_y: float = _sample_map_ground_height(c)
		var obs_yaw_rad: float = -deg_to_rad(float(obs.get("yaw_deg", 0.0)))
		var obs_seed: int = int(obs.get("seed", 0))
		var placed_body: Node3D = null

		if kind == &"invisible_collider":
			# Authoritative gameplay collision lives in ArenaGeometry; visually invisible in real combat!
			# Only render a translucent wireframe volume inside MapEditorScene / prefab preview.
			if editor_visual_mode:
				var h_inv: float = clampf(float(obs.get("height", 2.4)), 0.2, 16.0)
				var inv_root := Node3D.new()
				inv_root.name = oid
				inv_root.position = Vector3(c.x, obs_base_y + h_inv * 0.5, c.y)
				var fill_mi := MeshInstance3D.new()
				var fill_bm := BoxMesh.new()
				fill_bm.size = Vector3(sz2.x, h_inv, sz2.y)
				fill_mi.mesh = fill_bm
				fill_mi.material_override = invis_mat_refl if is_refl else invis_mat_abs
				fill_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				inv_root.add_child(fill_mi)
				# Crisp 12-edge wireframe cage so overlapping architecture stays readable
				var wire_mi := MeshInstance3D.new()
				var im := ImmediateMesh.new()
				var hx_i: float = sz2.x * 0.5
				var hy_i: float = h_inv * 0.5
				var hz_i: float = sz2.y * 0.5
				im.surface_begin(Mesh.PRIMITIVE_LINES)
				for sy_i: float in [-hy_i, hy_i]:
					im.surface_add_vertex(Vector3(-hx_i, sy_i, -hz_i)); im.surface_add_vertex(Vector3(hx_i, sy_i, -hz_i))
					im.surface_add_vertex(Vector3(hx_i, sy_i, -hz_i)); im.surface_add_vertex(Vector3(hx_i, sy_i, hz_i))
					im.surface_add_vertex(Vector3(hx_i, sy_i, hz_i)); im.surface_add_vertex(Vector3(-hx_i, sy_i, hz_i))
					im.surface_add_vertex(Vector3(-hx_i, sy_i, hz_i)); im.surface_add_vertex(Vector3(-hx_i, sy_i, -hz_i))
				for sx_i: float in [-hx_i, hx_i]:
					for sz_i: float in [-hz_i, hz_i]:
						im.surface_add_vertex(Vector3(sx_i, -hy_i, sz_i)); im.surface_add_vertex(Vector3(sx_i, hy_i, sz_i))
				# Top X diagonal for instant identification as invisible collision volume
				im.surface_add_vertex(Vector3(-hx_i, hy_i, -hz_i)); im.surface_add_vertex(Vector3(hx_i, hy_i, hz_i))
				im.surface_add_vertex(Vector3(hx_i, hy_i, -hz_i)); im.surface_add_vertex(Vector3(-hx_i, hy_i, hz_i))
				im.surface_end()
				wire_mi.mesh = im
				wire_mi.material_override = invis_edge_refl if is_refl else invis_edge_abs
				wire_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				inv_root.add_child(wire_mi)
				solids.add_child(inv_root)
				placed_body = inv_root
		elif kind == &"ice_pillar":
			var h_ice: float = clampf(float(obs.get("height", 2.45)), 0.2, 12.0)
			var body := StaticBody3D.new()
			body.name = oid
			body.position = Vector3(c.x, obs_base_y + h_ice * 0.5, c.y)
			body.collision_layer = 1; body.collision_mask = 0; body.set_meta("reflective_stone", true)
			var col := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(sz2.x, h_ice, sz2.y); col.shape = sh; body.add_child(col)
			body.add_child(ShrineMeshKit.build_ice_crystal_monolith(sz2, h_ice, ice_crystal_mat, pillar_crest_mat))
			solids.add_child(body)
			placed_body = body
		elif kind == &"snow_rock" or kind == &"canyon_rock":
			var is_canyon: bool = (kind == &"canyon_rock")
			var h_r: float = clampf(float(obs.get("height", 2.25 if is_canyon else 1.85)), 0.2, 12.0)
			var rmat: Material = canyon_rock_mat if is_canyon else snow_rock_mat
			var body := _create_static_box(oid, Vector3(c.x, obs_base_y + h_r * 0.5, c.y), Vector3(sz2.x, h_r, sz2.y), rmat, false, true)
			solids.add_child(body)
			placed_body = body
			# Sculpted rugged crag crown matching exact footprint
			var crag := MeshInstance3D.new()
			var rseed: int = obs_seed if obs_seed != 0 else (abs(oid.hash()) % 999)
			crag.mesh = ShrineMeshKit.create_garden_rock(sz2.x * 0.62, 0.72, sz2.y * 0.62, rseed)
			crag.position = Vector3(0.0, h_r * 0.42, 0.0)
			crag.material_override = canyon_rock_mat if is_canyon else snow_cap_mat
			body.add_child(crag)
		elif kind == &"lacquer_post":
			var h_p: float = clampf(float(obs.get("height", 2.55)), 0.2, 12.0)
			var body := _create_static_box(oid, Vector3(c.x, obs_base_y + h_p * 0.5, c.y), Vector3(sz2.x, h_p, sz2.y), dark_wood_mat, false, true)
			solids.add_child(body)
			placed_body = body
			_add_decor_box(body, Vector3(0.0, -h_p * 0.5 + 0.12, 0.0), Vector3(sz2.x + 0.14, 0.24, sz2.y + 0.14), lacquer_red_mat, false)
			_add_decor_box(body, Vector3(0.0, h_p * 0.5 - 0.10, 0.0), Vector3(sz2.x + 0.18, 0.20, sz2.y + 0.18), lacquer_red_mat, false)
		elif kind == &"copper_mirror" or kind == &"bronze_slab":
			var h_m: float = clampf(float(obs.get("height", 2.20)), 0.2, 12.0)
			var body := _create_static_box(oid, Vector3(c.x, obs_base_y + h_m * 0.5, c.y), Vector3(sz2.x, h_m, sz2.y), refl_mat, true, true)
			solids.add_child(body)
			placed_body = body
			for by: float in [0.92, 1.12]:
				var band := MeshInstance3D.new()
				band.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz2.x + 0.05, 0.07, sz2.y + 0.05), 0.06)
				band.position = Vector3(0.0, by - h_m * 0.5, 0.0)
				band.material_override = gold_trim_mat
				body.add_child(band)
			var m_core := MeshInstance3D.new()
			m_core.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz2.x + 0.03, 0.12, sz2.y + 0.03), 0.06)
			m_core.position = Vector3(0.0, 1.02 - h_m * 0.5, 0.0)
			m_core.material_override = pillar_crest_mat
			body.add_child(m_core)
			_add_decor_box(body, Vector3(0.0, h_m * 0.5 + 0.06, 0.0), Vector3(sz2.x + 0.14, 0.12, sz2.y + 0.14), dark_wood_mat, false)
		elif kind == &"bridge_gate":
			var h_g: float = clampf(float(obs.get("height", 2.10)), 0.2, 12.0)
			var body := _create_static_box(oid, Vector3(c.x, obs_base_y + h_g * 0.5, c.y), Vector3(sz2.x, h_g, sz2.y), lacquer_red_mat, false, true)
			solids.add_child(body)
			placed_body = body
			var g_roof := MeshInstance3D.new()
			g_roof.mesh = ShrineMeshKit.create_curved_roof(sz2.y + 0.72, sz2.x + 0.65, 0.58, 0.76, 0.24, 0.14)
			g_roof.position = Vector3(0.0, h_g * 0.5 + 0.02, 0.0)
			g_roof.rotation_degrees.y = 90.0
			g_roof.material_override = roof_mat
			body.add_child(g_roof)
		else:
			# Classic Shrine pillar / screen
			var default_h: float = 2.38 if kind == &"pillar" else 1.98
			var height: float = clampf(float(obs.get("height", default_h)), 0.2, 12.0)
			var body := _create_static_box(oid, Vector3(c.x, obs_base_y + height * 0.5, c.y), Vector3(sz2.x, height, sz2.y), refl_mat if is_refl else abs_mat, is_refl, true)
			solids.add_child(body)
			placed_body = body
			if is_refl:
				var base_plinth := MeshInstance3D.new()
				base_plinth.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz2.x + 0.16, 0.24, sz2.y + 0.16), 0.09)
				base_plinth.position = Vector3(0.0, -height * 0.5 + 0.12, 0.0)
				base_plinth.material_override = abs_mat
				body.add_child(base_plinth)
				for band_y: float in [0.92, 1.12]:
					var band := MeshInstance3D.new()
					band.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz2.x + 0.045, 0.065, sz2.y + 0.045), 0.08)
					band.position = Vector3(0.0, band_y - height * 0.5, 0.0)
					band.material_override = gold_trim_mat
					body.add_child(band)
				var glow_band := MeshInstance3D.new()
				glow_band.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz2.x + 0.025, 0.10, sz2.y + 0.025), 0.08)
				glow_band.position = Vector3(0.0, 1.02 - height * 0.5, 0.0)
				glow_band.material_override = pillar_crest_mat
				body.add_child(glow_band)
				var cap1 := MeshInstance3D.new()
				cap1.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz2.x + 0.16, 0.14, sz2.y + 0.16), 0.12)
				cap1.position = Vector3(0.0, height * 0.5 + 0.05, 0.0)
				cap1.material_override = refl_mat
				body.add_child(cap1)
				var cap_gold := MeshInstance3D.new()
				cap_gold.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz2.x - 0.14, 0.06, sz2.y - 0.14), 0.10)
				cap_gold.position = Vector3(0.0, height * 0.5 + 0.13, 0.0)
				cap_gold.material_override = gold_trim_mat
				body.add_child(cap_gold)
			else:
				var screen_roof := MeshInstance3D.new()
				screen_roof.mesh = ShrineMeshKit.create_curved_roof(sz2.x + 0.62, sz2.y + 0.72, 0.56, 0.76, 0.24, 0.13)
				screen_roof.position = Vector3(0.0, height * 0.5 + 0.03, 0.0)
				screen_roof.material_override = roof_mat
				body.add_child(screen_roof)
		if placed_body != null and absf(obs_yaw_rad) > 1e-4:
			placed_body.rotation.y = obs_yaw_rad

func _sample_map_ground_height(pt: Vector2) -> float:
	if map_def == null:
		return 0.0
	var max_h: float = 0.0
	if map_def.terrain != null and map_def.terrain.enabled and map_def.terrain.is_valid():
		max_h = map_def.terrain.sample_height(pt)
	for ez: Dictionary in map_def.elevated_zones:
		var c: Vector2 = ez.get("center", Vector2.ZERO)
		var hs: Vector2 = (ez.get("size", Vector2.ONE) as Vector2) * 0.5
		var rel: Vector2 = pt - c
		var yaw_d: float = float(ez.get("yaw_deg", 0.0))
		if absf(yaw_d) > 0.01:
			var y_r: float = deg_to_rad(yaw_d)
			var cy: float = cos(y_r); var sy: float = sin(y_r)
			rel = Vector2(rel.x * cy + rel.y * sy, -rel.x * sy + rel.y * cy)
		if absf(rel.x) <= hs.x and absf(rel.y) <= hs.y:
			max_h = maxf(max_h, float(ez.get("height", 2.0)))
	return max_h

func _build_elevation_terraces_and_ramps(
	solids: Node3D,
	refl_mat: Material,
	abs_mat: Material,
	dark_wood_mat: Material,
	gold_trim_mat: Material,
	pillar_crest_mat: Material
) -> void:
	var elev_root := Node3D.new()
	elev_root.name = "ElevationTerraces"
	solids.add_child(elev_root)

	# Lighter moonlit stone terrace top material for crisp high-vs-low contrast
	var terrace_top_mat := StandardMaterial3D.new()
	terrace_top_mat.albedo_color = Color(0.58, 0.62, 0.68, 1.0)
	terrace_top_mat.roughness = 0.72
	terrace_top_mat.metallic = 0.06
	if ResourceLoader.exists("res://assets/textures/stone_floor_albedo.png"):
		terrace_top_mat.albedo_texture = load("res://assets/textures/stone_floor_albedo.png") as Texture2D
		terrace_top_mat.uv1_scale = Vector3(2.4, 2.4, 1.0)
	if ResourceLoader.exists("res://assets/textures/stone_floor_normal.png"):
		terrace_top_mat.normal_enabled = true
		terrace_top_mat.normal_texture = load("res://assets/textures/stone_floor_normal.png") as Texture2D
		terrace_top_mat.normal_scale = 0.75

	var stair_tread_mat := StandardMaterial3D.new()
	stair_tread_mat.albedo_color = Color(0.42, 0.40, 0.36, 1.0)
	stair_tread_mat.roughness = 0.78

	# 1. Build High-Ground Stone Terraces (石垣高台) & Timber Bridges (跨水木栈桥)
	var bridge_plank_mat := StandardMaterial3D.new()
	bridge_plank_mat.albedo_color = Color(0.42, 0.28, 0.16, 1.0)
	bridge_plank_mat.roughness = 0.82
	if ResourceLoader.exists("res://assets/textures/wood_planks_albedo.png"):
		bridge_plank_mat.albedo_texture = load("res://assets/textures/wood_planks_albedo.png") as Texture2D
		bridge_plank_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)

	for ez: Dictionary in map_def.elevated_zones:
		var eid: String = String(ez.get("id", "terrace"))
		var c: Vector2 = ez.get("center", Vector2.ZERO)
		var sz: Vector2 = ez.get("size", Vector2(6.0, 6.0))
		var h: float = float(ez.get("height", 2.0))
		var is_refl: bool = bool(ez.get("reflective", true))
		var ez_kind: StringName = StringName(String(ez.get("kind", "stone_terrace")))

		var t_node := Node3D.new()
		t_node.name = eid
		t_node.position = Vector3(c.x, 0.0, c.y)
		t_node.rotation.y = -deg_to_rad(float(ez.get("yaw_deg", 0.0)))
		elev_root.add_child(t_node)

		if ez_kind == &"wood_bridge":
			# Timber bridge deck + structural cross-beams + low lacquer/wood side railings
			var deck_h: float = 0.16
			var deck_y: float = h - deck_h * 0.5
			var deck_mi := MeshInstance3D.new()
			deck_mi.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz.x, deck_h, sz.y), 0.03)
			deck_mi.position = Vector3(0.0, deck_y, 0.0)
			deck_mi.material_override = bridge_plank_mat
			t_node.add_child(deck_mi)

			# Support piers beneath bridge down into water/valley
			var pier_h: float = maxf(1.2, h + 1.4)
			var along_z: bool = (sz.y >= sz.x)
			var span: float = sz.y if along_z else sz.x
			var width: float = sz.x if along_z else sz.y
			var pier_count: int = clampi(int(roundf(span / 2.6)), 2, 6)
			for pi in range(pier_count):
				var t_p: float = float(pi) / float(maxi(1, pier_count - 1)) - 0.5
				var along_off: float = t_p * maxf(0.2, span - 0.5)
				for side: float in [-1.0, 1.0]:
					var side_off: float = side * maxf(0.15, width * 0.5 - 0.14)
					var px: float = side_off if along_z else along_off
					var pz: float = along_off if along_z else side_off
					var pier := MeshInstance3D.new()
					var pm := BoxMesh.new()
					pm.size = Vector3(0.16, pier_h, 0.16)
					pier.mesh = pm
					pier.position = Vector3(px, h - deck_h - pier_h * 0.5 + 0.05, pz)
					pier.material_override = dark_wood_mat
					t_node.add_child(pier)
					# Low handrail post above deck
					var post := MeshInstance3D.new()
					var rpm := BoxMesh.new()
					rpm.size = Vector3(0.12, 0.42, 0.12)
					post.mesh = rpm
					post.position = Vector3(px, h + 0.21, pz)
					post.material_override = dark_wood_mat
					t_node.add_child(post)
			# Longitudinal handrails along both sides of the bridge
			for side: float in [-1.0, 1.0]:
				var side_off: float = side * maxf(0.15, width * 0.5 - 0.12)
				var rail := MeshInstance3D.new()
				var rm_box := BoxMesh.new()
				rm_box.size = Vector3(0.09, 0.08, span) if along_z else Vector3(span, 0.08, 0.09)
				rail.mesh = rm_box
				rail.position = Vector3(side_off if along_z else 0.0, h + 0.36, 0.0 if along_z else side_off)
				rail.material_override = gold_trim_mat if is_refl else dark_wood_mat
				t_node.add_child(rail)
			continue

		# Solid castle masonry base block
		var base_mi := MeshInstance3D.new()
		base_mi.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz.x, h - 0.06, sz.y), 0.08)
		base_mi.position = Vector3(0.0, (h - 0.06) * 0.5, 0.0)
		base_mi.material_override = refl_mat if is_refl else abs_mat
		t_node.add_child(base_mi)

		# Stepped lower stone footing plinth for grounded silhouette
		var plinth_mi := MeshInstance3D.new()
		plinth_mi.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz.x + 0.24, 0.28, sz.y + 0.24), 0.08)
		plinth_mi.position = Vector3(0.0, 0.14, 0.0)
		plinth_mi.material_override = abs_mat
		t_node.add_child(plinth_mi)

		# Luminous moonstone/gold trim band along cliff wall (signals reflective cliff wall!)
		if is_refl:
			var band_mi := MeshInstance3D.new()
			band_mi.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz.x + 0.05, 0.08, sz.y + 0.05), 0.06)
			band_mi.position = Vector3(0.0, h * 0.54, 0.0)
			band_mi.material_override = pillar_crest_mat
			t_node.add_child(band_mi)

		# Top paving deck + subtle gold lip rim so high ground pops clearly against low courtyard
		var top_mi := MeshInstance3D.new()
		var top_bm := BoxMesh.new()
		top_bm.size = Vector3(sz.x + 0.08, 0.10, sz.y + 0.08)
		top_mi.mesh = top_bm
		top_mi.position = Vector3(0.0, h - 0.05, 0.0)
		top_mi.material_override = terrace_top_mat
		t_node.add_child(top_mi)

		var rim_mi := MeshInstance3D.new()
		rim_mi.mesh = ShrineMeshKit.create_beveled_box(Vector3(sz.x + 0.14, 0.06, sz.y + 0.14), 0.04)
		rim_mi.position = Vector3(0.0, h - 0.11, 0.0)
		rim_mi.material_override = gold_trim_mat
		t_node.add_child(rim_mi)

		# Four corner lacquer-wood terrace bollards for unmistakable height cues
		var hx: float = sz.x * 0.5 - 0.22
		var hz: float = sz.y * 0.5 - 0.22
		for sx: float in [-1.0, 1.0]:
			for sz_s: float in [-1.0, 1.0]:
				var post := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(0.24, 0.52, 0.24)
				post.mesh = pm
				post.position = Vector3(sx * hx, h + 0.26, sz_s * hz)
				post.material_override = dark_wood_mat
				t_node.add_child(post)
				var cap := MeshInstance3D.new()
				var cm := BoxMesh.new()
				cm.size = Vector3(0.30, 0.08, 0.30)
				cap.mesh = cm
				cap.position = Vector3(sx * hx, h + 0.54, sz_s * hz)
				cap.material_override = gold_trim_mat
				t_node.add_child(cap)

	# 2. Build Stepped Stone Stair Ramps (石阶斜坡, supports arbitrary yaw_deg!)
	for rm: Dictionary in map_def.ramps:
		var rid: String = String(rm.get("id", "ramp"))
		var c: Vector2 = rm.get("center", Vector2.ZERO)
		var sz: Vector2 = rm.get("size", Vector2(3.0, 3.2))
		var dir2: Vector2 = (rm.get("dir", Vector2(0.0, -1.0)) as Vector2).normalized()
		var low_h: float = float(rm.get("low_height", 0.0))
		var high_h: float = float(rm.get("high_height", 2.0))
		var rm_yaw_deg: float = float(rm.get("yaw_deg", 0.0))

		var r_node := Node3D.new()
		r_node.name = rid
		elev_root.add_child(r_node)

		const STEP_COUNT: int = 10
		if absf(rm_yaw_deg) > 0.01:
			# Arbitrary-angle ramp: build steps in local space (ascending along -Z), rotate by -yaw_deg
			r_node.position = Vector3(c.x, 0.0, c.y)
			r_node.rotation.y = -deg_to_rad(rm_yaw_deg)
			var span_l: float = maxf(0.4, sz.y)
			var width_l: float = maxf(0.4, sz.x)
			var step_len_l: float = span_l / float(STEP_COUNT)
			for si in range(STEP_COUNT):
				var frac_l: float = (float(si) + 0.5) / float(STEP_COUNT)
				var sh_top_l: float = lerpf(low_h, high_h, float(si + 1) / float(STEP_COUNT))
				var z_off: float = -(frac_l - 0.5) * span_l
				var tread := MeshInstance3D.new()
				var tbm := BoxMesh.new()
				tbm.size = Vector3(width_l + 0.02, maxf(0.08, sh_top_l), step_len_l + 0.02)
				tread.mesh = tbm
				tread.position = Vector3(0.0, sh_top_l * 0.5, z_off)
				tread.material_override = stair_tread_mat if (si % 2 == 0) else terrace_top_mat
				r_node.add_child(tread)
				for side_s: float in [-1.0, 1.0]:
					var curb := MeshInstance3D.new()
					var cbm := BoxMesh.new()
					cbm.size = Vector3(0.16, 0.14, step_len_l + 0.02)
					curb.mesh = cbm
					curb.position = Vector3(side_s * (width_l * 0.5 - 0.08), sh_top_l + 0.07, z_off)
					curb.material_override = gold_trim_mat
					r_node.add_child(curb)
			continue

		var span_len: float = maxf(0.4, absf(dir2.x) * sz.x + absf(dir2.y) * sz.y)
		var width_w: float = maxf(0.4, absf(dir2.y) * sz.x + absf(dir2.x) * sz.y)
		var perp2 := Vector2(-dir2.y, dir2.x)
		var step_len: float = span_len / float(STEP_COUNT)
		for si in range(STEP_COUNT):
			var frac: float = (float(si) + 0.5) / float(STEP_COUNT)
			var sh_top: float = lerpf(low_h, high_h, float(si + 1) / float(STEP_COUNT))
			var along: float = (frac - 0.5) * span_len
			var step_center: Vector2 = c + dir2 * along
			var sx_w: float = step_len if absf(dir2.x) > 0.5 else width_w
			var sz_w: float = width_w if absf(dir2.x) > 0.5 else step_len
			var tread := MeshInstance3D.new()
			var tbm := BoxMesh.new()
			tbm.size = Vector3(sx_w + 0.02, maxf(0.08, sh_top), sz_w + 0.02)
			tread.mesh = tbm
			tread.position = Vector3(step_center.x, sh_top * 0.5, step_center.y)
			tread.material_override = stair_tread_mat if (si % 2 == 0) else terrace_top_mat
			r_node.add_child(tread)

			# Crisp side gold-edged stone curb blocks marking the ramp boundaries
			for side_s: float in [-1.0, 1.0]:
				var curb_pt: Vector2 = step_center + perp2 * (side_s * (width_w * 0.5 - 0.08))
				var curb := MeshInstance3D.new()
				var cbm := BoxMesh.new()
				var cx_w: float = step_len + 0.02 if absf(dir2.x) > 0.5 else 0.16
				var cz_w: float = 0.16 if absf(dir2.x) > 0.5 else step_len + 0.02
				cbm.size = Vector3(cx_w, 0.14, cz_w)
				curb.mesh = cbm
				curb.position = Vector3(curb_pt.x, sh_top + 0.07, curb_pt.y)
				curb.material_override = gold_trim_mat
				r_node.add_child(curb)

func _build_shrine_outer_walls(
	solids: Node3D, h: float, wt: float, wh: float,
	refl_mat: Material, roof_mat: Material, dark_wood_mat: Material, gold_trim_mat: Material
) -> void:
	var wall_specs: Array[Dictionary] = [
		{"name": "WallNorth", "pos": Vector3(0.0, wh * 0.42, -(h + wt * 0.5)), "size": Vector3(h * 2.0 + wt * 2.0, wh * 0.84, wt), "horiz": true},
		{"name": "WallSouth", "pos": Vector3(0.0, wh * 0.42, (h + wt * 0.5)), "size": Vector3(h * 2.0 + wt * 2.0, wh * 0.84, wt), "horiz": true},
		{"name": "WallWest", "pos": Vector3(-(h + wt * 0.5), wh * 0.42, 0.0), "size": Vector3(wt, wh * 0.84, h * 2.0), "horiz": false},
		{"name": "WallEast", "pos": Vector3((h + wt * 0.5), wh * 0.42, 0.0), "size": Vector3(wt, wh * 0.84, h * 2.0), "horiz": false},
	]
	for ws: Dictionary in wall_specs:
		var body := _create_static_box(ws["name"], ws["pos"], ws["size"], refl_mat, true, false)
		solids.add_child(body)
		var sz: Vector3 = ws["size"]
		var is_horiz: bool = bool(ws["horiz"])
		var span_len: float = sz.x if is_horiz else sz.z
		var wall_roof := MeshInstance3D.new()
		wall_roof.mesh = ShrineMeshKit.create_curved_roof(span_len + 0.24, wt + 0.44, 0.34, 0.97, 0.16, 0.04)
		wall_roof.position = Vector3(0.0, sz.y * 0.5 + 0.01, 0.0)
		if not is_horiz: wall_roof.rotation_degrees.y = 90.0
		wall_roof.material_override = roof_mat
		body.add_child(wall_roof)
		var trim := MeshInstance3D.new()
		var tm := BoxMesh.new(); tm.size = Vector3(sz.x + 0.03, 0.085, sz.z + 0.03)
		trim.mesh = tm; trim.position = Vector3(0.0, 1.0 - ws["pos"].y, 0.0); trim.material_override = gold_trim_mat
		body.add_child(trim)
		for b_off: float in [-8.0, 0.0, 8.0]:
			var pil := MeshInstance3D.new()
			pil.mesh = ShrineMeshKit.create_beveled_box(Vector3(0.76, sz.y - 0.06, 0.76), 0.07)
			pil.position = Vector3(b_off, -0.03, 0.0) if is_horiz else Vector3(0.0, -0.03, b_off)
			pil.material_override = refl_mat
			body.add_child(pil)

# ==============================================================================
# 4. OUTER SCENERY & AMBIENT PARTICLES (5 Bespoke Worlds!)
# ==============================================================================

func _build_outer_scenery() -> void:
	var hs: Vector2 = map_def.get_effective_half_size()
	# On large worlds (> 128m), skip small-courtyard fixed-coordinate outer scenery (torii/lanterns at +-14m),
	# but still mount ambient sumi-e falling leaves / fireflies so RPG worlds feel alive!
	if hs.x > 64.0 or hs.y > 64.0:
		var large_decor := Node3D.new()
		large_decor.name = "OuterShrineDecor"
		add_child(large_decor)
		_build_ambient_particles(large_decor, null, map_def.theme_id)
		return
	var decor := Node3D.new()
	decor.name = "OuterShrineDecor"
	add_child(decor)

	match map_def.theme_id:
		&"shoji_manor":
			_build_outer_shoji_manor(decor)
		&"abyss_bridges":
			_build_outer_abyss_bridges(decor)
		&"frozen_lake":
			_build_outer_frozen_lake(decor)
		&"gale_canyon":
			_build_outer_gale_canyon(decor)
		&"mist_bamboo":
			_build_outer_mist_bamboo(decor)
		&"crimson_palace":
			_build_outer_crimson_palace(decor)
		&"mist_harbor":
			_build_outer_mist_harbor(decor)
		&"dojo":
			_build_outer_dojo(decor)
		_:
			_build_outer_shrine(decor)

func _build_outer_shoji_manor(decor: Node3D) -> void:
	var mats: Dictionary = _make_shared_decor_mats()
	var hs: Vector2 = map_def.get_effective_half_size()

	# Warm glowing indoor Andon paper floor lamps tucked safely along the outer perimeter eaves
	var andon_positions: Array[Vector3] = [
		Vector3(-9.8, 0.0, -11.9), Vector3(9.8, 0.0, -11.9),
		Vector3(-9.8, 0.0, 11.9), Vector3(9.8, 0.0, 11.9),
		Vector3(-11.9, 0.0, 0.0), Vector3(11.9, 0.0, 0.0),
	]
	for i in range(andon_positions.size()):
		var ap: Vector3 = andon_positions[i]
		var lamp := ShrineMeshKit.build_andon_lamp(mats["timber"], mats["glow"])
		lamp.position = ap
		decor.add_child(lamp)
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 1.5, 0.0)
		light.light_color = Color(1.0, 0.72, 0.36, 1.0)
		light.light_energy = 3.8
		light.omni_range = 13.5
		light.omni_attenuation = 1.2
		light.shadow_enabled = false
		light.set_meta("base_energy", 3.8)
		lamp.add_child(light)
		lantern_lights.append(light)

	# Heavy Edo mansion dark-tiled outer veranda roofs framing all 4 sides of the interior hall
	for z_s: float in [-1.0, 1.0]:
		var eave := MeshInstance3D.new()
		eave.mesh = ShrineMeshKit.create_curved_roof(hs.x * 2.0 + 7.0, 3.8, 1.15, 0.90, 0.22, 0.20)
		eave.position = Vector3(0.0, 2.35, z_s * (hs.y + 2.2))
		eave.material_override = mats["roof"]
		decor.add_child(eave)
	for x_s: float in [-1.0, 1.0]:
		var eave_s := MeshInstance3D.new()
		eave_s.mesh = ShrineMeshKit.create_curved_roof(hs.y * 2.0 + 3.0, 3.8, 1.15, 0.90, 0.22, 0.20)
		eave_s.position = Vector3(x_s * (hs.x + 2.2), 2.35, 0.0)
		eave_s.rotation_degrees.y = 90.0
		eave_s.material_override = mats["roof"]
		decor.add_child(eave_s)

	# Warm drifting candle dust motes
	_build_ambient_particles(decor, null, &"shoji_manor")

func _build_outer_abyss_bridges(decor: Node3D) -> void:
	var mats: Dictionary = _make_shared_decor_mats()
	_build_sumie_mist_layers(decor, Color(0.10, 0.30, 0.36, 1.0), Color(0.24, 0.50, 0.56, 1.0))

	# West & East grand vermilion river bridge Torii archways framing the two shore piers!
	for x_s: float in [-1.0, 1.0]:
		var arch := Node3D.new()
		arch.position = Vector3(x_s * 14.9, 0.0, 0.0)
		arch.rotation_degrees.y = 90.0
		decor.add_child(arch)
		for tx: float in [-2.8, 2.8]:
			_add_decor_cyl(arch, Vector3(tx, 2.3, 0.0), 0.24, 4.6, mats["vermilion"])
		var kas := MeshInstance3D.new()
		kas.mesh = ShrineMeshKit.create_torii_kasagi(8.2, 0.38, 0.56, 0.38)
		kas.position = Vector3(0.0, 4.55, 0.0)
		kas.material_override = mats["vermilion"]
		arch.add_child(kas)

	# Drifting river mist lanterns floating out in the vast dark river North & South of the bridges!
	for lp: Vector3 in [
		Vector3(-9.0, -0.18, -11.4), Vector3(0.0, -0.18, -12.0), Vector3(9.0, -0.18, -11.4),
		Vector3(-9.0, -0.18, 11.4), Vector3(0.0, -0.18, 12.0), Vector3(9.0, -0.18, 11.4),
	]:
		var raft := MeshInstance3D.new()
		raft.mesh = ShrineMeshKit.create_beveled_box(Vector3(0.75, 0.08, 0.75), 0.06)
		raft.position = lp; raft.material_override = mats["timber"]; decor.add_child(raft)
		_add_decor_box(decor, lp + Vector3(0.0, 0.32, 0.0), Vector3(0.46, 0.52, 0.46), mats["glow"], false)
		var l := OmniLight3D.new()
		l.position = lp + Vector3(0.0, 1.2, 0.0)
		l.light_color = Color(1.0, 0.70, 0.32, 1.0)
		l.light_energy = 2.8; l.omni_range = 11.0; l.omni_attenuation = 1.2; l.shadow_enabled = false
		l.set_meta("base_energy", 2.8)
		decor.add_child(l)
		lantern_lights.append(l)

	_build_ambient_particles(decor, null, &"abyss_bridges")

func _build_outer_frozen_lake(decor: Node3D) -> void:
	var mats: Dictionary = _make_shared_decor_mats()
	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_color = Color(0.62, 0.69, 0.78, 1.0); snow_mat.roughness = 0.86
	var needle_mat := StandardMaterial3D.new()
	needle_mat.albedo_color = Color(0.07, 0.15, 0.14, 1.0); needle_mat.roughness = 0.90
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.14, 0.15, 0.18, 1.0); iron_mat.roughness = 0.55; iron_mat.metallic = 0.72
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(0.62, 0.88, 1.0, 1.0); ember_mat.emission_enabled = true; ember_mat.emission = Color(0.45, 0.78, 1.0); ember_mat.emission_energy_multiplier = 3.4

	_build_sumie_mist_layers(decor, Color(0.22, 0.38, 0.58, 1.0), Color(0.42, 0.62, 0.82, 1.0))

	# Ring of 8 gnarled snow-dusted alpine black pines encircling the circular frozen lake!
	for pi in range(8):
		var a: float = (float(pi) / 8.0) * TAU + 0.38
		var dist: float = 15.6 + 0.8 * sin(float(pi) * 2.1)
		var pine := ShrineMeshKit.build_snow_pine_tree(mats["timber"], needle_mat, snow_mat, 820 + pi * 19, 1.08 + 0.10 * cos(float(pi)))
		pine.position = Vector3(cos(a) * dist, -0.10, sin(a) * dist)
		decor.add_child(pine)

	# 4 Blue-Moon Ice Braziers at diagonal cardinal shores illuminating the circular ice edge
	for a_deg: float in [45.0, 135.0, 225.0, 315.0]:
		var ar: float = deg_to_rad(a_deg)
		var bp := Vector3(cos(ar) * 13.4, 0.0, sin(ar) * 13.4)
		var br := ShrineMeshKit.build_iron_brazier(iron_mat, ember_mat)
		br.position = bp
		decor.add_child(br)
		var bl := OmniLight3D.new()
		bl.position = Vector3(-cos(ar) * 1.4, 2.0, -sin(ar) * 1.4)
		bl.light_color = Color(0.55, 0.82, 1.0, 1.0)
		bl.light_energy = 3.8; bl.omni_range = 14.0; bl.omni_attenuation = 1.2; bl.shadow_enabled = false
		bl.set_meta("base_energy", 3.8)
		br.add_child(bl)
		lantern_lights.append(bl)

	_build_ambient_particles(decor, null, &"frozen_lake")

func _build_outer_gale_canyon(decor: Node3D) -> void:
	var mats: Dictionary = _make_shared_decor_mats()
	var banner_cloth_mat := StandardMaterial3D.new()
	banner_cloth_mat.albedo_color = Color(0.76, 0.22, 0.16, 1.0)
	banner_cloth_mat.roughness = 0.72
	banner_cloth_mat.emission_enabled = true
	banner_cloth_mat.emission = Color(0.55, 0.14, 0.10)
	banner_cloth_mat.emission_energy_multiplier = 0.28

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.15, 0.14, 0.14, 1.0); iron_mat.metallic = 0.70; iron_mat.roughness = 0.52
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(1.0, 0.52, 0.18, 1.0); ember_mat.emission_enabled = true; ember_mat.emission = Color(1.0, 0.44, 0.12); ember_mat.emission_energy_multiplier = 4.2

	_build_sumie_mist_layers(decor, Color(0.38, 0.18, 0.14, 1.0), Color(0.56, 0.34, 0.26, 1.0))

	# 6 Clan War-Banners along North & South canyon rims that visibly pivot & whip into the crosswind!
	var banner_spots: Array[Vector3] = [
		Vector3(-9.5, 0.6, -9.4), Vector3(0.0, 0.6, -9.4), Vector3(9.5, 0.6, -9.4),
		Vector3(-9.5, 0.6, 9.4), Vector3(0.0, 0.6, 9.4), Vector3(9.5, 0.6, 9.4),
	]
	for bp: Vector3 in banner_spots:
		var bn: Dictionary = ShrineMeshKit.build_canyon_banner(mats["timber"], banner_cloth_mat, mats["gold"])
		var bn_root: Node3D = bn["root"]
		bn_root.position = bp
		decor.add_child(bn_root)
		canyon_banner_pivots.append(bn["pivot"])

	# 4 Signal Fire Braziers at West/East canyon entrances casting warm dusk firelight
	for fp: Vector3 in [Vector3(-13.8, 0.0, -5.8), Vector3(-13.8, 0.0, 5.8), Vector3(13.8, 0.0, -5.8), Vector3(13.8, 0.0, 5.8)]:
		var br := ShrineMeshKit.build_iron_brazier(iron_mat, ember_mat)
		br.position = fp
		decor.add_child(br)
		var bl := OmniLight3D.new()
		bl.position = Vector3(-signf(fp.x) * 1.4, 2.2, 0.0)
		bl.light_color = Color(1.0, 0.56, 0.24, 1.0)
		bl.light_energy = 4.4; bl.omni_range = 15.0; bl.omni_attenuation = 1.18; bl.shadow_enabled = false
		bl.set_meta("base_energy", 4.4)
		br.add_child(bl)
		lantern_lights.append(bl)

	_build_ambient_particles(decor, null, &"gale_canyon")

func _build_outer_shrine(decor: Node3D) -> void:
	var mats: Dictionary = _make_shared_decor_mats()
	_build_sumie_mist_layers(decor, Color(0.22, 0.32, 0.46, 1.0), Color(0.38, 0.52, 0.68, 1.0))
	for cx: float in [-12.25, 12.25]:
		for cz: float in [-12.25, 12.25]:
			var post := MeshInstance3D.new()
			post.mesh = ShrineMeshKit.create_beveled_box(Vector3(1.04, 2.55, 1.04), 0.10)
			post.position = Vector3(cx, 1.28, cz); post.material_override = mats["stone"]; decor.add_child(post)
			var cap_roof := MeshInstance3D.new()
			cap_roof.mesh = ShrineMeshKit.create_curved_roof(1.58, 1.58, 0.52, 0.25, 0.26, 0.12)
			cap_roof.position = Vector3(cx, 2.52, cz); cap_roof.material_override = mats["roof"]; decor.add_child(cap_roof)
			var orb := MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = 0.12; sm.height = 0.24; orb.mesh = sm
			orb.position = Vector3(cx, 3.12, cz); orb.material_override = mats["gold"]; decor.add_child(orb)

	var shrine := Node3D.new(); shrine.name = "NorthShrineHall"; shrine.position = Vector3(0.0, 0.0, -15.4); decor.add_child(shrine)
	_add_decor_box(shrine, Vector3(0.0, 0.45, 0.0), Vector3(12.2, 0.9, 5.4), mats["stone"])
	_add_decor_box(shrine, Vector3(0.0, 2.5, -0.5), Vector3(9.4, 3.2, 3.6), mats["timber"])
	for px: float in [-4.8, -2.2, 2.2, 4.8]:
		_add_decor_cyl(shrine, Vector3(px, 2.4, 1.75), 0.22, 3.2, mats["vermilion"])
	var lower_eave := MeshInstance3D.new()
	lower_eave.mesh = ShrineMeshKit.create_curved_roof(15.2, 7.6, 1.65, 0.72, 0.28, 0.42)
	lower_eave.position = Vector3(0.0, 4.05, 0.55); lower_eave.material_override = mats["roof"]; shrine.add_child(lower_eave)
	_add_decor_box(shrine, Vector3(0.0, 2.0, 1.35), Vector3(2.5, 2.2, 0.14), mats["glow"])

	var torii := Node3D.new(); torii.name = "SouthToriiGate"; torii.position = Vector3(0.0, 0.0, 13.75); decor.add_child(torii)
	for tx: float in [-3.15, 3.15]:
		_add_decor_cyl(torii, Vector3(tx, 2.45, 0.0), 0.26, 4.9, mats["vermilion"])
	_add_decor_box(torii, Vector3(0.0, 3.95, 0.0), Vector3(7.9, 0.32, 0.36), mats["vermilion"])
	var kasagi := MeshInstance3D.new()
	kasagi.mesh = ShrineMeshKit.create_torii_kasagi(9.6, 0.42, 0.62, 0.44)
	kasagi.position = Vector3(0.0, 4.78, 0.0); kasagi.material_override = mats["vermilion"]; torii.add_child(kasagi)
	var shimagi := MeshInstance3D.new()
	shimagi.mesh = ShrineMeshKit.create_torii_kasagi(10.1, 0.22, 0.78, 0.48)
	shimagi.position = Vector3(0.0, 5.18, 0.0); shimagi.material_override = mats["timber"]; torii.add_child(shimagi)

	for i in range(4):
		var lp: Vector3 = [Vector3(-9.2, 0.0, -12.95), Vector3(9.2, 0.0, -12.95), Vector3(-9.2, 0.0, 12.95), Vector3(9.2, 0.0, 12.95)][i]
		var lan := Node3D.new(); lan.position = lp; decor.add_child(lan)
		_add_decor_cyl(lan, Vector3(0.0, 0.22, 0.0), 0.56, 0.44, mats["stone"], 6)
		_add_decor_cyl(lan, Vector3(0.0, 1.05, 0.0), 0.22, 1.28, mats["stone"], 6)
		_add_decor_cyl(lan, Vector3(0.0, 2.08, 0.0), 0.34, 0.60, mats["glow"], 6)
		var lcap := MeshInstance3D.new(); lcap.mesh = ShrineMeshKit.create_hex_lantern_cap(0.84, 0.58)
		lcap.position = Vector3(0.0, 2.34, 0.0); lcap.material_override = mats["roof"]; lan.add_child(lcap)
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 2.25, -1.55 if lp.z > 0.0 else 1.55)
		light.light_color = Color(1.0, 0.64, 0.26, 1.0); light.light_energy = 4.35; light.omni_range = 14.5; light.omni_attenuation = 1.18; light.shadow_enabled = false
		light.set_meta("base_energy", 4.35); lan.add_child(light); lantern_lights.append(light)

	for rs: Dictionary in [
		{"pos": Vector3(-14.6, -0.06, -5.8), "s": Vector3(1.45, 0.95, 1.15), "seed": 11},
		{"pos": Vector3(14.8, -0.06, -5.4), "s": Vector3(1.55, 1.05, 1.20), "seed": 13},
		{"pos": Vector3(16.2, -0.06, 4.2), "s": Vector3(1.35, 0.85, 1.10), "seed": 14},
		{"pos": Vector3(-14.8, -0.06, 4.6), "s": Vector3(1.30, 0.82, 1.05), "seed": 15},
	]:
		var rmi := MeshInstance3D.new(); var szv: Vector3 = rs["s"]
		rmi.mesh = ShrineMeshKit.create_garden_rock(szv.x, szv.y, szv.z, int(rs["seed"]))
		rmi.position = rs["pos"]; rmi.material_override = mats["rock"]; decor.add_child(rmi)

	var foliage_shader: Shader = load("res://shaders/sumie_foliage.gdshader") if ResourceLoader.exists("res://shaders/sumie_foliage.gdshader") else null
	var cluster_tex := _load_tex("res://assets/textures/maple_canopy_cluster.png")
	var leaf_single := _load_tex("res://assets/textures/maple_leaf_single.png")
	var f_dark := _make_foliage_mat(foliage_shader, cluster_tex, Color(0.72, 0.58, 0.58, 1.0), Color(0.85, 0.25, 0.16, 1.0), 0.18)
	var f_mid := _make_foliage_mat(foliage_shader, cluster_tex, Color(1.0, 0.88, 0.84, 1.0), Color(1.0, 0.38, 0.22, 1.0), 0.28)
	var f_bright := _make_foliage_mat(foliage_shader, cluster_tex, Color(1.12, 0.96, 0.88, 1.0), Color(1.0, 0.54, 0.28, 1.0), 0.38)
	for ms: Dictionary in [
		{"pos": Vector3(-15.2, -0.06, -10.8), "scale": 1.12, "seed": 201},
		{"pos": Vector3(15.2, -0.06, -10.4), "scale": 1.08, "seed": 202},
		{"pos": Vector3(-15.5, -0.06, 8.6), "scale": 1.05, "seed": 203},
		{"pos": Vector3(15.4, -0.06, 9.0), "scale": 1.14, "seed": 204},
		{"pos": Vector3(-15.0, -0.06, -1.2), "scale": 0.98, "seed": 205},
		{"pos": Vector3(15.1, -0.06, -0.6), "scale": 1.02, "seed": 206},
	]:
		var tree := ShrineMeshKit.build_stylized_maple_tree(mats["timber"], f_dark, f_mid, f_bright, null, int(ms["seed"]), float(ms["scale"]))
		tree.position = ms["pos"]; decor.add_child(tree)

	_build_ambient_particles(decor, leaf_single, &"shrine")

# ==============================================================================
# SHARED MATERIAL & PARTICLE HELPERS
# ==============================================================================

func _make_reflective_mat() -> StandardMaterial3D:
	var refl_mat := StandardMaterial3D.new()
	refl_mat.albedo_color = Color(0.68, 0.72, 0.76, 1.0)
	var refl_tex := _load_tex("res://assets/textures/reflective_stone_albedo.png")
	if refl_tex != null:
		refl_mat.albedo_texture = refl_tex
		refl_mat.albedo_color = Color(0.95, 0.96, 0.98, 1.0)
	var refl_nrm := _load_tex("res://assets/textures/reflective_stone_normal.png")
	if refl_nrm != null:
		refl_mat.normal_enabled = true; refl_mat.normal_texture = refl_nrm; refl_mat.normal_scale = 1.15
	refl_mat.roughness = 0.28; refl_mat.metallic = 0.26
	return refl_mat

func _make_gold_trim_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.84, 0.70, 0.40, 1.0); m.roughness = 0.26; m.metallic = 0.72
	m.emission_enabled = true; m.emission = Color(0.70, 0.56, 0.28); m.emission_energy_multiplier = 0.38
	return m

func _make_pillar_crest_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.76, 0.88, 0.96, 1.0); m.roughness = 0.22; m.metallic = 0.45
	m.emission_enabled = true; m.emission = Color(0.55, 0.78, 0.92); m.emission_energy_multiplier = 0.55
	return m

func _make_absorbing_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.14, 0.15, 0.18, 1.0)
	var abs_tex := _load_tex("res://assets/textures/absorbing_stone_albedo.png")
	if abs_tex != null: m.albedo_texture = abs_tex; m.albedo_color = Color(0.84, 0.86, 0.90, 1.0)
	var abs_nrm := _load_tex("res://assets/textures/absorbing_stone_normal.png")
	if abs_nrm != null: m.normal_enabled = true; m.normal_texture = abs_nrm; m.normal_scale = 1.35
	m.roughness = 0.94; m.metallic = 0.02
	return m

func _make_roof_material() -> StandardMaterial3D:
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(1.0, 1.04, 1.12, 1.0)
	var roof_tex := _load_tex("res://assets/textures/roof_tile_albedo.png")
	if roof_tex != null: roof_mat.albedo_texture = roof_tex; roof_mat.uv1_scale = Vector3(2.2, 1.5, 1.0)
	else: roof_mat.albedo_color = Color(0.18, 0.22, 0.28, 1.0)
	var roof_nrm := _load_tex("res://assets/textures/roof_tile_normal.png")
	if roof_nrm != null: roof_mat.normal_enabled = true; roof_mat.normal_texture = roof_nrm; roof_mat.normal_scale = 1.35
	roof_mat.roughness = 0.44; roof_mat.metallic = 0.24
	roof_mat.emission_enabled = true; roof_mat.emission = Color(0.08, 0.11, 0.16); roof_mat.emission_energy_multiplier = 0.45
	return roof_mat

func _make_shared_decor_mats() -> Dictionary:
	var vermilion_mat := StandardMaterial3D.new(); vermilion_mat.albedo_color = Color(0.68, 0.18, 0.14, 1.0); vermilion_mat.roughness = 0.50; vermilion_mat.metallic = 0.08
	var timber_mat := StandardMaterial3D.new(); timber_mat.albedo_color = Color(0.12, 0.085, 0.075, 1.0); timber_mat.roughness = 0.84
	var stone_mat := StandardMaterial3D.new(); stone_mat.albedo_color = Color(0.42, 0.44, 0.48, 1.0); stone_mat.roughness = 0.84
	var rock_mat := StandardMaterial3D.new(); rock_mat.albedo_color = Color(0.18, 0.21, 0.25, 1.0); rock_mat.roughness = 0.92
	var glow_mat := StandardMaterial3D.new(); glow_mat.albedo_color = Color(1.0, 0.82, 0.46, 1.0); glow_mat.emission_enabled = true; glow_mat.emission = Color(1.0, 0.66, 0.24, 1.0); glow_mat.emission_energy_multiplier = 3.6
	var gold_mat := StandardMaterial3D.new(); gold_mat.albedo_color = Color(0.84, 0.70, 0.38, 1.0); gold_mat.roughness = 0.28; gold_mat.metallic = 0.78
	return {"vermilion": vermilion_mat, "timber": timber_mat, "roof": _make_roof_material(), "stone": stone_mat, "rock": rock_mat, "glow": glow_mat, "gold": gold_mat}

func _create_static_box(p_name: String, p_pos: Vector3, p_size: Vector3, mat: Material, is_reflective: bool, use_bevel: bool = false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = p_name; body.position = p_pos
	body.collision_layer = 1; body.collision_mask = 0
	body.set_meta("reflective_stone", is_reflective)
	var col := CollisionShape3D.new(); var shape := BoxShape3D.new(); shape.size = p_size; col.shape = shape; body.add_child(col)
	var mi := MeshInstance3D.new()
	if use_bevel: mi.mesh = ShrineMeshKit.create_beveled_box(p_size, 0.09)
	else:
		var bm := BoxMesh.new(); bm.size = p_size; mi.mesh = bm
	mi.material_override = mat; body.add_child(mi)
	return body

func _make_foliage_mat(shader: Shader, tex: Texture2D, tint: Color, rim: Color, rim_str: float) -> Material:
	if shader != null and tex != null:
		var sm := ShaderMaterial.new(); sm.shader = shader
		sm.set_shader_parameter("leaf_tex", tex); sm.set_shader_parameter("tint_color", tint)
		sm.set_shader_parameter("rim_color", rim); sm.set_shader_parameter("rim_strength", rim_str)
		sm.set_shader_parameter("sway_amount", 0.085); sm.set_shader_parameter("sway_speed", 1.55); sm.set_shader_parameter("alpha_cut", 0.36)
		return sm
	var fb := StandardMaterial3D.new(); fb.albedo_color = tint; fb.cull_mode = BaseMaterial3D.CULL_DISABLED
	return fb

func _build_sumie_mist_layers(decor: Node3D, flank_col: Color, center_col: Color) -> void:
	var mist_shader: Shader = load("res://shaders/sumie_mist.gdshader") if ResourceLoader.exists("res://shaders/sumie_mist.gdshader") else null
	var mist_tex := _load_tex("res://assets/textures/ink_mist_cloud.png")
	if mist_shader == null or mist_tex == null: return
	for idx in range(4):
		var fs: Dictionary = [
			{"pos": Vector3(-18.5, 0.22, 0.0), "size": Vector2(18.0, 32.0), "op": 0.30, "col": flank_col},
			{"pos": Vector3(18.5, 0.22, 0.0), "size": Vector2(18.0, 32.0), "op": 0.30, "col": flank_col},
			{"pos": Vector3(0.0, 0.18, -16.8), "size": Vector2(36.0, 12.0), "op": 0.26, "col": flank_col},
			{"pos": Vector3(0.0, 0.14, 0.0), "size": Vector2(26.0, 26.0), "op": 0.07, "col": center_col},
		][idx]
		var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = fs["size"]; mi.mesh = pm; mi.position = fs["pos"]
		var sm := ShaderMaterial.new(); sm.shader = mist_shader
		sm.set_shader_parameter("mist_tex", mist_tex); sm.set_shader_parameter("mist_color", fs["col"])
		sm.set_shader_parameter("opacity", float(fs["op"])); sm.set_shader_parameter("scroll_a", Vector2(0.012, 0.007))
		sm.set_shader_parameter("scroll_b", Vector2(-0.008, 0.011)); sm.set_shader_parameter("uv_scale", 1.8); sm.set_shader_parameter("radial_fade", 0.48)
		mi.material_override = sm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; decor.add_child(mi)

func _build_ambient_particles(decor: Node3D, leaf_tex: Texture2D, theme: StringName) -> void:
	maple_particles = GPUParticles3D.new()
	maple_particles.name = "AmbientFallingParticles"
	maple_particles.position = Vector3(0.0, 5.8, 0.0)
	maple_particles.amount = 60 if theme == &"frozen_lake" else (44 if theme == &"gale_canyon" else 30)
	maple_particles.lifetime = 6.5
	maple_particles.preprocess = 3.0
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(16.0, 1.2, 12.0)
	pmat.direction = Vector3(0.15, -0.35, 1.0) if theme == &"gale_canyon" else Vector3(0.35, -1.0, 0.20)
	pmat.spread = 24.0
	pmat.initial_velocity_min = 3.5 if theme == &"gale_canyon" else 0.65
	pmat.initial_velocity_max = 6.5 if theme == &"gale_canyon" else 1.45
	pmat.gravity = Vector3(0.0, -0.30, 0.0)
	pmat.scale_min = 0.12; pmat.scale_max = 0.28
	maple_particles.process_material = pmat

	if theme == &"shrine" and leaf_tex != null:
		var lq := QuadMesh.new(); lq.size = Vector2(0.85, 0.85)
		var lm := StandardMaterial3D.new(); lm.albedo_texture = leaf_tex; lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; lm.alpha_scissor_threshold = 0.35; lm.cull_mode = BaseMaterial3D.CULL_DISABLED; lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lq.material = lm; maple_particles.draw_pass_1 = lq
	else:
		var sph := SphereMesh.new(); sph.radius = 0.32; sph.height = 0.64; sph.radial_segments = 6; sph.rings = 4
		var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		match theme:
			&"frozen_lake": fm.albedo_color = Color(0.92, 0.96, 1.0, 0.88)
			&"gale_canyon": fm.albedo_color = Color(0.96, 0.78, 0.56, 0.78)
			&"shoji_manor": fm.albedo_color = Color(1.0, 0.84, 0.48, 0.82)
			_: fm.albedo_color = Color(0.55, 0.96, 0.75, 0.82)
		sph.material = fm; maple_particles.draw_pass_1 = sph
	maple_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decor.add_child(maple_particles)

func _add_decor_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, cast_sh: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.position = pos; mi.material_override = mat
	if not cast_sh: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi); return mi

func _add_decor_cyl(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material, segs: int = 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = radius; cm.bottom_radius = radius * 1.08; cm.height = height; cm.radial_segments = segs
	mi.mesh = cm; mi.position = pos; mi.material_override = mat; parent.add_child(mi); return mi

func _add_multimesh_batch(
	parent: Node3D,
	batch_name: String,
	mesh: Mesh,
	mat: Material,
	transforms: Array[Transform3D],
	cast_sh: bool = false
) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	multimesh_batch_count += 1
	multimesh_instance_count += transforms.size()
	return mmi

# ==============================================================================
# 5. DOJO COURTYARD ("影流竹庭 · 演武道场") — Serene Moonlit Bamboo Training Yard
# ==============================================================================

func _build_floor_dojo(floor_root: Node3D) -> void:
	var hs: Vector2 = map_def.get_effective_half_size()
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "DojoCourtyardFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(hs.x * 2.0, hs.y * 2.0)
	floor_mesh.mesh = plane
	var tile_tex := _load_tex("res://assets/textures/stone_floor_albedo.png")
	var tile_nrm := _load_tex("res://assets/textures/stone_floor_normal.png")
	var tile_rough := _load_tex("res://assets/textures/stone_floor_roughness.png")
	var floor_shader: Shader = load("res://shaders/sumie_floor.gdshader") if ResourceLoader.exists("res://shaders/sumie_floor.gdshader") else null
	if floor_shader != null and tile_tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = floor_shader
		sm.set_shader_parameter("albedo_tex", tile_tex)
		if tile_nrm != null: sm.set_shader_parameter("normal_tex", tile_nrm)
		if tile_rough != null: sm.set_shader_parameter("roughness_tex", tile_rough)
		sm.set_shader_parameter("tile_repeat", 4.0)
		sm.set_shader_parameter("normal_strength", 0.92)
		sm.set_shader_parameter("arena_half_extent", hs.x)
		sm.set_shader_parameter("tint_color", Color(0.84, 0.95, 0.90, 1.0))
		sm.set_shader_parameter("moss_color", Color(0.10, 0.28, 0.19, 1.0))
		sm.set_shader_parameter("moss_strength", 0.56)
		sm.set_shader_parameter("puddle_strength", 0.45)
		floor_mesh.material_override = sm
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(floor_mesh)

	# Subtle painted golden dojo distance gauge rings (5.5m & 8.5m) for range readability
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.78, 0.68, 0.42, 0.42)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.roughness = 0.65
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for r_val: float in [5.5, 8.5]:
		var gm := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r_val - 0.035
		tm.outer_radius = r_val + 0.035
		tm.rings = 56
		tm.ring_segments = 8
		gm.mesh = tm
		gm.position = Vector3(0.0, 0.024, 0.0)
		gm.scale = Vector3(1.0, 0.18, 1.0)
		gm.material_override = ring_mat
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		floor_root.add_child(gm)

	var outer_ground := MeshInstance3D.new()
	outer_ground.name = "DojoOuterMossGround"
	var outer_plane := PlaneMesh.new()
	outer_plane.size = Vector2(72.0, 72.0)
	outer_ground.mesh = outer_plane
	outer_ground.position = Vector3(0.0, -0.08, 0.0)
	var outer_mat := StandardMaterial3D.new()
	var gravel_tex := _load_tex("res://assets/textures/outer_gravel_albedo.png")
	if gravel_tex != null:
		outer_mat.albedo_texture = gravel_tex
		outer_mat.albedo_color = Color(0.56, 0.72, 0.64, 1.0)
		outer_mat.uv1_scale = Vector3(14.0, 14.0, 1.0)
	else:
		outer_mat.albedo_color = Color(0.08, 0.14, 0.12, 1.0)
	outer_mat.roughness = 0.94
	outer_ground.material_override = outer_mat
	outer_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(outer_ground)

func _build_outer_dojo(decor: Node3D) -> void:
	var mats: Dictionary = _make_shared_decor_mats()
	var hs: Vector2 = map_def.get_effective_half_size()
	_build_sumie_mist_layers(decor, Color(0.08, 0.22, 0.19, 1.0), Color(0.18, 0.36, 0.30, 1.0))

	# Bamboo stalk & emerald foliage materials
	var bamboo_stalk := StandardMaterial3D.new()
	bamboo_stalk.albedo_color = Color(0.18, 0.38, 0.26, 1.0)
	bamboo_stalk.roughness = 0.42
	var bamboo_node := StandardMaterial3D.new()
	bamboo_node.albedo_color = Color(0.32, 0.50, 0.34, 1.0)
	bamboo_node.roughness = 0.55

	# Sumi-e wind-swaying alpha-cutout bamboo canopy shader material (replaces blocky BoxMesh sticks!)
	var bamboo_tex := _load_tex("res://assets/textures/bamboo_leaf_cluster.png")
	var fol_shader: Shader = load("res://shaders/sumie_foliage.gdshader") if ResourceLoader.exists("res://shaders/sumie_foliage.gdshader") else null
	var bamboo_fol_mat: Material = null
	if fol_shader != null and bamboo_tex != null:
		var bsm := ShaderMaterial.new()
		bsm.shader = fol_shader
		bsm.set_shader_parameter("leaf_tex", bamboo_tex)
		bsm.set_shader_parameter("tint_color", Color(0.84, 0.98, 0.88, 1.0))
		bsm.set_shader_parameter("rim_color", Color(0.42, 0.86, 0.70, 1.0))
		bsm.set_shader_parameter("rim_strength", 0.24)
		bsm.set_shader_parameter("sway_amount", 0.095)
		bsm.set_shader_parameter("alpha_cut", 0.32)
		bamboo_fol_mat = bsm
	else:
		var bfb := StandardMaterial3D.new()
		bfb.albedo_color = Color(0.16, 0.38, 0.26, 1.0)
		bfb.roughness = 0.72
		if bamboo_tex != null:
			bfb.albedo_texture = bamboo_tex
			bfb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			bfb.alpha_scissor_threshold = 0.32
			bfb.cull_mode = BaseMaterial3D.CULL_DISABLED
		bamboo_fol_mat = bfb

	# North Dojo Wooden Hall & Curved Veranda Roof overlooking the courtyard
	var hall := Node3D.new()
	hall.name = "DojoNorthPavilion"
	hall.position = Vector3(0.0, 0.0, -(hs.y + 3.4))
	decor.add_child(hall)
	_add_decor_box(hall, Vector3(0.0, 0.35, 0.0), Vector3(14.5, 0.70, 4.4), mats["timber"])
	_add_decor_box(hall, Vector3(0.0, 1.85, -0.4), Vector3(11.6, 2.35, 2.6), mats["timber"])
	# Backlit dojo shoji windows on pavilion front
	for wx: float in [-4.0, -1.4, 1.4, 4.0]:
		_add_decor_box(hall, Vector3(wx, 1.85, 0.94), Vector3(2.0, 1.75, 0.10), mats["glow"], false)
	# Ornate Golden-Framed Dojo Signboard ("影流演武") above pavilion entrance
	_add_decor_box(hall, Vector3(0.0, 2.75, 1.15), Vector3(2.8, 0.68, 0.14), mats["gold"], false)
	_add_decor_box(hall, Vector3(0.0, 2.75, 1.20), Vector3(2.52, 0.50, 0.10), mats["timber"], false)
	var h_roof := MeshInstance3D.new()
	h_roof.mesh = ShrineMeshKit.create_curved_roof(16.6, 5.8, 1.55, 1.05, 0.28, 0.25)
	h_roof.position = Vector3(0.0, 3.25, 0.0)
	h_roof.material_override = mats["roof"]
	hall.add_child(h_roof)

	# Authentic Dojo Environmental Props: Wooden Bokken Weapon Racks & Stone Tsukubai Basin along perimeter!
	var rack_x_list: Array[float] = [-6.8, 6.8]
	for rx: float in rack_x_list:
		var rack := Node3D.new()
		rack.position = Vector3(rx, 0.0, -(hs.y + 1.35))
		decor.add_child(rack)
		_add_decor_box(rack, Vector3(-0.65, 0.62, 0.0), Vector3(0.10, 1.24, 0.16), mats["timber"])
		_add_decor_box(rack, Vector3(0.65, 0.62, 0.0), Vector3(0.10, 1.24, 0.16), mats["timber"])
		for ry: float in [0.42, 0.78, 1.08]:
			_add_decor_box(rack, Vector3(0.0, ry, 0.04), Vector3(1.55, 0.055, 0.06), mats["gold"] if ry > 1.0 else mats["timber"])

	# Stone Tsukubai water basin & bamboo water ladle at Southwest veranda corner
	var basin := Node3D.new()
	basin.position = Vector3(-hs.x - 1.6, 0.0, hs.y - 3.0)
	decor.add_child(basin)
	_add_decor_cyl(basin, Vector3(0.0, 0.34, 0.0), 0.58, 0.68, mats["rock"], 12)
	var water_disc := _add_decor_cyl(basin, Vector3(0.0, 0.69, 0.0), 0.44, 0.03, mats["water"] if mats.has("water") else bamboo_stalk, 12)
	water_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spout := _add_decor_cyl(basin, Vector3(-0.35, 0.92, 0.0), 0.05, 0.72, bamboo_stalk, 8)
	spout.rotation_degrees = Vector3(0.0, 0.0, -72.0)

	# Scattered Sumi-e Bamboo Leaves resting near courtyard stone corners (A3 MultiMesh batched)
	var b_single := _load_tex("res://assets/textures/bamboo_leaf_single.png")
	if b_single != null:
		var bl_mat := StandardMaterial3D.new()
		bl_mat.albedo_texture = b_single
		bl_mat.albedo_color = Color(0.86, 0.95, 0.88, 0.90)
		bl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		bl_mat.alpha_scissor_threshold = 0.30
		var bq := PlaneMesh.new(); bq.size = Vector2(0.42, 0.42)
		var rng_l := RandomNumberGenerator.new(); rng_l.seed = 8812
		var dojo_leaf_xforms: Array[Transform3D] = []
		for bc_pt: Vector2 in [Vector2(-9.2, -8.8), Vector2(9.2, -8.8), Vector2(-9.4, 8.6), Vector2(9.4, 8.6), Vector2(-9.6, 0.5), Vector2(9.6, -0.8)]:
			for _bl in range(4):
				var p2 := bc_pt + Vector2(rng_l.randf_range(-1.3, 1.3), rng_l.randf_range(-1.3, 1.3))
				var pos := Vector3(clampf(p2.x, -hs.x + 0.5, hs.x - 0.5), 0.018, clampf(p2.y, -hs.y + 0.5, hs.y - 0.5))
				var sc_l: float = rng_l.randf_range(0.72, 1.28)
				var b := Basis(Vector3.UP, rng_l.randf_range(0.0, TAU)).scaled(Vector3(sc_l, 1.0, sc_l))
				dojo_leaf_xforms.append(Transform3D(b, pos))
		_add_multimesh_batch(decor, "DojoFloorLeavesBatch", bq, bl_mat, dojo_leaf_xforms, false)

	# 4 Warm Stone / Paper Dojo Lanterns framing the courtyard corners
	for lp: Vector3 in [
		Vector3(-hs.x - 1.5, 0.0, -hs.y - 1.5),
		Vector3(hs.x + 1.5, 0.0, -hs.y - 1.5),
		Vector3(-hs.x - 1.5, 0.0, hs.y + 1.5),
		Vector3(hs.x + 1.5, 0.0, hs.y + 1.5),
	]:
		var lamp := ShrineMeshKit.build_andon_lamp(mats["timber"], mats["glow"])
		lamp.position = lp
		decor.add_child(lamp)
		var l := OmniLight3D.new()
		l.position = Vector3(0.0, 1.5, 0.0)
		l.light_color = Color(1.0, 0.78, 0.44, 1.0)
		l.light_energy = 3.2
		l.omni_range = 12.0
		l.omni_attenuation = 1.2
		l.shadow_enabled = false
		l.set_meta("base_energy", 3.2)
		lamp.add_child(l)
		lantern_lights.append(l)

	# Sculpted Sumi-e Bamboo Groves (A3 MultiMesh batched: 336+ nodes -> 3 MultiMesh draw calls!)
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = 7701
	var cluster_centers: Array[Vector2] = [
		Vector2(-12.6, -7.2), Vector2(-13.4, -2.6), Vector2(-12.8, 2.2), Vector2(-13.2, 7.2),
		Vector2(12.6, -7.2), Vector2(13.4, -2.6), Vector2(12.8, 2.2), Vector2(13.2, 7.2),
		Vector2(-7.8, 12.8), Vector2(-3.2, 13.4), Vector2(3.2, 13.4), Vector2(7.8, 12.8),
		Vector2(-10.8, -12.6), Vector2(10.8, -12.6),
	]
	var unit_cyl := CylinderMesh.new()
	unit_cyl.top_radius = 1.0; unit_cyl.bottom_radius = 1.0; unit_cyl.height = 1.0; unit_cyl.radial_segments = 8
	var leaf_quad := PlaneMesh.new()
	leaf_quad.size = Vector2(2.45, 2.45)
	var stalk_xforms: Array[Transform3D] = []
	var node_xforms: Array[Transform3D] = []
	var canopy_xforms: Array[Transform3D] = []
	for cc: Vector2 in cluster_centers:
		for si in range(4):
			var ox: float = rng_b.randf_range(-1.15, 1.15)
			var oz: float = rng_b.randf_range(-1.15, 1.15)
			var bh: float = rng_b.randf_range(4.4, 6.8)
			var br: float = rng_b.randf_range(0.075, 0.115)
			var rx_rad: float = deg_to_rad(rng_b.randf_range(-5.5, 5.5))
			var rz_rad: float = deg_to_rad(rng_b.randf_range(-5.5, 5.5))
			var stalk_b := Basis.from_euler(Vector3(rx_rad, 0.0, rz_rad)).scaled(Vector3(br, bh, br))
			stalk_xforms.append(Transform3D(stalk_b, Vector3(cc.x + ox, bh * 0.5, cc.y + oz)))
			var node_b := Basis.IDENTITY.scaled(Vector3(br * 1.28, 0.08, br * 1.28))
			node_xforms.append(Transform3D(node_b, Vector3(cc.x + ox, bh * 0.38, cc.y + oz)))
			node_xforms.append(Transform3D(node_b, Vector3(cc.x + ox, bh * 0.68, cc.y + oz)))
			var grp_pos := Vector3(cc.x + ox, bh - 0.65, cc.y + oz)
			for li in range(3):
				var ang: float = (float(li) / 3.0) * TAU + rng_b.randf_range(-0.35, 0.35)
				var c_pos := grp_pos + Vector3(cos(ang) * 0.35, rng_b.randf_range(-0.45, 0.45), sin(ang) * 0.35)
				var c_rot := Vector3(rng_b.randf_range(-0.32, 0.32), ang, rng_b.randf_range(-0.28, 0.28))
				var sc_c: float = rng_b.randf_range(0.82, 1.18)
				var c_b := Basis.from_euler(c_rot).scaled(Vector3(sc_c, 1.0, sc_c))
				canopy_xforms.append(Transform3D(c_b, c_pos))
	_add_multimesh_batch(decor, "DojoBambooStalksBatch", unit_cyl, bamboo_stalk, stalk_xforms, true)
	_add_multimesh_batch(decor, "DojoBambooNodesBatch", unit_cyl, bamboo_node, node_xforms, false)
	_add_multimesh_batch(decor, "DojoBambooCanopyBatch", leaf_quad, bamboo_fol_mat, canopy_xforms, false)

	# Drifting jade firefly / bamboo leaf motes
	_build_ambient_particles(decor, null, &"dojo")

# ==============================================================================
# 6. FOG OF WAR 3D VEIL, INTERACTIVE NON-COLLIDING COVER PROPS & LARGE MAP THEMES
# ==============================================================================

func _build_fog_of_war_plane() -> void:
	var fow_shader: Shader = load("res://shaders/sumie_fog_of_war.gdshader") if ResourceLoader.exists("res://shaders/sumie_fog_of_war.gdshader") else null
	if fow_shader == null:
		return
	var hs: Vector2 = map_def.get_effective_half_size()
	fog_of_war_mesh = MeshInstance3D.new()
	fog_of_war_mesh.name = "FogOfWarVeil"
	var pm := PlaneMesh.new()
	pm.size = Vector2(hs.x * 2.0 + 48.0, hs.y * 2.0 + 48.0)
	fog_of_war_mesh.mesh = pm
	fog_of_war_mesh.position = Vector3(0.0, 2.95, 0.0)
	fog_of_war_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	fog_of_war_mat = ShaderMaterial.new()
	fog_of_war_mat.shader = fow_shader
	fog_of_war_mat.set_shader_parameter("map_half_size", hs)
	fog_of_war_mat.set_shader_parameter("fog_enabled", 0.0)
	var mist_tex := _load_tex("res://assets/textures/ink_mist_cloud.png")
	if mist_tex != null:
		fog_of_war_mat.set_shader_parameter("mist_tex", mist_tex)
	match map_def.theme_id:
		&"mist_bamboo":
			fog_of_war_mat.set_shader_parameter("fog_dark_color", Color(0.010, 0.022, 0.026, 1.0))
			fog_of_war_mat.set_shader_parameter("fog_explored_color", Color(0.020, 0.042, 0.046, 1.0))
			fog_of_war_mat.set_shader_parameter("fog_edge_ink", Color(0.08, 0.19, 0.18, 1.0))
		&"crimson_palace", &"shoji_manor":
			fog_of_war_mat.set_shader_parameter("fog_dark_color", Color(0.022, 0.014, 0.018, 1.0))
			fog_of_war_mat.set_shader_parameter("fog_explored_color", Color(0.046, 0.028, 0.030, 1.0))
			fog_of_war_mat.set_shader_parameter("fog_edge_ink", Color(0.18, 0.10, 0.11, 1.0))
		_:
			fog_of_war_mat.set_shader_parameter("fog_dark_color", Color(0.014, 0.020, 0.032, 1.0))
			fog_of_war_mat.set_shader_parameter("fog_explored_color", Color(0.026, 0.038, 0.058, 1.0))
			fog_of_war_mat.set_shader_parameter("fog_edge_ink", Color(0.10, 0.15, 0.23, 1.0))
	fog_of_war_mesh.material_override = fog_of_war_mat
	fog_of_war_mesh.visible = false
	add_child(fog_of_war_mesh)

func update_fog_of_war(
	vision_sys: VisionSystem,
	active_enabled: bool,
	delta: float,
	actors: Array[NinjaController] = [],
	arena: ArenaGeometry = null,
	proj_sys: ProjectileSystem = null,
	is_ffa_mode: bool = false
) -> void:
	if fog_of_war_mesh == null or fog_of_war_mat == null:
		return
	if not active_enabled or vision_sys == null or not vision_sys.enabled:
		fog_of_war_mesh.visible = false
		fog_of_war_mat.set_shader_parameter("fog_enabled", 0.0)
		return
	vision_sys.update_fog_texture_visual(delta, actors, arena, proj_sys, is_ffa_mode)
	var tex: ImageTexture = vision_sys.get_fog_texture()
	if tex != null:
		fog_of_war_mat.set_shader_parameter("fog_tex", tex)
	fog_of_war_mat.set_shader_parameter("map_half_size", vision_sys.map_half_size)
	fog_of_war_mat.set_shader_parameter("fog_enabled", 1.0)
	fog_of_war_mesh.visible = true

func _build_sight_occluders() -> void:
	var occs: Array[Dictionary] = map_def.get_effective_sight_occluders()
	if occs.is_empty():
		return
	var root_grp := Node3D.new()
	root_grp.name = "InteractiveSightOccluders"
	add_child(root_grp)

	var mats: Dictionary = _make_shared_decor_mats()
	var grass_dark := StandardMaterial3D.new()
	grass_dark.albedo_color = Color(0.08, 0.22, 0.16, 1.0); grass_dark.roughness = 0.84; grass_dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var grass_tip := StandardMaterial3D.new()
	grass_tip.albedo_color = Color(0.16, 0.36, 0.25, 1.0); grass_tip.roughness = 0.78; grass_tip.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flower_red := StandardMaterial3D.new()
	flower_red.albedo_color = Color(0.84, 0.16, 0.18, 1.0); flower_red.roughness = 0.56
	flower_red.emission_enabled = true; flower_red.emission = Color(0.68, 0.12, 0.14); flower_red.emission_energy_multiplier = 0.36
	var flower_pink := StandardMaterial3D.new()
	flower_pink.albedo_color = Color(0.92, 0.54, 0.62, 1.0); flower_pink.roughness = 0.56
	var reed_mat := StandardMaterial3D.new()
	reed_mat.albedo_color = Color(0.56, 0.52, 0.40, 1.0) if map_def.theme_id != &"frozen_lake" else Color(0.54, 0.68, 0.78, 1.0)
	reed_mat.roughness = 0.84; reed_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var reed_plume := StandardMaterial3D.new()
	reed_plume.albedo_color = Color(0.82, 0.76, 0.64, 1.0) if map_def.theme_id != &"frozen_lake" else Color(0.78, 0.88, 0.96, 1.0)
	reed_plume.roughness = 0.72
	var cloth_curt := StandardMaterial3D.new()
	if map_def.theme_id in [&"crimson_palace", &"shrine", &"gale_canyon"]:
		cloth_curt.albedo_color = Color(0.56, 0.13, 0.14, 0.94)
	else:
		cloth_curt.albedo_color = Color(0.12, 0.21, 0.34, 0.94)
	cloth_curt.roughness = 0.74; cloth_curt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cloth_hem := StandardMaterial3D.new()
	cloth_hem.albedo_color = Color(0.82, 0.68, 0.38, 1.0); cloth_hem.roughness = 0.38; cloth_hem.metallic = 0.32
	var stealth_ring_mat := StandardMaterial3D.new()
	stealth_ring_mat.albedo_color = Color(0.16, 0.34, 0.30, 0.26)
	stealth_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stealth_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bamboo_stalk := StandardMaterial3D.new()
	bamboo_stalk.albedo_color = Color(0.16, 0.38, 0.24, 1.0); bamboo_stalk.roughness = 0.44
	var bamboo_tex := _load_tex("res://assets/textures/bamboo_leaf_cluster.png")
	var maple_tex := _load_tex("res://assets/textures/maple_canopy_cluster.png")
	var fol_shader: Shader = load("res://shaders/sumie_foliage.gdshader") if ResourceLoader.exists("res://shaders/sumie_foliage.gdshader") else null
	var bamboo_fol := _make_foliage_mat(fol_shader, bamboo_tex, Color(0.76, 0.96, 0.84, 1.0), Color(0.32, 0.78, 0.62, 1.0), 0.22)
	var maple_dark := _make_foliage_mat(fol_shader, maple_tex, Color(0.72, 0.56, 0.56, 1.0), Color(0.85, 0.24, 0.16, 1.0), 0.18)
	var maple_mid := _make_foliage_mat(fol_shader, maple_tex, Color(1.0, 0.86, 0.82, 1.0), Color(1.0, 0.36, 0.22, 1.0), 0.26)
	var maple_hi := _make_foliage_mat(fol_shader, maple_tex, Color(1.08, 0.92, 0.84, 1.0), Color(1.0, 0.50, 0.26, 1.0), 0.34)

	var blade_mesh := BoxMesh.new(); blade_mesh.size = Vector3(0.14, 1.18, 0.04)
	var tall_reed_mesh := BoxMesh.new(); tall_reed_mesh.size = Vector3(0.06, 1.52, 0.04)
	var blossom_mesh := SphereMesh.new(); blossom_mesh.radius = 0.16; blossom_mesh.height = 0.22; blossom_mesh.radial_segments = 7; blossom_mesh.rings = 4
	var plume_mesh := CylinderMesh.new(); plume_mesh.top_radius = 0.02; plume_mesh.bottom_radius = 0.09; plume_mesh.height = 0.42; plume_mesh.radial_segments = 6

	for idx in range(occs.size()):
		var od: Dictionary = occs[idx]
		var oid: StringName = od.get("id", StringName("occ_%d" % idx))
		var center: Vector2 = od.get("center", Vector2.ZERO)
		var sz: Vector2 = od.get("size", Vector2(3.0, 3.0))
		var rad: float = float(od.get("radius", 1.6))
		var kind: StringName = od.get("kind", &"tall_grass")
		var mode: StringName = od.get("mode", &"brush")
		var has_yaw: bool = od.has("yaw_deg")
		var yaw_rad: float = deg_to_rad(float(od.get("yaw_deg", 0.0))) if has_yaw else float(od.get("angle", 0.0))
		var occ_scale_xz: float = clampf(float(od.get("scale", 1.0)), 0.25, 4.0)
		var occ_scale_y: float = clampf(float(od.get("scale_y", occ_scale_xz)), 0.25, 4.0)
		var vis_seed: int = int(od.get("seed", 0))
		var occ_base_y: float = _sample_map_ground_height(center)

		var node := Node3D.new()
		node.name = "Cover_" + String(oid)
		node.position = Vector3(center.x, occ_base_y, center.y)
		if absf(occ_scale_xz - 1.0) > 0.001 or absf(occ_scale_y - 1.0) > 0.001:
			node.scale = Vector3(occ_scale_xz, occ_scale_y, occ_scale_xz)
		if kind != &"curtain" and kind != &"shide_rope" and absf(yaw_rad) > 1e-4:
			node.rotation.y = -yaw_rad
		root_grp.add_child(node)

		var rng_o := RandomNumberGenerator.new()
		rng_o.seed = vis_seed if vis_seed != 0 else (abs(String(oid).hash()) + 1337)
		var pivots: Array[Node3D] = []
		var canopy_node: Node3D = null

		if kind == &"curtain":
			# Overhead hanging Noren / Palace Curtain (zero collision — ninjas dash & throw cleanly through!)
			var is_z_span: bool = (not has_yaw) and (sz.y > sz.x)
			var span: float = sz.y if is_z_span else sz.x
			if has_yaw:
				node.rotation.y = -yaw_rad
			elif is_z_span:
				node.rotation.y = PI * 0.5
			elif absf(yaw_rad) > 0.01:
				node.rotation.y = -yaw_rad
			# Overhead wooden lintel rod & slim end posts at the very edges
			var beam := _add_decor_box(node, Vector3(0.0, 2.42, 0.0), Vector3(span + 0.35, 0.14, 0.16), mats["vermilion"] if map_def.theme_id == &"crimson_palace" else mats["timber"], false)
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for sx: float in [-0.5, 0.5]:
				var post := _add_decor_cyl(node, Vector3(sx * (span + 0.12), 1.24, 0.0), 0.075, 2.48, mats["timber"], 8)
				post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var panel_cnt: int = clampi(int(round(span / 0.68)), 4, 7)
			var panel_w: float = (span / float(panel_cnt)) - 0.06
			var panel_h: float = 1.92
			for pi in range(panel_cnt):
				var piv := Node3D.new()
				var px: float = (float(pi) - float(panel_cnt - 1) * 0.5) * (span / float(panel_cnt))
				piv.position = Vector3(px, 2.36, 0.0)
				node.add_child(piv)
				var cloth := MeshInstance3D.new()
				var cbm := BoxMesh.new(); cbm.size = Vector3(panel_w, panel_h, 0.035)
				cloth.mesh = cbm
				cloth.position = Vector3(0.0, -panel_h * 0.5, 0.0)
				cloth.material_override = cloth_curt
				cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				piv.add_child(cloth)
				var hem := MeshInstance3D.new()
				var hbm := BoxMesh.new(); hbm.size = Vector3(panel_w + 0.01, 0.12, 0.042)
				hem.mesh = hbm
				hem.position = Vector3(0.0, -panel_h + 0.14, 0.0)
				hem.material_override = cloth_hem
				hem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				piv.add_child(hem)
				pivots.append(piv)
		elif kind == &"shide_rope":
			# Overhead Shimenawa braided shrine rope with hanging zigzag white paper shide streamers!
			var is_z_s: bool = (not has_yaw) and (sz.y > sz.x)
			var span_s: float = sz.y if is_z_s else sz.x
			if has_yaw:
				node.rotation.y = -yaw_rad
			elif is_z_s:
				node.rotation.y = PI * 0.5
			elif absf(yaw_rad) > 0.01:
				node.rotation.y = -yaw_rad
			var rope_mat := StandardMaterial3D.new(); rope_mat.albedo_color = Color(0.56, 0.44, 0.24, 1.0); rope_mat.roughness = 0.90
			var paper_mat := StandardMaterial3D.new(); paper_mat.albedo_color = Color(0.95, 0.94, 0.88, 1.0); paper_mat.roughness = 0.68
			paper_mat.emission_enabled = true; paper_mat.emission = Color(0.75, 0.78, 0.84); paper_mat.emission_energy_multiplier = 0.18
			for sx_s: float in [-0.5, 0.5]:
				var ps := _add_decor_cyl(node, Vector3(sx_s * (span_s + 0.12), 1.24, 0.0), 0.07, 2.48, mats["vermilion"], 8)
				ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var rope := _add_decor_cyl(node, Vector3(0.0, 2.34, 0.0), 0.085, span_s + 0.22, rope_mat, 8)
			rope.rotation_degrees.z = 90.0; rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sh_cnt: int = clampi(int(round(span_s / 0.48)), 5, 8)
			for si in range(sh_cnt):
				var piv_s := Node3D.new()
				var px_s: float = (float(si) - float(sh_cnt - 1) * 0.5) * (span_s / float(sh_cnt))
				piv_s.position = Vector3(px_s, 2.30, 0.0)
				node.add_child(piv_s)
				# 3-step zigzag paper shide streamer + crimson tie cord
				for seg_i in range(3):
					var sh_seg := MeshInstance3D.new()
					var sbm := BoxMesh.new(); sbm.size = Vector3(0.18, 0.48, 0.024)
					sh_seg.mesh = sbm
					sh_seg.position = Vector3(0.05 if (seg_i % 2 == 0) else -0.05, -0.28 - float(seg_i) * 0.44, 0.0)
					sh_seg.rotation.z = 0.22 if (seg_i % 2 == 0) else -0.22
					sh_seg.material_override = paper_mat
					sh_seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					piv_s.add_child(sh_seg)
				pivots.append(piv_s)
		elif kind == &"weeping_willow":
			# Non-colliding graceful weeping willow trunk + alpha-cutout sumi-e willow crown + 16 hanging jade willow fronds!
			canopy_node = Node3D.new()
			node.add_child(canopy_node)
			var trunk := _add_decor_cyl(canopy_node, Vector3(0.0, 1.45, 0.0), 0.15, 2.9, mats["timber"], 8)
			trunk.rotation.z = 0.10; trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var w_card_mesh := PlaneMesh.new(); w_card_mesh.size = Vector2(rad * 1.45, rad * 1.45)
			for ci_w in range(5):
				var ca: float = (float(ci_w) / 5.0) * TAU + rng_o.randf_range(-0.2, 0.2)
				var cc := MeshInstance3D.new(); cc.mesh = w_card_mesh
				cc.position = Vector3(cos(ca) * rad * 0.28, 2.75 + rng_o.randf_range(-0.22, 0.22), sin(ca) * rad * 0.28)
				cc.rotation = Vector3(rng_o.randf_range(-0.28, 0.28), ca, rng_o.randf_range(-0.28, 0.28))
				cc.material_override = bamboo_fol; cc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				canopy_node.add_child(cc)
			var frond_mesh := BoxMesh.new(); frond_mesh.size = Vector3(0.075, 2.15, 0.025)
			for wi in range(16):
				var wa: float = (float(wi) / 16.0) * TAU + rng_o.randf_range(-0.14, 0.14)
				var wr: float = rad * rng_o.randf_range(0.32, 0.88)
				var piv_w := Node3D.new()
				piv_w.position = Vector3(cos(wa) * wr, 2.58, sin(wa) * wr)
				piv_w.rotation.y = wa
				canopy_node.add_child(piv_w)
				var fr := MeshInstance3D.new(); fr.mesh = frond_mesh
				fr.position = Vector3(0.0, -1.04, 0.0)
				fr.material_override = grass_tip if (wi % 2 == 0) else grass_dark
				fr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				piv_w.add_child(fr)
				pivots.append(piv_w)
		elif kind == &"maple_tree":
			# Non-colliding low-canopy red maple tree (or snow pine on frozen lake)
			canopy_node = Node3D.new()
			node.add_child(canopy_node)
			if map_def.theme_id == &"frozen_lake":
				var snow_m := StandardMaterial3D.new(); snow_m.albedo_color = Color(0.68, 0.76, 0.86, 1.0); snow_m.roughness = 0.84
				var pine_m := StandardMaterial3D.new(); pine_m.albedo_color = Color(0.09, 0.19, 0.18, 1.0); pine_m.roughness = 0.88
				var tree_n := ShrineMeshKit.build_snow_pine_tree(mats["timber"], pine_m, snow_m, abs(String(oid).hash()) % 999, rad * 0.48)
				_disable_shadows_recursive(tree_n)
				canopy_node.add_child(tree_n)
			else:
				var tree_m := ShrineMeshKit.build_stylized_maple_tree(mats["timber"], maple_dark, maple_mid, maple_hi, null, abs(String(oid).hash()) % 999, rad * 0.44)
				_disable_shadows_recursive(tree_m)
				canopy_node.add_child(tree_m)
			pivots.append(canopy_node)
		elif kind == &"bamboo_grove":
			# Non-colliding dense bamboo grove with swaying canopy cards
			canopy_node = Node3D.new()
			node.add_child(canopy_node)
			var leaf_q := PlaneMesh.new(); leaf_q.size = Vector2(2.15, 2.15)
			for bi in range(7):
				var a_b: float = (float(bi) / 7.0) * TAU + rng_o.randf_range(-0.22, 0.22)
				var rr: float = rad * rng_o.randf_range(0.18, 0.72)
				var piv_b := Node3D.new()
				piv_b.position = Vector3(cos(a_b) * rr, 0.0, sin(a_b) * rr)
				canopy_node.add_child(piv_b)
				var bh: float = rng_o.randf_range(2.6, 3.8)
				var stalk := _add_decor_cyl(piv_b, Vector3(0.0, bh * 0.5, 0.0), 0.065, bh, bamboo_stalk, 7)
				stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var lcard := MeshInstance3D.new(); lcard.mesh = leaf_q
				lcard.position = Vector3(0.0, bh - 0.35, 0.0)
				lcard.rotation = Vector3(rng_o.randf_range(-0.26, 0.26), a_b, rng_o.randf_range(-0.26, 0.26))
				lcard.material_override = bamboo_fol
				lcard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				piv_b.add_child(lcard)
				pivots.append(piv_b)
		else:
			# Ground stealth brush: &"tall_grass", &"flower_patch", or &"reed_patch"
			var ring := MeshInstance3D.new()
			var rcm := CylinderMesh.new(); rcm.top_radius = rad * 0.98; rcm.bottom_radius = rad; rcm.height = 0.015; rcm.radial_segments = 24
			ring.mesh = rcm; ring.position = Vector3(0.0, 0.018, 0.0)
			ring.material_override = stealth_ring_mat
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(ring)

			var tuft_cnt: int = 20 if rad >= 1.9 else 14
			var bush_card_m := PlaneMesh.new(); bush_card_m.size = Vector2(rad * 1.15, rad * 1.15)
			if kind != &"reed_patch":
				for bc_i in range(3):
					var bca: float = (float(bc_i) / 3.0) * TAU + rng_o.randf_range(-0.2, 0.2)
					var b_card := MeshInstance3D.new(); b_card.mesh = bush_card_m
					b_card.position = Vector3(cos(bca) * rad * 0.24, 0.34 + float(bc_i) * 0.10, sin(bca) * rad * 0.24)
					b_card.rotation = Vector3(rng_o.randf_range(-0.18, 0.18), bca, rng_o.randf_range(-0.18, 0.18))
					b_card.material_override = bamboo_fol
					b_card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					node.add_child(b_card)
			for ti in range(tuft_cnt):
				var a_t: float = (float(ti) / float(tuft_cnt)) * TAU + rng_o.randf_range(-0.18, 0.18)
				var rr_t: float = rad * (0.24 + 0.66 * sqrt(float(ti % 5 + 1) / 5.0))
				var piv_t := Node3D.new()
				piv_t.position = Vector3(cos(a_t) * rr_t, 0.0, sin(a_t) * rr_t)
				piv_t.rotation.y = a_t
				node.add_child(piv_t)
				var is_reed: bool = (kind == &"reed_patch")
				var b_mi := MeshInstance3D.new()
				b_mi.mesh = tall_reed_mesh if is_reed else blade_mesh
				var sc_y: float = rng_o.randf_range(0.76, 1.24)
				b_mi.scale = Vector3(0.72 if not is_reed else 1.0, sc_y, 1.0)
				b_mi.position = Vector3(0.0, (0.72 if is_reed else 0.54) * sc_y, 0.0)
				b_mi.rotation.z = rng_o.randf_range(-0.26, 0.26)
				b_mi.material_override = reed_mat if is_reed else (grass_tip if (ti % 2 == 0) else grass_dark)
				b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				piv_t.add_child(b_mi)
				if not is_reed and ti % 2 == 0:
					var b_mi2 := MeshInstance3D.new()
					b_mi2.mesh = blade_mesh
					b_mi2.scale = Vector3(0.65, sc_y * 0.86, 1.0)
					b_mi2.position = Vector3(0.06, 0.46 * sc_y, 0.04)
					b_mi2.rotation = Vector3(0.18, 1.1, -0.22)
					b_mi2.material_override = grass_dark
					b_mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					piv_t.add_child(b_mi2)

				if kind == &"flower_patch" and ti % 2 == 0:
					var fl := MeshInstance3D.new()
					fl.mesh = blossom_mesh
					fl.position = Vector3(0.0, 1.02 * sc_y, 0.0)
					fl.material_override = flower_red if (ti % 4 == 0) else flower_pink
					fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					piv_t.add_child(fl)
				elif kind == &"sakura_bush" and ti % 2 == 0:
					var sk := MeshInstance3D.new()
					sk.mesh = blossom_mesh
					sk.scale = Vector3(1.22, 0.95, 1.22)
					sk.position = Vector3(0.0, 1.05 * sc_y, 0.0)
					sk.material_override = flower_pink
					sk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					piv_t.add_child(sk)
				elif is_reed and ti % 2 == 0:
					var pl := MeshInstance3D.new()
					pl.mesh = plume_mesh
					pl.position = Vector3(0.0, 1.48 * sc_y, 0.0)
					pl.material_override = reed_plume
					pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					piv_t.add_child(pl)
				pivots.append(piv_t)

		occluder_visuals[oid] = {
			"root": node,
			"kind": kind,
			"mode": mode,
			"center": center,
			"radius": rad,
			"angle": yaw_rad,
			"pivots": pivots,
			"canopy": canopy_node,
			"phase": rng_o.randf_range(0.0, TAU),
			"cur_sway": Vector2.ZERO,
			"cur_open": 0.0,
		}

func _disable_shadows_recursive(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children():
		_disable_shadows_recursive(ch)

## Drives lively wind sway, ninja/shuriken parting ripples, and local-player canopy reveal on decorative cover props!
func sync_interactive_occluders(vision_sys: VisionSystem, local_player_pos: Vector2, has_player: bool, delta: float, is_first_person: bool = false) -> void:
	if occluder_visuals.is_empty():
		return
	var smooth_r: float = clampf(delta * 9.5, 0.0, 1.0)
	for oid: StringName in occluder_visuals.keys():
		var rec: Dictionary = occluder_visuals[oid]
		var kind: StringName = rec["kind"]
		var center: Vector2 = rec["center"]
		var rad: float = float(rec["radius"])
		var phase: float = float(rec["phase"])
		var pivots: Array = rec["pivots"]
		var canopy: Node3D = rec["canopy"]

		var dist_str: float = 0.0
		var dist_dir := Vector2.ZERO
		var hit_pos: Vector2 = center
		if vision_sys != null and vision_sys.occluder_disturbances.has(oid):
			var dst: Dictionary = vision_sys.occluder_disturbances[oid]
			dist_str = float(dst.get("strength", 0.0))
			dist_dir = dst.get("dir", Vector2.ZERO)
			hit_pos = dst.get("hit_pos", center)

		var target_sway: Vector2 = dist_dir * dist_str
		var cur_sway: Vector2 = (rec["cur_sway"] as Vector2).lerp(target_sway, smooth_r)
		rec["cur_sway"] = cur_sway

		var player_inside: bool = has_player and local_player_pos.distance_to(center) <= rad + 0.55
		var cur_open: float = lerpf(float(rec["cur_open"]), 1.0 if player_inside else 0.0, smooth_r)
		rec["cur_open"] = cur_open

		# First-person anti-clipping: smoothly fade foliage/curtains when player stands close so leaves never block FPV camera!
		var fp_close: bool = is_first_person and has_player and local_player_pos.distance_to(center) <= (rad + 1.35)
		var prev_fade: float = float(rec.get("fp_fade", 0.0))
		var target_fade: float = 0.84 if fp_close else 0.0
		var cur_fade: float = lerpf(prev_fade, target_fade, clampf(delta * 12.0, 0.0, 1.0))
		if absf(cur_fade - target_fade) < 0.008:
			cur_fade = target_fade
		if absf(cur_fade - prev_fade) > 0.004:
			rec["fp_fade"] = cur_fade
			var root_f: Node3D = rec.get("root", null) as Node3D
			if root_f != null and is_instance_valid(root_f):
				_set_node_transparency_recursive(root_f, cur_fade)

		if kind == &"curtain" or kind == &"shide_rope":
			# Per-panel localized billowing: the exact 1-2 panels hit by a ninja or shuriken fly up dramatically!
			var root_n: Node3D = rec["root"]
			var local_hit: Vector3 = root_n.to_local(Vector3(hit_pos.x, 0.0, hit_pos.y)) if is_instance_valid(root_n) else Vector3.ZERO
			var sign_push: float = 1.0 if (cur_sway.y >= 0.0) else -1.0
			var base_mag: float = cur_sway.length()
			for pi in range(pivots.size()):
				var piv: Node3D = pivots[pi]
				if is_instance_valid(piv):
					var dx_panel: float = absf(piv.position.x - local_hit.x)
					var panel_focus: float = clampf(1.25 - dx_panel * 0.62, 0.25, 1.25)
					var billow: float = base_mag * 1.05 * panel_focus + cur_open * 0.48
					var wind_w: float = sin(_time * 2.5 + phase + float(pi) * 0.72) * (0.12 if kind == &"shide_rope" else 0.08)
					var push_a: float = sign_push * billow + sin(_time * 10.5 + float(pi)) * (base_mag * 0.30 * panel_focus)
					piv.rotation.x = clampf(wind_w + push_a, -1.22, 1.22)
					piv.rotation.z = cos(_time * 2.0 + phase + float(pi)) * 0.05 + cur_open * (0.30 if pi >= pivots.size() / 2 else -0.30)
		elif kind == &"weeping_willow":
			if is_instance_valid(canopy):
				canopy.position.y = cur_open * 0.65
			for wi in range(pivots.size()):
				var wp: Node3D = pivots[wi]
				if is_instance_valid(wp):
					var w_wind: float = sin(_time * 2.1 + phase + float(wi) * 0.52) * 0.14
					var w_part: float = cur_open * 0.62 + cur_sway.length() * 0.55
					wp.rotation.x = clampf(w_wind + w_part + sin(_time * 9.5 + float(wi)) * cur_sway.length() * 0.26, -0.95, 1.15)
		elif kind == &"maple_tree":
			if is_instance_valid(canopy):
				var rustle: float = sin(_time * 12.0 + phase) * cur_sway.length() * 0.09
				canopy.rotation.z = sin(_time * 1.3 + phase) * 0.025 + cur_sway.x * 0.14 + rustle
				canopy.rotation.x = cos(_time * 1.1 + phase) * 0.025 + cur_sway.y * 0.14
				# Softly lift & open canopy slightly when local player stands underneath so hero stays 100% readable!
				canopy.position.y = cur_open * 0.72
				var sc_o: float = lerpf(1.0, 0.84, cur_open)
				canopy.scale = Vector3(sc_o, lerpf(1.0, 0.76, cur_open), sc_o)
		elif kind == &"bamboo_grove":
			for bi in range(pivots.size()):
				var bp: Node3D = pivots[bi]
				if is_instance_valid(bp):
					var b_ang: float = float(bi) * 0.9 + phase
					var part_tilt: float = cur_open * 0.24
					bp.rotation.x = sin(_time * 1.8 + b_ang) * 0.04 + cur_sway.y * 0.22 + sin(b_ang) * part_tilt
					bp.rotation.z = cos(_time * 1.5 + b_ang) * 0.04 - cur_sway.x * 0.22 + cos(b_ang) * part_tilt
		else:
			# Tall grass, spider-lily flowers, and reeds: sway in wind & part outward radially on passage!
			for ti in range(pivots.size()):
				var tp: Node3D = pivots[ti]
				if is_instance_valid(tp):
					var rustle_g: float = sin(_time * 11.0 + phase + float(ti)) * cur_sway.length() * 0.30
					var wind_g: float = sin(_time * 2.1 + phase + float(ti) * 0.55) * 0.10
					var part_out: float = cur_open * 0.58 + cur_sway.length() * 0.42
					tp.rotation.x = clampf(wind_g + part_out + rustle_g, -0.95, 1.05)
	_sync_ambient_trigger_visuals(vision_sys, delta)

func _set_node_transparency_recursive(node: Node, val: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).transparency = val
	for ch: Node in node.get_children():
		_set_node_transparency_recursive(ch, val)

func _build_rect_outer_walls(
	solids: Node3D, hs: Vector2, wt: float, wh: float,
	wall_mat: Material, roof_mat: Material, trim_mat: Material, is_refl: bool
) -> void:
	var wall_specs: Array[Dictionary] = [
		{"name": "WallNorth", "pos": Vector3(0.0, wh * 0.44, -(hs.y + wt * 0.5)), "size": Vector3(hs.x * 2.0 + wt * 2.0, wh * 0.88, wt), "horiz": true},
		{"name": "WallSouth", "pos": Vector3(0.0, wh * 0.44, (hs.y + wt * 0.5)), "size": Vector3(hs.x * 2.0 + wt * 2.0, wh * 0.88, wt), "horiz": true},
		{"name": "WallWest", "pos": Vector3(-(hs.x + wt * 0.5), wh * 0.44, 0.0), "size": Vector3(wt, wh * 0.88, hs.y * 2.0), "horiz": false},
		{"name": "WallEast", "pos": Vector3((hs.x + wt * 0.5), wh * 0.44, 0.0), "size": Vector3(wt, wh * 0.88, hs.y * 2.0), "horiz": false},
	]
	for ws: Dictionary in wall_specs:
		var body := _create_static_box(ws["name"], ws["pos"], ws["size"], wall_mat, is_refl, false)
		solids.add_child(body)
		var sz: Vector3 = ws["size"]
		var is_horiz: bool = bool(ws["horiz"])
		var span_len: float = sz.x if is_horiz else sz.z
		var wall_roof := MeshInstance3D.new()
		wall_roof.mesh = ShrineMeshKit.create_curved_roof(span_len + 0.30, wt + 0.52, 0.36, 0.96, 0.16, 0.05)
		wall_roof.position = Vector3(0.0, sz.y * 0.5 + 0.01, 0.0)
		if not is_horiz:
			wall_roof.rotation_degrees.y = 90.0
		wall_roof.material_override = roof_mat
		body.add_child(wall_roof)
		var trim := MeshInstance3D.new()
		var tm := BoxMesh.new(); tm.size = Vector3(sz.x + 0.04, 0.09, sz.z + 0.04)
		trim.mesh = tm; trim.position = Vector3(0.0, 1.0 - ws["pos"].y, 0.0); trim.material_override = trim_mat
		trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(trim)

func _build_floor_mist_bamboo(floor_root: Node3D) -> void:
	var hs: Vector2 = map_def.get_effective_half_size()
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "MistBambooFloor"
	var plane := PlaneMesh.new()
	plane.size = hs * 2.0
	floor_mesh.mesh = plane
	var tile_tex := _load_tex("res://assets/textures/stone_floor_albedo.png")
	var tile_nrm := _load_tex("res://assets/textures/stone_floor_normal.png")
	var tile_rough := _load_tex("res://assets/textures/stone_floor_roughness.png")
	var floor_shader: Shader = load("res://shaders/sumie_floor.gdshader") if ResourceLoader.exists("res://shaders/sumie_floor.gdshader") else null
	if floor_shader != null and tile_tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = floor_shader
		sm.set_shader_parameter("albedo_tex", tile_tex)
		if tile_nrm != null: sm.set_shader_parameter("normal_tex", tile_nrm)
		if tile_rough != null: sm.set_shader_parameter("roughness_tex", tile_rough)
		sm.set_shader_parameter("tile_repeat", 7.2)
		sm.set_shader_parameter("normal_strength", 1.0)
		sm.set_shader_parameter("arena_half_extent", maxf(hs.x, hs.y))
		sm.set_shader_parameter("tint_color", Color(0.76, 0.90, 0.86, 1.0))
		sm.set_shader_parameter("moss_color", Color(0.08, 0.25, 0.17, 1.0))
		sm.set_shader_parameter("moss_strength", 0.68)
		sm.set_shader_parameter("puddle_strength", 0.56)
		floor_mesh.material_override = sm
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(floor_mesh)

	var outer := MeshInstance3D.new()
	outer.name = "MistBambooOuterForestGround"
	var opm := PlaneMesh.new(); opm.size = Vector2(hs.x * 2.0 + 44.0, hs.y * 2.0 + 44.0)
	outer.mesh = opm; outer.position = Vector3(0.0, -0.09, 0.0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.045, 0.085, 0.075, 1.0); omat.roughness = 0.95
	outer.material_override = omat; outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(outer)

func _build_outer_mist_bamboo(decor: Node3D) -> void:
	var mats: Dictionary = _make_shared_decor_mats()
	var hs: Vector2 = map_def.get_effective_half_size()
	_build_sumie_mist_layers(decor, Color(0.07, 0.20, 0.19, 1.0), Color(0.14, 0.30, 0.28, 1.0))
	var bamboo_stalk := StandardMaterial3D.new()
	bamboo_stalk.albedo_color = Color(0.14, 0.34, 0.22, 1.0); bamboo_stalk.roughness = 0.44
	var bamboo_tex := _load_tex("res://assets/textures/bamboo_leaf_cluster.png")
	var fol_shader: Shader = load("res://shaders/sumie_foliage.gdshader") if ResourceLoader.exists("res://shaders/sumie_foliage.gdshader") else null
	var bamboo_fol := _make_foliage_mat(fol_shader, bamboo_tex, Color(0.76, 0.96, 0.84, 1.0), Color(0.32, 0.78, 0.62, 1.0), 0.22)

	# Perimeter stone lanterns lighting the four forest gateways
	for lp: Vector3 in [
		Vector3(-9.5, 0.0, -(hs.y + 1.2)), Vector3(9.5, 0.0, -(hs.y + 1.2)),
		Vector3(-9.5, 0.0, (hs.y + 1.2)), Vector3(9.5, 0.0, (hs.y + 1.2)),
		Vector3(-(hs.x + 1.2), 0.0, -7.5), Vector3(-(hs.x + 1.2), 0.0, 7.5),
		Vector3((hs.x + 1.2), 0.0, -7.5), Vector3((hs.x + 1.2), 0.0, 7.5),
	]:
		var lamp := ShrineMeshKit.build_andon_lamp(mats["timber"], mats["glow"])
		lamp.position = lp; decor.add_child(lamp)
		var l := OmniLight3D.new()
		l.position = Vector3(0.0, 1.8, 0.0)
		l.light_color = Color(1.0, 0.76, 0.40, 1.0); l.light_energy = 3.2; l.omni_range = 15.0; l.omni_attenuation = 1.2; l.shadow_enabled = false
		l.set_meta("base_energy", 3.2); lamp.add_child(l); lantern_lights.append(l)

	# Dense outer sea of tall bamboo stalks framing the 38x34m arena perimeter (A3 MultiMesh batched: 168 -> 2 draw calls!)
	var rng_m := RandomNumberGenerator.new(); rng_m.seed = 9301
	var unit_stalk := CylinderMesh.new()
	unit_stalk.top_radius = 0.10; unit_stalk.bottom_radius = 0.10; unit_stalk.height = 1.0; unit_stalk.radial_segments = 7
	var leaf_q := PlaneMesh.new(); leaf_q.size = Vector2(2.6, 2.6)
	var m_stalk_xforms: Array[Transform3D] = []
	var m_leaf_xforms: Array[Transform3D] = []
	for side_i in range(28):
		var a: float = (float(side_i) / 28.0) * TAU
		var px: float = cos(a) * (hs.x + 3.2)
		var pz: float = sin(a) * (hs.y + 3.2)
		for k in range(3):
			var ox: float = rng_m.randf_range(-1.4, 1.4)
			var oz: float = rng_m.randf_range(-1.4, 1.4)
			var bh: float = rng_m.randf_range(5.2, 7.4)
			m_stalk_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, bh, 1.0)), Vector3(px + ox, bh * 0.5, pz + oz)))
			var rot_v := Vector3(rng_m.randf_range(-0.25, 0.25), rng_m.randf_range(0.0, TAU), rng_m.randf_range(-0.25, 0.25))
			m_leaf_xforms.append(Transform3D(Basis.from_euler(rot_v), Vector3(px + ox, bh - 0.5, pz + oz)))
	_add_multimesh_batch(decor, "MistBambooStalksBatch", unit_stalk, bamboo_stalk, m_stalk_xforms, false)
	_add_multimesh_batch(decor, "MistBambooLeavesBatch", leaf_q, bamboo_fol, m_leaf_xforms, false)
	_build_ambient_particles(decor, null, &"dojo")

func _build_floor_crimson_palace(floor_root: Node3D) -> void:
	var hs: Vector2 = map_def.get_effective_half_size()
	# Outer dark palace flagstone courtyard
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "CrimsonPalaceCourtyard"
	var plane := PlaneMesh.new(); plane.size = hs * 2.0
	floor_mesh.mesh = plane
	var tile_tex := _load_tex("res://assets/textures/stone_floor_albedo.png")
	var tile_nrm := _load_tex("res://assets/textures/stone_floor_normal.png")
	var tile_rough := _load_tex("res://assets/textures/stone_floor_roughness.png")
	var floor_shader: Shader = load("res://shaders/sumie_floor.gdshader") if ResourceLoader.exists("res://shaders/sumie_floor.gdshader") else null
	if floor_shader != null and tile_tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = floor_shader
		sm.set_shader_parameter("albedo_tex", tile_tex)
		if tile_nrm != null: sm.set_shader_parameter("normal_tex", tile_nrm)
		if tile_rough != null: sm.set_shader_parameter("roughness_tex", tile_rough)
		sm.set_shader_parameter("tile_repeat", 7.8)
		sm.set_shader_parameter("normal_strength", 1.05)
		sm.set_shader_parameter("arena_half_extent", maxf(hs.x, hs.y))
		sm.set_shader_parameter("tint_color", Color(0.92, 0.84, 0.82, 1.0))
		sm.set_shader_parameter("moss_color", Color(0.18, 0.10, 0.10, 1.0))
		sm.set_shader_parameter("moss_strength", 0.36)
		sm.set_shader_parameter("puddle_strength", 0.50)
		floor_mesh.material_override = sm
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(floor_mesh)

	# Warm woven Tatami inner sanctuary floor (11.2 x 11.2m inside the 4 breakable Shoji doors!)
	var tatami_in := MeshInstance3D.new()
	tatami_in.name = "InnerPalaceTatami"
	var tpm := PlaneMesh.new(); tpm.size = Vector2(11.4, 11.4)
	tatami_in.mesh = tpm; tatami_in.position = Vector3(0.0, 0.015, 0.0)
	var t_shader: Shader = load("res://shaders/sumie_tatami.gdshader") if ResourceLoader.exists("res://shaders/sumie_tatami.gdshader") else null
	if t_shader != null:
		var tsm := ShaderMaterial.new(); tsm.shader = t_shader
		tsm.set_shader_parameter("arena_half_size", Vector2(5.7, 5.7))
		tatami_in.material_override = tsm
	tatami_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(tatami_in)

	var outer := MeshInstance3D.new()
	outer.name = "PalaceOuterGround"
	var opm := PlaneMesh.new(); opm.size = Vector2(hs.x * 2.0 + 48.0, hs.y * 2.0 + 48.0)
	outer.mesh = opm; outer.position = Vector3(0.0, -0.10, 0.0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.055, 0.038, 0.042, 1.0); omat.roughness = 0.94
	outer.material_override = omat; outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(outer)

func _build_outer_crimson_palace(decor: Node3D) -> void:
	var mats: Dictionary = _make_shared_decor_mats()
	var hs: Vector2 = map_def.get_effective_half_size()
	_build_sumie_mist_layers(decor, Color(0.24, 0.11, 0.13, 1.0), Color(0.36, 0.18, 0.20, 1.0))

	# Grand perimeter tiled eaves & warm palace Andon lamps
	for z_s: float in [-1.0, 1.0]:
		var eave := MeshInstance3D.new()
		eave.mesh = ShrineMeshKit.create_curved_roof(hs.x * 2.0 + 8.0, 4.2, 1.25, 0.90, 0.22, 0.22)
		eave.position = Vector3(0.0, 2.50, z_s * (hs.y + 2.4))
		eave.material_override = mats["roof"]; eave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decor.add_child(eave)
	for lp: Vector3 in [
		Vector3(-12.0, 0.0, -(hs.y + 1.1)), Vector3(12.0, 0.0, -(hs.y + 1.1)),
		Vector3(-12.0, 0.0, (hs.y + 1.1)), Vector3(12.0, 0.0, (hs.y + 1.1)),
		Vector3(-(hs.x + 1.1), 0.0, -7.0), Vector3(-(hs.x + 1.1), 0.0, 7.0),
		Vector3((hs.x + 1.1), 0.0, -7.0), Vector3((hs.x + 1.1), 0.0, 7.0),
	]:
		var lamp := ShrineMeshKit.build_andon_lamp(mats["timber"], mats["glow"])
		lamp.position = lp; decor.add_child(lamp)
		var l := OmniLight3D.new()
		l.position = Vector3(0.0, 1.9, 0.0)
		l.light_color = Color(1.0, 0.68, 0.34, 1.0); l.light_energy = 3.6; l.omni_range = 16.0; l.omni_attenuation = 1.2; l.shadow_enabled = false
		l.set_meta("base_energy", 3.6); lamp.add_child(l); lantern_lights.append(l)

	var leaf_single := _load_tex("res://assets/textures/maple_leaf_single.png")
	_build_ambient_particles(decor, leaf_single, &"shrine")

func _build_ambient_triggers() -> void:
	var trigs: Array[Dictionary] = map_def.get_effective_ambient_triggers()
	if trigs.is_empty():
		return
	var root_a := Node3D.new()
	root_a.name = "AmbientMicroTriggers"
	add_child(root_a)

	var mats: Dictionary = _make_shared_decor_mats()
	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_color = Color(0.74, 0.58, 0.30, 1.0); bronze_mat.metallic = 0.78; bronze_mat.roughness = 0.28
	var tanzaku_mat := StandardMaterial3D.new()
	tanzaku_mat.albedo_color = Color(0.86, 0.22, 0.18, 1.0); tanzaku_mat.roughness = 0.70
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.14, 0.26, 0.36, 0.56); puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mat.roughness = 0.08; puddle_mat.metallic = 0.45
	var dry_leaf_mat := StandardMaterial3D.new()
	dry_leaf_mat.albedo_color = Color(0.68, 0.26, 0.14, 0.92); dry_leaf_mat.roughness = 0.82
	var firefly_mat := StandardMaterial3D.new()
	firefly_mat.albedo_color = Color(0.76, 1.0, 0.68, 1.0); firefly_mat.emission_enabled = true
	firefly_mat.emission = Color(0.58, 0.96, 0.54); firefly_mat.emission_energy_multiplier = 3.2
	firefly_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var ff_mesh := SphereMesh.new(); ff_mesh.radius = 0.055; ff_mesh.height = 0.11; ff_mesh.radial_segments = 6; ff_mesh.rings = 4
	var leaf_box := BoxMesh.new(); leaf_box.size = Vector3(0.22, 0.015, 0.16)

	for ti in range(trigs.size()):
		var td: Dictionary = trigs[ti]
		var tid: StringName = td.get("id", StringName("amb_%d" % ti))
		var ctr: Vector2 = td.get("center", Vector2.ZERO)
		var rad: float = float(td.get("radius", 1.4))
		var kind: StringName = td.get("kind", &"dry_leaves")

		var node := Node3D.new()
		node.name = "Amb_" + String(tid)
		node.position = Vector3(ctr.x, _sample_map_ground_height(ctr), ctr.y)
		root_a.add_child(node)
		var rng_a := RandomNumberGenerator.new(); rng_a.seed = abs(String(tid).hash()) + 303
		var parts: Array[Node3D] = []

		match kind:
			&"wind_chime":
				# Hanging overhead bronze furin wind chime + red paper tanzaku strip (zero collision!)
				var piv_c := Node3D.new(); piv_c.position = Vector3(0.0, 2.38, 0.0); node.add_child(piv_c)
				var bell := _add_decor_cyl(piv_c, Vector3(0.0, -0.14, 0.0), 0.11, 0.20, bronze_mat, 10)
				bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var strip := _add_decor_box(piv_c, Vector3(0.0, -0.46, 0.0), Vector3(0.09, 0.34, 0.015), tanzaku_mat, false)
				strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parts.append(piv_c)
			&"shallow_puddle":
				var disc := MeshInstance3D.new()
				var dcm := CylinderMesh.new(); dcm.top_radius = rad * 0.94; dcm.bottom_radius = rad; dcm.height = 0.014; dcm.radial_segments = 24
				disc.mesh = dcm; disc.position = Vector3(0.0, 0.015, 0.0); disc.material_override = puddle_mat
				disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.add_child(disc)
				parts.append(disc)
			&"dry_leaves":
				for li in range(9):
					var la: float = (float(li) / 9.0) * TAU + rng_a.randf_range(-0.3, 0.3)
					var lr: float = rad * rng_a.randf_range(0.15, 0.85)
					var lf := MeshInstance3D.new(); lf.mesh = leaf_box
					lf.position = Vector3(cos(la) * lr, 0.022, sin(la) * lr)
					lf.rotation.y = rng_a.randf_range(0.0, TAU)
					lf.material_override = dry_leaf_mat
					lf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					node.add_child(lf)
					parts.append(lf)
			&"firefly_swarm":
				for fi in range(6):
					var fa: float = (float(fi) / 6.0) * TAU
					var ff := MeshInstance3D.new(); ff.mesh = ff_mesh
					ff.position = Vector3(cos(fa) * 0.65, 1.15 + float(fi % 3) * 0.22, sin(fa) * 0.65)
					ff.material_override = firefly_mat
					ff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					node.add_child(ff)
					parts.append(ff)

		ambient_visuals[tid] = {
			"root": node,
			"kind": kind,
			"parts": parts,
			"phase": rng_a.randf_range(0.0, TAU),
			"cur_str": 0.0,
		}

func _sync_ambient_trigger_visuals(vision_sys: VisionSystem, delta: float) -> void:
	if ambient_visuals.is_empty():
		return
	var sr: float = clampf(delta * 7.5, 0.0, 1.0)
	for tid: StringName in ambient_visuals.keys():
		var rec: Dictionary = ambient_visuals[tid]
		var kind: StringName = rec["kind"]
		var parts: Array = rec["parts"]
		var ph: float = float(rec["phase"])
		var target_s: float = 0.0
		if vision_sys != null and vision_sys.ambient_states.has(tid):
			target_s = float((vision_sys.ambient_states[tid] as Dictionary).get("strength", 0.0))
		var cur_s: float = lerpf(float(rec["cur_str"]), target_s, sr)
		rec["cur_str"] = cur_s

		match kind:
			&"wind_chime":
				if not parts.is_empty() and is_instance_valid(parts[0]):
					var p0: Node3D = parts[0]
					p0.rotation.z = sin(_time * (2.6 + cur_s * 14.0) + ph) * (0.06 + cur_s * 0.65)
					p0.rotation.x = cos(_time * (2.1 + cur_s * 12.0) + ph) * (0.05 + cur_s * 0.55)
			&"dry_leaves":
				for li in range(parts.size()):
					var lf: Node3D = parts[li]
					if is_instance_valid(lf):
						lf.position.y = 0.022 + cur_s * (0.35 + 0.18 * sin(_time * 12.0 + float(li)))
						lf.rotation.x = cur_s * sin(_time * 14.0 + float(li)) * 0.85
			&"firefly_swarm":
				for fi in range(parts.size()):
					var ff: Node3D = parts[fi]
					if is_instance_valid(ff):
						var base_a: float = (float(fi) / float(maxi(1, parts.size()))) * TAU + _time * (0.65 + cur_s * 3.8)
						var r_ff: float = 0.65 + cur_s * 2.15 + 0.18 * sin(_time * 2.4 + float(fi) + ph)
						ff.position = Vector3(cos(base_a) * r_ff, 1.15 + cur_s * 1.1 + 0.24 * sin(_time * 3.1 + float(fi)), sin(base_a) * r_ff)

func _build_floor_mist_harbor(floor_root: Node3D) -> void:
	var hs: Vector2 = map_def.get_effective_half_size()
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "MistHarborAlleyFloor"
	var plane := PlaneMesh.new(); plane.size = hs * 2.0
	floor_mesh.mesh = plane
	var tile_tex := _load_tex("res://assets/textures/stone_floor_albedo.png")
	var tile_nrm := _load_tex("res://assets/textures/stone_floor_normal.png")
	var tile_rough := _load_tex("res://assets/textures/stone_floor_roughness.png")
	var floor_shader: Shader = load("res://shaders/sumie_floor.gdshader") if ResourceLoader.exists("res://shaders/sumie_floor.gdshader") else null
	if floor_shader != null and tile_tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = floor_shader
		sm.set_shader_parameter("albedo_tex", tile_tex)
		if tile_nrm != null: sm.set_shader_parameter("normal_tex", tile_nrm)
		if tile_rough != null: sm.set_shader_parameter("roughness_tex", tile_rough)
		sm.set_shader_parameter("tile_repeat", 8.2)
		sm.set_shader_parameter("normal_strength", 1.12)
		sm.set_shader_parameter("arena_half_extent", maxf(hs.x, hs.y))
		sm.set_shader_parameter("tint_color", Color(0.78, 0.86, 0.96, 1.0))
		sm.set_shader_parameter("moss_color", Color(0.08, 0.15, 0.22, 1.0))
		sm.set_shader_parameter("moss_strength", 0.34)
		sm.set_shader_parameter("puddle_strength", 0.85)
		floor_mesh.material_override = sm
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(floor_mesh)

	# Dark shimmering Edo harbor canals matching water_zones 1:1
	var water_shader: Shader = load("res://shaders/sumie_water.gdshader") if ResourceLoader.exists("res://shaders/sumie_water.gdshader") else null
	var w_mat: Material = null
	if water_shader != null:
		var wsm := ShaderMaterial.new(); wsm.shader = water_shader
		wsm.set_shader_parameter("deep_color", Color(0.018, 0.052, 0.082, 1.0))
		wsm.set_shader_parameter("shallow_color", Color(0.048, 0.125, 0.165, 1.0))
		wsm.set_shader_parameter("ripple_color", Color(0.42, 0.68, 0.84, 1.0))
		w_mat = wsm
	else:
		var fb := StandardMaterial3D.new(); fb.albedo_color = Color(0.04, 0.11, 0.16, 1.0); w_mat = fb
	var rail_m := StandardMaterial3D.new(); rail_m.albedo_color = Color(0.58, 0.18, 0.14, 1.0); rail_m.roughness = 0.48
	for wz: Dictionary in map_def.water_zones:
		var wc: Vector2 = wz["center"]; var wsz: Vector2 = wz["size"]
		var wm := MeshInstance3D.new(); var wp := PlaneMesh.new(); wp.size = wsz
		wm.mesh = wp; wm.position = Vector3(wc.x, 0.025, wc.y); wm.material_override = w_mat
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; floor_root.add_child(wm)
		_add_decor_box(floor_root, Vector3(wc.x, 0.14, wc.y - wsz.y * 0.5), Vector3(wsz.x + 0.12, 0.22, 0.12), rail_m, false)
		_add_decor_box(floor_root, Vector3(wc.x, 0.14, wc.y + wsz.y * 0.5), Vector3(wsz.x + 0.12, 0.22, 0.12), rail_m, false)

	var outer := MeshInstance3D.new()
	outer.name = "MistHarborOuterSea"
	var opm := PlaneMesh.new(); opm.size = Vector2(hs.x * 2.0 + 48.0, hs.y * 2.0 + 48.0)
	outer.mesh = opm; outer.position = Vector3(0.0, -0.14, 0.0)
	outer.material_override = w_mat; outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_root.add_child(outer)

func _build_outer_mist_harbor(decor: Node3D) -> void:
	var mats: Dictionary = _make_shared_decor_mats()
	var hs: Vector2 = map_def.get_effective_half_size()
	_build_sumie_mist_layers(decor, Color(0.10, 0.20, 0.30, 1.0), Color(0.18, 0.30, 0.42, 1.0))
	for z_s: float in [-1.0, 1.0]:
		var eave := MeshInstance3D.new()
		eave.mesh = ShrineMeshKit.create_curved_roof(hs.x * 2.0 + 7.0, 3.8, 1.15, 0.90, 0.22, 0.20)
		eave.position = Vector3(0.0, 2.52, z_s * (hs.y + 2.3))
		eave.material_override = mats["roof"]; eave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decor.add_child(eave)
	for lp: Vector3 in [
		Vector3(-12.5, 0.0, -(hs.y + 1.1)), Vector3(12.5, 0.0, -(hs.y + 1.1)),
		Vector3(-12.5, 0.0, (hs.y + 1.1)), Vector3(12.5, 0.0, (hs.y + 1.1)),
		Vector3(-(hs.x + 1.1), 0.0, -7.5), Vector3(-(hs.x + 1.1), 0.0, 7.5),
		Vector3((hs.x + 1.1), 0.0, -7.5), Vector3((hs.x + 1.1), 0.0, 7.5),
	]:
		var lamp := ShrineMeshKit.build_andon_lamp(mats["timber"], mats["glow"])
		lamp.position = lp; decor.add_child(lamp)
		var l := OmniLight3D.new()
		l.position = Vector3(0.0, 1.85, 0.0)
		l.light_color = Color(1.0, 0.72, 0.34, 1.0); l.light_energy = 3.5; l.omni_range = 16.0; l.omni_attenuation = 1.2; l.shadow_enabled = false
		l.set_meta("base_energy", 3.5); lamp.add_child(l); lantern_lights.append(l)
	_build_ambient_particles(decor, null, &"abyss_bridges")

## Pure visual non-colliding scenic props layer (architecture, trees, vegetation, garden rocks, lanterns).
## Never blocks gameplay — authors pair with invisible_collider obstacles when collision is desired.
## Automatically batches high-frequency single-mesh ground props via MultiMeshInstance3D when count >= 6.
func _attach_decor_lantern_light(parent_node: Node3D, local_pos: Vector3, col: Color, light_range: float) -> void:
	if _decor_lantern_lights.size() >= MAX_DECOR_LANTERN_LIGHTS:
		return
	var lt := OmniLight3D.new()
	lt.light_color = col
	lt.omni_range = light_range
	lt.omni_attenuation = 1.65
	lt.shadow_enabled = false
	var init_e: float = 1.45
	if _current_tod_hour >= 0.0:
		var is_night: bool = (_current_tod_hour < 6.0 or _current_tod_hour >= 18.0)
		init_e = 1.95 if is_night else 0.12
	lt.light_energy = init_e
	lt.visible = (init_e > 0.16)
	lt.position = local_pos
	parent_node.add_child(lt)
	_decor_lantern_lights.append(lt)

func _build_decor_props() -> void:
	_decor_lantern_lights.clear()
	if map_def == null or map_def.decor_props.is_empty():
		return
	var root := Node3D.new()
	root.name = "ScenicDecorProps"
	add_child(root)

	var mats: Dictionary = _make_shared_decor_mats()
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.24, 0.26, 0.30, 1.0)
	stone_mat.roughness = 0.88
	var moss_mat := StandardMaterial3D.new()
	moss_mat.albedo_color = Color(0.14, 0.28, 0.17, 1.0)
	moss_mat.roughness = 0.94
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.11, 0.12, 0.14, 1.0)
	iron_mat.roughness = 0.48
	iron_mat.metallic = 0.65
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(0.95, 0.36, 0.12, 1.0)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.42, 0.14)
	ember_mat.emission_energy_multiplier = 2.0
	var pine_needle_mat := StandardMaterial3D.new()
	pine_needle_mat.albedo_color = Color(0.11, 0.24, 0.19, 1.0)
	pine_needle_mat.roughness = 0.86
	var pine_snow_mat := StandardMaterial3D.new()
	pine_snow_mat.albedo_color = Color(0.76, 0.82, 0.88, 1.0)
	pine_snow_mat.roughness = 0.82

	# Group batchable single-mesh kinds when count >= 6 for high-FPS large-map forests & rockfields
	const BATCHABLE_KINDS: Array[StringName] = [&"moss_tuft", &"standing_stone", &"flat_boulder", &"garden_rock"]
	var batch_buckets: Dictionary = {} # StringName -> Array[Transform3D]
	var count_by_kind: Dictionary = {}
	for dp0: Dictionary in map_def.decor_props:
		var k0: StringName = StringName(String(dp0.get("kind", "garden_rock")))
		count_by_kind[k0] = int(count_by_kind.get(k0, 0)) + 1

	for idx in range(map_def.decor_props.size()):
		var dp: Dictionary = map_def.decor_props[idx]
		var pid: String = String(dp.get("id", "prop_%d" % idx))
		var center: Vector2 = dp.get("center", Vector2.ZERO)
		var kind: StringName = StringName(String(dp.get("kind", "garden_rock")))
		var yaw_deg: float = float(dp.get("yaw_deg", 0.0))
		var sc_xz: float = clampf(float(dp.get("scale", 1.0)), 0.25, 4.0)
		var sc_y: float = clampf(float(dp.get("scale_y", sc_xz)), 0.25, 4.0)
		var pseed: int = int(dp.get("seed", 0))
		if pseed == 0:
			pseed = abs(pid.hash()) % 9973 + 17
		var by: float = _sample_map_ground_height(center)

		if kind in BATCHABLE_KINDS and int(count_by_kind.get(kind, 0)) >= 6:
			if not batch_buckets.has(kind):
				batch_buckets[kind] = [] as Array[Transform3D]
			var y_off: float = 0.04 if kind == &"moss_tuft" else (0.82 if kind == &"standing_stone" else (0.22 if kind == &"flat_boulder" else 0.28))
			var basis := Basis(Vector3.UP, -deg_to_rad(yaw_deg)).scaled(Vector3(sc_xz, sc_y, sc_xz))
			var xf := Transform3D(basis, Vector3(center.x, by + y_off * sc_y, center.y))
			(batch_buckets[kind] as Array[Transform3D]).append(xf)
			continue

		var node := Node3D.new()
		node.name = "Prop_" + pid
		node.position = Vector3(center.x, by, center.y)
		node.rotation.y = -deg_to_rad(yaw_deg)
		node.scale = Vector3(sc_xz, sc_y, sc_xz)
		root.add_child(node)

		match kind:
			# --- Scenic Lamps & Braziers ---
			&"stone_lantern":
				_add_decor_cyl(node, Vector3(0.0, 0.12, 0.0), 0.36, 0.24, stone_mat, 6)
				_add_decor_cyl(node, Vector3(0.0, 0.72, 0.0), 0.15, 0.96, stone_mat, 6)
				_add_decor_cyl(node, Vector3(0.0, 1.24, 0.0), 0.32, 0.10, stone_mat, 6)
				_add_decor_cyl(node, Vector3(0.0, 1.44, 0.0), 0.20, 0.30, mats["glow"], 6)
				var cap := MeshInstance3D.new()
				cap.mesh = ShrineMeshKit.create_hex_lantern_cap(0.50, 0.34)
				cap.position = Vector3(0.0, 1.60, 0.0)
				cap.material_override = stone_mat
				node.add_child(cap)
				_attach_decor_lantern_light(node, Vector3(0.0, 1.48, 0.0), Color(1.0, 0.74, 0.36), 8.5)
			&"iron_brazier":
				node.add_child(ShrineMeshKit.build_iron_brazier(iron_mat, ember_mat))
				_attach_decor_lantern_light(node, Vector3(0.0, 1.05, 0.0), Color(1.0, 0.56, 0.24), 9.5)
			&"andon_lamp":
				node.add_child(ShrineMeshKit.build_andon_lamp(mats["timber"], mats["glow"]))
				_attach_decor_lantern_light(node, Vector3(0.0, 0.92, 0.0), Color(1.0, 0.78, 0.42), 7.5)
			# --- Trees & Vegetation (Phase 2) ---
			&"snow_pine":
				node.add_child(ShrineMeshKit.build_snow_pine_tree(mats["timber"], pine_needle_mat, pine_snow_mat, pseed, 1.0))
			&"ancient_pine":
				node.add_child(NatureMeshKit.build_ancient_pine(pseed, mats["timber"]))
			&"golden_ginkgo":
				node.add_child(NatureMeshKit.build_golden_ginkgo(pseed, mats["timber"]))
			&"sakura_tree":
				node.add_child(NatureMeshKit.build_sakura_tree(pseed, mats["timber"]))
			&"dead_gnarled_tree":
				node.add_child(NatureMeshKit.build_dead_gnarled_tree(pseed, mats["timber"]))
			&"bamboo_cluster_tall":
				node.add_child(NatureMeshKit.build_bamboo_cluster_tall(pseed))
			&"tea_bush":
				node.add_child(NatureMeshKit.build_tea_bush(pseed))
			&"fern_cluster":
				node.add_child(NatureMeshKit.build_fern_cluster(pseed))
			&"moss_tuft":
				node.add_child(NatureMeshKit.build_moss_tuft(pseed))
			&"lotus_cluster":
				node.add_child(NatureMeshKit.build_lotus_cluster(pseed))
			&"withered_reeds":
				node.add_child(NatureMeshKit.build_withered_reeds(pseed))
			# --- Rocks & Karesansui Stones (Phase 2) ---
			&"moss_boulder":
				node.add_child(NatureMeshKit.build_moss_boulder(pseed))
			&"obsidian_spire":
				node.add_child(NatureMeshKit.build_obsidian_spire(pseed))
			&"layered_crag":
				node.add_child(NatureMeshKit.build_layered_crag(pseed))
			&"twin_peaks_rock":
				node.add_child(NatureMeshKit.build_twin_peaks_rock(pseed))
			&"standing_stone":
				node.add_child(NatureMeshKit.build_standing_stone(pseed))
			&"flat_boulder":
				node.add_child(NatureMeshKit.build_flat_boulder(pseed))
			&"rock_cluster":
				node.add_child(NatureMeshKit.build_rock_cluster(pseed))
			&"gravel_pile":
				node.add_child(NatureMeshKit.build_gravel_pile(pseed))
			&"stepping_stones":
				node.add_child(NatureMeshKit.build_stepping_stones(pseed))
			&"stone_stele":
				node.add_child(NatureMeshKit.build_stone_stele(pseed))
			# --- Japanese Architecture & Folk Props (Phase 3) ---
			&"torii_grand":
				node.add_child(BuildingMeshKit.build_torii(true))
			&"torii_small":
				node.add_child(BuildingMeshKit.build_torii(false))
			&"pavilion_hex":
				node.add_child(BuildingMeshKit.build_pavilion())
			&"machiya_house":
				node.add_child(BuildingMeshKit.build_machiya_house())
			&"tea_house":
				node.add_child(BuildingMeshKit.build_tea_house())
			&"watchtower":
				node.add_child(BuildingMeshKit.build_watchtower())
			&"shrine_hall":
				node.add_child(BuildingMeshKit.build_shrine_hall())
			&"dobei_wall":
				node.add_child(BuildingMeshKit.build_dobei_wall())
			&"dobei_corner":
				node.add_child(BuildingMeshKit.build_dobei_corner())
			&"bamboo_fence":
				node.add_child(BuildingMeshKit.build_bamboo_fence())
			&"chozuya":
				node.add_child(BuildingMeshKit.build_chozuya())
			&"ema_rack":
				node.add_child(BuildingMeshKit.build_ema_rack())
			&"jizo_shrine":
				node.add_child(BuildingMeshKit.build_jizo_shrine())
			&"war_banner":
				node.add_child(BuildingMeshKit.build_war_banner(pseed))
			&"crate_barrel_stack":
				node.add_child(BuildingMeshKit.build_crate_barrel_stack(pseed))
			&"wooden_boat":
				node.add_child(BuildingMeshKit.build_wooden_boat())
			_:
				var rmi := MeshInstance3D.new()
				rmi.mesh = ShrineMeshKit.create_garden_rock(0.85, 0.65, 0.75, pseed)
				rmi.position = Vector3(0.0, 0.28, 0.0)
				rmi.material_override = stone_mat
				node.add_child(rmi)

	# Emit MultiMeshInstance3D batches for high-frequency ground props
	for bk: StringName in batch_buckets.keys():
		var xfs: Array[Transform3D] = batch_buckets[bk]
		if xfs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = xfs.size()
		var b_mesh: ArrayMesh
		var b_mat: Material = stone_mat
		match bk:
			&"moss_tuft":
				b_mesh = ShrineMeshKit.create_garden_rock(0.95, 0.16, 0.85, 808)
				b_mat = moss_mat
			&"standing_stone":
				b_mesh = ShrineMeshKit.create_garden_rock(0.55, 1.45, 0.48, 151)
			&"flat_boulder":
				b_mesh = ShrineMeshKit.create_garden_rock(1.35, 0.42, 0.95, 161)
			_:
				b_mesh = ShrineMeshKit.create_garden_rock(0.85, 0.65, 0.75, 137)
		mm.mesh = b_mesh
		for xi in range(xfs.size()):
			mm.set_instance_transform(xi, xfs[xi])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "DecorBatch_" + String(bk)
		mmi.multimesh = mm
		mmi.material_override = b_mat
		if bk == &"moss_tuft":
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
		multimesh_batch_count += 1
		multimesh_instance_count += xfs.size()

func set_rpg_collectible_visible(entity_id: StringName, vis: bool) -> void:
	if rpg_collectible_nodes.has(entity_id):
		var n: Node3D = rpg_collectible_nodes[entity_id] as Node3D
		if is_instance_valid(n):
			n.visible = vis

func set_rpg_quest_object_completed(entity_id: StringName, completed: bool) -> void:
	if rpg_quest_object_nodes.has(entity_id):
		var seal: MeshInstance3D = rpg_quest_object_nodes[entity_id] as MeshInstance3D
		if is_instance_valid(seal) and seal.material_override is StandardMaterial3D:
			var mat: StandardMaterial3D = seal.material_override as StandardMaterial3D
			if completed:
				mat.albedo_color = Color(0.32, 0.34, 0.36, 0.72)
				mat.emission = Color(0.24, 0.28, 0.32, 1.0)
				mat.emission_energy_multiplier = 0.25
			else:
				mat.albedo_color = Color(0.98, 0.84, 0.38, 1.0)
				mat.emission = Color(1.0, 0.84, 0.36, 1.0)
				mat.emission_energy_multiplier = 1.65

func set_rpg_puzzle_target_activated(entity_id: StringName, activated: bool) -> void:
	if rpg_puzzle_target_nodes.has(entity_id):
		var disc: MeshInstance3D = rpg_puzzle_target_nodes[entity_id] as MeshInstance3D
		if is_instance_valid(disc) and disc.material_override is StandardMaterial3D:
			var mat: StandardMaterial3D = disc.material_override as StandardMaterial3D
			if activated:
				mat.albedo_color = Color(0.98, 0.86, 0.36, 1.0)
				mat.emission = Color(1.0, 0.84, 0.32, 1.0)
				mat.emission_energy_multiplier = 2.0
			else:
				mat.albedo_color = Color(0.76, 0.36, 0.18, 1.0)
				mat.emission = Color(0.88, 0.34, 0.16, 1.0)
				mat.emission_energy_multiplier = 0.75

func _build_rpg_entities() -> void:
	rpg_collectible_nodes.clear()
	rpg_quest_object_nodes.clear()
	rpg_puzzle_target_nodes.clear()
	if map_def == null or map_def.rpg_entities.is_empty():
		return
	var root := Node3D.new()
	root.name = "RpgEntities"
	add_child(root)

	for ent: Dictionary in map_def.rpg_entities:
		var eid: StringName = StringName(String(ent.get("id", "")))
		var etype: StringName = StringName(String(ent.get("entity_type", "")))
		var pos2: Vector2 = ent.get("pos", Vector2.ZERO) as Vector2
		var gy: float = _sample_map_ground_height(pos2)
		var yaw_rad: float = -deg_to_rad(float(ent.get("yaw_deg", 0.0)))

		match etype:
			&"checkpoint":
				var holder := Node3D.new()
				holder.name = "Checkpoint_%s" % String(eid)
				holder.position = Vector3(pos2.x, gy, pos2.y)
				holder.rotation.y = yaw_rad
				holder.add_child(BuildingMeshKit.build_jizo_shrine())
				var halo := MeshInstance3D.new()
				var tor := TorusMesh.new()
				tor.inner_radius = 0.72
				tor.outer_radius = 0.84
				halo.mesh = tor
				halo.position = Vector3(0.0, 0.06, 0.0)
				var hmat := StandardMaterial3D.new()
				hmat.albedo_color = Color(0.98, 0.82, 0.36, 0.75)
				hmat.emission_enabled = true
				hmat.emission = Color(1.0, 0.80, 0.32, 1.0)
				hmat.emission_energy_multiplier = 1.4
				hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				halo.material_override = hmat
				halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				holder.add_child(halo)
				root.add_child(holder)

			&"collectible":
				var cnode := Node3D.new()
				cnode.name = "Collectible_%s" % String(eid)
				cnode.position = Vector3(pos2.x, gy, pos2.y)
				cnode.rotation.y = yaw_rad
				var iid_c: StringName = StringName(String(ent.get("item_id", "")))
				var vkind: StringName = StringName(String(ent.get("visual_kind", "")))
				if vkind == &"":
					if iid_c == &"substitute_doll":
						vkind = &"doll"
					elif iid_c == &"iron_ore":
						vkind = &"ore"
					elif String(iid_c).begins_with("scroll_") or String(ent.get("unlock_weapon_id", "")) != "":
						vkind = &"scroll"
					elif iid_c == &"ammo_pouch":
						vkind = &"chest"
					else:
						vkind = &"herb"
				var col_accent: Color = Color(0.42, 0.92, 0.62, 1.0)
				match vkind:
					&"doll":
						col_accent = Color(0.98, 0.82, 0.34, 1.0)
					&"ore":
						col_accent = Color(0.56, 0.78, 0.96, 1.0)
					&"scroll":
						col_accent = Color(0.96, 0.68, 0.28, 1.0)
					&"chest":
						col_accent = Color(0.88, 0.66, 0.34, 1.0)
				var main_mesh := MeshInstance3D.new()
				var omat := StandardMaterial3D.new()
				omat.albedo_color = col_accent
				omat.emission_enabled = true
				omat.emission = col_accent
				omat.emission_energy_multiplier = 1.45
				match vkind:
					&"ore":
						var om := PrismMesh.new()
						om.size = Vector3(0.54, 0.62, 0.48)
						main_mesh.mesh = om
						main_mesh.position = Vector3(0.0, 0.32, 0.0)
						omat.metallic = 0.45
						omat.roughness = 0.35
					&"chest":
						var cm := BoxMesh.new()
						cm.size = Vector3(0.68, 0.44, 0.48)
						main_mesh.mesh = cm
						main_mesh.position = Vector3(0.0, 0.24, 0.0)
						omat.albedo_color = Color(0.32, 0.20, 0.12, 1.0)
						omat.emission_energy_multiplier = 0.55
					&"scroll":
						var scm := CylinderMesh.new()
						scm.top_radius = 0.09
						scm.bottom_radius = 0.09
						scm.height = 0.62
						main_mesh.mesh = scm
						main_mesh.rotation.z = PI * 0.38
						main_mesh.position = Vector3(0.0, 0.58, 0.0)
					&"doll":
						var dm := CapsuleMesh.new()
						dm.radius = 0.16
						dm.height = 0.56
						main_mesh.mesh = dm
						main_mesh.position = Vector3(0.0, 0.52, 0.0)
					_:
						var hm := SphereMesh.new()
						hm.radius = 0.22
						hm.height = 0.44
						main_mesh.mesh = hm
						main_mesh.position = Vector3(0.0, 0.42, 0.0)
				main_mesh.material_override = omat
				cnode.add_child(main_mesh)
				var ring := MeshInstance3D.new()
				var rtor := TorusMesh.new()
				rtor.inner_radius = 0.36
				rtor.outer_radius = 0.44
				ring.mesh = rtor
				ring.position = Vector3(0.0, 0.05, 0.0)
				var rmat := StandardMaterial3D.new()
				rmat.albedo_color = Color(col_accent.r, col_accent.g, col_accent.b, 0.68)
				rmat.emission_enabled = true
				rmat.emission = col_accent
				rmat.emission_energy_multiplier = 1.1
				rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				ring.material_override = rmat
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cnode.add_child(ring)
				root.add_child(cnode)
				rpg_collectible_nodes[eid] = cnode

			&"quest_object":
				var qnode := Node3D.new()
				qnode.name = "QuestObject_%s" % String(eid)
				qnode.position = Vector3(pos2.x, gy, pos2.y)
				qnode.rotation.y = yaw_rad
				var stone_mat := StandardMaterial3D.new()
				stone_mat.albedo_color = Color(0.22, 0.23, 0.25, 1.0)
				stone_mat.roughness = 0.88
				var base := MeshInstance3D.new()
				var bxm := BoxMesh.new()
				bxm.size = Vector3(0.92, 0.24, 0.68)
				base.mesh = bxm
				base.position = Vector3(0.0, 0.12, 0.0)
				base.material_override = stone_mat
				qnode.add_child(base)
				var stele := MeshInstance3D.new()
				var stm := BoxMesh.new()
				stm.size = Vector3(0.62, 1.38, 0.24)
				stele.mesh = stm
				stele.position = Vector3(0.0, 0.92, 0.0)
				stele.material_override = stone_mat
				qnode.add_child(stele)
				var seal := MeshInstance3D.new()
				var slm := BoxMesh.new()
				slm.size = Vector3(0.30, 0.56, 0.28)
				seal.mesh = slm
				seal.position = Vector3(0.0, 1.02, 0.0)
				var smat := StandardMaterial3D.new()
				smat.albedo_color = Color(0.98, 0.84, 0.38, 1.0)
				smat.emission_enabled = true
				smat.emission = Color(1.0, 0.84, 0.36, 1.0)
				smat.emission_energy_multiplier = 1.65
				seal.material_override = smat
				qnode.add_child(seal)
				var qring := MeshInstance3D.new()
				var qtor := TorusMesh.new()
				qtor.inner_radius = 0.62
				qtor.outer_radius = 0.72
				qring.mesh = qtor
				qring.position = Vector3(0.0, 0.06, 0.0)
				var qrmat := StandardMaterial3D.new()
				qrmat.albedo_color = Color(0.98, 0.84, 0.38, 0.72)
				qrmat.emission_enabled = true
				qrmat.emission = Color(1.0, 0.84, 0.36, 1.0)
				qrmat.emission_energy_multiplier = 1.2
				qrmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				qrmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				qring.material_override = qrmat
				qring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				qnode.add_child(qring)
				root.add_child(qnode)
				rpg_quest_object_nodes[eid] = seal

			&"puzzle_target":
				var pnode := Node3D.new()
				pnode.name = "PuzzleTarget_%s" % String(eid)
				pnode.position = Vector3(pos2.x, gy, pos2.y)
				pnode.rotation.y = yaw_rad
				var post_mat := StandardMaterial3D.new()
				post_mat.albedo_color = Color(0.18, 0.14, 0.12, 1.0)
				post_mat.roughness = 0.85
				for side_x: float in [-0.52, 0.52]:
					var post := MeshInstance3D.new()
					var pm := CylinderMesh.new()
					pm.top_radius = 0.06
					pm.bottom_radius = 0.08
					pm.height = 1.65
					post.mesh = pm
					post.position = Vector3(side_x, 0.82, 0.0)
					post.material_override = post_mat
					pnode.add_child(post)
				var beam := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(1.26, 0.10, 0.12)
				beam.mesh = bm
				beam.position = Vector3(0.0, 1.62, 0.0)
				beam.material_override = post_mat
				pnode.add_child(beam)
				var gong := MeshInstance3D.new()
				var gm := CylinderMesh.new()
				gm.top_radius = 0.42
				gm.bottom_radius = 0.42
				gm.height = 0.09
				gong.mesh = gm
				gong.rotation.x = PI * 0.5
				gong.position = Vector3(0.0, 1.05, 0.0)
				var gmat := StandardMaterial3D.new()
				gmat.albedo_color = Color(0.76, 0.36, 0.18, 1.0)
				gmat.metallic = 0.55
				gmat.roughness = 0.35
				gmat.emission_enabled = true
				gmat.emission = Color(0.88, 0.34, 0.16, 1.0)
				gmat.emission_energy_multiplier = 0.75
				gong.material_override = gmat
				pnode.add_child(gong)
				root.add_child(pnode)
				rpg_puzzle_target_nodes[eid] = gong

			&"npc", &"enemy_spawner":
				if editor_visual_mode:
					var mnode := Node3D.new()
					mnode.name = "EditorMarker_%s" % String(eid)
					mnode.position = Vector3(pos2.x, gy, pos2.y)
					mnode.rotation.y = yaw_rad
					var is_npc: bool = (etype == &"npc")
					var sched_hidden: bool = false
					if editor_preview_hour >= 0.0 and bool(ent.get("schedule_enabled", false)):
						var sh_h: float = float(ent.get("schedule_start_hour", 6.0))
						var eh_h: float = float(ent.get("schedule_end_hour", 20.0))
						sched_hidden = not AdventureDirector.is_hour_in_schedule(editor_preview_hour, sh_h, eh_h)
					var alpha_mul: float = 0.22 if sched_hidden else 0.94
					var skin_id: StringName = StringName(String(ent.get("skin_id", "komuso_flute" if is_npc else "ronin_kasa")))
					var skin_def: NinjaSkinDefinition = NinjaSkinDefinition.load_skin(skin_id)
					var haori_col: Color = skin_def.haori_color if skin_def != null else (Color(0.24, 0.56, 0.52) if is_npc else Color(0.62, 0.20, 0.18))
					var accent_col: Color = skin_def.accent_color if skin_def != null else (Color(0.36, 0.88, 0.72) if is_npc else Color(0.94, 0.34, 0.26))
					var role_ring_col: Color = Color(0.36, 0.88, 0.72, alpha_mul) if is_npc else Color(0.94, 0.32, 0.26, alpha_mul)

					# Body silhouette tinted with character skin palette
					var body := MeshInstance3D.new()
					var cap := CapsuleMesh.new()
					cap.radius = 0.30
					cap.height = 1.48
					body.mesh = cap
					body.position = Vector3(0.0, 0.78, 0.0)
					var bmat := StandardMaterial3D.new()
					bmat.albedo_color = Color(haori_col.r, haori_col.g, haori_col.b, alpha_mul)
					bmat.emission_enabled = true
					bmat.emission = accent_col
					bmat.emission_energy_multiplier = 0.18 if sched_hidden else 0.42
					bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					body.material_override = bmat
					mnode.add_child(body)

					# Head / hat crest
					var head := MeshInstance3D.new()
					var hmesh := CylinderMesh.new()
					hmesh.top_radius = 0.12 if is_npc else 0.06
					hmesh.bottom_radius = 0.42 if is_npc else 0.36
					hmesh.height = 0.22
					head.mesh = hmesh
					head.position = Vector3(0.0, 1.58, 0.0)
					var hmat := StandardMaterial3D.new()
					hmat.albedo_color = Color(accent_col.r, accent_col.g, accent_col.b, alpha_mul)
					hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					head.material_override = hmat
					mnode.add_child(head)

					# Ground role disc + forward facing arrow (+Z local forward matches yaw_rad)
					var disc := MeshInstance3D.new()
					var dmesh := CylinderMesh.new()
					dmesh.top_radius = 0.56
					dmesh.bottom_radius = 0.56
					dmesh.height = 0.05
					disc.mesh = dmesh
					disc.position = Vector3(0.0, 0.04, 0.0)
					var dmat := StandardMaterial3D.new()
					dmat.albedo_color = role_ring_col
					dmat.emission_enabled = true
					dmat.emission = role_ring_col
					dmat.emission_energy_multiplier = 0.55 if not sched_hidden else 0.15
					dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					disc.material_override = dmat
					mnode.add_child(disc)

					var arrow := MeshInstance3D.new()
					var amesh := PrismMesh.new()
					amesh.size = Vector3(0.36, 0.52, 0.08)
					arrow.mesh = amesh
					arrow.rotation.x = PI * 0.5
					arrow.position = Vector3(0.0, 0.12, 0.82)
					arrow.material_override = dmat
					mnode.add_child(arrow)
					root.add_child(mnode)
