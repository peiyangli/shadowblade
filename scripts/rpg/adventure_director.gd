class_name AdventureDirector
extends RefCounted

## 60Hz authoritative RPG Adventure runtime director.
## Runs directly on top of MatchController / AIController / HitResolver with zero rule duplication:
## - Manages 4 RPG entity types (NPC, Enemy Spawner with aggro/leash, Collectible, Checkpoint)
## - Handles F-key proximity interaction, branching dialogues, quest tracking, and rewards
## - Supports katana-only start -> progressive shuriken/gear unlocking, Substitute Doll item,
##   and rapid 0.6s checkpoint respawn on death.

signal snapshot_changed(snapshot: Dictionary)
signal dialogue_changed(dialogue_state: Dictionary)
signal interact_prompt_changed(prompt: Dictionary)
signal banner_requested(text: String, color: Color)
signal collectible_state_changed(entity_id: StringName, collected: bool)
signal quest_object_state_changed(entity_id: StringName, completed: bool)
signal gather_progress_changed(state: Dictionary)
signal puzzle_target_state_changed(entity_id: StringName, activated: bool)
signal obstacle_state_changed(obstacle_id: StringName, active: bool)
signal checkpoint_activated(entity_id: StringName, pos: Vector2)
signal region_entered(region_id: StringName, region_name: String, subtitle: String)
signal actor_spawned_visual_requested(spec: Dictionary)
signal actor_visibility_changed(actor_id: int, visible: bool)
signal combat_stance_changed(in_combat: bool)
signal sfx_requested(sfx_id: StringName)

const INTERACT_RANGE: float = 3.20
const RESPAWN_DELAY_TICKS: int = 36 # 0.60s rapid respawn
const ACTIVE_AI_RADIUS: float = 45.0 # Enemies beyond 45m sleep to preserve 60Hz budget
const COMBAT_AUTO_SHEATHE_TICKS: int = 300 # 5.0s out-of-combat auto-sheathe back to Exploration stance
const SAVE_DIR: String = "user://saves"

var active: bool = false
var map_def: MapDefinition = null
var match_ctrl: MatchController = null
var nav_graph: ArenaNavGraph = null

# Runtime entity registries
var actor_specs: Array[Dictionary] = [] # Visual specs for MainScene
var npc_by_id: Dictionary = {}          # entity_id -> Dictionary
var enemies_by_actor_id: Dictionary = {} # actor_id -> { "entity": Dict, "ai": AIController, "home": Vector2, "aggroed": bool, "tag": StringName }
var collectibles: Dictionary = {}       # entity_id -> { "entity": Dict, "collected": bool, "respawn_at_tick": int }
var quest_objects: Dictionary = {}      # entity_id -> { "entity": Dict, "completed": bool }
var checkpoints: Dictionary = {}        # entity_id -> { "entity": Dict, "activated": bool }
var puzzle_targets: Dictionary = {}     # entity_id -> { "entity": Dict, "activated": bool, "reset_at_tick": int, "hit_attack_ids": Dictionary }
var item_registry: Dictionary = {}      # item_id (StringName) -> Dictionary
var killed_entity_ids: Array[StringName] = []
var toggled_obstacles: Dictionary = {}  # obstacle_id -> bool (active)
var dialogues_by_id: Dictionary = {}    # dialogue_id -> Dictionary
var quests_by_id: Dictionary = {}       # quest_id -> Dictionary

# Player RPG progression state
var player_title: String = "村口学徒"
var inventory: Dictionary = {}          # item_id (StringName) -> int
var unlocked_weapons: Array[StringName] = []
var quest_states: Dictionary = {}       # quest_id -> &"available" | &"active" | &"ready" | &"completed"
var quest_progress: Dictionary = {}     # quest_id -> Dictionary[obj_id -> int]

var active_checkpoint_pos: Vector2 = Vector2.ZERO
var active_checkpoint_id: StringName = &""
var current_region_id: StringName = &""
var current_region_name: String = ""
var _respawn_ticks_left: int = -1

# Exploration / Combat dual stance & 24h deterministic world clock
var combat_stance: bool = false
var _combat_cooldown_ticks: int = 0
var world_time_minutes: float = 480.0 # 08:00 default
var day_length_seconds: float = 720.0 # 12 real minutes = 24 game hours (0 = paused)

# Interaction & dialogue UI state
var nearby_interactable: Dictionary = {} # { "kind": StringName, "id": StringName, "label": String, "pos": Vector2 }
var _active_dialogue: Dictionary = {}    # Current open dialogue def
var _active_dialogue_line_idx: int = -1
var _active_dialogue_npc_id: StringName = &""
var _gather_state: Dictionary = {}       # { "entity_id": StringName, "label": String, "elapsed_ticks": int, "total_ticks": int, "start_pos": Vector2 }
var _seed_base: int = 7001

func start_adventure(p_map_def: MapDefinition, p_match_ctrl: MatchController, p_seed: int = 7001) -> bool:
	if p_map_def == null or p_match_ctrl == null:
		return false
	stop_adventure()
	map_def = p_map_def
	match_ctrl = p_match_ctrl
	nav_graph = null
	_seed_base = p_seed
	active = true

	var cfg: Dictionary = map_def.adventure_config
	player_title = String(cfg.get("start_title", "村口学徒"))
	active_checkpoint_pos = map_def.spawn_a
	active_checkpoint_id = &""
	combat_stance = false
	_combat_cooldown_ticks = 0
	world_time_minutes = fposmod(float(cfg.get("start_hour", 8.0)) * 60.0, 1440.0)
	day_length_seconds = maxf(0.0, float(cfg.get("day_length_seconds", 720.0)))

	# Start underlying 60Hz adventure stage
	match_ctrl.start_adventure_stage(map_def, p_seed)

	# Record initial weapons
	if match_ctrl.player_actor != null:
		for w: WeaponDefinition in match_ctrl.player_actor.weapon_slots:
			if w != null and not (w.weapon_id in unlocked_weapons):
				unlocked_weapons.append(w.weapon_id)

	# Build merged item registry (built-in catalog + per-map custom rpg_items)
	item_registry = RpgItemCatalog.build_registry(map_def.rpg_items)

	# Index dialogues & quests
	for d: Dictionary in map_def.rpg_dialogues:
		var did: StringName = StringName(String(d.get("id", "")))
		if did != &"":
			dialogues_by_id[did] = d.duplicate(true)

	for q: Dictionary in map_def.rpg_quests:
		var qid: StringName = StringName(String(q.get("id", "")))
		if qid != &"":
			quests_by_id[qid] = q.duplicate(true)
			quest_states[qid] = &"available"
			var prog: Dictionary = {}
			for obj_v: Variant in q.get("objectives", []):
				if obj_v is Dictionary:
					var oid: StringName = StringName(String((obj_v as Dictionary).get("id", "")))
					if oid != &"":
						prog[oid] = 0
			quest_progress[qid] = prog

	# Spawn RPG entities into the 60Hz world
	var next_actor_id: int = 10
	for ent_raw: Dictionary in map_def.rpg_entities:
		var ent: Dictionary = ent_raw.duplicate(true)
		var eid: StringName = StringName(String(ent.get("id", "")))
		if eid == &"":
			continue
		var etype: StringName = StringName(String(ent.get("entity_type", "")))
		var epos: Vector2 = ent.get("pos", Vector2.ZERO) as Vector2
		var yaw_rad: float = deg_to_rad(float(ent.get("yaw_deg", 0.0)))
		var face := Vector2(sin(yaw_rad), cos(yaw_rad)).normalized()
		if face.length_squared() < 0.01:
			face = Vector2(0.0, 1.0)

		match etype:
			&"npc":
				var aid: int = next_actor_id
				next_actor_id += 1
				var dname: String = String(ent.get("display_name", "村民"))
				var skin_id: StringName = StringName(String(ent.get("skin_id", "komuso_flute")))
				var act: NinjaController = match_ctrl.add_quest_actor(aid, dname, 1, &"straight", epos, face, false)
				act.setup_weapon_loadout([], 0)
				ent["actor_id"] = aid
				var raw_nwps: Array = ent.get("patrol_waypoints", [])
				var n_wps: Array[Vector2] = []
				for wp_v: Variant in raw_nwps:
					if wp_v is Vector2:
						n_wps.append(wp_v as Vector2)
				ent["move_mode"] = StringName(String(ent.get("move_mode", "patrol_loop" if n_wps.size() >= 2 else "fixed")))
				ent["patrol_waypoints"] = n_wps
				ent["patrol_wait_ticks"] = maxi(0, int(roundf(float(ent.get("patrol_wait_sec", 1.5)) * 60.0)))
				ent["_patrol_idx"] = 0
				ent["_patrol_dir"] = 1
				ent["_patrol_wait_left"] = 0
				ent["schedule_enabled"] = bool(ent.get("schedule_enabled", false))
				ent["schedule_start_hour"] = clampf(float(ent.get("schedule_start_hour", 6.0)), 0.0, 24.0)
				ent["schedule_end_hour"] = clampf(float(ent.get("schedule_end_hour", 20.0)), 0.0, 24.0)
				ent["_schedule_visible"] = true
				npc_by_id[eid] = ent
				var spec := {
					"id": aid,
					"entity_id": eid,
					"name": dname,
					"team": 1,
					"skin": skin_id,
					"dummy": false,
					"is_npc": true,
				}
				actor_specs.append(spec)
				actor_spawned_visual_requested.emit(spec)

			&"enemy_spawner":
				var aid_e: int = next_actor_id
				next_actor_id += 1
				var dname_e: String = String(ent.get("display_name", "山贼"))
				var skin_e: StringName = StringName(String(ent.get("skin_id", "bamboo_bandit")))
				var wid_e: StringName = StringName(String(ent.get("weapon_id", "straight")))
				var is_dum: bool = bool(ent.get("is_dummy", false))
				var act_e: NinjaController = match_ctrl.add_quest_actor(aid_e, dname_e, 2, wid_e, epos, face, is_dum)
				var ai_ctrl: AIController = null
				if not is_dum:
					var tier: StringName = StringName(String(ent.get("ai_tier", "genin")))
					var prof: AIProfile = _load_profile_for_tier(tier)
					ai_ctrl = AIController.new()
					ai_ctrl.setup(prof, match_ctrl.arena, _seed_base + aid_e * 41)
				var etag: StringName = StringName(String(ent.get("enemy_tag", String(eid))))
				var raw_wps: Array = ent.get("patrol_waypoints", [])
				var patrol_wps: Array[Vector2] = []
				for wp_v: Variant in raw_wps:
					if wp_v is Vector2:
						patrol_wps.append(wp_v as Vector2)
				enemies_by_actor_id[aid_e] = {
					"entity": ent,
					"entity_id": eid,
					"actor": act_e,
					"ai": ai_ctrl,
					"home": epos,
					"aggro_radius": float(ent.get("aggro_radius", 11.0)),
					"aggroed": false,
					"sleeping": false,
					"investigate_pos": Vector2.ZERO,
					"investigate_ticks": 0,
					"move_mode": StringName(String(ent.get("move_mode", "patrol_loop" if patrol_wps.size() >= 2 else "fixed"))),
					"patrol_waypoints": patrol_wps,
					"patrol_wait_ticks": maxi(0, int(roundf(float(ent.get("patrol_wait_sec", 0.5)) * 60.0))),
					"patrol_wait_left": 0,
					"patrol_idx": 0,
					"patrol_dir": 1,
					"schedule_enabled": bool(ent.get("schedule_enabled", false)),
					"schedule_start_hour": clampf(float(ent.get("schedule_start_hour", 0.0)), 0.0, 24.0),
					"schedule_end_hour": clampf(float(ent.get("schedule_end_hour", 24.0)), 0.0, 24.0),
					"schedule_visible": true,
					"tag": etag,
				}
				var spec_e := {
					"id": aid_e,
					"entity_id": eid,
					"name": dname_e,
					"team": 2,
					"skin": skin_e,
					"dummy": is_dum,
					"is_npc": false,
				}
				actor_specs.append(spec_e)
				actor_spawned_visual_requested.emit(spec_e)

			&"collectible":
				collectibles[eid] = {
					"entity": ent,
					"collected": false,
					"respawn_at_tick": -1,
				}

			&"quest_object":
				quest_objects[eid] = {
					"entity": ent,
					"completed": false,
				}

			&"checkpoint":
				checkpoints[eid] = {
					"entity": ent,
					"activated": false,
				}

			&"puzzle_target":
				puzzle_targets[eid] = {
					"entity": ent,
					"activated": false,
					"reset_at_tick": -1,
					"hit_attack_ids": {},
				}

	_step_schedules(true)
	_emit_snapshot()
	banner_requested.emit("踏入「%s」 · 探索态 [C 拔刀 / F 交互 / B 行囊]" % map_def.display_name, Color(0.95, 0.85, 0.56, 1.0))
	return true

