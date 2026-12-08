class_name NinjaSkinDefinition
extends Resource

## Data-driven character & visual model definition for Shadow Blade (20 distinct characters).
## Strictly decouples character appearance, body silhouette, sculpted armor/headgear/back props,
## flowing physics strands, and future Novice-Quest NPC metadata from gameplay/combat rules.
## Gameplay collision radius (0.35m) & hitboxes remain 100% identical across all characters.

# --- Faction / Archetype Categories (4 Factions × 5 Characters = 20 Total) ---
const FACTION_ALL: StringName = &"all"
const FACTION_SHADOW: StringName = &"shadow"     # 影流 · 隐秘刺客
const FACTION_BUDO: StringName = &"budo"         # 武道 · 剑豪浪人
const FACTION_YOKAI: StringName = &"yokai"       # 鬼神 · 百鬼夜行
const FACTION_MYSTIC: StringName = &"mystic"     # 奇门 · 僧侣阴阳

# --- All 20 Character / Skin IDs ---
# 1. 影流 (Shadow Clan - 5)
const SKIN_SHADOW_MOON: StringName = &"shadow_moon"
const SKIN_KUNOICHI_SAKURA: StringName = &"kunoichi_sakura"
const SKIN_BAMBOO_VEIL: StringName = &"bamboo_veil"
const SKIN_PLAGUE_CROW: StringName = &"plague_crow"
const SKIN_BUTTERFLY_PHANTOM: StringName = &"butterfly_phantom"

# 2. 武道 (Way of the Blade - 5)
const SKIN_RONIN_KASA: StringName = &"ronin_kasa"
const SKIN_SHOGUN_KABUTO: StringName = &"shogun_kabuto"
const SKIN_BLIND_SWORDSAINT: StringName = &"blind_swordsaint"
const SKIN_WOLF_FANG: StringName = &"wolf_fang"
const SKIN_BAMBOO_BANDIT: StringName = &"bamboo_bandit"

# 3. 鬼神 (Hyakki Yagyo / Yokai - 5)
const SKIN_AKAKIBA_ONI: StringName = &"akakiba_oni"
const SKIN_SNOW_KITSUNE: StringName = &"snow_kitsune"
const SKIN_TENGU_KARASU: StringName = &"tengu_karasu"
const SKIN_RAIJIN_DRUMMER: StringName = &"raijin_drummer"
const SKIN_HANNYA_WITCH: StringName = &"hannya_witch"

# 4. 奇门 (Mystics & Ascetics - 5)
const SKIN_KOMUSO_FLUTE: StringName = &"komuso_flute"
const SKIN_ONMYOJI_EBOSHI: StringName = &"onmyoji_eboshi"
const SKIN_MONK_VAJRA: StringName = &"monk_vajra"
const SKIN_LOTUS_SHRINE: StringName = &"lotus_shrine"
const SKIN_YAKSHA_IRON: StringName = &"yaksha_iron"

const ALL_SKIN_IDS: Array[StringName] = [
	# 影流
	SKIN_SHADOW_MOON,
	SKIN_KUNOICHI_SAKURA,
	SKIN_BAMBOO_VEIL,
	SKIN_PLAGUE_CROW,
	SKIN_BUTTERFLY_PHANTOM,
	# 武道
	SKIN_RONIN_KASA,
	SKIN_SHOGUN_KABUTO,
	SKIN_BLIND_SWORDSAINT,
	SKIN_WOLF_FANG,
	SKIN_BAMBOO_BANDIT,
	# 鬼神
	SKIN_AKAKIBA_ONI,
	SKIN_SNOW_KITSUNE,
	SKIN_TENGU_KARASU,
	SKIN_RAIJIN_DRUMMER,
	SKIN_HANNYA_WITCH,
	# 奇门
	SKIN_KOMUSO_FLUTE,
	SKIN_ONMYOJI_EBOSHI,
	SKIN_MONK_VAJRA,
	SKIN_LOTUS_SHRINE,
	SKIN_YAKSHA_IRON,
]

static var _cache: Dictionary = {}

@export var skin_id: StringName = SKIN_SHADOW_MOON
@export var display_name: String = "无名·残月"
@export var title_tag: String = "影流残月"
@export var subtitle: String = "冷青残月前立 · 双叉流光忍带"
## &"shadow" | &"budo" | &"yokai" | &"mystic"
@export var faction_id: StringName = FACTION_SHADOW
@export var signature_weapon_id: StringName = &"straight"
@export var unlock_quest_id: StringName = &""
@export var unlock_hint: String = "初始可选 · 影流入门试炼"
@export var unlocked_by_default: bool = true

