class_name AdventureHUD
extends Control

## Dark sumi-e HUD overlay for RPG Adventure mode:
## - Top-left: active quest tracker with live objective counters
## - Bottom-left: Substitute Doll count, ninja title, backpack item count & shuriken badge
## - Lower-center: proximity [F] interaction prompt, 60Hz gathering progress bar & branching dialogue panel
## - Center [B / I]: Full dark sumi-e Backpack (categorized slots, detail card, Use/Drop) & Shuriken Loadout

signal dialogue_choice_selected(choice_idx: int)
signal dialogue_advance_requested
signal loadout_weapon_toggled(weapon_id: StringName)
signal inventory_use_requested(item_id: StringName)
signal inventory_drop_requested(item_id: StringName)
signal manual_save_requested
signal fast_travel_requested(checkpoint_id: StringName)

var _quest_panel: PanelContainer
var _quest_vbox: VBoxContainer
var _status_panel: PanelContainer
var _status_label: Label
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _gather_panel: PanelContainer
var _gather_label: Label
var _gather_bar: ProgressBar
var _dialogue_backdrop: Control
var _dialogue_panel: PanelContainer
var _dlg_speaker: Label
var _dlg_step_lbl: Label
var _dlg_text: Label
var _dlg_choices_box: VBoxContainer
var _dlg_continue_lbl: Label
var _dlg_full_text: String = ""
var _dlg_reveal_progress: float = 0.0
var _dlg_reveal_done: bool = true
var _dlg_has_choices: bool = false
var _dlg_blink_time: float = 0.0
const DLG_CHARS_PER_SEC: float = 42.0

# Backpack & Loadout Drawer ([B] / [I])
var _loadout_backdrop: ColorRect
var _loadout_panel: PanelContainer
var _bag_tab_buttons: Dictionary = {} # StringName -> Button
var _bag_active_tab: StringName = &"all"
var _bag_split: HBoxContainer
var _bag_items_grid: GridContainer
var _bag_detail_title: Label
var _bag_detail_cat: Label
var _bag_detail_desc: Label
var _bag_btn_use: Button
var _bag_btn_drop: Button
var _bag_selected_item_id: StringName = &""
var _loadout_page: VBoxContainer
var _loadout_weapons_grid: GridContainer
var _loadout_info_label: Label

var _minimap: AdventureMinimap
var _clock_panel: PanelContainer
var _clock_label: Label
var _full_map_backdrop: ColorRect
var _full_map: AdventureMinimap
var _banner_label: Label
var _banner_timer: float = 0.0
var _last_snapshot: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	call_deferred("_sync_to_viewport_size")
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_sync_to_viewport_size):
		get_viewport().size_changed.connect(_sync_to_viewport_size)
	_build_ui()
	visible = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible:
		call_deferred("_sync_to_viewport_size")

func _sync_to_viewport_size() -> void:
	if not is_inside_tree():
		return
	var vp_sz: Vector2 = get_viewport_rect().size
	if vp_sz.x > 1.0 and vp_sz.y > 1.0:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		offset_left = 0.0
		offset_top = 0.0
		offset_right = 0.0
		offset_bottom = 0.0
		if size.x < 10.0 or size.y < 10.0:
			set_deferred("size", vp_sz)

func _process(delta: float) -> void:
	if visible and (size.x < 10.0 or size.y < 10.0):
		_sync_to_viewport_size()
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and _banner_label != null:
			_banner_label.visible = false
	if _dialogue_panel != null and _dialogue_panel.visible:
		_dlg_blink_time += delta
		if not _dlg_reveal_done and _dlg_text != null:
			_dlg_reveal_progress += delta * DLG_CHARS_PER_SEC
			var total_chars: int = _dlg_full_text.length()
			var shown: int = mini(total_chars, int(_dlg_reveal_progress))
			_dlg_text.visible_characters = shown
			if shown >= total_chars:
				_finish_dialogue_reveal()
		if _dlg_continue_lbl != null and _dlg_continue_lbl.visible:
			_dlg_continue_lbl.modulate.a = 0.58 + 0.42 * (0.5 + 0.5 * sin(_dlg_blink_time * 5.2))

