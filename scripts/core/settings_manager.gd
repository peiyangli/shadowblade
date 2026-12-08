class_name AppSettings
extends Node

## Persistent user settings manager (user://settings.cfg).
## Exposes static properties/methods so both Autoload runtime and standalone --script tests work seamlessly.

const SETTINGS_PATH: String = "user://settings.cfg"
const BOOT_OVERRIDE_PATH: String = "user://override.cfg"

static var master_volume: float = 0.85
static var sfx_volume: float = 0.90
static var ambience_volume: float = 0.65
static var voice_volume: float = 0.92
static var announcer_volume: float = 0.95
static var screen_shake_enabled: bool = true
static var fullscreen: bool = false
static var resolution: Vector2i = Vector2i(1920, 1080)
static var debug_overlay_enabled: bool = false
static var gamepad_aim_deadzone: float = 0.24
static var gamepad_rumble_enabled: bool = true
static var wheel_switch_enabled: bool = true
static var auto_switch_on_empty: bool = false
static var crosshair_color_id: StringName = &"white" # &"white" | &"vermilion" | &"jade" | &"gold"

static func get_crosshair_color() -> Color:
	match crosshair_color_id:
		&"vermilion":
			return Color(1.0, 0.34, 0.24, 1.0)
		&"jade":
			return Color(0.22, 0.96, 0.72, 1.0)
		&"gold":
			return Color(1.0, 0.86, 0.28, 1.0)
		_:
			return Color(0.96, 0.94, 0.90, 1.0)

# Persisted pre-battle attribute allocation ("忍道配点")
static var build_budget: int = 10
static var player_build_points: Dictionary = {}
static var ai_build_mode: StringName = &"synergy"
static var ai_manual_build_points: Dictionary = {}
static var arena_items_enabled: bool = true
static var player_skin_id: StringName = &"shadow_moon"
static var ai_skin_id: StringName = &"akakiba_oni"
static var selected_map_id: StringName = &"crescent_shrine"
static var selected_player_weapon: StringName = &"straight"
static var selected_ai_weapon: StringName = &"ricochet"
static var selected_player_weapons: Array[StringName] = [&"straight"]
static var selected_ai_weapons: Array[StringName] = [&"ricochet", &"curve"]
static var selected_player_gear: Array[StringName] = [LoadoutGear.GEAR_GUARD, LoadoutGear.GEAR_DASH, LoadoutGear.GEAR_CHARGE]
static var selected_ai_gear: Array[StringName] = [LoadoutGear.GEAR_GUARD, LoadoutGear.GEAR_DASH]
static var player_katana_bar_index: int = 0 # Unified hotbar index (0..selected_player_weapons.size()) for inherent Katana

const MAX_WEAPON_SLOTS: int = 4

static func get_clamped_katana_bar_index(ranged_count: int) -> int:
	return clampi(player_katana_bar_index, 0, maxi(0, ranged_count))

## Reorders the unified weapon hotbar (Katana + 1..4 Shurikens) by moving `from_bar` to `to_bar`.
## Returns { "weapons": Array[StringName], "katana_index": int, "changed": bool }.
static func reorder_hotbar(ranged_loadout: Array[StringName], katana_idx: int, from_bar: int, to_bar: int) -> Dictionary:
	var clean_r: Array[StringName] = sanitize_weapon_loadout(ranged_loadout)
	var k_idx: int = clampi(katana_idx, 0, clean_r.size())
	var bar: Array[StringName] = []
	for i in range(clean_r.size() + 1):
		if i == k_idx:
			bar.append(&"katana")
		if i < clean_r.size():
			bar.append(clean_r[i])
	if from_bar < 0 or from_bar >= bar.size() or to_bar < 0 or to_bar >= bar.size() or from_bar == to_bar:
		return {"weapons": clean_r, "katana_index": k_idx, "changed": false}
	var moved: StringName = bar[from_bar]
	bar.remove_at(from_bar)
	bar.insert(to_bar, moved)
	var new_k: int = bar.find(&"katana")
	var new_r: Array[StringName] = []
	for item: StringName in bar:
		if item != &"katana":
			new_r.append(item)
	return {"weapons": new_r, "katana_index": clampi(new_k, 0, new_r.size()), "changed": true}

static func sanitize_weapon_loadout(raw: Array, fallback_primary: StringName = &"straight") -> Array[StringName]:
	var out: Array[StringName] = []
	for item in raw:
		var wid := StringName(String(item))
		if wid in WeaponDefinition.ALL_RANGED_IDS and not (wid in out):
			out.append(wid)
			if out.size() >= MAX_WEAPON_SLOTS:
				break
	if out.is_empty():
		var fb: StringName = fallback_primary if fallback_primary in WeaponDefinition.ALL_RANGED_IDS else &"straight"
		out.append(fb)
	return out

