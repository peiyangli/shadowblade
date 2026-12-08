class_name MatchModeConfig
extends RefCounted

## Data-driven configuration for Single-Player Multi-Actor Team Battles,
## N-Faction Battles, Asymmetric Teams, and Free-For-All (FFA) Skirmishes.
## Current standard maps default to 6 actors / up to 4 factions, while future large maps
## simply supply higher map.max_actors / map.max_factions and scale automatically.

const MODE_DUEL_1V1: StringName = &"duel_1v1"
const MODE_TEAM_2V2: StringName = &"team_2v2"
const MODE_TEAM_3V3: StringName = &"team_3v3"
const MODE_TEAM_2V2V2: StringName = &"team_2v2v2"
const MODE_FFA_4: StringName = &"ffa_4"
const MODE_FFA_6: StringName = &"ffa_6"

const ALL_PRESET_IDS: Array[StringName] = [
	MODE_DUEL_1V1,
	MODE_TEAM_2V2,
	MODE_TEAM_3V3,
	MODE_TEAM_2V2V2,
	MODE_FFA_4,
	MODE_FFA_6,
]

const MAX_TOTAL_ACTORS: int = 6
const MAX_TEAMS: int = 4

class ActorSlot:
	var slot_uid: int = 1 # Stable persistent seat identifier (never changes on deletion/reorder!)
	var actor_id: int = 1
	var team_id: int = 1 # 1..faction_count for team battle; 0 for free-for-all
	var is_ai: bool = false
	var is_random_ai: bool = false # When true, stays mystery "?" in lobby and resolves at match launch
	var ai_preset_id: StringName = &"" # Selected fixed AiCharacterPreset ID (empty if custom or random)
	var use_default_build: bool = true # True = keep preset/default build; False = custom user-tuned attributes
	var skin_id: StringName = NinjaSkinDefinition.SKIN_SHADOW_MOON
	var weapon_id: StringName = &"straight"
	var weapon_loadout: Array[StringName] = [] # 1..4 distinct ranged weapons; weapon_id mirrors slot 0 (free); slots 1..3 cost 1 free slot each
	var gear_loadout: Array[StringName] = LoadoutGear.DEFAULT_BALANCED_GEAR.duplicate() # 0..3 tactical gear items competing in the same 3-slot pool
	var katana_bar_index: int = 0 # Unified hotbar position (0..weapon_loadout.size()) for inherent Katana
	var ai_difficulty: StringName = &"chunin"
	var build: ActorBuild = null
	var display_name: String = ""

	func get_weapon_loadout() -> Array[StringName]:
		if not weapon_loadout.is_empty():
			return AppSettings.sanitize_weapon_loadout(weapon_loadout, weapon_id)
		return AppSettings.sanitize_weapon_loadout([weapon_id], weapon_id)

	func get_gear_loadout() -> Array[StringName]:
		return LoadoutGear.sanitize_gear_ids(gear_loadout)

	func get_katana_bar_index() -> int:
		return clampi(katana_bar_index, 0, get_weapon_loadout().size())

	func reorder_hotbar(from_bar: int, to_bar: int) -> bool:
		var cur_w: Array[StringName] = get_weapon_loadout()
		var res: Dictionary = AppSettings.reorder_hotbar(cur_w, katana_bar_index, from_bar, to_bar)
		if not bool(res.get("changed", false)):
			return false
		weapon_loadout = res["weapons"]
		weapon_id = weapon_loadout[0]
		katana_bar_index = int(res["katana_index"])
		return true

	func has_gear(gid: StringName) -> bool:
		return gid in get_gear_loadout()

	func get_used_free_slots() -> int:
		return LoadoutGear.count_used_slots(get_gear_loadout(), get_weapon_loadout())

	func get_remaining_free_slots() -> int:
		return LoadoutGear.count_remaining_slots(get_gear_loadout(), get_weapon_loadout())

	func set_combined_loadout(raw_gear: Array, raw_weapons: Array, prefer_weapons: bool = false) -> void:
		var san: Dictionary = LoadoutGear.sanitize_combined(raw_gear, raw_weapons, weapon_id, prefer_weapons)
		gear_loadout = san["gear"]
		weapon_loadout = san["weapons"]
		weapon_id = weapon_loadout[0]

	func set_gear_loadout(raw_gear: Array, prefer_gear: bool = true) -> void:
		set_combined_loadout(raw_gear, get_weapon_loadout(), not prefer_gear)

	func toggle_gear(gid: StringName) -> bool:
		if not (gid in LoadoutGear.ALL_GEAR_IDS):
			return false
		var cur_g: Array[StringName] = get_gear_loadout()
		var idx: int = cur_g.find(gid)
		if idx >= 0:
			cur_g.remove_at(idx)
			gear_loadout = cur_g
			return true
		if get_remaining_free_slots() <= 0:
			return false
		cur_g.append(gid)
		gear_loadout = LoadoutGear.sanitize_gear_ids(cur_g)
		return true

	func apply_loadout_preset(preset_id: StringName) -> void:
		for p: Dictionary in LoadoutGear.get_archetype_presets():
			if p["id"] == preset_id:
				var extra_n: int = int(p.get("extra_weapons", 0))
				var desired_w: Array[StringName] = AiCharacterPreset.build_complementary_loadout(weapon_id, 1 + extra_n)
				set_combined_loadout(p["gear"] as Array, desired_w, false)
				return

	func set_weapon_loadout(raw_loadout: Array) -> void:
		var san: Dictionary = LoadoutGear.sanitize_combined(gear_loadout, raw_loadout, weapon_id, true)
		gear_loadout = san["gear"]
		weapon_loadout = san["weapons"]
		weapon_id = weapon_loadout[0]

	func set_weapon_slot(slot_idx: int, wid: StringName) -> bool:
		if not (wid in WeaponDefinition.ALL_RANGED_IDS):
			return false
		var cur: Array[StringName] = get_weapon_loadout()
		var idx: int = clampi(slot_idx, 0, AppSettings.MAX_WEAPON_SLOTS - 1)
		var existing_idx: int = cur.find(wid)
		if existing_idx == idx:
			return true
		if idx < cur.size():
			if existing_idx >= 0:
				# Swap slots cleanly so no duplicate weapons ever exist
				var prev_w: StringName = cur[idx]
				cur[idx] = wid
				cur[existing_idx] = prev_w
			else:
				cur[idx] = wid
		else:
			if existing_idx >= 0:
				# Move weapon from existing_idx to the end (does not increase total slot count)
				cur.remove_at(existing_idx)
				cur.append(wid)
			else:
				# Adding a brand-new extra weapon requires 1 free slot!
				if get_remaining_free_slots() <= 0:
					return false
				cur.append(wid)
		var san: Dictionary = LoadoutGear.sanitize_combined(gear_loadout, cur, wid, true)
		gear_loadout = san["gear"]
		weapon_loadout = san["weapons"]
		weapon_id = weapon_loadout[0]
		return true

	func clear_weapon_slot(slot_idx: int) -> bool:
		var cur: Array[StringName] = get_weapon_loadout()
		if cur.size() <= 1 or slot_idx < 0 or slot_idx >= cur.size():
			return false
		cur.remove_at(slot_idx)
		weapon_loadout = AppSettings.sanitize_weapon_loadout(cur, cur[0])
		weapon_id = weapon_loadout[0]
		return true

	func duplicate_slot() -> ActorSlot:
		var s := ActorSlot.new()
		s.slot_uid = slot_uid
		s.actor_id = actor_id
		s.team_id = team_id
		s.is_ai = is_ai
		s.is_random_ai = is_random_ai
		s.ai_preset_id = ai_preset_id
		s.use_default_build = use_default_build
		s.skin_id = skin_id
		s.weapon_id = weapon_id
		s.weapon_loadout = get_weapon_loadout()
		s.gear_loadout = get_gear_loadout()
		s.ai_difficulty = ai_difficulty
		s.build = build.duplicate_build() if build != null else ActorBuild.create_empty(0)
		s.display_name = display_name
		return s

	func apply_ai_preset(p_preset_id: StringName, budget: int, build_cfg: BuildConfig = null) -> void:
		var preset: AiCharacterPreset = AiCharacterPreset.load_preset(p_preset_id)
		is_random_ai = false
		ai_preset_id = preset.preset_id
		use_default_build = true
		skin_id = preset.skin_id
		var ai_plan: Dictionary = LoadoutGear.build_ai_gear_for_preset(preset.preset_id, preset.weapon_id, 2)
		var eff_w: Array[StringName] = preset.get_effective_weapon_loadout()
		if eff_w.size() > 1 + int(ai_plan["extra_weapons"]):
			eff_w = eff_w.slice(0, 1 + int(ai_plan["extra_weapons"]))
		set_combined_loadout(ai_plan["gear"] as Array, eff_w, false)
		build = preset.create_build(budget, build_cfg)
		display_name = ""

	func restore_default_build(budget: int, build_cfg: BuildConfig = null) -> void:
		use_default_build = true
		if is_ai and ai_preset_id != &"":
			var preset: AiCharacterPreset = AiCharacterPreset.load_preset(ai_preset_id)
			if preset != null:
				build = preset.create_build(budget, build_cfg)
				return
		build = ActorBuild.create_for_ai_weapon(weapon_id, budget, build_cfg) if budget > 0 else ActorBuild.create_empty(0)
		build.label = "默认配置"

	func set_random_ai() -> void:
		if not is_ai:
			return
		is_random_ai = true
		ai_preset_id = &""
		display_name = ""

	func get_resolved_name() -> String:
		if is_ai and is_random_ai:
			return "随机忍众"
		if not display_name.is_empty():
			return display_name
		var sdef := NinjaSkinDefinition.load_skin(skin_id)
		var base_n: String = sdef.display_name.split("·")[0] if sdef != null else ("忍者%d" % actor_id)
		return base_n

