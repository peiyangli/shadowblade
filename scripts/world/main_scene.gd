class_name MainScene
extends Node3D

## Top-level game entry scene (F5).
## Owns Arena, orthographic 55-deg Camera3D (with cinematic dialogue focus, final-kill slowmo framing,
## 20-character gallery turntable, and quest scroll-hub live 3D map previews),
## MatchController (60Hz _physics_process), PlayerInputAdapter, AIController, QuestDirector,
## NinjaVisuals, CombatPresentation, GameUI, and QuestUI.

const ARENA_SCENE: PackedScene = preload("res://scenes/arena/Arena.tscn")
const MENU_DIORAMA_SCENE: PackedScene = preload("res://scenes/main/MenuDiorama.tscn")
const NINJA_SCENE: PackedScene = preload("res://scenes/actors/Ninja.tscn")
const MAP_EDITOR_SCENE: PackedScene = preload("res://scenes/editor/MapEditor.tscn")

var menu_diorama: MenuDioramaBuilder
var arena_node: ArenaBuilder
var camera: Camera3D
var fp_viewmodel: FirstPersonViewModel
var presentation: CombatPresentation
var ui: GameUI
var quest_ui: QuestUI
var adventure_hud: AdventureHUD

var match_ctrl: MatchController
var ai_ctrl: AIController
var player_input: PlayerInputAdapter
var quest_dir: QuestDirector
var adventure_dir: AdventureDirector

var player_visual: NinjaVisual
var ai_visual: NinjaVisual
var _match_visuals: Dictionary = {} # actor_id -> NinjaVisual (actors 2..N in multi-actor matches & prep diorama)
var _match_ai_ctrls: Dictionary = {} # actor_id -> AIController
var _last_match_config: MatchModeConfig = null
var _spectator_fast_forward: bool = false
var _spectator_target_index: int = 0
var _quest_visuals: Dictionary = {} # actor_id -> NinjaVisual
var _quest_waypoints: Array[MeshInstance3D] = []

var _cam_base_pos: Vector3 = Vector3(0.0, 26.0, 17.6)
var _cam_base_size: float = 22.8
var _inspect_drawer: StringName = &""
var _selected_prep_actor_id: int = 1
var _selected_prep_slot_uid: int = 1
var _clear_showcase_skin: StringName = &""
var _inspect_spin: float = 0.0
var _in_match: bool = false
var _in_quest: bool = false
var _in_adventure: bool = false
var _adv_post_dialogue_guard_ticks: int = 0
var _in_quest_hub: bool = false
var _in_training: bool = false
var _in_map_editor: bool = false
var _in_editor_playtest: bool = false
var _map_editor_node: MapEditorScene = null
var _standalone_playtest_return_cb: Callable = Callable()
var _loaded_arena_map_id: StringName = &""
var _pending_map_id: StringName = &""
var _has_active_battle_arena: bool = false
var _is_loading_match: bool = false
var _is_returning_to_menu: bool = false
var _training_dummy_mode: StringName = &"instructor"
var _training_dummy_weapon: StringName = &"straight"
var _training_map_id: StringName = MapDefinition.MAP_DOJO_COURTYARD
var _training_brain: QuestNpcBrain = null
var _training_respawn_ticks: int = 0
var _match_seed_counter: int = 1001
var kill_replay: KillReplayRecorder = KillReplayRecorder.new()
var _last_player_build: ActorBuild = null
var _last_ai_build: ActorBuild = null
var _last_items_enabled: bool = false
var _last_ai_difficulty: StringName = &""
var _last_player_skin: StringName = &""
var _last_ai_skin: StringName = &""

## When true (set by BootLoadingScreen before add_child), initialization is driven
## stage-by-stage via run_boot_stage() so the loading screen stays responsive at 60 FPS.
var defer_boot_init: bool = false

func _ready() -> void:
	# MainScene stays ALWAYS so Esc can unpause; Arena & Presentation are PAUSABLE so particles/FX freeze.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if defer_boot_init:
		return
	_setup_world_nodes()
	_setup_combat_systems()
	_setup_ui()
	_position_menu_diorama()

## Staged startup entry used by BootLoadingScreen (stages 0..4 map cleanly to real work).
func run_boot_stage(stage_idx: int) -> void:
	match stage_idx:
		0:
			_setup_arena_and_camera()
		1:
			_setup_presentation()
		2:
			_setup_initial_ninjas()
		3:
			_setup_combat_systems()
		4:
			_setup_ui()
			_position_menu_diorama()

func _setup_world_nodes() -> void:
	_setup_arena_and_camera()
	_setup_presentation()
	_setup_initial_ninjas()

func _setup_arena_and_camera() -> void:
	# Dedicated lightweight 3D Main Menu scene (decoupled from heavy battle maps!)
	_ensure_menu_diorama_loaded()

	# Battle arena starts deferred/empty until the player actually enters a match, dojo, or quest!
	arena_node = ARENA_SCENE.instantiate() as ArenaBuilder
	arena_node.defer_build = true
	arena_node.visible = false
	arena_node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(arena_node)
	_loaded_arena_map_id = &""
	_pending_map_id = AppSettings.selected_map_id
	_has_active_battle_arena = false

	_cam_base_size = 18.5
	camera = Camera3D.new()
	camera.name = "GameCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _cam_base_size
	camera.near = 0.5
	camera.far = 260.0
	camera.position = _cam_base_pos
	camera.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
	camera.current = true
	add_child(camera)

	var listener := AudioListener3D.new()
	listener.name = "SpatialAudioListener"
	camera.add_child(listener)
	listener.make_current()

	fp_viewmodel = FirstPersonViewModel.new()
	fp_viewmodel.name = "FirstPersonViewModel"
	camera.add_child(fp_viewmodel)

func _ensure_menu_diorama_loaded() -> void:
	if menu_diorama == null or not is_instance_valid(menu_diorama):
		menu_diorama = MENU_DIORAMA_SCENE.instantiate() as MenuDioramaBuilder
		menu_diorama.name = "MenuDiorama"
		menu_diorama.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(menu_diorama)
	menu_diorama.visible = true
	_cam_base_size = 18.5

func _unload_menu_diorama() -> void:
	if menu_diorama != null and is_instance_valid(menu_diorama):
		var old_diorama: MenuDioramaBuilder = menu_diorama
		menu_diorama = null
		old_diorama.visible = false
		old_diorama.queue_free()
		if old_diorama.get_parent() != null:
			old_diorama.get_parent().remove_child(old_diorama)
	menu_diorama = null

func _enter_battle_arena_mode() -> void:
	_unload_menu_diorama()
	_has_active_battle_arena = true
	if arena_node != null:
		arena_node.visible = true

func _setup_presentation() -> void:
	presentation = CombatPresentation.new()
	presentation.name = "CombatPresentation"
	presentation.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(presentation)

func _setup_initial_ninjas() -> void:
	player_visual = NINJA_SCENE.instantiate() as NinjaVisual
	player_visual.name = "PlayerNinja"
	player_visual.configure_character(1, false, AppSettings.player_skin_id)
	add_child(player_visual)

	ai_visual = NINJA_SCENE.instantiate() as NinjaVisual
	ai_visual.name = "AINinja"
	ai_visual.configure_character(2, true, AppSettings.ai_skin_id)
	add_child(ai_visual)

func _setup_combat_systems() -> void:
	match_ctrl = MatchController.new()
	var tuning: CombatTuning = load("res://data/combat/default_combat_tuning.tres")
	var map_def: MapDefinition = MapDefinition.load_map(AppSettings.selected_map_id)
	var weapons: Dictionary = {
		&"katana": load("res://data/weapons/katana.tres"),
	}
	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		var path := "res://data/weapons/%s.tres" % String(wid)
		if ResourceLoader.exists(path):
			weapons[wid] = load(path)
		else:
			weapons[wid] = WeaponDefinition.create_default(wid)
	match_ctrl.load_resources(tuning, map_def, weapons)
	match_ctrl.round_started.connect(_on_round_started)
	match_ctrl.round_ended.connect(_on_round_ended)
	match_ctrl.match_ended.connect(_on_match_ended)
	match_ctrl.combat_event_emitted.connect(_on_combat_event)
	match_ctrl.feedback_emitted.connect(_on_feedback_event)

	ai_ctrl = AIController.new()
	var ai_profile: AIProfile = load("res://data/ai/chunin_akakiba.tres")
	ai_ctrl.setup(ai_profile, match_ctrl.arena, 4242)

	player_input = PlayerInputAdapter.new()

	quest_dir = QuestDirector.new()
	quest_dir.stage_rebuilt.connect(_on_quest_stage_rebuilt)
	quest_dir.quest_state_changed.connect(_on_quest_state_changed)
	quest_dir.dialogue_updated.connect(func(line: Dictionary, has_more: bool, blocking: bool) -> void:
		if quest_ui != null:
			quest_ui.show_dialogue(line, has_more, blocking)
	)
	quest_dir.speaker_emote_requested.connect(_on_quest_speaker_emote)
	quest_dir.bark_emitted.connect(func(sid: StringName, sp_name: String, txt: String, acc: Color) -> void:
		if quest_ui != null:
			quest_ui.show_combat_bark(sid, sp_name, txt, acc)
		presentation.play_sfx_pitched(&"sfx_dialogue_tick", -8.0, QuestCatalog.get_speaker_voice_pitch(sid), 40)
	)
	quest_dir.chapter_intro_requested.connect(func(badge: String, title: String, loc_tag: String, _mname: String) -> void:
		if quest_ui != null:
			quest_ui.play_chapter_title_card(badge, title, loc_tag)
	)
	quest_dir.step_transition_started.connect(func(is_seamless: bool, _stitle: String) -> void:
		if quest_ui != null:
			quest_ui.play_ink_sweep_transition(is_seamless)
	)
	quest_dir.final_kill_triggered.connect(func(wpos: Vector2, _killer_id: int) -> void:
		presentation.trigger_final_kill_slowmo(wpos)
	)
	quest_dir.assist_prompt_requested.connect(func(fails: int) -> void:
		if quest_ui != null:
			quest_ui.show_assist_prompt(fails)
	)
	quest_dir.weapon_pick_requested.connect(func(wlist: Array, cur_w: StringName) -> void:
		if quest_ui != null:
			quest_ui.show_weapon_picker(wlist, cur_w)
	)
	quest_dir.chapter_completed.connect(_on_quest_chapter_completed)
	quest_dir.transient_banner.connect(func(txt: String, col: Color) -> void:
		if quest_ui != null:
			quest_ui.show_transient_banner(txt, col)
	)

	adventure_dir = AdventureDirector.new()
	var adv_layer := CanvasLayer.new()
	adv_layer.name = "AdventureHudLayer"
	adv_layer.layer = 15
	add_child(adv_layer)
	adventure_hud = AdventureHUD.new()
	adv_layer.add_child(adventure_hud)
	adventure_dir.snapshot_changed.connect(func(snap: Dictionary) -> void:
		if adventure_hud != null:
			adventure_hud.update_snapshot(snap)
	)
	adventure_dir.dialogue_changed.connect(func(st: Dictionary) -> void:
		var dlg_open: bool = bool(st.get("open", false))
		if adventure_hud != null:
			adventure_hud.update_dialogue(st)
		if _in_adventure and ui != null:
			ui.visible = not dlg_open
		if not dlg_open:
			player_input.clear_queued()
			_adv_post_dialogue_guard_ticks = 12
	)
	adventure_dir.interact_prompt_changed.connect(func(pr: Dictionary) -> void:
		if adventure_hud != null:
			adventure_hud.update_interact_prompt(pr)
	)
	adventure_dir.banner_requested.connect(func(txt: String, col: Color) -> void:
		if adventure_hud != null:
			adventure_hud.show_banner(txt, col)
	)
	adventure_dir.collectible_state_changed.connect(func(eid: StringName, collected: bool) -> void:
		if arena_node != null:
			arena_node.set_rpg_collectible_visible(eid, not collected)
	)
	adventure_dir.quest_object_state_changed.connect(func(eid: StringName, completed: bool) -> void:
		if arena_node != null:
			arena_node.set_rpg_quest_object_completed(eid, completed)
	)
	adventure_dir.gather_progress_changed.connect(func(st: Dictionary) -> void:
		if adventure_hud != null:
			adventure_hud.update_gather_progress(st)
	)
	adventure_dir.puzzle_target_state_changed.connect(func(eid: StringName, activated: bool) -> void:
		if arena_node != null:
			arena_node.set_rpg_puzzle_target_activated(eid, activated)
	)
	adventure_dir.obstacle_state_changed.connect(func(oid: StringName, on_flag: bool) -> void:
		if arena_node != null:
			var walls: Node = arena_node.get_node_or_null("SolidWalls")
			if walls != null:
				for ch: Node in walls.get_children():
					if ch is Node3D and String(ch.name).contains(String(oid)):
						(ch as Node3D).visible = on_flag
	)
	adventure_dir.actor_spawned_visual_requested.connect(_on_adventure_actor_spawned)
	adventure_dir.actor_visibility_changed.connect(func(aid: int, vis: bool) -> void:
		if _quest_visuals.has(aid):
			var nv: NinjaVisual = _quest_visuals[aid] as NinjaVisual
			if is_instance_valid(nv):
				nv.visible = vis
	)
	adventure_dir.combat_stance_changed.connect(func(in_combat: bool) -> void:
		if presentation != null:
			presentation.set_audio_mood(&"skirmish" if in_combat else &"shrine")
	)
	adventure_dir.sfx_requested.connect(_on_adventure_sfx_requested)
	adventure_dir.snapshot_changed.connect(func(_snap: Dictionary) -> void:
		_refresh_adventure_npc_overhead_markers()
		if arena_node != null and adventure_dir != null and adventure_dir.active:
			arena_node.apply_time_of_day(adventure_dir.get_world_hour())
	)
	adventure_dir.dialogue_changed.connect(func(st: Dictionary) -> void:
		if bool(st.get("open", false)) and adventure_dir != null:
			var nid: StringName = adventure_dir._active_dialogue_npc_id
			if nid != &"" and adventure_dir.npc_by_id.has(nid):
				var aid_n: int = int((adventure_dir.npc_by_id[nid] as Dictionary).get("actor_id", 0))
				if _quest_visuals.has(aid_n):
					var nv_n: NinjaVisual = _quest_visuals[aid_n] as NinjaVisual
					if is_instance_valid(nv_n):
						nv_n.trigger_emote(&"bow")
	)
	adventure_hud.dialogue_choice_selected.connect(func(idx: int) -> void:
		if adventure_dir != null:
			adventure_dir.select_dialogue_choice(idx)
	)
	adventure_hud.dialogue_advance_requested.connect(func() -> void:
		if adventure_dir != null:
			adventure_dir.advance_dialogue()
	)
	adventure_hud.loadout_weapon_toggled.connect(func(wid: StringName) -> void:
		if adventure_dir != null:
			adventure_dir.toggle_equipped_weapon(wid)
	)
	adventure_hud.inventory_use_requested.connect(func(iid: StringName) -> void:
		if adventure_dir != null:
			adventure_dir.use_item(iid)
	)
	adventure_hud.inventory_drop_requested.connect(func(iid: StringName) -> void:
		if adventure_dir != null:
			adventure_dir.drop_item(iid, 1)
	)
	adventure_hud.manual_save_requested.connect(func() -> void:
		if adventure_dir != null and adventure_dir.save_progress() == OK:
			adventure_hud.show_banner("✦ 已保存当前冒险进度", Color(0.76, 0.92, 0.68, 1.0))
	)
	adventure_hud.fast_travel_requested.connect(func(cp_id: StringName) -> void:
		if adventure_dir != null:
			adventure_dir.fast_travel_to_checkpoint(cp_id)
	)

