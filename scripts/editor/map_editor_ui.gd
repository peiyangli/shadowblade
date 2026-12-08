class_name MapEditorUI
extends CanvasLayer

const MapEditorIcons := preload("res://scripts/editor/map_editor_icons.gd")

## Dark Sumi-e workbench UI for MapEditorScene (Stage 1 + Stage 2).
## Provides Top Bar (with Playtest F5, Dirty indicator, Labels/Grid toggles),
## 4-tab Left Dock (Sculpt with Ramp/Falloff/Terrace, Prefabs, Triggers & Script, Map Settings),
## Right Object Inspector Dock, Collapsible Validation Drawer (with click-to-focus & reachability toggle),
## New-from-Template / Clone-Official-Map modal, Rich Load-Map modal (thumbnails + duplicate/delete),
## Unsaved-Changes Confirmation dialog, and exact Rect-based UI hit testing.

var editor: MapEditorScene

# Root & panels for hit-testing and H-key preview hide
var ui_root: Control
var top_bar: PanelContainer
var context_bar: PanelContainer
var rand_popover: PanelContainer
var scatter_popover: PanelContainer
var btn_rand_popover: Button
var btn_scatter_popover: Button
var left_panel: PanelContainer
var right_panel: PanelContainer
var bot_bar: PanelContainer
var val_drawer: PanelContainer

# Top bar controls
var title_lbl: Label
var btn_close_map: Button
var btn_undo: Button
var btn_redo: Button
var btn_symmetry: Button
var btn_heatmap: Button
var btn_labels: Button
var btn_grid: Button
var btn_fog: Button
var btn_val: Button
var btn_playtest: Button
var btn_save: Button
var status_label: Label
var toast_label: Label

# Left dock controls
var tabs: TabContainer
var brush_buttons: Dictionary = {} # StringName -> Button
var falloff_opt: OptionButton
var surface_option: OptionButton
var radius_slider: HSlider
var radius_val_lbl: Label
var strength_slider: HSlider
var strength_val_lbl: Label
var flatten_h_spin: SpinBox
var flatten_auto_check: CheckBox
var terrace_step_spin: SpinBox
var noise_scale_slider: HSlider
var noise_scale_lbl: Label
var ramp_clamp_check: CheckBox
var min_height_spin: SpinBox
var max_height_spin: SpinBox

var prefab_buttons: Dictionary = {} # StringName -> Button
var prefab_search_edit: LineEdit
var prefab_group_nodes: Array[Dictionary] = [] # { "header": Label, "grid": GridContainer, "items": Array[Dictionary] }
var selected_obj_lbl: Label
var btn_rotate_prefab: Button
var btn_delete_sel: Button
var prefab_snap_opt: OptionButton
var prefab_rot_step_opt: OptionButton
var prefab_yaw_lbl: Label
var prefab_keep_placing_chk: CheckBox
var prefab_cont_chk: CheckBox
var prefab_rand_scale_chk: CheckBox
var prefab_rand_smin_spin: SpinBox
var prefab_rand_smax_spin: SpinBox
var prefab_rand_rot_chk: CheckBox
var prefab_rand_rot_opt: OptionButton
var prefab_reroll_btn: Button
var _syncing_rand_ui: bool = false
var prefab_scatter_chk: CheckBox
var prefab_scatter_rad_spin: SpinBox
var prefab_scatter_dens_spin: SpinBox
var prefab_scatter_space_spin: SpinBox
var prefab_scatter_water_chk: CheckBox
var prefab_scatter_steep_chk: CheckBox
var prefab_scatter_obs_chk: CheckBox
var prefab_scatter_pool_lbl: Label
var prefab_scatter_panel: VBoxContainer
var _syncing_scatter_ui: bool = false
var prefab_recent_row: HBoxContainer
var prefab_recent_hdr: Label
var prefab_hover_lbl: Label
var outliner_summary_lbl: Label
var outliner_list: ItemList
var outliner_tree: Tree
var outliner_search_edit: LineEdit
var outliner_filter_group: String = "all"
var outliner_filter_btns: Dictionary = {} # String -> Button
var _outliner_items: Array[Dictionary] = []
var _syncing_outliner: bool = false

# Right Inspector controls
var insp_title_lbl: Label
var insp_empty_lbl: Label
var insp_body: VBoxContainer
var insp_id_edit: LineEdit
var insp_kind_row: Control
var insp_kind_opt: OptionButton
var _insp_kind_values: Array[StringName] = []
var insp_shape_row: Control
var insp_shape_opt: OptionButton
var insp_pos_x: SpinBox
var insp_pos_z: SpinBox
var insp_size_w: SpinBox
var insp_size_d: SpinBox
var insp_yaw_row: Control
var insp_yaw_spin: SpinBox
var insp_scale_row: Control
var insp_scale_spin: SpinBox
var insp_scaley_spin: SpinBox
var insp_seed_row: Control
var insp_seed_spin: SpinBox
var insp_height_spin: SpinBox
var insp_ramp_low_spin: SpinBox
var insp_ramp_high_spin: SpinBox
var insp_radius_spin: SpinBox
var insp_reflective_chk: CheckBox
var insp_active_chk: CheckBox
var insp_id_row: Control
var insp_size_row: Control
var insp_height_row: Control
var insp_ramp_row: Control
var insp_radius_row: Control
var insp_flags_row: Control
var insp_btn_ground: Button
var insp_btn_pair_col: Button
var insp_rpg_box: VBoxContainer
var insp_rpg_type_lbl: Label
var insp_rpg_name_row: HBoxContainer
var insp_rpg_name_edit: LineEdit
var insp_rpg_dlg_row: HBoxContainer
var insp_rpg_dlg_opt: OptionButton
var _insp_rpg_dlg_ids: Array[StringName] = []
var insp_rpg_act_dlg_row: HBoxContainer
var insp_rpg_act_dlg_opt: OptionButton
var _insp_rpg_act_dlg_ids: Array[StringName] = []
var insp_rpg_done_dlg_row: HBoxContainer
var insp_rpg_done_dlg_opt: OptionButton
var _insp_rpg_done_dlg_ids: Array[StringName] = []
var insp_rpg_skin_row: HBoxContainer
var insp_rpg_skin_opt: OptionButton
var _insp_rpg_skin_ids: Array[StringName] = []
var insp_rpg_quest_row: HBoxContainer
var insp_rpg_quest_opt: OptionButton
var _insp_rpg_quest_ids: Array[StringName] = []
var insp_rpg_move_row: HBoxContainer
var insp_rpg_move_opt: OptionButton
var insp_rpg_patrol_row: HBoxContainer
var insp_rpg_patrol_lbl: Label
var insp_rpg_patrol_pick_btn: Button
var insp_rpg_wait_row: HBoxContainer
var insp_rpg_wait_spin: SpinBox
var insp_rpg_sched_chk: CheckBox
var insp_rpg_sched_row: HBoxContainer
var insp_rpg_sched_start_spin: SpinBox
var insp_rpg_sched_end_spin: SpinBox
var insp_rpg_item_row: HBoxContainer
var insp_rpg_item_opt: OptionButton
var _insp_rpg_item_ids: Array[StringName] = []
var insp_rpg_item_cnt_row: HBoxContainer
var insp_rpg_item_cnt_spin: SpinBox
var insp_rpg_vkind_row: HBoxContainer
var insp_rpg_vkind_opt: OptionButton
var insp_rpg_gather_row: HBoxContainer
var insp_rpg_gather_spin: SpinBox
var insp_rpg_respawn_row: HBoxContainer
var insp_rpg_respawn_spin: SpinBox
var insp_rpg_req_quest_row: HBoxContainer
var insp_rpg_req_quest_opt: OptionButton
var _insp_rpg_req_quest_ids: Array[StringName] = []
var insp_rpg_unlock_wep_row: HBoxContainer
var insp_rpg_unlock_wep_opt: OptionButton
var _insp_rpg_unlock_wep_ids: Array[StringName] = []
var insp_rpg_unlock_gear_row: HBoxContainer
var insp_rpg_unlock_gear_opt: OptionButton
var _insp_rpg_unlock_gear_ids: Array[StringName] = []
var insp_rpg_ilbl_row: HBoxContainer
var insp_rpg_ilbl_edit: LineEdit
var insp_rpg_inspect_row: HBoxContainer
var insp_rpg_inspect_edit: LineEdit
var insp_rpg_req_item_row: HBoxContainer
var insp_rpg_req_item_opt: OptionButton
var _insp_rpg_req_item_ids: Array[StringName] = []
var insp_rpg_req_item_cnt_spin: SpinBox
var insp_rpg_consume_chk: CheckBox
var insp_rpg_rew_item_row: HBoxContainer
var insp_rpg_rew_item_opt: OptionButton
var _insp_rpg_rew_item_ids: Array[StringName] = []
var insp_rpg_rew_item_cnt_spin: SpinBox
var insp_rpg_repeat_chk: CheckBox
var insp_rpg_tag_row: HBoxContainer
var insp_rpg_tag_edit: LineEdit
var insp_rpg_en_wep_row: HBoxContainer
var insp_rpg_en_wep_opt: OptionButton
var _insp_rpg_en_wep_ids: Array[StringName] = []
var insp_rpg_en_tier_row: HBoxContainer
var insp_rpg_en_tier_opt: OptionButton
var insp_rpg_dummy_chk: CheckBox
var insp_rpg_aggro_row: HBoxContainer
var insp_rpg_aggro_spin: SpinBox
var insp_rpg_drop_row: HBoxContainer
var insp_rpg_drop_opt: OptionButton
var _insp_rpg_drop_ids: Array[StringName] = []
var insp_rpg_drop_cnt_spin: SpinBox
var insp_rpg_refill_row: HBoxContainer
var insp_rpg_refill_spin: SpinBox
var insp_rpg_obs_row: HBoxContainer
var insp_rpg_obs_opt: OptionButton
var _insp_rpg_obs_ids: Array[StringName] = []
var insp_rpg_wep_row: HBoxContainer
var insp_rpg_wep_opt: OptionButton
var _insp_rpg_wep_ids: Array[StringName] = []
var insp_rpg_trad_row: HBoxContainer
var insp_rpg_trad_spin: SpinBox
var insp_rpg_lvar_row: HBoxContainer
var insp_rpg_lvar_edit: LineEdit
var insp_rpg_reset_row: HBoxContainer
var insp_rpg_reset_spin: SpinBox
var insp_rpg_bounce_chk: CheckBox
var insp_rpg_reg_sub_row: HBoxContainer
var insp_rpg_reg_sub_edit: LineEdit
var rpg_story_panel: MapEditorRpgPanel
var insp_btn_dup: Button
var insp_btn_del: Button
var _syncing_inspector: bool = false

# Validation drawer controls
var val_summary_lbl: Label
var val_issues_vbox: VBoxContainer
var btn_reach_toggle: Button

# Triggers & Script tab controls
var trigger_list: ItemList
var trig_ev_opt: OptionButton
var trig_zone_opt: OptionButton
var trig_act_opt: OptionButton
var trig_target_opt: OptionButton
var trig_once_chk: CheckBox
var trig_cd_spin: SpinBox
var trig_interval_spin: SpinBox
var trig_telegraph_spin: SpinBox
var trig_wind_deg_spin: SpinBox
var trig_banner_edit: LineEdit
var btn_trig_links: Button
var btn_trig_update: Button
var script_container: VBoxContainer
var btn_script_fold: Button
var script_edit: TextEdit

# Map settings tab controls
var name_edit: LineEdit
var id_edit: LineEdit
var half_w_spin: SpinBox
var half_h_spin: SpinBox
var slope_slider: HSlider
var slope_val_lbl: Label
var water_spin: SpinBox
var theme_opt: OptionButton
var map_mode_opt: OptionButton
var adv_cfg_box: VBoxContainer
var adv_title_edit: LineEdit
var adv_sub_spin: SpinBox
var adv_hour_spin: SpinBox
var adv_daylen_spin: SpinBox
var adv_start_wep_opt: OptionButton
var _adv_start_wep_ids: Array[StringName] = []
var adv_gear_chks: Dictionary = {} # gear_id -> CheckBox
var _syncing_settings: bool = false

# Modals & Welcome Empty State
var welcome_panel: PanelContainer
var load_modal: PanelContainer
var load_cards_vbox: VBoxContainer
var _selected_load_path: String = ""
var _load_card_buttons: Dictionary = {} # path -> Button

var new_modal: PanelContainer
var new_name_edit: LineEdit
var new_id_edit: LineEdit
var new_template_opt: OptionButton
var new_size_box: VBoxContainer
var new_width_spin: SpinBox
var new_depth_spin: SpinBox
var new_cell_size_opt: OptionButton
var new_theme_opt: OptionButton
var new_mode_opt: OptionButton
var new_grid_info_lbl: Label

var unsaved_modal: PanelContainer
var _pending_unsaved_action: StringName = &""
var help_modal: PanelContainer

const INK_BG := Color(0.06, 0.07, 0.09, 0.92)
const INK_BORDER := Color(0.74, 0.62, 0.36, 0.72)
const PAPER_WHITE := Color(0.94, 0.91, 0.85, 1.0)
const GOLD_ACCENT := Color(0.92, 0.78, 0.44, 1.0)
const CRIMSON := Color(0.92, 0.30, 0.26, 1.0)
const WARN_AMBER := Color(0.96, 0.74, 0.28, 1.0)
const JADE_OK := Color(0.42, 0.86, 0.58, 1.0)

func setup(p_editor: MapEditorScene) -> void:
	editor = p_editor
	layer = 10
	_build_layout()

func _make_panel_style(bg: Color = INK_BG, border: Color = INK_BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _make_btn(text: String, min_w: int = 68, min_h: int = 30) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, min_h)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", PAPER_WHITE)
	b.focus_mode = Control.FOCUS_NONE
	return b

func _make_lbl(text: String, size: int = 12, col: Color = PAPER_WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _build_sumie_theme() -> Theme:
	var th := Theme.new()
	var btn_norm := _make_panel_style(Color(0.11, 0.12, 0.15, 0.94), Color(0.50, 0.43, 0.28, 0.65))
	var btn_hover := _make_panel_style(Color(0.17, 0.16, 0.14, 0.98), GOLD_ACCENT)
	var btn_press := _make_panel_style(Color(0.28, 0.18, 0.10, 0.98), Color(1.0, 0.84, 0.38, 1.0))
	btn_press.set_border_width_all(2)
	var btn_dis := _make_panel_style(Color(0.08, 0.08, 0.10, 0.70), Color(0.30, 0.28, 0.25, 0.40))
	for ctrl_type: String in ["Button", "OptionButton"]:
		th.set_stylebox("normal", ctrl_type, btn_norm)
		th.set_stylebox("hover", ctrl_type, btn_hover)
		th.set_stylebox("pressed", ctrl_type, btn_press)
		th.set_stylebox("disabled", ctrl_type, btn_dis)
		th.set_color("font_color", ctrl_type, PAPER_WHITE)
		th.set_color("font_hover_color", ctrl_type, GOLD_ACCENT)
		th.set_color("font_pressed_color", ctrl_type, Color(1.0, 0.92, 0.68, 1.0))
		th.set_color("font_disabled_color", ctrl_type, Color(0.48, 0.48, 0.50, 0.85))
	var edit_bg := _make_panel_style(Color(0.04, 0.05, 0.07, 0.96), Color(0.48, 0.42, 0.30, 0.72))
	var edit_foc := _make_panel_style(Color(0.06, 0.07, 0.10, 0.98), GOLD_ACCENT)
	for etype: String in ["LineEdit", "TextEdit", "ItemList"]:
		th.set_stylebox("normal", etype, edit_bg)
		th.set_stylebox("focus", etype, edit_foc)
		th.set_color("font_color", etype, PAPER_WHITE)
	var tab_sel := _make_panel_style(Color(0.18, 0.15, 0.10, 0.98), GOLD_ACCENT)
	var tab_unsel := _make_panel_style(Color(0.07, 0.08, 0.10, 0.88), Color(0.36, 0.32, 0.24, 0.55))
	var tab_panel := _make_panel_style(Color(0.05, 0.06, 0.08, 0.92), Color(0.45, 0.38, 0.24, 0.55))
	th.set_stylebox("tab_selected", "TabContainer", tab_sel)
	th.set_stylebox("tab_unselected", "TabContainer", tab_unsel)
	th.set_stylebox("tab_hovered", "TabContainer", btn_hover)
	th.set_stylebox("panel", "TabContainer", tab_panel)
	th.set_color("font_selected_color", "TabContainer", GOLD_ACCENT)
	th.set_color("font_unselected_color", "TabContainer", Color(0.76, 0.74, 0.68, 0.92))
	return th

func _make_color_dot_icon(col: Color) -> ImageTexture:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(1, 11):
		for x in range(1, 11):
			var is_border: bool = (x == 1 or x == 10 or y == 1 or y == 10)
			img.set_pixel(x, y, Color(0.95, 0.88, 0.68, 0.85) if is_border else Color(col.r, col.g, col.b, 0.95))
	return ImageTexture.create_from_image(img)

func _build_layout() -> void:
	ui_root = Control.new()
	ui_root.name = "EditorUIRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = _build_sumie_theme()
	add_child(ui_root)

	# 1. Top Toolbar (height 42px)
	top_bar = PanelContainer.new()
	top_bar.name = "TopToolbar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 42
	top_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.08, 0.95)))
	ui_root.add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 5)
	top_bar.add_child(top_hbox)

	title_lbl = _make_lbl("造境 · 地图工坊", 15, GOLD_ACCENT)
	top_hbox.add_child(title_lbl)
	top_hbox.add_child(VSeparator.new())

	var btn_new := _make_btn("新建", 50)
	btn_new.pressed.connect(func() -> void:
		if editor.is_dirty:
			ask_unsaved_confirm(&"new")
		else:
			open_new_modal()
	)
	top_hbox.add_child(btn_new)

	var btn_open := _make_btn("加载", 50)
	btn_open.pressed.connect(func() -> void:
		if editor.is_dirty:
			ask_unsaved_confirm(&"load")
		else:
			open_load_modal()
	)
	top_hbox.add_child(btn_open)

	btn_save = _make_btn("保存 [Ctrl+S]", 88)
	btn_save.pressed.connect(func() -> void: editor.save_current_map())
	top_hbox.add_child(btn_save)

	btn_close_map = _make_btn("关闭", 46)
	btn_close_map.pressed.connect(func() -> void:
		if editor.is_dirty:
			ask_unsaved_confirm(&"close")
		else:
			editor.close_current_map()
	)
	top_hbox.add_child(btn_close_map)

	top_hbox.add_child(VSeparator.new())

	btn_undo = _make_btn("撤销", 48)
	btn_undo.pressed.connect(func() -> void: editor.undo())
	top_hbox.add_child(btn_undo)

	btn_redo = _make_btn("重做", 48)
	btn_redo.pressed.connect(func() -> void: editor.redo())
	top_hbox.add_child(btn_redo)

	top_hbox.add_child(VSeparator.new())

	btn_symmetry = _make_btn("对称: 关", 82)
	btn_symmetry.pressed.connect(func() -> void: editor.cycle_symmetry_mode())
	top_hbox.add_child(btn_symmetry)

	btn_heatmap = _make_btn("热力 [G]", 68)
	btn_heatmap.pressed.connect(func() -> void: editor.toggle_slope_heatmap())
	top_hbox.add_child(btn_heatmap)

	btn_labels = _make_btn("标签: 开", 64)
	btn_labels.pressed.connect(func() -> void: editor.toggle_world_labels())
	top_hbox.add_child(btn_labels)

	btn_grid = _make_btn("网格: 开", 64)
	btn_grid.pressed.connect(func() -> void: editor.toggle_grid_overlay())
	top_hbox.add_child(btn_grid)

	btn_fog = _make_btn("雾效: 开", 64)
	btn_fog.pressed.connect(func() -> void: editor.toggle_editor_fog())
	top_hbox.add_child(btn_fog)

	btn_val = _make_btn("体检", 48)
	btn_val.pressed.connect(func() -> void: editor.run_validation_check(true))
	top_hbox.add_child(btn_val)

	btn_playtest = _make_btn("▶ 试玩 [F5]", 84)
	btn_playtest.add_theme_color_override("font_color", JADE_OK)
	btn_playtest.pressed.connect(func() -> void: editor.request_playtest())
	top_hbox.add_child(btn_playtest)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(spacer)

	toast_label = _make_lbl("", 12, GOLD_ACCENT)
	toast_label.clip_text = true
	toast_label.custom_minimum_size = Vector2(120, 0)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_hbox.add_child(toast_label)

	var btn_help := _make_btn("?", 30)
	btn_help.pressed.connect(func() -> void:
		if help_modal != null:
			help_modal.visible = not help_modal.visible
	)
	top_hbox.add_child(btn_help)

	var exit_label: String = "退出工坊" if (editor.standalone_mode or editor.exit_editor_requested.get_connections().is_empty()) else "返回主菜单"
	var btn_exit := _make_btn(exit_label, 84)
	btn_exit.pressed.connect(func() -> void: editor.request_exit_checked())
	top_hbox.add_child(btn_exit)

	# 1.5 Top Context Tool Strip (snap, continuous, rotation, random transform, ecological scatter)
	_build_context_toolbar(ui_root)

	# 2. Left Dock Panel (width 296px, below context bar)
	left_panel = PanelContainer.new()
	left_panel.name = "LeftDock"
	left_panel.anchor_left = 0.0
	left_panel.anchor_top = 0.0
	left_panel.anchor_right = 0.0
	left_panel.anchor_bottom = 1.0
	left_panel.offset_left = 8
	left_panel.offset_top = 84
	left_panel.offset_right = 304
	left_panel.offset_bottom = -36
	left_panel.add_theme_stylebox_override("panel", _make_panel_style())
	ui_root.add_child(left_panel)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.tab_changed.connect(_on_tab_changed)
	left_panel.add_child(tabs)

	_build_tab_sculpt()
	_build_tab_prefabs()
	_build_tab_triggers()
	_build_tab_rpg()
	_build_tab_settings()

	# 3. Right Object Inspector Panel
	_build_right_inspector(ui_root)

	# 4. Collapsible Validation Drawer (bottom-right)
	_build_validation_drawer(ui_root)

	# 5. Bottom Status Bar
	bot_bar = PanelContainer.new()
	bot_bar.name = "BottomStatusBar"
	bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_bar.offset_top = -30
	bot_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.05, 0.07, 0.94)))
	ui_root.add_child(bot_bar)

	status_label = _make_lbl("WASD/中键平移 | 右键旋转 | 滚轮缩放 | Ctrl+滚轮调半径 | F重置 | G热力 | H纯预览 | F5试玩", 12, PAPER_WHITE)
	bot_bar.add_child(status_label)

	# 6. Welcome Empty State & Modals
	_build_welcome_panel(ui_root)
	_build_new_modal(ui_root)
	_build_load_modal(ui_root)
	_build_unsaved_modal(ui_root)
	_build_help_modal(ui_root)

