class_name FirstPersonViewModel
extends Node3D

## Lightweight stylized Dark Sumi-e First-Person ViewModel attached under GameCamera.
## Strictly presentation-only: visualizes held Katana (4-step combo + Iaijutsu Flash charge/draw)
## and all 12 Shuriken weapons via ShurikenMeshKit without altering any authoritative rules.

var hand_anchor: Node3D
var katana_rig: Node3D
var shuriken_rig: Node3D
var shuriken_mount: Node3D

var _katana_edge_mat: StandardMaterial3D
var _shuriken_glow_mesh: MeshInstance3D
var _shuriken_glow_mat: StandardMaterial3D

var _holding_katana: bool = true
var _equipped_wid: StringName = &""
var _swap_timer: float = 0.0
const SWAP_ANIM_SEC: float = 0.13
var _bob_phase: float = 0.0
var _spin_angle: float = 0.0
var _prev_ammo: int = -1
var _catch_flourish_timer: float = 0.0

func _ready() -> void:
	visible = false
	_build_rig()

func _build_rig() -> void:
	hand_anchor = Node3D.new()
	hand_anchor.name = "HandAnchor"
	add_child(hand_anchor)

	# --- 1. Stylized Dark Sumi-e Katana Rig (Right-Hand) ---
	katana_rig = Node3D.new()
	katana_rig.name = "KatanaRig"
	hand_anchor.add_child(katana_rig)

	var dark_wrap := StandardMaterial3D.new()
	dark_wrap.albedo_color = Color(0.08, 0.09, 0.12, 1.0)
	dark_wrap.roughness = 0.78

	var sleeve_mat := StandardMaterial3D.new()
	sleeve_mat.albedo_color = Color(0.11, 0.13, 0.17, 1.0)
	sleeve_mat.roughness = 0.82

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.86, 0.72, 0.36, 1.0)
	gold_mat.metallic = 0.85
	gold_mat.roughness = 0.28

	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.22, 0.26, 0.32, 1.0)
	steel_mat.metallic = 0.90
	steel_mat.roughness = 0.22

	_katana_edge_mat = StandardMaterial3D.new()
	_katana_edge_mat.albedo_color = Color(0.88, 0.94, 1.0, 1.0)
	_katana_edge_mat.metallic = 0.75
	_katana_edge_mat.roughness = 0.16
	_katana_edge_mat.emission_enabled = true
	_katana_edge_mat.emission = Color(0.70, 0.88, 1.0, 1.0)
	_katana_edge_mat.emission_energy_multiplier = 0.25

	# Forearm sleeve + gauntlet bracer
	var forearm := _add_box(katana_rig, Vector3(0.02, -0.22, 0.12), Vector3(0.085, 0.24, 0.085), sleeve_mat)
	forearm.rotation_degrees = Vector3(24.0, 0.0, -8.0)
	var bracer := _add_box(katana_rig, Vector3(0.015, -0.14, 0.08), Vector3(0.095, 0.08, 0.095), gold_mat)
	bracer.rotation_degrees = Vector3(24.0, 0.0, -8.0)

	# Katana hilt (tsuka), guard (tsuba), spine, luminous edge & tip
	_add_box(katana_rig, Vector3(0.0, -0.04, 0.0), Vector3(0.032, 0.20, 0.038), dark_wrap)
	_add_box(katana_rig, Vector3(0.0, 0.065, 0.0), Vector3(0.095, 0.014, 0.095), gold_mat)
	_add_box(katana_rig, Vector3(0.0, 0.42, 0.006), Vector3(0.014, 0.70, 0.024), steel_mat)
	_add_box(katana_rig, Vector3(0.0, 0.42, -0.010), Vector3(0.008, 0.70, 0.012), _katana_edge_mat)
	var tip := _add_box(katana_rig, Vector3(0.0, 0.79, -0.002), Vector3(0.010, 0.09, 0.018), _katana_edge_mat)
	tip.rotation_degrees = Vector3(12.0, 0.0, 0.0)

	# --- 2. Stylized Shuriken Hand Rig (Reuses ShurikenMeshKit for all 12 weapons!) ---
	shuriken_rig = Node3D.new()
	shuriken_rig.name = "ShurikenRig"
	shuriken_rig.visible = false
	hand_anchor.add_child(shuriken_rig)

	var s_arm := _add_box(shuriken_rig, Vector3(0.04, -0.18, 0.10), Vector3(0.082, 0.22, 0.082), sleeve_mat)
	s_arm.rotation_degrees = Vector3(36.0, -14.0, -12.0)
	var s_bracer := _add_box(shuriken_rig, Vector3(0.03, -0.10, 0.06), Vector3(0.092, 0.065, 0.092), gold_mat)
	s_bracer.rotation_degrees = Vector3(36.0, -14.0, -12.0)

	shuriken_mount = Node3D.new()
	shuriken_mount.name = "ShurikenMount"
	shuriken_mount.position = Vector3(0.0, 0.01, -0.05)
	shuriken_rig.add_child(shuriken_mount)

	_shuriken_glow_mesh = MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.075
	gm.height = 0.15
	_shuriken_glow_mesh.mesh = gm
	_shuriken_glow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shuriken_glow_mat = StandardMaterial3D.new()
	_shuriken_glow_mat.albedo_color = Color(1.0, 0.82, 0.34, 0.0)
	_shuriken_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shuriken_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shuriken_glow_mat.emission_enabled = true
	_shuriken_glow_mat.emission = Color(1.0, 0.82, 0.34, 1.0)
	_shuriken_glow_mesh.material_override = _shuriken_glow_mat
	_shuriken_glow_mesh.visible = false
	shuriken_mount.add_child(_shuriken_glow_mesh)

