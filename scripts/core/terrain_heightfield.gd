class_name TerrainHeightfield
extends Resource

## Authoritative continuous 2D heightfield + surface layer for custom & sculpted arenas.
## Uses sparse 32x32 vertex paging so massive worlds (1024m x 1024m up to 4096m x 4096m)
## allocate zero memory for untouched flat terrain and serialize in milliseconds.
## Shared identically by the Map Editor, ArenaGeometry (60Hz slope/height/raycast/sweep),
## ArenaNavGraph (AI slope-aware A*), and ArenaBuilder (streaming LOD Sumi-e terrain).

const SURFACE_STONE: int = 0
const SURFACE_GRASS: int = 1
const SURFACE_DIRT: int = 2
const SURFACE_ICE: int = 3
const SURFACE_SHALLOW_WATER: int = 4
const SURFACE_WOOD: int = 5

const PAGE_SHIFT: int = 5
const PAGE_SIZE: int = 32
const PAGE_MASK: int = 31
const PAGE_VERTS: int = 1024 # PAGE_SIZE * PAGE_SIZE

const MIN_CELL_SIZE: float = 0.25
const MAX_CELL_SIZE: float = 4.0
const MAX_GRID_DIM: int = 8193
const MAX_GRID_SAMPLES: int = 67125249 # 8193 * 8193
const LEGACY_DENSE_MAX_SAMPLES: int = 65536
const MAX_SERIALIZED_PAGES: int = 16384
const MIN_SLOPE_DEG: float = 15.0
const MAX_SLOPE_DEG: float = 60.0

const FALLOFF_SMOOTH: StringName = &"smooth"
const FALLOFF_GAUSSIAN: StringName = &"gaussian"
const FALLOFF_LINEAR: StringName = &"linear"
const FALLOFF_FLAT: StringName = &"flat"

@export var enabled: bool = false
@export var cell_size: float = 0.5
@export var grid_w: int = 0
@export var grid_h: int = 0
@export var origin: Vector2 = Vector2(-12.0, -12.0)
@export var base_height: float = 0.0
@export var base_surface: int = SURFACE_STONE
@export var min_height: float = -4.0
@export var max_height: float = 8.0
@export var max_walkable_slope_deg: float = 35.0
@export var water_level: float = -0.6
@export var cliff_reflective: bool = true

## Sparse page storage: Vector2i(px, pz) -> PackedFloat32Array(1024) / PackedByteArray(1024).
var _height_pages: Dictionary = {}
var _surface_pages: Dictionary = {}

func is_valid() -> bool:
	return enabled and grid_w >= 2 and grid_h >= 2

func get_max_walkable_slope_rad() -> float:
	return deg_to_rad(clampf(max_walkable_slope_deg, MIN_SLOPE_DEG, MAX_SLOPE_DEG))

func get_world_size() -> Vector2:
	return Vector2(float(maxi(0, grid_w - 1)) * cell_size, float(maxi(0, grid_h - 1)) * cell_size)

func get_allocated_page_count() -> int:
	return _height_pages.size() + _surface_pages.size()

func get_allocated_height_page_count() -> int:
	return _height_pages.size()

func is_region_flat(x0: int, z0: int, x1: int, z1: int) -> bool:
	if _height_pages.is_empty() and _surface_pages.is_empty():
		return true
	var px0: int = maxi(0, (x0 - 1) >> PAGE_SHIFT)
	var pz0: int = maxi(0, (z0 - 1) >> PAGE_SHIFT)
	var px1: int = mini((grid_w - 1) >> PAGE_SHIFT, (x1 + 1) >> PAGE_SHIFT)
	var pz1: int = mini((grid_h - 1) >> PAGE_SHIFT, (z1 + 1) >> PAGE_SHIFT)
	for pz in range(pz0, pz1 + 1):
		for px in range(px0, px1 + 1):
			var pk := Vector2i(px, pz)
			if _height_pages.has(pk) or _surface_pages.has(pk):
				return false
	return true

func _ensure_height_page(pk: Vector2i) -> PackedFloat32Array:
	var existing: Variant = _height_pages.get(pk)
	if existing != null:
		return existing as PackedFloat32Array
	var arr := PackedFloat32Array()
	arr.resize(PAGE_VERTS)
	arr.fill(base_height)
	_height_pages[pk] = arr
	return arr

func _ensure_surface_page(pk: Vector2i) -> PackedByteArray:
	var existing: Variant = _surface_pages.get(pk)
	if existing != null:
		return existing as PackedByteArray
	var arr := PackedByteArray()
	arr.resize(PAGE_VERTS)
	arr.fill(clampi(base_surface, 0, 255))
	_surface_pages[pk] = arr
	return arr

## Initializes a sparse flat heightfield covering [-half_size, +half_size] at the given cell_size.
## Allocates ZERO pages until sculpted or painted, so 1024m+ maps initialize in < 1ms.
func initialize_for_half_size(half_size: Vector2, p_cell_size: float = 0.5, p_base_height: float = 0.0, p_base_surface: int = SURFACE_STONE) -> void:
	cell_size = clampf(p_cell_size, MIN_CELL_SIZE, MAX_CELL_SIZE)
	var span_x: float = maxf(4.0, half_size.x * 2.0)
	var span_z: float = maxf(4.0, half_size.y * 2.0)
	var gw: int = maxi(2, int(roundf(span_x / cell_size)) + 1)
	var gh: int = maxi(2, int(roundf(span_z / cell_size)) + 1)
	# Only coarsen if dimension exceeds MAX_GRID_DIM (e.g. > 4096m at 0.5m)
	while (gw > MAX_GRID_DIM or gh > MAX_GRID_DIM) and cell_size < MAX_CELL_SIZE:
		cell_size = minf(MAX_CELL_SIZE, cell_size * 2.0)
		gw = maxi(2, int(roundf(span_x / cell_size)) + 1)
		gh = maxi(2, int(roundf(span_z / cell_size)) + 1)
	grid_w = mini(gw, MAX_GRID_DIM)
	grid_h = mini(gh, MAX_GRID_DIM)
	origin = Vector2(-float(grid_w - 1) * cell_size * 0.5, -float(grid_h - 1) * cell_size * 0.5)
	base_height = clampf(p_base_height, min_height, max_height)
	base_surface = clampi(p_base_surface, 0, 255)
	_height_pages.clear()
	_surface_pages.clear()
	enabled = true

