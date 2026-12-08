class_name AiCharacterPreset
extends Resource

## Fixed, ready-to-use AI Character Preset ("电脑固定角色档案").
## Bundles a character skin, signature weapon, tactical archetype label, and budget-scaled fair ActorBuild
## so players can either leave AI slots as Mystery Random (?) or pick any of the 20 configured characters in 1 click.

const PRESET_DIR: String = "res://data/ai_presets"

static var _cache: Dictionary = {}

@export var preset_id: StringName = NinjaSkinDefinition.SKIN_AKAKIBA_ONI
@export var skin_id: StringName = NinjaSkinDefinition.SKIN_AKAKIBA_ONI
@export var display_name: String = "赤牙·修罗"
@export var short_name: String = "赤牙"
@export var faction_id: StringName = NinjaSkinDefinition.FACTION_YOKAI
@export var archetype_tag: String = "折影弹反流"
@export var summary_desc: String = "折影反弹镖配高气海弹反，擅借墙角死角封走位。"
@export var weapon_id: StringName = &"ricochet"
@export var weapon_loadout: Array[StringName] = []
@export var build_weights: Dictionary = {} # StringName (BuildConfig.STAT_*) -> int target level
@export var recommended_difficulty: StringName = &"chunin"

## Builds a cohesive 3-weapon tactical loadout for any primary weapon (signature + complementary obstacle/close/utility tools).
static func build_complementary_loadout(primary: StringName, count: int = 3) -> Array[StringName]:
	var p: StringName = primary if primary in WeaponDefinition.ALL_RANGED_IDS else &"straight"
	var pairs: Dictionary = {
		&"straight": [&"curve", &"wire", &"smoke"],
		&"curve": [&"straight", &"spread", &"wire"],
		&"ricochet": [&"curve", &"spread", &"heavy"],
		&"boomerang": [&"straight", &"smoke", &"wire"],
		&"spread": [&"curve", &"wire", &"meteor"],
		&"wire": [&"straight", &"split", &"smoke"],
		&"split": [&"straight", &"curve", &"wire"],
		&"pincer": [&"straight", &"heavy", &"smoke"],
		&"heavy": [&"straight", &"curve", &"wire"],
		&"delay": [&"straight", &"smoke", &"ricochet"],
		&"smoke": [&"spread", &"wire", &"curve"],
		&"meteor": [&"straight", &"curve", &"spread"],
	}
	var out: Array[StringName] = [p]
	var extras: Array = pairs.get(p, [&"straight", &"curve", &"wire"])
	for w in extras:
		if out.size() >= clampi(count, 1, AppSettings.MAX_WEAPON_SLOTS):
			break
		var wid := StringName(String(w))
		if wid in WeaponDefinition.ALL_RANGED_IDS and not (wid in out):
			out.append(wid)
	return out

func get_effective_weapon_loadout() -> Array[StringName]:
	if not weapon_loadout.is_empty():
		return AppSettings.sanitize_weapon_loadout(weapon_loadout, weapon_id)
	return build_complementary_loadout(weapon_id, 3)

static func get_all_preset_ids() -> Array[StringName]:
	return NinjaSkinDefinition.ALL_SKIN_IDS

static func load_preset(pid: StringName) -> AiCharacterPreset:
	if _cache.has(pid):
		return _cache[pid] as AiCharacterPreset
	var path: String = "%s/%s.tres" % [PRESET_DIR, String(pid)]
	if ResourceLoader.exists(path):
		var loaded := ResourceLoader.load(path) as AiCharacterPreset
		if loaded != null:
			_cache[pid] = loaded
			return loaded
	var built: AiCharacterPreset = create_builtin(pid)
	_cache[pid] = built
	return built

static func clear_cache() -> void:
	_cache.clear()

func create_build(p_budget: int, cfg: BuildConfig = null) -> ActorBuild:
	var c: BuildConfig = cfg if cfg != null else BuildConfig.load_default()
	var b := ActorBuild.create_empty(p_budget)
	b.label = archetype_tag
	if p_budget <= 0:
		return b
	var rem: int = b.budget
	for sid_k in build_weights.keys():
		if rem <= 0:
			break
		var stat_id: StringName = StringName(sid_k)
		var want: int = mini(int(build_weights[sid_k]), c.get_max_level(stat_id))
		var take: int = mini(want, rem)
		b.points[stat_id] = take
		rem -= take
	# Top up any remaining points (e.g. 18-point turbo budget) using weapon synergy then stat order
	if rem > 0:
		var syn_plan: Array[Dictionary] = c.get_ai_synergy_plan(weapon_id)
		for item: Dictionary in syn_plan:
			if rem <= 0:
				break
			var sid2: StringName = item["stat"]
			var cap2: int = c.get_max_level(sid2)
			var cur2: int = b.get_level(sid2)
			if cur2 < cap2:
				var take2: int = mini(cap2 - cur2, rem)
				b.points[sid2] = cur2 + take2
				rem -= take2
	while rem > 0:
		var progressed: bool = false
		for sid3: StringName in BuildConfig.ALL_STAT_IDS:
			if rem <= 0:
				break
			if b.get_level(sid3) < c.get_max_level(sid3):
				b.points[sid3] = b.get_level(sid3) + 1
				rem -= 1
				progressed = true
		if not progressed:
			break
	b.sanitize(c)
	return b

