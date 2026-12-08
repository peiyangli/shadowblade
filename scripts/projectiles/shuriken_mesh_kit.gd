class_name ShurikenMeshKit
extends RefCounted

## High-craft sculpted 3D weapon builder for all 11 shuriken/kunai weapons in Shadow Blade.
## Used consistently by airborne projectiles, grounded pickups, and ninja back/hip weapon props!
## Uses dual-material forged dark steel + luminous tempered accent blade edge + kinetic spin rings.

static var _mesh_cache: Dictionary = {}
static var _shared_steel_mat: StandardMaterial3D = null
static var _shared_gold_mat: StandardMaterial3D = null
static var _blade_mat_cache: Dictionary = {}
static var _spin_blur_mat_cache: Dictionary = {}

static func _get_steel_mat() -> StandardMaterial3D:
	if _shared_steel_mat == null:
		_shared_steel_mat = StandardMaterial3D.new()
		_shared_steel_mat.albedo_color = Color(0.16, 0.19, 0.24, 1.0)
		_shared_steel_mat.roughness = 0.26
		_shared_steel_mat.metallic = 0.88
	return _shared_steel_mat

static func _get_gold_mat() -> StandardMaterial3D:
	if _shared_gold_mat == null:
		_shared_gold_mat = StandardMaterial3D.new()
		_shared_gold_mat.albedo_color = Color(0.90, 0.76, 0.42, 1.0)
		_shared_gold_mat.emission_enabled = true
		_shared_gold_mat.emission = Color(0.86, 0.70, 0.34)
		_shared_gold_mat.emission_energy_multiplier = 0.65
		_shared_gold_mat.roughness = 0.25
		_shared_gold_mat.metallic = 0.82
	return _shared_gold_mat

static func _get_blade_mat(edge_col: Color, is_parried: bool) -> StandardMaterial3D:
	var key: int = (edge_col.to_rgba32() << 1) | (1 if is_parried else 0)
	var cached: StandardMaterial3D = _blade_mat_cache.get(key, null)
	if cached != null:
		return cached
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = edge_col
	blade_mat.emission_enabled = true
	blade_mat.emission = edge_col
	blade_mat.emission_energy_multiplier = 2.6 if is_parried else 1.85
	blade_mat.roughness = 0.18
	blade_mat.metallic = 0.72
	_blade_mat_cache[key] = blade_mat
	return blade_mat

static func _get_spin_blur_mat(col: Color, alpha: float) -> StandardMaterial3D:
	var c_alpha := Color(col.r, col.g, col.b, alpha)
	var key: int = c_alpha.to_rgba32()
	var cached: StandardMaterial3D = _spin_blur_mat_cache.get(key, null)
	if cached != null:
		return cached
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c_alpha
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.65
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_spin_blur_mat_cache[key] = mat
	return mat

static func _get_cached_prim_mesh(key: StringName, builder: Callable) -> Mesh:
	var m: Mesh = _mesh_cache.get(key, null)
	if m == null:
		m = builder.call()
		_mesh_cache[key] = m
	return m

