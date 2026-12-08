class_name UISumieArt
extends RefCounted

## Dual-tier CJK typography loader, Sumi-e palette constants, and procedural 2D vector
## weapon/seal/ornament drawing routines for Shadow Blade UI.

const INK_DEEP := Color(0.055, 0.065, 0.088, 0.94)
const INK_PANEL := Color(0.082, 0.095, 0.122, 0.90)
const INK_ELEVATED := Color(0.115, 0.132, 0.165, 0.94)
const INK_HOVER := Color(0.165, 0.185, 0.225, 0.96)
const PAPER_WHITE := Color(0.93, 0.90, 0.83, 1.0)
const PAPER_WARM := Color(0.85, 0.81, 0.72, 1.0)
const MIST_GRAY := Color(0.58, 0.63, 0.68, 1.0)
const MIST_DIM := Color(0.38, 0.42, 0.47, 0.85)
const VERMILION := Color(0.84, 0.26, 0.20, 1.0)
const VERMILION_BRIGHT := Color(0.98, 0.36, 0.28, 1.0)
const VERMILION_DARK := Color(0.48, 0.12, 0.10, 0.95)
const GOLD := Color(0.84, 0.70, 0.42, 1.0)
const GOLD_BRIGHT := Color(0.98, 0.86, 0.56, 1.0)
const GOLD_DIM := Color(0.54, 0.45, 0.28, 0.85)
const CYAN := Color(0.34, 0.78, 0.88, 1.0)
const CYAN_BRIGHT := Color(0.54, 0.92, 0.98, 1.0)
const CYAN_DARK := Color(0.14, 0.36, 0.44, 0.92)

static var _cached_body_font: Font = null
static var _cached_bold_font: Font = null
static var _cached_display_font: Font = null
static var _fonts_loaded: bool = false
static var _panel_shader: Shader = null

static func get_panel_shader() -> Shader:
	if _panel_shader == null and ResourceLoader.exists("res://shaders/ui_ink_panel.gdshader"):
		_panel_shader = load("res://shaders/ui_ink_panel.gdshader") as Shader
	return _panel_shader

static func ensure_fonts_loaded() -> void:
	if _fonts_loaded:
		return
	_fonts_loaded = true
	_cached_body_font = _load_first_font([
		"res://assets/fonts/NotoSansSC-Regular.ttf",
		"res://assets/fonts/cjk_font.ttf",
		"res://assets/fonts/cjk_font.ttc",
		"C:/Windows/Fonts/msyh.ttc",
		"C:/Windows/Fonts/simhei.ttf",
		"/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
	])
	_cached_bold_font = _load_first_font([
		"res://assets/fonts/NotoSansSC-Bold.ttf",
		"C:/Windows/Fonts/msyhbd.ttc",
		"C:/Windows/Fonts/simhei.ttf",
		"/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
	])
	if _cached_bold_font == null and _cached_body_font != null:
		var fv := FontVariation.new()
		fv.base_font = _cached_body_font
		fv.variation_embolden = 0.28
		_cached_bold_font = fv

	# Calligraphy / Serif display font for titles, Hanko seals, and slash banners
	_cached_display_font = _load_first_font([
		"res://assets/fonts/TitleCalligraphy.ttf",
		"res://assets/fonts/NotoSerifSC-Bold.ttf",
		"C:/Windows/Fonts/STXINGKA.TTF",
		"C:/Windows/Fonts/STKAITI.TTF",
		"C:/Windows/Fonts/simkai.ttf",
		"C:/Windows/Fonts/STZHONGS.TTF",
		"C:/Windows/Fonts/simsun.ttc",
		"/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc",
	])
	if _cached_display_font == null:
		_cached_display_font = _cached_bold_font if _cached_bold_font != null else _cached_body_font

static func get_body_font() -> Font:
	ensure_fonts_loaded()
	return _cached_body_font

static func get_bold_font() -> Font:
	ensure_fonts_loaded()
	return _cached_bold_font if _cached_bold_font != null else _cached_body_font

static func get_display_font() -> Font:
	ensure_fonts_loaded()
	return _cached_display_font if _cached_display_font != null else get_bold_font()

static func _load_first_font(candidates: Array[String]) -> Font:
	for p: String in candidates:
		if p.begins_with("res://"):
			if ResourceLoader.exists(p):
				var res := load(p) as Font
				if res != null:
					return res
		elif FileAccess.file_exists(p):
			var ff := FontFile.new()
			if ff.load_dynamic_font(p) == OK:
				return ff
	return null

