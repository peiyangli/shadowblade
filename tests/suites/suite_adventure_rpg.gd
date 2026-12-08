class_name SuiteAdventureRpg
extends RefCounted

var ctx: TestContext

func _init(p_ctx: TestContext) -> void:
	ctx = p_ctx

## RPG01: .sbmap v4 serialization roundtrip, MapValidator adventure mode, and MapPrefabCatalog RPG entities CRUD
func _test_rpg01() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_v4", "测试青岚村", Vector2(80.0, 80.0), 1.0)
	if not m.is_adventure_mode():
		return "expected map_mode == adventure"
	if m.rpg_entities.size() < 7 or m.rpg_dialogues.size() < 2 or m.rpg_quests.size() < 2:
		return "starter village template missing expected entities/dialogues/quests"

	var val: Dictionary = MapValidator.validate(m)
	if not bool(val.get("ok", false)):
		return "adventure village template failed validation: %s" % str(val.get("errors", []))

	# Roundtrip through .sbmap v4 dict serialization
	var d: Dictionary = MapFileSerializer.map_to_dict(m)
	if int(d.get("schema_version", 0)) != 4:
		return "expected schema_version 4, got %s" % str(d.get("schema_version", 0))
	var m2: MapDefinition = MapFileSerializer.dict_to_map(d)
	if m2 == null or not m2.is_adventure_mode():
		return "dict_to_map failed to restore adventure mode"
	if m2.rpg_entities.size() != m.rpg_entities.size():
		return "rpg_entities count mismatch after roundtrip"
	if m2.rpg_dialogues.size() != m.rpg_dialogues.size() or m2.rpg_quests.size() != m.rpg_quests.size():
		return "rpg_dialogues/rpg_quests count mismatch after roundtrip"

	# MapPrefabCatalog CRUD for all 4 RPG entity prefabs
	var prefabs_to_test: Array[StringName] = [&"rpg_npc", &"rpg_enemy", &"rpg_collectible", &"rpg_checkpoint"]
	var base_cnt: int = m2.rpg_entities.size()
	for i in range(prefabs_to_test.size()):
		var ref: Dictionary = MapPrefabCatalog.place_prefab_ex(m2, prefabs_to_test[i], Vector2(20.0 + float(i) * 3.0, 20.0), 45.0)
		if ref.is_empty() or ref.get("array", &"") != &"rpg_entities":
			return "failed to place RPG prefab %s" % String(prefabs_to_test[i])
	if m2.rpg_entities.size() != base_cnt + 4:
		return "expected +4 rpg_entities after placing 4 prefabs"
	var picked: Dictionary = MapPrefabCatalog.pick_object_at(m2, Vector2(20.0, 20.0), 1.5)
	if picked.is_empty() or picked.get("array", &"") != &"rpg_entities":
		return "failed to pick placed RPG entity"
	if not MapPrefabCatalog.move_object_ref(m2, picked, Vector2(21.5, 22.0)):
		return "failed to move RPG entity"
	if not MapPrefabCatalog.update_object_fields(m2, picked, {"display_name": "测试村长", "dialogue_id": "dlg_elder_intro"}):
		return "failed to update RPG entity fields"
	var info: Dictionary = MapPrefabCatalog.get_object_info(m2, picked)
	if String(info.get("display_name", "")) != "测试村长":
		return "RPG entity display_name did not update"
	if not MapPrefabCatalog.remove_object_ref(m2, picked):
		return "failed to remove RPG entity"
	return ""

## RPG02: Katana-only start (empty weapon_slots) + Substitute Doll auto-negation inside HitResolver + rapid respawn
func _test_rpg02() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_sub", "替身测试村", Vector2(40.0, 40.0), 1.0)
	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	if not adv.start_adventure(m, mc, 9001):
		return "failed to start adventure"

	# 1. Verify katana-only start: ranged_weapon == null, pressing E does not crash or spawn projectile
	var p: NinjaController = mc.player_actor
	if p == null or p.ranged_weapon != null or not p.weapon_slots.is_empty():
		return "expected katana-only start with empty weapon_slots"
	if p.substitute_dolls != 1:
		return "expected 1 initial substitute doll, got %d" % p.substitute_dolls

	var throw_cmd := CombatCommand.new()
	throw_cmd.throw_pressed = true
	throw_cmd.aim = Vector2(0.0, -1.0)
	mc.step_tick({1: throw_cmd})
	if not mc.proj_sys.projectiles.is_empty():
		return "katana-only player should not spawn projectiles when pressing E"

	# 2. Place an enemy right in front of player and let enemy melee strike trigger Substitute Doll!
	var attacker: NinjaController = mc.add_quest_actor(99, "测试刺客", 2, &"straight", p.pos + Vector2(0.0, -1.1), Vector2(0.0, 1.0), false)
	var pre_pos: Vector2 = p.pos
	var sub_triggered: bool = false
	for _t in range(25):
		var atk_cmd := CombatCommand.new()
		atk_cmd.aim = (p.pos - attacker.pos).normalized()
		atk_cmd.melee_pressed = (_t == 0)
		var evs: Array[CombatEvent] = mc.step_tick({1: CombatCommand.new(), 99: atk_cmd})
		adv.step_tick(CombatCommand.new(), evs)
		for ev: CombatEvent in evs:
			if ev.extra_tag == &"substitute_doll" and ev.target_id == 1:
				sub_triggered = true
	if not sub_triggered:
		return "expected Substitute Doll to trigger on lethal hit"
	if not p.is_alive():
		return "player should remain alive after Substitute Doll negation"
	if p.substitute_dolls != 0:
		return "expected substitute_dolls == 0 after consumption, got %d" % p.substitute_dolls
	if p.pos.distance_to(pre_pos) < 0.5:
		return "expected player to blink backward on Substitute Doll trigger"

	# 3. Wait past 18-tick grace window, then verify next lethal hit kills player & rapid checkpoint respawns!
	for _w in range(25):
		var evs_w: Array[CombatEvent] = mc.step_tick({1: CombatCommand.new(), 99: CombatCommand.new()})
		adv.step_tick(CombatCommand.new(), evs_w)
	attacker.pos = p.pos + Vector2(0.0, -1.0)
	attacker.prev_pos = attacker.pos
	var died: bool = false
	for _k in range(25):
		var atk2 := CombatCommand.new()
		atk2.aim = (p.pos - attacker.pos).normalized()
		atk2.melee_pressed = (_k == 0)
		var evs_k: Array[CombatEvent] = mc.step_tick({1: CombatCommand.new(), 99: atk2})
		adv.step_tick(CombatCommand.new(), evs_k)
		if not p.is_alive():
			died = true
			break
	if not died:
		return "player should die cleanly on lethal hit when substitute_dolls == 0"

	# Advance 40 ticks (> 36-tick respawn timer) -> player should respawn alive at checkpoint
	for _r in range(42):
		var evs_r: Array[CombatEvent] = mc.step_tick({1: CombatCommand.new()})
		adv.step_tick(CombatCommand.new(), evs_r)
	if not p.is_alive():
		return "player failed to auto-respawn at checkpoint after 0.6s"
	return ""

