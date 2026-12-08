class_name NinjaMeshKit
extends RefCounted

## High-craft procedural 3D character mesh sculptor for Shadow Blade's 20-character roster.
## Builds anatomically contoured heads/limbs/tabi boots, 6 distinct body builds, layered samurai armor,
## kimono/kariginu/monk/straw-mino garments, 20 bespoke headgears/masks, and 14 signature back props.
## Includes lightweight mesh caching so spawning all 20 characters stays instantaneous and zero-bloat.

static var _mesh_cache: Dictionary = {}
static var _bone_batch_cache: Dictionary = {} # "skin_id|bone_name" -> { "mesh": ArrayMesh, "mat_keys": Array[String] }

static func clear_cache() -> void:
	_mesh_cache.clear()
	_bone_batch_cache.clear()

static func get_cached_bone_batch(cache_key: String) -> Dictionary:
	return _bone_batch_cache.get(cache_key, {})

static func has_cached_bone_batch(cache_key: String) -> bool:
	return _bone_batch_cache.has(cache_key)

## Merges all static MeshInstance3D descendants of `bone` (skipping `exclude_nodes` and their subtrees)
## into a single multi-surface ArrayMesh grouped by material key, dramatically cutting draw calls & nodes!
## Optionally stores the geometry + material-key slot list into `_bone_batch_cache[cache_key]`.
static func bake_bone_static_meshes(
	bone: Node3D,
	mats: Dictionary,
	mat_to_key: Dictionary,
	exclude_nodes: Array,
	cache_key: String = "",
	cast_shadow_mode: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	if bone == null:
		return null
	var groups: Dictionary = {} # mat_key (String) -> Array[Dictionary{ "mesh": Mesh, "xform": Transform3D }]
	var mat_order: Array[String] = []
	var to_remove: Array[Node] = []

	for ch in bone.get_children():
		if ch in exclude_nodes:
			continue
		if _subtree_contains_excluded(ch, exclude_nodes):
			continue
		_collect_static_meshes_rec(ch, Transform3D.IDENTITY, mat_to_key, groups, mat_order)
		to_remove.append(ch)

	if mat_order.is_empty():
		return null

	var merged := ArrayMesh.new()
	var final_keys: Array[String] = []
	for mkey: String in mat_order:
		var entries: Array = groups[mkey]
		if entries.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var added_verts: int = 0
		for e: Dictionary in entries:
			added_verts += _append_mesh_to_st(st, e["mesh"] as Mesh, e["xform"] as Transform3D)
		if added_verts > 0:
			st.generate_tangents()
			st.commit(merged)
			final_keys.append(mkey)

	for rem_n: Node in to_remove:
		bone.remove_child(rem_n)
		rem_n.free()

	if final_keys.is_empty():
		return null

	if not cache_key.is_empty():
		_bone_batch_cache[cache_key] = {"mesh": merged, "mat_keys": final_keys}

	var mi := MeshInstance3D.new()
	mi.name = "BatchedMesh"
	mi.mesh = merged
	mi.cast_shadow = cast_shadow_mode
	for si in range(final_keys.size()):
		var k: String = final_keys[si]
		if mats.has(k):
			mi.set_surface_override_material(si, mats[k] as Material)
	bone.add_child(mi)
	return mi

static func apply_batched_bone_mesh(
	bone: Node3D,
	batch_entry: Dictionary,
	mats: Dictionary,
	cast_shadow_mode: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	if bone == null or batch_entry.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.name = "BatchedMesh"
	mi.mesh = batch_entry["mesh"] as ArrayMesh
	mi.cast_shadow = cast_shadow_mode
	var mkeys: Array = batch_entry["mat_keys"]
	for i in range(mkeys.size()):
		var k: String = String(mkeys[i])
		if mats.has(k):
			mi.set_surface_override_material(i, mats[k] as Material)
	bone.add_child(mi)
	return mi

static func _subtree_contains_excluded(n: Node, exclude_nodes: Array) -> bool:
	if n in exclude_nodes:
		return true
	for c in n.get_children():
		if _subtree_contains_excluded(c, exclude_nodes):
			return true
	return false

static func _collect_static_meshes_rec(
	n: Node,
	parent_xform: Transform3D,
	mat_to_key: Dictionary,
	groups: Dictionary,
	mat_order: Array[String]
) -> void:
	var cur_xform: Transform3D = parent_xform
	if n is Node3D:
		cur_xform = parent_xform * (n as Node3D).transform
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null:
			var mat: Material = mi.material_override
			if mat == null and mi.mesh.get_surface_count() > 0:
				mat = mi.get_active_material(0)
			var mkey: String = String(mat_to_key.get(mat, "cloth_dark"))
			if not groups.has(mkey):
				groups[mkey] = []
				mat_order.append(mkey)
			(groups[mkey] as Array).append({"mesh": mi.mesh, "xform": cur_xform})
	for c in n.get_children():
		_collect_static_meshes_rec(c, cur_xform, mat_to_key, groups, mat_order)

static func _append_mesh_to_st(st: SurfaceTool, mesh: Mesh, xform: Transform3D) -> int:
	if mesh == null or mesh.get_surface_count() <= 0:
		return 0
	var det: float = xform.basis.determinant()
	var flip_winding: bool = det < 0.0
	var norm_basis: Basis = xform.basis.inverse().transposed()
	var total_added: int = 0
	var scount: int = mesh.get_surface_count()
	for s_i in range(scount):
		var arrays: Array = mesh.surface_get_arrays(s_i)
		if arrays.is_empty():
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var norms_v: Variant = arrays[Mesh.ARRAY_NORMAL]
		var norms: PackedVector3Array = norms_v if norms_v is PackedVector3Array else PackedVector3Array()
		var uvs_v: Variant = arrays[Mesh.ARRAY_TEX_UV]
		var uvs: PackedVector2Array = uvs_v if uvs_v is PackedVector2Array else PackedVector2Array()
		var idxs_v: Variant = arrays[Mesh.ARRAY_INDEX]
		var idxs: PackedInt32Array = idxs_v if idxs_v is PackedInt32Array else PackedInt32Array()
		var has_n: bool = norms.size() == verts.size()
		var has_uv: bool = uvs.size() == verts.size()

		if not idxs.is_empty():
			var tri_n: int = idxs.size() - (idxs.size() % 3)
			var i: int = 0
			while i < tri_n:
				var i0: int = idxs[i]
				var i1: int = idxs[i + (2 if flip_winding else 1)]
				var i2: int = idxs[i + (1 if flip_winding else 2)]
				for vi: int in [i0, i1, i2]:
					var n_t: Vector3 = (norm_basis * norms[vi]).normalized() if has_n else Vector3.UP
					var uv_t: Vector2 = uvs[vi] if has_uv else Vector2.ZERO
					st.set_normal(n_t)
					st.set_uv(uv_t)
					st.add_vertex(xform * verts[vi])
				total_added += 3
				i += 3
		else:
			var tri_n2: int = verts.size() - (verts.size() % 3)
			var j: int = 0
			while j < tri_n2:
				var j0: int = j
				var j1: int = j + (2 if flip_winding else 1)
				var j2: int = j + (1 if flip_winding else 2)
				for vj: int in [j0, j1, j2]:
					var n_t2: Vector3 = (norm_basis * norms[vj]).normalized() if has_n else Vector3.UP
					var uv_t2: Vector2 = uvs[vj] if has_uv else Vector2.ZERO
					st.set_normal(n_t2)
					st.set_uv(uv_t2)
					st.add_vertex(xform * verts[vj])
				total_added += 3
				j += 3
	return total_added

static func _cached(key: String, builder: Callable) -> ArrayMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var m: ArrayMesh = builder.call()
	_mesh_cache[key] = m
	return m

# ==============================================================================
# 1. ANATOMICAL HEAD, TORSO, LIMBS, BOOTS & WAIST SCULPTORS
# ==============================================================================

## Anatomically sculpted head archetypes with brow ridge, nose bridge, cheekbones, ears & front-centered UV!
## UV convention: u=0.50 is exact front centerline (+Z nose), u=0/1 seam cleanly at back (-Z),
## v = clamp((0.32 - y) / 0.34, 0, 1) so v=0 is crown top and v=1 is neck base.
static func create_sculpted_head(archetype: StringName = &"standard") -> ArrayMesh:
	return _cached("sculpted_head_" + String(archetype), func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rx_sc: float = 1.0
		var rz_sc: float = 1.0
		var jaw_w: float = 1.0
		var brow_p: float = 1.0
		var nose_p: float = 1.0
		match archetype:
			&"slender":
				rx_sc = 0.93; rz_sc = 0.96; jaw_w = 0.84; brow_p = 0.65; nose_p = 0.80
			&"heavy":
				rx_sc = 1.08; rz_sc = 1.05; jaw_w = 1.14; brow_p = 1.35; nose_p = 1.15
			&"masked":
				rx_sc = 1.01; rz_sc = 1.02; jaw_w = 0.98; brow_p = 0.85; nose_p = 0.55
			_:
				pass

		var rings: Array[Dictionary] = [
			{"y": -0.020, "rx": 0.064 * rx_sc, "rz": 0.066 * rz_sc, "oz": -0.008, "kind": "neck"},
			{"y": 0.032,  "rx": 0.068 * rx_sc, "rz": 0.070 * rz_sc, "oz": -0.004, "kind": "neck"},
			{"y": 0.065,  "rx": 0.094 * rx_sc * jaw_w, "rz": 0.118 * rz_sc, "oz": 0.020, "kind": "chin"},
			{"y": 0.102,  "rx": 0.118 * rx_sc * jaw_w, "rz": 0.136 * rz_sc, "oz": 0.018, "kind": "mouth"},
			{"y": 0.136,  "rx": 0.134 * rx_sc, "rz": 0.148 * rz_sc, "oz": 0.014, "kind": "nose"},
			{"y": 0.170,  "rx": 0.138 * rx_sc, "rz": 0.148 * rz_sc, "oz": 0.006, "kind": "eye"},
			{"y": 0.200,  "rx": 0.144 * rx_sc, "rz": 0.156 * rz_sc, "oz": 0.008, "kind": "brow"},
			{"y": 0.248,  "rx": 0.138 * rx_sc, "rz": 0.152 * rz_sc, "oz": -0.004, "kind": "forehead"},
			{"y": 0.296,  "rx": 0.096 * rx_sc, "rz": 0.108 * rz_sc, "oz": -0.008, "kind": "crown"},
			{"y": 0.320,  "rx": 0.022 * rx_sc, "rz": 0.024 * rz_sc, "oz": -0.008, "kind": "top"},
		]

		var sides: int = 24
		var pts: Array[Array] = []
		var uvs: Array[Array] = []
		for r in range(rings.size()):
			var rd: Dictionary = rings[r]
			var y: float = float(rd["y"])
			var rx: float = float(rd["rx"])
			var rz: float = float(rd["rz"])
			var oz: float = float(rd["oz"])
			var kind: String = String(rd["kind"])
			var v_uv: float = clampf((0.320 - y) / 0.340, 0.0, 1.0)
			var row_p: Array[Vector3] = []
			var row_u: Array[Vector2] = []
			for s in range(sides + 1):
				var u_uv: float = float(s) / float(sides)
				# Sweep -PI..+PI so u=0.5 is exact front (+Z) and seam is cleanly at back (-Z)!
				var a: float = lerpf(-PI, PI, u_uv)
				var sa: float = sin(a)
				var ca: float = cos(a)
				var front_w: float = maxf(0.0, ca)
				var px: float = sa * rx
				var pz: float = ca * rz + oz

				# Sculpt subtle anatomical facial planes!
				if kind == "chin":
					# Tapered chin point at front center
					pz += pow(front_w, 6.0) * 0.014
				elif kind == "mouth":
					# Cheekbone taper + gentle lip plane
					pz += pow(front_w, 5.0) * 0.008
				elif kind == "nose":
					# Sculpted nose tip protrusion at center + subtle cheekbones at +-45 deg
					pz += pow(front_w, 16.0) * 0.024 * nose_p
					var cheek_w: float = exp(-pow((absf(a) - 0.78) / 0.35, 2.0))
					px += signf(sa) * cheek_w * 0.008
					pz += cheek_w * 0.006
				elif kind == "eye":
					# Recessed eye sockets around +-23 deg + central nose bridge
					var eye_w: float = exp(-pow((absf(a) - 0.38) / 0.22, 2.0))
					pz -= eye_w * 0.011 * brow_p
					pz += pow(front_w, 18.0) * 0.010 * nose_p
					# Subtle ear contour near +-90 deg (only for unmasked heads)
					if archetype != &"masked":
						var ear_w: float = exp(-pow((absf(a) - 1.57) / 0.18, 2.0))
						px += signf(sa) * ear_w * 0.015
				elif kind == "brow":
					# Pronounced supraorbital brow ridge across upper face
					pz += pow(front_w, 3.0) * 0.011 * brow_p

				row_p.append(Vector3(px, y, pz))
				row_u.append(Vector2(u_uv, v_uv))
			pts.append(row_p)
			uvs.append(row_u)

		for r in range(rings.size() - 1):
			for s in range(sides):
				_add_quad(
					st,
					pts[r + 1][s], pts[r + 1][s + 1], pts[r][s + 1], pts[r][s],
					uvs[r + 1][s], uvs[r + 1][s + 1], uvs[r][s + 1], uvs[r][s]
				)
		# Top & bottom caps (clockwise outward winding!)
		var tc := Vector3(0.0, 0.322, -0.008)
		var bc := Vector3(0.0, -0.020, -0.008)
		var last_r: int = rings.size() - 1
		for s in range(sides):
			st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tc)
			st.set_uv(uvs[last_r][s + 1]); st.add_vertex(pts[last_r][s + 1])
			st.set_uv(uvs[last_r][s]); st.add_vertex(pts[last_r][s])
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(bc)
			st.set_uv(uvs[0][s]); st.add_vertex(pts[0][s])
			st.set_uv(uvs[0][s + 1]); st.add_vertex(pts[0][s + 1])
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted volumetric hair crown shell (replaces bare sphere hair cap with natural parted strands).
static func create_hair_crown_cap(volume: float = 1.0) -> ArrayMesh:
	var key := "hair_crown_%.2f" % volume
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary] = [
			{"y": 0.085, "rx": 0.148 * volume, "rz": 0.162 * volume, "oz": -0.036},
			{"y": 0.148, "rx": 0.158 * volume, "rz": 0.172 * volume, "oz": -0.026},
			{"y": 0.215, "rx": 0.164 * volume, "rz": 0.174 * volume, "oz": -0.015},
			{"y": 0.275, "rx": 0.148 * volume, "rz": 0.158 * volume, "oz": -0.012},
			{"y": 0.322, "rx": 0.095 * volume, "rz": 0.104 * volume, "oz": -0.010},
			{"y": 0.342, "rx": 0.020 * volume, "rz": 0.022 * volume, "oz": -0.010},
		]
		# Open over front face (cos(a) > 0.42 on lower rings), full coverage on top crown!
		var sides: int = 20
		var pts: Array[Array] = []
		var uvs: Array[Array] = []
		for r in range(rings.size()):
			var rd: Dictionary = rings[r]
			var y: float = float(rd["y"])
			var rx: float = float(rd["rx"]); var rz: float = float(rd["rz"]); var oz: float = float(rd["oz"])
			var row_p: Array[Vector3] = []
			var row_u: Array[Vector2] = []
			for s in range(sides + 1):
				var u: float = float(s) / float(sides)
				var a: float = lerpf(-PI, PI, u)
				# Subtle hair clump ridges
				var ridge: float = 1.0 + 0.026 * sin(a * 12.0 + float(r) * 0.3)
				var y_mod: float = y
				# Sweep hair back off the face on the lower rings
				if r <= 1 and cos(a) > 0.25:
					y_mod += (cos(a) - 0.25) * 0.11
				row_p.append(Vector3(sin(a) * rx * ridge, y_mod, cos(a) * rz * ridge + oz))
				row_u.append(Vector2(u * 2.0, float(r) / float(rings.size() - 1)))
			pts.append(row_p)
			uvs.append(row_u)
		for r in range(rings.size() - 1):
			for s in range(sides):
				var a_mid: float = lerpf(-PI, PI, (float(s) + 0.5) / float(sides))
				if r <= 1 and cos(a_mid) > 0.45:
					continue
				_add_quad(st, pts[r + 1][s], pts[r + 1][s + 1], pts[r][s + 1], pts[r][s], uvs[r + 1][s], uvs[r + 1][s + 1], uvs[r][s + 1], uvs[r][s])
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted layered forehead hair bangs (swept, parted, blunt hime-cut, or spiky rogue!).
static func create_layered_bangs(style: StringName = &"swept") -> ArrayMesh:
	return _cached("hair_bangs_" + String(style), func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var locks: Array[Dictionary] = []
		match style:
			&"hime": # Blunt straight shrine-maiden fringe sitting cleanly above eyebrows!
				locks = [
					{"a": -0.56, "len": 0.082, "w": 0.044, "curl": 0.010},
					{"a": -0.28, "len": 0.068, "w": 0.048, "curl": 0.012},
					{"a":  0.00, "len": 0.066, "w": 0.050, "curl": 0.013},
					{"a":  0.28, "len": 0.068, "w": 0.048, "curl": 0.012},
					{"a":  0.56, "len": 0.082, "w": 0.044, "curl": 0.010},
				]
			&"spiky": # Wild rugged rogue / raijin fringe locks framing brow
				locks = [
					{"a": -0.72, "len": 0.115, "w": 0.036, "curl": 0.024},
					{"a": -0.36, "len": 0.072, "w": 0.038, "curl": 0.024},
					{"a": -0.04, "len": 0.084, "w": 0.036, "curl": 0.028},
					{"a":  0.28, "len": 0.070, "w": 0.038, "curl": 0.024},
					{"a":  0.64, "len": 0.118, "w": 0.036, "curl": 0.022},
				]
			&"parted": # Noble Heian / blind swordsaint center-parted flowing bangs
				locks = [
					{"a": -0.78, "len": 0.145, "w": 0.042, "curl": 0.020},
					{"a": -0.46, "len": 0.095, "w": 0.042, "curl": 0.018},
					{"a": -0.20, "len": 0.064, "w": 0.034, "curl": 0.016},
					{"a":  0.20, "len": 0.064, "w": 0.034, "curl": 0.016},
					{"a":  0.46, "len": 0.095, "w": 0.042, "curl": 0.018},
					{"a":  0.78, "len": 0.145, "w": 0.042, "curl": 0.020},
				]
			_: # &"swept" — graceful kunoichi asymmetric side-swept bangs
				locks = [
					{"a": -0.72, "len": 0.132, "w": 0.040, "curl": 0.018},
					{"a": -0.40, "len": 0.082, "w": 0.044, "curl": 0.020},
					{"a": -0.08, "len": 0.072, "w": 0.044, "curl": 0.020},
					{"a":  0.24, "len": 0.066, "w": 0.040, "curl": 0.016},
					{"a":  0.62, "len": 0.125, "w": 0.040, "curl": 0.018},
				]

		for lk: Dictionary in locks:
			var a: float = float(lk["a"])
			var ln: float = float(lk["len"])
			var hw: float = float(lk["w"]) * 0.5
			var curl: float = float(lk["curl"])
			var rad_top: float = 0.148
			var dir_out := Vector3(sin(a), 0.0, cos(a))
			var tang := Vector3(cos(a), 0.0, -sin(a))
			var p0 := Vector3(sin(a) * rad_top, 0.285, cos(a) * rad_top + 0.004)
			var p1 := Vector3(sin(a) * (rad_top + curl), 0.285 - ln * 0.48, cos(a) * (rad_top + curl) + 0.010)
			var p2 := Vector3(sin(a) * (rad_top + curl * 0.55), 0.285 - ln, cos(a) * (rad_top + curl * 0.55) + 0.012)
			var thick: Vector3 = -dir_out * 0.018
			var a0 := p0 - tang * hw; var b0 := p0 + tang * hw
			var a1 := p1 - tang * (hw * 0.82); var b1 := p1 + tang * (hw * 0.82)
			var tip := p2
			# Front sculpted face (clockwise outward!)
			_add_quad(st, a0, b0, b1, a1, Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.55), Vector2(0, 0.55))
			st.set_uv(Vector2(0, 0.55)); st.add_vertex(a1)
			st.set_uv(Vector2(1, 0.55)); st.add_vertex(b1)
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tip)
			# Back thickness face
			_add_quad(st, b0 + thick, a0 + thick, a1 + thick, b1 + thick, Vector2(1, 0), Vector2(0, 0), Vector2(0, 0.55), Vector2(1, 0.55))
			st.set_uv(Vector2(1, 0.55)); st.add_vertex(b1 + thick)
			st.set_uv(Vector2(0, 0.55)); st.add_vertex(a1 + thick)
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tip + thick * 0.5)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted curving cheek-framing sidelock hair strand!
static func create_sidelock_strand(side: float = 1.0, length: float = 0.28) -> ArrayMesh:
	var key := "sidelock_%d_%.2f" % [int(signf(side)), length]
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_taper_tube(st, [
			Vector3(0.0, 0.0, 0.0),
			Vector3(side * 0.016, -length * 0.34, 0.022),
			Vector3(side * 0.010, -length * 0.72, 0.026),
			Vector3(side * -0.008, -length, 0.014),
		], [0.036, 0.034, 0.022, 0.005], 8)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted curved wild spiky hair lock (replaces stiff cones for Raijin/Bandit!).
