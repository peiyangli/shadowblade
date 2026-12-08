class_name QuestDirector
extends RefCounted

## 60Hz authoritative story-quest director for Shadow Blade ("影流试炼").
## Runs directly on top of MatchController/ProjectileSystem/HitResolver with zero rule duplication:
## - Tracks per-step objectives, seamless same-map dojo transitions, and final-kill slowmo hooks
## - Drives character emotes, non-blocking in-combat NPC barks, interactive key prompts,
##   progressive retry guidance (no permanent debug clutter), and 20-character skin unlocking!

signal quest_state_changed(snapshot: Dictionary)
signal dialogue_updated(line: Dictionary, has_more: bool, blocking: bool)
signal speaker_emote_requested(skin_id: StringName, emote: StringName)
signal bark_emitted(skin_id: StringName, speaker_name: String, text: String, accent_color: Color)
signal chapter_intro_requested(badge: String, title: String, subtitle: String, map_name: String)
signal step_transition_started(is_seamless: bool, step_title: String)
signal final_kill_triggered(world_pos: Vector2, killer_id: int)
signal assist_prompt_requested(fail_count: int)
signal weapon_pick_requested(featured_weapons: Array, current_weapon: StringName)
signal chapter_completed(summary: Dictionary)
signal stage_rebuilt(map_def: MapDefinition, actor_specs: Array)
signal transient_banner(text: String, color: Color)

var active: bool = false
var chapter: Dictionary = {}
var step_index: int = 0
var step_def: Dictionary = {}
var last_transition_seamless: bool = false

var match_ctrl: MatchController = null
var brains: Dictionary = {} # actor_id -> QuestNpcBrain
var actor_specs: Array[Dictionary] = []

# Per-step objective counters
var waypoints: Array[Dictionary] = [] # [{ "pos": Vector2, "radius": float, "visited": bool }]
var count_dodge: int = 0
var count_pickup: int = 0
var count_guard_or_parry: int = 0
var count_parry: int = 0
var count_charge_cancel: int = 0
var count_charged_throw: int = 0
var count_wire_anchor: int = 0
var count_wire_reel: int = 0
var count_wire_grapple: int = 0
var count_split_burst: int = 0
var count_item_pickup: int = 0

# Dialogue, barks & transition timers (60Hz ticks!)
var _dialogue_queue: Array[Dictionary] = []
var _dialogue_is_outro: bool = false
var _waiting_weapon_pick: bool = false
var _step_clear_ticks: int = -1
var _retry_ticks: int = -1
var _ammo_dry_ticks: int = 0
var _step_death_count: int = 0
var _last_bark_tick: int = -500
var _last_map_id: StringName = &""
var _selected_boss_weapon: StringName = &"straight"
var _seed_counter: int = 5001

func get_current_speaker_info() -> Dictionary:
	if _dialogue_queue.is_empty():
		return {}
	return _dialogue_queue[0]

func get_audio_mood() -> StringName:
	if not active:
		return &"shrine"
	if step_def.has("audio_mood"):
		return step_def["audio_mood"]
	return chapter.get("audio_mood", &"skirmish")

func is_parry_assist_step() -> bool:
	return active and bool(step_def.get("parry_assist_ring", false))

func _is_skin_on_field(skin_id: StringName) -> bool:
	if skin_id == NinjaSkinDefinition.SKIN_SHADOW_MOON:
		return true
	for sp: Dictionary in actor_specs:
		if not bool(sp.get("dummy", false)) and sp.get("skin", &"") == skin_id:
			return true
	return false

func _emit_current_dialogue() -> void:
	if _dialogue_queue.is_empty():
		dialogue_updated.emit({}, false, false)
		return
	var line: Dictionary = _dialogue_queue[0].duplicate()
	var sid: StringName = line.get("skin", NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA)
	line["on_field"] = _is_skin_on_field(sid)
	line["role_tag"] = QuestCatalog.get_speaker_role_tag(sid)
	line["voice_pitch"] = QuestCatalog.get_speaker_voice_pitch(sid)
	line["line_index"] = 1
	line["remaining"] = _dialogue_queue.size()
	var emote: StringName = line.get("emote", &"point")
	speaker_emote_requested.emit(sid, emote)
	dialogue_updated.emit(line, _dialogue_queue.size() > 1, _dialogue_is_outro)

