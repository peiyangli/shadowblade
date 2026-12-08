class_name PlayerInputAdapter
extends RefCounted

## Translates PC keyboard + mouse input into a unified CombatCommand each 60Hz tick.
## Minimal 4-Key Controls (Zero-hold, crisp action design):
##   WASD: camera-aligned movement
##   Left Mouse: Katana slash (with attack-start Perfect Parry window against incoming projectiles/melee!)
##   Right Mouse: Dash / Dodge (along WASD direction, or last facing_dir if stationary; cancels charge!)
##   E: Normal shuriken throw + mid-air 2nd-click trigger (with throw-start deflect window!)
##   Q: Auto-charge shuriken throw (tap to charge & auto-fire at 100%, tap again / dash / melee / E to cancel!)

var last_aim_dir: Vector2 = Vector2(0.0, -1.0)
var last_aim_distance: float = 6.0
var last_ground_cursor: Vector2 = Vector2.ZERO
var last_aim_ground_y: float = 0.0

# First-person arena mode (active when fog_of_war_mode == &"blind_back")
const FP_PITCH_MIN: float = -0.82 # ~-47 deg (look down)
const FP_PITCH_MAX: float = 0.88  # ~+50 deg (look up)
const FP_DEFAULT_PITCH: float = -0.06
const FP_GAMEPAD_TURN_SPEED: float = 2.65
var first_person_mode: bool = false
var fp_yaw: float = 0.0
var fp_pitch: float = FP_DEFAULT_PITCH

# Dual-stick gamepad aim support (auto-switches cleanly between right stick and mouse!)
var using_gamepad_aim: bool = false
var gamepad_aim_deadzone: float = 0.24
var gamepad_aim_distance: float = 7.5
var _last_mouse_screen_pos: Vector2 = Vector2(-9999.0, -9999.0)
var test_gamepad_right_stick: Vector2 = Vector2.ZERO # Test-only injection for automated verification

var _queued_primary: bool = false
var _queued_secondary: bool = false
var _queued_dodge: bool = false
var _queued_legacy_throw: bool = false
var _queued_weapon_slot: int = -1
var _queued_weapon_cycle_delta: int = 0
var _queued_wheel_param_delta: int = 0
var _queued_interact: bool = false
var _queued_hold_katana: int = 0 # 0 = unchanged, 1 = switch to katana, -1 = switch to shuriken
var _queued_hotbar_index: int = -1 # 0..4 physical hotbar key (respects katana_bar_index!)
var _queued_quick_swap: bool = false

# Unified weapon-stance state across both Top-Down & First-Person views (default: Katana at round start!)
var holding_katana: bool = true
var last_ranged_slot: int = 0

func clear_queued() -> void:
	_queued_primary = false
	_queued_secondary = false
	_queued_dodge = false
	_queued_legacy_throw = false
	_queued_weapon_slot = -1
	_queued_hotbar_index = -1
	_queued_weapon_cycle_delta = 0
	_queued_wheel_param_delta = 0
	_queued_interact = false
	_queued_hold_katana = 0
	_queued_quick_swap = false

func reset_for_round(default_katana: bool = true, weapon_slot_count: int = 1) -> void:
	clear_queued()
	last_ranged_slot = 0
	if not default_katana:
		holding_katana = false
		return
	# Default to physical Slot 1 (bar_idx == 0) in the player's sorted hotbar!
	if weapon_slot_count > 0 and AppSettings.get_clamped_katana_bar_index(weapon_slot_count) != 0:
		holding_katana = false
	else:
		holding_katana = true

func apply_hotbar_index(bar_idx: int, weapon_slot_count: int, katana_bar_index: int = -1) -> int:
	if weapon_slot_count <= 0:
		holding_katana = true
		return -1
	var k_idx: int = clampi(
		katana_bar_index if katana_bar_index >= 0 else AppSettings.get_clamped_katana_bar_index(weapon_slot_count),
		0,
		weapon_slot_count
	)
	if bar_idx < 0 or bar_idx > weapon_slot_count:
		return -1
	if bar_idx == k_idx:
		holding_katana = true
		return -1
	holding_katana = false
	var r_slot: int = bar_idx if bar_idx < k_idx else (bar_idx - 1)
	last_ranged_slot = r_slot
	return r_slot

