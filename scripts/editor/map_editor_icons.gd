class_name MapEditorIcons
extends RefCounted

## Procedural 24x24 Dark Sumi-e & Gold icons for Map Editor terrain brushes,
## falloff curves, surface swatches, and quick terrain tools.
## Zero external asset dependencies; cached in-memory and safe under headless & Vulkan.

static var _cache: Dictionary = {} # StringName -> ImageTexture

static func get_brush_icon(brush_id: StringName) -> ImageTexture:
	var key := StringName("brush_%s" % String(brush_id))
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var gold := Color(0.95, 0.80, 0.36, 1.0)
	var gold_dim := Color(0.76, 0.60, 0.25, 0.65)
	var paper := Color(0.94, 0.90, 0.80, 0.95)
	var cyan := Color(0.42, 0.84, 0.96, 1.0)
	var cyan_dim := Color(0.28, 0.66, 0.80, 0.60)
	var jade := Color(0.38, 0.86, 0.56, 1.0)
	var vermilion := Color(0.92, 0.36, 0.28, 1.0)

	match brush_id:
		&"raise":
			# Smooth rising hill silhouette + upward arrow
			for x in range(2, 22):
				var t: float = float(x - 2) / 19.0
				var hill: float = sin(t * PI)
				var y_top: int = int(roundf(20.0 - hill * 9.5))
				for y in range(y_top, 21):
					var a: float = 0.32 if y > y_top + 1 else 0.95
					_blend_px(img, x, y, Color(gold.r, gold.g, gold.b, a))
			_draw_line(img, 12, 3, 12, 10, paper, 1.1)
			_draw_line(img, 9, 6, 12, 3, paper, 1.1)
			_draw_line(img, 15, 6, 12, 3, paper, 1.1)
		&"lower":
			# Recessed valley basin + downward arrow
			for x in range(2, 22):
				var t: float = float(x - 2) / 19.0
				var dip: float = sin(t * PI)
				var y_top: int = int(roundf(11.0 + dip * 8.5))
				for y in range(y_top, 22):
					var a: float = 0.30 if y > y_top + 1 else 0.95
					_blend_px(img, x, y, Color(cyan.r, cyan.g, cyan.b, a))
			_draw_line(img, 12, 3, 12, 11, paper, 1.1)
			_draw_line(img, 9, 8, 12, 11, paper, 1.1)
			_draw_line(img, 15, 8, 12, 11, paper, 1.1)
		&"flatten":
			# Flat plateau line + top/bottom level arrows
			_fill_rect(img, 3, 11, 21, 14, gold)
			_fill_rect(img, 3, 14, 21, 20, Color(gold_dim.r, gold_dim.g, gold_dim.b, 0.30))
			_draw_line(img, 12, 3, 12, 9, paper, 1.0)
			_draw_line(img, 9, 6, 12, 9, paper, 1.0)
			_draw_line(img, 15, 6, 12, 9, paper, 1.0)
			_draw_line(img, 6, 20, 18, 20, gold_dim, 0.9)
		&"smooth":
			# Gentle S-curve wave + soft highlight dots
			var prev_x: float = 3.0
			var prev_y: float = 16.0
			for i in range(1, 20):
				var t: float = float(i) / 19.0
				var cx: float = 3.0 + t * 18.0
				var cy: float = 12.0 + sin(t * TAU) * 5.0
				_draw_line(img, prev_x, prev_y, cx, cy, cyan, 1.35)
				prev_x = cx
				prev_y = cy
			_draw_circle(img, 7, 7, 1.4, paper)
			_draw_circle(img, 17, 17, 1.4, gold)
		&"ramp":
			# Sloped ramp triangle + two anchor endpoints
			for x in range(4, 21):
				var t: float = float(x - 4) / 16.0
				var y_top: int = int(roundf(19.0 - t * 12.0))
				for y in range(y_top, 20):
					var a: float = 0.30 if y > y_top + 1 else 0.95
					_blend_px(img, x, y, Color(jade.r, jade.g, jade.b, a))
			_draw_line(img, 4, 19, 20, 7, gold, 1.2)
			_draw_circle(img, 4, 19, 2.0, paper)
			_draw_circle(img, 20, 7, 2.0, paper)
		&"terrace":
			# 3-step stone terrace profile
			_fill_rect(img, 3, 16, 9, 21, Color(gold.r, gold.g, gold.b, 0.35))
			_fill_rect(img, 9, 11, 15, 21, Color(gold.r, gold.g, gold.b, 0.42))
			_fill_rect(img, 15, 6, 21, 21, Color(gold.r, gold.g, gold.b, 0.50))
			_draw_line(img, 3, 16, 9, 16, gold, 1.2)
			_draw_line(img, 9, 16, 9, 11, gold, 1.2)
			_draw_line(img, 9, 11, 15, 11, gold, 1.2)
			_draw_line(img, 15, 11, 15, 6, gold, 1.2)
			_draw_line(img, 15, 6, 21, 6, gold, 1.2)
		&"paint":
			# Sumi-e calligraphy brush handle + vermilion/gold tip + stroke
			_draw_line(img, 19, 4, 10, 14, gold, 1.7)
			_draw_circle(img, 8, 16, 2.8, vermilion)
			_draw_circle(img, 6, 18, 1.8, vermilion)
			_draw_line(img, 4, 20, 18, 20, cyan_dim, 1.2)
		&"noise":
			# Jagged natural mountain ridges
			var pts: Array[Vector2] = [
				Vector2(2, 19), Vector2(6, 11), Vector2(9, 15),
				Vector2(13, 5), Vector2(16, 12), Vector2(19, 8), Vector2(22, 19)
			]
			for i in range(pts.size() - 1):
				_draw_line(img, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, gold, 1.25)
			_draw_line(img, 2, 19, 22, 19, gold_dim, 1.0)
			_draw_circle(img, 13, 5, 1.3, paper)
		&"select":
			# Crisp cursor arrow + selection corner marks
			_draw_line(img, 6, 4, 6, 17, paper, 1.2)
			_draw_line(img, 6, 4, 16, 13, paper, 1.2)
			_draw_line(img, 6, 17, 10, 13, paper, 1.1)
			_draw_line(img, 10, 13, 16, 13, paper, 1.1)
			_draw_line(img, 11, 14, 15, 20, gold, 1.3)
			_draw_line(img, 16, 4, 20, 4, gold_dim, 1.0)
			_draw_line(img, 20, 4, 20, 8, gold_dim, 1.0)
		&"auto_paint":
			# Layered slope mountain + magic sparkle
			_draw_line(img, 3, 19, 11, 8, gold, 1.2)
			_draw_line(img, 11, 8, 19, 19, gold, 1.2)
			_draw_line(img, 6, 15, 16, 15, jade, 1.3)
			_draw_line(img, 4, 19, 18, 19, cyan, 1.3)
			_draw_line(img, 18, 3, 18, 9, paper, 1.0)
			_draw_line(img, 15, 6, 21, 6, paper, 1.0)
		&"reset_flat":
			# Flat ground line + rewind arc
			_draw_line(img, 3, 18, 21, 18, gold, 1.4)
			_draw_line(img, 7, 11, 17, 11, paper, 1.1)
			_draw_line(img, 7, 11, 10, 8, paper, 1.1)
			_draw_line(img, 7, 11, 10, 14, paper, 1.1)
			_draw_line(img, 17, 11, 17, 6, cyan_dim, 1.0)
			_draw_line(img, 11, 6, 17, 6, cyan_dim, 1.0)
		_:
			_draw_circle(img, 12, 12, 6.0, gold)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