func _setup_ui() -> void:
	ui = GameUI.new()
	ui.name = "GameUI"
	add_child(ui)

	quest_ui = QuestUI.new()
	quest_ui.name = "QuestUI"
	add_child(quest_ui)

	ui.start_weapon_select_requested.connect(func() -> void:
		_cleanup_quest_mode()
		_cleanup_training_mode()
		ui.show_weapon_select()
		_on_prep_stage_changed(ui.current_lobby_step)
		presentation.set_audio_mood(&"shrine")
	)
	ui.start_training_dojo_requested.connect(_start_training_dojo)
	ui.training_weapon_changed.connect(_on_training_weapon_changed)
	ui.training_dummy_weapon_changed.connect(func(wid: StringName) -> void:
		if not _in_training:
			return
		_training_dummy_weapon = wid
		_spawn_training_partner()
	)
	ui.training_map_changed.connect(func(mid: StringName) -> void:
		if not _in_training:
			return
		_training_map_id = mid
		_start_training_dojo()
	)
	ui.training_dummy_mode_changed.connect(_on_training_dummy_mode_changed)
	ui.training_gear_changed.connect(_on_training_gear_changed)
	ui.training_option_changed.connect(_on_training_option_changed)
	ui.training_reset_requested.connect(_reset_training_actors)
	ui.start_quest_hub_requested.connect(_open_quest_hub)
	ui.start_quest_chapter_requested.connect(_start_quest_chapter)

	# Pause Menu Quest Controls (cleanly hidden from live HUD!)
	ui.quest_retry_step_requested.connect(func() -> void:
		_set_paused(false)
		quest_dir.retry_current_step()
	)
	ui.quest_skip_step_requested.connect(func() -> void:
		_set_paused(false)
		quest_dir.skip_current_step()
	)
	ui.quest_exit_hub_requested.connect(func() -> void:
		_set_paused(false)
		_open_quest_hub()
	)

	quest_ui.start_chapter_requested.connect(_start_quest_chapter)
	quest_ui.chapter_preview_requested.connect(_preview_quest_chapter)
	quest_ui.clear_showcase_skin_requested.connect(_on_clear_showcase_skin)
	quest_ui.equip_unlocked_skin_requested.connect(func(sid: StringName) -> void:
		AppSettings.player_skin_id = sid
		AppSettings.save_settings()
		ui.selected_player_skin = sid
		ui._refresh_skin_buttons()
	)
	quest_ui.return_to_menu_requested.connect(_return_to_main_menu)
	quest_ui.go_to_duel_requested.connect(func() -> void:
		_cleanup_quest_mode()
		ui.show_weapon_select()
		presentation.set_audio_mood(&"shrine")
	)
	quest_ui.dialogue_advance_requested.connect(func() -> void: quest_dir.advance_dialogue())
	quest_ui.dialogue_visibility_changed.connect(func(vis_f: bool) -> void:
		if ui != null:
			ui.set_bottom_dock_suppressed(vis_f)
	)
	quest_ui.dialogue_tick_sfx.connect(func(pitch_v: float) -> void:
		presentation.play_sfx_pitched(&"sfx_dialogue_tick", -10.5, pitch_v, 30)
	)
	quest_ui.chapter_stamp_sfx.connect(func() -> void:
		presentation.play_sfx(&"sfx_chapter_stamp", -1.5, 120)
	)
	quest_ui.skip_step_requested.connect(func() -> void: quest_dir.skip_current_step())
	quest_ui.retry_step_requested.connect(func() -> void: quest_dir.retry_current_step())
	quest_ui.exit_to_hub_requested.connect(_open_quest_hub)
	quest_ui.weapon_picked.connect(func(wid: StringName) -> void:
		quest_dir.select_step_weapon(wid)
		if player_visual != null:
			player_visual.set_equipped_weapon(wid)
	)
	quest_ui.ui_click_sfx.connect(func() -> void: presentation.play_sfx(&"ui_click", -3.0, 30))

	ui.start_match_requested.connect(_start_new_match)
	ui.start_custom_match_requested.connect(_begin_staged_custom_match)
	ui.prep_roster_changed.connect(_on_prep_roster_changed)
	ui.prep_slot_selected.connect(func(aid: int) -> void:
		_selected_prep_actor_id = aid
		if ui != null:
			_selected_prep_slot_uid = ui.get_selected_slot_uid()
		_sync_prep_selection_highlights()
	)
	ui.prep_slot_uid_selected.connect(func(uid: int) -> void:
		_selected_prep_slot_uid = uid
		_sync_prep_selection_highlights()
	)
	ui.prep_stage_faction_focused.connect(func(_tid: int) -> void:
		_sync_prep_selection_highlights()
	)
	ui.rematch_requested.connect(func() -> void:
		if _last_match_config != null:
			_start_custom_match(_last_match_config)
		else:
			_start_new_match(match_ctrl.player_weapon_id, match_ctrl.ai_weapon_id, _last_player_build, _last_ai_build, _last_items_enabled, _last_ai_difficulty, _last_player_skin, _last_ai_skin)
	)
	ui.restart_round_requested.connect(func() -> void:
		_set_paused(false)
		if _in_match and match_ctrl != null:
			match_ctrl.start_round(match_ctrl.round_id)
	)
	ui.restart_match_requested.connect(func() -> void:
		_set_paused(false)
		if _in_training:
			_reset_training_actors()
			return
		if _last_match_config != null:
			_start_custom_match(_last_match_config)
		else:
			_start_new_match(match_ctrl.player_weapon_id, match_ctrl.ai_weapon_id, _last_player_build, _last_ai_build, _last_items_enabled, _last_ai_difficulty, _last_player_skin, _last_ai_skin)
	)
	ui.resume_requested.connect(func() -> void: _set_paused(false))
	ui.return_to_menu_requested.connect(func() -> void: _return_to_main_menu(-1))
	ui.return_to_lobby_requested.connect(func(step: int) -> void: _return_to_main_menu(step))
	ui.quit_requested.connect(func() -> void: get_tree().quit())
	ui.ui_click_sfx.connect(func() -> void: presentation.play_sfx(&"ui_click", -3.0, 30))
	ui.replay_toggle_requested.connect(toggle_kill_replay)
	ui.settings_audio_preview_requested.connect(_on_settings_audio_preview)
	ui.skin_changed.connect(func(aid: int, sid: StringName) -> void:
		var locked_shadow: bool = not AppSettings.is_skin_unlocked(sid, aid != 1)
		if aid == 1 and player_visual != null:
			player_visual.is_shadow_silhouette = locked_shadow
			player_visual.set_skin(sid)
		elif _inspect_drawer == &"ai_skin" and ai_visual != null:
			ai_visual.visible = true
			ai_visual.is_shadow_silhouette = locked_shadow
			ai_visual.set_skin(sid)
		elif _match_visuals.has(aid):
			var mv_s: NinjaVisual = _match_visuals[aid]
			if is_instance_valid(mv_s):
				mv_s.is_shadow_silhouette = locked_shadow
				mv_s.set_skin(sid)
		elif aid == 2 and ai_visual != null:
			ai_visual.is_shadow_silhouette = locked_shadow
			ai_visual.set_skin(sid)
		if not locked_shadow and presentation != null and presentation.voice_director != null:
			presentation.voice_director.play_select_voice(sid)
	)
	if presentation != null and presentation.voice_director != null:
		presentation.voice_director.announcer_callout_triggered.connect(func(_cid: StringName, t_cn: String, t_en: String, col: Color) -> void:
			if ui != null:
				ui.show_kill_streak_banner(t_cn, t_en, col)
		)
	ui.weapon_preview_changed.connect(func(aid: int, wid: StringName) -> void:
		if not _in_match and not _in_quest:
			if aid == 1 and player_visual != null:
				player_visual.set_equipped_weapon(wid)
			elif _match_visuals.has(aid):
				var mv_w: NinjaVisual = _match_visuals[aid]
				if is_instance_valid(mv_w):
					mv_w.set_equipped_weapon(wid)
			elif aid == 2 and ai_visual != null:
				ai_visual.set_equipped_weapon(wid)
	)
	ui.map_changed.connect(_on_lobby_map_changed)
	ui.prep_stage_changed.connect(_on_prep_stage_changed)
	ui.prep_drawer_changed.connect(func(d_id: StringName) -> void:
		_inspect_drawer = d_id
		if not _in_match and not _in_quest:
			if d_id == &"ai_skin" and ai_visual != null and ui != null:
				for mv_h: NinjaVisual in _match_visuals.values():
					if is_instance_valid(mv_h):
						mv_h.visible = false
				var ai_sl := ui._get_active_ai_edit_slot()
				var insp_sid: StringName = ai_sl.skin_id if ai_sl != null else AppSettings.ai_skin_id
				ai_visual.visible = true
				ai_visual.is_shadow_silhouette = not AppSettings.is_skin_unlocked(insp_sid, true)
				ai_visual.set_skin(insp_sid)
			elif d_id == &"player_skin":
				for mv_h2: NinjaVisual in _match_visuals.values():
					if is_instance_valid(mv_h2):
						mv_h2.visible = false
			elif d_id == &"":
				if player_visual != null:
					player_visual.is_shadow_silhouette = false
					player_visual.set_skin(AppSettings.player_skin_id)
				if ai_visual != null:
					ai_visual.is_shadow_silhouette = false
					ai_visual.set_skin(AppSettings.ai_skin_id)
				_position_menu_diorama()
	)

func _on_prep_stage_changed(_step: int) -> void:
	if _in_match or _in_quest or _in_training:
		return
	# 2-Step Lobby uses 2D map preview (Step 1) and dedicated isolated CharacterStudioViewport (Step 2),
	# so keep the underlying 3D arena clean & lightweight until match launch!
	_clear_match_extra_visuals()
	if player_visual != null:
		player_visual.visible = false
	if ai_visual != null:
		ai_visual.visible = false
	if ui != null:
		ui.update_prep_stage_badges([])

func _on_lobby_map_changed(map_id: StringName) -> void:
	_pending_map_id = map_id
	# Never rebuild 3D battle arenas while browsing maps/factions in the Lobby or Main Menu!
	# Switching maps in the lobby is instant (<1ms) and the 3D battle scene builds asynchronously on Match Launch.
	if not _in_match and not _in_quest and not _in_training and not _in_adventure:
		return
	apply_selected_map(map_id)

func apply_selected_map(map_id: StringName) -> void:
	var map_def: MapDefinition = MapDefinition.load_map(map_id)
	_enter_battle_arena_mode()
	_loaded_arena_map_id = map_id
	_pending_map_id = map_id
	if arena_node != null:
		arena_node.set_map_definition(map_def)
	if camera != null:
		_cam_base_size = map_def.camera_size
		camera.size = _cam_base_size
	if match_ctrl != null:
		match_ctrl.load_resources(null, map_def)
	if ai_ctrl != null and match_ctrl != null:
		var ai_profile: AIProfile = load("res://data/ai/chunin_akakiba.tres")
		ai_ctrl.setup(ai_profile, match_ctrl.arena, 4242)
	if not _in_match and not _in_quest:
		if ui != null and ui.weapon_select_panel != null and ui.weapon_select_panel.visible:
			_on_prep_stage_changed(ui.current_lobby_step)
		else:
			_position_menu_diorama()

func _begin_staged_custom_match(config: MatchModeConfig) -> void:
	if _is_loading_match or _is_returning_to_menu:
		return
	_is_loading_match = true
	var target_mid: StringName = _pending_map_id
	if target_mid == &"" and ui != null:
		target_mid = ui.selected_map_id
	if target_mid == &"":
		target_mid = AppSettings.selected_map_id
	var target_map: MapDefinition = MapDefinition.load_map(target_mid)
	var mode_lbl: String = config.get_roster_summary_label() if config != null else "影刃对决"

	# Stage 1: Show sleek Sumi-e Battle Loading Progress Overlay (with spinning shuriken progress bar!)
	if ui != null:
		ui.show_match_loading(target_map, mode_lbl, 0.16, "解析阵营与揭晓忍众配置...")
	await get_tree().process_frame

	# Stage 2: Unload Main Menu diorama & build 3D Battle Arena (only if map changed or not loaded!)
	_enter_battle_arena_mode()
	if _loaded_arena_map_id != target_mid or (arena_node != null and (arena_node.map_def == null or arena_node.map_def.map_id != target_mid or arena_node.get_child_count() == 0)):
		if ui != null:
			ui.update_match_loading(0.44, "构建 3D 决斗境域「%s」..." % target_map.display_name)
		await get_tree().process_frame
		if arena_node != null:
			arena_node.set_map_definition(target_map)
		if camera != null:
			_cam_base_size = target_map.camera_size
			camera.size = _cam_base_size
		_loaded_arena_map_id = target_mid
		_pending_map_id = target_mid

	# Stage 3: Bake collision geometry & AI navigation graph
	if ui != null:
		ui.update_match_loading(0.72, "烘焙地形碰撞与 AI 寻路网格...")
	await get_tree().process_frame
	if match_ctrl != null and (match_ctrl.map_def == null or match_ctrl.map_def.map_id != target_mid):
		match_ctrl.load_resources(null, target_map)
	if ai_ctrl != null and match_ctrl != null:
		var ai_profile: AIProfile = load("res://data/ai/chunin_akakiba.tres")
		ai_ctrl.setup(ai_profile, match_ctrl.arena, 4242)

	# Stage 4: Spawn all actors, visuals, voices & HUD
	if ui != null:
		ui.update_match_loading(0.92, "部署参战忍者与战局规则...")
	await get_tree().process_frame
	_start_custom_match(config)

	# Stage 5: 100% Complete & GPU settle before revealing combat!
	if ui != null:
		ui.show_match_loading(target_map, mode_lbl, 1.0, "战鼓齐鸣 · 拔刀入阵！")
	await get_tree().process_frame
	await get_tree().process_frame
	if ui != null:
		ui.hide_match_loading()
	_is_loading_match = false

func _preview_quest_chapter(chapter_id: StringName) -> void:
	if _in_match or _in_quest:
		return
	var ch: Dictionary = QuestCatalog.get_chapter(chapter_id)
	if ch.is_empty():
		return
	var map_id: StringName = ch.get("map_id", MapDefinition.MAP_CRESCENT_SHRINE)
	var mdef := MapDefinition.load_map(map_id)
	_enter_battle_arena_mode()
	if arena_node != null and (arena_node.map_def == null or arena_node.map_def.map_id != map_id or arena_node.get_child_count() == 0):
		arena_node.set_map_definition(mdef)
		_loaded_arena_map_id = map_id
	_cam_base_size = mdef.camera_size
	if player_visual != null:
		player_visual.visible = true
		player_visual.is_shadow_silhouette = false
		player_visual.set_skin(NinjaSkinDefinition.SKIN_SHADOW_MOON)
		var fws: Array = ch.get("featured_weapons", [&"straight"])
		player_visual.set_equipped_weapon(fws[0] if not fws.is_empty() else &"straight")
		player_visual.position = Vector3(-2.4, 0.0, 1.5)
		player_visual.rig_root.rotation.y = atan2(2.4, -1.5)
	if ai_visual != null:
		var lead_sid: StringName = ch.get("lead_skin", NinjaSkinDefinition.SKIN_RONIN_KASA)
		var ldef := NinjaSkinDefinition.load_skin(lead_sid)
		ai_visual.visible = true
		ai_visual.is_shadow_silhouette = false
		ai_visual.set_skin(lead_sid)
		ai_visual.set_equipped_weapon(ldef.signature_weapon_id)
		ai_visual.position = Vector3(2.4, 0.0, -1.5)
		ai_visual.rig_root.rotation.y = atan2(-2.4, 1.5)
	var mood: StringName = ch.get("audio_mood", &"shrine")
	presentation.set_audio_mood(&"dojo" if mood == &"dojo" else &"shrine")

func _on_clear_showcase_skin(skin_id: StringName) -> void:
	_clear_showcase_skin = skin_id
	_inspect_spin = 0.0
	if player_visual != null and skin_id != &"":
		player_visual.visible = true
		player_visual.is_shadow_silhouette = false
		player_visual.set_skin(skin_id)
		var sdef := NinjaSkinDefinition.load_skin(skin_id)
		player_visual.set_equipped_weapon(sdef.signature_weapon_id)
		player_visual.set_combat_hud_visible(false)
		player_visual.trigger_emote(&"ready", 1.8)
		if presentation != null and presentation.voice_director != null:
			presentation.voice_director.play_select_voice(skin_id)
	if ai_visual != null:
		ai_visual.visible = false

func _clear_match_extra_visuals() -> void:
	for aid: int in _match_visuals.keys():
		var nv: NinjaVisual = _match_visuals[aid]
		if is_instance_valid(nv):
			nv.queue_free()
	_match_visuals.clear()

func _on_prep_roster_changed(config: MatchModeConfig) -> void:
	if _in_match or _in_quest or _in_training or _in_quest_hub:
		return
	if _inspect_drawer == &"player_skin" or _inspect_drawer == &"ai_skin":
		return
	if ui != null and ui.weapon_select_panel != null and ui.weapon_select_panel.visible:
		return
	_position_prep_diorama(config)

func _position_prep_diorama(config: MatchModeConfig = null) -> void:
	_clear_match_extra_visuals()
	var is_prep_open: bool = (ui != null and ui.weapon_select_panel != null and ui.weapon_select_panel.visible)
	if config == null or (config.is_standard_1v1() and not config.is_ffa):
		var use_tint: bool = (config != null and config.should_apply_faction_visuals())
		var tmode: StringName = config.tint_mode if config != null else AppSettings.faction_tint_mode
		var s2_skin: StringName = AppSettings.ai_skin_id
		var s2_w: StringName = ui.selected_ai_weapon if ui != null else &"ricochet"
		var s2_uid: int = 2
		if config != null and config.slots.size() >= 2:
			s2_skin = config.slots[1].skin_id
			s2_w = config.slots[1].weapon_id
			s2_uid = config.slots[1].slot_uid
		if player_visual != null:
			player_visual.visible = true
			player_visual.set_meta("slot_uid", 1)
			player_visual.set_combat_hud_visible(not is_prep_open)
			player_visual.configure_faction_visual(1, tmode, use_tint, true, 1)
			player_visual.position = Vector3(-2.6, 0.0, 1.9)
			player_visual.rig_root.rotation.y = atan2(2.6, -1.9)
			player_visual.set_equipped_weapon(ui.selected_player_weapon if ui != null else &"curve")
		if ai_visual != null:
			ai_visual.visible = true
			ai_visual.set_meta("slot_uid", s2_uid)
			ai_visual.set_combat_hud_visible(not is_prep_open)
			ai_visual.configure_faction_visual(2, tmode, use_tint, false, 1)
			ai_visual.is_shadow_silhouette = (config != null and config.slots.size() >= 2 and config.slots[1].is_random_ai)
			ai_visual.set_skin(s2_skin)
			ai_visual.position = Vector3(2.6, 0.0, -1.9)
			ai_visual.rig_root.rotation.y = atan2(-2.6, 1.9)
			ai_visual.set_equipped_weapon(s2_w)
		_sync_prep_selection_highlights()
		return

	# Multi-actor / N-Faction / FFA 3D Prep Diorama: scales smoothly from 2..20+ actors & 2..12+ factions!
	if ai_visual != null:
		ai_visual.visible = false
	var show_tint: bool = config.should_apply_faction_visuals()
	var p_tid: int = config.get_player_team_id()
	var sorted_slots: Array[MatchModeConfig.ActorSlot] = config.get_sorted_slots_by_faction()
	var n: int = sorted_slots.size()
	var cam_scale: float = clampf(_cam_base_size / 22.8, 0.9, 1.85)

	var active_tids: Array[int] = config.get_distinct_team_ids()
	var team_seen: Dictionary = {}
	var team_totals: Dictionary = config.get_team_counts()

	for i in range(n):
		var slot: MatchModeConfig.ActorSlot = sorted_slots[i]
		var pos3 := Vector3.ZERO
		var look_target := Vector3.ZERO
		if config.is_ffa:
			var rad_x: float = (3.2 if n <= 6 else minf(5.6, 3.4 + float(n - 6) * 0.28)) * cam_scale
			var rad_z: float = (2.6 if n <= 6 else minf(4.6, 2.8 + float(n - 6) * 0.22)) * cam_scale
			var ang: float = float(i) / float(maxi(1, n)) * TAU + PI * 0.5
			pos3 = Vector3(cos(ang) * rad_x, 0.0, sin(ang) * rad_z)
			look_target = Vector3.ZERO
		else:
			var tid_i: int = slot.team_id
			var idx_in_t: int = int(team_seen.get(tid_i, 0))
			team_seen[tid_i] = idx_in_t + 1
			var tot_in_t: int = int(team_totals.get(tid_i, 1))
			var k_act: int = maxi(1, active_tids.size())
			var t_ord: int = active_tids.find(tid_i)
			if t_ord < 0:
				t_ord = 0
			if k_act <= 2:
				var cols: int = 1 if tot_in_t <= 4 else 2
				var rows_c: int = ceili(float(tot_in_t) / float(cols))
				var c_idx: int = idx_in_t / maxi(1, rows_c)
				var r_idx: int = idx_in_t % maxi(1, rows_c)
				var base_x: float = (-3.15 if t_ord == 0 else 3.15) * cam_scale
				var col_shift: float = (float(c_idx) * (-1.45 if t_ord == 0 else 1.45)) * cam_scale
				var sp_z: float = (2.05 if rows_c <= 3 else 1.55) * cam_scale
				var z_off: float = (float(r_idx) - float(rows_c - 1) * 0.5) * sp_z
				pos3 = Vector3(base_x + col_shift, 0.0, z_off + 0.30)
				look_target = Vector3(-base_x, 0.0, 0.0)
			elif k_act == 3:
				var anchors3: Array[Vector3] = [
					Vector3(-3.3, 0.0, 1.5) * cam_scale,
					Vector3(3.3, 0.0, 1.5) * cam_scale,
					Vector3(0.0, 0.0, -3.3) * cam_scale,
				]
				var tang3: Array[Vector3] = [
					Vector3(0.35, 0.0, 1.0).normalized(),
					Vector3(-0.35, 0.0, 1.0).normalized(),
					Vector3(1.0, 0.0, 0.0),
				]
				var sp3: float = (float(idx_in_t) - float(tot_in_t - 1) * 0.5) * (1.85 if tot_in_t <= 3 else 1.35)
				pos3 = anchors3[t_ord] + tang3[t_ord] * sp3
				look_target = Vector3.ZERO
			else:
				# 4..12+ Factions radial cluster placement (scales cleanly to large maps!)
				var ang_f: float = PI * 0.75 + float(t_ord) / float(k_act) * TAU
				var r_fac: float = (3.55 if k_act <= 4 else (4.55 if k_act <= 6 else 5.45)) * cam_scale
				var center_f := Vector3(cos(ang_f) * r_fac, 0.0, sin(ang_f) * (r_fac * 0.82))
				var tang_f := Vector3(-sin(ang_f), 0.0, cos(ang_f))
				var sp_step: float = 1.65 if k_act <= 4 else 1.20
				var sp_f: float = (float(idx_in_t) - float(tot_in_t - 1) * 0.5) * sp_step
				pos3 = center_f + tang_f * sp_f
				look_target = Vector3.ZERO

		var use_crowd_lod: bool = (n >= 12)
		var vis: NinjaVisual = null
		if slot.actor_id == 1 and player_visual != null:
			vis = player_visual
			vis.visible = true
			vis.is_shadow_silhouette = false
			vis.configure_all(1, false, slot.skin_id, 0 if config.is_ffa else slot.team_id, config.tint_mode, show_tint, true, p_tid, slot.weapon_id, false, use_crowd_lod)
		else:
			vis = NINJA_SCENE.instantiate() as NinjaVisual
			vis.name = "PrepActor_%d" % slot.actor_id
			vis.configure_all(slot.actor_id, slot.is_ai, slot.skin_id, 0 if config.is_ffa else slot.team_id, config.tint_mode, show_tint, false, p_tid, slot.weapon_id, false, use_crowd_lod)
			if slot.is_ai and slot.is_random_ai:
				vis.is_shadow_silhouette = true
				vis.set_skin(slot.skin_id)
			add_child(vis)
			_match_visuals[slot.actor_id] = vis
		vis.set_meta("slot_uid", slot.slot_uid)
		vis.position = pos3
		var d_look: Vector3 = look_target - pos3
		if vis.rig_root != null:
			vis.rig_root.rotation.y = atan2(d_look.x, d_look.z)
	_sync_prep_selection_highlights()

