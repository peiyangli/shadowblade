class_name ArenaNavGraph
extends RefCounted

## Lightweight 2D grid A* navigation built directly from ArenaGeometry.
## Supports rectangular & circular arenas, water avoidance, and automatic live rebuild
## whenever breakable walls (e.g. Shoji doors) open or reset!

const CELL_SIZE: float = 1.0
const MAX_GRID_DIM: int = 96
var cell_size: float = CELL_SIZE
var grid_min_x: float = -11.5
var grid_min_z: float = -11.5
var grid_dim_x: int = 24
var grid_dim_z: int = 24
var walkable: PackedByteArray = PackedByteArray()
var patrol_points: Array[Vector2] = [Vector2.ZERO]
var _cached_clearance: float = 0.45
var _cached_nav_revision: int = -1
var _astar: AStarGrid2D = AStarGrid2D.new()
var _astar_elev: AStar2D = AStar2D.new()
var _use_elev_graph: bool = false
var _cell_heights: PackedFloat32Array = PackedFloat32Array()

## Returns a single ArenaNavGraph shared across all AIControllers operating on the same ArenaGeometry.
static func get_shared_for_arena(arena: ArenaGeometry, clearance: float = 0.48) -> ArenaNavGraph:
	if arena == null:
		return ArenaNavGraph.new()
	var key: int = int(roundf(clearance * 100.0))
	if arena._shared_nav_graphs.has(key):
		var cached: ArenaNavGraph = arena._shared_nav_graphs[key] as ArenaNavGraph
		if cached != null:
			cached.ensure_up_to_date(arena)
			return cached
	var nav := ArenaNavGraph.new()
	nav.build_from_arena(arena, clearance)
	arena._shared_nav_graphs[key] = nav
	return nav