func _build_ui() -> void:
	# 1. Top-left Quest Tracker
	_quest_panel = _make_ink_panel()
	_quest_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_quest_panel.position = Vector2(20, 74)
	_quest_panel.custom_minimum_size = Vector2(290, 0)
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_quest_panel)

	_quest_vbox = VBoxContainer.new()
	_quest_vbox.add_theme_constant_override("separation", 4)
	_quest_panel.add_child(_quest_vbox)

	# 2. Bottom-left RPG Status (Substitute Dolls, Title, Stance, Backpack count)
	_status_panel = _make_ink_panel()
	_status_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_status_panel.offset_left = 20
	_status_panel.offset_right = 360
	_status_panel.offset_top = -124
	_status_panel.offset_bottom = -20
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_panel)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.92, 0.87, 0.74, 1.0))
	_status_panel.add_child(_status_label)

	# 3. Center-bottom Gathering Progress Bar
	_gather_panel = _make_ink_panel(Color(0.08, 0.08, 0.09, 0.92), Color(0.88, 0.74, 0.36, 0.90))
	_gather_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_gather_panel.offset_left = -165
	_gather_panel.offset_right = 165
	_gather_panel.offset_top = -230
	_gather_panel.offset_bottom = -182
	_gather_panel.visible = false
	_gather_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gather_panel)

	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 4)
	_gather_panel.add_child(gv)

	_gather_label = Label.new()
	_gather_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gather_label.add_theme_font_size_override("font_size", 13)
	_gather_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.54, 1.0))
	gv.add_child(_gather_label)

	_gather_bar = ProgressBar.new()
	_gather_bar.min_value = 0.0
	_gather_bar.max_value = 100.0
	_gather_bar.value = 0.0
	_gather_bar.show_percentage = false
	_gather_bar.custom_minimum_size = Vector2(290, 10)
	gv.add_child(_gather_bar)

	# 3.5 Center-bottom Interaction Prompt ([F] ...)
	_prompt_panel = _make_ink_panel(Color(0.10, 0.09, 0.08, 0.88), Color(0.86, 0.72, 0.36, 0.90))
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -190
	_prompt_panel.offset_right = 190
	_prompt_panel.offset_top = -172
	_prompt_panel.offset_bottom = -132
	_prompt_panel.visible = false
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 15)
	_prompt_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.62, 1.0))
	_prompt_panel.add_child(_prompt_label)

	# 4. Immersive Dialogue Mode Backdrop + Bottom Dialogue Box (click anywhere to advance step-by-step)
	_dialogue_backdrop = Control.new()
	_dialogue_backdrop.name = "DialogueModeBackdrop"
	_dialogue_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialogue_backdrop.visible = false
	_dialogue_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialogue_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			handle_dialogue_click_or_advance()
			get_viewport().set_input_as_handled()
	)
	add_child(_dialogue_backdrop)

	# Subtle bottom vignette gradient strip for cinematic dialogue framing
	var bot_shade := ColorRect.new()
	bot_shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_shade.offset_top = -310
	bot_shade.offset_bottom = 0
	bot_shade.color = Color(0.02, 0.02, 0.025, 0.42)
	bot_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_backdrop.add_child(bot_shade)

	_dialogue_panel = _make_ink_panel(Color(0.055, 0.052, 0.052, 0.96), Color(0.88, 0.72, 0.36, 0.96))
	_dialogue_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialogue_panel.offset_left = -400
	_dialogue_panel.offset_right = 400
	_dialogue_panel.offset_top = -268
	_dialogue_panel.offset_bottom = -34
	_dialogue_panel.visible = false
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialogue_panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			handle_dialogue_click_or_advance()
			get_viewport().set_input_as_handled()
	)
	_dialogue_backdrop.add_child(_dialogue_panel)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	_dialogue_panel.add_child(dv)

	var d_hdr := HBoxContainer.new()
	_dlg_speaker = Label.new()
	_dlg_speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_speaker.add_theme_font_size_override("font_size", 17)
	_dlg_speaker.add_theme_color_override("font_color", Color(0.98, 0.84, 0.46, 1.0))
	d_hdr.add_child(_dlg_speaker)

	_dlg_step_lbl = Label.new()
	_dlg_step_lbl.add_theme_font_size_override("font_size", 12)
	_dlg_step_lbl.add_theme_color_override("font_color", Color(0.72, 0.68, 0.58, 0.92))
	d_hdr.add_child(_dlg_step_lbl)
	dv.add_child(d_hdr)

	_dlg_text = Label.new()
	_dlg_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dlg_text.custom_minimum_size = Vector2(0, 68)
	_dlg_text.add_theme_font_size_override("font_size", 15)
	_dlg_text.add_theme_color_override("font_color", Color(0.94, 0.92, 0.86, 1.0))
	dv.add_child(_dlg_text)

	_dlg_choices_box = VBoxContainer.new()
	_dlg_choices_box.add_theme_constant_override("separation", 5)
	dv.add_child(_dlg_choices_box)

	_dlg_continue_lbl = Label.new()
	_dlg_continue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dlg_continue_lbl.add_theme_font_size_override("font_size", 12)
	_dlg_continue_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.48, 0.96))
	_dlg_continue_lbl.text = "点击任意处 / [Space / F] 继续 ▾"
	dv.add_child(_dlg_continue_lbl)

	# 5. Top-center transient banner
	_banner_label = Label.new()
	_banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_label.offset_left = -360
	_banner_label.offset_right = 360
	_banner_label.offset_top = 96
	_banner_label.offset_bottom = 136
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 17)
	_banner_label.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.04, 0.92))
	_banner_label.add_theme_constant_override("outline_size", 4)
	_banner_label.visible = false
	add_child(_banner_label)

	# 6. Center Backpack & Loadout Modal ([B] / [I] key toggle) — true CenterContainer layout!
	_loadout_backdrop = ColorRect.new()
	_loadout_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loadout_backdrop.color = Color(0.02, 0.02, 0.03, 0.48)
	_loadout_backdrop.visible = false
	_loadout_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_loadout_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if _loadout_panel != null and not _loadout_panel.get_global_rect().has_point((ev as InputEventMouseButton).global_position):
				_loadout_backdrop.visible = false
	)
	add_child(_loadout_backdrop)

	var bag_center := CenterContainer.new()
	bag_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	bag_center.mouse_filter = Control.MOUSE_FILTER_PASS
	_loadout_backdrop.add_child(bag_center)

	_loadout_panel = _make_ink_panel(Color(0.07, 0.07, 0.08, 0.97), Color(0.86, 0.72, 0.36, 0.94))
	_loadout_panel.custom_minimum_size = Vector2(690, 456)
	_loadout_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	bag_center.add_child(_loadout_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	_loadout_panel.add_child(lv)

	var lhdr := HBoxContainer.new()
	var ltitle := Label.new()
	ltitle.text = "❖ 忍囊行囊与流派整备  [B / I 关闭]"
	ltitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ltitle.add_theme_font_size_override("font_size", 16)
	ltitle.add_theme_color_override("font_color", Color(0.96, 0.84, 0.46, 1.0))
	lhdr.add_child(ltitle)
	var btn_save := Button.new()
	btn_save.text = "手动存档"
	btn_save.pressed.connect(func() -> void: manual_save_requested.emit())
	lhdr.add_child(btn_save)
	lv.add_child(lhdr)

	# Category / page filter bar
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	var tab_defs: Array = [
		[&"all", "全部行囊"],
		[RpgItemCatalog.CAT_CONSUMABLE, "消耗品"],
		[RpgItemCatalog.CAT_MATERIAL, "采集材料"],
		[RpgItemCatalog.CAT_QUEST, "任务物品"],
		[&"loadout", "流派整备"],
	]
	for td: Variant in tab_defs:
		var t_arr: Array = td as Array
		var tid: StringName = t_arr[0]
		var tbtn := Button.new()
		tbtn.text = String(t_arr[1])
		tbtn.custom_minimum_size = Vector2(96, 28)
		tbtn.focus_mode = Control.FOCUS_NONE
		var cap_tid: StringName = tid
		tbtn.pressed.connect(func() -> void:
			_bag_active_tab = cap_tid
			_refresh_loadout_panel(_last_snapshot)
		)
		tab_row.add_child(tbtn)
		_bag_tab_buttons[tid] = tbtn
	lv.add_child(tab_row)
	lv.add_child(HSeparator.new())

	# 6a. Backpack split view (left item grid + right item detail card)
	_bag_split = HBoxContainer.new()
	_bag_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bag_split.add_theme_constant_override("separation", 10)
	lv.add_child(_bag_split)

	var bag_scroll := ScrollContainer.new()
	bag_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_scroll.custom_minimum_size = Vector2(410, 320)
	_bag_split.add_child(bag_scroll)

	_bag_items_grid = GridContainer.new()
	_bag_items_grid.columns = 2
	_bag_items_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_items_grid.add_theme_constant_override("h_separation", 8)
	_bag_items_grid.add_theme_constant_override("v_separation", 8)
	bag_scroll.add_child(_bag_items_grid)

	var detail_card := _make_ink_panel(Color(0.05, 0.05, 0.06, 0.90), Color(0.55, 0.46, 0.30, 0.72))
	detail_card.custom_minimum_size = Vector2(226, 320)
	_bag_split.add_child(detail_card)

	var det_v := VBoxContainer.new()
	det_v.add_theme_constant_override("separation", 8)
	detail_card.add_child(det_v)

	_bag_detail_title = Label.new()
	_bag_detail_title.text = "选择行囊物品"
	_bag_detail_title.add_theme_font_size_override("font_size", 15)
	_bag_detail_title.add_theme_color_override("font_color", Color(0.96, 0.84, 0.48, 1.0))
	det_v.add_child(_bag_detail_title)

	_bag_detail_cat = Label.new()
	_bag_detail_cat.text = ""
	_bag_detail_cat.add_theme_font_size_override("font_size", 12)
	_bag_detail_cat.add_theme_color_override("font_color", Color(0.70, 0.78, 0.72, 1.0))
	det_v.add_child(_bag_detail_cat)

	det_v.add_child(HSeparator.new())

	_bag_detail_desc = Label.new()
	_bag_detail_desc.text = "点击左侧物品格子查看详情、使用消耗品/秘卷，或清理多余材料。"
	_bag_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bag_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bag_detail_desc.add_theme_font_size_override("font_size", 12)
	_bag_detail_desc.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78, 1.0))
	det_v.add_child(_bag_detail_desc)

	var det_btns := HBoxContainer.new()
	det_btns.add_theme_constant_override("separation", 8)
	_bag_btn_use = Button.new()
	_bag_btn_use.text = "使用"
	_bag_btn_use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_btn_use.disabled = true
	_bag_btn_use.pressed.connect(func() -> void:
		if _bag_selected_item_id != &"":
			inventory_use_requested.emit(_bag_selected_item_id)
	)
	det_btns.add_child(_bag_btn_use)

	_bag_btn_drop = Button.new()
	_bag_btn_drop.text = "丢弃 ×1"
	_bag_btn_drop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_btn_drop.disabled = true
	_bag_btn_drop.add_theme_color_override("font_color", Color(0.92, 0.42, 0.36, 1.0))
	_bag_btn_drop.pressed.connect(func() -> void:
		if _bag_selected_item_id != &"":
			inventory_drop_requested.emit(_bag_selected_item_id)
	)
	det_btns.add_child(_bag_btn_drop)
	det_v.add_child(det_btns)

	# 6b. Shuriken Loadout page (shown when _bag_active_tab == &"loadout")
	_loadout_page = VBoxContainer.new()
	_loadout_page.visible = false
	_loadout_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_loadout_page.add_theme_constant_override("separation", 10)
	lv.add_child(_loadout_page)

	var lsub := Label.new()
	lsub.text = "点击已习得飞镖流派，自由装配至 1~4 号快捷槽："
	lsub.add_theme_font_size_override("font_size", 12)
	lsub.add_theme_color_override("font_color", Color(0.82, 0.80, 0.74, 1.0))
	_loadout_page.add_child(lsub)

	_loadout_weapons_grid = GridContainer.new()
	_loadout_weapons_grid.columns = 3
	_loadout_weapons_grid.add_theme_constant_override("h_separation", 8)
	_loadout_weapons_grid.add_theme_constant_override("v_separation", 8)
	_loadout_page.add_child(_loadout_weapons_grid)

	_loadout_page.add_child(HSeparator.new())
	_loadout_info_label = Label.new()
	_loadout_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loadout_info_label.add_theme_font_size_override("font_size", 13)
	_loadout_info_label.add_theme_color_override("font_color", Color(0.88, 0.86, 0.78, 1.0))
	_loadout_page.add_child(_loadout_info_label)

	# 7. Top-right Sumi-e Radar Minimap, 24h Clock Badge & Center M-key Full Scroll Map
	_minimap = AdventureMinimap.new()
	_minimap.is_full_scroll = false
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.offset_left = -212
	_minimap.offset_right = -20
	_minimap.offset_top = 74
	_minimap.offset_bottom = 266
	add_child(_minimap)

	_clock_panel = _make_ink_panel(Color(0.08, 0.08, 0.09, 0.84), Color(0.68, 0.56, 0.32, 0.72))
	_clock_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_clock_panel.offset_left = -212
	_clock_panel.offset_right = -20
	_clock_panel.offset_top = 272
	_clock_panel.offset_bottom = 304
	_clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clock_panel)

	_clock_label = Label.new()
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_label.add_theme_font_size_override("font_size", 12)
	_clock_label.add_theme_color_override("font_color", Color(0.94, 0.86, 0.58, 1.0))
	_clock_label.text = "辰时 · 08:00"
	_clock_panel.add_child(_clock_label)

	_full_map_backdrop = ColorRect.new()
	_full_map_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full_map_backdrop.color = Color(0.02, 0.02, 0.03, 0.48)
	_full_map_backdrop.visible = false
	_full_map_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_full_map_backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if _full_map != null and not _full_map.get_global_rect().has_point((ev as InputEventMouseButton).global_position):
				_full_map_backdrop.visible = false
	)
	add_child(_full_map_backdrop)

	var map_center := CenterContainer.new()
	map_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_center.mouse_filter = Control.MOUSE_FILTER_PASS
	_full_map_backdrop.add_child(map_center)

	_full_map = AdventureMinimap.new()
	_full_map.is_full_scroll = true
	_full_map.custom_minimum_size = Vector2(640, 520)
	_full_map.fast_travel_requested.connect(func(cp_id: StringName) -> void:
		fast_travel_requested.emit(cp_id)
		_full_map_backdrop.visible = false
	)
	map_center.add_child(_full_map)

