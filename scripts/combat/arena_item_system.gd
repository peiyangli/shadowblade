class_name ArenaItemSystem
extends RefCounted

## Authoritative 60Hz arena random relic system ("残月降符").
## Uses equidistant mid-line anchors, 3.0s ground telegraphs, fair conflict resolution,
## and zero violation of one-hit-kill or AI symmetry rules.

enum ItemState {
	TELEGRAPH = 0,
	ACTIVE = 1,
	GONE = 2,
}

class ArenaItemData:
	var item_uid: int = 0
	var item_id: StringName = &""
	var pos: Vector2 = Vector2.ZERO
	var anchor_label: String = ""
	var state: ItemState = ItemState.TELEGRAPH
	var telegraph_start_tick: int = 0
	var ready_tick: int = 0
	var expire_tick: int = 0
	var alive: bool = true

var enabled: bool = false
var config: ArenaItemConfig
var items: Array[ArenaItemData] = []
var next_spawn_active_tick: int = 600
var _next_uid: int = 1
var _last_item_id: StringName = &""
var _last_anchor_idx: int = -1

func setup(p_config: ArenaItemConfig = null, p_enabled: bool = false) -> void:
	config = p_config if p_config != null else ArenaItemConfig.load_default()
	enabled = p_enabled
	reset_for_round()

func reset_for_round() -> void:
	items.clear()
	_next_uid = 1
	_last_item_id = &""
	_last_anchor_idx = -1
	if config == null:
		config = ArenaItemConfig.load_default()
	next_spawn_active_tick = config.get_first_telegraph_ticks()

func clear_all() -> void:
	items.clear()

func get_primary_visible_item() -> ArenaItemData:
	for it: ArenaItemData in items:
		if it.alive and (it.state == ItemState.TELEGRAPH or it.state == ItemState.ACTIVE):
			return it
	return null

## Spawns an item directly at a chosen location (used by tests & deterministic scenarios).
func spawn_item_direct(
	item_id: StringName,
	pos: Vector2,
	sim_tick: int,
	instant_ready: bool = false,
	anchor_label: String = "中央祭坛"
) -> ArenaItemData:
	if config == null:
		config = ArenaItemConfig.load_default()
	var it := ArenaItemData.new()
	it.item_uid = _next_uid
	_next_uid += 1
	it.item_id = item_id
	it.pos = pos
	it.anchor_label = anchor_label
	it.telegraph_start_tick = sim_tick
	if instant_ready:
		it.state = ItemState.ACTIVE
		it.ready_tick = sim_tick
		it.expire_tick = sim_tick + config.get_lifetime_ticks()
	else:
		it.state = ItemState.TELEGRAPH
		it.ready_tick = sim_tick + config.get_telegraph_ticks()
		it.expire_tick = it.ready_tick + config.get_lifetime_ticks()
	it.alive = true
	items.append(it)
	return it