func build_from_arena(arena: ArenaGeometry, clearance: float = 0.45) -> void:
	_cached_clearance = clearance
	_cached_nav_revision = arena.nav_revision
	var hs: Vector2 = arena.half_size
	var span_x: float = maxf(4.0, hs.x * 2.0)
	var span_z: float = maxf(4.0, hs.y * 2.0)
	# Keep 1.0m precision for all standard arenas (<= 96m); adaptively scale cell_size for 1024m+ worlds
	# so grid stays <= 96x96 (< 15ms build time instead of 1M+ cells freezing the main thread).
	cell_size = maxf(CELL_SIZE, ceilf(maxf(span_x, span_z) / float(MAX_GRID_DIM)))
	grid_min_x = -hs.x + cell_size * 0.5
	grid_min_z = -hs.y + cell_size * 0.5
	grid_dim_x = maxi(4, int(roundf(span_x / cell_size)))
	grid_dim_z = maxi(4, int(roundf(span_z / cell_size)))
	walkable.resize(grid_dim_x * grid_dim_z)
	var has_tf: bool = arena.has_terrain()
	var has_active_relief: bool = (not arena.elevated_zones.is_empty()) or (not arena.ramps.is_empty()) or (has_tf and arena.terrain.get_allocated_height_page_count() > 0)
	_use_elev_graph = arena.has_elevation() and has_active_relief
	_cell_heights.resize(grid_dim_x * grid_dim_z)

	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(0, 0, grid_dim_x, grid_dim_z)
	_astar.cell_size = Vector2(cell_size, cell_size)
	_astar.offset = Vector2(grid_min_x, grid_min_z)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.update()

	if _use_elev_graph:
		_astar_elev = AStar2D.new()

	for gz in range(grid_dim_z):
		for gx in range(grid_dim_x):
			var c := Vector2i(gx, gz)
			var wp: Vector2 = cell_to_world(c)
			var idx: int = gz * grid_dim_x + gx
			var blocked: bool = arena.is_point_inside_solid(wp, clearance, true)
			if not blocked and has_tf:
				if not arena.is_point_walkable_terrain(wp, false):
					blocked = true
			var h_c: float = arena.get_ground_height(wp) if _use_elev_graph else 0.0
			_cell_heights[idx] = h_c
			walkable[idx] = 0 if blocked else 1
			if blocked:
				_astar.set_point_solid(c, true)
			elif _use_elev_graph:
				_astar_elev.add_point(idx, wp)

	if _use_elev_graph:
		var dirs_e: Array[Vector2i] = [
			Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1),
		]
		var max_tan: float = tan(arena.terrain.get_max_walkable_slope_rad()) if has_tf else 1e6
		for gz in range(grid_dim_z):
			for gx in range(grid_dim_x):
				var idx_a: int = gz * grid_dim_x + gx
				if walkable[idx_a] == 0:
					continue
				var ha: float = _cell_heights[idx_a]
				var wa: Vector2 = cell_to_world(Vector2i(gx, gz))
				for d: Vector2i in dirs_e:
					var nx: int = gx + d.x
					var nz: int = gz + d.y
					if nx < 0 or nx >= grid_dim_x or nz < 0 or nz >= grid_dim_z:
						continue
					var idx_b: int = nz * grid_dim_x + nx
					if walkable[idx_b] == 0:
						continue
					var hb: float = _cell_heights[idx_b]
					if absf(ha - hb) > ArenaGeometry.MAX_STEP_HEIGHT:
						continue
					if has_tf:
						var wb: Vector2 = cell_to_world(Vector2i(nx, nz))
						var mid_w: Vector2 = (wa + wb) * 0.5
						if not arena.is_point_walkable_terrain(mid_w, false):
							continue
						var step_dist: float = cell_size * (1.41421356 if (d.x != 0 and d.y != 0) else 1.0)
						if not arena.is_point_on_discrete_deck(mid_w) and (absf(hb - ha) / step_dist) > max_tan + 0.05:
							continue
					if d.x != 0 and d.y != 0:
						var idx_c1: int = gz * grid_dim_x + nx
						var idx_c2: int = nz * grid_dim_x + gx
						if walkable[idx_c1] == 0 or walkable[idx_c2] == 0:
							continue
						if absf(_cell_heights[idx_c1] - ha) > ArenaGeometry.MAX_STEP_HEIGHT or absf(_cell_heights[idx_c2] - ha) > ArenaGeometry.MAX_STEP_HEIGHT:
							continue
					_astar_elev.connect_points(idx_a, idx_b, true)

	var raw_patrols: Array[Vector2] = arena.patrol_points if not arena.patrol_points.is_empty() else [
		Vector2(0.0, 0.0),
		Vector2(-8.5, 0.0), Vector2(8.5, 0.0),
		Vector2(-8.0, -7.0), Vector2(8.0, -7.0),
		Vector2(-8.0, 7.0), Vector2(8.0, 7.0),
		Vector2(0.0, -2.5), Vector2(0.0, 2.5),
	]
	patrol_points.clear()
	for pp: Vector2 in raw_patrols:
		var legal_c: Vector2i = find_nearest_walkable_cell(world_to_cell(pp))
		var legal_w: Vector2 = cell_to_world(legal_c) if arena.is_point_inside_solid(pp, clearance, true) else pp
		patrol_points.append(legal_w)
	if patrol_points.is_empty():
		patrol_points.append(Vector2.ZERO)

func ensure_up_to_date(arena: ArenaGeometry) -> void:
	if arena.nav_revision != _cached_nav_revision:
		build_from_arena(arena, _cached_clearance)

func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(grid_min_x + float(cell.x) * cell_size, grid_min_z + float(cell.y) * cell_size)

func world_to_cell(wp: Vector2) -> Vector2i:
	var gx: int = clampi(int(roundf((wp.x - grid_min_x) / cell_size)), 0, grid_dim_x - 1)
	var gz: int = clampi(int(roundf((wp.y - grid_min_z) / cell_size)), 0, grid_dim_z - 1)
	return Vector2i(gx, gz)