var preset_id: StringName = MODE_DUEL_1V1
var is_ffa: bool = false
var faction_count: int = 2
var max_actors_limit: int = MAX_TOTAL_ACTORS
var max_factions_limit: int = MAX_TEAMS
var friendly_fire: bool = false
var fog_of_war_enabled: bool = true
var fog_of_war_mode: StringName = &"standard"
var tint_mode: StringName = FactionPalette.TINT_UNIFORM
var items_enabled: bool = true
var parry_ticks_override: int = -1
var melee_enabled: bool = true
var rounds_to_win: int = 3
var max_rounds: int = 7
var slots: Array[ActorSlot] = []
var _next_slot_uid: int = 2

static func get_preset_label(pid: StringName) -> String:
	match pid:
		MODE_DUEL_1V1: return "1v1 决斗"
		MODE_TEAM_2V2: return "2v2 组队"
		MODE_TEAM_3V3: return "3v3 团战"
		MODE_TEAM_2V2V2: return "2v2v2 三方"
		MODE_FFA_4: return "4人混战"
		MODE_FFA_6: return "6人混战"
		_: return "自定义对战"

func allocate_slot_uid() -> int:
	var uid: int = maxi(2, _next_slot_uid)
	for s: ActorSlot in slots:
		if s.slot_uid >= uid:
			uid = s.slot_uid + 1
	_next_slot_uid = uid + 1
	return uid

func get_effective_max_actors() -> int:
	return maxi(2, max_actors_limit)

## Map-driven faction limit with ZERO hardcoded 8-faction truncation!
func get_effective_max_factions() -> int:
	return maxi(2, max_factions_limit)

func duplicate_config() -> MatchModeConfig:
	var c := MatchModeConfig.new()
	c.preset_id = preset_id
	c.is_ffa = is_ffa
	c.faction_count = faction_count
	c.max_actors_limit = max_actors_limit
	c.max_factions_limit = max_factions_limit
	c.friendly_fire = friendly_fire
	c.fog_of_war_enabled = fog_of_war_enabled
	c.fog_of_war_mode = fog_of_war_mode
	c.tint_mode = tint_mode
	c.items_enabled = items_enabled
	c.parry_ticks_override = parry_ticks_override
	c.melee_enabled = melee_enabled
	c.rounds_to_win = rounds_to_win
	c.max_rounds = max_rounds
	c._next_slot_uid = _next_slot_uid
	c.slots = []
	for s: ActorSlot in slots:
		c.slots.append(s.duplicate_slot())
	return c

func get_player_team_id() -> int:
	if is_ffa:
		return 0
	var ps: ActorSlot = get_slot_by_id(1)
	return ps.team_id if ps != null else 1

func is_standard_1v1() -> bool:
	return (
		not is_ffa
		and slots.size() == 2
		and slots[0].team_id == 1
		and slots[1].team_id == 2
		and faction_count == 2
	)