func stop_adventure() -> void:
	active = false
	map_def = null
	if match_ctrl != null:
		match_ctrl.adventure_mode_active = false
		match_ctrl.quest_mode_active = false
		match_ctrl.quest_disable_timeout = false
	match_ctrl = null
	actor_specs.clear()
	npc_by_id.clear()
	enemies_by_actor_id.clear()
	collectibles.clear()
	quest_objects.clear()
	checkpoints.clear()
	puzzle_targets.clear()
	item_registry.clear()
	killed_entity_ids.clear()
	toggled_obstacles.clear()
	dialogues_by_id.clear()
	quests_by_id.clear()
	inventory.clear()
	unlocked_weapons.clear()
	quest_states.clear()
	quest_progress.clear()
	nearby_interactable.clear()
	_active_dialogue.clear()
	_active_dialogue_line_idx = -1
	_active_dialogue_npc_id = &""
	_gather_state.clear()
	current_region_id = &""
	current_region_name = ""
	_respawn_ticks_left = -1

func is_dialogue_open() -> bool:
	return not _active_dialogue.is_empty() and _active_dialogue_line_idx >= 0

func is_combat_stance() -> bool:
	return combat_stance

func set_combat_stance(on: bool, silent: bool = false) -> void:
	if combat_stance == on:
		if on:
			_combat_cooldown_ticks = COMBAT_AUTO_SHEATHE_TICKS
		return
	combat_stance = on
	_combat_cooldown_ticks = COMBAT_AUTO_SHEATHE_TICKS if on else 0
	combat_stance_changed.emit(combat_stance)
	if not silent:
		banner_requested.emit("⚔ 拔刀临战（鼠标瞄准 · C 收刀）" if combat_stance else "❖ 收刀探索（正常指针 · C 拔刀）", Color(0.96, 0.56, 0.36, 1.0) if combat_stance else Color(0.76, 0.90, 0.72, 1.0))
	_emit_snapshot()

func toggle_combat_stance() -> bool:
	set_combat_stance(not combat_stance)
	return combat_stance

func set_world_hour(hour: float) -> void:
	world_time_minutes = fposmod(hour * 60.0, 1440.0)
	_step_schedules(false)
	_emit_snapshot()

func get_world_hour() -> float:
	return world_time_minutes / 60.0

func get_clock_text() -> String:
	var total_m: int = int(floorf(fposmod(world_time_minutes, 1440.0)))
	var hh: int = total_m / 60
	var mm: int = total_m % 60
	var shichen_names: Array[String] = ["子时", "丑时", "寅时", "卯时", "辰时", "巳时", "午时", "未时", "申时", "酉时", "戌时", "亥时"]
	var sc_idx: int = int(floori(float((hh + 1) % 24) / 2.0)) % 12
	return "%s · %02d:%02d" % [shichen_names[sc_idx], hh, mm]

static func is_hour_in_schedule(hour: float, start_h: float, end_h: float) -> bool:
	var h: float = fposmod(hour, 24.0)
	var s: float = fposmod(start_h, 24.0)
	var e: float = fposmod(end_h, 24.0)
	if absf(end_h - start_h) >= 23.99:
		return true
	if s <= e:
		return h >= s and h <= e
	# Cross-midnight schedule (e.g. 20:00 -> 05:00)
	return h >= s or h <= e

func _step_schedules(force_emit: bool = false) -> void:
	var cur_h: float = get_world_hour()
	for eid: StringName in npc_by_id.keys():
		var ent: Dictionary = npc_by_id[eid]
		var want_vis: bool = true
		if bool(ent.get("schedule_enabled", false)):
			want_vis = is_hour_in_schedule(cur_h, float(ent.get("schedule_start_hour", 6.0)), float(ent.get("schedule_end_hour", 20.0)))
		# Do not vanish mid-dialogue with the player
		if not want_vis and is_dialogue_open() and _active_dialogue_npc_id == eid:
			want_vis = true
		var prev_vis: bool = bool(ent.get("_schedule_visible", true))
		if force_emit or want_vis != prev_vis:
			ent["_schedule_visible"] = want_vis
			var aid: int = int(ent.get("actor_id", 0))
			actor_visibility_changed.emit(aid, want_vis)
	for aid_e: int in enemies_by_actor_id.keys():
		var rec: Dictionary = enemies_by_actor_id[aid_e]
		var want_v_e: bool = true
		if bool(rec.get("schedule_enabled", false)):
			want_v_e = is_hour_in_schedule(cur_h, float(rec.get("schedule_start_hour", 0.0)), float(rec.get("schedule_end_hour", 24.0)))
		if not want_v_e and bool(rec.get("aggroed", false)):
			want_v_e = true
		var prev_v_e: bool = bool(rec.get("schedule_visible", true))
		if force_emit or want_v_e != prev_v_e:
			rec["schedule_visible"] = want_v_e
			actor_visibility_changed.emit(aid_e, want_v_e)

func compute_npc_commands() -> Dictionary:
	var cmds: Dictionary = {}
	if not active or match_ctrl == null:
		return cmds
	var p: NinjaController = match_ctrl.player_actor
	var hold_combat: bool = is_dialogue_open() or _respawn_ticks_left >= 0

	# Friendly NPCs: fixed stance or multi-waypoint patrol (loop / pingpong) with wait timers; face player in dialogue or proximity
	for eid: StringName in npc_by_id.keys():
		var ent: Dictionary = npc_by_id[eid]
		var aid: int = int(ent.get("actor_id", 0))
		var act: NinjaController = _find_actor(aid)
		if act == null or not act.is_alive():
			continue
		var c := CombatCommand.new()
		if not bool(ent.get("_schedule_visible", true)):
			c.aim = act.facing_dir
			cmds[aid] = c
			continue
		var talking_here: bool = is_dialogue_open() and _active_dialogue_npc_id == eid
		var mmode: StringName = StringName(String(ent.get("move_mode", "fixed")))
		var n_wps: Array = ent.get("patrol_waypoints", [])
		if talking_here:
			if p != null and p.is_alive():
				var dt: Vector2 = p.pos - act.pos
				c.aim = dt.normalized() if dt.length_squared() > 0.001 else act.facing_dir
			else:
				c.aim = act.facing_dir
		elif mmode != &"fixed" and n_wps.size() >= 2 and not hold_combat:
			var wait_l: int = int(ent.get("_patrol_wait_left", 0))
			if wait_l > 0:
				ent["_patrol_wait_left"] = wait_l - 1
				c.aim = act.facing_dir
			else:
				var pidx: int = clampi(int(ent.get("_patrol_idx", 0)), 0, n_wps.size() - 1)
				var wp_t: Vector2 = n_wps[pidx] as Vector2
				var to_w: Vector2 = wp_t - act.pos
				if to_w.length() <= 0.55:
					var pdir: int = int(ent.get("_patrol_dir", 1))
					if mmode == &"patrol_pingpong":
						var nxt: int = pidx + pdir
						if nxt >= n_wps.size() or nxt < 0:
							pdir = -pdir
							ent["_patrol_dir"] = pdir
							nxt = clampi(pidx + pdir, 0, n_wps.size() - 1)
						pidx = nxt
					else:
						pidx = (pidx + 1) % n_wps.size()
					ent["_patrol_idx"] = pidx
					ent["_patrol_wait_left"] = int(ent.get("patrol_wait_ticks", 90))
					c.aim = act.facing_dir
				else:
					var dir_n: Vector2 = _steer_towards_with_nav(ent, act.pos, wp_t)
					c.move = dir_n * 0.42
					c.aim = dir_n
		else:
			# Idle fixed NPC keeps its authored initial facing direction instead of staring at player
			var init_yaw: float = deg_to_rad(float(ent.get("yaw_deg", 0.0)))
			c.aim = Vector2(sin(init_yaw), cos(init_yaw))
		cmds[aid] = c

	# Enemies with schedule visibility, distance sleep (>45m), hearing investigation, aggro radius & patrol/leash
	for aid_e: int in enemies_by_actor_id.keys():
		var rec: Dictionary = enemies_by_actor_id[aid_e]
		var act_e: NinjaController = rec["actor"]
		if act_e == null or not act_e.is_alive():
			continue
		if not bool(rec.get("schedule_visible", true)):
			var hid_c := CombatCommand.new()
			hid_c.aim = act_e.facing_dir
			cmds[aid_e] = hid_c
			continue
		var ai_ctrl: AIController = rec["ai"]
		if ai_ctrl == null or act_e.is_dummy:
			var idle_dum := CombatCommand.new()
			idle_dum.aim = act_e.facing_dir
			cmds[aid_e] = idle_dum
			continue
		if hold_combat or p == null or not p.is_alive():
			var hold_c := CombatCommand.new()
			hold_c.aim = act_e.facing_dir
			cmds[aid_e] = hold_c
			continue

		var home: Vector2 = rec["home"]
		var aggro_r: float = float(rec["aggro_radius"])
		var dist_p: float = act_e.pos.distance_to(p.pos)
		var dist_home: float = act_e.pos.distance_to(home)

		# Distance sleep optimization for large RPG worlds
		if dist_p > ACTIVE_AI_RADIUS and not bool(rec["aggroed"]):
			rec["sleeping"] = true
			rec["investigate_ticks"] = 0
			var sleep_c := CombatCommand.new()
			sleep_c.aim = act_e.facing_dir
			cmds[aid_e] = sleep_c
			continue
		rec["sleeping"] = false

		# Hearing alert from MatchController sound stimulus queue
		if not bool(rec["aggroed"]) and not match_ctrl.tick_sound_events.is_empty():
			for sev: Dictionary in match_ctrl.tick_sound_events:
				if int(sev.get("source_id", 0)) == aid_e:
					continue
				var spos: Vector2 = sev.get("pos", Vector2.ZERO) as Vector2
				var srad: float = float(sev.get("radius", 6.0))
				if act_e.pos.distance_to(spos) <= srad:
					rec["investigate_pos"] = spos
					rec["investigate_ticks"] = 180
					break

		var aggroed: bool = bool(rec["aggroed"])
		if not aggroed:
			if aggro_r > 0.0 and dist_p <= aggro_r:
				var wall_blocked: bool = (match_ctrl.arena != null and match_ctrl.arena.is_segment_blocked(act_e.pos, p.pos, 0.05))
				if not wall_blocked:
					rec["aggroed"] = true
					rec["investigate_ticks"] = 0
					aggroed = true
		else:
			if dist_p > maxf(aggro_r * 1.75, 16.0) or dist_home > maxf(aggro_r * 2.1, 22.0):
				rec["aggroed"] = false
				aggroed = false

		if aggroed:
			cmds[aid_e] = ai_ctrl.compute_command(act_e, p, match_ctrl)
		elif int(rec.get("investigate_ticks", 0)) > 0:
			rec["investigate_ticks"] = int(rec["investigate_ticks"]) - 1
			var inv_pos: Vector2 = rec.get("investigate_pos", home) as Vector2
			var inv_c := CombatCommand.new()
			var to_inv: Vector2 = inv_pos - act_e.pos
			if to_inv.length() > 0.85:
				var inv_dir: Vector2 = _steer_towards_with_nav(rec, act_e.pos, inv_pos)
				inv_c.move = inv_dir * 0.65
				inv_c.aim = inv_dir
			else:
				rec["investigate_ticks"] = 0
				inv_c.aim = act_e.facing_dir
			cmds[aid_e] = inv_c
		else:
			var ret_c := CombatCommand.new()
			var wps: Array = rec.get("patrol_waypoints", [])
			var emode: StringName = StringName(String(rec.get("move_mode", "patrol_loop")))
			if emode != &"fixed" and wps.size() >= 2:
				var e_wait: int = int(rec.get("_patrol_wait_left", 0))
				if e_wait > 0:
					rec["_patrol_wait_left"] = e_wait - 1
					ret_c.aim = act_e.facing_dir
				else:
					var pidx: int = clampi(int(rec.get("patrol_idx", 0)), 0, wps.size() - 1)
					var wp_tgt: Vector2 = wps[pidx] as Vector2
					var to_wp: Vector2 = wp_tgt - act_e.pos
					if to_wp.length() <= 0.65:
						var pdir: int = int(rec.get("_patrol_dir", 1))
						if emode == &"patrol_pingpong":
							var nxt: int = pidx + pdir
							if nxt >= wps.size() or nxt < 0:
								pdir = -pdir
								rec["_patrol_dir"] = pdir
								nxt = clampi(pidx + pdir, 0, wps.size() - 1)
							pidx = nxt
						else:
							pidx = (pidx + 1) % wps.size()
						rec["patrol_idx"] = pidx
						var w_sec: float = float((rec.get("entity", {}) as Dictionary).get("patrol_wait_sec", 0.0))
						rec["_patrol_wait_left"] = maxi(0, int(roundf(w_sec * 60.0)))
						ret_c.aim = act_e.facing_dir
					else:
						var wp_dir: Vector2 = _steer_towards_with_nav(rec, act_e.pos, wp_tgt)
						ret_c.move = wp_dir * 0.50
						ret_c.aim = wp_dir
			else:
				var to_home: Vector2 = home - act_e.pos
				if to_home.length() > 0.5:
					var h_dir: Vector2 = _steer_towards_with_nav(rec, act_e.pos, home)
					ret_c.move = h_dir * 0.55
					ret_c.aim = h_dir
				else:
					ret_c.aim = act_e.facing_dir
			cmds[aid_e] = ret_c
	return cmds