## Builds the complete sculpted 3D model under a returned Node3D for any of the 11 weapon IDs.
## `add_spin_blur`: adds a translucent luminous motion-blur halo for spinning projectiles in flight.
static func build_weapon_node(
	weapon_id: StringName,
	accent_col: Color,
	is_parried: bool = false,
	add_spin_blur: bool = true,
	scale_mult: float = 1.0
) -> Node3D:
	var root := Node3D.new()
	root.scale = Vector3.ONE * scale_mult

	var edge_col: Color = Color(1.0, 0.92, 0.44, 1.0) if is_parried else accent_col

	var steel_mat: StandardMaterial3D = _get_steel_mat()
	var blade_mat: StandardMaterial3D = _get_blade_mat(edge_col, is_parried)
	var gold_mat: StandardMaterial3D = _get_gold_mat()

	var spinner := Node3D.new()
	spinner.name = "Spinner"
	root.add_child(spinner)

	match weapon_id:
		&"straight":
			# Forged diamond-ridge Kunai: beveled blade + luminous edge + cord-wrapped grip + pommel ring
			var blade := _inst_cached(&"kunai_blade", _create_kunai_blade_mesh, blade_mat)
			root.add_child(blade)
			var spine := _inst_cached(&"kunai_spine", _create_kunai_spine_mesh, steel_mat)
			root.add_child(spine)
			var grip := MeshInstance3D.new()
			grip.mesh = _get_cached_prim_mesh(&"kunai_grip_cyl", func() -> Mesh:
				var gm := CylinderMesh.new(); gm.top_radius = 0.022; gm.bottom_radius = 0.022; gm.height = 0.16; gm.radial_segments = 8
				return gm
			)
			grip.position = Vector3(0.0, 0.0, -0.16); grip.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			grip.material_override = steel_mat
			root.add_child(grip)
			var ring := MeshInstance3D.new()
			ring.mesh = _get_cached_prim_mesh(&"kunai_pommel_ring", func() -> Mesh:
				var rm := TorusMesh.new(); rm.inner_radius = 0.028; rm.outer_radius = 0.046; rm.rings = 14; rm.ring_segments = 6
				return rm
			)
			ring.position = Vector3(0.0, 0.0, -0.27); ring.scale = Vector3(1.0, 0.45, 1.0)
			ring.material_override = gold_mat
			root.add_child(ring)

		&"wire":
			# Elongated barbed Wire Kunai with twin side hooks & gleaming silver tether ring
			var blade := _inst_cached(&"wire_blade", _create_wire_kunai_mesh, blade_mat)
			root.add_child(blade)
			var spine := _inst_cached(&"kunai_spine", _create_kunai_spine_mesh, steel_mat)
			spine.scale = Vector3(0.95, 1.0, 1.15)
			root.add_child(spine)
			var ring := MeshInstance3D.new()
			ring.mesh = _get_cached_prim_mesh(&"wire_tether_ring", func() -> Mesh:
				var rm := TorusMesh.new(); rm.inner_radius = 0.036; rm.outer_radius = 0.056; rm.rings = 16; rm.ring_segments = 6
				return rm
			)
			ring.position = Vector3(0.0, 0.0, -0.26); ring.scale = Vector3(1.0, 0.5, 1.0)
			ring.material_override = blade_mat
			root.add_child(ring)

		&"smoke":
			# Ink-Smoke Bomb Kunai: faceted obsidian ink-bomb belly + sharp kunai tip + glowing talisman band
			var tip := _inst_cached(&"kunai_blade", _create_kunai_blade_mesh, blade_mat)
			tip.position = Vector3(0.0, 0.0, 0.10); tip.scale = Vector3(0.85, 0.85, 0.72)
			root.add_child(tip)
			var bomb := MeshInstance3D.new()
			bomb.mesh = _get_cached_prim_mesh(&"smoke_bomb_sph", func() -> Mesh:
				var sm := SphereMesh.new(); sm.radius = 0.095; sm.height = 0.22; sm.radial_segments = 12; sm.rings = 8
				return sm
			)
			bomb.rotation_degrees = Vector3(90.0, 0.0, 0.0); bomb.position = Vector3(0.0, 0.0, -0.06)
			bomb.material_override = steel_mat
			root.add_child(bomb)
			var band := MeshInstance3D.new()
			band.mesh = _get_cached_prim_mesh(&"smoke_band_tor", func() -> Mesh:
				var bm := TorusMesh.new(); bm.inner_radius = 0.088; bm.outer_radius = 0.112; bm.rings = 16; bm.ring_segments = 6
				return bm
			)
			band.rotation_degrees = Vector3(90.0, 0.0, 0.0); band.position = Vector3(0.0, 0.0, -0.06)
			band.material_override = blade_mat
			root.add_child(band)

		&"curve":
			# Sculpted asymmetric Crescent Moon Sickle Blade (outer glowing moon edge + dark steel inner spine)
			var cres := _inst_cached(&"crescent_outer", _create_crescent_blade_mesh, blade_mat)
			spinner.add_child(cres)
			var inner_arc := _inst_cached(&"crescent_inner", _create_crescent_spine_mesh, steel_mat)
			spinner.add_child(inner_arc)
			if add_spin_blur:
				spinner.add_child(_create_spin_blur_ring(0.21, 0.27, edge_col, 0.34))

		&"pincer":
			# Razor Twin-Hook Crescent Fang (sharper twin-tip claw blade)
			for rot_y: float in [0.0, 180.0]:
				var fang := _inst_cached(&"pincer_fang", _create_pincer_fang_mesh, blade_mat)
				fang.rotation_degrees.y = rot_y
				spinner.add_child(fang)
			var hub := _create_hub_ring(0.045, 0.082, steel_mat)
			spinner.add_child(hub)
			if add_spin_blur:
				spinner.add_child(_create_spin_blur_ring(0.19, 0.25, edge_col, 0.36))

		&"boomerang":
			# Large Twin-Wing Battle Scythe Boomerang (dark forged wings + blazing outer crescent blades)
			for rot_y: float in [0.0, 180.0]:
				var wing := _inst_cached(&"boom_wing", _create_boomerang_wing_mesh, blade_mat)
				wing.rotation_degrees.y = rot_y
				spinner.add_child(wing)
				var wing_core := _inst_cached(&"boom_core", _create_boomerang_core_mesh, steel_mat)
				wing_core.rotation_degrees.y = rot_y
				spinner.add_child(wing_core)
			spinner.add_child(_create_hub_ring(0.055, 0.095, gold_mat))
			if add_spin_blur:
				spinner.add_child(_create_spin_blur_ring(0.26, 0.34, edge_col, 0.32))

		&"spread":
			# Crisp 3-Point Tri-Star Razor Shuriken
			for bi in range(3):
				var b := _inst_cached(&"shuriken_point", _create_shuriken_point_mesh, blade_mat)
				b.rotation_degrees.y = float(bi) * 120.0
				b.scale = Vector3(0.85, 1.0, 0.85)
				spinner.add_child(b)
			spinner.add_child(_create_hub_ring(0.032, 0.068, steel_mat))
			if add_spin_blur:
				spinner.add_child(_create_spin_blur_ring(0.15, 0.20, edge_col, 0.30))

		&"ricochet":
			# Sculpted 4-Point Swept Pinwheel Mirror Shuriken with hollow golden ring core!
			for bi in range(4):
				var b := _inst_cached(&"ricochet_blade", _create_swept_pinwheel_point, blade_mat)
				b.rotation_degrees.y = float(bi) * 90.0
				spinner.add_child(b)
			spinner.add_child(_create_hub_ring(0.048, 0.092, steel_mat))
			spinner.add_child(_create_hub_ring(0.038, 0.056, gold_mat))
			if add_spin_blur:
				spinner.add_child(_create_spin_blur_ring(0.20, 0.26, edge_col, 0.34))

		&"split":
			# 4-Petal Floating Prism Cross Shuriken (visibly primed to split apart around amethyst core!)
			for bi in range(4):
				var petal := _inst_cached(&"split_petal", _create_split_petal_mesh, blade_mat)
				petal.rotation_degrees.y = float(bi) * 90.0
				spinner.add_child(petal)
			var core_orb := MeshInstance3D.new()
			core_orb.mesh = _get_cached_prim_mesh(&"split_core_orb", func() -> Mesh:
				var om := SphereMesh.new(); om.radius = 0.068; om.height = 0.11; om.radial_segments = 10; om.rings = 6
				return om
			)
			core_orb.material_override = gold_mat if is_parried else blade_mat
			spinner.add_child(core_orb)
			spinner.add_child(_create_hub_ring(0.08, 0.11, steel_mat))
			if add_spin_blur:
				spinner.add_child(_create_spin_blur_ring(0.22, 0.28, edge_col, 0.36))

		&"heavy":
			# Grand 4-Curved-Scythe Fuma Shuriken (dark iron hub + dual-tone forged scythes + blazing wind halo!)
			spinner.add_child(_create_hub_ring(0.085, 0.165, steel_mat))
			spinner.add_child(_create_hub_ring(0.068, 0.092, gold_mat))
			for bi in range(4):
				var sc_edge := _inst_cached(&"fuma_scythe", _create_fuma_scythe_mesh, blade_mat)
				sc_edge.rotation_degrees.y = float(bi) * 90.0
				spinner.add_child(sc_edge)
				var sc_back := _inst_cached(&"fuma_back", _create_fuma_back_mesh, steel_mat)
				sc_back.rotation_degrees.y = float(bi) * 90.0
				spinner.add_child(sc_back)
			if add_spin_blur:
				spinner.add_child(_create_spin_blur_ring(0.35, 0.42, edge_col, 0.46))

		&"delay":
			# 8-Pointed Astral Star Wheel with golden celestial outer ring & pulsing core
			for bi in range(8):
				var ray := _inst_cached(&"shuriken_point", _create_shuriken_point_mesh, blade_mat if (bi % 2 == 0) else gold_mat)
				ray.rotation_degrees.y = float(bi) * 45.0
				var sc: float = 0.96 if (bi % 2 == 0) else 0.70
				ray.scale = Vector3(sc, 1.0, sc)
				spinner.add_child(ray)
			spinner.add_child(_create_hub_ring(0.11, 0.145, steel_mat))
			if add_spin_blur:
				spinner.add_child(_create_spin_blur_ring(0.22, 0.27, edge_col, 0.40))

		&"meteor":
			# Heavy Tri-Wing Meteor Tremor Blade: faceted obsidian spike core + 3 sweeping ember fins + gilded collar ring
			var spike := MeshInstance3D.new()
			spike.mesh = _get_cached_prim_mesh(&"meteor_spike_cyl", func() -> Mesh:
				var spm := CylinderMesh.new()
				spm.top_radius = 0.014; spm.bottom_radius = 0.105; spm.height = 0.36; spm.radial_segments = 6
				return spm
			)
			spike.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			spike.position = Vector3(0.0, 0.0, 0.04)
			spike.material_override = steel_mat
			root.add_child(spike)
			var tail_cap := MeshInstance3D.new()
			tail_cap.mesh = _get_cached_prim_mesh(&"meteor_tail_cyl", func() -> Mesh:
				var tcm := CylinderMesh.new()
				tcm.top_radius = 0.105; tcm.bottom_radius = 0.036; tcm.height = 0.16; tcm.radial_segments = 6
				return tcm
			)
			tail_cap.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			tail_cap.position = Vector3(0.0, 0.0, -0.20)
			tail_cap.material_override = gold_mat
			root.add_child(tail_cap)
			for bi in range(3):
				var wing := _inst_cached(&"meteor_wing", _create_meteor_wing_mesh, blade_mat)
				wing.rotation_degrees.y = float(bi) * 120.0
				spinner.add_child(wing)
			spinner.add_child(_create_hub_ring(0.088, 0.128, gold_mat))
			if add_spin_blur:
				spinner.add_child(_create_spin_blur_ring(0.22, 0.30, edge_col, 0.44))

		_:
			for bi in range(4):
				var b := _inst_cached(&"shuriken_point", _create_shuriken_point_mesh, blade_mat)
				b.rotation_degrees.y = float(bi) * 90.0
				spinner.add_child(b)
			spinner.add_child(_create_hub_ring(0.045, 0.085, steel_mat))

	_set_cast_shadow_off(root)
	return root

