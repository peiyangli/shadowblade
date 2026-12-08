class_name MeleeComboStep
extends Resource

## Data-driven configuration for a single step in the 4-hit Katana combo ("影流四式").
## Shared identically by Player and AI under 60Hz authoritative simulation.

@export var step_index: int = 0 # 0..3
@export var step_name: String = "拔刀斜斩"

@export_group("Timing (seconds, converted to 60Hz ticks)")
@export var windup_sec: float = 0.133 # 8 ticks
@export var active_sec: float = 0.083 # 5 ticks
@export var recovery_sec: float = 0.233 # 14 ticks
@export var chain_cancel_earliest_sec: float = 0.067 # Earliest recovery time when next combo step can cancel (4 ticks into recovery)

@export_group("Hitbox Geometry")
@export var shape: CombatTypes.MeleeShape = CombatTypes.MeleeShape.SECTOR
@export var hit_range: float = 1.90
@export var arc_deg: float = 100.0
@export var thrust_width: float = 0.70

@export_group("Movement & Lunge")
@export var lunge_distance: float = 0.35
@export var speed_mult_windup: float = 0.50
@export var speed_mult_active: float = 0.30
@export var speed_mult_recovery: float = 0.65

@export_group("Projectile Deflection / Parry")
@export var deflect_mode: CombatTypes.MeleeDeflectMode = CombatTypes.MeleeDeflectMode.PARRY
@export var deflect_window_ticks: int = 16
@export var deflect_arc_deg: float = 100.0
@export var deflect_stamina_cost: float = 5.0
@export var reflect_speed_mult: float = 1.0
@export var scales_with_parry_bonus: bool = true

@export_group("Melee Clash Priority")
## 1 = Light (2nd), 2 = Medium (1st), 3 = Heavy Thrust (3rd), 4 = Unstoppable Finisher (4th)
@export var clash_tier: int = 2
@export var clash_win_stagger_sec: float = 0.25
## For Tier 4 guard-crush when defender tries to parry with a lower-tier slash
@export var crush_guard_stamina_cost: float = 20.0
@export var crush_knockback_dist: float = 0.70

@export_group("Presentation Hints")
@export var slash_tilt_deg: float = 22.0
@export var slash_reverse_sweep: bool = false
@export var slash_tint: Color = Color(0.95, 0.96, 1.0, 1.0)
@export var sfx_pitch: float = 1.05
@export var sfx_volume_db: float = -0.5

func get_windup_ticks() -> int:
	return maxi(1, CombatTypes.sec_to_ticks(windup_sec))

func get_active_ticks() -> int:
	return maxi(1, CombatTypes.sec_to_ticks(active_sec))

func get_recovery_ticks() -> int:
	return maxi(1, CombatTypes.sec_to_ticks(recovery_sec))

func get_chain_cancel_ticks() -> int:
	return maxi(0, CombatTypes.sec_to_ticks(chain_cancel_earliest_sec))

func get_clash_win_stagger_ticks() -> int:
	return maxi(1, CombatTypes.sec_to_ticks(clash_win_stagger_sec))

