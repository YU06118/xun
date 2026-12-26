extends CanvasLayer

const GameConfig = preload("res://scripts/GameConfig.gd")

var is_open: bool = false
var selected_index: int = 0
var yellow_rule_ids: Array[String] = []
var flash_rule_id: String = ""
var flash_timer: float = 0.0
var rule_system_ref = null
var ui_font: Font = null

var dim_rect: ColorRect = null
var panel_rect: ColorRect = null
var title_label: Label = null
var subtitle_label: Label = null
var footer_label: Label = null
var yellow_label: Label = null
var card_borders: Array[ColorRect] = []
var card_bgs: Array[ColorRect] = []
var id_labels: Array[Label] = []
var annotation_labels: Array[Label] = []
var record_labels: Array[Label] = []
var text_labels: Array[Label] = []
var meta_labels: Array[Label] = []
var evidence_labels: Array[Label] = []

const CARD_TOP: float = 96.0
const CARD_H: float = 114.0
const CARD_GAP: float = 8.0
const CARD_X0: float = 92.0
const CARD_X1: float = 1188.0

func _ready() -> void:
	layer = 5
	visible = false
	ui_font = _build_cjk_font()
	_build_ui()
	refresh()

func _build_cjk_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei UI",
		"Microsoft YaHei",
		"SimHei",
		"SimSun",
		"Noto Sans CJK SC",
		"Source Han Sans SC",
		"DengXian",
		"sans-serif",
	])
	sf.allow_system_fallback = true
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return sf

func _set_rect(ctrl: Control, ol: float, ot: float, or_: float, ob: float) -> void:
	ctrl.anchor_left = 0.0
	ctrl.anchor_top = 0.0
	ctrl.anchor_right = 0.0
	ctrl.anchor_bottom = 0.0
	ctrl.offset_left = ol
	ctrl.offset_top = ot
	ctrl.offset_right = or_
	ctrl.offset_bottom = ob

func _make_rect(parent: Control, color: Color, rect: Array) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	_set_rect(r, rect[0], rect[1], rect[2], rect[3])
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