func _steer_towards_with_nav(rec: Dictionary, from_pos: Vector2, target_pos: Vector2) -> Vector2:
	var direct: Vector2 = target_pos - from_pos
	if direct.length_squared() <= 0.0001:
		return Vector2(0.0, -1.0)
	if match_ctrl == null or match_ctrl.arena == null:
		return direct.normalized()
	if not match_ctrl.arena.is_segment_walk_blocked(from_pos, target_pos, 0.32):
		rec.erase("_nav_path")
		return direct.normalized()
	if nav_graph == null:
		nav_graph = ArenaNavGraph.get_shared_for_arena(match_ctrl.arena, 0.48)
	if nav_graph == null:
		return direct.normalized()
	nav_graph.ensure_up_to_date(match_ctrl.arena)
	var cur_t: int = match_ctrl.active_tick
	var last_t: int = int(rec.get("_nav_tick", -999))
	var last_goal: Vector2 = rec.get("_nav_goal", Vector2(1e9, 1e9)) as Vector2
	var path: Array = rec.get("_nav_path", []) as Array
	if path.is_empty() or (cur_t - last_t) >= 20 or last_goal.distance_squared_to(target_pos) > 1.0:
		path = nav_graph.find_path(from_pos, target_pos, match_ctrl.arena)
		rec["_nav_path"] = path
		rec["_nav_tick"] = cur_t
		rec["_nav_goal"] = target_pos
	while path.size() > 1 and (path[0] as Vector2).distance_to(from_pos) <= 0.65:
		path.remove_at(0)
	if not path.is_empty():
		var next_pt: Vector2 = path[0] as Vector2
		var to_n: Vector2 = next_pt - from_pos
		if to_n.length_squared() > 0.001:
			return to_n.normalized()
	return direct.normalized()

func step_tick(player_cmd: CombatCommand, tick_events: Array[CombatEvent]) -> void:
	if not active or match_ctrl == null:
		return

	# 1. Process combat events (kills, player death, substitute doll)
	for ev: CombatEvent in tick_events:
		if ev == null:
			continue
		if ev.extra_tag == &"substitute_doll" and ev.target_id == 1:
			var rem: int = match_ctrl.player_actor.substitute_dolls if match_ctrl.player_actor != null else 0
			banner_requested.emit("✦ 替身木偶发动！化烟脱身（剩余 ×%d）" % rem, Color(0.96, 0.84, 0.44, 1.0))
			_emit_snapshot()
		elif ev.outcome == CombatTypes.HitOutcome.LETHAL:
			if ev.target_id == 1:
				if _respawn_ticks_left < 0:
					_respawn_ticks_left = RESPAWN_DELAY_TICKS
					close_dialogue()
					_cancel_gathering()
					banner_requested.emit("身死道消 · 即将于地藏石龛重聚身形...", Color(0.94, 0.34, 0.28, 1.0))
			elif enemies_by_actor_id.has(ev.target_id):
				var erec: Dictionary = enemies_by_actor_id[ev.target_id]
				var etag: StringName = erec.get("tag", &"")
				var eeid: StringName = erec.get("entity_id", &"")
				if eeid != &"" and not (eeid in killed_entity_ids):
					killed_entity_ids.append(eeid)
				var eent: Dictionary = erec.get("entity", {})
				var drop_id: StringName = StringName(String(eent.get("drop_item_id", "")))
				var drop_cnt: int = maxi(1, int(eent.get("drop_item_count", 1)))
				if drop_id != &"":
					var added: int = add_item(drop_id, drop_cnt, true)
					if added > 0:
						var idef: Dictionary = resolve_item_def(drop_id)
						banner_requested.emit("战利品：%s ×%d" % [String(idef.get("name", String(drop_id))), added], Color(0.95, 0.84, 0.48, 1.0))
				_advance_objective_type(&"kill", etag, 1)

	# 1.5 Step projectile & melee hits against RPG puzzle targets (gong / rune switches)
	_step_puzzle_targets()

	# 1.6 Check named RPG region entry for area banners & reach_zone quest objectives
	_step_region_detection()

	# 1.7 Step collectible respawns & active gathering channel (60Hz deterministic)
	_step_collectible_respawns()
	_step_gathering()

	# 1.8 Advance 24h world clock & NPC/enemy schedule visibility
	if day_length_seconds > 0.0 and not is_dialogue_open():
		var mins_per_tick: float = 1440.0 / (day_length_seconds * 60.0)
		world_time_minutes = fposmod(world_time_minutes + mins_per_tick, 1440.0)
	_step_schedules(false)

	# 1.9 Auto-draw / auto-sheathe Exploration <-> Combat stance
	var any_aggro: bool = false
	for aid_e: int in enemies_by_actor_id.keys():
		var rec_e: Dictionary = enemies_by_actor_id[aid_e]
		var act_e: NinjaController = rec_e["actor"]
		if act_e != null and act_e.is_alive() and bool(rec_e.get("aggroed", false)):
			any_aggro = true
			break
	if any_aggro:
		if not combat_stance:
			set_combat_stance(true)
		else:
			_combat_cooldown_ticks = COMBAT_AUTO_SHEATHE_TICKS
	elif combat_stance:
		if player_cmd != null and (player_cmd.melee_pressed or player_cmd.melee_charge_pressed or player_cmd.throw_pressed or player_cmd.charge_pressed or player_cmd.dodge_pressed):
			_combat_cooldown_ticks = COMBAT_AUTO_SHEATHE_TICKS
		elif _combat_cooldown_ticks > 0:
			_combat_cooldown_ticks -= 1
			if _combat_cooldown_ticks <= 0:
				set_combat_stance(false)

	# 2. Rapid checkpoint respawn timer
	if _respawn_ticks_left >= 0:
		_respawn_ticks_left -= 1
		if _respawn_ticks_left < 0:
			match_ctrl.respawn_player_at(active_checkpoint_pos, Vector2(0.0, -1.0))
			# Refill substitute dolls up to active checkpoint config so player is never soft-locked
			var cp_refill: int = 1
			if active_checkpoint_id != &"" and checkpoints.has(active_checkpoint_id):
				cp_refill = maxi(0, int(((checkpoints[active_checkpoint_id] as Dictionary).get("entity", {}) as Dictionary).get("refill_substitutes", 1)))
			if match_ctrl.player_actor != null and match_ctrl.player_actor.substitute_dolls < cp_refill:
				match_ctrl.player_actor.substitute_dolls = cp_refill
			# Reset aggro and return living enemies to their home posts on player respawn
			for aid_e: int in enemies_by_actor_id.keys():
				var erec: Dictionary = enemies_by_actor_id[aid_e] as Dictionary
				erec["aggroed"] = false
				erec["investigate_ticks"] = 0
				var eact: NinjaController = erec.get("actor", null) as NinjaController
				if eact != null and eact.is_alive() and not eact.is_dummy:
					var hpos: Vector2 = erec.get("home", eact.pos) as Vector2
					eact.pos = hpos
					eact.prev_pos = hpos
			sfx_requested.emit(&"respawn")
			banner_requested.emit("已于检查点重整身形", Color(0.76, 0.90, 0.72, 1.0))
			_emit_snapshot()
		return

	# 3. Proximity interactable scan
	_refresh_nearby_interactable()

	# 4. Handle F-key interact press
	if player_cmd != null and player_cmd.interact_pressed:
		if is_dialogue_open():
			advance_dialogue()
		elif not nearby_interactable.is_empty():
			_execute_interaction(nearby_interactable)

func trigger_interact_now() -> bool:
	if not active or match_ctrl == null:
		return false
	if is_dialogue_open():
		advance_dialogue()
		return true
	_refresh_nearby_interactable()
	if nearby_interactable.is_empty():
		return false
	_execute_interaction(nearby_interactable)
	return true

func select_dialogue_choice(choice_idx: int) -> void:
	if not is_dialogue_open():
		return
	var lines: Array = _active_dialogue.get("lines", [])
	if _active_dialogue_line_idx < 0 or _active_dialogue_line_idx >= lines.size():
		close_dialogue()
		return
	var line: Dictionary = lines[_active_dialogue_line_idx]
	var choices: Array = _get_filtered_dialogue_choices(line)
	if choice_idx < 0 or choice_idx >= choices.size():
		advance_dialogue()
		return
	var ch: Dictionary = choices[choice_idx]
	var act: StringName = StringName(String(ch.get("action", "close")))
	var arg: StringName = StringName(String(ch.get("action_arg", "")))
	match act:
		&"accept_quest":
			accept_quest(arg)
			close_dialogue()
		&"turn_in_quest":
			turn_in_quest(arg)
			close_dialogue()
		&"grant_weapon":
			if match_ctrl != null and match_ctrl.grant_player_weapon(arg):
				if not (arg in unlocked_weapons):
					unlocked_weapons.append(arg)
				banner_requested.emit("习得飞镖流派：%s" % String(arg), Color(0.98, 0.86, 0.45, 1.0))
				_emit_snapshot()
			close_dialogue()
		&"grant_gear":
			if arg != &"" and match_ctrl != null:
				match_ctrl.grant_player_gear(arg)
				var gm: Dictionary = LoadoutGear.get_gear_meta(arg)
				banner_requested.emit("✦ 习得忍装：%s" % String(gm.get("name", String(arg))), Color(0.98, 0.86, 0.45, 1.0))
				_emit_snapshot()
			close_dialogue()
		&"grant_item":
			if arg != &"":
				var added_i: int = add_item(arg, 1, true)
				if added_i > 0:
					var idef_g: Dictionary = resolve_item_def(arg)
					banner_requested.emit("获得物品：%s ×%d" % [String(idef_g.get("name", String(arg))), added_i], Color(0.76, 0.92, 0.68, 1.0))
			close_dialogue()
		&"consume_item":
			if arg != &"":
				consume_item(arg, 1)
			close_dialogue()
		&"open_obstacle":
			if arg != &"" and match_ctrl != null and match_ctrl.arena != null:
				match_ctrl.arena.set_obstacle_active(arg, false)
				toggled_obstacles[arg] = false
				obstacle_state_changed.emit(arg, false)
				sfx_requested.emit(&"gate_open")
				banner_requested.emit("✦ 机关闸门已开启！", Color(0.98, 0.86, 0.44, 1.0))
			close_dialogue()
		&"goto_dialogue":
			if arg != &"" and dialogues_by_id.has(arg):
				_active_dialogue = dialogues_by_id[arg]
				_active_dialogue_line_idx = 0
				sfx_requested.emit(&"dialogue")
				_emit_dialogue_state()
			else:
				close_dialogue()
		&"goto_line":
			var target_li: int = int(String(arg)) - 1
			if target_li >= 0 and target_li < lines.size():
				_active_dialogue_line_idx = target_li
				sfx_requested.emit(&"dialogue")
				_emit_dialogue_state()
			else:
				close_dialogue()
		&"next":
			advance_dialogue()
		_:
			close_dialogue()

func _get_filtered_dialogue_choices(line: Dictionary) -> Array:
	var out: Array = []
	for cv: Variant in line.get("choices", []):
		if not (cv is Dictionary):
			continue
		var ch: Dictionary = cv as Dictionary
		var act: StringName = StringName(String(ch.get("action", "close")))
		var arg: StringName = StringName(String(ch.get("action_arg", "")))
		# Auto-hide accept_quest choice if already accepted/completed or prereq unmet
		if act == &"accept_quest" and arg != &"":
			if quest_states.get(arg, &"available") != &"available" or not is_quest_prereq_met(arg):
				continue
		# Auto-hide turn_in_quest choice if quest is not ready
		if act == &"turn_in_quest" and arg != &"":
			if quest_states.get(arg, &"") != &"ready":
				continue
		var cond_item: StringName = StringName(String(ch.get("cond_has_item", "")))
		if cond_item != &"" and not has_item(cond_item, 1):
			continue
		out.append(ch)
	return out

func advance_dialogue() -> void:
	if not is_dialogue_open():
		return
	var lines: Array = _active_dialogue.get("lines", [])
	var cur_line: Dictionary = lines[_active_dialogue_line_idx] if _active_dialogue_line_idx < lines.size() else {}
	var choices: Array = cur_line.get("choices", [])
	if not choices.is_empty():
		# Default confirm picks choice 0 if player presses F/Space
		select_dialogue_choice(0)
		return
	_active_dialogue_line_idx += 1
	if _active_dialogue_line_idx >= lines.size():
		close_dialogue()
	else:
		sfx_requested.emit(&"dialogue")
		_emit_dialogue_state()

func close_dialogue() -> void:
	var was_open: bool = is_dialogue_open()
	_active_dialogue.clear()
	_active_dialogue_line_idx = -1
	_active_dialogue_npc_id = &""
	dialogue_changed.emit({})
	if was_open:
		_refresh_nearby_interactable()
		_emit_snapshot()

