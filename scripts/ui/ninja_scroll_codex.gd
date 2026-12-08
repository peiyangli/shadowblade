class_name NinjaScrollCodex
extends Control

## 《影流秘卷》— Shadow Blade Ninja Martial Scroll-Book Codex (左图右史 · 古旧草纸版)
## - Authentic aged straw-paper scroll with vertical protruding chapter bookmarks (竖排书耳)
## - Left-page animated Sumi-e tactical diagrams + Right-page player-centric practical guide
## - Smooth pseudo-3D center-spine page-flip fold animation + dog-ear curl corners + mouse wheel + paper rustle SFX
## - 5 Chapters, 17 Spreads (including 1 dedicated spread for every one of the 12 ranged shurikens!)

signal closed
signal sfx_click

const INK_BG_DIM := Color(0.016, 0.018, 0.026, 0.74)
const STRAW_PAPER_BASE := Color(0.855, 0.778, 0.612, 0.99)
const STRAW_PAPER_BACK := Color(0.785, 0.695, 0.520, 0.98)
const SCROLL_BROCADE := Color(0.210, 0.160, 0.118, 0.99)

const INK_TITLE := Color(0.105, 0.082, 0.062, 1.0)
const INK_BODY := Color(0.185, 0.145, 0.105, 1.0)
const INK_MUTED := Color(0.375, 0.305, 0.220, 1.0)
const IVORY_LIGHT := Color(0.96, 0.92, 0.82, 1.0)

const GOLD := Color(0.56, 0.36, 0.11, 1.0)
const GOLD_BRIGHT := Color(0.64, 0.39, 0.09, 1.0)
const VERMILION := Color(0.68, 0.15, 0.11, 1.0)
const VERMILION_BRIGHT := Color(0.78, 0.19, 0.13, 1.0)
const CYAN := Color(0.12, 0.37, 0.45, 1.0)
const JADE_INK := Color(0.18, 0.42, 0.25, 1.0)

## Chapter metadata: 5 chapters, 17 total pages
const CHAPTERS: Array[Dictionary] = [
	{"id": &"basics", "title": "壹 · 键位身法", "tab": "壹\n身法", "seal": "步", "first_page": 0, "accent": CYAN},
	{"id": &"katana", "title": "贰 · 影流刀法", "tab": "贰\n刀法", "seal": "刃", "first_page": 1, "accent": GOLD_BRIGHT},
	{"id": &"dart_rules", "title": "叁 · 暗器总纲", "tab": "叁\n总纲", "seal": "镖", "first_page": 2, "accent": GOLD},
	{"id": &"shurikens", "title": "肆 · 十二镖谱", "tab": "肆\n镖谱", "seal": "器", "first_page": 3, "accent": VERMILION},
	{"id": &"lore", "title": "伍 · 江湖秘录", "tab": "伍\n秘录", "seal": "秘", "first_page": 15, "accent": JADE_INK},
]

## All 12 shurikens in curated order (1 full Left-Illustration + Right-Guide spread each)
const WEAPON_ORDER: Array[StringName] = [
	&"straight",
	&"curve",
	&"ricochet",
	&"boomerang",
	&"spread",
	&"wire",
	&"split",
	&"pincer",
	&"heavy",
	&"delay",
	&"smoke",
	&"meteor",
]

var _dim: ColorRect
var _scroll_stage: Control
var _left_roller: Control
var _right_roller: Control
var _paper_clip: Control
var _paper_host: Control
var _bookmarks_col: VBoxContainer
var _spread_clip: Control
var _left_illus: CodexIllustrationCanvas
var _right_page_box: VBoxContainer
var _flip_overlay: PageFlipLeafOverlay
var _header_seal: UISumieWidgets.HankoSeal
var _header_page_lbl: Label
var _header_counter_lbl: Label
var _weapon_strip_row: HBoxContainer
var _page_dots_row: HBoxContainer
var _btn_prev: Button
var _btn_next: Button
var _corner_prev_btn: Button
var _corner_next_btn: Button
var _chapter_btns: Array[Button] = []
var _weapon_quick_btns: Array[Button] = []
var _page_dot_btns: Array[Button] = []
var _page_turn_player: AudioStreamPlayer

var _pages: Array[Dictionary] = []
var _current_page: int = 0
var _flip_tween: Tween = null
var _unroll_tween: Tween = null
var _open_amount: float = 1.0
var _is_closing: bool = false
var _stage_w: float = 1160.0
var _stage_h: float = 676.0
var _weapon_cache: Dictionary = {}


# ------------------------------------------------------------------------------
# Custom Procedural Scroll Roller Rod (Left / Right Lacquer Wood + Gold Caps)
# ------------------------------------------------------------------------------
class ScrollRollerRod extends Control:
	var is_right_side: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 2.0 or h <= 20.0:
			return
		var cap_h: float = 24.0
		var rod_x: float = 3.0
		var rod_w: float = w - 6.0

		var sh_x: float = -7.0 if is_right_side else w - 1.0
		draw_rect(Rect2(sh_x, cap_h, 8.0, h - cap_h * 2.0), Color(0.0, 0.0, 0.0, 0.34))

		var body_rect := Rect2(rod_x, cap_h - 2.0, rod_w, h - (cap_h - 2.0) * 2.0)
		draw_rect(body_rect, Color(0.11, 0.07, 0.055, 1.0))
		draw_rect(Rect2(rod_x + rod_w * 0.16, body_rect.position.y, rod_w * 0.28, body_rect.size.y), Color(0.24, 0.15, 0.11, 0.92))
		draw_rect(Rect2(rod_x + rod_w * 0.24, body_rect.position.y, rod_w * 0.10, body_rect.size.y), Color(0.42, 0.29, 0.20, 0.55))
		draw_rect(Rect2(rod_x + rod_w * 0.72, body_rect.position.y, rod_w * 0.28, body_rect.size.y), Color(0.05, 0.03, 0.025, 0.85))
		draw_rect(body_rect, Color(0.55, 0.44, 0.26, 0.45), false, 1.0)

		for cy: float in [cap_h + 28.0, h - cap_h - 34.0]:
			draw_rect(Rect2(rod_x - 1.0, cy, rod_w + 2.0, 6.0), Color(0.68, 0.18, 0.15, 0.96))
			draw_line(Vector2(rod_x - 1.0, cy + 1.0), Vector2(rod_x + rod_w + 1.0, cy + 1.0), Color(0.95, 0.48, 0.36, 0.65), 1.0)

		_draw_end_cap(Rect2(0.0, 0.0, w, cap_h), true)
		_draw_end_cap(Rect2(0.0, h - cap_h, w, cap_h), false)

	func _draw_end_cap(r: Rect2, is_top: bool) -> void:
		draw_rect(r, Color(0.52, 0.41, 0.22, 1.0))
		draw_rect(Rect2(r.position.x + r.size.x * 0.18, r.position.y, r.size.x * 0.28, r.size.y), Color(0.86, 0.72, 0.42, 0.95))
		draw_rect(Rect2(r.position.x + r.size.x * 0.26, r.position.y, r.size.x * 0.10, r.size.y), Color(1.0, 0.92, 0.66, 0.85))
		draw_rect(Rect2(r.position.x + r.size.x * 0.72, r.position.y, r.size.x * 0.28, r.size.y), Color(0.28, 0.20, 0.10, 0.90))
		var band_y: float = r.position.y + (r.size.y - 5.0 if is_top else 2.0)
		draw_rect(Rect2(r.position.x, band_y, r.size.x, 3.0), Color(0.16, 0.09, 0.07, 0.95))
		draw_rect(r, Color(0.94, 0.82, 0.52, 0.75), false, 1.2)
		var tip_y: float = r.position.y - 3.0 if is_top else r.position.y + r.size.y - 1.0
		draw_rect(Rect2(r.position.x + r.size.x * 0.25, tip_y, r.size.x * 0.50, 4.0), Color(0.84, 0.68, 0.36, 1.0))


