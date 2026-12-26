extends CanvasLayer

const GameConfig = preload("res://scripts/GameConfig.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")

var main = null
var is_open: bool = false
var tab_index: int = 0
var _ui_font: Font = null
var _bg: ColorRect
var _panel: ColorRect
var _title_label: Label
var _tab_buttons: Array[Button] = []
var _content_bg: ColorRect
var _content_label: Label
var _rule_cards: Array[ColorRect] = []
var _rule_texts: Array[Label] = []
var _rule_borders: Array[ColorRect] = []

func _ready() -> void:
	layer = 7
	visible = false
	_ui_font = _build_cjk_font()
	_build_ui()
	_refresh()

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

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.02, 0.025, 0.035, 0.70)
	_bg.anchor_left = 0.0
	_bg.anchor_top = 0.0
	_bg.anchor_right = 1.0
	_bg.anchor_bottom = 1.0
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)

	_panel = _make_rect(Color(0.055, 0.062, 0.075, 0.97), [-480.0, -264.0, 480.0, 288.0])
	_title_label = _make_label("系统面板 · 五页签", 22, Color(1.0, 0.92, 0.72), [-460.0, -254.0, 460.0, -222.0])
	_tab_buttons.clear()
	var tab_w: float = 180.0
	var gap: float = 10.0
	var start_x: float = -460.0
	for i in range(PrologueConfig.PANEL_TABS.size()):
		var b := Button.new()
		b.text = str(PrologueConfig.PANEL_TABS[i])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 16)
		if _ui_font != null:
			b.add_theme_font_override("font", _ui_font)
		_rect(b, start_x + float(i) * (tab_w + gap), -216.0, start_x + float(i) * (tab_w + gap) + tab_w, -180.0)
		b.pressed.connect(_on_tab_pressed.bind(i))
		add_child(b)
		_tab_buttons.append(b)
	_content_bg = _make_rect(Color(0.09, 0.10, 0.115, 0.96), [-460.0, -172.0, 460.0, 272.0])
	_content_label = _make_label("", 17, Color(0.92, 0.94, 0.96), [-440.0, -160.0, 440.0, 260.0], HORIZONTAL_ALIGNMENT_LEFT, true)
	_rule_borders.clear()
	_rule_cards.clear()
	_rule_texts.clear()
	for i in range(4):
		var y: float = -160.0 + float(i) * 104.0
		var border := _make_rect(Color(0.30, 0.33, 0.38, 0.9), [-440.0, y, 440.0, y + 96.0])
		var card := _make_rect(Color(0.11, 0.12, 0.14, 0.97), [-438.0, y + 2.0, 438.0, y + 94.0])
		var txt := _make_label("", 13, Color(0.94, 0.94, 0.92), [-426.0, y + 4.0, 426.0, y + 92.0], HORIZONTAL_ALIGNMENT_LEFT, true)
		_rule_borders.append(border)
		_rule_cards.append(card)
		_rule_texts.append(txt)

func setup(main_node: Node) -> void:
	main = main_node

func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	tab_index = 0
	if main != null and main.get("rulebook") != null:
		main.rulebook.visible = false
	_refresh()

func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	if main != null and main.get("rulebook") != null:
		main.rulebook.visible = bool(main.rulebook.is_open)

func set_tab(index: int) -> void:
	tab_index = clampi(index, 0, PrologueConfig.PANEL_TABS.size() - 1)
	_refresh()

func _on_tab_pressed(index: int) -> void:
	set_tab(index)

func _refresh() -> void:
	if _title_label == null:
		return
	for i in range(_tab_buttons.size()):
		_tab_buttons[i].modulate = Color(1.0, 0.90, 0.55) if i == tab_index else Color(0.78, 0.82, 0.86)
	var rule_mode: bool = tab_index == 4
	_content_label.visible = not rule_mode
	for i in range(_rule_borders.size()):
		_rule_borders[i].visible = rule_mode
		_rule_cards[i].visible = rule_mode
		_rule_texts[i].visible = rule_mode
	if rule_mode:
		_refresh_rules()
		return
	var lines: Array[String] = []
	match tab_index:
		0:
			lines = _build_attrs()
		1:
			lines = _build_tasks()
		2:
			lines = ["成就（占位）", "当前切片仅验证序章与选角，成就系统未开放。", "后续版本接入后再填充条目。"]
		3:
			lines = ["图鉴（占位）", "当前切片仅验证序章与选角，图鉴系统未开放。", "后续版本接入后再填充条目。"]
	_content_label.text = "\n".join(PackedStringArray(lines))

