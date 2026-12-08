class_name UIHudModule
extends RefCounted

## Combat HUD, status chips, kill feed, training dojo panel, scoreboard & announcements.

var ui: GameUI

func _init(p_ui: GameUI) -> void:
	ui = p_ui

func _build_hud(root: Control) -> void:
	ui.hud_root = Control.new()
	ui.hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ui.hud_root)

	# 1. Top Duel Scoreboard Crest (Player Cyan Wing | Crescent Moon Timer Dial | AI Vermilion Wing)
	ui._hud_top_wrap = Control.new()
	var top_wrap: Control = ui._hud_top_wrap
	top_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_wrap.offset_left = -310
	top_wrap.offset_right = 310
	top_wrap.offset_top = 10
	top_wrap.offset_bottom = 96
	top_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.hud_root.add_child(top_wrap)

	# Left & Right wing plates behind the central Moon Dial
	var wing_bar := PanelContainer.new()
	ui._hud_wing_bar = wing_bar
	wing_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	wing_bar.offset_left = -296
	wing_bar.offset_right = 296
	wing_bar.offset_top = 12
	wing_bar.offset_bottom = 58
	wing_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wing_bar.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.055, 0.068, 0.092, 0.84), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.45), 14, 4, 1, 1, 2))
	top_wrap.add_child(wing_bar)

	var wing_row := HBoxContainer.new()
	wing_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wing_row.add_theme_constant_override("separation", 10)
	wing_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wing_bar.add_child(wing_row)

	# Player wing (Left)
	var p_edge := ColorRect.new()
	p_edge.custom_minimum_size = Vector2(4, 28)
	p_edge.color = UISumieArt.CYAN_BRIGHT
	p_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wing_row.add_child(p_edge)

	var p_name_box := VBoxContainer.new()
	p_name_box.add_theme_constant_override("separation", 0)
	p_name_box.alignment = BoxContainer.ALIGNMENT_CENTER
	p_name_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wing_row.add_child(p_name_box)

	ui._hud_p_name_lbl = ui._make_label("无名之影", 17, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._hud_p_name_lbl.custom_minimum_size = Vector2(92, 0)
	ui._hud_p_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_name_box.add_child(ui._hud_p_name_lbl)

	ui._hud_p_gear_lbl = ui._make_label("", 10, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, false)
	ui._hud_p_gear_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_p_gear_lbl.visible = false
	p_name_box.add_child(ui._hud_p_gear_lbl)

	ui._hud_p_alive_lbl = ui._make_label("存活 2/2", 12, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._hud_p_alive_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_p_alive_lbl.visible = false
	wing_row.add_child(ui._hud_p_alive_lbl)

	ui._hud_p_pips = UISumieWidgets.ScoreMagatamaRow.new()
	ui._hud_p_pips.accent_color = UISumieArt.CYAN_BRIGHT
	ui._hud_p_pips.align_right = true
	ui._hud_p_pips.custom_minimum_size = Vector2(96, 26)
	wing_row.add_child(ui._hud_p_pips)

	# Center spacer for Moon Timer Dial
	var dial_gap := Control.new()
	dial_gap.custom_minimum_size = Vector2(102, 10)
	dial_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wing_row.add_child(dial_gap)

	# AI wing (Right)
	ui._hud_a_pips = UISumieWidgets.ScoreMagatamaRow.new()
	ui._hud_a_pips.accent_color = UISumieArt.VERMILION_BRIGHT
	ui._hud_a_pips.align_right = false
	ui._hud_a_pips.custom_minimum_size = Vector2(96, 26)
	wing_row.add_child(ui._hud_a_pips)

	ui._hud_a_alive_lbl = ui._make_label("存活 2/2", 12, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	ui._hud_a_alive_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_a_alive_lbl.visible = false
	wing_row.add_child(ui._hud_a_alive_lbl)

	var a_name_box := VBoxContainer.new()
	a_name_box.add_theme_constant_override("separation", 0)
	a_name_box.alignment = BoxContainer.ALIGNMENT_CENTER
	a_name_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wing_row.add_child(a_name_box)

	ui._hud_a_name_lbl = ui._make_label("赤牙", 17, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	ui._hud_a_name_lbl.custom_minimum_size = Vector2(92, 0)
	ui._hud_a_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a_name_box.add_child(ui._hud_a_name_lbl)

	ui._hud_a_gear_lbl = ui._make_label("", 10, UISumieArt.VERMILION_BRIGHT.lightened(0.22), HORIZONTAL_ALIGNMENT_RIGHT, false)
	ui._hud_a_gear_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_a_gear_lbl.visible = false
	a_name_box.add_child(ui._hud_a_gear_lbl)

	var a_edge := ColorRect.new()
	a_edge.custom_minimum_size = Vector2(4, 28)
	a_edge.color = UISumieArt.VERMILION_BRIGHT
	a_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wing_row.add_child(a_edge)

	# Central Moon Timer Dial overlaid cleanly on center
	ui._hud_timer_dial = UISumieWidgets.MoonTimerDial.new()
	ui._hud_timer_dial.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui._hud_timer_dial.offset_left = -46
	ui._hud_timer_dial.offset_right = 46
	ui._hud_timer_dial.offset_top = 4
	ui._hud_timer_dial.offset_bottom = 66
	top_wrap.add_child(ui._hud_timer_dial)

	var round_pill := PanelContainer.new()
	round_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	round_pill.offset_left = -108
	round_pill.offset_right = 108
	round_pill.offset_top = 67
	round_pill.offset_bottom = 89
	round_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	round_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.045, 0.055, 0.078, 0.84), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.35), 10, 1, 1, 1, 2))
	top_wrap.add_child(round_pill)

	ui._hud_round_sub = ui._make_label("第 1 / 7 回合 · 先胜 3 局", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._hud_round_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	round_pill.add_child(ui._hud_round_sub)

	# Multi-Faction / Large-Scale Compact Overview Bar (Always shows My Side + Leader + Remaining + Expand Button!)
	ui._hud_multi_strip = PanelContainer.new()
	ui._hud_multi_strip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui._hud_multi_strip.offset_left = -380
	ui._hud_multi_strip.offset_right = 380
	ui._hud_multi_strip.offset_top = 92
	ui._hud_multi_strip.offset_bottom = 122
	ui._hud_multi_strip.mouse_filter = Control.MOUSE_FILTER_PASS
	ui._hud_multi_strip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	ui._hud_multi_strip.visible = false
	ui.hud_root.add_child(ui._hud_multi_strip)
	ui._hud_multi_strip_row = HBoxContainer.new()
	ui._hud_multi_strip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ui._hud_multi_strip_row.add_theme_constant_override("separation", 6)
	ui._hud_multi_strip_row.mouse_filter = Control.MOUSE_FILTER_PASS
	ui._hud_multi_strip.add_child(ui._hud_multi_strip_row)

	# Expandable Full Scoreboard Drawer (Tab or Click -> shows ALL factions / FFA seats cleanly!)
	var fs_card := ui._create_sumie_card(GameUI.GOLD, 12, 10, 0.94)
	ui._hud_full_scoreboard_panel = fs_card["frame"]
	ui._hud_full_scoreboard_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui._hud_full_scoreboard_panel.offset_left = -240
	ui._hud_full_scoreboard_panel.offset_right = 240
	ui._hud_full_scoreboard_panel.offset_top = 128
	ui._hud_full_scoreboard_panel.offset_bottom = 420
	ui._hud_full_scoreboard_panel.visible = false
	ui.hud_root.add_child(ui._hud_full_scoreboard_panel)
	var fs_vb := VBoxContainer.new()
	fs_vb.add_theme_constant_override("separation", 6)
	(fs_card["content"] as MarginContainer).add_child(fs_vb)
	var fs_hdr := HBoxContainer.new()
	fs_vb.add_child(fs_hdr)
	var fs_ttl := ui._make_label("全场战局总览（按胜分与存活排序）", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	fs_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fs_hdr.add_child(fs_ttl)
	var fs_close := ui._make_button("✕", GameUI.MIST_GRAY, 26, 22, 11)
	fs_close.pressed.connect(func() -> void: set_full_scoreboard_open(false))
	fs_hdr.add_child(fs_close)
	var fs_scroll := ScrollContainer.new()
	fs_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fs_vb.add_child(fs_scroll)
	ui._hud_full_scoreboard_list = VBoxContainer.new()
	ui._hud_full_scoreboard_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._hud_full_scoreboard_list.add_theme_constant_override("separation", 4)
	fs_scroll.add_child(ui._hud_full_scoreboard_list)

	# Top-Right Compact Sumi-e Kill Feed (max 3 entries, multi-actor battles)
	ui._hud_kill_feed_box = VBoxContainer.new()
	ui._hud_kill_feed_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ui._hud_kill_feed_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui._hud_kill_feed_box.offset_left = -340
	ui._hud_kill_feed_box.offset_right = -18
	ui._hud_kill_feed_box.offset_top = 18
	ui._hud_kill_feed_box.offset_bottom = 140
	ui._hud_kill_feed_box.add_theme_constant_override("separation", 5)
	ui._hud_kill_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.hud_root.add_child(ui._hud_kill_feed_box)

	# Spectator Fast-Forward Dock (replaces player ammo/stamina dock if player falls early in multi-actor round)
	ui._hud_spectator_pill = PanelContainer.new()
	ui._hud_spectator_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui._hud_spectator_pill.offset_left = -280
	ui._hud_spectator_pill.offset_right = 280
	ui._hud_spectator_pill.offset_top = -62
	ui._hud_spectator_pill.offset_bottom = -20
	ui._hud_spectator_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_spectator_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.05, 0.065, 0.09, 0.90), GameUI.GOLD, 16, 6, 1, 4, 2))
	ui._hud_spectator_pill.visible = false
	ui.hud_root.add_child(ui._hud_spectator_pill)
	ui._hud_spectator_lbl = ui._make_label("观战中 · 按 右键 切换 2× 观战加速", 14, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._hud_spectator_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_spectator_pill.add_child(ui._hud_spectator_lbl)

	# Dynamic Altar / Canyon Wind Event Pill
	ui._hud_event_pill = PanelContainer.new()
	ui._hud_event_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui._hud_event_pill.offset_left = -250
	ui._hud_event_pill.offset_right = 250
	ui._hud_event_pill.offset_top = 94
	ui._hud_event_pill.offset_bottom = 126
	ui._hud_event_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_event_pill.visible = false
	ui.hud_root.add_child(ui._hud_event_pill)
	ui._hud_event_lbl = ui._make_label("", 14, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._hud_event_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_event_pill.add_child(ui._hud_event_lbl)

	# Arena Relic Announcement Scroll Pill
	ui._hud_item_pill = PanelContainer.new()
	ui._hud_item_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui._hud_item_pill.offset_left = -330
	ui._hud_item_pill.offset_right = 330
	ui._hud_item_pill.offset_top = 130
	ui._hud_item_pill.offset_bottom = 166
	ui._hud_item_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_item_pill.visible = false
	ui.hud_root.add_child(ui._hud_item_pill)
	ui._hud_item_lbl = ui._make_label("", 15, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._hud_item_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_item_pill.add_child(ui._hud_item_lbl)

	# Arena Kill-Streak Announcer Calligraphy Banner (First Blood / Double Kill / Triple Kill / ...)
	ui._hud_streak_wrap = Control.new()
	ui._hud_streak_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ui._hud_streak_wrap.offset_left = -280
	ui._hud_streak_wrap.offset_right = 280
	ui._hud_streak_wrap.offset_top = 104
	ui._hud_streak_wrap.offset_bottom = 178
	ui._hud_streak_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_streak_wrap.visible = false
	ui.hud_root.add_child(ui._hud_streak_wrap)

	ui._hud_streak_bg = ColorRect.new()
	ui._hud_streak_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._hud_streak_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_streak_bg.color = Color(0.04, 0.045, 0.068, 0.94)
	var st_mat := UISumieArt.make_ink_material(2, Color(0.06, 0.045, 0.055, 0.94), Color(0.025, 0.028, 0.042, 0.95), GameUI.VERMILION, 0.05)
	if st_mat != null:
		ui._hud_streak_bg.material = st_mat
	ui._hud_streak_wrap.add_child(ui._hud_streak_bg)

	var st_vb := VBoxContainer.new()
	st_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	st_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	st_vb.add_theme_constant_override("separation", 2)
	st_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_streak_wrap.add_child(st_vb)

	ui._hud_streak_cn_lbl = ui._make_label("一血 · 初斩破阵", 28, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	ui._hud_streak_cn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_vb.add_child(ui._hud_streak_cn_lbl)

	ui._hud_streak_en_lbl = ui._make_label("✦  FIRST BLOOD  ✦", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._hud_streak_en_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_vb.add_child(ui._hud_streak_en_lbl)

	# 2. Full-Width Sumi-e Slash Banner for Ready Countdown
	ui._hud_ready_wrap = Control.new()
	ui._hud_ready_wrap.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	ui._hud_ready_wrap.offset_top = -68
	ui._hud_ready_wrap.offset_bottom = 68
	ui._hud_ready_wrap.anchor_top = 0.25
	ui._hud_ready_wrap.anchor_bottom = 0.25
	ui._hud_ready_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_ready_wrap.visible = false
	ui.hud_root.add_child(ui._hud_ready_wrap)

	ui._hud_ready_bg = ColorRect.new()
	ui._hud_ready_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._hud_ready_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_ready_bg.color = Color(0.05, 0.06, 0.085, 0.88)
	var r_mat := UISumieArt.make_ink_material(2, Color(0.06, 0.075, 0.105, 0.90), Color(0.03, 0.038, 0.055, 0.92), GameUI.GOLD, 0.04)
	if r_mat != null:
		ui._hud_ready_bg.material = r_mat
	ui._hud_ready_wrap.add_child(ui._hud_ready_bg)

	var ready_vb := VBoxContainer.new()
	ready_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	ready_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	ready_vb.add_theme_constant_override("separation", 6)
	ready_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_ready_wrap.add_child(ready_vb)

	ui._hud_ready_title = ui._make_label("拔刀对峙", 36, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	ui._hud_ready_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ready_vb.add_child(ui._hud_ready_title)

	ui._hud_ready_builds = ui._make_label("", 14, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._hud_ready_builds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ready_vb.add_child(ui._hud_ready_builds)

	# 3. Non-obstructive Transient Alert above bottom dock (and 4-slot weapon strip)
	ui._hud_alert_pill = PanelContainer.new()
	ui._hud_alert_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui._hud_alert_pill.offset_left = -190
	ui._hud_alert_pill.offset_right = 190
	ui._hud_alert_pill.offset_top = -192
	ui._hud_alert_pill.offset_bottom = -160
	ui._hud_alert_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_alert_pill.visible = false
	ui.hud_root.add_child(ui._hud_alert_pill)
	ui._hud_alert_lbl = ui._make_label("", 15, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._hud_alert_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_alert_pill.add_child(ui._hud_alert_lbl)

	# 3.5 Compact 4-Slot Multi-Shuriken Quick-Switch Strip (1 / 2 / 3 / 4, auto-shown when >1 weapon equipped)
	ui._hud_weapon_strip = HBoxContainer.new()
	ui._hud_weapon_strip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui._hud_weapon_strip.offset_left = -268
	ui._hud_weapon_strip.offset_right = 268
	ui._hud_weapon_strip.offset_top = -154
	ui._hud_weapon_strip.offset_bottom = -122
	ui._hud_weapon_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	ui._hud_weapon_strip.add_theme_constant_override("separation", 6)
	ui._hud_weapon_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_weapon_strip.visible = false
	ui.hud_root.add_child(ui._hud_weapon_strip)

	# Slot 0: Always-available Katana ("1 · 忍刀")
	var k_card := PanelContainer.new()
	k_card.custom_minimum_size = Vector2(96, 30)
	k_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k_card.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.08, 0.10, 0.13, 0.92), UISumieArt.GOLD_BRIGHT, 6, 3, 2, 3, 2))
	ui._hud_weapon_strip.add_child(k_card)
	var khb := HBoxContainer.new()
	khb.alignment = BoxContainer.ALIGNMENT_CENTER
	khb.add_theme_constant_override("separation", 5)
	khb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k_card.add_child(khb)
	var k0_lbl := ui._make_label("1", 11, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	k0_lbl.custom_minimum_size = Vector2(14, 0)
	k0_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	khb.add_child(k0_lbl)
	var k0_nm := ui._make_label("忍刀", 11, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	k0_nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k0_nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	khb.add_child(k0_nm)
	var k0_tag := ui._make_label("刀", 11, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	k0_tag.custom_minimum_size = Vector2(18, 0)
	k0_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	khb.add_child(k0_tag)
	ui._hud_katana_slot_card = {
		"panel": k_card,
		"key": k0_lbl,
		"name": k0_nm,
		"tag": k0_tag,
		"style_sig": "",
	}

	ui._hud_weapon_slot_cards.clear()
	for ws_i in range(AppSettings.MAX_WEAPON_SLOTS):
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(98, 30)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.045, 0.058, 0.082, 0.84), Color(GameUI.MIST_GRAY.r, GameUI.MIST_GRAY.g, GameUI.MIST_GRAY.b, 0.35), 6, 3, 1, 2, 2))
		ui._hud_weapon_strip.add_child(card)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 2)
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(cvb)

		var chb := HBoxContainer.new()
		chb.alignment = BoxContainer.ALIGNMENT_CENTER
		chb.add_theme_constant_override("separation", 5)
		chb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(chb)

		var k_lbl := ui._make_label(str(ws_i + 1), 11, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
		k_lbl.custom_minimum_size = Vector2(14, 0)
		k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(k_lbl)

		var w_ic := UISumieWidgets.WeaponGlyphIcon.new()
		w_ic.custom_minimum_size = Vector2(18, 18)
		w_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		w_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(w_ic)

		var nm_lbl := ui._make_label("直线", 11, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(nm_lbl)

		var am_lbl := ui._make_label("6", 11, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
		am_lbl.custom_minimum_size = Vector2(18, 0)
		am_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(am_lbl)

		var rech_bar := ProgressBar.new()
		rech_bar.custom_minimum_size = Vector2(0, 3)
		rech_bar.min_value = 0.0
		rech_bar.max_value = 1.0
		rech_bar.value = 0.0
		rech_bar.show_percentage = false
		rech_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rb_bg := StyleBoxFlat.new()
		rb_bg.bg_color = Color(0.10, 0.12, 0.16, 0.72)
		var rb_fg := StyleBoxFlat.new()
		rb_fg.bg_color = UISumieArt.GOLD_BRIGHT
		rech_bar.add_theme_stylebox_override("background", rb_bg)
		rech_bar.add_theme_stylebox_override("fill", rb_fg)
		rech_bar.visible = false
		cvb.add_child(rech_bar)

		ui._hud_weapon_slot_cards.append({
			"panel": card,
			"key": k_lbl,
			"icon": w_ic,
			"name": nm_lbl,
			"ammo": am_lbl,
			"recharge": rech_bar,
			"style_sig": "",
		})

	# 4. Bottom Action Combat Dock (NO Health Bar! Left: 4 Sumi-e Skill & Cooldown Slots | Right: Weapon/Ammo/Stamina/Status)
	var bot_d := ui._create_sumie_card(GameUI.CYAN, 14, 10, 0.88)
	ui._hud_bot_frame = bot_d["frame"]
	var bot_frame: Control = ui._hud_bot_frame
	bot_frame.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bot_frame.offset_left = -372
	bot_frame.offset_right = 372
	bot_frame.offset_top = -118
	bot_frame.offset_bottom = -12
	bot_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(bot_d["orn"] as UISumieWidgets.SumieCornerOrnament).corner_len = 12.0
	(bot_d["orn"] as UISumieWidgets.SumieCornerOrnament).draw_top_bar = false
	ui.hud_root.add_child(bot_frame)

	var dock_hb := HBoxContainer.new()
	dock_hb.add_theme_constant_override("separation", 12)
	dock_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(bot_d["content"] as MarginContainer).add_child(dock_hb)

	# Left Zone: 4 Bespoke Sumi-e Skill Slots (Melee / Dodge / Normal Throw / Charged Throw)
	var skills_hb := HBoxContainer.new()
	skills_hb.add_theme_constant_override("separation", 7)
	skills_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	skills_hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skills_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_hb.add_child(skills_hb)

	ui._hud_skill_slots.clear()
	var slot_specs: Array[Dictionary] = [
		{"kind": &"melee", "key": "左键", "title": "壹式·斩反", "col": UISumieArt.GOLD_BRIGHT},
		{"kind": &"dodge", "key": "右键", "title": "影步突进", "col": UISumieArt.CYAN_BRIGHT},
		{"kind": &"throw", "key": "E", "title": "普通飞镖", "col": UISumieArt.CYAN_BRIGHT},
		{"kind": &"charge", "key": "Q", "title": "聚力奥义", "col": UISumieArt.VERMILION_BRIGHT},
	]
	for sp_d: Dictionary in slot_specs:
		var slot := UISumieWidgets.SkillSlotWidget.new()
		slot.slot_kind = sp_d["kind"]
		slot.key_text = String(sp_d["key"])
		slot.title_text = String(sp_d["title"])
		slot.accent_color = sp_d["col"]
		slot.custom_minimum_size = Vector2(68, 82)
		skills_hb.add_child(slot)
		ui._hud_skill_slots.append(slot)

	# Subtle Vertical Lacquer Divider between Skill Bar and Resource/Status Zone
	var v_div := ColorRect.new()
	v_div.custom_minimum_size = Vector2(1.5, 74)
	v_div.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v_div.color = Color(UISumieArt.GOLD.r, UISumieArt.GOLD.g, UISumieArt.GOLD.b, 0.32)
	v_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_hb.add_child(v_div)

	# Right Zone: Weapon + Ammo Rack + Tactical Pill + Stamina Blade + Buff Chips / Hint
	var bot_vb := VBoxContainer.new()
	bot_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bot_vb.add_theme_constant_override("separation", 6)
	bot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_hb.add_child(bot_vb)

	# Row 1: Weapon Silhouette + Name | Shuriken Ammo Rack + Count | Tactical Pill
	var top_info := HBoxContainer.new()
	top_info.alignment = BoxContainer.ALIGNMENT_CENTER
	top_info.add_theme_constant_override("separation", 8)
	top_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_vb.add_child(top_info)

	ui._hud_weapon_icon = UISumieWidgets.WeaponGlyphIcon.new()
	ui._hud_weapon_icon.custom_minimum_size = Vector2(24, 24)
	ui._hud_weapon_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_info.add_child(ui._hud_weapon_icon)

	ui._hud_weapon_name = ui._make_label("直线镖", 16, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._hud_weapon_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_info.add_child(ui._hud_weapon_name)

	ui._hud_ammo_rack = UISumieWidgets.AmmoShurikenRack.new()
	ui._hud_ammo_rack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._hud_ammo_rack.custom_minimum_size = Vector2(120, 24)
	top_info.add_child(ui._hud_ammo_rack)

	ui._hud_ammo_num = ui._make_label("6 / 6", 15, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	ui._hud_ammo_num.custom_minimum_size = Vector2(46, 0)
	ui._hud_ammo_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_info.add_child(ui._hud_ammo_num)

	ui._hud_tactical_pill = PanelContainer.new()
	ui._hud_tactical_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_tactical_pill.visible = false
	top_info.add_child(ui._hud_tactical_pill)
	ui._hud_tactical_lbl = ui._make_label("", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._hud_tactical_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_tactical_pill.add_child(ui._hud_tactical_lbl)

	# Row 2: Slanted Stamina Blade + Dodge Notch + Charge Gauge
	ui._hud_stamina_blade = UISumieWidgets.StaminaBladeBar.new()
	ui._hud_stamina_blade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._hud_stamina_blade.custom_minimum_size = Vector2(360, 22)
	bot_vb.add_child(ui._hud_stamina_blade)

	# Row 3: Buff Chips OR subtle control hint (no raw internal English state names!)
	var chips_wrap := Control.new()
	chips_wrap.custom_minimum_size = Vector2(0, 20)
	chips_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_vb.add_child(chips_wrap)

	ui._hud_chips_row = HBoxContainer.new()
	ui._hud_chips_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._hud_chips_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ui._hud_chips_row.add_theme_constant_override("separation", 8)
	ui._hud_chips_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_chips_row.visible = false
	chips_wrap.add_child(ui._hud_chips_row)

	ui._hud_hint_lbl = ui._make_label("WASD 移动   ·   Tab 完整比分   ·   Esc 暂停与秘卷", 12, UISumieArt.MIST_DIM)
	ui._hud_hint_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._hud_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ui._hud_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips_wrap.add_child(ui._hud_hint_lbl)

	# Atmospheric Stealth Vignette Border (soft nocturnal emerald-ink frame when hidden in tall grass/flowers!)
	ui._hud_stealth_vignette = PanelContainer.new()
	ui._hud_stealth_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._hud_stealth_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sv_sb := StyleBoxFlat.new()
	sv_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sv_sb.border_width_left = 10; sv_sb.border_width_right = 10; sv_sb.border_width_top = 10; sv_sb.border_width_bottom = 10
	sv_sb.border_color = Color(0.14, 0.56, 0.50, 0.42)
	sv_sb.shadow_color = Color(0.04, 0.28, 0.26, 0.45)
	sv_sb.shadow_size = 34
	ui._hud_stealth_vignette.add_theme_stylebox_override("panel", sv_sb)
	ui._hud_stealth_vignette.modulate.a = 0.0
	ui._hud_stealth_vignette.visible = false
	ui.hud_root.add_child(ui._hud_stealth_vignette)

	# 5. Tactical Sumi-e Minimap (bottom-right, visible during Fog of War or Large Maps — zero overlap at 720p/1080p!)
	ui._hud_minimap = UISumieWidgets.TacticalMinimap.new()
	ui._hud_minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ui._hud_minimap.offset_left = -182
	ui._hud_minimap.offset_right = -16
	ui._hud_minimap.offset_top = -182
	ui._hud_minimap.offset_bottom = -16
	ui._hud_minimap.visible = false
	ui.hud_root.add_child(ui._hud_minimap)

	# Stealth Brush Status Pill (sits cleanly above bottom dock & weapon strip when concealed in tall grass / flowers!)
	ui._hud_stealth_pill = PanelContainer.new()
	ui._hud_stealth_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ui._hud_stealth_pill.offset_left = -132
	ui._hud_stealth_pill.offset_right = 132
	ui._hud_stealth_pill.offset_top = -188
	ui._hud_stealth_pill.offset_bottom = -162
	ui._hud_stealth_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_stealth_pill.visible = false
	ui._hud_stealth_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.04, 0.12, 0.11, 0.86), Color(0.28, 0.84, 0.72, 0.80), 12, 3, 1, 2, 2))
	ui.hud_root.add_child(ui._hud_stealth_pill)
	ui._hud_stealth_lbl = ui._make_label("潜影隐匿 · 草木蔽形", 13, Color(0.54, 0.96, 0.86, 1.0), HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._hud_stealth_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_stealth_pill.add_child(ui._hud_stealth_lbl)

	# 6. Dynamic Sumi-e Combat Crosshair (top-most layer inside HUD)
	ui._hud_crosshair = UISumieWidgets.InkCrosshair.new()
	ui._hud_crosshair.visible = false
	ui.hud_root.add_child(ui._hud_crosshair)

	ui._hud_offscreen_threats = UISumieWidgets.OffscreenThreatOverlay.new()
	ui._hud_offscreen_threats.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.hud_root.add_child(ui._hud_offscreen_threats)

	# World-space lethal cause-of-death callout floating tag (projected onto impact point!)
	ui._hud_lethal_callout = PanelContainer.new()
	ui._hud_lethal_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_lethal_callout.visible = false
	ui._hud_lethal_callout_lbl = ui._make_label("", 15, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	ui._hud_lethal_callout_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui._hud_lethal_callout.add_child(ui._hud_lethal_callout_lbl)
	ui.hud_root.add_child(ui._hud_lethal_callout)

func update_hud(match_ctrl: MatchController, ai_ctrl: AIController, spectator_ff: bool = false) -> void:
	if match_ctrl == null or match_ctrl.player_actor == null:
		return

	var dt: float = ui._last_hud_delta
	var is_multi: bool = match_ctrl.is_multi_actor_match()
	var all_pids: Array[int] = match_ctrl.get_all_party_ids()
	var show_multi_strip: bool = is_multi and (match_ctrl.is_ffa_mode or all_pids.size() >= 3)
	var hide_duel_top: bool = (match_ctrl.quest_mode_active and not match_ctrl.quest_allow_round_end) or match_ctrl.training_mode_active
	if ui._hud_top_wrap != null:
		ui._hud_top_wrap.visible = not hide_duel_top
	var p_dead_spectate: bool = is_multi and match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE and not match_ctrl.player_actor.is_alive()
	if ui._hud_bot_frame != null:
		ui._hud_bot_frame.visible = (not ui._hud_dock_suppressed) and (not p_dead_spectate)
	if ui._hud_spectator_pill != null:
		ui._hud_spectator_pill.visible = p_dead_spectate
		if p_dead_spectate and ui._hud_spectator_lbl != null:
			var alive_n: int = 0
			for a_s: NinjaController in match_ctrl.actors:
				if a_s != null and a_s.is_alive():
					alive_n += 1
			var spd_txt: String = "2×" if spectator_ff else "1×"
			var k_dodge: String = ui.get_action_hint_name("dodge")
			var k_melee: String = ui.get_action_hint_name("melee")
			var death_prefix: String = ""
			if not match_ctrl.player_round_death_cause.is_empty():
				death_prefix = "【阵亡】%s\n" % match_ctrl.player_round_death_cause
			ui._hud_spectator_pill.offset_top = -82 if not death_prefix.is_empty() else -62
			ui._hud_spectator_lbl.text = "%s观战中 · 尚余 %d 人  |  %s 切视角  ·  %s 倍速(%s)" % [death_prefix, alive_n, k_melee, k_dodge, spd_txt]

	if not hide_duel_top:
		if ui._hud_wing_bar != null:
			ui._hud_wing_bar.visible = not show_multi_strip
		# Stack top-center banners cleanly with zero vertical overlap!
		var top_cursor: float = 128.0 if show_multi_strip else 94.0
		if ui._hud_event_pill != null:
			ui._hud_event_pill.offset_top = top_cursor
			ui._hud_event_pill.offset_bottom = top_cursor + 32.0
			if ui._hud_event_pill.visible:
				top_cursor += 38.0
		if ui._hud_item_pill != null:
			ui._hud_item_pill.offset_top = top_cursor
			ui._hud_item_pill.offset_bottom = top_cursor + 36.0
			if ui._hud_item_pill.visible:
				top_cursor += 42.0
		if ui._hud_streak_wrap != null:
			ui._hud_streak_wrap.offset_top = top_cursor
			ui._hud_streak_wrap.offset_bottom = top_cursor + 74.0
		var max_wins: int = match_ctrl.rounds_to_win_override if match_ctrl.rounds_to_win_override > 0 else match_ctrl.tuning.rounds_to_win
		var max_r: int = match_ctrl.max_rounds_override if match_ctrl.max_rounds_override > 0 else match_ctrl.tuning.max_rounds
		var p_tid: int = match_ctrl.player_actor.team_id if match_ctrl.player_actor != null else 1
		var opp_tid: int = 2
		for pid_chk: int in all_pids:
			if pid_chk != p_tid:
				opp_tid = pid_chk
				break
		if is_multi and not match_ctrl.is_ffa_mode and not show_multi_strip:
			ui._hud_p_pips.set_score(int(match_ctrl.team_scores.get(p_tid, 0)), max_wins)
			ui._hud_a_pips.set_score(int(match_ctrl.team_scores.get(opp_tid, 0)), max_wins)
		else:
			ui._hud_p_pips.set_score(match_ctrl.player_score, max_wins)
			ui._hud_a_pips.set_score(match_ctrl.ai_score, max_wins)
		if ui._hud_p_name_lbl != null:
			if is_multi and not match_ctrl.is_ffa_mode:
				ui._hud_p_name_lbl.text = FactionPalette.get_team_display_with_num(p_tid)
			else:
				ui._hud_p_name_lbl.text = match_ctrl.player_actor.display_name
		if ui._hud_p_gear_lbl != null:
			var show_1v1_gear: bool = (not is_multi) and (not match_ctrl.quest_mode_active)
			ui._hud_p_gear_lbl.visible = show_1v1_gear
			if show_1v1_gear:
				ui._hud_p_gear_lbl.text = LoadoutGear.format_compact_badges(match_ctrl.player_actor.get_gear_ids(), match_ctrl.player_actor.weapon_slots.size())
		if ui._hud_a_name_lbl != null:
			if is_multi and not match_ctrl.is_ffa_mode:
				ui._hud_a_name_lbl.text = FactionPalette.get_team_display_with_num(opp_tid)
			else:
				var opp_name: String = "赤牙"
				if match_ctrl.ai_actor != null:
					opp_name = match_ctrl.ai_actor.display_name
				elif match_ctrl.quest_mode_active:
					for a_q: NinjaController in match_ctrl.actors:
						if a_q != null and a_q.team_id == 2:
							opp_name = a_q.display_name
							break
				ui._hud_a_name_lbl.text = opp_name
		if ui._hud_a_gear_lbl != null:
			var show_1v1_a_gear: bool = (not is_multi) and (not match_ctrl.quest_mode_active) and (match_ctrl.ai_actor != null)
			ui._hud_a_gear_lbl.visible = show_1v1_a_gear
			if show_1v1_a_gear:
				ui._hud_a_gear_lbl.text = LoadoutGear.format_compact_badges(match_ctrl.ai_actor.get_gear_ids(), match_ctrl.ai_actor.weapon_slots.size())
		if ui._hud_p_alive_lbl != null:
			ui._hud_p_alive_lbl.visible = is_multi and not show_multi_strip
			if ui._hud_p_alive_lbl.visible:
				ui._hud_p_alive_lbl.text = "存活 %d/%d" % [match_ctrl.get_party_alive_count(p_tid), match_ctrl.get_party_total_count(p_tid)]
		if ui._hud_a_alive_lbl != null:
			ui._hud_a_alive_lbl.visible = is_multi and not show_multi_strip
			if ui._hud_a_alive_lbl.visible:
				ui._hud_a_alive_lbl.text = "存活 %d/%d" % [match_ctrl.get_party_alive_count(opp_tid), match_ctrl.get_party_total_count(opp_tid)]

		ui._hud_round_sub.text = (
			"月下宿敌终战 · 先胜 %d 局" % max_wins
			if match_ctrl.quest_mode_active
			else "第 %d / %d 回合 · 先胜 %d 局" % [
				match_ctrl.round_id,
				max_r,
				max_wins,
			]
		)
		var rem: float = match_ctrl.get_remaining_round_seconds()
		ui._hud_timer_dial.update_timer(rem, match_ctrl.tuning.round_duration_sec, dt)

		if ui._hud_multi_strip != null and ui._hud_multi_strip_row != null:
			ui._hud_multi_strip.visible = show_multi_strip
			if show_multi_strip:
				var my_pid: int = match_ctrl.get_player_party_id()
				var alive_parties_cnt: int = match_ctrl.get_alive_parties().size()
				var alive_actors_cnt: int = 0
				for act_al: NinjaController in match_ctrl.actors:
					if act_al != null and act_al.is_alive():
						alive_actors_cnt += 1
				# Find leader party (highest score, tie-break by alive count)
				var leader_pid: int = all_pids[0] if not all_pids.is_empty() else my_pid
				var leader_sc: int = -1
				var leader_tied: bool = false
				for pid_l: int in all_pids:
					var sc_l: int = int(match_ctrl.team_scores.get(pid_l, 0))
					if sc_l > leader_sc:
						leader_sc = sc_l
						leader_pid = pid_l
						leader_tied = false
					elif sc_l == leader_sc:
						leader_tied = true

				var my_sc: int = int(match_ctrl.team_scores.get(my_pid, 0))
				var my_al: int = match_ctrl.get_party_alive_count(my_pid)
				var my_tot: int = match_ctrl.get_party_total_count(my_pid)
				var strip_sig: String = "%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s" % [
					1 if match_ctrl.is_ffa_mode else 0,
					my_pid, my_sc, my_al, my_tot,
					leader_pid, leader_sc, 1 if leader_tied else 0,
					alive_parties_cnt, alive_actors_cnt,
					"1" if ui._hud_full_scoreboard_open else "0",
				]
				if strip_sig != ui._hud_multi_strip_sig:
					ui._hud_multi_strip_sig = strip_sig
					for ch_m in ui._hud_multi_strip_row.get_children():
						ch_m.queue_free()
					# Always-visible 3-part overview: [我方] | [领先方] | [剩余阵营/存活] + [完整比分展开]
					var my_col: Color = FactionPalette.get_team_color(0 if match_ctrl.is_ffa_mode else my_pid, my_pid)
					var my_txt: String = (
						"我方 #%d %d胜%s" % [my_pid, my_sc, " 存活" if my_al > 0 else " 阵亡"]
						if match_ctrl.is_ffa_mode
						else "我方 %s %d胜 (%d/%d)" % [FactionPalette.get_team_short_with_num(my_pid), my_sc, my_al, my_tot]
					)
					ui._hud_multi_strip_row.add_child(_make_hud_summary_pill(my_txt, my_col))

					var ld_col: Color = GameUI.GOLD if leader_tied else FactionPalette.get_team_color(0 if match_ctrl.is_ffa_mode else leader_pid, leader_pid)
					var ld_txt: String = (
						"领先 并列 %d胜" % maxi(0, leader_sc)
						if leader_tied
						else ("领先 %s %d胜" % [
							FactionPalette.get_party_badge_label(leader_pid, true, match_ctrl.get_actor_display_name(leader_pid)) if match_ctrl.is_ffa_mode else FactionPalette.get_team_short_with_num(leader_pid),
							leader_sc,
						])
					)
					ui._hud_multi_strip_row.add_child(_make_hud_summary_pill(ld_txt, ld_col))

					var rem_txt: String = (
						"余 %d/%d 人存活" % [alive_actors_cnt, match_ctrl.actors.size()]
						if match_ctrl.is_ffa_mode
						else "余 %d/%d 阵 · %d/%d 人" % [alive_parties_cnt, all_pids.size(), alive_actors_cnt, match_ctrl.actors.size()]
					)
					ui._hud_multi_strip_row.add_child(_make_hud_summary_pill(rem_txt, GameUI.GOLD))

					var btn_exp := Button.new()
					btn_exp.focus_mode = Control.FOCUS_NONE
					btn_exp.text = ("收起比分 ▴" if ui._hud_full_scoreboard_open else "完整比分(Tab) ▾")
					btn_exp.add_theme_font_size_override("font_size", 11)
					btn_exp.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
					btn_exp.add_theme_stylebox_override("normal", UISumieArt.make_flat_box(Color(0.08, 0.095, 0.125, 0.90), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.72), 8, 2, 1, 3, 2))
					btn_exp.add_theme_stylebox_override("hover", UISumieArt.make_flat_box(Color(0.14, 0.16, 0.21, 0.96), UISumieArt.GOLD_BRIGHT, 8, 2, 1, 3, 2))
					btn_exp.pressed.connect(func() -> void: set_full_scoreboard_open(not ui._hud_full_scoreboard_open))
					ui._hud_multi_strip_row.add_child(btn_exp)

				# Refresh expandable full scoreboard ONLY when state changes (zero per-frame GC/layout churn!)
				if ui._hud_full_scoreboard_panel != null:
					ui._hud_full_scoreboard_panel.visible = ui._hud_full_scoreboard_open
					if ui._hud_full_scoreboard_open and ui._hud_full_scoreboard_list != null:
						var sb_parts: Array[String] = [str(my_pid), "1" if match_ctrl.is_ffa_mode else "0"]
						for pid_sig: int in all_pids:
							sb_parts.append("%d:%d:%d" % [pid_sig, int(match_ctrl.team_scores.get(pid_sig, 0)), match_ctrl.get_party_alive_count(pid_sig)])
						var sb_sig: String = ";".join(sb_parts)
						if sb_sig != ui._hud_full_scoreboard_sig:
							ui._hud_full_scoreboard_sig = sb_sig
							for ch_fs in ui._hud_full_scoreboard_list.get_children():
								ch_fs.queue_free()
							var ranked_p: Array[int] = all_pids.duplicate()
							ranked_p.sort_custom(func(a: int, b: int) -> bool:
								var sa: int = int(match_ctrl.team_scores.get(a, 0))
								var sb: int = int(match_ctrl.team_scores.get(b, 0))
								if sa != sb:
									return sa > sb
								var ala: int = match_ctrl.get_party_alive_count(a)
								var alb: int = match_ctrl.get_party_alive_count(b)
								if ala != alb:
									return ala > alb
								return a < b
							)
							for pid_f: int in ranked_p:
								var fcol_f: Color = FactionPalette.get_team_color(0 if match_ctrl.is_ffa_mode else pid_f, pid_f)
								var al_f: int = match_ctrl.get_party_alive_count(pid_f)
								var tot_f: int = match_ctrl.get_party_total_count(pid_f)
								var sc_f: int = int(match_ctrl.team_scores.get(pid_f, 0))
								var row_p := PanelContainer.new()
								row_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
								var dim_f: float = 0.55 if al_f == 0 else 1.0
								row_p.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(
									Color(fcol_f.r * 0.16, fcol_f.g * 0.16, fcol_f.b * 0.20, 0.88 * dim_f),
									UISumieArt.GOLD_BRIGHT if pid_f == my_pid else Color(fcol_f.r, fcol_f.g, fcol_f.b, 0.65 * dim_f),
									10, 3, 1, 4, 2
								))
								var rh := HBoxContainer.new()
								rh.add_theme_constant_override("separation", 8)
								row_p.add_child(rh)
								var nm_f: String = match_ctrl.get_party_display_name(pid_f) + ("（我方）" if pid_f == my_pid else "")
								var rep_gear_tag: String = ""
								for a_sb: NinjaController in match_ctrl.actors:
									if a_sb != null and match_ctrl.get_actor_party_id(a_sb) == pid_f:
										rep_gear_tag = LoadoutGear.format_compact_badges(a_sb.get_gear_ids(), a_sb.weapon_slots.size())
										break
								var ln := ui._make_label(nm_f, 12, Color.WHITE if al_f > 0 else GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true)
								ln.size_flags_horizontal = Control.SIZE_EXPAND_FILL
								rh.add_child(ln)
								if not rep_gear_tag.is_empty():
									var lg := ui._make_label(rep_gear_tag, 10, UISumieArt.GOLD_BRIGHT if al_f > 0 else GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_RIGHT, false)
									rh.add_child(lg)
								var st_f: String = ("%d胜 · %s" % [sc_f, "存活" if al_f > 0 else "阵亡 ✕"]) if match_ctrl.is_ffa_mode else ("%d胜 · 存活 %d/%d%s" % [sc_f, al_f, tot_f, " ✕" if al_f == 0 else ""])
								rh.add_child(ui._make_label(st_f, 12, fcol_f.lightened(0.24) if al_f > 0 else GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_RIGHT, true))
								ui._hud_full_scoreboard_list.add_child(row_p)
	elif ui._hud_multi_strip != null:
		ui._hud_multi_strip.visible = false
		ui._hud_multi_strip_sig = ""
		ui._hud_full_scoreboard_sig = ""
		if ui._hud_full_scoreboard_panel != null:
			ui._hud_full_scoreboard_panel.visible = false

	# Altar / Wind Event Pill
	if match_ctrl.is_altar_active():
		ui._hud_event_pill.visible = true
		if is_multi:
			var sorted_ap: Array[int] = all_pids.duplicate()
			sorted_ap.sort_custom(func(a: int, b: int) -> bool:
				return int(match_ctrl.party_altar_ticks.get(a, 0)) > int(match_ctrl.party_altar_ticks.get(b, 0))
			)
			var a_parts: Array[String] = []
			var show_n: int = mini(3, sorted_ap.size())
			for idx_a in range(show_n):
				var pid_a: int = sorted_ap[idx_a]
				var nm_a: String = match_ctrl.get_party_display_name(pid_a) if match_ctrl.is_ffa_mode else FactionPalette.get_team_short_with_num(pid_a)
				a_parts.append("%s %.1fs" % [nm_a, CombatTypes.ticks_to_sec(int(match_ctrl.party_altar_ticks.get(pid_a, 0)))])
			var suffix_a: String = (" 等%d方" % sorted_ap.size()) if sorted_ap.size() > show_n else ""
			ui._hud_event_lbl.text = "中央祭坛争夺   " + " · ".join(a_parts) + suffix_a
		else:
			ui._hud_event_lbl.text = "中央祭坛争夺中   影 %.1fs  :  %.1fs 赤" % [
				CombatTypes.ticks_to_sec(match_ctrl.player_altar_ticks),
				CombatTypes.ticks_to_sec(match_ctrl.ai_altar_ticks),
			]
		if ui._hud_event_pill.get_meta("_style_key", &"") != &"altar":
			ui._hud_event_pill.set_meta("_style_key", &"altar")
			ui._hud_event_lbl.add_theme_color_override("font_color", UISumieArt.VERMILION_BRIGHT)
			ui._hud_event_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.14, 0.045, 0.05, 0.88), GameUI.VERMILION, 16, 4, 1, 3, 2))
	elif match_ctrl.arena != null and match_ctrl.arena.wind_enabled and match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE:
		var ws: Dictionary = match_ctrl.arena.get_wind_state(match_ctrl.active_tick)
		var wdir_txt: String = "南偏 ↓" if (ws["dir"] as Vector2).y > 0.0 else "北偏 ↑"
		if ws["phase"] == &"telegraph":
			ui._hud_event_pill.visible = true
			ui._hud_event_lbl.text = "朔风将起 · 弹道%s（%.1fs 后刮风）" % [wdir_txt, float(ws["time_left"])]
			if ui._hud_event_pill.get_meta("_style_key", &"") != &"wind_telegraph":
				ui._hud_event_pill.set_meta("_style_key", &"wind_telegraph")
				ui._hud_event_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
				ui._hud_event_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.12, 0.085, 0.04, 0.86), GameUI.GOLD, 16, 4, 1, 3, 2))
		elif ws["phase"] == &"active":
			ui._hud_event_pill.visible = true
			ui._hud_event_lbl.text = "朔风呼啸 · 弹道%s · 顺风移速+15%%（%.1fs）" % [wdir_txt, float(ws["time_left"])]
			if ui._hud_event_pill.get_meta("_style_key", &"") != &"wind_active":
				ui._hud_event_pill.set_meta("_style_key", &"wind_active")
				ui._hud_event_lbl.add_theme_color_override("font_color", Color(1.0, 0.68, 0.42, 1.0))
				ui._hud_event_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.15, 0.065, 0.04, 0.88), Color(0.95, 0.48, 0.28), 16, 4, 1, 3, 2))
		else:
			ui._hud_event_pill.visible = false
	else:
		ui._hud_event_pill.visible = false

	# Ready Countdown Slash Banner
	var is_ready: bool = (match_ctrl.phase == CombatTypes.MatchPhase.READY)

	# Tactical Minimap & Brush Stealth Indicator + Atmospheric Stealth Edge Vignette!
	if ui._hud_minimap != null:
		var is_fpv_blind: bool = (match_ctrl.vision_sys != null and match_ctrl.vision_sys.fog_mode == &"blind_back")
		var show_mm: bool = (
			not match_ctrl.quest_mode_active
			and not match_ctrl.training_mode_active
			and (
				is_fpv_blind
				or (
					AppSettings.minimap_enabled
					and (match_ctrl.fog_of_war_enabled or (match_ctrl.map_def != null and match_ctrl.map_def.half_extent >= 15.0))
				)
			)
		)
		ui._hud_minimap.visible = show_mm
		if show_mm:
			ui._hud_minimap.update_from_match(match_ctrl, dt)

	# Brush/foliage stealth invisibility removed: keep stealth vignette & pill hidden
	if ui._hud_stealth_vignette != null:
		ui._hud_stealth_vignette.visible = false
	if ui._hud_stealth_pill != null:
		ui._hud_stealth_pill.visible = false
	ui._hud_ready_wrap.visible = is_ready
	if is_ready:
		var r_left: float = CombatTypes.ticks_to_sec(maxi(0, match_ctrl.get_current_ready_ticks() - match_ctrl.phase_tick))
		var m_name: String = match_ctrl.map_def.display_name if match_ctrl.map_def != null else "残月神社"
		ui._hud_ready_title.text = "第 %d 回合  ·  %s  ·  拔刀对峙  %.1f" % [match_ctrl.round_id, m_name, r_left]
		if is_multi and match_ctrl.match_config != null:
			var ff_tag: String = "" if match_ctrl.is_ffa_mode else ("  ·  友军误伤开启" if match_ctrl.friendly_fire_enabled else "  ·  友军无误伤")
			ui._hud_ready_builds.text = "%s%s  ·  辨识：%s" % [
				match_ctrl.match_config.get_roster_summary_label(),
				ff_tag,
				FactionPalette.get_tint_mode_label(match_ctrl.match_config.tint_mode),
			]
		else:
			var p_gear_tag: String = LoadoutGear.format_compact_badges(match_ctrl.player_actor.get_gear_ids(), match_ctrl.player_actor.weapon_slots.size()) if match_ctrl.player_actor != null else ""
			var a_gear_tag: String = LoadoutGear.format_compact_badges(match_ctrl.ai_actor.get_gear_ids(), match_ctrl.ai_actor.weapon_slots.size()) if match_ctrl.ai_actor != null else ""
			var p_nm_r: String = match_ctrl.get_actor_display_name(1)
			var a_nm_r: String = match_ctrl.get_actor_display_name(2)
			ui._hud_ready_builds.text = "%s [%s]   VS   %s [%s]" % [p_nm_r, p_gear_tag, a_nm_r, a_gear_tag]
		if not ui._last_ready_visible:
			ui._animate_slash_reveal(ui._hud_ready_bg, ui._hud_ready_wrap)
	ui._last_ready_visible = is_ready

	# Bottom Combat Dock: Weapon Icon + Ammo Shuriken Rack + Tactical Prompt + StaminaBladeBar + Buff Chips
	var p: NinjaController = match_ctrl.player_actor
	var wdef: WeaponDefinition = p.ranged_weapon if p.ranged_weapon != null else WeaponDefinition.create_default(&"straight")
	var wid: StringName = wdef.weapon_id
	var wcol: Color = wdef.accent_color
	ui._hud_weapon_icon.set_weapon(wid, wcol, p.ammo > 0)
	if ui._hud_weapon_name.text != wdef.display_name:
		ui._hud_weapon_name.text = wdef.display_name
	_set_label_color_cached(ui._hud_weapon_name, wcol.lightened(0.15))

	ui._hud_ammo_rack.update_ammo(wid, p.ammo, wdef.max_ammo, wcol, dt)
	var ammo_str: String = "%d / %d" % [p.ammo, wdef.max_ammo]
	if ui._hud_ammo_num.text != ammo_str:
		ui._hud_ammo_num.text = ammo_str
	_set_label_color_cached(ui._hud_ammo_num, UISumieArt.VERMILION_BRIGHT if p.ammo == 0 else GameUI.PAPER_WHITE)

	# Dynamic bottom auxiliary hint (4 combat keys are now shown directly on the 4 skill slots!)
	if ui._hud_hint_lbl != null:
		var k_p: String = ui.get_action_hint_name("pause")
		var k_q: String = ui.get_action_hint_name("quick_swap")
		var max_slot_num: int = 1 + p.weapon_slots.size()
		var sw_part: String = "   ·   %s 刀镖快切   ·   1–%d / 滚轮切武器" % [k_q, max_slot_num]
		var hint_s: String = "WASD 移动%s   ·   Tab 比分   ·   %s 暂停" % [sw_part, k_p]
		if ui._hud_hint_lbl.text != hint_s:
			ui._hud_hint_lbl.text = hint_s

	# Update 4-Slot Multi-Shuriken Quick-Switch Strip (visible whenever player carries >1 weapon)
	_update_weapon_strip(match_ctrl, p, p_dead_spectate)

	# Update 4 Bespoke Sumi-e Skill Slots with live authoritative cooldowns & states
	_update_skill_slots(match_ctrl, p, wdef, dt)

	# Secondary trigger / Charge / Curve directional pill
	var secondary_ready: bool = false
	var tact_text: String = ""
	var tact_col: Color = GameUI.CYAN
	var active_ch: bool = p.is_actively_charging()
	var wire_hold_active: bool = p.is_wire_holding
	var k_dodge_h: String = ui.get_action_hint_name("dodge")
	var k_throw_h: String = ui.get_action_hint_name("melee")
	var k_charge_h: String = ui.get_action_hint_name("charge_throw")
	if active_ch:
		var pct: int = int(roundf(p.get_charge_ratio() * 100.0))
		if p.is_melee_charging:
			tact_text = "居合蓄势 %d%% · %s/%s取消" % [pct, k_dodge_h, k_charge_h]
			tact_col = UISumieArt.GOLD_BRIGHT
		elif p.is_fully_charged():
			if match_ctrl.sim_tick < p.next_throw_allowed_tick:
				tact_text = "★ 满蓄待发 · 冷却中"
				tact_col = UISumieArt.GOLD_BRIGHT
			else:
				var rem_hold: float = p.get_charge_overload_remaining_sec()
				tact_text = "★ 满蓄 %.2fs 后击发" % rem_hold
				tact_col = UISumieArt.VERMILION_BRIGHT if rem_hold <= 0.18 else UISumieArt.GOLD_BRIGHT
		else:
			tact_text = "聚力 %d%% · %s/%s取消" % [pct, k_dodge_h, k_charge_h]
			tact_col = UISumieArt.GOLD_BRIGHT
	elif wid == &"wire" and match_ctrl.proj_sys.has_active_wire_for(p.actor_id) != null:
		var active_w := match_ctrl.proj_sys.has_active_wire_for(p.actor_id)
		secondary_ready = true
		if active_w.wire_phase == 2:
			tact_text = "钢丝高速收回中..."
			tact_col = UISumieArt.CYAN_BRIGHT
		elif active_w.is_charged:
			tact_text = "影索飞出 · %s/%s 立即飞钩（到点自飞）" % [k_throw_h, k_charge_h]
			tact_col = UISumieArt.GOLD_BRIGHT
		else:
			tact_text = "钢丝飞出 · %s 提前收回（到点自收）" % k_throw_h
			tact_col = UISumieArt.CYAN_BRIGHT
	elif wid == &"delay" and match_ctrl.proj_sys.has_active_delay_for(p.actor_id) != null:
		secondary_ready = true
		tact_text = "%s · 齐射突刺" % k_throw_h
		tact_col = UISumieArt.GOLD_BRIGHT
	elif wid == &"split" and match_ctrl.proj_sys.has_active_split_mother_for(p.actor_id) != null:
		secondary_ready = true
		tact_text = "%s · 引爆裂刃" % k_throw_h
		tact_col = UISumieArt.GOLD_BRIGHT
	elif wid == &"curve":
		var dir_txt: String = "左绕 ↷" if p.curve_direction == CombatTypes.CurveDirection.RIGHT else "右绕 ↶"
		tact_text = "下发自动 %s" % dir_txt
		tact_col = UISumieArt.CYAN_BRIGHT

	if tact_text.is_empty():
		ui._hud_tactical_pill.visible = false
	else:
		ui._hud_tactical_pill.visible = true
		if ui._hud_tactical_lbl.text != tact_text:
			ui._hud_tactical_lbl.text = tact_text
		if ui._hud_tactical_pill.get_meta("_last_col", Color(-1, -1, -1, -1)) != tact_col:
			ui._hud_tactical_pill.set_meta("_last_col", tact_col)
			ui._hud_tactical_lbl.add_theme_color_override("font_color", tact_col)
			ui._hud_tactical_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.06, 0.08, 0.11, 0.85), Color(tact_col.r, tact_col.g, tact_col.b, 0.72), 10, 3, 1, 3, 2))

	# Slanted Stamina Blade + Integrated Charge/Overload Gauge
	var max_hold_sec: float = maxf(0.05, wdef.charge_max_hold_sec)
	var overload_ratio: float = clampf(p.get_charge_overload_remaining_sec() / max_hold_sec, 0.0, 1.0) if p.is_fully_charged() else 1.0
	ui._hud_stamina_blade.update_state(
		p.stamina,
		p.tuning.max_stamina,
		p.tuning.dodge_stamina_cost,
		active_ch or wire_hold_active,
		p.get_charge_ratio(),
		p.is_fully_charged(),
		overload_ratio,
		dt
	)

	# Action Buff & Environmental Chips (ZERO raw English enum strings!)
	var chips_spec: Array[Dictionary] = []
	if p.state == CombatTypes.ActionState.STAGGER:
		chips_spec.append({"txt": "破防失衡", "col": UISumieArt.VERMILION_BRIGHT})
	if p.melee_combo_next_step > 0 and match_ctrl.sim_tick <= p.melee_combo_expire_tick:
		var combo_rem_s: float = CombatTypes.ticks_to_sec(p.melee_combo_expire_tick - match_ctrl.sim_tick)
		var next_s: int = clampi(p.melee_combo_next_step + 1, 2, 4)
		var c_col: Color = UISumieArt.VERMILION_BRIGHT if next_s == 4 else UISumieArt.GOLD_BRIGHT
		chips_spec.append({"txt": "影流 %d/4 式待续 · %.2fs" % [next_s, combo_rem_s], "col": c_col})
	if p.active_buff_id != &"":
		var meta_b: Dictionary = match_ctrl.item_config.get_item_meta(p.active_buff_id)
		var b_sec: float = CombatTypes.ticks_to_sec(p.active_buff_ticks)
		var b_col: Color = meta_b.get("color", GameUI.GOLD)
		if p.active_buff_charges > 0 and (p.active_buff_id == ArenaItemConfig.ITEM_OVERCHARGE or p.active_buff_id == ArenaItemConfig.ITEM_BREAKER):
			chips_spec.append({"txt": "★ %s×%d  %.1fs" % [String(meta_b["short"]), p.active_buff_charges, b_sec], "col": b_col})
		else:
			chips_spec.append({"txt": "★ %s  %.1fs" % [String(meta_b["short"]), b_sec], "col": b_col})
	if p.in_smoke_mist:
		chips_spec.append({"txt": "墨雾加持 · 移速+30% / 弹反延长", "col": UISumieArt.CYAN_BRIGHT})
	if p.on_ice_surface:
		chips_spec.append({"txt": "镜冰滑行 · 惯性飘移 / 突进+20%", "col": Color(0.62, 0.90, 1.0, 1.0)})
	if p.env_wind_dir.length_squared() > 0.01:
		chips_spec.append({"txt": "朔风偏镖", "col": Color(1.0, 0.66, 0.36, 1.0)})
	if p.stamina < p.tuning.dodge_stamina_cost:
		chips_spec.append({"txt": "体力不足突进", "col": UISumieArt.VERMILION_BRIGHT})
	_sync_status_chips(chips_spec)

	# Dynamic Sumi-e Combat Crosshair
	var show_xhair: bool = (
		ui.hud_root.visible
		and match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE
		and not ui.is_blocking_combat_input()
		and not ui.force_cursor_visible
		and not ui.get_tree().paused
		and not ui.round_result_panel.visible
	)
	ui._set_combat_cursor_hidden(show_xhair)
	var fp_center: Vector2 = ui.get_viewport().get_visible_rect().size * 0.5
	var mpos: Vector2 = (
		ui.crosshair_override_pos if ui.crosshair_override_pos.x >= 0.0
		else (fp_center if ui.first_person_cursor_capture
		else (ui.gamepad_crosshair_pos if ui.gamepad_crosshair_pos.x >= 0.0
		else ui.get_viewport().get_mouse_position()))
	)
	var is_guarding: bool = (p.state == CombatTypes.ActionState.GUARD)
	var is_perfect: bool = is_guarding and p.is_in_perfect_guard_window(match_ctrl.sim_tick)
	var aim_ang: float = atan2(p.facing_dir.y, p.facing_dir.x)
	var throw_cd_rem_x: int = maxi(0, p.next_throw_allowed_tick - match_ctrl.sim_tick)
	var throw_cd_tot_x: int = maxi(1, p.tuning.get_throw_cooldown_ticks())
	var throw_cd_ratio_x: float = clampf(float(throw_cd_rem_x) / float(throw_cd_tot_x), 0.0, 1.0)
	var low_stam_x: bool = p.stamina + 1e-4 < p.get_effective_dodge_stamina_cost()
	ui._hud_crosshair.update_crosshair(
		show_xhair,
		mpos,
		wid,
		p.ammo,
		active_ch or wire_hold_active,
		p.get_charge_ratio(),
		p.is_fully_charged(),
		overload_ratio,
		is_guarding,
		is_perfect,
		p.curve_direction,
		secondary_ready,
		aim_ang,
		dt,
		throw_cd_ratio_x,
		low_stam_x,
		ui.player_holding_katana or p.weapon_slots.is_empty(),
		ui.split_trigger_optimal
	)

	# F3 Debug overlay
	ui.debug_label.visible = AppSettings.debug_overlay_enabled
	if AppSettings.debug_overlay_enabled:
		var ai_d: Dictionary = ai_ctrl.debug_info if ai_ctrl != null else {}
		var ai_line: String = "AI none"
		if match_ctrl.ai_actor != null:
			var aa: NinjaController = match_ctrl.ai_actor
			ai_line = "AI pos=(%.2f,%.2f) st=%s stam=%.1f ammo=%d" % [aa.pos.x, aa.pos.y, CombatTypes.state_name(aa.state), aa.stamina, aa.ammo]
		ui.debug_label.text = (
			"[F3 DEBUG] tick=%d phase=%d fps=%d\n"
			+ "Player pos=(%.2f,%.2f) st=%s stam=%.1f ammo=%d\n"
			+ "%s\n"
			+ "AI beh=%s src=%s vis=%s threats=%d react_rem=%d\n"
			+ "Projs=%d Pickups=%d"
		) % [
			match_ctrl.sim_tick, int(match_ctrl.phase), Engine.get_frames_per_second(),
			p.pos.x, p.pos.y, CombatTypes.state_name(p.state), p.stamina, p.ammo,
			ai_line,
			String(ai_d.get("behavior", "")), String(ai_d.get("target_source", "")), str(ai_d.get("enemy_visible", false)),
			int(ai_d.get("threat_count", 0)), int(ai_d.get("react_delay_rem_ticks", 0)),
			match_ctrl.proj_sys.projectiles.size(), match_ctrl.proj_sys.pickups.size(),
		]

