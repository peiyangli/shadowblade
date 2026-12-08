class_name NinjaController
extends RefCounted

## Authoritative combat state machine, stamina, ammo, charge-hold, wire-grapple, and movement controller.
## Shared identically by Player ("无名之影") and AI ("赤牙"). Never decides death directly.

var actor_id: int = 1
var display_name: String = "无名之影"
var is_ai: bool = false
var team_id: int = 1 # 1 = Player & Allies, 2 = Enemies (0 = free-for-all)
var is_dummy: bool = false # True for 60Hz Straw Training Dummies (same 0.35m hitbox & guard rules!)

var tuning: CombatTuning
var ranged_weapon: WeaponDefinition
var melee_weapon: WeaponDefinition
var weapon_slots: Array[WeaponDefinition] = [] # 1..4 distinct equipped ranged weapons
var slot_ammo: Array[int] = [] # Independent per-slot ammo counts (Plan B: 100% full ammo per slot)
var slot_recharge_ticks: Array[int] = [] # Background per-slot auto-recharge tick counters
var active_weapon_slot: int = 0
var has_guard_bracer: bool = true # 御镖护腕: unlocks full melee parry/reflect & E throw-block
var has_dash_boots: bool = true   # 影步履: unlocks RMB dash & combo dash-extend
var has_charge_seal: bool = true  # 蓄势印: unlocks Q auto-charge & wire grapple
var substitute_dolls: int = 0     # RPG Substitute Doll items: auto-negate a lethal hit once per doll
var substitute_grace_until_tick: int = -1
var build: ActorBuild = null
var stat_mods: ActorStatModifiers = ActorStatModifiers.new()

# Spatial state (XZ plane mapped to Vector2(x, z), plus authoritative elevation pos_y)
var pos: Vector2 = Vector2.ZERO
var prev_pos: Vector2 = Vector2.ZERO
var pos_y: float = 0.0
var prev_pos_y: float = 0.0
var velocity: Vector2 = Vector2.ZERO
var facing_dir: Vector2 = Vector2(0.0, 1.0)
var move_dir_local: Vector2 = Vector2.ZERO

# Action state machine
var state: CombatTypes.ActionState = CombatTypes.ActionState.FREE
var state_start_tick: int = 0
var state_end_tick: int = 0
var attack_kind: CombatTypes.AttackKind = CombatTypes.AttackKind.NONE
var locked_attack_dir: Vector2 = Vector2(0.0, 1.0)
var locked_base_aim_dir: Vector2 = Vector2(0.0, 1.0)
var locked_aim_distance: float = 6.0
var locked_aim_world_y: float = 0.0
var live_aim_distance: float = 6.0
var live_aim_world_y: float = 0.0
var locked_throw_is_charged: bool = false
var locked_throw_overcharged: bool = false
var locked_throw_is_breaker: bool = false
var current_attack_id: int = 0
var melee_hit_targets: Dictionary = {}
var melee_combo_step: int = 0 # 0..3 current active/last melee step
var melee_combo_next_step: int = 0 # 0..3 next step if chained before melee_combo_expire_tick
var melee_combo_expire_tick: int = -10000
var melee_lunge_ticks_remaining: int = 0
var melee_lunge_speed: float = 0.0
var throw_spawned_for_swing: bool = false
var is_sprinting: bool = false

# Auto-charge state (RMB / Q tap to charge & auto-fire at 100%)
var is_charging: bool = false
var charge_ticks: int = 0
var charge_ready_emitted: bool = false
# Katana charged technique ("居合·一闪") auto-charge state
const MELEE_CHARGE_STEP_INDEX: int = 4
const MELEE_CHARGE_REQUIRED_TICKS: int = 27 # 0.45s at 60Hz
const MELEE_CHARGE_STAMINA_COST: float = 20.0
var is_melee_charging: bool = false
var melee_charge_ticks: int = 0

# Wire-action hold state (when anchored wire exists: tap < 17 ticks reels kunai, hold >= 17 ticks grapples!)
var is_wire_holding: bool = false
var wire_hold_ticks: int = 0

# Active Wire Grapple pull state & Smoke Surge slide state
var is_grappling: bool = false
var grapple_target: Vector2 = Vector2.ZERO
var grapple_start_pos: Vector2 = Vector2.ZERO
var grapple_start_y: float = 0.0
var grapple_target_y: float = 0.0
var grapple_speed: float = 22.0
var smoke_surge_ticks: int = 0
var smoke_surge_dir: Vector2 = Vector2.ZERO
var ice_slide_ticks: int = 0
var ice_slide_dir: Vector2 = Vector2.ZERO

# Transient map environmental state refreshed each tick
var on_ice_surface: bool = false
var env_wind_dir: Vector2 = Vector2.ZERO

# Resources
var stamina: float = 100.0
var last_stamina_spend_tick: int = -1000
var ammo: int = 6
var curve_direction: CombatTypes.CurveDirection = CombatTypes.CurveDirection.RIGHT
var weapon_param_steps: Dictionary = {} # weapon_id: StringName -> int (per-weapon scroll-wheel step)
var weapon_param_tuned: Dictionary = {} # weapon_id: StringName -> bool (true once explicitly adjusted)

# Cooldowns & attack-start parry/block tracking
var next_throw_allowed_tick: int = 0
var attack_start_tick: int = -10000
var guard_reentry_allowed_tick: int = 0
var guard_start_tick: int = -1000
var guard_parry_used: bool = false
var guard_parry_succeeded_this_hold: bool = false
var guard_blocked_this_hold: bool = false
var guard_parry_group_id: int = 0
var guard_parry_group_expire_tick: int = -1
var dodge_dir: Vector2 = Vector2(0.0, 1.0)

# Single-slot input buffer (priority: dodge > guard > melee > throw, max 0.10s = 6 ticks)
var buffered_action: StringName = &""
var buffered_expire_tick: int = -1
var buffered_move: Vector2 = Vector2.ZERO
var buffered_aim: Vector2 = Vector2(0.0, 1.0)
var buffered_aim_distance: float = 6.0
var buffered_aim_world_y: float = 0.0
var buffered_use_cursor_curve_aim: bool = false
var buffered_throw_held: bool = false

# Transient environmental modifiers refreshed each tick by MatchController (e.g. expanding Ink Mist)
var in_smoke_mist: bool = false
var env_speed_mult: float = 1.0
var env_parry_bonus_ticks: int = 0

# Active Arena Relic Buff ("残月降符", strictly 60Hz tick-driven, cleared on round reset / death)
var active_buff_id: StringName = &""
var active_buff_ticks: int = 0
var active_buff_charges: int = 0
var _buff_config: ArenaItemConfig = null

# Presentation / telemetry feedback flags cleared each tick by MatchController
var feedback_events: Array[Dictionary] = []

const WIRE_GRAPPLE_HOLD_TICKS: int = 17 # 0.28s
const WIRE_GRAPPLE_STAMINA_COST: float = 20.0
const WIRE_GRAPPLE_MIN_DIST: float = 0.80
const CHARGE_TAP_GRACE_TICKS: int = 7 # ~117ms tap grace: no move slowdown or charge halo flash during crisp clicks!

func setup(
	p_actor_id: int,
	p_name: String,
	p_is_ai: bool,
	p_tuning: CombatTuning,
	p_ranged_weapon: WeaponDefinition,
	p_melee_weapon: WeaponDefinition,
	p_build: ActorBuild = null,
	p_stat_mods: ActorStatModifiers = null
) -> void:
	actor_id = p_actor_id
	display_name = p_name
	is_ai = p_is_ai
	team_id = 2 if p_is_ai else 1
	is_dummy = false
	tuning = p_tuning
	ranged_weapon = p_ranged_weapon
	melee_weapon = p_melee_weapon
	if p_ranged_weapon != null:
		setup_weapon_loadout([p_ranged_weapon], 0)
	else:
		weapon_slots.clear()
		slot_ammo.clear()
		active_weapon_slot = 0
	build = p_build if p_build != null else ActorBuild.create_empty(0)
	stat_mods = p_stat_mods if p_stat_mods != null else ActorStatModifiers.new()

func setup_weapon_loadout(p_weapons: Array[WeaponDefinition], p_active_slot: int = 0) -> void:
	weapon_slots.clear()
	slot_ammo.clear()
	var seen_ids: Array[StringName] = []
	for w: WeaponDefinition in p_weapons:
		if w == null:
			continue
		if w.weapon_id in seen_ids:
			continue
		seen_ids.append(w.weapon_id)
		weapon_slots.append(w)
		slot_ammo.append(w.max_ammo)
		if weapon_slots.size() >= AppSettings.MAX_WEAPON_SLOTS:
			break
	if weapon_slots.is_empty():
		active_weapon_slot = 0
		ranged_weapon = null
		ammo = 0
		return
	active_weapon_slot = clampi(p_active_slot, 0, weapon_slots.size() - 1)
	ranged_weapon = weapon_slots[active_weapon_slot]
	ammo = slot_ammo[active_weapon_slot]