@export_group("Palette")
@export var cloth_dark_color: Color = Color(0.10, 0.13, 0.17, 1.0)
@export var haori_color: Color = Color(0.15, 0.29, 0.36, 1.0)
@export var accent_color: Color = Color(0.32, 0.78, 0.86, 1.0)
@export var armor_color: Color = Color(0.18, 0.22, 0.27, 1.0)
@export var trim_gold_color: Color = Color(0.86, 0.72, 0.40, 1.0)
@export var skin_tone_color: Color = Color(0.83, 0.72, 0.62, 1.0)
@export var hair_color: Color = Color(0.08, 0.09, 0.12, 1.0)
@export var scarf_color: Color = Color(0.28, 0.72, 0.82, 1.0)
@export var outline_color: Color = Color(0.025, 0.032, 0.048, 1.0)

@export_group("Body Proportions (Visual Only)")
## &"shinobi" | &"slender" | &"heavy" | &"tall_robed" | &"agile_hunch" | &"mystic"
@export var body_type: StringName = &"shinobi"
@export var height_scale: float = 1.0
@export var width_scale: float = 1.0

@export_group("Sculpted Silhouette Styles")
## 20 unique headgear styles (one per character!)
@export var headgear_style: StringName = &"crescent_cowl"
## &"shinobi_vest" | &"oyoroi_armor" | &"kimono_wrap" | &"monk_kesa" | &"onmyoji_kariginu" | &"straw_mino" | &"bandaged_ronin" | &"scale_haori"
@export var torso_style: StringName = &"shinobi_vest"
## &"shinobi_hakama" | &"wide_hakama" | &"tassets_kusazuri" | &"furisode_skirt" | &"tattered_hem" | &"monk_robe"
@export var lower_style: StringName = &"shinobi_hakama"
## &"layered_sode" | &"jagged_oni" | &"ronin_mantle" | &"feather_collar" | &"wide_sleeves" | &"asym_pauldron" | &"straw_mantle" | &"bead_shawl" | &"wing_mantle" | &"light_guards"
@export var shoulder_style: StringName = &"layered_sode"
## &"none" | &"raijin_drums" | &"wine_gourd" | &"oil_parasol" | &"war_banner" | &"tengu_wings" | &"spirit_orbs" | &"talisman_halo" | &"giant_beads" | &"scroll_pack" | &"lantern_staff" | &"twin_blades" | &"bamboo_basket" | &"iron_halo"
@export var back_prop_style: StringName = &"none"
## &"twin_ribbon" | &"wide_scarf" | &"tattered_cape" | &"spirit_tails" | &"long_hair" | &"talisman_ribbons" | &"swallowtail" | &"smoke_wisps"
@export var scarf_style: StringName = &"twin_ribbon"

@export_group("External Rig Override (Future .glb/.tscn Skins)")
## Optional custom rigged visual scene; if assigned, NinjaVisual mounts it in place of the procedural rig.
@export var custom_rig_scene: PackedScene = null

static func get_faction_label(p_faction_id: StringName) -> String:
	match p_faction_id:
		FACTION_SHADOW: return "影流"
		FACTION_BUDO: return "武道"
		FACTION_YOKAI: return "鬼神"
		FACTION_MYSTIC: return "奇门"
		_: return "全部"

static func get_skins_by_faction(p_faction_id: StringName) -> Array[StringName]:
	if p_faction_id == FACTION_ALL or p_faction_id == &"":
		return ALL_SKIN_IDS.duplicate()
	var out: Array[StringName] = []
	for sid: StringName in ALL_SKIN_IDS:
		var def := load_skin(sid)
		if def.faction_id == p_faction_id:
			out.append(sid)
	return out

static func load_skin(p_skin_id: StringName) -> NinjaSkinDefinition:
	var sid: StringName = p_skin_id if p_skin_id in ALL_SKIN_IDS else SKIN_SHADOW_MOON
	if _cache.has(sid):
		return _cache[sid]
	var path := "res://data/skins/%s.tres" % String(sid)
	if ResourceLoader.exists(path):
		var loaded := load(path) as NinjaSkinDefinition
		if loaded != null:
			_cache[sid] = loaded
			return loaded
	var created := create_default(sid)
	_cache[sid] = created
	return created

static func clear_cache() -> void:
	_cache.clear()

static func get_next_skin_id(current_id: StringName) -> StringName:
	var idx: int = ALL_SKIN_IDS.find(current_id)
	if idx < 0:
		return ALL_SKIN_IDS[0]
	return ALL_SKIN_IDS[(idx + 1) % ALL_SKIN_IDS.size()]

static func get_prev_skin_id(current_id: StringName) -> StringName:
	var idx: int = ALL_SKIN_IDS.find(current_id)
	if idx < 0:
		return ALL_SKIN_IDS[0]
	return ALL_SKIN_IDS[(idx - 1 + ALL_SKIN_IDS.size()) % ALL_SKIN_IDS.size()]

