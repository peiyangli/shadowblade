class_name GameUI
extends CanvasLayer

## Sumi-e stylized full UI overhaul (Scheme A):
## - Dual-tier CJK typography (Calligraphy/Serif display + crisp Sans body)
## - Procedural Sumi-e Washi/Ink-Curtain/Slash-Banner shaders & lacquered corner brackets
## - Cinematic frameless-curtain Main Menu with Hanko seal
## - Visual Pre-Battle Prep (11 procedural vector weapon icons, 5 themed map cards, vector StatPipMeters)
## - Action Combat HUD (no HP bars! Win Magatama seals, Crescent Moon timer dial, visual shuriken ammo rack,
##   slanted StaminaBladeBar with drain trail & 35-stamina dodge tick & integrated charge bar, Buff chips)
## - Dynamic combat InkCrosshair (charge shrink / overload ring / guard crescent / curve arrow)
## - Full-width Sumi-e Slash Banners for Ready & Round Result, keycap Controls screen, 2-column Match Result.

signal start_weapon_select_requested
signal start_quest_hub_requested
signal start_quest_chapter_requested(chapter_id: StringName)
signal start_training_dojo_requested
signal training_weapon_changed(weapon_id: StringName)
signal training_dummy_mode_changed(mode_id: StringName)
signal training_option_changed(opt_key: StringName, enabled: bool)
signal training_reset_requested
signal start_match_requested(player_weapon: StringName, ai_weapon: StringName, player_build: ActorBuild, ai_build: ActorBuild, items_enabled: bool)
signal start_custom_match_requested(config: MatchModeConfig)
signal prep_roster_changed(config: MatchModeConfig)
signal prep_slot_selected(actor_id: int)
signal prep_slot_uid_selected(slot_uid: int)
signal prep_stage_faction_focused(team_id: int)
signal rematch_requested
signal return_to_menu_requested
signal return_to_lobby_requested(step: int)
signal resume_requested
signal restart_match_requested
signal restart_round_requested
signal training_dummy_weapon_changed(weapon_id: StringName)
signal training_map_changed(map_id: StringName)
signal training_gear_changed(gear_ids: Array)
signal quit_requested
signal quest_retry_step_requested
signal quest_skip_step_requested
signal quest_exit_hub_requested
signal ui_click_sfx
signal skin_changed(actor_id: int, skin_id: StringName)
signal map_changed(map_id: StringName)
signal weapon_preview_changed(actor_id: int, weapon_id: StringName)
signal prep_drawer_changed(drawer_id: StringName)
signal prep_stage_changed(step: int)
signal replay_toggle_requested
signal settings_audio_preview_requested(bus_tag: StringName)

const LOBBY_STEP_MAP: int = 0
const LOBBY_STEP_TEAM: int = 1
const LOBBY_STEP_HERO: int = 2

# Exported palette constants (preserved for external callers like MainScene)
const INK_BG := UISumieArt.INK_DEEP
const INK_PANEL := UISumieArt.INK_PANEL
const PAPER_WHITE := UISumieArt.PAPER_WHITE
const MIST_GRAY := UISumieArt.MIST_GRAY
const VERMILION := UISumieArt.VERMILION
const GOLD := UISumieArt.GOLD
const CYAN := UISumieArt.CYAN

var selected_player_weapon: StringName = &"straight"
var selected_ai_weapon: StringName = &"ricochet"
var selected_player_weapons: Array[StringName] = [&"straight"]
var selected_ai_weapons: Array[StringName] = [&"ricochet", &"curve"]
var selected_player_gear: Array[StringName] = LoadoutGear.DEFAULT_BALANCED_GEAR.duplicate()
var selected_ai_gear: Array[StringName] = [LoadoutGear.GEAR_GUARD, LoadoutGear.GEAR_DASH]
var _weapon_picker_slot_idx: int = 0
var _studio_weapon_slot_btns: Array[Dictionary] = []
var _studio_gear_btns: Dictionary = {} # gear_id -> Button
var _studio_loadout_preset_btns: Dictionary = {} # preset_id -> Button
var selected_player_skin: StringName = NinjaSkinDefinition.SKIN_SHADOW_MOON
var selected_ai_skin: StringName = NinjaSkinDefinition.SKIN_AKAKIBA_ONI
var selected_map_id: StringName = MapDefinition.MAP_CRESCENT_SHRINE

var build_config: BuildConfig = BuildConfig.load_default()
var base_tuning: CombatTuning = null
var selected_budget: int = BuildConfig.BUDGET_STANDARD
var player_build: ActorBuild = ActorBuild.create_empty(BuildConfig.BUDGET_STANDARD)
var ai_build_mode: StringName = BuildConfig.AI_MODE_SYNERGY
var ai_manual_build: ActorBuild = ActorBuild.create_empty(BuildConfig.BUDGET_STANDARD)
var ai_random_preview: ActorBuild = ActorBuild.create_empty(BuildConfig.BUDGET_STANDARD)
var _ai_random_counter: int = 9001
var _active_drawer: StringName = &"" # &"" | &"player_skin" | &"ai_skin" | &"player_weapon" | &"player_build" | &"ai_custom"
var _ai_drawer_tab: int = 0 # 0 = Weapon & Skin, 1 = Build Strategy
var _p_skin_faction_filter: StringName = NinjaSkinDefinition.FACTION_ALL
var _a_skin_faction_filter: StringName = NinjaSkinDefinition.FACTION_ALL
var arena_items_enabled: bool = true

# Multi-actor / N-Faction / Asymmetric / FFA Lobby State
var current_lobby_step: int = LOBBY_STEP_MAP
var _step_map_root: Control
var _step_team_root: Control
var _step_hero_root: Control
var _step_nav_btns: Array[Button] = []

# Step 1 (2D Map Gallery) widgets
var _step_map_cat_filter: StringName = &"all"
var _step_map_cat_btns: Dictionary = {}
var _step_map_list_box: VBoxContainer
var _step_map_left_card: Control
var _step_map_info_card: Control
var _step_map_preview_tex: TextureRect
var _step_map_info_title: Label
var _step_map_info_sub: Label
var _step_map_info_cap: Label
var _step_map_info_tag: Label
var _step_map_info_forms: HFlowContainer
var _step_map_info_file: Label
var _step_map_bottom_lbl: Label

# Step 2 (Geometric Faction Board + Right 3D Studio & Loadout Panel) widgets
var _geo_faction_board: Control
var _right_studio_card: Control
var _studio_viewport: CharacterStudioViewport
var _studio_overlay_lbl: Label
var _studio_name_lbl: Label
var _studio_role_lbl: Label
var _studio_btn_change_char: Button
var _studio_ai_bar: Control
var _studio_ai_diff_btns: Dictionary = {}
var _studio_ai_random_btn: Button
var _studio_mystery_box: Control
var _studio_loadout_box: Control
var _studio_weapon_icon: UISumieWidgets.WeaponGlyphIcon
var _studio_weapon_name_lbl: Label
var _studio_weapon_tag_lbl: Label
var _studio_btn_default_build: Button
var _studio_btn_custom_build: Button
var _studio_build_pts_lbl: Label
var _studio_stat_rows: Dictionary = {} # stat_id -> {meter, val, minus, plus}

# On-demand Picker Modals (20-Char & 11-Weapon)
var _char_picker_modal: Control
var _char_picker_title: Label
var _char_picker_filter: StringName = NinjaSkinDefinition.FACTION_ALL
var _char_picker_filter_btns: Dictionary = {}
var _char_picker_grid: GridContainer
var _weapon_picker_modal: Control
var _weapon_picker_title: Label
var _weapon_picker_grid: GridContainer
var _step_team_next_btn: Button
var _step_team_status_lbl: Label
var _step_team_ai_filter: StringName = NinjaSkinDefinition.FACTION_ALL
var _step_team_ai_filter_btns: Dictionary = {}
var _step_team_ai_random_btn: Button
var _step_team_ai_preset_grid: GridContainer
var _step_team_ai_preset_btns: Dictionary = {}
var _step_team_ai_body: Control
var _step_team_player_hint_box: Control
var _step_team_ai_summary_lbl: Label

# Step 3 (Hero Select + Mystery AI Roster) widgets
var _step_hero_left_card: Control
var _step_hero_right_card: Control
var _step_hero_tab: int = 0 # 0=Characters, 1=Weapons, 2=Build
var _step_hero_tab_btns: Array[Button] = []
var _step_hero_tab_panels: Array[Control] = []
var _step_hero_portrait: UISumieWidgets.CharacterPortraitIcon
var _step_hero_name_lbl: Label
var _step_hero_loadout_lbl: Label
var _step_hero_char_filter: StringName = NinjaSkinDefinition.FACTION_ALL
var _step_hero_char_filter_btns: Dictionary = {}
var _step_hero_char_grid: GridContainer
var _step_hero_char_cards: Dictionary = {}
var _step_hero_char_detail_lbl: Label
var _step_hero_sig_weapon_btn: Button
var _step_hero_weapon_grid: GridContainer
var _step_hero_weapon_cards: Dictionary = {}
var _step_hero_weapon_detail_lbl: Label
var _step_hero_build_pts_lbl: Label
var _step_hero_build_preset_btns: Dictionary = {}
var _step_hero_build_stat_rows: Dictionary = {}
var _step_hero_roster_title: Label
var _step_hero_roster_box: VBoxContainer

# Match Loading Progress Overlay (shown when entering battle from 2-Step Lobby)
var _match_loading_panel: Control
var _ml_bg_tex: TextureRect
var _ml_title_lbl: Label
var _ml_sub_lbl: Label
var _ml_stage_lbl: Label
var _ml_pct_lbl: Label
var _ml_progress_bar: UISumieWidgets.ShurikenProgressBar
var _ml_tip_lbl: Label

var active_match_config: MatchModeConfig = null
var _selected_slot_id: int = 1
var _selected_slot_uid: int = 1 # Authoritative stable seat identifier (survives deletes & reorders!)
var _faction_picker_slot_id: int = -1
var _faction_picker_slot_uid: int = -1
var _focused_stage_faction_id: int = 1
var _target_actor_count: int = 2
var _expanded_factions: Dictionary = {} # team_id -> bool
var _batch_bar_faction_id: int = -1
var _roster_group_nodes: Dictionary = {} # team_id -> Control (for fast scroll jump!)
var _mode_preset_btns: Dictionary = {} # formation_id -> Button
var _top_formations_row: HBoxContainer
var _btn_custom_scale: Button
var _custom_scale_box: Control
var _mode_summary_lbl: Label
var _btn_rules_toggle: Button
var _rules_backdrop: Button
var _rules_popover: Control
var _btn_toggle_tint: Button
var _btn_toggle_ff: Button
var _btn_toggle_fog: Button
var _btn_toggle_minimap: Button
var _hud_minimap: UISumieWidgets.TacticalMinimap
var _hud_stealth_pill: PanelContainer
var _hud_stealth_lbl: Label
var _hud_stealth_vignette: PanelContainer
var _lobby_toast_pill: PanelContainer
var _lobby_toast_lbl: Label
var _lobby_toast_timer: float = 0.0
var _btn_launch_match: Button
var _prep_stage_badges_layer: Control
var _prep_stage_badges: Dictionary = {} # badge_key -> Button
var _map_gallery_row: HBoxContainer
var _map_gallery_scroll: ScrollContainer