## Advances telegraph countdowns, materialization, fair pickup resolution, expiry, and scheduled spawns.
func step_tick(
	active_tick: int,
	sim_tick: int,
	actors: Array[NinjaController],
	arena: ArenaGeometry,
	proj_sys: ProjectileSystem,
	rng: RandomNumberGenerator,
	altar_active: bool
) -> Array[Dictionary]:
	var feedback: Array[Dictionary] = []
	if config == null:
		config = ArenaItemConfig.load_default()

	# 1. Clear unpicked items when final 15s central altar contest begins
	if altar_active and config.clear_on_altar_start:
		if not items.is_empty():
			for it: ArenaItemData in items:
				if it.alive:
					it.alive = false
					it.state = ItemState.GONE
					feedback.append({
						"type": &"item_expired",
						"item_id": it.item_id,
						"pos": it.pos,
						"tick": sim_tick,
					})
			items.clear()
		return feedback

	# 2. Update existing items (telegraph -> active -> pickup / expire)
	var kept: Array[ArenaItemData] = []
	for it: ArenaItemData in items:
		if not it.alive:
			continue
		if it.state == ItemState.TELEGRAPH:
			if sim_tick >= it.ready_tick:
				it.state = ItemState.ACTIVE
				feedback.append({
					"type": &"item_ready",
					"item_uid": it.item_uid,
					"item_id": it.item_id,
					"pos": it.pos,
					"anchor_label": it.anchor_label,
					"tick": sim_tick,
				})
			kept.append(it)
			continue

		if it.state == ItemState.ACTIVE:
			var winner: NinjaController = _find_pickup_winner(it, actors, arena)
			if winner != null:
				it.alive = false
				it.state = ItemState.GONE
				_apply_item_effect(it, winner, sim_tick, proj_sys)
				next_spawn_active_tick = active_tick + config.get_respawn_interval_ticks()
				feedback.append({
					"type": &"item_picked",
					"item_uid": it.item_uid,
					"item_id": it.item_id,
					"actor_id": winner.actor_id,
					"pos": it.pos,
					"anchor_label": it.anchor_label,
					"tick": sim_tick,
				})
				continue

			if sim_tick >= it.expire_tick:
				it.alive = false
				it.state = ItemState.GONE
				next_spawn_active_tick = active_tick + config.get_respawn_interval_ticks()
				feedback.append({
					"type": &"item_expired",
					"item_uid": it.item_uid,
					"item_id": it.item_id,
					"pos": it.pos,
					"tick": sim_tick,
				})
				continue

			kept.append(it)
	items = kept

	# 3. Spawn next scheduled telegraph if enabled & arena is clear (max 1 active item at a time)
	if enabled and items.is_empty() and not altar_active:
		if active_tick >= next_spawn_active_tick and active_tick <= config.get_stop_spawn_ticks():
			var anchor: Dictionary = _choose_fair_anchor(actors, arena, rng)
			var chosen_id: StringName = _choose_random_item_id(rng)
			var spawned := spawn_item_direct(chosen_id, anchor["pos"], sim_tick, false, String(anchor["label"]))
			feedback.append({
				"type": &"item_telegraph",
				"item_uid": spawned.item_uid,
				"item_id": spawned.item_id,
				"pos": spawned.pos,
				"anchor_label": spawned.anchor_label,
				"tick": sim_tick,
			})

	return feedback

func _find_pickup_winner(
	it: ArenaItemData,
	actors: Array[NinjaController],
	arena: ArenaGeometry
) -> NinjaController:
	var best_actor: NinjaController = null
	var max_r_sq: float = config.pickup_radius * config.pickup_radius + 1e-5
	var best_d_sq: float = max_r_sq
	for a: NinjaController in actors:
		if not a.is_alive():
			continue
		var d_sq: float = a.pos.distance_squared_to(it.pos)
		if d_sq > max_r_sq:
			continue
		if arena.is_segment_blocked(a.pos, it.pos, 0.02):
			continue
		if best_actor == null or d_sq < best_d_sq - 1e-6 or (absf(d_sq - best_d_sq) <= 1e-6 and a.actor_id < best_actor.actor_id):
			best_actor = a
			best_d_sq = d_sq
	return best_actor

