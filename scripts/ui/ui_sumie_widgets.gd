class_name UISumieWidgets
extends RefCounted

## Custom vector-drawn Sumi-e UI controls for Shadow Blade:
## - SumieCornerOrnament: brushed gold/accent corner brackets & katana notch accents
## - HankoSeal: authentic vertical vermilion calligraphy seal stamp
## - InkDivider: razor-tapered katana horizontal divider
## - WeaponGlyphIcon: crisp vector silhouette for all 11 shuriken types
## - StatPipMeter: glowing angled diamond/blade pips replacing ASCII blocks
## - ScoreMagatamaRow: luminous 3-win crescent/diamond pips for top HUD
## - MoonTimerDial: circular crescent-moon timer ring with urgency pulse
## - AmmoShurikenRack: visual icon-based ammo magazine
## - StaminaBladeBar: slanted action stamina blade with delayed drain trail, 35-cost dodge tick, and charge strip
## - InkCrosshair: combat-only dynamic sumi-e crosshair (charge shrink / overload flash / guard arc / curve arrow)

class SumieCornerOrnament extends Control:
	var accent_color: Color = UISumieArt.GOLD
	var corner_len: float = 16.0
	var line_w: float = 2.0
	var draw_top_bar: bool = true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not (get_parent() is Container):
			set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var c: Color = accent_color.lightened(0.18)
		var c_dim := Color(accent_color.r, accent_color.g, accent_color.b, accent_color.a * 0.42)
		var l: float = minf(corner_len, minf(w, h) * 0.25)
		var m: float = 1.5

		# Subtle full hairline border
		draw_rect(Rect2(Vector2(m, m), Vector2(w - m * 2.0, h - m * 2.0)), c_dim, false, 1.2)
		# Inner inset hairline on top/bottom
		if draw_top_bar:
			draw_line(Vector2(l + 10.0, 6.0), Vector2(w - l - 10.0, 6.0), Color(c.r, c.g, c.b, 0.28), 1.0, true)

		# 4 crisp Japanese lacquered corner L-brackets (inset cleanly inside Control bounds)
		# Top-left
		draw_polyline(PackedVector2Array([Vector2(m, m + l), Vector2(m, m), Vector2(m + l, m)]), c, line_w, true)
		# Top-right
		draw_polyline(PackedVector2Array([Vector2(w - m - l, m), Vector2(w - m, m), Vector2(w - m, m + l)]), c, line_w, true)
		# Bottom-left
		draw_polyline(PackedVector2Array([Vector2(m, h - m - l), Vector2(m, h - m), Vector2(m + l, h - m)]), c, line_w, true)
		# Bottom-right
		draw_polyline(PackedVector2Array([Vector2(w - m - l, h - m), Vector2(w - m, h - m), Vector2(w - m, h - m - l)]), c, line_w, true)

		# Tiny diamond corner rivets
		for pt: Vector2 in [Vector2(6.0, 6.0), Vector2(w - 6.0, 6.0), Vector2(6.0, h - 6.0), Vector2(w - 6.0, h - 6.0)]:
			draw_rect(Rect2(pt - Vector2(1.8, 1.8), Vector2(3.6, 3.6)), Color(c.r, c.g, c.b, 0.85), true)

