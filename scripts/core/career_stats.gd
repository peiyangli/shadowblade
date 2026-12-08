class_name CareerStats
extends RefCounted

## Local persistent career statistics & 10 Sumi-e Ninja Achievements (user://career_stats.cfg).
## Purely observational progression layer; never alters 60Hz fair combat rules.

const CAREER_PATH: String = "user://career_stats.cfg"

const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": &"first_blood_win", "title": "初试锋芒", "seal": "胜", "desc": "赢得首场正式对决"},
	{"id": &"ten_wins", "title": "十斩成名", "seal": "名", "desc": "累计赢得 10 场正式对决"},
	{"id": &"flawless_duel", "title": "绝尘零封", "seal": "绝", "desc": "单场正式对决一局未失全胜"},
	{"id": &"parry_master", "title": "明镜止水", "seal": "镜", "desc": "累计完成 10 次完美斩反"},
	{"id": &"streak_triple", "title": "三连影斩", "seal": "连", "desc": "单场达成三连斩及以上"},
	{"id": &"katana_slayer", "title": "影流剑豪", "seal": "刃", "desc": "使用忍刀累计斩杀 10 名对手"},
	{"id": &"weapon_arsenal", "title": "百镖通晓", "seal": "器", "desc": "使用 6 式以上不同忍具赢得对决"},
	{"id": &"terrace_lord", "title": "天守登峰", "seal": "巅", "desc": "在高低地《天守石阶台》赢得对决"},
	{"id": &"mist_stalker", "title": "暗夜行者", "seal": "雾", "desc": "在暗夜迷雾模式下赢得 3 场对决"},
	{"id": &"veteran_50", "title": "百战影刃", "seal": "影", "desc": "累计完成 50 场正式对决"},
]

static var _loaded: bool = false
static var matches_played: int = 0
static var matches_won: int = 0
static var rounds_played: int = 0
static var rounds_won: int = 0
static var total_kills: int = 0
static var total_deaths: int = 0
static var perfect_parries: int = 0
static var throw_blocks: int = 0
static var best_kill_streak: int = 0
static var flawless_matches: int = 0
static var fog_wins: int = 0
static var weapon_kills: Dictionary = {}   # StringName -> int
static var weapon_wins: Dictionary = {}    # StringName -> int
static var map_plays: Dictionary = {}      # StringName -> int
static var map_wins: Dictionary = {}       # StringName -> int
static var unlocked_achievements: Array[StringName] = []

static func ensure_loaded() -> void:
	if not _loaded:
		load_from(CAREER_PATH)

static func reset_all() -> void:
	matches_played = 0
	matches_won = 0
	rounds_played = 0
	rounds_won = 0
	total_kills = 0
	total_deaths = 0
	perfect_parries = 0
	throw_blocks = 0
	best_kill_streak = 0
	flawless_matches = 0
	fog_wins = 0
	weapon_kills.clear()
	weapon_wins.clear()
	map_plays.clear()
	map_wins.clear()
	unlocked_achievements.clear()
	_loaded = true

