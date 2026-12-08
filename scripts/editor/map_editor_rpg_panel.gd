class_name MapEditorRpgPanel
extends VBoxContainer

## Visual RPG authoring tab for MapEditorUI:
## Lets map creators visually author & edit:
## 1. Quests (rpg_quests): multi-objective authoring (kill/collect/talk/interact/reach_zone/trigger_target),
##    consume_on_turn_in, turn_in_npc dropdown, rewards (weapons/gear/substitutes/items+count/banner)
## 2. Dialogues (rpg_dialogues): multi-line speaker + skin_id selector, text, up to 2 choices with actions
##    (accept_quest / turn_in_quest / grant_item / consume_item / grant_weapon / next / close)
## 3. Items (rpg_items): custom map items extending RpgItemCatalog (name/category/desc/use_effect/max_stack)

const GOLD := Color(0.95, 0.82, 0.48, 1.0)
const PAPER := Color(0.90, 0.88, 0.82, 1.0)
const MUTED := Color(0.66, 0.64, 0.58, 1.0)
const CRIMSON := Color(0.92, 0.36, 0.30, 1.0)

var editor: MapEditorScene = null
var _active_page: StringName = &"quests"
var _btn_tab_quests: Button
var _btn_tab_dlgs: Button
var _btn_tab_items: Button

# --- Quests page ---
var _page_quests: VBoxContainer
var _q_list: ItemList
var _q_sel_idx: int = -1
var _q_objs_buf: Array[Dictionary] = []
var _q_obj_idx: int = 0
var _q_obj_lbl: Label
var _q_id_edit: LineEdit
var _q_title_edit: LineEdit
var _q_desc_edit: LineEdit
var _q_turnin_opt: OptionButton
var _q_turnin_ids: Array[StringName] = []
var _q_prereq_opt: OptionButton
var _q_prereq_ids: Array[StringName] = []
var _q_obj_type_opt: OptionButton
var _q_obj_target_edit: LineEdit
var _q_obj_count_spin: SpinBox
var _q_obj_label_edit: LineEdit
var _q_obj_consume_chk: CheckBox
var _q_rew_wep_opt: OptionButton
var _q_rew_wep_ids: Array[StringName] = []
var _q_rew_gear_chks: Dictionary = {} # gear_id -> CheckBox
var _q_rew_item_opt: OptionButton
var _q_rew_item_ids: Array[StringName] = []
var _q_rew_item_cnt_spin: SpinBox
var _q_rew_sub_spin: SpinBox
var _q_rew_banner_edit: LineEdit

# --- Dialogues page ---
var _page_dlgs: VBoxContainer
var _d_list: ItemList
var _d_sel_idx: int = -1
var _d_line_idx: int = 0
var _d_lines_buf: Array[Dictionary] = []
var _d_line_lbl: Label
var _d_id_edit: LineEdit
var _d_speaker_edit: LineEdit
var _d_skin_opt: OptionButton
var _d_skin_ids: Array[StringName] = []
var _d_text_edit: TextEdit
var _d_c1_label_edit: LineEdit
var _d_c1_act_opt: OptionButton
var _d_c1_arg_edit: LineEdit
var _d_c2_label_edit: LineEdit
var _d_c2_act_opt: OptionButton
var _d_c2_arg_edit: LineEdit
var _preview_hour_lbl: Label
var _preview_hour_slider: HSlider

# --- Items page ---
var _page_items: VBoxContainer
var _i_list: ItemList
var _i_sel_idx: int = -1
var _i_id_edit: LineEdit
var _i_name_edit: LineEdit
var _i_cat_opt: OptionButton
var _i_eff_opt: OptionButton
var _i_arg_edit: LineEdit
var _i_stack_spin: SpinBox
var _i_glyph_edit: LineEdit
var _i_desc_edit: LineEdit

const OBJ_TYPES: Array[StringName] = [&"kill", &"collect", &"interact", &"talk", &"reach_zone", &"trigger_target"]
const OBJ_LABELS: Array[String] = ["击杀敌人 (kill)", "采集/持有物品 (collect)", "调查任务物件 (interact)", "与NPC对话 (talk)", "抵达区域 (reach_zone)", "击响机关靶 (trigger_target)"]

const DLG_ACTIONS: Array[StringName] = [&"accept_quest", &"turn_in_quest", &"grant_item", &"consume_item", &"grant_weapon", &"grant_gear", &"open_obstacle", &"goto_dialogue", &"goto_line", &"next", &"close"]
const DLG_ACT_LABELS: Array[String] = ["接取任务", "交付任务", "给予物品", "消耗物品", "传授飞镖", "授予忍装", "开启闸门", "跳转对话", "跳至句号", "继续下句", "关闭对话"]

const ITEM_CATS: Array[StringName] = [RpgItemCatalog.CAT_MATERIAL, RpgItemCatalog.CAT_CONSUMABLE, RpgItemCatalog.CAT_QUEST, RpgItemCatalog.CAT_SCROLL]
const ITEM_CAT_LABELS: Array[String] = ["采集材料", "消耗品", "任务物品", "秘卷"]

const ITEM_EFFS: Array[StringName] = [
	RpgItemCatalog.EFFECT_NONE, RpgItemCatalog.EFFECT_ADD_SUBSTITUTE,
	RpgItemCatalog.EFFECT_REFILL_AMMO, RpgItemCatalog.EFFECT_SPEED_BOOST,
	RpgItemCatalog.EFFECT_UNLOCK_WEAPON, RpgItemCatalog.EFFECT_UNLOCK_GEAR,
]
const ITEM_EFF_LABELS: Array[String] = ["无使用效果", "装备替身木偶", "补满飞镖弹药", "8秒疾风加速", "研读习得飞镖", "解锁忍装"]