# Safe Map-Switch Adaptation Preview Modal (cancel restores original map, roster & loadouts 100%!)
var _map_switch_preview_panel: Control
var _map_switch_title_lbl: Label
var _map_switch_sub_lbl: Label
var _map_switch_list_box: VBoxContainer
var _map_switch_status_lbl: Label
var _map_switch_confirm_btn: Button
var _pending_switch_map_id: StringName = &""
var _pending_switch_leave_uids: Array[int] = []
var _pending_switch_preview: Dictionary = {}

# Left Card: Unified N-Faction Roster Board
var _roster_cap_lbl: Label
var _btn_regime_team: Button
var _btn_regime_ffa: Button
var _btn_target_minus: Button
var _target_count_lbl: Label
var _btn_target_plus: Button
var _btn_fill_target: Button
var _faction_count_row: HBoxContainer
var _btn_fcount_minus: Button
var _faction_count_lbl: Label
var _btn_fcount_plus: Button
var _faction_index_scroll: ScrollContainer
var _faction_balance_row: HFlowContainer
var _btn_rebalance: Button
var _btn_toggle_all_folds: Button
var _btn_smart_add: Button
var _roster_validation_banner: PanelContainer
var _roster_validation_lbl: Label
var _roster_scroll: ScrollContainer
var _roster_groups_box: VBoxContainer
var _last_validation_result: Dictionary = {"ok": true, "reason": ""}

# Right Card: Unified Selected-Combatant Inspector (Player OR any AI slot)
var _insp_bar: ColorRect
var _insp_faction_seal: UISumieWidgets.HankoSeal
var _insp_role_lbl: Label
var _insp_btn_open_w: Button
var _insp_btn_open_b: Button
var _insp_ai_extra_box: PanelContainer
var _insp_ai_diff_btns: Dictionary = {} # diff_id -> Button
var _ai_drawer_title_lbl: Label
var _ai_skin_drawer_title_lbl: Label

# Multi-actor HUD & Kill Feed widgets
var _hud_p_alive_lbl: Label
var _hud_a_alive_lbl: Label
var _hud_multi_strip: PanelContainer
var _hud_multi_strip_row: HBoxContainer
var _hud_multi_strip_sig: String = ""
var _hud_full_scoreboard_open: bool = false
var _hud_full_scoreboard_panel: Control
var _hud_full_scoreboard_list: VBoxContainer
var _hud_full_scoreboard_sig: String = ""
var _hud_kill_feed_box: VBoxContainer
var _kill_feed_entries: Array[Dictionary] = []
var _hud_spectator_pill: PanelContainer
var _hud_spectator_lbl: Label
var _mr_duel_score_row: Control
var _mr_duel_stats_cols: Control
var _mr_multi_scroll: ScrollContainer
var _mr_multi_list: VBoxContainer

# Optional override for screenshot showcase of crosshair
var crosshair_override_pos: Vector2 = Vector2(-1.0, -1.0)
var gamepad_crosshair_pos: Vector2 = Vector2(-1.0, -1.0)
## When true (e.g. RPG Exploration stance or RPG modal UI open), hides combat crosshair & keeps OS cursor visible.
var force_cursor_visible: bool = false
## When true (First-person "孤影盲背" arena mode), captures mouse & centers combat crosshair.
var first_person_cursor_capture: bool = false
## Unified weapon stance reflected from PlayerInputAdapter (true = Katana held, false = Shuriken held)
var player_holding_katana: bool = true
var split_trigger_optimal: bool = false
var using_gamepad_input: bool = false
var _replay_return_to_match_result: bool = false

# Screen containers
var main_menu_panel: Control
var weapon_select_panel: Control
var controls_panel: Control
var settings_panel: Control
var hud_root: Control
var pause_panel: Control
var career_panel: Control
var _career_summary_row: HBoxContainer
var _career_weapons_box: VBoxContainer
var _career_ach_grid: GridContainer
var _keybind_panel: Control
var _keybind_buttons: Dictionary = {} # action: String -> Button
var _keybind_hint_lbl: Label
var _rebinding_action: String = ""
var _replay_banner: Control
var _replay_title_lbl: Label
var _replay_progress_bar: ProgressBar
var _rr_replay_btn: Button
var round_result_panel: Control
var match_result_panel: Control
var debug_label: Label

# Main menu dynamic subtitle (reflects selected map)
var _menu_map_subtitle: Label

# Scheme 1: Open 3D Stage Hub + Slim Side Nameplates + On-Demand Slide Drawers
var _hub_map_title: Label
var _hub_map_desc: Label
var map_btns: Dictionary = {} # StringName -> { "btn": Button, "title": Label, "tag": Label }
var budget_btns: Dictionary = {} # int -> Button
var btn_toggle_items: Button
var btn_toggle_parry_rule: Button
var btn_toggle_melee: Button
var ai_diff_btns: Dictionary = {} # StringName -> Button
var training_panel: Control
var _training_weapon_opt: OptionButton
var _training_dummy_weapon_opt: OptionButton
var _training_map_opt: OptionButton
var _training_body_vb: VBoxContainer
var _training_collapse_btn: Button
var _training_mode_btns: Dictionary = {} # StringName -> Button
var _training_gear_btns: Dictionary = {} # StringName -> Button
var _training_preset_opt: OptionButton
var _training_chk_parry: CheckButton
var _training_chk_ammo: CheckButton
var _training_chk_stam: CheckButton
var _hud_p_gear_lbl: Label
var _hud_a_gear_lbl: Label
var _hud_lethal_callout: PanelContainer
var _hud_lethal_callout_lbl: Label
var _hud_offscreen_threats: UISumieWidgets.OffscreenThreatOverlay
var _settings_crosshair_btns: Dictionary = {} # StringName -> Button
var _rr_skip_hint_lbl: Label
var kill_slowmo_check: CheckButton

var _hub_left_card: Control
var _hub_right_card: Control
var _drawer_backdrop: Button
var _drawer_p_skin: Control
var _drawer_a_skin: Control
var _drawer_p_weapon: Control
var _drawer_p_build: Control
var _drawer_ai_custom: Control

# Character Gallery Drawer widgets (20 characters, 4 factions)
var _p_skin_cards: Dictionary = {} # StringName -> { "btn": Button, "name": Label, "tag": Label, "sub": Label }
var _a_skin_cards: Dictionary = {}
var _p_skin_filter_btns: Dictionary = {} # faction_id -> Button
var _a_skin_filter_btns: Dictionary = {}
var _p_skin_showcase_portrait: UISumieWidgets.CharacterPortraitIcon
var _p_skin_showcase_name: Label
var _p_skin_showcase_desc: Label
var _p_skin_showcase_quest: Label
var _a_skin_showcase_portrait: UISumieWidgets.CharacterPortraitIcon
var _a_skin_showcase_name: Label
var _a_skin_showcase_desc: Label
var _a_skin_showcase_quest: Label

# Left Slim Player Nameplate widgets
var _p_card_title_lbl: Label
var btn_player_skin: Button
var _p_skin_portrait: UISumieWidgets.CharacterPortraitIcon
var _p_skin_swatch: ColorRect
var _p_card_w_icon: UISumieWidgets.WeaponGlyphIcon
var _p_card_w_name: Label
var _p_card_w_tag: Label
var _p_card_w_ammo: Label
var _p_card_b_head: Label
var _p_card_b_sum: Label

# Right Slim Opponent Nameplate widgets
var _a_card_title_lbl: Label
var btn_ai_skin: Button
var _a_skin_portrait: UISumieWidgets.CharacterPortraitIcon
var _a_skin_swatch: ColorRect
var _a_card_w_icon: UISumieWidgets.WeaponGlyphIcon
var _a_card_w_name: Label
var _a_card_w_tag: Label
var _a_card_w_ammo: Label
var _a_card_b_head: Label
var _a_card_b_sum: Label

# Drawer: Player Weapon
var player_w_btns: Dictionary = {} # StringName -> { "btn": Button, "icon": WeaponGlyphIcon, "name": Label, "tag": Label, "ammo": Label }
var _p_showcase_icon: UISumieWidgets.WeaponGlyphIcon
var _p_showcase_name: Label
var player_w_desc: Label
var player_w_charge_desc: Label

# Drawer: Player Build
var build_p_header: Label
var _build_p_rem_lbl: Label
var _build_zero_banner: Control
var build_p_rows: Dictionary = {} # stat_id -> { "minus": Button, "plus": Button, "meter": StatPipMeter, "cnt": Label, "val": Label }

# Drawer: Opponent Customizer (2 sub-tabs: Weapons / Build)
var _ai_tab_btn_w: Button
var _ai_tab_btn_b: Button
var _ai_tab_w_box: Control
var _ai_tab_b_box: Control
var _a_drawer_skin_btn: Button
var _a_drawer_skin_swatch: ColorRect
var ai_w_btns: Dictionary = {}
var ai_w_desc: Label
var ai_w_charge_desc: Label
var ai_mode_btns: Dictionary = {}
var btn_reroll_ai_random: Button
var build_a_rows: Dictionary = {}
var build_a_summary_lbl: Label

# Action HUD widgets
var _hud_top_wrap: Control
var _hud_wing_bar: PanelContainer
var _hud_bot_frame: Control
var _hud_p_name_lbl: Label
var _hud_a_name_lbl: Label
var _hud_p_pips: UISumieWidgets.ScoreMagatamaRow
var _hud_a_pips: UISumieWidgets.ScoreMagatamaRow
var _hud_timer_dial: UISumieWidgets.MoonTimerDial
var _hud_round_sub: Label
var _hud_dock_suppressed: bool = false