static func load_from(path: String = CAREER_PATH) -> void:
	reset_all()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	matches_played = int(cfg.get_value("summary", "matches_played", 0))
	matches_won = int(cfg.get_value("summary", "matches_won", 0))
	rounds_played = int(cfg.get_value("summary", "rounds_played", 0))
	rounds_won = int(cfg.get_value("summary", "rounds_won", 0))
	total_kills = int(cfg.get_value("summary", "total_kills", 0))
	total_deaths = int(cfg.get_value("summary", "total_deaths", 0))
	perfect_parries = int(cfg.get_value("summary", "perfect_parries", 0))
	throw_blocks = int(cfg.get_value("summary", "throw_blocks", 0))
	best_kill_streak = int(cfg.get_value("summary", "best_kill_streak", 0))
	flawless_matches = int(cfg.get_value("summary", "flawless_matches", 0))
	fog_wins = int(cfg.get_value("summary", "fog_wins", 0))
	if cfg.has_section("weapon_kills"):
		for k: String in cfg.get_section_keys("weapon_kills"):
			weapon_kills[StringName(k)] = int(cfg.get_value("weapon_kills", k, 0))
	if cfg.has_section("weapon_wins"):
		for k2: String in cfg.get_section_keys("weapon_wins"):
			weapon_wins[StringName(k2)] = int(cfg.get_value("weapon_wins", k2, 0))
	if cfg.has_section("map_plays"):
		for k3: String in cfg.get_section_keys("map_plays"):
			map_plays[StringName(k3)] = int(cfg.get_value("map_plays", k3, 0))
	if cfg.has_section("map_wins"):
		for k4: String in cfg.get_section_keys("map_wins"):
			map_wins[StringName(k4)] = int(cfg.get_value("map_wins", k4, 0))
	var raw_ach: Variant = cfg.get_value("achievements", "unlocked", [])
	if raw_ach is Array:
		for item in raw_ach:
			var aid := StringName(String(item))
			if aid != &"" and not (aid in unlocked_achievements):
				unlocked_achievements.append(aid)

static func save_to(path: String = CAREER_PATH) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("summary", "matches_played", matches_played)
	cfg.set_value("summary", "matches_won", matches_won)
	cfg.set_value("summary", "rounds_played", rounds_played)
	cfg.set_value("summary", "rounds_won", rounds_won)
	cfg.set_value("summary", "total_kills", total_kills)
	cfg.set_value("summary", "total_deaths", total_deaths)
	cfg.set_value("summary", "perfect_parries", perfect_parries)
	cfg.set_value("summary", "throw_blocks", throw_blocks)
	cfg.set_value("summary", "best_kill_streak", best_kill_streak)
	cfg.set_value("summary", "flawless_matches", flawless_matches)
	cfg.set_value("summary", "fog_wins", fog_wins)
	for k in weapon_kills.keys():
		cfg.set_value("weapon_kills", String(k), int(weapon_kills[k]))
	for k2 in weapon_wins.keys():
		cfg.set_value("weapon_wins", String(k2), int(weapon_wins[k2]))
	for k3 in map_plays.keys():
		cfg.set_value("map_plays", String(k3), int(map_plays[k3]))
	for k4 in map_wins.keys():
		cfg.set_value("map_wins", String(k4), int(map_wins[k4]))
	var ach_out: Array[String] = []
	for aid: StringName in unlocked_achievements:
		ach_out.append(String(aid))
	cfg.set_value("achievements", "unlocked", ach_out)
	cfg.save(path)

static func get_win_rate_pct() -> float:
	ensure_loaded()
	if matches_played <= 0:
		return 0.0
	return (float(matches_won) / float(matches_played)) * 100.0

static func is_achievement_unlocked(ach_id: StringName) -> bool:
	ensure_loaded()
	return ach_id in unlocked_achievements

static func get_achievement_progress(ach_id: StringName) -> Dictionary:
	ensure_loaded()
	match ach_id:
		&"first_blood_win": return {"current": mini(matches_won, 1), "target": 1}
		&"ten_wins": return {"current": mini(matches_won, 10), "target": 10}
		&"flawless_duel": return {"current": mini(flawless_matches, 1), "target": 1}
		&"parry_master": return {"current": mini(perfect_parries, 10), "target": 10}
		&"streak_triple": return {"current": mini(best_kill_streak, 3), "target": 3}
		&"katana_slayer": return {"current": mini(int(weapon_kills.get(&"katana", 0)), 10), "target": 10}
		&"weapon_arsenal": return {"current": mini(weapon_wins.size(), 6), "target": 6}
		&"terrace_lord": return {"current": mini(int(map_wins.get(MapDefinition.MAP_TENSHU_TERRACE, 0)), 1), "target": 1}
		&"mist_stalker": return {"current": mini(fog_wins, 3), "target": 3}
		&"veteran_50": return {"current": mini(matches_played, 50), "target": 50}
		_: return {"current": 1 if is_achievement_unlocked(ach_id) else 0, "target": 1}