func _sync_prep_selection_highlights() -> void:
	var prep_vis: bool = (not _in_match and not _in_quest and not _in_training and ui != null and ui.weapon_select_panel != null and ui.weapon_select_panel.visible and _inspect_drawer == &"")
	var sel_uid: int = ui.get_selected_slot_uid() if ui != null else _selected_prep_slot_uid
	_selected_prep_slot_uid = sel_uid
	if player_visual != null:
		player_visual.set_speaking_highlight(prep_vis and int(player_visual.get_meta("slot_uid", 1)) == sel_uid)
	if ai_visual != null and ai_visual.visible:
		ai_visual.set_speaking_highlight(prep_vis and int(ai_visual.get_meta("slot_uid", 2)) == sel_uid)
	for aid_k: int in _match_visuals.keys():
		var mv_k: NinjaVisual = _match_visuals[aid_k]
		if is_instance_valid(mv_k):
			mv_k.set_speaking_highlight(prep_vis and int(mv_k.get_meta("slot_uid", aid_k)) == sel_uid)

func _update_prep_stage_badges() -> void:
	if ui == null or camera == null:
		return
	var show_b: bool = (
		not _in_match and not _in_quest and not _in_training and not _in_quest_hub
		and ui.weapon_select_panel != null and ui.weapon_select_panel.visible
		and ui.current_lobby_step == GameUI.LOBBY_STEP_TEAM
		and _inspect_drawer == &""
	)
	if not show_b:
		ui.update_prep_stage_badges([])
		return
	var cfg: MatchModeConfig = ui.get_active_match_config()
	if cfg == null:
		ui.update_prep_stage_badges([])
		return

	var stage_rect: Rect2 = ui.get_central_stage_rect()
	var sel_uid: int = ui.get_selected_slot_uid()
	var active_tids: Array[int] = cfg.get_distinct_team_ids()
	var focused_tid: int = ui.get_focused_stage_faction_id()
	if not (focused_tid in active_tids) and not active_tids.is_empty():
		focused_tid = active_tids[0]

	# Space-adaptive central stage display:
	# - Large team rosters (>6 actors or >4 factions or tight 720p stage width): show Faction Overview badges,
	#   and expand individual member badges for the currently focused faction (+ always show local player & selected slot!).
	var use_faction_overview: bool = (not cfg.is_ffa) and (cfg.slots.size() > 6 or active_tids.size() > 4 or stage_rect.size.x < 460.0)
	var entries: Array[Dictionary] = []

	if use_faction_overview:
		# 1. Emit per-faction overview summary badges at each cluster's centroid
		var team_positions: Dictionary = {} # tid -> Array[Vector3]
		var team_counts: Dictionary = cfg.get_team_counts()
		for slot: MatchModeConfig.ActorSlot in cfg.slots:
			var vis_c := _get_prep_visual_for_slot(slot)
			if vis_c == null:
				continue
			if not team_positions.has(slot.team_id):
				team_positions[slot.team_id] = []
			(team_positions[slot.team_id] as Array).append(vis_c.global_position)

		for tid: int in active_tids:
			var pts_t: Array = team_positions.get(tid, [])
			if pts_t.is_empty():
				continue
			var centroid := Vector3.ZERO
			for p_v in pts_t:
				centroid += (p_v as Vector3)
			centroid /= float(pts_t.size())
			var sp_c: Vector2 = camera.unproject_position(centroid + Vector3(0.0, 2.55, 0.0))
			var fcol_c: Color = FactionPalette.get_team_color(tid)
			var is_foc: bool = (tid == focused_tid)
			var lbl_c: String = "%s · %d人%s" % [
				FactionPalette.get_team_short_with_num(tid),
				int(team_counts.get(tid, pts_t.size())),
				" ▾" if is_foc else " ▸",
			]
			entries.append({
				"kind": &"faction_summary",
				"key": "F_%d" % tid,
				"team_id": tid,
				"screen_pos": sp_c,
				"label": lbl_c,
				"color": fcol_c,
				"is_focused": is_foc,
				"count": int(team_counts.get(tid, 0)),
			})

		# 2. Expand member badges ONLY for the focused team (plus always include local player & selected slot!)
		for slot_m: MatchModeConfig.ActorSlot in cfg.slots:
			var keep_member: bool = (slot_m.team_id == focused_tid) or (slot_m.slot_uid == 1) or (slot_m.slot_uid == sel_uid)
			if not keep_member:
				continue
			var vis_m := _get_prep_visual_for_slot(slot_m)
			if vis_m == null:
				continue
			var sp_m: Vector2 = camera.unproject_position(vis_m.global_position + Vector3(0.0, 2.05, 0.0))
			var fcol_m: Color = FactionPalette.get_team_color(slot_m.team_id)
			entries.append({
				"kind": &"member",
				"key": "U_%d" % slot_m.slot_uid,
				"slot_uid": slot_m.slot_uid,
				"actor_id": slot_m.actor_id,
				"team_id": slot_m.team_id,
				"screen_pos": sp_m,
				"num_badge": FactionPalette.get_faction_badge_with_crest(slot_m.team_id),
				"name": slot_m.get_resolved_name(),
				"weapon": CombatTypes.weapon_display_name(slot_m.weapon_id),
				"color": fcol_m,
				"is_player": not slot_m.is_ai,
				"is_selected": slot_m.slot_uid == sel_uid,
				"compact": false,
			})
		ui.update_prep_stage_badges(entries)
		return

	var compact_mode: bool = cfg.slots.size() > 6
	for slot: MatchModeConfig.ActorSlot in cfg.slots:
		var vis := _get_prep_visual_for_slot(slot)
		if vis == null:
			continue
		var screen_p: Vector2 = camera.unproject_position(vis.global_position + Vector3(0.0, 2.22, 0.0))
		var fcol: Color = FactionPalette.get_team_color(0 if cfg.is_ffa else slot.team_id, slot.actor_id)
		var num_s: String = ("#%d" % slot.actor_id) if cfg.is_ffa else FactionPalette.get_faction_badge_with_crest(slot.team_id)
		entries.append({
			"kind": &"member",
			"key": "U_%d" % slot.slot_uid,
			"slot_uid": slot.slot_uid,
			"actor_id": slot.actor_id,
			"team_id": slot.team_id,
			"screen_pos": screen_p,
			"num_badge": num_s,
			"name": slot.get_resolved_name(),
			"weapon": CombatTypes.weapon_display_name(slot.weapon_id),
			"color": fcol,
			"is_player": not slot.is_ai,
			"is_selected": slot.slot_uid == sel_uid,
			"compact": compact_mode,
		})
	ui.update_prep_stage_badges(entries)

func _get_prep_visual_for_slot(slot: MatchModeConfig.ActorSlot) -> NinjaVisual:
	var vis: NinjaVisual = null
	if slot.actor_id == 1:
		vis = player_visual
	elif _match_visuals.has(slot.actor_id):
		vis = _match_visuals[slot.actor_id]
	elif slot.actor_id == 2 and ai_visual != null and ai_visual.visible:
		vis = ai_visual
	if vis == null or not is_instance_valid(vis) or not vis.visible:
		return null
	return vis

func _is_first_person_arena_mode() -> bool:
	return (
		_in_match
		and match_ctrl != null
		and match_ctrl.vision_sys != null
		and match_ctrl.vision_sys.fog_mode == &"blind_back"
	)

func _is_first_person_camera_active() -> bool:
	return (
		_is_first_person_arena_mode()
		and not kill_replay.is_playing
		and (presentation == null or presentation.final_kill_slowmo_timer <= 0.0)
		and match_ctrl.phase in [CombatTypes.MatchPhase.READY, CombatTypes.MatchPhase.ACTIVE]
		and match_ctrl.player_actor != null
		and match_ctrl.player_actor.is_alive()
	)

func _ensure_ortho_camera() -> void:
	if camera == null:
		return
	if camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.near = 0.5
		camera.far = 260.0
		camera.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
		camera.size = _cam_base_size
		camera.position = _cam_base_pos

func _apply_first_person_camera(shake_scale: float = 0.35, dt: float = 0.016) -> void:
	if camera == null or match_ctrl == null or match_ctrl.player_actor == null:
		return
	if camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.near = 0.08
		camera.far = 260.0
		camera.fov = AppSettings.fp_fov
	var p_fp: NinjaController = match_ctrl.player_actor
	var fov_delta: float = 0.0
	if p_fp.is_grappling:
		fov_delta = 7.5
	elif p_fp.state == CombatTypes.ActionState.DODGE:
		fov_delta = 5.5
	elif (not player_input.holding_katana) and p_fp.is_charging and p_fp.ranged_weapon != null and p_fp.ranged_weapon.weapon_id == &"straight":
		fov_delta = -5.5 * p_fp.get_charge_ratio()
	var target_fov: float = AppSettings.fp_fov + fov_delta
	camera.fov = lerpf(camera.fov, target_fov, clampf(dt * 12.0, 0.0, 1.0))
	var eye_origin := Vector3(match_ctrl.player_actor.pos.x, match_ctrl.player_actor.pos_y + 1.62, match_ctrl.player_actor.pos.y)
	if player_visual != null:
		eye_origin = Vector3(player_visual.position.x, player_visual.position.y + 1.62, player_visual.position.z)
	var shake: Vector3 = presentation.get_camera_shake_offset() * shake_scale if presentation != null else Vector3.ZERO
	camera.position = eye_origin + shake
	camera.rotation = Vector3(player_input.fp_pitch, player_input.fp_yaw, 0.0)

func _position_menu_diorama() -> void:
	_in_match = false
	if player_input != null:
		player_input.first_person_mode = false
	if ui != null:
		ui.first_person_cursor_capture = false
	if player_visual != null:
		player_visual.set_first_person_hidden(false)
	if fp_viewmodel != null:
		fp_viewmodel.visible = false
	_ensure_ortho_camera()
	_clear_showcase_skin = &""
	match_ctrl.phase = CombatTypes.MatchPhase.MENU
	presentation.clear_round_fx()
	presentation.quest_parry_assist_enabled = false
	presentation.quest_pickup_beacons_enabled = false
	if arena_node != null:
		arena_node.set_altar_active(false)
	if not _has_active_battle_arena:
		# Dedicated Main Menu 3D diorama: frame both ninjas on the right-shifted moonlit terrace
		_clear_match_extra_visuals()
		_cam_base_size = 18.5
		if player_visual != null:
			player_visual.visible = true
			player_visual.is_shadow_silhouette = false
			player_visual.set_combat_hud_visible(false)
			player_visual.set_skin(AppSettings.player_skin_id)
			player_visual.set_equipped_weapon(ui.selected_player_weapon if ui != null else &"curve")
			player_visual.position = Vector3(-0.3, 0.0, 2.0)
			player_visual.rig_root.rotation.y = atan2(4.9, -3.4)
		if ai_visual != null:
			ai_visual.visible = true
			ai_visual.is_shadow_silhouette = false
			ai_visual.set_combat_hud_visible(false)
			ai_visual.set_skin(AppSettings.ai_skin_id)
			ai_visual.set_equipped_weapon(ui.selected_ai_weapon if ui != null else &"ricochet")
			ai_visual.position = Vector3(4.6, 0.0, -1.4)
			ai_visual.rig_root.rotation.y = atan2(-4.9, 3.4)
		return
	var active_cfg: MatchModeConfig = ui.get_active_match_config() if (ui != null and ui.weapon_select_panel != null and ui.weapon_select_panel.visible) else null
	_position_prep_diorama(active_cfg)

func _start_new_match(
	player_weapon: StringName,
	ai_weapon: StringName,
	player_build: ActorBuild = null,
	ai_build: ActorBuild = null,
	items_enabled: bool = false,
	ai_difficulty_override: StringName = &"",
	player_skin_override: StringName = &"",
	ai_skin_override: StringName = &""
) -> void:
	_set_paused(false)
	_cleanup_quest_mode()
	_cleanup_training_mode()
	_clear_match_extra_visuals()
	_match_ai_ctrls.clear()
	_last_match_config = null
	_spectator_fast_forward = false
	_inspect_drawer = &""
	_clear_showcase_skin = &""
	if not _has_active_battle_arena or _loaded_arena_map_id == &"" or (arena_node != null and arena_node.get_child_count() == 0):
		var eff_mid: StringName = _pending_map_id if _pending_map_id != &"" else AppSettings.selected_map_id
		apply_selected_map(eff_mid)
	if camera != null:
		camera.size = _cam_base_size
		camera.position = _cam_base_pos
		camera.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
	_in_match = true
	_match_seed_counter += 17
	_last_player_build = player_build.duplicate_build() if player_build != null else ActorBuild.create_empty(0)
	_last_ai_build = ai_build.duplicate_build() if ai_build != null else ActorBuild.create_empty(0)
	_last_items_enabled = items_enabled
	var eff_ai_diff: StringName = ai_difficulty_override if ai_difficulty_override != &"" else AppSettings.ai_difficulty_id
	var eff_p_skin: StringName = player_skin_override if player_skin_override != &"" else AppSettings.player_skin_id
	var eff_a_skin: StringName = ai_skin_override if ai_skin_override != &"" else AppSettings.ai_skin_id
	_last_ai_difficulty = eff_ai_diff
	_last_player_skin = eff_p_skin
	_last_ai_skin = eff_a_skin
	presentation.clear_round_fx()
	presentation.quest_parry_assist_enabled = false
	presentation.quest_pickup_beacons_enabled = false
	presentation.pickup_beacon_weapon_id = player_weapon
	presentation.set_audio_mood(&"skirmish")
	player_input.clear_queued()
	var ai_profile: AIProfile = AIProfile.load_difficulty(eff_ai_diff)
	ai_ctrl.setup(ai_profile, match_ctrl.arena, _match_seed_counter + 77)
	match_ctrl.start_match(
		player_weapon,
		ai_weapon,
		_match_seed_counter,
		_last_player_build,
		_last_ai_build,
		_last_items_enabled,
		AppSettings.get_parry_rule_ticks(),
		AppSettings.melee_enabled,
		AppSettings.fog_of_war_enabled,
		AppSettings.fog_of_war_mode
	)
	if match_ctrl.ai_actor != null:
		match_ctrl.ai_actor.display_name = ai_profile.ai_name
	var mirror_1v1: bool = (eff_p_skin == eff_a_skin)
	player_visual.visible = true
	player_visual.configure_all(1, false, eff_p_skin, 1, AppSettings.faction_tint_mode, mirror_1v1, true, 1, player_weapon, true, false)
	player_visual.set_speaking_highlight(false)
	ai_visual.visible = true
	ai_visual.configure_all(2, true, eff_a_skin, 2, AppSettings.faction_tint_mode, mirror_1v1, false, 1, ai_weapon, true, false)
	ai_visual.set_speaking_highlight(false)
	presentation.configure_faction_context(match_ctrl.actors, false, mirror_1v1)
	if presentation != null and presentation.voice_director != null:
		presentation.voice_director.clear_actor_registry()
		presentation.voice_director.reset_kill_streaks()
		presentation.voice_director.register_actor_skin(1, eff_p_skin, false)
		presentation.voice_director.register_actor_skin(2, eff_a_skin, false)
	ai_ctrl.reset_for_round(match_ctrl.sim_tick, _match_seed_counter + 77)
	ui.set_bottom_dock_suppressed(false)
	ui.clear_kill_feed()
	ui.show_hud()
	ui.hide_round_result()