func update_minimap(snap: Dictionary) -> void:
	if _minimap != null:
		_minimap.set_snapshot(snap)
	if _full_map != null and is_full_map_open():
		_full_map.set_snapshot(snap)
	if _clock_label != null and snap.has("clock_text"):
		_clock_label.text = String(snap.get("clock_text", "辰时 · 08:00"))

func update_gather_progress(state: Dictionary) -> void:
	if _gather_panel == null or _gather_label == null or _gather_bar == null:
		return
	if state.is_empty():
		_gather_panel.visible = false
		return
	var el: int = int(state.get("elapsed_ticks", 0))
	var tot: int = maxi(1, int(state.get("total_ticks", 1)))
	var pct: float = clampf(float(el) / float(tot) * 100.0, 0.0, 100.0)
	var rem_s: float = maxf(0.0, float(tot - el) / 60.0)
	_gather_label.text = "正在采集：%s (%.1fs)" % [String(state.get("label", "采集物")), rem_s]
	_gather_bar.value = pct
	_gather_panel.visible = true

func toggle_full_map() -> bool:
	if _full_map_backdrop == null:
		return false
	_full_map_backdrop.visible = not _full_map_backdrop.visible
	if _full_map_backdrop.visible and _loadout_backdrop != null:
		_loadout_backdrop.visible = false
	return _full_map_backdrop.visible