func setup(p_editor: MapEditorScene) -> void:
	editor = p_editor
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	_build_ui()

func _build_ui() -> void:
	var hdr := _lbl("RPG 剧情 · 任务 / 对话 / 物品工坊", 12, GOLD)
	add_child(hdr)

	# 24h Schedule Preview Bar
	var prev_row := HBoxContainer.new()
	prev_row.add_theme_constant_override("separation", 4)
	_preview_hour_lbl = _lbl("时段预览: 全显", 11, PAPER)
	prev_row.add_child(_preview_hour_lbl)
	var b_all_h := _btn("全显", 44)
	b_all_h.pressed.connect(func() -> void:
		if editor != null:
			editor.set_editor_preview_hour(-1.0)
			_preview_hour_lbl.text = "时段预览: 全显"
	)
	prev_row.add_child(b_all_h)
	add_child(prev_row)
	_preview_hour_slider = HSlider.new()
	_preview_hour_slider.min_value = 0.0
	_preview_hour_slider.max_value = 24.0
	_preview_hour_slider.step = 0.5
	_preview_hour_slider.value = 8.0
	_preview_hour_slider.value_changed.connect(func(v: float) -> void:
		if editor != null:
			editor.set_editor_preview_hour(v)
			_preview_hour_lbl.text = "时段预览: %02d:%02d" % [int(floorf(v)) % 24, int(roundf((v - floorf(v)) * 60.0)) % 60]
	)
	add_child(_preview_hour_slider)

	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 4)
	_btn_tab_quests = _btn("任务", 74)
	_btn_tab_dlgs = _btn("对话", 74)
	_btn_tab_items = _btn("物品", 74)
	_btn_tab_quests.pressed.connect(func() -> void: _switch_page(&"quests"))
	_btn_tab_dlgs.pressed.connect(func() -> void: _switch_page(&"dialogues"))
	_btn_tab_items.pressed.connect(func() -> void: _switch_page(&"items"))
	seg.add_child(_btn_tab_quests)
	seg.add_child(_btn_tab_dlgs)
	seg.add_child(_btn_tab_items)
	add_child(seg)
	add_child(HSeparator.new())

	_build_quests_page()
	_build_dialogues_page()
	_build_items_page()
	_switch_page(&"quests")

func _switch_page(p: StringName) -> void:
	_active_page = p
	_page_quests.visible = (p == &"quests")
	_page_dlgs.visible = (p == &"dialogues")
	_page_items.visible = (p == &"items")
	_btn_tab_quests.add_theme_color_override("font_color", GOLD if p == &"quests" else PAPER)
	_btn_tab_dlgs.add_theme_color_override("font_color", GOLD if p == &"dialogues" else PAPER)
	_btn_tab_items.add_theme_color_override("font_color", GOLD if p == &"items" else PAPER)