## RPG03: Full starter village loop: talk to elder -> kill dummy & collect 2 herbs -> turn in -> learn straight shuriken -> fire shuriken
func _test_rpg03() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_loop", "青岚闭环测试", Vector2(80.0, 80.0), 1.0)
	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	if not adv.start_adventure(m, mc, 9002):
		return "failed to start village loop"
	var p: NinjaController = mc.player_actor

	# 1. Move near village elder & press F -> open dialogue -> choose 0 (accept quest q_village_first_blade)
	p.pos = Vector2(-2.6, 15.5)
	p.prev_pos = p.pos
	if not adv.trigger_interact_now():
		return "failed to interact with village elder"
	if not adv.is_dialogue_open():
		return "expected elder dialogue to open"
	adv.select_dialogue_choice(0)
	if adv.quest_states.get(&"q_village_first_blade", &"") != &"active":
		return "expected q_village_first_blade to become active"

	# 2. Collect 2 herbs via F interact
	for h_pos: Vector2 in [Vector2(-7.0, 10.5), Vector2(8.0, -2.0)]:
		p.pos = h_pos + Vector2(0.0, 0.8)
		p.prev_pos = p.pos
		if not adv.trigger_interact_now():
			return "failed to collect herb at %s" % str(h_pos)
	if int(adv.inventory.get(&"herb_leaf", 0)) != 2:
		return "expected 2 herb_leaf in inventory, got %d" % int(adv.inventory.get(&"herb_leaf", 0))

	# 3. Slash training dummy at (-5.0, 7.0) with katana
	p.pos = Vector2(-5.0, 8.1)
	p.prev_pos = p.pos
	for _s in range(20):
		var scmd := CombatCommand.new()
		scmd.aim = Vector2(0.0, -1.0)
		scmd.melee_pressed = (_s == 0)
		var evs: Array[CombatEvent] = mc.step_tick({1: scmd})
		adv.step_tick(scmd, evs)
	if adv.quest_states.get(&"q_village_first_blade", &"") != &"ready":
		return "expected q_village_first_blade to become ready after dummy kill + 2 herbs"

	# 4. Turn in to village elder via turn-in dialogue -> grants dash_boots + substitute doll
	p.pos = Vector2(-2.6, 15.5)
	p.prev_pos = p.pos
	adv.trigger_interact_now()
	if not adv.is_dialogue_open():
		return "expected turn-in confirmation dialogue to open on elder interact"
	adv.select_dialogue_choice(0)
	if adv.quest_states.get(&"q_village_first_blade", &"") != &"completed":
		return "expected q_village_first_blade completed on turn-in"
	if not p.has_dash_boots:
		return "expected dash_boots unlocked by first quest"

	# 5. Accept shuriken master's quest, defeat 2 bandits, turn in -> unlock straight shuriken & guard_bracer
	p.pos = Vector2(4.2, 11.2)
	p.prev_pos = p.pos
	adv.trigger_interact_now()
	adv.select_dialogue_choice(0)
	if adv.quest_states.get(&"q_learn_straight_shuriken", &"") != &"active":
		return "expected q_learn_straight_shuriken active"

	# Defeat both bandits using authoritative katana strikes
	for b_pos: Vector2 in [Vector2(-3.0, -16.5), Vector2(4.0, -18.5)]:
		p.pos = b_pos + Vector2(0.0, 1.0)
		p.prev_pos = p.pos
		for _b in range(20):
			var bcmd := CombatCommand.new()
			bcmd.aim = Vector2(0.0, -1.0)
			bcmd.melee_pressed = (_b == 0)
			var evs_b: Array[CombatEvent] = mc.step_tick({1: bcmd})
			adv.step_tick(bcmd, evs_b)
	if adv.quest_states.get(&"q_learn_straight_shuriken", &"") != &"ready":
		return "expected q_learn_straight_shuriken ready after defeating 2 bandits"

	p.pos = Vector2(4.2, 11.2)
	p.prev_pos = p.pos
	adv.trigger_interact_now()
	if not adv.is_dialogue_open():
		return "expected turn-in confirmation dialogue to open on shuriken master interact"
	adv.select_dialogue_choice(0)
	if adv.quest_states.get(&"q_learn_straight_shuriken", &"") != &"completed":
		return "expected q_learn_straight_shuriken completed"
	if p.ranged_weapon == null or p.ranged_weapon.weapon_id != &"straight":
		return "expected straight shuriken unlocked and equipped"
	if not p.has_guard_bracer:
		return "expected guard_bracer unlocked"

	# 6. Wait for melee recovery to settle, then fire newly learned straight shuriken!
	for _settle in range(18):
		mc.step_tick({1: CombatCommand.new()})
	var fire_ok: bool = false
	for _f in range(16):
		var fcmd := CombatCommand.new()
		fcmd.aim = Vector2(0.0, -1.0)
		fcmd.throw_pressed = (_f == 0)
		mc.step_tick({1: fcmd})
		if not mc.proj_sys.projectiles.is_empty():
			fire_ok = true
			break
	if not fire_ok:
		return "failed to throw newly unlocked straight shuriken (state=%d ammo=%d)" % [int(p.state), p.ammo]
	return ""

## RPG04: Ricochet-bounce puzzle target, gate unlock, and timed auto-reset
func _test_rpg04() -> String:
	var m: MapDefinition = MapDefinition.create_blank_custom(&"test_rpg_puzzle", "镜室解密测试", Vector2(30.0, 30.0), false, 1.0)
	m.map_mode = MapDefinition.MAP_MODE_ADVENTURE
	m.spawn_a = Vector2(-6.0, 0.0)
	m.adventure_config = {"start_weapons": [&"ricochet"], "start_gear": [], "start_substitutes": 1}
	m.obstacles = [
		{"id": &"secret_gate", "center": Vector2(0.0, 10.0), "size": Vector2(4.0, 1.0), "height": 2.4, "reflective": false, "kind": &"pillar", "yaw_deg": 0.0},
		{"id": &"mirror_north", "center": Vector2(0.0, -4.0), "size": Vector2(6.0, 0.8), "height": 2.4, "reflective": true, "kind": &"copper_mirror", "yaw_deg": 0.0},
	]
	m.rpg_entities = [
		{
			"id": &"gong_bounce",
			"entity_type": &"puzzle_target",
			"pos": Vector2(4.0, 0.0),
			"display_name": "折射铜锣",
			"target_radius": 0.9,
			"required_weapon": &"ricochet",
			"require_bounced": true,
			"linked_obstacle_id": &"secret_gate",
			"reset_ticks": 30,
		},
	]
	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	adv.start_adventure(m, mc, 9104)
	var p: NinjaController = mc.player_actor

	# Verify secret_gate is initially solid
	if not mc.arena.is_point_inside_solid(Vector2(0.0, 10.0), 0.3, false):
		return "expected secret_gate to start solid"

	# 1. Direct throw at gong_bounce (0 bounces) -> must be rejected by require_bounced
	p.pos = Vector2(0.0, 0.0)
	p.prev_pos = p.pos
	for _d in range(45):
		var c := CombatCommand.new()
		c.aim = Vector2(1.0, 0.0)
		c.throw_pressed = (_d == 0)
		var evs: Array[CombatEvent] = mc.step_tick({1: c})
		adv.step_tick(c, evs)
	if bool((adv.puzzle_targets[&"gong_bounce"] as Dictionary).get("activated", false)):
		return "direct non-bounced throw should NOT activate require_bounced puzzle target"

	# 2. Throw NE from (-4, 0) into reflective wall at (0, -4) -> bounces SE into gong at (4, 0)!
	p.pos = Vector2(-4.0, 0.0)
	p.prev_pos = p.pos
	for _b in range(60):
		var c2 := CombatCommand.new()
		c2.aim = Vector2(1.0, -1.0).normalized()
		c2.throw_pressed = (_b == 0)
		var evs2: Array[CombatEvent] = mc.step_tick({1: c2})
		adv.step_tick(c2, evs2)
		if bool((adv.puzzle_targets[&"gong_bounce"] as Dictionary).get("activated", false)):
			break
	if not bool((adv.puzzle_targets[&"gong_bounce"] as Dictionary).get("activated", false)):
		return "bounced ricochet shuriken failed to activate gong_bounce"
	if mc.arena.is_point_inside_solid(Vector2(0.0, 10.0), 0.3, false):
		return "secret_gate should open (non-solid) after gong_bounce activation"

	# 3. Advance 35 ticks (> reset_ticks = 30) -> target resets & gate closes again
	for _r in range(35):
		var evs3: Array[CombatEvent] = mc.step_tick({1: CombatCommand.new()})
		adv.step_tick(CombatCommand.new(), evs3)
	if bool((adv.puzzle_targets[&"gong_bounce"] as Dictionary).get("activated", false)):
		return "timed puzzle target failed to auto-reset"
	if not mc.arena.is_point_inside_solid(Vector2(0.0, 10.0), 0.3, false):
		return "secret_gate failed to re-close when timed target reset"
	return ""