static func get_weapon_short_tag(wid: StringName) -> String:
	match wid:
		&"straight": return "直飞 · 疾风贯针"
		&"curve": return "绕障 · 满月钩杀"
		&"ricochet": return "折射 · 五折镜影"
		&"boomerang": return "往返 · 滞空旋斩"
		&"spread": return "扇形 · 聚束连射"
		&"wire": return "连丝 · 影索飞钩"
		&"split": return "裂刃 · 六刃星爆"
		&"pincer": return "双弧 · 八字锁剪"
		&"heavy": return "不可格挡 · 破阵狂轮"
		&"delay": return "悬停 · 三星悬阵"
		&"smoke": return "墨雾 · 泼墨影袭"
		&"meteor": return "高抛 · 陨星天坠"
		_: return "忍具"

static func get_map_short_badge(map_id: StringName) -> String:
	match map_id:
		MapDefinition.MAP_CRESCENT_SHRINE: return "经典方院 · 外墙反光"
		MapDefinition.MAP_SHOJI_MANOR: return "和室纸门 · 一击破障"
		MapDefinition.MAP_ABYSS_BRIDGES: return "悬空三桥 · 无墙暗江"
		MapDefinition.MAP_FROZEN_LAKE: return "真圆冰湖 · 惯性滑行"
		MapDefinition.MAP_GALE_CANYON: return "红岩裂谷 · 朔风偏镖"
		_: return "暗黑水墨"

static func get_map_theme_color(map_id: StringName) -> Color:
	match map_id:
		MapDefinition.MAP_CRESCENT_SHRINE: return GOLD
		MapDefinition.MAP_SHOJI_MANOR: return Color(0.95, 0.72, 0.36, 1.0)
		MapDefinition.MAP_ABYSS_BRIDGES: return Color(0.36, 0.76, 0.88, 1.0)
		MapDefinition.MAP_FROZEN_LAKE: return Color(0.56, 0.88, 1.0, 1.0)
		MapDefinition.MAP_GALE_CANYON: return Color(0.92, 0.44, 0.28, 1.0)
		_: return GOLD

static func make_ink_material(mode: int, top_col: Color, bot_col: Color, accent: Color, grain: float = 0.04) -> ShaderMaterial:
	var sh := get_panel_shader()
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("mode", mode)
	mat.set_shader_parameter("ink_top", top_col)
	mat.set_shader_parameter("ink_bottom", bot_col)
	mat.set_shader_parameter("accent_color", accent)
	mat.set_shader_parameter("grain_strength", grain)
	mat.set_shader_parameter("reveal", 1.0)
	return mat