## Resizes the heightfield to a new half_size while preserving existing sculpted pages around the center.
## O(allocated_pages) instead of O(grid_w * grid_h), so resizing a 1024m map is instant.
func resize_to_half_size(new_half_size: Vector2, p_cell_size: float = -1.0) -> void:
	var target_cs: float = cell_size if p_cell_size <= 0.0 else clampf(p_cell_size, MIN_CELL_SIZE, MAX_CELL_SIZE)
	if not is_valid():
		initialize_for_half_size(new_half_size, target_cs)
		return
	var old_clone := clone_heightfield()
	var old_cs: float = old_clone.cell_size
	var old_had_pages: bool = not old_clone._height_pages.is_empty() or not old_clone._surface_pages.is_empty()
	initialize_for_half_size(new_half_size, target_cs, old_clone.base_height, old_clone.base_surface)
	if not old_had_pages:
		return

	# Remap only world bounds covered by old allocated pages
	var visited_dst_pages: Dictionary = {}
	var all_old_keys: Dictionary = {}
	for pk: Vector2i in old_clone._height_pages.keys():
		all_old_keys[pk] = true
	for pk: Vector2i in old_clone._surface_pages.keys():
		all_old_keys[pk] = true

	for old_pk: Vector2i in all_old_keys.keys():
		var ox0: int = old_pk.x * PAGE_SIZE
		var oz0: int = old_pk.y * PAGE_SIZE
		var ox1: int = mini(old_clone.grid_w - 1, ox0 + PAGE_SIZE - 1)
		var oz1: int = mini(old_clone.grid_h - 1, oz0 + PAGE_SIZE - 1)
		var w_min: Vector2 = old_clone.grid_to_world(ox0, oz0) - Vector2(old_cs, old_cs)
		var w_max: Vector2 = old_clone.grid_to_world(ox1, oz1) + Vector2(old_cs, old_cs)
		var d_min_f: Vector2 = world_to_grid_f(w_min)
		var d_max_f: Vector2 = world_to_grid_f(w_max)
		var dx0: int = clampi(int(floor(d_min_f.x)), 0, grid_w - 1)
		var dz0: int = clampi(int(floor(d_min_f.y)), 0, grid_h - 1)
		var dx1: int = clampi(int(ceil(d_max_f.x)), 0, grid_w - 1)
		var dz1: int = clampi(int(ceil(d_max_f.y)), 0, grid_h - 1)
		for gz in range(dz0, dz1 + 1):
			for gx in range(dx0, dx1 + 1):
				var vkey: int = gz * grid_w + gx
				if visited_dst_pages.has(vkey):
					continue
				visited_dst_pages[vkey] = true
				var wp: Vector2 = grid_to_world(gx, gz)
				var h: float = clampf(old_clone.sample_height(wp), min_height, max_height)
				if not is_equal_approx(h, base_height):
					set_vertex_height(gx, gz, h)
				var s: int = old_clone.sample_surface(wp)
				if s != base_surface:
					set_vertex_surface(gx, gz, s)

func clone_heightfield() -> TerrainHeightfield:
	var copy := TerrainHeightfield.new()
	copy.enabled = enabled
	copy.cell_size = cell_size
	copy.grid_w = grid_w
	copy.grid_h = grid_h
	copy.origin = origin
	copy.base_height = base_height
	copy.base_surface = base_surface
	copy.min_height = min_height
	copy.max_height = max_height
	copy.max_walkable_slope_deg = max_walkable_slope_deg
	copy.water_level = water_level
	copy.cliff_reflective = cliff_reflective
	for pk: Vector2i in _height_pages.keys():
		copy._height_pages[pk] = (_height_pages[pk] as PackedFloat32Array).duplicate()
	for pk: Vector2i in _surface_pages.keys():
		copy._surface_pages[pk] = (_surface_pages[pk] as PackedByteArray).duplicate()
	return copy

func grid_to_world(gx: int, gz: int) -> Vector2:
	return Vector2(origin.x + float(gx) * cell_size, origin.y + float(gz) * cell_size)

func world_to_grid_f(pt: Vector2) -> Vector2:
	return Vector2((pt.x - origin.x) / cell_size, (pt.y - origin.y) / cell_size)

func get_vertex_height(gx: int, gz: int) -> float:
	if not is_valid():
		return 0.0
	if _height_pages.is_empty():
		return base_height
	var cx: int = clampi(gx, 0, grid_w - 1)
	var cz: int = clampi(gz, 0, grid_h - 1)
	var pk := Vector2i(cx >> PAGE_SHIFT, cz >> PAGE_SHIFT)
	var page: Variant = _height_pages.get(pk)
	if page == null:
		return base_height
	return (page as PackedFloat32Array)[((cz & PAGE_MASK) << PAGE_SHIFT) | (cx & PAGE_MASK)]

func set_vertex_height(gx: int, gz: int, h: float) -> void:
	if not is_valid():
		return
	if gx < 0 or gx >= grid_w or gz < 0 or gz >= grid_h:
		return
	var ch: float = clampf(h, min_height, max_height)
	var pk := Vector2i(gx >> PAGE_SHIFT, gz >> PAGE_SHIFT)
	var idx: int = ((gz & PAGE_MASK) << PAGE_SHIFT) | (gx & PAGE_MASK)
	if not _height_pages.has(pk):
		if is_equal_approx(ch, base_height):
			return
		var new_page: PackedFloat32Array = _ensure_height_page(pk)
		new_page[idx] = ch
		_height_pages[pk] = new_page
	else:
		var page: PackedFloat32Array = _height_pages[pk] as PackedFloat32Array
		page[idx] = ch
		_height_pages[pk] = page

func get_vertex_surface(gx: int, gz: int) -> int:
	if not is_valid():
		return SURFACE_STONE
	if _surface_pages.is_empty():
		return base_surface
	var cx: int = clampi(gx, 0, grid_w - 1)
	var cz: int = clampi(gz, 0, grid_h - 1)
	var pk := Vector2i(cx >> PAGE_SHIFT, cz >> PAGE_SHIFT)
	var page: Variant = _surface_pages.get(pk)
	if page == null:
		return base_surface
	return int((page as PackedByteArray)[((cz & PAGE_MASK) << PAGE_SHIFT) | (cx & PAGE_MASK)])

func set_vertex_surface(gx: int, gz: int, sid: int) -> void:
	if not is_valid():
		return
	if gx < 0 or gx >= grid_w or gz < 0 or gz >= grid_h:
		return
	var cs: int = clampi(sid, 0, 255)
	var pk := Vector2i(gx >> PAGE_SHIFT, gz >> PAGE_SHIFT)
	var idx: int = ((gz & PAGE_MASK) << PAGE_SHIFT) | (gx & PAGE_MASK)
	if not _surface_pages.has(pk):
		if cs == base_surface:
			return
		var new_page: PackedByteArray = _ensure_surface_page(pk)
		new_page[idx] = cs
		_surface_pages[pk] = new_page
	else:
		var page: PackedByteArray = _surface_pages[pk] as PackedByteArray
		page[idx] = cs
		_surface_pages[pk] = page

## Fast grid-space central difference gradient at integer vertex (gx, gz) for mesh building.
func get_vertex_gradient_fast(gx: int, gz: int) -> Vector2:
	if not is_valid() or _height_pages.is_empty():
		return Vector2.ZERO
	var x_p: int = mini(gx + 1, grid_w - 1)
	var x_n: int = maxi(gx - 1, 0)
	var z_p: int = mini(gz + 1, grid_h - 1)
	var z_n: int = maxi(gz - 1, 0)
	var dx: float = float(maxi(1, x_p - x_n)) * cell_size
	var dz: float = float(maxi(1, z_p - z_n)) * cell_size
	var gx_val: float = (get_vertex_height(x_p, gz) - get_vertex_height(x_n, gz)) / dx
	var gz_val: float = (get_vertex_height(gx, z_p) - get_vertex_height(gx, z_n)) / dz
	return Vector2(gx_val, gz_val)

