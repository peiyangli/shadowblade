class_name CombatVoiceDirector
extends Node3D

## Presentation-only Character Voice, 11-Weapon Signature SFX & Epic Male Arena Announcer Director.
## - Maps all 20 NinjaSkinDefinition characters to bespoke voice packs (move/throw/charge/guard/parry/death/select).
## - Enforces per-actor voice priority & anti-spam cooldowns so rapid combat stays crisp and cinematic.
## - Tracks match/arena kill streaks (First Blood, Double/Triple/Quadra/Penta Kill, Unstoppable, Godlike, Shut Down, Double K.O.)
##   and fires booming baritone announcer audio + synchronized HUD callout signals.
## - Never alters gameplay rules, hitboxes, or 60Hz simulation determinism.

signal announcer_callout_triggered(callout_id: StringName, title_cn: String, title_en: String, accent_color: Color)

const VOICE_ACTIONS: Array[StringName] = [
	&"move", &"throw", &"charge", &"guard", &"parry", &"death", &"select",
]

const ANNOUNCER_IDS: Array[StringName] = [
	&"first_blood",
	&"double_kill",
	&"triple_kill",
	&"quadra_kill",
	&"penta_kill",
	&"unstoppable",
	&"godlike",
	&"shut_down",
	&"double_ko",
]

const ANNOUNCER_META: Dictionary = {
	&"first_blood": {
		"file": "ann_first_blood",
		"cn": "一血 · 初斩破阵",
		"en": "FIRST BLOOD",
		"color": Color(0.95, 0.28, 0.22, 1.0),
	},
	&"double_kill": {
		"file": "ann_double_kill",
		"cn": "二连斩 · 双刃夺命",
		"en": "DOUBLE KILL",
		"color": Color(0.98, 0.58, 0.22, 1.0),
	},
	&"triple_kill": {
		"file": "ann_triple_kill",
		"cn": "三连斩 · 疾风扫阵",
		"en": "TRIPLE KILL",
		"color": Color(1.0, 0.78, 0.26, 1.0),
	},
	&"quadra_kill": {
		"file": "ann_quadra_kill",
		"cn": "四连斩 · 血月横空",
		"en": "QUADRA KILL",
		"color": Color(1.0, 0.42, 0.26, 1.0),
	},
	&"penta_kill": {
		"file": "ann_penta_kill",
		"cn": "五连斩 · 影灭众生",
		"en": "PENTA KILL",
		"color": Color(1.0, 0.26, 0.34, 1.0),
	},
	&"unstoppable": {
		"file": "ann_unstoppable",
		"cn": "势不可挡 · 六连绝杀",
		"en": "UNSTOPPABLE",
		"color": Color(0.88, 0.44, 1.0, 1.0),
	},
	&"godlike": {
		"file": "ann_godlike",
		"cn": "超神主宰 · 影刃无双",
		"en": "GODLIKE",
		"color": Color(1.0, 0.90, 0.42, 1.0),
	},
	&"shut_down": {
		"file": "ann_shut_down",
		"cn": "终结连杀 · 逆转乾坤",
		"en": "SHUT DOWN",
		"color": Color(0.38, 0.88, 0.96, 1.0),
	},
	&"double_ko": {
		"file": "ann_double_ko",
		"cn": "同瞬互杀 · 玉石俱焚",
		"en": "DOUBLE K.O.",
		"color": Color(0.96, 0.74, 0.34, 1.0),
	},
}

const ACTION_PRIORITY: Dictionary = {
	&"death": 5,
	&"parry": 4,
	&"charge": 3,
	&"select": 3,
	&"guard": 2,
	&"throw": 2,
	&"move": 1,
}

const ACTION_COOLDOWN_MS: Dictionary = {
	&"death": 0,
	&"parry": 180,
	&"charge": 260,
	&"select": 120,
	&"guard": 540,
	&"throw": 440,
	&"move": 680,
}

# Lazy stream caches
var _voice_cache: Dictionary = {}      # "skin_id/action" -> AudioStream
var _weapon_cache: Dictionary = {}     # "throw_wid" or "charge_wid" -> AudioStream
var _announcer_cache: Dictionary = {}  # callout_id -> AudioStream

# Audio players
var _voice_pool: Array[AudioStreamPlayer3D] = []
var _weapon_pool: Array[AudioStreamPlayer3D] = []
var _select_player: AudioStreamPlayer
var _announcer_player: AudioStreamPlayer

# Per-actor voice state
var _actor_skins: Dictionary = {}      # actor_id -> StringName
var _actor_is_dummy: Dictionary = {}   # actor_id -> bool
var _actor_player: Dictionary = {}     # actor_id -> AudioStreamPlayer3D
var _actor_priority: Dictionary = {}   # actor_id -> int
var _actor_last_ms: Dictionary = {}    # "actor_id:action" -> int