func _try_emit_bark(skin_id: StringName, text: String, min_gap_ticks: int = 120) -> void:
	if not active or not _dialogue_queue.is_empty() or match_ctrl == null:
		return
	if match_ctrl.sim_tick - _last_bark_tick < min_gap_ticks:
		return
	_last_bark_tick = match_ctrl.sim_tick
	var def := NinjaSkinDefinition.load_skin(skin_id)
	bark_emitted.emit(skin_id, def.display_name, text, def.accent_color)

func _pick_chapter_ally_skin() -> StringName:
	var allies: Array = chapter.get("ally_skins", [])
	if not allies.is_empty():
		return allies[0]
	return NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA

func start_chapter(p_chapter_id: StringName, p_match_ctrl: MatchController) -> bool:
	var ch: Dictionary = QuestCatalog.get_chapter(p_chapter_id)
	if ch.is_empty() or p_match_ctrl == null:
		return false
	chapter = ch
	match_ctrl = p_match_ctrl
	active = true
	step_index = 0
	_step_death_count = 0
	_last_map_id = &""
	_selected_boss_weapon = &"straight"
	var mdef := MapDefinition.load_map(ch.get("map_id", MapDefinition.MAP_CRESCENT_SHRINE))
	chapter_intro_requested.emit(
		String(ch.get("badge", "试炼")),
		String(ch.get("title", "")),
		String(ch.get("location_tag", mdef.display_name)),
		mdef.display_name
	)
	_load_step(0, false)
	return true

func stop_quest() -> void:
	active = false
	chapter = {}
	step_def = {}
	brains.clear()
	actor_specs.clear()
	waypoints.clear()
	_dialogue_queue.clear()
	_waiting_weapon_pick = false
	_step_clear_ticks = -1
	_retry_ticks = -1
	_step_death_count = 0
	_last_map_id = &""
	last_transition_seamless = false
	if match_ctrl != null:
		match_ctrl.quest_mode_active = false
		match_ctrl.quest_allow_round_end = false
		match_ctrl.quest_disable_timeout = false
		match_ctrl.rounds_to_win_override = -1

func is_blocking_input() -> bool:
	return _waiting_weapon_pick or (_dialogue_queue.size() > 0 and _dialogue_is_outro)

func advance_dialogue() -> void:
	if _dialogue_queue.is_empty():
		return
	_dialogue_queue.pop_front()
	if _dialogue_queue.is_empty():
		dialogue_updated.emit({}, false, false)
		if _dialogue_is_outro:
			_dialogue_is_outro = false
			_advance_after_step_clear()
	else:
		_emit_current_dialogue()

func select_step_weapon(weapon_id: StringName) -> void:
	_selected_boss_weapon = weapon_id
	_waiting_weapon_pick = false
	if match_ctrl != null:
		match_ctrl.swap_player_weapon(weapon_id)
		if bool(step_def.get("is_boss_duel", false)):
			match_ctrl.player_weapon_id = weapon_id
	_emit_snapshot()

func skip_current_step() -> void:
	if not active:
		return
	_dialogue_queue.clear()
	_dialogue_is_outro = false
	_waiting_weapon_pick = false
	_step_clear_ticks = -1
	_retry_ticks = -1
	_advance_after_step_clear()

func retry_current_step() -> void:
	if not active:
		return
	_load_step(step_index, true)

func compute_npc_commands() -> Dictionary:
	var cmds: Dictionary = {}
	if not active or match_ctrl == null:
		return cmds
	var hold_hostiles: bool = not _dialogue_queue.is_empty()
	for aid: int in brains.keys():
		var brain: QuestNpcBrain = brains[aid]
		var act: NinjaController = _find_actor(aid)
		if act != null:
			if hold_hostiles and (brain.brain_kind == &"instructor_shoot" or brain.brain_kind == &"enemy_skirmish" or brain.brain_kind == &"ally_coop"):
				var idle_c := CombatCommand.new()
				if match_ctrl.player_actor != null:
					var d_p: Vector2 = match_ctrl.player_actor.pos - act.pos
					idle_c.aim = d_p.normalized() if d_p.length_squared() > 0.01 else act.facing_dir
				cmds[aid] = idle_c
			else:
				cmds[aid] = brain.compute_command(act, match_ctrl)
	return cmds

