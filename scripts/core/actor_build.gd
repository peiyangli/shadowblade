class_name ActorBuild
extends Resource

## Stores pre-battle attribute point allocation for a single ninja (Player or AI)
## and bakes isolated per-actor CombatTuning, WeaponDefinition, and ActorStatModifiers.

@export var budget: int = 0
@export var points: Dictionary = {} # StringName -> int
@export var label: String = ""

static func create_empty(p_budget: int = 0) -> ActorBuild:
	var b := ActorBuild.new()
	b.budget = maxi(0, p_budget)
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		b.points[sid] = 0
	return b

static func create_from_dict(p_points: Dictionary, p_budget: int, cfg: BuildConfig = null, p_label: String = "") -> ActorBuild:
	var c: BuildConfig = cfg if cfg != null else BuildConfig.load_default()
	var b := create_empty(p_budget)
	b.label = p_label
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		if p_points.has(sid):
			b.points[sid] = int(p_points[sid])
		elif p_points.has(String(sid)):
			b.points[sid] = int(p_points[String(sid)])
	b.sanitize(c)
	return b

static func create_preset(preset_id: StringName, p_budget: int, cfg: BuildConfig = null) -> ActorBuild:
	var c: BuildConfig = cfg if cfg != null else BuildConfig.load_default()
	var b := create_empty(p_budget)
	if p_budget <= 0:
		return b
	var target_preset: Dictionary = {}
	for p: Dictionary in c.get_preset_list():
		if p["id"] == preset_id:
			target_preset = p
			break
	if target_preset.is_empty():
		return b
	b.label = String(target_preset["name"])
	var weights: Dictionary = target_preset["weights"]
	var rem: int = b.budget
	# Fill preset preferences in order up to budget
	for sid in weights.keys():
		if rem <= 0:
			break
		var stat_id: StringName = StringName(sid)
		var want: int = mini(int(weights[sid]), c.get_max_level(stat_id))
		var take: int = mini(want, rem)
		b.points[stat_id] = take
		rem -= take
	# If turbo budget has leftover points, top up remaining stats evenly in priority order
	while rem > 0:
		var progressed: bool = false
		for sid: StringName in BuildConfig.ALL_STAT_IDS:
			if rem <= 0:
				break
			if b.get_level(sid) < c.get_max_level(sid):
				b.points[sid] = b.get_level(sid) + 1
				rem -= 1
				progressed = true
		if not progressed:
			break
	b.sanitize(c)
	return b

static func create_for_ai_weapon(weapon_id: StringName, p_budget: int, cfg: BuildConfig = null) -> ActorBuild:
	var c: BuildConfig = cfg if cfg != null else BuildConfig.load_default()
	var b := create_empty(p_budget)
	b.label = "忍具适配"
	if p_budget <= 0:
		return b
	var plan: Array[Dictionary] = c.get_ai_synergy_plan(weapon_id)
	var rem: int = b.budget
	for item: Dictionary in plan:
		if rem <= 0:
			break
		var sid: StringName = item["stat"]
		var want: int = mini(int(item["target"]), c.get_max_level(sid))
		var take: int = mini(want, rem)
		b.points[sid] = take
		rem -= take
	while rem > 0:
		var progressed: bool = false
		for sid: StringName in BuildConfig.ALL_STAT_IDS:
			if rem <= 0:
				break
			if b.get_level(sid) < c.get_max_level(sid):
				b.points[sid] = b.get_level(sid) + 1
				rem -= 1
				progressed = true
		if not progressed:
			break
	b.sanitize(c)
	return b

static func create_random(p_budget: int, rng: RandomNumberGenerator, cfg: BuildConfig = null) -> ActorBuild:
	var c: BuildConfig = cfg if cfg != null else BuildConfig.load_default()
	var b := create_empty(p_budget)
	b.label = "随机流派"
	if p_budget <= 0:
		return b
	var local_rng: RandomNumberGenerator = rng
	if local_rng == null:
		local_rng = RandomNumberGenerator.new()
		local_rng.randomize()
	var rem: int = b.budget
	var safety: int = 200
	while rem > 0 and safety > 0:
		safety -= 1
		var candidates: Array[StringName] = []
		for sid: StringName in BuildConfig.ALL_STAT_IDS:
			if b.get_level(sid) < c.get_max_level(sid):
				candidates.append(sid)
		if candidates.is_empty():
			break
		var chosen: StringName = candidates[local_rng.randi() % candidates.size()]
		b.points[chosen] = b.get_level(chosen) + 1
		rem -= 1
	b.sanitize(c)
	return b

