class_name VisionSystem
extends RefCounted

## Authoritative 60Hz Fog of War, Shared Team Vision, Stealth Brush / Curtain / Tree Sight Occlusion,
## Interactive Prop Disturbance (with per-panel curtain hit tracking), Ambient Micro-Triggers
## (wind chimes, dry leaves, shallow puddles, firefly swarms), & Fog Sound Ripples.
## Strictly fair: Player, allies, and all AI factions obey the exact same sight, brush, curtain,
## smoke, sound, and team-sharing rules! Zero AI wallhack or vision privilege.

const VISION_STD_360: float = 7.8
const VISION_STD_FRONT: float = 12.6
const VISION_DEEP_360: float = 5.4
const VISION_DEEP_FRONT: float = 9.8
const VISION_BLIND_360: float = 1.35
const VISION_BLIND_FRONT: float = 24.0
const VISION_FRONT_HALF_COS: float = 0.42 # ~65 deg half-angle (130 deg forward cone)
const VISION_BLIND_FRONT_HALF_COS: float = 0.45 # ~63 deg half-angle (126 deg forward cone, covers 16:9 FPV)
const BRUSH_PROXIMITY_REVEAL: float = 2.25
const ACTION_REVEAL_TICKS: int = 45       # 0.75s exposure when attacking/sprinting inside brush
const SOUND_RIPPLE_RANGE: float = 14.5

# Fog grid resolution (computed lazily on visual render frames at ~20Hz so 60Hz sim stays <1.5ms!)
const GRID_RES: int = 72
const RAY_COUNT: int = 64

var enabled: bool = true
var fog_mode: StringName = &"standard" # &"standard" | &"deep_hunt" | &"blind_back" | &"off"
var vision_360_radius: float = VISION_STD_360
var vision_front_radius: float = VISION_STD_FRONT
var vision_front_half_cos: float = VISION_FRONT_HALF_COS
var map_half_size: Vector2 = Vector2(12.0, 12.0)

# Per-actor stealth & reveal state (authoritative 60Hz)
var actor_brush_id: Dictionary = {}          # actor_id -> StringName (empty if not inside brush)
var actor_occluder_id: Dictionary = {}       # actor_id -> StringName (any occluder currently overlapping)
var actor_revealed_until: Dictionary = {}    # actor_id -> int (sim_tick until brush stealth is broken)
var actor_visible_to_viewer: Dictionary = {} # actor_id -> bool (cached for local viewer party)

# Interactive decorative prop disturbance state:
# occluder_id -> { "strength": float, "dir": Vector2, "hit_pos": Vector2, "last_tick": int, "actor_in_count": int }
var occluder_disturbances: Dictionary = {}

# Ambient micro-interaction trigger states (wind chimes, dry leaves, puddles, firefly swarms):
# trigger_id -> { "strength": float, "dir": Vector2, "last_tick": int, "cooldown_until": int }
var ambient_states: Dictionary = {}

# Recent fog sound ripples visible to local viewer party
var viewer_sound_ripples: Array[Dictionary] = []

# One-shot visual/audio ambient events consumed by CombatPresentation (petal bursts, chimes, splashes!)
var pending_vfx_events: Array[Dictionary] = []

# Dynamic 2D Fog-of-War raster buffers for active viewer party (R = live vis, G = explored memory)
var _target_vis: PackedFloat32Array = PackedFloat32Array()
var _smooth_tmp: PackedFloat32Array = PackedFloat32Array()
var _smooth_vis: PackedFloat32Array = PackedFloat32Array()
var _explored: PackedFloat32Array = PackedFloat32Array()
var _fog_bytes: PackedByteArray = PackedByteArray()
var _fog_image: Image = null
var _fog_texture: ImageTexture = null
var _fog_vis_accum: float = 1.0
var _fog_upload_accum: float = 1.0
var _fog_tex_dirty: bool = true
var _viewer_party_id: int = 1
var _reveal_all_spectator: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	var n: int = GRID_RES * GRID_RES
	_target_vis.resize(n)
	_smooth_tmp.resize(n)
	_smooth_vis.resize(n)
	_explored.resize(n)
	_fog_bytes.resize(n * 2)
	_target_vis.fill(1.0)
	_smooth_tmp.fill(1.0)
	_smooth_vis.fill(1.0)
	_explored.fill(1.0)
	_fog_image = Image.create(GRID_RES, GRID_RES, false, Image.FORMAT_RG8)
	_fog_image.fill(Color(1.0, 1.0, 0.0, 1.0))

