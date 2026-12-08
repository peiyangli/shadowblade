class_name MapDefinition
extends Resource

## Data-driven layout, boundary topology, and signature mechanics definition for Shadow Blade arenas.
## Coordinates use Godot XZ plane (x, z) mapped to Vector2(x, z), ground y=0.
## Every map guarantees 180-degree rotational symmetry, blocked spawn LOS, zero RNG, and Player/AI parity.

const MAP_CRESCENT_SHRINE: StringName = &"crescent_shrine"
const MAP_SHOJI_MANOR: StringName = &"shoji_manor"
const MAP_ABYSS_BRIDGES: StringName = &"abyss_bridges"
const MAP_FROZEN_LAKE: StringName = &"frozen_lake"
const MAP_GALE_CANYON: StringName = &"gale_canyon"
const MAP_MIST_BAMBOO: StringName = &"mist_bamboo_forest"
const MAP_CRIMSON_PALACE: StringName = &"crimson_palace_grounds"
const MAP_MIST_HARBOR: StringName = &"mist_harbor_alley"
const MAP_TENSHU_TERRACE: StringName = &"tenshu_terrace"
const MAP_DOJO_COURTYARD: StringName = &"dojo_courtyard"

const ALL_MAP_IDS: Array[StringName] = [
	MAP_CRESCENT_SHRINE,
	MAP_SHOJI_MANOR,
	MAP_ABYSS_BRIDGES,
	MAP_FROZEN_LAKE,
	MAP_GALE_CANYON,
	MAP_TENSHU_TERRACE,
	MAP_MIST_BAMBOO,
	MAP_CRIMSON_PALACE,
	MAP_MIST_HARBOR,
]

const MAP_MODE_ARENA: StringName = &"arena"
const MAP_MODE_ADVENTURE: StringName = &"adventure"

@export var map_id: StringName = MAP_CRESCENT_SHRINE
## Play mode: &"arena" (standard round-based duel/multi-faction) or &"adventure" (continuous RPG exploration)
@export var map_mode: StringName = MAP_MODE_ARENA
@export var display_name: String = "残月神社"
@export var subtitle: String = "红枫月庭 · 均衡基准"
@export var tactical_tag: String = "方院四柱 · 外墙反光 · 经典全能"
@export var theme_id: StringName = &"shrine"
## Persistent catalog metadata (&"standard" | &"large" | &"training" | &"custom")
@export var map_category: StringName = &"standard"
@export var sort_order: int = 10
@export var is_playable_in_lobby: bool = true
@export var preview_image_path: String = ""

## Spatial shape: &"box" (uses half_size) or &"circle" (uses circle_radius)
@export var arena_shape: StringName = &"box"
@export var half_extent: float = 12.0
@export var half_size: Vector2 = Vector2(12.0, 12.0)
@export var circle_radius: float = 12.0
@export var wall_thickness: float = 0.5
@export var obstacle_height: float = 2.2
@export var camera_size: float = 22.8
@export var combat_camera_size: float = 16.2

## Multi-combatant & multi-faction capacity metadata (standard maps: 6 actors / up to 4 factions;
## future large maps can simply export higher limits, recommended formations, and spawn zones!)
@export var max_actors: int = 6
@export var max_factions: int = 4
@export var allow_team_mode: bool = true
@export var allow_ffa_mode: bool = true

## Optional per-map recommended formations:
## [{ "id": StringName, "label": String, "desc": String, "is_ffa": bool, "faction_count": int, "team_sizes": Array[int], "total_actors": int }]
@export var recommended_formations: Array[Dictionary] = []

## Optional explicit team spawn zones for large / asymmetric / multi-entry maps:
## [{ "id": StringName, "label": String, "center": Vector2, "capacity": int, "points": Array[Vector2] }]
@export var spawn_zones: Array[Dictionary] = []

## Optional explicit independent FFA spawn points (never modulo-reused beyond available points!)
@export var ffa_spawn_points: Array[Vector2] = []

## Spawn safety validation parameters (strictly enforced across all rotated rounds!)
@export var min_spawn_spacing: float = 1.05
## 0.0 = strict unlimited-range enemy opening LOS blocking; >0.0 = block enemy LOS within that distance for 3+/FFA legacy courtyards
@export var spawn_los_safe_distance: float = 0.0

## Runtime-registered maps (used by automated & GPU test maps without polluting official ALL_MAP_IDS)
static var _runtime_maps: Dictionary = {}

## Persistent map file catalog (scans res://data/maps/ and user://maps/ for .tres/.res MapDefinition files)
const BUILTIN_MAP_DIR: String = "res://data/maps"
const USER_MAP_DIR: String = "user://maps"
static var _catalog_loaded: bool = false
static var _catalog_map_ids: Array[StringName] = []
static var _catalog_paths: Dictionary = {} # StringName -> String

## Boundary projectile behavior
@export var outer_walls_reflective: bool = true
@export var outer_walls_solid_to_projectiles: bool = true

@export var spawn_a: Vector2 = Vector2(0.0, -9.0)
@export var spawn_b: Vector2 = Vector2(0.0, 9.0)
@export var altar_center: Vector2 = Vector2.ZERO
@export var altar_radius: float = 3.0

## Solid AABB obstacles: { "id": StringName, "center": Vector2, "size": Vector2, "reflective": bool, "kind": StringName }
@export var obstacles: Array[Dictionary] = []

## One-hit breakable walls (e.g. Shoji paper sliding doors, restored each round):
## { "id": StringName, "center": Vector2, "size": Vector2, "kind": StringName }
@export var breakable_walls: Array[Dictionary] = []

## Optional diagonal wall segments
@export var wall_segments: Array[Dictionary] = []

## Water / abyss zones (block walking & pickups, allow projectiles & aerial wire grapple):
## { "id": StringName, "center": Vector2, "size": Vector2, "kind": StringName }
@export var water_zones: Array[Dictionary] = []

## Elevated high-ground platforms (3D elevation combat, cliff wall blocking/ricochet, high-ground vision):
## { "id": StringName, "center": Vector2, "size": Vector2, "height": float, "reflective": bool, "kind": StringName }
@export var elevated_zones: Array[Dictionary] = []

## Sloped stone ramps connecting elevation layers (walkable smooth height transition):
## { "id": StringName, "center": Vector2, "size": Vector2, "dir": Vector2, "low_height": float, "high_height": float, "kind": StringName }
@export var ramps: Array[Dictionary] = []

## Ice-physics map flag + circular snow-rock grip islands where actors regain instant traction:
## { "center": Vector2, "radius": float }
@export var ice_surface: bool = false
@export var grip_zones: Array[Dictionary] = []

## Deterministic periodic canyon crosswind flag (15s cycle: 8s calm -> 2s warning -> 5s active wind)
@export var wind_enabled: bool = false

## Equidistant mid-line anchors for arena random relics ("残月降符"): { "pos": Vector2, "label": String }
@export var item_spawn_points: Array[Dictionary] = []

## Map-specific AI patrol waypoints
@export var patrol_points: Array[Vector2] = []

## Decorative non-colliding interactive sight occluders (trees, tall grass, flowers, reeds, hanging curtains, willows, shide ropes):
## [{ "id": StringName, "center": Vector2, "size": Vector2, "radius": float, "shape": &"circle"|&"box",
##    "kind": &"tall_grass"|&"flower_patch"|&"sakura_bush"|&"curtain"|&"shide_rope"|&"maple_tree"|&"bamboo_grove"|&"weeping_willow"|&"reed_patch",
##    "mode": &"brush"|&"curtain", "angle": float }]
@export var sight_occluders: Array[Dictionary] = []

## Decorative non-colliding ambient micro-triggers (silent when walking slow; sound+VFX on sprint/dodge/projectile):
## [{ "id": StringName, "center": Vector2, "radius": float, "kind": &"wind_chime"|&"dry_leaves"|&"shallow_puddle"|&"firefly_swarm" }]
@export var ambient_triggers: Array[Dictionary] = []

## Pure visual non-colliding scenic props (architecture, trees, garden rocks, lanterns, banners, stepping stones).
## NEVER block movement or projectiles directly — pair with invisible_collider obstacles for explicit collision volumes.
## [{ "id": StringName, "center": Vector2, "kind": StringName, "yaw_deg": float, "scale": float, "scale_y": float, "seed": int, "base_y": float }]
@export var decor_props: Array[Dictionary] = []

## Optional continuous sculpted terrain heightfield + surface painting + max walkable slope limit.
## When null or disabled, maps keep the zero-overhead legacy flat/terrace fast path.
@export var terrain: TerrainHeightfield = null

## Authorable trigger volumes for L1 ECA triggers & L2 MapScript:
## [{ "id": StringName, "center": Vector2, "size": Vector2, "radius": float, "shape": &"box"|&"circle" }]
@export var trigger_zones: Array[Dictionary] = []

## L1 Event-Condition-Action map triggers executed at 60Hz by MapTriggerRuntime.
@export var map_triggers: Array[Dictionary] = []

## Initial custom variables for map triggers & scripts (reset each round).
@export var custom_vars: Dictionary = {}

## Optional L2 sandboxed MapScript source (stored safely as plain text in .sbmap).
@export var map_script: String = ""

## Adventure / RPG mode configuration (initial weapons, gear, substitute dolls, title):
## { "start_weapons": Array[StringName], "start_gear": Array[StringName], "start_substitutes": int, "start_title": String }
@export var adventure_config: Dictionary = {}

## Authorable RPG entities placed in the map editor:
## [{ "id": StringName, "entity_type": &"npc"|&"enemy_spawner"|&"collectible"|&"checkpoint",
##    "pos": Vector2, "yaw_deg": float, "display_name": String, "skin_id": StringName,
##    "dialogue_id": StringName, "weapon_id": StringName, "ai_tier": StringName,
##    "aggro_radius": float, "patrol_radius": float, "is_dummy": bool,
##    "item_id": StringName, "item_count": int, "unlock_weapon_id": StringName,
##    "unlock_gear_id": StringName, "quest_id": StringName, "respawnable": bool }]
@export var rpg_entities: Array[Dictionary] = []

## Authorable RPG dialogue definitions stored directly in .sbmap:
## [{ "id": StringName, "lines": [{ "speaker": String, "skin_id": StringName, "text": String, "choices": Array[Dictionary] }] }]
@export var rpg_dialogues: Array[Dictionary] = []

## Authorable RPG quest definitions stored directly in .sbmap:
## [{ "id": StringName, "title": String, "desc": String,
##    "objectives": [{ "id": StringName, "type": &"talk"|&"collect"|&"kill"|&"reach_zone", "target": StringName, "count": int, "label": String }],
##    "rewards": { "weapons": Array, "gear": Array, "items": Dictionary, "substitutes": int, "banner": String } }]
@export var rpg_quests: Array[Dictionary] = []

## Named map regions for RPG exploration banners & full-map scroll labels:
## [{ "id": StringName, "name": String, "subtitle": String, "center": Vector2, "size": Vector2 }]
@export var rpg_regions: Array[Dictionary] = []

## Authorable custom RPG item definitions stored in .sbmap (extends/overrides RpgItemCatalog):
## [{ "id": StringName, "name": String, "category": &"consumable"|&"material"|&"quest"|&"scroll",
##    "desc": String, "max_stack": int, "use_effect": StringName, "effect_arg": StringName, "glyph": String }]
@export var rpg_items: Array[Dictionary] = []

func is_adventure_mode() -> bool:
	return map_mode == MAP_MODE_ADVENTURE

func _init() -> void:
	if obstacles.is_empty() and breakable_walls.is_empty() and water_zones.is_empty():
		populate_default_shrine()
	if item_spawn_points.is_empty():
		populate_default_item_anchors()

func get_effective_half_size() -> Vector2:
	if arena_shape == &"circle":
		return Vector2(circle_radius, circle_radius)
	if half_size.x > 1.0 and half_size.y > 1.0:
		return half_size
	return Vector2(half_extent, half_extent)

static func get_all_map_ids() -> Array[StringName]:
	if not _catalog_loaded:
		reload_map_catalog()
	if not _catalog_map_ids.is_empty():
		return _catalog_map_ids.duplicate()
	return ALL_MAP_IDS

static func reload_map_catalog() -> void:
	_catalog_loaded = true
	_catalog_map_ids.clear()
	_catalog_paths.clear()
	var entries: Array[Dictionary] = []
	var seen: Dictionary = {}
	for base_dir: String in [BUILTIN_MAP_DIR, USER_MAP_DIR]:
		var dir := DirAccess.open(base_dir)
		if dir == null:
			continue
		dir.list_dir_begin()
		var fname: String = dir.get_next()
		while not fname.is_empty():
			if not dir.current_is_dir():
				var clean_name: String = fname
				if clean_name.ends_with(".remap"):
					clean_name = clean_name.substr(0, clean_name.length() - 6)
				if clean_name.ends_with(".tres") or clean_name.ends_with(".res") or clean_name.ends_with(MapFileSerializer.FILE_EXTENSION):
					var full_path: String = base_dir.path_join(clean_name)
					var mres: MapDefinition = null
					if clean_name.ends_with(MapFileSerializer.FILE_EXTENSION):
						mres = MapFileSerializer.load_sbmap(full_path)
					elif ResourceLoader.exists(full_path):
						mres = ResourceLoader.load(full_path) as MapDefinition
					if mres != null and mres.map_id != &"":
						_catalog_paths[mres.map_id] = full_path
						if mres.is_playable_in_lobby and mres.map_id != MAP_DOJO_COURTYARD:
							if not seen.has(mres.map_id):
								seen[mres.map_id] = true
								entries.append({"id": mres.map_id, "order": mres.sort_order})
							else:
								# User override in user://maps/ takes precedence for path
								pass
			fname = dir.get_next()
		dir.list_dir_end()
	# Ensure all official builtin maps are present even if not yet exported on disk
	var fallback_order: int = 10
	for official_id: StringName in ALL_MAP_IDS:
		if not seen.has(official_id):
			seen[official_id] = true
			entries.append({"id": official_id, "order": fallback_order})
		fallback_order += 10
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var oa: int = int(a.get("order", 999))
		var ob: int = int(b.get("order", 999))
		if oa != ob:
			return oa < ob
		return String(a.get("id", &"")) < String(b.get("id", &""))
	)
	for e: Dictionary in entries:
		_catalog_map_ids.append(e["id"] as StringName)

static func get_available_map_ids() -> Array[StringName]:
	var out: Array[StringName] = get_all_map_ids()
	for rid: StringName in _runtime_maps.keys():
		if not (rid in out):
			out.append(rid)
	return out

static func invalidate_catalog() -> void:
	_catalog_loaded = false

static func save_map_to_file(mdef: MapDefinition, file_path: String = "") -> Error:
	if mdef == null or mdef.map_id == &"":
		return ERR_INVALID_PARAMETER
	if file_path.ends_with(MapFileSerializer.FILE_EXTENSION):
		return MapFileSerializer.save_sbmap(mdef, file_path)
	var target_path: String = file_path
	if target_path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(USER_MAP_DIR))
		target_path = USER_MAP_DIR.path_join("%s.tres" % String(mdef.map_id))
	var err: Error = ResourceSaver.save(mdef, target_path)
	if err == OK:
		_catalog_loaded = false
	return err

static func get_map_category_label(cat: StringName) -> String:
	match cat:
		&"large": return "大型迷雾战场"
		&"custom": return "自定义地图"
		&"training": return "演武道场"
		_: return "标准竞技场"

func get_resolved_preview_path() -> String:
	if not preview_image_path.is_empty() and ResourceLoader.exists(preview_image_path):
		return preview_image_path
	var default_path: String = "res://assets/textures/map_previews/%s.png" % String(map_id)
	if ResourceLoader.exists(default_path):
		return default_path
	return ""

func load_preview_texture() -> Texture2D:
	var p: String = get_resolved_preview_path()
	if not p.is_empty():
		var tex := ResourceLoader.load(p) as Texture2D
		if tex != null:
			return tex
	return null

static func register_runtime_map(mdef: MapDefinition) -> void:
	if mdef != null and mdef.map_id != &"":
		_runtime_maps[mdef.map_id] = mdef

static func unregister_runtime_map(id: StringName) -> void:
	_runtime_maps.erase(id)

static func clear_runtime_maps() -> void:
	_runtime_maps.clear()

static func get_next_map_id(current_id: StringName) -> StringName:
	var avail: Array[StringName] = get_available_map_ids()
	var idx: int = avail.find(current_id)
	if idx < 0:
		return MAP_CRESCENT_SHRINE
	return avail[(idx + 1) % avail.size()]

static func load_map(id: StringName) -> MapDefinition:
	if _runtime_maps.has(id):
		return _runtime_maps[id] as MapDefinition
	if not _catalog_loaded:
		reload_map_catalog()
	if _catalog_paths.has(id):
		var cpath: String = String(_catalog_paths[id])
		if cpath.ends_with(MapFileSerializer.FILE_EXTENSION):
			var sres: MapDefinition = MapFileSerializer.load_sbmap(cpath)
			if sres != null:
				return sres
		elif ResourceLoader.exists(cpath):
			var cres := load(cpath) as MapDefinition
			if cres != null:
				return cres
	var user_sbmap: String = USER_MAP_DIR.path_join("%s%s" % [String(id), MapFileSerializer.FILE_EXTENSION])
	if FileAccess.file_exists(user_sbmap):
		var u_sb: MapDefinition = MapFileSerializer.load_sbmap(user_sbmap)
		if u_sb != null:
			return u_sb
	var user_path: String = USER_MAP_DIR.path_join("%s.tres" % String(id))
	if ResourceLoader.exists(user_path):
		var ures := load(user_path) as MapDefinition
		if ures != null:
			return ures
	var path := "res://data/maps/%s.tres" % String(id)
	if ResourceLoader.exists(path):
		var res := load(path) as MapDefinition
		if res != null:
			return res
	return create_builtin(id)

static func create_builtin(id: StringName) -> MapDefinition:
	var m := MapDefinition.new()
	match id:
		MAP_SHOJI_MANOR:
			m.populate_shoji_manor()
		MAP_ABYSS_BRIDGES:
			m.populate_abyss_bridges()
		MAP_FROZEN_LAKE:
			m.populate_frozen_lake()
		MAP_GALE_CANYON:
			m.populate_gale_canyon()
		MAP_MIST_BAMBOO:
			m.populate_mist_bamboo()
		MAP_CRIMSON_PALACE:
			m.populate_crimson_palace()
		MAP_MIST_HARBOR:
			m.populate_mist_harbor()
		MAP_TENSHU_TERRACE:
			m.populate_tenshu_terrace()
		MAP_DOJO_COURTYARD:
			m.populate_dojo_courtyard()
		_:
			m.populate_default_shrine()
	return m