func duplicate_build() -> ActorBuild:
	var copy := ActorBuild.new()
	copy.budget = budget
	copy.label = label
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		copy.points[sid] = get_level(sid)
	return copy

func get_level(stat_id: StringName) -> int:
	return int(points.get(stat_id, 0))

func get_total_spent() -> int:
	var total: int = 0
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		total += maxi(0, get_level(sid))
	return total

func get_remaining() -> int:
	return maxi(0, budget - get_total_spent())

func is_empty() -> bool:
	return get_total_spent() == 0

func can_add(stat_id: StringName, cfg: BuildConfig = null) -> bool:
	var c: BuildConfig = cfg if cfg != null else BuildConfig.load_default()
	if get_remaining() <= 0:
		return false
	return get_level(stat_id) < c.get_max_level(stat_id)

func can_remove(stat_id: StringName) -> bool:
	return get_level(stat_id) > 0

func try_add(stat_id: StringName, cfg: BuildConfig = null) -> bool:
	if not can_add(stat_id, cfg):
		return false
	points[stat_id] = get_level(stat_id) + 1
	return true

func try_remove(stat_id: StringName) -> bool:
	if not can_remove(stat_id):
		return false
	points[stat_id] = get_level(stat_id) - 1
	return true

func clear_points() -> void:
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		points[sid] = 0

func set_budget_and_clamp(new_budget: int, cfg: BuildConfig = null) -> void:
	budget = maxi(0, new_budget)
	sanitize(cfg)

func sanitize(cfg: BuildConfig = null) -> void:
	var c: BuildConfig = cfg if cfg != null else BuildConfig.load_default()
	budget = maxi(0, budget)
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		var lv: int = clampi(int(points.get(sid, 0)), 0, c.get_max_level(sid))
		points[sid] = lv
	# Trim from the end if total exceeds budget
	var excess: int = get_total_spent() - budget
	if excess > 0:
		for i in range(BuildConfig.ALL_STAT_IDS.size() - 1, -1, -1):
			if excess <= 0:
				break
			var sid: StringName = BuildConfig.ALL_STAT_IDS[i]
			var cur: int = get_level(sid)
			if cur > 0:
				var cut: int = mini(cur, excess)
				points[sid] = cur - cut
				excess -= cut

func to_plain_dict() -> Dictionary:
	var d: Dictionary = {}
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		d[String(sid)] = get_level(sid)
	return d

func format_compact_summary(cfg: BuildConfig = null, max_items: int = 5) -> String:
	var c: BuildConfig = cfg if cfg != null else BuildConfig.load_default()
	var items: Array[Dictionary] = []
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		var lv: int = get_level(sid)
		if lv > 0:
			var meta: Dictionary = c.get_stat_meta(sid)
			items.append({"short": String(meta["short"]), "lv": lv})
	if items.is_empty():
		return "无加成(纯净)"
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["lv"]) > int(b["lv"]))
	var parts: Array[String] = []
	for i in range(mini(items.size(), max_items)):
		parts.append("%s+%d" % [String(items[i]["short"]), int(items[i]["lv"])])
	if items.size() > max_items:
		parts.append("…")
	return " ".join(parts)