func _build_quests_page() -> void:
	_page_quests = VBoxContainer.new()
	_page_quests.add_theme_constant_override("separation", 5)
	add_child(_page_quests)

	_q_list = ItemList.new()
	_q_list.custom_minimum_size = Vector2(0, 88)
	_q_list.item_selected.connect(_on_quest_selected)
	_page_quests.add_child(_q_list)

	_q_id_edit = _field_line(_page_quests, "任务ID", "q_custom_1")
	_q_title_edit = _field_line(_page_quests, "标题", "山野寻药")
	_q_desc_edit = _field_line(_page_quests, "说明", "前往村外采集草药或调查古碑")

	var ti_row := HBoxContainer.new()
	ti_row.add_child(_lbl("交付NPC", 11, PAPER))
	_q_turnin_opt = OptionButton.new()
	_q_turnin_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ti_row.add_child(_q_turnin_opt)
	_page_quests.add_child(ti_row)

	var pq_row := HBoxContainer.new()
	pq_row.add_child(_lbl("前置任务", 11, PAPER))
	_q_prereq_opt = OptionButton.new()
	_q_prereq_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pq_row.add_child(_q_prereq_opt)
	_page_quests.add_child(pq_row)

	# Multi-objective navigator
	var onav := HBoxContainer.new()
	onav.add_theme_constant_override("separation", 4)
	_q_obj_lbl = _lbl("目标 1/1", 11, GOLD)
	_q_obj_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	onav.add_child(_q_obj_lbl)
	var b_prev_o := _btn("◀", 26)
	b_prev_o.pressed.connect(func() -> void: _switch_quest_obj(_q_obj_idx - 1))
	var b_next_o := _btn("▶", 26)
	b_next_o.pressed.connect(func() -> void: _switch_quest_obj(_q_obj_idx + 1))
	var b_add_o := _btn("+标", 36)
	b_add_o.pressed.connect(_add_quest_obj)
	var b_del_o := _btn("-标", 36)
	b_del_o.pressed.connect(_del_quest_obj)
	onav.add_child(b_prev_o)
	onav.add_child(b_next_o)
	onav.add_child(b_add_o)
	onav.add_child(b_del_o)
	_page_quests.add_child(onav)

	_q_obj_type_opt = _field_opt(_page_quests, "类型", OBJ_LABELS)
	_q_obj_target_edit = _field_line(_page_quests, "目标ID", "herb_leaf / qobj_1 / bandit")
	var cnt_row := HBoxContainer.new()
	cnt_row.add_child(_lbl("数量", 11, PAPER))
	_q_obj_count_spin = SpinBox.new()
	_q_obj_count_spin.min_value = 1
	_q_obj_count_spin.max_value = 99
	_q_obj_count_spin.value = 1
	_q_obj_count_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cnt_row.add_child(_q_obj_count_spin)
	_page_quests.add_child(cnt_row)
	_q_obj_label_edit = _field_line(_page_quests, "目标文", "采集山间止血草")
	_q_obj_consume_chk = CheckBox.new()
	_q_obj_consume_chk.text = "交付时消耗背包对应采集物品"
	_q_obj_consume_chk.focus_mode = Control.FOCUS_NONE
	_page_quests.add_child(_q_obj_consume_chk)

	_page_quests.add_child(_lbl("完成奖励", 11, GOLD))
	var rw_row := HBoxContainer.new()
	rw_row.add_child(_lbl("奖飞镖", 11, PAPER))
	_q_rew_wep_opt = OptionButton.new()
	_q_rew_wep_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rw_row.add_child(_q_rew_wep_opt)
	_page_quests.add_child(rw_row)
	_populate_weapon_opt(_q_rew_wep_opt, _q_rew_wep_ids, "(无飞镖奖励)")

	var gear_row := HBoxContainer.new()
	gear_row.add_theme_constant_override("separation", 4)
	gear_row.add_child(_lbl("奖忍装", 11, PAPER))
	_q_rew_gear_chks.clear()
	for gid: StringName in LoadoutGear.ALL_GEAR_IDS:
		var gm: Dictionary = LoadoutGear.get_gear_meta(gid)
		var gchk := CheckBox.new()
		gchk.text = String(gm.get("short", String(gid)))
		gchk.tooltip_text = String(gm.get("name", String(gid)))
		gchk.focus_mode = Control.FOCUS_NONE
		gear_row.add_child(gchk)
		_q_rew_gear_chks[gid] = gchk
	_page_quests.add_child(gear_row)

	var ri_row := HBoxContainer.new()
	ri_row.add_child(_lbl("奖物品", 11, PAPER))
	_q_rew_item_opt = OptionButton.new()
	_q_rew_item_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ri_row.add_child(_q_rew_item_opt)
	_q_rew_item_cnt_spin = SpinBox.new()
	_q_rew_item_cnt_spin.min_value = 1
	_q_rew_item_cnt_spin.max_value = 99
	_q_rew_item_cnt_spin.value = 1
	_q_rew_item_cnt_spin.prefix = "×"
	_q_rew_item_cnt_spin.custom_minimum_size = Vector2(62, 0)
	ri_row.add_child(_q_rew_item_cnt_spin)
	_page_quests.add_child(ri_row)

	var sub_row := HBoxContainer.new()
	sub_row.add_child(_lbl("替身+", 11, PAPER))
	_q_rew_sub_spin = SpinBox.new()
	_q_rew_sub_spin.min_value = 0
	_q_rew_sub_spin.max_value = 9
	_q_rew_sub_spin.value = 0
	_q_rew_sub_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_row.add_child(_q_rew_sub_spin)
	_page_quests.add_child(sub_row)
	_q_rew_banner_edit = _field_line(_page_quests, "完成语", "委托完成！")

	var brow := HBoxContainer.new()
	var b_new := _btn("新增", 66)
	b_new.pressed.connect(func() -> void: _save_quest(-1))
	var b_save := _btn("保存修改", 78)
	b_save.pressed.connect(func() -> void: _save_quest(_q_sel_idx))
	var b_del := _btn("删除", 56)
	b_del.add_theme_color_override("font_color", CRIMSON)
	b_del.pressed.connect(func() -> void:
		if editor != null and _q_sel_idx >= 0:
			editor.remove_rpg_quest(_q_sel_idx)
			_q_sel_idx = -1
	)
	brow.add_child(b_new)
	brow.add_child(b_save)
	brow.add_child(b_del)
	_page_quests.add_child(brow)

	_q_objs_buf = [_make_default_quest_obj(1)]
	_q_obj_idx = 0
	_load_quest_obj_to_ui()

func _build_dialogues_page() -> void:
	_page_dlgs = VBoxContainer.new()
	_page_dlgs.add_theme_constant_override("separation", 5)
	_page_dlgs.visible = false
	add_child(_page_dlgs)

	_d_list = ItemList.new()
	_d_list.custom_minimum_size = Vector2(0, 88)
	_d_list.item_selected.connect(_on_dialogue_selected)
	_page_dlgs.add_child(_d_list)

	_d_id_edit = _field_line(_page_dlgs, "对话ID", "dlg_custom_1")
	var lnav := HBoxContainer.new()
	lnav.add_theme_constant_override("separation", 4)
	_d_line_lbl = _lbl("第 1/1 句", 11, GOLD)
	_d_line_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lnav.add_child(_d_line_lbl)
	var b_prev_l := _btn("◀", 28)
	b_prev_l.pressed.connect(func() -> void: _switch_dlg_line(_d_line_idx - 1))
	var b_next_l := _btn("▶", 28)
	b_next_l.pressed.connect(func() -> void: _switch_dlg_line(_d_line_idx + 1))
	var b_add_l := _btn("+句", 36)
	b_add_l.pressed.connect(_add_dlg_line)
	var b_del_l := _btn("-句", 36)
	b_del_l.pressed.connect(_del_dlg_line)
	lnav.add_child(b_prev_l)
	lnav.add_child(b_next_l)
	lnav.add_child(b_add_l)
	lnav.add_child(b_del_l)
	_page_dlgs.add_child(lnav)
	_d_speaker_edit = _field_line(_page_dlgs, "说话人", "村长")

	var sk_row := HBoxContainer.new()
	sk_row.add_child(_lbl("头像外观", 11, PAPER))
	_d_skin_opt = OptionButton.new()
	_d_skin_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sk_row.add_child(_d_skin_opt)
	_page_dlgs.add_child(sk_row)
	_populate_skin_opt(_d_skin_opt, _d_skin_ids)

	_d_text_edit = TextEdit.new()
	_d_text_edit.custom_minimum_size = Vector2(0, 62)
	_d_text_edit.placeholder_text = "输入 NPC 对白正文..."
	_page_dlgs.add_child(_d_text_edit)

	_page_dlgs.add_child(_lbl("选项 1", 11, GOLD))
	_d_c1_label_edit = _field_line(_page_dlgs, "文案", "接取委托")
	_d_c1_act_opt = _field_opt(_page_dlgs, "动作", DLG_ACT_LABELS)
	_d_c1_arg_edit = _field_line(_page_dlgs, "参数", "任务ID / 物品ID / 飞镖ID")

	_page_dlgs.add_child(_lbl("选项 2 (留空不显示)", 11, MUTED))
	_d_c2_label_edit = _field_line(_page_dlgs, "文案", "先四处看看")
	_d_c2_act_opt = _field_opt(_page_dlgs, "动作", DLG_ACT_LABELS)
	_d_c2_act_opt.select(DLG_ACTIONS.find(&"close"))
	_d_c2_arg_edit = _field_line(_page_dlgs, "参数", "")

	var brow := HBoxContainer.new()
	var b_new := _btn("新增", 66)
	b_new.pressed.connect(func() -> void: _save_dialogue(-1))
	var b_save := _btn("保存修改", 78)
	b_save.pressed.connect(func() -> void: _save_dialogue(_d_sel_idx))
	var b_del := _btn("删除", 56)
	b_del.add_theme_color_override("font_color", CRIMSON)
	b_del.pressed.connect(func() -> void:
		if editor != null and _d_sel_idx >= 0:
			editor.remove_rpg_dialogue(_d_sel_idx)
			_d_sel_idx = -1
	)
	brow.add_child(b_new)
	brow.add_child(b_save)
	brow.add_child(b_del)
	_page_dlgs.add_child(brow)