class HankoSeal extends Control:
	var glyph: String = "影"
	var seal_color: Color = UISumieArt.VERMILION
	var glyph_size: int = 24
	var hollow_style: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_seal(p_glyph: String, p_color: Color = UISumieArt.VERMILION, p_size: int = 24, p_hollow: bool = false) -> void:
		glyph = p_glyph
		seal_color = p_color
		glyph_size = p_size
		hollow_style = p_hollow
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0))
		if r.size.x < 8.0 or r.size.y < 8.0:
			return
		var bg := Color(seal_color.r * 0.78, seal_color.g * 0.72, seal_color.b * 0.72, 0.90) if not hollow_style else Color(0.05, 0.04, 0.05, 0.65)
		draw_rect(r, bg, true)
		# Carved double seal border
		draw_rect(r, seal_color.lightened(0.16), false, 2.2)
		var inner := Rect2(r.position + Vector2(3.5, 3.5), r.size - Vector2(7.0, 7.0))
		draw_rect(inner, Color(1.0, 0.92, 0.85, 0.45) if not hollow_style else seal_color, false, 1.0)
		var font: Font = UISumieArt.get_display_font()
		if font == null:
			font = ThemeDB.fallback_font
		var text_col: Color = UISumieArt.PAPER_WHITE if not hollow_style else seal_color.lightened(0.18)
		var chars: int = glyph.length()
		if chars <= 1:
			var str_sz: Vector2 = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size)
			var baseline_y: float = size.y * 0.5 + font.get_ascent(glyph_size) * 0.36
			var pos := Vector2((size.x - str_sz.x) * 0.5, baseline_y)
			draw_string(font, pos, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size, text_col)
		else:
			# Vertical stacked 2-character Hanko stamp
			var step_h: float = (size.y - 10.0) / float(chars)
			for i in range(chars):
				var ch: String = glyph.substr(i, 1)
				var str_sz: Vector2 = font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size)
				var cy: float = 5.0 + step_h * (float(i) + 0.5) + font.get_ascent(glyph_size) * 0.34
				draw_string(font, Vector2((size.x - str_sz.x) * 0.5, cy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size, text_col)

class InkDivider extends Control:
	var accent_color: Color = UISumieArt.GOLD
	var center_diamond: bool = true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(40, 10)

	func _draw() -> void:
		var w: float = size.x
		var cy: float = size.y * 0.5
		if w < 10.0:
			return
		var c := accent_color
		# Tapered katana stroke polygon
		var pts := PackedVector2Array([
			Vector2(0.0, cy),
			Vector2(w * 0.20, cy - 1.3),
			Vector2(w * 0.50, cy - 1.7),
			Vector2(w * 0.80, cy - 1.3),
			Vector2(w, cy),
			Vector2(w * 0.80, cy + 1.3),
			Vector2(w * 0.50, cy + 1.7),
			Vector2(w * 0.20, cy + 1.3),
		])
		draw_colored_polygon(pts, Color(c.r, c.g, c.b, 0.52))
		draw_line(Vector2(w * 0.14, cy), Vector2(w * 0.86, cy), Color(c.r, c.g, c.b, 0.85), 1.0, true)
		if center_diamond:
			var d := 4.2
			var dia := PackedVector2Array([
				Vector2(w * 0.5, cy - d),
				Vector2(w * 0.5 + d, cy),
				Vector2(w * 0.5, cy + d),
				Vector2(w * 0.5 - d, cy),
			])
			draw_colored_polygon(dia, c.lightened(0.22))

class WeaponGlyphIcon extends Control:
	var weapon_id: StringName = &"straight"
	var glyph_color: Color = UISumieArt.PAPER_WHITE
	var active_glow: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_weapon(p_wid: StringName, p_col: Color, p_glow: bool = false) -> void:
		if weapon_id == p_wid and glyph_color == p_col and active_glow == p_glow:
			return
		weapon_id = p_wid
		glyph_color = p_col
		active_glow = p_glow
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r: float = minf(size.x, size.y) * 0.42
		if active_glow:
			draw_circle(c, r * 1.15, Color(glyph_color.r, glyph_color.g, glyph_color.b, 0.16))
			draw_arc(c, r * 1.05, 0.0, TAU, 24, Color(glyph_color.r, glyph_color.g, glyph_color.b, 0.45), 1.2, true)
		UISumieArt.draw_weapon_glyph(self, weapon_id, c, r, glyph_color)

class StatPipMeter extends Control:
	var level: int = 0
	var max_level: int = 5
	var accent_color: Color = UISumieArt.CYAN

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(118, 22)

	func set_values(p_lv: int, p_max: int, p_col: Color) -> void:
		level = p_lv
		max_level = maxi(1, p_max)
		accent_color = p_col
		queue_redraw()

	func _draw() -> void:
		var gap: float = 5.0
		var slant: float = 4.0
		var pip_h: float = 11.0
		var total_w: float = size.x - 6.0
		var pip_w: float = minf(22.0, (total_w - gap * float(max_level - 1)) / float(max_level))
		var used_w: float = pip_w * float(max_level) + gap * float(max_level - 1)
		var start_x: float = (size.x - used_w) * 0.5
		var y0: float = (size.y - pip_h) * 0.5
		var y1: float = y0 + pip_h

		for i in range(max_level):
			var x0: float = start_x + float(i) * (pip_w + gap)
			var x1: float = x0 + pip_w
			var poly := PackedVector2Array([
				Vector2(x0 + slant, y0),
				Vector2(x1 + slant, y0),
				Vector2(x1, y1),
				Vector2(x0, y1),
			])
			if i < level:
				draw_colored_polygon(poly, accent_color)
				# Subtle bright inner top sheen
				draw_line(Vector2(x0 + slant + 1.0, y0 + 1.5), Vector2(x1 + slant - 1.0, y0 + 1.5), Color(1.0, 1.0, 1.0, 0.55), 1.4, true)
			else:
				draw_colored_polygon(poly, Color(0.08, 0.095, 0.12, 0.85))
				draw_polyline(poly + PackedVector2Array([poly[0]]), Color(accent_color.r, accent_color.g, accent_color.b, 0.30), 1.1, true)

class ScoreMagatamaRow extends Control:
	var score: int = 0
	var max_wins: int = 3
	var accent_color: Color = UISumieArt.CYAN
	var align_right: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(90, 24)

	func set_score(p_score: int, p_max: int) -> void:
		if score != p_score or max_wins != p_max:
			score = p_score
			max_wins = maxi(1, p_max)
			queue_redraw()

	func _draw() -> void:
		var r: float = 7.5
		var spacing: float = 24.0
		var cy: float = size.y * 0.5
		for i in range(max_wins):
			var idx: int = (max_wins - 1 - i) if align_right else i
			var filled: bool = idx < score
			var cx: float = (size.x - 14.0 - float(i) * spacing) if align_right else (14.0 + float(i) * spacing)
			var c := Vector2(cx, cy)
			# Ornate diamond seal
			var dia := PackedVector2Array([
				c + Vector2(0.0, -r),
				c + Vector2(r * 0.85, 0.0),
				c + Vector2(0.0, r),
				c + Vector2(-r * 0.85, 0.0),
			])
			if filled:
				draw_circle(c, r * 1.45, Color(accent_color.r, accent_color.g, accent_color.b, 0.24))
				draw_colored_polygon(dia, accent_color)
				var core := PackedVector2Array([
					c + Vector2(0.0, -r * 0.45),
					c + Vector2(r * 0.38, 0.0),
					c + Vector2(0.0, r * 0.45),
					c + Vector2(-r * 0.38, 0.0),
				])
				draw_colored_polygon(core, Color(1.0, 0.98, 0.92, 0.92))
			else:
				draw_colored_polygon(dia, Color(0.06, 0.075, 0.10, 0.86))
				draw_polyline(dia + PackedVector2Array([dia[0]]), Color(accent_color.r, accent_color.g, accent_color.b, 0.45), 1.4, true)

class MoonTimerDial extends Control:
	var remaining_sec: float = 60.0
	var max_sec: float = 60.0
	var is_urgent: bool = false
	var pulse_phase: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(92, 62)

	var _last_disp_tenth: int = -1

	func update_timer(rem: float, total: float, delta: float) -> void:
		var clamped_rem: float = maxf(0.0, rem)
		var new_max: float = maxf(1.0, total)
		var new_urgent: bool = clamped_rem <= 15.0
		var disp_tenth: int = int(roundf(clamped_rem * 10.0))
		var changed: bool = (disp_tenth != _last_disp_tenth or absf(max_sec - new_max) > 0.01 or is_urgent != new_urgent)
		remaining_sec = clamped_rem
		max_sec = new_max
		is_urgent = new_urgent
		if is_urgent:
			pulse_phase += delta * 6.5
			changed = true
		else:
			pulse_phase = 0.0
		if changed:
			_last_disp_tenth = disp_tenth
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r: float = 27.0
		var ratio: float = clampf(remaining_sec / max_sec, 0.0, 1.0)
		var ring_col: Color = UISumieArt.VERMILION_BRIGHT if is_urgent else UISumieArt.GOLD
		if is_urgent:
			var pulse: float = 0.5 + 0.5 * sin(pulse_phase)
			draw_circle(c, r + 4.5 + pulse * 2.5, Color(UISumieArt.VERMILION.r, UISumieArt.VERMILION.g, UISumieArt.VERMILION.b, 0.18 + pulse * 0.14))

		# Dark obsidian moon backdrop
		draw_circle(c, r, Color(0.045, 0.055, 0.075, 0.95))
		draw_arc(c, r, 0.0, TAU, 36, Color(ring_col.r, ring_col.g, ring_col.b, 0.25), 2.2, true)
		# Progress sweep from 12 o'clock clockwise
		if ratio > 0.005:
			draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * ratio, 36, ring_col, 2.8, true)
		# Inner delicate moon ring
		draw_arc(c, r - 4.0, 0.0, TAU, 28, Color(UISumieArt.GOLD.r, UISumieArt.GOLD.g, UISumieArt.GOLD.b, 0.22), 1.0, true)

		var font: Font = UISumieArt.get_bold_font()
		if font == null:
			font = ThemeDB.fallback_font
		var txt: String = "%04.1f" % remaining_sec
		var fsz: int = 19
		var tw: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
		var ty: float = c.y + font.get_ascent(fsz) * 0.34
		var tcol: Color = UISumieArt.VERMILION_BRIGHT if is_urgent else UISumieArt.PAPER_WHITE
		draw_string(font, Vector2(c.x - tw.x * 0.5, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, tcol)

class AmmoShurikenRack extends Control:
	var weapon_id: StringName = &"straight"
	var ammo: int = 6
	var max_ammo: int = 6
	var accent_color: Color = UISumieArt.CYAN
	var pulse_t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(210, 26)

	func update_ammo(p_wid: StringName, p_ammo: int, p_max: int, p_col: Color, delta: float) -> void:
		var changed: bool = (weapon_id != p_wid or ammo != p_ammo or max_ammo != p_max or accent_color != p_col)
		weapon_id = p_wid
		ammo = p_ammo
		max_ammo = maxi(1, p_max)
		accent_color = p_col
		if ammo <= 0:
			pulse_t += delta * 6.0
			changed = true
		if changed:
			queue_redraw()

	func _draw() -> void:
		var count: int = mini(max_ammo, 12)
		var slot_r: float = 9.0 if count <= 6 else (7.5 if count <= 9 else 6.5)
		var step: float = minf(24.0, (size.x - 16.0) / float(maxi(1, count)))
		var total_w: float = step * float(count - 1)
		var start_x: float = (size.x - total_w) * 0.5
		var cy: float = size.y * 0.5

		if ammo <= 0:
			var p: float = 0.45 + 0.55 * absf(sin(pulse_t))
			draw_rect(Rect2(Vector2(6.0, 2.0), Vector2(size.x - 12.0, size.y - 4.0)), Color(UISumieArt.VERMILION.r, UISumieArt.VERMILION.g, UISumieArt.VERMILION.b, 0.16 * p), true)

		for i in range(count):
			var pos := Vector2(start_x + float(i) * step, cy)
			var is_loaded: bool = i < ammo
			if is_loaded:
				draw_circle(pos, slot_r * 1.15, Color(accent_color.r, accent_color.g, accent_color.b, 0.16))
				UISumieArt.draw_weapon_glyph(self, weapon_id, pos, slot_r, accent_color)
			else:
				var empty_col := Color(0.32, 0.36, 0.42, 0.42)
				if ammo <= 0:
					empty_col = Color(UISumieArt.VERMILION.r, UISumieArt.VERMILION.g, UISumieArt.VERMILION.b, 0.45)
				UISumieArt.draw_weapon_glyph(self, weapon_id, pos, slot_r * 0.86, empty_col, Color(0.05, 0.06, 0.08, 0.5))

class StaminaBladeBar extends Control:
	var stamina: float = 100.0
	var max_stamina: float = 100.0
	var dodge_cost: float = 35.0
	var _trail_stamina: float = 100.0
	var is_charging: bool = false
	var charge_ratio: float = 0.0
	var is_fully_charged: bool = false
	var overload_ratio: float = 1.0 # 1.0 -> 0.0 remaining hold time
	var _pulse_t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(560, 22)

	func update_state(
		p_stam: float,
		p_max: float,
		p_dodge_cost: float,
		p_charging: bool,
		p_charge_ratio: float,
		p_full: bool,
		p_overload_ratio: float,
		delta: float
	) -> void:
		var new_max: float = maxf(1.0, p_max)
		var new_stam: float = clampf(p_stam, 0.0, new_max)
		var new_cr: float = clampf(p_charge_ratio, 0.0, 1.0)
		var new_ov: float = clampf(p_overload_ratio, 0.0, 1.0)
		var prev_trail: float = _trail_stamina
		var new_trail: float = new_stam if new_stam > _trail_stamina else move_toward(_trail_stamina, new_stam, new_max * 0.65 * delta)
		var low_stam: bool = new_stam < p_dodge_cost
		var animating: bool = low_stam or p_full or absf(new_trail - prev_trail) > 0.05
		var changed: bool = (
			animating
			or absf(stamina - new_stam) > 0.05
			or absf(max_stamina - new_max) > 0.05
			or absf(dodge_cost - p_dodge_cost) > 0.05
			or is_charging != p_charging
			or absf(charge_ratio - new_cr) > 0.003
			or is_fully_charged != p_full
			or absf(overload_ratio - new_ov) > 0.003
		)
		stamina = new_stam
		max_stamina = new_max
		dodge_cost = p_dodge_cost
		_trail_stamina = new_trail
		is_charging = p_charging
		charge_ratio = new_cr
		is_fully_charged = p_full
		overload_ratio = new_ov
		if animating:
			_pulse_t += delta * (12.0 if is_fully_charged else 6.0)
		if changed:
			queue_redraw()

	func _draw() -> void:
		var pad_x: float = 10.0
		var slant: float = 9.0
		var y0: float = 8.0
		var y1: float = size.y - 2.0
		var bar_w: float = size.x - pad_x * 2.0 - slant
		if bar_w < 20.0:
			return
		var x0: float = pad_x

		# Integrated top Charge / Overload thin blade gauge
		if is_charging:
			var cy0: float = 1.0
			var cy1: float = 5.5
			var bg_c := PackedVector2Array([
				Vector2(x0 + slant, cy0), Vector2(x0 + slant + bar_w, cy0),
				Vector2(x0 + slant + bar_w - 3.0, cy1), Vector2(x0 + slant - 3.0, cy1),
			])
			draw_colored_polygon(bg_c, Color(0.08, 0.10, 0.14, 0.85))
			var fill_r: float = overload_ratio if is_fully_charged else charge_ratio
			var c_col: Color = UISumieArt.CYAN_BRIGHT.lerp(UISumieArt.GOLD_BRIGHT, charge_ratio)
			if is_fully_charged:
				var flash: float = 0.5 + 0.5 * sin(_pulse_t)
				c_col = UISumieArt.GOLD_BRIGHT.lerp(UISumieArt.VERMILION_BRIGHT, clampf(1.0 - overload_ratio + flash * 0.4, 0.0, 1.0))
			var fw: float = bar_w * fill_r
			if fw > 2.0:
				var fg_c := PackedVector2Array([
					Vector2(x0 + slant, cy0), Vector2(x0 + slant + fw, cy0),
					Vector2(x0 + slant + fw - 3.0, cy1), Vector2(x0 + slant - 3.0, cy1),
				])
				draw_colored_polygon(fg_c, c_col)

		# Slanted main stamina blade background
		var bg_poly := PackedVector2Array([
			Vector2(x0 + slant, y0),
			Vector2(x0 + slant + bar_w, y0),
			Vector2(x0 + bar_w, y1),
			Vector2(x0, y1),
		])
		draw_colored_polygon(bg_poly, Color(0.06, 0.075, 0.10, 0.92))

		# Delayed drain trail bar (action game white-gold ghost bar)
		var trail_r: float = clampf(_trail_stamina / max_stamina, 0.0, 1.0)
		if trail_r > 0.005:
			var tw: float = bar_w * trail_r
			var trail_poly := PackedVector2Array([
				Vector2(x0 + slant, y0),
				Vector2(x0 + slant + tw, y0),
				Vector2(x0 + tw, y1),
				Vector2(x0, y1),
			])
			draw_colored_polygon(trail_poly, Color(0.98, 0.94, 0.84, 0.50))

		# Current stamina blade fill
		var cur_r: float = clampf(stamina / max_stamina, 0.0, 1.0)
		var low_stam: bool = stamina < dodge_cost
		var fill_col: Color = UISumieArt.GOLD
		if low_stam:
			var lp: float = 0.5 + 0.5 * sin(_pulse_t)
			fill_col = UISumieArt.VERMILION.lerp(UISumieArt.VERMILION_BRIGHT, lp)
		if cur_r > 0.005:
			var cw: float = bar_w * cur_r
			var fill_poly := PackedVector2Array([
				Vector2(x0 + slant, y0),
				Vector2(x0 + slant + cw, y0),
				Vector2(x0 + cw, y1),
				Vector2(x0, y1),
			])
			draw_colored_polygon(fill_poly, fill_col)
			# Razor top highlight along blade spine
			draw_line(Vector2(x0 + slant + 1.0, y0 + 1.6), Vector2(x0 + slant + cw - 1.0, y0 + 1.6), Color(1.0, 0.98, 0.90, 0.58), 1.6, true)

		# Dodge threshold notch tick (35 stamina) so player reads dodge readiness in peripheral vision!
		var notch_r: float = clampf(dodge_cost / max_stamina, 0.05, 0.95)
		var nx: float = x0 + bar_w * notch_r
		draw_line(Vector2(nx + slant, y0 - 1.5), Vector2(nx, y1 + 1.5), Color(0.03, 0.04, 0.06, 0.95), 2.6, true)
		draw_line(Vector2(nx + slant, y0 - 1.5), Vector2(nx, y1 + 1.5), Color(1.0, 0.95, 0.85, 0.72), 1.0, true)

		# Crisp metallic frame border
		var border_col: Color = UISumieArt.VERMILION_BRIGHT if low_stam else Color(UISumieArt.GOLD.r, UISumieArt.GOLD.g, UISumieArt.GOLD.b, 0.65)
		draw_polyline(bg_poly + PackedVector2Array([bg_poly[0]]), border_col, 1.3, true)

class InkCrosshair extends Control:
	var active_in_combat: bool = false
	var cursor_pos: Vector2 = Vector2(960, 540)
	var weapon_id: StringName = &"straight"
	var ammo: int = 6
	var is_charging: bool = false
	var charge_ratio: float = 0.0
	var is_fully_charged: bool = false
	var overload_ratio: float = 1.0
	var is_guarding: bool = false
	var is_perfect_guard: bool = false
	var curve_dir: int = 1
	var secondary_ready: bool = false
	var aim_angle: float = 0.0
	var throw_cd_ratio: float = 0.0
	var low_stamina: bool = false
	var holding_katana: bool = false
	var split_optimal: bool = false
	var switch_toast_text: String = ""
	var switch_toast_color: Color = UISumieArt.GOLD_BRIGHT
	var switch_toast_timer: float = 0.0
	var _anim_t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not (get_parent() is Container):
			set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func trigger_weapon_switch_toast(p_text: String, p_color: Color) -> void:
		switch_toast_text = p_text
		switch_toast_color = p_color
		switch_toast_timer = 0.72
		queue_redraw()

	func update_crosshair(
		p_active: bool,
		p_pos: Vector2,
		p_wid: StringName,
		p_ammo: int,
		p_charging: bool,
		p_charge_ratio: float,
		p_full: bool,
		p_overload: float,
		p_guarding: bool,
		p_perfect: bool,
		p_curve_dir: int,
		p_secondary: bool,
		p_aim_angle: float,
		delta: float,
		p_throw_cd_ratio: float = 0.0,
		p_low_stamina: bool = false,
		p_holding_katana: bool = false,
		p_split_optimal: bool = false
	) -> void:
		var was_active: bool = active_in_combat
		active_in_combat = p_active
		visible = p_active
		if not p_active:
			return
		var clamped_cd: float = clampf(p_throw_cd_ratio, 0.0, 1.0)
		var prev_toast: float = switch_toast_timer
		if switch_toast_timer > 0.0:
			switch_toast_timer = maxf(0.0, switch_toast_timer - delta)
		var changed: bool = (
			not was_active
			or cursor_pos.distance_squared_to(p_pos) > 0.04
			or weapon_id != p_wid
			or ammo != p_ammo
			or is_charging != p_charging
			or absf(charge_ratio - p_charge_ratio) > 0.004
			or is_fully_charged != p_full
			or absf(overload_ratio - p_overload) > 0.004
			or is_guarding != p_guarding
			or is_perfect_guard != p_perfect
			or curve_dir != p_curve_dir
			or secondary_ready != p_secondary
			or absf(aim_angle - p_aim_angle) > 0.015
			or absf(throw_cd_ratio - clamped_cd) > 0.004
			or low_stamina != p_low_stamina
			or holding_katana != p_holding_katana
			or split_optimal != p_split_optimal
			or prev_toast > 0.0
		)
		var animating: bool = (
			p_charging
			or p_full
			or p_guarding
			or p_secondary
			or p_low_stamina
			or p_split_optimal
			or clamped_cd > 0.001
			or switch_toast_timer > 0.0
		)
		cursor_pos = p_pos
		weapon_id = p_wid
		ammo = p_ammo
		is_charging = p_charging
		charge_ratio = p_charge_ratio
		is_fully_charged = p_full
		overload_ratio = p_overload
		is_guarding = p_guarding
		is_perfect_guard = p_perfect
		curve_dir = p_curve_dir
		secondary_ready = p_secondary
		aim_angle = p_aim_angle
		throw_cd_ratio = clamped_cd
		low_stamina = p_low_stamina
		holding_katana = p_holding_katana
		split_optimal = p_split_optimal
		if animating:
			_anim_t += delta
		if changed or animating:
			queue_redraw()

	func _draw() -> void:
		if not active_in_combat:
			return
		var c := cursor_pos
		var ink_shadow := Color(0.02, 0.03, 0.05, 0.82)

		if is_guarding:
			# Defensive crescent arc oriented along guard aim!
			var gcol: Color = UISumieArt.GOLD_BRIGHT if is_perfect_guard else UISumieArt.CYAN_BRIGHT
			var r_g: float = 22.0 if is_perfect_guard else 19.0
			draw_arc(c, r_g, aim_angle - 0.95, aim_angle + 0.95, 22, ink_shadow, 5.5, true)
			draw_arc(c, r_g, aim_angle - 0.95, aim_angle + 0.95, 22, gcol, 2.8, true)
			draw_arc(c, r_g - 5.0, aim_angle - 0.65, aim_angle + 0.65, 16, Color(1.0, 1.0, 1.0, 0.55), 1.2, true)
			draw_circle(c, 2.4, gcol)
			return

		var spread_r: float = 13.0
		var main_col: Color = AppSettings.get_crosshair_color()
		var hi_ink := Color(0.02, 0.03, 0.05, 0.92)
		if holding_katana:
			main_col = UISumieArt.GOLD_BRIGHT if not is_charging else UISumieArt.GOLD_BRIGHT.lerp(UISumieArt.VERMILION_BRIGHT, charge_ratio)
		elif ammo <= 0 and not secondary_ready:
			main_col = UISumieArt.VERMILION_BRIGHT
		elif secondary_ready:
			main_col = UISumieArt.GOLD_BRIGHT

		if is_charging:
			spread_r = lerpf(21.0, 7.5, charge_ratio)
			if not holding_katana:
				main_col = UISumieArt.CYAN_BRIGHT.lerp(UISumieArt.GOLD_BRIGHT, charge_ratio)
			if is_fully_charged:
				var fl: float = 0.5 + 0.5 * sin(_anim_t * 18.0)
				main_col = UISumieArt.GOLD_BRIGHT.lerp(UISumieArt.VERMILION_BRIGHT, clampf(1.0 - overload_ratio + fl * 0.45, 0.0, 1.0))
				# Overload countdown ring
				draw_arc(c, 18.0, -PI * 0.5, -PI * 0.5 + TAU * overload_ratio, 28, hi_ink, 5.0, true)
				draw_arc(c, 18.0, -PI * 0.5, -PI * 0.5 + TAU * overload_ratio, 28, main_col, 2.5, true)
			else:
				# Converging charge fill ring
				draw_arc(c, spread_r + 4.0, 0.0, TAU, 28, Color(0.04, 0.06, 0.09, 0.58), 3.0, true)
				draw_arc(c, spread_r + 4.0, -PI * 0.5, -PI * 0.5 + TAU * charge_ratio, 28, main_col, 2.5, true)

		if holding_katana:
			# Distinct Katana Crescent-Blade Reticle (twin curved gold slash brackets + diamond core!)
			var k_r: float = spread_r + 1.5
			for side_s: float in [-1.0, 1.0]:
				var a0: float = (-0.68 if side_s > 0.0 else PI - 0.68)
				var a1: float = (0.68 if side_s > 0.0 else PI + 0.68)
				draw_arc(c, k_r, a0, a1, 14, hi_ink, 4.6, true)
				draw_arc(c, k_r, a0, a1, 14, main_col, 2.1, true)
			# Crisp diamond katana center
			var dm_o := PackedVector2Array([c + Vector2(0, -5.2), c + Vector2(5.2, 0), c + Vector2(0, 5.2), c + Vector2(-5.2, 0)])
			var dm_i := PackedVector2Array([c + Vector2(0, -3.1), c + Vector2(3.1, 0), c + Vector2(0, 3.1), c + Vector2(-3.1, 0)])
			draw_colored_polygon(dm_o, hi_ink)
			draw_colored_polygon(dm_i, main_col)
		else:
			# 4 crisp tapered shuriken crosshair ticks with high-contrast sumi-e ink outline (visible on bright snow/ice!)
			var tick_len: float = 7.5 if not is_charging else 6.0
			var rot_off: float = (PI * 0.25) if (is_fully_charged or secondary_ready) else 0.0
			for i in range(4):
				var a: float = float(i) * PI * 0.5 + rot_off
				var d := Vector2(cos(a), sin(a))
				var p0 := c + d * spread_r
				var p1 := c + d * (spread_r + tick_len)
				draw_line(p0 - d * 1.0, p1 + d * 1.0, hi_ink, 4.8, true)
				draw_line(p0, p1, main_col, 2.1, true)

			# Crisp center dot with high-contrast ink halo
			draw_circle(c, 4.2, hi_ink)
			draw_circle(c, 2.2, main_col)

		# Micro throw cooldown arc around crosshair (only when holding shuriken!)
		if (not holding_katana) and throw_cd_ratio > 0.015 and not is_charging:
			var cd_r: float = spread_r + 10.5
			var cd_span: float = (1.0 - throw_cd_ratio) * TAU
			draw_arc(c, cd_r, 0.0, TAU, 24, Color(0.05, 0.07, 0.10, 0.42), 1.8, true)
			draw_arc(c, cd_r, -PI * 0.5, -PI * 0.5 + cd_span, 24, Color(UISumieArt.GOLD_BRIGHT.r, UISumieArt.GOLD_BRIGHT.g, UISumieArt.GOLD_BRIGHT.b, 0.85), 2.0, true)

		# Subtle crimson pulse ring when stamina is insufficient for dash/dodge
		if low_stamina:
			var ls_pulse: float = 0.45 + 0.45 * sin(_anim_t * 10.0)
			draw_arc(c, spread_r + 6.0, 0.0, TAU, 24, Color(UISumieArt.VERMILION_BRIGHT.r, UISumieArt.VERMILION_BRIGHT.g, UISumieArt.VERMILION_BRIGHT.b, 0.45 * ls_pulse), 1.6, true)

		# Floating weapon-switch toast right above crosshair (0.72s crisp fade-out)
		if switch_toast_timer > 0.01 and not switch_toast_text.is_empty():
			var st_font: Font = UISumieArt.get_body_font()
			var st_alpha: float = clampf(switch_toast_timer / 0.22, 0.0, 1.0)
			var rise_y: float = (1.0 - clampf(switch_toast_timer / 0.72, 0.0, 1.0)) * 8.0
			var st_sz: int = 12
			var st_tw: Vector2 = st_font.get_string_size(switch_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, st_sz)
			var st_pos := Vector2(c.x - st_tw.x * 0.5, c.y - spread_r - 16.0 - rise_y)
			draw_string(st_font, st_pos + Vector2(1.0, 1.0), switch_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, st_sz, Color(0.0, 0.0, 0.0, 0.85 * st_alpha))
			draw_string(st_font, st_pos, switch_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, st_sz, Color(switch_toast_color.r, switch_toast_color.g, switch_toast_color.b, st_alpha))

		# Split shuriken optimal lateral trigger diamond pulse around center crosshair!
		if split_optimal:
			var sp_p: float = 0.65 + 0.35 * sin(_anim_t * 16.0)
			var dr: float = spread_r + 13.0
			var d_col := Color(0.95, 0.56, 1.0, sp_p)
			draw_polyline(PackedVector2Array([
				c + Vector2(0.0, -dr),
				c + Vector2(dr, 0.0),
				c + Vector2(0.0, dr),
				c + Vector2(-dr, 0.0),
				c + Vector2(0.0, -dr),
			]), d_col, 2.0, true)
			var sp_font: Font = UISumieArt.get_body_font()
			draw_string(sp_font, c + Vector2(-9.0, -dr - 6.0), "裂!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.90, 0.45, sp_p))

		# Curve weapon subtle directional arc hint hugging the reticle (only when holding shuriken!)
		if (not holding_katana) and weapon_id == &"curve" and not is_guarding:
			var is_left_wrap: bool = (curve_dir == CombatTypes.CurveDirection.RIGHT)
			var arc_r: float = spread_r + 12.0
			var a_start: float = -PI * 0.85 if is_left_wrap else -PI * 0.15
			var a_end: float = -PI * 1.15 if is_left_wrap else PI * 0.15
			draw_arc(c, arc_r, minf(a_start, a_end), maxf(a_start, a_end), 12, Color(UISumieArt.CYAN_BRIGHT.r, UISumieArt.CYAN_BRIGHT.g, UISumieArt.CYAN_BRIGHT.b, 0.78), 1.8, true)
			# Tiny directional arrowhead at top end
			var tip_a: float = a_start
			var tip := c + Vector2(cos(tip_a), sin(tip_a)) * arc_r
			var tang := Vector2(-sin(tip_a), cos(tip_a)) * (1.0 if is_left_wrap else -1.0)
			var norm := Vector2(cos(tip_a), sin(tip_a))
			draw_polyline(PackedVector2Array([
				tip - tang * 4.5 + norm * 3.0,
				tip,
				tip - tang * 4.5 - norm * 3.0,
			]), UISumieArt.CYAN_BRIGHT, 1.6, true)

# ==============================================================================
# 11. CHARACTER PORTRAIT MEDALLION (All 20 Characters + Locked Ink Shadow Mode!)
# ==============================================================================
class CharacterPortraitIcon extends Control:
	static var _portrait_tex_cache: Dictionary = {}
	var skin_def: NinjaSkinDefinition = null
	var speaker_initial: String = "影"
	var is_locked: bool = false
	var show_seal: bool = false

	static func _load_portrait_tex(p_skin_id: StringName, p_locked: bool) -> Texture2D:
		var suffix: String = "_locked" if p_locked else ""
		var key: String = "%s%s" % [String(p_skin_id), suffix]
		if _portrait_tex_cache.has(key):
			return _portrait_tex_cache[key] as Texture2D
		var path: String = "res://assets/textures/portraits/%s.png" % key
		var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		_portrait_tex_cache[key] = tex
		return tex

	func set_character(p_skin_id: StringName, p_locked: bool = false, p_show_seal: bool = false, p_initial_override: String = "") -> void:
		skin_def = NinjaSkinDefinition.load_skin(p_skin_id)
		is_locked = p_locked
		show_seal = p_show_seal
		if not p_initial_override.is_empty():
			speaker_initial = p_initial_override.substr(0, 1)
		elif skin_def != null and skin_def.display_name.length() > 0:
			speaker_initial = skin_def.display_name.substr(0, 1)
		else:
			speaker_initial = "影"
		queue_redraw()

	func _draw() -> void:
		if skin_def == null:
			return
		var sz: Vector2 = size
		var c: Vector2 = sz * 0.5
		var r: float = minf(sz.x, sz.y) * 0.47
		if r < 6.0:
			return

		var sh_rim := Color(0.38, 0.45, 0.56, 0.72)
		var acc: Color = sh_rim if is_locked else skin_def.accent_color
		var gold: Color = sh_rim if is_locked else skin_def.trim_gold_color

		# Outer atmospheric glow & medallion backdrop
		if is_locked:
			draw_circle(c, r, Color(0.032, 0.038, 0.052, 0.96))
		else:
			draw_circle(c, r + 2.2, Color(acc.r, acc.g, acc.b, 0.24))
			draw_circle(c, r, Color(0.055, 0.068, 0.095, 0.98))

		var portrait_tex: Texture2D = _load_portrait_tex(skin_def.skin_id, is_locked)
		if portrait_tex != null:
			var d_rad: float = r - 1.5
			var dst := Rect2(c - Vector2(d_rad, d_rad), Vector2(d_rad * 2.0, d_rad * 2.0))
			draw_texture_rect(portrait_tex, dst, false, Color.WHITE)
		else:
			_draw_vector_fallback(c, r)

		# Crisp sculpted Sumi-e medallion rim
		if is_locked:
			draw_arc(c, r, 0.0, TAU, 36, Color(0.34, 0.40, 0.50, 0.68), 1.8, true)
			draw_arc(c, r - 2.4, 0.0, TAU, 28, Color(0.20, 0.25, 0.34, 0.45), 1.0, true)
			var f_l: Font = UISumieArt.get_bold_font()
			if f_l != null and sz.x >= 40.0:
				var q_r: float = clampf(sz.x * 0.14, 6.5, 11.0)
				var qc := Vector2(sz.x - q_r - 1.5, sz.y - q_r - 1.5)
				draw_circle(qc, q_r, Color(0.05, 0.065, 0.09, 0.92))
				draw_arc(qc, q_r, 0.0, TAU, 16, Color(0.48, 0.56, 0.68, 0.80), 1.2, true)
				var qsz: int = maxi(10, int(q_r * 1.35))
				draw_string(f_l, Vector2(qc.x - q_r, qc.y + qsz * 0.36), "?", HORIZONTAL_ALIGNMENT_CENTER, q_r * 2.0, qsz, Color(0.72, 0.78, 0.88, 0.92))
		else:
			draw_arc(c, r, 0.0, TAU, 40, acc.lightened(0.22), 2.3, true)
			draw_arc(c, r - 2.8, 0.0, TAU, 32, Color(gold.r, gold.g, gold.b, 0.55), 1.1, true)
			if show_seal and sz.x >= 56.0:
				var s_half: float = clampf(sz.x * 0.125, 8.0, 12.0)
				var sc := Vector2(sz.x - s_half - 2.0, sz.y - s_half - 2.0)
				draw_rect(Rect2(sc.x - s_half, sc.y - s_half, s_half * 2.0, s_half * 2.0), Color(0.76, 0.18, 0.15, 0.96), true)
				draw_rect(Rect2(sc.x - s_half, sc.y - s_half, s_half * 2.0, s_half * 2.0), Color(0.98, 0.86, 0.56, 0.90), false, 1.4)
				var f: Font = UISumieArt.get_display_font()
				if f != null:
					var fsz: int = maxi(11, int(s_half * 1.25))
					draw_string(f, Vector2(sc.x - s_half, sc.y + fsz * 0.38), speaker_initial, HORIZONTAL_ALIGNMENT_CENTER, s_half * 2.0, fsz, Color(0.98, 0.95, 0.88, 1.0))

	## Full 20-character vector fallback (strictly aligned with all 20 NinjaSkinDefinition.headgear_style IDs).
	func _draw_vector_fallback(c: Vector2, r: float) -> void:
		var sh_fill := Color(0.068, 0.080, 0.106, 0.98)
		var sh_mid := Color(0.115, 0.134, 0.172, 0.98)
		var sh_rim := Color(0.36, 0.42, 0.52, 0.72)

		var acc: Color = sh_rim if is_locked else skin_def.accent_color
		var haori: Color = sh_fill if is_locked else skin_def.haori_color.lightened(0.14)
		var gold: Color = sh_rim if is_locked else skin_def.trim_gold_color
		var hair: Color = sh_fill if is_locked else skin_def.hair_color.lightened(0.08)
		var skin_c: Color = sh_mid if is_locked else skin_def.skin_tone_color
		var white_c: Color = sh_mid if is_locked else Color(0.94, 0.92, 0.88, 1.0)
		var red_c: Color = sh_rim if is_locked else UISumieArt.VERMILION

		var shoulder_pts := PackedVector2Array([
			c + Vector2(-r * 0.70, r * 0.68),
			c + Vector2(-r * 0.48, r * 0.15),
			c + Vector2(r * 0.48, r * 0.15),
			c + Vector2(r * 0.70, r * 0.68),
		])
		draw_colored_polygon(shoulder_pts, haori)
		if not is_locked:
			draw_line(c + Vector2(-r * 0.32, r * 0.18), c + Vector2(r * 0.10, r * 0.64), acc.lightened(0.16), maxf(2.0, r * 0.10), true)
			draw_line(c + Vector2(r * 0.32, r * 0.18), c + Vector2(-r * 0.08, r * 0.64), gold, maxf(1.2, r * 0.06), true)

		var hc := c + Vector2(0.0, -r * 0.14)
		var hr: float = r * 0.30
		draw_circle(hc, hr, skin_c)
		if not is_locked:
			draw_arc(hc, hr, PI * 0.95, TAU + 0.08, 16, hair, maxf(2.4, r * 0.12), true)

		match skin_def.headgear_style:
			&"ronin_kasa":
				var hat := PackedVector2Array([hc + Vector2(-r * 0.72, -hr * 0.12), hc + Vector2(0.0, -hr * 1.48), hc + Vector2(r * 0.72, -hr * 0.12)])
				draw_colored_polygon(hat, sh_fill if is_locked else Color(0.66, 0.52, 0.30, 1.0))
				draw_polyline(hat, gold, 1.5, true)
			&"bamboo_veil":
				var hat_v := PackedVector2Array([hc + Vector2(-r * 0.66, -hr * 0.20), hc + Vector2(0.0, -hr * 1.25), hc + Vector2(r * 0.66, -hr * 0.20)])
				draw_colored_polygon(hat_v, sh_fill if is_locked else Color(0.24, 0.38, 0.44, 1.0))
				draw_rect(Rect2(hc.x - hr * 0.95, hc.y - hr * 0.18, hr * 1.90, hr * 1.15), Color(0.10, 0.12, 0.16, 0.72) if is_locked else Color(0.62, 0.76, 0.82, 0.48))
				draw_polyline(hat_v, acc, 1.4, true)
			&"komuso_flute":
				draw_rect(Rect2(hc.x - hr * 0.92, hc.y - hr * 1.25, hr * 1.84, hr * 2.15), sh_fill if is_locked else Color(0.62, 0.48, 0.26, 1.0))
				draw_rect(Rect2(hc.x - hr * 0.92, hc.y - hr * 1.25, hr * 1.84, hr * 2.15), gold, false, 1.3)
			&"oni_horns", &"yaksha_iron":
				var horn_col: Color = sh_mid if is_locked else Color(0.95, 0.84, 0.60, 1.0)
				draw_line(hc + Vector2(-hr * 0.50, -hr * 0.65), hc + Vector2(-hr * 1.15, -hr * 1.78), horn_col, maxf(2.2, r * 0.09), true)
				draw_line(hc + Vector2(hr * 0.50, -hr * 0.65), hc + Vector2(hr * 1.15, -hr * 1.78), horn_col, maxf(2.2, r * 0.09), true)
				if not is_locked:
					draw_circle(hc + Vector2(-hr * 0.32, 0.0), maxf(1.5, r * 0.055), red_c if skin_def.headgear_style == &"oni_horns" else acc)
					draw_circle(hc + Vector2(hr * 0.32, 0.0), maxf(1.5, r * 0.055), red_c if skin_def.headgear_style == &"oni_horns" else acc)
			&"shogun_kabuto":
				draw_circle(hc + Vector2(0.0, -hr * 0.22), hr * 1.02, sh_fill if is_locked else Color(0.42, 0.12, 0.12, 1.0))
				draw_line(hc + Vector2(-hr * 0.35, -hr * 0.85), hc + Vector2(-hr * 1.18, -hr * 1.85), gold, maxf(1.8, r * 0.075), true)
				draw_line(hc + Vector2(-hr * 0.85, -hr * 1.45), hc + Vector2(-hr * 0.52, -hr * 1.78), gold, maxf(1.4, r * 0.05), true)
				draw_line(hc + Vector2(hr * 0.35, -hr * 0.85), hc + Vector2(hr * 1.18, -hr * 1.85), gold, maxf(1.8, r * 0.075), true)
				draw_line(hc + Vector2(hr * 0.85, -hr * 1.45), hc + Vector2(hr * 0.52, -hr * 1.78), gold, maxf(1.4, r * 0.05), true)
			&"kitsune_mask":
				draw_colored_polygon(PackedVector2Array([hc + Vector2(-hr * 0.85, -hr * 0.45), hc + Vector2(-hr * 0.52, -hr * 1.65), hc + Vector2(-hr * 0.10, -hr * 0.65)]), white_c)
				draw_colored_polygon(PackedVector2Array([hc + Vector2(hr * 0.85, -hr * 0.45), hc + Vector2(hr * 0.52, -hr * 1.65), hc + Vector2(hr * 0.10, -hr * 0.65)]), white_c)
				draw_circle(hc, hr * 0.92, white_c)
				if not is_locked:
					draw_line(hc + Vector2(-hr * 0.45, -1.0), hc + Vector2(-hr * 0.12, 1.5), red_c, 1.8, true)
					draw_line(hc + Vector2(hr * 0.45, -1.0), hc + Vector2(hr * 0.12, 1.5), red_c, 1.8, true)
			&"wolf_fang":
				draw_colored_polygon(PackedVector2Array([hc + Vector2(-hr * 0.95, -hr * 0.35), hc + Vector2(-hr * 0.68, -hr * 1.50), hc + Vector2(-hr * 0.15, -hr * 0.72)]), sh_fill if is_locked else Color(0.44, 0.50, 0.58))
				draw_colored_polygon(PackedVector2Array([hc + Vector2(hr * 0.95, -hr * 0.35), hc + Vector2(hr * 0.68, -hr * 1.50), hc + Vector2(hr * 0.15, -hr * 0.72)]), sh_fill if is_locked else Color(0.44, 0.50, 0.58))
				draw_arc(hc, hr * 1.05, PI * 0.85, TAU + 0.3, 18, sh_rim if is_locked else Color(0.68, 0.74, 0.82), maxf(2.2, r * 0.10), true)
			&"kunoichi_sakura":
				draw_circle(hc + Vector2(-hr * 0.95, -hr * 0.62), hr * 0.42, hair)
				draw_circle(hc + Vector2(hr * 0.95, -hr * 0.62), hr * 0.42, hair)
				draw_line(hc + Vector2(-hr * 1.35, -hr * 0.82), hc + Vector2(hr * 1.35, -hr * 0.42), gold, maxf(1.5, r * 0.06), true)
				if not is_locked:
					draw_circle(hc + Vector2(-hr * 0.95, -hr * 0.62), hr * 0.18, acc.lightened(0.2))
					draw_circle(hc + Vector2(hr * 0.95, -hr * 0.62), hr * 0.18, acc.lightened(0.2))
			&"butterfly_phantom":
				var lw := PackedVector2Array([hc + Vector2(0.0, -hr * 0.85), hc + Vector2(-hr * 1.35, -hr * 1.55), hc + Vector2(-hr * 0.95, -hr * 0.45)])
				var rw := PackedVector2Array([hc + Vector2(0.0, -hr * 0.85), hc + Vector2(hr * 1.35, -hr * 1.55), hc + Vector2(hr * 0.95, -hr * 0.45)])
				draw_colored_polygon(lw, acc); draw_colored_polygon(rw, acc)
			&"plague_crow":
				draw_circle(hc, hr * 0.92, white_c)
				var beak := PackedVector2Array([hc + Vector2(-hr * 0.25, 0.0), hc + Vector2(0.0, hr * 1.35), hc + Vector2(hr * 0.25, 0.0)])
				draw_colored_polygon(beak, white_c)
				draw_polyline(beak, sh_rim if is_locked else Color(0.2, 0.22, 0.26), 1.2, true)
			&"blind_swordsaint":
				draw_rect(Rect2(hc.x - hr * 1.05, hc.y - hr * 0.28, hr * 2.10, hr * 0.48), white_c)
			&"tengu_karasu":
				draw_circle(hc, hr * 0.94, sh_mid if is_locked else Color(0.76, 0.18, 0.15))
				draw_line(hc + Vector2(0.0, -hr * 0.05), hc + Vector2(0.0, hr * 0.85), sh_rim if is_locked else Color(0.88, 0.24, 0.20), maxf(2.6, r * 0.10), true)
				draw_rect(Rect2(hc.x - hr * 0.35, hc.y - hr * 1.35, hr * 0.70, hr * 0.48), sh_fill if is_locked else Color(0.12, 0.12, 0.16))
			&"hannya_witch":
				draw_circle(hc, hr * 0.92, white_c)
				draw_line(hc + Vector2(-hr * 0.42, -hr * 0.65), hc + Vector2(-hr * 0.78, -hr * 1.55), gold, maxf(1.8, r * 0.07), true)
				draw_line(hc + Vector2(hr * 0.42, -hr * 0.65), hc + Vector2(hr * 0.78, -hr * 1.55), gold, maxf(1.8, r * 0.07), true)
			&"raijin_drummer":
				for si in range(5):
					var sa: float = -PI * 0.88 + float(si) * (PI * 0.19)
					draw_line(hc + Vector2(cos(sa), sin(sa)) * hr * 0.85, hc + Vector2(cos(sa), sin(sa)) * hr * 1.72, sh_rim if is_locked else Color(0.86, 0.90, 0.98), maxf(2.0, r * 0.08), true)
			&"lotus_shrine", &"onmyoji_eboshi":
				draw_colored_polygon(PackedVector2Array([
					hc + Vector2(-hr * 0.52, -hr * 0.65),
					hc + Vector2(0.0, -hr * 1.88),
					hc + Vector2(hr * 0.52, -hr * 0.65),
				]), gold if (skin_def.headgear_style == &"lotus_shrine" and not is_locked) else (sh_fill if is_locked else Color(0.14, 0.16, 0.24)))
				draw_arc(hc + Vector2(0.0, -hr * 0.92), hr * 0.46, PI, TAU, 16, gold, 1.8, true)
			&"monk_vajra":
				draw_arc(hc + Vector2(0.0, -hr * 0.25), hr * 0.98, PI * 1.05, TAU - 0.15, 16, gold, maxf(2.0, r * 0.08), true)
			&"bamboo_bandit":
				draw_rect(Rect2(hc.x - hr * 1.02, hc.y - hr * 0.68, hr * 2.04, hr * 0.34), white_c)
				draw_line(hc + Vector2(hr * 0.75, -hr * 0.62), hc + Vector2(hr * 1.45, -hr * 1.32), acc, maxf(2.0, r * 0.08), true)
			_:
				draw_rect(Rect2(hc.x - hr * 1.0, hc.y - hr * 0.72, hr * 2.0, hr * 0.34), acc)
				draw_arc(hc + Vector2(0.0, -hr * 0.95), hr * 0.42, 0.3, PI - 0.3, 16, gold, maxf(1.6, r * 0.07), true)


# ==============================================================================
# 11. TacticalMinimap — Dark Sumi-e Fog-of-War & Shared Team Vision Minimap
# ==============================================================================
class TacticalMinimap extends Control:
	var _match_ctrl: MatchController = null
	var _accum_dt: float = 0.0
	var _radar_sweep_angle: float = 0.0
	var _fpv_radar_blips: Array[Dictionary] = []
	var _cached_radar_walls: Array[Dictionary] = []
	var _cached_radar_pos: Vector2 = Vector2(1e9, 1e9)
	var _cached_radar_fwd: Vector2 = Vector2.ZERO
	var _cached_radar_rad: float = -1.0
	var _cached_radar_arena_id: int = 0
	var _cached_radar_broken: int = -1
	var heading_override: Vector2 = Vector2.ZERO
	const FOG_STEP: int = 4 # Sample 20x20 coarse cells from 80x80 VisionSystem grid for crisp 60FPS drawing
	const RADAR_REFRESH_TICKS: int = 36 # Update approximate enemy radar offset every 0.6s
	const FPV_RADAR_WORLD_RADIUS: float = 15.5

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(160, 160)

	func update_from_match(mc: MatchController, dt: float) -> void:
		_match_ctrl = mc
		_radar_sweep_angle = fmod(_radar_sweep_angle + dt * 1.85, TAU)
		_accum_dt += dt
		if _accum_dt >= 0.05:
			_accum_dt = 0.0
			_refresh_fpv_radar_blips()
			queue_redraw()

	func _is_fpv_radar_active() -> bool:
		return (
			_match_ctrl != null
			and _match_ctrl.vision_sys != null
			and _match_ctrl.vision_sys.fog_mode == &"blind_back"
		)

	func get_fpv_radar_blips() -> Array[Dictionary]:
		return _fpv_radar_blips

	func _refresh_fpv_radar_blips() -> void:
		_fpv_radar_blips.clear()
		if not _is_fpv_radar_active() or _match_ctrl.arena == null:
			return
		var vsys: VisionSystem = _match_ctrl.vision_sys
		var my_pid: int = _match_ctrl.get_player_party_id()
		var hs: Vector2 = _match_ctrl.arena.half_size
		var pulse_bucket: int = int(_match_ctrl.sim_tick / RADAR_REFRESH_TICKS)
		for a: NinjaController in _match_ctrl.actors:
			if a == null or not a.is_alive() or a.actor_id == 1:
				continue
			var a_pid: int = _match_ctrl.get_actor_party_id(a)
			var is_ally: bool = (a_pid == my_pid)
			var spotted: bool = is_ally or (vsys == null or not vsys.enabled or vsys.is_actor_visible_to_viewer(a.actor_id))
			if is_ally:
				_fpv_radar_blips.append({
					"actor_id": a.actor_id,
					"pos": a.pos,
					"is_ally": true,
					"exact": true,
					"stealthed": false,
					"team_id": a.team_id,
				})
			elif spotted:
				_fpv_radar_blips.append({
					"actor_id": a.actor_id,
					"pos": a.pos,
					"is_ally": false,
					"exact": true,
					"stealthed": false,
					"team_id": a.team_id,
				})
			else:
				# Approximate enemy radar position: deterministic jitter bucketed every 0.6s so player knows general sector without wallhack precision
				var stealthed: bool = vsys != null and vsys.is_actor_stealthed(a.actor_id, _match_ctrl.sim_tick)
				var h_seed: int = (a.actor_id * 73856093) ^ (pulse_bucket * 19349663) ^ (_match_ctrl.round_id * 83492791)
				var ang: float = fmod(absf(float(h_seed % 3600)) * 0.1, 360.0) * PI / 180.0
				var rad_frac: float = float(absi((h_seed >> 7) % 1000)) / 1000.0
				var jitter_r: float = lerpf(1.6, 2.8, rad_frac) if stealthed else lerpf(1.1, 2.0, rad_frac)
				var approx_p: Vector2 = a.pos + Vector2(cos(ang), sin(ang)) * jitter_r
				approx_p.x = clampf(approx_p.x, -hs.x + 0.6, hs.x - 0.6)
				approx_p.y = clampf(approx_p.y, -hs.y + 0.6, hs.y - 0.6)
				_fpv_radar_blips.append({
					"actor_id": a.actor_id,
					"pos": approx_p,
					"is_ally": false,
					"exact": false,
					"stealthed": stealthed,
					"team_id": a.team_id,
					"radius": 2.4 if stealthed else 1.85,
				})

	func _draw() -> void:
		if _match_ctrl == null or _match_ctrl.arena == null:
			return
		var rect := Rect2(Vector2.ZERO, size)
		var pad: float = 8.0
		var inner := Rect2(rect.position + Vector2(pad, pad), rect.size - Vector2(pad * 2.0, pad * 2.0))
		if inner.size.x <= 8.0 or inner.size.y <= 8.0:
			return
		if _is_fpv_radar_active():
			_draw_fpv_heading_up_radar(rect, inner)
			return

		# Sumi-e backing card & gold corner brackets
		draw_rect(rect, Color(0.032, 0.042, 0.058, 0.88), true)
		draw_rect(rect, Color(0.84, 0.72, 0.42, 0.55), false, 1.5)
		var cl: float = 10.0
		var gc := Color(0.92, 0.80, 0.48, 0.90)
		draw_line(Vector2(1, 1), Vector2(cl, 1), gc, 2.0)
		draw_line(Vector2(1, 1), Vector2(1, cl), gc, 2.0)
		draw_line(Vector2(size.x - 1, 1), Vector2(size.x - cl, 1), gc, 2.0)
		draw_line(Vector2(size.x - 1, 1), Vector2(size.x - 1, cl), gc, 2.0)
		draw_line(Vector2(1, size.y - 1), Vector2(cl, size.y - 1), gc, 2.0)
		draw_line(Vector2(1, size.y - 1), Vector2(1, size.y - cl), gc, 2.0)
		draw_line(Vector2(size.x - 1, size.y - 1), Vector2(size.x - cl, size.y - 1), gc, 2.0)
		draw_line(Vector2(size.x - 1, size.y - 1), Vector2(size.x - 1, size.y - cl), gc, 2.0)

		var arena: ArenaGeometry = _match_ctrl.arena
		var hs: Vector2 = arena.half_size
		var max_span: float = maxf(hs.x * 2.0, hs.y * 2.0)
		var scale_f: float = minf(inner.size.x, inner.size.y) / maxf(max_span, 1.0)
		var map_w: float = hs.x * 2.0 * scale_f
		var map_h: float = hs.y * 2.0 * scale_f
		var map_org := inner.position + (inner.size - Vector2(map_w, map_h)) * 0.5
		var map_rect := Rect2(map_org, Vector2(map_w, map_h))

		# Arena floor footprint
		if arena.arena_shape == &"circle":
			draw_circle(map_rect.get_center(), hs.x * scale_f, Color(0.11, 0.15, 0.21, 0.92))
			draw_arc(map_rect.get_center(), hs.x * scale_f, 0.0, TAU, 36, Color(0.50, 0.60, 0.72, 0.55), 1.2)
		else:
			draw_rect(map_rect, Color(0.11, 0.15, 0.20, 0.92), true)
			draw_rect(map_rect, Color(0.50, 0.58, 0.68, 0.55), false, 1.2)

		var to_px := func(w: Vector2) -> Vector2:
			return map_org + Vector2((w.x + hs.x) * scale_f, (w.y + hs.y) * scale_f)

		# Water zones
		for wz: ArenaGeometry.BoxObstacle in arena.water_zones:
			var p0: Vector2 = to_px.call(wz.min_pt)
			var p1: Vector2 = to_px.call(wz.max_pt)
			draw_rect(Rect2(p0, p1 - p0), Color(0.05, 0.14, 0.19, 0.90), true)

		# Elevated terraces & stone ramps (3D height-field readability on maps like Tenshu Terrace!)
		if arena.has_elevation():
			for ez: ArenaGeometry.ElevatedZone in arena.elevated_zones:
				var ep0: Vector2 = to_px.call(ez.min_pt)
				var ep1: Vector2 = to_px.call(ez.max_pt)
				var er := Rect2(ep0, ep1 - ep0)
				draw_rect(er, Color(0.24, 0.30, 0.38, 0.92), true)
				var cliff_col: Color = Color(0.76, 0.88, 0.96, 0.92) if ez.reflective else Color(0.55, 0.62, 0.72, 0.85)
				draw_rect(er, cliff_col, false, 1.8)
			for rm: ArenaGeometry.RampZone in arena.ramps:
				var rp0: Vector2 = to_px.call(rm.min_pt)
				var rp1: Vector2 = to_px.call(rm.max_pt)
				var rr := Rect2(rp0, rp1 - rp0)
				draw_rect(rr, Color(0.46, 0.40, 0.28, 0.86), true)
				draw_rect(rr, Color(0.84, 0.74, 0.46, 0.72), false, 1.0)
				# Draw subtle uphill directional chevron along ramp dir (low -> high)
				var rc: Vector2 = rr.get_center()
				var ad: Vector2 = rm.dir.normalized() if rm.dir.length_squared() > 0.001 else Vector2(0.0, -1.0)
				var perp := Vector2(-ad.y, ad.x)
				var tip: Vector2 = rc + ad * 4.2
				draw_line(rc - ad * 2.5 - perp * 3.0, tip, Color(0.98, 0.90, 0.62, 0.90), 1.3)
				draw_line(rc - ad * 2.5 + perp * 3.0, tip, Color(0.98, 0.90, 0.62, 0.90), 1.3)

		# Decorative cover props (subtle green/crimson marks so players plan stealth ambushes!)
		for occ: ArenaGeometry.SightOccluder in arena.sight_occluders:
			var oc_p: Vector2 = to_px.call(occ.center)
			if occ.kind == &"curtain":
				var p0c: Vector2 = to_px.call(occ.min_pt)
				var p1c: Vector2 = to_px.call(occ.max_pt)
				var sz_c: Vector2 = Vector2(maxf(3.0, p1c.x - p0c.x), maxf(3.0, p1c.y - p0c.y))
				draw_rect(Rect2(oc_p - sz_c * 0.5, sz_c), Color(0.76, 0.34, 0.30, 0.58), true)
			else:
				var r_px: float = maxf(2.5, occ.radius * scale_f)
				var c_occ: Color = Color(0.20, 0.52, 0.38, 0.45) if occ.mode == &"brush" else Color(0.45, 0.26, 0.28, 0.42)
				draw_circle(oc_p, r_px, c_occ)

		# Central altar ring
		var alt_c: Vector2 = to_px.call(arena.altar_center)
		var alt_r: float = maxf(3.0, arena.altar_radius * scale_f)
		var alt_col: Color = Color(0.96, 0.34, 0.24, 0.85) if _match_ctrl.is_altar_active() else Color(0.84, 0.72, 0.42, 0.45)
		draw_arc(alt_c, alt_r, 0.0, TAU, 24, alt_col, 1.3)

		# Solid walls & intact breakable doors
		for b: ArenaGeometry.BoxObstacle in arena.boxes:
			if b.broken:
				continue
			var bp0: Vector2 = to_px.call(b.min_pt)
			var bp1: Vector2 = to_px.call(b.max_pt)
			var bsz: Vector2 = Vector2(maxf(2.0, bp1.x - bp0.x), maxf(2.0, bp1.y - bp0.y))
			var bcol: Color = Color(0.88, 0.78, 0.50, 0.85) if b.breakable else (Color(0.68, 0.76, 0.84, 0.90) if b.reflective else Color(0.28, 0.32, 0.38, 0.92))
			draw_rect(Rect2(bp0, bsz), bcol, true)

		# Fog-of-War overlay (unexplored deep ink, explored dim memory, live team vision crystal clear!)
		# In First-Person "孤影盲背" radar mode, keep terrain readable and draw a tactical radar sweep + FOV cone instead of opaque fog cells!
		var vsys: VisionSystem = _match_ctrl.vision_sys
		var fpv_radar: bool = _is_fpv_radar_active()
		if vsys != null and vsys.enabled and not fpv_radar:
			var cells_n: int = VisionSystem.GRID_RES / FOG_STEP
			var cw: float = map_w / float(cells_n)
			var ch: float = map_h / float(cells_n)
			for gz in range(cells_n):
				var sy: int = gz * FOG_STEP + FOG_STEP / 2
				for gx in range(cells_n):
					var sx: int = gx * FOG_STEP + FOG_STEP / 2
					var vis_v: float = vsys.get_fog_cell_visibility(sx, sy)
					if vis_v >= 0.82:
						continue
					var exp_v: float = vsys.get_fog_cell_explored(sx, sy)
					var alpha_c: float = lerpf(0.82, 0.48, exp_v) * (1.0 - vis_v)
					if alpha_c > 0.04:
						draw_rect(Rect2(map_org.x + float(gx) * cw, map_org.y + float(gz) * ch, cw + 0.6, ch + 0.6), Color(0.015, 0.022, 0.036, alpha_c), true)

			# Unseen enemy sound ripples on minimap!
			for rp: Dictionary in vsys.viewer_sound_ripples:
				var rp_p: Vector2 = to_px.call(rp["pos"])
				var age_f: float = clampf(float(_match_ctrl.sim_tick - int(rp["tick"])) / 36.0, 0.0, 1.0)
				var rr_px: float = lerpf(2.5, 9.5, age_f)
				draw_arc(rp_p, rr_px, 0.0, TAU, 16, Color(0.98, 0.42, 0.30, (1.0 - age_f) * 0.85), 1.4)
		elif fpv_radar:
			var rc_c: Vector2 = map_rect.get_center()
			var max_r: float = minf(map_w, map_h) * 0.48
			draw_arc(rc_c, max_r * 0.5, 0.0, TAU, 28, Color(0.84, 0.72, 0.42, 0.16), 1.0)
			draw_arc(rc_c, max_r * 0.92, 0.0, TAU, 36, Color(0.84, 0.72, 0.42, 0.22), 1.0)
			var sweep_end: Vector2 = rc_c + Vector2(cos(_radar_sweep_angle), sin(_radar_sweep_angle)) * max_r
			draw_line(rc_c, sweep_end, Color(0.92, 0.82, 0.48, 0.32), 1.2)
			if _match_ctrl.player_actor != null and _match_ctrl.player_actor.is_alive():
				var p_px: Vector2 = to_px.call(_match_ctrl.player_actor.pos)
				var p_fwd: Vector2 = _match_ctrl.player_actor.facing_dir.normalized() if _match_ctrl.player_actor.facing_dir.length_squared() > 0.01 else Vector2(0.0, -1.0)
				var base_ang: float = atan2(p_fwd.y, p_fwd.x)
				var half_fov: float = deg_to_rad(52.0)
				var cone_r: float = minf(map_w, map_h) * 0.36
				var cone_pts := PackedVector2Array([p_px])
				for si in range(9):
					var a_s: float = base_ang - half_fov + (half_fov * 2.0) * (float(si) / 8.0)
					cone_pts.append(p_px + Vector2(cos(a_s), sin(a_s)) * cone_r)
				draw_colored_polygon(cone_pts, Color(0.96, 0.86, 0.48, 0.14))
				draw_line(p_px, cone_pts[1], Color(0.96, 0.86, 0.48, 0.36), 1.0)
				draw_line(p_px, cone_pts[cone_pts.size() - 1], Color(0.96, 0.86, 0.48, 0.36), 1.0)
			if vsys != null:
				for rp2: Dictionary in vsys.viewer_sound_ripples:
					var rp_p2: Vector2 = to_px.call(rp2["pos"])
					var age_f2: float = clampf(float(_match_ctrl.sim_tick - int(rp2["tick"])) / 36.0, 0.0, 1.0)
					var rr_px2: float = lerpf(2.5, 9.5, age_f2)
					draw_arc(rp_p2, rr_px2, 0.0, TAU, 16, Color(0.98, 0.42, 0.30, (1.0 - age_f2) * 0.78), 1.3)

		# Arena Relics (active & incoming telegraph) on minimap!
		if _match_ctrl.item_sys != null and _match_ctrl.item_sys.enabled:
			var t_pulse_m: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.010)
			for itm: ArenaItemSystem.ArenaItemData in _match_ctrl.item_sys.items:
				var ip: Vector2 = to_px.call(itm.pos)
				var meta_im: Dictionary = _match_ctrl.item_config.get_item_meta(itm.item_id) if _match_ctrl.item_config != null else {}
				var icol: Color = meta_im.get("color", Color(1.0, 0.84, 0.32, 1.0))
				if itm.state == ArenaItemSystem.ItemState.TELEGRAPH:
					draw_arc(ip, lerpf(3.2, 6.2, t_pulse_m), 0.0, TAU, 14, Color(icol.r, icol.g, icol.b, 0.72), 1.3)
				elif itm.state == ArenaItemSystem.ItemState.ACTIVE:
					var star := PackedVector2Array([
						ip + Vector2(0.0, -4.6),
						ip + Vector2(4.6, 0.0),
						ip + Vector2(0.0, 4.6),
						ip + Vector2(-4.6, 0.0),
					])
					draw_colored_polygon(star, icol)
					draw_arc(ip, 5.4 + t_pulse_m * 1.4, 0.0, TAU, 14, Color(1.0, 0.96, 0.72, 0.65), 1.0)

		# Local player's own dropped shuriken pickups on minimap (extra bright when out of ammo!)
		if _match_ctrl.proj_sys != null and _match_ctrl.player_actor != null and _match_ctrl.player_actor.ranged_weapon != null:
			var my_wid: StringName = _match_ctrl.player_actor.ranged_weapon.weapon_id
			var low_ammo_p: bool = (_match_ctrl.player_actor.ammo <= 0)
			var p_pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
			for pk: ProjectileSystem.PickupData in _match_ctrl.proj_sys.pickups:
				if pk.weapon_id != my_wid:
					continue
				var pkp: Vector2 = to_px.call(pk.pos)
				var pcol: Color = Color(1.0, 0.88, 0.36, 0.95) if low_ammo_p else Color(0.45, 0.92, 0.96, 0.80)
				draw_circle(pkp, 3.0 if low_ammo_p else 2.2, pcol)
				if low_ammo_p:
					draw_arc(pkp, 4.5 + p_pulse * 2.5, 0.0, TAU, 12, Color(1.0, 0.88, 0.36, 0.75), 1.2)

		# Actors (self + living teammates + spotted enemies + approximate radar blips in FPV mode!)
		if fpv_radar:
			var r_pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
			for bl: Dictionary in _fpv_radar_blips:
				var bp: Vector2 = to_px.call(bl["pos"])
				var b_ally: bool = bool(bl.get("is_ally", false))
				var b_exact: bool = bool(bl.get("exact", true))
				var b_tid: int = int(bl.get("team_id", 2))
				var b_aid: int = int(bl.get("actor_id", 2))
				if b_ally:
					var tcol_r: Color = FactionPalette.get_team_color(b_tid, b_aid)
					draw_arc(bp, 6.2, 0.0, TAU, 16, Color(tcol_r.r, tcol_r.g, tcol_r.b, 0.50), 1.2)
					draw_circle(bp, 3.6, tcol_r.lightened(0.28))
				elif b_exact:
					var ecol_r: Color = FactionPalette.get_team_color(b_tid, b_aid) if _match_ctrl.is_multi_actor_match() else Color(0.98, 0.28, 0.22, 1.0)
					var dm_r := PackedVector2Array([
						bp + Vector2(0.0, -4.4),
						bp + Vector2(4.4, 0.0),
						bp + Vector2(0.0, 4.4),
						bp + Vector2(-4.4, 0.0),
					])
					draw_colored_polygon(dm_r, ecol_r)
				else:
					# Approximate radar ping (fuzzy pulsing sector ring for unseen enemy!)
					var stealthed_r: bool = bool(bl.get("stealthed", false))
					var base_col: Color = FactionPalette.get_team_color(b_tid, b_aid) if _match_ctrl.is_multi_actor_match() else Color(0.98, 0.34, 0.26, 1.0)
					var rad_world: float = float(bl.get("radius", 1.85))
					var rad_px: float = clampf(rad_world * scale_f, 5.5, 13.5)
					var fill_a: float = (0.14 if stealthed_r else 0.22) + r_pulse * 0.08
					var ring_a: float = (0.42 if stealthed_r else 0.68) + r_pulse * 0.20
					draw_circle(bp, rad_px, Color(base_col.r, base_col.g, base_col.b, fill_a))
					draw_arc(bp, rad_px + r_pulse * 1.8, 0.0, TAU, 18, Color(base_col.r, base_col.g, base_col.b, ring_a), 1.2)
					draw_circle(bp, 2.2, Color(base_col.r, base_col.g, base_col.b, 0.65 if not stealthed_r else 0.42))
			if _match_ctrl.player_actor != null and _match_ctrl.player_actor.is_alive():
				var self_p: Vector2 = to_px.call(_match_ctrl.player_actor.pos)
				var self_fwd: Vector2 = _match_ctrl.player_actor.facing_dir.normalized() if _match_ctrl.player_actor.facing_dir.length_squared() > 0.01 else Vector2(0.0, -1.0)
				var self_side := Vector2(-self_fwd.y, self_fwd.x)
				var self_tri := PackedVector2Array([
					self_p + self_fwd * 5.8,
					self_p - self_fwd * 3.5 + self_side * 3.8,
					self_p - self_fwd * 3.5 - self_side * 3.8,
				])
				draw_colored_polygon(self_tri, Color(1.0, 0.90, 0.44, 1.0))
		else:
			var my_pid: int = _match_ctrl.get_player_party_id()
			for a: NinjaController in _match_ctrl.actors:
				if a == null or not a.is_alive():
					continue
				var a_pid: int = _match_ctrl.get_actor_party_id(a)
				var is_ally: bool = (a_pid == my_pid)
				if not is_ally and vsys != null and vsys.enabled and not vsys.is_actor_visible_to_viewer(a.actor_id):
					continue
				var ap: Vector2 = to_px.call(a.pos)
				if a.actor_id == 1:
					# Local player: bright gold directional arrow!
					var fwd: Vector2 = a.facing_dir.normalized() if a.facing_dir.length_squared() > 0.01 else Vector2(0.0, -1.0)
					var side := Vector2(-fwd.y, fwd.x)
					var tri := PackedVector2Array([
						ap + fwd * 5.6,
						ap - fwd * 3.4 + side * 3.6,
						ap - fwd * 3.4 - side * 3.6,
					])
					draw_colored_polygon(tri, Color(1.0, 0.90, 0.44, 1.0))
				elif is_ally:
					# Living teammate sharing vision!
					var tcol: Color = FactionPalette.get_team_color(a.team_id, a.actor_id)
					draw_arc(ap, 6.2, 0.0, TAU, 16, Color(tcol.r, tcol.g, tcol.b, 0.42), 1.0)
					draw_circle(ap, 3.6, tcol.lightened(0.25))
				else:
					# Spotted hostile!
					var ecol: Color = FactionPalette.get_team_color(a.team_id, a.actor_id) if _match_ctrl.is_multi_actor_match() else Color(0.98, 0.28, 0.22, 1.0)
					var dm := PackedVector2Array([
						ap + Vector2(0.0, -4.4),
						ap + Vector2(4.4, 0.0),
						ap + Vector2(0.0, 4.4),
						ap + Vector2(-4.4, 0.0),
					])
					draw_colored_polygon(dm, ecol)

	func _draw_fpv_heading_up_radar(rect: Rect2, inner: Rect2) -> void:
		var arena: ArenaGeometry = _match_ctrl.arena
		var vsys: VisionSystem = _match_ctrl.vision_sys
		var center: Vector2 = rect.get_center()
		var rad_px: float = minf(inner.size.x, inner.size.y) * 0.49
		var radar_scale: float = rad_px / FPV_RADAR_WORLD_RADIUS

		var p_pos: Vector2 = _match_ctrl.player_actor.pos if _match_ctrl.player_actor != null else Vector2.ZERO
		var p_fwd: Vector2 = heading_override
		if p_fwd.length_squared() < 0.001:
			p_fwd = _match_ctrl.player_actor.facing_dir if _match_ctrl.player_actor != null else Vector2(0.0, -1.0)
		p_fwd = p_fwd.normalized() if p_fwd.length_squared() > 0.001 else Vector2(0.0, -1.0)
		var p_right := Vector2(-p_fwd.y, p_fwd.x)

		# Map world point -> heading-up radar pixel (forward = up -Y, right = right +X)
		var to_radar := func(w: Vector2) -> Vector2:
			var d: Vector2 = w - p_pos
			return center + Vector2(d.dot(p_right), -d.dot(p_fwd)) * radar_scale

		# Circular Sumi-e radar backing & gold compass bezel
		draw_circle(center, rad_px + 3.0, Color(0.028, 0.038, 0.054, 0.90))
		draw_circle(center, rad_px, Color(0.08, 0.11, 0.16, 0.92))
		draw_arc(center, rad_px * 0.42, 0.0, TAU, 28, Color(0.84, 0.72, 0.42, 0.18), 1.0)
		draw_arc(center, rad_px * 0.76, 0.0, TAU, 36, Color(0.84, 0.72, 0.42, 0.22), 1.0)
		draw_arc(center, rad_px + 1.0, 0.0, TAU, 48, Color(0.88, 0.76, 0.44, 0.72), 1.8)
		# Forward 12-o'clock tick notch & 110 deg FOV wedge pointing UP
		draw_line(center + Vector2(0.0, -rad_px - 3.0), center + Vector2(0.0, -rad_px + 5.0), Color(1.0, 0.90, 0.48, 0.95), 2.0)
		var half_fov: float = deg_to_rad(54.0)
		var cone_pts := PackedVector2Array([center])
		for si in range(9):
			var ang_c: float = -PI * 0.5 - half_fov + (half_fov * 2.0) * (float(si) / 8.0)
			cone_pts.append(center + Vector2(cos(ang_c), sin(ang_c)) * (rad_px * 0.96))
		draw_colored_polygon(cone_pts, Color(0.96, 0.86, 0.48, 0.11))
		draw_line(center, cone_pts[1], Color(0.96, 0.86, 0.48, 0.30), 1.0)
		draw_line(center, cone_pts[cone_pts.size() - 1], Color(0.96, 0.86, 0.48, 0.30), 1.0)
		# Subtle rotating radar sweep line
		var sw_end: Vector2 = center + Vector2(cos(_radar_sweep_angle), sin(_radar_sweep_angle)) * rad_px
		draw_line(center, sw_end, Color(0.92, 0.82, 0.48, 0.26), 1.2)

		# Nearby solid walls & breakable doors rotated into player heading-up frame (cached + fast-path inside circle!)
		var broken_cnt: int = 0
		for b_chk: ArenaGeometry.BoxObstacle in arena.boxes:
			if b_chk.broken:
				broken_cnt += 1
		var arena_iid: int = arena.get_instance_id()
		var walls_dirty: bool = (
			_cached_radar_arena_id != arena_iid
			or _cached_radar_broken != broken_cnt
			or absf(_cached_radar_rad - rad_px) > 0.5
			or _cached_radar_pos.distance_squared_to(p_pos) > 0.0225 # > 0.15m
			or _cached_radar_fwd.dot(p_fwd) < 0.99965 # > ~1.5 deg
		)
		if walls_dirty:
			_cached_radar_arena_id = arena_iid
			_cached_radar_broken = broken_cnt
			_cached_radar_rad = rad_px
			_cached_radar_pos = p_pos
			_cached_radar_fwd = p_fwd
			_cached_radar_walls.clear()
			var clip_r: float = maxf(4.0, rad_px - 1.5)
			var clip_r_sq: float = clip_r * clip_r
			var clip_circle := PackedVector2Array()
			for b: ArenaGeometry.BoxObstacle in arena.boxes:
				if b.broken:
					continue
				var b_he: Vector2 = (b.max_pt - b.min_pt) * 0.5
				if b_he.x <= 0.02 or b_he.y <= 0.02:
					continue
				var max_d: float = FPV_RADAR_WORLD_RADIUS + b_he.length()
				if b.center.distance_squared_to(p_pos) > max_d * max_d:
					continue
				var v0: Vector2 = to_radar.call(Vector2(b.min_pt.x, b.min_pt.y))
				var v1: Vector2 = to_radar.call(Vector2(b.max_pt.x, b.min_pt.y))
				var v2: Vector2 = to_radar.call(Vector2(b.max_pt.x, b.max_pt.y))
				var v3: Vector2 = to_radar.call(Vector2(b.min_pt.x, b.max_pt.y))
				var bcol: Color = Color(0.88, 0.78, 0.50, 0.72) if b.breakable else (Color(0.66, 0.76, 0.86, 0.78) if b.reflective else Color(0.36, 0.42, 0.50, 0.80))
				var poly := PackedVector2Array([v0, v1, v2, v3])
				# Fast path: all 4 corners strictly inside radar circle -> skip expensive polygon intersection & triangulation!
				if (
					v0.distance_squared_to(center) <= clip_r_sq
					and v1.distance_squared_to(center) <= clip_r_sq
					and v2.distance_squared_to(center) <= clip_r_sq
					and v3.distance_squared_to(center) <= clip_r_sq
				):
					_cached_radar_walls.append({"poly": poly, "col": bcol})
					continue
				if clip_circle.is_empty():
					for ci in range(24):
						var c_ang: float = float(ci) * TAU / 24.0
						clip_circle.append(center + Vector2(cos(c_ang), sin(c_ang)) * clip_r)
				var clipped_list: Array[PackedVector2Array] = Geometry2D.intersect_polygons(poly, clip_circle)
				for cp: PackedVector2Array in clipped_list:
					if cp.size() >= 3 and not Geometry2D.triangulate_polygon(cp).is_empty():
						_cached_radar_walls.append({"poly": cp, "col": bcol})
		for rw: Dictionary in _cached_radar_walls:
			draw_colored_polygon(rw["poly"], rw["col"])

		# Cover brush/curtains inside radar range
		for occ: ArenaGeometry.SightOccluder in arena.sight_occluders:
			var oc_p: Vector2 = to_radar.call(occ.center)
			if oc_p.distance_to(center) > rad_px - 3.0:
				continue
			var r_oc: float = clampf(occ.radius * radar_scale, 2.5, 10.0)
			var c_oc: Color = Color(0.22, 0.54, 0.38, 0.36) if occ.mode == &"brush" else Color(0.55, 0.28, 0.28, 0.34)
			draw_circle(oc_p, r_oc, c_oc)

		# Sound ripples inside radar range
		if vsys != null:
			for rp2: Dictionary in vsys.viewer_sound_ripples:
				var rp_p2: Vector2 = to_radar.call(rp2["pos"])
				var off_r: Vector2 = rp_p2 - center
				if off_r.length() > rad_px - 3.0:
					rp_p2 = center + off_r.normalized() * (rad_px - 3.0)
				var age_f2: float = clampf(float(_match_ctrl.sim_tick - int(rp2["tick"])) / 36.0, 0.0, 1.0)
				draw_arc(rp_p2, lerpf(2.5, 9.0, age_f2), 0.0, TAU, 16, Color(0.98, 0.44, 0.30, (1.0 - age_f2) * 0.75), 1.3)

		# Own dropped shurikens inside radar range
		if _match_ctrl.proj_sys != null and _match_ctrl.player_actor != null and _match_ctrl.player_actor.ranged_weapon != null:
			var my_wid: StringName = _match_ctrl.player_actor.ranged_weapon.weapon_id
			var low_ammo_p: bool = (_match_ctrl.player_actor.ammo <= 0)
			for pk: ProjectileSystem.PickupData in _match_ctrl.proj_sys.pickups:
				if pk.weapon_id != my_wid:
					continue
				var pkp: Vector2 = to_radar.call(pk.pos)
				if pkp.distance_to(center) <= rad_px - 2.5:
					draw_circle(pkp, 2.8 if low_ammo_p else 2.0, Color(1.0, 0.88, 0.36, 0.92) if low_ammo_p else Color(0.45, 0.92, 0.96, 0.75))

		# Allies & Enemies (exact when spotted, fuzzy pulsing sector ring when unseen; clamped to rim if beyond radar radius!)
		var r_pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		for bl: Dictionary in _fpv_radar_blips:
			var raw_p: Vector2 = to_radar.call(bl["pos"])
			var off_b: Vector2 = raw_p - center
			var clamped_edge: bool = off_b.length() > rad_px - 5.0
			var bp: Vector2 = center + off_b.normalized() * (rad_px - 5.0) if clamped_edge else raw_p
			var b_ally: bool = bool(bl.get("is_ally", false))
			var b_exact: bool = bool(bl.get("exact", true))
			var b_tid: int = int(bl.get("team_id", 2))
			var b_aid: int = int(bl.get("actor_id", 2))
			if b_ally:
				var tcol_r: Color = FactionPalette.get_team_color(b_tid, b_aid)
				draw_arc(bp, 5.8, 0.0, TAU, 16, Color(tcol_r.r, tcol_r.g, tcol_r.b, 0.55), 1.2)
				draw_circle(bp, 3.6, tcol_r.lightened(0.28))
			elif b_exact and not clamped_edge:
				var ecol_r: Color = FactionPalette.get_team_color(b_tid, b_aid) if _match_ctrl.is_multi_actor_match() else Color(0.98, 0.28, 0.22, 1.0)
				var dm_r := PackedVector2Array([
					bp + Vector2(0.0, -4.6),
					bp + Vector2(4.6, 0.0),
					bp + Vector2(0.0, 4.6),
					bp + Vector2(-4.6, 0.0),
				])
				draw_colored_polygon(dm_r, ecol_r)
				draw_arc(bp, 6.2, 0.0, TAU, 14, Color(1.0, 0.72, 0.62, 0.75), 1.0)
			else:
				var stealthed_r: bool = bool(bl.get("stealthed", false))
				var base_col: Color = FactionPalette.get_team_color(b_tid, b_aid) if _match_ctrl.is_multi_actor_match() else Color(0.98, 0.34, 0.26, 1.0)
				var rad_b: float = 5.5 if clamped_edge else clampf(float(bl.get("radius", 1.85)) * radar_scale, 6.0, 12.0)
				var fill_a: float = (0.16 if stealthed_r else 0.24) + r_pulse * 0.08
				var ring_a: float = (0.48 if stealthed_r else 0.74) + r_pulse * 0.20
				draw_circle(bp, rad_b, Color(base_col.r, base_col.g, base_col.b, fill_a))
				draw_arc(bp, rad_b + r_pulse * 1.6, 0.0, TAU, 18, Color(base_col.r, base_col.g, base_col.b, ring_a), 1.3)
				draw_circle(bp, 2.4, Color(base_col.r, base_col.g, base_col.b, 0.75 if not stealthed_r else 0.45))

		# Player centered gold upward arrow (always points 12 o'clock!)
		var self_tri := PackedVector2Array([
			center + Vector2(0.0, -6.2),
			center + Vector2(4.2, 4.0),
			center + Vector2(-4.2, 4.0),
		])
		draw_colored_polygon(self_tri, Color(1.0, 0.90, 0.44, 1.0))

# =============================================================================
# 11. ShurikenProgressBar — Katana-blade progress trough with a spinning 4-blade
#     shuriken riding the leading edge (used by BootSplash & async transitions)
# =============================================================================
class ShurikenProgressBar extends Control:
	var progress: float = 0.0
	var auto_animate: bool = true
	var _spin: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(240, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_progress(p: float) -> void:
		progress = clampf(p, 0.0, 1.0)
		queue_redraw()

	func step_visual(dt: float) -> void:
		_spin += dt * 9.5
		queue_redraw()

	func _process(delta: float) -> void:
		if auto_animate and visible:
			_spin += delta * 9.5
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 36.0 or h < 12.0:
			return
		var bar_h: float = 10.0
		var y0: float = (h - bar_h) * 0.5
		var skew: float = 7.0
		var pad_x: float = 14.0
		var track_x0: float = pad_x
		var track_w: float = maxf(16.0, w - pad_x * 2.0)

		# 1. Dark lacquer skewed trough
		var bg_poly := PackedVector2Array([
			Vector2(track_x0 + skew, y0),
			Vector2(track_x0 + track_w, y0),
			Vector2(track_x0 + track_w - skew, y0 + bar_h),
			Vector2(track_x0, y0 + bar_h),
		])
		draw_colored_polygon(bg_poly, Color(0.045, 0.055, 0.076, 0.94))

		# Gold trough border
		var border_pts := PackedVector2Array([
			Vector2(track_x0 + skew, y0),
			Vector2(track_x0 + track_w, y0),
			Vector2(track_x0 + track_w - skew, y0 + bar_h),
			Vector2(track_x0, y0 + bar_h),
			Vector2(track_x0 + skew, y0),
		])
		draw_polyline(border_pts, Color(0.76, 0.64, 0.38, 0.58), 1.3, true)

		# Subtle quarter tick notches
		for q in [0.25, 0.50, 0.75]:
			var tx: float = track_x0 + track_w * float(q)
			draw_line(Vector2(tx + 2.0, y0), Vector2(tx - 2.0, y0 + bar_h), Color(0.76, 0.64, 0.38, 0.24), 1.0, true)

		# 2. Filled glowing katana-energy blade bar
		var p: float = clampf(progress, 0.0, 1.0)
		var fill_w: float = maxf(0.0, (track_w - skew) * p)
		if fill_w > 2.0:
			var fill_poly := PackedVector2Array([
				Vector2(track_x0 + skew, y0 + 1.0),
				Vector2(track_x0 + skew + fill_w, y0 + 1.0),
				Vector2(track_x0 + fill_w, y0 + bar_h - 1.0),
				Vector2(track_x0 + 1.0, y0 + bar_h - 1.0),
			])
			var cols := PackedColorArray([
				Color(0.24, 0.62, 0.78, 0.95),
				Color(0.96, 0.84, 0.52, 0.98),
				Color(0.86, 0.34, 0.24, 0.96),
				Color(0.16, 0.42, 0.56, 0.92),
			])
			draw_polygon(fill_poly, cols)
			# Crisp moonlight specular highlight along top blade edge
			draw_line(Vector2(track_x0 + skew + 2.0, y0 + 2.0), Vector2(track_x0 + skew + fill_w - 1.0, y0 + 2.0), Color(1.0, 0.97, 0.88, 0.82), 1.6, true)

		# 3. Prominent Spinning 4-Blade Shuriken riding the leading edge!
		var tip_c := Vector2(track_x0 + skew * 0.5 + fill_w, h * 0.5)

		# Wind-slash motion trail behind the flying shuriken
		if fill_w > 8.0:
			var trail_len: float = minf(42.0, fill_w)
			draw_line(tip_c - Vector2(trail_len, 4.0), tip_c - Vector2(6.0, 1.5), Color(0.98, 0.86, 0.56, 0.42), 1.8, true)
			draw_line(tip_c - Vector2(trail_len * 0.78, -4.0), tip_c - Vector2(6.0, -1.5), Color(0.45, 0.86, 0.96, 0.36), 1.5, true)

		# Soft moon-gold & vermilion spin aura
		draw_circle(tip_c, 16.5, Color(0.96, 0.76, 0.36, 0.14))
		draw_arc(tip_c, 14.5, _spin, _spin + PI * 1.25, 16, Color(0.98, 0.88, 0.60, 0.44), 1.4, true)
		draw_arc(tip_c, 12.0, _spin + PI, _spin + PI * 1.85, 14, Color(0.90, 0.32, 0.22, 0.42), 1.2, true)

		# Outer metallic 4-blade shuriken silhouette
		var outer_r: float = 14.5
		var inner_r: float = 4.6
		var shuriken_pts := PackedVector2Array()
		for i in range(8):
			var ang: float = _spin + float(i) * PI * 0.25
			var rad: float = outer_r if (i % 2 == 0) else inner_r
			# Slight forward-swept curved blade twist for authentic ninja shuriken feel
			var twist: float = 0.16 if (i % 2 == 0) else 0.0
			shuriken_pts.append(tip_c + Vector2(cos(ang + twist), sin(ang + twist)) * rad)
		# Dark ink outline halo for crisp contrast
		draw_colored_polygon(shuriken_pts, Color(0.94, 0.96, 0.99, 0.98))
		var outline_pts := shuriken_pts.duplicate()
		outline_pts.append(shuriken_pts[0])
		draw_polyline(outline_pts, Color(0.08, 0.10, 0.14, 0.92), 1.4, true)

		# Dark steel inner bevel star for 3D metallic blade facet
		var bevel_pts := PackedVector2Array()
		for i in range(8):
			var ang: float = _spin + float(i) * PI * 0.25
			var rad: float = outer_r * 0.68 if (i % 2 == 0) else inner_r * 0.72
			var twist: float = 0.08 if (i % 2 == 0) else 0.0
			bevel_pts.append(tip_c + Vector2(cos(ang + twist), sin(ang + twist)) * rad)
		draw_colored_polygon(bevel_pts, Color(0.32, 0.38, 0.46, 0.92))

		# Center hub ring + dark hollow center hole
		draw_circle(tip_c, 3.6, Color(0.86, 0.70, 0.38, 0.95))
		draw_circle(tip_c, 2.0, Color(0.05, 0.06, 0.09, 1.0))


## Bespoke Dark Sumi-e Combat Skill Slot with:
## - Custom vector skill glyphs (Katana 4-step, Wind-Dash afterimage, Normal Shuriken, Charged Starburst Shuriken)
## - Clockwise dark-ink radial pie cooldown sweep + sweeping bright edge + centered decimal countdown
## - Outer progress arc (melee combo grace timer / Q auto-charge 0..100% / stamina recovery fill)
## - Ready-completion ink bloom flash + lacquered keycap tag + micro status stamp + bottom skill name
class SkillSlotWidget extends Control:
	# slot_kind: &"melee" | &"dodge" | &"throw" | &"charge"
	var slot_kind: StringName = &"melee"
	var weapon_id: StringName = &"straight"
	var accent_color: Color = UISumieArt.GOLD
	var key_text: String = "左键"
	var title_text: String = "影流四式"
	var corner_badge: String = "" # e.g. "贰", "6", "35体", "瞬发"
	var corner_badge_color: Color = UISumieArt.PAPER_WHITE

	# Authoritative cooldown & state fields (updated every frame from 60Hz sim)
	var cooldown_ratio: float = 0.0 # 0.0 = ready, 1.0 = full cooldown remaining
	var cooldown_sec: float = 0.0
	var ring_progress: float = 0.0 # 0..1 outer ring (charge progress / combo window / stamina ratio)
	var ring_color: Color = UISumieArt.GOLD_BRIGHT
	var is_active: bool = false # currently executing / charging
	var is_highlighted: bool = false # 2nd-click trigger ready / overcharge ready / combo window open
	var is_disabled: bool = false # out of ammo / low stamina / staggered
	var disabled_reason: String = "" # optional tiny label e.g. "空弹" / "缺体"
	var combo_step: int = 0 # 0..3 for melee glyph flair

	var _pulse_t: float = 0.0
	var _ready_flash: float = 0.0
	var _was_on_cooldown: bool = false
	var _locked_shake_t: float = 0.0

	func trigger_locked_shake() -> void:
		_locked_shake_t = 0.28
		queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(68, 82)

	func update_slot(
		p_wid: StringName,
		p_accent: Color,
		p_key: String,
		p_title: String,
		p_cd_ratio: float,
		p_cd_sec: float,
		p_ring_prog: float,
		p_ring_col: Color,
		p_active: bool,
		p_highlight: bool,
		p_disabled: bool,
		p_disabled_reason: String,
		p_badge: String,
		p_badge_col: Color,
		p_combo_step: int,
		dt: float
	) -> void:
		var clamped_cd: float = clampf(p_cd_ratio, 0.0, 1.0)
		var was_cd: bool = _was_on_cooldown
		_was_on_cooldown = clamped_cd > 0.01
		if was_cd and not _was_on_cooldown and not p_disabled:
			_ready_flash = 1.0

		var changed: bool = (
			weapon_id != p_wid
			or accent_color != p_accent
			or key_text != p_key
			or title_text != p_title
			or absf(cooldown_ratio - clamped_cd) > 0.004
			or absf(cooldown_sec - p_cd_sec) > 0.02
			or absf(ring_progress - p_ring_prog) > 0.004
			or ring_color != p_ring_col
			or is_active != p_active
			or is_highlighted != p_highlight
			or is_disabled != p_disabled
			or disabled_reason != p_disabled_reason
			or corner_badge != p_badge
			or corner_badge_color != p_badge_col
			or combo_step != p_combo_step
		)

		weapon_id = p_wid
		accent_color = p_accent
		key_text = p_key
		title_text = p_title
		cooldown_ratio = clamped_cd
		cooldown_sec = maxf(0.0, p_cd_sec)
		ring_progress = clampf(p_ring_prog, 0.0, 1.0)
		ring_color = p_ring_col
		is_active = p_active
		is_highlighted = p_highlight
		is_disabled = p_disabled
		disabled_reason = p_disabled_reason
		corner_badge = p_badge
		corner_badge_color = p_badge_col
		combo_step = p_combo_step

		if _ready_flash > 0.0:
			_ready_flash = maxf(0.0, _ready_flash - dt * 3.4)
			changed = true
		if _locked_shake_t > 0.0:
			_locked_shake_t = maxf(0.0, _locked_shake_t - dt)
			changed = true
		if is_active or is_highlighted:
			_pulse_t += dt * 7.5
			changed = true
		else:
			_pulse_t = 0.0

		if changed:
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 36.0 or h < 44.0:
			return

		var font: Font = UISumieArt.get_body_font()
		if font == null:
			font = ThemeDB.fallback_font
		var disp_font: Font = UISumieArt.get_display_font()
		if disp_font == null:
			disp_font = font

		# Top lacquered square icon box (leaves 18px bottom strip for crisp skill title)
		var box_s: float = minf(w - 4.0, h - 20.0)
		var shake_ox: float = 0.0
		if _locked_shake_t > 0.0:
			shake_ox = sin(_locked_shake_t * 62.0) * 4.5 * clampf(_locked_shake_t / 0.28, 0.0, 1.0)
		var bx: float = (w - box_s) * 0.5 + shake_ox
		var by: float = 2.0
		var box_rect := Rect2(Vector2(bx, by), Vector2(box_s, box_s))
		var c := box_rect.position + box_rect.size * 0.5
		var half: float = box_s * 0.5
		var ch: float = 6.5 # Chamfered octagonal sumi-e lacquer corners

		var oct := PackedVector2Array([
			Vector2(bx + ch, by),
			Vector2(bx + box_s - ch, by),
			Vector2(bx + box_s, by + ch),
			Vector2(bx + box_s, by + box_s - ch),
			Vector2(bx + box_s - ch, by + box_s),
			Vector2(bx + ch, by + box_s),
			Vector2(bx, by + box_s - ch),
			Vector2(bx, by + ch),
		])

		# 1. Background lacquer plate
		var pulse: float = 0.5 + 0.5 * sin(_pulse_t)
		var bg_col := Color(0.055, 0.068, 0.092, 0.92)
		if is_disabled:
			bg_col = Color(0.05, 0.045, 0.055, 0.86)
		elif is_active:
			bg_col = Color(
				lerpf(0.08, accent_color.r * 0.34, 0.65 + 0.35 * pulse),
				lerpf(0.09, accent_color.g * 0.34, 0.65 + 0.35 * pulse),
				lerpf(0.11, accent_color.b * 0.34, 0.65 + 0.35 * pulse),
				0.96
			)
		elif is_highlighted:
			bg_col = Color(0.07 + accent_color.r * 0.14 * pulse, 0.08 + accent_color.g * 0.14 * pulse, 0.10 + accent_color.b * 0.14 * pulse, 0.94)
		draw_colored_polygon(oct, bg_col)
		if _locked_shake_t > 0.0:
			var sh_a: float = clampf(_locked_shake_t / 0.28, 0.0, 1.0)
			var oct_close := PackedVector2Array(oct)
			oct_close.append(oct[0])
			draw_polyline(oct_close, Color(1.0, 0.30, 0.22, 0.92 * sh_a), 2.4, true)

		# Subtle radial inner ink vignette glow
		if not is_disabled and cooldown_ratio <= 0.01:
			var glow_a: float = 0.20 if (is_active or is_highlighted) else 0.09
			draw_circle(c, half * 0.72, Color(accent_color.r, accent_color.g, accent_color.b, glow_a))

		# 2. Custom vector skill glyph
		var glyph_col: Color = accent_color.lightened(0.22) if (is_active or is_highlighted) else accent_color.lightened(0.08)
		if is_disabled:
			glyph_col = Color(0.38, 0.42, 0.48, 0.58)
		elif cooldown_ratio > 0.01:
			glyph_col = Color(glyph_col.r * 0.55, glyph_col.g * 0.55, glyph_col.b * 0.55, 0.72)

		var gr: float = half * 0.56
		match slot_kind:
			&"melee":
				_draw_melee_glyph(c, gr, glyph_col)
			&"dodge":
				_draw_dodge_glyph(c, gr, glyph_col)
			&"throw":
				UISumieArt.draw_weapon_glyph(self, weapon_id, c + Vector2(0.0, 2.0), gr, glyph_col)
			&"charge":
				# Golden starburst aura behind charged shuriken so Q is instantly distinct from E!
				var aura_c := Color(UISumieArt.GOLD_BRIGHT.r, UISumieArt.GOLD_BRIGHT.g, UISumieArt.GOLD_BRIGHT.b, 0.28 if is_disabled else (0.78 if is_active else 0.45))
				for ray_i in range(8):
					var ang_r: float = float(ray_i) * PI * 0.25 + (0.25 * _pulse_t if is_active else 0.0)
					var d_r := Vector2(cos(ang_r), sin(ang_r))
					draw_line(c + Vector2(0.0, 2.0) + d_r * (gr * 0.62), c + Vector2(0.0, 2.0) + d_r * (gr * 1.18), aura_c, 1.6 if ray_i % 2 == 0 else 1.1, true)
				draw_arc(c + Vector2(0.0, 2.0), gr * 0.88, 0.0, TAU, 24, Color(aura_c.r, aura_c.g, aura_c.b, aura_c.a * 0.6), 1.2, true)
				UISumieArt.draw_weapon_glyph(self, weapon_id, c + Vector2(0.0, 2.0), gr * 0.86, glyph_col)

		# 3. Clockwise dark-ink radial pie cooldown sweep
		if cooldown_ratio > 0.008:
			var start_a: float = -PI * 0.5
			var sweep_a: float = cooldown_ratio * TAU
			var segs: int = maxi(6, int(ceilf(cooldown_ratio * 28.0)))
			var pie_r: float = half * 0.94
			var pie_pts := PackedVector2Array([c])
			for i in range(segs + 1):
				var ang_p: float = start_a + sweep_a * (float(i) / float(segs))
				var px: float = clampf(c.x + cos(ang_p) * pie_r * 1.35, bx + 1.5, bx + box_s - 1.5)
				var py: float = clampf(c.y + sin(ang_p) * pie_r * 1.35, by + 1.5, by + box_s - 1.5)
				pie_pts.append(Vector2(px, py))
			draw_colored_polygon(pie_pts, Color(0.02, 0.025, 0.04, 0.76))
			# Bright sweeping radial edge line
			var edge_end := pie_pts[pie_pts.size() - 1]
			draw_line(c, edge_end, Color(UISumieArt.GOLD_BRIGHT.r, UISumieArt.GOLD_BRIGHT.g, UISumieArt.GOLD_BRIGHT.b, 0.82), 1.6, true)

		# 4. Outer progress arc (Q auto-charge / melee combo window / dodge stamina recharge)
		if ring_progress > 0.01:
			var r_arc: float = half - 3.0
			draw_arc(c, r_arc, -PI * 0.5, -PI * 0.5 + TAU * ring_progress, 28, ring_color, 2.4, true)

		# 5. Lacquered chamfered border + ready-bloom flash
		var border_col := Color(accent_color.r, accent_color.g, accent_color.b, 0.58)
		var border_w: float = 1.5
		if is_disabled:
			border_col = Color(0.65, 0.24, 0.20, 0.58)
		elif is_active:
			border_col = UISumieArt.GOLD_BRIGHT
			border_w = 2.4
		elif is_highlighted:
			border_col = accent_color.lightened(0.28)
			border_w = 2.2
		var oct_closed := oct.duplicate()
		oct_closed.append(oct[0])
		draw_polyline(oct_closed, border_col, border_w, true)

		if _ready_flash > 0.01:
			var f_col := Color(1.0, 0.95, 0.78, _ready_flash * 0.55)
			draw_colored_polygon(oct, Color(1.0, 0.94, 0.76, _ready_flash * 0.22))
			draw_polyline(oct_closed, f_col, 2.8, true)

		# 6. Centered Cooldown Countdown Text (or Disabled micro tag)
		if cooldown_sec > 0.02:
			var cd_txt: String = "%.1f" % cooldown_sec if cooldown_sec < 9.95 else "%d" % int(ceilf(cooldown_sec))
			var sz_cd: int = 18
			var tw_cd: Vector2 = disp_font.get_string_size(cd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_cd)
			var pos_cd := Vector2(c.x - tw_cd.x * 0.5, c.y + disp_font.get_ascent(sz_cd) * 0.36)
			draw_string(disp_font, pos_cd + Vector2(1.0, 1.5), cd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_cd, Color(0.0, 0.0, 0.0, 0.90))
			draw_string(disp_font, pos_cd, cd_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_cd, UISumieArt.PAPER_WHITE)
		elif is_disabled and not disabled_reason.is_empty():
			var sz_d: int = 12
			var tw_d: Vector2 = font.get_string_size(disabled_reason, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_d)
			var pos_d := Vector2(c.x - tw_d.x * 0.5, c.y + font.get_ascent(sz_d) * 0.36)
			draw_string(font, pos_d + Vector2(1.0, 1.0), disabled_reason, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_d, Color(0.0, 0.0, 0.0, 0.90))
			draw_string(font, pos_d, disabled_reason, HORIZONTAL_ALIGNMENT_LEFT, -1, sz_d, UISumieArt.VERMILION_BRIGHT)

		# 7. Top-Left Keycap Badge (e.g. "左键", "右键", "E", "Q", "RB")
		if not key_text.is_empty():
			var k_sz: int = 10 if key_text.length() >= 3 else 11
			var k_tw: Vector2 = font.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, k_sz)
			var kp_w: float = maxf(18.0, k_tw.x + 7.0)
			var kp_h: float = 15.0
			var k_rect := Rect2(Vector2(bx - 1.0, by - 1.0), Vector2(kp_w, kp_h))
			draw_rect(k_rect, Color(0.04, 0.05, 0.075, 0.94), true)
			draw_rect(k_rect, Color(border_col.r, border_col.g, border_col.b, 0.82), false, 1.1)
			var k_pos := Vector2(k_rect.position.x + (kp_w - k_tw.x) * 0.5, k_rect.position.y + kp_h * 0.5 + font.get_ascent(k_sz) * 0.34)
			draw_string(font, k_pos, key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, k_sz, UISumieArt.PAPER_WHITE)

		# 8. Bottom-Right Micro Status Stamp (ammo count / combo kanji / stamina cost / "瞬发")
		if not corner_badge.is_empty():
			var b_sz: int = 10 if corner_badge.length() >= 2 else 11
			var b_tw: Vector2 = font.get_string_size(corner_badge, HORIZONTAL_ALIGNMENT_LEFT, -1, b_sz)
			var bp_w: float = maxf(16.0, b_tw.x + 6.0)
			var bp_h: float = 14.0
			var b_rect := Rect2(Vector2(bx + box_s - bp_w + 1.0, by + box_s - bp_h + 1.0), Vector2(bp_w, bp_h))
			draw_rect(b_rect, Color(0.04, 0.05, 0.075, 0.94), true)
			draw_rect(b_rect, Color(corner_badge_color.r, corner_badge_color.g, corner_badge_color.b, 0.78), false, 1.0)
			var b_pos := Vector2(b_rect.position.x + (bp_w - b_tw.x) * 0.5, b_rect.position.y + bp_h * 0.5 + font.get_ascent(b_sz) * 0.34)
			draw_string(font, b_pos, corner_badge, HORIZONTAL_ALIGNMENT_LEFT, -1, b_sz, corner_badge_color)

		# 9. Bottom Skill Title Label (crisp 11px)
		if not title_text.is_empty():
			var t_sz: int = 11
			var t_tw: Vector2 = font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, t_sz)
			var t_col: Color = UISumieArt.GOLD_BRIGHT if (is_active or is_highlighted) else (UISumieArt.MIST_DIM if is_disabled else UISumieArt.PAPER_WHITE)
			var t_pos := Vector2(clampf((w - t_tw.x) * 0.5, 0.0, maxf(0.0, w - t_tw.x)), h - 3.0)
			draw_string(font, t_pos + Vector2(0.8, 0.8), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, t_sz, Color(0.0, 0.0, 0.0, 0.85))
			draw_string(font, t_pos, title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, t_sz, t_col)

	func _draw_melee_glyph(c: Vector2, r: float, col: Color) -> void:
		# Curved katana silhouette + dynamic slash crescent matching 4-step combo stance!
		var slash_col := Color(UISumieArt.GOLD_BRIGHT.r, UISumieArt.GOLD_BRIGHT.g, UISumieArt.GOLD_BRIGHT.b, col.a * 0.72)
		if combo_step == 3:
			# 4th step: 360° crescent ring
			draw_arc(c, r * 0.98, 0.2, TAU - 0.35, 22, Color(UISumieArt.VERMILION_BRIGHT.r, UISumieArt.VERMILION_BRIGHT.g, UISumieArt.VERMILION_BRIGHT.b, col.a * 0.85), 2.3, true)
		elif combo_step == 2:
			# 3rd step: piercing forward thrust streaks
			draw_line(c + Vector2(-r * 0.95, r * 0.35), c + Vector2(r * 1.05, -r * 0.35), slash_col, 2.2, true)
			draw_line(c + Vector2(-r * 0.75, r * 0.60), c + Vector2(r * 0.85, 0.0), Color(slash_col.r, slash_col.g, slash_col.b, slash_col.a * 0.5), 1.3, true)
		else:
			# 1st / 2nd step: sweeping ink slash arc
			draw_arc(c + Vector2(-r * 0.12, r * 0.12), r * 0.96, -PI * 0.88, -PI * 0.08, 16, slash_col, 2.2 if combo_step == 1 else 1.8, true)

		# Katana blade (diagonal from bottom-left hilt to top-right tip)
		var blade := PackedVector2Array([
			c + Vector2(-r * 0.42, r * 0.48),
			c + Vector2(r * 0.78, -r * 0.76),
			c + Vector2(r * 0.92, -r * 0.56),
			c + Vector2(-r * 0.26, r * 0.62),
		])
		draw_colored_polygon(blade, col)
		# Tsuba (handguard) & Tsuka (hilt)
		draw_line(c + Vector2(-r * 0.56, r * 0.28), c + Vector2(-r * 0.16, r * 0.68), UISumieArt.GOLD_BRIGHT, 2.2, true)
		draw_line(c + Vector2(-r * 0.40, r * 0.50), c + Vector2(-r * 0.80, r * 0.86), Color(col.r * 0.65, col.g * 0.65, col.b * 0.65, col.a), 3.0, true)

	func _draw_dodge_glyph(c: Vector2, r: float, col: Color) -> void:
		# Swift ninja wind-dash: dual forward afterimage chevrons + speed wind streaks!
		var ghost_col := Color(col.r, col.g, col.b, col.a * 0.42)
		# Trailing wind lines
		draw_line(c + Vector2(-r * 1.05, -r * 0.42), c + Vector2(-r * 0.18, -r * 0.42), ghost_col, 1.5, true)
		draw_line(c + Vector2(-r * 1.12, 0.0), c + Vector2(-r * 0.05, 0.0), Color(col.r, col.g, col.b, col.a * 0.65), 1.8, true)
		draw_line(c + Vector2(-r * 0.95, r * 0.44), c + Vector2(-r * 0.22, r * 0.44), ghost_col, 1.5, true)

		# Back afterimage chevron
		var ch1 := PackedVector2Array([
			c + Vector2(-r * 0.28, -r * 0.66),
			c + Vector2(r * 0.34, 0.0),
			c + Vector2(-r * 0.28, r * 0.66),
			c + Vector2(-r * 0.02, 0.0),
		])
		draw_colored_polygon(ch1, ghost_col)

		# Front razor chevron
		var ch2 := PackedVector2Array([
			c + Vector2(r * 0.14, -r * 0.72),
			c + Vector2(r * 0.92, 0.0),
			c + Vector2(r * 0.14, r * 0.72),
			c + Vector2(r * 0.44, 0.0),
		])
		draw_colored_polygon(ch2, col)


