class_name ProjectileSystem
extends RefCounted

## Authoritative projectile, smoke cloud, and pickup recovery system for all 11 Shadow Blade weapons:
## straight, curve, ricochet, boomerang, spread, wire, split, pincer, heavy, delay, smoke.

class ProjectileData:
	var attack_id: int = 0
	var weapon_id: StringName = &"straight"
	var original_shooter_id: int = 0
	var current_owner_id: int = 0
	var owner_team_id: int = 0 # 0 = free-for-all; >0 skips friendly fire against teammates (never blocks self-ricochet!)
	var pos: Vector2 = Vector2.ZERO
	var prev_pos: Vector2 = Vector2.ZERO
	var pos_y: float = 1.0
	var prev_pos_y: float = 1.0
	var slope_y: float = 0.0 # vertical dz/dh per meter of horizontal travel (clamped to [-1.0, 1.0] = +/-45 deg)
	var dir: Vector2 = Vector2(0.0, 1.0)
	var speed: float = 20.0
	var radius: float = 0.08
	var base_flight_radius: float = 0.08
	var radius_scale: float = 1.0
	var remaining_distance: float = 24.0
	var max_distance: float = 24.0
	var block_stamina_cost_override: float = -1.0
	var can_be_parry_reflected: bool = true
	var unblockable: bool = false
	var is_charged: bool = false

	# Curve & pincer state
	var curve_direction: int = 1 # -1 left, +1 right
	var curve_angular_speed_rad: float = 0.0
	var curve_ticks_remaining: int = 0
	var pincer_figure8: bool = false
	var pincer_flip_ticks: int = 0

	# Volley grouping (spread / pincer sibling perfect parry grace)
	var volley_group_id: int = 0
	var volley_angle_offset_rad: float = 0.0

	# Ricochet & parry state
	var wall_bounces_remaining: int = 0
	var bounce_count: int = 0
	var parry_count: int = 0
	var ricochet_speed_gain: float = 1.0
	var ricochet_max_speed: float = 26.0
	var has_left_owner: bool = false
	var defer_move_until_tick: int = 0
	var alive: bool = true

	# Boomerang state (0=outbound, 1=hover, 2=return)
	var is_boomerang: bool = false
	var boomerang_phase: int = 0
	var boomerang_hover_ticks: int = 0
	var boomerang_return_speed: float = 15.5
	var boomerang_saw_radius: float = 0.08
	var boomerang_curve_rad_per_sec: float = 0.0 # Scroll-wheel elliptical arc curvature (0 = classic straight return)

	# Wire tether state (0=outbound, 1=anchored waiting click, 2=reeling back)
	var is_wire: bool = false
	var wire_phase: int = 0
	var wire_reel_speed: float = 23.0

	# Split state
	var is_split: bool = false
	var is_split_child: bool = false
	var split_child_speed: float = 20.0
	var split_child_distance: float = 6.5
	var split_star_rays: int = 2
	var split_angle_deg: float = 90.0 # Scroll-wheel split spread angle (60 / 90 / 120 deg)

	# Delayed dash state (0=deploying, 1=hovering telegraph, 2=dashing)
	var is_delayed: bool = false
	var delay_phase: int = 0
	var delay_hover_ticks: int = 0
	var delay_dash_speed: float = 27.0
	var delay_dash_dist: float = 18.0
	var delay_lock_dir: Vector2 = Vector2(0.0, 1.0)

	# Heavy Fuma Sawblade state (accelerates, crushes light projectiles, buzzsaw lingers 0.55s!)
	var is_heavy_saw: bool = false
	var heavy_max_speed: float = 16.5
	var heavy_saw_linger_ticks: int = 0
	var heavy_saw_active: bool = false

	# Smoke trail mist payload (leaves expanding smoke puffs along flight path!)
	var smoke_radius: float = 0.0
	var smoke_start_radius: float = 0.55
	var smoke_trail_spacing: float = 1.45
	var smoke_trail_accum: float = 0.0
	var smoke_duration_ticks: int = 0
	var smoke_speed_mult: float = 1.30
	var smoke_parry_bonus_ticks: int = 12

	# Lobbed AOE Impact state (high-arc throw over low obstacles -> ground impact shockwave!)
	var is_lob_aoe: bool = false
	var lob_start_pos: Vector2 = Vector2.ZERO
	var lob_target_pos: Vector2 = Vector2.ZERO
	var lob_start_y: float = 1.0
	var lob_target_y: float = 0.0
	var lob_total_ticks: int = 30
	var lob_elapsed_ticks: int = 0
	var lob_arc_height: float = 4.2
	var lob_current_y: float = 1.0
	var blast_radius: float = 0.0
	var charged_shrapnel_count: int = 0
	var charged_shrapnel_speed: float = 18.0
	var charged_shrapnel_distance: float = 3.8

	# Trail & bounce history
	var trail_points: Array[Vector2] = []
	var trail_heights: Array[float] = []
	var bounce_points: Array[Vector2] = []

class PickupData:
	var pickup_id: int = 0
	var weapon_id: StringName = &"straight"
	var pos: Vector2 = Vector2.ZERO
	var spawn_tick: int = 0
	var expire_tick: int = -1
	var alive: bool = true

class SmokeCloudData:
	var smoke_id: int = 0
	var owner_id: int = 0
	var pos: Vector2 = Vector2.ZERO
	var pos_y: float = 0.0
	var start_radius: float = 0.55
	var max_radius: float = 2.05
	var radius: float = 0.55
	var speed_mult: float = 1.30
	var parry_bonus_ticks: int = 12
	var spawn_tick: int = 0
	var expire_tick: int = 0
	var alive: bool = true

var tuning: CombatTuning
var friendly_fire: bool = false
var _last_arena: ArenaGeometry = null
var projectiles: Array[ProjectileData] = []
var pickups: Array[PickupData] = []
var smoke_clouds: Array[SmokeCloudData] = []
var _next_pickup_id: int = 1
var _next_smoke_id: int = 1
var _next_volley_id: int = 1

const MAX_BOUNCE_SUBSTEPS: int = 8
const WALL_EXIT_EPS: float = 0.006

func setup(p_tuning: CombatTuning, p_friendly_fire: bool = false) -> void:
	tuning = p_tuning
	friendly_fire = p_friendly_fire

func clear_all() -> void:
	projectiles.clear()
	pickups.clear()
	smoke_clouds.clear()
	_next_pickup_id = 1
	_next_smoke_id = 1
	_next_volley_id = 1

## Spawns a single projectile OR a multi-dart volley (spread / pincer / charged delay tri-array) for a shooter.
func spawn_projectile_volley(
	first_attack_id: int,
	shooter: NinjaController,
	weapon: WeaponDefinition,
	direction: Vector2,
	base_aim_dir: Vector2,
	aim_distance: float,
	curve_dir: CombatTypes.CurveDirection,
	shots_count: int,
	current_tick: int,
	arena: ArenaGeometry,
	events_out: Array[CombatEvent],
	round_id: int,
	attack_id_allocator: Callable,
	is_charged: bool = false,
	move_dir: Vector2 = Vector2.ZERO,
	is_breaker: bool = false,
	active_tick: int = 0,
	aim_world_y: float = -999.0
) -> Array[ProjectileData]:
	var spawned: Array[ProjectileData] = []
	var count: int = maxi(1, shots_count)
	var wid: StringName = weapon.weapon_id
	var param_tuned: bool = shooter != null and shooter.is_weapon_param_tuned(wid)
	var param_step: int = shooter.get_weapon_param_step(wid) if shooter != null else 0
	var eff_aim_dist: float = aim_distance
	if param_tuned and wid in [&"meteor", &"pincer", &"delay"]:
		eff_aim_dist = WeaponDefinition.get_wheel_param_value(wid, param_step, is_charged)

	# #10 Delay Charged【三星悬阵】: Deploy up to 3 hovering blades in a flanking triangle around cursor!
	if weapon.is_delayed and is_charged:
		var vgid_d: int = _next_volley_id
		_next_volley_id += 1
		var perp := Vector2(-base_aim_dir.y, base_aim_dir.x).normalized()
		var center_pt: Vector2 = shooter.pos + base_aim_dir * clampf(eff_aim_dist, 2.2, weapon.delay_deploy_max_dist)
		var offsets: Array[Vector2] = [Vector2.ZERO, perp * -2.35 - base_aim_dir * 0.9, perp * 2.35 - base_aim_dir * 0.9]
		for i in range(mini(count, 3)):
			var aid: int = first_attack_id if i == 0 else int(attack_id_allocator.call())
			var deploy_pt: Vector2 = center_pt + offsets[i]
			var to_dep: Vector2 = deploy_pt - shooter.pos
			var d_dir: Vector2 = to_dep.normalized() if to_dep.length_squared() > 0.04 else base_aim_dir
			var d_dist: float = clampf(to_dep.length(), 1.6, weapon.delay_deploy_max_dist + 1.5)
			var p: ProjectileData = spawn_projectile(aid, shooter, weapon, d_dir, curve_dir, current_tick, arena, events_out, round_id, d_dist, false, active_tick, aim_world_y)
			if p != null:
				p.is_charged = true
				p.volley_group_id = vgid_d
				p.delay_lock_dir = base_aim_dir
				spawned.append(p)
		if is_breaker:
			_apply_breaker_modifiers(spawned, shooter, weapon)
		return spawned

	# #8 Pincer (Standard & Charged【八字锁剪】)
	if weapon.is_pincer and count >= 2:
		var vgid: int = _next_volley_id
		_next_volley_id += 1
		var dirs: Array[CombatTypes.CurveDirection] = [CombatTypes.CurveDirection.LEFT, CombatTypes.CurveDirection.RIGHT]
		for i in range(2):
			var aid: int = first_attack_id if i == 0 else int(attack_id_allocator.call())
			var ldir: Vector2 = compute_curve_launch_dir(base_aim_dir, eff_aim_dist, dirs[i], weapon, tuning.projectile_spawn_offset)
			var p: ProjectileData = spawn_projectile(aid, shooter, weapon, ldir, dirs[i], current_tick, arena, events_out, round_id, eff_aim_dist, false, active_tick, aim_world_y)
			if p != null:
				p.volley_group_id = vgid
				p.volley_angle_offset_rad = deg_to_rad(-10.0 if i == 0 else 10.0)
				if is_charged:
					p.is_charged = true
					p.pincer_figure8 = true
					# Flip curvature shortly after cursor crossing to create a figure-8 double scissor!
					var cross_ticks: int = clampi(int(roundf((eff_aim_dist / maxf(weapon.speed, 1.0)) * 60.0)) + 2, 10, 34)
					p.pincer_flip_ticks = cross_ticks
					p.curve_ticks_remaining = cross_ticks + 28
					p.remaining_distance = 26.0
				spawned.append(p)
		if is_breaker:
			_apply_breaker_modifiers(spawned, shooter, weapon)
		return spawned

	# #5 Spread (Standard 24° fan — wheel-tunable 10°..42° — vs Charged【聚束三连射】4° sequential 3-round burst!)
	if weapon.spread_angle_deg > 0.1 and count > 1:
		var vgid2: int = _next_volley_id
		_next_volley_id += 1
		var cone_deg: float = 4.0 if is_charged else (WeaponDefinition.get_wheel_param_value(&"spread", param_step) if param_tuned else weapon.spread_angle_deg)
		var half_rad: float = deg_to_rad(cone_deg * 0.5)
		for i in range(count):
			var frac: float = float(i) / float(count - 1)
			var ang_off: float = lerpf(-half_rad, half_rad, frac)
			var aid: int = first_attack_id if i == 0 else int(attack_id_allocator.call())
			var d_i: Vector2 = direction.normalized().rotated(ang_off).normalized()
			var p: ProjectileData = spawn_projectile(aid, shooter, weapon, d_i, curve_dir, current_tick, arena, events_out, round_id, aim_distance, false, active_tick, aim_world_y)
			if p != null:
				p.volley_group_id = vgid2
				p.volley_angle_offset_rad = ang_off
				if is_charged:
					var mods_s: ActorStatModifiers = shooter.stat_mods if shooter.stat_mods != null else ActorStatModifiers.new()
					p.is_charged = true
					p.speed = mods_s.scale_proj_speed(21.0)
					p.remaining_distance = 18.0
					p.max_distance = 18.0
					# Sequential 0.06s (4-tick) burst stream along tight axis!
					p.defer_move_until_tick = current_tick + i * 4
				spawned.append(p)
		if is_breaker:
			_apply_breaker_modifiers(spawned, shooter, weapon)
		return spawned

	var launch_dir_s: Vector2 = direction
	if weapon.is_boomerang and param_tuned:
		var b_deg: float = WeaponDefinition.get_wheel_param_value(&"boomerang", param_step)
		if absf(b_deg) > 0.5:
			launch_dir_s = direction.normalized().rotated(-deg_to_rad(b_deg * 0.55)).normalized()
	var p0: ProjectileData = spawn_projectile(first_attack_id, shooter, weapon, launch_dir_s, curve_dir, current_tick, arena, events_out, round_id, eff_aim_dist, is_charged, active_tick, aim_world_y)
	if p0 != null:
		if param_tuned:
			match wid:
				&"curve":
					if not is_charged:
						p0.curve_angular_speed_rad = deg_to_rad(absf(WeaponDefinition.get_wheel_param_value(&"curve", param_step)))
				&"boomerang":
					var b_deg2: float = WeaponDefinition.get_wheel_param_value(&"boomerang", param_step)
					p0.boomerang_curve_rad_per_sec = deg_to_rad(b_deg2 * 1.55)
				&"split":
					p0.split_angle_deg = WeaponDefinition.get_wheel_param_value(&"split", param_step)
				&"smoke", &"heavy", &"wire":
					var d_lim: float = WeaponDefinition.get_wheel_param_value(wid, param_step, is_charged)
					p0.remaining_distance = d_lim
					p0.max_distance = d_lim
		if is_charged:
			_apply_single_charged_modifiers(p0, shooter, weapon, eff_aim_dist, count, current_tick, move_dir, arena, active_tick)
			if param_tuned and wid == &"wire":
				var w_ch_d: float = WeaponDefinition.get_wheel_param_value(&"wire", param_step, true)
				p0.remaining_distance = w_ch_d
				p0.max_distance = w_ch_d
		spawned.append(p0)
	if is_breaker:
		_apply_breaker_modifiers(spawned, shooter, weapon)
	return spawned

