class_name UIPrepDrawersModule
extends RefCounted

## Character/weapon pickers, legacy drawers, rules popover, map-switch preview & loadout refresh.

var ui: GameUI

func _init(p_ui: GameUI) -> void:
	ui = p_ui

func _build_char_picker_modal(parent: Control) -> void:
	ui._char_picker_modal = Control.new()
	ui._char_picker_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._char_picker_modal.visible = false
	parent.add_child(ui._char_picker_modal)

	var dim := Button.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.flat = true
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.015, 0.02, 0.035, 0.72)
	dim.add_theme_stylebox_override("normal", dsb)
	dim.add_theme_stylebox_override("hover", dsb)
	dim.add_theme_stylebox_override("pressed", dsb)
	dim.pressed.connect(func() -> void: ui._char_picker_modal.visible = false)
	ui._char_picker_modal.add_child(dim)

	var card_d := ui._create_sumie_card(GameUI.GOLD, 18, 14, 0.96)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -430
	card.offset_right = 430
	card.offset_top = -280
	card.offset_bottom = 280
	ui._char_picker_modal.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	(card_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	ui._char_picker_title = ui._make_label("选择角色（20位）", 20, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	ui._char_picker_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ui._char_picker_title)
	var btn_close := ui._make_button("✕ 关闭", GameUI.MIST_GRAY, 76, 30, 12)
	btn_close.pressed.connect(func() -> void: ui._char_picker_modal.visible = false)
	hdr.add_child(btn_close)

	var f_row := HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 6)
	vb.add_child(f_row)
	ui._char_picker_filter_btns.clear()
	for ff: Dictionary in [
		{"id": NinjaSkinDefinition.FACTION_ALL, "txt": "全部 (20)"},
		{"id": NinjaSkinDefinition.FACTION_SHADOW, "txt": "影流"},
		{"id": NinjaSkinDefinition.FACTION_BUDO, "txt": "武道"},
		{"id": NinjaSkinDefinition.FACTION_YOKAI, "txt": "鬼神"},
		{"id": NinjaSkinDefinition.FACTION_MYSTIC, "txt": "奇门"},
	]:
		var fid: StringName = ff["id"]
		var fb := ui._make_button(String(ff["txt"]), GameUI.GOLD, 80, 28, 12)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.pressed.connect(func() -> void:
			ui._char_picker_filter = fid
			_populate_char_picker_modal()
		)
		f_row.add_child(fb)
		ui._char_picker_filter_btns[fid] = fb

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	ui._char_picker_grid = GridContainer.new()
	ui._char_picker_grid.columns = 4
	ui._char_picker_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._char_picker_grid.add_theme_constant_override("h_separation", 8)
	ui._char_picker_grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(ui._char_picker_grid)

func _open_char_picker_modal() -> void:
	if ui._char_picker_modal == null:
		return
	_populate_char_picker_modal()
	ui._char_picker_modal.visible = true