func setup_gear_loadout(p_gear_ids: Array[StringName]) -> void:
	var clean: Array[StringName] = LoadoutGear.sanitize_gear_ids(p_gear_ids)
	has_guard_bracer = (LoadoutGear.GEAR_GUARD in clean)
	has_dash_boots = (LoadoutGear.GEAR_DASH in clean)
	has_charge_seal = (LoadoutGear.GEAR_CHARGE in clean)

func get_gear_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if has_guard_bracer:
		out.append(LoadoutGear.GEAR_GUARD)
	if has_dash_boots:
		out.append(LoadoutGear.GEAR_DASH)
	if has_charge_seal:
		out.append(LoadoutGear.GEAR_CHARGE)
	return out

func get_weapon_param_step(wid: StringName = &"") -> int:
	var key: StringName = wid if wid != &"" else (ranged_weapon.weapon_id if ranged_weapon != null else &"")
	return int(weapon_param_steps.get(key, 0))

func is_weapon_param_tuned(wid: StringName = &"") -> bool:
	var key: StringName = wid if wid != &"" else (ranged_weapon.weapon_id if ranged_weapon != null else &"")
	return bool(weapon_param_tuned.get(key, false))

func adjust_weapon_param(delta: int, wid: StringName = &"") -> bool:
	if delta == 0:
		return false
	var key: StringName = wid if wid != &"" else (ranged_weapon.weapon_id if ranged_weapon != null else &"")
	if not WeaponDefinition.has_wheel_param(key):
		return false
	var b: Vector2i = WeaponDefinition.get_wheel_param_bounds(key)
	var cur: int = int(weapon_param_steps.get(key, 0))
	var nxt: int = clampi(cur + delta, b.x, b.y)
	var was_tuned: bool = bool(weapon_param_tuned.get(key, false))
	weapon_param_steps[key] = nxt
	weapon_param_tuned[key] = true
	if key == &"curve":
		var cv: float = WeaponDefinition.get_wheel_param_value(&"curve", nxt)
		curve_direction = CombatTypes.CurveDirection.RIGHT if cv < 0.0 else CombatTypes.CurveDirection.LEFT
	return (nxt != cur) or (not was_tuned)

func get_weapon_in_slot(slot_idx: int) -> WeaponDefinition:
	if slot_idx < 0 or slot_idx >= weapon_slots.size():
		return null
	return weapon_slots[slot_idx]

func get_slot_ammo(slot_idx: int) -> int:
	if slot_idx < 0 or slot_idx >= slot_ammo.size():
		return 0
	if slot_idx == active_weapon_slot:
		return ammo
	return slot_ammo[slot_idx]

func find_weapon_slot_by_id(wid: StringName) -> int:
	for i in range(weapon_slots.size()):
		if weapon_slots[i] != null and weapon_slots[i].weapon_id == wid:
			return i
	return -1

func can_accept_ammo_for_weapon(wid: StringName) -> bool:
	var idx: int = find_weapon_slot_by_id(wid)
	if idx < 0:
		return false
	var w: WeaponDefinition = weapon_slots[idx]
	return get_slot_ammo(idx) < w.max_ammo

func add_ammo_for_weapon(wid: StringName, delta: int = 1) -> bool:
	if delta <= 0:
		return false
	var idx: int = find_weapon_slot_by_id(wid)
	if idx < 0:
		return false
	var w: WeaponDefinition = weapon_slots[idx]
	var cur: int = get_slot_ammo(idx)
	var nxt: int = mini(w.max_ammo, cur + delta)
	slot_ammo[idx] = nxt
	if idx == active_weapon_slot:
		ammo = nxt
	return nxt > cur

func refill_all_ammo() -> Dictionary:
	var added_by_weapon: Dictionary = {}
	_ensure_recharge_array()
	for i in range(weapon_slots.size()):
		var w: WeaponDefinition = weapon_slots[i]
		if w == null:
			continue
		var cur: int = get_slot_ammo(i)
		var need: int = maxi(0, w.max_ammo - cur)
		slot_ammo[i] = w.max_ammo
		slot_recharge_ticks[i] = 0
		if i == active_weapon_slot:
			ammo = w.max_ammo
		if need > 0:
			added_by_weapon[w.weapon_id] = need
	return added_by_weapon

func _ensure_recharge_array() -> void:
	var n: int = weapon_slots.size()
	while slot_recharge_ticks.size() < n:
		slot_recharge_ticks.append(0)
	if slot_recharge_ticks.size() > n:
		slot_recharge_ticks.resize(n)

func get_slot_shot_cost(slot_idx: int) -> int:
	if slot_idx < 0 or slot_idx >= weapon_slots.size() or weapon_slots[slot_idx] == null:
		return 1
	return maxi(1, weapon_slots[slot_idx].volley_count)

func get_slot_recharge_ticks_required(slot_idx: int) -> int:
	if slot_idx < 0 or slot_idx >= weapon_slots.size() or weapon_slots[slot_idx] == null:
		return 0
	var spd_m: float = stat_mods.ammo_recharge_speed_mult if stat_mods != null else 1.0
	return weapon_slots[slot_idx].get_recharge_ticks(spd_m)

func get_slot_recharge_ratio(slot_idx: int) -> float:
	_ensure_recharge_array()
	if slot_idx < 0 or slot_idx >= weapon_slots.size() or weapon_slots[slot_idx] == null:
		return 0.0
	var w: WeaponDefinition = weapon_slots[slot_idx]
	if get_slot_ammo(slot_idx) >= w.max_ammo:
		return 0.0
	var req: int = get_slot_recharge_ticks_required(slot_idx)
	if req <= 0:
		return 0.0
	return clampf(float(slot_recharge_ticks[slot_idx]) / float(req), 0.0, 1.0)

## Instant skill-reward charge refund (Perfect Parry: +1 volley, Kill: +2 volleys)
func grant_bonus_charge(volleys: int = 1, slot_idx: int = -1) -> int:
	if volleys <= 0 or weapon_slots.is_empty():
		return 0
	_ensure_recharge_array()
	var idx: int = active_weapon_slot if slot_idx < 0 else slot_idx
	if idx < 0 or idx >= weapon_slots.size() or weapon_slots[idx] == null:
		return 0
	var w: WeaponDefinition = weapon_slots[idx]
	if w.weapon_id == &"wire":
		return 0
	var cur: int = get_slot_ammo(idx)
	if cur >= w.max_ammo:
		return 0
	var add_amt: int = volleys * get_slot_shot_cost(idx)
	var nxt: int = mini(w.max_ammo, cur + add_amt)
	slot_ammo[idx] = nxt
	if idx == active_weapon_slot:
		ammo = nxt
	if nxt >= w.max_ammo:
		slot_recharge_ticks[idx] = 0
	return nxt - cur

func _step_slot_recharges() -> void:
	if weapon_slots.is_empty():
		return
	_ensure_recharge_array()
	for i in range(weapon_slots.size()):
		var w: WeaponDefinition = weapon_slots[i]
		if w == null or w.weapon_id == &"wire":
			slot_recharge_ticks[i] = 0
			continue
		var cur: int = get_slot_ammo(i)
		if cur >= w.max_ammo:
			slot_recharge_ticks[i] = 0
			continue
		var req: int = get_slot_recharge_ticks_required(i)
		if req <= 0:
			continue
		slot_recharge_ticks[i] += 1
		if slot_recharge_ticks[i] >= req:
			slot_recharge_ticks[i] = 0
			var step_amt: int = get_slot_shot_cost(i)
			var nxt: int = mini(w.max_ammo, cur + step_amt)
			slot_ammo[i] = nxt
			if i == active_weapon_slot:
				ammo = nxt

func find_next_ammo_slot() -> int:
	var n: int = weapon_slots.size()
	if n <= 1:
		return -1
	for offset in range(1, n):
		var idx: int = (active_weapon_slot + offset) % n
		if get_slot_ammo(idx) > 0:
			return idx
	return -1

func switch_weapon_slot(target_slot: int, current_tick: int = 0, emit_feedback: bool = true) -> bool:
	if state == CombatTypes.ActionState.DEAD or state == CombatTypes.ActionState.STAGGER:
		return false
	if target_slot < 0 or target_slot >= weapon_slots.size():
		return false
	if target_slot == active_weapon_slot:
		return false
	if active_weapon_slot >= 0 and active_weapon_slot < slot_ammo.size():
		slot_ammo[active_weapon_slot] = ammo
	if is_charging or is_melee_charging:
		if emit_feedback:
			feedback_events.append({
				"type": &"charge_cancelled",
				"actor_id": actor_id,
				"by": &"weapon_switch",
				"pos": pos,
				"tick": current_tick,
			})
		cancel_charge()
	if buffered_action == &"throw" or buffered_action == &"charge" or buffered_action == &"melee_charge":
		clear_input_buffer()
	active_weapon_slot = target_slot
	ranged_weapon = weapon_slots[active_weapon_slot]
	ammo = slot_ammo[active_weapon_slot]
	if emit_feedback:
		feedback_events.append({
			"type": &"weapon_switched",
			"actor_id": actor_id,
			"slot_index": active_weapon_slot,
			"weapon_id": ranged_weapon.weapon_id,
			"pos": pos,
			"tick": current_tick,
		})
	return true

