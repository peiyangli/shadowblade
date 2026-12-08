class_name ArenaItemConfig
extends Resource

## Data-driven configuration for Shadow Blade arena random relics ("残月降符").
## Strictly respects one-hit-kill & fair duel rules (no HP heal, no shields, no i-frames).

const ITEM_GALE: StringName = &"gale"
const ITEM_MIRROR: StringName = &"mirror"
const ITEM_OVERCHARGE: StringName = &"overcharge"
const ITEM_BREAKER: StringName = &"breaker"
const ITEM_SPRING: StringName = &"spring"
const ITEM_INK_JAR: StringName = &"ink_jar"

const ALL_ITEM_IDS: Array[StringName] = [
	ITEM_GALE,
	ITEM_MIRROR,
	ITEM_OVERCHARGE,
	ITEM_BREAKER,
	ITEM_SPRING,
	ITEM_INK_JAR,
]

@export_group("Spawn Cadence & Fairness")
@export var first_telegraph_sec: float = 10.0
@export var telegraph_duration_sec: float = 3.0
@export var item_lifetime_sec: float = 16.0
@export var respawn_interval_sec: float = 12.0
@export var stop_spawn_after_sec: float = 42.0
@export var clear_on_altar_start: bool = true
@export var pickup_radius: float = 0.95
@export var min_dist_from_actor: float = 2.5
@export var max_dist_diff_between_actors: float = 4.5

@export_group("Relic Effect Parameters")
@export var gale_duration_sec: float = 6.0
@export var gale_speed_mult: float = 1.30
@export var gale_dodge_cost_mult: float = 0.50

@export var mirror_duration_sec: float = 7.0
@export var mirror_parry_bonus_ticks: int = 10
@export var mirror_guard_arc_deg: float = 130.0
@export var mirror_reflect_speed_mult: float = 1.25

@export var overcharge_duration_sec: float = 8.0
@export var overcharge_charges: int = 2

@export var breaker_duration_sec: float = 7.0
@export var breaker_charges: int = 2
@export var breaker_radius_mult: float = 1.40
@export var breaker_block_stamina_cost: float = 50.0

@export var ink_jar_radius: float = 3.40
@export var ink_jar_start_radius: float = 1.05
@export var ink_jar_duration_sec: float = 5.5
@export var ink_jar_speed_mult: float = 1.30
@export var ink_jar_parry_bonus_ticks: int = 12

static func load_default() -> ArenaItemConfig:
	var path := "res://data/combat/default_arena_item_config.tres"
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is ArenaItemConfig:
			return res
	return ArenaItemConfig.new()

func get_first_telegraph_ticks() -> int: return CombatTypes.sec_to_ticks(first_telegraph_sec)
func get_telegraph_ticks() -> int: return CombatTypes.sec_to_ticks(telegraph_duration_sec)
func get_lifetime_ticks() -> int: return CombatTypes.sec_to_ticks(item_lifetime_sec)
func get_respawn_interval_ticks() -> int: return CombatTypes.sec_to_ticks(respawn_interval_sec)
func get_stop_spawn_ticks() -> int: return CombatTypes.sec_to_ticks(stop_spawn_after_sec)

func get_item_meta(item_id: StringName) -> Dictionary:
	match item_id:
		ITEM_GALE:
			return {
				"name": "疾风符 · 瞬影",
				"short": "疾风",
				"desc": "6s移速+30% · 闪避半耗体",
				"color": Color(0.32, 0.90, 0.82, 1.0),
				"is_instant": false,
				"duration_ticks": CombatTypes.sec_to_ticks(gale_duration_sec),
				"charges": 0,
			}
		ITEM_MIRROR:
			return {
				"name": "明镜符 · 心眼",
				"short": "明镜",
				"desc": "7s 130°格挡 · 首弹免体且反飞提速",
				"color": Color(1.0, 0.92, 0.56, 1.0),
				"is_instant": false,
				"duration_ticks": CombatTypes.sec_to_ticks(mirror_duration_sec),
				"charges": 1,
			}
		ITEM_OVERCHARGE:
			return {
				"name": "满蓄印 · 极意",
				"short": "极意",
				"desc": "2次点按瞬发满蓄绝技",
				"color": Color(1.0, 0.62, 0.24, 1.0),
				"is_instant": false,
				"duration_ticks": CombatTypes.sec_to_ticks(overcharge_duration_sec),
				"charges": overcharge_charges,
			}
		ITEM_BREAKER:
			return {
				"name": "破阵符 · 巨刃",
				"short": "破阵",
				"desc": "2次巨刃镖(+40%范围 / 50体破防)",
				"color": Color(0.96, 0.30, 0.24, 1.0),
				"is_instant": false,
				"duration_ticks": CombatTypes.sec_to_ticks(breaker_duration_sec),
				"charges": breaker_charges,
			}
		ITEM_SPRING:
			return {
				"name": "回春泉 · 满盈",
				"short": "回春",
				"desc": "瞬间满体且全槽飞镖充能回满",
				"color": Color(0.46, 0.95, 0.62, 1.0),
				"is_instant": true,
				"duration_ticks": 0,
				"charges": 0,
			}
		ITEM_INK_JAR:
			return {
				"name": "浓墨坛 · 幽雾",
				"short": "浓墨",
				"desc": "3.4m残月墨域(双方共享增益)+影滑步",
				"color": Color(0.42, 0.66, 0.96, 1.0),
				"is_instant": true,
				"duration_ticks": 0,
				"charges": 0,
			}
	return {
		"name": String(item_id),
		"short": String(item_id),
		"desc": "",
		"color": Color(0.9, 0.9, 0.9, 1.0),
		"is_instant": false,
		"duration_ticks": 0,
		"charges": 0,
	}
