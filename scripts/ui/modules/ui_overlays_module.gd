class_name UIOverlaysModule
extends RefCounted

## Main menu, controls codex host, settings, pause, round/match results & loading overlays.

var ui: GameUI

func _init(p_ui: GameUI) -> void:
	ui = p_ui

func _build_main_menu(root: Control) -> void:
	ui.main_menu_panel = Control.new()
	ui.main_menu_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(ui.main_menu_panel)

	# Full-height organic Sumi-e ink-wash curtain on the left (fades seamlessly over live 3D arena!)
	var curtain := ColorRect.new()
	curtain.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	curtain.offset_left = 0
	curtain.offset_right = 760
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain.color = Color(0.04, 0.05, 0.07, 0.92)
	var c_mat := UISumieArt.make_ink_material(
		1,
		Color(0.050, 0.062, 0.088, 0.96),
		Color(0.025, 0.030, 0.045, 0.98),
		GameUI.VERMILION,
		0.036
	)
	if c_mat != null:
		curtain.material = c_mat
	ui.main_menu_panel.add_child(curtain)

	# Vertical golden blade hairline running along far-left margin
	var left_line := ColorRect.new()
	left_line.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left_line.offset_left = 54
	left_line.offset_right = 56
	left_line.offset_top = 86
	left_line.offset_bottom = -86
	left_line.color = Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.34)
	left_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.main_menu_panel.add_child(left_line)

	# Frameless editorial title & navigation column
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	col.offset_left = 96
	col.offset_right = 510
	col.offset_top = -310
	col.offset_bottom = 310
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 16)
	ui.main_menu_panel.add_child(col)

	var top_tag := ui._make_label("一击毙命  ·  无血条  ·  暗黑水墨对决", 14, GameUI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, true)
	col.add_child(top_tag)

	# Calligraphic Title + Authentic Vermilion Hanko Seal Stamp
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 18)
	title_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_child(title_row)

	var main_title := ui._make_label("影 刃", 84, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	title_row.add_child(main_title)

	var seal_wrap := VBoxContainer.new()
	seal_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_child(seal_wrap)
	var seal := UISumieWidgets.HankoSeal.new()
	seal.custom_minimum_size = Vector2(44, 72)
	seal.set_seal("残月", GameUI.VERMILION, 20, false)
	seal_wrap.add_child(seal)

	ui._menu_map_subtitle = ui._make_label("SHADOW BLADE  ·  残月神社", 17, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	col.add_child(ui._menu_map_subtitle)

	var div := UISumieWidgets.InkDivider.new()
	div.accent_color = GameUI.GOLD
	div.custom_minimum_size = Vector2(360, 12)
	col.add_child(div)

	var flavor := ui._make_label("九境死斗  ·  十二式精雕忍具  ·  极简四键斩反决斗", 14, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(flavor)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 18)
	col.add_child(sp)

	# Primary Vermilion-Gold CTA
	var btn_start := ui._make_button("  开始决斗  ·  拔刀出阵", GameUI.VERMILION, 360, 56, 22, true)
	btn_start.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn_start.pressed.connect(func() -> void: ui.start_weapon_select_requested.emit())
	col.add_child(btn_start)

	# Optional Novice Story Quest CTA ("影流试炼 · 入门主线 & 百镖秘传")
	var btn_quest := _make_menu_secondary_btn("影流试炼 · 剧情新手卷", "试炼 0/7 幕 · 解锁 1/20 角色", GameUI.CYAN)
	btn_quest.pressed.connect(func() -> void: ui.start_quest_hub_requested.emit())
	for ch_node in btn_quest.get_children():
		if ch_node is HBoxContainer:
			var hb_q: HBoxContainer = ch_node
			if hb_q.get_child_count() >= 2 and hb_q.get_child(hb_q.get_child_count() - 1) is Label:
				ui._menu_quest_btn_sub = hb_q.get_child(hb_q.get_child_count() - 1) as Label
	col.add_child(btn_quest)

	var btn_dojo := _make_menu_secondary_btn("自由演武场 · 演武道场", "%d式试镖 · 弹反练习" % WeaponDefinition.ALL_RANGED_IDS.size(), UISumieArt.GOLD_BRIGHT)
	btn_dojo.pressed.connect(func() -> void: ui.start_training_dojo_requested.emit())
	col.add_child(btn_dojo)

	# Refined secondary ink-bar navigation buttons
	var btn_help := _make_menu_secondary_btn("影流秘卷", "忍道兵书 · 十二镖谱", GameUI.GOLD)
	btn_help.pressed.connect(func() -> void:
		open_controls_codex(ui.main_menu_panel)
	)
	col.add_child(btn_help)

	var btn_career := _make_menu_secondary_btn("忍道生涯", "战绩统计 · 忍道篆印成就", GameUI.CYAN)
	btn_career.pressed.connect(func() -> void:
		show_career_panel()
	)
	col.add_child(btn_career)

	var btn_set := _make_menu_secondary_btn("系统设置", "AUDIO & DISPLAY", GameUI.GOLD)
	btn_set.pressed.connect(func() -> void:
		ui._settings_return_target = ui.main_menu_panel
		ui.main_menu_panel.visible = false
		_sync_settings_widgets()
		ui.settings_panel.visible = true
		ui._animate_panel_in(ui.settings_panel)
	)
	col.add_child(btn_set)

	var btn_quit := _make_menu_secondary_btn("退出游戏", "EXIT TO DESKTOP", GameUI.MIST_GRAY)
	btn_quit.pressed.connect(func() -> void: ui.quit_requested.emit())
	col.add_child(btn_quit)

	var sp2 := Control.new()
	sp2.custom_minimum_size = Vector2(0, 20)
	col.add_child(sp2)

	var footer := ui._make_label("P0.9  ·  60Hz 权威判定  ·  玩家与中忍赤牙同权博弈", 12, UISumieArt.MIST_DIM, HORIZONTAL_ALIGNMENT_LEFT)
	col.add_child(footer)

func _make_menu_secondary_btn(title_txt: String, sub_txt: String, accent: Color) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(360, 48)
	var normal := UISumieArt.make_flat_box(Color(0.06, 0.075, 0.10, 0.45), Color(accent.r, accent.g, accent.b, 0.22), 18, 6, 0, 3, 2)
	var hover := UISumieArt.make_flat_box(Color(0.12, 0.145, 0.185, 0.78), accent, 18, 6, 0, 5, 2)
	var pressed := UISumieArt.make_flat_box(Color(0.22, 0.11, 0.12, 0.88), GameUI.VERMILION, 18, 6, 0, 6, 2)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.pressed.connect(func() -> void: ui.ui_click_sfx.emit())

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18
	row.offset_right = -16
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn.add_child(row)

	var lbl := ui._make_label(title_txt, 19, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	var sub := ui._make_label(sub_txt, 11, Color(accent.r, accent.g, accent.b, 0.65), HORIZONTAL_ALIGNMENT_RIGHT)
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sub)

	btn.mouse_entered.connect(func() -> void:
		var tw := ui.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(row, "offset_left", 26.0, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)
	btn.mouse_exited.connect(func() -> void:
		var tw := ui.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(row, "offset_left", 18.0, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	)
	return btn

func open_controls_codex(return_target: Control = null, start_page: int = -1, animate: bool = true) -> void:
	ui._controls_return_target = return_target
	if return_target != null:
		return_target.visible = false
	if ui.controls_panel is NinjaScrollCodex:
		(ui.controls_panel as NinjaScrollCodex).open_scroll(start_page, animate)
	else:
		ui.controls_panel.visible = true
		if animate:
			ui._animate_panel_in(ui.controls_panel)

func _build_controls_panel(root: Control) -> void:
	var codex := NinjaScrollCodex.new()
	codex.name = "NinjaScrollCodex"
	root.add_child(codex)
	ui.controls_panel = codex
	codex.sfx_click.connect(func() -> void: ui.ui_click_sfx.emit())
	codex.closed.connect(func() -> void:
		if ui._controls_return_target != null and is_instance_valid(ui._controls_return_target):
			if ui._controls_return_target == ui.main_menu_panel:
				ui.show_main_menu()
			else:
				ui._controls_return_target.visible = true
				ui._animate_panel_in(ui._controls_return_target)
		else:
			ui.show_main_menu()
	)

func _build_settings_panel(root: Control) -> void:
	ui.settings_panel = Control.new()
	ui.settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(ui.settings_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.025, 0.04, 0.56)
	ui.settings_panel.add_child(dim)

	var card_d := ui._create_sumie_card(GameUI.GOLD, 32, 22, 0.94)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -336
	card.offset_right = 336
	card.offset_top = -324
	card.offset_bottom = 324
	ui.settings_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	(card_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 12)
	vb.add_child(hdr)
	var seal := UISumieWidgets.HankoSeal.new()
	seal.custom_minimum_size = Vector2(34, 34)
	seal.set_seal("调", GameUI.GOLD, 18, false)
	hdr.add_child(seal)
	hdr.add_child(ui._make_label("系统设置", 30, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_CENTER, false, true))

	vb.add_child(UISumieWidgets.InkDivider.new())

	var r1 := _make_slider_row("主音量")
	ui.master_slider = r1["slider"]
	ui._master_pct_lbl = r1["pct"]
	ui.master_slider.value_changed.connect(func(v: float) -> void:
		AppSettings.master_volume = v
		ui._master_pct_lbl.text = "%d%%" % int(roundf(v * 100.0))
		AppSettings.apply_settings()
	)
	ui.master_slider.drag_ended.connect(func(_c: bool) -> void: ui.ui_click_sfx.emit())
	vb.add_child(r1["row"])

	var r2 := _make_slider_row("音效音量")
	ui.sfx_slider = r2["slider"]
	ui._sfx_pct_lbl = r2["pct"]
	ui.sfx_slider.value_changed.connect(func(v: float) -> void:
		AppSettings.sfx_volume = v
		ui._sfx_pct_lbl.text = "%d%%" % int(roundf(v * 100.0))
		AppSettings.apply_settings()
	)
	ui.sfx_slider.drag_ended.connect(func(_c: bool) -> void: ui.ui_click_sfx.emit())
	vb.add_child(r2["row"])

	var r3 := _make_slider_row("环境氛围")
	ui.amb_slider = r3["slider"]
	ui._amb_pct_lbl = r3["pct"]
	ui.amb_slider.value_changed.connect(func(v: float) -> void:
		AppSettings.ambience_volume = v
		ui._amb_pct_lbl.text = "%d%%" % int(roundf(v * 100.0))
		AppSettings.apply_settings()
	)
	ui.amb_slider.drag_ended.connect(func(_c: bool) -> void: ui.settings_audio_preview_requested.emit(&"ambience"))
	vb.add_child(r3["row"])

	var r4 := _make_slider_row("角色配音")
	ui.voice_slider = r4["slider"]
	ui._voice_pct_lbl = r4["pct"]
	ui.voice_slider.value_changed.connect(func(v: float) -> void:
		AppSettings.voice_volume = v
		ui._voice_pct_lbl.text = "%d%%" % int(roundf(v * 100.0))
		AppSettings.apply_settings()
	)
	ui.voice_slider.drag_ended.connect(func(_c: bool) -> void: ui.settings_audio_preview_requested.emit(&"voice"))
	vb.add_child(r4["row"])

	var r5 := _make_slider_row("角斗播报")
	ui.announcer_slider = r5["slider"]
	ui._announcer_pct_lbl = r5["pct"]
	ui.announcer_slider.value_changed.connect(func(v: float) -> void:
		AppSettings.announcer_volume = v
		ui._announcer_pct_lbl.text = "%d%%" % int(roundf(v * 100.0))
		AppSettings.apply_settings()
	)
	ui.announcer_slider.drag_ended.connect(func(_c: bool) -> void: ui.settings_audio_preview_requested.emit(&"announcer"))
	vb.add_child(r5["row"])

	vb.add_child(UISumieWidgets.InkDivider.new())

	var opt_scroll := ScrollContainer.new()
	opt_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	opt_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(opt_scroll)

	var opt_vb := VBoxContainer.new()
	opt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_vb.add_theme_constant_override("separation", 6)
	opt_scroll.add_child(opt_vb)

	ui.shake_check = CheckButton.new()
	ui.shake_check.text = "开启镜头微震（击杀 / 弹反冲击）"
	ui.shake_check.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
	ui.shake_check.toggled.connect(func(b: bool) -> void:
		AppSettings.screen_shake_enabled = b
		AppSettings.apply_settings()
	)
	opt_vb.add_child(ui.shake_check)

	ui.rumble_check = CheckButton.new()
	ui.rumble_check.text = "开启手柄分级震动（格挡 / 斩反 / 重击 / 绝杀）"
	ui.rumble_check.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
	ui.rumble_check.toggled.connect(func(b: bool) -> void:
		AppSettings.gamepad_rumble_enabled = b
		AppSettings.save_settings()
	)
	opt_vb.add_child(ui.rumble_check)

	ui.wheel_switch_check = CheckButton.new()
	ui.wheel_switch_check.text = "开启鼠标滚轮循环切换忍刀与飞镖"
	ui.wheel_switch_check.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
	ui.wheel_switch_check.toggled.connect(func(b: bool) -> void:
		AppSettings.wheel_switch_enabled = b
		AppSettings.save_settings()
	)
	opt_vb.add_child(ui.wheel_switch_check)

	ui.auto_switch_empty_check = CheckButton.new()
	ui.auto_switch_empty_check.text = "当前槽空弹按左/右键自动切换下一有弹飞镖"
	ui.auto_switch_empty_check.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
	ui.auto_switch_empty_check.toggled.connect(func(b: bool) -> void:
		AppSettings.auto_switch_on_empty = b
		AppSettings.save_settings()
	)
	opt_vb.add_child(ui.auto_switch_empty_check)

	ui.kill_slowmo_check = CheckButton.new()
	ui.kill_slowmo_check.text = "开启决斗致胜一击慢镜推焦演出（纯表现层，不影响判定）"
	ui.kill_slowmo_check.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
	ui.kill_slowmo_check.toggled.connect(func(b: bool) -> void:
		AppSettings.kill_slowmo_enabled = b
		AppSettings.save_settings()
	)
	opt_vb.add_child(ui.kill_slowmo_check)

	# High-Contrast Crosshair Color Picker (improves visibility on bright snow/ice maps like Frozen Lake!)
	var ch_row := HBoxContainer.new()
	ch_row.add_theme_constant_override("separation", 8)
	opt_vb.add_child(ch_row)
	var ch_lbl := ui._make_label("准星配色（高对比描边）", 14, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	ch_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_row.add_child(ch_lbl)
	ui._settings_crosshair_btns.clear()
	for ch_m: Dictionary in [
		{"id": &"white", "name": "月白", "col": GameUI.PAPER_WHITE},
		{"id": &"vermilion", "name": "朱砂", "col": GameUI.VERMILION},
		{"id": &"jade", "name": "翠玉", "col": GameUI.CYAN},
		{"id": &"gold", "name": "亮金", "col": GameUI.GOLD},
	]:
		var cid: StringName = ch_m["id"]
		var cbtn := ui._make_button(String(ch_m["name"]), ch_m["col"], 58, 28, 12)
		cbtn.pressed.connect(func() -> void:
			AppSettings.crosshair_color_id = cid
			AppSettings.save_settings()
			for k_c: StringName in ui._settings_crosshair_btns.keys():
				var b_c: Button = ui._settings_crosshair_btns[k_c]
				ui._apply_toggle_style(b_c, k_c == cid, GameUI.GOLD, 6, 3)
			if ui._hud_crosshair != null:
				ui._hud_crosshair.queue_redraw()
		)
		ch_row.add_child(cbtn)
		ui._settings_crosshair_btns[cid] = cbtn

	ui.fullscreen_check = CheckButton.new()
	ui.fullscreen_check.text = "全屏显示"
	ui.fullscreen_check.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
	ui.fullscreen_check.toggled.connect(func(b: bool) -> void:
		AppSettings.fullscreen = b
		AppSettings.apply_settings()
	)
	opt_vb.add_child(ui.fullscreen_check)

	ui.free_unlock_check = CheckButton.new()
	ui.free_unlock_check.text = "自由试玩全部 20 位角色皮肤（跳过试炼解锁限制）"
	ui.free_unlock_check.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
	ui.free_unlock_check.toggled.connect(func(b: bool) -> void:
		AppSettings.free_unlock_all_skins = b
		AppSettings.save_settings()
		ui._refresh_skin_buttons()
		ui._refresh_weapon_buttons()
	)
	opt_vb.add_child(ui.free_unlock_check)

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 12)
	var rlbl := ui._make_label("窗口分辨率", 16, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	rlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_row.add_child(rlbl)
	ui.res_option = OptionButton.new()
	ui.res_option.custom_minimum_size = Vector2(180, 36)
	ui.res_option.add_item("1280 x 720", 0)
	ui.res_option.add_item("1920 x 1080", 1)
	ui.res_option.add_item("2560 x 1440", 2)
	ui.res_option.add_item("3840 x 2160", 3)
	ui.res_option.item_selected.connect(func(idx: int) -> void:
		match idx:
			1: AppSettings.resolution = Vector2i(1920, 1080)
			2: AppSettings.resolution = Vector2i(2560, 1440)
			3: AppSettings.resolution = Vector2i(3840, 2160)
			_: AppSettings.resolution = Vector2i(1280, 720)
		AppSettings.apply_settings()
	)
	res_row.add_child(ui.res_option)
	opt_vb.add_child(res_row)

	var dz_row := _make_slider_row("手柄摇杆死区")
	ui._deadzone_slider = dz_row["slider"]
	ui._deadzone_slider.min_value = 0.10
	ui._deadzone_slider.max_value = 0.45
	ui._deadzone_slider.step = 0.01
	ui._deadzone_pct_lbl = dz_row["pct"]
	ui._deadzone_slider.value_changed.connect(func(v: float) -> void:
		AppSettings.gamepad_aim_deadzone = clampf(v, 0.10, 0.45)
		ui._deadzone_pct_lbl.text = "%d%%" % int(roundf(AppSettings.gamepad_aim_deadzone * 100.0))
		AppSettings.save_settings()
	)
	opt_vb.add_child(dz_row["row"])

	var sens_row := _make_slider_row("第一人称灵敏度")
	ui._fp_sens_slider = sens_row["slider"]
	ui._fp_sens_slider.min_value = 0.0008
	ui._fp_sens_slider.max_value = 0.0064
	ui._fp_sens_slider.step = 0.0002
	ui._fp_sens_lbl = sens_row["pct"]
	ui._fp_sens_slider.value_changed.connect(func(v: float) -> void:
		AppSettings.fp_mouse_sensitivity = clampf(v, 0.0006, 0.008)
		ui._fp_sens_lbl.text = "%.1fx" % (AppSettings.fp_mouse_sensitivity / 0.0024)
		AppSettings.save_settings()
	)
	opt_vb.add_child(sens_row["row"])

	var fov_row := _make_slider_row("第一人称视野(FOV)")
	ui._fp_fov_slider = fov_row["slider"]
	ui._fp_fov_slider.min_value = 68.0
	ui._fp_fov_slider.max_value = 105.0
	ui._fp_fov_slider.step = 1.0
	ui._fp_fov_lbl = fov_row["pct"]
	ui._fp_fov_slider.value_changed.connect(func(v: float) -> void:
		AppSettings.fp_fov = clampf(v, 68.0, 105.0)
		ui._fp_fov_lbl.text = "%d°" % int(roundf(AppSettings.fp_fov))
		AppSettings.save_settings()
	)
	opt_vb.add_child(fov_row["row"])

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vb.add_child(btn_row)

	var btn_keys := ui._make_button("键位自定义 / 手柄", GameUI.CYAN, 210, 44, 15, false)
	btn_keys.pressed.connect(func() -> void:
		open_keybind_modal()
	)
	btn_row.add_child(btn_keys)

	var btn_save := ui._make_button("保存并返回", GameUI.GOLD, 210, 44, 17, true)
	btn_save.pressed.connect(func() -> void:
		AppSettings.save_settings()
		ui.settings_panel.visible = false
		if ui._settings_return_target != null:
			ui._settings_return_target.visible = true
			ui._animate_panel_in(ui._settings_return_target)
	)
	btn_row.add_child(btn_save)

func _make_slider_row(label_txt: String) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lbl := ui._make_label(label_txt, 16, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	lbl.custom_minimum_size = Vector2(96, 28)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sl)

	var pct := ui._make_label("85%", 14, GameUI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	pct.custom_minimum_size = Vector2(50, 28)
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(pct)
	return {"row": row, "slider": sl, "pct": pct}

func _sync_settings_widgets() -> void:
	ui.master_slider.set_value_no_signal(AppSettings.master_volume)
	ui.sfx_slider.set_value_no_signal(AppSettings.sfx_volume)
	ui.amb_slider.set_value_no_signal(AppSettings.ambience_volume)
	if ui.voice_slider != null:
		ui.voice_slider.set_value_no_signal(AppSettings.voice_volume)
	if ui.announcer_slider != null:
		ui.announcer_slider.set_value_no_signal(AppSettings.announcer_volume)
	ui._master_pct_lbl.text = "%d%%" % int(roundf(AppSettings.master_volume * 100.0))
	ui._sfx_pct_lbl.text = "%d%%" % int(roundf(AppSettings.sfx_volume * 100.0))
	ui._amb_pct_lbl.text = "%d%%" % int(roundf(AppSettings.ambience_volume * 100.0))
	if ui._voice_pct_lbl != null:
		ui._voice_pct_lbl.text = "%d%%" % int(roundf(AppSettings.voice_volume * 100.0))
	if ui._announcer_pct_lbl != null:
		ui._announcer_pct_lbl.text = "%d%%" % int(roundf(AppSettings.announcer_volume * 100.0))
	ui.shake_check.set_pressed_no_signal(AppSettings.screen_shake_enabled)
	if ui.rumble_check != null:
		ui.rumble_check.set_pressed_no_signal(AppSettings.gamepad_rumble_enabled)
	if ui.wheel_switch_check != null:
		ui.wheel_switch_check.set_pressed_no_signal(AppSettings.wheel_switch_enabled)
	if ui.auto_switch_empty_check != null:
		ui.auto_switch_empty_check.set_pressed_no_signal(AppSettings.auto_switch_on_empty)
	if ui.kill_slowmo_check != null:
		ui.kill_slowmo_check.set_pressed_no_signal(AppSettings.kill_slowmo_enabled)
	for k_c: StringName in ui._settings_crosshair_btns.keys():
		var b_c: Button = ui._settings_crosshair_btns[k_c]
		ui._apply_toggle_style(b_c, k_c == AppSettings.crosshair_color_id, GameUI.GOLD, 6, 3)
	ui.fullscreen_check.set_pressed_no_signal(AppSettings.fullscreen)
	if ui.free_unlock_check != null:
		ui.free_unlock_check.set_pressed_no_signal(AppSettings.free_unlock_all_skins)
	if AppSettings.resolution.x >= 3840:
		ui.res_option.select(3)
	elif AppSettings.resolution.x >= 2560:
		ui.res_option.select(2)
	elif AppSettings.resolution.x >= 1920:
		ui.res_option.select(1)
	else:
		ui.res_option.select(0)
	if ui._deadzone_slider != null:
		ui._deadzone_slider.set_value_no_signal(AppSettings.gamepad_aim_deadzone)
	if ui._deadzone_pct_lbl != null:
		ui._deadzone_pct_lbl.text = "%d%%" % int(roundf(AppSettings.gamepad_aim_deadzone * 100.0))
	if ui._fp_sens_slider != null:
		ui._fp_sens_slider.set_value_no_signal(AppSettings.fp_mouse_sensitivity)
	if ui._fp_sens_lbl != null:
		ui._fp_sens_lbl.text = "%.1fx" % (AppSettings.fp_mouse_sensitivity / 0.0024)
	if ui._fp_fov_slider != null:
		ui._fp_fov_slider.set_value_no_signal(AppSettings.fp_fov)
	if ui._fp_fov_lbl != null:
		ui._fp_fov_lbl.text = "%d°" % int(roundf(AppSettings.fp_fov))

func _build_round_result(root: Control) -> void:
	ui.round_result_panel = Control.new()
	ui.round_result_panel.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	ui.round_result_panel.anchor_top = 0.5
	ui.round_result_panel.anchor_bottom = 0.5
	ui.round_result_panel.offset_top = -92
	ui.round_result_panel.offset_bottom = 92
	ui.round_result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ui.round_result_panel)

	ui._rr_bg = ColorRect.new()
	ui._rr_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._rr_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._rr_bg.color = Color(0.05, 0.06, 0.085, 0.90)
	var mat := UISumieArt.make_ink_material(2, Color(0.065, 0.078, 0.108, 0.92), Color(0.032, 0.038, 0.055, 0.95), GameUI.VERMILION, 0.042)
	if mat != null:
		ui._rr_bg.material = mat
	ui.round_result_panel.add_child(ui._rr_bg)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_CENTER)
	hbox.offset_left = -420
	hbox.offset_right = 420
	hbox.offset_top = -60
	hbox.offset_bottom = 60
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 24)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.round_result_panel.add_child(hbox)

	ui._rr_seal = UISumieWidgets.HankoSeal.new()
	ui._rr_seal.custom_minimum_size = Vector2(56, 56)
	ui._rr_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ui._rr_seal.set_seal("胜", GameUI.CYAN, 28, false)
	hbox.add_child(ui._rr_seal)

	var tvb := VBoxContainer.new()
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	tvb.add_theme_constant_override("separation", 6)
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(tvb)

	ui._rr_title_lbl = ui._make_label("回合结束", 42, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	ui._rr_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(ui._rr_title_lbl)

	ui._rr_cause_lbl = ui._make_label("", 19, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._rr_cause_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(ui._rr_cause_lbl)

	ui._rr_tip_lbl = ui._make_label("", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._rr_tip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._rr_tip_lbl.visible = false
	tvb.add_child(ui._rr_tip_lbl)

	ui._rr_skip_hint_lbl = ui._make_label("按 左键 / 右键 立即进入下一回合  ·  按 R 回看 2.5s 绝杀慢镜", 13, UISumieArt.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
	ui._rr_skip_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(ui._rr_skip_hint_lbl)

func show_round_result(summary: Dictionary) -> void:
	ui._set_combat_cursor_hidden(false)
	if ui._hud_crosshair != null:
		ui._hud_crosshair.visible = false
	ui.round_result_panel.visible = true
	var winner: int = int(summary.get("winner_id", 0))
	var my_party: int = int(summary.get("player_party_id", 1))
	var is_multi: bool = bool(summary.get("is_multi", false))
	var w_name: String = String(summary.get("winner_name", ""))
	var w_col: Color = summary.get("winner_color", GameUI.GOLD)
	var accent: Color = GameUI.GOLD
	if is_multi:
		if winner > 0 and winner == my_party:
			ui._rr_title_lbl.text = "回合胜出 · %s" % (w_name if not w_name.is_empty() else "我方阵营")
			ui._rr_title_lbl.add_theme_color_override("font_color", w_col.lightened(0.22))
			ui._rr_seal.set_seal("胜", w_col, 26, false)
			accent = w_col
		elif winner > 0:
			ui._rr_title_lbl.text = "回合落败 · %s 胜出" % w_name
			ui._rr_title_lbl.add_theme_color_override("font_color", w_col.lightened(0.18))
			ui._rr_seal.set_seal("败", w_col, 26, false)
			accent = w_col
		else:
			ui._rr_title_lbl.text = "全员倒地 · 回合平局"
			ui._rr_title_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
			ui._rr_seal.set_seal("平", GameUI.GOLD, 26, false)
			accent = GameUI.GOLD
	else:
		var p_nm_rr: String = String(summary.get("player_name", "无名之影"))
		var a_nm_rr: String = String(summary.get("ai_name", "赤牙"))
		if p_nm_rr.is_empty():
			p_nm_rr = "无名之影"
		if a_nm_rr.is_empty():
			a_nm_rr = "赤牙"
		if winner == 1:
			ui._rr_title_lbl.text = "回合胜出 · %s" % p_nm_rr
			ui._rr_title_lbl.add_theme_color_override("font_color", UISumieArt.CYAN_BRIGHT)
			ui._rr_seal.set_seal("胜", GameUI.CYAN, 26, false)
			accent = GameUI.CYAN
		elif winner == 2:
			ui._rr_title_lbl.text = "回合落败 · %s 得手" % a_nm_rr
			ui._rr_title_lbl.add_theme_color_override("font_color", UISumieArt.VERMILION_BRIGHT)
			ui._rr_seal.set_seal("败", GameUI.VERMILION, 26, false)
			accent = GameUI.VERMILION
		else:
			ui._rr_title_lbl.text = "势均力敌 · 回合平局"
			ui._rr_title_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
			ui._rr_seal.set_seal("平", GameUI.GOLD, 26, false)
			accent = GameUI.GOLD
	ui._rr_cause_lbl.text = String(summary.get("cause_text", ""))
	if ui._rr_tip_lbl != null:
		var c_tip: String = String(summary.get("counter_tip", ""))
		ui._rr_tip_lbl.text = c_tip
		ui._rr_tip_lbl.visible = not c_tip.is_empty()
	if ui._rr_bg != null and ui._rr_bg.material is ShaderMaterial:
		(ui._rr_bg.material as ShaderMaterial).set_shader_parameter("accent_color", accent)
	ui._animate_slash_reveal(ui._rr_bg, ui.round_result_panel)

func _build_match_result(root: Control) -> void:
	ui.match_result_panel = Control.new()
	ui.match_result_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(ui.match_result_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.025, 0.04, 0.62)
	ui.match_result_panel.add_child(dim)

	var card_d := ui._create_sumie_card(GameUI.GOLD, 36, 28, 0.94)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -460
	card.offset_right = 460
	card.offset_top = -255
	card.offset_bottom = 255
	ui.match_result_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	(card_d["content"] as MarginContainer).add_child(vb)

	# Title + Big Hanko Seal
	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 18)
	vb.add_child(hdr)

	ui._mr_seal = UISumieWidgets.HankoSeal.new()
	ui._mr_seal.custom_minimum_size = Vector2(54, 54)
	ui._mr_seal.set_seal("胜", GameUI.CYAN, 30, false)
	hdr.add_child(ui._mr_seal)

	ui._mr_title_lbl = ui._make_label("决斗结束", 42, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	hdr.add_child(ui._mr_title_lbl)

	# Large Visual Scoreboard
	var score_row := HBoxContainer.new()
	ui._mr_duel_score_row = score_row
	score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	score_row.add_theme_constant_override("separation", 22)
	vb.add_child(score_row)
	ui._mr_p_name_lbl = ui._make_label("无名之影", 20, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	score_row.add_child(ui._mr_p_name_lbl)
	ui._mr_p_score_lbl = ui._make_label("3", 44, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	score_row.add_child(ui._mr_p_score_lbl)
	score_row.add_child(ui._make_label("—", 28, GameUI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, true))
	ui._mr_a_score_lbl = ui._make_label("1", 44, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	score_row.add_child(ui._mr_a_score_lbl)
	ui._mr_a_name_lbl = ui._make_label("赤牙", 20, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	score_row.add_child(ui._mr_a_name_lbl)

	ui._mr_rounds_lbl = ui._make_label("共鏖战 4 回合", 14, GameUI.MIST_GRAY)
	vb.add_child(ui._mr_rounds_lbl)

	vb.add_child(UISumieWidgets.InkDivider.new())

	# Multi-Actor Full Scoreboard (visible for 2v2 / 3v3 / Asymmetric / 2v2v2 / FFA)
	ui._mr_multi_scroll = ScrollContainer.new()
	ui._mr_multi_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui._mr_multi_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui._mr_multi_scroll.visible = false
	vb.add_child(ui._mr_multi_scroll)
	ui._mr_multi_list = VBoxContainer.new()
	ui._mr_multi_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._mr_multi_list.add_theme_constant_override("separation", 6)
	ui._mr_multi_scroll.add_child(ui._mr_multi_list)

	# Side-by-Side Combat Stats Cards (Classic 1v1)
	var stats_cols := HBoxContainer.new()
	ui._mr_duel_stats_cols = stats_cols
	stats_cols.add_theme_constant_override("separation", 20)
	stats_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(stats_cols)

	var p_card := PanelContainer.new()
	p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_card.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.06, 0.085, 0.11, 0.82), Color(GameUI.CYAN.r, GameUI.CYAN.g, GameUI.CYAN.b, 0.52), 16, 12, 1, 4, 2))
	stats_cols.add_child(p_card)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 6)
	p_card.add_child(pvb)
	ui._mr_p_card_hdr = ui._make_label("无名之影 · 战绩", 17, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	pvb.add_child(ui._mr_p_card_hdr)
	ui._mr_p_stats_lbl = ui._make_label("", 15, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	ui._mr_p_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	pvb.add_child(ui._mr_p_stats_lbl)

	var a_card := PanelContainer.new()
	a_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_card.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.11, 0.065, 0.075, 0.82), Color(GameUI.VERMILION.r, GameUI.VERMILION.g, GameUI.VERMILION.b, 0.52), 16, 12, 1, 4, 2))
	stats_cols.add_child(a_card)
	var avb := VBoxContainer.new()
	avb.add_theme_constant_override("separation", 6)
	a_card.add_child(avb)
	ui._mr_a_card_hdr = ui._make_label("赤牙 AI · 战绩", 17, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	avb.add_child(ui._mr_a_card_hdr)
	ui._mr_a_stats_lbl = ui._make_label("", 15, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	ui._mr_a_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	avb.add_child(ui._mr_a_stats_lbl)

	# Career Achievement Progress Strip (shows newly unlocked or closest next achievement!)
	var ach_panel := PanelContainer.new()
	ui._mr_ach_box = ach_panel
	ach_panel.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.065, 0.078, 0.105, 0.85), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.45), 14, 7, 1, 3, 2))
	vb.add_child(ach_panel)
	var ach_hb := HBoxContainer.new()
	ach_hb.add_theme_constant_override("separation", 12)
	ach_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	ach_panel.add_child(ach_hb)
	ui._mr_ach_lbl = ui._make_label("", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._mr_ach_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_hb.add_child(ui._mr_ach_lbl)
	ui._mr_ach_bar = ProgressBar.new()
	ui._mr_ach_bar.custom_minimum_size = Vector2(180, 10)
	ui._mr_ach_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ui._mr_ach_bar.show_percentage = false
	ach_hb.add_child(ui._mr_ach_bar)

	# Bottom actions
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	var btn_rematch := ui._make_button("同配置再战", GameUI.VERMILION, 168, 46, 16, true)
	btn_rematch.pressed.connect(func() -> void: ui.rematch_requested.emit())
	row.add_child(btn_rematch)

	var btn_replay_m := ui._make_button("回看绝杀 (R)", GameUI.VERMILION, 134, 46, 15)
	btn_replay_m.pressed.connect(func() -> void: ui.replay_toggle_requested.emit())
	row.add_child(btn_replay_m)

	var btn_rehero := ui._make_button("阵营与选人", GameUI.CYAN, 136, 46, 15)
	btn_rehero.pressed.connect(func() -> void: ui.return_to_lobby_requested.emit(GameUI.LOBBY_STEP_TEAM))
	row.add_child(btn_rehero)

	var btn_select := ui._make_button("更换地图", GameUI.GOLD, 124, 46, 15)
	btn_select.pressed.connect(func() -> void: ui.return_to_lobby_requested.emit(GameUI.LOBBY_STEP_MAP))
	row.add_child(btn_select)

	var btn_menu := ui._make_button("返回主菜单", GameUI.MIST_GRAY, 130, 46, 15)
	btn_menu.pressed.connect(func() -> void: ui.return_to_menu_requested.emit())
	row.add_child(btn_menu)

func show_match_result(summary: Dictionary) -> void:
	ui._hide_all()
	ui.match_result_panel.visible = true
	var winner: int = int(summary.get("winner_id", 0))
	var my_party: int = int(summary.get("player_party_id", 1))
	var is_multi: bool = bool(summary.get("is_multi", false))
	var is_ffa_m: bool = bool(summary.get("is_ffa", false))
	var w_name: String = String(summary.get("winner_name", ""))
	var w_col: Color = summary.get("winner_color", GameUI.GOLD)
	if is_multi:
		if winner > 0 and winner == my_party:
			ui._mr_title_lbl.text = "整场凯旋 · %s 制霸" % (w_name if not w_name.is_empty() else "我方阵营")
			ui._mr_title_lbl.add_theme_color_override("font_color", w_col.lightened(0.22))
			ui._mr_seal.set_seal("胜", w_col, 30, false)
		elif winner > 0:
			ui._mr_title_lbl.text = "整场落败 · %s 胜出" % w_name
			ui._mr_title_lbl.add_theme_color_override("font_color", w_col.lightened(0.18))
			ui._mr_seal.set_seal("败", w_col, 30, false)
		else:
			ui._mr_title_lbl.text = "势均力敌 · 整场平局"
			ui._mr_title_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
			ui._mr_seal.set_seal("平", GameUI.GOLD, 30, false)
	else:
		var p_nm_mr: String = String(summary.get("player_name", "无名之影"))
		var a_nm_mr: String = String(summary.get("ai_name", "赤牙"))
		if p_nm_mr.is_empty():
			p_nm_mr = "无名之影"
		if a_nm_mr.is_empty():
			a_nm_mr = "赤牙"
		if ui._mr_p_name_lbl != null:
			ui._mr_p_name_lbl.text = p_nm_mr
		if ui._mr_a_name_lbl != null:
			ui._mr_a_name_lbl.text = a_nm_mr
		if ui._mr_p_card_hdr != null:
			ui._mr_p_card_hdr.text = "%s · 战绩" % p_nm_mr
		if ui._mr_a_card_hdr != null:
			ui._mr_a_card_hdr.text = "%s AI · 战绩" % a_nm_mr
		if winner == 1:
			ui._mr_title_lbl.text = "决斗胜利 · %s 归鞘" % p_nm_mr
			ui._mr_title_lbl.add_theme_color_override("font_color", UISumieArt.CYAN_BRIGHT)
			ui._mr_seal.set_seal("胜", GameUI.CYAN, 30, false)
		elif winner == 2:
			ui._mr_title_lbl.text = "决斗落败 · %s 称雄" % a_nm_mr
			ui._mr_title_lbl.add_theme_color_override("font_color", UISumieArt.VERMILION_BRIGHT)
			ui._mr_seal.set_seal("败", GameUI.VERMILION, 30, false)
		else:
			ui._mr_title_lbl.text = "势均力敌 · 整场平局"
			ui._mr_title_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
			ui._mr_seal.set_seal("平", GameUI.GOLD, 30, false)

	_update_match_result_achievement_strip(summary)

	ui._mr_rounds_lbl.text = "%s  ·  共鏖战 %d 回合" % [String(summary.get("mode_label", "1v1 宿命决斗")), int(summary.get("rounds_played", 1))]

	if ui._mr_duel_score_row != null:
		ui._mr_duel_score_row.visible = not is_multi
	if ui._mr_duel_stats_cols != null:
		ui._mr_duel_stats_cols.visible = not is_multi
	if ui._mr_multi_scroll != null:
		ui._mr_multi_scroll.visible = is_multi

	if is_multi and ui._mr_multi_list != null:
		for ch in ui._mr_multi_list.get_children():
			ch.queue_free()
		var roster: Array = summary.get("roster", [])
		var best_kills: int = 0
		for r_item in roster:
			best_kills = maxi(best_kills, int((r_item as Dictionary).get("kills", 0)))

		if not is_ffa_m:
			# Group by Faction: ranked faction summary headers + every member's individual contribution!
			var by_team: Dictionary = {} # team_id -> Array[Dictionary]
			var team_kills: Dictionary = {}
			var team_sc: Dictionary = summary.get("team_scores", {})
			for r_item2 in roster:
				var rd2: Dictionary = r_item2
				var tid2: int = int(rd2.get("team_id", 1))
				if not by_team.has(tid2):
					by_team[tid2] = []
					team_kills[tid2] = 0
				(by_team[tid2] as Array).append(rd2)
				team_kills[tid2] = int(team_kills[tid2]) + int(rd2.get("kills", 0))
			var ranked_tids: Array = by_team.keys()
			ranked_tids.sort_custom(func(a: int, b: int) -> bool:
				var sa: int = int(team_sc.get(a, 0))
				var sb: int = int(team_sc.get(b, 0))
				if sa != sb:
					return sa > sb
				var ka: int = int(team_kills.get(a, 0))
				var kb: int = int(team_kills.get(b, 0))
				if ka != kb:
					return ka > kb
				return a < b
			)
			for rank_i in range(ranked_tids.size()):
				var tid_r: int = int(ranked_tids[rank_i])
				var fcol_t: Color = FactionPalette.get_team_color(tid_r)
				var members: Array = by_team[tid_r]
				members.sort_custom(func(ma: Dictionary, mb: Dictionary) -> bool:
					var ka2: int = int(ma.get("kills", 0))
					var kb2: int = int(mb.get("kills", 0))
					if ka2 != kb2:
						return ka2 > kb2
					return int(ma.get("actor_id", 99)) < int(mb.get("actor_id", 99))
				)
				# Faction Header Row
				var fhdr := PanelContainer.new()
				fhdr.set_meta("result_faction_id", tid_r)
				fhdr.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(
					Color(fcol_t.r * 0.22, fcol_t.g * 0.22, fcol_t.b * 0.26, 0.92),
					Color(fcol_t.r, fcol_t.g, fcol_t.b, 0.85),
					12, 5, 1, 5, 2
				))
				var frow := HBoxContainer.new()
				frow.add_theme_constant_override("separation", 10)
				fhdr.add_child(frow)
				var own_tag: String = "（我方）" if tid_r == my_party else ""
				var rank_lbl := ui._make_label("#%d  %s%s" % [rank_i + 1, FactionPalette.get_team_display_with_num(tid_r), own_tag], 14, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
				rank_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				frow.add_child(rank_lbl)
				frow.add_child(ui._make_label("胜分 %d  ·  总击杀 %d  ·  %d人" % [int(team_sc.get(tid_r, 0)), int(team_kills.get(tid_r, 0)), members.size()], 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true))
				ui._mr_multi_list.add_child(fhdr)

				for mem_v in members:
					ui._mr_multi_list.add_child(_create_match_result_member_row(mem_v as Dictionary, best_kills, false))
		else:
			var sorted_r: Array = roster.duplicate()
			sorted_r.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var sa: int = int(a.get("score", 0))
				var sb: int = int(b.get("score", 0))
				if sa != sb:
					return sa > sb
				var ka: int = int(a.get("kills", 0))
				var kb: int = int(b.get("kills", 0))
				if ka != kb:
					return ka > kb
				return int(a.get("actor_id", 99)) < int(b.get("actor_id", 99))
			)
			for row_d_v in sorted_r:
				ui._mr_multi_list.add_child(_create_match_result_member_row(row_d_v as Dictionary, best_kills, true))
		ui._animate_panel_in(ui.match_result_panel)
		return

	ui._mr_p_score_lbl.text = str(int(summary.get("player_score", 0)))
	ui._mr_a_score_lbl.text = str(int(summary.get("ai_score", 0)))

	var st: Dictionary = summary.get("stats", {})
	var ps: Dictionary = st.get(1, {})
	var as_: Dictionary = st.get(2, {})
	var p_kw: String = ui._format_kill_weapons(ps.get("kill_weapons", {}))
	var a_kw: String = ui._format_kill_weapons(as_.get("kill_weapons", {}))

	ui._mr_p_stats_lbl.text = (
		"忍具：%s\n"
		+ "配点：%s\n"
		+ "完美弹反：%d    普通格挡：%d\n"
		+ "闪避次数：%d\n"
		+ "致命击杀：%s"
	) % [
		CombatTypes.weapon_display_name(summary.get("player_weapon", &"straight")),
		String(summary.get("player_build_summary", "无加成(纯净)")),
		int(ps.get("parries", 0)), int(ps.get("blocks", 0)),
		int(ps.get("dodges", 0)), p_kw,
	]
	ui._mr_a_stats_lbl.text = (
		"忍具：%s\n"
		+ "配点：%s\n"
		+ "完美弹反：%d    普通格挡：%d\n"
		+ "闪避次数：%d\n"
		+ "致命击杀：%s"
	) % [
		CombatTypes.weapon_display_name(summary.get("ai_weapon", &"ricochet")),
		String(summary.get("ai_build_summary", "无加成(纯净)")),
		int(as_.get("parries", 0)), int(as_.get("blocks", 0)),
		int(as_.get("dodges", 0)), a_kw,
	]
	ui._animate_panel_in(ui.match_result_panel)

func _update_match_result_achievement_strip(summary: Dictionary) -> void:
	if ui._mr_ach_box == null or ui._mr_ach_lbl == null or ui._mr_ach_bar == null:
		return
	var new_achs: Array = summary.get("new_achievements", [])
	if not new_achs.is_empty():
		var a0: Dictionary = new_achs[0]
		var extra_cnt: int = new_achs.size() - 1
		var suffix: String = ("（另解锁 %d 项）" % extra_cnt) if extra_cnt > 0 else ""
		ui._mr_ach_lbl.text = "★ 新解锁篆印「%s」· %s%s" % [String(a0.get("title", "")), String(a0.get("desc", "")), suffix]
		ui._mr_ach_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
		ui._mr_ach_bar.max_value = 1.0
		ui._mr_ach_bar.value = 1.0
		ui._mr_ach_box.visible = true
		return
	# Pick the closest incomplete achievement by completion ratio
	var best_ach: Dictionary = {}
	var best_prog: Dictionary = {"current": 0, "target": 1}
	var best_ratio: float = -1.0
	for ach: Dictionary in CareerStats.ACHIEVEMENTS:
		var aid: StringName = ach["id"]
		if CareerStats.is_achievement_unlocked(aid):
			continue
		var pr: Dictionary = CareerStats.get_achievement_progress(aid)
		var cur: int = int(pr.get("current", 0))
		var tgt: int = maxi(1, int(pr.get("target", 1)))
		var rat: float = float(cur) / float(tgt)
		if rat > best_ratio:
			best_ratio = rat
			best_ach = ach
			best_prog = pr
	if best_ach.is_empty():
		ui._mr_ach_lbl.text = "★ 忍道圆满 · 全部 %d 项篆印成就已达成" % CareerStats.ACHIEVEMENTS.size()
		ui._mr_ach_lbl.add_theme_color_override("font_color", UISumieArt.CYAN_BRIGHT)
		ui._mr_ach_bar.max_value = 1.0
		ui._mr_ach_bar.value = 1.0
		ui._mr_ach_box.visible = true
		return
	var c_val: int = int(best_prog.get("current", 0))
	var t_val: int = maxi(1, int(best_prog.get("target", 1)))
	ui._mr_ach_lbl.text = "下项篆印「%s」· %s（%d / %d）" % [
		String(best_ach.get("title", "")),
		String(best_ach.get("desc", "")),
		c_val,
		t_val,
	]
	ui._mr_ach_lbl.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
	ui._mr_ach_bar.max_value = float(t_val)
	ui._mr_ach_bar.value = float(c_val)
	ui._mr_ach_box.visible = true

func _create_match_result_member_row(rd: Dictionary, best_kills: int, is_ffa_row: bool) -> PanelContainer:
	var aid_r: int = int(rd.get("actor_id", 1))
	var tid_r: int = int(rd.get("team_id", 0))
	var fcol: Color = FactionPalette.get_team_color(tid_r, aid_r)
	var rbox := PanelContainer.new()
	rbox.set_meta("result_actor_id", aid_r)
	rbox.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(fcol.r * 0.12, fcol.g * 0.12, fcol.b * 0.15, 0.82), Color(fcol.r, fcol.g, fcol.b, 0.45), 12, 5, 1, 3, 2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	rbox.add_child(h)
	var p_ic := UISumieWidgets.CharacterPortraitIcon.new()
	p_ic.custom_minimum_size = Vector2(28, 28)
	p_ic.set_character(rd.get("skin_id", NinjaSkinDefinition.SKIN_SHADOW_MOON), false, false)
	h.add_child(p_ic)
	var tag_s: String = ("#%d" % aid_r) if is_ffa_row else FactionPalette.get_team_short_with_num(tid_r)
	var f_lbl := ui._make_label(tag_s, 12, fcol.lightened(0.22), HORIZONTAL_ALIGNMENT_CENTER, true)
	f_lbl.custom_minimum_size = Vector2(56, 0)
	h.add_child(f_lbl)
	var nm_txt: String = String(rd.get("name", "忍者")) + (" (你)" if aid_r == 1 else "")
	var nm_l := ui._make_label(nm_txt, 14, Color.WHITE if aid_r == 1 else GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nm_l)
	var wp_l := ui._make_label(CombatTypes.weapon_display_name(rd.get("weapon_id", &"straight")), 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
	wp_l.custom_minimum_size = Vector2(88, 0)
	h.add_child(wp_l)
	var stat_txt := "胜分 %d  击杀 %d  阵亡 %d  弹反 %d  格挡 %d" % [
		int(rd.get("score", 0)), int(rd.get("kills", 0)), int(rd.get("deaths", 0)),
		int(rd.get("parries", 0)), int(rd.get("blocks", 0)),
	]
	h.add_child(ui._make_label(stat_txt, 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true))
	if best_kills > 0 and int(rd.get("kills", 0)) == best_kills:
		var mvp := ui._make_label("★MVP", 12, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
		mvp.custom_minimum_size = Vector2(46, 0)
		h.add_child(mvp)
	return rbox

func _build_match_loading_overlay(root: Control) -> void:
	ui._match_loading_panel = Control.new()
	ui._match_loading_panel.name = "MatchLoadingOverlay"
	ui._match_loading_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._match_loading_panel.visible = false
	ui._match_loading_panel.z_index = 40
	root.add_child(ui._match_loading_panel)

	var bg_base := ColorRect.new()
	bg_base.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_base.color = Color(0.025, 0.032, 0.048, 1.0)
	ui._match_loading_panel.add_child(bg_base)

	ui._ml_bg_tex = TextureRect.new()
	ui._ml_bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._ml_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ui._ml_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ui._ml_bg_tex.modulate = Color(0.45, 0.48, 0.54, 0.55)
	ui._match_loading_panel.add_child(ui._ml_bg_tex)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.026, 0.040, 0.62)
	ui._match_loading_panel.add_child(dim)

	var card_d := ui._create_sumie_card(GameUI.GOLD, 28, 22, 0.94)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	card.offset_left = -380
	card.offset_right = 380
	card.offset_top = -236
	card.offset_bottom = -56
	ui._match_loading_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	(card_d["content"] as MarginContainer).add_child(vb)

	var title_hb := HBoxContainer.new()
	title_hb.add_theme_constant_override("separation", 12)
	vb.add_child(title_hb)
	var seal := UISumieWidgets.HankoSeal.new()
	seal.custom_minimum_size = Vector2(40, 40)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal.set_seal("阵", GameUI.VERMILION, 20, false)
	title_hb.add_child(seal)
	var tvb := VBoxContainer.new()
	tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tvb.add_theme_constant_override("separation", 2)
	title_hb.add_child(tvb)
	ui._ml_title_lbl = ui._make_label("残月神社", 26, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	tvb.add_child(ui._ml_title_lbl)
	ui._ml_sub_lbl = ui._make_label("红枫月庭 · 1v1 宿命决斗", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	tvb.add_child(ui._ml_sub_lbl)

	var st_hb := HBoxContainer.new()
	vb.add_child(st_hb)
	ui._ml_stage_lbl = ui._make_label("正在准备战斗场景...", 13, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._ml_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_hb.add_child(ui._ml_stage_lbl)
	ui._ml_pct_lbl = ui._make_label("0%", 14, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	st_hb.add_child(ui._ml_pct_lbl)

	ui._ml_progress_bar = UISumieWidgets.ShurikenProgressBar.new()
	ui._ml_progress_bar.custom_minimum_size = Vector2(0, 34)
	ui._ml_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(ui._ml_progress_bar)

	ui._ml_tip_lbl = ui._make_label("", 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
	ui._ml_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(ui._ml_tip_lbl)

func show_match_loading(map_def: MapDefinition, mode_label: String, progress: float, stage_text: String) -> void:
	if ui._match_loading_panel == null:
		return
	if ui._ml_bg_tex != null:
		ui._ml_bg_tex.texture = map_def.load_preview_texture() if map_def != null else null
	if ui._ml_title_lbl != null:
		ui._ml_title_lbl.text = map_def.display_name if map_def != null else "影  刃"
	if ui._ml_sub_lbl != null:
		var m_sub: String = map_def.subtitle if map_def != null else "SHADOW BLADE"
		ui._ml_sub_lbl.text = "%s  ·  %s" % [m_sub, mode_label]
	if ui._ml_tip_lbl != null:
		var tips: Array[String] = [
			"提示：一击毙命，左键迎锋挥刀可完美斩反敌镖，E 键出手可磕落来镖",
			"提示：点按 Q 键即可零长按自动聚力释放专属蓄力技（右键突进 / 左键 / E / 再按 Q 均可随时取消）",
			"提示：草丛与花丛可隐匿身形，出手或冲刺将瞬间破隐",
			"提示：同阵营队友共享实时视野，合理包抄可封锁敌方退路",
			"提示：落地飞镖整回合持久留存，空弹时可沿金标迅速回收",
		]
		ui._ml_tip_lbl.text = tips[absi(int(Time.get_ticks_msec() / 137)) % tips.size()]
	update_match_loading(progress, stage_text)
	ui._match_loading_panel.visible = true

func show_menu_return_loading(progress: float, stage_text: String) -> void:
	if ui._match_loading_panel == null:
		return
	if ui._ml_bg_tex != null:
		ui._ml_bg_tex.texture = null
	if ui._ml_title_lbl != null:
		ui._ml_title_lbl.text = "影  刃"
	if ui._ml_sub_lbl != null:
		ui._ml_sub_lbl.text = "残月影流  ·  归返主菜单"
	if ui._ml_tip_lbl != null:
		ui._ml_tip_lbl.text = "正在收刃归庭并释放战场资源…"
	update_match_loading(progress, stage_text)
	ui._match_loading_panel.visible = true

func update_match_loading(progress: float, stage_text: String) -> void:
	var clamped: float = clampf(progress, 0.0, 1.0)
	if ui._ml_progress_bar != null:
		ui._ml_progress_bar.set_progress(clamped)
	if ui._ml_pct_lbl != null:
		ui._ml_pct_lbl.text = "%d%%" % int(round(clamped * 100.0))
	if ui._ml_stage_lbl != null:
		ui._ml_stage_lbl.text = stage_text

func hide_match_loading() -> void:
	if ui._match_loading_panel != null:
		ui._match_loading_panel.visible = false

func _build_pause_panel(root: Control) -> void:
	ui.pause_panel = Control.new()
	ui.pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(ui.pause_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.028, 0.042, 0.62)
	ui.pause_panel.add_child(dim)

	var card_d := ui._create_sumie_card(GameUI.GOLD, 32, 26, 0.94)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -225
	card.offset_right = 225
	card.offset_top = -258
	card.offset_bottom = 258
	ui.pause_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	(card_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 12)
	vb.add_child(hdr)
	var seal := UISumieWidgets.HankoSeal.new()
	seal.custom_minimum_size = Vector2(36, 36)
	seal.set_seal("止", GameUI.VERMILION, 19, false)
	hdr.add_child(seal)
	ui._pause_title_lbl = ui._make_label("决斗暂停", 32, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	hdr.add_child(ui._pause_title_lbl)

	vb.add_child(UISumieWidgets.InkDivider.new())

	var btn_resume := ui._make_button("继续战斗  (Esc)", GameUI.CYAN, 320, 46, 18, true)
	btn_resume.pressed.connect(func() -> void: ui.resume_requested.emit())
	vb.add_child(btn_resume)

	ui._pause_btn_restart_round = ui._make_button("重开本回合", GameUI.GOLD, 320, 42, 16)
	ui._pause_btn_restart_round.pressed.connect(func() -> void: ui.restart_round_requested.emit())
	vb.add_child(ui._pause_btn_restart_round)

	ui._pause_btn_restart = ui._make_button("重新开始整场", GameUI.GOLD, 320, 42, 16)
	ui._pause_btn_restart.pressed.connect(func() -> void: ui.restart_match_requested.emit())
	vb.add_child(ui._pause_btn_restart)

	ui._pause_btn_change_loadout = ui._make_button("换镖 / 更换配置", GameUI.CYAN, 320, 42, 16)
	ui._pause_btn_change_loadout.pressed.connect(func() -> void: ui.return_to_lobby_requested.emit(GameUI.LOBBY_STEP_TEAM))
	vb.add_child(ui._pause_btn_change_loadout)

	ui._pause_btn_q_retry = ui._make_button("重玩当前小节", GameUI.GOLD, 320, 42, 16)
	ui._pause_btn_q_retry.visible = false
	ui._pause_btn_q_retry.pressed.connect(func() -> void: ui.quest_retry_step_requested.emit())
	vb.add_child(ui._pause_btn_q_retry)

	ui._pause_btn_q_skip = ui._make_button("跳过当前演练", Color(0.84, 0.72, 0.44), 320, 40, 15)
	ui._pause_btn_q_skip.visible = false
	ui._pause_btn_q_skip.pressed.connect(func() -> void: ui.quest_skip_step_requested.emit())
	vb.add_child(ui._pause_btn_q_skip)

	ui._pause_btn_q_hub = ui._make_button("返回试炼卷轴", GameUI.CYAN, 320, 40, 15)
	ui._pause_btn_q_hub.visible = false
	ui._pause_btn_q_hub.pressed.connect(func() -> void: ui.quest_exit_hub_requested.emit())
	vb.add_child(ui._pause_btn_q_hub)

	var btn_codex := ui._make_button("影流秘卷（招式与镖谱）", GameUI.GOLD, 320, 44, 17)
	btn_codex.pressed.connect(func() -> void:
		ui._controls_return_target = ui.pause_panel
		ui.pause_panel.visible = false
		if ui.controls_panel is NinjaScrollCodex:
			(ui.controls_panel as NinjaScrollCodex).open_to_weapon(ui.selected_player_weapon, true)
		else:
			open_controls_codex(ui.pause_panel)
	)
	vb.add_child(btn_codex)

	var btn_set := ui._make_button("系统设置", GameUI.GOLD, 320, 44, 17)
	btn_set.pressed.connect(func() -> void:
		ui._settings_return_target = ui.pause_panel
		ui.pause_panel.visible = false
		_sync_settings_widgets()
		ui.settings_panel.visible = true
		ui._animate_panel_in(ui.settings_panel)
	)
	vb.add_child(btn_set)

	var btn_menu := ui._make_button("返回主菜单", GameUI.MIST_GRAY, 320, 44, 17)
	btn_menu.pressed.connect(func() -> void: ui.return_to_menu_requested.emit())
	vb.add_child(btn_menu)

	var btn_quit := ui._make_button("退出游戏", GameUI.VERMILION, 320, 44, 17)
	btn_quit.pressed.connect(func() -> void: ui.quit_requested.emit())
	vb.add_child(btn_quit)

func show_pause(visible_flag: bool, in_quest_mode: bool = false, in_training_mode: bool = false) -> void:
	ui.pause_panel.visible = visible_flag
	if visible_flag:
		ui._set_combat_cursor_hidden(false)
		if ui._hud_crosshair != null:
			ui._hud_crosshair.visible = false
		if ui._pause_title_lbl != null:
			if in_quest_mode:
				ui._pause_title_lbl.text = "试炼暂停"
			elif in_training_mode:
				ui._pause_title_lbl.text = "演武暂停"
			else:
				ui._pause_title_lbl.text = "决斗暂停"
		if ui._pause_btn_restart_round != null:
			ui._pause_btn_restart_round.visible = (not in_quest_mode) and (not in_training_mode)
		if ui._pause_btn_restart != null:
			ui._pause_btn_restart.visible = not in_quest_mode
			ui._pause_btn_restart.text = "重置演武场" if in_training_mode else "重新开始整场"
		if ui._pause_btn_change_loadout != null:
			ui._pause_btn_change_loadout.visible = (not in_quest_mode) and (not in_training_mode)
		if ui._pause_btn_q_retry != null:
			ui._pause_btn_q_retry.visible = in_quest_mode
		if ui._pause_btn_q_skip != null:
			ui._pause_btn_q_skip.visible = in_quest_mode
		if ui._pause_btn_q_hub != null:
			ui._pause_btn_q_hub.visible = in_quest_mode
		ui._animate_panel_in(ui.pause_panel)
	else:
		ui.settings_panel.visible = false
		ui.controls_panel.visible = false
		if ui._keybind_panel != null:
			ui._keybind_panel.visible = false
		ui._rebinding_action = ""


# ==============================================================================
# CAREER STATS & ACHIEVEMENTS PANEL ("忍道生涯 · 战绩与篆印成就")
# ==============================================================================
func _build_career_panel(root: Control) -> void:
	ui.career_panel = Control.new()
	ui.career_panel.name = "CareerStatsPanel"
	ui.career_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.career_panel.visible = false
	root.add_child(ui.career_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.025, 0.04, 0.72)
	ui.career_panel.add_child(dim)

	var card_d := ui._create_sumie_card(GameUI.GOLD, 28, 22, 0.94)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -480
	card.offset_right = 480
	card.offset_top = -315
	card.offset_bottom = 315
	ui.career_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	(card_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	var seal := UISumieWidgets.HankoSeal.new()
	seal.custom_minimum_size = Vector2(36, 36)
	seal.set_seal("录", GameUI.VERMILION, 18, false)
	hdr.add_child(seal)
	var title_l := ui._make_label("忍道生涯 · 战绩与篆印成就", 26, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true, true)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_l)
	var btn_close := ui._make_button("返回主菜单", GameUI.GOLD, 136, 36, 14, false)
	btn_close.pressed.connect(func() -> void:
		ui.career_panel.visible = false
		ui.main_menu_panel.visible = true
		ui._animate_panel_in(ui.main_menu_panel)
	)
	hdr.add_child(btn_close)
	vb.add_child(hdr)

	var div := UISumieWidgets.InkDivider.new()
	div.accent_color = GameUI.GOLD
	div.custom_minimum_size = Vector2(0, 8)
	vb.add_child(div)

	ui._career_summary_row = HBoxContainer.new()
	ui._career_summary_row.add_theme_constant_override("separation", 10)
	vb.add_child(ui._career_summary_row)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	vb.add_child(body)

	# Left column: Top Weapons & Map Wins
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(280, 0)
	left_col.add_theme_constant_override("separation", 8)
	body.add_child(left_col)
	left_col.add_child(ui._make_label("常用致命忍具 TOP 5", 15, GameUI.CYAN, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._career_weapons_box = VBoxContainer.new()
	ui._career_weapons_box.add_theme_constant_override("separation", 6)
	left_col.add_child(ui._career_weapons_box)

	# Right column: 10 Sumi-e Achievement Seals Grid (2x5)
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	body.add_child(right_col)
	right_col.add_child(ui._make_label("忍道篆印成就（10 项）", 15, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(sc)
	ui._career_ach_grid = GridContainer.new()
	ui._career_ach_grid.columns = 2
	ui._career_ach_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._career_ach_grid.add_theme_constant_override("h_separation", 10)
	ui._career_ach_grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(ui._career_ach_grid)

func show_career_panel() -> void:
	CareerStats.ensure_loaded()
	ui._hide_all()
	# Rebuild 4 summary stat tiles
	for ch in ui._career_summary_row.get_children():
		ch.queue_free()
	var tiles: Array[Dictionary] = [
		{"k": "正式战绩", "v": "%d胜 / %d场 (%.0f%%)" % [CareerStats.matches_won, CareerStats.matches_played, CareerStats.get_win_rate_pct()], "c": GameUI.CYAN},
		{"k": "总斩杀 / 阵亡", "v": "%d 杀  /  %d 亡" % [CareerStats.total_kills, CareerStats.total_deaths], "c": GameUI.VERMILION},
		{"k": "完美斩反", "v": "%d 次" % CareerStats.perfect_parries, "c": UISumieArt.GOLD_BRIGHT},
		{"k": "最高连斩 / 零封", "v": "%d 连斩  ·  %d 零封" % [CareerStats.best_kill_streak, CareerStats.flawless_matches], "c": GameUI.GOLD},
	]
	for t: Dictionary in tiles:
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.075, 0.10, 0.85)
		sb.border_color = (t["c"] as Color) * Color(1, 1, 1, 0.55)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 10; sb.content_margin_right = 10
		sb.content_margin_top = 8; sb.content_margin_bottom = 8
		pc.add_theme_stylebox_override("panel", sb)
		var tvb := VBoxContainer.new()
		tvb.add_theme_constant_override("separation", 2)
		tvb.add_child(ui._make_label(String(t["k"]), 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT))
		tvb.add_child(ui._make_label(String(t["v"]), 17, t["c"], HORIZONTAL_ALIGNMENT_LEFT, true))
		pc.add_child(tvb)
		ui._career_summary_row.add_child(pc)

	# Rebuild top weapons list
	for ch2 in ui._career_weapons_box.get_children():
		ch2.queue_free()
	var top_w: Array[Dictionary] = CareerStats.get_top_weapons(5)
	if top_w.is_empty():
		ui._career_weapons_box.add_child(ui._make_label("尚未留下正式对决记录，拔刀出阵即可累积忍道生涯。", 13, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT))
	else:
		for wi in range(top_w.size()):
			var wd: Dictionary = top_w[wi]
			var wname: String = CombatTypes.weapon_display_name(wd["weapon_id"])
			var row_l := ui._make_label("#%d  %s  —  %d 斩 / %d 胜" % [wi + 1, wname, int(wd["kills"]), int(wd["wins"])], 14, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, wi == 0)
			ui._career_weapons_box.add_child(row_l)

	# Rebuild 10 achievements grid
	for ch3 in ui._career_ach_grid.get_children():
		ch3.queue_free()
	for ach: Dictionary in CareerStats.ACHIEVEMENTS:
		var unlocked: bool = CareerStats.is_achievement_unlocked(ach["id"])
		var apc := PanelContainer.new()
		apc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var asb := StyleBoxFlat.new()
		asb.bg_color = Color(0.10, 0.085, 0.06, 0.88) if unlocked else Color(0.05, 0.058, 0.075, 0.72)
		asb.border_color = UISumieArt.GOLD_BRIGHT if unlocked else Color(0.28, 0.32, 0.38, 0.45)
		asb.set_border_width_all(1)
		asb.set_corner_radius_all(4)
		asb.content_margin_left = 10; asb.content_margin_right = 10
		asb.content_margin_top = 7; asb.content_margin_bottom = 7
		apc.add_theme_stylebox_override("panel", asb)
		var ahb := HBoxContainer.new()
		ahb.add_theme_constant_override("separation", 10)
		var aseal := UISumieWidgets.HankoSeal.new()
		aseal.custom_minimum_size = Vector2(32, 32)
		aseal.set_seal(String(ach["seal"]), GameUI.VERMILION if unlocked else Color(0.26, 0.28, 0.32, 0.7), 15, false)
		ahb.add_child(aseal)
		var avb := VBoxContainer.new()
		avb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		avb.add_theme_constant_override("separation", 2)
		var prog: Dictionary = CareerStats.get_achievement_progress(ach["id"])
		var cur_p: int = int(prog.get("current", 0))
		var tgt_p: int = maxi(1, int(prog.get("target", 1)))
		var ttl_s: String = String(ach["title"]) + ("  [已达成]" if unlocked else "  [%d / %d]" % [cur_p, tgt_p])
		avb.add_child(ui._make_label(ttl_s, 14, UISumieArt.GOLD_BRIGHT if unlocked else GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, unlocked))
		var d_lbl := ui._make_label(String(ach["desc"]), 12, GameUI.PAPER_WHITE if unlocked else UISumieArt.MIST_DIM, HORIZONTAL_ALIGNMENT_LEFT)
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		avb.add_child(d_lbl)
		if not unlocked and tgt_p > 1:
			var pb := ProgressBar.new()
			pb.min_value = 0.0
			pb.max_value = float(tgt_p)
			pb.value = float(cur_p)
			pb.show_percentage = false
			pb.custom_minimum_size = Vector2(0, 5)
			avb.add_child(pb)
		ahb.add_child(avb)
		apc.add_child(ahb)
		ui._career_ach_grid.add_child(apc)

	ui.career_panel.visible = true
	ui._animate_panel_in(ui.career_panel)

# ==============================================================================
# CUSTOM KEYBIND & GAMEPAD MODAL ("键位自定义 / 双摇杆手柄")
# ==============================================================================
func _build_keybind_modal(root: Control) -> void:
	ui._keybind_panel = Control.new()
	ui._keybind_panel.name = "KeybindModal"
	ui._keybind_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._keybind_panel.visible = false
	root.add_child(ui._keybind_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.02, 0.032, 0.76)
	ui._keybind_panel.add_child(dim)

	var card_d := ui._create_sumie_card(GameUI.CYAN, 26, 20, 0.95)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -360
	card.offset_right = 360
	card.offset_top = -270
	card.offset_bottom = 270
	ui._keybind_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	(card_d["content"] as MarginContainer).add_child(vb)

	vb.add_child(ui._make_label("键位自定义 · 原生双摇杆手柄支持", 22, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true, true))
	ui._keybind_hint_lbl = ui._make_label("点击任意动作按钮后按下新键盘/鼠标键即可改键（Esc 取消）", 13, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_CENTER)
	vb.add_child(ui._keybind_hint_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)

	ui._keybind_buttons.clear()
	for item: Dictionary in AppSettings.REBINDABLE_ACTIONS:
		var act: String = String(item["action"])
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 8)
		var lbl := ui._make_label(String(item["label"]), 14, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var btn := ui._make_button(AppSettings.get_binding_display_name(act), GameUI.GOLD, 118, 34, 13, false)
		btn.pressed.connect(func() -> void:
			ui._rebinding_action = act
			_refresh_keybind_buttons()
		)
		row.add_child(btn)
		ui._keybind_buttons[act] = btn
		grid.add_child(row)

	var pad_lbl := ui._make_label("手柄原生映射：左摇杆 移动  |  右摇杆 360°瞄准  |  RB/X 挥刀斩反  |  LB/A 突进  |  RT/B 普镖  |  LT/Y 聚力飞钩", 12, GameUI.CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	pad_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(pad_lbl)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)

	var frow := HBoxContainer.new()
	frow.alignment = BoxContainer.ALIGNMENT_CENTER
	frow.add_theme_constant_override("separation", 14)
	var btn_reset := ui._make_button("恢复默认键位", GameUI.VERMILION, 174, 38, 14, false)
	btn_reset.pressed.connect(func() -> void:
		if not ui._keybind_reset_armed:
			ui._keybind_reset_armed = true
			btn_reset.text = "再次点击确认重置"
			return
		ui._keybind_reset_armed = false
		btn_reset.text = "恢复默认键位"
		ui._rebinding_action = ""
		AppSettings.reset_key_bindings()
		AppSettings.save_settings()
		_refresh_keybind_buttons()
	)
	frow.add_child(btn_reset)
	var btn_done := ui._make_button("完成返回设置", GameUI.GOLD, 160, 38, 14, true)
	btn_done.pressed.connect(func() -> void:
		ui._keybind_reset_armed = false
		btn_reset.text = "恢复默认键位"
		ui._rebinding_action = ""
		ui._keybind_panel.visible = false
	)
	frow.add_child(btn_done)
	vb.add_child(frow)

func open_keybind_modal() -> void:
	ui._rebinding_action = ""
	_refresh_keybind_buttons()
	ui._keybind_panel.visible = true
	ui._animate_panel_in(ui._keybind_panel)

func _refresh_keybind_buttons() -> void:
	for act: String in ui._keybind_buttons.keys():
		var b: Button = ui._keybind_buttons[act]
		if is_instance_valid(b):
			if ui._rebinding_action == act:
				b.text = "请按键..."
				ui._apply_toggle_style(b, true, GameUI.VERMILION, 8, 4)
			else:
				b.text = AppSettings.get_binding_display_name(act)
				ui._apply_toggle_style(b, false, GameUI.GOLD, 8, 4)
	if ui._keybind_hint_lbl != null:
		if ui._rebinding_action.is_empty():
			ui._keybind_hint_lbl.text = "点击任意动作按钮后按下新键盘/鼠标键即可改键（Esc 取消）"
		else:
			ui._keybind_hint_lbl.text = "正在等待新按键输入（按 Esc 取消）..."

# ==============================================================================
# 2.5s SLOW-MOTION KILL REPLAY TOP FILMSTRIP BANNER
# ==============================================================================
func _build_replay_banner(root: Control) -> void:
	ui._replay_banner = PanelContainer.new()
	ui._replay_banner.name = "KillReplayBanner"
	ui._replay_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui._replay_banner.offset_left = -260
	ui._replay_banner.offset_right = 260
	ui._replay_banner.offset_top = 18
	ui._replay_banner.offset_bottom = 74
	ui._replay_banner.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.025, 0.03, 0.90)
	sb.border_color = GameUI.VERMILION
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 14; sb.content_margin_right = 14
	sb.content_margin_top = 6; sb.content_margin_bottom = 6
	ui._replay_banner.add_theme_stylebox_override("panel", sb)
	root.add_child(ui._replay_banner)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	ui._replay_title_lbl = ui._make_label("● 绝杀回看 · 0.55× 慢镜   （Q 切换 0.35×/0.55× · R/空格/鼠标退出）", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	vb.add_child(ui._replay_title_lbl)
	ui._replay_progress_bar = ProgressBar.new()
	ui._replay_progress_bar.min_value = 0.0
	ui._replay_progress_bar.max_value = 1.0
	ui._replay_progress_bar.show_percentage = false
	ui._replay_progress_bar.custom_minimum_size = Vector2(0, 6)
	vb.add_child(ui._replay_progress_bar)
	ui._replay_banner.add_child(vb)

func set_replay_banner_visible(vis: bool, progress: float = 0.0, speed_scale: float = 0.55, is_paused: bool = false, frame_idx: int = 0, frame_total: int = 0) -> void:
	if ui._replay_banner != null:
		ui._replay_banner.visible = vis
	if ui._replay_title_lbl != null:
		if is_paused:
			ui._replay_title_lbl.text = "❚❚ 绝杀回看 · 已暂停 [%d/%d 帧]   （空格继续 · ←/→ 逐帧 · Q 变速 · R/Esc 退出）" % [frame_idx, maxi(1, frame_total)]
		else:
			ui._replay_title_lbl.text = "● 绝杀回看 · %.2f× 慢镜   （空格暂停 · ←/→ 逐帧 · Q 变速 · R/Esc 退出）" % speed_scale
	if ui._replay_progress_bar != null:
		ui._replay_progress_bar.value = clampf(progress, 0.0, 1.0)
	if vis:
		if ui.match_result_panel != null and ui.match_result_panel.visible:
			ui._replay_return_to_match_result = true
			ui.match_result_panel.visible = false
		if ui.round_result_panel != null and ui.round_result_panel.visible:
			ui._replay_return_to_match_result = false
			ui.round_result_panel.visible = false
	else:
		if ui._replay_return_to_match_result and ui.match_result_panel != null:
			ui.match_result_panel.visible = true
			ui._replay_return_to_match_result = false
		elif ui.round_result_panel != null and ui.hud_root != null and ui.hud_root.visible:
			ui.round_result_panel.visible = true