func _build_items_page() -> void:
	_page_items = VBoxContainer.new()
	_page_items.add_theme_constant_override("separation", 5)
	_page_items.visible = false
	add_child(_page_items)

	_page_items.add_child(_lbl("内置物品：herb_leaf / iron_ore / substitute_doll / ammo_pouch / gale_pill / shrine_key / ancient_letter", 10, MUTED))

	_i_list = ItemList.new()
	_i_list.custom_minimum_size = Vector2(0, 88)
	_i_list.item_selected.connect(_on_item_selected)
	_page_items.add_child(_i_list)

	_i_id_edit = _field_line(_page_items, "物品ID", "custom_key")
	_i_name_edit = _field_line(_page_items, "名称", "密室古钥")
	_i_cat_opt = _field_opt(_page_items, "分类", ITEM_CAT_LABELS)
	_i_eff_opt = _field_opt(_page_items, "使用效", ITEM_EFF_LABELS)
	_i_arg_edit = _field_line(_page_items, "效果参", "武器/忍装ID (可空)")
	var st_row := HBoxContainer.new()
	st_row.add_child(_lbl("堆叠", 11, PAPER))
	_i_stack_spin = SpinBox.new()
	_i_stack_spin.min_value = 1
	_i_stack_spin.max_value = 99
	_i_stack_spin.value = 99
	_i_stack_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_row.add_child(_i_stack_spin)
	_page_items.add_child(st_row)
	_i_glyph_edit = _field_line(_page_items, "篆字", "物")
	_i_desc_edit = _field_line(_page_items, "描述", "旅途中拾得的特殊物品。")

	var brow := HBoxContainer.new()
	var b_new := _btn("新增", 66)
	b_new.pressed.connect(func() -> void: _save_item(-1))
	var b_save := _btn("保存修改", 78)
	b_save.pressed.connect(func() -> void: _save_item(_i_sel_idx))
	var b_del := _btn("删除", 56)
	b_del.add_theme_color_override("font_color", CRIMSON)
	b_del.pressed.connect(func() -> void:
		if editor != null and _i_sel_idx >= 0:
			editor.remove_rpg_item(_i_sel_idx)
			_i_sel_idx = -1
	)
	brow.add_child(b_new)
	brow.add_child(b_save)
	brow.add_child(b_del)
	_page_items.add_child(brow)

func _populate_weapon_opt(opt: OptionButton, out_ids: Array[StringName], empty_label: String) -> void:
	opt.clear()
	out_ids.clear()
	opt.add_item(empty_label, 0)
	out_ids.append(&"")
	for wid: StringName in WeaponDefinition.ALL_RANGED_IDS:
		var wd := WeaponDefinition.create_default(wid)
		out_ids.append(wid)
		opt.add_item("%s (%s)" % [wd.display_name, String(wid)])

func _populate_skin_opt(opt: OptionButton, out_ids: Array[StringName]) -> void:
	opt.clear()
	out_ids.clear()
	for sid: StringName in NinjaSkinDefinition.ALL_SKIN_IDS:
		var sd := NinjaSkinDefinition.load_skin(sid)
		out_ids.append(sid)
		opt.add_item("%s (%s)" % [sd.display_name, String(sid)])

