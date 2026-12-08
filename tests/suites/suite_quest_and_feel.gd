extends RefCounted

## Quest campaign, game feel / AI / dojo, and character voice / announcer tests.

var runner: TestContext

func _init(p_runner: TestContext) -> void:
	runner = p_runner

func _test_q01() -> String:
	var all_ch: Array[Dictionary] = QuestCatalog.get_all_chapters()
	var main_ch: Array[Dictionary] = QuestCatalog.get_chapters_by_volume(QuestCatalog.VOL_MAIN)
	var scr_ch: Array[Dictionary] = QuestCatalog.get_chapters_by_volume(QuestCatalog.VOL_SCROLLS)
	if main_ch.size() != 3 or scr_ch.size() != 4 or all_ch.size() != 7:
		return "Expected 3 main + 4 scroll = 7 chapters, got %d+%d=%d" % [main_ch.size(), scr_ch.size(), all_ch.size()]

	# Verify all 11 ranged weapons are covered across chapters
	var seen_weapons: Dictionary = {}
	var seen_unlocks: Dictionary = {NinjaSkinDefinition.SKIN_SHADOW_MOON: true}
	var coop_steps: int = 0
	for ch: Dictionary in all_ch:
		for wid in ch.get("featured_weapons", []):
			seen_weapons[wid] = true
		for usid in ch.get("unlock_skins", []):
			if seen_unlocks.has(usid):
				return "Duplicate unlock skin across chapters: %s" % String(usid)
			seen_unlocks[usid] = true
		for st: Dictionary in ch.get("steps", []):
			var has_ally: bool = false
			var has_enemy: bool = false
			for sp: Dictionary in st.get("actors", []):
				if int(sp.get("team", 2)) == 1 and sp.get("brain", &"") == &"ally_coop":
					has_ally = true
				elif int(sp.get("team", 2)) == 2 and not bool(sp.get("dummy", false)):
					has_enemy = true
			if has_ally and has_enemy:
				coop_steps += 1
	for wid2: StringName in WeaponDefinition.ALL_RANGED_IDS:
		if not seen_weapons.has(wid2):
			return "Weapon %s not covered by QuestCatalog!" % String(wid2)
	if seen_unlocks.size() != 20:
		return "Expected 20 skins mapped (1 starter + 19 unlocks), got %d" % seen_unlocks.size()
	if coop_steps < 6:
		return "Expected >= 6 co-op 2v2 battles across quest, got %d" % coop_steps
	return ""

func _test_q02() -> String:
	var mdef := MapDefinition.load_map(MapDefinition.MAP_DOJO_COURTYARD)
	if mdef.map_id != MapDefinition.MAP_DOJO_COURTYARD or mdef.theme_id != &"dojo":
		return "Dojo courtyard map failed to load properly"
	var ab := ArenaBuilder.new()
	ab.map_def = mdef
	runner.root.add_child(ab)
	if ab.get_child_count() < 4:
		ab.get_parent().remove_child(ab); ab.free()
		return "Dojo ArenaBuilder built fewer than 4 root groups"
	ab.get_parent().remove_child(ab)
	ab.free()

	# Also verify Straw Training Dummy visual rig instantiates cleanly with exact 0.35m collider
	var nv := NinjaVisual.new()
	nv.configure_dummy(101)
	runner.root.add_child(nv)
	if not nv.is_dummy_visual or nv.rig_root == null or nv.guard_arc_mesh == null:
		nv.get_parent().remove_child(nv); nv.free()
		return "Straw dummy NinjaVisual failed to build rig/indicators"
	nv.get_parent().remove_child(nv)
	nv.free()
	return ""

func _test_q03() -> String:
	var mc := MatchController.new()
	var mdef := MapDefinition.load_map(MapDefinition.MAP_DOJO_COURTYARD)
	mc.start_quest_stage(mdef, &"heavy", Vector2(0.0, 5.0), Vector2(0.0, -1.0), 777)
	var dum := mc.add_quest_actor(101, "举盾重木人", 2, &"straight", Vector2(0.0, 0.0), Vector2(0.0, 1.0), true)
	dum.stamina = 40.0 # Normal heavy costs 45 stamina -> guard break & lethal!
	var p_cmd := CombatCommand.new()
	p_cmd.aim = Vector2(0.0, -1.0)
	p_cmd.throw_pressed = true
	var d_cmd := CombatCommand.new()
	d_cmd.aim = Vector2(0.0, 1.0)
	d_cmd.guard_held = true
	# Pre-enter guard for 25 ticks so perfect parry window has passed (normal guard)
	for _g in range(25):
		mc.step_tick({1: CombatCommand.new(), 101: d_cmd})
	for t in range(45):
		mc.step_tick({1: p_cmd if t == 0 else CombatCommand.new(), 101: d_cmd})
		if not dum.is_alive():
			break
	if dum.is_alive():
		return "Expected Heavy Fuma Shuriken to guard-break and kill 40-stamina shielded dummy!"
	return ""

func _test_q04() -> String:
	var mc := MatchController.new()
	var mdef := MapDefinition.load_map(MapDefinition.MAP_DOJO_COURTYARD)
	mc.start_quest_stage(mdef, &"straight", Vector2(-3.0, 0.0), Vector2(1.0, 0.0), 888)
	var ally := mc.add_quest_actor(10, "绯樱(友)", 1, &"boomerang", Vector2(0.0, 0.0), Vector2(1.0, 0.0), false)
	var enemy := mc.add_quest_actor(2, "敌忍", 2, &"straight", Vector2(4.0, 0.0), Vector2(-1.0, 0.0), false)
	# Player throws straight through ally toward enemy: ally (team=1) must NOT die, enemy (team=2) MUST die!
	var fire := CombatCommand.new(); fire.aim = Vector2(1.0, 0.0); fire.throw_pressed = true
	for t in range(40):
		mc.step_tick({1: fire if t == 0 else CombatCommand.new(), 10: CombatCommand.new(), 2: CombatCommand.new()})
		if not enemy.is_alive():
			break
	if not ally.is_alive():
		return "Friendly fire killed co-op teammate (team_id=1)!"
	if enemy.is_alive():
		return "Projectile passing teammate failed to kill enemy (team_id=2)!"
	return ""