func on_round_started_in_boss_duel(round_id: int) -> void:
	if not active or match_ctrl == null:
		return
	for aid: int in brains.keys():
		var brain: QuestNpcBrain = brains[aid]
		brain.reset_for_round(match_ctrl.sim_tick, _seed_counter + round_id * 113)

func on_boss_match_ended(summary: Dictionary) -> void:
	if not active or not bool(step_def.get("is_boss_duel", false)):
		return
	if int(summary.get("winner_id", 0)) == 1:
		_trigger_step_complete()
	else:
		_step_death_count += 1
		transient_banner.emit("败于赤牙之手 · 重整架势再战！", Color(0.95, 0.34, 0.24, 1.0))
		if _step_death_count >= 3:
			assist_prompt_requested.emit(_step_death_count)
		_retry_ticks = 60

func on_combat_event(ev: CombatEvent) -> void:
	if not active or ev == null or _step_clear_ticks >= 0 or _retry_ticks >= 0:
		return
	if ev.target_id == 1:
		if ev.outcome == CombatTypes.HitOutcome.BLOCKED:
			count_guard_or_parry += 1
			if is_parry_assist_step():
				_try_emit_bark(NinjaSkinDefinition.SKIN_RONIN_KASA, "磕落来镖了！下一发用左键挥刀迎锋斩反！", 70)
		elif ev.outcome == CombatTypes.HitOutcome.PARRIED:
			count_guard_or_parry += 1
			count_parry += 1
			transient_banner.emit("✦ 完美斩反 · 借力反杀！", Color(1.0, 0.90, 0.45, 1.0))
			_try_emit_bark(_pick_chapter_ally_skin(), "漂亮！好利落的一刀斩反！", 60)
	elif ev.outcome == CombatTypes.HitOutcome.LETHAL:
		# Check if this kill wiped the last enemy -> trigger cinematic slowmo!
		var remaining_enemies: int = 0
		if match_ctrl != null:
			for a: NinjaController in match_ctrl.actors:
				if a != null and a.team_id == 2 and a.is_alive():
					remaining_enemies += 1
		if remaining_enemies == 0:
			final_kill_triggered.emit(ev.contact_point, ev.source_id)
		elif ev.source_id != 1:
			# Ally got a kill in 2v2! Call out to player!
			for sp: Dictionary in actor_specs:
				if int(sp.get("id", -1)) == ev.source_id:
					var al_skin: StringName = sp.get("skin", _pick_chapter_ally_skin())
					_try_emit_bark(al_skin, "这边解决一个！剩下的交给你收尾！", 50)
					break
		elif remaining_enemies == 1 and bool(step_def.get("require_kill_enemies", false)):
			var has_ally: bool = false
			for sp2: Dictionary in actor_specs:
				if sp2.get("brain", &"") == &"ally_coop":
					has_ally = true
					_try_emit_bark(sp2.get("skin", _pick_chapter_ally_skin()), "好身手！最后一个我来牵制，你上！", 60)
					break
			if not has_ally and int(step_def.get("player_ammo", -1)) == 2 and match_ctrl.player_actor != null and match_ctrl.player_actor.ammo <= 0:
				_try_emit_bark(NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "镖用空啦！快捡起地上的发光飞镖补刀！", 60)

