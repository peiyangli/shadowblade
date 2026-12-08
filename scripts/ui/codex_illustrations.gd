class_name CodexIllustrationCanvas
extends Control

## Living Sumi-e Tactical Illustration Canvas for 《影流秘卷》 Left Pages.
## Draws hand-brushed ninja martial diagrams directly onto aged straw paper:
## - Controls / 4-Key Gesture Diagram
## - 4-Hit Katana Combo ("影流四式") Animated Sweep & Clash Diagram
## - Projectile Combat Rules (Deflect / Charge Feint / 4x Parry / Pickup)
## - All 12 Ranged Shurikens Animated E & Q Tactical Diagrams
## - Relics & Build Meridians / 8-Arena Terrain & Fog-of-War Diagrams

const INK_DARK := Color(0.11, 0.088, 0.068, 0.96)
const INK_MID := Color(0.24, 0.19, 0.14, 0.86)
const INK_FAINT := Color(0.36, 0.29, 0.20, 0.42)
const CINNABAR := Color(0.72, 0.16, 0.12, 0.96)
const CINNABAR_SOFT := Color(0.74, 0.18, 0.13, 0.24)
const INDIGO := Color(0.12, 0.38, 0.46, 0.96)
const INDIGO_SOFT := Color(0.14, 0.40, 0.48, 0.22)
const OCHRE := Color(0.58, 0.37, 0.11, 0.94)
const JADE := Color(0.18, 0.44, 0.26, 0.94)
const PAPER_HI := Color(0.95, 0.90, 0.76, 0.92)
const OBSIDIAN := Color(0.13, 0.11, 0.09, 0.94)

var _kind: StringName = &"basics"
var _weapon_id: StringName = &"straight"
var _anim_t: float = 0.65


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_illustration(kind: StringName, weapon_id: StringName = &"straight") -> void:
	_kind = kind
	_weapon_id = weapon_id
	_anim_t = 0.65
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_t += delta
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 40.0 or h < 40.0:
		return

	# Subtle hand-drawn woodblock illustration border (墨线画框 + 四角云纹)
	var pad: float = 6.0
	var rect := Rect2(pad, pad, w - pad * 2.0, h - pad * 2.0)
	draw_rect(rect, Color(0.74, 0.64, 0.46, 0.22))
	draw_rect(rect, Color(0.32, 0.23, 0.14, 0.45), false, 1.2)
	_draw_brush_corners(rect, Color(0.58, 0.22, 0.14, 0.62))

	match _kind:
		&"basics":
			_draw_basics_diagram(rect)
		&"katana":
			_draw_katana_diagram(rect)
		&"dart_rules":
			_draw_dart_rules_diagram(rect)
		&"weapon":
			_draw_weapon_diagram(rect, _weapon_id)
		&"lore_relics":
			_draw_relics_diagram(rect)
		&"lore_maps":
			_draw_maps_fog_diagram(rect)


# ------------------------------------------------------------------------------
# 1. Basics: 4-Key Ninja Body & Hand Gesture Diagram
# ------------------------------------------------------------------------------
func _draw_basics_diagram(r: Rect2) -> void:
	var cx: float = r.position.x + r.size.x * 0.50
	var cy: float = r.position.y + r.size.y * 0.46
	var p: float = fmod(_anim_t * 0.65, 1.0)

	# Central ink ground ring
	draw_arc(Vector2(cx, cy), 82.0, 0.0, TAU, 48, Color(0.32, 0.24, 0.16, 0.24), 1.4, true)
	draw_arc(Vector2(cx, cy), 48.0, 0.0, TAU, 36, Color(0.32, 0.24, 0.16, 0.18), 1.0, true)

	# WASD 4-direction movement arrows around bottom-left
	var move_c := Vector2(r.position.x + r.size.x * 0.24, r.position.y + r.size.y * 0.72)
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_draw_ink_arrow(move_c + dir * 14.0, move_c + dir * 38.0, INDIGO, 2.2)
	_draw_caption(Vector2(move_c.x, move_c.y + 52.0), "WASD 游走", INDIGO, 12)

	# Center player ninja silhouette
	_draw_ninja_silhouette(Vector2(cx, cy), 1.15, INK_DARK, INDIGO, "己")

	# Left-Click Katana Slash Arc (upper-right)
	var slash_r: float = 54.0
	var arc_a0: float = -1.15
	var arc_a1: float = 0.25
	_draw_sector_fill(Vector2(cx, cy), slash_r, arc_a0, arc_a1, Color(OCHRE.r, OCHRE.g, OCHRE.b, 0.22))
	draw_arc(Vector2(cx, cy), slash_r, arc_a0, arc_a1, 24, OCHRE, 3.0, true)
	_draw_caption(Vector2(cx + 82.0, cy - 52.0), "左键 · 斩反", OCHRE, 12)

	# Right-Click Dash Ghost Trail (left-upper)
	var dash_end := Vector2(cx - 88.0, cy - 36.0)
	_draw_dashed_line(Vector2(cx - 18.0, cy - 8.0), dash_end, INDIGO, 2.2, 6.0)
	_draw_ninja_silhouette(dash_end, 0.72, Color(INDIGO.r, INDIGO.g, INDIGO.b, 0.45), INDIGO, "")
	_draw_caption(Vector2(dash_end.x, dash_end.y - 34.0), "右键 · 影步突进", INDIGO, 12)

	# E Normal Shuriken Flight + Q Charged Vermilion Ray (to right target)
	var enemy_pos := Vector2(r.position.x + r.size.x * 0.80, r.position.y + r.size.y * 0.68)
	_draw_ninja_silhouette(enemy_pos, 0.92, CINNABAR, CINNABAR, "敌")

	var e_pt := Vector2(cx + 22.0, cy + 12.0).lerp(enemy_pos - Vector2(16.0, 8.0), p)
	_draw_dashed_line(Vector2(cx + 22.0, cy + 12.0), enemy_pos - Vector2(18.0, 8.0), INK_MID, 1.8, 7.0)
	UISumieArt.draw_weapon_glyph(self, &"straight", e_pt, 10.0, INK_DARK)
	_draw_caption(Vector2(cx + 96.0, cy + 52.0), "E 普镖 / Q 聚力", CINNABAR, 12)

	# Bottom Diagram Legend
	_draw_diagram_title(r, "身法手势示意 · 四键立身")


