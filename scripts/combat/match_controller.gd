class_name MatchController
extends RefCounted

## Central 60Hz authoritative match & combat loop controller.
## Drives Ready -> Active -> RoundResult -> MatchResult, unified tick order,
## central altar contest (45-60s), score tracking, event ring buffer, and clean resets.

signal phase_changed(new_phase: CombatTypes.MatchPhase)
signal round_started(round_id: int)
signal round_ended(summary: Dictionary)
signal match_ended(summary: Dictionary)
signal combat_event_emitted(ev: CombatEvent)
signal feedback_emitted(fb: Dictionary)

var tuning: CombatTuning
var build_config: BuildConfig
var item_config: ArenaItemConfig
var map_def: MapDefinition
var arena: ArenaGeometry
var proj_sys: ProjectileSystem
var hit_resolver: HitResolver
var item_sys: ArenaItemSystem
var vision_sys: VisionSystem
var trigger_runtime: MapTriggerRuntime
var arena_items_enabled: bool = false
var fog_of_war_enabled: bool = false

var weapons: Dictionary = {} # StringName -> WeaponDefinition
var actors: Array[NinjaController] = []
var player_actor: NinjaController
var ai_actor: NinjaController

var phase: CombatTypes.MatchPhase = CombatTypes.MatchPhase.MENU
var sim_tick: int = 0
var round_id: int = 1
var phase_tick: int = 0
var active_tick: int = 0

var player_weapon_id: StringName = &"straight"
var ai_weapon_id: StringName = &"ricochet"
var player_build: ActorBuild = ActorBuild.create_empty(0)
var ai_build: ActorBuild = ActorBuild.create_empty(0)

var player_score: int = 0
var ai_score: int = 0
var player_altar_ticks: int = 0
var ai_altar_ticks: int = 0

# Multi-actor / Faction / Asymmetric / FFA authoritative state (fully compatible with 1v1!)
var match_config: MatchModeConfig = null
var is_ffa_mode: bool = false
var friendly_fire_enabled: bool = false
var team_scores: Dictionary = {}        # party_id (team_id or actor_id in FFA) -> int
var party_altar_ticks: Dictionary = {}  # party_id -> int
var max_rounds_override: int = -1

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var match_seed: int = 1337
var _next_attack_id: int = 1

# Optional Novice Quest / Story Trial & Free Training Dojo controls (default OFF -> 100% standard 1v1 duel!)
var quest_mode_active: bool = false
var adventure_mode_active: bool = false
var quest_allow_round_end: bool = false
var quest_disable_timeout: bool = false
var rounds_to_win_override: int = -1
var training_mode_active: bool = false
var training_infinite_ammo: bool = false
var training_auto_stamina: bool = false
var perfect_guard_ticks_override: int = -1
var melee_enabled: bool = true

# Event ring buffer (last 600 ticks / events)
var event_history: Array[CombatEvent] = []
const MAX_EVENT_HISTORY: int = 600

# Match statistics
var stats: Dictionary = {}
var last_round_summary: Dictionary = {}
var player_round_death_cause: String = ""

# Sound stimulus queue for AI hearing this tick: [{ "source_id": int, "pos": Vector2, "radius": float, "kind": StringName, "tick": int }]
var tick_sound_events: Array[Dictionary] = []

func _init() -> void:
	tuning = CombatTuning.new()
	build_config = BuildConfig.load_default()
	item_config = ArenaItemConfig.load_default()
	map_def = MapDefinition.new()
	arena = ArenaGeometry.new()
	proj_sys = ProjectileSystem.new()
	hit_resolver = HitResolver.new()
	item_sys = ArenaItemSystem.new()
	vision_sys = VisionSystem.new()
	trigger_runtime = MapTriggerRuntime.new()
	_load_default_weapons()

func load_resources(
	p_tuning: CombatTuning = null,
	p_map: MapDefinition = null,
	p_weapons: Dictionary = {}
) -> void:
	if p_tuning != null:
		tuning = p_tuning
	if p_map != null:
		map_def = p_map
	if not p_weapons.is_empty():
		weapons = p_weapons
	else:
		_load_default_weapons()

	arena.load_from_map(map_def)
	trigger_runtime.setup_from_map(map_def)
	proj_sys.setup(tuning)
	hit_resolver.setup(tuning)

func _load_default_weapons() -> void:
	weapons = {
		&"katana": WeaponDefinition.create_default(&"katana"),
	}
	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		var path := "res://data/weapons/%s.tres" % String(wid)
		if ResourceLoader.exists(path):
			weapons[wid] = load(path)
		else:
			weapons[wid] = WeaponDefinition.create_default(wid)

func get_weapon(weapon_id: StringName) -> WeaponDefinition:
	if weapons.has(weapon_id):
		return weapons[weapon_id]
	return weapons[&"straight"]

func start_match(
	p_player_weapon: StringName = &"straight",
	p_ai_weapon: StringName = &"ricochet",
	p_seed: int = 1337,
	p_player_build: ActorBuild = null,
	p_ai_build: ActorBuild = null,
	p_items_enabled: bool = false,
	p_parry_ticks_override: int = -1,
	p_melee_enabled: bool = true,
	p_fog_of_war_enabled: bool = false,
	p_fog_mode: StringName = &"standard"
) -> void:
	player_weapon_id = p_player_weapon
	ai_weapon_id = p_ai_weapon
	match_seed = p_seed
	arena_items_enabled = p_items_enabled
	fog_of_war_enabled = p_fog_of_war_enabled and (p_fog_mode != &"off")
	quest_mode_active = false
	adventure_mode_active = false
	quest_allow_round_end = false
	quest_disable_timeout = false
	training_mode_active = false
	training_infinite_ammo = false
	training_auto_stamina = false
	rounds_to_win_override = -1
	max_rounds_override = -1
	match_config = null
	is_ffa_mode = false
	friendly_fire_enabled = false
	perfect_guard_ticks_override = p_parry_ticks_override
	melee_enabled = p_melee_enabled
	rng.seed = match_seed
	sim_tick = 0
	round_id = 1
	player_score = 0
	ai_score = 0
	team_scores = {1: 0, 2: 0}
	party_altar_ticks = {1: 0, 2: 0}
	_next_attack_id = 1
	event_history.clear()
	last_round_summary.clear()
	_reset_match_stats()

	if build_config == null:
		build_config = BuildConfig.load_default()
	if item_config == null:
		item_config = ArenaItemConfig.load_default()
	player_build = p_player_build.duplicate_build() if p_player_build != null else ActorBuild.create_empty(0)
	player_build.sanitize(build_config)
	ai_build = p_ai_build.duplicate_build() if p_ai_build != null else ActorBuild.create_empty(0)
	ai_build.sanitize(build_config)

	arena.load_from_map(map_def)
	trigger_runtime.setup_from_map(map_def)
	var eff_base_tuning: CombatTuning = tuning.duplicate() as CombatTuning
	if perfect_guard_ticks_override > 0:
		eff_base_tuning.perfect_guard_ticks = perfect_guard_ticks_override
	proj_sys.setup(eff_base_tuning, false)
	hit_resolver.setup(eff_base_tuning, false)
	item_sys.setup(item_config, arena_items_enabled)
	vision_sys.setup(fog_of_war_enabled, arena, match_seed, p_fog_mode)

	var p_baked: Dictionary = player_build.bake_for_actor(eff_base_tuning, get_weapon(player_weapon_id), build_config)
	player_actor = NinjaController.new()
	player_actor.setup(1, "无名之影", false, p_baked["tuning"], p_baked["weapon"], get_weapon(&"katana"), player_build, p_baked["modifiers"])
	player_actor.team_id = 1

	var a_baked: Dictionary = ai_build.bake_for_actor(eff_base_tuning, get_weapon(ai_weapon_id), build_config)
	ai_actor = NinjaController.new()
	ai_actor.setup(2, "赤牙", true, a_baked["tuning"], a_baked["weapon"], get_weapon(&"katana"), ai_build, a_baked["modifiers"])
	ai_actor.team_id = 2

	actors = [player_actor, ai_actor]
	start_round(1)