## Bilinear height interpolation at world XZ point pt.
func sample_height(pt: Vector2) -> float:
	if not is_valid():
		return 0.0
	if _height_pages.is_empty():
		return base_height
	var gf: Vector2 = world_to_grid_f(pt)
	var fx: float = clampf(gf.x, 0.0, float(grid_w - 1))
	var fz: float = clampf(gf.y, 0.0, float(grid_h - 1))
	var x0: int = mini(int(floor(fx)), grid_w - 2)
	var z0: int = mini(int(floor(fz)), grid_h - 2)
	var tx: float = fx - float(x0)
	var tz: float = fz - float(z0)

	# Fast path when all 4 corners lie inside a single page
	var px0: int = x0 >> PAGE_SHIFT
	var pz0: int = z0 >> PAGE_SHIFT
	if ((x0 + 1) >> PAGE_SHIFT) == px0 and ((z0 + 1) >> PAGE_SHIFT) == pz0:
		var page_v: Variant = _height_pages.get(Vector2i(px0, pz0))
		if page_v == null:
			return base_height
		var page: PackedFloat32Array = page_v as PackedFloat32Array
		var lx: int = x0 & PAGE_MASK
		var lz: int = z0 & PAGE_MASK
		var row0: int = lz << PAGE_SHIFT
		var row1: int = (lz + 1) << PAGE_SHIFT
		var hx0: float = lerpf(page[row0 + lx], page[row0 + lx + 1], tx)
		var hx1: float = lerpf(page[row1 + lx], page[row1 + lx + 1], tx)
		return lerpf(hx0, hx1, tz)

	var h00: float = get_vertex_height(x0, z0)
	var h10: float = get_vertex_height(x0 + 1, z0)
	var h01: float = get_vertex_height(x0, z0 + 1)
	var h11: float = get_vertex_height(x0 + 1, z0 + 1)
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

func sample_surface(pt: Vector2) -> int:
	if not is_valid():
		return SURFACE_STONE
	if _surface_pages.is_empty():
		return base_surface
	var gf: Vector2 = world_to_grid_f(pt)
	var gx: int = clampi(int(roundf(gf.x)), 0, grid_w - 1)
	var gz: int = clampi(int(roundf(gf.y)), 0, grid_h - 1)
	return get_vertex_surface(gx, gz)

## Central-difference height gradient (dh/dx, dh/dz) at world XZ point pt.
func sample_gradient(pt: Vector2) -> Vector2:
	if not is_valid() or _height_pages.is_empty():
		return Vector2.ZERO
	var eps: float = maxf(0.1, cell_size * 0.5)
	var hx_p: float = sample_height(Vector2(pt.x + eps, pt.y))
	var hx_n: float = sample_height(Vector2(pt.x - eps, pt.y))
	var hz_p: float = sample_height(Vector2(pt.x, pt.y + eps))
	var hz_n: float = sample_height(Vector2(pt.x, pt.y - eps))
	var inv_2e: float = 0.5 / eps
	return Vector2((hx_p - hx_n) * inv_2e, (hz_p - hz_n) * inv_2e)

func sample_slope_rad(pt: Vector2) -> float:
	if not is_valid() or _height_pages.is_empty():
		return 0.0
	var grad: Vector2 = sample_gradient(pt)
	return atan(grad.length())

func sample_normal(pt: Vector2) -> Vector3:
	if not is_valid() or _height_pages.is_empty():
		return Vector3.UP
	var grad: Vector2 = sample_gradient(pt)
	return Vector3(-grad.x, 1.0, -grad.y).normalized()

func is_point_walkable_slope(pt: Vector2) -> bool:
	if not is_valid() or _height_pages.is_empty():
		return true
	return sample_slope_rad(pt) <= get_max_walkable_slope_rad() + 0.0005

func is_point_underwater(pt: Vector2) -> bool:
	if not is_valid():
		return false
	return sample_height(pt) < water_level

# ==============================================================================
# SPARSE PAGE DELTA SNAPSHOTS (for zero-stall Undo/Redo on 1024m+ maps)
# ==============================================================================