# ------------------------------------------------------------------------------
# 2. Katana: 4-Step Animated Combo ("影流四式")
# ------------------------------------------------------------------------------
func _draw_katana_diagram(r: Rect2) -> void:
	var step_idx: int = int(fmod(_anim_t * 0.75, 4.0))
	var sub_p: float = fmod(_anim_t * 0.75, 1.0)
	var cx: float = r.position.x + r.size.x * 0.44
	var cy: float = r.position.y + r.size.y * 0.50

	var step_names: Array[String] = ["壹式 · 拔刀斜斩", "贰式 · 反手横薙", "叁式 · 疾风突刺", "肆式 · 残月回旋斩"]
	var step_sub: Array[String] = ["100° 扇形 · 完美斩反", "155° 广扫 · 宽角磕镖", "2.65m 窄刺 · 0体精准反", "360° 旋斩 · 破防劈碎轻镖"]
	var step_cols: Array[Color] = [INK_DARK, INDIGO, OCHRE, CINNABAR]

	# Step indicator pills at top of illustration
	var pill_w: float = (r.size.x - 44.0) / 4.0
	for i in range(4):
		var px: float = r.position.x + 16.0 + float(i) * (pill_w + 4.0)
		var py: float = r.position.y + 16.0
		var is_cur: bool = (i == step_idx)
		var c: Color = step_cols[i]
		draw_rect(Rect2(px, py, pill_w, 22.0), Color(c.r, c.g, c.b, 0.88) if is_cur else Color(0.76, 0.67, 0.50, 0.65))
		draw_rect(Rect2(px, py, pill_w, 22.0), c, false, 1.2)
		_draw_caption(Vector2(px + pill_w * 0.5, py + 15.0), ["壹式", "贰式", "叁式", "肆式"][i], PAPER_HI if is_cur else INK_MID, 11)

	# Lunge movement arrow & ninja position
	var lunge_px: float = [22.0, 26.0, 56.0, 34.0][step_idx] * minf(1.0, sub_p * 2.2)
	var origin := Vector2(cx - 24.0, cy)
	var actor_p := origin + Vector2(lunge_px, 0.0)
	if lunge_px > 6.0:
		_draw_dashed_line(origin, actor_p, INK_FAINT, 2.0, 5.0)
		draw_circle(origin, 5.0, INK_FAINT)

	# Draw active hitbox geometry
	var col: Color = step_cols[step_idx]
	match step_idx:
		0: # 100 deg sector
			var a := deg_to_rad(50.0)
			_draw_sector_fill(actor_p, 88.0, -a, a, Color(col.r, col.g, col.b, 0.22))
			draw_arc(actor_p, 88.0, -a, a, 28, col, 3.5, true)
			draw_arc(actor_p, 72.0, -a, a, 24, OCHRE, 1.8, true)
		1: # 155 deg wide sweep
			var a := deg_to_rad(77.5)
			_draw_sector_fill(actor_p, 82.0, -a, a, Color(col.r, col.g, col.b, 0.22))
			draw_arc(actor_p, 82.0, -a, a, 32, col, 3.5, true)
		2: # 2.65m long narrow thrust rectangle
			var tr := Rect2(actor_p.x, actor_p.y - 20.0, 128.0, 40.0)
			draw_rect(tr, Color(col.r, col.g, col.b, 0.24))
			draw_rect(tr, col, false, 2.4)
			_draw_ink_arrow(actor_p + Vector2(12.0, 0.0), actor_p + Vector2(122.0, 0.0), col, 3.0)
		3: # 360 deg full ring
			draw_circle(actor_p, 96.0, Color(col.r, col.g, col.b, 0.20))
			draw_arc(actor_p, 96.0, 0.0, TAU, 48, col, 3.8, true)
			var spin_a: float = sub_p * TAU
			draw_arc(actor_p, 78.0, spin_a, spin_a + PI * 1.35, 28, OCHRE, 2.5, true)

	# Enemy target marker
	var target_p := Vector2(r.position.x + r.size.x * 0.78, cy)
	_draw_ninja_silhouette(target_p, 0.88, CINNABAR, CINNABAR, "敌")
	_draw_ninja_silhouette(actor_p, 1.05, INK_DARK, col, "己")

	# Active step caption
	_draw_caption(Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y - 52.0), step_names[step_idx], col, 15, true)
	_draw_caption(Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y - 32.0), step_sub[step_idx], INK_MID, 11)
	_draw_diagram_title(r, "动态招式图谱 · 自动循环演示")


