class_name ArenaGeometry
extends RefCounted

## Authoritative 2D (XZ plane) collision, continuous sweep, breakable wall, circular boundary,
## water-zone, ice-surface, and deterministic crosswind geometry shared by all gameplay & tests.

class BoxObstacle:
	var id: StringName
	var min_pt: Vector2
	var max_pt: Vector2
	var center: Vector2
	var half_size: Vector2
	var yaw: float = 0.0 # clockwise radians on XZ plane (matches Godot Node3D.rotation.y = -yaw)
	var cos_y: float = 1.0
	var sin_y: float = 0.0
	var is_rotated: bool = false
	var reflective: bool
	var kind: StringName
	var breakable: bool = false
	var broken: bool = false
	var initial_active: bool = true
	var active: bool = true
	var base_y: float = 0.0
	var top_y: float = 2.2

	func _init(
		p_id: StringName,
		p_center: Vector2,
		p_size: Vector2,
		p_reflective: bool,
		p_kind: StringName,
		p_breakable: bool = false,
		p_base_y: float = 0.0,
		p_height: float = 2.2,
		p_active: bool = true,
		p_yaw: float = 0.0
	) -> void:
		id = p_id
		center = p_center
		half_size = p_size * 0.5
		yaw = wrapf(p_yaw, -PI, PI)
		is_rotated = absf(yaw) > 1e-4
		if is_rotated:
			cos_y = cos(yaw)
			sin_y = sin(yaw)
			var ext_x: float = absf(cos_y) * half_size.x + absf(sin_y) * half_size.y
			var ext_y: float = absf(sin_y) * half_size.x + absf(cos_y) * half_size.y
			min_pt = center - Vector2(ext_x, ext_y)
			max_pt = center + Vector2(ext_x, ext_y)
		else:
			cos_y = 1.0
			sin_y = 0.0
			min_pt = center - half_size
			max_pt = center + half_size
		reflective = p_reflective
		kind = p_kind
		breakable = p_breakable
		broken = false
		initial_active = p_active
		active = p_active
		base_y = p_base_y
		top_y = p_base_y + p_height

	func is_blocking() -> bool:
		return active and not broken

	func world_to_local(pt: Vector2) -> Vector2:
		var rel: Vector2 = pt - center
		if not is_rotated:
			return rel
		return Vector2(rel.x * cos_y + rel.y * sin_y, -rel.x * sin_y + rel.y * cos_y)

	func local_to_world(lp: Vector2) -> Vector2:
		if not is_rotated:
			return center + lp
		return center + Vector2(lp.x * cos_y - lp.y * sin_y, lp.x * sin_y + lp.y * cos_y)

	func world_to_local_dir(v: Vector2) -> Vector2:
		if not is_rotated:
			return v
		return Vector2(v.x * cos_y + v.y * sin_y, -v.x * sin_y + v.y * cos_y)

	func local_to_world_dir(v: Vector2) -> Vector2:
		if not is_rotated:
			return v
		return Vector2(v.x * cos_y - v.y * sin_y, v.x * sin_y + v.y * cos_y)

	func contains_point(pt: Vector2, pad: float = 0.0) -> bool:
		if not is_rotated:
			return (
				pt.x >= min_pt.x - pad and pt.x <= max_pt.x + pad
				and pt.y >= min_pt.y - pad and pt.y <= max_pt.y + pad
			)
		var lp: Vector2 = world_to_local(pt)
		return (
			lp.x >= -half_size.x - pad and lp.x <= half_size.x + pad
			and lp.y >= -half_size.y - pad and lp.y <= half_size.y + pad
		)

class ElevatedZone:
	var id: StringName
	var center: Vector2
	var half_size: Vector2
	var min_pt: Vector2
	var max_pt: Vector2
	var yaw: float = 0.0
	var cos_y: float = 1.0
	var sin_y: float = 0.0
	var is_rotated: bool = false
	var height: float = 2.0
	var reflective: bool = true
	var kind: StringName = &"stone_terrace"

	func _init(
		p_id: StringName,
		p_center: Vector2,
		p_size: Vector2,
		p_height: float,
		p_reflective: bool = true,
		p_kind: StringName = &"stone_terrace",
		p_yaw: float = 0.0
	) -> void:
		id = p_id
		center = p_center
		half_size = p_size * 0.5
		yaw = wrapf(p_yaw, -PI, PI)
		is_rotated = absf(yaw) > 1e-4
		if is_rotated:
			cos_y = cos(yaw)
			sin_y = sin(yaw)
			var ext_x: float = absf(cos_y) * half_size.x + absf(sin_y) * half_size.y
			var ext_y: float = absf(sin_y) * half_size.x + absf(cos_y) * half_size.y
			min_pt = center - Vector2(ext_x, ext_y)
			max_pt = center + Vector2(ext_x, ext_y)
		else:
			cos_y = 1.0
			sin_y = 0.0
			min_pt = center - half_size
			max_pt = center + half_size
		height = p_height
		reflective = p_reflective
		kind = p_kind

	func contains_point(pt: Vector2, pad: float = 0.0) -> bool:
		if not is_rotated:
			return (
				pt.x >= min_pt.x - pad and pt.x <= max_pt.x + pad
				and pt.y >= min_pt.y - pad and pt.y <= max_pt.y + pad
			)
		var rel: Vector2 = pt - center
		var lx: float = rel.x * cos_y + rel.y * sin_y
		var ly: float = -rel.x * sin_y + rel.y * cos_y
		return (
			lx >= -half_size.x - pad and lx <= half_size.x + pad
			and ly >= -half_size.y - pad and ly <= half_size.y + pad
		)

class RampZone:
	var id: StringName
	var center: Vector2
	var half_size: Vector2
	var min_pt: Vector2
	var max_pt: Vector2
	var yaw: float = 0.0
	var cos_y: float = 1.0
	var sin_y: float = 0.0
	var is_rotated: bool = false
	var dir: Vector2 = Vector2(0.0, -1.0) # unit direction from low_height -> high_height
	var low_height: float = 0.0
	var high_height: float = 2.0
	var kind: StringName = &"stone_stairs"
	var span_length: float = 3.0

	func _init(
		p_id: StringName,
		p_center: Vector2,
		p_size: Vector2,
		p_dir: Vector2,
		p_low_h: float,
		p_high_h: float,
		p_kind: StringName = &"stone_stairs",
		p_yaw: float = 0.0
	) -> void:
		id = p_id
		center = p_center
		half_size = p_size * 0.5
		yaw = wrapf(p_yaw, -PI, PI)
		is_rotated = absf(yaw) > 1e-4
		if is_rotated:
			cos_y = cos(yaw)
			sin_y = sin(yaw)
			var ext_x: float = absf(cos_y) * half_size.x + absf(sin_y) * half_size.y
			var ext_y: float = absf(sin_y) * half_size.x + absf(cos_y) * half_size.y
			min_pt = center - Vector2(ext_x, ext_y)
			max_pt = center + Vector2(ext_x, ext_y)
		else:
			cos_y = 1.0
			sin_y = 0.0
			min_pt = center - half_size
			max_pt = center + half_size
		dir = p_dir.normalized() if p_dir.length_squared() > 1e-6 else Vector2(0.0, -1.0)
		low_height = p_low_h
		high_height = p_high_h
		kind = p_kind
		if is_rotated:
			var local_dir := Vector2(dir.x * cos_y + dir.y * sin_y, -dir.x * sin_y + dir.y * cos_y)
			span_length = maxf(0.2, absf(local_dir.x) * p_size.x + absf(local_dir.y) * p_size.y)
		else:
			span_length = maxf(0.2, absf(dir.x) * p_size.x + absf(dir.y) * p_size.y)

	func contains_point(pt: Vector2, pad: float = 0.0) -> bool:
		if not is_rotated:
			return (
				pt.x >= min_pt.x - pad and pt.x <= max_pt.x + pad
				and pt.y >= min_pt.y - pad and pt.y <= max_pt.y + pad
			)
		var rel: Vector2 = pt - center
		var lx: float = rel.x * cos_y + rel.y * sin_y
		var ly: float = -rel.x * sin_y + rel.y * cos_y
		return (
			lx >= -half_size.x - pad and lx <= half_size.x + pad
			and ly >= -half_size.y - pad and ly <= half_size.y + pad
		)

	func sample_height(pt: Vector2) -> float:
		var proj: float = (pt - center).dot(dir)
		var t: float = clampf((proj + span_length * 0.5) / span_length, 0.0, 1.0)
		return lerpf(low_height, high_height, t)

## Non-colliding decorative sight occluder (tall grass, flowers, reeds, hanging curtains, dense trees/bamboo).
## NEVER blocks character movement or projectiles; strictly affects fair 60Hz sight & stealth for Player & AI!
class SightOccluder:
	var id: StringName
	var center: Vector2
	var half_size: Vector2
	var min_pt: Vector2
	var max_pt: Vector2
	var radius: float
	var shape: StringName # &"circle" or &"box"
	var kind: StringName  # &"tall_grass" | &"flower_patch" | &"curtain" | &"maple_tree" | &"bamboo_grove" | &"reed_patch"
	var mode: StringName  # &"brush" (stealth hide inside) or &"curtain" (blocks sight rays through)
	var angle: float
	var cos_y: float = 1.0
	var sin_y: float = 0.0
	var is_rotated: bool = false

	func _init(
		p_id: StringName,
		p_center: Vector2,
		p_size: Vector2,
		p_radius: float,
		p_shape: StringName,
		p_kind: StringName,
		p_mode: StringName,
		p_angle: float = 0.0
	) -> void:
		id = p_id
		center = p_center
		shape = p_shape
		kind = p_kind
		mode = p_mode
		angle = wrapf(p_angle, -PI, PI)
		if shape == &"circle":
			radius = maxf(0.4, p_radius)
			half_size = Vector2(radius, radius)
			is_rotated = false
			min_pt = center - half_size
			max_pt = center + half_size
		else:
			half_size = Vector2(maxf(0.15, p_size.x * 0.5), maxf(0.15, p_size.y * 0.5))
			radius = maxf(half_size.x, half_size.y)
			is_rotated = absf(angle) > 1e-4
			if is_rotated:
				cos_y = cos(angle)
				sin_y = sin(angle)
				var ext_x: float = absf(cos_y) * half_size.x + absf(sin_y) * half_size.y
				var ext_y: float = absf(sin_y) * half_size.x + absf(cos_y) * half_size.y
				min_pt = center - Vector2(ext_x, ext_y)
				max_pt = center + Vector2(ext_x, ext_y)
			else:
				min_pt = center - half_size
				max_pt = center + half_size

	func contains_point(pt: Vector2, pad: float = 0.0) -> bool:
		if shape == &"circle":
			var r: float = radius + pad
			return pt.distance_squared_to(center) <= r * r
		if not is_rotated:
			return (
				pt.x >= min_pt.x - pad and pt.x <= max_pt.x + pad
				and pt.y >= min_pt.y - pad and pt.y <= max_pt.y + pad
			)
		var rel: Vector2 = pt - center
		var lx: float = rel.x * cos_y + rel.y * sin_y
		var ly: float = -rel.x * sin_y + rel.y * cos_y
		return (
			lx >= -half_size.x - pad and lx <= half_size.x + pad
			and ly >= -half_size.y - pad and ly <= half_size.y + pad
		)