func _apply_breaker_modifiers(spawned: Array[ProjectileData], shooter: NinjaController, weapon: WeaponDefinition) -> void:
	var cfg_it: ArenaItemConfig = ArenaItemConfig.load_default()
	var cap_r: float = shooter.stat_mods.max_proj_radius if shooter.stat_mods != null else 0.28
	var cap_blast: float = shooter.stat_mods.max_blast_radius if shooter.stat_mods != null else 3.10
	var raw_base_r: float = 0.16 if weapon.is_heavy_saw else tuning.projectile_radius
	for p: ProjectileData in spawned:
		p.radius = minf(cap_r, p.radius * cfg_it.breaker_radius_mult)
		p.base_flight_radius = p.radius
		p.radius_scale = clampf(p.radius / maxf(raw_base_r, 0.01), 0.5, 3.0)
		p.block_stamina_cost_override = maxf(p.block_stamina_cost_override, cfg_it.breaker_block_stamina_cost)
		if p.is_lob_aoe and p.blast_radius > 0.1:
			p.blast_radius = minf(cap_blast, p.blast_radius * 1.25)

func _apply_single_charged_modifiers(
	p: ProjectileData,
	shooter: NinjaController,
	weapon: WeaponDefinition,
	aim_distance: float,
	shots_spent: int,
	current_tick: int,
	move_dir: Vector2,
	arena: ArenaGeometry = null,
	active_tick: int = 0
) -> void:
	p.is_charged = true
	var mods: ActorStatModifiers = shooter.stat_mods if shooter.stat_mods != null else ActorStatModifiers.new()
	match weapon.weapon_id:
		&"straight":
			# #1【疾风贯针】: 32m/s sniper dart + 40 stamina normal block!
			p.speed = mods.scale_proj_speed(32.0)
			p.remaining_distance = 28.0
			p.max_distance = 28.0
			p.block_stamina_cost_override = 40.0
		&"curve":
			# #2【满月钩杀】: Extreme ±185°/s deep crescent hook around 4m stone screens!
			p.curve_angular_speed_rad = deg_to_rad(185.0)
			p.curve_ticks_remaining = CombatTypes.sec_to_ticks(0.78)
			p.remaining_distance = 25.0
		&"ricochet":
			# #3【五折镜影】: Up to 5 reflective bounces, +12% speed per bounce (max 26m/s scaled), 48m range!
			p.wall_bounces_remaining = 5
			p.remaining_distance = 48.0
			p.max_distance = 48.0
			p.ricochet_speed_gain = 1.12
			p.ricochet_max_speed = mods.scale_proj_speed(26.0)
		&"boomerang":
			# #4【滞空旋斩】: Flies to cursor (up to 11m), expands into spinning saw for 1.2s, then returns fast!
			p.remaining_distance = clampf(aim_distance - tuning.projectile_spawn_offset, 2.2, 11.0)
			p.boomerang_hover_ticks = CombatTypes.sec_to_ticks(1.20)
			p.boomerang_saw_radius = mods.scale_proj_radius(0.24)
			p.boomerang_return_speed = mods.scale_proj_speed(19.0)
		&"wire":
			# #6【影索飞钩】: Extended 17m wire launch (respects high-ground cursor anchor on elevated arenas!)
			p.speed = mods.scale_proj_speed(23.0)
			var wire_max_d: float = 17.0
			if arena != null and arena.has_elevation() and p.slope_y > 0.05:
				wire_max_d = clampf(aim_distance - tuning.projectile_spawn_offset, 1.5, 17.0)
			p.remaining_distance = wire_max_d
			p.max_distance = wire_max_d
		&"split":
			# #7【六刃星爆】: 2 ammo -> 6 radial blades (every 60°), 1 ammo -> 4-way cross (every 90°)!
			p.split_star_rays = 6 if shots_spent >= 2 else 4
			p.split_child_distance = 5.5
		&"heavy":
			# #9【破阵狂轮】: 65 stamina guard-break + 1 reflective bounce + 1.0s buzzsaw linger!
			p.block_stamina_cost_override = 65.0
			p.wall_bounces_remaining = 1
			p.heavy_saw_linger_ticks = CombatTypes.sec_to_ticks(1.0)
		&"smoke":
			# #11【泼墨影袭】: Wide 2.75m / 4.5s ink mist + instant ink burst at feet + free 2.2m mist surge!
			var s_start: float = 0.85 * (1.0 + (mods.smoke_radius_mult - 1.0) * 0.5)
			var s_max: float = mods.scale_smoke_radius(2.75)
			p.smoke_start_radius = s_start
			p.smoke_radius = s_max
			p.smoke_duration_ticks = CombatTypes.sec_to_ticks(4.5)
			spawn_smoke_cloud(shooter.pos, minf(s_max, 1.0 * (1.0 + (mods.smoke_radius_mult - 1.0) * 0.5)), s_max, CombatTypes.sec_to_ticks(4.5), current_tick, shooter.actor_id, weapon.smoke_speed_mult, weapon.smoke_parry_bonus_ticks)
			var surge_d: Vector2 = move_dir if move_dir.length_squared() > 0.01 else p.dir
			shooter.trigger_smoke_surge(surge_d)
		&"meteor":
			# #12【陨星天坠】: Extended 13.5m range, 2.55m shockwave, 60-stamina guard break, 4 diagonal shrapnel blades!
			p.blast_radius = weapon.charged_blast_radius if weapon.charged_blast_radius > 0.1 else mods.scale_blast_radius(2.55)
			p.block_stamina_cost_override = maxf(weapon.charged_block_stamina_cost, 60.0)
			p.charged_shrapnel_count = maxi(0, weapon.charged_shrapnel_count)
			p.charged_shrapnel_speed = weapon.charged_shrapnel_speed
			p.charged_shrapnel_distance = weapon.charged_shrapnel_distance
			var wind_st_m: Dictionary = arena.get_wind_state(active_tick) if arena != null else {"phase": &"calm", "dir": Vector2.ZERO, "strength": 0.0}
			var lob_cfg: Dictionary = compute_lob_trajectory(
				shooter.pos,
				p.dir,
				aim_distance,
				weapon,
				true,
				arena,
				wind_st_m["phase"] == &"active",
				wind_st_m["dir"],
				float(wind_st_m["strength"])
			)
			p.lob_start_pos = lob_cfg["start"]
			p.lob_target_pos = lob_cfg["target"]
			p.lob_total_ticks = int(lob_cfg["flight_ticks"])
			p.lob_arc_height = float(lob_cfg["arc_height"])
			p.pos = p.lob_start_pos
			p.prev_pos = p.lob_start_pos
			p.trail_points.clear()
			p.trail_points.append(p.lob_start_pos)

