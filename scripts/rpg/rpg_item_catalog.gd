class_name RpgItemCatalog
extends RefCounted

## Built-in RPG item definitions and lookup helper for Shadow Blade Adventure mode.
## Custom per-map `map_def.rpg_items` entries override or extend these built-in items.
##
## Categories:
## - &"consumable" : Usable from backpack (e.g. Substitute Doll, Ammo Pouch, Gale Pill)
## - &"material"   : Gathered herbs, ores, crafting/quest turn-in materials
## - &"quest"      : Key items & clues (protected from accidental drop)
## - &"scroll"     : Secret technique scrolls that unlock shuriken styles or ninja gear

const CAT_CONSUMABLE: StringName = &"consumable"
const CAT_MATERIAL: StringName = &"material"
const CAT_QUEST: StringName = &"quest"
const CAT_SCROLL: StringName = &"scroll"

const EFFECT_NONE: StringName = &"none"
const EFFECT_ADD_SUBSTITUTE: StringName = &"add_substitute"
const EFFECT_REFILL_AMMO: StringName = &"refill_ammo"
const EFFECT_SPEED_BOOST: StringName = &"speed_boost"
const EFFECT_UNLOCK_WEAPON: StringName = &"unlock_weapon"
const EFFECT_UNLOCK_GEAR: StringName = &"unlock_gear"

static func get_builtin_items() -> Array[Dictionary]:
	return [
		{
			"id": &"herb_leaf",
			"name": "山间止血草",
			"category": CAT_MATERIAL,
			"desc": "生长于青岚山野的草药，常用于炼制忍药或交付村中委托。",
			"max_stack": 99,
			"use_effect": EFFECT_NONE,
			"effect_arg": &"",
			"color": Color(0.42, 0.88, 0.56, 1.0),
			"glyph": "草",
		},
		{
			"id": &"iron_ore",
			"name": "寒铁矿石",
			"category": CAT_MATERIAL,
			"desc": "质地坚冷的暗铁原矿，可锻造暗器苦无与机关零件。",
			"max_stack": 99,
			"use_effect": EFFECT_NONE,
			"effect_arg": &"",
			"color": Color(0.62, 0.74, 0.86, 1.0),
			"glyph": "矿",
		},
		{
			"id": &"substitute_doll",
			"name": "替身木偶",
			"category": CAT_CONSUMABLE,
			"desc": "使用后装备 1 枚替身木偶：遭遇致命一击时自动化烟脱身。",
			"max_stack": 9,
			"use_effect": EFFECT_ADD_SUBSTITUTE,
			"effect_arg": &"",
			"color": Color(0.96, 0.82, 0.40, 1.0),
			"glyph": "替",
		},
		{
			"id": &"ammo_pouch",
			"name": "忍具补给袋",
			"category": CAT_CONSUMABLE,
			"desc": "立即补满当前装配的所有飞镖槽弹药，适合深入险境时应急。",
			"max_stack": 10,
			"use_effect": EFFECT_REFILL_AMMO,
			"effect_arg": &"",
			"color": Color(0.88, 0.70, 0.36, 1.0),
			"glyph": "囊",
		},
		{
			"id": &"gale_pill",
			"name": "疾风丹",
			"category": CAT_CONSUMABLE,
			"desc": "服下后 8 秒内步履如风，冲刺与移动更为迅捷。",
			"max_stack": 10,
			"use_effect": EFFECT_SPEED_BOOST,
			"effect_arg": &"",
			"color": Color(0.46, 0.88, 0.94, 1.0),
			"glyph": "风",
		},
		{
			"id": &"shrine_key",
			"name": "神社古钥",
			"category": CAT_QUEST,
			"desc": "刻有残月纹样的古旧铜钥，可用于开启封印机关或神社秘室。",
			"max_stack": 5,
			"use_effect": EFFECT_NONE,
			"effect_arg": &"",
			"color": Color(0.98, 0.84, 0.36, 1.0),
			"glyph": "钥",
		},
		{
			"id": &"ancient_letter",
			"name": "密探手札",
			"category": CAT_QUEST,
			"desc": "山贼随身携带的残破密信，记载着林间暗道与首领行踪。",
			"max_stack": 5,
			"use_effect": EFFECT_NONE,
			"effect_arg": &"",
			"color": Color(0.90, 0.78, 0.54, 1.0),
			"glyph": "信",
		},
		{
			"id": &"scroll_straight",
			"name": "直线镖秘卷",
			"category": CAT_SCROLL,
			"desc": "研读后习得「直线镖」流派，可随时在整备栏装配出战。",
			"max_stack": 1,
			"use_effect": EFFECT_UNLOCK_WEAPON,
			"effect_arg": &"straight",
			"color": Color(0.96, 0.74, 0.32, 1.0),
			"glyph": "卷",
		},
		{
			"id": &"scroll_ricochet",
			"name": "折影镖秘卷",
			"category": CAT_SCROLL,
			"desc": "研读后习得「折影镖」流派，擅长借墙面多次折射暗杀。",
			"max_stack": 1,
			"use_effect": EFFECT_UNLOCK_WEAPON,
			"effect_arg": &"ricochet",
			"color": Color(0.56, 0.84, 0.98, 1.0),
			"glyph": "卷",
		},
		{
			"id": &"scroll_arc",
			"name": "弧月镖秘卷",
			"category": CAT_SCROLL,
			"desc": "研读后习得「弧月镖」流派，可绕过掩体弧线袭敌。",
			"max_stack": 1,
			"use_effect": EFFECT_UNLOCK_WEAPON,
			"effect_arg": &"curve",
			"color": Color(0.94, 0.56, 0.42, 1.0),
			"glyph": "卷",
		},
	]