# Combat experience rules & AI difficulty (persisted, strictly fair for both sides!)
static var ai_difficulty_id: StringName = &"chunin" # &"genin" / &"chunin" / &"jonin"
static var parry_rule_mode: StringName = &"standard" # &"strict" (150ms/9t) / &"standard" (220ms/13t) / &"relaxed" (300ms/18t)
static var melee_enabled: bool = true
static var kill_slowmo_enabled: bool = true

# Multi-actor battle mode, faction chroma & friendly-fire rules (persisted)
static var match_mode_preset: StringName = MatchModeConfig.MODE_DUEL_1V1
static var faction_tint_mode: StringName = FactionPalette.TINT_UNIFORM
static var friendly_fire_enabled: bool = false
static var fog_of_war_enabled: bool = true
static var fog_of_war_mode: StringName = &"standard" # &"standard" | &"deep_hunt" | &"blind_back" | &"off"
static var minimap_enabled: bool = true
static var fp_mouse_sensitivity: float = 0.0024
static var fp_fov: float = 78.0

# Custom Key/Mouse Bindings + Native Dual-Stick Gamepad Support (persisted in user://settings.cfg)
const KEYBIND_SCHEMA_VERSION: int = 2
const REBINDABLE_ACTIONS: Array[Dictionary] = [
	{"action": "move_up", "label": "向上移动", "type": "key", "code": KEY_W},
	{"action": "move_down", "label": "向下移动", "type": "key", "code": KEY_S},
	{"action": "move_left", "label": "向左移动", "type": "key", "code": KEY_A},
	{"action": "move_right", "label": "向右移动", "type": "key", "code": KEY_D},
	{"action": "melee", "label": "主攻击 (斩击 / 普镖)", "type": "mouse", "code": MOUSE_BUTTON_LEFT},
	{"action": "charge_throw", "label": "自动聚力 (居合 / 聚力镖)", "type": "mouse", "code": MOUSE_BUTTON_RIGHT},
	{"action": "dodge", "label": "身法突进 / 取消", "type": "key", "code": KEY_SPACE},
	{"action": "quick_swap", "label": "刀 / 镖一键快切", "type": "key", "code": KEY_Q},
	{"action": "weapon_slot_0", "label": "武器槽 1", "type": "key", "code": KEY_1},
	{"action": "weapon_slot_1", "label": "武器槽 2", "type": "key", "code": KEY_2},
	{"action": "weapon_slot_2", "label": "武器槽 3", "type": "key", "code": KEY_3},
	{"action": "weapon_slot_3", "label": "武器槽 4", "type": "key", "code": KEY_4},
	{"action": "weapon_slot_4", "label": "武器槽 5", "type": "key", "code": KEY_5},
	{"action": "interact", "label": "交互 / 对话 / 采集", "type": "key", "code": KEY_F},
]
static var key_bindings: Dictionary = {} # action_name: String -> {"type": "key"|"mouse", "code": int}

static func _ensure_default_key_bindings() -> void:
	for item: Dictionary in REBINDABLE_ACTIONS:
		var act: String = String(item["action"])
		if not key_bindings.has(act):
			key_bindings[act] = {"type": String(item["type"]), "code": int(item["code"])}

static func reset_key_bindings() -> void:
	key_bindings.clear()
	_ensure_default_key_bindings()
	apply_key_bindings()

static func set_key_binding(action: String, bind_type: String, code: int) -> void:
	_ensure_default_key_bindings()
	if not key_bindings.has(action):
		return
	var prev: Dictionary = key_bindings[action].duplicate()
	# Swap with any conflicting action so no two combat actions collide
	for other_act: String in key_bindings.keys():
		if other_act == action:
			continue
		var ob: Dictionary = key_bindings[other_act]
		if String(ob.get("type", "")) == bind_type and int(ob.get("code", 0)) == code:
			key_bindings[other_act] = prev
			break
	key_bindings[action] = {"type": bind_type, "code": code}
	apply_key_bindings()

static func get_binding_display_name(action: String) -> String:
	_ensure_default_key_bindings()
	var b: Dictionary = key_bindings.get(action, {})
	var btype: String = String(b.get("type", "key"))
	var code: int = int(b.get("code", 0))
	if btype == "mouse":
		match code:
			MOUSE_BUTTON_LEFT: return "鼠标左键"
			MOUSE_BUTTON_RIGHT: return "鼠标右键"
			MOUSE_BUTTON_MIDDLE: return "鼠标中键"
			MOUSE_BUTTON_XBUTTON1: return "鼠标侧键1"
			MOUSE_BUTTON_XBUTTON2: return "鼠标侧键2"
			_: return "鼠标键%d" % code
	match code:
		KEY_SPACE: return "空格"
		KEY_SHIFT: return "Shift"
		KEY_CTRL: return "Ctrl"
		KEY_ALT: return "Alt"
		KEY_TAB: return "Tab"
		_:
			var s: String = OS.get_keycode_string(code)
			return s if not s.is_empty() else "Key%d" % code