func apply_weapon_switch_now(
	req_katana: int,
	req_slot: int,
	req_quick_swap: bool,
	req_cycle_delta: int,
	active_weapon_slot: int,
	weapon_slot_count: int,
	req_bar_idx: int = -1,
	katana_bar_index: int = -1
) -> int:
	var has_ranged: bool = (weapon_slot_count > 0)
	var out_slot: int = -1
	if not has_ranged:
		holding_katana = true
		return -1
	if req_bar_idx >= 0:
		return apply_hotbar_index(req_bar_idx, weapon_slot_count, katana_bar_index)
	if req_katana == 1:
		holding_katana = true
	elif req_slot >= 0 and req_slot < weapon_slot_count:
		holding_katana = false
		last_ranged_slot = req_slot
		out_slot = req_slot
	elif req_quick_swap:
		if holding_katana:
			holding_katana = false
			last_ranged_slot = clampi(last_ranged_slot, 0, weapon_slot_count - 1)
			out_slot = last_ranged_slot
		else:
			last_ranged_slot = clampi(active_weapon_slot, 0, weapon_slot_count - 1)
			holding_katana = true
	elif req_cycle_delta != 0:
		# Cycle seamlessly across the sorted hotbar (Katana + Shurikens in their exact visual order!)
		var total_choices: int = 1 + weapon_slot_count
		var k_idx: int = clampi(
			katana_bar_index if katana_bar_index >= 0 else AppSettings.get_clamped_katana_bar_index(weapon_slot_count),
			0,
			weapon_slot_count
		)
		var cur_r: int = clampi(active_weapon_slot, 0, weapon_slot_count - 1)
		var cur_bar: int = k_idx if holding_katana else (cur_r if cur_r < k_idx else (cur_r + 1))
		var nxt_bar: int = posmod(cur_bar + req_cycle_delta, total_choices)
		out_slot = apply_hotbar_index(nxt_bar, weapon_slot_count, k_idx)
	return out_slot

## Allows pre-selecting any weapon in the sorted hotbar during READY countdown before round starts!
func handle_ready_weapon_switch(event: InputEvent, ui_blocks_combat: bool, player_actor: NinjaController) -> bool:
	if ui_blocks_combat or player_actor == null:
		return false
	var req_bar: int = -1
	var req_q: bool = false
	var req_d: int = 0
	if InputMap.has_action("weapon_slot_0") and event.is_action_pressed("weapon_slot_0", false):
		req_bar = 0
	elif event.is_action_pressed("weapon_slot_1", false):
		req_bar = 1
	elif event.is_action_pressed("weapon_slot_2", false):
		req_bar = 2
	elif event.is_action_pressed("weapon_slot_3", false):
		req_bar = 3
	elif event.is_action_pressed("weapon_slot_4", false):
		req_bar = 4
	elif InputMap.has_action("quick_swap") and event.is_action_pressed("quick_swap", false):
		req_q = true
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb_idx: MouseButton = (event as InputEventMouseButton).button_index
		if mb_idx == MOUSE_BUTTON_WHEEL_UP or mb_idx == MOUSE_BUTTON_WHEEL_DOWN:
			var p_wid: StringName = player_actor.ranged_weapon.weapon_id if player_actor.ranged_weapon != null else &""
			if (not holding_katana) and WeaponDefinition.has_wheel_param(p_wid):
				var pd: int = 1 if mb_idx == MOUSE_BUTTON_WHEEL_UP else -1
				player_actor.adjust_weapon_param(pd, p_wid)
				return true
			if AppSettings.wheel_switch_enabled:
				req_d = -1 if mb_idx == MOUSE_BUTTON_WHEEL_UP else 1
			else:
				return false
		else:
			return false
	else:
		return false
	var new_slot: int = apply_weapon_switch_now(0, -1, req_q, req_d, player_actor.active_weapon_slot, player_actor.weapon_slots.size(), req_bar)
	if new_slot >= 0 and new_slot != player_actor.active_weapon_slot:
		player_actor.switch_weapon_slot(new_slot, 0, true)
	return true

func set_fp_look_dir_2d(dir_2d: Vector2) -> void:
	var d: Vector2 = dir_2d.normalized() if dir_2d.length_squared() > 0.0001 else Vector2(0.0, -1.0)
	fp_yaw = atan2(-d.x, -d.y)
	fp_pitch = FP_DEFAULT_PITCH
	last_aim_dir = d