func _start_custom_match(config: MatchModeConfig) -> void:
	if _pending_map_id != &"" and _pending_map_id != _loaded_arena_map_id:
		apply_selected_map(_pending_map_id)
	if config != null and match_ctrl != null and match_ctrl.map_def != null:
		var v_chk: Dictionary = config.validate_ready_to_start(match_ctrl.map_def, match_ctrl.arena)
		if not bool(v_chk.get("ok", true)):
			if ui != null:
				ui.show_lobby_toast(String(v_chk.get("reason", "当前地图无法容纳该阵容")), GameUI.VERMILION)
			return
	if config == null or (config.is_standard_1v1() and not config.friendly_fire):
		var p_s: MatchModeConfig.ActorSlot = config.get_slot_by_id(1) if config != null else null
		var a_s: MatchModeConfig.ActorSlot = config.get_slot_by_id(2) if config != null else null
		if p_s != null and a_s != null:
			var saved_cfg: MatchModeConfig = config.duplicate_config()
			_start_new_match(p_s.weapon_id, a_s.weapon_id, p_s.build, a_s.build, config.items_enabled, a_s.ai_difficulty, p_s.skin_id, a_s.skin_id)
			_last_match_config = saved_cfg
			return
	_set_paused(false)
	_cleanup_quest_mode()
	_cleanup_training_mode()
	_clear_match_extra_visuals()
	_match_ai_ctrls.clear()
	_spectator_fast_forward = false
	_inspect_drawer = &""
	_clear_showcase_skin = &""
	if not _has_active_battle_arena or _loaded_arena_map_id == &"" or (arena_node != null and arena_node.get_child_count() == 0):
		var eff_mid: StringName = _pending_map_id if _pending_map_id != &"" else AppSettings.selected_map_id
		apply_selected_map(eff_mid)
	if camera != null:
		camera.size = _cam_base_size
		camera.position = _cam_base_pos
		camera.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
	_in_match = true
	_match_seed_counter += 19
	_last_match_config = config.duplicate_config()
	_last_match_config.reassign_actor_ids()
	_last_items_enabled = _last_match_config.items_enabled
	presentation.clear_round_fx()
	presentation.quest_parry_assist_enabled = false
	presentation.quest_pickup_beacons_enabled = false
	presentation.set_audio_mood(&"skirmish")
	player_input.clear_queued()

	match_ctrl.start_custom_match(_last_match_config, _match_seed_counter)
	if match_ctrl.player_actor != null and match_ctrl.player_actor.ranged_weapon != null:
		presentation.pickup_beacon_weapon_id = match_ctrl.player_actor.ranged_weapon.weapon_id

	var use_faction_vis: bool = _last_match_config.should_apply_faction_visuals()
	presentation.configure_faction_context(match_ctrl.actors, _last_match_config.friendly_fire, use_faction_vis)

	if ai_visual != null:
		ai_visual.visible = false

	if presentation != null and presentation.voice_director != null:
		presentation.voice_director.clear_actor_registry()
		presentation.voice_director.reset_kill_streaks()

	var p_tid_match: int = _last_match_config.get_player_team_id()
	var use_crowd_lod_m: bool = (_last_match_config.slots.size() >= 12)
	for slot: MatchModeConfig.ActorSlot in _last_match_config.slots:
		if slot.is_ai:
			var prof: AIProfile = AIProfile.load_difficulty(slot.ai_difficulty)
			var ctrl_i := AIController.new()
			ctrl_i.setup(prof, match_ctrl.arena, _match_seed_counter + slot.actor_id * 113)
			_match_ai_ctrls[slot.actor_id] = ctrl_i

		var vis: NinjaVisual = null
		if slot.actor_id == 1 and player_visual != null:
			vis = player_visual
			vis.visible = true
			vis.configure_all(1, false, slot.skin_id, 0 if _last_match_config.is_ffa else slot.team_id, _last_match_config.tint_mode, use_faction_vis, true, p_tid_match, slot.weapon_id, true, use_crowd_lod_m)
		else:
			vis = NINJA_SCENE.instantiate() as NinjaVisual
			vis.name = "MatchActor_%d" % slot.actor_id
			vis.configure_all(slot.actor_id, slot.is_ai, slot.skin_id, 0 if _last_match_config.is_ffa else slot.team_id, _last_match_config.tint_mode, use_faction_vis, false, p_tid_match, slot.weapon_id, true, use_crowd_lod_m)
			add_child(vis)
			_match_visuals[slot.actor_id] = vis
		vis.set_speaking_highlight(false)
		if presentation != null and presentation.voice_director != null:
			presentation.voice_director.register_actor_skin(slot.actor_id, slot.skin_id, false)

	ui.set_bottom_dock_suppressed(false)
	ui.clear_kill_feed()
	ui.show_hud()
	ui.hide_round_result()

func _return_to_main_menu(target_lobby_step: int = -1) -> void:
	if _in_editor_playtest:
		_return_to_editor_from_playtest()
		return
	if _is_returning_to_menu:
		return
	var need_reload: bool = _has_active_battle_arena or _in_match or _in_training or _in_quest or _in_quest_hub
	if not need_reload:
		# Returning from Lobby (Map/Faction Select) where MenuDiorama is already active:
		# ZERO scene switch, ZERO rebuild, instant return!
		_set_paused(false)
		_clear_match_extra_visuals()
		_match_ai_ctrls.clear()
		_spectator_fast_forward = false
		player_input.clear_queued()
		_ensure_menu_diorama_loaded()
		ui.set_bottom_dock_suppressed(false)
		if target_lobby_step >= 0:
			ui.show_lobby_step(target_lobby_step, true)
		else:
			ui.show_main_menu()
		presentation.set_audio_mood(&"shrine")
		_position_menu_diorama()
		return
	_begin_staged_return_to_menu(target_lobby_step)

func _begin_staged_return_to_menu(target_lobby_step: int = -1) -> void:
	_is_returning_to_menu = true
	_set_paused(false)
	if kill_replay.is_playing:
		kill_replay.stop_playback(_collect_active_visuals_map())
		if ui != null:
			ui.set_replay_banner_visible(false)
	if ui != null:
		ui.show_menu_return_loading(0.18, "收刃归庭 · 清理战场单位与特效...")
	await get_tree().process_frame

	_cleanup_quest_mode()
	_cleanup_training_mode()
	_clear_match_extra_visuals()
	_match_ai_ctrls.clear()
	_spectator_fast_forward = false
	_in_match = false
	player_input.clear_queued()

	if ui != null:
		ui.update_match_loading(0.50, "卸载战斗地图与地形光照...")
	await get_tree().process_frame

	if arena_node != null:
		arena_node.clear_arena()
		arena_node.visible = false
	_loaded_arena_map_id = &""
	_has_active_battle_arena = false

	if ui != null:
		ui.update_match_loading(0.80, "加载暗黑水墨主菜单场景...")
	await get_tree().process_frame

	_ensure_menu_diorama_loaded()
	if camera != null:
		camera.size = _cam_base_size
		camera.position = _cam_base_pos
		camera.rotation_degrees = Vector3(-55.0, 0.0, 0.0)

	if ui != null:
		ui.update_match_loading(1.0, "残月归庭 · 欢迎归来")
	await get_tree().process_frame

	if ui != null:
		ui.set_bottom_dock_suppressed(false)
		if target_lobby_step >= 0:
			ui.show_lobby_step(target_lobby_step, true)
		else:
			ui.show_main_menu()
	presentation.set_audio_mood(&"shrine")
	_position_menu_diorama()
	_is_returning_to_menu = false

func _start_training_dojo() -> void:
	_set_paused(false)
	_cleanup_quest_mode()
	_clear_match_extra_visuals()
	_match_ai_ctrls.clear()
	_in_match = false
	_in_quest_hub = false
	_in_training = true
	_inspect_drawer = &""
	_clear_showcase_skin = &""
	_training_dummy_mode = &"instructor"
	_training_respawn_ticks = 0
	_enter_battle_arena_mode()
	var dojo_map := MapDefinition.load_map(_training_map_id)
	if arena_node != null:
		arena_node.set_map_definition(dojo_map)
	_loaded_arena_map_id = _training_map_id
	_cam_base_size = dojo_map.camera_size
	if camera != null:
		camera.size = _cam_base_size
		camera.position = _cam_base_pos
		camera.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
	presentation.clear_round_fx()
	presentation.quest_parry_assist_enabled = true
	presentation.quest_pickup_beacons_enabled = true
	presentation.set_audio_mood(&"dojo")
	player_input.clear_queued()
	var start_loadout: Array[StringName] = AppSettings.sanitize_weapon_loadout(ui.selected_player_weapons if ui != null else AppSettings.selected_player_weapons, ui.selected_player_weapon if ui != null else &"straight")
	var start_w: StringName = start_loadout[0]
	match_ctrl.start_quest_stage(dojo_map, start_w, Vector2(0.0, 5.2), Vector2(0.0, -1.0), 4096, false, false, -1, -1)
	match_ctrl.swap_player_loadout(start_loadout, 0)
	player_input.reset_for_round(true, start_loadout.size())
	match_ctrl.quest_mode_active = false
	match_ctrl.training_mode_active = true
	match_ctrl.training_infinite_ammo = false
	match_ctrl.training_auto_stamina = true
	match_ctrl.melee_enabled = AppSettings.melee_enabled
	if match_ctrl.player_actor != null:
		match_ctrl.player_actor.tuning.perfect_guard_ticks = AppSettings.get_parry_rule_ticks()
		var init_tr_gear: Array[StringName] = LoadoutGear.sanitize_gear_ids(ui.selected_player_gear if ui != null else AppSettings.selected_player_gear)
		match_ctrl.player_actor.setup_gear_loadout(init_tr_gear)
		if player_visual != null:
			player_visual.set_gear_visuals(match_ctrl.player_actor.has_guard_bracer, match_ctrl.player_actor.has_dash_boots, match_ctrl.player_actor.has_charge_seal)
		if ui != null:
			ui.sync_training_gear_ui(init_tr_gear)
	presentation.pickup_beacon_weapon_id = start_w
	if presentation != null and presentation.voice_director != null:
		presentation.voice_director.clear_actor_registry()
		presentation.voice_director.reset_kill_streaks()
		presentation.voice_director.register_actor_skin(1, AppSettings.player_skin_id, false)
	_spawn_training_partner()
	if player_visual != null:
		player_visual.visible = true
		player_visual.is_shadow_silhouette = false
		player_visual.set_combat_hud_visible(true)
		player_visual.set_speaking_highlight(false)
		player_visual.set_skin(AppSettings.player_skin_id)
		player_visual.set_equipped_weapon(start_w)
	ui.set_bottom_dock_suppressed(false)
	ui.show_training_hud(start_w, _training_dummy_mode)
	ui.hide_round_result()

func _cleanup_training_mode() -> void:
	_in_training = false
	_training_brain = null
	_training_respawn_ticks = 0
	if match_ctrl != null:
		match_ctrl.training_mode_active = false
	if ui != null:
		ui.hide_training_panel()
	if presentation != null:
		presentation.quest_parry_assist_enabled = false

func _spawn_training_partner() -> void:
	if match_ctrl == null:
		return
	match_ctrl.actors = [match_ctrl.player_actor]
	match_ctrl.ai_actor = null
	match_ctrl.proj_sys.clear_all()
	var is_dum: bool = _training_dummy_mode in [&"static", &"patrol", &"guard"]
	var pname: String = "演武木人" if is_dum else ("发镖教官·孤笠" if _training_dummy_mode == &"instructor" else "陪练·赤牙")
	var brain_kind: StringName = &"dummy_static"
	match _training_dummy_mode:
		&"patrol": brain_kind = &"dummy_patrol"
		&"guard": brain_kind = &"dummy_guard"
		&"instructor": brain_kind = &"instructor_shoot"
		&"sparring": brain_kind = &"enemy_skirmish"
		_: brain_kind = &"dummy_static"
	var p_pos := Vector2(0.0, -4.4)
	var partner: NinjaController = match_ctrl.add_quest_actor(2, pname, 2, _training_dummy_weapon, p_pos, Vector2(0.0, 1.0), is_dum)
	partner.tuning.perfect_guard_ticks = AppSettings.get_parry_rule_ticks()
	_training_brain = QuestNpcBrain.new()
	_training_brain.setup({
		"id": 2,
		"brain": brain_kind,
		"pos": p_pos,
		"patrol_a": Vector2(-4.2, -4.4),
		"patrol_b": Vector2(4.2, -4.4),
		"guard_dir": Vector2(0.0, 1.0),
		"fire_interval_ticks": 100,
		"reaction_mult": 1.10,
	}, match_ctrl.arena, 4096)
	if ai_visual != null:
		ai_visual.visible = true
		ai_visual.is_shadow_silhouette = false
		ai_visual.set_combat_hud_visible(true)
		ai_visual.set_speaking_highlight(false)
		if is_dum:
			ai_visual.configure_dummy(2)
			if presentation != null and presentation.voice_director != null:
				presentation.voice_director.register_actor_skin(2, NinjaSkinDefinition.SKIN_RONIN_KASA, true)
		else:
			var sid: StringName = NinjaSkinDefinition.SKIN_RONIN_KASA if _training_dummy_mode == &"instructor" else AppSettings.ai_skin_id
			ai_visual.configure_character(2, true, sid)
			ai_visual.set_equipped_weapon(_training_dummy_weapon)
			if presentation != null and presentation.voice_director != null:
				presentation.voice_director.register_actor_skin(2, sid, false)

func _reset_training_actors() -> void:
	if not _in_training or match_ctrl == null:
		return
	_training_respawn_ticks = 0
	presentation.clear_round_fx()
	if presentation.voice_director != null:
		presentation.voice_director.reset_kill_streaks()
	if match_ctrl.player_actor != null:
		match_ctrl.player_actor.reset_for_round(Vector2(0.0, 5.2), Vector2(0.0, -1.0), match_ctrl.sim_tick)
	_spawn_training_partner()
	presentation.spawn_smoke_poof(Vector2(0.0, -4.4), Color(0.50, 0.90, 0.82))

func _on_training_weapon_changed(wid: StringName) -> void:
	if not _in_training or match_ctrl == null:
		return
	match_ctrl.proj_sys.clear_all()
	if match_ctrl.player_actor != null and match_ctrl.player_actor.weapon_slots.size() > 1:
		var cur_ids: Array[StringName] = []
		for w_sl: WeaponDefinition in match_ctrl.player_actor.weapon_slots:
			if w_sl != null:
				cur_ids.append(w_sl.weapon_id)
		var act_idx: int = clampi(match_ctrl.player_actor.active_weapon_slot, 0, maxi(0, cur_ids.size() - 1))
		var exist_i: int = cur_ids.find(wid)
		if exist_i >= 0:
			act_idx = exist_i
		else:
			cur_ids[act_idx] = wid
		match_ctrl.swap_player_loadout(cur_ids, act_idx)
	else:
		match_ctrl.swap_player_weapon(wid, -1)
	if match_ctrl.player_actor != null:
		match_ctrl.player_actor.tuning.perfect_guard_ticks = AppSettings.get_parry_rule_ticks()
	presentation.pickup_beacon_weapon_id = wid
	if player_visual != null:
		player_visual.set_equipped_weapon(wid)

func _on_training_dummy_mode_changed(mode_id: StringName) -> void:
	if not _in_training:
		return
	_training_dummy_mode = mode_id
	_reset_training_actors()

func _on_training_gear_changed(gear_ids: Array) -> void:
	if not _in_training or match_ctrl == null or match_ctrl.player_actor == null:
		return
	var clean_g: Array[StringName] = LoadoutGear.sanitize_gear_ids(gear_ids)
	match_ctrl.player_actor.setup_gear_loadout(clean_g)
	if player_visual != null:
		player_visual.set_gear_visuals(
			match_ctrl.player_actor.has_guard_bracer,
			match_ctrl.player_actor.has_dash_boots,
			match_ctrl.player_actor.has_charge_seal
		)
	if ui != null:
		ui.show_transient_alert("演武忍装：%s" % LoadoutGear.format_compact_badges(clean_g, match_ctrl.player_actor.weapon_slots.size()), GameUI.GOLD)

func _on_training_option_changed(opt_key: StringName, enabled: bool) -> void:
	if not _in_training:
		return
	match opt_key:
		&"inf_ammo": match_ctrl.training_infinite_ammo = enabled
		&"auto_stam": match_ctrl.training_auto_stamina = enabled
		&"parry_assist": presentation.quest_parry_assist_enabled = enabled

func _open_quest_hub() -> void:
	_set_paused(false)
	_cleanup_quest_mode()
	_in_quest_hub = true
	player_input.clear_queued()
	ui.set_bottom_dock_suppressed(false)
	ui.hide_all_screens()
	_position_menu_diorama()
	quest_ui.show_chapter_hub()

func _start_quest_chapter(chapter_id: StringName) -> void:
	_set_paused(false)
	_in_match = false
	_in_quest_hub = false
	_in_quest = true
	_inspect_drawer = &""
	_clear_showcase_skin = &""
	_enter_battle_arena_mode()
	player_input.clear_queued()
	ui.set_bottom_dock_suppressed(false)
	ui.show_hud()
	ui.hide_round_result()
	quest_ui.show_quest_hud()
	if presentation != null and presentation.voice_director != null:
		presentation.voice_director.reset_kill_streaks()
	quest_dir.start_chapter(chapter_id, match_ctrl)

func _cleanup_quest_mode() -> void:
	_in_quest = false
	_in_quest_hub = false
	_clear_showcase_skin = &""
	if quest_dir != null:
		quest_dir.stop_quest()
	if quest_ui != null:
		quest_ui.hide_all()
	if ui != null:
		ui.set_bottom_dock_suppressed(false)
	if presentation != null:
		presentation.quest_parry_assist_enabled = false
		presentation.quest_pickup_beacons_enabled = false
	for aid: int in _quest_visuals.keys():
		var nv: NinjaVisual = _quest_visuals[aid]
		if is_instance_valid(nv):
			nv.queue_free()
	_quest_visuals.clear()
	for wp_n: MeshInstance3D in _quest_waypoints:
		if is_instance_valid(wp_n):
			wp_n.queue_free()
	_quest_waypoints.clear()
	if ai_visual != null:
		ai_visual.visible = true
		ai_visual.set_combat_hud_visible(true)
		ai_visual.set_speaking_highlight(false)
	if player_visual != null:
		player_visual.visible = true
		player_visual.set_combat_hud_visible(true)
		player_visual.set_speaking_highlight(false)
		player_visual.set_skin(AppSettings.player_skin_id)

