class_name ShrineMeshKit
extends RefCounted

## Reusable procedural high-craft Japanese Sumi-e architectural & nature mesh kit.
## Designed to be shared across Crescent Moon Shrine and future multi-map themes.

## Creates a chamfered/beveled stone pillar box matching exact outer (w, h, d) collision footprint.
static func create_beveled_box(size: Vector3, bevel: float = 0.08) -> ArrayMesh:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var b: float = minf(bevel, minf(hx, hz) * 0.35)
	# Octagonal chamfered profile on XZ plane (8 corners) extruded from -hy to +hy
	var ring: Array[Vector2] = [
		Vector2(-hx + b, -hz),
		Vector2(hx - b, -hz),
		Vector2(hx, -hz + b),
		Vector2(hx, hz - b),
		Vector2(hx - b, hz),
		Vector2(-hx + b, hz),
		Vector2(-hx, hz - b),
		Vector2(-hx, -hz + b),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Perimeter UV length
	var perim: float = 0.0
	var seg_lens: Array[float] = []
	for i in range(ring.size()):
		var l: float = ring[i].distance_to(ring[(i + 1) % ring.size()])
		seg_lens.append(l)
		perim += l

	var u_acc: float = 0.0
	for i in range(ring.size()):
		var p0: Vector2 = ring[i]
		var p1: Vector2 = ring[(i + 1) % ring.size()]
		var u0: float = u_acc / maxf(perim, 0.01) * 4.0
		u_acc += seg_lens[i]
		var u1: float = u_acc / maxf(perim, 0.01) * 4.0
		var v_scale: float = size.y * 0.55

		var b0 := Vector3(p0.x, -hy, p0.y)
		var b1 := Vector3(p1.x, -hy, p1.y)
		var t0 := Vector3(p0.x, hy, p0.y)
		var t1 := Vector3(p1.x, hy, p1.y)
		var n2: Vector2 = Vector2(p1.y - p0.y, -(p1.x - p0.x)).normalized()
		var n3 := Vector3(n2.x, 0.0, n2.y)

		st.set_normal(n3)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(b0)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(b1)
		st.set_uv(Vector2(u1, v_scale)); st.add_vertex(t1)

		st.set_normal(n3)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(b0)
		st.set_uv(Vector2(u1, v_scale)); st.add_vertex(t1)
		st.set_uv(Vector2(u0, v_scale)); st.add_vertex(t0)

	# Top & bottom caps
	var top_c := Vector3(0.0, hy, 0.0)
	var bot_c := Vector3(0.0, -hy, 0.0)
	for i in range(ring.size()):
		var p0: Vector2 = ring[i]
		var p1: Vector2 = ring[(i + 1) % ring.size()]
		var uv0 := Vector2(p0.x / maxf(size.x, 0.01) + 0.5, p0.y / maxf(size.z, 0.01) + 0.5)
		var uv1 := Vector2(p1.x / maxf(size.x, 0.01) + 0.5, p1.y / maxf(size.z, 0.01) + 0.5)

		# Top (+Y)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(top_c)
		st.set_uv(uv0); st.add_vertex(Vector3(p0.x, hy, p0.y))
		st.set_uv(uv1); st.add_vertex(Vector3(p1.x, hy, p1.y))

		# Bottom (-Y)
		st.set_normal(Vector3.DOWN)
		st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(bot_c)
		st.set_uv(uv1); st.add_vertex(Vector3(p1.x, -hy, p1.y))
		st.set_uv(uv0); st.add_vertex(Vector3(p0.x, -hy, p0.y))

	st.generate_tangents()
	return st.commit()

## Creates a genuine curved Japanese gable/hip tiled roof (concavely swept eaves + upturned corners!).
## Width along X, depth along Z, base at y=0, ridge at y=height.
static func create_curved_roof(
	width: float,
	depth: float,
	height: float,
	ridge_width_ratio: float = 0.72,
	eave_curve: float = 0.28,
	corner_lift: float = 0.14
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cols: int = 8
	var rows: int = 5
	var hw: float = width * 0.5
	var hd: float = depth * 0.5
	var r_hw: float = hw * clampf(ridge_width_ratio, 0.05, 1.0)

	# Helper evaluating a point on either the +Z (front) or -Z (back) curved roof slope
	for side_z: float in [-1.0, 1.0]:
		for r in range(rows):
			var v0: float = float(r) / float(rows)
			var v1: float = float(r + 1) / float(rows)
			for c in range(cols):
				var u0: float = float(c) / float(cols)
				var u1: float = float(c + 1) / float(cols)
				var p00 := _eval_roof_pt(u0, v0, side_z, hw, r_hw, hd, height, eave_curve, corner_lift)
				var p10 := _eval_roof_pt(u1, v0, side_z, hw, r_hw, hd, height, eave_curve, corner_lift)
				var p11 := _eval_roof_pt(u1, v1, side_z, hw, r_hw, hd, height, eave_curve, corner_lift)
				var p01 := _eval_roof_pt(u0, v1, side_z, hw, r_hw, hd, height, eave_curve, corner_lift)

				var uv_x: float = maxf(1.0, width * 0.55)
				var uv_y: float = maxf(1.0, depth * 0.45)
				var uv00 := Vector2(u0 * uv_x, v0 * uv_y)
				var uv10 := Vector2(u1 * uv_x, v0 * uv_y)
				var uv11 := Vector2(u1 * uv_x, v1 * uv_y)
				var uv01 := Vector2(u0 * uv_x, v1 * uv_y)

				if side_z > 0.0:
					_add_quad(st, p00, p01, p11, p10, uv00, uv01, uv11, uv10)
				else:
					_add_quad(st, p00, p10, p11, p01, uv00, uv10, uv11, uv01)

	# Side hip slopes (+X and -X)
	for side_x: float in [-1.0, 1.0]:
		var ridge_end := Vector3(side_x * r_hw, height, 0.0)
		for r in range(rows):
			var v0: float = float(r) / float(rows)
			var v1: float = float(r + 1) / float(rows)
			var u_end: float = 1.0 if side_x > 0.0 else 0.0
			var f0 := _eval_roof_pt(u_end, v0, 1.0, hw, r_hw, hd, height, eave_curve, corner_lift)
			var f1 := _eval_roof_pt(u_end, v1, 1.0, hw, r_hw, hd, height, eave_curve, corner_lift)
			var b0 := _eval_roof_pt(u_end, v0, -1.0, hw, r_hw, hd, height, eave_curve, corner_lift)
			var b1 := _eval_roof_pt(u_end, v1, -1.0, hw, r_hw, hd, height, eave_curve, corner_lift)
			if r == 0:
				# Keep top triangle watertight at ridge
				f0 = ridge_end
				b0 = ridge_end
			if side_x > 0.0:
				_add_quad(st, b0, f0, f1, b1, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))
			else:
				_add_quad(st, f0, b0, b1, f1, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))

	# Under-eave flat soffit closure so no hollow gap is ever visible
	var c_fl := _eval_roof_pt(0.0, 1.0, 1.0, hw, r_hw, hd, height, eave_curve, corner_lift)
	var c_fr := _eval_roof_pt(1.0, 1.0, 1.0, hw, r_hw, hd, height, eave_curve, corner_lift)
	var c_br := _eval_roof_pt(1.0, 1.0, -1.0, hw, r_hw, hd, height, eave_curve, corner_lift)
	var c_bl := _eval_roof_pt(0.0, 1.0, -1.0, hw, r_hw, hd, height, eave_curve, corner_lift)
	_add_quad(st, c_fl, c_bl, c_br, c_fr, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))

	st.generate_normals()
	st.generate_tangents()
	return st.commit()