func _build_tab_sculpt() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "地形画刷"
	tabs.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 7)
	scroll.add_child(vbox)

	vbox.add_child(_make_lbl("雕刻画刷 (1-8切刷 · Shift反转 · Alt吸高)", 12, GOLD_ACCENT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(grid)

	var brushes: Array[Array] = [
		[&"raise", "[1] 隆起山丘"],
		[&"lower", "[2] 陷入沟谷"],
		[&"flatten", "[3] 整平高台"],
		[&"smooth", "[4] 平滑缓坡"],
		[&"ramp", "[5] 两点斜坡"],
		[&"terrace", "[6] 阶梯台地"],
		[&"paint", "[7] 地表涂绘"],
		[&"noise", "[8] 噪声起伏"],
		[&"select", "[V] 点选拖拽"],
	]
	for bspec: Array in brushes:
		var bid: StringName = bspec[0]
		var blbl: String = bspec[1]
		var b := _make_btn(blbl, 128, 34)
		b.icon = MapEditorIcons.get_brush_icon(bid)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("icon_max_width", 20)
		b.add_theme_constant_override("h_separation", 6)
		b.toggle_mode = true
		b.pressed.connect(func() -> void: editor.set_tool_mode(&"sculpt" if bid != &"select" else &"select", bid))
		grid.add_child(b)
		brush_buttons[bid] = b

	# Radius
	var r_row := HBoxContainer.new()
	r_row.add_child(_make_lbl("笔刷半径 ([/])", 12))
	radius_val_lbl = _make_lbl("3.0m", 12, GOLD_ACCENT)
	radius_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	radius_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r_row.add_child(radius_val_lbl)
	vbox.add_child(r_row)

	radius_slider = HSlider.new()
	radius_slider.min_value = 0.8
	radius_slider.max_value = 16.0
	radius_slider.step = 0.1
	radius_slider.value = 3.0
	radius_slider.value_changed.connect(func(v: float) -> void:
		editor.brush_radius = v
		radius_val_lbl.text = "%.1fm" % v
	)
	vbox.add_child(radius_slider)

	# Strength
	var s_row := HBoxContainer.new()
	s_row.add_child(_make_lbl("画刷强度 (Shift+滚轮)", 12))
	strength_val_lbl = _make_lbl("0.35", 12, GOLD_ACCENT)
	strength_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strength_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s_row.add_child(strength_val_lbl)
	vbox.add_child(s_row)

	strength_slider = HSlider.new()
	strength_slider.min_value = 0.05
	strength_slider.max_value = 1.5
	strength_slider.step = 0.05
	strength_slider.value = 0.35
	strength_slider.value_changed.connect(func(v: float) -> void:
		editor.brush_strength = v
		strength_val_lbl.text = "%.2f" % v
	)
	vbox.add_child(strength_slider)

	# Falloff curve
	var fo_row := HBoxContainer.new()
	fo_row.add_child(_make_lbl("衰减曲线", 12))
	falloff_opt = OptionButton.new()
	falloff_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	falloff_opt.add_icon_item(MapEditorIcons.get_falloff_icon(TerrainHeightfield.FALLOFF_SMOOTH), "平滑 (Smooth)", 0)
	falloff_opt.add_icon_item(MapEditorIcons.get_falloff_icon(TerrainHeightfield.FALLOFF_GAUSSIAN), "高斯 (Gaussian)", 1)
	falloff_opt.add_icon_item(MapEditorIcons.get_falloff_icon(TerrainHeightfield.FALLOFF_LINEAR), "线性 (Linear)", 2)
	falloff_opt.add_icon_item(MapEditorIcons.get_falloff_icon(TerrainHeightfield.FALLOFF_FLAT), "平顶 (Flat)", 3)
	falloff_opt.item_selected.connect(func(idx: int) -> void:
		var curves: Array[StringName] = [TerrainHeightfield.FALLOFF_SMOOTH, TerrainHeightfield.FALLOFF_GAUSSIAN, TerrainHeightfield.FALLOFF_LINEAR, TerrainHeightfield.FALLOFF_FLAT]
		editor.brush_falloff = curves[clampi(idx, 0, curves.size() - 1)]
	)
	fo_row.add_child(falloff_opt)
	vbox.add_child(fo_row)

	# Flatten target height
	var fh_row := HBoxContainer.new()
	fh_row.add_child(_make_lbl("整平目标高 (m)", 12))
	flatten_h_spin = SpinBox.new()
	flatten_h_spin.min_value = -4.0
	flatten_h_spin.max_value = 8.0
	flatten_h_spin.step = 0.25
	flatten_h_spin.value = 2.0
	flatten_h_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flatten_h_spin.value_changed.connect(func(v: float) -> void: editor.flatten_target_height = v)
	fh_row.add_child(flatten_h_spin)
	vbox.add_child(fh_row)

	flatten_auto_check = CheckBox.new()
	flatten_auto_check.text = "整平落笔自动吸高 (按当前点拉平)"
	flatten_auto_check.button_pressed = true
	flatten_auto_check.add_theme_font_size_override("font_size", 11)
	flatten_auto_check.toggled.connect(func(on: bool) -> void: editor.flatten_auto_pick = on)
	vbox.add_child(flatten_auto_check)

	# Terrace step height
	var ts_row := HBoxContainer.new()
	ts_row.add_child(_make_lbl("台地阶高 (m)", 12))
	terrace_step_spin = SpinBox.new()
	terrace_step_spin.min_value = 0.5
	terrace_step_spin.max_value = 4.0
	terrace_step_spin.step = 0.25
	terrace_step_spin.value = 1.5
	terrace_step_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	terrace_step_spin.value_changed.connect(func(v: float) -> void: editor.terrace_step_height = v)
	ts_row.add_child(terrace_step_spin)
	vbox.add_child(ts_row)

	ramp_clamp_check = CheckBox.new()
	ramp_clamp_check.text = "两点斜坡自动限坡 (保证可通行)"
	ramp_clamp_check.button_pressed = true
	ramp_clamp_check.add_theme_font_size_override("font_size", 11)
	ramp_clamp_check.toggled.connect(func(on: bool) -> void: editor.ramp_clamp_slope = on)
	vbox.add_child(ramp_clamp_check)

	# Surface material selector
	var sf_row := HBoxContainer.new()
	sf_row.add_child(_make_lbl("涂绘地表", 12))
	surface_option = OptionButton.new()
	surface_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surface_option.add_icon_item(MapEditorIcons.get_surface_swatch_icon(TerrainHeightfield.SURFACE_STONE), "石板 (标准)", TerrainHeightfield.SURFACE_STONE)
	surface_option.add_icon_item(MapEditorIcons.get_surface_swatch_icon(TerrainHeightfield.SURFACE_GRASS), "草地", TerrainHeightfield.SURFACE_GRASS)
	surface_option.add_icon_item(MapEditorIcons.get_surface_swatch_icon(TerrainHeightfield.SURFACE_DIRT), "泥土", TerrainHeightfield.SURFACE_DIRT)
	surface_option.add_icon_item(MapEditorIcons.get_surface_swatch_icon(TerrainHeightfield.SURFACE_ICE), "冰面 (滑行)", TerrainHeightfield.SURFACE_ICE)
	surface_option.add_icon_item(MapEditorIcons.get_surface_swatch_icon(TerrainHeightfield.SURFACE_SHALLOW_WATER), "浅水河床", TerrainHeightfield.SURFACE_SHALLOW_WATER)
	surface_option.add_icon_item(MapEditorIcons.get_surface_swatch_icon(TerrainHeightfield.SURFACE_WOOD), "木栈道", TerrainHeightfield.SURFACE_WOOD)
	surface_option.item_selected.connect(func(idx: int) -> void:
		editor.paint_surface_id = surface_option.get_item_id(idx)
	)
	sf_row.add_child(surface_option)
	vbox.add_child(sf_row)

	# Noise frequency slider
	var ns_row := HBoxContainer.new()
	ns_row.add_child(_make_lbl("噪声频率", 12))
	noise_scale_lbl = _make_lbl("0.22", 12, GOLD_ACCENT)
	noise_scale_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	noise_scale_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ns_row.add_child(noise_scale_lbl)
	vbox.add_child(ns_row)

	noise_scale_slider = HSlider.new()
	noise_scale_slider.min_value = 0.05
	noise_scale_slider.max_value = 0.80
	noise_scale_slider.step = 0.01
	noise_scale_slider.value = 0.22
	noise_scale_slider.value_changed.connect(func(v: float) -> void:
		editor.noise_scale = v
		noise_scale_lbl.text = "%.2f" % v
	)
	vbox.add_child(noise_scale_slider)

	vbox.add_child(HSeparator.new())
	vbox.add_child(_make_lbl("快捷地形工具", 12, GOLD_ACCENT))
	var tool_row := HBoxContainer.new()
	tool_row.add_theme_constant_override("separation", 6)
	var btn_auto_paint := _make_btn("按坡度自动涂绘", 126, 30)
	btn_auto_paint.icon = MapEditorIcons.get_brush_icon(&"auto_paint")
	btn_auto_paint.add_theme_constant_override("icon_max_width", 18)
	btn_auto_paint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_auto_paint.pressed.connect(func() -> void: editor.run_auto_paint_terrain())
	tool_row.add_child(btn_auto_paint)

	var btn_reset_flat := _make_btn("重置平地", 92, 30)
	btn_reset_flat.icon = MapEditorIcons.get_brush_icon(&"reset_flat")
	btn_reset_flat.add_theme_constant_override("icon_max_width", 18)
	btn_reset_flat.pressed.connect(func() -> void: editor.reset_terrain_flat())
	tool_row.add_child(btn_reset_flat)
	vbox.add_child(tool_row)

## Top Context Tool Strip (y=43..80) + Popovers for Random Transform & Ecological Scatter Brush.
func _build_context_toolbar(root: Control) -> void:
	context_bar = PanelContainer.new()
	context_bar.name = "ContextToolBar"
	context_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	context_bar.offset_top = 43
	context_bar.offset_bottom = 80
	context_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.075, 0.10, 0.94), Color(0.58, 0.48, 0.28, 0.60)))
	root.add_child(context_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	context_bar.add_child(hbox)

	# 1. Grid Snap
	hbox.add_child(_make_lbl("吸附", 11, GOLD_ACCENT))
	prefab_snap_opt = OptionButton.new()
	prefab_snap_opt.focus_mode = Control.FOCUS_NONE
	prefab_snap_opt.custom_minimum_size = Vector2(68, 24)
	var snap_steps: Array[Array] = [["关", 0.0], ["0.25m", 0.25], ["0.5m", 0.5], ["1.0m", 1.0], ["2.0m", 2.0]]
	for si in range(snap_steps.size()):
		prefab_snap_opt.add_item(String(snap_steps[si][0]), si)
		prefab_snap_opt.set_item_metadata(si, float(snap_steps[si][1]))
	prefab_snap_opt.select(2)
	prefab_snap_opt.item_selected.connect(func(idx: int) -> void:
		editor.set_placement_snap_step(float(prefab_snap_opt.get_item_metadata(idx)))
	)
	hbox.add_child(prefab_snap_opt)
	hbox.add_child(VSeparator.new())

	# 2. Continuous & Drag-Paint toggles
	prefab_keep_placing_chk = CheckBox.new()
	prefab_keep_placing_chk.text = "连续"
	prefab_keep_placing_chk.focus_mode = Control.FOCUS_NONE
	prefab_keep_placing_chk.tooltip_text = "勾选：放完继续放置；取消：放完1个自动回点选（按住Shift可临时连放）"
	prefab_keep_placing_chk.toggled.connect(func(on: bool) -> void: editor.set_keep_placing_after_place(on))
	hbox.add_child(prefab_keep_placing_chk)

	prefab_cont_chk = CheckBox.new()
	prefab_cont_chk.text = "拖拽"
	prefab_cont_chk.focus_mode = Control.FOCUS_NONE
	prefab_cont_chk.disabled = true
	prefab_cont_chk.tooltip_text = "开启「连续」后可用：按住左键拖拽成排铺设"
	prefab_cont_chk.toggled.connect(func(on: bool) -> void: editor.set_continuous_place_enabled(on))
	hbox.add_child(prefab_cont_chk)
	hbox.add_child(VSeparator.new())

	# 3. High-precision rotation controls
	hbox.add_child(_make_lbl("旋转", 11, GOLD_ACCENT))
	prefab_rot_step_opt = OptionButton.new()
	prefab_rot_step_opt.focus_mode = Control.FOCUS_NONE
	prefab_rot_step_opt.custom_minimum_size = Vector2(72, 24)
	var rot_steps: Array[Array] = [["90°", 90.0], ["45°", 45.0], ["15°", 15.0], ["5°", 5.0], ["1°", 1.0]]
	for ri in range(rot_steps.size()):
		prefab_rot_step_opt.add_item(String(rot_steps[ri][0]), ri)
		prefab_rot_step_opt.set_item_metadata(ri, float(rot_steps[ri][1]))
	prefab_rot_step_opt.select(1)
	prefab_rot_step_opt.item_selected.connect(func(idx: int) -> void:
		editor.set_rotation_step_deg(float(prefab_rot_step_opt.get_item_metadata(idx)))
	)
	hbox.add_child(prefab_rot_step_opt)

	var btn_rot_ccw := _make_btn("↺", 28, 24)
	btn_rot_ccw.tooltip_text = "逆时针旋转 [Shift+R]"
	btn_rot_ccw.pressed.connect(func() -> void: editor.rotate_placement(-1.0))
	hbox.add_child(btn_rot_ccw)

	prefab_yaw_lbl = _make_lbl("0°", 12, GOLD_ACCENT)
	prefab_yaw_lbl.custom_minimum_size = Vector2(34, 0)
	prefab_yaw_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hbox.add_child(prefab_yaw_lbl)

	btn_rotate_prefab = _make_btn("↻", 28, 24)
	btn_rotate_prefab.tooltip_text = "顺时针旋转 [R]"
	btn_rotate_prefab.pressed.connect(func() -> void: editor.rotate_placement(1.0))
	hbox.add_child(btn_rotate_prefab)
	hbox.add_child(VSeparator.new())

	# 4. Random Transform popover trigger + quick reroll
	btn_rand_popover = _make_btn("随机变换 ▾", 92, 24)
	btn_rand_popover.toggle_mode = true
	btn_rand_popover.tooltip_text = "配置植被/石头/造景的随机大小范围与随机方向"
	btn_rand_popover.toggled.connect(func(on: bool) -> void:
		if rand_popover != null:
			rand_popover.visible = on
		if on and scatter_popover != null:
			scatter_popover.visible = false
			if btn_scatter_popover != null:
				btn_scatter_popover.set_pressed_no_signal(false)
	)
	hbox.add_child(btn_rand_popover)

	prefab_reroll_btn = _make_btn("重随[T]", 56, 24)
	prefab_reroll_btn.pressed.connect(func() -> void:
		editor.roll_next_placement_variation()
		set_toast("已重随预览变化 (%.0f° · %.2f×)" % [editor.get_effective_placement_yaw_deg(), editor._pending_scale_xz])
	)
	hbox.add_child(prefab_reroll_btn)
	hbox.add_child(VSeparator.new())

	# 5. Ecological Scatter Brush quick toggle + popover trigger
	prefab_scatter_chk = CheckBox.new()
	prefab_scatter_chk.text = "散布刷"
	prefab_scatter_chk.focus_mode = Control.FOCUS_NONE
	prefab_scatter_chk.tooltip_text = "开启生态范围散布画刷：左键撒播，Shift+左键范围擦除，[/]调半径"
	prefab_scatter_chk.toggled.connect(func(on: bool) -> void:
		if not _syncing_scatter_ui:
			editor.set_scatter_enabled(on)
	)
	hbox.add_child(prefab_scatter_chk)

	btn_scatter_popover = _make_btn("散布参数 ▾", 94, 24)
	btn_scatter_popover.toggle_mode = true
	btn_scatter_popover.tooltip_text = "配置散布半径、密度、最小间距、环境避让与混合池"
	btn_scatter_popover.toggled.connect(func(on: bool) -> void:
		if scatter_popover != null:
			scatter_popover.visible = on
		if on and rand_popover != null:
			rand_popover.visible = false
			if btn_rand_popover != null:
				btn_rand_popover.set_pressed_no_signal(false)
	)
	hbox.add_child(btn_scatter_popover)

	var ctx_spacer := Control.new()
	ctx_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(ctx_spacer)

	selected_obj_lbl = _make_lbl("未选中 (V点选 · Alt吸管)", 11, Color(0.75, 0.78, 0.84))
	selected_obj_lbl.clip_text = true
	selected_obj_lbl.custom_minimum_size = Vector2(120, 0)
	selected_obj_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hbox.add_child(selected_obj_lbl)

	btn_delete_sel = _make_btn("删除[Del]", 70, 24)
	btn_delete_sel.add_theme_color_override("font_color", CRIMSON)
	btn_delete_sel.pressed.connect(func() -> void: editor.delete_selected_object())
	hbox.add_child(btn_delete_sel)

	# --- Popover A: Random Transform Settings ---
	rand_popover = PanelContainer.new()
	rand_popover.name = "RandomTransformPopover"
	rand_popover.visible = false
	rand_popover.anchor_left = 0.0
	rand_popover.anchor_top = 0.0
	rand_popover.offset_left = 430
	rand_popover.offset_top = 82
	rand_popover.offset_right = 720
	rand_popover.offset_bottom = 176
	rand_popover.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.095, 0.97), GOLD_ACCENT))
	root.add_child(rand_popover)

	var rpv := VBoxContainer.new()
	rpv.add_theme_constant_override("separation", 6)
	rand_popover.add_child(rpv)

	var rand_s_row := HBoxContainer.new()
	rand_s_row.add_theme_constant_override("separation", 4)
	prefab_rand_scale_chk = CheckBox.new()
	prefab_rand_scale_chk.text = "随机大小"
	prefab_rand_scale_chk.focus_mode = Control.FOCUS_NONE
	prefab_rand_smin_spin = _make_spin(0.30, 3.00, 0.05, "")
	prefab_rand_smin_spin.value = 0.75
	prefab_rand_smin_spin.custom_minimum_size = Vector2(72, 24)
	prefab_rand_smax_spin = _make_spin(0.30, 3.50, 0.05, "")
	prefab_rand_smax_spin.value = 1.35
	prefab_rand_smax_spin.custom_minimum_size = Vector2(72, 24)
	var apply_rand_scale := func() -> void:
		if _syncing_rand_ui:
			return
		editor.set_random_scale_params(prefab_rand_scale_chk.button_pressed, prefab_rand_smin_spin.value, prefab_rand_smax_spin.value)
	prefab_rand_scale_chk.toggled.connect(func(_on: bool) -> void: apply_rand_scale.call())
	prefab_rand_smin_spin.value_changed.connect(func(_v: float) -> void: apply_rand_scale.call())
	prefab_rand_smax_spin.value_changed.connect(func(_v: float) -> void: apply_rand_scale.call())
	rand_s_row.add_child(prefab_rand_scale_chk)
	rand_s_row.add_child(prefab_rand_smin_spin)
	rand_s_row.add_child(_make_lbl("~", 11, Color(0.75, 0.75, 0.78)))
	rand_s_row.add_child(prefab_rand_smax_spin)
	rpv.add_child(rand_s_row)

	var rand_r_row := HBoxContainer.new()
	rand_r_row.add_theme_constant_override("separation", 4)
	prefab_rand_rot_chk = CheckBox.new()
	prefab_rand_rot_chk.text = "随机方向"
	prefab_rand_rot_chk.focus_mode = Control.FOCUS_NONE
	prefab_rand_rot_opt = OptionButton.new()
	prefab_rand_rot_opt.focus_mode = Control.FOCUS_NONE
	prefab_rand_rot_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prefab_rand_rot_opt.add_item("全向 360°", 0)
	prefab_rand_rot_opt.set_item_metadata(0, &"full_360")
	prefab_rand_rot_opt.add_item("按步进随机", 1)
	prefab_rand_rot_opt.set_item_metadata(1, &"step_snap")
	prefab_rand_rot_opt.add_item("±30° 微偏", 2)
	prefab_rand_rot_opt.set_item_metadata(2, &"jitter_30")
	var apply_rand_rot := func() -> void:
		if _syncing_rand_ui:
			return
		var md: StringName = prefab_rand_rot_opt.get_item_metadata(prefab_rand_rot_opt.selected) as StringName
		editor.set_random_rot_params(prefab_rand_rot_chk.button_pressed, md)
	prefab_rand_rot_chk.toggled.connect(func(_on: bool) -> void: apply_rand_rot.call())
	prefab_rand_rot_opt.item_selected.connect(func(_i: int) -> void: apply_rand_rot.call())
	rand_r_row.add_child(prefab_rand_rot_chk)
	rand_r_row.add_child(prefab_rand_rot_opt)
	rpv.add_child(rand_r_row)

	# --- Popover B: Ecological Scatter Settings ---
	scatter_popover = PanelContainer.new()
	scatter_popover.name = "ScatterBrushPopover"
	scatter_popover.visible = false
	scatter_popover.anchor_left = 0.0
	scatter_popover.anchor_top = 0.0
	scatter_popover.offset_left = 590
	scatter_popover.offset_top = 82
	scatter_popover.offset_right = 900
	scatter_popover.offset_bottom = 224
	scatter_popover.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.095, 0.97), JADE_OK))
	root.add_child(scatter_popover)

	prefab_scatter_panel = VBoxContainer.new()
	prefab_scatter_panel.add_theme_constant_override("separation", 6)
	scatter_popover.add_child(prefab_scatter_panel)

	var sc_top := HBoxContainer.new()
	sc_top.add_child(_make_lbl("生态散布画刷 (左键撒播 · Shift擦除)", 11, JADE_OK))
	prefab_scatter_pool_lbl = _make_lbl("单款撒播", 11, GOLD_ACCENT)
	prefab_scatter_pool_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prefab_scatter_pool_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sc_top.add_child(prefab_scatter_pool_lbl)
	prefab_scatter_panel.add_child(sc_top)

	var apply_scatter := func() -> void:
		if _syncing_scatter_ui:
			return
		editor.set_scatter_params(
			prefab_scatter_rad_spin.value,
			int(prefab_scatter_dens_spin.value),
			prefab_scatter_space_spin.value,
			prefab_scatter_water_chk.button_pressed,
			prefab_scatter_steep_chk.button_pressed,
			prefab_scatter_obs_chk.button_pressed
		)
	var sc_num_row := HBoxContainer.new()
	sc_num_row.add_theme_constant_override("separation", 4)
	prefab_scatter_rad_spin = _make_spin(1.5, 48.0, 0.5, "半")
	prefab_scatter_rad_spin.value = 5.0
	prefab_scatter_dens_spin = _make_spin(1.0, 24.0, 1.0, "密")
	prefab_scatter_dens_spin.value = 5.0
	prefab_scatter_space_spin = _make_spin(0.4, 12.0, 0.2, "距")
	prefab_scatter_space_spin.value = 1.6
	prefab_scatter_rad_spin.value_changed.connect(func(_v: float) -> void: apply_scatter.call())
	prefab_scatter_dens_spin.value_changed.connect(func(_v: float) -> void: apply_scatter.call())
	prefab_scatter_space_spin.value_changed.connect(func(_v: float) -> void: apply_scatter.call())
	sc_num_row.add_child(prefab_scatter_rad_spin)
	sc_num_row.add_child(prefab_scatter_dens_spin)
	sc_num_row.add_child(prefab_scatter_space_spin)
	prefab_scatter_panel.add_child(sc_num_row)

	var sc_flt_row := HBoxContainer.new()
	sc_flt_row.add_theme_constant_override("separation", 8)
	prefab_scatter_water_chk = CheckBox.new(); prefab_scatter_water_chk.text = "避水"; prefab_scatter_water_chk.button_pressed = true; prefab_scatter_water_chk.focus_mode = Control.FOCUS_NONE
	prefab_scatter_steep_chk = CheckBox.new(); prefab_scatter_steep_chk.text = "避陡坡"; prefab_scatter_steep_chk.button_pressed = true; prefab_scatter_steep_chk.focus_mode = Control.FOCUS_NONE
	prefab_scatter_obs_chk = CheckBox.new(); prefab_scatter_obs_chk.text = "避障碍"; prefab_scatter_obs_chk.button_pressed = true; prefab_scatter_obs_chk.focus_mode = Control.FOCUS_NONE
	prefab_scatter_water_chk.toggled.connect(func(_on: bool) -> void: apply_scatter.call())
	prefab_scatter_steep_chk.toggled.connect(func(_on: bool) -> void: apply_scatter.call())
	prefab_scatter_obs_chk.toggled.connect(func(_on: bool) -> void: apply_scatter.call())
	sc_flt_row.add_child(prefab_scatter_water_chk)
	sc_flt_row.add_child(prefab_scatter_steep_chk)
	sc_flt_row.add_child(prefab_scatter_obs_chk)
	prefab_scatter_panel.add_child(sc_flt_row)

	var sc_pool_row := HBoxContainer.new()
	sc_pool_row.add_theme_constant_override("separation", 6)
	var btn_add_pool := _make_btn("+当前加入混合池", 134, 24)
	btn_add_pool.pressed.connect(func() -> void: editor.toggle_scatter_pool_prefab(editor.active_prefab_id))
	var btn_clr_pool := _make_btn("清空混合池", 134, 24)
	btn_clr_pool.pressed.connect(func() -> void: editor.clear_scatter_pool())
	sc_pool_row.add_child(btn_add_pool)
	sc_pool_row.add_child(btn_clr_pool)
	prefab_scatter_panel.add_child(sc_pool_row)

