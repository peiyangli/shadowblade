class_name UIPrepLobbyModule
extends RefCounted

## 2-step pre-match lobby (map & team/character studio), geo faction board, roster & 3D stage badges.

var ui: GameUI

func _init(p_ui: GameUI) -> void:
	ui = p_ui

func _build_weapon_select(root: Control) -> void:
	ui.weapon_select_panel = Control.new()
	ui.weapon_select_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(ui.weapon_select_panel)

	# Clean Dark Sumi-e Backdrop (eliminates busy 3D map noise during 2D Map Select & Character Setup!)
	var lobby_bg := ColorRect.new()
	lobby_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	lobby_bg.color = Color(0.032, 0.040, 0.058, 0.98)
	ui.weapon_select_panel.add_child(lobby_bg)

	# Kept for compatibility with MainScene badge calls
	ui._prep_stage_badges_layer = Control.new()
	ui._prep_stage_badges_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._prep_stage_badges_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._prep_stage_badges_layer.visible = false
	ui.weapon_select_panel.add_child(ui._prep_stage_badges_layer)

	# =========================================================================
	# 1. UNIFIED TOP BAR: Return | 2-Step Breadcrumb | Summary | Rules
	# =========================================================================
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_top = 0
	top_bar.offset_bottom = 54
	var top_sb := StyleBoxFlat.new()
	top_sb.bg_color = Color(0.042, 0.052, 0.076, 0.96)
	top_sb.border_color = Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.44)
	top_sb.border_width_bottom = 1
	top_sb.content_margin_left = 18
	top_sb.content_margin_right = 18
	top_sb.content_margin_top = 7
	top_sb.content_margin_bottom = 7
	top_bar.add_theme_stylebox_override("panel", top_sb)
	ui.weapon_select_panel.add_child(top_bar)

	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 10)
	top_bar.add_child(top_row)

	var btn_home := ui._make_button("← 主菜单", GameUI.MIST_GRAY, 100, 34, 13)
	btn_home.pressed.connect(func() -> void:
		ui.set_rules_popover_open(false)
		if ui.return_to_menu_requested.get_connections().is_empty():
			ui.show_main_menu()
		else:
			ui.return_to_menu_requested.emit()
	)
	top_row.add_child(btn_home)

	var sep_t1 := ColorRect.new()
	sep_t1.custom_minimum_size = Vector2(1, 22)
	sep_t1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep_t1.color = Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.30)
	top_row.add_child(sep_t1)

	# 2-Step Clickable Breadcrumb: ① 选地图 ▸ ② 阵营与选人
	ui._step_nav_btns.clear()
	var step_defs: Array[Dictionary] = [
		{"step": GameUI.LOBBY_STEP_MAP, "txt": "① 选地图"},
		{"step": GameUI.LOBBY_STEP_TEAM, "txt": "② 阵营与选人"},
	]
	for si in range(step_defs.size()):
		if si > 0:
			top_row.add_child(ui._make_label("▸", 14, Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.55), HORIZONTAL_ALIGNMENT_CENTER, true))
		var st_idx: int = int(step_defs[si]["step"])
		var s_btn := ui._make_button(String(step_defs[si]["txt"]), GameUI.GOLD, 126, 34, 13, true)
		s_btn.pressed.connect(func() -> void:
			ui.ui_click_sfx.emit()
			ui.show_lobby_step(st_idx, false)
		)
		top_row.add_child(s_btn)
		ui._step_nav_btns.append(s_btn)

	var sp_mid1 := Control.new()
	sp_mid1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(sp_mid1)

	# Live Match Summary Pill
	var sum_pill := PanelContainer.new()
	sum_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.065, 0.080, 0.112, 0.90), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.50), 14, 4, 1, 4, 2))
	top_row.add_child(sum_pill)
	var sum_hb := HBoxContainer.new()
	sum_hb.add_theme_constant_override("separation", 8)
	sum_pill.add_child(sum_hb)
	ui._hub_map_title = ui._make_label("残月神社", 15, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	sum_hb.add_child(ui._hub_map_title)
	sum_hb.add_child(ui._make_label("·", 14, GameUI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true))
	ui._mode_summary_lbl = ui._make_label("1v1 宿命决斗 · 2/6人", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	sum_hb.add_child(ui._mode_summary_lbl)

	# Collapsible Rules Popover Trigger
	ui._btn_rules_toggle = ui._make_button("⚙ 规则 · 10点·降符 ▾", GameUI.GOLD, 224, 34, 12)
	ui._btn_rules_toggle.tooltip_text = "展开/收起战局规则：点数池、残月降符、暗夜迷雾、弹反窗口、友军伤害"
	ui._btn_rules_toggle.pressed.connect(func() -> void:
		var now_open: bool = (ui._rules_popover != null and ui._rules_popover.visible)
		ui.set_rules_popover_open(not now_open)
	)
	top_row.add_child(ui._btn_rules_toggle)

	ui._hub_map_desc = ui._make_label("", 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
	ui._hub_map_desc.visible = false
	ui.weapon_select_panel.add_child(ui._hub_map_desc)

	# Floating Lobby Toast
	ui._lobby_toast_pill = PanelContainer.new()
	ui._lobby_toast_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui._lobby_toast_pill.offset_left = -280
	ui._lobby_toast_pill.offset_right = 280
	ui._lobby_toast_pill.offset_top = 60
	ui._lobby_toast_pill.offset_bottom = 90
	ui._lobby_toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._lobby_toast_pill.visible = false
	ui._lobby_toast_lbl = ui._make_label("", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._lobby_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._lobby_toast_pill.add_child(ui._lobby_toast_lbl)
	ui.weapon_select_panel.add_child(ui._lobby_toast_pill)

	# =========================================================================
	# 2. TWO FOCUSED STEP VIEWS: ① 2D Map Gallery  |  ② Geometric Factions + 3D Studio
	# =========================================================================
	_build_step_map_view(ui.weapon_select_panel)
	_build_step_team_view(ui.weapon_select_panel)

	# =========================================================================
	# 3. SHARED OVERLAYS: Rules Popover, 20-Char Modal, 11-Weapon Modal, Map Switch Modal
	# =========================================================================
	ui._build_rules_popover(ui.weapon_select_panel)
	ui._build_char_picker_modal(ui.weapon_select_panel)
	ui._build_weapon_picker_modal(ui.weapon_select_panel)
	ui._build_map_switch_preview_modal(ui.weapon_select_panel)

	# Legacy slide-in drawers kept for backward compatibility
	ui._drawer_backdrop = Button.new()
	ui._drawer_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._drawer_backdrop.offset_top = 54
	ui._drawer_backdrop.flat = true
	ui._drawer_backdrop.visible = false
	ui._drawer_backdrop.pressed.connect(func() -> void: ui._set_active_drawer(&"", true))
	ui.weapon_select_panel.add_child(ui._drawer_backdrop)
	ui._drawer_p_skin = ui._build_character_drawer(ui.weapon_select_panel, false)
	ui._drawer_a_skin = ui._build_character_drawer(ui.weapon_select_panel, true)
	ui._drawer_p_weapon = ui._build_player_weapon_drawer(ui.weapon_select_panel)
	ui._drawer_p_build = ui._build_player_build_drawer(ui.weapon_select_panel)
	ui._drawer_ai_custom = ui._build_ai_custom_drawer(ui.weapon_select_panel)

	refresh_available_maps()
	_refresh_lobby_stepper_bar()
	_refresh_map_buttons()
	_refresh_step_map_info()
	ui._refresh_skin_buttons()
	ui._refresh_weapon_buttons()
	ui._refresh_build_ui()
	_refresh_mode_and_roster_ui()
	ui._set_active_drawer(&"", false)
	ui.set_rules_popover_open(false)

func _refresh_lobby_stepper_bar() -> void:
	for i in range(ui._step_nav_btns.size()):
		var b: Button = ui._step_nav_btns[i]
		var is_cur: bool = (i == ui.current_lobby_step)
		var is_done: bool = (i < ui.current_lobby_step)
		var col: Color = GameUI.VERMILION if is_cur else (GameUI.CYAN if is_done else GameUI.MIST_GRAY)
		ui._apply_toggle_style(b, is_cur, col, 12, 4)

func _build_step_map_view(parent: Control) -> void:
	ui._step_map_root = Control.new()
	ui._step_map_root.name = "StepMapRoot"
	ui._step_map_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._step_map_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(ui._step_map_root)

	var split := HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_FULL_RECT)
	split.offset_left = 20
	split.offset_right = -20
	split.offset_top = 66
	split.offset_bottom = -80
	split.add_theme_constant_override("separation", 16)
	ui._step_map_root.add_child(split)

	# Left Persistent Map List (348px)
	var left_d := ui._create_sumie_card(GameUI.GOLD, 14, 12, 0.94)
	ui._step_map_left_card = left_d["frame"]
	ui._step_map_left_card.name = "StepMapLeftCard"
	ui._step_map_left_card.custom_minimum_size = Vector2(348, 0)
	(left_d["orn"] as UISumieWidgets.SumieCornerOrnament).corner_len = 14.0
	split.add_child(ui._step_map_left_card)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 8)
	(left_d["content"] as MarginContainer).add_child(lvb)

	var lhdr := HBoxContainer.new()
	lhdr.add_theme_constant_override("separation", 8)
	lvb.add_child(lhdr)
	var lbar := ColorRect.new()
	lbar.custom_minimum_size = Vector2(4, 22)
	lbar.color = UISumieArt.GOLD_BRIGHT
	lhdr.add_child(lbar)
	var lttl := ui._make_label("选择决斗境域", 19, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	lttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lhdr.add_child(lttl)
	lhdr.add_child(ui._make_label("持久化地图", 11, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true))

	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 5)
	lvb.add_child(cat_row)
	ui._step_map_cat_btns.clear()
	for cf: Dictionary in [
		{"id": &"all", "txt": "全部地图"},
		{"id": &"standard", "txt": "标准 2-6人"},
		{"id": &"large", "txt": "大型 8-16人"},
	]:
		var cid: StringName = cf["id"]
		var cbtn := ui._make_button(String(cf["txt"]), GameUI.GOLD, 74, 26, 11)
		cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtn.pressed.connect(func() -> void:
			ui.ui_click_sfx.emit()
			ui._step_map_cat_filter = cid
			refresh_available_maps()
		)
		cat_row.add_child(cbtn)
		ui._step_map_cat_btns[cid] = cbtn

	var mscroll := ScrollContainer.new()
	mscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lvb.add_child(mscroll)
	ui._step_map_list_box = VBoxContainer.new()
	ui._step_map_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._step_map_list_box.add_theme_constant_override("separation", 6)
	mscroll.add_child(ui._step_map_list_box)

	# Right Large 2D Map Preview Card (expands to fill remaining width!)
	var right_d := ui._create_sumie_card(GameUI.CYAN, 14, 12, 0.94)
	ui._step_map_info_card = right_d["frame"]
	ui._step_map_info_card.name = "StepMapPreviewCard"
	ui._step_map_info_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(right_d["orn"] as UISumieWidgets.SumieCornerOrnament).corner_len = 16.0
	split.add_child(ui._step_map_info_card)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 10)
	(right_d["content"] as MarginContainer).add_child(rvb)

	# 2D Preview Image Container
	var img_frame := PanelContainer.new()
	img_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	img_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	img_frame.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.02, 0.025, 0.038, 1.0), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.45), 2, 2, 1, 2, 2))
	rvb.add_child(img_frame)

	ui._step_map_preview_tex = TextureRect.new()
	ui._step_map_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ui._step_map_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ui._step_map_preview_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._step_map_preview_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	img_frame.add_child(ui._step_map_preview_tex)

	# Clean Map Details Footer below the 2D Preview Image
	var info_hb := HBoxContainer.new()
	info_hb.add_theme_constant_override("separation", 14)
	rvb.add_child(info_hb)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 3)
	info_hb.add_child(title_vb)

	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 10)
	title_vb.add_child(t_row)
	ui._step_map_info_title = ui._make_label("残月神社", 24, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	t_row.add_child(ui._step_map_info_title)
	ui._step_map_info_sub = ui._make_label("标准竞技场 · 红枫月庭", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._step_map_info_sub.size_flags_vertical = Control.SIZE_SHRINK_END
	t_row.add_child(ui._step_map_info_sub)

	ui._step_map_info_cap = ui._make_label("尺寸 24×24m · 上限 6 人 · 最多 4 阵营", 12, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	title_vb.add_child(ui._step_map_info_cap)
	ui._step_map_info_tag = ui._make_label("", 12, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	ui._step_map_info_tag.autowrap_mode = TextServer.AUTOWRAP_WORD
	title_vb.add_child(ui._step_map_info_tag)
	ui._step_map_info_file = ui._make_label("", 10, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
	title_vb.add_child(ui._step_map_info_file)

	var fm_vb := VBoxContainer.new()
	fm_vb.custom_minimum_size = Vector2(240, 0)
	fm_vb.add_theme_constant_override("separation", 5)
	info_hb.add_child(fm_vb)
	fm_vb.add_child(ui._make_label("推荐阵型", 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._step_map_info_forms = HFlowContainer.new()
	ui._step_map_info_forms.add_theme_constant_override("h_separation", 5)
	ui._step_map_info_forms.add_theme_constant_override("v_separation", 4)
	fm_vb.add_child(ui._step_map_info_forms)

	# Bottom Action Bar for Step 1
	var bot1 := _make_step_bottom_bar(ui._step_map_root)
	var b1_row := HBoxContainer.new()
	b1_row.alignment = BoxContainer.ALIGNMENT_CENTER
	b1_row.add_theme_constant_override("separation", 12)
	bot1.add_child(b1_row)

	ui._step_map_bottom_lbl = ui._make_label("已选境域：残月神社", 13, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._step_map_bottom_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b1_row.add_child(ui._step_map_bottom_lbl)

	var btn_quick_go := ui._make_button("⚡ 沿用上次配置速开", GameUI.GOLD, 196, 44, 14)
	btn_quick_go.pressed.connect(func() -> void:
		ui.ui_click_sfx.emit()
		ui._launch_configured_match()
	)
	b1_row.add_child(btn_quick_go)

	var btn_next_team := ui._make_button("下一步：阵营与选人 →", GameUI.VERMILION, 232, 46, 17, true)
	btn_next_team.pressed.connect(func() -> void:
		ui.ui_click_sfx.emit()
		ui.show_lobby_step(GameUI.LOBBY_STEP_TEAM, false)
	)
	b1_row.add_child(btn_next_team)

func _build_step_team_view(parent: Control) -> void:
	ui._step_team_root = Control.new()
	ui._step_team_root.name = "StepTeamRoot"
	ui._step_team_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._step_team_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._step_team_root.visible = false
	parent.add_child(ui._step_team_root)

	# Compact Top Formation & Regime Strip (y = 58..98)
	var fbar := PanelContainer.new()
	fbar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fbar.offset_top = 58
	fbar.offset_bottom = 98
	fbar.offset_left = 18
	fbar.offset_right = -18
	fbar.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.048, 0.060, 0.088, 0.94), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.36), 12, 4, 1, 3, 2))
	ui._step_team_root.add_child(fbar)

	var frow := HBoxContainer.new()
	frow.alignment = BoxContainer.ALIGNMENT_CENTER
	frow.add_theme_constant_override("separation", 6)
	fbar.add_child(frow)

	frow.add_child(ui._make_label("阵型", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._top_formations_row = HBoxContainer.new()
	ui._top_formations_row.add_theme_constant_override("separation", 4)
	frow.add_child(ui._top_formations_row)

	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frow.add_child(fsp)

	ui._btn_regime_team = ui._make_button("阵营战", GameUI.CYAN, 64, 28, 12)
	ui._btn_regime_team.pressed.connect(func() -> void:
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		if not mdef.allow_team_mode:
			ui.show_lobby_toast("当前地图仅开放自由混战", GameUI.VERMILION)
			return
		var cfg := ui.get_active_match_config()
		if cfg.is_ffa:
			cfg.set_ffa_mode(false, mdef)
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	frow.add_child(ui._btn_regime_team)

	ui._btn_regime_ffa = ui._make_button("混战", GameUI.GOLD, 54, 28, 12)
	ui._btn_regime_ffa.pressed.connect(func() -> void:
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		if not mdef.allow_ffa_mode:
			ui.show_lobby_toast("当前地图仅开放阵营对抗", GameUI.VERMILION)
			return
		var cfg := ui.get_active_match_config()
		if not cfg.is_ffa:
			cfg.set_ffa_mode(true, mdef)
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	frow.add_child(ui._btn_regime_ffa)

	ui._faction_count_row = HBoxContainer.new()
	ui._faction_count_row.add_theme_constant_override("separation", 4)
	frow.add_child(ui._faction_count_row)
	ui._btn_fcount_minus = ui._make_button("−", GameUI.MIST_GRAY, 26, 26, 12)
	ui._btn_fcount_minus.pressed.connect(func() -> void:
		var cfg := ui.get_active_match_config()
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		if cfg.faction_count > 2:
			cfg.set_faction_count(cfg.faction_count - 1, mdef)
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	ui._faction_count_row.add_child(ui._btn_fcount_minus)
	ui._faction_count_lbl = ui._make_label("2阵营", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._faction_count_lbl.custom_minimum_size = Vector2(44, 0)
	ui._faction_count_row.add_child(ui._faction_count_lbl)
	ui._btn_fcount_plus = ui._make_button("+", GameUI.GOLD, 26, 26, 12)
	ui._btn_fcount_plus.pressed.connect(func() -> void:
		var cfg := ui.get_active_match_config()
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		if cfg.faction_count < cfg.get_effective_max_factions():
			cfg.set_faction_count(cfg.faction_count + 1, mdef)
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	ui._faction_count_row.add_child(ui._btn_fcount_plus)

	ui._btn_rebalance = ui._make_button("⚖ 均分", GameUI.CYAN, 62, 28, 11)
	ui._btn_rebalance.pressed.connect(func() -> void:
		var cfg := ui.get_active_match_config()
		cfg.rebalance_teams(MapDefinition.load_map(ui.selected_map_id))
		_refresh_mode_and_roster_ui()
		ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	frow.add_child(ui._btn_rebalance)

	var btn_all_rand := ui._make_button("🎲 全AI随机", GameUI.GOLD, 86, 28, 11)
	btn_all_rand.pressed.connect(func() -> void:
		var cfg := ui.get_active_match_config()
		if cfg != null:
			ui.ui_click_sfx.emit()
			cfg.set_all_ai_random()
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
			ui.show_lobby_toast("已将全部电脑设为神秘随机忍众", GameUI.GOLD)
	)
	frow.add_child(btn_all_rand)

	# Main Split: Left ~62% Geometric Faction Board | Right ~38% 3D Studio & Loadout
	var main_split := HBoxContainer.new()
	main_split.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_split.offset_left = 18
	main_split.offset_right = -18
	main_split.offset_top = 104
	main_split.offset_bottom = -14
	main_split.add_theme_constant_override("separation", 14)
	ui._step_team_root.add_child(main_split)

	# --- LEFT ~62%: GEOMETRIC FACTION BOARD ---
	var left_d := ui._create_sumie_card(GameUI.CYAN, 12, 10, 0.92)
	ui._hub_left_card = left_d["frame"]
	ui._hub_left_card.name = "GeoFactionBoardCard"
	ui._hub_left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._hub_left_card.size_flags_stretch_ratio = 1.62
	(left_d["orn"] as UISumieWidgets.SumieCornerOrnament).corner_len = 14.0
	main_split.add_child(ui._hub_left_card)

	var l_vb := VBoxContainer.new()
	l_vb.add_theme_constant_override("separation", 8)
	(left_d["content"] as MarginContainer).add_child(l_vb)

	# Validation Banner (only visible when invalid)
	ui._roster_validation_banner = PanelContainer.new()
	ui._roster_validation_banner.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.16, 0.05, 0.055, 0.94), GameUI.VERMILION, 10, 5, 1, 3, 2))
	ui._roster_validation_banner.visible = false
	l_vb.add_child(ui._roster_validation_banner)
	ui._roster_validation_lbl = ui._make_label("", 12, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._roster_validation_banner.add_child(ui._roster_validation_lbl)

	# Geometric Faction Container (dynamically laid out for 2 / 3 / 4 / 5-6 / FFA!)
	ui._geo_faction_board = Control.new()
	ui._geo_faction_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._geo_faction_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l_vb.add_child(ui._geo_faction_board)

	# --- RIGHT ~38%: INDEPENDENT 3D CHARACTER STUDIO + FULL WEAPON/ATTRIBUTE CONFIG ---
	var right_d := ui._create_sumie_card(GameUI.GOLD, 12, 10, 0.94)
	ui._right_studio_card = right_d["frame"]
	ui._hub_right_card = ui._right_studio_card
	ui._right_studio_card.name = "RightCharacterStudioCard"
	ui._right_studio_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._right_studio_card.size_flags_stretch_ratio = 1.0
	(right_d["orn"] as UISumieWidgets.SumieCornerOrnament).corner_len = 14.0
	main_split.add_child(ui._right_studio_card)

	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 8)
	(right_d["content"] as MarginContainer).add_child(r_vb)

	# 1) Top 3D Spotlight Viewport (prominent hero focus!)
	var vp_frame := PanelContainer.new()
	vp_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.size_flags_stretch_ratio = 0.82
	vp_frame.custom_minimum_size = Vector2(0, 188)
	vp_frame.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.025, 0.032, 0.048, 1.0), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.42), 2, 2, 1, 2, 2))
	r_vb.add_child(vp_frame)

	var vp_wrap := Control.new()
	vp_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.add_child(vp_wrap)

	ui._studio_viewport = CharacterStudioViewport.new()
	ui._studio_viewport.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp_wrap.add_child(ui._studio_viewport)

	ui._studio_overlay_lbl = ui._make_label("拖动旋转 360°", 10, Color(0.75, 0.80, 0.88, 0.72), HORIZONTAL_ALIGNMENT_RIGHT)
	ui._studio_overlay_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ui._studio_overlay_lbl.offset_left = -150
	ui._studio_overlay_lbl.offset_right = -8
	ui._studio_overlay_lbl.offset_top = 6
	ui._studio_overlay_lbl.offset_bottom = 22
	ui._studio_overlay_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp_wrap.add_child(ui._studio_overlay_lbl)

	# 2) Scrollable Character / Weapon / Attribute Config Section (0 overflow at 720p!)
	var cfg_scroll := ScrollContainer.new()
	cfg_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cfg_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cfg_scroll.size_flags_stretch_ratio = 1.18
	cfg_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r_vb.add_child(cfg_scroll)

	var cvb := VBoxContainer.new()
	cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cvb.add_theme_constant_override("separation", 7)
	cfg_scroll.add_child(cvb)

	# Identity & Change Character Row
	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 8)
	cvb.add_child(id_row)
	var id_txt := VBoxContainer.new()
	id_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_txt.add_theme_constant_override("separation", 1)
	id_row.add_child(id_txt)
	ui._studio_name_lbl = ui._make_label("★ 我 · 无名·残月", 18, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	ui._studio_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	id_txt.add_child(ui._studio_name_lbl)
	ui._studio_role_lbl = ui._make_label("① 青月阵 · 本地玩家", 11, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	id_txt.add_child(ui._studio_role_lbl)

	ui._studio_btn_change_char = ui._make_button("更换角色", GameUI.CYAN, 96, 32, 12, true)
	ui._studio_btn_change_char.pressed.connect(func() -> void:
		ui.ui_click_sfx.emit()
		ui._open_char_picker_modal()
	)
	id_row.add_child(ui._studio_btn_change_char)

	# AI-only bar: Difficulty (下/中/上) + Mystery Random Toggle
	ui._studio_ai_bar = HBoxContainer.new()
	ui._studio_ai_bar.add_theme_constant_override("separation", 5)
	ui._studio_ai_bar.visible = false
	cvb.add_child(ui._studio_ai_bar)
	ui._studio_ai_diff_btns.clear()
	for d_info: Dictionary in [
		{"id": &"genin", "lbl": "下忍"},
		{"id": &"chunin", "lbl": "中忍"},
		{"id": &"jonin", "lbl": "上忍"},
	]:
		var did: StringName = d_info["id"]
		var db := ui._make_button(String(d_info["lbl"]), GameUI.VERMILION, 54, 26, 11)
		db.pressed.connect(func() -> void:
			var sl := ui._get_selected_slot()
			if sl != null and sl.is_ai:
				sl.ai_difficulty = did
				if sl.actor_id == 2:
					AppSettings.ai_difficulty_id = did
				ui._persist_builds()
				_refresh_mode_and_roster_ui()
		)
		ui._studio_ai_bar.add_child(db)
		ui._studio_ai_diff_btns[did] = db

	ui._studio_ai_random_btn = ui._make_button("🎲 设为随机", GameUI.GOLD, 92, 26, 11)
	ui._studio_ai_random_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._studio_ai_random_btn.pressed.connect(func() -> void:
		var sl := ui._get_selected_slot()
		if sl != null and sl.is_ai:
			ui.ui_click_sfx.emit()
			if sl.is_random_ai:
				ui._open_char_picker_modal()
			else:
				sl.set_random_ai()
				_refresh_mode_and_roster_ui()
				ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	ui._studio_ai_bar.add_child(ui._studio_ai_random_btn)

	# Mystery Random AI Info Card (shown when slot.is_ai and slot.is_random_ai)
	ui._studio_mystery_box = PanelContainer.new()
	ui._studio_mystery_box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.055, 0.068, 0.098, 0.90), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.45), 12, 12, 1, 3, 2))
	ui._studio_mystery_box.visible = false
	cvb.add_child(ui._studio_mystery_box)
	var mvb := VBoxContainer.new()
	mvb.add_theme_constant_override("separation", 8)
	ui._studio_mystery_box.add_child(mvb)
	mvb.add_child(ui._make_label("? 神秘随机忍众", 14, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var mdesc := ui._make_label("开战瞬间将从全部 20 位固定配置角色中无重复抽取，并自动配备该角色的招牌飞镖与公平属性加点。", 12, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	mdesc.autowrap_mode = TextServer.AUTOWRAP_WORD
	mvb.add_child(mdesc)
	var btn_pick_fixed := ui._make_button("改为指定固定角色（可自定飞镖与加点）", GameUI.CYAN, 220, 32, 12)
	btn_pick_fixed.pressed.connect(func() -> void:
		ui.ui_click_sfx.emit()
		ui._open_char_picker_modal()
	)
	mvb.add_child(btn_pick_fixed)

	# Full Loadout Box (Player OR any Fixed AI -> Weapon + Attribute Points!)
	ui._studio_loadout_box = VBoxContainer.new()
	ui._studio_loadout_box.add_theme_constant_override("separation", 7)
	cvb.add_child(ui._studio_loadout_box)

	# 4-Slot Multi-Shuriken Pouch (1 / 2 / 3 / 4 hot-swap in battle, distinct weapons)
	var w_panel := PanelContainer.new()
	w_panel.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.052, 0.072, 0.102, 0.88), Color(GameUI.CYAN.r, GameUI.CYAN.g, GameUI.CYAN.b, 0.42), 10, 7, 1, 3, 2))
	ui._studio_loadout_box.add_child(w_panel)
	var w_vb := VBoxContainer.new()
	w_vb.add_theme_constant_override("separation", 5)
	w_panel.add_child(w_vb)

	var w_hdr := HBoxContainer.new()
	w_hdr.add_theme_constant_override("separation", 6)
	w_vb.add_child(w_hdr)
	ui._studio_weapon_icon = UISumieWidgets.WeaponGlyphIcon.new()
	ui._studio_weapon_icon.custom_minimum_size = Vector2(20, 20)
	ui._studio_weapon_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	w_hdr.add_child(ui._studio_weapon_icon)
	ui._studio_weapon_name_lbl = ui._make_label("忍装行囊（拖动排序 · 点选换镖）", 11, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._studio_weapon_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_hdr.add_child(ui._studio_weapon_name_lbl)
	ui._studio_weapon_tag_lbl = ui._make_label("已占 3 / 3 槽", 10, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	w_hdr.add_child(ui._studio_weapon_tag_lbl)

	# Quick 3-Slot Archetype Presets (新手均衡 / 双镖游击 / 铁壁双镖 / 双镖速攻 / 三镖刺客 / 四镖狂徒)
	var pre_row := HBoxContainer.new()
	pre_row.add_theme_constant_override("separation", 3)
	w_vb.add_child(pre_row)
	ui._studio_loadout_preset_btns.clear()
	for p_meta: Dictionary in LoadoutGear.get_archetype_presets():
		var pid: StringName = p_meta["id"]
		var p_btn := ui._make_button(String(p_meta["short"]), GameUI.GOLD, 0, 22, 10)
		p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_btn.tooltip_text = "%s：%s" % [String(p_meta["name"]), String(p_meta["desc"])]
		var pid_cap: StringName = pid
		p_btn.pressed.connect(func() -> void:
			var cur_sl := ui._get_selected_slot()
			if cur_sl == null:
				return
			ui.ui_click_sfx.emit()
			cur_sl.apply_loadout_preset(pid_cap)
			if not cur_sl.is_ai:
				ui.selected_player_weapons = cur_sl.get_weapon_loadout()
				ui.selected_player_weapon = cur_sl.weapon_id
				ui.selected_player_gear = cur_sl.get_gear_loadout()
			elif cur_sl.actor_id == 2:
				ui.selected_ai_weapons = cur_sl.get_weapon_loadout()
				ui.selected_ai_weapon = cur_sl.weapon_id
				ui.selected_ai_gear = cur_sl.get_gear_loadout()
			ui._persist_builds()
			ui.weapon_preview_changed.emit(cur_sl.actor_id, cur_sl.weapon_id)
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
		)
		pre_row.add_child(p_btn)
		ui._studio_loadout_preset_btns[pid] = p_btn

	# 3 Core Tactical Gear Toggles (each costs 1 of the 3 shared free slots)
	var gear_row := HBoxContainer.new()
	gear_row.add_theme_constant_override("separation", 5)
	w_vb.add_child(gear_row)
	ui._studio_gear_btns.clear()
	for gid: StringName in LoadoutGear.ALL_GEAR_IDS:
		var gm: Dictionary = LoadoutGear.get_gear_meta(gid)
		var g_btn := Button.new()
		g_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g_btn.custom_minimum_size = Vector2(0, 34)
		g_btn.add_theme_font_size_override("font_size", 11)
		g_btn.tooltip_text = "%s（%s）\n%s" % [String(gm["slot_title"]), String(gm["key_hint"]), String(gm["desc"])]
		var gid_cap: StringName = gid
		g_btn.pressed.connect(func() -> void:
			var cur_sl := ui._get_selected_slot()
			if cur_sl == null:
				return
			if cur_sl.toggle_gear(gid_cap):
				ui.ui_click_sfx.emit()
				if not cur_sl.is_ai:
					ui.selected_player_gear = cur_sl.get_gear_loadout()
					ui.selected_player_weapons = cur_sl.get_weapon_loadout()
					ui.selected_player_weapon = cur_sl.weapon_id
				elif cur_sl.actor_id == 2:
					ui.selected_ai_gear = cur_sl.get_gear_loadout()
					ui.selected_ai_weapons = cur_sl.get_weapon_loadout()
					ui.selected_ai_weapon = cur_sl.weapon_id
				ui._persist_builds()
				_refresh_mode_and_roster_ui()
				ui.prep_roster_changed.emit(ui.get_active_match_config())
		)
		ui._attach_hover_feedback(g_btn)
		gear_row.add_child(g_btn)
		ui._studio_gear_btns[gid] = g_btn

	var slots_grid := HBoxContainer.new()
	slots_grid.add_theme_constant_override("separation", 4)
	w_vb.add_child(slots_grid)
	ui._studio_weapon_slot_btns.clear()
	for s_idx in range(AppSettings.MAX_WEAPON_SLOTS + 1):
		var s_btn := Button.new()
		s_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_btn.custom_minimum_size = Vector2(0, 50)
		var idx_cap: int = s_idx
		s_btn.pressed.connect(func() -> void:
			var cur_sl := ui._get_selected_slot()
			if cur_sl == null:
				return
			var k_i: int = cur_sl.get_katana_bar_index()
			if idx_cap == k_i:
				ui.ui_click_sfx.emit()
				return
			ui.ui_click_sfx.emit()
			var r_slot: int = idx_cap if idx_cap < k_i else (idx_cap - 1)
			ui._open_weapon_picker_modal(r_slot)
		)
		s_btn.set_drag_forwarding(
			_weapon_slot_get_drag_data.bind(idx_cap, s_btn),
			_weapon_slot_can_drop_data.bind(idx_cap),
			_weapon_slot_drop_data.bind(idx_cap)
		)
		ui._attach_hover_feedback(s_btn)
		slots_grid.add_child(s_btn)

		var svb := VBoxContainer.new()
		svb.set_anchors_preset(Control.PRESET_FULL_RECT)
		svb.offset_left = 4
		svb.offset_right = -4
		svb.offset_top = 3
		svb.offset_bottom = -3
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		svb.add_theme_constant_override("separation", 1)
		svb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s_btn.add_child(svb)

		var top_r := HBoxContainer.new()
		top_r.alignment = BoxContainer.ALIGNMENT_CENTER
		top_r.add_theme_constant_override("separation", 4)
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svb.add_child(top_r)

		var k_lbl := ui._make_label(str(s_idx + 1), 10, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
		k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(k_lbl)

		var ic := UISumieWidgets.WeaponGlyphIcon.new()
		ic.custom_minimum_size = Vector2(18, 18)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(ic)

		var nm_l := ui._make_label("+ 空槽", 10, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
		nm_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svb.add_child(nm_l)

		var am_l := ui._make_label("", 9, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_CENTER)
		am_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svb.add_child(am_l)

		ui._studio_weapon_slot_btns.append({
			"btn": s_btn,
			"key_lbl": k_lbl,
			"icon": ic,
			"name_lbl": nm_l,
			"ammo_lbl": am_l,
		})

	# Attribute Points Header: Keep Default vs Custom + Remaining Points
	var b_hdr := HBoxContainer.new()
	b_hdr.add_theme_constant_override("separation", 5)
	ui._studio_loadout_box.add_child(b_hdr)
	b_hdr.add_child(ui._make_label("属性加点", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._studio_btn_default_build = ui._make_button("保持默认", GameUI.CYAN, 72, 24, 11)
	ui._studio_btn_default_build.pressed.connect(func() -> void:
		var sl := ui._get_selected_slot()
		if sl == null:
			return
		ui.ui_click_sfx.emit()
		sl.restore_default_build(ui.selected_budget, ui.build_config)
		if not sl.is_ai:
			ui.player_build = sl.build.duplicate_build()
		ui._persist_builds()
		_refresh_mode_and_roster_ui()
	)
	b_hdr.add_child(ui._studio_btn_default_build)
	ui._studio_btn_custom_build = ui._make_button("自定义", GameUI.GOLD, 58, 24, 11)
	ui._studio_btn_custom_build.pressed.connect(func() -> void:
		var sl := ui._get_selected_slot()
		if sl == null:
			return
		ui.ui_click_sfx.emit()
		sl.use_default_build = false
		_refresh_mode_and_roster_ui()
	)
	b_hdr.add_child(ui._studio_btn_custom_build)
	ui._studio_build_pts_lbl = ui._make_label("剩 0/10", 11, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	ui._studio_build_pts_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_hdr.add_child(ui._studio_build_pts_lbl)

	# 5 Quick Archetype Presets Row
	var bp_row := HBoxContainer.new()
	bp_row.add_theme_constant_override("separation", 4)
	ui._studio_loadout_box.add_child(bp_row)
	for p_info: Dictionary in ui.build_config.get_preset_list():
		var pr_id: StringName = p_info["id"]
		var pb := ui._make_button(String(p_info["name"]).substr(0, 2), GameUI.CYAN, 44, 22, 10)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.tooltip_text = "套用流派：%s" % String(p_info["name"])
		pb.pressed.connect(func() -> void:
			var sl := ui._get_selected_slot()
			if sl == null:
				return
			ui.ui_click_sfx.emit()
			sl.build = ActorBuild.create_preset(pr_id, ui.selected_budget, ui.build_config)
			sl.use_default_build = false
			if not sl.is_ai:
				ui.player_build = sl.build.duplicate_build()
			ui._persist_builds()
			_refresh_mode_and_roster_ui()
		)
		bp_row.add_child(pb)

	# 8 Stat Rows (Direct - / + for BOTH Player and Fixed AI!)
	ui._studio_stat_rows.clear()
	for sid_b: StringName in BuildConfig.ALL_STAT_IDS:
		var meta: Dictionary = ui.build_config.get_stat_meta(sid_b)
		var sr_hb := HBoxContainer.new()
		sr_hb.add_theme_constant_override("separation", 4)
		ui._studio_loadout_box.add_child(sr_hb)
		var nl := ui._make_label(String(meta["name"]), 11, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
		nl.custom_minimum_size = Vector2(58, 0)
		nl.tooltip_text = String(meta["desc"])
		sr_hb.add_child(nl)
		var meter := UISumieWidgets.StatPipMeter.new()
		meter.set_values(0, ui.build_config.get_max_level(sid_b), GameUI.CYAN)
		meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meter.custom_minimum_size = Vector2(72, 15)
		sr_hb.add_child(meter)
		var vl := ui._make_label("0/%d" % ui.build_config.get_max_level(sid_b), 10, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_RIGHT, true)
		vl.custom_minimum_size = Vector2(26, 0)
		sr_hb.add_child(vl)
		var sid_cap: StringName = sid_b
		var bm := ui._make_button("−", GameUI.MIST_GRAY, 24, 22, 11)
		bm.pressed.connect(func() -> void: _adjust_selected_slot_stat(sid_cap, -1))
		sr_hb.add_child(bm)
		var bp := ui._make_button("+", GameUI.CYAN, 24, 22, 11)
		bp.pressed.connect(func() -> void: _adjust_selected_slot_stat(sid_cap, 1))
		sr_hb.add_child(bp)
		ui._studio_stat_rows[sid_b] = {"meter": meter, "val": vl, "minus": bm, "plus": bp}

	# 3) Bottom Launch Row inside Right Card
	var launch_row := HBoxContainer.new()
	launch_row.add_theme_constant_override("separation", 8)
	r_vb.add_child(launch_row)
	var btn_back_m := ui._make_button("← 换地图", GameUI.MIST_GRAY, 94, 44, 13)
	btn_back_m.pressed.connect(func() -> void:
		ui.ui_click_sfx.emit()
		ui.show_lobby_step(GameUI.LOBBY_STEP_MAP, false)
	)
	launch_row.add_child(btn_back_m)

	ui._btn_launch_match = ui._make_button("拔刀 · 进入战场", GameUI.VERMILION, 180, 44, 17, true)
	ui._btn_launch_match.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._btn_launch_match.pressed.connect(ui._launch_configured_match)
	launch_row.add_child(ui._btn_launch_match)
	ui._step_team_next_btn = ui._btn_launch_match

func _adjust_selected_slot_stat(stat_id: StringName, delta_v: int) -> void:
	var sl := ui._get_selected_slot()
	if sl == null or (sl.is_ai and sl.is_random_ai) or ui.selected_budget <= 0:
		return
	if sl.build == null:
		sl.build = ActorBuild.create_empty(ui.selected_budget)
	var cur_l: int = sl.build.get_level(stat_id)
	var max_l: int = ui.build_config.get_max_level(stat_id)
	if delta_v > 0 and (cur_l >= max_l or sl.build.get_remaining() <= 0):
		return
	if delta_v < 0 and cur_l <= 0:
		return
	sl.build.points[stat_id] = cur_l + delta_v
	sl.build.label = "自定义"
	sl.use_default_build = false
	if not sl.is_ai:
		ui.player_build = sl.build.duplicate_build()
	ui._persist_builds()
	_refresh_mode_and_roster_ui()

func _rebuild_geo_faction_board() -> void:
	if ui._geo_faction_board == null:
		return
	for ch in ui._geo_faction_board.get_children():
		ch.queue_free()
	ui._roster_group_nodes.clear()
	var cfg: MatchModeConfig = ui.get_active_match_config()
	if cfg == null:
		return

	if cfg.is_ffa:
		var ffa_vb := VBoxContainer.new()
		ffa_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		ffa_vb.add_theme_constant_override("separation", 8)
		ui._geo_faction_board.add_child(ffa_vb)

		var ffa_hdr := HBoxContainer.new()
		ffa_hdr.add_theme_constant_override("separation", 8)
		ffa_vb.add_child(ffa_hdr)
		var ft := ui._make_label("自由混战 · 各自为战（%d / %d 人）" % [cfg.slots.size(), cfg.get_effective_max_actors()], 16, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, false, true)
		ft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ffa_hdr.add_child(ft)
		var btn_add_ffa := ui._make_button("+ 添加混战电脑", GameUI.GOLD, 130, 30, 12)
		btn_add_ffa.disabled = not cfg.can_add_slot()
		btn_add_ffa.pressed.connect(func() -> void: _add_ai_to_team(0))
		ffa_hdr.add_child(btn_add_ffa)

		var ffa_sc := ScrollContainer.new()
		ffa_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ffa_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		ffa_vb.add_child(ffa_sc)
		var ffa_grid := GridContainer.new()
		ffa_grid.columns = 2
		ffa_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ffa_grid.add_theme_constant_override("h_separation", 8)
		ffa_grid.add_theme_constant_override("v_separation", 8)
		ffa_sc.add_child(ffa_grid)
		for sl_f: MatchModeConfig.ActorSlot in cfg.get_sorted_slots_by_faction():
			var fcol_f: Color = FactionPalette.get_team_color(0, sl_f.actor_id)
			ffa_grid.add_child(_create_geo_char_card(sl_f, fcol_f, cfg, false))
		return

	var k: int = clampi(cfg.faction_count, 2, cfg.get_effective_max_factions())
	if k == 2:
		# 2 Factions: Classic Left / Right Split
		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.add_theme_constant_override("separation", 12)
		ui._geo_faction_board.add_child(hb)
		hb.add_child(_create_geo_faction_cell(1, cfg, false))
		hb.add_child(_create_geo_faction_cell(2, cfg, false))
	elif k == 3:
		# 3 Factions: Top 1 Centered + Bottom 2 Side-by-Side
		var vb3 := VBoxContainer.new()
		vb3.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb3.add_theme_constant_override("separation", 10)
		ui._geo_faction_board.add_child(vb3)

		var top_row3 := HBoxContainer.new()
		top_row3.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb3.add_child(top_row3)
		var sp_l := Control.new()
		sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_l.size_flags_stretch_ratio = 0.22
		top_row3.add_child(sp_l)
		var cell1 := _create_geo_faction_cell(1, cfg, false)
		cell1.size_flags_stretch_ratio = 0.56
		top_row3.add_child(cell1)
		var sp_r := Control.new()
		sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp_r.size_flags_stretch_ratio = 0.22
		top_row3.add_child(sp_r)

		var bot_row3 := HBoxContainer.new()
		bot_row3.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bot_row3.add_theme_constant_override("separation", 10)
		vb3.add_child(bot_row3)
		bot_row3.add_child(_create_geo_faction_cell(2, cfg, false))
		bot_row3.add_child(_create_geo_faction_cell(3, cfg, false))
	elif k == 4:
		# 4 Factions: 2x2 Quadrant Grid
		var g4 := GridContainer.new()
		g4.columns = 2
		g4.set_anchors_preset(Control.PRESET_FULL_RECT)
		g4.add_theme_constant_override("h_separation", 10)
		g4.add_theme_constant_override("v_separation", 10)
		ui._geo_faction_board.add_child(g4)
		for tid4 in range(1, 5):
			g4.add_child(_create_geo_faction_cell(tid4, cfg, true))
	elif k == 5 or k == 6:
		# 5 or 6 Factions: Ring Around Center Battle Crest!
		# 3x3 Layout: Top=[1, (center-top), 2], Mid=[5, CREST, 3], Bot=[4, ..., 6]
		var vb_ring := VBoxContainer.new()
		vb_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb_ring.add_theme_constant_override("separation", 8)
		ui._geo_faction_board.add_child(vb_ring)

		# Top Row: 2 factions (1 & 2)
		var r_top := HBoxContainer.new()
		r_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
		r_top.add_theme_constant_override("separation", 8)
		vb_ring.add_child(r_top)
		r_top.add_child(_create_geo_faction_cell(1, cfg, true))
		r_top.add_child(_create_geo_faction_cell(2, cfg, true))

		# Middle Row: Left Faction (5) | Center Crescent Crest | Right Faction (3)
		var r_mid := HBoxContainer.new()
		r_mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		r_mid.add_theme_constant_override("separation", 8)
		vb_ring.add_child(r_mid)
		var left_mid := _create_geo_faction_cell(5, cfg, true)
		left_mid.size_flags_stretch_ratio = 1.15
		r_mid.add_child(left_mid)
		var crest := _create_center_ring_crest(cfg)
		crest.size_flags_stretch_ratio = 0.70
		r_mid.add_child(crest)
		var right_mid := _create_geo_faction_cell(3, cfg, true)
		right_mid.size_flags_stretch_ratio = 1.15
		r_mid.add_child(right_mid)

		# Bottom Row: Faction 4 (centered if k==5, or 4 & 6 side-by-side if k==6)
		var r_bot := HBoxContainer.new()
		r_bot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		r_bot.add_theme_constant_override("separation", 8)
		vb_ring.add_child(r_bot)
		if k == 5:
			var bl := Control.new()
			bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bl.size_flags_stretch_ratio = 0.22
			r_bot.add_child(bl)
			var c4 := _create_geo_faction_cell(4, cfg, true)
			c4.size_flags_stretch_ratio = 0.56
			r_bot.add_child(c4)
			var br := Control.new()
			br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			br.size_flags_stretch_ratio = 0.22
			r_bot.add_child(br)
		else:
			r_bot.add_child(_create_geo_faction_cell(4, cfg, true))
			r_bot.add_child(_create_geo_faction_cell(6, cfg, true))
	else:
		# >6 Factions (large custom/test maps): Clean scrollable 2-column grid
		var sc_many := ScrollContainer.new()
		sc_many.set_anchors_preset(Control.PRESET_FULL_RECT)
		sc_many.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		ui._geo_faction_board.add_child(sc_many)
		var g_many := GridContainer.new()
		g_many.columns = 2
		g_many.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g_many.add_theme_constant_override("h_separation", 8)
		g_many.add_theme_constant_override("v_separation", 8)
		sc_many.add_child(g_many)
		for tid_m in range(1, k + 1):
			var cm := _create_geo_faction_cell(tid_m, cfg, true)
			cm.custom_minimum_size = Vector2(0, 146)
			g_many.add_child(cm)

func _create_center_ring_crest(cfg: MatchModeConfig) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.045, 0.055, 0.080, 0.92), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.55), 8, 8, 1, 6, 3))
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)
	var seal := UISumieWidgets.HankoSeal.new()
	seal.custom_minimum_size = Vector2(36, 36)
	seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	seal.set_seal("阵", GameUI.VERMILION, 18, false)
	vb.add_child(seal)
	vb.add_child(ui._make_label("%d方逐鹿" % cfg.faction_count, 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true))
	vb.add_child(ui._make_label("%d / %d 人" % [cfg.slots.size(), cfg.get_effective_max_actors()], 11, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_CENTER))
	return p

func _create_geo_faction_cell(tid: int, cfg: MatchModeConfig, compact: bool) -> PanelContainer:
	var fcol: Color = FactionPalette.get_team_color(tid)
	var slots_in_t: Array[MatchModeConfig.ActorSlot] = cfg.get_slots_in_team(tid)
	var is_player_team: bool = (cfg.get_player_team_id() == tid)

	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(
		Color(fcol.r * 0.12 + 0.032, fcol.g * 0.12 + 0.038, fcol.b * 0.14 + 0.052, 0.92),
		Color(fcol.r, fcol.g, fcol.b, 0.72 if is_player_team else 0.45),
		8, 7, 2 if is_player_team else 1, 4, 2
	))
	ui._roster_group_nodes[tid] = cell

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	cell.add_child(vb)

	# Faction Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	vb.add_child(hdr)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(4, 18)
	dot.color = fcol.lightened(0.20)
	hdr.add_child(dot)
	var h_lbl := ui._make_label("%s · %d人" % [FactionPalette.get_team_short_with_num(tid), slots_in_t.size()], 13 if not compact else 12, fcol.lightened(0.28), HORIZONTAL_ALIGNMENT_LEFT, true)
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr.add_child(h_lbl)

	var tid_cap: int = tid
	if not is_player_team:
		var join_btn := ui._make_button("加入", GameUI.CYAN, 44, 22, 10)
		join_btn.tooltip_text = "将主角加入此阵营"
		join_btn.pressed.connect(func() -> void:
			var c_j := ui.get_active_match_config()
			c_j.set_slot_team_by_uid(1, tid_cap)
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
		)
		hdr.add_child(join_btn)

	var add_btn := ui._make_button("+ 电脑", fcol, 52, 22, 10)
	add_btn.disabled = not cfg.can_add_slot()
	add_btn.pressed.connect(func() -> void: _add_ai_to_team(tid_cap))
	hdr.add_child(add_btn)

	# Scrollable Character Cards List inside this Faction Cell
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 5 if not compact else 4)
	sc.add_child(list_vb)

	if slots_in_t.is_empty():
		var el := ui._make_label("暂无成员 · 点击「+ 电脑」添加", 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_CENTER)
		el.custom_minimum_size = Vector2(0, 36)
		el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		list_vb.add_child(el)
	else:
		for sl_m: MatchModeConfig.ActorSlot in slots_in_t:
			list_vb.add_child(_create_geo_char_card(sl_m, fcol, cfg, compact))

	return cell

func _create_geo_char_card(slot: MatchModeConfig.ActorSlot, fcol: Color, cfg: MatchModeConfig, compact: bool) -> PanelContainer:
	var is_sel: bool = (slot.slot_uid == ui._selected_slot_uid)
	var is_mystery: bool = (slot.is_ai and slot.is_random_ai)
	var uid_cap: int = slot.slot_uid

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(
		Color(fcol.r * 0.26 + 0.05, fcol.g * 0.26 + 0.05, fcol.b * 0.30 + 0.06, 0.96) if is_sel else Color(0.055, 0.066, 0.090, 0.88),
		UISumieArt.GOLD_BRIGHT if is_sel else Color(fcol.r, fcol.g, fcol.b, 0.38),
		7, 5 if not compact else 4, 2 if is_sel else 1, 3, 2
	))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	card.add_child(hb)

	# Portrait
	var port := UISumieWidgets.CharacterPortraitIcon.new()
	var psz: int = 30 if compact else 36
	port.custom_minimum_size = Vector2(psz, psz)
	port.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	port.set_character(slot.skin_id, is_mystery, is_sel)
	hb.add_child(port)

	# Clickable Info Area
	var info_btn := Button.new()
	info_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_btn.custom_minimum_size = Vector2(80, psz)
	info_btn.flat = true
	info_btn.pressed.connect(func() -> void:
		ui.ui_click_sfx.emit()
		ui.select_prep_slot_by_uid(uid_cap, true)
	)
	hb.add_child(info_btn)

	var tvb := VBoxContainer.new()
	tvb.set_anchors_preset(Control.PRESET_FULL_RECT)
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	tvb.add_theme_constant_override("separation", 1)
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_btn.add_child(tvb)

	var sdef := NinjaSkinDefinition.load_skin(slot.skin_id)
	var short_nm: String = sdef.display_name.split("·")[0] if sdef != null else slot.get_resolved_name()
	var title_s: String = ""
	var sub_s: String = ""
	if not slot.is_ai:
		title_s = "★ 我 · %s" % short_nm
		var b_tag: String = "默认" if slot.use_default_build else "已改点"
		sub_s = "%s · %s" % [CombatTypes.weapon_display_name(slot.weapon_id), b_tag]
	elif is_mystery:
		title_s = "? 随机忍众 [%s]" % _diff_short_label(slot.ai_difficulty)
		sub_s = "开战随机揭晓"
	else:
		title_s = "%s [%s]" % [short_nm, _diff_short_label(slot.ai_difficulty)]
		var b_tag2: String = "默认" if slot.use_default_build else "已改点"
		sub_s = "%s · %s" % [CombatTypes.weapon_display_name(slot.weapon_id), b_tag2]

	var tl := ui._make_label(title_s, 13 if not compact else 12, Color.WHITE if is_sel else (UISumieArt.CYAN_BRIGHT if not slot.is_ai else (UISumieArt.GOLD_BRIGHT if is_mystery else GameUI.PAPER_WHITE)), HORIZONTAL_ALIGNMENT_LEFT, true)
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(tl)

	var slbl := ui._make_label(sub_s, 10, UISumieArt.GOLD_BRIGHT if is_sel else GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
	slbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	slbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(slbl)

	if slot.is_ai:
		var del_btn := ui._make_button("×", GameUI.VERMILION, 24, 24, 12)
		del_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		del_btn.disabled = not cfg.can_remove_slot_by_uid(uid_cap)
		del_btn.pressed.connect(func() -> void:
			var c_rm := ui.get_active_match_config()
			if c_rm.remove_slot_by_uid(uid_cap):
				if ui._selected_slot_uid == uid_cap or c_rm.get_slot_by_uid(ui._selected_slot_uid) == null:
					ui._selected_slot_uid = 1
					ui._selected_slot_id = 1
				_refresh_mode_and_roster_ui()
				ui.prep_roster_changed.emit(ui.get_active_match_config())
		)
		hb.add_child(del_btn)

	return card

func _add_ai_to_team(tid: int) -> void:
	var cfg := ui.get_active_match_config()
	if cfg == null or not cfg.can_add_slot():
		return
	ui.ui_click_sfx.emit()
	ui._ai_random_counter += 29
	var added: MatchModeConfig.ActorSlot = cfg.add_ai_slot(tid, AppSettings.ai_difficulty_id, ui.selected_budget, ui.build_config, ui._ai_random_counter)
	if added != null:
		added.set_random_ai()
		ui._target_actor_count = maxi(ui._target_actor_count, cfg.slots.size())
		ui.select_prep_slot_by_uid(added.slot_uid, true)
		ui.prep_roster_changed.emit(ui.get_active_match_config())

func _refresh_right_studio_panel() -> void:
	var cfg := ui.get_active_match_config()
	var sl := ui._get_selected_slot()
	if cfg == null or sl == null or ui._studio_name_lbl == null:
		return
	var fcol: Color = FactionPalette.get_team_color(0 if cfg.is_ffa else sl.team_id, sl.actor_id)
	var is_mystery: bool = (sl.is_ai and sl.is_random_ai)
	var sdef := NinjaSkinDefinition.load_skin(sl.skin_id)

	# 1. Update Independent 3D Character Spotlight Viewport
	if ui._studio_viewport != null:
		var use_tint: bool = cfg.should_apply_faction_visuals()
		ui._studio_viewport.display_slot(
			sl.skin_id, sl.weapon_id, 0 if cfg.is_ffa else sl.team_id,
			cfg.tint_mode, use_tint, not sl.is_ai, cfg.get_player_team_id(),
			is_mystery, fcol
		)
	if ui._studio_overlay_lbl != null:
		ui._studio_overlay_lbl.text = "? 神秘随机忍众" if is_mystery else "3D 特写 · 拖动旋转"

	# 2. Update Identity Header & AI Bar
	if not sl.is_ai:
		ui._studio_name_lbl.text = "★ 我 · %s" % (sdef.display_name if sdef != null else "无名·残月")
		ui._studio_role_lbl.text = "%s · 本地玩家" % ("自由混战" if cfg.is_ffa else FactionPalette.get_team_display_with_num(sl.team_id))
		ui._studio_btn_change_char.text = "更换角色"
	elif is_mystery:
		ui._studio_name_lbl.text = "? 随机忍众"
		ui._studio_role_lbl.text = "%s · %s AI · 开战揭晓" % [("混战#%d" % sl.actor_id) if cfg.is_ffa else FactionPalette.get_team_display_with_num(sl.team_id), _diff_short_label(sl.ai_difficulty)]
		ui._studio_btn_change_char.text = "选固定角色"
	else:
		var pr := AiCharacterPreset.load_preset(sl.ai_preset_id if sl.ai_preset_id != &"" else sl.skin_id)
		ui._studio_name_lbl.text = "%s · %s" % [pr.display_name, pr.archetype_tag]
		ui._studio_role_lbl.text = "%s · %s AI" % [("混战#%d" % sl.actor_id) if cfg.is_ffa else FactionPalette.get_team_display_with_num(sl.team_id), _diff_short_label(sl.ai_difficulty)]
		ui._studio_btn_change_char.text = "更换角色"
	ui._studio_role_lbl.add_theme_color_override("font_color", fcol.lightened(0.24))

	if ui._studio_ai_bar != null:
		ui._studio_ai_bar.visible = sl.is_ai
	if sl.is_ai:
		for did: StringName in ui._studio_ai_diff_btns.keys():
			ui._apply_toggle_style(ui._studio_ai_diff_btns[did], did == sl.ai_difficulty, GameUI.VERMILION, 5, 2)
		if ui._studio_ai_random_btn != null:
			ui._studio_ai_random_btn.text = "🎲 当前随机" if is_mystery else "🎲 设为随机"
			ui._apply_toggle_style(ui._studio_ai_random_btn, is_mystery, GameUI.GOLD, 6, 2)

	# 3. Mystery vs Full Weapon/Attribute Loadout
	if ui._studio_mystery_box != null:
		ui._studio_mystery_box.visible = is_mystery
	if ui._studio_loadout_box != null:
		ui._studio_loadout_box.visible = not is_mystery
	if is_mystery:
		return

	var loadout_ids: Array[StringName] = sl.get_weapon_loadout()
	var gear_ids: Array[StringName] = sl.get_gear_loadout()
	var used_free: int = sl.get_used_free_slots()
	var rem_free: int = sl.get_remaining_free_slots()
	var wdef := WeaponDefinition.create_default(loadout_ids[0])
	if ui._studio_weapon_icon != null:
		ui._studio_weapon_icon.set_weapon(loadout_ids[0], wdef.accent_color, true)
	if ui._studio_weapon_name_lbl != null:
		ui._studio_weapon_name_lbl.text = "忍装行囊（主刃/主镖固有 · 自由 3 槽）"
	if ui._studio_weapon_tag_lbl != null:
		ui._studio_weapon_tag_lbl.text = "已占 %d / %d 槽" % [used_free, LoadoutGear.MAX_FREE_SLOTS]
		ui._studio_weapon_tag_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT if used_free >= LoadoutGear.MAX_FREE_SLOTS else UISumieArt.CYAN_BRIGHT)

	# Refresh 3-Slot Archetype Preset highlights
	for p_meta: Dictionary in LoadoutGear.get_archetype_presets():
		var pid: StringName = p_meta["id"]
		if ui._studio_loadout_preset_btns.has(pid):
			var p_btn: Button = ui._studio_loadout_preset_btns[pid]
			var want_extra: int = int(p_meta["extra_weapons"])
			var want_gear: Array = p_meta["gear"] as Array
			var gear_match: bool = (gear_ids.size() == want_gear.size())
			if gear_match:
				for wg in want_gear:
					if not (StringName(wg) in gear_ids):
						gear_match = false
						break
			var is_match: bool = gear_match and (maxi(0, loadout_ids.size() - 1) == want_extra)
			ui._apply_toggle_style(p_btn, is_match, GameUI.GOLD if is_match else GameUI.MIST_GRAY, 4, 2)

	# Refresh 3 Tactical Gear Toggle Buttons
	for gid: StringName in LoadoutGear.ALL_GEAR_IDS:
		if not ui._studio_gear_btns.has(gid):
			continue
		var g_btn: Button = ui._studio_gear_btns[gid]
		var gm: Dictionary = LoadoutGear.get_gear_meta(gid)
		var equipped_g: bool = (gid in gear_ids)
		var accent_g: Color = gm["accent"]
		if equipped_g:
			g_btn.text = "✓ %s · %s" % [String(gm["name"]), String(gm["short"])]
			g_btn.disabled = false
			ui._apply_toggle_style(g_btn, true, accent_g, 5, 3)
		elif rem_free > 0:
			g_btn.text = "+ %s（1槽）" % String(gm["name"])
			g_btn.disabled = false
			ui._apply_toggle_style(g_btn, false, accent_g, 5, 3)
		else:
			g_btn.text = "🔒 %s（槽满）" % String(gm["name"])
			g_btn.disabled = true
			ui._apply_toggle_style(g_btn, false, GameUI.MIST_GRAY, 5, 3)

	var k_bar_idx: int = sl.get_katana_bar_index()
	var total_equipped_bar: int = 1 + loadout_ids.size()
	for i_sl in range(ui._studio_weapon_slot_btns.size()):
		var sd: Dictionary = ui._studio_weapon_slot_btns[i_sl]
		var s_btn: Button = sd["btn"]
		var ic: UISumieWidgets.WeaponGlyphIcon = sd["icon"]
		var nm_l: Label = sd["name_lbl"]
		var am_l: Label = sd["ammo_lbl"]
		var k_lbl: Label = sd["key_lbl"]
		var key_cap_s: String = ui.get_action_hint_name("weapon_slot_%d" % i_sl)
		if k_lbl != null:
			k_lbl.text = key_cap_s
		if i_sl == k_bar_idx:
			# Inherent Melee Katana slot (draggable anywhere across equipped 1..5 slots!)
			s_btn.disabled = false
			ui._apply_toggle_style(s_btn, true, UISumieArt.GOLD_BRIGHT, 4, 3)
			ic.visible = false
			nm_l.text = "⚔ 忍刀"
			nm_l.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
			am_l.text = "近战 · 拖动"
			am_l.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
			s_btn.tooltip_text = "[%s] 忍刀（近战固有 · 不占行囊槽）— 左右拖动可调整武器排序" % key_cap_s
		elif i_sl < total_equipped_bar:
			var r_idx: int = i_sl if i_sl < k_bar_idx else (i_sl - 1)
			var wid_i: StringName = loadout_ids[r_idx]
			var wd_i := WeaponDefinition.create_default(wid_i)
			s_btn.disabled = false
			ui._apply_toggle_style(s_btn, r_idx == 0, wd_i.accent_color if not sl.is_ai else GameUI.GOLD, 4, 3)
			ic.visible = true
			ic.set_weapon(wid_i, wd_i.accent_color, true)
			nm_l.text = CombatTypes.weapon_display_name(wid_i)
			nm_l.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
			am_l.text = ("%d发 · 固有" % wd_i.max_ammo) if r_idx == 0 else ("%d发 · 1槽" % wd_i.max_ammo)
			am_l.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT if r_idx == 0 else GameUI.MIST_GRAY)
			s_btn.tooltip_text = ("[%s] 主镖：%s（%d发 · 不占槽）— 点选更换 · 左右拖动排序" % [key_cap_s, CombatTypes.weapon_display_name(wid_i), wd_i.max_ammo]) if r_idx == 0 else ("[%s] 副镖 %d：%s（%d发 · 占 1 槽）— 点选更换/卸下 · 左右拖动排序" % [key_cap_s, r_idx, CombatTypes.weapon_display_name(wid_i), wd_i.max_ammo])
		elif rem_free > 0:
			var add_r_idx: int = i_sl - 1
			s_btn.disabled = false
			ui._apply_toggle_style(s_btn, false, GameUI.MIST_GRAY, 4, 3)
			ic.visible = false
			nm_l.text = "+ 副镖"
			nm_l.add_theme_color_override("font_color", GameUI.MIST_GRAY)
			am_l.text = "占 1 槽"
			am_l.add_theme_color_override("font_color", Color(0.55, 0.72, 0.78, 0.85))
			s_btn.tooltip_text = "点击消耗 1 个行囊槽，添加第 %d 把副镖" % add_r_idx
		else:
			s_btn.disabled = false
			ui._apply_toggle_style(s_btn, false, Color(0.32, 0.34, 0.38, 0.75), 4, 3)
			ic.visible = false
			nm_l.text = "🔒 槽满"
			nm_l.add_theme_color_override("font_color", Color(0.50, 0.54, 0.60, 0.72))
			am_l.text = "3/3 已占"
			am_l.add_theme_color_override("font_color", Color(0.45, 0.48, 0.54, 0.65))
			s_btn.tooltip_text = "行囊 3 槽已满 · 请先卸下 1 件忍装或副镖后再添加"

	if sl.build == null:
		sl.build = ActorBuild.create_empty(ui.selected_budget)
	if ui._studio_btn_default_build != null:
		ui._apply_toggle_style(ui._studio_btn_default_build, sl.use_default_build, GameUI.CYAN, 6, 2)
	if ui._studio_btn_custom_build != null:
		ui._apply_toggle_style(ui._studio_btn_custom_build, not sl.use_default_build, GameUI.GOLD, 6, 2)
	if ui._studio_build_pts_lbl != null:
		ui._studio_build_pts_lbl.text = "0点纯净" if ui.selected_budget <= 0 else ("剩 %d/%d" % [sl.build.get_remaining(), ui.selected_budget])

	for sid_b: StringName in ui._studio_stat_rows.keys():
		var rd: Dictionary = ui._studio_stat_rows[sid_b]
		var lv: int = sl.build.get_level(sid_b)
		var max_l: int = ui.build_config.get_max_level(sid_b)
		(rd["meter"] as UISumieWidgets.StatPipMeter).set_values(lv, max_l, GameUI.CYAN if not sl.is_ai else GameUI.GOLD)
		(rd["val"] as Label).text = "%d/%d" % [lv, max_l]
		(rd["minus"] as Button).disabled = (lv <= 0 or ui.selected_budget <= 0)
		(rd["plus"] as Button).disabled = (lv >= max_l or sl.build.get_remaining() <= 0 or ui.selected_budget <= 0)

func _make_step_bottom_bar(parent: Control) -> PanelContainer:
	var bot := PanelContainer.new()
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_top = -68
	bot.offset_bottom = 0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.040, 0.050, 0.072, 0.96)
	sb.border_color = Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.44)
	sb.border_width_top = 1
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	bot.add_theme_stylebox_override("panel", sb)
	parent.add_child(bot)
	return bot