func reset_for_round(spawn_pos: Vector2, initial_facing: Vector2, current_tick: int = 0, spawn_y: float = 0.0) -> void:
	pos = spawn_pos
	prev_pos = spawn_pos
	pos_y = spawn_y
	prev_pos_y = spawn_y
	velocity = Vector2.ZERO
	facing_dir = initial_facing.normalized() if initial_facing.length_squared() > 0.0001 else Vector2(0.0, 1.0)
	move_dir_local = Vector2.ZERO

	state = CombatTypes.ActionState.FREE
	state_start_tick = current_tick
	state_end_tick = current_tick
	attack_kind = CombatTypes.AttackKind.NONE
	locked_attack_dir = facing_dir
	locked_base_aim_dir = facing_dir
	locked_aim_distance = 6.0
	locked_aim_world_y = spawn_y
	locked_throw_is_charged = false
	locked_throw_overcharged = false
	locked_throw_is_breaker = false
	current_attack_id = 0
	melee_hit_targets.clear()
	reset_melee_combo()
	throw_spawned_for_swing = false
	is_sprinting = false

	cancel_charge()
	is_wire_holding = false
	wire_hold_ticks = 0
	is_grappling = false
	grapple_target = Vector2.ZERO
	smoke_surge_ticks = 0
	smoke_surge_dir = Vector2.ZERO
	ice_slide_ticks = 0
	ice_slide_dir = Vector2.ZERO
	on_ice_surface = false
	env_wind_dir = Vector2.ZERO

	stamina = tuning.max_stamina
	last_stamina_spend_tick = -10000
	if weapon_slots.is_empty() and ranged_weapon != null:
		weapon_slots = [ranged_weapon]
	slot_ammo.clear()
	slot_recharge_ticks.clear()
	for w_sl: WeaponDefinition in weapon_slots:
		slot_ammo.append(w_sl.max_ammo if w_sl != null else 6)
		slot_recharge_ticks.append(0)
	active_weapon_slot = 0
	if not weapon_slots.is_empty():
		ranged_weapon = weapon_slots[0]
		ammo = slot_ammo[0]
	else:
		ammo = ranged_weapon.max_ammo if ranged_weapon != null else 6
	if ranged_weapon != null and ranged_weapon.weapon_id == &"curve" and is_weapon_param_tuned(&"curve"):
		var cv_r: float = WeaponDefinition.get_wheel_param_value(&"curve", get_weapon_param_step(&"curve"))
		curve_direction = CombatTypes.CurveDirection.RIGHT if cv_r < 0.0 else CombatTypes.CurveDirection.LEFT
	else:
		curve_direction = CombatTypes.CurveDirection.RIGHT

	next_throw_allowed_tick = current_tick
	attack_start_tick = -10000
	guard_reentry_allowed_tick = current_tick
	guard_start_tick = -10000
	guard_parry_used = false
	guard_parry_succeeded_this_hold = false
	guard_blocked_this_hold = false
	guard_parry_group_id = 0
	guard_parry_group_expire_tick = -1
	dodge_dir = facing_dir
	in_smoke_mist = false
	env_speed_mult = 1.0
	env_parry_bonus_ticks = 0
	clear_arena_buff()
	clear_input_buffer()
	feedback_events.clear()

func apply_arena_buff(buff_id: StringName, duration_ticks: int, charges: int, cfg: ArenaItemConfig = null) -> void:
	active_buff_id = buff_id
	active_buff_ticks = maxi(0, duration_ticks)
	active_buff_charges = maxi(0, charges)
	_buff_config = cfg if cfg != null else ArenaItemConfig.load_default()

func clear_arena_buff() -> void:
	active_buff_id = &""
	active_buff_ticks = 0
	active_buff_charges = 0

func tick_arena_buff() -> void:
	if active_buff_id == &"":
		return
	if active_buff_ticks > 0:
		active_buff_ticks -= 1
	if active_buff_ticks <= 0:
		clear_arena_buff()

func get_buff_move_mult() -> float:
	if active_buff_id == ArenaItemConfig.ITEM_GALE:
		return _buff_config.gale_speed_mult if _buff_config != null else 1.30
	return 1.0

func get_effective_dodge_stamina_cost() -> float:
	var base_cost: float = tuning.dodge_stamina_cost
	if active_buff_id == ArenaItemConfig.ITEM_GALE:
		var m: float = _buff_config.gale_dodge_cost_mult if _buff_config != null else 0.50
		return base_cost * m
	return base_cost

func get_effective_guard_arc_deg() -> float:
	if active_buff_id == ArenaItemConfig.ITEM_MIRROR:
		var arc: float = _buff_config.mirror_guard_arc_deg if _buff_config != null else 130.0
		return maxf(tuning.guard_arc_deg, arc)
	return tuning.guard_arc_deg

func get_buff_parry_bonus_ticks() -> int:
	if active_buff_id == ArenaItemConfig.ITEM_MIRROR:
		return _buff_config.mirror_parry_bonus_ticks if _buff_config != null else 10
	return 0

func has_mirror_empowered_parry() -> bool:
	return active_buff_id == ArenaItemConfig.ITEM_MIRROR and active_buff_charges > 0

func consume_mirror_empowered_parry() -> float:
	if not has_mirror_empowered_parry():
		return 1.0
	active_buff_charges = maxi(0, active_buff_charges - 1)
	return _buff_config.mirror_reflect_speed_mult if _buff_config != null else 1.25

func cancel_charge() -> void:
	is_charging = false
	charge_ticks = 0
	is_melee_charging = false
	melee_charge_ticks = 0
	charge_ready_emitted = false

func get_charge_required_ticks() -> int:
	if ranged_weapon != null:
		return ranged_weapon.get_charge_ticks()
	return 27

func get_charge_max_total_ticks() -> int:
	if ranged_weapon == null:
		return 54
	var max_hold: int = ranged_weapon.get_charge_max_hold_ticks()
	if max_hold < 0:
		return -1
	return get_charge_required_ticks() + max_hold

func get_charge_ratio() -> float:
	if is_wire_holding:
		return clampf(float(wire_hold_ticks) / float(WIRE_GRAPPLE_HOLD_TICKS), 0.0, 1.0)
	if is_melee_charging:
		return clampf(float(melee_charge_ticks) / float(MELEE_CHARGE_REQUIRED_TICKS), 0.0, 1.0)
	if not is_charging:
		return 0.0
	return clampf(float(charge_ticks) / float(get_charge_required_ticks()), 0.0, 1.0)

func get_charge_overload_ratio() -> float:
	if not is_fully_charged():
		return 0.0
	var req: int = get_charge_required_ticks()
	var max_total: int = get_charge_max_total_ticks()
	if max_total < 0:
		return 0.0
	var span: int = maxi(1, max_total - req)
	return clampf(float(charge_ticks - req) / float(span), 0.0, 1.0)

func get_charge_overload_remaining_sec() -> float:
	if not is_fully_charged():
		return 0.0
	var max_total: int = get_charge_max_total_ticks()
	if max_total < 0:
		return 99.0
	return CombatTypes.ticks_to_sec(maxi(0, max_total - charge_ticks))

func is_actively_charging() -> bool:
	return is_charging or is_melee_charging

func is_fully_charged() -> bool:
	if is_melee_charging:
		return melee_charge_ticks >= MELEE_CHARGE_REQUIRED_TICKS
	return is_charging and charge_ticks >= get_charge_required_ticks()

func clear_input_buffer() -> void:
	buffered_action = &""
	buffered_expire_tick = -1
	buffered_throw_held = false

func is_alive() -> bool:
	return state != CombatTypes.ActionState.DEAD

func get_ticks_in_guard(current_tick: int) -> int:
	if state in [CombatTypes.ActionState.ATTACK_WINDUP, CombatTypes.ActionState.ATTACK_ACTIVE]:
		return current_tick - attack_start_tick
	if state != CombatTypes.ActionState.GUARD:
		return -1
	return current_tick - guard_start_tick

func get_effective_parry_window_ticks() -> int:
	var cap: int = stat_mods.max_total_parry_ticks if stat_mods != null else 36
	return mini(cap, tuning.perfect_guard_ticks + env_parry_bonus_ticks + get_buff_parry_bonus_ticks())

func reset_melee_combo() -> void:
	melee_combo_step = 0
	melee_combo_next_step = 0
	melee_combo_expire_tick = -10000
	melee_lunge_ticks_remaining = 0
	melee_lunge_speed = 0.0

func get_current_melee_step() -> MeleeComboStep:
	if tuning != null:
		return tuning.get_melee_step(melee_combo_step)
	return MeleeComboStep.new()

func get_melee_clash_arc_deg() -> float:
	var step: MeleeComboStep = get_current_melee_step()
	if step.scales_with_parry_bonus:
		return maxf(step.deflect_arc_deg, get_effective_guard_arc_deg())
	return step.deflect_arc_deg

func get_effective_melee_deflect_arc_deg() -> float:
	if not has_guard_bracer:
		return LoadoutGear.NO_BRACER_DEFLECT_ARC_DEG
	return get_melee_clash_arc_deg()

