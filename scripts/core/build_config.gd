class_name BuildConfig
extends Resource

## Data-driven configuration for Shadow Blade pre-battle attribute point allocation ("忍道配点").
## Single source of truth for budgets, attribute caps, per-point steps, safety caps, presets, and AI weapon synergies.

const STAT_MOVE_SPEED: StringName = &"move_speed"
const STAT_STAMINA: StringName = &"stamina"
const STAT_DODGE: StringName = &"dodge"
const STAT_PROJ_SPEED: StringName = &"proj_speed"
const STAT_AMMO: StringName = &"ammo"
const STAT_PROJ_SIZE: StringName = &"proj_size"
const STAT_PARRY_WINDOW: StringName = &"parry_window"
const STAT_TEMPO: StringName = &"tempo"

const ALL_STAT_IDS: Array[StringName] = [
	STAT_MOVE_SPEED,
	STAT_STAMINA,
	STAT_DODGE,
	STAT_PROJ_SPEED,
	STAT_AMMO,
	STAT_PROJ_SIZE,
	STAT_PARRY_WINDOW,
	STAT_TEMPO,
]

const BUDGET_PURE: int = 0
const BUDGET_STANDARD: int = 10
const BUDGET_TURBO: int = 18

const AI_MODE_SYNERGY: StringName = &"synergy"
const AI_MODE_RANDOM: StringName = &"random"
const AI_MODE_MIRROR: StringName = &"mirror"
const AI_MODE_MANUAL: StringName = &"manual"

@export_group("Budgets")
@export var default_budget: int = 10
@export var allowed_budgets: Array[int] = [0, 10, 18]

@export_group("Per-Stat Max Levels")
@export var max_move_speed: int = 5
@export var max_stamina: int = 5
@export var max_dodge: int = 4
@export var max_proj_speed: int = 5
@export var max_ammo: int = 3
@export var max_proj_size: int = 4
@export var max_parry_window: int = 5
@export var max_tempo: int = 5

@export_group("Per-Point Increments")
@export var move_speed_step: float = 0.05
@export var stamina_max_step: float = 10.0
@export var stamina_regen_step: float = 0.12
@export var dodge_distance_step: float = 0.08
@export var dodge_recovery_reduce_ticks_step: int = 1
@export var proj_speed_step: float = 0.05
@export var proj_radius_step: float = 0.15
@export var smoke_radius_step: float = 0.08
@export var blast_radius_step: float = 0.08
@export var parry_bonus_ticks_step: int = 2
@export var throw_cd_reduce_step: float = 0.06
@export var charge_time_reduce_step: float = 0.07

@export_group("Safety Hard Caps")
@export var hard_max_proj_speed: float = 42.0
@export var hard_max_proj_radius: float = 0.28
@export var hard_max_blast_radius: float = 3.10
@export var hard_max_total_parry_ticks: int = 36
@export var hard_min_dodge_recovery_ticks: int = 2

static func load_default() -> BuildConfig:
	var path := "res://data/combat/default_build_config.tres"
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is BuildConfig:
			return res
	return BuildConfig.new()

func get_max_level(stat_id: StringName) -> int:
	match stat_id:
		STAT_MOVE_SPEED: return max_move_speed
		STAT_STAMINA: return max_stamina
		STAT_DODGE: return max_dodge
		STAT_PROJ_SPEED: return max_proj_speed
		STAT_AMMO: return max_ammo
		STAT_PROJ_SIZE: return max_proj_size
		STAT_PARRY_WINDOW: return max_parry_window
		STAT_TEMPO: return max_tempo
	return 0