## Creates a clean blank custom map of arbitrary size with optional continuous TerrainHeightfield.
static func create_blank_custom(
	p_id: StringName,
	p_display_name: String = "未命名秘境",
	p_half_size: Vector2 = Vector2(14.0, 14.0),
	p_with_terrain: bool = true,
	p_cell_size: float = 0.5
) -> MapDefinition:
	var m := MapDefinition.new()
	m.map_id = p_id
	m.display_name = p_display_name
	m.subtitle = "自定义秘境"
	m.tactical_tag = "自定义地图"
	m.theme_id = &"shrine"
	m.map_category = &"custom"
	m.sort_order = 200
	m.is_playable_in_lobby = true
	m.arena_shape = &"box"
	var clamped_hs := Vector2(
		clampf(p_half_size.x, MapFileSerializer.MIN_HALF_EXTENT, MapFileSerializer.MAX_HALF_EXTENT),
		clampf(p_half_size.y, MapFileSerializer.MIN_HALF_EXTENT, MapFileSerializer.MAX_HALF_EXTENT)
	)
	m.half_size = clamped_hs
	m.half_extent = maxf(clamped_hs.x, clamped_hs.y)
	m.circle_radius = m.half_extent
	m.obstacles.clear()
	m.breakable_walls.clear()
	m.wall_segments.clear()
	m.water_zones.clear()
	m.elevated_zones.clear()
	m.ramps.clear()
	m.grip_zones.clear()
	m.sight_occluders.clear()
	m.ambient_triggers.clear()
	m.decor_props.clear()
	m.trigger_zones.clear()
	m.map_triggers.clear()
	m.custom_vars.clear()
	m.map_script = ""
	m.map_mode = MAP_MODE_ARENA
	m.adventure_config.clear()
	m.rpg_entities.clear()
	m.rpg_dialogues.clear()
	m.rpg_quests.clear()
	m.rpg_regions.clear()
	m.rpg_items.clear()
	var sy: float = clampf(clamped_hs.y * 0.65, 2.0, 24.0)
	m.spawn_a = Vector2(0.0, -sy)
	m.spawn_b = Vector2(0.0, sy)
	m.altar_center = Vector2.ZERO
	m.altar_radius = minf(3.0, minf(clamped_hs.x, clamped_hs.y) * 0.35)
	m.item_spawn_points = [{"pos": Vector2.ZERO, "label": "中央祭坛"}]
	if p_with_terrain:
		var tf := TerrainHeightfield.new()
		tf.initialize_for_half_size(clamped_hs, p_cell_size, 0.0, TerrainHeightfield.SURFACE_STONE)
		m.terrain = tf
	else:
		m.terrain = null
	return m

## Creates a curated 160m x 160m compact RPG sandbox starter village ("青岚忍村 · 启程箱庭")
## featuring katana-only start, substitute doll, NPC village elder & shuriken master, herb gathering,
## bamboo grove bandits, jizo checkpoint, and a complete playable starter quest loop.
static func create_adventure_village_template(
	p_id: StringName = &"rpg_qinglan_village",
	p_display_name: String = "青岚忍村 · 启程箱庭",
	p_half_size: Vector2 = Vector2(80.0, 80.0),
	p_cell_size: float = 1.0
) -> MapDefinition:
	var m := create_blank_custom(p_id, p_display_name, p_half_size, true, p_cell_size)
	m.map_mode = MAP_MODE_ADVENTURE
	m.subtitle = "小村启程 · 习刃问道"
	m.tactical_tag = "RPG 冒险 · 紧凑箱庭 · 纯刀起步"
	m.theme_id = &"shrine"
	m.map_category = &"adventure"
	m.camera_size = 20.0
	m.combat_camera_size = 16.5
	m.spawn_a = Vector2(0.0, 26.0)
	m.spawn_b = Vector2(0.0, -26.0)
	m.altar_center = Vector2(0.0, 14.0)
	m.item_spawn_points.clear()

	m.adventure_config = {
		"start_weapons": [], # Katana-only start: learn shuriken arts through quests!
		"start_gear": [],
		"start_substitutes": 1,
		"start_title": "村口学徒",
		"start_hour": 8.0,
		"day_length_seconds": 720.0,
	}

	# Sculpt layered box-garden terrain: surrounding mountain ridges, NW shallow creek, and textured village trails
	if m.terrain != null and m.terrain.is_valid():
		m.terrain.water_level = -0.65
		# Paint lush grass outside the central village stone plaza, dirt trails north into bamboo grove
		m.terrain.paint_surface(Vector2(-24.0, -14.0), 22.0, TerrainHeightfield.SURFACE_GRASS)
		m.terrain.paint_surface(Vector2(24.0, -14.0), 22.0, TerrainHeightfield.SURFACE_GRASS)
		m.terrain.paint_surface(Vector2(0.0, -16.0), 12.0, TerrainHeightfield.SURFACE_DIRT)
		m.terrain.paint_surface(Vector2(0.0, 24.0), 8.0, TerrainHeightfield.SURFACE_DIRT)
		# Gentle surrounding mountain rim framing the village basin (leaves central +-24m flat & cleanly walkable)
		for ridge_pt: Vector2 in [
			Vector2(-36.0, -34.0), Vector2(0.0, -38.0), Vector2(36.0, -34.0),
			Vector2(-38.0, 0.0), Vector2(38.0, 0.0), Vector2(-34.0, 36.0), Vector2(34.0, 36.0)
		]:
			m.terrain.apply_brush_raise(ridge_pt, 14.0, 2.8)
		# NW scenic shallow creek basin
		m.terrain.apply_brush_lower(Vector2(-22.0, -6.0), 6.5, 0.95)
		m.terrain.apply_brush_lower(Vector2(-24.0, -14.0), 6.5, 0.95)
		m.terrain.paint_surface(Vector2(-23.0, -10.0), 7.5, TerrainHeightfield.SURFACE_SHALLOW_WATER)
		m.terrain.auto_paint_by_slope_and_height(true)

	# Village architecture & scenic props around the central square (0, 18) -> north bamboo trail (0, -22)
	m.decor_props = [
		{"id": &"v_torii_south", "center": Vector2(0.0, 19.5), "kind": &"torii_grand", "yaw_deg": 0.0, "scale": 1.0, "scale_y": 1.0, "seed": 11, "base_y": 0.0},
		{"id": &"v_machiya_w", "center": Vector2(-11.0, 18.0), "kind": &"machiya_house", "yaw_deg": 90.0, "scale": 1.0, "scale_y": 1.0, "seed": 12, "base_y": 0.0, "linked_collider_id": &"v_house_col_w"},
		{"id": &"v_machiya_e", "center": Vector2(11.0, 18.0), "kind": &"machiya_house", "yaw_deg": -90.0, "scale": 1.0, "scale_y": 1.0, "seed": 13, "base_y": 0.0, "linked_collider_id": &"v_house_col_e"},
		{"id": &"v_teahouse_nw", "center": Vector2(-10.0, 4.0), "kind": &"tea_house", "yaw_deg": 45.0, "scale": 1.0, "scale_y": 1.0, "seed": 14, "base_y": 0.0, "linked_collider_id": &"v_teahouse_col"},
		{"id": &"v_shrine_ne", "center": Vector2(10.5, 4.0), "kind": &"shrine_hall", "yaw_deg": -45.0, "scale": 1.0, "scale_y": 1.0, "seed": 15, "base_y": 0.0, "linked_collider_id": &"v_shrine_col"},
		{"id": &"v_lantern_w", "center": Vector2(-4.5, 16.0), "kind": &"stone_lantern", "yaw_deg": 0.0, "scale": 1.0, "scale_y": 1.0, "seed": 16, "base_y": 0.0},
		{"id": &"v_lantern_e", "center": Vector2(4.5, 16.0), "kind": &"stone_lantern", "yaw_deg": 0.0, "scale": 1.0, "scale_y": 1.0, "seed": 17, "base_y": 0.0},
		{"id": &"v_pine_nw", "center": Vector2(-16.0, -8.0), "kind": &"ancient_pine", "yaw_deg": 20.0, "scale": 1.15, "scale_y": 1.1, "seed": 18, "base_y": 0.0},
		{"id": &"v_sakura_e", "center": Vector2(15.5, 12.0), "kind": &"sakura_tree", "yaw_deg": -35.0, "scale": 1.1, "scale_y": 1.05, "seed": 19, "base_y": 0.0},
	]
	m.obstacles = [
		{"id": &"v_house_col_w", "center": Vector2(-11.0, 18.0), "size": Vector2(4.6, 5.2), "height": 2.6, "reflective": false, "kind": &"invisible_collider", "yaw_deg": 0.0},
		{"id": &"v_house_col_e", "center": Vector2(11.0, 18.0), "size": Vector2(4.6, 5.2), "height": 2.6, "reflective": false, "kind": &"invisible_collider", "yaw_deg": 0.0},
		{"id": &"v_teahouse_col", "center": Vector2(-10.0, 4.0), "size": Vector2(3.6, 3.6), "height": 2.6, "reflective": false, "kind": &"invisible_collider", "yaw_deg": 45.0},
		{"id": &"v_shrine_col", "center": Vector2(10.5, 4.0), "size": Vector2(4.0, 3.4), "height": 2.6, "reflective": false, "kind": &"invisible_collider", "yaw_deg": -45.0},
		{"id": &"v_dojo_wall_n", "center": Vector2(0.0, -4.5), "size": Vector2(4.4, 0.8), "height": 2.3, "reflective": true, "kind": &"wall", "yaw_deg": 0.0},
		{"id": &"gate_mirror_vault", "center": Vector2(16.0, 2.0), "size": Vector2(0.8, 4.2), "height": 2.6, "reflective": false, "kind": &"pillar", "yaw_deg": 0.0},
		{"id": &"mirror_wall_east", "center": Vector2(19.5, -2.5), "size": Vector2(3.6, 0.7), "height": 2.4, "reflective": true, "kind": &"copper_mirror", "yaw_deg": 45.0},
	]
	m.sight_occluders = [
		{"id": &"v_bamboo_1", "center": Vector2(-7.5, -14.0), "size": Vector2(3.8, 3.8), "radius": 1.9, "shape": &"circle", "kind": &"bamboo_grove", "mode": &"curtain", "angle": 0.0},
		{"id": &"v_bamboo_2", "center": Vector2(7.5, -14.0), "size": Vector2(3.8, 3.8), "radius": 1.9, "shape": &"circle", "kind": &"bamboo_grove", "mode": &"curtain", "angle": 0.0},
		{"id": &"v_grass_1", "center": Vector2(-3.5, -12.0), "size": Vector2(3.3, 3.3), "radius": 1.65, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
	]

	# 4 core RPG entity types: NPCs, Checkpoint, Collectibles, Enemies
	m.rpg_entities = [
		{
			"id": &"npc_elder",
			"entity_type": &"npc",
			"pos": Vector2(-2.6, 14.5),
			"yaw_deg": 15.0,
			"display_name": "青岚村长",
			"skin_id": &"komuso_flute",
			"dialogue_id": &"dlg_elder_intro",
			"active_dialogue_id": &"dlg_elder_active",
			"completed_dialogue_id": &"dlg_elder_done",
			"quest_id": &"q_village_first_blade",
		},
		{
			"id": &"npc_shuriken_master",
			"entity_type": &"npc",
			"pos": Vector2(4.2, 10.0),
			"yaw_deg": -25.0,
			"display_name": "飞刃师父 · 影翁",
			"skin_id": &"ronin_kasa",
			"dialogue_id": &"dlg_master_straight",
			"quest_id": &"q_learn_straight_shuriken",
			"move_mode": &"fixed",
			"schedule_enabled": false,
		},
		{
			"id": &"npc_night_watch",
			"entity_type": &"npc",
			"pos": Vector2(6.5, 16.5),
			"yaw_deg": 0.0,
			"display_name": "巡夜村丁",
			"skin_id": &"komuso_flute",
			"dialogue_id": &"dlg_night_watch",
			"move_mode": &"patrol_pingpong",
			"patrol_waypoints": [Vector2(6.5, 16.5), Vector2(6.5, 6.0), Vector2(-6.0, 6.0)],
			"patrol_wait_sec": 1.5,
			"schedule_enabled": true,
			"schedule_start_hour": 18.0,
			"schedule_end_hour": 6.0,
		},
		{
			"id": &"cp_village_jizo",
			"entity_type": &"checkpoint",
			"pos": Vector2(0.0, 22.0),
			"yaw_deg": 0.0,
			"display_name": "村口地藏石龛",
			"refill_substitutes": 1,
		},
		{
			"id": &"col_herb_1",
			"entity_type": &"collectible",
			"pos": Vector2(-7.0, 10.5),
			"yaw_deg": 0.0,
			"display_name": "山间止血草",
			"item_id": &"herb_leaf",
			"item_count": 1,
			"visual_kind": &"herb",
			"gather_ticks": 0,
			"respawn_ticks": 0,
		},
		{
			"id": &"col_herb_2",
			"entity_type": &"collectible",
			"pos": Vector2(8.0, -2.0),
			"yaw_deg": 0.0,
			"display_name": "山间止血草",
			"item_id": &"herb_leaf",
			"item_count": 1,
			"visual_kind": &"herb",
			"gather_ticks": 0,
			"respawn_ticks": 0,
		},
		{
			"id": &"col_ore_1",
			"entity_type": &"collectible",
			"pos": Vector2(-11.5, -4.0),
			"yaw_deg": 15.0,
			"display_name": "寒铁矿脉",
			"item_id": &"iron_ore",
			"item_count": 2,
			"visual_kind": &"ore",
			"gather_ticks": 48,
			"respawn_ticks": 900,
		},
		{
			"id": &"col_ammo_1",
			"entity_type": &"collectible",
			"pos": Vector2(10.5, 9.5),
			"yaw_deg": 0.0,
			"display_name": "忍具补给箱",
			"item_id": &"ammo_pouch",
			"item_count": 1,
			"visual_kind": &"chest",
			"gather_ticks": 0,
			"respawn_ticks": 0,
		},
		{
			"id": &"col_substitute_1",
			"entity_type": &"collectible",
			"pos": Vector2(-6.5, 2.5),
			"yaw_deg": 0.0,
			"display_name": "替身木偶",
			"item_id": &"substitute_doll",
			"item_count": 1,
			"visual_kind": &"doll",
			"gather_ticks": 0,
			"respawn_ticks": 0,
		},
		{
			"id": &"qobj_village_stele",
			"entity_type": &"quest_object",
			"pos": Vector2(0.0, 11.5),
			"yaw_deg": 0.0,
			"display_name": "青岚古碑",
			"interact_label": "调查碑文",
			"inspect_text": "碑刻记述：东侧折影镜室藏有先辈秘卷，需借铜锣机关启门。",
			"require_quest_id": &"",
			"required_item_id": &"",
			"required_item_count": 1,
			"consume_required_item": false,
			"reward_item_id": &"gale_pill",
			"reward_item_count": 1,
			"linked_obstacle_id": &"",
			"repeatable": false,
		},
		{
			"id": &"target_mirror_gong",
			"entity_type": &"puzzle_target",
			"pos": Vector2(19.5, 2.0),
			"yaw_deg": 0.0,
			"display_name": "镜室铜锣靶",
			"target_radius": 0.85,
			"required_weapon": &"",
			"require_bounced": false,
			"linked_obstacle_id": &"gate_mirror_vault",
			"linked_var": "vault_gong_hit",
			"reset_ticks": 0,
		},
		{
			"id": &"col_scroll_ricochet",
			"entity_type": &"collectible",
			"pos": Vector2(21.5, 2.0),
			"yaw_deg": 0.0,
			"display_name": "折影镖秘卷",
			"item_id": &"scroll_ricochet",
			"item_count": 1,
			"visual_kind": &"scroll",
			"unlock_weapon_id": &"ricochet",
		},
		{
			"id": &"enemy_dummy_1",
			"entity_type": &"enemy_spawner",
			"pos": Vector2(-5.0, 7.0),
			"yaw_deg": 0.0,
			"display_name": "演武稻草桩",
			"skin_id": &"bamboo_bandit",
			"weapon_id": &"straight",
			"ai_tier": &"dummy",
			"aggro_radius": 0.0,
			"patrol_radius": 0.0,
			"is_dummy": true,
			"enemy_tag": &"training_dummy",
			"respawnable": false,
		},
		{
			"id": &"enemy_bandit_1",
			"entity_type": &"enemy_spawner",
			"pos": Vector2(-3.0, -16.5),
			"yaw_deg": 0.0,
			"display_name": "竹林山贼",
			"skin_id": &"bamboo_bandit",
			"weapon_id": &"straight",
			"ai_tier": &"genin",
			"aggro_radius": 11.0,
			"patrol_radius": 3.5,
			"is_dummy": false,
			"enemy_tag": &"bamboo_bandit",
			"patrol_waypoints": [Vector2(4.0, -18.5), Vector2(8.0, -15.5), Vector2(2.0, -21.0)],
			"drop_item_id": &"ancient_letter",
			"drop_item_count": 1,
			"respawnable": false,
		},
		{
			"id": &"enemy_bandit_2",
			"entity_type": &"enemy_spawner",
			"pos": Vector2(4.0, -18.5),
			"yaw_deg": 0.0,
			"display_name": "竹林斥候",
			"skin_id": &"bamboo_bandit",
			"weapon_id": &"straight",
			"ai_tier": &"genin",
			"aggro_radius": 11.0,
			"patrol_radius": 3.5,
			"is_dummy": false,
			"enemy_tag": &"bamboo_bandit",
			"patrol_waypoints": [Vector2(4.0, -18.5), Vector2(8.0, -15.5), Vector2(2.0, -21.0)],
			"drop_item_id": &"ancient_letter",
			"drop_item_count": 1,
			"respawnable": false,
		},
	]

	m.rpg_dialogues = [
		{
			"id": &"dlg_elder_intro",
			"lines": [
				{
					"speaker": "青岚村长",
					"skin_id": &"komuso_flute",
					"text": "醒来了？北边竹林近来来了山贼，你先拿着腰间的忍刀去斩碎村边演武稻草桩，顺手采两株止血草回来。",
					"choices": [
						{"label": "我这就去（接取：初试忍刀）", "action": &"accept_quest", "action_arg": &"q_village_first_blade"},
						{"label": "先四处看看", "action": &"close"},
					],
				},
			],
		},
		{
			"id": &"dlg_elder_active",
			"lines": [
				{
					"speaker": "青岚村长",
					"skin_id": &"komuso_flute",
					"text": "演武稻草桩就在村西边空地，先拔刀试着斩碎它练练手感。",
					"choices": [],
				},
				{
					"speaker": "青岚村长",
					"skin_id": &"komuso_flute",
					"text": "顺手把广场两侧草地上的两株山间止血草采回来，办妥后再找我复命。",
					"choices": [{"label": "我这就去办", "action": &"close"}],
				},
			],
		},
		{
			"id": &"dlg_elder_done",
			"lines": [
				{
					"speaker": "青岚村长",
					"skin_id": &"komuso_flute",
					"text": "你的刀法已颇具火候，村口那点小试炼难不倒你了。",
					"choices": [],
				},
				{
					"speaker": "青岚村长",
					"skin_id": &"komuso_flute",
					"text": "去广场东边找飞刃师父影翁吧，他会传授你真正的影流飞镖之道。",
					"choices": [{"label": "多谢村长指引", "action": &"close"}],
				},
			],
		},
		{
			"id": &"dlg_night_watch",
			"lines": [
				{
					"speaker": "巡夜村丁",
					"skin_id": &"komuso_flute",
					"text": "夜深露重，石灯笼刚点亮。白日里我都在歇息，入夜才出来巡村。",
					"choices": [],
				},
				{
					"speaker": "巡夜村丁",
					"skin_id": &"komuso_flute",
					"text": "北面竹林里常有山贼潜伏，入林前最好躲进高草观察动静再动手。",
					"choices": [{"label": "多谢提醒", "action": &"close"}],
				},
			],
		},
		{
			"id": &"dlg_master_straight",
			"lines": [
				{
					"speaker": "飞刃师父 · 影翁",
					"skin_id": &"ronin_kasa",
					"text": "想学飞镖流派？先去北面竹林解决那两名山贼，证明你的身法与刀锋。记住，忍界一击定生死，带上替身木偶再去。",
					"choices": [
						{"label": "领命！去清剿竹林山贼（接取：飞刃初传）", "action": &"accept_quest", "action_arg": &"q_learn_straight_shuriken"},
						{"label": "稍后再来请教", "action": &"close"},
					],
				},
			],
		},
	]

	m.rpg_quests = [
		{
			"id": &"q_village_first_blade",
			"title": "初试忍刀",
			"desc": "斩碎村口演武稻草桩并采集 2 株山间止血草，随后向青岚村长复命。",
			"turn_in_npc": &"npc_elder",
			"objectives": [
				{"id": &"obj_dummy", "type": &"kill", "target": &"training_dummy", "count": 1, "label": "斩碎演武稻草桩"},
				{"id": &"obj_herbs", "type": &"collect", "target": &"herb_leaf", "count": 2, "label": "采集山间止血草"},
			],
			"rewards": {
				"weapons": [],
				"gear": [&"dash_boots"],
				"substitutes": 1,
				"banner": "习得「影步履」(右键突进) · 获赠替身木偶 ×1",
			},
		},
		{
			"id": &"q_learn_straight_shuriken",
			"title": "飞刃初传 · 直线镖",
			"desc": "前往村北竹林击溃 2 名山贼，回来向影翁学习第一式飞镖「直线镖」。",
			"turn_in_npc": &"npc_shuriken_master",
			"objectives": [
				{"id": &"obj_bandits", "type": &"kill", "target": &"bamboo_bandit", "count": 2, "label": "击溃竹林山贼"},
			],
			"rewards": {
				"weapons": [&"straight"],
				"gear": [&"guard_bracer"],
				"substitutes": 1,
				"banner": "习得飞镖流派「直线镖」(E 键投掷) 与「御镖护腕」！",
			},
		},
	]
	m.rpg_regions = [
		{"id": &"reg_village_sq", "name": "青岚忍村 · 村口广场", "subtitle": "静谧起点 · 习刃问道", "center": Vector2(0.0, 16.0), "size": Vector2(30.0, 26.0)},
		{"id": &"reg_bamboo_north", "name": "村北幽篁竹林", "subtitle": "山贼盘踞 · 潜影暗杀", "center": Vector2(0.0, -16.5), "size": Vector2(28.0, 18.0)},
		{"id": &"reg_mirror_vault", "name": "东侧折影镜室", "subtitle": "铜锣机关 · 秘卷藏处", "center": Vector2(19.0, 1.0), "size": Vector2(12.0, 14.0)},
	]
	m.rpg_items = [
		{
			"id": &"village_charm",
			"name": "青岚护符",
			"category": &"quest",
			"desc": "青岚村世代相传的竹编护身符，凭此可获村中暗哨信任。",
			"max_stack": 1,
			"use_effect": &"none",
			"effect_arg": &"",
			"glyph": "符",
		},
	]
	return m

func populate_default_item_anchors() -> void:
	item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "中央祭坛"},
		{"pos": Vector2(-5.0, 0.0), "label": "西侧通道"},
		{"pos": Vector2(5.0, 0.0), "label": "东侧通道"},
		{"pos": Vector2(-9.2, 0.0), "label": "西侧外廊"},
		{"pos": Vector2(9.2, 0.0), "label": "东侧外廊"},
	]