func get_melee_clash_deflect_mode(current_tick: int) -> CombatTypes.MeleeDeflectMode:
	if attack_kind != CombatTypes.AttackKind.MELEE:
		return CombatTypes.MeleeDeflectMode.NONE
	var step: MeleeComboStep = get_current_melee_step()
	var mode: CombatTypes.MeleeDeflectMode = step.deflect_mode
	if mode == CombatTypes.MeleeDeflectMode.NONE:
		return CombatTypes.MeleeDeflectMode.NONE
	if mode == CombatTypes.MeleeDeflectMode.ACTIVE_SHATTER_LIGHT:
		# Step 4 (残月回旋斩): NO windup defense! Only active blade-wheel shatters light projectiles.
		if state == CombatTypes.ActionState.ATTACK_ACTIVE:
			return mode
		return CombatTypes.MeleeDeflectMode.NONE
	if state != CombatTypes.ActionState.ATTACK_WINDUP and state != CombatTypes.ActionState.ATTACK_ACTIVE:
		return CombatTypes.MeleeDeflectMode.NONE
	var ticks_elapsed: int = current_tick - attack_start_tick
	if ticks_elapsed < 0:
		return CombatTypes.MeleeDeflectMode.NONE
	if mode == CombatTypes.MeleeDeflectMode.DEFLECT_DROP:
		if guard_blocked_this_hold:
			return CombatTypes.MeleeDeflectMode.NONE
		return mode if ticks_elapsed < step.deflect_window_ticks else CombatTypes.MeleeDeflectMode.NONE
	# PARRY (Step 1) or PRECISE_PARRY (Step 3)
	if guard_parry_used:
		return CombatTypes.MeleeDeflectMode.NONE
	var win_ticks: int = get_effective_parry_window_ticks() if step.scales_with_parry_bonus else step.deflect_window_ticks
	return mode if ticks_elapsed < win_ticks else CombatTypes.MeleeDeflectMode.NONE

func get_active_melee_deflect_mode(current_tick: int) -> CombatTypes.MeleeDeflectMode:
	if not has_guard_bracer:
		# Without 御镖护腕: bare-blade emergency swat ONLY during tight ATTACK_ACTIVE frames (5t / 83ms),
		# narrow 50 deg arc, knocks projectile down (DEFLECT_DROP) and NEVER reflects!
		if attack_kind != CombatTypes.AttackKind.MELEE or state != CombatTypes.ActionState.ATTACK_ACTIVE:
			return CombatTypes.MeleeDeflectMode.NONE
		if guard_blocked_this_hold:
			return CombatTypes.MeleeDeflectMode.NONE
		return CombatTypes.MeleeDeflectMode.DEFLECT_DROP
	return get_melee_clash_deflect_mode(current_tick)

func is_in_melee_parry_window(current_tick: int) -> bool:
	var mode: CombatTypes.MeleeDeflectMode = get_active_melee_deflect_mode(current_tick)
	return mode == CombatTypes.MeleeDeflectMode.PARRY or mode == CombatTypes.MeleeDeflectMode.PRECISE_PARRY

func is_in_throw_block_window(current_tick: int) -> bool:
	if not has_guard_bracer:
		return false
	if state != CombatTypes.ActionState.ATTACK_WINDUP and state != CombatTypes.ActionState.ATTACK_ACTIVE:
		return false
	if attack_kind != CombatTypes.AttackKind.THROW:
		return false
	if locked_throw_is_charged:
		return false
	if guard_blocked_this_hold:
		return false
	var ticks_elapsed: int = current_tick - attack_start_tick
	var base_w: int = tuning.throw_block_window_ticks if tuning != null else 11
	var eff_w: int = mini(20, base_w + int(env_parry_bonus_ticks / 2) + int(get_buff_parry_bonus_ticks() / 2))
	return ticks_elapsed >= 0 and ticks_elapsed < eff_w

func is_in_perfect_guard_window(current_tick: int) -> bool:
	if is_in_melee_parry_window(current_tick):
		return true
	if state != CombatTypes.ActionState.GUARD:
		return false
	if guard_parry_used:
		return false
	var ticks_held: int = current_tick - guard_start_tick
	return ticks_held >= 0 and ticks_held < get_effective_parry_window_ticks()

func spend_stamina(amount: float, current_tick: int) -> bool:
	if amount <= 0.0:
		return true
	if stamina + 1e-6 < amount:
		return false
	stamina = maxf(0.0, stamina - amount)
	last_stamina_spend_tick = current_tick
	return true

func start_wire_grapple(target_pos: Vector2, current_tick: int, target_y: float = -999.0) -> bool:
	if state == CombatTypes.ActionState.DEAD or state == CombatTypes.ActionState.STAGGER:
		return false
	if not spend_stamina(WIRE_GRAPPLE_STAMINA_COST, current_tick):
		feedback_events.append({"type": &"low_stamina", "actor_id": actor_id, "action": &"grapple", "tick": current_tick})
		return false
	cancel_charge()
	is_wire_holding = false
	wire_hold_ticks = 0
	is_grappling = true
	grapple_start_pos = pos
	grapple_start_y = pos_y
	grapple_target = target_pos
	grapple_target_y = target_y if target_y > -900.0 else pos_y
	var d: Vector2 = target_pos - pos
	dodge_dir = d.normalized() if d.length_squared() > 1e-6 else facing_dir
	facing_dir = dodge_dir
	state = CombatTypes.ActionState.DODGE
	state_start_tick = current_tick
	state_end_tick = current_tick + 48
	is_sprinting = false
	clear_input_buffer()
	feedback_events.append({"type": &"dodge", "actor_id": actor_id, "pos": pos, "dir": dodge_dir, "tick": current_tick})
	feedback_events.append({"type": &"wire_grapple", "actor_id": actor_id, "pos": pos, "target": grapple_target, "tick": current_tick})
	return true

func trigger_smoke_surge(dir: Vector2) -> void:
	smoke_surge_ticks = 9 # 0.15s * 14.7 m/s = ~2.2m snappy free mist slide!
	smoke_surge_dir = dir.normalized() if dir.length_squared() > 1e-6 else facing_dir

func trigger_ice_parry_slide(dir: Vector2) -> void:
	ice_slide_ticks = 8 # ~1.2m crisp recoil skate slide on Frozen Lake perfect parry!
	ice_slide_dir = dir.normalized() if dir.length_squared() > 1e-6 else -facing_dir

func apply_stagger(current_tick: int, custom_ticks: int = -1) -> void:
	if state == CombatTypes.ActionState.DEAD:
		return
	var was_guard := (state == CombatTypes.ActionState.GUARD)
	if was_guard:
		guard_reentry_allowed_tick = current_tick + tuning.get_guard_reentry_ticks()
	cancel_charge()
	reset_melee_combo()
	is_wire_holding = false
	wire_hold_ticks = 0
	is_grappling = false
	smoke_surge_ticks = 0
	state = CombatTypes.ActionState.STAGGER
	state_start_tick = current_tick
	var stag_t: int = custom_ticks if custom_ticks > 0 else tuning.get_melee_stagger_ticks()
	state_end_tick = current_tick + stag_t
	attack_kind = CombatTypes.AttackKind.NONE
	is_sprinting = false
	clear_input_buffer()
	feedback_events.append({"type": &"stagger", "actor_id": actor_id, "pos": pos, "tick": current_tick})

func apply_death(current_tick: int) -> void:
	cancel_charge()
	reset_melee_combo()
	is_wire_holding = false
	wire_hold_ticks = 0
	is_grappling = false
	smoke_surge_ticks = 0
	clear_arena_buff()
	state = CombatTypes.ActionState.DEAD
	state_start_tick = current_tick
	state_end_tick = current_tick
	attack_kind = CombatTypes.AttackKind.NONE
	velocity = Vector2.ZERO
	is_sprinting = false
	clear_input_buffer()

func is_in_substitute_grace(current_tick: int) -> bool:
	return substitute_grace_until_tick >= 0 and current_tick <= substitute_grace_until_tick

## Consumes 1 Substitute Doll (替身木偶) inside the authoritative HitResolver to negate a lethal hit,
## leaving a puff of smoke and blinking safely backward 1.8m with a 0.30s multi-hit grace window.
func consume_substitute_doll(current_tick: int, arena: ArenaGeometry) -> Dictionary:
	if substitute_dolls <= 0:
		return {"triggered": false}
	substitute_dolls -= 1
	var old_pos: Vector2 = pos
	cancel_charge()
	reset_melee_combo()
	is_wire_holding = false
	wire_hold_ticks = 0
	is_grappling = false
	clear_input_buffer()
	var back_dir: Vector2 = -facing_dir if facing_dir.length_squared() > 0.001 else Vector2(0.0, 1.0)
	var desired_pos: Vector2 = old_pos + back_dir * 1.8
	var safe_pos: Vector2 = arena.find_nearest_legal_point(desired_pos, tuning.actor_radius) if arena != null else desired_pos
	pos = safe_pos
	prev_pos = safe_pos
	pos_y = arena.get_ground_height(safe_pos) if arena != null else pos_y
	prev_pos_y = pos_y
	state = CombatTypes.ActionState.FREE
	state_start_tick = current_tick
	state_end_tick = current_tick
	attack_kind = CombatTypes.AttackKind.NONE
	velocity = Vector2.ZERO
	substitute_grace_until_tick = current_tick + 18
	feedback_events.append({
		"type": &"substitute_triggered",
		"actor_id": actor_id,
		"old_pos": old_pos,
		"pos": safe_pos,
		"remaining": substitute_dolls,
		"tick": current_tick,
	})
	return {"triggered": true, "old_pos": old_pos, "new_pos": safe_pos, "remaining": substitute_dolls}