func _on_quest_stage_rebuilt(map_def: MapDefinition, specs: Array) -> void:
	var seamless: bool = quest_dir.last_transition_seamless
	if arena_node != null:
		# Seamless dojo / same-map progression: avoid jarring geometry teardown & rebuild!
		if not seamless or arena_node.map_def == null or arena_node.map_def.map_id != map_def.map_id or arena_node.get_child_count() == 0:
			_enter_battle_arena_mode()
			arena_node.set_map_definition(map_def)
			_loaded_arena_map_id = map_def.map_id
		else:
			arena_node.reset_shoji_doors()
	if camera != null:
		_cam_base_size = map_def.camera_size
		if not seamless:
			camera.size = _cam_base_size
			camera.position = _cam_base_pos
			camera.rotation_degrees = Vector3(-55.0, 0.0, 0.0)
	presentation.clear_round_fx()
	presentation.quest_parry_assist_enabled = quest_dir.is_parry_assist_step()
	presentation.set_audio_mood(quest_dir.get_audio_mood())
	player_input.clear_queued()

	for aid: int in _quest_visuals.keys():
		var old_nv: NinjaVisual = _quest_visuals[aid]
		if is_instance_valid(old_nv):
			old_nv.queue_free()
	_quest_visuals.clear()

	if ai_visual != null:
		ai_visual.visible = false
	if player_visual != null:
		player_visual.visible = true
		player_visual.set_combat_hud_visible(true)
		player_visual.set_speaking_highlight(false)
		player_visual.configure_character(1, false, NinjaSkinDefinition.SKIN_SHADOW_MOON)
		player_visual.set_equipped_weapon(match_ctrl.player_weapon_id)
	if presentation != null and presentation.voice_director != null:
		presentation.voice_director.clear_actor_registry()
		presentation.voice_director.register_actor_skin(1, NinjaSkinDefinition.SKIN_SHADOW_MOON, false)

	for sp_v in specs:
		var sp: Dictionary = sp_v
		var aid: int = int(sp.get("id", 2))
		var team: int = int(sp.get("team", 2))
		var is_dum: bool = bool(sp.get("dummy", false))
		var nv := NINJA_SCENE.instantiate() as NinjaVisual
		nv.name = "QuestActor_%d" % aid
		add_child(nv)
		if is_dum:
			nv.configure_dummy(aid)
			if presentation != null and presentation.voice_director != null:
				presentation.voice_director.register_actor_skin(aid, NinjaSkinDefinition.SKIN_AKAKIBA_ONI, true)
		else:
			var sid: StringName = sp.get("skin", NinjaSkinDefinition.SKIN_AKAKIBA_ONI)
			nv.configure_character(aid, team != 1, sid)
			nv.set_team_ring_color(Color(0.30, 0.90, 0.84, 1.0) if team == 1 else Color(0.95, 0.30, 0.24, 1.0))
			nv.set_equipped_weapon(sp.get("weapon", &"straight"))
			if presentation != null and presentation.voice_director != null:
				presentation.voice_director.register_actor_skin(aid, sid, false)
		_quest_visuals[aid] = nv
		if seamless:
			var sp_p: Vector2 = sp.get("pos", Vector2.ZERO)
			presentation.spawn_smoke_poof(sp_p, Color(0.45, 0.88, 0.78) if team == 1 else Color(0.95, 0.56, 0.32))

	for wp_old: MeshInstance3D in _quest_waypoints:
		if is_instance_valid(wp_old):
			wp_old.queue_free()
	_quest_waypoints.clear()
	for wp: Dictionary in quest_dir.waypoints:
		var pos2: Vector2 = wp["pos"]
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.15; tm.outer_radius = 1.32; tm.rings = 36; tm.ring_segments = 8
		ring.mesh = tm
		ring.position = Vector3(pos2.x, 0.055, pos2.y)
		ring.scale = Vector3(1.0, 0.24, 1.0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.45, 0.95, 0.82, 0.88)
		rmat.emission_enabled = true
		rmat.emission = Color(0.38, 0.92, 0.80)
		rmat.emission_energy_multiplier = 2.2
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = rmat
		add_child(ring)
		_quest_waypoints.append(ring)

func _on_quest_speaker_emote(skin_id: StringName, emote: StringName) -> void:
	var vis: NinjaVisual = _find_visual_by_skin(skin_id)
	if vis != null:
		vis.trigger_emote(emote, 1.35)

func _find_visual_by_skin(skin_id: StringName) -> NinjaVisual:
	if skin_id == NinjaSkinDefinition.SKIN_SHADOW_MOON:
		return player_visual
	for aid_k: int in _quest_visuals.keys():
		var cand_v: NinjaVisual = _quest_visuals[aid_k]
		if is_instance_valid(cand_v) and not cand_v.is_dummy_visual and cand_v.skin_def != null and cand_v.skin_def.skin_id == skin_id:
			return cand_v
	return null

func _on_quest_state_changed(snap: Dictionary) -> void:
	if quest_ui != null:
		quest_ui.update_quest_snapshot(snap)

func _on_quest_chapter_completed(summary: Dictionary) -> void:
	_in_quest = false
	player_input.clear_queued()
	presentation.quest_parry_assist_enabled = false
	presentation.quest_pickup_beacons_enabled = false
	presentation.set_audio_mood(&"shrine")
	for aid: int in _quest_visuals.keys():
		var nv: NinjaVisual = _quest_visuals[aid]
		if is_instance_valid(nv):
			nv.queue_free()
	_quest_visuals.clear()
	if ui != null:
		ui.set_bottom_dock_suppressed(false)
		ui.hide_all_screens()
	if quest_ui != null:
		quest_ui.show_chapter_clear(summary)
	presentation.play_sfx(&"round_end", 0.0, 100)

func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if paused and ui != null:
		ui.first_person_cursor_capture = false
	ui.show_pause(paused, _in_quest, _in_training)
	player_input.clear_queued()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and (_in_match or _in_quest or _in_training) and not get_tree().paused:
		if _in_training or _in_quest or match_ctrl.phase in [CombatTypes.MatchPhase.READY, CombatTypes.MatchPhase.ACTIVE, CombatTypes.MatchPhase.ROUND_RESULT]:
			_set_paused(true)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle", false):
		AppSettings.debug_overlay_enabled = not AppSettings.debug_overlay_enabled
		return

	if event.is_action_pressed("pause", false):
		if _in_adventure and not get_tree().paused:
			if adventure_dir != null and adventure_dir.is_dialogue_open():
				adventure_dir.close_dialogue()
				get_viewport().set_input_as_handled()
				return
			if adventure_hud != null and adventure_hud.close_all_modals():
				get_viewport().set_input_as_handled()
				return
		if (_in_match or _in_quest or _in_training or _in_adventure) and match_ctrl.phase in [CombatTypes.MatchPhase.READY, CombatTypes.MatchPhase.ACTIVE, CombatTypes.MatchPhase.ROUND_RESULT]:
			_set_paused(not get_tree().paused)
			get_viewport().set_input_as_handled()
		return

	if _in_adventure and not get_tree().paused:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc_toggle: Key = (event as InputEventKey).physical_keycode
			if kc_toggle == KEY_B or kc_toggle == KEY_I:
				if adventure_hud != null and (adventure_dir == null or not adventure_dir.is_dialogue_open()):
					adventure_hud.toggle_loadout_panel()
					get_viewport().set_input_as_handled()
					return
			elif kc_toggle == KEY_M:
				if adventure_hud != null and (adventure_dir == null or not adventure_dir.is_dialogue_open()):
					adventure_hud.toggle_full_map()
					if adventure_hud.is_full_map_open() and adventure_dir != null:
						adventure_hud.update_minimap(adventure_dir.get_minimap_snapshot())
					get_viewport().set_input_as_handled()
					return
			elif kc_toggle == KEY_C:
				if adventure_dir != null and not adventure_dir.is_dialogue_open() and (adventure_hud == null or not adventure_hud.is_blocking_combat()):
					adventure_dir.toggle_combat_stance()
					get_viewport().set_input_as_handled()
					return
		if adventure_hud != null and adventure_hud.is_blocking_combat():
			return
		if adventure_dir != null and adventure_dir.is_dialogue_open():
			if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
				var kc_adv: Key = (event as InputEventKey).physical_keycode
				if kc_adv == KEY_1:
					adventure_dir.select_dialogue_choice(0)
					get_viewport().set_input_as_handled()
					return
				elif kc_adv == KEY_2:
					adventure_dir.select_dialogue_choice(1)
					get_viewport().set_input_as_handled()
					return
				elif kc_adv == KEY_3:
					adventure_dir.select_dialogue_choice(2)
					get_viewport().set_input_as_handled()
					return
				elif kc_adv == KEY_F or kc_adv == KEY_SPACE or kc_adv == KEY_ENTER:
					if adventure_hud != null:
						adventure_hud.handle_dialogue_click_or_advance(false)
					else:
						adventure_dir.advance_dialogue()
					get_viewport().set_input_as_handled()
					return
			return
		# Immediate responsive [F] / interact trigger when not in dialogue
		if adventure_dir != null and (
			(InputMap.has_action("interact") and event.is_action_pressed("interact", false))
			or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).physical_keycode == KEY_F or (event as InputEventKey).keycode == KEY_F))
		):
			if adventure_dir.trigger_interact_now():
				get_viewport().set_input_as_handled()
				return
		if match_ctrl.phase == CombatTypes.MatchPhase.READY:
			if player_input.handle_ready_weapon_switch(event, ui.is_blocking_combat_input(), match_ctrl.player_actor):
				get_viewport().set_input_as_handled()
				return
		player_input.handle_unhandled_input(event, ui.is_blocking_combat_input())
		return

	if _in_training and not get_tree().paused:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).physical_keycode == KEY_R:
			_reset_training_actors()
			get_viewport().set_input_as_handled()
			return
		if match_ctrl.phase == CombatTypes.MatchPhase.READY:
			if player_input.handle_ready_weapon_switch(event, ui.is_blocking_combat_input(), match_ctrl.player_actor):
				get_viewport().set_input_as_handled()
				return
		player_input.handle_unhandled_input(event, ui.is_blocking_combat_input())
		return

	if _in_quest and not get_tree().paused:
		if quest_ui != null and quest_ui.dialogue_box != null and quest_ui.dialogue_box.visible and event.is_action_pressed("ui_accept", false):
			quest_ui.handle_dialogue_confirm()
			get_viewport().set_input_as_handled()
			return
		var blocked_q: bool = ui.is_blocking_combat_input() or quest_ui.is_blocking_combat_input() or quest_dir.is_blocking_input()
		player_input.handle_unhandled_input(event, blocked_q)
		return

	if _in_match and not get_tree().paused:
		# Allow R key (or Gamepad Y) during ROUND_RESULT & MATCH_RESULT to toggle 2.5s slow-motion Kill Replay!
		var can_replay_phase: bool = match_ctrl.phase in [CombatTypes.MatchPhase.ROUND_RESULT, CombatTypes.MatchPhase.MATCH_RESULT]
		if can_replay_phase and event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc: Key = (event as InputEventKey).physical_keycode
			if kc == KEY_R:
				toggle_kill_replay()
				get_viewport().set_input_as_handled()
				return
			elif kill_replay.is_playing and kc == KEY_Q:
				var new_sp: float = kill_replay.toggle_playback_speed()
				if ui != null:
					ui.set_replay_banner_visible(true, kill_replay.play_cursor / float(maxi(1, kill_replay.get_frame_count() - 1)), new_sp, kill_replay.is_paused, int(floor(kill_replay.play_cursor)) + 1, kill_replay.get_frame_count())
				get_viewport().set_input_as_handled()
				return
			elif kill_replay.is_playing and kc == KEY_SPACE:
				var now_p: bool = kill_replay.toggle_pause()
				if ui != null:
					ui.set_replay_banner_visible(true, kill_replay.play_cursor / float(maxi(1, kill_replay.get_frame_count() - 1)), kill_replay.playback_speed, now_p, int(floor(kill_replay.play_cursor)) + 1, kill_replay.get_frame_count())
				get_viewport().set_input_as_handled()
				return
			elif kill_replay.is_playing and (kc == KEY_LEFT or kc == KEY_A or kc == KEY_RIGHT or kc == KEY_D):
				var step_dir: int = -1 if (kc == KEY_LEFT or kc == KEY_A) else 1
				var rep_s: Dictionary = kill_replay.step_single_frame(step_dir, _collect_active_visuals_map())
				if presentation != null:
					presentation.render_replay_projectiles(rep_s.get("projectiles", []))
				if ui != null:
					ui.set_replay_banner_visible(true, float(rep_s.get("progress", 0.0)), float(rep_s.get("speed", 0.55)), true, int(rep_s.get("frame_idx", 1)), int(rep_s.get("frame_total", 1)))
				get_viewport().set_input_as_handled()
				return
			elif kill_replay.is_playing and kc == KEY_ESCAPE:
				toggle_kill_replay()
				get_viewport().set_input_as_handled()
				return
		elif can_replay_phase and event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			var jb_r: JoyButton = (event as InputEventJoypadButton).button_index
			if jb_r == JOY_BUTTON_Y:
				toggle_kill_replay()
				get_viewport().set_input_as_handled()
				return
			elif kill_replay.is_playing and jb_r == JOY_BUTTON_X:
				var new_sp_j: float = kill_replay.toggle_playback_speed()
				if ui != null:
					ui.set_replay_banner_visible(true, kill_replay.play_cursor / float(maxi(1, kill_replay.get_frame_count() - 1)), new_sp_j)
				get_viewport().set_input_as_handled()
				return
			elif kill_replay.is_playing and (jb_r == JOY_BUTTON_A or jb_r == JOY_BUTTON_B):
				toggle_kill_replay()
				get_viewport().set_input_as_handled()
				return
		# Allow LMB or RMB after 0.65s to skip remaining ROUND_RESULT banner wait for instant next-round flow!
		if can_replay_phase and (event.is_action_pressed("melee", false) or event.is_action_pressed("dodge", false)):
			if kill_replay.is_playing:
				toggle_kill_replay()
				get_viewport().set_input_as_handled()
				return
			if match_ctrl.phase == CombatTypes.MatchPhase.ROUND_RESULT and match_ctrl.try_skip_round_result():
				get_viewport().set_input_as_handled()
				return
		# Spectator 2x fast-forward toggle (RMB/LB) & target cycling (LMB/RB) when local player falls early in a multi-actor round!
		if match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE and match_ctrl.is_multi_actor_match() and match_ctrl.player_actor != null and not match_ctrl.player_actor.is_alive():
			if event.is_action_pressed("dodge", false):
				_spectator_fast_forward = not _spectator_fast_forward
				get_viewport().set_input_as_handled()
				return
			if event.is_action_pressed("melee", false):
				_spectator_target_index += 1
				get_viewport().set_input_as_handled()
				return
		if match_ctrl.phase == CombatTypes.MatchPhase.READY:
			if player_input.handle_ready_weapon_switch(event, ui.is_blocking_combat_input(), match_ctrl.player_actor):
				get_viewport().set_input_as_handled()
				return
		player_input.handle_unhandled_input(event, ui.is_blocking_combat_input())

