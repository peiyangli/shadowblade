class_name MapTriggerRuntime
extends RefCounted

## Deterministic 60Hz L1 Event-Condition-Action (ECA) trigger runtime for custom maps.
## Driven inside MatchController.step_tick() so all obstacle toggles, teleports, banners,
## wind overrides, and hazard strikes stay 100% fair to Player & AI and reset cleanly per round.

var triggers: Array[Dictionary] = []
var initial_vars: Dictionary = {}
var vars: Dictionary = {}

# Per-round runtime tracking
var _fired_counts: Dictionary = {}          # trigger_idx -> int
var _last_fire_tick: Dictionary = {}        # trigger_idx -> int
var _zone_occupants: Dictionary = {}        # zone_id -> Dictionary[actor_id, true]
var _pending_hazards: Array[Dictionary] = [] # { "zone_id", "fire_tick", "source_label" }
var _round_started_fired: bool = false

func setup_from_map(map_def: MapDefinition) -> void:
	triggers.clear()
	initial_vars.clear()
	if map_def != null:
		for t: Dictionary in map_def.map_triggers:
			triggers.append(t.duplicate(true))
		initial_vars = map_def.custom_vars.duplicate(true)
	reset_for_round()

func reset_for_round() -> void:
	vars = initial_vars.duplicate(true)
	_fired_counts.clear()
	_last_fire_tick.clear()
	_zone_occupants.clear()
	_pending_hazards.clear()
	_round_started_fired = false

func has_triggers() -> bool:
	return not triggers.is_empty()

func get_var(key: String, default_val: Variant = null) -> Variant:
	return vars.get(key, default_val)

func set_var(key: String, val: Variant, mc: MatchController = null, active_tick: int = 0) -> void:
	var old_val: Variant = vars.get(key, null)
	vars[key] = val
	if mc != null and old_val != val:
		_dispatch_event(&"on_var_changed", {"var_name": key, "value": val}, mc, active_tick)

func notify_puzzle_target_hit(target_id: StringName, weapon_id: StringName, mc: MatchController, active_tick: int, extra_feedback: Array[Dictionary] = []) -> void:
	if triggers.is_empty() or mc == null:
		return
	_dispatch_event(&"on_puzzle_target_hit", {"target_id": target_id, "weapon_id": weapon_id}, mc, active_tick, extra_feedback)

func step_tick(mc: MatchController, active_tick: int, tick_events: Array[CombatEvent], extra_feedback: Array[Dictionary]) -> void:
	if triggers.is_empty() and _pending_hazards.is_empty():
		return

	# 1. Fire on_round_start once on active_tick == 1
	if not _round_started_fired and active_tick == 1:
		_round_started_fired = true
		_dispatch_event(&"on_round_start", {}, mc, active_tick, extra_feedback)

	# 2. Periodic interval triggers
	for i in range(triggers.size()):
		var t: Dictionary = triggers[i]
		if not bool(t.get("enabled", true)):
			continue
		var ev: Dictionary = t.get("event", {})
		if StringName(String(ev.get("type", ""))) == &"on_tick_interval":
			var interval: int = maxi(1, int(ev.get("interval_ticks", 60)))
			var offset: int = maxi(0, int(ev.get("offset_ticks", 0)))
			if active_tick >= offset and ((active_tick - offset) % interval) == 0:
				_try_execute_trigger(i, t, {"active_tick": active_tick}, mc, active_tick, extra_feedback)

	# 3. Zone enter / exit detection (Player & AI identically!)
	if mc.arena != null and not mc.arena.trigger_zones.is_empty():
		for tz: ArenaGeometry.TriggerZone in mc.arena.trigger_zones:
			var prev_occ: Dictionary = _zone_occupants.get(tz.id, {})
			var cur_occ: Dictionary = {}
			for a: NinjaController in mc.actors:
				if a != null and a.is_alive() and tz.contains_point(a.pos, 0.0):
					cur_occ[a.actor_id] = true
					if not prev_occ.has(a.actor_id):
						_dispatch_event(&"on_actor_enter_zone", {"zone_id": tz.id, "actor": a, "actor_id": a.actor_id}, mc, active_tick, extra_feedback)
			for prev_aid_v: Variant in prev_occ.keys():
				var prev_aid: int = int(prev_aid_v)
				if not cur_occ.has(prev_aid):
					_dispatch_event(&"on_actor_exit_zone", {"zone_id": tz.id, "actor_id": prev_aid}, mc, active_tick, extra_feedback)
			_zone_occupants[tz.id] = cur_occ

	# 4. Breakable wall / kill events emitted during this tick
	for cev: CombatEvent in tick_events:
		if cev == null:
			continue
		if cev.outcome == CombatTypes.HitOutcome.LETHAL:
			_dispatch_event(&"on_actor_killed", {"actor_id": cev.target_id, "killer_id": cev.source_id}, mc, active_tick, extra_feedback)
		elif cev.extra_tag == &"shoji_break":
			_dispatch_event(&"on_breakable_destroyed", {"obstacle_id": cev.weapon_id}, mc, active_tick, extra_feedback)

	# 5. Resolve pending telegraphed hazard strikes fairly through unified kill event stream
	var keep_hazards: Array[Dictionary] = []
	for hz: Dictionary in _pending_hazards:
		if active_tick < int(hz.get("fire_tick", 0)):
			keep_hazards.append(hz)
			continue
		var zid: StringName = StringName(String(hz.get("zone_id", "")))
		var tz: ArenaGeometry.TriggerZone = mc.arena.get_trigger_zone(zid) if mc.arena != null else null
		if tz != null:
			for a: NinjaController in mc.actors:
				if a != null and a.is_alive() and tz.contains_point(a.pos, 0.0):
					a.apply_death(mc.sim_tick)
					var k_ev := CombatEvent.new()
					k_ev.tick = mc.sim_tick
					k_ev.round_id = mc.round_id
					k_ev.attack_id = mc.allocate_attack_id()
					k_ev.source_id = 0
					k_ev.target_id = a.actor_id
					k_ev.weapon_id = &"map_hazard"
					k_ev.outcome = CombatTypes.HitOutcome.LETHAL
					k_ev.contact_point = a.pos
					k_ev.extra_tag = &"map_hazard"
					tick_events.append(k_ev)
					extra_feedback.append({
						"kind": &"map_hazard_strike",
						"zone_id": zid,
						"pos": a.pos,
						"label": String(hz.get("label", "机关致命")),
					})
	_pending_hazards = keep_hazards