func step_tick(
	raw_cmd: CombatCommand,
	current_tick: int,
	arena: ArenaGeometry,
	other_circles: Array[Dictionary],
	attack_id_allocator: Callable
) -> Dictionary:
	prev_pos = pos
	feedback_events.clear()
	var result: Dictionary = {
		"spawn_projectile": false,
		"melee_started": false,
		"sound_radius": 0.0,
		"sound_kind": &"",
	}

	if state == CombatTypes.ActionState.DEAD:
		velocity = Vector2.ZERO
		return result

	tick_arena_buff()
	_step_slot_recharges()
	var cmd: CombatCommand = raw_cmd.sanitized(facing_dir)

	# 1. Weapon slot switch (1/2/3/4): instant & zero recovery penalty, preserves shared throw cooldown!
	if cmd.switch_weapon_slot >= 0:
		switch_weapon_slot(cmd.switch_weapon_slot, current_tick, true)
	if cmd.weapon_param_delta != 0 and ranged_weapon != null:
		if adjust_weapon_param(cmd.weapon_param_delta, ranged_weapon.weapon_id):
			feedback_events.append({
				"type": &"weapon_param_changed",
				"actor_id": actor_id,
				"weapon_id": ranged_weapon.weapon_id,
				"step": get_weapon_param_step(ranged_weapon.weapon_id),
				"label": WeaponDefinition.format_wheel_param_label(ranged_weapon.weapon_id, get_weapon_param_step(ranged_weapon.weapon_id), is_charging),
				"tick": current_tick,
			})

	# 2. Record buffered edge inputs (dodge > melee > throw > charge)
	_record_input_buffer(cmd, current_tick)

	# 3. Advance timed state transitions
	_advance_state_timers(current_tick, attack_id_allocator, result)

	# 4. Evaluate legal active transitions & Charge-Hold state machine
	_evaluate_transitions(cmd, current_tick, result)

	# 5. Emit projectile/volley on first active tick of THROW
	if state == CombatTypes.ActionState.ATTACK_ACTIVE and attack_kind == CombatTypes.AttackKind.THROW and not throw_spawned_for_swing:
		if ammo > 0 and ranged_weapon != null:
			var desired_shots: int = maxi(1, ranged_weapon.volley_count)
			if locked_throw_is_charged:
				if ranged_weapon.weapon_id == &"split":
					desired_shots = 2
				elif ranged_weapon.weapon_id == &"delay":
					desired_shots = 3
			var ammo_cost: int = mini(ammo, maxi(1, ranged_weapon.volley_count) if locked_throw_overcharged else desired_shots)
			var shots: int = desired_shots if locked_throw_overcharged else ammo_cost
			ammo -= ammo_cost
			if active_weapon_slot >= 0 and active_weapon_slot < slot_ammo.size():
				slot_ammo[active_weapon_slot] = ammo
			if locked_throw_overcharged and active_buff_id == ArenaItemConfig.ITEM_OVERCHARGE:
				active_buff_charges = maxi(0, active_buff_charges - 1)
				if active_buff_charges <= 0:
					clear_arena_buff()
			if locked_throw_is_breaker and active_buff_id == ArenaItemConfig.ITEM_BREAKER:
				active_buff_charges = maxi(0, active_buff_charges - 1)
				if active_buff_charges <= 0:
					clear_arena_buff()
			throw_spawned_for_swing = true
			next_throw_allowed_tick = current_tick + tuning.get_throw_cooldown_ticks()
			current_attack_id = int(attack_id_allocator.call())
			result["spawn_projectile"] = true
			result["attack_id"] = current_attack_id
			result["direction"] = locked_attack_dir
			result["base_aim_dir"] = locked_base_aim_dir
			result["aim_distance"] = locked_aim_distance
			result["aim_world_y"] = locked_aim_world_y
			result["shots_count"] = shots
			result["is_charged"] = locked_throw_is_charged
			result["is_breaker"] = locked_throw_is_breaker
			result["weapon"] = ranged_weapon
			result["curve_dir"] = curve_direction
			result["weapon_param_step"] = get_weapon_param_step(ranged_weapon.weapon_id)
			result["weapon_param_tuned"] = is_weapon_param_tuned(ranged_weapon.weapon_id)
			if ranged_weapon.weapon_id == &"curve" and not is_weapon_param_tuned(&"curve"):
				curve_direction = CombatTypes.CurveDirection.LEFT if curve_direction == CombatTypes.CurveDirection.RIGHT else CombatTypes.CurveDirection.RIGHT
			result["move_dir"] = cmd.move
			result["sound_radius"] = 8.5 if locked_throw_is_charged else 7.0
			result["sound_kind"] = &"attack"
			feedback_events.append({
				"type": &"throw_release",
				"actor_id": actor_id,
				"pos": pos,
				"dir": locked_attack_dir,
				"weapon_id": ranged_weapon.weapon_id,
				"is_charged": locked_throw_is_charged,
				"tick": current_tick,
			})

	# 6. Update facing direction based on state rules
	live_aim_distance = cmd.aim_distance
	live_aim_world_y = cmd.aim_world_y
	_update_facing(cmd)

	# 7. Update sprint, charge slowdown, grapple slide, smoke surge, stamina, & movement
	_update_movement_and_stamina(cmd, current_tick, arena, other_circles, result)

	return result

func _record_input_buffer(cmd: CombatCommand, current_tick: int) -> void:
	if buffered_action != &"" and current_tick > buffered_expire_tick:
		clear_input_buffer()

	var incoming: StringName = &""
	if cmd.dodge_pressed and has_dash_boots and stamina + 1e-6 >= get_effective_dodge_stamina_cost():
		incoming = &"dodge"
	elif cmd.melee_pressed:
		incoming = &"melee"
	elif cmd.melee_charge_pressed and has_charge_seal and stamina >= MELEE_CHARGE_STAMINA_COST:
		incoming = &"melee_charge"
	elif cmd.throw_pressed and ammo > 0:
		incoming = &"throw"
	elif cmd.charge_pressed and has_charge_seal and ammo > 0:
		incoming = &"charge"

	if incoming != &"":
		if _action_priority(incoming) >= _action_priority(buffered_action):
			buffered_action = incoming
			buffered_expire_tick = current_tick + tuning.get_input_buffer_ticks()
			buffered_move = cmd.move
			buffered_aim = cmd.aim
			buffered_aim_distance = cmd.aim_distance
			buffered_aim_world_y = cmd.aim_world_y
			buffered_use_cursor_curve_aim = cmd.use_cursor_curve_aim
			buffered_throw_held = false

func _action_priority(action: StringName) -> int:
	match action:
		&"dodge": return 3
		&"melee": return 2
		&"throw": return 1
		&"charge": return 0
	return -1

func _advance_state_timers(current_tick: int, attack_id_allocator: Callable, result: Dictionary) -> void:
	match state:
		CombatTypes.ActionState.ATTACK_WINDUP:
			if current_tick >= state_end_tick:
				state = CombatTypes.ActionState.ATTACK_ACTIVE
				state_start_tick = current_tick
				if attack_kind == CombatTypes.AttackKind.MELEE:
					var step: MeleeComboStep = get_current_melee_step()
					var act_ticks: int = step.get_active_ticks()
					state_end_tick = current_tick + act_ticks
					current_attack_id = int(attack_id_allocator.call())
					melee_hit_targets.clear()
					if step.lunge_distance > 0.01:
						melee_lunge_ticks_remaining = act_ticks
						melee_lunge_speed = step.lunge_distance / maxf(float(act_ticks) * CombatTypes.TICK_DT, CombatTypes.TICK_DT)
					result["melee_started"] = true
					result["sound_radius"] = 8.5 if melee_combo_step >= 3 else 7.0
					result["sound_kind"] = &"attack"
					feedback_events.append({
						"type": &"melee_active",
						"actor_id": actor_id,
						"pos": pos,
						"dir": locked_attack_dir,
						"combo_step": melee_combo_step,
						"tick": current_tick,
					})
				else:
					state_end_tick = current_tick + tuning.get_throw_active_ticks()
					throw_spawned_for_swing = false
		CombatTypes.ActionState.ATTACK_ACTIVE:
			if current_tick >= state_end_tick:
				state = CombatTypes.ActionState.ATTACK_RECOVERY
				state_start_tick = current_tick
				melee_lunge_ticks_remaining = 0
				melee_lunge_speed = 0.0
				if attack_kind == CombatTypes.AttackKind.MELEE:
					var step_r: MeleeComboStep = get_current_melee_step()
					state_end_tick = current_tick + step_r.get_recovery_ticks()
					if melee_combo_step < 3:
						melee_combo_expire_tick = state_end_tick + tuning.get_melee_chain_grace_ticks()
					else:
						melee_combo_next_step = 0
						melee_combo_expire_tick = -10000
				else:
					state_end_tick = current_tick + tuning.get_throw_recovery_ticks()
		CombatTypes.ActionState.ATTACK_RECOVERY:
			if current_tick >= state_end_tick:
				state = CombatTypes.ActionState.FREE
				state_start_tick = current_tick
				state_end_tick = current_tick
				attack_kind = CombatTypes.AttackKind.NONE
		CombatTypes.ActionState.DODGE:
			if current_tick >= state_end_tick:
				if is_grappling:
					is_grappling = false
					state = CombatTypes.ActionState.FREE
					state_start_tick = current_tick
					state_end_tick = current_tick
				else:
					state = CombatTypes.ActionState.DODGE_RECOVERY
					state_start_tick = current_tick
					state_end_tick = current_tick + tuning.get_dodge_recovery_ticks()
		CombatTypes.ActionState.DODGE_RECOVERY:
			if current_tick >= state_end_tick:
				state = CombatTypes.ActionState.FREE
				state_start_tick = current_tick
				state_end_tick = current_tick
		CombatTypes.ActionState.STAGGER:
			if current_tick >= state_end_tick:
				state = CombatTypes.ActionState.FREE
				state_start_tick = current_tick
				state_end_tick = current_tick

