class_name KillReplayRecorder
extends RefCounted

## Presentation-only 2.5-second (150-tick @ 60Hz) ring-buffer kill replay recorder & slow-mo player.
## Strictly observational: never alters MatchController rules, hitboxes, or simulation state.

const MAX_FRAMES: int = 150 # 2.5s @ 60Hz

var _frames: Array[Dictionary] = []
var _ring_write: int = 0
var _ring_count: int = 0
var is_playing: bool = false
var is_paused: bool = false
var play_cursor: float = 0.0
var playback_speed: float = 0.55
var focus_world_pos: Vector2 = Vector2.ZERO
var has_focus_pos: bool = false
var _saved_visual_transforms: Dictionary = {} # actor_id -> {pos: Vector3, rot_y: float, vis: bool}

func clear() -> void:
	_ring_write = 0
	_ring_count = 0
	is_playing = false
	is_paused = false
	play_cursor = 0.0
	playback_speed = 0.55
	focus_world_pos = Vector2.ZERO
	has_focus_pos = false
	_saved_visual_transforms.clear()

func set_focus_point(pt: Vector2) -> void:
	focus_world_pos = pt
	has_focus_pos = true

func toggle_playback_speed() -> float:
	playback_speed = 0.35 if playback_speed > 0.45 else 0.55
	return playback_speed

func toggle_pause() -> bool:
	if not is_playing:
		return false
	is_paused = not is_paused
	return is_paused

func step_single_frame(delta_frames: int, visuals_map: Dictionary) -> Dictionary:
	if not is_playing or _ring_count <= 0:
		return {"done": true, "progress": 1.0, "projectiles": [], "paused": false, "frame_idx": 0, "frame_total": 0}
	is_paused = true
	var max_idx: float = float(maxi(1, _ring_count - 1))
	play_cursor = clampf(roundf(play_cursor) + float(delta_frames), 0.0, max_idx)
	return step_playback(0.0, visuals_map)

func get_frame_count() -> int:
	return _ring_count

func has_replay() -> bool:
	return _ring_count >= 15

func _get_frame(logical_idx: int) -> Dictionary:
	var start_idx: int = (_ring_write - _ring_count + MAX_FRAMES) % MAX_FRAMES
	return _frames[(start_idx + logical_idx) % MAX_FRAMES]

func record_tick(match_ctrl: MatchController) -> void:
	if match_ctrl == null or is_playing:
		return
	var slot: Dictionary
	if _ring_write < _frames.size():
		slot = _frames[_ring_write]
	else:
		var empty_actors: Dictionary = {}
		var empty_projs: Array[Dictionary] = []
		slot = {
			"tick": 0,
			"actors": empty_actors,
			"projectiles": empty_projs,
		}
		_frames.append(slot)

	slot["tick"] = match_ctrl.sim_tick
	var actors_snap: Dictionary = slot["actors"]
	# Mark stale actors if roster shrank across rounds
	if actors_snap.size() != match_ctrl.actors.size():
		actors_snap.clear()
	for a: NinjaController in match_ctrl.actors:
		if a == null:
			continue
		var a_dict: Dictionary = actors_snap.get(a.actor_id, {})
		if a_dict.is_empty():
			a_dict = {
				"pos": a.pos,
				"pos_y": a.pos_y,
				"facing": a.facing_dir,
				"alive": a.is_alive(),
				"state": int(a.state),
			}
			actors_snap[a.actor_id] = a_dict
		else:
			a_dict["pos"] = a.pos
			a_dict["pos_y"] = a.pos_y
			a_dict["facing"] = a.facing_dir
			a_dict["alive"] = a.is_alive()
			a_dict["state"] = int(a.state)

	var projs_snap: Array[Dictionary] = slot["projectiles"]
	var p_count: int = 0
	if match_ctrl.proj_sys != null:
		for p: ProjectileSystem.ProjectileData in match_ctrl.proj_sys.projectiles:
			if not p.alive:
				continue
			if p_count < projs_snap.size():
				var pd: Dictionary = projs_snap[p_count]
				pd["pos"] = p.pos
				pd["pos_y"] = p.pos_y
				pd["vel"] = p.dir * p.speed
				pd["weapon_id"] = p.weapon_id
				pd["parried"] = p.parry_count > 0
			else:
				projs_snap.append({
					"pos": p.pos,
					"pos_y": p.pos_y,
					"vel": p.dir * p.speed,
					"weapon_id": p.weapon_id,
					"parried": p.parry_count > 0,
				})
			p_count += 1
	if projs_snap.size() > p_count:
		projs_snap.resize(p_count)

	_ring_write = (_ring_write + 1) % MAX_FRAMES
	if _ring_count < MAX_FRAMES:
		_ring_count += 1

