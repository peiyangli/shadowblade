class_name NatureMeshKit
extends RefCounted

## Procedural Dark Sumi-e 3D mesh builders for Phase 2 vegetation, trees, and garden rocks.
## Every builder accepts a deterministic seed_val so repeated placements look organic & unique.

const ShrineMeshKit := preload("res://scripts/world/shrine_mesh_kit.gd")

static func _make_mat(col: Color, rough: float = 0.85, metal: float = 0.0, emit: Color = Color.BLACK, emit_e: float = 0.0, double_sided: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.001:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# =============================================================================
# TREES & VEGETATION (10 non-colliding dark sumi-e botanical builders)
# =============================================================================

## 1. Ancient Japanese Black Pine (苍劲古松): gnarled dark trunk + layered cloud-pad dark pine needles.
static func build_ancient_pine(seed_val: int, bark_mat: Material) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 101
	var root := Node3D.new()
	var needle_dark := _make_mat(Color(0.07, 0.19, 0.14, 1.0), 0.88)
	var needle_mid := _make_mat(Color(0.11, 0.27, 0.19, 1.0), 0.84)

	var lean := Vector2(rng.randf_range(-0.75, 0.75), rng.randf_range(-0.65, 0.65))
	var trunk_h: float = rng.randf_range(2.9, 3.6)
	var trunk := MeshInstance3D.new()
	trunk.mesh = ShrineMeshKit.create_bent_branch(0.34, 0.12, trunk_h, lean, 6, 8)
	trunk.material_override = bark_mat
	root.add_child(trunk)

	var branch_cnt: int = rng.randi_range(4, 6)
	for bi in range(branch_cnt):
		var frac: float = lerpf(0.48, 0.96, float(bi) / float(maxi(1, branch_cnt - 1)))
		var ang: float = float(bi) * 2.39996 + rng.randf_range(-0.35, 0.35)
		var reach: float = lerpf(1.65, 0.85, frac) * rng.randf_range(0.85, 1.18)
		var base_p := Vector3(lean.x * frac * frac, trunk_h * frac, lean.y * frac * frac)
		var dir2 := Vector2(cos(ang), sin(ang))

		var limb := MeshInstance3D.new()
		limb.mesh = ShrineMeshKit.create_bent_branch(0.11, 0.04, reach, dir2 * 0.25, 4, 6)
		limb.position = base_p
		limb.rotation = Vector3(dir2.y * 1.18, 0.0, -dir2.x * 1.18)
		limb.material_override = bark_mat
		root.add_child(limb)

		var pad_p := base_p + Vector3(dir2.x * reach * 0.85, 0.22, dir2.y * reach * 0.85)
		var pad := MeshInstance3D.new()
		pad.mesh = ShrineMeshKit.create_garden_rock(reach * 0.68, 0.30, reach * 0.58, seed_val + bi * 31)
		pad.position = pad_p
		pad.material_override = needle_mid if (bi % 2 == 0) else needle_dark
		root.add_child(pad)

	var crown := MeshInstance3D.new()
	crown.mesh = ShrineMeshKit.create_garden_rock(1.35, 0.42, 1.25, seed_val + 777)
	crown.position = Vector3(lean.x, trunk_h + 0.18, lean.y)
	crown.material_override = needle_mid
	root.add_child(crown)
	return root

## 2. Golden Autumn Ginkgo (金秋银杏): upright columnar trunk + luminous golden canopy tiers.
static func build_golden_ginkgo(seed_val: int, bark_mat: Material) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 202
	var root := Node3D.new()
	var gold_deep := _make_mat(Color(0.76, 0.56, 0.12, 1.0), 0.72, 0.0, Color(0.65, 0.46, 0.08), 0.14)
	var gold_hi := _make_mat(Color(0.94, 0.76, 0.20, 1.0), 0.66, 0.0, Color(0.85, 0.64, 0.14), 0.22)

	var h: float = rng.randf_range(3.2, 4.0)
	var lean := Vector2(rng.randf_range(-0.28, 0.28), rng.randf_range(-0.28, 0.28))
	var trunk := MeshInstance3D.new()
	trunk.mesh = ShrineMeshKit.create_bent_branch(0.28, 0.10, h, lean, 5, 7)
	trunk.material_override = bark_mat
	root.add_child(trunk)

	for ti in range(4):
		var frac: float = lerpf(0.52, 1.02, float(ti) / 3.0)
		var r_tier: float = lerpf(1.45, 0.75, float(ti) / 3.0) * rng.randf_range(0.9, 1.12)
		var puff := MeshInstance3D.new()
		puff.mesh = ShrineMeshKit.create_garden_rock(r_tier, 0.58, r_tier * rng.randf_range(0.88, 1.12), seed_val + ti * 53)
		puff.position = Vector3(
			lean.x * frac + rng.randf_range(-0.25, 0.25),
			h * frac,
			lean.y * frac + rng.randf_range(-0.25, 0.25)
		)
		puff.material_override = gold_hi if (ti >= 2) else gold_deep
		root.add_child(puff)
	return root

## 3. Grand Sakura Tree (落樱大树): gracefully leaning trunk + billowing blush-pink blossom clouds.
static func build_sakura_tree(seed_val: int, bark_mat: Material) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 303
	var root := Node3D.new()
	var pink_deep := _make_mat(Color(0.84, 0.44, 0.56, 1.0), 0.72, 0.0, Color(0.66, 0.30, 0.42), 0.14)
	var pink_soft := _make_mat(Color(0.97, 0.74, 0.82, 1.0), 0.66, 0.0, Color(0.88, 0.58, 0.68), 0.22)

	var h: float = rng.randf_range(2.8, 3.5)
	var lean := Vector2(rng.randf_range(-0.65, 0.65), rng.randf_range(-0.55, 0.55))
	var trunk := MeshInstance3D.new()
	trunk.mesh = ShrineMeshKit.create_bent_branch(0.32, 0.13, h, lean, 6, 8)
	trunk.material_override = bark_mat
	root.add_child(trunk)

	for ci in range(5):
		var a: float = float(ci) * 1.256 + rng.randf_range(-0.25, 0.25)
		var dist: float = rng.randf_range(0.7, 1.45)
		var cloud := MeshInstance3D.new()
		cloud.mesh = ShrineMeshKit.create_garden_rock(rng.randf_range(0.85, 1.25), rng.randf_range(0.42, 0.62), rng.randf_range(0.80, 1.20), seed_val + ci * 41)
		cloud.position = Vector3(lean.x + cos(a) * dist, h + rng.randf_range(-0.35, 0.40), lean.y + sin(a) * dist)
		cloud.material_override = pink_soft if (ci % 2 == 0) else pink_deep
		root.add_child(cloud)
	return root

## 4. Dead Gnarled Ink Tree (枯藤古木): stark leafless twisted branches for desolate battlefields.
static func build_dead_gnarled_tree(seed_val: int, bark_mat: Material) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 404
	var root := Node3D.new()
	var charred_mat := _make_mat(Color(0.11, 0.09, 0.085, 1.0), 0.92)
	var use_mat: Material = charred_mat if (seed_val % 2 == 0) else bark_mat

	var h: float = rng.randf_range(2.6, 3.5)
	var lean := Vector2(rng.randf_range(-0.75, 0.75), rng.randf_range(-0.75, 0.75))
	var trunk := MeshInstance3D.new()
	trunk.mesh = ShrineMeshKit.create_bent_branch(0.30, 0.07, h, lean, 6, 7)
	trunk.material_override = use_mat
	root.add_child(trunk)

	for bi in range(5):
		var frac: float = lerpf(0.45, 0.88, float(bi) / 4.0)
		var a: float = float(bi) * 1.42 + rng.randf_range(-0.3, 0.3)
		var b_len: float = rng.randf_range(1.1, 1.9)
		var dir2 := Vector2(cos(a), sin(a))
		var limb := MeshInstance3D.new()
		limb.mesh = ShrineMeshKit.create_bent_branch(0.09, 0.025, b_len, dir2 * 0.45, 5, 6)
		limb.position = Vector3(lean.x * frac * frac, h * frac, lean.y * frac * frac)
		limb.rotation = Vector3(dir2.y * 0.95, 0.0, -dir2.x * 0.95)
		limb.material_override = use_mat
		root.add_child(limb)
	return root

## 5. Tall Bamboo Cluster (翠竹高林): slender segmented green culms with airy foliage tufts.
static func build_bamboo_cluster_tall(seed_val: int) -> Node3D:
	var stalk_mat := _make_mat(Color(0.14, 0.36, 0.22, 1.0), 0.46)
	var node_mat := _make_mat(Color(0.26, 0.48, 0.30, 1.0), 0.54)
	var leaf_dark := _make_mat(Color(0.12, 0.32, 0.20, 1.0), 0.78, 0.0, Color.BLACK, 0.0, true)
	var leaf_bright := _make_mat(Color(0.22, 0.50, 0.32, 1.0), 0.72, 0.0, Color.BLACK, 0.0, true)
	return ShrineMeshKit.build_bamboo_clump(stalk_mat, node_mat, leaf_dark, leaf_bright, seed_val, 0.85)

## 6. Trimmed Tea Bush (修剪茶灌木): multi-lobe dark evergreen garden shrub.
static func build_tea_bush(seed_val: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 606
	var root := Node3D.new()
	var dark_g := _make_mat(Color(0.08, 0.22, 0.14, 1.0), 0.88)
	var mid_g := _make_mat(Color(0.14, 0.32, 0.20, 1.0), 0.82)

	var main_b := MeshInstance3D.new()
	main_b.mesh = ShrineMeshKit.create_garden_rock(0.95, 0.62, 0.88, seed_val + 11)
	main_b.position = Vector3(0.0, 0.42, 0.0)
	main_b.material_override = dark_g
	root.add_child(main_b)

	for si in range(3):
		var a: float = float(si) * 2.1 + rng.randf_range(-0.3, 0.3)
		var lobe := MeshInstance3D.new()
		lobe.mesh = ShrineMeshKit.create_garden_rock(0.55, 0.42, 0.52, seed_val + 23 + si * 19)
		lobe.position = Vector3(cos(a) * 0.55, 0.32, sin(a) * 0.55)
		lobe.material_override = mid_g if (si % 2 == 0) else dark_g
		root.add_child(lobe)
	return root

## 7. Forest Fern Cluster (幽谷蕨丛): radiating arched dark-jade fern fronds.
static func build_fern_cluster(seed_val: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 707
	var root := Node3D.new()
	var frond_mat := _make_mat(Color(0.12, 0.32, 0.20, 1.0), 0.78, 0.0, Color.BLACK, 0.0, true)
	var frond_mesh := BoxMesh.new()
	frond_mesh.size = Vector3(0.24, 0.03, 0.92)

	var cnt: int = rng.randi_range(6, 9)
	for fi in range(cnt):
		var a: float = (float(fi) / float(cnt)) * TAU + rng.randf_range(-0.22, 0.22)
		var piv := Node3D.new()
		piv.rotation.y = a
		piv.rotation.x = rng.randf_range(-0.42, -0.18)
		var mi := MeshInstance3D.new()
		mi.mesh = frond_mesh
		mi.position = Vector3(0.0, 0.14, 0.46)
		mi.material_override = frond_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piv.add_child(mi)
		root.add_child(piv)
	return root

## 8. Moss Tuft Patch (青苔草甸): organic low-relief moss mound with subtle grass blades.
static func build_moss_tuft(seed_val: int) -> Node3D:
	var root := Node3D.new()
	var moss_mat := _make_mat(Color(0.14, 0.28, 0.17, 1.0), 0.94)
	var mi := MeshInstance3D.new()
	mi.mesh = ShrineMeshKit.create_garden_rock(0.95, 0.16, 0.85, seed_val + 808)
	mi.position = Vector3(0.0, 0.04, 0.0)
	mi.material_override = moss_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root

## 9. Lotus Water Cluster (水面荷叶莲花): floating lily pads & soft glowing lotus blossoms.
static func build_lotus_cluster(seed_val: int) -> Node3D:
	var pad_mat := _make_mat(Color(0.12, 0.34, 0.20, 1.0), 0.68)
	var petal_mat := _make_mat(Color(0.94, 0.62, 0.72, 1.0), 0.56, 0.0, Color(0.72, 0.34, 0.46), 0.25)
	var glow_mat := _make_mat(Color(0.98, 0.82, 0.44, 1.0), 0.40, 0.0, Color(0.96, 0.74, 0.32), 0.85)
	var timber_mat := _make_mat(Color(0.16, 0.10, 0.08, 1.0), 0.76)
	return ShrineMeshKit.build_lotus_pond_decor(Vector2(2.6, 2.6), pad_mat, petal_mat, glow_mat, timber_mat, seed_val)

## 10. Withered Autumn Reeds (残秋枯茅): wind-bent pale straw tufts.
static func build_withered_reeds(seed_val: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1010
	var root := Node3D.new()
	var straw_mat := _make_mat(Color(0.56, 0.48, 0.34, 1.0), 0.88, 0.0, Color.BLACK, 0.0, true)
	var blade := BoxMesh.new()
	blade.size = Vector3(0.06, 1.05, 0.03)
	for bi in range(9):
		var a: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(0.05, 0.55)
		var mi := MeshInstance3D.new()
		mi.mesh = blade
		mi.position = Vector3(cos(a) * r, 0.48, sin(a) * r)
		mi.rotation = Vector3(rng.randf_range(-0.32, 0.32), a, rng.randf_range(-0.28, 0.28))
		mi.material_override = straw_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root

# =============================================================================
# ROCKS & KARESANSUI STONE SCULPTURES (10 non-colliding stone builders)
# =============================================================================

## 11. Mossy Boulder (青苔巨岩): weathered charcoal rock crowned with organic moss cap.
static func build_moss_boulder(seed_val: int) -> Node3D:
	var root := Node3D.new()
	var rock_mat := _make_mat(Color(0.20, 0.23, 0.26, 1.0), 0.92)
	var moss_mat := _make_mat(Color(0.14, 0.30, 0.18, 1.0), 0.90)
	var base := MeshInstance3D.new()
	base.mesh = ShrineMeshKit.create_garden_rock(1.25, 0.95, 1.10, seed_val + 111)
	base.position = Vector3(0.0, 0.45, 0.0)
	base.material_override = rock_mat
	root.add_child(base)
	var cap := MeshInstance3D.new()
	cap.mesh = ShrineMeshKit.create_garden_rock(0.92, 0.30, 0.80, seed_val + 222)
	cap.position = Vector3(0.04, 0.96, -0.02)
	cap.material_override = moss_mat
	root.add_child(cap)
	return root

## 12. Obsidian Spire (黑曜棱石): sharp faceted dark-volcanic monolith with subtle sheen.
static func build_obsidian_spire(seed_val: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1212
	var root := Node3D.new()
	var obs_mat := _make_mat(Color(0.07, 0.08, 0.11, 1.0), 0.26, 0.42, Color(0.12, 0.16, 0.24), 0.14)
	var main_s := MeshInstance3D.new()
	main_s.mesh = ShrineMeshKit.create_garden_rock(0.68, 1.95, 0.62, seed_val + 12)
	main_s.position = Vector3(0.0, 1.15, 0.0)
	main_s.rotation = Vector3(rng.randf_range(-0.10, 0.10), 0.0, rng.randf_range(-0.10, 0.10))
	main_s.material_override = obs_mat
	root.add_child(main_s)
	var side_s := MeshInstance3D.new()
	side_s.mesh = ShrineMeshKit.create_garden_rock(0.45, 1.15, 0.42, seed_val + 34)
	side_s.position = Vector3(0.52, 0.65, 0.24)
	side_s.rotation = Vector3(0.12, 0.8, -0.18)
	side_s.material_override = obs_mat
	root.add_child(side_s)
	return root

## 13. Layered Crag (层叠岩壁): horizontal stratified cliff rock tiers.
static func build_layered_crag(seed_val: int) -> Node3D:
	var root := Node3D.new()
	var mat_a := _make_mat(Color(0.24, 0.24, 0.27, 1.0), 0.92)
	var mat_b := _make_mat(Color(0.18, 0.19, 0.22, 1.0), 0.94)
	for li in range(3):
		var sc: float = lerpf(1.0, 0.66, float(li) / 2.0)
		var tier := MeshInstance3D.new()
		tier.mesh = ShrineMeshKit.create_garden_rock(1.45 * sc, 0.48, 0.95 * sc, seed_val + li * 47)
		tier.position = Vector3(float(li - 1) * 0.18, 0.30 + float(li) * 0.56, 0.0)
		tier.material_override = mat_a if (li % 2 == 0) else mat_b
		root.add_child(tier)
	return root

## 14. Twin Peaks Rockery (双峰假山): classical ink-painting primary + secondary peak composition.
static func build_twin_peaks_rock(seed_val: int) -> Node3D:
	var root := Node3D.new()
	var rock_mat := _make_mat(Color(0.22, 0.24, 0.28, 1.0), 0.90)
	var p1 := MeshInstance3D.new()
	p1.mesh = ShrineMeshKit.create_garden_rock(0.95, 1.75, 0.85, seed_val + 141)
	p1.position = Vector3(-0.45, 0.95, 0.0)
	p1.material_override = rock_mat
	root.add_child(p1)
	var p2 := MeshInstance3D.new()
	p2.mesh = ShrineMeshKit.create_garden_rock(0.75, 1.15, 0.72, seed_val + 142)
	p2.position = Vector3(0.68, 0.60, 0.22)
	p2.material_override = rock_mat
	root.add_child(p2)
	return root

## 15. Standing Karesansui Stone (枯山水立石): tall slender zen focal rock.
static func build_standing_stone(seed_val: int) -> Node3D:
	var root := Node3D.new()
	var rock_mat := _make_mat(Color(0.28, 0.30, 0.34, 1.0), 0.88)
	var st := MeshInstance3D.new()
	st.mesh = ShrineMeshKit.create_garden_rock(0.55, 1.45, 0.48, seed_val + 151)
	st.position = Vector3(0.0, 0.82, 0.0)
	st.material_override = rock_mat
	root.add_child(st)
	return root

## 16. Flat Reclining Boulder (枯山水卧石): wide, low-profile zen stone.
static func build_flat_boulder(seed_val: int) -> Node3D:
	var root := Node3D.new()
	var rock_mat := _make_mat(Color(0.27, 0.29, 0.32, 1.0), 0.90)
	var st := MeshInstance3D.new()
	st.mesh = ShrineMeshKit.create_garden_rock(1.35, 0.42, 0.95, seed_val + 161)
	st.position = Vector3(0.0, 0.22, 0.0)
	st.material_override = rock_mat
	root.add_child(st)
	return root

## 17. Natural Rock Cluster (乱石堆): central boulder flanked by 4 scattered stones.
static func build_rock_cluster(seed_val: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1717
	var root := Node3D.new()
	var rock_mat := _make_mat(Color(0.23, 0.25, 0.28, 1.0), 0.92)
	var main_r := MeshInstance3D.new()
	main_r.mesh = ShrineMeshKit.create_garden_rock(0.82, 0.62, 0.74, seed_val + 17)
	main_r.position = Vector3(0.0, 0.32, 0.0)
	main_r.material_override = rock_mat
	root.add_child(main_r)
	for si in range(4):
		var a: float = float(si) * 1.62 + rng.randf_range(-0.3, 0.3)
		var d: float = rng.randf_range(0.65, 1.15)
		var sub := MeshInstance3D.new()
		sub.mesh = ShrineMeshKit.create_garden_rock(rng.randf_range(0.28, 0.48), rng.randf_range(0.20, 0.38), rng.randf_range(0.26, 0.44), seed_val + 71 + si * 19)
		sub.position = Vector3(cos(a) * d, 0.16, sin(a) * d)
		sub.rotation.y = a
		sub.material_override = rock_mat
		root.add_child(sub)
	return root

## 18. Gravel Pebble Pile (碎石砾群): low scattered ground pebbles.
static func build_gravel_pile(seed_val: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1818
	var root := Node3D.new()
	var peb_mat := _make_mat(Color(0.30, 0.32, 0.35, 1.0), 0.94)
	for pi in range(6):
		var a: float = rng.randf_range(0.0, TAU)
		var d: float = rng.randf_range(0.10, 0.85)
		var p := MeshInstance3D.new()
		p.mesh = ShrineMeshKit.create_garden_rock(rng.randf_range(0.14, 0.26), rng.randf_range(0.08, 0.14), rng.randf_range(0.14, 0.24), seed_val + pi * 29)
		p.position = Vector3(cos(a) * d, 0.05, sin(a) * d)
		p.material_override = peb_mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(p)
	return root

## 19. Stepping Stones (汀步踏脚石): 3 flat beveled slate garden footpath pavers.
static func build_stepping_stones(seed_val: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1919
	var root := Node3D.new()
	var slate_mat := _make_mat(Color(0.32, 0.35, 0.39, 1.0), 0.84)
	var offsets: Array[Vector2] = [Vector2(-0.72, -0.18), Vector2(0.0, 0.14), Vector2(0.74, -0.10)]
	for si in range(offsets.size()):
		var off: Vector2 = offsets[si]
		var slab := MeshInstance3D.new()
		slab.mesh = ShrineMeshKit.create_beveled_box(Vector3(rng.randf_range(0.52, 0.68), 0.08, rng.randf_range(0.46, 0.60)), 0.03)
		slab.position = Vector3(off.x, 0.04, off.y)
		slab.rotation.y = rng.randf_range(-0.35, 0.35)
		slab.material_override = slate_mat
		slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(slab)
	return root

## 20. Weathered Stone Stele (风化石碑): ancient inscribed monument on stepped plinth.
static func build_stone_stele(seed_val: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 2020
	var root := Node3D.new()
	var stone_mat := _make_mat(Color(0.26, 0.28, 0.31, 1.0), 0.88)
	var rune_mat := _make_mat(Color(0.78, 0.68, 0.42, 1.0), 0.50, 0.20, Color(0.68, 0.56, 0.28), 0.25)

	var base := MeshInstance3D.new()
	base.mesh = ShrineMeshKit.create_beveled_box(Vector3(0.92, 0.24, 0.56), 0.04)
	base.position = Vector3(0.0, 0.12, 0.0)
	base.material_override = stone_mat
	root.add_child(base)

	var slab := MeshInstance3D.new()
	slab.mesh = ShrineMeshKit.create_beveled_box(Vector3(0.64, 1.68, 0.24), 0.05)
	slab.position = Vector3(0.0, 1.04, 0.0)
	slab.rotation.z = rng.randf_range(-0.04, 0.04)
	slab.material_override = stone_mat
	root.add_child(slab)

	var crest := MeshInstance3D.new()
	crest.mesh = ShrineMeshKit.create_beveled_box(Vector3(0.20, 0.82, 0.26), 0.02)
	crest.position = Vector3(0.0, 1.12, 0.0)
	crest.material_override = rune_mat
	root.add_child(crest)
	return root