func _compact_keycap(action: String) -> String:
	var raw: String = ui.get_action_hint_name(action)
	match raw:
		"鼠标左键": return "左键"
		"鼠标右键": return "右键"
		"鼠标中键": return "中键"
		"鼠标侧键1": return "侧1"
		"鼠标侧键2": return "侧2"
		"RB/X": return "RB"
		"LB/A": return "LB"
		"RT/B": return "RT"
		"LT/Y": return "LT"
		_: return raw

func _get_charged_skill_short_name(wid: StringName) -> String:
	match wid:
		&"straight": return "疾风贯针"
		&"curve": return "满月钩杀"
		&"ricochet": return "五折镜影"
		&"boomerang": return "滞空旋斩"
		&"spread": return "聚束三连"
		&"wire": return "影索飞钩"
		&"split": return "六刃星爆"
		&"pincer": return "八字锁剪"
		&"heavy": return "破阵狂轮"
		&"delay": return "三星悬阵"
		&"smoke": return "泼墨影袭"
		&"meteor": return "陨星天坠"
		_: return "聚力奥义"

func _set_label_color_cached(lbl: Label, col: Color) -> void:
	if lbl == null:
		return
	if lbl.get_meta("_cached_fc", Color(-1.0, 0.0, 0.0, 0.0)) != col:
		lbl.set_meta("_cached_fc", col)
		lbl.add_theme_color_override("font_color", col)