## Non-colliding atmospheric micro-interaction zone (wind chimes, dry leaf piles, shallow puddles, firefly swarms).
## Slow walking stays silent; sprinting/dodging/projectiles disturb the environment and emit fair sound ripples!
class AmbientTrigger:
	var id: StringName
	var center: Vector2
	var radius: float
	var kind: StringName # &"wind_chime" | &"dry_leaves" | &"shallow_puddle" | &"firefly_swarm"

	func _init(p_id: StringName, p_center: Vector2, p_radius: float, p_kind: StringName) -> void:
		id = p_id
		center = p_center
		radius = maxf(0.45, p_radius)
		kind = p_kind

class TriggerZone:
	var id: StringName
	var center: Vector2
	var half_size: Vector2
	var min_pt: Vector2
	var max_pt: Vector2
	var radius: float
	var shape: StringName # &"box" or &"circle"
	var yaw: float = 0.0
	var cos_y: float = 1.0
	var sin_y: float = 0.0
	var is_rotated: bool = false

	func _init(
		p_id: StringName,
		p_center: Vector2,
		p_size: Vector2 = Vector2(3.0, 3.0),
		p_radius: float = 1.5,
		p_shape: StringName = &"box",
		p_yaw: float = 0.0
	) -> void:
		id = p_id
		center = p_center
		shape = p_shape
		yaw = wrapf(p_yaw, -PI, PI)
		if shape == &"circle":
			radius = maxf(0.25, p_radius)
			half_size = Vector2(radius, radius)
			is_rotated = false
			min_pt = center - half_size
			max_pt = center + half_size
		else:
			half_size = Vector2(maxf(0.2, p_size.x * 0.5), maxf(0.2, p_size.y * 0.5))
			radius = maxf(half_size.x, half_size.y)
			is_rotated = absf(yaw) > 1e-4
			if is_rotated:
				cos_y = cos(yaw)
				sin_y = sin(yaw)
				var ext_x: float = absf(cos_y) * half_size.x + absf(sin_y) * half_size.y
				var ext_y: float = absf(sin_y) * half_size.x + absf(cos_y) * half_size.y
				min_pt = center - Vector2(ext_x, ext_y)
				max_pt = center + Vector2(ext_x, ext_y)
			else:
				min_pt = center - half_size
				max_pt = center + half_size

	func contains_point(pt: Vector2, pad: float = 0.0) -> bool:
		if shape == &"circle":
			var r: float = radius + pad
			return pt.distance_squared_to(center) <= r * r
		if not is_rotated:
			return (
				pt.x >= min_pt.x - pad and pt.x <= max_pt.x + pad
				and pt.y >= min_pt.y - pad and pt.y <= max_pt.y + pad
			)
		var rel: Vector2 = pt - center
		var lx: float = rel.x * cos_y + rel.y * sin_y
		var ly: float = -rel.x * sin_y + rel.y * cos_y
		return (
			lx >= -half_size.x - pad and lx <= half_size.x + pad
			and ly >= -half_size.y - pad and ly <= half_size.y + pad
		)

class SegmentObstacle:
	var id: StringName
	var a: Vector2
	var b: Vector2
	var reflective: bool
	var inward_normal: Vector2 = Vector2.ZERO

	func _init(p_id: StringName, p_a: Vector2, p_b: Vector2, p_reflective: bool, p_inward_normal: Vector2 = Vector2.ZERO) -> void:
		id = p_id
		a = p_a
		b = p_b
		reflective = p_reflective
		inward_normal = p_inward_normal.normalized() if p_inward_normal.length_squared() > 1e-6 else Vector2.ZERO

class SweepHit:
	var hit: bool = false
	var t: float = 2.0
	var point: Vector2 = Vector2.ZERO
	var hit_y: float = 1.0
	var normal: Vector2 = Vector2.ZERO
	var reflective: bool = false
	var breakable: bool = false
	var is_ground_hit: bool = false
	var is_cliff_hit: bool = false
	var obstacle_id: StringName = &""

var map_id: StringName = &"crescent_shrine"
var arena_shape: StringName = &"box" # &"box" or &"circle"
var half_extent: float = 12.0
var half_size: Vector2 = Vector2(12.0, 12.0)
var circle_radius: float = 12.0
var outer_walls_reflective: bool = true
var outer_walls_solid_to_projectiles: bool = true

var boxes: Array[BoxObstacle] = []
var segments: Array[SegmentObstacle] = []
var water_zones: Array[BoxObstacle] = []
var elevated_zones: Array[ElevatedZone] = []
var ramps: Array[RampZone] = []
var sight_occluders: Array[SightOccluder] = []
var ambient_triggers: Array[AmbientTrigger] = []
var trigger_zones: Array[TriggerZone] = []
var terrain: TerrainHeightfield = null
var ice_surface: bool = false
var grip_zones: Array[Dictionary] = []
var wind_enabled: bool = false
var _wind_override_active: bool = false
var _wind_override_dir: Vector2 = Vector2(0.0, 1.0)

const MAX_STEP_HEIGHT: float = 0.65
const ACTOR_CHEST_HEIGHT: float = 1.0
const ACTOR_HITBOX_HEIGHT: float = 1.75
const MELEE_MAX_HEIGHT_DIFF: float = 1.2

var altar_center: Vector2 = Vector2.ZERO
var altar_radius: float = 3.0
var item_spawn_points: Array[Dictionary] = []
var patrol_points: Array[Vector2] = []
var nav_revision: int = 1
var _shared_nav_graphs: Dictionary = {} # int(clearance*100) -> ArenaNavGraph (shared across all AIs on this arena!)

# Deterministic 60Hz Canyon Crosswind Schedule (15s = 900 ticks: 8s calm -> 2s telegraph -> 5s active)
const WIND_CYCLE_TICKS: int = 900
const WIND_CALM_END_TICKS: int = 480
const WIND_TELEGRAPH_END_TICKS: int = 600
const WIND_ACCEL: float = 13.5

func load_from_map(map_def: MapDefinition) -> void:
	map_id = map_def.map_id
	arena_shape = map_def.arena_shape
	half_size = map_def.get_effective_half_size()
	circle_radius = map_def.circle_radius
	half_extent = maxf(half_size.x, half_size.y)
	outer_walls_reflective = map_def.outer_walls_reflective
	outer_walls_solid_to_projectiles = map_def.outer_walls_solid_to_projectiles
	ice_surface = map_def.ice_surface
	wind_enabled = map_def.wind_enabled
	altar_center = map_def.altar_center
	altar_radius = map_def.altar_radius

	boxes.clear()
	segments.clear()
	water_zones.clear()
	elevated_zones.clear()
	ramps.clear()
	sight_occluders.clear()
	ambient_triggers.clear()
	trigger_zones.clear()
	grip_zones.clear()
	item_spawn_points.clear()
	patrol_points.clear()
	_wind_override_active = false
	_wind_override_dir = Vector2(0.0, 1.0)

	# Load continuous sculpted terrain heightfield first so obstacles & ramps snap cleanly!
	if map_def.terrain != null and map_def.terrain.is_valid():
		terrain = map_def.terrain.clone_heightfield()
	else:
		terrain = null

	# Load elevation layers FIRST so obstacle base_y can snap cleanly to terrace top!
	for ez: Dictionary in map_def.elevated_zones:
		elevated_zones.append(ElevatedZone.new(
			ez.get("id", &"terrace"),
			ez.get("center", Vector2.ZERO),
			ez.get("size", Vector2(4.0, 4.0)),
			float(ez.get("height", 2.0)),
			bool(ez.get("reflective", true)),
			ez.get("kind", &"stone_terrace"),
			deg_to_rad(float(ez.get("yaw_deg", 0.0)))
		))

	for rm: Dictionary in map_def.ramps:
		ramps.append(RampZone.new(
			rm.get("id", &"ramp"),
			rm.get("center", Vector2.ZERO),
			rm.get("size", Vector2(3.0, 3.0)),
			rm.get("dir", Vector2(0.0, -1.0)),
			float(rm.get("low_height", 0.0)),
			float(rm.get("high_height", 2.0)),
			rm.get("kind", &"stone_stairs"),
			deg_to_rad(float(rm.get("yaw_deg", 0.0)))
		))

	for obs: Dictionary in map_def.obstacles:
		var oid: StringName = obs.get("id", &"obstacle")
		var c: Vector2 = obs.get("center", Vector2.ZERO)
		var sz: Vector2 = obs.get("size", Vector2.ONE)
		var refl: bool = bool(obs.get("reflective", false))
		var kind: StringName = obs.get("kind", &"box")
		var by: float = float(obs.get("base_y", get_ground_height(c)))
		var bh: float = float(obs.get("height", map_def.obstacle_height))
		var init_act: bool = bool(obs.get("active", true))
		var oyaw: float = deg_to_rad(float(obs.get("yaw_deg", 0.0)))
		boxes.append(BoxObstacle.new(oid, c, sz, refl, kind, false, by, bh, init_act, oyaw))

	for bw: Dictionary in map_def.breakable_walls:
		var bid: StringName = bw.get("id", &"shoji_door")
		var bc: Vector2 = bw.get("center", Vector2.ZERO)
		var bsz: Vector2 = bw.get("size", Vector2(0.36, 3.4))
		var bkind: StringName = bw.get("kind", &"shoji_door")
		var bby: float = float(bw.get("base_y", get_ground_height(bc)))
		var byaw: float = deg_to_rad(float(bw.get("yaw_deg", 0.0)))
		boxes.append(BoxObstacle.new(bid, bc, bsz, false, bkind, true, bby, map_def.obstacle_height, true, byaw))

	for seg: Dictionary in map_def.wall_segments:
		var sid: StringName = seg.get("id", &"segment")
		var sa: Vector2 = seg.get("a", Vector2.ZERO)
		var sb: Vector2 = seg.get("b", Vector2.ZERO)
		var srefl: bool = bool(seg.get("reflective", true))
		var snorm: Vector2 = seg.get("inward_normal", Vector2.ZERO)
		segments.append(SegmentObstacle.new(sid, sa, sb, srefl, snorm))

	for wz: Dictionary in map_def.water_zones:
		var wid: StringName = wz.get("id", &"water")
		var wc: Vector2 = wz.get("center", Vector2.ZERO)
		var wsz: Vector2 = wz.get("size", Vector2.ONE)
		var wkind: StringName = wz.get("kind", &"river_bay")
		var wyaw: float = deg_to_rad(float(wz.get("yaw_deg", 0.0)))
		water_zones.append(BoxObstacle.new(wid, wc, wsz, false, wkind, false, 0.0, 2.2, true, wyaw))

	var occ_list: Array[Dictionary] = map_def.get_effective_sight_occluders()
	for occ: Dictionary in occ_list:
		var oid: StringName = occ.get("id", &"cover")
		var oc: Vector2 = occ.get("center", Vector2.ZERO)
		var osz: Vector2 = occ.get("size", Vector2(2.4, 2.4))
		var orad: float = float(occ.get("radius", 1.5))
		var osh: StringName = occ.get("shape", &"circle")
		var okind: StringName = occ.get("kind", &"tall_grass")
		var omode: StringName = occ.get("mode", &"brush")
		var oang: float = deg_to_rad(float(occ.get("yaw_deg", 0.0))) if occ.has("yaw_deg") else float(occ.get("angle", 0.0))
		sight_occluders.append(SightOccluder.new(oid, oc, osz, orad, osh, okind, omode, oang))

	var amb_list: Array[Dictionary] = map_def.get_effective_ambient_triggers()
	for amb: Dictionary in amb_list:
		ambient_triggers.append(AmbientTrigger.new(
			amb.get("id", &"amb"),
			amb.get("center", Vector2.ZERO),
			float(amb.get("radius", 1.2)),
			amb.get("kind", &"dry_leaves")
		))

	for gz: Dictionary in map_def.grip_zones:
		grip_zones.append({
			"center": gz.get("center", Vector2.ZERO),
			"radius": float(gz.get("radius", 2.4)),
		})

	if map_def.item_spawn_points.is_empty():
		map_def.populate_default_item_anchors()
	for anchor: Dictionary in map_def.item_spawn_points:
		item_spawn_points.append({
			"pos": anchor.get("pos", Vector2.ZERO),
			"label": String(anchor.get("label", "中央祭坛")),
		})

	for pp: Vector2 in map_def.patrol_points:
		patrol_points.append(pp)

	for tz: Dictionary in map_def.trigger_zones:
		trigger_zones.append(TriggerZone.new(
			StringName(String(tz.get("id", "zone"))),
			tz.get("center", Vector2.ZERO),
			tz.get("size", Vector2(3.0, 3.0)),
			float(tz.get("radius", 1.5)),
			StringName(String(tz.get("shape", "box"))),
			deg_to_rad(float(tz.get("yaw_deg", 0.0)))
		))

	nav_revision += 1