func get_stat_meta(stat_id: StringName) -> Dictionary:
	match stat_id:
		STAT_MOVE_SPEED:
			return {"name": "疾风步", "short": "移速", "category": "身法", "desc": "移速/冲刺 +5%/级"}
		STAT_STAMINA:
			return {"name": "气海功", "short": "气海", "category": "身法", "desc": "体力上限 +10 / 回复 +12%/级"}
		STAT_DODGE:
			return {"name": "瞬身术", "short": "瞬身", "category": "身法", "desc": "闪避距离 +8% / 后摇 -1t/级 (无无敌帧)"}
		STAT_PROJ_SPEED:
			return {"name": "破空劲", "short": "弹速", "category": "暗器", "desc": "全弹道速度 +5%/级 (含蓄力)"}
		STAT_AMMO:
			return {"name": "暗器囊", "short": "充能", "category": "暗器", "desc": "飞镖充能上限按发/组增加，且后台自动充能速度 +10%/级"}
		STAT_PROJ_SIZE:
			return {"name": "巨刃铸", "short": "范围", "category": "暗器", "desc": "飞镖半径与模型 +15%/级 (墨雾+8%)"}
		STAT_PARRY_WINDOW:
			return {"name": "明镜止水", "short": "弹反", "category": "攻防", "desc": "完美弹反窗口 +33ms(+2t)/级"}
		STAT_TEMPO:
			return {"name": "拔刀蓄势", "short": "蓄势", "category": "攻防", "desc": "投掷冷却 -6% / 蓄力时间 -7%/级"}
	return {"name": String(stat_id), "short": String(stat_id), "category": "", "desc": ""}

func get_preset_list() -> Array[Dictionary]:
	return [
		{
			"id": &"balanced",
			"name": "均衡",
			"weights": {STAT_MOVE_SPEED: 2, STAT_PROJ_SPEED: 2, STAT_PARRY_WINDOW: 2, STAT_STAMINA: 2, STAT_TEMPO: 2},
		},
		{
			"id": &"gale",
			"name": "疾风",
			"weights": {STAT_MOVE_SPEED: 5, STAT_DODGE: 3, STAT_STAMINA: 2, STAT_TEMPO: 2, STAT_PROJ_SPEED: 2},
		},
		{
			"id": &"thunder",
			"name": "迅雷",
			"weights": {STAT_PROJ_SPEED: 5, STAT_TEMPO: 3, STAT_PROJ_SIZE: 2, STAT_MOVE_SPEED: 3, STAT_AMMO: 2},
		},
		{
			"id": &"barrage",
			"name": "弹幕",
			"weights": {STAT_AMMO: 3, STAT_PROJ_SIZE: 4, STAT_TEMPO: 3, STAT_PROJ_SPEED: 3, STAT_STAMINA: 2},
		},
		{
			"id": &"mirror",
			"name": "明镜",
			"weights": {STAT_PARRY_WINDOW: 5, STAT_STAMINA: 3, STAT_MOVE_SPEED: 2, STAT_DODGE: 3, STAT_TEMPO: 2},
		},
	]