func _refresh_dynamic_dropdowns(cur_turnin: StringName = &"", cur_rew_item: StringName = &"", cur_prereq: StringName = &"") -> void:
	if editor == null or editor.map_def == null:
		return
	var m: MapDefinition = editor.map_def
	# Prereq quest dropdown
	if _q_prereq_opt != null:
		_q_prereq_opt.clear()
		_q_prereq_ids.clear()
		_q_prereq_opt.add_item("(无前置任务 · 随时可接)")
		_q_prereq_ids.append(&"")
		var sel_pq: int = 0
		for qd: Dictionary in m.rpg_quests:
			var qid_p: StringName = StringName(String(qd.get("id", "")))
			if qid_p == &"":
				continue
			_q_prereq_ids.append(qid_p)
			_q_prereq_opt.add_item("%s · %s" % [String(qid_p), String(qd.get("title", ""))])
			if qid_p == cur_prereq:
				sel_pq = _q_prereq_ids.size() - 1
		if cur_prereq != &"" and sel_pq == 0:
			_q_prereq_ids.append(cur_prereq)
			_q_prereq_opt.add_item("%s (未定义)" % String(cur_prereq))
			sel_pq = _q_prereq_ids.size() - 1
		_q_prereq_opt.select(sel_pq)
	# Turn-in NPC dropdown
	_q_turnin_opt.clear()
	_q_turnin_ids.clear()
	_q_turnin_opt.add_item("(留空 · 目标完成即自动结算)")
	_q_turnin_ids.append(&"")
	var sel_ti: int = 0
	for ent: Dictionary in m.rpg_entities:
		if StringName(String(ent.get("entity_type", ""))) != &"npc":
			continue
		var nid: StringName = StringName(String(ent.get("id", "")))
		if nid == &"":
			continue
		var nlbl: String = String(ent.get("display_name", String(nid)))
		_q_turnin_ids.append(nid)
		_q_turnin_opt.add_item("%s (%s)" % [nlbl, String(nid)])
		if nid == cur_turnin:
			sel_ti = _q_turnin_ids.size() - 1
	if cur_turnin != &"" and sel_ti == 0:
		_q_turnin_ids.append(cur_turnin)
		_q_turnin_opt.add_item("%s (未找到NPC)" % String(cur_turnin))
		sel_ti = _q_turnin_ids.size() - 1
	_q_turnin_opt.select(sel_ti)

	# Reward item dropdown (builtin + custom map items)
	_q_rew_item_opt.clear()
	_q_rew_item_ids.clear()
	_q_rew_item_opt.add_item("(无物品奖励)")
	_q_rew_item_ids.append(&"")
	var reg: Dictionary = RpgItemCatalog.build_registry(m.rpg_items)
	var sel_ri: int = 0
	for iid_v: Variant in reg.keys():
		var iid: StringName = StringName(String(iid_v))
		var idata: Dictionary = reg[iid] as Dictionary
		_q_rew_item_ids.append(iid)
		_q_rew_item_opt.add_item("[%s] %s (%s)" % [String(idata.get("glyph", "物")), String(idata.get("name", String(iid))), String(iid)])
		if iid == cur_rew_item:
			sel_ri = _q_rew_item_ids.size() - 1
	if cur_rew_item != &"" and sel_ri == 0:
		_q_rew_item_ids.append(cur_rew_item)
		_q_rew_item_opt.add_item("%s (未定义)" % String(cur_rew_item))
		sel_ri = _q_rew_item_ids.size() - 1
	_q_rew_item_opt.select(sel_ri)

func sync_from_map() -> void:
	if editor == null or editor.map_def == null:
		return
	var m: MapDefinition = editor.map_def
	var prev_ti: StringName = _q_turnin_ids[_q_turnin_opt.selected] if (_q_turnin_opt.selected >= 0 and _q_turnin_opt.selected < _q_turnin_ids.size()) else &""
	var prev_ri: StringName = _q_rew_item_ids[_q_rew_item_opt.selected] if (_q_rew_item_opt.selected >= 0 and _q_rew_item_opt.selected < _q_rew_item_ids.size()) else &""
	var prev_pq: StringName = _q_prereq_ids[_q_prereq_opt.selected] if (_q_prereq_opt != null and _q_prereq_opt.selected >= 0 and _q_prereq_opt.selected < _q_prereq_ids.size()) else &""
	_refresh_dynamic_dropdowns(prev_ti, prev_ri, prev_pq)

	_q_list.clear()
	for q: Dictionary in m.rpg_quests:
		var ocnt: int = (q.get("objectives", []) as Array).size()
		_q_list.add_item("%s · %s (%d标)" % [String(q.get("id", "")), String(q.get("title", "")), ocnt])
	_d_list.clear()
	for d: Dictionary in m.rpg_dialogues:
		var lcnt: int = (d.get("lines", []) as Array).size()
		_d_list.add_item("%s (%d句)" % [String(d.get("id", "")), lcnt])
	_i_list.clear()
	for it: Dictionary in m.rpg_items:
		_i_list.add_item("[%s] %s (%s)" % [String(it.get("glyph", "物")), String(it.get("name", "")), String(it.get("id", ""))])

func _make_default_quest_obj(num: int) -> Dictionary:
	return {
		"id": StringName("obj_%d" % num),
		"type": &"kill",
		"target": &"",
		"count": 1,
		"label": "完成目标",
		"consume_on_turn_in": false,
	}

func _capture_current_quest_obj() -> void:
	if _q_objs_buf.is_empty():
		_q_objs_buf.append(_make_default_quest_obj(1))
	_q_obj_idx = clampi(_q_obj_idx, 0, _q_objs_buf.size() - 1)
	var prev: Dictionary = _q_objs_buf[_q_obj_idx]
	var oid: StringName = StringName(String(prev.get("id", "obj_%d" % (_q_obj_idx + 1))))
	var otype: StringName = OBJ_TYPES[clampi(_q_obj_type_opt.selected, 0, OBJ_TYPES.size() - 1)]
	_q_objs_buf[_q_obj_idx] = {
		"id": oid,
		"type": otype,
		"target": StringName(_q_obj_target_edit.text.strip_edges()),
		"count": maxi(1, int(_q_obj_count_spin.value)),
		"label": _q_obj_label_edit.text.strip_edges() if not _q_obj_label_edit.text.strip_edges().is_empty() else "完成目标",
		"consume_on_turn_in": _q_obj_consume_chk.button_pressed,
	}

