class_name BuildingMeshKit
extends RefCounted

## Procedural Dark Sumi-e 3D architecture & folk-prop builders for Phase 3.
## All models are non-colliding scenic decor_props by design — pair with invisible_collider
## obstacles in the Map Editor whenever solid blocking or ricochet walls are desired.

const ShrineMeshKit := preload("res://scripts/world/shrine_mesh_kit.gd")

static func _mat(col: Color, rough: float = 0.78, metal: float = 0.0, emit: Color = Color.BLACK, emit_e: float = 0.0, double_sided: bool = false) -> StandardMaterial3D:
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

static func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, bevel: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if bevel > 0.001:
		mi.mesh = ShrineMeshKit.create_beveled_box(sz, bevel)
	else:
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func _add_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, segs: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func _shared_arch_mats() -> Dictionary:
	return {
		"vermilion": _mat(Color(0.58, 0.14, 0.12, 1.0), 0.46, 0.08),
		"dark_wood": _mat(Color(0.13, 0.085, 0.068, 1.0), 0.74),
		"warm_wood": _mat(Color(0.28, 0.19, 0.13, 1.0), 0.76),
		"roof": _mat(Color(0.09, 0.105, 0.13, 1.0), 0.62, 0.12),
		"plaster": _mat(Color(0.76, 0.73, 0.66, 1.0), 0.88),
		"stone": _mat(Color(0.24, 0.26, 0.30, 1.0), 0.88),
		"gold": _mat(Color(0.86, 0.70, 0.32, 1.0), 0.34, 0.65),
		"paper_glow": _mat(Color(0.96, 0.86, 0.64, 1.0), 0.68, 0.0, Color(0.95, 0.72, 0.34), 0.72),
		"bamboo": _mat(Color(0.32, 0.42, 0.22, 1.0), 0.68),
		"water": _mat(Color(0.10, 0.28, 0.38, 0.92), 0.15, 0.25),
		"cloth_red": _mat(Color(0.56, 0.12, 0.14, 1.0), 0.76, 0.0, Color.BLACK, 0.0, true),
		"cloth_indigo": _mat(Color(0.12, 0.20, 0.34, 1.0), 0.76, 0.0, Color.BLACK, 0.0, true),
	}

# =============================================================================
# JAPANESE ARCHITECTURE (10 non-colliding modular structures)
# =============================================================================

## 1 & 2. Grand / Small Vermilion Torii Gate (朱红大鸟居 / 庭院小鸟居)
static func build_torii(is_grand: bool) -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	var sc: float = 1.0 if is_grand else 0.68
	var span: float = 4.2 * sc
	var h: float = 4.4 * sc
	var col_r: float = 0.24 * sc

	for sx: float in [-1.0, 1.0]:
		var px: float = sx * (span * 0.5)
		# Dark stone base sleeve (nemaki)
		_add_cyl(root, Vector3(px, 0.38 * sc, 0.0), col_r * 1.24, col_r * 1.38, 0.76 * sc, m["stone"], 10)
		# Vermilion main pillar
		_add_cyl(root, Vector3(px, h * 0.5, 0.0), col_r * 0.92, col_r * 1.05, h, m["vermilion"], 12)
	# Lower tie beam (nuki)
	_add_box(root, Vector3(0.0, h * 0.78, 0.0), Vector3(span + 1.35 * sc, 0.24 * sc, 0.20 * sc), m["vermilion"], 0.02)
	# Center tablet (gakuzuka) with gold trim
	_add_box(root, Vector3(0.0, h * 0.89, 0.0), Vector3(0.46 * sc, 0.68 * sc, 0.24 * sc), m["dark_wood"], 0.02)
	_add_box(root, Vector3(0.0, h * 0.89, 0.0), Vector3(0.32 * sc, 0.52 * sc, 0.27 * sc), m["gold"], 0.01)
	# Curved upturned kasagi lintel
	var kasagi := MeshInstance3D.new()
	kasagi.mesh = ShrineMeshKit.create_torii_kasagi(span + 1.85 * sc, 0.34 * sc, 0.44 * sc, 0.42 * sc)
	kasagi.position = Vector3(0.0, h + 0.08 * sc, 0.0)
	kasagi.material_override = m["roof"]
	root.add_child(kasagi)
	# Vermilion shimaki under-beam
	_add_box(root, Vector3(0.0, h - 0.06 * sc, 0.0), Vector3(span + 1.45 * sc, 0.16 * sc, 0.32 * sc), m["vermilion"], 0.02)
	return root