static func _eval_roof_pt(
	u: float, v: float, side_z: float,
	hw: float, r_hw: float, hd: float, height: float,
	eave_curve: float, corner_lift: float
) -> Vector3:
	# u in [0,1] across X; v=0 is ridge, v=1 is outer eave edge
	var x_norm: float = (u - 0.5) * 2.0 # -1..1
	var half_x_at_v: float = lerpf(r_hw, hw, v)
	var x: float = x_norm * half_x_at_v
	var z: float = side_z * hd * v
	# Concave Japanese sori curve down from ridge + elegant corner upturn
	var y_linear: float = height * (1.0 - v)
	var sag: float = -eave_curve * height * sin(v * PI)
	var corner_t: float = pow(absf(x_norm), 2.2) * pow(v, 1.8)
	var y: float = y_linear + sag + corner_lift * corner_t
	return Vector3(x, y, z)

## Creates a curved Myojin-style upturned Torii top lintel (Kasagi).
static func create_torii_kasagi(width: float, height: float, depth: float, upturn: float = 0.42) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 16
	var hw: float = width * 0.5
	var hd: float = depth * 0.5

	for i in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var x0: float = lerpf(-hw, hw, t0)
		var x1: float = lerpf(-hw, hw, t1)
		var n0: float = absf(x0 / hw)
		var n1: float = absf(x1 / hw)
		var y0_bot: float = upturn * pow(n0, 2.6)
		var y1_bot: float = upturn * pow(n1, 2.6)
		var h0: float = height * (1.0 + 0.30 * pow(n0, 2.0))
		var h1: float = height * (1.0 + 0.30 * pow(n1, 2.0))
		var top_d0: float = hd * (1.18 + 0.14 * n0)
		var top_d1: float = hd * (1.18 + 0.14 * n1)

		var fl0 := Vector3(x0, y0_bot, hd); var fr0 := Vector3(x1, y1_bot, hd)
		var tl0 := Vector3(x0, y0_bot + h0, top_d0); var tr0 := Vector3(x1, y1_bot + h1, top_d1)
		var bl0 := Vector3(x0, y0_bot, -hd); var br0 := Vector3(x1, y1_bot, -hd)
		var tbl0 := Vector3(x0, y0_bot + h0, -top_d0); var tbr0 := Vector3(x1, y1_bot + h1, -top_d1)

		# Top
		_add_quad(st, tbl0, tl0, tr0, tbr0, Vector2(t0, 0), Vector2(t0, 1), Vector2(t1, 1), Vector2(t1, 0))
		# Front (+Z)
		_add_quad(st, tl0, fl0, fr0, tr0, Vector2(t0, 0), Vector2(t0, 1), Vector2(t1, 1), Vector2(t1, 0))
		# Back (-Z)
		_add_quad(st, br0, bl0, tbl0, tbr0, Vector2(t1, 1), Vector2(t0, 1), Vector2(t0, 0), Vector2(t1, 0))
		# Bottom
		_add_quad(st, fl0, bl0, br0, fr0, Vector2(t0, 0), Vector2(t0, 1), Vector2(t1, 1), Vector2(t1, 0))

		if i == 0:
			_add_quad(st, bl0, fl0, tl0, tbl0, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
		if i == segs - 1:
			_add_quad(st, fr0, br0, tbr0, tr0, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))

	st.generate_normals()
	return st.commit()