func on_feedback_event(fb: Dictionary) -> void:
	if not active or _step_clear_ticks >= 0 or _retry_ticks >= 0:
		return
	var aid: int = int(fb.get("actor_id", 0))
	if aid != 1:
		return
	var ft: StringName = fb.get("type", &"")
	# If player starts attacking during non-blocking intro banter, smoothly clear dialogue so action flows!
	if (ft == &"throw_windup" or ft == &"melee_windup") and not _dialogue_queue.is_empty() and not _dialogue_is_outro:
		_dialogue_queue.clear()
		dialogue_updated.emit({}, false, false)
	match ft:
		&"dodge":
			count_dodge += 1
		&"pickup":
			count_pickup += 1
		&"charge_cancelled":
			count_charge_cancel += 1
			transient_banner.emit("✦ 蓄力取消 · 虚实骗防！", Color(0.55, 0.90, 0.98, 1.0))
			_try_emit_bark(NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "收放自如！对面要是早举刀就中计啦！", 80)
		&"charged_throw":
			count_charged_throw += 1
		&"wire_reel":
			count_wire_reel += 1
		&"wire_grapple":
			count_wire_grapple += 1
			transient_banner.emit("✦ 影索飞钩 · 凌空跨江！", Color(0.75, 0.92, 1.0, 1.0))
			_try_emit_bark(NinjaSkinDefinition.SKIN_BAMBOO_BANDIT, "哈哈漂亮！飞索就得这么荡！", 80)
		&"split_burst":
			count_split_burst += 1
		&"item_picked":
			count_item_pickup += 1
			_try_emit_bark(NinjaSkinDefinition.SKIN_ONMYOJI_EBOSHI, "灵印入体，此击势不可挡！", 80)
		&"no_ammo":
			_try_emit_bark(_pick_chapter_ally_skin(), "手里没镖了，先捡回地上的飞镖！", 150)

func step_tick() -> void:
	if not active or match_ctrl == null:
		return

	# Seamless 0.8s retry countdown after player one-hit-kill death
	if _retry_ticks >= 0:
		_retry_ticks -= 1
		if _retry_ticks <= 0:
			_retry_ticks = -1
			_load_step(step_index, true)
		return

	# Celebratory beat before advancing to next step
	if _step_clear_ticks >= 0:
		_step_clear_ticks -= 1
		if _step_clear_ticks <= 0:
			_step_clear_ticks = -1
			var outro: Array = step_def.get("outro_lines", [])
			if not outro.is_empty():
				_dialogue_queue = []
				for line: Dictionary in outro:
					_dialogue_queue.append(line)
				_dialogue_is_outro = true
				_emit_current_dialogue()
			else:
				_advance_after_step_clear()
		return

	if bool(step_def.get("is_boss_duel", false)):
		return

	# Player one-hit-kill death -> 0.8s quick retry + encouraging bark!
	if match_ctrl.player_actor != null and not match_ctrl.player_actor.is_alive():
		_step_death_count += 1
		transient_banner.emit("一击阵亡 · 墨散重来", Color(0.95, 0.34, 0.24, 1.0))
		if is_parry_assist_step():
			_try_emit_bark(NinjaSkinDefinition.SKIN_RONIN_KASA, "别慌，盯住来镖飞近那一刻按下左键挥刀斩反！", 20)
		else:
			_try_emit_bark(_pick_chapter_ally_skin(), "失手了？没事，影流决斗本就在毫厘之间，再来！", 20)
		if _step_death_count >= 3:
			assist_prompt_requested.emit(_step_death_count)
		_retry_ticks = 48 # 0.8s at 60Hz
		return

	# Waypoint checks
	if match_ctrl.player_actor != null and match_ctrl.player_actor.is_alive():
		for wp: Dictionary in waypoints:
			if not bool(wp["visited"]):
				var wpos: Vector2 = wp["pos"]
				if match_ctrl.player_actor.pos.distance_to(wpos) <= float(wp["radius"]):
					wp["visited"] = true
					transient_banner.emit("✦ 月纹踏点达成", Color(0.55, 0.95, 0.82, 1.0))

	# Anti-softlock rescue pickup if player is completely out of ammo/projectiles/pickups
	if bool(step_def.get("require_kill_enemies", false)) and int(step_def.get("player_ammo", -1)) != 0 and match_ctrl.player_actor != null and match_ctrl.player_actor.is_alive():
		var p_act: NinjaController = match_ctrl.player_actor
		var p_wid: StringName = p_act.ranged_weapon.weapon_id if p_act.ranged_weapon != null else &"straight"
		if p_act.ammo <= 0:
			var any_live_source: bool = false
			for pr in match_ctrl.proj_sys.projectiles:
				if pr.alive and (pr.current_owner_id == 1 or pr.original_shooter_id == 1):
					any_live_source = true
					break
			if not any_live_source:
				for pk in match_ctrl.proj_sys.pickups:
					if pk.alive and pk.weapon_id == p_wid:
						any_live_source = true
						break
			if not any_live_source:
				_ammo_dry_ticks += 1
				if _ammo_dry_ticks >= 45:
					_ammo_dry_ticks = 0
					var safe_pt: Vector2 = match_ctrl.arena.find_nearest_legal_point(Vector2(0.0, 2.4), 0.35)
					match_ctrl.proj_sys.spawn_pickup(p_wid, safe_pt, match_ctrl.sim_tick)
					transient_banner.emit("备镖已落于庭中 · 走近拾回", Color(1.0, 0.86, 0.42, 1.0))
			else:
				_ammo_dry_ticks = 0
		else:
			_ammo_dry_ticks = 0

	# Live wire-grapple prompt in Wire Mastery step so players immediately see to press Q for grapple!
	if match_ctrl.player_actor != null and match_ctrl.player_actor.is_alive():
		var aw_p := match_ctrl.proj_sys.has_active_wire_for(1)
		if aw_p != null:
			if count_wire_anchor == 0:
				count_wire_anchor = 1
			if int(step_def.get("require_wire_grapple", 0)) > 0 and count_wire_grapple == 0 and not aw_p.is_charged:
				_try_emit_bark(NinjaSkinDefinition.SKIN_BAMBOO_BANDIT, "按 E 射出的普镖会自动拉回！按 Q 聚力射向对岸就能直接施展影索飞钩过江！", 180)

	if match_ctrl.sim_tick % 10 == 0:
		_emit_snapshot()

	if _is_step_objective_complete():
		_trigger_step_complete()