## 3. Four-Pillar Pavilion / Waterside Gazebo (和风凉亭 / 水榭)
static func build_pavilion() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	# Stepped stone plinth
	_add_box(root, Vector3(0.0, 0.14, 0.0), Vector3(4.2, 0.28, 4.2), m["stone"], 0.04)
	_add_box(root, Vector3(0.0, 0.30, 0.0), Vector3(3.8, 0.08, 3.8), m["warm_wood"], 0.02)
	# 4 corner vermilion columns + low perimeter benches
	for sx: float in [-1.55, 1.55]:
		for sz: float in [-1.55, 1.55]:
			_add_cyl(root, Vector3(sx, 1.65, sz), 0.13, 0.15, 2.7, m["vermilion"], 10)
			_add_box(root, Vector3(sx, 0.38, sz), Vector3(0.34, 0.14, 0.34), m["stone"], 0.02)
	# Top tie beams
	for side: float in [-1.55, 1.55]:
		_add_box(root, Vector3(0.0, 2.92, side), Vector3(3.35, 0.18, 0.16), m["dark_wood"], 0.02)
		_add_box(root, Vector3(side, 2.92, 0.0), Vector3(0.16, 0.18, 3.35), m["dark_wood"], 0.02)
	# Sweeping curved hip roof + golden finial
	var roof := MeshInstance3D.new()
	roof.mesh = ShrineMeshKit.create_curved_roof(5.2, 5.2, 1.45, 0.72, 0.34, 0.18)
	roof.position = Vector3(0.0, 3.02, 0.0)
	roof.material_override = m["roof"]
	root.add_child(roof)
	_add_cyl(root, Vector3(0.0, 4.62, 0.0), 0.04, 0.18, 0.38, m["gold"], 8)
	return root

## 4. Traditional Machiya Townhouse (和风町屋)
static func build_machiya_house() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	# Stone foundation
	_add_box(root, Vector3(0.0, 0.16, 0.0), Vector3(5.4, 0.32, 4.0), m["stone"], 0.04)
	# Main timber & plaster walls
	_add_box(root, Vector3(0.0, 1.65, 0.0), Vector3(5.0, 2.7, 3.6), m["plaster"], 0.02)
	# Dark timber lower wainscoting & corner posts
	_add_box(root, Vector3(0.0, 0.86, 0.0), Vector3(5.08, 1.12, 3.68), m["dark_wood"], 0.02)
	for sx: float in [-2.48, 0.0, 2.48]:
		for sz: float in [-1.78, 1.78]:
			_add_box(root, Vector3(sx, 1.65, sz), Vector3(0.18, 2.74, 0.18), m["dark_wood"])
	# Warm backlit shoji windows on front & back facades
	for fz: float in [-1.81, 1.81]:
		for wx: float in [-1.24, 1.24]:
			_add_box(root, Vector3(wx, 1.92, fz), Vector3(1.52, 0.92, 0.06), m["paper_glow"])
			_add_box(root, Vector3(wx, 1.92, fz), Vector3(0.06, 0.96, 0.09), m["dark_wood"])
			_add_box(root, Vector3(wx, 1.92, fz), Vector3(1.56, 0.06, 0.09), m["dark_wood"])
	# Sweeping tiled gable roof + lower front eave awning
	var main_roof := MeshInstance3D.new()
	main_roof.mesh = ShrineMeshKit.create_curved_roof(6.6, 5.2, 1.55, 0.78, 0.28, 0.16)
	main_roof.position = Vector3(0.0, 3.02, 0.0)
	main_roof.material_override = m["roof"]
	root.add_child(main_roof)
	var eave := MeshInstance3D.new()
	eave.mesh = ShrineMeshKit.create_curved_roof(5.4, 1.25, 0.36, 0.85, 0.12, 0.08)
	eave.position = Vector3(0.0, 1.48, 2.25)
	eave.material_override = m["roof"]
	root.add_child(eave)
	return root