static func _set_cast_shadow_off(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_set_cast_shadow_off(c)

static func _inst_cached(key: StringName, builder: Callable, mat: Material) -> MeshInstance3D:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = builder.call()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh_cache[key]
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _create_hub_ring(inner_r: float, outer_r: float, mat: Material) -> MeshInstance3D:
	var key := StringName("hub_%d_%d" % [int(round(inner_r * 1000.0)), int(round(outer_r * 1000.0))])
	var mi := MeshInstance3D.new()
	mi.mesh = _get_cached_prim_mesh(key, func() -> Mesh:
		var tm := TorusMesh.new()
		tm.inner_radius = inner_r
		tm.outer_radius = outer_r
		tm.rings = 18
		tm.ring_segments = 6
		return tm
	)
	mi.scale = Vector3(1.0, 0.34, 1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _create_spin_blur_ring(inner_r: float, outer_r: float, col: Color, alpha: float) -> MeshInstance3D:
	var key := StringName("blur_%d_%d" % [int(round(inner_r * 1000.0)), int(round(outer_r * 1000.0))])
	var mi := MeshInstance3D.new()
	mi.mesh = _get_cached_prim_mesh(key, func() -> Mesh:
		var tm := TorusMesh.new()
		tm.inner_radius = inner_r
		tm.outer_radius = outer_r
		tm.rings = 24
		tm.ring_segments = 6
		return tm
	)
	mi.scale = Vector3(1.0, 0.12, 1.0)
	mi.material_override = _get_spin_blur_mat(col, alpha)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# --- Sculpted 2D-to-3D Diamond/Bevel Blade Helpers ---

static func _extrude_diamond_polygon(pts: Array[Vector2], center: Vector2, half_y: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top_c := Vector3(center.x, half_y, center.y)
	var bot_c := Vector3(center.x, -half_y, center.y)
	for i in range(pts.size()):
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % pts.size()]
		var v0 := Vector3(p0.x, 0.0, p0.y)
		var v1 := Vector3(p1.x, 0.0, p1.y)
		st.add_vertex(top_c); st.add_vertex(v0); st.add_vertex(v1)
		st.add_vertex(bot_c); st.add_vertex(v1); st.add_vertex(v0)
	st.generate_normals()
	return st.commit()

static func _create_kunai_blade_mesh() -> ArrayMesh:
	var pts: Array[Vector2] = [
		Vector2(0.0, 0.28),
		Vector2(0.088, 0.04),
		Vector2(0.028, -0.09),
		Vector2(-0.028, -0.09),
		Vector2(-0.088, 0.04),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.0, 0.05), 0.032)

static func _create_kunai_spine_mesh() -> ArrayMesh:
	var pts: Array[Vector2] = [
		Vector2(0.0, 0.20),
		Vector2(0.045, 0.04),
		Vector2(0.022, -0.08),
		Vector2(-0.022, -0.08),
		Vector2(-0.045, 0.04),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.0, 0.04), 0.040)