func get_fp_forward_2d() -> Vector2:
	return Vector2(-sin(fp_yaw), -cos(fp_yaw)).normalized()

func get_fp_right_2d() -> Vector2:
	return Vector2(cos(fp_yaw), -sin(fp_yaw)).normalized()

func apply_fp_mouse_motion(relative: Vector2) -> void:
	var sens: float = AppSettings.fp_mouse_sensitivity
	fp_yaw = wrapf(fp_yaw - relative.x * sens, -PI, PI)
	fp_pitch = clampf(fp_pitch - relative.y * sens, FP_PITCH_MIN, FP_PITCH_MAX)

func handle_unhandled_input(event: InputEvent, ui_blocks_combat: bool) -> void:
	if ui_blocks_combat:
		return
	if first_person_mode and event is InputEventMouseMotion:
		apply_fp_mouse_motion((event as InputEventMouseMotion).relative)
		return
	if event.is_action_pressed("melee", false):
		_queued_primary = true
	elif event.is_action_pressed("charge_throw", false):
		_queued_secondary = true
	elif event.is_action_pressed("dodge", false):
		_queued_dodge = true
	elif InputMap.has_action("throw_weapon") and event.is_action_pressed("throw_weapon", false):
		_queued_legacy_throw = true
	elif InputMap.has_action("quick_swap") and event.is_action_pressed("quick_swap", false):
		_queued_quick_swap = true
	elif InputMap.has_action("weapon_slot_0") and event.is_action_pressed("weapon_slot_0", false):
		_queued_hotbar_index = 0
		_queued_hold_katana = 0
		_queued_weapon_slot = -1
		_queued_weapon_cycle_delta = 0
		_queued_quick_swap = false
	elif InputMap.has_action("interact") and event.is_action_pressed("interact", false):
		_queued_interact = true
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_F:
		_queued_interact = true
	elif event.is_action_pressed("weapon_slot_1", false):
		_queued_hotbar_index = 1
		_queued_hold_katana = 0
		_queued_weapon_slot = -1
		_queued_weapon_cycle_delta = 0
		_queued_quick_swap = false
	elif event.is_action_pressed("weapon_slot_2", false):
		_queued_hotbar_index = 2
		_queued_hold_katana = 0
		_queued_weapon_slot = -1
		_queued_weapon_cycle_delta = 0
		_queued_quick_swap = false
	elif event.is_action_pressed("weapon_slot_3", false):
		_queued_hotbar_index = 3
		_queued_hold_katana = 0
		_queued_weapon_slot = -1
		_queued_weapon_cycle_delta = 0
		_queued_quick_swap = false
	elif event.is_action_pressed("weapon_slot_4", false):
		_queued_hotbar_index = 4
		_queued_hold_katana = 0
		_queued_weapon_slot = -1
		_queued_weapon_cycle_delta = 0
		_queued_quick_swap = false
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb_idx: MouseButton = (event as InputEventMouseButton).button_index
		if mb_idx == MOUSE_BUTTON_WHEEL_UP:
			_queued_wheel_param_delta += 1
			if AppSettings.wheel_switch_enabled:
				_queued_weapon_cycle_delta = -1
		elif mb_idx == MOUSE_BUTTON_WHEEL_DOWN:
			_queued_wheel_param_delta -= 1
			if AppSettings.wheel_switch_enabled:
				_queued_weapon_cycle_delta = 1