func _build_attrs() -> Array[String]:
	var pro = main.get("prologue") if main != null else null
	var sel = main.get("select_ui") if main != null else null
	var name_str: String = "未定"
	var gender_str: String = "未定"
	var school_str: String = "未定"
	var talent_str: String = "未选"
	var points_str: String = "未分配"
	var appearance_str: String = "占位"
	if sel != null:
		var raw_name: String = str(sel.call("name_text"))
		name_str = raw_name if raw_name != "" else "未定"
		gender_str = str(PrologueConfig.GENDERS[sel.gender_index])
		school_str = str(PrologueConfig.SCHOOLS[sel.school_index]["name"])
		var tn: Array[String] = []
		for tid in sel.talent_pick:
			tn.append(str(tid))
		talent_str = " / ".join(PackedStringArray(tn)) if not tn.is_empty() else "未选"
		var ps: Array[String] = []
		for a in PrologueConfig.ATTRIBUTES:
			ps.append("%s %d" % [str(a["name"]), int(sel.points.get(str(a["id"]), 0))])
		points_str = "  ".join(PackedStringArray(ps))
		appearance_str = str(PrologueConfig.APPEARANCE[sel.appearance_index]["name"])
	var out: Array[String] = [
		"属性境界（占位）",
		"名字：%s ｜ 性别：%s ｜ 流派：%s ｜ 天赋：%s" % [name_str, gender_str, school_str, talent_str],
		"出身：标准 ｜ 外貌：%s ｜ 境界：一酌初（占位）" % appearance_str,
		"生命 100 ｜ 灵力 0（占位）｜ 攻击 10 ｜ 防御 0 ｜ 速度 1.0 ｜ 暴击 0% ｜ 闪避 0%",
		"醉意 0 ｜ 清明 0 ｜ 复苏度 0/3",
		"初始分配：%s" % points_str,
		"上阵技能：占位 1 / 占位 2 / 占位 3（技能池未开放）",
		"本派大招：占位（%s，未开放）" % school_str,
	]
	if pro != null:
		out.append("序章阶段：%s ｜ 最小存档：%s" % [str(pro.call("phase_name")), "已有" if bool(pro.get("save_exists")) else "无"])
	return out

func _build_tasks() -> Array[String]:
	var pro = main.get("prologue") if main != null else null
	var task: String = str(pro.get("task_text")) if pro != null else "无"
	var badge: String = str(pro.get("task_badge")) if pro != null else "序章"
	var mainline: bool = bool(pro.get("mainline_started")) if pro != null else false
	var stuck_n: int = int(pro.get("stuck_hint_count")) if pro != null else 0
	return [
		"任务追踪（%s）" % badge,
		"当前：%s" % task,
		"主线已开启：%s" % ("是" if mainline else "否"),
		"菸劇方向提示次数：%d" % stuck_n,
		"其余任务分支占位，本切片不包含完整第一章。",
	]

func _refresh_rules() -> void:
	var rs = main.get("rule_system") if main != null else null
	var rb = main.get("rulebook") if main != null else null
	var yellow_ids: Array = rb.get("yellow_rule_ids") if rb != null else []
	var rules: Array = rs.get_rules() if rs != null else []
	for i in range(_rule_texts.size()):
		if i < rules.size():
			var r: Dictionary = rules[i]
			var rid: String = str(r.get("id", ""))
			var ann: String = str(r.get("annotation", "未验证"))
			var trig: int = int(r.get("trigger_count", 0))
			var ev: Array = r.get("evidence", [])
			var ev_text: String = "；".join(PackedStringArray(ev)) if not ev.is_empty() else "尚未收集"
			_rule_texts[i].text = "%s · %s ｜ 标注：%s ｜ 报应记录：%s\n%s\n出处：%s ｜ 首次出现位置：%s\n旁证：%s" % [
				rid,
				"已收录" if bool(r.get("collected", false)) else "尚未收录",
				ann,
				"已触发 %d 次" % trig if trig > 0 else "未触发",
				str(r.get("text", "")) if bool(r.get("collected", false)) else "尚未收录 · 出处未知",
				str(r.get("source", "")) if bool(r.get("collected", false)) else "未知",
				str(r.get("first_seen", "")) if bool(r.get("collected", false)) else "未知",
				ev_text,
			]
			_rule_borders[i].color = Color(0.98, 0.84, 0.28, 0.98) if yellow_ids.has(rid) else Color(0.30, 0.33, 0.38, 0.9)
			_rule_cards[i].color = Color(0.16, 0.14, 0.07, 0.96) if yellow_ids.has(rid) else Color(0.11, 0.12, 0.14, 0.97)
		else:
			_rule_texts[i].text = ""