func reset_round_state() -> void:
	var changed: bool = false
	for b: BoxObstacle in boxes:
		if b.breakable and b.broken:
			b.broken = false
			changed = true
		if b.active != b.initial_active:
			b.active = b.initial_active
			changed = true
	_wind_override_active = false
	if changed:
		nav_revision += 1

func set_obstacle_active(obstacle_id: StringName, is_active: bool) -> bool:
	for b: BoxObstacle in boxes:
		if b.id == obstacle_id:
			if b.active != is_active:
				b.active = is_active
				nav_revision += 1
			return true
	return false

func is_obstacle_active(obstacle_id: StringName) -> bool:
	for b: BoxObstacle in boxes:
		if b.id == obstacle_id:
			return b.is_blocking()
	return false

func get_trigger_zone(zone_id: StringName) -> TriggerZone:
	for tz: TriggerZone in trigger_zones:
		if tz.id == zone_id:
			return tz
	return null

func set_wind_override(active: bool, dir: Vector2 = Vector2(0.0, 1.0)) -> void:
	_wind_override_active = active
	if dir.length_squared() > 1e-6:
		_wind_override_dir = dir.normalized()

func break_wall(obstacle_id: StringName) -> bool:
	for b: BoxObstacle in boxes:
		if b.id == obstacle_id and b.breakable and not b.broken:
			b.broken = true
			nav_revision += 1
			return true
	return false

func is_wall_broken(obstacle_id: StringName) -> bool:
	for b: BoxObstacle in boxes:
		if b.id == obstacle_id:
			return b.broken
	return false

func get_intact_breakable_count() -> int:
	var c: int = 0
	for b: BoxObstacle in boxes:
		if b.breakable and not b.broken:
			c += 1
	return c

func is_point_on_ice(pt: Vector2) -> bool:
	var on_ice_flag: bool = ice_surface
	if not on_ice_flag and has_terrain():
		if not is_point_on_discrete_deck(pt) and terrain.sample_surface(pt) == TerrainHeightfield.SURFACE_ICE:
			on_ice_flag = true
	if not on_ice_flag:
		return false
	for gz: Dictionary in grip_zones:
		var gc: Vector2 = gz["center"]
		var gr: float = float(gz["radius"])
		if pt.distance_squared_to(gc) <= gr * gr:
			return false
	return true

## Deterministic 60Hz crosswind state for Gale Canyon & triggered wind overrides (zero RNG, 100% fair).
func get_wind_state(active_tick: int) -> Dictionary:
	if _wind_override_active:
		return {"phase": &"active", "dir": _wind_override_dir, "strength": WIND_ACCEL, "time_left": 99.0}
	if not wind_enabled or active_tick <= 0:
		return {"phase": &"calm", "dir": Vector2.ZERO, "strength": 0.0, "time_left": 0.0}
	var cycle_idx: int = active_tick / WIND_CYCLE_TICKS
	var t_in: int = active_tick % WIND_CYCLE_TICKS
	var dir_sign: float = 1.0 if (cycle_idx % 2 == 0) else -1.0 # Alternates South (+Z) / North (-Z)
	var wind_dir := Vector2(0.0, dir_sign)
	if t_in < WIND_CALM_END_TICKS:
		return {"phase": &"calm", "dir": wind_dir, "strength": 0.0, "time_left": CombatTypes.ticks_to_sec(WIND_CALM_END_TICKS - t_in)}
	elif t_in < WIND_TELEGRAPH_END_TICKS:
		return {"phase": &"telegraph", "dir": wind_dir, "strength": 0.0, "time_left": CombatTypes.ticks_to_sec(WIND_TELEGRAPH_END_TICKS - t_in)}
	else:
		return {"phase": &"active", "dir": wind_dir, "strength": WIND_ACCEL, "time_left": CombatTypes.ticks_to_sec(WIND_CYCLE_TICKS - t_in)}

func add_box(id: StringName, center: Vector2, size: Vector2, reflective: bool, kind: StringName = &"box", breakable: bool = false) -> void:
	boxes.append(BoxObstacle.new(id, center, size, reflective, kind, breakable))
	nav_revision += 1

func add_segment(id: StringName, a: Vector2, b: Vector2, reflective: bool, inward_normal: Vector2 = Vector2.ZERO) -> void:
	segments.append(SegmentObstacle.new(id, a, b, reflective, inward_normal))
	nav_revision += 1

func add_water_zone(id: StringName, center: Vector2, size: Vector2, kind: StringName = &"river_bay") -> void:
	water_zones.append(BoxObstacle.new(id, center, size, false, kind, false))
	nav_revision += 1

func add_elevated_zone(id: StringName, center: Vector2, size: Vector2, height: float = 2.0, reflective: bool = true, kind: StringName = &"stone_terrace") -> void:
	elevated_zones.append(ElevatedZone.new(id, center, size, height, reflective, kind))
	nav_revision += 1

func add_ramp(id: StringName, center: Vector2, size: Vector2, dir: Vector2, low_h: float = 0.0, high_h: float = 2.0, kind: StringName = &"stone_stairs") -> void:
	ramps.append(RampZone.new(id, center, size, dir, low_h, high_h, kind))
	nav_revision += 1

func has_terrain() -> bool:
	return terrain != null and terrain.is_valid()

func has_elevation() -> bool:
	return has_terrain() or not elevated_zones.is_empty() or not ramps.is_empty()

func _sample_discrete_elevation(pt: Vector2) -> Vector2:
	# Returns Vector2(found_flag 0/1, height)
	for rm: RampZone in ramps:
		if rm.contains_point(pt, 0.001):
			return Vector2(1.0, rm.sample_height(pt))
	var found: float = 0.0
	var max_h: float = -1e9
	for ez: ElevatedZone in elevated_zones:
		if ez.contains_point(pt, 0.001) and ez.height > max_h:
			max_h = ez.height
			found = 1.0
	return Vector2(found, max_h if found > 0.5 else 0.0)

## True when a discrete bridge/ramp/terrace deck sits at or above the continuous terrain height at pt.
func is_point_on_discrete_deck(pt: Vector2) -> bool:
	if elevated_zones.is_empty() and ramps.is_empty():
		return false
	var d: Vector2 = _sample_discrete_elevation(pt)
	if d.x < 0.5:
		return false
	if not has_terrain():
		return true
	return d.y >= terrain.sample_height(pt) - 0.05

## Authoritative ground height at XZ point pt (fast 0.0 path on flat arenas).
func get_ground_height(pt: Vector2) -> float:
	var has_tf: bool = has_terrain()
	if not has_tf and elevated_zones.is_empty() and ramps.is_empty():
		return 0.0
	var base_h: float = terrain.sample_height(pt) if has_tf else 0.0
	if elevated_zones.is_empty() and ramps.is_empty():
		return base_h
	var disc: Vector2 = _sample_discrete_elevation(pt)
	if disc.x > 0.5:
		return maxf(base_h, disc.y) if has_tf else disc.y
	return base_h

func get_ground_gradient(pt: Vector2) -> Vector2:
	if not has_terrain() or is_point_on_discrete_deck(pt):
		return Vector2.ZERO
	return terrain.sample_gradient(pt)

func get_ground_slope_rad(pt: Vector2) -> float:
	if not has_terrain() or is_point_on_discrete_deck(pt):
		return 0.0
	return terrain.sample_slope_rad(pt)

func is_slope_walkable(pt: Vector2) -> bool:
	if not has_terrain() or is_point_on_discrete_deck(pt):
		return true
	return terrain.is_point_walkable_slope(pt)

## Authoritative terrain walkability check combining slope gradient & terrain water level.
func is_point_walkable_terrain(pt: Vector2, ignore_water: bool = false) -> bool:
	if not has_terrain() or is_point_on_discrete_deck(pt):
		return true
	if not terrain.is_point_walkable_slope(pt):
		return false
	if not ignore_water and terrain.is_point_underwater(pt):
		return false
	return true

func is_point_on_ramp(pt: Vector2, pad: float = 0.0) -> bool:
	for rm: RampZone in ramps:
		if rm.contains_point(pt, pad):
			return true
	return false