func _physics_process(_delta: float) -> void:
	if (not _in_match and not _in_quest and not _in_training and not _in_adventure) or get_tree().paused:
		return

	if _in_adventure:
		if (adventure_dir != null and adventure_dir.is_dialogue_open()) or (adventure_hud != null and adventure_hud.is_blocking_combat()):
			player_input.clear_queued()
			return
		if _adv_post_dialogue_guard_ticks > 0:
			_adv_post_dialogue_guard_ticks -= 1
			player_input.clear_queued()
		var a_cmds: Dictionary = {}
		var p_cmd: CombatCommand = null
		if match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE and match_ctrl.player_actor != null:
			p_cmd = player_input.sample_command(
				match_ctrl.player_actor.pos,
				camera,
				get_viewport(),
				match_ctrl.tuning.aim_deadzone_distance,
				ui.is_blocking_combat_input(),
				match_ctrl.arena,
				match_ctrl.actors,
				null,
				match_ctrl.player_actor.active_weapon_slot,
				match_ctrl.player_actor.weapon_slots.size(),
				match_ctrl.player_actor.ranged_weapon.weapon_id if match_ctrl.player_actor.ranged_weapon != null else &""
			)
			if adventure_dir != null and not adventure_dir.is_combat_stance():
				if p_cmd.melee_pressed or p_cmd.melee_charge_pressed or p_cmd.throw_pressed or p_cmd.charge_pressed or p_cmd.dodge_pressed:
					adventure_dir.set_combat_stance(true)
				else:
					# In Exploration stance: character faces walk direction naturally
					if p_cmd.move.length_squared() > 0.01:
						p_cmd.aim = p_cmd.move.normalized()
					else:
						p_cmd.aim = match_ctrl.player_actor.facing_dir
			a_cmds[1] = p_cmd
			var adv_npc_cmds: Dictionary = adventure_dir.compute_npc_commands()
			for k_adv: int in adv_npc_cmds.keys():
				a_cmds[k_adv] = adv_npc_cmds[k_adv]
		else:
			player_input.clear_queued()
		var adv_evs: Array[CombatEvent] = match_ctrl.step_tick(a_cmds)
		adventure_dir.step_tick(p_cmd, adv_evs)
		return

	if _in_training:
		var t_cmds: Dictionary = {}
		if match_ctrl.player_actor != null:
			t_cmds[1] = player_input.sample_command(
				match_ctrl.player_actor.pos,
				camera,
				get_viewport(),
				match_ctrl.tuning.aim_deadzone_distance,
				ui.is_blocking_combat_input(),
				match_ctrl.arena,
				match_ctrl.actors,
				null,
				match_ctrl.player_actor.active_weapon_slot,
				match_ctrl.player_actor.weapon_slots.size(),
				match_ctrl.player_actor.ranged_weapon.weapon_id if match_ctrl.player_actor.ranged_weapon != null else &""
			)
		if match_ctrl.ai_actor != null and _training_brain != null:
			t_cmds[2] = _training_brain.compute_command(match_ctrl.ai_actor, match_ctrl)
		match_ctrl.step_tick(t_cmds)
		# Auto-respawn dead player or training dummy after 1.1s smoothly
		var p_dead: bool = match_ctrl.player_actor != null and not match_ctrl.player_actor.is_alive()
		var d_dead: bool = match_ctrl.ai_actor != null and not match_ctrl.ai_actor.is_alive()
		if p_dead or d_dead:
			_training_respawn_ticks += 1
			if _training_respawn_ticks >= 66:
				_training_respawn_ticks = 0
				if p_dead and match_ctrl.player_actor != null:
					match_ctrl.player_actor.reset_for_round(Vector2(0.0, 5.2), Vector2(0.0, -1.0), match_ctrl.sim_tick)
					presentation.spawn_smoke_poof(Vector2(0.0, 5.2), Color(0.45, 0.90, 0.92))
				if d_dead and match_ctrl.ai_actor != null:
					match_ctrl.ai_actor.reset_for_round(Vector2(0.0, -4.4), Vector2(0.0, 1.0), match_ctrl.sim_tick)
					if _training_brain != null:
						_training_brain.reset_for_round(match_ctrl.sim_tick, 4096 + match_ctrl.sim_tick)
					presentation.spawn_smoke_poof(Vector2(0.0, -4.4), Color(0.95, 0.65, 0.35))
		else:
			_training_respawn_ticks = 0
		return

	if _in_quest:
		if quest_dir.is_blocking_input() or (quest_ui != null and quest_ui.is_blocking_combat_input()):
			player_input.clear_queued()
			return
		var q_cmds: Dictionary = {}
		if match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE and match_ctrl.player_actor != null:
			q_cmds[1] = player_input.sample_command(
				match_ctrl.player_actor.pos,
				camera,
				get_viewport(),
				match_ctrl.tuning.aim_deadzone_distance,
				false,
				match_ctrl.arena,
				match_ctrl.actors,
				null,
				match_ctrl.player_actor.active_weapon_slot,
				match_ctrl.player_actor.weapon_slots.size(),
				match_ctrl.player_actor.ranged_weapon.weapon_id if match_ctrl.player_actor.ranged_weapon != null else &""
			)
			var npc_cmds: Dictionary = quest_dir.compute_npc_commands()
			for k: int in npc_cmds.keys():
				q_cmds[k] = npc_cmds[k]
		else:
			player_input.clear_queued()
		match_ctrl.step_tick(q_cmds)
		quest_dir.step_tick()
		return

	if match_ctrl.is_multi_actor_match():
		player_input.first_person_mode = _is_first_person_camera_active()
		var player_dead_spec: bool = (
			match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE
			and match_ctrl.player_actor != null
			and not match_ctrl.player_actor.is_alive()
		)
		var sim_steps: int = 2 if (_spectator_fast_forward and player_dead_spec) else 1
		for _s_i in range(sim_steps):
			var m_cmds: Dictionary = {}
			if match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE:
				if match_ctrl.player_actor != null and match_ctrl.player_actor.is_alive():
					m_cmds[1] = player_input.sample_command(
						match_ctrl.player_actor.pos,
						camera,
						get_viewport(),
						match_ctrl.tuning.aim_deadzone_distance,
						ui.is_blocking_combat_input(),
						match_ctrl.arena,
						match_ctrl.actors,
						match_ctrl.vision_sys,
						match_ctrl.player_actor.active_weapon_slot,
						match_ctrl.player_actor.weapon_slots.size(),
						match_ctrl.player_actor.ranged_weapon.weapon_id if match_ctrl.player_actor.ranged_weapon != null else &""
					)
					if (player_input.holding_katana and match_ctrl.player_actor.is_charging) or ((not player_input.holding_katana) and match_ctrl.player_actor.is_melee_charging):
						match_ctrl.player_actor.cancel_charge()
				else:
					player_input.clear_queued()
				for act: NinjaController in match_ctrl.actors:
					if act != null and act.is_ai and _match_ai_ctrls.has(act.actor_id):
						var aic: AIController = _match_ai_ctrls[act.actor_id]
						m_cmds[act.actor_id] = aic.compute_command_multi(act, match_ctrl)
			else:
				player_input.clear_queued()
			if not kill_replay.is_playing:
				match_ctrl.step_tick(m_cmds)
				if match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE:
					kill_replay.record_tick(match_ctrl)
			if match_ctrl.phase != CombatTypes.MatchPhase.ACTIVE:
				break
		return

	player_input.first_person_mode = _is_first_person_camera_active()
	var cmds: Dictionary = {}
	if match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE:
		var p_cmd: CombatCommand = player_input.sample_command(
			match_ctrl.player_actor.pos,
			camera,
			get_viewport(),
			match_ctrl.tuning.aim_deadzone_distance,
			ui.is_blocking_combat_input(),
			match_ctrl.arena,
			match_ctrl.actors,
			match_ctrl.vision_sys,
			match_ctrl.player_actor.active_weapon_slot,
			match_ctrl.player_actor.weapon_slots.size(),
			match_ctrl.player_actor.ranged_weapon.weapon_id if match_ctrl.player_actor.ranged_weapon != null else &""
		)
		if (player_input.holding_katana and match_ctrl.player_actor.is_charging) or ((not player_input.holding_katana) and match_ctrl.player_actor.is_melee_charging):
			match_ctrl.player_actor.cancel_charge()
		var a_cmd: CombatCommand = ai_ctrl.compute_command(
			match_ctrl.ai_actor,
			match_ctrl.player_actor,
			match_ctrl
		)
		cmds[1] = p_cmd
		cmds[2] = a_cmd
	else:
		player_input.clear_queued()

	if not kill_replay.is_playing:
		match_ctrl.step_tick(cmds)
		if match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE:
			kill_replay.record_tick(match_ctrl)

func _process(delta: float) -> void:
	if get_tree().paused:
		return

	# Non-combat stages: Chapter Clear 3D Unlock Showcase, Gallery Inspector, Scroll Hub / Menu Diorama
	if not _in_match and not _in_quest and not _in_training and not _in_adventure:
		_ensure_ortho_camera()
		if fp_viewmodel != null:
			fp_viewmodel.visible = false
		if player_visual != null:
			player_visual.set_first_person_hidden(false)
		if ui != null:
			ui.first_person_cursor_capture = false
		if arena_node != null:
			arena_node.update_fog_of_war(null, false, delta)
			arena_node.sync_interactive_occluders(null, Vector2.ZERO, false, delta)
		if _clear_showcase_skin != &"" and quest_ui != null and quest_ui.clear_panel != null and quest_ui.clear_panel.visible:
			_inspect_spin += delta * 0.72
			if player_visual != null:
				player_visual.position = Vector3(1.55, 0.0, 1.05)
				player_visual.rig_root.rotation.y = 0.28 + sin(_inspect_spin) * 0.85
			var goal_p := Vector3(0.0, 6.0, 7.6)
			var goal_r := Vector3(-37.0, 0.0, 0.0)
			camera.position = camera.position.lerp(goal_p, clampf(delta * 7.5, 0.0, 1.0))
			camera.rotation_degrees = camera.rotation_degrees.lerp(goal_r, clampf(delta * 7.5, 0.0, 1.0))
			camera.size = lerpf(camera.size, 4.15, clampf(delta * 7.5, 0.0, 1.0))
			return

		var hero_step_showcase: bool = (
			ui != null and ui.weapon_select_panel != null and ui.weapon_select_panel.visible
			and ui.current_lobby_step == GameUI.LOBBY_STEP_HERO
		)
		if _inspect_drawer == &"player_skin" or _inspect_drawer == &"ai_skin" or hero_step_showcase:
			_inspect_spin += delta * 0.65
			var is_ai_insp: bool = (_inspect_drawer == &"ai_skin" and not hero_step_showcase)
			var target_vis: NinjaVisual = ai_visual if is_ai_insp else player_visual
			var other_vis: NinjaVisual = player_visual if is_ai_insp else ai_visual
			if target_vis != null:
				target_vis.position = Vector3(-1.55, 0.0, 1.05) if is_ai_insp else Vector3(0.85, 0.0, 1.05)
				target_vis.rig_root.rotation.y = 0.35 + sin(_inspect_spin) * 0.85
			if other_vis != null:
				other_vis.position = Vector3(8.5, 0.0, -8.5)
			var goal_pos := Vector3(0.0, 6.2, 7.8)
			var goal_rot := Vector3(-38.0, 0.0, 0.0)
			camera.position = camera.position.lerp(goal_pos, clampf(delta * 8.0, 0.0, 1.0))
			camera.rotation_degrees = camera.rotation_degrees.lerp(goal_rot, clampf(delta * 8.0, 0.0, 1.0))
			camera.size = lerpf(camera.size, 4.2, clampf(delta * 8.0, 0.0, 1.0))
			return

		var sway_amp: float = 0.65 if _in_quest_hub else 0.8
		var hub_z_shift: float = 1.6 if _in_quest_hub else 0.0
		var base_target := _cam_base_pos + Vector3(sin(Time.get_ticks_msec() * 0.00035) * sway_amp, 0.0, hub_z_shift)
		camera.position = camera.position.lerp(base_target, clampf(delta * 6.5, 0.0, 1.0))
		camera.rotation_degrees = camera.rotation_degrees.lerp(Vector3(-55.0, 0.0, 0.0), clampf(delta * 6.5, 0.0, 1.0))
		camera.size = lerpf(camera.size, _cam_base_size, clampf(delta * 6.5, 0.0, 1.0))
		_update_prep_stage_badges()
		return

	# Presentation-only 2.5s slow-motion Kill Replay playback (never alters 60Hz logic!)
	if kill_replay.is_playing:
		_ensure_ortho_camera()
		if fp_viewmodel != null:
			fp_viewmodel.visible = false
		if player_visual != null:
			player_visual.set_first_person_hidden(false)
		if ui != null:
			ui.first_person_cursor_capture = false
		var vmap_r: Dictionary = _collect_active_visuals_map()
		var rep: Dictionary = kill_replay.step_playback(delta, vmap_r)
		if presentation != null:
			presentation.render_replay_projectiles(rep.get("projectiles", []))
		if camera != null and bool(rep.get("has_focus_pos", false)):
			var fp: Vector2 = rep.get("focus_pos", Vector2.ZERO)
			var rep_cam_pos := _cam_base_pos + Vector3(fp.x * 0.42, 0.0, fp.y * 0.42)
			var rep_cam_size: float = _cam_base_size * 0.78
			camera.position = camera.position.lerp(rep_cam_pos, clampf(delta * 5.5, 0.0, 1.0))
			camera.size = lerpf(camera.size, rep_cam_size, clampf(delta * 5.5, 0.0, 1.0))
		if ui != null:
			ui.set_replay_banner_visible(true, float(rep.get("progress", 0.0)), float(rep.get("speed", 0.55)), bool(rep.get("paused", false)), int(rep.get("frame_idx", 1)), int(rep.get("frame_total", 1)))
		if bool(rep.get("done", false)):
			toggle_kill_replay()
		return

	# Sync presentation visuals (hitstop pauses 75ms; parry micro-freeze 42ms; final-kill slowmo 0.22x!)
	# Pure visual interpolation smoothly bridges 60Hz logic ticks on 120Hz/144Hz+ displays.
	var vis_delta: float = delta
	var interp_alpha: float = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	if presentation.kill_hitstop_timer > 0.0 or presentation.parry_hitstop_timer > 0.0:
		vis_delta = 0.0
		interp_alpha = 1.0
	elif presentation.final_kill_slowmo_timer > 0.0:
		vis_delta = delta * 0.22
	if match_ctrl.phase != CombatTypes.MatchPhase.ACTIVE:
		interp_alpha = 1.0

	if match_ctrl.player_actor != null:
		player_visual.visible = true
		player_visual.holding_katana_stance = player_input.holding_katana
		player_visual.sync_from_controller(match_ctrl.player_actor, match_ctrl.sim_tick, vis_delta, interp_alpha)
		player_visual.set_smoke_stealth(false)
		# Free-duel & Quest low-ammo pickup beacon guidance (matches player's own weapon!)
		presentation.quest_pickup_beacons_enabled = (
			match_ctrl.player_actor.ammo <= 0
			and not match_ctrl.proj_sys.pickups.is_empty()
		)
		presentation.pickup_beacon_weapon_id = match_ctrl.player_actor.ranged_weapon.weapon_id if match_ctrl.player_actor.ranged_weapon != null else &""

	var cam_goal_pos: Vector3 = _cam_base_pos
	var cam_goal_size: float = _cam_base_size
	var use_tactical_cam: bool = (_in_match or _in_adventure) and match_ctrl.map_def != null and (_in_adventure or match_ctrl.fog_of_war_enabled or match_ctrl.map_def.half_extent >= 15.0)
	if use_tactical_cam:
		var tac: Dictionary = _compute_tactical_camera_goal()
		cam_goal_pos = tac["pos"]
		cam_goal_size = float(tac["size"])

	if _in_adventure:
		for act_adv: NinjaController in match_ctrl.actors:
			if act_adv == null or act_adv.actor_id == 1:
				continue
			if _quest_visuals.has(act_adv.actor_id):
				var av: NinjaVisual = _quest_visuals[act_adv.actor_id]
				if is_instance_valid(av):
					av.sync_from_controller(act_adv, match_ctrl.sim_tick, vis_delta, interp_alpha)
		if adventure_hud != null and adventure_dir != null:
			adventure_hud.update_minimap(adventure_dir.get_minimap_snapshot())

	if _in_quest:
		for act: NinjaController in match_ctrl.actors:
			if act == null or act.actor_id == 1:
				continue
			if _quest_visuals.has(act.actor_id):
				var qv: NinjaVisual = _quest_visuals[act.actor_id]
				if is_instance_valid(qv):
					qv.sync_from_controller(act, match_ctrl.sim_tick, vis_delta, interp_alpha)
					qv.set_smoke_stealth(false)
		for wi in range(mini(_quest_waypoints.size(), quest_dir.waypoints.size())):
			var wnode: MeshInstance3D = _quest_waypoints[wi]
			var wdata: Dictionary = quest_dir.waypoints[wi]
			if is_instance_valid(wnode):
				var vis_w: bool = not bool(wdata["visited"])
				wnode.visible = vis_w
				if vis_w:
					var p_s: float = 0.94 + 0.08 * sin(Time.get_ticks_msec() * 0.008 + float(wi))
					wnode.scale = Vector3(p_s, 0.24, p_s)

		# Clear speaking highlights first, then light up active dialogue speaker + gentle camera micro-focus!
		player_visual.set_speaking_highlight(false)
		for qv_h: NinjaVisual in _quest_visuals.values():
			if is_instance_valid(qv_h):
				qv_h.set_speaking_highlight(false)

		var sp_info: Dictionary = quest_dir.get_current_speaker_info()
		if not sp_info.is_empty() and quest_ui != null and camera != null:
			var sp_skin: StringName = sp_info.get("skin", &"")
			var sp_name: String = String(sp_info.get("speaker", ""))
			var sp_vis: NinjaVisual = _find_visual_by_skin(sp_skin)
			if sp_vis != null:
				sp_vis.set_speaking_highlight(true)
				# Gentle cinematic camera micro-focus toward speaking character (~26% pan + slight zoom)
				cam_goal_pos = _cam_base_pos + Vector3(sp_vis.global_position.x * 0.26, 0.0, sp_vis.global_position.z * 0.22)
				cam_goal_size = _cam_base_size * 0.86
				var screen_p: Vector2 = camera.unproject_position(sp_vis.global_position + Vector3(0.0, 2.20, 0.0))
				quest_ui.update_speaker_callout(screen_p, true, sp_name, sp_vis.accent_color)
			else:
				quest_ui.update_speaker_callout(Vector2.ZERO, false)
		elif quest_ui != null:
			quest_ui.update_speaker_callout(Vector2.ZERO, false)

		# Track live in-combat bark bubble above the speaking NPC!
		if quest_ui != null and camera != null:
			var bark_sid: StringName = quest_ui.get_active_bark_skin()
			if bark_sid != &"":
				var b_vis: NinjaVisual = _find_visual_by_skin(bark_sid)
				if b_vis != null:
					var bp: Vector2 = camera.unproject_position(b_vis.global_position + Vector3(0.0, 2.35, 0.0))
					quest_ui.update_bark_position(bp, true)
				else:
					quest_ui.update_bark_position(Vector2.ZERO, false)
	elif match_ctrl.is_multi_actor_match():
		var fp_cam_active_early: bool = _is_first_person_camera_active()
		var fow_on_m: bool = _in_match and match_ctrl.vision_sys != null and match_ctrl.vision_sys.enabled
		var my_party_m: int = match_ctrl.get_player_party_id()
		for act_m: NinjaController in match_ctrl.actors:
			if act_m == null or act_m.actor_id == 1:
				continue
			if _match_visuals.has(act_m.actor_id):
				var mv: NinjaVisual = _match_visuals[act_m.actor_id]
				if is_instance_valid(mv):
					mv.sync_from_controller(act_m, match_ctrl.sim_tick, vis_delta, interp_alpha)
					mv.set_smoke_stealth(false)
					if not fow_on_m:
						mv.visible = true
					elif fp_cam_active_early and match_ctrl.player_actor != null and match_ctrl.player_actor.is_alive():
						var same_p: bool = (match_ctrl.get_actor_party_id(act_m) == my_party_m)
						mv.visible = same_p or match_ctrl.vision_sys.is_actor_visible_in_first_person(match_ctrl.player_actor, act_m, match_ctrl.arena, match_ctrl.proj_sys, match_ctrl.sim_tick)
					else:
						mv.visible = match_ctrl.vision_sys.is_actor_visible_to_viewer(act_m.actor_id)
	elif match_ctrl.ai_actor != null:
		var fp_cam_active_1v1: bool = _is_first_person_camera_active()
		var fow_on_1v1: bool = _in_match and match_ctrl.vision_sys != null and match_ctrl.vision_sys.enabled
		ai_visual.sync_from_controller(match_ctrl.ai_actor, match_ctrl.sim_tick, vis_delta, interp_alpha)
		ai_visual.set_smoke_stealth(false)
		if not fow_on_1v1:
			ai_visual.visible = true
		elif fp_cam_active_1v1 and match_ctrl.player_actor != null and match_ctrl.player_actor.is_alive():
			ai_visual.visible = match_ctrl.vision_sys.is_actor_visible_in_first_person(match_ctrl.player_actor, match_ctrl.ai_actor, match_ctrl.arena, match_ctrl.proj_sys, match_ctrl.sim_tick)
		else:
			ai_visual.visible = match_ctrl.vision_sys.is_actor_visible_to_viewer(match_ctrl.ai_actor.actor_id)

	# Presentation-only Final Kill Slow-Motion dramatic framing + Parry Zoom Kick!
	if presentation.final_kill_slowmo_timer > 0.0:
		var fk: Vector2 = presentation.final_kill_focus_pos
		if use_tactical_cam:
			cam_goal_pos = _cam_base_pos + Vector3(fk.x, 0.0, fk.y)
			cam_goal_size = minf(cam_goal_size, 13.8)
		else:
			cam_goal_pos = _cam_base_pos + Vector3(fk.x * 0.32, 0.0, fk.y * 0.28)
			cam_goal_size = _cam_base_size * 0.80
	elif presentation.cam_zoom_kick > 0.01:
		cam_goal_size = maxf(10.0, cam_goal_size - presentation.cam_zoom_kick)

	var fp_cam_active: bool = _is_first_person_camera_active()
	player_input.first_person_mode = fp_cam_active
	if player_visual != null:
		player_visual.set_first_person_hidden(fp_cam_active)

	arena_node.set_altar_active(match_ctrl.is_altar_active())
	arena_node.sync_breakable_walls(match_ctrl.arena)
	arena_node.update_wind_visuals(match_ctrl.arena.get_wind_state(match_ctrl.active_tick))
	# In first-person arena mode, hide the overhead 2D fog veil plane (3D geometry + VisionSystem actor hiding handle visibility naturally)
	arena_node.update_fog_of_war(
		match_ctrl.vision_sys,
		_in_match and match_ctrl.fog_of_war_enabled and not fp_cam_active,
		delta,
		match_ctrl.actors,
		match_ctrl.arena,
		match_ctrl.proj_sys,
		match_ctrl.is_ffa_mode
	)
	var lp_pos: Vector2 = match_ctrl.player_actor.pos if match_ctrl.player_actor != null else Vector2.ZERO
	var lp_alive: bool = match_ctrl.player_actor != null and match_ctrl.player_actor.is_alive()
	arena_node.sync_interactive_occluders(match_ctrl.vision_sys, lp_pos, lp_alive, delta, fp_cam_active)
	arena_node.update_terrain_streaming(lp_pos, 160.0, 1)

	# Smooth camera framing (or first-person eye camera in "孤影盲背" arena mode)
	if fp_cam_active:
		_apply_first_person_camera(0.35, delta)
		if fp_viewmodel != null:
			fp_viewmodel.sync_state(true, match_ctrl.player_actor, player_input.holding_katana, match_ctrl.sim_tick, vis_delta)
		if ui != null and ui._hud_minimap != null:
			ui._hud_minimap.heading_override = player_input.get_fp_forward_2d()
	else:
		_ensure_ortho_camera()
		if fp_viewmodel != null:
			fp_viewmodel.sync_state(false, null, true, match_ctrl.sim_tick, vis_delta)
		if ui != null and ui._hud_minimap != null:
			ui._hud_minimap.heading_override = Vector2.ZERO
		var cam_smooth: float = clampf(delta * 7.0, 0.0, 1.0)
		camera.size = lerpf(camera.size, cam_goal_size, cam_smooth)
		camera.position = camera.position.lerp(cam_goal_pos, cam_smooth) + presentation.get_camera_shake_offset()

	var q_block: bool = _in_quest and (quest_dir.is_blocking_input() or (quest_ui != null and quest_ui.is_blocking_combat_input()))
	var adv_free_cursor: bool = _in_adventure and (
		adventure_dir == null
		or not adventure_dir.is_combat_stance()
		or adventure_dir.is_dialogue_open()
		or (adventure_hud != null and adventure_hud.is_blocking_combat())
	)
	ui.force_cursor_visible = adv_free_cursor
	ui.first_person_cursor_capture = fp_cam_active and match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE and not ui.is_blocking_combat_input() and not get_tree().paused
	var show_reticle: bool = (
		match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE
		and not ui.is_blocking_combat_input()
		and not q_block
		and not adv_free_cursor
		and not get_tree().paused
	)
	presentation.update_visuals(match_ctrl, ai_ctrl, player_input.last_ground_cursor, show_reticle, delta, interp_alpha, player_input.holding_katana, fp_cam_active)
	ui.using_gamepad_input = player_input.using_gamepad_aim
	ui.player_holding_katana = player_input.holding_katana
	ui.split_trigger_optimal = presentation.split_trigger_optimal
	if player_input.using_gamepad_aim and camera != null:
		var gp_3d := Vector3(player_input.last_ground_cursor.x, player_input.last_aim_ground_y + 0.08, player_input.last_ground_cursor.y)
		ui.gamepad_crosshair_pos = camera.unproject_position(gp_3d)
	else:
		ui.gamepad_crosshair_pos = Vector2(-1.0, -1.0)
	ui.update_hud(match_ctrl, ai_ctrl, _spectator_fast_forward)

	# Project world-space lethal cause-of-death callout tag right above impact point
	if not presentation.last_lethal_callout.is_empty() and camera != null:
		var lc: Dictionary = presentation.last_lethal_callout
		var lpos: Vector2 = lc["pos"]
		var sp_l: Vector2 = camera.unproject_position(Vector3(lpos.x, 1.85, lpos.y))
		var st_prefix: String = String(lc.get("stamp", ""))
		var full_txt: String = ("【%s】%s" % [st_prefix, String(lc["text"])]) if not st_prefix.is_empty() else String(lc["text"])
		ui.update_lethal_callout(sp_l, true, full_txt, lc["color"])
	else:
		ui.update_lethal_callout(Vector2.ZERO, false)

	_update_offscreen_threats(delta)