# ------------------------------------------------------------------------------
# Custom Procedural Aged Coarse Straw-Paper Surface + Center Spine + Dog-Ear Hints
# ------------------------------------------------------------------------------
class ScrollPaperSurface extends Control:
	var can_prev: bool = false
	var can_next: bool = true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 10.0 or h <= 10.0:
			return

		# Base warm aged coarse straw paper (古旧黄草纸)
		draw_rect(Rect2(0.0, 0.0, w, h), STRAW_PAPER_BASE)
		draw_rect(Rect2(0.0, h * 0.52, w, h * 0.48), Color(0.68, 0.56, 0.36, 0.15))

		# Aged tea-stain vignette around edges
		for e in range(5):
			var inset: float = float(e) * 9.0
			var ea: float = (1.0 - float(e) / 5.0) * 0.15
			draw_rect(Rect2(inset, inset + 8.0, w - inset * 2.0, h - inset * 2.0 - 16.0), Color(0.44, 0.31, 0.15, ea), false, 9.0)

		# Deterministic coarse straw fibers, mottling & pulp flecks
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261202
		for _m in range(30):
			var mx: float = rng.randf_range(24.0, w - 24.0)
			var my: float = rng.randf_range(20.0, h - 20.0)
			var mr: float = rng.randf_range(18.0, 64.0)
			var mcol := Color(0.55, 0.42, 0.23, rng.randf_range(0.025, 0.06)) if rng.randf() > 0.35 else Color(0.96, 0.91, 0.77, rng.randf_range(0.03, 0.07))
			draw_circle(Vector2(mx, my), mr, mcol)
		for _f in range(380):
			var fx: float = rng.randf_range(12.0, w - 12.0)
			var fy: float = rng.randf_range(14.0, h - 14.0)
			var flen: float = rng.randf_range(5.0, 22.0)
			var fang: float = rng.randf_range(0.0, TAU)
			var p2 := Vector2(fx + cos(fang) * flen, fy + sin(fang) * flen)
			var dark_f: bool = rng.randf() > 0.32
			var fcol := Color(0.47, 0.35, 0.18, rng.randf_range(0.08, 0.22)) if dark_f else Color(0.97, 0.92, 0.78, rng.randf_range(0.10, 0.24))
			draw_line(Vector2(fx, fy), p2, fcol, rng.randf_range(0.8, 1.4), true)
		for _s in range(220):
			var sx: float = rng.randf_range(12.0, w - 12.0)
			var sy: float = rng.randf_range(14.0, h - 14.0)
			draw_circle(Vector2(sx, sy), rng.randf_range(0.7, 1.6), Color(0.36, 0.25, 0.12, rng.randf_range(0.10, 0.24)))

		# Top & Bottom Dark-Walnut Silk Brocade Bands (古锦天头地脚)
		var bh: float = 11.0
		draw_rect(Rect2(0.0, 0.0, w, bh), SCROLL_BROCADE)
		draw_rect(Rect2(0.0, h - bh, w, bh), SCROLL_BROCADE)
		draw_line(Vector2(0.0, bh), Vector2(w, bh), Color(0.74, 0.56, 0.26, 0.88), 1.6)
		draw_line(Vector2(0.0, bh + 3.0), Vector2(w, bh + 3.0), Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.45), 1.0)
		draw_line(Vector2(0.0, h - bh), Vector2(w, h - bh), Color(0.74, 0.56, 0.26, 0.88), 1.6)
		draw_line(Vector2(0.0, h - bh - 3.0), Vector2(w, h - bh - 3.0), Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.45), 1.0)

		# Left & Right roll-curl cylindrical shading near rollers
		for i in range(8):
			var alpha: float = (1.0 - float(i) / 8.0) * 0.28
			draw_rect(Rect2(float(i) * 5.0, bh, 5.0, h - bh * 2.0), Color(0.22, 0.14, 0.06, alpha))
			draw_rect(Rect2(w - float(i + 1) * 5.0, bh, 5.0, h - bh * 2.0), Color(0.22, 0.14, 0.06, alpha))

		# Traditional Zhu-Si-Lan (朱丝栏) book-page frame & center stitched spine
		var top_y: float = 70.0
		var bot_y: float = h - 60.0
		if bot_y > top_y + 40.0:
			var pad_x: float = 24.0
			draw_rect(Rect2(pad_x, top_y, w - pad_x * 2.0, bot_y - top_y), Color(0.58, 0.24, 0.16, 0.40), false, 1.3)
			draw_rect(Rect2(pad_x + 3.0, top_y + 3.0, w - (pad_x + 3.0) * 2.0, bot_y - top_y - 6.0), Color(0.58, 0.24, 0.16, 0.18), false, 1.0)

			var cx: float = w * 0.50
			for s in range(7):
				var sa: float = (1.0 - float(s) / 7.0) * 0.24
				draw_rect(Rect2(cx - float(s + 1) * 3.0, top_y + 1.0, 3.0, bot_y - top_y - 2.0), Color(0.26, 0.17, 0.08, sa))
				draw_rect(Rect2(cx + float(s) * 3.0, top_y + 1.0, 3.0, bot_y - top_y - 2.0), Color(0.26, 0.17, 0.08, sa))
			draw_line(Vector2(cx, top_y + 2.0), Vector2(cx, bot_y - 2.0), Color(0.52, 0.24, 0.15, 0.55), 1.3)
			for k in range(4):
				var sy: float = lerpf(top_y + 46.0, bot_y - 46.0, float(k) / 3.0)
				draw_line(Vector2(cx - 6.0, sy), Vector2(cx + 6.0, sy), Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.72), 1.8)
				draw_circle(Vector2(cx, sy), 2.2, Color(0.30, 0.17, 0.08, 0.85))

			# Subtle dog-ear page-curl hints at bottom-left & bottom-right corners of the folio
			var curl: float = 24.0
			if can_prev:
				var bl := Vector2(pad_x + 3.0, bot_y - 3.0)
				draw_colored_polygon(PackedVector2Array([bl, bl + Vector2(curl, 0.0), bl + Vector2(0.0, -curl)]), Color(0.68, 0.58, 0.40, 0.65))
				draw_line(bl + Vector2(curl, 0.0), bl + Vector2(0.0, -curl), Color(0.42, 0.29, 0.15, 0.75), 1.2)
			if can_next:
				var br := Vector2(w - pad_x - 3.0, bot_y - 3.0)
				draw_colored_polygon(PackedVector2Array([br, br + Vector2(-curl, 0.0), br + Vector2(0.0, -curl)]), Color(0.68, 0.58, 0.40, 0.65))
				draw_line(br + Vector2(-curl, 0.0), br + Vector2(0.0, -curl), Color(0.42, 0.29, 0.15, 0.75), 1.2)

		draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), Color(0.38, 0.26, 0.13, 0.72), false, 1.4)


# ------------------------------------------------------------------------------
# Pseudo-3D Center-Spine Page-Flip Leaf Overlay
# ------------------------------------------------------------------------------
class PageFlipLeafOverlay extends Control:
	var active: bool = false
	var progress: float = 0.0 # 0..1
	var forward: bool = true  # true = turning right-to-left (next page)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if not active:
			return
		var w: float = size.x
		var h: float = size.y
		if w <= 20.0 or h <= 20.0:
			return
		var cx: float = w * 0.5
		var half_w: float = w * 0.5
		# Angle sweeps 0 -> PI across center spine
		var t: float = clampf(progress, 0.0, 1.0)
		var ang: float = t * PI
		var cos_a: float = cos(ang) # +1 -> 0 -> -1
		var sin_a: float = sin(ang) # 0 -> 1 -> 0

		# Cast soft shadow onto underlying page
		var shadow_w: float = 44.0 * sin_a
		if forward:
			var leaf_x: float = cx + half_w * cos_a
			if cos_a >= 0.0:
				# Right half folding up toward spine
				var r_leaf := Rect2(cx, 0.0, leaf_x - cx, h)
				draw_rect(Rect2(leaf_x, 0.0, minf(shadow_w, w - leaf_x), h), Color(0.14, 0.09, 0.04, 0.28 * sin_a))
				draw_rect(r_leaf, STRAW_PAPER_BASE.darkened(0.06 * sin_a))
				draw_line(Vector2(leaf_x, 0.0), Vector2(leaf_x, h), Color(0.98, 0.94, 0.84, 0.85), 2.5)
				draw_rect(r_leaf, Color(0.42, 0.28, 0.14, 0.45), false, 1.2)
			else:
				# Unfolding onto left half
				var lx: float = cx + half_w * cos_a
				var r_leaf := Rect2(lx, 0.0, cx - lx, h)
				draw_rect(Rect2(maxf(0.0, lx - shadow_w), 0.0, minf(shadow_w, lx), h), Color(0.14, 0.09, 0.04, 0.28 * sin_a))
				draw_rect(r_leaf, STRAW_PAPER_BACK.lightened(0.05 * (1.0 - sin_a)))
				draw_line(Vector2(lx, 0.0), Vector2(lx, h), Color(0.98, 0.94, 0.84, 0.85), 2.5)
				draw_rect(r_leaf, Color(0.42, 0.28, 0.14, 0.45), false, 1.2)
		else:
			var leaf_x: float = cx - half_w * cos_a
			if cos_a >= 0.0:
				var r_leaf := Rect2(leaf_x, 0.0, cx - leaf_x, h)
				draw_rect(Rect2(maxf(0.0, leaf_x - shadow_w), 0.0, minf(shadow_w, leaf_x), h), Color(0.14, 0.09, 0.04, 0.28 * sin_a))
				draw_rect(r_leaf, STRAW_PAPER_BASE.darkened(0.06 * sin_a))
				draw_line(Vector2(leaf_x, 0.0), Vector2(leaf_x, h), Color(0.98, 0.94, 0.84, 0.85), 2.5)
				draw_rect(r_leaf, Color(0.42, 0.28, 0.14, 0.45), false, 1.2)
			else:
				var r_leaf := Rect2(cx, 0.0, leaf_x - cx, h)
				draw_rect(Rect2(leaf_x, 0.0, minf(shadow_w, w - leaf_x), h), Color(0.14, 0.09, 0.04, 0.28 * sin_a))
				draw_rect(r_leaf, STRAW_PAPER_BACK.lightened(0.05 * (1.0 - sin_a)))
				draw_line(Vector2(leaf_x, 0.0), Vector2(leaf_x, h), Color(0.98, 0.94, 0.84, 0.85), 2.5)
				draw_rect(r_leaf, Color(0.42, 0.28, 0.14, 0.45), false, 1.2)


