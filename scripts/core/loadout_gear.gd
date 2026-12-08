class_name LoadoutGear
extends RefCounted

## Single source of truth for Shadow Blade's 3-Free-Slot Tactical Loadout System ("忍装行囊").
## Inherent (free, 0 slots): Katana 4-step melee + 1 Primary Shuriken (slot 0, E normal throw).
## Free Slots (MAX_FREE_SLOTS = 3): shared equally by Player & AI among:
##   - GEAR_GUARD  ("御镖护腕" / 格挡): Full melee parry/reflect + E throw-block
##   - GEAR_DASH   ("影步履"   / 突进): RMB dash + recovery cancel + combo dash-extend
##   - GEAR_CHARGE ("蓄势印"   / 蓄力): Q auto-charge art + wire grapple
##   - Extra Shurikens (1..3副镖): each additional distinct weapon beyond slot 0 costs 1 slot.

const MAX_FREE_SLOTS: int = 3

const GEAR_GUARD: StringName = &"guard_bracer"
const GEAR_DASH: StringName = &"dash_boots"
const GEAR_CHARGE: StringName = &"charge_seal"

const ALL_GEAR_IDS: Array[StringName] = [
	GEAR_GUARD,
	GEAR_DASH,
	GEAR_CHARGE,
]

## Novice balanced default: all 3 core combat tools equipped (with 1 primary shuriken = 3/3 slots).
const DEFAULT_BALANCED_GEAR: Array[StringName] = [
	GEAR_GUARD,
	GEAR_DASH,
	GEAR_CHARGE,
]

## Bare-blade emergency projectile deflect constants (when GEAR_GUARD is NOT equipped).
## Preserves melee-vs-melee clash, but projectile defense is narrow, active-frame only, never reflects.
const NO_BRACER_DEFLECT_ARC_DEG: float = 50.0
const NO_BRACER_DEFLECT_STAMINA_COST: float = 12.0

static func get_gear_meta(gear_id: StringName) -> Dictionary:
	match gear_id:
		GEAR_GUARD:
			return {
				"id": GEAR_GUARD,
				"name": "御镖护腕",
				"short": "格挡",
				"badge": "御",
				"slot_title": "护腕 · 御镖护腕",
				"category": "防御",
				"key_hint": "左键/E",
				"accent": Color(0.95, 0.78, 0.32, 1.0),
				"desc": "解锁全套挥刀斩反/劫镖与出镖磕镖（未装时仍可防近战，但仅能极窄窗险招打落飞镖且不可反弹）",
			}
		GEAR_DASH:
			return {
				"id": GEAR_DASH,
				"name": "影步履",
				"short": "突进",
				"badge": "履",
				"slot_title": "忍履 · 影步履",
				"category": "机动",
				"key_hint": "右键",
				"accent": Color(0.32, 0.85, 0.92, 1.0),
				"desc": "解锁右键影步突进、取消后摇与连斩突进续连（未装时无法突进）",
			}
		GEAR_CHARGE:
			return {
				"id": GEAR_CHARGE,
				"name": "蓄势印",
				"short": "蓄力",
				"badge": "蓄",
				"slot_title": "聚力 · 蓄势印",
				"category": "爆发",
				"key_hint": "Q",
				"accent": Color(0.95, 0.42, 0.30, 1.0),
				"desc": "解锁 Q 键自动聚力奥义与钢丝影索飞钩（未装时仅可 E 投掷普镖）",
			}
	return {
		"id": gear_id,
		"name": String(gear_id),
		"short": String(gear_id),
		"badge": "?",
		"slot_title": String(gear_id),
		"category": "",
		"key_hint": "",
		"accent": Color(0.75, 0.78, 0.82, 1.0),
		"desc": "",
	}

static func get_archetype_presets() -> Array[Dictionary]:
	return [
		{
			"id": &"balanced",
			"name": "新手均衡",
			"short": "均衡",
			"gear": [GEAR_GUARD, GEAR_DASH, GEAR_CHARGE],
			"extra_weapons": 0,
			"desc": "护腕+忍履+蓄势印+主镖，攻防机动最稳妥",
		},
		{
			"id": &"duel_assassin",
			"name": "双镖游击",
			"short": "游击",
			"gear": [GEAR_DASH, GEAR_CHARGE],
			"extra_weapons": 1,
			"desc": "忍履+蓄势印+双镖，高机动爆发（无护腕）",
		},
		{
			"id": &"iron_twin",
			"name": "铁壁双镖",
			"short": "铁壁",
			"gear": [GEAR_GUARD, GEAR_CHARGE],
			"extra_weapons": 1,
			"desc": "护腕+蓄势印+双镖，稳守弹反（无忍履）",
		},
		{
			"id": &"rush_twin",
			"name": "双镖速攻",
			"short": "速攻",
			"gear": [GEAR_GUARD, GEAR_DASH],
			"extra_weapons": 1,
			"desc": "护腕+忍履+双镖，高频切镖缠斗（无蓄力）",
		},
		{
			"id": &"triple_blade",
			"name": "三镖刺客",
			"short": "三镖",
			"gear": [GEAR_DASH],
			"extra_weapons": 2,
			"desc": "忍履+三镖，多弹道压制（无护腕无蓄力）",
		},
		{
			"id": &"quad_barrage",
			"name": "四镖狂徒",
			"short": "四镖",
			"gear": [],
			"extra_weapons": 3,
			"desc": "四式飞镖全弹匣倾泻（无护腕/忍履/蓄力）",
		},
	]