# ------------------------------------------------------------------------------
# 3. Dart Rules: Parry Reflection, E-Deflect Drop, Q-Feint Cancel
# ------------------------------------------------------------------------------
func _draw_dart_rules_diagram(r: Rect2) -> void:
	var p: float = fmod(_anim_t * 0.55, 1.0)
	var x1: float = r.position.x + r.size.x * 0.22
	var x2: float = r.position.x + r.size.x * 0.78

	# Top Panel: Perfect Katana Parry -> Reflect & Owner Flip (up to 4x)
	var y_top: float = r.position.y + r.size.y * 0.28
	_draw_ninja_silhouette(Vector2(x1, y_top), 0.84, INK_DARK, INDIGO, "己")
	_draw_ninja_silhouette(Vector2(x2, y_top), 0.84, CINNABAR, CINNABAR, "敌")
	var mid_x: float = lerpf(x1 + 26.0, x2 - 26.0, 0.0 if p > 0.5 else 1.0 - p * 2.0)
	if p <= 0.5:
		var t_in: float = p * 2.0
		var pt := Vector2(lerpf(x2 - 24.0, x1 + 28.0, t_in), y_top - 8.0)
		_draw_dashed_line(Vector2(x2 - 24.0, y_top - 8.0), Vector2(x1 + 28.0, y_top - 8.0), CINNABAR, 1.8, 6.0)
		UISumieArt.draw_weapon_glyph(self, &"straight", pt, 9.0, CINNABAR)
	else:
		var t_out: float = (p - 0.5) * 2.0
		var pt := Vector2(lerpf(x1 + 28.0, x2 - 24.0, t_out), y_top + 8.0)
		draw_arc(Vector2(x1, y_top), 34.0, -0.8, 0.8, 16, OCHRE, 3.2, true)
		_draw_ink_arrow(Vector2(x1 + 30.0, y_top + 8.0), Vector2(x2 - 26.0, y_top + 8.0), OCHRE, 2.4)
		UISumieArt.draw_weapon_glyph(self, &"straight", pt, 10.0, OCHRE)
	_draw_caption(Vector2(r.position.x + r.size.x * 0.5, y_top - 36.0), "左键斩反 · 易主高速反飞（上限 4 次）", OCHRE, 12, true)

	# Middle Divider
	var y_div: float = r.position.y + r.size.y * 0.50
	draw_line(Vector2(r.position.x + 24.0, y_div), Vector2(r.position.x + r.size.x - 24.0, y_div), INK_FAINT, 1.0)

	# Bottom Panel: E-Key Dart Deflect Drop + Floor Pickup
	var y_bot: float = r.position.y + r.size.y * 0.72
	_draw_ninja_silhouette(Vector2(x1, y_bot), 0.84, INK_DARK, INDIGO, "己")
	_draw_ninja_silhouette(Vector2(x2, y_bot), 0.84, CINNABAR, CINNABAR, "敌")
	var clash_pt := Vector2(x1 + 52.0, y_bot)
	_draw_dashed_line(Vector2(x2 - 24.0, y_bot), clash_pt, CINNABAR, 1.8, 6.0)
	draw_arc(Vector2(x1, y_bot), 44.0, -0.55, 0.55, 14, INDIGO, 2.6, true)
	# Dropped pickup glowing on ground
	var drop_pt := Vector2(clash_pt.x + 14.0, y_bot + 26.0)
	draw_circle(drop_pt, 12.0 + sin(_anim_t * 4.0) * 2.0, Color(OCHRE.r, OCHRE.g, OCHRE.b, 0.26))
	UISumieArt.draw_weapon_glyph(self, &"straight", drop_pt, 8.0, INK_DARK)
	_draw_caption(Vector2(drop_pt.x + 58.0, drop_pt.y + 4.0), "落地发光可回收", OCHRE, 11)
	_draw_caption(Vector2(r.position.x + r.size.x * 0.5, y_bot - 36.0), "E 键出手磕镖 · 打落敌镖化拾取物", INDIGO, 12, true)

	_draw_diagram_title(r, "暗器攻防图解 · 斩反与回镖")