func is_quest_prereq_met(quest_id: StringName) -> bool:
	if not quests_by_id.has(quest_id):
		return false
	var prereq: StringName = StringName(String((quests_by_id[quest_id] as Dictionary).get("prereq_quest_id", "")))
	if prereq == &"":
		return true
	return quest_states.get(prereq, &"available") == &"completed"

func accept_quest(quest_id: StringName) -> bool:
	if not quests_by_id.has(quest_id):
		return false
	var st: StringName = quest_states.get(quest_id, &"available")
	if st != &"available" or not is_quest_prereq_met(quest_id):
		return false
	quest_states[quest_id] = &"active"
	var q: Dictionary = quests_by_id[quest_id]
	# Retroactively count already-collected inventory items for collect objectives
	var prog: Dictionary = quest_progress.get(quest_id, {})
	for obj_v: Variant in q.get("objectives", []):
		if not (obj_v is Dictionary):
			continue
		var obj: Dictionary = obj_v as Dictionary
		if StringName(String(obj.get("type", ""))) == &"collect":
			var oid: StringName = StringName(String(obj.get("id", "")))
			var tgt: StringName = StringName(String(obj.get("target", "")))
			var req: int = maxi(1, int(obj.get("count", 1)))
			prog[oid] = mini(req, int(inventory.get(tgt, 0)))
	quest_progress[quest_id] = prog
	_check_quest_ready(quest_id)
	sfx_requested.emit(&"quest_accept")
	banner_requested.emit("接取任务：%s" % String(q.get("title", String(quest_id))), Color(0.95, 0.84, 0.48, 1.0))
	_emit_snapshot()
	return true

func turn_in_quest(quest_id: StringName) -> bool:
	if not quests_by_id.has(quest_id):
		return false
	if quest_states.get(quest_id, &"available") != &"ready":
		return false
	quest_states[quest_id] = &"completed"
	var q: Dictionary = quests_by_id[quest_id]
	# Consume collected items when objective requests consume_on_turn_in
	for obj_v: Variant in q.get("objectives", []):
		if not (obj_v is Dictionary):
			continue
		var obj: Dictionary = obj_v as Dictionary
		if StringName(String(obj.get("type", ""))) == &"collect" and bool(obj.get("consume_on_turn_in", false)):
			var tgt_i: StringName = StringName(String(obj.get("target", "")))
			var req_i: int = maxi(1, int(obj.get("count", 1)))
			if tgt_i != &"":
				consume_item(tgt_i, req_i)
	var rewards: Dictionary = q.get("rewards", {})
	var reward_parts: Array[String] = []
	for wv: Variant in rewards.get("weapons", []):
		var wid: StringName = StringName(String(wv))
		if wid != &"" and match_ctrl != null:
			match_ctrl.grant_player_weapon(wid)
			if not (wid in unlocked_weapons):
				unlocked_weapons.append(wid)
			var wd: WeaponDefinition = match_ctrl.get_weapon(wid)
			reward_parts.append(wd.display_name if wd != null else String(wid))
	for gv: Variant in rewards.get("gear", []):
		var gid: StringName = StringName(String(gv))
		if gid != &"" and match_ctrl != null:
			match_ctrl.grant_player_gear(gid)
			var gm: Dictionary = LoadoutGear.get_gear_meta(gid)
			reward_parts.append(String(gm.get("name", String(gid))))
	var rew_items: Variant = rewards.get("items", {})
	if rew_items is Dictionary:
		for rik: Variant in (rew_items as Dictionary).keys():
			var riid: StringName = StringName(String(rik))
			var ricnt: int = maxi(1, int((rew_items as Dictionary)[rik]))
			if riid != &"":
				add_item(riid, ricnt, true)
				var idef_r: Dictionary = resolve_item_def(riid)
				reward_parts.append("%s×%d" % [String(idef_r.get("name", String(riid))), ricnt])
	var sub_gain: int = int(rewards.get("substitutes", 0))
	if sub_gain > 0 and match_ctrl != null and match_ctrl.player_actor != null:
		match_ctrl.player_actor.substitute_dolls += sub_gain
		reward_parts.append("替身木偶×%d" % sub_gain)
	var b_text: String = String(rewards.get("banner", "任务完成：%s" % String(q.get("title", ""))))
	if not reward_parts.is_empty():
		b_text += "  [获得: %s]" % "、".join(reward_parts)
	sfx_requested.emit(&"quest_complete")
	banner_requested.emit("✦ %s" % b_text, Color(1.0, 0.88, 0.46, 1.0))
	if map_def != null and map_def.map_id != &"__editor_playtest":
		save_progress()
	_emit_snapshot()
	return true

func get_hud_snapshot() -> Dictionary:
	var active_quests_ui: Array[Dictionary] = []
	for qid: StringName in quests_by_id.keys():
		var st: StringName = quest_states.get(qid, &"available")
		if st == &"active" or st == &"ready":
			var q: Dictionary = quests_by_id[qid]
			var prog: Dictionary = quest_progress.get(qid, {})
			var objs_ui: Array[Dictionary] = []
			for obj_v: Variant in q.get("objectives", []):
				if not (obj_v is Dictionary):
					continue
				var obj: Dictionary = obj_v as Dictionary
				var oid: StringName = StringName(String(obj.get("id", "")))
				var req: int = maxi(1, int(obj.get("count", 1)))
				var cur: int = mini(req, int(prog.get(oid, 0)))
				objs_ui.append({
					"label": String(obj.get("label", String(oid))),
					"cur": cur,
					"req": req,
					"done": cur >= req,
				})
			var turn_in_id: StringName = StringName(String(q.get("turn_in_npc", "")))
			var turn_in_name: String = ""
			if turn_in_id != &"" and npc_by_id.has(turn_in_id):
				turn_in_name = String((npc_by_id[turn_in_id] as Dictionary).get("display_name", String(turn_in_id)))
			active_quests_ui.append({
				"id": qid,
				"title": String(q.get("title", String(qid))),
				"state": st,
				"turn_in_name": turn_in_name,
				"objectives": objs_ui,
			})
	var subs: int = match_ctrl.player_actor.substitute_dolls if (match_ctrl != null and match_ctrl.player_actor != null) else 0
	var has_ranged: bool = match_ctrl != null and match_ctrl.player_actor != null and match_ctrl.player_actor.ranged_weapon != null
	var eq_weapons: Array[StringName] = []
	var eq_gear: Array[StringName] = []
	if match_ctrl != null and match_ctrl.player_actor != null:
		for w_eq: WeaponDefinition in match_ctrl.player_actor.weapon_slots:
			if w_eq != null:
				eq_weapons.append(w_eq.weapon_id)
		eq_gear = match_ctrl.player_actor.get_gear_ids()
	var inv_items_ui: Array[Dictionary] = []
	for ik: StringName in inventory.keys():
		var icnt: int = int(inventory[ik])
		if icnt <= 0:
			continue
		var idef: Dictionary = resolve_item_def(ik)
		var cat: StringName = idef.get("category", RpgItemCatalog.CAT_MATERIAL)
		var eff: StringName = idef.get("use_effect", RpgItemCatalog.EFFECT_NONE)
		inv_items_ui.append({
			"id": ik,
			"name": String(idef.get("name", String(ik))),
			"category": cat,
			"category_label": RpgItemCatalog.get_category_label(cat),
			"desc": String(idef.get("desc", "")),
			"count": icnt,
			"max_stack": int(idef.get("max_stack", 99)),
			"usable": eff != RpgItemCatalog.EFFECT_NONE,
			"droppable": cat != RpgItemCatalog.CAT_QUEST,
			"use_effect": eff,
			"color": idef.get("color", Color(0.82, 0.78, 0.68, 1.0)),
			"glyph": String(idef.get("glyph", "物")),
		})
	return {
		"active": active,
		"title": player_title,
		"combat_stance": combat_stance,
		"world_hour": get_world_hour(),
		"clock_text": get_clock_text(),
		"substitutes": subs,
		"has_ranged": has_ranged,
		"unlocked_weapons": unlocked_weapons.duplicate(),
		"equipped_weapons": eq_weapons,
		"equipped_gear": eq_gear,
		"inventory": inventory.duplicate(),
		"inventory_items": inv_items_ui,
		"gather": _gather_state.duplicate(),
		"quests": active_quests_ui,
		"nearby": nearby_interactable.duplicate(),
	}

# --- Backpack / Inventory API ---

func resolve_item_def(item_id: StringName) -> Dictionary:
	if item_registry.has(item_id):
		return (item_registry[item_id] as Dictionary).duplicate(true)
	return RpgItemCatalog.resolve_item(item_id, map_def.rpg_items if map_def != null else [])

func has_item(item_id: StringName, count: int = 1) -> bool:
	return int(inventory.get(item_id, 0)) >= maxi(1, count)

func add_item(item_id: StringName, count: int = 1, notify_quest: bool = true) -> int:
	if item_id == &"" or count <= 0:
		return 0
	var idef: Dictionary = resolve_item_def(item_id)
	var max_stk: int = maxi(1, int(idef.get("max_stack", 99)))
	var cur: int = int(inventory.get(item_id, 0))
	var next_v: int = mini(max_stk, cur + count)
	var delta: int = next_v - cur
	if delta > 0:
		inventory[item_id] = next_v
		if notify_quest:
			_advance_objective_type(&"collect", item_id, delta)
		_emit_snapshot()
	return delta

func consume_item(item_id: StringName, count: int = 1) -> bool:
	if item_id == &"" or count <= 0:
		return false
	var cur: int = int(inventory.get(item_id, 0))
	if cur < count:
		return false
	var rem: int = cur - count
	if rem <= 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = rem
	_emit_snapshot()
	return true

func drop_item(item_id: StringName, count: int = 1) -> bool:
	if not active or item_id == &"" or count <= 0:
		return false
	var idef: Dictionary = resolve_item_def(item_id)
	if idef.get("category", RpgItemCatalog.CAT_MATERIAL) == RpgItemCatalog.CAT_QUEST:
		banner_requested.emit("任务物品「%s」不可丢弃" % String(idef.get("name", String(item_id))), Color(0.92, 0.56, 0.34, 1.0))
		return false
	if not consume_item(item_id, count):
		return false
	banner_requested.emit("已丢弃：%s ×%d" % [String(idef.get("name", String(item_id))), count], Color(0.76, 0.74, 0.68, 1.0))
	return true

func use_item(item_id: StringName) -> bool:
	if not active or match_ctrl == null or match_ctrl.player_actor == null:
		return false
	if not has_item(item_id, 1):
		return false
	var idef: Dictionary = resolve_item_def(item_id)
	var eff: StringName = idef.get("use_effect", RpgItemCatalog.EFFECT_NONE)
	var arg: StringName = idef.get("effect_arg", &"")
	var iname: String = String(idef.get("name", String(item_id)))
	var p: NinjaController = match_ctrl.player_actor
	match eff:
		RpgItemCatalog.EFFECT_ADD_SUBSTITUTE:
			consume_item(item_id, 1)
			p.substitute_dolls += 1
			banner_requested.emit("✦ 装备替身木偶（当前 ×%d）" % p.substitute_dolls, Color(0.98, 0.86, 0.46, 1.0))
			_emit_snapshot()
			return true
		RpgItemCatalog.EFFECT_REFILL_AMMO:
			if p.weapon_slots.is_empty():
				banner_requested.emit("尚未装配飞镖，无需使用忍具补给袋", Color(0.92, 0.56, 0.34, 1.0))
				return false
			consume_item(item_id, 1)
			for si in range(p.weapon_slots.size()):
				var w_s: WeaponDefinition = p.weapon_slots[si]
				if w_s != null:
					p.slot_ammo[si] = w_s.max_ammo
					if si == p.active_weapon_slot:
						p.ammo = w_s.max_ammo
			banner_requested.emit("✦ 使用%s · 全部飞镖弹药已补满！" % iname, Color(0.96, 0.86, 0.48, 1.0))
			_emit_snapshot()
			return true
		RpgItemCatalog.EFFECT_SPEED_BOOST:
			consume_item(item_id, 1)
			p.apply_arena_buff(ArenaItemConfig.ITEM_GALE, 480, 0)
			banner_requested.emit("✦ 服下%s · 疾风步履加持 8 秒！" % iname, Color(0.52, 0.90, 0.96, 1.0))
			_emit_snapshot()
			return true
		RpgItemCatalog.EFFECT_UNLOCK_WEAPON:
			if arg == &"" or not match_ctrl.weapons.has(arg):
				return false
			if arg in unlocked_weapons:
				banner_requested.emit("已习得此流派，无需重复研读", Color(0.84, 0.80, 0.72, 1.0))
				return false
			consume_item(item_id, 1)
			match_ctrl.grant_player_weapon(arg)
			unlocked_weapons.append(arg)
			var wdef: WeaponDefinition = match_ctrl.get_weapon(arg)
			banner_requested.emit("✦ 研读%s · 习得「%s」！" % [iname, wdef.display_name], Color(1.0, 0.88, 0.46, 1.0))
			_emit_snapshot()
			return true
		RpgItemCatalog.EFFECT_UNLOCK_GEAR:
			if arg == &"":
				return false
			consume_item(item_id, 1)
			match_ctrl.grant_player_gear(arg)
			banner_requested.emit("✦ 穿戴忍装：%s" % iname, Color(0.96, 0.86, 0.48, 1.0))
			_emit_snapshot()
			return true
		_:
			banner_requested.emit("「%s」无法直接使用" % iname, Color(0.80, 0.78, 0.72, 1.0))
			return false