## Produces an isolated effective CombatTuning, effective WeaponDefinition, and ActorStatModifiers
## without mutating the shared base resources. 0-point builds stay 100% identical to baseline!
func bake_for_actor(
	base_tuning: CombatTuning,
	base_weapon: WeaponDefinition,
	cfg: BuildConfig = null
) -> Dictionary:
	var c: BuildConfig = cfg if cfg != null else BuildConfig.load_default()
	var eff_tuning: CombatTuning = base_tuning.duplicate() as CombatTuning
	var eff_weapon: WeaponDefinition = base_weapon.duplicate() as WeaponDefinition if base_weapon != null else null
	var mods := ActorStatModifiers.new()
	mods.max_proj_speed = c.hard_max_proj_speed
	mods.max_proj_radius = c.hard_max_proj_radius
	mods.max_blast_radius = c.hard_max_blast_radius
	mods.max_total_parry_ticks = c.hard_max_total_parry_ticks

	if is_empty():
		return {"tuning": eff_tuning, "weapon": eff_weapon, "modifiers": mods}

	# 1. Move speed (walk & sprint)
	var lv_move: int = clampi(get_level(BuildConfig.STAT_MOVE_SPEED), 0, c.max_move_speed)
	if lv_move > 0:
		mods.move_speed_mult = 1.0 + float(lv_move) * c.move_speed_step
		eff_tuning.move_speed = base_tuning.move_speed * mods.move_speed_mult
		eff_tuning.sprint_speed = base_tuning.sprint_speed * mods.move_speed_mult

	# 2. Stamina pool & regen
	var lv_stam: int = clampi(get_level(BuildConfig.STAT_STAMINA), 0, c.max_stamina)
	if lv_stam > 0:
		mods.stamina_max_bonus = float(lv_stam) * c.stamina_max_step
		mods.stamina_regen_mult = 1.0 + float(lv_stam) * c.stamina_regen_step
		eff_tuning.max_stamina = base_tuning.max_stamina + mods.stamina_max_bonus
		eff_tuning.stamina_regen_per_sec = base_tuning.stamina_regen_per_sec * mods.stamina_regen_mult

	# 3. Dodge distance & recovery (strictly NO i-frames!)
	var lv_dodge: int = clampi(get_level(BuildConfig.STAT_DODGE), 0, c.max_dodge)
	if lv_dodge > 0:
		mods.dodge_distance_mult = 1.0 + float(lv_dodge) * c.dodge_distance_step
		mods.dodge_recovery_reduce_ticks = lv_dodge * c.dodge_recovery_reduce_ticks_step
		eff_tuning.dodge_distance = base_tuning.dodge_distance * mods.dodge_distance_mult
		var base_rec_ticks: int = base_tuning.get_dodge_recovery_ticks()
		var new_rec_ticks: int = maxi(c.hard_min_dodge_recovery_ticks, base_rec_ticks - mods.dodge_recovery_reduce_ticks)
		eff_tuning.dodge_recovery_sec = CombatTypes.ticks_to_sec(new_rec_ticks)

	# 4. Projectile speed (all flight speeds scaled & safely capped)
	var lv_pspd: int = clampi(get_level(BuildConfig.STAT_PROJ_SPEED), 0, c.max_proj_speed)
	if lv_pspd > 0:
		mods.proj_speed_mult = 1.0 + float(lv_pspd) * c.proj_speed_step
		if eff_weapon != null:
			eff_weapon.speed = mods.scale_proj_speed(base_weapon.speed)
			eff_weapon.boomerang_return_speed = mods.scale_proj_speed(base_weapon.boomerang_return_speed)
			eff_weapon.wire_reel_speed = mods.scale_proj_speed(base_weapon.wire_reel_speed)
			eff_weapon.split_child_speed = mods.scale_proj_speed(base_weapon.split_child_speed)
			eff_weapon.delay_deploy_speed = mods.scale_proj_speed(base_weapon.delay_deploy_speed)
			eff_weapon.delay_dash_speed = mods.scale_proj_speed(base_weapon.delay_dash_speed)
			eff_weapon.heavy_max_speed = mods.scale_proj_speed(base_weapon.heavy_max_speed)
			eff_weapon.charged_shrapnel_speed = mods.scale_proj_speed(base_weapon.charged_shrapnel_speed)

	# 5. Ammo bonus (per-shot or per-volley group; Wire keeps max 1 active wire + spare reserve!)
	var lv_ammo: int = clampi(get_level(BuildConfig.STAT_AMMO), 0, c.max_ammo)
	if lv_ammo > 0:
		mods.ammo_level = lv_ammo
		mods.ammo_recharge_speed_mult = 1.0 + float(lv_ammo) * 0.10
		if eff_weapon != null:
			mods.ammo_bonus = lv_ammo * base_weapon.get_ammo_bonus_per_level()
			eff_weapon.max_ammo = base_weapon.max_ammo + mods.ammo_bonus

	# 6. Projectile radius / size (1:1 visual & hitbox scaling, safely capped <= 0.28m; boosts smoke mist & meteor blast too)
	var lv_size: int = clampi(get_level(BuildConfig.STAT_PROJ_SIZE), 0, c.max_proj_size)
	if lv_size > 0:
		mods.proj_radius_mult = 1.0 + float(lv_size) * c.proj_radius_step
		mods.smoke_radius_mult = 1.0 + float(lv_size) * c.smoke_radius_step
		mods.blast_radius_mult = 1.0 + float(lv_size) * c.blast_radius_step
		if eff_weapon != null:
			var base_r: float = base_weapon.projectile_radius if base_weapon.projectile_radius > 0.0 else base_tuning.projectile_radius
			eff_weapon.projectile_radius = mods.scale_proj_radius(base_r)
			if base_weapon.smoke_radius > 0.1:
				eff_weapon.smoke_radius = mods.scale_smoke_radius(base_weapon.smoke_radius)
				eff_weapon.smoke_start_radius = base_weapon.smoke_start_radius * (1.0 + float(lv_size) * c.smoke_radius_step * 0.5)
			if base_weapon.is_lob_aoe and base_weapon.blast_radius > 0.1:
				eff_weapon.blast_radius = mods.scale_blast_radius(base_weapon.blast_radius)
				eff_weapon.charged_blast_radius = mods.scale_blast_radius(base_weapon.charged_blast_radius)

	# 7. Perfect parry window duration (capped safely even when combined with Ink Mist)
	var lv_parry: int = clampi(get_level(BuildConfig.STAT_PARRY_WINDOW), 0, c.max_parry_window)
	if lv_parry > 0:
		mods.parry_window_bonus_ticks = lv_parry * c.parry_bonus_ticks_step
		eff_tuning.perfect_guard_ticks = mini(
			c.hard_max_total_parry_ticks,
			base_tuning.perfect_guard_ticks + mods.parry_window_bonus_ticks
		)

	# 8. Throw cooldown & charge-hold tempo
	var lv_tempo: int = clampi(get_level(BuildConfig.STAT_TEMPO), 0, c.max_tempo)
	if lv_tempo > 0:
		mods.throw_cd_mult = maxf(0.55, 1.0 - float(lv_tempo) * c.throw_cd_reduce_step)
		mods.charge_time_mult = maxf(0.50, 1.0 - float(lv_tempo) * c.charge_time_reduce_step)
		eff_tuning.throw_cooldown_sec = base_tuning.throw_cooldown_sec * mods.throw_cd_mult
		if eff_weapon != null:
			eff_weapon.charge_time_sec = base_weapon.charge_time_sec * mods.charge_time_mult

	return {"tuning": eff_tuning, "weapon": eff_weapon, "modifiers": mods}

## Bakes an isolated CombatTuning, ActorStatModifiers, and an array of effective WeaponDefinitions
## for multi-weapon loadouts (1..4 slots, Plan B: 100% full ammo per slot + build bonuses).
func bake_for_actor_loadout(
	base_tuning: CombatTuning,
	base_weapons: Array[WeaponDefinition],
	cfg: BuildConfig = null
) -> Dictionary:
	var primary: WeaponDefinition = base_weapons[0] if not base_weapons.is_empty() else null
	var primary_baked: Dictionary = bake_for_actor(base_tuning, primary, cfg)
	var out_weapons: Array[WeaponDefinition] = []
	for i in range(base_weapons.size()):
		if i == 0:
			if primary_baked["weapon"] != null:
				out_weapons.append(primary_baked["weapon"] as WeaponDefinition)
		else:
			var sub_baked: Dictionary = bake_for_actor(base_tuning, base_weapons[i], cfg)
			if sub_baked["weapon"] != null:
				out_weapons.append(sub_baked["weapon"] as WeaponDefinition)
	return {
		"tuning": primary_baked["tuning"],
		"weapon": out_weapons[0] if not out_weapons.is_empty() else null,
		"weapons": out_weapons,
		"modifiers": primary_baked["modifiers"],
	}