static func get_category_label(cat: StringName) -> String:
	match cat:
		CAT_CONSUMABLE:
			return "消耗品"
		CAT_MATERIAL:
			return "采集材料"
		CAT_QUEST:
			return "任务物品"
		CAT_SCROLL:
			return "秘卷"
		_:
			return "杂物"

static func get_effect_label(eff: StringName) -> String:
	match eff:
		EFFECT_ADD_SUBSTITUTE:
			return "装备替身木偶 (+1)"
		EFFECT_REFILL_AMMO:
			return "补满全部飞镖弹药"
		EFFECT_SPEED_BOOST:
			return "8秒疾风加速"
		EFFECT_UNLOCK_WEAPON:
			return "研读习得飞镖"
		EFFECT_UNLOCK_GEAR:
			return "解锁忍装"
		_:
			return "无直接使用效果"

static func build_registry(custom_items: Array[Dictionary] = []) -> Dictionary:
	var reg: Dictionary = {}
	for raw: Dictionary in get_builtin_items():
		var iid: StringName = StringName(String(raw.get("id", "")))
		if iid != &"":
			reg[iid] = raw.duplicate(true)
	for craw: Dictionary in custom_items:
		var cid: StringName = StringName(String(craw.get("id", "")))
		if cid == &"":
			continue
		var entry: Dictionary = reg.get(cid, {}).duplicate(true)
		entry["id"] = cid
		entry["name"] = String(craw.get("name", entry.get("name", String(cid))))
		entry["category"] = StringName(String(craw.get("category", entry.get("category", CAT_MATERIAL))))
		entry["desc"] = String(craw.get("desc", entry.get("desc", "旅途中拾得的物品。")))
		entry["max_stack"] = maxi(1, int(craw.get("max_stack", entry.get("max_stack", 99))))
		entry["use_effect"] = StringName(String(craw.get("use_effect", entry.get("use_effect", EFFECT_NONE))))
		entry["effect_arg"] = StringName(String(craw.get("effect_arg", entry.get("effect_arg", &""))))
		if craw.has("color") and craw["color"] is Color:
			entry["color"] = craw["color"]
		elif not entry.has("color"):
			entry["color"] = _default_color_for_category(entry["category"])
		entry["glyph"] = String(craw.get("glyph", entry.get("glyph", _default_glyph_for_category(entry["category"]))))
		reg[cid] = entry
	return reg

static func resolve_item(item_id: StringName, custom_items: Array[Dictionary] = []) -> Dictionary:
	var reg: Dictionary = build_registry(custom_items)
	if reg.has(item_id):
		return (reg[item_id] as Dictionary).duplicate(true)
	return {
		"id": item_id,
		"name": String(item_id),
		"category": CAT_MATERIAL,
		"desc": "探索中获得的物品。",
		"max_stack": 99,
		"use_effect": EFFECT_NONE,
		"effect_arg": &"",
		"color": Color(0.80, 0.76, 0.66, 1.0),
		"glyph": "物",
	}

static func _default_color_for_category(cat: StringName) -> Color:
	match cat:
		CAT_CONSUMABLE:
			return Color(0.94, 0.78, 0.42, 1.0)
		CAT_QUEST:
			return Color(0.98, 0.84, 0.36, 1.0)
		CAT_SCROLL:
			return Color(0.56, 0.84, 0.98, 1.0)
		_:
			return Color(0.46, 0.88, 0.58, 1.0)

static func _default_glyph_for_category(cat: StringName) -> String:
	match cat:
		CAT_CONSUMABLE:
			return "药"
		CAT_QUEST:
			return "契"
		CAT_SCROLL:
			return "卷"
		_:
			return "材"