# ------------------------------------------------------------------------------
# Lifecycle & Construction
# ------------------------------------------------------------------------------
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_preload_weapons()
	_init_page_index()
	_setup_page_turn_audio()
	_build_ui()
	_update_scroll_geometry()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_update_scroll_geometry)
	go_to_page(0, false)


func _exit_tree() -> void:
	if _unroll_tween != null and _unroll_tween.is_valid():
		_unroll_tween.kill()
	_unroll_tween = null
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_flip_tween = null
	_weapon_cache.clear()


func _preload_weapons() -> void:
	_weapon_cache.clear()
	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		var path := "res://data/weapons/%s.tres" % String(wid)
		var wdef: WeaponDefinition = null
		if ResourceLoader.exists(path):
			var loaded := load(path)
			if loaded is WeaponDefinition:
				wdef = loaded as WeaponDefinition
		if wdef == null:
			wdef = WeaponDefinition.create_default(wid)
		_weapon_cache[wid] = wdef


func _get_weapon(wid: StringName) -> WeaponDefinition:
	if _weapon_cache.has(wid):
		return _weapon_cache[wid] as WeaponDefinition
	return WeaponDefinition.create_default(wid)


func _setup_page_turn_audio() -> void:
	_page_turn_player = AudioStreamPlayer.new()
	_page_turn_player.bus = &"Master"
	if ResourceLoader.exists("res://assets/audio/sfx_page_turn.wav"):
		var s := load("res://assets/audio/sfx_page_turn.wav")
		if s is AudioStream:
			_page_turn_player.stream = s as AudioStream
	add_child(_page_turn_player)


func _play_page_turn_sfx() -> void:
	if _page_turn_player != null and _page_turn_player.stream != null:
		_page_turn_player.pitch_scale = randf_range(0.94, 1.06)
		_page_turn_player.volume_db = -4.0
		_page_turn_player.play()
	else:
		sfx_click.emit()


func _init_page_index() -> void:
	_pages.clear()
	_pages.append({"chapter": 0, "title": "壹 · 键位身法 — 四键操控与进场铁律", "kind": &"basics"})
	_pages.append({"chapter": 1, "title": "贰 · 影流刀法 — 忍刀四式连斩与拼刀", "kind": &"katana"})
	_pages.append({"chapter": 2, "title": "叁 · 暗器总纲 — 斩反、磕镖与回镖之道", "kind": &"dart_rules"})
	for wi in range(WEAPON_ORDER.size()):
		var wid: StringName = WEAPON_ORDER[wi]
		var wdef: WeaponDefinition = _get_weapon(wid)
		_pages.append({
			"chapter": 3,
			"title": "肆 · 十二镖谱 · 第%s式「%s」" % [_cn_num(wi + 1), wdef.display_name],
			"kind": &"weapon",
			"weapon_id": wid,
			"weapon_ordinal": wi + 1,
		})
	_pages.append({"chapter": 4, "title": "伍 · 江湖秘录（上）— 忍装行囊、残月降符与配点", "kind": &"lore_relics"})
	_pages.append({"chapter": 4, "title": "伍 · 江湖秘录（下）— 九境地形、高低地与暗夜迷雾", "kind": &"lore_maps"})


var _paper_surface: ScrollPaperSurface