func _load_quest_obj_to_ui() -> void:
	if _q_objs_buf.is_empty():
		_q_objs_buf.append(_make_default_quest_obj(1))
	_q_obj_idx = clampi(_q_obj_idx, 0, _q_objs_buf.size() - 1)
	if _q_obj_lbl != null:
		_q_obj_lbl.text = "目标 %d/%d" % [_q_obj_idx + 1, _q_objs_buf.size()]
	var o: Dictionary = _q_objs_buf[_q_obj_idx]
	var oi: int = OBJ_TYPES.find(StringName(String(o.get("type", "kill"))))
	_q_obj_type_opt.select(maxi(0, oi))
	_q_obj_target_edit.text = String(o.get("target", ""))
	_q_obj_count_spin.set_value_no_signal(maxi(1, int(o.get("count", 1))))
	_q_obj_label_edit.text = String(o.get("label", ""))
	_q_obj_consume_chk.set_pressed_no_signal(bool(o.get("consume_on_turn_in", false)))

func _switch_quest_obj(new_idx: int) -> void:
	_capture_current_quest_obj()
	_q_obj_idx = clampi(new_idx, 0, maxi(0, _q_objs_buf.size() - 1))
	_load_quest_obj_to_ui()

func _add_quest_obj() -> void:
	_capture_current_quest_obj()
	_q_objs_buf.append(_make_default_quest_obj(_q_objs_buf.size() + 1))
	_q_obj_idx = _q_objs_buf.size() - 1
	_load_quest_obj_to_ui()

func _del_quest_obj() -> void:
	if _q_objs_buf.size() <= 1:
		return
	_q_objs_buf.remove_at(clampi(_q_obj_idx, 0, _q_objs_buf.size() - 1))
	_q_obj_idx = clampi(_q_obj_idx, 0, _q_objs_buf.size() - 1)
	_load_quest_obj_to_ui()

func _on_quest_selected(idx: int) -> void:
	if editor == null or editor.map_def == null or idx < 0 or idx >= editor.map_def.rpg_quests.size():
		return
	_q_sel_idx = idx
	var q: Dictionary = editor.map_def.rpg_quests[idx]
	_q_id_edit.text = String(q.get("id", ""))
	_q_title_edit.text = String(q.get("title", ""))
	_q_desc_edit.text = String(q.get("desc", ""))
	var turnin_npc: StringName = StringName(String(q.get("turn_in_npc", "")))

	_q_objs_buf.clear()
	for ov: Variant in q.get("objectives", []):
		if ov is Dictionary:
			_q_objs_buf.append((ov as Dictionary).duplicate(true))
	if _q_objs_buf.is_empty():
		_q_objs_buf.append(_make_default_quest_obj(1))
	_q_obj_idx = 0
	_load_quest_obj_to_ui()

	var rew: Dictionary = q.get("rewards", {})
	var rw_arr: Array = rew.get("weapons", [])
	var first_wep: StringName = StringName(String(rw_arr[0])) if not rw_arr.is_empty() else &""
	var wi: int = _q_rew_wep_ids.find(first_wep)
	_q_rew_wep_opt.select(maxi(0, wi))

	var rg_arr: Array = rew.get("gear", [])
	var rg_set: Dictionary = {}
	for gv: Variant in rg_arr:
		rg_set[StringName(String(gv))] = true
	for gid: StringName in _q_rew_gear_chks.keys():
		(_q_rew_gear_chks[gid] as CheckBox).set_pressed_no_signal(rg_set.has(gid))

	var ri_dict: Variant = rew.get("items", {})
	var first_item: StringName = &""
	var first_cnt: int = 1
	if ri_dict is Dictionary and not (ri_dict as Dictionary).is_empty():
		var rk: Variant = (ri_dict as Dictionary).keys()[0]
		first_item = StringName(String(rk))
		first_cnt = maxi(1, int((ri_dict as Dictionary)[rk]))
	var prereq_q: StringName = StringName(String(q.get("prereq_quest_id", "")))
	_refresh_dynamic_dropdowns(turnin_npc, first_item, prereq_q)
	_q_rew_item_cnt_spin.set_value_no_signal(first_cnt)
	_q_rew_sub_spin.set_value_no_signal(int(rew.get("substitutes", 0)))
	_q_rew_banner_edit.text = String(rew.get("banner", ""))