static func apply_key_bindings() -> void:
	_ensure_default_key_bindings()
	for item: Dictionary in REBINDABLE_ACTIONS:
		var act: String = String(item["action"])
		if not InputMap.has_action(act):
			InputMap.add_action(act, 0.2)
		InputMap.action_erase_events(act)
		var b: Dictionary = key_bindings[act]
		if String(b.get("type", "key")) == "mouse":
			var me := InputEventMouseButton.new()
			me.button_index = int(b["code"]) as MouseButton
			InputMap.action_add_event(act, me)
		else:
			var ke := InputEventKey.new()
			ke.physical_keycode = int(b["code"]) as Key
			InputMap.action_add_event(act, ke)
		# Attach native dual-stick gamepad bindings alongside PC keyboard/mouse
		_add_gamepad_events_for_action(act)
		# Also allow Left Shift as secondary Dash/Dodge key when default Space is bound
		if act == "dodge" and String(b.get("type", "key")) == "key" and int(b.get("code", 0)) == KEY_SPACE:
			var ke_sh := InputEventKey.new()
			ke_sh.physical_keycode = KEY_SHIFT
			InputMap.action_add_event(act, ke_sh)
	# Ensure legacy throw_weapon action exists in InputMap for compatibility
	if not InputMap.has_action("throw_weapon"):
		InputMap.add_action("throw_weapon", 0.2)
	# Also ensure pause supports Gamepad Start button
	if InputMap.has_action("pause"):
		var has_start: bool = false
		for ev: InputEvent in InputMap.action_get_events("pause"):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_START:
				has_start = true
				break
		if not has_start:
			var jb_s := InputEventJoypadButton.new()
			jb_s.button_index = JOY_BUTTON_START
			InputMap.action_add_event("pause", jb_s)

static func _add_gamepad_events_for_action(act: String) -> void:
	match act:
		"move_up":
			var m := InputEventJoypadMotion.new(); m.axis = JOY_AXIS_LEFT_Y; m.axis_value = -1.0
			InputMap.action_add_event(act, m)
		"move_down":
			var m := InputEventJoypadMotion.new(); m.axis = JOY_AXIS_LEFT_Y; m.axis_value = 1.0
			InputMap.action_add_event(act, m)
		"move_left":
			var m := InputEventJoypadMotion.new(); m.axis = JOY_AXIS_LEFT_X; m.axis_value = -1.0
			InputMap.action_add_event(act, m)
		"move_right":
			var m := InputEventJoypadMotion.new(); m.axis = JOY_AXIS_LEFT_X; m.axis_value = 1.0
			InputMap.action_add_event(act, m)
		"melee":
			for btn: JoyButton in [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_X]:
				var jb := InputEventJoypadButton.new(); jb.button_index = btn
				InputMap.action_add_event(act, jb)
		"dodge":
			for btn: JoyButton in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_A]:
				var jb := InputEventJoypadButton.new(); jb.button_index = btn
				InputMap.action_add_event(act, jb)
		"quick_swap":
			var jb := InputEventJoypadButton.new(); jb.button_index = JOY_BUTTON_B
			InputMap.action_add_event(act, jb)
		"charge_throw":
			var jb := InputEventJoypadButton.new(); jb.button_index = JOY_BUTTON_Y
			InputMap.action_add_event(act, jb)
			var jm := InputEventJoypadMotion.new(); jm.axis = JOY_AXIS_TRIGGER_LEFT; jm.axis_value = 1.0
			InputMap.action_add_event(act, jm)
			var jm_r := InputEventJoypadMotion.new(); jm_r.axis = JOY_AXIS_TRIGGER_RIGHT; jm_r.axis_value = 1.0
			InputMap.action_add_event(act, jm_r)
		"weapon_slot_0":
			var jb := InputEventJoypadButton.new(); jb.button_index = JOY_BUTTON_DPAD_UP
			InputMap.action_add_event(act, jb)
		"weapon_slot_1":
			var jb := InputEventJoypadButton.new(); jb.button_index = JOY_BUTTON_DPAD_RIGHT
			InputMap.action_add_event(act, jb)
		"weapon_slot_2":
			var jb := InputEventJoypadButton.new(); jb.button_index = JOY_BUTTON_DPAD_DOWN
			InputMap.action_add_event(act, jb)
		"weapon_slot_3":
			var jb := InputEventJoypadButton.new(); jb.button_index = JOY_BUTTON_DPAD_LEFT
			InputMap.action_add_event(act, jb)