func _test_q05() -> String:
	var prev_ch := AppSettings.completed_quest_chapters.duplicate()
	var prev_sk := AppSettings.unlocked_skin_ids.duplicate()
	var prev_free := AppSettings.free_unlock_all_skins
	AppSettings.reset_quest_progress()

	var mc := MatchController.new()
	var qd := QuestDirector.new()
	mc.combat_event_emitted.connect(qd.on_combat_event)
	mc.feedback_emitted.connect(qd.on_feedback_event)
	var cleared_box: Array = [false]
	qd.chapter_completed.connect(func(_s: Dictionary) -> void: cleared_box[0] = true)

	if not qd.start_chapter(&"main_01_dojo_basics", mc):
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Failed to start main_01_dojo_basics"

	# Step 0: Visit both waypoints + dodge
	mc.player_actor.pos = Vector2(-4.2, 2.2)
	qd.step_tick()
	mc.player_actor.pos = Vector2(4.2, 2.2)
	var dcmd := CombatCommand.new(); dcmd.move = Vector2(0.0, -1.0); dcmd.aim = Vector2(0.0, -1.0); dcmd.dodge_pressed = true
	mc.step_tick({1: dcmd})
	qd.step_tick()
	for _w in range(45):
		mc.step_tick({1: CombatCommand.new()})
		qd.step_tick()
	if qd.step_index != 1:
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Expected auto-advance to step 1 after waypoints+dodge, got step %d" % qd.step_index

	# Step 1: Kill all 3 dummies + pickup 1 shuriken
	qd.on_feedback_event({"type": &"pickup", "actor_id": 1})
	for a: NinjaController in mc.actors:
		if a.team_id == 2:
			a.apply_death(mc.sim_tick)
	for _w2 in range(45):
		qd.step_tick()
	if qd.step_index != 2:
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Expected auto-advance to step 2 after dummy wipe+pickup, got step %d" % qd.step_index

	# Step 2: Guard + Perfect parry + defeat Ronin -> outro -> chapter complete & unlock skins!
	var ev_p := CombatEvent.new(); ev_p.target_id = 1; ev_p.outcome = CombatTypes.HitOutcome.PARRIED
	qd.on_combat_event(ev_p)
	for a2: NinjaController in mc.actors:
		if a2.team_id == 2:
			a2.apply_death(mc.sim_tick)
	for _w3 in range(45):
		qd.step_tick()
	# Advance outro dialogue
	for _d in range(5):
		qd.advance_dialogue()

	var ok_clear: bool = bool(cleared_box[0])
	var ok_unlock: bool = AppSettings.is_skin_unlocked(NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, false) and AppSettings.is_skin_unlocked(NinjaSkinDefinition.SKIN_RONIN_KASA, false) and AppSettings.is_skin_unlocked(NinjaSkinDefinition.SKIN_LOTUS_SHRINE, false)
	AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
	AppSettings.save_settings()
	if not ok_clear:
		return "Chapter 1 did not emit chapter_completed!"
	if not ok_unlock:
		return "Chapter 1 completion did not unlock Sakura/Ronin/Lotus skins!"
	return ""

func _test_q06() -> String:
	var mc := MatchController.new()
	var qd := QuestDirector.new()
	qd.start_chapter(&"main_01_dojo_basics", mc)
	qd.skip_current_step()
	qd.skip_current_step() # Now on step 2 (Ronin instructor_shoot)
	# Kill player via authoritative apply_death (simulating lethal hit) -> must trigger 0.8s (48 tick) retry!
	mc.player_actor.apply_death(mc.sim_tick)
	for _i in range(55):
		qd.step_tick()
	if not mc.player_actor.is_alive():
		return "Player was not respawned cleanly after 0.8s quest death retry!"
	if qd.step_index != 2:
		return "Retry should stay on current step 2, got %d" % qd.step_index
	return ""

func _test_q07() -> String:
	var mc := MatchController.new()
	var qd := QuestDirector.new()
	mc.feedback_emitted.connect(qd.on_feedback_event)
	qd.start_chapter(&"main_02_three_blades", mc)
	# Test Q auto-charge cancel feedback on step 0!
	var q_start := CombatCommand.new(); q_start.aim = Vector2(0.0, -1.0); q_start.charge_pressed = true
	mc.step_tick({1: q_start})
	for _c in range(10):
		mc.step_tick({1: CombatCommand.new()})
	var cancel_d := CombatCommand.new(); cancel_d.aim = Vector2(0.0, -1.0); cancel_d.dodge_pressed = true
	mc.step_tick({1: cancel_d})
	if qd.count_charge_cancel < 1:
		return "Expected charge_cancelled feedback to increment QuestDirector counter!"
	# Jump to step 2 (2v2 Co-op: Player + Ronin vs Blind Swordsaint + Butterfly) and run 90 ticks
	qd.skip_current_step()
	qd.skip_current_step()
	if mc.actors.size() != 4:
		return "Expected 4 actors in 2v2 co-op battle, got %d" % mc.actors.size()
	for _t in range(90):
		var cmds: Dictionary = qd.compute_npc_commands()
		cmds[1] = CombatCommand.new()
		mc.step_tick(cmds)
		qd.step_tick()
	return ""

func _test_q08() -> String:
	var prev_ch := AppSettings.completed_quest_chapters.duplicate()
	var prev_sk := AppSettings.unlocked_skin_ids.duplicate()
	var prev_free := AppSettings.free_unlock_all_skins
	AppSettings.reset_quest_progress()

	if not AppSettings.is_skin_unlocked(NinjaSkinDefinition.SKIN_SHADOW_MOON, false):
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Starter shadow_moon must always be unlocked!"
	if AppSettings.is_skin_unlocked(NinjaSkinDefinition.SKIN_YAKSHA_IRON, false):
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Locked NPC skin yaksha_iron should be locked before quest completion!"
	if not AppSettings.is_skin_unlocked(NinjaSkinDefinition.SKIN_AKAKIBA_ONI, true):
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Rival akakiba_oni should remain available as AI opponent!"

	var qui := QuestUI.new()
	runner.root.add_child(qui)
	qui.show_chapter_hub(QuestCatalog.VOL_MAIN)
	if not qui.hub_panel.visible:
		qui.get_parent().remove_child(qui); qui.free()
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "QuestUI hub_panel failed to show!"
	qui.show_chapter_hub(QuestCatalog.VOL_SCROLLS)
	qui.show_chapter_clear({"badge": "主线 · 壹", "title": "测试通关", "unlocked_skins": [NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA], "next_chapter_id": &"main_02_three_blades"})
	if not qui.clear_panel.visible:
		qui.get_parent().remove_child(qui); qui.free()
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "QuestUI clear_panel failed to show!"
	qui.get_parent().remove_child(qui)
	qui.free()

	AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
	return ""

func _test_q09() -> String:
	var mc := MatchController.new()
	var qd := QuestDirector.new()
	mc.combat_event_emitted.connect(qd.on_combat_event)
	mc.feedback_emitted.connect(qd.on_feedback_event)
	qd.start_chapter(&"main_01_dojo_basics", mc)
	qd.skip_current_step() # Step 1: throw_and_pickup (2 ammo, 3 dummies)
	qd.advance_dialogue()
	if mc.player_actor.ammo != 2:
		return "Expected Step 1 to start with 2 straight shurikens, got %d" % mc.player_actor.ammo

	# Shoot dummy 101 at (-3.2, 1.0) from player at (0.0, 6.4)
	var d101: NinjaController = null
	for a: NinjaController in mc.actors:
		if a.actor_id == 101:
			d101 = a
			break
	if d101 == null:
		return "Dummy 101 not found!"
	var aim1: Vector2 = (d101.pos - mc.player_actor.pos).normalized()
	var fire1 := CombatCommand.new(); fire1.aim = aim1; fire1.throw_pressed = true
	for t in range(40):
		mc.step_tick({1: fire1 if t == 0 else CombatCommand.new()})
		qd.step_tick()
		if not d101.is_alive():
			break
	if d101.is_alive():
		return "Straight shuriken failed to kill dummy 101!"
	if not mc.proj_sys.pickups.is_empty():
		return "Plan C should not spawn ground pickups after killing dummy 101!"
	# Plan C kill refund: killing dummy 101 immediately refunds +2 charges (capped at max_ammo) so 2-ammo opener never softlocks!
	if mc.player_actor.ammo < 2:
		return "Kill refund failed to restore shuriken charge after killing dummy 101! ammo=%d" % mc.player_actor.ammo
	return ""

