class_name MapFileSerializer
extends RefCounted

## Safe, versioned JSON + GZIP (.sbmap) serializer/deserializer for Shadow Blade custom maps.
## Never deserializes arbitrary Godot Objects or external GDScripts (safe for sharing).

const FORMAT_TAG: String = "shadowblade_map"
const SCHEMA_VERSION: int = 4
const FILE_EXTENSION: String = ".sbmap"

const MIN_HALF_EXTENT: float = 5.0
const MAX_HALF_EXTENT: float = 2048.0

static func save_sbmap(map_def: MapDefinition, file_path: String = "") -> Error:
	if map_def == null or map_def.map_id == &"":
		return ERR_INVALID_PARAMETER
	var target_path: String = file_path
	if target_path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MapDefinition.USER_MAP_DIR))
		target_path = MapDefinition.USER_MAP_DIR.path_join("%s%s" % [String(map_def.map_id), FILE_EXTENSION])
	var parent_dir: String = target_path.get_base_dir()
	if not parent_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parent_dir))

	var payload: Dictionary = map_to_dict(map_def)
	var json_text: String = JSON.stringify(payload, "\t")
	var f := FileAccess.open(target_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(json_text)
	f.close()
	MapDefinition.invalidate_catalog()
	return OK

static func load_sbmap(file_path: String) -> MapDefinition:
	if file_path.is_empty() or not FileAccess.file_exists(file_path):
		return null
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return null
	var raw_text: String = f.get_as_text()
	f.close()
	if raw_text.is_empty():
		return null
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return null
	return dict_to_map(parsed as Dictionary)

static func map_to_dict(m: MapDefinition) -> Dictionary:
	var hs: Vector2 = m.get_effective_half_size()
	var terrain_d: Dictionary = m.terrain.to_dict() if (m.terrain != null and m.terrain.is_valid()) else {"enabled": false}
	return {
		"format": FORMAT_TAG,
		"schema_version": SCHEMA_VERSION,
		"meta": {
			"map_id": String(m.map_id),
			"map_mode": String(m.map_mode),
			"display_name": m.display_name,
			"subtitle": m.subtitle,
			"tactical_tag": m.tactical_tag,
			"theme_id": String(m.theme_id),
			"map_category": String(m.map_category),
			"sort_order": m.sort_order,
			"is_playable_in_lobby": m.is_playable_in_lobby,
			"preview_image_path": m.preview_image_path,
			"max_actors": m.max_actors,
			"max_factions": m.max_factions,
			"allow_team_mode": m.allow_team_mode,
			"allow_ffa_mode": m.allow_ffa_mode,
			"camera_size": m.camera_size,
			"combat_camera_size": m.combat_camera_size,
		},
		"bounds": {
			"arena_shape": String(m.arena_shape),
			"half_size": [hs.x, hs.y],
			"circle_radius": m.circle_radius,
			"wall_thickness": m.wall_thickness,
			"obstacle_height": m.obstacle_height,
			"outer_walls_reflective": m.outer_walls_reflective,
			"outer_walls_solid_to_projectiles": m.outer_walls_solid_to_projectiles,
			"ice_surface": m.ice_surface,
			"wind_enabled": m.wind_enabled,
		},
		"terrain": terrain_d,
		"spawns": {
			"spawn_a": _v2_to_arr(m.spawn_a),
			"spawn_b": _v2_to_arr(m.spawn_b),
			"altar_center": _v2_to_arr(m.altar_center),
			"altar_radius": m.altar_radius,
			"min_spawn_spacing": m.min_spawn_spacing,
			"spawn_los_safe_distance": m.spawn_los_safe_distance,
			"spawn_zones": _serialize_variant_array(m.spawn_zones),
			"ffa_spawn_points": _serialize_v2_array(m.ffa_spawn_points),
			"item_spawn_points": _serialize_variant_array(m.item_spawn_points),
			"patrol_points": _serialize_v2_array(m.patrol_points),
		},
		"geometry": {
			"obstacles": _serialize_variant_array(m.obstacles),
			"breakable_walls": _serialize_variant_array(m.breakable_walls),
			"wall_segments": _serialize_variant_array(m.wall_segments),
			"water_zones": _serialize_variant_array(m.water_zones),
			"elevated_zones": _serialize_variant_array(m.elevated_zones),
			"ramps": _serialize_variant_array(m.ramps),
			"grip_zones": _serialize_variant_array(m.grip_zones),
			"sight_occluders": _serialize_variant_array(m.sight_occluders),
			"ambient_triggers": _serialize_variant_array(m.ambient_triggers),
			"decor_props": _serialize_variant_array(m.decor_props),
		},
		"logic": {
			"trigger_zones": _serialize_variant_array(m.trigger_zones),
			"map_triggers": _serialize_variant_array(m.map_triggers),
			"custom_vars": _serialize_variant(m.custom_vars),
			"map_script": m.map_script,
		},
		"adventure": {
			"config": _serialize_variant(m.adventure_config),
			"entities": _serialize_variant_array(m.rpg_entities),
			"dialogues": _serialize_variant_array(m.rpg_dialogues),
			"quests": _serialize_variant_array(m.rpg_quests),
			"regions": _serialize_variant_array(m.rpg_regions),
			"items": _serialize_variant_array(m.rpg_items),
		},
	}

static func dict_to_map(data: Dictionary) -> MapDefinition:
	if String(data.get("format", "")) != FORMAT_TAG:
		return null
	var ver: int = int(data.get("schema_version", 0))
	if ver < 1 or ver > SCHEMA_VERSION:
		return null

	var m := MapDefinition.new()
	# Clear default shrine population before loading custom layout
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
	m.item_spawn_points.clear()
	m.patrol_points.clear()
	m.spawn_zones.clear()
	m.ffa_spawn_points.clear()
	m.trigger_zones.clear()
	m.map_triggers.clear()
	m.custom_vars.clear()
	m.map_script = ""
	m.map_mode = MapDefinition.MAP_MODE_ARENA
	m.adventure_config.clear()
	m.rpg_entities.clear()
	m.rpg_dialogues.clear()
	m.rpg_quests.clear()
	m.rpg_regions.clear()
	m.rpg_items.clear()

	var meta: Dictionary = data.get("meta", {})
	var raw_id: String = String(meta.get("map_id", "")).strip_edges()
	if raw_id.is_empty():
		return null
	m.map_id = StringName(raw_id)
	var raw_mode: String = String(meta.get("map_mode", "arena")).strip_edges()
	m.map_mode = MapDefinition.MAP_MODE_ADVENTURE if raw_mode == "adventure" else MapDefinition.MAP_MODE_ARENA
	m.display_name = String(meta.get("display_name", raw_id))
	m.subtitle = String(meta.get("subtitle", "自定义秘境"))
	m.tactical_tag = String(meta.get("tactical_tag", "自定义地图"))
	m.theme_id = StringName(String(meta.get("theme_id", "shrine")))
	m.map_category = StringName(String(meta.get("map_category", "custom")))
	m.sort_order = int(meta.get("sort_order", 200))
	m.is_playable_in_lobby = bool(meta.get("is_playable_in_lobby", true))
	m.preview_image_path = String(meta.get("preview_image_path", ""))
	m.max_actors = clampi(int(meta.get("max_actors", 6)), 2, 20)
	m.max_factions = clampi(int(meta.get("max_factions", 4)), 2, 10)
	m.allow_team_mode = bool(meta.get("allow_team_mode", true))
	m.allow_ffa_mode = bool(meta.get("allow_ffa_mode", true))
	m.camera_size = clampf(float(meta.get("camera_size", 22.8)), 12.0, 64.0)
	m.combat_camera_size = clampf(float(meta.get("combat_camera_size", 16.2)), 10.0, 48.0)

	var bounds: Dictionary = data.get("bounds", {})
	var shape_str: String = String(bounds.get("arena_shape", "box"))
	m.arena_shape = &"circle" if shape_str == "circle" else &"box"
	var hs_v: Vector2 = _arr_to_v2(bounds.get("half_size", [12.0, 12.0]), Vector2(12.0, 12.0))
	hs_v.x = clampf(hs_v.x, MIN_HALF_EXTENT, MAX_HALF_EXTENT)
	hs_v.y = clampf(hs_v.y, MIN_HALF_EXTENT, MAX_HALF_EXTENT)
	m.half_size = hs_v
	m.half_extent = maxf(hs_v.x, hs_v.y)
	m.circle_radius = clampf(float(bounds.get("circle_radius", m.half_extent)), MIN_HALF_EXTENT, MAX_HALF_EXTENT)
	m.wall_thickness = clampf(float(bounds.get("wall_thickness", 0.5)), 0.2, 2.0)
	m.obstacle_height = clampf(float(bounds.get("obstacle_height", 2.2)), 0.8, 8.0)
	m.outer_walls_reflective = bool(bounds.get("outer_walls_reflective", true))
	m.outer_walls_solid_to_projectiles = bool(bounds.get("outer_walls_solid_to_projectiles", true))
	m.ice_surface = bool(bounds.get("ice_surface", false))
	m.wind_enabled = bool(bounds.get("wind_enabled", false))

	var terrain_raw: Variant = data.get("terrain", {})
	if terrain_raw is Dictionary and bool((terrain_raw as Dictionary).get("enabled", false)):
		var tf: TerrainHeightfield = TerrainHeightfield.from_dict(terrain_raw as Dictionary)
		m.terrain = tf if tf.is_valid() else null
	else:
		m.terrain = null

	var spawns: Dictionary = data.get("spawns", {})
	m.spawn_a = _arr_to_v2(spawns.get("spawn_a", [0.0, -9.0]), Vector2(0.0, -9.0))
	m.spawn_b = _arr_to_v2(spawns.get("spawn_b", [0.0, 9.0]), Vector2(0.0, 9.0))
	m.altar_center = _arr_to_v2(spawns.get("altar_center", [0.0, 0.0]), Vector2.ZERO)
	m.altar_radius = clampf(float(spawns.get("altar_radius", 3.0)), 1.0, 10.0)
	m.min_spawn_spacing = clampf(float(spawns.get("min_spawn_spacing", 1.05)), 0.8, 4.0)
	m.spawn_los_safe_distance = clampf(float(spawns.get("spawn_los_safe_distance", 0.0)), 0.0, 40.0)
	m.spawn_zones = _deserialize_dict_array(spawns.get("spawn_zones", []))
	m.ffa_spawn_points = _deserialize_v2_array(spawns.get("ffa_spawn_points", []))
	m.item_spawn_points = _deserialize_dict_array(spawns.get("item_spawn_points", []))
	m.patrol_points = _deserialize_v2_array(spawns.get("patrol_points", []))

	var geom: Dictionary = data.get("geometry", {})
	m.obstacles = _deserialize_dict_array(geom.get("obstacles", []))
	m.breakable_walls = _deserialize_dict_array(geom.get("breakable_walls", []))
	m.wall_segments = _deserialize_dict_array(geom.get("wall_segments", []))
	m.water_zones = _deserialize_dict_array(geom.get("water_zones", []))
	m.elevated_zones = _deserialize_dict_array(geom.get("elevated_zones", []))
	m.ramps = _deserialize_dict_array(geom.get("ramps", []))
	m.grip_zones = _deserialize_dict_array(geom.get("grip_zones", []))
	m.sight_occluders = _deserialize_dict_array(geom.get("sight_occluders", []))
	m.ambient_triggers = _deserialize_dict_array(geom.get("ambient_triggers", []))
	m.decor_props = _deserialize_dict_array(geom.get("decor_props", []))

	var logic: Dictionary = data.get("logic", {})
	m.trigger_zones = _deserialize_dict_array(logic.get("trigger_zones", []))
	m.map_triggers = _deserialize_dict_array(logic.get("map_triggers", []))
	var cv: Variant = logic.get("custom_vars", {})
	if cv is Dictionary:
		m.custom_vars = _deserialize_variant(cv) as Dictionary
	m.map_script = String(logic.get("map_script", ""))

	var adv_raw: Variant = data.get("adventure", {})
	if adv_raw is Dictionary:
		var adv: Dictionary = adv_raw as Dictionary
		var cfg_raw: Variant = adv.get("config", {})
		if cfg_raw is Dictionary:
			m.adventure_config = _deserialize_variant(cfg_raw) as Dictionary
		m.rpg_entities = _deserialize_dict_array(adv.get("entities", []))
		m.rpg_dialogues = _deserialize_dict_array(adv.get("dialogues", []))
		m.rpg_quests = _deserialize_dict_array(adv.get("quests", []))
		m.rpg_regions = _deserialize_dict_array(adv.get("regions", []))
		m.rpg_items = _deserialize_dict_array(adv.get("items", []))

	return m

# --- Typed Variant <-> JSON helpers ---

static func _v2_to_arr(v: Vector2) -> Array:
	return [v.x, v.y]

static func _arr_to_v2(val: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if val is Vector2:
		return val as Vector2
	if val is Array and (val as Array).size() >= 2:
		var a: Array = val as Array
		return Vector2(float(a[0]), float(a[1]))
	if val is Dictionary and (val as Dictionary).get("__t", "") == "v2":
		var d: Dictionary = val as Dictionary
		return Vector2(float(d.get("x", fallback.x)), float(d.get("y", fallback.y)))
	return fallback

static func _serialize_v2_array(arr: Array[Vector2]) -> Array:
	var out: Array = []
	for v: Vector2 in arr:
		out.append([v.x, v.y])
	return out

static func _deserialize_v2_array(val: Variant) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if val is Array:
		for item: Variant in val as Array:
			out.append(_arr_to_v2(item, Vector2.ZERO))
	return out

static func _serialize_variant_array(arr: Array) -> Array:
	var out: Array = []
	for item: Variant in arr:
		out.append(_serialize_variant(item))
	return out

static func _serialize_variant(v: Variant) -> Variant:
	match typeof(v):
		TYPE_VECTOR2:
			var v2: Vector2 = v as Vector2
			return {"__t": "v2", "x": v2.x, "y": v2.y}
		TYPE_VECTOR3:
			var v3: Vector3 = v as Vector3
			return {"__t": "v3", "x": v3.x, "y": v3.y, "z": v3.z}
		TYPE_STRING_NAME:
			return {"__t": "sn", "v": String(v as StringName)}
		TYPE_DICTIONARY:
			var src: Dictionary = v as Dictionary
			var dst: Dictionary = {}
			for k: Variant in src.keys():
				dst[String(k)] = _serialize_variant(src[k])
			return dst
		TYPE_ARRAY:
			var a_out: Array = []
			for elem: Variant in v as Array:
				a_out.append(_serialize_variant(elem))
			return a_out
		TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING, TYPE_NIL:
			return v
		_:
			return str(v)

static func _deserialize_variant(v: Variant) -> Variant:
	match typeof(v):
		TYPE_DICTIONARY:
			var d: Dictionary = v as Dictionary
			if d.has("__t"):
				var tag: String = String(d["__t"])
				if tag == "v2":
					return Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
				if tag == "v3":
					return Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
				if tag == "sn":
					return StringName(String(d.get("v", "")))
			var out_d: Dictionary = {}
			for k: Variant in d.keys():
				out_d[String(k)] = _deserialize_variant(d[k])
			return out_d
		TYPE_ARRAY:
			var out_a: Array = []
			for elem: Variant in v as Array:
				out_a.append(_deserialize_variant(elem))
			return out_a
		_:
			return v

static func _deserialize_dict_array(val: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if val is Array:
		for item: Variant in val as Array:
			var dv: Variant = _deserialize_variant(item)
			if dv is Dictionary:
				out.append(dv as Dictionary)
	return out