func _rebuild_map_formations_bar() -> void:
	if ui._top_formations_row == null:
		return
	for ch in ui._top_formations_row.get_children():
		ch.queue_free()
	ui._mode_preset_btns.clear()
	var mdef := MapDefinition.load_map(ui.selected_map_id)
	var forms: Array[Dictionary] = mdef.get_recommended_formations()
	for fm: Dictionary in forms:
		var fid: StringName = fm.get("id", &"custom")
		var lbl_p: String = String(fm.get("label", "阵型"))
		var is_ffa_f: bool = bool(fm.get("is_ffa", false))
		var bw_p: int = clampi(lbl_p.length() * 13 + 14, 46, 86)
		var m_btn := ui._make_button(lbl_p, GameUI.GOLD if is_ffa_f else GameUI.CYAN, bw_p, 26, 11)
		m_btn.tooltip_text = "%s（%s）" % [lbl_p, String(fm.get("desc", "一键应用该图推荐阵型"))]
		var fm_copy: Dictionary = fm.duplicate(true)
		m_btn.pressed.connect(func() -> void: ui.apply_recommended_formation(fm_copy))
		ui._top_formations_row.add_child(m_btn)
		ui._mode_preset_btns[fid] = m_btn

func refresh_available_maps() -> void:
	if ui._step_map_list_box == null:
		return
	for ch in ui._step_map_list_box.get_children():
		ch.queue_free()
	ui.map_btns.clear()
	for cid: StringName in ui._step_map_cat_btns.keys():
		ui._apply_toggle_style(ui._step_map_cat_btns[cid], cid == ui._step_map_cat_filter, GameUI.GOLD, 6, 3)

	var avail: Array[StringName] = MapDefinition.get_available_map_ids()
	for mid: StringName in avail:
		var md := MapDefinition.load_map(mid)
		if ui._step_map_cat_filter != &"all" and md.map_category != ui._step_map_cat_filter:
			continue
		var mcol := UISumieArt.get_map_theme_color(mid)
		var mb := Button.new()
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(260, 58)
		mb.tooltip_text = "%s — %s（上限 %d 人 · %d 阵营）" % [md.subtitle, md.tactical_tag, md.max_actors, md.max_factions]
		var mid_cap: StringName = mid
		mb.pressed.connect(func() -> void:
			ui.ui_click_sfx.emit()
			ui.request_select_map(mid_cap)
		)
		ui._attach_hover_feedback(mb)

		var mvb := VBoxContainer.new()
		mvb.set_anchors_preset(Control.PRESET_FULL_RECT)
		mvb.offset_left = 10
		mvb.offset_right = -10
		mvb.offset_top = 6
		mvb.offset_bottom = -6
		mvb.alignment = BoxContainer.ALIGNMENT_CENTER
		mvb.add_theme_constant_override("separation", 3)
		mvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mb.add_child(mvb)

		var mtop := HBoxContainer.new()
		mtop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mvb.add_child(mtop)
		var mt := ui._make_label(md.display_name, 15, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
		mt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mtop.add_child(mt)
		var mcap := ui._make_label("%d人·%d阵" % [md.max_actors, md.max_factions], 11, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true)
		mcap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mtop.add_child(mcap)

		var badge_txt: String = UISumieArt.get_map_short_badge(mid)
		if badge_txt == "暗黑水墨" and not md.subtitle.is_empty():
			badge_txt = md.subtitle
		var mtag := ui._make_label(badge_txt, 11, mcol.lightened(0.14), HORIZONTAL_ALIGNMENT_LEFT)
		mtag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mtag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mvb.add_child(mtag)

		ui._step_map_list_box.add_child(mb)
		ui.map_btns[mid] = {"btn": mb, "title": mt, "tag": mtag, "cap": mcap}
	_refresh_map_buttons()
	_refresh_step_map_info()

func _refresh_step_map_info() -> void:
	var md := MapDefinition.load_map(ui.selected_map_id)
	if md == null:
		return
	var hs: Vector2 = md.get_effective_half_size()
	var dim_str: String = "Ø%dm 圆形" % int(round(md.circle_radius * 2.0)) if md.arena_shape == &"circle" else "%d×%dm" % [int(round(hs.x * 2.0)), int(round(hs.y * 2.0))]
	if ui._step_map_preview_tex != null:
		ui._step_map_preview_tex.texture = md.load_preview_texture()
	if ui._step_map_info_title != null:
		ui._step_map_info_title.text = md.display_name
	if ui._step_map_info_sub != null:
		ui._step_map_info_sub.text = "%s · %s" % [MapDefinition.get_map_category_label(md.map_category), md.subtitle]
	if ui._step_map_info_cap != null:
		ui._step_map_info_cap.text = "尺寸 %s · 上限 %d 人 · 最多 %d 阵营" % [dim_str, md.max_actors, md.max_factions]
	if ui._step_map_info_tag != null:
		ui._step_map_info_tag.text = md.tactical_tag
	if ui._step_map_info_forms != null:
		for ch in ui._step_map_info_forms.get_children():
			ch.queue_free()
		for fm: Dictionary in md.get_recommended_formations():
			var chip := PanelContainer.new()
			var c_col: Color = GameUI.GOLD if bool(fm.get("is_ffa", false)) else GameUI.CYAN
			chip.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(c_col.r * 0.18, c_col.g * 0.18, c_col.b * 0.22, 0.85), Color(c_col.r, c_col.g, c_col.b, 0.55), 8, 3, 1, 2, 2))
			chip.add_child(ui._make_label(String(fm.get("label", "")), 11, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_CENTER, true))
			ui._step_map_info_forms.add_child(chip)
	if ui._step_map_info_file != null:
		var fpath: String = "res://data/maps/%s.tres" % String(md.map_id)
		ui._step_map_info_file.text = "地图文件：%s" % (fpath if ResourceLoader.exists(fpath) else "运行期动态地图")
	if ui._step_map_bottom_lbl != null:
		ui._step_map_bottom_lbl.text = "已选境域：%s（%s · 上限 %d 人 / %d 阵营）" % [md.display_name, dim_str, md.max_actors, md.max_factions]