## Spawns a single projectile for a shooter. Checks wall obstruction from actor center to spawn offset (0.42m).
func spawn_projectile(
	attack_id: int,
	shooter: NinjaController,
	weapon: WeaponDefinition,
	direction: Vector2,
	curve_dir: CombatTypes.CurveDirection,
	current_tick: int,
	arena: ArenaGeometry,
	events_out: Array[CombatEvent],
	round_id: int,
	aim_distance: float = 6.0,
	is_charged: bool = false,
	active_tick: int = 0,
	aim_world_y: float = -999.0
) -> ProjectileData:
	var dir_norm: Vector2 = direction.normalized()
	var pradius: float = weapon.projectile_radius if weapon.projectile_radius > 0.0 else tuning.projectile_radius
	var start_y: float = shooter.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
	var tgt_ground_y: float = aim_world_y if aim_world_y > -900.0 else shooter.pos_y
	var target_y: float = tgt_ground_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
	var horiz_d: float = maxf(aim_distance - tuning.projectile_spawn_offset, 0.8)
	var slope_y: float = clampf((target_y - start_y) / horiz_d, -1.0, 1.0) if (arena != null and arena.has_elevation()) else 0.0

	# High-arc Lobbed AOE weapons launch upward over adjacent low cover instead of wall-blocking at 0.42m!
	if weapon.is_lob_aoe:
		var wind_st: Dictionary = arena.get_wind_state(active_tick) if arena != null else {"phase": &"calm", "dir": Vector2.ZERO, "strength": 0.0}
		var lob_cfg: Dictionary = compute_lob_trajectory(
			shooter.pos,
			dir_norm,
			aim_distance,
			weapon,
			is_charged,
			arena,
			wind_st["phase"] == &"active",
			wind_st["dir"],
			float(wind_st["strength"])
		)
		var p_lob := _create_projectile_data(attack_id, shooter.actor_id, weapon, lob_cfg["start"], dir_norm, curve_dir, current_tick, aim_distance)
		p_lob.owner_team_id = shooter.team_id
		p_lob.has_left_owner = true
		p_lob.lob_start_pos = lob_cfg["start"]
		p_lob.lob_target_pos = lob_cfg["target"]
		p_lob.lob_start_y = start_y
		p_lob.lob_target_y = arena.get_ground_height(p_lob.lob_target_pos) if arena != null else 0.0
		p_lob.lob_total_ticks = int(lob_cfg["flight_ticks"])
		p_lob.lob_elapsed_ticks = 0
		p_lob.lob_arc_height = float(lob_cfg["arc_height"])
		p_lob.lob_current_y = start_y
		p_lob.pos_y = start_y
		p_lob.prev_pos_y = start_y
		_last_arena = arena
		projectiles.append(p_lob)
		return p_lob

	var spawn_target: Vector2 = shooter.pos + dir_norm * tuning.projectile_spawn_offset
	var spawn_y: float = start_y + slope_y * tuning.projectile_spawn_offset

	# Check wall/cliff between shooter center and spawn point (no spawning through walls or cliffs!)
	var wall_check := arena.sweep_circle_terrain_3d(shooter.pos, start_y, spawn_target, spawn_y, pradius)
	if wall_check.hit:
		if weapon.is_wire:
			var anchor_pt: Vector2 = arena.find_nearest_legal_point(wall_check.point + wall_check.normal * 0.14, 0.12)
			var pw := _create_projectile_data(attack_id, shooter.actor_id, weapon, anchor_pt, dir_norm, curve_dir, current_tick, aim_distance)
			pw.owner_team_id = shooter.team_id
			pw.has_left_owner = true
			pw.wire_phase = 1
			pw.pos_y = arena.get_ground_height(anchor_pt) + 0.15
			pw.prev_pos_y = pw.pos_y
			projectiles.append(pw)
			var ev_w := CombatEvent.new()
			ev_w.tick = current_tick
			ev_w.round_id = round_id
			ev_w.attack_id = attack_id
			ev_w.source_id = shooter.actor_id
			ev_w.original_shooter_id = shooter.actor_id
			ev_w.weapon_id = weapon.weapon_id
			ev_w.outcome = CombatTypes.HitOutcome.TERRAIN
			ev_w.contact_point = wall_check.point
			ev_w.attack_direction = dir_norm
			ev_w.extra_tag = &"wire_anchor"
			events_out.append(ev_w)
			return pw
		var safe_pickup_pos: Vector2 = arena.find_nearest_legal_point(
			wall_check.point + wall_check.normal * 0.36,
			0.32
		)
		if weapon.smoke_radius > 0.1:
			spawn_smoke_cloud(safe_pickup_pos, weapon.smoke_start_radius, weapon.smoke_radius, weapon.get_smoke_duration_ticks(), current_tick, shooter.actor_id, weapon.smoke_speed_mult, weapon.smoke_parry_bonus_ticks)
		spawn_pickup(weapon.weapon_id, safe_pickup_pos, current_tick)
		var ev := CombatEvent.new()
		ev.tick = current_tick
		ev.round_id = round_id
		ev.attack_id = attack_id
		ev.source_id = shooter.actor_id
		ev.original_shooter_id = shooter.actor_id
		ev.weapon_id = weapon.weapon_id
		ev.outcome = CombatTypes.HitOutcome.TERRAIN
		ev.contact_point = wall_check.point
		ev.attack_direction = dir_norm
		ev.extra_tag = &"spawn_blocked"
		events_out.append(ev)
		return null

	var p := _create_projectile_data(attack_id, shooter.actor_id, weapon, spawn_target, dir_norm, curve_dir, current_tick, aim_distance)
	p.owner_team_id = shooter.team_id
	p.pos_y = spawn_y
	p.prev_pos_y = start_y
	p.slope_y = slope_y
	if weapon.is_wire and arena != null and arena.has_elevation() and target_y > start_y + 0.5:
		p.remaining_distance = clampf(aim_distance - tuning.projectile_spawn_offset, 1.5, p.remaining_distance)
		p.max_distance = p.remaining_distance
	p.trail_heights.clear()
	p.trail_heights.append(spawn_y)
	p.has_left_owner = _has_exited_actor(spawn_target, p.radius, shooter.pos, tuning.actor_radius)
	# Immediately drop an opening smoke wisp near launch point so player can step right into the ink corridor!
	if weapon.smoke_radius > 0.1:
		spawn_smoke_cloud(spawn_target, weapon.smoke_start_radius, weapon.smoke_radius, weapon.get_smoke_duration_ticks(), current_tick, shooter.actor_id, weapon.smoke_speed_mult, weapon.smoke_parry_bonus_ticks)
	projectiles.append(p)
	return p

## Spawns a directly positioned projectile (used by tests or custom scenarios).
func spawn_projectile_direct(
	attack_id: int,
	shooter_id: int,
	weapon: WeaponDefinition,
	start_pos: Vector2,
	direction: Vector2,
	curve_dir: CombatTypes.CurveDirection,
	current_tick: int,
	has_left_owner: bool = true,
	aim_distance: float = 6.0
) -> ProjectileData:
	var p := _create_projectile_data(attack_id, shooter_id, weapon, start_pos, direction.normalized(), curve_dir, current_tick, aim_distance)
	p.has_left_owner = has_left_owner
	projectiles.append(p)
	return p

func _create_projectile_data(
	attack_id: int,
	shooter_id: int,
	weapon: WeaponDefinition,
	start_pos: Vector2,
	dir_norm: Vector2,
	curve_dir: CombatTypes.CurveDirection,
	current_tick: int,
	aim_distance: float
) -> ProjectileData:
	var p := ProjectileData.new()
	p.attack_id = attack_id
	p.weapon_id = weapon.weapon_id
	p.original_shooter_id = shooter_id
	p.current_owner_id = shooter_id
	p.pos = start_pos
	p.prev_pos = start_pos
	p.dir = dir_norm
	p.speed = weapon.speed
	p.radius = weapon.projectile_radius if weapon.projectile_radius > 0.0 else tuning.projectile_radius
	p.base_flight_radius = p.radius
	var raw_base_r: float = 0.16 if weapon.is_heavy_saw else tuning.projectile_radius
	p.radius_scale = clampf(p.radius / maxf(raw_base_r, 0.01), 0.5, 3.0)
	p.remaining_distance = weapon.max_distance
	p.max_distance = weapon.max_distance
	p.block_stamina_cost_override = weapon.block_stamina_cost_override
	p.can_be_parry_reflected = weapon.can_be_parry_reflected
	p.unblockable = weapon.unblockable

	p.curve_direction = int(curve_dir)
	p.curve_angular_speed_rad = deg_to_rad(weapon.curve_angular_speed_deg)
	p.curve_ticks_remaining = weapon.get_curve_duration_ticks()

	p.wall_bounces_remaining = weapon.max_wall_bounces
	p.is_boomerang = weapon.is_boomerang
	p.boomerang_phase = 0
	p.boomerang_hover_ticks = weapon.get_boomerang_hover_ticks()
	p.boomerang_return_speed = weapon.boomerang_return_speed

	p.is_wire = weapon.is_wire
	p.wire_phase = 0
	p.wire_reel_speed = weapon.wire_reel_speed

	p.is_split = weapon.is_split
	p.is_split_child = false
	p.split_child_speed = weapon.split_child_speed
	p.split_child_distance = weapon.split_child_distance

	p.is_delayed = weapon.is_delayed
	if p.is_delayed:
		p.delay_phase = 0
		p.speed = weapon.delay_deploy_speed
		p.remaining_distance = clampf(aim_distance - tuning.projectile_spawn_offset, 1.4, weapon.delay_deploy_max_dist)
		p.delay_hover_ticks = weapon.get_delay_hover_ticks()
		p.delay_dash_speed = weapon.delay_dash_speed
		p.delay_dash_dist = weapon.max_distance
		p.delay_lock_dir = dir_norm

	p.is_heavy_saw = weapon.is_heavy_saw
	p.heavy_max_speed = weapon.heavy_max_speed
	p.heavy_saw_linger_ticks = weapon.get_heavy_saw_linger_ticks()
	p.heavy_saw_active = false

	p.smoke_radius = weapon.smoke_radius
	p.smoke_start_radius = weapon.smoke_start_radius
	p.smoke_trail_spacing = maxf(0.4, weapon.smoke_trail_spacing)
	p.smoke_trail_accum = 0.0
	p.smoke_duration_ticks = weapon.get_smoke_duration_ticks()
	p.smoke_speed_mult = weapon.smoke_speed_mult
	p.smoke_parry_bonus_ticks = weapon.smoke_parry_bonus_ticks

	p.is_lob_aoe = weapon.is_lob_aoe
	if p.is_lob_aoe:
		var clamped_d: float = clampf(aim_distance, weapon.lob_min_distance, weapon.lob_max_distance)
		p.lob_start_pos = start_pos
		p.lob_target_pos = start_pos + dir_norm * clamped_d
		p.lob_total_ticks = clampi(roundi((clamped_d / maxf(weapon.speed, 6.0)) * float(CombatTypes.TICK_RATE)), 20, 50)
		p.lob_elapsed_ticks = 0
		p.lob_arc_height = weapon.lob_arc_height
		p.lob_current_y = 1.0
		p.blast_radius = weapon.blast_radius if weapon.blast_radius > 0.1 else 1.95
		p.charged_shrapnel_count = 0
		p.charged_shrapnel_speed = weapon.charged_shrapnel_speed
		p.charged_shrapnel_distance = weapon.charged_shrapnel_distance

	p.defer_move_until_tick = current_tick
	p.alive = true
	p.trail_points.append(start_pos)
	return p

## Updates hovering Delay Moonblade lock-on direction toward the owner's live mouse cursor!
func update_hovering_delay_aim(actor_id: int, target_world_pos: Vector2) -> void:
	for p: ProjectileData in projectiles:
		if not p.alive or not p.is_delayed or p.delay_phase != 1:
			continue
		if p.current_owner_id != actor_id:
			continue
		var diff: Vector2 = target_world_pos - p.pos
		if diff.length_squared() > 0.04:
			p.delay_lock_dir = diff.normalized()
			p.dir = p.delay_lock_dir

## Handles second-click LMB trigger for active Wire (reel back!), Split (detonate ±90°!),
## and Delay Moonblade (fire hovering blade straight toward live mouse cursor!).
func try_trigger_second_click(
	actor: NinjaController,
	current_tick: int,
	round_id: int,
	arena: ArenaGeometry,
	events_out: Array[CombatEvent],
	feedback_out: Array[Dictionary],
	attack_id_allocator: Callable,
	target_world_pos: Vector2 = Vector2.ZERO,
	has_target_world_pos: bool = false,
	target_world_y: float = -999.0
) -> bool:
	if not actor.is_alive() or actor.state == CombatTypes.ActionState.STAGGER:
		return false

	# 1. Wire tether mid-air 2nd click: Standard wire reels back immediately; Charged wire grapples immediately to current pos!
	for p: ProjectileData in projectiles:
		if not p.alive or not p.is_wire:
			continue
		if p.original_shooter_id == actor.actor_id and (p.wire_phase == 0 or p.wire_phase == 1):
			if p.is_charged:
				anchor_wire_projectile(p, p.pos, arena)
				resolve_wire_arrival(p, actor, current_tick, arena, feedback_out)
			else:
				start_wire_reel(p, actor, current_tick, feedback_out)
			return true

	# 2. Delay moonblade manual fire toward live mouse cursor (fires ALL hovering blades in Tri-Array together!)
	var fired_delay: bool = false
	for p: ProjectileData in projectiles:
		if not p.alive or not p.is_delayed:
			continue
		if p.current_owner_id == actor.actor_id and (p.delay_phase == 0 or p.delay_phase == 1):
			if has_target_world_pos:
				var diff_d: Vector2 = target_world_pos - p.pos
				if diff_d.length_squared() > 0.04:
					p.delay_lock_dir = diff_d.normalized()
				if arena != null and arena.has_elevation():
					var ty_g: float = target_world_y if target_world_y > -900.0 else arena.get_ground_height(target_world_pos)
					var dy_d: float = (ty_g + ArenaGeometry.ACTOR_CHEST_HEIGHT) - p.pos_y
					p.slope_y = clampf(dy_d / maxf(diff_d.length(), 1.0), -1.0, 1.0)
			p.delay_phase = 2
			p.dir = p.delay_lock_dir
			p.speed = p.delay_dash_speed
			p.remaining_distance = p.delay_dash_dist
			p.has_left_owner = true
			p.trail_points.clear()
			p.trail_heights.clear()
			p.trail_points.append(p.pos)
			p.trail_heights.append(p.pos_y)
			feedback_out.append({"type": &"delay_dash", "actor_id": actor.actor_id, "pos": p.pos, "tick": current_tick})
			fired_delay = true
	if fired_delay:
		return true

	# 3. Split shuriken mid-air perpendicular split (±90° two fast child blades!)
	for p: ProjectileData in projectiles:
		if not p.alive or not p.is_split or p.is_split_child:
			continue
		if p.current_owner_id == actor.actor_id:
			_detonate_split_projectile(p, current_tick, round_id, arena, events_out, feedback_out, attack_id_allocator)
			return true

	return false