static func get_fog_mode_label(mode: StringName = fog_of_war_mode) -> String:
	match mode:
		&"deep_hunt": return "深渊夜猎"
		&"blind_back": return "孤影盲背"
		&"off": return "关闭明视"
		_: return "标准迷雾"

static func is_first_person_fog_mode(mode: StringName = fog_of_war_mode) -> bool:
	return mode == &"blind_back"

static func cycle_fog_mode() -> void:
	match fog_of_war_mode:
		&"standard":
			fog_of_war_mode = &"deep_hunt"
			fog_of_war_enabled = true
		&"deep_hunt":
			fog_of_war_mode = &"blind_back"
			fog_of_war_enabled = true
		&"blind_back":
			fog_of_war_mode = &"off"
			fog_of_war_enabled = false
		_:
			fog_of_war_mode = &"standard"
			fog_of_war_enabled = true

static func get_parry_rule_ticks() -> int:
	match parry_rule_mode:
		&"strict": return 9
		&"standard": return 13
		_: return 18

static func get_parry_rule_label(mode: StringName = parry_rule_mode) -> String:
	match mode:
		&"strict": return "严苛 150ms"
		&"standard": return "标准 220ms"
		_: return "宽容 300ms"

static func get_ai_difficulty_label(diff_id: StringName = ai_difficulty_id) -> String:
	match diff_id:
		&"genin": return "下忍 · 稳健"
		&"jonin": return "上忍 · 压迫"
		_: return "中忍 · 均衡"

# Persisted Novice Story Quest progress & 20-character skin unlocks (all 12 shuriken weapons are freely unlocked!)
static var completed_quest_chapters: Array[StringName] = []
static var unlocked_skin_ids: Array[StringName] = [NinjaSkinDefinition.SKIN_SHADOW_MOON]
static var unlocked_weapon_ids: Array[StringName] = WeaponDefinition.ALL_RANGED_IDS.duplicate()
static var free_unlock_all_skins: bool = false
static var cli_unlock_all_weapons: bool = false
static var cli_unlock_all: bool = false
static var cli_launch_map_editor: bool = false

static func apply_cmdline_flags(override_args: PackedStringArray = PackedStringArray()) -> void:
	var all_args: Array[String] = []
	if not override_args.is_empty():
		for a: String in override_args:
			all_args.append(a)
	else:
		for a: String in OS.get_cmdline_user_args():
			all_args.append(a)
		for a: String in OS.get_cmdline_args():
			all_args.append(a)
	for raw: String in all_args:
		var arg: String = raw.strip_edges().to_lower()
		if arg == "--unlock-weapons":
			cli_unlock_all_weapons = true
		elif arg == "--unlock-all":
			cli_unlock_all = true
			cli_unlock_all_weapons = true
		elif arg == "editor" or arg == "--editor" or arg == "--map-editor":
			cli_launch_map_editor = true

static func is_skin_unlocked(skin_id: StringName, for_ai_opponent: bool = false) -> bool:
	if free_unlock_all_skins or cli_unlock_all:
		return true
	if skin_id == NinjaSkinDefinition.SKIN_SHADOW_MOON:
		return true
	if for_ai_opponent and skin_id == NinjaSkinDefinition.SKIN_AKAKIBA_ONI:
		return true
	return skin_id in unlocked_skin_ids

static func unlock_skin(skin_id: StringName) -> void:
	if skin_id in NinjaSkinDefinition.ALL_SKIN_IDS and not (skin_id in unlocked_skin_ids):
		unlocked_skin_ids.append(skin_id)

static func is_weapon_unlocked(weapon_id: StringName, _for_ai_opponent: bool = false) -> bool:
	return weapon_id in WeaponDefinition.ALL_RANGED_IDS

static func unlock_weapon(weapon_id: StringName) -> void:
	if weapon_id in WeaponDefinition.ALL_RANGED_IDS and not (weapon_id in unlocked_weapon_ids):
		unlocked_weapon_ids.append(weapon_id)

static func get_unlocked_weapon_count() -> int:
	return WeaponDefinition.ALL_RANGED_IDS.size()

static func mark_quest_chapter_completed(chapter_id: StringName) -> void:
	if chapter_id != &"" and not (chapter_id in completed_quest_chapters):
		completed_quest_chapters.append(chapter_id)

static func is_quest_chapter_completed(chapter_id: StringName) -> bool:
	return chapter_id in completed_quest_chapters

static func get_unlocked_skin_count() -> int:
	if free_unlock_all_skins or cli_unlock_all:
		return NinjaSkinDefinition.ALL_SKIN_IDS.size()
	var cnt: int = 0
	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		if sid == NinjaSkinDefinition.SKIN_SHADOW_MOON or sid in unlocked_skin_ids:
			cnt += 1
	return cnt