func _refresh_step_hero_ui() -> void:
	_refresh_right_studio_panel()

func _rebuild_step_hero_roster_preview() -> void:
	pass

func _build_hub_roster_card(parent: Control) -> Control:
	var card_d := ui._create_sumie_card(GameUI.CYAN, 14, 12, 0.88)
	var card: Control = card_d["frame"]
	card.anchor_left = 0.0
	card.anchor_right = 0.0
	card.anchor_top = 0.0
	card.anchor_bottom = 1.0
	card.offset_left = 20
	card.offset_right = 376
	card.offset_top = 72
	card.offset_bottom = -112
	(card_d["orn"] as UISumieWidgets.SumieCornerOrnament).corner_len = 15.0
	parent.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	(card_d["content"] as MarginContainer).add_child(vb)

	# 1. Header: Title + Live Capacity Pill (e.g. "4 / 6 人")
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(4, 24)
	bar.color = UISumieArt.CYAN_BRIGHT
	hdr.add_child(bar)
	var ttl := ui._make_label("战局编队", 20, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ttl)
	ui._roster_cap_lbl = ui._make_label("2 / 6 人", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	ui._roster_cap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hdr.add_child(ui._roster_cap_lbl)

	# 2. Control Block: Regime Toggle (Team / FFA) + Custom Target Count Fill + Faction Count + Independent Rebalance
	var ctrl_panel := PanelContainer.new()
	ctrl_panel.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.050, 0.068, 0.096, 0.84), Color(GameUI.CYAN.r, GameUI.CYAN.g, GameUI.CYAN.b, 0.36), 9, 7, 1, 3, 2))
	vb.add_child(ctrl_panel)
	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 5)
	ctrl_panel.add_child(cvb)

	var regime_row := HBoxContainer.new()
	regime_row.add_theme_constant_override("separation", 6)
	cvb.add_child(regime_row)
	ui._btn_regime_team = ui._make_button("阵营对抗", GameUI.CYAN, 84, 26, 12)
	ui._btn_regime_team.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._btn_regime_team.pressed.connect(func() -> void:
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		if not mdef.allow_team_mode:
			ui.show_lobby_toast("当前地图仅开放自由混战", GameUI.VERMILION)
			return
		var cfg := ui.get_active_match_config()
		if cfg.is_ffa:
			cfg.set_ffa_mode(false, mdef)
			ui._faction_picker_slot_id = -1
			ui._faction_picker_slot_uid = -1
			ui._batch_bar_faction_id = -1
			ui._reset_default_faction_folds()
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	regime_row.add_child(ui._btn_regime_team)

	ui._btn_regime_ffa = ui._make_button("自由混战", GameUI.GOLD, 84, 26, 12)
	ui._btn_regime_ffa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._btn_regime_ffa.pressed.connect(func() -> void:
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		if not mdef.allow_ffa_mode:
			ui.show_lobby_toast("当前地图仅开放阵营对抗", GameUI.VERMILION)
			return
		var cfg := ui.get_active_match_config()
		if not cfg.is_ffa:
			cfg.set_ffa_mode(true, mdef)
			ui._faction_picker_slot_id = -1
			ui._faction_picker_slot_uid = -1
			ui._batch_bar_faction_id = -1
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	regime_row.add_child(ui._btn_regime_ffa)

	# Custom Scale & One-Click Fill Section (preserves existing teams & loadouts; Rebalance stays independent!)
	ui._custom_scale_box = VBoxContainer.new()
	ui._custom_scale_box.add_theme_constant_override("separation", 5)
	cvb.add_child(ui._custom_scale_box)

	var target_row := HBoxContainer.new()
	target_row.add_theme_constant_override("separation", 4)
	ui._custom_scale_box.add_child(target_row)
	target_row.add_child(ui._make_label("目标人数", 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._btn_target_minus = ui._make_button("−", GameUI.MIST_GRAY, 26, 24, 12)
	ui._btn_target_minus.pressed.connect(func() -> void:
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		ui._target_actor_count = clampi(ui._target_actor_count - 1, 2, maxi(2, mdef.max_actors))
		_refresh_mode_and_roster_ui()
	)
	target_row.add_child(ui._btn_target_minus)
	ui._target_count_lbl = ui._make_label("2人", 12, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._target_count_lbl.custom_minimum_size = Vector2(38, 0)
	target_row.add_child(ui._target_count_lbl)
	ui._btn_target_plus = ui._make_button("+", GameUI.CYAN, 26, 24, 12)
	ui._btn_target_plus.pressed.connect(func() -> void:
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		ui._target_actor_count = clampi(ui._target_actor_count + 1, 2, maxi(2, mdef.max_actors))
		_refresh_mode_and_roster_ui()
	)
	target_row.add_child(ui._btn_target_plus)

	ui._btn_fill_target = ui._make_button("一键补齐", GameUI.GOLD, 92, 24, 11)
	ui._btn_fill_target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._btn_fill_target.tooltip_text = "补齐空席至目标人数（严格保留已有队伍归属与配装，不会自动均分）"
	ui._btn_fill_target.pressed.connect(func() -> void:
		fill_roster_to_target(ui._target_actor_count)
	)
	target_row.add_child(ui._btn_fill_target)

	# Faction Count Stepper Row (Team Mode, NO 8-faction truncation!)
	ui._faction_count_row = HBoxContainer.new()
	ui._faction_count_row.add_theme_constant_override("separation", 4)
	ui._custom_scale_box.add_child(ui._faction_count_row)
	ui._faction_count_row.add_child(ui._make_label("阵营数量", 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._btn_fcount_minus = ui._make_button("−", GameUI.MIST_GRAY, 26, 24, 12)
	ui._btn_fcount_minus.pressed.connect(func() -> void:
		var cfg := ui.get_active_match_config()
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		if cfg.faction_count > 2:
			cfg.set_faction_count(cfg.faction_count - 1, mdef)
			ui._faction_picker_slot_id = -1
			ui._faction_picker_slot_uid = -1
			ui._batch_bar_faction_id = -1
			ui._focused_stage_faction_id = clampi(ui._focused_stage_faction_id, 1, cfg.faction_count)
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	ui._faction_count_row.add_child(ui._btn_fcount_minus)
	ui._faction_count_lbl = ui._make_label("2阵营", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._faction_count_lbl.custom_minimum_size = Vector2(46, 0)
	ui._faction_count_row.add_child(ui._faction_count_lbl)
	ui._btn_fcount_plus = ui._make_button("+", GameUI.GOLD, 26, 24, 12)
	ui._btn_fcount_plus.pressed.connect(func() -> void:
		var cfg := ui.get_active_match_config()
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		if cfg.faction_count < cfg.get_effective_max_factions():
			cfg.set_faction_count(cfg.faction_count + 1, mdef)
			ui._expanded_factions[cfg.faction_count] = true
			ui._faction_picker_slot_id = -1
			ui._faction_picker_slot_uid = -1
			ui._batch_bar_faction_id = -1
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	ui._faction_count_row.add_child(ui._btn_fcount_plus)

	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._faction_count_row.add_child(fsp)

	ui._btn_rebalance = ui._make_button("⚖ 均分", GameUI.CYAN, 60, 24, 11)
	ui._btn_rebalance.tooltip_text = "独立操作：将当前全部参战者按已选阵营数重新均匀分配"
	ui._btn_rebalance.pressed.connect(func() -> void:
		var cfg := ui.get_active_match_config()
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		cfg.rebalance_teams(mdef)
		ui._faction_picker_slot_id = -1
		ui._faction_picker_slot_uid = -1
		ui._batch_bar_faction_id = -1
		_refresh_mode_and_roster_ui()
		ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	ui._faction_count_row.add_child(ui._btn_rebalance)

	ui._btn_toggle_all_folds = ui._make_button("全展", GameUI.MIST_GRAY, 42, 24, 10)
	ui._btn_toggle_all_folds.tooltip_text = "一键展开或折叠所有阵营分组"
	ui._btn_toggle_all_folds.pressed.connect(func() -> void:
		var cfg := ui.get_active_match_config()
		if cfg == null or cfg.is_ffa:
			return
		var any_collapsed: bool = false
		for tid_f in range(1, cfg.faction_count + 1):
			if not bool(ui._expanded_factions.get(tid_f, true)):
				any_collapsed = true
				break
		for tid_f2 in range(1, cfg.faction_count + 1):
			ui._expanded_factions[tid_f2] = any_collapsed or (tid_f2 == cfg.get_player_team_id())
		_refresh_mode_and_roster_ui()
	)
	ui._faction_count_row.add_child(ui._btn_toggle_all_folds)

	# Wrapping & Scrollable Faction Quick-Jump Index (handles 2..16+ factions cleanly at 720p!)
	ui._faction_index_scroll = ScrollContainer.new()
	ui._faction_index_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui._faction_index_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	ui._faction_index_scroll.custom_minimum_size = Vector2(0, 26)
	cvb.add_child(ui._faction_index_scroll)

	ui._faction_balance_row = HFlowContainer.new()
	ui._faction_balance_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._faction_balance_row.add_theme_constant_override("h_separation", 4)
	ui._faction_balance_row.add_theme_constant_override("v_separation", 4)
	ui._faction_index_scroll.add_child(ui._faction_balance_row)

	# Smart Balanced Add Combatant CTA
	ui._btn_smart_add = ui._make_button("+ 添加参战者（自动补位至 ②赤）", GameUI.CYAN, 280, 28, 12)
	ui._btn_smart_add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._btn_smart_add.clip_text = true
	ui._btn_smart_add.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ui._btn_smart_add.pressed.connect(func() -> void:
		var cfg := ui.get_active_match_config()
		var mdef := MapDefinition.load_map(ui.selected_map_id)
		ui._ai_random_counter += 23
		var added: MatchModeConfig.ActorSlot = cfg.add_ai_slot_balanced(AppSettings.ai_difficulty_id, ui.selected_budget, ui.build_config, ui._ai_random_counter, mdef)
		if added != null:
			added.set_random_ai()
			ui._target_actor_count = maxi(ui._target_actor_count, cfg.slots.size())
			ui._faction_picker_slot_id = -1
			ui._faction_picker_slot_uid = -1
			ui.select_prep_slot_by_uid(added.slot_uid, true)
			ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	cvb.add_child(ui._btn_smart_add)

	# Map Spawn / Capacity Validation Reason Banner (visible whenever current combination cannot launch on this map!)
	ui._roster_validation_banner = PanelContainer.new()
	ui._roster_validation_banner.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.16, 0.05, 0.055, 0.92), GameUI.VERMILION, 8, 5, 1, 3, 2))
	ui._roster_validation_banner.visible = false
	vb.add_child(ui._roster_validation_banner)
	ui._roster_validation_lbl = ui._make_label("", 11, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._roster_validation_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui._roster_validation_banner.add_child(ui._roster_validation_lbl)

	# 3. Auto-Grouped & Sorted Combatant Roster (ScrollContainer -> 0 overflow even at 720p!)
	ui._roster_scroll = ScrollContainer.new()
	ui._roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui._roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(ui._roster_scroll)

	ui._roster_groups_box = VBoxContainer.new()
	ui._roster_groups_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._roster_groups_box.add_theme_constant_override("separation", 6)
	ui._roster_scroll.add_child(ui._roster_groups_box)

	# 4. Footer Batch Actions: Randomize All AI + Global AI Difficulty Switcher
	var foot_vb := VBoxContainer.new()
	foot_vb.add_theme_constant_override("separation", 5)
	vb.add_child(foot_vb)

	var btn_rand_all := ui._make_button("🎲 全部电脑设为随机忍众", GameUI.GOLD, 280, 28, 12)
	btn_rand_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rand_all.pressed.connect(func() -> void:
		var cfg := ui.get_active_match_config()
		if cfg != null:
			ui.ui_click_sfx.emit()
			cfg.set_all_ai_random()
			_refresh_mode_and_roster_ui()
			ui.prep_roster_changed.emit(ui.get_active_match_config())
			ui.show_lobby_toast("已将全部电脑席位设为随机忍众（选人页保持神秘）", GameUI.GOLD)
	)
	foot_vb.add_child(btn_rand_all)

	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 4)
	foot_vb.add_child(diff_row)
	diff_row.add_child(ui._make_label("全员AI", 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	for df: Dictionary in [
		{"id": &"genin", "txt": "下忍"},
		{"id": &"chunin", "txt": "中忍"},
		{"id": &"jonin", "txt": "上忍"},
	]:
		var did: StringName = df["id"]
		var dbtn := ui._make_button(String(df["txt"]), GameUI.VERMILION, 66, 26, 11)
		dbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dbtn.tooltip_text = "统一设置全部电脑忍者难度（也可在右侧为单个 AI 单独微调）"
		dbtn.pressed.connect(func() -> void:
			AppSettings.ai_difficulty_id = did
			AppSettings.save_settings()
			var cfg_d := ui.get_active_match_config()
			if cfg_d != null:
				for sl_d: MatchModeConfig.ActorSlot in cfg_d.slots:
					if sl_d.is_ai:
						sl_d.ai_difficulty = did
			ui._refresh_build_ui()
			_refresh_mode_and_roster_ui()
		)
		diff_row.add_child(dbtn)
		ui.ai_diff_btns[did] = dbtn

	return card

func _build_hub_inspector_card(parent: Control) -> Control:
	var card_d := ui._create_sumie_card(GameUI.GOLD, 14, 12, 0.88)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.offset_left = -376
	card.offset_right = -20
	card.offset_top = -282
	card.offset_bottom = 254
	(card_d["orn"] as UISumieWidgets.SumieCornerOrnament).corner_len = 15.0
	parent.add_child(card)

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 8)
	(card_d["content"] as MarginContainer).add_child(outer_vb)

	# 1. Selected Combatant Header (Dynamic faction color bar + Name + Faction Seal)
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	outer_vb.add_child(hdr)
	ui._insp_bar = ColorRect.new()
	ui._insp_bar.custom_minimum_size = Vector2(4, 28)
	ui._insp_bar.color = UISumieArt.CYAN_BRIGHT
	hdr.add_child(ui._insp_bar)

	var hdr_txt := VBoxContainer.new()
	hdr_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_txt.add_theme_constant_override("separation", 0)
	hdr.add_child(hdr_txt)
	ui._p_card_title_lbl = ui._make_label("★ 我 · 无名·残月", 19, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	ui._p_card_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr_txt.add_child(ui._p_card_title_lbl)
	ui._insp_role_lbl = ui._make_label("① 青月阵 · 本地玩家", 11, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	hdr_txt.add_child(ui._insp_role_lbl)

	ui._insp_faction_seal = UISumieWidgets.HankoSeal.new()
	ui._insp_faction_seal.custom_minimum_size = Vector2(30, 30)
	ui._insp_faction_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ui._insp_faction_seal.set_seal("①", GameUI.CYAN, 15, false)
	hdr.add_child(ui._insp_faction_seal)

	# Scrollable body ensures zero overflow at 720p even when AI extra block is visible!
	var insp_scroll := ScrollContainer.new()
	insp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer_vb.add_child(insp_scroll)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	insp_scroll.add_child(vb)

	# 2. 20-Character Selector Row (Portrait + Quick Step + Full 20-Character Gallery Drawer!)
	var skin_row := HBoxContainer.new()
	skin_row.add_theme_constant_override("separation", 5)
	vb.add_child(skin_row)
	ui._p_skin_portrait = UISumieWidgets.CharacterPortraitIcon.new()
	ui._p_skin_portrait.custom_minimum_size = Vector2(36, 36)
	ui._p_skin_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skin_row.add_child(ui._p_skin_portrait)
	var btn_p_prev := ui._make_button("◂", GameUI.CYAN, 28, 34, 14)
	btn_p_prev.pressed.connect(func() -> void: _step_selected_slot_skin(-1))
	skin_row.add_child(btn_p_prev)
	ui.btn_player_skin = ui._make_button("角色(20): 无名·残月", GameUI.CYAN, 140, 34, 12)
	ui.btn_player_skin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.btn_player_skin.clip_text = true
	ui.btn_player_skin.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ui.btn_player_skin.pressed.connect(func() -> void:
		var sl := ui._get_selected_slot()
		if sl != null and sl.is_ai:
			ui._a_preview_skin = sl.skin_id
			ui._refresh_skin_buttons()
			ui._set_active_drawer(&"ai_skin", true)
		else:
			ui._p_preview_skin = ui.selected_player_skin
			ui._refresh_skin_buttons()
			ui._set_active_drawer(&"player_skin", true)
	)
	skin_row.add_child(ui.btn_player_skin)
	var btn_p_next := ui._make_button("▸", GameUI.CYAN, 28, 34, 14)
	btn_p_next.pressed.connect(func() -> void: _step_selected_slot_skin(1))
	skin_row.add_child(btn_p_next)

	var div1 := UISumieWidgets.InkDivider.new()
	div1.accent_color = GameUI.GOLD
	vb.add_child(div1)

	# 3. Weapon Summary Block + 11-Weapon Gallery Drawer Trigger
	var w_panel := PanelContainer.new()
	w_panel.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.055, 0.080, 0.110, 0.82), Color(GameUI.CYAN.r, GameUI.CYAN.g, GameUI.CYAN.b, 0.42), 12, 10, 1, 3, 2))
	vb.add_child(w_panel)

	var wvb := VBoxContainer.new()
	wvb.add_theme_constant_override("separation", 8)
	w_panel.add_child(wvb)

	var w_top := HBoxContainer.new()
	w_top.add_theme_constant_override("separation", 10)
	wvb.add_child(w_top)
	ui._p_card_w_icon = UISumieWidgets.WeaponGlyphIcon.new()
	ui._p_card_w_icon.custom_minimum_size = Vector2(46, 46)
	ui._p_card_w_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	w_top.add_child(ui._p_card_w_icon)

	var w_txt := VBoxContainer.new()
	w_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_txt.alignment = BoxContainer.ALIGNMENT_CENTER
	w_txt.add_theme_constant_override("separation", 2)
	w_top.add_child(w_txt)
	ui._p_card_w_name = ui._make_label("直线镖", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	w_txt.add_child(ui._p_card_w_name)
	ui._p_card_w_tag = ui._make_label("直飞 · 疾风贯针", 12, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	w_txt.add_child(ui._p_card_w_tag)
	ui._p_card_w_ammo = ui._make_label("备弹 ×6 发 · 蓄力 0.45s", 11, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	w_txt.add_child(ui._p_card_w_ammo)

	ui._insp_btn_open_w = ui._make_button("更换忍具（%d式） ▸" % WeaponDefinition.ALL_RANGED_IDS.size(), GameUI.CYAN, 240, 34, 14)
	ui._insp_btn_open_w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._insp_btn_open_w.pressed.connect(func() -> void:
		var sl := ui._get_selected_slot()
		if sl != null and sl.is_ai:
			ui._a_preview_weapon = sl.weapon_id
			ui._set_ai_drawer_tab(0)
			ui._refresh_weapon_buttons()
			ui._refresh_build_ui()
			ui._set_active_drawer(&"ai_custom", true)
		else:
			ui._p_preview_weapon = ui.selected_player_weapon
			ui._refresh_weapon_buttons()
			ui._set_active_drawer(&"player_weapon", true)
	)
	wvb.add_child(ui._insp_btn_open_w)

	# 4. Build Summary Block + 5 Quick Presets + 8-Stat Drawer Trigger
	var b_panel := PanelContainer.new()
	b_panel.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.060, 0.072, 0.098, 0.80), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.36), 12, 10, 1, 3, 2))
	vb.add_child(b_panel)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 7)
	b_panel.add_child(bvb)

	ui._p_card_b_head = ui._make_label("忍道配点（已配 10/10）", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	bvb.add_child(ui._p_card_b_head)

	ui._p_card_b_sum = ui._make_label("移速+5 瞬身+3 气海+2", 12, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	ui._p_card_b_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bvb.add_child(ui._p_card_b_sum)

	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 4)
	bvb.add_child(q_row)
	for pr: Dictionary in ui.build_config.get_preset_list():
		var pid: StringName = pr["id"]
		var qbtn := ui._make_button(String(pr["name"]), GameUI.CYAN, 44, 26, 11)
		qbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qbtn.pressed.connect(func() -> void:
			var sl := ui._get_selected_slot()
			var nb: ActorBuild = ActorBuild.create_preset(pid, ui.selected_budget, ui.build_config)
			if sl == null or not sl.is_ai:
				ui.player_build = nb
				ui._persist_builds()
			else:
				sl.build = nb
				if sl.actor_id == 2:
					ui.ai_build_mode = BuildConfig.AI_MODE_MANUAL
					ui.ai_manual_build = nb.duplicate_build()
					ui._persist_builds()
			ui._refresh_weapon_buttons()
			ui._refresh_build_ui()
			_refresh_mode_and_roster_ui()
		)
		q_row.add_child(qbtn)

	ui._insp_btn_open_b = ui._make_button("精调忍道配点 ▸", GameUI.GOLD, 240, 32, 13)
	ui._insp_btn_open_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._insp_btn_open_b.pressed.connect(func() -> void:
		var sl := ui._get_selected_slot()
		if sl != null and sl.is_ai:
			ui._set_ai_drawer_tab(1)
			ui._refresh_build_ui()
			ui._set_active_drawer(&"ai_custom", true)
		else:
			ui._refresh_build_ui()
			ui._set_active_drawer(&"player_build", true)
	)
	bvb.add_child(ui._insp_btn_open_b)

	# 5. Per-Slot AI Exclusive Controls (Per-Actor Difficulty + Quick Build Helpers)
	ui._insp_ai_extra_box = PanelContainer.new()
	ui._insp_ai_extra_box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.095, 0.052, 0.068, 0.82), Color(GameUI.VERMILION.r, GameUI.VERMILION.g, GameUI.VERMILION.b, 0.42), 10, 8, 1, 3, 2))
	ui._insp_ai_extra_box.visible = false
	vb.add_child(ui._insp_ai_extra_box)

	var aevb := VBoxContainer.new()
	aevb.add_theme_constant_override("separation", 6)
	ui._insp_ai_extra_box.add_child(aevb)

	var ad_row := HBoxContainer.new()
	ad_row.add_theme_constant_override("separation", 4)
	aevb.add_child(ad_row)
	ad_row.add_child(ui._make_label("单人AI", 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	for df_s: Dictionary in [
		{"id": &"genin", "txt": "下忍"},
		{"id": &"chunin", "txt": "中忍"},
		{"id": &"jonin", "txt": "上忍"},
	]:
		var did_s: StringName = df_s["id"]
		var dbtn_s := ui._make_button(String(df_s["txt"]), GameUI.VERMILION, 62, 26, 11)
		dbtn_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dbtn_s.tooltip_text = "仅修改当前选中电脑忍者的战术难度（支持强弱混编！）"
		dbtn_s.pressed.connect(func() -> void:
			var sl := ui._get_selected_slot()
			var cfg_s := ui.get_active_match_config()
			if sl != null and sl.is_ai:
				sl.ai_difficulty = did_s
				if cfg_s != null and cfg_s.is_standard_1v1() and sl.actor_id == 2:
					AppSettings.ai_difficulty_id = did_s
					AppSettings.save_settings()
				ui._refresh_build_ui()
				_refresh_mode_and_roster_ui()
		)
		ad_row.add_child(dbtn_s)
		ui._insp_ai_diff_btns[did_s] = dbtn_s

	var aq_row := HBoxContainer.new()
	aq_row.add_theme_constant_override("separation", 5)
	aevb.add_child(aq_row)
	var btn_ai_syn := ui._make_button("忍具适配", GameUI.GOLD, 74, 26, 11)
	btn_ai_syn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ai_syn.pressed.connect(func() -> void:
		var sl := ui._get_selected_slot()
		if sl != null and sl.is_ai:
			sl.build = ActorBuild.create_for_ai_weapon(sl.weapon_id, ui.selected_budget, ui.build_config) if ui.selected_budget > 0 else ActorBuild.create_empty(0)
			_refresh_mode_and_roster_ui()
			ui._refresh_build_ui()
	)
	aq_row.add_child(btn_ai_syn)

	var btn_ai_mir := ui._make_button("同主角配点", GameUI.CYAN, 78, 26, 11)
	btn_ai_mir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ai_mir.pressed.connect(func() -> void:
		var sl := ui._get_selected_slot()
		if sl != null and sl.is_ai:
			sl.build = ui.player_build.duplicate_build()
			sl.build.set_budget_and_clamp(ui.selected_budget, ui.build_config)
			_refresh_mode_and_roster_ui()
			ui._refresh_build_ui()
	)
	aq_row.add_child(btn_ai_mir)

	var btn_ai_rnd := ui._make_button("随机此人", GameUI.VERMILION, 70, 26, 11)
	btn_ai_rnd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_ai_rnd.pressed.connect(func() -> void: _randomize_single_selected_ai())
	aq_row.add_child(btn_ai_rnd)

	return card

func _step_selected_slot_skin(dir: int) -> void:
	var sl := ui._get_selected_slot()
	if sl == null:
		return
	var next_sid: StringName = ui._step_unlocked_skin(sl.skin_id, dir, sl.is_ai)
	if not sl.is_ai:
		ui.selected_player_skin = next_sid
		ui._p_preview_skin = next_sid
		sl.skin_id = next_sid
		ui._persist_builds()
		ui.skin_changed.emit(1, next_sid)
	else:
		sl.skin_id = next_sid
		ui._a_preview_skin = next_sid
		if sl.actor_id == 2:
			ui.selected_ai_skin = next_sid
			ui._persist_builds()
		ui.skin_changed.emit(sl.actor_id, next_sid)
	ui._refresh_skin_buttons()
	_refresh_mode_and_roster_ui()
	ui.prep_roster_changed.emit(ui.get_active_match_config())

func _randomize_single_selected_ai() -> void:
	var sl := ui._get_selected_slot()
	if sl == null or not sl.is_ai:
		return
	var cfg := ui.get_active_match_config()
	ui._ai_random_counter += 37
	var rng := RandomNumberGenerator.new()
	rng.seed = ui._ai_random_counter
	var used: Array[StringName] = []
	for o: MatchModeConfig.ActorSlot in cfg.slots:
		if o.actor_id != sl.actor_id:
			used.append(o.skin_id)
	var sk_pool: Array[StringName] = []
	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		if AppSettings.is_skin_unlocked(sid, true) and not (sid in used):
			sk_pool.append(sid)
	if sk_pool.is_empty():
		sk_pool = NinjaSkinDefinition.ALL_SKIN_IDS.duplicate()
	sl.skin_id = sk_pool[rng.randi() % sk_pool.size()]
	var w_pool: Array[StringName] = []
	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		if AppSettings.is_weapon_unlocked(wid, true):
			w_pool.append(wid)
	if w_pool.is_empty():
		w_pool = [&"straight"]
	sl.weapon_id = w_pool[rng.randi() % w_pool.size()]
	sl.build = ActorBuild.create_for_ai_weapon(sl.weapon_id, ui.selected_budget, ui.build_config) if ui.selected_budget > 0 else ActorBuild.create_empty(0)
	if sl.actor_id == 2:
		ui.selected_ai_skin = sl.skin_id
		ui.selected_ai_weapon = sl.weapon_id
		ui._persist_builds()
	ui._a_preview_skin = sl.skin_id
	ui._a_preview_weapon = sl.weapon_id
	ui.skin_changed.emit(sl.actor_id, sl.skin_id)
	ui.weapon_preview_changed.emit(sl.actor_id, sl.weapon_id)
	ui._refresh_skin_buttons()
	ui._refresh_weapon_buttons()
	ui._refresh_build_ui()
	_refresh_mode_and_roster_ui()
	ui.prep_roster_changed.emit(ui.get_active_match_config())

func _randomize_all_multi_ai() -> void:
	var cfg: MatchModeConfig = ui.get_active_match_config()
	ui._ai_random_counter += 53
	var rng := RandomNumberGenerator.new()
	rng.seed = ui._ai_random_counter
	var used: Array[StringName] = [ui.selected_player_skin]
	var w_pool: Array[StringName] = []
	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		if AppSettings.is_weapon_unlocked(wid, true):
			w_pool.append(wid)
	if w_pool.is_empty():
		w_pool = [&"straight"]
	for s: MatchModeConfig.ActorSlot in cfg.slots:
		if not s.is_ai:
			continue
		var sk_pool: Array[StringName] = []
		for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
			if AppSettings.is_skin_unlocked(sid, true) and not (sid in used):
				sk_pool.append(sid)
		if sk_pool.is_empty():
			sk_pool = NinjaSkinDefinition.ALL_SKIN_IDS.duplicate()
		s.skin_id = sk_pool[rng.randi() % sk_pool.size()]
		used.append(s.skin_id)
		s.weapon_id = w_pool[rng.randi() % w_pool.size()]
		s.build = ActorBuild.create_for_ai_weapon(s.weapon_id, ui.selected_budget, ui.build_config) if ui.selected_budget > 0 else ActorBuild.create_empty(0)
		if s.actor_id == 2:
			ui.selected_ai_skin = s.skin_id
			ui.selected_ai_weapon = s.weapon_id
	ui._persist_builds()
	ui._refresh_skin_buttons()
	ui._refresh_weapon_buttons()
	ui._refresh_build_ui()
	_refresh_mode_and_roster_ui()
	ui.prep_roster_changed.emit(ui.get_active_match_config())

func _diff_short_label(diff_id: StringName) -> String:
	match diff_id:
		&"genin": return "下忍"
		&"jonin": return "上忍"
		_: return "中忍"

func fill_roster_to_target(target_count: int) -> Array[MatchModeConfig.ActorSlot]:
	var cfg: MatchModeConfig = ui.get_active_match_config()
	var mdef := MapDefinition.load_map(ui.selected_map_id)
	if cfg == null:
		return []
	var clamped_t: int = clampi(target_count, 2, mdef.max_actors)
	ui._target_actor_count = clamped_t
	ui._ai_random_counter += 31
	var added: Array[MatchModeConfig.ActorSlot] = cfg.fill_to_target_count(clamped_t, AppSettings.ai_difficulty_id, ui.selected_budget, ui.build_config, mdef, ui._ai_random_counter)
	if not added.is_empty():
		for sl_add: MatchModeConfig.ActorSlot in added:
			sl_add.set_random_ai()
		ui._faction_picker_slot_id = -1
		ui._faction_picker_slot_uid = -1
		ui._reset_default_faction_folds()
		_refresh_mode_and_roster_ui()
		ui.prep_roster_changed.emit(ui.get_active_match_config())
		ui.show_lobby_toast("已保留原有队伍与配装，补齐 %d 名随机电脑忍者至 %d 人" % [added.size(), cfg.slots.size()], GameUI.CYAN)
	return added

func _refresh_mode_and_roster_ui() -> void:
	var cfg: MatchModeConfig = ui.get_active_match_config()
	if cfg == null:
		return
	var mdef := MapDefinition.load_map(ui.selected_map_id)
	var is_1v1: bool = cfg.is_standard_1v1()
	var max_a: int = cfg.get_effective_max_actors()
	var max_f: int = cfg.get_effective_max_factions()
	ui._target_actor_count = clampi(ui._target_actor_count, 2, max_a)

	# 1. Top Bar Per-Map Recommended Formation Highlights & Full Map Spawn Validation
	var forms: Array[Dictionary] = mdef.get_recommended_formations()
	for fm: Dictionary in forms:
		var fid: StringName = fm.get("id", &"custom")
		if not ui._mode_preset_btns.has(fid):
			continue
		var mb: Button = ui._mode_preset_btns[fid]
		var is_f_ffa: bool = bool(fm.get("is_ffa", false))
		var active_p: bool = false
		if is_f_ffa:
			active_p = (cfg.is_ffa and cfg.slots.size() == int(fm.get("total_actors", 4)))
		else:
			var t_sizes: Array = fm.get("team_sizes", [])
			if not cfg.is_ffa and not t_sizes.is_empty() and cfg.faction_count == t_sizes.size():
				var all_match: bool = true
				for ti in range(t_sizes.size()):
					if cfg.get_slots_in_team(ti + 1).size() != int(t_sizes[ti]):
						all_match = false
						break
				active_p = all_match
			elif fid == MatchModeConfig.MODE_DUEL_1V1:
				active_p = is_1v1
		ui._apply_toggle_style(mb, active_p, GameUI.GOLD if is_f_ffa else GameUI.CYAN, 6, 3)

	var vres: Dictionary = cfg.validate_ready_to_start(mdef)
	ui._last_validation_result = vres
	var ready_ok: bool = bool(vres.get("ok", true))
	var reason_str: String = String(vres.get("reason", ""))
	if ui._mode_summary_lbl != null:
		ui._mode_summary_lbl.text = "%s · %d/%d人" % [cfg.get_roster_summary_label(), cfg.slots.size(), max_a]
		ui._mode_summary_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT if ready_ok else UISumieArt.VERMILION_BRIGHT)
	if ui._roster_validation_banner != null and ui._roster_validation_lbl != null:
		ui._roster_validation_banner.visible = not ready_ok
		if not ready_ok:
			ui._roster_validation_lbl.text = "⚠ 无法开战：%s" % reason_str
	if ui._btn_launch_match != null:
		ui._btn_launch_match.disabled = not ready_ok
		ui._btn_launch_match.text = "拔刀 · 进入战场" if ready_ok else "当前组合受限"
		ui._btn_launch_match.tooltip_text = "" if ready_ok else reason_str
	if ui._step_team_next_btn != null and ui._step_team_next_btn != ui._btn_launch_match:
		ui._step_team_next_btn.disabled = not ready_ok
		ui._step_team_next_btn.text = "下一步：进入选人 →" if ready_ok else "当前组合受限"
		ui._step_team_next_btn.tooltip_text = "" if ready_ok else reason_str
	if ui._step_team_status_lbl != null:
		if ready_ok:
			ui._step_team_status_lbl.text = "✓ 阵容就绪 · %s · %d/%d人" % [cfg.get_roster_summary_label(), cfg.slots.size(), max_a]
			ui._step_team_status_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
		else:
			ui._step_team_status_lbl.text = "⚠ %s" % reason_str
			ui._step_team_status_lbl.add_theme_color_override("font_color", UISumieArt.VERMILION_BRIGHT)

	# Rules Popover toggles
	if ui._btn_toggle_tint != null:
		ui._btn_toggle_tint.text = "辨识: " + FactionPalette.get_tint_mode_label(AppSettings.faction_tint_mode)
		ui._apply_toggle_style(ui._btn_toggle_tint, true, GameUI.GOLD, 8, 4)
	if ui._btn_toggle_ff != null:
		ui._btn_toggle_ff.disabled = cfg.is_ffa
		ui._btn_toggle_ff.text = "混战模式无友军" if cfg.is_ffa else ("友伤 · 开" if AppSettings.friendly_fire_enabled else "友伤 · 关")
		ui._apply_toggle_style(ui._btn_toggle_ff, (not cfg.is_ffa) and AppSettings.friendly_fire_enabled, GameUI.VERMILION if AppSettings.friendly_fire_enabled else GameUI.CYAN, 8, 4)
	if ui._btn_toggle_fog != null:
		ui._btn_toggle_fog.text = "迷雾: " + AppSettings.get_fog_mode_label(AppSettings.fog_of_war_mode)
		var fog_col: Color = GameUI.GOLD if AppSettings.fog_of_war_mode == &"blind_back" else (GameUI.VERMILION if AppSettings.fog_of_war_mode == &"deep_hunt" else (GameUI.CYAN if AppSettings.fog_of_war_enabled else GameUI.MIST_GRAY))
		ui._apply_toggle_style(ui._btn_toggle_fog, AppSettings.fog_of_war_enabled, fog_col, 8, 4)
	if ui._btn_toggle_minimap != null:
		ui._btn_toggle_minimap.text = "小地图 · 开" if AppSettings.minimap_enabled else "小地图 · 关"
		ui._apply_toggle_style(ui._btn_toggle_minimap, AppSettings.minimap_enabled, GameUI.GOLD if AppSettings.minimap_enabled else GameUI.MIST_GRAY, 8, 4)
	ui._refresh_rules_summary_button()

	# 2. Left Roster Board Header, Regime, Target Count Fill, Faction Count & Quick-Jump Index
	if ui._roster_cap_lbl != null:
		ui._roster_cap_lbl.text = "%d/%d人 · %d阵" % [cfg.slots.size(), max_a, max_f]
		ui._roster_cap_lbl.add_theme_color_override("font_color", Color(1.0, 0.65, 0.32, 1.0) if cfg.slots.size() >= max_a else UISumieArt.GOLD_BRIGHT)
	if ui._btn_regime_team != null:
		ui._btn_regime_team.disabled = not mdef.allow_team_mode
		ui._apply_toggle_style(ui._btn_regime_team, not cfg.is_ffa, GameUI.CYAN, 8, 3)
	if ui._btn_regime_ffa != null:
		ui._btn_regime_ffa.disabled = not mdef.allow_ffa_mode
		ui._apply_toggle_style(ui._btn_regime_ffa, cfg.is_ffa, GameUI.GOLD, 8, 3)
	if ui._target_count_lbl != null:
		ui._target_count_lbl.text = "%d人" % ui._target_actor_count
	if ui._btn_target_minus != null:
		ui._btn_target_minus.disabled = (ui._target_actor_count <= 2)
	if ui._btn_target_plus != null:
		ui._btn_target_plus.disabled = (ui._target_actor_count >= max_a)
	if ui._btn_fill_target != null:
		var need_fill: int = ui._target_actor_count - cfg.slots.size()
		if need_fill > 0:
			ui._btn_fill_target.disabled = false
			ui._btn_fill_target.text = "+ 补齐至%d人(+%d)" % [ui._target_actor_count, need_fill]
			ui._apply_toggle_style(ui._btn_fill_target, true, GameUI.GOLD, 6, 2)
		else:
			ui._btn_fill_target.disabled = true
			ui._btn_fill_target.text = "已达目标(%d人)" % cfg.slots.size()
			ui._apply_toggle_style(ui._btn_fill_target, false, GameUI.MIST_GRAY, 6, 2)

	if ui._faction_count_row != null:
		ui._faction_count_row.visible = not cfg.is_ffa
	if ui._faction_count_lbl != null:
		ui._faction_count_lbl.text = "%d阵营" % cfg.faction_count
	if ui._btn_fcount_minus != null:
		ui._btn_fcount_minus.disabled = (cfg.faction_count <= 2)
	if ui._btn_fcount_plus != null:
		ui._btn_fcount_plus.disabled = (cfg.faction_count >= max_f)
	if ui._btn_rebalance != null:
		ui._btn_rebalance.visible = not cfg.is_ffa
	if ui._btn_toggle_all_folds != null:
		ui._btn_toggle_all_folds.visible = not cfg.is_ffa
		var any_col: bool = false
		for tid_ck in range(1, cfg.faction_count + 1):
			if not bool(ui._expanded_factions.get(tid_ck, true)):
				any_col = true
				break
		ui._btn_toggle_all_folds.text = "全展" if any_col else "全折"

	if ui._faction_index_scroll != null and ui._faction_balance_row != null:
		for ch_b in ui._faction_balance_row.get_children():
			ch_b.queue_free()
		ui._faction_index_scroll.visible = not cfg.is_ffa
		if not cfg.is_ffa:
			ui._faction_index_scroll.custom_minimum_size = Vector2(0, 26 if cfg.faction_count <= 4 else 54)
			for tid_b in range(1, cfg.faction_count + 1):
				var tcol_b: Color = FactionPalette.get_team_color(tid_b)
				var cnt_b: int = cfg.get_slots_in_team(tid_b).size()
				var chip_b := ui._make_button("%s %d" % [FactionPalette.get_team_short_with_num(tid_b), cnt_b], tcol_b, 62, 22, 10)
				chip_b.tooltip_text = "快速定位至「%s」（%d人）并在舞台展开该阵营" % [FactionPalette.get_team_display_with_num(tid_b), cnt_b]
				var tid_cap: int = tid_b
				chip_b.pressed.connect(func() -> void:
					ui.focus_stage_faction(tid_cap, true)
				)
				ui._apply_toggle_style(chip_b, tid_b == ui._focused_stage_faction_id or cnt_b > 0, tcol_b, 5, 2)
				ui._faction_balance_row.add_child(chip_b)

	if ui._btn_smart_add != null:
		if not cfg.can_add_slot():
			ui._btn_smart_add.disabled = true
			ui._btn_smart_add.text = "已达当前地图人数上限（%d/%d）" % [cfg.slots.size(), max_a]
			ui._apply_toggle_style(ui._btn_smart_add, false, GameUI.MIST_GRAY, 8, 3)
		elif cfg.is_ffa:
			ui._btn_smart_add.disabled = false
			ui._btn_smart_add.text = "+ 添加混战忍者（席位 #%d）" % (cfg.slots.size() + 1)
			ui._apply_toggle_style(ui._btn_smart_add, true, GameUI.GOLD, 8, 3)
		else:
			var next_tid: int = cfg.pick_balanced_team_id(mdef)
			var next_col: Color = FactionPalette.get_team_color(next_tid)
			ui._btn_smart_add.disabled = false
			ui._btn_smart_add.text = "+ 添加1人 → 补位至 %s" % FactionPalette.get_team_short_with_num(next_tid)
			ui._apply_toggle_style(ui._btn_smart_add, true, next_col, 8, 3)

	# 3. Rebuild Collapsible Grouped & Sorted Roster List (Clearly distinguished by Color + Unique Number!)
	ui._roster_group_nodes.clear()
	if ui._roster_groups_box != null:
		for ch_g in ui._roster_groups_box.get_children():
			ch_g.queue_free()
		if cfg.is_ffa:
			var ffa_hdr := PanelContainer.new()
			ffa_hdr.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.11, 0.09, 0.045, 0.86), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.65), 8, 4, 1, 3, 2))
			var ffa_max_pts: int = mdef.get_effective_ffa_anchors().size()
			var fl := ui._make_label("✦ 自由混战 · 各自为战（%d 人 · 独立出生位 %d）" % [cfg.slots.size(), ffa_max_pts], 11, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
			ffa_hdr.add_child(fl)
			ui._roster_groups_box.add_child(ffa_hdr)
			for sl_f: MatchModeConfig.ActorSlot in cfg.get_sorted_slots_by_faction():
				var scol: Color = FactionPalette.get_team_color(0, sl_f.actor_id)
				ui._roster_groups_box.add_child(_create_roster_slot_item(sl_f, scol, cfg))
		else:
			var p_tid: int = cfg.get_player_team_id()
			var zone_cap_hint: int = mdef.get_min_zone_capacity(maxi(2, cfg.faction_count))
			for tid_g in range(1, cfg.faction_count + 1):
				var fcol_g: Color = FactionPalette.get_team_color(tid_g)
				var team_slots: Array[MatchModeConfig.ActorSlot] = cfg.get_slots_in_team(tid_g)
				team_slots.sort_custom(func(a: MatchModeConfig.ActorSlot, b: MatchModeConfig.ActorSlot) -> bool:
					if a.is_ai != b.is_ai:
						return not a.is_ai
					return a.actor_id < b.actor_id
				)
				var default_exp: bool = (cfg.slots.size() <= 6 and cfg.faction_count <= 4) or tid_g == p_tid or tid_g == ui._focused_stage_faction_id
				if not ui._expanded_factions.has(tid_g):
					ui._expanded_factions[tid_g] = default_exp
				var is_exp: bool = bool(ui._expanded_factions[tid_g])

				var grp_panel := PanelContainer.new()
				grp_panel.set_meta("faction_group_id", tid_g)
				var is_foc_g: bool = (tid_g == ui._focused_stage_faction_id)
				grp_panel.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(
					Color(fcol_g.r * 0.13, fcol_g.g * 0.13, fcol_g.b * 0.16, 0.86) if is_foc_g else Color(fcol_g.r * 0.10, fcol_g.g * 0.10, fcol_g.b * 0.12, 0.80),
					UISumieArt.GOLD_BRIGHT if is_foc_g else Color(fcol_g.r, fcol_g.g, fcol_g.b, 0.62 if not team_slots.is_empty() else 0.28),
					7, 5, 1, 4, 2
				))
				var gvb := VBoxContainer.new()
				gvb.add_theme_constant_override("separation", 4)
				grp_panel.add_child(gvb)

				# Collapsible Faction Group Header + Targeted Add + Batch Team Move Trigger
				var ghdr := HBoxContainer.new()
				ghdr.add_theme_constant_override("separation", 4)
				gvb.add_child(ghdr)

				var tid_g_cap: int = tid_g
				var fold_btn := ui._make_button("▾" if is_exp else "▸", fcol_g, 22, 20, 11)
				fold_btn.tooltip_text = "展开/折叠该阵营成员"
				fold_btn.pressed.connect(func() -> void:
					ui._expanded_factions[tid_g_cap] = not bool(ui._expanded_factions.get(tid_g_cap, true))
					if bool(ui._expanded_factions[tid_g_cap]):
						ui._focused_stage_faction_id = tid_g_cap
						ui.prep_stage_faction_focused.emit(tid_g_cap)
					_refresh_mode_and_roster_ui()
				)
				ghdr.add_child(fold_btn)

				var gbar := ColorRect.new()
				gbar.custom_minimum_size = Vector2(4, 18)
				gbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				gbar.color = fcol_g
				ghdr.add_child(gbar)

				var own_tag: String = "(我)" if tid_g == p_tid else ""
				var cnt_txt: String = ("%d/%d人" % [team_slots.size(), zone_cap_hint]) if (zone_cap_hint > 0 and not mdef.spawn_zones.is_empty()) else ("%d人" % team_slots.size())
				var gttl := ui._make_label(
					"%s%s · %s" % [FactionPalette.get_team_display_with_num(tid_g), own_tag, cnt_txt],
					11,
					fcol_g.lightened(0.24) if not team_slots.is_empty() else GameUI.MIST_GRAY,
					HORIZONTAL_ALIGNMENT_LEFT,
					true
				)
				gttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				gttl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				ghdr.add_child(gttl)

				var g_batch := ui._make_button("批", GameUI.GOLD, 26, 20, 10)
				g_batch.disabled = team_slots.is_empty()
				g_batch.tooltip_text = "批量换队或统一调整本队 AI 难度"
				ui._apply_toggle_style(g_batch, ui._batch_bar_faction_id == tid_g_cap, GameUI.GOLD, 3, 1)
				g_batch.pressed.connect(func() -> void:
					ui._batch_bar_faction_id = -1 if ui._batch_bar_faction_id == tid_g_cap else tid_g_cap
					ui._expanded_factions[tid_g_cap] = true
					_refresh_mode_and_roster_ui()
				)
				ghdr.add_child(g_batch)

				var g_add := ui._make_button("+", fcol_g, 24, 20, 12)
				g_add.disabled = not cfg.can_add_slot()
				g_add.tooltip_text = "向 %s 定向添加 1 名电脑忍者" % FactionPalette.get_team_display_with_num(tid_g)
				g_add.pressed.connect(func() -> void:
					var c_g := ui.get_active_match_config()
					ui._ai_random_counter += 29
					var ad_g: MatchModeConfig.ActorSlot = c_g.add_ai_slot(tid_g_cap, AppSettings.ai_difficulty_id, ui.selected_budget, ui.build_config, ui._ai_random_counter)
					if ad_g != null:
						ui._target_actor_count = maxi(ui._target_actor_count, c_g.slots.size())
						ui._expanded_factions[tid_g_cap] = true
						ui.select_prep_slot_by_uid(ad_g.slot_uid, true)
						ui.prep_roster_changed.emit(ui.get_active_match_config())
				)
				ghdr.add_child(g_add)

				# Optional Inline Batch Actions Bar (Batch Team Move + Team AI Difficulty)
				if ui._batch_bar_faction_id == tid_g_cap and not team_slots.is_empty():
					var b_box := PanelContainer.new()
					b_box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.035, 0.048, 0.072, 0.94), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.55), 6, 4, 1, 3, 2))
					var bvb := VBoxContainer.new()
					bvb.add_theme_constant_override("separation", 4)
					b_box.add_child(bvb)
					var bm_flow := HFlowContainer.new()
					bm_flow.add_theme_constant_override("h_separation", 3)
					bm_flow.add_theme_constant_override("v_separation", 3)
					bvb.add_child(bm_flow)
					bm_flow.add_child(ui._make_label("整队迁至:", 10, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
					for dst_t in range(1, cfg.faction_count + 1):
						if dst_t == tid_g_cap:
							continue
						var dst_col: Color = FactionPalette.get_team_color(dst_t)
						var dst_cap: int = dst_t
						var mv_btn := ui._make_button(FactionPalette.get_faction_badge_with_crest(dst_t), dst_col, 34, 20, 10)
						mv_btn.tooltip_text = "将 %s 全员批量移入 %s" % [FactionPalette.get_team_short_with_num(tid_g_cap), FactionPalette.get_team_display_with_num(dst_t)]
						mv_btn.pressed.connect(func() -> void:
							var c_bm := ui.get_active_match_config()
							c_bm.batch_move_team(tid_g_cap, dst_cap, true)
							ui._batch_bar_faction_id = -1
							ui._expanded_factions[dst_cap] = true
							ui._focused_stage_faction_id = dst_cap
							_refresh_mode_and_roster_ui()
							ui.prep_roster_changed.emit(ui.get_active_match_config())
						)
						bm_flow.add_child(mv_btn)
					var bd_row := HBoxContainer.new()
					bd_row.add_theme_constant_override("separation", 4)
					bvb.add_child(bd_row)
					bd_row.add_child(ui._make_label("本队AI:", 10, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
					for df_b: Dictionary in [{"id": &"genin", "txt": "下忍"}, {"id": &"chunin", "txt": "中忍"}, {"id": &"jonin", "txt": "上忍"}]:
						var did_b: StringName = df_b["id"]
						var d_btn := ui._make_button(String(df_b["txt"]), GameUI.VERMILION, 48, 20, 10)
						d_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
						d_btn.pressed.connect(func() -> void:
							var c_bd := ui.get_active_match_config()
							c_bd.batch_set_team_difficulty(tid_g_cap, did_b)
							_refresh_mode_and_roster_ui()
						)
						bd_row.add_child(d_btn)
					gvb.add_child(b_box)

				if is_exp:
					if team_slots.is_empty():
						var empty_l := ui._make_label("  空缺 · 点击「+」或上方补齐", 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
						gvb.add_child(empty_l)
					else:
						for sl_t: MatchModeConfig.ActorSlot in team_slots:
							gvb.add_child(_create_roster_slot_item(sl_t, fcol_g, cfg))

				ui._roster_groups_box.add_child(grp_panel)
				ui._roster_group_nodes[tid_g] = grp_panel

	# 4. Rebuild Geometric Faction Board & Sync Right 3D Character Studio Panel (skip when hidden on Step 1!)
	if ui.current_lobby_step != GameUI.LOBBY_STEP_MAP:
		_rebuild_geo_faction_board()
		_refresh_selected_inspector_card()
		_refresh_right_studio_panel()

func _create_roster_slot_item(slot: MatchModeConfig.ActorSlot, fcol: Color, cfg: MatchModeConfig) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 3)
	wrap.set_meta("slot_uid", slot.slot_uid)

	var is_sel: bool = (slot.slot_uid == ui._selected_slot_uid)
	var uid_cap: int = slot.slot_uid
	var aid_cap: int = slot.actor_id
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(
		Color(fcol.r * 0.24, fcol.g * 0.24, fcol.b * 0.28, 0.92) if is_sel else Color(0.055, 0.065, 0.088, 0.84),
		UISumieArt.GOLD_BRIGHT if is_sel else Color(fcol.r, fcol.g, fcol.b, 0.45),
		6, 4, 2 if is_sel else 1, 3, 2
	))
	wrap.add_child(box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	box.add_child(row)

	var picker_open: bool = (ui._faction_picker_slot_uid == uid_cap) or (ui._faction_picker_slot_uid < 0 and ui._faction_picker_slot_id == aid_cap)

	# 1) Direct Faction Numeral Selector Button (or Seat Badge in FFA)
	if cfg.is_ffa:
		var seat_l := ui._make_label("#%d" % slot.actor_id, 12, fcol.lightened(0.24), HORIZONTAL_ALIGNMENT_CENTER, true)
		seat_l.custom_minimum_size = Vector2(28, 26)
		seat_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(seat_l)
	else:
		var f_btn := ui._make_button("%s▾" % FactionPalette.get_faction_badge_with_crest(slot.team_id), fcol, 42, 28, 11)
		f_btn.tooltip_text = "点击切换该角色所属阵营（当前：%s）" % FactionPalette.get_team_display_with_num(slot.team_id)
		ui._apply_toggle_style(f_btn, picker_open, fcol, 4, 2)
		f_btn.pressed.connect(func() -> void:
			ui._selected_slot_uid = uid_cap
			ui._selected_slot_id = aid_cap
			if picker_open:
				ui._faction_picker_slot_uid = -1
				ui._faction_picker_slot_id = -1
			else:
				ui._faction_picker_slot_uid = uid_cap
				ui._faction_picker_slot_id = aid_cap
			_refresh_mode_and_roster_ui()
			ui.prep_slot_selected.emit(ui._selected_slot_id)
			ui.prep_slot_uid_selected.emit(ui._selected_slot_uid)
		)
		row.add_child(f_btn)

	# 2) Portrait
	var port := UISumieWidgets.CharacterPortraitIcon.new()
	port.custom_minimum_size = Vector2(26, 26)
	port.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var is_mystery_ai: bool = slot.is_ai and slot.is_random_ai
	port.set_character(slot.skin_id, is_mystery_ai, is_sel)
	row.add_child(port)

	# 3) Main Clickable Select Button (bound to stable slot_uid!)
	var sdef := NinjaSkinDefinition.load_skin(slot.skin_id)
	var short_nm: String = sdef.display_name.split("·")[0] if sdef != null else slot.get_resolved_name()
	var w_nm: String = CombatTypes.weapon_display_name(slot.weapon_id)
	var label_txt: String = ""
	if not slot.is_ai:
		label_txt = "★ 我 · %s" % short_nm
	elif is_mystery_ai:
		label_txt = "🎲 随机忍众[%s]" % _diff_short_label(slot.ai_difficulty)
	else:
		label_txt = "%s[%s] · %s" % [short_nm, _diff_short_label(slot.ai_difficulty), w_nm]
	var sel_btn := Button.new()
	sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_btn.custom_minimum_size = Vector2(110, 28)
	sel_btn.flat = true
	sel_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	sel_btn.clip_text = true
	sel_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sel_btn.text = ("▶ " + label_txt) if is_sel else label_txt
	sel_btn.add_theme_font_size_override("font_size", 12)
	sel_btn.add_theme_color_override("font_color", Color.WHITE if is_sel else (UISumieArt.GOLD_BRIGHT if not slot.is_ai else GameUI.PAPER_WHITE))
	sel_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	sel_btn.tooltip_text = "点击选中并在右侧配装（稳定绑定此席位）"
	sel_btn.pressed.connect(func() -> void:
		ui.ui_click_sfx.emit()
		ui.select_prep_slot_by_uid(uid_cap, true)
	)
	row.add_child(sel_btn)

	# 4) Precise Remove Button (AI slots only; deleting earlier slots preserves _selected_slot_uid!)
	if slot.is_ai:
		var del_btn := ui._make_button("×", GameUI.VERMILION, 24, 24, 13)
		del_btn.disabled = not cfg.can_remove_slot_by_uid(uid_cap)
		del_btn.tooltip_text = "移除此席位" if not del_btn.disabled else "至少保留 2 名参战者"
		del_btn.pressed.connect(func() -> void:
			var c_rm := ui.get_active_match_config()
			if c_rm.remove_slot_by_uid(uid_cap):
				if ui._selected_slot_uid == uid_cap or c_rm.get_slot_by_uid(ui._selected_slot_uid) == null:
					ui._selected_slot_uid = 1
					ui._selected_slot_id = 1
				else:
					var keep_sl := c_rm.get_slot_by_uid(ui._selected_slot_uid)
					if keep_sl != null:
						ui._selected_slot_id = keep_sl.actor_id
				if ui._faction_picker_slot_uid == uid_cap:
					ui._faction_picker_slot_uid = -1
					ui._faction_picker_slot_id = -1
				_refresh_mode_and_roster_ui()
				ui.prep_roster_changed.emit(ui.get_active_match_config())
				ui.prep_slot_selected.emit(ui._selected_slot_id)
				ui.prep_slot_uid_selected.emit(ui._selected_slot_uid)
		)
		row.add_child(del_btn)

	# Inline Direct Faction Picker Strip (wrapping HFlowContainer supports 2..16+ factions cleanly!)
	if not cfg.is_ffa and picker_open:
		var pick_panel := PanelContainer.new()
		pick_panel.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.035, 0.045, 0.068, 0.94), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.55), 6, 4, 1, 3, 2))
		var pro := HFlowContainer.new()
		pro.add_theme_constant_override("h_separation", 4)
		pro.add_theme_constant_override("v_separation", 4)
		pick_panel.add_child(pro)
		pro.add_child(ui._make_label("换阵:", 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
		for tid_p in range(1, cfg.faction_count + 1):
			var pcol_p: Color = FactionPalette.get_team_color(tid_p)
			var pbtn := ui._make_button(FactionPalette.get_team_short_with_num(tid_p), pcol_p, 54, 22, 10)
			ui._apply_toggle_style(pbtn, slot.team_id == tid_p, pcol_p, 4, 2)
			var tid_p_cap: int = tid_p
			pbtn.pressed.connect(func() -> void:
				var c_sw := ui.get_active_match_config()
				c_sw.set_slot_team_by_uid(uid_cap, tid_p_cap)
				ui._faction_picker_slot_uid = -1
				ui._faction_picker_slot_id = -1
				ui._selected_slot_uid = uid_cap
				ui._expanded_factions[tid_p_cap] = true
				ui._focused_stage_faction_id = tid_p_cap
				_refresh_mode_and_roster_ui()
				ui.prep_roster_changed.emit(ui.get_active_match_config())
				ui.prep_slot_selected.emit(ui._selected_slot_id)
				ui.prep_slot_uid_selected.emit(ui._selected_slot_uid)
			)
			pro.add_child(pbtn)
		wrap.add_child(pick_panel)

	return wrap

func _refresh_selected_inspector_card() -> void:
	var cfg: MatchModeConfig = ui.get_active_match_config()
	var sl: MatchModeConfig.ActorSlot = ui._get_selected_slot()
	if cfg == null or sl == null:
		return
	var fcol: Color = FactionPalette.get_team_color(0 if cfg.is_ffa else sl.team_id, sl.actor_id)
	var sdef := NinjaSkinDefinition.load_skin(sl.skin_id)
	var wdef := WeaponDefinition.create_default(sl.weapon_id)
	var sb: ActorBuild = sl.build if sl.build != null else ActorBuild.create_empty(ui.selected_budget)
	var ammo_lv: int = sb.get_level(BuildConfig.STAT_AMMO)
	var w_max: int = wdef.max_ammo + ammo_lv * wdef.get_ammo_bonus_per_level()
	var unl_cnt: int = AppSettings.get_unlocked_skin_count()

	if ui._insp_bar != null:
		ui._insp_bar.color = fcol.lightened(0.15)
	if ui._p_card_title_lbl != null:
		if not sl.is_ai:
			ui._p_card_title_lbl.text = "★ 我 · %s" % sdef.display_name
		elif sl.is_random_ai:
			ui._p_card_title_lbl.text = "席位 #%d · 🎲 随机忍众" % sl.actor_id
		else:
			ui._p_card_title_lbl.text = "席位 #%d · %s" % [sl.actor_id, sdef.display_name]
	if ui._insp_role_lbl != null:
		var fac_txt: String = ("混战席位 #%d" % sl.actor_id) if cfg.is_ffa else FactionPalette.get_team_display_with_num(sl.team_id)
		var role_txt: String = "本地玩家（下一步选角）" if not sl.is_ai else ("%s AI · 20位预设全开放" % _diff_short_label(sl.ai_difficulty))
		ui._insp_role_lbl.text = "%s  ·  %s" % [fac_txt, role_txt]
		ui._insp_role_lbl.add_theme_color_override("font_color", fcol.lightened(0.22))
	if ui._insp_faction_seal != null:
		var seal_ch: String = ("#%d" % sl.actor_id) if cfg.is_ffa else FactionPalette.get_faction_badge_with_crest(sl.team_id)
		ui._insp_faction_seal.set_seal(seal_ch, fcol, 13 if seal_ch.length() >= 2 else 14, false)

	# Step 2 Right Card: Dedicated AI Fixed Preset Picker vs Player Hint
	if ui._step_team_player_hint_box != null:
		ui._step_team_player_hint_box.visible = not sl.is_ai
	if ui._step_team_ai_body != null:
		ui._step_team_ai_body.visible = sl.is_ai
	if sl.is_ai:
		if ui._step_team_ai_random_btn != null:
			ui._apply_toggle_style(ui._step_team_ai_random_btn, sl.is_random_ai, GameUI.GOLD, 8, 4)
		if ui._step_team_ai_summary_lbl != null:
			if sl.is_random_ai:
				ui._step_team_ai_summary_lbl.text = "当前：🎲 随机忍众（进入选人页保持神秘，开战从20位固定预设无重复抽取）"
			else:
				var pr_sel := AiCharacterPreset.load_preset(sl.ai_preset_id if sl.ai_preset_id != &"" else sl.skin_id)
				ui._step_team_ai_summary_lbl.text = "已选固定角色：%s（%s）· %s" % [pr_sel.display_name, pr_sel.archetype_tag, CombatTypes.weapon_display_name(pr_sel.weapon_id)]

	_refresh_right_studio_panel()

	if ui._p_skin_portrait != null:
		ui._p_skin_portrait.set_character(sl.skin_id, false, true)
	if ui.btn_player_skin != null:
		ui.btn_player_skin.text = "角色(%d/20): %s" % [unl_cnt, sdef.display_name]
		ui.btn_player_skin.tooltip_text = "%s · %s（点击打开20人角色图鉴）" % [sdef.title_tag, sdef.subtitle]

	if ui._p_card_w_icon != null:
		ui._p_card_w_icon.set_weapon(wdef.weapon_id, wdef.accent_color, true)
	if ui._p_card_w_name != null:
		ui._p_card_w_name.text = wdef.display_name
	if ui._p_card_w_tag != null:
		ui._p_card_w_tag.text = UISumieArt.get_weapon_short_tag(wdef.weapon_id)
	if ui._p_card_w_ammo != null:
		ui._p_card_w_ammo.text = "备弹 ×%d 发 · 蓄力 %.2fs" % [w_max, wdef.charge_time_sec]

	if ui._p_card_b_head != null:
		ui._p_card_b_head.text = "忍道配点（纯净模式）" if ui.selected_budget == 0 else "忍道配点（已配 %d/%d）" % [sb.get_total_spent(), ui.selected_budget]
	if ui._p_card_b_sum != null:
		ui._p_card_b_sum.text = sb.format_compact_summary(ui.build_config)

	if ui._insp_ai_extra_box != null:
		ui._insp_ai_extra_box.visible = sl.is_ai
	if sl.is_ai:
		for did_i: StringName in ui._insp_ai_diff_btns.keys():
			ui._apply_toggle_style(ui._insp_ai_diff_btns[did_i] as Button, did_i == sl.ai_difficulty, GameUI.VERMILION, 6, 3)

	# Sync AI Drawer titles to show exactly which AI combatant is being customized
	if ui._ai_drawer_title_lbl != null:
		var ai_sl := ui._get_active_ai_edit_slot()
		if ai_sl != null:
			var a_fac: String = ("混战#%d" % ai_sl.actor_id) if cfg.is_ffa else FactionPalette.get_team_short_with_num(ai_sl.team_id)
			ui._ai_drawer_title_lbl.text = "%s · %s · 配装" % [a_fac, ai_sl.get_resolved_name()]
	if ui._ai_skin_drawer_title_lbl != null:
		var ai_sl2 := ui._get_active_ai_edit_slot()
		if ai_sl2 != null:
			var a_fac2: String = ("混战#%d" % ai_sl2.actor_id) if cfg.is_ffa else FactionPalette.get_team_short_with_num(ai_sl2.team_id)
			ui._ai_skin_drawer_title_lbl.text = "%s · 选择登场角色（20人）" % a_fac2

func update_prep_stage_badges(entries: Array[Dictionary]) -> void:
	if ui._prep_stage_badges_layer == null:
		return
	var show_any: bool = (
		ui.weapon_select_panel != null
		and ui.weapon_select_panel.visible
		and ui._active_drawer == &""
		and (ui._map_switch_preview_panel == null or not ui._map_switch_preview_panel.visible)
		and not entries.is_empty()
	)
	ui._prep_stage_badges_layer.visible = show_any
	if not show_any:
		for b_hide: Button in ui._prep_stage_badges.values():
			if is_instance_valid(b_hide):
				b_hide.visible = false
		return
	var stage_rect: Rect2 = ui.get_central_stage_rect()
	var seen_keys: Dictionary = {}
	var placed_rects: Array[Rect2] = []

	for e: Dictionary in entries:
		var kind: StringName = e.get("kind", &"member")
		var b_key: String = String(e.get("key", ""))
		if b_key.is_empty():
			b_key = ("F_%d" % int(e.get("team_id", 1))) if kind == &"faction_summary" else ("U_%d" % int(e.get("slot_uid", e.get("actor_id", 1))))
		seen_keys[b_key] = true
		var badge: Button = ui._prep_stage_badges.get(b_key, null)
		if badge == null or not is_instance_valid(badge):
			badge = Button.new()
			badge.focus_mode = Control.FOCUS_NONE
			badge.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var kind_c: StringName = kind
			var tid_c: int = int(e.get("team_id", 1))
			var uid_c: int = int(e.get("slot_uid", e.get("actor_id", 1)))
			badge.pressed.connect(func() -> void:
				ui.ui_click_sfx.emit()
				if kind_c == &"faction_summary":
					ui.focus_stage_faction(tid_c, true)
				else:
					ui.select_prep_slot_by_uid(uid_c, true)
			)
			ui._prep_stage_badges_layer.add_child(badge)
			ui._prep_stage_badges[b_key] = badge

		var fcol: Color = e.get("color", GameUI.CYAN)
		var is_sel: bool = bool(e.get("is_selected", false))
		var is_p: bool = bool(e.get("is_player", false))
		var compact_b: bool = bool(e.get("compact", false)) and not is_sel and not is_p
		if kind == &"faction_summary":
			var is_foc: bool = bool(e.get("is_focused", false))
			badge.text = String(e.get("label", "%s · %d人" % [String(e.get("num_badge", "①")), int(e.get("count", 0))]))
			badge.add_theme_font_size_override("font_size", 12 if is_foc else 11)
			badge.add_theme_color_override("font_color", Color.WHITE if is_foc else fcol.lightened(0.28))
			badge.add_theme_color_override("font_hover_color", Color.WHITE)
			var bc_f: Color = UISumieArt.GOLD_BRIGHT if is_foc else Color(fcol.r, fcol.g, fcol.b, 0.85)
			var bg_f: Color = Color(fcol.r * 0.30, fcol.g * 0.30, fcol.b * 0.34, 0.94) if is_foc else Color(0.04, 0.052, 0.075, 0.88)
			var sb_fn := UISumieArt.make_flat_box(bg_f, bc_f, 9, 3, 2 if is_foc else 1, 4, 2)
			var sb_fh := UISumieArt.make_flat_box(Color(fcol.r * 0.38, fcol.g * 0.38, fcol.b * 0.42, 0.98), UISumieArt.GOLD_BRIGHT, 9, 3, 2, 4, 2)
			badge.add_theme_stylebox_override("normal", sb_fn)
			badge.add_theme_stylebox_override("hover", sb_fh)
			badge.add_theme_stylebox_override("pressed", sb_fh)
			badge.add_theme_stylebox_override("focus", sb_fh)
			badge.z_index = 4 if is_foc else 2
		else:
			var num_s: String = String(e.get("num_badge", "①"))
			var nm_s: String = String(e.get("name", ""))
			var wp_s: String = String(e.get("weapon", ""))
			if compact_b:
				badge.text = num_s
			elif is_p:
				badge.text = "%s ★我·%s" % [num_s, nm_s]
			else:
				badge.text = "%s %s · %s" % [num_s, nm_s, wp_s] if is_sel else "%s %s" % [num_s, nm_s]
			badge.add_theme_font_size_override("font_size", 12 if is_sel else 11)
			badge.add_theme_color_override("font_color", Color.WHITE if is_sel else fcol.lightened(0.28))
			badge.add_theme_color_override("font_hover_color", Color.WHITE)
			var border_c: Color = UISumieArt.GOLD_BRIGHT if is_sel else Color(fcol.r, fcol.g, fcol.b, 0.78)
			var bg_c: Color = Color(fcol.r * 0.28, fcol.g * 0.28, fcol.b * 0.30, 0.92) if is_sel else Color(0.04, 0.052, 0.075, 0.80)
			var sb_n := UISumieArt.make_flat_box(bg_c, border_c, 8 if not compact_b else 6, 2, 2 if is_sel else 1, 4, 2)
			var sb_h := UISumieArt.make_flat_box(Color(fcol.r * 0.34, fcol.g * 0.34, fcol.b * 0.38, 0.96), UISumieArt.GOLD_BRIGHT, 8 if not compact_b else 6, 2, 2, 4, 2)
			badge.add_theme_stylebox_override("normal", sb_n)
			badge.add_theme_stylebox_override("hover", sb_h)
			badge.add_theme_stylebox_override("pressed", sb_h)
			badge.add_theme_stylebox_override("focus", sb_h)
			badge.z_index = 6 if is_sel else (5 if is_p else 1)

		badge.reset_size()
		var sp: Vector2 = e.get("screen_pos", Vector2.ZERO)
		var sz: Vector2 = badge.get_combined_minimum_size()
		var px: float = clampf(sp.x - sz.x * 0.5, stage_rect.position.x, maxf(stage_rect.position.x, stage_rect.end.x - sz.x))
		var py: float = clampf(sp.y - sz.y - 6.0, stage_rect.position.y, maxf(stage_rect.position.y, stage_rect.end.y - sz.y))
		var cand_rect := Rect2(Vector2(px, py), sz)
		# Lightweight deterministic vertical nudge to avoid unreadable stacked overlap
		for _nudge_i in range(6):
			var hit_ov: bool = false
			for pr: Rect2 in placed_rects:
				if cand_rect.intersects(pr.grow(2.0)):
					hit_ov = true
					var next_y: float = pr.end.y + 3.0
					if next_y + sz.y <= stage_rect.end.y:
						cand_rect.position.y = next_y
					elif pr.position.y - sz.y - 3.0 >= stage_rect.position.y:
						cand_rect.position.y = pr.position.y - sz.y - 3.0
					else:
						hit_ov = false
					break
			if not hit_ov:
				break
		placed_rects.append(cand_rect)
		badge.position = cand_rect.position
		badge.visible = true

	for old_k in ui._prep_stage_badges.keys():
		if not seen_keys.has(old_k):
			var b_old: Button = ui._prep_stage_badges[old_k]
			if is_instance_valid(b_old):
				b_old.visible = false

func _refresh_map_buttons() -> void:
	var mdef := MapDefinition.load_map(ui.selected_map_id)
	if ui._hub_map_title != null:
		ui._hub_map_title.text = mdef.display_name
	if ui._hub_map_desc != null:
		ui._hub_map_desc.text = "%s  —  %s" % [mdef.subtitle, mdef.tactical_tag]
	for mid: StringName in ui.map_btns.keys():
		var entry: Dictionary = ui.map_btns[mid]
		var mb: Button = entry["btn"]
		var mt: Label = entry["title"]
		var is_sel: bool = (mid == ui.selected_map_id)
		var mcol: Color = UISumieArt.get_map_theme_color(mid)
		ui._apply_toggle_style(mb, is_sel, mcol, 12, 6)
		mt.add_theme_color_override("font_color", Color.WHITE if is_sel else UISumieArt.PAPER_WARM)

func _weapon_slot_get_drag_data(_at_pos: Vector2, bar_idx: int, src_btn: Button) -> Variant:
	var sl := ui._get_selected_slot()
	if sl == null:
		return null
	var loadout_ids: Array[StringName] = sl.get_weapon_loadout()
	var total_eq: int = 1 + loadout_ids.size()
	if bar_idx < 0 or bar_idx >= total_eq:
		return null
	var k_idx: int = sl.get_katana_bar_index()
	var is_katana: bool = (bar_idx == k_idx)
	var title_txt: String = "⚔ 忍刀"
	var accent_c: Color = UISumieArt.GOLD_BRIGHT
	if not is_katana:
		var r_idx: int = bar_idx if bar_idx < k_idx else (bar_idx - 1)
		var wid_d: StringName = loadout_ids[r_idx]
		title_txt = CombatTypes.weapon_display_name(wid_d)
		accent_c = WeaponDefinition.create_default(wid_d).accent_color
	var preview := PanelContainer.new()
	preview.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.06, 0.08, 0.12, 0.94), accent_c, 8, 5, 2, 4, 2))
	var p_lbl := ui._make_label("[%s] %s" % [ui.get_action_hint_name("weapon_slot_%d" % bar_idx), title_txt], 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	preview.add_child(p_lbl)
	if is_instance_valid(src_btn):
		src_btn.set_drag_preview(preview)
	return {"type": &"weapon_hotbar_slot", "from_bar": bar_idx}

func _weapon_slot_can_drop_data(_at_pos: Vector2, data: Variant, target_bar: int) -> bool:
	if not (data is Dictionary):
		return false
	var d: Dictionary = data
	if d.get("type", &"") != &"weapon_hotbar_slot":
		return false
	var from_bar: int = int(d.get("from_bar", -1))
	if from_bar < 0 or from_bar == target_bar:
		return false
	var sl := ui._get_selected_slot()
	if sl == null:
		return false
	var total_eq: int = 1 + sl.get_weapon_loadout().size()
	return target_bar >= 0 and target_bar < total_eq

func _weapon_slot_drop_data(_at_pos: Vector2, data: Variant, target_bar: int) -> void:
	if not _weapon_slot_can_drop_data(_at_pos, data, target_bar):
		return
	var from_bar: int = int((data as Dictionary).get("from_bar", -1))
	var cur_sl := ui._get_selected_slot()
	if cur_sl == null:
		return
	if cur_sl.reorder_hotbar(from_bar, target_bar):
		ui.ui_click_sfx.emit()
		if not cur_sl.is_ai:
			ui.selected_player_weapons = cur_sl.get_weapon_loadout()
			ui.selected_player_weapon = cur_sl.weapon_id
			AppSettings.player_katana_bar_index = cur_sl.get_katana_bar_index()
		elif cur_sl.actor_id == 2:
			ui.selected_ai_weapons = cur_sl.get_weapon_loadout()
			ui.selected_ai_weapon = cur_sl.weapon_id
		ui._persist_builds()
		ui.weapon_preview_changed.emit(cur_sl.actor_id, cur_sl.weapon_id)
		_refresh_mode_and_roster_ui()
		ui.prep_roster_changed.emit(ui.get_active_match_config())