func _update_weapon_strip(match_ctrl: MatchController, p: NinjaController, p_dead_spectate: bool) -> void:
	if ui._hud_weapon_strip == null or p == null:
		return
	var slot_count: int = p.weapon_slots.size()
	var show_strip: bool = (not ui._hud_dock_suppressed) and (not p_dead_spectate)
	ui._hud_weapon_strip.visible = show_strip
	if not show_strip:
		return

	var k_idx: int = AppSettings.get_clamped_katana_bar_index(slot_count)
	var hold_katana: bool = ui.player_holding_katana or slot_count <= 0
	if not ui._hud_katana_slot_card.is_empty():
		var k_pnl: PanelContainer = ui._hud_katana_slot_card["panel"]
		if int(ui._hud_weapon_strip.get_meta("_k_idx", -1)) != k_idx:
			ui._hud_weapon_strip.set_meta("_k_idx", k_idx)
			ui._hud_weapon_strip.move_child(k_pnl, clampi(k_idx, 0, ui._hud_weapon_strip.get_child_count() - 1))
		var k_key: Label = ui._hud_katana_slot_card["key"]
		var k_nm: Label = ui._hud_katana_slot_card["name"]
		var k_tag: Label = ui._hud_katana_slot_card["tag"]
		var k0_s: String = ui.get_action_hint_name("weapon_slot_%d" % k_idx)
		if k_key.text != k0_s:
			k_key.text = k0_s
		_set_label_color_cached(k_key, UISumieArt.GOLD_BRIGHT if hold_katana else GameUI.MIST_GRAY)
		_set_label_color_cached(k_nm, Color.WHITE if hold_katana else GameUI.PAPER_WHITE)
		_set_label_color_cached(k_tag, UISumieArt.GOLD_BRIGHT if hold_katana else GameUI.MIST_GRAY)
		var k_sig: String = "k_%s" % str(hold_katana)
		if String(ui._hud_katana_slot_card.get("style_sig", "")) != k_sig:
			ui._hud_katana_slot_card["style_sig"] = k_sig
			if hold_katana:
				k_pnl.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.10, 0.11, 0.15, 0.94), UISumieArt.GOLD_BRIGHT, 6, 3, 2, 3, 2))
			else:
				k_pnl.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.048, 0.062, 0.088, 0.84), Color(GameUI.MIST_GRAY.r, GameUI.MIST_GRAY.g, GameUI.MIST_GRAY.b, 0.42), 6, 3, 1, 2, 2))

	var has_wire_live: bool = match_ctrl.proj_sys.has_active_wire_for(p.actor_id) != null
	var has_delay_live: bool = match_ctrl.proj_sys.has_active_delay_for(p.actor_id) != null
	var has_split_live: bool = match_ctrl.proj_sys.has_active_split_mother_for(p.actor_id) != null

	for i in range(ui._hud_weapon_slot_cards.size()):
		var cd: Dictionary = ui._hud_weapon_slot_cards[i]
		var pnl: PanelContainer = cd["panel"]
		if i >= slot_count or p.weapon_slots[i] == null:
			pnl.visible = false
			continue
		pnl.visible = true
		var wd: WeaponDefinition = p.weapon_slots[i]
		var wid_i: StringName = wd.weapon_id
		var cur_ammo: int = p.get_slot_ammo(i)
		var is_act: bool = (not hold_katana) and (i == p.active_weapon_slot)
		var has_live_trigger: bool = (
			(wid_i == &"wire" and has_wire_live)
			or (wid_i == &"delay" and has_delay_live)
			or (wid_i == &"split" and has_split_live)
		)

		var k_lbl: Label = cd["key"]
		var bar_pos: int = i if i < k_idx else (i + 1)
		var k_str: String = ui.get_action_hint_name("weapon_slot_%d" % bar_pos)
		if k_lbl.text != k_str:
			k_lbl.text = k_str
		_set_label_color_cached(k_lbl, UISumieArt.GOLD_BRIGHT if is_act or has_live_trigger else GameUI.MIST_GRAY)

		var w_ic: UISumieWidgets.WeaponGlyphIcon = cd["icon"]
		w_ic.set_weapon(wid_i, wd.accent_color if cur_ammo > 0 or has_live_trigger else GameUI.MIST_GRAY, is_act)

		var nm_lbl: Label = cd["name"]
		var short_nm: String = wd.display_name.substr(0, 2)
		if nm_lbl.text != short_nm:
			nm_lbl.text = short_nm
		_set_label_color_cached(nm_lbl, Color.WHITE if is_act else (GameUI.PAPER_WHITE if cur_ammo > 0 else GameUI.MIST_GRAY))

		var am_lbl: Label = cd["ammo"]
		var am_str: String = str(cur_ammo)
		if am_lbl.text != am_str:
			am_lbl.text = am_str
		_set_label_color_cached(am_lbl, UISumieArt.VERMILION_BRIGHT if cur_ammo == 0 else (UISumieArt.GOLD_BRIGHT if is_act else GameUI.PAPER_WHITE))

		var rech_bar: ProgressBar = cd.get("recharge", null) as ProgressBar
		if rech_bar != null:
			var r_ratio: float = p.get_slot_recharge_ratio(i)
			var show_rb: bool = (cur_ammo < wd.max_ammo) and (p.get_slot_recharge_ticks_required(i) > 0)
			rech_bar.visible = show_rb
			if show_rb:
				rech_bar.value = r_ratio

		var sig: String = "%s_%s_%s" % [str(is_act), str(has_live_trigger), str(cur_ammo > 0)]
		if String(cd.get("style_sig", "")) != sig:
			cd["style_sig"] = sig
			if is_act:
				pnl.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.08, 0.12, 0.16, 0.94), wd.accent_color.lightened(0.15), 6, 3, 2, 3, 2))
			elif has_live_trigger:
				pnl.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.11, 0.09, 0.05, 0.90), UISumieArt.GOLD_BRIGHT, 6, 3, 2, 2, 2))
			elif cur_ammo <= 0:
				pnl.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.04, 0.045, 0.06, 0.72), Color(0.36, 0.38, 0.44, 0.32), 6, 3, 1, 2, 2))
			else:
				pnl.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.048, 0.062, 0.088, 0.84), Color(GameUI.MIST_GRAY.r, GameUI.MIST_GRAY.g, GameUI.MIST_GRAY.b, 0.42), 6, 3, 1, 2, 2))