static func _create_wire_kunai_mesh() -> ArrayMesh:
	var pts: Array[Vector2] = [
		Vector2(0.0, 0.34),
		Vector2(0.078, 0.09),
		Vector2(0.115, -0.03),
		Vector2(0.040, -0.05),
		Vector2(0.025, -0.15),
		Vector2(-0.025, -0.15),
		Vector2(-0.040, -0.05),
		Vector2(-0.115, -0.03),
		Vector2(-0.078, 0.09),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.0, 0.06), 0.030)

static func _create_shuriken_point_mesh() -> ArrayMesh:
	# Single tapered diamond blade extending along +X from hub to 0.25m
	var pts: Array[Vector2] = [
		Vector2(0.04, -0.046),
		Vector2(0.14, -0.042),
		Vector2(0.25, 0.0),
		Vector2(0.14, 0.042),
		Vector2(0.04, 0.046),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.12, 0.0), 0.026)

static func _create_swept_pinwheel_point() -> ArrayMesh:
	# Swept curved shuriken blade with sharp beveled hook edge
	var pts: Array[Vector2] = [
		Vector2(0.06, -0.042),
		Vector2(0.17, -0.052),
		Vector2(0.265, 0.055),
		Vector2(0.16, 0.042),
		Vector2(0.07, 0.035),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.14, 0.008), 0.028)