## Deterministic 3D raycast against continuous terrain heightfield, elevated platform tops, sloped ramps, and y=0 ground plane.
## Picks the closest positive ray hit (works identically for orthographic & perspective cameras).
func raycast_ground(ray_origin: Vector3, ray_dir: Vector3) -> Dictionary:
	var best_t: float = 1e9
	var best_pos: Vector3 = Vector3.ZERO
	var found: bool = false

	# 1. Base ground plane y = 0 (only when no continuous heightfield replaces it)
	if not has_terrain() and absf(ray_dir.y) > 1e-5:
		var t0: float = -ray_origin.y / ray_dir.y
		if t0 > 0.0:
			best_t = t0
			best_pos = ray_origin + ray_dir * t0
			best_pos.y = 0.0
			found = true

	if not has_elevation():
		return {"hit": found, "pos_3d": best_pos, "pos_2d": Vector2(best_pos.x, best_pos.z), "ground_y": 0.0, "t": best_t}

	# 1b. Continuous terrain heightfield raymarch + 6-step binary refinement
	if has_terrain():
		# Instant O(1) analytic plane hit when terrain has zero sculpted height pages
		if terrain.get_allocated_height_page_count() == 0 and absf(ray_dir.y) > 1e-5:
			var t_flat: float = (terrain.base_height - ray_origin.y) / ray_dir.y
			if t_flat > 0.0 and t_flat < best_t:
				best_t = t_flat
				best_pos = ray_origin + ray_dir * t_flat
				best_pos.y = terrain.base_height
				found = true
		else:
			var t_min_y: float = 0.0
			var t_max_y: float = maxf(240.0, half_extent * 3.0)
			if absf(ray_dir.y) > 1e-5:
				var ta: float = (terrain.max_height + 0.5 - ray_origin.y) / ray_dir.y
				var tb: float = (terrain.min_height - 0.5 - ray_origin.y) / ray_dir.y
				t_min_y = maxf(0.0, minf(ta, tb))
				t_max_y = maxf(t_min_y + 0.5, maxf(ta, tb))
			var march_span: float = maxf(1.0, t_max_y - t_min_y)
			# Cap total march steps to ~256 even at high altitude on 1024m+ worlds
			var step_dist: float = maxf(maxf(0.25, terrain.cell_size * 0.6), march_span / 256.0)
			var prev_t: float = t_min_y
			var prev_p: Vector3 = ray_origin + ray_dir * prev_t
			var prev_diff: float = prev_p.y - terrain.sample_height(Vector2(prev_p.x, prev_p.z))
			var cur_t: float = t_min_y + step_dist
			while cur_t <= t_max_y and cur_t < best_t:
				var cur_p: Vector3 = ray_origin + ray_dir * cur_t
				var cur_diff: float = cur_p.y - terrain.sample_height(Vector2(cur_p.x, cur_p.z))
				if cur_diff <= 0.0 and prev_diff >= 0.0:
					var lo: float = prev_t
					var hi: float = cur_t
					for _bi in range(6):
						var mid: float = 0.5 * (lo + hi)
						var mp: Vector3 = ray_origin + ray_dir * mid
						if mp.y - terrain.sample_height(Vector2(mp.x, mp.z)) <= 0.0:
							hi = mid
						else:
							lo = mid
					var hit_p: Vector3 = ray_origin + ray_dir * hi
					hit_p.y = terrain.sample_height(Vector2(hit_p.x, hit_p.z))
					best_t = hi
					best_pos = hit_p
					found = true
					break
				prev_t = cur_t
				prev_diff = cur_diff
				cur_t += step_dist
			if not found and absf(ray_dir.y) > 1e-5:
				var tf0: float = (terrain.base_height - ray_origin.y) / ray_dir.y
				if tf0 > 0.0:
					best_t = tf0
					best_pos = ray_origin + ray_dir * tf0
					best_pos.y = terrain.sample_height(Vector2(best_pos.x, best_pos.z))
					found = true

	# 2. Elevated terrace top planes (y = ez.height)
	if absf(ray_dir.y) > 1e-5:
		for ez: ElevatedZone in elevated_zones:
			var t_ez: float = (ez.height - ray_origin.y) / ray_dir.y
			if t_ez > 0.0 and t_ez < best_t:
				var hp: Vector3 = ray_origin + ray_dir * t_ez
				if ez.contains_point(Vector2(hp.x, hp.z), 0.02):
					best_t = t_ez
					best_pos = Vector3(hp.x, ez.height, hp.z)
					found = true

	# 3. Sloped ramp planes
	for rm: RampZone in ramps:
		var slope: float = (rm.high_height - rm.low_height) / rm.span_length
		# Plane equation: y - (mid_h + slope * ((x - cx)*dx + (z - cz)*dz)) = 0
		var mid_h: float = 0.5 * (rm.low_height + rm.high_height)
		var n3 := Vector3(-slope * rm.dir.x, 1.0, -slope * rm.dir.y)
		var denom: float = n3.dot(ray_dir)
		if absf(denom) > 1e-5:
			var p_plane := Vector3(rm.center.x, mid_h, rm.center.y)
			var t_rm: float = (p_plane - ray_origin).dot(n3) / denom
			if t_rm > 0.0 and t_rm < best_t:
				var hp_rm: Vector3 = ray_origin + ray_dir * t_rm
				var pt2 := Vector2(hp_rm.x, hp_rm.z)
				if rm.contains_point(pt2, 0.02):
					best_t = t_rm
					best_pos = Vector3(hp_rm.x, rm.sample_height(pt2), hp_rm.z)
					found = true

	return {
		"hit": found,
		"pos_3d": best_pos,
		"pos_2d": Vector2(best_pos.x, best_pos.z),
		"ground_y": best_pos.y if found else 0.0,
		"t": best_t,
	}

func is_point_in_water(pt: Vector2, radius: float = 0.0) -> bool:
	if has_terrain() and not is_point_on_discrete_deck(pt):
		if terrain.is_point_underwater(pt):
			return true
	for w: BoxObstacle in water_zones:
		if _circle_overlaps_box(pt, radius, w):
			return true
	return false

## Fast point-in-solid-wall check (ignores water & outer bounds — used by fog-of-war raymarcher).
func is_point_inside_wall_only(pt: Vector2, pad: float = 0.0) -> bool:
	for b: BoxObstacle in boxes:
		if not b.is_blocking():
			continue
		if b.contains_point(pt, pad):
			return true
	return false

## Returns the first non-colliding SightOccluder overlapping pt (or null).
func get_occluder_at(pt: Vector2, pad: float = 0.0) -> SightOccluder:
	for occ: SightOccluder in sight_occluders:
		if occ.contains_point(pt, pad):
			return occ
	return null

## Returns the ID of the stealth brush (&"brush" mode) containing pt, or &"" if outside all brushes.
func get_brush_id_at(pt: Vector2) -> StringName:
	for occ: SightOccluder in sight_occluders:
		if occ.mode == &"brush" and occ.contains_point(pt, 0.0):
			return occ.id
	return &""

## Returns true if segment a->b passes through any non-colliding decorative sight occluder
## (curtain/tree canopy/bamboo grove, or the dense core of a tall brush between two outside points).
## Strictly skips any occluder that contains observer or target so entities inside can look out cleanly!
func is_segment_sight_blocked_by_occluders(
	a: Vector2,
	b: Vector2,
	ignore_id_a: StringName = &"",
	ignore_id_b: StringName = &""
) -> bool:
	if sight_occluders.is_empty():
		return false
	var ab: Vector2 = b - a
	var ab_sq: float = ab.length_squared()
	if ab_sq <= 1e-6:
		return false
	var seg_min_x: float = minf(a.x, b.x)
	var seg_max_x: float = maxf(a.x, b.x)
	var seg_min_y: float = minf(a.y, b.y)
	var seg_max_y: float = maxf(a.y, b.y)

	for occ: SightOccluder in sight_occluders:
		if occ.id == ignore_id_a or occ.id == ignore_id_b:
			continue
		if seg_max_x < occ.min_pt.x or seg_min_x > occ.max_pt.x or seg_max_y < occ.min_pt.y or seg_min_y > occ.max_pt.y:
			continue
		if occ.shape == &"circle":
			var eff_r: float = occ.radius * (0.92 if occ.mode == &"curtain" else 0.72)
			var t: float = clampf((occ.center - a).dot(ab) / ab_sq, 0.0, 1.0)
			if t <= 0.01 or t >= 0.99:
				continue
			var closest: Vector2 = a + ab * t
			if closest.distance_squared_to(occ.center) < eff_r * eff_r:
				return true
		else:
			var scale_box: float = 1.0 if occ.mode == &"curtain" else 0.75
			var hs: Vector2 = occ.half_size * scale_box
			if occ.is_rotated:
				var rel_a: Vector2 = a - occ.center
				var la := Vector2(rel_a.x * occ.cos_y + rel_a.y * occ.sin_y, -rel_a.x * occ.sin_y + rel_a.y * occ.cos_y)
				var ld := Vector2(ab.x * occ.cos_y + ab.y * occ.sin_y, -ab.x * occ.sin_y + ab.y * occ.cos_y)
				if _segment_intersects_aabb_2d(la, ld, -hs, hs):
					return true
			elif _segment_intersects_aabb_2d(a, ab, occ.center - hs, occ.center + hs):
				return true
	return false

func _segment_intersects_aabb_2d(a: Vector2, d: Vector2, bmin: Vector2, bmax: Vector2) -> bool:
	var tmin: float = 0.0
	var tmax: float = 1.0
	if absf(d.x) < 1e-9:
		if a.x < bmin.x or a.x > bmax.x:
			return false
	else:
		var inv_x: float = 1.0 / d.x
		var tx1: float = (bmin.x - a.x) * inv_x
		var tx2: float = (bmax.x - a.x) * inv_x
		tmin = maxf(tmin, minf(tx1, tx2))
		tmax = minf(tmax, maxf(tx1, tx2))
		if tmax < tmin:
			return false
	if absf(d.y) < 1e-9:
		if a.y < bmin.y or a.y > bmax.y:
			return false
	else:
		var inv_y: float = 1.0 / d.y
		var ty1: float = (bmin.y - a.y) * inv_y
		var ty2: float = (bmax.y - a.y) * inv_y
		tmin = maxf(tmin, minf(ty1, ty2))
		tmax = minf(tmax, maxf(ty1, ty2))
		if tmax < tmin:
			return false
	return tmax >= 0.0 and tmin <= 1.0

func is_point_outside_bounds(pt: Vector2, margin: float = 0.0) -> bool:
	if arena_shape == &"circle":
		var lim_r: float = maxf(0.5, circle_radius + margin)
		return pt.length_squared() > lim_r * lim_r
	var lx: float = half_size.x + margin
	var lz: float = half_size.y + margin
	return pt.x < -lx or pt.x > lx or pt.y < -lz or pt.y > lz

func is_point_inside_solid(pt: Vector2, radius: float = 0.0, include_water: bool = true) -> bool:
	if arena_shape == &"circle":
		var lim_r: float = maxf(0.1, circle_radius - radius)
		if pt.length_squared() > lim_r * lim_r:
			return true
	else:
		var lx: float = half_size.x - radius
		var lz: float = half_size.y - radius
		if pt.x < -lx or pt.x > lx or pt.y < -lz or pt.y > lz:
			return true
	for b: BoxObstacle in boxes:
		if not b.is_blocking():
			continue
		if _circle_overlaps_box(pt, radius, b):
			return true
	for s: SegmentObstacle in segments:
		if s.inward_normal.length_squared() > 0.01:
			if (pt - s.a).dot(s.inward_normal) < radius:
				return true
		elif _dist_point_to_segment_sq(pt, s.a, s.b) < radius * radius:
			return true
	if include_water:
		for w: BoxObstacle in water_zones:
			if _circle_overlaps_box(pt, radius, w):
				return true
	return false

func _clamp_to_bounds(p: Vector2, radius: float) -> Vector2:
	if arena_shape == &"circle":
		var lim_r: float = maxf(0.1, circle_radius - radius)
		var len_sq: float = p.length_squared()
		if len_sq > lim_r * lim_r:
			return p.normalized() * lim_r
		return p
	var lx: float = half_size.x - radius
	var lz: float = half_size.y - radius
	return Vector2(clampf(p.x, -lx, lx), clampf(p.y, -lz, lz))

func _is_elevation_step_valid(prev_p: Vector2, prev_h: float, cand_p: Vector2, radius: float, ignore_water: bool = false) -> bool:
	var ch: float = get_ground_height(cand_p)
	if absf(ch - prev_h) > MAX_STEP_HEIGHT:
		return false
	var has_tf: bool = has_terrain()
	if has_tf:
		if not is_point_walkable_terrain(cand_p, ignore_water):
			# Escape hatch: if already standing on an overly steep slope, allow moving toward a strictly flatter spot
			var prev_slope: float = get_ground_slope_rad(prev_p)
			var cand_slope: float = get_ground_slope_rad(cand_p)
			if not (not is_slope_walkable(prev_p) and cand_slope < prev_slope - 0.015 and (ignore_water or not is_point_in_water(cand_p, 0.0))):
				return false
	var r_e: float = minf(radius * 0.65, 0.26)
	if r_e > 0.02:
		var offsets: Array[Vector2] = [
			Vector2(r_e, 0.0), Vector2(-r_e, 0.0), Vector2(0.0, r_e), Vector2(0.0, -r_e),
		]
		for off: Vector2 in offsets:
			var sp: Vector2 = cand_p + off
			if absf(get_ground_height(sp) - ch) > MAX_STEP_HEIGHT:
				return false
			if has_tf and not is_point_walkable_terrain(sp, ignore_water):
				if is_slope_walkable(prev_p):
					return false
	return true