func _trigger_step_complete() -> void:
	if _step_clear_ticks >= 0:
		return
	transient_banner.emit("✦ 本节达成 · %s" % String(step_def.get("title", "")), Color(1.0, 0.88, 0.44, 1.0))
	_step_clear_ticks = 38 # ~0.63s celebratory beat
	_emit_snapshot()

func _advance_after_step_clear() -> void:
	var steps: Array = chapter.get("steps", [])
	_step_death_count = 0
	if step_index + 1 < steps.size():
		_load_step(step_index + 1, false)
	else:
		_complete_chapter()

func _complete_chapter() -> void:
	var cid: StringName = chapter.get("id", &"")
	var unlocked_now: Array[StringName] = []
	var unlock_list: Array = chapter.get("unlock_skins", [])
	for sid_v in unlock_list:
		var sid: StringName = sid_v
		if not AppSettings.is_skin_unlocked(sid, false):
			unlocked_now.append(sid)
		AppSettings.unlock_skin(sid)
	var unlocked_weapons_now: Array[StringName] = []
	var unlock_w_list: Array = chapter.get("unlock_weapons", [])
	for wid_v in unlock_w_list:
		var wid: StringName = wid_v
		if not AppSettings.is_weapon_unlocked(wid, false):
			unlocked_weapons_now.append(wid)
		AppSettings.unlock_weapon(wid)
	AppSettings.mark_quest_chapter_completed(cid)
	AppSettings.save_settings()

	var summary := {
		"chapter_id": cid,
		"title": String(chapter.get("title", "")),
		"badge": String(chapter.get("badge", "")),
		"volume_id": chapter.get("volume_id", QuestCatalog.VOL_MAIN),
		"unlocked_skins": unlock_list,
		"newly_unlocked_skins": unlocked_now,
		"unlocked_weapons": unlock_w_list,
		"newly_unlocked_weapons": unlocked_weapons_now,
		"next_chapter_id": QuestCatalog.get_next_chapter_id(cid),
	}
	active = false
	chapter_completed.emit(summary)