func _test_q10() -> String:
	var prev_ch := AppSettings.completed_quest_chapters.duplicate()
	var prev_sk := AppSettings.unlocked_skin_ids.duplicate()
	var prev_free := AppSettings.free_unlock_all_skins
	AppSettings.reset_quest_progress()

	if not QuestCatalog.is_chapter_unlocked(&"main_01_dojo_basics"):
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Chapter 1 must be unlocked initially!"
	if QuestCatalog.is_chapter_unlocked(&"main_02_three_blades"):
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Chapter 2 must remain hidden/locked until Chapter 1 is completed!"
	if QuestCatalog.is_volume_unlocked(QuestCatalog.VOL_SCROLLS):
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Volume 2 must remain sealed until Volume 1 is completed!"

	var qui := QuestUI.new()
	runner.root.add_child(qui)
	qui.show_chapter_hub(QuestCatalog.VOL_MAIN)
	# Fresh state: only 1 chapter card + 1 sealed mystery card = 2 children (NOT 3 chapters!)
	var initial_cards: int = qui._hub_cards_box.get_child_count()
	if initial_cards != 2:
		qui.get_parent().remove_child(qui); qui.free()
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Expected 1 unlocked chapter + 1 sealed mist card = 2 cards initially, got %d" % initial_cards

	# Complete Chapter 1 -> Chapter 2 unlocks!
	AppSettings.mark_quest_chapter_completed(&"main_01_dojo_basics")
	if not QuestCatalog.is_chapter_unlocked(&"main_02_three_blades") or QuestCatalog.is_chapter_unlocked(&"main_03_akakiba_finale"):
		qui.get_parent().remove_child(qui); qui.free()
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Completing Chapter 1 should unlock ONLY Chapter 2, not Chapter 3!"

	# Complete Volume 1 -> Volume 2 opens with ONLY Scroll 1!
	AppSettings.mark_quest_chapter_completed(&"main_02_three_blades")
	AppSettings.mark_quest_chapter_completed(&"main_03_akakiba_finale")
	if not QuestCatalog.is_volume_unlocked(QuestCatalog.VOL_SCROLLS) or not QuestCatalog.is_chapter_unlocked(&"scroll_01_bridges_wire_boomerang") or QuestCatalog.is_chapter_unlocked(&"scroll_02_manor_smoke_split"):
		qui.get_parent().remove_child(qui); qui.free()
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
		return "Completing Volume 1 should unseal Volume 2 with ONLY Scroll 1 unlocked!"

	qui.get_parent().remove_child(qui)
	qui.free()
	AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.free_unlock_all_skins = prev_free
	return ""

func _test_q11() -> String:
	var mc := MatchController.new()
	var qd := QuestDirector.new()
	mc.combat_event_emitted.connect(qd.on_combat_event)
	mc.feedback_emitted.connect(qd.on_feedback_event)
	var barks: Array = []
	var slowmos: Array = []
	var assists: Array = []
	qd.bark_emitted.connect(func(sid: StringName, _sn: String, txt: String, _col: Color) -> void: barks.append([sid, txt]))
	qd.final_kill_triggered.connect(func(wp: Vector2, kid: int) -> void: slowmos.append([wp, kid]))
	qd.assist_prompt_requested.connect(func(fc: int) -> void: assists.append(fc))

	qd.start_chapter(&"main_01_dojo_basics", mc)
	if qd.last_transition_seamless:
		return "Initial chapter entry step 0 should not be flagged seamless"
	qd.skip_current_step() # Step 1 in same Dojo map -> seamless!
	if not qd.last_transition_seamless:
		return "Dojo step 0 -> step 1 should be a seamless same-map transition!"
	qd.advance_dialogue() # Clear intro dialogue so barks can emit

	# Kill all 3 dummies via lethal combat event -> last kill must emit final_kill_triggered!
	for a: NinjaController in mc.actors:
		if a.team_id == 2:
			a.apply_death(mc.sim_tick)
	var ev_kill := CombatEvent.new()
	ev_kill.source_id = 1; ev_kill.target_id = 103; ev_kill.outcome = CombatTypes.HitOutcome.LETHAL
	qd.on_combat_event(ev_kill)
	if slowmos.is_empty():
		return "Final enemy kill did not emit final_kill_triggered!"

	# Trigger 3 deaths on step 2 -> should emit barks & assist prompt!
	qd.skip_current_step()
	qd.advance_dialogue()
	for _d in range(3):
		mc.player_actor.apply_death(mc.sim_tick)
		qd.step_tick()
		for _t in range(52):
			qd.step_tick()
	if barks.is_empty():
		return "Expected encouraging NPC combat bark on parry/death retry!"
	if assists.is_empty() or int(assists[0]) < 3:
		return "Expected gentle assist prompt after 3 deaths on same step!"
	return ""

func _test_q12() -> String:
	var mc := MatchController.new()
	var mdef := MapDefinition.load_map(MapDefinition.MAP_DOJO_COURTYARD)
	mc.start_quest_stage(mdef, &"straight", Vector2(0.0, 5.0), Vector2(0.0, -1.0), 4242)
	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.show_hud()
	gui.update_hud(mc, null)
	if gui._hud_top_wrap.visible:
		gui.get_parent().remove_child(gui); gui.free()
		return "1v1 duel top scoreboard leaked into non-boss quest stage!"
	gui.set_bottom_dock_suppressed(true)
	if gui._hud_bot_frame.visible:
		gui.get_parent().remove_child(gui); gui.free()
		return "Bottom combat dock did not hide when dialogue suppressed it!"
	gui.show_pause(true, true)
	if not gui._pause_btn_q_retry.visible or not gui._pause_btn_q_skip.visible or gui._pause_btn_restart.visible:
		gui.get_parent().remove_child(gui); gui.free()
		return "Quest pause menu did not toggle quest retry/skip buttons cleanly!"
	gui.get_parent().remove_child(gui)
	gui.free()
	return ""

func _test_q13() -> String:
	var mc := MatchController.new()
	var mdef := MapDefinition.load_map(MapDefinition.MAP_CRESCENT_SHRINE)
	mc.start_quest_stage(mdef, &"ricochet", Vector2(-3.4, 8.6), Vector2(0.0, -1.0), 9191)
	var ally := mc.add_quest_actor(10, "孤笠·浪人", 1, &"curve", Vector2(3.6, 8.6), Vector2(0.0, -1.0), false)
	var e1 := mc.add_quest_actor(2, "敌甲", 2, &"straight", Vector2(-3.6, -5.0), Vector2(0.0, 1.0), false)
	var _e2 := mc.add_quest_actor(3, "敌乙", 2, &"straight", Vector2(4.2, -5.0), Vector2(0.0, 1.0), false)
	var brain := QuestNpcBrain.new()
	brain.setup({"id": 10, "brain": &"ally_coop"}, mc.arena, 9191)
	# Kill e2 -> with 1 enemy left and player nearby, ally must compute valid fair commands & throttle kill-steal spam
	_e2.apply_death(mc.sim_tick)
	mc.player_actor.pos = Vector2(-1.0, 0.0)
	ally.pos = Vector2(5.5, 1.0)
	e1.pos = Vector2(-1.0, -5.5)
	var throw_count: int = 0
	for _t in range(90):
		var c: CombatCommand = brain.compute_command(ally, mc)
		if c.throw_pressed:
			throw_count += 1
		mc.step_tick({1: CombatCommand.new(), 10: c, 2: CombatCommand.new()})
	if throw_count > 1:
		return "Co-op ally fired %d throws in 1.5s on final enemy (expected hero-spotlight restraint <=1)!" % throw_count
	return ""