func get_page_keys_in_rect(rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not is_valid() or rect.size.x <= 0 or rect.size.y <= 0:
		return out
	var px0: int = clampi(rect.position.x >> PAGE_SHIFT, 0, (grid_w - 1) >> PAGE_SHIFT)
	var pz0: int = clampi(rect.position.y >> PAGE_SHIFT, 0, (grid_h - 1) >> PAGE_SHIFT)
	var px1: int = clampi((rect.end.x - 1) >> PAGE_SHIFT, 0, (grid_w - 1) >> PAGE_SHIFT)
	var pz1: int = clampi((rect.end.y - 1) >> PAGE_SHIFT, 0, (grid_h - 1) >> PAGE_SHIFT)
	for pz in range(pz0, pz1 + 1):
		for px in range(px0, px1 + 1):
			out.append(Vector2i(px, pz))
	return out

func capture_page_snapshot(page_keys: Array[Vector2i]) -> Dictionary:
	var hp: Dictionary = {}
	var sp: Dictionary = {}
	for pk: Vector2i in page_keys:
		if _height_pages.has(pk):
			hp[pk] = (_height_pages[pk] as PackedFloat32Array).duplicate()
		else:
			hp[pk] = null
		if _surface_pages.has(pk):
			sp[pk] = (_surface_pages[pk] as PackedByteArray).duplicate()
		else:
			sp[pk] = null
	return {"height_pages": hp, "surface_pages": sp}

func apply_page_snapshot(patch: Dictionary) -> Rect2i:
	var dirty := Rect2i()
	var hp: Dictionary = patch.get("height_pages", {})
	var sp: Dictionary = patch.get("surface_pages", {})
	var touched: Dictionary = {}
	for pk_v: Variant in hp.keys():
		var pk: Vector2i = pk_v as Vector2i
		touched[pk] = true
		var data: Variant = hp[pk]
		if data == null:
			_height_pages.erase(pk)
		else:
			_height_pages[pk] = (data as PackedFloat32Array).duplicate()
	for pk_v: Variant in sp.keys():
		var pk: Vector2i = pk_v as Vector2i
		touched[pk] = true
		var data2: Variant = sp[pk]
		if data2 == null:
			_surface_pages.erase(pk)
		else:
			_surface_pages[pk] = (data2 as PackedByteArray).duplicate()
	for pk: Vector2i in touched.keys():
		var x0: int = pk.x * PAGE_SIZE
		var z0: int = pk.y * PAGE_SIZE
		var x1: int = mini(grid_w, x0 + PAGE_SIZE)
		var z1: int = mini(grid_h, z0 + PAGE_SIZE)
		var r := Rect2i(x0, z0, maxi(0, x1 - x0), maxi(0, z1 - z0))
		if r.size.x > 0 and r.size.y > 0:
			dirty = r if dirty.size.x == 0 else dirty.merge(r)
	return dirty

# ==============================================================================
# SCULPTING & PAINTING BRUSH API (returns dirty Rect2i in grid vertex coords)
# ==============================================================================

func _eval_falloff(norm_dist: float, falloff: StringName) -> float:
	var d: float = clampf(norm_dist, 0.0, 1.0)
	if d >= 1.0:
		return 0.0
	match falloff:
		FALLOFF_GAUSSIAN:
			return exp(-4.5 * d * d)
		FALLOFF_LINEAR:
			return 1.0 - d
		FALLOFF_FLAT:
			return 1.0
		_:
			var t: float = 1.0 - d
			return t * t * (3.0 - 2.0 * t)

func _compute_brush_bounds(center: Vector2, radius: float) -> Rect2i:
	var r: float = maxf(cell_size * 0.5, radius)
	var min_g: Vector2 = world_to_grid_f(center - Vector2(r, r))
	var max_g: Vector2 = world_to_grid_f(center + Vector2(r, r))
	var x0: int = clampi(int(floor(min_g.x)), 0, grid_w - 1)
	var z0: int = clampi(int(floor(min_g.y)), 0, grid_h - 1)
	var x1: int = clampi(int(ceil(max_g.x)), 0, grid_w - 1)
	var z1: int = clampi(int(ceil(max_g.y)), 0, grid_h - 1)
	return Rect2i(x0, z0, maxi(0, x1 - x0 + 1), maxi(0, z1 - z0 + 1))

## Raises (strength > 0) or lowers (strength < 0) terrain smoothly inside radius (page-batched hot loop).
func apply_brush_raise(center: Vector2, radius: float, strength: float, falloff: StringName = FALLOFF_SMOOTH) -> Rect2i:
	if not is_valid() or radius <= 0.01 or is_zero_approx(strength):
		return Rect2i()
	var rect: Rect2i = _compute_brush_bounds(center, radius)
	var r_sq: float = radius * radius
	var inv_r: float = 1.0 / radius
	var px0: int = rect.position.x >> PAGE_SHIFT
	var pz0: int = rect.position.y >> PAGE_SHIFT
	var px1: int = (rect.end.x - 1) >> PAGE_SHIFT
	var pz1: int = (rect.end.y - 1) >> PAGE_SHIFT
	for pz in range(pz0, pz1 + 1):
		var gz0: int = maxi(rect.position.y, pz << PAGE_SHIFT)
		var gz1: int = mini(rect.end.y, (pz + 1) << PAGE_SHIFT)
		for px in range(px0, px1 + 1):
			var gx0: int = maxi(rect.position.x, px << PAGE_SHIFT)
			var gx1: int = mini(rect.end.x, (px + 1) << PAGE_SHIFT)
			var pk := Vector2i(px, pz)
			var has_page: bool = _height_pages.has(pk)
			var page: PackedFloat32Array = (_height_pages[pk] as PackedFloat32Array) if has_page else PackedFloat32Array()
			var modified: bool = false
			for gz in range(gz0, gz1):
				var wz: float = origin.y + float(gz) * cell_size
				var dz: float = wz - center.y
				var dz_sq: float = dz * dz
				if dz_sq >= r_sq:
					continue
				var row_off: int = (gz & PAGE_MASK) << PAGE_SHIFT
				for gx in range(gx0, gx1):
					var wx: float = origin.x + float(gx) * cell_size
					var dx: float = wx - center.x
					var d_sq: float = dx * dx + dz_sq
					if d_sq >= r_sq:
						continue
					var w: float = _eval_falloff(sqrt(d_sq) * inv_r, falloff)
					if w <= 0.0:
						continue
					var idx: int = row_off | (gx & PAGE_MASK)
					var cur_h: float = page[idx] if has_page else base_height
					var nh: float = clampf(cur_h + strength * w, min_height, max_height)
					if not is_equal_approx(nh, cur_h):
						if not has_page:
							page = _ensure_height_page(pk)
							has_page = true
						page[idx] = nh
						modified = true
			if modified:
				_height_pages[pk] = page
	return rect

func apply_brush_lower(center: Vector2, radius: float, strength: float, falloff: StringName = FALLOFF_SMOOTH) -> Rect2i:
	return apply_brush_raise(center, radius, -absf(strength), falloff)

## Pulls heights inside radius toward target_height (strength in 0..1, page-batched hot loop).
func apply_brush_flatten(center: Vector2, radius: float, strength: float, target_height: float, falloff: StringName = FALLOFF_SMOOTH) -> Rect2i:
	if not is_valid() or radius <= 0.01 or strength <= 0.0:
		return Rect2i()
	var tgt: float = clampf(target_height, min_height, max_height)
	var s: float = clampf(strength, 0.0, 1.0)
	var rect: Rect2i = _compute_brush_bounds(center, radius)
	var r_sq: float = radius * radius
	var inv_r: float = 1.0 / radius
	var px0: int = rect.position.x >> PAGE_SHIFT
	var pz0: int = rect.position.y >> PAGE_SHIFT
	var px1: int = (rect.end.x - 1) >> PAGE_SHIFT
	var pz1: int = (rect.end.y - 1) >> PAGE_SHIFT
	for pz in range(pz0, pz1 + 1):
		var gz0: int = maxi(rect.position.y, pz << PAGE_SHIFT)
		var gz1: int = mini(rect.end.y, (pz + 1) << PAGE_SHIFT)
		for px in range(px0, px1 + 1):
			var gx0: int = maxi(rect.position.x, px << PAGE_SHIFT)
			var gx1: int = mini(rect.end.x, (px + 1) << PAGE_SHIFT)
			var pk := Vector2i(px, pz)
			var has_page: bool = _height_pages.has(pk)
			if not has_page and is_equal_approx(tgt, base_height):
				continue
			var page: PackedFloat32Array = (_height_pages[pk] as PackedFloat32Array) if has_page else PackedFloat32Array()
			var modified: bool = false
			for gz in range(gz0, gz1):
				var wz: float = origin.y + float(gz) * cell_size
				var dz: float = wz - center.y
				var dz_sq: float = dz * dz
				if dz_sq >= r_sq:
					continue
				var row_off: int = (gz & PAGE_MASK) << PAGE_SHIFT
				for gx in range(gx0, gx1):
					var wx: float = origin.x + float(gx) * cell_size
					var dx: float = wx - center.x
					var d_sq: float = dx * dx + dz_sq
					if d_sq >= r_sq:
						continue
					var w: float = _eval_falloff(sqrt(d_sq) * inv_r, falloff) * s
					if w <= 0.0:
						continue
					var idx: int = row_off | (gx & PAGE_MASK)
					var cur_h: float = page[idx] if has_page else base_height
					var nh: float = clampf(lerpf(cur_h, tgt, w), min_height, max_height)
					if not is_equal_approx(nh, cur_h):
						if not has_page:
							page = _ensure_height_page(pk)
							has_page = true
						page[idx] = nh
						modified = true
			if modified:
				_height_pages[pk] = page
	return rect

## 3x3 weighted Gaussian smoothing inside radius using a local padded buffer (O(brush_area), never full-map copy).
func apply_brush_smooth(center: Vector2, radius: float, strength: float = 0.5, falloff: StringName = FALLOFF_SMOOTH) -> Rect2i:
	if not is_valid() or radius <= 0.01 or strength <= 0.0 or _height_pages.is_empty():
		return Rect2i()
	var s: float = clampf(strength, 0.0, 1.0)
	var rect: Rect2i = _compute_brush_bounds(center, radius)
	var bx0: int = maxi(0, rect.position.x - 1)
	var bz0: int = maxi(0, rect.position.y - 1)
	var bx1: int = mini(grid_w - 1, rect.end.x)
	var bz1: int = mini(grid_h - 1, rect.end.y)
	var bw: int = bx1 - bx0 + 1
	var bh: int = bz1 - bz0 + 1
	var local_buf := PackedFloat32Array()
	local_buf.resize(bw * bh)
	for lz in range(bh):
		var gz_s: int = bz0 + lz
		var row_off: int = lz * bw
		for lx in range(bw):
			local_buf[row_off + lx] = get_vertex_height(bx0 + lx, gz_s)

	for gz in range(rect.position.y, rect.end.y):
		for gx in range(rect.position.x, rect.end.x):
			var wp: Vector2 = grid_to_world(gx, gz)
			var dist: float = wp.distance_to(center)
			if dist >= radius:
				continue
			var w_sum: float = 0.0
			var h_sum: float = 0.0
			for dz in range(-1, 2):
				var nz: int = clampi(gz + dz, bz0, bz1) - bz0
				var n_row: int = nz * bw
				for dx in range(-1, 2):
					var nx: int = clampi(gx + dx, bx0, bx1) - bx0
					var kw: float = 4.0 if (dx == 0 and dz == 0) else (2.0 if (dx == 0 or dz == 0) else 1.0)
					h_sum += local_buf[n_row + nx] * kw
					w_sum += kw
			var avg_h: float = h_sum / maxf(1.0, w_sum)
			var blend: float = _eval_falloff(dist / radius, falloff) * s
			var cur_h: float = local_buf[(gz - bz0) * bw + (gx - bx0)]
			set_vertex_height(gx, gz, lerpf(cur_h, avg_h, blend))
	return rect

## Sculpts a constant-grade walkable ramp between start_pt and end_pt (clamped to max walkable slope if requested).
func apply_brush_ramp(start_pt: Vector2, end_pt: Vector2, width: float, clamp_to_max_slope: bool = true) -> Rect2i:
	if not is_valid():
		return Rect2i()
	var seg: Vector2 = end_pt - start_pt
	var seg_len: float = seg.length()
	if seg_len < 0.2 or width <= 0.1:
		return Rect2i()
	var dir: Vector2 = seg / seg_len
	var perp := Vector2(-dir.y, dir.x)
	var h_start: float = sample_height(start_pt)
	var h_end: float = sample_height(end_pt)
	if clamp_to_max_slope:
		var max_dh: float = tan(get_max_walkable_slope_rad() * 0.92) * seg_len
		h_end = clampf(h_end, h_start - max_dh, h_start + max_dh)
	var half_w: float = width * 0.5
	var pad: float = half_w + cell_size
	var min_w := Vector2(minf(start_pt.x, end_pt.x) - pad, minf(start_pt.y, end_pt.y) - pad)
	var max_w := Vector2(maxf(start_pt.x, end_pt.x) + pad, maxf(start_pt.y, end_pt.y) + pad)
	var min_g: Vector2 = world_to_grid_f(min_w)
	var max_g: Vector2 = world_to_grid_f(max_w)
	var x0: int = clampi(int(floor(min_g.x)), 0, grid_w - 1)
	var z0: int = clampi(int(floor(min_g.y)), 0, grid_h - 1)
	var x1: int = clampi(int(ceil(max_g.x)), 0, grid_w - 1)
	var z1: int = clampi(int(ceil(max_g.y)), 0, grid_h - 1)
	for gz in range(z0, z1 + 1):
		for gx in range(x0, x1 + 1):
			var wp: Vector2 = grid_to_world(gx, gz)
			var rel: Vector2 = wp - start_pt
			var along: float = rel.dot(dir)
			if along < -cell_size or along > seg_len + cell_size:
				continue
			var lateral: float = absf(rel.dot(perp))
			if lateral > half_w + cell_size:
				continue
			var t: float = clampf(along / seg_len, 0.0, 1.0)
			var target_h: float = lerpf(h_start, h_end, t)
			var edge_blend: float = 1.0 if lateral <= half_w else clampf(1.0 - (lateral - half_w) / cell_size, 0.0, 1.0)
			set_vertex_height(gx, gz, lerpf(get_vertex_height(gx, gz), target_h, edge_blend))
	return Rect2i(x0, z0, maxi(0, x1 - x0 + 1), maxi(0, z1 - z0 + 1))

## Quantizes heights inside radius to stepped terraces (e.g. step_height = 2.0m, page-batched).
func apply_brush_terrace(center: Vector2, radius: float, strength: float, step_height: float = 2.0, falloff: StringName = FALLOFF_SMOOTH) -> Rect2i:
	if not is_valid() or radius <= 0.01 or strength <= 0.0 or step_height <= 0.1:
		return Rect2i()
	var s: float = clampf(strength, 0.0, 1.0)
	var rect: Rect2i = _compute_brush_bounds(center, radius)
	var r_sq: float = radius * radius
	var inv_r: float = 1.0 / radius
	var px0: int = rect.position.x >> PAGE_SHIFT
	var pz0: int = rect.position.y >> PAGE_SHIFT
	var px1: int = (rect.end.x - 1) >> PAGE_SHIFT
	var pz1: int = (rect.end.y - 1) >> PAGE_SHIFT
	for pz in range(pz0, pz1 + 1):
		var gz0: int = maxi(rect.position.y, pz << PAGE_SHIFT)
		var gz1: int = mini(rect.end.y, (pz + 1) << PAGE_SHIFT)
		for px in range(px0, px1 + 1):
			var gx0: int = maxi(rect.position.x, px << PAGE_SHIFT)
			var gx1: int = mini(rect.end.x, (px + 1) << PAGE_SHIFT)
			var pk := Vector2i(px, pz)
			var has_page: bool = _height_pages.has(pk)
			if not has_page:
				continue
			var page: PackedFloat32Array = _height_pages[pk] as PackedFloat32Array
			var modified: bool = false
			for gz in range(gz0, gz1):
				var wz: float = origin.y + float(gz) * cell_size
				var dz: float = wz - center.y
				var dz_sq: float = dz * dz
				if dz_sq >= r_sq:
					continue
				var row_off: int = (gz & PAGE_MASK) << PAGE_SHIFT
				for gx in range(gx0, gx1):
					var wx: float = origin.x + float(gx) * cell_size
					var dx: float = wx - center.x
					var d_sq: float = dx * dx + dz_sq
					if d_sq >= r_sq:
						continue
					var idx: int = row_off | (gx & PAGE_MASK)
					var cur_h: float = page[idx]
					var quant: float = roundf(cur_h / step_height) * step_height
					var w: float = _eval_falloff(sqrt(d_sq) * inv_r, falloff) * s
					var nh: float = clampf(lerpf(cur_h, quant, w), min_height, max_height)
					if not is_equal_approx(nh, cur_h):
						page[idx] = nh
						modified = true
			if modified:
				_height_pages[pk] = page
	return rect

func _hash21(ix: int, iz: int, seed_val: int) -> float:
	var n: int = ix * 374761393 + iz * 668265263 + seed_val * 1442695041
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0x7fffffff) / 2147483647.0