## 5. Serene Tea House (幽雅茶室)
static func build_tea_house() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	# Raised timber engawa veranda
	_add_box(root, Vector3(0.0, 0.18, 0.0), Vector3(4.2, 0.36, 3.4), m["warm_wood"], 0.03)
	# Compact plaster & cedar cabin
	_add_box(root, Vector3(0.0, 1.38, -0.15), Vector3(3.4, 2.05, 2.5), m["plaster"], 0.02)
	_add_box(root, Vector3(0.0, 1.32, 1.12), Vector3(2.2, 1.65, 0.06), m["paper_glow"])
	for kx: float in [-1.1, -0.36, 0.36, 1.1]:
		_add_box(root, Vector3(kx, 1.32, 1.14), Vector3(0.06, 1.70, 0.08), m["dark_wood"])
	for ky: float in [0.95, 1.52, 2.12]:
		_add_box(root, Vector3(0.0, ky, 1.14), Vector3(2.26, 0.06, 0.08), m["dark_wood"])
	# Veranda front support posts
	for sx: float in [-1.92, 1.92]:
		_add_cyl(root, Vector3(sx, 1.38, 1.52), 0.08, 0.09, 2.1, m["dark_wood"], 8)
	var roof := MeshInstance3D.new()
	roof.mesh = ShrineMeshKit.create_curved_roof(5.2, 4.4, 1.18, 0.76, 0.26, 0.14)
	roof.position = Vector3(0.0, 2.42, 0.05)
	roof.material_override = m["roof"]
	root.add_child(roof)
	return root

## 6. Two-Tier Watchtower / Keep Turret (天守望楼 / 哨塔)
static func build_watchtower() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	# Battered masonry base
	_add_box(root, Vector3(0.0, 0.65, 0.0), Vector3(3.6, 1.30, 3.6), m["stone"], 0.08)
	# First tier body
	_add_box(root, Vector3(0.0, 2.25, 0.0), Vector3(3.1, 1.90, 3.1), m["plaster"], 0.03)
	_add_box(root, Vector3(0.0, 1.75, 0.0), Vector3(3.18, 0.90, 3.18), m["dark_wood"], 0.02)
	var roof1 := MeshInstance3D.new()
	roof1.mesh = ShrineMeshKit.create_curved_roof(4.5, 4.5, 0.85, 0.78, 0.24, 0.14)
	roof1.position = Vector3(0.0, 3.15, 0.0)
	roof1.material_override = m["roof"]
	root.add_child(roof1)
	# Upper lookout gallery with warm lantern windows
	_add_box(root, Vector3(0.0, 4.45, 0.0), Vector3(2.25, 1.50, 2.25), m["dark_wood"], 0.02)
	_add_box(root, Vector3(0.0, 4.55, 0.0), Vector3(2.30, 0.68, 1.45), m["paper_glow"])
	_add_box(root, Vector3(0.0, 4.55, 0.0), Vector3(1.45, 0.68, 2.30), m["paper_glow"])
	# Top sweeping castle roof + twin golden shachihoko ridge accents
	var roof2 := MeshInstance3D.new()
	roof2.mesh = ShrineMeshKit.create_curved_roof(3.6, 3.6, 1.15, 0.74, 0.30, 0.16)
	roof2.position = Vector3(0.0, 5.20, 0.0)
	roof2.material_override = m["roof"]
	root.add_child(roof2)
	for sx: float in [-0.55, 0.55]:
		_add_box(root, Vector3(sx, 6.45, 0.0), Vector3(0.16, 0.34, 0.16), m["gold"], 0.02)
	return root