static func get_falloff_icon(falloff: StringName) -> ImageTexture:
	var key := StringName("falloff_%s" % String(falloff))
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var img := Image.create(20, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var gold := Color(0.95, 0.80, 0.36, 1.0)
	var fill_c := Color(0.95, 0.80, 0.36, 0.25)
	for x in range(2, 18):
		var nd: float = absf(float(x - 10) / 8.0)
		var h: float = 0.0
		match falloff:
			TerrainHeightfield.FALLOFF_GAUSSIAN:
				h = exp(-4.5 * nd * nd) if nd < 1.0 else 0.0
			TerrainHeightfield.FALLOFF_LINEAR:
				h = maxf(0.0, 1.0 - nd)
			TerrainHeightfield.FALLOFF_FLAT:
				h = 1.0 if nd < 0.88 else 0.0
			_:
				var t: float = clampf(1.0 - nd, 0.0, 1.0)
				h = t * t * (3.0 - 2.0 * t)
		var y_top: int = int(roundf(13.0 - h * 10.0))
		for y in range(y_top, 14):
			_blend_px(img, x, y, gold if y <= y_top + 1 else fill_c)
	_draw_line(img, 2, 14, 17, 14, Color(0.7, 0.65, 0.55, 0.7), 0.9)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

static func get_surface_swatch_icon(surface_id: int) -> ImageTexture:
	var key := StringName("surf_%d" % surface_id)
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var c0: Color
	var c1: Color
	match surface_id:
		TerrainHeightfield.SURFACE_GRASS:
			c0 = Color(0.16, 0.34, 0.20, 1.0); c1 = Color(0.28, 0.52, 0.30, 1.0)
		TerrainHeightfield.SURFACE_DIRT:
			c0 = Color(0.32, 0.23, 0.16, 1.0); c1 = Color(0.46, 0.34, 0.24, 1.0)
		TerrainHeightfield.SURFACE_ICE:
			c0 = Color(0.38, 0.62, 0.78, 1.0); c1 = Color(0.72, 0.88, 0.96, 1.0)
		TerrainHeightfield.SURFACE_SHALLOW_WATER:
			c0 = Color(0.10, 0.26, 0.36, 1.0); c1 = Color(0.24, 0.48, 0.60, 1.0)
		TerrainHeightfield.SURFACE_WOOD:
			c0 = Color(0.38, 0.25, 0.14, 1.0); c1 = Color(0.56, 0.38, 0.22, 1.0)
		_:
			c0 = Color(0.26, 0.28, 0.31, 1.0); c1 = Color(0.42, 0.44, 0.48, 1.0)

	var border := Color(0.78, 0.66, 0.38, 0.85)
	for y in range(16):
		for x in range(16):
			if x == 0 or y == 0 or x == 15 or y == 15:
				img.set_pixel(x, y, border)
				continue
			var pat: float = 0.0
			if surface_id == TerrainHeightfield.SURFACE_WOOD:
				pat = 0.85 if (y % 4 == 0) else 0.25
			elif surface_id == TerrainHeightfield.SURFACE_ICE:
				pat = 0.9 if (absi(x - y) <= 1 or absi(x + y - 15) <= 1) else 0.2
			elif surface_id == TerrainHeightfield.SURFACE_SHALLOW_WATER:
				pat = 0.8 if ((y == 5 or y == 10) and (x % 3 != 0)) else 0.2
			else:
				pat = 0.75 if (((x * 7 + y * 13) % 5) == 0) else 0.25
			img.set_pixel(x, y, c0.lerp(c1, pat))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

## Procedural 20x20 Dark Sumi-e & Gold silhouette icons for all 36 Map Editor prefabs.
static func get_prefab_icon(prefab_id: StringName, accent: Color = Color(0.95, 0.80, 0.36)) -> ImageTexture:
	var key := StringName("prefab_%s" % String(prefab_id))
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var bg := Color(0.08, 0.09, 0.12, 0.72)
	var rim := Color(0.76, 0.64, 0.34, 0.45)
	var gold := Color(0.96, 0.82, 0.38, 1.0)
	var paper := Color(0.95, 0.91, 0.82, 0.95)
	var col := Color(accent.r, accent.g, accent.b, 1.0)
	var col_soft := Color(accent.r, accent.g, accent.b, 0.36)

	# Subtle dark sumi-e badge backing
	_fill_rect(img, 1, 1, 19, 19, bg)
	_draw_line(img, 1, 1, 18, 1, rim, 0.6)
	_draw_line(img, 1, 18, 18, 18, rim, 0.6)
	_draw_line(img, 1, 1, 1, 18, rim, 0.6)
	_draw_line(img, 18, 1, 18, 18, rim, 0.6)

	match prefab_id:
		&"pillar_stone", &"lacquer_post":
			_fill_rect(img, 7, 5, 13, 16, col_soft)
			_draw_line(img, 7, 5, 7, 16, col, 1.1)
			_draw_line(img, 12, 5, 12, 16, col, 1.1)
			_fill_rect(img, 5, 4, 15, 6, gold if prefab_id == &"lacquer_post" else col)
			_fill_rect(img, 5, 15, 15, 17, col)
		&"wall_reflective", &"copper_mirror":
			_fill_rect(img, 3, 7, 17, 13, col_soft)
			_draw_line(img, 3, 7, 16, 7, col, 1.1)
			_draw_line(img, 3, 12, 16, 12, col, 1.1)
			_draw_line(img, 6, 4, 10, 8, paper, 0.95)
			_draw_line(img, 10, 8, 14, 4, gold, 0.95)
		&"gate_mechanism":
			_fill_rect(img, 3, 5, 17, 16, col_soft)
			for gx: int in [5, 9, 13]:
				_draw_line(img, gx, 5, gx, 16, col, 1.0)
			_draw_line(img, 3, 5, 16, 5, gold, 1.2)
			_draw_line(img, 3, 10, 16, 10, gold, 1.0)
		&"shoji_door":
			_fill_rect(img, 5, 3, 15, 17, Color(0.96, 0.88, 0.68, 0.25))
			for x: int in [5, 10, 14]:
				_draw_line(img, x, 3, x, 17, paper, 0.9)
			for y: int in [3, 7, 12, 16]:
				_draw_line(img, 5, y, 14, y, paper, 0.9)
		&"ice_pillar":
			_draw_line(img, 10, 3, 15, 10, col, 1.1)
			_draw_line(img, 15, 10, 10, 17, col, 1.1)
			_draw_line(img, 10, 17, 5, 10, col, 1.1)
			_draw_line(img, 5, 10, 10, 3, col, 1.1)
			_draw_line(img, 10, 5, 10, 15, paper, 0.9)
		&"snow_rock", &"canyon_rock":
			_draw_line(img, 3, 15, 7, 7, col, 1.2)
			_draw_line(img, 7, 7, 11, 10, col, 1.2)
			_draw_line(img, 11, 10, 14, 6, col, 1.2)
			_draw_line(img, 14, 6, 17, 15, col, 1.2)
			_draw_line(img, 3, 15, 17, 15, col, 1.1)
			if prefab_id == &"snow_rock":
				_draw_line(img, 6, 8, 8, 7, paper, 1.1)
				_draw_line(img, 13, 7, 15, 7, paper, 1.1)
		&"bridge_gate":
			_draw_line(img, 3, 6, 17, 6, col, 1.4)
			_draw_line(img, 5, 9, 15, 9, gold, 1.0)
			_draw_line(img, 6, 6, 6, 17, col, 1.2)
			_draw_line(img, 13, 6, 13, 17, col, 1.2)
		&"invisible_collider_box", &"invisible_collider_refl":
			_fill_rect(img, 4, 4, 16, 16, Color(col.r, col.g, col.b, 0.22))
			_draw_line(img, 4, 4, 15, 4, col, 1.1)
			_draw_line(img, 15, 4, 15, 15, col, 1.1)
			_draw_line(img, 15, 15, 4, 15, col, 1.1)
			_draw_line(img, 4, 15, 4, 4, col, 1.1)
			_draw_line(img, 5, 5, 14, 14, paper, 0.9)
			_draw_line(img, 14, 5, 5, 14, paper, 0.9)
		&"prop_garden_rock", &"prop_moss_boulder", &"prop_flat_boulder":
			_draw_line(img, 4, 15, 8, 8, col, 1.2)
			_draw_line(img, 8, 8, 13, 9, col, 1.2)
			_draw_line(img, 13, 9, 16, 15, col, 1.2)
			_draw_line(img, 4, 15, 16, 15, col, 1.1)
			if prefab_id == &"prop_moss_boulder":
				_draw_line(img, 7, 8, 13, 9, Color(0.28, 0.72, 0.42, 1.0), 1.4)
		&"prop_obsidian_spire", &"prop_standing_stone":
			_draw_line(img, 10, 3, 14, 15, col, 1.2)
			_draw_line(img, 10, 3, 6, 15, col, 1.2)
			_draw_line(img, 6, 15, 14, 15, col, 1.1)
			_draw_line(img, 10, 5, 10, 14, paper, 0.85)
		&"prop_layered_crag", &"prop_twin_peaks":
			_draw_line(img, 3, 15, 7, 6, col, 1.2)
			_draw_line(img, 7, 6, 10, 12, col, 1.1)
			_draw_line(img, 10, 12, 13, 8, col, 1.2)
			_draw_line(img, 13, 8, 17, 15, col, 1.2)
			_draw_line(img, 3, 15, 17, 15, col, 1.1)
		&"prop_rock_cluster", &"prop_gravel_pile":
			_draw_circle(img, 8, 12, 3.0, col)
			_draw_circle(img, 13, 13, 2.2, col)
			_draw_circle(img, 11, 9, 1.8, paper)
		&"prop_stepping_stones":
			_fill_rect(img, 4, 11, 9, 14, col)
			_fill_rect(img, 10, 8, 15, 11, col)
			_fill_rect(img, 7, 15, 12, 17, paper)
		&"prop_stone_stele":
			_fill_rect(img, 7, 4, 13, 14, col_soft)
			_draw_line(img, 7, 4, 13, 4, col, 1.1)
			_draw_line(img, 7, 4, 7, 14, col, 1.1)
			_draw_line(img, 13, 4, 13, 14, col, 1.1)
			_draw_line(img, 10, 6, 10, 12, gold, 1.1)
			_fill_rect(img, 5, 14, 15, 17, col)
		&"prop_stone_lantern", &"prop_andon_lamp":
			_draw_line(img, 6, 6, 14, 6, col, 1.2)
			_draw_line(img, 8, 4, 12, 4, col, 1.0)
			_fill_rect(img, 8, 7, 12, 11, gold)
			_draw_line(img, 10, 11, 10, 16, col, 1.3)
			_draw_line(img, 7, 16, 13, 16, col, 1.1)
		&"prop_iron_brazier":
			_draw_line(img, 5, 10, 15, 10, col, 1.3)
			_draw_line(img, 7, 10, 8, 16, col, 1.0)
			_draw_line(img, 13, 10, 12, 16, col, 1.0)
			_draw_circle(img, 10, 7, 2.6, gold)
		&"prop_snow_pine", &"prop_ancient_pine":
			_draw_line(img, 10, 12, 10, 17, Color(0.55, 0.40, 0.28, 1.0), 1.3)
			_draw_line(img, 10, 3, 5, 10, col, 1.2)
			_draw_line(img, 10, 3, 15, 10, col, 1.2)
			_draw_line(img, 5, 10, 15, 10, col, 1.1)
			_draw_line(img, 6, 13, 14, 13, col, 1.2)
			if prefab_id == &"prop_snow_pine":
				_draw_line(img, 8, 6, 12, 6, paper, 0.95)
		&"prop_golden_ginkgo", &"prop_sakura_tree":
			_draw_line(img, 10, 11, 10, 17, Color(0.52, 0.36, 0.24, 1.0), 1.3)
			_draw_circle(img, 10, 7, 4.2, col)
			_draw_circle(img, 7, 9, 2.5, col)
			_draw_circle(img, 13, 9, 2.5, col)
		&"prop_dead_tree":
			_draw_line(img, 10, 17, 10, 7, col, 1.3)
			_draw_line(img, 10, 11, 5, 6, col, 1.0)
			_draw_line(img, 10, 9, 15, 5, col, 1.0)
			_draw_line(img, 7, 8, 6, 4, col, 0.9)
		&"prop_bamboo_tall":
			for bx: int in [6, 10, 14]:
				_draw_line(img, bx, 3, bx, 17, col, 1.1)
				_draw_line(img, bx - 1, 8, bx + 1, 8, paper, 0.8)
				_draw_line(img, bx - 1, 13, bx + 1, 13, paper, 0.8)
		&"prop_tea_bush", &"prop_moss_tuft":
			_draw_circle(img, 10, 12, 4.2, col)
			_draw_circle(img, 6, 13, 2.6, col)
			_draw_circle(img, 14, 13, 2.6, col)
		&"prop_fern_cluster", &"prop_withered_reeds":
			_draw_line(img, 10, 16, 4, 8, col, 1.0)
			_draw_line(img, 10, 16, 10, 5, col, 1.1)
			_draw_line(img, 10, 16, 16, 8, col, 1.0)
		&"prop_lotus_cluster":
			_draw_circle(img, 8, 13, 3.6, Color(0.18, 0.56, 0.34, 1.0))
			_draw_circle(img, 13, 12, 2.8, Color(0.18, 0.56, 0.34, 1.0))
			_draw_circle(img, 11, 9, 2.4, col)
		&"arch_torii_grand", &"arch_torii_small":
			_draw_line(img, 3, 5, 17, 5, col, 1.5)
			_draw_line(img, 4, 8, 16, 8, col, 1.1)
			_draw_line(img, 6, 5, 6, 17, col, 1.3)
			_draw_line(img, 14, 5, 14, 17, col, 1.3)
			_fill_rect(img, 9, 5, 11, 9, gold)
		&"arch_pavilion", &"arch_shrine_hall", &"prop_chozuya":
			_draw_line(img, 3, 9, 10, 4, paper, 1.3)
			_draw_line(img, 10, 4, 17, 9, paper, 1.3)
			_draw_line(img, 3, 9, 17, 9, col, 1.2)
			_draw_line(img, 6, 9, 6, 16, col, 1.1)
			_draw_line(img, 14, 9, 14, 16, col, 1.1)
			_draw_line(img, 4, 16, 16, 16, gold, 1.0)
		&"arch_machiya", &"arch_tea_house":
			_draw_line(img, 3, 8, 10, 4, paper, 1.2)
			_draw_line(img, 10, 4, 17, 8, paper, 1.2)
			_fill_rect(img, 5, 8, 15, 16, col_soft)
			_draw_line(img, 5, 8, 15, 8, col, 1.1)
			_fill_rect(img, 8, 10, 12, 14, gold)
		&"arch_watchtower":
			_draw_line(img, 5, 7, 10, 3, paper, 1.2)
			_draw_line(img, 10, 3, 15, 7, paper, 1.2)
			_fill_rect(img, 7, 7, 13, 11, col_soft)
			_draw_line(img, 4, 11, 16, 11, gold, 1.1)
			_fill_rect(img, 6, 11, 14, 17, col)
		&"arch_dobei_wall", &"arch_dobei_corner":
			_draw_line(img, 3, 8, 17, 8, paper, 1.4)
			_fill_rect(img, 4, 9, 16, 15, col_soft)
			_draw_line(img, 4, 15, 16, 15, col, 1.2)
			if prefab_id == &"arch_dobei_corner":
				_draw_line(img, 10, 8, 10, 16, gold, 1.2)
		&"arch_bamboo_fence":
			for fx: int in [5, 8, 11, 14]:
				_draw_line(img, fx, 6, fx, 16, col, 1.0)
			_draw_line(img, 4, 9, 16, 9, gold, 0.9)
			_draw_line(img, 4, 13, 16, 13, gold, 0.9)
		&"prop_ema_rack", &"prop_jizo_shrine":
			_draw_line(img, 4, 6, 16, 6, paper, 1.2)
			_draw_line(img, 6, 6, 6, 16, col, 1.1)
			_draw_line(img, 14, 6, 14, 16, col, 1.1)
			_fill_rect(img, 8, 9, 12, 13, gold)
		&"prop_war_banner":
			_draw_line(img, 7, 3, 7, 17, paper, 1.2)
			_fill_rect(img, 8, 5, 14, 13, col)
			_fill_rect(img, 10, 7, 12, 9, gold)
		&"prop_crates_barrels":
			_fill_rect(img, 4, 9, 10, 16, col)
			_fill_rect(img, 11, 10, 16, 16, col_soft)
			_draw_line(img, 11, 12, 16, 12, gold, 0.9)
			_fill_rect(img, 6, 5, 11, 9, paper)
		&"prop_wooden_boat":
			_draw_line(img, 3, 11, 7, 15, col, 1.3)
			_draw_line(img, 7, 15, 13, 15, col, 1.3)
			_draw_line(img, 13, 15, 17, 11, col, 1.3)
			_draw_line(img, 3, 11, 17, 11, paper, 1.0)
			_draw_circle(img, 15, 8, 1.6, gold)
		&"terrace_high":
			_fill_rect(img, 4, 8, 16, 16, col_soft)
			_draw_line(img, 4, 8, 16, 8, gold, 1.2)
			_draw_line(img, 4, 8, 4, 16, col, 1.0)
			_draw_line(img, 16, 8, 16, 16, col, 1.0)
			_draw_line(img, 6, 5, 14, 5, paper, 0.9)
		&"wood_bridge":
			_draw_line(img, 3, 10, 17, 10, col, 1.3)
			_draw_line(img, 3, 7, 17, 7, gold, 0.9)
			for bx: int in [5, 10, 15]:
				_draw_line(img, bx, 7, bx, 16, col, 1.0)
		&"stone_ramp":
			_draw_line(img, 4, 15, 16, 5, gold, 1.2)
			_draw_line(img, 4, 15, 16, 15, col, 1.0)
			_draw_line(img, 16, 5, 16, 15, col, 1.0)
			_draw_line(img, 8, 12, 16, 12, col_soft, 0.9)
			_draw_line(img, 12, 9, 16, 9, col_soft, 0.9)
		&"water_pool", &"shallow_puddle":
			_draw_line(img, 4, 9, 8, 7, col, 1.1)
			_draw_line(img, 8, 7, 12, 9, col, 1.1)
			_draw_line(img, 12, 9, 16, 7, col, 1.1)
			_draw_line(img, 4, 13, 8, 11, paper, 0.95)
			_draw_line(img, 8, 11, 12, 13, paper, 0.95)
			_draw_line(img, 12, 13, 16, 11, paper, 0.95)
		&"grip_island":
			_draw_circle(img, 10, 11, 5.2, col_soft)
			_draw_circle(img, 10, 10, 3.6, col)
			_draw_circle(img, 9, 9, 1.3, paper)
		&"tall_grass", &"reed_patch":
			_draw_line(img, 6, 16, 5, 7, col, 1.0)
			_draw_line(img, 10, 16, 10, 5, col, 1.1)
			_draw_line(img, 14, 16, 15, 8, col, 1.0)
			if prefab_id == &"reed_patch":
				_draw_circle(img, 10, 5, 1.4, paper)
		&"maple_tree", &"weeping_willow", &"sakura_bush":
			_draw_line(img, 10, 11, 10, 17, Color(0.55, 0.40, 0.28, 1.0), 1.3)
			_draw_circle(img, 10, 8, 4.3, col)
			_draw_circle(img, 7, 9, 2.5, col)
			_draw_circle(img, 13, 9, 2.5, col)
		&"bamboo_grove":
			for bx: int in [6, 10, 14]:
				_draw_line(img, bx, 4, bx, 17, col, 1.1)
				_draw_line(img, bx - 1, 9, bx + 1, 9, paper, 0.8)
				_draw_line(img, bx - 1, 13, bx + 1, 13, paper, 0.8)
		&"noren_curtain", &"shide_rope":
			_draw_line(img, 3, 5, 17, 5, gold, 1.2)
			for cx: int in [5, 8, 11, 14]:
				_draw_line(img, cx, 6, cx, 14 if prefab_id == &"noren_curtain" else 12, col, 1.2)
		&"flower_patch":
			_draw_circle(img, 7, 9, 2.0, col)
			_draw_circle(img, 13, 8, 2.0, col)
			_draw_circle(img, 10, 13, 2.0, col)
			_draw_circle(img, 10, 10, 1.2, gold)
		&"wind_chime":
			_draw_line(img, 10, 3, 10, 6, gold, 1.0)
			_draw_circle(img, 10, 8, 2.8, col)
			_draw_line(img, 10, 11, 10, 16, Color(0.92, 0.28, 0.22, 1.0), 1.4)
		&"dry_leaves":
			_draw_circle(img, 7, 13, 2.1, col)
			_draw_circle(img, 12, 12, 2.2, col)
			_draw_circle(img, 10, 9, 1.8, gold)
		&"firefly_swarm":
			_draw_circle(img, 6, 7, 1.6, col)
			_draw_circle(img, 13, 6, 1.4, paper)
			_draw_circle(img, 11, 13, 1.7, col)
			_draw_circle(img, 7, 14, 1.1, gold)
		&"trigger_zone_box":
			_fill_rect(img, 4, 4, 16, 16, col_soft)
			_draw_line(img, 4, 4, 15, 4, col, 1.1)
			_draw_line(img, 4, 15, 15, 15, col, 1.1)
			_draw_line(img, 4, 4, 4, 15, col, 1.1)
			_draw_line(img, 15, 4, 15, 15, col, 1.1)
			_draw_circle(img, 10, 10, 1.5, paper)
		&"trigger_zone_circle":
			_draw_circle(img, 10, 10, 5.4, col_soft)
			_draw_circle(img, 10, 10, 5.2, col)
			_draw_circle(img, 10, 10, 3.5, bg)
			_draw_circle(img, 10, 10, 1.4, paper)
		&"spawn_a", &"spawn_b", &"ffa_spawn":
			_draw_circle(img, 10, 10, 5.0, col_soft)
			_draw_line(img, 10, 4, 10, 16, col, 1.2)
			_draw_line(img, 4, 10, 16, 10, col, 1.2)
			_draw_circle(img, 10, 10, 2.0, paper)
		&"altar_anchor":
			_draw_circle(img, 10, 10, 5.6, col_soft)
			_draw_line(img, 10, 4, 16, 10, gold, 1.1)
			_draw_line(img, 16, 10, 10, 16, gold, 1.1)
			_draw_line(img, 10, 16, 4, 10, gold, 1.1)
			_draw_line(img, 4, 10, 10, 4, gold, 1.1)
		&"item_anchor":
			_draw_line(img, 10, 4, 14, 10, col, 1.2)
			_draw_line(img, 14, 10, 10, 16, col, 1.2)
			_draw_line(img, 10, 16, 6, 10, col, 1.2)
			_draw_line(img, 6, 10, 10, 4, col, 1.2)
			_draw_circle(img, 10, 10, 1.5, gold)
		&"patrol_anchor":
			_draw_line(img, 5, 15, 10, 5, col, 1.2)
			_draw_line(img, 10, 5, 15, 15, col, 1.2)
			_draw_line(img, 7, 12, 13, 12, gold, 1.0)
		_:
			_draw_circle(img, 10, 10, 4.5, col)

	# Crisp 2px accent bottom strip for instant category readability on icon-only palette tiles
	_fill_rect(img, 2, 17, 18, 19, Color(col.r, col.g, col.b, 0.88))

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex

## Returns a crisp 28x28 upscaled icon texture for icon-only grid tiles in the Asset Palette.
static func get_prefab_tile_icon(prefab_id: StringName, accent: Color = Color(0.95, 0.80, 0.36), size_px: int = 28) -> ImageTexture:
	var key := StringName("prefab_tile_%d_%s" % [size_px, String(prefab_id)])
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var base_tex: ImageTexture = get_prefab_icon(prefab_id, accent)
	var src_img: Image = base_tex.get_image()
	if src_img == null:
		return base_tex
	var big_img: Image = src_img.duplicate() as Image
	big_img.resize(size_px, size_px, Image.INTERPOLATE_BILINEAR)
	var out_tex := ImageTexture.create_from_image(big_img)
	_cache[key] = out_tex
	return out_tex

static func clear_cache() -> void:
	_cache.clear()

static func _blend_px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	var dst: Color = img.get_pixel(x, y)
	var a: float = clampf(col.a, 0.0, 1.0)
	var out_a: float = a + dst.a * (1.0 - a)
	if out_a <= 0.0001:
		return
	var r: float = (col.r * a + dst.r * dst.a * (1.0 - a)) / out_a
	var g: float = (col.g * a + dst.g * dst.a * (1.0 - a)) / out_a
	var b: float = (col.b * a + dst.b * dst.a * (1.0 - a)) / out_a
	img.set_pixel(x, y, Color(r, g, b, out_a))

static func _fill_rect(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
	for y in range(y0, y1):
		for x in range(x0, x1):
			_blend_px(img, x, y, col)

static func _draw_circle(img: Image, cx: float, cy: float, radius: float, col: Color) -> void:
	var x0: int = maxi(0, int(floor(cx - radius - 1.0)))
	var y0: int = maxi(0, int(floor(cy - radius - 1.0)))
	var x1: int = mini(img.get_width() - 1, int(ceil(cx + radius + 1.0)))
	var y1: int = mini(img.get_height() - 1, int(ceil(cy + radius + 1.0)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d: float = Vector2(float(x) - cx, float(y) - cy).length()
			var cov: float = clampf(radius + 0.5 - d, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, x, y, Color(col.r, col.g, col.b, col.a * cov))

static func _draw_line(img: Image, x0: float, y0: float, x1: float, y1: float, col: Color, thickness: float = 1.0) -> void:
	var p0 := Vector2(x0, y0)
	var p1 := Vector2(x1, y1)
	var seg := p1 - p0
	var len_sq: float = maxf(0.0001, seg.length_squared())
	var pad: float = thickness + 1.0
	var min_x: int = maxi(0, int(floor(minf(x0, x1) - pad)))
	var min_y: int = maxi(0, int(floor(minf(y0, y1) - pad)))
	var max_x: int = mini(img.get_width() - 1, int(ceil(maxf(x0, x1) + pad)))
	var max_y: int = mini(img.get_height() - 1, int(ceil(maxf(y0, y1) + pad)))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var p := Vector2(float(x), float(y))
			var t: float = clampf((p - p0).dot(seg) / len_sq, 0.0, 1.0)
			var d: float = p.distance_to(p0 + seg * t)
			var cov: float = clampf(thickness * 0.65 + 0.5 - d, 0.0, 1.0)
			if cov > 0.0:
				_blend_px(img, x, y, Color(col.r, col.g, col.b, col.a * cov))