# ==============================================================================
# 16. OffscreenThreatOverlay — Edge Directional Arrow for Visible Offscreen Projectiles
# ==============================================================================
class OffscreenThreatOverlay extends Control:
	var threats: Array[Dictionary] = [] # [{ "pos": Vector2, "angle": float, "unblockable": bool, "urgency": float }]
	var _anim_t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_threats(items: Array[Dictionary], dt: float) -> void:
		var had_any: bool = not threats.is_empty()
		threats = items
		if not threats.is_empty():
			_anim_t += dt * 10.0
			queue_redraw()
		elif had_any:
			_anim_t = 0.0
			queue_redraw()

	func _draw() -> void:
		if threats.is_empty():
			return
		var font: Font = UISumieArt.get_body_font()
		if font == null:
			font = ThemeDB.fallback_font
		var pulse: float = 0.5 + 0.5 * sin(_anim_t)
		var ink := Color(0.03, 0.04, 0.06, 0.92)
		for t: Dictionary in threats:
			var p: Vector2 = t["pos"]
			var ang: float = float(t["angle"])
			var unb: bool = bool(t.get("unblockable", false))
			var urg: float = clampf(float(t.get("urgency", 0.5)), 0.15, 1.0)
			var fwd := Vector2(cos(ang), sin(ang))
			var right := Vector2(-fwd.y, fwd.x)
			var sc: float = (1.28 if unb else 1.0) * lerpf(0.88, 1.15, urg)
			var tip := p + fwd * (14.0 * sc)
			var b1 := p - fwd * (9.0 * sc) + right * (10.0 * sc)
			var b2 := p - fwd * (9.0 * sc) - right * (10.0 * sc)
			var notch := p - fwd * (3.5 * sc)

			var col: Color = Color(1.0, 0.24, 0.16, lerpf(0.78, 1.0, pulse)) if unb else Color(0.98, 0.38, 0.26, lerpf(0.62, 0.95, urg))
			if unb:
				draw_arc(p, 16.0 + pulse * 4.5, 0.0, TAU, 20, Color(1.0, 0.22, 0.14, 0.72 * (1.0 - pulse * 0.4)), 2.2, true)
			var poly := PackedVector2Array([tip, b1, notch, b2])
			var poly_close := PackedVector2Array([tip, b1, notch, b2, tip])
			draw_colored_polygon(poly, col)
			draw_polyline(poly_close, ink, 2.2, true)
			if unb:
				var w_pos := p - fwd * (19.0 * sc) + Vector2(-6.0, 5.0)
				draw_string(font, w_pos + Vector2(1.0, 1.0), "危", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
				draw_string(font, w_pos, "危", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UISumieArt.GOLD_BRIGHT)