func _populate_char_picker_modal() -> void:
	if ui._char_picker_grid == null:
		return
	for ch in ui._char_picker_grid.get_children():
		ch.queue_free()
	for fid: StringName in ui._char_picker_filter_btns.keys():
		ui._apply_toggle_style(ui._char_picker_filter_btns[fid], fid == ui._char_picker_filter, GameUI.GOLD, 6, 3)

	var sl := ui._get_selected_slot()
	var is_ai_slot: bool = (sl != null and sl.is_ai)
	if ui._char_picker_title != null:
		ui._char_picker_title.text = "选择电脑固定角色（20位全开放 · 附招牌飞镖与默认配点）" if is_ai_slot else "选择主角（影流试炼解锁更多角色）"

	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		var sd := NinjaSkinDefinition.load_skin(sid)
		if ui._char_picker_filter != NinjaSkinDefinition.FACTION_ALL and sd.faction_id != ui._char_picker_filter:
			continue
		var pr := AiCharacterPreset.load_preset(sid)
		var is_unl: bool = true if is_ai_slot else AppSettings.is_skin_unlocked(sid, false)
		var is_cur: bool = (sl != null and not (sl.is_ai and sl.is_random_ai) and sl.skin_id == sid)
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(180, 62)
		ui._apply_toggle_style(btn, is_cur, GameUI.CYAN if not is_ai_slot else GameUI.GOLD, 6, 4)
		var sid_cap: StringName = sid
		btn.pressed.connect(func() -> void:
			ui.ui_click_sfx.emit()
			if not is_unl:
				ui.show_lobby_toast("角色「%s」未解锁：%s" % [sd.display_name, sd.unlock_hint], GameUI.VERMILION)
				return
			var cur_sl := ui._get_selected_slot()
			if cur_sl != null:
				if cur_sl.is_ai:
					cur_sl.apply_ai_preset(sid_cap, ui.selected_budget, ui.build_config)
					if cur_sl.actor_id == 2:
						ui.selected_ai_skin = cur_sl.skin_id
						ui.selected_ai_weapon = cur_sl.weapon_id
				else:
					ui.selected_player_skin = sid_cap
					cur_sl.skin_id = sid_cap
				ui._persist_builds()
				ui.skin_changed.emit(cur_sl.actor_id, cur_sl.skin_id)
				ui.weapon_preview_changed.emit(cur_sl.actor_id, cur_sl.weapon_id)
				ui._refresh_mode_and_roster_ui()
				ui.prep_roster_changed.emit(ui.get_active_match_config())
			ui._char_picker_modal.visible = false
		)
		ui._attach_hover_feedback(btn)

		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 8
		hb.offset_right = -8
		hb.offset_top = 4
		hb.offset_bottom = -4
		hb.add_theme_constant_override("separation", 8)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hb)

		var pt := UISumieWidgets.CharacterPortraitIcon.new()
		pt.custom_minimum_size = Vector2(40, 40)
		pt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pt.set_character(sid, not is_unl, is_cur)
		hb.add_child(pt)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(tv)
		var nm := ui._make_label(pr.short_name if is_unl else "🔒 未解", 13, Color.WHITE if is_cur else (GameUI.PAPER_WHITE if is_unl else GameUI.MIST_GRAY), HORIZONTAL_ALIGNMENT_LEFT, true)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(nm)
		var sub := ui._make_label("%s · %s" % [CombatTypes.weapon_display_name(pr.weapon_id), pr.archetype_tag] if is_unl else sd.unlock_hint, 10, UISumieArt.GOLD_BRIGHT if is_cur else GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(sub)

		ui._char_picker_grid.add_child(btn)

func _build_weapon_picker_modal(parent: Control) -> void:
	ui._weapon_picker_modal = Control.new()
	ui._weapon_picker_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._weapon_picker_modal.visible = false
	parent.add_child(ui._weapon_picker_modal)

	var dim := Button.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.flat = true
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.015, 0.02, 0.035, 0.72)
	dim.add_theme_stylebox_override("normal", dsb)
	dim.add_theme_stylebox_override("hover", dsb)
	dim.add_theme_stylebox_override("pressed", dsb)
	dim.pressed.connect(func() -> void: ui._weapon_picker_modal.visible = false)
	ui._weapon_picker_modal.add_child(dim)

	var card_d := ui._create_sumie_card(GameUI.CYAN, 18, 14, 0.96)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -390
	card.offset_right = 390
	card.offset_top = -255
	card.offset_bottom = 255
	ui._weapon_picker_modal.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	(card_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	ui._weapon_picker_title = ui._make_label("选择飞镖忍具（%d式）" % WeaponDefinition.ALL_RANGED_IDS.size(), 20, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	ui._weapon_picker_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ui._weapon_picker_title)
	var btn_close := ui._make_button("✕ 关闭", GameUI.MIST_GRAY, 76, 30, 12)
	btn_close.pressed.connect(func() -> void: ui._weapon_picker_modal.visible = false)
	hdr.add_child(btn_close)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	ui._weapon_picker_grid = GridContainer.new()
	ui._weapon_picker_grid.columns = 2
	ui._weapon_picker_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._weapon_picker_grid.add_theme_constant_override("h_separation", 8)
	ui._weapon_picker_grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(ui._weapon_picker_grid)

func _open_weapon_picker_modal(slot_idx: int = 0) -> void:
	if ui._weapon_picker_modal == null or ui._weapon_picker_grid == null:
		return
	ui._weapon_picker_slot_idx = clampi(slot_idx, 0, AppSettings.MAX_WEAPON_SLOTS - 1)
	for ch in ui._weapon_picker_grid.get_children():
		ch.queue_free()
	var sl := ui._get_selected_slot()
	var is_ai_slot: bool = (sl != null and sl.is_ai)
	var cur_loadout: Array[StringName] = sl.get_weapon_loadout() if sl != null else [&"straight"]
	var editing_idx: int = ui._weapon_picker_slot_idx
	var cur_slot_wid: StringName = cur_loadout[editing_idx] if editing_idx < cur_loadout.size() else &""
	var rem_slots: int = sl.get_remaining_free_slots() if sl != null else 0
	var is_adding_new_extra: bool = (editing_idx >= cur_loadout.size())
	if ui._weapon_picker_title != null:
		var who_lbl: String = "电脑" if is_ai_slot else "主角"
		if editing_idx == 0:
			ui._weapon_picker_title.text = "为%s更换主镖（固有 · 不占行囊槽）" % who_lbl
		else:
			ui._weapon_picker_title.text = "为%s配置副镖 [%d]（占 1 槽 · 剩余 %d/%d 槽）" % [who_lbl, editing_idx + 1, rem_slots, LoadoutGear.MAX_FREE_SLOTS]

	# Optional Clear Slot card when editing a filled secondary slot (always keep >= 1 weapon!)
	if sl != null and editing_idx > 0 and editing_idx < cur_loadout.size() and cur_loadout.size() > 1:
		var clr_btn := Button.new()
		clr_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clr_btn.custom_minimum_size = Vector2(320, 44)
		ui._apply_toggle_style(clr_btn, false, GameUI.VERMILION, 8, 5)
		clr_btn.text = "✕ 卸下副镖 [%d]（当前：%s · 返还 1 槽）" % [editing_idx + 1, CombatTypes.weapon_display_name(cur_slot_wid)]
		clr_btn.pressed.connect(func() -> void:
			ui.ui_click_sfx.emit()
			var cur_sl := ui._get_selected_slot()
			if cur_sl != null and cur_sl.clear_weapon_slot(editing_idx):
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
				ui._refresh_mode_and_roster_ui()
				ui.prep_roster_changed.emit(ui.get_active_match_config())
			ui._weapon_picker_modal.visible = false
		)
		ui._weapon_picker_grid.add_child(clr_btn)
		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(10, 44)
		ui._weapon_picker_grid.add_child(spacer)

	if is_adding_new_extra and rem_slots <= 0:
		var full_lbl := ui._make_label("⚠ 行囊 3 槽已满！请先卸下 1 件忍装（护腕/忍履/蓄势印）或其他副镖后再添加新副镖。", 12, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
		full_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		ui._weapon_picker_grid.add_child(full_lbl)
		var sp_f := Control.new()
		sp_f.custom_minimum_size = Vector2(10, 20)
		ui._weapon_picker_grid.add_child(sp_f)

	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		var wdef := WeaponDefinition.create_default(wid)
		var equipped_at: int = cur_loadout.find(wid)
		var is_cur_slot: bool = (equipped_at == editing_idx)
		var is_other_slot: bool = (equipped_at >= 0 and equipped_at != editing_idx)
		var blocked_by_full: bool = is_adding_new_extra and rem_slots <= 0 and not is_other_slot
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(320, 56)
		btn.disabled = blocked_by_full
		ui._apply_toggle_style(btn, is_cur_slot or is_other_slot, GameUI.CYAN if is_cur_slot else (GameUI.GOLD if is_other_slot else GameUI.MIST_GRAY), 8, 5)
		var wid_cap: StringName = wid
		btn.pressed.connect(func() -> void:
			ui.ui_click_sfx.emit()
			var cur_sl := ui._get_selected_slot()
			if cur_sl != null:
				if cur_sl.set_weapon_slot(editing_idx, wid_cap):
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
					ui._refresh_mode_and_roster_ui()
					ui.prep_roster_changed.emit(ui.get_active_match_config())
			ui._weapon_picker_modal.visible = false
		)
		ui._attach_hover_feedback(btn)

		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 10
		hb.offset_right = -10
		hb.offset_top = 4
		hb.offset_bottom = -4
		hb.add_theme_constant_override("separation", 10)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(hb)

		var ic := UISumieWidgets.WeaponGlyphIcon.new()
		ic.set_weapon(wid, UISumieArt.CYAN_BRIGHT if is_cur_slot else (UISumieArt.GOLD_BRIGHT if is_other_slot else wdef.accent_color), is_cur_slot or is_other_slot)
		ic.custom_minimum_size = Vector2(30, 30)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ic)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(tv)
		var badge: String = "  ✓ 当前槽%d" % (editing_idx + 1) if is_cur_slot else ("  ⇄ 槽%d（点击互换）" % (equipped_at + 1) if is_other_slot else "")
		var wn := ui._make_label(CombatTypes.weapon_display_name(wid) + badge, 13, Color.WHITE if is_cur_slot else (UISumieArt.GOLD_BRIGHT if is_other_slot else GameUI.PAPER_WHITE), HORIZONTAL_ALIGNMENT_LEFT, true)
		wn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(wn)
		var wd := ui._make_label("%d发 · %s" % [wdef.max_ammo, wdef.short_description], 10, UISumieArt.GOLD_BRIGHT if is_cur_slot else GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
		wd.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		wd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(wd)

		ui._weapon_picker_grid.add_child(btn)
	ui._weapon_picker_modal.visible = true

func _build_map_switch_preview_modal(parent: Control) -> void:
	ui._map_switch_preview_panel = Control.new()
	ui._map_switch_preview_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._map_switch_preview_panel.visible = false
	parent.add_child(ui._map_switch_preview_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.02, 0.035, 0.68)
	ui._map_switch_preview_panel.add_child(dim)

	var card_d := ui._create_sumie_card(GameUI.GOLD, 24, 18, 0.96)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -330
	card.offset_right = 330
	card.offset_top = -255
	card.offset_bottom = 255
	ui._map_switch_preview_panel.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	(card_d["content"] as MarginContainer).add_child(vb)

	ui._map_switch_title_lbl = ui._make_label("切图阵容适配预览", 22, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	vb.add_child(ui._map_switch_title_lbl)

	ui._map_switch_sub_lbl = ui._make_label("", 12, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	ui._map_switch_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(ui._map_switch_sub_lbl)

	vb.add_child(UISumieWidgets.InkDivider.new())

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	ui._map_switch_list_box = VBoxContainer.new()
	ui._map_switch_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._map_switch_list_box.add_theme_constant_override("separation", 6)
	sc.add_child(ui._map_switch_list_box)

	ui._map_switch_status_lbl = ui._make_label("", 12, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._map_switch_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(ui._map_switch_status_lbl)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_END
	act_row.add_theme_constant_override("separation", 10)
	vb.add_child(act_row)

	var btn_cancel := ui._make_button("取消（保留原图原阵容）", GameUI.MIST_GRAY, 210, 40, 14)
	btn_cancel.pressed.connect(ui.cancel_map_switch_preview)
	act_row.add_child(btn_cancel)

	ui._map_switch_confirm_btn = ui._make_button("确认切图并应用", GameUI.VERMILION, 190, 40, 14, true)
	ui._map_switch_confirm_btn.pressed.connect(ui.confirm_map_switch_preview)
	act_row.add_child(ui._map_switch_confirm_btn)

func _show_map_switch_preview_modal() -> void:
	if ui._map_switch_preview_panel == null or ui._pending_switch_map_id == &"":
		return
	var cur_m := MapDefinition.load_map(ui.selected_map_id)
	var dst_m := MapDefinition.load_map(ui._pending_switch_map_id)
	var cfg := ui.get_active_match_config()
	ui._pending_switch_preview = cfg.preview_map_adaptation(dst_m, ui._pending_switch_leave_uids)

	ui._map_switch_title_lbl.text = "切图适配预览 · %s → %s" % [cur_m.display_name, dst_m.display_name]
	ui._map_switch_sub_lbl.text = "目标地图上限：%d 人 · %d 阵营（当前 %d 人）。以下列出需换队或暂离的具体成员；点击 AI 席位可调整留队/暂离名单，取消将完整保留原图、原阵容和配装。" % [
		dst_m.max_actors, dst_m.max_factions, cfg.slots.size()
	]
	for ch in ui._map_switch_list_box.get_children():
		ch.queue_free()

	var removed: Array = ui._pending_switch_preview.get("removed_slots", [])
	var moved: Array = ui._pending_switch_preview.get("moved_slots", [])
	var adapted_cfg: MatchModeConfig = ui._pending_switch_preview.get("adapted_config", null)

	if not removed.is_empty():
		ui._map_switch_list_box.add_child(ui._make_label("将暂离的成员（%d 人）" % removed.size(), 13, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true))
		for rm_v in removed:
			var rm: Dictionary = rm_v
			var uid_r: int = int(rm["slot_uid"])
			var from_t: int = int(rm["from_team"])
			var row_p := PanelContainer.new()
			row_p.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.14, 0.055, 0.06, 0.85), Color(GameUI.VERMILION.r, GameUI.VERMILION.g, GameUI.VERMILION.b, 0.55), 10, 4, 1, 3, 2))
			var rh := HBoxContainer.new()
			rh.add_theme_constant_override("separation", 8)
			row_p.add_child(rh)
			var t_str: String = "混战" if from_t <= 0 else FactionPalette.get_team_short_with_num(from_t)
			var l_rm := ui._make_label("暂离 · %s（原 %s · %s）" % [String(rm["name"]), t_str, CombatTypes.weapon_display_name(rm["weapon_id"])], 12, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
			l_rm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rh.add_child(l_rm)
			var btn_keep := ui._make_button("改留队", GameUI.CYAN, 72, 24, 11)
			btn_keep.pressed.connect(func() -> void:
				ui._pending_switch_leave_uids.erase(uid_r)
				# Pick a currently-kept AI to swap into leave list
				if adapted_cfg != null:
					for s_k: MatchModeConfig.ActorSlot in adapted_cfg.slots:
						if s_k.is_ai and not (s_k.slot_uid in ui._pending_switch_leave_uids):
							ui._pending_switch_leave_uids.append(s_k.slot_uid)
							break
				_show_map_switch_preview_modal()
			)
			rh.add_child(btn_keep)
			ui._map_switch_list_box.add_child(row_p)

	if not moved.is_empty():
		ui._map_switch_list_box.add_child(ui._make_label("将换队的成员（%d 人）" % moved.size(), 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true))
		for mv_v in moved:
			var mv: Dictionary = mv_v
			var ft: int = int(mv["from_team"])
			var tt: int = int(mv["to_team"])
			var row_m := PanelContainer.new()
			row_m.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.11, 0.09, 0.045, 0.85), Color(GameUI.GOLD.r, GameUI.GOLD.g, GameUI.GOLD.b, 0.55), 10, 4, 1, 3, 2))
			var ft_s: String = "混战" if ft <= 0 else FactionPalette.get_team_short_with_num(ft)
			var tt_s: String = "混战" if tt <= 0 else FactionPalette.get_team_short_with_num(tt)
			var who_s: String = ("★ 我·" + String(mv["name"])) if not bool(mv["is_ai"]) else String(mv["name"])
			row_m.add_child(ui._make_label("换队 · %s：%s  →  %s" % [who_s, ft_s, tt_s], 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true))
			ui._map_switch_list_box.add_child(row_m)

	var v_res: Dictionary = ui._pending_switch_preview.get("validation", {"ok": true, "reason": ""})
	if bool(v_res.get("ok", true)):
		ui._map_switch_status_lbl.text = "✦ 适配后阵容已通过「%s」全回合出生校验，可直接开战。" % dst_m.display_name
		ui._map_switch_status_lbl.add_theme_color_override("font_color", UISumieArt.CYAN_BRIGHT)
	else:
		ui._map_switch_status_lbl.text = "⚠ 适配后仍需微调：%s" % String(v_res.get("reason", ""))
		ui._map_switch_status_lbl.add_theme_color_override("font_color", UISumieArt.VERMILION_BRIGHT)

	ui._map_switch_preview_panel.visible = true
	ui._animate_panel_in(ui._map_switch_preview_panel)