func _evaluate_transitions(cmd: CombatCommand, current_tick: int, result: Dictionary) -> void:
	var has_dodge: bool = cmd.dodge_pressed or (buffered_action == &"dodge" and current_tick <= buffered_expire_tick)
	var has_melee: bool = cmd.melee_pressed or (buffered_action == &"melee" and current_tick <= buffered_expire_tick)
	var has_melee_charge: bool = cmd.melee_charge_pressed or (buffered_action == &"melee_charge" and current_tick <= buffered_expire_tick)
	var has_throw: bool = cmd.throw_pressed or (buffered_action == &"throw" and current_tick <= buffered_expire_tick)
	var has_charge: bool = cmd.charge_pressed or (buffered_action == &"charge" and current_tick <= buffered_expire_tick)

	match state:
		CombatTypes.ActionState.FREE:
			# Priority: dodge > melee > throw > charge (Dodge / Melee / Throw ALWAYS cancel auto-charge!)
			if has_dodge:
				if not has_dash_boots:
					if cmd.dodge_pressed:
						feedback_events.append({"type": &"gear_locked", "actor_id": actor_id, "gear": LoadoutGear.GEAR_DASH, "tick": current_tick})
				else:
					if is_charging or is_melee_charging:
						feedback_events.append({"type": &"charge_cancelled", "actor_id": actor_id, "by": &"dodge", "pos": pos, "tick": current_tick})
					cancel_charge()
					if _try_start_dodge(cmd, current_tick, result):
						return
			if has_melee:
				if is_charging or is_melee_charging:
					feedback_events.append({"type": &"charge_cancelled", "actor_id": actor_id, "by": &"melee", "pos": pos, "tick": current_tick})
				cancel_charge()
				_start_melee(cmd, current_tick)
				return
			if has_throw:
				if is_charging or is_melee_charging:
					feedback_events.append({"type": &"charge_cancelled", "actor_id": actor_id, "by": &"throw", "pos": pos, "tick": current_tick})
				cancel_charge()
				_try_start_throw(cmd, current_tick, false)
				return

			# Zero-hold Katana Iaijutsu ("居合·一闪") auto-charge state machine
			if is_melee_charging:
				if cmd.melee_charge_pressed or cmd.charge_pressed:
					feedback_events.append({"type": &"charge_cancelled", "actor_id": actor_id, "by": &"charge_toggle", "pos": pos, "tick": current_tick})
					cancel_charge()
					clear_input_buffer()
					return
				melee_charge_ticks += 1
				if melee_charge_ticks >= MELEE_CHARGE_REQUIRED_TICKS:
					if not charge_ready_emitted:
						charge_ready_emitted = true
						feedback_events.append({"type": &"charge_ready", "actor_id": actor_id, "pos": pos, "tick": current_tick})
					_try_start_iaijutsu(cmd, current_tick)
					cancel_charge()
				return

			if has_melee_charge:
				if is_charging:
					feedback_events.append({"type": &"charge_cancelled", "actor_id": actor_id, "by": &"melee_charge", "pos": pos, "tick": current_tick})
					cancel_charge()
				if not has_charge_seal:
					clear_input_buffer()
					if cmd.melee_charge_pressed:
						feedback_events.append({"type": &"gear_locked", "actor_id": actor_id, "gear": LoadoutGear.GEAR_CHARGE, "tick": current_tick})
					return
				if stamina + 1e-4 < MELEE_CHARGE_STAMINA_COST:
					clear_input_buffer()
					feedback_events.append({"type": &"low_stamina", "actor_id": actor_id, "action": &"melee_charge", "tick": current_tick})
					return
				clear_input_buffer()
				is_melee_charging = true
				melee_charge_ticks = 1
				charge_ready_emitted = false
				return

			# Zero-hold Q auto-charge state machine: tap Q to begin charging, auto-fires at 100%, tap Q again to cancel!
			if is_charging:
				if cmd.charge_pressed:
					feedback_events.append({"type": &"charge_cancelled", "actor_id": actor_id, "by": &"charge_toggle", "pos": pos, "tick": current_tick})
					cancel_charge()
					clear_input_buffer()
					return
				charge_ticks += 1
				var req_ticks: int = get_charge_required_ticks()
				if charge_ticks >= req_ticks:
					if not charge_ready_emitted:
						charge_ready_emitted = true
						feedback_events.append({"type": &"charge_ready", "actor_id": actor_id, "pos": pos, "tick": current_tick})
					if _try_start_throw(cmd, current_tick, true):
						cancel_charge()
				return

			if has_charge:
				if not has_charge_seal:
					clear_input_buffer()
					if cmd.charge_pressed:
						feedback_events.append({"type": &"gear_locked", "actor_id": actor_id, "gear": LoadoutGear.GEAR_CHARGE, "tick": current_tick})
					return
				if ammo <= 0:
					clear_input_buffer()
					var next_slot_q: int = find_next_ammo_slot()
					if not is_ai and AppSettings.auto_switch_on_empty and next_slot_q >= 0:
						switch_weapon_slot(next_slot_q, current_tick, true)
						return
					feedback_events.append({
						"type": &"no_ammo",
						"actor_id": actor_id,
						"tick": current_tick,
						"has_other_ammo": next_slot_q >= 0,
						"slot_count": weapon_slots.size(),
					})
					return
				clear_input_buffer()
				# Overcharge relic ("满蓄印"): instant 0-charge charged throw on Q!
				if active_buff_id == ArenaItemConfig.ITEM_OVERCHARGE and active_buff_charges > 0:
					_try_start_throw(cmd, current_tick, true, true)
					return
				is_charging = true
				charge_ticks = 1
				charge_ready_emitted = false
				return

		CombatTypes.ActionState.GUARD:
			# Legacy guard state auto-exits immediately under 4-key minimal rules
			cancel_charge()
			state = CombatTypes.ActionState.FREE
			state_start_tick = current_tick
			state_end_tick = current_tick

		CombatTypes.ActionState.ATTACK_RECOVERY:
			cancel_charge()
			var remaining_recovery: int = state_end_tick - current_tick
			if remaining_recovery <= tuning.get_recovery_cancel_ticks():
				if has_dodge:
					if not has_dash_boots:
						if cmd.dodge_pressed:
							feedback_events.append({"type": &"gear_locked", "actor_id": actor_id, "gear": LoadoutGear.GEAR_DASH, "tick": current_tick})
					elif _try_start_dodge(cmd, current_tick, result):
						attack_kind = CombatTypes.AttackKind.NONE
						return
			# Smooth 4-step melee combo chain cancel during recovery (Steps 1->2->3->4)
			if attack_kind == CombatTypes.AttackKind.MELEE and melee_combo_step < 3 and has_melee:
				var cur_step: MeleeComboStep = get_current_melee_step()
				if (current_tick - state_start_tick) >= cur_step.get_chain_cancel_ticks():
					_start_melee(cmd, current_tick)
					return

		CombatTypes.ActionState.DODGE:
			cancel_charge()
			# Wire Grapple may cancel smoothly into Katana Slash on dry land for fluid combos!
			if is_grappling:
				if has_melee:
					is_grappling = false
					_start_melee(cmd, current_tick)
					return

		CombatTypes.ActionState.DODGE_RECOVERY:
			cancel_charge()
			# Option A: Dash preserves active combo chain and allows crisp dash-cancel into next combo step!
			if has_melee and current_tick <= melee_combo_expire_tick and melee_combo_next_step > 0:
				_start_melee(cmd, current_tick)
				return

		_:
			cancel_charge()