func _test_q14() -> String:
	var required_files: Array[String] = [
		"res://assets/textures/bamboo_leaf_cluster.png",
		"res://assets/textures/bamboo_leaf_single.png",
		"res://assets/audio/ambience_dojo.wav",
		"res://assets/audio/bgm_skirmish.wav",
		"res://assets/audio/bgm_boss.wav",
		"res://assets/audio/sfx_chapter_stamp.wav",
		"res://assets/audio/sfx_dialogue_tick.wav",
		"res://assets/audio/sfx_kill_slowmo.wav",
	]
	for p: String in required_files:
		if not ResourceLoader.exists(p):
			return "Missing required upgraded visual/audio asset: %s" % p
		var res := load(p)
		if res == null:
			return "Failed to load upgraded visual/audio asset: %s" % p

	var cp := CombatPresentation.new()
	runner.root.add_child(cp)
	cp.set_audio_mood(&"dojo")
	cp.set_audio_mood(&"boss")
	cp.trigger_final_kill_slowmo(Vector2(1.0, -1.0))
	var ok_sm: bool = cp.final_kill_slowmo_timer > 0.35
	cp.get_parent().remove_child(cp)
	cp.free()
	if not ok_sm:
		return "CombatPresentation.trigger_final_kill_slowmo did not arm slowmo timer!"
	return ""

func _test_q15() -> String:
	var prev_ch := AppSettings.completed_quest_chapters.duplicate()
	var prev_sk := AppSettings.unlocked_skin_ids.duplicate()
	var prev_wp := AppSettings.unlocked_weapon_ids.duplicate()
	var prev_free := AppSettings.free_unlock_all_skins
	AppSettings.reset_quest_progress()

	# 1. Verify exact 1:1 weapon unlock coverage across all 7 chapters (1 starter straight + 10 quest unlocks = 11)
	var seen_w: Dictionary = {&"straight": true}
	for ch: Dictionary in QuestCatalog.get_all_chapters():
		for uw_v in ch.get("unlock_weapons", []):
			var uw: StringName = uw_v
			if seen_w.has(uw):
				AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.unlocked_weapon_ids = prev_wp; AppSettings.free_unlock_all_skins = prev_free
				return "Duplicate weapon unlock across chapters: %s" % String(uw)
			seen_w[uw] = true
	if seen_w.size() != WeaponDefinition.ALL_RANGED_IDS.size():
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.unlocked_weapon_ids = prev_wp; AppSettings.free_unlock_all_skins = prev_free
		return "Expected all 11 weapons mapped (1 starter + 10 unlocks), got %d" % seen_w.size()

	# 2. Fresh state: ALL 12 shuriken weapons are freely unlocked (unbound from quest/character locks!),
	# while character skins remain locked until unlocked via Quest chapters!
	for wid_all: StringName in WeaponDefinition.ALL_RANGED_IDS:
		if not AppSettings.is_weapon_unlocked(wid_all, false):
			AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.unlocked_weapon_ids = prev_wp; AppSettings.free_unlock_all_skins = prev_free
			return "All 12 weapons must be freely unlocked by default! Locked: %s" % String(wid_all)
	if AppSettings.get_unlocked_weapon_count() != WeaponDefinition.ALL_RANGED_IDS.size():
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.unlocked_weapon_ids = prev_wp; AppSettings.free_unlock_all_skins = prev_free
		return "Expected unlocked weapon count %d, got %d" % [WeaponDefinition.ALL_RANGED_IDS.size(), AppSettings.get_unlocked_weapon_count()]
	if not AppSettings.is_skin_unlocked(NinjaSkinDefinition.SKIN_SHADOW_MOON, false) or AppSettings.is_skin_unlocked(NinjaSkinDefinition.SKIN_AKAKIBA_ONI, false):
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.unlocked_weapon_ids = prev_wp; AppSettings.free_unlock_all_skins = prev_free
		return "Character skin unlock binding must remain intact (shadow_moon unlocked, akakiba_oni locked initially for player)!"

	# 3. GameUI weapon picker allows equipping any of the 12 weapons freely into 4 slots!
	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.show_weapon_select()
	var heavy_btn: Button = gui.player_w_btns[&"heavy"]["btn"]
	heavy_btn.pressed.emit()
	var equipped_heavy: bool = (gui.selected_player_weapon == &"heavy")
	gui.get_parent().remove_child(gui)
	gui.free()
	if not equipped_heavy:
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.unlocked_weapon_ids = prev_wp; AppSettings.free_unlock_all_skins = prev_free
		return "Free weapon unlock failed in GameUI! selected=%s" % String(gui.selected_player_weapon)

	# 4. Completing Chapter 2 via QuestDirector still unlocks its character skin(s) cleanly!
	var mc := MatchController.new()
	var qd := QuestDirector.new()
	var clear_sum: Array = [{}]
	qd.chapter_completed.connect(func(s: Dictionary) -> void: clear_sum[0] = s)
	qd.start_chapter(&"main_02_three_blades", mc)
	qd.skip_current_step()
	qd.skip_current_step()
	qd.skip_current_step()
	var sum_skins: Array = (clear_sum[0] as Dictionary).get("unlocked_skins", [])
	var ok_sk_unl: bool = not sum_skins.is_empty() and AppSettings.is_skin_unlocked(sum_skins[0], false)

	AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.unlocked_weapon_ids = prev_wp; AppSettings.free_unlock_all_skins = prev_free
	AppSettings.save_settings()
	if not ok_sk_unl:
		return "Completing Chapter 2 did not unlock its character skin cleanly! sum_skins=%s" % str(sum_skins)
	return ""

