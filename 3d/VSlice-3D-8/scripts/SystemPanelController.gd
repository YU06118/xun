extends CanvasLayer

const GameConfig = preload("res://scripts/GameConfig.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")
const Chapter1Config = preload("res://scripts/Chapter1Config.gd")

# VSlice-3D-8 系统面板：Tab 打开的五页签浮层。
# 鼠标可见并锁相机；五页签可点击；条目可点击查看详情；滚轮滚动；关闭后由 Main 恢复鼠标捕获与相机。
var main = null
var is_open: bool = false
var tab_index: int = 0
var selected_entry_index: int = 0
var selected_rule_index: int = 0
var open_count: int = 0
var _ui_font: Font = null
var _bg: ColorRect
var _panel: ColorRect
var _title_label: Label
var _hint_label: Label
var _close_button: Button
var _tab_buttons: Array[Button] = []
var _scroll: ScrollContainer
var _list: VBoxContainer
var _detail_bg: ColorRect
var _detail_label: Label
var _entry_buttons: Array[Button] = []
var _entries: Array[Dictionary] = []
var _rule_buttons: Array[Button] = []
var _annotation_buttons: Array[Button] = []
var _rule_rows: Array[Dictionary] = []
var _yellow_rule_ids: Array[String] = []
var _section_labels: Array[Label] = []

func _ready() -> void:
	layer = 7
	visible = false
	_ui_font = _build_cjk_font()
	_build_ui()

func _build_cjk_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "SimSun",
		"Noto Sans CJK SC", "Source Han Sans SC", "DengXian", "sans-serif",
	])
	sf.allow_system_fallback = true
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return sf

func _rect(ctrl: Control, ol: float, ot: float, or_: float, ob: float) -> void:
	ctrl.anchor_left = 0.5
	ctrl.anchor_top = 0.5
	ctrl.anchor_right = 0.5
	ctrl.anchor_bottom = 0.5
	ctrl.offset_left = ol
	ctrl.offset_top = ot
	ctrl.offset_right = or_
	ctrl.offset_bottom = ob

func _make_rect(color: Color, rect: Array) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	_rect(r, rect[0], rect[1], rect[2], rect[3])
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

func _make_label(text: String, size: int, color: Color, rect: Array, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	_rect(l, rect[0], rect[1], rect[2], rect[3])
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	if _ui_font != null:
		l.add_theme_font_override("font", _ui_font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _make_mouse_button(text: String, rect: Array, font_size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", font_size)
	if _ui_font != null:
		b.add_theme_font_override("font", _ui_font)
	_rect(b, rect[0], rect[1], rect[2], rect[3])
	add_child(b)
	return b

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.02, 0.025, 0.035, 0.78)
	_bg.anchor_left = 0.0
	_bg.anchor_top = 0.0
	_bg.anchor_right = 1.0
	_bg.anchor_bottom = 1.0
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)

	_panel = _make_rect(Color(0.05, 0.058, 0.072, 0.98), [-500.0, -280.0, 500.0, 280.0])
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_title_label = _make_label("系统面板", 22, Color(1.0, 0.92, 0.72), [-476.0, -266.0, 250.0, -232.0])
	_hint_label = _make_label("鼠标点击页签/条目/按钮 · 滚轮滚动 · Tab/B/Esc 关闭", 12, Color(0.72, 0.80, 0.86), [130.0, -264.0, 412.0, -234.0], HORIZONTAL_ALIGNMENT_RIGHT)
	_close_button = _make_mouse_button("关闭 Esc", [418.0, -266.0, 476.0, -236.0], 13)
	_close_button.pressed.connect(_on_close_pressed)

	_tab_buttons.clear()
	var tab_w: float = 181.0
	var gap: float = 8.0
	var start_x: float = -476.0
	for i in range(PrologueConfig.PANEL_TABS.size()):
		var b := _make_mouse_button(str(PrologueConfig.PANEL_TABS[i]), [start_x + float(i) * (tab_w + gap), -222.0, start_x + float(i) * (tab_w + gap) + tab_w, -186.0], 16)
		b.pressed.connect(_on_tab_pressed.bind(i))
		_tab_buttons.append(b)

	_scroll = ScrollContainer.new()
	_rect(_scroll, -476.0, -176.0, 476.0, 208.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.follow_focus = false
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scroll)

	_list = VBoxContainer.new()
	_list.custom_minimum_size = Vector2(920.0, 0.0)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_list)

	_detail_bg = _make_rect(Color(0.09, 0.10, 0.115, 0.96), [-476.0, 216.0, 476.0, 272.0])
	_detail_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail_label = _make_label("", 14, Color(0.92, 0.94, 0.96), [-464.0, 220.0, 464.0, 270.0], HORIZONTAL_ALIGNMENT_LEFT, true)

func setup(main_node: Node) -> void:
	main = main_node