func _build_tab_prefabs() -> void:
	var tab_root := VBoxContainer.new()
	tab_root.name = "预置物体"
	tab_root.add_theme_constant_override("separation", 5)
	tabs.add_child(tab_root)

	# Search + Expand/Collapse All row
	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 4)
	prefab_search_edit = LineEdit.new()
	prefab_search_edit.placeholder_text = "搜索资产 (鸟居/松/石/反光)..."
	prefab_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prefab_search_edit.text_changed.connect(_filter_prefabs)
	search_row.add_child(prefab_search_edit)

	var btn_exp_all := _make_btn("展", 26, 26)
	btn_exp_all.tooltip_text = "展开全部分类"
	btn_exp_all.pressed.connect(func() -> void: set_all_prefab_groups_collapsed(false))
	search_row.add_child(btn_exp_all)

	var btn_col_all := _make_btn("折", 26, 26)
	btn_col_all.tooltip_text = "折叠全部分类"
	btn_col_all.pressed.connect(func() -> void: set_all_prefab_groups_collapsed(true))
	search_row.add_child(btn_col_all)
	tab_root.add_child(search_row)

	# Recently used prefabs strip
	prefab_recent_hdr = _make_lbl("最近使用", 11, Color(0.78, 0.74, 0.62))
	prefab_recent_hdr.visible = false
	tab_root.add_child(prefab_recent_hdr)
	prefab_recent_row = HBoxContainer.new()
	prefab_recent_row.add_theme_constant_override("separation", 4)
	prefab_recent_row.visible = false
	tab_root.add_child(prefab_recent_row)

	# Scrollable collapsible 6-column icon-only asset palette
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_root.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	scroll.add_child(vbox)

	var categories: Array[Array] = [
		[&"obstacle", "碰撞障碍与隐形碰撞", false],
		[&"structure", "地形结构", false],
		[&"stealth", "潜行与植物", false],
		[&"architecture", "和风建筑 (无碰撞)", false],
		[&"vegetation", "树木与自然植被", true],
		[&"rock", "山石与枯山水", true],
		[&"decor", "民俗与市井小品", true],
		[&"ambient", "氛围微交互", true],
		[&"logic", "逻辑触发区", true],
		[&"anchor", "核心与多人锚点", true],
		[&"rpg", "RPG 冒险实体", false],
	]
	prefab_group_nodes.clear()
	var all_prefabs: Array[Dictionary] = MapPrefabCatalog.get_prefabs()
	for cat_spec: Array in categories:
		var cat_id: StringName = cat_spec[0]
		var cat_title: String = cat_spec[1]
		var init_collapsed: bool = bool(cat_spec[2])
		var grp_items: Array[Dictionary] = []

		var hdr_btn := _make_btn("", 240, 24)
		hdr_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		hdr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr_btn.add_theme_color_override("font_color", GOLD_ACCENT)
		vbox.add_child(hdr_btn)

		var grid := GridContainer.new()
		grid.columns = 6
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		grid.visible = not init_collapsed
		vbox.add_child(grid)

		for p: Dictionary in all_prefabs:
			if p.get("category", &"") != cat_id:
				continue
			var pid: StringName = p["id"]
			var lbl_s: String = String(p["label"])
			var sz_p: Vector2 = p.get("size", Vector2(1.5, 1.5))
			var desc_s: String = String(p.get("desc", ""))
			var b := _make_btn("", 40, 40)
			b.toggle_mode = true
			b.icon = MapEditorIcons.get_prefab_tile_icon(pid, p.get("color", GOLD_ACCENT), 28)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var tip_parts: PackedStringArray = PackedStringArray([
				"%s  (%.1fm × %.1fm)" % [lbl_s, sz_p.x, sz_p.y]
			])
			if p.has("reflective"):
				tip_parts.append("特性: %s" % ("反光弹射" if bool(p["reflective"]) else "吸收飞镖"))
			if not desc_s.is_empty():
				tip_parts.append(desc_s)
			b.tooltip_text = "\n".join(tip_parts)
			var hover_info: String = "%s (%.1f×%.1fm) — %s" % [lbl_s, sz_p.x, sz_p.y, desc_s]
			b.mouse_entered.connect(func() -> void:
				if prefab_hover_lbl != null:
					prefab_hover_lbl.text = hover_info
			)
			b.pressed.connect(func() -> void:
				editor.set_prefab_placement(pid)
				if prefab_hover_lbl != null:
					prefab_hover_lbl.text = hover_info
			)
			grid.add_child(b)
			prefab_buttons[pid] = b
			grp_items.append({
				"btn": b,
				"label": lbl_s.to_lower(),
				"id": String(pid).to_lower(),
				"desc": desc_s.to_lower(),
			})

		var grp_entry: Dictionary = {
			"header": hdr_btn,
			"grid": grid,
			"items": grp_items,
			"cat_id": cat_id,
			"title": cat_title,
			"collapsed": init_collapsed,
		}
		hdr_btn.text = "%s %s (%d)" % ["▸" if init_collapsed else "▾", cat_title, grp_items.size()]
		hdr_btn.pressed.connect(func() -> void:
			grp_entry["collapsed"] = not bool(grp_entry["collapsed"])
			var col_now: bool = bool(grp_entry["collapsed"])
			hdr_btn.text = "%s %s (%d)" % ["▸" if col_now else "▾", cat_title, grp_items.size()]
			grid.visible = not col_now
		)
		prefab_group_nodes.append(grp_entry)

	# Fixed bottom hover/active asset readout bar
	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.05, 0.07, 0.96), Color(0.55, 0.46, 0.28, 0.55)))
	prefab_hover_lbl = _make_lbl("悬停图标查看资产名称与属性 (6列紧凑宫格)", 11, Color(0.86, 0.84, 0.78))
	prefab_hover_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prefab_hover_lbl.custom_minimum_size = Vector2(0, 34)
	info_panel.add_child(prefab_hover_lbl)
	tab_root.add_child(info_panel)

func set_all_prefab_groups_collapsed(collapsed: bool) -> void:
	for grp: Dictionary in prefab_group_nodes:
		grp["collapsed"] = collapsed
		var hdr_btn := grp["header"] as Button
		var grid := grp["grid"] as Control
		var title_s: String = String(grp.get("title", ""))
		var cnt: int = (grp["items"] as Array).size()
		if hdr_btn != null:
			hdr_btn.text = "%s %s (%d)" % ["▸" if collapsed else "▾", title_s, cnt]
		if grid != null and hdr_btn != null and hdr_btn.visible:
			grid.visible = not collapsed

func _filter_prefabs(query: String) -> void:
	var q: String = query.strip_edges().to_lower()
	for grp: Dictionary in prefab_group_nodes:
		var any_vis: bool = false
		var vis_cnt: int = 0
		for it: Dictionary in grp["items"]:
			var match_ok: bool = (
				q.is_empty()
				or (String(it["label"]).find(q) >= 0)
				or (String(it["id"]).find(q) >= 0)
				or (String(it.get("desc", "")).find(q) >= 0)
			)
			(it["btn"] as Button).visible = match_ok
			if match_ok:
				any_vis = true
				vis_cnt += 1
		var hdr_btn := grp["header"] as Button
		var grid := grp["grid"] as Control
		hdr_btn.visible = any_vis
		if q.is_empty():
			var col_state: bool = bool(grp.get("collapsed", false))
			hdr_btn.text = "%s %s (%d)" % ["▸" if col_state else "▾", String(grp.get("title", "")), (grp["items"] as Array).size()]
			grid.visible = any_vis and not col_state
		else:
			hdr_btn.text = "▾ %s (%d)" % [String(grp.get("title", "")), vis_cnt]
			grid.visible = any_vis

func _build_tab_triggers() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "触发/脚本"
	tabs.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(vbox)

	var top_t := HBoxContainer.new()
	var t_lbl := _make_lbl("L1 可视化触发器 (60Hz)", 12, GOLD_ACCENT)
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_t.add_child(t_lbl)
	btn_trig_links = _make_btn("3D连线: 开", 78, 24)
	btn_trig_links.pressed.connect(func() -> void: editor.toggle_trigger_links())
	top_t.add_child(btn_trig_links)
	vbox.add_child(top_t)

	trigger_list = ItemList.new()
	trigger_list.custom_minimum_size = Vector2(0, 102)
	trigger_list.item_selected.connect(_on_trigger_list_selected)
	vbox.add_child(trigger_list)

	var ev_row := HBoxContainer.new()
	ev_row.add_child(_make_lbl("事件", 12))
	trig_ev_opt = OptionButton.new()
	trig_ev_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trig_ev_opt.add_item("进入触发区", 0)
	trig_ev_opt.add_item("离开触发区", 1)
	trig_ev_opt.add_item("回合开始", 2)
	trig_ev_opt.add_item("周期触发", 3)
	trig_ev_opt.add_item("角色阵亡", 4)
	trig_ev_opt.add_item("障子破门", 5)
	trig_ev_opt.add_item("击响铜锣靶 (RPG)", 6)
	trig_ev_opt.add_item("变量变化 (RPG)", 7)
	ev_row.add_child(trig_ev_opt)
	vbox.add_child(ev_row)

	var z_row := HBoxContainer.new()
	z_row.add_child(_make_lbl("触发区", 12))
	trig_zone_opt = OptionButton.new()
	trig_zone_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_row.add_child(trig_zone_opt)
	vbox.add_child(z_row)

	var a_row := HBoxContainer.new()
	a_row.add_child(_make_lbl("动作", 12))
	trig_act_opt = OptionButton.new()
	trig_act_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trig_act_opt.add_item("关闭障碍/石闸", 0)
	trig_act_opt.add_item("开启障碍/石闸", 1)
	trig_act_opt.add_item("预警致命机关", 2)
	trig_act_opt.add_item("开启定向强风", 3)
	trig_act_opt.add_item("关闭强风", 4)
	trig_act_opt.add_item("弹出战报字幕", 5)
	trig_act_opt.add_item("传送至触发区", 6)
	trig_act_opt.add_item("刷新残月降符", 7)
	trig_act_opt.add_item("触发器变量 +1 (RPG)", 8)
	a_row.add_child(trig_act_opt)
	vbox.add_child(a_row)

	var t_row := HBoxContainer.new()
	t_row.add_child(_make_lbl("目标ID", 12))
	trig_target_opt = OptionButton.new()
	trig_target_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_row.add_child(trig_target_opt)
	vbox.add_child(t_row)

	# Trigger timing & behavior params
	var opt_row1 := HBoxContainer.new()
	trig_once_chk = CheckBox.new()
	trig_once_chk.text = "仅触发一次"
	trig_once_chk.focus_mode = Control.FOCUS_NONE
	opt_row1.add_child(trig_once_chk)
	trig_cd_spin = _make_spin(0.0, 30.0, 0.5, "冷却 ")
	trig_cd_spin.suffix = "s"
	trig_cd_spin.value = 0.5
	opt_row1.add_child(trig_cd_spin)
	vbox.add_child(opt_row1)

	var opt_row2 := HBoxContainer.new()
	trig_interval_spin = _make_spin(0.5, 30.0, 0.5, "周期 ")
	trig_interval_spin.suffix = "s"
	trig_interval_spin.value = 3.0
	opt_row2.add_child(trig_interval_spin)
	trig_telegraph_spin = _make_spin(0.5, 5.0, 0.25, "预警 ")
	trig_telegraph_spin.suffix = "s"
	trig_telegraph_spin.value = 1.5
	opt_row2.add_child(trig_telegraph_spin)
	vbox.add_child(opt_row2)

	var opt_row3 := HBoxContainer.new()
	trig_wind_deg_spin = _make_spin(0.0, 360.0, 15.0, "风角 ")
	trig_wind_deg_spin.suffix = "°"
	trig_wind_deg_spin.value = 90.0
	opt_row3.add_child(trig_wind_deg_spin)
	trig_banner_edit = LineEdit.new()
	trig_banner_edit.text = "机关已触发！"
	trig_banner_edit.placeholder_text = "字幕/提示文本"
	trig_banner_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_row3.add_child(trig_banner_edit)
	vbox.add_child(opt_row3)

	var btn_row := HBoxContainer.new()
	var btn_add_t := _make_btn("新增触发器", 84, 28)
	btn_add_t.pressed.connect(_on_add_trigger_pressed)
	btn_row.add_child(btn_add_t)
	btn_trig_update = _make_btn("保存修改", 80, 28)
	btn_trig_update.disabled = true
	btn_trig_update.pressed.connect(_on_update_trigger_pressed)
	btn_row.add_child(btn_trig_update)
	var btn_del_t := _make_btn("删除", 56, 28)
	btn_del_t.add_theme_color_override("font_color", CRIMSON)
	btn_del_t.pressed.connect(_on_del_trigger_pressed)
	btn_row.add_child(btn_del_t)
	vbox.add_child(btn_row)

	vbox.add_child(HSeparator.new())
	btn_script_fold = _make_btn("高级 · L2 脚本预留 (仅存档暂不执行) ▸", 240, 26)
	btn_script_fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_script_fold.pressed.connect(func() -> void:
		script_container.visible = not script_container.visible
		btn_script_fold.text = "高级 · L2 脚本预留 (仅存档暂不执行) %s" % ("▾" if script_container.visible else "▸")
	)
	vbox.add_child(btn_script_fold)

	script_container = VBoxContainer.new()
	script_container.visible = false
	vbox.add_child(script_container)

	script_edit = TextEdit.new()
	script_edit.custom_minimum_size = Vector2(0, 108)
	script_edit.placeholder_text = "# 预留字段：当前仅随 .sbmap 保存，待后续版本接入沙盒执行器..."
	script_edit.text_changed.connect(func() -> void:
		if editor.map_def != null:
			editor.map_def.map_script = script_edit.text
			editor._mark_dirty()
	)
	script_container.add_child(script_edit)

func _build_tab_rpg() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "RPG 剧情"
	tabs.add_child(scroll)
	rpg_story_panel = MapEditorRpgPanel.new()
	rpg_story_panel.setup(editor)
	scroll.add_child(rpg_story_panel)

func _build_tab_settings() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "地图属性"
	tabs.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(vbox)

	vbox.add_child(_make_lbl("基础信息", 13, GOLD_ACCENT))
	var n_row := HBoxContainer.new()
	n_row.add_child(_make_lbl("地图名称", 12))
	name_edit = LineEdit.new()
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_changed.connect(func(t: String) -> void:
		if editor.map_def != null:
			editor.map_def.display_name = t
			editor._mark_dirty()
	)
	n_row.add_child(name_edit)
	vbox.add_child(n_row)

	var id_row := HBoxContainer.new()
	id_row.add_child(_make_lbl("地图 ID ", 12))
	id_edit = LineEdit.new()
	id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_edit.text_changed.connect(func(t: String) -> void:
		if editor.map_def != null:
			var clean := t.strip_edges().to_lower().replace(" ", "_")
			if not clean.is_empty():
				editor.map_def.map_id = StringName(clean)
				editor._mark_dirty()
	)
	id_row.add_child(id_edit)
	vbox.add_child(id_row)

	var th_row := HBoxContainer.new()
	th_row.add_child(_make_lbl("美术主题", 12))
	theme_opt = OptionButton.new()
	theme_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_opt.add_item("残月神社 (shrine)", 0)
	theme_opt.add_item("鬼邸障子 (shoji_manor)", 1)
	theme_opt.add_item("无边断桥 (abyss_bridges)", 2)
	theme_opt.add_item("镜冰寒潭 (frozen_lake)", 3)
	theme_opt.add_item("朔风裂谷 (gale_canyon)", 4)
	theme_opt.item_selected.connect(func(idx: int) -> void:
		var ids: Array[StringName] = [&"shrine", &"shoji_manor", &"abyss_bridges", &"frozen_lake", &"gale_canyon"]
		editor.set_map_theme(ids[clampi(idx, 0, ids.size() - 1)])
	)
	th_row.add_child(theme_opt)
	vbox.add_child(th_row)

	var mode_row := HBoxContainer.new()
	mode_row.add_child(_make_lbl("玩法模式", 12))
	map_mode_opt = OptionButton.new()
	map_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_mode_opt.add_item("竞技场对战 (arena)", 0)
	map_mode_opt.add_item("RPG 冒险箱庭 (adventure)", 1)
	map_mode_opt.item_selected.connect(func(idx: int) -> void:
		if editor.map_def != null:
			editor.map_def.map_mode = MapDefinition.MAP_MODE_ADVENTURE if idx == 1 else MapDefinition.MAP_MODE_ARENA
			editor._mark_dirty()
			set_toast("已切换地图模式为：%s" % ("RPG 冒险箱庭" if idx == 1 else "竞技场对战"))
	)
	mode_row.add_child(map_mode_opt)
	vbox.add_child(mode_row)

	vbox.add_child(HSeparator.new())
	vbox.add_child(_make_lbl("地图尺寸 (米，半宽 × 半深)", 13, GOLD_ACCENT))

	var sz_row := HBoxContainer.new()
	half_w_spin = SpinBox.new()
	half_w_spin.min_value = MapFileSerializer.MIN_HALF_EXTENT
	half_w_spin.max_value = MapFileSerializer.MAX_HALF_EXTENT
	half_w_spin.step = 1.0
	half_w_spin.prefix = "半宽 "
	half_w_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sz_row.add_child(half_w_spin)

	half_h_spin = SpinBox.new()
	half_h_spin.min_value = MapFileSerializer.MIN_HALF_EXTENT
	half_h_spin.max_value = MapFileSerializer.MAX_HALF_EXTENT
	half_h_spin.step = 1.0
	half_h_spin.prefix = "半深 "
	half_h_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sz_row.add_child(half_h_spin)
	vbox.add_child(sz_row)

	var btn_resize := _make_btn("应用新尺寸 (保留中心地形)", 240, 30)
	btn_resize.pressed.connect(func() -> void:
		editor.apply_map_resize(Vector2(half_w_spin.value, half_h_spin.value))
	)
	vbox.add_child(btn_resize)

	vbox.add_child(HSeparator.new())
	var sl_row := HBoxContainer.new()
	sl_row.add_child(_make_lbl("最大可通行坡度", 12))
	slope_val_lbl = _make_lbl("35°", 12, GOLD_ACCENT)
	slope_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slope_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sl_row.add_child(slope_val_lbl)
	vbox.add_child(sl_row)

	slope_slider = HSlider.new()
	slope_slider.min_value = 15.0
	slope_slider.max_value = 60.0
	slope_slider.step = 1.0
	slope_slider.value = 35.0
	slope_slider.drag_started.connect(func() -> void:
		if editor.map_def != null:
			editor.history.push_snapshot(editor.map_def)
	)
	slope_slider.value_changed.connect(func(v: float) -> void:
		slope_val_lbl.text = "%.0f°" % v
		editor.set_max_walkable_slope_deg(v, false)
	)
	vbox.add_child(slope_slider)

	var wl_row := HBoxContainer.new()
	wl_row.add_child(_make_lbl("水位高度 (m)", 12))
	water_spin = SpinBox.new()
	water_spin.min_value = -64.0
	water_spin.max_value = 64.0
	water_spin.step = 0.1
	water_spin.value = -0.6
	water_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	water_spin.value_changed.connect(func(v: float) -> void: editor.set_water_level(v, true))
	wl_row.add_child(water_spin)
	vbox.add_child(wl_row)

	vbox.add_child(HSeparator.new())
	vbox.add_child(_make_lbl("地形高度上下限 (米，支持大地图高山深谷)", 12, GOLD_ACCENT))
	var hb_row := HBoxContainer.new()
	min_height_spin = SpinBox.new()
	min_height_spin.min_value = -64.0
	min_height_spin.max_value = -0.5
	min_height_spin.step = 0.5
	min_height_spin.value = -4.0
	min_height_spin.prefix = "最低 "
	min_height_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb_row.add_child(min_height_spin)

	max_height_spin = SpinBox.new()
	max_height_spin.min_value = 1.0
	max_height_spin.max_value = 64.0
	max_height_spin.step = 0.5
	max_height_spin.value = 8.0
	max_height_spin.prefix = "最高 "
	max_height_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb_row.add_child(max_height_spin)
	vbox.add_child(hb_row)

	var btn_apply_hb := _make_btn("应用高度范围", 240, 28)
	btn_apply_hb.pressed.connect(func() -> void:
		editor.set_height_bounds(min_height_spin.value, max_height_spin.value)
	)
	vbox.add_child(btn_apply_hb)

	# --- RPG Adventure Map-Level Config ---
	adv_cfg_box = VBoxContainer.new()
	adv_cfg_box.add_theme_constant_override("separation", 6)
	adv_cfg_box.add_child(HSeparator.new())
	adv_cfg_box.add_child(_make_lbl("RPG 冒险开局设定 (adventure_config)", 12, GOLD_ACCENT))

	var at_row := HBoxContainer.new()
	at_row.add_child(_make_lbl("开局称号", 11))
	adv_title_edit = LineEdit.new()
	adv_title_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	adv_title_edit.placeholder_text = "如 影流新忍"
	_bind_line_commit(adv_title_edit, func(t: String) -> void:
		if not _syncing_settings and editor.map_def != null:
			editor.map_def.adventure_config["start_title"] = t.strip_edges()
			editor._mark_dirty()
	)
	at_row.add_child(adv_title_edit)
	adv_cfg_box.add_child(at_row)

	var asub_row := HBoxContainer.new()
	asub_row.add_child(_make_lbl("初始替身", 11))
	adv_sub_spin = _make_spin(0.0, 9.0, 1.0, "")
	adv_sub_spin.suffix = " 枚"
	adv_sub_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_settings and editor.map_def != null:
			editor.map_def.adventure_config["start_substitutes"] = int(v)
			editor._mark_dirty()
	)
	asub_row.add_child(adv_sub_spin)
	adv_cfg_box.add_child(asub_row)

	var ahr_row := HBoxContainer.new()
	ahr_row.add_child(_make_lbl("开局时刻", 11))
	adv_hour_spin = _make_spin(0.0, 23.5, 0.5, "")
	adv_hour_spin.suffix = "h"
	adv_hour_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_settings and editor.map_def != null:
			editor.map_def.adventure_config["start_hour"] = v
			editor._mark_dirty()
	)
	ahr_row.add_child(adv_hour_spin)
	adv_cfg_box.add_child(ahr_row)

	var adl_row := HBoxContainer.new()
	adl_row.add_child(_make_lbl("昼夜周期", 11))
	adv_daylen_spin = _make_spin(60.0, 3600.0, 30.0, "")
	adv_daylen_spin.suffix = "s"
	adv_daylen_spin.tooltip_text = "游戏内 24 小时对应的现实秒数（默认 720s = 12 分钟）"
	adv_daylen_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_settings and editor.map_def != null:
			editor.map_def.adventure_config["day_length_seconds"] = v
			editor._mark_dirty()
	)
	adl_row.add_child(adv_daylen_spin)
	adv_cfg_box.add_child(adl_row)

	var awep_row := HBoxContainer.new()
	awep_row.add_child(_make_lbl("开局飞镖", 11))
	adv_start_wep_opt = OptionButton.new()
	adv_start_wep_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fill_weapon_option(adv_start_wep_opt, _adv_start_wep_ids, "(纯忍刀起步 · 无飞镖)")
	adv_start_wep_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_settings and editor.map_def != null and idx >= 0 and idx < _adv_start_wep_ids.size():
			var wid: StringName = _adv_start_wep_ids[idx]
			editor.map_def.adventure_config["start_weapons"] = [] if wid == &"" else [wid]
			editor._mark_dirty()
	)
	awep_row.add_child(adv_start_wep_opt)
	adv_cfg_box.add_child(awep_row)

	var agear_row := HBoxContainer.new()
	agear_row.add_theme_constant_override("separation", 4)
	agear_row.add_child(_make_lbl("开局忍装", 11))
	adv_gear_chks.clear()
	for gid: StringName in LoadoutGear.ALL_GEAR_IDS:
		var gm: Dictionary = LoadoutGear.get_gear_meta(gid)
		var gchk := CheckBox.new()
		gchk.text = String(gm.get("short", String(gid)))
		gchk.tooltip_text = String(gm.get("name", String(gid)))
		gchk.focus_mode = Control.FOCUS_NONE
		gchk.toggled.connect(func(_on: bool) -> void:
			if _syncing_settings or editor.map_def == null:
				return
			var arr: Array = []
			for gk: StringName in LoadoutGear.ALL_GEAR_IDS:
				if adv_gear_chks.has(gk) and (adv_gear_chks[gk] as CheckBox).button_pressed:
					arr.append(gk)
			editor.map_def.adventure_config["start_gear"] = arr
			editor._mark_dirty()
		)
		agear_row.add_child(gchk)
		adv_gear_chks[gid] = gchk
	adv_cfg_box.add_child(agear_row)
	vbox.add_child(adv_cfg_box)