# ------------------------------------------------------------------------------
# 4. All 12 Shurikens: Bespoke Animated E (Ink) + Q (Cinnabar) Tactical Diagrams
# ------------------------------------------------------------------------------
func _draw_weapon_diagram(r: Rect2, wid: StringName) -> void:
	var p: float = fmod(_anim_t * 0.52, 1.0)
	var wdef: WeaponDefinition = _load_weapon_def(wid)

	# Top-left obsidian emblem medallion with crisp glowing vector glyph
	var med_c := Vector2(r.position.x + 48.0, r.position.y + 46.0)
	draw_circle(med_c, 30.0, OBSIDIAN)
	draw_arc(med_c, 30.0, 0.0, TAU, 32, Color(0.76, 0.58, 0.28, 0.90), 1.8, true)
	UISumieArt.draw_weapon_glyph(self, wid, med_c, 20.0, wdef.accent_color)
	_draw_caption(Vector2(med_c.x + 86.0, med_c.y - 6.0), wdef.display_name, INK_DARK, 18, true)
	_draw_caption(Vector2(med_c.x + 86.0, med_c.y + 13.0), UISumieArt.get_weapon_short_tag(wid), CINNABAR, 11, true)

	# Arena tactical stage sub-rect
	var st := Rect2(r.position.x + 18.0, r.position.y + 88.0, r.size.x - 36.0, r.size.y - 134.0)
	draw_rect(st, Color(0.76, 0.67, 0.49, 0.26))
	draw_rect(st, Color(0.42, 0.31, 0.19, 0.36), false, 1.0)

	var p_me := Vector2(st.position.x + st.size.x * 0.16, st.position.y + st.size.y * 0.55)
	var p_en := Vector2(st.position.x + st.size.x * 0.84, st.position.y + st.size.y * 0.45)

	match wid:
		&"straight":
			_draw_ninja_silhouette(p_me, 0.85, INK_DARK, INDIGO, "己")
			_draw_ninja_silhouette(p_en, 0.85, CINNABAR, CINNABAR, "敌")
			# E normal line (upper)
			var e_a := p_me + Vector2(18.0, -14.0)
			var e_b := p_en + Vector2(-18.0, -14.0)
			_draw_dashed_line(e_a, e_b, INK_DARK, 2.0, 7.0)
			UISumieArt.draw_weapon_glyph(self, wid, e_a.lerp(e_b, p), 9.0, INK_DARK)
			# Q snipe crimson beam (lower, faster)
			var q_a := p_me + Vector2(18.0, 14.0)
			var q_b := p_en + Vector2(-18.0, 14.0)
			draw_line(q_a, q_b, Color(CINNABAR.r, CINNABAR.g, CINNABAR.b, 0.35), 4.0)
			draw_line(q_a, q_b, CINNABAR, 1.8)
			var qp: float = fmod(p * 1.5, 1.0)
			UISumieArt.draw_weapon_glyph(self, wid, q_a.lerp(q_b, qp), 11.0, CINNABAR)

		&"curve":
			# Central stone pillar blocking straight LOS
			var pil := Vector2(st.position.x + st.size.x * 0.50, st.position.y + st.size.y * 0.50)
			_draw_stone_pillar(pil, 20.0)
			_draw_ninja_silhouette(p_me, 0.85, INK_DARK, INDIGO, "己")
			_draw_ninja_silhouette(p_en, 0.85, CINNABAR, CINNABAR, "敌")
			# E upper gentle arc & Q deep lower hook
			var e_pts := _sample_quad_bezier(p_me, Vector2(pil.x, pil.y - 76.0), p_en, 24)
			var q_pts := _sample_quad_bezier(p_me, Vector2(pil.x + 16.0, pil.y + 104.0), p_en, 24)
			_draw_poly_curve(e_pts, INK_DARK, 2.0)
			_draw_poly_curve(q_pts, CINNABAR, 2.6)
			UISumieArt.draw_weapon_glyph(self, wid, _point_along_poly(e_pts, p), 9.0, INK_DARK)
			UISumieArt.draw_weapon_glyph(self, wid, _point_along_poly(q_pts, p), 11.0, CINNABAR)

		&"ricochet":
			# Top & bottom reflective moonstone walls
			var w_top: float = st.position.y + 12.0
			var w_bot: float = st.position.y + st.size.y - 12.0
			draw_line(Vector2(st.position.x + 12.0, w_top), Vector2(st.position.x + st.size.x - 12.0, w_top), INDIGO, 4.0)
			draw_line(Vector2(st.position.x + 12.0, w_bot), Vector2(st.position.x + st.size.x - 12.0, w_bot), INDIGO, 4.0)
			_draw_stone_pillar(Vector2(st.position.x + st.size.x * 0.50, st.position.y + st.size.y * 0.52), 18.0)
			_draw_ninja_silhouette(p_me, 0.82, INK_DARK, INDIGO, "己")
			_draw_ninja_silhouette(p_en, 0.82, CINNABAR, CINNABAR, "敌")
			var b1 := Vector2(st.position.x + st.size.x * 0.36, w_top + 4.0)
			var b2 := Vector2(st.position.x + st.size.x * 0.62, w_bot - 4.0)
			var b3 := Vector2(st.position.x + st.size.x * 0.78, w_top + 4.0)
			var pts: PackedVector2Array = [p_me, b1, b2, b3, p_en]
			_draw_poly_curve(pts, CINNABAR, 2.2)
			for bp: Vector2 in [b1, b2, b3]:
				draw_circle(bp, 4.5, OCHRE)
			UISumieArt.draw_weapon_glyph(self, wid, _point_along_poly(pts, p), 10.0, CINNABAR)

		&"boomerang":
			_draw_ninja_silhouette(p_me, 0.85, INK_DARK, INDIGO, "己")
			_draw_ninja_silhouette(p_en, 0.85, CINNABAR, CINNABAR, "敌")
			var apex := Vector2(st.position.x + st.size.x * 0.74, st.position.y + st.size.y * 0.42)
			var out_pts := _sample_quad_bezier(p_me, Vector2(st.position.x + st.size.x * 0.48, st.position.y + st.size.y * 0.20), apex, 20)
			var ret_pts := _sample_quad_bezier(apex, Vector2(st.position.x + st.size.x * 0.48, st.position.y + st.size.y * 0.82), p_me, 20)
			_draw_poly_curve(out_pts, INK_DARK, 2.0)
			_draw_poly_curve(ret_pts, INDIGO, 2.0)
			# Q hover saw zone at apex
			draw_circle(apex, 24.0, CINNABAR_SOFT)
			draw_arc(apex, 24.0, _anim_t * 4.0, _anim_t * 4.0 + PI * 1.4, 24, CINNABAR, 2.4, true)
			var pos := _point_along_poly(out_pts, p * 2.0) if p < 0.5 else _point_along_poly(ret_pts, (p - 0.5) * 2.0)
			UISumieArt.draw_weapon_glyph(self, wid, pos, 11.0, INK_DARK)

		&"spread":
			_draw_ninja_silhouette(p_me, 0.85, INK_DARK, INDIGO, "己")
			_draw_ninja_silhouette(p_en, 0.85, CINNABAR, CINNABAR, "敌")
			# E 24-deg 3-dart fan
			for ang_deg: float in [-20.0, 0.0, 20.0]:
				var dir := Vector2.RIGHT.rotated(deg_to_rad(ang_deg))
				var end_p := p_me + dir * (st.size.x * 0.66)
				_draw_dashed_line(p_me + dir * 16.0, end_p, INK_DARK, 1.8, 6.0)
				UISumieArt.draw_weapon_glyph(self, wid, (p_me + dir * 16.0).lerp(end_p, p), 8.0, INK_DARK)
			# Q tight 3-burst beam
			var q_end := p_me + Vector2(st.size.x * 0.68, 0.0)
			draw_line(p_me + Vector2(18.0, 0.0), q_end, CINNABAR, 2.4)
			for k in range(3):
				var kp: float = fmod(p + float(k) * 0.14, 1.0)
				UISumieArt.draw_weapon_glyph(self, wid, (p_me + Vector2(18.0, 0.0)).lerp(q_end, kp), 9.0, CINNABAR)

		&"wire":
			# River chasm in the middle to showcase grapple crossing!
			var river_x: float = st.position.x + st.size.x * 0.44
			draw_rect(Rect2(river_x, st.position.y + 4.0, st.size.x * 0.22, st.size.y - 8.0), INDIGO_SOFT)
			_draw_caption(Vector2(river_x + st.size.x * 0.11, st.position.y + 18.0), "暗江/障碍", INDIGO, 10)
			var anchor_p := Vector2(st.position.x + st.size.x * 0.86, st.position.y + st.size.y * 0.42)
			_draw_stone_pillar(anchor_p + Vector2(10.0, 0.0), 12.0)
			_draw_ninja_silhouette(p_me, 0.84, INK_DARK, INDIGO, "己")
			_draw_ninja_silhouette(Vector2(st.position.x + st.size.x * 0.72, st.position.y + st.size.y * 0.62), 0.80, CINNABAR, CINNABAR, "敌")
			# Silver-ink tether line + animated grapple zip
			draw_line(p_me, anchor_p, INK_DARK, 1.8)
			UISumieArt.draw_weapon_glyph(self, wid, anchor_p, 10.0, INDIGO)
			var zip_p := p_me.lerp(anchor_p - Vector2(16.0, 0.0), p)
			_draw_ink_arrow(p_me + Vector2(16.0, -10.0), anchor_p + Vector2(-18.0, -10.0), CINNABAR, 2.2)
			_draw_ninja_silhouette(zip_p, 0.62, Color(CINNABAR.r, CINNABAR.g, CINNABAR.b, 0.55), CINNABAR, "")

		&"split":
			_draw_ninja_silhouette(p_me, 0.84, INK_DARK, INDIGO, "己")
			var split_pt := Vector2(st.position.x + st.size.x * 0.54, p_me.y)
			_draw_ninja_silhouette(Vector2(split_pt.x, st.position.y + st.size.y * 0.18), 0.80, CINNABAR, CINNABAR, "敌")
			# Mother dart travel
			_draw_dashed_line(p_me + Vector2(16.0, 0.0), split_pt, INK_DARK, 2.0, 6.0)
			draw_circle(split_pt, 5.5, OCHRE)
			# E ±90 deg split
			var up_p := split_pt + Vector2(0.0, -st.size.y * 0.38)
			var dn_p := split_pt + Vector2(0.0, st.size.y * 0.34)
			_draw_ink_arrow(split_pt, up_p, INK_DARK, 2.2)
			_draw_ink_arrow(split_pt, dn_p, INK_DARK, 2.2)
			# Q 6-way star burst
			for k in range(6):
				var ang: float = deg_to_rad(30.0 + float(k) * 60.0)
				var sp_end := split_pt + Vector2(cos(ang), sin(ang)) * 54.0
				_draw_dashed_line(split_pt, sp_end, CINNABAR, 1.6, 5.0)
			if p < 0.45:
				UISumieArt.draw_weapon_glyph(self, wid, p_me.lerp(split_pt, p / 0.45), 10.0, INK_DARK)
			else:
				var bp: float = (p - 0.45) / 0.55
				UISumieArt.draw_weapon_glyph(self, wid, split_pt.lerp(up_p, bp), 9.0, CINNABAR)
				UISumieArt.draw_weapon_glyph(self, wid, split_pt.lerp(dn_p, bp), 9.0, CINNABAR)

		&"pincer":
			var pil := Vector2(st.position.x + st.size.x * 0.46, st.position.y + st.size.y * 0.50)
			_draw_stone_pillar(pil, 17.0)
			_draw_ninja_silhouette(p_me, 0.84, INK_DARK, INDIGO, "己")
			var cross_pt := Vector2(st.position.x + st.size.x * 0.72, pil.y)
			_draw_ninja_silhouette(cross_pt, 0.84, CINNABAR, CINNABAR, "敌")
			var top_arc := _sample_quad_bezier(p_me, Vector2(pil.x, pil.y - 72.0), cross_pt, 20)
			var bot_arc := _sample_quad_bezier(p_me, Vector2(pil.x, pil.y + 72.0), cross_pt, 20)
			_draw_poly_curve(top_arc, INK_DARK, 2.0)
			_draw_poly_curve(bot_arc, INK_DARK, 2.0)
			# Q figure-8 secondary inward cross
			var far_pt := Vector2(st.position.x + st.size.x * 0.90, pil.y)
			var q_top := _sample_quad_bezier(cross_pt, Vector2(cross_pt.x + 24.0, pil.y + 38.0), far_pt, 14)
			var q_bot := _sample_quad_bezier(cross_pt, Vector2(cross_pt.x + 24.0, pil.y - 38.0), far_pt, 14)
			_draw_poly_curve(q_top, CINNABAR, 2.0)
			_draw_poly_curve(q_bot, CINNABAR, 2.0)
			UISumieArt.draw_weapon_glyph(self, wid, _point_along_poly(top_arc, p), 9.0, INDIGO)
			UISumieArt.draw_weapon_glyph(self, wid, _point_along_poly(bot_arc, p), 9.0, INDIGO)

		&"heavy":
			_draw_ninja_silhouette(p_me, 0.84, INK_DARK, INDIGO, "己")
			_draw_ninja_silhouette(p_en, 0.84, CINNABAR, CINNABAR, "敌")
			var saw_p := (p_me + Vector2(22.0, 0.0)).lerp(p_en - Vector2(22.0, 0.0), p)
			draw_line(p_me + Vector2(20.0, 0.0), p_en - Vector2(20.0, 0.0), CINNABAR, 3.0)
			# Crushed enemy light dart sparks
			var mid_p := p_me.lerp(p_en, 0.50)
			draw_circle(mid_p, 10.0, Color(OCHRE.r, OCHRE.g, OCHRE.b, 0.28))
			_draw_caption(Vector2(mid_p.x, mid_p.y - 22.0), "碾碎轻镖", OCHRE, 10, true)
			# Giant spinning fuma wheel
			draw_circle(saw_p, 22.0, CINNABAR_SOFT)
			UISumieArt.draw_weapon_glyph(self, wid, saw_p, 16.0, CINNABAR)

		&"delay":
			_draw_ninja_silhouette(p_me, 0.84, INK_DARK, INDIGO, "己")
			_draw_ninja_silhouette(p_en, 0.84, CINNABAR, CINNABAR, "敌")
			var stars: Array[Vector2] = [
				Vector2(st.position.x + st.size.x * 0.42, st.position.y + st.size.y * 0.24),
				Vector2(st.position.x + st.size.x * 0.34, st.position.y + st.size.y * 0.52),
				Vector2(st.position.x + st.size.x * 0.44, st.position.y + st.size.y * 0.78),
			]
			for s_pt: Vector2 in stars:
				draw_circle(s_pt, 8.0, Color(OCHRE.r, OCHRE.g, OCHRE.b, 0.24))
				_draw_dashed_line(s_pt, p_en, CINNABAR, 1.8, 6.0)
				var dp := s_pt.lerp(p_en, maxf(0.0, (p - 0.35) / 0.65))
				UISumieArt.draw_weapon_glyph(self, wid, dp, 9.0, OCHRE if p < 0.35 else CINNABAR)

		&"smoke":
			_draw_ninja_silhouette(p_me, 0.84, INK_DARK, INDIGO, "己")
			_draw_ninja_silhouette(p_en, 0.84, CINNABAR, CINNABAR, "敌")
			# Expanding trail of ink-mist clouds
			for i in range(5):
				var t_c: float = 0.18 + float(i) * 0.16
				var cp := p_me.lerp(p_en, t_c)
				var rad: float = 16.0 + float(i) * 5.0 + sin(_anim_t * 2.5 + float(i)) * 2.5
				draw_circle(cp, rad, Color(0.14, 0.22, 0.26, 0.24))
				draw_arc(cp, rad, 0.0, TAU, 24, Color(INDIGO.r, INDIGO.g, INDIGO.b, 0.45), 1.2, true)
			UISumieArt.draw_weapon_glyph(self, wid, p_me.lerp(p_en, p), 10.0, INDIGO)
			_draw_caption(Vector2(st.position.x + st.size.x * 0.50, st.position.y + st.size.y - 16.0), "雾中移速+30% · 斩反500ms", INDIGO, 11, true)

		&"meteor":
			# Tall wall in middle that lobbed arc flies OVER
			var wall_x: float = st.position.x + st.size.x * 0.48
			draw_rect(Rect2(wall_x - 8.0, st.position.y + st.size.y * 0.28, 16.0, st.size.y * 0.54), Color(0.32, 0.24, 0.16, 0.82))
			_draw_ninja_silhouette(p_me, 0.84, INK_DARK, INDIGO, "己")
			_draw_ninja_silhouette(p_en, 0.84, CINNABAR, CINNABAR, "敌")
			var arc_pts := _sample_quad_bezier(p_me, Vector2(wall_x, st.position.y - 18.0), p_en, 24)
			_draw_poly_curve(arc_pts, CINNABAR, 2.4)
			# Impact shockwave & 4-way shrapnel
			var blast_r: float = 28.0 + sin(_anim_t * 4.5) * 4.0
			draw_circle(p_en, blast_r, CINNABAR_SOFT)
			draw_arc(p_en, blast_r, 0.0, TAU, 28, CINNABAR, 2.2, true)
			for d_ang: float in [45.0, 135.0, 225.0, 315.0]:
				var dv := Vector2.RIGHT.rotated(deg_to_rad(d_ang))
				_draw_ink_arrow(p_en + dv * 12.0, p_en + dv * 38.0, OCHRE, 1.8)
			UISumieArt.draw_weapon_glyph(self, wid, _point_along_poly(arc_pts, p), 11.0, CINNABAR)

	# Bottom Legend Bar (Ink = E, Cinnabar = Q)
	var ly: float = r.position.y + r.size.y - 26.0
	draw_line(Vector2(r.position.x + 26.0, ly), Vector2(r.position.x + 50.0, ly), INK_DARK, 2.6)
	_draw_caption(Vector2(r.position.x + 98.0, ly + 4.0), "墨线 · E 常规", INK_DARK, 11)
	draw_line(Vector2(r.position.x + r.size.x * 0.52, ly), Vector2(r.position.x + r.size.x * 0.52 + 24.0, ly), CINNABAR, 2.6)
	_draw_caption(Vector2(r.position.x + r.size.x * 0.52 + 72.0, ly + 4.0), "朱砂 · Q 奥义", CINNABAR, 11)