## Creates a traditional hexagonal stone lantern (Toro) pagoda cap with upturned tips.
static func create_hex_lantern_cap(radius: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = 6
	var rings: Array[Dictionary] = [
		{"r": radius * 1.05, "y": 0.06},
		{"r": radius * 0.72, "y": height * 0.25},
		{"r": radius * 0.34, "y": height * 0.68},
		{"r": 0.04, "y": height},
	]
	for ri in range(rings.size() - 1):
		var r0: float = float(rings[ri]["r"])
		var y0: float = float(rings[ri]["y"])
		var r1: float = float(rings[ri + 1]["r"])
		var y1: float = float(rings[ri + 1]["y"])
		for s in range(sides):
			var a0: float = float(s) / float(sides) * TAU
			var a1: float = float(s + 1) / float(sides) * TAU
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			_add_quad(st, p01, p00, p10, p11, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
	st.generate_normals()
	return st.commit()

## Creates a faceted stylized Japanese garden rock for outer Karesansui perimeter scenery.
static func create_garden_rock(rx: float, ry: float, rz: float, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 4
	var segs: int = 8
	var pts: Array[Array] = []
	for r in range(rings + 1):
		var row: Array[Vector3] = []
		var phi: float = (float(r) / float(rings)) * PI * 0.78
		var y_base: float = cos(phi) * ry * 0.65 + ry * 0.28
		var rad_s: float = sin(phi)
		for s in range(segs):
			var th: float = (float(s) / float(segs)) * TAU
			var jitter: float = rng.randf_range(0.76, 1.24) if (r > 0 and r < rings) else 1.0
			var px: float = cos(th) * rx * rad_s * jitter
			var pz: float = sin(th) * rz * rad_s * jitter
			var py: float = maxf(0.0, y_base * rng.randf_range(0.85, 1.15))
			row.append(Vector3(px, py, pz))
		pts.append(row)

	for r in range(rings):
		for s in range(segs):
			var sn: int = (s + 1) % segs
			var p00: Vector3 = pts[r][s]
			var p10: Vector3 = pts[r][sn]
			var p11: Vector3 = pts[r + 1][sn]
			var p01: Vector3 = pts[r + 1][s]
			_add_quad(st, p00, p01, p11, p10, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
	st.generate_normals()
	return st.commit()

## Creates a curved organic wooden tree branch segment (tapered multi-ring bent tube).
static func create_bent_branch(
	base_r: float,
	tip_r: float,
	height: float,
	bend_offset: Vector2,
	segs: int = 6,
	sides: int = 8
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_verts: Array[Array] = []
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var curve: float = t * t
		var center := Vector3(bend_offset.x * curve, height * t, bend_offset.y * curve)
		var rad: float = lerpf(base_r, tip_r, t)
		var row: Array[Vector3] = []
		for s in range(sides):
			var a: float = float(s) / float(sides) * TAU
			row.append(center + Vector3(cos(a) * rad, 0.0, sin(a) * rad))
		ring_verts.append(row)

	for i in range(segs):
		for s in range(sides):
			var sn: int = (s + 1) % sides
			var p00: Vector3 = ring_verts[i][s]
			var p10: Vector3 = ring_verts[i][sn]
			var p11: Vector3 = ring_verts[i + 1][sn]
			var p01: Vector3 = ring_verts[i + 1][s]
			_add_quad(st, p01, p00, p10, p11, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
	st.generate_normals()
	return st.commit()

## Creates a lush stylized Japanese Red Maple tree using organic curved limbs + crossed alpha-cut foliage cards!
static func build_stylized_maple_tree(
	trunk_mat: Material,
	foliage_dark_mat: Material,
	foliage_mid_mat: Material,
	foliage_bright_mat: Material,
	leaf_decal_mat: Material,
	seed_val: int,
	scale_factor: float = 1.0
) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var root := Node3D.new()
	root.scale = Vector3.ONE * scale_factor

	# Main gnarled trunk leaning naturally
	var bend := Vector2(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.45, 0.45))
	var trunk := MeshInstance3D.new()
	trunk.mesh = create_bent_branch(0.34, 0.16, 3.1, bend, 6, 8)
	trunk.material_override = trunk_mat
	root.add_child(trunk)

	# 3 major spreading limbs radiating outward
	var limb_tips: Array[Vector3] = []
	for li in range(3):
		var a: float = (float(li) / 3.0) * TAU + rng.randf_range(-0.35, 0.35)
		var lb := Vector2(cos(a), sin(a)) * rng.randf_range(1.1, 1.55)
		var limb := MeshInstance3D.new()
		limb.position = Vector3(bend.x * 0.72, 2.35, bend.y * 0.72)
		limb.mesh = create_bent_branch(0.15, 0.05, 1.45, lb, 4, 6)
		limb.material_override = trunk_mat
		root.add_child(limb)
		limb_tips.append(limb.position + Vector3(lb.x, 1.45, lb.y))
	# Central crown apex
	limb_tips.append(Vector3(bend.x, 3.65, bend.y))

	# Crossed angled foliage cards around each branch tip (reads lush & organic from 55-deg top-down!)
	var quad_big := QuadMesh.new(); quad_big.size = Vector2(2.65, 2.35)
	var quad_med := QuadMesh.new(); quad_med.size = Vector2(2.15, 1.95)
	var quad_top := QuadMesh.new(); quad_top.size = Vector2(1.75, 1.60)

	for ti in range(limb_tips.size()):
		var tip: Vector3 = limb_tips[ti]
		var is_apex: bool = (ti == limb_tips.size() - 1)
		var cards_per_tip: int = 7 if is_apex else 6
		for ci in range(cards_per_tip):
			var card := MeshInstance3D.new()
			var layer_t: float = float(ci) / float(cards_per_tip)
			card.mesh = quad_top if layer_t > 0.65 else (quad_med if layer_t > 0.30 else quad_big)
			var off_a: float = float(ci) * 1.18 + rng.randf_range(-0.3, 0.3)
			var off_r: float = rng.randf_range(0.15, 0.85) if not is_apex else rng.randf_range(0.1, 0.65)
			card.position = tip + Vector3(
				cos(off_a) * off_r,
				lerpf(-0.38, 0.68, layer_t),
				sin(off_a) * off_r
			)
			# Tilt cards gently around horizontal-to-angled dome so 55-deg top-down camera sees lush volume
			card.rotation_degrees = Vector3(
				rng.randf_range(-78.0, -42.0),
				rng.randf_range(0.0, 360.0),
				rng.randf_range(-18.0, 18.0)
			)
			if layer_t < 0.33:
				card.material_override = foliage_dark_mat
			elif layer_t < 0.72:
				card.material_override = foliage_mid_mat
			else:
				card.material_override = foliage_bright_mat
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(card)

	# Scattered fallen maple leaf cluster decals around base of tree on outer ground
	if leaf_decal_mat != null:
		var leaf_q := PlaneMesh.new()
		leaf_q.size = Vector2(0.42, 0.42)
		for _dl in range(10):
			var la: float = rng.randf_range(0.0, TAU)
			var lr: float = rng.randf_range(0.75, 2.55)
			var dl := MeshInstance3D.new()
			dl.mesh = leaf_q
			dl.position = Vector3(cos(la) * lr, 0.02, sin(la) * lr)
			dl.rotation.y = rng.randf_range(0.0, TAU)
			var sc: float = rng.randf_range(0.75, 1.35)
			dl.scale = Vector3(sc, 1.0, sc)
			dl.material_override = leaf_decal_mat
			dl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(dl)

	return root

## Creates a dense stylized Japanese bamboo clump with segmented emerald culms & swaying leaf cards.
static func build_bamboo_clump(
	stalk_mat: Material,
	node_mat: Material,
	foliage_dark_mat: Material,
	foliage_bright_mat: Material,
	seed_val: int,
	scale_factor: float = 1.0
) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var root := Node3D.new()
	root.scale = Vector3.ONE * scale_factor

	var stalk_count: int = 6
	var leaf_quad := QuadMesh.new()
	leaf_quad.size = Vector2(2.15, 1.85)

	for i in range(stalk_count):
		var a: float = (float(i) / float(stalk_count)) * TAU + rng.randf_range(-0.35, 0.35)
		var r_off: float = rng.randf_range(0.18, 0.92)
		var base_pos := Vector3(cos(a) * r_off, 0.0, sin(a) * r_off)
		var h: float = rng.randf_range(4.4, 6.2)
		var lean := Vector2(cos(a), sin(a)) * rng.randf_range(0.25, 0.85)

		var stalk := MeshInstance3D.new()
		stalk.mesh = create_bent_branch(0.105, 0.062, h, lean, 6, 7)
		stalk.position = base_pos
		stalk.material_override = stalk_mat
		root.add_child(stalk)

		# Bamboo culm rings (nodes) along stalk height
		for seg_i in range(1, 5):
			var t: float = float(seg_i) / 5.0
			var ring_pos := base_pos + Vector3(lean.x * t * t, h * t, lean.y * t * t)
			var nr := MeshInstance3D.new()
			var nm := CylinderMesh.new()
			var r_at: float = lerpf(0.118, 0.072, t)
			nm.top_radius = r_at
			nm.bottom_radius = r_at
			nm.height = 0.055
			nm.radial_segments = 7
			nr.mesh = nm
			nr.position = ring_pos
			nr.material_override = node_mat
			root.add_child(nr)

		# Swaying bamboo leaf clusters near upper canopy
		var tip := base_pos + Vector3(lean.x, h - 0.55, lean.y)
		for ci in range(3):
			var card := MeshInstance3D.new()
			card.mesh = leaf_quad
			var ca: float = a + float(ci) * 2.05 + rng.randf_range(-0.3, 0.3)
			card.position = tip + Vector3(cos(ca) * 0.45, float(ci) * 0.32 - 0.25, sin(ca) * 0.45)
			card.rotation_degrees = Vector3(
				rng.randf_range(-74.0, -40.0),
				rng.randf_range(0.0, 360.0),
				rng.randf_range(-16.0, 16.0)
			)
			card.material_override = foliage_bright_mat if ci == 2 else foliage_dark_mat
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(card)

	return root

## Builds floating lotus pads, pale blossoms, and a glowing water lantern inside a lotus pond.
static func build_lotus_pond_decor(
	pond_size: Vector2,
	pad_mat: Material,
	blossom_mat: Material,
	lantern_glow_mat: Material,
	timber_mat: Material,
	seed_val: int
) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var root := Node3D.new()
	var hx: float = pond_size.x * 0.5 - 0.55
	var hz: float = pond_size.y * 0.5 - 0.55

	# Floating lotus lily pads
	for _i in range(7):
		var pad := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		var pr: float = rng.randf_range(0.24, 0.44)
		pm.top_radius = pr
		pm.bottom_radius = pr
		pm.height = 0.025
		pm.radial_segments = 10
		pad.mesh = pm
		pad.position = Vector3(rng.randf_range(-hx, hx), 0.042, rng.randf_range(-hz, hz))
		pad.material_override = pad_mat
		pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pad)

	# 2 delicate lotus blossoms
	for _b in range(2):
		var bx: float = rng.randf_range(-hx * 0.75, hx * 0.75)
		var bz: float = rng.randf_range(-hz * 0.75, hz * 0.75)
		var flower := Node3D.new()
		flower.position = Vector3(bx, 0.055, bz)
		root.add_child(flower)
		for p_i in range(5):
			var pa: float = float(p_i) / 5.0 * TAU
			var petal := MeshInstance3D.new()
			var pet_m := PrismMesh.new()
			pet_m.size = Vector3(0.14, 0.16, 0.06)
			petal.mesh = pet_m
			petal.position = Vector3(cos(pa) * 0.09, 0.04, sin(pa) * 0.09)
			petal.rotation_degrees = Vector3(32.0, -rad_to_deg(pa) + 90.0, 0.0)
			petal.material_override = blossom_mat
			petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flower.add_child(petal)

	# Floating warm paper water lantern (Toro Nagashi) gently offsetting center
	var lx: float = rng.randf_range(-hx * 0.35, hx * 0.35)
	var lz: float = rng.randf_range(-hz * 0.35, hz * 0.35)
	var lan := Node3D.new()
	lan.position = Vector3(lx, 0.04, lz)
	lan.rotation.y = rng.randf_range(0.0, TAU)
	root.add_child(lan)

	var raft := MeshInstance3D.new()
	raft.mesh = create_beveled_box(Vector3(0.50, 0.05, 0.50), 0.05)
	raft.material_override = timber_mat
	lan.add_child(raft)

	var shade := MeshInstance3D.new()
	var shm := BoxMesh.new(); shm.size = Vector3(0.32, 0.34, 0.32)
	shade.mesh = shm
	shade.position = Vector3(0.0, 0.19, 0.0)
	shade.material_override = lantern_glow_mat
	lan.add_child(shade)

	var cap := MeshInstance3D.new()
	cap.mesh = create_beveled_box(Vector3(0.38, 0.04, 0.38), 0.04)
	cap.position = Vector3(0.0, 0.37, 0.0)
	cap.material_override = timber_mat
	lan.add_child(cap)

	return root

## Creates a gnarled winter Japanese black pine (Kuro-matsu) with organic jagged evergreen boughs & irregular snow drifts.
static func build_snow_pine_tree(
	trunk_mat: Material,
	needle_mat: Material,
	snow_cap_mat: Material,
	seed_val: int,
	scale_factor: float = 1.0
) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var root := Node3D.new()
	root.scale = Vector3.ONE * scale_factor

	var bend := Vector2(rng.randf_range(-0.65, 0.65), rng.randf_range(-0.55, 0.55))
	var trunk := MeshInstance3D.new()
	trunk.mesh = create_bent_branch(0.36, 0.14, 3.3, bend, 6, 8)
	trunk.material_override = trunk_mat
	root.add_child(trunk)

	# 4 organic pine bough clusters built from faceted sculpted rocks/foliage tufts (never smooth discs!)
	var boughs: Array[Dictionary] = [
		{"off": Vector3(bend.x * 0.45 + 1.25, 2.00, bend.y * 0.45 - 0.55), "sx": 1.35, "sy": 0.65, "sz": 1.10, "s": 11},
		{"off": Vector3(bend.x * 0.65 - 1.20, 2.48, bend.y * 0.65 + 0.65), "sx": 1.28, "sy": 0.62, "sz": 1.08, "s": 23},
		{"off": Vector3(bend.x * 0.85 + 0.35, 3.02, bend.y * 0.85 + 0.92), "sx": 1.15, "sy": 0.58, "sz": 1.02, "s": 37},
		{"off": Vector3(bend.x, 3.55, bend.y), "sx": 1.02, "sy": 0.55, "sz": 0.96, "s": 53},
	]
	for idx in range(boughs.size()):
		var td: Dictionary = boughs[idx]
		var pos: Vector3 = td["off"]
		var sx: float = float(td["sx"])
		var sy: float = float(td["sy"])
		var sz: float = float(td["sz"])
		var bs: int = seed_val + int(td["s"])

		var limb_base := Vector3(bend.x * 0.55, pos.y - 0.58, bend.y * 0.55)
		var diff := pos - limb_base
		var limb := MeshInstance3D.new()
		limb.position = limb_base
		limb.mesh = create_bent_branch(0.11, 0.05, maxf(0.35, diff.y), Vector2(diff.x, diff.z), 4, 6)
		limb.material_override = trunk_mat
		root.add_child(limb)

		# Layered irregular pine-needle bough puffs (3 overlapping faceted clusters per bough)
		for sub in range(3):
			var sa: float = float(sub) * 2.1 + float(idx) * 0.7
			var sr: float = 0.28 if sub > 0 else 0.0
			var sub_pos := pos + Vector3(cos(sa) * sr, float(sub) * 0.06, sin(sa) * sr)
			var puff := MeshInstance3D.new()
			puff.mesh = create_garden_rock(sx * (0.78 if sub > 0 else 0.95), sy * 0.95, sz * (0.78 if sub > 0 else 0.95), bs + sub * 7)
			puff.position = sub_pos
			puff.rotation.y = rng.randf_range(0.0, TAU)
			puff.material_override = needle_mat
			root.add_child(puff)

		# Irregular sculpted snow drift dusting only the upper-center ridge of the pine bough (dark needles stay visible around rim!)
		var snow := MeshInstance3D.new()
		snow.mesh = create_garden_rock(sx * 0.62, sy * 0.50, sz * 0.58, bs + 99)
		snow.position = pos + Vector3(rng.randf_range(-0.12, 0.12), sy * 0.42, rng.randf_range(-0.12, 0.12))
		snow.rotation.y = rng.randf_range(0.0, TAU)
		snow.material_override = snow_cap_mat
		root.add_child(snow)

	return root

## Creates a traditional Japanese cast-iron fire brazier (Kagaribi) with glowing embers.
static func build_iron_brazier(iron_mat: Material, ember_mat: Material) -> Node3D:
	var root := Node3D.new()

	# Tripod iron legs
	for i in range(3):
		var a: float = float(i) / 3.0 * TAU
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.055; lm.bottom_radius = 0.075; lm.height = 1.45; lm.radial_segments = 6
		leg.mesh = lm
		leg.position = Vector3(cos(a) * 0.34, 0.70, sin(a) * 0.34)
		leg.rotation_degrees = Vector3(sin(a) * 14.0, 0.0, -cos(a) * 14.0)
		leg.material_override = iron_mat
		root.add_child(leg)

	# Iron fire basket bowl
	var bowl := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.62; bm.bottom_radius = 0.34; bm.height = 0.46; bm.radial_segments = 8
	bowl.mesh = bm
	bowl.position = Vector3(0.0, 1.48, 0.0)
	bowl.material_override = iron_mat
	root.add_child(bowl)

	# Glowing ember heap
	var ember := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.46; em.height = 0.42; em.radial_segments = 10; em.rings = 6
	ember.mesh = em
	ember.position = Vector3(0.0, 1.66, 0.0)
	ember.material_override = ember_mat
	root.add_child(ember)

	return root

## Creates a traditional Japanese indoor paper-shaded floor lamp (Andon) for Shoji Manor.
static func build_andon_lamp(wood_mat: Material, paper_glow_mat: Material) -> Node3D:
	var root := Node3D.new()
	var base := MeshInstance3D.new()
	base.mesh = create_beveled_box(Vector3(0.56, 0.10, 0.56), 0.04)
	base.position = Vector3(0.0, 0.05, 0.0)
	base.material_override = wood_mat
	root.add_child(base)

	var shade := MeshInstance3D.new()
	var sm := BoxMesh.new(); sm.size = Vector3(0.38, 0.82, 0.38)
	shade.mesh = sm
	shade.position = Vector3(0.0, 0.58, 0.0)
	shade.material_override = paper_glow_mat
	root.add_child(shade)

	# 4 slender dark wood corner uprights + top cap
	for sx: float in [-0.20, 0.20]:
		for sz: float in [-0.20, 0.20]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new(); pm.size = Vector3(0.045, 1.02, 0.045)
			post.mesh = pm
			post.position = Vector3(sx, 0.56, sz)
			post.material_override = wood_mat
			root.add_child(post)
	var top := MeshInstance3D.new()
	top.mesh = create_beveled_box(Vector3(0.50, 0.06, 0.50), 0.03)
	top.position = Vector3(0.0, 1.06, 0.0)
	top.material_override = wood_mat
	root.add_child(top)
	return root

## Creates a sculpted translucent glacial ice crystal monolith for Frozen Lake.
static func build_ice_crystal_monolith(size: Vector2, height: float, ice_mat: Material, trim_mat: Material) -> Node3D:
	var root := Node3D.new()
	var main_c := MeshInstance3D.new()
	main_c.mesh = create_beveled_box(Vector3(size.x, height, size.y), minf(size.x, size.y) * 0.28)
	main_c.material_override = ice_mat
	root.add_child(main_c)

	# Faceted crystalline spire crown
	var crown := MeshInstance3D.new()
	crown.mesh = create_hex_lantern_cap(maxf(size.x, size.y) * 0.56, 0.85)
	crown.position = Vector3(0.0, height * 0.5 - 0.02, 0.0)
	crown.material_override = ice_mat
	root.add_child(crown)

	# Glowing frost-mirror reflector band at projectile travel plane y=1.0m
	var band := MeshInstance3D.new()
	band.mesh = create_beveled_box(Vector3(size.x + 0.05, 0.14, size.y + 0.05), minf(size.x, size.y) * 0.28)
	band.position = Vector3(0.0, 1.0 - height * 0.5, 0.0)
	band.material_override = trim_mat
	root.add_child(band)
	return root

## Creates a weathered clan war-banner (Sashimono/Nobori) whose cloth pivots into canyon wind!
static func build_canyon_banner(pole_mat: Material, cloth_mat: Material, gold_mat: Material) -> Dictionary:
	var root := Node3D.new()
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.055; pm.bottom_radius = 0.075; pm.height = 3.8; pm.radial_segments = 8
	pole.mesh = pm
	pole.position = Vector3(0.0, 1.9, 0.0)
	pole.material_override = pole_mat
	root.add_child(pole)

	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.11; sm.height = 0.22
	orb.mesh = sm
	orb.position = Vector3(0.0, 3.85, 0.0)
	orb.material_override = gold_mat
	root.add_child(orb)

	# Pivoting pennant arm & cloth (rotated dynamically by ArenaBuilder to show real-time wind direction!)
	var pivot := Node3D.new()
	pivot.name = "WindPivot"
	pivot.position = Vector3(0.0, 3.45, 0.0)
	root.add_child(pivot)

	var crossbar := MeshInstance3D.new()
	var cbm := BoxMesh.new(); cbm.size = Vector3(0.06, 0.06, 1.15)
	crossbar.mesh = cbm
	crossbar.position = Vector3(0.0, 0.0, 0.56)
	crossbar.material_override = pole_mat
	pivot.add_child(crossbar)

	var cloth := MeshInstance3D.new()
	var clm := BoxMesh.new(); clm.size = Vector3(0.05, 2.05, 1.05)
	cloth.mesh = clm
	cloth.position = Vector3(0.0, -1.05, 0.55)
	cloth.material_override = cloth_mat
	pivot.add_child(cloth)

	return {"root": root, "pivot": pivot}

static func _add_quad(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2
) -> void:
	st.set_uv(uva); st.add_vertex(a)
	st.set_uv(uvb); st.add_vertex(b)
	st.set_uv(uvc); st.add_vertex(c)
	st.set_uv(uva); st.add_vertex(a)
	st.set_uv(uvc); st.add_vertex(c)
	st.set_uv(uvd); st.add_vertex(d)