func is_full_map_open() -> bool:
	return _full_map_backdrop != null and _full_map_backdrop.visible

func is_blocking_combat() -> bool:
	return is_loadout_open() or is_full_map_open()

func close_all_modals() -> bool:
	var closed: bool = false
	if _loadout_backdrop != null and _loadout_backdrop.visible:
		_loadout_backdrop.visible = false
		closed = true
	if _full_map_backdrop != null and _full_map_backdrop.visible:
		_full_map_backdrop.visible = false
		closed = true
	return closed

func toggle_loadout_panel() -> bool:
	if _loadout_backdrop == null:
		return false
	_loadout_backdrop.visible = not _loadout_backdrop.visible
	if _loadout_backdrop.visible:
		if _full_map_backdrop != null:
			_full_map_backdrop.visible = false
		_refresh_loadout_panel(_last_snapshot)
	return _loadout_backdrop.visible

func is_loadout_open() -> bool:
	return _loadout_backdrop != null and _loadout_backdrop.visible

func _refresh_loadout_panel(snap: Dictionary) -> void:
	if _loadout_weapons_grid == null or _bag_items_grid == null:
		return
	# Highlight active tab button
	for tid: StringName in _bag_tab_buttons.keys():
		var b: Button = _bag_tab_buttons[tid] as Button
		if is_instance_valid(b):
			b.add_theme_color_override("font_color", Color(0.98, 0.88, 0.46, 1.0) if tid == _bag_active_tab else Color(0.84, 0.82, 0.76, 1.0))

	var is_loadout_tab: bool = (_bag_active_tab == &"loadout")
	_bag_split.visible = not is_loadout_tab
	_loadout_page.visible = is_loadout_tab

	if not is_loadout_tab:
		for ch in _bag_items_grid.get_children():
			ch.queue_free()
		var items_all: Array = snap.get("inventory_items", [])
		var filtered: Array[Dictionary] = []
		for iv: Variant in items_all:
			if not (iv is Dictionary):
				continue
			var it: Dictionary = iv as Dictionary
			var cat: StringName = it.get("category", RpgItemCatalog.CAT_MATERIAL)
			if _bag_active_tab == &"all" or cat == _bag_active_tab or (_bag_active_tab == RpgItemCatalog.CAT_CONSUMABLE and cat == RpgItemCatalog.CAT_SCROLL):
				filtered.append(it)
		var selected_dict: Dictionary = {}
		if filtered.is_empty():
			var empty_l := Label.new()
			empty_l.text = "当前分类下暂无物品"
			empty_l.add_theme_font_size_override("font_size", 13)
			empty_l.add_theme_color_override("font_color", Color(0.68, 0.66, 0.62, 1.0))
			_bag_items_grid.add_child(empty_l)
		else:
			for it: Dictionary in filtered:
				var iid: StringName = it.get("id", &"")
				if _bag_selected_item_id == iid:
					selected_dict = it
				var btn := Button.new()
				btn.custom_minimum_size = Vector2(188, 42)
				btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
				var glyph: String = String(it.get("glyph", "物"))
				var iname: String = String(it.get("name", String(iid)))
				var icnt: int = int(it.get("count", 1))
				btn.text = " [%s] %s  ×%d" % [glyph, iname, icnt]
				var icol: Color = it.get("color", Color(0.90, 0.86, 0.74, 1.0))
				btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52, 1.0) if iid == _bag_selected_item_id else icol)
				var cap_iid: StringName = iid
				btn.pressed.connect(func() -> void:
					_bag_selected_item_id = cap_iid
					_refresh_loadout_panel(_last_snapshot)
				)
				_bag_items_grid.add_child(btn)
			if selected_dict.is_empty() and not filtered.is_empty():
				selected_dict = filtered[0]
				_bag_selected_item_id = selected_dict.get("id", &"")

		if selected_dict.is_empty():
			_bag_detail_title.text = "行囊空空如也"
			_bag_detail_cat.text = ""
			_bag_detail_desc.text = "在村野探索采集草药、矿石、宝箱或击败敌忍获取战利品。"
			_bag_btn_use.disabled = true
			_bag_btn_drop.disabled = true
		else:
			_bag_detail_title.text = "[%s] %s" % [String(selected_dict.get("glyph", "物")), String(selected_dict.get("name", ""))]
			_bag_detail_cat.text = "%s · 持有 ×%d / %d" % [
				String(selected_dict.get("category_label", "物品")),
				int(selected_dict.get("count", 1)),
				int(selected_dict.get("max_stack", 99)),
			]
			_bag_detail_desc.text = String(selected_dict.get("desc", ""))
			_bag_btn_use.disabled = not bool(selected_dict.get("usable", false))
			_bag_btn_drop.disabled = not bool(selected_dict.get("droppable", true))
		return

	# Shuriken Loadout tab
	for ch in _loadout_weapons_grid.get_children():
		ch.queue_free()
	var unlocked: Array = snap.get("unlocked_weapons", [])
	var equipped: Array = snap.get("equipped_weapons", [])
	if unlocked.is_empty():
		var none_l := Label.new()
		none_l.text = "尚未习得任何飞镖流派（先完成村口试炼或探索秘卷）"
		none_l.add_theme_font_size_override("font_size", 13)
		none_l.add_theme_color_override("font_color", Color(0.75, 0.72, 0.66, 1.0))
		_loadout_weapons_grid.add_child(none_l)
	else:
		for wv: Variant in unlocked:
			var wid: StringName = StringName(String(wv))
			var wdef: WeaponDefinition = WeaponDefinition.create_default(wid)
			var slot_i: int = equipped.find(wid)
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(190, 36)
			btn.text = ("[%d] %s ✓" % [slot_i + 1, wdef.display_name]) if slot_i >= 0 else wdef.display_name
			if slot_i >= 0:
				btn.add_theme_color_override("font_color", Color(0.98, 0.88, 0.46, 1.0))
			var cap_wid: StringName = wid
			btn.pressed.connect(func() -> void: loadout_weapon_toggled.emit(cap_wid))
			_loadout_weapons_grid.add_child(btn)
	var gear_arr: Array = snap.get("equipped_gear", [])
	_loadout_info_label.text = "已解锁忍装：%s\n当前装备替身木偶：×%d（受致命伤自动触发）" % [
		", ".join(gear_arr) if not gear_arr.is_empty() else "无",
		int(snap.get("substitutes", 0)),
	]