## Starts a multi-actor Team Battle, Asymmetric Faction Battle, or Free-For-All Skirmish (2 to 6 actors).
func start_custom_match(config: MatchModeConfig, p_seed: int = 1337) -> void:
	if config == null or config.slots.size() < 2:
		start_match(&"straight", &"ricochet", p_seed)
		return
	match_config = config.duplicate_config()
	match_config.reassign_actor_ids()
	is_ffa_mode = match_config.is_ffa
	friendly_fire_enabled = match_config.friendly_fire
	fog_of_war_enabled = match_config.fog_of_war_enabled and (match_config.fog_of_war_mode != &"off")
	arena_items_enabled = match_config.items_enabled
	perfect_guard_ticks_override = match_config.parry_ticks_override
	melee_enabled = match_config.melee_enabled
	rounds_to_win_override = match_config.rounds_to_win
	max_rounds_override = match_config.max_rounds
	quest_mode_active = false
	adventure_mode_active = false
	quest_allow_round_end = false
	quest_disable_timeout = false
	training_mode_active = false
	training_infinite_ammo = false
	training_auto_stamina = false
	match_seed = p_seed
	rng.seed = match_seed
	sim_tick = 0
	round_id = 1
	player_score = 0
	ai_score = 0
	_next_attack_id = 1
	event_history.clear()
	last_round_summary.clear()

	if build_config == null:
		build_config = BuildConfig.load_default()
	if item_config == null:
		item_config = ArenaItemConfig.load_default()

	arena.load_from_map(map_def)
	trigger_runtime.setup_from_map(map_def)
	var eff_base_tuning: CombatTuning = tuning.duplicate() as CombatTuning
	if perfect_guard_ticks_override > 0:
		eff_base_tuning.perfect_guard_ticks = perfect_guard_ticks_override
	proj_sys.setup(eff_base_tuning, friendly_fire_enabled)
	hit_resolver.setup(eff_base_tuning, friendly_fire_enabled)
	item_sys.setup(item_config, arena_items_enabled)
	vision_sys.setup(fog_of_war_enabled, arena, match_seed, match_config.fog_of_war_mode)

	actors.clear()
	player_actor = null
	ai_actor = null
	team_scores.clear()
	party_altar_ticks.clear()
	stats.clear()

	for slot: MatchModeConfig.ActorSlot in match_config.slots:
		var s_build: ActorBuild = slot.build.duplicate_build() if slot.build != null else ActorBuild.create_empty(0)
		s_build.sanitize(build_config)
		var base_w_defs: Array[WeaponDefinition] = []
		for wid_sl: StringName in slot.get_weapon_loadout():
			base_w_defs.append(get_weapon(wid_sl))
		var baked: Dictionary = s_build.bake_for_actor_loadout(eff_base_tuning, base_w_defs, build_config)
		var act := NinjaController.new()
		act.setup(
			slot.actor_id,
			slot.get_resolved_name(),
			slot.is_ai,
			baked["tuning"],
			baked["weapon"],
			get_weapon(&"katana"),
			s_build,
			baked["modifiers"]
		)
		act.setup_weapon_loadout(baked["weapons"], 0)
		act.setup_gear_loadout(slot.get_gear_loadout())
		act.team_id = 0 if is_ffa_mode else slot.team_id
		actors.append(act)
		stats[act.actor_id] = _make_empty_actor_stats()
		var pid: int = get_actor_party_id(act)
		if not team_scores.has(pid):
			team_scores[pid] = 0
		if not party_altar_ticks.has(pid):
			party_altar_ticks[pid] = 0
		if not slot.is_ai and player_actor == null:
			player_actor = act
			player_weapon_id = slot.weapon_id
			player_build = s_build

	var p_team_id: int = player_actor.team_id if player_actor != null else 1
	for act_e: NinjaController in actors:
		if act_e != null and act_e.is_ai and ai_actor == null and (is_ffa_mode or act_e.team_id != p_team_id):
			ai_actor = act_e
			ai_weapon_id = act_e.ranged_weapon.weapon_id if act_e.ranged_weapon != null else &"straight"
			ai_build = act_e.build
			break

	if player_actor == null and not actors.is_empty():
		player_actor = actors[0]
		player_weapon_id = player_actor.ranged_weapon.weapon_id
		player_build = player_actor.build
	if ai_actor == null and actors.size() >= 2:
		ai_actor = actors[1]
		ai_weapon_id = ai_actor.ranged_weapon.weapon_id
		ai_build = ai_actor.build

	start_round(1)

func is_multi_actor_match() -> bool:
	if match_config == null:
		return false
	if actors.size() > 2 or is_ffa_mode:
		return true
	if player_actor != null and player_actor.team_id != 1:
		return true
	if ai_actor != null and ai_actor.team_id != 2:
		return true
	return false

func get_actor_party_id(a: NinjaController) -> int:
	if a == null:
		return 0
	return a.actor_id if is_ffa_mode else a.team_id

func is_same_party_id(actor_id_a: int, actor_id_b: int) -> bool:
	if actor_id_a <= 0 or actor_id_b <= 0:
		return false
	if actor_id_a == actor_id_b:
		return true
	if is_ffa_mode:
		return false
	var a: NinjaController = get_actor_by_id(actor_id_a)
	var b: NinjaController = get_actor_by_id(actor_id_b)
	if a == null or b == null:
		return false
	return a.team_id > 0 and a.team_id == b.team_id

func get_actor_by_id(aid: int) -> NinjaController:
	for a: NinjaController in actors:
		if a != null and a.actor_id == aid:
			return a
	return null

func get_actor_display_name(aid: int) -> String:
	var a: NinjaController = get_actor_by_id(aid)
	if a != null and not a.display_name.is_empty():
		return a.display_name
	return "无名之影" if aid == 1 else ("赤牙" if aid == 2 else "忍者%d" % aid)

func get_party_display_name(party_id: int) -> String:
	if party_id <= 0:
		return "平局"
	if is_ffa_mode:
		return FactionPalette.get_party_badge_label(party_id, true, get_actor_display_name(party_id))
	if not is_multi_actor_match():
		if party_id == 1:
			return get_actor_display_name(1)
		if party_id == 2:
			return get_actor_display_name(2)
	return FactionPalette.get_team_display_with_num(party_id)

func get_player_party_id() -> int:
	if player_actor == null:
		return 1
	return get_actor_party_id(player_actor)

func get_alive_parties() -> Array[int]:
	var alive: Array[int] = []
	for a: NinjaController in actors:
		if a != null and a.is_alive():
			var pid: int = get_actor_party_id(a)
			if not (pid in alive):
				alive.append(pid)
	alive.sort()
	return alive