func _update_skill_slots(match_ctrl: MatchController, p: NinjaController, wdef: WeaponDefinition, dt: float) -> void:
	if ui._hud_skill_slots.size() < 4 or p == null or wdef == null:
		return
	var sim_tick: int = match_ctrl.sim_tick
	var wid: StringName = wdef.weapon_id
	var wcol: Color = wdef.accent_color
	var dead_or_stagger: bool = (not p.is_alive()) or (p.state == CombatTypes.ActionState.STAGGER)
	var stagger_reason: String = "阵亡" if not p.is_alive() else "失衡"

	# --- Slot 0: Melee ("影流四式") ---
	var s_melee: UISumieWidgets.SkillSlotWidget = ui._hud_skill_slots[0]
	var is_m_act: bool = p.attack_kind == CombatTypes.AttackKind.MELEE and (p.state == CombatTypes.ActionState.ATTACK_WINDUP or p.state == CombatTypes.ActionState.ATTACK_ACTIVE)
	var is_m_rec: bool = p.attack_kind == CombatTypes.AttackKind.MELEE and p.state == CombatTypes.ActionState.ATTACK_RECOVERY
	var m_cd_rem: int = maxi(0, p.state_end_tick - sim_tick) if is_m_rec else 0
	var m_cd_tot: int = maxi(1, p.state_end_tick - p.state_start_tick) if is_m_rec else 1
	var combo_open: bool = p.melee_combo_next_step > 0 and sim_tick <= p.melee_combo_expire_tick
	var disp_step: int = clampi(p.melee_combo_step if is_m_act else (p.melee_combo_next_step if combo_open else 0), 0, 3)
	var step_titles: Array[String] = ["壹式·斩反", "贰式·广扫", "叁式·刺反", "肆式·旋斩"]
	if not p.has_guard_bracer:
		step_titles = ["壹式·直斩", "贰式·横扫", "叁式·突刺", "肆式·旋斩"]
	var step_kanji: Array[String] = ["壹", "贰", "叁", "肆"]
	var m_ring: float = 0.0
	var m_ring_col: Color = UISumieArt.GOLD_BRIGHT
	if combo_open:
		var max_grace: int = maxi(1, p.tuning.get_melee_dodge_chain_grace_ticks())
		m_ring = clampf(float(p.melee_combo_expire_tick - sim_tick) / float(max_grace), 0.0, 1.0)
		m_ring_col = UISumieArt.VERMILION_BRIGHT if disp_step == 3 else UISumieArt.GOLD_BRIGHT
	s_melee.update_slot(
		wid,
		UISumieArt.VERMILION_BRIGHT if disp_step == 3 else UISumieArt.GOLD_BRIGHT,
		_compact_keycap("melee"),
		step_titles[disp_step],
		float(m_cd_rem) / float(m_cd_tot) if is_m_rec else 0.0,
		CombatTypes.ticks_to_sec(m_cd_rem),
		m_ring,
		m_ring_col,
		is_m_act,
		combo_open,
		dead_or_stagger,
		stagger_reason if dead_or_stagger else "",
		step_kanji[disp_step],
		UISumieArt.VERMILION_BRIGHT if disp_step == 3 else (UISumieArt.GOLD_BRIGHT if (combo_open or is_m_act) else UISumieArt.MIST_GRAY),
		disp_step,
		dt
	)

	# --- Slot 1: Dodge ("影步突进", requires 影步履) ---
	var s_dodge: UISumieWidgets.SkillSlotWidget = ui._hud_skill_slots[1]
	var dodge_cost: float = p.get_effective_dodge_stamina_cost()
	var is_d_act: bool = (p.state == CombatTypes.ActionState.DODGE) or p.is_grappling
	var is_d_rec: bool = (p.state == CombatTypes.ActionState.DODGE_RECOVERY)
	var d_cd_rem: int = maxi(0, p.state_end_tick - sim_tick) if is_d_rec else 0
	var d_cd_tot: int = maxi(1, p.state_end_tick - p.state_start_tick) if is_d_rec else 1
	var no_boots: bool = not p.has_dash_boots
	var low_stam: bool = (not no_boots) and (p.stamina + 1e-4 < dodge_cost)
	var has_gale: bool = (not no_boots) and p.active_buff_id == ArenaItemConfig.ITEM_GALE and p.active_buff_ticks > 0
	var d_ring: float = clampf(p.stamina / maxf(1.0, dodge_cost), 0.0, 1.0) if (low_stam and not is_d_act and not is_d_rec) else 0.0
	var d_disabled: bool = dead_or_stagger or (no_boots and not p.is_grappling) or (low_stam and not is_d_act)
	var d_reason: String = stagger_reason if dead_or_stagger else ("未配履" if (no_boots and not p.is_grappling) else ("缺体" if low_stam else ""))
	var d_badge_col: Color = UISumieArt.MIST_GRAY if no_boots else (UISumieArt.VERMILION_BRIGHT if low_stam else (UISumieArt.GOLD_BRIGHT if has_gale else UISumieArt.CYAN_BRIGHT))
	s_dodge.update_slot(
		wid,
		UISumieArt.MIST_GRAY if no_boots else (UISumieArt.GOLD_BRIGHT if has_gale else UISumieArt.CYAN_BRIGHT),
		_compact_keycap("dodge"),
		"影索飞跃" if p.is_grappling else ("未配影步履" if no_boots else ("疾风突进" if has_gale else "影步突进")),
		float(d_cd_rem) / float(d_cd_tot) if is_d_rec else 0.0,
		CombatTypes.ticks_to_sec(d_cd_rem),
		d_ring,
		Color(0.95, 0.52, 0.34, 0.92),
		is_d_act,
		has_gale and not low_stam,
		d_disabled,
		d_reason,
		"缺履" if no_boots else ("%d体" % int(roundf(dodge_cost))),
		d_badge_col,
		0,
		dt
	)

	# Shared ranged throw cooldown & active mid-air projectiles
	var throw_cd_rem: int = maxi(0, p.next_throw_allowed_tick - sim_tick)
	var throw_cd_tot: int = maxi(1, p.tuning.get_throw_cooldown_ticks())
	var throw_cd_ratio: float = clampf(float(throw_cd_rem) / float(throw_cd_tot), 0.0, 1.0)
	var throw_cd_sec: float = CombatTypes.ticks_to_sec(throw_cd_rem)
	var active_w := match_ctrl.proj_sys.has_active_wire_for(p.actor_id)
	var active_dl := match_ctrl.proj_sys.has_active_delay_for(p.actor_id)
	var active_sp := match_ctrl.proj_sys.has_active_split_mother_for(p.actor_id)
	var wire_outbound: bool = active_w != null and (active_w.wire_phase == 0 or active_w.wire_phase == 1)
	var wire_reeling: bool = active_w != null and active_w.wire_phase == 2

	# --- Slot 2: Normal Shuriken / 2nd-Click Trigger (LMB when Shuriken held, Q to quick-swap) ---
	var s_throw: UISumieWidgets.SkillSlotWidget = ui._hud_skill_slots[2]
	var hold_katana_s: bool = ui.player_holding_katana or p.weapon_slots.is_empty()
	var e_2nd_ready: bool = wire_outbound or (active_dl != null) or (active_sp != null)
	var e_title: String = "普通飞镖"
	var e_accent: Color = wcol
	if wire_outbound:
		e_title = "立即飞钩" if active_w.is_charged else "高速收回"
		e_accent = UISumieArt.GOLD_BRIGHT if active_w.is_charged else UISumieArt.CYAN_BRIGHT
	elif wire_reeling:
		e_title = "收回中"
	elif active_dl != null:
		e_title = "齐射突刺"
		e_accent = UISumieArt.GOLD_BRIGHT
	elif active_sp != null:
		e_title = "引爆裂刃"
		e_accent = UISumieArt.GOLD_BRIGHT
	else:
		e_title = wdef.display_name.left(4)
	var e_is_throwing: bool = (p.attack_kind == CombatTypes.AttackKind.THROW and not p.locked_throw_is_charged and (p.state == CombatTypes.ActionState.ATTACK_WINDUP or p.state == CombatTypes.ActionState.ATTACK_ACTIVE)) or wire_reeling
	var e_disabled: bool = dead_or_stagger or (not e_2nd_ready and not wire_reeling and p.ammo <= 0)
	var e_reason: String = stagger_reason if dead_or_stagger else ("空弹" if p.ammo <= 0 else "")
	var e_badge: String = ("%d%s" % [p.ammo, "↷" if p.curve_direction == CombatTypes.CurveDirection.RIGHT else "↶"]) if wid == &"curve" else ("%d" % p.ammo)
	var e_badge_col: Color = UISumieArt.VERMILION_BRIGHT if p.ammo <= 0 else UISumieArt.PAPER_WHITE
	s_throw.update_slot(
		wid,
		e_accent,
		_compact_keycap("quick_swap") if hold_katana_s else _compact_keycap("melee"),
		e_title,
		0.0 if (e_2nd_ready or wire_reeling) else throw_cd_ratio,
		0.0 if (e_2nd_ready or wire_reeling) else throw_cd_sec,
		0.0,
		UISumieArt.CYAN_BRIGHT,
		e_is_throwing,
		e_2nd_ready,
		e_disabled,
		e_reason,
		e_badge,
		e_badge_col,
		0,
		dt
	)

	# --- Slot 3: Charged Art / Auto-Charge (RMB: Katana "居合·一闪" when holding Katana, Shuriken Charged Art when holding Shuriken!) ---
	var s_charge: UISumieWidgets.SkillSlotWidget = ui._hud_skill_slots[3]
	var no_seal: bool = not p.has_charge_seal
	var is_ch_now: bool = (not no_seal) and p.is_actively_charging()
	var overcharge_on: bool = (not no_seal) and (not hold_katana_s) and p.active_buff_id == ArenaItemConfig.ITEM_OVERCHARGE and p.active_buff_charges > 0
	var q_wire_ready: bool = (not no_seal) and (not hold_katana_s) and wire_outbound and active_w.is_charged
	var q_title: String = "未配蓄势印" if no_seal else ("居合·一闪" if hold_katana_s else ("立即飞钩" if q_wire_ready else _get_charged_skill_short_name(wid)))
	var q_ring: float = p.get_charge_ratio() if is_ch_now else 0.0
	var q_ring_col: Color = UISumieArt.VERMILION_BRIGHT if p.is_fully_charged() else UISumieArt.GOLD_BRIGHT
	var q_badge: String = ""
	var q_badge_col: Color = UISumieArt.GOLD_BRIGHT
	var low_stam_ia: bool = hold_katana_s and (p.stamina + 1e-4 < NinjaController.MELEE_CHARGE_STAMINA_COST)
	if no_seal:
		q_badge = "缺印"
		q_badge_col = UISumieArt.MIST_GRAY
	elif is_ch_now:
		q_badge = "满蓄" if p.is_fully_charged() else "%d%%" % int(roundf(p.get_charge_ratio() * 100.0))
		q_badge_col = UISumieArt.VERMILION_BRIGHT if p.is_fully_charged() else UISumieArt.GOLD_BRIGHT
	elif hold_katana_s:
		q_badge = "%d体" % int(roundf(NinjaController.MELEE_CHARGE_STAMINA_COST))
		q_badge_col = UISumieArt.VERMILION_BRIGHT if low_stam_ia else UISumieArt.GOLD_BRIGHT
	elif overcharge_on:
		q_badge = "瞬×%d" % p.active_buff_charges
		q_badge_col = UISumieArt.GOLD_BRIGHT
	else:
		q_badge = "%.1fs" % wdef.charge_time_sec
		q_badge_col = UISumieArt.MIST_GRAY if p.ammo <= 0 else UISumieArt.GOLD
	var q_is_throwing: bool = is_ch_now or (p.attack_kind == CombatTypes.AttackKind.THROW and p.locked_throw_is_charged and (p.state == CombatTypes.ActionState.ATTACK_WINDUP or p.state == CombatTypes.ActionState.ATTACK_ACTIVE)) or (p.attack_kind == CombatTypes.AttackKind.MELEE and p.melee_combo_step == NinjaController.MELEE_CHARGE_STEP_INDEX and (p.state == CombatTypes.ActionState.ATTACK_WINDUP or p.state == CombatTypes.ActionState.ATTACK_ACTIVE))
	var q_disabled: bool = dead_or_stagger or no_seal or (low_stam_ia and not is_ch_now) or ((not hold_katana_s) and (wire_reeling or (not q_wire_ready and not is_ch_now and p.ammo <= 0)))
	var q_reason: String = stagger_reason if dead_or_stagger else ("未配印" if no_seal else ("缺体" if low_stam_ia else ("收回" if (not hold_katana_s and wire_reeling) else ("空弹" if (not hold_katana_s and p.ammo <= 0) else ""))))
	s_charge.update_slot(
		wid,
		UISumieArt.MIST_GRAY if no_seal else (UISumieArt.GOLD_BRIGHT if (is_ch_now or overcharge_on or q_wire_ready or hold_katana_s) else wcol.lerp(UISumieArt.GOLD_BRIGHT, 0.35)),
		_compact_keycap("charge_throw"),
		q_title,
		0.0 if (no_seal or is_ch_now or q_wire_ready) else throw_cd_ratio,
		0.0 if (no_seal or is_ch_now or q_wire_ready) else throw_cd_sec,
		q_ring,
		q_ring_col,
		q_is_throwing,
		q_wire_ready or overcharge_on,
		q_disabled,
		q_reason,
		q_badge,
		q_badge_col,
		0,
		dt
	)