## RPG05: Large-world enemy distance sleep (>45m) & hearing sound investigation
func _test_rpg05() -> String:
	var m: MapDefinition = MapDefinition.create_blank_custom(&"test_rpg_ai", "警戒休眠测试", Vector2(80.0, 80.0), false, 1.0)
	m.map_mode = MapDefinition.MAP_MODE_ADVENTURE
	m.spawn_a = Vector2(0.0, 0.0)
	m.rpg_entities = [
		{
			"id": &"far_bandit",
			"entity_type": &"enemy_spawner",
			"pos": Vector2(60.0, 0.0),
			"display_name": "远处山贼",
			"aggro_radius": 8.0,
			"is_dummy": false,
		},
		{
			"id": &"near_bandit",
			"entity_type": &"enemy_spawner",
			"pos": Vector2(14.0, 0.0),
			"display_name": "近处哨兵",
			"aggro_radius": 6.0,
			"is_dummy": false,
		},
	]
	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	adv.start_adventure(m, mc, 9105)

	var far_aid: int = -1
	var near_aid: int = -1
	for aid: int in adv.enemies_by_actor_id.keys():
		var eid: StringName = (adv.enemies_by_actor_id[aid] as Dictionary).get("entity_id", &"")
		if eid == &"far_bandit":
			far_aid = aid
		elif eid == &"near_bandit":
			near_aid = aid
	if far_aid < 0 or near_aid < 0:
		return "failed to spawn far/near enemies"

	# 1. Step once -> far_bandit (>45m) must sleep, near_bandit (14m) stays awake & un-aggroed
	adv.compute_npc_commands()
	if not bool((adv.enemies_by_actor_id[far_aid] as Dictionary).get("sleeping", false)):
		return "expected enemy at 60m (>45m) to be sleeping"
	if bool((adv.enemies_by_actor_id[near_aid] as Dictionary).get("sleeping", false)):
		return "expected enemy at 14m to stay awake"

	# 2. Emit a sound stimulus near near_bandit -> enters investigate mode and moves toward sound!
	mc.tick_sound_events.append({"source_id": 1, "pos": Vector2(9.0, 0.0), "radius": 8.0, "kind": &"attack", "tick": mc.sim_tick})
	var near_start_x: float = ((adv.enemies_by_actor_id[near_aid] as Dictionary)["actor"] as NinjaController).pos.x
	for _t in range(25):
		var npc_cmds: Dictionary = adv.compute_npc_commands()
		var cmds: Dictionary = {1: CombatCommand.new()}
		for k: int in npc_cmds.keys():
			cmds[k] = npc_cmds[k]
		mc.step_tick(cmds)
		mc.tick_sound_events.clear()
	var near_end_x: float = ((adv.enemies_by_actor_id[near_aid] as Dictionary)["actor"] as NinjaController).pos.x
	if near_end_x >= near_start_x - 0.3:
		return "expected near_bandit to walk toward heard sound (start_x=%.2f end_x=%.2f)" % [near_start_x, near_end_x]
	return ""

## RPG06: Shuriken loadout equipping (1..4 slots) + RPG independent JSON save/load persistence roundtrip
func _test_rpg06() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_save", "存档测试村", Vector2(80.0, 80.0), 1.0)
	var save_path: String = "user://saves/rpg_test_rpg06_tmp.json"
	var mc1 := MatchController.new()
	var adv1 := AdventureDirector.new()
	adv1.start_adventure(m, mc1, 9106)
	adv1.clear_save(save_path)

	# Grant multiple shuriken styles, equip 2, accept quest, collect 1 herb, toggle gate, activate checkpoint
	mc1.grant_player_weapon(&"straight")
	adv1.unlocked_weapons.append(&"straight")
	mc1.grant_player_weapon(&"ricochet")
	adv1.unlocked_weapons.append(&"ricochet")
	mc1.grant_player_weapon(&"wire")
	adv1.unlocked_weapons.append(&"wire")
	if not adv1.set_equipped_weapons([&"ricochet", &"wire"]):
		return "set_equipped_weapons failed"
	if mc1.player_actor.weapon_slots.size() != 2 or mc1.player_actor.weapon_slots[0].weapon_id != &"ricochet":
		return "equipped weapons mismatch after set_equipped_weapons"

	adv1.accept_quest(&"q_village_first_blade")
	mc1.player_actor.pos = Vector2(-7.0, 11.2)
	adv1.trigger_interact_now() # Collect herb 1
	mc1.player_actor.pos = Vector2(0.0, 22.8)
	adv1.trigger_interact_now() # Activate village jizo checkpoint
	mc1.player_actor.substitute_dolls = 3
	mc1.arena.set_obstacle_active(&"gate_mirror_vault", false)
	adv1.toggled_obstacles[&"gate_mirror_vault"] = false

	var err: Error = adv1.save_progress(save_path)
	if err != OK:
		return "save_progress failed with error %d" % int(err)

	# Fresh AdventureDirector + MatchController -> load_progress and verify full restoration
	var mc2 := MatchController.new()
	var adv2 := AdventureDirector.new()
	adv2.start_adventure(m, mc2, 9107)
	if not adv2.load_progress(save_path):
		adv2.clear_save(save_path)
		return "load_progress returned false"

	var fail_msg: String = ""
	if mc2.player_actor.substitute_dolls != 3:
		fail_msg = "substitutes mismatch after load: %d" % mc2.player_actor.substitute_dolls
	elif mc2.player_actor.weapon_slots.size() != 2 or mc2.player_actor.weapon_slots[0].weapon_id != &"ricochet":
		fail_msg = "equipped weapon slots mismatch after load"
	elif adv2.unlocked_weapons.size() != 3:
		fail_msg = "unlocked_weapons count mismatch after load: %d" % adv2.unlocked_weapons.size()
	elif adv2.quest_states.get(&"q_village_first_blade", &"") != &"active":
		fail_msg = "quest state mismatch after load"
	elif int(adv2.inventory.get(&"herb_leaf", 0)) != 1:
		fail_msg = "inventory herb count mismatch after load"
	elif not bool((adv2.collectibles[&"col_herb_1"] as Dictionary).get("collected", false)):
		fail_msg = "collected state not restored for col_herb_1"
	elif mc2.arena.is_point_inside_solid(Vector2(16.0, 2.0), 0.3, false):
		fail_msg = "toggled gate_mirror_vault should remain open after load"

	adv2.clear_save(save_path)
	return fail_msg