# Pause mode-specific controls
var _pause_title_lbl: Label
var _pause_btn_restart: Button
var _pause_btn_restart_round: Button
var _pause_btn_change_loadout: Button
var _keybind_reset_armed: bool = false
var _deadzone_slider: HSlider
var _deadzone_pct_lbl: Label
var _fp_sens_slider: HSlider
var _fp_sens_lbl: Label
var _fp_fov_slider: HSlider
var _fp_fov_lbl: Label
var _pause_btn_q_retry: Button
var _pause_btn_q_skip: Button
var _pause_btn_q_hub: Button
var _hud_event_pill: PanelContainer
var _hud_event_lbl: Label
var _hud_item_pill: PanelContainer
var _hud_item_lbl: Label
var _hud_ready_wrap: Control
var _hud_ready_bg: ColorRect
var _hud_ready_title: Label
var _hud_ready_builds: Label
var _hud_weapon_icon: UISumieWidgets.WeaponGlyphIcon
var _hud_weapon_name: Label
var _hud_ammo_rack: UISumieWidgets.AmmoShurikenRack
var _hud_ammo_num: Label
var _hud_tactical_pill: PanelContainer
var _hud_tactical_lbl: Label
var _hud_stamina_blade: UISumieWidgets.StaminaBladeBar
var _hud_skill_slots: Array[UISumieWidgets.SkillSlotWidget] = []
var _hud_weapon_strip: HBoxContainer
var _hud_katana_slot_card: Dictionary = {}
var _hud_weapon_slot_cards: Array[Dictionary] = []
var _hud_chips_row: HBoxContainer
var _hud_hint_lbl: Label
var _hud_alert_pill: PanelContainer
var _hud_alert_lbl: Label
var _hud_streak_wrap: Control
var _hud_streak_bg: ColorRect
var _hud_streak_cn_lbl: Label
var _hud_streak_en_lbl: Label
var _hud_crosshair: UISumieWidgets.InkCrosshair

# Round / Match result widgets
var _rr_bg: ColorRect
var _rr_seal: UISumieWidgets.HankoSeal
var _rr_title_lbl: Label
var _rr_cause_lbl: Label
var _rr_tip_lbl: Label
var _mr_seal: UISumieWidgets.HankoSeal
var _mr_title_lbl: Label
var _mr_p_name_lbl: Label
var _mr_a_name_lbl: Label
var _mr_p_card_hdr: Label
var _mr_a_card_hdr: Label
var _mr_p_score_lbl: Label
var _mr_a_score_lbl: Label
var _mr_rounds_lbl: Label
var _mr_p_stats_lbl: Label
var _mr_a_stats_lbl: Label
var _mr_ach_box: Control
var _mr_ach_lbl: Label
var _mr_ach_bar: ProgressBar

# Settings widgets
var master_slider: HSlider
var sfx_slider: HSlider
var amb_slider: HSlider
var voice_slider: HSlider
var announcer_slider: HSlider
var _master_pct_lbl: Label
var _sfx_pct_lbl: Label
var _amb_pct_lbl: Label
var _voice_pct_lbl: Label
var _announcer_pct_lbl: Label
var shake_check: CheckButton
var rumble_check: CheckButton
var wheel_switch_check: CheckButton
var auto_switch_empty_check: CheckButton
var fullscreen_check: CheckButton
var free_unlock_check: CheckButton
var res_option: OptionButton
var _menu_quest_btn_sub: Label
var _p_preview_skin: StringName = &""
var _a_preview_skin: StringName = &""
var _p_preview_weapon: StringName = &""
var _a_preview_weapon: StringName = &""
var _p_weapon_drawer_title: Label
var _p_weapon_unlock_lbl: Label
var _a_weapon_unlock_lbl: Label
var _settings_return_target: Control = null
var _controls_return_target: Control = null

var _alert_timer: float = 0.0
var _item_banner_timer: float = 0.0
var _streak_banner_timer: float = 0.0
var _cursor_hidden: bool = false
var _cursor_mode_applied: int = -1
var _last_chips_key: String = ""
var _last_hud_delta: float = 1.0 / 60.0
var _last_ready_visible: bool = false

# Modular UI sub-controllers (keep GameUI facade thin & maintainable)
var _hud_mod: UIHudModule
var _overlays_mod: UIOverlaysModule
var _drawers_mod: UIPrepDrawersModule
var _lobby_mod: UIPrepLobbyModule