## Tailored AI attribute priority plan for each of the 11 weapons (allocated fairly within budget).
func get_ai_synergy_plan(weapon_id: StringName) -> Array[Dictionary]:
	match weapon_id:
		&"straight":
			return [
				{"stat": STAT_PROJ_SPEED, "target": 5},
				{"stat": STAT_TEMPO, "target": 3},
				{"stat": STAT_PARRY_WINDOW, "target": 2},
				{"stat": STAT_MOVE_SPEED, "target": 4},
				{"stat": STAT_PROJ_SIZE, "target": 4},
			]
		&"curve":
			return [
				{"stat": STAT_PROJ_SPEED, "target": 3},
				{"stat": STAT_MOVE_SPEED, "target": 3},
				{"stat": STAT_TEMPO, "target": 2},
				{"stat": STAT_AMMO, "target": 2},
				{"stat": STAT_PARRY_WINDOW, "target": 4},
				{"stat": STAT_PROJ_SIZE, "target": 4},
			]
		&"ricochet":
			return [
				{"stat": STAT_PROJ_SPEED, "target": 4},
				{"stat": STAT_PROJ_SIZE, "target": 3},
				{"stat": STAT_TEMPO, "target": 3},
				{"stat": STAT_AMMO, "target": 2},
				{"stat": STAT_PARRY_WINDOW, "target": 3},
				{"stat": STAT_MOVE_SPEED, "target": 3},
			]
		&"boomerang":
			return [
				{"stat": STAT_AMMO, "target": 2},
				{"stat": STAT_PROJ_SIZE, "target": 4},
				{"stat": STAT_MOVE_SPEED, "target": 4},
				{"stat": STAT_TEMPO, "target": 4},
				{"stat": STAT_STAMINA, "target": 4},
			]
		&"spread":
			return [
				{"stat": STAT_AMMO, "target": 3},
				{"stat": STAT_PROJ_SIZE, "target": 4},
				{"stat": STAT_PROJ_SPEED, "target": 3},
				{"stat": STAT_TEMPO, "target": 4},
				{"stat": STAT_MOVE_SPEED, "target": 4},
			]
		&"wire":
			return [
				{"stat": STAT_MOVE_SPEED, "target": 4},
				{"stat": STAT_STAMINA, "target": 3},
				{"stat": STAT_PROJ_SPEED, "target": 3},
				{"stat": STAT_PARRY_WINDOW, "target": 4},
				{"stat": STAT_DODGE, "target": 4},
			]
		&"split":
			return [
				{"stat": STAT_AMMO, "target": 3},
				{"stat": STAT_PROJ_SIZE, "target": 3},
				{"stat": STAT_TEMPO, "target": 4},
				{"stat": STAT_PROJ_SPEED, "target": 4},
				{"stat": STAT_MOVE_SPEED, "target": 4},
			]
		&"pincer":
			return [
				{"stat": STAT_PROJ_SPEED, "target": 4},
				{"stat": STAT_AMMO, "target": 2},
				{"stat": STAT_PROJ_SIZE, "target": 4},
				{"stat": STAT_TEMPO, "target": 4},
				{"stat": STAT_MOVE_SPEED, "target": 4},
			]
		&"heavy":
			return [
				{"stat": STAT_PROJ_SIZE, "target": 4},
				{"stat": STAT_TEMPO, "target": 3},
				{"stat": STAT_AMMO, "target": 2},
				{"stat": STAT_STAMINA, "target": 3},
				{"stat": STAT_PROJ_SPEED, "target": 4},
				{"stat": STAT_PARRY_WINDOW, "target": 2},
			]
		&"delay":
			return [
				{"stat": STAT_TEMPO, "target": 4},
				{"stat": STAT_AMMO, "target": 2},
				{"stat": STAT_PROJ_SPEED, "target": 4},
				{"stat": STAT_PROJ_SIZE, "target": 4},
				{"stat": STAT_PARRY_WINDOW, "target": 4},
			]
		&"smoke":
			return [
				{"stat": STAT_MOVE_SPEED, "target": 4},
				{"stat": STAT_PARRY_WINDOW, "target": 3},
				{"stat": STAT_PROJ_SIZE, "target": 3},
				{"stat": STAT_AMMO, "target": 3},
				{"stat": STAT_STAMINA, "target": 5},
			]
		&"meteor":
			return [
				{"stat": STAT_PROJ_SIZE, "target": 4},
				{"stat": STAT_TEMPO, "target": 4},
				{"stat": STAT_AMMO, "target": 3},
				{"stat": STAT_PROJ_SPEED, "target": 3},
				{"stat": STAT_MOVE_SPEED, "target": 4},
			]
	return [
		{"stat": STAT_MOVE_SPEED, "target": 3},
		{"stat": STAT_PROJ_SPEED, "target": 3},
		{"stat": STAT_PARRY_WINDOW, "target": 2},
		{"stat": STAT_TEMPO, "target": 2},
		{"stat": STAT_STAMINA, "target": 4},
		{"stat": STAT_PROJ_SIZE, "target": 4},
	]
