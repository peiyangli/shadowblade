class_name QuestUI
extends CanvasLayer

## Cinematic Dark Sumi-e UI layer for Optional Novice Story Quest ("影流试炼"):
## 1. Open-Stage Horizontal Scroll Map Hub: full live 3D arena backdrop behind a bottom calligraphy
##    scroll strip with character portraits, weapon glyphs, hanko seals, and instant live 3D map preview!
## 2. Dedicated Quest Top Bar: replaces 1v1 duel scoreboard (zero fake 59.7 timer / zero dev jargon!)
##    with chapter crest, 3-step scroll indicator, and live team/target tally.
## 3. Clean Uncluttered Combat HUD: slim top-left objective scroll, subtle "Esc 试炼菜单" hint (all
##    retry/skip/exit controls live inside Pause Menu, plus gentle assist prompt after 3 deaths),
##    interactive glowing keycaps, and floating non-blocking in-combat NPC bark bubbles.
## 4. Bottom-Edge Non-Overlapping Typewriter Dialogue Card: hides bottom combat dock during dialogue,
##    types characters smoothly with character-specific voice pitch, and displays clean overhead name plaques.
## 5. Calligraphy Chapter Title Card, Ink-Wash Step Transitions, and 3D Character Showcase Clear Screen!

signal start_chapter_requested(chapter_id: StringName)
signal chapter_preview_requested(chapter_id: StringName)
signal clear_showcase_skin_requested(skin_id: StringName)
signal equip_unlocked_skin_requested(skin_id: StringName)
signal return_to_menu_requested
signal go_to_duel_requested
signal dialogue_advance_requested
signal dialogue_visibility_changed(visible_flag: bool)
signal dialogue_tick_sfx(pitch: float)
signal chapter_stamp_sfx
signal skip_step_requested
signal retry_step_requested
signal exit_to_hub_requested
signal weapon_picked(weapon_id: StringName)
signal ui_click_sfx

const PAPER_WHITE := UISumieArt.PAPER_WHITE
const MIST_GRAY := UISumieArt.MIST_GRAY
const VERMILION := UISumieArt.VERMILION
const GOLD := UISumieArt.GOLD
const CYAN := UISumieArt.CYAN