static func _create_split_petal_mesh() -> ArrayMesh:
	# Detached prism blade floating slightly outside core (signifies split potential!)
	var pts: Array[Vector2] = [
		Vector2(0.105, -0.042),
		Vector2(0.20, -0.058),
		Vector2(0.28, 0.0),
		Vector2(0.20, 0.058),
		Vector2(0.105, 0.042),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.18, 0.0), 0.028)

static func _create_crescent_blade_mesh() -> ArrayMesh:
	# Swept razor crescent moon sickle
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 16
	for i in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var a0: float = lerpf(-2.15, 2.15, t0)
		var a1: float = lerpf(-2.15, 2.15, t1)
		var r_out: float = 0.24
		var w0: float = 0.095 * sin(t0 * PI) + 0.006
		var w1: float = 0.095 * sin(t1 * PI) + 0.006
		var o0 := Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out)
		var o1 := Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out)
		var i0 := Vector3(cos(a0) * (r_out - w0), 0.0, sin(a0) * (r_out - w0))
		var i1 := Vector3(cos(a1) * (r_out - w1), 0.0, sin(a1) * (r_out - w1))
		var m0 := (o0 + i0) * 0.5 + Vector3(0.0, 0.028, 0.0)
		var m1 := (o1 + i1) * 0.5 + Vector3(0.0, 0.028, 0.0)
		var b0 := (o0 + i0) * 0.5 - Vector3(0.0, 0.028, 0.0)
		var b1 := (o1 + i1) * 0.5 - Vector3(0.0, 0.028, 0.0)
		# Top bevel facets
		st.add_vertex(o0); st.add_vertex(m0); st.add_vertex(m1)
		st.add_vertex(o0); st.add_vertex(m1); st.add_vertex(o1)
		st.add_vertex(m0); st.add_vertex(i0); st.add_vertex(i1)
		st.add_vertex(m0); st.add_vertex(i1); st.add_vertex(m1)
		# Bottom bevel facets
		st.add_vertex(o0); st.add_vertex(b1); st.add_vertex(b0)
		st.add_vertex(o0); st.add_vertex(o1); st.add_vertex(b1)
		st.add_vertex(b0); st.add_vertex(i1); st.add_vertex(i0)
		st.add_vertex(b0); st.add_vertex(b1); st.add_vertex(i1)
	st.generate_normals()
	return st.commit()