func move_circle_slide(
	start_pos: Vector2,
	delta: Vector2,
	radius: float,
	other_circles: Array[Dictionary] = [],
	ignore_water: bool = false,
	exclude_actor_id: int = -1,
	ignore_cliffs: bool = false
) -> Vector2:
	var pos: Vector2 = start_pos
	var remaining: Vector2 = delta
	var steps: int = maxi(1, ceili(delta.length() / maxf(radius * 0.4, 0.05)))
	var step_delta: Vector2 = remaining / float(steps)
	var check_elev: bool = has_elevation() and not ignore_cliffs

	for _i in range(steps):
		var prev_p: Vector2 = pos
		var prev_h: float = get_ground_height(prev_p) if check_elev else 0.0
		var next_p: Vector2 = resolve_circle_position(prev_p + step_delta, radius, other_circles, ignore_water, exclude_actor_id)
		if check_elev and not _is_elevation_step_valid(prev_p, prev_h, next_p, radius, ignore_water):
			var slid: bool = false
			# 1. On continuous sloped terrain, try contour-tangent sliding first for smooth hillside strafing!
			if has_terrain():
				var grad: Vector2 = get_ground_gradient(next_p)
				if grad.length_squared() < 1e-6:
					grad = get_ground_gradient(prev_p)
				if grad.length_squared() > 1e-6:
					var tang: Vector2 = Vector2(-grad.y, grad.x).normalized()
					var proj: float = step_delta.dot(tang)
					if absf(proj) > 1e-5:
						var cand_t: Vector2 = resolve_circle_position(prev_p + tang * proj, radius, other_circles, ignore_water, exclude_actor_id)
						if _is_elevation_step_valid(prev_p, prev_h, cand_t, radius, ignore_water):
							next_p = cand_t
							slid = true
			if not slid:
				# 2. Fallback: axis-aligned sliding along cliff edge / ramp guardrail
				var cand_x: Vector2 = resolve_circle_position(Vector2(prev_p.x + step_delta.x, prev_p.y), radius, other_circles, ignore_water, exclude_actor_id)
				var cand_z: Vector2 = resolve_circle_position(Vector2(prev_p.x, prev_p.y + step_delta.y), radius, other_circles, ignore_water, exclude_actor_id)
				var ok_x: bool = _is_elevation_step_valid(prev_p, prev_h, cand_x, radius, ignore_water)
				var ok_z: bool = _is_elevation_step_valid(prev_p, prev_h, cand_z, radius, ignore_water)
				if ok_x and ok_z:
					next_p = cand_x if absf(step_delta.x) >= absf(step_delta.y) else cand_z
				elif ok_x:
					next_p = cand_x
				elif ok_z:
					next_p = cand_z
				else:
					next_p = prev_p
		pos = next_p
	return pos

func resolve_circle_position(
	pos: Vector2,
	radius: float,
	other_circles: Array[Dictionary] = [],
	ignore_water: bool = false,
	exclude_actor_id: int = -1
) -> Vector2:
	var p: Vector2 = pos
	for _iter in range(5):
		p = _clamp_to_bounds(p, radius)
		for b: BoxObstacle in boxes:
			if not b.is_blocking():
				continue
			p = _push_circle_out_of_box(p, radius, b)
		for s: SegmentObstacle in segments:
			if s.inward_normal.length_squared() > 0.01:
				var signed_d: float = (p - s.a).dot(s.inward_normal)
				if signed_d < radius:
					p += s.inward_normal * (radius - signed_d)
			else:
				p = _push_circle_out_of_segment(p, radius, s.a, s.b)
		if not ignore_water:
			for w: BoxObstacle in water_zones:
				p = _push_circle_out_of_box(p, radius, w)
		for other: Dictionary in other_circles:
			if exclude_actor_id >= 0 and int(other.get("id", -1)) == exclude_actor_id:
				continue
			var oc: Vector2 = other["pos"]
			var orad: float = float(other["radius"])
			var min_dist: float = radius + orad
			var diff: Vector2 = p - oc
			var d_sq: float = diff.length_squared()
			if d_sq < min_dist * min_dist:
				if d_sq > 1e-8:
					p = oc + diff.normalized() * min_dist
				else:
					p = oc + Vector2(min_dist, 0.0)
	p = _clamp_to_bounds(p, radius)
	return p

func find_nearest_legal_point(pos: Vector2, radius: float) -> Vector2:
	return resolve_circle_position(pos, radius + 0.02, [], false)