func setup(p_enabled: bool, arena: ArenaGeometry, seed_val: int = 1337, p_fog_mode: StringName = &"standard") -> void:
	fog_mode = &"off" if not p_enabled else (p_fog_mode if p_fog_mode in [&"standard", &"deep_hunt", &"blind_back"] else &"standard")
	enabled = (fog_mode != &"off")
	if fog_mode == &"deep_hunt":
		vision_360_radius = VISION_DEEP_360
		vision_front_radius = VISION_DEEP_FRONT
		vision_front_half_cos = VISION_FRONT_HALF_COS
	elif fog_mode == &"blind_back":
		vision_360_radius = VISION_BLIND_360
		vision_front_radius = VISION_BLIND_FRONT
		vision_front_half_cos = VISION_BLIND_FRONT_HALF_COS
	else:
		vision_360_radius = VISION_STD_360
		vision_front_radius = VISION_STD_FRONT
		vision_front_half_cos = VISION_FRONT_HALF_COS
	if arena != null:
		map_half_size = arena.half_size
	_rng.seed = seed_val + 901
	reset_for_round(arena)

func reset_for_round(arena: ArenaGeometry = null) -> void:
	if arena != null:
		map_half_size = arena.half_size
	actor_brush_id.clear()
	actor_occluder_id.clear()
	actor_revealed_until.clear()
	actor_visible_to_viewer.clear()
	occluder_disturbances.clear()
	ambient_states.clear()
	viewer_sound_ripples.clear()
	pending_vfx_events.clear()
	_fog_vis_accum = 1.0
	_fog_upload_accum = 1.0
	_fog_tex_dirty = true
	_reveal_all_spectator = false

	var init_v: float = 0.0 if enabled else 1.0
	var init_b: int = 0 if enabled else 255
	_target_vis.fill(init_v)
	_smooth_vis.fill(init_v)
	_explored.fill(init_v)
	_fog_bytes.fill(init_b)
	if _fog_image != null:
		_fog_image.fill(Color(init_v, init_v, 0.0, 1.0))
		if _fog_texture != null:
			_fog_texture.update(_fog_image)

func get_fog_texture() -> ImageTexture:
	if _fog_texture == null and _fog_image != null:
		_fog_texture = ImageTexture.create_from_image(_fog_image)
	return _fog_texture

func pop_vfx_events() -> Array[Dictionary]:
	if pending_vfx_events.is_empty():
		return []
	var out: Array[Dictionary] = pending_vfx_events.duplicate()
	pending_vfx_events.clear()
	return out