static func create_default_4_steps() -> Array[MeleeComboStep]:
	var steps: Array[MeleeComboStep] = []

	# Step 1: 拔刀斜斩 (Fast opener, reliable 100° perfect parry, medium clash)
	var s1 := MeleeComboStep.new()
	s1.step_index = 0
	s1.step_name = "拔刀斜斩"
	s1.windup_sec = 8.0 / 60.0
	s1.active_sec = 5.0 / 60.0
	s1.recovery_sec = 14.0 / 60.0
	s1.chain_cancel_earliest_sec = 4.0 / 60.0
	s1.shape = CombatTypes.MeleeShape.SECTOR
	s1.hit_range = 1.90
	s1.arc_deg = 100.0
	s1.lunge_distance = 0.35
	s1.speed_mult_windup = 0.50
	s1.speed_mult_active = 0.30
	s1.speed_mult_recovery = 0.65
	s1.deflect_mode = CombatTypes.MeleeDeflectMode.PARRY
	s1.deflect_window_ticks = 16
	s1.deflect_arc_deg = 100.0
	s1.deflect_stamina_cost = 5.0
	s1.reflect_speed_mult = 1.0
	s1.scales_with_parry_bonus = true
	s1.clash_tier = 2
	s1.clash_win_stagger_sec = 0.25
	s1.slash_tilt_deg = 22.0
	s1.slash_reverse_sweep = false
	s1.slash_tint = Color(0.95, 0.96, 1.0, 1.0)
	s1.sfx_pitch = 1.05
	s1.sfx_volume_db = -0.5
	steps.append(s1)

	# Step 2: 反手横薙 (Fastest wide 155° sweep, wide deflect-drop against volleys, light clash)
	var s2 := MeleeComboStep.new()
	s2.step_index = 1
	s2.step_name = "反手横薙"
	s2.windup_sec = 7.0 / 60.0
	s2.active_sec = 6.0 / 60.0
	s2.recovery_sec = 15.0 / 60.0
	s2.chain_cancel_earliest_sec = 4.0 / 60.0
	s2.shape = CombatTypes.MeleeShape.SECTOR
	s2.hit_range = 1.75
	s2.arc_deg = 155.0
	s2.lunge_distance = 0.40
	s2.speed_mult_windup = 0.52
	s2.speed_mult_active = 0.32
	s2.speed_mult_recovery = 0.65
	s2.deflect_mode = CombatTypes.MeleeDeflectMode.DEFLECT_DROP
	s2.deflect_window_ticks = 13
	s2.deflect_arc_deg = 150.0
	s2.deflect_stamina_cost = 10.0
	s2.reflect_speed_mult = 1.0
	s2.scales_with_parry_bonus = false
	s2.clash_tier = 1
	s2.clash_win_stagger_sec = 0.20
	s2.slash_tilt_deg = -16.0
	s2.slash_reverse_sweep = true
	s2.slash_tint = Color(0.72, 0.94, 0.98, 1.0)
	s2.sfx_pitch = 0.94
	s2.sfx_volume_db = 0.0
	steps.append(s2)

	# Step 3: 疾风突刺 (Long narrow thrust 2.65m + 0.85m lunge, tight 45° 0-stamina +25% speed precise parry, high clash)
	var s3 := MeleeComboStep.new()
	s3.step_index = 2
	s3.step_name = "疾风突刺"
	s3.windup_sec = 10.0 / 60.0
	s3.active_sec = 5.0 / 60.0
	s3.recovery_sec = 16.0 / 60.0
	s3.chain_cancel_earliest_sec = 5.0 / 60.0
	s3.shape = CombatTypes.MeleeShape.THRUST
	s3.hit_range = 2.65
	s3.arc_deg = 32.0
	s3.thrust_width = 0.70
	s3.lunge_distance = 0.85
	s3.speed_mult_windup = 0.45
	s3.speed_mult_active = 0.25
	s3.speed_mult_recovery = 0.60
	s3.deflect_mode = CombatTypes.MeleeDeflectMode.PRECISE_PARRY
	s3.deflect_window_ticks = 9
	s3.deflect_arc_deg = 45.0
	s3.deflect_stamina_cost = 0.0
	s3.reflect_speed_mult = 1.25
	s3.scales_with_parry_bonus = false
	s3.clash_tier = 3
	s3.clash_win_stagger_sec = 0.35
	s3.slash_tilt_deg = 0.0
	s3.slash_reverse_sweep = false
	s3.slash_tint = Color(1.0, 0.92, 0.62, 1.0)
	s3.sfx_pitch = 1.28
	s3.sfx_volume_db = 0.5
	steps.append(s3)

	# Step 4: 残月回旋斩 (360° crimson-gold finisher, NO windup defense, active shatters light projectiles, Tier 4 crush!)
	var s4 := MeleeComboStep.new()
	s4.step_index = 3
	s4.step_name = "残月回旋斩"
	s4.windup_sec = 14.0 / 60.0
	s4.active_sec = 7.0 / 60.0
	s4.recovery_sec = 22.0 / 60.0
	s4.chain_cancel_earliest_sec = 22.0 / 60.0
	s4.shape = CombatTypes.MeleeShape.RING
	s4.hit_range = 2.20
	s4.arc_deg = 360.0
	s4.lunge_distance = 0.55
	s4.speed_mult_windup = 0.38
	s4.speed_mult_active = 0.35
	s4.speed_mult_recovery = 0.50
	s4.deflect_mode = CombatTypes.MeleeDeflectMode.ACTIVE_SHATTER_LIGHT
	s4.deflect_window_ticks = 7
	s4.deflect_arc_deg = 360.0
	s4.deflect_stamina_cost = 0.0
	s4.reflect_speed_mult = 1.0
	s4.scales_with_parry_bonus = false
	s4.clash_tier = 4
	s4.clash_win_stagger_sec = 0.30
	s4.crush_guard_stamina_cost = 20.0
	s4.crush_knockback_dist = 0.70
	s4.slash_tilt_deg = 0.0
	s4.slash_reverse_sweep = false
	s4.slash_tint = Color(1.0, 0.34, 0.24, 1.0)
	s4.sfx_pitch = 0.78
	s4.sfx_volume_db = 1.5
	steps.append(s4)

	return steps

## Katana charged technique: "居合 · 一闪" (Iaijutsu Flash — 0.45s auto-charge into 3.4m lunging thrust!)
static func create_iaijutsu_step() -> MeleeComboStep:
	var s := MeleeComboStep.new()
	s.step_index = 4
	s.step_name = "居合·一闪"
	s.windup_sec = 4.0 / 60.0
	s.active_sec = 7.0 / 60.0
	s.recovery_sec = 23.0 / 60.0
	s.chain_cancel_earliest_sec = 23.0 / 60.0
	s.shape = CombatTypes.MeleeShape.THRUST
	s.hit_range = 3.20
	s.arc_deg = 42.0
	s.thrust_width = 1.15
	s.lunge_distance = 3.40
	s.speed_mult_windup = 0.28
	s.speed_mult_active = 0.25
	s.speed_mult_recovery = 0.45
	s.deflect_mode = CombatTypes.MeleeDeflectMode.ACTIVE_SHATTER_LIGHT
	s.deflect_window_ticks = 6
	s.deflect_arc_deg = 90.0
	s.deflect_stamina_cost = 0.0
	s.reflect_speed_mult = 1.0
	s.scales_with_parry_bonus = false
	s.clash_tier = 4
	s.clash_win_stagger_sec = 0.35
	s.crush_guard_stamina_cost = 25.0
	s.crush_knockback_dist = 0.80
	s.slash_tilt_deg = 0.0
	s.slash_reverse_sweep = false
	s.slash_tint = Color(1.0, 0.86, 0.34, 1.0)
	s.sfx_pitch = 1.38
	s.sfx_volume_db = 2.0
	return s