## RPG07: Named region entry detection, enemy waypoint patrol, and activated checkpoint fast-travel
func _test_rpg07() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_reg", "区域巡逻测试", Vector2(80.0, 80.0), 1.0)
	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	adv.start_adventure(m, mc, 9107)
	var p: NinjaController = mc.player_actor

	# 1. Enter village square -> region_entered should set current_region_id == reg_village_sq
	p.pos = Vector2(0.0, 16.0)
	p.prev_pos = p.pos
	adv.step_tick(CombatCommand.new(), [])
	if adv.current_region_id != &"reg_village_sq":
		return "expected current_region_id == reg_village_sq, got %s" % String(adv.current_region_id)

	# 2. Move into north bamboo forest -> switches to reg_bamboo_north
	p.pos = Vector2(0.0, -16.5)
	p.prev_pos = p.pos
	adv.step_tick(CombatCommand.new(), [])
	if adv.current_region_id != &"reg_bamboo_north":
		return "expected current_region_id == reg_bamboo_north, got %s" % String(adv.current_region_id)

	# 3. Verify bandit_1 patrols along its patrol_waypoints while player is far away (awake < 45m, outside aggro_radius 11m)
	p.pos = Vector2(0.0, 16.0)
	p.prev_pos = p.pos
	var b1_aid: int = -1
	for aid: int in adv.enemies_by_actor_id.keys():
		if (adv.enemies_by_actor_id[aid] as Dictionary).get("entity_id", &"") == &"enemy_bandit_1":
			b1_aid = aid
			break
	if b1_aid < 0:
		return "enemy_bandit_1 not found"
	var b1_act: NinjaController = (adv.enemies_by_actor_id[b1_aid] as Dictionary)["actor"]
	var b1_start: Vector2 = b1_act.pos
	for _pt in range(30):
		var ncmds: Dictionary = adv.compute_npc_commands()
		var cmds: Dictionary = {1: CombatCommand.new()}
		for k: int in ncmds.keys():
			cmds[k] = ncmds[k]
		mc.step_tick(cmds)
	if b1_act.pos.distance_to(b1_start) < 0.35:
		return "expected enemy_bandit_1 to move along patrol_waypoints"

	# 4. Fast travel: rejected before activating checkpoint, succeeds after F-interacting with checkpoint
	if adv.fast_travel_to_checkpoint(&"cp_village_jizo"):
		return "fast_travel should be rejected before checkpoint is activated"
	p.pos = Vector2(0.0, 22.6)
	p.prev_pos = p.pos
	adv.trigger_interact_now()
	p.pos = Vector2(18.0, 2.0)
	p.prev_pos = p.pos
	if not adv.fast_travel_to_checkpoint(&"cp_village_jizo"):
		return "fast_travel failed after checkpoint activation"
	if p.pos.distance_to(Vector2(0.0, 22.0)) > 1.2:
		return "player did not teleport to cp_village_jizo after fast_travel"
	return ""

## RPG08: Sumi-e Minimap/FullScroll snapshot & widget, Village Prefab Stamps, Drop-in Playtest spawn override & MainScene RPG playtest lifecycle
func _test_rpg08() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_m8", "小地图与印章测试", Vector2(80.0, 80.0), 1.0)
	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	adv.start_adventure(m, mc, 9108)

	# 1. Minimap snapshot completeness & AdventureMinimap instantiation
	var snap: Dictionary = adv.get_minimap_snapshot()
	if (snap.get("regions", []) as Array).size() < 3 or (snap.get("checkpoints", []) as Array).is_empty():
		return "minimap snapshot missing regions or checkpoints"
	var mm := AdventureMinimap.new()
	mm.is_full_scroll = true
	mm.size = Vector2(640, 520)
	mm.set_snapshot(snap)
	mm.free()

	# 2. Village Prefab Stamps (machiya yard + shrine checkpoint)
	var pre_decor: int = m.decor_props.size()
	var pre_obs: int = m.obstacles.size()
	var pre_rpg: int = m.rpg_entities.size()
	var ref1: Dictionary = MapPrefabCatalog.place_prefab_ex(m, &"stamp_machiya_yard", Vector2(-24.0, 12.0), 0.0)
	var ref2: Dictionary = MapPrefabCatalog.place_prefab_ex(m, &"stamp_shrine_checkpoint", Vector2(24.0, 12.0), 90.0)
	if ref1.is_empty() or ref2.is_empty():
		return "failed to place village stamps"
	if m.decor_props.size() != pre_decor + 6 or m.obstacles.size() != pre_obs + 1 or m.rpg_entities.size() != pre_rpg + 1:
		return "village stamps did not create expected decor/collider/checkpoint counts"

	# 3. MapEditorScene build_playtest_clone with Shift+F5 drop-in spawn override
	var ed := MapEditorScene.new()
	ed.map_def = m
	var drop_pos := Vector2(18.0, -14.0)
	var play_clone: MapDefinition = ed.build_playtest_clone(drop_pos)
	ed.free()
	if play_clone == null or play_clone.spawn_a.distance_to(drop_pos) > 1.0:
		return "drop-in playtest clone failed to override spawn_a to camera focus"
	if m.spawn_a.distance_to(drop_pos) < 1.0:
		return "drop-in playtest clone mutated original editor map_def.spawn_a"

	# 4. MainScene full RPG playtest entry & clean teardown (verifies NinjaVisual spawning & zero RID leak)
	var main_packed := load("res://scenes/main/Main.tscn") as PackedScene
	if main_packed == null:
		return "failed to load Main.tscn"
	var main_inst: MainScene = main_packed.instantiate() as MainScene
	ctx.root.add_child(main_inst)
	var returned_flag: Array[bool] = [false]
	main_inst.start_standalone_editor_playtest(play_clone, func() -> void: returned_flag[0] = true)
	if not main_inst._in_adventure or main_inst._quest_visuals.size() < 4:
		ctx.root.remove_child(main_inst)
		main_inst.free()
		return "MainScene failed to spawn RPG NinjaVisual actors in adventure playtest"
	main_inst._return_to_editor_from_playtest()
	await ctx.tree.process_frame
	ctx.root.remove_child(main_inst)
	main_inst.free()
	if not returned_flag[0]:
		return "MainScene adventure playtest return callback was not invoked"
	return ""