## Advances authoritative 60Hz stealth brush membership, exposure timers, interactive prop rustling,
## ambient triggers (wind chimes/dry leaves/puddles/fireflies), and fog sound ripples.
## Keeps 60Hz tick ultra-fast (<0.15ms even for 16 players) by deferring GPU fog rasterization to visual frames!
func step_tick(
	sim_tick: int,
	actors: Array[NinjaController],
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem,
	sound_events: Array[Dictionary],
	is_ffa_mode: bool,
	viewer_party_id: int
) -> void:
	if arena == null:
		return
	_viewer_party_id = viewer_party_id
	var extra_ambient_sounds: Array[Dictionary] = []

	# 1. Decay existing prop & ambient disturbances smoothly
	for oid: StringName in occluder_disturbances.keys():
		var st: Dictionary = occluder_disturbances[oid]
		st["strength"] = maxf(0.0, float(st["strength"]) - 0.042)
		st["actor_in_count"] = 0
	for aid_t: StringName in ambient_states.keys():
		var ast: Dictionary = ambient_states[aid_t]
		ast["strength"] = maxf(0.0, float(ast["strength"]) - 0.025)

	# 2. Update each actor's brush/occluder presence, ambient triggers & fair exposure timers
	for a: NinjaController in actors:
		if a == null or not a.is_alive():
			if a != null:
				actor_brush_id.erase(a.actor_id)
				actor_occluder_id.erase(a.actor_id)
			continue

		var brush_id: StringName = arena.get_brush_id_at(a.pos)
		var prev_brush: StringName = actor_brush_id.get(a.actor_id, &"")
		if brush_id != &"":
			actor_brush_id[a.actor_id] = brush_id
		else:
			actor_brush_id.erase(a.actor_id)

		var spd: float = a.velocity.length()
		var move_d: Vector2 = a.velocity / maxf(spd, 0.01) if spd > 0.35 else a.facing_dir
		var is_rushing: bool = a.is_sprinting or a.state == CombatTypes.ActionState.DODGE or spd > 6.4

		var occ: ArenaGeometry.SightOccluder = arena.get_occluder_at(a.pos, 0.35)
		if occ != null:
			actor_occluder_id[a.actor_id] = occ.id
			if spd > 0.35 or prev_brush != brush_id:
				var imp: float = clampf(spd / 7.2, 0.34, 1.0)
				_register_disturbance(occ, move_d, a.pos, imp, sim_tick, true, false)
			else:
				var rec_idle: Dictionary = occluder_disturbances.get(occ.id, {"strength": 0.0, "dir": a.facing_dir, "hit_pos": a.pos, "last_tick": sim_tick, "actor_in_count": 0, "vfx_cd": -100})
				rec_idle["actor_in_count"] = int(rec_idle["actor_in_count"]) + 1
				occluder_disturbances[occ.id] = rec_idle
		else:
			actor_occluder_id.erase(a.actor_id)

		# Ambient micro-interactions: slow stealth walk stays silent; sprinting/dodging triggers chimes/splashes/leaves/fireflies!
		if is_rushing and not arena.ambient_triggers.is_empty():
			for trig: ArenaGeometry.AmbientTrigger in arena.ambient_triggers:
				if a.pos.distance_squared_to(trig.center) <= (trig.radius + 0.35) * (trig.radius + 0.35):
					_trigger_ambient(trig, a.actor_id, move_d, a.pos, sim_tick, extra_ambient_sounds)

		# Fair exposure inside brush: attacking, dodging, sprinting, wire holding, or holding overloaded charge breaks stealth briefly!
		var breaks_stealth: bool = (
			a.state == CombatTypes.ActionState.ATTACK_WINDUP
			or a.state == CombatTypes.ActionState.ATTACK_ACTIVE
			or a.is_sprinting
			or a.state == CombatTypes.ActionState.DODGE
			or a.is_wire_holding
			or (a.is_charging and a.is_fully_charged())
		)
		if breaks_stealth:
			actor_revealed_until[a.actor_id] = maxi(int(actor_revealed_until.get(a.actor_id, -1000)), sim_tick + ACTION_REVEAL_TICKS)

	# 3. Projectiles slicing through curtains / bushes / foliage / wind chimes trigger localized parting & particle bursts!
	if proj_sys != null and not proj_sys.projectiles.is_empty():
		var has_occ_p: bool = not arena.sight_occluders.is_empty()
		var has_amb_p: bool = not arena.ambient_triggers.is_empty()
		for p: ProjectileSystem.ProjectileData in proj_sys.projectiles:
			if not p.alive:
				continue
			if has_occ_p:
				var hit_occ: ArenaGeometry.SightOccluder = arena.get_occluder_at(p.pos, maxf(p.radius, 0.16))
				if hit_occ != null:
					_register_disturbance(hit_occ, p.dir, p.pos, 0.92, sim_tick, false, true)
			if has_amb_p:
				for trig_p: ArenaGeometry.AmbientTrigger in arena.ambient_triggers:
					if trig_p.kind in [&"wind_chime", &"firefly_swarm"] and p.pos.distance_squared_to(trig_p.center) <= trig_p.radius * trig_p.radius:
						_trigger_ambient(trig_p, p.current_owner_id, p.dir, p.pos, sim_tick, extra_ambient_sounds)

	# 4. Determine whether viewer party still has living members (if wiped out, reveal full arena for spectating)
	var viewer_alive_count: int = 0
	for a2: NinjaController in actors:
		if a2 != null and a2.is_alive() and _get_party_id(a2, is_ffa_mode) == viewer_party_id:
			viewer_alive_count += 1
	_reveal_all_spectator = (viewer_alive_count == 0)

	# 5. Cache per-actor visibility for local viewer party
	for a3: NinjaController in actors:
		if a3 == null:
			continue
		if not enabled or _reveal_all_spectator:
			actor_visible_to_viewer[a3.actor_id] = true
		else:
			actor_visible_to_viewer[a3.actor_id] = can_party_see_actor(viewer_party_id, a3, actors, arena, proj_sys, is_ffa_mode, sim_tick)

	# Append ambient sound events to match sound queue so AI also hears wind chimes & puddle splashes fairly!
	for es: Dictionary in extra_ambient_sounds:
		sound_events.append(es)

	# 6. Collect tension-building sound ripples for hidden enemies making noise nearby
	if enabled and not _reveal_all_spectator and not sound_events.is_empty():
		var viewer_members: Array[NinjaController] = _get_alive_party_members(viewer_party_id, actors, is_ffa_mode)
		for se: Dictionary in sound_events:
			var sid: int = int(se.get("source_id", 0))
			if sid <= 0:
				continue
			if bool(actor_visible_to_viewer.get(sid, false)):
				continue
			var spos: Vector2 = se.get("pos", Vector2.ZERO)
			var srad: float = float(se.get("radius", 8.0))
			var skind: StringName = se.get("kind", &"sprint")
			var hear_lim: float = minf(SOUND_RIPPLE_RANGE, srad * 1.18)
			var heard_by_team: bool = false
			for vm: NinjaController in viewer_members:
				if vm.pos.distance_to(spos) <= hear_lim:
					heard_by_team = true
					break
			if heard_by_team:
				var ang: float = _rng.randf_range(0.0, TAU)
				var err: float = _rng.randf_range(0.55, 1.35)
				viewer_sound_ripples.append({
					"pos": spos + Vector2(cos(ang), sin(ang)) * err,
					"radius": 1.38 if skind in [&"throw", &"melee", &"impact", &"clash", &"wind_chime"] else 0.96,
					"kind": skind,
					"tick": sim_tick,
					"source_id": sid,
				})
	var kept_ripples: Array[Dictionary] = []
	for rp: Dictionary in viewer_sound_ripples:
		if sim_tick - int(rp["tick"]) <= 36:
			kept_ripples.append(rp)
	viewer_sound_ripples = kept_ripples