func sample_command(
	player_pos: Vector2,
	camera: Camera3D,
	viewport: Viewport,
	aim_deadzone: float,
	ui_blocks_combat: bool,
	arena: ArenaGeometry = null,
	actors: Array[NinjaController] = [],
	vision_sys: VisionSystem = null,
	active_weapon_slot: int = 0,
	weapon_slot_count: int = 1,
	active_weapon_id: StringName = &""
) -> CombatCommand:
	var cmd := CombatCommand.new()
	if ui_blocks_combat:
		clear_queued()
		cmd.aim = last_aim_dir
		cmd.aim_distance = last_aim_distance
		cmd.aim_world_pos = last_ground_cursor
		cmd.aim_world_y = last_aim_ground_y
		cmd.has_aim_world_pos = true
		return cmd

	# WASD movement mapped to camera horizontal basis (north = -Z up on screen)
	var raw_move := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	)
	if first_person_mode:
		if raw_move.length_squared() > 0.001:
			var fp_right: Vector2 = get_fp_right_2d()
			var fp_fwd: Vector2 = get_fp_forward_2d()
			var wm_fp: Vector2 = fp_right * raw_move.x - fp_fwd * raw_move.y
			if wm_fp.length_squared() > 0.0001:
				cmd.move = wm_fp.normalized()
	elif camera != null and raw_move.length_squared() > 0.001:
		var cam_basis: Basis = camera.global_transform.basis
		var right_3d := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		var fwd_3d := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
		if right_3d.length_squared() < 0.01:
			right_3d = Vector3(1.0, 0.0, 0.0)
		if fwd_3d.length_squared() < 0.01:
			fwd_3d = Vector3(0.0, 0.0, -1.0)
		var world_move_3d: Vector3 = right_3d * raw_move.x - fwd_3d * raw_move.y
		cmd.move = Vector2(world_move_3d.x, world_move_3d.z).normalized()
	elif raw_move.length_squared() > 0.001:
		cmd.move = raw_move.normalized()

	# Check Gamepad Right Stick aiming (seamless switch between dual-stick gamepad and mouse!)
	var rstick := test_gamepad_right_stick
	if rstick.length_squared() < 0.0001:
		var pads: PackedInt32Array = Input.get_connected_joypads()
		if pads.is_empty():
			rstick = Vector2(
				Input.get_joy_axis(0, JOY_AXIS_RIGHT_X),
				Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
			)
		else:
			for pad_id: int in pads:
				var candidate := Vector2(
					Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X),
					Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y)
				)
				if candidate.length_squared() > rstick.length_squared():
					rstick = candidate
	var stick_mag: float = rstick.length()
	var dz_eff: float = AppSettings.gamepad_aim_deadzone

	if first_person_mode:
		if stick_mag >= dz_eff:
			using_gamepad_aim = true
			var dt_sim: float = 1.0 / 60.0
			fp_yaw = wrapf(fp_yaw - rstick.x * FP_GAMEPAD_TURN_SPEED * dt_sim, -PI, PI)
			fp_pitch = clampf(fp_pitch - rstick.y * FP_GAMEPAD_TURN_SPEED * 0.78 * dt_sim, FP_PITCH_MIN, FP_PITCH_MAX)
		else:
			using_gamepad_aim = false
		_sample_first_person_aim(player_pos, camera, viewport, arena, actors, vision_sys)
	else:
		var mouse_moved: bool = false
		var mouse_pos: Vector2 = Vector2.ZERO
		if viewport != null:
			mouse_pos = viewport.get_mouse_position()
			if _last_mouse_screen_pos.x > -9000.0 and mouse_pos.distance_to(_last_mouse_screen_pos) > 3.0:
				mouse_moved = true
			_last_mouse_screen_pos = mouse_pos

		if stick_mag >= dz_eff:
			using_gamepad_aim = true
			var aim_dir_2d: Vector2 = rstick / stick_mag
			if camera != null:
				var cam_b: Basis = camera.global_transform.basis
				var r3 := Vector3(cam_b.x.x, 0.0, cam_b.x.z).normalized()
				var f3 := Vector3(-cam_b.z.x, 0.0, -cam_b.z.z).normalized()
				if r3.length_squared() > 0.01 and f3.length_squared() > 0.01:
					var w3: Vector3 = r3 * aim_dir_2d.x - f3 * aim_dir_2d.y
					var w2 := Vector2(w3.x, w3.z)
					if w2.length_squared() > 0.0001:
						aim_dir_2d = w2.normalized()
			last_aim_dir = aim_dir_2d
			last_aim_distance = clampf(lerpf(3.2, gamepad_aim_distance, clampf((stick_mag - dz_eff) / maxf(0.05, 1.0 - dz_eff), 0.0, 1.0)), 1.5, 14.0)
			last_ground_cursor = player_pos + last_aim_dir * last_aim_distance
			last_aim_ground_y = arena.get_ground_height(last_ground_cursor) if arena != null else 0.0
		elif mouse_moved:
			using_gamepad_aim = false

		# Mouse projection onto 3D elevation terrain (with actor body parallax fix when hovering over an enemy!)
		if not using_gamepad_aim and camera != null and viewport != null:
			var ray_origin: Vector3 = camera.project_ray_origin(mouse_pos)
			var ray_dir: Vector3 = camera.project_ray_normal(mouse_pos)
			var resolved_hit: bool = false
			var hit_xz: Vector2 = last_ground_cursor
			var hit_ground_y: float = last_aim_ground_y

			# Parallax fix on elevated arenas: if mouse ray directly passes through an alive actor's
			# visual body, lock target elevation to that actor's standing ground_y instead of piercing
			# through their chest into the lower ground behind a cliff edge!
			if arena != null and arena.has_elevation() and not actors.is_empty():
				var best_actor_t: float = 1e9
				var best_actor: NinjaController = null
				for a: NinjaController in actors:
					if a == null or not a.is_alive():
						continue
					if vision_sys != null and vision_sys.enabled and not vision_sys.is_actor_visible_to_viewer(a.actor_id):
						continue
					var center_3d := Vector3(a.pos.x, a.pos_y + 0.95, a.pos.y)
					var to_c: Vector3 = center_3d - ray_origin
					var proj_t: float = to_c.dot(ray_dir)
					if proj_t <= 0.0 or proj_t >= best_actor_t:
						continue
					var closest_3d: Vector3 = ray_origin + ray_dir * proj_t
					var dx_c: float = closest_3d.x - a.pos.x
					var dz_c: float = closest_3d.z - a.pos.y
					if dx_c * dx_c + dz_c * dz_c <= 0.56 * 0.56 and closest_3d.y >= a.pos_y - 0.1 and closest_3d.y <= a.pos_y + 1.9:
						best_actor_t = proj_t
						best_actor = a
				if best_actor != null and absf(ray_dir.y) > 0.0001:
					var plane_y: float = best_actor.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
					var t_chest: float = (plane_y - ray_origin.y) / ray_dir.y
					if t_chest > 0.0:
						var hp_c: Vector3 = ray_origin + ray_dir * t_chest
						hit_xz = Vector2(hp_c.x, hp_c.z)
						hit_ground_y = best_actor.pos_y
						resolved_hit = true

			if not resolved_hit:
				if arena != null and arena.has_elevation():
					var g_hit: Dictionary = arena.raycast_ground(ray_origin, ray_dir)
					if bool(g_hit.get("hit", false)):
						hit_xz = g_hit["pos_2d"]
						hit_ground_y = float(g_hit["ground_y"])
						resolved_hit = true
				elif absf(ray_dir.y) > 0.0001:
					var t: float = -ray_origin.y / ray_dir.y
					if t > 0.0:
						var hit_3d: Vector3 = ray_origin + ray_dir * t
						hit_xz = Vector2(hit_3d.x, hit_3d.z)
						hit_ground_y = 0.0
						resolved_hit = true

			if resolved_hit:
				last_ground_cursor = hit_xz
				last_aim_ground_y = hit_ground_y
				var to_cursor: Vector2 = last_ground_cursor - player_pos
				var dist: float = to_cursor.length()
				if dist >= aim_deadzone:
					last_aim_dir = to_cursor / dist
					last_aim_distance = clampf(dist, 1.0, 28.0)

	cmd.aim = last_aim_dir
	cmd.aim_distance = last_aim_distance
	cmd.aim_world_pos = last_ground_cursor
	cmd.aim_world_y = last_aim_ground_y
	cmd.has_aim_world_pos = true
	cmd.use_cursor_curve_aim = true
	cmd.sprint_held = false
	cmd.guard_held = false

	# When holding a wheel-tunable shuriken, mouse wheel adjusts its live parameter instead of cycling weapons!
	var use_wheel_for_param: bool = (
		_queued_wheel_param_delta != 0
		and (not holding_katana)
		and _queued_hotbar_index < 0
		and not _queued_quick_swap
		and active_weapon_id != &""
		and WeaponDefinition.has_wheel_param(active_weapon_id)
	)
	var eff_cycle_delta: int = 0 if use_wheel_for_param else _queued_weapon_cycle_delta
	if use_wheel_for_param:
		cmd.weapon_param_delta = _queued_wheel_param_delta

	# Resolve weapon stance switch first so LMB/RMB in the same tick match the newly chosen weapon!
	var switched_slot: int = apply_weapon_switch_now(
		_queued_hold_katana, _queued_weapon_slot, _queued_quick_swap, eff_cycle_delta,
		active_weapon_slot, weapon_slot_count, _queued_hotbar_index
	)
	if weapon_slot_count <= 0:
		holding_katana = true

	cmd.dodge_pressed = _queued_dodge
	if holding_katana:
		cmd.melee_pressed = _queued_primary
		cmd.melee_charge_pressed = _queued_secondary
		cmd.throw_pressed = _queued_legacy_throw
		cmd.charge_pressed = false
	else:
		cmd.melee_pressed = false
		cmd.melee_charge_pressed = false
		cmd.throw_pressed = _queued_primary or _queued_legacy_throw
		cmd.charge_pressed = _queued_secondary
	cmd.throw_held = false
	cmd.throw_released = false
	cmd.interact_pressed = _queued_interact
	cmd.curve_toggle_pressed = false
	cmd.switch_weapon_slot = switched_slot
	clear_queued()
	return cmd

