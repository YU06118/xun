extends CanvasLayer


const GameConfig = preload("res://scripts/GameConfig.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")

signal confirmed(payload: Dictionary)
signal opened()
signal closed()
signal cancelled()

var main = null
var player = null

var is_open: bool = false
var step: int = 0
var gender_index: int = 0
var name_index: int = 0
var custom_name: String = PrologueConfig.NAME_CUSTOM_DEFAULT
var origin_index: int = 0
var school_index: int = 0
var talent_pick: Array[String] = []
var appearance_index: int = 0
var points: Dictionary = {}
var confirmed_flag: bool = false
var confirm_count: int = 0
var reselect_count: int = 0
var cancel_count: int = 0
var last_confirm_result: Dictionary = {}
var last_status: String = ""

var _bg: ColorRect
var _panel: ColorRect
var _title_label: Label
var _step_label: Label
var _content: VBoxContainer
var _status_label: Label
var _hint_label: Label
var _name_edit: LineEdit
var _popup: Control
var _popup_title: Label
var _btn_prev: Button
var _btn_reset: Button
var _btn_cancel: Button
var _btn_next: Button
var _content_buttons: Dictionary = {}
var _footer_buttons: Dictionary = {}
var _ui_font: Font

func _ready() -> void:
	layer = 8
	visible = false
	_ui_font = _build_cjk_font()
	_build_ui()
	reset_all()
	visible = false

func setup(main_node, player_node) -> void:
	main = main_node
	player = player_node

func _build_cjk_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "SimSun",
		"Noto Sans CJK SC", "Source Han Sans SC", "DengXian", "sans-serif",
	])
	sf.allow_system_fallback = true
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return sf

func _apply_font(ctrl: Control, size: int) -> void:
	if _ui_font != null:
		ctrl.add_theme_font_override("font", _ui_font)
	ctrl.add_theme_font_size_override("font_size", size)

func _rect(ctrl: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> void:
	ctrl.anchor_left = al
	ctrl.anchor_top = at
	ctrl.anchor_right = ar
	ctrl.anchor_bottom = ab
	ctrl.offset_left = ol
	ctrl.offset_top = ot
	ctrl.offset_right = or_
	ctrl.offset_bottom = ob

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.02, 0.025, 0.035, 0.84)
	_rect(_bg, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)

	_panel = ColorRect.new()
	_panel.color = Color(0.055, 0.065, 0.080, 0.97)
	_rect(_panel, 0.5, 0.5, 0.5, 0.5, -500.0, -320.0, 500.0, 320.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	_title_label = Label.new()
	_title_label.text = PrologueConfig.SELECT_PANEL_TITLE
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
	_rect(_title_label, 0.5, 0.5, 0.5, 0.5, -470.0, -306.0, 200.0, -266.0)
	_apply_font(_title_label, 26)
	add_child(_title_label)

	_step_label = Label.new()
	_step_label.text = ""
	_step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_step_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_step_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	_rect(_step_label, 0.5, 0.5, 0.5, 0.5, 180.0, -300.0, 470.0, -272.0)
	_apply_font(_step_label, 17)
	add_child(_step_label)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 6)
	_content.mouse_filter = Control.MOUSE_FILTER_PASS
	_rect(_content, 0.5, 0.5, 0.5, 0.5, -470.0, -252.0, 470.0, 170.0)
	add_child(_content)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.62))
	_rect(_status_label, 0.5, 0.5, 0.5, 0.5, -470.0, 176.0, 470.0, 206.0)
	_apply_font(_status_label, 16)
	add_child(_status_label)

	_hint_label = Label.new()
	_hint_label.text = PrologueConfig.SELECT_PANEL_HINT
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_color_override("font_color", Color(0.72, 0.78, 0.84))
	_rect(_hint_label, 0.5, 0.5, 0.5, 0.5, -470.0, 212.0, 470.0, 240.0)
	_apply_font(_hint_label, 14)
	add_child(_hint_label)

	_btn_prev = _mk_button(PrologueConfig.SELECT_PREV_TEXT, "prev", _on_prev_pressed)
	_rect(_btn_prev, 0.5, 0.5, 0.5, 0.5, -470.0, 250.0, -330.0, 292.0)
	add_child(_btn_prev)
	_footer_buttons["prev"] = _btn_prev

	_btn_reset = _mk_button(PrologueConfig.SELECT_RESET_TEXT, "reset", _on_reset_pressed)
	_rect(_btn_reset, 0.5, 0.5, 0.5, 0.5, -318.0, 250.0, -178.0, 292.0)
	add_child(_btn_reset)
	_footer_buttons["reset"] = _btn_reset

	_btn_cancel = _mk_button(PrologueConfig.SELECT_CANCEL_EXIT, "cancel", _on_cancel_pressed)
	_rect(_btn_cancel, 0.5, 0.5, 0.5, 0.5, 300.0, 250.0, 470.0, 292.0)
	add_child(_btn_cancel)
	_footer_buttons["cancel"] = _btn_cancel

	_btn_next = _mk_button(PrologueConfig.SELECT_NEXT_TEXT, "next", _on_next_pressed)
	_rect(_btn_next, 0.5, 0.5, 0.5, 0.5, 120.0, 250.0, 288.0, 292.0)
	add_child(_btn_next)
	_footer_buttons["next"] = _btn_next

	_build_popup()