func _ready() -> void:
	_hud_mod = UIHudModule.new(self)
	_overlays_mod = UIOverlaysModule.new(self)
	_drawers_mod = UIPrepDrawersModule.new(self)
	_lobby_mod = UIPrepLobbyModule.new(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	build_config = BuildConfig.load_default()
	if ResourceLoader.exists("res://data/combat/default_combat_tuning.tres"):
		base_tuning = load("res://data/combat/default_combat_tuning.tres")
	else:
		base_tuning = CombatTuning.new()
	_restore_saved_builds()
	UISumieArt.ensure_fonts_loaded()
	_build_all_screens()
	show_main_menu()

func _exit_tree() -> void:
	_hud_skill_slots.clear()
	_hud_weapon_slot_cards.clear()
	_studio_weapon_slot_btns.clear()
	_studio_gear_btns.clear()
	_studio_loadout_preset_btns.clear()
	if _hud_mod != null: _hud_mod.ui = null; _hud_mod = null
	if _overlays_mod != null: _overlays_mod.ui = null; _overlays_mod = null
	if _drawers_mod != null: _drawers_mod.ui = null; _drawers_mod = null
	if _lobby_mod != null: _lobby_mod.ui = null; _lobby_mod = null
	_set_combat_cursor_hidden(false)

func _restore_saved_builds() -> void:
	selected_budget = AppSettings.build_budget if AppSettings.build_budget in [0, 10, 18] else BuildConfig.BUDGET_STANDARD
	arena_items_enabled = AppSettings.arena_items_enabled
	selected_player_skin = AppSettings.player_skin_id
	selected_ai_skin = AppSettings.ai_skin_id
	selected_map_id = AppSettings.selected_map_id
	var p_san: Dictionary = LoadoutGear.sanitize_combined(AppSettings.selected_player_gear, AppSettings.selected_player_weapons, AppSettings.selected_player_weapon, false)
	selected_player_gear = p_san["gear"]
	selected_player_weapons = p_san["weapons"]
	selected_player_weapon = selected_player_weapons[0]
	var a_san: Dictionary = LoadoutGear.sanitize_combined(AppSettings.selected_ai_gear, AppSettings.selected_ai_weapons, AppSettings.selected_ai_weapon, false)
	selected_ai_gear = a_san["gear"]
	selected_ai_weapons = a_san["weapons"]
	selected_ai_weapon = selected_ai_weapons[0]
	ai_build_mode = AppSettings.ai_build_mode
	if not (ai_build_mode in [BuildConfig.AI_MODE_SYNERGY, BuildConfig.AI_MODE_RANDOM, BuildConfig.AI_MODE_MIRROR, BuildConfig.AI_MODE_MANUAL]):
		ai_build_mode = BuildConfig.AI_MODE_SYNERGY
	if AppSettings.player_build_points.is_empty():
		player_build = ActorBuild.create_preset(&"balanced", selected_budget, build_config)
	else:
		player_build = ActorBuild.create_from_dict(AppSettings.player_build_points, selected_budget, build_config)
	if AppSettings.ai_manual_build_points.is_empty():
		ai_manual_build = ActorBuild.create_for_ai_weapon(selected_ai_weapon, selected_budget, build_config)
	else:
		ai_manual_build = ActorBuild.create_from_dict(AppSettings.ai_manual_build_points, selected_budget, build_config)
	_reroll_ai_random_preview()
	_rebuild_match_config_from_preset(AppSettings.match_mode_preset)

func get_active_match_config() -> MatchModeConfig:
	if active_match_config == null:
		_rebuild_match_config_from_preset(AppSettings.match_mode_preset)
	_sync_primary_slots_into_config()
	return active_match_config

func select_mode_preset(preset_id: StringName) -> void:
	AppSettings.match_mode_preset = preset_id
	AppSettings.save_settings()
	_faction_picker_slot_id = -1
	_faction_picker_slot_uid = -1
	_batch_bar_faction_id = -1
	_rebuild_match_config_from_preset(preset_id)
	_selected_slot_uid = 1
	_selected_slot_id = 1
	_focused_stage_faction_id = active_match_config.get_player_team_id() if active_match_config != null else 1
	_target_actor_count = active_match_config.slots.size() if active_match_config != null else 2
	_reset_default_faction_folds()
	_refresh_mode_and_roster_ui()
	prep_roster_changed.emit(get_active_match_config())
	prep_slot_selected.emit(_selected_slot_id)
	prep_slot_uid_selected.emit(_selected_slot_uid)

func apply_recommended_formation(formation: Dictionary) -> void:
	var mdef := MapDefinition.load_map(selected_map_id)
	var fid: StringName = formation.get("id", &"custom")
	if fid in MatchModeConfig.ALL_PRESET_IDS:
		AppSettings.match_mode_preset = fid
		AppSettings.save_settings()
	_faction_picker_slot_id = -1
	_faction_picker_slot_uid = -1
	_batch_bar_faction_id = -1
	_ai_random_counter += 17
	active_match_config = MatchModeConfig.create_from_formation(
		formation,
		mdef,
		selected_player_skin,
		selected_player_weapon,
		player_build,
		selected_ai_skin,
		selected_ai_weapon,
		get_effective_ai_build(),
		AppSettings.ai_difficulty_id,
		selected_budget,
		build_config,
		AppSettings.friendly_fire_enabled,
		AppSettings.faction_tint_mode,
		arena_items_enabled,
		AppSettings.get_parry_rule_ticks(),
		AppSettings.melee_enabled,
		_ai_random_counter
	)
	_selected_slot_uid = 1
	_selected_slot_id = 1
	_focused_stage_faction_id = active_match_config.get_player_team_id()
	_target_actor_count = active_match_config.slots.size()
	_reset_default_faction_folds()
	_refresh_mode_and_roster_ui()
	prep_roster_changed.emit(get_active_match_config())
	prep_slot_selected.emit(_selected_slot_id)
	prep_slot_uid_selected.emit(_selected_slot_uid)

func _reset_default_faction_folds() -> void:
	_expanded_factions.clear()
	if active_match_config == null:
		return
	var is_compact_roster: bool = (active_match_config.slots.size() <= 6 and active_match_config.faction_count <= 4)
	var p_tid: int = active_match_config.get_player_team_id()
	var sel_sl := active_match_config.get_slot_by_uid(_selected_slot_uid)
	var sel_tid: int = sel_sl.team_id if sel_sl != null else p_tid
	for tid in range(1, active_match_config.faction_count + 1):
		_expanded_factions[tid] = is_compact_roster or tid == p_tid or tid == sel_tid

func _rebuild_match_config_from_preset(preset_id: StringName) -> void:
	_ai_random_counter += 13
	active_match_config = MatchModeConfig.create_preset(
		preset_id,
		selected_player_skin,
		selected_player_weapon,
		player_build,
		selected_ai_skin,
		selected_ai_weapon,
		get_effective_ai_build(),
		AppSettings.ai_difficulty_id,
		selected_budget,
		build_config,
		AppSettings.friendly_fire_enabled,
		AppSettings.faction_tint_mode,
		arena_items_enabled,
		AppSettings.get_parry_rule_ticks(),
		AppSettings.melee_enabled,
		_ai_random_counter
	)
	var mdef := MapDefinition.load_map(selected_map_id)
	active_match_config.enforce_map_limits(mdef.max_actors, mdef.max_factions)
	active_match_config.fog_of_war_enabled = AppSettings.fog_of_war_enabled
	active_match_config.fog_of_war_mode = AppSettings.fog_of_war_mode
	_target_actor_count = active_match_config.slots.size()

func _sync_primary_slots_into_config() -> void:
	if active_match_config == null or active_match_config.slots.is_empty():
		return
	var mdef := MapDefinition.load_map(selected_map_id)
	active_match_config.max_actors_limit = mdef.max_actors
	active_match_config.max_factions_limit = mdef.max_factions
	active_match_config.friendly_fire = AppSettings.friendly_fire_enabled
	active_match_config.fog_of_war_enabled = AppSettings.fog_of_war_enabled
	active_match_config.fog_of_war_mode = AppSettings.fog_of_war_mode
	active_match_config.tint_mode = AppSettings.faction_tint_mode
	active_match_config.items_enabled = arena_items_enabled
	active_match_config.parry_ticks_override = AppSettings.get_parry_rule_ticks()
	active_match_config.melee_enabled = AppSettings.melee_enabled
	var p_b: ActorBuild = player_build.duplicate_build()
	p_b.set_budget_and_clamp(selected_budget, build_config)
	for s: MatchModeConfig.ActorSlot in active_match_config.slots:
		if s.slot_uid == 1 or s.actor_id == 1:
			s.skin_id = selected_player_skin
			s.set_combined_loadout(selected_player_gear, selected_player_weapons, false)
			s.katana_bar_index = AppSettings.get_clamped_katana_bar_index(selected_player_weapons.size())
			s.build = p_b
		elif s.is_ai:
			if s.build == null:
				s.build = ActorBuild.create_for_ai_weapon(s.weapon_id, selected_budget, build_config) if selected_budget > 0 else ActorBuild.create_empty(0)
			elif s.build.budget != selected_budget:
				if selected_budget <= 0:
					s.build = ActorBuild.create_empty(0)
				elif s.build.get_total_spent() == 0:
					s.build = ActorBuild.create_for_ai_weapon(s.weapon_id, selected_budget, build_config)
				else:
					s.build.set_budget_and_clamp(selected_budget, build_config)

func _get_selected_slot() -> MatchModeConfig.ActorSlot:
	var cfg: MatchModeConfig = get_active_match_config()
	if cfg == null or cfg.slots.is_empty():
		return null
	var sl: MatchModeConfig.ActorSlot = cfg.get_slot_by_uid(_selected_slot_uid)
	if sl == null:
		_selected_slot_uid = 1
		sl = cfg.get_slot_by_uid(1)
	if sl == null:
		sl = cfg.slots[0]
		_selected_slot_uid = sl.slot_uid
	_selected_slot_id = sl.actor_id
	return sl

func _get_active_ai_edit_slot() -> MatchModeConfig.ActorSlot:
	var cfg: MatchModeConfig = get_active_match_config()
	if cfg == null:
		return null
	var sl: MatchModeConfig.ActorSlot = cfg.get_slot_by_uid(_selected_slot_uid)
	if sl != null and sl.is_ai:
		return sl
	for s: MatchModeConfig.ActorSlot in cfg.slots:
		if s.is_ai:
			return s
	return null

func get_selected_slot_uid() -> int:
	var sl := _get_selected_slot()
	return sl.slot_uid if sl != null else 1

func get_focused_stage_faction_id() -> int:
	return _focused_stage_faction_id

func focus_stage_faction(team_id: int, select_lead: bool = true) -> void:
	var cfg: MatchModeConfig = get_active_match_config()
	if cfg == null or cfg.is_ffa:
		return
	var clamped_t: int = clampi(team_id, 1, cfg.faction_count)
	_focused_stage_faction_id = clamped_t
	_expanded_factions[clamped_t] = true
	if select_lead:
		var t_slots: Array[MatchModeConfig.ActorSlot] = cfg.get_slots_in_team(clamped_t)
		if not t_slots.is_empty():
			var cur_sl := cfg.get_slot_by_uid(_selected_slot_uid)
			if cur_sl == null or cur_sl.team_id != clamped_t:
				select_prep_slot_by_uid(t_slots[0].slot_uid, true)
				_scroll_roster_to_faction(clamped_t)
				prep_stage_faction_focused.emit(clamped_t)
				return
	_refresh_mode_and_roster_ui()
	_scroll_roster_to_faction(clamped_t)
	prep_stage_faction_focused.emit(clamped_t)

func _scroll_roster_to_faction(team_id: int) -> void:
	if _roster_scroll == null or not _roster_group_nodes.has(team_id):
		return
	var grp_node: Control = _roster_group_nodes[team_id]
	if is_instance_valid(grp_node):
		_roster_scroll.call_deferred("ensure_control_visible", grp_node)

func select_prep_slot_by_uid(uid: int, emit_sig: bool = true) -> void:
	var cfg: MatchModeConfig = get_active_match_config()
	if cfg == null:
		return
	var sl: MatchModeConfig.ActorSlot = cfg.get_slot_by_uid(uid)
	if sl == null:
		sl = cfg.get_slot_by_uid(1)
	if sl == null and not cfg.slots.is_empty():
		sl = cfg.slots[0]
	if sl == null:
		return
	_selected_slot_uid = sl.slot_uid
	_selected_slot_id = sl.actor_id
	if _faction_picker_slot_uid != sl.slot_uid:
		_faction_picker_slot_uid = -1
		_faction_picker_slot_id = -1
	if not cfg.is_ffa and sl.team_id >= 1:
		_focused_stage_faction_id = sl.team_id
		_expanded_factions[sl.team_id] = true
	if sl.is_ai:
		_a_preview_skin = sl.skin_id
		_a_preview_weapon = sl.weapon_id
	else:
		_p_preview_skin = sl.skin_id
		_p_preview_weapon = sl.weapon_id
	_refresh_mode_and_roster_ui()
	_refresh_skin_buttons()
	_refresh_weapon_buttons()
	_refresh_build_ui()
	if emit_sig:
		prep_slot_selected.emit(_selected_slot_id)
		prep_slot_uid_selected.emit(_selected_slot_uid)

func select_prep_slot(aid: int, emit_sig: bool = true) -> void:
	var cfg: MatchModeConfig = get_active_match_config()
	if cfg == null:
		return
	var sl: MatchModeConfig.ActorSlot = cfg.get_slot_by_id(aid)
	if sl == null:
		sl = cfg.get_slot_by_uid(1)
	select_prep_slot_by_uid(sl.slot_uid if sl != null else 1, emit_sig)

## Safe map selection entry point: if target map requires moving teams or removing excess AI,
## opens the non-destructive preview modal first so cancelling restores the exact original map & roster!
func request_select_map(mid: StringName) -> void:
	if mid == selected_map_id:
		return
	var m_new := MapDefinition.load_map(mid)
	var cfg := get_active_match_config()
	if cfg != null:
		var preview: Dictionary = cfg.preview_map_adaptation(m_new)
		if bool(preview.get("needs_changes", false)):
			_pending_switch_map_id = mid
			_pending_switch_leave_uids.clear()
			for rm_d: Dictionary in preview.get("removed_slots", []):
				_pending_switch_leave_uids.append(int(rm_d.get("slot_uid", -1)))
			_pending_switch_preview = preview
			_show_map_switch_preview_modal()
			return
	_commit_map_switch(mid, null)

func _commit_map_switch(mid: StringName, adapted_cfg: MatchModeConfig = null) -> void:
	selected_map_id = mid
	var m_new := MapDefinition.load_map(mid)
	if adapted_cfg != null:
		active_match_config = adapted_cfg.duplicate_config()
	elif active_match_config != null:
		active_match_config.max_actors_limit = maxi(2, m_new.max_actors)
		active_match_config.max_factions_limit = maxi(2, m_new.max_factions)
	if active_match_config != null:
		_target_actor_count = clampi(_target_actor_count, 2, m_new.max_actors)
		if active_match_config.get_slot_by_uid(_selected_slot_uid) == null:
			_selected_slot_uid = 1
			_selected_slot_id = 1
		_focused_stage_faction_id = active_match_config.get_player_team_id()
	_faction_picker_slot_id = -1
	_faction_picker_slot_uid = -1
	_batch_bar_faction_id = -1
	_reset_default_faction_folds()
	_persist_builds()
	_rebuild_map_formations_bar()
	_refresh_map_buttons()
	_refresh_step_map_info()
	_refresh_mode_and_roster_ui()
	_refresh_step_hero_ui()
	map_changed.emit(mid)
	prep_roster_changed.emit(get_active_match_config())
	prep_slot_selected.emit(_selected_slot_id)
	prep_slot_uid_selected.emit(_selected_slot_uid)

func confirm_map_switch_preview() -> void:
	if _pending_switch_map_id == &"":
		return
	var target_mid: StringName = _pending_switch_map_id
	var adapted: MatchModeConfig = _pending_switch_preview.get("adapted_config", null)
	_pending_switch_map_id = &""
	_pending_switch_leave_uids.clear()
	_pending_switch_preview = {}
	if _map_switch_preview_panel != null:
		_map_switch_preview_panel.visible = false
	_commit_map_switch(target_mid, adapted)
	var m_new := MapDefinition.load_map(target_mid)
	show_lobby_toast("已切换至「%s」并应用适配阵容" % m_new.display_name, GOLD)

func cancel_map_switch_preview() -> void:
	_pending_switch_map_id = &""
	_pending_switch_leave_uids.clear()
	_pending_switch_preview = {}
	if _map_switch_preview_panel != null:
		_map_switch_preview_panel.visible = false
	_refresh_map_buttons()
	_refresh_mode_and_roster_ui()

func get_central_stage_rect() -> Rect2:
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	if vp_sz.x < 100.0 or vp_sz.y < 100.0:
		vp_sz = Vector2(1280.0, 720.0)
	var left_x: float = 384.0
	var right_x: float = vp_sz.x - 384.0
	if _hub_left_card != null and _hub_left_card.visible and _hub_left_card.is_visible_in_tree():
		var lr: Rect2 = _hub_left_card.get_global_rect()
		if lr.size.x > 10.0:
			left_x = lr.end.x + 8.0
	if _hub_right_card != null and _hub_right_card.visible and _hub_right_card.is_visible_in_tree():
		var rr: Rect2 = _hub_right_card.get_global_rect()
		if rr.size.x > 10.0:
			right_x = rr.position.x - 8.0
	var top_y: float = 108.0 if current_lobby_step == LOBBY_STEP_TEAM else 64.0
	var bot_y: float = vp_sz.y - 84.0
	return Rect2(Vector2(left_x, top_y), Vector2(maxf(120.0, right_x - left_x), maxf(120.0, bot_y - top_y)))

func show_lobby_toast(msg: String, col: Color = GOLD) -> void:
	if _lobby_toast_pill == null or _lobby_toast_lbl == null:
		return
	_lobby_toast_lbl.text = msg
	_lobby_toast_lbl.add_theme_color_override("font_color", col.lightened(0.16))
	_lobby_toast_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.055, 0.068, 0.095, 0.92), Color(col.r, col.g, col.b, 0.80), 16, 5, 1, 4, 2))
	_lobby_toast_pill.modulate.a = 1.0
	_lobby_toast_pill.visible = true
	_lobby_toast_timer = 2.6

