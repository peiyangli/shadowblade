class_name MenuDioramaBuilder
extends Node3D

## Dedicated, lightweight Dark Sumi-e 3D scene built exclusively for the Main Menu.
## Completely decoupled from battle ArenaBuilder maps so the Main Menu boots fast,
## never rebuilds when browsing maps/factions in the lobby, and only reloads when
## returning from an active battle arena.

const TEX_STONE_ALBEDO := "res://assets/textures/floor_stone_albedo.png"
const TEX_ALTAR := "res://assets/textures/altar_crescent.png"
const TEX_MAPLE_LEAF := "res://assets/textures/maple_leaf.png"

var lantern_lights: Array[OmniLight3D] = []
var maple_particles: GPUParticles3D
var _moon_orb: MeshInstance3D
var _altar_mat: StandardMaterial3D
var _time: float = 0.0

func _ready() -> void:
	build_diorama()

func build_diorama() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.free()
	lantern_lights.clear()
	maple_particles = null
	_moon_orb = null
	_altar_mat = null

	_build_environment_and_lights()
	_build_moonlit_terrace()
	_build_scenic_props()
	_build_falling_petals()

func _build_environment_and_lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.032, 0.042, 0.068)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.36, 0.54)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.055, 0.072, 0.112)
	env.fog_density = 0.012

	var we := WorldEnvironment.new()
	we.name = "MenuWorldEnvironment"
	we.environment = env
	add_child(we)

	var moon_light := DirectionalLight3D.new()
	moon_light.name = "MenuMoonLight"
	moon_light.light_color = Color(0.76, 0.85, 1.0)
	moon_light.light_energy = 1.48
	moon_light.shadow_enabled = true
	moon_light.shadow_blur = 1.6
	moon_light.rotation_degrees = Vector3(-46.0, 28.0, 0.0)
	add_child(moon_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.name = "MenuRimLight"
	rim_light.light_color = Color(0.95, 0.42, 0.28)
	rim_light.light_energy = 0.38
	rim_light.shadow_enabled = false
	rim_light.rotation_degrees = Vector3(-24.0, -142.0, 0.0)
	add_child(rim_light)

func _build_moonlit_terrace() -> void:
	# Vast dark ink sea / cliff void underneath
	var abyss := MeshInstance3D.new()
	abyss.name = "InkAbyssFloor"
	var ap := PlaneMesh.new()
	ap.size = Vector2(96.0, 96.0)
	abyss.mesh = ap
	abyss.position = Vector3(0.0, -0.45, 0.0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.028, 0.036, 0.056)
	amat.roughness = 0.94
	abyss.material_override = amat
	add_child(abyss)

	# Octagonal raised basalt courtyard terrace (offset slightly right to frame beside left menu curtain)
	var terrace := MeshInstance3D.new()
	terrace.name = "MenuTerrace"
	var tmesh := CylinderMesh.new()
	tmesh.top_radius = 9.2
	tmesh.bottom_radius = 9.8
	tmesh.height = 0.50
	tmesh.radial_segments = 8
	terrace.mesh = tmesh
	terrace.position = Vector3(2.2, -0.25, 0.2)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.18, 0.21, 0.26)
	tmat.roughness = 0.78
	tmat.metallic = 0.08
	if ResourceLoader.exists(TEX_STONE_ALBEDO):
		tmat.albedo_texture = load(TEX_STONE_ALBEDO)
		tmat.uv1_scale = Vector3(4.0, 4.0, 1.0)
	terrace.material_override = tmat
	add_child(terrace)

	# Gold lacquer octagonal curb ring
	var rim := MeshInstance3D.new()
	rim.name = "TerraceGoldRim"
	var rmesh := TorusMesh.new()
	rmesh.inner_radius = 8.85
	rmesh.outer_radius = 9.15
	rmesh.rings = 8
	rmesh.ring_segments = 6
	rim.mesh = rmesh
	rim.position = Vector3(2.2, 0.02, 0.2)
	rim.scale = Vector3(1.0, 0.28, 1.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.68, 0.56, 0.32)
	rmat.metallic = 0.45
	rmat.roughness = 0.42
	rim.material_override = rmat
	add_child(rim)

	# Crescent emblem inlaid on terrace center
	if ResourceLoader.exists(TEX_ALTAR):
		var decal := MeshInstance3D.new()
		decal.name = "CrescentEmblem"
		var dp := PlaneMesh.new()
		dp.size = Vector2(5.4, 5.4)
		decal.mesh = dp
		decal.position = Vector3(2.2, 0.025, 0.2)
		_altar_mat = StandardMaterial3D.new()
		_altar_mat.albedo_texture = load(TEX_ALTAR)
		_altar_mat.albedo_color = Color(0.88, 0.76, 0.50, 0.72)
		_altar_mat.emission_enabled = true
		_altar_mat.emission = Color(0.72, 0.58, 0.34)
		_altar_mat.emission_energy_multiplier = 0.65
		_altar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_altar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		decal.material_override = _altar_mat
		add_child(decal)