func has_active_delay_for(actor_id: int) -> ProjectileData:
	for p: ProjectileData in projectiles:
		if p.alive and p.is_delayed and p.current_owner_id == actor_id and (p.delay_phase == 0 or p.delay_phase == 1):
			return p
	return null

func has_active_wire_for(actor_id: int) -> ProjectileData:
	for p: ProjectileData in projectiles:
		if p.alive and p.is_wire and p.original_shooter_id == actor_id:
			return p
	return null

## Starts fast 23 m/s wire reel-back toward owner.
func start_wire_reel(p: ProjectileData, owner_actor: NinjaController, current_tick: int, feedback_out: Array[Dictionary]) -> void:
	if p == null or not p.is_wire or not p.alive:
		return
	if owner_actor == null or not owner_actor.is_alive():
		p.alive = false
		return
	p.wire_phase = 2
	p.speed = p.wire_reel_speed
	p.remaining_distance = 30.0
	p.has_left_owner = true
	var to_me: Vector2 = owner_actor.pos - p.pos
	if to_me.length_squared() > 1e-6:
		p.dir = to_me.normalized()
	p.trail_points.clear()
	p.trail_heights.clear()
	p.trail_points.append(p.pos)
	p.trail_heights.append(p.pos_y)
	feedback_out.append({"type": &"wire_reel", "actor_id": owner_actor.actor_id, "pos": p.pos, "tick": current_tick})

## Resolves an anchored wire immediately based on its launch mode:
## - Charged wire: auto-grapples actor to anchor (falls back to fast reel if < 0.8m, low stamina, or staggered).
## - Standard wire: auto-reels back at 23 m/s.
func resolve_wire_arrival(
	p: ProjectileData,
	owner_actor: NinjaController,
	current_tick: int,
	arena: ArenaGeometry,
	feedback_out: Array[Dictionary]
) -> void:
	if p == null or not p.is_wire or not p.alive:
		return
	if owner_actor == null or not owner_actor.is_alive():
		p.alive = false
		return
	if p.is_charged:
		var dist_to_anchor: float = owner_actor.pos.distance_to(p.pos)
		if dist_to_anchor >= NinjaController.WIRE_GRAPPLE_MIN_DIST:
			var wire_tgt_y: float = arena.get_ground_height(p.pos) if arena != null else owner_actor.pos_y
			if owner_actor.start_wire_grapple(p.pos, current_tick, wire_tgt_y):
				feedback_out.append_array(owner_actor.feedback_events)
				owner_actor.feedback_events.clear()
				p.alive = false
				owner_actor.add_ammo_for_weapon(p.weapon_id, 1)
				return
			else:
				feedback_out.append_array(owner_actor.feedback_events)
				owner_actor.feedback_events.clear()
		# Too close (<0.8m), insufficient stamina, or staggered: safely reel back so wire is never lost!
		start_wire_reel(p, owner_actor, current_tick, feedback_out)
	else:
		start_wire_reel(p, owner_actor, current_tick, feedback_out)

## Anchors a Wire Kunai safely onto a legal dry-land position so it NEVER drops as an un-tethered pickup.
func anchor_wire_projectile(p: ProjectileData, anchor_hint: Vector2, arena: ArenaGeometry) -> void:
	if p == null or not p.is_wire:
		return
	var target_pt: Vector2 = anchor_hint
	if arena != null:
		if arena.is_point_outside_bounds(target_pt, -0.14) or arena.is_point_inside_solid(target_pt, 0.14, true):
			target_pt = arena.find_nearest_legal_point(target_pt, 0.14)
	p.pos = target_pt
	p.prev_pos = target_pt
	if arena != null and arena.has_elevation():
		p.pos_y = arena.get_ground_height(target_pt) + 0.18
		p.prev_pos_y = p.pos_y
	p.slope_y = 0.0
	p.wire_phase = 1
	p.alive = true

func has_active_split_mother_for(actor_id: int) -> ProjectileData:
	for p: ProjectileData in projectiles:
		if p.alive and p.is_split and not p.is_split_child and p.current_owner_id == actor_id:
			return p
	return null

func _detonate_split_projectile(
	mother: ProjectileData,
	current_tick: int,
	round_id: int,
	arena: ArenaGeometry,
	events_out: Array[CombatEvent],
	feedback_out: Array[Dictionary],
	attack_id_allocator: Callable
) -> void:
	mother.alive = false
	var vgid: int = _next_volley_id
	_next_volley_id += 1
	var split_origin: Vector2 = arena.find_nearest_legal_point(mother.pos, mother.radius + 0.04)

	var child_dirs: Array[Vector2] = []
	var rays: int = maxi(2, mother.split_star_rays)
	if rays == 2:
		var ang_s: float = deg_to_rad(clampf(mother.split_angle_deg, 45.0, 135.0))
		child_dirs = [mother.dir.rotated(ang_s).normalized(), mother.dir.rotated(-ang_s).normalized()]
	else:
		# Charged【六刃星爆】(6 rays at 30/90/150/210/270/330°) or 4-way X-cross (45/135/225/315°),
		# offset by half a sector so perpendicular ±90° blades remain intact and no ray shoots 180° straight back!
		for ri in range(rays):
			var ang: float = (float(ri) + 0.5) * (TAU / float(rays))
			child_dirs.append(mother.dir.rotated(ang).normalized())

	for cdir: Vector2 in child_dirs:
		var cp := ProjectileData.new()
		cp.attack_id = int(attack_id_allocator.call())
		cp.weapon_id = mother.weapon_id
		cp.original_shooter_id = mother.original_shooter_id
		cp.current_owner_id = mother.current_owner_id
		cp.owner_team_id = mother.owner_team_id
		cp.pos = split_origin + cdir * 0.10
		cp.prev_pos = split_origin
		cp.pos_y = mother.pos_y
		cp.prev_pos_y = mother.pos_y
		cp.slope_y = 0.0
		cp.dir = cdir
		cp.speed = mother.split_child_speed
		cp.radius = mother.radius
		cp.base_flight_radius = mother.base_flight_radius
		cp.radius_scale = mother.radius_scale
		cp.remaining_distance = mother.split_child_distance
		cp.max_distance = mother.split_child_distance
		cp.is_split = false
		cp.is_split_child = true
		cp.is_charged = mother.is_charged
		cp.volley_group_id = vgid
		cp.has_left_owner = true
		cp.defer_move_until_tick = current_tick
		cp.alive = true
		cp.trail_points.append(split_origin)
		projectiles.append(cp)

	var ev := CombatEvent.new()
	ev.tick = current_tick
	ev.round_id = round_id
	ev.attack_id = mother.attack_id
	ev.source_id = mother.current_owner_id
	ev.original_shooter_id = mother.original_shooter_id
	ev.weapon_id = mother.weapon_id
	ev.outcome = CombatTypes.HitOutcome.TERRAIN
	ev.contact_point = split_origin
	ev.attack_direction = mother.dir
	ev.extra_tag = &"split_burst"
	events_out.append(ev)
	feedback_out.append({"type": &"split_burst", "actor_id": mother.current_owner_id, "pos": split_origin, "tick": current_tick})

func spawn_pickup(_weapon_id: StringName, _pos: Vector2, _current_tick: int) -> PickupData:
	# Plan C (Auto-Recharge CD + Parry/Kill Refund): no ground shuriken pickups cluttering the arena!
	return null

func spawn_smoke_cloud(
	pos: Vector2,
	start_r: float,
	max_r: float,
	duration_ticks: int,
	current_tick: int,
	owner_id: int = 0,
	speed_mult: float = 1.30,
	parry_bonus_ticks: int = 12,
	p_pos_y: float = -999.0
) -> SmokeCloudData:
	var sc := SmokeCloudData.new()
	sc.smoke_id = _next_smoke_id
	_next_smoke_id += 1
	sc.owner_id = owner_id
	sc.pos = pos
	sc.pos_y = p_pos_y if p_pos_y > -900.0 else (_last_arena.get_ground_height(pos) if _last_arena != null else 0.0)
	sc.start_radius = start_r
	sc.max_radius = max_r
	sc.radius = start_r
	sc.speed_mult = speed_mult
	sc.parry_bonus_ticks = parry_bonus_ticks
	sc.spawn_tick = current_tick
	sc.expire_tick = current_tick + maxi(30, duration_ticks)
	sc.alive = true
	smoke_clouds.append(sc)
	return sc

func is_point_in_smoke(pt: Vector2, pt_y: float = -999.0) -> SmokeCloudData:
	for sc: SmokeCloudData in smoke_clouds:
		if not sc.alive:
			continue
		if pt_y > -900.0 and absf(pt_y - sc.pos_y) > 1.5:
			continue
		if pt.distance_squared_to(sc.pos) <= sc.radius * sc.radius:
			return sc
	return null

func step_smoke_clouds(current_tick: int) -> void:
	var kept: Array[SmokeCloudData] = []
	for sc: SmokeCloudData in smoke_clouds:
		if sc.alive and current_tick < sc.expire_tick:
			var total: float = maxf(1.0, float(sc.expire_tick - sc.spawn_tick))
			var t: float = clampf(float(current_tick - sc.spawn_tick) / total, 0.0, 1.0)
			# Smooth ease-out expansion from start_radius to max_radius, then dissipates on expiry!
			var ease_t: float = 1.0 - pow(1.0 - minf(1.0, t / 0.80), 2.0)
			sc.radius = lerpf(sc.start_radius, sc.max_radius, ease_t)
			kept.append(sc)
		else:
			sc.alive = false
	smoke_clouds = kept

func is_segment_obscured_by_smoke(a: Vector2, b: Vector2) -> bool:
	var ab: Vector2 = b - a
	var ab_sq: float = ab.length_squared()
	for sc: SmokeCloudData in smoke_clouds:
		if not sc.alive:
			continue
		var t: float = clampf((sc.pos - a).dot(ab) / ab_sq, 0.0, 1.0) if ab_sq > 1e-8 else 0.0
		var closest: Vector2 = a + ab * t
		if closest.distance_squared_to(sc.pos) <= sc.radius * sc.radius:
			return true
	return false

## Computes exact initial launch direction for Curve & Pincer shurikens so the fixed-curvature arc
## (including spawn_offset) bends around cover and passes directly through the mouse cursor!
static func compute_curve_launch_dir(
	aim_dir: Vector2,
	aim_distance: float,
	curve_dir: CombatTypes.CurveDirection,
	weapon: WeaponDefinition,
	spawn_offset: float = 0.42
) -> Vector2:
	var base_dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 1e-6 else Vector2(0.0, -1.0)
	if weapon == null or weapon.curve_angular_speed_deg <= 0.1 or weapon.curve_duration_sec <= 0.01:
		return base_dir

	var omega: float = deg_to_rad(weapon.curve_angular_speed_deg)
	var radius: float = weapon.speed / omega
	var s_curve_max: float = weapon.speed * weapon.curve_duration_sec
	var theta_max: float = omega * weapon.curve_duration_sec
	var target_r: float = clampf(aim_distance, spawn_offset + 0.35, weapon.max_distance)

	var eval_local := func(s: float) -> Vector2:
		if s <= s_curve_max:
			var th: float = s / radius
			return Vector2(spawn_offset + radius * sin(th), radius * (1.0 - cos(th)))
		var rem: float = s - s_curve_max
		var end_pt := Vector2(spawn_offset + radius * sin(theta_max), radius * (1.0 - cos(theta_max)))
		var end_tan := Vector2(cos(theta_max), sin(theta_max))
		return end_pt + end_tan * rem

	var lo: float = 0.0
	var hi: float = weapon.max_distance
	for _it in range(14):
		var mid: float = 0.5 * (lo + hi)
		var pt: Vector2 = eval_local.call(mid)
		if pt.length() < target_r:
			lo = mid
		else:
			hi = mid

	var hit_local: Vector2 = eval_local.call(0.5 * (lo + hi))
	var offset_rad: float = atan2(hit_local.y, hit_local.x)
	return base_dir.rotated(-float(curve_dir) * offset_rad).normalized()