func get_party_alive_count(party_id: int) -> int:
	var c: int = 0
	for a: NinjaController in actors:
		if a != null and a.is_alive() and get_actor_party_id(a) == party_id:
			c += 1
	return c

func get_party_total_count(party_id: int) -> int:
	var c: int = 0
	for a: NinjaController in actors:
		if a != null and get_actor_party_id(a) == party_id:
			c += 1
	return c

func get_all_party_ids() -> Array[int]:
	var out: Array[int] = []
	for a: NinjaController in actors:
		if a == null:
			continue
		var pid: int = get_actor_party_id(a)
		if not (pid in out):
			out.append(pid)
	out.sort()
	return out

func get_current_ready_ticks() -> int:
	if round_id >= 2 and not quest_mode_active:
		return tuning.get_round2_ready_ticks()
	return tuning.get_ready_ticks()

## Allows players to skip remaining ROUND_RESULT banner wait after 0.65s (39 ticks) for snappy rematch flow!
func try_skip_round_result() -> bool:
	if phase != CombatTypes.MatchPhase.ROUND_RESULT:
		return false
	if phase_tick < 39:
		return false
	phase_tick = tuning.get_round_result_ticks()
	return true

func start_round(p_round_id: int) -> void:
	round_id = p_round_id
	phase = CombatTypes.MatchPhase.READY
	phase_tick = 0
	active_tick = 0
	player_round_death_cause = ""
	player_altar_ticks = 0
	ai_altar_ticks = 0
	for pid in party_altar_ticks.keys():
		party_altar_ticks[pid] = 0
	proj_sys.clear_all()
	item_sys.reset_for_round()
	arena.reset_round_state()
	trigger_runtime.reset_for_round()
	vision_sys.reset_for_round(arena)
	tick_sound_events.clear()

	if is_multi_actor_match():
		var spawn_map: Dictionary = map_def.get_multi_spawn_slots(match_config, round_id, arena)
		for a: NinjaController in actors:
			var sp_d: Dictionary = spawn_map.get(a.actor_id, {"pos": map_def.spawn_b, "face": Vector2(0.0, -1.0)})
			var sp_pos: Vector2 = sp_d["pos"]
			a.reset_for_round(sp_pos, sp_d["face"], sim_tick, arena.get_ground_height(sp_pos))
	else:
		# Odd rounds: Player at South (spawn_b), AI at North (spawn_a). Even rounds swap!
		var swap_sides: bool = (round_id % 2) == 0
		var p_spawn: Vector2 = map_def.spawn_a if swap_sides else map_def.spawn_b
		var a_spawn: Vector2 = map_def.spawn_b if swap_sides else map_def.spawn_a
		var p_face: Vector2 = (a_spawn - p_spawn).normalized()
		var a_face: Vector2 = (p_spawn - a_spawn).normalized()

		if player_actor != null:
			player_actor.reset_for_round(p_spawn, p_face, sim_tick, arena.get_ground_height(p_spawn))
		if ai_actor != null:
			ai_actor.reset_for_round(a_spawn, a_face, sim_tick, arena.get_ground_height(a_spawn))

	vision_sys.step_tick(sim_tick, actors, arena, proj_sys, [], is_ffa_mode, get_player_party_id())
	round_started.emit(round_id)
	phase_changed.emit(phase)

## Initializes a 60Hz Novice Quest / Story Trial stage reusing the exact same combat systems.
func start_quest_stage(
	p_map: MapDefinition,
	p_player_weapon: StringName,
	p_player_pos: Vector2,
	p_player_face: Vector2,
	p_seed: int = 2026,
	p_items_enabled: bool = false,
	p_allow_round_end: bool = false,
	p_rounds_to_win: int = -1,
	p_player_ammo_override: int = -1
) -> void:
	if p_map != null:
		map_def = p_map
	player_weapon_id = p_player_weapon
	ai_weapon_id = &"straight"
	match_seed = p_seed
	arena_items_enabled = p_items_enabled
	fog_of_war_enabled = false
	quest_mode_active = true
	adventure_mode_active = false
	quest_allow_round_end = p_allow_round_end
	quest_disable_timeout = not p_allow_round_end
	rounds_to_win_override = p_rounds_to_win
	rng.seed = match_seed
	sim_tick = 0
	round_id = 1
	player_score = 0
	ai_score = 0
	player_altar_ticks = 0
	ai_altar_ticks = 0
	_next_attack_id = 1
	event_history.clear()
	last_round_summary.clear()
	_reset_match_stats()

	if build_config == null:
		build_config = BuildConfig.load_default()
	if item_config == null:
		item_config = ArenaItemConfig.load_default()
	player_build = ActorBuild.create_empty(0)
	ai_build = ActorBuild.create_empty(0)

	arena.load_from_map(map_def)
	trigger_runtime.setup_from_map(map_def)
	proj_sys.setup(tuning)
	proj_sys.clear_all()
	hit_resolver.setup(tuning)
	item_sys.setup(item_config, arena_items_enabled)
	item_sys.reset_for_round()
	arena.reset_round_state()
	vision_sys.setup(false, arena, match_seed)
	tick_sound_events.clear()

	var p_baked: Dictionary = player_build.bake_for_actor(tuning, get_weapon(player_weapon_id), build_config)
	player_actor = NinjaController.new()
	player_actor.setup(1, "无名之影", false, p_baked["tuning"], p_baked["weapon"], get_weapon(&"katana"), player_build, p_baked["modifiers"])
	player_actor.team_id = 1
	player_actor.reset_for_round(p_player_pos, p_player_face, 0, arena.get_ground_height(p_player_pos))
	if p_player_ammo_override >= 0:
		player_actor.ammo = mini(player_actor.ranged_weapon.max_ammo, p_player_ammo_override)

	ai_actor = null
	actors = [player_actor]
	phase = CombatTypes.MatchPhase.READY if p_allow_round_end else CombatTypes.MatchPhase.ACTIVE
	phase_tick = 0
	active_tick = 0
	round_started.emit(round_id)
	phase_changed.emit(phase)

## Adds an ally, enemy, or 60Hz straw training dummy into the active quest stage.
func add_quest_actor(
	p_actor_id: int,
	p_name: String,
	p_team_id: int,
	p_weapon_id: StringName,
	p_pos: Vector2,
	p_face: Vector2,
	p_is_dummy: bool = false
) -> NinjaController:
	var b := ActorBuild.create_empty(0)
	var baked: Dictionary = b.bake_for_actor(tuning, get_weapon(p_weapon_id), build_config)
	var act := NinjaController.new()
	act.setup(p_actor_id, p_name, true, baked["tuning"], baked["weapon"], get_weapon(&"katana"), b, baked["modifiers"])
	act.team_id = p_team_id
	act.is_dummy = p_is_dummy
	act.reset_for_round(p_pos, p_face, sim_tick, arena.get_ground_height(p_pos))
	actors.append(act)
	if p_team_id == 2 and ai_actor == null:
		ai_actor = act
		ai_weapon_id = p_weapon_id
	if not stats.has(p_actor_id):
		stats[p_actor_id] = _make_empty_actor_stats()
	return act