func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _ensure_shuriken_visual(wdef: WeaponDefinition) -> void:
	var wid: StringName = wdef.weapon_id if wdef != null else &"straight"
	if wid == _equipped_wid and shuriken_mount.get_child_count() > 1:
		return
	_equipped_wid = wid
	for ch: Node in shuriken_mount.get_children():
		if ch != _shuriken_glow_mesh:
			ch.queue_free()
	var col: Color = wdef.accent_color if wdef != null else Color(0.32, 0.84, 0.94, 1.0)
	var w_scale: float = 0.44 if wid == &"heavy" else 0.56
	var model: Node3D = ShurikenMeshKit.build_weapon_node(wid, col, false, false, w_scale)
	model.rotation_degrees = Vector3(72.0, 0.0, 0.0)
	shuriken_mount.add_child(model)

func sync_state(
	active: bool,
	ctrl: NinjaController,
	holding_katana: bool,
	sim_tick: int,
	delta: float
) -> void:
	visible = active and ctrl != null and ctrl.is_alive()
	if not visible:
		return

	if _holding_katana != holding_katana:
		_holding_katana = holding_katana
		_swap_timer = SWAP_ANIM_SEC
	if _swap_timer > 0.0:
		_swap_timer = maxf(0.0, _swap_timer - delta)

	katana_rig.visible = _holding_katana
	shuriken_rig.visible = not _holding_katana

	var spd: float = ctrl.velocity.length()
	if spd > 0.4:
		_bob_phase += delta * clampf(spd * 1.45, 5.0, 12.0)
	else:
		_bob_phase += delta * 1.8

	var bob_x: float = cos(_bob_phase * 0.5) * (0.014 if spd > 0.4 else 0.004)
	var bob_y: float = absf(sin(_bob_phase)) * (0.016 if spd > 0.4 else 0.004)
	var swap_drop: float = (_swap_timer / SWAP_ANIM_SEC) * 0.24
	hand_anchor.position = Vector3(bob_x, -bob_y - swap_drop, 0.0)

	if _holding_katana:
		_animate_katana(ctrl, sim_tick, delta)
	else:
		_animate_shuriken(ctrl, sim_tick, delta)