func is_cell_walkable(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.x >= grid_dim_x or cell.y < 0 or cell.y >= grid_dim_z:
		return false
	return walkable[cell.y * grid_dim_x + cell.x] == 1

func find_nearest_walkable_cell(start_cell: Vector2i) -> Vector2i:
	if is_cell_walkable(start_cell):
		return start_cell
	for rad in range(1, 8):
		for dz in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				var c := Vector2i(start_cell.x + dx, start_cell.y + dz)
				if is_cell_walkable(c):
					return c
	return Vector2i(grid_dim_x / 2, grid_dim_z / 2)

func find_path(start_pos: Vector2, goal_pos: Vector2, arena: ArenaGeometry) -> Array[Vector2]:
	ensure_up_to_date(arena)
	if not arena.is_segment_walk_blocked(start_pos, goal_pos, 0.40):
		return [goal_pos]

	var start_c: Vector2i = find_nearest_walkable_cell(world_to_cell(start_pos))
	var goal_c: Vector2i = find_nearest_walkable_cell(world_to_cell(goal_pos))
	if start_c == goal_c:
		return [goal_pos]

	# Native C++ AStarGrid2D (flat) or cliff-aware AStar2D (elevated arenas)
	var raw_pts: PackedVector2Array
	if _use_elev_graph:
		var sid: int = start_c.y * grid_dim_x + start_c.x
		var gid: int = goal_c.y * grid_dim_x + goal_c.x
		if _astar_elev.has_point(sid) and _astar_elev.has_point(gid):
			raw_pts = _astar_elev.get_point_path(sid, gid)
		else:
			raw_pts = PackedVector2Array()
	else:
		raw_pts = _astar.get_point_path(start_c, goal_c)
	if raw_pts.is_empty():
		return [goal_pos]

	var pts: Array[Vector2] = []
	for i in range(1, raw_pts.size()):
		pts.append(raw_pts[i])
	if pts.is_empty() or pts[pts.size() - 1].distance_squared_to(goal_pos) > 0.01:
		pts.append(goal_pos)
	if pts.size() <= 2:
		return pts

	var smoothed: Array[Vector2] = []
	var idx: int = 0
	while idx < pts.size():
		smoothed.append(pts[idx])
		var furthest: int = idx + 1
		for j in range(pts.size() - 1, idx, -1):
			if not arena.is_segment_walk_blocked(pts[idx], pts[j], 0.40):
				furthest = j
				break
		idx = furthest
	return smoothed

## Computes all walkable cells reachable from anchor_pos (e.g. arena altar_center) via 4/8-neighbor BFS.
## Used by MapDefinition spawn validation to guarantee every spawned actor has a walkable exit path!
func compute_reachable_mask(anchor_pos: Vector2, arena: ArenaGeometry) -> PackedByteArray:
	ensure_up_to_date(arena)
	var total: int = grid_dim_x * grid_dim_z
	var visited := PackedByteArray()
	visited.resize(total)
	visited.fill(0)
	var start_c: Vector2i = find_nearest_walkable_cell(world_to_cell(anchor_pos))
	if not is_cell_walkable(start_c):
		return visited
	var start_idx: int = start_c.y * grid_dim_x + start_c.x
	visited[start_idx] = 1
	var queue: Array[int] = [start_idx]
	var head: int = 0
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		var cx: int = cur % grid_dim_x
		var cz: int = cur / grid_dim_x
		for d: Vector2i in dirs:
			var nx: int = cx + d.x
			var nz: int = cz + d.y
			var nc := Vector2i(nx, nz)
			if not is_cell_walkable(nc):
				continue
			if d.x != 0 and d.y != 0:
				if not is_cell_walkable(Vector2i(cx + d.x, cz)) or not is_cell_walkable(Vector2i(cx, cz + d.y)):
					continue
			var n_idx: int = nz * grid_dim_x + nx
			if visited[n_idx] == 0:
				visited[n_idx] = 1
				queue.append(n_idx)
	return visited

## Verifies a world position can walk cleanly into the arena's reachable playable component (not trapped!).
func is_point_connected_to_mask(pt: Vector2, reach_mask: PackedByteArray, arena: ArenaGeometry) -> bool:
	if reach_mask.size() != grid_dim_x * grid_dim_z:
		return false
	var c0: Vector2i = world_to_cell(pt)
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var c := Vector2i(c0.x + dx, c0.y + dz)
			if not is_cell_walkable(c):
				continue
			var idx: int = c.y * grid_dim_x + c.x
			if reach_mask[idx] == 1:
				var cw: Vector2 = cell_to_world(c)
				if not arena.is_segment_walk_blocked(pt, cw, 0.36):
					return true
	return false