# ------------------------------------------------------------------------------
# 5. Lore (Upper): 6 Talisman Seals + 8 Meridian Star Map
# ------------------------------------------------------------------------------
func _draw_relics_diagram(r: Rect2) -> void:
	_draw_caption(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 26.0), "残月降符 · 六道灵符印记", CINNABAR, 14, true)
	var icfg := ArenaItemConfig.load_default()
	var cols: int = 3
	var cell_w: float = (r.size.x - 44.0) / 3.0
	var cell_h: float = 86.0
	for i in range(ArenaItemConfig.ALL_ITEM_IDS.size()):
		var iid: StringName = ArenaItemConfig.ALL_ITEM_IDS[i]
		var m: Dictionary = icfg.get_item_meta(iid)
		var raw_c: Color = m["color"]
		var lum: float = raw_c.r * 0.299 + raw_c.g * 0.587 + raw_c.b * 0.114
		var col: Color = raw_c.darkened(clampf((lum - 0.30) * 0.95, 0.28, 0.56)) if lum > 0.48 else raw_c
		var gx: int = i % cols
		var gy: int = i / cols
		var cx: float = r.position.x + 22.0 + float(gx) * cell_w + cell_w * 0.5
		var cy: float = r.position.y + 82.0 + float(gy) * cell_h
		# Traditional vertical talisman strip (灵符纸签)
		var tr := Rect2(cx - 22.0, cy - 32.0, 44.0, 52.0)
		draw_rect(tr, Color(0.92, 0.85, 0.68, 0.90))
		draw_rect(tr, col, false, 2.0)
		draw_line(Vector2(cx, tr.position.y + 6.0), Vector2(cx, tr.position.y + 12.0), col, 2.0)
		_draw_caption(Vector2(cx, cy + 2.0), String(m["short"]), col, 13, true)
		_draw_caption(Vector2(cx, cy + 32.0), String(m["name"]).split(" · ")[0], INK_MID, 10)

	# Lower half: 8-Meridian Octagon Radar Motif (忍道八脉图)
	var oct_c := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.73)
	var oct_r: float = 64.0
	var labels: Array[String] = ["疾风", "气海", "瞬身", "破空", "暗器", "巨刃", "明镜", "蓄势"]
	var pts := PackedVector2Array()
	for k in range(8):
		var ang: float = -PI * 0.5 + float(k) * (TAU / 8.0)
		var pt := oct_c + Vector2(cos(ang), sin(ang)) * oct_r
		pts.append(pt)
		draw_line(oct_c, pt, INK_FAINT, 1.0)
		draw_circle(pt, 4.0, OCHRE)
		var lpt := oct_c + Vector2(cos(ang), sin(ang)) * (oct_r + 16.0)
		_draw_caption(lpt + Vector2(0.0, 4.0), labels[k], INK_DARK, 10, true)
	pts.append(pts[0])
	_draw_poly_curve(pts, INDIGO, 1.8)
	_draw_diagram_title(r, "灵符与八脉星图 · 双方公平同规")