func _value_noise_2d(x: float, z: float, seed_val: int) -> float:
	var ix: int = int(floor(x))
	var iz: int = int(floor(z))
	var fx: float = x - float(ix)
	var fz: float = z - float(iz)
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uz: float = fz * fz * (3.0 - 2.0 * fz)
	var a: float = _hash21(ix, iz, seed_val)
	var b: float = _hash21(ix + 1, iz, seed_val)
	var c: float = _hash21(ix, iz + 1, seed_val)
	var d: float = _hash21(ix + 1, iz + 1, seed_val)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uz)

## Organic fractal noise / roughening brush (strength > 0 raises hills/ridges, < 0 inverts noise phase).
func apply_brush_noise(center: Vector2, radius: float, strength: float, noise_scale: float = 0.22, noise_seed: int = 1337, falloff: StringName = FALLOFF_SMOOTH) -> Rect2i:
	if not is_valid() or radius <= 0.01 or is_zero_approx(strength):
		return Rect2i()
	var rect: Rect2i = _compute_brush_bounds(center, radius)
	var r_sq: float = radius * radius
	var inv_r: float = 1.0 / radius
	var freq: float = clampf(noise_scale, 0.02, 2.0)
	var px0: int = rect.position.x >> PAGE_SHIFT
	var pz0: int = rect.position.y >> PAGE_SHIFT
	var px1: int = (rect.end.x - 1) >> PAGE_SHIFT
	var pz1: int = (rect.end.y - 1) >> PAGE_SHIFT
	for pz in range(pz0, pz1 + 1):
		var gz0: int = maxi(rect.position.y, pz << PAGE_SHIFT)
		var gz1: int = mini(rect.end.y, (pz + 1) << PAGE_SHIFT)
		for px in range(px0, px1 + 1):
			var gx0: int = maxi(rect.position.x, px << PAGE_SHIFT)
			var gx1: int = mini(rect.end.x, (px + 1) << PAGE_SHIFT)
			var pk := Vector2i(px, pz)
			var has_page: bool = _height_pages.has(pk)
			var page: PackedFloat32Array = (_height_pages[pk] as PackedFloat32Array) if has_page else PackedFloat32Array()
			var modified: bool = false
			for gz in range(gz0, gz1):
				var wz: float = origin.y + float(gz) * cell_size
				var dz: float = wz - center.y
				var dz_sq: float = dz * dz
				if dz_sq >= r_sq:
					continue
				var row_off: int = (gz & PAGE_MASK) << PAGE_SHIFT
				for gx in range(gx0, gx1):
					var wx: float = origin.x + float(gx) * cell_size
					var dx: float = wx - center.x
					var d_sq: float = dx * dx + dz_sq
					if d_sq >= r_sq:
						continue
					var w: float = _eval_falloff(sqrt(d_sq) * inv_r, falloff)
					if w <= 0.0:
						continue
					var n1: float = _value_noise_2d(wx * freq, wz * freq, noise_seed)
					var n2: float = _value_noise_2d(wx * freq * 2.15 + 17.3, wz * freq * 2.15 - 9.7, noise_seed + 31)
					var fbm: float = (n1 * 0.68 + n2 * 0.32) * 2.0 - 1.0
					var idx: int = row_off | (gx & PAGE_MASK)
					var cur_h: float = page[idx] if has_page else base_height
					var nh: float = clampf(cur_h + fbm * strength * w, min_height, max_height)
					if not is_equal_approx(nh, cur_h):
						if not has_page:
							page = _ensure_height_page(pk)
							has_page = true
						page[idx] = nh
						modified = true
			if modified:
				_height_pages[pk] = page
	return rect