func _build_popup() -> void:
	_popup = Control.new()
	_popup.name = "CancelPopup"
	_rect(_popup, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup.visible = false
	add_child(_popup)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.62)
	_rect(dim, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup.add_child(dim)

	var box := ColorRect.new()
	box.color = Color(0.06, 0.07, 0.09, 0.98)
	_rect(box, 0.5, 0.5, 0.5, 0.5, -300.0, -120.0, 300.0, 120.0)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup.add_child(box)

	_popup_title = Label.new()
	_popup_title.text = PrologueConfig.SELECT_CANCEL_TEXT
	_popup_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_popup_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.76))
	_rect(_popup_title, 0.5, 0.5, 0.5, 0.5, -280.0, -104.0, 280.0, -62.0)
	_apply_font(_popup_title, 24)
	_popup.add_child(_popup_title)

	var sub := Label.new()
	sub.text = PrologueConfig.SELECT_CANCEL_SUB
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", Color(0.84, 0.88, 0.92))
	_rect(sub, 0.5, 0.5, 0.5, 0.5, -280.0, -58.0, 280.0, -8.0)
	_apply_font(sub, 16)
	_popup.add_child(sub)

	var stay := _mk_button(PrologueConfig.SELECT_CANCEL_STAY, "popup_stay", _on_popup_stay)
	_rect(stay, 0.5, 0.5, 0.5, 0.5, -250.0, 30.0, -30.0, 74.0)
	_popup.add_child(stay)
	_footer_buttons["popup_stay"] = stay

	var quit_btn := _mk_button(PrologueConfig.SELECT_CANCEL_EXIT, "popup_exit", _on_popup_exit)
	_rect(quit_btn, 0.5, 0.5, 0.5, 0.5, 30.0, 30.0, 250.0, 74.0)
	_popup.add_child(quit_btn)
	_footer_buttons["popup_exit"] = quit_btn