# ------------------------------------------------------------------------------
# 6. Lore (Lower): Fog of War Vision Cone + Grass Stealth + Sound Ripples
# ------------------------------------------------------------------------------
func _draw_maps_fog_diagram(r: Rect2) -> void:
	var p: float = fmod(_anim_t * 0.55, 1.0)
	var cx: float = r.position.x + r.size.x * 0.34
	var cy: float = r.position.y + r.size.y * 0.44

	# Ambient dark fog wash over right/outer area
	var st := Rect2(r.position.x + 18.0, r.position.y + 38.0, r.size.x - 36.0, r.size.y - 84.0)
	draw_rect(st, Color(0.18, 0.20, 0.22, 0.28))

	# 360° near awareness ring + forward wide vision sector
	draw_circle(Vector2(cx, cy), 44.0, Color(0.95, 0.89, 0.72, 0.55))
	_draw_sector_fill(Vector2(cx, cy), 132.0, -0.58, 0.58, Color(0.96, 0.90, 0.74, 0.58))
	draw_arc(Vector2(cx, cy), 132.0, -0.58, 0.58, 28, INDIGO, 2.0, true)
	_draw_ninja_silhouette(Vector2(cx, cy), 0.92, INK_DARK, INDIGO, "己")

	# Grass bush stealth patch
	var grass_p := Vector2(r.position.x + r.size.x * 0.68, r.position.y + r.size.y * 0.30)
	draw_circle(grass_p, 26.0, Color(JADE.r, JADE.g, JADE.b, 0.28))
	draw_arc(grass_p, 26.0, 0.0, TAU, 20, JADE, 1.5, true)
	_draw_caption(Vector2(grass_p.x, grass_p.y + 4.0), "草丛潜影", JADE, 11, true)

	# Animated sound ripple in fog (from enemy dashing / wind chime)
	var snd_p := Vector2(r.position.x + r.size.x * 0.70, r.position.y + r.size.y * 0.64)
	for k in range(3):
		var rp: float = fmod(p + float(k) * 0.33, 1.0)
		var rad: float = 8.0 + rp * 42.0
		draw_arc(snd_p, rad, 0.0, TAU, 28, Color(CINNABAR.r, CINNABAR.g, CINNABAR.b, (1.0 - rp) * 0.80), 1.8, true)
	_draw_caption(Vector2(snd_p.x, snd_p.y + 4.0), "突进声纹", CINNABAR, 11, true)

	_draw_caption(Vector2(cx, cy + 62.0), "周身感知 + 朝向前方视野", INK_DARK, 11, true)
	_draw_diagram_title(r, "暗夜迷雾与声纹破隐示意")