## Page-batched surface paint brush.
func paint_surface(center: Vector2, radius: float, surface_id: int) -> Rect2i:
	if not is_valid() or radius <= 0.01:
		return Rect2i()
	var sid: int = clampi(surface_id, 0, 255)
	var rect: Rect2i = _compute_brush_bounds(center, radius)
	var r_sq: float = radius * radius
	var px0: int = rect.position.x >> PAGE_SHIFT
	var pz0: int = rect.position.y >> PAGE_SHIFT
	var px1: int = (rect.end.x - 1) >> PAGE_SHIFT
	var pz1: int = (rect.end.y - 1) >> PAGE_SHIFT
	for pz in range(pz0, pz1 + 1):
		var gz0: int = maxi(rect.position.y, pz << PAGE_SHIFT)
		var gz1: int = mini(rect.end.y, (pz + 1) << PAGE_SHIFT)
		for px in range(px0, px1 + 1):
			var gx0: int = maxi(rect.position.x, px << PAGE_SHIFT)
			var gx1: int = mini(rect.end.x, (px + 1) << PAGE_SHIFT)
			var pk := Vector2i(px, pz)
			var has_page: bool = _surface_pages.has(pk)
			if not has_page and sid == base_surface:
				continue
			var page: PackedByteArray = (_surface_pages[pk] as PackedByteArray) if has_page else PackedByteArray()
			var modified: bool = false
			for gz in range(gz0, gz1):
				var wz: float = origin.y + float(gz) * cell_size
				var dz: float = wz - center.y
				var dz_sq: float = dz * dz
				if dz_sq > r_sq:
					continue
				var row_off: int = (gz & PAGE_MASK) << PAGE_SHIFT
				for gx in range(gx0, gx1):
					var wx: float = origin.x + float(gx) * cell_size
					var dx: float = wx - center.x
					if dx * dx + dz_sq <= r_sq:
						var idx: int = row_off | (gx & PAGE_MASK)
						if not has_page:
							page = _ensure_surface_page(pk)
							has_page = true
						if page[idx] != sid:
							page[idx] = sid
							modified = true
			if modified:
				_surface_pages[pk] = page
	return rect