func set_rules_popover_open(open_f: bool) -> void:
	if _rules_popover != null:
		_rules_popover.visible = open_f
		if open_f:
			_animate_panel_in(_rules_popover)
	if _rules_backdrop != null:
		_rules_backdrop.visible = open_f
	_refresh_rules_summary_button()

func update_prep_stage_badges(entries: Array[Dictionary]) -> void:
	_lobby_mod.update_prep_stage_badges(entries)

func _persist_builds() -> void:
	AppSettings.build_budget = selected_budget
	AppSettings.arena_items_enabled = arena_items_enabled
	AppSettings.player_skin_id = selected_player_skin
	AppSettings.ai_skin_id = selected_ai_skin
	AppSettings.selected_map_id = selected_map_id
	AppSettings.selected_player_weapon = selected_player_weapon
	AppSettings.selected_ai_weapon = selected_ai_weapon
	var p_save: Dictionary = LoadoutGear.sanitize_combined(selected_player_gear, selected_player_weapons, selected_player_weapon, false)
	AppSettings.selected_player_gear = p_save["gear"]
	AppSettings.selected_player_weapons = p_save["weapons"]
	var a_save: Dictionary = LoadoutGear.sanitize_combined(selected_ai_gear, selected_ai_weapons, selected_ai_weapon, false)
	AppSettings.selected_ai_gear = a_save["gear"]
	AppSettings.selected_ai_weapons = a_save["weapons"]
	AppSettings.ai_build_mode = ai_build_mode
	AppSettings.player_build_points = player_build.points.duplicate()
	AppSettings.ai_manual_build_points = ai_manual_build.points.duplicate()
	AppSettings.save_settings()

func _reroll_ai_random_preview() -> void:
	_ai_random_counter += 29
	var r := RandomNumberGenerator.new()
	r.seed = _ai_random_counter
	ai_random_preview = ActorBuild.create_random(selected_budget, r, build_config)

func get_effective_ai_build() -> ActorBuild:
	if selected_budget <= 0:
		return ActorBuild.create_empty(0)
	match ai_build_mode:
		BuildConfig.AI_MODE_MIRROR:
			var m: ActorBuild = player_build.duplicate_build()
			m.label = "镜像加点"
			return m
		BuildConfig.AI_MODE_MANUAL:
			var man: ActorBuild = ai_manual_build.duplicate_build()
			man.set_budget_and_clamp(selected_budget, build_config)
			man.label = "手动指定"
			return man
		BuildConfig.AI_MODE_RANDOM:
			if ai_random_preview == null or ai_random_preview.budget != selected_budget:
				_reroll_ai_random_preview()
			return ai_random_preview.duplicate_build()
		_:
			return ActorBuild.create_for_ai_weapon(selected_ai_weapon, selected_budget, build_config)

func _process(delta: float) -> void:
	_last_hud_delta = clampf(delta, 0.001, 0.05)
	if _alert_timer > 0.0:
		_alert_timer -= delta
		if _hud_alert_pill != null:
			_hud_alert_pill.modulate.a = clampf(_alert_timer * 3.5, 0.0, 1.0)
			if _alert_timer <= 0.0:
				_hud_alert_pill.visible = false
	if _item_banner_timer > 0.0:
		_item_banner_timer -= delta
		if _hud_item_pill != null:
			_hud_item_pill.modulate.a = clampf(_item_banner_timer * 2.5, 0.0, 1.0)
			if _item_banner_timer <= 0.0:
				_hud_item_pill.visible = false
	if _streak_banner_timer > 0.0:
		_streak_banner_timer -= delta
		if _hud_streak_wrap != null:
			_hud_streak_wrap.modulate.a = clampf(_streak_banner_timer * 2.2, 0.0, 1.0)
			if _streak_banner_timer <= 0.0:
				_hud_streak_wrap.visible = false
	if _lobby_toast_timer > 0.0:
		_lobby_toast_timer -= delta
		if _lobby_toast_pill != null:
			_lobby_toast_pill.modulate.a = clampf(_lobby_toast_timer * 2.4, 0.0, 1.0)
			if _lobby_toast_timer <= 0.0:
				_lobby_toast_pill.visible = false
	# Fade & prune transient kill-feed entries cleanly
	if not _kill_feed_entries.is_empty():
		for i in range(_kill_feed_entries.size() - 1, -1, -1):
			var e: Dictionary = _kill_feed_entries[i]
			var t_rem: float = float(e["timer"]) - delta
			e["timer"] = t_rem
			var node: Control = e["node"]
			if t_rem <= 0.0 or not is_instance_valid(node):
				if is_instance_valid(node):
					node.queue_free()
				_kill_feed_entries.remove_at(i)
			elif t_rem < 0.7:
				node.modulate.a = clampf(t_rem / 0.7, 0.0, 1.0)

func _set_combat_cursor_hidden(hide_cursor: bool) -> void:
	if DisplayServer.get_name() == "headless":
		_cursor_hidden = false
		_cursor_mode_applied = -1
		return
	var target_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
	if hide_cursor:
		target_mode = Input.MOUSE_MODE_CAPTURED if first_person_cursor_capture else Input.MOUSE_MODE_CONFINED_HIDDEN
	if _cursor_hidden == hide_cursor and _cursor_mode_applied == int(target_mode):
		return
	_cursor_hidden = hide_cursor
	_cursor_mode_applied = int(target_mode)
	Input.set_mouse_mode(target_mode)