func start_playback(visuals_map: Dictionary, speed_scale: float = 0.55) -> bool:
	if not has_replay():
		return false
	_saved_visual_transforms.clear()
	for aid_k in visuals_map.keys():
		var nv: NinjaVisual = visuals_map[aid_k] as NinjaVisual
		if nv != null and is_instance_valid(nv):
			var sv := {
				"pos": nv.position,
				"rot_y": nv.rotation.y,
				"vis": nv.visible,
				"has_rig": nv.rig_root != null,
				"rig_pos": nv.rig_root.position if nv.rig_root != null else Vector3.ZERO,
				"rig_rot": nv.rig_root.rotation if nv.rig_root != null else Vector3.ZERO,
				"slash_vis": nv.slash_arc_mesh.visible if nv.slash_arc_mesh != null else false,
				"guard_vis": nv.guard_arc_mesh.visible if nv.guard_arc_mesh != null else false,
			}
			_saved_visual_transforms[aid_k] = sv
	playback_speed = clampf(speed_scale, 0.2, 1.5)
	play_cursor = 0.0
	is_paused = false
	is_playing = true
	return true

func stop_playback(visuals_map: Dictionary) -> void:
	is_playing = false
	is_paused = false
	play_cursor = 0.0
	for aid_k in _saved_visual_transforms.keys():
		var nv: NinjaVisual = visuals_map.get(aid_k, null) as NinjaVisual
		if nv != null and is_instance_valid(nv):
			var sv: Dictionary = _saved_visual_transforms[aid_k]
			nv.position = sv["pos"]
			nv.rotation.y = float(sv["rot_y"])
			nv.visible = bool(sv["vis"])
			if bool(sv.get("has_rig", false)) and nv.rig_root != null:
				nv.rig_root.position = sv["rig_pos"]
				nv.rig_root.rotation = sv["rig_rot"]
			if nv.slash_arc_mesh != null:
				nv.slash_arc_mesh.visible = bool(sv.get("slash_vis", false))
			if nv.guard_arc_mesh != null:
				nv.guard_arc_mesh.visible = bool(sv.get("guard_vis", false))
	_saved_visual_transforms.clear()

func step_playback(delta: float, visuals_map: Dictionary) -> Dictionary:
	if not is_playing or _ring_count <= 0:
		return {"done": true, "progress": 1.0, "projectiles": [], "paused": false, "frame_idx": 0, "frame_total": 0}
	var max_idx: float = float(maxi(1, _ring_count - 1))
	var done: bool = false
	if not is_paused and delta > 0.0:
		play_cursor += delta * 60.0 * playback_speed
		if play_cursor >= max_idx:
			play_cursor = max_idx
			done = true
	var idx0: int = clampi(int(floor(play_cursor)), 0, _ring_count - 1)
	var idx1: int = clampi(idx0 + 1, 0, _ring_count - 1)
	var frac: float = clampf(play_cursor - float(idx0), 0.0, 1.0)
	var f0: Dictionary = _get_frame(idx0)
	var f1: Dictionary = _get_frame(idx1)
	var a0_map: Dictionary = f0["actors"]
	var a1_map: Dictionary = f1["actors"]

	for aid_k in a0_map.keys():
		var nv: NinjaVisual = visuals_map.get(aid_k, null) as NinjaVisual
		if nv == null or not is_instance_valid(nv):
			continue
		var s0: Dictionary = a0_map[aid_k]
		var s1: Dictionary = a1_map.get(aid_k, s0)
		var p2: Vector2 = (s0["pos"] as Vector2).lerp(s1["pos"] as Vector2, frac)
		var py: float = lerpf(float(s0["pos_y"]), float(s1["pos_y"]), frac)
		var fdir: Vector2 = (s0["facing"] as Vector2).lerp(s1["facing"] as Vector2, frac)
		var is_alive_f: bool = bool(s0.get("alive", true))
		var st_i: int = int(s0.get("state", 0))
		nv.visible = true
		nv.position = Vector3(p2.x, py, p2.y)
		var yaw: float = atan2(fdir.x, fdir.y) if fdir.length_squared() > 0.0001 else (nv.rig_root.rotation.y if nv.rig_root != null else nv.rotation.y)
		if nv.rig_root != null:
			nv.rig_root.rotation.y = yaw
			if not is_alive_f or st_i == int(CombatTypes.ActionState.DEAD):
				nv.rig_root.position = Vector3(0.0, 0.16, 0.0)
				nv.rig_root.rotation.x = -1.48
			elif st_i == int(CombatTypes.ActionState.DODGE):
				nv.rig_root.position = Vector3.ZERO
				nv.rig_root.rotation.x = 0.24
			else:
				nv.rig_root.position = Vector3.ZERO
				nv.rig_root.rotation.x = 0.0
			if nv.slash_arc_mesh != null:
				nv.slash_arc_mesh.visible = is_alive_f and st_i == int(CombatTypes.ActionState.ATTACK_ACTIVE)
				if nv.slash_arc_mesh.visible:
					nv.slash_arc_mesh.rotation.y = yaw
			if nv.guard_arc_mesh != null:
				nv.guard_arc_mesh.visible = is_alive_f and st_i == int(CombatTypes.ActionState.GUARD)
		else:
			nv.rotation.y = yaw

	return {
		"done": done,
		"progress": clampf(play_cursor / max_idx, 0.0, 1.0),
		"projectiles": f0["projectiles"],
		"speed": playback_speed,
		"paused": is_paused,
		"frame_idx": idx0 + 1,
		"frame_total": _ring_count,
		"focus_pos": focus_world_pos,
		"has_focus_pos": has_focus_pos,
	}