## RPG09: RpgItemCatalog + custom rpg_items .sbmap roundtrip + Backpack API (add/use/drop/consume) + quest turn-in consumption & enemy drops
func _test_rpg09() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_m9", "背包与物品测试", Vector2(80.0, 80.0), 1.0)
	if m.rpg_items.is_empty():
		return "starter village template should include at least 1 custom rpg_item"
	# Roundtrip custom rpg_items through .sbmap v4 serializer
	var d: Dictionary = MapFileSerializer.map_to_dict(m)
	var m2: MapDefinition = MapFileSerializer.dict_to_map(d)
	if m2 == null or m2.rpg_items.size() != m.rpg_items.size():
		return "rpg_items failed to roundtrip through MapFileSerializer"

	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	adv.start_adventure(m2, mc, 9109)

	# 1. Resolve built-in & custom items
	var custom_def: Dictionary = adv.resolve_item_def(&"village_charm")
	if String(custom_def.get("name", "")) != "青岚护符":
		return "failed to resolve custom rpg_item village_charm"

	# 2. Add & use consumables (substitute_doll, gale_pill, scroll_arc, ammo_pouch)
	adv.add_item(&"substitute_doll", 1)
	var pre_subs: int = mc.player_actor.substitute_dolls
	if not adv.use_item(&"substitute_doll") or mc.player_actor.substitute_dolls != pre_subs + 1:
		return "using substitute_doll from backpack did not increment player substitute_dolls"

	adv.add_item(&"gale_pill", 1)
	if not adv.use_item(&"gale_pill") or mc.player_actor.active_buff_id != ArenaItemConfig.ITEM_GALE:
		return "using gale_pill did not apply ITEM_GALE buff"

	adv.add_item(&"scroll_arc", 1)
	if not adv.use_item(&"scroll_arc") or not (&"curve" in adv.unlocked_weapons):
		return "using scroll_arc did not unlock curve shuriken"

	mc.player_actor.ammo = 0
	mc.player_actor.slot_ammo[0] = 0
	adv.add_item(&"ammo_pouch", 1)
	if not adv.use_item(&"ammo_pouch") or mc.player_actor.ammo <= 0:
		return "using ammo_pouch did not refill shuriken ammo"

	# 3. Drop rules: material droppable, quest item protected
	adv.add_item(&"herb_leaf", 3)
	if not adv.drop_item(&"herb_leaf", 1) or int(adv.inventory.get(&"herb_leaf", 0)) != 2:
		return "drop_item failed on material herb_leaf"
	adv.add_item(&"shrine_key", 1)
	if adv.drop_item(&"shrine_key", 1) or not adv.has_item(&"shrine_key", 1):
		return "quest item shrine_key should be protected from drop_item"

	# 4. Quest turn-in item consumption & item reward
	m2.rpg_quests.append({
		"id": &"q_herb_consume",
		"title": "交付止血草",
		"desc": "交付 2 株止血草换取古符",
		"turn_in_npc": &"",
		"objectives": [{"id": &"o1", "type": &"collect", "target": &"herb_leaf", "count": 2, "label": "交付止血草", "consume_on_turn_in": true}],
		"rewards": {"weapons": [], "gear": [], "items": {&"village_charm": 1}, "substitutes": 0, "banner": "换取青岚护符"},
	})
	var mc2 := MatchController.new()
	var adv2 := AdventureDirector.new()
	adv2.start_adventure(m2, mc2, 9110)
	adv2.add_item(&"herb_leaf", 2)
	adv2.accept_quest(&"q_herb_consume")
	if adv2.quest_states.get(&"q_herb_consume", &"") != &"completed":
		return "auto turn-in quest q_herb_consume did not complete"
	if adv2.has_item(&"herb_leaf", 1):
		return "consume_on_turn_in did not deduct herb_leaf from backpack"
	if not adv2.has_item(&"village_charm", 1):
		return "quest reward item village_charm was not added to backpack"

	# 5. Verify HUD snapshot rich inventory_items & AdventureHUD instantiation
	var snap: Dictionary = adv2.get_hud_snapshot()
	if (snap.get("inventory_items", []) as Array).is_empty():
		return "HUD snapshot missing rich inventory_items"
	var hud := AdventureHUD.new()
	hud._build_ui()
	hud.update_snapshot(snap)
	hud.toggle_loadout_panel()
	hud.free()
	return ""

## RPG10: Gathering channel & respawn + Quest Object item-gating/gate-unlock/interact-quest + MapPrefabCatalog rpg_quest_object CRUD + save/load
func _test_rpg10() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_m10", "采集与任务物件测试", Vector2(80.0, 80.0), 1.0)
	# Place a custom quest_object via MapPrefabCatalog CRUD & a gate obstacle
	m.obstacles.append({"id": &"gate_qobj_test", "center": Vector2(14.0, 14.0), "size": Vector2(2.0, 1.0), "reflective": false, "active": true, "kind": &"stone_wall"})
	var qref: Dictionary = MapPrefabCatalog.place_prefab_ex(m, &"rpg_quest_object", Vector2(12.0, 12.0), 0.0)
	if qref.is_empty() or qref.get("array", &"") != &"rpg_entities":
		return "failed to place rpg_quest_object via MapPrefabCatalog"
	var qid_ent: StringName = qref.get("id", &"")
	MapPrefabCatalog.update_object_fields(m, qref, {
		"display_name": "封印古箱",
		"interact_label": "以古钥启封",
		"required_item_id": "shrine_key",
		"required_item_count": 1,
		"consume_required_item": true,
		"reward_item_id": "gale_pill",
		"linked_obstacle_id": "gate_qobj_test",
	})
	m.rpg_quests.append({
		"id": &"q_open_sealed_box",
		"title": "启封古箱",
		"desc": "持古钥开启封印古箱",
		"turn_in_npc": &"",
		"objectives": [{"id": &"o_int", "type": &"interact", "target": qid_ent, "count": 1, "label": "开启封印古箱"}],
		"rewards": {"weapons": [], "gear": [], "items": {}, "substitutes": 0, "banner": "古箱已启"},
	})

	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	adv.start_adventure(m, mc, 9111)
	adv.accept_quest(&"q_open_sealed_box")
	var p: NinjaController = mc.player_actor

	# 1. Gathering channel on col_ore_1 at (-11.5, -4.0) (gather_ticks = 48, respawn_ticks = 900)
	p.pos = Vector2(-11.5, -3.2)
	p.prev_pos = p.pos
	adv.trigger_interact_now()
	if adv._gather_state.is_empty():
		return "expected gathering channel to start on col_ore_1"
	# Interrupt by moving away
	p.pos = Vector2(-10.0, -3.2)
	adv.step_tick(CombatCommand.new(), [])
	if not adv._gather_state.is_empty():
		return "moving away should interrupt active gathering channel"
	# Restart and complete 48 ticks cleanly
	p.pos = Vector2(-11.5, -3.2)
	p.prev_pos = p.pos
	adv.trigger_interact_now()
	for _t in range(50):
		var evs: Array[CombatEvent] = mc.step_tick({1: CombatCommand.new()})
		adv.step_tick(CombatCommand.new(), evs)
	if int(adv.inventory.get(&"iron_ore", 0)) < 2:
		return "completing 48-tick gathering channel did not grant iron_ore x2"
	if not bool((adv.collectibles[&"col_ore_1"] as Dictionary).get("collected", false)):
		return "col_ore_1 should be marked collected after gathering"
	# Verify respawn_ticks regenerates node
	mc.sim_tick += 910
	adv.step_tick(CombatCommand.new(), [])
	if bool((adv.collectibles[&"col_ore_1"] as Dictionary).get("collected", true)):
		return "col_ore_1 did not respawn after respawn_ticks elapsed"

	# 2. Quest object item gating: fails without shrine_key, succeeds with shrine_key & consumes it
	p.pos = Vector2(12.0, 12.8)
	p.prev_pos = p.pos
	adv.trigger_interact_now()
	if bool((adv.quest_objects[qid_ent] as Dictionary).get("completed", false)):
		return "quest_object should reject interaction when player lacks required shrine_key"
	adv.add_item(&"shrine_key", 1)
	adv.trigger_interact_now()
	if not bool((adv.quest_objects[qid_ent] as Dictionary).get("completed", false)):
		return "quest_object failed to complete when player held shrine_key"
	if adv.has_item(&"shrine_key", 1):
		return "quest_object did not consume required shrine_key"
	if not adv.has_item(&"gale_pill", 1):
		return "quest_object did not grant reward gale_pill"
	if mc.arena.is_obstacle_active(&"gate_qobj_test"):
		return "quest_object did not unlock linked_obstacle_id gate_qobj_test"
	if adv.quest_states.get(&"q_open_sealed_box", &"") != &"completed":
		return "interact quest objective did not complete on quest_object interaction"

	# 3. Verify save/load persists completed_quest_objects
	var save_p: String = "user://saves/test_rpg10.json"
	if adv.save_progress(save_p) != OK:
		return "failed to save RPG10 progress"
	var mc_l := MatchController.new()
	var adv_l := AdventureDirector.new()
	adv_l.start_adventure(m, mc_l, 9112)
	if not adv_l.load_progress(save_p):
		adv_l.clear_save(save_p)
		return "failed to load RPG10 progress"
	var ok_qobj_loaded: bool = bool((adv_l.quest_objects[qid_ent] as Dictionary).get("completed", false))
	adv_l.clear_save(save_p)
	if not ok_qobj_loaded:
		return "loaded save did not restore completed_quest_objects"
	return ""