func _test_q16() -> String:
	var prev_ch := AppSettings.completed_quest_chapters.duplicate()
	var prev_sk := AppSettings.unlocked_skin_ids.duplicate()
	var prev_wp := AppSettings.unlocked_weapon_ids.duplicate()
	var prev_free := AppSettings.free_unlock_all_skins

	var mc := MatchController.new()
	var qd := QuestDirector.new()
	mc.combat_event_emitted.connect(qd.on_combat_event)
	mc.feedback_emitted.connect(qd.on_feedback_event)

	var cp := CombatPresentation.new()
	runner.root.add_child(cp)

	# 1. Start and step through every chapter & every step in QuestCatalog to catch any step-load/property regressions
	var chapters_checked: int = 0
	var steps_checked: int = 0
	for ch: Dictionary in QuestCatalog.get_all_chapters():
		var cid: StringName = ch.get("id", &"")
		if not qd.start_chapter(cid, mc):
			cp.get_parent().remove_child(cp); cp.free()
			AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.unlocked_weapon_ids = prev_wp; AppSettings.free_unlock_all_skins = prev_free
			AppSettings.save_settings()
			return "Failed to start chapter %s" % String(cid)
		chapters_checked += 1
		var step_count: int = (ch.get("steps", []) as Array).size()
		for s_idx in range(step_count):
			steps_checked += 1
			var cmds: Dictionary = qd.compute_npc_commands()
			cmds[1] = CombatCommand.new()
			mc.step_tick(cmds)
			qd.step_tick()
			cp.update_visuals(mc, null, Vector2.ZERO, false, 1.0 / 60.0)
			if s_idx + 1 < step_count:
				qd.skip_current_step()
		qd.stop_quest()
		cp.clear_round_fx()

	# 2. Dedicated verification of main_03_akakiba_finale step 0 forced OVERCHARGE relic spawn, presentation sync & pickup
	if not qd.start_chapter(&"main_03_akakiba_finale", mc):
		cp.get_parent().remove_child(cp); cp.free()
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.unlocked_weapon_ids = prev_wp; AppSettings.free_unlock_all_skins = prev_free
		AppSettings.save_settings()
		return "Failed to start main_03_akakiba_finale"
	if mc.item_sys.items.size() != 1:
		cp.get_parent().remove_child(cp); cp.free()
		AppSettings.completed_quest_chapters = prev_ch; AppSettings.unlocked_skin_ids = prev_sk; AppSettings.unlocked_weapon_ids = prev_wp; AppSettings.free_unlock_all_skins = prev_free
		AppSettings.save_settings()
		return "Expected 1 forced relic in main_03 step 0, got %d" % mc.item_sys.items.size()
	var relic: ArenaItemSystem.ArenaItemData = mc.item_sys.items[0]
	var ok_fields: bool = (
		relic.item_uid > 0
		and relic.item_id == ArenaItemConfig.ITEM_OVERCHARGE
		and relic.state == ArenaItemSystem.ItemState.ACTIVE
		and relic.expire_tick >= 999999
		and relic.alive
	)
	cp.update_visuals(mc, null, Vector2.ZERO, false, 1.0 / 60.0)
	var ok_visual: bool = cp.item_nodes.has(relic.item_uid)

	# Move player onto central altar to pick up forced relic
	mc.player_actor.pos = relic.pos
	mc.player_actor.prev_pos = relic.pos
	mc.step_tick({1: CombatCommand.new()})
	qd.step_tick()
	var ok_pickup: bool = (
		qd.count_item_pickup == 1
		and mc.player_actor.active_buff_id == ArenaItemConfig.ITEM_OVERCHARGE
		and mc.player_actor.active_buff_charges >= 2
	)

	qd.stop_quest()
	cp.clear_round_fx()
	cp.get_parent().remove_child(cp)
	cp.free()
	AppSettings.completed_quest_chapters = prev_ch
	AppSettings.unlocked_skin_ids = prev_sk
	AppSettings.unlocked_weapon_ids = prev_wp
	AppSettings.free_unlock_all_skins = prev_free
	AppSettings.save_settings()

	if chapters_checked != 7 or steps_checked < 21:
		return "Expected 7 chapters / >=21 steps checked, got %d / %d" % [chapters_checked, steps_checked]
	if not ok_fields:
		return "Forced relic fields invalid: uid=%d id=%s state=%d expire=%d alive=%s" % [relic.item_uid, String(relic.item_id), relic.state, relic.expire_tick, str(relic.alive)]
	if not ok_visual:
		return "CombatPresentation did not create 3D visual node for forced relic uid=%d" % relic.item_uid
	if not ok_pickup:
		return "Player failed to pick up forced OVERCHARGE relic: count=%d buff=%s charges=%d" % [qd.count_item_pickup, String(mc.player_actor.active_buff_id), mc.player_actor.active_buff_charges]
	return ""

func _test_f01() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(-5.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))
	# 1. Pressing E immediately starts ATTACK_WINDUP without waiting for release!
	var e_tap := CombatCommand.new(); e_tap.aim = Vector2(1.0, 0.0); e_tap.throw_pressed = true
	mc.step_tick({1: e_tap, 2: CombatCommand.new()})
	if mc.player_actor.state != CombatTypes.ActionState.ATTACK_WINDUP or mc.player_actor.is_charging:
		return "Pressing E did not instantly start standard throw windup!"

	# 2. Pressing Q during late ATTACK_RECOVERY buffers and seamlessly starts auto-charge on FREE!
	while mc.player_actor.state != CombatTypes.ActionState.ATTACK_RECOVERY:
		mc.step_tick(runner._idle_cmds(mc))
	while (mc.player_actor.state_end_tick - mc.sim_tick) > 3:
		mc.step_tick(runner._idle_cmds(mc))
	var buf_q := CombatCommand.new(); buf_q.aim = Vector2(1.0, 0.0); buf_q.charge_pressed = true
	mc.step_tick({1: buf_q, 2: CombatCommand.new()})
	for _k in range(5):
		mc.step_tick(runner._idle_cmds(mc))
		if mc.player_actor.is_charging:
			break
	if not mc.player_actor.is_charging:
		return "Pressing Q during late recovery failed to buffer into auto-charge!"

	# 3. Late-recovery RMB dash cancel (last 6 ticks of ATTACK_RECOVERY allows RMB dash!)
	var mc2 := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc2, Vector2(-5.0, 0.0), Vector2(1.0, 0.0), Vector2(6.0, 0.0), Vector2(-1.0, 0.0))
	mc2.step_tick({1: e_tap, 2: CombatCommand.new()})
	while mc2.player_actor.state != CombatTypes.ActionState.ATTACK_RECOVERY:
		mc2.step_tick(runner._idle_cmds(mc2))
	while (mc2.player_actor.state_end_tick - mc2.sim_tick) > 5:
		mc2.step_tick(runner._idle_cmds(mc2))
	var d_cancel := CombatCommand.new(); d_cancel.move = Vector2(0.0, 1.0); d_cancel.aim = Vector2(1.0, 0.0); d_cancel.dodge_pressed = true
	mc2.step_tick({1: d_cancel, 2: CombatCommand.new()})
	if mc2.player_actor.state != CombatTypes.ActionState.DODGE:
		return "Late recovery RMB dash cancel failed! state=%s" % CombatTypes.state_name(mc2.player_actor.state)
	return ""