func _animate_panel_in(panel: Control) -> void:
	if panel == null:
		return
	if panel.has_meta("_fade_tw"):
		var old_tw: Tween = panel.get_meta("_fade_tw") as Tween
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
	panel.modulate.a = 0.42
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(panel, "modulate:a", 1.0, 0.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	panel.set_meta("_fade_tw", tw)

func _animate_slash_reveal(bg_rect: ColorRect, wrap: Control) -> void:
	if wrap != null:
		_animate_panel_in(wrap)
	if bg_rect != null and bg_rect.material is ShaderMaterial:
		var mat: ShaderMaterial = bg_rect.material as ShaderMaterial
		if bg_rect.has_meta("_slash_tw"):
			var old_tw: Tween = bg_rect.get_meta("_slash_tw") as Tween
			if old_tw != null and old_tw.is_valid():
				old_tw.kill()
		mat.set_shader_parameter("reveal", 0.48)
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("reveal", v), 0.48, 1.0, 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		bg_rect.set_meta("_slash_tw", tw)

# --- Public API ---

func show_item_announcement(msg: String, col: Color = GOLD) -> void:
	_hud_mod.show_item_announcement(msg, col)

func show_transient_alert(msg: String, col: Color = VERMILION) -> void:
	_hud_mod.show_transient_alert(msg, col)

func show_kill_streak_banner(title_cn: String, title_en: String, col: Color = VERMILION) -> void:
	_hud_mod.show_kill_streak_banner(title_cn, title_en, col)

func is_blocking_combat_input() -> bool:
	return (
		(main_menu_panel != null and main_menu_panel.visible)
		or (weapon_select_panel != null and weapon_select_panel.visible)
		or (controls_panel != null and controls_panel.visible)
		or (settings_panel != null and settings_panel.visible)
		or (pause_panel != null and pause_panel.visible)
		or (match_result_panel != null and match_result_panel.visible)
		or (career_panel != null and career_panel.visible)
		or (_keybind_panel != null and _keybind_panel.visible)
	)

func show_main_menu() -> void:
	_hide_all()
	if _menu_map_subtitle != null:
		_menu_map_subtitle.text = "SHADOW BLADE  ·  残月影流"
	if _menu_quest_btn_sub != null:
		var done_c: int = AppSettings.completed_quest_chapters.size()
		var unl_w: int = AppSettings.get_unlocked_weapon_count()
		var unl_c: int = AppSettings.get_unlocked_skin_count()
		var total_w: int = WeaponDefinition.ALL_RANGED_IDS.size()
		if CareerStats.matches_played == 0 and done_c == 0:
			_menu_quest_btn_sub.text = "★ 新手推荐 · 解锁 %d 式忍具与角色" % total_w
		else:
			_menu_quest_btn_sub.text = "试炼 %d/7 · 忍具 %d/%d · 角色 %d/20" % [done_c, unl_w, total_w, unl_c]
	main_menu_panel.visible = true
	_animate_panel_in(main_menu_panel)

func hide_all_screens() -> void:
	_hide_all()

func open_prep_drawer(drawer_id: StringName, animate: bool = true) -> void:
	_set_active_drawer(drawer_id, animate)

func show_lobby_step(step: int, animate: bool = true) -> void:
	if not AppSettings.is_weapon_unlocked(selected_player_weapon, false):
		selected_player_weapon = &"straight"
	if not AppSettings.is_weapon_unlocked(selected_ai_weapon, true):
		selected_ai_weapon = &"ricochet"
	_p_preview_weapon = selected_player_weapon
	_a_preview_weapon = selected_ai_weapon
	# 2-Step Lobby: 0 = Map Gallery (2D Preview), 1 = Geometric Factions + 3D Character Studio & Loadout
	var clamped_step: int = LOBBY_STEP_MAP if step <= LOBBY_STEP_MAP else LOBBY_STEP_TEAM
	current_lobby_step = clamped_step
	_hide_all()
	weapon_select_panel.visible = true
	_faction_picker_slot_id = -1
	_faction_picker_slot_uid = -1
	_batch_bar_faction_id = -1
	if _map_switch_preview_panel != null:
		_map_switch_preview_panel.visible = false
	if _char_picker_modal != null:
		_char_picker_modal.visible = false
	if _weapon_picker_modal != null:
		_weapon_picker_modal.visible = false
	set_rules_popover_open(false)
	_set_active_drawer(&"", false)

	if _step_map_root != null:
		_step_map_root.visible = (current_lobby_step == LOBBY_STEP_MAP)
	if _step_team_root != null:
		_step_team_root.visible = (current_lobby_step == LOBBY_STEP_TEAM)

	# Default to selecting Player (slot_uid=1) when entering Step 2 so user immediately sees their 3D Hero!
	if current_lobby_step == LOBBY_STEP_TEAM:
		var cfg_t := get_active_match_config()
		if cfg_t != null and cfg_t.get_slot_by_uid(_selected_slot_uid) == null:
			_selected_slot_uid = 1
			_selected_slot_id = 1

	_refresh_lobby_stepper_bar()
	_rebuild_map_formations_bar()
	_refresh_map_buttons()
	_refresh_step_map_info()
	_refresh_skin_buttons()
	_refresh_weapon_buttons()
	_refresh_build_ui()
	_refresh_mode_and_roster_ui()
	weapon_preview_changed.emit(1, selected_player_weapon)
	prep_roster_changed.emit(get_active_match_config())
	prep_slot_selected.emit(_selected_slot_id)
	prep_slot_uid_selected.emit(_selected_slot_uid)
	prep_stage_changed.emit(current_lobby_step)
	if animate:
		_animate_panel_in(weapon_select_panel)

func show_prep_step(step_idx: int) -> void:
	show_lobby_step(LOBBY_STEP_MAP if step_idx <= 0 else LOBBY_STEP_TEAM, true)

func show_weapon_select(open_build_tab: bool = false) -> void:
	show_lobby_step(LOBBY_STEP_TEAM if open_build_tab else LOBBY_STEP_MAP, true)

func show_build_tab() -> void:
	show_lobby_step(LOBBY_STEP_TEAM, true)

func _unhandled_input(event: InputEvent) -> void:
	if not _rebinding_action.is_empty():
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kev: InputEventKey = event as InputEventKey
			if kev.keycode == KEY_ESCAPE or kev.physical_keycode == KEY_ESCAPE:
				_rebinding_action = ""
				_overlays_mod._refresh_keybind_buttons()
			else:
				var kcode: int = int(kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode)
				AppSettings.set_key_binding(_rebinding_action, "key", kcode)
				AppSettings.save_settings()
				_rebinding_action = ""
				_overlays_mod._refresh_keybind_buttons()
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			var mev: InputEventMouseButton = event as InputEventMouseButton
			AppSettings.set_key_binding(_rebinding_action, "mouse", int(mev.button_index))
			AppSettings.save_settings()
			_rebinding_action = ""
			_overlays_mod._refresh_keybind_buttons()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("pause", false):
		if _keybind_panel != null and _keybind_panel.visible:
			_rebinding_action = ""
			_keybind_panel.visible = false
			get_viewport().set_input_as_handled()
			return
		if settings_panel != null and settings_panel.visible:
			settings_panel.visible = false
			if get_tree().paused and pause_panel != null:
				pause_panel.visible = true
			elif main_menu_panel != null:
				main_menu_panel.visible = true
			get_viewport().set_input_as_handled()
			return
		if controls_panel != null and controls_panel.visible:
			controls_panel.visible = false
			if get_tree().paused and pause_panel != null:
				pause_panel.visible = true
			elif main_menu_panel != null:
				main_menu_panel.visible = true
			get_viewport().set_input_as_handled()
			return
		if career_panel != null and career_panel.visible:
			career_panel.visible = false
			if main_menu_panel != null:
				main_menu_panel.visible = true
			get_viewport().set_input_as_handled()
			return
	if weapon_select_panel != null and weapon_select_panel.visible:
		if event.is_action_pressed("pause", false):
			if _char_picker_modal != null and _char_picker_modal.visible:
				_char_picker_modal.visible = false
				get_viewport().set_input_as_handled()
			elif _weapon_picker_modal != null and _weapon_picker_modal.visible:
				_weapon_picker_modal.visible = false
				get_viewport().set_input_as_handled()
			elif _map_switch_preview_panel != null and _map_switch_preview_panel.visible:
				cancel_map_switch_preview()
				get_viewport().set_input_as_handled()
			elif _rules_popover != null and _rules_popover.visible:
				set_rules_popover_open(false)
				get_viewport().set_input_as_handled()
			elif _active_drawer != &"":
				_set_active_drawer(&"", true)
				get_viewport().set_input_as_handled()
			elif current_lobby_step > LOBBY_STEP_MAP:
				show_lobby_step(LOBBY_STEP_MAP, false)
				get_viewport().set_input_as_handled()
			else:
				return_to_menu_requested.emit()
				get_viewport().set_input_as_handled()
		elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and ((event as InputEventKey).keycode == KEY_ENTER or (event as InputEventKey).keycode == KEY_KP_ENTER):
			var modal_open: bool = (
				(_char_picker_modal != null and _char_picker_modal.visible)
				or (_weapon_picker_modal != null and _weapon_picker_modal.visible)
				or (_map_switch_preview_panel != null and _map_switch_preview_panel.visible)
				or (_rules_popover != null and _rules_popover.visible)
			)
			if not modal_open:
				if current_lobby_step == LOBBY_STEP_MAP:
					show_lobby_step(LOBBY_STEP_TEAM, false)
				else:
					_launch_configured_match()
				get_viewport().set_input_as_handled()
	elif hud_root != null and hud_root.visible and _hud_multi_strip != null and _hud_multi_strip.visible:
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_TAB:
			set_full_scoreboard_open(not _hud_full_scoreboard_open)
			get_viewport().set_input_as_handled()

func set_full_scoreboard_open(open_f: bool) -> void:
	_hud_mod.set_full_scoreboard_open(open_f)

func show_hud() -> void:
	_hide_all()
	_hud_full_scoreboard_open = false
	_hud_multi_strip_sig = ""
	_hud_full_scoreboard_sig = ""
	if _hud_full_scoreboard_panel != null:
		_hud_full_scoreboard_panel.visible = false
	_alert_timer = 0.0
	_item_banner_timer = 0.0
	if _hud_alert_pill != null:
		_hud_alert_pill.visible = false
	if _hud_item_pill != null:
		_hud_item_pill.visible = false
	if _hud_lethal_callout != null:
		_hud_lethal_callout.visible = false
	hud_root.visible = true

func show_training_hud(start_weapon: StringName, start_mode: StringName) -> void:
	_hud_mod.show_training_hud(start_weapon, start_mode)

func sync_training_gear_ui(gear_ids: Array[StringName]) -> void:
	_hud_mod.sync_training_gear_ui(gear_ids)

func trigger_skill_slot_locked_shake(gear_id: StringName) -> void:
	_hud_mod.trigger_skill_slot_locked_shake(gear_id)

func hide_training_panel() -> void:
	_hud_mod.hide_training_panel()

func update_lethal_callout(screen_pos: Vector2, vis_flag: bool, text: String = "", col: Color = VERMILION) -> void:
	_hud_mod.update_lethal_callout(screen_pos, vis_flag, text, col)

func update_offscreen_threats(items: Array[Dictionary], dt: float) -> void:
	if _hud_offscreen_threats != null:
		_hud_offscreen_threats.set_threats(items, dt)

func get_action_hint_name(action: String) -> String:
	if using_gamepad_input:
		match action:
			"melee": return "RB/X"
			"dodge": return "LB/A"
			"throw_weapon": return "RT/B"
			"charge_throw": return "LT/Y"
			"weapon_slot_1": return "↑"
			"weapon_slot_2": return "→"
			"weapon_slot_3": return "↓"
			"weapon_slot_4": return "←"
			"pause": return "Start"
			"replay": return "Y"
			_: return AppSettings.get_binding_display_name(action)
	if action == "pause":
		return "Esc"
	if action == "replay":
		return "R"
	return AppSettings.get_binding_display_name(action)

func show_pause(visible_flag: bool, in_quest_mode: bool = false, in_training_mode: bool = false) -> void:
	_overlays_mod.show_pause(visible_flag, in_quest_mode, in_training_mode)

func set_bottom_dock_suppressed(suppressed: bool) -> void:
	_hud_mod.set_bottom_dock_suppressed(suppressed)

func clear_kill_feed() -> void:
	_hud_mod.clear_kill_feed()

func push_kill_feed(
	killer_name: String,
	killer_col: Color,
	weapon_name: String,
	victim_name: String,
	victim_col: Color,
	is_self: bool = false
) -> void:
	_hud_mod.push_kill_feed(killer_name, killer_col, weapon_name, victim_name, victim_col, is_self)

func show_round_result(summary: Dictionary) -> void:
	_overlays_mod.show_round_result(summary)

func hide_round_result() -> void:
	round_result_panel.visible = false

func show_match_result(summary: Dictionary) -> void:
	_overlays_mod.show_match_result(summary)

func _create_match_result_member_row(rd: Dictionary, best_kills: int, is_ffa_row: bool) -> PanelContainer:
	return _overlays_mod._create_match_result_member_row(rd, best_kills, is_ffa_row)

func _make_hud_summary_pill(txt: String, col: Color) -> PanelContainer:
	return _hud_mod._make_hud_summary_pill(txt, col)

func update_hud(match_ctrl: MatchController, ai_ctrl: AIController, spectator_ff: bool = false) -> void:
	_hud_mod.update_hud(match_ctrl, ai_ctrl, spectator_ff)

func _sync_status_chips(specs: Array[Dictionary]) -> void:
	_hud_mod._sync_status_chips(specs)

func _hide_all() -> void:
	_set_combat_cursor_hidden(false)
	if _hud_crosshair != null:
		_hud_crosshair.visible = false
	main_menu_panel.visible = false
	weapon_select_panel.visible = false
	controls_panel.visible = false
	settings_panel.visible = false
	hud_root.visible = false
	pause_panel.visible = false
	round_result_panel.visible = false
	match_result_panel.visible = false
	if training_panel != null:
		training_panel.visible = false
	if _hud_lethal_callout != null:
		_hud_lethal_callout.visible = false
	if _match_loading_panel != null:
		_match_loading_panel.visible = false
	if career_panel != null:
		career_panel.visible = false
	if _keybind_panel != null:
		_keybind_panel.visible = false
	if _replay_banner != null:
		_replay_banner.visible = false
	_rebinding_action = ""

func show_career_panel() -> void:
	_overlays_mod.show_career_panel()

func open_keybind_modal() -> void:
	_overlays_mod.open_keybind_modal()

func set_replay_banner_visible(vis: bool, progress: float = 0.0, speed_scale: float = 0.55, is_paused: bool = false, frame_idx: int = 0, frame_total: int = 0) -> void:
	_overlays_mod.set_replay_banner_visible(vis, progress, speed_scale, is_paused, frame_idx, frame_total)

func trigger_crosshair_switch_toast(p_text: String, p_color: Color) -> void:
	if _hud_crosshair != null:
		_hud_crosshair.trigger_weapon_switch_toast(p_text, p_color)

func is_match_loading_visible() -> bool:
	return _match_loading_panel != null and _match_loading_panel.visible

func show_match_loading(map_def: MapDefinition, mode_label: String, progress: float, stage_text: String) -> void:
	_overlays_mod.show_match_loading(map_def, mode_label, progress, stage_text)

func show_menu_return_loading(progress: float, stage_text: String) -> void:
	_overlays_mod.show_menu_return_loading(progress, stage_text)

func update_match_loading(progress: float, stage_text: String) -> void:
	_overlays_mod.update_match_loading(progress, stage_text)

func hide_match_loading() -> void:
	_overlays_mod.hide_match_loading()

func _format_kill_weapons(kw: Dictionary) -> String:
	if kw.is_empty():
		return "无"
	var parts: Array[String] = []
	for k in kw.keys():
		parts.append("%s×%d" % [String(k), int(kw[k])])
	return "、".join(parts)

# --- Styled Primitives ---

func _make_label(
	text: String,
	size: int,
	col: Color,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER,
	bold: bool = false,
	display_serif: bool = false
) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if display_serif:
		var df := UISumieArt.get_display_font()
		if df != null:
			l.add_theme_font_override("font", df)
		l.add_theme_color_override("font_shadow_color", Color(0.01, 0.015, 0.025, 0.88))
		l.add_theme_constant_override("shadow_offset_x", 2)
		l.add_theme_constant_override("shadow_offset_y", 2)
	elif bold:
		var bf := UISumieArt.get_bold_font()
		if bf != null:
			l.add_theme_font_override("font", bf)
	return l

func _create_sumie_card(accent: Color, pad_x: int = 24, pad_y: int = 22, bg_alpha: float = 0.90) -> Dictionary:
	# Returns { "frame": PanelContainer, "content": MarginContainer } with Washi shader backdrop + Corner brackets.
	# Using PanelContainer (with zero-margin StyleBoxEmpty) guarantees bg & corner ornament ALWAYS match margin's bounds.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var bg := ColorRect.new()
	bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color(0.07, 0.085, 0.11, bg_alpha)
	var mat := UISumieArt.make_ink_material(
		0,
		Color(0.075, 0.090, 0.118, bg_alpha),
		Color(0.038, 0.046, 0.064, minf(0.96, bg_alpha + 0.04)),
		accent,
		0.038
	)
	if mat != null:
		bg.material = mat
	frame.add_child(bg)

	var orn := UISumieWidgets.SumieCornerOrnament.new()
	orn.accent_color = accent
	orn.corner_len = 22.0
	orn.line_w = 2.6
	orn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	orn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(orn)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", pad_x)
	margin.add_theme_constant_override("margin_right", pad_x)
	margin.add_theme_constant_override("margin_top", pad_y)
	margin.add_theme_constant_override("margin_bottom", pad_y)
	frame.add_child(margin)
	return {"frame": frame, "content": margin, "orn": orn, "bg": bg}

func _attach_hover_feedback(btn: Button, normal_mod: Color = Color.WHITE, hover_mod: Color = Color(1.08, 1.07, 1.05, 1.0)) -> void:
	btn.mouse_entered.connect(func() -> void:
		if btn.disabled:
			return
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "modulate", hover_mod, 0.09).set_trans(Tween.TRANS_SINE)
	)
	btn.mouse_exited.connect(func() -> void:
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "modulate", normal_mod, 0.11).set_trans(Tween.TRANS_SINE)
	)