# Arena Kill-Streak state (pure presentation!)
var first_blood_claimed: bool = false
var kill_streaks: Dictionary = {}      # actor_id -> int
var last_announcer_id: StringName = &""
var _pending_lethal_batch: Array[CombatEvent] = []
var _flush_scheduled: bool = false

func _ready() -> void:
	for i in range(12):
		var vp := AudioStreamPlayer3D.new()
		vp.bus = _safe_bus_name(&"Voice", &"SFX")
		vp.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		vp.panning_strength = 0.56
		add_child(vp)
		_voice_pool.append(vp)

	for i in range(14):
		var wp := AudioStreamPlayer3D.new()
		wp.bus = &"SFX"
		wp.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		wp.panning_strength = 0.72
		add_child(wp)
		_weapon_pool.append(wp)

	_select_player = AudioStreamPlayer.new()
	_select_player.bus = _safe_bus_name(&"Voice", &"SFX")
	add_child(_select_player)

	_announcer_player = AudioStreamPlayer.new()
	_announcer_player.bus = _safe_bus_name(&"Announcer", &"SFX")
	add_child(_announcer_player)

func _safe_bus_name(preferred: StringName, fallback: StringName) -> StringName:
	if AudioServer.get_bus_index(preferred) >= 0:
		return preferred
	return fallback

func register_actor_skin(actor_id: int, skin_id: StringName, is_dummy: bool = false) -> void:
	var valid_sid: StringName = skin_id if skin_id in NinjaSkinDefinition.ALL_SKIN_IDS else NinjaSkinDefinition.SKIN_SHADOW_MOON
	_actor_skins[actor_id] = valid_sid
	_actor_is_dummy[actor_id] = is_dummy
	# Warm voice streams for active combatants cleanly on registration
	if not is_dummy:
		for act: StringName in [&"move", &"throw", &"charge", &"guard", &"parry", &"death"]:
			_get_voice_stream(valid_sid, act)

func clear_actor_registry() -> void:
	_actor_skins.clear()
	_actor_is_dummy.clear()
	_actor_player.clear()
	_actor_priority.clear()
	_actor_last_ms.clear()

func get_actor_skin(actor_id: int) -> StringName:
	if _actor_skins.has(actor_id):
		return _actor_skins[actor_id]
	return NinjaSkinDefinition.SKIN_SHADOW_MOON if actor_id == 1 else NinjaSkinDefinition.SKIN_AKAKIBA_ONI

func is_actor_dummy(actor_id: int) -> bool:
	return bool(_actor_is_dummy.get(actor_id, false))

func reset_kill_streaks() -> void:
	first_blood_claimed = false
	kill_streaks.clear()
	last_announcer_id = &""
	_pending_lethal_batch.clear()
	_flush_scheduled = false

func get_actor_streak(actor_id: int) -> int:
	return int(kill_streaks.get(actor_id, 0))

func play_actor_voice(
	actor_id: int,
	action: StringName,
	world_pos: Vector2,
	volume_db: float = 0.0,
	pitch_jitter: float = 0.03
) -> bool:
	if is_actor_dummy(actor_id):
		return false
	var sid: StringName = get_actor_skin(actor_id)
	var stream: AudioStream = _get_voice_stream(sid, action)
	if stream == null:
		return false

	var now: int = Time.get_ticks_msec()
	var cd_key: String = "%d:%s" % [actor_id, String(action)]
	var cd_ms: int = int(ACTION_COOLDOWN_MS.get(action, 300))
	var prev_ms: int = int(_actor_last_ms.get(cd_key, -100000))
	if cd_ms > 0 and now - prev_ms < cd_ms:
		return false

	var new_prio: int = int(ACTION_PRIORITY.get(action, 1))
	var cur_player: AudioStreamPlayer3D = _actor_player.get(actor_id, null)
	if cur_player != null and is_instance_valid(cur_player) and cur_player.playing:
		var cur_prio: int = int(_actor_priority.get(actor_id, 0))
		if new_prio < cur_prio:
			return false
		cur_player.stop()

	_actor_last_ms[cd_key] = now
	_actor_priority[actor_id] = new_prio

	if DisplayServer.get_name() == "headless":
		return true

	var player: AudioStreamPlayer3D = _acquire_voice_player(actor_id)
	if player == null:
		return false
	player.position = Vector3(world_pos.x, 1.2, world_pos.y)
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(1.0 + randf_range(-pitch_jitter, pitch_jitter), 0.85, 1.15)
	player.play()
	_actor_player[actor_id] = player
	return true