func _make_ink_panel(bg: Color = Color(0.08, 0.08, 0.09, 0.80), border: Color = Color(0.55, 0.46, 0.30, 0.65)) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	return p

func update_snapshot(snap: Dictionary) -> void:
	_last_snapshot = snap.duplicate(true)
	if _quest_vbox == null or _status_label == null:
		return
	for ch in _quest_vbox.get_children():
		ch.queue_free()

	var hdr := Label.new()
	hdr.text = "❖ 忍道委托"
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color(0.95, 0.82, 0.46, 1.0))
	_quest_vbox.add_child(hdr)

	var quests: Array = snap.get("quests", [])
	if quests.is_empty():
		var empty_l := Label.new()
		empty_l.text = "  与村人按 [F] 交谈接取委托"
		empty_l.add_theme_font_size_override("font_size", 12)
		empty_l.add_theme_color_override("font_color", Color(0.74, 0.72, 0.66, 0.90))
		_quest_vbox.add_child(empty_l)
	else:
		for qv: Variant in quests:
			if not (qv is Dictionary):
				continue
			var q: Dictionary = qv as Dictionary
			var qt := Label.new()
			var ready_tag: String = "【可复命】" if q.get("state", &"") == &"ready" else ""
			qt.text = "▸ %s %s" % [String(q.get("title", "")), ready_tag]
			qt.add_theme_font_size_override("font_size", 13)
			qt.add_theme_color_override("font_color", Color(0.98, 0.90, 0.56, 1.0) if ready_tag != "" else Color(0.92, 0.90, 0.86, 1.0))
			_quest_vbox.add_child(qt)
			for ov: Variant in q.get("objectives", []):
				if not (ov is Dictionary):
					continue
				var o: Dictionary = ov as Dictionary
				var ol := Label.new()
				var mark: String = "☑" if bool(o.get("done", false)) else "☐"
				ol.text = "   %s %s (%d/%d)" % [mark, String(o.get("label", "")), int(o.get("cur", 0)), int(o.get("req", 1))]
				ol.add_theme_font_size_override("font_size", 12)
				ol.add_theme_color_override("font_color", Color(0.62, 0.86, 0.58, 1.0) if bool(o.get("done", false)) else Color(0.82, 0.80, 0.76, 1.0))
				_quest_vbox.add_child(ol)
			if q.get("state", &"") == &"ready":
				var tn: String = String(q.get("turn_in_name", ""))
				var rl := Label.new()
				rl.text = "   ★ 请向「%s」复命领奖 [F]" % (tn if not tn.is_empty() else "委托人")
				rl.add_theme_font_size_override("font_size", 12)
				rl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42, 1.0))
				_quest_vbox.add_child(rl)

	var subs: int = int(snap.get("substitutes", 0))
	var title_s: String = String(snap.get("title", "村口学徒"))
	var has_ranged: bool = bool(snap.get("has_ranged", false))
	var in_combat: bool = bool(snap.get("combat_stance", false))
	var stance_str: String = "【临战 · 拔刀】[C 收刀]" if in_combat else "【探索 · 收刀】[C 拔刀]"
	var inv_cnt: int = (snap.get("inventory_items", []) as Array).size()
	var weapon_str: String = "飞镖 %d 式 · 行囊 %d 项  [B/I]" % [(snap.get("unlocked_weapons", []) as Array).size(), inv_cnt] if has_ranged else "纯忍刀 · 行囊 %d 项  [B/I 打开行囊]" % inv_cnt
	_status_label.text = "【%s】 %s\n替身木偶 ×%d · %s" % [title_s, stance_str, subs, weapon_str]
	if _clock_label != null and snap.has("clock_text"):
		_clock_label.text = String(snap.get("clock_text", "辰时 · 08:00"))
	if is_loadout_open():
		_refresh_loadout_panel(_last_snapshot)