static func _create_crescent_spine_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 12
	for i in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var a0: float = lerpf(-1.65, 1.65, t0)
		var a1: float = lerpf(-1.65, 1.65, t1)
		var r_out: float = 0.195
		var r_in: float = 0.145
		var o0 := Vector3(cos(a0) * r_out, 0.022, sin(a0) * r_out)
		var o1 := Vector3(cos(a1) * r_out, 0.022, sin(a1) * r_out)
		var i0 := Vector3(cos(a0) * r_in, 0.022, sin(a0) * r_in)
		var i1 := Vector3(cos(a1) * r_in, 0.022, sin(a1) * r_in)
		st.add_vertex(o0); st.add_vertex(i0); st.add_vertex(i1)
		st.add_vertex(o0); st.add_vertex(i1); st.add_vertex(o1)
	st.generate_normals()
	return st.commit()

static func _create_pincer_fang_mesh() -> ArrayMesh:
	var pts: Array[Vector2] = [
		Vector2(0.06, -0.03),
		Vector2(0.18, -0.05),
		Vector2(0.24, 0.07),
		Vector2(0.16, 0.15),
		Vector2(0.15, 0.05),
		Vector2(0.06, 0.03),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.14, 0.03), 0.026)

static func _create_boomerang_wing_mesh() -> ArrayMesh:
	var pts: Array[Vector2] = [
		Vector2(0.06, -0.055),
		Vector2(0.21, -0.068),
		Vector2(0.34, 0.038),
		Vector2(0.32, 0.115),
		Vector2(0.18, 0.045),
		Vector2(0.06, 0.048),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.19, 0.015), 0.028)

static func _create_boomerang_core_mesh() -> ArrayMesh:
	var pts: Array[Vector2] = [
		Vector2(0.07, -0.028),
		Vector2(0.18, -0.032),
		Vector2(0.26, 0.028),
		Vector2(0.16, 0.028),
		Vector2(0.07, 0.024),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.15, 0.005), 0.036)

static func _create_fuma_scythe_mesh() -> ArrayMesh:
	var pts: Array[Vector2] = [
		Vector2(0.12, -0.050),
		Vector2(0.26, -0.062),
		Vector2(0.38, 0.038),
		Vector2(0.45, 0.185),
		Vector2(0.30, 0.105),
		Vector2(0.14, 0.045),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.25, 0.03), 0.032)

static func _create_fuma_back_mesh() -> ArrayMesh:
	var pts: Array[Vector2] = [
		Vector2(0.13, -0.025),
		Vector2(0.24, -0.025),
		Vector2(0.33, 0.042),
		Vector2(0.24, 0.055),
		Vector2(0.14, 0.028),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.22, 0.018), 0.040)

static func _create_meteor_wing_mesh() -> ArrayMesh:
	var pts: Array[Vector2] = [
		Vector2(0.085, -0.048),
		Vector2(0.20, -0.070),
		Vector2(0.31, 0.015),
		Vector2(0.24, 0.115),
		Vector2(0.12, 0.062),
	]
	return _extrude_diamond_polygon(pts, Vector2(0.18, 0.012), 0.036)