static func create_curved_hair_spike(length: float = 0.24, base_r: float = 0.044, curve_back: float = -0.08) -> ArrayMesh:
	var key := "hair_spike_%.2f_%.3f_%.2f" % [length, base_r, curve_back]
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_taper_tube(st, [
			Vector3(0.0, 0.0, 0.0),
			Vector3(0.0, length * 0.36, curve_back * 0.22),
			Vector3(0.0, length * 0.74, curve_back * 0.65),
			Vector3(0.0, length, curve_back),
		], [base_r, base_r * 0.78, base_r * 0.42, 0.006], 8)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted torso tailored to 6 distinct body archetypes!
static func create_sculpted_torso(body_type: StringName = &"shinobi") -> ArrayMesh:
	return _cached("torso_" + String(body_type), func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary]
		match body_type:
			&"slender":
				rings = [
					{"y": 0.00, "rx": 0.145, "rz": 0.110, "oz": 0.0},
					{"y": 0.14, "rx": 0.132, "rz": 0.105, "oz": 0.005}, # Tapered waist
					{"y": 0.30, "rx": 0.195, "rz": 0.145, "oz": 0.015}, # Sculpted chest
					{"y": 0.42, "rx": 0.188, "rz": 0.128, "oz": 0.0},
					{"y": 0.47, "rx": 0.105, "rz": 0.095, "oz": -0.004},
				]
			&"heavy":
				rings = [
					{"y": 0.00, "rx": 0.215, "rz": 0.165, "oz": 0.0},
					{"y": 0.16, "rx": 0.245, "rz": 0.188, "oz": 0.010},
					{"y": 0.34, "rx": 0.305, "rz": 0.215, "oz": 0.018}, # Broad samurai/monk chest
					{"y": 0.45, "rx": 0.268, "rz": 0.180, "oz": 0.0},
					{"y": 0.50, "rx": 0.135, "rz": 0.120, "oz": -0.005},
				]
			&"tall_robed":
				rings = [
					{"y": 0.00, "rx": 0.175, "rz": 0.138, "oz": 0.0},
					{"y": 0.18, "rx": 0.198, "rz": 0.150, "oz": 0.004},
					{"y": 0.37, "rx": 0.232, "rz": 0.162, "oz": 0.006},
					{"y": 0.49, "rx": 0.212, "rz": 0.142, "oz": 0.0},
					{"y": 0.54, "rx": 0.112, "rz": 0.102, "oz": 0.0},
				]
			&"agile_hunch":
				rings = [
					{"y": 0.00, "rx": 0.158, "rz": 0.122, "oz": -0.01},
					{"y": 0.15, "rx": 0.195, "rz": 0.148, "oz": 0.010},
					{"y": 0.32, "rx": 0.252, "rz": 0.172, "oz": 0.032}, # Predatory forward pitch
					{"y": 0.43, "rx": 0.220, "rz": 0.150, "oz": 0.038},
					{"y": 0.47, "rx": 0.110, "rz": 0.100, "oz": 0.030},
				]
			&"mystic":
				rings = [
					{"y": 0.00, "rx": 0.148, "rz": 0.116, "oz": 0.0},
					{"y": 0.16, "rx": 0.160, "rz": 0.124, "oz": 0.004},
					{"y": 0.34, "rx": 0.205, "rz": 0.145, "oz": 0.008},
					{"y": 0.46, "rx": 0.190, "rz": 0.130, "oz": 0.0},
					{"y": 0.51, "rx": 0.100, "rz": 0.092, "oz": 0.0},
				]
			_: # shinobi
				rings = [
					{"y": 0.00, "rx": 0.162, "rz": 0.124, "oz": 0.0},
					{"y": 0.15, "rx": 0.198, "rz": 0.145, "oz": 0.008},
					{"y": 0.34, "rx": 0.255, "rz": 0.168, "oz": 0.012},
					{"y": 0.45, "rx": 0.228, "rz": 0.146, "oz": 0.0},
					{"y": 0.49, "rx": 0.112, "rz": 0.102, "oz": 0.0},
				]
		_loft_offset_rings(st, rings, 16, true)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Anatomically contoured limb segment (muscle swell in middle, tapered wrist/ankle).