func _animate_katana(ctrl: NinjaController, sim_tick: int, delta: float) -> void:
	var goal_pos := Vector3(0.34, -0.26, -0.52)
	var goal_rot := Vector3(-16.0, 18.0, 14.0)
	var edge_col := Color(0.72, 0.88, 1.0, 1.0)
	var edge_energy: float = 0.28

	if ctrl.is_melee_charging:
		# Iaijutsu Flash ("居合·一闪") sheathing stance: low-left draw crouch + rising golden-crimson glow!
		var cr: float = ctrl.get_charge_ratio()
		var jitter: float = sin(Time.get_ticks_msec() * 0.065) * 0.006 * cr
		goal_pos = Vector3(-0.22 + jitter, -0.36 - cr * 0.04, -0.44)
		goal_rot = Vector3(28.0, -58.0, -72.0 - cr * 10.0)
		edge_col = Color(1.0, 0.84, 0.30, 1.0).lerp(Color(1.0, 0.38, 0.24, 1.0), cr)
		edge_energy = lerpf(0.8, 3.2, cr)
	elif ctrl.attack_kind == CombatTypes.AttackKind.MELEE and ctrl.state in [
		CombatTypes.ActionState.ATTACK_WINDUP,
		CombatTypes.ActionState.ATTACK_ACTIVE,
		CombatTypes.ActionState.ATTACK_RECOVERY
	]:
		var span: float = maxf(1.0, float(ctrl.state_end_tick - ctrl.state_start_tick))
		var t: float = clampf(float(sim_tick - ctrl.state_start_tick) / span, 0.0, 1.0)
		var step: int = ctrl.melee_combo_step
		var is_active: bool = (ctrl.state == CombatTypes.ActionState.ATTACK_ACTIVE)
		var is_windup: bool = (ctrl.state == CombatTypes.ActionState.ATTACK_WINDUP)
		if step == NinjaController.MELEE_CHARGE_STEP_INDEX:
			# Iaijutsu Flash explosive diagonal upward-right draw slash!
			edge_col = Color(1.0, 0.90, 0.38, 1.0)
			edge_energy = 3.8 if is_active else 1.6
			if is_windup:
				goal_pos = Vector3(-0.26, -0.38, -0.42)
				goal_rot = Vector3(32.0, -64.0, -82.0)
			elif is_active:
				goal_pos = Vector3(0.42, 0.04, -0.68).lerp(Vector3(0.52, 0.14, -0.58), t)
				goal_rot = Vector3(-52.0, 48.0, 62.0)
			else:
				goal_pos = Vector3(0.42, -0.14, -0.54).lerp(Vector3(0.34, -0.26, -0.52), t)
				goal_rot = Vector3(-30.0, 30.0, 32.0).lerp(Vector3(-16.0, 18.0, 14.0), t)
		elif step == 1:
			# Step 2: Backhand horizontal sweep (Left -> Right)
			edge_col = Color(0.68, 0.95, 1.0, 1.0)
			edge_energy = 2.2 if is_active else 0.7
			if is_windup:
				goal_pos = Vector3(-0.22, -0.24, -0.46)
				goal_rot = Vector3(12.0, -52.0, -76.0)
			elif is_active:
				goal_pos = Vector3(0.38, -0.20, -0.62)
				goal_rot = Vector3(-18.0, 56.0, 74.0)
			else:
				goal_pos = Vector3(0.38, -0.22, -0.56).lerp(goal_pos, t)
				goal_rot = Vector3(-18.0, 42.0, 42.0).lerp(goal_rot, t)
		elif step == 2:
			# Step 3: Forward piercing thrust
			edge_col = Color(1.0, 0.92, 0.56, 1.0)
			edge_energy = 2.6 if is_active else 0.8
			if is_windup:
				goal_pos = Vector3(0.24, -0.26, -0.34)
				goal_rot = Vector3(-84.0, 6.0, 0.0)
			elif is_active:
				goal_pos = Vector3(0.14, -0.20, -0.82)
				goal_rot = Vector3(-88.0, 2.0, 0.0)
			else:
				goal_pos = Vector3(0.18, -0.22, -0.66).lerp(goal_pos, t)
				goal_rot = Vector3(-76.0, 8.0, 6.0).lerp(goal_rot, t)
		elif step == 3:
			# Step 4: Crimson-gold wide finisher sweep
			edge_col = Color(1.0, 0.36, 0.24, 1.0)
			edge_energy = 3.2 if is_active else 1.2
			if is_windup:
				goal_pos = Vector3(0.46, -0.06, -0.44)
				goal_rot = Vector3(18.0, 68.0, -48.0)
			elif is_active:
				goal_pos = Vector3(-0.34, -0.26, -0.66)
				goal_rot = Vector3(-28.0, -74.0, 88.0)
			else:
				goal_pos = Vector3(-0.14, -0.26, -0.56).lerp(goal_pos, t)
				goal_rot = Vector3(-20.0, -28.0, 44.0).lerp(goal_rot, t)
		else:
			# Step 1: Diagonal draw slash (Top-Right -> Bottom-Left)
			edge_col = Color(0.92, 0.96, 1.0, 1.0)
			edge_energy = 2.2 if is_active else 0.7
			if is_windup:
				goal_pos = Vector3(0.42, -0.08, -0.46)
				goal_rot = Vector3(14.0, 32.0, -24.0)
			elif is_active:
				goal_pos = Vector3(-0.22, -0.32, -0.64)
				goal_rot = Vector3(-44.0, -46.0, 74.0)
			else:
				goal_pos = Vector3(-0.08, -0.30, -0.56).lerp(goal_pos, t)
				goal_rot = Vector3(-32.0, -20.0, 42.0).lerp(goal_rot, t)

	var k_smooth: float = clampf(delta * 24.0, 0.0, 1.0)
	katana_rig.position = katana_rig.position.lerp(goal_pos, k_smooth)
	katana_rig.rotation_degrees = katana_rig.rotation_degrees.lerp(goal_rot, k_smooth)
	if _katana_edge_mat != null:
		_katana_edge_mat.emission = edge_col
		_katana_edge_mat.emission_energy_multiplier = edge_energy