func _make_button(
	text: String,
	accent: Color = GOLD,
	min_w: float = 200.0,
	min_h: float = 42.0,
	font_size: int = 18,
	primary_cta: bool = false
) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(min_w, min_h)
	btn.add_theme_color_override("font_color", Color.WHITE if primary_cta else PAPER_WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", UISumieArt.GOLD_BRIGHT)
	btn.add_theme_font_size_override("font_size", font_size)
	var bf := UISumieArt.get_bold_font()
	if bf != null:
		btn.add_theme_font_override("font", bf)

	var normal_bg := Color(accent.r * 0.42, accent.g * 0.24, accent.b * 0.22, 0.94) if primary_cta else Color(0.095, 0.112, 0.140, 0.88)
	var hover_bg := Color(accent.r * 0.60, accent.g * 0.30, accent.b * 0.25, 0.98) if primary_cta else Color(0.145, 0.168, 0.205, 0.96)
	var pressed_bg := Color(accent.r * 0.72, accent.g * 0.28, accent.b * 0.22, 1.0)
	var normal := UISumieArt.make_flat_box(normal_bg, Color(accent.r, accent.g, accent.b, 0.82 if primary_cta else 0.52), 14, 6, 1, 4 if primary_cta else 3, 2)
	var hover := UISumieArt.make_flat_box(hover_bg, accent.lightened(0.18), 14, 6, 1, 5, 2)
	var pressed := UISumieArt.make_flat_box(pressed_bg, UISumieArt.GOLD_BRIGHT, 14, 6, 1, 5, 2)
	var disabled_sb := UISumieArt.make_flat_box(Color(0.075, 0.088, 0.105, 0.52), Color(0.22, 0.25, 0.29, 0.45), 10, 5, 1, 2, 2)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.46, 0.50, 0.55))
	btn.pressed.connect(func() -> void: ui_click_sfx.emit())
	_attach_hover_feedback(btn)
	return btn

func _apply_toggle_style(btn: Button, active: bool, accent: Color, pad_x: int = 12, pad_y: int = 5) -> void:
	if active:
		var bg := Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.30, 0.94)
		var hbg := Color(accent.r * 0.38, accent.g * 0.36, accent.b * 0.38, 0.98)
		btn.add_theme_stylebox_override("normal", UISumieArt.make_flat_box(bg, accent.lightened(0.12), pad_x, pad_y, 1, 4, 2))
		btn.add_theme_stylebox_override("hover", UISumieArt.make_flat_box(hbg, accent.lightened(0.24), pad_x, pad_y, 1, 4, 2))
		btn.add_theme_color_override("font_color", Color.WHITE)
	else:
		var bg := Color(0.085, 0.10, 0.125, 0.80)
		var hbg := Color(0.135, 0.155, 0.19, 0.92)
		btn.add_theme_stylebox_override("normal", UISumieArt.make_flat_box(bg, Color(accent.r, accent.g, accent.b, 0.30), pad_x, pad_y, 1, 2, 2))
		btn.add_theme_stylebox_override("hover", UISumieArt.make_flat_box(hbg, Color(accent.r, accent.g, accent.b, 0.72), pad_x, pad_y, 1, 3, 2))
		btn.add_theme_color_override("font_color", UISumieArt.PAPER_WARM)

# --- Screen Construction ---

func _build_all_screens() -> void:
	var root := Control.new()
	root.name = "UIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var body_f := UISumieArt.get_body_font()
	if body_f != null:
		var theme := Theme.new()
		theme.default_font = body_f
		theme.default_font_size = 17
		root.theme = theme
	add_child(root)

	_build_main_menu(root)
	_build_weapon_select(root)
	_build_controls_panel(root)
	_build_settings_panel(root)
	_build_hud(root)
	_build_training_panel(root)
	_build_round_result(root)
	_build_match_result(root)
	_build_pause_panel(root)
	_build_match_loading_overlay(root)
	_overlays_mod._build_career_panel(root)
	_overlays_mod._build_keybind_modal(root)
	_overlays_mod._build_replay_banner(root)

	debug_label = Label.new()
	debug_label.position = Vector2(18, 16)
	debug_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.72))
	debug_label.add_theme_font_size_override("font_size", 14)
	debug_label.visible = false
	root.add_child(debug_label)

func _build_main_menu(root: Control) -> void:
	_overlays_mod._build_main_menu(root)

func _make_menu_secondary_btn(title_txt: String, sub_txt: String, accent: Color) -> Button:
	return _overlays_mod._make_menu_secondary_btn(title_txt, sub_txt, accent)

func _build_weapon_select(root: Control) -> void:
	_lobby_mod._build_weapon_select(root)

func _refresh_lobby_stepper_bar() -> void:
	_lobby_mod._refresh_lobby_stepper_bar()

# =============================================================================
# STEP 1 VIEW: 2D MAP GALLERY (Clean Persistent Map List + Crisp 2D Scene Image)
# =============================================================================
func _build_step_map_view(parent: Control) -> void:
	_lobby_mod._build_step_map_view(parent)

# =============================================================================
# STEP 2 VIEW: LEFT GEOMETRIC FACTION BOARD (~62%) + RIGHT 3D STUDIO & LOADOUT (~38%)
# =============================================================================
func _build_step_team_view(parent: Control) -> void:
	_lobby_mod._build_step_team_view(parent)

func _adjust_selected_slot_stat(stat_id: StringName, delta_v: int) -> void:
	_lobby_mod._adjust_selected_slot_stat(stat_id, delta_v)

# =============================================================================
# GEOMETRIC FACTION BOARD BUILDER (2=L/R, 3=Top1+Bot2, 4=2x2, 5-6=Ring, FFA=Grid)
# =============================================================================
func _rebuild_geo_faction_board() -> void:
	_lobby_mod._rebuild_geo_faction_board()

func _create_center_ring_crest(cfg: MatchModeConfig) -> PanelContainer:
	return _lobby_mod._create_center_ring_crest(cfg)

func _create_geo_faction_cell(tid: int, cfg: MatchModeConfig, compact: bool) -> PanelContainer:
	return _lobby_mod._create_geo_faction_cell(tid, cfg, compact)

func _create_geo_char_card(slot: MatchModeConfig.ActorSlot, fcol: Color, cfg: MatchModeConfig, compact: bool) -> PanelContainer:
	return _lobby_mod._create_geo_char_card(slot, fcol, cfg, compact)

func _add_ai_to_team(tid: int) -> void:
	_lobby_mod._add_ai_to_team(tid)

# =============================================================================
# RIGHT 3D STUDIO & LOADOUT REFRESH
# =============================================================================
func _refresh_right_studio_panel() -> void:
	_lobby_mod._refresh_right_studio_panel()

# =============================================================================
# ON-DEMAND 20-CHARACTER PICKER MODAL & 11-WEAPON PICKER MODAL
# =============================================================================
func _build_char_picker_modal(parent: Control) -> void:
	_drawers_mod._build_char_picker_modal(parent)

func _open_char_picker_modal() -> void:
	_drawers_mod._open_char_picker_modal()

func _populate_char_picker_modal() -> void:
	_drawers_mod._populate_char_picker_modal()

func _build_weapon_picker_modal(parent: Control) -> void:
	_drawers_mod._build_weapon_picker_modal(parent)

func _open_weapon_picker_modal(slot_idx: int = 0) -> void:
	_drawers_mod._open_weapon_picker_modal(slot_idx)

func _make_step_bottom_bar(parent: Control) -> PanelContainer:
	return _lobby_mod._make_step_bottom_bar(parent)

func _rebuild_map_formations_bar() -> void:
	_lobby_mod._rebuild_map_formations_bar()

func refresh_available_maps() -> void:
	_lobby_mod.refresh_available_maps()

func _refresh_step_map_info() -> void:
	_lobby_mod._refresh_step_map_info()

func _refresh_step_hero_ui() -> void:
	_lobby_mod._refresh_step_hero_ui()

func _rebuild_step_hero_roster_preview() -> void:
	_lobby_mod._rebuild_step_hero_roster_preview()

func _build_map_switch_preview_modal(parent: Control) -> void:
	_drawers_mod._build_map_switch_preview_modal(parent)

func _show_map_switch_preview_modal() -> void:
	_drawers_mod._show_map_switch_preview_modal()

func _build_rules_popover(parent: Control) -> void:
	_drawers_mod._build_rules_popover(parent)

func _refresh_rules_summary_button() -> void:
	_drawers_mod._refresh_rules_summary_button()