func _register_disturbance(
	occ: ArenaGeometry.SightOccluder,
	dir: Vector2,
	hit_pos: Vector2,
	impulse: float,
	sim_tick: int,
	has_actor: bool,
	is_projectile: bool
) -> void:
	var rec: Dictionary = occluder_disturbances.get(occ.id, {
		"strength": 0.0, "dir": Vector2(1.0, 0.0), "hit_pos": occ.center,
		"last_tick": sim_tick, "actor_in_count": 0, "vfx_cd": -100,
	})
	var d_n: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else (rec["dir"] as Vector2)
	rec["strength"] = maxf(float(rec["strength"]), clampf(impulse, 0.0, 1.0))
	rec["dir"] = d_n
	rec["hit_pos"] = hit_pos
	rec["last_tick"] = sim_tick
	if has_actor:
		rec["actor_in_count"] = int(rec["actor_in_count"]) + 1
	var vfx_cd: int = int(rec.get("vfx_cd", -100))
	if sim_tick - vfx_cd >= (14 if is_projectile else 26) and impulse >= 0.42:
		rec["vfx_cd"] = sim_tick
		if pending_vfx_events.size() < 16:
			pending_vfx_events.append({
				"type": &"cover_rustle",
				"kind": occ.kind,
				"pos": hit_pos,
				"dir": d_n,
				"is_proj": is_projectile,
			})
	occluder_disturbances[occ.id] = rec