func _dispatch_event(ev_type: StringName, ctx: Dictionary, mc: MatchController, active_tick: int, extra_feedback: Array[Dictionary] = []) -> void:
	for i in range(triggers.size()):
		var t: Dictionary = triggers[i]
		if not bool(t.get("enabled", true)):
			continue
		var ev: Dictionary = t.get("event", {})
		if StringName(String(ev.get("type", ""))) != ev_type:
			continue
		if ev_type == &"on_actor_enter_zone" or ev_type == &"on_actor_exit_zone":
			var req_z: StringName = StringName(String(ev.get("zone_id", "")))
			if req_z != &"" and req_z != ctx.get("zone_id", &""):
				continue
		elif ev_type == &"on_breakable_destroyed":
			var req_o: StringName = StringName(String(ev.get("obstacle_id", "")))
			if req_o != &"" and req_o != ctx.get("obstacle_id", &""):
				continue
		elif ev_type == &"on_var_changed":
			var req_v: String = String(ev.get("var_name", ""))
			if not req_v.is_empty() and req_v != String(ctx.get("var_name", "")):
				continue
		elif ev_type == &"on_puzzle_target_hit":
			var req_t: StringName = StringName(String(ev.get("target_id", "")))
			if req_t != &"" and req_t != ctx.get("target_id", &""):
				continue
			var req_w: StringName = StringName(String(ev.get("weapon_id", "")))
			if req_w != &"" and req_w != ctx.get("weapon_id", &""):
				continue
		_try_execute_trigger(i, t, ctx, mc, active_tick, extra_feedback)

func _try_execute_trigger(idx: int, t: Dictionary, ctx: Dictionary, mc: MatchController, active_tick: int, extra_feedback: Array[Dictionary]) -> void:
	var fired: int = int(_fired_counts.get(idx, 0))
	if bool(t.get("once", false)) and fired >= 1:
		return
	var cd: int = maxi(0, int(t.get("cooldown_ticks", 0)))
	if cd > 0 and _last_fire_tick.has(idx):
		if active_tick - int(_last_fire_tick[idx]) < cd:
			return
	if not _check_conditions(t.get("conditions", []), ctx, mc, active_tick):
		return

	_fired_counts[idx] = fired + 1
	_last_fire_tick[idx] = active_tick

	var actions: Array = t.get("actions", [])
	for act_v: Variant in actions:
		if act_v is Dictionary:
			_execute_action(act_v as Dictionary, ctx, mc, active_tick, extra_feedback)