func _launch_configured_match() -> void:
	var cfg: MatchModeConfig = get_active_match_config()
	var mdef := MapDefinition.load_map(selected_map_id)
	if cfg != null:
		var vres: Dictionary = cfg.validate_ready_to_start(mdef)
		if not bool(vres.get("ok", true)):
			show_lobby_toast(String(vres.get("reason", "阵营配置未就绪")), VERMILION)
			return
	set_rules_popover_open(false)
	_persist_builds()
	if cfg != null:
		# Resolve mystery random AI slots right at match launch so Step 3 keeps them "?"!
		_ai_random_counter += 17
		var launch_cfg: MatchModeConfig = cfg.resolve_random_ai_slots(selected_budget, build_config, _ai_random_counter)
		start_custom_match_requested.emit(launch_cfg)
		return
	var p_b: ActorBuild = player_build.duplicate_build()
	p_b.set_budget_and_clamp(selected_budget, build_config)
	start_match_requested.emit(selected_player_weapon, selected_ai_weapon, p_b, get_effective_ai_build(), arena_items_enabled)

# =============================================================================
# LEFT SLIM CARD (356px): UNIFIED N-FACTION ROSTER BOARD (Auto-Sorted & Grouped!)
# =============================================================================
func _build_hub_roster_card(parent: Control) -> Control:
	return _lobby_mod._build_hub_roster_card(parent)

# =============================================================================
# RIGHT SLIM CARD (356px): UNIFIED SELECTED-COMBATANT INSPECTOR (Player OR AI!)
# =============================================================================
func _build_hub_inspector_card(parent: Control) -> Control:
	return _lobby_mod._build_hub_inspector_card(parent)

func _step_selected_slot_skin(dir: int) -> void:
	_lobby_mod._step_selected_slot_skin(dir)

func _randomize_single_selected_ai() -> void:
	_lobby_mod._randomize_single_selected_ai()

func _randomize_all_multi_ai() -> void:
	_lobby_mod._randomize_all_multi_ai()

func _diff_short_label(diff_id: StringName) -> String:
	return _lobby_mod._diff_short_label(diff_id)

func fill_roster_to_target(target_count: int) -> Array[MatchModeConfig.ActorSlot]:
	return _lobby_mod.fill_roster_to_target(target_count)

func _refresh_mode_and_roster_ui() -> void:
	_lobby_mod._refresh_mode_and_roster_ui()

func _create_roster_slot_item(slot: MatchModeConfig.ActorSlot, fcol: Color, cfg: MatchModeConfig) -> VBoxContainer:
	return _lobby_mod._create_roster_slot_item(slot, fcol, cfg)

func _refresh_selected_inspector_card() -> void:
	_lobby_mod._refresh_selected_inspector_card()

# --- On-Demand Drawer 0 (Left / Right): 20-Character Gallery Selector ---
func _build_character_drawer(parent: Control, is_ai_side: bool) -> Control:
	return _drawers_mod._build_character_drawer(parent, is_ai_side)

# --- On-Demand Drawer 1 (Left): Player 11 Weapons ---
func _build_player_weapon_drawer(parent: Control) -> Control:
	return _drawers_mod._build_player_weapon_drawer(parent)

# --- On-Demand Drawer 2 (Left): Player 8-Stat Attribute Allocation ---
func _build_player_build_drawer(parent: Control) -> Control:
	return _drawers_mod._build_player_build_drawer(parent)

# --- On-Demand Drawer 3 (Right): Opponent Customizer (2 Sub-Tabs: Weapons / Build) ---
func _build_ai_custom_drawer(parent: Control) -> Control:
	return _drawers_mod._build_ai_custom_drawer(parent)

func _set_ai_drawer_tab(idx: int) -> void:
	_drawers_mod._set_ai_drawer_tab(idx)

func _set_active_drawer(drawer_id: StringName, animate: bool = true) -> void:
	_drawers_mod._set_active_drawer(drawer_id, animate)

func _animate_drawer_slide(drawer: Control, target_l: float, target_r: float, delta_x: float) -> void:
	_drawers_mod._animate_drawer_slide(drawer, target_l, target_r, delta_x)

func _create_weapon_card_button(w: WeaponDefinition, accent: Color, card_h: float = 56.0) -> Dictionary:
	return _drawers_mod._create_weapon_card_button(w, accent, card_h)

func _build_stat_rows_into(parent_box: VBoxContainer, is_ai_side: bool, compact: bool = false) -> void:
	_drawers_mod._build_stat_rows_into(parent_box, is_ai_side, compact)

func _randomize_ai_loadout() -> void:
	_ai_random_counter += 41
	var r := RandomNumberGenerator.new()
	r.seed = _ai_random_counter
	var wids: Array[StringName] = []
	for wid_c: StringName in WeaponDefinition.ALL_RANGED_IDS:
		if AppSettings.is_weapon_unlocked(wid_c, true):
			wids.append(wid_c)
	if wids.is_empty():
		wids = [&"straight"]
	var new_w: StringName = wids[r.randi() % wids.size()]
	if new_w == selected_ai_weapon and wids.size() > 1:
		new_w = wids[(wids.find(new_w) + 1) % wids.size()]
	selected_ai_weapon = new_w
	_a_preview_weapon = new_w
	var sids: Array[StringName] = []
	for sid_c: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		if AppSettings.is_skin_unlocked(sid_c, true):
			sids.append(sid_c)
	if sids.is_empty():
		sids = [NinjaSkinDefinition.SKIN_AKAKIBA_ONI]
	selected_ai_skin = sids[r.randi() % sids.size()]
	_a_preview_skin = selected_ai_skin
	_persist_builds()
	skin_changed.emit(2, selected_ai_skin)
	weapon_preview_changed.emit(2, selected_ai_weapon)
	_refresh_skin_buttons()
	_refresh_weapon_buttons()
	_refresh_build_ui()

func _compute_ai_build_for_slot(sl: MatchModeConfig.ActorSlot) -> ActorBuild:
	if selected_budget <= 0:
		return ActorBuild.create_empty(0)
	var wid: StringName = sl.weapon_id if sl != null else selected_ai_weapon
	match ai_build_mode:
		BuildConfig.AI_MODE_MIRROR:
			var m: ActorBuild = player_build.duplicate_build()
			m.set_budget_and_clamp(selected_budget, build_config)
			m.label = "镜像加点"
			return m
		BuildConfig.AI_MODE_RANDOM:
			return ai_random_preview.duplicate_build()
		BuildConfig.AI_MODE_MANUAL:
			if sl != null and sl.build != null and sl.build.budget == selected_budget:
				return sl.build.duplicate_build()
			var man: ActorBuild = ai_manual_build.duplicate_build()
			man.set_budget_and_clamp(selected_budget, build_config)
			return man
		_:
			return ActorBuild.create_for_ai_weapon(wid, selected_budget, build_config)

func _on_stat_delta(is_ai_side: bool, stat_id: StringName, delta: int) -> void:
	if is_ai_side:
		if ai_build_mode != BuildConfig.AI_MODE_MANUAL:
			return
		var ai_sl := _get_active_ai_edit_slot()
		var target_ai_b: ActorBuild = ai_sl.build if (ai_sl != null and ai_sl.build != null) else ai_manual_build
		var ch_ai: bool = target_ai_b.try_add(stat_id, build_config) if delta > 0 else target_ai_b.try_remove(stat_id)
		if ch_ai:
			if ai_sl != null and ai_sl.actor_id == 2:
				ai_manual_build = target_ai_b.duplicate_build()
			_persist_builds()
			_refresh_weapon_buttons()
			_refresh_build_ui()
			_refresh_mode_and_roster_ui()
		return
	var changed: bool = player_build.try_add(stat_id, build_config) if delta > 0 else player_build.try_remove(stat_id)
	if changed:
		_persist_builds()
		_refresh_weapon_buttons()
		_refresh_build_ui()
		_refresh_mode_and_roster_ui()

func _set_budget(new_budget: int) -> void:
	selected_budget = new_budget
	player_build.set_budget_and_clamp(selected_budget, build_config)
	ai_manual_build.set_budget_and_clamp(selected_budget, build_config)
	_reroll_ai_random_preview()
	_persist_builds()
	_refresh_weapon_buttons()
	_refresh_build_ui()
	_refresh_mode_and_roster_ui()

func _step_unlocked_skin(current_id: StringName, dir: int, for_ai: bool) -> StringName:
	var all: Array[StringName] = NinjaSkinDefinition.ALL_SKIN_IDS
	var n: int = all.size()
	var idx: int = all.find(current_id)
	if idx < 0:
		idx = 0
	for step_i in range(1, n + 1):
		var cand: StringName = all[(idx + dir * step_i + n * 4) % n]
		if AppSettings.is_skin_unlocked(cand, for_ai):
			return cand
	return current_id

func _refresh_skin_buttons() -> void:
	_drawers_mod._refresh_skin_buttons()

func _refresh_character_drawer_side(is_ai_side: bool, cur_def: NinjaSkinDefinition) -> void:
	_drawers_mod._refresh_character_drawer_side(is_ai_side, cur_def)

func _refresh_map_buttons() -> void:
	_lobby_mod._refresh_map_buttons()

func _split_weapon_desc(full_desc: String) -> Array[String]:
	return _drawers_mod._split_weapon_desc(full_desc)

func _refresh_weapon_buttons() -> void:
	_drawers_mod._refresh_weapon_buttons()

func _refresh_build_ui() -> void:
	_drawers_mod._refresh_build_ui()

func _format_stat_effect(stat_id: StringName, lv: int, w: WeaponDefinition) -> String:
	return _drawers_mod._format_stat_effect(stat_id, lv, w)

func open_controls_codex(return_target: Control = null, start_page: int = -1, animate: bool = true) -> void:
	_overlays_mod.open_controls_codex(return_target, start_page, animate)

func _build_controls_panel(root: Control) -> void:
	_overlays_mod._build_controls_panel(root)

func _build_settings_panel(root: Control) -> void:
	_overlays_mod._build_settings_panel(root)

func _make_slider_row(label_txt: String) -> Dictionary:
	return _overlays_mod._make_slider_row(label_txt)

func _sync_settings_widgets() -> void:
	_overlays_mod._sync_settings_widgets()

func _build_hud(root: Control) -> void:
	_hud_mod._build_hud(root)

func _build_training_panel(root: Control) -> void:
	_hud_mod._build_training_panel(root)

func _refresh_training_mode_btns(active_mode: StringName) -> void:
	_hud_mod._refresh_training_mode_btns(active_mode)

func _build_round_result(root: Control) -> void:
	_overlays_mod._build_round_result(root)

func _build_match_result(root: Control) -> void:
	_overlays_mod._build_match_result(root)

func _build_match_loading_overlay(root: Control) -> void:
	_overlays_mod._build_match_loading_overlay(root)

func _build_pause_panel(root: Control) -> void:
	_overlays_mod._build_pause_panel(root)