func _test_f02() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(-1.0, 0.0); mcmd.melee_pressed = true
	mc.proj_sys.spawn_projectile_direct(9101, 1, mc.get_weapon(&"straight"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	var evs1 := mc.step_tick({1: CombatCommand.new(), 2: mcmd})
	var parried1: bool = false
	for ev in evs1:
		if ev.target_id == 2 and ev.outcome == CombatTypes.HitOutcome.PARRIED:
			parried1 = true
	if not parried1:
		return "First shot did not perfect parry on LMB slash!"
	# Step into ATTACK_RECOVERY -> parry window must be CLOSED so incoming dart is LETHAL!
	while mc.ai_actor.state != CombatTypes.ActionState.ATTACK_RECOVERY:
		mc.step_tick(runner._idle_cmds(mc))
	mc.proj_sys.spawn_projectile_direct(9102, 1, mc.get_weapon(&"straight"), Vector2(-0.46, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	mc.step_tick(runner._idle_cmds(mc))
	if mc.ai_actor.is_alive():
		return "Defender survived incoming shot during melee ATTACK_RECOVERY!"
	return ""

func _test_f03() -> String:
	# 1. Heavy Fuma Shuriken is strictly unblockable: Katana perfect parry cannot deflect or reflect it!
	var mc := runner._make_match(&"heavy", &"straight")
	runner._place_clear(mc, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(-1.0, 0.0); mcmd.melee_pressed = true
	mc.proj_sys.spawn_projectile_direct(9201, 1, mc.get_weapon(&"heavy"), Vector2(-0.55, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	var evs := mc.step_tick({1: CombatCommand.new(), 2: mcmd})
	var got_unblockable: bool = false
	for ev in evs:
		if ev.target_id == 2 and ev.outcome == CombatTypes.HitOutcome.LETHAL and ev.extra_tag == &"unblockable_bypass":
			got_unblockable = true
	if mc.ai_actor.is_alive() or not got_unblockable:
		return "Heavy shuriken should bypass Katana parry as unblockable_bypass! alive=%s tag_ok=%s" % [str(mc.ai_actor.is_alive()), str(got_unblockable)]

	# 2. AI reactive defense against unblockable Heavy Fuma Shuriken chooses dodge/sidestep, NEVER melee_parry!
	var mc_ai := runner._make_match(&"heavy", &"straight")
	runner._place_clear(mc_ai, Vector2(-7.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var hp := mc_ai.proj_sys.spawn_projectile_direct(9202, 1, mc_ai.get_weapon(&"heavy"), Vector2(-3.5, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc_ai.sim_tick)
	var ai := AIController.new()
	ai.setup(load("res://data/ai/chunin_akakiba.tres"), mc_ai.arena, 42)
	ai.observed_threats[hp.attack_id] = {
		"first_seen_tick": mc_ai.sim_tick - 20,
		"react_tick": mc_ai.sim_tick - 1,
		"pos": hp.pos,
		"dir": hp.dir,
		"speed": hp.speed,
		"unblockable": true,
	}
	var resp := ai._evaluate_reactive_defense(mc_ai.ai_actor, mc_ai.player_actor, mc_ai.arena, mc_ai.sim_tick)
	if not bool(resp.get("active", false)) or resp.get("action", &"") != &"dodge":
		return "AI with stamina should dodge unblockable Heavy Fuma Shuriken, got %s" % str(resp)
	mc_ai.ai_actor.stamina = 0.0
	var resp_low := ai._evaluate_reactive_defense(mc_ai.ai_actor, mc_ai.player_actor, mc_ai.arena, mc_ai.sim_tick)
	if not bool(resp_low.get("active", false)) or resp_low.get("action", &"") != &"sidestep":
		return "AI without dash stamina should sidestep unblockable Heavy Fuma Shuriken (never parry!), got %s" % str(resp_low)

	# 3. Other heavy parryable threats (e.g., Breaker-empowered straight) still cost 12 stamina + 0.35m recoil slide!
	var mc_b := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc_b, Vector2(-8.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	var start_x: float = mc_b.ai_actor.pos.x
	var bp := mc_b.proj_sys.spawn_projectile_direct(9203, 1, mc_b.get_weapon(&"straight"), Vector2(-0.55, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc_b.sim_tick)
	bp.block_stamina_cost_override = 50.0
	var evs_b := mc_b.step_tick({1: CombatCommand.new(), 2: mcmd})
	var got_parry_b: bool = false
	for ev in evs_b:
		if ev.target_id == 2 and ev.outcome == CombatTypes.HitOutcome.PARRIED:
			got_parry_b = true
	if not got_parry_b or absf(mc_b.ai_actor.stamina - 88.0) > 0.05 or mc_b.ai_actor.pos.x <= start_x + 0.25:
		return "Parryable heavy threat (50-cost breaker) recoil/stamina check failed! parry=%s stam=%.2f dx=%.2f" % [str(got_parry_b), mc_b.ai_actor.stamina, mc_b.ai_actor.pos.x - start_x]
	return ""

func _test_f04() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(-6.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 1.0))
	var mcmd := CombatCommand.new(); mcmd.aim = Vector2(0.0, 1.0); mcmd.melee_pressed = true
	mc.step_tick({1: CombatCommand.new(), 2: mcmd})
	mc.proj_sys.spawn_projectile_direct(9301, 1, mc.get_weapon(&"straight"), Vector2(-1.2, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	var lethal_ev: CombatEvent = null
	for _i in range(6):
		var evs := mc.step_tick({1: CombatCommand.new(), 2: CombatCommand.new()})
		for ev in evs:
			if ev.outcome == CombatTypes.HitOutcome.LETHAL:
				lethal_ev = ev
		if lethal_ev != null:
			break
	if lethal_ev == null or lethal_ev.extra_tag != &"guard_angle_bypass" or lethal_ev.guard_angle_error_deg < 35.0 or lethal_ev.lethal_trail.size() < 2:
		return "Lethal telemetry incomplete! tag=%s ang=%.1f trail=%d" % [String(lethal_ev.extra_tag) if lethal_ev else "none", lethal_ev.guard_angle_error_deg if lethal_ev else 0.0, lethal_ev.lethal_trail.size() if lethal_ev else 0]

	# Wind preview drift verification on Gale Canyon
	var gmap := MapDefinition.load_map(MapDefinition.MAP_GALE_CANYON)
	var garena := ArenaGeometry.new()
	garena.load_from_map(gmap)
	var sim_w := ProjectileSystem.simulate_wind_preview(Vector2(0.0, 0.0), Vector2(1.0, 0.0), 20.0, 9.0, garena, Vector2(0.0, 1.0), 13.5)
	var pts: Array[Vector2] = sim_w["points"]
	if pts.size() < 3 or pts[pts.size() - 1].y <= 0.45:
		return "Wind preview did not deflect downward under south crosswind! end_y=%.2f" % (pts[pts.size() - 1].y if not pts.is_empty() else 0.0)
	return ""

func _test_f05() -> String:
	var mc := runner._make_match(&"straight", &"straight")
	runner._place_clear(mc, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(5.0, 0.0), Vector2(-1.0, 0.0))
	var nv := NinjaVisual.new()
	nv.configure_character(1, false, NinjaSkinDefinition.SKIN_SHADOW_MOON)
	runner.root.add_child(nv)
	mc.player_actor.prev_pos = Vector2(0.0, 0.0)
	mc.player_actor.pos = Vector2(2.0, 0.0)
	mc.player_actor.state = CombatTypes.ActionState.GUARD
	mc.player_actor.apply_arena_buff(ArenaItemConfig.ITEM_MIRROR, 300, 1)
	nv.trigger_guard_impact(true)
	nv.sync_from_controller(mc.player_actor, mc.sim_tick, 0.016, 0.5)
	var interp_ok: bool = absf(nv.position.x - 1.0) < 0.01
	var arc_wide_ok: bool = (nv.guard_arc_mesh.mesh == nv._guard_arc_mesh_130)
	var recoil_ok: bool = nv._guard_impact_timer > 0.0 and nv._guard_impact_is_parry
	nv.get_parent().remove_child(nv)
	nv.free()
	if not interp_ok or not arc_wide_ok or not recoil_ok:
		return "NinjaVisual feel checks failed! interp=%s wide130=%s recoil=%s" % [str(interp_ok), str(arc_wide_ok), str(recoil_ok)]
	return ""

func _test_f06() -> String:
	var p_gen := AIProfile.load_difficulty(&"genin")
	var p_chu := AIProfile.load_difficulty(&"chunin")
	var p_jon := AIProfile.load_difficulty(&"jonin")
	if p_gen.difficulty_id != &"genin" or p_chu.difficulty_id != &"chunin" or p_jon.difficulty_id != &"jonin":
		return "AI difficulty profiles failed to load cleanly!"
	if p_jon.reaction_delay_min_sec < 0.199 or not (p_gen.reaction_delay_min_sec > p_chu.reaction_delay_min_sec and p_chu.reaction_delay_min_sec > p_jon.reaction_delay_min_sec):
		return "AI reaction delay hierarchy invalid or unfair! gen=%.2f chu=%.2f jon=%.2f" % [p_gen.reaction_delay_min_sec, p_chu.reaction_delay_min_sec, p_jon.reaction_delay_min_sec]
	if not (p_gen.aim_error_deg > p_chu.aim_error_deg and p_chu.aim_error_deg > p_jon.aim_error_deg):
		return "AI aim error hierarchy invalid!"

	# Jonin AI on Shoji Manor must recognize and shoot through a breakable Shoji door blocking LOS!
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), MapDefinition.load_map(MapDefinition.MAP_SHOJI_MANOR))
	mc.start_match(&"straight", &"straight", 606)
	mc.force_active_phase()
	# Place AI and Player on opposite sides of shoji_door_1 (center ~ (3.5, -6.6) vertical door)
	var b0: ArenaGeometry.BoxObstacle = null
	for bx in mc.arena.boxes:
		if bx.breakable:
			b0 = bx
			break
	if b0 == null:
		return "Shoji Manor missing breakable door!"
	var perp_off := Vector2(1.8, 0.0) if b0.half_size.x < b0.half_size.y else Vector2(0.0, 1.8)
	runner._place_clear(mc, b0.center - perp_off, perp_off.normalized(), b0.center + perp_off, -perp_off.normalized())
	var ai_j := AIController.new()
	ai_j.setup(p_jon, mc.arena, 606)
	ai_j.last_seen_pos = mc.player_actor.pos
	ai_j.last_seen_tick = mc.sim_tick
	var shot_d := ai_j._evaluate_weapon_shot(mc.ai_actor, mc.player_actor.pos, Vector2.ZERO, false, mc.arena, 0)
	if not shot_d["valid"]:
		return "Jonin AI did not plan tactical breach shot through breakable Shoji door!"
	return ""

func _test_f07() -> String:
	var mc := MatchController.new()
	mc.load_resources(load("res://data/combat/default_combat_tuning.tres"), load("res://data/maps/crescent_shrine.tres"))
	mc.start_match(&"straight", &"straight", 707, null, null, false, 13, true)
	if mc.player_actor.tuning.perfect_guard_ticks != 13 or mc.ai_actor.tuning.perfect_guard_ticks != 13:
		return "Symmetric parry rule override (13t) not applied equally! p=%d a=%d" % [mc.player_actor.tuning.perfect_guard_ticks, mc.ai_actor.tuning.perfect_guard_ticks]
	if mc.get_current_ready_ticks() != 120:
		return "Round 1 ready duration should remain 2.0s (120t), got %d" % mc.get_current_ready_ticks()
	mc.start_round(2)
	if mc.get_current_ready_ticks() >= 100:
		return "Round 2 ready duration should be snappier (~84t / 1.4s), got %d" % mc.get_current_ready_ticks()
	mc.force_active_phase()
	runner._place_clear(mc, Vector2(-4.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), Vector2(-1.0, 0.0))
	mc.proj_sys.spawn_projectile_direct(9701, 1, mc.get_weapon(&"straight"), Vector2(-0.5, 0.0), Vector2(1.0, 0.0), CombatTypes.CurveDirection.RIGHT, mc.sim_tick)
	for _t in range(5):
		mc.step_tick(runner._idle_cmds(mc))
	if mc.phase != CombatTypes.MatchPhase.ROUND_RESULT:
		return "Expected ROUND_RESULT after kill!"
	if mc.try_skip_round_result():
		return "Should not skip ROUND_RESULT before 0.65s (39 ticks)!"
	for _w in range(42):
		mc.step_tick(runner._idle_cmds(mc))
	if not mc.try_skip_round_result():
		return "Failed to skip ROUND_RESULT after 0.65s!"
	mc.step_tick(runner._idle_cmds(mc))
	if mc.phase != CombatTypes.MatchPhase.READY:
		return "Skipping ROUND_RESULT did not advance cleanly to next round READY! phase=%d" % mc.phase
	return ""

func _test_f08() -> String:
	var mc := MatchController.new()
	mc.start_quest_stage(MapDefinition.load_map(MapDefinition.MAP_DOJO_COURTYARD), &"straight", Vector2(0.0, 5.0), Vector2(0.0, -1.0), 808)
	mc.quest_mode_active = false
	mc.training_mode_active = true
	mc.training_infinite_ammo = true
	mc.training_auto_stamina = true
	mc.player_actor.ammo = 0
	mc.player_actor.stamina = 10.0
	mc.step_tick({1: CombatCommand.new()})
	if mc.player_actor.ammo != mc.player_actor.ranged_weapon.max_ammo or mc.player_actor.stamina <= 10.5:
		return "Training Dojo sandbox helpers did not refill ammo/stamina! ammo=%d stam=%.1f" % [mc.player_actor.ammo, mc.player_actor.stamina]

	# Verify GameUI new controls instantiate cleanly with zero errors
	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.show_weapon_select()
	var has_rules: bool = (gui.btn_toggle_parry_rule != null and gui._btn_toggle_fog != null)
	gui.show_training_hud(&"curve", &"instructor")
	var has_tr: bool = (gui.training_panel != null and gui.training_panel.visible and gui._hud_lethal_callout != null)
	gui.get_parent().remove_child(gui)
	gui.free()
	if not has_rules or not has_tr:
		return "GameUI combat optimization widgets missing! rules=%s training=%s" % [str(has_rules), str(has_tr)]
	return ""

func _test_v01() -> String:
	var res: Dictionary = CombatVoiceDirector.verify_voice_assets()
	var found: int = int(res.get("found", 0))
	var missing: Array = res.get("missing", [])
	var expected_cnt: int = NinjaSkinDefinition.ALL_SKIN_IDS.size() * CombatVoiceDirector.VOICE_ACTIONS.size() + WeaponDefinition.ALL_RANGED_IDS.size() * 2 + CombatVoiceDirector.ANNOUNCER_IDS.size()
	if found != expected_cnt or not missing.is_empty():
		return "Voice/Weapon/Announcer asset mismatch! found=%d expected=%d missing=%s" % [found, expected_cnt, str(missing.slice(0, 5))]
	if not ResourceLoader.exists("res://assets/audio/weapons/impact_meteor.wav"):
		return "Missing res://assets/audio/weapons/impact_meteor.wav!"
	var layout: AudioBusLayout = load("res://default_bus_layout.tres") as AudioBusLayout
	if layout == null:
		return "Failed to load default_bus_layout.tres!"
	# Verify both Voice and Announcer buses are defined in layout resource
	var cfg_txt: String = FileAccess.get_file_as_string("res://default_bus_layout.tres")
	if not cfg_txt.contains("&\"Voice\"") or not cfg_txt.contains("&\"Announcer\""):
		return "default_bus_layout.tres missing Voice or Announcer bus!"
	return ""

func _test_v02() -> String:
	var vd := CombatVoiceDirector.new()
	runner.root.add_child(vd)
	vd.register_actor_skin(1, NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA, false)
	vd.register_actor_skin(2, NinjaSkinDefinition.SKIN_AKAKIBA_ONI, false)
	vd.register_actor_skin(99, NinjaSkinDefinition.SKIN_RONIN_KASA, true)
	if vd.get_actor_skin(1) != NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA:
		vd.free()
		return "Actor 1 skin registration failed!"
	if vd.play_actor_voice(99, &"throw", Vector2.ZERO):
		vd.free()
		return "Straw dummy actor should NOT emit human voice!"
	if not vd.play_actor_voice(1, &"move", Vector2(1.0, 2.0)):
		vd.free()
		return "Player move voice failed to play!"
	# Immediate repeat of same action should be throttled by anti-spam cooldown
	if vd.play_actor_voice(1, &"move", Vector2(1.0, 2.0)):
		vd.free()
		return "Move voice anti-spam cooldown failed to throttle immediate repeat!"
	if not vd.play_actor_voice(2, &"parry", Vector2(-1.0, 0.0)):
		vd.free()
		return "AI parry voice failed!"
	if not vd.play_select_voice(NinjaSkinDefinition.SKIN_RAIJIN_DRUMMER):
		vd.free()
		return "Select preview voice failed!"
	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		if not vd.play_weapon_sfx(wid, false, Vector2.ZERO) or not vd.play_weapon_sfx(wid, true, Vector2.ZERO):
			vd.free()
			return "Missing weapon SFX stream for %s!" % String(wid)
	vd.get_parent().remove_child(vd)
	vd.free()
	return ""

func _test_v03() -> String:
	var vd := CombatVoiceDirector.new()
	runner.root.add_child(vd)
	var emitted_ids: Array[StringName] = []
	vd.announcer_callout_triggered.connect(func(cid: StringName, _cn: String, _en: String, _col: Color) -> void:
		emitted_ids.append(cid)
	)
	var expected: Array[StringName] = [
		&"first_blood", &"double_kill", &"triple_kill", &"quadra_kill",
		&"penta_kill", &"unstoppable", &"godlike",
	]
	for i in range(expected.size()):
		var ev := CombatEvent.new()
		ev.tick = 10 + i * 20
		ev.source_id = 1
		ev.target_id = 2
		ev.outcome = CombatTypes.HitOutcome.LETHAL
		var got: StringName = vd.process_lethal_batch([ev])
		if got != expected[i]:
			vd.get_parent().remove_child(vd)
			vd.free()
			return "Kill #%d expected %s, got %s!" % [i + 1, String(expected[i]), String(got)]

	# Actor 2 kills Actor 1 (who was on 7-kill streak) -> Shut Down!
	var sd_ev := CombatEvent.new()
	sd_ev.tick = 300
	sd_ev.source_id = 2
	sd_ev.target_id = 1
	sd_ev.outcome = CombatTypes.HitOutcome.LETHAL
	var sd_got: StringName = vd.process_lethal_batch([sd_ev])
	if sd_got != &"shut_down" or vd.get_actor_streak(1) != 0 or vd.get_actor_streak(2) != 1:
		vd.get_parent().remove_child(vd)
		vd.free()
		return "Shut Down failed! got=%s p1=%d p2=%d" % [String(sd_got), vd.get_actor_streak(1), vd.get_actor_streak(2)]

	# Simultaneous same-tick mutual kill -> Double K.O.!
	var m1 := CombatEvent.new(); m1.tick = 400; m1.source_id = 1; m1.target_id = 2; m1.outcome = CombatTypes.HitOutcome.LETHAL
	var m2 := CombatEvent.new(); m2.tick = 400; m2.source_id = 2; m2.target_id = 1; m2.outcome = CombatTypes.HitOutcome.LETHAL
	var dko: StringName = vd.process_lethal_batch([m1, m2])
	if dko != &"double_ko" or vd.get_actor_streak(1) != 0 or vd.get_actor_streak(2) != 0:
		vd.get_parent().remove_child(vd)
		vd.free()
		return "Double K.O. mutual kill failed! got=%s" % String(dko)

	# Self-kill resets own streak without firing kill streak
	vd.kill_streaks[1] = 2
	var self_ev := CombatEvent.new(); self_ev.tick = 500; self_ev.source_id = 1; self_ev.target_id = 1; self_ev.outcome = CombatTypes.HitOutcome.LETHAL
	var sk_got: StringName = vd.process_lethal_batch([self_ev])
	if sk_got != &"" or vd.get_actor_streak(1) != 0:
		vd.get_parent().remove_child(vd)
		vd.free()
		return "Self-kill should clear streak with no announcer callout! got=%s" % String(sk_got)

	if emitted_ids.size() != 9:
		vd.get_parent().remove_child(vd)
		vd.free()
		return "Expected 9 announcer signals emitted, got %d" % emitted_ids.size()
	vd.get_parent().remove_child(vd)
	vd.free()
	return ""

func _test_v04() -> String:
	var pres := CombatPresentation.new()
	runner.root.add_child(pres)
	if pres.voice_director == null:
		pres.get_parent().remove_child(pres)
		pres.free()
		return "CombatPresentation missing CombatVoiceDirector child!"
	pres.voice_director.register_actor_skin(1, NinjaSkinDefinition.SKIN_SHADOW_MOON, false)
	pres.voice_director.register_actor_skin(2, NinjaSkinDefinition.SKIN_MONK_VAJRA, false)
	pres.on_feedback_event({"type": &"dodge", "actor_id": 1, "pos": Vector2.ZERO, "dir": Vector2(1.0, 0.0)})
	pres.on_feedback_event({"type": &"throw_release", "actor_id": 1, "pos": Vector2.ZERO, "weapon_id": &"heavy", "is_charged": true})
	var ev_p := CombatEvent.new(); ev_p.source_id = 1; ev_p.target_id = 2; ev_p.outcome = CombatTypes.HitOutcome.PARRIED; ev_p.parry_count = 1
	pres.on_combat_event(ev_p)
	var ev_k := CombatEvent.new(); ev_k.source_id = 1; ev_k.target_id = 2; ev_k.outcome = CombatTypes.HitOutcome.LETHAL
	pres.on_combat_event(ev_k)
	var ann_id: StringName = pres.voice_director.flush_lethal_batch()
	pres.clear_round_fx()
	pres.get_parent().remove_child(pres)
	pres.free()
	if ann_id != &"first_blood":
		return "CombatPresentation -> VoiceDirector lethal pipeline did not trigger first_blood! got=%s" % String(ann_id)

	var gui := GameUI.new()
	runner.root.add_child(gui)
	gui.show_hud()
	gui.show_kill_streak_banner("三连斩 · 疾风扫阵", "TRIPLE KILL", GameUI.GOLD)
	var ok_ui: bool = (
		gui.voice_slider != null
		and gui.announcer_slider != null
		and gui._hud_streak_wrap != null
		and gui._hud_streak_wrap.visible
	)
	gui.get_parent().remove_child(gui)
	gui.free()
	if not ok_ui:
		return "GameUI missing voice/announcer sliders or kill-streak banner!"
	return ""