func _load_step(idx: int, is_retry: bool) -> void:
	var steps: Array = chapter.get("steps", [])
	if idx < 0 or idx >= steps.size():
		return
	step_index = idx
	step_def = steps[idx]
	_seed_counter += 23
	_step_clear_ticks = -1
	_retry_ticks = -1
	_ammo_dry_ticks = 0
	_waiting_weapon_pick = false

	# Reset counters
	count_dodge = 0
	count_pickup = 0
	count_guard_or_parry = 0
	count_parry = 0
	count_charge_cancel = 0
	count_charged_throw = 0
	count_wire_anchor = 0
	count_wire_reel = 0
	count_wire_grapple = 0
	count_split_burst = 0
	count_item_pickup = 0
	waypoints.clear()
	for wp_pos: Vector2 in step_def.get("waypoints", []):
		waypoints.append({"pos": wp_pos, "radius": 1.35, "visited": false})

	var map_id: StringName = chapter.get("map_id", MapDefinition.MAP_CRESCENT_SHRINE)
	var seamless: bool = (
		not is_retry
		and bool(step_def.get("seamless_from_prev", false))
		and _last_map_id == map_id
		and idx > 0
	)
	last_transition_seamless = seamless
	_last_map_id = map_id

	var map_def: MapDefinition = MapDefinition.load_map(map_id)
	var p_weapon: StringName = step_def.get("player_weapon", &"straight")
	if bool(step_def.get("pick_weapon_before_step", false)) and is_retry:
		p_weapon = _selected_boss_weapon
	var p_pos: Vector2 = step_def.get("player_pos", map_def.spawn_b)
	var p_face: Vector2 = step_def.get("player_face", Vector2(0.0, -1.0))
	var items_on: bool = bool(step_def.get("items_enabled", false))
	var is_boss: bool = bool(step_def.get("is_boss_duel", false))
	var r_win: int = int(step_def.get("rounds_to_win", 2)) if is_boss else -1
	var p_ammo: int = int(step_def.get("player_ammo", -1))

	match_ctrl.start_quest_stage(map_def, p_weapon, p_pos, p_face, _seed_counter, items_on, is_boss, r_win, p_ammo)

	var force_relic: StringName = step_def.get("force_spawn_relic", &"")
	if force_relic != &"":
		match_ctrl.item_sys.clear_all()
		var item_d: ArenaItemSystem.ArenaItemData = match_ctrl.item_sys.spawn_item_direct(
			force_relic,
			Vector2.ZERO,
			match_ctrl.sim_tick,
			true,
			"中央祭坛"
		)
		item_d.expire_tick = 999999

	# Build quest actors & brains
	brains.clear()
	actor_specs.clear()
	var specs: Array = step_def.get("actors", [])
	for sp_v in specs:
		var sp: Dictionary = sp_v
		var aid: int = int(sp.get("id", 2))
		var aname: String = String(sp.get("name", "武者"))
		var ateam: int = int(sp.get("team", 2))
		var aweapon: StringName = sp.get("weapon", &"straight")
		var apos: Vector2 = sp.get("pos", map_def.spawn_a)
		var aface: Vector2 = (p_pos - apos).normalized() if apos.distance_squared_to(p_pos) > 0.01 else Vector2(0.0, 1.0)
		var is_dum: bool = bool(sp.get("dummy", false))
		match_ctrl.add_quest_actor(aid, aname, ateam, aweapon, apos, aface, is_dum)

		var brain := QuestNpcBrain.new()
		brain.setup(sp, match_ctrl.arena, _seed_counter)
		brains[aid] = brain
		actor_specs.append(sp)

	if not is_retry:
		step_transition_started.emit(seamless, String(step_def.get("title", "")))
	stage_rebuilt.emit(map_def, actor_specs)

	_dialogue_queue.clear()
	_dialogue_is_outro = false
	if not is_retry:
		var intro: Array = step_def.get("intro_lines", [])
		for line: Dictionary in intro:
			_dialogue_queue.append(line)
	if not _dialogue_queue.is_empty():
		_emit_current_dialogue()
	else:
		dialogue_updated.emit({}, false, false)

	if bool(step_def.get("pick_weapon_before_step", false)) and not is_retry:
		_waiting_weapon_pick = true
		var pick_pool: Array[StringName] = []
		for wid_c: StringName in WeaponDefinition.ALL_RANGED_IDS:
			if AppSettings.is_weapon_unlocked(wid_c, false) or wid_c in chapter.get("featured_weapons", []):
				pick_pool.append(wid_c)
		if pick_pool.is_empty():
			pick_pool = [&"straight"]
		weapon_pick_requested.emit(pick_pool, p_weapon)

	_emit_snapshot()