## Initializes a continuous 60Hz RPG Adventure stage (no round timer, no altar, katana-only start optional,
## substitute doll auto-negation, dynamic weapon/gear unlocking, and instant checkpoint respawn).
func start_adventure_stage(p_map: MapDefinition, p_seed: int = 4096) -> void:
	if p_map != null:
		map_def = p_map
	var cfg: Dictionary = map_def.adventure_config if map_def != null else {}
	var start_weapons_raw: Array = cfg.get("start_weapons", [])
	var start_weapons: Array[StringName] = []
	for wv: Variant in start_weapons_raw:
		var wid: StringName = StringName(String(wv))
		if wid != &"" and weapons.has(wid):
			start_weapons.append(wid)
	var first_wid: StringName = start_weapons[0] if not start_weapons.is_empty() else &"straight"
	var spawn_pos: Vector2 = map_def.spawn_a if map_def != null else Vector2.ZERO
	start_quest_stage(map_def, first_wid, spawn_pos, Vector2(0.0, -1.0), p_seed, false, false, -1, -1)
	adventure_mode_active = true
	if player_actor != null:
		if start_weapons.is_empty():
			player_actor.setup_weapon_loadout([], 0)
		else:
			var defs: Array[WeaponDefinition] = []
			for wid: StringName in start_weapons:
				defs.append(get_weapon(wid))
			player_actor.setup_weapon_loadout(defs, 0)
		var start_gear_raw: Array = cfg.get("start_gear", [])
		var gear_ids: Array[StringName] = []
		for gv: Variant in start_gear_raw:
			var gid: StringName = StringName(String(gv))
			if gid != &"":
				gear_ids.append(gid)
		player_actor.setup_gear_loadout(gear_ids)
		player_actor.substitute_dolls = maxi(0, int(cfg.get("start_substitutes", 1)))
		player_actor.substitute_grace_until_tick = -1

## Grants a shuriken art to the player during RPG adventure mode (adds to slots 1..4 if room, or equips it).
func grant_player_weapon(p_weapon_id: StringName) -> bool:
	if player_actor == null or not weapons.has(p_weapon_id):
		return false
	if player_actor.find_weapon_slot_by_id(p_weapon_id) >= 0:
		return false
	var w_def: WeaponDefinition = get_weapon(p_weapon_id)
	var next_list: Array[WeaponDefinition] = player_actor.weapon_slots.duplicate()
	if next_list.size() < AppSettings.MAX_WEAPON_SLOTS:
		next_list.append(w_def)
		player_actor.setup_weapon_loadout(next_list, next_list.size() - 1)
	else:
		next_list[player_actor.active_weapon_slot] = w_def
		player_actor.setup_weapon_loadout(next_list, player_actor.active_weapon_slot)
	player_weapon_id = p_weapon_id
	return true

## Grants a ninja gear ability (guard_bracer / dash_boots / charge_seal) to the player in RPG mode.
func grant_player_gear(p_gear_id: StringName) -> bool:
	if player_actor == null:
		return false
	var cur: Array[StringName] = player_actor.get_gear_ids()
	if p_gear_id in cur:
		return false
	cur.append(p_gear_id)
	player_actor.setup_gear_loadout(cur)
	return true

## Respawns the player cleanly at an RPG checkpoint without resetting world/quest progress.
func respawn_player_at(p_pos: Vector2, p_face: Vector2 = Vector2(0.0, -1.0)) -> void:
	if player_actor == null or arena == null:
		return
	var safe_p: Vector2 = arena.find_nearest_legal_point(p_pos, tuning.actor_radius)
	var saved_weapons: Array[WeaponDefinition] = player_actor.weapon_slots.duplicate()
	var saved_slot: int = player_actor.active_weapon_slot
	var saved_subs: int = player_actor.substitute_dolls
	player_actor.reset_for_round(safe_p, p_face, sim_tick, arena.get_ground_height(safe_p))
	player_actor.setup_weapon_loadout(saved_weapons, saved_slot)
	player_actor.substitute_dolls = saved_subs
	player_actor.substitute_grace_until_tick = sim_tick + 30

## Hot-swaps the player's ranged weapon during a quest step cleanly without leaving stale projectiles.
func swap_player_weapon(p_weapon_id: StringName, ammo_override: int = -1) -> void:
	if player_actor == null:
		return
	player_weapon_id = p_weapon_id
	var b: ActorBuild = player_build if player_build != null else ActorBuild.create_empty(0)
	var baked: Dictionary = b.bake_for_actor(tuning, get_weapon(p_weapon_id), build_config)
	player_actor.tuning = baked["tuning"]
	player_actor.setup_weapon_loadout([baked["weapon"]], 0)
	if ammo_override >= 0:
		player_actor.ammo = ammo_override
		if not player_actor.slot_ammo.is_empty():
			player_actor.slot_ammo[0] = ammo_override
	player_actor.cancel_charge()
	player_actor.is_wire_holding = false
	player_actor.wire_hold_ticks = 0

## Hot-swaps the player's entire 1..4 weapon loadout (used by Training Dojo & multi-knife setups).
func swap_player_loadout(p_weapon_ids: Array[StringName], p_active_slot: int = 0) -> void:
	if player_actor == null:
		return
	var clean_ids: Array[StringName] = AppSettings.sanitize_weapon_loadout(p_weapon_ids, player_weapon_id)
	var b: ActorBuild = player_build if player_build != null else ActorBuild.create_empty(0)
	var base_defs: Array[WeaponDefinition] = []
	for wid: StringName in clean_ids:
		base_defs.append(get_weapon(wid))
	var baked: Dictionary = b.bake_for_actor_loadout(tuning, base_defs, build_config)
	player_actor.tuning = baked["tuning"]
	player_actor.setup_weapon_loadout(baked["weapons"], clampi(p_active_slot, 0, clean_ids.size() - 1))
	player_weapon_id = player_actor.ranged_weapon.weapon_id if player_actor.ranged_weapon != null else clean_ids[0]
	player_actor.cancel_charge()
	player_actor.is_wire_holding = false
	player_actor.wire_hold_ticks = 0

## Directly jumps into ACTIVE phase (convenience for headless deterministic tests).
func force_active_phase() -> void:
	phase = CombatTypes.MatchPhase.ACTIVE
	phase_tick = 0
	active_tick = 0
	phase_changed.emit(phase)

func allocate_attack_id() -> int:
	var aid: int = _next_attack_id
	_next_attack_id += 1
	return aid