static func sanitize_gear_ids(raw: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for item in raw:
		var gid := StringName(String(item))
		if gid in ALL_GEAR_IDS and not (gid in out):
			out.append(gid)
			if out.size() >= MAX_FREE_SLOTS:
				break
	return out

static func count_used_slots(gear_ids: Array[StringName], weapon_loadout: Array[StringName]) -> int:
	var extra_w: int = maxi(0, weapon_loadout.size() - 1)
	return gear_ids.size() + extra_w

static func count_remaining_slots(gear_ids: Array[StringName], weapon_loadout: Array[StringName]) -> int:
	return maxi(0, MAX_FREE_SLOTS - count_used_slots(gear_ids, weapon_loadout))

## Enforces the unified 3-free-slot budget across gear_ids and extra weapons (slot 1..3).
## When prefer_weapons is true, keeps requested weapons and trims trailing gear_ids if over budget.
## When prefer_weapons is false, keeps requested gear_ids and trims trailing extra weapons if over budget.
static func sanitize_combined(
	raw_gear: Array,
	raw_weapons: Array,
	fallback_primary: StringName = &"straight",
	prefer_weapons: bool = false
) -> Dictionary:
	var gear: Array[StringName] = sanitize_gear_ids(raw_gear)
	var weapons: Array[StringName] = AppSettings.sanitize_weapon_loadout(raw_weapons, fallback_primary)
	var extra_w: int = maxi(0, weapons.size() - 1)
	if prefer_weapons:
		var max_gear: int = maxi(0, MAX_FREE_SLOTS - extra_w)
		while gear.size() > max_gear:
			gear.pop_back()
	else:
		var max_extra: int = maxi(0, MAX_FREE_SLOTS - gear.size())
		while weapons.size() > 1 + max_extra:
			weapons.pop_back()
	return {"gear": gear, "weapons": weapons}

static func format_compact_badges(gear_ids: Array[StringName], weapon_count: int) -> String:
	var parts: Array[String] = []
	for gid: StringName in ALL_GEAR_IDS:
		if gid in gear_ids:
			parts.append(String(get_gear_meta(gid)["badge"]))
	var g_txt: String = "·".join(parts) if not parts.is_empty() else "无装"
	return "%s | %d镖" % [g_txt, maxi(1, weapon_count)]

static func build_ai_gear_for_preset(preset_id: StringName, weapon_id: StringName, weapon_count: int = 2) -> Dictionary:
	var extra_want: int = clampi(weapon_count - 1, 0, MAX_FREE_SLOTS)
	var gear: Array[StringName] = []
	# Give each AI character a distinct, fair 3-slot archetype matching their weapon & persona
	var hash_v: int = absi(String(preset_id).hash()) % 4
	if extra_want == 0:
		gear.assign(DEFAULT_BALANCED_GEAR)
	elif extra_want == 1:
		# 2 weapons + 2 gear (3/3 slots)
		if weapon_id in [&"wire", &"smoke", &"curve", &"boomerang"]:
			if hash_v % 2 == 0:
				gear.assign([GEAR_DASH, GEAR_CHARGE])
			else:
				gear.assign([GEAR_GUARD, GEAR_DASH])
		elif weapon_id in [&"heavy", &"meteor", &"delay"]:
			if hash_v % 2 == 0:
				gear.assign([GEAR_GUARD, GEAR_CHARGE])
			else:
				gear.assign([GEAR_DASH, GEAR_CHARGE])
		else:
			match hash_v:
				0: gear.assign([GEAR_GUARD, GEAR_DASH])
				1: gear.assign([GEAR_DASH, GEAR_CHARGE])
				2: gear.assign([GEAR_GUARD, GEAR_CHARGE])
				_: gear.assign([GEAR_GUARD, GEAR_DASH])
	elif extra_want == 2:
		# 3 weapons + 1 gear (3/3 slots)
		if hash_v % 2 == 0:
			gear.assign([GEAR_DASH])
		else:
			gear.assign([GEAR_GUARD])
	return {"gear": gear, "extra_weapons": extra_want}
