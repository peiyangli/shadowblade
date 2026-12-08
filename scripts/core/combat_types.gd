class_name CombatTypes
extends RefCounted

## Shared constants, enums, and deterministic tick conversion helpers for Shadow Blade P0.

const TICK_RATE: int = 60
const TICK_DT: float = 1.0 / 60.0
const EPSILON: float = 0.0001

enum ActionState {
	FREE,
	ATTACK_WINDUP,
	ATTACK_ACTIVE,
	ATTACK_RECOVERY,
	GUARD,
	DODGE,
	DODGE_RECOVERY,
	STAGGER,
	DEAD,
}

enum AttackKind {
	NONE,
	MELEE,
	THROW,
}

enum MatchPhase {
	MENU,
	WEAPON_SELECT,
	READY,
	ACTIVE,
	ROUND_RESULT,
	MATCH_RESULT,
}

enum HitOutcome {
	NONE,
	BLOCKED,
	PARRIED,
	LETHAL,
	TERRAIN,
}

enum TerrainMaterial {
	ABSORBING,
	REFLECTIVE,
}

enum CurveDirection {
	LEFT = -1,
	RIGHT = 1,
}

enum MeleeShape {
	SECTOR,
	THRUST,
	RING,
}

enum MeleeDeflectMode {
	NONE,
	PARRY,
	DEFLECT_DROP,
	PRECISE_PARRY,
	ACTIVE_SHATTER_LIGHT,
}

static func sec_to_ticks(seconds: float) -> int:
	return roundi(seconds * float(TICK_RATE))

static func ticks_to_sec(ticks: int) -> float:
	return float(ticks) * TICK_DT

static func state_name(state: ActionState) -> String:
	match state:
		ActionState.FREE: return "FREE"
		ActionState.ATTACK_WINDUP: return "ATTACK_WINDUP"
		ActionState.ATTACK_ACTIVE: return "ATTACK_ACTIVE"
		ActionState.ATTACK_RECOVERY: return "ATTACK_RECOVERY"
		ActionState.GUARD: return "GUARD"
		ActionState.DODGE: return "DODGE"
		ActionState.DODGE_RECOVERY: return "DODGE_RECOVERY"
		ActionState.STAGGER: return "STAGGER"
		ActionState.DEAD: return "DEAD"
	return "UNKNOWN"

static func weapon_display_name(weapon_id: StringName) -> String:
	match weapon_id:
		&"katana": return "忍刀"
		&"straight": return "直线镖"
		&"curve": return "弧月镖"
		&"ricochet": return "折影镖"
		&"boomerang": return "回旋月刃"
		&"spread": return "三连散镖"
		&"wire": return "钢丝镖"
		&"split": return "裂影十字镖"
		&"pincer": return "双弧夹影镖"
		&"heavy": return "风魔重手里剑"
		&"delay": return "悬月延时镖"
		&"smoke": return "墨烟苦无"
		&"meteor": return "落星震刃"
	return String(weapon_id)

static func outcome_name(outcome: HitOutcome) -> String:
	match outcome:
		HitOutcome.BLOCKED: return "blocked"
		HitOutcome.PARRIED: return "parried"
		HitOutcome.LETHAL: return "lethal"
		HitOutcome.TERRAIN: return "terrain"
	return "none"