static func reset_quest_progress() -> void:
	completed_quest_chapters.clear()
	unlocked_skin_ids = [NinjaSkinDefinition.SKIN_SHADOW_MOON]
	unlocked_weapon_ids = WeaponDefinition.ALL_RANGED_IDS.duplicate()
	free_unlock_all_skins = false
	if not is_skin_unlocked(player_skin_id, false):
		player_skin_id = NinjaSkinDefinition.SKIN_SHADOW_MOON
	if not is_skin_unlocked(ai_skin_id, true):
		ai_skin_id = NinjaSkinDefinition.SKIN_AKAKIBA_ONI

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_cmdline_flags()
	var boot_already_matched: bool = sync_boot_display_override()
	apply_settings(not boot_already_matched)

static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 0.85)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.90)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience_volume", 0.65)), 0.0, 1.0)
	voice_volume = clampf(float(cfg.get_value("audio", "voice_volume", 0.92)), 0.0, 1.0)
	announcer_volume = clampf(float(cfg.get_value("audio", "announcer_volume", 0.95)), 0.0, 1.0)
	screen_shake_enabled = bool(cfg.get_value("gameplay", "screen_shake_enabled", true))
	fullscreen = bool(cfg.get_value("display", "fullscreen", false))
	var w: int = int(cfg.get_value("display", "width", 1920))
	var h: int = int(cfg.get_value("display", "height", 1080))
	if w >= 640 and h >= 360:
		resolution = Vector2i(w, h)
	var b_val: int = int(cfg.get_value("loadout", "build_budget", 10))
	if b_val in [0, 10, 18]:
		build_budget = b_val
	ai_build_mode = StringName(String(cfg.get_value("loadout", "ai_build_mode", "synergy")))
	arena_items_enabled = bool(cfg.get_value("loadout", "arena_items_enabled", true))
	var p_sk := StringName(String(cfg.get_value("loadout", "player_skin_id", "shadow_moon")))
	player_skin_id = p_sk if p_sk in NinjaSkinDefinition.ALL_SKIN_IDS else NinjaSkinDefinition.SKIN_SHADOW_MOON
	var a_sk := StringName(String(cfg.get_value("loadout", "ai_skin_id", "akakiba_oni")))
	ai_skin_id = a_sk if a_sk in NinjaSkinDefinition.ALL_SKIN_IDS else NinjaSkinDefinition.SKIN_AKAKIBA_ONI
	var m_id := StringName(String(cfg.get_value("loadout", "selected_map_id", "crescent_shrine")))
	selected_map_id = m_id if m_id in MapDefinition.ALL_MAP_IDS else MapDefinition.MAP_CRESCENT_SHRINE
	var pw_id := StringName(String(cfg.get_value("loadout", "selected_player_weapon", "straight")))
	selected_player_weapon = pw_id if pw_id in WeaponDefinition.ALL_RANGED_IDS else &"straight"
	var aw_id := StringName(String(cfg.get_value("loadout", "selected_ai_weapon", "ricochet")))
	selected_ai_weapon = aw_id if aw_id in WeaponDefinition.ALL_RANGED_IDS else &"ricochet"
	var raw_p_loadout: Variant = cfg.get_value("loadout", "selected_player_weapons", [])
	if cfg.has_section_key("loadout", "selected_player_gear"):
		var raw_p_gear: Variant = cfg.get_value("loadout", "selected_player_gear", [])
		var p_san: Dictionary = LoadoutGear.sanitize_combined(raw_p_gear as Array if raw_p_gear is Array else [], raw_p_loadout as Array if raw_p_loadout is Array else [selected_player_weapon], selected_player_weapon, false)
		selected_player_gear = p_san["gear"]
		selected_player_weapons = p_san["weapons"]
		selected_player_weapon = selected_player_weapons[0]
	else:
		# Novice balanced default on first run or migration from pre-gear saves: 3 core gear + 1 primary shuriken
		selected_player_gear = LoadoutGear.DEFAULT_BALANCED_GEAR.duplicate()
		selected_player_weapons = sanitize_weapon_loadout([selected_player_weapon], selected_player_weapon)
		selected_player_weapon = selected_player_weapons[0]
	player_katana_bar_index = clampi(int(cfg.get_value("loadout", "player_katana_bar_index", 0)), 0, selected_player_weapons.size())
	var raw_a_loadout: Variant = cfg.get_value("loadout", "selected_ai_weapons", [])
	if cfg.has_section_key("loadout", "selected_ai_gear"):
		var raw_a_gear: Variant = cfg.get_value("loadout", "selected_ai_gear", [])
		var a_san: Dictionary = LoadoutGear.sanitize_combined(raw_a_gear as Array if raw_a_gear is Array else [], raw_a_loadout as Array if raw_a_loadout is Array else [selected_ai_weapon], selected_ai_weapon, false)
		selected_ai_gear = a_san["gear"]
		selected_ai_weapons = a_san["weapons"]
		selected_ai_weapon = selected_ai_weapons[0]
	else:
		selected_ai_gear = [LoadoutGear.GEAR_GUARD, LoadoutGear.GEAR_DASH]
		selected_ai_weapons = sanitize_weapon_loadout([selected_ai_weapon, &"curve"], selected_ai_weapon)
		selected_ai_weapon = selected_ai_weapons[0]
	gamepad_aim_deadzone = clampf(float(cfg.get_value("gameplay", "gamepad_aim_deadzone", 0.24)), 0.10, 0.45)
	gamepad_rumble_enabled = bool(cfg.get_value("gameplay", "gamepad_rumble_enabled", true))
	wheel_switch_enabled = bool(cfg.get_value("gameplay", "wheel_switch_enabled", true))
	auto_switch_on_empty = bool(cfg.get_value("gameplay", "auto_switch_on_empty", false))
	var raw_ch_col := StringName(String(cfg.get_value("gameplay", "crosshair_color_id", "white")))
	crosshair_color_id = raw_ch_col if (raw_ch_col in [&"white", &"vermilion", &"jade", &"gold"]) else &"white"
	var ai_d := StringName(String(cfg.get_value("combat", "ai_difficulty_id", "chunin")))
	ai_difficulty_id = ai_d if ai_d in [&"genin", &"chunin", &"jonin"] else &"chunin"
	var p_mode := StringName(String(cfg.get_value("combat", "parry_rule_mode", "standard")))
	parry_rule_mode = p_mode if p_mode in [&"strict", &"standard", &"relaxed"] else &"standard"
	melee_enabled = bool(cfg.get_value("combat", "melee_enabled", true))
	kill_slowmo_enabled = bool(cfg.get_value("combat", "kill_slowmo_enabled", true))
	var m_pre := StringName(String(cfg.get_value("combat", "match_mode_preset", "duel_1v1")))
	match_mode_preset = m_pre if m_pre in MatchModeConfig.ALL_PRESET_IDS else MatchModeConfig.MODE_DUEL_1V1
	var t_mod := StringName(String(cfg.get_value("combat", "faction_tint_mode", "uniform")))
	faction_tint_mode = t_mod if t_mod in FactionPalette.ALL_TINT_MODES else FactionPalette.TINT_UNIFORM
	friendly_fire_enabled = bool(cfg.get_value("combat", "friendly_fire_enabled", false))
	var f_mod := StringName(String(cfg.get_value("combat", "fog_of_war_mode", "standard")))
	fog_of_war_mode = f_mod if f_mod in [&"standard", &"deep_hunt", &"blind_back", &"off"] else &"standard"
	fog_of_war_enabled = (fog_of_war_mode != &"off")
	fp_mouse_sensitivity = clampf(float(cfg.get_value("combat", "fp_mouse_sensitivity", 0.0024)), 0.0006, 0.008)
	fp_fov = clampf(float(cfg.get_value("combat", "fp_fov", 78.0)), 68.0, 105.0)
	minimap_enabled = bool(cfg.get_value("combat", "minimap_enabled", true))
	player_build_points.clear()
	ai_manual_build_points.clear()
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		var k := String(sid)
		if cfg.has_section_key("loadout_player", k):
			player_build_points[sid] = int(cfg.get_value("loadout_player", k, 0))
		if cfg.has_section_key("loadout_ai", k):
			ai_manual_build_points[sid] = int(cfg.get_value("loadout_ai", k, 0))
	# Quest progress & unlocked NPC skins
	free_unlock_all_skins = bool(cfg.get_value("quest", "free_unlock_all_skins", false))
	completed_quest_chapters.clear()
	var raw_ch: Variant = cfg.get_value("quest", "completed_chapters", [])
	if raw_ch is Array:
		for item in raw_ch:
			var cid := StringName(String(item))
			if cid != &"" and not (cid in completed_quest_chapters):
				completed_quest_chapters.append(cid)
	unlocked_skin_ids = [NinjaSkinDefinition.SKIN_SHADOW_MOON]
	var raw_sk: Variant = cfg.get_value("quest", "unlocked_skins", [])
	if raw_sk is Array:
		for item2 in raw_sk:
			var sid2 := StringName(String(item2))
			if sid2 in NinjaSkinDefinition.ALL_SKIN_IDS and not (sid2 in unlocked_skin_ids):
				unlocked_skin_ids.append(sid2)
	unlocked_weapon_ids = [&"straight"]
	var raw_wp: Variant = cfg.get_value("quest", "unlocked_weapons", [])
	if raw_wp is Array:
		for item3 in raw_wp:
			var wid3 := StringName(String(item3))
			if wid3 in WeaponDefinition.ALL_RANGED_IDS and not (wid3 in unlocked_weapon_ids):
				unlocked_weapon_ids.append(wid3)
	# Automatically grant weapons for any already-completed chapters (migrates pre-existing saves smoothly!)
	for done_cid: StringName in completed_quest_chapters:
		var ch_m: Dictionary = QuestCatalog.get_chapter(done_cid)
		for uw_v in ch_m.get("unlock_weapons", []):
			unlock_weapon(uw_v)
	if not is_skin_unlocked(player_skin_id, false):
		player_skin_id = NinjaSkinDefinition.SKIN_SHADOW_MOON
	if not is_skin_unlocked(ai_skin_id, true):
		ai_skin_id = NinjaSkinDefinition.SKIN_AKAKIBA_ONI
	# Custom key bindings (auto-migrate older v1 E/Q scheme to unified v2 LMB/RMB/Space/Q/1-5 scheme)
	key_bindings.clear()
	_ensure_default_key_bindings()
	var saved_kb_ver: int = int(cfg.get_value("key_bindings", "_schema_version", 1))
	if saved_kb_ver >= KEYBIND_SCHEMA_VERSION:
		for item_k: Dictionary in REBINDABLE_ACTIONS:
			var act_k: String = String(item_k["action"])
			if cfg.has_section_key("key_bindings", act_k + "_type") and cfg.has_section_key("key_bindings", act_k + "_code"):
				var bt: String = String(cfg.get_value("key_bindings", act_k + "_type", item_k["type"]))
				var bc: int = int(cfg.get_value("key_bindings", act_k + "_code", item_k["code"]))
				if (bt == "key" or bt == "mouse") and bc > 0:
					key_bindings[act_k] = {"type": bt, "code": bc}