## 7. Small Shrine Sanctuary Hall (神社小祠堂)
static func build_shrine_hall() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	# Stone foundation + front entry steps
	_add_box(root, Vector3(0.0, 0.26, 0.0), Vector3(3.8, 0.52, 3.2), m["stone"], 0.04)
	_add_box(root, Vector3(0.0, 0.14, 1.82), Vector3(1.6, 0.28, 0.55), m["stone"], 0.02)
	# Sanctuary body & vermilion veranda columns
	_add_box(root, Vector3(0.0, 1.55, -0.25), Vector3(2.8, 2.05, 2.0), m["dark_wood"], 0.02)
	_add_box(root, Vector3(0.0, 1.48, 0.77), Vector3(1.35, 1.55, 0.06), m["paper_glow"])
	for sx: float in [-1.55, 1.55]:
		_add_cyl(root, Vector3(sx, 1.58, 1.25), 0.11, 0.12, 2.15, m["vermilion"], 10)
	# Offering box (saisen-bako)
	_add_box(root, Vector3(0.0, 0.82, 1.18), Vector3(0.95, 0.56, 0.45), m["warm_wood"], 0.02)
	_add_box(root, Vector3(0.0, 1.12, 1.18), Vector3(0.88, 0.05, 0.38), m["gold"])
	# Sweeping shrine roof with golden ridge beam
	var roof := MeshInstance3D.new()
	roof.mesh = ShrineMeshKit.create_curved_roof(4.9, 4.3, 1.35, 0.74, 0.32, 0.18)
	roof.position = Vector3(0.0, 2.62, 0.05)
	roof.material_override = m["roof"]
	root.add_child(roof)
	_add_box(root, Vector3(0.0, 4.02, 0.05), Vector3(2.4, 0.14, 0.18), m["gold"], 0.02)
	return root

## 8. Traditional Plaster & Tile Courtyard Wall (土塀瓦顶围墙)
static func build_dobei_wall() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	_add_box(root, Vector3(0.0, 0.24, 0.0), Vector3(4.0, 0.48, 0.62), m["stone"], 0.03)
	_add_box(root, Vector3(0.0, 1.22, 0.0), Vector3(3.92, 1.52, 0.46), m["plaster"], 0.02)
	for px: float in [-1.92, 0.0, 1.92]:
		_add_box(root, Vector3(px, 1.22, 0.0), Vector3(0.16, 1.56, 0.52), m["dark_wood"])
	var roof := MeshInstance3D.new()
	roof.mesh = ShrineMeshKit.create_curved_roof(4.35, 1.05, 0.38, 0.84, 0.12, 0.08)
	roof.position = Vector3(0.0, 2.00, 0.0)
	roof.material_override = m["roof"]
	root.add_child(roof)
	return root

## 9. L-Corner Courtyard Wall (土塀转角墙)
static func build_dobei_corner() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	# Arm along +X
	_add_box(root, Vector3(1.1, 0.24, 0.0), Vector3(2.6, 0.48, 0.62), m["stone"], 0.03)
	_add_box(root, Vector3(1.1, 1.22, 0.0), Vector3(2.5, 1.52, 0.46), m["plaster"], 0.02)
	var r1 := MeshInstance3D.new()
	r1.mesh = ShrineMeshKit.create_curved_roof(2.9, 1.05, 0.38, 0.84, 0.12, 0.08)
	r1.position = Vector3(1.1, 2.00, 0.0)
	r1.material_override = m["roof"]
	root.add_child(r1)
	# Arm along +Z
	_add_box(root, Vector3(0.0, 0.24, 1.1), Vector3(0.62, 0.48, 2.6), m["stone"], 0.03)
	_add_box(root, Vector3(0.0, 1.22, 1.1), Vector3(0.46, 1.52, 2.5), m["plaster"], 0.02)
	var r2 := MeshInstance3D.new()
	r2.mesh = ShrineMeshKit.create_curved_roof(2.9, 1.05, 0.38, 0.84, 0.12, 0.08)
	r2.position = Vector3(0.0, 2.00, 1.1)
	r2.rotation.y = PI * 0.5
	r2.material_override = m["roof"]
	root.add_child(r2)
	# Corner dark wood post
	_add_box(root, Vector3(0.0, 1.15, 0.0), Vector3(0.58, 2.08, 0.58), m["dark_wood"], 0.02)
	return root

## 10. Garden Bamboo Fence (和风竹篱笆)
static func build_bamboo_fence() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	for px: float in [-1.6, 0.0, 1.6]:
		_add_cyl(root, Vector3(px, 0.68, 0.0), 0.065, 0.075, 1.36, m["dark_wood"], 8)
	for bi in range(13):
		var bx: float = lerpf(-1.52, 1.52, float(bi) / 12.0)
		_add_cyl(root, Vector3(bx, 0.62, 0.0), 0.032, 0.036, 1.22, m["bamboo"], 6)
	for hy: float in [0.32, 0.96]:
		var rail := _add_cyl(root, Vector3(0.0, hy, 0.05), 0.035, 0.035, 3.3, m["bamboo"], 6)
		rail.rotation.z = PI * 0.5
	return root