func update_interact_prompt(prompt: Dictionary) -> void:
	if _prompt_panel == null or _prompt_label == null:
		return
	if prompt.is_empty():
		_prompt_panel.visible = false
	else:
		_prompt_label.text = "[F]  %s" % String(prompt.get("label", "交互"))
		_prompt_panel.visible = true

func _set_dialogue_mode_hud_hidden(in_dialogue: bool) -> void:
	var show_world_hud: bool = not in_dialogue
	if _quest_panel != null:
		_quest_panel.visible = show_world_hud
	if _status_panel != null:
		_status_panel.visible = show_world_hud
	if _minimap != null:
		_minimap.visible = show_world_hud
	if _clock_panel != null:
		_clock_panel.visible = show_world_hud
	if in_dialogue and _prompt_panel != null:
		_prompt_panel.visible = false

func _finish_dialogue_reveal() -> void:
	_dlg_reveal_done = true
	if _dlg_text != null:
		_dlg_text.visible_characters = -1
	if _dlg_choices_box != null:
		_dlg_choices_box.visible = _dlg_has_choices
	if _dlg_continue_lbl != null:
		_dlg_continue_lbl.visible = not _dlg_has_choices

## Handles mouse click on dialogue box or [F/Space/Enter]:
## 1) If typewriter is still revealing text, instantly completes the current line.
## 2) Otherwise if this step has no branching choices, advances to the next dialogue step.
func handle_dialogue_click_or_advance(allow_default_choice: bool = false) -> void:
	if _dialogue_panel == null or not _dialogue_panel.visible:
		return
	if not _dlg_reveal_done:
		_finish_dialogue_reveal()
		return
	if not _dlg_has_choices or allow_default_choice:
		dialogue_advance_requested.emit()