func _build_right_inspector(root: Control) -> void:
	right_panel = PanelContainer.new()
	right_panel.name = "RightDock"
	right_panel.anchor_left = 1.0
	right_panel.anchor_top = 0.0
	right_panel.anchor_right = 1.0
	right_panel.anchor_bottom = 1.0
	right_panel.offset_left = -286
	right_panel.offset_top = 84
	right_panel.offset_right = -8
	right_panel.offset_bottom = -36
	right_panel.add_theme_stylebox_override("panel", _make_panel_style())
	root.add_child(right_panel)

	var vsplit := VSplitContainer.new()
	vsplit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vsplit.split_offset = 270
	right_panel.add_child(vsplit)

	# --- Upper Pane: Object Inspector (scrollable) ---
	var insp_scroll := ScrollContainer.new()
	insp_scroll.custom_minimum_size = Vector2(0, 150)
	insp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	insp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vsplit.add_child(insp_scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 5)
	insp_scroll.add_child(vbox)

	var hdr := HBoxContainer.new()
	insp_title_lbl = _make_lbl("属性检视器", 13, GOLD_ACCENT)
	insp_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(insp_title_lbl)
	var btn_pick_mode := _make_btn("点选 [V]", 64, 22)
	btn_pick_mode.pressed.connect(func() -> void: editor.set_tool_mode(&"select"))
	hdr.add_child(btn_pick_mode)
	vbox.add_child(hdr)

	insp_empty_lbl = _make_lbl("按 [V] 点选场景或点击下方大纲物体以精调参数", 11, Color(0.72, 0.74, 0.78))
	insp_empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(insp_empty_lbl)

	insp_body = VBoxContainer.new()
	insp_body.visible = false
	insp_body.add_theme_constant_override("separation", 5)
	vbox.add_child(insp_body)

	# ID row
	insp_id_row = HBoxContainer.new()
	insp_id_row.add_child(_make_lbl("标识 ID", 12))
	insp_id_edit = LineEdit.new()
	insp_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bind_line_commit(insp_id_edit, func(t: String) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"id": t})
	)
	insp_id_row.add_child(insp_id_edit)
	insp_body.add_child(insp_id_row)

	# Kind row (in-place visual/prefab style swap)
	insp_kind_row = HBoxContainer.new()
	insp_kind_row.add_child(_make_lbl("外观款式", 12))
	insp_kind_opt = OptionButton.new()
	insp_kind_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_kind_opt.focus_mode = Control.FOCUS_NONE
	insp_kind_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_kind_values.size():
			editor.update_selected_object({"kind": _insp_kind_values[idx]})
	)
	insp_kind_row.add_child(insp_kind_opt)
	insp_body.add_child(insp_kind_row)

	# Shape row (box / circle for trigger_zones & sight_occluders)
	insp_shape_row = HBoxContainer.new()
	insp_shape_row.add_child(_make_lbl("区域形状", 12))
	insp_shape_opt = OptionButton.new()
	insp_shape_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_shape_opt.focus_mode = Control.FOCUS_NONE
	insp_shape_opt.add_item("方形 (Box)", 0)
	insp_shape_opt.add_item("圆形 (Circle)", 1)
	insp_shape_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"shape": &"circle" if idx == 1 else &"box"})
	)
	insp_shape_row.add_child(insp_shape_opt)
	insp_body.add_child(insp_shape_row)

	# Position X / Z
	var pos_row := HBoxContainer.new()
	insp_pos_x = _make_spin(-MapFileSerializer.MAX_HALF_EXTENT, MapFileSerializer.MAX_HALF_EXTENT, 0.5, "X ")
	insp_pos_z = _make_spin(-MapFileSerializer.MAX_HALF_EXTENT, MapFileSerializer.MAX_HALF_EXTENT, 0.5, "Z ")
	insp_pos_x.value_changed.connect(func(_v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"pos": Vector2(insp_pos_x.value, insp_pos_z.value)})
	)
	insp_pos_z.value_changed.connect(func(_v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"pos": Vector2(insp_pos_x.value, insp_pos_z.value)})
	)
	pos_row.add_child(insp_pos_x)
	pos_row.add_child(insp_pos_z)
	insp_body.add_child(pos_row)

	# Size W / D
	insp_size_row = HBoxContainer.new()
	insp_size_w = _make_spin(0.3, 40.0, 0.2, "宽 ")
	insp_size_d = _make_spin(0.3, 40.0, 0.2, "深 ")
	insp_size_w.value_changed.connect(func(_v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"size": Vector2(insp_size_w.value, insp_size_d.value)})
	)
	insp_size_d.value_changed.connect(func(_v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"size": Vector2(insp_size_w.value, insp_size_d.value)})
	)
	insp_size_row.add_child(insp_size_w)
	insp_size_row.add_child(insp_size_d)
	insp_body.add_child(insp_size_row)

	# Yaw angle (arbitrary degrees)
	insp_yaw_row = HBoxContainer.new()
	insp_yaw_row.add_child(_make_lbl("朝向 (°)", 12))
	insp_yaw_spin = _make_spin(0.0, 359.0, 5.0, "")
	insp_yaw_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"yaw_deg": v})
	)
	insp_yaw_row.add_child(insp_yaw_spin)
	insp_body.add_child(insp_yaw_row)

	# Scale XZ / Y (for vegetation & scenic props)
	insp_scale_row = HBoxContainer.new()
	insp_scale_spin = _make_spin(0.25, 4.0, 0.05, "缩 ")
	insp_scaley_spin = _make_spin(0.25, 4.0, 0.05, "高 ")
	insp_scale_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"scale": v})
	)
	insp_scaley_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"scale_y": v})
	)
	insp_scale_row.add_child(insp_scale_spin)
	insp_scale_row.add_child(insp_scaley_spin)
	insp_body.add_child(insp_scale_row)

	# Procedural visual seed + reroll
	insp_seed_row = HBoxContainer.new()
	insp_seed_row.add_child(_make_lbl("形态种子", 11))
	insp_seed_spin = _make_spin(0.0, 999999.0, 1.0, "")
	insp_seed_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"seed": int(v)})
	)
	var btn_reroll_seed := _make_btn("重随", 48, 24)
	btn_reroll_seed.pressed.connect(func() -> void:
		var ns: int = randi_range(100, 999999)
		editor.update_selected_object({"seed": ns})
	)
	insp_seed_row.add_child(insp_seed_spin)
	insp_seed_row.add_child(btn_reroll_seed)
	insp_body.add_child(insp_seed_row)

	# Height
	insp_height_row = HBoxContainer.new()
	insp_height_row.add_child(_make_lbl("高度 (m)", 12))
	insp_height_spin = _make_spin(0.1, 10.0, 0.2, "")
	insp_height_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"height": v})
	)
	insp_height_row.add_child(insp_height_spin)
	insp_body.add_child(insp_height_row)

	# Ramp low/high
	insp_ramp_row = HBoxContainer.new()
	insp_ramp_low_spin = _make_spin(-4.0, 8.0, 0.25, "低 ")
	insp_ramp_high_spin = _make_spin(-4.0, 8.0, 0.25, "高 ")
	insp_ramp_low_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"low_height": v})
	)
	insp_ramp_high_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"high_height": v})
	)
	insp_ramp_row.add_child(insp_ramp_low_spin)
	insp_ramp_row.add_child(insp_ramp_high_spin)
	insp_body.add_child(insp_ramp_row)

	# Radius
	insp_radius_row = HBoxContainer.new()
	insp_radius_row.add_child(_make_lbl("半径 (m)", 12))
	insp_radius_spin = _make_spin(0.4, 20.0, 0.2, "")
	insp_radius_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"radius": v})
	)
	insp_radius_row.add_child(insp_radius_spin)
	insp_body.add_child(insp_radius_row)

	# Reflective / Active flags
	insp_flags_row = HBoxContainer.new()
	insp_reflective_chk = CheckBox.new()
	insp_reflective_chk.text = "反光弹射"
	insp_reflective_chk.focus_mode = Control.FOCUS_NONE
	insp_reflective_chk.toggled.connect(func(on: bool) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"reflective": on})
	)
	insp_active_chk = CheckBox.new()
	insp_active_chk.text = "初始开启"
	insp_active_chk.focus_mode = Control.FOCUS_NONE
	insp_active_chk.toggled.connect(func(on: bool) -> void:
		if not _syncing_inspector:
			editor.update_selected_object({"active": on})
	)
	insp_flags_row.add_child(insp_reflective_chk)
	insp_flags_row.add_child(insp_active_chk)
	insp_body.add_child(insp_flags_row)

	# RPG entity & region context-aware properties
	insp_rpg_box = VBoxContainer.new()
	insp_rpg_box.add_theme_constant_override("separation", 4)
	insp_rpg_box.visible = false
	insp_rpg_box.add_child(HSeparator.new())
	insp_rpg_type_lbl = _make_lbl("RPG 实体属性", 12, GOLD_ACCENT)
	insp_rpg_box.add_child(insp_rpg_type_lbl)

	insp_rpg_name_row = HBoxContainer.new()
	insp_rpg_name_row.add_child(_make_lbl("名称", 11))
	insp_rpg_name_edit = LineEdit.new()
	insp_rpg_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bind_line_commit(insp_rpg_name_edit, func(t: String) -> void:
		if not _syncing_inspector:
			if editor.selected_obj_ref.get("array", &"") == &"rpg_regions":
				editor.update_selected_object({"region_name": t})
			else:
				editor.update_selected_object({"display_name": t})
	)
	insp_rpg_name_row.add_child(insp_rpg_name_edit)
	insp_rpg_box.add_child(insp_rpg_name_row)

	insp_rpg_reg_sub_row = HBoxContainer.new()
	insp_rpg_reg_sub_row.add_child(_make_lbl("副标", 11))
	insp_rpg_reg_sub_edit = LineEdit.new()
	insp_rpg_reg_sub_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bind_line_commit(insp_rpg_reg_sub_edit, func(t: String) -> void:
		if not _syncing_inspector: editor.update_selected_object({"region_subtitle": t})
	)
	insp_rpg_reg_sub_row.add_child(insp_rpg_reg_sub_edit)
	insp_rpg_box.add_child(insp_rpg_reg_sub_row)

	insp_rpg_skin_row = HBoxContainer.new()
	insp_rpg_skin_row.add_child(_make_lbl("角色外观", 11))
	insp_rpg_skin_opt = OptionButton.new()
	insp_rpg_skin_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fill_skin_option(insp_rpg_skin_opt, _insp_rpg_skin_ids)
	insp_rpg_skin_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_skin_ids.size():
			editor.update_selected_object({"skin_id": _insp_rpg_skin_ids[idx]})
	)
	insp_rpg_skin_row.add_child(insp_rpg_skin_opt)
	insp_rpg_box.add_child(insp_rpg_skin_row)

	insp_rpg_dlg_row = HBoxContainer.new()
	insp_rpg_dlg_row.add_child(_make_lbl("对话", 11))
	insp_rpg_dlg_opt = OptionButton.new()
	insp_rpg_dlg_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_dlg_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_dlg_ids.size():
			editor.update_selected_object({"dialogue_id": _insp_rpg_dlg_ids[idx]})
	)
	insp_rpg_dlg_row.add_child(insp_rpg_dlg_opt)
	var btn_edit_dlg := _make_btn("编辑", 44, 24)
	btn_edit_dlg.pressed.connect(func() -> void:
		if rpg_story_panel != null and tabs != null:
			for ti in range(tabs.get_tab_count()):
				if tabs.get_tab_title(ti) == "RPG 剧情":
					tabs.current_tab = ti
					break
			var sel_i: int = insp_rpg_dlg_opt.selected
			var did: StringName = _insp_rpg_dlg_ids[sel_i] if (sel_i >= 0 and sel_i < _insp_rpg_dlg_ids.size()) else &""
			rpg_story_panel.open_dialogue_by_id(did)
	)
	insp_rpg_dlg_row.add_child(btn_edit_dlg)
	insp_rpg_box.add_child(insp_rpg_dlg_row)

	insp_rpg_act_dlg_row = HBoxContainer.new()
	insp_rpg_act_dlg_row.add_child(_make_lbl("进行中对", 11))
	insp_rpg_act_dlg_opt = OptionButton.new()
	insp_rpg_act_dlg_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_act_dlg_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_act_dlg_ids.size():
			editor.update_selected_object({"active_dialogue_id": _insp_rpg_act_dlg_ids[idx]})
	)
	insp_rpg_act_dlg_row.add_child(insp_rpg_act_dlg_opt)
	insp_rpg_box.add_child(insp_rpg_act_dlg_row)

	insp_rpg_done_dlg_row = HBoxContainer.new()
	insp_rpg_done_dlg_row.add_child(_make_lbl("完成后对", 11))
	insp_rpg_done_dlg_opt = OptionButton.new()
	insp_rpg_done_dlg_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_done_dlg_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_done_dlg_ids.size():
			editor.update_selected_object({"completed_dialogue_id": _insp_rpg_done_dlg_ids[idx]})
	)
	insp_rpg_done_dlg_row.add_child(insp_rpg_done_dlg_opt)
	insp_rpg_box.add_child(insp_rpg_done_dlg_row)

	insp_rpg_quest_row = HBoxContainer.new()
	insp_rpg_quest_row.add_child(_make_lbl("关联任务", 11))
	insp_rpg_quest_opt = OptionButton.new()
	insp_rpg_quest_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_quest_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_quest_ids.size():
			editor.update_selected_object({"quest_id": _insp_rpg_quest_ids[idx]})
	)
	insp_rpg_quest_row.add_child(insp_rpg_quest_opt)
	insp_rpg_box.add_child(insp_rpg_quest_row)

	insp_rpg_move_row = HBoxContainer.new()
	insp_rpg_move_row.add_child(_make_lbl("移动", 11))
	insp_rpg_move_opt = OptionButton.new()
	insp_rpg_move_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for ml: String in ["固定站桩 (fixed)", "循环巡逻 (loop)", "往返巡逻 (pingpong)"]:
		insp_rpg_move_opt.add_item(ml)
	insp_rpg_move_opt.item_selected.connect(func(idx: int) -> void:
		var mmodes: Array[StringName] = [&"fixed", &"patrol_loop", &"patrol_pingpong"]
		if not _syncing_inspector and idx >= 0 and idx < mmodes.size():
			editor.update_selected_object({"move_mode": mmodes[idx]})
	)
	insp_rpg_move_row.add_child(insp_rpg_move_opt)
	insp_rpg_box.add_child(insp_rpg_move_row)

	insp_rpg_patrol_row = HBoxContainer.new()
	insp_rpg_patrol_lbl = _make_lbl("路点:0", 11, Color(0.72, 0.70, 0.64))
	insp_rpg_patrol_row.add_child(insp_rpg_patrol_lbl)
	insp_rpg_patrol_pick_btn = _make_btn("+点选", 54, 24)
	insp_rpg_patrol_pick_btn.pressed.connect(func() -> void: editor.toggle_patrol_pick_mode())
	insp_rpg_patrol_row.add_child(insp_rpg_patrol_pick_btn)
	var btn_wp_pop := _make_btn("撤点", 42, 24)
	btn_wp_pop.pressed.connect(func() -> void: editor.pop_patrol_waypoint_from_selected())
	insp_rpg_patrol_row.add_child(btn_wp_pop)
	var btn_wp_clr := _make_btn("清空", 42, 24)
	btn_wp_clr.pressed.connect(func() -> void: editor.clear_patrol_waypoints_on_selected())
	insp_rpg_patrol_row.add_child(btn_wp_clr)
	insp_rpg_box.add_child(insp_rpg_patrol_row)

	insp_rpg_wait_row = HBoxContainer.new()
	insp_rpg_wait_row.add_child(_make_lbl("驻足", 11))
	insp_rpg_wait_spin = _make_spin(0.0, 15.0, 0.5, "s")
	insp_rpg_wait_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"patrol_wait_sec": v})
	)
	insp_rpg_wait_row.add_child(insp_rpg_wait_spin)
	insp_rpg_box.add_child(insp_rpg_wait_row)

	insp_rpg_sched_chk = CheckBox.new()
	insp_rpg_sched_chk.text = "启用 24h 时段显隐"
	insp_rpg_sched_chk.focus_mode = Control.FOCUS_NONE
	insp_rpg_sched_chk.toggled.connect(func(on: bool) -> void:
		if not _syncing_inspector: editor.update_selected_object({"schedule_enabled": on})
	)
	insp_rpg_box.add_child(insp_rpg_sched_chk)

	insp_rpg_sched_row = HBoxContainer.new()
	insp_rpg_sched_row.add_child(_make_lbl("时段", 11))
	insp_rpg_sched_start_spin = _make_spin(0.0, 24.0, 0.5, "起")
	insp_rpg_sched_start_spin.suffix = "h"
	insp_rpg_sched_start_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"schedule_start_hour": v})
	)
	insp_rpg_sched_end_spin = _make_spin(0.0, 24.0, 0.5, "止")
	insp_rpg_sched_end_spin.suffix = "h"
	insp_rpg_sched_end_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"schedule_end_hour": v})
	)
	insp_rpg_sched_row.add_child(insp_rpg_sched_start_spin)
	insp_rpg_sched_row.add_child(insp_rpg_sched_end_spin)
	insp_rpg_box.add_child(insp_rpg_sched_row)

	insp_rpg_item_row = HBoxContainer.new()
	insp_rpg_item_row.add_child(_make_lbl("物品", 11))
	insp_rpg_item_opt = OptionButton.new()
	insp_rpg_item_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_item_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_item_ids.size():
			editor.update_selected_object({"item_id": _insp_rpg_item_ids[idx]})
	)
	insp_rpg_item_row.add_child(insp_rpg_item_opt)
	insp_rpg_box.add_child(insp_rpg_item_row)

	insp_rpg_item_cnt_row = HBoxContainer.new()
	insp_rpg_item_cnt_row.add_child(_make_lbl("数量", 11))
	insp_rpg_item_cnt_spin = _make_spin(1.0, 99.0, 1.0, "×")
	insp_rpg_item_cnt_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"item_count": int(v)})
	)
	insp_rpg_item_cnt_row.add_child(insp_rpg_item_cnt_spin)
	insp_rpg_box.add_child(insp_rpg_item_cnt_row)

	insp_rpg_vkind_row = HBoxContainer.new()
	insp_rpg_vkind_row.add_child(_make_lbl("外观", 11))
	insp_rpg_vkind_opt = OptionButton.new()
	insp_rpg_vkind_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for vk_lbl: String in ["灵草 (herb)", "矿石 (ore)", "木箱 (chest)", "秘卷 (scroll)", "替身 (doll)"]:
		insp_rpg_vkind_opt.add_item(vk_lbl)
	insp_rpg_vkind_opt.item_selected.connect(func(idx: int) -> void:
		var vk_ids: Array[StringName] = [&"herb", &"ore", &"chest", &"scroll", &"doll"]
		if not _syncing_inspector and idx >= 0 and idx < vk_ids.size():
			editor.update_selected_object({"visual_kind": vk_ids[idx]})
	)
	insp_rpg_vkind_row.add_child(insp_rpg_vkind_opt)
	insp_rpg_box.add_child(insp_rpg_vkind_row)

	insp_rpg_gather_row = HBoxContainer.new()
	insp_rpg_gather_row.add_child(_make_lbl("采集耗时", 11))
	insp_rpg_gather_spin = _make_spin(0.0, 10.0, 0.2, "s")
	insp_rpg_gather_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"gather_ticks": int(roundf(v * 60.0))})
	)
	insp_rpg_gather_row.add_child(insp_rpg_gather_spin)
	insp_rpg_box.add_child(insp_rpg_gather_row)

	insp_rpg_respawn_row = HBoxContainer.new()
	insp_rpg_respawn_row.add_child(_make_lbl("再生秒", 11))
	insp_rpg_respawn_spin = _make_spin(0.0, 300.0, 5.0, "s")
	insp_rpg_respawn_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"respawn_ticks": int(roundf(v * 60.0))})
	)
	insp_rpg_respawn_row.add_child(insp_rpg_respawn_spin)
	insp_rpg_box.add_child(insp_rpg_respawn_row)

	insp_rpg_req_quest_row = HBoxContainer.new()
	insp_rpg_req_quest_row.add_child(_make_lbl("前置任务", 11))
	insp_rpg_req_quest_opt = OptionButton.new()
	insp_rpg_req_quest_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_req_quest_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_req_quest_ids.size():
			editor.update_selected_object({"require_quest_id": _insp_rpg_req_quest_ids[idx]})
	)
	insp_rpg_req_quest_row.add_child(insp_rpg_req_quest_opt)
	insp_rpg_box.add_child(insp_rpg_req_quest_row)

	insp_rpg_unlock_wep_row = HBoxContainer.new()
	insp_rpg_unlock_wep_row.add_child(_make_lbl("解锁飞镖", 11))
	insp_rpg_unlock_wep_opt = OptionButton.new()
	insp_rpg_unlock_wep_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fill_weapon_option(insp_rpg_unlock_wep_opt, _insp_rpg_unlock_wep_ids, "(不解锁飞镖)")
	insp_rpg_unlock_wep_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_unlock_wep_ids.size():
			editor.update_selected_object({"unlock_weapon_id": _insp_rpg_unlock_wep_ids[idx]})
	)
	insp_rpg_unlock_wep_row.add_child(insp_rpg_unlock_wep_opt)
	insp_rpg_box.add_child(insp_rpg_unlock_wep_row)

	insp_rpg_unlock_gear_row = HBoxContainer.new()
	insp_rpg_unlock_gear_row.add_child(_make_lbl("解锁忍装", 11))
	insp_rpg_unlock_gear_opt = OptionButton.new()
	insp_rpg_unlock_gear_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fill_gear_option(insp_rpg_unlock_gear_opt, _insp_rpg_unlock_gear_ids, "(不解锁忍装)")
	insp_rpg_unlock_gear_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_unlock_gear_ids.size():
			editor.update_selected_object({"unlock_gear_id": _insp_rpg_unlock_gear_ids[idx]})
	)
	insp_rpg_unlock_gear_row.add_child(insp_rpg_unlock_gear_opt)
	insp_rpg_box.add_child(insp_rpg_unlock_gear_row)

	insp_rpg_ilbl_row = HBoxContainer.new()
	insp_rpg_ilbl_row.add_child(_make_lbl("交互提示", 11))
	insp_rpg_ilbl_edit = LineEdit.new()
	insp_rpg_ilbl_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bind_line_commit(insp_rpg_ilbl_edit, func(t: String) -> void:
		if not _syncing_inspector: editor.update_selected_object({"interact_label": t})
	)
	insp_rpg_ilbl_row.add_child(insp_rpg_ilbl_edit)
	insp_rpg_box.add_child(insp_rpg_ilbl_row)

	insp_rpg_inspect_row = HBoxContainer.new()
	insp_rpg_inspect_row.add_child(_make_lbl("调查文本", 11))
	insp_rpg_inspect_edit = LineEdit.new()
	insp_rpg_inspect_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bind_line_commit(insp_rpg_inspect_edit, func(t: String) -> void:
		if not _syncing_inspector: editor.update_selected_object({"inspect_text": t})
	)
	insp_rpg_inspect_row.add_child(insp_rpg_inspect_edit)
	insp_rpg_box.add_child(insp_rpg_inspect_row)

	insp_rpg_req_item_row = HBoxContainer.new()
	insp_rpg_req_item_row.add_child(_make_lbl("需物品", 11))
	insp_rpg_req_item_opt = OptionButton.new()
	insp_rpg_req_item_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_req_item_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_req_item_ids.size():
			editor.update_selected_object({"required_item_id": _insp_rpg_req_item_ids[idx]})
	)
	insp_rpg_req_item_row.add_child(insp_rpg_req_item_opt)
	insp_rpg_req_item_cnt_spin = _make_spin(1.0, 99.0, 1.0, "×")
	insp_rpg_req_item_cnt_spin.custom_minimum_size = Vector2(58, 0)
	insp_rpg_req_item_cnt_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"required_item_count": int(v)})
	)
	insp_rpg_req_item_row.add_child(insp_rpg_req_item_cnt_spin)
	insp_rpg_box.add_child(insp_rpg_req_item_row)

	insp_rpg_consume_chk = CheckBox.new()
	insp_rpg_consume_chk.text = "交互时消耗所需背包物品"
	insp_rpg_consume_chk.focus_mode = Control.FOCUS_NONE
	insp_rpg_consume_chk.toggled.connect(func(on: bool) -> void:
		if not _syncing_inspector: editor.update_selected_object({"consume_required_item": on})
	)
	insp_rpg_box.add_child(insp_rpg_consume_chk)

	insp_rpg_rew_item_row = HBoxContainer.new()
	insp_rpg_rew_item_row.add_child(_make_lbl("奖物品", 11))
	insp_rpg_rew_item_opt = OptionButton.new()
	insp_rpg_rew_item_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_rew_item_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_rew_item_ids.size():
			editor.update_selected_object({"reward_item_id": _insp_rpg_rew_item_ids[idx]})
	)
	insp_rpg_rew_item_row.add_child(insp_rpg_rew_item_opt)
	insp_rpg_rew_item_cnt_spin = _make_spin(1.0, 99.0, 1.0, "×")
	insp_rpg_rew_item_cnt_spin.custom_minimum_size = Vector2(58, 0)
	insp_rpg_rew_item_cnt_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"reward_item_count": int(v)})
	)
	insp_rpg_rew_item_row.add_child(insp_rpg_rew_item_cnt_spin)
	insp_rpg_box.add_child(insp_rpg_rew_item_row)

	insp_rpg_repeat_chk = CheckBox.new()
	insp_rpg_repeat_chk.text = "可重复交互"
	insp_rpg_repeat_chk.focus_mode = Control.FOCUS_NONE
	insp_rpg_repeat_chk.toggled.connect(func(on: bool) -> void:
		if not _syncing_inspector: editor.update_selected_object({"repeatable": on})
	)
	insp_rpg_box.add_child(insp_rpg_repeat_chk)

	insp_rpg_tag_row = HBoxContainer.new()
	insp_rpg_tag_row.add_child(_make_lbl("敌标", 11))
	insp_rpg_tag_edit = LineEdit.new()
	insp_rpg_tag_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bind_line_commit(insp_rpg_tag_edit, func(t: String) -> void:
		if not _syncing_inspector: editor.update_selected_object({"enemy_tag": t})
	)
	insp_rpg_tag_row.add_child(insp_rpg_tag_edit)
	insp_rpg_box.add_child(insp_rpg_tag_row)

	insp_rpg_en_wep_row = HBoxContainer.new()
	insp_rpg_en_wep_row.add_child(_make_lbl("敌飞镖", 11))
	insp_rpg_en_wep_opt = OptionButton.new()
	insp_rpg_en_wep_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fill_weapon_option(insp_rpg_en_wep_opt, _insp_rpg_en_wep_ids, "(纯忍刀 · 无飞镖)")
	insp_rpg_en_wep_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_en_wep_ids.size():
			editor.update_selected_object({"weapon_id": _insp_rpg_en_wep_ids[idx]})
	)
	insp_rpg_en_wep_row.add_child(insp_rpg_en_wep_opt)
	insp_rpg_box.add_child(insp_rpg_en_wep_row)

	insp_rpg_en_tier_row = HBoxContainer.new()
	insp_rpg_en_tier_row.add_child(_make_lbl("AI 档位", 11))
	insp_rpg_en_tier_opt = OptionButton.new()
	insp_rpg_en_tier_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for tl: String in ["下忍 (genin)", "中忍 (chunin)", "上忍 (jonin)"]:
		insp_rpg_en_tier_opt.add_item(tl)
	insp_rpg_en_tier_opt.item_selected.connect(func(idx: int) -> void:
		var tiers: Array[StringName] = [&"genin", &"chunin", &"jonin"]
		if not _syncing_inspector and idx >= 0 and idx < tiers.size():
			editor.update_selected_object({"ai_tier": tiers[idx]})
	)
	insp_rpg_en_tier_row.add_child(insp_rpg_en_tier_opt)
	insp_rpg_box.add_child(insp_rpg_en_tier_row)

	insp_rpg_dummy_chk = CheckBox.new()
	insp_rpg_dummy_chk.text = "演武草人桩 (静止不反击)"
	insp_rpg_dummy_chk.focus_mode = Control.FOCUS_NONE
	insp_rpg_dummy_chk.toggled.connect(func(on: bool) -> void:
		if not _syncing_inspector: editor.update_selected_object({"is_dummy": on})
	)
	insp_rpg_box.add_child(insp_rpg_dummy_chk)

	insp_rpg_aggro_row = HBoxContainer.new()
	insp_rpg_aggro_row.add_child(_make_lbl("警戒", 11))
	insp_rpg_aggro_spin = _make_spin(0.0, 48.0, 0.5, "m")
	insp_rpg_aggro_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"aggro_radius": v})
	)
	insp_rpg_aggro_row.add_child(insp_rpg_aggro_spin)
	insp_rpg_box.add_child(insp_rpg_aggro_row)

	insp_rpg_drop_row = HBoxContainer.new()
	insp_rpg_drop_row.add_child(_make_lbl("掉落", 11))
	insp_rpg_drop_opt = OptionButton.new()
	insp_rpg_drop_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_drop_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_drop_ids.size():
			editor.update_selected_object({"drop_item_id": _insp_rpg_drop_ids[idx]})
	)
	insp_rpg_drop_row.add_child(insp_rpg_drop_opt)
	insp_rpg_drop_cnt_spin = _make_spin(1.0, 99.0, 1.0, "×")
	insp_rpg_drop_cnt_spin.custom_minimum_size = Vector2(58, 0)
	insp_rpg_drop_cnt_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"drop_item_count": int(v)})
	)
	insp_rpg_drop_row.add_child(insp_rpg_drop_cnt_spin)
	insp_rpg_box.add_child(insp_rpg_drop_row)

	insp_rpg_refill_row = HBoxContainer.new()
	insp_rpg_refill_row.add_child(_make_lbl("补替身", 11))
	insp_rpg_refill_spin = _make_spin(0.0, 9.0, 1.0, "")
	insp_rpg_refill_spin.suffix = " 枚"
	insp_rpg_refill_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"refill_substitutes": int(v)})
	)
	insp_rpg_refill_row.add_child(insp_rpg_refill_spin)
	insp_rpg_box.add_child(insp_rpg_refill_row)

	insp_rpg_obs_row = HBoxContainer.new()
	insp_rpg_obs_row.add_child(_make_lbl("联动门", 11))
	insp_rpg_obs_opt = OptionButton.new()
	insp_rpg_obs_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_obs_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_obs_ids.size():
			editor.update_selected_object({"linked_obstacle_id": _insp_rpg_obs_ids[idx]})
	)
	insp_rpg_obs_row.add_child(insp_rpg_obs_opt)
	insp_rpg_box.add_child(insp_rpg_obs_row)

	insp_rpg_wep_row = HBoxContainer.new()
	insp_rpg_wep_row.add_child(_make_lbl("限镖", 11))
	insp_rpg_wep_opt = OptionButton.new()
	insp_rpg_wep_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fill_weapon_option(insp_rpg_wep_opt, _insp_rpg_wep_ids, "(不限飞镖)")
	insp_rpg_wep_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_inspector and idx >= 0 and idx < _insp_rpg_wep_ids.size():
			editor.update_selected_object({"required_weapon": _insp_rpg_wep_ids[idx]})
	)
	insp_rpg_wep_row.add_child(insp_rpg_wep_opt)
	insp_rpg_box.add_child(insp_rpg_wep_row)

	insp_rpg_trad_row = HBoxContainer.new()
	insp_rpg_trad_row.add_child(_make_lbl("靶半径", 11))
	insp_rpg_trad_spin = _make_spin(0.3, 4.0, 0.05, "")
	insp_rpg_trad_spin.suffix = "m"
	insp_rpg_trad_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"target_radius": v})
	)
	insp_rpg_trad_row.add_child(insp_rpg_trad_spin)
	insp_rpg_box.add_child(insp_rpg_trad_row)

	insp_rpg_lvar_row = HBoxContainer.new()
	insp_rpg_lvar_row.add_child(_make_lbl("联动变量", 11))
	insp_rpg_lvar_edit = LineEdit.new()
	insp_rpg_lvar_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_rpg_lvar_edit.placeholder_text = "多靶计数触发器变量 (可空)"
	_bind_line_commit(insp_rpg_lvar_edit, func(t: String) -> void:
		if not _syncing_inspector: editor.update_selected_object({"linked_var": t})
	)
	insp_rpg_lvar_row.add_child(insp_rpg_lvar_edit)
	insp_rpg_box.add_child(insp_rpg_lvar_row)

	insp_rpg_reset_row = HBoxContainer.new()
	insp_rpg_reset_row.add_child(_make_lbl("复位秒", 11))
	insp_rpg_reset_spin = _make_spin(0.0, 60.0, 0.5, "")
	insp_rpg_reset_spin.suffix = "s"
	insp_rpg_reset_spin.tooltip_text = "0 = 永久开启；>0 = 限时后自动复位"
	insp_rpg_reset_spin.value_changed.connect(func(v: float) -> void:
		if not _syncing_inspector: editor.update_selected_object({"reset_ticks": int(roundf(v * 60.0))})
	)
	insp_rpg_reset_row.add_child(insp_rpg_reset_spin)
	insp_rpg_box.add_child(insp_rpg_reset_row)

	insp_rpg_bounce_chk = CheckBox.new()
	insp_rpg_bounce_chk.text = "须经反光墙反弹命中"
	insp_rpg_bounce_chk.focus_mode = Control.FOCUS_NONE
	insp_rpg_bounce_chk.toggled.connect(func(on: bool) -> void:
		if not _syncing_inspector: editor.update_selected_object({"require_bounced": on})
	)
	insp_rpg_box.add_child(insp_rpg_bounce_chk)
	insp_body.add_child(insp_rpg_box)

	# Action buttons
	var act_row := HBoxContainer.new()
	var btn_rot := _make_btn("旋转[R]", 74, 28)
	btn_rot.pressed.connect(func() -> void: editor.rotate_selected_object())
	act_row.add_child(btn_rot)

	insp_btn_dup = _make_btn("复制[D]", 74, 28)
	insp_btn_dup.pressed.connect(func() -> void: editor.duplicate_selected_object())
	act_row.add_child(insp_btn_dup)

	insp_btn_del = _make_btn("删除", 64, 28)
	insp_btn_del.add_theme_color_override("font_color", CRIMSON)
	insp_btn_del.pressed.connect(func() -> void: editor.delete_selected_object())
	act_row.add_child(insp_btn_del)
	insp_body.add_child(act_row)

	insp_btn_ground = _make_btn("一键贴合地形高度", 240, 24)
	insp_btn_ground.pressed.connect(func() -> void: editor.snap_selected_to_ground())
	insp_body.add_child(insp_btn_ground)

	insp_btn_pair_col = _make_btn("配对/更新建筑隐形碰撞盒", 240, 24)
	insp_btn_pair_col.visible = false
	insp_btn_pair_col.pressed.connect(func() -> void: editor.pair_selected_building_collider())
	insp_body.add_child(insp_btn_pair_col)

	# --- Lower Pane: Structured Scene Object Outliner (Tree + Search + Filter Chips) ---
	var out_box := VBoxContainer.new()
	out_box.custom_minimum_size = Vector2(0, 180)
	out_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	out_box.add_theme_constant_override("separation", 4)
	vsplit.add_child(out_box)

	var out_hdr := HBoxContainer.new()
	out_hdr.add_child(_make_lbl("场景物体大纲", 13, GOLD_ACCENT))
	outliner_summary_lbl = _make_lbl("", 10, Color(0.74, 0.78, 0.84))
	outliner_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outliner_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	outliner_summary_lbl.clip_text = true
	out_hdr.add_child(outliner_summary_lbl)
	out_box.add_child(out_hdr)

	outliner_search_edit = LineEdit.new()
	outliner_search_edit.placeholder_text = "筛选场景物体 ID / 名称..."
	outliner_search_edit.text_changed.connect(func(_t: String) -> void: _refresh_outliner())
	out_box.add_child(outliner_search_edit)

	var chip_row := HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", 2)
	var chips: Array[Array] = [
		["all", "全"], ["rpg", "剧"], ["obstacle", "障"], ["structure", "构"],
		["architecture", "建"], ["vegetation", "植"], ["rock", "石"], ["logic", "逻"], ["anchor", "锚"],
	]
	outliner_filter_btns.clear()
	for ch_spec: Array in chips:
		var ck: String = ch_spec[0]
		var cb := _make_btn(String(ch_spec[1]), 28, 22)
		cb.toggle_mode = true
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.set_pressed_no_signal(ck == "all")
		cb.pressed.connect(func() -> void:
			outliner_filter_group = ck
			for k2: String in outliner_filter_btns.keys():
				(outliner_filter_btns[k2] as Button).set_pressed_no_signal(k2 == ck)
			_refresh_outliner()
		)
		chip_row.add_child(cb)
		outliner_filter_btns[ck] = cb
	out_box.add_child(chip_row)

	outliner_tree = Tree.new()
	outliner_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outliner_tree.hide_root = true
	outliner_tree.columns = 2
	outliner_tree.set_column_expand(0, true)
	outliner_tree.set_column_expand(1, false)
	outliner_tree.set_column_custom_minimum_width(1, 68)
	outliner_tree.focus_mode = Control.FOCUS_NONE
	outliner_tree.item_selected.connect(func() -> void:
		if _syncing_outliner:
			return
		var sel: TreeItem = outliner_tree.get_selected()
		if sel == null:
			return
		var meta_v: Variant = sel.get_metadata(0)
		if meta_v is Dictionary and not (meta_v as Dictionary).is_empty():
			editor.select_object_ref(meta_v as Dictionary, false)
	)
	outliner_tree.item_activated.connect(func() -> void:
		var sel: TreeItem = outliner_tree.get_selected()
		if sel == null:
			return
		var meta_v: Variant = sel.get_metadata(0)
		if meta_v is Dictionary and not (meta_v as Dictionary).is_empty():
			editor.select_object_ref(meta_v as Dictionary, true)
	)
	out_box.add_child(outliner_tree)

	# Hidden compatibility mirror for legacy automated tests querying outliner_list
	outliner_list = ItemList.new()
	outliner_list.visible = false
	out_box.add_child(outliner_list)