func get_team_counts() -> Dictionary:
	var counts: Dictionary = {}
	for s: ActorSlot in slots:
		var k: int = s.team_id
		counts[k] = int(counts.get(k, 0)) + 1
	return counts

func get_distinct_team_ids() -> Array[int]:
	var ids: Array[int] = []
	for s: ActorSlot in slots:
		if not (s.team_id in ids):
			ids.append(s.team_id)
	ids.sort()
	return ids

func is_asymmetric() -> bool:
	if is_ffa:
		return false
	var counts: Dictionary = get_team_counts()
	if counts.size() < 2:
		return false
	var first_c: int = -1
	for k in counts.keys():
		var c: int = int(counts[k])
		if first_c < 0:
			first_c = c
		elif c != first_c:
			return true
	return false

func has_duplicate_skins() -> bool:
	var seen: Dictionary = {}
	for s: ActorSlot in slots:
		if seen.has(s.skin_id):
			return true
		seen[s.skin_id] = true
	return false

## Determines whether faction tinting/shadows should be actively applied:
## - Always ON for >2 combatants, FFA, or when player/enemy picked non-classic faction colors
## - For classic 1v1 (Team 1 vs Team 2), ON only when both players mirror the exact same character skin
func should_apply_faction_visuals() -> bool:
	if slots.size() > 2 or is_ffa:
		return true
	if slots.size() == 2 and (slots[0].team_id != 1 or slots[1].team_id != 2):
		return true
	return has_duplicate_skins()

func get_roster_summary_label() -> String:
	if is_ffa:
		return "%d人自由混战" % slots.size()
	var tids: Array[int] = get_distinct_team_ids()
	if tids.size() < 2:
		return "同阵营待分配（需≥2阵营）"
	var counts: Dictionary = get_team_counts()
	var parts: Array[String] = []
	for tid: int in tids:
		parts.append(str(int(counts.get(tid, 0))))
	var ratio: String = "v".join(parts)
	var empty_factions: int = maxi(0, faction_count - tids.size())
	var empty_suffix: String = ("（%d阵空缺）" % empty_factions) if empty_factions > 0 else ""
	if ratio == "1v1" and empty_factions == 0 and get_player_team_id() == 1:
		return "1v1 宿命决斗"
	if is_asymmetric():
		return "%s 非对称阵营战%s" % [ratio, empty_suffix]
	if tids.size() >= 4:
		return "%s %d方混战%s" % [ratio, tids.size(), empty_suffix]
	if tids.size() == 3:
		return "%s 三方鼎立%s" % [ratio, empty_suffix]
	return "%s 影刃阵营战%s" % [ratio, empty_suffix]

func get_slot_by_id(aid: int) -> ActorSlot:
	for s: ActorSlot in slots:
		if s.actor_id == aid:
			return s
	return null

func get_slot_by_uid(uid: int) -> ActorSlot:
	for s: ActorSlot in slots:
		if s.slot_uid == uid:
			return s
	return null

func get_slots_in_team(tid: int) -> Array[ActorSlot]:
	var out: Array[ActorSlot] = []
	for s: ActorSlot in slots:
		if s.team_id == tid:
			out.append(s)
	return out

## Returns combatants sorted cleanly by faction numeral (team_id ASC), local player first inside their faction.
func get_sorted_slots_by_faction() -> Array[ActorSlot]:
	var out: Array[ActorSlot] = slots.duplicate()
	out.sort_custom(func(a: ActorSlot, b: ActorSlot) -> bool:
		if is_ffa:
			if a.is_ai != b.is_ai:
				return not a.is_ai
			return a.actor_id < b.actor_id
		if a.team_id != b.team_id:
			return a.team_id < b.team_id
		if a.is_ai != b.is_ai:
			return not a.is_ai
		return a.actor_id < b.actor_id
	)
	return out

func reassign_actor_ids() -> void:
	# Ensure actor_id=1 is always the local player, followed sequentially by 2..N.
	# IMPORTANT: slot_uid is NEVER overwritten here, keeping UI inspector & preview bound to the same person!
	var player_s: ActorSlot = null
	var others: Array[ActorSlot] = []
	for s: ActorSlot in slots:
		if not s.is_ai and player_s == null:
			player_s = s
		else:
			others.append(s)
	slots.clear()
	if player_s != null:
		player_s.actor_id = 1
		player_s.slot_uid = 1
		slots.append(player_s)
	var next_id: int = 2
	for o: ActorSlot in others:
		o.actor_id = next_id
		if o.slot_uid <= 1:
			o.slot_uid = allocate_slot_uid()
		next_id += 1
		slots.append(o)

func can_add_slot() -> bool:
	return slots.size() < get_effective_max_actors()

func can_remove_slot(aid: int) -> bool:
	if slots.size() <= 2:
		return false
	var s: ActorSlot = get_slot_by_id(aid)
	return s != null and s.is_ai

func can_remove_slot_by_uid(uid: int) -> bool:
	if slots.size() <= 2:
		return false
	var s: ActorSlot = get_slot_by_uid(uid)
	return s != null and s.is_ai

func can_remove_from_team(tid: int) -> bool:
	if slots.size() <= 2:
		return false
	if is_ffa:
		return slots.size() > 2
	var ts: Array[ActorSlot] = get_slots_in_team(tid)
	if ts.is_empty():
		return false
	var has_ai_in_team: bool = false
	for s: ActorSlot in ts:
		if s.is_ai:
			has_ai_in_team = true
			break
	if not has_ai_in_team:
		return false
	# Keep at least one hostile combatant if removing would leave zero enemies
	var p_tid: int = get_player_team_id()
	var hostile_total: int = 0
	for s2: ActorSlot in slots:
		if s2.team_id != p_tid:
			hostile_total += 1
	if tid != p_tid and hostile_total <= 1:
		return false
	return true

## Picks the faction index (1..faction_count) with the fewest members that still has available zone capacity.
func pick_balanced_team_id(map_def: MapDefinition = null) -> int:
	if is_ffa:
		return 0
	var k: int = clampi(faction_count, 2, get_effective_max_factions())
	var counts: Dictionary = get_team_counts()
	var zone_cap: int = map_def.get_min_zone_capacity(k) if map_def != null else 0
	var best_tid: int = 1
	var best_cnt: int = 999999
	for tid in range(1, k + 1):
		var c: int = int(counts.get(tid, 0))
		if zone_cap > 0 and c >= zone_cap:
			continue
		if c < best_cnt:
			best_cnt = c
			best_tid = tid
	if best_cnt == 999999:
		# All zones at cap: fall back to fewest members for clean error reporting
		for tid2 in range(1, k + 1):
			var c2: int = int(counts.get(tid2, 0))
			if c2 < best_cnt:
				best_cnt = c2
				best_tid = tid2
	return best_tid