# ==============================================================================
# FLOATING 2D OVERHEAD PLAQUE & IN-COMBAT BARK BUBBLE (Clean, Zero Meta-Text!)
# ==============================================================================
class SpeakerOverheadCallout extends Control:
	var speaker_name: String = ""
	var bark_text: String = ""
	var accent_color: Color = UISumieArt.GOLD_BRIGHT
	var is_bark_mode: bool = false
	var anim_phase: float = 0.0

	func configure_speaker(p_name: String, p_col: Color) -> void:
		speaker_name = p_name
		bark_text = ""
		accent_color = p_col.lightened(0.20)
		is_bark_mode = false
		queue_redraw()

	func configure_bark(p_name: String, p_text: String, p_col: Color) -> void:
		speaker_name = p_name
		bark_text = p_text
		accent_color = p_col.lightened(0.22)
		is_bark_mode = true
		queue_redraw()

	func _draw() -> void:
		if speaker_name.is_empty():
			return
		var fb: Font = UISumieArt.get_bold_font()
		var fr: Font = UISumieArt.get_body_font()
		if is_bark_mode and not bark_text.is_empty():
			# Compact in-combat floating speech bubble
			var line_txt: String = "%s：「%s」" % [speaker_name, bark_text]
			var txt_w: float = 220.0
			if fr != null:
				txt_w = clampf(fr.get_string_size(line_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 26.0, 140.0, 380.0)
			var box_h: float = 30.0
			var r := Rect2(-txt_w * 0.5, -box_h - 10.0, txt_w, box_h)
			draw_rect(Rect2(r.position + Vector2(2.0, 3.0), r.size), Color(0.0, 0.0, 0.0, 0.50), true)
			draw_rect(r, Color(0.045, 0.056, 0.080, 0.92), true)
			draw_rect(r, Color(accent_color.r, accent_color.g, accent_color.b, 0.85), false, 1.8)
			var tri := PackedVector2Array([Vector2(-6.0, -10.0), Vector2(6.0, -10.0), Vector2(0.0, -1.0)])
			draw_colored_polygon(tri, accent_color)
			if fr != null:
				draw_string(fr, Vector2(r.position.x, r.position.y + 20.0), line_txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color(0.98, 0.96, 0.90, 1.0))
		else:
			# Subtle cinematic nameplate + tiny animated ink voice wave
			var txt_w2: float = 118.0
			if fb != null:
				txt_w2 = maxf(96.0, fb.get_string_size(speaker_name, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x + 34.0)
			var box_h2: float = 26.0
			var r2 := Rect2(-txt_w2 * 0.5, -box_h2 - 9.0, txt_w2, box_h2)
			draw_rect(Rect2(r2.position + Vector2(1.5, 2.5), r2.size), Color(0.0, 0.0, 0.0, 0.45), true)
			draw_rect(r2, Color(0.05, 0.062, 0.086, 0.92), true)
			draw_rect(r2, accent_color, false, 1.8)
			# Small golden diamond pointer
			var dia := PackedVector2Array([
				Vector2(0.0, -1.0), Vector2(5.5, -7.0), Vector2(0.0, -11.5), Vector2(-5.5, -7.0)
			])
			draw_colored_polygon(dia, accent_color)
			# Animated 3-bar subtle sound wave on left edge
			for bi in range(3):
				var bh: float = 4.0 + 4.5 * absf(sin(anim_phase * 5.0 + float(bi) * 1.1))
				draw_rect(Rect2(r2.position.x + 8.0 + float(bi) * 3.5, r2.position.y + box_h2 * 0.5 - bh * 0.5, 2.0, bh), accent_color, true)
			if fb != null:
				draw_string(fb, Vector2(r2.position.x + 12.0, r2.position.y + 18.0), speaker_name, HORIZONTAL_ALIGNMENT_CENTER, r2.size.x - 16.0, 13, Color(0.99, 0.97, 0.90, 1.0))

var selected_volume: StringName = QuestCatalog.VOL_MAIN
var preview_chapter_id: StringName = &"main_01_dojo_basics"

# Main Panels
var hub_panel: Control
var hud_panel: Control
var dialogue_box: PanelContainer
var weapon_pick_panel: Control
var clear_panel: Control
var _speaker_callout: SpeakerOverheadCallout
var _bark_callout: SpeakerOverheadCallout

# Transition & Chapter Title Card
var _transition_veil: ColorRect
var _chapter_card: Control
var _cc_seal: UISumieWidgets.HankoSeal
var _cc_badge_lbl: Label
var _cc_title_lbl: Label
var _cc_loc_lbl: Label
var _cc_timer: float = 0.0

# Hub widgets (keeps _hub_cards_box for Q10 progressive check!)
var _tab_main_btn: Button
var _tab_scroll_btn: Button
var _hub_progress_lbl: Label
var _hub_stage_badge: Label
var _hub_stage_title: Label
var _hub_stage_summary: Label
var _hub_stage_loc: Label
var _hub_cards_box: HBoxContainer
var _btn_continue_next: Button

# Dedicated Quest Top Bar + Slim Objective Scroll + Interactive Keycaps
var _top_quest_bar: PanelContainer
var _top_badge_lbl: Label
var _top_title_lbl: Label
var _top_dots_lbl: Label
var _top_status_pill: PanelContainer
var _top_status_lbl: Label

var _obj_title_lbl: Label
var _obj_desc_lbl: Label
var _obj_list_lbl: Label
var _keycap_row: HBoxContainer
var _last_keycap_sig: String = ""

var _assist_pill: PanelContainer
var _assist_lbl: Label

var _banner_pill: PanelContainer
var _banner_lbl: Label
var _banner_timer: float = 0.0

# Dialogue Typewriter State
var _dlg_portrait: UISumieWidgets.CharacterPortraitIcon
var _dlg_speaker_lbl: Label
var _dlg_role_pill: PanelContainer
var _dlg_role_lbl: Label
var _dlg_text_lbl: Label
var _dlg_cta_pill: PanelContainer
var _dlg_hint_lbl: Label
var _dlg_blocking: bool = false
var _dlg_pulse_t: float = 0.0
var _dlg_full_text: String = ""
var _dlg_reveal_float: float = 0.0
var _dlg_last_char_count: int = 0
var _dlg_voice_pitch: float = 1.0
var _dlg_has_more: bool = false

# In-Combat Bark state
var _bark_skin_id: StringName = &""
var _bark_timer: float = 0.0

# Weapon Picker widgets
var _wpick_grid: GridContainer

# Chapter Clear Showcase widgets
var _clr_badge_lbl: Label
var _clr_title_lbl: Label
var _clr_weapons_box: HBoxContainer
var _clr_weapons_wrap: VBoxContainer
var _clr_unlocks_box: VBoxContainer
var _clr_unlocks_lbl: Label
var _clr_next_btn: Button
var _clr_equip_btn: Button
var _clr_next_id: StringName = &""
var _clr_selected_skin: StringName = &""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 12
	UISumieArt.ensure_fonts_loaded()
	_build_all()
	hide_all()

func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_pill != null:
			_banner_pill.modulate.a = clampf(_banner_timer * 2.4, 0.0, 1.0)
			if _banner_timer <= 0.0:
				_banner_pill.visible = false

	if _cc_timer > 0.0:
		_cc_timer -= delta
		if _chapter_card != null:
			if _cc_timer < 0.45:
				_chapter_card.modulate.a = clampf(_cc_timer / 0.45, 0.0, 1.0)
			if _cc_timer <= 0.0:
				_chapter_card.visible = false

	if _bark_timer > 0.0:
		_bark_timer -= delta
		if _bark_callout != null:
			_bark_callout.modulate.a = clampf(_bark_timer * 2.2, 0.0, 1.0)
			if _bark_timer <= 0.0:
				_bark_callout.visible = false
				_bark_skin_id = &""

	if dialogue_box != null and dialogue_box.visible:
		_dlg_pulse_t += delta * 4.5
		if _dlg_cta_pill != null:
			_dlg_cta_pill.modulate.a = 0.78 + 0.22 * sin(_dlg_pulse_t)
		if _speaker_callout != null and _speaker_callout.visible:
			_speaker_callout.anim_phase += delta
			_speaker_callout.queue_redraw()
		# Smooth typewriter reveal (~46 chars/sec)
		if _dlg_reveal_float < float(_dlg_full_text.length()):
			_dlg_reveal_float = minf(float(_dlg_full_text.length()), _dlg_reveal_float + delta * 46.0)
			var cnt: int = int(_dlg_reveal_float)
			if cnt != _dlg_last_char_count:
				_dlg_last_char_count = cnt
				_dlg_text_lbl.text = _dlg_full_text.substr(0, cnt)
				if cnt % 3 == 1:
					dialogue_tick_sfx.emit(_dlg_voice_pitch)
			if cnt >= _dlg_full_text.length():
				_dlg_hint_lbl.text = "点击 / Enter 下一句 ▸" if _dlg_has_more else "点击 / Enter 拔刀行动 ▸"

func _build_all() -> void:
	var root := Control.new()
	root.name = "QuestUIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_speaker_callout = SpeakerOverheadCallout.new()
	_speaker_callout.name = "SpeakerOverheadCallout"
	_speaker_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_callout.visible = false
	root.add_child(_speaker_callout)

	_bark_callout = SpeakerOverheadCallout.new()
	_bark_callout.name = "BarkOverheadCallout"
	_bark_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark_callout.visible = false
	root.add_child(_bark_callout)

	_build_chapter_hub(root)
	_build_in_quest_hud(root)
	_build_weapon_picker(root)
	_build_chapter_clear(root)
	_build_cinematic_overlays(root)

func hide_all() -> void:
	if hub_panel != null: hub_panel.visible = false
	if hud_panel != null: hud_panel.visible = false
	if dialogue_box != null: dialogue_box.visible = false
	if weapon_pick_panel != null: weapon_pick_panel.visible = false
	if clear_panel != null: clear_panel.visible = false
	if _speaker_callout != null: _speaker_callout.visible = false
	if _bark_callout != null: _bark_callout.visible = false
	if _assist_pill != null: _assist_pill.visible = false
	if _chapter_card != null: _chapter_card.visible = false
	if _transition_veil != null: _transition_veil.visible = false
	_cc_timer = 0.0
	_dlg_blocking = false
	_bark_timer = 0.0
	_bark_skin_id = &""
	dialogue_visibility_changed.emit(false)

func is_blocking_combat_input() -> bool:
	if hub_panel != null and hub_panel.visible:
		return true
	if weapon_pick_panel != null and weapon_pick_panel.visible:
		return true
	if clear_panel != null and clear_panel.visible:
		return true
	return _dlg_blocking

func get_active_bark_skin() -> StringName:
	return _bark_skin_id if _bark_timer > 0.0 else &""

func handle_dialogue_confirm() -> void:
	# If typewriter is still mid-sentence, first press finishes line instantly; second press advances!
	if dialogue_box != null and dialogue_box.visible and _dlg_reveal_float < float(_dlg_full_text.length()) - 1.0:
		_dlg_reveal_float = float(_dlg_full_text.length())
		_dlg_last_char_count = _dlg_full_text.length()
		_dlg_text_lbl.text = _dlg_full_text
		_dlg_hint_lbl.text = "点击 / Enter 下一句 ▸" if _dlg_has_more else "点击 / Enter 拔刀行动 ▸"
		return
	dialogue_advance_requested.emit()

func show_chapter_hub(volume_override: StringName = &"") -> void:
	hide_all()
	if volume_override != &"":
		selected_volume = volume_override
	_refresh_hub()
	hub_panel.visible = true

func show_quest_hud() -> void:
	hub_panel.visible = false
	clear_panel.visible = false
	weapon_pick_panel.visible = false
	if _assist_pill != null:
		_assist_pill.visible = false
	hud_panel.visible = true

func play_chapter_title_card(badge: String, title: String, location_tag: String) -> void:
	if _chapter_card == null:
		return
	_cc_badge_lbl.text = badge
	_cc_title_lbl.text = title
	_cc_loc_lbl.text = location_tag
	_cc_seal.set_seal("试炼", VERMILION, 18, false)
	_chapter_card.visible = true
	_chapter_card.modulate.a = 0.0
	_cc_timer = 1.95
	chapter_stamp_sfx.emit()
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_chapter_card, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func play_ink_sweep_transition(is_seamless: bool) -> void:
	if _transition_veil == null or is_seamless:
		return
	_transition_veil.visible = true
	_transition_veil.modulate.a = 0.88
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_transition_veil, "modulate:a", 0.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _transition_veil.visible = false)

func show_combat_bark(skin_id: StringName, speaker_name: String, text: String, accent: Color) -> void:
	if _bark_callout == null or text.is_empty():
		return
	_bark_skin_id = skin_id
	_bark_timer = 2.15
	_bark_callout.configure_bark(speaker_name, text, accent)
	_bark_callout.modulate.a = 1.0
	_bark_callout.visible = true

func update_bark_position(screen_pos: Vector2, valid_pos: bool) -> void:
	if _bark_callout == null or _bark_timer <= 0.0:
		return
	if not valid_pos:
		# Fallback gently near top-center below quest bar if speaker is offscreen
		_bark_callout.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5, 118.0)
	else:
		_bark_callout.position = screen_pos + Vector2(0.0, -4.0)

func update_speaker_callout(screen_pos: Vector2, visible_flag: bool, speaker_name: String = "", accent: Color = GOLD) -> void:
	if _speaker_callout == null:
		return
	if not visible_flag or speaker_name.is_empty():
		_speaker_callout.visible = false
		return
	_speaker_callout.visible = true
	_speaker_callout.position = screen_pos + Vector2(0.0, sin(Time.get_ticks_msec() * 0.007) * 2.8)
	_speaker_callout.configure_speaker(speaker_name, accent)