# ------------------------------------------------------------------------------
# Drawing Primitives
# ------------------------------------------------------------------------------
func _draw_brush_corners(r: Rect2, col: Color) -> void:
	var arm: float = 14.0
	var corners: Array[Array] = [
		[r.position, Vector2(1, 0), Vector2(0, 1)],
		[Vector2(r.position.x + r.size.x, r.position.y), Vector2(-1, 0), Vector2(0, 1)],
		[Vector2(r.position.x, r.position.y + r.size.y), Vector2(1, 0), Vector2(0, -1)],
		[r.position + r.size, Vector2(-1, 0), Vector2(0, -1)],
	]
	for c: Array in corners:
		var p0: Vector2 = c[0]
		var dx: Vector2 = c[1]
		var dy: Vector2 = c[2]
		draw_line(p0, p0 + dx * arm, col, 2.2)
		draw_line(p0, p0 + dy * arm, col, 2.2)


func _draw_ninja_silhouette(pos: Vector2, sc: float, col: Color, ring_col: Color, tag: String) -> void:
	draw_circle(pos, 14.0 * sc, Color(ring_col.r, ring_col.g, ring_col.b, 0.16))
	draw_arc(pos, 14.0 * sc, 0.0, TAU, 24, ring_col, 1.8, true)
	# Minimal ink ninja head + scarf tail
	draw_circle(pos, 7.5 * sc, col)
	var scarf := PackedVector2Array([
		pos + Vector2(-5.0, 2.0) * sc,
		pos + Vector2(-17.0, 7.0) * sc,
		pos + Vector2(-14.0, 12.0) * sc,
	])
	draw_colored_polygon(scarf, ring_col)
	if not tag.is_empty():
		_draw_caption(pos + Vector2(0.0, 4.0 * sc), tag, PAPER_HI, int(10 * sc), true)