static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "ambience_volume", ambience_volume)
	cfg.set_value("audio", "voice_volume", voice_volume)
	cfg.set_value("audio", "announcer_volume", announcer_volume)
	cfg.set_value("gameplay", "screen_shake_enabled", screen_shake_enabled)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "width", resolution.x)
	cfg.set_value("display", "height", resolution.y)
	cfg.set_value("loadout", "build_budget", build_budget)
	cfg.set_value("loadout", "ai_build_mode", String(ai_build_mode))
	cfg.set_value("loadout", "arena_items_enabled", arena_items_enabled)
	cfg.set_value("loadout", "player_skin_id", String(player_skin_id))
	cfg.set_value("loadout", "ai_skin_id", String(ai_skin_id))
	cfg.set_value("loadout", "selected_map_id", String(selected_map_id))
	cfg.set_value("loadout", "selected_player_weapon", String(selected_player_weapon))
	cfg.set_value("loadout", "selected_ai_weapon", String(selected_ai_weapon))
	var p_save_san: Dictionary = LoadoutGear.sanitize_combined(selected_player_gear, selected_player_weapons, selected_player_weapon, false)
	var pw_out: Array[String] = []
	for wid_p: StringName in p_save_san["weapons"]:
		pw_out.append(String(wid_p))
	cfg.set_value("loadout", "selected_player_weapons", pw_out)
	var pg_out: Array[String] = []
	for gid_p: StringName in p_save_san["gear"]:
		pg_out.append(String(gid_p))
	cfg.set_value("loadout", "selected_player_gear", pg_out)
	cfg.set_value("loadout", "player_katana_bar_index", clampi(player_katana_bar_index, 0, (p_save_san["weapons"] as Array).size()))
	var a_save_san: Dictionary = LoadoutGear.sanitize_combined(selected_ai_gear, selected_ai_weapons, selected_ai_weapon, false)
	var aw_out: Array[String] = []
	for wid_a: StringName in a_save_san["weapons"]:
		aw_out.append(String(wid_a))
	cfg.set_value("loadout", "selected_ai_weapons", aw_out)
	var ag_out: Array[String] = []
	for gid_a: StringName in a_save_san["gear"]:
		ag_out.append(String(gid_a))
	cfg.set_value("loadout", "selected_ai_gear", ag_out)
	cfg.set_value("gameplay", "gamepad_aim_deadzone", gamepad_aim_deadzone)
	cfg.set_value("gameplay", "gamepad_rumble_enabled", gamepad_rumble_enabled)
	cfg.set_value("gameplay", "wheel_switch_enabled", wheel_switch_enabled)
	cfg.set_value("gameplay", "auto_switch_on_empty", auto_switch_on_empty)
	cfg.set_value("gameplay", "crosshair_color_id", String(crosshair_color_id))
	cfg.set_value("combat", "ai_difficulty_id", String(ai_difficulty_id))
	cfg.set_value("combat", "parry_rule_mode", String(parry_rule_mode))
	cfg.set_value("combat", "melee_enabled", melee_enabled)
	cfg.set_value("combat", "kill_slowmo_enabled", kill_slowmo_enabled)
	cfg.set_value("combat", "match_mode_preset", String(match_mode_preset))
	cfg.set_value("combat", "faction_tint_mode", String(faction_tint_mode))
	cfg.set_value("combat", "friendly_fire_enabled", friendly_fire_enabled)
	cfg.set_value("combat", "fog_of_war_enabled", fog_of_war_enabled)
	cfg.set_value("combat", "fog_of_war_mode", String(fog_of_war_mode))
	cfg.set_value("combat", "fp_mouse_sensitivity", fp_mouse_sensitivity)
	cfg.set_value("combat", "fp_fov", fp_fov)
	cfg.set_value("combat", "minimap_enabled", minimap_enabled)
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		var k := String(sid)
		cfg.set_value("loadout_player", k, int(player_build_points.get(sid, 0)))
		cfg.set_value("loadout_ai", k, int(ai_manual_build_points.get(sid, 0)))
	cfg.set_value("quest", "free_unlock_all_skins", free_unlock_all_skins)
	var ch_out: Array[String] = []
	for cid: StringName in completed_quest_chapters:
		ch_out.append(String(cid))
	cfg.set_value("quest", "completed_chapters", ch_out)
	var sk_out: Array[String] = []
	for sid3: StringName in unlocked_skin_ids:
		sk_out.append(String(sid3))
	cfg.set_value("quest", "unlocked_skins", sk_out)
	var wp_out: Array[String] = []
	for wid4: StringName in unlocked_weapon_ids:
		wp_out.append(String(wid4))
	cfg.set_value("quest", "unlocked_weapons", wp_out)
	_ensure_default_key_bindings()
	cfg.set_value("key_bindings", "_schema_version", KEYBIND_SCHEMA_VERSION)
	for act_s: String in key_bindings.keys():
		var kb: Dictionary = key_bindings[act_s]
		cfg.set_value("key_bindings", act_s + "_type", String(kb.get("type", "key")))
		cfg.set_value("key_bindings", act_s + "_code", int(kb.get("code", 0)))
	cfg.save(SETTINGS_PATH)
	sync_boot_display_override()