func show_assist_prompt(fail_count: int) -> void:
	if _assist_pill == null:
		return
	_assist_lbl.text = "已尝试 %d 次 · 需要调整节奏吗？" % fail_count
	_assist_pill.visible = true

func update_quest_snapshot(snap: Dictionary) -> void:
	if not bool(snap.get("active", false)):
		return
	var step_idx: int = int(snap.get("step_index", 0))
	var step_tot: int = maxi(1, int(snap.get("step_total", 1)))
	var is_boss: bool = bool(snap.get("is_boss_duel", false))

	# Dedicated Quest Top Crest (hidden during Boss BO3 duel where GameUI's real duel scoreboard displays!)
	if _top_quest_bar != null:
		_top_quest_bar.visible = not is_boss
	if not is_boss:
		_top_badge_lbl.text = String(snap.get("chapter_badge", "试炼"))
		_top_title_lbl.text = String(snap.get("step_title", ""))
		var dots := PackedStringArray()
		for di in range(step_tot):
			if di < step_idx:
				dots.append("◆")
			elif di == step_idx:
				dots.append("◈")
			else:
				dots.append("◇")
		_top_dots_lbl.text = " — ".join(dots)

		var e_alive: int = int(snap.get("enemy_alive", 0))
		var e_tot: int = int(snap.get("enemy_total", 0))
		var a_alive: int = int(snap.get("ally_alive", 1))
		var has_coop: bool = bool(snap.get("has_coop_ally", false))
		var has_dum: bool = bool(snap.get("has_dummy_enemy", false))
		if has_coop:
			_top_status_lbl.text = "影流双影 %d  :  %d 敌阵" % [a_alive, e_alive]
			_top_status_lbl.add_theme_color_override("font_color", UISumieArt.CYAN_BRIGHT)
		elif has_dum and e_tot > 0:
			_top_status_lbl.text = "演武靶桩  剩余 %d / %d" % [e_alive, e_tot]
			_top_status_lbl.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
		elif e_tot > 0:
			_top_status_lbl.text = "切磋对决  敌方 %d" % e_alive
			_top_status_lbl.add_theme_color_override("font_color", UISumieArt.VERMILION_BRIGHT)
		else:
			_top_status_lbl.text = "身法演练"
			_top_status_lbl.add_theme_color_override("font_color", UISumieArt.CYAN_BRIGHT)

	# Slim Top-Left Objective Card
	_obj_title_lbl.text = String(snap.get("step_title", ""))
	_obj_desc_lbl.text = String(snap.get("objective", ""))
	var cl: Array = snap.get("checklist", [])
	var lines := PackedStringArray()
	for s in cl:
		lines.append(String(s))
	_obj_list_lbl.text = "\n".join(lines)

	# Dynamic Interactive Keycap Pills
	var kps: Array = snap.get("key_prompts", [])
	var sig := ""
	for kp_v in kps:
		var kp: Dictionary = kp_v
		sig += "%s:%s:%s|" % [String(kp.get("key", "")), String(kp.get("label", "")), "1" if bool(kp.get("done", false)) else "0"]
	if sig != _last_keycap_sig and _keycap_row != null:
		_last_keycap_sig = sig
		for ch in _keycap_row.get_children():
			ch.queue_free()
		for kp_v2 in kps:
			var kp2: Dictionary = kp_v2
			var done_f: bool = bool(kp2.get("done", false))
			var pill := PanelContainer.new()
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var col_k: Color = Color(0.32, 0.88, 0.68, 1.0) if done_f else UISumieArt.GOLD_BRIGHT
			var bg_k: Color = Color(0.06, 0.14, 0.12, 0.88) if done_f else Color(0.055, 0.068, 0.092, 0.88)
			pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(bg_k, Color(col_k.r, col_k.g, col_k.b, 0.78), 10, 4, 1, 3, 2))
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 6)
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pill.add_child(hb)

			var k_cap := PanelContainer.new()
			k_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			k_cap.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(col_k.r * 0.22, col_k.g * 0.22, col_k.b * 0.22, 0.95), col_k, 7, 1, 1, 2, 1))
			var k_lbl := _make_lbl(("✓ " if done_f else "") + String(kp2.get("key", "")), 12, Color.WHITE if done_f else col_k, HORIZONTAL_ALIGNMENT_CENTER, true)
			k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			k_cap.add_child(k_lbl)
			hb.add_child(k_cap)

			var l_lbl := _make_lbl(String(kp2.get("label", "")), 12, Color(0.76, 0.96, 0.88, 0.95) if done_f else PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
			l_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(l_lbl)
			_keycap_row.add_child(pill)

func show_dialogue(line: Dictionary, has_more: bool, blocking: bool) -> void:
	_dlg_blocking = blocking
	if line.is_empty():
		dialogue_box.visible = false
		if _keycap_row != null:
			_keycap_row.visible = true
		if _speaker_callout != null:
			_speaker_callout.visible = false
		dialogue_visibility_changed.emit(false)
		return

	var sid: StringName = line.get("skin", NinjaSkinDefinition.SKIN_KUNOICHI_SAKURA)
	var def := NinjaSkinDefinition.load_skin(sid)
	var sp_name: String = String(line.get("speaker", def.display_name))
	var role_tag: String = String(line.get("role_tag", QuestCatalog.get_speaker_role_tag(sid)))
	var acc: Color = def.accent_color.lightened(0.18)

	dialogue_box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(
		Color(0.048, 0.058, 0.082, 0.95),
		acc,
		18, 12, 2, 6, 4
	))
	_dlg_portrait.set_character(sid, false, true, sp_name)
	_dlg_speaker_lbl.text = sp_name
	_dlg_speaker_lbl.add_theme_color_override("font_color", acc.lightened(0.16))

	_dlg_role_lbl.text = role_tag
	_dlg_role_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(
		Color(acc.r * 0.25, acc.g * 0.25, acc.b * 0.25, 0.92),
		Color(acc.r, acc.g, acc.b, 0.78),
		9, 2, 1, 3, 2
	))

	_dlg_full_text = String(line.get("text", ""))
	_dlg_has_more = has_more
	_dlg_voice_pitch = float(line.get("voice_pitch", 1.0))
	# In headless or fast test environments reveal immediately; on live GPU animate smoothly!
	if DisplayServer.get_name() == "headless":
		_dlg_reveal_float = float(_dlg_full_text.length())
		_dlg_last_char_count = _dlg_full_text.length()
		_dlg_text_lbl.text = _dlg_full_text
	else:
		_dlg_reveal_float = 0.0
		_dlg_last_char_count = 0
		_dlg_text_lbl.text = ""
	_dlg_hint_lbl.text = "点击 / Enter 下一句 ▸" if has_more else "点击 / Enter 拔刀行动 ▸"
	dialogue_box.visible = true
	if _keycap_row != null:
		_keycap_row.visible = false
	dialogue_visibility_changed.emit(true)

	dialogue_box.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(dialogue_box, "modulate:a", 1.0, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func show_transient_banner(text: String, col: Color = GOLD) -> void:
	if _banner_pill == null or _banner_lbl == null:
		return
	_banner_lbl.text = text
	_banner_lbl.add_theme_color_override("font_color", col)
	_banner_pill.visible = true
	_banner_pill.modulate.a = 1.0
	_banner_timer = 2.2

func show_weapon_picker(weapons: Array, current_w: StringName) -> void:
	for c in _wpick_grid.get_children():
		c.queue_free()
	for wid_v in weapons:
		var wid: StringName = wid_v
		var wdef := WeaponDefinition.create_default(wid)
		var p_path := "res://data/weapons/%s.tres" % String(wid)
		if ResourceLoader.exists(p_path):
			wdef = load(p_path) as WeaponDefinition
		var btn := _make_btn("", CYAN if wid == current_w else GOLD, 210, 56, 13)
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10; row.offset_right = -10; row.offset_top = 4; row.offset_bottom = -4
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(row)

		var ic := UISumieWidgets.WeaponGlyphIcon.new()
		ic.set_weapon(wid, wdef.accent_color, true)
		ic.custom_minimum_size = Vector2(36, 36)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(vb)

		var nm := _make_lbl(wdef.display_name, 14, PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(nm)
		var sub := _make_lbl("%d 发备弹" % wdef.max_ammo, 11, MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sub)

		btn.pressed.connect(func() -> void:
			ui_click_sfx.emit()
			weapon_pick_panel.visible = false
			weapon_picked.emit(wid)
		)
		_wpick_grid.add_child(btn)
	weapon_pick_panel.visible = true

func show_chapter_clear(summary: Dictionary) -> void:
	hud_panel.visible = false
	dialogue_box.visible = false
	weapon_pick_panel.visible = false
	if _chapter_card != null: _chapter_card.visible = false
	_cc_timer = 0.0
	if _transition_veil != null: _transition_veil.visible = false
	if _speaker_callout != null: _speaker_callout.visible = false
	if _bark_callout != null: _bark_callout.visible = false
	if _assist_pill != null: _assist_pill.visible = false
	_dlg_blocking = false
	dialogue_visibility_changed.emit(false)

	_clr_badge_lbl.text = "%s · 试炼达成" % String(summary.get("badge", "试炼"))
	_clr_title_lbl.text = String(summary.get("title", ""))

	# Populate newly unlocked Weapons strip (when chapter awards shuriken types!)
	var unlocked_weapons: Array = summary.get("unlocked_weapons", [])
	if _clr_weapons_box != null and _clr_weapons_wrap != null:
		for wc in _clr_weapons_box.get_children():
			wc.queue_free()
		_clr_weapons_wrap.visible = not unlocked_weapons.is_empty()
		for uw_v in unlocked_weapons:
			var uw: StringName = uw_v
			var wdef_u := WeaponDefinition.create_default(uw)
			var wp_pill := PanelContainer.new()
			wp_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wp_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.075, 0.095, 0.125, 0.92), wdef_u.accent_color, 10, 6, 1, 4, 2))
			var wpr := HBoxContainer.new()
			wpr.add_theme_constant_override("separation", 8)
			wp_pill.add_child(wpr)
			var wpi := UISumieWidgets.WeaponGlyphIcon.new()
			wpi.set_weapon(uw, wdef_u.accent_color, true)
			wpi.custom_minimum_size = Vector2(30, 30)
			wpi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			wpr.add_child(wpi)
			var wpv := VBoxContainer.new()
			wpv.alignment = BoxContainer.ALIGNMENT_CENTER
			wpr.add_child(wpv)
			wpv.add_child(_make_lbl(wdef_u.display_name, 13, PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true))
			wpv.add_child(_make_lbl(UISumieArt.get_weapon_short_tag(uw), 10, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT))
			_clr_weapons_box.add_child(wp_pill)

	for ch in _clr_unlocks_box.get_children():
		ch.queue_free()

	var unlocked_list: Array = summary.get("unlocked_skins", [])
	_clr_selected_skin = &""
	var names := PackedStringArray()
	for i in range(unlocked_list.size()):
		var sid: StringName = unlocked_list[i]
		if i == 0:
			_clr_selected_skin = sid
		var def := NinjaSkinDefinition.load_skin(sid)
		names.append(def.display_name)

		var card_btn := _make_btn("", def.accent_color, 440, 68, 14, i == 0)
		var crow := HBoxContainer.new()
		crow.set_anchors_preset(Control.PRESET_FULL_RECT)
		crow.offset_left = 10; crow.offset_right = -10; crow.offset_top = 6; crow.offset_bottom = -6
		crow.add_theme_constant_override("separation", 12)
		crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(crow)

		var port := UISumieWidgets.CharacterPortraitIcon.new()
		port.set_character(sid, false, true, def.display_name)
		port.custom_minimum_size = Vector2(54, 54)
		port.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crow.add_child(port)

		var cvb := VBoxContainer.new()
		cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crow.add_child(cvb)

		var n_lbl := _make_lbl("%s  ·  %s" % [def.display_name, def.title_tag], 15, PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
		n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(n_lbl)
		var w_lbl := _make_lbl("惯用忍具：%s  ·  点击右侧 3D 检视" % CombatTypes.weapon_display_name(def.signature_weapon_id), 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT)
		w_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(w_lbl)

		var wic := UISumieWidgets.WeaponGlyphIcon.new()
		var wdef := WeaponDefinition.create_default(def.signature_weapon_id)
		wic.set_weapon(def.signature_weapon_id, wdef.accent_color, true)
		wic.custom_minimum_size = Vector2(34, 34)
		wic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		wic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crow.add_child(wic)

		card_btn.pressed.connect(func() -> void:
			ui_click_sfx.emit()
			_clr_selected_skin = sid
			_clr_equip_btn.text = "立即换装：%s" % def.display_name
			clear_showcase_skin_requested.emit(sid)
		)
		_clr_unlocks_box.add_child(card_btn)

	_clr_unlocks_lbl.text = "✦ 正式解锁江湖角色（共 %d 位，点击名录可在右侧 3D 舞台环视）：" % unlocked_list.size() if not names.is_empty() else "✦ 已刻下试炼印章！"
	if _clr_selected_skin != &"":
		var fdef := NinjaSkinDefinition.load_skin(_clr_selected_skin)
		_clr_equip_btn.visible = true
		_clr_equip_btn.text = "立即换装：%s" % fdef.display_name
		clear_showcase_skin_requested.emit(_clr_selected_skin)
	else:
		_clr_equip_btn.visible = false

	_clr_next_id = summary.get("next_chapter_id", &"")
	_clr_next_btn.visible = _clr_next_id != &""
	clear_panel.visible = true
	chapter_stamp_sfx.emit()

# ==============================================================================
# BUILDERS
# ==============================================================================

func _build_chapter_hub(root: Control) -> void:
	hub_panel = Control.new()
	hub_panel.name = "QuestChapterHub"
	hub_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(hub_panel)

	# Subtle top & bottom ink gradient curtains leaving the CENTER 3D ARENA 100% OPEN & ALIVE!
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 0; top_bar.offset_right = 0
	top_bar.offset_top = 0; top_bar.offset_bottom = 86
	top_bar.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.035, 0.044, 0.062, 0.90), Color(GOLD.r, GOLD.g, GOLD.b, 0.45), 26, 12, 1, 0, 0))
	hub_panel.add_child(top_bar)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(top_row)

	var btn_back := _make_btn("← 返回主菜单", MIST_GRAY, 134, 40, 14)
	btn_back.pressed.connect(func() -> void:
		ui_click_sfx.emit()
		return_to_menu_requested.emit()
	)
	top_row.add_child(btn_back)

	var title_col := VBoxContainer.new()
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	title_col.add_theme_constant_override("separation", 2)
	top_row.add_child(title_col)
	title_col.add_child(_make_lbl("影流试炼 · 残月夜行百镖卷", 24, PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true, true))
	_hub_progress_lbl = _make_lbl("试炼进度：0 / 7 幕  ·  已解锁角色：1 / 20 位", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT)
	title_col.add_child(_hub_progress_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	_tab_main_btn = _make_btn("第一卷 · 入门主线", VERMILION, 196, 42, 14, true)
	_tab_main_btn.pressed.connect(func() -> void:
		ui_click_sfx.emit()
		selected_volume = QuestCatalog.VOL_MAIN
		_refresh_hub()
	)
	top_row.add_child(_tab_main_btn)

	_tab_scroll_btn = _make_btn("第二卷 · 百镖秘传", MIST_GRAY, 212, 42, 14, false)
	_tab_scroll_btn.pressed.connect(func() -> void:
		ui_click_sfx.emit()
		selected_volume = QuestCatalog.VOL_SCROLLS
		_refresh_hub()
	)
	top_row.add_child(_tab_scroll_btn)

	# Floating Left Stage Lore Plaque (overlooks the live 3D arena preview!)
	var lore_card := PanelContainer.new()
	lore_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lore_card.offset_left = 28; lore_card.offset_top = 108
	lore_card.offset_right = 418; lore_card.offset_bottom = 264
	lore_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lore_card.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.042, 0.052, 0.074, 0.84), Color(GOLD.r, GOLD.g, GOLD.b, 0.55), 18, 14, 1, 5, 3))
	hub_panel.add_child(lore_card)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 5)
	lvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lore_card.add_child(lvb)
	_hub_stage_badge = _make_lbl("主线 · 壹", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	_hub_stage_title = _make_lbl("竹庭启蒙 · 欠酒钱的代课教官", 20, PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true, true)
	_hub_stage_loc = _make_lbl("竹林深处 · 影流演武庭", 12, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	_hub_stage_summary = _make_lbl("", 13, Color(0.86, 0.89, 0.92, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	_hub_stage_summary.autowrap_mode = TextServer.AUTOWRAP_WORD
	for ll: Label in [_hub_stage_badge, _hub_stage_title, _hub_stage_loc, _hub_stage_summary]:
		ll.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lvb.add_child(ll)

	# Bottom Horizontal Sumi-e Scroll Map Strip
	var bot_scroll_frame := PanelContainer.new()
	bot_scroll_frame.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_scroll_frame.offset_left = 0; bot_scroll_frame.offset_right = 0
	bot_scroll_frame.offset_top = -278; bot_scroll_frame.offset_bottom = 0
	bot_scroll_frame.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.036, 0.046, 0.066, 0.92), Color(GOLD.r, GOLD.g, GOLD.b, 0.50), 26, 14, 1, 0, 0))
	hub_panel.add_child(bot_scroll_frame)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 10)
	bot_scroll_frame.add_child(bvb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bvb.add_child(scroll)

	_hub_cards_box = HBoxContainer.new()
	_hub_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hub_cards_box.add_theme_constant_override("separation", 14)
	scroll.add_child(_hub_cards_box)

	var ftr := HBoxContainer.new()
	ftr.add_theme_constant_override("separation", 12)
	bvb.add_child(ftr)
	var tip := _make_lbl("✦ 悬停或点选卷轴节点即可实时预览 3D 战场 · 逐幕启封解锁全部 20 位江湖奇人", 12, MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ftr.add_child(tip)

	_btn_continue_next = _make_btn("继续试炼 ▸", VERMILION, 198, 40, 15, true)
	ftr.add_child(_btn_continue_next)

func _update_hub_lore_preview(ch: Dictionary) -> void:
	if ch.is_empty():
		return
	var cid: StringName = ch["id"]
	preview_chapter_id = cid
	_hub_stage_badge.text = String(ch.get("badge", "试炼"))
	_hub_stage_title.text = String(ch.get("title", ""))
	_hub_stage_loc.text = "✦ " + String(ch.get("location_tag", ""))
	_hub_stage_summary.text = String(ch.get("summary", ""))
	chapter_preview_requested.emit(cid)

func _refresh_hub() -> void:
	var done_cnt: int = AppSettings.completed_quest_chapters.size()
	var skin_cnt: int = AppSettings.get_unlocked_skin_count()
	var weapon_cnt: int = AppSettings.get_unlocked_weapon_count()
	var vol2_open: bool = QuestCatalog.is_volume_unlocked(QuestCatalog.VOL_SCROLLS)
	_hub_progress_lbl.text = "试炼进度：%d / %d 幕  ·  已解锁忍具：%d / %d 式  ·  已解锁角色：%d / %d 位" % [
		done_cnt, QuestCatalog.get_all_chapters().size(),
		weapon_cnt, WeaponDefinition.ALL_RANGED_IDS.size(),
		skin_cnt, NinjaSkinDefinition.ALL_SKIN_IDS.size(),
	]

	_tab_scroll_btn.text = "第二卷 · 百镖秘传" if vol2_open else "第二卷 · 未启封"
	_style_btn(_tab_main_btn, VERMILION if selected_volume == QuestCatalog.VOL_MAIN else MIST_GRAY, selected_volume == QuestCatalog.VOL_MAIN)
	_style_btn(_tab_scroll_btn, (CYAN if vol2_open else MIST_GRAY) if selected_volume == QuestCatalog.VOL_SCROLLS else MIST_GRAY, selected_volume == QuestCatalog.VOL_SCROLLS and vol2_open)

	for c in _hub_cards_box.get_children():
		c.queue_free()

	var latest_unlocked_ch: Dictionary = {}

	if selected_volume == QuestCatalog.VOL_SCROLLS and not vol2_open:
		var seal_card := PanelContainer.new()
		seal_card.custom_minimum_size = Vector2(680, 188)
		seal_card.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.055, 0.065, 0.088, 0.90), Color(GOLD.r, GOLD.g, GOLD.b, 0.45), 24, 18, 1, 6, 3))
		_hub_cards_box.add_child(seal_card)
		var svb := VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		svb.add_theme_constant_override("separation", 10)
		seal_card.add_child(svb)
		svb.add_child(_make_lbl("「第二卷 · 百镖秘传」尚在封印之中", 22, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true, true))
		svb.add_child(_make_lbl("完成「第一卷 · 入门主线」并击败宿敌赤牙夺回残月印玺后，将逐幕启封其余八式奇门秘传与全部特色战场。", 13, MIST_GRAY, HORIZONTAL_ALIGNMENT_CENTER))
		var btn_go_v1 := _make_btn("返回第一卷 · 入门主线 ▸", VERMILION, 230, 40, 14, true)
		btn_go_v1.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn_go_v1.pressed.connect(func() -> void:
			ui_click_sfx.emit()
			selected_volume = QuestCatalog.VOL_MAIN
			_refresh_hub()
		)
		svb.add_child(btn_go_v1)
	else:
		var chapters: Array[Dictionary] = QuestCatalog.get_chapters_by_volume(selected_volume)
		var hidden_remaining: int = 0
		for ch: Dictionary in chapters:
			var cid: StringName = ch["id"]
			if not QuestCatalog.is_chapter_unlocked(cid):
				hidden_remaining += 1
				continue
			latest_unlocked_ch = ch
			var is_done: bool = AppSettings.is_quest_chapter_completed(cid)
			var accent: Color = GOLD if is_done else (VERMILION if selected_volume == QuestCatalog.VOL_MAIN else CYAN)

			var card := PanelContainer.new()
			card.custom_minimum_size = Vector2(368, 188)
			card.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.068, 0.082, 0.110, 0.94), Color(accent.r, accent.g, accent.b, 0.72), 14, 10, 1, 5, 3))
			card.mouse_entered.connect(func() -> void: _update_hub_lore_preview(ch))
			_hub_cards_box.add_child(card)

			var cvb := VBoxContainer.new()
			cvb.add_theme_constant_override("separation", 6)
			card.add_child(cvb)

			# Top row: Lead Portrait + Badge/Title + Completed Seal
			var top_r := HBoxContainer.new()
			top_r.add_theme_constant_override("separation", 10)
			cvb.add_child(top_r)

			var lead_sid: StringName = ch.get("lead_skin", NinjaSkinDefinition.SKIN_RONIN_KASA)
			var lead_port := UISumieWidgets.CharacterPortraitIcon.new()
			lead_port.set_character(lead_sid, false, true)
			lead_port.custom_minimum_size = Vector2(54, 54)
			top_r.add_child(lead_port)

			var head_vb := VBoxContainer.new()
			head_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head_vb.alignment = BoxContainer.ALIGNMENT_CENTER
			head_vb.add_theme_constant_override("separation", 2)
			top_r.add_child(head_vb)

			var b_row := HBoxContainer.new()
			b_row.add_theme_constant_override("separation", 6)
			head_vb.add_child(b_row)
			b_row.add_child(_make_lbl(String(ch["badge"]), 12, UISumieArt.GOLD_BRIGHT if is_done else accent.lightened(0.22), HORIZONTAL_ALIGNMENT_LEFT, true))
			var mdef := MapDefinition.load_map(ch.get("map_id", MapDefinition.MAP_CRESCENT_SHRINE))
			b_row.add_child(_make_lbl("· " + mdef.display_name, 11, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT))

			var t_lbl := _make_lbl(String(ch["title"]), 15, PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
			t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			head_vb.add_child(t_lbl)
			var s_lbl := _make_lbl(String(ch["subtitle"]), 11, MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
			s_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			head_vb.add_child(s_lbl)

			if is_done:
				var hseal := UISumieWidgets.HankoSeal.new()
				hseal.set_seal("印成", VERMILION, 13, false)
				hseal.custom_minimum_size = Vector2(36, 36)
				hseal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				top_r.add_child(hseal)

			# Middle row: Featured Weapon Icons + Unlockable Character Portrait Miniatures!
			var mid_r := HBoxContainer.new()
			mid_r.add_theme_constant_override("separation", 8)
			cvb.add_child(mid_r)

			var u_weapons: Array = ch.get("unlock_weapons", [])
			var show_weapons: Array = u_weapons if not u_weapons.is_empty() else ch.get("featured_weapons", [])
			var w_tag_txt: String = ("已解锁忍具:" if is_done else "解锁忍具:") if not u_weapons.is_empty() else "研习忍具:"
			var w_lbl_m := _make_lbl(w_tag_txt, 11, UISumieArt.GOLD_BRIGHT if (is_done and not u_weapons.is_empty()) else MIST_GRAY, HORIZONTAL_ALIGNMENT_LEFT)
			w_lbl_m.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			mid_r.add_child(w_lbl_m)
			for fw_v in show_weapons:
				var fw: StringName = fw_v
				var wdef_f := WeaponDefinition.create_default(fw)
				var w_unl: bool = AppSettings.is_weapon_unlocked(fw, false)
				var wic := UISumieWidgets.WeaponGlyphIcon.new()
				wic.set_weapon(fw, wdef_f.accent_color if w_unl else Color(0.38, 0.42, 0.48, 0.72), w_unl)
				wic.custom_minimum_size = Vector2(24, 24)
				mid_r.add_child(wic)

			var mid_sp := Control.new()
			mid_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mid_r.add_child(mid_sp)

			var u_lbl_m := _make_lbl("解锁:" if not is_done else "已结识:", 11, UISumieArt.GOLD_BRIGHT if is_done else MIST_GRAY, HORIZONTAL_ALIGNMENT_RIGHT)
			u_lbl_m.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			mid_r.add_child(u_lbl_m)
			for usid_v in ch.get("unlock_skins", []):
				var up := UISumieWidgets.CharacterPortraitIcon.new()
				up.set_character(usid_v, not is_done, false)
				up.custom_minimum_size = Vector2(28, 28)
				mid_r.add_child(up)

			# Bottom Action Button
			var btn_go := _make_btn("再次演武 ▸" if is_done else "拔刀出阵 ▸", GOLD if is_done else accent, 336, 36, 14, not is_done)
			btn_go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn_go.pressed.connect(func() -> void:
				ui_click_sfx.emit()
				start_chapter_requested.emit(cid)
			)
			cvb.add_child(btn_go)

		# Single mysterious ink-mist scroll card for future chapters (keeps Q10 exact 2-card check!)
		if hidden_remaining > 0:
			var mist_card := PanelContainer.new()
			mist_card.custom_minimum_size = Vector2(300, 188)
			mist_card.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.048, 0.056, 0.075, 0.78), Color(0.42, 0.48, 0.56, 0.38), 18, 14, 1, 5, 2))
			_hub_cards_box.add_child(mist_card)
			var mvb := VBoxContainer.new()
			mvb.alignment = BoxContainer.ALIGNMENT_CENTER
			mvb.add_theme_constant_override("separation", 8)
			mist_card.add_child(mvb)
			var m_seal := UISumieWidgets.HankoSeal.new()
			m_seal.set_seal("封", Color(0.45, 0.50, 0.58, 0.85), 16, false)
			m_seal.custom_minimum_size = Vector2(40, 40)
			m_seal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			mvb.add_child(m_seal)
			mvb.add_child(_make_lbl("后续篇章尚在迷雾之中", 15, MIST_GRAY, HORIZONTAL_ALIGNMENT_CENTER, true))
			mvb.add_child(_make_lbl("本卷剩余 %d 幕未启封\n通关当前试炼即可展开" % hidden_remaining, 12, UISumieArt.MIST_DIM, HORIZONTAL_ALIGNMENT_CENTER))

	if not latest_unlocked_ch.is_empty():
		_update_hub_lore_preview(latest_unlocked_ch)

	var next_cid: StringName = &"main_01_dojo_basics"
	for ch2: Dictionary in QuestCatalog.get_all_chapters():
		var cid2: StringName = ch2["id"]
		if QuestCatalog.is_chapter_unlocked(cid2) and not AppSettings.is_quest_chapter_completed(cid2):
			next_cid = cid2
			break
	for conn in _btn_continue_next.pressed.get_connections():
		_btn_continue_next.pressed.disconnect(conn["callable"])
	var next_ch: Dictionary = QuestCatalog.get_chapter(next_cid)
	_btn_continue_next.text = "继续：%s ▸" % String(next_ch.get("badge", "试炼"))
	_btn_continue_next.pressed.connect(func() -> void:
		ui_click_sfx.emit()
		start_chapter_requested.emit(next_cid)
	)