func _animate_shuriken(ctrl: NinjaController, _sim_tick: int, delta: float) -> void:
	var prev_wid: StringName = _equipped_wid
	_ensure_shuriken_visual(ctrl.ranged_weapon)
	var wid: StringName = _equipped_wid
	var has_ammo: bool = ctrl.ammo > 0
	shuriken_mount.visible = has_ammo

	# Detect boomerang catch flourish when ammo increments on same weapon
	if wid == &"boomerang" and prev_wid == &"boomerang" and _prev_ammo >= 0 and ctrl.ammo > _prev_ammo:
		_catch_flourish_timer = 0.20
	_prev_ammo = ctrl.ammo
	if _catch_flourish_timer > 0.0:
		_catch_flourish_timer = maxf(0.0, _catch_flourish_timer - delta)

	var goal_pos := Vector3(0.28, -0.24, -0.46)
	var goal_rot := Vector3(-6.0, -14.0, 8.0)
	var spin_spd: float = 1.6

	# Weapon-specific FPV ergonomic stance adjustments
	if wid == &"heavy":
		# Tuck large Fuma shuriken slightly lower-right so it never blocks center-right sightline
		goal_pos += Vector3(0.06, -0.08, 0.02)
		goal_rot += Vector3(4.0, -6.0, -8.0)
	elif wid == &"curve":
		# Visually tilt crescent shuriken left/right to match current wrap direction!
		var is_left_wrap: bool = (ctrl.curve_direction == CombatTypes.CurveDirection.RIGHT)
		goal_rot.z += (28.0 if is_left_wrap else -28.0)
		goal_pos.x += (-0.03 if is_left_wrap else 0.03)

	if ctrl.is_charging:
		var cr: float = ctrl.get_charge_ratio()
		var jit: float = sin(Time.get_ticks_msec() * 0.06) * 0.005 * cr
		goal_pos = Vector3(0.32 + jit, -0.20, -0.38 + cr * 0.04)
		goal_rot = Vector3(14.0, -28.0, -18.0 * cr)
		if wid == &"curve":
			var is_left_c: bool = (ctrl.curve_direction == CombatTypes.CurveDirection.RIGHT)
			goal_rot.z = (34.0 if is_left_c else -34.0)
		spin_spd = lerpf(4.0, 18.0, cr)
		if _shuriken_glow_mesh != null and _shuriken_glow_mat != null:
			_shuriken_glow_mesh.visible = has_ammo
			var g_col: Color = Color(1.0, 0.34, 0.24, 0.36) if ctrl.is_fully_charged() else Color(1.0, 0.84, 0.32, 0.26 * cr)
			_shuriken_glow_mat.albedo_color = g_col
			_shuriken_glow_mat.emission = Color(g_col.r, g_col.g, g_col.b, 1.0)
			_shuriken_glow_mat.emission_energy_multiplier = 2.6 if ctrl.is_fully_charged() else 1.4
	else:
		if _shuriken_glow_mesh != null:
			_shuriken_glow_mesh.visible = false
		if wid == &"wire" and (ctrl.is_wire_holding or ctrl.is_grappling):
			# Wire-tug / aerial grapple pull-back stance
			goal_pos = Vector3(0.20, -0.18, -0.34)
			goal_rot = Vector3(22.0, -18.0, 16.0)
			spin_spd = 0.0
		elif _catch_flourish_timer > 0.0:
			# Snappy boomerang catch recoil flourish
			var cf: float = _catch_flourish_timer / 0.20
			goal_pos += Vector3(-0.04 * cf, 0.05 * cf, 0.08 * cf)
			goal_rot += Vector3(18.0 * cf, -20.0 * cf, 24.0 * cf)
			spin_spd = 22.0
		elif ctrl.attack_kind == CombatTypes.AttackKind.THROW and ctrl.state in [
			CombatTypes.ActionState.ATTACK_WINDUP,
			CombatTypes.ActionState.ATTACK_ACTIVE
		]:
			goal_pos = Vector3(0.16, -0.18, -0.66)
			goal_rot = Vector3(-28.0, 22.0, -34.0)
			spin_spd = 14.0

	_spin_angle = fmod(_spin_angle + delta * spin_spd, TAU)
	if shuriken_mount.get_child_count() > 1:
		var wnode: Node3D = shuriken_mount.get_child(1) as Node3D
		if wnode != null:
			wnode.rotation.y = _spin_angle

	var s_smooth: float = clampf(delta * 22.0, 0.0, 1.0)
	shuriken_rig.position = shuriken_rig.position.lerp(goal_pos, s_smooth)
	shuriken_rig.rotation_degrees = shuriken_rig.rotation_degrees.lerp(goal_rot, s_smooth)