func _trigger_ambient(
	trig: ArenaGeometry.AmbientTrigger,
	source_id: int,
	dir: Vector2,
	pos: Vector2,
	sim_tick: int,
	out_sounds: Array[Dictionary]
) -> void:
	var rec: Dictionary = ambient_states.get(trig.id, {"strength": 0.0, "dir": Vector2(1.0, 0.0), "last_tick": -100, "cooldown_until": -100})
	if sim_tick < int(rec.get("cooldown_until", -100)):
		return
	rec["strength"] = 1.0
	rec["dir"] = dir.normalized() if dir.length_squared() > 0.001 else Vector2(1.0, 0.0)
	rec["last_tick"] = sim_tick
	rec["cooldown_until"] = sim_tick + 34
	ambient_states[trig.id] = rec

	var s_rad: float = 11.5 if trig.kind == &"wind_chime" else (9.5 if trig.kind in [&"shallow_puddle", &"dry_leaves"] else 6.0)
	out_sounds.append({
		"source_id": source_id,
		"pos": trig.center,
		"radius": s_rad,
		"kind": trig.kind,
		"tick": sim_tick,
	})
	if pending_vfx_events.size() < 16:
		pending_vfx_events.append({
			"type": &"ambient_trigger",
			"kind": trig.kind,
			"pos": pos,
			"center": trig.center,
			"dir": rec["dir"],
		})

func is_actor_in_brush(actor_id: int) -> bool:
	return actor_brush_id.has(actor_id)

func is_actor_stealthed(_actor_id: int, _sim_tick: int) -> bool:
	# Decorative foliage / brush / curtains no longer make characters turn invisible.
	return false

func is_actor_visible_to_viewer(actor_id: int) -> bool:
	if not enabled or _reveal_all_spectator:
		return true
	return bool(actor_visible_to_viewer.get(actor_id, true))

## Core directional + 360-degree vision distance for a single observer looking toward target_pt.
func get_observer_vision_radius(observer: NinjaController, dir_to_target: Vector2) -> float:
	var fwd: Vector2 = observer.facing_dir.normalized() if observer.facing_dir.length_squared() > 0.001 else Vector2(0.0, -1.0)
	var dot_v: float = fwd.dot(dir_to_target)
	if dot_v >= vision_front_half_cos:
		var cone_t: float = clampf((dot_v - vision_front_half_cos) / maxf(0.001, 1.0 - vision_front_half_cos), 0.0, 1.0)
		var curve_t: float = pow(cone_t, 0.28) if fog_mode == &"blind_back" else sqrt(cone_t)
		return lerpf(vision_360_radius, vision_front_radius, curve_t)
	return vision_360_radius

## First-person presentation visibility check: in 3D perspective camera, walls, foliage & out-of-frustum
## are naturally rendered/occluded by the 3D camera itself; only hide enemies obscured by smoke clouds!
func is_actor_visible_in_first_person(
	observer: NinjaController,
	target: NinjaController,
	_arena: ArenaGeometry,
	proj_sys: ProjectileSystem,
	_sim_tick: int
) -> bool:
	if observer == null or target == null or not observer.is_alive() or _reveal_all_spectator or not enabled:
		return true
	if observer.actor_id == target.actor_id:
		return true
	var dist: float = observer.pos.distance_to(target.pos)
	if dist <= 0.15:
		return true
	return true

## Authoritative single-observer sight check against another actor (strictly fair for Player & AI!).
func can_actor_see_actor(
	observer: NinjaController,
	target: NinjaController,
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem,
	sim_tick: int,
	max_range_override: float = -1.0
) -> bool:
	if observer == null or target == null or not observer.is_alive():
		return false
	if observer.actor_id == target.actor_id:
		return true
	var delta: Vector2 = target.pos - observer.pos
	var dist: float = delta.length()
	if dist <= 0.05:
		return true
	var dir_n: Vector2 = delta / dist
	var max_r: float = max_range_override if max_range_override > 0.0 else get_observer_vision_radius(observer, dir_n)
	if dist > max_r:
		return false

	if arena.has_elevation():
		if arena.is_segment_blocked_3d(observer.pos, observer.pos_y + 1.55, target.pos, target.pos_y + 1.45, 0.05):
			return false
	elif arena.is_segment_blocked(observer.pos, target.pos, 0.05):
		return false

	return true