func _check_conditions(conds: Array, ctx: Dictionary, mc: MatchController, active_tick: int) -> bool:
	for cv: Variant in conds:
		if not (cv is Dictionary):
			continue
		var c: Dictionary = cv as Dictionary
		var ctype: StringName = StringName(String(c.get("type", "")))
		match ctype:
			&"var_compare":
				var k: String = String(c.get("var_name", ""))
				var op: String = String(c.get("op", "=="))
				var cur_v: Variant = vars.get(k, 0)
				var tgt_v: Variant = c.get("value", 0)
				if not _eval_compare(cur_v, op, tgt_v):
					return false
			&"tick_range":
				var min_t: int = int(c.get("min_tick", 0))
				var max_t: int = int(c.get("max_tick", 9999999))
				if active_tick < min_t or active_tick > max_t:
					return false
			&"actor_team":
				var actor: NinjaController = ctx.get("actor", null) as NinjaController
				if actor == null or actor.team_id != int(c.get("team_id", 1)):
					return false
			&"alive_count":
				var alive_n: int = 0
				for a: NinjaController in mc.actors:
					if a != null and a.is_alive():
						alive_n += 1
				if not _eval_compare(alive_n, String(c.get("op", ">=")), int(c.get("value", 1))):
					return false
	return true

func _eval_compare(a: Variant, op: String, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		var fa: float = float(a)
		var fb: float = float(b)
		match op:
			"==": return is_equal_approx(fa, fb)
			"!=": return not is_equal_approx(fa, fb)
			">": return fa > fb
			">=": return fa >= fb
			"<": return fa < fb
			"<=": return fa <= fb
			_: return false
	match op:
		"==": return a == b
		"!=": return a != b
		_: return false

func _execute_action(act: Dictionary, ctx: Dictionary, mc: MatchController, active_tick: int, extra_feedback: Array[Dictionary]) -> void:
	var atype: StringName = StringName(String(act.get("type", "")))
	match atype:
		&"set_obstacle_active":
			var oid: StringName = StringName(String(act.get("obstacle_id", "")))
			var on_flag: bool = bool(act.get("active", true))
			if mc.arena != null and oid != &"":
				mc.arena.set_obstacle_active(oid, on_flag)
				extra_feedback.append({
					"kind": &"map_obstacle_toggled",
					"obstacle_id": oid,
					"active": on_flag,
				})
		&"set_var":
			var k: String = String(act.get("var_name", ""))
			if not k.is_empty():
				set_var(k, act.get("value", 0), mc, active_tick)
		&"add_var":
			var k2: String = String(act.get("var_name", ""))
			if not k2.is_empty():
				var cur_num: float = float(vars.get(k2, 0.0))
				set_var(k2, cur_num + float(act.get("delta", 1.0)), mc, active_tick)
		&"toggle_wind":
			if mc.arena != null:
				var w_on: bool = bool(act.get("active", true))
				var w_dir: Vector2 = act.get("dir", Vector2(0.0, 1.0)) as Vector2
				mc.arena.set_wind_override(w_on, w_dir)
		&"teleport_actor":
			var target_actor: NinjaController = ctx.get("actor", null) as NinjaController
			if target_actor != null and target_actor.is_alive() and mc.arena != null:
				var dest: Vector2 = act.get("target_pos", Vector2.ZERO) as Vector2
				var safe_dest: Vector2 = mc.arena.find_nearest_legal_point(dest, mc.tuning.actor_radius)
				target_actor.pos = safe_dest
				target_actor.pos_y = mc.arena.get_ground_height(safe_dest)
				extra_feedback.append({
					"kind": &"map_actor_teleported",
					"actor_id": target_actor.actor_id,
					"pos": safe_dest,
				})
		&"show_banner":
			extra_feedback.append({
				"kind": &"map_banner",
				"text": String(act.get("text", "")),
			})
		&"hazard_strike":
			var zid: StringName = StringName(String(act.get("zone_id", "")))
			var delay_t: int = maxi(0, int(act.get("telegraph_ticks", 90)))
			if zid != &"":
				_pending_hazards.append({
					"zone_id": zid,
					"fire_tick": active_tick + delay_t,
					"label": String(act.get("label", "机关致命")),
				})
				extra_feedback.append({
					"kind": &"map_hazard_telegraph",
					"zone_id": zid,
					"telegraph_ticks": delay_t,
				})