func _update_offscreen_threats(delta: float) -> void:
	if ui == null:
		return
	if camera == null or match_ctrl == null or match_ctrl.player_actor == null or not match_ctrl.player_actor.is_alive() or match_ctrl.phase != CombatTypes.MatchPhase.ACTIVE or match_ctrl.proj_sys == null:
		ui.update_offscreen_threats([], delta)
		return
	var vp_rect: Rect2 = get_viewport().get_visible_rect()
	var vp_sz: Vector2 = vp_rect.size
	if vp_sz.x < 100.0 or vp_sz.y < 100.0:
		ui.update_offscreen_threats([], delta)
		return
	var p_actor: NinjaController = match_ctrl.player_actor
	var p_party: int = match_ctrl.get_player_party_id()
	var vsys: VisionSystem = match_ctrl.vision_sys
	var center: Vector2 = vp_sz * 0.5
	var margin: float = 34.0
	var out: Array[Dictionary] = []
	var p_id: int = p_actor.actor_id
	for pr: ProjectileSystem.ProjectileData in match_ctrl.proj_sys.projectiles:
		if not pr.alive or pr.current_owner_id == p_id:
			continue
		if not match_ctrl.friendly_fire_enabled and match_ctrl.is_same_party_id(pr.current_owner_id, p_id):
			continue
		var to_p: Vector2 = p_actor.pos - pr.pos
		var dist: float = to_p.length()
		if dist < 1.2 or dist > 30.0:
			continue
		var dir_to_p: Vector2 = to_p / dist
		if pr.dir.dot(dir_to_p) < 0.25:
			continue
		# Strictly respect Fog of War: never reveal invisible fog-hidden projectiles!
		if vsys != null and vsys.enabled:
			if not vsys.can_party_see_point(p_party, pr.pos, match_ctrl.actors, match_ctrl.arena, match_ctrl.proj_sys, match_ctrl.is_ffa_mode):
				continue
		var wpos := Vector3(pr.pos.x, pr.pos_y + 0.9, pr.pos.y)
		var is_behind: bool = camera.is_position_behind(wpos)
		var sp: Vector2 = camera.unproject_position(wpos)
		if is_behind:
			sp = center - (sp - center)
		var in_screen: bool = (not is_behind) and sp.x >= 14.0 and sp.x <= vp_sz.x - 14.0 and sp.y >= 14.0 and sp.y <= vp_sz.y - 14.0
		if in_screen:
			continue
		var v: Vector2 = sp - center
		if v.length_squared() < 1.0:
			v = Vector2(1.0, 0.0)
		var half_w: float = maxf(20.0, center.x - margin)
		var half_h: float = maxf(20.0, center.y - margin)
		var sx: float = absf(v.x) / half_w if absf(v.x) > 0.001 else 0.0
		var sy: float = absf(v.y) / half_h if absf(v.y) > 0.001 else 0.0
		var s_max: float = maxf(maxf(sx, sy), 1.0)
		var edge_pt: Vector2 = center + v / s_max
		var urg: float = clampf(1.0 - (dist / 26.0), 0.15, 1.0)
		out.append({
			"pos": edge_pt,
			"angle": atan2(v.y, v.x),
			"unblockable": pr.unblockable,
			"urgency": urg,
			"dist": dist,
		})
	if out.size() > 6:
		out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
		out.resize(6)
	ui.update_offscreen_threats(out, delta)

func _compute_tactical_camera_goal() -> Dictionary:
	var mdef: MapDefinition = match_ctrl.map_def
	var hs: Vector2 = mdef.get_effective_half_size()
	var c_size: float = clampf(mdef.combat_camera_size, 14.5, minf(18.5, _cam_base_size))
	var focus_actor: NinjaController = null
	var is_local_alive: bool = (match_ctrl.player_actor != null and match_ctrl.player_actor.is_alive())
	if is_local_alive:
		focus_actor = match_ctrl.player_actor
	elif match_ctrl.is_multi_actor_match():
		# Follow alive teammate (or alive fighter in FFA), supporting manual cycling via LMB/RB!
		var candidates: Array[NinjaController] = []
		if not match_ctrl.is_ffa_mode:
			var my_tid: int = match_ctrl.get_player_party_id()
			for a: NinjaController in match_ctrl.actors:
				if a != null and a.is_alive() and match_ctrl.get_actor_party_id(a) == my_tid:
					candidates.append(a)
		else:
			for a: NinjaController in match_ctrl.actors:
				if a != null and a.is_alive():
					candidates.append(a)
		if not candidates.is_empty():
			focus_actor = candidates[posmod(_spectator_target_index, candidates.size())]
	if focus_actor == null:
		# Entire team eliminated -> wide spectator overview!
		return {"pos": _cam_base_pos, "size": _cam_base_size}

	var fpos: Vector2 = focus_actor.pos
	if focus_actor.actor_id == 1 and player_visual != null:
		fpos = Vector2(player_visual.position.x, player_visual.position.z)
	elif _match_visuals.has(focus_actor.actor_id):
		var mv_f: NinjaVisual = _match_visuals[focus_actor.actor_id]
		if is_instance_valid(mv_f):
			fpos = Vector2(mv_f.position.x, mv_f.position.z)

	# Gentle look-ahead toward mouse aim cursor while alive (disabled in RPG Exploration stance for calm camera)
	var allow_look_ahead: bool = not _in_adventure or (adventure_dir != null and adventure_dir.is_combat_stance())
	if is_local_alive and match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE and allow_look_ahead:
		var to_cur: Vector2 = player_input.last_ground_cursor - fpos
		var look_len: float = minf(to_cur.length() * 0.16, 2.5)
		if to_cur.length_squared() > 0.04:
			fpos += to_cur.normalized() * look_len

	# Soft arena boundary clamping so large maps scroll freely without showing excessive void
	var max_pan_x: float = maxf(0.0, hs.x - c_size * 0.44)
	var max_pan_z: float = maxf(0.0, hs.y - c_size * 0.34)
	fpos.x = clampf(fpos.x, -max_pan_x, max_pan_x)
	fpos.y = clampf(fpos.y, -max_pan_z, max_pan_z)
	return {"pos": _cam_base_pos + Vector3(fpos.x, 0.0, fpos.y), "size": c_size}

func _collect_active_visuals_map() -> Dictionary:
	var m: Dictionary = {}
	if player_visual != null:
		m[1] = player_visual
	if ai_visual != null and ai_visual.visible:
		m[2] = ai_visual
	for aid_k in _match_visuals.keys():
		m[aid_k] = _match_visuals[aid_k]
	return m

func toggle_kill_replay() -> void:
	var vmap: Dictionary = _collect_active_visuals_map()
	if kill_replay.is_playing:
		kill_replay.stop_playback(vmap)
		if presentation != null:
			presentation.render_replay_projectiles([])
		if ui != null:
			ui.set_replay_banner_visible(false)
		return
	if not kill_replay.has_replay():
		return
	if kill_replay.start_playback(vmap, 0.55):
		if ui != null:
			ui.set_replay_banner_visible(true, 0.0)

func _on_round_started(p_round_id: int) -> void:
	if kill_replay.is_playing:
		kill_replay.stop_playback(_collect_active_visuals_map())
		if ui != null:
			ui.set_replay_banner_visible(false)
	kill_replay.clear()
	presentation.clear_round_fx()
	_spectator_fast_forward = false
	_spectator_target_index = 0
	if arena_node != null:
		arena_node.reset_shoji_doors()
		arena_node.update_wind_visuals(match_ctrl.arena.get_wind_state(0))
	var p_wcount: int = match_ctrl.player_actor.weapon_slots.size() if match_ctrl.player_actor != null else 0
	player_input.reset_for_round(true, p_wcount)
	if _is_first_person_arena_mode() and match_ctrl.player_actor != null:
		player_input.first_person_mode = true
		player_input.set_fp_look_dir_2d(match_ctrl.player_actor.facing_dir)
		if player_visual != null:
			player_visual.position = Vector3(match_ctrl.player_actor.pos.x, match_ctrl.player_actor.pos_y, match_ctrl.player_actor.pos.y)
			player_visual.set_first_person_hidden(true)
		_apply_first_person_camera(0.0)
	else:
		player_input.first_person_mode = false
		if player_visual != null:
			player_visual.set_first_person_hidden(false)
		_ensure_ortho_camera()
		if camera != null and _in_match and match_ctrl.map_def != null and (match_ctrl.fog_of_war_enabled or match_ctrl.map_def.half_extent >= 15.0):
			var snap_cam: Dictionary = _compute_tactical_camera_goal()
			camera.position = snap_cam["pos"]
			camera.size = float(snap_cam["size"])
	player_input.clear_queued()
	if _in_quest:
		quest_dir.on_round_started_in_boss_duel(p_round_id)
	elif match_ctrl.is_multi_actor_match():
		for aid_k: int in _match_ai_ctrls.keys():
			var aic_r: AIController = _match_ai_ctrls[aid_k]
			aic_r.reset_for_round(match_ctrl.sim_tick, match_ctrl.match_seed + p_round_id * 131 + aid_k * 37)
	else:
		ai_ctrl.reset_for_round(match_ctrl.sim_tick, match_ctrl.match_seed + p_round_id * 131)
	ui.hide_round_result()
	presentation.play_sfx(&"round_start", -1.0, 100)

func _on_round_ended(summary: Dictionary) -> void:
	var reason: StringName = summary.get("reason", &"")
	var levs_r: Array = summary.get("lethal_events", [])
	if not levs_r.is_empty():
		var ev_last: CombatEvent = levs_r[levs_r.size() - 1]
		kill_replay.set_focus_point(ev_last.contact_point)
	if _in_match and AppSettings.kill_slowmo_enabled and (reason == &"kill" or reason == &"double_kill"):
		if not levs_r.is_empty():
			var ev0: CombatEvent = levs_r[0]
			var is_match_deciding: bool = (
				int(summary.get("player_score", 0)) >= match_ctrl.tuning.rounds_to_win
				or int(summary.get("ai_score", 0)) >= match_ctrl.tuning.rounds_to_win
			)
			presentation.trigger_final_kill_slowmo(ev0.contact_point, 0.44 if is_match_deciding else 0.30)
	ui.show_round_result(summary)
	presentation.play_sfx(&"round_end", -1.0, 100)

func _on_match_ended(summary: Dictionary) -> void:
	if kill_replay.is_playing:
		kill_replay.stop_playback(_collect_active_visuals_map())
		if ui != null:
			ui.set_replay_banner_visible(false)
	if _in_quest:
		ui.hide_round_result()
		quest_dir.on_boss_match_ended(summary)
		return
	# Record official free-battle match into local CareerStats & check 10 Sumi-e Achievements!
	if _in_match and not _in_training and match_ctrl != null:
		var p_party: int = int(summary.get("player_party_id", match_ctrl.get_player_party_id()))
		var win_party: int = int(summary.get("winner_party_id", summary.get("winner_id", 0)))
		var p_won: bool = (win_party > 0 and win_party == p_party)
		var team_sc: Dictionary = summary.get("team_scores", match_ctrl.team_scores)
		var p_rw: int = int(team_sc.get(p_party, summary.get("player_score", 0)))
		var tot_r: int = int(summary.get("rounds_played", match_ctrl.round_id))
		var all_st: Dictionary = summary.get("stats", match_ctrl.stats)
		var p_st: Dictionary = all_st.get(1, {})
		var p_kills: int = int(p_st.get("kills", 0))
		var p_deaths: int = int(p_st.get("deaths", 0))
		var p_parries: int = int(p_st.get("parries", 0))
		var p_blocks: int = int(p_st.get("blocks", 0))
		var p_streak: int = int(p_st.get("best_streak", 0))
		if presentation != null and presentation.voice_director != null:
			p_streak = maxi(p_streak, int(presentation.voice_director.get_actor_streak(1)))
		var p_wk: Dictionary = p_st.get("kill_weapon_ids", {})
		var cur_mid: StringName = match_ctrl.map_def.map_id if match_ctrl.map_def != null else AppSettings.selected_map_id
		var p_wid: StringName = match_ctrl.player_actor.ranged_weapon.weapon_id if (match_ctrl.player_actor != null and match_ctrl.player_actor.ranged_weapon != null) else &"straight"
		var new_achs: Array[Dictionary] = CareerStats.record_match_result(
			p_won, p_rw, tot_r, p_kills, p_deaths, p_parries, p_blocks, p_streak,
			p_wk, cur_mid, p_wid, match_ctrl.fog_of_war_enabled, true
		)
		if not new_achs.is_empty():
			summary["new_achievements"] = new_achs
			var first_a: Dictionary = new_achs[0]
			ui.show_item_announcement("成就达成 · 「%s」 %s" % [String(first_a["title"]), String(first_a["desc"])], UISumieArt.GOLD_BRIGHT)
	ui.show_match_result(summary)
	presentation.play_sfx(&"round_end", 0.0, 100)