func _sync_status_chips(specs: Array[Dictionary]) -> void:
	if ui._hud_chips_row == null or ui._hud_hint_lbl == null:
		return
	var key := ""
	for s: Dictionary in specs:
		key += String(s["txt"]) + "|"
	if key == ui._last_chips_key:
		return
	ui._last_chips_key = key
	for ch in ui._hud_chips_row.get_children():
		ch.queue_free()
	if specs.is_empty():
		ui._hud_chips_row.visible = false
		ui._hud_hint_lbl.visible = true
		return
	ui._hud_hint_lbl.visible = false
	ui._hud_chips_row.visible = true
	for s: Dictionary in specs:
		var c: Color = s["col"]
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(c.r * 0.16, c.g * 0.16, c.b * 0.18, 0.88), Color(c.r, c.g, c.b, 0.72), 9, 2, 1, 3, 2))
		var lbl := ui._make_label(String(s["txt"]), 12, c.lightened(0.18), HORIZONTAL_ALIGNMENT_CENTER, true)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(lbl)
		ui._hud_chips_row.add_child(pill)

func _make_hud_summary_pill(txt: String, col: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(
		Color(col.r * 0.16, col.g * 0.16, col.b * 0.20, 0.88),
		Color(col.r, col.g, col.b, 0.78),
		9, 2, 1, 3, 2
	))
	var lbl := ui._make_label(txt, 12, col.lightened(0.24), HORIZONTAL_ALIGNMENT_CENTER, true)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(lbl)
	return pill