func _make_spin(min_v: float, max_v: float, step_v: float, prefix: String) -> SpinBox:
	var sp := SpinBox.new()
	sp.min_value = min_v
	sp.max_value = max_v
	sp.step = step_v
	sp.prefix = prefix
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sp

func _build_validation_drawer(root: Control) -> void:
	val_drawer = PanelContainer.new()
	val_drawer.name = "ValidationDrawer"
	val_drawer.visible = false
	val_drawer.anchor_left = 1.0
	val_drawer.anchor_top = 1.0
	val_drawer.anchor_right = 1.0
	val_drawer.anchor_bottom = 1.0
	val_drawer.offset_left = -336
	val_drawer.offset_top = -270
	val_drawer.offset_right = -8
	val_drawer.offset_bottom = -38
	val_drawer.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.08, 0.95)))
	root.add_child(val_drawer)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	val_drawer.add_child(vbox)

	var hdr := HBoxContainer.new()
	val_summary_lbl = _make_lbl("地图体检结果", 13, GOLD_ACCENT)
	val_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(val_summary_lbl)

	btn_reach_toggle = _make_btn("孤岛标红: 关", 86, 24)
	btn_reach_toggle.pressed.connect(func() -> void: editor.toggle_reachability_overlay())
	hdr.add_child(btn_reach_toggle)

	var btn_close := _make_btn("×", 28, 24)
	btn_close.pressed.connect(func() -> void: val_drawer.visible = false)
	hdr.add_child(btn_close)
	vbox.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	val_issues_vbox = VBoxContainer.new()
	val_issues_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val_issues_vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(val_issues_vbox)

func _build_welcome_panel(root: Control) -> void:
	welcome_panel = PanelContainer.new()
	welcome_panel.name = "WelcomeEmptyPanel"
	welcome_panel.visible = true
	welcome_panel.anchor_left = 0.5
	welcome_panel.anchor_top = 0.5
	welcome_panel.anchor_right = 0.5
	welcome_panel.anchor_bottom = 0.5
	welcome_panel.offset_left = -250
	welcome_panel.offset_top = -142
	welcome_panel.offset_right = 250
	welcome_panel.offset_bottom = 142
	welcome_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.08, 0.96), GOLD_ACCENT))
	root.add_child(welcome_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	welcome_panel.add_child(vbox)

	var hdr_lbl := _make_lbl("造 境 · 地 图 工 坊", 22, GOLD_ACCENT)
	hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hdr_lbl)

	var sub_lbl := _make_lbl("当前未加载任何地图\n支持 10m ~ 4096m 自由尺寸（稀疏分块 · 视距流式 LOD）", 12, Color(0.80, 0.82, 0.86, 0.95))
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(sub_lbl)

	vbox.add_child(HSeparator.new())

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)

	var btn_w_new := _make_btn("＋ 新建地图", 170, 42)
	btn_w_new.add_theme_font_size_override("font_size", 14)
	btn_w_new.add_theme_color_override("font_color", GOLD_ACCENT)
	btn_w_new.pressed.connect(func() -> void: open_new_modal())
	btn_row.add_child(btn_w_new)

	var btn_w_open := _make_btn("打开已有地图", 170, 42)
	btn_w_open.add_theme_font_size_override("font_size", 14)
	btn_w_open.pressed.connect(func() -> void: open_load_modal())
	btn_row.add_child(btn_w_open)
	vbox.add_child(btn_row)

	var tip_lbl := _make_lbl("提示：大地图按 WASD 平移、按住 Shift 3倍速飞行、滚轮自由拉远俯瞰全图", 11, Color(0.62, 0.68, 0.74, 0.92))
	tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(tip_lbl)