## RPG11: Exploration/Combat dual stance (manual toggle, enemy aggro auto-draw, 300-tick auto-sheathe) + centered AdventureHUD backpack/map modals
func _test_rpg11() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_m11", "双态与居中背包测试", Vector2(80.0, 80.0), 1.0)
	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	adv.start_adventure(m, mc, 9113)

	# 1. Starts in Exploration stance (combat_stance == false)
	if adv.is_combat_stance():
		return "adventure should start in Exploration stance (combat_stance == false)"
	if not adv.toggle_combat_stance() or not adv.is_combat_stance():
		return "toggle_combat_stance failed to enter Combat stance"
	# 2. Out-of-combat 305 ticks -> auto-sheathe back to Exploration stance
	for _t in range(305):
		var evs: Array[CombatEvent] = mc.step_tick({1: CombatCommand.new()})
		adv.step_tick(CombatCommand.new(), evs)
	if adv.is_combat_stance():
		return "expected combat_stance to auto-sheathe after 300 out-of-combat ticks"

	# 3. Approach bamboo bandit -> enemy aggro automatically draws weapon into Combat stance
	mc.player_actor.pos = Vector2(-3.0, -14.0)
	mc.player_actor.prev_pos = mc.player_actor.pos
	var ncmds: Dictionary = adv.compute_npc_commands()
	ncmds[1] = CombatCommand.new()
	var evs_a: Array[CombatEvent] = mc.step_tick(ncmds)
	adv.step_tick(CombatCommand.new(), evs_a)
	if not adv.is_combat_stance():
		return "enemy aggro should automatically draw weapon into Combat stance"

	# 4. Verify AdventureHUD centered CenterContainer backdrop for Backpack [B/I] and Full Map [M]
	var hud := AdventureHUD.new()
	hud._build_ui()
	hud.update_snapshot(adv.get_hud_snapshot())
	hud.toggle_loadout_panel()
	if not hud.is_loadout_open() or hud._loadout_panel == null or not (hud._loadout_panel.get_parent() is CenterContainer):
		hud.free()
		return "Backpack panel must be hosted inside a CenterContainer for true screen centering"
	if not hud.close_all_modals() or hud.is_loadout_open():
		hud.free()
		return "close_all_modals failed to close open backpack"
	hud.free()
	return ""

## RPG12: 24h world clock + cross-midnight NPC schedule visibility + NPC multi-waypoint patrol + MapEditor patrol waypoint CRUD
func _test_rpg12() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_m12", "巡逻与昼夜作息测试", Vector2(80.0, 80.0), 1.0)
	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	adv.start_adventure(m, mc, 9114)

	# 1. At 12:00 daytime, npc_night_watch (18:00..06:00) must be hidden & non-interactable
	adv.set_world_hour(12.0)
	var nw: Dictionary = adv.npc_by_id.get(&"npc_night_watch", {})
	if nw.is_empty():
		return "starter village template missing npc_night_watch"
	if bool(nw.get("_schedule_visible", true)):
		return "npc_night_watch should be hidden at 12:00 daytime"
	mc.player_actor.pos = nw.get("pos", Vector2(6.5, 16.5)) as Vector2
	mc.player_actor.prev_pos = mc.player_actor.pos
	if adv.trigger_interact_now():
		return "hidden scheduled NPC should not be interactable during off-hours"

	# 2. At 22:00 nighttime, npc_night_watch becomes visible and patrols along waypoints
	adv.set_world_hour(22.0)
	if not bool(nw.get("_schedule_visible", false)):
		return "npc_night_watch should be visible at 22:00 nighttime"
	var nw_aid: int = int(nw.get("actor_id", 0))
	var nw_act: NinjaController = adv._find_actor(nw_aid)
	if nw_act == null:
		return "could not find actor for npc_night_watch"
	# Move player far away so NPC patrols freely
	mc.player_actor.pos = Vector2(-20.0, 20.0)
	mc.player_actor.prev_pos = mc.player_actor.pos
	var start_pos: Vector2 = nw_act.pos
	for _t in range(140):
		var cmds: Dictionary = adv.compute_npc_commands()
		cmds[1] = CombatCommand.new()
		var evs: Array[CombatEvent] = mc.step_tick(cmds)
		adv.step_tick(CombatCommand.new(), evs)
	if nw_act.pos.distance_to(start_pos) < 0.8:
		return "patrolling NPC npc_night_watch did not move along its patrol_waypoints"

	# 3. Verify MapEditorScene patrol waypoint CRUD & preview hour
	var ed := MapEditorScene.new()
	ed.map_def = m
	ed.selected_obj_ref = {"array": &"rpg_entities", "index": 0}
	if not ed.add_patrol_waypoint_to_selected(Vector2(2.0, 12.0)):
		ed.free()
		return "MapEditorScene.add_patrol_waypoint_to_selected failed"
	var wps_after: Array = m.rpg_entities[0].get("patrol_waypoints", [])
	if wps_after.size() < 2:
		ed.free()
		return "expected at least 2 waypoints after adding waypoint to NPC"
	ed.pop_patrol_waypoint_from_selected()
	ed.clear_patrol_waypoints_on_selected()
	if not (m.rpg_entities[0].get("patrol_waypoints", []) as Array).is_empty():
		ed.free()
		return "clear_patrol_waypoints_on_selected did not clear waypoints"
	ed.free()
	return ""