func _build_training_panel(root: Control) -> void:
	ui.training_panel = Control.new()
	ui.training_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ui.training_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui.training_panel.offset_left = -310
	ui.training_panel.offset_right = -18
	ui.training_panel.offset_top = 16
	ui.training_panel.offset_bottom = 556
	ui.training_panel.visible = false
	root.add_child(ui.training_panel)

	var card_d := ui._create_sumie_card(GameUI.GOLD, 14, 12, 0.90)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.training_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	(card_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)
	var seal := UISumieWidgets.HankoSeal.new()
	seal.custom_minimum_size = Vector2(26, 26)
	seal.set_seal("演", GameUI.GOLD, 14, false)
	hdr.add_child(seal)
	var hdr_t := ui._make_label("自由演武场", 16, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	hdr_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hdr_t)
	ui._training_collapse_btn = ui._make_button("收起", GameUI.MIST_GRAY, 52, 26, 12)
	ui._training_collapse_btn.pressed.connect(func() -> void:
		if ui._training_body_vb != null:
			var next_vis: bool = not ui._training_body_vb.visible
			ui._training_body_vb.visible = next_vis
			ui._training_collapse_btn.text = "收起" if next_vis else "展开"
			ui.training_panel.offset_bottom = 556 if next_vis else 72
	)
	hdr.add_child(ui._training_collapse_btn)

	ui._training_body_vb = VBoxContainer.new()
	ui._training_body_vb.add_theme_constant_override("separation", 7)
	vb.add_child(ui._training_body_vb)
	var body_vb: VBoxContainer = ui._training_body_vb

	body_vb.add_child(UISumieWidgets.InkDivider.new())

	# 1. Instant 12-Weapon Switcher (Player)
	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 8)
	body_vb.add_child(w_row)
	w_row.add_child(ui._make_label("己方忍具", 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._training_weapon_opt = OptionButton.new()
	ui._training_weapon_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._training_weapon_opt.custom_minimum_size = Vector2(0, 28)
	for i in range(WeaponDefinition.ALL_RANGED_IDS.size()):
		var wid: StringName = WeaponDefinition.ALL_RANGED_IDS[i]
		ui._training_weapon_opt.add_item(CombatTypes.weapon_display_name(wid), i)
	ui._training_weapon_opt.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < WeaponDefinition.ALL_RANGED_IDS.size():
			ui.training_weapon_changed.emit(WeaponDefinition.ALL_RANGED_IDS[idx])
	)
	w_row.add_child(ui._training_weapon_opt)

	# 1B. Sparring Dummy Weapon Switcher (practice against Heavy / Ricochet / Curve / etc.!)
	var dw_row := HBoxContainer.new()
	dw_row.add_theme_constant_override("separation", 8)
	body_vb.add_child(dw_row)
	dw_row.add_child(ui._make_label("陪练忍具", 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._training_dummy_weapon_opt = OptionButton.new()
	ui._training_dummy_weapon_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._training_dummy_weapon_opt.custom_minimum_size = Vector2(0, 28)
	for i2 in range(WeaponDefinition.ALL_RANGED_IDS.size()):
		var dwid: StringName = WeaponDefinition.ALL_RANGED_IDS[i2]
		ui._training_dummy_weapon_opt.add_item(CombatTypes.weapon_display_name(dwid), i2)
	ui._training_dummy_weapon_opt.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < WeaponDefinition.ALL_RANGED_IDS.size():
			ui.training_dummy_weapon_changed.emit(WeaponDefinition.ALL_RANGED_IDS[idx])
	)
	dw_row.add_child(ui._training_dummy_weapon_opt)

	# 1C. Dojo Arena Switcher (practice High Ground, Water Grapple, Ice, Wind!)
	var dm_row := HBoxContainer.new()
	dm_row.add_theme_constant_override("separation", 8)
	body_vb.add_child(dm_row)
	dm_row.add_child(ui._make_label("演武场地", 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._training_map_opt = OptionButton.new()
	ui._training_map_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._training_map_opt.custom_minimum_size = Vector2(0, 28)
	var dojo_maps: Array[StringName] = [
		MapDefinition.MAP_DOJO_COURTYARD,
		MapDefinition.MAP_TENSHU_TERRACE,
		MapDefinition.MAP_ABYSS_BRIDGES,
		MapDefinition.MAP_FROZEN_LAKE,
		MapDefinition.MAP_GALE_CANYON,
	]
	for mi in range(dojo_maps.size()):
		var mid_t: StringName = dojo_maps[mi]
		var mdef_t := MapDefinition.load_map(mid_t)
		ui._training_map_opt.add_item(mdef_t.display_name, mi)
	ui._training_map_opt.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < dojo_maps.size():
			ui.training_map_changed.emit(dojo_maps[idx])
	)
	dm_row.add_child(ui._training_map_opt)

	# 1D. Training Loadout Gear Toggles & Archetype Preset (practice bare-blade deflect / no-boots footwork!)
	var gp_row := HBoxContainer.new()
	gp_row.add_theme_constant_override("separation", 8)
	body_vb.add_child(gp_row)
	gp_row.add_child(ui._make_label("忍装流派", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._training_preset_opt = OptionButton.new()
	ui._training_preset_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._training_preset_opt.custom_minimum_size = Vector2(0, 26)
	var tr_presets: Array[Dictionary] = LoadoutGear.get_archetype_presets()
	for pi_t in range(tr_presets.size()):
		var pm_t: Dictionary = tr_presets[pi_t]
		ui._training_preset_opt.add_item(String(pm_t["name"]), pi_t)
	ui._training_preset_opt.item_selected.connect(func(idx: int) -> void:
		var ps_all: Array[Dictionary] = LoadoutGear.get_archetype_presets()
		if idx >= 0 and idx < ps_all.size():
			var raw_g: Array = ps_all[idx]["gear"]
			var clean_g: Array[StringName] = LoadoutGear.sanitize_gear_ids(raw_g)
			sync_training_gear_ui(clean_g)
			ui.training_gear_changed.emit(clean_g)
	)
	gp_row.add_child(ui._training_preset_opt)

	var gear_row := HBoxContainer.new()
	gear_row.add_theme_constant_override("separation", 4)
	body_vb.add_child(gear_row)
	ui._training_gear_btns.clear()
	for gid_t: StringName in LoadoutGear.ALL_GEAR_IDS:
		var gm_t: Dictionary = LoadoutGear.get_gear_meta(gid_t)
		var gbtn := ui._make_button(String(gm_t["name"]), GameUI.GOLD, 82, 26, 11)
		gbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gbtn.tooltip_text = String(gm_t["desc"])
		gbtn.pressed.connect(func() -> void:
			var next_g: Array[StringName] = []
			for g_chk: StringName in LoadoutGear.ALL_GEAR_IDS:
				var b_chk: Button = ui._training_gear_btns.get(g_chk, null)
				var is_on: bool = bool(b_chk.get_meta("gear_on", false)) if b_chk != null else false
				if g_chk == gid_t:
					is_on = not is_on
				if is_on:
					next_g.append(g_chk)
			sync_training_gear_ui(next_g)
			ui.training_gear_changed.emit(next_g)
		)
		gear_row.add_child(gbtn)
		ui._training_gear_btns[gid_t] = gbtn

	# 2. Training Partner Modes
	body_vb.add_child(ui._make_label("木人 / 陪练模式", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true))
	var m_grid := GridContainer.new()
	m_grid.columns = 3
	m_grid.add_theme_constant_override("h_separation", 4)
	m_grid.add_theme_constant_override("v_separation", 4)
	body_vb.add_child(m_grid)
	for md_t: Dictionary in [
		{"id": &"static", "txt": "静立木人"},
		{"id": &"patrol", "txt": "巡逻木人"},
		{"id": &"guard", "txt": "挥刀戒备"},
		{"id": &"instructor", "txt": "发镖练弹"},
		{"id": &"sparring", "txt": "实战陪练"},
	]:
		var m_id: StringName = md_t["id"]
		var mb := ui._make_button(String(md_t["txt"]), GameUI.CYAN, 78, 28, 12)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.pressed.connect(func() -> void:
			_refresh_training_mode_btns(m_id)
			ui.training_dummy_mode_changed.emit(m_id)
		)
		m_grid.add_child(mb)
		ui._training_mode_btns[m_id] = mb

	# 3. Sandbox Helpers
	ui._training_chk_parry = CheckButton.new()
	ui._training_chk_parry.text = "显示弹反时机光环"
	ui._training_chk_parry.add_theme_font_size_override("font_size", 13)
	ui._training_chk_parry.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
	ui._training_chk_parry.toggled.connect(func(b: bool) -> void: ui.training_option_changed.emit(&"parry_assist", b))
	body_vb.add_child(ui._training_chk_parry)

	ui._training_chk_ammo = CheckButton.new()
	ui._training_chk_ammo.text = "无限备弹（仅演武场）"
	ui._training_chk_ammo.add_theme_font_size_override("font_size", 13)
	ui._training_chk_ammo.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
	ui._training_chk_ammo.toggled.connect(func(b: bool) -> void: ui.training_option_changed.emit(&"inf_ammo", b))
	body_vb.add_child(ui._training_chk_ammo)

	ui._training_chk_stam = CheckButton.new()
	ui._training_chk_stam.text = "快速自动回体"
	ui._training_chk_stam.add_theme_font_size_override("font_size", 13)
	ui._training_chk_stam.add_theme_color_override("font_color", GameUI.PAPER_WHITE)
	ui._training_chk_stam.toggled.connect(func(b: bool) -> void: ui.training_option_changed.emit(&"auto_stam", b))
	body_vb.add_child(ui._training_chk_stam)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	body_vb.add_child(act_row)
	var btn_rst := ui._make_button("重置站位 (R)", GameUI.GOLD, 110, 32, 13)
	btn_rst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rst.pressed.connect(func() -> void: ui.training_reset_requested.emit())
	act_row.add_child(btn_rst)
	var btn_exit := ui._make_button("返回主菜单", GameUI.VERMILION, 110, 32, 13)
	btn_exit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_exit.pressed.connect(func() -> void: ui.return_to_menu_requested.emit())
	act_row.add_child(btn_exit)

func show_training_hud(start_weapon: StringName, start_mode: StringName) -> void:
	ui.show_hud()
	if ui.training_panel != null:
		ui.training_panel.visible = true
	if ui._training_weapon_opt != null:
		var idx: int = WeaponDefinition.ALL_RANGED_IDS.find(start_weapon)
		if idx >= 0:
			ui._training_weapon_opt.select(idx)
	_refresh_training_mode_btns(start_mode)
	if ui._training_chk_parry != null:
		ui._training_chk_parry.set_pressed_no_signal(true)
	if ui._training_chk_ammo != null:
		ui._training_chk_ammo.set_pressed_no_signal(false)
	if ui._training_chk_stam != null:
		ui._training_chk_stam.set_pressed_no_signal(true)

func hide_training_panel() -> void:
	if ui.training_panel != null:
		ui.training_panel.visible = false

func sync_training_gear_ui(gear_ids: Array[StringName]) -> void:
	var clean: Array[StringName] = LoadoutGear.sanitize_gear_ids(gear_ids)
	for gid_t: StringName in LoadoutGear.ALL_GEAR_IDS:
		var gb: Button = ui._training_gear_btns.get(gid_t, null)
		if gb != null:
			var is_on: bool = (gid_t in clean)
			gb.set_meta("gear_on", is_on)
			ui._apply_toggle_style(gb, is_on, GameUI.GOLD, 6, 3)

func trigger_skill_slot_locked_shake(gear_id: StringName) -> void:
	if ui._hud_skill_slots.size() < 4:
		return
	if gear_id == LoadoutGear.GEAR_DASH and ui._hud_skill_slots[1] != null:
		ui._hud_skill_slots[1].trigger_locked_shake()
	elif gear_id == LoadoutGear.GEAR_CHARGE and ui._hud_skill_slots[3] != null:
		ui._hud_skill_slots[3].trigger_locked_shake()
	elif gear_id == LoadoutGear.GEAR_GUARD and ui._hud_skill_slots[0] != null:
		ui._hud_skill_slots[0].trigger_locked_shake()

func _refresh_training_mode_btns(active_mode: StringName) -> void:
	for k: StringName in ui._training_mode_btns.keys():
		var b: Button = ui._training_mode_btns[k]
		ui._apply_toggle_style(b, k == active_mode, GameUI.CYAN, 6, 3)

func clear_kill_feed() -> void:
	for e: Dictionary in ui._kill_feed_entries:
		var node: Control = e.get("node", null)
		if is_instance_valid(node):
			node.queue_free()
	ui._kill_feed_entries.clear()

func push_kill_feed(
	killer_name: String,
	killer_col: Color,
	weapon_name: String,
	victim_name: String,
	victim_col: Color,
	is_self: bool = false
) -> void:
	if ui._hud_kill_feed_box == null:
		return
	while ui._kill_feed_entries.size() >= 3:
		var old: Dictionary = ui._kill_feed_entries[0]
		if is_instance_valid(old["node"]):
			(old["node"] as Control).queue_free()
		ui._kill_feed_entries.remove_at(0)
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.045, 0.055, 0.078, 0.86), Color(killer_col.r, killer_col.g, killer_col.b, 0.65), 10, 4, 1, 3, 2))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)
	if is_self:
		row.add_child(ui._make_label(victim_name, 13, victim_col.lightened(0.18), HORIZONTAL_ALIGNMENT_LEFT, true))
		row.add_child(ui._make_label("误中自身 %s" % weapon_name, 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT))
	else:
		row.add_child(ui._make_label(killer_name, 13, killer_col.lightened(0.18), HORIZONTAL_ALIGNMENT_LEFT, true))
		row.add_child(ui._make_label("─ %s ─▶" % weapon_name, 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER))
		row.add_child(ui._make_label(victim_name, 13, victim_col.lightened(0.18), HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._hud_kill_feed_box.add_child(pill)
	ui._kill_feed_entries.append({"node": pill, "timer": 3.6})

func update_lethal_callout(screen_pos: Vector2, vis_flag: bool, text: String = "", col: Color = GameUI.VERMILION) -> void:
	if ui._hud_lethal_callout == null or ui._hud_lethal_callout_lbl == null:
		return
	ui._hud_lethal_callout.visible = vis_flag and not text.is_empty()
	if not ui._hud_lethal_callout.visible:
		return
	ui._hud_lethal_callout_lbl.text = text
	ui._hud_lethal_callout_lbl.add_theme_color_override("font_color", col.lightened(0.15))
	ui._hud_lethal_callout.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.05, 0.055, 0.075, 0.90), col, 12, 4, 1, 3, 2))
	var sz: Vector2 = ui._hud_lethal_callout.get_combined_minimum_size()
	var vp_sz: Vector2 = ui.get_viewport().get_visible_rect().size
	var px: float = clampf(screen_pos.x - sz.x * 0.5, 16.0, maxf(16.0, vp_sz.x - sz.x - 16.0))
	var py: float = clampf(screen_pos.y - sz.y - 14.0, 76.0, maxf(76.0, vp_sz.y - sz.y - 120.0))
	ui._hud_lethal_callout.position = Vector2(px, py)