func _build_scenic_props() -> void:
	# Iconic Vermilion Myojin Torii framing the back-right of the terrace
	var torii: Node3D = _build_torii_gate()
	torii.name = "MenuTorii"
	torii.position = Vector3(3.6, 0.0, -5.8)
	torii.rotation_degrees = Vector3(0.0, -14.0, 0.0)
	torii.scale = Vector3(1.08, 1.08, 1.08)
	add_child(torii)

	# Stylized red maple trees framing the silhouette
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.14, 0.11, 0.11)
	trunk_mat.roughness = 0.90
	var f_dark := _make_maple_foliage_mat(Color(0.38, 0.08, 0.09))
	var f_mid := _make_maple_foliage_mat(Color(0.64, 0.15, 0.13))
	var f_bright := _make_maple_foliage_mat(Color(0.84, 0.24, 0.17))

	var maple_r: Node3D = ShrineMeshKit.build_stylized_maple_tree(trunk_mat, f_dark, f_mid, f_bright, null, 101, 1.15)
	maple_r.name = "MenuMapleRight"
	maple_r.position = Vector3(8.6, 0.0, -3.2)
	maple_r.rotation_degrees = Vector3(0.0, -25.0, 0.0)
	add_child(maple_r)

	var maple_l: Node3D = ShrineMeshKit.build_stylized_maple_tree(trunk_mat, f_dark, f_mid, f_bright, null, 207, 0.95)
	maple_l.name = "MenuMapleBackLeft"
	maple_l.position = Vector3(-3.8, 0.0, -6.4)
	maple_l.rotation_degrees = Vector3(0.0, 38.0, 0.0)
	add_child(maple_l)

	# Two warm flickering stone lanterns flanking the terrace
	var lantern_positions: Array[Vector3] = [
		Vector3(-1.4, 0.0, -3.6),
		Vector3(6.8, 0.0, 2.6),
	]
	for i in range(lantern_positions.size()):
		var lan: Node3D = _build_stone_lantern()
		lan.name = "MenuLantern_%d" % i
		lan.position = lantern_positions[i]
		add_child(lan)
		var omni := OmniLight3D.new()
		omni.light_color = Color(1.0, 0.64, 0.28)
		omni.light_energy = 2.4
		omni.omni_range = 7.5
		omni.position = lantern_positions[i] + Vector3(0.0, 1.65, 0.0)
		add_child(omni)
		lantern_lights.append(omni)

	# Distant pale crescent moon sphere in upper-right sky
	_moon_orb = MeshInstance3D.new()
	_moon_orb.name = "DistantMoon"
	var sm := SphereMesh.new()
	sm.radius = 2.8
	sm.height = 5.6
	_moon_orb.mesh = sm
	_moon_orb.position = Vector3(11.5, 9.5, -18.0)
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.96, 0.92, 0.80)
	mmat.emission_enabled = true
	mmat.emission = Color(0.95, 0.88, 0.72)
	mmat.emission_energy_multiplier = 1.6
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_moon_orb.material_override = mmat
	add_child(_moon_orb)