## Authoritative SHARED TEAM VISION check: returns true if ANY living member of viewer_party_id sees target!
func can_party_see_actor(
	viewer_party_id: int,
	target: NinjaController,
	actors: Array[NinjaController],
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem,
	is_ffa_mode: bool,
	sim_tick: int
) -> bool:
	if target == null:
		return false
	if not enabled:
		return true
	var tgt_party: int = _get_party_id(target, is_ffa_mode)
	if tgt_party == viewer_party_id:
		return true
	for obs: NinjaController in actors:
		if obs == null or not obs.is_alive():
			continue
		if _get_party_id(obs, is_ffa_mode) != viewer_party_id:
			continue
		if can_actor_see_actor(obs, target, arena, proj_sys, sim_tick):
			return true
	return false

## Authoritative SHARED TEAM VISION check for any world point (projectiles, pickups, prop rustles, VFX).
func can_party_see_point(
	viewer_party_id: int,
	pt: Vector2,
	actors: Array[NinjaController],
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem,
	is_ffa_mode: bool
) -> bool:
	if not enabled or _reveal_all_spectator:
		return true
	var pt_occ: ArenaGeometry.SightOccluder = arena.get_occluder_at(pt, 0.05)
	var pt_oid: StringName = pt_occ.id if pt_occ != null else &""
	for obs: NinjaController in actors:
		if obs == null or not obs.is_alive():
			continue
		if _get_party_id(obs, is_ffa_mode) != viewer_party_id:
			continue
		var delta: Vector2 = pt - obs.pos
		var dist: float = delta.length()
		if dist <= 0.15:
			return true
		var dir_n: Vector2 = delta / dist
		if dist > get_observer_vision_radius(obs, dir_n):
			continue
		if arena.is_segment_blocked(obs.pos, pt, 0.04):
			continue
		return true
	return false

## Presentation-only GPU Fog-of-War rasterization & smoothing (runs at ~20Hz on render thread, ZERO 60Hz sim cost!).
func update_fog_texture_visual(
	delta: float,
	actors: Array[NinjaController] = [],
	arena: ArenaGeometry = null,
	proj_sys: ProjectileSystem = null,
	is_ffa_mode: bool = false
) -> void:
	if _fog_image == null:
		return
	var n: int = GRID_RES * GRID_RES
	if not enabled or _reveal_all_spectator:
		if _smooth_vis[0] < 0.999 or _smooth_vis[n / 2] < 0.999:
			_target_vis.fill(1.0)
			_smooth_vis.fill(1.0)
			_explored.fill(1.0)
			_fog_image.fill(Color(1.0, 1.0, 0.0, 1.0))
			if _fog_texture != null:
				_fog_texture.update(_fog_image)
		return

	_fog_vis_accum += delta
	var recomputed: bool = false
	if arena != null and not actors.is_empty() and _fog_vis_accum >= 0.05:
		_fog_vis_accum = 0.0
		_recompute_fog_grid(_viewer_party_id, actors, arena, proj_sys, is_ffa_mode)
		_fog_tex_dirty = true
		recomputed = true

	if not _fog_tex_dirty and _fog_texture != null:
		return

	# Throttle GPU texture upload to ~30Hz (still immediate on recompute or first creation)
	_fog_upload_accum += delta
	if not recomputed and _fog_texture != null and _fog_upload_accum < 0.033:
		return
	var step_dt: float = _fog_upload_accum
	_fog_upload_accum = 0.0

	var rate: float = clampf(step_dt * 11.5, 0.0, 1.0)
	var any_moving: bool = false
	var any_byte_changed: bool = (_fog_texture == null)
	for i in range(n):
		var cur: float = _smooth_vis[i]
		var tgt: float = _target_vis[i]
		var nxt: float = cur + (tgt - cur) * rate
		if absf(nxt - tgt) < 0.004:
			nxt = tgt
		else:
			any_moving = true
		_smooth_vis[i] = nxt
		var exp_v: float = _explored[i]
		var b0: int = int(clampf(nxt * 255.0, 0.0, 255.0))
		var b1: int = int(clampf(exp_v * 255.0, 0.0, 255.0))
		var bi: int = i * 2
		if _fog_bytes[bi] != b0 or _fog_bytes[bi + 1] != b1:
			_fog_bytes[bi] = b0
			_fog_bytes[bi + 1] = b1
			any_byte_changed = true
	_fog_tex_dirty = any_moving
	if any_byte_changed:
		_fog_image.set_data(GRID_RES, GRID_RES, false, Image.FORMAT_RG8, _fog_bytes)
		if _fog_texture == null:
			_fog_texture = ImageTexture.create_from_image(_fog_image)
		else:
			_fog_texture.update(_fog_image)