func _on_combat_event(ev: CombatEvent) -> void:
	presentation.on_combat_event(ev)
	if ev.outcome == CombatTypes.HitOutcome.PARRIED or ev.outcome == CombatTypes.HitOutcome.BLOCKED:
		var is_p: bool = (ev.outcome == CombatTypes.HitOutcome.PARRIED)
		if ev.target_id == 1 and player_visual != null:
			player_visual.trigger_guard_impact(is_p)
		elif _match_visuals.has(ev.target_id):
			var mv_g: NinjaVisual = _match_visuals[ev.target_id]
			if is_instance_valid(mv_g):
				mv_g.trigger_guard_impact(is_p)
		elif ev.target_id == 2 and ai_visual != null and ai_visual.visible:
			ai_visual.trigger_guard_impact(is_p)
		elif _quest_visuals.has(ev.target_id):
			var qv_g: NinjaVisual = _quest_visuals[ev.target_id]
			if is_instance_valid(qv_g):
				qv_g.trigger_guard_impact(is_p)
	elif ev.outcome == CombatTypes.HitOutcome.LETHAL and _in_match and match_ctrl.is_multi_actor_match():
		var killer_a: NinjaController = match_ctrl.get_actor_by_id(ev.source_id)
		var victim_a: NinjaController = match_ctrl.get_actor_by_id(ev.target_id)
		var k_tid: int = killer_a.team_id if killer_a != null else 0
		var v_tid: int = victim_a.team_id if victim_a != null else 0
		var k_col: Color = FactionPalette.get_team_color(k_tid, ev.source_id)
		var v_col: Color = FactionPalette.get_team_color(v_tid, ev.target_id)
		var k_tag: String = ("#%d " % ev.source_id) if match_ctrl.is_ffa_mode else (FactionPalette.get_faction_badge_with_crest(k_tid) + " ")
		var v_tag: String = ("#%d " % ev.target_id) if match_ctrl.is_ffa_mode else (FactionPalette.get_faction_badge_with_crest(v_tid) + " ")
		ui.push_kill_feed(
			k_tag + match_ctrl.get_actor_display_name(ev.source_id),
			k_col,
			CombatTypes.weapon_display_name(ev.weapon_id),
			v_tag + match_ctrl.get_actor_display_name(ev.target_id),
			v_col,
			ev.source_id == ev.target_id
		)
	if _in_quest:
		quest_dir.on_combat_event(ev)

func _on_feedback_event(fb: Dictionary) -> void:
	presentation.on_feedback_event(fb)
	if _in_quest:
		quest_dir.on_feedback_event(fb)
	var ft: StringName = fb.get("type", &"")
	if ft == &"item_telegraph":
		var iid: StringName = fb.get("item_id", &"")
		var meta: Dictionary = match_ctrl.item_config.get_item_meta(iid)
		var loc: String = String(fb.get("anchor_label", "中央祭坛"))
		ui.show_item_announcement("【残月降符】%s · %s（3秒后凝成）" % [loc, String(meta["name"])], meta.get("color", GameUI.GOLD))
	elif ft == &"item_picked":
		var iid2: StringName = fb.get("item_id", &"")
		var meta2: Dictionary = match_ctrl.item_config.get_item_meta(iid2)
		var who: String = match_ctrl.get_actor_display_name(int(fb.get("actor_id", 1)))
		ui.show_item_announcement("%s 拾取【%s】· %s" % [who, String(meta2["name"]), String(meta2["desc"])], meta2.get("color", GameUI.GOLD))
	elif ft == &"weapon_switched":
		var sw_aid: int = int(fb.get("actor_id", 0))
		var sw_wid: StringName = fb.get("weapon_id", &"straight")
		var vis_sw: NinjaVisual = null
		if sw_aid == 1:
			vis_sw = player_visual
		elif _match_visuals.has(sw_aid):
			vis_sw = _match_visuals[sw_aid] as NinjaVisual
		elif sw_aid == 2:
			vis_sw = ai_visual
		if vis_sw != null and is_instance_valid(vis_sw):
			vis_sw.set_equipped_weapon(sw_wid)
		if sw_aid == 1:
			if presentation != null and _in_training:
				presentation.pickup_beacon_weapon_id = sw_wid
			if ui != null and match_ctrl != null and match_ctrl.player_actor != null:
				var sw_def: WeaponDefinition = WeaponDefinition.create_default(sw_wid)
				var sw_short: String = sw_def.display_name.substr(0, 2) if sw_def != null else CombatTypes.weapon_display_name(sw_wid)
				var sw_col: Color = sw_def.accent_color.lightened(0.22) if sw_def != null else UISumieArt.GOLD_BRIGHT
				ui.trigger_crosshair_switch_toast("%s · %d" % [sw_short, match_ctrl.player_actor.ammo], sw_col)
	elif ft == &"weapon_param_changed":
		if int(fb.get("actor_id", 0)) == 1 and ui != null:
			var wp_wid: StringName = fb.get("weapon_id", &"straight")
			var wp_lbl: String = String(fb.get("label", ""))
			var wp_def: WeaponDefinition = WeaponDefinition.create_default(wp_wid)
			var wp_col: Color = wp_def.accent_color.lightened(0.20) if wp_def != null else UISumieArt.GOLD_BRIGHT
			if not wp_lbl.is_empty():
				ui.trigger_crosshair_switch_toast(wp_lbl, wp_col)
			if presentation != null:
				presentation.play_sfx_pitched(&"ui_click", -8.0, 1.18, 25)
	elif int(fb.get("actor_id", 0)) == 1:
		if ft == &"low_stamina":
			ui.show_transient_alert("体力不足", GameUI.VERMILION)
		elif ft == &"no_ammo":
			var has_other_a: bool = bool(fb.get("has_other_ammo", false))
			var sc_n: int = int(fb.get("slot_count", 1))
			if has_other_a and sc_n > 1:
				ui.show_transient_alert("当前忍具已空 · 1–%d 或滚轮切镖" % sc_n, GameUI.GOLD)
			else:
				ui.show_transient_alert("忍具已空 · 拾取地面飞镖", GameUI.GOLD)
		elif ft == &"gear_locked":
			var locked_gid: StringName = fb.get("gear", &"")
			if presentation != null:
				presentation.play_sfx(&"wall_hit", -7.5, 45)
			ui.trigger_skill_slot_locked_shake(locked_gid)
			if locked_gid == LoadoutGear.GEAR_DASH:
				ui.show_transient_alert("未配影步履 · 无法突进", GameUI.MIST_GRAY)
			elif locked_gid == LoadoutGear.GEAR_CHARGE:
				ui.show_transient_alert("未配蓄势印 · 无法聚力", GameUI.MIST_GRAY)

func _on_settings_audio_preview(bus_tag: StringName) -> void:
	if presentation == null:
		return
	match bus_tag:
		&"voice":
			if presentation.voice_director != null:
				presentation.voice_director.play_select_voice(AppSettings.player_skin_id)
		&"announcer":
			if presentation.voice_director != null:
				presentation.voice_director.play_announcer_preview()
		&"ambience":
			presentation.play_sfx(&"round_start", -6.0, 120)
		_:
			presentation.play_sfx(&"ui_click", -3.0, 30)

# ==============================================================================
# STANDALONE VISUAL MAP EDITOR INTEGRATION ("造境 · 地图工坊")
# ==============================================================================

func _enter_map_editor() -> void:
	if _in_map_editor:
		return
	_in_map_editor = true
	_in_match = false
	_in_training = false
	_in_quest = false
	_in_quest_hub = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_unload_menu_diorama()
	if arena_node != null:
		arena_node.visible = false
	if player_visual != null:
		player_visual.visible = false
	if ai_visual != null:
		ai_visual.visible = false
	if ui != null:
		ui.visible = false

	_map_editor_node = MAP_EDITOR_SCENE.instantiate() as MapEditorScene
	_map_editor_node.name = "MapEditorScene"
	_map_editor_node.exit_editor_requested.connect(_exit_map_editor, CONNECT_DEFERRED)
	_map_editor_node.playtest_requested.connect(_start_editor_playtest, CONNECT_DEFERRED)
	add_child(_map_editor_node)

func _start_editor_playtest(play_map: MapDefinition) -> void:
	if not _in_map_editor or _map_editor_node == null or play_map == null:
		return
	_in_editor_playtest = true
	# Suspend & hide editor without destroying its unsaved state or Undo/Redo history
	_map_editor_node.visible = false
	_map_editor_node.set_process(false)
	_map_editor_node.set_process_unhandled_input(false)
	if _map_editor_node.ui != null:
		_map_editor_node.ui.visible = false

	play_map.map_id = &"__editor_playtest"
	MapDefinition.register_runtime_map(play_map)
	if arena_node != null:
		arena_node.visible = true
	if player_visual != null:
		player_visual.visible = true
	if ai_visual != null:
		ai_visual.visible = true
	if ui != null:
		ui.visible = true
	if camera != null:
		camera.current = true
	_pending_map_id = &"__editor_playtest"
	apply_selected_map(&"__editor_playtest")
	if play_map.is_adventure_mode():
		_start_adventure_mode(play_map)
	else:
		_start_new_match(
			AppSettings.selected_player_weapon,
			AppSettings.selected_ai_weapon,
			null,
			null,
			not play_map.item_spawn_points.is_empty()
		)

func start_standalone_editor_playtest(play_map: MapDefinition, on_return_cb: Callable) -> void:
	if play_map == null:
		return
	_in_map_editor = true
	_in_editor_playtest = true
	_standalone_playtest_return_cb = on_return_cb
	_unload_menu_diorama()
	play_map.map_id = &"__editor_playtest"
	MapDefinition.register_runtime_map(play_map)
	if arena_node != null:
		arena_node.visible = true
	if player_visual != null:
		player_visual.visible = true
	if ai_visual != null:
		ai_visual.visible = true
	if ui != null:
		ui.visible = true
	if camera != null:
		camera.current = true
	_pending_map_id = &"__editor_playtest"
	apply_selected_map(&"__editor_playtest")
	if play_map.is_adventure_mode():
		_start_adventure_mode(play_map)
	else:
		_start_new_match(
			AppSettings.selected_player_weapon,
			AppSettings.selected_ai_weapon,
			null,
			null,
			not play_map.item_spawn_points.is_empty()
		)

func _start_adventure_mode(mdef: MapDefinition) -> void:
	_clear_match_extra_visuals()
	for qv: NinjaVisual in _quest_visuals.values():
		if is_instance_valid(qv):
			qv.queue_free()
	_quest_visuals.clear()
	_in_match = false
	_in_quest = false
	_in_training = false
	_in_adventure = true
	if ai_visual != null:
		ai_visual.visible = false
	if ui != null:
		ui.show_hud()
	if adventure_hud != null:
		adventure_hud.visible = true
	adventure_dir.start_adventure(mdef, match_ctrl, 4096)
	# Auto-load saved RPG progress for non-playtest adventure maps
	if not _in_editor_playtest and mdef != null and mdef.map_id != &"__editor_playtest":
		if adventure_dir.load_progress():
			if adventure_hud != null:
				adventure_hud.show_banner("✦ 已读取上次冒险存档", Color(0.76, 0.92, 0.68, 1.0))
	if arena_node != null:
		arena_node.apply_time_of_day(adventure_dir.get_world_hour())
	if presentation != null:
		presentation.set_audio_mood(&"shrine")
	_refresh_adventure_npc_overhead_markers()

func _on_adventure_sfx_requested(sfx_id: StringName) -> void:
	if presentation == null:
		return
	match sfx_id:
		&"pickup":
			presentation.play_sfx(&"pickup", -2.0)
		&"quest_accept":
			presentation.play_sfx(&"sfx_chapter_stamp", -3.0)
		&"quest_complete":
			presentation.play_sfx(&"round_start", -1.5)
		&"checkpoint":
			presentation.play_sfx(&"parry", -4.0)
		&"gong":
			presentation.play_sfx(&"parry", -1.0)
		&"gate_open":
			presentation.play_sfx(&"round_end", -3.0)
		&"dialogue":
			presentation.play_sfx(&"sfx_dialogue_tick", -4.0)
		&"respawn":
			presentation.play_sfx(&"dodge", -2.0)
		_:
			presentation.play_sfx(&"ui_click", -4.0)

func _refresh_adventure_npc_overhead_markers() -> void:
	if adventure_dir == null or not adventure_dir.active:
		return
	for nid: StringName in adventure_dir.npc_by_id.keys():
		var ent: Dictionary = adventure_dir.npc_by_id[nid] as Dictionary
		var aid: int = int(ent.get("actor_id", 0))
		if not _quest_visuals.has(aid):
			continue
		var nv: NinjaVisual = _quest_visuals[aid] as NinjaVisual
		if not is_instance_valid(nv):
			continue
		var lbl: Label3D = nv.get_node_or_null("RpgNpcOverhead") as Label3D
		if lbl == null:
			lbl = Label3D.new()
			lbl.name = "RpgNpcOverhead"
			lbl.position = Vector3(0.0, 2.38, 0.0)
			lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lbl.no_depth_test = true
			lbl.font_size = 26
			lbl.outline_size = 6
			lbl.pixel_size = 0.0085
			nv.add_child(lbl)
		var mk: StringName = adventure_dir.get_npc_quest_marker(nid)
		var dname: String = String(ent.get("display_name", String(nid)))
		if mk == &"turn_in":
			lbl.text = "？\n%s" % dname
			lbl.modulate = Color(1.0, 0.90, 0.36, 1.0)
		elif mk == &"available":
			lbl.text = "！\n%s" % dname
			lbl.modulate = Color(0.98, 0.78, 0.28, 1.0)
		else:
			lbl.text = dname
			lbl.modulate = Color(0.76, 0.94, 0.88, 0.92)

func _on_adventure_actor_spawned(spec: Dictionary) -> void:
	var aid: int = int(spec.get("id", 0))
	if aid <= 1:
		return
	var team: int = int(spec.get("team", 2))
	var is_dum: bool = bool(spec.get("dummy", false))
	var nv := NINJA_SCENE.instantiate() as NinjaVisual
	nv.name = "RpgActor_%d" % aid
	add_child(nv)
	if is_dum:
		nv.configure_dummy(aid)
		if presentation != null and presentation.voice_director != null:
			presentation.voice_director.register_actor_skin(aid, NinjaSkinDefinition.SKIN_AKAKIBA_ONI, true)
	else:
		var sid: StringName = StringName(String(spec.get("skin", "komuso_flute")))
		nv.configure_character(aid, team != 1, sid)
		nv.set_team_ring_color(Color(0.30, 0.90, 0.84, 1.0) if team == 1 else Color(0.95, 0.30, 0.24, 1.0))
		nv.set_equipped_weapon(StringName(String(spec.get("weapon", "straight"))))
		if presentation != null and presentation.voice_director != null:
			presentation.voice_director.register_actor_skin(aid, sid, false)
	_quest_visuals[aid] = nv

func _return_to_editor_from_playtest() -> void:
	if not _in_editor_playtest:
		return
	_in_editor_playtest = false
	_set_paused(false)
	if _in_adventure:
		_in_adventure = false
		if adventure_dir != null:
			adventure_dir.stop_adventure()
		if adventure_hud != null:
			adventure_hud.visible = false
		if ui != null:
			ui.force_cursor_visible = false
		for qv: NinjaVisual in _quest_visuals.values():
			if is_instance_valid(qv):
				qv.queue_free()
		_quest_visuals.clear()
	if kill_replay.is_playing:
		kill_replay.stop_playback(_collect_active_visuals_map())
		if ui != null:
			ui.set_replay_banner_visible(false)
	_clear_match_extra_visuals()
	_match_ai_ctrls.clear()
	_spectator_fast_forward = false
	_in_match = false
	player_input.clear_queued()
	if arena_node != null:
		arena_node.clear_arena()
		arena_node.visible = false
	_loaded_arena_map_id = &""
	_has_active_battle_arena = false
	MapDefinition.unregister_runtime_map(&"__editor_playtest")
	if player_visual != null:
		player_visual.visible = false
	if ai_visual != null:
		ai_visual.visible = false
	if ui != null:
		ui.hide_round_result()
		ui.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if _standalone_playtest_return_cb.is_valid():
		var cb: Callable = _standalone_playtest_return_cb
		_standalone_playtest_return_cb = Callable()
		_in_map_editor = false
		cb.call_deferred()
		return

	if _map_editor_node != null and is_instance_valid(_map_editor_node):
		_map_editor_node.visible = true
		_map_editor_node.set_process(true)
		_map_editor_node.set_process_unhandled_input(true)
		if _map_editor_node.ui != null:
			_map_editor_node.ui.visible = true
		if _map_editor_node.camera != null:
			_map_editor_node.camera.current = true
		if _map_editor_node.ui != null:
			_map_editor_node.ui.set_toast("已从试玩返回地图工坊 (保留全部编辑与撤销栈)")

func _exit_map_editor(_saved_map_id: StringName = &"") -> void:
	if not _in_map_editor:
		return
	_in_editor_playtest = false
	_in_map_editor = false
	MapDefinition.unregister_runtime_map(&"__editor_playtest")
	if _map_editor_node != null and is_instance_valid(_map_editor_node):
		var old_editor: MapEditorScene = _map_editor_node
		_map_editor_node = null
		old_editor.visible = false
		old_editor.set_process(false)
		old_editor.set_process_unhandled_input(false)
		if old_editor.ui != null and is_instance_valid(old_editor.ui):
			old_editor.ui.visible = false
		# Queue deletion while still in tree so SceneTree::delete_queue always frees it
		# even when triggered from a signal chain, then detach immediately so it cannot
		# interfere with MainScene's camera/UI on the current frame.
		old_editor.queue_free()
		if old_editor.get_parent() != null:
			old_editor.get_parent().remove_child(old_editor)
	_map_editor_node = null

	MapDefinition.reload_map_catalog()
	if camera != null:
		camera.current = true
	_ensure_menu_diorama_loaded()
	if player_visual != null:
		player_visual.visible = true
	if ai_visual != null:
		ai_visual.visible = true
	_position_menu_diorama()
	if ui != null:
		ui.visible = true
		ui.show_main_menu()