## Advances the entire match simulation by exactly one 60Hz tick.
## commands_by_actor_id: Dictionary[int, CombatCommand]
func step_tick(commands_by_actor_id: Dictionary) -> Array[CombatEvent]:
	var tick_events: Array[CombatEvent] = []
	tick_sound_events.clear()
	sim_tick += 1

	match phase:
		CombatTypes.MatchPhase.READY:
			phase_tick += 1
			if phase_tick >= get_current_ready_ticks():
				phase = CombatTypes.MatchPhase.ACTIVE
				phase_tick = 0
				active_tick = 0
				phase_changed.emit(phase)
			return tick_events

		CombatTypes.MatchPhase.ROUND_RESULT:
			phase_tick += 1
			if phase_tick >= tuning.get_round_result_ticks():
				if _is_match_decided():
					phase = CombatTypes.MatchPhase.MATCH_RESULT
					phase_tick = 0
					var msum: Dictionary = build_match_summary()
					match_ended.emit(msum)
					phase_changed.emit(phase)
				else:
					start_round(round_id + 1)
			return tick_events

		CombatTypes.MatchPhase.ACTIVE:
			pass

		_:
			return tick_events

	active_tick += 1

	# 1. Advance actor states & movement (handling Wire reel & Split mid-air second-click first!)
	var pending_throws: Array[Dictionary] = []
	var extra_feedback: Array[Dictionary] = []
	var w_st: Dictionary = arena.get_wind_state(active_tick)
	var active_wind_dir: Vector2 = w_st["dir"] if w_st["phase"] == &"active" else Vector2.ZERO
	var alive_circles: Array[Dictionary] = []
	var actor_circle_idx: Dictionary = {}
	for act_c: NinjaController in actors:
		if act_c != null and act_c.is_alive():
			actor_circle_idx[act_c.actor_id] = alive_circles.size()
			alive_circles.append({"id": act_c.actor_id, "pos": act_c.pos, "radius": tuning.actor_radius})

	for a: NinjaController in actors:
		var raw_cmd: CombatCommand = commands_by_actor_id.get(a.actor_id, CombatCommand.new())
		var cmd: CombatCommand = raw_cmd.clone()
		var target_wpos: Vector2 = cmd.aim_world_pos if cmd.has_aim_world_pos else (a.pos + cmd.aim.normalized() * cmd.aim_distance)
		proj_sys.update_hovering_delay_aim(a.actor_id, target_wpos)

		# Independent E / Q & mid-air 2nd-click routing:
		# - Wire outbound: E or Q triggers early reel (Standard wire) or early grapple (Charged wire).
		# - Delay / Split active: E triggers detonation/dash!
		# - Otherwise: E -> normal throw_pressed; Q -> auto-charge charge_pressed.
		var active_wire := proj_sys.has_active_wire_for(a.actor_id)
		if active_wire != null and (active_wire.wire_phase == 0 or active_wire.wire_phase == 1):
			a.is_wire_holding = false
			a.wire_hold_ticks = 0
			if cmd.throw_pressed or cmd.charge_pressed:
				proj_sys.try_trigger_second_click(a, sim_tick, round_id, arena, tick_events, extra_feedback, allocate_attack_id, target_wpos, true, cmd.aim_world_y)
				cmd.throw_pressed = false
				cmd.throw_held = false
				cmd.charge_pressed = false
		else:
			a.is_wire_holding = false
			a.wire_hold_ticks = 0
			# Keep strictly max 1 active wire in flight/reeling even with spare wire ammo!
			if active_wire != null and active_wire.wire_phase == 2 and a.ranged_weapon != null and a.ranged_weapon.weapon_id == &"wire":
				cmd.throw_pressed = false
				cmd.throw_held = false
				cmd.throw_released = false
				cmd.charge_pressed = false
			elif cmd.throw_pressed:
				if proj_sys.try_trigger_second_click(a, sim_tick, round_id, arena, tick_events, extra_feedback, allocate_attack_id, target_wpos, true, cmd.aim_world_y):
					cmd.throw_pressed = false
					cmd.throw_held = false

		# Ink Domain tactical zone (no enemy hiding!): ally/neutral domain -> +30% speed & parry bonus; enemy domain -> 0.85x slow!
		var ally_sc: ProjectileSystem.SmokeCloudData = null
		var enemy_sc: ProjectileSystem.SmokeCloudData = null
		for sc_chk: ProjectileSystem.SmokeCloudData in proj_sys.smoke_clouds:
			if not sc_chk.alive:
				continue
			if a.pos_y > -900.0 and absf(a.pos_y - sc_chk.pos_y) > 2.4:
				continue
			if a.pos.distance_squared_to(sc_chk.pos) > sc_chk.radius * sc_chk.radius:
				continue
			var is_ally_ink: bool = (sc_chk.owner_id <= 0 or sc_chk.owner_id == a.actor_id)
			if not is_ally_ink and not is_ffa_mode:
				var own_act: NinjaController = get_actor_by_id(sc_chk.owner_id)
				if own_act != null and own_act.team_id == a.team_id:
					is_ally_ink = true
			if is_ally_ink:
				if ally_sc == null or sc_chk.speed_mult > ally_sc.speed_mult:
					ally_sc = sc_chk
			else:
				enemy_sc = sc_chk
		if ally_sc != null:
			a.in_smoke_mist = true
			a.env_speed_mult = ally_sc.speed_mult
			a.env_parry_bonus_ticks = ally_sc.parry_bonus_ticks
		elif enemy_sc != null:
			a.in_smoke_mist = true
			a.env_speed_mult = 0.85
			a.env_parry_bonus_ticks = 0
		else:
			a.in_smoke_mist = false
			a.env_speed_mult = 1.0
			a.env_parry_bonus_ticks = 0

		a.on_ice_surface = arena.is_point_on_ice(a.pos)
		a.env_wind_dir = active_wind_dir

		var step_res: Dictionary = a.step_tick(cmd, sim_tick, arena, alive_circles, allocate_attack_id)
		if actor_circle_idx.has(a.actor_id):
			alive_circles[int(actor_circle_idx[a.actor_id])]["pos"] = a.pos
		if step_res["spawn_projectile"]:
			pending_throws.append({
				"shooter": a,
				"attack_id": int(step_res["attack_id"]),
				"direction": step_res["direction"],
				"base_aim_dir": step_res.get("base_aim_dir", step_res["direction"]),
				"aim_distance": float(step_res.get("aim_distance", 6.0)),
				"aim_world_y": float(step_res.get("aim_world_y", a.pos_y)),
				"shots_count": int(step_res.get("shots_count", 1)),
				"is_charged": bool(step_res.get("is_charged", false)),
				"is_breaker": bool(step_res.get("is_breaker", false)),
				"move_dir": step_res.get("move_dir", Vector2.ZERO),
				"weapon": step_res["weapon"],
				"curve_dir": step_res["curve_dir"],
			})
		if float(step_res["sound_radius"]) > 0.0:
			tick_sound_events.append({
				"source_id": a.actor_id,
				"pos": a.pos,
				"radius": float(step_res["sound_radius"]),
				"kind": step_res["sound_kind"],
				"tick": sim_tick,
			})
		for fb: Dictionary in a.feedback_events:
			if fb.get("type") == &"dodge":
				_inc_stat(a.actor_id, "dodges")
			elif fb.get("type") == &"weapon_switched" and player_actor != null and a.actor_id == player_actor.actor_id:
				player_weapon_id = fb.get("weapon_id", player_weapon_id)
			feedback_emitted.emit(fb)

	# 2. Spawn newly committed projectiles / volleys this tick
	for th: Dictionary in pending_throws:
		proj_sys.spawn_projectile_volley(
			int(th["attack_id"]),
			th["shooter"],
			th["weapon"],
			th["direction"],
			th["base_aim_dir"],
			float(th["aim_distance"]),
			th["curve_dir"],
			int(th["shots_count"]),
			sim_tick,
			arena,
			tick_events,
			round_id,
			allocate_attack_id,
			bool(th["is_charged"]),
			th["move_dir"],
			bool(th.get("is_breaker", false)),
			active_tick,
			float(th.get("aim_world_y", -999.0))
		)

	# 3. Continuous projectile sweeps + melee sector checks + smoke cloud ticks
	proj_sys.step_smoke_clouds(sim_tick)
	var contacts: Array[Dictionary] = proj_sys.step_projectiles(sim_tick, round_id, actors, arena, tick_events, extra_feedback, allocate_attack_id, active_tick)
	for fb2: Dictionary in extra_feedback:
		if fb2.get("type") == &"dodge":
			_inc_stat(int(fb2.get("actor_id", 0)), "dodges")
		elif fb2.get("type") == &"meteor_impact":
			tick_sound_events.append({
				"source_id": int(fb2.get("actor_id", 0)),
				"pos": fb2.get("pos", Vector2.ZERO),
				"radius": 12.5,
				"kind": &"impact",
				"tick": sim_tick,
			})
		feedback_emitted.emit(fb2)
	var melee_contacts: Array[Dictionary] = hit_resolver.collect_melee_contacts(actors, arena)
	contacts.append_array(melee_contacts)

	# 4. Resolve all contacts atomically (sorted by time & attack_id)
	var resolved: Dictionary = hit_resolver.resolve_contacts(contacts, sim_tick, round_id, arena, proj_sys, actors)
	var resolved_events: Array[CombatEvent] = resolved["events"]
	tick_events.append_array(resolved_events)
	# Forward any post-resolution actor feedback (e.g. Substitute Doll auto-negation)
	for a_post: NinjaController in actors:
		if a_post != null and not a_post.feedback_events.is_empty():
			for pfb: Dictionary in a_post.feedback_events:
				if pfb.get("type") == &"substitute_triggered":
					feedback_emitted.emit(pfb)
			a_post.feedback_events.clear()

	for cp: Vector2 in resolved["clash_points"]:
		tick_sound_events.append({
			"source_id": 0,
			"pos": cp,
			"radius": 10.0,
			"kind": &"clash",
			"tick": sim_tick,
		})

	# Record events & update match stats
	for ev: CombatEvent in tick_events:
		_record_event(ev)

	# 4.5 Advance authoritative 60Hz Fog of War, Shared Team Vision, Stealth Brush & Interactive Cover Disturbances
	if vision_sys != null:
		vision_sys.step_tick(sim_tick, actors, arena, proj_sys, tick_sound_events, is_ffa_mode, get_player_party_id())

	# 4.6 Advance authoritative 60Hz custom map L1 ECA trigger runtime
	if trigger_runtime != null:
		var pre_ev_count: int = tick_events.size()
		var trigger_fbs: Array[Dictionary] = []
		trigger_runtime.step_tick(self, active_tick, tick_events, trigger_fbs)
		for ti in range(pre_ev_count, tick_events.size()):
			var tev: CombatEvent = tick_events[ti]
			_record_event(tev)
			if tev.outcome == CombatTypes.HitOutcome.LETHAL:
				resolved_events.append(tev)
		for tfb: Dictionary in trigger_fbs:
			feedback_emitted.emit(tfb)

	# 5. Check lethal outcomes FIRST (kill takes precedence over 60s timeout & altar!)
	if training_mode_active:
		# Training Dojo Sandbox helpers (strictly isolated from official duels!)
		if player_actor != null and player_actor.is_alive():
			if training_infinite_ammo:
				var has_wire_out: bool = proj_sys.has_active_wire_for(player_actor.actor_id) != null
				for sl_i in range(player_actor.weapon_slots.size()):
					var w_sl: WeaponDefinition = player_actor.weapon_slots[sl_i]
					if w_sl == null:
						continue
					if w_sl.weapon_id == &"wire" and has_wire_out:
						continue
					player_actor.slot_ammo[sl_i] = w_sl.max_ammo
					if sl_i == player_actor.active_weapon_slot:
						player_actor.ammo = w_sl.max_ammo
			if training_auto_stamina and player_actor.stamina < player_actor.tuning.max_stamina:
				player_actor.stamina = minf(player_actor.tuning.max_stamina, player_actor.stamina + 90.0 * CombatTypes.TICK_DT)
	elif not quest_mode_active or quest_allow_round_end:
		var alive_parties: Array[int] = get_alive_parties()
		if alive_parties.size() <= 1:
			var winner_party: int = alive_parties[0] if alive_parties.size() == 1 else 0
			_finish_round_by_kill_party(winner_party, resolved_events)
			return tick_events

	# 6. Pickups & Arena Random Relics ("残月降符", only while round continues)
	var picked: Array[Dictionary] = proj_sys.step_pickups(sim_tick, actors, arena)
	for pk_fb: Dictionary in picked:
		feedback_emitted.emit(pk_fb)

	var item_fbs: Array[Dictionary] = item_sys.step_tick(active_tick, sim_tick, actors, arena, proj_sys, rng, is_altar_active())
	for ifb: Dictionary in item_fbs:
		feedback_emitted.emit(ifb)

	# 7. Central altar contest (45s..60s) & 60s timeout
	if not quest_disable_timeout:
		if active_tick >= tuning.get_altar_start_ticks():
			var altar_parties: Array[int] = []
			for a: NinjaController in actors:
				if a != null and a.is_alive() and a.pos.distance_to(arena.altar_center) <= arena.altar_radius:
					var pid_a: int = get_actor_party_id(a)
					if not (pid_a in altar_parties):
						altar_parties.append(pid_a)
			if altar_parties.size() == 1:
				var ctrl_pid: int = altar_parties[0]
				party_altar_ticks[ctrl_pid] = int(party_altar_ticks.get(ctrl_pid, 0)) + 1
				player_altar_ticks = int(party_altar_ticks.get(1, 0))
				ai_altar_ticks = int(party_altar_ticks.get(2, 0))

		if active_tick >= tuning.get_round_ticks():
			_finish_round_by_timeout()

	return tick_events