func play_select_voice(skin_id: StringName, volume_db: float = 0.5) -> bool:
	var valid_sid: StringName = skin_id if skin_id in NinjaSkinDefinition.ALL_SKIN_IDS else NinjaSkinDefinition.SKIN_SHADOW_MOON
	var stream: AudioStream = _get_voice_stream(valid_sid, &"select")
	if stream == null:
		return false
	if DisplayServer.get_name() == "headless":
		return true
	if _select_player == null:
		return false
	_select_player.stop()
	_select_player.stream = stream
	_select_player.volume_db = volume_db
	_select_player.pitch_scale = 1.0
	_select_player.play()
	return true

func play_announcer_preview(callout_id: StringName = &"first_blood", volume_db: float = 0.0) -> bool:
	var stream: AudioStream = _get_announcer_stream(callout_id)
	if stream == null:
		return false
	if DisplayServer.get_name() == "headless":
		return true
	if _announcer_player == null:
		return false
	_announcer_player.stop()
	_announcer_player.stream = stream
	_announcer_player.volume_db = volume_db
	_announcer_player.pitch_scale = 1.0
	_announcer_player.play()
	return true

func play_weapon_sfx(weapon_id: StringName, is_charged: bool, world_pos: Vector2, volume_db: float = -0.8) -> bool:
	var stream: AudioStream = _get_weapon_stream(weapon_id, is_charged)
	if stream == null:
		return false
	if DisplayServer.get_name() == "headless":
		return true
	for p: AudioStreamPlayer3D in _weapon_pool:
		if not p.playing:
			p.position = Vector3(world_pos.x, 1.0, world_pos.y)
			p.stream = stream
			p.volume_db = volume_db + (1.4 if is_charged else 0.0)
			p.pitch_scale = clampf(1.0 + randf_range(-0.035, 0.035), 0.75, 1.35)
			p.play()
			return true
	return false

## Enqueues a lethal CombatEvent and merges simultaneous same-tick kills cleanly before announcing.
func on_lethal_event(ev: CombatEvent) -> void:
	if ev == null or ev.outcome != CombatTypes.HitOutcome.LETHAL:
		return
	_pending_lethal_batch.append(ev)
	if not _flush_scheduled:
		_flush_scheduled = true
		call_deferred("flush_lethal_batch")

## Synchronously resolves queued lethal events into an Arena Announcer callout.
func flush_lethal_batch() -> StringName:
	_flush_scheduled = false
	if _pending_lethal_batch.is_empty():
		return &""
	var batch: Array[CombatEvent] = _pending_lethal_batch.duplicate()
	_pending_lethal_batch.clear()
	return process_lethal_batch(batch)

## Deterministic kill-streak evaluation for a single simulation tick's lethal events.
func process_lethal_batch(lethal_events: Array[CombatEvent]) -> StringName:
	if lethal_events.is_empty():
		return &""

	# Check for simultaneous mutual kill (two distinct victims killed on the exact same tick)
	var distinct_victims: Dictionary = {}
	for ev: CombatEvent in lethal_events:
		if ev != null and ev.outcome == CombatTypes.HitOutcome.LETHAL:
			distinct_victims[ev.target_id] = true

	var is_mutual_ko: bool = false
	if distinct_victims.size() >= 2:
		# Mutual kill if each victim also killed someone (e.g. 1v1 double KO)
		var killers_in_victims: int = 0
		for ev: CombatEvent in lethal_events:
			if ev.source_id != ev.target_id and distinct_victims.has(ev.source_id):
				killers_in_victims += 1
		if killers_in_victims >= 2:
			is_mutual_ko = true

	if is_mutual_ko:
		for vid: int in distinct_victims.keys():
			kill_streaks[vid] = 0
		if not first_blood_claimed:
			first_blood_claimed = true
		_trigger_announcer(&"double_ko")
		return &"double_ko"

	var chosen_callout: StringName = &""
	var best_rank: int = -1

	for ev: CombatEvent in lethal_events:
		if ev == null or ev.outcome != CombatTypes.HitOutcome.LETHAL:
			continue
		var killer_id: int = ev.source_id
		var victim_id: int = ev.target_id
		var victim_prev_streak: int = int(kill_streaks.get(victim_id, 0))
		kill_streaks[victim_id] = 0

		# Self-kill (e.g. own ricochet) resets own streak without rewarding killer streak
		if killer_id <= 0 or killer_id == victim_id:
			continue

		var new_streak: int = int(kill_streaks.get(killer_id, 0)) + 1
		kill_streaks[killer_id] = new_streak

		var callout: StringName = &""
		var rank: int = 0

		if new_streak >= 7:
			callout = &"godlike"
			rank = 70
		elif new_streak == 6:
			callout = &"unstoppable"
			rank = 60
		elif new_streak == 5:
			callout = &"penta_kill"
			rank = 50
		elif new_streak == 4:
			callout = &"quadra_kill"
			rank = 40
		elif new_streak == 3:
			callout = &"triple_kill"
			rank = 30
		elif new_streak == 2:
			callout = &"double_kill"
			rank = 20
		elif not first_blood_claimed:
			callout = &"first_blood"
			rank = 15
		elif victim_prev_streak >= 2:
			callout = &"shut_down"
			rank = 12

		if not first_blood_claimed:
			first_blood_claimed = true

		if callout != &"" and rank > best_rank:
			best_rank = rank
			chosen_callout = callout

	if chosen_callout != &"":
		_trigger_announcer(chosen_callout)
	return chosen_callout