static func create_default(p_skin_id: StringName) -> NinjaSkinDefinition:
	var s := NinjaSkinDefinition.new()
	s.skin_id = p_skin_id
	s.unlocked_by_default = true
	match p_skin_id:
		# ==================== 1. 影流 (5) ====================
		SKIN_SHADOW_MOON:
			s.display_name = "无名·残月"
			s.title_tag = "影流残月"
			s.subtitle = "弯月金前立 · 幽青双流光忍带"
			s.faction_id = FACTION_SHADOW
			s.signature_weapon_id = &"straight"
			s.unlock_quest_id = &"quest_01_shadow_moon"
			s.unlock_hint = "初始角色 · 影流残月传人"
			s.cloth_dark_color = Color(0.09, 0.12, 0.16, 1.0)
			s.haori_color = Color(0.14, 0.27, 0.35, 1.0)
			s.accent_color = Color(0.32, 0.78, 0.86, 1.0)
			s.armor_color = Color(0.17, 0.21, 0.27, 1.0)
			s.trim_gold_color = Color(0.86, 0.72, 0.40, 1.0)
			s.hair_color = Color(0.07, 0.09, 0.12, 1.0)
			s.scarf_color = Color(0.28, 0.72, 0.82, 1.0)
			s.body_type = &"shinobi"; s.height_scale = 1.00; s.width_scale = 1.00
			s.headgear_style = &"crescent_cowl"
			s.torso_style = &"shinobi_vest"
			s.lower_style = &"shinobi_hakama"
			s.shoulder_style = &"layered_sode"
			s.back_prop_style = &"twin_blades"
			s.scarf_style = &"twin_ribbon"

		SKIN_KUNOICHI_SAKURA:
			s.display_name = "绯樱·双髻"
			s.title_tag = "花影女忍"
			s.subtitle = "金簪双髻油纸伞 · 绯樱振袖燕尾裳"
			s.faction_id = FACTION_SHADOW
			s.signature_weapon_id = &"boomerang"
			s.unlock_quest_id = &"quest_02_kunoichi_sakura"
			s.unlock_hint = "试炼NPC · 击败「绯樱」后解锁"
			s.cloth_dark_color = Color(0.16, 0.09, 0.14, 1.0)
			s.haori_color = Color(0.68, 0.24, 0.38, 1.0)
			s.accent_color = Color(0.95, 0.56, 0.70, 1.0)
			s.armor_color = Color(0.24, 0.14, 0.22, 1.0)
			s.trim_gold_color = Color(0.94, 0.78, 0.44, 1.0)
			s.skin_tone_color = Color(0.88, 0.78, 0.72, 1.0)
			s.hair_color = Color(0.11, 0.06, 0.10, 1.0)
			s.scarf_color = Color(0.90, 0.46, 0.62, 1.0)
			s.body_type = &"slender"; s.height_scale = 0.94; s.width_scale = 0.88
			s.headgear_style = &"kunoichi_sakura"
			s.torso_style = &"kimono_wrap"
			s.lower_style = &"furisode_skirt"
			s.shoulder_style = &"wide_sleeves"
			s.back_prop_style = &"oil_parasol"
			s.scarf_style = &"swallowtail"

		SKIN_BAMBOO_VEIL:
			s.display_name = "烟雨·垂纱"
			s.title_tag = "幽帘刺客"
			s.subtitle = "市女垂纱竹笠 · 孤灯烟青雨裳"
			s.faction_id = FACTION_SHADOW
			s.signature_weapon_id = &"smoke"
			s.unlock_quest_id = &"quest_03_bamboo_veil"
			s.unlock_hint = "试炼NPC · 雾中破阵击败「烟雨」"
			s.cloth_dark_color = Color(0.11, 0.15, 0.19, 1.0)
			s.haori_color = Color(0.24, 0.42, 0.46, 1.0)
			s.accent_color = Color(0.66, 0.88, 0.90, 1.0)
			s.armor_color = Color(0.18, 0.25, 0.30, 1.0)
			s.trim_gold_color = Color(0.82, 0.76, 0.58, 1.0)
			s.skin_tone_color = Color(0.86, 0.78, 0.74, 1.0)
			s.hair_color = Color(0.08, 0.10, 0.13, 1.0)
			s.scarf_color = Color(0.76, 0.90, 0.92, 1.0)
			s.body_type = &"slender"; s.height_scale = 0.98; s.width_scale = 0.90
			s.headgear_style = &"bamboo_veil"
			s.torso_style = &"kimono_wrap"
			s.lower_style = &"furisode_skirt"
			s.shoulder_style = &"ronin_mantle"
			s.back_prop_style = &"lantern_staff"
			s.scarf_style = &"talisman_ribbons"

		SKIN_PLAGUE_CROW:
			s.display_name = "鸦医·白喙"
			s.title_tag = "毒雾暗医"
			s.subtitle = "骨白长喙鸟面 · 翠毒药篓鸦羽披"
			s.faction_id = FACTION_SHADOW
			s.signature_weapon_id = &"split"
			s.unlock_quest_id = &"quest_04_plague_crow"
			s.unlock_hint = "试炼NPC · 击败毒雾暗医「鸦医」"
			s.cloth_dark_color = Color(0.08, 0.10, 0.09, 1.0)
			s.haori_color = Color(0.14, 0.22, 0.18, 1.0)
			s.accent_color = Color(0.30, 0.82, 0.56, 1.0)
			s.armor_color = Color(0.17, 0.19, 0.18, 1.0)
			s.trim_gold_color = Color(0.76, 0.68, 0.42, 1.0)
			s.hair_color = Color(0.06, 0.07, 0.07, 1.0)
			s.scarf_color = Color(0.24, 0.68, 0.46, 1.0)
			s.body_type = &"agile_hunch"; s.height_scale = 0.99; s.width_scale = 0.95
			s.headgear_style = &"plague_crow"
			s.torso_style = &"bandaged_ronin"
			s.lower_style = &"tattered_hem"
			s.shoulder_style = &"feather_collar"
			s.back_prop_style = &"bamboo_basket"
			s.scarf_style = &"smoke_wisps"

		SKIN_BUTTERFLY_PHANTOM:
			s.display_name = "幽蝶·幻影"
			s.title_tag = "幻梦蝶忍"
			s.subtitle = "银蝶半面羽翼肩 · 靛紫灵火双缎"
			s.faction_id = FACTION_SHADOW
			s.signature_weapon_id = &"pincer"
			s.unlock_quest_id = &"quest_05_butterfly_phantom"
			s.unlock_hint = "试炼NPC · 击败幻忍「幽蝶」"
			s.cloth_dark_color = Color(0.10, 0.09, 0.19, 1.0)
			s.haori_color = Color(0.24, 0.20, 0.48, 1.0)
			s.accent_color = Color(0.62, 0.56, 0.98, 1.0)
			s.armor_color = Color(0.18, 0.16, 0.34, 1.0)
			s.trim_gold_color = Color(0.84, 0.86, 0.94, 1.0)
			s.skin_tone_color = Color(0.87, 0.80, 0.78, 1.0)
			s.hair_color = Color(0.12, 0.10, 0.24, 1.0)
			s.scarf_color = Color(0.56, 0.50, 0.94, 1.0)
			s.body_type = &"mystic"; s.height_scale = 0.96; s.width_scale = 0.88
			s.headgear_style = &"butterfly_phantom"
			s.torso_style = &"onmyoji_kariginu"
			s.lower_style = &"furisode_skirt"
			s.shoulder_style = &"wing_mantle"
			s.back_prop_style = &"spirit_orbs"
			s.scarf_style = &"twin_ribbon"

		# ==================== 2. 武道 (5) ====================
		SKIN_RONIN_KASA:
			s.display_name = "孤笠·浪人"
			s.title_tag = "荒野浪客"
			s.subtitle = "竹编孤月大斗笠 · 蓑衣酒葫芦破风披"
			s.faction_id = FACTION_BUDO
			s.signature_weapon_id = &"curve"
			s.unlock_quest_id = &"quest_06_ronin_kasa"
			s.unlock_hint = "试炼NPC · 残月神社击败「孤笠」"
			s.cloth_dark_color = Color(0.11, 0.10, 0.10, 1.0)
			s.haori_color = Color(0.26, 0.22, 0.17, 1.0)
			s.accent_color = Color(0.90, 0.70, 0.34, 1.0)
			s.armor_color = Color(0.25, 0.21, 0.17, 1.0)
			s.trim_gold_color = Color(0.92, 0.76, 0.42, 1.0)
			s.hair_color = Color(0.10, 0.08, 0.07, 1.0)
			s.scarf_color = Color(0.84, 0.62, 0.28, 1.0)
			s.body_type = &"shinobi"; s.height_scale = 1.02; s.width_scale = 1.02
			s.headgear_style = &"ronin_kasa"
			s.torso_style = &"straw_mino"
			s.lower_style = &"tattered_hem"
			s.shoulder_style = &"straw_mantle"
			s.back_prop_style = &"wine_gourd"
			s.scarf_style = &"tattered_cape"

		SKIN_SHOGUN_KABUTO:
			s.display_name = "赤备·鹿角"
			s.title_tag = "战国大将"
			s.subtitle = "鎏金鹿角筋兜 · 赤漆大铠指物战旗"
			s.faction_id = FACTION_BUDO
			s.signature_weapon_id = &"heavy"
			s.unlock_quest_id = &"quest_07_shogun_kabuto"
			s.unlock_hint = "试炼NPC · 朔风裂谷击败「赤备」"
			s.cloth_dark_color = Color(0.14, 0.08, 0.08, 1.0)
			s.haori_color = Color(0.48, 0.12, 0.11, 1.0)
			s.accent_color = Color(0.92, 0.72, 0.30, 1.0)
			s.armor_color = Color(0.42, 0.11, 0.10, 1.0)
			s.trim_gold_color = Color(0.94, 0.78, 0.34, 1.0)
			s.hair_color = Color(0.08, 0.06, 0.06, 1.0)
			s.scarf_color = Color(0.76, 0.18, 0.14, 1.0)
			s.body_type = &"heavy"; s.height_scale = 1.07; s.width_scale = 1.15
			s.headgear_style = &"shogun_kabuto"
			s.torso_style = &"oyoroi_armor"
			s.lower_style = &"tassets_kusazuri"
			s.shoulder_style = &"layered_sode"
			s.back_prop_style = &"war_banner"
			s.scarf_style = &"wide_scarf"

		SKIN_BLIND_SWORDSAINT:
			s.display_name = "盲剑·白绫"
			s.title_tag = "心眼剑圣"
			s.subtitle = "素白蒙眼束发 · 单肩护甲双刀宽袴"
			s.faction_id = FACTION_BUDO
			s.signature_weapon_id = &"ricochet"
			s.unlock_quest_id = &"quest_08_blind_swordsaint"
			s.unlock_hint = "试炼NPC · 连续弹反击败「盲剑」"
			s.cloth_dark_color = Color(0.16, 0.18, 0.21, 1.0)
			s.haori_color = Color(0.78, 0.80, 0.82, 1.0)
			s.accent_color = Color(0.68, 0.82, 0.94, 1.0)
			s.armor_color = Color(0.28, 0.32, 0.38, 1.0)
			s.trim_gold_color = Color(0.84, 0.76, 0.54, 1.0)
			s.skin_tone_color = Color(0.82, 0.74, 0.66, 1.0)
			s.hair_color = Color(0.80, 0.82, 0.86, 1.0)
			s.scarf_color = Color(0.88, 0.90, 0.94, 1.0)
			s.body_type = &"tall_robed"; s.height_scale = 1.05; s.width_scale = 0.96
			s.headgear_style = &"blind_swordsaint"
			s.torso_style = &"kimono_wrap"
			s.lower_style = &"wide_hakama"
			s.shoulder_style = &"asym_pauldron"
			s.back_prop_style = &"twin_blades"
			s.scarf_style = &"long_hair"

		SKIN_WOLF_FANG:
			s.display_name = "苍狼·孤牙"
			s.title_tag = "北境猎忍"
			s.subtitle = "霜狼皮兜铁颚 · 绷带猎甲双卷轴背囊"
			s.faction_id = FACTION_BUDO
			s.signature_weapon_id = &"spread"
			s.unlock_quest_id = &"quest_09_wolf_fang"
			s.unlock_hint = "试炼NPC · 镜冰寒潭击败「苍狼」"
			s.cloth_dark_color = Color(0.13, 0.15, 0.18, 1.0)
			s.haori_color = Color(0.32, 0.37, 0.43, 1.0)
			s.accent_color = Color(0.56, 0.78, 0.92, 1.0)
			s.armor_color = Color(0.23, 0.26, 0.31, 1.0)
			s.trim_gold_color = Color(0.76, 0.78, 0.82, 1.0)
			s.hair_color = Color(0.42, 0.46, 0.52, 1.0)
			s.scarf_color = Color(0.46, 0.56, 0.66, 1.0)
			s.body_type = &"heavy"; s.height_scale = 1.04; s.width_scale = 1.10
			s.headgear_style = &"wolf_fang"
			s.torso_style = &"bandaged_ronin"
			s.lower_style = &"tattered_hem"
			s.shoulder_style = &"feather_collar"
			s.back_prop_style = &"scroll_pack"
			s.scarf_style = &"tattered_cape"

		SKIN_BAMBOO_BANDIT:
			s.display_name = "青竹·疾风"
			s.title_tag = "竹林游侠"
			s.subtitle = "素白钵卷冲天辫 · 翠鳞轻甲朱红葫芦"
			s.faction_id = FACTION_BUDO
			s.signature_weapon_id = &"wire"
			s.unlock_quest_id = &"quest_10_bamboo_bandit"
			s.unlock_hint = "试炼NPC · 无边断桥击败「青竹」"
			s.cloth_dark_color = Color(0.09, 0.14, 0.11, 1.0)
			s.haori_color = Color(0.18, 0.38, 0.25, 1.0)
			s.accent_color = Color(0.46, 0.86, 0.52, 1.0)
			s.armor_color = Color(0.20, 0.28, 0.22, 1.0)
			s.trim_gold_color = Color(0.86, 0.66, 0.34, 1.0)
			s.hair_color = Color(0.08, 0.10, 0.08, 1.0)
			s.scarf_color = Color(0.38, 0.78, 0.44, 1.0)
			s.body_type = &"agile_hunch"; s.height_scale = 0.98; s.width_scale = 0.98
			s.headgear_style = &"bamboo_bandit"
			s.torso_style = &"scale_haori"
			s.lower_style = &"shinobi_hakama"
			s.shoulder_style = &"asym_pauldron"
			s.back_prop_style = &"wine_gourd"
			s.scarf_style = &"twin_ribbon"

		# ==================== 3. 鬼神 (5) ====================
		SKIN_AKAKIBA_ONI:
			s.display_name = "赤牙·修罗"
			s.title_tag = "血月恶鬼"
			s.subtitle = "双曲朱砂鬼角 · 锯齿赤铁修罗甲"
			s.faction_id = FACTION_YOKAI
			s.signature_weapon_id = &"ricochet"
			s.unlock_quest_id = &"quest_11_akakiba_oni"
			s.unlock_hint = "默认宿敌 · 击败赤牙后可选"
			s.cloth_dark_color = Color(0.14, 0.08, 0.09, 1.0)
			s.haori_color = Color(0.38, 0.11, 0.11, 1.0)
			s.accent_color = Color(0.88, 0.25, 0.19, 1.0)
			s.armor_color = Color(0.20, 0.15, 0.16, 1.0)
			s.trim_gold_color = Color(0.92, 0.64, 0.30, 1.0)
			s.hair_color = Color(0.12, 0.05, 0.05, 1.0)
			s.scarf_color = Color(0.82, 0.22, 0.18, 1.0)
			s.body_type = &"heavy"; s.height_scale = 1.04; s.width_scale = 1.12
			s.headgear_style = &"oni_horns"
			s.torso_style = &"oyoroi_armor"
			s.lower_style = &"tassets_kusazuri"
			s.shoulder_style = &"jagged_oni"
			s.back_prop_style = &"iron_halo"
			s.scarf_style = &"wide_scarf"

		SKIN_SNOW_KITSUNE:
			s.display_name = "雪狐·幽冥"
			s.title_tag = "白面灵狐"
			s.subtitle = "朱纹白狐尖耳面 · 三尾妖火振袖裳"
			s.faction_id = FACTION_YOKAI
			s.signature_weapon_id = &"delay"
			s.unlock_quest_id = &"quest_12_snow_kitsune"
			s.unlock_hint = "试炼NPC · 鬼邸障子屋击败「雪狐」"
			s.cloth_dark_color = Color(0.14, 0.12, 0.20, 1.0)
			s.haori_color = Color(0.82, 0.83, 0.89, 1.0)
			s.accent_color = Color(0.74, 0.44, 0.94, 1.0)
			s.armor_color = Color(0.24, 0.20, 0.34, 1.0)
			s.trim_gold_color = Color(0.90, 0.26, 0.24, 1.0)
			s.hair_color = Color(0.90, 0.90, 0.95, 1.0)
			s.scarf_color = Color(0.86, 0.84, 0.94, 1.0)
			s.body_type = &"slender"; s.height_scale = 0.97; s.width_scale = 0.90
			s.headgear_style = &"kitsune_mask"
			s.torso_style = &"kimono_wrap"
			s.lower_style = &"furisode_skirt"
			s.shoulder_style = &"feather_collar"
			s.back_prop_style = &"spirit_orbs"
			s.scarf_style = &"spirit_tails"

		SKIN_TENGU_KARASU:
			s.display_name = "鸦天狗·墨羽"
			s.title_tag = "山林大天狗"
			s.subtitle = "赤面长鼻兜巾冠 · 漆黑天狗双羽翼"
			s.faction_id = FACTION_YOKAI
			s.signature_weapon_id = &"boomerang"
			s.unlock_quest_id = &"quest_13_tengu_karasu"
			s.unlock_hint = "试炼NPC · 朔风裂谷击败「鸦天狗」"
			s.cloth_dark_color = Color(0.07, 0.07, 0.09, 1.0)
			s.haori_color = Color(0.15, 0.13, 0.16, 1.0)
			s.accent_color = Color(0.88, 0.24, 0.20, 1.0)
			s.armor_color = Color(0.18, 0.16, 0.20, 1.0)
			s.trim_gold_color = Color(0.88, 0.68, 0.30, 1.0)
			s.hair_color = Color(0.05, 0.05, 0.07, 1.0)
			s.scarf_color = Color(0.14, 0.12, 0.16, 1.0)
			s.body_type = &"agile_hunch"; s.height_scale = 1.03; s.width_scale = 1.02
			s.headgear_style = &"tengu_karasu"
			s.torso_style = &"scale_haori"
			s.lower_style = &"wide_hakama"
			s.shoulder_style = &"wing_mantle"
			s.back_prop_style = &"tengu_wings"
			s.scarf_style = &"smoke_wisps"

		SKIN_RAIJIN_DRUMMER:
			s.display_name = "雷鸣·太鼓"
			s.title_tag = "鸣神雷鬼"
			s.subtitle = "银发金雷角 · 六连巴纹雷鼓背轮"
			s.faction_id = FACTION_YOKAI
			s.signature_weapon_id = &"spread"
			s.unlock_quest_id = &"quest_14_raijin_drummer"
			s.unlock_hint = "试炼NPC · 击败鸣神「雷鸣」"
			s.cloth_dark_color = Color(0.10, 0.13, 0.22, 1.0)
			s.haori_color = Color(0.17, 0.27, 0.52, 1.0)
			s.accent_color = Color(0.96, 0.80, 0.28, 1.0)
			s.armor_color = Color(0.18, 0.24, 0.40, 1.0)
			s.trim_gold_color = Color(0.96, 0.82, 0.34, 1.0)
			s.skin_tone_color = Color(0.76, 0.66, 0.60, 1.0)
			s.hair_color = Color(0.86, 0.90, 0.98, 1.0)
			s.scarf_color = Color(0.34, 0.68, 0.96, 1.0)
			s.body_type = &"heavy"; s.height_scale = 1.05; s.width_scale = 1.12
			s.headgear_style = &"raijin_drummer"
			s.torso_style = &"bandaged_ronin"
			s.lower_style = &"wide_hakama"
			s.shoulder_style = &"jagged_oni"
			s.back_prop_style = &"raijin_drums"
			s.scarf_style = &"twin_ribbon"

		SKIN_HANNYA_WITCH:
			s.display_name = "般若·鬼面"
			s.title_tag = "怨铃鬼姬"
			s.subtitle = "象牙双角般若面 · 深绯振袖幽火提灯"
			s.faction_id = FACTION_YOKAI
			s.signature_weapon_id = &"pincer"
			s.unlock_quest_id = &"quest_15_hannya_witch"
			s.unlock_hint = "试炼NPC · 鬼邸障子屋击败「般若」"
			s.cloth_dark_color = Color(0.12, 0.06, 0.08, 1.0)
			s.haori_color = Color(0.48, 0.11, 0.18, 1.0)
			s.accent_color = Color(0.92, 0.34, 0.38, 1.0)
			s.armor_color = Color(0.22, 0.10, 0.14, 1.0)
			s.trim_gold_color = Color(0.92, 0.78, 0.40, 1.0)
			s.hair_color = Color(0.06, 0.05, 0.07, 1.0)
			s.scarf_color = Color(0.09, 0.07, 0.10, 1.0)
			s.body_type = &"tall_robed"; s.height_scale = 1.02; s.width_scale = 0.93
			s.headgear_style = &"hannya_witch"
			s.torso_style = &"kimono_wrap"
			s.lower_style = &"furisode_skirt"
			s.shoulder_style = &"wide_sleeves"
			s.back_prop_style = &"lantern_staff"
			s.scarf_style = &"long_hair"

		# ==================== 4. 奇门 (5) ====================
		SKIN_KOMUSO_FLUTE:
			s.display_name = "虚无僧·竹笼"
			s.title_tag = "禅音尺八"
			s.subtitle = "编苇天盖竹笼帽 · 僧褐袈裟背竹篓"
			s.faction_id = FACTION_MYSTIC
			s.signature_weapon_id = &"smoke"
			s.unlock_quest_id = &"quest_16_komuso_flute"
			s.unlock_hint = "试炼NPC · 击败尺八行僧「虚无僧」"
			s.cloth_dark_color = Color(0.14, 0.12, 0.10, 1.0)
			s.haori_color = Color(0.32, 0.25, 0.18, 1.0)
			s.accent_color = Color(0.76, 0.64, 0.38, 1.0)
			s.armor_color = Color(0.22, 0.18, 0.14, 1.0)
			s.trim_gold_color = Color(0.84, 0.70, 0.36, 1.0)
			s.hair_color = Color(0.08, 0.07, 0.06, 1.0)
			s.scarf_color = Color(0.68, 0.56, 0.34, 1.0)
			s.body_type = &"tall_robed"; s.height_scale = 1.04; s.width_scale = 0.98
			s.headgear_style = &"komuso_flute"
			s.torso_style = &"monk_kesa"
			s.lower_style = &"monk_robe"
			s.shoulder_style = &"ronin_mantle"
			s.back_prop_style = &"bamboo_basket"
			s.scarf_style = &"talisman_ribbons"

		SKIN_ONMYOJI_EBOSHI:
			s.display_name = "晴明·乌帽"
			s.title_tag = "星辰阴阳师"
			s.subtitle = "高耸漆黑立乌帽 · 狩衣星袍悬符阵"
			s.faction_id = FACTION_MYSTIC
			s.signature_weapon_id = &"delay"
			s.unlock_quest_id = &"quest_17_onmyoji_eboshi"
			s.unlock_hint = "试炼NPC · 残月降符试炼击败「晴明」"
			s.cloth_dark_color = Color(0.12, 0.10, 0.20, 1.0)
			s.haori_color = Color(0.84, 0.85, 0.90, 1.0)
			s.accent_color = Color(0.46, 0.42, 0.88, 1.0)
			s.armor_color = Color(0.22, 0.18, 0.42, 1.0)
			s.trim_gold_color = Color(0.92, 0.78, 0.38, 1.0)
			s.skin_tone_color = Color(0.88, 0.80, 0.74, 1.0)
			s.hair_color = Color(0.08, 0.08, 0.12, 1.0)
			s.scarf_color = Color(0.88, 0.84, 0.64, 1.0)
			s.body_type = &"tall_robed"; s.height_scale = 1.05; s.width_scale = 0.95
			s.headgear_style = &"onmyoji_eboshi"
			s.torso_style = &"onmyoji_kariginu"
			s.lower_style = &"wide_hakama"
			s.shoulder_style = &"wide_sleeves"
			s.back_prop_style = &"talisman_halo"
			s.scarf_style = &"talisman_ribbons"

		SKIN_MONK_VAJRA:
			s.display_name = "金刚·苦行"
			s.title_tag = "罗汉武僧"
			s.subtitle = "金箍朱印光首 · 巨型念珠背环袈裟"
			s.faction_id = FACTION_MYSTIC
			s.signature_weapon_id = &"heavy"
			s.unlock_quest_id = &"quest_18_monk_vajra"
			s.unlock_hint = "试炼NPC · 破防试炼击败「金刚」"
			s.cloth_dark_color = Color(0.22, 0.12, 0.08, 1.0)
			s.haori_color = Color(0.76, 0.50, 0.16, 1.0)
			s.accent_color = Color(0.94, 0.68, 0.22, 1.0)
			s.armor_color = Color(0.36, 0.22, 0.12, 1.0)
			s.trim_gold_color = Color(0.94, 0.78, 0.32, 1.0)
			s.skin_tone_color = Color(0.74, 0.58, 0.46, 1.0)
			s.hair_color = Color(0.18, 0.14, 0.10, 1.0)
			s.scarf_color = Color(0.84, 0.34, 0.16, 1.0)
			s.body_type = &"heavy"; s.height_scale = 1.07; s.width_scale = 1.16
			s.headgear_style = &"monk_vajra"
			s.torso_style = &"monk_kesa"
			s.lower_style = &"monk_robe"
			s.shoulder_style = &"bead_shawl"
			s.back_prop_style = &"giant_beads"
			s.scarf_style = &"wide_scarf"

		SKIN_LOTUS_SHRINE:
			s.display_name = "白莲·巫女"
			s.title_tag = "残月神官"
			s.subtitle = "金莲冠饰黑长直 · 素白千早绯袴灵符"
			s.faction_id = FACTION_MYSTIC
			s.signature_weapon_id = &"curve"
			s.unlock_quest_id = &"quest_19_lotus_shrine"
			s.unlock_hint = "试炼NPC · 残月神社击败「白莲」"
			s.cloth_dark_color = Color(0.56, 0.12, 0.14, 1.0)
			s.haori_color = Color(0.90, 0.89, 0.86, 1.0)
			s.accent_color = Color(0.88, 0.22, 0.24, 1.0)
			s.armor_color = Color(0.68, 0.16, 0.18, 1.0)
			s.trim_gold_color = Color(0.94, 0.78, 0.36, 1.0)
			s.skin_tone_color = Color(0.89, 0.80, 0.74, 1.0)
			s.hair_color = Color(0.06, 0.06, 0.08, 1.0)
			s.scarf_color = Color(0.08, 0.07, 0.10, 1.0)
			s.body_type = &"slender"; s.height_scale = 0.96; s.width_scale = 0.89
			s.headgear_style = &"lotus_shrine"
			s.torso_style = &"kimono_wrap"
			s.lower_style = &"wide_hakama"
			s.shoulder_style = &"wide_sleeves"
			s.back_prop_style = &"talisman_halo"
			s.scarf_style = &"long_hair"

		SKIN_YAKSHA_IRON:
			s.display_name = "夜叉·铁枷"
			s.title_tag = "断刃囚鬼"
			s.subtitle = "铆钉铁笼断角面 · 锈铁鳞甲背悬残环"
			s.faction_id = FACTION_MYSTIC
			s.signature_weapon_id = &"split"
			s.unlock_quest_id = &"quest_20_yaksha_iron"
			s.unlock_hint = "最终试炼NPC · 击败「夜叉」"
			s.cloth_dark_color = Color(0.10, 0.12, 0.11, 1.0)
			s.haori_color = Color(0.20, 0.24, 0.22, 1.0)
			s.accent_color = Color(0.32, 0.84, 0.68, 1.0)
			s.armor_color = Color(0.26, 0.24, 0.22, 1.0)
			s.trim_gold_color = Color(0.74, 0.56, 0.34, 1.0)
			s.hair_color = Color(0.14, 0.16, 0.15, 1.0)
			s.scarf_color = Color(0.22, 0.64, 0.52, 1.0)
			s.body_type = &"heavy"; s.height_scale = 1.06; s.width_scale = 1.13
			s.headgear_style = &"yaksha_iron"
			s.torso_style = &"scale_haori"
			s.lower_style = &"tassets_kusazuri"
			s.shoulder_style = &"jagged_oni"
			s.back_prop_style = &"iron_halo"
			s.scarf_style = &"smoke_wisps"

		_:
			return create_default(SKIN_SHADOW_MOON)
	return s