func _sample_first_person_aim(
	player_pos: Vector2,
	camera: Camera3D,
	viewport: Viewport,
	arena: ArenaGeometry,
	actors: Array[NinjaController],
	vision_sys: VisionSystem
) -> void:
	var fp_fwd: Vector2 = get_fp_forward_2d()
	last_aim_dir = fp_fwd
	var fallback_dist: float = 12.0
	var resolved_dist: float = fallback_dist
	var resolved_y: float = arena.get_ground_height(player_pos) if arena != null else 0.0

	var ray_origin: Vector3 = Vector3(player_pos.x, resolved_y + 1.56, player_pos.y)
	var cos_p: float = cos(fp_pitch)
	var ray_dir: Vector3 = Vector3(-sin(fp_yaw) * cos_p, sin(fp_pitch), -cos(fp_yaw) * cos_p).normalized()
	if camera != null and viewport != null and camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		var center_px: Vector2 = viewport.get_visible_rect().size * 0.5
		if center_px.x > 1.0 and center_px.y > 1.0:
			ray_origin = camera.project_ray_origin(center_px)
			ray_dir = camera.project_ray_normal(center_px)

	# 1. Prioritize visible enemy actor torso along center crosshair ray
	var hit_actor: NinjaController = null
	var best_t: float = 28.0
	for a: NinjaController in actors:
		if a == null or not a.is_alive() or a.actor_id == 1:
			continue
		if vision_sys != null and vision_sys.enabled and not vision_sys.is_actor_visible_to_viewer(a.actor_id):
			continue
		var center_3d := Vector3(a.pos.x, a.pos_y + 1.05, a.pos.y)
		var to_c: Vector3 = center_3d - ray_origin
		var proj_t: float = to_c.dot(ray_dir)
		if proj_t <= 0.35 or proj_t >= best_t:
			continue
		var closest_3d: Vector3 = ray_origin + ray_dir * proj_t
		var dx_c: float = closest_3d.x - a.pos.x
		var dz_c: float = closest_3d.z - a.pos.y
		if dx_c * dx_c + dz_c * dz_c <= 0.62 * 0.62 and closest_3d.y >= a.pos_y - 0.1 and closest_3d.y <= a.pos_y + 1.95:
			best_t = proj_t
			hit_actor = a

	if hit_actor != null:
		resolved_dist = clampf(player_pos.distance_to(hit_actor.pos), 1.5, 28.0)
		resolved_y = hit_actor.pos_y
	else:
		# 2. Ground / elevation raycast when looking downward
		var got_ground: bool = false
		if arena != null and arena.has_elevation() and ray_dir.y < -0.02:
			var g_hit: Dictionary = arena.raycast_ground(ray_origin, ray_dir)
			if bool(g_hit.get("hit", false)):
				var gp: Vector2 = g_hit["pos_2d"]
				resolved_dist = clampf(player_pos.distance_to(gp), 1.5, 28.0)
				resolved_y = float(g_hit["ground_y"])
				got_ground = true
		elif ray_dir.y < -0.02:
			var t_g: float = (resolved_y - ray_origin.y) / ray_dir.y
			if t_g > 0.2 and t_g <= 32.0:
				var hp: Vector3 = ray_origin + ray_dir * t_g
				resolved_dist = clampf(player_pos.distance_to(Vector2(hp.x, hp.z)), 1.5, 28.0)
				got_ground = true
		if not got_ground and arena != null:
			var probe_pt: Vector2 = player_pos + fp_fwd * fallback_dist
			resolved_y = arena.get_ground_height(probe_pt)

	last_aim_distance = resolved_dist
	last_ground_cursor = player_pos + fp_fwd * resolved_dist
	last_aim_ground_y = resolved_y