func _build_new_modal(root: Control) -> void:
	new_modal = PanelContainer.new()
	new_modal.name = "NewMapModal"
	new_modal.visible = false
	new_modal.anchor_left = 0.5
	new_modal.anchor_top = 0.5
	new_modal.anchor_right = 0.5
	new_modal.anchor_bottom = 0.5
	new_modal.offset_left = -255
	new_modal.offset_top = -225
	new_modal.offset_right = 255
	new_modal.offset_bottom = 225
	new_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.08, 0.98), GOLD_ACCENT))
	root.add_child(new_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	new_modal.add_child(vbox)

	vbox.add_child(_make_lbl("新建地图 · 尺寸与模板配置", 15, GOLD_ACCENT))

	var t_row := HBoxContainer.new()
	t_row.add_child(_make_lbl("起手方式", 12))
	new_template_opt = OptionButton.new()
	new_template_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_template_opt.add_item("空白平地（自由设置尺寸与精度）", 0)
	new_template_opt.set_item_metadata(0, &"blank")
	new_template_opt.add_item("模板 · 双台对峙 (30m × 30m 高低地斜坡)", 1)
	new_template_opt.set_item_metadata(1, &"twin_terrace")
	new_template_opt.add_item("模板 · 寒川断桥 (32m × 28m 水域双栈桥)", 2)
	new_template_opt.set_item_metadata(2, &"river_bridge")
	new_template_opt.add_item("模板 · 幽篁影院 (32m × 32m 潜行障子门)", 3)
	new_template_opt.set_item_metadata(3, &"mist_bamboo")
	new_template_opt.add_item("模板 · 青岚忍村 RPG 启程箱庭 (160m × 160m)", 4)
	new_template_opt.set_item_metadata(4, &"rpg_village")
	var next_idx: int = 5
	for mid: StringName in MapDefinition.ALL_MAP_IDS:
		var md: MapDefinition = MapDefinition.load_map(mid)
		if md != null:
			new_template_opt.add_item("克隆官方 · %s" % md.display_name, next_idx)
			new_template_opt.set_item_metadata(next_idx, mid)
			next_idx += 1
	new_template_opt.item_selected.connect(func(_idx: int) -> void:
		var is_blank: bool = (new_template_opt.get_item_metadata(new_template_opt.selected) == &"blank")
		if new_size_box != null:
			new_size_box.visible = is_blank
	)
	t_row.add_child(new_template_opt)
	vbox.add_child(t_row)

	var n_row := HBoxContainer.new()
	n_row.add_child(_make_lbl("地图名称", 12))
	new_name_edit = LineEdit.new()
	new_name_edit.text = "自定义秘境"
	new_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n_row.add_child(new_name_edit)
	vbox.add_child(n_row)

	var id_row := HBoxContainer.new()
	id_row.add_child(_make_lbl("地图 ID ", 12))
	new_id_edit = LineEdit.new()
	new_id_edit.text = "custom_arena_01"
	new_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_row.add_child(new_id_edit)
	vbox.add_child(id_row)

	# Custom World Size & Grid Precision section (visible for blank maps)
	new_size_box = VBoxContainer.new()
	new_size_box.add_theme_constant_override("separation", 6)
	vbox.add_child(new_size_box)

	new_size_box.add_child(HSeparator.new())
	new_size_box.add_child(_make_lbl("世界尺寸（米，总宽 × 总深，支持 10m ~ 4096m）", 12, GOLD_ACCENT))

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	var presets: Array[Dictionary] = [
		{"label": "28m", "w": 28.0, "cs_idx": 0},
		{"label": "64m", "w": 64.0, "cs_idx": 0},
		{"label": "256m", "w": 256.0, "cs_idx": 1},
		{"label": "512m", "w": 512.0, "cs_idx": 1},
		{"label": "1024m", "w": 1024.0, "cs_idx": 1},
		{"label": "2048m", "w": 2048.0, "cs_idx": 2},
	]
	for pr: Dictionary in presets:
		var pb := _make_btn(String(pr["label"]), 64, 26)
		var pw: float = float(pr["w"])
		var pcs: int = int(pr["cs_idx"])
		if pw == 1024.0:
			pb.add_theme_color_override("font_color", GOLD_ACCENT)
		pb.pressed.connect(func() -> void:
			new_width_spin.value = pw
			new_depth_spin.value = pw
			new_cell_size_opt.select(pcs)
			_update_new_map_grid_info()
		)
		preset_row.add_child(pb)
	new_size_box.add_child(preset_row)

	var wh_row := HBoxContainer.new()
	new_width_spin = _make_spin(MapFileSerializer.MIN_HALF_EXTENT * 2.0, MapFileSerializer.MAX_HALF_EXTENT * 2.0, 2.0, "宽 ")
	new_width_spin.suffix = "m"
	new_width_spin.value = 1024.0
	new_width_spin.value_changed.connect(func(_v: float) -> void: _update_new_map_grid_info())
	wh_row.add_child(new_width_spin)

	new_depth_spin = _make_spin(MapFileSerializer.MIN_HALF_EXTENT * 2.0, MapFileSerializer.MAX_HALF_EXTENT * 2.0, 2.0, "深 ")
	new_depth_spin.suffix = "m"
	new_depth_spin.value = 1024.0
	new_depth_spin.value_changed.connect(func(_v: float) -> void: _update_new_map_grid_info())
	wh_row.add_child(new_depth_spin)
	new_size_box.add_child(wh_row)

	var cs_row := HBoxContainer.new()
	cs_row.add_child(_make_lbl("地形格距", 12))
	new_cell_size_opt = OptionButton.new()
	new_cell_size_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_cell_size_opt.add_item("0.5m（精细 · 适合小中型竞技场）", 0)
	new_cell_size_opt.set_item_metadata(0, 0.5)
	new_cell_size_opt.add_item("1.0m（标准 · 推荐 256m~1024m 大地图）", 1)
	new_cell_size_opt.set_item_metadata(1, 1.0)
	new_cell_size_opt.add_item("2.0m（轻量 · 推荐 2048m+ 超大世界）", 2)
	new_cell_size_opt.set_item_metadata(2, 2.0)
	new_cell_size_opt.add_item("4.0m（超远景 · 4096m 极速地形）", 3)
	new_cell_size_opt.set_item_metadata(3, 4.0)
	new_cell_size_opt.select(1)
	new_cell_size_opt.item_selected.connect(func(_i: int) -> void: _update_new_map_grid_info())
	cs_row.add_child(new_cell_size_opt)
	new_size_box.add_child(cs_row)

	var th_row := HBoxContainer.new()
	th_row.add_child(_make_lbl("美术主题", 12))
	new_theme_opt = OptionButton.new()
	new_theme_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_theme_opt.add_item("残月神社 (shrine)", 0)
	new_theme_opt.set_item_metadata(0, &"shrine")
	new_theme_opt.add_item("鬼邸障子 (shoji_manor)", 1)
	new_theme_opt.set_item_metadata(1, &"shoji_manor")
	new_theme_opt.add_item("无边断桥 (abyss_bridges)", 2)
	new_theme_opt.set_item_metadata(2, &"abyss_bridges")
	new_theme_opt.add_item("镜冰寒潭 (frozen_lake)", 3)
	new_theme_opt.set_item_metadata(3, &"frozen_lake")
	new_theme_opt.add_item("朔风裂谷 (gale_canyon)", 4)
	new_theme_opt.set_item_metadata(4, &"gale_canyon")
	th_row.add_child(new_theme_opt)
	new_size_box.add_child(th_row)

	var nm_row := HBoxContainer.new()
	nm_row.add_child(_make_lbl("玩法模式", 12))
	new_mode_opt = OptionButton.new()
	new_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_mode_opt.add_item("竞技场对战 (arena)", 0)
	new_mode_opt.set_item_metadata(0, MapDefinition.MAP_MODE_ARENA)
	new_mode_opt.add_item("RPG 冒险箱庭 (adventure)", 1)
	new_mode_opt.set_item_metadata(1, MapDefinition.MAP_MODE_ADVENTURE)
	nm_row.add_child(new_mode_opt)
	new_size_box.add_child(nm_row)

	new_grid_info_lbl = _make_lbl("", 11, Color(0.62, 0.86, 0.72, 0.95))
	new_grid_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	new_size_box.add_child(new_grid_info_lbl)
	_update_new_map_grid_info()

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var row := HBoxContainer.new()
	var btn_ok := _make_btn("创建地图", 140, 34)
	btn_ok.add_theme_color_override("font_color", GOLD_ACCENT)
	btn_ok.pressed.connect(func() -> void:
		var tid: StringName = new_template_opt.get_item_metadata(new_template_opt.selected)
		var cid: String = new_id_edit.text.strip_edges().to_lower().replace(" ", "_")
		if cid.is_empty():
			cid = "custom_arena_01"
		var hs := Vector2(new_width_spin.value * 0.5, new_depth_spin.value * 0.5)
		var cs: float = float(new_cell_size_opt.get_item_metadata(new_cell_size_opt.selected))
		var th_id: StringName = new_theme_opt.get_item_metadata(new_theme_opt.selected)
		var mode_id: StringName = new_mode_opt.get_item_metadata(new_mode_opt.selected) if new_mode_opt != null else MapDefinition.MAP_MODE_ARENA
		editor.create_from_template(tid, StringName(cid), new_name_edit.text.strip_edges(), hs, cs, th_id)
		if tid == &"blank" and editor.map_def != null:
			editor.map_def.map_mode = mode_id
			editor.sync_ui()
		new_modal.visible = false
	)
	row.add_child(btn_ok)
	var btn_cancel := _make_btn("取消", 100, 34)
	btn_cancel.pressed.connect(func() -> void: new_modal.visible = false)
	row.add_child(btn_cancel)
	vbox.add_child(row)

func _update_new_map_grid_info() -> void:
	if new_grid_info_lbl == null or new_width_spin == null or new_depth_spin == null or new_cell_size_opt == null:
		return
	var w: float = new_width_spin.value
	var d: float = new_depth_spin.value
	var cs: float = float(new_cell_size_opt.get_item_metadata(new_cell_size_opt.selected))
	var gw: int = int(roundf(w / cs)) + 1
	var gh: int = int(roundf(d / cs)) + 1
	var chunks_x: int = ceili(float(gw - 1) / float(ArenaBuilder.TERRAIN_CHUNK_CELLS))
	var chunks_z: int = ceili(float(gh - 1) / float(ArenaBuilder.TERRAIN_CHUNK_CELLS))
	var stream_txt: String = "视距流式 LOD" if (chunks_x * chunks_z > ArenaBuilder.TERRAIN_STREAMING_THRESHOLD_CHUNKS) else "全量常驻"
	new_grid_info_lbl.text = "预计网格：%d × %d 顶点（%d×%d 分块 · %s · 空白平地零内存秒开）" % [gw, gh, chunks_x, chunks_z, stream_txt]

func _build_load_modal(root: Control) -> void:
	load_modal = PanelContainer.new()
	load_modal.name = "LoadMapModal"
	load_modal.visible = false
	load_modal.anchor_left = 0.5
	load_modal.anchor_top = 0.5
	load_modal.anchor_right = 0.5
	load_modal.anchor_bottom = 0.5
	load_modal.offset_left = -260
	load_modal.offset_top = -220
	load_modal.offset_right = 260
	load_modal.offset_bottom = 220
	load_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.08, 0.98)))
	root.add_child(load_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	load_modal.add_child(vbox)

	vbox.add_child(_make_lbl("管理与加载自定义地图 (user://maps/*.sbmap)", 15, GOLD_ACCENT))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	load_cards_vbox = VBoxContainer.new()
	load_cards_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_cards_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(load_cards_vbox)

	var row := HBoxContainer.new()
	var btn_ok := _make_btn("加载选中", 110, 32)
	btn_ok.pressed.connect(func() -> void:
		if not _selected_load_path.is_empty():
			editor.load_map_from_file(_selected_load_path)
			load_modal.visible = false
	)
	row.add_child(btn_ok)

	var btn_dup := _make_btn("复制副本", 92, 32)
	btn_dup.pressed.connect(func() -> void:
		if not _selected_load_path.is_empty():
			editor.duplicate_saved_map(_selected_load_path)
			open_load_modal()
	)
	row.add_child(btn_dup)

	var btn_del := _make_btn("删除文件", 92, 32)
	btn_del.add_theme_color_override("font_color", CRIMSON)
	btn_del.pressed.connect(func() -> void:
		if not _selected_load_path.is_empty():
			editor.delete_saved_map(_selected_load_path)
			_selected_load_path = ""
			open_load_modal()
	)
	row.add_child(btn_del)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)

	var btn_cancel := _make_btn("关闭", 80, 32)
	btn_cancel.pressed.connect(func() -> void: load_modal.visible = false)
	row.add_child(btn_cancel)
	vbox.add_child(row)