func _save_quest(idx: int) -> void:
	if editor == null or editor.map_def == null:
		return
	_capture_current_quest_obj()
	var qid_s: String = _q_id_edit.text.strip_edges()
	if qid_s.is_empty():
		qid_s = "q_custom_%d" % (editor.map_def.rpg_quests.size() + 1)

	# Preserve any extra weapons/items beyond slot 0 if editing an existing quest
	var prev_rew: Dictionary = {}
	if idx >= 0 and idx < editor.map_def.rpg_quests.size():
		prev_rew = (editor.map_def.rpg_quests[idx].get("rewards", {}) as Dictionary)

	var rew_weps: Array = []
	var sel_w: StringName = _q_rew_wep_ids[_q_rew_wep_opt.selected] if (_q_rew_wep_opt.selected >= 0 and _q_rew_wep_opt.selected < _q_rew_wep_ids.size()) else &""
	if sel_w != &"":
		rew_weps.append(sel_w)
	var prev_weps: Array = prev_rew.get("weapons", [])
	for pw_i in range(1, prev_weps.size()):
		var pw: StringName = StringName(String(prev_weps[pw_i]))
		if pw != &"" and not (pw in rew_weps):
			rew_weps.append(pw)

	var rew_gear: Array = []
	for gid: StringName in LoadoutGear.ALL_GEAR_IDS:
		if _q_rew_gear_chks.has(gid) and (_q_rew_gear_chks[gid] as CheckBox).button_pressed:
			rew_gear.append(gid)

	var rew_items: Dictionary = {}
	var sel_item: StringName = _q_rew_item_ids[_q_rew_item_opt.selected] if (_q_rew_item_opt.selected >= 0 and _q_rew_item_opt.selected < _q_rew_item_ids.size()) else &""
	if sel_item != &"":
		rew_items[sel_item] = maxi(1, int(_q_rew_item_cnt_spin.value))
	var prev_items: Variant = prev_rew.get("items", {})
	if prev_items is Dictionary:
		var pkeys: Array = (prev_items as Dictionary).keys()
		for pk_i in range(1, pkeys.size()):
			var pk: StringName = StringName(String(pkeys[pk_i]))
			if pk != &"" and not rew_items.has(pk):
				rew_items[pk] = maxi(1, int((prev_items as Dictionary)[pkeys[pk_i]]))

	var turnin_npc: StringName = _q_turnin_ids[_q_turnin_opt.selected] if (_q_turnin_opt.selected >= 0 and _q_turnin_opt.selected < _q_turnin_ids.size()) else &""
	var prereq_qid: StringName = _q_prereq_ids[_q_prereq_opt.selected] if (_q_prereq_opt != null and _q_prereq_opt.selected >= 0 and _q_prereq_opt.selected < _q_prereq_ids.size()) else &""

	var qdict: Dictionary = {
		"id": StringName(qid_s),
		"title": _q_title_edit.text.strip_edges() if not _q_title_edit.text.strip_edges().is_empty() else qid_s,
		"desc": _q_desc_edit.text.strip_edges(),
		"turn_in_npc": turnin_npc,
		"prereq_quest_id": prereq_qid,
		"objectives": _q_objs_buf.duplicate(true),
		"rewards": {
			"weapons": rew_weps,
			"gear": rew_gear,
			"items": rew_items,
			"substitutes": int(_q_rew_sub_spin.value),
			"banner": _q_rew_banner_edit.text.strip_edges(),
		},
	}
	_q_sel_idx = editor.upsert_rpg_quest(idx, qdict)

func open_dialogue_by_id(dlg_id: StringName) -> void:
	_switch_page(&"dialogues")
	if editor == null or editor.map_def == null:
		return
	for i in range(editor.map_def.rpg_dialogues.size()):
		if StringName(String(editor.map_def.rpg_dialogues[i].get("id", ""))) == dlg_id:
			_d_list.select(i)
			_on_dialogue_selected(i)
			return
	_d_sel_idx = -1
	_d_id_edit.text = String(dlg_id) if dlg_id != &"" else ("dlg_custom_%d" % (editor.map_def.rpg_dialogues.size() + 1))
	_d_lines_buf = [{"speaker": "村人", "skin_id": &"komuso_flute", "text": "", "choices": []}]
	_d_line_idx = 0
	_load_dlg_line_to_ui()

func _capture_current_dlg_line() -> void:
	if _d_lines_buf.is_empty():
		_d_lines_buf.append({"speaker": "村人", "skin_id": &"komuso_flute", "text": "", "choices": []})
	_d_line_idx = clampi(_d_line_idx, 0, _d_lines_buf.size() - 1)
	var chs: Array = []
	if not _d_c1_label_edit.text.strip_edges().is_empty():
		chs.append({
			"label": _d_c1_label_edit.text.strip_edges(),
			"action": DLG_ACTIONS[clampi(_d_c1_act_opt.selected, 0, DLG_ACTIONS.size() - 1)],
			"action_arg": StringName(_d_c1_arg_edit.text.strip_edges()),
		})
	if not _d_c2_label_edit.text.strip_edges().is_empty():
		chs.append({
			"label": _d_c2_label_edit.text.strip_edges(),
			"action": DLG_ACTIONS[clampi(_d_c2_act_opt.selected, 0, DLG_ACTIONS.size() - 1)],
			"action_arg": StringName(_d_c2_arg_edit.text.strip_edges()),
		})
	var cur_skin: StringName = _d_skin_ids[_d_skin_opt.selected] if (_d_skin_opt.selected >= 0 and _d_skin_opt.selected < _d_skin_ids.size()) else &"komuso_flute"
	_d_lines_buf[_d_line_idx] = {
		"speaker": _d_speaker_edit.text.strip_edges() if not _d_speaker_edit.text.strip_edges().is_empty() else "村人",
		"skin_id": cur_skin,
		"text": _d_text_edit.text.strip_edges(),
		"choices": chs,
	}

func _load_dlg_line_to_ui() -> void:
	if _d_lines_buf.is_empty():
		_d_lines_buf.append({"speaker": "村人", "skin_id": &"komuso_flute", "text": "", "choices": []})
	_d_line_idx = clampi(_d_line_idx, 0, _d_lines_buf.size() - 1)
	if _d_line_lbl != null:
		_d_line_lbl.text = "第 %d/%d 句" % [_d_line_idx + 1, _d_lines_buf.size()]
	var l: Dictionary = _d_lines_buf[_d_line_idx]
	_d_speaker_edit.text = String(l.get("speaker", ""))
	var lskin: StringName = StringName(String(l.get("skin_id", "komuso_flute")))
	var ski: int = _d_skin_ids.find(lskin)
	if ski < 0:
		ski = maxi(0, _d_skin_ids.find(&"komuso_flute"))
	_d_skin_opt.select(ski)
	_d_text_edit.text = String(l.get("text", ""))
	var chs: Array = l.get("choices", [])
	if chs.size() >= 1 and chs[0] is Dictionary:
		var c1: Dictionary = chs[0] as Dictionary
		_d_c1_label_edit.text = String(c1.get("label", ""))
		var a1: int = DLG_ACTIONS.find(StringName(String(c1.get("action", "close"))))
		_d_c1_act_opt.select(maxi(0, a1))
		_d_c1_arg_edit.text = String(c1.get("action_arg", ""))
	else:
		_d_c1_label_edit.text = ""
		_d_c1_arg_edit.text = ""
	if chs.size() >= 2 and chs[1] is Dictionary:
		var c2: Dictionary = chs[1] as Dictionary
		_d_c2_label_edit.text = String(c2.get("label", ""))
		var a2: int = DLG_ACTIONS.find(StringName(String(c2.get("action", "close"))))
		_d_c2_act_opt.select(maxi(0, a2))
		_d_c2_arg_edit.text = String(c2.get("action_arg", ""))
	else:
		_d_c2_label_edit.text = ""
		_d_c2_arg_edit.text = ""