## Simulates exact wall-clipped physics trajectory for Curve / Pincer aim preview line
## (optionally accounting for Gale Canyon deterministic crosswind!).
static func simulate_curve_preview(
	actor_pos: Vector2,
	launch_dir: Vector2,
	curve_dir: CombatTypes.CurveDirection,
	weapon: WeaponDefinition,
	arena: ArenaGeometry,
	target_dist: float,
	spawn_offset: float = 0.42,
	proj_radius: float = 0.08,
	wind_active: bool = false,
	wind_dir: Vector2 = Vector2.ZERO,
	wind_accel: float = 0.0
) -> Dictionary:
	var pts: Array[Vector2] = []
	var dir: Vector2 = launch_dir.normalized()
	var start_pt: Vector2 = actor_pos + dir * spawn_offset
	if arena != null:
		var spawn_hit := arena.sweep_circle_terrain(actor_pos, start_pt, proj_radius)
		if spawn_hit.hit:
			pts.append(actor_pos)
			pts.append(spawn_hit.point)
			return {"points": pts, "blocked": true, "hit_point": spawn_hit.point}

	pts.append(start_pt)
	var p: Vector2 = start_pt
	var ang_vel: float = deg_to_rad(weapon.curve_angular_speed_deg)
	var curve_ticks: int = weapon.get_curve_duration_ticks()
	var step_dist: float = weapon.speed * CombatTypes.TICK_DT
	var max_preview_dist: float = clampf(target_dist + 2.5, 4.0, weapon.max_distance)
	var traveled: float = 0.0
	var cdir_f: float = float(curve_dir)

	var tick_i: int = 0
	while traveled < max_preview_dist and tick_i < 95:
		var half_r: float = cdir_f * ang_vel * CombatTypes.TICK_DT * 0.5 if tick_i < curve_ticks else 0.0
		if half_r != 0.0:
			dir = dir.rotated(half_r).normalized()
		if wind_active and wind_accel > 0.01:
			var vw: Vector2 = dir * weapon.speed + wind_dir * wind_accel * CombatTypes.TICK_DT
			if vw.length_squared() > 0.01:
				dir = vw.normalized()
		var seg_d: float = minf(step_dist, max_preview_dist - traveled)
		var p_next: Vector2 = p + dir * seg_d
		if arena != null:
			var wh := arena.sweep_circle_terrain(p, p_next, proj_radius)
			if wh.hit:
				pts.append(wh.point)
				return {"points": pts, "blocked": true, "hit_point": wh.point}
		p = p_next
		traveled += seg_d
		if half_r != 0.0:
			dir = dir.rotated(half_r).normalized()
		if (tick_i % 2) == 0 or traveled >= max_preview_dist:
			pts.append(p)
		tick_i += 1

	return {"points": pts, "blocked": false, "hit_point": p}

## Simulates wind-deflected trajectory preview for straight / non-curve projectiles during active crosswind.
static func simulate_wind_preview(
	actor_pos: Vector2,
	launch_dir: Vector2,
	speed: float,
	max_dist: float,
	arena: ArenaGeometry,
	wind_dir: Vector2,
	wind_accel: float,
	spawn_offset: float = 0.42,
	proj_radius: float = 0.08
) -> Dictionary:
	var pts: Array[Vector2] = []
	var dir: Vector2 = launch_dir.normalized()
	var start_pt: Vector2 = actor_pos + dir * spawn_offset
	if arena != null:
		var spawn_hit := arena.sweep_circle_terrain(actor_pos, start_pt, proj_radius)
		if spawn_hit.hit:
			pts.append(actor_pos)
			pts.append(spawn_hit.point)
			return {"points": pts, "blocked": true}
	pts.append(start_pt)
	var p: Vector2 = start_pt
	var step_dist: float = maxf(speed, 6.0) * CombatTypes.TICK_DT
	var traveled: float = 0.0
	var tick_i: int = 0
	while traveled < max_dist and tick_i < 60:
		var vw: Vector2 = dir * speed + wind_dir * wind_accel * CombatTypes.TICK_DT
		if vw.length_squared() > 0.01:
			dir = vw.normalized()
		var seg_d: float = minf(step_dist, max_dist - traveled)
		var p_next: Vector2 = p + dir * seg_d
		if arena != null:
			var wh := arena.sweep_circle_terrain(p, p_next, proj_radius)
			if wh.hit:
				pts.append(wh.point)
				return {"points": pts, "blocked": true}
		p = p_next
		traveled += seg_d
		if (tick_i % 2) == 0 or traveled >= max_dist:
			pts.append(p)
		tick_i += 1
	return {"points": pts, "blocked": false}

## Computes deterministic landing point, flight ticks, and arc height for Lobbed AOE Impact weapons.
## Shared 1:1 between authoritative ProjectileSystem spawns and CombatPresentation ground reticle previews.
static func compute_lob_trajectory(
	shooter_pos: Vector2,
	aim_dir: Vector2,
	aim_distance: float,
	weapon: WeaponDefinition,
	is_charged: bool,
	arena: ArenaGeometry,
	wind_active: bool = false,
	wind_dir: Vector2 = Vector2.ZERO,
	wind_accel: float = 0.0
) -> Dictionary:
	var dir_n: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 1e-6 else Vector2(0.0, -1.0)
	var min_d: float = weapon.lob_min_distance if weapon != null else 2.0
	var max_d: float = (weapon.lob_charged_max_distance if is_charged else weapon.lob_max_distance) if weapon != null else (13.5 if is_charged else 11.0)
	var spd: float = maxf(weapon.speed if weapon != null else 14.5, 6.0)
	var clamped_d: float = clampf(aim_distance, min_d, max_d)
	var flight_ticks: int = clampi(roundi((clamped_d / spd) * float(CombatTypes.TICK_RATE)), 20, 50)
	var raw_target: Vector2 = shooter_pos + dir_n * clamped_d
	if wind_active and wind_accel > 0.01:
		var t_sec: float = CombatTypes.ticks_to_sec(flight_ticks)
		raw_target += wind_dir * (0.22 * wind_accel * t_sec * t_sec)
	var legal_target: Vector2 = arena.find_nearest_legal_point(raw_target, 0.36) if arena != null else raw_target
	var arc_h: float = (weapon.lob_arc_height if weapon != null else 4.2) * (1.15 if is_charged else 1.0)
	var start_pt: Vector2 = shooter_pos + dir_n * 0.32
	if arena != null and arena.is_point_inside_solid(start_pt, 0.10):
		start_pt = shooter_pos
	return {
		"start": start_pt,
		"target": legal_target,
		"flight_ticks": flight_ticks,
		"arc_height": arc_h,
	}

## Removes a matching freshly dropped pickup near a position (e.g., when a Meteor AOE blast is perfect-parried into a counter blade).
func consume_pickup_near(weapon_id: StringName, pos: Vector2, max_dist: float = 0.65) -> bool:
	var best_idx: int = -1
	var best_sq: float = max_dist * max_dist
	for i in range(pickups.size() - 1, -1, -1):
		var pk: PickupData = pickups[i]
		if not pk.alive or pk.weapon_id != weapon_id:
			continue
		var d_sq: float = pk.pos.distance_squared_to(pos)
		if d_sq <= best_sq:
			best_sq = d_sq
			best_idx = i
	if best_idx >= 0:
		pickups[best_idx].alive = false
		return true
	return false

