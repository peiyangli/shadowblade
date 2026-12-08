class_name CombatEvent
extends RefCounted

## Authoritative combat event produced by HitResolver / MatchController.
## Consumed by Presentation, HUD, Death Cause UI, and Automated Tests.

var tick: int = 0
var round_id: int = 1
var attack_id: int = 0
var source_id: int = 0
var target_id: int = 0
var weapon_id: StringName = &""
var original_shooter_id: int = 0
var outcome: CombatTypes.HitOutcome = CombatTypes.HitOutcome.NONE
var contact_point: Vector2 = Vector2.ZERO
var attack_direction: Vector2 = Vector2.ZERO
var stamina_before: float = 0.0
var stamina_after: float = 0.0
var bounce_count: int = 0
var parry_count: int = 0
var extra_tag: StringName = &""
var lethal_trail: Array[Vector2] = []
var required_stamina: float = 0.0
var guard_angle_error_deg: float = 0.0

func to_dict() -> Dictionary:
	return {
		"tick": tick,
		"round_id": round_id,
		"attack_id": attack_id,
		"source_id": source_id,
		"target_id": target_id,
		"weapon_id": String(weapon_id),
		"original_shooter_id": original_shooter_id,
		"outcome": CombatTypes.outcome_name(outcome),
		"contact_point": contact_point,
		"attack_direction": attack_direction,
		"stamina_before": stamina_before,
		"stamina_after": stamina_after,
		"bounce_count": bounce_count,
		"parry_count": parry_count,
		"extra_tag": String(extra_tag),
	}