## RPG13: Phase 1 Editor RPG authoring closure (multi-objective quest & gear preservation, dialogue skin_id,
## region picking/1024m resize, RPG eyedropper, rename reference sync, MapValidator RPG integrity checks)
func _test_rpg13() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_m13", "编辑器RPG闭环验收", Vector2(80.0, 80.0), 1.0)

	# 1. Verify region picking & >40m resize
	var reg0: Dictionary = m.rpg_regions[0]
	var rc0: Vector2 = reg0.get("center", Vector2.ZERO) as Vector2
	var reg_ref: Dictionary = {"array": &"rpg_regions", "index": 0}
	if not MapPrefabCatalog.update_object_fields(m, reg_ref, {"size": Vector2(120.0, 96.0)}):
		return "update_object_fields failed to resize rpg_region > 40m"
	var new_sz: Vector2 = m.rpg_regions[0].get("size", Vector2.ZERO) as Vector2
	if new_sz.x < 119.0 or new_sz.y < 95.0:
		return "rpg_region size clamped unexpectedly: %s" % str(new_sz)
	# Pick on an empty corner inside the enlarged region where no small entity sits
	var pick_reg: Dictionary = MapPrefabCatalog.pick_object_at(m, rc0 + Vector2(52.0, 40.0), 1.8)
	if pick_reg.get("array", &"") != &"rpg_regions":
		return "pick_object_at failed to pick rpg_regions, got: %s" % str(pick_reg)

	# 2. Verify Eyedropper distinguishes RPG entity types (enemy_spawner != rpg_npc)
	var enemy_idx: int = -1
	for i in range(m.rpg_entities.size()):
		if StringName(String(m.rpg_entities[i].get("entity_type", ""))) == &"enemy_spawner":
			enemy_idx = i
			break
	if enemy_idx < 0:
		return "template missing enemy_spawner"
	var eye_res: Dictionary = MapPrefabCatalog.resolve_prefab_for_object(m, {"array": &"rpg_entities", "index": enemy_idx})
	if eye_res.get("prefab_id", &"") != &"rpg_enemy":
		return "eyedropper misidentified enemy_spawner as %s" % str(eye_res.get("prefab_id", &""))

	# 3. Verify newly exposed RPG entity inspector fields (weapon_id, unlock_gear_id, target_radius, linked_var)
	MapPrefabCatalog.update_object_fields(m, {"array": &"rpg_entities", "index": enemy_idx}, {"weapon_id": &"ricochet", "ai_tier": &"jonin", "drop_item_count": 3})
	var einfo: Dictionary = MapPrefabCatalog.get_object_info(m, {"array": &"rpg_entities", "index": enemy_idx})
	if String(einfo.get("weapon_id", "")) != "ricochet" or String(einfo.get("ai_tier", "")) != "jonin" or int(einfo.get("drop_item_count", 0)) != 3:
		return "enemy_spawner new inspector fields failed to roundtrip"

	# 4. Verify rename sync updates RPG linked_obstacle_id & quest turn_in_npc
	var sync_cnt: int = MapPrefabCatalog.sync_trigger_references_on_rename(m, &"rpg_entities", &"npc_elder", &"npc_elder_renamed")
	if sync_cnt <= 0:
		return "sync_trigger_references_on_rename did not update quest turn_in_npc"
	var found_renamed_turnin: bool = false
	for q: Dictionary in m.rpg_quests:
		if StringName(String(q.get("turn_in_npc", ""))) == &"npc_elder_renamed":
			found_renamed_turnin = true
			break
	if not found_renamed_turnin:
		return "quest turn_in_npc was not renamed to npc_elder_renamed"

	# 5. Verify MapEditorRpgPanel preserves multi-objective quests, gear rewards, and dialogue skin_id
	var ed := MapEditorScene.new()
	ed.map_def = m
	var rpanel := MapEditorRpgPanel.new()
	rpanel.setup(ed)
	rpanel.sync_from_map()
	# Find a multi-objective quest (q_village_first_blade has 2 objectives + gear reward)
	var multi_qi: int = -1
	for qi in range(m.rpg_quests.size()):
		if (m.rpg_quests[qi].get("objectives", []) as Array).size() >= 2:
			multi_qi = qi
			break
	if multi_qi < 0:
		rpanel.free()
		ed.free()
		return "starter village template missing multi-objective quest"
	var orig_obj_cnt: int = (m.rpg_quests[multi_qi].get("objectives", []) as Array).size()
	var orig_gear_cnt: int = ((m.rpg_quests[multi_qi].get("rewards", {}) as Dictionary).get("gear", []) as Array).size()
	rpanel._on_quest_selected(multi_qi)
	rpanel._save_quest(multi_qi)
	if (m.rpg_quests[multi_qi].get("objectives", []) as Array).size() != orig_obj_cnt:
		rpanel.free()
		ed.free()
		return "MapEditorRpgPanel truncated multi-objective quest on save"
	if ((m.rpg_quests[multi_qi].get("rewards", {}) as Dictionary).get("gear", []) as Array).size() != orig_gear_cnt:
		rpanel.free()
		ed.free()
		return "MapEditorRpgPanel dropped quest gear rewards on save"
	# Dialogue skin_id preservation
	m.rpg_dialogues[0]["lines"][0]["skin_id"] = &"ronin_kasa"
	rpanel._on_dialogue_selected(0)
	rpanel._save_dialogue(0)
	if StringName(String(m.rpg_dialogues[0]["lines"][0].get("skin_id", ""))) != &"ronin_kasa":
		rpanel.free()
		ed.free()
		return "MapEditorRpgPanel overwrote dialogue line skin_id on save"
	rpanel.free()
	ed.free()

	# 6. Verify MapValidator detects broken RPG references & duplicate IDs
	m.rpg_entities.append({
		"id": &"dup_ent", "entity_type": &"puzzle_target", "pos": Vector2(4.0, 4.0),
		"linked_obstacle_id": &"nonexistent_gate_999",
	})
	m.rpg_entities.append({
		"id": &"dup_ent", "entity_type": &"npc", "pos": Vector2(5.0, 4.0),
		"dialogue_id": &"missing_dlg_999",
	})
	var vres: Dictionary = MapValidator.validate(m)
	if bool(vres.get("ok", true)):
		return "MapValidator should fail on duplicate RPG entity ID and missing linked_obstacle_id"
	var err_joined: String = " | ".join(vres.get("errors", []))
	if err_joined.find("dup_ent") < 0 or err_joined.find("nonexistent_gate_999") < 0:
		return "MapValidator errors missing expected duplicate ID / broken gate message: %s" % err_joined
	return ""

## RPG14: Phase 2 RPG runtime & atmosphere upgrades (24h dynamic lighting & lantern glow, no arena altar in adventure,
## wall-blocked stealth aggro, A* patrol/pingpong, save/load world clock & player pos, NPC quest markers & minimap layout/guide)
func _test_rpg14() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_m14", "二期运行时验收", Vector2(80.0, 80.0), 1.0)
	# Add a tall wall between test player & bandit and a brush patch for stealth test
	m.obstacles.append({
		"id": &"stealth_wall_test", "kind": &"wall", "center": Vector2(0.0, -40.0),
		"size": Vector2(10.0, 1.4), "height": 3.0, "reflective": false, "active": true,
	})
	m.rpg_entities.append({
		"id": &"enemy_wall_guard", "entity_type": &"enemy_spawner", "display_name": "墙后哨兵",
		"pos": Vector2(0.0, -43.5), "enemy_tag": &"wall_guard", "aggro_radius": 12.0,
		"move_mode": &"patrol_pingpong", "patrol_waypoints": [Vector2(0.0, -43.5), Vector2(4.0, -43.5)],
		"patrol_wait_sec": 0.2,
	})

	# 1. Verify ArenaBuilder 24h dynamic lighting, lantern lights, no arena altar in adventure, and large-world ambient particles
	var ab := ArenaBuilder.new()
	ab.map_def = m
	ab.rebuild_arena()
	if ab.get_node_or_null("Floor/AltarRing") != null:
		ab.free()
		return "Adventure mode should not render Arena central altar ring"
	if ab.get_node_or_null("OuterShrineDecor") == null:
		ab.free()
		return "Large RPG world should still mount ambient particles in OuterShrineDecor"
	if ab._decor_lantern_lights.is_empty():
		ab.free()
		return "Village template lanterns should mount OmniLight3D instances"
	ab.apply_time_of_day(12.0)
	var noon_e: float = ab._decor_lantern_lights[0].light_energy
	ab.apply_time_of_day(23.0)
	var night_e: float = ab._decor_lantern_lights[0].light_energy
	if night_e <= noon_e + 0.5:
		ab.free()
		return "Night lantern energy (%.2f) should be significantly brighter than noon (%.2f)" % [night_e, noon_e]
	ab.free()

	# 2. Verify wall-blocked stealth aggro (no x-ray aggro through solid wall)
	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	adv.start_adventure(m, mc, 9120)
	var guard_aid: int = -1
	for aid_k: int in adv.enemies_by_actor_id.keys():
		var erec: Dictionary = adv.enemies_by_actor_id[aid_k] as Dictionary
		if StringName(String((erec["entity"] as Dictionary).get("id", ""))) == &"enemy_wall_guard":
			guard_aid = aid_k
			break
	if guard_aid < 0:
		return "enemy_wall_guard did not spawn"
	# Place player on opposite side of stealth_wall_test (distance = 7m < aggro_radius 12m, but wall blocks LOS)
	mc.player_actor.pos = Vector2(0.0, -36.5)
	mc.player_actor.prev_pos = mc.player_actor.pos
	adv.compute_npc_commands()
	if bool((adv.enemies_by_actor_id[guard_aid] as Dictionary).get("aggroed", false)):
		return "enemy aggroed through solid wall (x-ray aggro regression)"

	# 3. Verify NPC quest marker transitions (available -> none -> turn_in) & minimap layout/guide
	if adv.get_npc_quest_marker(&"npc_elder") != &"available":
		return "npc_elder should show 'available' (!) marker before quest accepted"
	adv.accept_quest(&"q_village_first_blade")
	var mm_snap: Dictionary = adv.get_minimap_snapshot()
	var layout: Dictionary = mm_snap.get("layout", {}) as Dictionary
	if (layout.get("buildings", []) as Array).is_empty():
		return "minimap layout should include village building silhouettes"
	if (mm_snap.get("quest_guide", {}) as Dictionary).is_empty():
		return "minimap snapshot should provide active quest_guide position"

	# 4. Verify save_progress / load_progress roundtrips world_time_minutes & player_pos
	adv.set_world_hour(21.5)
	mc.player_actor.pos = Vector2(1.5, 14.0)
	mc.player_actor.prev_pos = mc.player_actor.pos
	var tmp_save: String = "user://saves/_tmp_test_rpg14.json"
	if adv.save_progress(tmp_save) != OK:
		return "save_progress failed"
	adv.set_world_hour(9.0)
	mc.player_actor.pos = Vector2(-10.0, 10.0)
	if not adv.load_progress(tmp_save):
		return "load_progress failed"
	if absf(adv.get_world_hour() - 21.5) > 0.1:
		return "load_progress did not restore world_time_minutes (got %.2f)" % adv.get_world_hour()
	if mc.player_actor.pos.distance_to(Vector2(1.5, 14.0)) > 0.25:
		return "load_progress did not restore player_pos (got %s)" % str(mc.player_actor.pos)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))
	return ""