func _make_label(parent: Control, text: String, font_size: int, color: Color, rect: Array, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	_set_rect(l, rect[0], rect[1], rect[2], rect[3])
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ui_font != null:
		l.add_theme_font_override("font", ui_font)
	parent.add_child(l)
	return l

func _build_ui() -> void:
	var root := Control.new()
	root.name = "RulebookRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_set_rect(root, 0.0, 0.0, 1280.0, 720.0)

	dim_rect = _make_rect(root, Color(0.02, 0.02, 0.03, 0.80), [0.0, 0.0, 1280.0, 720.0])
	panel_rect = _make_rect(root, Color(0.06, 0.065, 0.075, 0.98), [72.0, 22.0, 1208.0, 698.0])
	title_label = _make_label(root, GameConfig.RULEBOOK_TITLE, 26, Color(1.0, 0.94, 0.78), [94.0, 32.0, 1186.0, 64.0])
	subtitle_label = _make_label(root, "", 14, Color(0.80, 0.84, 0.88), [94.0, 64.0, 1186.0, 88.0])
	footer_label = _make_label(root, GameConfig.RULEBOOK_KEYS_HINT, 14, Color(0.82, 0.88, 0.94), [94.0, 600.0, 1186.0, 630.0], HORIZONTAL_ALIGNMENT_CENTER)
	yellow_label = _make_label(root, "", 14, Color(0.98, 0.84, 0.32), [94.0, 634.0, 1186.0, 662.0], HORIZONTAL_ALIGNMENT_CENTER)

	card_borders.clear()
	card_bgs.clear()
	id_labels.clear()
	annotation_labels.clear()
	record_labels.clear()
	text_labels.clear()
	meta_labels.clear()
	evidence_labels.clear()
	for i in range(4):
		var y: float = CARD_TOP + float(i) * (CARD_H + CARD_GAP)
		var border := _make_rect(root, Color(0.28, 0.31, 0.36, 0.9), [CARD_X0 - 2.0, y - 2.0, CARD_X1 + 2.0, y + CARD_H + 2.0])
		var bg := _make_rect(root, Color(0.10, 0.105, 0.12, 0.95), [CARD_X0, y, CARD_X1, y + CARD_H])
		card_borders.append(border)
		card_bgs.append(bg)
		id_labels.append(_make_label(root, "", 17, Color(0.96, 0.94, 0.88), [CARD_X0 + 14.0, y + 4.0, 440.0, y + 28.0]))
		annotation_labels.append(_make_label(root, "", 15, Color(1.0, 0.88, 0.62), [600.0, y + 4.0, 870.0, y + 28.0], HORIZONTAL_ALIGNMENT_RIGHT))
		record_labels.append(_make_label(root, "", 13, Color(0.88, 0.72, 0.66), [876.0, y + 4.0, CARD_X1 - 14.0, y + 28.0], HORIZONTAL_ALIGNMENT_RIGHT))
		text_labels.append(_make_label(root, "", 18, Color(0.98, 0.96, 0.92), [CARD_X0 + 14.0, y + 28.0, CARD_X1 - 14.0, y + 58.0]))
		meta_labels.append(_make_label(root, "", 13, Color(0.72, 0.78, 0.84), [CARD_X0 + 14.0, y + 58.0, CARD_X1 - 14.0, y + 82.0]))
		evidence_labels.append(_make_label(root, "", 13, Color(0.86, 0.82, 0.68), [CARD_X0 + 14.0, y + 82.0, CARD_X1 - 14.0, y + 108.0]))

func bind_rule_system(rs) -> void:
	rule_system_ref = rs
	refresh()

func set_open(next_open: bool) -> void:
	is_open = next_open
	visible = next_open
	if next_open:
		selected_index = 0
		refresh()

func open() -> void:
	set_open(true)

func close() -> void:
	set_open(false)

func toggle() -> void:
	set_open(not is_open)

func reset_state() -> void:
	is_open = false
	visible = false
	selected_index = 0
	yellow_rule_ids.clear()
	flash_rule_id = ""
	flash_timer = 0.0
	if title_label != null:
		refresh()

func set_yellow_rules(ids: Array[String]) -> void:
	yellow_rule_ids = ids.duplicate()
	refresh()

func move_selection(delta: int) -> void:
	if rule_system_ref == null:
		return
	var n: int = rule_system_ref.get_rules().size()
	if n <= 0:
		return
	selected_index = (selected_index + delta + n) % n
	refresh()

func set_annotation_for_selected(annotation_index: int) -> bool:
	if rule_system_ref == null:
		return false
	var rules: Array = rule_system_ref.get_rules()
	if selected_index < 0 or selected_index >= rules.size():
		return false
	var rule_id: String = str(rules[selected_index].get("id", ""))
	var ok: bool = rule_system_ref.set_annotation_index(rule_id, annotation_index)
	refresh()
	return ok

func flash_rule(rule_id: String, duration: float = 0.8) -> void:
	flash_rule_id = rule_id
	flash_timer = maxf(duration, 0.05)
	refresh()

func tick(delta: float) -> void:
	if flash_timer > 0.0:
		flash_timer = maxf(0.0, flash_timer - delta)
		if flash_timer <= 0.0:
			flash_rule_id = ""
			refresh()

func is_rule_yellow(rule_id: String) -> bool:
	return yellow_rule_ids.has(rule_id)

func get_selected_rule_id() -> String:
	if rule_system_ref == null:
		return ""
	var rules: Array = rule_system_ref.get_rules()
	if selected_index < 0 or selected_index >= rules.size():
		return ""
	return str(rules[selected_index].get("id", ""))

func refresh() -> void:
	if title_label == null:
		return
	title_label.text = GameConfig.RULEBOOK_TITLE
	if rule_system_ref == null:
		subtitle_label.text = "尚未绑定规则数据"
		return
	var rules: Array = rule_system_ref.get_rules()
	var collected: int = 0
	for r in rules:
		if bool(r.get("collected", false)):
			collected += 1
	subtitle_label.text = "已收录 %d / %d ｜ %s" % [collected, rules.size(), GameConfig.RULEBOOK_NO_TRUTH_LABEL]
	var yellow_names: Array[String] = []
	for yid in yellow_rule_ids:
		yellow_names.append(yid)
	yellow_label.text = ("Boss 规则锁标黄：" + "、".join(yellow_names)) if not yellow_names.is_empty() else "Boss 规则锁：尚未标黄"
	for i in range(card_bgs.size()):
		if i >= rules.size():
			continue
		var r: Dictionary = rules[i]
		var rule_id: String = str(r.get("id", ""))
		var is_collected: bool = bool(r.get("collected", false))
		var is_selected: bool = i == selected_index
		var is_yellow: bool = yellow_rule_ids.has(rule_id)
		var is_flash: bool = flash_rule_id == rule_id and flash_timer > 0.0
		if is_collected:
			id_labels[i].text = "%s · 已收录" % rule_id
			text_labels[i].text = str(r.get("text", ""))
			meta_labels[i].text = "出处：%s ｜ 首次出现位置：%s" % [str(r.get("source", "")), str(r.get("first_seen", ""))]
			var ev: Array = r.get("evidence", [])
			var ev_texts: Array[String] = []
			for e in ev:
				ev_texts.append(str(e))
			evidence_labels[i].text = "旁证：" + "；".join(ev_texts)
			annotation_labels[i].text = "标注：" + str(r.get("annotation", GameConfig.RULEBOOK_ANNOTATIONS[0]))
			var trig: int = int(r.get("trigger_count", 0))
			record_labels[i].text = ("报应记录：已触发 %d 次" % trig) if trig > 0 else "报应记录：未触发"
			text_labels[i].add_theme_color_override("font_color", Color(0.98, 0.96, 0.92))
			annotation_labels[i].add_theme_color_override("font_color", Color(1.0, 0.88, 0.62))
		else:
			id_labels[i].text = "%s · 尚未收录" % rule_id
			text_labels[i].text = "尚未收录 · 出处未知"
			meta_labels[i].text = "出处：未知 ｜ 首次出现位置：未知"
			evidence_labels[i].text = "旁证：尚未收集"
			annotation_labels[i].text = "标注：未验证"
			record_labels[i].text = "报应记录：未触发"
			text_labels[i].add_theme_color_override("font_color", Color(0.55, 0.58, 0.62))
			annotation_labels[i].add_theme_color_override("font_color", Color(0.55, 0.58, 0.62))
		var border_color: Color = Color(0.28, 0.31, 0.36, 0.9)
		var bg_color: Color = Color(0.10, 0.105, 0.12, 0.95)
		if is_yellow:
			border_color = Color(0.98, 0.84, 0.28, 0.98)
			bg_color = Color(0.16, 0.14, 0.07, 0.96)
		if is_selected:
			bg_color = Color(0.13, 0.17, 0.21, 0.97) if not is_yellow else Color(0.20, 0.18, 0.08, 0.97)
			if not is_yellow and not is_flash:
				border_color = Color(0.45, 0.80, 0.95, 0.95)
		if is_flash:
			border_color = Color(1.0, 0.36, 0.30, 1.0)
			bg_color = Color(0.24, 0.09, 0.08, 0.97)
		card_borders[i].color = border_color
		card_bgs[i].color = bg_color

func get_hooks() -> Dictionary:
	return {
		"open": is_open,
		"visible": visible,
		"selected_index": selected_index,
		"selected_rule_id": get_selected_rule_id(),
		"yellow_rule_ids": yellow_rule_ids.duplicate(),
		"flash_rule_id": flash_rule_id,
		"flash_timer": flash_timer,
	}