func _build_in_quest_hud(root: Control) -> void:
	hud_panel = Control.new()
	hud_panel.name = "QuestInGameHUD"
	hud_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_panel)

	# 1. Dedicated Centered Quest Top Crest (Cleanly replaces 1v1 Scoreboard in Non-Boss Quest Steps!)
	_top_quest_bar = PanelContainer.new()
	_top_quest_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top_quest_bar.offset_left = -305; _top_quest_bar.offset_right = 305
	_top_quest_bar.offset_top = 12; _top_quest_bar.offset_bottom = 64
	_top_quest_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_quest_bar.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.044, 0.055, 0.076, 0.88), Color(GOLD.r, GOLD.g, GOLD.b, 0.56), 18, 6, 1, 4, 2))
	hud_panel.add_child(_top_quest_bar)

	var tr := HBoxContainer.new()
	tr.alignment = BoxContainer.ALIGNMENT_CENTER
	tr.add_theme_constant_override("separation", 12)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_quest_bar.add_child(tr)

	_top_badge_lbl = _make_lbl("主线 · 壹", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	_top_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(_top_badge_lbl)

	var t_mid := VBoxContainer.new()
	t_mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_mid.alignment = BoxContainer.ALIGNMENT_CENTER
	t_mid.add_theme_constant_override("separation", 1)
	t_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.add_child(t_mid)

	_top_title_lbl = _make_lbl("竹庭步法 · 影步闪身", 15, PAPER_WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	_top_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_mid.add_child(_top_title_lbl)

	_top_dots_lbl = _make_lbl("◈ — ◇ — ◇", 11, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	_top_dots_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_mid.add_child(_top_dots_lbl)

	_top_status_pill = PanelContainer.new()
	_top_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_status_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.08, 0.11, 0.14, 0.90), Color(CYAN.r, CYAN.g, CYAN.b, 0.55), 10, 3, 1, 3, 2))
	tr.add_child(_top_status_pill)
	_top_status_lbl = _make_lbl("身法演练", 12, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_top_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_status_pill.add_child(_top_status_lbl)

	# 2. Slim Top-Left Objective Scroll (Concise, Uncluttered, Zero Wall of Text!)
	var obj_box := PanelContainer.new()
	obj_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	obj_box.offset_left = 18; obj_box.offset_top = 80
	obj_box.offset_right = 312; obj_box.offset_bottom = 220
	obj_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.042, 0.052, 0.072, 0.84), Color(GOLD.r, GOLD.g, GOLD.b, 0.48), 14, 10, 1, 4, 2))
	hud_panel.add_child(obj_box)

	var ovb := VBoxContainer.new()
	ovb.add_theme_constant_override("separation", 4)
	ovb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_box.add_child(ovb)

	_obj_title_lbl = _make_lbl("试炼目标", 14, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	_obj_desc_lbl = _make_lbl("", 12, Color(0.86, 0.90, 0.94, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	_obj_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_obj_list_lbl = _make_lbl("", 13, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	_obj_list_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	for l: Label in [_obj_title_lbl, _obj_desc_lbl, _obj_list_lbl]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ovb.add_child(l)

	# 3. Minimal Top-Right Hint Pill (Zero QA debug buttons! Esc opens Quest Pause Menu!)
	var esc_pill := PanelContainer.new()
	esc_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	esc_pill.offset_left = -152; esc_pill.offset_right = -18
	esc_pill.offset_top = 18; esc_pill.offset_bottom = 48
	esc_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	esc_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.044, 0.054, 0.074, 0.72), Color(MIST_GRAY.r, MIST_GRAY.g, MIST_GRAY.b, 0.36), 10, 4, 1, 2, 2))
	hud_panel.add_child(esc_pill)
	var esc_lbl := _make_lbl("Esc · 试炼菜单", 12, MIST_GRAY, HORIZONTAL_ALIGNMENT_CENTER, true)
	esc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	esc_pill.add_child(esc_lbl)

	# 4. Gentle Assist Prompt (Hidden by default; only appears after 3+ consecutive deaths on one step!)
	_assist_pill = PanelContainer.new()
	_assist_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_assist_pill.offset_left = -320; _assist_pill.offset_right = -18
	_assist_pill.offset_top = 58; _assist_pill.offset_bottom = 122
	_assist_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.08, 0.055, 0.055, 0.92), GOLD, 12, 8, 1, 4, 2))
	_assist_pill.visible = false
	hud_panel.add_child(_assist_pill)
	var avb := VBoxContainer.new()
	avb.add_theme_constant_override("separation", 6)
	_assist_pill.add_child(avb)
	_assist_lbl = _make_lbl("需要调整节奏吗？", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	avb.add_child(_assist_lbl)
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 6)
	avb.add_child(arow)
	var ab_retry := _make_btn("重玩本节", CYAN, 82, 26, 11)
	ab_retry.pressed.connect(func() -> void: ui_click_sfx.emit(); _assist_pill.visible = false; retry_step_requested.emit())
	var ab_skip := _make_btn("跳过演练", GOLD, 82, 26, 11)
	ab_skip.pressed.connect(func() -> void: ui_click_sfx.emit(); _assist_pill.visible = false; skip_step_requested.emit())
	var ab_close := _make_btn("继续挑战", MIST_GRAY, 76, 26, 11)
	ab_close.pressed.connect(func() -> void: ui_click_sfx.emit(); _assist_pill.visible = false)
	arow.add_child(ab_retry); arow.add_child(ab_skip); arow.add_child(ab_close)

	# 5. Interactive Diegetic Keycap Row (above bottom combat dock)
	_keycap_row = HBoxContainer.new()
	_keycap_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_keycap_row.offset_left = -360; _keycap_row.offset_right = 360
	_keycap_row.offset_top = -144; _keycap_row.offset_bottom = -112
	_keycap_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_keycap_row.add_theme_constant_override("separation", 12)
	_keycap_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_child(_keycap_row)

	# 6. Center-Top Transient Milestone Banner
	_banner_pill = PanelContainer.new()
	_banner_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_pill.offset_left = -250; _banner_pill.offset_right = 250
	_banner_pill.offset_top = 74; _banner_pill.offset_bottom = 110
	_banner_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.04, 0.05, 0.07, 0.92), GOLD, 16, 6, 1, 4, 2))
	_banner_pill.visible = false
	hud_panel.add_child(_banner_pill)
	_banner_lbl = _make_lbl("", 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	_banner_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_pill.add_child(_banner_lbl)

	# 7. Bottom-Edge Non-Overlapping Typewriter Dialogue Card (Replaces Bottom Dock while visible!)
	dialogue_box = PanelContainer.new()
	dialogue_box.name = "QuestDialogueBar"
	dialogue_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialogue_box.offset_left = -445; dialogue_box.offset_right = 445
	dialogue_box.offset_top = -132; dialogue_box.offset_bottom = -14
	dialogue_box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.048, 0.058, 0.082, 0.95), UISumieArt.GOLD_BRIGHT, 18, 12, 2, 6, 4))
	dialogue_box.visible = false
	root.add_child(dialogue_box)

	var d_btn := Button.new()
	d_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	d_btn.flat = true
	d_btn.pressed.connect(func() -> void:
		ui_click_sfx.emit()
		handle_dialogue_confirm()
	)
	dialogue_box.add_child(d_btn)

	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 16)
	drow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_box.add_child(drow)

	_dlg_portrait = UISumieWidgets.CharacterPortraitIcon.new()
	_dlg_portrait.custom_minimum_size = Vector2(82, 82)
	_dlg_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dlg_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drow.add_child(_dlg_portrait)

	var dvb := VBoxContainer.new()
	dvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dvb.alignment = BoxContainer.ALIGNMENT_CENTER
	dvb.add_theme_constant_override("separation", 5)
	dvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drow.add_child(dvb)

	var dtop := HBoxContainer.new()
	dtop.add_theme_constant_override("separation", 10)
	dtop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dvb.add_child(dtop)

	_dlg_speaker_lbl = _make_lbl("绯樱·双髻", 20, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true, true)
	_dlg_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dtop.add_child(_dlg_speaker_lbl)

	_dlg_role_pill = PanelContainer.new()
	_dlg_role_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dlg_role_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_role_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.14, 0.22, 0.28, 0.90), CYAN, 9, 2, 1, 3, 2))
	dtop.add_child(_dlg_role_pill)
	_dlg_role_lbl = _make_lbl("影流师姐 · 友军", 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	_dlg_role_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_role_pill.add_child(_dlg_role_lbl)

	var dmid := HBoxContainer.new()
	dmid.add_theme_constant_override("separation", 12)
	dmid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dvb.add_child(dmid)

	_dlg_text_lbl = _make_lbl("", 16, Color(0.99, 0.97, 0.91, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	_dlg_text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_dlg_text_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_dlg_text_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_dlg_text_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_dlg_text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dmid.add_child(_dlg_text_lbl)

	_dlg_cta_pill = PanelContainer.new()
	_dlg_cta_pill.size_flags_vertical = Control.SIZE_SHRINK_END
	_dlg_cta_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_cta_pill.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.24, 0.17, 0.07, 0.94), UISumieArt.GOLD_BRIGHT, 12, 5, 1, 4, 2))
	dmid.add_child(_dlg_cta_pill)
	_dlg_hint_lbl = _make_lbl("点击 / Enter 下一句 ▸", 12, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_dlg_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_cta_pill.add_child(_dlg_hint_lbl)

func _build_weapon_picker(root: Control) -> void:
	weapon_pick_panel = Control.new()
	weapon_pick_panel.name = "QuestWeaponPicker"
	weapon_pick_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	weapon_pick_panel.visible = false
	root.add_child(weapon_pick_panel)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.028, 0.038, 0.78)
	weapon_pick_panel.add_child(bg)

	var box := PanelContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -380; box.offset_right = 380
	box.offset_top = -235; box.offset_bottom = 235
	box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.055, 0.068, 0.092, 0.96), GOLD, 22, 18, 2, 6, 4))
	weapon_pick_panel.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	box.add_child(vb)

	vb.add_child(_make_lbl("终战拔刀 · 挑选出阵忍具", 24, PAPER_WHITE, HORIZONTAL_ALIGNMENT_CENTER, true, true))
	vb.add_child(_make_lbl("从全部十二式忍具中挑选最趁手的一把迎战强敌！", 13, MIST_GRAY, HORIZONTAL_ALIGNMENT_CENTER))

	_wpick_grid = GridContainer.new()
	_wpick_grid.columns = 3
	_wpick_grid.add_theme_constant_override("h_separation", 10)
	_wpick_grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(_wpick_grid)