## Equips up to 4 unlocked shuriken styles into the player's 1..4 active combat slots.
func set_equipped_weapons(weapon_ids: Array[StringName]) -> bool:
	if not active or match_ctrl == null or match_ctrl.player_actor == null:
		return false
	var valid_defs: Array[WeaponDefinition] = []
	for wid: StringName in weapon_ids:
		if wid in unlocked_weapons and match_ctrl.weapons.has(wid):
			var wdef: WeaponDefinition = match_ctrl.get_weapon(wid)
			if not (wdef in valid_defs):
				valid_defs.append(wdef)
			if valid_defs.size() >= AppSettings.MAX_WEAPON_SLOTS:
				break
	match_ctrl.player_actor.setup_weapon_loadout(valid_defs, 0)
	if not valid_defs.is_empty():
		match_ctrl.player_weapon_id = valid_defs[0].weapon_id
	_emit_snapshot()
	return true

## Toggles a single unlocked weapon into/out of the active 1..4 loadout slots (used by RPG loadout UI).
func toggle_equipped_weapon(wid: StringName) -> bool:
	if not active or match_ctrl == null or match_ctrl.player_actor == null:
		return false
	if not (wid in unlocked_weapons):
		return false
	var cur: Array[StringName] = []
	for w: WeaponDefinition in match_ctrl.player_actor.weapon_slots:
		if w != null:
			cur.append(w.weapon_id)
	if wid in cur:
		if cur.size() <= 1:
			return false
		cur.erase(wid)
	else:
		if cur.size() >= AppSettings.MAX_WEAPON_SLOTS:
			cur.pop_back()
		cur.append(wid)
	return set_equipped_weapons(cur)

func get_save_path(p_map_id: StringName = &"") -> String:
	var mid: StringName = p_map_id if p_map_id != &"" else (map_def.map_id if map_def != null else &"default")
	return SAVE_DIR.path_join("rpg_%s.json" % String(mid))