func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	open_count += 1
	tab_index = 0
	selected_entry_index = 0
	selected_rule_index = 0
	if main != null and main.get("rulebook") != null:
		main.rulebook.visible = false
	refresh()

func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	if main != null and main.get("rulebook") != null:
		main.rulebook.visible = false

func set_tab(index: int) -> void:
	tab_index = clampi(index, 0, PrologueConfig.PANEL_TABS.size() - 1)
	selected_entry_index = 0
	refresh()

func _on_tab_pressed(index: int) -> void:
	set_tab(index)

func _on_close_pressed() -> void:
	if main != null and main.has_method("_close_rulebook"):
		main._close_rulebook()

func handle_key(ke: InputEventKey) -> bool:
	if not is_open or ke == null or not ke.pressed or ke.echo:
		return is_open
	if tab_index == 4 and ke.keycode >= KEY_1 and ke.keycode <= KEY_4:
		_apply_rule_annotation(ke.keycode - KEY_1)
		return true
	if ke.keycode >= KEY_1 and ke.keycode <= KEY_5:
		set_tab(ke.keycode - KEY_1)
		return true
	if GameConfig.RULEBOOK_MOVE_UP_KEYS.has(ke.keycode):
		_move_selection(-1)
		return true
	if GameConfig.RULEBOOK_MOVE_DOWN_KEYS.has(ke.keycode):
		_move_selection(1)
		return true
	return true

func _move_selection(delta: int) -> void:
	if tab_index == 4:
		var n: int = _rule_buttons.size()
		if n <= 0:
			return
		selected_rule_index = posmod(selected_rule_index + delta, n)
		refresh()
		return
	var m: int = _entries.size()
	if m <= 0:
		return
	selected_entry_index = posmod(selected_entry_index + delta, m)
	refresh()

func _clear_list() -> void:
	_entry_buttons.clear()
	_entries.clear()
	_rule_buttons.clear()
	_annotation_buttons.clear()
	_rule_rows.clear()
	_section_labels.clear()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()