func _build_rules_popover(parent: Control) -> void:
	ui._rules_backdrop = Button.new()
	ui._rules_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui._rules_backdrop.offset_top = 56
	ui._rules_backdrop.flat = true
	var r_emp := StyleBoxFlat.new()
	r_emp.bg_color = Color(0.01, 0.015, 0.025, 0.18)
	ui._rules_backdrop.add_theme_stylebox_override("normal", r_emp)
	ui._rules_backdrop.add_theme_stylebox_override("hover", r_emp)
	ui._rules_backdrop.add_theme_stylebox_override("pressed", r_emp)
	ui._rules_backdrop.add_theme_stylebox_override("focus", r_emp)
	ui._rules_backdrop.visible = false
	ui._rules_backdrop.pressed.connect(func() -> void: ui.set_rules_popover_open(false))
	parent.add_child(ui._rules_backdrop)

	var pop_d := ui._create_sumie_card(GameUI.GOLD, 16, 14, 0.96)
	ui._rules_popover = pop_d["frame"]
	ui._rules_popover.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ui._rules_popover.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui._rules_popover.offset_left = -404
	ui._rules_popover.offset_right = -20
	ui._rules_popover.offset_top = 60
	ui._rules_popover.offset_bottom = 398
	ui._rules_popover.visible = false
	parent.add_child(ui._rules_popover)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	(pop_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var ttl := ui._make_label("战场规则与视觉辨识", 16, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ttl)
	var btn_cl := ui._make_button("✕", GameUI.MIST_GRAY, 30, 26, 13)
	btn_cl.pressed.connect(func() -> void: ui.set_rules_popover_open(false))
	hdr.add_child(btn_cl)

	var div := UISumieWidgets.InkDivider.new()
	div.accent_color = GameUI.GOLD
	vb.add_child(div)

	# 1. Attribute Point Budget
	vb.add_child(ui._make_label("忍道配点池（双方及全部 AI 严格同预算）", 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 6)
	vb.add_child(b_row)
	for bs: Dictionary in [
		{"val": BuildConfig.BUDGET_PURE, "txt": "0点纯净"},
		{"val": BuildConfig.BUDGET_STANDARD, "txt": "10点标准"},
		{"val": BuildConfig.BUDGET_TURBO, "txt": "18点狂飙"},
	]:
		var bv: int = int(bs["val"])
		var bb := ui._make_button(String(bs["txt"]), GameUI.GOLD, 92, 32, 13)
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.pressed.connect(func() -> void: ui._set_budget(bv))
		b_row.add_child(bb)
		ui.budget_btns[bv] = bb

	# 2. Combat Rule Switches
	vb.add_child(ui._make_label("战斗规则（全员对称公平）", 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	var sw_grid := GridContainer.new()
	sw_grid.columns = 2
	sw_grid.add_theme_constant_override("h_separation", 8)
	sw_grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(sw_grid)

	ui.btn_toggle_items = ui._make_button("残月降符 · 开", GameUI.CYAN, 150, 32, 12)
	ui.btn_toggle_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.btn_toggle_items.tooltip_text = "开启/关闭战中「残月降符」随机灵符道具"
	ui.btn_toggle_items.pressed.connect(func() -> void:
		ui.arena_items_enabled = not ui.arena_items_enabled
		ui._persist_builds()
		_refresh_build_ui()
		_refresh_rules_summary_button()
	)
	sw_grid.add_child(ui.btn_toggle_items)

	ui.btn_toggle_parry_rule = ui._make_button("弹反: 标准 220ms", GameUI.GOLD, 150, 32, 12)
	ui.btn_toggle_parry_rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.btn_toggle_parry_rule.tooltip_text = "切换全员对称的完美弹反窗口：标准 220ms / 严苛 150ms / 宽容 300ms"
	ui.btn_toggle_parry_rule.pressed.connect(func() -> void:
		match AppSettings.parry_rule_mode:
			&"standard": AppSettings.parry_rule_mode = &"strict"
			&"strict": AppSettings.parry_rule_mode = &"relaxed"
			_: AppSettings.parry_rule_mode = &"standard"
		AppSettings.save_settings()
		_refresh_build_ui()
		_refresh_rules_summary_button()
	)
	sw_grid.add_child(ui.btn_toggle_parry_rule)

	ui.btn_toggle_melee = ui._make_button("左键普攻 · 常驻", GameUI.VERMILION, 150, 32, 12)
	ui.btn_toggle_melee.visible = false
	sw_grid.add_child(ui.btn_toggle_melee)

	ui._btn_toggle_ff = ui._make_button("友伤 · 关", GameUI.CYAN, 150, 32, 12)
	ui._btn_toggle_ff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._btn_toggle_ff.tooltip_text = "组队阵营战中，是否允许队友飞镖与忍刀互相伤害"
	ui._btn_toggle_ff.pressed.connect(func() -> void:
		AppSettings.friendly_fire_enabled = not AppSettings.friendly_fire_enabled
		AppSettings.save_settings()
		ui._refresh_mode_and_roster_ui()
		_refresh_rules_summary_button()
	)
	sw_grid.add_child(ui._btn_toggle_ff)

	var fog_row := HBoxContainer.new()
	fog_row.add_theme_constant_override("separation", 8)
	vb.add_child(fog_row)

	ui._btn_toggle_fog = ui._make_button("迷雾: 标准迷雾", GameUI.CYAN, 196, 32, 12)
	ui._btn_toggle_fog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._btn_toggle_fog.tooltip_text = "切换战争迷雾档位：标准迷雾 / 深渊夜猎（更短视野） / 孤影盲背（第一人称视角+盲背死角） / 关闭明视（玩家与AI完全公平）"
	ui._btn_toggle_fog.pressed.connect(func() -> void:
		AppSettings.cycle_fog_mode()
		AppSettings.save_settings()
		ui._refresh_mode_and_roster_ui()
		_refresh_rules_summary_button()
	)
	fog_row.add_child(ui._btn_toggle_fog)

	ui._btn_toggle_minimap = ui._make_button("小地图 · 开", GameUI.GOLD, 114, 32, 12)
	ui._btn_toggle_minimap.tooltip_text = "开启/关闭右下角水墨战术小地图（关闭体验极致盲探！）"
	ui._btn_toggle_minimap.pressed.connect(func() -> void:
		AppSettings.minimap_enabled = not AppSettings.minimap_enabled
		AppSettings.save_settings()
		ui._refresh_mode_and_roster_ui()
		_refresh_rules_summary_button()
	)
	fog_row.add_child(ui._btn_toggle_minimap)

	# 3. Visual Faction Readability
	vb.add_child(ui._make_label("多人/镜像模型与水墨底影区分", 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	ui._btn_toggle_tint = ui._make_button("辨识: 阵营战袍", GameUI.GOLD, 320, 32, 12)
	ui._btn_toggle_tint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._btn_toggle_tint.tooltip_text = "切换多人/镜像时的模型与影子区分方式：阵营战袍 / 原皮+强影环 / 竞技纯色"
	ui._btn_toggle_tint.pressed.connect(func() -> void:
		AppSettings.faction_tint_mode = FactionPalette.get_next_tint_mode(AppSettings.faction_tint_mode)
		AppSettings.save_settings()
		ui._refresh_mode_and_roster_ui()
		_refresh_rules_summary_button()
		ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	vb.add_child(ui._btn_toggle_tint)

func _refresh_rules_summary_button() -> void:
	if ui._btn_rules_toggle == null:
		return
	var pts_s: String = "纯净" if ui.selected_budget == 0 else ("%d点" % ui.selected_budget)
	var item_s: String = "降符" if ui.arena_items_enabled else "无符"
	var fog_s: String = "·孤影" if AppSettings.fog_of_war_mode == &"blind_back" else ("·夜猎" if AppSettings.fog_of_war_mode == &"deep_hunt" else ("·迷雾" if AppSettings.fog_of_war_enabled else ""))
	var cfg: MatchModeConfig = ui.get_active_match_config()
	var ff_s: String = "" if (cfg != null and cfg.is_ffa) else ("·友伤开" if AppSettings.friendly_fire_enabled else "")
	var arrow: String = "▴" if (ui._rules_popover != null and ui._rules_popover.visible) else "▾"
	ui._btn_rules_toggle.text = "⚙ 规则 · %s·%s%s%s %s" % [pts_s, item_s, fog_s, ff_s, arrow]
	ui._apply_toggle_style(ui._btn_rules_toggle, ui._rules_popover != null and ui._rules_popover.visible, GameUI.GOLD, 10, 4)

func _build_character_drawer(parent: Control, is_ai_side: bool) -> Control:
	var accent: Color = GameUI.VERMILION if is_ai_side else GameUI.CYAN
	var card_d := ui._create_sumie_card(accent, 20, 16, 0.94)
	var card: Control = card_d["frame"]
	if is_ai_side:
		card.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		card.offset_left = -640
		card.offset_right = -24
	else:
		card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		card.offset_left = 24
		card.offset_right = 640
	card.offset_top = -388
	card.offset_bottom = 364
	card.visible = false
	parent.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	(card_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(5, 30)
	bar.color = UISumieArt.VERMILION_BRIGHT if is_ai_side else UISumieArt.CYAN_BRIGHT
	hdr.add_child(bar)
	var ttl := ui._make_label(
		"对手角色库 · 20位试炼者" if is_ai_side else "选择登场角色 · 20人名录",
		21, UISumieArt.VERMILION_BRIGHT if is_ai_side else GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true
	)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr.add_child(ttl)
	if is_ai_side:
		ui._ai_skin_drawer_title_lbl = ttl
	var btn_close := ui._make_button("✕ 收起", GameUI.MIST_GRAY, 84, 34, 13)
	btn_close.pressed.connect(func() -> void: _set_active_drawer(&"", true))
	hdr.add_child(btn_close)

	# 4-Faction Filter Pills (全部 20 / 影流 5 / 武道 5 / 鬼神 5 / 奇门 5)
	var f_row := HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 6)
	vb.add_child(f_row)
	var filter_dict: Dictionary = ui._a_skin_filter_btns if is_ai_side else ui._p_skin_filter_btns
	for fspec: Dictionary in [
		{"id": NinjaSkinDefinition.FACTION_ALL, "txt": "全部 (20)"},
		{"id": NinjaSkinDefinition.FACTION_SHADOW, "txt": "影流 (5)"},
		{"id": NinjaSkinDefinition.FACTION_BUDO, "txt": "武道 (5)"},
		{"id": NinjaSkinDefinition.FACTION_YOKAI, "txt": "鬼神 (5)"},
		{"id": NinjaSkinDefinition.FACTION_MYSTIC, "txt": "奇门 (5)"},
	]:
		var fid: StringName = fspec["id"]
		var fbtn := ui._make_button(String(fspec["txt"]), accent, 94, 30, 12)
		fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fbtn.pressed.connect(func() -> void:
			if is_ai_side:
				ui._a_skin_faction_filter = fid
			else:
				ui._p_skin_faction_filter = fid
			_refresh_skin_buttons()
		)
		f_row.add_child(fbtn)
		filter_dict[fid] = fbtn

	var div := UISumieWidgets.InkDivider.new()
	div.accent_color = accent
	vb.add_child(div)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 7)
	scroll.add_child(grid)

	var cards_dict: Dictionary = ui._a_skin_cards if is_ai_side else ui._p_skin_cards
	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		var def := NinjaSkinDefinition.load_skin(sid)
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(248, 56)
		ui._attach_hover_feedback(btn)

		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.offset_right = -10
		row.offset_top = 4
		row.offset_bottom = -4
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(row)

		# Character Portrait Medallion (Full Color if Unlocked, Dark Sumi-e Shadow Silhouette if Locked!)
		var port := UISumieWidgets.CharacterPortraitIcon.new()
		port.custom_minimum_size = Vector2(44, 44)
		port.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		port.mouse_filter = Control.MOUSE_FILTER_IGNORE
		port.set_character(sid, not AppSettings.is_skin_unlocked(sid, is_ai_side), false)
		row.add_child(port)

		var txt_col := VBoxContainer.new()
		txt_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_col.alignment = BoxContainer.ALIGNMENT_CENTER
		txt_col.add_theme_constant_override("separation", 1)
		txt_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(txt_col)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_col.add_child(top_r)

		var n_lbl := ui._make_label(def.display_name, 14, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(n_lbl)

		var t_lbl := ui._make_label("%s·%s" % [NinjaSkinDefinition.get_faction_label(def.faction_id), def.title_tag], 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_RIGHT)
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(t_lbl)

		var s_lbl := ui._make_label(def.subtitle, 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
		s_lbl.clip_text = true
		s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_col.add_child(s_lbl)

		btn.pressed.connect(func() -> void:
			ui.ui_click_sfx.emit()
			var unlocked: bool = AppSettings.is_skin_unlocked(sid, is_ai_side)
			if is_ai_side:
				ui._a_preview_skin = sid
				var ai_sl := ui._get_active_ai_edit_slot()
				if unlocked:
					if ai_sl != null:
						ai_sl.skin_id = sid
					if ai_sl == null or ai_sl.actor_id == 2:
						ui.selected_ai_skin = sid
						ui._persist_builds()
					ui.prep_roster_changed.emit(ui.get_active_match_config())
				ui.skin_changed.emit(ai_sl.actor_id if ai_sl != null else 2, sid)
			else:
				ui._p_preview_skin = sid
				if unlocked:
					ui.selected_player_skin = sid
					ui._persist_builds()
					ui.prep_roster_changed.emit(ui.get_active_match_config())
				ui.skin_changed.emit(1, sid)
			_refresh_skin_buttons()
			ui._refresh_mode_and_roster_ui()
		)
		grid.add_child(btn)
		cards_dict[sid] = {"btn": btn, "portrait": port, "name": n_lbl, "tag": t_lbl, "sub": s_lbl, "faction": def.faction_id}

	# Selected Character Showcase Footer + Portrait + Quick Equip Signature Weapon button
	var show_box := PanelContainer.new()
	show_box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.055, 0.068, 0.092, 0.90), Color(accent.r, accent.g, accent.b, 0.55), 14, 10, 1, 4, 2))
	vb.add_child(show_box)

	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 12)
	show_box.add_child(foot_row)

	var sh_port := UISumieWidgets.CharacterPortraitIcon.new()
	sh_port.custom_minimum_size = Vector2(64, 64)
	sh_port.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot_row.add_child(sh_port)

	var fvb := VBoxContainer.new()
	fvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fvb.add_theme_constant_override("separation", 2)
	foot_row.add_child(fvb)

	var sh_name := ui._make_label("", 15, UISumieArt.VERMILION_BRIGHT if is_ai_side else UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	sh_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sh_desc := ui._make_label("", 12, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	sh_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sh_quest := ui._make_label("", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	sh_quest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh_quest.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fvb.add_child(sh_name)
	fvb.add_child(sh_desc)
	fvb.add_child(sh_quest)

	var btn_sig_w := ui._make_button("装配惯用忍具", GameUI.GOLD, 126, 36, 13)
	btn_sig_w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_sig_w.pressed.connect(func() -> void:
		var ai_sl := ui._get_active_ai_edit_slot() if is_ai_side else null
		var cur_sid: StringName = (ai_sl.skin_id if ai_sl != null else ui.selected_ai_skin) if is_ai_side else ui.selected_player_skin
		var def2 := NinjaSkinDefinition.load_skin(cur_sid)
		var sig_w: StringName = def2.signature_weapon_id
		if not AppSettings.is_weapon_unlocked(sig_w, is_ai_side):
			return
		if is_ai_side:
			if ai_sl != null:
				ai_sl.weapon_id = sig_w
			if ai_sl == null or ai_sl.actor_id == 2:
				ui.selected_ai_weapon = sig_w
			ui._a_preview_weapon = sig_w
			ui.weapon_preview_changed.emit(ai_sl.actor_id if ai_sl != null else 2, sig_w)
		else:
			ui.selected_player_weapon = sig_w
			ui._p_preview_weapon = sig_w
			ui.weapon_preview_changed.emit(1, ui.selected_player_weapon)
		_refresh_weapon_buttons()
		_refresh_build_ui()
		ui._refresh_mode_and_roster_ui()
		ui.prep_roster_changed.emit(ui.get_active_match_config())
	)
	foot_row.add_child(btn_sig_w)

	if is_ai_side:
		ui._a_skin_showcase_portrait = sh_port
		ui._a_skin_showcase_name = sh_name
		ui._a_skin_showcase_desc = sh_desc
		ui._a_skin_showcase_quest = sh_quest
	else:
		ui._p_skin_showcase_portrait = sh_port
		ui._p_skin_showcase_name = sh_name
		ui._p_skin_showcase_desc = sh_desc
		ui._p_skin_showcase_quest = sh_quest

	return card

func _build_player_weapon_drawer(parent: Control) -> Control:
	var card_d := ui._create_sumie_card(GameUI.CYAN, 22, 18, 0.94)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	card.offset_left = 24
	card.offset_right = 710
	card.offset_top = -388
	card.offset_bottom = 364
	card.visible = false
	parent.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	(card_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(5, 30)
	bar.color = UISumieArt.CYAN_BRIGHT
	hdr.add_child(bar)
	ui._p_weapon_drawer_title = ui._make_label("无名之影 · 选择忍具", 20, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	ui._p_weapon_drawer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._p_weapon_drawer_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr.add_child(ui._p_weapon_drawer_title)

	var btn_sw_b := ui._make_button("切至忍道配点 ▸", GameUI.GOLD, 128, 34, 13)
	btn_sw_b.pressed.connect(func() -> void: _set_active_drawer(&"player_build", true))
	hdr.add_child(btn_sw_b)

	var btn_close := ui._make_button("✕ 收起", GameUI.MIST_GRAY, 84, 34, 13)
	btn_close.pressed.connect(func() -> void: _set_active_drawer(&"", true))
	hdr.add_child(btn_close)

	var div := UISumieWidgets.InkDivider.new()
	div.accent_color = GameUI.CYAN
	vb.add_child(div)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)

	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		var w := WeaponDefinition.create_default(wid)
		var wcard := _create_weapon_card_button(w, GameUI.CYAN, 58.0)
		var btn: Button = wcard["btn"]
		btn.pressed.connect(func() -> void:
			ui.ui_click_sfx.emit()
			ui._p_preview_weapon = wid
			if AppSettings.is_weapon_unlocked(wid, false):
				ui.selected_player_weapon = wid
				ui.weapon_preview_changed.emit(1, wid)
				ui.prep_roster_changed.emit(ui.get_active_match_config())
			_refresh_weapon_buttons()
			_refresh_build_ui()
			ui._refresh_mode_and_roster_ui()
		)
		grid.add_child(btn)
		ui.player_w_btns[wid] = wcard

	# Selected Weapon Showcase Footer
	var show_box := PanelContainer.new()
	show_box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.055, 0.072, 0.098, 0.90), Color(GameUI.CYAN.r, GameUI.CYAN.g, GameUI.CYAN.b, 0.55), 14, 12, 1, 4, 2))
	vb.add_child(show_box)

	var show_row := HBoxContainer.new()
	show_row.add_theme_constant_override("separation", 14)
	show_box.add_child(show_row)

	ui._p_showcase_icon = UISumieWidgets.WeaponGlyphIcon.new()
	ui._p_showcase_icon.custom_minimum_size = Vector2(54, 54)
	ui._p_showcase_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	show_row.add_child(ui._p_showcase_icon)

	var svb := VBoxContainer.new()
	svb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	svb.alignment = BoxContainer.ALIGNMENT_CENTER
	svb.add_theme_constant_override("separation", 3)
	show_row.add_child(svb)

	ui._p_showcase_name = ui._make_label("直线镖", 16, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._p_showcase_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._p_showcase_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	svb.add_child(ui._p_showcase_name)
	ui.player_w_desc = ui._make_label("", 13, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	ui.player_w_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.player_w_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	svb.add_child(ui.player_w_desc)
	ui.player_w_charge_desc = ui._make_label("", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui.player_w_charge_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.player_w_charge_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	svb.add_child(ui.player_w_charge_desc)
	ui._p_weapon_unlock_lbl = ui._make_label("", 12, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._p_weapon_unlock_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._p_weapon_unlock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	svb.add_child(ui._p_weapon_unlock_lbl)

	return card

func _build_player_build_drawer(parent: Control) -> Control:
	var card_d := ui._create_sumie_card(GameUI.GOLD, 22, 18, 0.94)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	card.offset_left = 24
	card.offset_right = 736
	card.offset_top = -388
	card.offset_bottom = 364
	card.visible = false
	parent.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	(card_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(5, 30)
	bar.color = UISumieArt.GOLD_BRIGHT
	hdr.add_child(bar)
	ui.build_p_header = ui._make_label("无名之影 · 忍道配点", 20, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	ui.build_p_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.build_p_header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr.add_child(ui.build_p_header)
	ui._build_p_rem_lbl = ui._make_label("剩余 0 / 10", 15, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	hdr.add_child(ui._build_p_rem_lbl)

	var btn_sw_w := ui._make_button("切至选忍具 ▸", GameUI.CYAN, 120, 34, 13)
	btn_sw_w.pressed.connect(func() -> void: _set_active_drawer(&"player_weapon", true))
	hdr.add_child(btn_sw_w)

	var btn_close := ui._make_button("✕ 收起", GameUI.MIST_GRAY, 82, 34, 13)
	btn_close.pressed.connect(func() -> void: _set_active_drawer(&"", true))
	hdr.add_child(btn_close)

	var div := UISumieWidgets.InkDivider.new()
	div.accent_color = GameUI.GOLD
	vb.add_child(div)

	var zero_panel := PanelContainer.new()
	zero_panel.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.11, 0.09, 0.05, 0.88), GameUI.GOLD, 12, 8, 1, 4, 2))
	zero_panel.visible = false
	var zero_lbl := ui._make_label("当前为「0点纯净」模式，双方无属性加成；可在顶部切换 10点标准 / 18点狂飙。", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	zero_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zero_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	zero_panel.add_child(zero_lbl)
	vb.add_child(zero_panel)
	ui._build_zero_banner = zero_panel

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 6)
	vb.add_child(preset_row)
	preset_row.add_child(ui._make_label("流派预设", 13, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT, true))
	for pr: Dictionary in ui.build_config.get_preset_list():
		var pid: StringName = pr["id"]
		var pb_btn := ui._make_button(String(pr["name"]), GameUI.CYAN, 78, 32, 13)
		pb_btn.pressed.connect(func() -> void:
			ui.player_build = ActorBuild.create_preset(pid, ui.selected_budget, ui.build_config)
			ui._persist_builds()
			_refresh_weapon_buttons()
			_refresh_build_ui()
		)
		preset_row.add_child(pb_btn)
	var sp_p := Control.new()
	sp_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_row.add_child(sp_p)
	var btn_clear_p := ui._make_button("清空", GameUI.MIST_GRAY, 68, 32, 13)
	btn_clear_p.pressed.connect(func() -> void:
		ui.player_build.clear_points()
		ui._persist_builds()
		_refresh_weapon_buttons()
		_refresh_build_ui()
	)
	preset_row.add_child(btn_clear_p)

	var p_b_scroll := ScrollContainer.new()
	p_b_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_b_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(p_b_scroll)
	var p_b_list := VBoxContainer.new()
	p_b_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_b_list.add_theme_constant_override("separation", 8)
	p_b_scroll.add_child(p_b_list)
	_build_stat_rows_into(p_b_list, false, false)

	var fair_p := ui._make_label("公平准则：飞镖判定与 3D 模型 1:1 等比放大；所有闪避严守无无敌帧，一击毙命不变。", 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
	fair_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fair_p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(fair_p)
	return card

func _build_ai_custom_drawer(parent: Control) -> Control:
	var card_d := ui._create_sumie_card(GameUI.VERMILION, 20, 18, 0.94)
	var card: Control = card_d["frame"]
	card.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.offset_left = -524
	card.offset_right = -24
	card.offset_top = -388
	card.offset_bottom = 364
	card.visible = false
	parent.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	(card_d["content"] as MarginContainer).add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(5, 30)
	bar.color = UISumieArt.VERMILION_BRIGHT
	hdr.add_child(bar)
	var ttl := ui._make_label("指定电脑配装", 20, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr.add_child(ttl)
	ui._ai_drawer_title_lbl = ttl
	var btn_close := ui._make_button("✕ 收起", GameUI.MIST_GRAY, 84, 34, 13)
	btn_close.pressed.connect(func() -> void: _set_active_drawer(&"", true))
	hdr.add_child(btn_close)

	# 2 Sub-Tabs inside Right Drawer
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	vb.add_child(tab_row)
	ui._ai_tab_btn_w = ui._make_button("忍具与外观", GameUI.VERMILION, 200, 36, 15)
	ui._ai_tab_btn_w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._ai_tab_btn_w.pressed.connect(func() -> void: _set_ai_drawer_tab(0))
	tab_row.add_child(ui._ai_tab_btn_w)

	ui._ai_tab_btn_b = ui._make_button("同预算配点", GameUI.GOLD, 200, 36, 15)
	ui._ai_tab_btn_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._ai_tab_btn_b.pressed.connect(func() -> void: _set_ai_drawer_tab(1))
	tab_row.add_child(ui._ai_tab_btn_b)

	var div := UISumieWidgets.InkDivider.new()
	div.accent_color = GameUI.VERMILION
	vb.add_child(div)

	# Sub-Tab 0: AI Weapons & Skin
	ui._ai_tab_w_box = VBoxContainer.new()
	ui._ai_tab_w_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui._ai_tab_w_box.add_theme_constant_override("separation", 8)
	vb.add_child(ui._ai_tab_w_box)

	var sk_row := HBoxContainer.new()
	sk_row.add_theme_constant_override("separation", 8)
	ui._ai_tab_w_box.add_child(sk_row)
	ui._a_drawer_skin_swatch = ColorRect.new()
	ui._a_drawer_skin_swatch.custom_minimum_size = Vector2(14, 14)
	ui._a_drawer_skin_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sk_row.add_child(ui._a_drawer_skin_swatch)
	ui._a_drawer_skin_btn = ui._make_button("角色库(20): 赤牙·修罗 ▸", GameUI.VERMILION, 220, 34, 13)
	ui._a_drawer_skin_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._a_drawer_skin_btn.pressed.connect(func() -> void: _set_active_drawer(&"ai_skin", true))
	sk_row.add_child(ui._a_drawer_skin_btn)
	var btn_rand_in := ui._make_button("随机", GameUI.GOLD, 74, 34, 13)
	btn_rand_in.pressed.connect(func() -> void:
		var ai_sl := ui._get_active_ai_edit_slot()
		if ai_sl != null and ai_sl.actor_id != 2:
			ui._selected_slot_uid = ai_sl.slot_uid
			ui._selected_slot_id = ai_sl.actor_id
			ui._randomize_single_selected_ai()
		else:
			ui._randomize_ai_loadout()
	)
	sk_row.add_child(btn_rand_in)

	var a_scroll := ScrollContainer.new()
	a_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	a_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui._ai_tab_w_box.add_child(a_scroll)

	var a_list := VBoxContainer.new()
	a_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_list.add_theme_constant_override("separation", 6)
	a_scroll.add_child(a_list)

	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		var w := WeaponDefinition.create_default(wid)
		var wcard := _create_weapon_card_button(w, GameUI.VERMILION, 50.0)
		var btn: Button = wcard["btn"]
		btn.pressed.connect(func() -> void:
			ui.ui_click_sfx.emit()
			ui._a_preview_weapon = wid
			var ai_sl := ui._get_active_ai_edit_slot()
			if AppSettings.is_weapon_unlocked(wid, true):
				if ai_sl != null:
					ai_sl.weapon_id = wid
					if ui.ai_build_mode == BuildConfig.AI_MODE_SYNERGY and ui.selected_budget > 0:
						ai_sl.build = ActorBuild.create_for_ai_weapon(wid, ui.selected_budget, ui.build_config)
				if ai_sl == null or ai_sl.actor_id == 2:
					ui.selected_ai_weapon = wid
				ui.weapon_preview_changed.emit(ai_sl.actor_id if ai_sl != null else 2, wid)
				ui.prep_roster_changed.emit(ui.get_active_match_config())
			_refresh_weapon_buttons()
			_refresh_build_ui()
			ui._refresh_mode_and_roster_ui()
		)
		a_list.add_child(btn)
		ui.ai_w_btns[wid] = wcard

	var a_brief := PanelContainer.new()
	a_brief.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.06, 0.065, 0.085, 0.88), Color(GameUI.VERMILION.r, GameUI.VERMILION.g, GameUI.VERMILION.b, 0.38), 10, 8, 1, 3, 2))
	ui._ai_tab_w_box.add_child(a_brief)
	var abvb := VBoxContainer.new()
	abvb.add_theme_constant_override("separation", 2)
	a_brief.add_child(abvb)
	ui.ai_w_desc = ui._make_label("", 12, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	ui.ai_w_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.ai_w_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	abvb.add_child(ui.ai_w_desc)
	ui.ai_w_charge_desc = ui._make_label("", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	ui.ai_w_charge_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.ai_w_charge_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	abvb.add_child(ui.ai_w_charge_desc)
	ui._a_weapon_unlock_lbl = ui._make_label("", 11, UISumieArt.VERMILION_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	ui._a_weapon_unlock_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._a_weapon_unlock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	abvb.add_child(ui._a_weapon_unlock_lbl)

	# Sub-Tab 1: AI Build Strategy & 8-Stat Inspector/Editor
	ui._ai_tab_b_box = VBoxContainer.new()
	ui._ai_tab_b_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui._ai_tab_b_box.add_theme_constant_override("separation", 8)
	ui._ai_tab_b_box.visible = false
	vb.add_child(ui._ai_tab_b_box)

	var mode_grid := GridContainer.new()
	mode_grid.columns = 2
	mode_grid.add_theme_constant_override("h_separation", 8)
	mode_grid.add_theme_constant_override("v_separation", 6)
	ui._ai_tab_b_box.add_child(mode_grid)
	for ms: Dictionary in [
		{"id": BuildConfig.AI_MODE_SYNERGY, "txt": "忍具适配（默认）"},
		{"id": BuildConfig.AI_MODE_RANDOM, "txt": "随机流派"},
		{"id": BuildConfig.AI_MODE_MIRROR, "txt": "镜像加点"},
		{"id": BuildConfig.AI_MODE_MANUAL, "txt": "手动指定"},
	]:
		var mid2: StringName = ms["id"]
		var mb2 := ui._make_button(String(ms["txt"]), GameUI.VERMILION, 180, 34, 14)
		mb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb2.pressed.connect(func() -> void:
			ui.ai_build_mode = mid2
			if mid2 == BuildConfig.AI_MODE_RANDOM:
				ui._reroll_ai_random_preview()
			var ai_sl := ui._get_active_ai_edit_slot()
			if ai_sl != null:
				ai_sl.build = ui._compute_ai_build_for_slot(ai_sl)
			ui._persist_builds()
			_refresh_weapon_buttons()
			_refresh_build_ui()
			ui._refresh_mode_and_roster_ui()
		)
		mode_grid.add_child(mb2)
		ui.ai_mode_btns[mid2] = mb2

	ui.btn_reroll_ai_random = ui._make_button("重新随机赤牙流派", GameUI.GOLD, 300, 32, 13)
	ui.btn_reroll_ai_random.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.btn_reroll_ai_random.pressed.connect(func() -> void:
		ui._reroll_ai_random_preview()
		_refresh_weapon_buttons()
		_refresh_build_ui()
	)
	ui._ai_tab_b_box.add_child(ui.btn_reroll_ai_random)

	var b_scroll := ScrollContainer.new()
	b_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ui._ai_tab_b_box.add_child(b_scroll)
	var b_list := VBoxContainer.new()
	b_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_list.add_theme_constant_override("separation", 5)
	b_scroll.add_child(b_list)
	_build_stat_rows_into(b_list, true, true)

	ui.build_a_summary_lbl = ui._make_label("严格同预算 · 无任何 AI 数值特权", 12, GameUI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	ui.build_a_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.build_a_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui._ai_tab_b_box.add_child(ui.build_a_summary_lbl)

	_set_ai_drawer_tab(0)
	return card

func _set_ai_drawer_tab(idx: int) -> void:
	ui._ai_drawer_tab = clampi(idx, 0, 1)
	if ui._ai_tab_w_box != null:
		ui._ai_tab_w_box.visible = (ui._ai_drawer_tab == 0)
	if ui._ai_tab_b_box != null:
		ui._ai_tab_b_box.visible = (ui._ai_drawer_tab == 1)
	if ui._ai_tab_btn_w != null:
		ui._apply_toggle_style(ui._ai_tab_btn_w, ui._ai_drawer_tab == 0, GameUI.VERMILION, 12, 4)
	if ui._ai_tab_btn_b != null:
		ui._apply_toggle_style(ui._ai_tab_btn_b, ui._ai_drawer_tab == 1, GameUI.GOLD, 12, 4)

func _set_active_drawer(drawer_id: StringName, animate: bool = true) -> void:
	ui._active_drawer = drawer_id
	var any_open: bool = (ui._active_drawer != &"")
	if any_open:
		ui.set_rules_popover_open(false)
	if ui._drawer_backdrop != null:
		ui._drawer_backdrop.visible = any_open

	# Hide the side card directly behind the active drawer so there's zero overlapping clutter!
	if ui._hub_left_card != null:
		ui._hub_left_card.visible = not (ui._active_drawer in [&"player_skin", &"player_weapon", &"player_build"])
	if ui._hub_right_card != null:
		ui._hub_right_card.visible = not (ui._active_drawer in [&"ai_skin", &"ai_custom"])

	if ui._drawer_p_skin != null:
		ui._drawer_p_skin.visible = (ui._active_drawer == &"player_skin")
		if ui._drawer_p_skin.visible and animate:
			_animate_drawer_slide(ui._drawer_p_skin, 24.0, 640.0, -32.0)
	if ui._drawer_a_skin != null:
		ui._drawer_a_skin.visible = (ui._active_drawer == &"ai_skin")
		if ui._drawer_a_skin.visible and animate:
			_animate_drawer_slide(ui._drawer_a_skin, -640.0, -24.0, 32.0)
	if ui._drawer_p_weapon != null:
		ui._drawer_p_weapon.visible = (ui._active_drawer == &"player_weapon")
		if ui._drawer_p_weapon.visible and animate:
			_animate_drawer_slide(ui._drawer_p_weapon, 24.0, 710.0, -32.0)
	if ui._drawer_p_build != null:
		ui._drawer_p_build.visible = (ui._active_drawer == &"player_build")
		if ui._drawer_p_build.visible and animate:
			_animate_drawer_slide(ui._drawer_p_build, 24.0, 736.0, -32.0)
	if ui._drawer_ai_custom != null:
		ui._drawer_ai_custom.visible = (ui._active_drawer == &"ai_custom")
		if ui._drawer_ai_custom.visible and animate:
			_animate_drawer_slide(ui._drawer_ai_custom, -524.0, -24.0, 32.0)
	ui.prep_drawer_changed.emit(ui._active_drawer)

func _animate_drawer_slide(drawer: Control, target_l: float, target_r: float, delta_x: float) -> void:
	if drawer.has_meta("_slide_tw"):
		var old_tw: Tween = drawer.get_meta("_slide_tw") as Tween
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
	drawer.offset_left = target_l + delta_x
	drawer.offset_right = target_r + delta_x
	drawer.modulate.a = 0.45
	var tw := ui.create_tween().set_parallel(true)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(drawer, "offset_left", target_l, 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(drawer, "offset_right", target_r, 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(drawer, "modulate:a", 1.0, 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	drawer.set_meta("_slide_tw", tw)

func _create_weapon_card_button(w: WeaponDefinition, accent: Color, card_h: float = 56.0) -> Dictionary:
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(240, card_h)
	ui._attach_hover_feedback(btn)

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_right = -12
	row.offset_top = 4
	row.offset_bottom = -4
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(row)

	var icon := UISumieWidgets.WeaponGlyphIcon.new()
	var ico_sz: float = 34.0 if card_h >= 54.0 else 28.0
	icon.custom_minimum_size = Vector2(ico_sz, ico_sz)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.set_weapon(w.weapon_id, w.accent_color, false)
	row.add_child(icon)

	var txt_vb := VBoxContainer.new()
	txt_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	txt_vb.add_theme_constant_override("separation", 1)
	txt_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(txt_vb)

	var name_lbl := ui._make_label(w.display_name, 15 if card_h >= 54.0 else 14, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_vb.add_child(name_lbl)

	var tag_lbl := ui._make_label(UISumieArt.get_weapon_short_tag(w.weapon_id), 11, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
	tag_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_vb.add_child(tag_lbl)

	var ammo_lbl := ui._make_label("×%d" % w.max_ammo, 14 if card_h >= 54.0 else 13, accent.lightened(0.20), HORIZONTAL_ALIGNMENT_RIGHT, true)
	ammo_lbl.custom_minimum_size = Vector2(34, 0)
	ammo_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ammo_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ammo_lbl)

	return {"btn": btn, "icon": icon, "name": name_lbl, "tag": tag_lbl, "ammo": ammo_lbl}

func _build_stat_rows_into(parent_box: VBoxContainer, is_ai_side: bool, compact: bool = false) -> void:
	var accent: Color = GameUI.VERMILION if is_ai_side else GameUI.CYAN
	var rows_dict: Dictionary = ui.build_a_rows if is_ai_side else ui.build_p_rows
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		var meta: Dictionary = ui.build_config.get_stat_meta(sid)
		var cat: String = String(meta["category"])
		var cat_col: Color = GameUI.CYAN if cat == "身法" else (GameUI.GOLD if cat == "暗器" else GameUI.VERMILION)

		var row_bg := PanelContainer.new()
		row_bg.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.06, 0.072, 0.095, 0.68), Color(cat_col.r, cat_col.g, cat_col.b, 0.28), 10 if not compact else 6, 6 if not compact else 3, 1, 3, 2))
		parent_box.add_child(row_bg)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8 if not compact else 5)
		row.custom_minimum_size = Vector2(0, 42 if not compact else 34)
		row_bg.add_child(row)

		if not compact:
			var cat_lbl := ui._make_label(cat, 11, cat_col.lightened(0.18), HORIZONTAL_ALIGNMENT_CENTER, true)
			cat_lbl.custom_minimum_size = Vector2(36, 26)
			cat_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(cat_lbl)

		var name_lbl := ui._make_label(String(meta["name"]), 15 if not compact else 13, GameUI.PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
		name_lbl.custom_minimum_size = Vector2(92 if not compact else 68, 28)
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.tooltip_text = String(meta["desc"])
		row.add_child(name_lbl)

		var btn_m := ui._make_button("−", accent, 34 if not compact else 28, 32 if not compact else 28, 16 if not compact else 14)
		btn_m.pressed.connect(func() -> void: ui._on_stat_delta(is_ai_side, sid, -1))
		row.add_child(btn_m)

		var meter := UISumieWidgets.StatPipMeter.new()
		meter.custom_minimum_size = Vector2(148 if not compact else 96, 26)
		meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(meter)

		var btn_p := ui._make_button("+", accent, 34 if not compact else 28, 32 if not compact else 28, 16 if not compact else 14)
		btn_p.pressed.connect(func() -> void: ui._on_stat_delta(is_ai_side, sid, 1))
		row.add_child(btn_p)

		var cnt_lbl := ui._make_label("0/5", 13 if not compact else 12, GameUI.MIST_GRAY, HORIZONTAL_ALIGNMENT_CENTER, true)
		cnt_lbl.custom_minimum_size = Vector2(40 if not compact else 32, 26)
		cnt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(cnt_lbl)

		var val_lbl := ui._make_label("", 14 if not compact else 12, GameUI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
		val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val_lbl.tooltip_text = String(meta["desc"])
		row.add_child(val_lbl)

		rows_dict[sid] = {
			"minus": btn_m,
			"plus": btn_p,
			"meter": meter,
			"cnt": cnt_lbl,
			"val": val_lbl,
		}

func _refresh_skin_buttons() -> void:
	var ps := NinjaSkinDefinition.load_skin(ui.selected_player_skin)
	var ai_sl := ui._get_active_ai_edit_slot()
	var active_ai_sid: StringName = ai_sl.skin_id if ai_sl != null else ui.selected_ai_skin
	var as_def := NinjaSkinDefinition.load_skin(active_ai_sid)
	if ui._a_drawer_skin_btn != null:
		ui._a_drawer_skin_btn.text = "角色库(20): %s ▸" % as_def.display_name
	if ui._a_drawer_skin_swatch != null:
		ui._a_drawer_skin_swatch.color = as_def.accent_color

	# Refresh both 20-Character Gallery Drawers (filters + selection + showcase footer)
	_refresh_character_drawer_side(false, ps)
	_refresh_character_drawer_side(true, as_def)
	ui._refresh_selected_inspector_card()

func _refresh_character_drawer_side(is_ai_side: bool, cur_def: NinjaSkinDefinition) -> void:
	var accent: Color = GameUI.VERMILION if is_ai_side else GameUI.CYAN
	var bright: Color = UISumieArt.VERMILION_BRIGHT if is_ai_side else UISumieArt.CYAN_BRIGHT
	var f_cur: StringName = ui._a_skin_faction_filter if is_ai_side else ui._p_skin_faction_filter
	var f_btns: Dictionary = ui._a_skin_filter_btns if is_ai_side else ui._p_skin_filter_btns
	for fid: StringName in f_btns.keys():
		ui._apply_toggle_style(f_btns[fid] as Button, fid == f_cur, accent, 8, 4)

	var cards: Dictionary = ui._a_skin_cards if is_ai_side else ui._p_skin_cards
	var preview_sid: StringName = (ui._a_preview_skin if ui._a_preview_skin != &"" else cur_def.skin_id) if is_ai_side else (ui._p_preview_skin if ui._p_preview_skin != &"" else cur_def.skin_id)
	var show_def := NinjaSkinDefinition.load_skin(preview_sid)
	var unlocked_cnt: int = AppSettings.get_unlocked_skin_count()
	if ui.btn_player_skin != null and not is_ai_side:
		ui.btn_player_skin.text = "角色(%d/20): %s" % [unlocked_cnt, cur_def.display_name]
	if ui.btn_ai_skin != null and is_ai_side:
		ui.btn_ai_skin.text = "角色(%d/20): %s" % [unlocked_cnt, cur_def.display_name]
	for sid: StringName in cards.keys():
		var e: Dictionary = cards[sid]
		var btn: Button = e["btn"]
		var match_f: bool = (f_cur == NinjaSkinDefinition.FACTION_ALL or e["faction"] == f_cur)
		btn.visible = match_f
		var is_sel: bool = (sid == cur_def.skin_id)
		var is_prev: bool = (sid == preview_sid)
		var is_unl: bool = AppSettings.is_skin_unlocked(sid, is_ai_side)
		var def_c := NinjaSkinDefinition.load_skin(sid)
		ui._apply_toggle_style(btn, is_sel or is_prev, accent if is_unl else GameUI.MIST_GRAY, 10, 4)
		var port_c: UISumieWidgets.CharacterPortraitIcon = e.get("portrait", null)
		if port_c != null:
			port_c.set_character(sid, not is_unl, false)
		var nm_lbl: Label = e["name"]
		nm_lbl.text = def_c.display_name if is_unl else ("🔒 " + def_c.display_name)
		nm_lbl.add_theme_color_override("font_color", Color.WHITE if is_sel else (GameUI.PAPER_WHITE if is_unl else GameUI.MIST_GRAY))
		(e["tag"] as Label).add_theme_color_override("font_color", bright if is_sel else GameUI.MIST_GRAY)
		(e["sub"] as Label).add_theme_color_override("font_color", UISumieArt.PAPER_WARM if is_sel else (GameUI.MIST_GRAY if is_unl else UISumieArt.MIST_DIM))

	var sig_w := WeaponDefinition.create_default(show_def.signature_weapon_id)
	var sh_p: UISumieWidgets.CharacterPortraitIcon = ui._a_skin_showcase_portrait if is_ai_side else ui._p_skin_showcase_portrait
	var sh_n: Label = ui._a_skin_showcase_name if is_ai_side else ui._p_skin_showcase_name
	var sh_d: Label = ui._a_skin_showcase_desc if is_ai_side else ui._p_skin_showcase_desc
	var sh_q: Label = ui._a_skin_showcase_quest if is_ai_side else ui._p_skin_showcase_quest
	var show_unl: bool = AppSettings.is_skin_unlocked(show_def.skin_id, is_ai_side)
	if sh_p != null:
		sh_p.set_character(show_def.skin_id, not show_unl, show_unl)
	if sh_n != null:
		sh_n.text = "%s  ·  %s（%s）%s" % [show_def.display_name, show_def.title_tag, NinjaSkinDefinition.get_faction_label(show_def.faction_id), "" if show_unl else "  [未解锁·暗影剪影]"]
	if sh_d != null:
		sh_d.text = "%s  |  惯用忍具：%s" % [show_def.subtitle, sig_w.display_name]
	if sh_q != null:
		var q_ch: Dictionary = QuestCatalog.get_unlock_chapter_for_skin(show_def.skin_id)
		if show_unl:
			sh_q.text = "✦ 已解锁 · 自由对战可随时出阵"
		elif not q_ch.is_empty():
			sh_q.text = "🔒 通关【影流试炼 · %s《%s》】即可正式解锁！" % [String(q_ch["badge"]), String(q_ch["title"])]
		else:
			sh_q.text = "🔒 %s" % show_def.unlock_hint

func _refresh_weapon_buttons() -> void:
	if not AppSettings.is_weapon_unlocked(ui.selected_player_weapon, false):
		ui.selected_player_weapon = &"straight"
	if not AppSettings.is_weapon_unlocked(ui.selected_ai_weapon, true):
		ui.selected_ai_weapon = &"ricochet"

	var p_ammo_lv: int = ui.player_build.get_level(BuildConfig.STAT_AMMO)
	var ai_sl_w := ui._get_active_ai_edit_slot()
	var active_ai_wid: StringName = ai_sl_w.weapon_id if ai_sl_w != null else ui.selected_ai_weapon
	var a_eff: ActorBuild = ai_sl_w.build if (ai_sl_w != null and ai_sl_w.build != null) else ui.get_effective_ai_build()
	var a_ammo_lv: int = a_eff.get_level(BuildConfig.STAT_AMMO)
	var unl_w_cnt: int = AppSettings.get_unlocked_weapon_count()
	if ui._p_weapon_drawer_title != null:
		ui._p_weapon_drawer_title.text = "无名之影 · 选择忍具（已解锁 %d/%d）" % [unl_w_cnt, WeaponDefinition.ALL_RANGED_IDS.size()]

	var p_prev_id: StringName = ui._p_preview_weapon if ui._p_preview_weapon != &"" else ui.selected_player_weapon
	var a_prev_id: StringName = ui._a_preview_weapon if ui._a_preview_weapon != &"" else active_ai_wid

	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		var w := WeaponDefinition.create_default(wid)
		var p_max: int = w.max_ammo + p_ammo_lv * w.get_ammo_bonus_per_level()
		var a_max: int = w.max_ammo + a_ammo_lv * w.get_ammo_bonus_per_level()

		var p_unl: bool = AppSettings.is_weapon_unlocked(wid, false)
		var pe: Dictionary = ui.player_w_btns[wid]
		var p_sel: bool = (wid == ui.selected_player_weapon)
		var p_prev: bool = (wid == p_prev_id)
		ui._apply_toggle_style(pe["btn"], p_sel or p_prev, GameUI.CYAN if p_unl else GameUI.MIST_GRAY, 12, 4)
		(pe["icon"] as UISumieWidgets.WeaponGlyphIcon).set_weapon(
			wid,
			(w.accent_color if p_sel else w.accent_color.darkened(0.18)) if p_unl else Color(0.32, 0.36, 0.42, 0.65),
			p_sel and p_unl
		)
		(pe["name"] as Label).text = w.display_name if p_unl else ("🔒 " + w.display_name)
		(pe["name"] as Label).add_theme_color_override("font_color", Color.WHITE if p_sel else (GameUI.PAPER_WHITE if p_unl else GameUI.MIST_GRAY))
		(pe["tag"] as Label).add_theme_color_override("font_color", UISumieArt.CYAN_BRIGHT if p_sel else (GameUI.MIST_GRAY if p_unl else UISumieArt.MIST_DIM))
		(pe["ammo"] as Label).text = ("×%d" % p_max) if p_unl else "未解"
		(pe["ammo"] as Label).add_theme_color_override("font_color", GameUI.CYAN.lightened(0.20) if p_unl else UISumieArt.MIST_DIM)

		var a_unl: bool = AppSettings.is_weapon_unlocked(wid, true)
		var ae: Dictionary = ui.ai_w_btns[wid]
		var a_sel: bool = (wid == active_ai_wid)
		var a_prev: bool = (wid == a_prev_id)
		ui._apply_toggle_style(ae["btn"], a_sel or a_prev, GameUI.VERMILION if a_unl else GameUI.MIST_GRAY, 10, 4)
		(ae["icon"] as UISumieWidgets.WeaponGlyphIcon).set_weapon(
			wid,
			(w.accent_color if a_sel else w.accent_color.darkened(0.18)) if a_unl else Color(0.32, 0.36, 0.42, 0.65),
			a_sel and a_unl
		)
		(ae["name"] as Label).text = w.display_name if a_unl else ("🔒 " + w.display_name)
		(ae["name"] as Label).add_theme_color_override("font_color", Color.WHITE if a_sel else (GameUI.PAPER_WHITE if a_unl else GameUI.MIST_GRAY))
		(ae["tag"] as Label).add_theme_color_override("font_color", UISumieArt.VERMILION_BRIGHT if a_sel else (GameUI.MIST_GRAY if a_unl else UISumieArt.MIST_DIM))
		(ae["ammo"] as Label).text = ("×%d" % a_max) if a_unl else "未解"
		(ae["ammo"] as Label).add_theme_color_override("font_color", GameUI.VERMILION.lightened(0.20) if a_unl else UISumieArt.MIST_DIM)

	# Sync Player Nameplate (always shows actually equipped unlocked weapon)
	var pw := WeaponDefinition.create_default(ui.selected_player_weapon)
	var pw_max: int = pw.max_ammo + p_ammo_lv * pw.get_ammo_bonus_per_level()
	if ui._p_card_w_icon != null:
		ui._p_card_w_icon.set_weapon(pw.weapon_id, pw.accent_color, true)
	if ui._p_card_w_name != null:
		ui._p_card_w_name.text = pw.display_name
	if ui._p_card_w_tag != null:
		ui._p_card_w_tag.text = UISumieArt.get_weapon_short_tag(pw.weapon_id)
	if ui._p_card_w_ammo != null:
		ui._p_card_w_ammo.text = "备弹 ×%d 发 · 蓄力 %.2fs" % [pw_max, pw.charge_time_sec]

	# Sync Player Weapon Drawer Showcase Footer (shows previewed weapon + unlock condition if locked!)
	var p_show := WeaponDefinition.create_default(p_prev_id)
	var p_show_unl: bool = AppSettings.is_weapon_unlocked(p_prev_id, false)
	var p_show_max: int = p_show.max_ammo + p_ammo_lv * p_show.get_ammo_bonus_per_level()
	var p_parts := _split_weapon_desc(p_show.short_description)
	if ui._p_showcase_icon != null:
		ui._p_showcase_icon.set_weapon(p_show.weapon_id, p_show.accent_color if p_show_unl else Color(0.35, 0.40, 0.46, 0.72), p_show_unl)
	if ui._p_showcase_name != null:
		ui._p_showcase_name.text = "%s  ·  备弹 %d 发  ·  蓄力 %.2fs%s" % [p_show.display_name, p_show_max, p_show.charge_time_sec, "" if p_show_unl else "  [未解锁]"]
	if ui.player_w_desc != null:
		ui.player_w_desc.text = "基础投掷：%s" % p_parts[0]
	if ui.player_w_charge_desc != null:
		ui.player_w_charge_desc.text = p_parts[1] if not p_parts[1].is_empty() else "点按 Q 键自动聚力触发专属蓄力技"
	if ui._p_weapon_unlock_lbl != null:
		if p_show_unl:
			ui._p_weapon_unlock_lbl.text = "✦ 已掌握 · 自由对战可随时出阵"
			ui._p_weapon_unlock_lbl.add_theme_color_override("font_color", UISumieArt.CYAN_BRIGHT)
		else:
			var uch: Dictionary = QuestCatalog.get_unlock_chapter_for_weapon(p_prev_id)
			ui._p_weapon_unlock_lbl.text = "🔒 通关【影流试炼 · %s《%s》】即可正式解锁！" % [String(uch.get("badge", "试炼")), String(uch.get("title", ""))] if not uch.is_empty() else "🔒 完成影流试炼即可解锁"
			ui._p_weapon_unlock_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.36, 1.0))

	# Sync Opponent Nameplate + Right Drawer Brief
	var aw := WeaponDefinition.create_default(ui.selected_ai_weapon)
	var aw_max: int = aw.max_ammo + a_ammo_lv * aw.get_ammo_bonus_per_level()
	if ui._a_card_w_icon != null:
		ui._a_card_w_icon.set_weapon(aw.weapon_id, aw.accent_color, true)
	if ui._a_card_w_name != null:
		ui._a_card_w_name.text = aw.display_name
	if ui._a_card_w_tag != null:
		ui._a_card_w_tag.text = UISumieArt.get_weapon_short_tag(aw.weapon_id)
	if ui._a_card_w_ammo != null:
		ui._a_card_w_ammo.text = "备弹 ×%d 发" % aw_max

	var a_show := WeaponDefinition.create_default(a_prev_id)
	var a_show_unl: bool = AppSettings.is_weapon_unlocked(a_prev_id, true)
	var a_parts := _split_weapon_desc(a_show.short_description)
	if ui.ai_w_desc != null:
		ui.ai_w_desc.text = "基础：%s" % a_parts[0]
	if ui.ai_w_charge_desc != null:
		ui.ai_w_charge_desc.text = a_parts[1]
	if ui._a_weapon_unlock_lbl != null:
		if a_show_unl:
			ui._a_weapon_unlock_lbl.visible = false
		else:
			var auch: Dictionary = QuestCatalog.get_unlock_chapter_for_weapon(a_prev_id)
			ui._a_weapon_unlock_lbl.text = "🔒 通关【%s《%s》】解锁后可指定对手使用" % [String(auch.get("badge", "试炼")), String(auch.get("title", ""))]
			ui._a_weapon_unlock_lbl.visible = true
	ui._refresh_selected_inspector_card()

func _refresh_build_ui() -> void:
	for b_val: int in ui.budget_btns.keys():
		var bb: Button = ui.budget_btns[b_val]
		bb.text = "0点纯净" if b_val == 0 else ("%d点标准" % b_val if b_val == 10 else "%d点狂飙" % b_val)
		ui._apply_toggle_style(bb, b_val == ui.selected_budget, GameUI.GOLD, 10, 4)

	if ui.btn_toggle_items != null:
		ui.btn_toggle_items.text = "残月降符 · 开" if ui.arena_items_enabled else "残月降符 · 关"
		ui._apply_toggle_style(ui.btn_toggle_items, ui.arena_items_enabled, GameUI.CYAN, 10, 4)
	if ui.btn_toggle_parry_rule != null:
		ui.btn_toggle_parry_rule.text = "弹反:" + AppSettings.get_parry_rule_label()
		var p_col: Color = GameUI.VERMILION if AppSettings.parry_rule_mode == &"strict" else (GameUI.GOLD if AppSettings.parry_rule_mode == &"standard" else GameUI.CYAN)
		ui._apply_toggle_style(ui.btn_toggle_parry_rule, true, p_col, 8, 4)
	if ui.btn_toggle_melee != null:
		ui.btn_toggle_melee.text = "忍刀E · 开" if AppSettings.melee_enabled else "忍刀E · 关"
		ui._apply_toggle_style(ui.btn_toggle_melee, AppSettings.melee_enabled, GameUI.VERMILION, 8, 4)
	for did: StringName in ui.ai_diff_btns.keys():
		var dbtn: Button = ui.ai_diff_btns[did]
		ui._apply_toggle_style(dbtn, did == AppSettings.ai_difficulty_id, GameUI.VERMILION, 6, 3)

	var pw: WeaponDefinition = WeaponDefinition.create_default(ui.selected_player_weapon)
	var ai_sl_b := ui._get_active_ai_edit_slot()
	var aw: WeaponDefinition = WeaponDefinition.create_default(ai_sl_b.weapon_id if ai_sl_b != null else ui.selected_ai_weapon)
	var ai_eff: ActorBuild = ai_sl_b.build if (ai_sl_b != null and ai_sl_b.build != null) else ui.get_effective_ai_build()
	var rem_p: int = ui.player_build.get_remaining()

	var mode_names: Dictionary = {
		BuildConfig.AI_MODE_SYNERGY: "忍具适配",
		BuildConfig.AI_MODE_RANDOM: "随机流派",
		BuildConfig.AI_MODE_MIRROR: "镜像加点",
		BuildConfig.AI_MODE_MANUAL: "手动指定",
	}

	# Sync Side Nameplate Build Summaries
	if ui._p_card_b_head != null:
		ui._p_card_b_head.text = "忍道配点（纯净模式）" if ui.selected_budget == 0 else "忍道配点（已配 %d/%d）" % [ui.player_build.get_total_spent(), ui.selected_budget]
	if ui._p_card_b_sum != null:
		ui._p_card_b_sum.text = ui.player_build.format_compact_summary(ui.build_config)
	if ui._a_card_b_head != null:
		ui._a_card_b_head.text = "策略：%s（%d/%d）" % [String(mode_names.get(ui.ai_build_mode, "忍具适配")), ai_eff.get_total_spent(), ui.selected_budget]
	if ui._a_card_b_sum != null:
		ui._a_card_b_sum.text = ai_eff.format_compact_summary(ui.build_config)

	# Sync Left Build Drawer
	if ui.build_p_header != null:
		ui.build_p_header.text = "无名之影 · 配点 [%s]" % pw.display_name
	if ui._build_p_rem_lbl != null:
		ui._build_p_rem_lbl.text = "纯净无点" if ui.selected_budget == 0 else "剩余 %d / %d" % [rem_p, ui.selected_budget]
		ui._build_p_rem_lbl.add_theme_color_override("font_color", GameUI.MIST_GRAY if ui.selected_budget == 0 else (UISumieArt.CYAN_BRIGHT if rem_p > 0 else UISumieArt.GOLD_BRIGHT))
	if ui._build_zero_banner != null:
		ui._build_zero_banner.visible = (ui.selected_budget == 0)

	# Sync Right AI Strategy Drawer
	for mid: StringName in ui.ai_mode_btns.keys():
		var mb: Button = ui.ai_mode_btns[mid]
		ui._apply_toggle_style(mb, mid == ui.ai_build_mode, GameUI.VERMILION, 10, 4)
	if ui.btn_reroll_ai_random != null:
		ui.btn_reroll_ai_random.visible = (ui.ai_build_mode == BuildConfig.AI_MODE_RANDOM and ui.selected_budget > 0)

	var ai_editable: bool = (ui.ai_build_mode == BuildConfig.AI_MODE_MANUAL and ui.selected_budget > 0)
	for sid: StringName in BuildConfig.ALL_STAT_IDS:
		var max_lv: int = ui.build_config.get_max_level(sid)
		var p_lv: int = ui.player_build.get_level(sid)
		var pr: Dictionary = ui.build_p_rows[sid]
		(pr["minus"] as Button).disabled = not ui.player_build.can_remove(sid)
		(pr["plus"] as Button).disabled = not ui.player_build.can_add(sid, ui.build_config)
		(pr["meter"] as UISumieWidgets.StatPipMeter).set_values(p_lv, max_lv, UISumieArt.CYAN_BRIGHT)
		(pr["cnt"] as Label).text = "%d/%d" % [p_lv, max_lv]
		(pr["cnt"] as Label).add_theme_color_override("font_color", UISumieArt.CYAN_BRIGHT if p_lv > 0 else GameUI.MIST_GRAY)
		(pr["val"] as Label).text = _format_stat_effect(sid, p_lv, pw)
		(pr["val"] as Label).add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT if p_lv > 0 else GameUI.MIST_GRAY)

		var a_lv: int = ai_eff.get_level(sid)
		var ar: Dictionary = ui.build_a_rows[sid]
		(ar["minus"] as Button).disabled = (not ai_editable) or (not ai_eff.can_remove(sid))
		(ar["plus"] as Button).disabled = (not ai_editable) or (not ai_eff.can_add(sid, ui.build_config))
		(ar["meter"] as UISumieWidgets.StatPipMeter).set_values(a_lv, max_lv, UISumieArt.VERMILION_BRIGHT)
		(ar["cnt"] as Label).text = "%d/%d" % [a_lv, max_lv]
		(ar["cnt"] as Label).add_theme_color_override("font_color", UISumieArt.VERMILION_BRIGHT if a_lv > 0 else GameUI.MIST_GRAY)
		(ar["val"] as Label).text = _format_stat_effect(sid, a_lv, aw)
		(ar["val"] as Label).add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT if a_lv > 0 else GameUI.MIST_GRAY)

	if ui.build_a_summary_lbl != null:
		var ai_nm_b: String = ai_sl_b.get_resolved_name() if ai_sl_b != null else "赤牙"
		ui.build_a_summary_lbl.text = "%s流派：%s  |  严格同预算、无任何 AI 数值特权" % [ai_nm_b, ai_eff.format_compact_summary(ui.build_config)]
	_refresh_rules_summary_button()
	ui._refresh_selected_inspector_card()

func _format_stat_effect(stat_id: StringName, lv: int, w: WeaponDefinition) -> String:
	var t: CombatTuning = ui.base_tuning if ui.base_tuning != null else CombatTuning.new()
	match stat_id:
		BuildConfig.STAT_MOVE_SPEED:
			var base_v: float = t.move_speed
			var eff_v: float = base_v * (1.0 + float(lv) * ui.build_config.move_speed_step)
			return "%.2f m/s (+%d%%)" % [eff_v, lv * int(roundf(ui.build_config.move_speed_step * 100.0))] if lv > 0 else "%.1f m/s" % base_v
		BuildConfig.STAT_STAMINA:
			var base_s: float = t.max_stamina
			var eff_s: float = base_s + float(lv) * ui.build_config.stamina_max_step
			return "%.0f体 (+%d%%回)" % [eff_s, lv * int(roundf(ui.build_config.stamina_regen_step * 100.0))] if lv > 0 else "%.0f体" % base_s
		BuildConfig.STAT_DODGE:
			var base_d: float = t.dodge_distance
			var eff_d: float = base_d * (1.0 + float(lv) * ui.build_config.dodge_distance_step)
			return "%.2fm (-%dt摇)" % [eff_d, lv * ui.build_config.dodge_recovery_reduce_ticks_step] if lv > 0 else "%.1fm" % base_d
		BuildConfig.STAT_PROJ_SPEED:
			var base_ps: float = w.speed
			var eff_ps: float = minf(ui.build_config.hard_max_proj_speed, base_ps * (1.0 + float(lv) * ui.build_config.proj_speed_step))
			return "%.1f→%.1fm/s" % [base_ps, eff_ps] if lv > 0 else "%.1fm/s" % base_ps
		BuildConfig.STAT_AMMO:
			var bonus: int = lv * w.get_ammo_bonus_per_level()
			var unit: String = "备" if w.is_wire else "发"
			return "%d→%d%s" % [w.max_ammo, w.max_ammo + bonus, unit] if lv > 0 else "%d%s" % [w.max_ammo, unit]
		BuildConfig.STAT_PROJ_SIZE:
			if w.is_lob_aoe and w.blast_radius > 0.1:
				var bb: float = w.blast_radius
				var eb: float = minf(ui.build_config.hard_max_blast_radius, bb * (1.0 + float(lv) * ui.build_config.blast_radius_step))
				return "爆%.2f→%.2fm" % [bb, eb] if lv > 0 else "爆%.2fm" % bb
			var br: float = w.projectile_radius if w.projectile_radius > 0.0 else t.projectile_radius
			var er: float = minf(ui.build_config.hard_max_proj_radius, br * (1.0 + float(lv) * ui.build_config.proj_radius_step))
			var smoke_note: String = " +雾" if w.smoke_radius > 0.1 else ""
			return "%.2f→%.2fm%s" % [br, er, smoke_note] if lv > 0 else "%.2fm" % br
		BuildConfig.STAT_PARRY_WINDOW:
			var bt: int = t.perfect_guard_ticks
			var et: int = mini(ui.build_config.hard_max_total_parry_ticks, bt + lv * ui.build_config.parry_bonus_ticks_step)
			return "%d→%dms" % [int(roundf(CombatTypes.ticks_to_sec(bt) * 1000.0)), int(roundf(CombatTypes.ticks_to_sec(et) * 1000.0))] if lv > 0 else "%dms" % int(roundf(CombatTypes.ticks_to_sec(bt) * 1000.0))
		BuildConfig.STAT_TEMPO:
			var ch_m: float = maxf(0.50, 1.0 - float(lv) * ui.build_config.charge_time_reduce_step)
			var eff_ch: float = w.charge_time_sec * ch_m
			return "蓄%.2f→%.2fs" % [w.charge_time_sec, eff_ch] if lv > 0 else "蓄%.2fs" % w.charge_time_sec
	return ""

func _split_weapon_desc(full_desc: String) -> Array[String]:
	var idx: int = full_desc.find("|")
	if idx >= 0:
		return [full_desc.substr(0, idx).strip_edges(), full_desc.substr(idx + 1).strip_edges()]
	return [full_desc, ""]