func _sync_legacy_scores() -> void:
	player_score = int(team_scores.get(1, 0))
	ai_score = int(team_scores.get(2, 0))

func _finish_round_by_kill_party(winner_party_id: int, resolved_events: Array[CombatEvent]) -> void:
	if winner_party_id > 0:
		team_scores[winner_party_id] = int(team_scores.get(winner_party_id, 0)) + 1
	_sync_legacy_scores()

	var lethal_events: Array[CombatEvent] = []
	for ev: CombatEvent in resolved_events:
		if ev.outcome == CombatTypes.HitOutcome.LETHAL:
			lethal_events.append(ev)

	var win_col: Color = FactionPalette.get_team_color(0 if is_ffa_mode else winner_party_id, winner_party_id) if winner_party_id > 0 else Color(0.95, 0.78, 0.34, 1.0)
	last_round_summary = {
		"round_id": round_id,
		"winner_id": winner_party_id,
		"winner_party_id": winner_party_id,
		"player_party_id": get_player_party_id(),
		"winner_name": get_party_display_name(winner_party_id),
		"player_name": get_actor_display_name(1),
		"ai_name": get_actor_display_name(2),
		"winner_color": win_col,
		"is_ffa": is_ffa_mode,
		"is_multi": is_multi_actor_match(),
		"reason": &"double_kill" if winner_party_id == 0 else &"kill",
		"lethal_events": lethal_events,
		"player_score": player_score,
		"ai_score": ai_score,
		"team_scores": team_scores.duplicate(),
		"player_altar_ticks": player_altar_ticks,
		"ai_altar_ticks": ai_altar_ticks,
		"party_altar_ticks": party_altar_ticks.duplicate(),
		"cause_text": _format_cause_of_death(winner_party_id, lethal_events),
		"counter_tip": _build_counter_tip(winner_party_id, lethal_events),
	}
	phase = CombatTypes.MatchPhase.ROUND_RESULT
	phase_tick = 0
	round_ended.emit(last_round_summary)
	phase_changed.emit(phase)