func _is_step_objective_complete() -> bool:
	for wp: Dictionary in waypoints:
		if not bool(wp["visited"]):
			return false
	if count_dodge < int(step_def.get("require_dodge", 0)):
		return false
	if count_pickup < int(step_def.get("require_pickup", 0)):
		return false
	if count_guard_or_parry < int(step_def.get("require_guard_or_parry", 0)):
		return false
	if count_parry < int(step_def.get("require_parry", 0)):
		return false
	if count_charge_cancel < int(step_def.get("require_charge_cancel", 0)):
		return false
	if count_charged_throw < int(step_def.get("require_charged_throw", 0)):
		return false
	if count_wire_grapple < int(step_def.get("require_wire_grapple", 0)):
		return false
	if count_split_burst < int(step_def.get("require_split_burst", 0)):
		return false
	if count_item_pickup < int(step_def.get("require_item_pickup", 0)):
		return false
	if bool(step_def.get("require_kill_enemies", false)):
		for a: NinjaController in match_ctrl.actors:
			if a != null and a.team_id == 2 and a.is_alive():
				return false
	return true

func get_snapshot() -> Dictionary:
	var steps: Array = chapter.get("steps", [])
	var enemy_alive: int = 0
	var enemy_total: int = 0
	var ally_alive: int = 1 if (match_ctrl != null and match_ctrl.player_actor != null and match_ctrl.player_actor.is_alive()) else 0
	var ally_total: int = 1
	var has_coop_ally: bool = false
	var has_dummy_enemy: bool = false
	if match_ctrl != null:
		for a: NinjaController in match_ctrl.actors:
			if a == null or a.actor_id == 1:
				continue
			if a.team_id == 2:
				enemy_total += 1
				if a.is_alive():
					enemy_alive += 1
			elif a.team_id == 1:
				# Only count real combat coop allies (not idle_watch observers)
				var br: QuestNpcBrain = brains.get(a.actor_id, null)
				if br != null and br.brain_kind == &"ally_coop":
					has_coop_ally = true
					ally_total += 1
					if a.is_alive():
						ally_alive += 1
	for sp: Dictionary in actor_specs:
		if int(sp.get("team", 2)) == 2 and bool(sp.get("dummy", false)):
			has_dummy_enemy = true

	var checklist: Array[String] = []
	if not waypoints.is_empty():
		var vis_cnt: int = 0
		for wp: Dictionary in waypoints:
			if bool(wp["visited"]): vis_cnt += 1
		checklist.append("%s 踏过月纹踏点 (%d/%d)" % ["☑" if vis_cnt >= waypoints.size() else "☐", vis_cnt, waypoints.size()])
	var req_d: int = int(step_def.get("require_dodge", 0))
	if req_d > 0:
		checklist.append("%s 影步闪避 (%d/%d)" % ["☑" if count_dodge >= req_d else "☐", mini(count_dodge, req_d), req_d])
	var req_pk: int = int(step_def.get("require_pickup", 0))
	if req_pk > 0:
		checklist.append("%s 拾回落地飞镖 (%d/%d)" % ["☑" if count_pickup >= req_pk else "☐", mini(count_pickup, req_pk), req_pk])
	var req_g: int = int(step_def.get("require_guard_or_parry", 0))
	if req_g > 0:
		checklist.append("%s 磕镖/斩反来镖 (%d/%d)" % ["☑" if count_guard_or_parry >= req_g else "☐", mini(count_guard_or_parry, req_g), req_g])
	var req_p: int = int(step_def.get("require_parry", 0))
	if req_p > 0:
		checklist.append("%s 左键挥刀斩反 (%d/%d)" % ["☑" if count_parry >= req_p else "☐", mini(count_parry, req_p), req_p])
	var req_cc: int = int(step_def.get("require_charge_cancel", 0))
	if req_cc > 0:
		checklist.append("%s 蓄力取消骗防 (%d/%d)" % ["☑" if count_charge_cancel >= req_cc else "☐", mini(count_charge_cancel, req_cc), req_cc])
	var req_ct: int = int(step_def.get("require_charged_throw", 0))
	if req_ct > 0:
		checklist.append("%s 释放满蓄杀招 (%d/%d)" % ["☑" if count_charged_throw >= req_ct else "☐", mini(count_charged_throw, req_ct), req_ct])
	var req_wg: int = int(step_def.get("require_wire_grapple", 0))
	if req_wg > 0:
		checklist.append("%s 影索飞钩跨江 (%d/%d)" % ["☑" if count_wire_grapple >= req_wg else "☐", mini(count_wire_grapple, req_wg), req_wg])
	var req_sb: int = int(step_def.get("require_split_burst", 0))
	if req_sb > 0:
		checklist.append("%s 空中引爆裂刃 (%d/%d)" % ["☑" if count_split_burst >= req_sb else "☐", mini(count_split_burst, req_sb), req_sb])
	var req_it: int = int(step_def.get("require_item_pickup", 0))
	if req_it > 0:
		checklist.append("%s 拾取残月灵符 (%d/%d)" % ["☑" if count_item_pickup >= req_it else "☐", mini(count_item_pickup, req_it), req_it])
	if bool(step_def.get("require_kill_enemies", false)) and enemy_total > 0:
		var defeated: int = enemy_total - enemy_alive
		checklist.append("%s 击败目标 (%d/%d)" % ["☑" if enemy_alive == 0 else "☐", defeated, enemy_total])
	if bool(step_def.get("is_boss_duel", false)) and match_ctrl != null:
		var r_win: int = int(step_def.get("rounds_to_win", 2))
		checklist.append("⚔ 宿敌决斗 · 无名 %d : %d 赤牙（先胜 %d 局）" % [match_ctrl.player_score, match_ctrl.ai_score, r_win])

	# Build dynamic completion state for interactive key prompts
	var key_prompts: Array[Dictionary] = []
	for kp_v in step_def.get("key_prompts", []):
		var kp: Dictionary = (kp_v as Dictionary).duplicate()
		var act_k: StringName = kp.get("action", &"")
		var done_k: bool = false
		match act_k:
			&"dodge": done_k = count_dodge >= maxi(1, req_d)
			&"pickup": done_k = count_pickup >= maxi(1, req_pk)
			&"guard": done_k = count_guard_or_parry >= maxi(1, req_g)
			&"parry": done_k = count_parry >= maxi(1, req_p)
			&"cancel": done_k = count_charge_cancel >= maxi(1, req_cc)
			&"charge": done_k = count_charged_throw >= maxi(1, req_ct)
			&"wire_anchor": done_k = count_wire_anchor >= 1
			&"wire_reel": done_k = count_wire_reel >= 1
			&"grapple": done_k = count_wire_grapple >= maxi(1, req_wg)
			&"split": done_k = count_split_burst >= maxi(1, req_sb)
			&"item": done_k = count_item_pickup >= maxi(1, req_it)
			&"move":
				if not waypoints.is_empty():
					done_k = true
					for wp2: Dictionary in waypoints:
						if not bool(wp2["visited"]): done_k = false
		kp["done"] = done_k
		key_prompts.append(kp)

	return {
		"active": active,
		"chapter_id": chapter.get("id", &""),
		"chapter_badge": String(chapter.get("badge", "")),
		"chapter_title": String(chapter.get("title", "")),
		"step_index": step_index,
		"step_total": steps.size(),
		"step_title": String(step_def.get("title", "")),
		"objective": String(step_def.get("objective", "")),
		"keys_hint": String(step_def.get("keys_hint", "")),
		"key_prompts": key_prompts,
		"checklist": checklist,
		"ally_alive": ally_alive,
		"ally_total": ally_total,
		"enemy_alive": enemy_alive,
		"enemy_total": enemy_total,
		"has_coop_ally": has_coop_ally,
		"has_dummy_enemy": has_dummy_enemy,
		"is_boss_duel": bool(step_def.get("is_boss_duel", false)),
		"waypoints": waypoints,
	}

func _emit_snapshot() -> void:
	quest_state_changed.emit(get_snapshot())

func _find_actor(aid: int) -> NinjaController:
	if match_ctrl == null:
		return null
	for a: NinjaController in match_ctrl.actors:
		if a != null and a.actor_id == aid:
			return a
	return null
