class_name AIProfile
extends Resource

## Data-driven AI tuning for "赤牙" (Chunin difficulty, docs/05_AI_DESIGN.md).

@export var ai_name: String = "赤牙"
@export var difficulty_id: StringName = &"chunin" # &"genin" / &"chunin" / &"jonin"
@export_group("Perception")
@export var vision_range: float = 12.0
@export var vision_fov_deg: float = 160.0
@export var close_sense_range: float = 3.0
@export var memory_decay_sec: float = 3.0
@export var perception_interval_sec: float = 0.10
@export var decision_interval_sec: float = 0.15

@export_group("Hearing Radii")
@export var hear_move_range: float = 5.0
@export var hear_sprint_range: float = 10.0
@export var hear_attack_range: float = 7.0
@export var hear_clash_range: float = 10.0
@export var hearing_noise_radius: float = 1.6

@export_group("Reaction & Aim")
@export var threat_sense_range: float = 8.0
@export var reaction_delay_min_sec: float = 0.25
@export var reaction_delay_max_sec: float = 0.40
@export var aim_error_deg: float = 4.0

@export_group("Behavior Thresholds")
@export var melee_engage_range: float = 1.55
@export var throw_min_range: float = 3.5
@export var throw_max_range: float = 12.0
@export var low_stamina_threshold: float = 35.0
@export var guard_hold_min_sec: float = 0.30
@export var guard_hold_max_sec: float = 0.60
@export var stuck_timeout_sec: float = 1.0
@export var anti_camp_sec: float = 8.0

@export_group("Tactical Mastery (Strictly Fair)")
@export var lead_factor: float = 0.55
@export var charge_prob: float = 0.30
@export var charge_feint_prob: float = 0.25
@export var charge_bait_hold_ticks: int = 12
@export var use_terrain_tactics: bool = true
@export var allow_melee_finish: bool = true

static func load_difficulty(diff_id: StringName) -> AIProfile:
	var path: String = "res://data/ai/chunin_akakiba.tres"
	match diff_id:
		&"genin": path = "res://data/ai/genin_akakiba.tres"
		&"jonin": path = "res://data/ai/jonin_akakiba.tres"
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is AIProfile:
			return res
	var fallback := AIProfile.new()
	fallback.difficulty_id = diff_id
	return fallback

func get_perception_ticks() -> int: return maxi(1, CombatTypes.sec_to_ticks(perception_interval_sec))
func get_decision_ticks() -> int: return maxi(1, CombatTypes.sec_to_ticks(decision_interval_sec))
func get_memory_decay_ticks() -> int: return CombatTypes.sec_to_ticks(memory_decay_sec)
func get_reaction_min_ticks() -> int: return CombatTypes.sec_to_ticks(reaction_delay_min_sec)
func get_reaction_max_ticks() -> int: return CombatTypes.sec_to_ticks(reaction_delay_max_sec)
func get_guard_min_ticks() -> int: return CombatTypes.sec_to_ticks(guard_hold_min_sec)
func get_guard_max_ticks() -> int: return CombatTypes.sec_to_ticks(guard_hold_max_sec)
func get_stuck_ticks() -> int: return CombatTypes.sec_to_ticks(stuck_timeout_sec)
func get_anti_camp_ticks() -> int: return CombatTypes.sec_to_ticks(anti_camp_sec)