func _finish_round_by_timeout() -> void:
	var all_pids: Array[int] = get_all_party_ids()
	var best_pid: int = 0
	var best_altar: int = -1
	var best_alive: int = -1
	var tied: bool = false

	for pid: int in all_pids:
		var a_ticks: int = int(party_altar_ticks.get(pid, 0))
		var al_cnt: int = get_party_alive_count(pid)
		if a_ticks > best_altar:
			best_altar = a_ticks
			best_alive = al_cnt
			best_pid = pid
			tied = false
		elif a_ticks == best_altar:
			if is_multi_actor_match():
				if al_cnt > best_alive:
					best_alive = al_cnt
					best_pid = pid
					tied = false
				elif al_cnt == best_alive:
					tied = true
			else:
				tied = true

	var winner_id: int = 0 if tied else best_pid
	if winner_id > 0:
		team_scores[winner_id] = int(team_scores.get(winner_id, 0)) + 1
	_sync_legacy_scores()

	var cause: String = ""
	if not is_multi_actor_match():
		if winner_id == 1:
			cause = "时限已至 · %s以祭坛控制优势胜出 (%.1fs vs %.1fs)" % [get_party_display_name(1), CombatTypes.ticks_to_sec(player_altar_ticks), CombatTypes.ticks_to_sec(ai_altar_ticks)]
		elif winner_id == 2:
			cause = "时限已至 · %s以祭坛控制优势胜出 (%.1fs vs %.1fs)" % [get_party_display_name(2), CombatTypes.ticks_to_sec(ai_altar_ticks), CombatTypes.ticks_to_sec(player_altar_ticks)]
		else:
			cause = "时限已至 · 祭坛争夺平局 (%.1fs vs %.1fs)" % [CombatTypes.ticks_to_sec(player_altar_ticks), CombatTypes.ticks_to_sec(ai_altar_ticks)]
	else:
		if winner_id > 0:
			cause = "时限已至 · %s 凭祭坛控制与存活优势胜出（祭坛 %.1fs · 存活 %d）" % [
				get_party_display_name(winner_id),
				CombatTypes.ticks_to_sec(int(party_altar_ticks.get(winner_id, 0))),
				get_party_alive_count(winner_id),
			]
		else:
			cause = "时限已至 · 各方势均力敌，本回合平局"

	var win_col: Color = FactionPalette.get_team_color(0 if is_ffa_mode else winner_id, winner_id) if winner_id > 0 else Color(0.95, 0.78, 0.34, 1.0)
	last_round_summary = {
		"round_id": round_id,
		"winner_id": winner_id,
		"winner_party_id": winner_id,
		"player_party_id": get_player_party_id(),
		"winner_name": get_party_display_name(winner_id),
		"player_name": get_actor_display_name(1),
		"ai_name": get_actor_display_name(2),
		"winner_color": win_col,
		"is_ffa": is_ffa_mode,
		"is_multi": is_multi_actor_match(),
		"reason": &"timeout",
		"lethal_events": [],
		"player_score": player_score,
		"ai_score": ai_score,
		"team_scores": team_scores.duplicate(),
		"player_altar_ticks": player_altar_ticks,
		"ai_altar_ticks": ai_altar_ticks,
		"party_altar_ticks": party_altar_ticks.duplicate(),
		"cause_text": cause,
		"counter_tip": "提示：末 15 秒占据中央祭坛可凭控制时长决胜" if winner_id != get_player_party_id() else "",
	}
	phase = CombatTypes.MatchPhase.ROUND_RESULT
	phase_tick = 0
	round_ended.emit(last_round_summary)
	phase_changed.emit(phase)

func _format_cause_of_death(winner_id: int, lethal_events: Array[CombatEvent]) -> String:
	if winner_id == 0:
		return "同瞬互杀 · 全员倒地（平局）" if is_multi_actor_match() else "同瞬互杀 · 双方倒地（平局）"
	if lethal_events.is_empty():
		return "%s 胜出" % get_party_display_name(winner_id)
	var ev: CombatEvent = lethal_events[lethal_events.size() - 1]
	var killer_name: String = get_actor_display_name(ev.source_id)
	var victim_name: String = get_actor_display_name(ev.target_id)
	var w_name: String = CombatTypes.weapon_display_name(ev.weapon_id)
	var detail: String = ""
	if ev.parry_count > 0:
		detail = "（完美格挡反射 ×%d）" % ev.parry_count
	elif ev.bounce_count > 0:
		detail = "（石面折射 ×%d）" % ev.bounce_count
	elif ev.extra_tag == &"aoe_blast":
		detail = "（落地范围震波）"
	if ev.source_id == ev.target_id:
		return "%s 误中自身 %s%s 倒地" % [victim_name, w_name, detail]
	if ev.extra_tag == &"unblockable_bypass":
		return "%s 硬挡无果，被 %s 的不可格挡 %s%s 击杀" % [victim_name, killer_name, w_name, detail]
	if ev.extra_tag == &"block_stamina_fail" or ev.extra_tag == &"parry_stamina_fail":
		return "%s 体力不足破防，被 %s 的 %s%s 击杀" % [victim_name, killer_name, w_name, detail]
	if ev.extra_tag == &"guard_angle_bypass":
		return "%s 侧背受袭，被 %s 的 %s%s 击杀" % [victim_name, killer_name, w_name, detail]
	return "%s 以 %s%s 一击毙命 %s" % [killer_name, w_name, detail, victim_name]

func _build_counter_tip(winner_party_id: int, lethal_events: Array[CombatEvent]) -> String:
	if winner_party_id == get_player_party_id() and winner_party_id > 0:
		return ""
	var p_ev: CombatEvent = null
	for ev: CombatEvent in lethal_events:
		if ev != null and ev.target_id == 1:
			p_ev = ev
			break
	if p_ev == null and not lethal_events.is_empty():
		p_ev = lethal_events[lethal_events.size() - 1]
	if p_ev == null:
		return ""
	var p_has_bracer: bool = (player_actor == null or player_actor.has_guard_bracer)
	var p_has_boots: bool = (player_actor == null or player_actor.has_dash_boots)
	if p_ev.extra_tag == &"unblockable_bypass" or p_ev.weapon_id == &"heavy":
		if not p_has_boots:
			return "反制提示：风魔重镖不可斩反，未配【影步履】时需提前侧移走位或换配影步履突进闪避"
		return "反制提示：风魔重镖不可斩反或磕落，请以右键突进侧向闪避"
	if p_ev.extra_tag == &"block_stamina_fail" or p_ev.extra_tag == &"parry_stamina_fail":
		return "反制提示：体力不足会被破防，注意预留体力用于突进或稳健防御"
	if p_ev.extra_tag == &"guard_angle_bypass":
		if not p_has_boots:
			return "反制提示：挥刀斩反仅保护正面扇区，未配【影步履】时请尽早转身或借助掩体拉距"
		return "反制提示：挥刀斩反仅保护正面扇区，侧背来袭需先转身或右键突进"
	if p_ev.source_id == p_ev.target_id:
		return "反制提示：折影/爆裂飞镖回弹可伤及自身，出手前留意反光石壁夹角"
	if p_ev.extra_tag == &"aoe_blast":
		if not p_has_boots:
			return "反制提示：陨星落地会触发范围震波，未配【影步履】时见预警圈需第一时间远离落点"
		return "反制提示：陨星落地会触发范围震波，见预警圈请立刻右键突进离圈"
	if p_ev.bounce_count > 0:
		return "反制提示：反光月石会折射飞镖，交锋时留意墙面夹角与折返弹道"
	if p_ev.weapon_id == &"katana":
		if not p_has_boots:
			return "反制提示：未配【影步履】难以突进拉距，近身需借影流叁/肆式拼刀压制或提前飞镖控距"
		return "反制提示：近战对刀可右键突进拉距，或借影流叁/肆式抢占拼刀先机"
	if not p_has_bracer:
		return "反制提示：未配【御镖护腕】无法反弹或磕镖，迎面飞镖需以走位/突进规避，或卡正面 5 帧险招格落"
	return "反制提示：迎面飞镖可看准时机按左键正面斩反，或按 E 以镖磕镖抵消"