static func create_sculpted_limb(r_top: float, r_mid: float, r_bot: float, length: float) -> ArrayMesh:
	var key := "limb_%.3f_%.3f_%.3f_%.3f" % [r_top, r_mid, r_bot, length]
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary] = [
			{"y": 0.0, "rx": r_top, "rz": r_top * 1.05, "oz": 0.0},
			{"y": -length * 0.30, "rx": r_mid, "rz": r_mid * 1.08, "oz": 0.004},
			{"y": -length * 0.68, "rx": lerpf(r_mid, r_bot, 0.55), "rz": lerpf(r_mid, r_bot, 0.55) * 1.04, "oz": 0.002},
			{"y": -length, "rx": r_bot, "rz": r_bot, "oz": 0.0},
		]
		_loft_offset_rings(st, rings, 12, true)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted curved Japanese tabi boot + waraji sole (replaces blocky cube feet!).
static func create_sculpted_tabi_boot() -> ArrayMesh:
	return _cached("tabi_boot", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Loft along Z from heel (-0.075) to curved tapered toe (+0.155)
		var slices: Array[Dictionary] = [
			{"z": -0.075, "y": 0.045, "rx": 0.048, "ry": 0.042},
			{"z": -0.015, "y": 0.052, "rx": 0.056, "ry": 0.048},
			{"z": 0.060, "y": 0.036, "rx": 0.054, "ry": 0.034},
			{"z": 0.125, "y": 0.026, "rx": 0.044, "ry": 0.024},
			{"z": 0.155, "y": 0.022, "rx": 0.018, "ry": 0.014},
		]
		var sides: int = 10
		var ring_pts: Array[Array] = []
		for sl: Dictionary in slices:
			var z: float = float(sl["z"])
			var cy: float = float(sl["y"])
			var rx: float = float(sl["rx"])
			var ry: float = float(sl["ry"])
			var row: Array[Vector3] = []
			for s in range(sides):
				var a: float = float(s) / float(sides) * TAU
				var py: float = maxf(0.0, cy + sin(a) * ry) # Flat grounded sole!
				row.append(Vector3(cos(a) * rx, py, z))
			ring_pts.append(row)
		for i in range(ring_pts.size() - 1):
			for s in range(sides):
				var sn: int = (s + 1) % sides
				_add_quad(st, ring_pts[i][s], ring_pts[i + 1][s], ring_pts[i + 1][sn], ring_pts[i][sn], Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
		# Heel & toe caps
		var hc := Vector3(0.0, 0.04, -0.08)
		var tc := Vector3(0.0, 0.02, 0.162)
		for s in range(sides):
			var sn: int = (s + 1) % sides
			st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(hc)
			st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(ring_pts[0][sn])
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(ring_pts[0][s])
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tc)
			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(ring_pts[ring_pts.size() - 1][s])
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(ring_pts[ring_pts.size() - 1][sn])
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted gloved hand / gauntlet fist.
static func create_sculpted_hand() -> ArrayMesh:
	return _cached("sculpted_hand", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary] = [
			{"y": 0.0, "rx": 0.038, "rz": 0.036, "oz": 0.0},
			{"y": -0.045, "rx": 0.046, "rz": 0.044, "oz": 0.008},
			{"y": -0.095, "rx": 0.040, "rz": 0.038, "oz": 0.012},
			{"y": -0.118, "rx": 0.020, "rz": 0.020, "oz": 0.008},
		]
		_loft_offset_rings(st, rings, 10, true)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted rounded obi sash knot + twin draped bow wings (replaces rectangular waist block!).
static func create_sculpted_obi_knot() -> ArrayMesh:
	return _cached("obi_knot", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Center knot + flared left/right folded silk wings
		var segs: int = 10
		var ring_pts: Array[Array] = []
		for i in range(segs + 1):
			var t: float = float(i) / float(segs)
			var x: float = lerpf(-0.145, 0.145, t)
			var mid: float = absf(t - 0.5) * 2.0 # 0 at center, 1 at tips
			var ry: float = lerpf(0.048, 0.072, mid) * (1.0 - 0.35 * mid * mid)
			var rz: float = lerpf(0.052, 0.026, mid)
			var oy: float = -0.025 * mid * mid
			var oz: float = -0.022 * (1.0 - mid)
			var row: Array[Vector3] = []
			for s in range(8):
				var a: float = float(s) / 8.0 * TAU
				row.append(Vector3(x, oy + sin(a) * ry, oz + cos(a) * rz))
			ring_pts.append(row)
		for i in range(segs):
			for s in range(8):
				var sn: int = (s + 1) % 8
				_add_quad(st, ring_pts[i][s], ring_pts[i][sn], ring_pts[i + 1][sn], ring_pts[i + 1][s], Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted curved oval-profile katana scabbard (saya).
static func create_curved_scabbard(length: float = 0.94) -> ArrayMesh:
	return _cached("curved_saya_%.2f" % length, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 8
		var sides: int = 8
		var rings: Array[Array] = []
		for i in range(segs + 1):
			var t: float = float(i) / float(segs)
			var z: float = lerpf(-length * 0.5, length * 0.5, t)
			var y: float = t * t * 0.055
			var rx: float = lerpf(0.022, 0.015, t)
			var ry: float = lerpf(0.032, 0.023, t)
			var row: Array[Vector3] = []
			for s in range(sides):
				var a: float = float(s) / float(sides) * TAU
				row.append(Vector3(cos(a) * rx, y + sin(a) * ry, z))
			rings.append(row)
		for i in range(segs):
			for s in range(sides):
				var sn: int = (s + 1) % sides
				_add_quad(st, rings[i][s], rings[i + 1][s], rings[i + 1][sn], rings[i][sn], Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

# ==============================================================================
# 2. DISTINCT CHEST, ARMOR, GARMENT & SHOULDER SCULPTORS
# ==============================================================================

## Curved armored cuirass breastplate (standard sleek or heavy lamellar ridged O-Yoroi).
static func create_curved_chestplate(lamellar: bool = false, w_scale: float = 1.0) -> ArrayMesh:
	var key := "chest_%s_%.2f" % [str(lamellar), w_scale]
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 10
		var v_tiers: int = 4 if lamellar else 1
		var h: float = 0.30
		var thick: float = 0.034 if lamellar else 0.028
		for vt in range(v_tiers):
			var v0: float = float(vt) / float(v_tiers)
			var v1: float = float(vt + 1) / float(v_tiers)
			var y_bot: float = lerpf(-h * 0.5, h * 0.5, v0)
			var y_top: float = lerpf(-h * 0.5, h * 0.5, v1)
			var tier_bump: float = 0.014 if (lamellar and vt % 2 == 0) else 0.0
			for i in range(segs):
				var t0: float = float(i) / float(segs)
				var t1: float = float(i + 1) / float(segs)
				var a0: float = lerpf(-1.12, 1.12, t0)
				var a1: float = lerpf(-1.12, 1.12, t1)
				var rx_t: float = lerpf(0.195, 0.258, v1) * w_scale
				var rz_t: float = lerpf(0.148, 0.180, v1) * w_scale
				var rx_b: float = lerpf(0.195, 0.258, v0) * w_scale
				var rz_b: float = lerpf(0.148, 0.180, v0) * w_scale
				var p_tl := Vector3(sin(a0) * rx_t, y_top, cos(a0) * rz_t)
				var p_tr := Vector3(sin(a1) * rx_t, y_top, cos(a1) * rz_t)
				var p_bl := Vector3(sin(a0) * rx_b, y_bot, cos(a0) * rz_b)
				var p_br := Vector3(sin(a1) * rx_b, y_bot, cos(a1) * rz_b)
				var n0 := Vector3(sin(a0), 0.0, cos(a0)).normalized()
				var n1 := Vector3(sin(a1), 0.0, cos(a1)).normalized()
				var q_tl := p_tl + n0 * (thick + tier_bump)
				var q_tr := p_tr + n1 * (thick + tier_bump)
				var q_bl := p_bl + n0 * (thick + tier_bump * 0.3)
				var q_br := p_br + n1 * (thick + tier_bump * 0.3)
				_add_quad(st, q_tl, q_tr, q_br, q_bl, Vector2(t0, v1), Vector2(t1, v1), Vector2(t1, v0), Vector2(t0, v0))
				_add_quad(st, p_tl, p_tr, q_tr, q_tl, Vector2(t0, 0), Vector2(t1, 0), Vector2(t1, 1), Vector2(t0, 1))
				_add_quad(st, q_bl, q_br, p_br, p_bl, Vector2(t0, 0), Vector2(t1, 0), Vector2(t1, 1), Vector2(t0, 1))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted overlapping diagonal kimono Eri collar wrapping cleanly around neck & upper chest.
static func create_kimono_collar() -> ArrayMesh:
	return _cached("kimono_collar", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side_s: float in [-1.0, 1.0]:
			var segs: int = 8
			for i in range(segs):
				var t0: float = float(i) / float(segs)
				var t1: float = float(i + 1) / float(segs)
				# Curves from nape around collarbone down across chest into V overlap
				var p0 := Vector3(side_s * lerpf(0.06, 0.14, sin(t0 * PI)) * (1.0 - t0 * 0.72), lerpf(0.46, 0.10, t0), lerpf(-0.10, 0.185, pow(t0, 0.72)))
				var p1 := Vector3(side_s * lerpf(0.06, 0.14, sin(t1 * PI)) * (1.0 - t1 * 0.72), lerpf(0.46, 0.10, t1), lerpf(-0.10, 0.185, pow(t1, 0.72)))
				if side_s > 0.0 and t0 > 0.75:
					p0.z += 0.008; p1.z += 0.008 # Left-over-right authentic kimono overlap!
				var w_v := Vector3(side_s * 0.044, 0.015, 0.014)
				_add_quad(st, p0, p1, p1 + w_v, p0 + w_v, Vector2(0, t0), Vector2(0, t1), Vector2(1, t1), Vector2(1, t0))
				_add_quad(st, p0 + w_v, p1 + w_v, p1, p0, Vector2(1, t0), Vector2(1, t1), Vector2(0, t1), Vector2(0, t0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Layered rain-straw Mino cloak (3 staggered jagged bristle tiers around torso & shoulders).
static func create_straw_mino_cloak() -> ArrayMesh:
	return _cached("straw_mino_cloak", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 18
		for tier in range(3):
			var y_top: float = 0.43 - float(tier) * 0.125
			var y_bot: float = y_top - 0.165
			var rx_t: float = 0.24 + float(tier) * 0.025
			var rz_t: float = 0.18 + float(tier) * 0.020
			var rx_b: float = rx_t + 0.095
			var rz_b: float = rz_t + 0.075
			for s in range(segs):
				var a0: float = float(s) / float(segs) * TAU
				var a1: float = float(s + 1) / float(segs) * TAU
				if cos(a0) > 0.80 and cos(a1) > 0.80:
					continue # Open slight front slit
				var jag0: float = -0.025 if (s % 2 == 0) else 0.015
				var jag1: float = -0.025 if ((s + 1) % 2 == 0) else 0.015
				var p0 := Vector3(sin(a0) * rx_t, y_top, cos(a0) * rz_t)
				var p1 := Vector3(sin(a1) * rx_t, y_top, cos(a1) * rz_t)
				var q0 := Vector3(sin(a0) * rx_b, y_bot + jag0, cos(a0) * rz_b)
				var q1 := Vector3(sin(a1) * rx_b, y_bot + jag1, cos(a1) * rz_b)
				_add_quad(st, p0, q0, q1, p1, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
				_add_quad(st, p1, q1, q0, p0, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Flared pleated Haori / Furisode / Monk skirt.
static func create_pleated_haori_skirt(length: float = 0.37, flare: float = 1.0, front_slit_cos: float = 0.72) -> ArrayMesh:
	var key := "skirt_%.2f_%.2f_%.2f" % [length, flare, front_slit_cos]
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 20
		for i in range(segs):
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var a0: float = t0 * TAU
			var a1: float = t1 * TAU
			if cos(a0) > front_slit_cos and cos(a1) > front_slit_cos:
				continue
			var pleat0: float = 1.0 + 0.075 * sin(a0 * 10.0)
			var pleat1: float = 1.0 + 0.075 * sin(a1 * 10.0)
			var r_top_x: float = 0.215; var r_top_z: float = 0.165
			var r_bot_x: float = 0.32 * flare; var r_bot_z: float = 0.27 * flare
			var top0 := Vector3(sin(a0) * r_top_x, 0.0, cos(a0) * r_top_z)
			var top1 := Vector3(sin(a1) * r_top_x, 0.0, cos(a1) * r_top_z)
			var bot0 := Vector3(sin(a0) * r_bot_x * pleat0, -length, cos(a0) * r_bot_z * pleat0)
			var bot1 := Vector3(sin(a1) * r_bot_x * pleat1, -length, cos(a1) * r_bot_z * pleat1)
			_add_quad(st, top0, bot0, bot1, top1, Vector2(t0, 0), Vector2(t0, 1), Vector2(t1, 1), Vector2(t1, 0))
			_add_quad(st, top1, bot1, bot0, top0, Vector2(t1, 0), Vector2(t1, 1), Vector2(t0, 1), Vector2(t0, 0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Tattered jagged ronin coat-tail skirt.
static func create_tattered_hem(length: float = 0.44) -> ArrayMesh:
	return _cached("tattered_hem_%.2f" % length, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 20
		for i in range(segs):
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var a0: float = t0 * TAU
			var a1: float = t1 * TAU
			if cos(a0) > 0.62 and cos(a1) > 0.62:
				continue
			var len0: float = length * (0.72 + 0.35 * absf(sin(a0 * 3.5 + 0.7)))
			var len1: float = length * (0.72 + 0.35 * absf(sin(a1 * 3.5 + 0.7)))
			var top0 := Vector3(sin(a0) * 0.21, 0.0, cos(a0) * 0.165)
			var top1 := Vector3(sin(a1) * 0.21, 0.0, cos(a1) * 0.165)
			var bot0 := Vector3(sin(a0) * 0.34, -len0, cos(a0) * 0.28)
			var bot1 := Vector3(sin(a1) * 0.34, -len1, cos(a1) * 0.28)
			_add_quad(st, top0, bot0, bot1, top1, Vector2(t0, 0), Vector2(t0, 1), Vector2(t1, 1), Vector2(t1, 0))
			_add_quad(st, top1, bot1, bot0, top0, Vector2(t1, 0), Vector2(t1, 1), Vector2(t0, 1), Vector2(t0, 0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Wide pleated Samurai / Miko / Onmyoji Hakama culotte trouser leg!
static func create_wide_hakama_leg(length: float = 0.60) -> ArrayMesh:
	return _cached("wide_hakama_leg_%.2f" % length, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 12
		for i in range(segs):
			var a0: float = float(i) / float(segs) * TAU
			var a1: float = float(i + 1) / float(segs) * TAU
			var pl0: float = 1.0 + 0.09 * cos(a0 * 6.0)
			var pl1: float = 1.0 + 0.09 * cos(a1 * 6.0)
			var top0 := Vector3(sin(a0) * 0.115, 0.0, cos(a0) * 0.115)
			var top1 := Vector3(sin(a1) * 0.115, 0.0, cos(a1) * 0.115)
			var mid0 := Vector3(sin(a0) * 0.155 * pl0, -length * 0.68, cos(a0) * 0.168 * pl0)
			var mid1 := Vector3(sin(a1) * 0.155 * pl1, -length * 0.68, cos(a1) * 0.168 * pl1)
			var bot0 := Vector3(sin(a0) * 0.115 * pl0, -length, cos(a0) * 0.125 * pl0)
			var bot1 := Vector3(sin(a1) * 0.115 * pl1, -length, cos(a1) * 0.125 * pl1)
			_add_quad(st, top0, mid0, mid1, top1, Vector2(0, 0), Vector2(0, 0.7), Vector2(1, 0.7), Vector2(1, 0))
			_add_quad(st, mid0, bot0, bot1, mid1, Vector2(0, 0.7), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0.7))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Segmented curved 3-tier samurai thigh tasset plate (Kusazuri).
static func create_kusazuri_tasset(width: float = 0.21, length: float = 0.36) -> ArrayMesh:
	return _cached("kusazuri_%.2f_%.2f" % [width, length], func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tiers: int = 3
		for t in range(tiers):
			var y0: float = -float(t) * (length / float(tiers))
			var y1: float = -float(t + 1) * (length / float(tiers)) + 0.01
			var z0: float = float(t) * 0.028
			var z1: float = float(t + 1) * 0.032
			var hw0: float = width * (0.44 + float(t) * 0.06)
			var hw1: float = width * (0.48 + float(t) * 0.07)
			var th: float = 0.018
			var a := Vector3(-hw0, y0, z0); var b := Vector3(hw0, y0, z0)
			var c := Vector3(hw1, y1, z1); var d := Vector3(-hw1, y1, z1)
			var ab := a + Vector3(0, 0, -th); var bb := b + Vector3(0, 0, -th)
			var cb := c + Vector3(0, 0, -th); var db := d + Vector3(0, 0, -th)
			_add_quad(st, a, d, c, b, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			_add_quad(st, bb, cb, db, ab, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			_add_quad(st, d, db, cb, c, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Curved Samurai Sode shoulder pauldron plate (graceful arc draping outward over upper arm).
static func create_curved_sode_plate(width_z: float = 0.26, span_x: float = 0.20, jagged: bool = false) -> ArrayMesh:
	var key := "sode_%.2f_%.2f_%s" % [width_z, span_x, str(jagged)]
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 6
		var hz: float = width_z * 0.5
		for i in range(segs):
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var x0: float = t0 * span_x
			var x1: float = t1 * span_x
			var y0: float = -0.052 * t0 - 0.085 * t0 * t0 + (0.052 * t0 if jagged and i >= 4 else 0.0)
			var y1: float = -0.052 * t1 - 0.085 * t1 * t1 + (0.072 * t1 if jagged and i >= 4 else 0.0)
			var z_scale0: float = 1.0 - 0.14 * t0
			var z_scale1: float = 1.0 - 0.14 * t1
			var th: float = 0.024
			var a0 := Vector3(x0, y0, -hz * z_scale0)
			var b0 := Vector3(x0, y0, hz * z_scale0)
			var a1 := Vector3(x1, y1, -hz * z_scale1)
			var b1 := Vector3(x1, y1, hz * z_scale1)
			_add_quad(st, a0, a1, b1, b0, Vector2(t0, 0), Vector2(t1, 0), Vector2(t1, 1), Vector2(t0, 1))
			var d := Vector3(0.0, -th, 0.0)
			_add_quad(st, b0 + d, b1 + d, a1 + d, a0 + d, Vector2(t0, 0), Vector2(t1, 0), Vector2(t1, 1), Vector2(t0, 1))
			_add_quad(st, a0, a0 + d, a1 + d, a1, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			_add_quad(st, b1, b1 + d, b0 + d, b0, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Flowing wide Furisode / Kariginu hanging kimono sleeve attached to upper arm!
static func create_wide_kimono_sleeve() -> ArrayMesh:
	return _cached("wide_kimono_sleeve", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary] = [
			{"y": 0.03, "rx": 0.088, "rz": 0.115, "oz": -0.02},
			{"y": -0.14, "rx": 0.112, "rz": 0.165, "oz": -0.045},
			{"y": -0.34, "rx": 0.108, "rz": 0.195, "oz": -0.065},
			{"y": -0.44, "rx": 0.075, "rz": 0.160, "oz": -0.055},
		]
		_loft_offset_rings(st, rings, 12, false)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Flowing Ronin shoulder cloak mantle wrapping across both shoulders & upper back.
static func create_ronin_mantle() -> ArrayMesh:
	return _cached("ronin_mantle", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary] = [
			{"y": 0.47, "rx": 0.21, "rz": 0.18},
			{"y": 0.36, "rx": 0.39, "rz": 0.26},
			{"y": 0.20, "rx": 0.46, "rz": 0.32},
		]
		_loft_oval_rings(st, rings, 18, false, 0.35)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted layered feather/butterfly shoulder wing-fin.
static func create_shoulder_wing_fin() -> ArrayMesh:
	return _cached("shoulder_wing_fin", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts: Array[Vector3] = [
			Vector3(0.0, 0.02, 0.08),
			Vector3(0.0, 0.02, -0.08),
			Vector3(0.24, 0.11, -0.14),
			Vector3(0.32, -0.02, -0.06),
			Vector3(0.22, -0.12, 0.04),
		]
		var thick := Vector3(0.0, -0.022, 0.0)
		var tris: Array[Array] = [[0, 1, 2], [0, 2, 3], [0, 3, 4]]
		for tr: Array in tris:
			for idx_t in range(3):
				var p: Vector3 = pts[tr[idx_t]]
				st.set_uv(Vector2(clampf(p.x / 0.34, 0.0, 1.0), clampf((p.y + 0.14) / 0.28, 0.0, 1.0)))
				st.add_vertex(p)
			for idx_t in [0, 2, 1]:
				var pb: Vector3 = pts[tr[idx_t]] + thick
				st.set_uv(Vector2(clampf(pb.x / 0.34, 0.0, 1.0), clampf((pb.y + 0.14) / 0.28, 0.0, 1.0)))
				st.add_vertex(pb)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

# ==============================================================================
# 3. 20 BESPOKE HEADGEAR, HELMET, HAIR & MASK SCULPTORS
# ==============================================================================

## Iconic sculpted Japanese woven bamboo Ronin Kasa hat (radial bamboo ribs & gentle curve).
static func create_bamboo_kasa(radius: float = 0.48, height: float = 0.21) -> ArrayMesh:
	var key := "kasa_%.2f_%.2f" % [radius, height]
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var radial: int = 24
		var rings: int = 6
		for r in range(rings):
			var t0: float = float(r) / float(rings)
			var t1: float = float(r + 1) / float(rings)
			var rad0: float = radius * t0
			var rad1: float = radius * t1
			var y0: float = height * pow(1.0 - t0, 1.28)
			var y1: float = height * pow(1.0 - t1, 1.28)
			for s in range(radial):
				var a0: float = float(s) / float(radial) * TAU
				var a1: float = float(s + 1) / float(radial) * TAU
				var rib0: float = 1.0 + (0.016 if (s % 2 == 0) else -0.008) * t0
				var rib1: float = 1.0 + (0.016 if ((s + 1) % 2 == 0) else -0.008) * t1
				var p00 := Vector3(cos(a0) * rad0, y0 * rib0, sin(a0) * rad0)
				var p10 := Vector3(cos(a1) * rad0, y0 * rib1, sin(a1) * rad0)
				var p11 := Vector3(cos(a1) * rad1, y1 * rib1, sin(a1) * rad1)
				var p01 := Vector3(cos(a0) * rad1, y1 * rib0, sin(a0) * rad1)
				_add_quad(st, p00, p01, p11, p10, Vector2(t0, float(s) / radial), Vector2(t1, float(s) / radial), Vector2(t1, float(s + 1) / radial), Vector2(t0, float(s + 1) / radial))
				var d := Vector3(0.0, -0.018, 0.0)
				_add_quad(st, p10 + d, p11 + d, p01 + d, p00 + d, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Translucent hanging silk veil curtain draping from Ichimegasa hat brim!
static func create_hat_silk_veil(radius: float = 0.43, drop: float = 0.34) -> ArrayMesh:
	return _cached("hat_silk_veil", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 24
		for s in range(segs):
			var a0: float = float(s) / float(segs) * TAU
			var a1: float = float(s + 1) / float(segs) * TAU
			var w0: float = 1.0 + 0.045 * sin(a0 * 7.0)
			var w1: float = 1.0 + 0.045 * sin(a1 * 7.0)
			var top0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
			var top1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
			var bot0 := Vector3(cos(a0) * radius * 0.94 * w0, -drop, sin(a0) * radius * 0.94 * w0)
			var bot1 := Vector3(cos(a1) * radius * 0.94 * w1, -drop, sin(a1) * radius * 0.94 * w1)
			_add_quad(st, top0, bot0, bot1, top1, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			_add_quad(st, top1, bot1, bot0, top0, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Iconic Komuso reed-basket helmet (Tengai) completely shrouding head with woven ribs!
static func create_komuso_tengai() -> ArrayMesh:
	return _cached("komuso_tengai", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary] = [
			{"y": 0.01, "rx": 0.245, "rz": 0.245, "oz": 0.0},
			{"y": 0.14, "rx": 0.238, "rz": 0.238, "oz": 0.0},
			{"y": 0.29, "rx": 0.228, "rz": 0.228, "oz": 0.0},
			{"y": 0.39, "rx": 0.205, "rz": 0.205, "oz": 0.0},
			{"y": 0.44, "rx": 0.125, "rz": 0.125, "oz": 0.0},
			{"y": 0.455, "rx": 0.015, "rz": 0.015, "oz": 0.0},
		]
		_loft_offset_rings(st, rings, 20, true)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted Samurai Suji-kabuto war helmet dome + flared Shikoro neck guard!
static func create_samurai_kabuto() -> ArrayMesh:
	return _cached("samurai_kabuto", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Multi-ridged helmet dome
		var rings: Array[Dictionary] = [
			{"y": 0.17, "rx": 0.185, "rz": 0.195, "oz": 0.0},
			{"y": 0.24, "rx": 0.190, "rz": 0.202, "oz": -0.005},
			{"y": 0.31, "rx": 0.155, "rz": 0.165, "oz": -0.008},
			{"y": 0.355, "rx": 0.075, "rz": 0.080, "oz": -0.008},
			{"y": 0.37, "rx": 0.015, "rz": 0.015, "oz": -0.008},
		]
		_loft_offset_rings(st, rings, 18, true)
		# Sweeping flared Shikoro neck guard around back & sides (open in front)
		var sk_rings: Array[Dictionary] = [
			{"y": 0.185, "rx": 0.188, "rz": 0.195},
			{"y": 0.115, "rx": 0.248, "rz": 0.235},
			{"y": 0.045, "rx": 0.295, "rz": 0.265},
		]
		_loft_oval_rings(st, sk_rings, 18, false, 0.36)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Towering branching golden Samurai Stag Antler crest (Shika-tsuno)!
static func create_stag_antler(side: float = 1.0) -> ArrayMesh:
	var key := "stag_antler_%d" % int(signf(side))
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Main sweeping stem
		_add_taper_tube(st, [
			Vector3(0.0, 0.0, 0.0),
			Vector3(side * 0.08, 0.11, 0.02),
			Vector3(side * 0.16, 0.23, -0.01),
			Vector3(side * 0.21, 0.35, -0.05),
			Vector3(side * 0.18, 0.45, -0.04),
		], [0.024, 0.020, 0.016, 0.012, 0.004], 7)
		# Front tine branch
		_add_taper_tube(st, [
			Vector3(side * 0.09, 0.12, 0.02),
			Vector3(side * 0.14, 0.20, 0.09),
			Vector3(side * 0.12, 0.29, 0.12),
		], [0.015, 0.010, 0.003], 6)
		# Upper outer tine branch
		_add_taper_tube(st, [
			Vector3(side * 0.16, 0.23, -0.01),
			Vector3(side * 0.26, 0.31, 0.02),
			Vector3(side * 0.30, 0.39, 0.04),
		], [0.014, 0.009, 0.003], 6)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Tall aristocratic Heian Onmyoji Tate-Eboshi court hat!
static func create_tate_eboshi() -> ArrayMesh:
	return _cached("tate_eboshi", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary] = [
			{"y": 0.21, "rx": 0.145, "rz": 0.165, "oz": 0.0},
			{"y": 0.30, "rx": 0.115, "rz": 0.155, "oz": -0.015},
			{"y": 0.42, "rx": 0.075, "rz": 0.138, "oz": -0.032},
			{"y": 0.54, "rx": 0.042, "rz": 0.115, "oz": -0.048},
			{"y": 0.62, "rx": 0.026, "rz": 0.078, "oz": -0.020}, # Characteristic forward tip bend
			{"y": 0.65, "rx": 0.012, "rz": 0.025, "oz": -0.005},
		]
		_loft_offset_rings(st, rings, 14, true)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted traditional Japanese Kitsune (Fox) mask with sharp snout, curved cheeks & planar front UV!
static func create_kitsune_mask() -> ArrayMesh:
	return _cached("kitsune_mask", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var top := Vector3(0.0, 0.145, 0.015)
		var fore_l := Vector3(-0.075, 0.130, 0.032)
		var fore_r := Vector3(0.075, 0.130, 0.032)
		var brow_c := Vector3(0.0, 0.080, 0.075)
		var brow_l := Vector3(-0.118, 0.095, 0.005)
		var brow_r := Vector3(0.118, 0.095, 0.005)
		var eye_l := Vector3(-0.068, 0.048, 0.068)
		var eye_r := Vector3(0.068, 0.048, 0.068)
		var nose := Vector3(0.0, -0.008, 0.148)
		var cheek_l := Vector3(-0.142, 0.016, -0.005)
		var cheek_r := Vector3(0.142, 0.016, -0.005)
		var muzzle_l := Vector3(-0.056, -0.038, 0.095)
		var muzzle_r := Vector3(0.056, -0.038, 0.095)
		var jaw_l := Vector3(-0.092, -0.072, 0.002)
		var jaw_r := Vector3(0.092, -0.072, 0.002)
		var chin := Vector3(0.0, -0.118, 0.055)
		var tris: Array[Array] = [
			[top, fore_l, brow_c], [top, brow_c, fore_r],
			[fore_l, brow_l, eye_l], [fore_l, eye_l, brow_c],
			[fore_r, brow_c, eye_r], [fore_r, eye_r, brow_r],
			[brow_c, eye_l, nose], [brow_c, nose, eye_r],
			[brow_l, cheek_l, eye_l], [brow_r, eye_r, cheek_r],
			[eye_l, cheek_l, muzzle_l], [eye_l, muzzle_l, nose],
			[eye_r, nose, muzzle_r], [eye_r, muzzle_r, cheek_r],
			[cheek_l, jaw_l, muzzle_l], [cheek_r, muzzle_r, jaw_r],
			[muzzle_l, jaw_l, chin], [muzzle_l, chin, nose],
			[muzzle_r, nose, chin], [muzzle_r, chin, jaw_r],
		]
		var thick := Vector3(0.0, 0.0, -0.014)
		for tr: Array in tris:
			for v_idx in range(3):
				var p: Vector3 = tr[v_idx]
				st.set_uv(Vector2(clampf(0.5 + p.x / 0.30, 0.0, 1.0), clampf((0.155 - p.y) / 0.29, 0.0, 1.0)))
				st.add_vertex(p)
			for v_idx in [0, 2, 1]:
				var pb: Vector3 = tr[v_idx] + thick
				st.set_uv(Vector2(clampf(0.5 + pb.x / 0.30, 0.0, 1.0), clampf((0.155 - pb.y) / 0.29, 0.0, 1.0)))
				st.add_vertex(pb)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted pointed Fox/Wolf ear.
static func create_fox_ear(height: float = 0.21, base_w: float = 0.095) -> ArrayMesh:
	var key := "fox_ear_%.2f_%.2f" % [height, base_w]
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tip := Vector3(0.0, height, -0.02)
		var bl := Vector3(-base_w * 0.5, 0.0, 0.02)
		var br := Vector3(base_w * 0.5, 0.0, 0.02)
		var back := Vector3(0.0, 0.01, -0.068)
		var front_mid := Vector3(0.0, height * 0.35, 0.015)
		var tris: Array[Array] = [
			[bl, br, front_mid], [bl, front_mid, tip], [front_mid, br, tip],
			[br, back, tip], [back, bl, tip],
		]
		for tr: Array in tris:
			for p: Vector3 in tr:
				st.set_uv(Vector2(0.5 + p.x / maxf(0.01, base_w), 1.0 - clampf(p.y / maxf(0.01, height), 0.0, 1.0)))
				st.add_vertex(p)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted Noh Hannya / Tengu demon mask with contoured brow, cheeks, mouth & planar front UV!
static func create_hannya_mask() -> ArrayMesh:
	return _cached("hannya_mask", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var top := Vector3(0.0, 0.152, 0.020)
		var fore_l := Vector3(-0.082, 0.132, 0.036)
		var fore_r := Vector3(0.082, 0.132, 0.036)
		var bridge := Vector3(0.0, 0.062, 0.102)
		var brow_l := Vector3(-0.122, 0.100, 0.024)
		var brow_r := Vector3(0.122, 0.100, 0.024)
		var eye_l := Vector3(-0.068, 0.044, 0.072)
		var eye_r := Vector3(0.068, 0.044, 0.072)
		var nose := Vector3(0.0, -0.012, 0.124)
		var cheek_l := Vector3(-0.142, 0.004, 0.036)
		var cheek_r := Vector3(0.142, 0.004, 0.036)
		var mouth_l := Vector3(-0.072, -0.056, 0.082)
		var mouth_r := Vector3(0.072, -0.056, 0.082)
		var jaw_l := Vector3(-0.098, -0.092, 0.028)
		var jaw_r := Vector3(0.098, -0.092, 0.028)
		var chin := Vector3(0.0, -0.132, 0.078)
		var tris: Array[Array] = [
			[top, fore_l, bridge], [top, bridge, fore_r],
			[fore_l, brow_l, eye_l], [fore_l, eye_l, bridge],
			[fore_r, bridge, eye_r], [fore_r, eye_r, brow_r],
			[brow_l, cheek_l, eye_l], [brow_r, eye_r, cheek_r],
			[bridge, eye_l, nose], [bridge, nose, eye_r],
			[eye_l, cheek_l, mouth_l], [eye_l, mouth_l, nose],
			[eye_r, nose, mouth_r], [eye_r, mouth_r, cheek_r],
			[cheek_l, jaw_l, mouth_l], [cheek_r, mouth_r, jaw_r],
			[mouth_l, jaw_l, chin], [mouth_l, chin, nose],
			[mouth_r, nose, chin], [mouth_r, chin, jaw_r],
		]
		var thick := Vector3(0.0, 0.0, -0.016)
		for tr: Array in tris:
			for v_idx in range(3):
				var p: Vector3 = tr[v_idx]
				st.set_uv(Vector2(clampf(0.5 + p.x / 0.30, 0.0, 1.0), clampf((0.160 - p.y) / 0.30, 0.0, 1.0)))
				st.add_vertex(p)
			for v_idx in [0, 2, 1]:
				var pb: Vector3 = tr[v_idx] + thick
				st.set_uv(Vector2(clampf(0.5 + pb.x / 0.30, 0.0, 1.0), clampf((0.160 - pb.y) / 0.30, 0.0, 1.0)))
				st.add_vertex(pb)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted Karasu-Tengu long-nose mask.
static func create_tengu_nose(length: float = 0.21) -> ArrayMesh:
	return _cached("tengu_nose_%.2f" % length, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_taper_tube(st, [
			Vector3(0.0, 0.0, 0.0),
			Vector3(0.0, 0.008, length * 0.45),
			Vector3(0.0, 0.002, length * 0.85),
			Vector3(0.0, -0.010, length),
		], [0.036, 0.028, 0.022, 0.012], 8)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted bone-white curved Plague-Crow beak mask!
static func create_crow_beak_mask() -> ArrayMesh:
	return _cached("crow_beak_mask", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_taper_tube(st, [
			Vector3(0.0, 0.03, -0.02),
			Vector3(0.0, 0.02, 0.09),
			Vector3(0.0, -0.01, 0.19),
			Vector3(0.0, -0.065, 0.26),
		], [0.095, 0.058, 0.032, 0.006], 8)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted open-face shaggy wolf-pelt hood crowning head with overhanging wolf snout visor!
static func create_wolf_hood() -> ArrayMesh:
	return _cached("wolf_hood", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Open-front cowl draping around back & sides of head, exposing glowing eyes & iron fanged jaw!
		var lower_rings: Array[Dictionary] = [
			{"y": 0.04, "rx": 0.215, "rz": 0.200},
			{"y": 0.13, "rx": 0.205, "rz": 0.205},
			{"y": 0.22, "rx": 0.192, "rz": 0.208},
		]
		_loft_oval_rings(st, lower_rings, 18, false, 0.28)
		# Full closed fur crown dome from brow up to top of head
		var crown_rings: Array[Dictionary] = [
			{"y": 0.215, "rx": 0.190, "rz": 0.208, "oz": 0.010},
			{"y": 0.275, "rx": 0.176, "rz": 0.206, "oz": 0.022},
			{"y": 0.330, "rx": 0.118, "rz": 0.155, "oz": 0.032},
			{"y": 0.355, "rx": 0.030, "rz": 0.045, "oz": 0.040},
		]
		_loft_offset_rings(st, crown_rings, 16, true)
		# Projecting wolf snout crest crowning above brow!
		_add_taper_tube(st, [
			Vector3(0.0, 0.275, 0.10),
			Vector3(0.0, 0.262, 0.20),
			Vector3(0.0, 0.235, 0.275),
		], [0.088, 0.056, 0.025], 8)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted curved Oni / Yaksha demon horn.
static func create_curved_horn(base_r: float, height: float, curve_x: float, curve_z: float) -> ArrayMesh:
	var key := "horn_%.3f_%.3f_%.3f_%.3f" % [base_r, height, curve_x, curve_z]
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 8
		var sides: int = 8
		var rings: Array[Array] = []
		for i in range(segs + 1):
			var t: float = float(i) / float(segs)
			var r: float = lerpf(base_r, 0.004, pow(t, 0.85))
			var c := Vector3(curve_x * t * t, height * t, curve_z * t * t)
			var row: Array[Vector3] = []
			for s in range(sides):
				var a: float = float(s) / float(sides) * TAU
				row.append(c + Vector3(cos(a) * r, 0.0, sin(a) * r))
			rings.append(row)
		for i in range(segs):
			for s in range(sides):
				var sn: int = (s + 1) % sides
				_add_quad(st, rings[i + 1][s], rings[i][s], rings[i][sn], rings[i + 1][sn], Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted Samurai/Shinobi crescent moon Maedate helmet emblem.
static func create_crescent_crest() -> ArrayMesh:
	return _cached("crescent_crest", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 16
		var thick: float = 0.013
		for i in range(segs):
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var a0: float = lerpf(-1.28, 1.28, t0)
			var a1: float = lerpf(-1.28, 1.28, t1)
			var w0: float = 0.042 * sin(t0 * PI) + 0.004
			var w1: float = 0.042 * sin(t1 * PI) + 0.004
			var r_out: float = 0.155
			var p0_in := Vector3(sin(a0) * (r_out - w0), -cos(a0) * (r_out - w0) + r_out, thick)
			var p0_out := Vector3(sin(a0) * r_out, -cos(a0) * r_out + r_out, thick)
			var p1_in := Vector3(sin(a1) * (r_out - w1), -cos(a1) * (r_out - w1) + r_out, thick)
			var p1_out := Vector3(sin(a1) * r_out, -cos(a1) * r_out + r_out, thick)
			var b0_in := Vector3(p0_in.x, p0_in.y, -thick)
			var b0_out := Vector3(p0_out.x, p0_out.y, -thick)
			var b1_in := Vector3(p1_in.x, p1_in.y, -thick)
			var b1_out := Vector3(p1_out.x, p1_out.y, -thick)
			_add_quad(st, p0_in, p0_out, p1_out, p1_in, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			_add_quad(st, b0_in, b1_in, b1_out, b0_out, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			_add_quad(st, p0_out, b0_out, b1_out, p1_out, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted high swept ponytail / hair plume.
static func create_ponytail_plume(length: float = 0.38) -> ArrayMesh:
	return _cached("ponytail_%.2f" % length, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_taper_tube(st, [
			Vector3(0.0, 0.0, 0.0),
			Vector3(0.0, 0.08, -length * 0.25),
			Vector3(0.0, 0.04, -length * 0.62),
			Vector3(0.0, -0.10, -length),
		], [0.042, 0.068, 0.052, 0.012], 8)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted butterfly wing hair ornament / eye mask wing.
static func create_butterfly_wing(scale_val: float = 1.0) -> ArrayMesh:
	return _cached("butterfly_wing_%.2f" % scale_val, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var s: float = scale_val
		var p0 := Vector3(0.0, 0.0, 0.0)
		var p1 := Vector3(0.14 * s, 0.12 * s, -0.03 * s)
		var p2 := Vector3(0.18 * s, 0.02 * s, -0.04 * s)
		var p3 := Vector3(0.12 * s, -0.09 * s, -0.02 * s)
		var p4 := Vector3(0.04 * s, -0.06 * s, 0.0)
		var d := Vector3(0.0, 0.0, -0.012)
		for tr: Array in [[p0, p1, p2], [p0, p2, p3], [p0, p3, p4]]:
			for p: Vector3 in tr:
				st.set_uv(Vector2(clampf(p.x / maxf(0.01, 0.2 * s), 0.0, 1.0), clampf((p.y + 0.1 * s) / maxf(0.01, 0.24 * s), 0.0, 1.0)))
				st.add_vertex(p)
			for idx_t in [0, 2, 1]:
				var pb: Vector3 = tr[idx_t] + d
				st.set_uv(Vector2(clampf(pb.x / maxf(0.01, 0.2 * s), 0.0, 1.0), clampf((pb.y + 0.1 * s) / maxf(0.01, 0.24 * s), 0.0, 1.0)))
				st.add_vertex(pb)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted lotus crown petal.
static func create_lotus_petal(h: float = 0.14, w: float = 0.055) -> ArrayMesh:
	return _cached("lotus_petal_%.2f_%.2f" % [h, w], func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base := Vector3(0.0, 0.0, 0.0)
		var ml := Vector3(-w, h * 0.45, 0.018)
		var mr := Vector3(w, h * 0.45, 0.018)
		var tip := Vector3(0.0, h, -0.012)
		var d := Vector3(0.0, 0.0, -0.012)
		for tr: Array in [[base, mr, tip], [base, tip, ml]]:
			for p: Vector3 in tr:
				st.set_uv(Vector2(0.5 + p.x / maxf(0.01, w * 2.0), clampf(p.y / maxf(0.01, h), 0.0, 1.0)))
				st.add_vertex(p)
			for idx_t in [0, 2, 1]:
				var pb: Vector3 = tr[idx_t] + d
				st.set_uv(Vector2(0.5 + pb.x / maxf(0.01, w * 2.0), clampf(pb.y / maxf(0.01, h), 0.0, 1.0)))
				st.add_vertex(pb)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Curved forged steel Katana blade mesh.
static func create_curved_katana() -> ArrayMesh:
	return _cached("curved_katana", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 8
		var length: float = 1.04
		for i in range(segs):
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var z0: float = t0 * length
			var z1: float = t1 * length
			var y0: float = t0 * t0 * 0.08
			var y1: float = t1 * t1 * 0.08
			var h0: float = lerpf(0.052, 0.012, t0)
			var h1: float = lerpf(0.052, 0.002, t1)
			var w0: float = lerpf(0.014, 0.005, t0)
			var w1: float = lerpf(0.014, 0.001, t1)
			var a0 := Vector3(-w0, y0, z0); var b0 := Vector3(w0, y0, z0); var c0 := Vector3(0.0, y0 + h0, z0)
			var a1 := Vector3(-w1, y1, z1); var b1 := Vector3(w1, y1, z1); var c1 := Vector3(0.0, y1 + h1, z1)
			_add_quad(st, a0, c0, c1, a1, Vector2(0, t0), Vector2(1, t0), Vector2(1, t1), Vector2(0, t1))
			_add_quad(st, b0, b1, c1, c0, Vector2(0, t0), Vector2(0, t1), Vector2(1, t1), Vector2(1, t0))
			_add_quad(st, a0, a1, b1, b0, Vector2(0, t0), Vector2(0, t1), Vector2(1, t1), Vector2(1, t0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

# ==============================================================================
# 4. SIGNATURE BACK PROPS SCULPTORS (ICONIC TOP-DOWN & 3/4 SILHOUETTES!)
# ==============================================================================

## Double-bulb traditional Japanese lacquered wine gourd (Hyotan)!
static func create_wine_gourd() -> ArrayMesh:
	return _cached("wine_gourd", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary] = [
			{"y": -0.24, "rx": 0.04, "rz": 0.04, "oz": 0.0},
			{"y": -0.18, "rx": 0.145, "rz": 0.145, "oz": 0.0},
			{"y": -0.07, "rx": 0.155, "rz": 0.155, "oz": 0.0},
			{"y": 0.02, "rx": 0.068, "rz": 0.068, "oz": 0.0}, # Narrow gourd waist
			{"y": 0.10, "rx": 0.112, "rz": 0.112, "oz": 0.0},
			{"y": 0.19, "rx": 0.088, "rz": 0.088, "oz": 0.0},
			{"y": 0.24, "rx": 0.038, "rz": 0.038, "oz": 0.0},
			{"y": 0.28, "rx": 0.028, "rz": 0.028, "oz": 0.0},
		]
		_loft_offset_rings(st, rings, 14, true)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Traditional pleated Japanese oil-paper parasol canopy (Wagasa) — half-open or folded!
static func create_oil_parasol_canopy(radius: float = 0.42, height: float = 0.15) -> ArrayMesh:
	return _cached("oil_parasol_%.2f_%.2f" % [radius, height], func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var radial: int = 20
		var rings: int = 4
		for r in range(rings):
			var t0: float = float(r) / float(rings)
			var t1: float = float(r + 1) / float(rings)
			var rad0: float = radius * t0
			var rad1: float = radius * t1
			var y0: float = height * (1.0 - t0 * t0)
			var y1: float = height * (1.0 - t1 * t1)
			for s in range(radial):
				var a0: float = float(s) / float(radial) * TAU
				var a1: float = float(s + 1) / float(radial) * TAU
				var scallop0: float = 1.0 + (0.04 if s % 2 == 0 else -0.02) * t0
				var scallop1: float = 1.0 + (0.04 if (s + 1) % 2 == 0 else -0.02) * t1
				var p00 := Vector3(cos(a0) * rad0 * scallop0, y0, sin(a0) * rad0 * scallop0)
				var p10 := Vector3(cos(a1) * rad0 * scallop1, y0, sin(a1) * rad0 * scallop1)
				var p11 := Vector3(cos(a1) * rad1 * scallop1, y1, sin(a1) * rad1 * scallop1)
				var p01 := Vector3(cos(a0) * rad1 * scallop0, y1, sin(a0) * rad1 * scallop0)
				_add_quad(st, p00, p01, p11, p10, Vector2(t0, float(s) / radial), Vector2(t1, float(s) / radial), Vector2(t1, float(s + 1) / radial), Vector2(t0, float(s + 1) / radial))
				_add_quad(st, p10, p11, p01, p00, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sweeping multi-feathered Karasu-Tengu wing!
static func create_tengu_wing(side: float = 1.0) -> ArrayMesh:
	var key := "tengu_wing_%d" % int(signf(side))
	return _cached(key, func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Build 5 layered sweeping flight feathers fanning outward & backward
		for f in range(5):
			var ft: float = float(f) / 4.0
			var root_p := Vector3(side * 0.04, 0.08 - ft * 0.24, -0.02)
			var mid_p := Vector3(side * lerpf(0.36, 0.24, ft), lerpf(0.28, -0.18, ft), -0.14 - ft * 0.04)
			var tip_p := Vector3(side * lerpf(0.62, 0.34, ft), lerpf(0.22, -0.44, ft), -0.24 - ft * 0.05)
			var w_vec := Vector3(0.0, -0.075, 0.015)
			_add_quad(st, root_p, root_p + w_vec, mid_p + w_vec, mid_p, Vector2(0, 0), Vector2(0, 1), Vector2(0.5, 1), Vector2(0.5, 0))
			_add_quad(st, mid_p, mid_p + w_vec, tip_p, tip_p + Vector3(0, 0.01, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(1, 1), Vector2(1, 0))
			# Backface for double-sided visibility
			_add_quad(st, mid_p, mid_p + w_vec, root_p + w_vec, root_p, Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0, 1), Vector2(0, 0))
			_add_quad(st, tip_p + Vector3(0, 0.01, 0), tip_p, mid_p + w_vec, mid_p, Vector2(1, 0), Vector2(1, 1), Vector2(0.5, 1), Vector2(0.5, 0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Gently billowing Samurai Sashimono back war-banner cloth.
static func create_war_banner_cloth(width: float = 0.28, height: float = 0.72) -> ArrayMesh:
	return _cached("war_banner_%.2f_%.2f" % [width, height], func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs: int = 8
		for i in range(segs):
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var y0: float = lerpf(height, 0.0, t0)
			var y1: float = lerpf(height, 0.0, t1)
			var wave0: float = sin(t0 * PI * 1.6) * 0.035
			var wave1: float = sin(t1 * PI * 1.6) * 0.035
			var p00 := Vector3(wave0, y0, 0.0)
			var p10 := Vector3(wave0 * 1.6, y0, -width)
			var p01 := Vector3(wave1, y1, 0.0)
			var p11 := Vector3(wave1 * 1.6, y1, -width)
			_add_quad(st, p00, p01, p11, p10, Vector2(0, t0), Vector2(0, t1), Vector2(1, t1), Vector2(1, t0))
			_add_quad(st, p10, p11, p01, p00, Vector2(1, t0), Vector2(1, t1), Vector2(0, t1), Vector2(0, t0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Curved fluttering paper Ofuda talisman seal.
static func create_paper_talisman() -> ArrayMesh:
	return _cached("paper_talisman", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var hw: float = 0.042
		var segs: int = 4
		for i in range(segs):
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var y0: float = lerpf(0.12, -0.12, t0)
			var y1: float = lerpf(0.12, -0.12, t1)
			var z0: float = sin(t0 * PI) * 0.025
			var z1: float = sin(t1 * PI) * 0.025
			var a := Vector3(-hw, y0, z0); var b := Vector3(hw, y0, z0)
			var c := Vector3(hw, y1, z1); var d := Vector3(-hw, y1, z1)
			_add_quad(st, a, d, c, b, Vector2(0, t0), Vector2(0, t1), Vector2(1, t1), Vector2(1, t0))
			_add_quad(st, b, c, d, a, Vector2(1, t0), Vector2(1, t1), Vector2(0, t1), Vector2(0, t0))
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Tapered woven bamboo mountain pack basket (for Plague Crow / Komuso).
static func create_bamboo_basket() -> ArrayMesh:
	return _cached("bamboo_basket", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary] = [
			{"y": -0.22, "rx": 0.11, "rz": 0.09, "oz": 0.0},
			{"y": -0.06, "rx": 0.145, "rz": 0.115, "oz": 0.0},
			{"y": 0.14, "rx": 0.175, "rz": 0.135, "oz": 0.0},
			{"y": 0.22, "rx": 0.185, "rz": 0.142, "oz": 0.0},
		]
		_loft_offset_rings(st, rings, 12, true)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

## Sculpted ribbed Chochin oval paper lantern!
static func create_paper_lantern() -> ArrayMesh:
	return _cached("paper_lantern", func() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings: Array[Dictionary] = [
			{"y": -0.13, "rx": 0.048, "rz": 0.048, "oz": 0.0},
			{"y": -0.09, "rx": 0.092, "rz": 0.092, "oz": 0.0},
			{"y": -0.03, "rx": 0.108, "rz": 0.108, "oz": 0.0},
			{"y": 0.03, "rx": 0.108, "rz": 0.108, "oz": 0.0},
			{"y": 0.09, "rx": 0.092, "rz": 0.092, "oz": 0.0},
			{"y": 0.13, "rx": 0.048, "rz": 0.048, "oz": 0.0},
		]
		_loft_offset_rings(st, rings, 12, true)
		st.generate_normals()
		st.generate_tangents()
		return st.commit()
	)

# ==============================================================================
# INTERNAL GEOMETRY LOFTING HELPERS
# ==============================================================================

static func _add_taper_tube(st: SurfaceTool, centers: Array[Vector3], radii: Array[float], sides: int) -> void:
	var rings: Array[Array] = []
	for i in range(centers.size()):
		var c: Vector3 = centers[i]
		var r: float = radii[i]
		var fwd: Vector3
		if i == 0:
			fwd = (centers[1] - centers[0]).normalized()
		elif i == centers.size() - 1:
			fwd = (centers[i] - centers[i - 1]).normalized()
		else:
			fwd = (centers[i + 1] - centers[i - 1]).normalized()
		if fwd.length_squared() < 0.0001:
			fwd = Vector3.UP
		var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
		var right := fwd.cross(up_ref).normalized()
		var up := right.cross(fwd).normalized()
		var row: Array[Vector3] = []
		for s in range(sides):
			var a: float = float(s) / float(sides) * TAU
			row.append(c + (right * cos(a) + up * sin(a)) * r)
		rings.append(row)
	for i in range(rings.size() - 1):
		var v0: float = float(i) / float(rings.size() - 1)
		var v1: float = float(i + 1) / float(rings.size() - 1)
		for s in range(sides):
			var sn: int = (s + 1) % sides
			var u0: float = float(s) / float(sides)
			var u1: float = float(s + 1) / float(sides)
			# Clockwise outward winding!
			_add_quad(st, rings[i][s], rings[i][sn], rings[i + 1][sn], rings[i + 1][s], Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))

static func _loft_offset_rings(st: SurfaceTool, rings: Array[Dictionary], sides: int, cap_ends: bool) -> void:
	for r in range(rings.size() - 1):
		var r0: Dictionary = rings[r]
		var r1: Dictionary = rings[r + 1]
		var y0: float = float(r0["y"]); var rx0: float = float(r0["rx"]); var rz0: float = float(r0["rz"]); var oz0: float = float(r0.get("oz", 0.0))
		var y1: float = float(r1["y"]); var rx1: float = float(r1["rx"]); var rz1: float = float(r1["rz"]); var oz1: float = float(r1.get("oz", 0.0))
		var v0: float = float(r) / float(rings.size() - 1)
		var v1: float = float(r + 1) / float(rings.size() - 1)
		for s in range(sides):
			var a0: float = float(s) / float(sides) * TAU
			var a1: float = float(s + 1) / float(sides) * TAU
			var p00 := Vector3(sin(a0) * rx0, y0, cos(a0) * rz0 + oz0)
			var p10 := Vector3(sin(a1) * rx0, y0, cos(a1) * rz0 + oz0)
			var p11 := Vector3(sin(a1) * rx1, y1, cos(a1) * rz1 + oz1)
			var p01 := Vector3(sin(a0) * rx1, y1, cos(a0) * rz1 + oz1)
			var u0: float = float(s) / float(sides)
			var u1: float = float(s + 1) / float(sides)
			_add_quad(st, p01, p11, p10, p00, Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0))
	if cap_ends and rings.size() >= 2:
		var top: Dictionary = rings[rings.size() - 1]
		var tc := Vector3(0.0, float(top["y"]), float(top.get("oz", 0.0)))
		var bot: Dictionary = rings[0]
		var bc := Vector3(0.0, float(bot["y"]), float(bot.get("oz", 0.0)))
		for s in range(sides):
			var a0: float = float(s) / float(sides) * TAU
			var a1: float = float(s + 1) / float(sides) * TAU
			var u0: float = float(s) / float(sides)
			var u1: float = float(s + 1) / float(sides)
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tc)
			st.set_uv(Vector2(u1, 1.0)); st.add_vertex(Vector3(sin(a1) * float(top["rx"]), float(top["y"]), cos(a1) * float(top["rz"]) + tc.z))
			st.set_uv(Vector2(u0, 1.0)); st.add_vertex(Vector3(sin(a0) * float(top["rx"]), float(top["y"]), cos(a0) * float(top["rz"]) + tc.z))
			st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(bc)
			st.set_uv(Vector2(u0, 0.0)); st.add_vertex(Vector3(sin(a0) * float(bot["rx"]), float(bot["y"]), cos(a0) * float(bot["rz"]) + bc.z))
			st.set_uv(Vector2(u1, 0.0)); st.add_vertex(Vector3(sin(a1) * float(bot["rx"]), float(bot["y"]), cos(a1) * float(bot["rz"]) + bc.z))

static func _loft_oval_rings(
	st: SurfaceTool,
	rings: Array[Dictionary],
	sides: int,
	cap_ends: bool,
	front_cut_cos: float = 2.0
) -> void:
	for r in range(rings.size() - 1):
		var r0: Dictionary = rings[r]
		var r1: Dictionary = rings[r + 1]
		var y0: float = float(r0["y"]); var rx0: float = float(r0["rx"]); var rz0: float = float(r0["rz"])
		var y1: float = float(r1["y"]); var rx1: float = float(r1["rx"]); var rz1: float = float(r1["rz"])
		for s in range(sides):
			var a0: float = float(s) / float(sides) * TAU
			var a1: float = float(s + 1) / float(sides) * TAU
			if cos(a0) > front_cut_cos and cos(a1) > front_cut_cos:
				continue
			var p00 := Vector3(sin(a0) * rx0, y0, cos(a0) * rz0)
			var p10 := Vector3(sin(a1) * rx0, y0, cos(a1) * rz0)
			var p11 := Vector3(sin(a1) * rx1, y1, cos(a1) * rz1)
			var p01 := Vector3(sin(a0) * rx1, y1, cos(a0) * rz1)
			var u0: float = float(s) / float(sides)
			var u1: float = float(s + 1) / float(sides)
			_add_quad(st, p01, p00, p10, p11, Vector2(u0, 0), Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0))
			if front_cut_cos < 1.0:
				_add_quad(st, p11, p10, p00, p01, Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1), Vector2(u0, 0))
	if cap_ends:
		var top: Dictionary = rings[rings.size() - 1]
		var tc := Vector3(0.0, float(top["y"]), 0.0)
		for s in range(sides):
			var a0: float = float(s) / float(sides) * TAU
			var a1: float = float(s + 1) / float(sides) * TAU
			var u0: float = float(s) / float(sides)
			var u1: float = float(s + 1) / float(sides)
			st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(tc)
			st.set_uv(Vector2(u0, 1.0)); st.add_vertex(Vector3(sin(a0) * float(top["rx"]), float(top["y"]), cos(a0) * float(top["rz"])))
			st.set_uv(Vector2(u1, 1.0)); st.add_vertex(Vector3(sin(a1) * float(top["rx"]), float(top["y"]), cos(a1) * float(top["rz"])))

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