func show_item_announcement(msg: String, col: Color = GameUI.GOLD) -> void:
	if ui._hud_item_pill == null or ui._hud_item_lbl == null:
		return
	ui._hud_item_lbl.text = msg
	ui._hud_item_lbl.add_theme_color_override("font_color", col.lightened(0.12))
	var sb := UISumieArt.make_flat_box(Color(0.055, 0.065, 0.088, 0.88), Color(col.r, col.g, col.b, 0.78), 18, 6, 1, 4, 2)
	ui._hud_item_pill.add_theme_stylebox_override("panel", sb)
	ui._hud_item_pill.modulate.a = 1.0
	ui._hud_item_pill.visible = true
	ui._item_banner_timer = 2.8

func show_transient_alert(msg: String, col: Color = GameUI.VERMILION) -> void:
	if ui._hud_alert_pill == null or ui._hud_alert_lbl == null:
		return
	ui._hud_alert_lbl.text = msg
	ui._hud_alert_lbl.add_theme_color_override("font_color", col.lightened(0.18))
	var sb := UISumieArt.make_flat_box(Color(0.12, 0.05, 0.055, 0.88), col, 16, 5, 1, 4, 2)
	ui._hud_alert_pill.add_theme_stylebox_override("panel", sb)
	ui._hud_alert_pill.modulate.a = 1.0
	ui._hud_alert_pill.visible = true
	ui._alert_timer = 1.15