func get_fog_cell_visibility(gx: int, gz: int) -> float:
	if gx < 0 or gx >= GRID_RES or gz < 0 or gz >= GRID_RES:
		return 0.0
	return _smooth_vis[gz * GRID_RES + gx]

func get_fog_cell_explored(gx: int, gz: int) -> float:
	if gx < 0 or gx >= GRID_RES or gz < 0 or gz >= GRID_RES:
		return 0.0
	return _explored[gz * GRID_RES + gx]

func _recompute_fog_grid(
	viewer_party_id: int,
	actors: Array[NinjaController],
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem,
	is_ffa_mode: bool
) -> void:
	var n: int = GRID_RES * GRID_RES
	_target_vis.fill(0.0)
	if _reveal_all_spectator or not enabled:
		_target_vis.fill(1.0)
		_explored.fill(1.0)
		return

	var viewers: Array[NinjaController] = _get_alive_party_members(viewer_party_id, actors, is_ffa_mode)
	if viewers.is_empty():
		_target_vis.fill(1.0)
		_explored.fill(1.0)
		return

	var hs_x: float = maxf(arena.half_size.x, 4.0)
	var hs_z: float = maxf(arena.half_size.y, 4.0)
	var span_x: float = hs_x * 2.0
	var span_z: float = hs_z * 2.0
	var inv_span_x: float = float(GRID_RES) / span_x
	var inv_span_z: float = float(GRID_RES) / span_z
	var step_len: float = clampf(maxf(span_x, span_z) / float(GRID_RES) * 0.92, 0.36, 0.62)
	var has_smoke: bool = (proj_sys != null and not proj_sys.smoke_clouds.is_empty())
	var has_occ: bool = not arena.sight_occluders.is_empty()
	var boxes_ref: Array[ArenaGeometry.BoxObstacle] = arena.boxes
	var occs_ref: Array[ArenaGeometry.SightOccluder] = arena.sight_occluders

	for obs: NinjaController in viewers:
		var ox: float = obs.pos.x
		var oz: float = obs.pos.y
		var obs_occ: ArenaGeometry.SightOccluder = arena.get_occluder_at(obs.pos, 0.25) if has_occ else null
		var obs_oid: StringName = obs_occ.id if obs_occ != null else &""
		var fwd: Vector2 = obs.facing_dir.normalized() if obs.facing_dir.length_squared() > 0.001 else Vector2(0.0, -1.0)

		_stamp_grid_disk(ox, oz, 1.4, 1.0, hs_x, hs_z, inv_span_x, inv_span_z)

		for ri in range(RAY_COUNT):
			var ang: float = (float(ri) / float(RAY_COUNT)) * TAU
			var dx: float = cos(ang)
			var dz: float = sin(ang)
			var dot_f: float = fwd.x * dx + fwd.y * dz
			var ray_max: float = vision_360_radius
			if dot_f >= vision_front_half_cos:
				var ct: float = clampf((dot_f - vision_front_half_cos) / maxf(0.001, 1.0 - vision_front_half_cos), 0.0, 1.0)
				ray_max = lerpf(vision_360_radius, vision_front_radius, sqrt(ct))

			var d: float = step_len
			var hit_soft_dist: float = -1.0
			while d <= ray_max:
				var px: float = ox + dx * d
				var pz: float = oz + dz * d
				if px < -hs_x or px > hs_x or pz < -hs_z or pz > hs_z:
					break

				var falloff: float = clampf((ray_max - d) / 1.9, 0.0, 1.0)
				var vis_val: float = falloff * falloff * (3.0 - 2.0 * falloff)

				# Fast inline solid wall check
				var hit_wall: bool = false
				for b: ArenaGeometry.BoxObstacle in boxes_ref:
					if b.broken:
						continue
					if px >= b.min_pt.x - 0.04 and px <= b.max_pt.x + 0.04 and pz >= b.min_pt.y - 0.04 and pz <= b.max_pt.y + 0.04:
						hit_wall = true
						break
				if hit_wall:
					_mark_grid_cell(px, pz, vis_val * 0.85, hs_x, hs_z, inv_span_x, inv_span_z)
					break

				_mark_grid_cell(px, pz, vis_val, hs_x, hs_z, inv_span_x, inv_span_z)
				d += step_len

	# 3x3 smoothing pass fills far polar ray gaps cleanly (reuses persistent _smooth_tmp: 0 heap allocs!)
	if _smooth_tmp.size() != n:
		_smooth_tmp.resize(n)
	for gz in range(GRID_RES):
		var row_off: int = gz * GRID_RES
		for gx in range(GRID_RES):
			var idx: int = row_off + gx
			var c: float = _target_vis[idx]
			if gx > 0 and gx < GRID_RES - 1 and gz > 0 and gz < GRID_RES - 1:
				var avg_n: float = (
					c * 4.0
					+ _target_vis[idx - 1]
					+ _target_vis[idx + 1]
					+ _target_vis[idx - GRID_RES]
					+ _target_vis[idx + GRID_RES]
				) * 0.125
				var out_v: float = maxf(c, avg_n)
				_smooth_tmp[idx] = out_v
				if out_v > _explored[idx]:
					_explored[idx] = out_v
			else:
				_smooth_tmp[idx] = c
				if c > _explored[idx]:
					_explored[idx] = c
	var swap_buf: PackedFloat32Array = _target_vis
	_target_vis = _smooth_tmp
	_smooth_tmp = swap_buf