static func pick_random_presets(count: int, exclude_ids: Array[StringName], rng: RandomNumberGenerator = null) -> Array[AiCharacterPreset]:
	var local_rng: RandomNumberGenerator = rng
	if local_rng == null:
		local_rng = RandomNumberGenerator.new()
		local_rng.randomize()
	var pool: Array[StringName] = []
	for pid: StringName in get_all_preset_ids():
		if not (pid in exclude_ids):
			pool.append(pid)
	var out: Array[AiCharacterPreset] = []
	var working: Array[StringName] = pool.duplicate()
	while out.size() < count:
		if working.is_empty():
			# Only happens if count > available unique pool (e.g. >19 AI); recycle full 20-character pool
			working = get_all_preset_ids().duplicate()
		var idx: int = local_rng.randi() % working.size()
		var chosen_id: StringName = working[idx]
		working.remove_at(idx)
		out.append(load_preset(chosen_id))
	return out

static func create_builtin(pid: StringName) -> AiCharacterPreset:
	var p := AiCharacterPreset.new()
	p.preset_id = pid
	p.skin_id = pid
	var sdef: NinjaSkinDefinition = NinjaSkinDefinition.load_skin(pid)
	if sdef != null:
		p.display_name = sdef.display_name
		p.short_name = sdef.display_name.split("·")[0]
		p.faction_id = sdef.faction_id
		p.weapon_id = sdef.signature_weapon_id if (sdef.signature_weapon_id in WeaponDefinition.ALL_RANGED_IDS) else &"straight"
	else:
		p.display_name = String(pid)
		p.short_name = String(pid)
		p.weapon_id = &"straight"

	match pid:
		# --- 影流 (Shadow Clan - 5) ---
		NinjaSkinDefinition.SKIN_SHADOW_MOON:
			p.archetype_tag = "疾风直刺"
			p.summary_desc = "直线镖高速突袭，高移速与破空劲压迫中轴。"
			p.build_weights = {&"proj_speed": 4, &"move_speed": 3, &"tempo": 2, &"stamina": 1}
		NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA:
			p.archetype_tag = "花影回旋"
			p.summary_desc = "回旋月刃游走拉扯，瞬身与移速灵动难捉。"
			p.build_weights = {&"move_speed": 4, &"dodge": 3, &"tempo": 2, &"ammo": 1}
		NinjaSkinDefinition.SKIN_BAMBOO_VEIL:
			p.archetype_tag = "墨烟潜行"
			p.summary_desc = "墨烟苦无铺雾隐袭，巨刃扩雾兼顾明镜弹反。"
			p.build_weights = {&"proj_size": 3, &"parry_window": 3, &"move_speed": 2, &"stamina": 2}
		NinjaSkinDefinition.SKIN_PLAGUE_CROW:
			p.archetype_tag = "裂影暗算"
			p.summary_desc = "裂影十字镖中距爆裂封路，高弹速与充裕备弹。"
			p.build_weights = {&"proj_speed": 3, &"ammo": 3, &"proj_size": 2, &"tempo": 2}
		NinjaSkinDefinition.SKIN_BUTTERFLY_PHANTOM:
			p.archetype_tag = "双弧夹杀"
			p.summary_desc = "双弧夹影镖两翼合围，高频拔刀蓄势连压。"
			p.build_weights = {&"tempo": 4, &"proj_speed": 3, &"move_speed": 2, &"dodge": 1}

		# --- 武道 (Way of the Blade - 5) ---
		NinjaSkinDefinition.SKIN_RONIN_KASA:
			p.archetype_tag = "孤月绕柱"
			p.summary_desc = "弧月镖精准绕掩体击杀，兼具明镜止水稳守。"
			p.build_weights = {&"proj_speed": 3, &"parry_window": 3, &"move_speed": 2, &"tempo": 2}
		NinjaSkinDefinition.SKIN_SHOGUN_KABUTO:
			p.archetype_tag = "破阵重轮"
			p.summary_desc = "风魔重手里剑正面碾压轻镖，巨刃与气海双修。"
			p.build_weights = {&"proj_size": 4, &"stamina": 3, &"tempo": 2, &"parry_window": 1}
		NinjaSkinDefinition.SKIN_BLIND_SWORDSAINT:
			p.archetype_tag = "心眼折影"
			p.summary_desc = "折影镖配满级明镜止水，专精读招连弹反制。"
			p.build_weights = {&"parry_window": 5, &"stamina": 3, &"proj_speed": 2}
		NinjaSkinDefinition.SKIN_WOLF_FANG:
			p.archetype_tag = "狂牙散射"
			p.summary_desc = "三连散镖近中距扇面压制，疾步贴身狩猎。"
			p.build_weights = {&"move_speed": 3, &"ammo": 3, &"proj_speed": 2, &"dodge": 2}
		NinjaSkinDefinition.SKIN_BAMBOO_BANDIT:
			p.archetype_tag = "影索飞钩"
			p.summary_desc = "钢丝镖控线突进，瞬身与气海支撑高频钩杀。"
			p.build_weights = {&"stamina": 4, &"dodge": 3, &"move_speed": 3}

		# --- 鬼神 (Hyakki Yagyo / Yokai - 5) ---
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI:
			p.archetype_tag = "修罗折影"
			p.summary_desc = "折影反弹镖配均衡攻防，擅打多折反射奇袭。"
			p.build_weights = {&"proj_speed": 3, &"stamina": 3, &"parry_window": 2, &"tempo": 2}
		NinjaSkinDefinition.SKIN_SNOW_KITSUNE:
			p.archetype_tag = "幽冥悬月"
			p.summary_desc = "悬月延时镖布阵控场，疾风步拉扯再瞬发突刺。"
			p.build_weights = {&"tempo": 3, &"proj_speed": 3, &"move_speed": 2, &"ammo": 2}
		NinjaSkinDefinition.SKIN_TENGU_KARASU:
			p.archetype_tag = "天狗旋刃"
			p.summary_desc = "回旋月刃高速压境，大范围巨刃封锁退路。"
			p.build_weights = {&"proj_size": 3, &"proj_speed": 3, &"move_speed": 2, &"dodge": 2}
		NinjaSkinDefinition.SKIN_RAIJIN_DRUMMER:
			p.archetype_tag = "雷鼓齐射"
			p.summary_desc = "三连散镖高频火力覆盖，暗器囊与拔刀蓄势拉满。"
			p.build_weights = {&"ammo": 3, &"tempo": 4, &"proj_size": 2, &"stamina": 1}
		NinjaSkinDefinition.SKIN_HANNYA_WITCH:
			p.archetype_tag = "般若剪影"
			p.summary_desc = "双弧夹影镖刁钻交汇，明镜与瞬身兼顾反打。"
			p.build_weights = {&"proj_speed": 3, &"dodge": 3, &"parry_window": 2, &"tempo": 2}

		# --- 奇门 (Mystics & Ascetics - 5) ---
		NinjaSkinDefinition.SKIN_KOMUSO_FLUTE:
			p.archetype_tag = "禅雾虚无"
			p.summary_desc = "墨烟苦无大雾控场，高气海高弹反稳如磐石。"
			p.build_weights = {&"parry_window": 4, &"proj_size": 3, &"stamina": 3}
		NinjaSkinDefinition.SKIN_ONMYOJI_EBOSHI:
			p.archetype_tag = "星阵悬月"
			p.summary_desc = "悬月延时镖三星布阵，拔刀蓄势加快结阵节奏。"
			p.build_weights = {&"tempo": 4, &"ammo": 3, &"proj_speed": 3}
		NinjaSkinDefinition.SKIN_MONK_VAJRA:
			p.archetype_tag = "金刚巨轮"
			p.summary_desc = "风魔重手里剑稳步推进，气海与明镜防线坚不可摧。"
			p.build_weights = {&"stamina": 4, &"parry_window": 3, &"proj_size": 3}
		NinjaSkinDefinition.SKIN_LOTUS_SHRINE:
			p.archetype_tag = "白莲弧月"
			p.summary_desc = "弧月镖优雅绕柱控场，高移速与灵动闪避。"
			p.build_weights = {&"move_speed": 3, &"tempo": 3, &"proj_speed": 2, &"dodge": 2}
		NinjaSkinDefinition.SKIN_YAKSHA_IRON:
			p.archetype_tag = "夜叉星爆"
			p.summary_desc = "裂影十字镖巨刃爆裂，压制力极强的重火力流。"
			p.build_weights = {&"proj_size": 4, &"tempo": 3, &"proj_speed": 2, &"stamina": 1}
		_:
			p.archetype_tag = "均衡忍道"
			p.summary_desc = "攻防均衡的经典忍者配置。"
			p.build_weights = {&"move_speed": 2, &"stamina": 2, &"proj_speed": 2, &"parry_window": 2, &"tempo": 2}
	return p