## Auto-paints surfaces by slope & water height (steep -> stone, mid-slope -> dirt, low -> shallow water, flat -> grass).
## When only_sculpted_pages=true (default), processes only allocated height pages so 1024m+ maps finish in < 10ms.
func auto_paint_by_slope_and_height(only_sculpted_pages: bool = true) -> Rect2i:
	if not is_valid():
		return Rect2i()
	var pages_to_process: Array[Vector2i] = []
	if only_sculpted_pages and not _height_pages.is_empty():
		for pk_v: Variant in _height_pages.keys():
			pages_to_process.append(pk_v as Vector2i)
	else:
		var max_px: int = (grid_w - 1) >> PAGE_SHIFT
		var max_pz: int = (grid_h - 1) >> PAGE_SHIFT
		if (max_px + 1) * (max_pz + 1) > 64:
			return Rect2i()
		for pz in range(max_pz + 1):
			for px in range(max_px + 1):
				pages_to_process.append(Vector2i(px, pz))
	if pages_to_process.is_empty():
		return Rect2i()

	var max_slope: float = maxf(0.05, get_max_walkable_slope_rad())
	var dirty := Rect2i()
	for pk: Vector2i in pages_to_process:
		var x0: int = pk.x << PAGE_SHIFT
		var z0: int = pk.y << PAGE_SHIFT
		var x1: int = mini(grid_w, x0 + PAGE_SIZE)
		var z1: int = mini(grid_h, z0 + PAGE_SIZE)
		var has_sp: bool = _surface_pages.has(pk)
		var spage: PackedByteArray = (_surface_pages[pk] as PackedByteArray) if has_sp else PackedByteArray()
		var modified: bool = false
		for gz in range(z0, z1):
			var row_off: int = (gz & PAGE_MASK) << PAGE_SHIFT
			for gx in range(x0, x1):
				var h: float = get_vertex_height(gx, gz)
				var grad: Vector2 = get_vertex_gradient_fast(gx, gz)
				var slope_ratio: float = atan(grad.length()) / max_slope
				var sid: int = SURFACE_GRASS
				if h <= water_level + 0.15:
					sid = SURFACE_SHALLOW_WATER
				elif slope_ratio >= 0.78:
					sid = SURFACE_STONE
				elif slope_ratio >= 0.42:
					sid = SURFACE_DIRT
				var idx: int = row_off | (gx & PAGE_MASK)
				var cur_s: int = int(spage[idx]) if has_sp else base_surface
				if cur_s != sid:
					if not has_sp:
						spage = _ensure_surface_page(pk)
						has_sp = true
					spage[idx] = sid
					modified = true
		if modified:
			_surface_pages[pk] = spage
			var pr := Rect2i(x0, z0, x1 - x0, z1 - z0)
			dirty = pr if dirty.size.x == 0 else dirty.merge(pr)
	return dirty

## Clears all sculpted/painted pages back to flat base_height / base_surface.
func reset_to_flat() -> Rect2i:
	if not is_valid():
		return Rect2i()
	var dirty := Rect2i()
	var touched: Dictionary = {}
	for pk_v: Variant in _height_pages.keys():
		touched[pk_v as Vector2i] = true
	for pk_v: Variant in _surface_pages.keys():
		touched[pk_v as Vector2i] = true
	_height_pages.clear()
	_surface_pages.clear()
	for pk: Vector2i in touched.keys():
		var x0: int = pk.x << PAGE_SHIFT
		var z0: int = pk.y << PAGE_SHIFT
		var x1: int = mini(grid_w, x0 + PAGE_SIZE)
		var z1: int = mini(grid_h, z0 + PAGE_SIZE)
		var pr := Rect2i(x0, z0, x1 - x0, z1 - z0)
		dirty = pr if dirty.size.x == 0 else dirty.merge(pr)
	return dirty

## Updates vertical sculpting range and clamps existing allocated height pages.
func set_height_bounds(new_min: float, new_max: float) -> Rect2i:
	min_height = clampf(new_min, -64.0, -0.5)
	max_height = clampf(new_max, min_height + 1.0, 64.0)
	base_height = clampf(base_height, min_height, max_height)
	water_level = clampf(water_level, min_height - 1.0, max_height)
	var dirty := Rect2i()
	for pk_v: Variant in _height_pages.keys():
		var pk: Vector2i = pk_v as Vector2i
		var page: PackedFloat32Array = _height_pages[pk] as PackedFloat32Array
		var changed: bool = false
		for i in range(page.size()):
			var c: float = clampf(page[i], min_height, max_height)
			if not is_equal_approx(c, page[i]):
				page[i] = c
				changed = true
		if changed:
			_height_pages[pk] = page
			var x0: int = pk.x << PAGE_SHIFT
			var z0: int = pk.y << PAGE_SHIFT
			var pr := Rect2i(x0, z0, mini(grid_w, x0 + PAGE_SIZE) - x0, mini(grid_h, z0 + PAGE_SIZE) - z0)
			dirty = pr if dirty.size.x == 0 else dirty.merge(pr)
	return dirty

## Reclaims sparse pages whose vertices all equal base_height / base_surface to keep memory & .sbmap size minimal.
func prune_flat_pages(page_keys: Array[Vector2i] = []) -> int:
	var pruned: int = 0
	var h_keys: Array[Vector2i] = []
	if page_keys.is_empty():
		for pk_v: Variant in _height_pages.keys():
			h_keys.append(pk_v as Vector2i)
	else:
		for pk: Vector2i in page_keys:
			if _height_pages.has(pk):
				h_keys.append(pk)
	for pk: Vector2i in h_keys:
		var page: PackedFloat32Array = _height_pages[pk] as PackedFloat32Array
		var all_flat: bool = true
		for i in range(page.size()):
			if absf(page[i] - base_height) > 0.0005:
				all_flat = false
				break
		if all_flat:
			_height_pages.erase(pk)
			pruned += 1

	var s_keys: Array[Vector2i] = []
	if page_keys.is_empty():
		for pk_v: Variant in _surface_pages.keys():
			s_keys.append(pk_v as Vector2i)
	else:
		for pk: Vector2i in page_keys:
			if _surface_pages.has(pk):
				s_keys.append(pk)
	for pk: Vector2i in s_keys:
		var spage: PackedByteArray = _surface_pages[pk] as PackedByteArray
		var all_base: bool = true
		for i in range(spage.size()):
			if int(spage[i]) != base_surface:
				all_base = false
				break
		if all_base:
			_surface_pages.erase(pk)
			pruned += 1
	return pruned

# ==============================================================================
# SAFE SERIALIZATION (Sparse v2 GZIP+Base64 + Backward-Compatible Dense v1 Load)
# ==============================================================================