## Advances all active projectiles for one 60Hz tick across all 12 weapon mechanics.
func step_projectiles(
	current_tick: int,
	round_id: int,
	actors: Array[NinjaController],
	arena: ArenaGeometry,
	events_out: Array[CombatEvent],
	feedback_out: Array[Dictionary] = [],
	attack_id_allocator: Callable = Callable(),
	active_tick: int = 0
) -> Array[Dictionary]:
	var contacts: Array[Dictionary] = []
	_last_arena = arena
	var snapshot: Array[ProjectileData] = projectiles.duplicate()
	var wind_state: Dictionary = arena.get_wind_state(active_tick)
	var wind_active: bool = (wind_state["phase"] == &"active")
	var wind_dir: Vector2 = wind_state["dir"]
	var wind_accel: float = float(wind_state["strength"])

	for p: ProjectileData in snapshot:
		if not p.alive:
			continue
		p.prev_pos = p.pos
		if current_tick < p.defer_move_until_tick:
			continue

		# --- High-Arc Lobbed AOE Impact flight (flies over low cover & actors; detonates cleanly on landing!) ---
		if p.is_lob_aoe:
			p.prev_pos_y = p.lob_current_y
			p.lob_elapsed_ticks += 1
			var total_t: int = maxi(1, p.lob_total_ticks)
			var frac: float = clampf(float(p.lob_elapsed_ticks) / float(total_t), 0.0, 1.0)
			p.pos = p.lob_start_pos.lerp(p.lob_target_pos, frac)
			p.lob_current_y = lerpf(p.lob_start_y, p.lob_target_y, frac) + 4.0 * p.lob_arc_height * frac * (1.0 - frac)
			p.pos_y = p.lob_current_y
			var to_tgt: Vector2 = p.lob_target_pos - p.lob_start_pos
			if to_tgt.length_squared() > 1e-6:
				p.dir = to_tgt.normalized()
			p.trail_points.append(p.pos)
			p.trail_heights.append(p.lob_current_y)
			if p.trail_points.size() > 36:
				p.trail_points.remove_at(0)
			if p.trail_heights.size() > 36:
				p.trail_heights.remove_at(0)
			if p.lob_elapsed_ticks >= total_t:
				_detonate_lob_aoe(p, current_tick, round_id, actors, arena, contacts, events_out, feedback_out, attack_id_allocator)
			continue

		# --- Stationary phases: Anchored Wire (auto-resolves to Grapple/Reel) / Heavy Buzzsaw Linger / Delay Hover / Boomerang Hover ---
		if p.is_wire and p.wire_phase == 1:
			var owner_w1: NinjaController = _find_actor(actors, p.original_shooter_id)
			resolve_wire_arrival(p, owner_w1, current_tick, arena, feedback_out)
			continue

		if p.is_heavy_saw and p.heavy_saw_active:
			# Spinning Fuma Sawblade lingers fiercely for 0.55s (still lethal/blockable to anyone touching it!)
			p.heavy_saw_linger_ticks -= 1
			for a: NinjaController in actors:
				if not a.is_alive():
					continue
				if a.actor_id == p.current_owner_id and not p.has_left_owner:
					continue
				if not friendly_fire and a.actor_id != p.current_owner_id and p.owner_team_id > 0 and a.team_id == p.owner_team_id:
					continue
				if arena.has_elevation() and (p.pos_y < a.pos_y - p.radius or p.pos_y > a.pos_y + ArenaGeometry.ACTOR_HITBOX_HEIGHT + p.radius):
					continue
				var ah_saw: Dictionary = ArenaGeometry.sweep_circle_moving_circle(
					p.pos, p.pos, p.radius,
					a.prev_pos, a.pos, tuning.actor_radius
				)
				if ah_saw["hit"]:
					var inc_saw: Vector2 = (p.pos - a.pos).normalized() if p.pos.distance_squared_to(a.pos) > 1e-6 else -p.dir
					contacts.append({
						"kind": &"projectile",
						"tick_t": float(ah_saw["t"]),
						"attack_id": p.attack_id,
						"projectile": p,
						"source_id": p.current_owner_id,
						"original_shooter_id": p.original_shooter_id,
						"target": a,
						"weapon_id": p.weapon_id,
						"contact_point": ah_saw["contact_point"],
						"incoming_dir": inc_saw,
						"attack_dir": -inc_saw,
					})
					break
			if p.alive and p.heavy_saw_linger_ticks <= 0:
				p.alive = false
				spawn_pickup(p.weapon_id, arena.find_nearest_legal_point(p.pos, 0.32), current_tick)
			continue

		if p.is_delayed and p.delay_phase == 1:
			p.delay_hover_ticks -= 1
			if p.delay_hover_ticks <= 0:
				p.delay_phase = 2
				p.dir = p.delay_lock_dir
				p.speed = p.delay_dash_speed
				p.remaining_distance = p.delay_dash_dist
				p.has_left_owner = true
				p.trail_points.clear()
				p.trail_heights.clear()
				p.trail_points.append(p.pos)
				p.trail_heights.append(p.pos_y)
				feedback_out.append({"type": &"delay_dash", "actor_id": p.current_owner_id, "pos": p.pos, "tick": current_tick})
			continue

		if p.is_boomerang and p.boomerang_phase == 1:
			# Charged【滞空旋斩】: Expanded 0.24m spinning saw blade cuts enemies passing through!
			if p.is_charged:
				p.radius = p.boomerang_saw_radius
				for a: NinjaController in actors:
					if not a.is_alive():
						continue
					if a.actor_id == p.current_owner_id and not p.has_left_owner:
						continue
					if not friendly_fire and a.actor_id != p.current_owner_id and p.owner_team_id > 0 and a.team_id == p.owner_team_id:
						continue
					if arena.has_elevation() and (p.pos_y < a.pos_y - p.radius or p.pos_y > a.pos_y + ArenaGeometry.ACTOR_HITBOX_HEIGHT + p.radius):
						continue
					var ah_b: Dictionary = ArenaGeometry.sweep_circle_moving_circle(
						p.pos, p.pos, p.radius,
						a.prev_pos, a.pos, tuning.actor_radius
					)
					if ah_b["hit"]:
						var inc_b: Vector2 = (p.pos - a.pos).normalized() if p.pos.distance_squared_to(a.pos) > 1e-6 else -p.dir
						contacts.append({
							"kind": &"projectile",
							"tick_t": float(ah_b["t"]),
							"attack_id": p.attack_id,
							"projectile": p,
							"source_id": p.current_owner_id,
							"original_shooter_id": p.original_shooter_id,
							"target": a,
							"weapon_id": p.weapon_id,
							"contact_point": ah_b["contact_point"],
							"incoming_dir": inc_b,
							"attack_dir": -inc_b,
						})
						break
			p.boomerang_hover_ticks -= 1
			if p.boomerang_hover_ticks <= 0:
				p.boomerang_phase = 2
				p.radius = p.base_flight_radius
				p.speed = p.boomerang_return_speed
				p.remaining_distance = 20.0
				var shooter_b: NinjaController = _find_actor(actors, p.original_shooter_id)
				if shooter_b != null and shooter_b.is_alive():
					var back_v: Vector2 = shooter_b.pos - p.pos
					if back_v.length_squared() > 1e-6:
						p.dir = back_v.normalized()
					else:
						p.dir = -p.dir
				else:
					p.dir = -p.dir
			continue

		_update_owner_exit(p, actors)

		# --- Outbound Boomerang elliptical arc steering (scroll-wheel tunable curvature!) ---
		if p.is_boomerang and p.boomerang_phase == 0 and absf(p.boomerang_curve_rad_per_sec) > 0.001:
			p.dir = p.dir.rotated(p.boomerang_curve_rad_per_sec * CombatTypes.TICK_DT).normalized()

		# --- Dynamic steering for Boomerang return & Wire reel-back ---
		if p.is_boomerang and p.boomerang_phase == 2 and p.current_owner_id == p.original_shooter_id:
			var owner_b: NinjaController = _find_actor(actors, p.original_shooter_id)
			if owner_b != null and owner_b.is_alive():
				var to_owner: Vector2 = owner_b.pos - p.pos
				var dist_owner: float = to_owner.length()
				var dy_ok_b: bool = (not arena.has_elevation()) or absf(p.pos_y - (owner_b.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT)) <= 1.45
				if dist_owner <= 0.90 and dy_ok_b:
					owner_b.add_ammo_for_weapon(p.weapon_id, 1)
					p.alive = false
					feedback_out.append({"type": &"pickup", "actor_id": owner_b.actor_id, "weapon_id": p.weapon_id, "pos": p.pos, "tick": current_tick})
					continue
				var desired_d: Vector2 = to_owner / dist_owner
				var max_turn: float = deg_to_rad(240.0) * CombatTypes.TICK_DT
				var diff_a: float = p.dir.angle_to(desired_d)
				p.dir = p.dir.rotated(clampf(diff_a, -max_turn, max_turn)).normalized()
				if arena.has_elevation():
					p.slope_y = clampf(((owner_b.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT) - p.pos_y) / maxf(dist_owner, 0.6), -1.0, 1.0)

		if p.is_wire and p.wire_phase == 2:
			var owner_w: NinjaController = _find_actor(actors, p.original_shooter_id)
			if owner_w == null or not owner_w.is_alive():
				p.alive = false
				spawn_pickup(p.weapon_id, arena.find_nearest_legal_point(p.pos, 0.32), current_tick)
				continue
			var to_w: Vector2 = owner_w.pos - p.pos
			var dist_w: float = to_w.length()
			if dist_w <= 0.72:
				owner_w.add_ammo_for_weapon(p.weapon_id, 1)
				p.alive = false
				feedback_out.append({"type": &"pickup", "actor_id": owner_w.actor_id, "weapon_id": p.weapon_id, "pos": p.pos, "tick": current_tick})
				continue
			p.dir = to_w / dist_w
			if arena.has_elevation():
				p.slope_y = clampf(((owner_w.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT) - p.pos_y) / maxf(dist_w, 0.6), -1.0, 1.0)

		# Heavy Fuma Sawblade accelerates smoothly as its spinning blades bite the air!
		if p.is_heavy_saw and not p.heavy_saw_active and p.speed < p.heavy_max_speed:
			p.speed = minf(p.heavy_max_speed, p.speed + 8.5 * CombatTypes.TICK_DT)

		# Charged Pincer【八字锁剪】: flips curvature inward after first cursor crossing for figure-8 double scissor!
		if p.pincer_figure8 and p.pincer_flip_ticks > 0:
			p.pincer_flip_ticks -= 1
			if p.pincer_flip_ticks == 0:
				p.curve_direction = -p.curve_direction
				feedback_out.append({"type": &"split_burst", "actor_id": p.current_owner_id, "pos": p.pos, "tick": current_tick})

		# Midpoint curvature rotation for curve / pincer
		var half_rot: float = 0.0
		if p.curve_ticks_remaining > 0 and p.curve_angular_speed_rad > 0.0:
			half_rot = float(p.curve_direction) * p.curve_angular_speed_rad * CombatTypes.TICK_DT * 0.5
			p.dir = p.dir.rotated(half_rot).normalized()
			p.curve_ticks_remaining -= 1

		# Deterministic Gale Canyon crosswind deflects all airborne projectiles fairly!
		if wind_active and not (p.is_wire and p.wire_phase == 2):
			var vel_w: Vector2 = p.dir * p.speed + wind_dir * wind_accel * CombatTypes.TICK_DT
			if vel_w.length_squared() > 0.01:
				p.dir = vel_w.normalized()

		var total_step_dist: float = minf(p.speed * CombatTypes.TICK_DT, p.remaining_distance)
		if p.is_wire and p.wire_phase == 2:
			var owner_w2: NinjaController = _find_actor(actors, p.original_shooter_id)
			if owner_w2 != null:
				total_step_dist = minf(total_step_dist, p.pos.distance_to(owner_w2.pos))

		if total_step_dist <= 1e-6:
			_handle_range_end(p, current_tick, round_id, arena, events_out, feedback_out, attack_id_allocator)
			continue

		p.prev_pos_y = p.pos_y
		var dist_left: float = total_step_dist
		var frac_elapsed: float = 0.0
		var sub_iters: int = 0
		var has_elev: bool = arena.has_elevation()

		while dist_left > 1e-5 and p.alive and sub_iters < MAX_BOUNCE_SUBSTEPS:
			sub_iters += 1
			var sub_frac: float = dist_left / total_step_dist
			var frac_end: float = minf(1.0, frac_elapsed + sub_frac)
			var seg_start: Vector2 = p.pos
			var seg_end: Vector2 = seg_start + p.dir * dist_left
			var seg_y0: float = p.pos_y
			var seg_y1: float = p.pos_y + p.slope_y * dist_left

			# 1. Sweep against 3D terrain (outer walls, height-bounded pillars, reflective cliffs & ground surface!)
			var wall_hit := arena.sweep_circle_terrain_3d(seg_start, seg_y0, seg_end, seg_y1, p.radius)

			# 2. Sweep against all alive actors using relative motion across [frac_elapsed, frac_end]
			var best_actor: NinjaController = null
			var best_actor_t: float = 2.0
			var best_actor_contact: Vector2 = Vector2.ZERO
			for a: NinjaController in actors:
				if not a.is_alive():
					continue
				# Exclude shooter while projectile hasn't exited their body
				if a.actor_id == p.current_owner_id and not p.has_left_owner:
					continue
				# Co-op teammates never friendly-fire one another (self-ricochet still obeys has_left_owner!)
				if not friendly_fire and a.actor_id != p.current_owner_id and p.owner_team_id > 0 and a.team_id == p.owner_team_id:
					continue
				# Returning boomerang (un-parried), reeling wire, and un-parried split starburst children never self-kill original shooter!
				if a.actor_id == p.original_shooter_id and p.current_owner_id == p.original_shooter_id:
					if (p.is_boomerang and p.boomerang_phase == 2) or (p.is_wire and p.wire_phase == 2) or (p.is_split_child and p.parry_count == 0):
						continue

				var q0: Vector2 = a.prev_pos.lerp(a.pos, frac_elapsed)
				var q1: Vector2 = a.prev_pos.lerp(a.pos, frac_end)
				var ah: Dictionary = ArenaGeometry.sweep_circle_moving_circle(
					seg_start, seg_end, p.radius,
					q0, q1, tuning.actor_radius
				)
				if ah["hit"]:
					var at: float = float(ah["t"])
					if has_elev:
						var py_hit: float = lerpf(seg_y0, seg_y1, at)
						var ay_hit: float = lerpf(a.prev_pos_y, a.pos_y, lerpf(frac_elapsed, frac_end, at))
						if py_hit < ay_hit - p.radius or py_hit > ay_hit + ArenaGeometry.ACTOR_HITBOX_HEIGHT + p.radius:
							continue
					if at < best_actor_t - 1e-6 or (absf(at - best_actor_t) <= 1e-6 and (best_actor == null or a.actor_id < best_actor.actor_id)):
						best_actor_t = at
						best_actor = a
						best_actor_contact = ah["contact_point"]

			# 3. Compare terrain vs actor earliest contact (wall wins ties!)
			var wall_wins: bool = wall_hit.hit and (best_actor == null or wall_hit.t <= best_actor_t + 1e-6)
			if wall_wins:
				var traveled: float = dist_left * wall_hit.t
				p.pos = wall_hit.point + wall_hit.normal * WALL_EXIT_EPS
				p.pos_y = wall_hit.hit_y
				p.remaining_distance = maxf(0.0, p.remaining_distance - traveled)
				dist_left = maxf(0.0, dist_left - traveled)
				frac_elapsed = minf(1.0, frac_elapsed + sub_frac * wall_hit.t)
				p.trail_points.append(wall_hit.point)
				p.trail_heights.append(wall_hit.hit_y)

				var ev := CombatEvent.new()
				ev.tick = current_tick
				ev.round_id = round_id
				ev.attack_id = p.attack_id
				ev.source_id = p.current_owner_id
				ev.original_shooter_id = p.original_shooter_id
				ev.weapon_id = p.weapon_id
				ev.outcome = CombatTypes.HitOutcome.TERRAIN
				ev.contact_point = wall_hit.point
				ev.attack_direction = p.dir
				ev.bounce_count = p.bounce_count
				ev.parry_count = p.parry_count

				if wall_hit.breakable:
					# One-hit breakable Shoji paper sliding door: tears open permanently for this round!
					arena.break_wall(wall_hit.obstacle_id)
					ev.extra_tag = &"shoji_break"
					events_out.append(ev)
					feedback_out.append({
						"type": &"shoji_break",
						"obstacle_id": wall_hit.obstacle_id,
						"actor_id": p.current_owner_id,
						"pos": wall_hit.point,
						"dir": p.dir,
						"tick": current_tick,
					})
					if p.is_heavy_saw or p.is_charged or (p.is_wire and p.wire_phase == 2):
						# Heavy Fuma wheel, Charged shots, and reeling wire tear straight through paper doors!
						p.pos = wall_hit.point + p.dir * 0.06
						continue
					elif p.is_wire and p.wire_phase == 0:
						# Standard outbound wire tears paper door open and stays tethered at the doorway!
						anchor_wire_projectile(p, wall_hit.point + wall_hit.normal * 0.14, arena)
						break
					else:
						# Standard shuriken tears door open and drops retrievable pickup beside frame!
						p.alive = false
						var pk_brk: Vector2 = arena.find_nearest_legal_point(wall_hit.point + wall_hit.normal * 0.30, 0.32)
						if p.smoke_radius > 0.1:
							spawn_smoke_cloud(pk_brk, p.smoke_start_radius, p.smoke_radius, p.smoke_duration_ticks, current_tick, p.current_owner_id, p.smoke_speed_mult, p.smoke_parry_bonus_ticks)
						spawn_pickup(p.weapon_id, pk_brk, current_tick)
						break
				elif wall_hit.reflective and p.wall_bounces_remaining > 0:
					var n: Vector2 = wall_hit.normal.normalized()
					var reflected: Vector2 = p.dir - 2.0 * p.dir.dot(n) * n
					p.dir = reflected.normalized() if reflected.length_squared() > 1e-6 else n
					p.wall_bounces_remaining -= 1
					p.bounce_count += 1
					if p.ricochet_speed_gain > 1.001:
						p.speed = minf(p.ricochet_max_speed, p.speed * p.ricochet_speed_gain)
					p.bounce_points.append(wall_hit.point)
					_update_owner_exit(p, actors)
					ev.bounce_count = p.bounce_count
					ev.extra_tag = &"bounce"
					events_out.append(ev)
					if arena.is_point_inside_solid(p.pos, p.radius * 0.5):
						p.pos = arena.find_nearest_legal_point(wall_hit.point + n * 0.05, p.radius)
				elif p.is_wire and p.wire_phase == 0:
					# Outbound wire anchors cleanly at wall/cliff; next tick auto-grapples (charged) or auto-reels (standard)!
					anchor_wire_projectile(p, wall_hit.point + wall_hit.normal * 0.14, arena)
					ev.extra_tag = &"wire_anchor"
					events_out.append(ev)
					break
				elif p.is_wire and p.wire_phase == 2:
					# Reeling wire snagged on a solid wall -> snap cleanly back into owner's hand so it never loops!
					var owner_snag: NinjaController = _find_actor(actors, p.original_shooter_id)
					if owner_snag != null and owner_snag.is_alive():
						owner_snag.add_ammo_for_weapon(p.weapon_id, 1)
						feedback_out.append({"type": &"pickup", "actor_id": owner_snag.actor_id, "weapon_id": p.weapon_id, "pos": p.pos, "tick": current_tick})
					p.alive = false
					ev.extra_tag = &"wire_reel_return"
					events_out.append(ev)
					break
				elif p.is_delayed and p.delay_phase == 0:
					# Deploying delay shuriken stops safely before wall and enters hover telegraph!
					p.pos = arena.find_nearest_legal_point(wall_hit.point + wall_hit.normal * 0.24, 0.20)
					p.delay_phase = 1
					p.slope_y = 0.0
					ev.extra_tag = &"delay_anchor"
					events_out.append(ev)
					break
				elif p.is_heavy_saw and not p.heavy_saw_active and p.heavy_saw_linger_ticks > 0:
					# Heavy Fuma wheel bites into stone wall & buzzes violently for 0.55s spraying sparks!
					p.pos = arena.find_nearest_legal_point(wall_hit.point + wall_hit.normal * 0.24, 0.22)
					p.heavy_saw_active = true
					ev.extra_tag = &"heavy_saw_grind"
					events_out.append(ev)
					feedback_out.append({"type": &"heavy_crush", "actor_id": p.current_owner_id, "pos": wall_hit.point, "tick": current_tick})
					break
				else:
					# Absorbed / ground embed / out of bounces -> stop & drop pickup (+ smoke if smoke weapon)
					p.alive = false
					ev.extra_tag = &"ground_embed" if wall_hit.is_ground_hit else &"wall_stop"
					events_out.append(ev)
					var pk_pos: Vector2 = arena.find_nearest_legal_point(wall_hit.point + wall_hit.normal * 0.36, 0.32)
					if p.smoke_radius > 0.1:
						spawn_smoke_cloud(pk_pos, p.smoke_start_radius, p.smoke_radius, p.smoke_duration_ticks, current_tick, p.current_owner_id, p.smoke_speed_mult, p.smoke_parry_bonus_ticks)
					spawn_pickup(p.weapon_id, pk_pos, current_tick)
					break
			elif best_actor != null:
				var traveled_a: float = dist_left * best_actor_t
				var tick_t: float = clampf(frac_elapsed + sub_frac * best_actor_t, 0.0, 1.0)
				p.pos = best_actor_contact
				p.pos_y = lerpf(seg_y0, seg_y1, best_actor_t)
				p.remaining_distance = maxf(0.0, p.remaining_distance - traveled_a)
				p.trail_points.append(best_actor_contact)
				p.trail_heights.append(p.pos_y)
				contacts.append({
					"kind": &"projectile",
					"tick_t": tick_t,
					"attack_id": p.attack_id,
					"projectile": p,
					"source_id": p.current_owner_id,
					"original_shooter_id": p.original_shooter_id,
					"target": best_actor,
					"weapon_id": p.weapon_id,
					"contact_point": best_actor_contact,
					"incoming_dir": -p.dir.normalized(),
					"attack_dir": p.dir.normalized(),
				})
				break
			else:
				p.pos = seg_end
				p.pos_y = seg_y1
				p.remaining_distance = maxf(0.0, p.remaining_distance - dist_left)
				dist_left = 0.0
				frac_elapsed = frac_end
				_update_owner_exit(p, actors)

				# Check safe catch for reeling wire reaching owner
				if p.is_wire and p.wire_phase == 2:
					var owner_catch: NinjaController = _find_actor(actors, p.original_shooter_id)
					if owner_catch != null and p.pos.distance_to(owner_catch.pos) <= 0.75:
						owner_catch.add_ammo_for_weapon(p.weapon_id, 1)
						p.alive = false
						feedback_out.append({"type": &"pickup", "actor_id": owner_catch.actor_id, "weapon_id": p.weapon_id, "pos": p.pos, "tick": current_tick})
						break

				# On wall-less river bridge arenas:
				# - Wire kunai anchors cleanly at the legal shore/bridge edge instead of splashing/dropping!
				# - Other projectiles flying off the outer river edge splash & return pickup to dry shore.
				if not arena.outer_walls_solid_to_projectiles:
					if p.is_wire and p.wire_phase == 0 and arena.is_point_outside_bounds(p.pos, 0.0):
						anchor_wire_projectile(p, p.pos, arena)
						var ev_edge := CombatEvent.new()
						ev_edge.tick = current_tick
						ev_edge.round_id = round_id
						ev_edge.attack_id = p.attack_id
						ev_edge.source_id = p.current_owner_id
						ev_edge.original_shooter_id = p.original_shooter_id
						ev_edge.weapon_id = p.weapon_id
						ev_edge.outcome = CombatTypes.HitOutcome.TERRAIN
						ev_edge.contact_point = p.pos
						ev_edge.attack_direction = p.dir
						ev_edge.extra_tag = &"wire_anchor"
						events_out.append(ev_edge)
						break
					elif arena.is_point_outside_bounds(p.pos, 1.35):
						if p.is_wire:
							anchor_wire_projectile(p, p.pos, arena)
							break
						p.alive = false
						feedback_out.append({"type": &"water_splash", "pos": p.pos, "tick": current_tick})
						var shore_pos: Vector2 = arena.find_nearest_legal_point(p.pos, 0.36)
						spawn_pickup(p.weapon_id, shore_pos, current_tick)
						break

				if p.remaining_distance <= 0.0005:
					_handle_range_end(p, current_tick, round_id, arena, events_out, feedback_out, attack_id_allocator)
					break

		if p.alive and half_rot != 0.0 and p.bounce_count == 0:
			p.dir = p.dir.rotated(half_rot).normalized()

		if p.alive:
			# Trail-smoke weapons continuously release expanding ink-mist puffs along their flight path!
			if p.smoke_radius > 0.1:
				var moved_d: float = p.prev_pos.distance_to(p.pos)
				p.smoke_trail_accum += moved_d
				if p.smoke_trail_accum >= p.smoke_trail_spacing:
					p.smoke_trail_accum -= p.smoke_trail_spacing
					spawn_smoke_cloud(p.pos, p.smoke_start_radius, p.smoke_radius, p.smoke_duration_ticks, current_tick, p.current_owner_id, p.smoke_speed_mult, p.smoke_parry_bonus_ticks)
			p.trail_points.append(p.pos)
			p.trail_heights.append(p.pos_y)
			if p.trail_points.size() > 28:
				p.trail_points.remove_at(0)
			if p.trail_heights.size() > 28:
				p.trail_heights.remove_at(0)

	# Heavy Fuma Sawblade juggernaut effect: crushes opposing light projectiles mid-air!
	for heavy_p: ProjectileData in projectiles:
		if not heavy_p.alive or not heavy_p.is_heavy_saw:
			continue
		for other_p: ProjectileData in projectiles:
			if not other_p.alive or other_p.attack_id == heavy_p.attack_id:
				continue
			if other_p.current_owner_id == heavy_p.current_owner_id:
				continue
			if other_p.is_heavy_saw or other_p.is_lob_aoe or (other_p.is_wire and other_p.wire_phase == 1):
				continue
			if arena.has_elevation() and absf(heavy_p.pos_y - other_p.pos_y) > 0.85:
				continue
			var crush: Dictionary = ArenaGeometry.sweep_circle_moving_circle(
				heavy_p.prev_pos, heavy_p.pos, heavy_p.radius + 0.04,
				other_p.prev_pos, other_p.pos, other_p.radius
			)
			if crush["hit"]:
				if other_p.is_wire:
					anchor_wire_projectile(other_p, crush["contact_point"], arena)
				else:
					other_p.alive = false
					var drop_c: Vector2 = arena.find_nearest_legal_point(crush["contact_point"], 0.32)
					spawn_pickup(other_p.weapon_id, drop_c, current_tick)
				feedback_out.append({"type": &"heavy_crush", "actor_id": heavy_p.current_owner_id, "pos": crush["contact_point"], "tick": current_tick})

	return contacts