func save_progress(custom_path: String = "") -> Error:
	if not active or map_def == null or match_ctrl == null or match_ctrl.player_actor == null:
		return ERR_UNAVAILABLE
	var path: String = custom_path if not custom_path.is_empty() else get_save_path()
	var parent_dir: String = path.get_base_dir()
	if not parent_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parent_dir))

	var eq_w: Array[String] = []
	for w: WeaponDefinition in match_ctrl.player_actor.weapon_slots:
		if w != null:
			eq_w.append(String(w.weapon_id))
	var unl_w: Array[String] = []
	for wid: StringName in unlocked_weapons:
		unl_w.append(String(wid))
	var gear_s: Array[String] = []
	for gid: StringName in match_ctrl.player_actor.get_gear_ids():
		gear_s.append(String(gid))
	var inv_s: Dictionary = {}
	for ik: StringName in inventory.keys():
		inv_s[String(ik)] = int(inventory[ik])
	var qs_s: Dictionary = {}
	for qk: StringName in quest_states.keys():
		qs_s[String(qk)] = String(quest_states[qk])
	var qp_s: Dictionary = {}
	for qk2: StringName in quest_progress.keys():
		var sub_p: Dictionary = {}
		var raw_p: Dictionary = quest_progress[qk2]
		for ok: StringName in raw_p.keys():
			sub_p[String(ok)] = int(raw_p[ok])
		qp_s[String(qk2)] = sub_p
	var col_done: Array[String] = []
	for cid: StringName in collectibles.keys():
		if bool((collectibles[cid] as Dictionary).get("collected", false)):
			col_done.append(String(cid))
	var qobj_done: Array[String] = []
	for qoid: StringName in quest_objects.keys():
		if bool((quest_objects[qoid] as Dictionary).get("completed", false)):
			qobj_done.append(String(qoid))
	var cp_done: Array[String] = []
	for cpid: StringName in checkpoints.keys():
		if bool((checkpoints[cpid] as Dictionary).get("activated", false)):
			cp_done.append(String(cpid))
	var pt_done: Array[String] = []
	for ptid: StringName in puzzle_targets.keys():
		var ptrec: Dictionary = puzzle_targets[ptid]
		if bool(ptrec.get("activated", false)) and int((ptrec["entity"] as Dictionary).get("reset_ticks", 0)) <= 0:
			pt_done.append(String(ptid))
	var kill_s: Array[String] = []
	for ke: StringName in killed_entity_ids:
		kill_s.append(String(ke))
	var obs_s: Dictionary = {}
	for ok2: StringName in toggled_obstacles.keys():
		obs_s[String(ok2)] = bool(toggled_obstacles[ok2])

	var p_save_pos: Vector2 = match_ctrl.player_actor.pos if match_ctrl.player_actor != null else active_checkpoint_pos
	var payload: Dictionary = {
		"version": 2,
		"map_id": String(map_def.map_id),
		"player_title": player_title,
		"world_time_minutes": world_time_minutes,
		"player_pos": [p_save_pos.x, p_save_pos.y],
		"checkpoint_id": String(active_checkpoint_id),
		"checkpoint_pos": [active_checkpoint_pos.x, active_checkpoint_pos.y],
		"substitutes": match_ctrl.player_actor.substitute_dolls,
		"unlocked_weapons": unl_w,
		"equipped_weapons": eq_w,
		"equipped_gear": gear_s,
		"inventory": inv_s,
		"quest_states": qs_s,
		"quest_progress": qp_s,
		"collected_ids": col_done,
		"completed_quest_objects": qobj_done,
		"activated_checkpoints": cp_done,
		"activated_puzzle_targets": pt_done,
		"killed_entity_ids": kill_s,
		"toggled_obstacles": obs_s,
		"trigger_vars": match_ctrl.trigger_runtime.vars.duplicate(true) if match_ctrl.trigger_runtime != null else {},
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return OK

func load_progress(custom_path: String = "") -> bool:
	if not active or map_def == null or match_ctrl == null or match_ctrl.player_actor == null:
		return false
	var path: String = custom_path if not custom_path.is_empty() else get_save_path()
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed as Dictionary
	if String(data.get("map_id", "")) != String(map_def.map_id):
		return false

	player_title = String(data.get("player_title", player_title))
	if data.has("world_time_minutes"):
		world_time_minutes = fposmod(float(data.get("world_time_minutes", world_time_minutes)), 1440.0)
		_step_schedules(true)
	active_checkpoint_id = StringName(String(data.get("checkpoint_id", "")))
	var cp_arr: Variant = data.get("checkpoint_pos", [])
	if cp_arr is Array and (cp_arr as Array).size() >= 2:
		active_checkpoint_pos = Vector2(float((cp_arr as Array)[0]), float((cp_arr as Array)[1]))
		match_ctrl.respawn_player_at(active_checkpoint_pos, Vector2(0.0, -1.0))
	var ppos_arr: Variant = data.get("player_pos", [])
	if ppos_arr is Array and (ppos_arr as Array).size() >= 2:
		var loaded_p := Vector2(float((ppos_arr as Array)[0]), float((ppos_arr as Array)[1]))
		if match_ctrl.arena == null or (not match_ctrl.arena.is_point_outside_bounds(loaded_p, -0.35) and not match_ctrl.arena.is_point_inside_solid(loaded_p, 0.35, true)):
			match_ctrl.respawn_player_at(loaded_p, Vector2(0.0, -1.0))

	unlocked_weapons.clear()
	for wv: Variant in data.get("unlocked_weapons", []):
		var wid: StringName = StringName(String(wv))
		if wid != &"" and match_ctrl.weapons.has(wid) and not (wid in unlocked_weapons):
			unlocked_weapons.append(wid)
	var eq_list: Array[StringName] = []
	for ew: Variant in data.get("equipped_weapons", []):
		eq_list.append(StringName(String(ew)))
	set_equipped_weapons(eq_list)

	var gear_list: Array[StringName] = []
	for gv: Variant in data.get("equipped_gear", []):
		gear_list.append(StringName(String(gv)))
	match_ctrl.player_actor.setup_gear_loadout(gear_list)
	match_ctrl.player_actor.substitute_dolls = maxi(0, int(data.get("substitutes", 1)))

	inventory.clear()
	var inv_raw: Variant = data.get("inventory", {})
	if inv_raw is Dictionary:
		for ik: Variant in (inv_raw as Dictionary).keys():
			inventory[StringName(String(ik))] = int((inv_raw as Dictionary)[ik])

	var qs_raw: Variant = data.get("quest_states", {})
	if qs_raw is Dictionary:
		for qk: Variant in (qs_raw as Dictionary).keys():
			var qid: StringName = StringName(String(qk))
			if quest_states.has(qid):
				quest_states[qid] = StringName(String((qs_raw as Dictionary)[qk]))

	var qp_raw: Variant = data.get("quest_progress", {})
	if qp_raw is Dictionary:
		for qk2: Variant in (qp_raw as Dictionary).keys():
			var qid2: StringName = StringName(String(qk2))
			if quest_progress.has(qid2) and (qp_raw as Dictionary)[qk2] is Dictionary:
				var pdict: Dictionary = quest_progress[qid2]
				for ok: Variant in ((qp_raw as Dictionary)[qk2] as Dictionary).keys():
					pdict[StringName(String(ok))] = int(((qp_raw as Dictionary)[qk2] as Dictionary)[ok])

	for cv: Variant in data.get("collected_ids", []):
		var cid: StringName = StringName(String(cv))
		if collectibles.has(cid):
			(collectibles[cid] as Dictionary)["collected"] = true
			collectible_state_changed.emit(cid, true)

	for qov: Variant in data.get("completed_quest_objects", []):
		var qoid: StringName = StringName(String(qov))
		if quest_objects.has(qoid):
			(quest_objects[qoid] as Dictionary)["completed"] = true
			quest_object_state_changed.emit(qoid, true)

	for cpv: Variant in data.get("activated_checkpoints", []):
		var cpid: StringName = StringName(String(cpv))
		if checkpoints.has(cpid):
			(checkpoints[cpid] as Dictionary)["activated"] = true

	for ptv: Variant in data.get("activated_puzzle_targets", []):
		var ptid: StringName = StringName(String(ptv))
		if puzzle_targets.has(ptid):
			(puzzle_targets[ptid] as Dictionary)["activated"] = true
			puzzle_target_state_changed.emit(ptid, true)

	killed_entity_ids.clear()
	for kv: Variant in data.get("killed_entity_ids", []):
		var keid: StringName = StringName(String(kv))
		if keid != &"":
			killed_entity_ids.append(keid)
			for aid_e: int in enemies_by_actor_id.keys():
				var rec: Dictionary = enemies_by_actor_id[aid_e]
				if rec.get("entity_id", &"") == keid:
					var act_e: NinjaController = rec["actor"]
					if act_e != null and act_e.is_alive():
						act_e.apply_death(match_ctrl.sim_tick)

	toggled_obstacles.clear()
	var obs_raw: Variant = data.get("toggled_obstacles", {})
	if obs_raw is Dictionary and match_ctrl.arena != null:
		for ok2: Variant in (obs_raw as Dictionary).keys():
			var oid: StringName = StringName(String(ok2))
			var on_val: bool = bool((obs_raw as Dictionary)[ok2])
			toggled_obstacles[oid] = on_val
			match_ctrl.arena.set_obstacle_active(oid, on_val)
			obstacle_state_changed.emit(oid, on_val)

	var tv_raw: Variant = data.get("trigger_vars", {})
	if tv_raw is Dictionary and match_ctrl.trigger_runtime != null:
		match_ctrl.trigger_runtime.vars = (tv_raw as Dictionary).duplicate(true)

	_emit_snapshot()
	return true

func clear_save(custom_path: String = "") -> void:
	var path: String = custom_path if not custom_path.is_empty() else get_save_path()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _step_puzzle_targets() -> void:
	if puzzle_targets.is_empty() or match_ctrl == null:
		return
	var cur_tick: int = match_ctrl.sim_tick
	for eid: StringName in puzzle_targets.keys():
		var rec: Dictionary = puzzle_targets[eid]
		var ent: Dictionary = rec["entity"]
		# Timed auto-reset check
		if bool(rec["activated"]) and int(rec["reset_at_tick"]) > 0 and cur_tick >= int(rec["reset_at_tick"]):
			rec["activated"] = false
			rec["reset_at_tick"] = -1
			puzzle_target_state_changed.emit(eid, false)
			var l_obs_r: StringName = StringName(String(ent.get("linked_obstacle_id", "")))
			if l_obs_r != &"" and match_ctrl.arena != null:
				match_ctrl.arena.set_obstacle_active(l_obs_r, true)
				toggled_obstacles[l_obs_r] = true
				obstacle_state_changed.emit(l_obs_r, true)
			continue

		if bool(rec["activated"]):
			continue
		var tpos: Vector2 = ent.get("pos", Vector2.ZERO) as Vector2
		var trad: float = maxf(0.35, float(ent.get("target_radius", 0.75)))
		var req_w: StringName = StringName(String(ent.get("required_weapon", "")))
		var req_bounce: bool = bool(ent.get("require_bounced", false))
		var hit_ids: Dictionary = rec["hit_attack_ids"]

		# 1. Check flying projectiles via continuous prev_pos -> pos segment sweep
		var triggered: bool = false
		var hit_wid: StringName = &""
		for proj: ProjectileSystem.ProjectileData in match_ctrl.proj_sys.projectiles:
			if proj == null or not proj.alive:
				continue
			if hit_ids.has(proj.attack_id):
				continue
			var seg_dist: float = _point_to_segment_distance(tpos, proj.prev_pos, proj.pos)
			if seg_dist <= trad + proj.radius:
				hit_ids[proj.attack_id] = true
				if req_w != &"" and proj.weapon_id != req_w:
					banner_requested.emit("此机关需用「%s」击响！" % String(req_w), Color(0.92, 0.56, 0.34, 1.0))
					continue
				if req_bounce and proj.bounce_count <= 0:
					banner_requested.emit("此机关需经反光镜壁折射弹射命中！", Color(0.92, 0.56, 0.34, 1.0))
					continue
				triggered = true
				hit_wid = proj.weapon_id
				break

		# 2. Check player melee active strike if weapon/bounce requirements allow
		if not triggered and req_w == &"" and not req_bounce and match_ctrl.player_actor != null:
			var p: NinjaController = match_ctrl.player_actor
			if p.is_alive() and p.state == CombatTypes.ActionState.ATTACK_ACTIVE and p.attack_kind == CombatTypes.AttackKind.MELEE:
				if not hit_ids.has(p.current_attack_id) and p.pos.distance_to(tpos) <= trad + 1.85:
					hit_ids[p.current_attack_id] = true
					triggered = true
					hit_wid = &"katana"

		if triggered:
			rec["activated"] = true
			var r_ticks: int = maxi(0, int(ent.get("reset_ticks", 0)))
			rec["reset_at_tick"] = (cur_tick + r_ticks) if r_ticks > 0 else -1
			puzzle_target_state_changed.emit(eid, true)
			var l_obs: StringName = StringName(String(ent.get("linked_obstacle_id", "")))
			if l_obs != &"" and match_ctrl.arena != null:
				match_ctrl.arena.set_obstacle_active(l_obs, false)
				toggled_obstacles[l_obs] = false
				obstacle_state_changed.emit(l_obs, false)
			var l_var: String = String(ent.get("linked_var", ""))
			if not l_var.is_empty() and match_ctrl.trigger_runtime != null:
				var prev_v: float = float(match_ctrl.trigger_runtime.get_var(l_var, 0.0))
				match_ctrl.trigger_runtime.set_var(l_var, prev_v + 1.0, match_ctrl, match_ctrl.active_tick)
			if match_ctrl.trigger_runtime != null:
				var tfbs: Array[Dictionary] = []
				match_ctrl.trigger_runtime.notify_puzzle_target_hit(eid, hit_wid, match_ctrl, match_ctrl.active_tick, tfbs)
				for fb: Dictionary in tfbs:
					var fkind: StringName = StringName(String(fb.get("kind", "")))
					if fkind == &"obstacle_active":
						var fb_oid: StringName = StringName(String(fb.get("obstacle_id", "")))
						var fb_act: bool = bool(fb.get("active", false))
						if fb_oid != &"":
							toggled_obstacles[fb_oid] = fb_act
							obstacle_state_changed.emit(fb_oid, fb_act)
					elif fkind == &"banner":
						var btxt: String = String(fb.get("text", ""))
						if not btxt.is_empty():
							banner_requested.emit(btxt, Color(0.98, 0.86, 0.44, 1.0))
			_advance_objective_type(&"trigger_target", eid, 1)
			sfx_requested.emit(&"gong")
			banner_requested.emit("✦ 机关「%s」已鸣响开启！" % String(ent.get("display_name", String(eid))), Color(0.98, 0.86, 0.44, 1.0))

static func _point_to_segment_distance(pt: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.00001:
		return pt.distance_to(a)
	var t: float = clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return pt.distance_to(a + ab * t)

## Fast-travels the player to an already-activated Jizo checkpoint (used by M full-map scroll).
func fast_travel_to_checkpoint(checkpoint_id: StringName) -> bool:
	if not active or match_ctrl == null or match_ctrl.player_actor == null:
		return false
	if not checkpoints.has(checkpoint_id):
		return false
	var cprec: Dictionary = checkpoints[checkpoint_id]
	if not bool(cprec.get("activated", false)):
		banner_requested.emit("尚未参拜该地藏石龛，无法传送", Color(0.92, 0.56, 0.34, 1.0))
		return false
	var ent_c: Dictionary = cprec["entity"]
	var dest: Vector2 = ent_c.get("pos", Vector2.ZERO) as Vector2
	active_checkpoint_id = checkpoint_id
	active_checkpoint_pos = dest
	match_ctrl.respawn_player_at(dest, Vector2(0.0, -1.0))
	for aid_e: int in enemies_by_actor_id.keys():
		(enemies_by_actor_id[aid_e] as Dictionary)["aggroed"] = false
	banner_requested.emit("✦ 瞬影传送至：%s" % String(ent_c.get("display_name", String(checkpoint_id))), Color(0.96, 0.86, 0.48, 1.0))
	_emit_snapshot()
	return true

func _step_region_detection() -> void:
	if map_def == null or map_def.rpg_regions.is_empty() or match_ctrl == null or match_ctrl.player_actor == null:
		return
	var p: NinjaController = match_ctrl.player_actor
	if not p.is_alive():
		return
	var hit_id: StringName = &""
	var hit_name: String = ""
	var hit_sub: String = ""
	for reg: Dictionary in map_def.rpg_regions:
		var c: Vector2 = reg.get("center", Vector2.ZERO) as Vector2
		var sz: Vector2 = reg.get("size", Vector2(16.0, 16.0)) as Vector2
		if absf(p.pos.x - c.x) <= sz.x * 0.5 and absf(p.pos.y - c.y) <= sz.y * 0.5:
			hit_id = StringName(String(reg.get("id", "")))
			hit_name = String(reg.get("name", String(hit_id)))
			hit_sub = String(reg.get("subtitle", ""))
			break
	if hit_id != &"" and hit_id != current_region_id:
		current_region_id = hit_id
		current_region_name = hit_name
		region_entered.emit(hit_id, hit_name, hit_sub)
		_advance_objective_type(&"reach_zone", hit_id, 1)
		var b_str: String = ("【%s】 %s" % [hit_name, hit_sub]) if not hit_sub.is_empty() else ("【%s】" % hit_name)
		banner_requested.emit(b_str, Color(0.94, 0.88, 0.72, 1.0))

## Returns quest overhead status marker for an NPC: &"turn_in" (?) > &"available" (!) > &"none".
func get_npc_quest_marker(npc_id: StringName) -> StringName:
	if map_def == null or not npc_by_id.has(npc_id):
		return &"none"
	for q: Dictionary in map_def.rpg_quests:
		var qid: StringName = StringName(String(q.get("id", "")))
		if quest_states.get(qid, &"") == &"ready" and StringName(String(q.get("turn_in_npc", ""))) == npc_id:
			return &"turn_in"
	var ent: Dictionary = npc_by_id[npc_id]
	var direct_q: StringName = StringName(String(ent.get("quest_id", "")))
	if direct_q != &"" and quest_states.get(direct_q, &"") == &"available" and is_quest_prereq_met(direct_q):
		return &"available"
	var dlg_id: StringName = StringName(String(ent.get("dialogue_id", "")))
	if dlg_id != &"":
		for d: Dictionary in map_def.rpg_dialogues:
			if StringName(String(d.get("id", ""))) != dlg_id:
				continue
			for lv: Variant in d.get("lines", []):
				if not (lv is Dictionary):
					continue
				for cv: Variant in (lv as Dictionary).get("choices", []):
					if cv is Dictionary and StringName(String((cv as Dictionary).get("action", ""))) == &"accept_quest":
						var q_arg: StringName = StringName(String((cv as Dictionary).get("action_arg", "")))
						if q_arg != &"" and quest_states.get(q_arg, &"") == &"available" and is_quest_prereq_met(q_arg):
							return &"available"
	return &"none"

## Resolves world-space guidance position for the current tracked active/ready quest.
func get_active_quest_guide() -> Dictionary:
	if map_def == null:
		return {}
	# Priority 1: ready quest -> turn-in NPC
	for q: Dictionary in map_def.rpg_quests:
		var qid: StringName = StringName(String(q.get("id", "")))
		if quest_states.get(qid, &"") == &"ready":
			var tnpc: StringName = StringName(String(q.get("turn_in_npc", "")))
			if tnpc != &"" and npc_by_id.has(tnpc):
				var nent: Dictionary = npc_by_id[tnpc]
				var nact: NinjaController = _find_actor(int(nent.get("actor_id", 0)))
				return {"pos": nact.pos if nact != null else nent.get("pos", Vector2.ZERO), "label": "复命: %s" % String(nent.get("display_name", String(tnpc))), "kind": &"turn_in"}
	# Priority 2: active quest -> first incomplete objective target
	for q: Dictionary in map_def.rpg_quests:
		var qid: StringName = StringName(String(q.get("id", "")))
		if quest_states.get(qid, &"") != &"active":
			continue
		var pdict: Dictionary = quest_progress.get(qid, {})
		for ov: Variant in q.get("objectives", []):
			if not (ov is Dictionary):
				continue
			var o: Dictionary = ov as Dictionary
			var oid: StringName = StringName(String(o.get("id", "")))
			var need: int = maxi(1, int(o.get("count", 1)))
			if int(pdict.get(oid, 0)) >= need:
				continue
			var otype: StringName = StringName(String(o.get("type", "")))
			var otgt: StringName = StringName(String(o.get("target", "")))
			var olbl: String = String(o.get("label", ""))
			if otype == &"talk" and npc_by_id.has(otgt):
				var ne: Dictionary = npc_by_id[otgt]
				return {"pos": ne.get("pos", Vector2.ZERO), "label": olbl, "kind": &"objective"}
			elif otype == &"interact" and quest_objects.has(otgt):
				return {"pos": ((quest_objects[otgt] as Dictionary)["entity"] as Dictionary).get("pos", Vector2.ZERO), "label": olbl, "kind": &"objective"}
			elif otype == &"trigger_target" and puzzle_targets.has(otgt):
				return {"pos": ((puzzle_targets[otgt] as Dictionary)["entity"] as Dictionary).get("pos", Vector2.ZERO), "label": olbl, "kind": &"objective"}
			elif otype == &"reach_zone":
				for reg: Dictionary in map_def.rpg_regions:
					if StringName(String(reg.get("id", ""))) == otgt:
						return {"pos": reg.get("center", Vector2.ZERO), "label": olbl, "kind": &"objective"}
			elif otype == &"collect":
				for cid: StringName in collectibles.keys():
					var crec: Dictionary = collectibles[cid]
					if not bool(crec.get("collected", false)) and StringName(String((crec["entity"] as Dictionary).get("item_id", ""))) == otgt:
						return {"pos": (crec["entity"] as Dictionary).get("pos", Vector2.ZERO), "label": olbl, "kind": &"objective"}
			elif otype == &"kill":
				for aid_e: int in enemies_by_actor_id.keys():
					var erec: Dictionary = enemies_by_actor_id[aid_e]
					var eact: NinjaController = erec["actor"]
					if eact != null and eact.is_alive() and (erec.get("tag", &"") == otgt or StringName(String((erec["entity"] as Dictionary).get("id", ""))) == otgt):
						return {"pos": eact.pos, "label": olbl, "kind": &"objective"}
	return {}

## Builds a lightweight snapshot for the top-right sumi-e minimap and M-key full scroll map.
func get_minimap_snapshot() -> Dictionary:
	var hs: Vector2 = map_def.get_effective_half_size() if map_def != null else Vector2(80.0, 80.0)
	var p_pos: Vector2 = match_ctrl.player_actor.pos if (match_ctrl != null and match_ctrl.player_actor != null) else Vector2.ZERO
	var p_face: Vector2 = match_ctrl.player_actor.facing_dir if (match_ctrl != null and match_ctrl.player_actor != null) else Vector2(0.0, -1.0)
	var npcs_m: Array[Dictionary] = []
	for eid: StringName in npc_by_id.keys():
		var ent: Dictionary = npc_by_id[eid]
		if not bool(ent.get("_schedule_visible", true)):
			continue
		var act_m: NinjaController = _find_actor(int(ent.get("actor_id", 0)))
		npcs_m.append({
			"id": eid,
			"name": String(ent.get("display_name", "")),
			"pos": act_m.pos if act_m != null else ent.get("pos", Vector2.ZERO),
			"marker": get_npc_quest_marker(eid),
		})
	var enemies_m: Array[Dictionary] = []
	for aid_e: int in enemies_by_actor_id.keys():
		var rec: Dictionary = enemies_by_actor_id[aid_e]
		if not bool(rec.get("schedule_visible", true)):
			continue
		var act_e: NinjaController = rec["actor"]
		if act_e != null and act_e.is_alive():
			enemies_m.append({"pos": act_e.pos, "aggroed": bool(rec.get("aggroed", false)), "dummy": act_e.is_dummy})
	var cols_m: Array[Dictionary] = []
	for cid: StringName in collectibles.keys():
		var crec: Dictionary = collectibles[cid]
		if not bool(crec.get("collected", false)):
			cols_m.append({"id": cid, "pos": (crec["entity"] as Dictionary).get("pos", Vector2.ZERO)})
	var qobjs_m: Array[Dictionary] = []
	for qoid: StringName in quest_objects.keys():
		var qrec: Dictionary = quest_objects[qoid]
		if not bool(qrec.get("completed", false)) or bool((qrec["entity"] as Dictionary).get("repeatable", false)):
			qobjs_m.append({"id": qoid, "pos": (qrec["entity"] as Dictionary).get("pos", Vector2.ZERO)})
	var targets_m: Array[Dictionary] = []
	for tid: StringName in puzzle_targets.keys():
		var trec: Dictionary = puzzle_targets[tid]
		targets_m.append({"id": tid, "pos": (trec["entity"] as Dictionary).get("pos", Vector2.ZERO), "activated": bool(trec.get("activated", false))})
	var cps_m: Array[Dictionary] = []
	for cpid: StringName in checkpoints.keys():
		var cprec: Dictionary = checkpoints[cpid]
		var cent: Dictionary = cprec["entity"]
		cps_m.append({"id": cpid, "name": String(cent.get("display_name", "地藏")), "pos": cent.get("pos", Vector2.ZERO), "activated": bool(cprec.get("activated", false))})
	var regs_m: Array[Dictionary] = map_def.rpg_regions.duplicate(true) if map_def != null else []
	var layout_m: Dictionary = _build_minimap_layout()
	return {
		"half_size": hs,
		"map_name": map_def.display_name if map_def != null else "",
		"current_region": current_region_name,
		"clock_text": get_clock_text(),
		"player_pos": p_pos,
		"player_face": p_face,
		"npcs": npcs_m,
		"enemies": enemies_m,
		"collectibles": cols_m,
		"quest_objects": qobjs_m,
		"puzzle_targets": targets_m,
		"checkpoints": cps_m,
		"regions": regs_m,
		"layout": layout_m,
		"quest_guide": get_active_quest_guide(),
	}

func _build_minimap_layout() -> Dictionary:
	var waters: Array[Dictionary] = []
	var solids: Array[Dictionary] = []
	var buildings: Array[Dictionary] = []
	if map_def != null:
		for wz: Dictionary in map_def.water_zones:
			waters.append({"center": wz.get("center", Vector2.ZERO), "size": wz.get("size", Vector2(4.0, 4.0))})
		for obs: Dictionary in map_def.obstacles:
			var oid: StringName = StringName(String(obs.get("id", "")))
			if toggled_obstacles.has(oid) and not bool(toggled_obstacles[oid]):
				continue
			if StringName(String(obs.get("kind", ""))) == &"invisible_collider":
				continue
			solids.append({"center": obs.get("center", Vector2.ZERO), "size": obs.get("size", Vector2(2.0, 2.0))})
		for dp: Dictionary in map_def.decor_props:
			var dk: StringName = StringName(String(dp.get("kind", "")))
			if dk in [&"machiya_house", &"tea_house", &"shrine_hall", &"watchtower", &"pavilion_hex", &"torii_grand"]:
				var r_d: float = maxf(1.8, float(dp.get("radius", 2.8)))
				buildings.append({"center": dp.get("center", Vector2.ZERO), "size": Vector2(r_d * 1.9, r_d * 1.5)})
	return {"waters": waters, "solids": solids, "buildings": buildings}

# --- Internal helpers ---

func _refresh_nearby_interactable() -> void:
	var p: NinjaController = match_ctrl.player_actor if match_ctrl != null else null
	if p == null or not p.is_alive() or is_dialogue_open():
		if not nearby_interactable.is_empty():
			nearby_interactable.clear()
			interact_prompt_changed.emit({})
		return

	var best: Dictionary = {}
	var best_d2: float = INTERACT_RANGE * INTERACT_RANGE

	for eid: StringName in collectibles.keys():
		var crec: Dictionary = collectibles[eid]
		if bool(crec.get("collected", false)):
			continue
		var ent: Dictionary = crec["entity"]
		var req_q: StringName = StringName(String(ent.get("require_quest_id", "")))
		if req_q != &"" and quest_states.get(req_q, &"available") != &"active":
			continue
		var epos: Vector2 = ent.get("pos", Vector2.ZERO) as Vector2
		var d2: float = p.pos.distance_squared_to(epos)
		if d2 < best_d2:
			best_d2 = d2
			var g_ticks: int = maxi(0, int(ent.get("gather_ticks", 0)))
			var verb: String = ("采集 %s (%.1fs)" % [String(ent.get("display_name", "物品")), float(g_ticks) / 60.0]) if g_ticks > 0 else ("拾取 %s" % String(ent.get("display_name", "物品")))
			best = {"kind": &"collectible", "id": eid, "label": verb, "pos": epos}

	for eid_q: StringName in quest_objects.keys():
		var qrec: Dictionary = quest_objects[eid_q]
		var ent_q: Dictionary = qrec["entity"]
		if bool(qrec.get("completed", false)) and not bool(ent_q.get("repeatable", false)):
			continue
		var req_qq: StringName = StringName(String(ent_q.get("require_quest_id", "")))
		if req_qq != &"" and quest_states.get(req_qq, &"available") != &"active":
			continue
		var epos_q: Vector2 = ent_q.get("pos", Vector2.ZERO) as Vector2
		var d2_q: float = p.pos.distance_squared_to(epos_q)
		if d2_q < best_d2:
			best_d2 = d2_q
			var ilbl: String = String(ent_q.get("interact_label", "")).strip_edges()
			if ilbl.is_empty():
				ilbl = "调查 %s" % String(ent_q.get("display_name", "任务物件"))
			var req_i: StringName = StringName(String(ent_q.get("required_item_id", "")))
			if req_i != &"":
				var rcnt: int = maxi(1, int(ent_q.get("required_item_count", 1)))
				var idef_r: Dictionary = resolve_item_def(req_i)
				ilbl += " [需:%s×%d]" % [String(idef_r.get("name", String(req_i))), rcnt]
			best = {"kind": &"quest_object", "id": eid_q, "label": ilbl, "pos": epos_q}

	for eid_c: StringName in checkpoints.keys():
		var cprec: Dictionary = checkpoints[eid_c]
		var ent_c: Dictionary = cprec["entity"]
		var epos_c: Vector2 = ent_c.get("pos", Vector2.ZERO) as Vector2
		var d2_c: float = p.pos.distance_squared_to(epos_c)
		if d2_c < best_d2:
			best_d2 = d2_c
			best = {"kind": &"checkpoint", "id": eid_c, "label": "参拜 %s（存档/补给）" % String(ent_c.get("display_name", "地藏石龛")), "pos": epos_c}

	for eid_n: StringName in npc_by_id.keys():
		var ent_n: Dictionary = npc_by_id[eid_n]
		if not bool(ent_n.get("_schedule_visible", true)):
			continue
		var aid_n: int = int(ent_n.get("actor_id", 0))
		var act_n: NinjaController = _find_actor(aid_n)
		var epos_n: Vector2 = act_n.pos if act_n != null else (ent_n.get("pos", Vector2.ZERO) as Vector2)
		var d2_n: float = p.pos.distance_squared_to(epos_n)
		if d2_n < best_d2:
			best_d2 = d2_n
			var n_disp: String = String(ent_n.get("display_name", "村民"))
			var mk_n: StringName = get_npc_quest_marker(eid_n)
			var prompt_txt: String = "与 %s 对话" % n_disp
			if mk_n == &"turn_in":
				prompt_txt = "向 %s 交付委托（可领奖！）" % n_disp
			elif mk_n == &"available":
				prompt_txt = "与 %s 对话（可接取委托！）" % n_disp
			best = {"kind": &"npc", "id": eid_n, "label": prompt_txt, "pos": epos_n}

	var changed: bool = (best.get("id", &"") != nearby_interactable.get("id", &"")) or (best.get("label", "") != nearby_interactable.get("label", ""))
	nearby_interactable = best
	if changed:
		interact_prompt_changed.emit(nearby_interactable.duplicate())

func _execute_interaction(target: Dictionary) -> void:
	var kind: StringName = target.get("kind", &"")
	var eid: StringName = target.get("id", &"")
	match kind:
		&"collectible":
			if not collectibles.has(eid):
				return
			var crec: Dictionary = collectibles[eid]
			if bool(crec.get("collected", false)):
				return
			var ent: Dictionary = crec["entity"]
			var g_ticks: int = maxi(0, int(ent.get("gather_ticks", 0)))
			if g_ticks > 0 and match_ctrl != null and match_ctrl.player_actor != null:
				if not _gather_state.is_empty() and _gather_state.get("entity_id", &"") == eid:
					return
				_gather_state = {
					"entity_id": eid,
					"label": String(ent.get("display_name", "采集物")),
					"elapsed_ticks": 0,
					"total_ticks": g_ticks,
					"start_pos": match_ctrl.player_actor.pos,
				}
				gather_progress_changed.emit(_gather_state.duplicate())
				return
			_complete_collectible(eid)

		&"quest_object":
			if not quest_objects.has(eid):
				return
			var qrec: Dictionary = quest_objects[eid]
			var ent_q: Dictionary = qrec["entity"]
			var repeatable: bool = bool(ent_q.get("repeatable", false))
			if bool(qrec.get("completed", false)) and not repeatable:
				return
			var req_i: StringName = StringName(String(ent_q.get("required_item_id", "")))
			var req_icnt: int = maxi(1, int(ent_q.get("required_item_count", 1)))
			if req_i != &"":
				if not has_item(req_i, req_icnt):
					var idef_m: Dictionary = resolve_item_def(req_i)
					banner_requested.emit("行囊缺少「%s ×%d」，无法交互" % [String(idef_m.get("name", String(req_i))), req_icnt], Color(0.92, 0.54, 0.32, 1.0))
					return
				if bool(ent_q.get("consume_required_item", false)):
					consume_item(req_i, req_icnt)
			if not repeatable:
				qrec["completed"] = true
				quest_object_state_changed.emit(eid, true)
			var inspect_txt: String = String(ent_q.get("inspect_text", "")).strip_edges()
			if not inspect_txt.is_empty():
				banner_requested.emit("❖ %s" % inspect_txt, Color(0.95, 0.88, 0.64, 1.0))
			var rew_i: StringName = StringName(String(ent_q.get("reward_item_id", "")))
			var rew_cnt: int = maxi(1, int(ent_q.get("reward_item_count", 1)))
			if rew_i != &"":
				var added_q: int = add_item(rew_i, rew_cnt, true)
				if added_q > 0:
					var idef_rw: Dictionary = resolve_item_def(rew_i)
					if inspect_txt.is_empty():
						banner_requested.emit("✦ 获得：%s ×%d" % [String(idef_rw.get("name", String(rew_i))), added_q], Color(0.76, 0.92, 0.68, 1.0))
			var unlock_wq: StringName = StringName(String(ent_q.get("unlock_weapon_id", "")))
			if unlock_wq != &"" and match_ctrl != null and match_ctrl.grant_player_weapon(unlock_wq):
				if not (unlock_wq in unlocked_weapons):
					unlocked_weapons.append(unlock_wq)
			var unlock_gq: StringName = StringName(String(ent_q.get("unlock_gear_id", "")))
			if unlock_gq != &"" and match_ctrl != null:
				match_ctrl.grant_player_gear(unlock_gq)
			var l_obs_q: StringName = StringName(String(ent_q.get("linked_obstacle_id", "")))
			if l_obs_q != &"" and match_ctrl != null and match_ctrl.arena != null:
				match_ctrl.arena.set_obstacle_active(l_obs_q, false)
				toggled_obstacles[l_obs_q] = false
				obstacle_state_changed.emit(l_obs_q, false)
				sfx_requested.emit(&"gate_open")
			else:
				sfx_requested.emit(&"pickup")
			_advance_objective_type(&"interact", eid, 1)
			_emit_snapshot()

		&"checkpoint":
			if not checkpoints.has(eid):
				return
			var cprec: Dictionary = checkpoints[eid]
			var ent_c: Dictionary = cprec["entity"]
			cprec["activated"] = true
			active_checkpoint_id = eid
			active_checkpoint_pos = ent_c.get("pos", Vector2.ZERO) as Vector2
			var refill_sub: int = maxi(0, int(ent_c.get("refill_substitutes", 1)))
			if match_ctrl != null and match_ctrl.player_actor != null:
				var p: NinjaController = match_ctrl.player_actor
				if p.substitute_dolls < refill_sub:
					p.substitute_dolls = refill_sub
				for si in range(p.weapon_slots.size()):
					var w_s: WeaponDefinition = p.weapon_slots[si]
					if w_s != null:
						p.slot_ammo[si] = w_s.max_ammo
						if si == p.active_weapon_slot:
							p.ammo = w_s.max_ammo
			checkpoint_activated.emit(eid, active_checkpoint_pos)
			sfx_requested.emit(&"checkpoint")
			if map_def != null and map_def.map_id != &"__editor_playtest":
				save_progress()
			banner_requested.emit("✦ 已参拜 %s · 设为复活点并补满忍具" % String(ent_c.get("display_name", "地藏石龛")), Color(0.95, 0.86, 0.52, 1.0))
			_emit_snapshot()

		&"npc":
			if not npc_by_id.has(eid):
				return
			var ent_n: Dictionary = npc_by_id[eid]
			sfx_requested.emit(&"dialogue")
			_advance_objective_type(&"talk", eid, 1)
			var ready_q: StringName = _find_ready_turn_in_quest(eid)
			if ready_q != &"":
				var qdef_r: Dictionary = quests_by_id.get(ready_q, {})
				var qtitle_r: String = String(qdef_r.get("title", String(ready_q)))
				_active_dialogue = {
					"id": &"__turn_in",
					"lines": [{
						"speaker": String(ent_n.get("display_name", "村民")),
						"skin_id": ent_n.get("skin_id", &"komuso_flute"),
						"text": "你已完成委托「%s」？干得漂亮，这是答应你的酬谢。" % qtitle_r,
						"choices": [
							{"label": "交付委托并领取奖励", "action": &"turn_in_quest", "action_arg": ready_q},
							{"label": "稍后再来", "action": &"close"},
						],
					}],
				}
				_active_dialogue_line_idx = 0
				_active_dialogue_npc_id = eid
				_emit_dialogue_state()
				return
			# Dynamic NPC dialogue routing based on linked quest state (active / completed / default)
			var linked_q: StringName = StringName(String(ent_n.get("quest_id", "")))
			var linked_q_st: StringName = quest_states.get(linked_q, &"") if linked_q != &"" else &""
			var chosen_dlg_id: StringName = StringName(String(ent_n.get("dialogue_id", "")))
			if linked_q_st == &"active":
				var act_did: StringName = StringName(String(ent_n.get("active_dialogue_id", "")))
				if act_did != &"" and dialogues_by_id.has(act_did):
					chosen_dlg_id = act_did
				else:
					var qdef_a: Dictionary = quests_by_id.get(linked_q, {})
					_active_dialogue = {
						"id": &"__active_hint",
						"lines": [{
							"speaker": String(ent_n.get("display_name", "村民")),
							"skin_id": ent_n.get("skin_id", &"komuso_flute"),
							"text": "委托「%s」尚未完成，办妥后再来寻我。" % String(qdef_a.get("title", String(linked_q))),
							"choices": [{"label": "明白", "action": &"close"}],
						}],
					}
					_active_dialogue_line_idx = 0
					_active_dialogue_npc_id = eid
					_emit_dialogue_state()
					return
			elif linked_q_st == &"completed":
				var done_did: StringName = StringName(String(ent_n.get("completed_dialogue_id", "")))
				if done_did != &"" and dialogues_by_id.has(done_did):
					chosen_dlg_id = done_did
			if chosen_dlg_id != &"" and dialogues_by_id.has(chosen_dlg_id):
				_active_dialogue = dialogues_by_id[chosen_dlg_id]
				_active_dialogue_line_idx = 0
				_active_dialogue_npc_id = eid
				_emit_dialogue_state()
			else:
				_active_dialogue = {
					"id": &"__fallback",
					"lines": [{
						"speaker": String(ent_n.get("display_name", "村民")),
						"skin_id": ent_n.get("skin_id", &"komuso_flute"),
						"text": "村外竹林近来不太平，行走江湖多加小心。",
						"choices": [{"label": "告辞", "action": &"close"}],
					}],
				}
				_active_dialogue_line_idx = 0
				_active_dialogue_npc_id = eid
				_emit_dialogue_state()

func _complete_collectible(eid: StringName) -> void:
	if not collectibles.has(eid):
		return
	var crec: Dictionary = collectibles[eid]
	if bool(crec.get("collected", false)):
		return
	crec["collected"] = true
	sfx_requested.emit(&"pickup")
	var ent: Dictionary = crec["entity"]
	var r_ticks: int = maxi(0, int(ent.get("respawn_ticks", 0)))
	crec["respawn_at_tick"] = (match_ctrl.sim_tick + r_ticks) if (r_ticks > 0 and match_ctrl != null) else -1
	var item_id: StringName = StringName(String(ent.get("item_id", "")))
	var cnt: int = maxi(1, int(ent.get("item_count", 1)))
	var dname: String = String(ent.get("display_name", String(item_id)))
	if item_id == &"substitute_doll":
		if match_ctrl != null and match_ctrl.player_actor != null:
			match_ctrl.player_actor.substitute_dolls += cnt
		banner_requested.emit("获得道具：替身木偶 ×%d（受致命伤时自动发动）" % cnt, Color(0.96, 0.86, 0.48, 1.0))
	elif item_id != &"":
		var added: int = add_item(item_id, cnt, true)
		var idef: Dictionary = resolve_item_def(item_id)
		var show_name: String = String(idef.get("name", dname))
		banner_requested.emit("采集获得：%s ×%d" % [show_name, maxi(1, added)], Color(0.72, 0.92, 0.68, 1.0))
	var unlock_w: StringName = StringName(String(ent.get("unlock_weapon_id", "")))
	if unlock_w != &"" and match_ctrl != null and match_ctrl.grant_player_weapon(unlock_w):
		if not (unlock_w in unlocked_weapons):
			unlocked_weapons.append(unlock_w)
		banner_requested.emit("✦ 拾得秘籍 · 习得飞镖：%s" % String(unlock_w), Color(1.0, 0.88, 0.46, 1.0))
	var unlock_g: StringName = StringName(String(ent.get("unlock_gear_id", "")))
	if unlock_g != &"" and match_ctrl != null:
		match_ctrl.grant_player_gear(unlock_g)
	collectible_state_changed.emit(eid, true)
	_emit_snapshot()

func _step_collectible_respawns() -> void:
	if collectibles.is_empty() or match_ctrl == null:
		return
	var cur_tick: int = match_ctrl.sim_tick
	for eid: StringName in collectibles.keys():
		var crec: Dictionary = collectibles[eid]
		var rt: int = int(crec.get("respawn_at_tick", -1))
		if bool(crec.get("collected", false)) and rt > 0 and cur_tick >= rt:
			crec["collected"] = false
			crec["respawn_at_tick"] = -1
			collectible_state_changed.emit(eid, false)

func _step_gathering() -> void:
	if _gather_state.is_empty():
		return
	if match_ctrl == null or match_ctrl.player_actor == null or not match_ctrl.player_actor.is_alive() or is_dialogue_open():
		_cancel_gathering()
		return
	var p: NinjaController = match_ctrl.player_actor
	var start_pos: Vector2 = _gather_state.get("start_pos", p.pos) as Vector2
	if p.pos.distance_to(start_pos) > 0.45:
		_cancel_gathering()
		banner_requested.emit("移动中断了采集", Color(0.86, 0.72, 0.48, 1.0))
		return
	var elapsed: int = int(_gather_state.get("elapsed_ticks", 0)) + 1
	var total: int = maxi(1, int(_gather_state.get("total_ticks", 1)))
	_gather_state["elapsed_ticks"] = elapsed
	if elapsed >= total:
		var eid: StringName = _gather_state.get("entity_id", &"")
		_gather_state.clear()
		gather_progress_changed.emit({})
		_complete_collectible(eid)
	else:
		gather_progress_changed.emit(_gather_state.duplicate())

func _cancel_gathering() -> void:
	if _gather_state.is_empty():
		return
	_gather_state.clear()
	gather_progress_changed.emit({})

func _find_ready_turn_in_quest(npc_id: StringName) -> StringName:
	for qid: StringName in quests_by_id.keys():
		if quest_states.get(qid, &"available") == &"ready":
			var q: Dictionary = quests_by_id[qid]
			if StringName(String(q.get("turn_in_npc", ""))) == npc_id:
				return qid
	return &""

func _advance_objective_type(obj_type: StringName, target_id: StringName, delta: int) -> void:
	if delta <= 0:
		return
	var any_changed: bool = false
	for qid: StringName in quests_by_id.keys():
		if quest_states.get(qid, &"available") != &"active":
			continue
		var q: Dictionary = quests_by_id[qid]
		var prog: Dictionary = quest_progress.get(qid, {})
		for obj_v: Variant in q.get("objectives", []):
			if not (obj_v is Dictionary):
				continue
			var obj: Dictionary = obj_v as Dictionary
			if StringName(String(obj.get("type", ""))) != obj_type:
				continue
			var req_tgt: StringName = StringName(String(obj.get("target", "")))
			if req_tgt != &"" and req_tgt != target_id:
				continue
			var oid: StringName = StringName(String(obj.get("id", "")))
			var req_cnt: int = maxi(1, int(obj.get("count", 1)))
			var prev_c: int = int(prog.get(oid, 0))
			var next_c: int = mini(req_cnt, prev_c + delta)
			if next_c != prev_c:
				prog[oid] = next_c
				any_changed = true
				var done_mark: String = " ✓" if next_c >= req_cnt else ""
				banner_requested.emit("▸ %s (%d/%d)%s" % [String(obj.get("label", String(oid))), next_c, req_cnt, done_mark], Color(0.76, 0.94, 0.72, 1.0))
				sfx_requested.emit(&"pickup")
		quest_progress[qid] = prog
		if _check_quest_ready(qid):
			any_changed = true
	if any_changed:
		_emit_snapshot()

func _check_quest_ready(quest_id: StringName) -> bool:
	if quest_states.get(quest_id, &"available") != &"active":
		return false
	var q: Dictionary = quests_by_id.get(quest_id, {})
	var prog: Dictionary = quest_progress.get(quest_id, {})
	for obj_v: Variant in q.get("objectives", []):
		if not (obj_v is Dictionary):
			continue
		var obj: Dictionary = obj_v as Dictionary
		var oid: StringName = StringName(String(obj.get("id", "")))
		var req: int = maxi(1, int(obj.get("count", 1)))
		if int(prog.get(oid, 0)) < req:
			return false
	quest_states[quest_id] = &"ready"
	var turn_in: StringName = StringName(String(q.get("turn_in_npc", "")))
	if turn_in == &"":
		turn_in_quest(quest_id)
	else:
		var tn_name: String = String((npc_by_id[turn_in] as Dictionary).get("display_name", String(turn_in))) if npc_by_id.has(turn_in) else String(turn_in)
		sfx_requested.emit(&"quest_accept")
		banner_requested.emit("✦ 委托目标达成！请返回向「%s」复命" % tn_name, Color(0.98, 0.88, 0.50, 1.0))
	return true

func _emit_dialogue_state() -> void:
	if not is_dialogue_open():
		dialogue_changed.emit({})
		return
	var lines: Array = _active_dialogue.get("lines", [])
	var line: Dictionary = lines[_active_dialogue_line_idx] if _active_dialogue_line_idx < lines.size() else {}
	dialogue_changed.emit({
		"open": true,
		"speaker": String(line.get("speaker", "")),
		"skin_id": StringName(String(line.get("skin_id", ""))),
		"text": String(line.get("text", "")),
		"choices": _get_filtered_dialogue_choices(line),
		"line_index": _active_dialogue_line_idx,
		"line_count": lines.size(),
		"has_more": _active_dialogue_line_idx + 1 < lines.size(),
	})

func _emit_snapshot() -> void:
	snapshot_changed.emit(get_hud_snapshot())

func _find_actor(aid: int) -> NinjaController:
	if match_ctrl == null:
		return null
	for a: NinjaController in match_ctrl.actors:
		if a != null and a.actor_id == aid:
			return a
	return null

func _load_profile_for_tier(tier: StringName) -> AIProfile:
	var path: String = "res://data/ai/genin_akakiba.tres"
	if tier == &"chunin":
		path = "res://data/ai/chunin_akakiba.tres"
	elif tier == &"jonin":
		path = "res://data/ai/jonin_akakiba.tres"
	if ResourceLoader.exists(path):
		return (load(path) as AIProfile).duplicate() as AIProfile
	return AIProfile.new()
