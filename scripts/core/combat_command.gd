class_name CombatCommand
extends RefCounted

## Unified per-tick input command interface shared by Player and AI controllers.

var move: Vector2 = Vector2.ZERO
var aim: Vector2 = Vector2(0.0, 1.0)
var aim_distance: float = 6.0
var aim_world_pos: Vector2 = Vector2.ZERO
var aim_world_y: float = 0.0
var has_aim_world_pos: bool = false
var use_cursor_curve_aim: bool = false
var sprint_held: bool = false
var guard_held: bool = false
var melee_pressed: bool = false
var melee_charge_pressed: bool = false
var throw_pressed: bool = false
var throw_held: bool = false
var throw_released: bool = false
var charge_pressed: bool = false
var dodge_pressed: bool = false
var curve_toggle_pressed: bool = false
var switch_weapon_slot: int = -1 # -1 = keep current slot; 0..3 = switch to weapon slot 1..4
var weapon_param_delta: int = 0  # +1 / -1 scroll-wheel live parameter step for tunable shurikens
var interact_pressed: bool = false # F key / RPG context interaction (talk, collect, checkpoint)

func reset() -> void:
	move = Vector2.ZERO
	aim_distance = 6.0
	aim_world_pos = Vector2.ZERO
	aim_world_y = 0.0
	has_aim_world_pos = false
	use_cursor_curve_aim = false
	sprint_held = false
	guard_held = false
	melee_pressed = false
	melee_charge_pressed = false
	throw_pressed = false
	throw_held = false
	throw_released = false
	charge_pressed = false
	dodge_pressed = false
	curve_toggle_pressed = false
	switch_weapon_slot = -1
	weapon_param_delta = 0
	interact_pressed = false

func clone() -> CombatCommand:
	var copy := CombatCommand.new()
	copy.move = move
	copy.aim = aim
	copy.aim_distance = aim_distance
	copy.aim_world_pos = aim_world_pos
	copy.aim_world_y = aim_world_y
	copy.has_aim_world_pos = has_aim_world_pos
	copy.use_cursor_curve_aim = use_cursor_curve_aim
	copy.sprint_held = sprint_held
	copy.guard_held = guard_held
	copy.melee_pressed = melee_pressed
	copy.melee_charge_pressed = melee_charge_pressed
	copy.throw_pressed = throw_pressed
	copy.throw_held = throw_held
	copy.throw_released = throw_released
	copy.charge_pressed = charge_pressed
	copy.dodge_pressed = dodge_pressed
	copy.curve_toggle_pressed = curve_toggle_pressed
	copy.switch_weapon_slot = switch_weapon_slot
	copy.weapon_param_delta = weapon_param_delta
	copy.interact_pressed = interact_pressed
	return copy

func sanitized(fallback_aim: Vector2 = Vector2(0.0, 1.0)) -> CombatCommand:
	var c := clone()
	if c.move.length_squared() > 1.0:
		c.move = c.move.normalized()
	elif c.move.length_squared() > 0.0001:
		c.move = c.move.normalized()
	else:
		c.move = Vector2.ZERO

	if c.aim.length_squared() > 0.0001:
		c.aim = c.aim.normalized()
	else:
		c.aim = fallback_aim.normalized() if fallback_aim.length_squared() > 0.0001 else Vector2(0.0, 1.0)
	c.aim_distance = clampf(c.aim_distance, 0.5, 32.0)
	return c