func _build_ui() -> void:
	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = INK_BG_DIM
	add_child(_dim)

	_scroll_stage = Control.new()
	_scroll_stage.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(_scroll_stage)

	# Vertical Protruding Chapter Bookmarks (竖排书耳) on right outer edge
	_bookmarks_col = VBoxContainer.new()
	_bookmarks_col.add_theme_constant_override("separation", 8)
	_scroll_stage.add_child(_bookmarks_col)

	_chapter_btns.clear()
	for ci in range(CHAPTERS.size()):
		var ch: Dictionary = CHAPTERS[ci]
		var tab := Button.new()
		tab.text = String(ch["tab"])
		tab.custom_minimum_size = Vector2(46, 78)
		tab.add_theme_font_size_override("font_size", 13)
		var f_bold := UISumieArt.get_bold_font()
		if f_bold != null:
			tab.add_theme_font_override("font", f_bold)
		var captured_ci: int = ci
		tab.pressed.connect(func() -> void:
			go_to_chapter(captured_ci)
		)
		_bookmarks_col.add_child(tab)
		_chapter_btns.append(tab)

	# Clipping mask between left & right rollers so unrolling reveals paper without squashing text
	_paper_clip = Control.new()
	_paper_clip.clip_contents = true
	_scroll_stage.add_child(_paper_clip)

	# Paper Host (full native width inside _paper_clip)
	_paper_host = Control.new()
	_paper_clip.add_child(_paper_host)

	_paper_surface = ScrollPaperSurface.new()
	_paper_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper_host.add_child(_paper_surface)

	_left_roller = ScrollRollerRod.new()
	(_left_roller as ScrollRollerRod).is_right_side = false
	_scroll_stage.add_child(_left_roller)

	_right_roller = ScrollRollerRod.new()
	(_right_roller as ScrollRollerRod).is_right_side = true
	_scroll_stage.add_child(_right_roller)

	# Main vertical layout inside paper host
	var outer_margin := MarginContainer.new()
	outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_margin.add_theme_constant_override("margin_left", 30)
	outer_margin.add_theme_constant_override("margin_right", 30)
	outer_margin.add_theme_constant_override("margin_top", 16)
	outer_margin.add_theme_constant_override("margin_bottom", 15)
	_paper_host.add_child(outer_margin)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	outer_margin.add_child(root_vb)

	# --- Antique Book Header (书眉题签: Seal + Calligraphy Title | Page Title + Counter) ---
	var header_row := HBoxContainer.new()
	header_row.custom_minimum_size = Vector2(0, 44)
	header_row.add_theme_constant_override("separation", 12)
	root_vb.add_child(header_row)

	_header_seal = UISumieWidgets.HankoSeal.new()
	_header_seal.custom_minimum_size = Vector2(36, 36)
	_header_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_header_seal.set_seal("秘", VERMILION, 18, false)
	header_row.add_child(_header_seal)

	header_row.add_child(_make_label("影流秘卷", 26, INK_TITLE, HORIZONTAL_ALIGNMENT_LEFT, false, true))

	var dot_sep := _make_label("·", 20, VERMILION, HORIZONTAL_ALIGNMENT_CENTER, true)
	dot_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(dot_sep)

	_header_page_lbl = _make_label("壹 · 键位身法", 15, INK_BODY, HORIZONTAL_ALIGNMENT_LEFT, true)
	_header_page_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_page_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(_header_page_lbl)

	_header_counter_lbl = _make_label("第 1 / 17 页  ·  滚轮 / A·D 翻页", 12, INK_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_header_counter_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(_header_counter_lbl)

	# --- Center Double-Page Folio ("左图右史" Spread + PageFlipLeafOverlay) ---
	_spread_clip = Control.new()
	_spread_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spread_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_spread_clip.clip_contents = true
	root_vb.add_child(_spread_clip)

	var spread_hb := HBoxContainer.new()
	spread_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spread_hb.add_theme_constant_override("separation", 34)
	_spread_clip.add_child(spread_hb)

	# Left Page: Living Sumi-e Tactical Illustration
	var left_wrap := MarginContainer.new()
	left_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_wrap.add_theme_constant_override("margin_left", 8)
	left_wrap.add_theme_constant_override("margin_right", 2)
	left_wrap.add_theme_constant_override("margin_top", 10)
	left_wrap.add_theme_constant_override("margin_bottom", 10)
	spread_hb.add_child(left_wrap)

	_left_illus = CodexIllustrationCanvas.new()
	_left_illus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_illus.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_wrap.add_child(_left_illus)

	# Right Page: Clean Woodblock-Style Practical Explanation (No Nested Flat Cards!)
	var right_wrap := MarginContainer.new()
	right_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_wrap.add_theme_constant_override("margin_left", 4)
	right_wrap.add_theme_constant_override("margin_right", 10)
	right_wrap.add_theme_constant_override("margin_top", 12)
	right_wrap.add_theme_constant_override("margin_bottom", 10)
	spread_hb.add_child(right_wrap)

	_right_page_box = VBoxContainer.new()
	_right_page_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_page_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_page_box.add_theme_constant_override("separation", 8)
	right_wrap.add_child(_right_page_box)

	# Invisible Clickable Dog-Ear Page-Curl Corner Hotspots (bottom-left & bottom-right)
	_corner_prev_btn = Button.new()
	_corner_prev_btn.flat = true
	_corner_prev_btn.tooltip_text = "点击左下折角 · 翻上一页"
	_corner_prev_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_corner_prev_btn.offset_left = 0
	_corner_prev_btn.offset_right = 42
	_corner_prev_btn.offset_top = -42
	_corner_prev_btn.offset_bottom = 0
	_corner_prev_btn.pressed.connect(func() -> void: prev_page())
	_spread_clip.add_child(_corner_prev_btn)

	_corner_next_btn = Button.new()
	_corner_next_btn.flat = true
	_corner_next_btn.tooltip_text = "点击右下折角 · 翻下一页"
	_corner_next_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_corner_next_btn.offset_left = -42
	_corner_next_btn.offset_right = 0
	_corner_next_btn.offset_top = -42
	_corner_next_btn.offset_bottom = 0
	_corner_next_btn.pressed.connect(func() -> void: next_page())
	_spread_clip.add_child(_corner_next_btn)

	# Pseudo-3D Page-Flip Leaf Overlay (renders on top of spread during turn)
	_flip_overlay = PageFlipLeafOverlay.new()
	_flip_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_spread_clip.add_child(_flip_overlay)

	# --- Bottom Bar: Prev | Quick-Jump Strip (12 Shurikens or Page Dots) | Next | Close ---
	var foot_hb := HBoxContainer.new()
	foot_hb.custom_minimum_size = Vector2(0, 40)
	foot_hb.add_theme_constant_override("separation", 10)
	foot_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vb.add_child(foot_hb)

	_btn_prev = _make_scroll_btn("◀ 上一页", GOLD, 114, 34, 13)
	_btn_prev.pressed.connect(func() -> void: prev_page())
	foot_hb.add_child(_btn_prev)

	var mid_stack := Control.new()
	mid_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_stack.custom_minimum_size = Vector2(0, 34)
	foot_hb.add_child(mid_stack)

	# Page dots (shown on non-weapon pages)
	_page_dots_row = HBoxContainer.new()
	_page_dots_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_page_dots_row.add_theme_constant_override("separation", 5)
	mid_stack.add_child(_page_dots_row)

	_page_dot_btns.clear()
	for pi in range(_pages.size()):
		var dot := Button.new()
		dot.custom_minimum_size = Vector2(18, 9)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.tooltip_text = String(_pages[pi]["title"])
		var captured_pi: int = pi
		dot.pressed.connect(func() -> void: go_to_page(captured_pi, true))
		_page_dots_row.add_child(dot)
		_page_dot_btns.append(dot)

	# 12-Shuriken Quick-Jump Icon Strip (shown automatically when browsing 十二镖谱!)
	_weapon_strip_row = HBoxContainer.new()
	_weapon_strip_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_weapon_strip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_weapon_strip_row.add_theme_constant_override("separation", 5)
	_weapon_strip_row.visible = false
	mid_stack.add_child(_weapon_strip_row)

	_weapon_quick_btns.clear()
	for wi in range(WEAPON_ORDER.size()):
		var wid: StringName = WEAPON_ORDER[wi]
		var wdef: WeaponDefinition = _get_weapon(wid)
		var qb := Button.new()
		qb.custom_minimum_size = Vector2(36, 32)
		qb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		qb.tooltip_text = "第%s式 · %s" % [_cn_num(wi + 1), wdef.display_name]
		var glyph := UISumieWidgets.WeaponGlyphIcon.new()
		glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glyph.set_weapon(wid, wdef.accent_color, false)
		qb.add_child(glyph)
		var target_p: int = 3 + wi
		qb.pressed.connect(func() -> void: go_to_page(target_p, true))
		_weapon_strip_row.add_child(qb)
		_weapon_quick_btns.append(qb)

	_btn_next = _make_scroll_btn("下一页 ▶", GOLD, 114, 34, 13)
	_btn_next.pressed.connect(func() -> void: next_page())
	foot_hb.add_child(_btn_next)

	var btn_close := _make_scroll_btn("合卷 (Esc)", VERMILION, 116, 34, 13, true)
	btn_close.pressed.connect(func() -> void:
		sfx_click.emit()
		close_scroll()
	)
	foot_hb.add_child(btn_close)


func _update_scroll_geometry() -> void:
	if _scroll_stage == null:
		return
	var vp: Vector2 = Vector2(1280.0, 720.0)
	if get_viewport() != null:
		vp = get_viewport().get_visible_rect().size
	# Leave 52px on right for vertical protruding chapter bookmarks
	_stage_w = clampf(vp.x - 88.0, 920.0, 1160.0)
	_stage_h = clampf(vp.y - 44.0, 616.0, 676.0)
	_scroll_stage.offset_left = -_stage_w * 0.5 - 18.0
	_scroll_stage.offset_right = _stage_w * 0.5 - 18.0
	_scroll_stage.offset_top = -_stage_h * 0.5
	_scroll_stage.offset_bottom = _stage_h * 0.5
	_apply_unroll_amount(_open_amount)


func _apply_unroll_amount(t: float) -> void:
	_open_amount = clampf(t, 0.0, 1.0)
	if _scroll_stage == null or _paper_clip == null or _paper_host == null:
		return
	var rod_w: float = 26.0
	var rod_overhang: float = 14.0
	var full_paper_w: float = maxf(0.0, _stage_w - (rod_w - 4.0) * 2.0)
	var cur_paper_w: float = full_paper_w * _open_amount
	var cx: float = _stage_w * 0.5

	_paper_clip.position = Vector2(cx - cur_paper_w * 0.5, 0.0)
	_paper_clip.size = Vector2(cur_paper_w, _stage_h)

	_paper_host.position = Vector2(-(full_paper_w - cur_paper_w) * 0.5, 0.0)
	_paper_host.size = Vector2(full_paper_w, _stage_h)

	_left_roller.position = Vector2(cx - cur_paper_w * 0.5 - (rod_w - 4.0), -rod_overhang)
	_left_roller.size = Vector2(rod_w, _stage_h + rod_overhang * 2.0)

	_right_roller.position = Vector2(cx + cur_paper_w * 0.5 - 4.0, -rod_overhang)
	_right_roller.size = Vector2(rod_w, _stage_h + rod_overhang * 2.0)

	var bm_t: float = clampf((_open_amount - 0.62) / 0.38, 0.0, 1.0)
	_bookmarks_col.position = Vector2(_right_roller.position.x + rod_w - 6.0 - (1.0 - bm_t) * 22.0, 74.0)
	_bookmarks_col.size = Vector2(54.0, _stage_h - 140.0)
	_bookmarks_col.modulate.a = bm_t
	_bookmarks_col.visible = (bm_t > 0.01)

	if _dim != null:
		_dim.modulate.a = clampf(_open_amount * 1.45, 0.0, 1.0)
	_scroll_stage.modulate.a = clampf(_open_amount * 3.8 + 0.12, 0.0, 1.0)


# ------------------------------------------------------------------------------
# Public Navigation, Mouse Wheel, Keyboard & Pseudo-3D Page-Flip Animation
# ------------------------------------------------------------------------------
func open_to_weapon(weapon_id: StringName, animate: bool = true) -> void:
	var target_idx: int = -1
	for i in range(_pages.size()):
		var pg: Dictionary = _pages[i]
		if pg.get("weapon_id", &"") == weapon_id:
			target_idx = i
			break
	open_scroll(target_idx, animate)

func open_scroll(start_page: int = -1, animate: bool = true) -> void:
	_is_closing = false
	if _unroll_tween != null and _unroll_tween.is_valid():
		_unroll_tween.kill()
	_update_scroll_geometry()
	visible = true
	if start_page >= 0:
		go_to_page(start_page, false)
	else:
		go_to_page(_current_page, false)

	if animate and is_inside_tree():
		_apply_unroll_amount(0.0)
		_play_scroll_roll_sfx(0.80)
		_unroll_tween = create_tween()
		_unroll_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_unroll_tween.tween_method(_apply_unroll_amount, 0.0, 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_apply_unroll_amount(1.0)


func close_scroll(animate: bool = true) -> void:
	if _is_closing and animate:
		return
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	if _flip_overlay != null:
		_flip_overlay.active = false
		_flip_overlay.queue_redraw()
	if _unroll_tween != null and _unroll_tween.is_valid():
		_unroll_tween.kill()

	if animate and visible and is_inside_tree():
		_is_closing = true
		_play_scroll_roll_sfx(0.72)
		_unroll_tween = create_tween()
		_unroll_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_unroll_tween.tween_method(_apply_unroll_amount, _open_amount, 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_unroll_tween.tween_callback(func() -> void:
			_is_closing = false
			visible = false
			_apply_unroll_amount(1.0)
			closed.emit()
		)
	else:
		_is_closing = false
		visible = false
		_apply_unroll_amount(1.0)
		closed.emit()


func _play_scroll_roll_sfx(pitch: float) -> void:
	if _page_turn_player != null and _page_turn_player.stream != null:
		_page_turn_player.pitch_scale = pitch
		_page_turn_player.volume_db = -3.0
		_page_turn_player.play()


func get_page_count() -> int:
	return _pages.size()


func get_current_page() -> int:
	return _current_page


func get_chapter_count() -> int:
	return CHAPTERS.size()


func get_page_title(idx: int) -> String:
	if idx < 0 or idx >= _pages.size():
		return ""
	return String(_pages[idx]["title"])


func go_to_chapter(chapter_idx: int) -> void:
	if chapter_idx < 0 or chapter_idx >= CHAPTERS.size():
		return
	var target_page: int = int(CHAPTERS[chapter_idx]["first_page"])
	go_to_page(target_page, true)


func next_page() -> void:
	if _current_page < _pages.size() - 1:
		go_to_page(_current_page + 1, true)


func prev_page() -> void:
	if _current_page > 0:
		go_to_page(_current_page - 1, true)


func go_to_page(idx: int, animate: bool = true) -> void:
	if _pages.is_empty():
		return
	var target: int = clampi(idx, 0, _pages.size() - 1)
	if not animate or target == _current_page or not is_inside_tree() or _flip_overlay == null:
		_current_page = target
		_render_current_page()
		_refresh_nav_chrome()
		return

	var forward: bool = (target > _current_page)
	_play_page_turn_sfx()
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()

	_flip_overlay.active = true
	_flip_overlay.forward = forward
	_flip_overlay.progress = 0.0
	_flip_overlay.queue_redraw()

	var swapped: Array[bool] = [false]
	_flip_tween = create_tween()
	_flip_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_flip_tween.tween_method(func(v: float) -> void:
		_flip_overlay.progress = v
		if not swapped[0] and v >= 0.48:
			swapped[0] = true
			_current_page = target
			_render_current_page()
			_refresh_nav_chrome()
		_flip_overlay.queue_redraw()
	, 0.0, 1.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_flip_tween.tween_callback(func() -> void:
		if not swapped[0]:
			_current_page = target
			_render_current_page()
			_refresh_nav_chrome()
		_flip_overlay.active = false
		_flip_overlay.queue_redraw()
	)


func _gui_input(event: InputEvent) -> void:
	if not visible or _is_closing:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				next_page()
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				prev_page()
				accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _is_closing:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		match ke.keycode:
			KEY_ESCAPE:
				sfx_click.emit()
				close_scroll()
				get_viewport().set_input_as_handled()
			KEY_LEFT, KEY_A, KEY_PAGEUP:
				prev_page()
				get_viewport().set_input_as_handled()
			KEY_RIGHT, KEY_D, KEY_PAGEDOWN:
				next_page()
				get_viewport().set_input_as_handled()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				var ci: int = int(ke.keycode) - int(KEY_1)
				if ci >= 0 and ci < CHAPTERS.size():
					go_to_chapter(ci)
					get_viewport().set_input_as_handled()


func _refresh_nav_chrome() -> void:
	var page: Dictionary = _pages[_current_page]
	var active_ch: int = int(page["chapter"])
	var ch_meta: Dictionary = CHAPTERS[active_ch]

	if _header_seal != null:
		_header_seal.set_seal(String(ch_meta["seal"]), ch_meta["accent"], 18, false)
	if _header_page_lbl != null:
		_header_page_lbl.text = String(page["title"])
	if _header_counter_lbl != null:
		_header_counter_lbl.text = "第 %d / %d 页  ·  滚轮 / 折角 / A·D 翻页" % [_current_page + 1, _pages.size()]

	var can_p: bool = (_current_page > 0)
	var can_n: bool = (_current_page < _pages.size() - 1)
	if _paper_surface != null:
		_paper_surface.can_prev = can_p
		_paper_surface.can_next = can_n
		_paper_surface.queue_redraw()
	if _btn_prev != null:
		_btn_prev.disabled = not can_p
	if _btn_next != null:
		_btn_next.disabled = not can_n
	if _corner_prev_btn != null:
		_corner_prev_btn.visible = can_p
	if _corner_next_btn != null:
		_corner_next_btn.visible = can_n

	# Update vertical protruding chapter bookmarks
	for ci in range(_chapter_btns.size()):
		var btn: Button = _chapter_btns[ci]
		var accent: Color = CHAPTERS[ci]["accent"]
		var is_active: bool = (ci == active_ch)
		btn.custom_minimum_size = Vector2(54 if is_active else 44, 78)
		if is_active:
			btn.add_theme_stylebox_override("normal", UISumieArt.make_flat_box(Color(accent.r, accent.g, accent.b, 0.96), Color(0.24, 0.14, 0.08, 0.95), 6, 4, 1, 2, 2))
			btn.add_theme_stylebox_override("hover", UISumieArt.make_flat_box(accent.darkened(0.06), Color(0.18, 0.10, 0.06, 0.98), 6, 4, 1, 2, 2))
			btn.add_theme_color_override("font_color", IVORY_LIGHT)
			btn.add_theme_color_override("font_hover_color", Color.WHITE)
		else:
			btn.add_theme_stylebox_override("normal", UISumieArt.make_flat_box(Color(0.76, 0.67, 0.49, 0.92), Color(0.42, 0.30, 0.16, 0.72), 6, 4, 1, 1, 1))
			btn.add_theme_stylebox_override("hover", UISumieArt.make_flat_box(Color(0.86, 0.78, 0.61, 0.98), accent, 6, 4, 1, 2, 1))
			btn.add_theme_color_override("font_color", INK_TITLE)
			btn.add_theme_color_override("font_hover_color", INK_TITLE)

	# Switch bottom strip between 12-shuriken quick-jump icons (in chapter 3) & page dots
	var in_weapons: bool = (active_ch == 3)
	_weapon_strip_row.visible = in_weapons
	_page_dots_row.visible = not in_weapons

	if in_weapons:
		var cur_wi: int = _current_page - 3
		for wi in range(_weapon_quick_btns.size()):
			var qb: Button = _weapon_quick_btns[wi]
			var is_cur_w: bool = (wi == cur_wi)
			var bg: Color = Color(0.16, 0.12, 0.09, 0.96) if is_cur_w else Color(0.24, 0.19, 0.14, 0.72)
			var bd: Color = VERMILION_BRIGHT if is_cur_w else Color(0.55, 0.42, 0.24, 0.55)
			qb.add_theme_stylebox_override("normal", UISumieArt.make_flat_box(bg, bd, 2, 2, 2 if is_cur_w else 1, 1, 2 if is_cur_w else 1))
			qb.add_theme_stylebox_override("hover", UISumieArt.make_flat_box(Color(0.20, 0.15, 0.11, 0.96), Color(0.88, 0.72, 0.38, 0.95), 2, 2, 2, 1, 2))
	else:
		for pi in range(_page_dot_btns.size()):
			var dot: Button = _page_dot_btns[pi]
			var dot_ch: int = int(_pages[pi]["chapter"])
			var dot_col: Color = CHAPTERS[dot_ch]["accent"]
			var is_cur: bool = (pi == _current_page)
			dot.custom_minimum_size = Vector2(26 if is_cur else 14, 8)
			var bg: Color = dot_col if is_cur else Color(dot_col.r, dot_col.g, dot_col.b, 0.28)
			var bd: Color = INK_TITLE if is_cur else Color(0.42, 0.30, 0.18, 0.55)
			dot.add_theme_stylebox_override("normal", UISumieArt.make_flat_box(bg, bd, 0, 0, 1, 1, 1))
			dot.add_theme_stylebox_override("hover", UISumieArt.make_flat_box(dot_col.darkened(0.10), INK_TITLE, 0, 0, 1, 1, 1))


# ------------------------------------------------------------------------------
# Right-Page Woodblock Practical Content Builders ("左图右史")
# ------------------------------------------------------------------------------
func _clear_container(c: Node) -> void:
	for ch in c.get_children():
		ch.queue_free()


func _render_current_page() -> void:
	_clear_container(_right_page_box)
	var page: Dictionary = _pages[_current_page]
	var kind: StringName = page["kind"]
	match kind:
		&"basics":
			_left_illus.set_illustration(&"basics")
			_render_right_basics()
		&"katana":
			_left_illus.set_illustration(&"katana")
			_render_right_katana()
		&"dart_rules":
			_left_illus.set_illustration(&"dart_rules")
			_render_right_dart_rules()
		&"weapon":
			var wid: StringName = page["weapon_id"]
			var ord: int = int(page["weapon_ordinal"])
			_left_illus.set_illustration(&"weapon", wid)
			_render_right_weapon(wid, ord)
		&"lore_relics":
			_left_illus.set_illustration(&"lore_relics")
			_render_right_relics()
		&"lore_maps":
			_left_illus.set_illustration(&"lore_maps")
			_render_right_maps()


# --- Right Page 0: Basics ---
func _render_right_basics() -> void:
	_add_right_title("四键立身 · 上手速通", "零长按操作 · 进场先记住这几件事", CYAN)

	var keys: Array[Array] = [
		["WASD", CYAN, "走位拉扯（不锁鼠标方向，静步声纹极低）"],
		["左键", GOLD_BRIGHT, "主攻击 · 持刀：影流四式连斩与斩反 ｜ 持镖：普通飞镖与空中二段触发"],
		["右键", VERMILION, "自动聚力 · 持刀：居合·一闪（蓄势突斩） ｜ 持镖：12式专属聚力奥义（零长按，再按/突进随时取消）"],
		["空格", CYAN, "影步突进（兼容 Shift，耗35体，无无敌帧，可取消蓄力并续连刀段）"],
		["Q / 1-5", GOLD, "刀镖瞬切（1 忍刀 / 2-5 飞镖 / Q 刀镖快切 / 滚轮循环，倒计时亦可预切）"],
	]
	for k: Array in keys:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var cap := _make_ink_seal_tag(String(k[0]), k[1], 56)
		row.add_child(cap)
		var lbl := _make_label(String(k[2]), 13, INK_BODY, HORIZONTAL_ALIGNMENT_LEFT)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)
		_right_page_box.add_child(row)

	_add_brush_rule()
	_add_section_block("进场三条铁律", VERMILION,
		"1. 一击毙命无血条：没有暴击、没有无敌帧，玩家与 AI 完全同权，谁先破防或抓到后摇谁赢。\n"
		+ "2. 管好 100 点体力：突进耗 35 体、磕镖耗 20 体（重镖 45~65 体），体亏硬接会直接破防阵亡；忍刀斩反仅耗 5 体！\n"
		+ "3. 末 15 秒争祭坛：每回合 60 秒，最后 15 秒中央残月祭坛开启，别一味躲角落，先胜 3 局拿整场。")


# --- Right Page 1: Katana 4-Step Combo ---
func _render_right_katana() -> void:
	_add_right_title("影流四式 · 忍刀连斩心法", "左键连按 1→2→3→4→1 · 每一刀分工截然不同", GOLD_BRIGHT)

	_add_section_block("四刀各有绝活（对照左图看范围）", INK_TITLE,
		"• 壹式 · 拔刀斜斩：最稳起手，100° 正面完美斩反，仅耗 5 体就能把敌镖高速反弹回去。\n"
		+ "• 贰式 · 反手横薙：155° 超宽扫击，专治贴脸绕身，出手可 150° 广角磕落整片散镖。\n"
		+ "• 叁式 · 疾风突刺：前踏 0.85m + 2.65m 超长突刺追杀！45° 精准刺反 0 耗体且反飞提速 +25%。\n"
		+ "• 肆式 · 残月回旋斩：360° 旋身终结技，生效窗劈碎轻镖；但前摇无防御，别拿它硬顶远程镖！")

	_add_brush_rule()
	_add_section_block("高手必会：空格突进续连 & 居合·一闪", VERMILION,
		"• 突进续连：砍完任意一刀按空格突进贴身，落地 0.35 秒内按左键直接接下一式（例如：1式试探 → 空格贴脸 → 2式封走位 → 3式长刺穿心）！\n"
		+ "• 居合·一闪：持刀按右键 0.45 秒自动蓄势（耗20体），满蓄高速踏前 3.4m 施展宽剑气致命突斩与 Tier 4 破防；随时可按空格/左键/再按右键取消骗防！\n"
		+ "• 拼刀压制：3式突刺压制1/2式令对手长失衡；4式旋斩劈中1式直接20体破防震退（体亏秒杀），劈中2式轻扫直接斩杀！")


# --- Right Page 2: Dart Rules ---
func _render_right_dart_rules() -> void:
	_add_right_title("暗器总纲 · 攻防与心理博弈", "用好磕镖、假蓄力与回镖，远程不再被动", GOLD)

	_add_section_block("什么时候用持刀斩反，什么时候用持镖磕镖？", CYAN,
		"• 远中距离看清来镖 → 持刀按左键（壹式）斩反：只耗 5 体，直接把敌镖弹回去反杀！同一枚镖最多对弹 4 次，第 5 次崩碎。\n"
		+ "• 对射瞬间来不及切刀 → 持镖按左键磕镖：出手前 11 帧顺手把来镖打落在地，保命但耗 20 体（风魔重轮不可格挡/打落，只能躲避；落星别硬磕）。")

	_add_brush_rule()
	_add_section_block("右键聚力 · 假蓄力骗防（最实用的江湖心机）", VERMILION,
		"点按右键自动聚力（持刀居合 / 持镖奥义）会亮起蓄势光环与预瞄线，对手往往会紧张提前出刀。你可以随时按空格突进、左键、切武器或再按右键瞬间取消聚力，趁对面挥空后摇一刀带走！")

	_add_brush_rule()
	_add_section_block("打空了怎么办？落地持久回镖", GOLD_BRIGHT,
		"飞镖撞墙、落地或击杀后都会在空地发光留存整回合，走近 0.9m 自动回收（仅限同式忍具）。打光了就边走位逼迫边顺路捡镖，千万别原地发呆。")


# --- Right Pages 3..14: Player-Centric Practical Guide for Each Shuriken ---
func _render_right_weapon(wid: StringName, ordinal: int) -> void:
	var wdef: WeaponDefinition = _get_weapon(wid)
	var g: Dictionary = _get_player_weapon_guide(wid)

	_add_right_title("第%s式 · %s" % [_cn_num(ordinal), wdef.display_name], String(g["tagline"]), VERMILION)

	# 3 Intuitive Ink-Dot Meters (上手难度 / 擅长距离 / 压制力)
	var meters_hb := HBoxContainer.new()
	meters_hb.add_theme_constant_override("separation", 18)
	meters_hb.add_child(_make_ink_rating("上手易度", int(g["ease"]), JADE_INK))
	meters_hb.add_child(_make_ink_rating("擅长距离", int(g["range_score"]), CYAN))
	meters_hb.add_child(_make_ink_rating("破防压制", int(g["pressure"]), VERMILION))
	_right_page_box.add_child(meters_hb)

	_add_brush_rule()
	_add_section_block("怎么用最顺手（E 普镖 / Q 聚力奥义）", INK_TITLE, String(g["how_to_play"]))
	_add_brush_rule()
	_add_section_block("实战小套路", VERMILION, String(g["combo_tip"]))
	_add_brush_rule()
	_add_section_block("避坑与克制", CYAN, String(g["counter_tip"]))

	# Push compact parameter footnote cleanly to bottom of right page
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_page_box.add_child(sp)

	var ammo_txt: String = String(g.get("ammo_note", "%d发" % wdef.max_ammo))
	var foot := _make_label("【兵谱注脚】备弹 %s  ·  初速 %.1fm/s  ·  射程 %.1fm  ·  聚力 %.2fs" % [ammo_txt, wdef.speed, wdef.max_distance, wdef.charge_time_sec], 11, INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	_right_page_box.add_child(foot)


# --- Right Page 15: Relics & Builds ---
func _render_right_relics() -> void:
	_add_right_title("忍装行囊、降符与配点", "自由 3 槽攻防博弈 · 抢符翻盘 · 全程公平同规", JADE_INK)

	_add_section_block("忍装行囊 · 自由 3 槽怎么取舍？（主刃 + 主镖固有免费）", GOLD_BRIGHT,
		"战前共有 3 个自由槽位，由三大忍装与副镖共同竞争（AI 与你同享 3 槽）：\n"
		+ "• 御镖护腕（1槽）：解锁正面斩反与持镖磕镖；卸下则保留近战拼刀，仅剩 5t 极窄正面「险招格落」（仅打落不反弹）。\n"
		+ "• 影步履（1槽）：解锁空格影步突进与连斩续段；卸下换多镖时需靠走位拉扯躲重镖。\n"
		+ "• 蓄势印（1槽）：解锁右键自动聚力奥义（居合·一闪 / 12式飞镖聚力与钢丝影索飞钩）。\n"
		+ "• 飞镖充能与瞬回：无需满地捡镖！所有飞镖槽后台独立自动充能（重镖 CD 略长）；忍刀完美斩反瞬间返还 +1 层、击杀敌人瞬间返还 +2 层，吃「回春泉」全槽瞬满。\n"
		+ "• 副镖（每多带 1 式占 1 槽，至多 3 副镖）：战中按 1–4 或滚轮瞬切，演武场可随时开关试手感！")

	_add_brush_rule()
	_add_section_block("残月降符 · 抢哪张最赚？（开局10s首刷，3s预告）", VERMILION,
		"• 满蓄印：下 2 次 Q 零前摇瞬发满蓄；明镜符：7s 超宽斩反 + 首弹免体提速；疾风符：6s 移速+30% 突进半体。\n"
		+ "• 破阵符：2 次巨刃破防镖；回春泉：满体满弹并召回落地镖；浓墨坛：3.4m 双方共享隐身增益墨域。")

	_add_brush_rule()
	_add_section_block("忍道配点 · 6 套流派 + 8 项属性", CYAN,
		"可选 0点纯净 / 10点标准 / 18点狂飙：刀客流主点【明镜止水+气海功+疾风步】；飞镖压制流主点【破空劲+拔刀蓄势+巨刃铸】。")


# --- Right Page 16: Maps & Fog of War ---
func _render_right_maps() -> void:
	_add_right_title("九境机关、高低地与暗夜潜行", "善用地利借东风 · 占高台听声辨位", CYAN)

	_add_section_block("六张特色竞技场必知机关", GOLD_BRIGHT,
		"• 天守石阶台：2.0m 反光月石双高台 + 4 条石阶斜坡！高地享有暗夜迷雾单向视野与斜射压制，低打高撞反光崖壁可折射反弹，钢丝镖按 Q 聚力射向高台可自动凌空飞钩越崖上台，近战受 1.2m 高度差限制。\n"
		+ "• 残月神社：外墙与月石柱能反光折射，折影镖主场。\n"
		+ "• 鬼邸障子屋：8扇纸门一击即破，风魔重轮/蓄力技可直接穿门秒杀躲在门后的人！\n"
		+ "• 无边断桥：无外墙零反弹，落水镖自动漂回干岸，钢丝飞钩可直接跨江奇袭。\n"
		+ "• 镜冰寒潭：冰面惯性滑行，突进距离+20%，急停注意惯性。\n"
		+ "• 朔风裂谷：每15秒吹起横风并提前预告，顺风跑得更快、横风会吹偏飞镖轨迹！")

	_add_brush_rule()
	_add_section_block("大地图暗夜迷雾与潜影法则", JADE_INK,
		"幽影竹林 / 绯影大殿 / 雾港夜街支持最多 12~16 人多阵营混战：步入高草、花丛或垂柳即可潜影隐身，但挥刀、投镖、突进或踩响风铃/浅水洼都会荡出红色声纹并破隐！队友视野实时共享，AI 与你 100% 同规绝无透视。")


# ------------------------------------------------------------------------------
# Player-Centric Practical Weapon Guides (All 12 Ranged Shurikens)
# ------------------------------------------------------------------------------
func _get_player_weapon_guide(wid: StringName) -> Dictionary:
	match wid:
		&"straight":
			return {
				"tagline": "新手之友 · 指哪打哪的稳准狠标杆",
				"ease": 5, "range_score": 4, "pressure": 4,
				"how_to_play": "按 E 是干脆利落的 20m/s 直飞镖，6 发备弹非常宽裕。按 Q 自动聚力亮起猩红狙击线，满蓄放出 32m/s【疾风贯针】，对面敢拿 E 磕镖直接掉 40 体力。",
				"combo_tip": "「红线骗刀」：按 Q 把红线架在对面身上，逼他提前交出左键斩反，你立刻右键取消聚力贴脸接影流刀法收割！",
				"counter_tip": "直线弹道最容易被高手预判斩反，切忌固定节奏连点；打不过就多借掩体探头偷射。",
			}
		&"curve":
			return {
				"tagline": "掩体克星 · 专打躲柱子后面的老六",
				"ease": 4, "range_score": 4, "pressure": 3,
				"how_to_play": "不用手动切左右！每按一次 E 会自动交替左绕/右绕，地上弧线会提前预告下一发往哪弯，而且末端精准穿过鼠标准星。按 Q 聚力【满月钩杀】曲率暴涨，能绕过超大石屏直接掏背。",
				"combo_tip": "「左右画弧」：连发两镖时因为自动换向，一左一右绕过柱子封死对面两侧逃生路线，逼他走出掩体。",
				"counter_tip": "弧月飞得比直线慢，空旷地带正面硬丢容易被弹反；它是绕柱武器，尽量隔着柱子打。",
			}
		&"ricochet":
			return {
				"tagline": "几何大师 · 隔墙借壁打死角",
				"ease": 3, "range_score": 5, "pressure": 4,
				"how_to_play": "按 E 碰到反光墙或月石柱可折射 2 次，根本不用露头就能打死躲在掩体后的对手。按 Q 聚力【五折镜影】会实时画出第一段折射预览线，击发后加速连续弹射 5 次，满院子都是致命刀光。",
				"combo_tip": "「贴墙折射」：在残月神社故意朝两侧外墙斜射，让飞镖从对手视野盲区侧翼弹回来，极难反应。",
				"counter_tip": "最大避坑点：折影镖反弹后会伤到你自己！千万别贴着反光墙乱射，也别在无外墙的「无边断桥」硬选它。",
			}
		&"boomerang":
			return {
				"tagline": "节奏大师 · 飞出去能打，飞回来也能背刺",
				"ease": 3, "range_score": 3, "pressure": 4,
				"how_to_play": "只有 2 发但会自动飞回你手里不用捡！按 E 甩出后它会追踪你当前位置返航；按 Q 聚力【滞空旋斩】飞到准星处原地扩张旋转 1.2 秒当电锯封路，随后再高速旋回。",
				"combo_tip": "「横向拉回程」：扔出去后立刻向侧面大步走位或右键突进，回程飞镖会拐出一道刁钻斜线，专切对手后背！",
				"counter_tip": "手头没镖时正面对拼会很虚，别一口气把两发同时往同一方向全丢出去，留一发防身。",
			}
		&"spread":
			return {
				"tagline": "中近压制王 · 扇形覆盖让走位无处可躲",
				"ease": 5, "range_score": 2, "pressure": 4,
				"ammo_note": "9枚(3组)",
				"how_to_play": "按 E 一次扇形甩出 3 枚镖，近中距离覆盖面极广，对手光靠走位很难全躲开。按 Q 聚力【聚束三连射】把扇形收拢成一条 4° 细线，三发高速连点专打直线破防。",
				"combo_tip": "「先散后聚」：中距离先按 E 扇形逼对手交出右键突进，看到他突进落点立刻按 Q 聚束三连射抓落地！",
				"counter_tip": "射程只有 12m，远距离打不到人；而且高手一记正面斩反可以把三枚扇镖整批弹回来，近身别无脑贴脸乱喷。",
			}
		&"wire":
			return {
				"tagline": "高机动刺客 · 永不丢镖还能飞钩跨江",
				"ease": 2, "range_score": 4, "pressure": 4,
				"ammo_note": "1发(永不丢)",
				"how_to_play": "仅此 1 发但连着银丝永不丢失，对手弹反也抢不走！按 E 射出 12.5m，到达最远点（或飞行途中再按 E）立刻 23m/s 闪电拉回穿刺；按 Q 聚力【影索飞钩】射出 17m，抵达最远点或途中按 E/Q 直接 22m/s 飞跃过去！",
				"combo_tip": "「精准控距飞钩」：按 Q 射出影索后，飞到对手身侧或高台边缘时提前按 E/Q 立刻飞过去接左键忍刀斩杀！",
				"counter_tip": "飞钩飞行期间不是无敌的！别当着蓄好力的对手面直勾勾飞过去送人头，体力不足 20 时飞钩会自动降级为高速收回。",
			}
		&"split":
			return {
				"tagline": "侧袭诡才 · 专破正面格挡的十字爆裂",
				"ease": 2, "range_score": 3, "pressure": 5,
				"how_to_play": "按 E 射出慢速母镖，飞到半路再按 E 立刻向左右 ±90° 炸出两枚高速子刃！按 Q 聚力【六刃星爆】耗至多 2 发，飞行中按 E 即可向四周绽放 6 方向星爆弹幕。",
				"combo_tip": "「擦身侧杀」：千万别瞄着人正脸打！故意偏开一个身位从他身侧擦过，平齐的瞬间按 E 垂直炸裂，正面刀根本挡不住！",
				"counter_tip": "母镖飞得偏慢，忘了按第二次 E 就白给了；先在演武场练熟“平齐瞬间按 E”的节奏，一旦上手极其无解。",
			}
		&"pincer":
			return {
				"tagline": "双弧剪杀 · 左右包抄让单向防御顾此失彼",
				"ease": 4, "range_score": 4, "pressure": 4,
				"ammo_note": "6枚(3组)",
				"how_to_play": "按 E 同时甩出左右两道弧镖，自动绕过中间柱子并在鼠标准星处交叉剪杀（地上有金色 X 标记）。按 Q 聚力【八字锁剪】交汇后会二次内折形成纵深 8 字双剪，专抓后撤步。",
				"combo_tip": "「X 点封走位」：把金色 X 交汇点放在对手身后半步，他往后退刚好撞进剪刀口，往前冲又会被你忍刀迎头痛击。",
				"counter_tip": "贴脸太近时双弧还没来得及收拢，中间是空档！保持中距离（6~12m）才是双弧最致命的甜点区。",
			}
		&"heavy":
			return {
				"tagline": "不可格挡 · 碾碎轻镖且只能躲避的暴力重轮",
				"ease": 4, "range_score": 3, "pressure": 5,
				"how_to_play": "按 E 甩出巨大风魔四镰轮，一路加速直接碾碎对面轻镖，且不可被斩反或打落（只能走位/突进躲避），到终点还原地锯旋 0.55 秒封路！按 Q 聚力【破阵狂轮】能弹反光墙一次、锯旋 1 秒并直接劈碎纸门。",
				"combo_tip": "「封路必杀」：看到对手刚用完右键突进或被逼入窄道，立刻甩风魔重轮压线——他既弹不回也磕不落，只能硬吃或被迫交突进！",
				"counter_tip": "只有 2 发且飞行初速慢，对手只要及时右键侧向突进就能轻松躲开，落空后记得留意回收或用忍刀近身补刀！",
			}
		&"delay":
			return {
				"tagline": "阵法宗师 · 先布阵再三向齐射绝杀",
				"ease": 2, "range_score": 4, "pressure": 5,
				"how_to_play": "按 E 甩出的镖会悬停在半空并一直盯着你鼠标指的方向，再按一次 E 立刻 28m/s 极速突刺！按 Q 聚力【三星悬阵】一次摆出 3 枚三角阵，再按 E 三刃汇聚一点！",
				"combo_tip": "「布阵拉夹角」：先按 Q 摆好三星阵，自己马上向侧面跑开把对手夹在中间，再按 E 齐射形成无解交叉火力！",
				"counter_tip": "悬停时间有限，别顾着走位忘了按 E 引爆；对付悬月镖时要趁它刚悬停立刻突进离开准星汇聚点。",
			}
		&"smoke":
			return {
				"tagline": "雾中鬼影 · 铺开主场享受 500ms 超级斩反",
				"ease": 3, "range_score": 3, "pressure": 3,
				"how_to_play": "按 E 沿途铺出一条扩张水墨烟带，遮蔽视野的同时，身处墨雾里移速 +30%、忍刀斩反窗口狂增至 500ms！按 Q 聚力【泼墨影袭】铺出超宽浓墨带，同时脚下爆墨送你一次免费影滑步。",
				"combo_tip": "「开雾强打」：按 Q 脚下爆墨贴脸冲进烟雾，仗着 500ms 超长斩反窗口跟对面近身拼刀弹镖，容错率高到离谱！",
				"counter_tip": "墨雾增益敌我共享！别把烟雾铺到对面脚下帮他加速，尽量铺在自己脚边控制交战区。",
			}
		&"meteor":
			return {
				"tagline": "高抛重炮 · 无视高墙与掩体的范围震杀",
				"ease": 4, "range_score": 4, "pressure": 5,
				"how_to_play": "按 E 高抛越过一切石柱与纸门，落地炸出 1.95m 范围震杀（正面磕也要耗 45 体）。按 Q 聚力【陨星天坠】展开 2.55m 超大红圈，最远抛 13.5m + 60 体破防 + 四向迸射致命碎刃！",
				"combo_tip": "「赶出掩体」：专治在柱子后或障子屋里死守的对手，红圈一落他必交右键突进，你直接拿刀堵他突进方向。",
				"counter_tip": "落地前地面有红圈预告，贴脸互殴时千万别往自己脚下砸——落星震波连自己也会炸死！",
			}
		_:
			return {
				"tagline": "影流秘传暗器",
				"ease": 3, "range_score": 3, "pressure": 3,
				"how_to_play": "按 E 投掷普通飞镖，按 Q 自动聚力释放专属奥义。",
				"combo_tip": "结合右键影步突进与忍刀斩反灵活变招。",
				"counter_tip": "留意体力与落地飞镖位置，及时回收。",
			}


func _cn_num(n: int) -> String:
	const MAP: Array[String] = ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二"]
	if n >= 0 and n < MAP.size():
		return MAP[n]
	return str(n)


# ------------------------------------------------------------------------------
# Clean Woodblock Typography & Minimal Accent Helpers (No Heavy Nested Boxes!)
# ------------------------------------------------------------------------------
func _add_right_title(title_txt: String, sub_txt: String, accent: Color) -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	_right_page_box.add_child(vb)
	vb.add_child(_make_label(title_txt, 22, INK_TITLE, HORIZONTAL_ALIGNMENT_LEFT, false, true))
	var sub := _make_label(sub_txt, 12, accent, HORIZONTAL_ALIGNMENT_LEFT, true)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub)


func _add_section_block(heading: String, accent: Color, body_txt: String) -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_right_page_box.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 7)
	var mark := ColorRect.new()
	mark.custom_minimum_size = Vector2(3, 15)
	mark.color = accent
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(mark)
	hdr.add_child(_make_label(heading, 14, accent, HORIZONTAL_ALIGNMENT_LEFT, true))
	vb.add_child(hdr)

	var body := _make_label(body_txt, 12, INK_BODY, HORIZONTAL_ALIGNMENT_LEFT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(body)


func _add_brush_rule() -> void:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.46, 0.34, 0.20, 0.34)
	_right_page_box.add_child(line)


func _make_ink_seal_tag(txt: String, col: Color, min_w: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(min_w, 24)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(col.r, col.g, col.b, 0.92), Color(0.22, 0.14, 0.08, 0.78), 6, 2, 1, 1, 1))
	var lbl := _make_label(txt, 12, IVORY_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, true, false, true)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(lbl)
	return p


func _make_ink_rating(label_txt: String, score: int, col: Color) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.add_child(_make_label(label_txt, 11, INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	var dots := ""
	for i in range(5):
		dots += "●" if i < score else "○"
	hb.add_child(_make_label(dots, 12, col, HORIZONTAL_ALIGNMENT_LEFT, true))
	return hb


func _make_scroll_btn(txt: String, accent: Color, w: float, h: float, font_sz: int, is_primary: bool = false) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(w, h)
	var f := UISumieArt.get_bold_font()
	if f != null:
		btn.add_theme_font_override("font", f)
	btn.add_theme_font_size_override("font_size", font_sz)
	var bg_n: Color = Color(VERMILION.r, VERMILION.g, VERMILION.b, 0.94) if is_primary else Color(0.22, 0.17, 0.125, 0.92)
	var bg_h: Color = Color(VERMILION_BRIGHT.r, VERMILION_BRIGHT.g, VERMILION_BRIGHT.b, 0.98) if is_primary else Color(0.30, 0.23, 0.165, 0.96)
	var bd_n: Color = Color(0.36, 0.10, 0.08, 0.90) if is_primary else Color(accent.r, accent.g, accent.b, 0.72)
	btn.add_theme_stylebox_override("normal", UISumieArt.make_flat_box(bg_n, bd_n, 8, 4, 1, 2, 2))
	btn.add_theme_stylebox_override("hover", UISumieArt.make_flat_box(bg_h, Color(0.84, 0.68, 0.36, 0.95), 8, 4, 1, 2, 2))
	btn.add_theme_stylebox_override("pressed", UISumieArt.make_flat_box(bg_n.darkened(0.15), IVORY_LIGHT, 8, 4, 1, 2, 2))
	btn.add_theme_stylebox_override("disabled", UISumieArt.make_flat_box(Color(0.62, 0.54, 0.40, 0.50), Color(0.45, 0.36, 0.24, 0.40), 8, 4, 1, 1, 1))
	btn.add_theme_color_override("font_color", IVORY_LIGHT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.38, 0.30, 0.20, 0.65))
	return btn


func _make_label(txt: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, is_bold: bool = false, is_display: bool = false, light_on_dark: bool = false) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = align
	var f: Font = UISumieArt.get_display_font() if is_display else (UISumieArt.get_bold_font() if is_bold else UISumieArt.get_body_font())
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	if light_on_dark:
		lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.50))
		lbl.add_theme_constant_override("shadow_offset_x", 1)
		lbl.add_theme_constant_override("shadow_offset_y", 1)
	else:
		lbl.add_theme_color_override("font_shadow_color", Color(0.96, 0.91, 0.78, 0.28))
		lbl.add_theme_constant_override("shadow_offset_x", 0)
		lbl.add_theme_constant_override("shadow_offset_y", 1)
	return lbl