## Continuous swept circle query against all projectile-blocking terrain.
## Water zones do NOT block projectiles; wall-less maps skip outer wall collision.
func sweep_circle_terrain(p0: Vector2, p1: Vector2, radius: float) -> SweepHit:
	var best := SweepHit.new()
	var tie_count: int = 0
	var tie_sum_n: Vector2 = Vector2.ZERO
	var tie_reflective: bool = true
	var tie_breakable: bool = false
	const TIME_TIE_EPS: float = 0.0002

	var d: Vector2 = p1 - p0
	var d_sq: float = d.length_squared()
	var r_sq: float = radius * radius
	var seg_min_x: float = minf(p0.x, p1.x) - radius
	var seg_max_x: float = maxf(p0.x, p1.x) + radius
	var seg_min_y: float = minf(p0.y, p1.y) - radius
	var seg_max_y: float = maxf(p0.y, p1.y) + radius

	# 1. Outer arena boundary walls (skipped for projectiles on wall-less river bridge map!)
	if outer_walls_solid_to_projectiles:
		var outer_refl: bool = outer_walls_reflective
		if arena_shape == &"circle":
			var lim_r: float = maxf(0.1, circle_radius - radius)
			var t_c: float = _sweep_point_leaving_circle_t(p0, d, d_sq, lim_r)
			if t_c <= 1.0:
				var hp_c: Vector2 = p0 + d * t_c
				var n_c: Vector2 = (-hp_c).normalized() if hp_c.length_squared() > 1e-8 else Vector2(0.0, 1.0)
				best.hit = true; best.t = t_c; best.normal = n_c; best.reflective = outer_refl; best.breakable = false; best.obstacle_id = &"wall_circle"
				tie_count = 1; tie_sum_n = n_c; tie_reflective = outer_refl; tie_breakable = false
		else:
			var lim_x: float = half_size.x - radius
			var lim_z: float = half_size.y - radius
			if p0.x < -lim_x or (d.x < -1e-9 and p1.x <= -lim_x):
				var tx: float = 0.0 if p0.x < -lim_x else clampf((-lim_x - p0.x) / d.x, 0.0, 1.0)
				var cn := Vector2(1.0, 0.0)
				if not best.hit or tx < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = tx; best.normal = cn; best.reflective = outer_refl; best.breakable = false; best.obstacle_id = &"wall_west"
					tie_count = 1; tie_sum_n = cn; tie_reflective = outer_refl; tie_breakable = false
				elif absf(tx - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += cn; tie_reflective = tie_reflective and outer_refl

			if p0.x > lim_x or (d.x > 1e-9 and p1.x >= lim_x):
				var tx2: float = 0.0 if p0.x > lim_x else clampf((lim_x - p0.x) / d.x, 0.0, 1.0)
				var cn2 := Vector2(-1.0, 0.0)
				if not best.hit or tx2 < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = tx2; best.normal = cn2; best.reflective = outer_refl; best.breakable = false; best.obstacle_id = &"wall_east"
					tie_count = 1; tie_sum_n = cn2; tie_reflective = outer_refl; tie_breakable = false
				elif absf(tx2 - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += cn2; tie_reflective = tie_reflective and outer_refl

			if p0.y < -lim_z or (d.y < -1e-9 and p1.y <= -lim_z):
				var ty: float = 0.0 if p0.y < -lim_z else clampf((-lim_z - p0.y) / d.y, 0.0, 1.0)
				var cn3 := Vector2(0.0, 1.0)
				if not best.hit or ty < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = ty; best.normal = cn3; best.reflective = outer_refl; best.breakable = false; best.obstacle_id = &"wall_north"
					tie_count = 1; tie_sum_n = cn3; tie_reflective = outer_refl; tie_breakable = false
				elif absf(ty - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += cn3; tie_reflective = tie_reflective and outer_refl

			if p0.y > lim_z or (d.y > 1e-9 and p1.y >= lim_z):
				var ty2: float = 0.0 if p0.y > lim_z else clampf((lim_z - p0.y) / d.y, 0.0, 1.0)
				var cn4 := Vector2(0.0, -1.0)
				if not best.hit or ty2 < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = ty2; best.normal = cn4; best.reflective = outer_refl; best.breakable = false; best.obstacle_id = &"wall_south"
					tie_count = 1; tie_sum_n = cn4; tie_reflective = outer_refl; tie_breakable = false
				elif absf(ty2 - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += cn4; tie_reflective = tie_reflective and outer_refl

	# 2. Interior AABB obstacles (broadphase AABB reject skips 90%+ boxes in 4 float compares!)
	for b: BoxObstacle in boxes:
		if not b.is_blocking():
			continue
		if seg_max_x < b.min_pt.x or seg_min_x > b.max_pt.x or seg_max_y < b.min_pt.y or seg_min_y > b.max_pt.y:
			continue
		var box_t: float = _sweep_circle_box_fast(p0, d, d_sq, radius, r_sq, b)
		if box_t <= 1.0 and (not best.hit or box_t <= best.t + TIME_TIE_EPS):
			var bn: Vector2 = _last_box_hit_normal
			var bn_len: float = bn.length()
			if bn_len >= 1e-6:
				bn /= bn_len
				if not best.hit or box_t < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = box_t; best.normal = bn; best.reflective = b.reflective; best.breakable = b.breakable; best.obstacle_id = b.id
					tie_count = 1; tie_sum_n = bn; tie_reflective = b.reflective; tie_breakable = b.breakable
				elif absf(box_t - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += bn; tie_reflective = tie_reflective and b.reflective; tie_breakable = tie_breakable or b.breakable

	# 3. Diagonal / arbitrary wall segments
	for s: SegmentObstacle in segments:
		if s.inward_normal.length_squared() > 0.01:
			var d0: float = (p0 - s.a).dot(s.inward_normal)
			var t_hp: float = 2.0
			if d0 < radius:
				t_hp = 0.0
			else:
				var denom: float = d.dot(s.inward_normal)
				if denom < -1e-9:
					t_hp = (radius - d0) / denom
			if t_hp >= 0.0 and t_hp <= 1.0:
				var sn: Vector2 = s.inward_normal.normalized()
				if not best.hit or t_hp < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = t_hp; best.normal = sn; best.reflective = s.reflective; best.breakable = false; best.obstacle_id = s.id
					tie_count = 1; tie_sum_n = sn; tie_reflective = s.reflective; tie_breakable = false
				elif absf(t_hp - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += sn; tie_reflective = tie_reflective and s.reflective
		else:
			var seg_hit: Dictionary = _sweep_circle_segment(p0, p1, radius, s.a, s.b)
			if seg_hit["hit"]:
				var st_v: float = float(seg_hit["t"])
				var sn2: Vector2 = (seg_hit["normal"] as Vector2)
				var sn2_len: float = sn2.length()
				if sn2_len >= 1e-6:
					sn2 /= sn2_len
					if not best.hit or st_v < best.t - TIME_TIE_EPS:
						best.hit = true; best.t = st_v; best.normal = sn2; best.reflective = s.reflective; best.breakable = false; best.obstacle_id = s.id
						tie_count = 1; tie_sum_n = sn2; tie_reflective = s.reflective; tie_breakable = false
					elif absf(st_v - best.t) <= TIME_TIE_EPS:
						tie_count += 1; tie_sum_n += sn2; tie_reflective = tie_reflective and s.reflective

	if best.hit:
		if tie_count > 1:
			if tie_sum_n.length_squared() > 1e-6:
				best.normal = tie_sum_n.normalized()
			best.reflective = tie_reflective
			best.breakable = tie_breakable
		best.point = p0 + d * best.t

	return best

## Full 3D continuous swept sphere query against outer walls, height-bounded obstacles,
## elevated cliff faces (supporting reflective moonstone cliff ricochets!), and ground/ramp surface impacts.
func sweep_circle_terrain_3d(p0: Vector2, y0: float, p1: Vector2, y1: float, radius: float) -> SweepHit:
	if not has_elevation() and absf(y0 - ACTOR_CHEST_HEIGHT) < 0.01 and absf(y1 - ACTOR_CHEST_HEIGHT) < 0.01:
		var flat_hit: SweepHit = sweep_circle_terrain(p0, p1, radius)
		flat_hit.hit_y = ACTOR_CHEST_HEIGHT
		return flat_hit

	var best := SweepHit.new()
	var tie_count: int = 0
	var tie_sum_n: Vector2 = Vector2.ZERO
	var tie_reflective: bool = true
	var tie_breakable: bool = false
	const TIME_TIE_EPS: float = 0.0002

	var d: Vector2 = p1 - p0
	var d_sq: float = d.length_squared()
	var r_sq: float = radius * radius
	var seg_min_x: float = minf(p0.x, p1.x) - radius
	var seg_max_x: float = maxf(p0.x, p1.x) + radius
	var seg_min_y: float = minf(p0.y, p1.y) - radius
	var seg_max_y: float = maxf(p0.y, p1.y) + radius

	# 1. Outer arena boundary walls (tall enough to catch elevated shots)
	if outer_walls_solid_to_projectiles:
		var outer_refl: bool = outer_walls_reflective
		if arena_shape == &"circle":
			var lim_r: float = maxf(0.1, circle_radius - radius)
			var t_c: float = _sweep_point_leaving_circle_t(p0, d, d_sq, lim_r)
			if t_c <= 1.0:
				var hp_c: Vector2 = p0 + d * t_c
				var n_c: Vector2 = (-hp_c).normalized() if hp_c.length_squared() > 1e-8 else Vector2(0.0, 1.0)
				best.hit = true; best.t = t_c; best.normal = n_c; best.reflective = outer_refl; best.breakable = false; best.obstacle_id = &"wall_circle"
				tie_count = 1; tie_sum_n = n_c; tie_reflective = outer_refl; tie_breakable = false
		else:
			var lim_x: float = half_size.x - radius
			var lim_z: float = half_size.y - radius
			if p0.x < -lim_x or (d.x < -1e-9 and p1.x <= -lim_x):
				var tx: float = 0.0 if p0.x < -lim_x else clampf((-lim_x - p0.x) / d.x, 0.0, 1.0)
				var cn := Vector2(1.0, 0.0)
				if not best.hit or tx < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = tx; best.normal = cn; best.reflective = outer_refl; best.breakable = false; best.obstacle_id = &"wall_west"
					tie_count = 1; tie_sum_n = cn; tie_reflective = outer_refl; tie_breakable = false
				elif absf(tx - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += cn; tie_reflective = tie_reflective and outer_refl
			if p0.x > lim_x or (d.x > 1e-9 and p1.x >= lim_x):
				var tx2: float = 0.0 if p0.x > lim_x else clampf((lim_x - p0.x) / d.x, 0.0, 1.0)
				var cn2 := Vector2(-1.0, 0.0)
				if not best.hit or tx2 < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = tx2; best.normal = cn2; best.reflective = outer_refl; best.breakable = false; best.obstacle_id = &"wall_east"
					tie_count = 1; tie_sum_n = cn2; tie_reflective = outer_refl; tie_breakable = false
				elif absf(tx2 - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += cn2; tie_reflective = tie_reflective and outer_refl
			if p0.y < -lim_z or (d.y < -1e-9 and p1.y <= -lim_z):
				var ty: float = 0.0 if p0.y < -lim_z else clampf((-lim_z - p0.y) / d.y, 0.0, 1.0)
				var cn3 := Vector2(0.0, 1.0)
				if not best.hit or ty < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = ty; best.normal = cn3; best.reflective = outer_refl; best.breakable = false; best.obstacle_id = &"wall_north"
					tie_count = 1; tie_sum_n = cn3; tie_reflective = outer_refl; tie_breakable = false
				elif absf(ty - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += cn3; tie_reflective = tie_reflective and outer_refl
			if p0.y > lim_z or (d.y > 1e-9 and p1.y >= lim_z):
				var ty2: float = 0.0 if p0.y > lim_z else clampf((lim_z - p0.y) / d.y, 0.0, 1.0)
				var cn4 := Vector2(0.0, -1.0)
				if not best.hit or ty2 < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = ty2; best.normal = cn4; best.reflective = outer_refl; best.breakable = false; best.obstacle_id = &"wall_south"
					tie_count = 1; tie_sum_n = cn4; tie_reflective = outer_refl; tie_breakable = false
				elif absf(ty2 - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += cn4; tie_reflective = tie_reflective and outer_refl

	# 2. Height-bounded interior BoxObstacles (high-ground shots can clear low-ground pillars!)
	for b: BoxObstacle in boxes:
		if not b.is_blocking():
			continue
		if seg_max_x < b.min_pt.x or seg_min_x > b.max_pt.x or seg_max_y < b.min_pt.y or seg_min_y > b.max_pt.y:
			continue
		var box_t: float = _sweep_circle_box_fast(p0, d, d_sq, radius, r_sq, b)
		if box_t <= 1.0 and (not best.hit or box_t <= best.t + TIME_TIE_EPS):
			var y_at: float = lerpf(y0, y1, box_t)
			if y_at > b.top_y + radius or y_at < b.base_y - radius:
				continue
			var bn: Vector2 = _last_box_hit_normal
			var bn_len: float = bn.length()
			if bn_len >= 1e-6:
				bn /= bn_len
				if not best.hit or box_t < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = box_t; best.normal = bn; best.reflective = b.reflective; best.breakable = b.breakable; best.is_cliff_hit = false; best.is_ground_hit = false; best.obstacle_id = b.id
					tie_count = 1; tie_sum_n = bn; tie_reflective = b.reflective; tie_breakable = b.breakable
				elif absf(box_t - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += bn; tie_reflective = tie_reflective and b.reflective; tie_breakable = tie_breakable or b.breakable

	# 3. ElevatedZone vertical cliff walls (blocks shots whose y < terrace height!)
	for ez: ElevatedZone in elevated_zones:
		if seg_max_x < ez.min_pt.x or seg_min_x > ez.max_pt.x or seg_max_y < ez.min_pt.y or seg_min_y > ez.max_pt.y:
			continue
		# Skip if projectile starts strictly above this terrace top AND ends above it
		if y0 >= ez.height + radius and y1 >= ez.height + radius:
			continue
		# Skip if projectile starts inside the elevated terrace itself (it's already on top or leaving!)
		if ez.contains_point(p0, -0.02):
			continue
		var ez_box := BoxObstacle.new(ez.id, ez.center, ez.half_size * 2.0, ez.reflective, ez.kind, false, 0.0, ez.height, true, ez.yaw)
		var ez_t: float = _sweep_circle_box_fast(p0, d, d_sq, radius, r_sq, ez_box)
		if ez_t <= 1.0 and (not best.hit or ez_t <= best.t + TIME_TIE_EPS):
			var y_at_ez: float = lerpf(y0, y1, ez_t)
			if y_at_ez >= ez.height + 0.01:
				continue
			var hit_pt_ez: Vector2 = p0 + d * ez_t
			# If entering via a ramp whose height is already <= y_at_ez, it clears the slope smoothly!
			if is_point_on_ramp(hit_pt_ez, radius + 0.06) and y_at_ez >= get_ground_height(hit_pt_ez) + 0.02:
				continue
			var en: Vector2 = _last_box_hit_normal
			var en_len: float = en.length()
			if en_len >= 1e-6:
				en /= en_len
				if not best.hit or ez_t < best.t - TIME_TIE_EPS:
					best.hit = true; best.t = ez_t; best.normal = en; best.reflective = ez.reflective; best.breakable = false; best.is_cliff_hit = true; best.is_ground_hit = false; best.obstacle_id = ez.id
					tie_count = 1; tie_sum_n = en; tie_reflective = ez.reflective; tie_breakable = false
				elif absf(ez_t - best.t) <= TIME_TIE_EPS:
					tie_count += 1; tie_sum_n += en; tie_reflective = tie_reflective and ez.reflective

	# 4. Ground / Ramp surface impact (e.g. high-to-low descending shot embedding into stone floor!)
	var seg_len: float = sqrt(d_sq)
	var samples: int = maxi(2, ceili(seg_len / 0.25))
	var t_limit: float = best.t if best.hit else 1.0
	var ground_margin: float = 0.08
	for si in range(1, samples + 1):
		var ts: float = (float(si) / float(samples)) * t_limit
		var ps: Vector2 = p0 + d * ts
		var ys: float = lerpf(y0, y1, ts)
		var gh: float = get_ground_height(ps)
		if ys <= gh + ground_margin:
			# Refine exact contact time via 4-step binary search
			var lo: float = (float(si - 1) / float(samples)) * t_limit
			var hi: float = ts
			for _bi in range(4):
				var mid: float = 0.5 * (lo + hi)
				var pm: Vector2 = p0 + d * mid
				if lerpf(y0, y1, mid) <= get_ground_height(pm) + ground_margin:
					hi = mid
				else:
					lo = mid
			if not best.hit or hi < best.t:
				var hit_pt_g: Vector2 = p0 + d * hi
				var hit_steep_cliff: bool = has_terrain() and not is_slope_walkable(hit_pt_g)
				best.hit = true
				best.t = hi
				if hit_steep_cliff:
					var grad_c: Vector2 = terrain.sample_gradient(hit_pt_g)
					var n_horiz: Vector2 = (-grad_c).normalized() if grad_c.length_squared() > 1e-6 else (-d.normalized() if d_sq > 1e-6 else Vector2(0.0, 1.0))
					best.normal = n_horiz
					best.reflective = terrain.cliff_reflective
					best.breakable = false
					best.is_ground_hit = false
					best.is_cliff_hit = true
					best.obstacle_id = &"terrain_cliff"
				else:
					best.normal = Vector2.ZERO
					best.reflective = false
					best.breakable = false
					best.is_ground_hit = true
					best.is_cliff_hit = false
					best.obstacle_id = &"ground_surface"
				tie_count = 1
			break

	if best.hit:
		if tie_count > 1 and not best.is_ground_hit:
			if tie_sum_n.length_squared() > 1e-6:
				best.normal = tie_sum_n.normalized()
			best.reflective = tie_reflective
			best.breakable = tie_breakable
		best.point = p0 + d * best.t
		best.hit_y = lerpf(y0, y1, best.t)

	return best

## 3D Line-of-Sight / projectile-path obstruction test (high-ground sees over cliffs; low-ground blocked by cliffs!).
func is_segment_blocked_3d(a: Vector2, ya: float, b: Vector2, yb: float, radius: float = 0.02) -> bool:
	if not has_elevation():
		return is_segment_blocked(a, b, radius)
	var hit: SweepHit = sweep_circle_terrain_3d(a, ya, b, yb, maxf(radius, 0.005))
	return hit.hit

static func sweep_circle_moving_circle(
	p0: Vector2, p1: Vector2, r_p: float,
	q0: Vector2, q1: Vector2, r_q: float
) -> Dictionary:
	var combined_r: float = r_p + r_q
	var d0: Vector2 = p0 - q0
	var vp: Vector2 = p1 - p0
	var vq: Vector2 = q1 - q0
	var dv: Vector2 = vp - vq

	var c: float = d0.length_squared() - combined_r * combined_r
	if c <= 0.0:
		var n0: Vector2 = d0.normalized() if d0.length_squared() > 1e-8 else (-vp.normalized() if vp.length_squared() > 1e-8 else Vector2(0.0, 1.0))
		return {"hit": true, "t": 0.0, "contact_point": p0, "normal": n0}

	var a: float = dv.length_squared()
	if a <= 1e-10:
		return {"hit": false, "t": 2.0, "contact_point": Vector2.ZERO, "normal": Vector2.ZERO}

	var b: float = 2.0 * d0.dot(dv)
	if b >= 0.0:
		return {"hit": false, "t": 2.0, "contact_point": Vector2.ZERO, "normal": Vector2.ZERO}

	var disc: float = b * b - 4.0 * a * c
	if disc < 0.0:
		return {"hit": false, "t": 2.0, "contact_point": Vector2.ZERO, "normal": Vector2.ZERO}

	var t: float = (-b - sqrt(disc)) / (2.0 * a)
	if t >= 0.0 and t <= 1.0:
		var p_hit: Vector2 = p0 + vp * t
		var q_hit: Vector2 = q0 + vq * t
		var diff: Vector2 = p_hit - q_hit
		var normal: Vector2 = diff.normalized() if diff.length_squared() > 1e-8 else (-vp.normalized() if vp.length_squared() > 1e-8 else Vector2(0.0, 1.0))
		return {"hit": true, "t": t, "contact_point": p_hit, "normal": normal}

	return {"hit": false, "t": 2.0, "contact_point": Vector2.ZERO, "normal": Vector2.ZERO}

## Fast zero-allocation early-out boolean LOS / obstruction test (exits on first blocking obstacle!).
func is_segment_blocked(a: Vector2, b: Vector2, radius: float = 0.001) -> bool:
	if has_elevation():
		return is_segment_blocked_3d(a, get_ground_height(a) + ACTOR_CHEST_HEIGHT, b, get_ground_height(b) + ACTOR_CHEST_HEIGHT, maxf(radius, 0.005))
	var r: float = maxf(radius, 0.0005)
	var d: Vector2 = b - a
	var d_sq: float = d.length_squared()
	var r_sq: float = r * r

	if outer_walls_solid_to_projectiles:
		if arena_shape == &"circle":
			var lim_r: float = maxf(0.1, circle_radius - r)
			if _sweep_point_leaving_circle_t(a, d, d_sq, lim_r) <= 1.0:
				return true
		else:
			var lim_x: float = half_size.x - r
			var lim_z: float = half_size.y - r
			if a.x < -lim_x or a.x > lim_x or a.y < -lim_z or a.y > lim_z:
				return true
			if b.x <= -lim_x or b.x >= lim_x or b.y <= -lim_z or b.y >= lim_z:
				return true

	var seg_min_x: float = minf(a.x, b.x) - r
	var seg_max_x: float = maxf(a.x, b.x) + r
	var seg_min_y: float = minf(a.y, b.y) - r
	var seg_max_y: float = maxf(a.y, b.y) + r
	for box: BoxObstacle in boxes:
		if not box.is_blocking():
			continue
		if seg_max_x < box.min_pt.x or seg_min_x > box.max_pt.x or seg_max_y < box.min_pt.y or seg_min_y > box.max_pt.y:
			continue
		if _does_circle_sweep_hit_box(a, d, d_sq, r, r_sq, box):
			return true

	for s: SegmentObstacle in segments:
		if s.inward_normal.length_squared() > 0.01:
			var d0: float = (a - s.a).dot(s.inward_normal)
			if d0 < r:
				return true
			var denom: float = d.dot(s.inward_normal)
			if denom < -1e-9:
				var t_hp: float = (r - d0) / denom
				if t_hp >= 0.0 and t_hp <= 1.0:
					return true
		else:
			if _sweep_circle_segment(a, b, r, s.a, s.b)["hit"]:
				return true

	return false

## Returns true if the ONLY obstruction blocking segment a->b is a breakable Shoji paper door!
func is_segment_blocked_only_by_breakable(a: Vector2, b: Vector2, radius: float = 0.04) -> bool:
	var res := sweep_circle_terrain(a, b, maxf(radius, 0.0005))
	return res.hit and res.breakable

func is_segment_walk_blocked(a: Vector2, b: Vector2, radius: float = 0.001) -> bool:
	var r: float = maxf(radius, 0.0005)
	if is_point_inside_solid(a, r, true) or is_point_inside_solid(b, r, true):
		return true
	if is_segment_blocked(a, b, r):
		return true
	if not water_zones.is_empty():
		var d: Vector2 = b - a
		var d_sq: float = d.length_squared()
		var r_sq: float = r * r
		var seg_min_x: float = minf(a.x, b.x) - r
		var seg_max_x: float = maxf(a.x, b.x) + r
		var seg_min_y: float = minf(a.y, b.y) - r
		var seg_max_y: float = maxf(a.y, b.y) + r
		for w: BoxObstacle in water_zones:
			if seg_max_x < w.min_pt.x or seg_min_x > w.max_pt.x or seg_max_y < w.min_pt.y or seg_min_y > w.max_pt.y:
				continue
			if _does_circle_sweep_hit_box(a, d, d_sq, r, r_sq, w):
				return true
	if has_elevation():
		var seg_len: float = a.distance_to(b)
		var steps: int = maxi(2, ceili(seg_len / 0.42))
		var prev_h: float = get_ground_height(a)
		var has_tf: bool = has_terrain()
		if has_tf and not is_point_walkable_terrain(a, false):
			return true
		for i in range(1, steps + 1):
			var pt_i: Vector2 = a.lerp(b, float(i) / float(steps))
			var h_i: float = get_ground_height(pt_i)
			if absf(h_i - prev_h) > MAX_STEP_HEIGHT:
				return true
			if has_tf and not is_point_walkable_terrain(pt_i, false):
				return true
			prev_h = h_i
	return false

func check_melee_sector_hit(
	origin: Vector2,
	forward: Vector2,
	melee_range: float,
	arc_deg: float,
	target_pos: Vector2,
	target_radius: float
) -> Dictionary:
	var to_target: Vector2 = target_pos - origin
	var dist: float = to_target.length()
	if dist > melee_range + target_radius + 0.0001:
		return {"hit": false}

	var fwd: Vector2 = forward.normalized()
	var dir_to_target: Vector2 = to_target / dist if dist > 1e-6 else fwd
	if arc_deg < 359.5 and dist > 1e-6:
		var half_rad: float = deg_to_rad(arc_deg * 0.5)
		var cos_half: float = cos(half_rad) - 0.0001
		if fwd.dot(dir_to_target) < cos_half:
			return {"hit": false}

	if is_segment_blocked(origin, target_pos, 0.02):
		return {"hit": false}

	var contact: Vector2 = target_pos - dir_to_target * minf(target_radius, dist * 0.5)
	return {"hit": true, "contact_point": contact, "direction": dir_to_target, "distance": dist}

func check_melee_thrust_hit(
	origin: Vector2,
	forward: Vector2,
	thrust_length: float,
	thrust_width: float,
	target_pos: Vector2,
	target_radius: float
) -> Dictionary:
	var fwd: Vector2 = forward.normalized()
	var right := Vector2(-fwd.y, fwd.x)
	var to_target: Vector2 = target_pos - origin
	var along: float = to_target.dot(fwd)
	if along < -target_radius * 0.5 or along > thrust_length + target_radius + 0.0001:
		return {"hit": false}
	var lateral: float = absf(to_target.dot(right))
	if lateral > thrust_width * 0.5 + target_radius + 0.0001:
		return {"hit": false}

	if is_segment_blocked(origin, target_pos, 0.02):
		return {"hit": false}

	var dist: float = to_target.length()
	var dir_to_target: Vector2 = to_target / dist if dist > 1e-6 else fwd
	var contact: Vector2 = target_pos - dir_to_target * minf(target_radius, dist * 0.5)
	return {"hit": true, "contact_point": contact, "direction": fwd, "distance": dist}

# --- Internal geometry helpers (zero-allocation fast paths) ---

var _last_box_hit_normal: Vector2 = Vector2.ZERO

func _sweep_point_leaving_circle_t(p0: Vector2, d: Vector2, d_sq: float, r: float) -> float:
	var r_sq: float = r * r
	var p0_sq: float = p0.length_squared()
	if p0_sq >= r_sq:
		return 0.0
	if d_sq <= 1e-10:
		return 2.0
	var b: float = 2.0 * p0.dot(d)
	var c: float = p0_sq - r_sq
	var disc: float = b * b - 4.0 * d_sq * c
	if disc < 0.0:
		return 2.0
	var t: float = (-b + sqrt(disc)) / (2.0 * d_sq)
	return t if (t >= 0.0 and t <= 1.0) else 2.0

func _ray_vs_circle_t(p0: Vector2, d: Vector2, d_sq: float, cx: float, cy: float, r_sq: float) -> float:
	var mx: float = p0.x - cx
	var my: float = p0.y - cy
	var c: float = mx * mx + my * my - r_sq
	if c <= 0.0:
		return 0.0
	if d_sq <= 1e-10:
		return 2.0
	var b: float = 2.0 * (mx * d.x + my * d.y)
	if b >= 0.0:
		return 2.0
	var disc: float = b * b - 4.0 * d_sq * c
	if disc < 0.0:
		return 2.0
	var t: float = (-b - sqrt(disc)) / (2.0 * d_sq)
	return t if (t >= 0.0 and t <= 1.0) else 2.0

func _does_circle_sweep_hit_box(p0: Vector2, d: Vector2, d_sq: float, r: float, r_sq: float, b: BoxObstacle) -> bool:
	var q0: Vector2 = p0
	var qd: Vector2 = d
	var min_x: float = b.min_pt.x
	var max_x: float = b.max_pt.x
	var min_y: float = b.min_pt.y
	var max_y: float = b.max_pt.y
	if b.is_rotated:
		q0 = b.world_to_local(p0)
		qd = b.world_to_local_dir(d)
		min_x = -b.half_size.x
		max_x = b.half_size.x
		min_y = -b.half_size.y
		max_y = b.half_size.y
	var cx: float = clampf(q0.x, min_x, max_x)
	var cy: float = clampf(q0.y, min_y, max_y)
	var dx0: float = q0.x - cx
	var dy0: float = q0.y - cy
	if dx0 * dx0 + dy0 * dy0 < r_sq:
		return true
	if qd.x > 1e-9:
		var t_l: float = ((min_x - r) - q0.x) / qd.x
		if t_l >= 0.0 and t_l <= 1.0:
			var y_l: float = q0.y + qd.y * t_l
			if y_l >= min_y and y_l <= max_y:
				return true
	elif qd.x < -1e-9:
		var t_r: float = ((max_x + r) - q0.x) / qd.x
		if t_r >= 0.0 and t_r <= 1.0:
			var y_r: float = q0.y + qd.y * t_r
			if y_r >= min_y and y_r <= max_y:
				return true
	if qd.y > 1e-9:
		var t_t: float = ((min_y - r) - q0.y) / qd.y
		if t_t >= 0.0 and t_t <= 1.0:
			var x_t: float = q0.x + qd.x * t_t
			if x_t >= min_x and x_t <= max_x:
				return true
	elif qd.y < -1e-9:
		var t_b: float = ((max_y + r) - q0.y) / qd.y
		if t_b >= 0.0 and t_b <= 1.0:
			var x_b: float = q0.x + qd.x * t_b
			if x_b >= min_x and x_b <= max_x:
				return true
	if _ray_vs_circle_t(q0, qd, d_sq, min_x, min_y, r_sq) <= 1.0:
		return true
	if _ray_vs_circle_t(q0, qd, d_sq, max_x, min_y, r_sq) <= 1.0:
		return true
	if _ray_vs_circle_t(q0, qd, d_sq, min_x, max_y, r_sq) <= 1.0:
		return true
	if _ray_vs_circle_t(q0, qd, d_sq, max_x, max_y, r_sq) <= 1.0:
		return true
	return false

func _sweep_circle_box_fast(p0: Vector2, d: Vector2, d_sq: float, r: float, r_sq: float, b: BoxObstacle) -> float:
	if _circle_overlaps_box(p0, r, b):
		var pushed: Vector2 = _push_circle_out_of_box(p0, r, b)
		var n0: Vector2 = (pushed - p0).normalized()
		_last_box_hit_normal = n0 if n0.length_squared() >= 1e-6 else Vector2(0.0, 1.0)
		return 0.0

	var q0: Vector2 = p0
	var qd: Vector2 = d
	var min_x: float = b.min_pt.x
	var max_x: float = b.max_pt.x
	var min_y: float = b.min_pt.y
	var max_y: float = b.max_pt.y
	if b.is_rotated:
		q0 = b.world_to_local(p0)
		qd = b.world_to_local_dir(d)
		min_x = -b.half_size.x
		max_x = b.half_size.x
		min_y = -b.half_size.y
		max_y = b.half_size.y

	var best_t: float = 2.0
	var best_n: Vector2 = Vector2.ZERO

	if qd.x > 1e-9:
		var t_l: float = ((min_x - r) - q0.x) / qd.x
		if t_l >= 0.0 and t_l <= 1.0 and t_l < best_t:
			var y_l: float = q0.y + qd.y * t_l
			if y_l >= min_y and y_l <= max_y:
				best_t = t_l; best_n = Vector2(-1.0, 0.0)
	elif qd.x < -1e-9:
		var t_r: float = ((max_x + r) - q0.x) / qd.x
		if t_r >= 0.0 and t_r <= 1.0 and t_r < best_t:
			var y_r: float = q0.y + qd.y * t_r
			if y_r >= min_y and y_r <= max_y:
				best_t = t_r; best_n = Vector2(1.0, 0.0)

	if qd.y > 1e-9:
		var t_t: float = ((min_y - r) - q0.y) / qd.y
		if t_t >= 0.0 and t_t <= 1.0 and t_t < best_t:
			var x_t: float = q0.x + qd.x * t_t
			if x_t >= min_x and x_t <= max_x:
				best_t = t_t; best_n = Vector2(0.0, -1.0)
	elif qd.y < -1e-9:
		var t_b: float = ((max_y + r) - q0.y) / qd.y
		if t_b >= 0.0 and t_b <= 1.0 and t_b < best_t:
			var x_b: float = q0.x + qd.x * t_b
			if x_b >= min_x and x_b <= max_x:
				best_t = t_b; best_n = Vector2(0.0, 1.0)

	var tc0: float = _ray_vs_circle_t(q0, qd, d_sq, min_x, min_y, r_sq)
	if tc0 < best_t:
		best_t = tc0
		best_n = (Vector2(q0.x + qd.x * tc0 - min_x, q0.y + qd.y * tc0 - min_y)).normalized()
	var tc1: float = _ray_vs_circle_t(q0, qd, d_sq, max_x, min_y, r_sq)
	if tc1 < best_t:
		best_t = tc1
		best_n = (Vector2(q0.x + qd.x * tc1 - max_x, q0.y + qd.y * tc1 - min_y)).normalized()
	var tc2: float = _ray_vs_circle_t(q0, qd, d_sq, min_x, max_y, r_sq)
	if tc2 < best_t:
		best_t = tc2
		best_n = (Vector2(q0.x + qd.x * tc2 - min_x, q0.y + qd.y * tc2 - max_y)).normalized()
	var tc3: float = _ray_vs_circle_t(q0, qd, d_sq, max_x, max_y, r_sq)
	if tc3 < best_t:
		best_t = tc3
		best_n = (Vector2(q0.x + qd.x * tc3 - max_x, q0.y + qd.y * tc3 - max_y)).normalized()

	if b.is_rotated and best_t <= 1.0:
		best_n = b.local_to_world_dir(best_n)
	_last_box_hit_normal = best_n
	return best_t

func _sweep_point_leaving_circle(p0: Vector2, d: Vector2, r: float) -> Dictionary:
	var t: float = _sweep_point_leaving_circle_t(p0, d, d.length_squared(), r)
	return {"hit": t <= 1.0, "t": t}

func _circle_overlaps_box(pt: Vector2, radius: float, b: BoxObstacle) -> bool:
	if b.is_rotated:
		var lp: Vector2 = b.world_to_local(pt)
		var l_closest := Vector2(clampf(lp.x, -b.half_size.x, b.half_size.x), clampf(lp.y, -b.half_size.y, b.half_size.y))
		return lp.distance_squared_to(l_closest) < radius * radius
	var closest := Vector2(clampf(pt.x, b.min_pt.x, b.max_pt.x), clampf(pt.y, b.min_pt.y, b.max_pt.y))
	return pt.distance_squared_to(closest) < radius * radius

func _push_circle_out_of_box(pt: Vector2, radius: float, b: BoxObstacle) -> Vector2:
	if b.is_rotated:
		var lp: Vector2 = b.world_to_local(pt)
		var l_closest := Vector2(clampf(lp.x, -b.half_size.x, b.half_size.x), clampf(lp.y, -b.half_size.y, b.half_size.y))
		var l_diff: Vector2 = lp - l_closest
		var l_dsq: float = l_diff.length_squared()
		if l_dsq >= radius * radius:
			return pt
		var pushed_local: Vector2
		if l_dsq > 1e-10:
			pushed_local = l_closest + l_diff.normalized() * radius
		else:
			var ldx_l: float = absf(lp.x + b.half_size.x)
			var ldx_r: float = absf(b.half_size.x - lp.x)
			var ldy_t: float = absf(lp.y + b.half_size.y)
			var ldy_b: float = absf(b.half_size.y - lp.y)
			var lmin: float = minf(minf(ldx_l, ldx_r), minf(ldy_t, ldy_b))
			if lmin == ldx_l:
				pushed_local = Vector2(-b.half_size.x - radius, lp.y)
			elif lmin == ldx_r:
				pushed_local = Vector2(b.half_size.x + radius, lp.y)
			elif lmin == ldy_t:
				pushed_local = Vector2(lp.x, -b.half_size.y - radius)
			else:
				pushed_local = Vector2(lp.x, b.half_size.y + radius)
		return b.local_to_world(pushed_local)
	var closest := Vector2(clampf(pt.x, b.min_pt.x, b.max_pt.x), clampf(pt.y, b.min_pt.y, b.max_pt.y))
	var diff: Vector2 = pt - closest
	var d_sq: float = diff.length_squared()
	if d_sq >= radius * radius:
		return pt
	if d_sq > 1e-10:
		return closest + diff.normalized() * radius
	var dx_left: float = absf(pt.x - b.min_pt.x)
	var dx_right: float = absf(b.max_pt.x - pt.x)
	var dy_top: float = absf(pt.y - b.min_pt.y)
	var dy_bottom: float = absf(b.max_pt.y - pt.y)
	var min_pen: float = minf(minf(dx_left, dx_right), minf(dy_top, dy_bottom))
	if min_pen == dx_left:
		return Vector2(b.min_pt.x - radius, pt.y)
	elif min_pen == dx_right:
		return Vector2(b.max_pt.x + radius, pt.y)
	elif min_pen == dy_top:
		return Vector2(pt.x, b.min_pt.y - radius)
	else:
		return Vector2(pt.x, b.max_pt.y + radius)

func _push_circle_out_of_segment(pt: Vector2, radius: float, a: Vector2, b: Vector2) -> Vector2:
	var ab: Vector2 = b - a
	var ab_sq: float = ab.length_squared()
	var t: float = clampf((pt - a).dot(ab) / ab_sq, 0.0, 1.0) if ab_sq > 1e-10 else 0.0
	var closest: Vector2 = a + ab * t
	var diff: Vector2 = pt - closest
	var d_sq: float = diff.length_squared()
	if d_sq >= radius * radius:
		return pt
	if d_sq > 1e-10:
		return closest + diff.normalized() * radius
	var perp := Vector2(-ab.y, ab.x).normalized()
	return closest + perp * radius

func _dist_point_to_segment_sq(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var ab_sq: float = ab.length_squared()
	if ab_sq <= 1e-10:
		return pt.distance_squared_to(a)
	var t: float = clampf((pt - a).dot(ab) / ab_sq, 0.0, 1.0)
	return pt.distance_squared_to(a + ab * t)

func _sweep_circle_box(p0: Vector2, p1: Vector2, r: float, b: BoxObstacle) -> Dictionary:
	var d: Vector2 = p1 - p0
	var t: float = _sweep_circle_box_fast(p0, d, d.length_squared(), r, r * r, b)
	return {"hit": t <= 1.0, "t": t, "normal": _last_box_hit_normal}

func _sweep_circle_segment(p0: Vector2, p1: Vector2, r: float, a: Vector2, b: Vector2) -> Dictionary:
	if _dist_point_to_segment_sq(p0, a, b) < r * r:
		var pushed: Vector2 = _push_circle_out_of_segment(p0, r, a, b)
		return {"hit": true, "t": 0.0, "normal": (pushed - p0).normalized()}

	var d: Vector2 = p1 - p0
	var ab: Vector2 = b - a
	var seg_len: float = ab.length()
	if seg_len <= 1e-8:
		var ch0: Dictionary = _ray_vs_circle(p0, d, a, r)
		if ch0["hit"]:
			var hp: Vector2 = p0 + d * float(ch0["t"])
			return {"hit": true, "t": float(ch0["t"]), "normal": (hp - a).normalized()}
		return {"hit": false, "t": 2.0, "normal": Vector2.ZERO}

	var tangent: Vector2 = ab / seg_len
	var n_pos := Vector2(-tangent.y, tangent.x)
	var best_t: float = 2.0
	var best_n: Vector2 = Vector2.ZERO
	var found: bool = false

	for side_n: Vector2 in [n_pos, -n_pos]:
		var denom: float = d.dot(side_n)
		if denom < -1e-9:
			var dist0: float = (p0 - a).dot(side_n)
			var t_hit: float = (r - dist0) / denom
			if t_hit >= 0.0 and t_hit <= 1.0 and t_hit < best_t:
				var hit_pt: Vector2 = p0 + d * t_hit
				var proj: float = (hit_pt - a).dot(tangent)
				if proj >= 0.0 and proj <= seg_len:
					best_t = t_hit
					best_n = side_n
					found = true

	for ep: Vector2 in [a, b]:
		var ch: Dictionary = _ray_vs_circle(p0, d, ep, r)
		if ch["hit"] and float(ch["t"]) < best_t:
			best_t = float(ch["t"])
			var hp2: Vector2 = p0 + d * best_t
			best_n = (hp2 - ep).normalized()
			found = true

	return {"hit": found, "t": best_t, "normal": best_n}

func _ray_vs_circle(p0: Vector2, d: Vector2, center: Vector2, r: float) -> Dictionary:
	var m: Vector2 = p0 - center
	var c: float = m.length_squared() - r * r
	if c <= 0.0:
		return {"hit": true, "t": 0.0}
	var a: float = d.length_squared()
	if a <= 1e-10:
		return {"hit": false, "t": 2.0}
	var b: float = 2.0 * m.dot(d)
	if b >= 0.0:
		return {"hit": false, "t": 2.0}
	var disc: float = b * b - 4.0 * a * c
	if disc < 0.0:
		return {"hit": false, "t": 2.0}
	var t: float = (-b - sqrt(disc)) / (2.0 * a)
	if t >= 0.0 and t <= 1.0:
		return {"hit": true, "t": t}
	return {"hit": false, "t": 2.0}