func play_announcer_callout(callout_id: StringName, volume_db: float = 0.0) -> bool:
	if not ANNOUNCER_META.has(callout_id):
		return false
	_trigger_announcer(callout_id, volume_db)
	return true

func _trigger_announcer(callout_id: StringName, volume_db: float = 0.0) -> void:
	var meta: Dictionary = ANNOUNCER_META.get(callout_id, {})
	if meta.is_empty():
		return
	last_announcer_id = callout_id
	announcer_callout_triggered.emit(
		callout_id,
		String(meta["cn"]),
		String(meta["en"]),
		meta["color"]
	)
	if DisplayServer.get_name() == "headless":
		return
	var stream: AudioStream = _get_announcer_stream(callout_id)
	if stream != null and _announcer_player != null:
		_announcer_player.stop()
		_announcer_player.stream = stream
		_announcer_player.volume_db = volume_db
		_announcer_player.pitch_scale = 1.0
		_announcer_player.play()

func _acquire_voice_player(actor_id: int) -> AudioStreamPlayer3D:
	var prev: AudioStreamPlayer3D = _actor_player.get(actor_id, null)
	if prev != null and is_instance_valid(prev) and not prev.playing:
		return prev
	for p: AudioStreamPlayer3D in _voice_pool:
		if not p.playing:
			return p
	return _voice_pool[0] if not _voice_pool.is_empty() else null

func _get_voice_stream(skin_id: StringName, action: StringName) -> AudioStream:
	var key: String = "%s/%s" % [String(skin_id), String(action)]
	if _voice_cache.has(key):
		return _voice_cache[key]
	var path: String = "res://assets/audio/voices/%s/%s.wav" % [String(skin_id), String(action)]
	if ResourceLoader.exists(path):
		var st := load(path) as AudioStream
		_voice_cache[key] = st
		return st
	return null

func _get_weapon_stream(weapon_id: StringName, is_charged: bool) -> AudioStream:
	var prefix: String = "charge" if is_charged else "throw"
	var key: String = "%s_%s" % [prefix, String(weapon_id)]
	if _weapon_cache.has(key):
		return _weapon_cache[key]
	var path: String = "res://assets/audio/weapons/%s.wav" % key
	if ResourceLoader.exists(path):
		var st := load(path) as AudioStream
		_weapon_cache[key] = st
		return st
	return null

func _get_announcer_stream(callout_id: StringName) -> AudioStream:
	if _announcer_cache.has(callout_id):
		return _announcer_cache[callout_id]
	var meta: Dictionary = ANNOUNCER_META.get(callout_id, {})
	if meta.is_empty():
		return null
	var path: String = "res://assets/audio/announcer/%s.wav" % String(meta["file"])
	if ResourceLoader.exists(path):
		var st := load(path) as AudioStream
		_announcer_cache[callout_id] = st
		return st
	return null

## Static asset integrity helper used by automated tests (checks all 20 chars x 7 + 12 weapons x 2 + 9 announcer clips).
static func verify_voice_assets() -> Dictionary:
	var missing: Array[String] = []
	var found: int = 0
	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		for act: StringName in VOICE_ACTIONS:
			var p := "res://assets/audio/voices/%s/%s.wav" % [String(sid), String(act)]
			if ResourceLoader.exists(p):
				found += 1
			else:
				missing.append(p)
	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		for pref: String in ["throw", "charge"]:
			var pw := "res://assets/audio/weapons/%s_%s.wav" % [pref, String(wid)]
			if ResourceLoader.exists(pw):
				found += 1
			else:
				missing.append(pw)
	for cid: StringName in ANNOUNCER_IDS:
		var fn: String = String(ANNOUNCER_META[cid]["file"])
		var pa := "res://assets/audio/announcer/%s.wav" % fn
		if ResourceLoader.exists(pa):
			found += 1
		else:
			missing.append(pa)
	return {"found": found, "missing": missing}