func _mk_button(text: String, id: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.custom_minimum_size = Vector2(0.0, 36.0)
	b.add_theme_color_override("font_color", Color(0.93, 0.95, 0.97))
	_apply_font(b, 16)
	b.pressed.connect(cb)
	b.set_meta("btn_id", id)
	_content_buttons[id] = b
	return b

func _mk_inline_button(text: String, id: String, cb: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.custom_minimum_size = Vector2(min_w, 34.0)
	b.add_theme_color_override("font_color", Color(0.93, 0.95, 0.97))
	_apply_font(b, 15)
	b.pressed.connect(cb)
	b.set_meta("btn_id", id)
	_content_buttons[id] = b
	return b

func _row(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	return h

func _text(text: String, size: int, color: Color = Color(0.90, 0.93, 0.96)) -> Label:
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	_apply_font(l, size)
	return l

func _spacer() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(12.0, 1.0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	confirmed_flag = false
	if _popup != null:
		_popup.visible = false
	last_status = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	step = clampi(step, 0, PrologueConfig.SELECT_STEP_COUNT - 1)
	_rebuild()
	opened.emit()

func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	if _popup != null:
		_popup.visible = false
	if _name_edit != null:
		_name_edit.release_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()

func cancel() -> void:
	if not is_open:
		return
	cancel_count += 1
	last_status = PrologueConfig.SELECT_CANCELLED_TEXT
	cancelled.emit()
	close()

func reset_all() -> void:
	step = 0
	gender_index = 0
	name_index = 0
	custom_name = PrologueConfig.NAME_CUSTOM_DEFAULT
	origin_index = 0
	school_index = 0
	talent_pick.clear()
	appearance_index = 0
	points.clear()
	for a in PrologueConfig.ATTRIBUTES:
		points[str(a["id"])] = 0
	confirmed_flag = false
	last_status = ""
	last_confirm_result = {}
	if _popup != null:
		_popup.visible = false
	if _name_edit != null:
		_name_edit.text = ""
		_name_edit.visible = false
	if _content != null:
		_rebuild()

func reselect_all() -> void:
	reselect_count += 1
	reset_all()
	last_status = PrologueConfig.SELECT_RESELECT_TEXT
	_rebuild()

func name_text() -> String:
	if PrologueConfig.NAME_CUSTOM_ENABLED and name_index == PrologueConfig.NAME_CUSTOM_INDEX:
		return custom_name.strip_edges()
	var idx: int = clampi(name_index, 0, PrologueConfig.NAME_PRESETS.size() - 1)
	return str(PrologueConfig.NAME_PRESETS[idx])

func point_sum() -> int:
	var total: int = 0
	for k in points.keys():
		total += int(points[k])
	return total

func remaining_points() -> int:
	return PrologueConfig.POINT_TOTAL - point_sum()

func talent_picked(id: String) -> bool:
	return talent_pick.has(id)

func step_name() -> String:
	return str(PrologueConfig.SELECT_STEPS[clampi(step, 0, PrologueConfig.SELECT_STEP_COUNT - 1)])

func next_block_reason() -> String:
	match step:
		0:
			if name_text() == "":
				return PrologueConfig.SELECT_STEP_NEED_NAME
		1:
			return ""
		2:
			if talent_pick.size() != PrologueConfig.TALENT_PICK_COUNT:
				return PrologueConfig.SELECT_STEP_NEED_TALENTS
		3:
			if remaining_points() != 0:
				return PrologueConfig.SELECT_STEP_NEED_POINTS
		4:
			if talent_pick.size() != PrologueConfig.TALENT_PICK_COUNT:
				return PrologueConfig.SELECT_BLOCK_TALENTS
			if remaining_points() != 0:
				return PrologueConfig.SELECT_BLOCK_POINTS
			if name_text() == "":
				return PrologueConfig.SELECT_BLOCK_NAME
	return ""

func can_next() -> bool:
	return next_block_reason() == ""

func can_confirm() -> bool:
	return talent_pick.size() == PrologueConfig.TALENT_PICK_COUNT \
		and remaining_points() == 0 \
		and name_text() != "" \
		and bool(PrologueConfig.ORIGINS[origin_index].get("selectable", true))

func next_step() -> bool:
	if not can_next():
		last_status = next_block_reason()
		_refresh_footer()
		return false
	if step >= PrologueConfig.SELECT_STEP_COUNT - 1:
		return bool(try_confirm().get("ok", false))
	step += 1
	last_status = ""
	_rebuild()
	return true

func prev_step() -> bool:
	if step <= 0:
		return false
	step -= 1
	last_status = PrologueConfig.SELECT_BACK_TEXT
	_rebuild()
	return true

func try_confirm() -> Dictionary:
	if not can_confirm():
		var reason: String = PrologueConfig.SELECT_BLOCK_NAME
		if talent_pick.size() != PrologueConfig.TALENT_PICK_COUNT:
			reason = PrologueConfig.SELECT_BLOCK_TALENTS
		elif remaining_points() != 0:
			reason = PrologueConfig.SELECT_BLOCK_POINTS
		last_status = "不可确认：" + reason
		last_confirm_result = {"ok": false, "reason": reason}
		_refresh_footer()
		return last_confirm_result
	var payload: Dictionary = build_payload()
	confirmed_flag = true
	confirm_count += 1
	last_status = ""
	last_confirm_result = {"ok": true, "payload": payload}
	confirmed.emit(payload)
	close()
	return last_confirm_result

func set_gender(i: int) -> void:
	gender_index = posmod(i, PrologueConfig.GENDERS.size())
	_rebuild()

func set_name_index(i: int) -> void:
	name_index = clampi(i, 0, PrologueConfig.NAME_PRESETS.size() - 1)
	custom_name = ""
	if _name_edit != null:
		_name_edit.text = ""
	_rebuild()

func set_custom_name(text: String) -> void:
	if not PrologueConfig.NAME_CUSTOM_ENABLED:
		return
	custom_name = text
	name_index = PrologueConfig.NAME_CUSTOM_INDEX
	if _name_edit != null and _name_edit.text != text:
		_name_edit.text = text
	_sync_name_edit()
	_refresh_footer()

func random_name() -> void:
	if not PrologueConfig.NAME_RANDOM_ENABLED:
		return
	var pool: Array = PrologueConfig.NAME_RANDOM_POOL
	var pick: String = str(pool[randi() % pool.size()])
	custom_name = pick
	name_index = PrologueConfig.NAME_CUSTOM_INDEX
	last_status = "随机起名：" + pick
	_rebuild()

func set_origin(i: int) -> void:
	var idx: int = clampi(i, 0, PrologueConfig.ORIGINS.size() - 1)
	if not bool(PrologueConfig.ORIGINS[idx].get("selectable", true)):
		last_status = "该出身灰显未开放：" + str(PrologueConfig.ORIGINS[idx]["name"])
		_rebuild()
		return
	origin_index = idx
	_rebuild()

func set_school(i: int) -> void:
	school_index = posmod(i, PrologueConfig.SCHOOLS.size())
	_rebuild()

func set_appearance(i: int) -> void:
	appearance_index = posmod(i, PrologueConfig.APPEARANCE.size())
	_rebuild()

func toggle_talent(idx: int) -> void:
	var i: int = clampi(idx, 0, PrologueConfig.TALENTS.size() - 1)
	var tid: String = str(PrologueConfig.TALENTS[i]["id"])
	if talent_pick.has(tid):
		talent_pick.erase(tid)
		last_status = "取消天赋：" + str(PrologueConfig.TALENTS[i]["name"])
	elif talent_pick.size() >= PrologueConfig.TALENT_PICK_COUNT:
		last_status = "天赋最多选 %d 项，先取消一个" % PrologueConfig.TALENT_PICK_COUNT
	else:
		talent_pick.append(tid)
		last_status = "已选天赋：" + str(PrologueConfig.TALENTS[i]["name"])
	_rebuild()

func add_point(attr_id: String) -> void:
	if remaining_points() <= 0:
		last_status = "已分配满 %d 点" % PrologueConfig.POINT_TOTAL
		_rebuild()
		return
	var found: bool = false
	for a in PrologueConfig.ATTRIBUTES:
		if str(a["id"]) == attr_id:
			found = true
	if not found:
		return
	points[attr_id] = int(points.get(attr_id, 0)) + 1
	last_status = "加点 %s +1，剩余 %d" % [_attr_name(attr_id), remaining_points()]
	_rebuild()

func remove_point(attr_id: String) -> void:
	if int(points.get(attr_id, 0)) <= 0:
		last_status = "该属性没有可扣的点"
		_rebuild()
		return
	points[attr_id] = int(points.get(attr_id, 0)) - 1
	last_status = "加点 %s -1，剩余 %d" % [_attr_name(attr_id), remaining_points()]
	_rebuild()

func reset_points() -> void:
	for a in PrologueConfig.ATTRIBUTES:
		points[str(a["id"])] = 0
	last_status = "已重置本步加点"
	_rebuild()

func _attr_name(attr_id: String) -> String:
	for a in PrologueConfig.ATTRIBUTES:
		if str(a["id"]) == attr_id:
			return str(a["name"])
	return attr_id

func handle_key(ke: InputEventKey) -> bool:
	if not is_open:
		return false
	if ke == null or not ke.pressed or ke.echo:
		return true
	if ke.keycode == KEY_ESCAPE:
		_on_esc()
		return true
	return true

func _on_esc() -> void:
	if _popup != null and _popup.visible:
		_popup.visible = false
		last_status = ""
		_refresh_footer()
		return
	if step > 0:
		prev_step()
		return
	if _popup != null:
		_popup.visible = true
		last_status = PrologueConfig.SELECT_POPUP_OPEN_TEXT
		_refresh_footer()

func _on_next_pressed() -> void:
	next_step()

func _on_prev_pressed() -> void:
	if step > 0:
		prev_step()
	else:
		_on_esc()

func _on_reset_pressed() -> void:
	reselect_all()

func _on_cancel_pressed() -> void:
	if _popup != null:
		_popup.visible = true
		last_status = PrologueConfig.SELECT_POPUP_OPEN_TEXT

func _on_popup_stay() -> void:
	if _popup != null:
		_popup.visible = false
	last_status = ""
	_refresh_footer()

func _on_popup_exit() -> void:
	if _popup != null:
		_popup.visible = false
	cancel()

func _on_name_text_changed(text: String) -> void:
	custom_name = text
	name_index = PrologueConfig.NAME_CUSTOM_INDEX
	last_status = "名字：" + text
	_refresh_footer()

func _on_name_focus_entered() -> void:
	if name_index != PrologueConfig.NAME_CUSTOM_INDEX:
		name_index = PrologueConfig.NAME_CUSTOM_INDEX
		last_status = "自定义名字（输入后点下一步）"
		_refresh_footer()

func _on_name_submitted(_text: String) -> void:
	if _name_edit != null:
		_name_edit.release_focus()
	last_status = "名字已记录：" + name_text()
	_refresh_footer()

func _rebuild() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		c.visible = false
		c.queue_free()
	_content_buttons.clear()
	_name_edit = null
	if _step_label != null:
		_step_label.text = PrologueConfig.SELECT_STEP_FORMAT % [step + 1, PrologueConfig.SELECT_STEP_COUNT, step_name()]
	match step:
		0:
			_build_step_identity()
		1:
			_build_step_school()
		2:
			_build_step_talents()
		3:
			_build_step_points()
		4:
			_build_step_summary()
	if last_status == "":
		last_status = next_block_reason()
	if _status_label != null:
		_status_label.text = last_status
	_refresh_footer()
	_sync_name_edit()

func _sync_name_edit() -> void:
	if _name_edit == null:
		return
	_name_edit.visible = (step == 0)
	if _name_edit.visible and _name_edit.text != custom_name:
		_name_edit.text = custom_name

func _style_selected(b: Button, selected: bool) -> void:
	if selected:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.86, 0.66, 0.26, 0.28)
		sb.border_color = Color(1.0, 0.84, 0.42, 0.95)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_color_override("font_color", PrologueConfig.MARK_HIGHLIGHT_COLOR)
	else:
		b.remove_theme_stylebox_override("normal")
		b.add_theme_color_override("font_color", Color(0.93, 0.95, 0.97))

func _on_custom_name_pressed() -> void:
	set_name_index(PrologueConfig.NAME_CUSTOM_INDEX)
	if _name_edit != null:
		_name_edit.grab_focus()

func _current_name_display() -> String:
	var n: String = name_text()
	if n == "":
		return "（待输入）"
	return n

func _refresh_footer() -> void:
	if _btn_prev != null:
		_btn_prev.disabled = step <= 0
	if _btn_next != null:
		_btn_next.text = PrologueConfig.SELECT_CONFIRM_TEXT if step >= PrologueConfig.SELECT_STEP_COUNT - 1 else PrologueConfig.SELECT_NEXT_TEXT
		_btn_next.disabled = not can_next()
	if _status_label != null:
		_status_label.text = last_status if last_status != "" else next_block_reason()

func _build_step_identity() -> void:
	var gender_row := _row()
	gender_row.add_child(_text("性别", 17))
	for i in range(PrologueConfig.GENDERS.size()):
		var b := _mk_inline_button(str(PrologueConfig.GENDERS[i]), "gender_%d" % i, func(): set_gender(i), 108.0)
		b.add_theme_color_override("font_color", PrologueConfig.MARK_HIGHLIGHT_COLOR if gender_index == i else Color(0.93, 0.95, 0.97))
		gender_row.add_child(b)
	_content.add_child(gender_row)
	_content.add_child(_text("名字（v1.16 附录 A 五名预设，点按钮选）", 16))
	var name_row := _row()
	for i in range(PrologueConfig.NAME_PRESETS.size()):
		var b := _mk_inline_button(str(PrologueConfig.NAME_PRESETS[i]), "name_%d" % i, func(): set_name_index(i), 96.0)
		_style_selected(b, name_index == i)
		name_row.add_child(b)
	_content.add_child(name_row)
	_content.add_child(_text("当前名字：%s%s" % [_current_name_display(), " · 待选" if not confirmed_flag else ""], 15, Color(0.98, 0.86, 0.52)))
	_content.add_child(_text("名单来源：v1.16 附录 A 原文五名预设；男女名单规则待作者确认。自定义/随机名已关闭。", 14, Color(0.72, 0.78, 0.84)))
	_content.add_child(_text("出身（灰显项未开放）", 16))
	var origin_row := _row()
	for i in range(PrologueConfig.ORIGINS.size()):
		var o: Dictionary = PrologueConfig.ORIGINS[i]
		var label_text: String = str(o["name"])
		if not bool(o.get("selectable", true)):
			label_text += "（未开放）"
		var b := _mk_inline_button(label_text, "origin_%d" % i, func(): set_origin(i), 210.0)
		b.disabled = not bool(o.get("selectable", true))
		if origin_index == i:
			b.add_theme_color_override("font_color", PrologueConfig.MARK_HIGHLIGHT_COLOR)
		origin_row.add_child(b)
	_content.add_child(origin_row)

func _build_step_school() -> void:
	_content.add_child(_text("初始流派（四选一，点卡片）", 17))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	for i in range(PrologueConfig.SCHOOLS.size()):
		var s: Dictionary = PrologueConfig.SCHOOLS[i]
		var b := _mk_inline_button("%s\n%s" % [str(s["name"]), str(s["desc"])], "school_%d" % i, func(): set_school(i), 430.0)
		b.custom_minimum_size = Vector2(430.0, 66.0)
		if school_index == i:
			b.add_theme_color_override("font_color", PrologueConfig.MARK_HIGHLIGHT_COLOR)
		grid.add_child(b)
	_content.add_child(grid)
	_content.add_child(_text("衣衫 / 外貌（颜色块，仅换色与体型，不改碰撞）", 17))
	var look_row := _row()
	for i in range(PrologueConfig.APPEARANCE.size()):
		var a: Dictionary = PrologueConfig.APPEARANCE[i]
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 6)
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		var swatch := ColorRect.new()
		swatch.color = a["color"]
		swatch.custom_minimum_size = Vector2(18.0, 18.0)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(swatch)
		var b := _mk_inline_button(str(a["name"]), "look_%d" % i, func(): set_appearance(i), 120.0)
		if appearance_index == i:
			b.add_theme_color_override("font_color", PrologueConfig.MARK_HIGHLIGHT_COLOR)
		cell.add_child(b)
		look_row.add_child(cell)
	_content.add_child(look_row)

func _build_step_talents() -> void:
	_content.add_child(_text("天赋 10 选 3（已选 %d/3，点卡片切换）" % talent_pick.size(), 17))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	for i in range(PrologueConfig.TALENTS.size()):
		var t: Dictionary = PrologueConfig.TALENTS[i]
		var picked: bool = talent_pick.has(str(t["id"]))
		var label_text: String = ("✓ " if picked else "") + str(t["name"]) + "\n" + str(t["desc"])
		var b := _mk_inline_button(label_text, "talent_%d" % i, func(): toggle_talent(i), 170.0)
		b.custom_minimum_size = Vector2(170.0, 58.0)
		b.add_theme_font_size_override("font_size", 14)
		if picked:
			b.add_theme_color_override("font_color", PrologueConfig.MARK_HIGHLIGHT_COLOR)
		grid.add_child(b)
	_content.add_child(grid)

func _build_step_points() -> void:
	_content.add_child(_text("初始加点（剩余 %d / %d，点 + / - 分配）" % [remaining_points(), PrologueConfig.POINT_TOTAL], 16))
	for a in PrologueConfig.ATTRIBUTES:
		var aid: String = str(a["id"])
		var row := _row(4)
		var name_label := _text(str(a["name"]), 15)
		name_label.custom_minimum_size = Vector2(60.0, 28.0)
		row.add_child(name_label)
		var minus := _mk_inline_button("-", "minus_%s" % aid, func(): remove_point(aid), 36.0)
		minus.custom_minimum_size = Vector2(36.0, 28.0)
		minus.add_theme_font_size_override("font_size", 14)
		row.add_child(minus)
		var value_label := _text("%d" % int(points.get(aid, 0)), 16, PrologueConfig.MARK_HIGHLIGHT_COLOR)
		value_label.custom_minimum_size = Vector2(30.0, 28.0)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(value_label)
		var plus := _mk_inline_button("+", "plus_%s" % aid, func(): add_point(aid), 36.0)
		plus.custom_minimum_size = Vector2(36.0, 28.0)
		plus.add_theme_font_size_override("font_size", 14)
		row.add_child(plus)
		row.add_child(_text(str(a["per"]), 13, Color(0.74, 0.80, 0.86)))
		_content.add_child(row)
	var reset_row := _row()
	var rb := _mk_inline_button(PrologueConfig.SELECT_POINTS_RESET_TEXT, "points_reset", func(): reset_points(), 180.0)
	rb.custom_minimum_size = Vector2(180.0, 30.0)
	reset_row.add_child(rb)
	_content.add_child(reset_row)

func _build_step_summary() -> void:
	var picked_names: Array[String] = []
	for id in talent_pick:
		for t in PrologueConfig.TALENTS:
			if str(t["id"]) == id:
				picked_names.append(str(t["name"]))
	var point_parts: Array[String] = []
	for a in PrologueConfig.ATTRIBUTES:
		point_parts.append("%s %d" % [str(a["name"]), int(points.get(str(a["id"]), 0))])
	var school: Dictionary = PrologueConfig.SCHOOLS[school_index]
	var look: Dictionary = PrologueConfig.APPEARANCE[appearance_index]
	var text: String = "请确认：\n"
	text += "性别：%s　名字：%s　出身：%s\n" % [str(PrologueConfig.GENDERS[gender_index]), name_text(), str(PrologueConfig.ORIGINS[origin_index]["name"])]
	text += "流派：%s（%s）\n" % [str(school["name"]), str(school["desc"])]
	text += "衣衫：%s（体型 %.2f）\n" % [str(look["name"]), float(look["body_scale"])]
	text += "天赋（%d/3）：%s\n" % [talent_pick.size(), " / ".join(PackedStringArray(picked_names))]
	text += "加点（剩余 %d）：%s" % [remaining_points(), "　".join(PackedStringArray(point_parts))]
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	l.custom_minimum_size = Vector2(920.0, 260.0)
	_apply_font(l, 17)
	_content.add_child(l)

func build_payload() -> Dictionary:
	var school: Dictionary = PrologueConfig.SCHOOLS[school_index]
	var origin: Dictionary = PrologueConfig.ORIGINS[origin_index]
	var appearance: Dictionary = PrologueConfig.APPEARANCE[appearance_index]
	return {
		"gender": str(PrologueConfig.GENDERS[gender_index]),
		"name": name_text(),
		"name_index": name_index,
		"origin": str(origin["name"]),
		"origin_id": str(origin["id"]),
		"school": str(school["name"]),
		"school_id": str(school["id"]),
		"school_color": [school["color"].r, school["color"].g, school["color"].b, school["color"].a],
		"talents": talent_pick.duplicate(),
		"points": points.duplicate(true),
		"appearance": str(appearance["name"]),
		"appearance_id": str(appearance["id"]),
		"appearance_color": [appearance["color"].r, appearance["color"].g, appearance["color"].b, appearance["color"].a],
		"body_scale": float(appearance["body_scale"]),
		"bonuses": compute_bonuses(),
	}

func compute_bonuses() -> Dictionary:
	var b: Dictionary = {
		"attack_mult": 0.0, "attack_cd_mult": 1.0, "damage_taken_mult": 1.0,
		"speed_mult": 1.0, "hp_mult": 0.0, "hp_flat": 0, "mp_flat": 0,
		"crit_bonus": 0.0, "dodge_bonus": 0.0, "tipsy_gain_mult": 1.0,
		"liquor_capacity": 0.0, "drunk_attack_bonus": 0.0, "stunned_damage_bonus": 0.0,
	}
	var school: Dictionary = PrologueConfig.SCHOOLS[school_index]
	_merge_mods(b, school.get("mods", {}))
	for tid in talent_pick:
		for t in PrologueConfig.TALENTS:
			if str(t["id"]) != tid:
				continue
			var effect: String = str(t["effect"])
			var value: float = float(t["value"])
			match effect:
				"attack_mult":
					b["attack_mult"] = float(b["attack_mult"]) + value
				"attack_cd_mult":
					b["attack_cd_mult"] = float(b["attack_cd_mult"]) * value
				"damage_taken_mult":
					b["damage_taken_mult"] = float(b["damage_taken_mult"]) * value
				"hp_mult":
					b["hp_mult"] = float(b["hp_mult"]) + value
				"crit_bonus":
					b["crit_bonus"] = float(b["crit_bonus"]) + value
				"dodge_bonus":
					b["dodge_bonus"] = float(b["dodge_bonus"]) + value
				"liquor_capacity":
					b["liquor_capacity"] = float(b["liquor_capacity"]) + value
				"tipsy_gain_mult":
					b["tipsy_gain_mult"] = float(b["tipsy_gain_mult"]) * value
				"drunk_attack_bonus":
					b["drunk_attack_bonus"] = value
				"stunned_damage_bonus":
					b["stunned_damage_bonus"] = value
	for attr in PrologueConfig.ATTRIBUTES:
		var aid: String = str(attr["id"])
		var n: int = int(points.get(aid, 0))
		if n <= 0:
			continue
		if attr.has("hp_flat"):
			b["hp_flat"] = int(b["hp_flat"]) + int(attr["hp_flat"]) * n
		if attr.has("mp_flat"):
			b["mp_flat"] = int(b["mp_flat"]) + int(attr["mp_flat"]) * n
		if attr.has("attack_mult"):
			b["attack_mult"] = float(b["attack_mult"]) + float(attr["attack_mult"]) * float(n)
		if attr.has("damage_taken_mult"):
			b["damage_taken_mult"] = float(b["damage_taken_mult"]) * (1.0 + float(attr["damage_taken_mult"]) * float(n))
		if attr.has("speed_mult"):
			b["speed_mult"] = float(b["speed_mult"]) * (1.0 + float(attr["speed_mult"]) * float(n))
		if attr.has("crit_bonus"):
			b["crit_bonus"] = float(b["crit_bonus"]) + float(attr["crit_bonus"]) * float(n)
		if attr.has("dodge_bonus"):
			b["dodge_bonus"] = float(b["dodge_bonus"]) + float(attr["dodge_bonus"]) * float(n)
	for k in b.keys():
		if typeof(b[k]) == TYPE_FLOAT:
			b[k] = snappedf(float(b[k]), 0.0001)
	return b

func _merge_mods(b: Dictionary, mods: Dictionary) -> void:
	for k in mods.keys():
		var v: float = float(mods[k])
		match str(k):
			"attack_mult", "crit_bonus", "dodge_bonus", "hp_flat", "liquor_capacity":
				b[k] = float(b.get(k, 0.0)) + v
			"attack_cd_mult", "damage_taken_mult", "speed_mult", "tipsy_gain_mult":
				b[k] = float(b.get(k, 1.0)) * v
			_:
				b[k] = v

func debug_fill_default() -> bool:
	gender_index = clampi(gender_index, 0, PrologueConfig.GENDERS.size() - 1)
	if name_index < 0 or name_index >= PrologueConfig.NAME_PRESETS.size():
		name_index = 0
	custom_name = ""
	school_index = clampi(school_index, 0, PrologueConfig.SCHOOLS.size() - 1)
	appearance_index = clampi(appearance_index, 0, PrologueConfig.APPEARANCE.size() - 1)
	talent_pick.assign(["power", "swift", "ironbone"])
	points.clear()
	for a in PrologueConfig.ATTRIBUTES:
		points[str(a["id"])] = 0
	points["hp"] = 4
	points["atk"] = 3
	points["spd"] = 3
	last_status = ""
	_rebuild()
	return can_confirm()

func debug_press(id: String) -> bool:
	if _footer_buttons.has(id):
		(_footer_buttons[id] as Button).pressed.emit()
		return true
	if _content_buttons.has(id):
		(_content_buttons[id] as Button).pressed.emit()
		return true
	return false

func get_hooks() -> Dictionary:
	var ids: Array = []
	for k in _content_buttons.keys():
		ids.append("content:" + str(k))
	for k in _footer_buttons.keys():
		ids.append("footer:" + str(k))
	return {
		"is_open": is_open,
		"step": step,
		"step_name": step_name(),
		"step_count": PrologueConfig.SELECT_STEP_COUNT,
		"step_labels": PrologueConfig.SELECT_STEPS.duplicate(),
		"mouse_only": PrologueConfig.SELECT_MOUSE_ONLY,
		"gender": str(PrologueConfig.GENDERS[gender_index]),
		"gender_index": gender_index,
		"name_gender_split": PrologueConfig.NAME_GENDER_SPLIT,
		"name_presets": PrologueConfig.NAME_PRESETS.duplicate(),
		"name_random_pool": PrologueConfig.NAME_RANDOM_POOL.duplicate(),
		"name_custom_enabled": PrologueConfig.NAME_CUSTOM_ENABLED,
		"name_random_enabled": PrologueConfig.NAME_RANDOM_ENABLED,
		"male_presets": [],
		"female_presets": [],
		"name_list_shared": true,
		"name_list_source": "appendix_a_single_row",
		"name_source_file": PrologueConfig.NAME_SOURCE_FILE,
		"name_source_lines": PrologueConfig.NAME_SOURCE_LINES,
		"name_appendix_raw": PrologueConfig.NAME_APPENDIX_RAW,
		"name_gender_rule_status": PrologueConfig.NAME_RULE_STATUS,
		"current_gender_name_list": PrologueConfig.NAME_PRESETS.duplicate(),
		"name": name_text(),
		"selected_name": name_text(),
		"selected_gender": str(PrologueConfig.GENDERS[gender_index]),
		"name_index": name_index,
		"custom_name": custom_name,
		"origin": str(PrologueConfig.ORIGINS[origin_index]["name"]),
		"origin_index": origin_index,
		"origin_locked": _locked_origins(),
		"school": str(PrologueConfig.SCHOOLS[school_index]["name"]),
		"school_id": str(PrologueConfig.SCHOOLS[school_index]["id"]),
		"school_index": school_index,
		"talents": talent_pick.duplicate(),
		"talent_count": talent_pick.size(),
		"talent_required": PrologueConfig.TALENT_PICK_COUNT,
		"points": points.duplicate(true),
		"point_total": PrologueConfig.POINT_TOTAL,
		"remaining_points": remaining_points(),
		"appearance": str(PrologueConfig.APPEARANCE[appearance_index]["name"]),
		"appearance_index": appearance_index,
		"body_scale": float(PrologueConfig.APPEARANCE[appearance_index]["body_scale"]),
		"can_confirm": can_confirm(),
		"can_next": can_next(),
		"next_block_reason": next_block_reason(),
		"confirmed": confirmed_flag,
		"confirm_count": confirm_count,
		"reselect_count": reselect_count,
		"cancel_count": cancel_count,
		"cancel_popup": _popup != null and _popup.visible,
		"last_status": last_status,
		"last_confirm_result": last_confirm_result.duplicate(true),
		"buttons": ids,
		"mouse_mode": int(Input.mouse_mode),
	}

func _locked_origins() -> Array:
	var out: Array = []
	for i in range(PrologueConfig.ORIGINS.size()):
		var o: Dictionary = PrologueConfig.ORIGINS[i]
		if not bool(o.get("selectable", true)):
			out.append({"index": i, "name": str(o["name"]), "desc": str(o["desc"])})
	return out