## Writes display startup settings to user://override.cfg so Godot creates the OS window
## at the user's exact mode & size on launch without any small-to-big window jump.
## Returns true if user://override.cfg already existed and matched current display settings.
static func sync_boot_display_override() -> bool:
	var ov := ConfigFile.new()
	var loaded_ok: bool = (ov.load(BOOT_OVERRIDE_PATH) == OK)
	# Godot 4 ProjectSettings display/window/size/mode: 0 = Windowed, 3 = Fullscreen
	var target_mode: int = 3 if fullscreen else 0
	var cur_mode: int = int(ov.get_value("display", "window/size/mode", -1))
	var cur_w: int = int(ov.get_value("display", "window/size/window_width_override", -1))
	var cur_h: int = int(ov.get_value("display", "window/size/window_height_override", -1))
	if loaded_ok and cur_mode == target_mode and cur_w == resolution.x and cur_h == resolution.y:
		return true
	ov.set_value("display", "window/size/mode", target_mode)
	ov.set_value("display", "window/size/window_width_override", resolution.x)
	ov.set_value("display", "window/size/window_height_override", resolution.y)
	ov.save(BOOT_OVERRIDE_PATH)
	return false

static func apply_settings(apply_window: bool = true) -> void:
	_set_bus_volume(&"Master", master_volume)
	_set_bus_volume(&"SFX", sfx_volume)
	_set_bus_volume(&"Ambience", ambience_volume)
	_set_bus_volume(&"Voice", voice_volume)
	_set_bus_volume(&"Announcer", announcer_volume)
	apply_key_bindings()

	if apply_window and DisplayServer.get_name() != "headless":
		var cur_mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
		if fullscreen:
			if cur_mode != DisplayServer.WINDOW_MODE_FULLSCREEN and cur_mode != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			var mode_changed: bool = (cur_mode != DisplayServer.WINDOW_MODE_WINDOWED)
			if mode_changed:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var cur_size: Vector2i = DisplayServer.window_get_size()
			if mode_changed or cur_size != resolution:
				DisplayServer.window_set_size(resolution)
				var scr: int = DisplayServer.window_get_current_screen()
				var usable: Rect2i = DisplayServer.screen_get_usable_rect(scr)
				if usable.size.x > 0 and usable.size.y > 0:
					var centered: Vector2i = usable.position + (usable.size - resolution) / 2
					centered.x = maxi(usable.position.x, centered.x)
					centered.y = maxi(usable.position.y, centered.y)
					DisplayServer.window_set_position(centered)

static func _set_bus_volume(bus_name: StringName, linear_val: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	if linear_val <= 0.001:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear_val))