func _switch_dlg_line(new_idx: int) -> void:
	_capture_current_dlg_line()
	_d_line_idx = clampi(new_idx, 0, maxi(0, _d_lines_buf.size() - 1))
	_load_dlg_line_to_ui()

func _add_dlg_line() -> void:
	_capture_current_dlg_line()
	var spk: String = _d_speaker_edit.text.strip_edges()
	var cur_skin: StringName = _d_skin_ids[_d_skin_opt.selected] if (_d_skin_opt.selected >= 0 and _d_skin_opt.selected < _d_skin_ids.size()) else &"komuso_flute"
	_d_lines_buf.append({"speaker": spk if not spk.is_empty() else "村人", "skin_id": cur_skin, "text": "", "choices": []})
	_d_line_idx = _d_lines_buf.size() - 1
	_load_dlg_line_to_ui()

func _del_dlg_line() -> void:
	if _d_lines_buf.size() <= 1:
		return
	_d_lines_buf.remove_at(clampi(_d_line_idx, 0, _d_lines_buf.size() - 1))
	_d_line_idx = clampi(_d_line_idx, 0, _d_lines_buf.size() - 1)
	_load_dlg_line_to_ui()

func _on_dialogue_selected(idx: int) -> void:
	if editor == null or editor.map_def == null or idx < 0 or idx >= editor.map_def.rpg_dialogues.size():
		return
	_d_sel_idx = idx
	var d: Dictionary = editor.map_def.rpg_dialogues[idx]
	_d_id_edit.text = String(d.get("id", ""))
	_d_lines_buf.clear()
	for lv: Variant in d.get("lines", []):
		if lv is Dictionary:
			_d_lines_buf.append((lv as Dictionary).duplicate(true))
	if _d_lines_buf.is_empty():
		_d_lines_buf.append({"speaker": "村人", "skin_id": &"komuso_flute", "text": "", "choices": []})
	_d_line_idx = 0
	_load_dlg_line_to_ui()

func _save_dialogue(idx: int) -> void:
	if editor == null or editor.map_def == null:
		return
	_capture_current_dlg_line()
	var did_s: String = _d_id_edit.text.strip_edges()
	if did_s.is_empty():
		did_s = "dlg_custom_%d" % (editor.map_def.rpg_dialogues.size() + 1)
	var ddict: Dictionary = {
		"id": StringName(did_s),
		"lines": _d_lines_buf.duplicate(true),
	}
	_d_sel_idx = editor.upsert_rpg_dialogue(idx, ddict)

func _on_item_selected(idx: int) -> void:
	if editor == null or editor.map_def == null or idx < 0 or idx >= editor.map_def.rpg_items.size():
		return
	_i_sel_idx = idx
	var it: Dictionary = editor.map_def.rpg_items[idx]
	_i_id_edit.text = String(it.get("id", ""))
	_i_name_edit.text = String(it.get("name", ""))
	var ci: int = ITEM_CATS.find(StringName(String(it.get("category", "material"))))
	_i_cat_opt.select(maxi(0, ci))
	var ei: int = ITEM_EFFS.find(StringName(String(it.get("use_effect", "none"))))
	_i_eff_opt.select(maxi(0, ei))
	_i_arg_edit.text = String(it.get("effect_arg", ""))
	_i_stack_spin.set_value_no_signal(maxi(1, int(it.get("max_stack", 99))))
	_i_glyph_edit.text = String(it.get("glyph", "物"))
	_i_desc_edit.text = String(it.get("desc", ""))

func _save_item(idx: int) -> void:
	if editor == null or editor.map_def == null:
		return
	var iid_s: String = _i_id_edit.text.strip_edges()
	if iid_s.is_empty():
		iid_s = "item_custom_%d" % (editor.map_def.rpg_items.size() + 1)
	var idict: Dictionary = {
		"id": StringName(iid_s),
		"name": _i_name_edit.text.strip_edges() if not _i_name_edit.text.strip_edges().is_empty() else iid_s,
		"category": ITEM_CATS[clampi(_i_cat_opt.selected, 0, ITEM_CATS.size() - 1)],
		"use_effect": ITEM_EFFS[clampi(_i_eff_opt.selected, 0, ITEM_EFFS.size() - 1)],
		"effect_arg": StringName(_i_arg_edit.text.strip_edges()),
		"max_stack": maxi(1, int(_i_stack_spin.value)),
		"glyph": _i_glyph_edit.text.strip_edges().left(1) if not _i_glyph_edit.text.strip_edges().is_empty() else "物",
		"desc": _i_desc_edit.text.strip_edges(),
	}
	_i_sel_idx = editor.upsert_rpg_item(idx, idict)

func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _btn(txt: String, w: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(w, 26)
	b.focus_mode = Control.FOCUS_NONE
	return b

func _field_line(parent: VBoxContainer, label_s: String, ph: String) -> LineEdit:
	var row := HBoxContainer.new()
	row.add_child(_lbl(label_s, 11, PAPER))
	var le := LineEdit.new()
	le.placeholder_text = ph
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(le)
	parent.add_child(row)
	return le

func _field_opt(parent: VBoxContainer, label_s: String, items: Array[String]) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_child(_lbl(label_s, 11, PAPER))
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(items.size()):
		opt.add_item(items[i], i)
	row.add_child(opt)
	parent.add_child(row)
	return opt