# =============================================================================
# FOLK & MARKETPLACE SCENIC PROPS (6 non-colliding atmospheric builders)
# =============================================================================

## 11. Chozuya Water Purification Basin Pavilion (手水舍)
static func build_chozuya() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	# Carved stone water trough + shimmering water surface
	_add_box(root, Vector3(0.0, 0.42, 0.0), Vector3(1.55, 0.84, 0.96), m["stone"], 0.04)
	_add_box(root, Vector3(0.0, 0.82, 0.0), Vector3(1.28, 0.06, 0.70), m["water"])
	# Bamboo spout pipe
	var spout := _add_cyl(root, Vector3(0.0, 1.02, -0.35), 0.04, 0.04, 1.35, m["bamboo"], 6)
	spout.rotation.z = PI * 0.5
	# 4 slim wooden canopy posts + pitched roof
	for sx: float in [-1.15, 1.15]:
		for sz: float in [-0.85, 0.85]:
			_add_cyl(root, Vector3(sx, 1.18, sz), 0.075, 0.085, 2.36, m["dark_wood"], 8)
	var roof := MeshInstance3D.new()
	roof.mesh = ShrineMeshKit.create_curved_roof(3.2, 2.5, 0.82, 0.78, 0.22, 0.12)
	roof.position = Vector3(0.0, 2.38, 0.0)
	roof.material_override = m["roof"]
	root.add_child(roof)
	return root

## 12. Ema Prayer Plaque Rack (神社绘马架)
static func build_ema_rack() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	for sx: float in [-1.05, 1.05]:
		_add_box(root, Vector3(sx, 1.02, 0.0), Vector3(0.12, 2.04, 0.14), m["dark_wood"])
		_add_box(root, Vector3(sx, 0.08, 0.0), Vector3(0.24, 0.16, 0.62), m["dark_wood"])
	for ry: float in [0.92, 1.38]:
		_add_box(root, Vector3(0.0, ry, 0.0), Vector3(2.08, 0.06, 0.06), m["dark_wood"])
		for pi in range(6):
			var px: float = lerpf(-0.82, 0.82, float(pi) / 5.0)
			_add_box(root, Vector3(px, ry - 0.14, 0.03), Vector3(0.22, 0.18, 0.03), m["paper_glow"])
	var roof := MeshInstance3D.new()
	roof.mesh = ShrineMeshKit.create_curved_roof(2.75, 1.05, 0.36, 0.84, 0.12, 0.08)
	roof.position = Vector3(0.0, 2.02, 0.0)
	roof.material_override = m["roof"]
	root.add_child(roof)
	return root

## 13. Jizo Wayside Stone Shrine (地藏石龛)
static func build_jizo_shrine() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	_add_box(root, Vector3(0.0, 0.16, 0.0), Vector3(1.15, 0.32, 0.95), m["stone"], 0.03)
	# Small Jizo stone figure + vermilion bib
	_add_cyl(root, Vector3(0.0, 0.56, 0.0), 0.15, 0.20, 0.48, m["stone"], 8)
	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.15
	hs.height = 0.30
	head.mesh = hs
	head.position = Vector3(0.0, 0.92, 0.0)
	head.material_override = m["stone"]
	root.add_child(head)
	_add_box(root, Vector3(0.0, 0.72, 0.13), Vector3(0.24, 0.18, 0.08), m["vermilion"], 0.01)
	# Timber shelter posts & pitched shingle roof
	for sx: float in [-0.46, 0.46]:
		for sz: float in [-0.36, 0.36]:
			_add_box(root, Vector3(sx, 0.82, sz), Vector3(0.07, 1.05, 0.07), m["dark_wood"])
	var roof := MeshInstance3D.new()
	roof.mesh = ShrineMeshKit.create_curved_roof(1.55, 1.30, 0.46, 0.78, 0.16, 0.09)
	roof.position = Vector3(0.0, 1.35, 0.0)
	roof.material_override = m["roof"]
	root.add_child(roof)
	return root