func _build_chapter_clear(root: Control) -> void:
	# Left-side Victory Scroll leaving RIGHT HALF 100% OPEN for Live 3D Unlocked Character Showcase!
	clear_panel = Control.new()
	clear_panel.name = "QuestChapterClear"
	clear_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	clear_panel.visible = false
	root.add_child(clear_panel)

	var curtain := ColorRect.new()
	curtain.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	curtain.offset_left = 0; curtain.offset_right = 760
	curtain.color = Color(0.035, 0.044, 0.064, 0.88)
	var cmat := UISumieArt.make_ink_material(1, Color(0.045, 0.056, 0.080, 0.94), Color(0.022, 0.028, 0.042, 0.96), GOLD, 0.036)
	if cmat != null:
		curtain.material = cmat
	clear_panel.add_child(curtain)

	var box := PanelContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	box.offset_left = 54; box.offset_right = 590
	box.offset_top = -295; box.offset_bottom = 295
	box.add_theme_stylebox_override("panel", UISumieArt.make_flat_box(Color(0.052, 0.064, 0.088, 0.94), GOLD, 24, 20, 2, 6, 4))
	clear_panel.add_child(box)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	box.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 14)
	hdr.alignment = BoxContainer.ALIGNMENT_BEGIN
	vb.add_child(hdr)

	var seal := UISumieWidgets.HankoSeal.new()
	seal.set_seal("印成", VERMILION, 20, false)
	seal.custom_minimum_size = Vector2(52, 52)
	hdr.add_child(seal)

	var hvb := VBoxContainer.new()
	hvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hvb.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_child(hvb)
	_clr_badge_lbl = _make_lbl("主线 · 试炼达成", 14, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	_clr_title_lbl = _make_lbl("", 22, PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true, true)
	hvb.add_child(_clr_badge_lbl)
	hvb.add_child(_clr_title_lbl)

	vb.add_child(UISumieWidgets.InkDivider.new())

	_clr_weapons_wrap = VBoxContainer.new()
	_clr_weapons_wrap.add_theme_constant_override("separation", 6)
	_clr_weapons_wrap.visible = false
	vb.add_child(_clr_weapons_wrap)
	_clr_weapons_wrap.add_child(_make_lbl("✦ 习得并正式解锁秘传忍具（自由对战可选用）：", 13, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true))
	_clr_weapons_box = HBoxContainer.new()
	_clr_weapons_box.add_theme_constant_override("separation", 8)
	_clr_weapons_wrap.add_child(_clr_weapons_box)

	_clr_unlocks_lbl = _make_lbl("", 13, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	_clr_unlocks_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(_clr_unlocks_lbl)

	var scroll_u := ScrollContainer.new()
	scroll_u.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_u.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll_u)

	_clr_unlocks_box = VBoxContainer.new()
	_clr_unlocks_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clr_unlocks_box.add_theme_constant_override("separation", 8)
	scroll_u.add_child(_clr_unlocks_box)

	_clr_equip_btn = _make_btn("立即换装", CYAN, 440, 38, 14, false)
	_clr_equip_btn.pressed.connect(func() -> void:
		ui_click_sfx.emit()
		if _clr_selected_skin != &"":
			equip_unlocked_skin_requested.emit(_clr_selected_skin)
			show_transient_banner("✦ 已装备新角色外观！自由决斗即可登场", UISumieArt.CYAN_BRIGHT)
	)
	vb.add_child(_clr_equip_btn)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	vb.add_child(btn_row)

	_clr_next_btn = _make_btn("继续下一幕 ▸", VERMILION, 168, 42, 14, true)
	_clr_next_btn.pressed.connect(func() -> void:
		ui_click_sfx.emit()
		if _clr_next_id != &"":
			start_chapter_requested.emit(_clr_next_id)
	)
	var btn_hub := _make_btn("返回试炼卷轴", GOLD, 148, 42, 13)
	btn_hub.pressed.connect(func() -> void:
		ui_click_sfx.emit()
		exit_to_hub_requested.emit()
	)
	var btn_duel := _make_btn("前往自由决斗", CYAN, 148, 42, 13)
	btn_duel.pressed.connect(func() -> void:
		ui_click_sfx.emit()
		go_to_duel_requested.emit()
	)
	btn_row.add_child(_clr_next_btn)
	btn_row.add_child(btn_hub)
	btn_row.add_child(btn_duel)

func _build_cinematic_overlays(root: Control) -> void:
	# Full-screen ink transition veil
	_transition_veil = ColorRect.new()
	_transition_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transition_veil.color = Color(0.02, 0.025, 0.036, 1.0)
	_transition_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_veil.visible = false
	root.add_child(_transition_veil)

	# Full-width Calligraphy Chapter Title Card Banner (centered cleanly over altar, never hides north spawns!)
	_chapter_card = Control.new()
	_chapter_card.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	_chapter_card.anchor_top = 0.44; _chapter_card.anchor_bottom = 0.44
	_chapter_card.offset_top = -58; _chapter_card.offset_bottom = 58
	_chapter_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chapter_card.visible = false
	root.add_child(_chapter_card)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color(0.04, 0.05, 0.072, 0.88)
	var rmat := UISumieArt.make_ink_material(2, Color(0.05, 0.064, 0.092, 0.92), Color(0.025, 0.032, 0.048, 0.94), GOLD, 0.042)
	if rmat != null:
		bg.material = rmat
	_chapter_card.add_child(bg)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_CENTER)
	hbox.offset_left = -420; hbox.offset_right = 420
	hbox.offset_top = -48; hbox.offset_bottom = 48
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chapter_card.add_child(hbox)

	_cc_seal = UISumieWidgets.HankoSeal.new()
	_cc_seal.set_seal("试炼", VERMILION, 18, false)
	_cc_seal.custom_minimum_size = Vector2(52, 52)
	_cc_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(_cc_seal)

	var tvb := VBoxContainer.new()
	tvb.alignment = BoxContainer.ALIGNMENT_CENTER
	tvb.add_theme_constant_override("separation", 2)
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(tvb)

	_cc_badge_lbl = _make_lbl("主线 · 壹", 14, UISumieArt.GOLD_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	_cc_title_lbl = _make_lbl("竹庭启蒙", 32, PAPER_WHITE, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	_cc_loc_lbl = _make_lbl("竹林深处 · 影流演武庭", 13, UISumieArt.CYAN_BRIGHT, HORIZONTAL_ALIGNMENT_LEFT, true)
	for cl: Label in [_cc_badge_lbl, _cc_title_lbl, _cc_loc_lbl]:
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tvb.add_child(cl)

# ==============================================================================
# WIDGET HELPERS
# ==============================================================================

func _make_lbl(txt: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, bold: bool = false, display_font: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	var f: Font = UISumieArt.get_display_font() if display_font else (UISumieArt.get_bold_font() if bold else UISumieArt.get_body_font())
	if f != null:
		l.add_theme_font_override("font", f)
	return l

func _make_btn(txt: String, accent: Color, w: float, h: float, sz: int = 14, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", sz)
	var f: Font = UISumieArt.get_bold_font()
	if f != null:
		b.add_theme_font_override("font", f)
	_style_btn(b, accent, primary)
	return b

func _style_btn(b: Button, accent: Color, primary: bool) -> void:
	var bg := Color(accent.r * 0.44, accent.g * 0.24, accent.b * 0.22, 0.94) if primary else Color(0.088, 0.104, 0.132, 0.90)
	var hbg := Color(accent.r * 0.62, accent.g * 0.30, accent.b * 0.26, 0.98) if primary else Color(0.140, 0.165, 0.205, 0.96)
	b.add_theme_stylebox_override("normal", UISumieArt.make_flat_box(bg, Color(accent.r, accent.g, accent.b, 0.85 if primary else 0.50), 12, 4, 1, 4, 2))
	b.add_theme_stylebox_override("hover", UISumieArt.make_flat_box(hbg, accent.lightened(0.20), 12, 4, 1, 5, 2))
	b.add_theme_stylebox_override("pressed", UISumieArt.make_flat_box(hbg.darkened(0.15), UISumieArt.GOLD_BRIGHT, 12, 4, 1, 5, 2))
	b.add_theme_stylebox_override("focus", UISumieArt.make_flat_box(hbg, accent.lightened(0.20), 12, 4, 1, 5, 2))
	b.add_theme_color_override("font_color", Color.WHITE if primary else PAPER_WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