func to_dict() -> Dictionary:
	if not is_valid():
		return {"enabled": false}
	var hp_out: Dictionary = {}
	for pk: Vector2i in _height_pages.keys():
		var h_arr: PackedFloat32Array = _height_pages[pk] as PackedFloat32Array
		var h_gz: PackedByteArray = h_arr.to_byte_array().compress(FileAccess.COMPRESSION_GZIP)
		hp_out["%d,%d" % [pk.x, pk.y]] = Marshalls.raw_to_base64(h_gz)

	var sp_out: Dictionary = {}
	for pk: Vector2i in _surface_pages.keys():
		var s_arr: PackedByteArray = _surface_pages[pk] as PackedByteArray
		var s_gz: PackedByteArray = s_arr.compress(FileAccess.COMPRESSION_GZIP)
		sp_out["%d,%d" % [pk.x, pk.y]] = Marshalls.raw_to_base64(s_gz)

	return {
		"enabled": true,
		"storage": "sparse_v2",
		"page_size": PAGE_SIZE,
		"cell_size": cell_size,
		"grid_w": grid_w,
		"grid_h": grid_h,
		"origin": [origin.x, origin.y],
		"base_height": base_height,
		"base_surface": base_surface,
		"min_height": min_height,
		"max_height": max_height,
		"max_walkable_slope_deg": max_walkable_slope_deg,
		"water_level": water_level,
		"cliff_reflective": cliff_reflective,
		"height_pages": hp_out,
		"surface_pages": sp_out,
	}

static func from_dict(d: Dictionary) -> TerrainHeightfield:
	var tf := TerrainHeightfield.new()
	if d.is_empty() or not bool(d.get("enabled", false)):
		return tf
	var gw: int = int(d.get("grid_w", 0))
	var gh: int = int(d.get("grid_h", 0))
	if gw < 2 or gh < 2 or gw > MAX_GRID_DIM or gh > MAX_GRID_DIM or gw * gh > MAX_GRID_SAMPLES:
		return tf

	tf.cell_size = clampf(float(d.get("cell_size", 0.5)), MIN_CELL_SIZE, MAX_CELL_SIZE)
	tf.grid_w = gw
	tf.grid_h = gh
	var orig_arr: Array = d.get("origin", [-float(gw - 1) * tf.cell_size * 0.5, -float(gh - 1) * tf.cell_size * 0.5])
	if orig_arr.size() >= 2:
		tf.origin = Vector2(float(orig_arr[0]), float(orig_arr[1]))
	else:
		tf.origin = Vector2(-float(gw - 1) * tf.cell_size * 0.5, -float(gh - 1) * tf.cell_size * 0.5)
	tf.min_height = clampf(float(d.get("min_height", -4.0)), -64.0, 0.0)
	tf.max_height = clampf(float(d.get("max_height", 8.0)), tf.min_height + 0.5, 64.0)
	tf.base_height = clampf(float(d.get("base_height", 0.0)), tf.min_height, tf.max_height)
	tf.base_surface = clampi(int(d.get("base_surface", SURFACE_STONE)), 0, 255)
	tf.max_walkable_slope_deg = clampf(float(d.get("max_walkable_slope_deg", 35.0)), MIN_SLOPE_DEG, MAX_SLOPE_DEG)
	tf.water_level = clampf(float(d.get("water_level", -0.6)), tf.min_height - 1.0, tf.max_height)
	tf.cliff_reflective = bool(d.get("cliff_reflective", true))

	var storage: String = String(d.get("storage", "dense_v1"))
	if storage == "sparse_v2":
		var max_px: int = (gw - 1) >> PAGE_SHIFT
		var max_pz: int = (gh - 1) >> PAGE_SHIFT
		var hp_raw: Variant = d.get("height_pages", {})
		if hp_raw is Dictionary:
			var hp_dict: Dictionary = hp_raw as Dictionary
			if hp_dict.size() > MAX_SERIALIZED_PAGES:
				return TerrainHeightfield.new()
			var expected_h_bytes: int = PAGE_VERTS * 4
			for k_v: Variant in hp_dict.keys():
				var parts: PackedStringArray = String(k_v).split(",")
				if parts.size() != 2:
					continue
				var px: int = int(parts[0])
				var pz: int = int(parts[1])
				if px < 0 or px > max_px or pz < 0 or pz > max_pz:
					continue
				var b64: String = String(hp_dict[k_v])
				if b64.is_empty():
					continue
				var raw_b: PackedByteArray = Marshalls.base64_to_raw(b64).decompress(expected_h_bytes, FileAccess.COMPRESSION_GZIP)
				if raw_b.size() != expected_h_bytes:
					return TerrainHeightfield.new()
				var arr: PackedFloat32Array = raw_b.to_float32_array()
				for i in range(arr.size()):
					arr[i] = clampf(arr[i], tf.min_height, tf.max_height)
				tf._height_pages[Vector2i(px, pz)] = arr

		var sp_raw: Variant = d.get("surface_pages", {})
		if sp_raw is Dictionary:
			var sp_dict: Dictionary = sp_raw as Dictionary
			if sp_dict.size() > MAX_SERIALIZED_PAGES:
				return TerrainHeightfield.new()
			for k_v: Variant in sp_dict.keys():
				var parts: PackedStringArray = String(k_v).split(",")
				if parts.size() != 2:
					continue
				var px: int = int(parts[0])
				var pz: int = int(parts[1])
				if px < 0 or px > max_px or pz < 0 or pz > max_pz:
					continue
				var b64: String = String(sp_dict[k_v])
				if b64.is_empty():
					continue
				var raw_s: PackedByteArray = Marshalls.base64_to_raw(b64).decompress(PAGE_VERTS, FileAccess.COMPRESSION_GZIP)
				if raw_s.size() == PAGE_VERTS:
					tf._surface_pages[Vector2i(px, pz)] = raw_s

		tf.enabled = true
		return tf

	# Legacy dense_v1 loader (100% backward compatible with existing .sbmap v1 files)
	var total: int = gw * gh
	if total > LEGACY_DENSE_MAX_SAMPLES:
		return TerrainHeightfield.new()
	var expected_h_bytes_v1: int = total * 4
	var h_b64: String = String(d.get("heights_gz_b64", ""))
	if h_b64.is_empty():
		return TerrainHeightfield.new()
	var h_raw: PackedByteArray = Marshalls.base64_to_raw(h_b64).decompress(expected_h_bytes_v1, FileAccess.COMPRESSION_GZIP)
	if h_raw.size() != expected_h_bytes_v1:
		return TerrainHeightfield.new()
	var dense_h: PackedFloat32Array = h_raw.to_float32_array()
	tf.enabled = true
	for gz in range(gh):
		var row_off: int = gz * gw
		for gx in range(gw):
			var hv: float = clampf(dense_h[row_off + gx], tf.min_height, tf.max_height)
			if not is_equal_approx(hv, tf.base_height):
				tf.set_vertex_height(gx, gz, hv)

	var s_b64: String = String(d.get("surfaces_gz_b64", ""))
	if not s_b64.is_empty():
		var s_raw: PackedByteArray = Marshalls.base64_to_raw(s_b64).decompress(total, FileAccess.COMPRESSION_GZIP)
		if s_raw.size() == total:
			for gz in range(gh):
				var row_off: int = gz * gw
				for gx in range(gw):
					var sv: int = int(s_raw[row_off + gx])
					if sv != tf.base_surface:
						tf.set_vertex_surface(gx, gz, sv)

	return tf