func _is_match_decided() -> bool:
	var r_win: int = rounds_to_win_override if rounds_to_win_override > 0 else tuning.rounds_to_win
	for pid in team_scores.keys():
		if int(team_scores[pid]) >= r_win:
			return true
	var m_rounds: int = max_rounds_override if max_rounds_override > 0 else tuning.max_rounds
	if round_id >= m_rounds:
		return true
	return false

func build_match_summary() -> Dictionary:
	var match_winner: int = 0
	var best_sc: int = -1
	var tied: bool = false
	for pid in team_scores.keys():
		var sc: int = int(team_scores[pid])
		if sc > best_sc:
			best_sc = sc
			match_winner = int(pid)
			tied = false
		elif sc == best_sc:
			tied = true
	if tied:
		match_winner = 0

	var roster: Array[Dictionary] = []
	for a: NinjaController in actors:
		var st: Dictionary = stats.get(a.actor_id, {})
		var slot: MatchModeConfig.ActorSlot = match_config.get_slot_by_id(a.actor_id) if match_config != null else null
		roster.append({
			"actor_id": a.actor_id,
			"name": a.display_name,
			"team_id": a.team_id,
			"party_id": get_actor_party_id(a),
			"is_ai": a.is_ai,
			"skin_id": slot.skin_id if slot != null else (AppSettings.player_skin_id if a.actor_id == 1 else AppSettings.ai_skin_id),
			"weapon_id": a.ranged_weapon.weapon_id if a.ranged_weapon != null else &"straight",
			"kills": int(st.get("kills", 0)),
			"deaths": int(st.get("deaths", 0)),
			"parries": int(st.get("parries", 0)),
			"blocks": int(st.get("blocks", 0)),
			"dodges": int(st.get("dodges", 0)),
			"score": int(team_scores.get(get_actor_party_id(a), 0)),
		})

	return {
		"winner_id": match_winner,
		"winner_party_id": match_winner,
		"player_party_id": get_player_party_id(),
		"winner_name": get_party_display_name(match_winner),
		"player_name": get_actor_display_name(1),
		"ai_name": get_actor_display_name(2),
		"winner_color": FactionPalette.get_team_color(0 if is_ffa_mode else match_winner, match_winner) if match_winner > 0 else Color(0.95, 0.78, 0.34, 1.0),
		"is_ffa": is_ffa_mode,
		"is_multi": is_multi_actor_match(),
		"mode_label": match_config.get_roster_summary_label() if match_config != null else "1v1 宿命决斗",
		"player_score": player_score,
		"ai_score": ai_score,
		"team_scores": team_scores.duplicate(),
		"rounds_played": round_id,
		"player_weapon": player_weapon_id,
		"ai_weapon": ai_weapon_id,
		"build_budget": player_build.budget if player_build != null else 0,
		"player_build_summary": player_build.format_compact_summary(build_config) if player_build != null else "无加成(纯净)",
		"ai_build_summary": ai_build.format_compact_summary(build_config) if ai_build != null else "无加成(纯净)",
		"stats": stats.duplicate(true),
		"roster": roster,
	}

func get_remaining_round_seconds() -> float:
	var rem_ticks: int = maxi(0, tuning.get_round_ticks() - active_tick)
	return CombatTypes.ticks_to_sec(rem_ticks)

func is_altar_active() -> bool:
	return phase == CombatTypes.MatchPhase.ACTIVE and active_tick >= tuning.get_altar_start_ticks()

func _make_empty_actor_stats() -> Dictionary:
	return {
		"blocks": 0,
		"parries": 0,
		"dodges": 0,
		"kills": 0,
		"deaths": 0,
		"kill_weapons": {},
		"kill_weapon_ids": {},
		"current_streak": 0,
		"best_streak": 0,
	}

func _reset_match_stats() -> void:
	stats = {
		1: _make_empty_actor_stats(),
		2: _make_empty_actor_stats(),
	}

func _inc_stat(aid: int, key: String) -> void:
	if stats.has(aid):
		stats[aid][key] = int(stats[aid].get(key, 0)) + 1

func _record_event(ev: CombatEvent) -> void:
	event_history.append(ev)
	if event_history.size() > MAX_EVENT_HISTORY:
		event_history.remove_at(0)

	if ev.outcome == CombatTypes.HitOutcome.BLOCKED:
		_inc_stat(ev.target_id, "blocks")
	elif ev.outcome == CombatTypes.HitOutcome.PARRIED:
		_inc_stat(ev.target_id, "parries")
		# Plan C skill reward: Perfect Parry immediately refunds +1 volley charge!
		var parrier: NinjaController = get_actor_by_id(ev.target_id)
		if parrier != null and parrier.is_alive():
			parrier.grant_bonus_charge(1)
	elif ev.outcome == CombatTypes.HitOutcome.LETHAL:
		_inc_stat(ev.target_id, "deaths")
		if stats.has(ev.target_id):
			stats[ev.target_id]["current_streak"] = 0
		if ev.target_id == 1:
			player_round_death_cause = _format_cause_of_death(ev.source_id, [ev])
		if stats.has(ev.source_id) and ev.source_id != ev.target_id:
			# Plan C skill reward: Valid enemy kill immediately refunds +2 volley charges!
			if not is_same_party_id(ev.source_id, ev.target_id):
				var killer_c: NinjaController = get_actor_by_id(ev.source_id)
				if killer_c != null and killer_c.is_alive():
					killer_c.grant_bonus_charge(2)
			_inc_stat(ev.source_id, "kills")
			var kw: Dictionary = stats[ev.source_id].get("kill_weapons", {})
			var wn: String = CombatTypes.weapon_display_name(ev.weapon_id)
			kw[wn] = int(kw.get(wn, 0)) + 1
			stats[ev.source_id]["kill_weapons"] = kw
			var kw_ids: Dictionary = stats[ev.source_id].get("kill_weapon_ids", {})
			kw_ids[ev.weapon_id] = int(kw_ids.get(ev.weapon_id, 0)) + 1
			stats[ev.source_id]["kill_weapon_ids"] = kw_ids
			var next_streak: int = int(stats[ev.source_id].get("current_streak", 0)) + 1
			stats[ev.source_id]["current_streak"] = next_streak
			stats[ev.source_id]["best_streak"] = maxi(int(stats[ev.source_id].get("best_streak", 0)), next_streak)

	combat_event_emitted.emit(ev)