func show_kill_streak_banner(title_cn: String, title_en: String, col: Color = GameUI.VERMILION) -> void:
	if ui._hud_streak_wrap == null or ui._hud_streak_cn_lbl == null or ui._hud_streak_en_lbl == null:
		return
	if ui._hud_full_scoreboard_open:
		return
	# Clear transient item announcement pill so kill-streak banner never overlaps!
	if ui._hud_item_pill != null:
		ui._hud_item_pill.visible = false
		ui._item_banner_timer = 0.0
	ui._hud_streak_cn_lbl.text = title_cn
	ui._hud_streak_cn_lbl.add_theme_color_override("font_color", col.lightened(0.22))
	ui._hud_streak_en_lbl.text = "✦  %s  ✦" % title_en
	ui._hud_streak_en_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
	if ui._hud_streak_bg != null and ui._hud_streak_bg.material is ShaderMaterial:
		(ui._hud_streak_bg.material as ShaderMaterial).set_shader_parameter("accent_color", col)
	ui._hud_streak_wrap.modulate.a = 1.0
	ui._hud_streak_wrap.visible = true
	ui._streak_banner_timer = 2.35
	ui._animate_slash_reveal(ui._hud_streak_bg, ui._hud_streak_wrap)

func set_full_scoreboard_open(open_f: bool) -> void:
	ui._hud_full_scoreboard_open = open_f
	ui._hud_multi_strip_sig = ""
	ui._hud_full_scoreboard_sig = ""
	if ui._hud_full_scoreboard_panel != null:
		ui._hud_full_scoreboard_panel.visible = open_f and ui.hud_root != null and ui.hud_root.visible
		ui._hud_full_scoreboard_panel.z_index = 20
	if open_f and ui._hud_streak_wrap != null:
		ui._hud_streak_wrap.visible = false

func set_bottom_dock_suppressed(suppressed: bool) -> void:
	ui._hud_dock_suppressed = suppressed
	if ui._hud_bot_frame != null:
		ui._hud_bot_frame.visible = not suppressed