func _draw_stone_pillar(pos: Vector2, rad: float) -> void:
	draw_rect(Rect2(pos.x - rad, pos.y - rad, rad * 2.0, rad * 2.0), Color(0.32, 0.25, 0.18, 0.78))
	draw_rect(Rect2(pos.x - rad, pos.y - rad, rad * 2.0, rad * 2.0), INK_DARK, false, 1.6)
	_draw_caption(pos + Vector2(0.0, 4.0), "柱", PAPER_HI, 10, true)


func _draw_sector_fill(center: Vector2, radius: float, a0: float, a1: float, col: Color) -> void:
	var pts := PackedVector2Array([center])
	var steps: int = 20
	for i in range(steps + 1):
		var a: float = lerpf(a0, a1, float(i) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	draw_colored_polygon(pts, col)


func _draw_ink_arrow(a: Vector2, b: Vector2, col: Color, width: float = 2.0) -> void:
	draw_line(a, b, col, width, true)
	var dir: Vector2 = (b - a).normalized()
	if dir.length_squared() < 0.01:
		return
	var left_w: Vector2 = b - dir * 8.0 + dir.orthogonal() * 4.5
	var right_w: Vector2 = b - dir * 8.0 - dir.orthogonal() * 4.5
	draw_colored_polygon(PackedVector2Array([b, left_w, right_w]), col)


func _draw_dashed_line(a: Vector2, b: Vector2, col: Color, width: float = 2.0, dash: float = 6.0) -> void:
	var total: float = a.distance_to(b)
	if total < 1.0:
		return
	var dir: Vector2 = (b - a) / total
	var d: float = 0.0
	while d < total:
		var d2: float = minf(total, d + dash)
		draw_line(a + dir * d, a + dir * d2, col, width, true)
		d += dash * 1.75


func _sample_quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var u: float = 1.0 - t
		out.append(u * u * p0 + 2.0 * u * t * p1 + t * t * p2)
	return out


func _draw_poly_curve(pts: PackedVector2Array, col: Color, width: float) -> void:
	if pts.size() >= 2:
		draw_polyline(pts, col, width, true)


func _point_along_poly(pts: PackedVector2Array, t: float) -> Vector2:
	if pts.is_empty():
		return Vector2.ZERO
	var ft: float = clampf(t, 0.0, 1.0) * float(pts.size() - 1)
	var idx: int = clampi(int(ft), 0, pts.size() - 2)
	return pts[idx].lerp(pts[idx + 1], ft - float(idx))


func _draw_caption(center: Vector2, txt: String, col: Color, sz: int = 11, bold: bool = false) -> void:
	var f: Font = UISumieArt.get_bold_font() if bold else UISumieArt.get_body_font()
	if f == null:
		return
	var tw: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sz).x
	draw_string(f, Vector2(center.x - tw * 0.5, center.y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _draw_diagram_title(r: Rect2, txt: String) -> void:
	_draw_caption(Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y - 10.0), txt, INK_MID, 11)


func _load_weapon_def(wid: StringName) -> WeaponDefinition:
	var path := "res://data/weapons/%s.tres" % String(wid)
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is WeaponDefinition:
			return res as WeaponDefinition
	return WeaponDefinition.create_default(wid)
