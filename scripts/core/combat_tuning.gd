class_name CombatTuning
extends Resource

## Data-driven P0 combat tuning parameters (baseline from docs/02_COMBAT_SPEC.md).

@export_group("Character Geometry & Movement")
@export var actor_radius: float = 0.35
@export var hurtbox_min_y: float = 0.2
@export var hurtbox_max_y: float = 1.7
@export var move_speed: float = 5.8
@export var sprint_speed: float = 7.0
@export var move_accel_time: float = 0.05
@export var aim_deadzone_distance: float = 0.15

@export_group("Stamina")
@export var max_stamina: float = 100.0
@export var sprint_stamina_per_sec: float = 15.0
@export var stamina_regen_per_sec: float = 20.0
@export var stamina_regen_delay_sec: float = 0.60
@export var dodge_stamina_cost: float = 35.0
@export var block_stamina_cost: float = 20.0
@export var parry_stamina_cost: float = 5.0
@export var heavy_parry_stamina_cost: float = 12.0

@export_group("State Speed Multipliers")
@export var speed_mult_free: float = 1.0
@export var speed_mult_windup: float = 0.45
@export var speed_mult_active: float = 0.25
@export var speed_mult_recovery: float = 0.60
@export var speed_mult_guard: float = 0.60
@export var speed_mult_dodge_recovery: float = 0.60

@export_group("Input & Transitions")
@export var input_buffer_sec: float = 0.134
@export var recovery_dodge_cancel_sec: float = 0.10

@export_group("Melee (Katana 4-Step Combo)")
@export var melee_windup_sec: float = 0.133
@export var melee_active_sec: float = 0.083
@export var melee_recovery_sec: float = 0.233
@export var melee_range: float = 1.90
@export var melee_arc_deg: float = 100.0
@export var melee_stamina_cost: float = 0.0
@export var melee_parry_stagger_sec: float = 0.25
@export var melee_combo_chain_grace_sec: float = 0.32
@export var melee_dodge_chain_grace_sec: float = 0.35
@export var melee_combo_steps: Array[MeleeComboStep] = []

@export_group("Throw Timing")
@export var throw_windup_sec: float = 0.15
@export var tap_throw_windup_sec: float = 0.11
@export var throw_active_sec: float = 0.05
@export var throw_recovery_sec: float = 0.20
@export var throw_cooldown_sec: float = 0.65
@export var projectile_radius: float = 0.08
@export var projectile_height: float = 1.0
@export var projectile_spawn_offset: float = 0.42
@export var max_parry_reflections: int = 4

@export_group("Dodge")
@export var dodge_distance: float = 2.5
@export var dodge_duration_sec: float = 0.20
@export var dodge_recovery_sec: float = 0.12

@export_group("Guard & Parry")
@export var guard_arc_deg: float = 90.0
@export var guard_turn_rate_deg: float = 540.0
@export var perfect_guard_ticks: int = 18
@export var throw_block_window_ticks: int = 11
@export var guard_reentry_cooldown_sec: float = 0.25

@export_group("Pickups")
@export var pickup_radius: float = 0.90
## 0.0 means pickups remain on the courtyard floor for the entire round until collected or round reset.
@export var pickup_lifetime_sec: float = 0.0

@export_group("Match Rules")
@export var ready_duration_sec: float = 2.0
@export var round2_ready_duration_sec: float = 1.4
@export var round_duration_sec: float = 60.0
@export var altar_start_sec: float = 45.0
@export var round_result_duration_sec: float = 2.0
@export var rounds_to_win: int = 3
@export var max_rounds: int = 7

func get_melee_windup_ticks() -> int: return CombatTypes.sec_to_ticks(melee_windup_sec)
func get_melee_active_ticks() -> int: return CombatTypes.sec_to_ticks(melee_active_sec)
func get_melee_recovery_ticks() -> int: return CombatTypes.sec_to_ticks(melee_recovery_sec)
func get_melee_stagger_ticks() -> int: return CombatTypes.sec_to_ticks(melee_parry_stagger_sec)
func get_melee_chain_grace_ticks() -> int: return CombatTypes.sec_to_ticks(melee_combo_chain_grace_sec)
func get_melee_dodge_chain_grace_ticks() -> int: return CombatTypes.sec_to_ticks(melee_dodge_chain_grace_sec)

func get_melee_combo_steps() -> Array[MeleeComboStep]:
	if melee_combo_steps.is_empty():
		melee_combo_steps = MeleeComboStep.create_default_4_steps()
	return melee_combo_steps

var _cached_iaijutsu_step: MeleeComboStep = null

func get_iaijutsu_step() -> MeleeComboStep:
	if _cached_iaijutsu_step == null:
		_cached_iaijutsu_step = MeleeComboStep.create_iaijutsu_step()
	return _cached_iaijutsu_step

func get_melee_step(step_index: int) -> MeleeComboStep:
	if step_index == 4:
		return get_iaijutsu_step()
	var steps: Array[MeleeComboStep] = get_melee_combo_steps()
	if steps.is_empty():
		return MeleeComboStep.new()
	var idx: int = clampi(step_index, 0, steps.size() - 1)
	return steps[idx]
func get_throw_windup_ticks() -> int: return CombatTypes.sec_to_ticks(throw_windup_sec)
func get_tap_throw_windup_ticks() -> int: return CombatTypes.sec_to_ticks(tap_throw_windup_sec)
func get_throw_active_ticks() -> int: return CombatTypes.sec_to_ticks(throw_active_sec)
func get_throw_recovery_ticks() -> int: return CombatTypes.sec_to_ticks(throw_recovery_sec)
func get_throw_cooldown_ticks() -> int: return CombatTypes.sec_to_ticks(throw_cooldown_sec)
func get_dodge_ticks() -> int: return CombatTypes.sec_to_ticks(dodge_duration_sec)
func get_dodge_recovery_ticks() -> int: return CombatTypes.sec_to_ticks(dodge_recovery_sec)
func get_guard_reentry_ticks() -> int: return CombatTypes.sec_to_ticks(guard_reentry_cooldown_sec)
func get_regen_delay_ticks() -> int: return CombatTypes.sec_to_ticks(stamina_regen_delay_sec)
func get_input_buffer_ticks() -> int: return CombatTypes.sec_to_ticks(input_buffer_sec)
func get_recovery_cancel_ticks() -> int: return CombatTypes.sec_to_ticks(recovery_dodge_cancel_sec)
func get_pickup_lifetime_ticks() -> int: return CombatTypes.sec_to_ticks(pickup_lifetime_sec)
func get_ready_ticks() -> int: return CombatTypes.sec_to_ticks(ready_duration_sec)
func get_round2_ready_ticks() -> int: return CombatTypes.sec_to_ticks(round2_ready_duration_sec)
func get_round_ticks() -> int: return CombatTypes.sec_to_ticks(round_duration_sec)
func get_altar_start_ticks() -> int: return CombatTypes.sec_to_ticks(altar_start_sec)
func get_round_result_ticks() -> int: return CombatTypes.sec_to_ticks(round_result_duration_sec)
func get_dodge_speed() -> float: return dodge_distance / maxf(dodge_duration_sec, 0.001)