func _build_unsaved_modal(root: Control) -> void:
	unsaved_modal = PanelContainer.new()
	unsaved_modal.name = "UnsavedConfirmModal"
	unsaved_modal.visible = false
	unsaved_modal.anchor_left = 0.5
	unsaved_modal.anchor_top = 0.5
	unsaved_modal.anchor_right = 0.5
	unsaved_modal.anchor_bottom = 0.5
	unsaved_modal.offset_left = -210
	unsaved_modal.offset_top = -86
	unsaved_modal.offset_right = 210
	unsaved_modal.offset_bottom = 86
	unsaved_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.05, 0.06, 0.98), CRIMSON))
	root.add_child(unsaved_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	unsaved_modal.add_child(vbox)

	vbox.add_child(_make_lbl("当前地图存在未保存的修改", 15, WARN_AMBER))
	vbox.add_child(_make_lbl("离开或切换地图前，是否先保存当前 .sbmap 进度？", 12, PAPER_WHITE))

	var row := HBoxContainer.new()
	var btn_save_go := _make_btn("保存并继续", 120, 32)
	btn_save_go.add_theme_color_override("font_color", JADE_OK)
	btn_save_go.pressed.connect(func() -> void:
		editor.save_current_map()
		unsaved_modal.visible = false
		_execute_pending_unsaved_action()
	)
	row.add_child(btn_save_go)

	var btn_discard := _make_btn("放弃修改", 104, 32)
	btn_discard.add_theme_color_override("font_color", CRIMSON)
	btn_discard.pressed.connect(func() -> void:
		editor.is_dirty = false
		unsaved_modal.visible = false
		_execute_pending_unsaved_action()
	)
	row.add_child(btn_discard)

	var btn_cancel := _make_btn("取消", 80, 32)
	btn_cancel.pressed.connect(func() -> void:
		_pending_unsaved_action = &""
		unsaved_modal.visible = false
	)
	row.add_child(btn_cancel)
	vbox.add_child(row)

func _build_help_modal(root: Control) -> void:
	help_modal = PanelContainer.new()
	help_modal.name = "HelpShortcutsModal"
	help_modal.visible = false
	help_modal.anchor_left = 0.5
	help_modal.anchor_top = 0.5
	help_modal.anchor_right = 0.5
	help_modal.anchor_bottom = 0.5
	help_modal.offset_left = -240
	help_modal.offset_top = -185
	help_modal.offset_right = 240
	help_modal.offset_bottom = 185
	help_modal.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.06, 0.08, 0.98), GOLD_ACCENT))
	root.add_child(help_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	help_modal.add_child(vbox)

	vbox.add_child(_make_lbl("造境 · 地图工坊快捷键速查", 15, GOLD_ACCENT))
	var lines: Array[String] = [
		"【视角】 WASD / 中键拖拽：平移  |  右键拖拽：旋转  |  滚轮：缩放  |  F：重置视角",
		"【画刷】 1-7：切换 7 种画刷  |  [/] 或 Ctrl+滚轮：调半径  |  Shift+滚轮：调强度",
		"【雕刻】 左键拖拽：雕刻  |  Shift+左键：反转  |  Alt+左键：吸取整平目标高度",
		"【斜坡】 按 5 切两点斜坡：左键按住从起点拖向终点，松手自动限坡生成",
		"【物体】 V：点选与左键拖拽  |  Alt：临时关闭网格吸附  |  R：旋转90°  |  Ctrl+D：复制  |  Del：删除",
		"【视图】 G：坡度热力图  |  H：隐藏/显示全部界面纯享 3D 预览",
		"【流程】 Ctrl+Z / Ctrl+Y：撤销/重做  |  Ctrl+S：保存  |  F5：一键试玩  |  Shift+F5：相机处空降试玩  |  Esc：返回",
	]
	for ln: String in lines:
		var l := _make_lbl(ln, 12, PAPER_WHITE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(l)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(sp)
	var btn_ok := _make_btn("知道了", 110, 30)
	btn_ok.pressed.connect(func() -> void: help_modal.visible = false)
	vbox.add_child(btn_ok)

func ask_unsaved_confirm(action_id: StringName) -> void:
	_pending_unsaved_action = action_id
	unsaved_modal.visible = true

func _execute_pending_unsaved_action() -> void:
	var act: StringName = _pending_unsaved_action
	_pending_unsaved_action = &""
	match act:
		&"exit": editor.request_exit()
		&"new": open_new_modal()
		&"load": open_load_modal()
		&"close": editor.close_current_map()

func open_new_modal() -> void:
	new_modal.visible = true

func open_load_modal() -> void:
	for ch in load_cards_vbox.get_children():
		ch.queue_free()
		load_cards_vbox.remove_child(ch)
	_load_card_buttons.clear()
	_selected_load_path = ""
	var files: Array[String] = editor.list_saved_sbmap_files()
	if files.is_empty():
		load_cards_vbox.add_child(_make_lbl("暂无已保存的自定义地图 (user://maps/)", 13, Color(0.70, 0.72, 0.76)))
	else:
		for fpath: String in files:
			var meta: Dictionary = editor.get_saved_map_metadata(fpath)
			var card := Button.new()
			card.toggle_mode = true
			card.custom_minimum_size = Vector2(0, 62)
			card.focus_mode = Control.FOCUS_NONE
			card.alignment = HORIZONTAL_ALIGNMENT_LEFT
			card.text = "  %s  (%s)\n  ID: %s · 主题: %s" % [
				String(meta.get("name", "")),
				String(meta.get("size_text", "")),
				String(meta.get("map_id", meta.get("file", ""))),
				String(meta.get("theme", "")),
			]
			var thumb_path: String = String(meta.get("thumb", ""))
			if not thumb_path.is_empty() and FileAccess.file_exists(thumb_path):
				var img := Image.load_from_file(thumb_path)
				if img != null and not img.is_empty():
					img.resize(84, 48, Image.INTERPOLATE_BILINEAR)
					card.icon = ImageTexture.create_from_image(img)
			card.pressed.connect(func() -> void:
				_selected_load_path = fpath
				for k: String in _load_card_buttons.keys():
					(_load_card_buttons[k] as Button).set_pressed_no_signal(k == fpath)
			)
			load_cards_vbox.add_child(card)
			_load_card_buttons[fpath] = card
	load_modal.visible = true

func set_preview_hidden(hidden: bool) -> void:
	var has_map: bool = editor != null and editor.map_def != null
	top_bar.visible = not hidden
	if context_bar != null:
		context_bar.visible = (not hidden) and has_map
	left_panel.visible = (not hidden) and has_map
	right_panel.visible = (not hidden) and has_map
	bot_bar.visible = not hidden
	if hidden:
		val_drawer.visible = false
		if rand_popover != null:
			rand_popover.visible = false
		if scatter_popover != null:
			scatter_popover.visible = false

func sync_header_dirty() -> void:
	if editor == null or title_lbl == null:
		return
	if editor.map_def == null:
		title_lbl.text = "造境 · 地图工坊"
		return
	var star: String = " *" if editor.is_dirty else ""
	var hs: Vector2 = editor.map_def.get_effective_half_size()
	title_lbl.text = "造境 · %s (%.0f×%.0fm)%s" % [editor.map_def.display_name, hs.x * 2.0, hs.y * 2.0, star]

func update_validation_drawer(res: Dictionary, open_drawer: bool = true) -> void:
	if val_issues_vbox == null or val_summary_lbl == null:
		return
	for ch in val_issues_vbox.get_children():
		ch.queue_free()
		val_issues_vbox.remove_child(ch)
	var ok: bool = bool(res.get("ok", false))
	var ratio: float = float(res.get("walkable_ratio", 0.0)) * 100.0
	val_summary_lbl.text = "体检通过 · 可走 %.0f%%" % ratio if ok else "体检未通过 · 可走 %.0f%%" % ratio
	val_summary_lbl.add_theme_color_override("font_color", JADE_OK if ok else CRIMSON)

	var issues: Array = res.get("issues", [])
	if issues.is_empty():
		val_issues_vbox.add_child(_make_lbl("全部检查通过，无错误或警告！", 12, JADE_OK))
	else:
		for iss_v: Variant in issues:
			if not (iss_v is Dictionary):
				continue
			var iss: Dictionary = iss_v as Dictionary
			var is_err: bool = (iss.get("severity", &"warning") == &"error")
			var msg: String = String(iss.get("message", ""))
			var has_p: bool = bool(iss.get("has_pos", false))
			var pos: Vector2 = iss.get("pos", Vector2.ZERO)
			var btn := _make_btn(("%s %s%s" % ["[错]" if is_err else "[警]", msg, "  [定位]" if has_p else ""]), 260, 28)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.add_theme_color_override("font_color", CRIMSON if is_err else WARN_AMBER)
			if has_p:
				btn.pressed.connect(func() -> void: editor.focus_camera_on(pos))
			val_issues_vbox.add_child(btn)
	if open_drawer:
		val_drawer.visible = true

func _on_tab_changed(tab_idx: int) -> void:
	if tab_idx == 2:
		refresh_trigger_panel()
	if rpg_story_panel != null:
		rpg_story_panel.sync_from_map()

func _build_trigger_payload_from_ui() -> Dictionary:
	var ev_types: Array[StringName] = [
		&"on_actor_enter_zone", &"on_actor_exit_zone", &"on_round_start",
		&"on_tick_interval", &"on_actor_killed", &"on_breakable_destroyed",
		&"on_puzzle_target_hit", &"on_var_changed",
	]
	var ev_type: StringName = ev_types[clampi(trig_ev_opt.selected, 0, ev_types.size() - 1)]
	var zid: StringName = StringName(trig_zone_opt.get_item_text(trig_zone_opt.selected)) if trig_zone_opt.item_count > 0 and trig_zone_opt.selected >= 0 else &""
	var target_id: StringName = StringName(trig_target_opt.get_item_text(trig_target_opt.selected)) if trig_target_opt.item_count > 0 and trig_target_opt.selected >= 0 else &""

	var ev_dict: Dictionary = {"type": ev_type}
	if ev_type == &"on_actor_enter_zone" or ev_type == &"on_actor_exit_zone":
		ev_dict["zone_id"] = zid
	elif ev_type == &"on_tick_interval":
		ev_dict["interval_ticks"] = maxi(10, int(roundf(trig_interval_spin.value * 60.0)))
	elif ev_type == &"on_breakable_destroyed":
		ev_dict["obstacle_id"] = target_id
	elif ev_type == &"on_puzzle_target_hit":
		ev_dict["target_id"] = target_id
	elif ev_type == &"on_var_changed":
		ev_dict["name"] = trig_banner_edit.text.strip_edges() if not trig_banner_edit.text.strip_edges().is_empty() else "puzzle_count"

	var act_dict: Dictionary = {}
	match trig_act_opt.selected:
		0: act_dict = {"type": &"set_obstacle_active", "obstacle_id": target_id, "active": false}
		1: act_dict = {"type": &"set_obstacle_active", "obstacle_id": target_id, "active": true}
		2: act_dict = {"type": &"hazard_strike", "zone_id": zid, "telegraph_ticks": maxi(15, int(roundf(trig_telegraph_spin.value * 60.0))), "label": trig_banner_edit.text.strip_edges() if not trig_banner_edit.text.strip_edges().is_empty() else "机关致命"}
		3:
			var rad: float = deg_to_rad(trig_wind_deg_spin.value)
			act_dict = {"type": &"toggle_wind", "active": true, "dir": Vector2(cos(rad), sin(rad))}
		4: act_dict = {"type": &"toggle_wind", "active": false, "dir": Vector2.ZERO}
		5: act_dict = {"type": &"show_banner", "text": trig_banner_edit.text.strip_edges() if not trig_banner_edit.text.strip_edges().is_empty() else "机关已触发！"}
		6: act_dict = {"type": &"teleport_actor", "zone_id": zid}
		7: act_dict = {"type": &"spawn_relic"}
		_: act_dict = {"type": &"add_var", "name": trig_banner_edit.text.strip_edges() if not trig_banner_edit.text.strip_edges().is_empty() else "puzzle_count", "delta": 1.0}

	var extra_opts: Dictionary = {
		"once": trig_once_chk.button_pressed,
		"cooldown_ticks": maxi(0, int(roundf(trig_cd_spin.value * 60.0))),
	}
	return {"event": ev_dict, "action": act_dict, "opts": extra_opts}

func _on_add_trigger_pressed() -> void:
	var p: Dictionary = _build_trigger_payload_from_ui()
	editor.add_trigger_rule(p["event"], p["action"], p["opts"])

func _on_update_trigger_pressed() -> void:
	var sel: PackedInt32Array = trigger_list.get_selected_items()
	if sel.is_empty():
		return
	var p: Dictionary = _build_trigger_payload_from_ui()
	editor.update_trigger_rule(sel[0], p["event"], p["action"], p["opts"])

func _on_trigger_list_selected(idx: int) -> void:
	editor.set_selected_trigger_idx(idx)
	btn_trig_update.disabled = (idx < 0 or editor.map_def == null or idx >= editor.map_def.map_triggers.size())
	if btn_trig_update.disabled:
		return
	var t: Dictionary = editor.map_def.map_triggers[idx]
	trig_once_chk.set_pressed_no_signal(bool(t.get("once", false)))
	trig_cd_spin.set_value_no_signal(float(int(t.get("cooldown_ticks", 30))) / 60.0)
	var ev: Dictionary = t.get("event", {})
	var ev_types: Array[StringName] = [
		&"on_actor_enter_zone", &"on_actor_exit_zone", &"on_round_start",
		&"on_tick_interval", &"on_actor_killed", &"on_breakable_destroyed",
		&"on_puzzle_target_hit", &"on_var_changed",
	]
	var ev_idx: int = ev_types.find(StringName(String(ev.get("type", ""))))
	if ev_idx >= 0:
		trig_ev_opt.select(ev_idx)
	if ev.has("interval_ticks"):
		trig_interval_spin.set_value_no_signal(float(int(ev.get("interval_ticks", 180))) / 60.0)
	_select_option_by_text(trig_zone_opt, String(ev.get("zone_id", "")))
	var acts: Array = t.get("actions", [])
	if not acts.is_empty() and acts[0] is Dictionary:
		var act: Dictionary = acts[0] as Dictionary
		var atype: StringName = StringName(String(act.get("type", "")))
		match atype:
			&"set_obstacle_active":
				trig_act_opt.select(1 if bool(act.get("active", false)) else 0)
				_select_option_by_text(trig_target_opt, String(act.get("obstacle_id", "")))
			&"hazard_strike":
				trig_act_opt.select(2)
				_select_option_by_text(trig_zone_opt, String(act.get("zone_id", "")))
				trig_telegraph_spin.set_value_no_signal(float(int(act.get("telegraph_ticks", 90))) / 60.0)
				trig_banner_edit.text = String(act.get("label", "机关致命"))
			&"toggle_wind":
				trig_act_opt.select(3 if bool(act.get("active", true)) else 4)
				var wd: Vector2 = act.get("dir", Vector2(0.0, 1.0))
				if wd.length_squared() > 0.001:
					trig_wind_deg_spin.set_value_no_signal(fposmod(rad_to_deg(atan2(wd.y, wd.x)), 360.0))
			&"show_banner":
				trig_act_opt.select(5)
				trig_banner_edit.text = String(act.get("text", "机关已触发！"))
			&"teleport_actor":
				trig_act_opt.select(6)
				_select_option_by_text(trig_zone_opt, String(act.get("zone_id", "")))
			&"spawn_relic":
				trig_act_opt.select(7)

func _select_option_by_text(opt: OptionButton, txt: String) -> void:
	if txt.is_empty() or opt == null:
		return
	for i in range(opt.item_count):
		if opt.get_item_text(i) == txt:
			opt.select(i)
			return

func _on_del_trigger_pressed() -> void:
	var sel: PackedInt32Array = trigger_list.get_selected_items()
	if not sel.is_empty():
		editor.remove_trigger_rule(sel[0])
		btn_trig_update.disabled = true

func sync_from_editor() -> void:
	if editor == null:
		return
	var has_map: bool = editor.map_def != null
	sync_header_dirty()

	if welcome_panel != null:
		welcome_panel.visible = not has_map
	if context_bar != null:
		context_bar.visible = has_map and not editor.ui_hidden_preview
	left_panel.visible = has_map and not editor.ui_hidden_preview
	right_panel.visible = has_map and not editor.ui_hidden_preview
	if not has_map:
		if val_drawer != null:
			val_drawer.visible = false
		if rand_popover != null:
			rand_popover.visible = false
		if scatter_popover != null:
			scatter_popover.visible = false

	btn_save.disabled = not has_map
	if btn_close_map != null:
		btn_close_map.disabled = not has_map
	btn_symmetry.disabled = not has_map
	btn_heatmap.disabled = not has_map
	btn_labels.disabled = not has_map
	btn_grid.disabled = not has_map
	if btn_fog != null:
		btn_fog.disabled = not has_map
		btn_fog.text = "雾效: 开" if editor.editor_fog_on else "雾效: 关"
	if btn_val != null:
		btn_val.disabled = not has_map
	btn_playtest.disabled = not has_map

	if not has_map:
		btn_undo.disabled = true
		btn_redo.disabled = true
		status_label.text = "当前未加载任何地图 — 请点击「新建地图」（支持 10m ~ 4096m 稀疏分块大世界）或「打开已有地图」"
		status_label.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86))
		return

	var m: MapDefinition = editor.map_def
	btn_undo.disabled = not editor.history.can_undo()
	btn_redo.disabled = not editor.history.can_redo()
	var sym_labels: Dictionary = {
		&"none": "对称: 关",
		&"rot180": "对称: 180°",
		&"mirror_x": "对称: 左右X",
		&"mirror_z": "对称: 前后Z",
		&"quad": "对称: 四象限",
	}
	btn_symmetry.text = String(sym_labels.get(editor.get_effective_symmetry_mode(), "对称: 关"))
	btn_heatmap.text = "热力: 开" if editor.slope_heatmap_on else "热力 [G]"
	btn_labels.text = "标签: 开" if editor.show_world_labels else "标签: 关"
	btn_grid.text = "网格: 开" if editor.show_grid_overlay else "网格: 关"
	if btn_reach_toggle != null:
		btn_reach_toggle.text = "孤岛标红: 开" if editor.show_reachability_overlay else "孤岛标红: 关"
	if btn_trig_links != null:
		btn_trig_links.text = "3D连线: 开" if editor.show_trigger_links else "3D连线: 关"

	var max_r: float = editor.get_max_brush_radius()
	radius_slider.max_value = max_r
	editor.brush_radius = clampf(editor.brush_radius, 0.8, max_r)
	radius_slider.set_value_no_signal(editor.brush_radius)
	radius_val_lbl.text = "%.1fm" % editor.brush_radius
	strength_slider.set_value_no_signal(editor.brush_strength)
	strength_val_lbl.text = "%.2f" % editor.brush_strength
	if flatten_auto_check != null:
		flatten_auto_check.set_pressed_no_signal(editor.flatten_auto_pick)
	if ramp_clamp_check != null:
		ramp_clamp_check.set_pressed_no_signal(editor.ramp_clamp_slope)
	if noise_scale_slider != null:
		noise_scale_slider.set_value_no_signal(editor.noise_scale)
		noise_scale_lbl.text = "%.2f" % editor.noise_scale

	for bid: StringName in brush_buttons.keys():
		var b: Button = brush_buttons[bid]
		var active: bool = (editor.tool_mode == &"sculpt" and editor.active_brush == bid) or (editor.tool_mode == &"select" and bid == &"select")
		b.set_pressed_no_signal(active)
	for pid: StringName in prefab_buttons.keys():
		var pb: Button = prefab_buttons[pid]
		pb.set_pressed_no_signal(editor.tool_mode == &"place" and editor.active_prefab_id == pid)

	if editor.selected_obj_ref.is_empty():
		selected_obj_lbl.text = "当前未选中物体 (按V点选拖拽 · Alt+左键吸管)"
	else:
		selected_obj_lbl.text = "已选: %s (%s)" % [String(editor.selected_obj_ref.get("id", "")), String(editor.selected_obj_ref.get("array", ""))]

	if prefab_keep_placing_chk != null:
		prefab_keep_placing_chk.set_pressed_no_signal(editor.keep_placing_after_place)
	if prefab_cont_chk != null:
		prefab_cont_chk.set_pressed_no_signal(editor.continuous_place_enabled)
		prefab_cont_chk.disabled = not editor.keep_placing_after_place
	if prefab_snap_opt != null:
		for si in range(prefab_snap_opt.item_count):
			if absf(float(prefab_snap_opt.get_item_metadata(si)) - editor.placement_snap_step) < 0.01:
				prefab_snap_opt.select(si)
				break
	if prefab_rot_step_opt != null:
		for ri in range(prefab_rot_step_opt.item_count):
			if absf(float(prefab_rot_step_opt.get_item_metadata(ri)) - editor.rotation_step_deg) < 0.1:
				prefab_rot_step_opt.select(ri)
				break
	if prefab_yaw_lbl != null:
		prefab_yaw_lbl.text = "%.0f°" % editor.get_effective_placement_yaw_deg()
	if prefab_rand_scale_chk != null:
		_syncing_rand_ui = true
		prefab_rand_scale_chk.set_pressed_no_signal(editor.random_scale_enabled)
		prefab_rand_smin_spin.set_value_no_signal(editor.random_scale_min)
		prefab_rand_smax_spin.set_value_no_signal(editor.random_scale_max)
		prefab_rand_rot_chk.set_pressed_no_signal(editor.random_rot_enabled)
		for rmi in range(prefab_rand_rot_opt.item_count):
			if (prefab_rand_rot_opt.get_item_metadata(rmi) as StringName) == editor.random_rot_mode:
				prefab_rand_rot_opt.select(rmi)
				break
		_syncing_rand_ui = false
	if btn_rand_popover != null:
		if editor.random_scale_enabled or editor.random_rot_enabled:
			var r_tag: String = ""
			if editor.random_scale_enabled:
				r_tag += "%.1f~%.1f×" % [editor.random_scale_min, editor.random_scale_max]
			if editor.random_rot_enabled:
				r_tag += (" · 旋" if not r_tag.is_empty() else "随机旋")
			btn_rand_popover.text = "%s ▾" % r_tag
		else:
			btn_rand_popover.text = "随机变换 ▾"
	if prefab_scatter_chk != null:
		_syncing_scatter_ui = true
		prefab_scatter_chk.set_pressed_no_signal(editor.scatter_enabled)
		prefab_scatter_rad_spin.set_value_no_signal(editor.scatter_radius)
		prefab_scatter_dens_spin.set_value_no_signal(float(editor.scatter_density))
		prefab_scatter_space_spin.set_value_no_signal(editor.scatter_min_spacing)
		prefab_scatter_water_chk.set_pressed_no_signal(editor.scatter_avoid_water)
		prefab_scatter_steep_chk.set_pressed_no_signal(editor.scatter_avoid_steep)
		prefab_scatter_obs_chk.set_pressed_no_signal(editor.scatter_avoid_obstacles)
		if editor.scatter_pool_ids.is_empty():
			prefab_scatter_pool_lbl.text = "单款撒播"
		else:
			prefab_scatter_pool_lbl.text = "混合池: %d 项" % editor.scatter_pool_ids.size()
		if btn_scatter_popover != null:
			if editor.scatter_enabled:
				btn_scatter_popover.text = "R%.0f 密%d ▾" % [editor.scatter_radius, editor.scatter_density]
			else:
				btn_scatter_popover.text = "散布参数 ▾"
		_syncing_scatter_ui = false
	_refresh_recent_prefabs()
	_refresh_outliner()

	_sync_inspector()

	if name_edit.text != m.display_name:
		name_edit.text = m.display_name
	if id_edit.text != String(m.map_id):
		id_edit.text = String(m.map_id)
	_syncing_settings = true
	var theme_ids: Array[StringName] = [&"shrine", &"shoji_manor", &"abyss_bridges", &"frozen_lake", &"gale_canyon"]
	var th_i: int = theme_ids.find(m.theme_id)
	if th_i >= 0:
		theme_opt.select(th_i)
	if map_mode_opt != null:
		map_mode_opt.select(1 if m.is_adventure_mode() else 0)
	if adv_cfg_box != null:
		adv_cfg_box.visible = m.is_adventure_mode()
		var acfg: Dictionary = m.adventure_config
		var stitle: String = String(acfg.get("start_title", ""))
		if adv_title_edit != null and adv_title_edit.text != stitle:
			adv_title_edit.text = stitle
		if adv_sub_spin != null:
			adv_sub_spin.set_value_no_signal(float(int(acfg.get("start_substitutes", 1))))
		if adv_hour_spin != null:
			adv_hour_spin.set_value_no_signal(float(acfg.get("start_hour", 8.0)))
		if adv_daylen_spin != null:
			adv_daylen_spin.set_value_no_signal(float(acfg.get("day_length_seconds", 720.0)))
		if adv_start_wep_opt != null:
			var sw_arr: Array = acfg.get("start_weapons", [])
			var first_sw: StringName = StringName(String(sw_arr[0])) if not sw_arr.is_empty() else &""
			adv_start_wep_opt.select(maxi(0, _adv_start_wep_ids.find(first_sw)))
		var sg_arr: Array = acfg.get("start_gear", [])
		var sg_set: Dictionary = {}
		for gv: Variant in sg_arr:
			sg_set[StringName(String(gv))] = true
		for gid: StringName in adv_gear_chks.keys():
			(adv_gear_chks[gid] as CheckBox).set_pressed_no_signal(sg_set.has(gid))
	_syncing_settings = false
	var hs: Vector2 = m.get_effective_half_size()
	half_w_spin.set_value_no_signal(hs.x)
	half_h_spin.set_value_no_signal(hs.y)
	if m.terrain != null and m.terrain.is_valid():
		slope_slider.set_value_no_signal(m.terrain.max_walkable_slope_deg)
		slope_val_lbl.text = "%.0f°" % m.terrain.max_walkable_slope_deg
		water_spin.min_value = m.terrain.min_height - 1.0
		water_spin.max_value = m.terrain.max_height
		water_spin.set_value_no_signal(m.terrain.water_level)
		flatten_h_spin.min_value = m.terrain.min_height
		flatten_h_spin.max_value = m.terrain.max_height
		flatten_h_spin.set_value_no_signal(clampf(editor.flatten_target_height, m.terrain.min_height, m.terrain.max_height))
		if min_height_spin != null and max_height_spin != null:
			min_height_spin.set_value_no_signal(m.terrain.min_height)
			max_height_spin.set_value_no_signal(m.terrain.max_height)
	if script_edit.text != m.map_script:
		script_edit.text = m.map_script
	refresh_trigger_panel()
	if rpg_story_panel != null:
		rpg_story_panel.sync_from_map()