static func make_flat_box(
	bg_col: Color,
	border_col: Color,
	pad_x: int = 16,
	pad_y: int = 12,
	border_w: int = 1,
	left_accent_w: int = -1,
	radius: int = 2
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.border_width_right = border_w
	sb.border_width_left = left_accent_w if left_accent_w >= 0 else border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

## Draws crisp anti-aliased procedural 2D vector silhouette for any of the 11 weapons!
static func draw_weapon_glyph(canvas: CanvasItem, wid: StringName, c: Vector2, r: float, col: Color, outline: Color = Color(0.04, 0.05, 0.07, 0.9)) -> void:
	var lw: float = maxf(1.2, r * 0.13)
	match wid:
		&"straight":
			# Classic 4-point needle shuriken + center ring
			var pts := PackedVector2Array()
			for i in range(8):
				var ang: float = float(i) * PI * 0.25 - PI * 0.25
				var rad: float = r * (0.98 if i % 2 == 0 else 0.28)
				pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			canvas.draw_colored_polygon(pts, col)
			canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), outline, lw * 0.8, true)
			canvas.draw_circle(c, r * 0.17, outline)
		&"curve":
			# Sweeping crescent moon blade
			var outer := PackedVector2Array()
			var inner := PackedVector2Array()
			var steps: int = 14
			for i in range(steps + 1):
				var t: float = float(i) / float(steps)
				var a: float = lerpf(-PI * 0.72, PI * 0.58, t)
				outer.append(c + Vector2(cos(a), sin(a)) * r * 0.92)
			for i in range(steps, -1, -1):
				var t: float = float(i) / float(steps)
				var a: float = lerpf(-PI * 0.72, PI * 0.58, t)
				var bulge: float = sin(t * PI)
				var rr: float = lerpf(r * 0.90, r * 0.36, bulge)
				inner.append(c + Vector2(cos(a), sin(a)) * rr + Vector2(r * 0.14, 0.0))
			var poly := outer + inner
			canvas.draw_colored_polygon(poly, col)
			canvas.draw_arc(c, r * 0.98, -PI * 0.85, -PI * 0.15, 10, Color(col.r, col.g, col.b, 0.45), lw * 0.9, true)
		&"ricochet":
			# Triangular 3-blade prism shuriken + sharp bounce Z spark
			var pts := PackedVector2Array()
			for i in range(6):
				var ang: float = float(i) * PI / 3.0 - PI * 0.5
				var rad: float = r * (0.94 if i % 2 == 0 else 0.34)
				pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			canvas.draw_colored_polygon(pts, col)
			canvas.draw_circle(c, r * 0.18, outline)
			var zig := PackedVector2Array([
				c + Vector2(-r * 0.92, r * 0.65),
				c + Vector2(-r * 0.25, r * 0.85),
				c + Vector2(r * 0.35, r * 0.48),
				c + Vector2(r * 0.92, r * 0.78),
			])
			canvas.draw_polyline(zig, Color(col.r, col.g, col.b, 0.65), lw * 0.85, true)
		&"boomerang":
			# Twin-arm curved wing boomerang + subtle return arc
			var poly := PackedVector2Array([
				c + Vector2(-r * 0.88, -r * 0.32),
				c + Vector2(-r * 0.12, -r * 0.76),
				c + Vector2(r * 0.88, -r * 0.12),
				c + Vector2(r * 0.62, r * 0.20),
				c + Vector2(-r * 0.04, -r * 0.30),
				c + Vector2(-r * 0.62, r * 0.12),
			])
			canvas.draw_colored_polygon(poly, col)
			canvas.draw_arc(c + Vector2(0.0, r * 0.18), r * 0.56, 0.25, PI - 0.25, 12, Color(col.r, col.g, col.b, 0.65), lw * 0.95, true)
		&"spread":
			# 3 fanned throwing needles
			for idx: int in [-1, 0, 1]:
				var ang: float = -PI * 0.5 + float(idx) * 0.44
				var d := Vector2(cos(ang), sin(ang))
				var perp := Vector2(-d.y, d.x)
				var base_p := c + Vector2(0.0, r * 0.58)
				var tip := base_p + d * (r * 1.48)
				var mid := base_p + d * (r * 0.55)
				var dart := PackedVector2Array([
					tip,
					mid + perp * (r * 0.17),
					base_p,
					mid - perp * (r * 0.17),
				])
				canvas.draw_colored_polygon(dart, col)
		&"wire":
			# Kunai blade + coiled metallic tether line
			var blade := PackedVector2Array([
				c + Vector2(r * 0.88, -r * 0.72),
				c + Vector2(r * 0.22, r * 0.12),
				c + Vector2(-r * 0.08, -r * 0.04),
				c + Vector2(r * 0.06, -r * 0.36),
			])
			canvas.draw_colored_polygon(blade, col)
			var wire_pts := PackedVector2Array([
				c + Vector2(-r * 0.06, 0.0),
				c + Vector2(-r * 0.42, r * 0.28),
				c + Vector2(-r * 0.15, r * 0.68),
				c + Vector2(-r * 0.78, r * 0.78),
				c + Vector2(-r * 0.86, r * 0.34),
			])
			canvas.draw_polyline(wire_pts, Color(col.r, col.g, col.b, 0.88), lw * 0.95, true)
			canvas.draw_arc(c + Vector2(-r * 0.52, r * 0.45), r * 0.22, 0.0, TAU, 12, col, lw * 0.85, true)
		&"split":
			# Crossed 4-way diamond core + 4 outer chevron bursts
			var core := PackedVector2Array([
				c + Vector2(0.0, -r * 0.52),
				c + Vector2(r * 0.52, 0.0),
				c + Vector2(0.0, r * 0.52),
				c + Vector2(-r * 0.52, 0.0),
			])
			canvas.draw_colored_polygon(core, col)
			canvas.draw_circle(c, r * 0.16, outline)
			for i in range(4):
				var a: float = float(i) * PI * 0.5
				var d := Vector2(cos(a), sin(a))
				var p := Vector2(-d.y, d.x)
				var tip := c + d * (r * 0.98)
				var ch := PackedVector2Array([
					tip - d * (r * 0.30) + p * (r * 0.24),
					tip,
					tip - d * (r * 0.30) - p * (r * 0.24),
				])
				canvas.draw_polyline(ch, col, lw * 1.05, true)
		&"pincer":
			# Twin mirrored crescent pincers closing inward
			for side: float in [-1.0, 1.0]:
				var arc_pts := PackedVector2Array()
				var steps: int = 10
				for i in range(steps + 1):
					var t: float = float(i) / float(steps)
					var a: float = lerpf(-PI * 0.58, PI * 0.58, t)
					var px: float = side * (r * 0.22 + cos(a) * r * 0.66)
					var py: float = sin(a) * r * 0.86
					arc_pts.append(c + Vector2(px, py))
				canvas.draw_polyline(arc_pts, col, lw * 1.85, true)
			# Golden X convergence spark at top
			var xc := c + Vector2(0.0, -r * 0.15)
			canvas.draw_line(xc + Vector2(-r * 0.22, -r * 0.22), xc + Vector2(r * 0.22, r * 0.22), GOLD_BRIGHT, lw * 0.9, true)
			canvas.draw_line(xc + Vector2(r * 0.22, -r * 0.22), xc + Vector2(-r * 0.22, r * 0.22), GOLD_BRIGHT, lw * 0.9, true)
		&"heavy":
			# Menacing 4-curved-scythe Fuma windmill shuriken
			for i in range(4):
				var a: float = float(i) * PI * 0.5 - 0.3
				var d := Vector2(cos(a), sin(a))
				var p := Vector2(-d.y, d.x)
				var blade := PackedVector2Array([
					c + d * (r * 0.20) - p * (r * 0.12),
					c + d * (r * 0.72) + p * (r * 0.28),
					c + d * (r * 1.02) - p * (r * 0.18),
					c + d * (r * 0.42) - p * (r * 0.28),
				])
				canvas.draw_colored_polygon(blade, col)
			canvas.draw_circle(c, r * 0.26, outline)
			canvas.draw_arc(c, r * 0.28, 0.0, TAU, 16, col, lw, true)
		&"delay":
			# 3 hovering talisman darts in a triangular lock-on formation
			var offsets: Array[Vector2] = [
				Vector2(0.0, -r * 0.58),
				Vector2(-r * 0.56, r * 0.46),
				Vector2(r * 0.56, r * 0.46),
			]
			canvas.draw_polyline(PackedVector2Array([c + offsets[0], c + offsets[1], c + offsets[2], c + offsets[0]]), Color(col.r, col.g, col.b, 0.42), lw * 0.7, true)
			for off: Vector2 in offsets:
				var p0 := c + off
				var d := (-off).normalized()
				var perp := Vector2(-d.y, d.x)
				var tri := PackedVector2Array([
					p0 + d * (r * 0.34),
					p0 - d * (r * 0.26) + perp * (r * 0.20),
					p0 - d * (r * 0.26) - perp * (r * 0.20),
				])
				canvas.draw_colored_polygon(tri, col)
		&"smoke":
			# Kunai emerging from layered ink smoke rings
			canvas.draw_circle(c + Vector2(-r * 0.28, r * 0.28), r * 0.42, Color(col.r, col.g, col.b, 0.30))
			canvas.draw_circle(c + Vector2(r * 0.18, r * 0.34), r * 0.34, Color(col.r, col.g, col.b, 0.38))
			canvas.draw_arc(c + Vector2(-r * 0.28, r * 0.28), r * 0.42, 0.0, TAU, 14, Color(col.r, col.g, col.b, 0.72), lw * 0.85, true)
			var kunai := PackedVector2Array([
				c + Vector2(r * 0.86, -r * 0.82),
				c + Vector2(r * 0.36, -r * 0.06),
				c + Vector2(-r * 0.06, -r * 0.06),
				c + Vector2(r * 0.04, -r * 0.44),
			])
			canvas.draw_colored_polygon(kunai, col)
		&"meteor":
			# Plunging heavy meteor tremor blade + concentric ground impact shockwave rings!
			var base_y: float = c.y + r * 0.48
			# Ground shockwave ellipses
			for sc_r: float in [0.92, 0.56]:
				var ring_pts := PackedVector2Array()
				for si in range(17):
					var a: float = float(si) * TAU / 16.0
					ring_pts.append(Vector2(c.x + cos(a) * r * sc_r, base_y + sin(a) * r * sc_r * 0.36))
				canvas.draw_polyline(ring_pts, Color(col.r, col.g, col.b, 0.85 if sc_r < 0.7 else 0.50), lw * (1.05 if sc_r < 0.7 else 0.85), true)
			# Plunging tri-fin tremor spike tilted down into impact point
			var tip_pt := Vector2(c.x - r * 0.04, base_y + r * 0.02)
			var meteor_poly := PackedVector2Array([
				tip_pt,
				c + Vector2(-r * 0.30, -r * 0.26),
				c + Vector2(r * 0.28, -r * 0.90),
				c + Vector2(r * 0.48, -r * 0.66),
				c + Vector2(r * 0.26, -r * 0.06),
			])
			canvas.draw_colored_polygon(meteor_poly, col)
			canvas.draw_polyline(meteor_poly + PackedVector2Array([meteor_poly[0]]), outline, lw * 0.75, true)
			# Impact ember rays
			for rx: float in [-0.66, 0.68]:
				canvas.draw_line(
					Vector2(c.x + rx * r * 0.45, base_y - r * 0.06),
					Vector2(c.x + rx * r * 0.92, base_y - r * 0.30),
					GOLD_BRIGHT,
					lw * 0.9,
					true
				)
		_:
			# Katana fallback
			var k := PackedVector2Array([
				c + Vector2(-r * 0.85, r * 0.72),
				c + Vector2(r * 0.88, -r * 0.78),
				c + Vector2(r * 0.66, -r * 0.38),
				c + Vector2(-r * 0.66, r * 0.84),
			])
			canvas.draw_colored_polygon(k, col)