## Resolves landing impact for Lobbed AOE Impact weapons (Meteor Tremor Blade):
## - Normal blast: breaks nearby Shoji paper doors AFTER checking cover behind intact doors.
## - Charged blast【陨星天坠】: tears Shoji paper doors FIRST (penetrates paper doors!), hits wider 2.55m radius,
##   and bursts 4 short-range diagonal shrapnel blades around the crater!
## - Solid stone pillars/screens ALWAYS block shockwaves (never kills through solid walls).
func _detonate_lob_aoe(
	p: ProjectileData,
	current_tick: int,
	round_id: int,
	actors: Array[NinjaController],
	arena: ArenaGeometry,
	contacts_out: Array[Dictionary],
	events_out: Array[CombatEvent],
	feedback_out: Array[Dictionary],
	attack_id_allocator: Callable
) -> void:
	p.alive = false
	var impact_pos: Vector2 = arena.find_nearest_legal_point(p.lob_target_pos, 0.32)
	var impact_y: float = arena.get_ground_height(impact_pos) if arena != null else 0.0
	p.lob_current_y = impact_y
	p.pos_y = impact_y
	p.pos = impact_pos
	var blast_r: float = maxf(0.5, p.blast_radius)

	# Helper to break all breakable Shoji paper doors intersecting blast radius
	var shoji_broken_ids: Array[StringName] = []
	var break_shoji_in_blast := func() -> void:
		for box: ArenaGeometry.BoxObstacle in arena.boxes:
			if not box.breakable or box.broken:
				continue
			var clamped_pt := Vector2(
				clampf(impact_pos.x, box.min_pt.x, box.max_pt.x),
				clampf(impact_pos.y, box.min_pt.y, box.max_pt.y)
			)
			if impact_pos.distance_squared_to(clamped_pt) <= (blast_r + 0.16) * (blast_r + 0.16):
				if arena.break_wall(box.id):
					shoji_broken_ids.append(box.id)
					var bev := CombatEvent.new()
					bev.tick = current_tick
					bev.round_id = round_id
					bev.attack_id = p.attack_id
					bev.source_id = p.current_owner_id
					bev.original_shooter_id = p.original_shooter_id
					bev.weapon_id = p.weapon_id
					bev.outcome = CombatTypes.HitOutcome.TERRAIN
					bev.contact_point = clamped_pt
					bev.attack_direction = (clamped_pt - impact_pos).normalized() if clamped_pt.distance_squared_to(impact_pos) > 1e-6 else p.dir
					bev.extra_tag = &"shoji_break"
					events_out.append(bev)
					feedback_out.append({
						"type": &"shoji_break",
						"obstacle_id": box.id,
						"actor_id": p.current_owner_id,
						"pos": clamped_pt,
						"dir": bev.attack_direction,
						"tick": current_tick,
					})

	# Charged Meteor tears paper doors open BEFORE shockwave hit checks (can kill behind paper doors)
	if p.is_charged:
		break_shoji_in_blast.call()

	# Collect all alive actors inside shockwave radius with unobstructed line of sight from crater center
	var hit_limit: float = blast_r + tuning.actor_radius
	var hit_limit_sq: float = hit_limit * hit_limit
	for a: NinjaController in actors:
		if not a.is_alive():
			continue
		if not friendly_fire and a.actor_id != p.current_owner_id and p.owner_team_id > 0 and a.team_id == p.owner_team_id:
			continue
		var d_sq: float = impact_pos.distance_squared_to(a.pos)
		if d_sq > hit_limit_sq + 1e-5:
			continue
		if arena.has_elevation() and absf(a.pos_y - impact_y) > 1.35:
			continue
		# Solid walls & intact normal doors strictly block the shockwave!
		if arena.is_segment_blocked(impact_pos, a.pos, 0.05):
			continue
		var to_center: Vector2 = impact_pos - a.pos
		var inc_dir: Vector2 = to_center.normalized() if to_center.length_squared() > 1e-6 else a.facing_dir.normalized()
		contacts_out.append({
			"kind": &"aoe_blast",
			"tick_t": 0.98,
			"attack_id": p.attack_id,
			"projectile": p,
			"source_id": p.current_owner_id,
			"original_shooter_id": p.original_shooter_id,
			"target": a,
			"weapon_id": p.weapon_id,
			"contact_point": a.pos,
			"blast_center": impact_pos,
			"blast_radius": blast_r,
			"block_stamina_cost": p.block_stamina_cost_override if p.block_stamina_cost_override > 0.0 else 45.0,
			"is_charged": p.is_charged,
			"incoming_dir": inc_dir,
			"attack_dir": -inc_dir,
		})

	# Standard Meteor still shatters nearby Shoji doors on impact, opening sightlines for follow-ups
	if not p.is_charged:
		break_shoji_in_blast.call()

	# Charged【陨星天坠】: burst 4 diagonal short-range shrapnel blades around crater!
	if p.is_charged and p.charged_shrapnel_count > 0 and attack_id_allocator.is_valid():
		var vgid_m: int = _next_volley_id
		_next_volley_id += 1
		var base_d: Vector2 = p.dir.normalized() if p.dir.length_squared() > 1e-6 else Vector2(0.0, -1.0)
		for ri in range(p.charged_shrapnel_count):
			var ang: float = (float(ri) + 0.5) * (TAU / float(p.charged_shrapnel_count))
			var cdir: Vector2 = base_d.rotated(ang).normalized()
			var sp_origin: Vector2 = impact_pos + cdir * 0.14
			if arena.is_segment_blocked(impact_pos, sp_origin, 0.05):
				continue
			var cp := ProjectileData.new()
			cp.attack_id = int(attack_id_allocator.call())
			cp.weapon_id = p.weapon_id
			cp.original_shooter_id = p.original_shooter_id
			cp.current_owner_id = p.current_owner_id
			cp.owner_team_id = p.owner_team_id
			cp.pos = sp_origin
			cp.prev_pos = impact_pos
			cp.pos_y = impact_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
			cp.prev_pos_y = cp.pos_y
			cp.slope_y = 0.0
			cp.dir = cdir
			cp.speed = p.charged_shrapnel_speed
			cp.radius = 0.08
			cp.base_flight_radius = 0.08
			cp.radius_scale = 0.88
			cp.remaining_distance = p.charged_shrapnel_distance
			cp.max_distance = p.charged_shrapnel_distance
			cp.is_split = false
			cp.is_split_child = true
			cp.is_charged = true
			cp.volley_group_id = vgid_m
			cp.has_left_owner = true
			cp.defer_move_until_tick = current_tick + 1
			cp.alive = true
			cp.trail_points.append(impact_pos)
			cp.trail_heights.append(cp.pos_y)
			projectiles.append(cp)

	# Blade lodges in crater as a retrievable pickup (conserved across the whole round!)
	spawn_pickup(p.weapon_id, impact_pos, current_tick)

	var ev := CombatEvent.new()
	ev.tick = current_tick
	ev.round_id = round_id
	ev.attack_id = p.attack_id
	ev.source_id = p.current_owner_id
	ev.original_shooter_id = p.original_shooter_id
	ev.weapon_id = p.weapon_id
	ev.outcome = CombatTypes.HitOutcome.TERRAIN
	ev.contact_point = impact_pos
	ev.attack_direction = p.dir
	ev.extra_tag = &"meteor_impact"
	events_out.append(ev)
	feedback_out.append({
		"type": &"meteor_impact",
		"actor_id": p.current_owner_id,
		"pos": impact_pos,
		"radius": blast_r,
		"is_charged": p.is_charged,
		"tick": current_tick,
	})

