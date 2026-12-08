class_name AdventureMinimap
extends Control

## Procedural sumi-e 2D Minimap (top-right radar) & Full Scroll Map (M key).
## Displays regions, NPCs, alive enemies, collectibles, puzzle targets, Jizo checkpoints,
## and supports clicking any activated Jizo checkpoint on the full scroll map to fast-travel.

signal fast_travel_requested(checkpoint_id: StringName)

var is_full_scroll: bool = false
var radar_world_radius: float = 34.0
var snapshot: Dictionary = {}
var _cp_hit_rects: Array[Dictionary] = [] # [{ "id": StringName, "pos": Vector2, "radius": float }]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if is_full_scroll else Control.MOUSE_FILTER_IGNORE

func set_snapshot(p_snap: Dictionary) -> void:
	snapshot = p_snap
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not is_full_scroll or not visible:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mpos: Vector2 = (event as InputEventMouseButton).position
		for item: Dictionary in _cp_hit_rects:
			var cpos: Vector2 = item["pos"] as Vector2
			var rad: float = float(item["radius"])
			if mpos.distance_to(cpos) <= rad + 8.0:
				fast_travel_requested.emit(item["id"] as StringName)
				accept_event()
				return

func _draw() -> void:
	_cp_hit_rects.clear()
	var sz: Vector2 = size
	if sz.x < 16.0 or sz.y < 16.0:
		return

	# Dark ink parchment backdrop & gilded border
	var bg_col: Color = Color(0.07, 0.07, 0.08, 0.92 if is_full_scroll else 0.80)
	var border_col: Color = Color(0.78, 0.64, 0.34, 0.90 if is_full_scroll else 0.72)
	draw_rect(Rect2(Vector2.ZERO, sz), bg_col, true)
	draw_rect(Rect2(Vector2(1.0, 1.0), sz - Vector2(2.0, 2.0)), border_col, false, 2.0)

	if snapshot.is_empty():
		return

	var pad: float = 28.0 if is_full_scroll else 8.0
	var inner := Rect2(Vector2(pad, pad + (22.0 if is_full_scroll else 0.0)), sz - Vector2(pad * 2.0, pad * 2.0 + (40.0 if is_full_scroll else 0.0)))
	var hs: Vector2 = snapshot.get("half_size", Vector2(80.0, 80.0)) as Vector2
	var p_pos: Vector2 = snapshot.get("player_pos", Vector2.ZERO) as Vector2
	var p_face: Vector2 = snapshot.get("player_face", Vector2(0.0, -1.0)) as Vector2

	var font: Font = ThemeDB.fallback_font
	if is_full_scroll and font != null:
		var hdr: String = "❖ %s  ·  全图卷轴  [点击已参拜地藏石龛可快速传送 · M 关闭]" % String(snapshot.get("map_name", "秘境"))
		draw_string(font, Vector2(18.0, 26.0), hdr, HORIZONTAL_ALIGNMENT_LEFT, sz.x - 36.0, 14, Color(0.96, 0.84, 0.48, 1.0))

	# Coordinate mapper: world (x, z) -> canvas pixel
	var to_px := func(wpos: Vector2) -> Vector2:
		if is_full_scroll:
			var nx: float = clampf((wpos.x + hs.x) / maxf(1.0, hs.x * 2.0), 0.0, 1.0)
			var ny: float = clampf((wpos.y + hs.y) / maxf(1.0, hs.y * 2.0), 0.0, 1.0)
			return Vector2(inner.position.x + nx * inner.size.x, inner.position.y + ny * inner.size.y)
		var rel: Vector2 = (wpos - p_pos) / maxf(1.0, radar_world_radius)
		var cx: float = inner.position.x + inner.size.x * 0.5
		var cy: float = inner.position.y + inner.size.y * 0.5
		return Vector2(cx + rel.x * inner.size.x * 0.5, cy + rel.y * inner.size.y * 0.5)

	# Regions (soft tinted rectangles + region name on full scroll)
	for reg_v: Variant in snapshot.get("regions", []):
		if not (reg_v is Dictionary):
			continue
		var reg: Dictionary = reg_v as Dictionary
		var rc: Vector2 = reg.get("center", Vector2.ZERO) as Vector2
		var rsz: Vector2 = reg.get("size", Vector2(16.0, 16.0)) as Vector2
		var p0: Vector2 = to_px.call(rc - rsz * 0.5)
		var p1: Vector2 = to_px.call(rc + rsz * 0.5)
		var rrect := Rect2(p0, p1 - p0).intersection(inner)
		if rrect.size.x > 2.0 and rrect.size.y > 2.0:
			draw_rect(rrect, Color(0.30, 0.36, 0.42, 0.22), true)
			draw_rect(rrect, Color(0.55, 0.65, 0.72, 0.40), false, 1.0)
			if is_full_scroll and font != null:
				draw_string(font, rrect.position + Vector2(6.0, 16.0), String(reg.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, rrect.size.x - 8.0, 11, Color(0.84, 0.88, 0.92, 0.86))

	# Terrain & architecture layout silhouettes (waters, buildings, solid walls)
	var layout: Dictionary = snapshot.get("layout", {}) as Dictionary
	for wv: Variant in layout.get("waters", []):
		if not (wv is Dictionary):
			continue
		var wd: Dictionary = wv as Dictionary
		var wc: Vector2 = wd.get("center", Vector2.ZERO) as Vector2
		var wsz: Vector2 = wd.get("size", Vector2(4.0, 4.0)) as Vector2
		var wr := Rect2(to_px.call(wc - wsz * 0.5), to_px.call(wc + wsz * 0.5) - to_px.call(wc - wsz * 0.5)).intersection(inner)
		if wr.size.x > 1.5 and wr.size.y > 1.5:
			draw_rect(wr, Color(0.10, 0.28, 0.36, 0.65), true)
	for bv: Variant in layout.get("buildings", []):
		if not (bv is Dictionary):
			continue
		var bd: Dictionary = bv as Dictionary
		var bc: Vector2 = bd.get("center", Vector2.ZERO) as Vector2
		var bsz: Vector2 = bd.get("size", Vector2(4.0, 4.0)) as Vector2
		var br := Rect2(to_px.call(bc - bsz * 0.5), to_px.call(bc + bsz * 0.5) - to_px.call(bc - bsz * 0.5)).intersection(inner)
		if br.size.x > 1.5 and br.size.y > 1.5:
			draw_rect(br, Color(0.32, 0.25, 0.20, 0.72), true)
			draw_rect(br, Color(0.56, 0.44, 0.30, 0.75), false, 1.0)
	for sv: Variant in layout.get("solids", []):
		if not (sv is Dictionary):
			continue
		var sd: Dictionary = sv as Dictionary
		var sc: Vector2 = sd.get("center", Vector2.ZERO) as Vector2
		var ssz: Vector2 = sd.get("size", Vector2(2.0, 2.0)) as Vector2
		var sr := Rect2(to_px.call(sc - ssz * 0.5), to_px.call(sc + ssz * 0.5) - to_px.call(sc - ssz * 0.5)).intersection(inner)
		if sr.size.x > 1.0 and sr.size.y > 1.0:
			draw_rect(sr, Color(0.46, 0.48, 0.52, 0.68), true)

	# Collectibles (emerald diamonds)
	for cv: Variant in snapshot.get("collectibles", []):
		var cp: Vector2 = to_px.call((cv as Dictionary).get("pos", Vector2.ZERO))
		if inner.has_point(cp):
			draw_circle(cp, 3.2 if not is_full_scroll else 4.2, Color(0.42, 0.94, 0.58, 0.95))

	# Puzzle targets (amber squares)
	for tv: Variant in snapshot.get("puzzle_targets", []):
		var td: Dictionary = tv as Dictionary
		var tp: Vector2 = to_px.call(td.get("pos", Vector2.ZERO))
		if inner.has_point(tp):
			var tcol: Color = Color(0.98, 0.88, 0.38, 1.0) if bool(td.get("activated", false)) else Color(0.94, 0.48, 0.20, 0.95)
			draw_rect(Rect2(tp - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), tcol, true)

	# NPCs (jade dots + golden ! / ? quest badges)
	for nv: Variant in snapshot.get("npcs", []):
		var nd: Dictionary = nv as Dictionary
		var np: Vector2 = to_px.call(nd.get("pos", Vector2.ZERO))
		if inner.has_point(np):
			var mk: StringName = StringName(String(nd.get("marker", "none")))
			var r_npc: float = 4.0 if not is_full_scroll else 5.2
			var ncol: Color = Color(1.0, 0.88, 0.34, 1.0) if mk != &"none" else Color(0.32, 0.88, 0.72, 1.0)
			draw_circle(np, r_npc, ncol)
			if mk != &"none" and font != null:
				var glyph_m: String = "?" if mk == &"turn_in" else "!"
				draw_arc(np, r_npc + 2.5, 0.0, TAU, 16, ncol, 1.5)
				draw_string(font, np + Vector2(-3.0, -r_npc - 3.0), glyph_m, HORIZONTAL_ALIGNMENT_LEFT, 16.0, 11, ncol)

	# Alive Enemies (crimson dots)
	for ev: Variant in snapshot.get("enemies", []):
		var ed: Dictionary = ev as Dictionary
		var ep: Vector2 = to_px.call(ed.get("pos", Vector2.ZERO))
		if inner.has_point(ep):
			var ecol: Color = Color(0.98, 0.24, 0.20, 1.0) if bool(ed.get("aggroed", false)) else Color(0.86, 0.36, 0.30, 0.90)
			draw_circle(ep, 3.6 if not is_full_scroll else 4.5, ecol)

	# Quest Objects (golden diamonds)
	for qov: Variant in snapshot.get("quest_objects", []):
		var qod: Dictionary = qov as Dictionary
		var qop: Vector2 = to_px.call(qod.get("pos", Vector2.ZERO))
		if inner.has_point(qop):
			var dr: float = 4.2 if not is_full_scroll else 5.5
			draw_colored_polygon(PackedVector2Array([
				qop + Vector2(0.0, -dr), qop + Vector2(dr, 0.0), qop + Vector2(0.0, dr), qop + Vector2(-dr, 0.0)
			]), Color(0.98, 0.84, 0.36, 1.0))

	# Checkpoints (golden rings, clickable on full scroll if activated)
	for cpv: Variant in snapshot.get("checkpoints", []):
		var cpd: Dictionary = cpv as Dictionary
		var cpp: Vector2 = to_px.call(cpd.get("pos", Vector2.ZERO))
		if inner.has_point(cpp):
			var act_cp: bool = bool(cpd.get("activated", false))
			var r_cp: float = 5.5 if not is_full_scroll else 8.0
			var ccol: Color = Color(1.0, 0.86, 0.34, 1.0) if act_cp else Color(0.62, 0.58, 0.48, 0.85)
			draw_arc(cpp, r_cp, 0.0, TAU, 20, ccol, 2.0)
			if act_cp:
				draw_circle(cpp, r_cp * 0.45, ccol)
			if is_full_scroll:
				_cp_hit_rects.append({"id": cpd.get("id", &""), "pos": cpp, "radius": r_cp})
				if font != null:
					var tag_s: String = "%s%s" % [String(cpd.get("name", "地藏")), " [传送]" if act_cp else " (未参拜)"]
					draw_string(font, cpp + Vector2(10.0, 4.0), tag_s, HORIZONTAL_ALIGNMENT_LEFT, 160.0, 11, ccol)

	# Active quest guidance ring (or edge pointer on radar if out of range)
	var qg: Dictionary = snapshot.get("quest_guide", {}) as Dictionary
	if not qg.is_empty():
		var qpos_w: Vector2 = qg.get("pos", Vector2.ZERO) as Vector2
		var qpx: Vector2 = to_px.call(qpos_w)
		var gcol: Color = Color(1.0, 0.88, 0.34, 0.96)
		if inner.has_point(qpx):
			draw_arc(qpx, 9.0 if not is_full_scroll else 12.0, 0.0, TAU, 24, gcol, 2.0)
			if is_full_scroll and font != null:
				draw_string(font, qpx + Vector2(12.0, 4.0), "★ %s" % String(qg.get("label", "任务目标")), HORIZONTAL_ALIGNMENT_LEFT, 180.0, 11, gcol)
		elif not is_full_scroll:
			var ic: Vector2 = inner.get_center()
			var dir_g: Vector2 = (qpx - ic).normalized()
			var edge_pt := Vector2(
				clampf(ic.x + dir_g.x * (inner.size.x * 0.45), inner.position.x + 6.0, inner.end.x - 6.0),
				clampf(ic.y + dir_g.y * (inner.size.y * 0.45), inner.position.y + 6.0, inner.end.y - 6.0)
			)
			var side_g := Vector2(-dir_g.y, dir_g.x)
			draw_colored_polygon(PackedVector2Array([
				edge_pt + dir_g * 6.0, edge_pt - dir_g * 4.0 + side_g * 4.0, edge_pt - dir_g * 4.0 - side_g * 4.0
			]), gcol)

	# Player chevron
	var pp: Vector2 = to_px.call(p_pos)
	var fwd: Vector2 = p_face.normalized() if p_face.length_squared() > 0.001 else Vector2(0.0, -1.0)
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var tip: Vector2 = pp + fwd * 8.0
	var bl: Vector2 = pp - fwd * 5.0 + side * 4.5
	var br: Vector2 = pp - fwd * 5.0 - side * 4.5
	draw_colored_polygon(PackedVector2Array([tip, bl, br]), Color(0.98, 0.96, 0.88, 1.0))

	if not is_full_scroll and font != null:
		var reg_lbl: String = String(snapshot.get("current_region", ""))
		if reg_lbl.is_empty():
			reg_lbl = String(snapshot.get("map_name", ""))
		draw_string(font, Vector2(8.0, sz.y - 6.0), "%s  [M]" % reg_lbl, HORIZONTAL_ALIGNMENT_LEFT, sz.x - 16.0, 11, Color(0.90, 0.84, 0.66, 0.92))
	elif is_full_scroll and font != null:
		draw_string(font, Vector2(18.0, sz.y - 12.0), "图例：白箭=主角  青点=NPC  红点=敌人  绿点=采集物  金菱=任务物  橙块=铜锣靶  金环=地藏", HORIZONTAL_ALIGNMENT_LEFT, sz.x - 36.0, 11, Color(0.76, 0.74, 0.68, 0.92))