static func get_top_weapons(limit: int = 5) -> Array[Dictionary]:
	ensure_loaded()
	var arr: Array[Dictionary] = []
	var seen: Dictionary = {}
	for k in weapon_kills.keys():
		seen[k] = true
	for k2 in weapon_wins.keys():
		seen[k2] = true
	for wid_v in seen.keys():
		var wid := StringName(wid_v)
		arr.append({
			"weapon_id": wid,
			"kills": int(weapon_kills.get(wid, 0)),
			"wins": int(weapon_wins.get(wid, 0)),
		})
	arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["kills"]) != int(b["kills"]):
			return int(a["kills"]) > int(b["kills"])
		return int(a["wins"]) > int(b["wins"])
	)
	if arr.size() > limit:
		arr.resize(limit)
	return arr

## Records a completed official match and returns newly unlocked achievement dictionaries.
static func record_match_result(
	player_won: bool,
	p_rounds_won: int,
	total_rounds: int,
	p_kills: int,
	p_deaths: int,
	p_parries: int,
	p_blocks: int,
	p_max_streak: int,
	p_weapon_kills: Dictionary,
	map_id: StringName,
	primary_weapon_id: StringName,
	fog_enabled: bool,
	persist: bool = true,
	save_path: String = CAREER_PATH
) -> Array[Dictionary]:
	ensure_loaded()
	matches_played += 1
	if player_won:
		matches_won += 1
		if total_rounds > 0 and p_rounds_won >= total_rounds:
			flawless_matches += 1
		if primary_weapon_id != &"":
			weapon_wins[primary_weapon_id] = int(weapon_wins.get(primary_weapon_id, 0)) + 1
		if map_id != &"":
			map_wins[map_id] = int(map_wins.get(map_id, 0)) + 1
		if fog_enabled:
			fog_wins += 1
	rounds_played += maxi(0, total_rounds)
	rounds_won += maxi(0, p_rounds_won)
	total_kills += maxi(0, p_kills)
	total_deaths += maxi(0, p_deaths)
	perfect_parries += maxi(0, p_parries)
	throw_blocks += maxi(0, p_blocks)
	best_kill_streak = maxi(best_kill_streak, p_max_streak)
	if map_id != &"":
		map_plays[map_id] = int(map_plays.get(map_id, 0)) + 1
	for wk_k in p_weapon_kills.keys():
		var w_id := StringName(wk_k)
		weapon_kills[w_id] = int(weapon_kills.get(w_id, 0)) + int(p_weapon_kills[wk_k])

	var newly_unlocked: Array[Dictionary] = _evaluate_achievements()
	if persist:
		save_to(save_path)
	return newly_unlocked

static func _evaluate_achievements() -> Array[Dictionary]:
	var newly: Array[Dictionary] = []
	var checks: Dictionary = {
		&"first_blood_win": matches_won >= 1,
		&"ten_wins": matches_won >= 10,
		&"flawless_duel": flawless_matches >= 1,
		&"parry_master": perfect_parries >= 10,
		&"streak_triple": best_kill_streak >= 3,
		&"katana_slayer": int(weapon_kills.get(&"katana", 0)) >= 10,
		&"weapon_arsenal": weapon_wins.size() >= 6,
		&"terrace_lord": int(map_wins.get(MapDefinition.MAP_TENSHU_TERRACE, 0)) >= 1,
		&"mist_stalker": fog_wins >= 3,
		&"veteran_50": matches_played >= 50,
	}
	for ach: Dictionary in ACHIEVEMENTS:
		var aid: StringName = ach["id"]
		if bool(checks.get(aid, false)) and not (aid in unlocked_achievements):
			unlocked_achievements.append(aid)
			newly.append(ach)
	return newly