func _apply_item_effect(
	it: ArenaItemData,
	actor: NinjaController,
	sim_tick: int,
	proj_sys: ProjectileSystem
) -> void:
	var meta: Dictionary = config.get_item_meta(it.item_id)
	match it.item_id:
		ArenaItemConfig.ITEM_SPRING:
			# Instant full stamina + full ammo across all equipped weapon slots + clear cooldowns + recall dropped pickups
			actor.stamina = actor.tuning.max_stamina
			actor.last_stamina_spend_tick = -10000
			var refilled_map: Dictionary = actor.refill_all_ammo()
			if proj_sys != null and not refilled_map.is_empty():
				for w_id_k in refilled_map.keys():
					var need_k: int = int(refilled_map[w_id_k])
					var cleared: int = 0
					for pk: ProjectileSystem.PickupData in proj_sys.pickups:
						if cleared >= need_k:
							break
						if pk.alive and pk.weapon_id == w_id_k:
							pk.alive = false
							cleared += 1
				proj_sys.prune_dead()
			actor.next_throw_allowed_tick = sim_tick
			actor.guard_reentry_allowed_tick = sim_tick
		ArenaItemConfig.ITEM_INK_JAR:
			# Instant 3.4m fair Ink Domain (both sides share mist boost!) + free 2.2m mist shadow-slide
			if proj_sys != null:
				proj_sys.spawn_smoke_cloud(
					it.pos,
					config.ink_jar_start_radius,
					config.ink_jar_radius,
					CombatTypes.sec_to_ticks(config.ink_jar_duration_sec),
					sim_tick,
					actor.actor_id,
					config.ink_jar_speed_mult,
					config.ink_jar_parry_bonus_ticks
				)
			var slide_dir: Vector2 = actor.velocity.normalized() if actor.velocity.length_squared() > 0.05 else actor.facing_dir
			actor.trigger_smoke_surge(slide_dir)
		_:
			# Duration / charge-based shrine relic (replaces previous duration buff cleanly)
			actor.apply_arena_buff(
				it.item_id,
				int(meta["duration_ticks"]),
				int(meta["charges"]),
				config
			)

func _choose_fair_anchor(
	actors: Array[NinjaController],
	arena: ArenaGeometry,
	rng: RandomNumberGenerator
) -> Dictionary:
	var anchors: Array[Dictionary] = arena.item_spawn_points
	if anchors.is_empty():
		return {"pos": Vector2.ZERO, "label": "中央祭坛"}

	var alive_actors: Array[NinjaController] = []
	for a: NinjaController in actors:
		if a.is_alive():
			alive_actors.append(a)

	var fair_indices: Array[int] = []
	var fallback_idx: int = 0
	var fallback_score: float = 1e9

	for i in range(anchors.size()):
		var pt: Vector2 = anchors[i]["pos"]
		if arena.is_point_inside_solid(pt, 0.35):
			continue
		var min_d: float = 999.0
		var max_d: float = 0.0
		for a: NinjaController in alive_actors:
			var d: float = a.pos.distance_to(pt)
			min_d = minf(min_d, d)
			max_d = maxf(max_d, d)
		var diff: float = (max_d - min_d) if alive_actors.size() >= 2 else 0.0
		var score: float = diff + (5.0 if min_d < config.min_dist_from_actor else 0.0)
		if score < fallback_score:
			fallback_score = score
			fallback_idx = i
		if min_d >= config.min_dist_from_actor and diff <= config.max_dist_diff_between_actors:
			fair_indices.append(i)

	var pool: Array[int] = fair_indices
	if pool.size() > 1 and _last_anchor_idx >= 0 and pool.has(_last_anchor_idx):
		var filtered: Array[int] = []
		for idx: int in pool:
			if idx != _last_anchor_idx:
				filtered.append(idx)
		if not filtered.is_empty():
			pool = filtered

	var chosen_idx: int = fallback_idx
	if not pool.is_empty():
		var r_idx: int = rng.randi() % pool.size() if rng != null else 0
		chosen_idx = pool[r_idx]
	_last_anchor_idx = chosen_idx
	return anchors[chosen_idx]

func _choose_random_item_id(rng: RandomNumberGenerator) -> StringName:
	var pool: Array[StringName] = []
	for iid: StringName in ArenaItemConfig.ALL_ITEM_IDS:
		if iid != _last_item_id:
			pool.append(iid)
	if pool.is_empty():
		pool = ArenaItemConfig.ALL_ITEM_IDS.duplicate()
	var pick_idx: int = rng.randi() % pool.size() if rng != null else 0
	var chosen: StringName = pool[pick_idx]
	_last_item_id = chosen
	return chosen