func _try_start_dodge(cmd: CombatCommand, current_tick: int, result: Dictionary) -> bool:
	if not spend_stamina(get_effective_dodge_stamina_cost(), current_tick):
		clear_input_buffer()
		feedback_events.append({"type": &"low_stamina", "actor_id": actor_id, "action": &"dodge", "tick": current_tick})
		return false
	var move_vec: Vector2 = cmd.move if cmd.move.length_squared() > 0.0001 else (buffered_move if buffered_action == &"dodge" and buffered_move.length_squared() > 0.0001 else Vector2.ZERO)
	# Dash along current WASD movement direction; if stationary, dash along last facing_dir!
	dodge_dir = move_vec.normalized() if move_vec.length_squared() > 0.0001 else facing_dir.normalized()
	facing_dir = dodge_dir
	var keep_combo: bool = (
		(state == CombatTypes.ActionState.ATTACK_RECOVERY and attack_kind == CombatTypes.AttackKind.MELEE and melee_combo_step < 3)
		or (current_tick <= melee_combo_expire_tick and melee_combo_next_step > 0)
	)
	state = CombatTypes.ActionState.DODGE
	state_start_tick = current_tick
	state_end_tick = current_tick + tuning.get_dodge_ticks()
	melee_lunge_ticks_remaining = 0
	melee_lunge_speed = 0.0
	if keep_combo:
		# Option A: Preserve melee combo step across Right-Click Dash + 0.35s post-dash grace window!
		melee_combo_expire_tick = state_end_tick + tuning.get_dodge_recovery_ticks() + tuning.get_melee_dodge_chain_grace_ticks()
	else:
		reset_melee_combo()
	is_sprinting = false
	is_grappling = false
	clear_input_buffer()
	result["sound_radius"] = maxf(float(result["sound_radius"]), 10.0)
	result["sound_kind"] = &"dodge"
	feedback_events.append({"type": &"dodge", "actor_id": actor_id, "pos": pos, "dir": dodge_dir, "tick": current_tick})
	return true

func _start_guard(cmd: CombatCommand, current_tick: int) -> void:
	state = CombatTypes.ActionState.GUARD
	state_start_tick = current_tick
	state_end_tick = current_tick
	guard_start_tick = current_tick
	guard_parry_used = false
	guard_parry_succeeded_this_hold = false
	guard_blocked_this_hold = false
	guard_parry_group_id = 0
	guard_parry_group_expire_tick = -1
	facing_dir = cmd.aim.normalized()
	is_sprinting = false
	clear_input_buffer()
	feedback_events.append({"type": &"guard_enter", "actor_id": actor_id, "pos": pos, "dir": facing_dir, "tick": current_tick})

func _start_melee(cmd: CombatCommand, current_tick: int) -> void:
	var aim_dir: Vector2 = cmd.aim if cmd.aim.length_squared() > 0.0001 else buffered_aim
	locked_attack_dir = aim_dir.normalized() if aim_dir.length_squared() > 0.0001 else facing_dir
	facing_dir = locked_attack_dir
	if current_tick <= melee_combo_expire_tick and melee_combo_next_step > 0:
		melee_combo_step = clampi(melee_combo_next_step, 0, 3)
	else:
		melee_combo_step = 0
	var step: MeleeComboStep = get_current_melee_step()
	melee_combo_next_step = (melee_combo_step + 1) if melee_combo_step < 3 else 0
	melee_lunge_ticks_remaining = 0
	melee_lunge_speed = 0.0

	state = CombatTypes.ActionState.ATTACK_WINDUP
	state_start_tick = current_tick
	attack_start_tick = current_tick
	state_end_tick = current_tick + step.get_windup_ticks()
	attack_kind = CombatTypes.AttackKind.MELEE
	melee_hit_targets.clear()
	guard_parry_used = false
	guard_parry_succeeded_this_hold = false
	guard_blocked_this_hold = false
	guard_parry_group_id = 0
	guard_parry_group_expire_tick = -1
	is_sprinting = false
	clear_input_buffer()
	feedback_events.append({
		"type": &"melee_windup",
		"actor_id": actor_id,
		"pos": pos,
		"dir": locked_attack_dir,
		"combo_step": melee_combo_step,
		"tick": current_tick,
	})

func _try_start_iaijutsu(cmd: CombatCommand, current_tick: int) -> bool:
	if not spend_stamina(MELEE_CHARGE_STAMINA_COST, current_tick):
		clear_input_buffer()
		feedback_events.append({"type": &"low_stamina", "actor_id": actor_id, "action": &"melee_charge", "tick": current_tick})
		return false
	var aim_dir: Vector2 = cmd.aim if cmd.aim.length_squared() > 0.0001 else buffered_aim
	locked_attack_dir = aim_dir.normalized() if aim_dir.length_squared() > 0.0001 else facing_dir
	facing_dir = locked_attack_dir
	melee_combo_step = MELEE_CHARGE_STEP_INDEX
	melee_combo_next_step = 0
	melee_combo_expire_tick = -10000
	var step: MeleeComboStep = get_current_melee_step()
	melee_lunge_ticks_remaining = 0
	melee_lunge_speed = 0.0

	state = CombatTypes.ActionState.ATTACK_WINDUP
	state_start_tick = current_tick
	attack_start_tick = current_tick
	state_end_tick = current_tick + step.get_windup_ticks()
	attack_kind = CombatTypes.AttackKind.MELEE
	melee_hit_targets.clear()
	guard_parry_used = false
	guard_parry_succeeded_this_hold = false
	guard_blocked_this_hold = false
	guard_parry_group_id = 0
	guard_parry_group_expire_tick = -1
	is_sprinting = false
	clear_input_buffer()
	feedback_events.append({
		"type": &"melee_windup",
		"actor_id": actor_id,
		"pos": pos,
		"dir": locked_attack_dir,
		"combo_step": melee_combo_step,
		"tick": current_tick,
	})
	return true

func _try_start_throw(cmd: CombatCommand, current_tick: int, is_charged: bool = false, from_overcharge_q: bool = false) -> bool:
	if ranged_weapon == null:
		clear_input_buffer()
		feedback_events.append({
			"type": &"no_ranged_weapon",
			"actor_id": actor_id,
			"tick": current_tick,
		})
		return false
	if ammo <= 0:
		clear_input_buffer()
		var next_slot_t: int = find_next_ammo_slot()
		if not is_ai and AppSettings.auto_switch_on_empty and next_slot_t >= 0:
			switch_weapon_slot(next_slot_t, current_tick, true)
			return false
		feedback_events.append({
			"type": &"no_ammo",
			"actor_id": actor_id,
			"tick": current_tick,
			"has_other_ammo": next_slot_t >= 0,
			"slot_count": weapon_slots.size(),
		})
		return false
	var tap_windup: int = tuning.get_tap_throw_windup_ticks()
	var projected_release_tick: int = current_tick + (5 if is_charged else tap_windup)
	if projected_release_tick < next_throw_allowed_tick:
		return false
	var use_buf: bool = (not cmd.throw_pressed and not cmd.charge_pressed and (buffered_action == &"throw" or buffered_action == &"charge"))
	var aim_dir: Vector2 = buffered_aim if use_buf else (cmd.aim if cmd.aim.length_squared() > 0.0001 else facing_dir)
	var aim_dist: float = buffered_aim_distance if use_buf else cmd.aim_distance
	var aim_y: float = buffered_aim_world_y if use_buf else cmd.aim_world_y
	var cursor_curve: bool = buffered_use_cursor_curve_aim if use_buf else cmd.use_cursor_curve_aim
	var base_dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.0001 else facing_dir
	locked_base_aim_dir = base_dir
	locked_aim_distance = aim_dist
	locked_aim_world_y = aim_y
	var use_overcharge: bool = from_overcharge_q and (active_buff_id == ArenaItemConfig.ITEM_OVERCHARGE and active_buff_charges > 0)
	locked_throw_overcharged = use_overcharge
	var eff_charged: bool = is_charged or use_overcharge
	locked_throw_is_charged = eff_charged
	locked_throw_is_breaker = (active_buff_id == ArenaItemConfig.ITEM_BREAKER and active_buff_charges > 0)

	if ranged_weapon != null and ranged_weapon.weapon_id == &"curve" and cursor_curve:
		var eff_w: WeaponDefinition = ranged_weapon
		if eff_charged:
			eff_w = ranged_weapon.duplicate() as WeaponDefinition
			eff_w.curve_angular_speed_deg = 185.0
			eff_w.curve_duration_sec = 0.78
		elif is_weapon_param_tuned(&"curve"):
			eff_w = ranged_weapon.duplicate() as WeaponDefinition
			eff_w.curve_angular_speed_deg = absf(WeaponDefinition.get_wheel_param_value(&"curve", get_weapon_param_step(&"curve")))
		locked_attack_dir = ProjectileSystem.compute_curve_launch_dir(
			base_dir,
			aim_dist,
			curve_direction,
			eff_w,
			tuning.projectile_spawn_offset
		)
	else:
		locked_attack_dir = base_dir

	facing_dir = base_dir
	reset_melee_combo()
	state = CombatTypes.ActionState.ATTACK_WINDUP
	state_start_tick = current_tick
	attack_start_tick = current_tick
	var windup: int = 5 if eff_charged else tuning.get_tap_throw_windup_ticks()
	state_end_tick = current_tick + windup
	attack_kind = CombatTypes.AttackKind.THROW
	throw_spawned_for_swing = false
	guard_parry_used = false
	guard_parry_succeeded_this_hold = false
	guard_blocked_this_hold = false
	guard_parry_group_id = 0
	guard_parry_group_expire_tick = -1
	is_sprinting = false
	clear_input_buffer()
	feedback_events.append({"type": &"throw_windup", "actor_id": actor_id, "pos": pos, "dir": locked_attack_dir, "is_charged": eff_charged, "weapon_id": ranged_weapon.weapon_id if ranged_weapon != null else &"straight", "tick": current_tick})
	if eff_charged:
		feedback_events.append({"type": &"charged_throw", "actor_id": actor_id, "weapon_id": ranged_weapon.weapon_id if ranged_weapon != null else &"straight", "overcharged": use_overcharge, "pos": pos, "tick": current_tick})
	return true