func _sync_inspector() -> void:
	if insp_body == null:
		return
	var info: Dictionary = MapPrefabCatalog.get_object_info(editor.map_def, editor.selected_obj_ref)
	if info.is_empty():
		insp_empty_lbl.visible = true
		insp_body.visible = false
		insp_title_lbl.text = "属性检视器"
		return
	_syncing_inspector = true
	insp_empty_lbl.visible = false
	insp_body.visible = true
	insp_title_lbl.text = "检视 · %s" % String(info.get("label", info.get("id", "")))
	insp_id_row.visible = bool(info.get("has_id", false))
	insp_id_edit.text = String(info.get("id", ""))
	var has_kind: bool = bool(info.get("has_kind", false))
	if insp_kind_row != null and insp_kind_opt != null:
		insp_kind_row.visible = has_kind
		if has_kind:
			insp_kind_opt.clear()
			_insp_kind_values.clear()
			var opts: Array[Dictionary] = MapPrefabCatalog.get_kind_options_for_array(info.get("array", &""))
			var cur_kind: StringName = StringName(String(info.get("kind", "")))
			var sel_ki: int = 0
			for ki in range(opts.size()):
				var kv: StringName = opts[ki]["kind"]
				insp_kind_opt.add_item(String(opts[ki]["label"]), ki)
				_insp_kind_values.append(kv)
				if kv == cur_kind:
					sel_ki = ki
			if not _insp_kind_values.is_empty():
				insp_kind_opt.select(sel_ki)
	if insp_shape_row != null and insp_shape_opt != null:
		var has_shape: bool = bool(info.get("has_shape", false))
		insp_shape_row.visible = has_shape
		if has_shape:
			insp_shape_opt.select(1 if StringName(String(info.get("shape", "box"))) == &"circle" else 0)
	var p: Vector2 = info.get("pos", Vector2.ZERO)
	insp_pos_x.set_value_no_signal(p.x)
	insp_pos_z.set_value_no_signal(p.y)
	insp_size_row.visible = bool(info.get("can_resize", false))
	var max_sz_ui: float = 1024.0 if bool(info.get("is_rpg_region", false)) else 40.0
	insp_size_w.max_value = max_sz_ui
	insp_size_d.max_value = max_sz_ui
	var sz: Vector2 = info.get("size", Vector2(2.0, 2.0))
	insp_size_w.set_value_no_signal(sz.x)
	insp_size_d.set_value_no_signal(sz.y)
	if insp_yaw_row != null:
		insp_yaw_row.visible = bool(info.get("has_yaw", false))
		insp_yaw_spin.set_value_no_signal(float(info.get("yaw_deg", 0.0)))
	if insp_scale_row != null:
		insp_scale_row.visible = bool(info.get("has_scale", false))
		insp_scale_spin.set_value_no_signal(float(info.get("scale", 1.0)))
		insp_scaley_spin.set_value_no_signal(float(info.get("scale_y", 1.0)))
	if insp_seed_row != null:
		insp_seed_row.visible = bool(info.get("has_seed", false))
		insp_seed_spin.set_value_no_signal(float(int(info.get("seed", 0))))
	insp_height_row.visible = bool(info.get("has_height", false))
	insp_height_spin.set_value_no_signal(float(info.get("height", 2.0)))
	insp_ramp_row.visible = bool(info.get("has_ramp_heights", false))
	insp_ramp_low_spin.set_value_no_signal(float(info.get("low_height", 0.0)))
	insp_ramp_high_spin.set_value_no_signal(float(info.get("high_height", 2.0)))
	insp_radius_row.visible = bool(info.get("has_radius", false))
	insp_radius_spin.set_value_no_signal(float(info.get("radius", 1.7)))
	var has_refl: bool = bool(info.get("has_reflective", false))
	var has_act: bool = bool(info.get("has_active", false))
	insp_flags_row.visible = has_refl or has_act
	insp_reflective_chk.visible = has_refl
	insp_reflective_chk.set_pressed_no_signal(bool(info.get("reflective", false)))
	insp_active_chk.visible = has_act
	insp_active_chk.set_pressed_no_signal(bool(info.get("active", true)))
	insp_btn_dup.disabled = not bool(info.get("can_duplicate", false))
	insp_btn_del.disabled = not bool(info.get("can_delete", false))
	if insp_btn_ground != null:
		insp_btn_ground.visible = bool(info.get("can_snap_ground", false))
	if insp_btn_pair_col != null:
		var is_solid_bldg: bool = (info.get("array", &"") == &"decor_props" and StringName(String(info.get("kind", ""))) in [&"machiya_house", &"tea_house", &"shrine_hall", &"watchtower", &"dobei_wall", &"dobei_corner", &"bamboo_fence"])
		insp_btn_pair_col.visible = is_solid_bldg
	if insp_rpg_box != null:
		var is_rpg_e: bool = bool(info.get("is_rpg_entity", false))
		var is_rpg_r: bool = bool(info.get("is_rpg_region", false))
		insp_rpg_box.visible = is_rpg_e or is_rpg_r
		if is_rpg_r:
			insp_rpg_type_lbl.text = "RPG 命名区域属性"
			insp_rpg_name_row.visible = true
			insp_rpg_name_edit.text = String(info.get("region_name", ""))
			insp_rpg_reg_sub_row.visible = true
			insp_rpg_reg_sub_edit.text = String(info.get("region_subtitle", ""))
			for r_hide: Control in [
				insp_rpg_skin_row, insp_rpg_dlg_row, insp_rpg_act_dlg_row, insp_rpg_done_dlg_row, insp_rpg_quest_row,
				insp_rpg_move_row, insp_rpg_patrol_row, insp_rpg_wait_row,
				insp_rpg_sched_chk, insp_rpg_sched_row,
				insp_rpg_item_row, insp_rpg_item_cnt_row, insp_rpg_vkind_row,
				insp_rpg_gather_row, insp_rpg_respawn_row, insp_rpg_req_quest_row,
				insp_rpg_unlock_wep_row, insp_rpg_unlock_gear_row, insp_rpg_ilbl_row,
				insp_rpg_inspect_row, insp_rpg_req_item_row, insp_rpg_consume_chk, insp_rpg_rew_item_row,
				insp_rpg_repeat_chk, insp_rpg_tag_row, insp_rpg_en_wep_row, insp_rpg_en_tier_row,
				insp_rpg_dummy_chk, insp_rpg_aggro_row, insp_rpg_drop_row, insp_rpg_refill_row,
				insp_rpg_obs_row, insp_rpg_wep_row, insp_rpg_trad_row, insp_rpg_lvar_row,
				insp_rpg_reset_row, insp_rpg_bounce_chk
			]:
				r_hide.visible = false
		elif is_rpg_e:
			var et: StringName = info.get("entity_type", &"npc")
			var et_labels: Dictionary = {
				&"npc": "RPG 村民 / NPC 属性",
				&"enemy_spawner": "RPG 敌人刷怪点属性",
				&"collectible": "RPG 采集物属性",
				&"quest_object": "RPG 任务交互物属性",
				&"checkpoint": "RPG 地藏检查点属性",
				&"puzzle_target": "RPG 机关铜锣靶属性",
			}
			insp_rpg_type_lbl.text = String(et_labels.get(et, "RPG 实体属性"))
			insp_rpg_name_row.visible = true
			insp_rpg_name_edit.text = String(info.get("display_name", ""))
			insp_rpg_reg_sub_row.visible = false

			var is_npc: bool = (et == &"npc")
			var is_en: bool = (et == &"enemy_spawner")
			var has_ai_sched: bool = (is_npc or is_en)
			insp_rpg_skin_row.visible = has_ai_sched
			if has_ai_sched:
				var cur_sk: StringName = StringName(String(info.get("skin_id", "komuso_flute" if is_npc else "ronin_kasa")))
				var ski: int = _insp_rpg_skin_ids.find(cur_sk)
				insp_rpg_skin_opt.select(maxi(0, ski))

			insp_rpg_dlg_row.visible = is_npc
			insp_rpg_act_dlg_row.visible = is_npc
			insp_rpg_done_dlg_row.visible = is_npc
			insp_rpg_quest_row.visible = is_npc
			if is_npc:
				_fill_dialogue_option(insp_rpg_dlg_opt, _insp_rpg_dlg_ids, StringName(String(info.get("dialogue_id", ""))), "(无对话)")
				_fill_dialogue_option(insp_rpg_act_dlg_opt, _insp_rpg_act_dlg_ids, StringName(String(info.get("active_dialogue_id", ""))), "(默认进行中提示)")
				_fill_dialogue_option(insp_rpg_done_dlg_opt, _insp_rpg_done_dlg_ids, StringName(String(info.get("completed_dialogue_id", ""))), "(沿用默认对话)")
				_fill_quest_option(insp_rpg_quest_opt, _insp_rpg_quest_ids, StringName(String(info.get("quest_id", ""))), "(无直接关联任务)")

			insp_rpg_move_row.visible = has_ai_sched
			insp_rpg_patrol_row.visible = has_ai_sched
			insp_rpg_wait_row.visible = has_ai_sched
			insp_rpg_sched_chk.visible = has_ai_sched
			insp_rpg_sched_row.visible = has_ai_sched
			if has_ai_sched:
				var mmodes: Array[StringName] = [&"fixed", &"patrol_loop", &"patrol_pingpong"]
				var mi: int = mmodes.find(StringName(String(info.get("move_mode", "fixed"))))
				insp_rpg_move_opt.select(maxi(0, mi))
				var wp_arr: Array = info.get("patrol_waypoints", [])
				insp_rpg_patrol_lbl.text = "路点:%d" % wp_arr.size()
				insp_rpg_patrol_pick_btn.text = "点选中..." if editor.patrol_pick_mode else "+点选"
				insp_rpg_patrol_pick_btn.add_theme_color_override("font_color", GOLD_ACCENT if editor.patrol_pick_mode else PAPER_WHITE)
				insp_rpg_wait_spin.set_value_no_signal(float(info.get("patrol_wait_sec", 1.5)))
				insp_rpg_sched_chk.set_pressed_no_signal(bool(info.get("schedule_enabled", false)))
				insp_rpg_sched_start_spin.set_value_no_signal(float(info.get("schedule_start_hour", 6.0)))
				insp_rpg_sched_end_spin.set_value_no_signal(float(info.get("schedule_end_hour", 20.0)))

			var is_col: bool = (et == &"collectible")
			insp_rpg_item_row.visible = is_col
			if is_col:
				_fill_item_option(insp_rpg_item_opt, _insp_rpg_item_ids, StringName(String(info.get("item_id", ""))), "(不给背包物品)")
			insp_rpg_item_cnt_row.visible = is_col
			insp_rpg_item_cnt_spin.set_value_no_signal(float(info.get("item_count", 1)))
			insp_rpg_vkind_row.visible = is_col
			var vk_ids: Array[StringName] = [&"herb", &"ore", &"chest", &"scroll", &"doll"]
			var vki: int = vk_ids.find(StringName(String(info.get("visual_kind", "herb"))))
			insp_rpg_vkind_opt.select(maxi(0, vki))
			insp_rpg_gather_row.visible = is_col
			insp_rpg_gather_spin.set_value_no_signal(float(int(info.get("gather_ticks", 0))) / 60.0)
			insp_rpg_respawn_row.visible = is_col
			insp_rpg_respawn_spin.set_value_no_signal(float(int(info.get("respawn_ticks", 0))) / 60.0)

			var is_qo: bool = (et == &"quest_object")
			insp_rpg_req_quest_row.visible = is_col or is_qo
			if is_col or is_qo:
				_fill_quest_option(insp_rpg_req_quest_opt, _insp_rpg_req_quest_ids, StringName(String(info.get("require_quest_id", ""))), "(随时可交互)")
			insp_rpg_unlock_wep_row.visible = is_col or is_qo
			if is_col or is_qo:
				var uw: StringName = StringName(String(info.get("unlock_weapon_id", "")))
				insp_rpg_unlock_wep_opt.select(maxi(0, _insp_rpg_unlock_wep_ids.find(uw)))
			insp_rpg_unlock_gear_row.visible = is_col or is_qo
			if is_col or is_qo:
				var ug: StringName = StringName(String(info.get("unlock_gear_id", "")))
				insp_rpg_unlock_gear_opt.select(maxi(0, _insp_rpg_unlock_gear_ids.find(ug)))

			insp_rpg_ilbl_row.visible = is_qo
			insp_rpg_ilbl_edit.text = String(info.get("interact_label", ""))
			insp_rpg_inspect_row.visible = is_qo
			insp_rpg_inspect_edit.text = String(info.get("inspect_text", ""))
			insp_rpg_req_item_row.visible = is_qo
			if is_qo:
				_fill_item_option(insp_rpg_req_item_opt, _insp_rpg_req_item_ids, StringName(String(info.get("required_item_id", ""))), "(无需前置物品)")
				insp_rpg_req_item_cnt_spin.set_value_no_signal(float(info.get("required_item_count", 1)))
			insp_rpg_consume_chk.visible = is_qo
			insp_rpg_consume_chk.set_pressed_no_signal(bool(info.get("consume_required_item", false)))
			insp_rpg_rew_item_row.visible = is_qo
			if is_qo:
				_fill_item_option(insp_rpg_rew_item_opt, _insp_rpg_rew_item_ids, StringName(String(info.get("reward_item_id", ""))), "(无奖励物品)")
				insp_rpg_rew_item_cnt_spin.set_value_no_signal(float(info.get("reward_item_count", 1)))
			insp_rpg_repeat_chk.visible = is_qo
			insp_rpg_repeat_chk.set_pressed_no_signal(bool(info.get("repeatable", false)))

			insp_rpg_tag_row.visible = is_en
			insp_rpg_tag_edit.text = String(info.get("enemy_tag", ""))
			insp_rpg_en_wep_row.visible = is_en
			if is_en:
				var ew: StringName = StringName(String(info.get("weapon_id", "straight")))
				insp_rpg_en_wep_opt.select(maxi(0, _insp_rpg_en_wep_ids.find(ew)))
			insp_rpg_en_tier_row.visible = is_en
			if is_en:
				var tiers: Array[StringName] = [&"genin", &"chunin", &"jonin"]
				var ti: int = tiers.find(StringName(String(info.get("ai_tier", "genin"))))
				insp_rpg_en_tier_opt.select(maxi(0, ti))
			insp_rpg_dummy_chk.visible = is_en
			insp_rpg_dummy_chk.set_pressed_no_signal(bool(info.get("is_dummy", false)))
			insp_rpg_aggro_row.visible = is_en
			insp_rpg_aggro_spin.set_value_no_signal(float(info.get("aggro_radius", 11.0)))
			insp_rpg_drop_row.visible = is_en
			if is_en:
				_fill_item_option(insp_rpg_drop_opt, _insp_rpg_drop_ids, StringName(String(info.get("drop_item_id", ""))), "(无击杀掉落)")
				insp_rpg_drop_cnt_spin.set_value_no_signal(float(info.get("drop_item_count", 1)))

			var is_cp: bool = (et == &"checkpoint")
			insp_rpg_refill_row.visible = is_cp
			insp_rpg_refill_spin.set_value_no_signal(float(info.get("refill_substitutes", 1)))

			var is_pt: bool = (et == &"puzzle_target")
			insp_rpg_obs_row.visible = is_pt or is_qo
			if is_pt or is_qo:
				_fill_obstacle_option(insp_rpg_obs_opt, _insp_rpg_obs_ids, StringName(String(info.get("linked_obstacle_id", ""))), "(不联动闸门)")
			insp_rpg_wep_row.visible = is_pt
			if is_pt:
				var rw: StringName = StringName(String(info.get("required_weapon", "")))
				insp_rpg_wep_opt.select(maxi(0, _insp_rpg_wep_ids.find(rw)))
			insp_rpg_trad_row.visible = is_pt
			insp_rpg_trad_spin.set_value_no_signal(float(info.get("target_radius", 0.95)))
			insp_rpg_lvar_row.visible = is_pt
			insp_rpg_lvar_edit.text = String(info.get("linked_var", ""))
			insp_rpg_reset_row.visible = is_pt
			insp_rpg_reset_spin.set_value_no_signal(float(int(info.get("reset_ticks", 0))) / 60.0)
			insp_rpg_bounce_chk.visible = is_pt
			insp_rpg_bounce_chk.set_pressed_no_signal(bool(info.get("require_bounced", false)))
	_syncing_inspector = false

func _refresh_recent_prefabs() -> void:
	if prefab_recent_row == null or prefab_recent_hdr == null or editor == null:
		return
	for ch: Node in prefab_recent_row.get_children():
		ch.queue_free()
		prefab_recent_row.remove_child(ch)
	var recents: Array[StringName] = editor.recent_prefab_ids
	var has_any: bool = not recents.is_empty()
	prefab_recent_hdr.visible = has_any
	prefab_recent_row.visible = has_any
	if not has_any:
		return
	for pid: StringName in recents:
		var pd: Dictionary = MapPrefabCatalog.get_prefab_by_id(pid)
		if pd.is_empty():
			continue
		var rb := _make_btn("", 34, 28)
		rb.icon = MapEditorIcons.get_prefab_icon(pid, pd.get("color", GOLD_ACCENT))
		rb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rb.tooltip_text = "最近使用: %s" % String(pd.get("label", pid))
		rb.toggle_mode = true
		rb.set_pressed_no_signal(editor.tool_mode == &"place" and editor.active_prefab_id == pid)
		rb.pressed.connect(func() -> void: editor.set_prefab_placement(pid))
		prefab_recent_row.add_child(rb)

func _refresh_outliner() -> void:
	if outliner_summary_lbl == null or editor == null or editor.map_def == null:
		return
	var listing: Dictionary = MapPrefabCatalog.list_scene_objects(editor.map_def)
	outliner_summary_lbl.text = String(listing.get("summary", ""))
	_outliner_items = listing.get("items", []) as Array[Dictionary]

	# Keep hidden ItemList synced for legacy test compatibility
	if outliner_list != null:
		outliner_list.clear()
		var sel_arr0: StringName = editor.selected_obj_ref.get("array", &"")
		var sel_idx0: int = int(editor.selected_obj_ref.get("index", -1))
		for i in range(_outliner_items.size()):
			var it0: Dictionary = _outliner_items[i]
			outliner_list.add_item(String(it0.get("label", "")))
			var r0: Dictionary = it0.get("ref", {})
			if r0.get("array", &"") == sel_arr0 and int(r0.get("index", -2)) == sel_idx0:
				outliner_list.select(i)

	if outliner_tree == null:
		return
	_syncing_outliner = true
	outliner_tree.clear()
	var root_ti: TreeItem = outliner_tree.create_item()
	var q: String = outliner_search_edit.text.strip_edges().to_lower() if outliner_search_edit != null else ""
	var sel_arr: StringName = editor.selected_obj_ref.get("array", &"")
	var sel_idx: int = int(editor.selected_obj_ref.get("index", -1))

	var group_order: Array[Array] = [
		["rpg", "RPG 实体与区域"],
		["obstacle", "碰撞障碍"],
		["structure", "地形结构"],
		["architecture", "和风建筑"],
		["vegetation", "树木植被"],
		["stealth", "潜行草树"],
		["rock", "山石枯山水"],
		["decor", "民俗小品"],
		["ambient", "氛围微交互"],
		["logic", "逻辑触发区"],
		["anchor", "核心与锚点"],
	]
	var buckets: Dictionary = {}
	for it: Dictionary in _outliner_items:
		var g: String = String(it.get("group", "decor"))
		if outliner_filter_group != "all":
			if outliner_filter_group == "vegetation":
				if g != "vegetation" and g != "stealth":
					continue
			elif g != outliner_filter_group:
				continue
		var sname: String = String(it.get("short_name", it.get("label", "")))
		if not q.is_empty() and sname.to_lower().find(q) < 0 and String(it.get("label", "")).to_lower().find(q) < 0:
			continue
		if not buckets.has(g):
			buckets[g] = [] as Array[Dictionary]
		(buckets[g] as Array[Dictionary]).append(it)

	for gspec: Array in group_order:
		var gk: String = gspec[0]
		var gtitle: String = gspec[1]
		if not buckets.has(gk):
			continue
		var list_g: Array[Dictionary] = buckets[gk]
		if list_g.is_empty():
			continue
		var grp_ti: TreeItem = outliner_tree.create_item(root_ti)
		grp_ti.set_text(0, "%s (%d)" % [gtitle, list_g.size()])
		grp_ti.set_custom_color(0, GOLD_ACCENT)
		grp_ti.set_selectable(0, false)
		grp_ti.set_selectable(1, false)
		for it_g: Dictionary in list_g:
			var item_ti: TreeItem = outliner_tree.create_item(grp_ti)
			var pos_v: Vector2 = it_g.get("pos", Vector2.ZERO)
			var r_g: Dictionary = it_g.get("ref", {})
			item_ti.set_text(0, String(it_g.get("short_name", it_g.get("label", ""))))
			item_ti.set_text(1, "%.0f,%.0f" % [pos_v.x, pos_v.y])
			item_ti.set_custom_color(1, Color(0.62, 0.66, 0.72))
			item_ti.set_text_alignment(1, HORIZONTAL_ALIGNMENT_RIGHT)
			item_ti.set_metadata(0, r_g)
			if r_g.get("array", &"") == sel_arr and int(r_g.get("index", -2)) == sel_idx:
				item_ti.select(0)
	_syncing_outliner = false

func sync_inspector_position_only(pos: Vector2) -> void:
	if insp_pos_x == null or insp_pos_z == null:
		return
	_syncing_inspector = true
	insp_pos_x.set_value_no_signal(pos.x)
	insp_pos_z.set_value_no_signal(pos.y)
	_syncing_inspector = false

func refresh_trigger_panel() -> void:
	if editor == null or editor.map_def == null:
		return
	var m: MapDefinition = editor.map_def
	trigger_list.clear()
	for i in range(m.map_triggers.size()):
		var t: Dictionary = m.map_triggers[i]
		var ev: Dictionary = t.get("event", {})
		var acts: Array = t.get("actions", [])
		var act_name: String = String((acts[0] as Dictionary).get("type", "")) if not acts.is_empty() and acts[0] is Dictionary else "none"
		trigger_list.add_item("[%d] %s -> %s" % [i + 1, String(ev.get("type", "")), act_name])

	trig_zone_opt.clear()
	for tz: Dictionary in m.trigger_zones:
		trig_zone_opt.add_item(String(tz.get("id", "zone")))
	trig_target_opt.clear()
	for obs: Dictionary in m.obstacles:
		trig_target_opt.add_item(String(obs.get("id", "obs")))
	for bw: Dictionary in m.breakable_walls:
		trig_target_opt.add_item(String(bw.get("id", "shoji")))
	for rent: Dictionary in m.rpg_entities:
		if StringName(String(rent.get("entity_type", ""))) == &"puzzle_target":
			trig_target_opt.add_item(String(rent.get("id", "ptarget")))

func set_toast(msg: String, is_error: bool = false) -> void:
	toast_label.text = msg
	toast_label.add_theme_color_override("font_color", CRIMSON if is_error else GOLD_ACCENT)

func update_cursor_status(world_pos: Vector2, height: float, slope_deg: float, walkable: bool) -> void:
	var walk_txt: String = "可通行" if walkable else "超梯度不可通行!"
	status_label.text = "坐标 (%.1f, %.1f) | 高度 %.2fm | 坡度 %.1f° [%s]  —  1-7画刷 · V点选拖拽 · R旋转 · F5试玩 · Shift+F5空降 · H纯预览" % [
		world_pos.x, world_pos.y, height, slope_deg, walk_txt
	]
	status_label.add_theme_color_override("font_color", PAPER_WHITE if walkable else CRIMSON)

func set_ramp_status(seg_len: float, width: float, slope_deg: float, tag: String, ok_walkable: bool) -> void:
	status_label.text = "两点斜坡预览 | 长度 %.1fm · 宽度 %.1fm · 原始坡度 %.1f° [%s]  —  松开左键完成雕刻" % [
		seg_len, width, slope_deg, tag
	]
	status_label.add_theme_color_override("font_color", GOLD_ACCENT if ok_walkable else CRIMSON)

func is_mouse_over_ui(mouse_pos: Vector2) -> bool:
	if (welcome_panel != null and welcome_panel.visible) or (load_modal != null and load_modal.visible) or (new_modal != null and new_modal.visible) or (unsaved_modal != null and unsaved_modal.visible) or (help_modal != null and help_modal.visible):
		return true
	var panels: Array[Control] = [top_bar, context_bar, rand_popover, scatter_popover, left_panel, right_panel, bot_bar, val_drawer]
	for p: Control in panels:
		if p != null and p.visible and p.get_global_rect().has_point(mouse_pos):
			return true
	return false

func _bind_line_commit(le: LineEdit, cb: Callable) -> void:
	le.text_submitted.connect(func(t: String) -> void: cb.call(t))
	le.focus_exited.connect(func() -> void: cb.call(le.text))

func _fill_weapon_option(opt: OptionButton, out_ids: Array[StringName], empty_label: String) -> void:
	opt.clear()
	out_ids.clear()
	opt.add_item(empty_label, 0)
	out_ids.append(&"")
	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		var wd := WeaponDefinition.create_default(wid)
		out_ids.append(wid)
		opt.add_item("%s (%s)" % [wd.display_name, String(wid)])

func _fill_gear_option(opt: OptionButton, out_ids: Array[StringName], empty_label: String) -> void:
	opt.clear()
	out_ids.clear()
	opt.add_item(empty_label, 0)
	out_ids.append(&"")
	for gid: StringName in LoadoutGear.ALL_GEAR_IDS:
		var gm: Dictionary = LoadoutGear.get_gear_meta(gid)
		out_ids.append(gid)
		opt.add_item("%s (%s)" % [String(gm.get("name", String(gid))), String(gid)])

func _fill_skin_option(opt: OptionButton, out_ids: Array[StringName]) -> void:
	opt.clear()
	out_ids.clear()
	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		var sd := NinjaSkinDefinition.load_skin(sid)
		out_ids.append(sid)
		opt.add_item("%s (%s)" % [sd.display_name, String(sid)])

func _fill_item_option(opt: OptionButton, out_ids: Array[StringName], current_id: StringName, empty_label: String) -> void:
	opt.clear()
	out_ids.clear()
	opt.add_item(empty_label, 0)
	out_ids.append(&"")
	var custom_items: Array[Dictionary] = editor.map_def.rpg_items if (editor != null and editor.map_def != null) else []
	var reg: Dictionary = RpgItemCatalog.build_registry(custom_items)
	var sel_i: int = 0
	for iid_v: Variant in reg.keys():
		var iid: StringName = StringName(String(iid_v))
		var idata: Dictionary = reg[iid] as Dictionary
		out_ids.append(iid)
		opt.add_item("[%s] %s (%s)" % [String(idata.get("glyph", "物")), String(idata.get("name", String(iid))), String(iid)])
		if iid == current_id:
			sel_i = out_ids.size() - 1
	if current_id != &"" and sel_i == 0:
		out_ids.append(current_id)
		opt.add_item("%s (未定义)" % String(current_id))
		sel_i = out_ids.size() - 1
	opt.select(sel_i)

func _fill_dialogue_option(opt: OptionButton, out_ids: Array[StringName], current_id: StringName, empty_label: String) -> void:
	opt.clear()
	out_ids.clear()
	opt.add_item(empty_label, 0)
	out_ids.append(&"")
	var sel_i: int = 0
	if editor != null and editor.map_def != null:
		for dd: Dictionary in editor.map_def.rpg_dialogues:
			var did: StringName = StringName(String(dd.get("id", "")))
			if did == &"":
				continue
			out_ids.append(did)
			opt.add_item(String(did))
			if did == current_id:
				sel_i = out_ids.size() - 1
	if current_id != &"" and sel_i == 0:
		out_ids.append(current_id)
		opt.add_item("%s (未定义)" % String(current_id))
		sel_i = out_ids.size() - 1
	opt.select(sel_i)

func _fill_quest_option(opt: OptionButton, out_ids: Array[StringName], current_id: StringName, empty_label: String) -> void:
	opt.clear()
	out_ids.clear()
	opt.add_item(empty_label, 0)
	out_ids.append(&"")
	var sel_i: int = 0
	if editor != null and editor.map_def != null:
		for q: Dictionary in editor.map_def.rpg_quests:
			var qid: StringName = StringName(String(q.get("id", "")))
			if qid == &"":
				continue
			out_ids.append(qid)
			opt.add_item("%s · %s" % [String(qid), String(q.get("title", ""))])
			if qid == current_id:
				sel_i = out_ids.size() - 1
	if current_id != &"" and sel_i == 0:
		out_ids.append(current_id)
		opt.add_item("%s (未定义)" % String(current_id))
		sel_i = out_ids.size() - 1
	opt.select(sel_i)

func _fill_obstacle_option(opt: OptionButton, out_ids: Array[StringName], current_id: StringName, empty_label: String) -> void:
	opt.clear()
	out_ids.clear()
	opt.add_item(empty_label, 0)
	out_ids.append(&"")
	var sel_i: int = 0
	if editor != null and editor.map_def != null:
		for obs: Dictionary in editor.map_def.obstacles:
			var oid: StringName = StringName(String(obs.get("id", "")))
			if oid == &"":
				continue
			out_ids.append(oid)
			opt.add_item("%s [障碍]" % String(oid))
			if oid == current_id:
				sel_i = out_ids.size() - 1
		for bw: Dictionary in editor.map_def.breakable_walls:
			var bid: StringName = StringName(String(bw.get("id", "")))
			if bid == &"":
				continue
			out_ids.append(bid)
			opt.add_item("%s [障子]" % String(bid))
			if bid == current_id:
				sel_i = out_ids.size() - 1
	if current_id != &"" and sel_i == 0:
		out_ids.append(current_id)
		opt.add_item("%s (未定义)" % String(current_id))
		sel_i = out_ids.size() - 1
	opt.select(sel_i)