## 14. Sengoku War Banner (战国旗幡)
static func build_war_banner(seed_val: int) -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	var cloth_mat: Material = m["cloth_red"] if (seed_val % 2 == 0) else m["cloth_indigo"]
	# Stone pole base + tall lacquer pole + top crossbar
	_add_cyl(root, Vector3(0.0, 0.14, 0.0), 0.22, 0.28, 0.28, m["stone"], 8)
	_add_cyl(root, Vector3(0.0, 1.85, 0.0), 0.038, 0.052, 3.55, m["dark_wood"], 8)
	_add_cyl(root, Vector3(0.0, 3.66, 0.0), 0.02, 0.08, 0.26, m["gold"], 6)
	var bar := _add_cyl(root, Vector3(0.45, 3.35, 0.0), 0.026, 0.026, 0.92, m["dark_wood"], 6)
	bar.rotation.z = PI * 0.5
	# Hanging banner cloth + golden clan mon stripe
	_add_box(root, Vector3(0.46, 2.28, 0.0), Vector3(0.82, 2.08, 0.03), cloth_mat)
	_add_box(root, Vector3(0.46, 2.62, 0.0), Vector3(0.42, 0.42, 0.045), m["gold"])
	return root

## 15. Harbor Crates & Sake Barrels (酒桶货箱堆)
static func build_crate_barrel_stack(seed_val: int) -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1515
	# Main wooden crate + angled top crate
	_add_box(root, Vector3(-0.34, 0.42, 0.0), Vector3(0.88, 0.84, 0.88), m["warm_wood"], 0.03)
	_add_box(root, Vector3(-0.34, 0.42, 0.0), Vector3(0.92, 0.10, 0.92), m["dark_wood"])
	var top_c := _add_box(root, Vector3(-0.30, 1.14, 0.04), Vector3(0.62, 0.60, 0.62), m["warm_wood"], 0.02)
	top_c.rotation.y = rng.randf_range(-0.45, 0.45)
	# Two sake barrels with dark iron hoops
	for bp: Vector2 in [Vector2(0.48, 0.26), Vector2(0.42, -0.44)]:
		_add_cyl(root, Vector3(bp.x, 0.44, bp.y), 0.30, 0.32, 0.88, m["warm_wood"], 10)
		_add_cyl(root, Vector3(bp.x, 0.22, bp.y), 0.33, 0.33, 0.07, m["dark_wood"], 10)
		_add_cyl(root, Vector3(bp.x, 0.66, bp.y), 0.32, 0.32, 0.07, m["dark_wood"], 10)
	return root

## 16. Night Harbor Wooden Skiff Boat (夜港小渔船)
static func build_wooden_boat() -> Node3D:
	var m: Dictionary = _shared_arch_mats()
	var root := Node3D.new()
	# Hull floor + tapered bow & stern
	_add_box(root, Vector3(0.0, 0.16, 0.0), Vector3(1.28, 0.26, 2.8), m["warm_wood"], 0.05)
	var bow := _add_box(root, Vector3(0.0, 0.30, -1.68), Vector3(0.84, 0.34, 0.92), m["dark_wood"], 0.06)
	bow.rotation.x = 0.26
	var stern := _add_box(root, Vector3(0.0, 0.28, 1.62), Vector3(0.96, 0.32, 0.80), m["dark_wood"], 0.05)
	stern.rotation.x = -0.22
	# Side gunwales & thwarts (seats)
	for sx: float in [-0.60, 0.60]:
		_add_box(root, Vector3(sx, 0.40, 0.0), Vector3(0.10, 0.28, 3.0), m["dark_wood"], 0.02)
	for tz: float in [-0.75, 0.65]:
		_add_box(root, Vector3(0.0, 0.38, tz), Vector3(1.16, 0.08, 0.28), m["warm_wood"])
	# Bow hanging warm paper lantern on curved pole
	_add_cyl(root, Vector3(0.0, 0.92, -1.85), 0.03, 0.04, 1.12, m["dark_wood"], 6)
	_add_cyl(root, Vector3(0.0, 1.38, -2.02), 0.14, 0.14, 0.32, m["paper_glow"], 8)
	return root