func _make_maple_foliage_mat(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.82
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var f_tex := "res://assets/textures/maple_cluster.png"
	if ResourceLoader.exists(f_tex):
		m.albedo_texture = load(f_tex)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.42
	return m

func _build_torii_gate() -> Node3D:
	var root := Node3D.new()
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.62, 0.14, 0.11)
	red_mat.roughness = 0.62
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.09, 0.10, 0.12)
	dark_mat.roughness = 0.75

	for sx: float in [-2.35, 2.35]:
		var base := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.34; bm.bottom_radius = 0.40; bm.height = 0.75
		base.mesh = bm
		base.position = Vector3(sx, 0.375, 0.0)
		base.material_override = dark_mat
		root.add_child(base)

		var col := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.24; cm.bottom_radius = 0.29; cm.height = 4.6
		col.mesh = cm
		col.position = Vector3(sx, 2.6, 0.0)
		col.material_override = red_mat
		root.add_child(col)

	var kasagi := MeshInstance3D.new()
	kasagi.mesh = ShrineMeshKit.create_torii_kasagi(6.8, 0.38, 0.56, 0.48)
	kasagi.position = Vector3(0.0, 4.95, 0.0)
	kasagi.material_override = dark_mat
	root.add_child(kasagi)

	var nuki := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(5.6, 0.26, 0.28)
	nuki.mesh = nm
	nuki.position = Vector3(0.0, 4.05, 0.0)
	nuki.material_override = red_mat
	root.add_child(nuki)

	var plaque := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.55, 0.72, 0.14)
	plaque.mesh = pm
	plaque.position = Vector3(0.0, 4.48, 0.0)
	plaque.material_override = dark_mat
	root.add_child(plaque)
	return root

func _build_stone_lantern() -> Node3D:
	var root := Node3D.new()
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.24, 0.26, 0.30)
	stone_mat.roughness = 0.88
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.78, 0.44)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.66, 0.26)
	glow_mat.emission_energy_multiplier = 2.4

	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.16; pm.bottom_radius = 0.24; pm.height = 1.25
	post.mesh = pm
	post.position = Vector3(0.0, 0.625, 0.0)
	post.material_override = stone_mat
	root.add_child(post)

	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.44, 0.42)
	box.mesh = bm
	box.position = Vector3(0.0, 1.48, 0.0)
	box.material_override = glow_mat
	root.add_child(box)

	var cap := MeshInstance3D.new()
	cap.mesh = ShrineMeshKit.create_hex_lantern_cap(0.56, 0.40)
	cap.position = Vector3(0.0, 1.72, 0.0)
	cap.material_override = stone_mat
	root.add_child(cap)
	return root

func _build_falling_petals() -> void:
	maple_particles = GPUParticles3D.new()
	maple_particles.name = "MenuMaplePetals"
	maple_particles.amount = 36
	maple_particles.lifetime = 6.5
	maple_particles.position = Vector3(3.0, 7.5, -1.0)

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(9.0, 1.5, 7.0)
	pmat.direction = Vector3(-0.35, -1.0, 0.18)
	pmat.spread = 22.0
	pmat.initial_velocity_min = 0.8
	pmat.initial_velocity_max = 1.6
	pmat.gravity = Vector3(-0.18, -0.35, 0.08)
	pmat.angular_velocity_min = -90.0
	pmat.angular_velocity_max = 90.0
	pmat.scale_min = 0.14
	pmat.scale_max = 0.28
	maple_particles.process_material = pmat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_color = Color(0.88, 0.22, 0.18, 0.92)
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ResourceLoader.exists(TEX_MAPLE_LEAF):
		qmat.albedo_texture = load(TEX_MAPLE_LEAF)
	quad.material = qmat
	maple_particles.draw_pass_1 = quad
	add_child(maple_particles)

func _process(delta: float) -> void:
	_time += delta
	for i in range(lantern_lights.size()):
		var l: OmniLight3D = lantern_lights[i]
		if is_instance_valid(l):
			l.light_energy = 2.25 + 0.32 * sin(_time * 4.2 + float(i) * 1.9) + 0.12 * sin(_time * 9.7 + float(i))
	if _altar_mat != null:
		_altar_mat.emission_energy_multiplier = 0.58 + 0.14 * sin(_time * 1.6)