func update_dialogue(state: Dictionary) -> void:
	if _dialogue_panel == null:
		return
	if state.is_empty() or not bool(state.get("open", false)):
		_dialogue_panel.visible = false
		if _dialogue_backdrop != null:
			_dialogue_backdrop.visible = false
		_set_dialogue_mode_hud_hidden(false)
		return
	if _dialogue_backdrop != null:
		_dialogue_backdrop.visible = true
	_dialogue_panel.visible = true
	_set_dialogue_mode_hud_hidden(true)

	_dlg_speaker.text = "❖ %s" % String(state.get("speaker", ""))
	var l_idx: int = int(state.get("line_index", 0))
	var l_cnt: int = maxi(1, int(state.get("line_count", 1)))
	var has_more: bool = bool(state.get("has_more", l_idx + 1 < l_cnt))
	if _dlg_step_lbl != null:
		_dlg_step_lbl.text = "对话模式  ·  第 %d / %d 步" % [l_idx + 1, l_cnt]

	_dlg_full_text = String(state.get("text", ""))
	_dlg_text.text = _dlg_full_text
	_dlg_reveal_progress = 0.0
	_dlg_blink_time = 0.0
	_dlg_reveal_done = _dlg_full_text.is_empty()
	_dlg_text.visible_characters = -1 if _dlg_reveal_done else 0

	for ch in _dlg_choices_box.get_children():
		ch.queue_free()
	var choices: Array = state.get("choices", [])
	_dlg_has_choices = not choices.is_empty()
	if _dlg_has_choices:
		for i in range(choices.size()):
			var c: Dictionary = choices[i]
			var btn := Button.new()
			btn.text = "[%d]  %s" % [i + 1, String(c.get("label", "确定"))]
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.custom_minimum_size = Vector2(0, 32)
			var is_quest_act: bool = StringName(String(c.get("action", ""))) in [&"accept_quest", &"turn_in_quest"]
			btn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44, 1.0) if is_quest_act else Color(0.92, 0.90, 0.84, 1.0))
			var idx_cap: int = i
			btn.pressed.connect(func() -> void: dialogue_choice_selected.emit(idx_cap))
			_dlg_choices_box.add_child(btn)
		var hint := Label.new()
		hint.text = "点击选项或按数字键 1-%d 选择  ·  [Esc] 结束对话" % choices.size()
		hint.add_theme_font_size_override("font_size", 11)
		hint.add_theme_color_override("font_color", Color(0.68, 0.66, 0.60, 0.90))
		_dlg_choices_box.add_child(hint)
	_dlg_choices_box.visible = _dlg_has_choices and _dlg_reveal_done
	if _dlg_continue_lbl != null:
		_dlg_continue_lbl.text = "点击任意处 / [Space / F] 下一步 ▾" if has_more else "点击任意处 / [Space / F] 结束对话 ▾"
		_dlg_continue_lbl.visible = not _dlg_has_choices or not _dlg_reveal_done

func show_banner(text: String, color: Color = Color(0.98, 0.88, 0.52, 1.0)) -> void:
	if _banner_label == null:
		return
	_banner_label.text = text
	_banner_label.add_theme_color_override("font_color", color)
	_banner_label.visible = true
	_banner_timer = 3.2