func _update_facing(cmd: CombatCommand) -> void:
	match state:
		CombatTypes.ActionState.FREE, CombatTypes.ActionState.DODGE_RECOVERY:
			if cmd.aim.length_squared() > 0.0001:
				facing_dir = cmd.aim.normalized()
		CombatTypes.ActionState.GUARD:
			if cmd.aim.length_squared() > 0.0001:
				var target_dir: Vector2 = cmd.aim.normalized()
				var max_step: float = deg_to_rad(tuning.guard_turn_rate_deg) * CombatTypes.TICK_DT
				var angle_diff: float = facing_dir.angle_to(target_dir)
				if absf(angle_diff) <= max_step:
					facing_dir = target_dir
				else:
					facing_dir = facing_dir.rotated(signf(angle_diff) * max_step).normalized()
		CombatTypes.ActionState.ATTACK_WINDUP, CombatTypes.ActionState.ATTACK_ACTIVE, CombatTypes.ActionState.ATTACK_RECOVERY:
			facing_dir = locked_attack_dir
		_:
			pass

func _update_movement_and_stamina(
	cmd: CombatCommand,
	current_tick: int,
	arena: ArenaGeometry,
	other_circles: Array[Dictionary],
	result: Dictionary
) -> void:
	is_sprinting = false
	var target_vel: Vector2 = Vector2.ZERO
	var did_melee_lunge: bool = false

	match state:
		CombatTypes.ActionState.FREE:
			var wants_move: bool = cmd.move.length_squared() > 0.0001
			var active_charge: bool = is_actively_charging()
			var speed: float = tuning.move_speed * (0.55 if active_charge else tuning.speed_mult_free)
			target_vel = cmd.move * speed if wants_move else Vector2.ZERO

			if not active_charge and (current_tick - last_stamina_spend_tick) >= tuning.get_regen_delay_ticks():
				stamina = minf(tuning.max_stamina, stamina + tuning.stamina_regen_per_sec * CombatTypes.TICK_DT)

			if wants_move:
				var move_sound: float = 5.0
				if move_sound > float(result["sound_radius"]):
					result["sound_radius"] = move_sound
					result["sound_kind"] = &"move"

		CombatTypes.ActionState.ATTACK_WINDUP:
			var w_mult: float = get_current_melee_step().speed_mult_windup if attack_kind == CombatTypes.AttackKind.MELEE else tuning.speed_mult_windup
			target_vel = cmd.move * (tuning.move_speed * w_mult)
		CombatTypes.ActionState.ATTACK_ACTIVE:
			if attack_kind == CombatTypes.AttackKind.MELEE:
				var a_step: MeleeComboStep = get_current_melee_step()
				target_vel = cmd.move * (tuning.move_speed * a_step.speed_mult_active)
				if melee_lunge_ticks_remaining > 0:
					target_vel += locked_attack_dir * melee_lunge_speed
					melee_lunge_ticks_remaining -= 1
					did_melee_lunge = true
			else:
				target_vel = cmd.move * (tuning.move_speed * tuning.speed_mult_active)
		CombatTypes.ActionState.ATTACK_RECOVERY:
			var r_mult: float = get_current_melee_step().speed_mult_recovery if attack_kind == CombatTypes.AttackKind.MELEE else tuning.speed_mult_recovery
			target_vel = cmd.move * (tuning.move_speed * r_mult)
		CombatTypes.ActionState.GUARD:
			target_vel = cmd.move * (tuning.move_speed * tuning.speed_mult_guard)
		CombatTypes.ActionState.DODGE:
			if is_grappling:
				var to_g: Vector2 = grapple_target - pos
				if to_g.length() <= 0.68:
					is_grappling = false
					state = CombatTypes.ActionState.FREE
					state_start_tick = current_tick
					state_end_tick = current_tick
					next_throw_allowed_tick = current_tick
					target_vel = Vector2.ZERO
				else:
					dodge_dir = to_g.normalized()
					target_vel = dodge_dir * grapple_speed
			else:
				var ice_dodge_mult: float = 1.20 if on_ice_surface else 1.0
				target_vel = dodge_dir * (tuning.get_dodge_speed() * ice_dodge_mult)
		CombatTypes.ActionState.DODGE_RECOVERY:
			target_vel = cmd.move * (tuning.move_speed * tuning.speed_mult_dodge_recovery)
		CombatTypes.ActionState.STAGGER, CombatTypes.ActionState.DEAD:
			target_vel = Vector2.ZERO

	# Free 2.2m mist shadow-slide from charged Smoke Kunai!
	if smoke_surge_ticks > 0 and state != CombatTypes.ActionState.STAGGER and state != CombatTypes.ActionState.DEAD:
		smoke_surge_ticks -= 1
		target_vel = smoke_surge_dir * 14.7
	elif ice_slide_ticks > 0 and state != CombatTypes.ActionState.STAGGER and state != CombatTypes.ActionState.DEAD:
		ice_slide_ticks -= 1
		target_vel = ice_slide_dir * 9.0

	var wind_mult: float = 1.0
	if env_wind_dir.length_squared() > 0.01 and target_vel.length_squared() > 0.01:
		if target_vel.normalized().dot(env_wind_dir) > 0.25:
			wind_mult = 1.15
	var total_speed_mult: float = env_speed_mult * get_buff_move_mult() * wind_mult
	if state != CombatTypes.ActionState.DODGE and state != CombatTypes.ActionState.STAGGER and state != CombatTypes.ActionState.DEAD:
		target_vel *= total_speed_mult

	if state == CombatTypes.ActionState.DODGE or state == CombatTypes.ActionState.STAGGER or state == CombatTypes.ActionState.DEAD or smoke_surge_ticks > 0 or ice_slide_ticks > 0 or did_melee_lunge:
		velocity = target_vel
	else:
		on_ice_surface = arena.is_point_on_ice(pos)
		var base_accel_ticks: float = maxf(1.0, tuning.move_accel_time * float(CombatTypes.TICK_RATE))
		# Low-friction smooth ice skating inertia on Frozen Lake (instant traction returns on snow-rock islands!)
		var accel_ticks: float = base_accel_ticks * 4.4 if on_ice_surface else base_accel_ticks
		var max_dv: float = (tuning.sprint_speed * maxf(1.0, total_speed_mult) / accel_ticks)
		var dv: Vector2 = target_vel - velocity
		if dv.length() <= max_dv:
			velocity = target_vel
		else:
			velocity += dv.normalized() * max_dv

	var delta: Vector2 = velocity * CombatTypes.TICK_DT
	prev_pos_y = pos_y
	if delta.length_squared() > 1e-10:
		var before_p: Vector2 = pos
		# Aerial Wire Grapple glides cleanly over lotus ponds AND up/down elevation cliffs!
		pos = arena.move_circle_slide(pos, delta, tuning.actor_radius, other_circles, is_grappling, actor_id, is_grappling)
		# Stop wire grapple cleanly if blocked against a solid wall, and always resolve onto dry shore if grapple ends!
		if is_grappling and pos.distance_to(before_p) < delta.length() * 0.25:
			is_grappling = false
			state = CombatTypes.ActionState.FREE
			state_start_tick = current_tick
			state_end_tick = current_tick
			pos = arena.resolve_circle_position(pos, tuning.actor_radius, other_circles, false, actor_id)
	else:
		pos = arena.resolve_circle_position(pos, tuning.actor_radius, other_circles, is_grappling, actor_id)

	if not is_grappling and arena.is_point_in_water(pos, tuning.actor_radius):
		pos = arena.resolve_circle_position(pos, tuning.actor_radius, other_circles, false, actor_id)

	if arena.has_elevation():
		var g_y: float = arena.get_ground_height(pos)
		if is_grappling:
			var total_d: float = maxf(0.1, grapple_start_pos.distance_to(grapple_target))
			var prog: float = clampf(1.0 - pos.distance_to(grapple_target) / total_d, 0.0, 1.0)
			var arc_y: float = lerpf(grapple_start_y, grapple_target_y, prog) + sin(prog * PI) * 0.65
			pos_y = maxf(g_y, arc_y)
		else:
			pos_y = g_y
	else:
		pos_y = 0.0

	if velocity.length_squared() > 0.01:
		var right := Vector2(-facing_dir.y, facing_dir.x)
		var fwd_comp: float = velocity.dot(facing_dir) / tuning.move_speed
		var right_comp: float = velocity.dot(right) / tuning.move_speed
		move_dir_local = Vector2(right_comp, fwd_comp)
	else:
		move_dir_local = Vector2.ZERO