func add_ai_slot_balanced(
	ai_diff: StringName,
	budget: int,
	build_cfg: BuildConfig,
	seed_val: int = 7001,
	map_def: MapDefinition = null
) -> ActorSlot:
	return add_ai_slot(pick_balanced_team_id(map_def), ai_diff, budget, build_cfg, seed_val)

func add_ai_slot(
	tid: int,
	ai_diff: StringName,
	budget: int,
	build_cfg: BuildConfig,
	seed_val: int = 7001
) -> ActorSlot:
	if not can_add_slot():
		return null
	var used_skins: Array[StringName] = []
	for s: ActorSlot in slots:
		used_skins.append(s.skin_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + slots.size() * 97 + tid * 31
	var chosen_skin: StringName = _pick_distinct_skin(used_skins, rng)
	var sdef := NinjaSkinDefinition.load_skin(chosen_skin)
	var chosen_w: StringName = sdef.signature_weapon_id if sdef != null else &"straight"
	if not (chosen_w in WeaponDefinition.ALL_RANGED_IDS):
		chosen_w = &"straight"
	var eff_max_f: int = get_effective_max_factions()
	var target_tid: int = 0 if is_ffa else clampi(tid, 1, eff_max_f)
	if not is_ffa and target_tid > faction_count:
		faction_count = clampi(target_tid, 2, eff_max_f)
	var slot := ActorSlot.new()
	slot.slot_uid = allocate_slot_uid()
	slot.actor_id = slots.size() + 1
	slot.team_id = target_tid
	slot.is_ai = true
	slot.skin_id = chosen_skin
	var ai_plan_add: Dictionary = LoadoutGear.build_ai_gear_for_preset(chosen_skin, chosen_w, 2)
	slot.set_combined_loadout(ai_plan_add["gear"] as Array, AiCharacterPreset.build_complementary_loadout(chosen_w, 2), false)
	slot.ai_difficulty = ai_diff
	slot.build = ActorBuild.create_for_ai_weapon(chosen_w, budget, build_cfg) if budget > 0 else ActorBuild.create_empty(0)
	slot.display_name = ""
	slots.append(slot)
	reassign_actor_ids()
	_sync_round_limits()
	return slot

## Fills empty seats up to target_count WITHOUT changing any existing member's team or loadout!
## Newly added AI join the team with fewest members that still has available spawn zone capacity.
func fill_to_target_count(
	target_count: int,
	ai_diff: StringName,
	budget: int,
	build_cfg: BuildConfig,
	map_def: MapDefinition = null,
	seed_val: int = 7001
) -> Array[ActorSlot]:
	var added: Array[ActorSlot] = []
	var cap_total: int = mini(get_effective_max_actors(), target_count)
	if map_def != null:
		cap_total = mini(cap_total, map_def.max_actors)
	var step_i: int = 0
	while slots.size() < cap_total:
		var tid: int = 0 if is_ffa else pick_balanced_team_id(map_def)
		var sl: ActorSlot = add_ai_slot(tid, ai_diff, budget, build_cfg, seed_val + step_i * 43)
		if sl == null:
			break
		added.append(sl)
		step_i += 1
	return added

func remove_slot_by_id(aid: int) -> bool:
	if not can_remove_slot(aid):
		return false
	for i in range(slots.size()):
		if slots[i].actor_id == aid and slots[i].is_ai:
			slots.remove_at(i)
			reassign_actor_ids()
			_sync_round_limits()
			return true
	return false

func remove_slot_by_uid(uid: int) -> bool:
	if not can_remove_slot_by_uid(uid):
		return false
	for i in range(slots.size()):
		if slots[i].slot_uid == uid and slots[i].is_ai:
			slots.remove_at(i)
			reassign_actor_ids()
			_sync_round_limits()
			return true
	return false

func remove_last_ai_from_team(tid: int) -> bool:
	if not can_remove_from_team(tid):
		return false
	for i in range(slots.size() - 1, -1, -1):
		var s: ActorSlot = slots[i]
		if s.is_ai and (is_ffa or s.team_id == tid):
			slots.remove_at(i)
			reassign_actor_ids()
			_sync_round_limits()
			return true
	return false

## Assigns any combatant (including the local player!) to faction 1..faction_count.
func set_slot_team(aid: int, new_tid: int) -> bool:
	var s: ActorSlot = get_slot_by_id(aid)
	if s == null:
		return false
	return set_slot_team_by_uid(s.slot_uid, new_tid)

func set_slot_team_by_uid(uid: int, new_tid: int) -> bool:
	if is_ffa:
		return false
	var s: ActorSlot = get_slot_by_uid(uid)
	if s == null:
		return false
	var clamped_tid: int = clampi(new_tid, 1, clampi(faction_count, 2, get_effective_max_factions()))
	if s.team_id == clamped_tid:
		return false
	s.team_id = clamped_tid
	_sync_round_limits()
	return true

## Moves all members (or only AI members) from from_tid into to_tid.
func batch_move_team(from_tid: int, to_tid: int, include_player: bool = true) -> int:
	if is_ffa:
		return 0
	var target_tid: int = clampi(to_tid, 1, clampi(faction_count, 2, get_effective_max_factions()))
	if from_tid == target_tid:
		return 0
	var moved: int = 0
	for s: ActorSlot in slots:
		if s.team_id == from_tid and (include_player or s.is_ai):
			s.team_id = target_tid
			moved += 1
	if moved > 0:
		_sync_round_limits()
	return moved

func batch_set_team_difficulty(tid: int, diff_id: StringName) -> int:
	var changed: int = 0
	for s: ActorSlot in slots:
		if s.is_ai and (is_ffa or s.team_id == tid):
			s.ai_difficulty = diff_id
			changed += 1
	return changed

## Updates configured faction count (2..max_factions_limit) without deleting combatants.
## When shrinking faction_count, overflowing members smoothly migrate into 1..new_count balanced.
func set_faction_count(new_count: int, map_def: MapDefinition = null) -> void:
	var target_k: int = clampi(new_count, 2, get_effective_max_factions())
	var was_ffa: bool = is_ffa
	is_ffa = false
	faction_count = target_k
	if was_ffa:
		rebalance_teams(map_def)
	else:
		# First temporarily detach overflowing members so pick_balanced_team_id balances them cleanly
		var overflow: Array[ActorSlot] = []
		for s: ActorSlot in slots:
			if s.team_id < 1 or s.team_id > faction_count:
				s.team_id = -1
				overflow.append(s)
		for ov: ActorSlot in overflow:
			ov.team_id = pick_balanced_team_id(map_def)
	_sync_round_limits()

## Switches between Team Faction Battle and Free-For-All while keeping every combatant's loadout!
func set_ffa_mode(enable_ffa: bool, map_def: MapDefinition = null) -> void:
	if is_ffa == enable_ffa:
		return
	is_ffa = enable_ffa
	if is_ffa:
		for s: ActorSlot in slots:
			s.team_id = 0
	else:
		faction_count = clampi(faction_count, 2, get_effective_max_factions())
		rebalance_teams(map_def)
	_sync_round_limits()

## Evenly distributes all combatants across factions 1..faction_count (player kept in current valid faction or 1).
func rebalance_teams(map_def: MapDefinition = null) -> void:
	if is_ffa:
		return
	var k: int = clampi(faction_count, 2, get_effective_max_factions())
	var p_slot: ActorSlot = get_slot_by_uid(1)
	var p_tid: int = 1
	if p_slot != null and p_slot.team_id >= 1 and p_slot.team_id <= k:
		p_tid = p_slot.team_id
	for s: ActorSlot in slots:
		s.team_id = -1
	if p_slot != null:
		p_slot.team_id = p_tid
	for s2: ActorSlot in slots:
		if s2.team_id < 1:
			s2.team_id = pick_balanced_team_id(map_def)
	_sync_round_limits()

## Non-destructive preview of switching to target_map.
## Runs entirely on a duplicate copy so cancelling leaves original map, roster, and loadouts 100% untouched!
func preview_map_adaptation(target_map: MapDefinition, preferred_leave_uids: Array[int] = []) -> Dictionary:
	var copy: MatchModeConfig = duplicate_config()
	var orig_by_uid: Dictionary = {}
	for s: ActorSlot in slots:
		orig_by_uid[s.slot_uid] = {"team_id": s.team_id, "actor_id": s.actor_id, "name": s.get_resolved_name(), "skin_id": s.skin_id, "weapon_id": s.weapon_id, "ai_difficulty": s.ai_difficulty, "is_ai": s.is_ai}

	var mode_changed: bool = false
	if copy.is_ffa and not target_map.allow_ffa_mode and target_map.allow_team_mode:
		copy.is_ffa = false
		copy.faction_count = mini(copy.faction_count, maxi(2, target_map.max_factions))
		mode_changed = true
	elif not copy.is_ffa and not target_map.allow_team_mode and target_map.allow_ffa_mode:
		copy.is_ffa = true
		mode_changed = true

	var target_max_a: int = maxi(2, target_map.max_actors)
	if copy.is_ffa:
		var ffa_anchors_n: int = target_map.get_effective_ffa_anchors().size()
		if ffa_anchors_n >= 2:
			target_max_a = mini(target_max_a, ffa_anchors_n)
	var target_max_f: int = maxi(2, target_map.max_factions)
	copy.max_actors_limit = maxi(2, target_map.max_actors)
	copy.max_factions_limit = target_max_f

	# 1. Trim excess actors first (respecting user-selected preferred_leave_uids, never removing local player uid=1)
	var removed_slots: Array[Dictionary] = []
	for leave_uid: int in preferred_leave_uids:
		if copy.slots.size() <= target_max_a:
			break
		if leave_uid == 1:
			continue
		for i in range(copy.slots.size()):
			if copy.slots[i].slot_uid == leave_uid and copy.slots[i].is_ai:
				var rs: ActorSlot = copy.slots[i]
				removed_slots.append({
					"slot_uid": rs.slot_uid,
					"actor_id": rs.actor_id,
					"name": rs.get_resolved_name(),
					"skin_id": rs.skin_id,
					"weapon_id": rs.weapon_id,
					"from_team": rs.team_id,
					"ai_difficulty": rs.ai_difficulty,
					"is_ai": rs.is_ai,
				})
				copy.slots.remove_at(i)
				break

	while copy.slots.size() > target_max_a:
		var victim_idx: int = -1
		if copy.is_ffa:
			for i in range(copy.slots.size() - 1, -1, -1):
				if copy.slots[i].is_ai:
					victim_idx = i
					break
		else:
			var counts: Dictionary = copy.get_team_counts()
			var best_cnt: int = -1
			for i in range(copy.slots.size() - 1, -1, -1):
				var sl: ActorSlot = copy.slots[i]
				if not sl.is_ai:
					continue
				# Prefer removing overflow factions first, then largest teams
				var c: int = int(counts.get(sl.team_id, 0)) + (100 if sl.team_id > target_max_f else 0)
				if c > best_cnt:
					best_cnt = c
					victim_idx = i
		if victim_idx < 0:
			break
		var rs2: ActorSlot = copy.slots[victim_idx]
		removed_slots.append({
			"slot_uid": rs2.slot_uid,
			"actor_id": rs2.actor_id,
			"name": rs2.get_resolved_name(),
			"skin_id": rs2.skin_id,
			"weapon_id": rs2.weapon_id,
			"from_team": rs2.team_id,
			"ai_difficulty": rs2.ai_difficulty,
			"is_ai": rs2.is_ai,
		})
		copy.slots.remove_at(victim_idx)

	# 2. Adapt faction_count & overflowing teams / zone capacities
	if copy.is_ffa:
		for s_f: ActorSlot in copy.slots:
			s_f.team_id = 0
		copy.faction_count = mini(copy.faction_count, target_max_f)
	else:
		if copy.faction_count > target_max_f or mode_changed:
			copy.set_faction_count(mini(copy.faction_count, target_max_f), target_map)
		else:
			# Also migrate any team that exceeds the target map's rotated zone capacity
			var active_t: Array[int] = copy.get_distinct_team_ids()
			var min_zcap: int = target_map.get_min_zone_capacity(maxi(2, active_t.size()))
			if min_zcap > 0:
				for tid_chk: int in active_t:
					var members: Array[ActorSlot] = copy.get_slots_in_team(tid_chk)
					while members.size() > min_zcap:
						var mover: ActorSlot = null
						for m_idx in range(members.size() - 1, -1, -1):
							if members[m_idx].is_ai:
								mover = members[m_idx]
								members.remove_at(m_idx)
								break
						if mover == null:
							break
						mover.team_id = -1
						mover.team_id = copy.pick_balanced_team_id(target_map)

	copy.reassign_actor_ids()
	copy._sync_round_limits()

	# 3. Collect exact list of moved members (comparing original team_id vs adapted team_id)
	var moved_slots: Array[Dictionary] = []
	for s_after: ActorSlot in copy.slots:
		var orig: Dictionary = orig_by_uid.get(s_after.slot_uid, {})
		if not orig.is_empty() and int(orig.get("team_id", s_after.team_id)) != s_after.team_id:
			moved_slots.append({
				"slot_uid": s_after.slot_uid,
				"actor_id": s_after.actor_id,
				"name": s_after.get_resolved_name(),
				"skin_id": s_after.skin_id,
				"weapon_id": s_after.weapon_id,
				"from_team": int(orig.get("team_id", 1)),
				"to_team": s_after.team_id,
				"is_ai": s_after.is_ai,
			})

	var val_res: Dictionary = target_map.validate_roster_for_map(copy)
	var needs_changes: bool = (not removed_slots.is_empty()) or (not moved_slots.is_empty()) or mode_changed or (faction_count > target_max_f)
	return {
		"needs_changes": needs_changes,
		"mode_changed": mode_changed,
		"removed_slots": removed_slots,
		"moved_slots": moved_slots,
		"adapted_config": copy,
		"validation": val_res,
		"target_max_actors": target_max_a,
		"target_max_factions": target_max_f,
	}

## Adapts roster cleanly when switching to a map with tighter max_actors / max_factions limits.
func enforce_map_limits(map_max_actors: int, map_max_factions: int) -> Dictionary:
	max_actors_limit = maxi(2, map_max_actors)
	max_factions_limit = maxi(2, map_max_factions)
	var clamped_f: bool = false
	if faction_count > max_factions_limit:
		clamped_f = true
		if is_ffa:
			faction_count = max_factions_limit
		else:
			set_faction_count(max_factions_limit)
	var trimmed: int = 0
	while slots.size() > max_actors_limit:
		# Prefer trimming from the most populated team (never removing actor_id == 1)
		var victim_idx: int = -1
		if is_ffa:
			for i in range(slots.size() - 1, -1, -1):
				if slots[i].is_ai:
					victim_idx = i
					break
		else:
			var counts: Dictionary = get_team_counts()
			var best_cnt: int = -1
			for i in range(slots.size() - 1, -1, -1):
				var sl: ActorSlot = slots[i]
				if not sl.is_ai:
					continue
				var c: int = int(counts.get(sl.team_id, 0))
				if c > best_cnt:
					best_cnt = c
					victim_idx = i
		if victim_idx < 0:
			break
		slots.remove_at(victim_idx)
		trimmed += 1
	if trimmed > 0:
		reassign_actor_ids()
		_sync_round_limits()
	return {"trimmed": trimmed, "clamped_factions": clamped_f}

## Validates whether the current lobby roster can legally launch a match (including full map spawn checks!).
func validate_ready_to_start(map_def: MapDefinition = null, arena_geo: ArenaGeometry = null) -> Dictionary:
	if slots.size() < 2:
		return {"ok": false, "reason": "至少需要 2 名参战者", "code": &"too_few_actors"}
	if not is_ffa:
		var active_tids: Array[int] = get_distinct_team_ids()
		if active_tids.size() < 2:
			return {"ok": false, "reason": "需至少 2 个阵营有人（点「均分」一键修复）", "code": &"need_two_factions"}
	if map_def != null:
		return map_def.validate_roster_for_map(self, arena_geo)
	return {"ok": true, "reason": "", "code": &"ok"}

## Creates a ready roster directly from a map's recommended formation dictionary!
static func create_from_formation(
	formation: Dictionary,
	map_def: MapDefinition,
	p_player_skin: StringName,
	p_player_weapon: StringName,
	p_player_build: ActorBuild,
	p_ai_skin: StringName,
	p_ai_weapon: StringName,
	p_ai_build: ActorBuild,
	p_ai_diff: StringName,
	p_budget: int,
	p_build_cfg: BuildConfig,
	p_friendly_fire: bool = false,
	p_tint_mode: StringName = FactionPalette.TINT_UNIFORM,
	p_items_enabled: bool = true,
	p_parry_ticks: int = -1,
	p_melee_enabled: bool = true,
	p_seed: int = 2026
) -> MatchModeConfig:
	var fid: StringName = formation.get("id", &"custom")
	var is_f_ffa: bool = bool(formation.get("is_ffa", false))
	var f_count: int = maxi(2, int(formation.get("faction_count", 2)))
	var team_sizes_raw: Array = formation.get("team_sizes", [])
	var tot_a: int = int(formation.get("total_actors", 2))
	if not is_f_ffa and not team_sizes_raw.is_empty():
		var sum_sz: int = 0
		for ts_v in team_sizes_raw:
			sum_sz += int(ts_v)
		tot_a = sum_sz
		f_count = maxi(f_count, team_sizes_raw.size())

	var cfg := MatchModeConfig.new()
	cfg.preset_id = fid
	cfg.is_ffa = is_f_ffa
	cfg.faction_count = f_count
	cfg.max_actors_limit = map_def.max_actors if map_def != null else maxi(tot_a, MAX_TOTAL_ACTORS)
	cfg.max_factions_limit = map_def.max_factions if map_def != null else maxi(f_count, MAX_TEAMS)
	cfg.friendly_fire = p_friendly_fire
	cfg.tint_mode = p_tint_mode
	cfg.items_enabled = p_items_enabled
	cfg.parry_ticks_override = p_parry_ticks
	cfg.melee_enabled = p_melee_enabled

	var b_cfg: BuildConfig = p_build_cfg if p_build_cfg != null else BuildConfig.load_default()
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed

	var p_slot := ActorSlot.new()
	p_slot.slot_uid = 1
	p_slot.actor_id = 1
	p_slot.team_id = 0 if is_f_ffa else 1
	p_slot.is_ai = false
	p_slot.skin_id = p_player_skin
	p_slot.set_weapon_loadout([p_player_weapon])
	p_slot.ai_difficulty = p_ai_diff
	p_slot.build = p_player_build.duplicate_build() if p_player_build != null else ActorBuild.create_empty(p_budget)
	cfg.slots.append(p_slot)

	var used_skins: Array[StringName] = [p_player_skin]
	var lead_state: Dictionary = {"used": false}

	var append_ai := func(tid: int) -> void:
		var s := ActorSlot.new()
		s.slot_uid = cfg.allocate_slot_uid()
		s.team_id = 0 if is_f_ffa else tid
		s.is_ai = true
		s.ai_difficulty = p_ai_diff
		if not bool(lead_state["used"]) and (is_f_ffa or tid == 2):
			lead_state["used"] = true
			s.skin_id = p_ai_skin
			var ai_plan_l1: Dictionary = LoadoutGear.build_ai_gear_for_preset(p_ai_skin, p_ai_weapon, 2)
			s.set_combined_loadout(ai_plan_l1["gear"] as Array, AiCharacterPreset.build_complementary_loadout(p_ai_weapon, 2), false)
			s.build = p_ai_build.duplicate_build() if p_ai_build != null else ActorBuild.create_for_ai_weapon(p_ai_weapon, p_budget, b_cfg)
			used_skins.append(s.skin_id)
		else:
			var chosen: StringName = _pick_distinct_skin(used_skins, rng)
			used_skins.append(chosen)
			var sdef := NinjaSkinDefinition.load_skin(chosen)
			var wid: StringName = sdef.signature_weapon_id if sdef != null else &"straight"
			if not (wid in WeaponDefinition.ALL_RANGED_IDS):
				wid = &"straight"
			s.skin_id = chosen
			var ai_plan_e1: Dictionary = LoadoutGear.build_ai_gear_for_preset(chosen, wid, 2)
			s.set_combined_loadout(ai_plan_e1["gear"] as Array, AiCharacterPreset.build_complementary_loadout(wid, 2), false)
			s.build = ActorBuild.create_for_ai_weapon(wid, p_budget, b_cfg) if p_budget > 0 else ActorBuild.create_empty(0)
		cfg.slots.append(s)

	if is_f_ffa:
		for _i in range(maxi(1, tot_a - 1)):
			append_ai.call(0)
	elif not team_sizes_raw.is_empty():
		for ti in range(team_sizes_raw.size()):
			var tid: int = ti + 1
			var need: int = int(team_sizes_raw[ti])
			if tid == 1:
				need = maxi(0, need - 1) # Player already occupies 1 seat in Team 1
			for _m in range(need):
				append_ai.call(tid)
	else:
		for _j in range(maxi(1, tot_a - 1)):
			var tid_b: int = cfg.pick_balanced_team_id(map_def)
			append_ai.call(tid_b)

	cfg.reassign_actor_ids()
	cfg._sync_round_limits()
	return cfg

## Returns a launch-ready duplicate where every mystery `is_random_ai` slot is resolved
## into a non-duplicate AiCharacterPreset from the full 20-character preset pool.
## Original lobby MatchModeConfig is untouched so mystery slots stay "?" if returning to lobby.
func resolve_random_ai_slots(budget: int, build_cfg: BuildConfig = null, seed_val: int = 0) -> MatchModeConfig:
	var resolved: MatchModeConfig = duplicate_config()
	var rng := RandomNumberGenerator.new()
	if seed_val > 0:
		rng.seed = seed_val
	else:
		rng.randomize()
	var used_ids: Array[StringName] = []
	var random_slots: Array[ActorSlot] = []
	for s: ActorSlot in resolved.slots:
		if not s.is_ai:
			if not (s.skin_id in used_ids):
				used_ids.append(s.skin_id)
		elif s.is_random_ai:
			random_slots.append(s)
		else:
			if not (s.skin_id in used_ids):
				used_ids.append(s.skin_id)
			# Preserve user-customized AI attribute points; only regenerate preset build when use_default_build is true!
			if s.use_default_build and s.ai_preset_id != &"":
				var preset_f: AiCharacterPreset = AiCharacterPreset.load_preset(s.ai_preset_id)
				if preset_f != null:
					s.build = preset_f.create_build(budget, build_cfg)
			elif s.build != null:
				s.build.set_budget_and_clamp(budget, build_cfg)
	if not random_slots.is_empty():
		var picked: Array[AiCharacterPreset] = AiCharacterPreset.pick_random_presets(random_slots.size(), used_ids, rng)
		for i in range(random_slots.size()):
			var rs: ActorSlot = random_slots[i]
			var pr: AiCharacterPreset = picked[i]
			# Preserve user-selected per-slot AI difficulty when revealing a mystery random AI!
			var desired_diff: StringName = rs.ai_difficulty
			rs.apply_ai_preset(pr.preset_id, budget, build_cfg)
			if desired_diff != &"":
				rs.ai_difficulty = desired_diff
	resolved.reassign_actor_ids()
	resolved._sync_round_limits()
	return resolved

func set_all_ai_random() -> void:
	for s: ActorSlot in slots:
		if s.is_ai:
			s.set_random_ai()

func _sync_round_limits() -> void:
	var party_count: int = slots.size() if is_ffa else get_distinct_team_ids().size()
	rounds_to_win = 3
	max_rounds = 9 if party_count >= 3 else 7

static func _pick_distinct_skin(used: Array[StringName], rng: RandomNumberGenerator) -> StringName:
	var pool: Array[StringName] = []
	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		if not (sid in used):
			pool.append(sid)
	if pool.is_empty():
		pool = NinjaSkinDefinition.ALL_SKIN_IDS.duplicate()
	return pool[rng.randi() % pool.size()]

static func create_preset(
	p_preset_id: StringName,
	p_player_skin: StringName,
	p_player_weapon: StringName,
	p_player_build: ActorBuild,
	p_ai_skin: StringName,
	p_ai_weapon: StringName,
	p_ai_build: ActorBuild,
	p_ai_diff: StringName,
	p_budget: int,
	p_build_cfg: BuildConfig,
	p_friendly_fire: bool = false,
	p_tint_mode: StringName = FactionPalette.TINT_UNIFORM,
	p_items_enabled: bool = true,
	p_parry_ticks: int = -1,
	p_melee_enabled: bool = true,
	p_seed: int = 2026
) -> MatchModeConfig:
	var cfg := MatchModeConfig.new()
	cfg.preset_id = p_preset_id
	cfg.is_ffa = (p_preset_id == MODE_FFA_4 or p_preset_id == MODE_FFA_6)
	cfg.faction_count = 3 if p_preset_id == MODE_TEAM_2V2V2 else 2
	cfg.friendly_fire = p_friendly_fire
	cfg.tint_mode = p_tint_mode
	cfg.items_enabled = p_items_enabled
	cfg.parry_ticks_override = p_parry_ticks
	cfg.melee_enabled = p_melee_enabled

	var b_cfg: BuildConfig = p_build_cfg if p_build_cfg != null else BuildConfig.load_default()
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed

	# Slot 1: Local Player (Team 1 in team modes, Team 0 in FFA)
	var p_slot := ActorSlot.new()
	p_slot.slot_uid = 1
	p_slot.actor_id = 1
	p_slot.team_id = 0 if cfg.is_ffa else 1
	p_slot.is_ai = false
	p_slot.skin_id = p_player_skin
	p_slot.set_weapon_loadout([p_player_weapon])
	p_slot.ai_difficulty = p_ai_diff
	p_slot.build = p_player_build.duplicate_build() if p_player_build != null else ActorBuild.create_empty(p_budget)
	p_slot.display_name = ""
	cfg.slots.append(p_slot)

	var used_skins: Array[StringName] = [p_player_skin]

	var make_lead_enemy := func(tid: int) -> ActorSlot:
		var s := ActorSlot.new()
		s.slot_uid = cfg.allocate_slot_uid()
		s.team_id = 0 if cfg.is_ffa else tid
		s.is_ai = true
		s.skin_id = p_ai_skin
		var ai_plan_l2: Dictionary = LoadoutGear.build_ai_gear_for_preset(p_ai_skin, p_ai_weapon, 2)
		s.set_combined_loadout(ai_plan_l2["gear"] as Array, AiCharacterPreset.build_complementary_loadout(p_ai_weapon, 2), false)
		s.ai_difficulty = p_ai_diff
		s.build = p_ai_build.duplicate_build() if p_ai_build != null else ActorBuild.create_for_ai_weapon(p_ai_weapon, p_budget, b_cfg)
		used_skins.append(s.skin_id)
		return s

	var make_extra_ai := func(tid: int, preferred_skins: Array[StringName]) -> ActorSlot:
		var chosen: StringName = &""
		for ps: StringName in preferred_skins:
			if not (ps in used_skins) and ps in NinjaSkinDefinition.ALL_SKIN_IDS:
				chosen = ps
				break
		if chosen == &"":
			chosen = _pick_distinct_skin(used_skins, rng)
		used_skins.append(chosen)
		var sdef := NinjaSkinDefinition.load_skin(chosen)
		var wid: StringName = sdef.signature_weapon_id if sdef != null else &"straight"
		if not (wid in WeaponDefinition.ALL_RANGED_IDS):
			wid = &"straight"
		var s := ActorSlot.new()
		s.slot_uid = cfg.allocate_slot_uid()
		s.team_id = 0 if cfg.is_ffa else tid
		s.is_ai = true
		s.skin_id = chosen
		var ai_plan_e2: Dictionary = LoadoutGear.build_ai_gear_for_preset(chosen, wid, 2)
		s.set_combined_loadout(ai_plan_e2["gear"] as Array, AiCharacterPreset.build_complementary_loadout(wid, 2), false)
		s.ai_difficulty = p_ai_diff
		s.build = ActorBuild.create_for_ai_weapon(wid, p_budget, b_cfg) if p_budget > 0 else ActorBuild.create_empty(0)
		return s

	var ally_pool: Array[StringName] = [
		NinjaSkinDefinition.SKIN_RONIN_KASA,
		NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA,
		NinjaSkinDefinition.SKIN_BLIND_SWORDSAINT,
		NinjaSkinDefinition.SKIN_BAMBOO_VEIL,
	]
	var enemy2_pool: Array[StringName] = [
		NinjaSkinDefinition.SKIN_SNOW_KITSUNE,
		NinjaSkinDefinition.SKIN_SHOGUN_KABUTO,
		NinjaSkinDefinition.SKIN_TENGU_KARASU,
		NinjaSkinDefinition.SKIN_HANNYA_WITCH,
	]
	var enemy3_pool: Array[StringName] = [
		NinjaSkinDefinition.SKIN_RAIJIN_DRUMMER,
		NinjaSkinDefinition.SKIN_ONMYOJI_EBOSHI,
		NinjaSkinDefinition.SKIN_MONK_VAJRA,
		NinjaSkinDefinition.SKIN_LOTUS_SHRINE,
	]

	match p_preset_id:
		MODE_DUEL_1V1:
			cfg.slots.append(make_lead_enemy.call(2))
		MODE_TEAM_2V2:
			cfg.slots.append(make_extra_ai.call(1, ally_pool))
			cfg.slots.append(make_lead_enemy.call(2))
			cfg.slots.append(make_extra_ai.call(2, enemy2_pool))
		MODE_TEAM_3V3:
			cfg.slots.append(make_extra_ai.call(1, ally_pool))
			cfg.slots.append(make_extra_ai.call(1, ally_pool))
			cfg.slots.append(make_lead_enemy.call(2))
			cfg.slots.append(make_extra_ai.call(2, enemy2_pool))
			cfg.slots.append(make_extra_ai.call(2, enemy2_pool))
		MODE_TEAM_2V2V2:
			cfg.slots.append(make_extra_ai.call(1, ally_pool))
			cfg.slots.append(make_lead_enemy.call(2))
			cfg.slots.append(make_extra_ai.call(2, enemy2_pool))
			cfg.slots.append(make_extra_ai.call(3, enemy3_pool))
			cfg.slots.append(make_extra_ai.call(3, enemy3_pool))
		MODE_FFA_4:
			cfg.slots.append(make_lead_enemy.call(0))
			cfg.slots.append(make_extra_ai.call(0, ally_pool))
			cfg.slots.append(make_extra_ai.call(0, enemy3_pool))
		MODE_FFA_6:
			var ffa_extra_pool: Array[StringName] = [NinjaSkinDefinition.SKIN_WOLF_FANG, NinjaSkinDefinition.SKIN_YAKSHA_IRON]
			cfg.slots.append(make_lead_enemy.call(0))
			cfg.slots.append(make_extra_ai.call(0, ally_pool))
			cfg.slots.append(make_extra_ai.call(0, enemy3_pool))
			cfg.slots.append(make_extra_ai.call(0, enemy2_pool))
			cfg.slots.append(make_extra_ai.call(0, ffa_extra_pool))
		_:
			cfg.slots.append(make_lead_enemy.call(2))

	cfg.reassign_actor_ids()
	cfg._sync_round_limits()
	return cfg