## Returns authored sight occluders for this map, or curated 180-deg symmetric defaults for classic arenas
## (so pre-existing .tres maps automatically gain interactive non-colliding stealth cover!).
func get_effective_sight_occluders() -> Array[Dictionary]:
	if not sight_occluders.is_empty():
		return sight_occluders
	match map_id:
		MAP_CRESCENT_SHRINE:
			return [
				{"id": &"shrine_curt_w", "center": Vector2(-8.4, -3.0), "size": Vector2(3.2, 0.50), "radius": 1.6, "shape": &"box", "kind": &"shide_rope", "mode": &"curtain", "angle": 0.0},
				{"id": &"shrine_curt_e", "center": Vector2(8.4, 3.0), "size": Vector2(3.2, 0.50), "radius": 1.6, "shape": &"box", "kind": &"shide_rope", "mode": &"curtain", "angle": 0.0},
				{"id": &"shrine_flower_nw", "center": Vector2(-8.2, -7.2), "size": Vector2(3.2, 3.2), "radius": 1.65, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
				{"id": &"shrine_flower_se", "center": Vector2(8.2, 7.2), "size": Vector2(3.2, 3.2), "radius": 1.65, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
				{"id": &"shrine_maple_sw", "center": Vector2(-8.0, 6.2), "size": Vector2(3.4, 3.4), "radius": 1.75, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
				{"id": &"shrine_maple_ne", "center": Vector2(8.0, -6.2), "size": Vector2(3.4, 3.4), "radius": 1.75, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
				{"id": &"shrine_grass_w", "center": Vector2(-8.5, 1.5), "size": Vector2(3.0, 3.0), "radius": 1.55, "shape": &"circle", "kind": &"sakura_bush", "mode": &"brush", "angle": 0.0},
				{"id": &"shrine_grass_e", "center": Vector2(8.5, -1.5), "size": Vector2(3.0, 3.0), "radius": 1.55, "shape": &"circle", "kind": &"sakura_bush", "mode": &"brush", "angle": 0.0},
			]
		MAP_SHOJI_MANOR:
			return [
				{"id": &"manor_noren_n", "center": Vector2(0.0, -4.4), "size": Vector2(4.0, 0.52), "radius": 2.0, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
				{"id": &"manor_noren_s", "center": Vector2(0.0, 4.4), "size": Vector2(4.0, 0.52), "radius": 2.0, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
				{"id": &"manor_noren_w", "center": Vector2(-8.6, 0.0), "size": Vector2(3.4, 0.50), "radius": 1.7, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
				{"id": &"manor_noren_e", "center": Vector2(8.6, 0.0), "size": Vector2(3.4, 0.50), "radius": 1.7, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
				{"id": &"manor_flower_ne", "center": Vector2(7.6, -7.6), "size": Vector2(3.0, 3.0), "radius": 1.50, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
				{"id": &"manor_flower_sw", "center": Vector2(-7.6, 7.6), "size": Vector2(3.0, 3.0), "radius": 1.50, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
			]
		MAP_ABYSS_BRIDGES:
			return [
				{"id": &"bridge_curt_nw", "center": Vector2(-5.4, -7.1), "size": Vector2(0.50, 2.6), "radius": 1.3, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": PI * 0.5},
				{"id": &"bridge_curt_se", "center": Vector2(5.4, 7.1), "size": Vector2(0.50, 2.6), "radius": 1.3, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": PI * 0.5},
				{"id": &"bridge_curt_ne", "center": Vector2(5.4, -7.1), "size": Vector2(0.50, 2.6), "radius": 1.3, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": PI * 0.5},
				{"id": &"bridge_curt_sw", "center": Vector2(-5.4, 7.1), "size": Vector2(0.50, 2.6), "radius": 1.3, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": PI * 0.5},
				{"id": &"bridge_reed_nw", "center": Vector2(-11.4, -5.8), "size": Vector2(2.8, 2.8), "radius": 1.45, "shape": &"circle", "kind": &"reed_patch", "mode": &"brush", "angle": 0.0},
				{"id": &"bridge_reed_se", "center": Vector2(11.4, 5.8), "size": Vector2(2.8, 2.8), "radius": 1.45, "shape": &"circle", "kind": &"reed_patch", "mode": &"brush", "angle": 0.0},
			]
		MAP_FROZEN_LAKE:
			return [
				{"id": &"ice_pine_w", "center": Vector2(-8.2, -2.6), "size": Vector2(3.2, 3.2), "radius": 1.65, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
				{"id": &"ice_pine_e", "center": Vector2(8.2, 2.6), "size": Vector2(3.2, 3.2), "radius": 1.65, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
				{"id": &"ice_reed_sw", "center": Vector2(-7.0, 5.6), "size": Vector2(3.0, 3.0), "radius": 1.55, "shape": &"circle", "kind": &"reed_patch", "mode": &"brush", "angle": 0.0},
				{"id": &"ice_reed_ne", "center": Vector2(7.0, -5.6), "size": Vector2(3.0, 3.0), "radius": 1.55, "shape": &"circle", "kind": &"reed_patch", "mode": &"brush", "angle": 0.0},
			]
		MAP_GALE_CANYON:
			return [
				{"id": &"canyon_curt_n", "center": Vector2(0.0, -5.4), "size": Vector2(0.55, 3.6), "radius": 1.8, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": PI * 0.5},
				{"id": &"canyon_curt_s", "center": Vector2(0.0, 5.4), "size": Vector2(0.55, 3.6), "radius": 1.8, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": PI * 0.5},
				{"id": &"canyon_grass_nw", "center": Vector2(-9.6, -5.4), "size": Vector2(3.2, 3.2), "radius": 1.65, "shape": &"circle", "kind": &"reed_patch", "mode": &"brush", "angle": 0.0},
				{"id": &"canyon_grass_se", "center": Vector2(9.6, 5.4), "size": Vector2(3.2, 3.2), "radius": 1.65, "shape": &"circle", "kind": &"reed_patch", "mode": &"brush", "angle": 0.0},
				{"id": &"canyon_grass_sw", "center": Vector2(-9.6, 5.4), "size": Vector2(3.2, 3.2), "radius": 1.65, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
				{"id": &"canyon_grass_ne", "center": Vector2(9.6, -5.4), "size": Vector2(3.2, 3.2), "radius": 1.65, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
			]
		_:
			return []

## Returns ambient micro-interaction triggers (wind chimes, dry leaf piles, shallow puddles, firefly swarms).
func get_effective_ambient_triggers() -> Array[Dictionary]:
	if not ambient_triggers.is_empty():
		return ambient_triggers
	match map_id:
		MAP_CRESCENT_SHRINE:
			return [
				{"id": &"shr_chime_w", "center": Vector2(-8.4, -3.0), "radius": 1.35, "kind": &"wind_chime"},
				{"id": &"shr_chime_e", "center": Vector2(8.4, 3.0), "radius": 1.35, "kind": &"wind_chime"},
				{"id": &"shr_leaf_nw", "center": Vector2(-4.2, -7.2), "radius": 1.45, "kind": &"dry_leaves"},
				{"id": &"shr_leaf_se", "center": Vector2(4.2, 7.2), "radius": 1.45, "kind": &"dry_leaves"},
				{"id": &"shr_ff_w", "center": Vector2(-8.2, -7.2), "radius": 1.65, "kind": &"firefly_swarm"},
				{"id": &"shr_ff_e", "center": Vector2(8.2, 7.2), "radius": 1.65, "kind": &"firefly_swarm"},
			]
		MAP_SHOJI_MANOR:
			return [
				{"id": &"mn_chime_n", "center": Vector2(0.0, -4.4), "radius": 1.45, "kind": &"wind_chime"},
				{"id": &"mn_chime_s", "center": Vector2(0.0, 4.4), "radius": 1.45, "kind": &"wind_chime"},
			]
		MAP_ABYSS_BRIDGES:
			return [
				{"id": &"br_pud_w", "center": Vector2(-6.6, 0.0), "radius": 1.45, "kind": &"shallow_puddle"},
				{"id": &"br_pud_e", "center": Vector2(6.6, 0.0), "radius": 1.45, "kind": &"shallow_puddle"},
				{"id": &"br_ff_n", "center": Vector2(0.0, -7.1), "radius": 1.55, "kind": &"firefly_swarm"},
				{"id": &"br_ff_s", "center": Vector2(0.0, 7.1), "radius": 1.55, "kind": &"firefly_swarm"},
			]
		MAP_GALE_CANYON:
			return [
				{"id": &"gc_leaf_w", "center": Vector2(-5.5, -2.0), "radius": 1.55, "kind": &"dry_leaves"},
				{"id": &"gc_leaf_e", "center": Vector2(5.5, 2.0), "radius": 1.55, "kind": &"dry_leaves"},
			]
		_:
			return []

# ------------------------------------------------------------------------------
# 1. 残月神社 — Classic 24x24 Outdoor Red Maple Courtyard (Balanced Baseline)
# ------------------------------------------------------------------------------
func populate_default_shrine() -> void:
	map_id = MAP_CRESCENT_SHRINE
	display_name = "残月神社"
	subtitle = "红枫月庭 · 均衡基准"
	tactical_tag = "24×24方院 · 外墙反光 · 经典全能"
	theme_id = &"shrine"
	map_category = &"standard"
	sort_order = 10
	is_playable_in_lobby = true
	arena_shape = &"box"
	half_extent = 12.0
	half_size = Vector2(12.0, 12.0)
	circle_radius = 12.0
	wall_thickness = 0.5
	obstacle_height = 2.2
	camera_size = 22.8
	outer_walls_reflective = true
	outer_walls_solid_to_projectiles = true
	spawn_a = Vector2(0.0, -9.0)
	spawn_b = Vector2(0.0, 9.0)
	altar_center = Vector2.ZERO
	altar_radius = 3.0
	wall_segments = []
	breakable_walls = []
	water_zones = []
	ice_surface = false
	grip_zones = []
	wind_enabled = false
	obstacles = [
		{"id": &"screen_a", "center": Vector2(0.0, -5.0), "size": Vector2(4.0, 0.8), "reflective": false, "kind": &"screen"},
		{"id": &"screen_b", "center": Vector2(0.0, 5.0), "size": Vector2(4.0, 0.8), "reflective": false, "kind": &"screen"},
		{"id": &"pillar_nw", "center": Vector2(-5.0, -3.0), "size": Vector2(1.6, 1.6), "reflective": true, "kind": &"pillar"},
		{"id": &"pillar_se", "center": Vector2(5.0, 3.0), "size": Vector2(1.6, 1.6), "reflective": true, "kind": &"pillar"},
		{"id": &"pillar_ne", "center": Vector2(5.0, -3.0), "size": Vector2(1.6, 1.6), "reflective": true, "kind": &"pillar"},
		{"id": &"pillar_sw", "center": Vector2(-5.0, 3.0), "size": Vector2(1.6, 1.6), "reflective": true, "kind": &"pillar"},
	]
	populate_default_item_anchors()
	patrol_points = [
		Vector2(0.0, 0.0), Vector2(-8.5, 0.0), Vector2(8.5, 0.0),
		Vector2(-8.0, -7.0), Vector2(8.0, -7.0), Vector2(-8.0, 7.0), Vector2(8.0, 7.0),
		Vector2(0.0, -2.5), Vector2(0.0, 2.5),
	]

# ------------------------------------------------------------------------------
# 2. 鬼邸障子屋 — Indoor 22x22 Edo Tatami Mansion · Diagonal Spawns · 8 Breakable Shoji Doors
# ------------------------------------------------------------------------------
func populate_shoji_manor() -> void:
	map_id = MAP_SHOJI_MANOR
	display_name = "鬼邸障子屋"
	subtitle = "暖烛榻榻米 · 一击破障"
	tactical_tag = "室内和室 · 对角出生 · 8扇可破坏纸门(重镖/蓄力穿杀)"
	theme_id = &"shoji_manor"
	map_category = &"standard"
	sort_order = 20
	is_playable_in_lobby = true
	arena_shape = &"box"
	half_extent = 11.0
	half_size = Vector2(11.0, 11.0)
	circle_radius = 11.0
	wall_thickness = 0.5
	obstacle_height = 2.3
	camera_size = 21.4
	outer_walls_reflective = false
	outer_walls_solid_to_projectiles = true
	spawn_a = Vector2(-8.2, -8.2)
	spawn_b = Vector2(8.2, 8.2)
	altar_center = Vector2.ZERO
	altar_radius = 2.8
	wall_segments = []
	water_zones = []
	ice_surface = false
	grip_zones = []
	wind_enabled = false
	obstacles = [
		# 4 black-lacquer structural corner posts framing the 4 corner tatami rooms (also block diagonal spawn LOS!)
		{"id": &"lacquer_nw", "center": Vector2(-4.4, -4.4), "size": Vector2(1.0, 1.0), "reflective": false, "kind": &"lacquer_post"},
		{"id": &"lacquer_se", "center": Vector2(4.4, 4.4), "size": Vector2(1.0, 1.0), "reflective": false, "kind": &"lacquer_post"},
		{"id": &"lacquer_ne", "center": Vector2(4.4, -4.4), "size": Vector2(1.0, 1.0), "reflective": false, "kind": &"lacquer_post"},
		{"id": &"lacquer_sw", "center": Vector2(-4.4, 4.4), "size": Vector2(1.0, 1.0), "reflective": false, "kind": &"lacquer_post"},
		# 2 antique reflective bronze folding screens flanking the central hall
		{"id": &"copper_screen_w", "center": Vector2(-4.4, 0.0), "size": Vector2(0.75, 2.8), "reflective": true, "kind": &"copper_mirror"},
		{"id": &"copper_screen_e", "center": Vector2(4.4, 0.0), "size": Vector2(0.75, 2.8), "reflective": true, "kind": &"copper_mirror"},
	]
	# 8 symmetric one-hit breakable Shoji paper sliding doors (every room still has 2.7m wide outer veranda exits!)
	breakable_walls = [
		{"id": &"shoji_nw_e", "center": Vector2(-4.4, -6.6), "size": Vector2(0.36, 3.4), "kind": &"shoji_door"},
		{"id": &"shoji_nw_s", "center": Vector2(-6.6, -4.4), "size": Vector2(3.4, 0.36), "kind": &"shoji_door"},
		{"id": &"shoji_se_w", "center": Vector2(4.4, 6.6), "size": Vector2(0.36, 3.4), "kind": &"shoji_door"},
		{"id": &"shoji_se_n", "center": Vector2(6.6, 4.4), "size": Vector2(3.4, 0.36), "kind": &"shoji_door"},
		{"id": &"shoji_ne_w", "center": Vector2(4.4, -6.6), "size": Vector2(0.36, 3.4), "kind": &"shoji_door"},
		{"id": &"shoji_ne_s", "center": Vector2(6.6, -4.4), "size": Vector2(3.4, 0.36), "kind": &"shoji_door"},
		{"id": &"shoji_sw_e", "center": Vector2(-4.4, 6.6), "size": Vector2(0.36, 3.4), "kind": &"shoji_door"},
		{"id": &"shoji_sw_n", "center": Vector2(-6.6, 4.4), "size": Vector2(3.4, 0.36), "kind": &"shoji_door"},
	]
	# Equidistant along NE-SW anti-diagonal (matching NW/SE spawns!)
	item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "中庭正席"},
		{"pos": Vector2(2.6, -2.6), "label": "东北内廊"},
		{"pos": Vector2(-2.6, 2.6), "label": "西南内廊"},
		{"pos": Vector2(7.6, -7.6), "label": "东北和室"},
		{"pos": Vector2(-7.6, 7.6), "label": "西南和室"},
	]
	patrol_points = [
		Vector2(0.0, 0.0), Vector2(0.0, -7.4), Vector2(0.0, 7.4),
		Vector2(-9.6, 0.0), Vector2(9.6, 0.0),
		Vector2(-7.6, 7.6), Vector2(7.6, -7.6),
		Vector2(-9.6, -6.0), Vector2(9.6, 6.0),
	]

# ------------------------------------------------------------------------------
# 3. 无边断桥 — Wall-less 28x18 Suspended Timber Twin Bridges over Endless Dark River
# ------------------------------------------------------------------------------
func populate_abyss_bridges() -> void:
	map_id = MAP_ABYSS_BRIDGES
	display_name = "无边断桥"
	subtitle = "暗江孤岛 · 无墙栈桥"
	tactical_tag = "东西横向 · 无外墙零反弹 · 隔江通镖 · 飞钩跃江"
	theme_id = &"abyss_bridges"
	map_category = &"standard"
	sort_order = 30
	is_playable_in_lobby = true
	arena_shape = &"box"
	half_extent = 14.0
	half_size = Vector2(14.0, 8.5)
	circle_radius = 14.0
	wall_thickness = 0.35
	obstacle_height = 2.0
	camera_size = 19.6
	outer_walls_reflective = false
	outer_walls_solid_to_projectiles = false # No outer walls! Missed shurikens splash over river & return to nearest bridge edge!
	spawn_a = Vector2(-12.0, 0.0)
	spawn_b = Vector2(12.0, 0.0)
	altar_center = Vector2.ZERO
	altar_radius = 2.9
	wall_segments = []
	breakable_walls = []
	ice_surface = false
	grip_zones = []
	wind_enabled = false
	# 4 huge 6.4x4.0m river bays carving out West/East piers + North/Center/South timber bridges + Central Octagon Island!
	water_zones = [
		{"id": &"river_nw", "center": Vector2(-6.6, -3.7), "size": Vector2(6.4, 4.0), "kind": &"river_bay"},
		{"id": &"river_ne", "center": Vector2(6.6, -3.7), "size": Vector2(6.4, 4.0), "kind": &"river_bay"},
		{"id": &"river_sw", "center": Vector2(-6.6, 3.7), "size": Vector2(6.4, 4.0), "kind": &"river_bay"},
		{"id": &"river_se", "center": Vector2(6.6, 3.7), "size": Vector2(6.4, 4.0), "kind": &"river_bay"},
	]
	obstacles = [
		# Pier lantern gate screens blocking straight West-East spawn LOS while leaving wide N/S pier walkways
		{"id": &"pier_screen_w", "center": Vector2(-10.2, 0.0), "size": Vector2(0.75, 3.0), "reflective": false, "kind": &"bridge_gate"},
		{"id": &"pier_screen_e", "center": Vector2(10.2, 0.0), "size": Vector2(0.75, 3.0), "reflective": false, "kind": &"bridge_gate"},
		# 4 slim reflective stone lantern pillars at the 4 corners of the Central Water Pavilion Island
		{"id": &"island_pillar_nw", "center": Vector2(-2.9, -2.9), "size": Vector2(1.05, 1.05), "reflective": true, "kind": &"pillar"},
		{"id": &"island_pillar_se", "center": Vector2(2.9, 2.9), "size": Vector2(1.05, 1.05), "reflective": true, "kind": &"pillar"},
		{"id": &"island_pillar_ne", "center": Vector2(2.9, -2.9), "size": Vector2(1.05, 1.05), "reflective": true, "kind": &"pillar"},
		{"id": &"island_pillar_sw", "center": Vector2(-2.9, 2.9), "size": Vector2(1.05, 1.05), "reflective": true, "kind": &"pillar"},
	]
	item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "八角水榭"},
		{"pos": Vector2(0.0, -7.1), "label": "北侧浮桥"},
		{"pos": Vector2(0.0, 7.1), "label": "南侧浮桥"},
		{"pos": Vector2(0.0, -4.4), "label": "北水榭阶"},
		{"pos": Vector2(0.0, 4.4), "label": "南水榭阶"},
	]
	patrol_points = [
		Vector2(0.0, 0.0), Vector2(-6.6, 0.0), Vector2(6.6, 0.0),
		Vector2(0.0, -7.1), Vector2(0.0, 7.1),
		Vector2(-6.6, -7.1), Vector2(6.6, -7.1),
		Vector2(-6.6, 7.1), Vector2(6.6, 7.1),
		Vector2(-11.8, -5.0), Vector2(-11.8, 5.0),
		Vector2(11.8, -5.0), Vector2(11.8, 5.0),
	]

# ------------------------------------------------------------------------------
# 4. 镜冰寒潭 — True Circular Ø24m Natural Frozen Alpine Lake · Low-Friction Ice Inertia
# ------------------------------------------------------------------------------
func populate_frozen_lake() -> void:
	map_id = MAP_FROZEN_LAKE
	display_name = "镜冰寒潭"
	subtitle = "天然冰湖 · 惯性滑行"
	tactical_tag = "真圆形冰湖 · 冰面飘移/闪避+20% · 礁石急停"
	theme_id = &"frozen_lake"
	map_category = &"standard"
	sort_order = 40
	is_playable_in_lobby = true
	arena_shape = &"circle"
	half_extent = 12.0
	half_size = Vector2(12.0, 12.0)
	circle_radius = 12.0
	wall_thickness = 0.6
	obstacle_height = 2.1
	camera_size = 22.8
	outer_walls_reflective = false # Natural snow-cliff rim absorbs projectiles
	outer_walls_solid_to_projectiles = true
	spawn_a = Vector2(0.0, -9.0)
	spawn_b = Vector2(0.0, 9.0)
	altar_center = Vector2.ZERO
	altar_radius = 3.0
	wall_segments = []
	breakable_walls = []
	water_zones = []
	ice_surface = true
	wind_enabled = false
	# Snow-rock traction islands where actors immediately regain crisp ground grip!
	grip_zones = [
		{"center": Vector2(0.0, -9.0), "radius": 2.4},
		{"center": Vector2(0.0, 9.0), "radius": 2.4},
		{"center": Vector2(-6.6, 4.4), "radius": 2.6},
		{"center": Vector2(6.6, -4.4), "radius": 2.6},
	]
	obstacles = [
		# Natural snow-rock ridges protecting spawns
		{"id": &"ice_ridge_n", "center": Vector2(0.0, -5.2), "size": Vector2(3.6, 0.9), "reflective": false, "kind": &"snow_rock"},
		{"id": &"ice_ridge_s", "center": Vector2(0.0, 5.2), "size": Vector2(3.6, 0.9), "reflective": false, "kind": &"snow_rock"},
		# Asymmetric 180-deg pair of translucent reflective glacial crystal monoliths
		{"id": &"crystal_w", "center": Vector2(-5.4, -1.6), "size": Vector2(1.4, 2.2), "reflective": true, "kind": &"ice_pillar"},
		{"id": &"crystal_e", "center": Vector2(5.4, 1.6), "size": Vector2(1.4, 2.2), "reflective": true, "kind": &"ice_pillar"},
		# Opposite pair of jagged snow boulders anchoring the rocky grip islands
		{"id": &"boulder_ne", "center": Vector2(5.6, -4.4), "size": Vector2(1.7, 1.5), "reflective": false, "kind": &"snow_rock"},
		{"id": &"boulder_sw", "center": Vector2(-5.6, 4.4), "size": Vector2(1.7, 1.5), "reflective": false, "kind": &"snow_rock"},
	]
	item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "冰心月纹"},
		{"pos": Vector2(-4.2, 2.2), "label": "西冰裂带"},
		{"pos": Vector2(4.2, -2.2), "label": "东冰裂带"},
		{"pos": Vector2(-8.4, -1.0), "label": "西岸寒冰"},
		{"pos": Vector2(8.4, 1.0), "label": "东岸寒冰"},
	]
	patrol_points = [
		Vector2(0.0, 0.0), Vector2(-7.8, 0.0), Vector2(7.8, 0.0),
		Vector2(-4.5, -6.8), Vector2(4.5, 6.8),
		Vector2(4.5, -6.8), Vector2(-4.5, 6.8),
		Vector2(-3.0, 2.5), Vector2(3.0, -2.5),
	]

# ------------------------------------------------------------------------------
# 5. 朔风裂谷 — Wide 28x18 Rust-Rock Canyon · W/E Spawns · Deterministic Periodic Crosswind
# ------------------------------------------------------------------------------
func populate_gale_canyon() -> void:
	map_id = MAP_GALE_CANYON
	display_name = "朔风裂谷"
	subtitle = "风蚀红岩 · 朔风偏镖"
	tactical_tag = "28×18横向峡谷 · 周期横风拐弯弹道 · 顺风+15%移速"
	theme_id = &"gale_canyon"
	map_category = &"standard"
	sort_order = 50
	is_playable_in_lobby = true
	arena_shape = &"box"
	half_extent = 14.0
	half_size = Vector2(14.0, 8.8)
	circle_radius = 14.0
	wall_thickness = 0.6
	obstacle_height = 2.4
	camera_size = 20.0
	outer_walls_reflective = false # Sheer canyon sandstone cliffs absorb shurikens
	outer_walls_solid_to_projectiles = true
	spawn_a = Vector2(-11.6, 0.0)
	spawn_b = Vector2(11.6, 0.0)
	altar_center = Vector2.ZERO
	altar_radius = 2.9
	wall_segments = []
	breakable_walls = []
	water_zones = []
	ice_surface = false
	grip_zones = []
	wind_enabled = true
	obstacles = [
		# Staggered vertical wind-scoured canyon rock spires protecting West/East spawns
		{"id": &"canyon_rock_w", "center": Vector2(-7.4, -0.5), "size": Vector2(1.2, 3.6), "reflective": false, "kind": &"canyon_rock"},
		{"id": &"canyon_rock_e", "center": Vector2(7.4, 0.5), "size": Vector2(1.2, 3.6), "reflective": false, "kind": &"canyon_rock"},
		# Twin weathered bronze-plated reflective canyon war-monoliths
		{"id": &"bronze_slab_nw", "center": Vector2(-3.8, -5.0), "size": Vector2(3.0, 1.05), "reflective": true, "kind": &"bronze_slab"},
		{"id": &"bronze_slab_se", "center": Vector2(3.8, 5.0), "size": Vector2(3.0, 1.05), "reflective": true, "kind": &"bronze_slab"},
		# Opposite red-rock boulders creating wind-sheltered pockets
		{"id": &"canyon_boulder_sw", "center": Vector2(-3.4, 4.5), "size": Vector2(1.8, 1.6), "reflective": false, "kind": &"canyon_rock"},
		{"id": &"canyon_boulder_ne", "center": Vector2(3.4, -4.5), "size": Vector2(1.8, 1.6), "reflective": false, "kind": &"canyon_rock"},
	]
	item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "风眼古坛"},
		{"pos": Vector2(0.0, -5.8), "label": "北崖风口"},
		{"pos": Vector2(0.0, 5.8), "label": "南崖风口"},
		{"pos": Vector2(-3.4, 0.0), "label": "西峡风廊"},
		{"pos": Vector2(3.4, 0.0), "label": "东峡风廊"},
	]
	patrol_points = [
		Vector2(0.0, 0.0), Vector2(0.0, -6.2), Vector2(0.0, 6.2),
		Vector2(-10.5, -5.5), Vector2(10.5, 5.5),
		Vector2(-10.5, 5.5), Vector2(10.5, -5.5),
		Vector2(-4.2, -1.5), Vector2(4.2, 1.5),
	]

# ------------------------------------------------------------------------------
# 6. 幽影竹林 — Large 38x34m Moonlit Stealth Bamboo Forest · 12 Actors / 4 Factions
# ------------------------------------------------------------------------------
func populate_mist_bamboo() -> void:
	map_id = MAP_MIST_BAMBOO
	display_name = "幽影竹林"
	subtitle = "大图迷雾 · 竹海潜影"
	tactical_tag = "38×34大型暗林 · 12人/4阵 · 高草花丛/暖帘/竹丛遮视线"
	theme_id = &"mist_bamboo"
	map_category = &"large"
	sort_order = 60
	is_playable_in_lobby = true
	arena_shape = &"box"
	half_extent = 19.0
	half_size = Vector2(19.0, 17.0)
	circle_radius = 19.0
	wall_thickness = 0.6
	obstacle_height = 2.4
	camera_size = 33.5
	combat_camera_size = 16.6
	max_actors = 12
	max_factions = 4
	allow_team_mode = true
	allow_ffa_mode = true
	min_spawn_spacing = 1.25
	spawn_los_safe_distance = 13.0
	outer_walls_reflective = true
	outer_walls_solid_to_projectiles = true
	spawn_a = Vector2(0.0, -14.6)
	spawn_b = Vector2(0.0, 14.6)
	altar_center = Vector2.ZERO
	altar_radius = 3.2
	wall_segments = []
	breakable_walls = []
	water_zones = []
	ice_surface = false
	grip_zones = []
	wind_enabled = false

	obstacles = [
		# Sheltered North/South & West/East perimeter screens blocking 100% of opening cross-zone LOS
		{"id": &"mb_screen_n", "center": Vector2(0.0, -11.6), "size": Vector2(18.0, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"mb_screen_s", "center": Vector2(0.0, 11.6), "size": Vector2(18.0, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"mb_screen_w", "center": Vector2(-13.4, 0.0), "size": Vector2(0.9, 18.0), "reflective": false, "kind": &"screen"},
		{"id": &"mb_screen_e", "center": Vector2(13.4, 0.0), "size": Vector2(0.9, 18.0), "reflective": false, "kind": &"screen"},
		# 4 reflective moon-stone obelisk pillars around central glade
		{"id": &"mb_pillar_nw", "center": Vector2(-6.2, -4.8), "size": Vector2(1.8, 1.8), "reflective": true, "kind": &"pillar"},
		{"id": &"mb_pillar_se", "center": Vector2(6.2, 4.8), "size": Vector2(1.8, 1.8), "reflective": true, "kind": &"pillar"},
		{"id": &"mb_pillar_ne", "center": Vector2(6.2, -4.8), "size": Vector2(1.8, 1.8), "reflective": true, "kind": &"pillar"},
		{"id": &"mb_pillar_sw", "center": Vector2(-6.2, 4.8), "size": Vector2(1.8, 1.8), "reflective": true, "kind": &"pillar"},
	]

	# 16 symmetric non-colliding interactive sight occluders: hanging noren curtains, tall grass, spider-lily patches & bamboo groves!
	sight_occluders = [
		{"id": &"mb_curt_nw", "center": Vector2(-11.0, -10.2), "size": Vector2(3.8, 0.55), "radius": 1.9, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
		{"id": &"mb_curt_se", "center": Vector2(11.0, 10.2), "size": Vector2(3.8, 0.55), "radius": 1.9, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
		{"id": &"mb_curt_ne", "center": Vector2(11.0, -10.2), "size": Vector2(3.8, 0.55), "radius": 1.9, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
		{"id": &"mb_curt_sw", "center": Vector2(-11.0, 10.2), "size": Vector2(3.8, 0.55), "radius": 1.9, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
		{"id": &"mb_grass_w", "center": Vector2(-9.6, 0.0), "size": Vector2(4.4, 4.4), "radius": 2.25, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
		{"id": &"mb_grass_e", "center": Vector2(9.6, 0.0), "size": Vector2(4.4, 4.4), "radius": 2.25, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
		{"id": &"mb_grass_n", "center": Vector2(0.0, -7.4), "size": Vector2(4.2, 4.2), "radius": 2.15, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
		{"id": &"mb_grass_s", "center": Vector2(0.0, 7.4), "size": Vector2(4.2, 4.2), "radius": 2.15, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
		{"id": &"mb_flower_nw", "center": Vector2(-3.6, -4.0), "size": Vector2(3.5, 3.5), "radius": 1.75, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
		{"id": &"mb_flower_se", "center": Vector2(3.6, 4.0), "size": Vector2(3.5, 3.5), "radius": 1.75, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
		{"id": &"mb_flower_ne", "center": Vector2(3.6, -4.0), "size": Vector2(3.5, 3.5), "radius": 1.75, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
		{"id": &"mb_flower_sw", "center": Vector2(-3.6, 4.0), "size": Vector2(3.5, 3.5), "radius": 1.75, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
		{"id": &"mb_grove_nw", "center": Vector2(-9.8, -5.2), "size": Vector2(3.8, 3.8), "radius": 1.95, "shape": &"circle", "kind": &"bamboo_grove", "mode": &"curtain", "angle": 0.0},
		{"id": &"mb_grove_se", "center": Vector2(9.8, 5.2), "size": Vector2(3.8, 3.8), "radius": 1.95, "shape": &"circle", "kind": &"bamboo_grove", "mode": &"curtain", "angle": 0.0},
		{"id": &"mb_grove_ne", "center": Vector2(9.8, -5.2), "size": Vector2(3.8, 3.8), "radius": 1.95, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
		{"id": &"mb_grove_sw", "center": Vector2(-9.8, 5.2), "size": Vector2(3.8, 3.8), "radius": 1.95, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
	]
	ambient_triggers = [
		{"id": &"mb_chime_nw", "center": Vector2(-11.0, -10.2), "radius": 1.5, "kind": &"wind_chime"},
		{"id": &"mb_chime_se", "center": Vector2(11.0, 10.2), "radius": 1.5, "kind": &"wind_chime"},
		{"id": &"mb_chime_ne", "center": Vector2(11.0, -10.2), "radius": 1.5, "kind": &"wind_chime"},
		{"id": &"mb_chime_sw", "center": Vector2(-11.0, 10.2), "radius": 1.5, "kind": &"wind_chime"},
		{"id": &"mb_leaf_w", "center": Vector2(-6.2, 0.0), "radius": 1.6, "kind": &"dry_leaves"},
		{"id": &"mb_leaf_e", "center": Vector2(6.2, 0.0), "radius": 1.6, "kind": &"dry_leaves"},
		{"id": &"mb_ff_n", "center": Vector2(0.0, -7.4), "radius": 2.0, "kind": &"firefly_swarm"},
		{"id": &"mb_ff_s", "center": Vector2(0.0, 7.4), "radius": 2.0, "kind": &"firefly_swarm"},
	]

	spawn_zones = [
		{"id": &"mb_south", "label": "南竹林口", "center": Vector2(0.0, 14.4), "capacity": 6, "points": [Vector2(0.0, 14.6), Vector2(-2.2, 14.6), Vector2(2.2, 14.6), Vector2(-4.4, 14.6), Vector2(4.4, 14.6), Vector2(0.0, 13.0)]},
		{"id": &"mb_west", "label": "西古道口", "center": Vector2(-16.2, 0.0), "capacity": 4, "points": [Vector2(-16.4, 0.0), Vector2(-16.4, -2.4), Vector2(-16.4, 2.4), Vector2(-16.4, -4.8)]},
		{"id": &"mb_north", "label": "北竹林口", "center": Vector2(0.0, -14.4), "capacity": 6, "points": [Vector2(0.0, -14.6), Vector2(2.2, -14.6), Vector2(-2.2, -14.6), Vector2(4.4, -14.6), Vector2(-4.4, -14.6), Vector2(0.0, -13.0)]},
		{"id": &"mb_east", "label": "东古道口", "center": Vector2(16.2, 0.0), "capacity": 4, "points": [Vector2(16.4, 0.0), Vector2(16.4, 2.4), Vector2(16.4, -2.4), Vector2(16.4, 4.8)]},
	]
	ffa_spawn_points = [
		Vector2(0.0, 14.6), Vector2(0.0, -14.6),
		Vector2(-16.4, 0.0), Vector2(16.4, 0.0),
		Vector2(-16.4, -14.4), Vector2(16.4, 14.4),
		Vector2(16.4, -14.4), Vector2(-16.4, 14.4),
	]
	recommended_formations = [
		{"id": MatchModeConfig.MODE_DUEL_1V1, "label": "1v1 暗猎", "desc": "双人竹海迷雾潜杀", "is_ffa": false, "faction_count": 2, "team_sizes": [1, 1], "total_actors": 2},
		{"id": MatchModeConfig.MODE_TEAM_2V2, "label": "2v2 协同", "desc": "队友视野互享包抄", "is_ffa": false, "faction_count": 2, "team_sizes": [2, 2], "total_actors": 4},
		{"id": &"mb_4v4", "label": "4v4 林战", "desc": "8人双阵营迷雾大混战", "is_ffa": false, "faction_count": 2, "team_sizes": [4, 4], "total_actors": 8},
		{"id": &"mb_6v6", "label": "6v6 满编", "desc": "12人竹海大决战", "is_ffa": false, "faction_count": 2, "team_sizes": [6, 6], "total_actors": 12},
		{"id": &"mb_4x3", "label": "3×4 四阵", "desc": "四方阵营竹林逐鹿", "is_ffa": false, "faction_count": 4, "team_sizes": [3, 3, 3, 3], "total_actors": 12},
		{"id": &"mb_ffa8", "label": "8人混战", "desc": "八人各自为战暗影狩猎", "is_ffa": true, "faction_count": 2, "team_sizes": [], "total_actors": 8},
	]
	item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "竹心月坛"},
		{"pos": Vector2(-9.6, 0.0), "label": "西草伏径"},
		{"pos": Vector2(9.6, 0.0), "label": "东草伏径"},
		{"pos": Vector2(0.0, -7.4), "label": "北影花丘"},
		{"pos": Vector2(0.0, 7.4), "label": "南影花丘"},
	]
	patrol_points = [
		Vector2(0.0, 0.0), Vector2(-9.6, 0.0), Vector2(9.6, 0.0),
		Vector2(0.0, -7.4), Vector2(0.0, 7.4),
		Vector2(-10.5, -10.2), Vector2(10.5, 10.2),
		Vector2(10.5, -10.2), Vector2(-10.5, 10.2),
		Vector2(-4.5, -8.5), Vector2(4.5, 8.5),
	]

# ------------------------------------------------------------------------------
# 7. 绯影大殿 — Grand 42x36m Sengoku Palace Garden & Inner Shoji Hall · 16 Actors / 6 Factions
# ------------------------------------------------------------------------------
func populate_crimson_palace() -> void:
	map_id = MAP_CRIMSON_PALACE
	display_name = "绯影大殿"
	subtitle = "大图深宫 · 帘影破障"
	tactical_tag = "42×36大名庭院 · 16人/6阵 · 御帘+花树+可破纸门"
	theme_id = &"crimson_palace"
	map_category = &"large"
	sort_order = 70
	is_playable_in_lobby = true
	arena_shape = &"box"
	half_extent = 21.0
	half_size = Vector2(21.0, 18.0)
	circle_radius = 21.0
	wall_thickness = 0.6
	obstacle_height = 2.45
	camera_size = 37.0
	combat_camera_size = 17.0
	max_actors = 16
	max_factions = 6
	allow_team_mode = true
	allow_ffa_mode = true
	min_spawn_spacing = 1.25
	spawn_los_safe_distance = 13.5
	outer_walls_reflective = false
	outer_walls_solid_to_projectiles = true
	spawn_a = Vector2(-18.2, 0.0)
	spawn_b = Vector2(18.2, 0.0)
	altar_center = Vector2.ZERO
	altar_radius = 3.3
	wall_segments = []
	water_zones = []
	ice_surface = false
	grip_zones = []
	wind_enabled = false

	obstacles = [
		# West & East grand courtyard curtain walls (100% block W<->E direct spawn LOS)
		{"id": &"cp_wall_w", "center": Vector2(-14.8, 0.0), "size": Vector2(1.0, 22.0), "reflective": false, "kind": &"screen"},
		{"id": &"cp_wall_e", "center": Vector2(14.8, 0.0), "size": Vector2(1.0, 22.0), "reflective": false, "kind": &"screen"},
		# North & South pavilion fronts & center dividers
		{"id": &"cp_pav_nw", "center": Vector2(-7.8, -12.6), "size": Vector2(8.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"cp_pav_se", "center": Vector2(7.8, 12.6), "size": Vector2(8.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"cp_pav_ne", "center": Vector2(7.8, -12.6), "size": Vector2(8.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"cp_pav_sw", "center": Vector2(-7.8, 12.6), "size": Vector2(8.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"cp_div_n", "center": Vector2(0.0, -15.5), "size": Vector2(0.9, 4.8), "reflective": false, "kind": &"screen"},
		{"id": &"cp_div_s", "center": Vector2(0.0, 15.5), "size": Vector2(0.9, 4.8), "reflective": false, "kind": &"screen"},
		# 4 inner sanctuary lacquer corner pillars
		{"id": &"cp_post_nw", "center": Vector2(-5.6, -5.6), "size": Vector2(1.1, 1.1), "reflective": false, "kind": &"lacquer_post"},
		{"id": &"cp_post_se", "center": Vector2(5.6, 5.6), "size": Vector2(1.1, 1.1), "reflective": false, "kind": &"lacquer_post"},
		{"id": &"cp_post_ne", "center": Vector2(5.6, -5.6), "size": Vector2(1.1, 1.1), "reflective": false, "kind": &"lacquer_post"},
		{"id": &"cp_post_sw", "center": Vector2(-5.6, 5.6), "size": Vector2(1.1, 1.1), "reflective": false, "kind": &"lacquer_post"},
		# 4 antique reflective bronze palace mirrors
		{"id": &"cp_mir_nw", "center": Vector2(-9.8, -5.2), "size": Vector2(0.85, 3.0), "reflective": true, "kind": &"copper_mirror"},
		{"id": &"cp_mir_se", "center": Vector2(9.8, 5.2), "size": Vector2(0.85, 3.0), "reflective": true, "kind": &"copper_mirror"},
		{"id": &"cp_mir_ne", "center": Vector2(9.8, -5.2), "size": Vector2(0.85, 3.0), "reflective": true, "kind": &"copper_mirror"},
		{"id": &"cp_mir_sw", "center": Vector2(-9.8, 5.2), "size": Vector2(0.85, 3.0), "reflective": true, "kind": &"copper_mirror"},
	]

	# 4 symmetric breakable inner palace Shoji doors surrounding the central Moon Altar!
	breakable_walls = [
		{"id": &"cp_shoji_n", "center": Vector2(0.0, -5.6), "size": Vector2(4.2, 0.36), "kind": &"shoji_door"},
		{"id": &"cp_shoji_s", "center": Vector2(0.0, 5.6), "size": Vector2(4.2, 0.36), "kind": &"shoji_door"},
		{"id": &"cp_shoji_w", "center": Vector2(-5.6, 0.0), "size": Vector2(0.36, 4.2), "kind": &"shoji_door"},
		{"id": &"cp_shoji_e", "center": Vector2(5.6, 0.0), "size": Vector2(0.36, 4.2), "kind": &"shoji_door"},
	]

	# 18 symmetric non-colliding interactive sight occluders: grand crimson curtains, flower beds, maple canopies & tall grass!
	sight_occluders = [
		{"id": &"cp_curt_n", "center": Vector2(0.0, -11.4), "size": Vector2(4.6, 0.55), "radius": 2.3, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
		{"id": &"cp_curt_s", "center": Vector2(0.0, 11.4), "size": Vector2(4.6, 0.55), "radius": 2.3, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
		{"id": &"cp_curt_nw", "center": Vector2(-14.8, -14.4), "size": Vector2(0.55, 4.2), "radius": 2.1, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": PI * 0.5},
		{"id": &"cp_curt_se", "center": Vector2(14.8, 14.4), "size": Vector2(0.55, 4.2), "radius": 2.1, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": PI * 0.5},
		{"id": &"cp_curt_ne", "center": Vector2(14.8, -14.4), "size": Vector2(0.55, 4.2), "radius": 2.1, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": PI * 0.5},
		{"id": &"cp_curt_sw", "center": Vector2(-14.8, 14.4), "size": Vector2(0.55, 4.2), "radius": 2.1, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": PI * 0.5},
		{"id": &"cp_flower_w", "center": Vector2(-10.0, 0.0), "size": Vector2(4.2, 4.2), "radius": 2.1, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
		{"id": &"cp_flower_e", "center": Vector2(10.0, 0.0), "size": Vector2(4.2, 4.2), "radius": 2.1, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
		{"id": &"cp_flower_n", "center": Vector2(0.0, -8.8), "size": Vector2(4.0, 4.0), "radius": 2.0, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
		{"id": &"cp_flower_s", "center": Vector2(0.0, 8.8), "size": Vector2(4.0, 4.0), "radius": 2.0, "shape": &"circle", "kind": &"flower_patch", "mode": &"brush", "angle": 0.0},
		{"id": &"cp_maple_nw", "center": Vector2(-10.4, -9.2), "size": Vector2(4.2, 4.2), "radius": 2.1, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
		{"id": &"cp_maple_se", "center": Vector2(10.4, 9.2), "size": Vector2(4.2, 4.2), "radius": 2.1, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
		{"id": &"cp_maple_ne", "center": Vector2(10.4, -9.2), "size": Vector2(4.2, 4.2), "radius": 2.1, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
		{"id": &"cp_maple_sw", "center": Vector2(-10.4, 9.2), "size": Vector2(4.2, 4.2), "radius": 2.1, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
		{"id": &"cp_grass_nw", "center": Vector2(-4.2, -9.2), "size": Vector2(3.6, 3.6), "radius": 1.8, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
		{"id": &"cp_grass_se", "center": Vector2(4.2, 9.2), "size": Vector2(3.6, 3.6), "radius": 1.8, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
		{"id": &"cp_grass_ne", "center": Vector2(4.2, -9.2), "size": Vector2(3.6, 3.6), "radius": 1.8, "shape": &"circle", "kind": &"sakura_bush", "mode": &"brush", "angle": 0.0},
		{"id": &"cp_grass_sw", "center": Vector2(-4.2, 9.2), "size": Vector2(3.6, 3.6), "radius": 1.8, "shape": &"circle", "kind": &"sakura_bush", "mode": &"brush", "angle": 0.0},
	]
	ambient_triggers = [
		{"id": &"cp_chime_n", "center": Vector2(0.0, -11.4), "radius": 1.6, "kind": &"wind_chime"},
		{"id": &"cp_chime_s", "center": Vector2(0.0, 11.4), "radius": 1.6, "kind": &"wind_chime"},
		{"id": &"cp_leaf_nw", "center": Vector2(-10.4, -9.2), "radius": 1.75, "kind": &"dry_leaves"},
		{"id": &"cp_leaf_se", "center": Vector2(10.4, 9.2), "radius": 1.75, "kind": &"dry_leaves"},
		{"id": &"cp_ff_w", "center": Vector2(-10.0, 0.0), "radius": 2.0, "kind": &"firefly_swarm"},
		{"id": &"cp_ff_e", "center": Vector2(10.0, 0.0), "radius": 2.0, "kind": &"firefly_swarm"},
	]

	spawn_zones = [
		{"id": &"cp_west", "label": "西朱门", "center": Vector2(-18.2, 0.0), "capacity": 8, "points": [Vector2(-18.2, -8.4), Vector2(-18.2, -6.0), Vector2(-18.2, -3.6), Vector2(-18.2, -1.2), Vector2(-18.2, 1.2), Vector2(-18.2, 3.6), Vector2(-18.2, 6.0), Vector2(-18.2, 8.4)]},
		{"id": &"cp_nw", "label": "西北阁", "center": Vector2(-7.2, -15.4), "capacity": 4, "points": [Vector2(-10.5, -15.4), Vector2(-8.2, -15.4), Vector2(-5.9, -15.4), Vector2(-3.6, -15.4)]},
		{"id": &"cp_ne", "label": "东北阁", "center": Vector2(7.2, -15.4), "capacity": 4, "points": [Vector2(3.6, -15.4), Vector2(5.9, -15.4), Vector2(8.2, -15.4), Vector2(10.5, -15.4)]},
		{"id": &"cp_east", "label": "东朱门", "center": Vector2(18.2, 0.0), "capacity": 8, "points": [Vector2(18.2, 8.4), Vector2(18.2, 6.0), Vector2(18.2, 3.6), Vector2(18.2, 1.2), Vector2(18.2, -1.2), Vector2(18.2, -3.6), Vector2(18.2, -6.0), Vector2(18.2, -8.4)]},
		{"id": &"cp_se", "label": "东南阁", "center": Vector2(7.2, 15.4), "capacity": 4, "points": [Vector2(10.5, 15.4), Vector2(8.2, 15.4), Vector2(5.9, 15.4), Vector2(3.6, 15.4)]},
		{"id": &"cp_sw", "label": "西南阁", "center": Vector2(-7.2, 15.4), "capacity": 4, "points": [Vector2(-3.6, 15.4), Vector2(-5.9, 15.4), Vector2(-8.2, 15.4), Vector2(-10.5, 15.4)]},
	]
	# 10 well-spaced independent FFA anchors (every pair blocked by walls OR >= 14.6m > 13.5m!)
	ffa_spawn_points = [
		Vector2(-18.2, 0.0), Vector2(18.2, 0.0),
		Vector2(-19.4, -15.4), Vector2(19.4, 15.4),
		Vector2(19.4, -15.4), Vector2(-19.4, 15.4),
		Vector2(-4.8, -15.4), Vector2(4.8, 15.4),
		Vector2(4.8, -15.4), Vector2(-4.8, 15.4),
	]
	recommended_formations = [
		{"id": MatchModeConfig.MODE_TEAM_2V2, "label": "2v2 潜袭", "desc": "双人破障掀帘协同", "is_ffa": false, "faction_count": 2, "team_sizes": [2, 2], "total_actors": 4},
		{"id": &"cp_4v4", "label": "4v4 宫战", "desc": "8人双阵营大殿攻防", "is_ffa": false, "faction_count": 2, "team_sizes": [4, 4], "total_actors": 8},
		{"id": &"cp_8v8", "label": "8v8 满编", "desc": "16人东西双门总决战", "is_ffa": false, "faction_count": 2, "team_sizes": [8, 8], "total_actors": 16},
		{"id": &"cp_6x2", "label": "6×2 六宗", "desc": "12人六大阵营宫院乱战", "is_ffa": false, "faction_count": 6, "team_sizes": [2, 2, 2, 2, 2, 2], "total_actors": 12},
		{"id": &"cp_ffa10", "label": "10人混战", "desc": "十人暗影深宫大逃杀", "is_ffa": true, "faction_count": 2, "team_sizes": [], "total_actors": 10},
	]
	item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "月殿中坛"},
		{"pos": Vector2(-10.0, 0.0), "label": "西花庭"},
		{"pos": Vector2(10.0, 0.0), "label": "东花庭"},
		{"pos": Vector2(0.0, -8.8), "label": "北御廊"},
		{"pos": Vector2(0.0, 8.8), "label": "南御廊"},
	]
	patrol_points = [
		Vector2(0.0, 0.0), Vector2(-10.0, 0.0), Vector2(10.0, 0.0),
		Vector2(0.0, -8.8), Vector2(0.0, 8.8),
		Vector2(-12.5, -10.0), Vector2(12.5, 10.0),
		Vector2(12.5, -10.0), Vector2(-12.5, 10.0),
		Vector2(-3.2, -3.2), Vector2(3.2, 3.2),
	]

# ------------------------------------------------------------------------------
# 8. 雾港夜街 — Grand 44x38m Rainy Edo Harbor Alleyways, Canals, Willows & Wind Chimes · 16 Actors / 6 Factions
# ------------------------------------------------------------------------------
func populate_mist_harbor() -> void:
	map_id = MAP_MIST_HARBOR
	display_name = "雾港夜街"
	subtitle = "雨夜町巷 · 柳帘水桥"
	tactical_tag = "44×38雨夜港街 · 16人/6阵 · 暖帘/垂柳/浅水洼/风铃"
	theme_id = &"mist_harbor"
	map_category = &"large"
	sort_order = 80
	is_playable_in_lobby = true
	arena_shape = &"box"
	half_extent = 22.0
	half_size = Vector2(22.0, 19.0)
	circle_radius = 22.0
	wall_thickness = 0.6
	obstacle_height = 2.5
	camera_size = 38.5
	combat_camera_size = 16.8
	max_actors = 16
	max_factions = 6
	allow_team_mode = true
	allow_ffa_mode = true
	min_spawn_spacing = 1.25
	spawn_los_safe_distance = 13.5
	outer_walls_reflective = true
	outer_walls_solid_to_projectiles = true
	spawn_a = Vector2(-19.2, 0.0)
	spawn_b = Vector2(19.2, 0.0)
	altar_center = Vector2.ZERO
	altar_radius = 3.2
	wall_segments = []
	breakable_walls = []
	ice_surface = false
	grip_zones = []
	wind_enabled = false

	# Twin central dark harbor canal basins carving out North, Center, and South timber bridges!
	water_zones = [
		{"id": &"mh_canal_n", "center": Vector2(0.0, -7.8), "size": Vector2(4.2, 7.6), "kind": &"river_bay"},
		{"id": &"mh_canal_s", "center": Vector2(0.0, 7.8), "size": Vector2(4.2, 7.6), "kind": &"river_bay"},
	]

	# Symmetric Edo machiya townhouses & market walls (creating tense narrow night alleys!)
	obstacles = [
		{"id": &"mh_row_w", "center": Vector2(-15.2, 0.0), "size": Vector2(1.2, 23.0), "reflective": false, "kind": &"screen"},
		{"id": &"mh_row_e", "center": Vector2(15.2, 0.0), "size": Vector2(1.2, 23.0), "reflective": false, "kind": &"screen"},
		{"id": &"mh_house_nw", "center": Vector2(-8.2, -13.2), "size": Vector2(8.6, 1.0), "reflective": false, "kind": &"screen"},
		{"id": &"mh_house_se", "center": Vector2(8.2, 13.2), "size": Vector2(8.6, 1.0), "reflective": false, "kind": &"screen"},
		{"id": &"mh_house_ne", "center": Vector2(8.2, -13.2), "size": Vector2(8.6, 1.0), "reflective": false, "kind": &"screen"},
		{"id": &"mh_house_sw", "center": Vector2(-8.2, 13.2), "size": Vector2(8.6, 1.0), "reflective": false, "kind": &"screen"},
		{"id": &"mh_div_n", "center": Vector2(0.0, -16.4), "size": Vector2(0.9, 4.6), "reflective": false, "kind": &"screen"},
		{"id": &"mh_div_s", "center": Vector2(0.0, 16.4), "size": Vector2(0.9, 4.6), "reflective": false, "kind": &"screen"},
		# 4 reflective canal-side stone bridge lanterns/pillars
		{"id": &"mh_pil_nw", "center": Vector2(-6.8, -4.6), "size": Vector2(1.6, 1.6), "reflective": true, "kind": &"pillar"},
		{"id": &"mh_pil_se", "center": Vector2(6.8, 4.6), "size": Vector2(1.6, 1.6), "reflective": true, "kind": &"pillar"},
		{"id": &"mh_pil_ne", "center": Vector2(6.8, -4.6), "size": Vector2(1.6, 1.6), "reflective": true, "kind": &"pillar"},
		{"id": &"mh_pil_sw", "center": Vector2(-6.8, 4.6), "size": Vector2(1.6, 1.6), "reflective": true, "kind": &"pillar"},
	]

	# 16 rich non-colliding interactive sight occluders: shopfront Noren curtains, shide shrine ropes, weeping willows, sakura bushes & reeds!
	sight_occluders = [
		{"id": &"mh_curt_nw", "center": Vector2(-11.0, -6.2), "size": Vector2(4.2, 0.52), "radius": 2.1, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
		{"id": &"mh_curt_se", "center": Vector2(11.0, 6.2), "size": Vector2(4.2, 0.52), "radius": 2.1, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
		{"id": &"mh_curt_ne", "center": Vector2(11.0, -6.2), "size": Vector2(4.2, 0.52), "radius": 2.1, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
		{"id": &"mh_curt_sw", "center": Vector2(-11.0, 6.2), "size": Vector2(4.2, 0.52), "radius": 2.1, "shape": &"box", "kind": &"curtain", "mode": &"curtain", "angle": 0.0},
		{"id": &"mh_shide_n", "center": Vector2(0.0, -13.2), "size": Vector2(0.55, 3.8), "radius": 1.9, "shape": &"box", "kind": &"shide_rope", "mode": &"curtain", "angle": PI * 0.5},
		{"id": &"mh_shide_s", "center": Vector2(0.0, 13.2), "size": Vector2(0.55, 3.8), "radius": 1.9, "shape": &"box", "kind": &"shide_rope", "mode": &"curtain", "angle": PI * 0.5},
		{"id": &"mh_willow_nw", "center": Vector2(-4.8, -9.2), "size": Vector2(4.0, 4.0), "radius": 2.0, "shape": &"circle", "kind": &"weeping_willow", "mode": &"curtain", "angle": 0.0},
		{"id": &"mh_willow_se", "center": Vector2(4.8, 9.2), "size": Vector2(4.0, 4.0), "radius": 2.0, "shape": &"circle", "kind": &"weeping_willow", "mode": &"curtain", "angle": 0.0},
		{"id": &"mh_willow_ne", "center": Vector2(4.8, -9.2), "size": Vector2(4.0, 4.0), "radius": 2.0, "shape": &"circle", "kind": &"weeping_willow", "mode": &"curtain", "angle": 0.0},
		{"id": &"mh_willow_sw", "center": Vector2(-4.8, 9.2), "size": Vector2(4.0, 4.0), "radius": 2.0, "shape": &"circle", "kind": &"weeping_willow", "mode": &"curtain", "angle": 0.0},
		{"id": &"mh_reed_w", "center": Vector2(-10.8, 0.0), "size": Vector2(4.2, 4.2), "radius": 2.1, "shape": &"circle", "kind": &"reed_patch", "mode": &"brush", "angle": 0.0},
		{"id": &"mh_reed_e", "center": Vector2(10.8, 0.0), "size": Vector2(4.2, 4.2), "radius": 2.1, "shape": &"circle", "kind": &"reed_patch", "mode": &"brush", "angle": 0.0},
		{"id": &"mh_sak_nw", "center": Vector2(-11.4, -10.0), "size": Vector2(3.6, 3.6), "radius": 1.8, "shape": &"circle", "kind": &"sakura_bush", "mode": &"brush", "angle": 0.0},
		{"id": &"mh_sak_se", "center": Vector2(11.4, 10.0), "size": Vector2(3.6, 3.6), "radius": 1.8, "shape": &"circle", "kind": &"sakura_bush", "mode": &"brush", "angle": 0.0},
		{"id": &"mh_sak_ne", "center": Vector2(11.4, -10.0), "size": Vector2(3.6, 3.6), "radius": 1.8, "shape": &"circle", "kind": &"sakura_bush", "mode": &"brush", "angle": 0.0},
		{"id": &"mh_sak_sw", "center": Vector2(-11.4, 10.0), "size": Vector2(3.6, 3.6), "radius": 1.8, "shape": &"circle", "kind": &"sakura_bush", "mode": &"brush", "angle": 0.0},
	]

	# Rainy harbor ambient micro-triggers: puddles, bronze wind chimes & canal fireflies!
	ambient_triggers = [
		{"id": &"mh_chime_nw", "center": Vector2(-11.0, -6.2), "radius": 1.5, "kind": &"wind_chime"},
		{"id": &"mh_chime_se", "center": Vector2(11.0, 6.2), "radius": 1.5, "kind": &"wind_chime"},
		{"id": &"mh_chime_ne", "center": Vector2(11.0, -6.2), "radius": 1.5, "kind": &"wind_chime"},
		{"id": &"mh_chime_sw", "center": Vector2(-11.0, 6.2), "radius": 1.5, "kind": &"wind_chime"},
		{"id": &"mh_pud_w", "center": Vector2(-6.6, 0.0), "radius": 1.8, "kind": &"shallow_puddle"},
		{"id": &"mh_pud_e", "center": Vector2(6.6, 0.0), "radius": 1.8, "kind": &"shallow_puddle"},
		{"id": &"mh_pud_n", "center": Vector2(0.0, -13.2), "radius": 1.6, "kind": &"shallow_puddle"},
		{"id": &"mh_pud_s", "center": Vector2(0.0, 13.2), "radius": 1.6, "kind": &"shallow_puddle"},
		{"id": &"mh_ff_w", "center": Vector2(-4.8, -9.2), "radius": 2.0, "kind": &"firefly_swarm"},
		{"id": &"mh_ff_e", "center": Vector2(4.8, 9.2), "radius": 2.0, "kind": &"firefly_swarm"},
	]

	spawn_zones = [
		{"id": &"mh_west", "label": "西码头", "center": Vector2(-19.0, 0.0), "capacity": 8, "points": [Vector2(-19.0, -8.4), Vector2(-19.0, -6.0), Vector2(-19.0, -3.6), Vector2(-19.0, -1.2), Vector2(-19.0, 1.2), Vector2(-19.0, 3.6), Vector2(-19.0, 6.0), Vector2(-19.0, 8.4)]},
		{"id": &"mh_nw", "label": "西北茶屋", "center": Vector2(-7.8, -16.2), "capacity": 4, "points": [Vector2(-11.0, -16.2), Vector2(-8.6, -16.2), Vector2(-6.2, -16.2), Vector2(-3.8, -16.2)]},
		{"id": &"mh_ne", "label": "东北茶屋", "center": Vector2(7.8, -16.2), "capacity": 4, "points": [Vector2(3.8, -16.2), Vector2(6.2, -16.2), Vector2(8.6, -16.2), Vector2(11.0, -16.2)]},
		{"id": &"mh_east", "label": "东码头", "center": Vector2(19.0, 0.0), "capacity": 8, "points": [Vector2(19.0, 8.4), Vector2(19.0, 6.0), Vector2(19.0, 3.6), Vector2(19.0, 1.2), Vector2(19.0, -1.2), Vector2(19.0, -3.6), Vector2(19.0, -6.0), Vector2(19.0, -8.4)]},
		{"id": &"mh_se", "label": "东南茶屋", "center": Vector2(7.8, 16.2), "capacity": 4, "points": [Vector2(11.0, 16.2), Vector2(8.6, 16.2), Vector2(6.2, 16.2), Vector2(3.8, 16.2)]},
		{"id": &"mh_sw", "label": "西南茶屋", "center": Vector2(-7.8, 16.2), "capacity": 4, "points": [Vector2(-3.8, 16.2), Vector2(-6.2, 16.2), Vector2(-8.6, 16.2), Vector2(-11.0, 16.2)]},
	]
	ffa_spawn_points = [
		Vector2(-19.0, 0.0), Vector2(19.0, 0.0),
		Vector2(-20.2, -16.2), Vector2(20.2, 16.2),
		Vector2(20.2, -16.2), Vector2(-20.2, 16.2),
		Vector2(-4.8, -16.2), Vector2(4.8, 16.2),
		Vector2(4.8, -16.2), Vector2(-4.8, 16.2),
	]
	recommended_formations = [
		{"id": MatchModeConfig.MODE_TEAM_2V2, "label": "2v2 夜袭", "desc": "双人雨巷听铃暗杀", "is_ffa": false, "faction_count": 2, "team_sizes": [2, 2], "total_actors": 4},
		{"id": &"mh_4v4", "label": "4v4 巷战", "desc": "8人水桥暖帘攻防", "is_ffa": false, "faction_count": 2, "team_sizes": [4, 4], "total_actors": 8},
		{"id": &"mh_8v8", "label": "8v8 满编", "desc": "16人东西码头大决战", "is_ffa": false, "faction_count": 2, "team_sizes": [8, 8], "total_actors": 16},
		{"id": &"mh_6x2", "label": "6×2 六帮", "desc": "12人六方夜街乱斗", "is_ffa": false, "faction_count": 6, "team_sizes": [2, 2, 2, 2, 2, 2], "total_actors": 12},
		{"id": &"mh_ffa10", "label": "10人混战", "desc": "十人雾港暗影狩猎", "is_ffa": true, "faction_count": 2, "team_sizes": [], "total_actors": 10},
	]
	item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "中央石桥"},
		{"pos": Vector2(0.0, -13.2), "label": "北运河桥"},
		{"pos": Vector2(0.0, 13.2), "label": "南运河桥"},
		{"pos": Vector2(-10.8, 0.0), "label": "西市芦岸"},
		{"pos": Vector2(10.8, 0.0), "label": "东市芦岸"},
	]
	patrol_points = [
		Vector2(0.0, 0.0), Vector2(0.0, -13.2), Vector2(0.0, 13.2),
		Vector2(-10.8, 0.0), Vector2(10.8, 0.0),
		Vector2(-11.0, -6.2), Vector2(11.0, 6.2),
		Vector2(11.0, -6.2), Vector2(-11.0, 6.2),
	]

# ------------------------------------------------------------------------------
# 8. 影流竹庭 · 演武道场 — Dedicated 20x20 Bamboo Novice Training Courtyard
# ------------------------------------------------------------------------------
func populate_dojo_courtyard() -> void:
	map_id = MAP_DOJO_COURTYARD
	display_name = "影流竹庭"
	subtitle = "青石竹林 · 演武道场"
	tactical_tag = "20×20演武方庭 · 开阔视线 · 反光试镖柱与木人演武"
	theme_id = &"dojo"
	map_category = &"training"
	sort_order = 999
	is_playable_in_lobby = false
	arena_shape = &"box"
	half_extent = 10.0
	half_size = Vector2(10.0, 10.0)
	circle_radius = 10.0
	wall_thickness = 0.45
	obstacle_height = 1.9
	camera_size = 20.4
	outer_walls_reflective = true
	outer_walls_solid_to_projectiles = true
	spawn_a = Vector2(0.0, -4.4)
	spawn_b = Vector2(0.0, 6.6)
	altar_center = Vector2.ZERO
	altar_radius = 2.6
	wall_segments = []
	breakable_walls = []
	water_zones = []
	ice_surface = false
	grip_zones = []
	wind_enabled = false
	obstacles = [
		{"id": &"dojo_mirror_w", "center": Vector2(-5.8, -1.4), "size": Vector2(1.4, 1.4), "reflective": true, "kind": &"pillar"},
		{"id": &"dojo_mirror_e", "center": Vector2(5.8, -1.4), "size": Vector2(1.4, 1.4), "reflective": true, "kind": &"pillar"},
		{"id": &"dojo_screen_n", "center": Vector2(0.0, -7.0), "size": Vector2(3.6, 0.7), "reflective": false, "kind": &"screen"},
	]
	item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "演武中环"},
		{"pos": Vector2(-4.2, 2.2), "label": "西竹石阶"},
		{"pos": Vector2(4.2, 2.2), "label": "东竹石阶"},
	]
	patrol_points = [
		Vector2(0.0, 0.0), Vector2(-5.5, 3.0), Vector2(5.5, 3.0),
		Vector2(-5.5, -5.0), Vector2(5.5, -5.0), Vector2(0.0, 5.0),
	]

# ------------------------------------------------------------------------------
# Map-Driven Capacity, Recommended Formations & Full-Roster Authoritative Spawn Solver
# ------------------------------------------------------------------------------

## Returns this map's recommended formations (explicitly authored or auto-derived from max_actors/max_factions).
func get_recommended_formations() -> Array[Dictionary]:
	if not recommended_formations.is_empty():
		return recommended_formations
	var out: Array[Dictionary] = []
	var ma: int = maxi(2, max_actors)
	var mf: int = maxi(2, max_factions)
	if allow_team_mode:
		out.append({
			"id": MatchModeConfig.MODE_DUEL_1V1,
			"label": "1v1",
			"desc": "经典双人对决",
			"is_ffa": false,
			"faction_count": 2,
			"team_sizes": [1, 1],
			"total_actors": 2,
		})
		if ma >= 4:
			out.append({
				"id": MatchModeConfig.MODE_TEAM_2V2,
				"label": "2v2",
				"desc": "双人阵营协同",
				"is_ffa": false,
				"faction_count": 2,
				"team_sizes": [2, 2],
				"total_actors": 4,
			})
		if ma >= 6:
			out.append({
				"id": MatchModeConfig.MODE_TEAM_3V3,
				"label": "3v3",
				"desc": "三对三团战",
				"is_ffa": false,
				"faction_count": 2,
				"team_sizes": [3, 3],
				"total_actors": 6,
			})
		if ma >= 6 and mf >= 3:
			out.append({
				"id": MatchModeConfig.MODE_TEAM_2V2V2,
				"label": "2v2v2",
				"desc": "三方鼎立阵营战",
				"is_ffa": false,
				"faction_count": 3,
				"team_sizes": [2, 2, 2],
				"total_actors": 6,
			})
	if allow_ffa_mode:
		if ma >= 4:
			out.append({
				"id": MatchModeConfig.MODE_FFA_4,
				"label": "4人混战",
				"desc": "四人各自为战",
				"is_ffa": true,
				"faction_count": 2,
				"team_sizes": [],
				"total_actors": 4,
			})
		if ma >= 6:
			out.append({
				"id": MatchModeConfig.MODE_FFA_6,
				"label": "6人混战",
				"desc": "六人满编混战",
				"is_ffa": true,
				"faction_count": 2,
				"team_sizes": [],
				"total_actors": 6,
			})
	return out

func get_effective_los_safe_distance(is_two_team: bool) -> float:
	# 2-team battles ALWAYS require strict full-map opening LOS blocking!
	if is_two_team:
		return 0.0
	if spawn_los_safe_distance > 0.0:
		return spawn_los_safe_distance
	# Legacy 5 standard maps were authored for 1v1 symmetry; 3+/FFA on open courtyards
	# enforce no unobstructed opening shot within immediate lethal range (12.5m), while Shoji Manor stays strict 0.0!
	if spawn_zones.is_empty() and ffa_spawn_points.is_empty():
		if map_id in [MAP_CRESCENT_SHRINE, MAP_ABYSS_BRIDGES, MAP_FROZEN_LAKE, MAP_GALE_CANYON]:
			return 12.5
	return 0.0

## Returns structured team spawn zones for team_count active teams.
## Explicit map.spawn_zones take top priority; standard maps fall back to curated symmetric bases.
func get_effective_team_zones(team_count: int) -> Array[Dictionary]:
	var n: int = maxi(2, team_count)
	var out: Array[Dictionary] = []
	if not spawn_zones.is_empty():
		var total_z: int = spawn_zones.size()
		if n > total_z:
			# Return all zones so caller detects insufficient zone count cleanly
			for zi in range(total_z):
				out.append(_normalize_zone_dict(spawn_zones[zi], zi))
			return out
		# Pick n maximally spread zones around the authored list
		var picked_indices: Array[int] = []
		for k in range(n):
			var idx: int = int(floor(float(k) * float(total_z) / float(n))) % total_z
			while idx in picked_indices:
				idx = (idx + 1) % total_z
			picked_indices.append(idx)
		picked_indices.sort()
		for pi: int in picked_indices:
			out.append(_normalize_zone_dict(spawn_zones[pi], pi))
		return out

	var bases: Array = []
	if n <= 2:
		bases = _get_two_team_bases()
	elif n == 3:
		bases = _get_three_team_bases()
	elif n == 4:
		bases = _get_four_team_bases()
	else:
		bases = _get_procedural_n_team_bases(n)
	for bi in range(bases.size()):
		var raw_pts: Array = bases[bi]
		var pts: Array[Vector2] = []
		var sum_p := Vector2.ZERO
		for pv in raw_pts:
			var v: Vector2 = pv
			pts.append(v)
			sum_p += v
		var ctr: Vector2 = sum_p / float(maxi(1, pts.size()))
		out.append({
			"id": StringName("zone_%d" % (bi + 1)),
			"label": "出生区 %d" % (bi + 1),
			"center": ctr,
			"capacity": pts.size(),
			"points": pts,
		})
	return out

func _normalize_zone_dict(raw: Dictionary, idx: int) -> Dictionary:
	var pts: Array[Vector2] = []
	for pv in raw.get("points", []):
		pts.append(pv as Vector2)
	var ctr: Vector2 = raw.get("center", Vector2.ZERO)
	if ctr == Vector2.ZERO and not pts.is_empty():
		var sp := Vector2.ZERO
		for p: Vector2 in pts:
			sp += p
		ctr = sp / float(pts.size())
	var cap: int = int(raw.get("capacity", pts.size()))
	if cap <= 0:
		cap = maxi(1, pts.size())
	return {
		"id": raw.get("id", StringName("zone_%d" % (idx + 1))),
		"label": String(raw.get("label", "出生区 %d" % (idx + 1))),
		"center": ctr,
		"capacity": cap,
		"points": pts,
	}

## Returns independent FFA spawn points. Never wraps around via modulo!
func get_effective_ffa_anchors() -> Array[Vector2]:
	if not ffa_spawn_points.is_empty():
		return ffa_spawn_points.duplicate()
	if not spawn_zones.is_empty():
		var out: Array[Vector2] = []
		# Interleave points across zones so FFA players stay spread out across the entire map!
		var max_len: int = 0
		for z: Dictionary in spawn_zones:
			var pts_z: Array = z.get("points", [])
			max_len = maxi(max_len, pts_z.size())
		for slot_i in range(max_len):
			for z2: Dictionary in spawn_zones:
				var pts2: Array = z2.get("points", [])
				if slot_i < pts2.size():
					out.append(pts2[slot_i] as Vector2)
		if not out.is_empty():
			return out
	return _get_ffa_anchors()

## Minimum per-zone capacity across all active rotation zones for a given team count.
## Any team exceeding this cap would overflow at least one zone after round rotation!
func get_min_zone_capacity(team_count: int) -> int:
	var zones: Array[Dictionary] = get_effective_team_zones(team_count)
	if zones.is_empty():
		return 0
	var min_c: int = 999999
	for z: Dictionary in zones:
		min_c = mini(min_c, int(z.get("capacity", 0)))
	return min_c if min_c < 999999 else 0

func get_max_zone_capacity(team_count: int) -> int:
	var zones: Array[Dictionary] = get_effective_team_zones(team_count)
	var max_c: int = 0
	for z: Dictionary in zones:
		max_c = maxi(max_c, int(z.get("capacity", 0)))
	return max_c

## Solves a complete, collision-free, round-rotated spawn layout for the ENTIRE roster.
## Returns { "ok": bool, "spawns": Dictionary[actor_id -> {...}], "zone_assignments": Dictionary, "reason": String, "code": StringName }
func solve_spawn_layout(
	config: MatchModeConfig,
	round_id: int,
	arena_geo: ArenaGeometry = null,
	nav_graph: ArenaNavGraph = null,
	reach_mask: PackedByteArray = PackedByteArray()
) -> Dictionary:
	var out: Dictionary = {}
	var zone_assign: Dictionary = {}
	if config == null or config.slots.is_empty():
		return {"ok": false, "spawns": out, "zone_assignments": zone_assign, "reason": "阵容为空", "code": &"empty_roster"}

	var geo: ArenaGeometry = arena_geo
	if geo == null:
		geo = ArenaGeometry.new()
		geo.load_from_map(self)
	var nav: ArenaNavGraph = nav_graph
	var rmask: PackedByteArray = reach_mask
	if nav == null:
		nav = ArenaNavGraph.new()
		nav.build_from_arena(geo, 0.42)
	if rmask.is_empty():
		rmask = nav.compute_reachable_mask(altar_center, geo)

	var min_sp: float = maxf(0.85, min_spawn_spacing)
	var clearance: float = 0.42
	var placed: Array[Dictionary] = [] # { "actor_id", "team_id", "pos" }

	if config.is_ffa:
		var anchors: Array[Vector2] = get_effective_ffa_anchors()
		var n: int = config.slots.size()
		if n > anchors.size():
			return {
				"ok": false,
				"spawns": out,
				"zone_assignments": zone_assign,
				"reason": "自由混战需要 %d 个独立出生点，地图「%s」仅提供 %d 个" % [n, display_name, anchors.size()],
				"code": &"ffa_insufficient_anchors",
			}
		var los_lim_ffa: float = get_effective_los_safe_distance(false)
		var rot: int = (maxi(1, round_id) - 1) % anchors.size()
		var used_anchor_indices: Dictionary = {}
		for i in range(n):
			var slot: MatchModeConfig.ActorSlot = config.slots[i]
			var preferred_idx: int = (i + rot) % anchors.size()
			var cands: Array[Vector2] = []
			if not used_anchor_indices.has(preferred_idx):
				cands.append(anchors[preferred_idx])
			for alt_off in range(1, anchors.size()):
				var alt_idx: int = (preferred_idx + alt_off) % anchors.size()
				if not used_anchor_indices.has(alt_idx):
					cands.append(anchors[alt_idx])
			var chosen_pt: Vector2 = anchors[preferred_idx]
			var chosen_idx: int = preferred_idx
			var found_clean: bool = false
			for ci in range(cands.size()):
				var cand_p: Vector2 = _pick_valid_candidate_near(cands[ci], 0, placed, geo, nav, rmask, clearance, min_sp, los_lim_ffa, true)
				if not is_nan(cand_p.x):
					chosen_pt = cand_p
					found_clean = true
					# Match index
					for a_idx in range(anchors.size()):
						if anchors[a_idx].is_equal_approx(cands[ci]):
							chosen_idx = a_idx
							break
					break
			if not found_clean:
				var fb_anchor: Vector2 = cands[0] if not cands.is_empty() else anchors[preferred_idx]
				chosen_pt = geo.find_nearest_legal_point(fb_anchor, clearance)
				for a_idx2 in range(anchors.size()):
					if anchors[a_idx2].is_equal_approx(fb_anchor):
						chosen_idx = a_idx2
						break
			used_anchor_indices[chosen_idx] = true
			var face_v: Vector2 = (altar_center - chosen_pt).normalized()
			if face_v.length_squared() < 0.001:
				face_v = Vector2(0.0, -1.0)
			out[slot.actor_id] = {
				"pos": chosen_pt,
				"face": face_v,
				"zone_id": StringName("ffa_%d" % (chosen_idx + 1)),
				"zone_label": "混战位 #%d" % (chosen_idx + 1),
				"zone_center": chosen_pt,
			}
			placed.append({"actor_id": slot.actor_id, "team_id": 0, "pos": chosen_pt})
		var audit_ffa: Dictionary = _audit_placed_spawns(placed, true, false, round_id, geo, nav, rmask, min_sp, los_lim_ffa)
		audit_ffa["spawns"] = out
		audit_ffa["zone_assignments"] = zone_assign
		return audit_ffa

	var team_ids: Array[int] = config.get_distinct_team_ids()
	var zones: Array[Dictionary] = get_effective_team_zones(team_ids.size())
	if zones.size() < team_ids.size():
		return {
			"ok": false,
			"spawns": out,
			"zone_assignments": zone_assign,
			"reason": "地图「%s」仅配置 %d 个出生区，无法容纳 %d 个阵营" % [display_name, zones.size(), team_ids.size()],
			"code": &"insufficient_zones",
		}

	var is_two_team: bool = (team_ids.size() <= 2)
	var los_lim: float = get_effective_los_safe_distance(is_two_team)
	var rot_t: int = (maxi(1, round_id) - 1) % zones.size()

	for ti in range(team_ids.size()):
		var tid: int = team_ids[ti]
		var team_slots: Array[MatchModeConfig.ActorSlot] = config.get_slots_in_team(tid)
		var zone: Dictionary = zones[(ti + rot_t) % zones.size()]
		var z_pts: Array[Vector2] = zone["points"]
		var z_cap: int = int(zone["capacity"])
		var z_label: String = String(zone["label"])
		zone_assign[tid] = {
			"zone_id": zone["id"],
			"zone_label": z_label,
			"center": zone["center"],
			"capacity": z_cap,
			"member_count": team_slots.size(),
		}
		if team_slots.size() > z_cap:
			return {
				"ok": false,
				"spawns": out,
				"zone_assignments": zone_assign,
				"reason": "第 %d 回合轮换后，%s（%d 人）超出「%s」席位上限（%d 人）" % [
					round_id, FactionPalette.get_team_display_with_num(tid), team_slots.size(), z_label, z_cap
				],
				"code": &"zone_capacity_exceeded",
			}

		var used_zone_pts: Dictionary = {}
		for si in range(team_slots.size()):
			var slot: MatchModeConfig.ActorSlot = team_slots[si]
			var chosen_pt := Vector2(NAN, NAN)
			# 1. Try explicit authored points inside this zone first
			for pi in range(z_pts.size()):
				var p_idx: int = (si + pi) % z_pts.size()
				if used_zone_pts.has(p_idx):
					continue
				var cand: Vector2 = _pick_valid_candidate_near(z_pts[p_idx], tid, placed, geo, nav, rmask, clearance, min_sp, los_lim, false)
				if not is_nan(cand.x):
					chosen_pt = cand
					used_zone_pts[p_idx] = true
					break
			# 2. If zone declared capacity > explicit points, search deterministic ring offsets around zone center
			if is_nan(chosen_pt.x) and si < z_cap:
				var zc: Vector2 = zone["center"]
				for ring_r: float in [1.2, 2.2, 3.2]:
					for step_a in range(12):
						var ang: float = float(step_a) / 12.0 * TAU + float(si) * 0.37
						var probe: Vector2 = zc + Vector2(cos(ang), sin(ang)) * ring_r
						var cand2: Vector2 = _pick_valid_candidate_near(probe, tid, placed, geo, nav, rmask, clearance, min_sp, los_lim, false)
						if not is_nan(cand2.x):
							chosen_pt = cand2
							break
					if not is_nan(chosen_pt.x):
						break
			if is_nan(chosen_pt.x):
				var fallback_raw: Vector2 = z_pts[si % z_pts.size()] if not z_pts.is_empty() else (zone["center"] as Vector2)
				chosen_pt = geo.find_nearest_legal_point(fallback_raw, clearance)
			var face_v: Vector2 = (altar_center - chosen_pt).normalized()
			if face_v.length_squared() < 0.001:
				face_v = Vector2(0.0, -1.0)
			out[slot.actor_id] = {
				"pos": chosen_pt,
				"face": face_v,
				"zone_id": zone["id"],
				"zone_label": z_label,
				"zone_center": zone["center"],
			}
			placed.append({"actor_id": slot.actor_id, "team_id": tid, "pos": chosen_pt})

	var audit: Dictionary = _audit_placed_spawns(placed, false, is_two_team, round_id, geo, nav, rmask, min_sp, los_lim)
	audit["spawns"] = out
	audit["zone_assignments"] = zone_assign
	return audit

func _pick_valid_candidate_near(
	base_pt: Vector2,
	team_id: int,
	placed: Array[Dictionary],
	geo: ArenaGeometry,
	nav: ArenaNavGraph,
	rmask: PackedByteArray,
	clearance: float,
	min_sp: float,
	los_lim: float,
	is_ffa: bool
) -> Vector2:
	var probes: Array[Vector2] = [base_pt]
	# Small deterministic micro-nudges (0.45m..0.90m) only if base_pt needs subtle obstacle/spacing clearance
	for r_nudge: float in [0.45, 0.85]:
		for k in range(8):
			var a: float = float(k) * PI * 0.25
			probes.append(base_pt + Vector2(cos(a), sin(a)) * r_nudge)
	for p: Vector2 in probes:
		if geo.is_point_inside_solid(p, clearance, true):
			continue
		if not nav.is_point_connected_to_mask(p, rmask, geo):
			continue
		var spacing_ok: bool = true
		var los_ok: bool = true
		for ex: Dictionary in placed:
			var ep: Vector2 = ex["pos"]
			var dist: float = p.distance_to(ep)
			if dist < min_sp:
				spacing_ok = false
				break
			var is_hostile: bool = is_ffa or (int(ex["team_id"]) != team_id)
			if is_hostile and (los_lim <= 0.0 or dist <= los_lim):
				if not geo.is_segment_blocked(p, ep, 0.08):
					los_ok = false
					break
		if spacing_ok and los_ok:
			return p
	return Vector2(NAN, NAN)

func _audit_placed_spawns(
	placed: Array[Dictionary],
	is_ffa: bool,
	_is_two_team: bool,
	round_id: int,
	geo: ArenaGeometry,
	nav: ArenaNavGraph,
	rmask: PackedByteArray,
	min_sp: float,
	los_lim: float
) -> Dictionary:
	for i in range(placed.size()):
		var pi: Vector2 = placed[i]["pos"]
		var aid_i: int = int(placed[i]["actor_id"])
		if geo.is_point_outside_bounds(pi, -0.35):
			return {"ok": false, "code": &"out_of_bounds", "reason": "第 %d 回合席位 #%d 出生点超出地图边界" % [round_id, aid_i]}
		if geo.is_point_in_water(pi, 0.36):
			return {"ok": false, "code": &"in_water", "reason": "第 %d 回合席位 #%d 出生点落入水域" % [round_id, aid_i]}
		if geo.is_point_inside_solid(pi, 0.36, true):
			return {"ok": false, "code": &"in_solid", "reason": "第 %d 回合席位 #%d 出生点与障碍重叠" % [round_id, aid_i]}
		if not nav.is_point_connected_to_mask(pi, rmask, geo):
			return {"ok": false, "code": &"trapped_spawn", "reason": "第 %d 回合席位 #%d 出生区缺乏离开路径（被障碍或水域封死）" % [round_id, aid_i]}
	for i in range(placed.size()):
		var pi: Vector2 = placed[i]["pos"]
		var tid_i: int = int(placed[i]["team_id"])
		var aid_i: int = int(placed[i]["actor_id"])
		for j in range(i + 1, placed.size()):
			var pj: Vector2 = placed[j]["pos"]
			var tid_j: int = int(placed[j]["team_id"])
			var aid_j: int = int(placed[j]["actor_id"])
			var dist: float = pi.distance_to(pj)
			if dist < min_sp - 0.01:
				return {
					"ok": false,
					"code": &"spacing_violation",
					"reason": "第 %d 回合席位 #%d 与 #%d 出生间距过近（%.2fm < %.2fm）" % [round_id, aid_i, aid_j, dist, min_sp],
				}
			var is_hostile: bool = is_ffa or (tid_i != tid_j)
			if is_hostile and (los_lim <= 0.0 or dist <= los_lim):
				if not geo.is_segment_blocked(pi, pj, 0.08):
					var who_a: String = ("#%d" % aid_i) if is_ffa else FactionPalette.get_team_short_with_num(tid_i)
					var who_b: String = ("#%d" % aid_j) if is_ffa else FactionPalette.get_team_short_with_num(tid_j)
					return {
						"ok": false,
						"code": &"enemy_opening_los",
						"reason": "第 %d 回合 %s 与 %s 存在开局敌方直射线（%.1fm 无掩体遮挡）" % [round_id, who_a, who_b, dist],
					}
	return {"ok": true, "code": &"ok", "reason": ""}

## Full-roster authoritative validator shared by Map Selection, Lobby Ready Check, Launch, and Rematch!
## Checks map capacity, mode support, zone capacities, and full spawn safety across ALL rotated rounds.
func validate_roster_for_map(config: MatchModeConfig, arena_geo: ArenaGeometry = null) -> Dictionary:
	if config == null or config.slots.size() < 2:
		return {"ok": false, "code": &"too_few_actors", "reason": "至少需要 2 名参战者", "failed_round": 0}
	if config.slots.size() > max_actors:
		return {
			"ok": false,
			"code": &"exceeds_max_actors",
			"reason": "当前 %d 人超出地图「%s」人数上限（%d 人）" % [config.slots.size(), display_name, max_actors],
			"failed_round": 0,
		}
	if config.is_ffa and not allow_ffa_mode:
		return {"ok": false, "code": &"ffa_disallowed", "reason": "地图「%s」仅支持阵营对抗，未开放自由混战" % display_name, "failed_round": 0}
	if not config.is_ffa and not allow_team_mode:
		return {"ok": false, "code": &"team_disallowed", "reason": "地图「%s」仅支持自由混战，未开放阵营对抗" % display_name, "failed_round": 0}

	var active_tids: Array[int] = config.get_distinct_team_ids()
	if not config.is_ffa:
		if active_tids.size() < 2:
			return {"ok": false, "code": &"need_two_factions", "reason": "需至少 2 个阵营有人（可点「均分」一键修复）", "failed_round": 0}
		if active_tids.size() > max_factions or config.faction_count > max_factions:
			return {
				"ok": false,
				"code": &"exceeds_max_factions",
				"reason": "当前 %d 个阵营超出地图「%s」阵营上限（%d 阵营）" % [maxi(active_tids.size(), config.faction_count), display_name, max_factions],
				"failed_round": 0,
			}

	var geo: ArenaGeometry = arena_geo
	if geo == null:
		geo = ArenaGeometry.new()
		geo.load_from_map(self)
	var nav := ArenaNavGraph.new()
	nav.build_from_arena(geo, 0.42)
	var rmask: PackedByteArray = nav.compute_reachable_mask(altar_center, geo)

	var rot_rounds: int = 2
	if config.is_ffa:
		var anchors: Array[Vector2] = get_effective_ffa_anchors()
		if config.slots.size() > anchors.size():
			return {
				"ok": false,
				"code": &"ffa_insufficient_anchors",
				"reason": "自由混战需要 %d 个独立出生点，地图「%s」仅提供 %d 个" % [config.slots.size(), display_name, anchors.size()],
				"failed_round": 1,
			}
		rot_rounds = maxi(2, mini(anchors.size(), maxi(config.max_rounds, 6)))
	else:
		var zones: Array[Dictionary] = get_effective_team_zones(active_tids.size())
		if zones.size() < active_tids.size():
			return {
				"ok": false,
				"code": &"insufficient_zones",
				"reason": "地图「%s」仅提供 %d 个出生区，无法容纳 %d 个阵营" % [display_name, zones.size(), active_tids.size()],
				"failed_round": 1,
			}
		rot_rounds = maxi(2, zones.size())

	for r in range(1, rot_rounds + 1):
		var solved: Dictionary = solve_spawn_layout(config, r, geo, nav, rmask)
		if not bool(solved.get("ok", false)):
			return {
				"ok": false,
				"code": solved.get("code", &"spawn_invalid"),
				"reason": String(solved.get("reason", "出生区无法容纳当前组合")),
				"failed_round": r,
			}
	return {"ok": true, "code": &"ok", "reason": "", "failed_round": 0}

## Returns Dictionary[actor_id -> { "pos": Vector2, "face": Vector2 }] for any legal roster.
## Uses the exact same full-roster solver validated in the lobby!
func get_multi_spawn_slots(config: MatchModeConfig, round_id: int, arena_geo: ArenaGeometry = null) -> Dictionary:
	var solved: Dictionary = solve_spawn_layout(config, round_id, arena_geo)
	return solved.get("spawns", {})

func _get_two_team_bases() -> Array:
	# Index 0 = Team 1 odd-round base (matches classic spawn_b!), Index 1 = Team 2 odd-round base (spawn_a!)
	# All 5 seats per side sit cleanly behind each arena's primary spawn cover screen!
	match map_id:
		MAP_SHOJI_MANOR:
			return [
				[Vector2(8.2, 8.2), Vector2(6.4, 9.0), Vector2(9.0, 6.4), Vector2(7.6, 6.2), Vector2(6.2, 7.6)],
				[Vector2(-8.2, -8.2), Vector2(-6.4, -9.0), Vector2(-9.0, -6.4), Vector2(-7.6, -6.2), Vector2(-6.2, -7.6)],
			]
		MAP_ABYSS_BRIDGES:
			return [
				[Vector2(12.0, 0.0), Vector2(12.6, -1.25), Vector2(12.6, 1.25), Vector2(11.3, -1.25), Vector2(11.3, 1.25)],
				[Vector2(-12.0, 0.0), Vector2(-12.6, 1.25), Vector2(-12.6, -1.25), Vector2(-11.3, 1.25), Vector2(-11.3, -1.25)],
			]
		MAP_FROZEN_LAKE:
			return [
				[Vector2(0.0, 9.0), Vector2(-1.4, 9.3), Vector2(1.4, 9.3), Vector2(-1.2, 7.7), Vector2(1.2, 7.7)],
				[Vector2(0.0, -9.0), Vector2(1.4, -9.3), Vector2(-1.4, -9.3), Vector2(1.2, -7.7), Vector2(-1.2, -7.7)],
			]
		MAP_GALE_CANYON:
			return [
				[Vector2(11.6, 0.0), Vector2(11.6, 1.35), Vector2(12.6, -0.85), Vector2(12.6, 0.65), Vector2(12.6, 2.0)],
				[Vector2(-11.6, 0.0), Vector2(-11.6, -1.35), Vector2(-12.6, 0.85), Vector2(-12.6, -0.65), Vector2(-12.6, -2.0)],
			]
		_: # crescent_shrine & dojo_courtyard
			return [
				[Vector2(0.0, 9.0), Vector2(-1.45, 9.2), Vector2(1.45, 9.2), Vector2(-1.1, 7.6), Vector2(1.1, 7.6)],
				[Vector2(0.0, -9.0), Vector2(1.45, -9.2), Vector2(-1.45, -9.2), Vector2(1.1, -7.6), Vector2(-1.1, -7.6)],
			]

func _get_three_team_bases() -> Array:
	match map_id:
		MAP_SHOJI_MANOR:
			return [
				[Vector2(8.2, 8.2), Vector2(6.4, 9.0), Vector2(9.0, 6.4), Vector2(7.6, 6.2)],
				[Vector2(-8.2, -8.2), Vector2(-6.4, -9.0), Vector2(-9.0, -6.4), Vector2(-7.6, -6.2)],
				[Vector2(8.2, -8.2), Vector2(6.4, -9.0), Vector2(9.0, -6.4), Vector2(7.6, -6.2)],
			]
		MAP_ABYSS_BRIDGES:
			return [
				[Vector2(12.0, 1.2), Vector2(12.0, -1.2), Vector2(12.2, 4.6), Vector2(12.2, -4.6)],
				[Vector2(-12.0, -1.2), Vector2(-12.0, 1.2), Vector2(-12.2, -4.6), Vector2(-12.2, 4.6)],
				[Vector2(-1.8, -7.1), Vector2(1.8, -7.1), Vector2(0.0, -7.2), Vector2(-3.6, -7.1)],
			]
		MAP_FROZEN_LAKE:
			return [
				[Vector2(-1.3, 9.2), Vector2(1.3, 9.2), Vector2(0.0, 7.9), Vector2(0.0, 10.4)],
				[Vector2(-8.2, -4.4), Vector2(-6.4, -6.4), Vector2(-9.0, -2.0), Vector2(-7.6, -5.8)],
				[Vector2(8.2, -4.4), Vector2(6.4, -6.4), Vector2(9.0, -2.0), Vector2(7.6, -5.8)],
			]
		MAP_GALE_CANYON:
			return [
				[Vector2(11.6, 1.4), Vector2(11.6, -1.0), Vector2(12.4, 4.0), Vector2(12.4, -3.6)],
				[Vector2(-11.6, -1.4), Vector2(-11.6, 1.0), Vector2(-12.4, -4.0), Vector2(-12.4, 3.6)],
				[Vector2(-1.8, -6.8), Vector2(1.8, -6.8), Vector2(0.0, -7.6), Vector2(-3.6, -7.2)],
			]
		_: # crescent_shrine
			return [
				[Vector2(-1.4, 9.2), Vector2(1.4, 9.2), Vector2(0.0, 7.8), Vector2(0.0, 10.4)],
				[Vector2(-8.8, -7.0), Vector2(-6.0, -9.0), Vector2(-9.2, -4.2), Vector2(-7.6, -8.4)],
				[Vector2(8.8, -7.0), Vector2(6.0, -9.0), Vector2(9.2, -4.2), Vector2(7.6, -8.4)],
			]

func _get_four_team_bases() -> Array:
	match map_id:
		MAP_SHOJI_MANOR:
			return [
				[Vector2(8.2, 8.2), Vector2(6.4, 9.0), Vector2(9.0, 6.4)],
				[Vector2(-8.2, -8.2), Vector2(-6.4, -9.0), Vector2(-9.0, -6.4)],
				[Vector2(8.2, -8.2), Vector2(6.4, -9.0), Vector2(9.0, -6.4)],
				[Vector2(-8.2, 8.2), Vector2(-6.4, 9.0), Vector2(-9.0, 6.4)],
			]
		MAP_ABYSS_BRIDGES:
			return [
				[Vector2(12.0, 1.2), Vector2(12.0, -1.2), Vector2(12.2, 5.2)],
				[Vector2(-12.0, -1.2), Vector2(-12.0, 1.2), Vector2(-12.2, -5.2)],
				[Vector2(-1.6, -7.1), Vector2(1.6, -7.1), Vector2(0.0, -7.4)],
				[Vector2(1.6, 7.1), Vector2(-1.6, 7.1), Vector2(0.0, 7.4)],
			]
		MAP_FROZEN_LAKE:
			return [
				[Vector2(-1.4, 9.2), Vector2(1.4, 9.2), Vector2(0.0, 7.8)],
				[Vector2(1.4, -9.2), Vector2(-1.4, -9.2), Vector2(0.0, -7.8)],
				[Vector2(-9.0, -1.5), Vector2(-9.0, 1.5), Vector2(-10.1, 0.0)],
				[Vector2(9.0, 1.5), Vector2(9.0, -1.5), Vector2(10.1, 0.0)],
			]
		MAP_GALE_CANYON:
			return [
				[Vector2(11.4, 1.4), Vector2(11.4, -1.0), Vector2(12.4, 4.2)],
				[Vector2(-11.4, -1.4), Vector2(-11.4, 1.0), Vector2(-12.4, -4.2)],
				[Vector2(-1.6, -6.8), Vector2(1.6, -6.8), Vector2(0.0, -7.8)],
				[Vector2(1.6, 6.8), Vector2(-1.6, 6.8), Vector2(0.0, 7.8)],
			]
		_: # crescent_shrine
			return [
				[Vector2(-1.4, 9.2), Vector2(1.4, 9.2), Vector2(0.0, 7.8)],
				[Vector2(1.4, -9.2), Vector2(-1.4, -9.2), Vector2(0.0, -7.8)],
				[Vector2(-9.2, -1.6), Vector2(-9.2, 1.6), Vector2(-10.4, 0.0)],
				[Vector2(9.2, 1.6), Vector2(9.2, -1.6), Vector2(10.4, 0.0)],
			]

## Procedural radial sector solver fallback when a large map does not specify explicit spawn_zones.
func _get_procedural_n_team_bases(team_count: int) -> Array:
	var n: int = maxi(2, team_count)
	var hs: Vector2 = get_effective_half_size()
	var rx: float = (circle_radius - 2.4) if arena_shape == &"circle" else (hs.x - 2.4)
	var rz: float = (circle_radius - 2.4) if arena_shape == &"circle" else (hs.y - 2.4)
	var out_bases: Array = []
	for ti in range(n):
		var ang: float = PI * 0.5 + float(ti) / float(n) * TAU
		var base_c := Vector2(cos(ang) * rx, sin(ang) * rz)
		var tang := Vector2(-sin(ang), cos(ang))
		var inward := (-base_c).normalized()
		out_bases.append([
			base_c,
			base_c + tang * 1.6,
			base_c - tang * 1.6,
			base_c + inward * 1.4,
		])
	return out_bases

func _get_ffa_anchors() -> Array[Vector2]:
	match map_id:
		MAP_SHOJI_MANOR:
			return [
				Vector2(8.2, 8.2), Vector2(-8.2, -8.2),
				Vector2(-8.2, 8.2), Vector2(8.2, -8.2),
				Vector2(-6.6, 0.0), Vector2(6.6, 0.0),
			]
		MAP_ABYSS_BRIDGES:
			return [
				Vector2(12.0, 0.0), Vector2(-12.0, 0.0),
				Vector2(0.0, -7.1), Vector2(0.0, 7.1),
				Vector2(12.0, -6.2), Vector2(-12.0, 6.2),
			]
		MAP_FROZEN_LAKE:
			return [
				Vector2(0.0, 9.0), Vector2(0.0, -9.0),
				Vector2(-8.4, 4.4), Vector2(8.4, -4.4),
				Vector2(-8.4, -4.4), Vector2(8.4, 4.4),
			]
		MAP_GALE_CANYON:
			return [
				Vector2(11.6, 0.0), Vector2(-11.6, 0.0),
				Vector2(0.0, -6.8), Vector2(0.0, 6.8),
				Vector2(11.4, -5.8), Vector2(-11.4, 5.8),
			]
		MAP_TENSHU_TERRACE:
			return [
				Vector2(-10.5, -8.2), Vector2(10.5, 8.2),
				Vector2(-7.5, -2.2), Vector2(7.5, 2.2),
				Vector2(-10.2, 7.6), Vector2(10.2, -7.6),
			]
		_: # crescent_shrine
			return [
				Vector2(0.0, 9.2), Vector2(0.0, -9.2),
				Vector2(-9.2, 0.0), Vector2(9.2, 0.0),
				Vector2(-8.6, -8.2), Vector2(8.6, 8.2),
			]

## -------------------------------------------------------------------------
## Map #9 (Elevation Showcase): 「天守石阶台 · Tenshu Terrace」
## 28x22m twin-terrace 3D elevation arena with 2.0m reflective moonstone cliffs,
## 4 wide stone stair ramps, central low valley altar, and full 3D shuriken combat!
## -------------------------------------------------------------------------
func populate_tenshu_terrace() -> void:
	map_id = MAP_TENSHU_TERRACE
	display_name = "天守石阶台"
	subtitle = "双台高地 · 立体飞镖"
	tactical_tag = "2m双高台 · 真3D斜射 · 崖壁弹镖 · 飞钩上台"
	theme_id = &"terrace"
	map_category = &"standard"
	sort_order = 55
	is_playable_in_lobby = true
	arena_shape = &"box"
	half_size = Vector2(14.0, 11.0)
	half_extent = 14.0
	circle_radius = 14.0
	wall_thickness = 0.5
	obstacle_height = 2.2
	camera_size = 24.8
	combat_camera_size = 17.8
	outer_walls_reflective = true
	outer_walls_solid_to_projectiles = true
	ice_surface = false
	wind_enabled = false
	max_actors = 6
	max_factions = 4
	allow_team_mode = true
	allow_ffa_mode = true

	spawn_a = Vector2(-10.5, -8.2)
	spawn_b = Vector2(10.5, 8.2)
	altar_center = Vector2.ZERO
	altar_radius = 2.8

	# Two 180-deg symmetric 2.0m stone castle terraces with reflective moonstone cliff walls
	elevated_zones = [
		{
			"id": &"terrace_west",
			"center": Vector2(-7.5, -2.2),
			"size": Vector2(6.8, 7.2),
			"height": 2.0,
			"reflective": true,
			"kind": &"stone_terrace",
		},
		{
			"id": &"terrace_east",
			"center": Vector2(7.5, 2.2),
			"size": Vector2(6.8, 7.2),
			"height": 2.0,
			"reflective": true,
			"kind": &"stone_terrace",
		},
	]

	# Four wide stone stair ramps (2 per terrace: outer spawn ramp + inner valley ramp)
	ramps = [
		{
			"id": &"ramp_west_n",
			"center": Vector2(-7.5, -7.4),
			"size": Vector2(3.0, 3.2),
			"dir": Vector2(0.0, 1.0),
			"low_height": 0.0,
			"high_height": 2.0,
			"kind": &"stone_stairs",
		},
		{
			"id": &"ramp_west_e",
			"center": Vector2(-2.5, 0.0),
			"size": Vector2(3.2, 2.8),
			"dir": Vector2(-1.0, 0.0),
			"low_height": 0.0,
			"high_height": 2.0,
			"kind": &"stone_stairs",
		},
		{
			"id": &"ramp_east_s",
			"center": Vector2(7.5, 7.4),
			"size": Vector2(3.0, 3.2),
			"dir": Vector2(0.0, -1.0),
			"low_height": 0.0,
			"high_height": 2.0,
			"kind": &"stone_stairs",
		},
		{
			"id": &"ramp_east_w",
			"center": Vector2(2.5, 0.0),
			"size": Vector2(3.2, 2.8),
			"dir": Vector2(1.0, 0.0),
			"low_height": 0.0,
			"high_height": 2.0,
			"kind": &"stone_stairs",
		},
	]

	# Symmetric low-valley cover monoliths + terrace corner stone pillars
	obstacles = [
		{"id": &"valley_screen_n", "center": Vector2(2.8, -6.4), "size": Vector2(2.2, 1.0), "reflective": true, "kind": &"reflective_stone"},
		{"id": &"valley_screen_s", "center": Vector2(-2.8, 6.4), "size": Vector2(2.2, 1.0), "reflective": true, "kind": &"reflective_stone"},
		{"id": &"terrace_pillar_w", "center": Vector2(-9.2, -4.0), "size": Vector2(1.2, 1.2), "reflective": false, "kind": &"dark_stone"},
		{"id": &"terrace_pillar_e", "center": Vector2(9.2, 4.0), "size": Vector2(1.2, 1.2), "reflective": false, "kind": &"dark_stone"},
	]
	breakable_walls = []
	wall_segments = []
	water_zones = []
	grip_zones = []

	item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "中庭祭坛"},
		{"pos": Vector2(-7.5, -2.2), "label": "西天守台"},
		{"pos": Vector2(7.5, 2.2), "label": "东天守台"},
		{"pos": Vector2(0.0, -7.8), "label": "北侧低廊"},
		{"pos": Vector2(0.0, 7.8), "label": "南侧低廊"},
	]

	patrol_points = [
		Vector2(0.0, 0.0),
		Vector2(-7.5, -2.2), Vector2(7.5, 2.2),
		Vector2(-7.5, -7.4), Vector2(7.5, 7.4),
		Vector2(-2.5, 0.0), Vector2(2.5, 0.0),
		Vector2(0.0, -7.2), Vector2(0.0, 7.2),
		Vector2(-10.0, 6.2), Vector2(10.0, -6.2),
	]

	sight_occluders = [
		{"id": &"terrace_maple_nw", "center": Vector2(-11.8, 4.8), "size": Vector2(3.0, 3.0), "radius": 1.5, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
		{"id": &"terrace_maple_se", "center": Vector2(11.8, -4.8), "size": Vector2(3.0, 3.0), "radius": 1.5, "shape": &"circle", "kind": &"maple_tree", "mode": &"curtain", "angle": 0.0},
		{"id": &"terrace_grass_sw", "center": Vector2(-6.5, 7.2), "size": Vector2(2.8, 2.8), "radius": 1.4, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
		{"id": &"terrace_grass_ne", "center": Vector2(6.5, -7.2), "size": Vector2(2.8, 2.8), "radius": 1.4, "shape": &"circle", "kind": &"tall_grass", "mode": &"brush", "angle": 0.0},
	]
	ambient_triggers = [
		{"id": &"terrace_chime_w", "center": Vector2(-4.8, 0.0), "radius": 1.2, "kind": &"wind_chime"},
		{"id": &"terrace_chime_e", "center": Vector2(4.8, 0.0), "radius": 1.2, "kind": &"wind_chime"},
	]
