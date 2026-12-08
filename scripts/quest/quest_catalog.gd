class_name QuestCatalog
extends RefCounted

## Data-driven catalog for Shadow Blade's Optional Novice Story Quest ("影流试炼"):
## - Volume 1: 「入门主线」(3 Chapters: Basics + Classic 3 Shurikens + Akakiba Finale)
## - Volume 2: 「百镖秘传」(4 Chapters: Remaining 8 Weapons + All 5 Signature Arenas + Co-op Trials)
## Maps all 20 characters cleanly (1 default starter + 19 quest-unlocked NPC skins) and embeds
## 6 cooperative 2v2 battles with Sakura & Ronin alongside the player.

const VOL_MAIN: StringName = &"main_story"
const VOL_SCROLLS: StringName = &"weapon_scrolls"

static var _chapters_cache: Array[Dictionary] = []

static func get_all_chapters() -> Array[Dictionary]:
	if _chapters_cache.is_empty():
		_chapters_cache = _build_chapters()
	return _chapters_cache

static func get_chapters_by_volume(vol_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ch: Dictionary in get_all_chapters():
		if ch.get("volume_id", &"") == vol_id:
			out.append(ch)
	return out

static func get_chapter(chapter_id: StringName) -> Dictionary:
	for ch: Dictionary in get_all_chapters():
		if ch.get("id", &"") == chapter_id:
			return ch
	return {}

static func get_next_chapter_id(chapter_id: StringName) -> StringName:
	var all: Array[Dictionary] = get_all_chapters()
	for i in range(all.size()):
		if all[i].get("id", &"") == chapter_id and i + 1 < all.size():
			return all[i + 1].get("id", &"")
	return &""

static func get_unlock_chapter_for_skin(skin_id: StringName) -> Dictionary:
	if skin_id == NinjaSkinDefinition.SKIN_SHADOW_MOON:
		return {}
	for ch: Dictionary in get_all_chapters():
		var list: Array = ch.get("unlock_skins", [])
		if skin_id in list:
			return ch
	return {}

static func get_unlock_chapter_for_weapon(weapon_id: StringName) -> Dictionary:
	if weapon_id == &"straight":
		return {}
	for ch: Dictionary in get_all_chapters():
		var list: Array = ch.get("unlock_weapons", [])
		if weapon_id in list:
			return ch
	return {}

static func is_chapter_unlocked(chapter_id: StringName) -> bool:
	var all: Array[Dictionary] = get_all_chapters()
	for i in range(all.size()):
		if all[i].get("id", &"") == chapter_id:
			if i == 0:
				return true
			var prev_id: StringName = all[i - 1].get("id", &"")
			return AppSettings.is_quest_chapter_completed(prev_id)
	return false

static func is_volume_unlocked(vol_id: StringName) -> bool:
	if vol_id == VOL_MAIN:
		return true
	var main_list: Array[Dictionary] = get_chapters_by_volume(VOL_MAIN)
	if main_list.is_empty():
		return true
	var last_main_id: StringName = main_list[main_list.size() - 1].get("id", &"")
	return AppSettings.is_quest_chapter_completed(last_main_id)

static func get_speaker_role_tag(skin_id: StringName) -> String:
	match skin_id:
		NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA: return "影流师姐 · 友军"
		NinjaSkinDefinition.SKIN_RONIN_KASA: return "代课教官 · 友军"
		NinjaSkinDefinition.SKIN_LOTUS_SHRINE: return "残月神社 · 委托人"
		NinjaSkinDefinition.SKIN_ONMYOJI_EBOSHI: return "奇门星官 · 导师"
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI: return "血月恶鬼 · 宿敌"
		NinjaSkinDefinition.SKIN_BLIND_SWORDSAINT: return "心眼剑圣 · 考官"
		NinjaSkinDefinition.SKIN_BAMBOO_BANDIT: return "断桥游侠 · 考官"
		NinjaSkinDefinition.SKIN_BAMBOO_VEIL: return "幽帘刺客 · 考官"
		NinjaSkinDefinition.SKIN_PLAGUE_CROW: return "毒雾暗医 · 考官"
		NinjaSkinDefinition.SKIN_SNOW_KITSUNE: return "白面灵狐 · 考官"
		NinjaSkinDefinition.SKIN_WOLF_FANG: return "北境猎忍 · 考官"
		NinjaSkinDefinition.SKIN_MONK_VAJRA: return "罗汉武僧 · 考官"
		NinjaSkinDefinition.SKIN_YAKSHA_IRON: return "断刃囚鬼 · 终极考官"
		_: return "江湖奇人"

## Distinctive per-character typewriter voice pitch for subtle wooden hyoshigi/chime feedback
static func get_speaker_voice_pitch(skin_id: StringName) -> float:
	match skin_id:
		NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA: return 1.38
		NinjaSkinDefinition.SKIN_LOTUS_SHRINE: return 1.30
		NinjaSkinDefinition.SKIN_SNOW_KITSUNE: return 1.34
		NinjaSkinDefinition.SKIN_BAMBOO_VEIL: return 1.24
		NinjaSkinDefinition.SKIN_RONIN_KASA: return 0.86
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI: return 0.72
		NinjaSkinDefinition.SKIN_YAKSHA_IRON: return 0.68
		NinjaSkinDefinition.SKIN_MONK_VAJRA: return 0.76
		NinjaSkinDefinition.SKIN_BLIND_SWORDSAINT: return 0.94
		NinjaSkinDefinition.SKIN_ONMYOJI_EBOSHI: return 1.05
		NinjaSkinDefinition.SKIN_BAMBOO_BANDIT: return 1.12
		NinjaSkinDefinition.SKIN_WOLF_FANG: return 0.88
		_: return 1.0

static func _build_chapters() -> Array[Dictionary]:
	return [
		# ======================================================================
		# VOLUME 1: 入门主线（基础操作 + 经典三镖 + 宿敌赤牙终战）
		# ======================================================================
		{
			"id": &"main_01_dojo_basics",
			"volume_id": VOL_MAIN,
			"order": 1,
			"badge": "主线 · 壹",
			"title": "竹庭启蒙 · 欠酒钱的代课教官",
			"subtitle": "影步突进 · 飞镖充能 · 挥刀斩反",
			"location_tag": "竹林深处 · 影流演武庭",
			"audio_mood": &"dojo",
			"map_id": MapDefinition.MAP_DOJO_COURTYARD,
			"featured_weapons": [&"straight"],
			"unlock_weapons": [],
			"lead_skin": NinjaSkinDefinition.SKIN_RONIN_KASA,
			"ally_skins": [NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, NinjaSkinDefinition.SKIN_RONIN_KASA],
			"unlock_skins": [
				NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA,
				NinjaSkinDefinition.SKIN_RONIN_KASA,
				NinjaSkinDefinition.SKIN_LOTUS_SHRINE,
			],
			"summary": "残月印玺遭赤牙劫走、百镖秘谱散落山下。白莲急召绯樱与欠下酒债的浪人孤笠，在竹庭连夜特训菜鸟无名。",
			"steps": [
				{
					"id": &"move_dodge",
					"title": "竹庭步法 · 影步闪身",
					"objective": "踏过庭院左右两处月华光环，并按空格施展一次影步突进",
					"keys_hint": "WASD 移动 · 空格 影步突进",
					"key_prompts": [
						{"key": "WASD", "label": "移步踏点", "action": &"move"},
						{"key": "空格", "label": "影步突进", "action": &"dodge"},
					],
					"audio_mood": &"dojo",
					"player_weapon": &"straight",
					"player_pos": Vector2(0.0, 6.6),
					"player_face": Vector2(0.0, -1.0),
					"waypoints": [Vector2(-4.2, 2.2), Vector2(4.2, 2.2)],
					"require_dodge": 1,
					"actors": [
						{"id": 20, "name": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "team": 1, "weapon": &"curve", "pos": Vector2(0.0, -4.6), "brain": &"idle_watch"},
						{"id": 21, "name": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "team": 1, "weapon": &"boomerang", "pos": Vector2(6.8, 5.4), "brain": &"idle_watch"},
						{"id": 22, "name": "白莲·巫女", "skin": NinjaSkinDefinition.SKIN_LOTUS_SHRINE, "team": 1, "weapon": &"curve", "pos": Vector2(-6.8, -5.4), "brain": &"idle_watch"},
					],
					"intro_lines": [
						{"speaker": "白莲·巫女", "skin": NinjaSkinDefinition.SKIN_LOTUS_SHRINE, "emote": &"point", "text": "糟糕了！赤牙那恶鬼夜闯正殿，抢走了「残月印玺」，连十一式秘传镖谱也撕散去了山下！"},
						{"speaker": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "emote": &"laugh", "text": "师弟别傻站着啦！影流决斗可没有挨刀硬扛的道理——擦到就是死！先让欠了三年酒钱的孤笠大叔教你保命步法！"},
						{"speaker": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "emote": &"bow", "text": "啧，教完记得把酒葫芦还我。先绕过庭中两处月纹，再按右键顺着移动方向拉出一记影步突进——身法靠的是实打实挪开身位，别拿脸去接镖。"},
					],
				},
				{
					"id": &"throw_and_pickup",
					"title": "两镖破三桩 · 充能瞬回",
					"objective": "以 2 枚直线镖起手击倒 3 具演武木人桩，体会飞镖自动充能与击杀瞬回",
					"keys_hint": "Q 切飞镖 · 左键发镖 · 飞镖后台自动充能，击杀/斩反立刻返还层数",
					"key_prompts": [
						{"key": "Q / 2", "label": "切换直线镖", "action": &"throw"},
						{"key": "左键", "label": "发射并充能续杀", "action": &"throw"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"dojo",
					"player_weapon": &"straight",
					"player_ammo": 2,
					"player_pos": Vector2(0.0, 6.4),
					"player_face": Vector2(0.0, -1.0),
					"require_pickup": 0,
					"require_kill_enemies": true,
					"actors": [
						{"id": 21, "name": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "team": 1, "weapon": &"boomerang", "pos": Vector2(-7.2, 5.8), "brain": &"idle_watch"},
						{"id": 101, "name": "演武木人", "team": 2, "weapon": &"straight", "pos": Vector2(-3.2, 1.0), "dummy": true, "brain": &"dummy_static"},
						{"id": 102, "name": "滑轨木人", "team": 2, "weapon": &"straight", "pos": Vector2(0.0, -2.0), "dummy": true, "brain": &"dummy_patrol", "patrol_a": Vector2(-3.0, -2.0), "patrol_b": Vector2(3.0, -2.0)},
						{"id": 103, "name": "演武木人", "team": 2, "weapon": &"straight", "pos": Vector2(3.2, 1.0), "dummy": true, "brain": &"dummy_static"},
					],
					"intro_lines": [
						{"speaker": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "emote": &"point", "text": "步法还算利索！按 Q 切出直线镖左键齐射——飞镖脱手后会自动充能回手，击杀或完美斩反更会瞬间返还层数，去放倒这三具木人吧！"},
					],
				},
				{
					"id": &"guard_and_parry",
					"title": "空手夺刃 · 金光弹反",
					"objective": "迎击孤笠飞镖：看准时机按左键挥刀，在出手瞬间完美斩反击翻孤笠",
					"keys_hint": "左键朝来镖挥刀 · 出手瞬间触发金白完美斩反",
					"key_prompts": [
						{"key": "左键挥刀", "label": "出手完美斩反", "action": &"parry"},
					],
					"seamless_from_prev": true,
					"parry_assist_ring": true,
					"audio_mood": &"skirmish",
					"player_weapon": &"straight",
					"player_ammo": 0,
					"player_pos": Vector2(0.0, 5.4),
					"player_face": Vector2(0.0, -1.0),
					"require_parry": 1,
					"require_kill_enemies": true,
					"actors": [
						{"id": 2, "name": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "team": 2, "weapon": &"straight", "pos": Vector2(0.0, -3.4), "brain": &"instructor_shoot", "fire_interval_ticks": 115},
					],
					"intro_lines": [
						{"speaker": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "emote": &"ready", "text": "空手了？好得很。真正的忍者没镖也能杀人——看好我的起手，按下左键挥刀迎锋，在刀光绽开那一瞬把镖给我原路劈回来！"},
					],
					"outro_lines": [
						{"speaker": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "emote": &"laugh", "text": "哎哟喂！差点把老夫酒葫芦劈成两半……有两下子！白莲丫头，我的酒债两清，下山我陪这小子一起去神社讨印玺！"},
					],
				},
			],
		},
		{
			"id": &"main_02_three_blades",
			"volume_id": VOL_MAIN,
			"order": 2,
			"badge": "主线 · 贰",
			"title": "残月三式 · 蓄力借石与并肩破阵",
			"subtitle": "蓄力骗防 · 弧月绕屏 · 折影借石 · 孤笠 2v2 协同",
			"location_tag": "残月神社 · 枫庭古院",
			"audio_mood": &"skirmish",
			"map_id": MapDefinition.MAP_CRESCENT_SHRINE,
			"featured_weapons": [&"straight", &"curve", &"ricochet"],
			"unlock_weapons": [&"curve", &"ricochet"],
			"lead_skin": NinjaSkinDefinition.SKIN_BLIND_SWORDSAINT,
			"ally_skins": [NinjaSkinDefinition.SKIN_RONIN_KASA],
			"unlock_skins": [
				NinjaSkinDefinition.SKIN_BLIND_SWORDSAINT,
				NinjaSkinDefinition.SKIN_BUTTERFLY_PHANTOM,
			],
			"summary": "孤笠随你踏入残月神社，拆解蓄力骗防、弧月绕屏与折影借石三式要诀，并肩迎战守阵的盲剑与幽蝶。",
			"steps": [
				{
					"id": &"charge_and_cancel",
					"title": "蓄势藏锋 · 虚实骗防",
					"objective": "切至飞镖按右键自动聚力并在中途取消 1 次，再以满蓄【疾风贯针】击碎远距双桩",
					"keys_hint": "点按右键自动聚力 · 聚力中按空格突进 / 左键 / 再按右键瞬时取消",
					"key_prompts": [
						{"key": "Q 键聚力", "label": "蓄势疾风贯针", "action": &"charge"},
						{"key": "空格/再按右键", "label": "取消骗防", "action": &"cancel"},
					],
					"audio_mood": &"dojo",
					"player_weapon": &"straight",
					"player_pos": Vector2(0.0, 8.6),
					"player_face": Vector2(0.0, -1.0),
					"require_charge_cancel": 1,
					"require_charged_throw": 1,
					"require_kill_enemies": true,
					"actors": [
						{"id": 21, "name": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "team": 1, "weapon": &"boomerang", "pos": Vector2(-7.8, 7.6), "brain": &"idle_watch"},
						{"id": 101, "name": "举盾木人", "team": 2, "weapon": &"straight", "pos": Vector2(-5.2, -7.2), "dummy": true, "brain": &"dummy_static"},
						{"id": 102, "name": "远距木人", "team": 2, "weapon": &"straight", "pos": Vector2(5.2, -7.2), "dummy": true, "brain": &"dummy_static"},
					],
					"intro_lines": [
						{"speaker": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "emote": &"point", "text": "真打起来高手最会挥刀劈镖！先按 Q 自动聚力逼对面提前出刀，中途再按 Q、E 或右键突进取消骗出破绽，再放满蓄杀招一针穿心！"},
					],
				},
				{
					"id": &"curve_and_ricochet",
					"title": "弧月绕屏 · 暗度陈仓",
					"objective": "利用弧月镖每发自动交替的左右绕向，绕过石屏与月石柱击倒靶桩",
					"keys_hint": "左键交替左右绕弧 · 右键聚力【满月钩杀】极限深弯",
					"key_prompts": [
						{"key": "E 键", "label": "交替左右绕弧", "action": &"throw"},
						{"key": "Q 键", "label": "满月深弯", "action": &"charge"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"dojo",
					"player_weapon": &"curve",
					"player_pos": Vector2(0.0, 8.4),
					"player_face": Vector2(0.0, -1.0),
					"require_kill_enemies": true,
					"actors": [
						{"id": 20, "name": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "team": 1, "weapon": &"curve", "pos": Vector2(7.6, 7.6), "brain": &"idle_watch"},
						{"id": 101, "name": "屏后木人", "team": 2, "weapon": &"straight", "pos": Vector2(0.0, 2.2), "dummy": true, "brain": &"dummy_static"},
						{"id": 102, "name": "柱后木人", "team": 2, "weapon": &"straight", "pos": Vector2(5.2, -5.6), "dummy": true, "brain": &"dummy_static"},
					],
					"intro_lines": [
						{"speaker": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "emote": &"point", "text": "正路被大石屏堵死了？直来直去可不是影流的路数——换弧月镖，它每发会自动左右交替绕行，看准地面的流光弧影直接兜去他身后！"},
					],
				},
				{
					"id": &"coop_shrine_skirmish",
					"title": "并肩破阵 · 双影战盲剑幽蝶",
					"objective": "手持折影镖，与孤笠 2v2 合击守关的盲剑·白绫与幽蝶·幻影",
					"keys_hint": "浅金月石柱可折射折影镖 · 友军无误伤，大胆夹击",
					"key_prompts": [
						{"key": "借柱折射", "label": "击打浅金月石柱", "action": &"throw"},
						{"key": "2v2 协同", "label": "孤笠侧翼掩护", "action": &"coop"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"skirmish",
					"player_weapon": &"ricochet",
					"player_pos": Vector2(-3.4, 8.6),
					"player_face": Vector2(0.0, -1.0),
					"require_kill_enemies": true,
					"actors": [
						{"id": 10, "name": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "team": 1, "weapon": &"curve", "pos": Vector2(3.6, 8.6), "brain": &"ally_coop"},
						{"id": 2, "name": "盲剑·白绫", "skin": NinjaSkinDefinition.SKIN_BLIND_SWORDSAINT, "team": 2, "weapon": &"ricochet", "pos": Vector2(-3.8, -8.4), "brain": &"enemy_skirmish", "reaction_mult": 1.35},
						{"id": 3, "name": "幽蝶·幻影", "skin": NinjaSkinDefinition.SKIN_BUTTERFLY_PHANTOM, "team": 2, "weapon": &"curve", "pos": Vector2(3.8, -8.4), "brain": &"enemy_skirmish", "reaction_mult": 1.45},
					],
					"intro_lines": [
						{"speaker": "盲剑·白绫", "skin": NinjaSkinDefinition.SKIN_BLIND_SWORDSAINT, "emote": &"ready", "text": "听闻影流新辈欲闯神社？连月石折射之角都听不真切，便莫要再往前一步了。"},
						{"speaker": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "emote": &"laugh", "text": "哈，二打二才够味！小鬼你借月石柱打死角，老夫在右路甩弧月帮你拉扯——拔刀！"},
					],
					"outro_lines": [
						{"speaker": "盲剑·白绫", "skin": NinjaSkinDefinition.SKIN_BLIND_SWORDSAINT, "emote": &"bow", "text": "好凌厉的折角回声……三式秘印交予你了。赤牙就在主殿阶前候着，万不可轻敌。"},
					],
				},
			],
		},
		{
			"id": &"main_03_akakiba_finale",
			"volume_id": VOL_MAIN,
			"order": 3,
			"badge": "主线 · 终",
			"title": "残月终试 · 双影扫先锋与月下决赤牙",
			"subtitle": "抢夺灵符 · 绯樱 2v2 扫先锋 · 自选忍具 BO3 决战赤牙",
			"location_tag": "残月神社 · 血月正殿",
			"audio_mood": &"boss",
			"map_id": MapDefinition.MAP_CRESCENT_SHRINE,
			"featured_weapons": [&"straight", &"curve", &"ricochet"],
			"unlock_weapons": [],
			"lead_skin": NinjaSkinDefinition.SKIN_AKAKIBA_ONI,
			"ally_skins": [NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA],
			"unlock_skins": [
				NinjaSkinDefinition.SKIN_AKAKIBA_ONI,
				NinjaSkinDefinition.SKIN_ONMYOJI_EBOSHI,
				NinjaSkinDefinition.SKIN_TENGU_KARASU,
				NinjaSkinDefinition.SKIN_RAIJIN_DRUMMER,
			],
			"summary": "晴明降下残月灵符助阵，绯樱与你扫清赤牙双先锋，最终在满月之下与宿敌赤牙堂堂正正生死一决！",
			"steps": [
				{
					"id": &"relic_lesson",
					"title": "星官降符 · 抢夺满蓄灵印",
					"objective": "拾取祭坛上的【满蓄印】，借灵符威能点按瞬发蓄力技击倒目标",
					"keys_hint": "踏入中央光阵拾取灵符 · 切飞镖点按右键零前摇瞬发满蓄杀招",
					"key_prompts": [
						{"key": "拾取灵符", "label": "抢占中央满蓄印", "action": &"item"},
						{"key": "Q 键", "label": "瞬发疾风贯针", "action": &"charge"},
					],
					"audio_mood": &"dojo",
					"player_weapon": &"straight",
					"player_pos": Vector2(0.0, 8.2),
					"player_face": Vector2(0.0, -1.0),
					"items_enabled": true,
					"force_spawn_relic": ArenaItemConfig.ITEM_OVERCHARGE,
					"require_item_pickup": 1,
					"require_kill_enemies": true,
					"actors": [
						{"id": 23, "name": "晴明·乌帽", "skin": NinjaSkinDefinition.SKIN_ONMYOJI_EBOSHI, "team": 1, "weapon": &"delay", "pos": Vector2(0.0, -8.4), "brain": &"idle_watch"},
						{"id": 101, "name": "法阵木人", "team": 2, "weapon": &"straight", "pos": Vector2(-4.4, -6.2), "dummy": true, "brain": &"dummy_static"},
						{"id": 102, "name": "法阵木人", "team": 2, "weapon": &"straight", "pos": Vector2(4.4, -6.2), "dummy": true, "brain": &"dummy_static"},
					],
					"intro_lines": [
						{"speaker": "晴明·乌帽", "skin": NinjaSkinDefinition.SKIN_ONMYOJI_EBOSHI, "emote": &"bow", "text": "今夜星象大吉。老夫已于祭坛凝出一道「满蓄灵印」——决战中天地灵符随时降临，抢占先机者方能一剑定鼎！"},
					],
				},
				{
					"id": &"coop_vanguard",
					"title": "双影清路 · 绯樱同扫赤牙先锋",
					"objective": "与师姐绯樱 2v2 协同，击倒挡路的鸦天狗与雷鸣",
					"keys_hint": "绯樱回旋月刃压阵 · 借侧翼交火一击破敌",
					"key_prompts": [
						{"key": "2v2 协同", "label": "与绯樱前后夹击", "action": &"coop"},
						{"key": "残月降符", "label": "抢夺场中灵符", "action": &"item"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"skirmish",
					"player_weapon": &"curve",
					"player_pos": Vector2(-3.2, 8.6),
					"player_face": Vector2(0.0, -1.0),
					"items_enabled": true,
					"require_kill_enemies": true,
					"actors": [
						{"id": 10, "name": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "team": 1, "weapon": &"boomerang", "pos": Vector2(3.2, 8.6), "brain": &"ally_coop"},
						{"id": 2, "name": "鸦天狗·墨羽", "skin": NinjaSkinDefinition.SKIN_TENGU_KARASU, "team": 2, "weapon": &"straight", "pos": Vector2(-3.6, -8.4), "brain": &"enemy_skirmish", "reaction_mult": 1.30},
						{"id": 3, "name": "雷鸣·太鼓", "skin": NinjaSkinDefinition.SKIN_RAIJIN_DRUMMER, "team": 2, "weapon": &"spread", "pos": Vector2(3.6, -8.4), "brain": &"enemy_skirmish", "reaction_mult": 1.35},
					],
					"intro_lines": [
						{"speaker": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "emote": &"ready", "text": "赤牙那家伙居然派俩吵闹妖怪守门！师弟盯紧左路，看咱影流双影怎么收拾他们！"},
					],
				},
				{
					"id": &"akakiba_duel",
					"title": "月下宿敌 · 无名决战赤牙",
					"objective": "挑选最趁手的忍具，在完整规则下先胜 2 局击败赤牙，夺回残月印玺",
					"keys_hint": "先胜 2 回合夺回印玺 · 公平死斗，一击毙命",
					"key_prompts": [
						{"key": "BO3 终战", "label": "先胜 2 局胜出", "action": &"boss"},
					],
					"audio_mood": &"boss",
					"player_weapon": &"straight",
					"pick_weapon_before_step": true,
					"is_boss_duel": true,
					"rounds_to_win": 2,
					"items_enabled": true,
					"player_pos": Vector2(0.0, 9.0),
					"player_face": Vector2(0.0, -1.0),
					"actors": [
						{"id": 2, "name": "赤牙·修罗", "skin": NinjaSkinDefinition.SKIN_AKAKIBA_ONI, "team": 2, "weapon": &"ricochet", "pos": Vector2(0.0, -9.0), "brain": &"enemy_skirmish", "reaction_mult": 1.15},
					],
					"intro_lines": [
						{"speaker": "赤牙·修罗", "skin": NinjaSkinDefinition.SKIN_AKAKIBA_ONI, "emote": &"laugh", "text": "哈哈哈！真杀到正殿来了，还拖来俩嘴碎帮手？印玺就摆在祭坛——挑把顺手的兵器，赢了我，它就是你的！"},
						{"speaker": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "emote": &"point", "text": "这一仗属于你，师弟！我们在石阶下替你压阵，把赤牙的鬼角打歪吧！"},
					],
					"outro_lines": [
						{"speaker": "赤牙·修罗", "skin": NinjaSkinDefinition.SKIN_AKAKIBA_ONI, "emote": &"laugh", "text": "痛快！！影流这一代总算出了个敢接老子杀招的狠人！印玺还你——剩下八页百镖秘谱还在山下各路怪人手里，学齐了再来酣战！"},
						{"speaker": "白莲·巫女", "skin": NinjaSkinDefinition.SKIN_LOTUS_SHRINE, "emote": &"bow", "text": "印玺完好无损！恭喜正式晋升「影流中忍」——若想收齐其余八式奇门秘传，随时启封「第二卷 · 百镖秘传」！"},
					],
				},
			],
		},

		# ======================================================================
		# VOLUME 2: 百镖秘传（其余 8 式奇门情境试炼 + 全部特色地图 + 4 场 2v2）
		# ======================================================================
		{
			"id": &"scroll_01_bridges_wire_boomerang",
			"volume_id": VOL_SCROLLS,
			"order": 4,
			"badge": "秘传 · 壹",
			"title": "断桥飞索 · 钢丝与回旋月刃",
			"subtitle": "影索飞钩跨江 · 滞空旋斩封桥 · 孤笠 2v2 断桥对决",
			"location_tag": "无边断桥 · 暗江悬渡",
			"audio_mood": &"skirmish",
			"map_id": MapDefinition.MAP_ABYSS_BRIDGES,
			"featured_weapons": [&"wire", &"boomerang"],
			"unlock_weapons": [&"wire", &"boomerang"],
			"lead_skin": NinjaSkinDefinition.SKIN_BAMBOO_BANDIT,
			"ally_skins": [NinjaSkinDefinition.SKIN_RONIN_KASA],
			"unlock_skins": [
				NinjaSkinDefinition.SKIN_BAMBOO_BANDIT,
				NinjaSkinDefinition.SKIN_KOMUSO_FLUTE,
			],
			"summary": "无边断桥悬于大江之上，青竹正借钢丝镖在桥柱间飞荡！习得跨江飞钩与滞空旋斩，与孤笠 2v2 夺回秘页。",
			"steps": [
				{
					"id": &"wire_mastery",
					"title": "影索跨江 · 飞钩追击",
					"objective": "切钢丝镖按右键聚力射向对岸自动施展【影索飞钩】跨江突进（途中再按左/右键也可立刻起飞），并清除两座哨桩",
					"keys_hint": "左键普镖到点/再按左键自动收回 · 右键聚力到点/途中按左/右键直接飞钩跨江",
					"key_prompts": [
						{"key": "Q 键聚力", "label": "射向对岸飞钩", "action": &"grapple"},
						{"key": "E 键普镖", "label": "自动高速回拉", "action": &"wire_reel"},
					],
					"audio_mood": &"skirmish",
					"player_weapon": &"wire",
					"player_pos": Vector2(-11.2, -3.2),
					"player_face": Vector2(1.0, 0.0),
					"require_wire_grapple": 1,
					"require_kill_enemies": true,
					"actors": [
						{"id": 101, "name": "中岛巡哨桩", "team": 2, "weapon": &"straight", "pos": Vector2(0.0, -2.0), "dummy": true, "brain": &"dummy_patrol", "patrol_a": Vector2(0.0, -2.4), "patrol_b": Vector2(0.0, 2.4)},
						{"id": 102, "name": "东岸守桥桩", "team": 2, "weapon": &"straight", "pos": Vector2(9.2, 0.0), "dummy": true, "brain": &"dummy_static"},
					],
					"intro_lines": [
						{"speaker": "青竹·疾风", "skin": NinjaSkinDefinition.SKIN_BAMBOO_BANDIT, "emote": &"laugh", "text": "哟！这断桥四面都是大江，走桥太慢啦！钢丝镖按 E 射出去到最远点或再按 E 会自动高速拉回；按 Q 聚力射去对岸，一到位（或途中按 E/Q）就直接飞钩荡过江去啦！"},
					],
				},
				{
					"id": &"boomerang_mastery",
					"title": "断桥封喉 · 滞空旋斩",
					"objective": "在窄桥上施展蓄力【滞空旋斩】封锁退路，截杀南北双桥巡逻靶",
					"keys_hint": "切飞镖按右键聚力【滞空旋斩】扩张旋刃封锁窄桥",
					"key_prompts": [
						{"key": "Q 键", "label": "滞空旋斩封桥", "action": &"charge"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"skirmish",
					"player_weapon": &"boomerang",
					"player_pos": Vector2(-10.6, 0.0),
					"player_face": Vector2(1.0, 0.0),
					"require_charged_throw": 1,
					"require_kill_enemies": true,
					"actors": [
						{"id": 101, "name": "南桥巡桩", "team": 2, "weapon": &"straight", "pos": Vector2(-2.2, 5.2), "dummy": true, "brain": &"dummy_patrol", "patrol_a": Vector2(-4.2, 5.2), "patrol_b": Vector2(4.2, 5.2)},
						{"id": 102, "name": "北桥巡桩", "team": 2, "weapon": &"straight", "pos": Vector2(2.2, -5.2), "dummy": true, "brain": &"dummy_patrol", "patrol_a": Vector2(4.2, -5.2), "patrol_b": Vector2(-4.2, -5.2)},
					],
					"intro_lines": [
						{"speaker": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "emote": &"point", "text": "独木窄桥最怕回旋月刃——蓄满甩去桥心悬停旋斩，谁敢踩桥就得把腰留下！"},
					],
				},
				{
					"id": &"coop_bridges_battle",
					"title": "江上双影 · 孤笠同战青竹虚无僧",
					"objective": "与孤笠 2v2 联手，在悬空三桥击败青竹·疾风与虚无僧·竹笼",
					"keys_hint": "钢丝镖无法被敌方弹反易主 · 借三桥包抄",
					"key_prompts": [
						{"key": "2v2 协同", "label": "断桥前后夹击", "action": &"coop"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"skirmish",
					"player_weapon": &"wire",
					"player_pos": Vector2(-11.0, -2.2),
					"player_face": Vector2(1.0, 0.0),
					"require_kill_enemies": true,
					"actors": [
						{"id": 10, "name": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "team": 1, "weapon": &"boomerang", "pos": Vector2(-11.0, 2.2), "brain": &"ally_coop"},
						{"id": 2, "name": "青竹·疾风", "skin": NinjaSkinDefinition.SKIN_BAMBOO_BANDIT, "team": 2, "weapon": &"wire", "pos": Vector2(10.8, -2.0), "brain": &"enemy_skirmish", "reaction_mult": 1.32},
						{"id": 3, "name": "虚无僧·竹笼", "skin": NinjaSkinDefinition.SKIN_KOMUSO_FLUTE, "team": 2, "weapon": &"smoke", "pos": Vector2(10.8, 2.0), "brain": &"enemy_skirmish", "reaction_mult": 1.38},
					],
					"intro_lines": [
						{"speaker": "青竹·疾风", "skin": NinjaSkinDefinition.SKIN_BAMBOO_BANDIT, "emote": &"ready", "text": "虚无僧兄台，咱俩陪影流高徒过几招——能把咱俩逼下桥，两页秘传双手奉上！"},
					],
					"outro_lines": [
						{"speaker": "青竹·疾风", "skin": NinjaSkinDefinition.SKIN_BAMBOO_BANDIT, "emote": &"bow", "text": "痛快痛快！好俊的飞索身法，钢丝与回旋秘页归你啦！"},
					],
				},
			],
		},
		{
			"id": &"scroll_02_manor_smoke_split",
			"volume_id": VOL_SCROLLS,
			"order": 5,
			"badge": "秘传 · 贰",
			"title": "鬼邸墨影 · 墨烟苦无与裂影十字",
			"subtitle": "墨雾滑步 · 裂刃穿纸门 · 绯樱 2v2 鬼邸夜袭",
			"location_tag": "鬼邸障子屋 · 暖烛和室",
			"audio_mood": &"skirmish",
			"map_id": MapDefinition.MAP_SHOJI_MANOR,
			"featured_weapons": [&"smoke", &"split"],
			"unlock_weapons": [&"smoke", &"split"],
			"lead_skin": NinjaSkinDefinition.SKIN_BAMBOO_VEIL,
			"ally_skins": [NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA],
			"unlock_skins": [
				NinjaSkinDefinition.SKIN_BAMBOO_VEIL,
				NinjaSkinDefinition.SKIN_PLAGUE_CROW,
			],
			"summary": "烟雨与鸦医在暖烛榻榻米屋内吵翻了天，绯樱拉你夜闯障子屋，以墨烟滑步与裂影破门收服二人！",
			"steps": [
				{
					"id": &"smoke_mastery",
					"title": "泼墨夜行 · 雾中影袭",
					"objective": "施展蓄力【泼墨影袭】铺开浓墨滑步突进，击倒厅内巡逻木人",
					"keys_hint": "切飞镖按右键聚力【泼墨影袭】滑步入雾 · 雾中移速大增、切刀斩反更从容",
					"key_prompts": [
						{"key": "Q 键", "label": "泼墨影袭滑步", "action": &"charge"},
					],
					"audio_mood": &"skirmish",
					"player_weapon": &"smoke",
					"player_pos": Vector2(8.0, 8.0),
					"player_face": Vector2(-1.0, -1.0),
					"require_charged_throw": 1,
					"require_kill_enemies": true,
					"actors": [
						{"id": 101, "name": "廊道巡桩", "team": 2, "weapon": &"straight", "pos": Vector2(0.0, 2.2), "dummy": true, "brain": &"dummy_patrol", "patrol_a": Vector2(-2.5, 2.2), "patrol_b": Vector2(2.5, 2.2)},
						{"id": 102, "name": "和室木人", "team": 2, "weapon": &"straight", "pos": Vector2(-2.2, -1.4), "dummy": true, "brain": &"dummy_static"},
					],
					"intro_lines": [
						{"speaker": "鸦医·白喙", "skin": NinjaSkinDefinition.SKIN_PLAGUE_CROW, "emote": &"point", "text": "烟雨！你把浓墨泼满整间榻榻米，这屋子刚擦干净！"},
						{"speaker": "烟雨·垂纱", "skin": NinjaSkinDefinition.SKIN_BAMBOO_VEIL, "emote": &"laugh", "text": "咯咯，入了墨雾步履生风、迎刃从容，这叫影流美学呀——新人，泼一记浓墨滑进来看看！"},
					],
				},
				{
					"id": &"split_mastery",
					"title": "裂刃破障 · 穿门突袭",
					"objective": "空中二次点击触发裂影裂刃，再以蓄力【六刃星爆】破开纸门清靶",
					"keys_hint": "飞行中再按左键 ±90° 裂刃 · 右键聚力【六刃星爆】破纸门",
					"key_prompts": [
						{"key": "空中左键", "label": "二次引爆裂刃", "action": &"split"},
						{"key": "Q 键", "label": "六刃星爆破门", "action": &"charge"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"skirmish",
					"player_weapon": &"split",
					"player_pos": Vector2(8.0, 8.0),
					"player_face": Vector2(-1.0, -1.0),
					"require_split_burst": 1,
					"require_charged_throw": 1,
					"require_kill_enemies": true,
					"actors": [
						{"id": 101, "name": "北门暗哨", "team": 2, "weapon": &"straight", "pos": Vector2(1.4, -5.8), "dummy": true, "brain": &"dummy_patrol", "patrol_a": Vector2(-1.8, -5.8), "patrol_b": Vector2(2.2, -5.8)},
						{"id": 102, "name": "西门暗哨", "team": 2, "weapon": &"straight", "pos": Vector2(-5.8, 1.4), "dummy": true, "brain": &"dummy_static"},
					],
					"intro_lines": [
						{"speaker": "鸦医·白喙", "skin": NinjaSkinDefinition.SKIN_PLAGUE_CROW, "emote": &"point", "text": "障子纸门挡不住杀意！飞过门侧空中引爆裂刃，或者蓄满六刃星爆连门带靶一齐撕碎！"},
					],
				},
				{
					"id": &"coop_manor_battle",
					"title": "夜闹鬼邸 · 绯樱同战烟雨鸦医",
					"objective": "与师姐绯樱 2v2 破门合击烟雨·垂纱与鸦医·白喙",
					"keys_hint": "蓄力飞镖可穿破纸门杀敌 · 与绯樱分路合围",
					"key_prompts": [
						{"key": "2v2 协同", "label": "破纸门双路合围", "action": &"coop"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"skirmish",
					"player_weapon": &"split",
					"player_pos": Vector2(7.6, 8.2),
					"player_face": Vector2(-1.0, -1.0),
					"require_kill_enemies": true,
					"actors": [
						{"id": 10, "name": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "team": 1, "weapon": &"smoke", "pos": Vector2(8.2, 5.2), "brain": &"ally_coop"},
						{"id": 2, "name": "烟雨·垂纱", "skin": NinjaSkinDefinition.SKIN_BAMBOO_VEIL, "team": 2, "weapon": &"smoke", "pos": Vector2(-7.8, -7.8), "brain": &"enemy_skirmish", "reaction_mult": 1.32},
						{"id": 3, "name": "鸦医·白喙", "skin": NinjaSkinDefinition.SKIN_PLAGUE_CROW, "team": 2, "weapon": &"split", "pos": Vector2(-5.4, -8.2), "brain": &"enemy_skirmish", "reaction_mult": 1.35},
					],
					"intro_lines": [
						{"speaker": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "emote": &"ready", "text": "别吵啦你们俩！师弟用裂影破门，我铺墨烟替你掩护，速战速决！"},
					],
					"outro_lines": [
						{"speaker": "烟雨·垂纱", "skin": NinjaSkinDefinition.SKIN_BAMBOO_VEIL, "emote": &"bow", "text": "哎呀呀输给师姐弟联手了，墨烟与裂影秘页拿去吧——鸦医，这回记得扫榻榻米哦！"},
					],
				},
			],
		},
		{
			"id": &"scroll_03_lake_delay_spread_pincer",
			"volume_id": VOL_SCROLLS,
			"order": 6,
			"badge": "秘传 · 叁",
			"title": "冰湖奇阵 · 悬月、散镖与双弧夹影",
			"subtitle": "三星悬阵 · 八字锁剪 · 聚束散镖 · 绯樱冰湖 2v2",
			"location_tag": "镜冰寒潭 · 裂冰圆镜",
			"audio_mood": &"skirmish",
			"map_id": MapDefinition.MAP_FROZEN_LAKE,
			"featured_weapons": [&"delay", &"spread", &"pincer"],
			"unlock_weapons": [&"delay", &"spread", &"pincer"],
			"lead_skin": NinjaSkinDefinition.SKIN_SNOW_KITSUNE,
			"ally_skins": [NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA],
			"unlock_skins": [
				NinjaSkinDefinition.SKIN_SNOW_KITSUNE,
				NinjaSkinDefinition.SKIN_WOLF_FANG,
				NinjaSkinDefinition.SKIN_HANNYA_WITCH,
			],
			"summary": "镜冰寒潭寒光彻骨，雪狐与苍狼在冰镜上布下奇阵；习得悬月、双弧与散镖后，与绯樱冰上合击！",
			"steps": [
				{
					"id": &"delay_mastery",
					"title": "冰镜悬阵 · 三星齐射",
					"objective": "切悬月镖按右键聚力布下【三星悬阵】，锁准滑行木人后再按左键三刃穿心",
					"keys_hint": "右键聚力部署三星悬阵 · 鼠标瞄准后再按左键齐射",
					"key_prompts": [
						{"key": "Q 键部署", "label": "三星悬阵", "action": &"charge"},
						{"key": "再按左键", "label": "瞬发齐射", "action": &"throw"},
					],
					"audio_mood": &"skirmish",
					"player_weapon": &"delay",
					"player_pos": Vector2(0.0, 8.6),
					"player_face": Vector2(0.0, -1.0),
					"require_charged_throw": 1,
					"require_kill_enemies": true,
					"actors": [
						{"id": 101, "name": "冰滑巡桩", "team": 2, "weapon": &"straight", "pos": Vector2(-3.2, -0.8), "dummy": true, "brain": &"dummy_patrol", "patrol_a": Vector2(-4.8, -0.8), "patrol_b": Vector2(-1.4, -0.8)},
						{"id": 102, "name": "冰滑巡桩", "team": 2, "weapon": &"straight", "pos": Vector2(3.2, -0.8), "dummy": true, "brain": &"dummy_patrol", "patrol_a": Vector2(4.8, -0.8), "patrol_b": Vector2(1.4, -0.8)},
					],
					"intro_lines": [
						{"speaker": "雪狐·幽冥", "skin": NinjaSkinDefinition.SKIN_SNOW_KITSUNE, "emote": &"laugh", "text": "冰湖上滑得站不稳？正好用我的「悬月延时镖」——先悬起三星镖阵，等猎物滑过眼前再一齐穿心！"},
					],
				},
				{
					"id": &"spread_and_pincer",
					"title": "八字锁剪 · 绕礁双杀",
					"objective": "以双弧夹影蓄力【八字锁剪】绕过雪岩礁石，击碎后方双靶",
					"keys_hint": "对齐金色交汇点 · 右键聚力【八字锁剪】纵深二次交汇",
					"key_prompts": [
						{"key": "Q 键", "label": "八字锁剪绕礁", "action": &"charge"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"skirmish",
					"player_weapon": &"pincer",
					"player_pos": Vector2(0.0, 8.6),
					"player_face": Vector2(0.0, -1.0),
					"require_charged_throw": 1,
					"require_kill_enemies": true,
					"actors": [
						{"id": 101, "name": "礁后举盾桩", "team": 2, "weapon": &"straight", "pos": Vector2(0.0, 2.2), "dummy": true, "brain": &"dummy_guard", "guard_dir": Vector2(0.0, 1.0)},
						{"id": 102, "name": "远冰滑桩", "team": 2, "weapon": &"straight", "pos": Vector2(0.0, -2.6), "dummy": true, "brain": &"dummy_patrol", "patrol_a": Vector2(-2.6, -2.6), "patrol_b": Vector2(2.6, -2.6)},
					],
					"intro_lines": [
						{"speaker": "苍狼·孤牙", "skin": NinjaSkinDefinition.SKIN_WOLF_FANG, "emote": &"ready", "text": "本大爷刚才才不是滑倒，那是北境滑步！拿双弧夹影绕过雪岩试两手，下场我用三连散镖伺候你！"},
					],
				},
				{
					"id": &"coop_lake_battle",
					"title": "寒潭双剪 · 绯樱同战雪狐苍狼",
					"objective": "手持三连散镖，与绯樱 2v2 冰面击败雪狐·幽冥与苍狼·孤牙",
					"keys_hint": "三连散镖按右键聚力【聚束三连射】破防 · 踩雪岩岛可急停",
					"key_prompts": [
						{"key": "2v2 协同", "label": "冰湖双路合击", "action": &"coop"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"skirmish",
					"player_weapon": &"spread",
					"player_pos": Vector2(-2.2, 8.6),
					"player_face": Vector2(0.0, -1.0),
					"require_kill_enemies": true,
					"actors": [
						{"id": 10, "name": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "team": 1, "weapon": &"pincer", "pos": Vector2(2.2, 8.6), "brain": &"ally_coop"},
						{"id": 2, "name": "雪狐·幽冥", "skin": NinjaSkinDefinition.SKIN_SNOW_KITSUNE, "team": 2, "weapon": &"delay", "pos": Vector2(-2.4, -8.4), "brain": &"enemy_skirmish", "reaction_mult": 1.32},
						{"id": 3, "name": "苍狼·孤牙", "skin": NinjaSkinDefinition.SKIN_WOLF_FANG, "team": 2, "weapon": &"spread", "pos": Vector2(2.4, -8.4), "brain": &"enemy_skirmish", "reaction_mult": 1.32},
					],
					"intro_lines": [
						{"speaker": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "emote": &"laugh", "text": "哇这冰面好滑——哈哈稳住啦！你拿三连散镖压正面，我绕冰柱剪他们后背！"},
					],
					"outro_lines": [
						{"speaker": "雪狐·幽冥", "skin": NinjaSkinDefinition.SKIN_SNOW_KITSUNE, "emote": &"bow", "text": "咯咯，真尽兴！悬月、散镖、双弧三页都归你啦，般若妹妹也托我把名帖送给你哟～"},
					],
				},
			],
		},
		{
			"id": &"scroll_04_canyon_heavy_yaksha",
			"volume_id": VOL_SCROLLS,
			"order": 7,
			"badge": "秘传 · 终",
			"title": "朔风破阵 · 风魔重轮与铁枷终试",
			"subtitle": "重轮碾镖破防 · 朔风裂谷 · 孤笠绯樱接力 2v2 终极秘试",
			"location_tag": "朔风裂谷 · 红岩古战场",
			"audio_mood": &"boss",
			"map_id": MapDefinition.MAP_GALE_CANYON,
			"featured_weapons": [&"heavy", &"meteor"],
			"unlock_weapons": [&"heavy", &"meteor"],
			"lead_skin": NinjaSkinDefinition.SKIN_YAKSHA_IRON,
			"ally_skins": [NinjaSkinDefinition.SKIN_RONIN_KASA, NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA],
			"unlock_skins": [
				NinjaSkinDefinition.SKIN_MONK_VAJRA,
				NinjaSkinDefinition.SKIN_SHOGUN_KABUTO,
				NinjaSkinDefinition.SKIN_YAKSHA_IRON,
			],
			"summary": "终章秘传「风魔重手里剑」与「落星震刃」藏于朔风裂谷！以重轮破盾、越障震刃压阵，与孤笠、绯樱接力迎战传说中的断刃夜叉！",
			"steps": [
				{
					"id": &"heavy_mastery",
					"title": "风魔碾阵 · 狂轮破盾",
					"objective": "切风魔重轮按右键聚力释放【破阵狂轮】正面轰碎举盾重桩与风口射靶",
					"keys_hint": "风魔重轮不可格挡可碾碎轻镖 · 右键聚力【破阵狂轮】强力破防",
					"key_prompts": [
						{"key": "Q 键", "label": "破阵狂轮强破防", "action": &"charge"},
					],
					"audio_mood": &"skirmish",
					"player_weapon": &"heavy",
					"player_pos": Vector2(10.8, 0.0),
					"player_face": Vector2(-1.0, 0.0),
					"require_charged_throw": 1,
					"require_kill_enemies": true,
					"actors": [
						{"id": 101, "name": "举盾重木人", "team": 2, "weapon": &"straight", "pos": Vector2(1.0, -2.0), "dummy": true, "brain": &"dummy_guard", "guard_dir": Vector2(1.0, 0.2)},
						{"id": 102, "name": "风口机关桩", "team": 2, "weapon": &"straight", "pos": Vector2(-2.2, 2.6), "dummy": true, "brain": &"instructor_shoot", "fire_interval_ticks": 135},
					],
					"intro_lines": [
						{"speaker": "金刚·苦行", "skin": NinjaSkinDefinition.SKIN_MONK_VAJRA, "emote": &"ready", "text": "阿弥陀佛！细针小镖遇狂风尽皆吹偏，唯「风魔重手里剑」能碾碎迎面飞镖、轰塌铁盾！放出破阵狂轮一试吧！"},
					],
				},
				{
					"id": &"coop_canyon_gauntlet",
					"title": "逆风破甲 · 孤笠同战金刚赤备",
					"objective": "与孤笠 2v2 联手，在呼啸朔风中击溃金刚·苦行与赤备·鹿角",
					"keys_hint": "留意战旗风向 · 顺风疾驰、横风偏镖",
					"key_prompts": [
						{"key": "2v2 协同", "label": "与孤笠破重甲双雄", "action": &"coop"},
					],
					"seamless_from_prev": true,
					"audio_mood": &"skirmish",
					"player_weapon": &"heavy",
					"player_pos": Vector2(10.8, -2.2),
					"player_face": Vector2(-1.0, 0.0),
					"require_kill_enemies": true,
					"actors": [
						{"id": 10, "name": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "team": 1, "weapon": &"curve", "pos": Vector2(10.8, 2.2), "brain": &"ally_coop"},
						{"id": 2, "name": "金刚·苦行", "skin": NinjaSkinDefinition.SKIN_MONK_VAJRA, "team": 2, "weapon": &"heavy", "pos": Vector2(-10.8, -2.0), "brain": &"enemy_skirmish", "reaction_mult": 1.30},
						{"id": 3, "name": "赤备·鹿角", "skin": NinjaSkinDefinition.SKIN_SHOGUN_KABUTO, "team": 2, "weapon": &"heavy", "pos": Vector2(-10.8, 2.0), "brain": &"enemy_skirmish", "reaction_mult": 1.35},
					],
					"intro_lines": [
						{"speaker": "孤笠·浪人", "skin": NinjaSkinDefinition.SKIN_RONIN_KASA, "emote": &"laugh", "text": "嘿，和尚配战国大将，两个铁罐头！小鬼你拿重轮正面碾过去，老夫借狂风绕他们背后！"},
					],
				},
				{
					"id": &"yaksha_final_trial",
					"title": "百镖压轴 · 双影讨夜叉般若",
					"objective": "自选十二式任意忍具，与师姐绯樱 2v2 击败终极强敌夜叉与般若",
					"keys_hint": "自选十二式忍具 · 残月降符开启 · 终极秘试",
					"key_prompts": [
						{"key": "终极 2v2", "label": "与绯樱共破夜叉", "action": &"boss"},
					],
					"audio_mood": &"boss",
					"player_weapon": &"heavy",
					"pick_weapon_before_step": true,
					"items_enabled": true,
					"player_pos": Vector2(10.8, -2.2),
					"player_face": Vector2(-1.0, 0.0),
					"require_kill_enemies": true,
					"actors": [
						{"id": 10, "name": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "team": 1, "weapon": &"boomerang", "pos": Vector2(10.8, 2.2), "brain": &"ally_coop"},
						{"id": 2, "name": "夜叉·铁枷", "skin": NinjaSkinDefinition.SKIN_YAKSHA_IRON, "team": 2, "weapon": &"split", "pos": Vector2(-10.8, -2.0), "brain": &"enemy_skirmish", "reaction_mult": 1.15},
						{"id": 3, "name": "般若·鬼面", "skin": NinjaSkinDefinition.SKIN_HANNYA_WITCH, "team": 2, "weapon": &"pincer", "pos": Vector2(-10.8, 2.0), "brain": &"enemy_skirmish", "reaction_mult": 1.25},
					],
					"intro_lines": [
						{"speaker": "夜叉·铁枷", "skin": NinjaSkinDefinition.SKIN_YAKSHA_IRON, "emote": &"ready", "text": "……能踏至裂谷尽头并集齐十二式镖印者，百年间唯有你二人。断枷一战，来吧。"},
						{"speaker": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "emote": &"point", "text": "十二式全归位啦！挑你最拿手的兵器，师姐陪你拿下最后一道秘传印记！"},
					],
					"outro_lines": [
						{"speaker": "夜叉·铁枷", "skin": NinjaSkinDefinition.SKIN_YAKSHA_IRON, "emote": &"bow", "text": "凌厉的影流双影……铁枷已断，百镖大成。江湖再会。"},
						{"speaker": "绯樱·双髻", "skin": NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, "emote": &"laugh", "text": "耶！十二式忍具与二十位江湖奇人全都收齐啦——这单加班费白莲姐可赖不掉！"},
					],
				},
			],
		},
	]