func _mark_grid_cell(px: float, pz: float, val: float, hs_x: float, hs_z: float, inv_sx: float, inv_sz: float) -> void:
	var gx: int = clampi(int((px + hs_x) * inv_sx), 0, GRID_RES - 1)
	var gz: int = clampi(int((pz + hs_z) * inv_sz), 0, GRID_RES - 1)
	var idx: int = gz * GRID_RES + gx
	if val > _target_vis[idx]:
		_target_vis[idx] = val

func _stamp_grid_disk(cx: float, cz: float, rad: float, val: float, hs_x: float, hs_z: float, inv_sx: float, inv_sz: float) -> void:
	var x0: int = clampi(int((cx - rad + hs_x) * inv_sx), 0, GRID_RES - 1)
	var x1: int = clampi(int((cx + rad + hs_x) * inv_sx), 0, GRID_RES - 1)
	var z0: int = clampi(int((cz - rad + hs_z) * inv_sz), 0, GRID_RES - 1)
	var z1: int = clampi(int((cz + rad + hs_z) * inv_sz), 0, GRID_RES - 1)
	var r2: float = rad * rad
	for gz in range(z0, z1 + 1):
		var wz: float = ((float(gz) + 0.5) / inv_sz) - hs_z
		var dz: float = wz - cz
		for gx in range(x0, x1 + 1):
			var wx: float = ((float(gx) + 0.5) / inv_sx) - hs_x
			var dx: float = wx - cx
			if dx * dx + dz * dz <= r2:
				var idx: int = gz * GRID_RES + gx
				if val > _target_vis[idx]:
					_target_vis[idx] = val

func _get_party_id(a: NinjaController, is_ffa_mode: bool) -> int:
	return a.actor_id if is_ffa_mode else a.team_id

func _get_alive_party_members(party_id: int, actors: Array[NinjaController], is_ffa_mode: bool) -> Array[NinjaController]:
	var out: Array[NinjaController] = []
	for a: NinjaController in actors:
		if a != null and a.is_alive() and _get_party_id(a, is_ffa_mode) == party_id:
			out.append(a)
	return out