func _handle_range_end(
	p: ProjectileData,
	current_tick: int,
	round_id: int,
	arena: ArenaGeometry,
	events_out: Array[CombatEvent],
	feedback_out: Array[Dictionary],
	attack_id_allocator: Callable
) -> void:
	if p.is_boomerang and p.boomerang_phase == 0:
		p.boomerang_phase = 1
		return
	if p.is_wire:
		anchor_wire_projectile(p, p.pos, arena)
		return
	if p.is_delayed and p.delay_phase == 0:
		p.delay_phase = 1
		p.slope_y = 0.0
		return
	if p.is_heavy_saw and not p.heavy_saw_active and p.heavy_saw_linger_ticks > 0:
		p.heavy_saw_active = true
		feedback_out.append({"type": &"heavy_crush", "actor_id": p.current_owner_id, "pos": p.pos, "tick": current_tick})
		return
	if p.is_split and not p.is_split_child and attack_id_allocator.is_valid():
		_detonate_split_projectile(p, current_tick, round_id, arena, events_out, feedback_out, attack_id_allocator)
		return

	p.alive = false
	var drop_pos: Vector2 = arena.find_nearest_legal_point(p.pos, 0.32)
	if p.smoke_radius > 0.1:
		spawn_smoke_cloud(drop_pos, p.smoke_start_radius, p.smoke_radius, p.smoke_duration_ticks, current_tick, p.current_owner_id, p.smoke_speed_mult, p.smoke_parry_bonus_ticks)
	spawn_pickup(p.weapon_id, drop_pos, current_tick)

func prune_dead() -> void:
	var kept_proj: Array[ProjectileData] = []
	for p: ProjectileData in projectiles:
		if p.alive:
			kept_proj.append(p)
	projectiles = kept_proj

	var kept_pickups: Array[PickupData] = []
	for pk: PickupData in pickups:
		if pk.alive:
			kept_pickups.append(pk)
	pickups = kept_pickups

func step_pickups(
	current_tick: int,
	actors: Array[NinjaController],
	arena: ArenaGeometry
) -> Array[Dictionary]:
	var picked_events: Array[Dictionary] = []
	for pk: PickupData in pickups:
		if not pk.alive:
			continue
		if pk.expire_tick > 0 and current_tick >= pk.expire_tick:
			pk.alive = false
			continue

		var best_actor: NinjaController = null
		var best_dist_sq: float = tuning.pickup_radius * tuning.pickup_radius + 1e-5
		for a: NinjaController in actors:
			if not a.is_alive():
				continue
			if not a.can_accept_ammo_for_weapon(pk.weapon_id):
				continue
			var d_sq: float = a.pos.distance_squared_to(pk.pos)
			if d_sq > tuning.pickup_radius * tuning.pickup_radius + 1e-5:
				continue
			if arena.has_elevation() and absf(a.pos_y - arena.get_ground_height(pk.pos)) > ArenaGeometry.MELEE_MAX_HEIGHT_DIFF:
				continue
			if arena.is_segment_blocked(a.pos, pk.pos, 0.02):
				continue
			if best_actor == null or d_sq < best_dist_sq - 1e-6 or (absf(d_sq - best_dist_sq) <= 1e-6 and a.actor_id < best_actor.actor_id):
				best_actor = a
				best_dist_sq = d_sq

		if best_actor != null:
			best_actor.add_ammo_for_weapon(pk.weapon_id, 1)
			pk.alive = false
			picked_events.append({
				"type": &"pickup",
				"actor_id": best_actor.actor_id,
				"weapon_id": pk.weapon_id,
				"pos": pk.pos,
				"tick": current_tick,
			})
	prune_dead()
	return picked_events

func _find_actor(actors: Array[NinjaController], actor_id: int) -> NinjaController:
	for a: NinjaController in actors:
		if a.actor_id == actor_id:
			return a
	return null

func _update_owner_exit(p: ProjectileData, actors: Array[NinjaController]) -> void:
	if p.has_left_owner:
		return
	for a: NinjaController in actors:
		if a.actor_id == p.current_owner_id:
			if _has_exited_actor(p.pos, p.radius, a.pos, tuning.actor_radius):
				p.has_left_owner = true
			return
	p.has_left_owner = true

func _has_exited_actor(proj_pos: Vector2, proj_r: float, actor_pos: Vector2, actor_r: float) -> bool:
	return proj_pos.distance_to(actor_pos) > (actor_r + proj_r + 0.02)
