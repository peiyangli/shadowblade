class_name ActorStatModifiers
extends RefCounted

## Runtime baked stat multipliers and caps attached to each NinjaController.
## Allows charged-shot overrides, visual 1:1 scaling, and environmental caps to stay consistent with ActorBuild.

var move_speed_mult: float = 1.0
var stamina_max_bonus: float = 0.0
var stamina_regen_mult: float = 1.0
var dodge_distance_mult: float = 1.0
var dodge_recovery_reduce_ticks: int = 0

var proj_speed_mult: float = 1.0
var ammo_level: int = 0
var ammo_bonus: int = 0
var ammo_recharge_speed_mult: float = 1.0
var proj_radius_mult: float = 1.0
var smoke_radius_mult: float = 1.0
var blast_radius_mult: float = 1.0

var parry_window_bonus_ticks: int = 0
var throw_cd_mult: float = 1.0
var charge_time_mult: float = 1.0

# Safety hard caps (prevent wall-clipping spawns, unreactable teleports, or infinite parry windows)
var max_proj_speed: float = 42.0
var max_proj_radius: float = 0.28
var max_blast_radius: float = 3.10
var max_total_parry_ticks: int = 36

func scale_proj_speed(base_speed: float) -> float:
	if absf(proj_speed_mult - 1.0) <= 1e-5:
		return base_speed
	return minf(max_proj_speed, base_speed * proj_speed_mult)

func scale_proj_radius(base_radius: float) -> float:
	if absf(proj_radius_mult - 1.0) <= 1e-5:
		return base_radius
	return minf(max_proj_radius, base_radius * proj_radius_mult)

func scale_smoke_radius(base_radius: float) -> float:
	if absf(smoke_radius_mult - 1.0) <= 1e-5:
		return base_radius
	return base_radius * smoke_radius_mult

func scale_blast_radius(base_radius: float) -> float:
	if absf(blast_radius_mult - 1.0) <= 1e-5:
		return minf(max_blast_radius, base_radius)
	return minf(max_blast_radius, base_radius * blast_radius_mult)