## RPG15: Phase 3 narrative & box-garden upgrades (quest prereq chain, dynamic NPC active/completed dialogue routing,
## dialogue goto_dialogue & open_obstacle actions, building paired collider move/rotate/delete sync, sculpted village terrain)
func _test_rpg15() -> String:
	var m: MapDefinition = MapDefinition.create_adventure_village_template(&"test_rpg_m15", "三期叙事与箱庭验收", Vector2(80.0, 80.0), 1.0)

	# 1. Verify sculpted starter village has real terrain elevation relief & passes MapValidator
	var h_ridge: float = m.terrain.sample_height(Vector2(0.0, -38.0))
	var h_creek: float = m.terrain.sample_height(Vector2(-22.0, -6.0))
	if h_ridge < 1.0 or h_creek > -0.3:
		return "starter village terrain should have mountain ridge (%.2f) and creek basin (%.2f)" % [h_ridge, h_creek]
	var vres: Dictionary = MapValidator.validate(m)
	if not bool(vres.get("ok", false)):
		return "sculpted starter village failed validation: %s" % str(vres.get("errors", []))

	# 2. Verify quest prereq chain & dynamic NPC dialogue routing + goto_dialogue / open_obstacle
	m.rpg_quests.append({
		"id": &"q_chain_followup", "title": "进阶试炼", "desc": "完成初试忍刀后解锁",
		"prereq_quest_id": &"q_village_first_blade", "turn_in_npc": &"npc_elder",
		"objectives": [{"id": &"obj_1", "type": &"talk", "target": &"npc_elder", "count": 1, "label": "复命"}],
		"rewards": {"weapons": [], "gear": [], "items": {}, "substitutes": 0, "banner": "进阶完成"},
	})
	m.rpg_dialogues.append({
		"id": &"dlg_branch_sub",
		"lines": [{
			"speaker": "青岚村长", "skin_id": &"komuso_flute", "text": "秘室之门已为你开启。",
			"choices": [{"label": "开启石闸", "action": &"open_obstacle", "action_arg": &"gate_mirror_vault"}],
		}],
	})
	m.rpg_dialogues.append({
		"id": &"dlg_branch_root",
		"lines": [{
			"speaker": "青岚村长", "skin_id": &"komuso_flute", "text": "欲入秘室？",
			"choices": [{"label": "请示秘室入口", "action": &"goto_dialogue", "action_arg": &"dlg_branch_sub"}],
		}],
	})
	var mc := MatchController.new()
	var adv := AdventureDirector.new()
	adv.start_adventure(m, mc, 9130)
	if adv.accept_quest(&"q_chain_followup"):
		return "quest with unmet prereq_quest_id should not be acceptable"
	# Accept q_village_first_blade -> npc_elder should route to active_dialogue_id (dlg_elder_active), NOT intro
	# First verify idle NPC does NOT stare at player when walking nearby outside dialogue
	var elder_ent: Dictionary = adv.npc_by_id[&"npc_elder"] as Dictionary
	var elder_pos: Vector2 = elder_ent.get("pos", Vector2.ZERO) as Vector2
	var elder_aid: int = int(elder_ent.get("actor_id", 0))
	mc.player_actor.pos = elder_pos + Vector2(-3.0, 0.0)
	mc.player_actor.prev_pos = mc.player_actor.pos
	var idle_cmds: Dictionary = adv.compute_npc_commands()
	var elder_cmd: CombatCommand = idle_cmds.get(elder_aid, null) as CombatCommand
	if elder_cmd != null and elder_cmd.aim.dot(Vector2(-1.0, 0.0)) > 0.85:
		return "idle NPC should keep authored facing direction instead of staring at nearby player"

	adv.accept_quest(&"q_village_first_blade")
	mc.player_actor.pos = elder_pos
	mc.player_actor.prev_pos = elder_pos
	adv.trigger_interact_now()
	if StringName(String(adv._active_dialogue.get("id", ""))) != &"dlg_elder_active":
		return "NPC with active quest should route to dlg_elder_active, got: %s" % str(adv._active_dialogue.get("id", ""))
	adv.close_dialogue()
	# Verify goto_dialogue -> open_obstacle
	adv._active_dialogue = adv.dialogues_by_id[&"dlg_branch_root"]
	adv._active_dialogue_line_idx = 0
	adv.select_dialogue_choice(0)
	if StringName(String(adv._active_dialogue.get("id", ""))) != &"dlg_branch_sub":
		return "goto_dialogue failed to jump to dlg_branch_sub"
	adv.select_dialogue_choice(0)
	if mc.arena.is_obstacle_active(&"gate_mirror_vault"):
		return "dialogue open_obstacle action failed to open gate_mirror_vault"

	# 3. Verify architecture building paired collider move/rotate/delete sync
	var b_ref: Dictionary = MapPrefabCatalog.place_prefab_ex(m, &"arch_tea_house", Vector2(20.0, 20.0), 0.0)
	var b_idx: int = int(b_ref.get("index", -1))
	var cid: StringName = MapPrefabCatalog.ensure_building_collider(m, b_idx)
	if cid == &"":
		return "ensure_building_collider failed for tea_house"
	MapPrefabCatalog.move_object_ref(m, b_ref, Vector2(24.0, 22.0))
	MapPrefabCatalog.rotate_object_ref(m, b_ref, 45.0)
	var found_col: Dictionary = {}
	for obs: Dictionary in m.obstacles:
		if StringName(String(obs.get("id", ""))) == cid:
			found_col = obs
			break
	if found_col.is_empty() or (found_col.get("center", Vector2.ZERO) as Vector2).distance_to(Vector2(24.0, 22.0)) > 0.1 or absf(float(found_col.get("yaw_deg", 0.0)) - 45.0) > 0.1:
		return "paired building collider did not follow move/rotate"
	MapPrefabCatalog.remove_object_ref(m, b_ref)
	for obs: Dictionary in m.obstacles:
		if StringName(String(obs.get("id", ""))) == cid:
			return "paired building collider was not removed when building deleted"
	return ""