func _list_label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if _ui_font != null:
		l.add_theme_font_override("font", _ui_font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(900.0, 0.0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_child(l)
	_section_labels.append(l)
	return l

func _list_button(text: String, min_h: float, font_size: int = 15) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = false
	b.custom_minimum_size = Vector2(900.0, min_h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", font_size)
	if _ui_font != null:
		b.add_theme_font_override("font", _ui_font)
	_list.add_child(b)
	return b

func refresh() -> void:
	if _title_label == null:
		return
	_title_label.text = "系统面板 · %s" % str(PrologueConfig.PANEL_TABS[tab_index])
	for i in range(_tab_buttons.size()):
		_tab_buttons[i].add_theme_color_override("font_color", Color(1.0, 0.90, 0.52) if i == tab_index else Color(0.82, 0.86, 0.90))
	_clear_list()
	if tab_index == 4:
		_build_rules_tab()
	else:
		_build_entries_tab()

func _build_entries_tab() -> void:
	var data: Dictionary = _collect_all_data()
	var entries: Array = []
	match tab_index:
		0:
			entries = data.get("attrs", [])
		1:
			entries = data.get("tasks", [])
		2:
			entries = data.get("achievements", [])
		3:
			entries = data.get("codex", [])
		_:
			entries = []
	for e in entries:
		_entries.append(e)
	if _entries.is_empty():
		_list_label("暂无数据", 15, Color(0.80, 0.84, 0.88))
		_detail_label.text = ""
		return
	_list_label(str(data.get("note_by_tab", {}).get(str(tab_index), "")), 13, Color(0.72, 0.80, 0.86))
	selected_entry_index = clampi(selected_entry_index, 0, _entries.size() - 1)
	for i in range(_entries.size()):
		var e: Dictionary = _entries[i]
		var prefix: String = ""
		if e.has("done"):
			prefix = "✓ " if bool(e.get("done", false)) else "○ "
		var raw_detail: String = str(e.get("detail", ""))
		var summary: String = raw_detail.split("\n", false)[0] if raw_detail != "" else ""
		if summary.length() > 76:
			summary = summary.substr(0, 76) + "…"
		var btn_text: String = prefix + str(e.get("title", ""))
		if summary != "":
			btn_text += "\n  " + summary
		var b: Button = _list_button(btn_text, 54.0 if summary != "" else 42.0, 13)
		var idx: int = i
		b.pressed.connect(_on_entry_pressed.bind(idx))
		_entry_buttons.append(b)
	_update_entry_highlights()
	_update_entry_detail()

func _on_entry_pressed(index: int) -> void:
	selected_entry_index = clampi(index, 0, maxi(_entries.size() - 1, 0))
	_update_entry_highlights()
	_update_entry_detail()

func _update_entry_highlights() -> void:
	for i in range(_entry_buttons.size()):
		_entry_buttons[i].add_theme_color_override("font_color", Color(1.0, 0.90, 0.52) if i == selected_entry_index else Color(0.90, 0.93, 0.96))

func _update_entry_detail() -> void:
	if selected_entry_index >= 0 and selected_entry_index < _entries.size():
		_detail_label.text = str(_entries[selected_entry_index].get("detail", ""))
	else:
		_detail_label.text = ""

func _build_rules_tab() -> void:
	var data: Dictionary = _collect_all_data()
	var rules_data: Dictionary = data.get("rules", {})
	_rules_rows_from(rules_data)
	if _rule_rows.is_empty():
		_list_label("当前区域暂无规则数据", 15, Color(0.82, 0.86, 0.90))
		_detail_label.text = ""
		return
	_list_label("规矩 ｜ %s（点击条目选择，点击上方按钮或按 1–4 标注；滚轮查看下方条目）" % str(rules_data.get("note", "")), 13, Color(0.72, 0.80, 0.86))
	selected_rule_index = clampi(selected_rule_index, 0, _rule_rows.size() - 1)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(900.0, 38.0)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	_list.add_child(row)
	for i in range(GameConfig.RULEBOOK_ANNOTATIONS.size()):
		var ab := Button.new()
		ab.text = "%d %s" % [i + 1, str(GameConfig.RULEBOOK_ANNOTATIONS[i])]
		ab.focus_mode = Control.FOCUS_NONE
		ab.mouse_filter = Control.MOUSE_FILTER_STOP
		ab.custom_minimum_size = Vector2(214.0, 34.0)
		ab.add_theme_font_size_override("font_size", 14)
		if _ui_font != null:
			ab.add_theme_font_override("font", _ui_font)
		var ann_idx: int = i
		ab.pressed.connect(_on_annotation_pressed.bind(ann_idx))
		row.add_child(ab)
		_annotation_buttons.append(ab)
	for i in range(_rule_rows.size()):
		var r: Dictionary = _rule_rows[i]
		var is_yellow: bool = _yellow_rule_ids.has(str(r.get("id", "")))
		var prefix: String = "★ " if is_yellow else ""
		var b: Button = _list_button(prefix + str(r.get("card_text", "")), 82.0, 13)
		if i == selected_rule_index:
			b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.58))
		elif is_yellow:
			b.add_theme_color_override("font_color", Color(0.98, 0.84, 0.30))
		else:
			b.add_theme_color_override("font_color", Color(0.90, 0.93, 0.96))
		var idx: int = i
		b.pressed.connect(_on_rule_pressed.bind(idx))
		_rule_buttons.append(b)
	_update_rule_detail()

func _rules_rows_from(rules_data: Dictionary) -> void:
	_rule_rows = []
	var list: Array = rules_data.get("rules", [])
	for r in list:
		_rule_rows.append(r)

func _on_rule_pressed(index: int) -> void:
	selected_rule_index = clampi(index, 0, maxi(_rule_rows.size() - 1, 0))
	refresh()

func _on_annotation_pressed(ann_index: int) -> void:
	_apply_rule_annotation(ann_index)

func _apply_rule_annotation(ann_index: int) -> void:
	if selected_rule_index < 0 or selected_rule_index >= _rule_rows.size():
		return
	var r: Dictionary = _rule_rows[selected_rule_index]
	if not bool(r.get("collected", false)):
		_detail_label.text = "%s 尚未收录，无法标注（先通过告示牌/陈老栓收录）" % str(r.get("id", ""))
		return
	var rid: String = str(r.get("id", ""))
	var rs = main.get("rule_system") if main != null else null
	if rs == null:
		return
	rs.set_annotation_index(rid, ann_index)
	if main.has_method("_refresh_rulebook_view"):
		main._refresh_rulebook_view()
	if main.has_method("_update_rule_hud"):
		main._update_rule_hud()
	refresh()

func _update_rule_detail() -> void:
	if selected_rule_index < 0 or selected_rule_index >= _rule_rows.size():
		_detail_label.text = ""
		return
	var r: Dictionary = _rule_rows[selected_rule_index]
	_detail_label.text = str(r.get("detail_text", ""))

# ============================================================
# 真实数据汇总（供面板显示与 Hy hooks 直接读取）
# ============================================================
func _talent_name(id: String) -> String:
	for t in PrologueConfig.TALENTS:
		if str(t.get("id", "")) == id or str(t.get("name", "")) == id:
			return str(t.get("name", id))
	return id

func _school_id_by_name(school_name: String) -> String:
	for s in PrologueConfig.SCHOOLS:
		if str(s.get("name", "")) == school_name:
			return str(s.get("id", ""))
	return ""

func _build_rule_rows(rs, rb) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	_yellow_rule_ids.clear()
	if rb != null:
		for y in rb.yellow_rule_ids:
			_yellow_rule_ids.append(str(y))
	if rs == null:
		return rows
	var rules: Array = rs.get_rules()
	for r in rules:
		var rid: String = str(r.get("id", ""))
		var collected: bool = bool(r.get("collected", false))
		var ann: String = str(r.get("annotation", "未验证"))
		var trig: int = int(r.get("trigger_count", 0))
		var ev: Array = r.get("evidence", [])
		var ev_text: String = "；".join(PackedStringArray(ev)) if not ev.is_empty() else "尚未收集"
		var yellow: bool = _yellow_rule_ids.has(rid)
		var text: String = str(r.get("text", "")) if collected else "尚未收录 · 出处未知"
		var source: String = str(r.get("source", "")) if collected else "未知"
		var first_seen: String = str(r.get("first_seen", "")) if collected else "未知"
		var card_text: String = "%s · %s ｜ 标注：%s ｜ 报应：%s\n%s\n出处：%s ｜ 首次出现：%s" % [
			rid, "已收录" if collected else "尚未收录", ann,
			("已触发 %d 次" % trig) if trig > 0 else "未触发", text, source, first_seen,
		]
		var detail_text: String = "%s ｜ 标注：%s ｜ 报应记录：%s\n原文：%s\n出处：%s ｜ 首次出现位置：%s\n旁证：%s\n%s" % [
			rid, ann, ("已触发 %d 次" % trig) if trig > 0 else "未触发", text, source, first_seen, ev_text,
			"Boss 规则锁标黄条目" if yellow else "玩家标注与报应记录由系统保存，不替玩家判断结论",
		]
		rows.append({
			"id": rid, "collected": collected, "annotation": ann, "trigger_count": trig,
			"yellow": yellow, "text": text, "source": source, "first_seen": first_seen,
			"evidence": ev.duplicate(), "card_text": card_text, "detail_text": detail_text,
		})
	return rows

func _collect_all_data() -> Dictionary:
	var pro = main.get("prologue") if main != null else null
	var sel = main.get("select_ui") if main != null else null
	var ch1 = main.get("chapter1") if main != null else null
	var combat = main.get("combat") if main != null else null
	var hud = main.get("hud") if main != null else null
	var rs = main.get("rule_system") if main != null else null
	var rb = main.get("rulebook") if main != null else null
	var player = main.get("player") if main != null else null
	var boss = main.get("boss") if main != null else null
	var is_confirmed: bool = pro != null and bool(pro.confirmed)
	var name_str: String = "未定"
	var gender_str: String = "未定"
	var origin_str: String = "标准"
	var school_str: String = "未定"
	var school_id: String = ""
	var appearance_str: String = "未定"
	var talents_list: Array[String] = []
	var points_dict: Dictionary = {}
	var selected_step: int = 0
	if sel != null:
		var raw_name: String = str(sel.call("name_text"))
		name_str = raw_name if raw_name != "" else "未定"
		if sel.gender_index >= 0 and sel.gender_index < PrologueConfig.GENDERS.size():
			gender_str = str(PrologueConfig.GENDERS[sel.gender_index])
		if sel.origin_index >= 0 and sel.origin_index < PrologueConfig.ORIGINS.size():
			origin_str = str(PrologueConfig.ORIGINS[sel.origin_index]["name"])
		if sel.school_index >= 0 and sel.school_index < PrologueConfig.SCHOOLS.size():
			school_str = str(PrologueConfig.SCHOOLS[sel.school_index]["name"])
			school_id = str(PrologueConfig.SCHOOLS[sel.school_index]["id"])
		if sel.appearance_index >= 0 and sel.appearance_index < PrologueConfig.APPEARANCE.size():
			appearance_str = str(PrologueConfig.APPEARANCE[sel.appearance_index]["name"])
		for tid in sel.talent_pick:
			talents_list.append(_talent_name(str(tid)))
		points_dict = sel.points.duplicate(true)
		selected_step = int(sel.step)
	if is_confirmed and pro != null:
		name_str = str(pro.player_name)
		gender_str = str(pro.gender)
		origin_str = str(pro.origin_name)
		school_str = str(pro.school_name)
		school_id = _school_id_by_name(school_str)
		appearance_str = str(pro.appearance_name)
		talents_list.clear()
		for tid in pro.talents:
			talents_list.append(_talent_name(str(tid)))
		points_dict = pro.points.duplicate(true)
	if school_id == "" and main != null and main.has_method("_current_school_id"):
		school_id = str(main._current_school_id())
	if school_str == "未定" and school_id != "":
		school_str = str(main._current_school_name()) if main != null and main.has_method("_current_school_name") else school_id
	var hp: int = int(player.hp) if player != null else 0
	var hp_max: int = int(player.max_hp) if player != null else 0
	var mp: int = int(combat.mp) if combat != null else 0
	var mp_max: int = int(combat.max_mp) if combat != null else 0
	var stamina: float = float(combat.stamina) if combat != null else 0.0
	var attack_damage: int = int(main.call("_player_attack_damage")) if main != null and main.has_method("_player_attack_damage") else 0
	var crit_pct: float = (float(combat.crit_chance()) * 100.0) if combat != null else 0.0
	var dodge_pct: float = (float(combat.dodge_chance()) * 100.0) if combat != null else 0.0
	var tipsy_val: int = int(round(float(combat.tipsy))) if combat != null else 0
	var tipsy_tier_name: String = str(combat.tier_name()) if combat != null else "清醒"
	var wine_counts: Array[int] = []
	var wine_rows: Array[String] = []
	if combat != null:
		for i in range(GameConfig.WINES.size()):
			var w: Dictionary = GameConfig.WINES[i]
			var cnt: int = int(combat.wine_counts[i]) if i < combat.wine_counts.size() else 0
			wine_counts.append(cnt)
			wine_rows.append("%d %s ×%d" % [int(w.get("slot", i + 1)), str(w.get("name", "")), cnt])
	var skills: Array = []
	var skills_text: String = ""
	if combat != null and school_id != "":
		var cs: Dictionary = combat.get_hud_state(school_id, hp_max, hp)
		skills = cs.get("skills", [])
		var parts: Array[String] = []
		for s in skills:
			var cd: float = float(s.get("cd", 0.0))
			parts.append("%s %s（%s / %d 灵力）" % [str(s.get("key", "")), str(s.get("name", "")), ("CD %.1fs" % cd) if cd > 0.0 else "就绪", int(s.get("mp", 0))])
		skills_text = " ｜ ".join(PackedStringArray(parts)) if not parts.is_empty() else "当前流派暂无技能数据"
	else:
		skills_text = "未定流派：完成选角后显示当前流派 Q/E 技能与冷却"
	var lure: float = float(combat.wine_lure_timer) if combat != null else 0.0
	var lure_text: String = ("酒引剩余 %.1fs" % lure) if lure > 0.0 else "酒引未触发（先喝 1–4 酒）"
	var points_parts: Array[String] = []
	for a in PrologueConfig.ATTRIBUTES:
		points_parts.append("%s %d" % [str(a.get("name", "")), int(points_dict.get(str(a.get("id", "")), 0))])
	var points_text: String = "  ".join(PackedStringArray(points_parts))
	var talents_text: String = " / ".join(PackedStringArray(talents_list)) if not talents_list.is_empty() else "未选（需选满 3 项）"
	var exploration_pct: int = 0
	var exploration_done: int = 0
	var exploration_total: int = 11
	var explored_points: Array = []
	var exploration_tier: int = 0
	var reward_flags: Dictionary = {}
	if ch1 != null and ch1.exploration != null:
		exploration_pct = int(round(ch1.exploration_percent()))
		var ex: Dictionary = ch1.exploration.get_hooks()
		exploration_done = int(ex.get("exploration_done_count", 0))
		exploration_total = int(ex.get("exploration_total_count", 11))
		exploration_tier = int(ex.get("exploration_tier", 0))
		explored_points = ex.get("exploration_points", [])
		for t in [25.0, 50.0, 75.0, 100.0]:
			reward_flags[t] = bool(ch1.exploration.reward_granted(t))
	var memory_talked: bool = pro != null and bool(pro.memory_talked)
	var dummy_defeated: bool = pro != null and bool(pro.dummy_defeated)
	var pool_bound: bool = pro != null and bool(pro.pool_bound)
	var binding_active: bool = pro != null and bool(pro.binding_active)
	var panel_demo_done: bool = pro != null and bool(pro.panel_demo_done)
	var mainline_started: bool = pro != null and bool(pro.mainline_started)
	var pro_phase_name: String = str(pro.phase_name()) if pro != null else ""
	var task_badge: String = str(pro.task_badge) if pro != null else ""
	var task_text: String = str(pro.task_text) if pro != null else ""
	var goal_text: String = str(hud.goal_label.text) if hud != null else ""
	var duty_done: int = int(main.get("duty_tasks_done")) if main != null else 0
	var in_role: bool = bool(main.get("in_role")) if main != null else false
	var rec_pips: int = int(main.get("recovery_pips")) if main != null else 0
	var rule_collected: int = int(rs.get_collected_count()) if rs != null else 0
	var rule_total: int = rs.rules.size() if rs != null else 0
	var mark_layers: int = int(rs.mark_layers) if rs != null else 0
	var mark_timer: float = float(rs.mark_timer) if rs != null else 0.0
	var lost_active: bool = bool(rs.lost_soul_active) if rs != null else false
	var lost_timer: float = float(rs.lost_soul_timer) if rs != null else 0.0
	var frenzy_active: bool = bool(main.get("frenzy_active")) if main != null else false
	var sealed: bool = boss != null and bool(boss.sealed)
	var ch1_finished: bool = ch1 != null and bool(ch1.chapter1_finished)
	var ch1_hooks: Dictionary = ch1.get_hooks() if ch1 != null else {}
	var straw_defeated: bool = bool(ch1_hooks.get("straw_king_defeated", ch1.straw_king_defeated if ch1 != null else false))
	var groom_defeated: bool = bool(ch1_hooks.get("groom_defeated", ch1.groom_defeated if ch1 != null else false))

	var attrs: Array[Dictionary] = [
		{"title": "名号与出身", "detail": "名字：%s ｜ 性别：%s ｜ 出身：%s ｜ 外貌：%s ｜ 选角：%s" % [name_str, gender_str, origin_str, appearance_str, "已确认" if is_confirmed else ("进行中（第 %d/5 步）" % (selected_step + 1))]},
		{"title": "属性境界（实时）", "detail": "生命 %d/%d ｜ 灵力 %d/%d ｜ 体力 %.0f/%.0f ｜ 攻击 %d ｜ 暴击 %.1f%% ｜ 闪避 %.1f%%" % [hp, hp_max, mp, mp_max, stamina, GameConfig.STAMINA_MAX, attack_damage, crit_pct, dodge_pct]},
		{"title": "初始加点（10 点七项）", "detail": points_text},
		{"title": "天赋（10 选 3）", "detail": "已选：%s" % talents_text},
		{"title": "流派与技能（实时）", "detail": "流派：%s%s\n%s\nX 酒引：%s" % [school_str, ("（%s）" % school_id) if school_id != "" else "", skills_text, lure_text]},
		{"title": "状态与进度（实时）", "detail": "醉意 %d（%s）｜ 复苏度 %d/3 ｜ 守祠人 %d/3%s ｜ 探索度 %d%% ｜ 规则 %d/%d ｜ 周目阶段 %s" % [tipsy_val, tipsy_tier_name, rec_pips, duty_done, "·入戏" if in_role else "", exploration_pct, rule_collected, rule_total, pro_phase_name]},
	]
	var tasks: Array[Dictionary] = [
		{"title": "当前阶段与目标", "detail": "%s ｜ %s ｜ 序章阶段：%s ｜ 主线已开启：%s ｜ 当前目标：%s" % [task_badge, task_text, pro_phase_name, "是" if mainline_started else "否", goal_text]},
		{"title": "序章① 失忆村民", "detail": "已交谈：%s ｜ 靠近按 F 对话 1–2 句（不记得昨天吃了什么），确认后记 memory_talked 并推进序章步骤" % ("是" if memory_talked else "否"), "done": memory_talked},
		{"title": "序章② 田埂假人", "detail": "已击败：%s ｜ 靠近按 F 挑战，最弱田埂假人（长前摇慢速近战）" % ("是" if dummy_defeated else "否"), "done": dummy_defeated},
		{"title": "序章③ 酒糟池绑定与选角", "detail": "菸劇绑定：%s ｜ 演出中：%s ｜ 面板演示：%s ｜ 选角确认：%s" % ["已完成" if (pool_bound and not binding_active) else ("绑定演出中" if binding_active else "未绑定"), "是" if binding_active else "否", "是" if panel_demo_done else "否", "是" if is_confirmed else "否"], "done": pool_bound and not binding_active and is_confirmed},
		{"title": "第 1 章主线进度", "detail": "探索度 %d%%（%d/%d 点）｜ 陈老栓：%s ｜ 告示牌：%s ｜ 打捞糟魂酿：%s ｜ 稻草大王：%s ｜ 无脸新郎：%s" % [exploration_pct, exploration_done, exploration_total, "是" if (main != null and bool(main.chen_talked)) else "否", "是" if (main != null and bool(main.notice_read)) else "否", "是" if (main != null and bool(main.recovered_broth_obtained)) else "否", "是" if straw_defeated else "否", "是" if groom_defeated else "否"]},
		{"title": "守祠人 / 规则 / 报应", "detail": "守祠人三件事 %d/3（入戏：%s）｜ 规则已收录 %d/%d ｜ 报应暗记 %d 层（剩余 %.1fs）｜ 失魂：%s ｜ 祟醒：%s" % [duty_done, "是" if in_role else "否", rule_collected, rule_total, mark_layers, mark_timer, ("进行中 %.1fs" % lost_timer) if lost_active else "未触发", "进行中" if frenzy_active else "未触发"]},
	]
	var achievements: Array[Dictionary] = [
		{"title": "序章·与失忆村民交谈", "detail": "状态：%s ｜ memory_talked" % ("已达成" if memory_talked else "未达成"), "done": memory_talked},
		{"title": "序章·击败田埂假人", "detail": "状态：%s ｜ dummy_defeated" % ("已达成" if dummy_defeated else "未达成"), "done": dummy_defeated},
		{"title": "序章·完成菸劇绑定", "detail": "状态：%s ｜ pool_bound=%s" % ["已达成" if (pool_bound and not binding_active) else "未达成", str(pool_bound)], "done": pool_bound and not binding_active},
		{"title": "序章·完成选角", "detail": "状态：%s ｜ 角色：%s（%s / %s）" % ["已达成" if is_confirmed else "未达成", name_str, gender_str, school_str], "done": is_confirmed},
		{"title": "第 1 章·探索度四档（25/50/75/100%）", "detail": "当前探索度 %d%% ｜ 25%%：%s ｜ 50%%：%s ｜ 75%%：%s ｜ 100%%：%s" % [exploration_pct, "已达成" if bool(reward_flags.get(25.0, false)) else "未达成", "已达成" if bool(reward_flags.get(50.0, false)) else "未达成", "已达成" if bool(reward_flags.get(75.0, false)) else "未达成", "已达成" if bool(reward_flags.get(100.0, false)) else "未达成"], "done": exploration_pct >= 100},
		{"title": "第 1 章·击败稻草大王", "detail": "状态：%s" % ("已达成" if straw_defeated else "未达成"), "done": straw_defeated},
		{"title": "第 1 章·击败无脸新郎", "detail": "状态：%s ｜ 红盖头：%s" % ["已达成" if groom_defeated else "未达成", "已获得" if bool(ch1_hooks.get("groom_defeated", false)) else "未获得"], "done": groom_defeated},
		{"title": "第 1 章·打捞糟魂酿", "detail": "状态：%s" % ("已达成" if (main != null and bool(main.recovered_broth_obtained)) else "未达成"), "done": main != null and bool(main.recovered_broth_obtained)},
		{"title": "第 1 章·守祠人入戏", "detail": "状态：%s ｜ 三件事 %d/3" % ["已达成" if in_role else "未达成", duty_done], "done": in_role},
		{"title": "第 1 章·封坛千面假人", "detail": "状态：%s ｜ Boss 状态：%s" % ["已达成" if (sealed or ch1_finished) else "未达成", str(boss.get_state_name()) if boss != null else "UNKNOWN"], "done": sealed or ch1_finished},
	]
	var codex: Array[Dictionary] = [
		{"title": "报应暗记", "detail": "违反规则叠 1 层暗记，默认延迟 %d 秒（第 1 章 150–180 秒）；重复违规不叠层，只压到 min(剩余, %d 秒)。当前：%d 层，剩余 %.1f 秒。解法：土地庙 F 消未爆暗记。" % [int(GameConfig.RETRIBUTION_DELAY_DEFAULT), int(GameConfig.RETRIBUTION_RECUR_COMPRESS), mark_layers, mark_timer]},
		{"title": "失魂", "detail": "暗记到期爆发失魂 %d 秒：借皮客 / 哭丧傀 / 村民围攻，可逃或硬吃，不直接死亡。当前：%s。解法：上房梁/高台或跑位，结束后清场。" % [int(GameConfig.LOST_SOUL_DURATION), ("进行中 %.1fs" % lost_timer) if lost_active else "未触发"]},
		{"title": "祟醒", "detail": "复苏度第 3 格触发 %d 秒失控，自动走向长明灯；结束复苏度清零、醉意 +%d。当前：复苏度 %d/3，状态：%s。解法：入戏保护压祟句/残酿技最多停在 2 格。" % [int(GameConfig.FRENZY_DURATION), GameConfig.FRENZY_TIPSINESS_GAIN, rec_pips, "祟醒中" if frenzy_active else "稳定"]},
		{"title": "行当出戏", "detail": "守祠人三件事每轮各计 1 次，满 3 入戏；做错忌讳（吹灯）且当前戏份 > 0 时出戏：清空戏份并复苏度 +1。当前：戏份 %d/3，入戏：%s。" % [duty_done, "是" if in_role else "否"]},
		{"title": "格挡渐衰", "detail": "正面普通伤害 −%d%%；长按 %.1f 秒线性衰减，松开 %.1f 秒恢复；格挡值 %d 格，满格破防 %.1f 秒；衰减耗尽、破防或切面板立即强制退出格挡，需松开右键并过 %.2f 秒才能重按。当前格挡值：%d/%d。" % [int(GameConfig.BLOCK_DAMAGE_REDUCTION * 100.0), GameConfig.BLOCK_HOLD_DECAY_TIME, GameConfig.BLOCK_RECOVER_TIME, GameConfig.BLOCK_MAX_PIPS, GameConfig.BLOCK_BREAK_TIME, GameConfig.BLOCK_REARM_DELAY, int(combat.block_pips) if combat != null else 0, GameConfig.BLOCK_MAX_PIPS]},
		{"title": "高度带", "detail": "ground_melee 0–0.52m ｜ slam 0–0.36m ｜ low_sweep 0–0.88m ｜ anti_air 0.80–1.80m ｜ air_attack −0.36–+0.24m。解法：月砸与砸地跳离地面；横扫跳或翻滚；高台/屋檐优先。"},
		{"title": "醉意与酒", "detail": "醉意 0–100，五档：%s（阈值 %s）；当前醉意 %d（%s）。酒：%s。" % [" / ".join(PackedStringArray(GameConfig.TIPSY_TIER_NAMES)), str(GameConfig.TIPSY_TIER_THRESHOLDS), tipsy_val, tipsy_tier_name, "；".join(PackedStringArray(wine_rows))]},
		{"title": "流派技能", "detail": "%s\n按住/点击技能栏可查看实时冷却；当前流派：%s。" % [skills_text, school_str]},
	]
	var rules_rows: Array[Dictionary] = _build_rule_rows(rs, rb)
	var note_by_tab: Dictionary = {
		"0": "当前角色与战斗实时数据（系统只读）",
		"1": "当前序章与第 1 章任务进度（实时）",
		"2": "本切片未建独立成就系统，以下为按当前进度实时统计的里程碑记录",
		"3": "机制图鉴：触发 → 后果 → 解法（实时数值）",
		"4": "系统只记录是否触发过报应，不替玩家判断结论；Boss 未封坛前 R1-04 标黄",
	}
	return {
		"attrs": attrs, "tasks": tasks, "achievements": achievements, "codex": codex,
		"rules": {
			"rules": rules_rows, "yellow_rule_ids": _yellow_rule_ids.duplicate(),
			"annotations": GameConfig.RULEBOOK_ANNOTATIONS.duplicate(),
			"note": "系统只记录是否触发过报应，不替玩家判断结论",
			"selected_rule_index": selected_rule_index,
		},
		"note_by_tab": note_by_tab,
		"meta": {
			"player_name": name_str, "gender": gender_str, "school": school_str, "school_id": school_id,
			"tipsy": tipsy_val, "tipsy_tier_name": tipsy_tier_name,
			"wine_counts": wine_counts, "wine_rows": wine_rows,
			"skills": skills, "skills_text": skills_text,
			"exploration_percent": exploration_pct,
			"rule_collected": rule_collected, "rule_total": rule_total,
		},
	}

func get_tab_data(tab: int) -> Dictionary:
	var data: Dictionary = _collect_all_data()
	match tab:
		0: return {"tab_name": PrologueConfig.PANEL_TABS[0], "entries": data.get("attrs", []), "note": data.get("note_by_tab", {}).get("0", "")}
		1: return {"tab_name": PrologueConfig.PANEL_TABS[1], "entries": data.get("tasks", []), "note": data.get("note_by_tab", {}).get("1", "")}
		2: return {"tab_name": PrologueConfig.PANEL_TABS[2], "entries": data.get("achievements", []), "note": data.get("note_by_tab", {}).get("2", "")}
		3: return {"tab_name": PrologueConfig.PANEL_TABS[3], "entries": data.get("codex", []), "note": data.get("note_by_tab", {}).get("3", "")}
		4: return {"tab_name": PrologueConfig.PANEL_TABS[4], "rules": data.get("rules", {}), "entries": data.get("rules", {}).get("rules", []), "note": data.get("note_by_tab", {}).get("4", "")}
	return {}

func get_hooks() -> Dictionary:
	var data: Dictionary = _collect_all_data()
	var tabs_data: Array = []
	for i in range(PrologueConfig.PANEL_TABS.size()):
		tabs_data.append(get_tab_data(i))
	var sel_detail: String = ""
	if tab_index == 4:
		sel_detail = _detail_label.text if _detail_label != null else ""
	elif selected_entry_index >= 0 and selected_entry_index < data.get("attrs" if tab_index == 0 else ("tasks" if tab_index == 1 else ("achievements" if tab_index == 2 else "codex")), []).size():
		var arr: Array = data.get("attrs" if tab_index == 0 else ("tasks" if tab_index == 1 else ("achievements" if tab_index == 2 else "codex")), [])
		sel_detail = str(arr[selected_entry_index].get("detail", ""))
	return {
		"is_open": is_open,
		"visible": visible,
		"open_count": open_count,
		"tab_index": tab_index,
		"tab_name": str(PrologueConfig.PANEL_TABS[tab_index]),
		"tab_names": PrologueConfig.PANEL_TABS.duplicate(),
		"tabs": PrologueConfig.PANEL_TABS.duplicate(),
		"selected_entry_index": selected_entry_index,
		"selected_rule_index": selected_rule_index,
		"selected_detail": sel_detail,
		"entry_count": _entry_buttons.size(),
		"rule_button_count": _rule_buttons.size(),
		"annotation_button_count": _annotation_buttons.size(),
		"scroll_vertical": int(_scroll.scroll_vertical) if _scroll != null else 0,
		"scroll_max": int(_scroll.get_v_scroll_bar().max_value) if _scroll != null else 0,
		"scrollable": _scroll != null and _scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED,
		"mouse_mode_required": Input.MOUSE_MODE_VISIBLE,
		"mouse_mode_required_name": "visible",
		"mouse_mode": int(Input.mouse_mode),
		"clickable": _tab_buttons.size() == PrologueConfig.PANEL_TABS.size() and _close_button != null,
		"data": data,
		"tabs_data": tabs_data,
		"current_tab_data": get_tab_data(tab_index),
	}
