class_name DialogueBox
extends CanvasLayer
## 对话框（契约 4.4.3）：底部水墨卷轴底栏（金线双框 + 卷轴轴头 + 说话人金框小牌），逐字显示，
## 左键 / 空格 / F 推进，发 dialogue_finished；
## 支持 show_choices(prompt, options, on_choice) 简单纵向按钮列表。
## 方法：show_dialogue(speaker, lines, on_finished := Callable())、is_active()、hide_box()。
## 全程纯代码构建，不依赖 tscn；打开时用 _unhandled_input 处理推进（不抢 GUI 按钮输入）。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CHARS_PER_SEC: float = 34.0  # 逐字速度（字/秒）

signal dialogue_finished
signal choice_made(index: int, option: Variant)

var _built: bool = false
var _box: DialogueScrollPanel
var _speaker_label: Label
var _line_label: Label
var _arrow_label: Label
var _skip_btn: Button
var _auto_btn: Button
var _progress_label: Label
var _choice_panel: PanelContainer
var _choice_prompt: Label
var _choice_list: VBoxContainer

var _active: bool = false
var _mode: String = ""          # "" / "dialogue" / "choices"
var _speaker: String = ""
var _lines: Array = []
var _line_index: int = 0
var _full_text: String = ""
var _revealed: float = 0.0
var _typing: bool = false
var _auto_advance: bool = false
var _auto_timer: float = 0.0
var _on_finished: Callable = Callable()
var _on_choice: Callable = Callable()
var _options: Array = []
var _mouse_guard: float = 0.0  # 防止打开对话的同一帧点击直接推进
var _blink: float = 0.0


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	_box.visible = false
	_choice_panel.visible = false


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	var root := Control.new()
	root.name = "DialogueRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# ---------- 选项面板（居中偏上） ----------
	_choice_panel = UiTheme.make_decor_panel_container(Color(0.056, 0.053, 0.050, 0.95), Color(UiTheme.GOLD, 0.88), 30, 22)
	_choice_panel.name = "ChoicePanel"
	_choice_panel.anchor_left = 0.5
	_choice_panel.anchor_right = 0.5
	_choice_panel.anchor_top = 0.5
	_choice_panel.anchor_bottom = 0.5
	_choice_panel.offset_left = -430.0
	_choice_panel.offset_right = 430.0
	_choice_panel.offset_top = -250.0
	_choice_panel.offset_bottom = -250.0
	_choice_panel.grow_vertical = Control.GROW_DIRECTION_END
	root.add_child(_choice_panel)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	_choice_panel.add_child(cv)
	_choice_prompt = UiTheme.make_title_label("", 28, UiTheme.MOON)
	_choice_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_choice_prompt.add_theme_constant_override("outline_size", 3)
	_choice_prompt.add_theme_color_override("font_outline_color", Color(UiTheme.INK, 0.8))
	cv.add_child(_choice_prompt)
	var sep := UiTheme.make_divider(0, Color(UiTheme.GOLD, 0.55), true)
	sep.custom_minimum_size = Vector2(0, 12)
	cv.add_child(sep)
	_choice_list = VBoxContainer.new()
	_choice_list.add_theme_constant_override("separation", 10)
	cv.add_child(_choice_list)

	# ---------- 底部对话框：卷轴底栏 ----------
	_box = DialogueScrollPanel.new()
	_box.name = "DialoguePanel"
	_box.border_color = Color(UiTheme.GOLD, 0.86)
	_box.add_theme_stylebox_override("panel", UiTheme.make_sb(Color(0.056, 0.052, 0.048, 0.94), Color(UiTheme.GOLD, 0.86), 2, 6, 38, 20))
	_box.anchor_left = 0.0
	_box.anchor_right = 1.0
	_box.anchor_top = 1.0
	_box.anchor_bottom = 1.0
	_box.offset_left = 150.0
	_box.offset_right = -150.0
	_box.offset_top = -252.0
	_box.offset_bottom = -36.0
	root.add_child(_box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_box.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var speaker_plate := PanelContainer.new()
	speaker_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speaker_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sp_sb := UiTheme.make_sb(Color(0.075, 0.066, 0.055, 0.96), Color(UiTheme.GOLD, 0.85), 2, 5, 16, 2)
	sp_sb.border_width_bottom = 3
	sp_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	sp_sb.shadow_size = 5
	sp_sb.shadow_offset = Vector2(0, 2)
	speaker_plate.add_theme_stylebox_override("panel", sp_sb)
	head.add_child(speaker_plate)
	_speaker_label = UiTheme.make_title_label("", 28, UiTheme.GOLD_BRIGHT)
	_speaker_label.add_theme_constant_override("outline_size", 2)
	_speaker_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.03, 0.85))
	speaker_plate.add_child(_speaker_label)
	_progress_label = UiTheme.make_label("", 17, Color(UiTheme.MIST, 0.8))
	_progress_label.add_theme_font_override("font", UiTheme.font_bold())
	_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_progress_label)
	_auto_btn = UiTheme.make_button("自动", 16)
	_auto_btn.custom_minimum_size = Vector2(76, 32)
	_auto_btn.toggle_mode = true
	_auto_btn.add_theme_stylebox_override("normal", UiTheme.make_sb(Color(0.08, 0.075, 0.07, 0.86), Color(UiTheme.GOLD, 0.40), 1, 5, 10, 3))
	_auto_btn.add_theme_stylebox_override("pressed", UiTheme.make_sb(Color(0.80, 0.65, 0.40, 0.92), UiTheme.GOLD_BRIGHT, 1, 5, 10, 3))
	_auto_btn.add_theme_color_override("font_pressed_color", UiTheme.INK_DEEP)
	_auto_btn.add_theme_stylebox_override("hover", UiTheme.make_sb(Color(0.17, 0.13, 0.10, 0.95), UiTheme.GOLD, 1, 5, 10, 3))
	_auto_btn.toggled.connect(_on_auto_toggled)
	head.add_child(_auto_btn)
	_skip_btn = UiTheme.make_button("跳过", 16)
	_skip_btn.custom_minimum_size = Vector2(76, 32)
	_skip_btn.add_theme_stylebox_override("normal", UiTheme.make_sb(Color(0.08, 0.075, 0.07, 0.86), Color(UiTheme.GOLD, 0.40), 1, 5, 10, 3))
	_skip_btn.add_theme_stylebox_override("hover", UiTheme.make_sb(Color(0.17, 0.13, 0.10, 0.95), UiTheme.GOLD, 1, 5, 10, 3))
	_skip_btn.add_theme_stylebox_override("pressed", UiTheme.make_sb(Color(0.80, 0.65, 0.40, 0.92), UiTheme.GOLD_BRIGHT, 1, 5, 10, 3))
	_skip_btn.pressed.connect(_finish_dialogue)
	head.add_child(_skip_btn)

	var sep_line := UiTheme.make_divider(0, Color(UiTheme.GOLD, 0.50), true)
	sep_line.custom_minimum_size = Vector2(0, 10)
	v.add_child(sep_line)

	_line_label = UiTheme.make_label("", 26, UiTheme.MOON)
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_line_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_line_label.add_theme_constant_override("line_spacing", 6)
	v.add_child(_line_label)

	_arrow_label = UiTheme.make_label("▼ 左键 / 空格 / F 继续", 17, Color(UiTheme.GOLD_BRIGHT, 0.92))
	_arrow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_arrow_label)


## 卷轴式底栏：水墨纸底渐变 + 两端卷轴轴头 + 上下金线 + 四角回纹。
class DialogueScrollPanel extends PanelContainer:
	var border_color: Color = Color(0.69, 0.553, 0.341, 0.86)
	var time: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _process(delta: float) -> void:
		if visible:
			time += delta
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 80.0 or h < 40.0:
			return
		var bc: Color = border_color
		# 纸底横向质感：顶部浅、底部深；中间一处淡宣纸亮带（只画在面板内侧，避免盖住文字）
		draw_rect(Rect2(3.0, 3.0, w - 6.0, h * 0.42), Color(0.92, 0.87, 0.76, 0.035))
		draw_rect(Rect2(3.0, h * 0.42, w - 6.0, h * 0.58 - 3.0), Color(0.0, 0.0, 0.0, 0.10))
		# 纸纤维（横向细纹）
		for i in range(10):
			var yy: float = 8.0 + (h - 16.0) * (float(i) + 0.5) / 10.0
			var x1: float = 46.0 + fposmod(float(i) * 173.0, maxf(w - 140.0, 1.0))
			draw_line(Vector2(x1, yy), Vector2(x1 + 60.0 + float(i % 3) * 28.0, yy), Color(0.90, 0.85, 0.74, 0.035), 1.0)
		# 上下双金线
		draw_line(Vector2(24.0, 5.0), Vector2(w - 24.0, 5.0), Color(bc, 0.75), 1.3)
		draw_line(Vector2(24.0, 9.0), Vector2(w - 24.0, 9.0), Color(bc, 0.30), 1.0)
		draw_line(Vector2(24.0, h - 5.0), Vector2(w - 24.0, h - 5.0), Color(bc, 0.75), 1.3)
		draw_line(Vector2(24.0, h - 9.0), Vector2(w - 24.0, h - 9.0), Color(bc, 0.30), 1.0)
		# 四角回纹
		_corner(Vector2(10.0, 10.0), 1.0, 1.0)
		_corner(Vector2(w - 10.0, 10.0), -1.0, 1.0)
		_corner(Vector2(10.0, h - 10.0), 1.0, -1.0)
		_corner(Vector2(w - 10.0, h - 10.0), -1.0, -1.0)
		# 左右卷轴轴头（竖直木轴 + 金箍 + 顶底圆钮）
		for side in [0, 1]:
			var ax: float = 20.0 if side == 0 else w - 20.0
			draw_rect(Rect2(ax - 10.0, 2.0, 20.0, h - 4.0), Color(0.16, 0.13, 0.11, 0.98))
			draw_rect(Rect2(ax - 8.0, 2.0, 5.0, h - 4.0), Color(0.34, 0.27, 0.20, 0.9))
			draw_rect(Rect2(ax + 3.0, 2.0, 5.0, h - 4.0), Color(0.07, 0.06, 0.05, 0.9))
			draw_rect(Rect2(ax - 10.0, 2.0, 20.0, h - 4.0), Color(bc, 0.75), false, 1.4)
			for cap_y in [6.0, h - 14.0]:
				draw_rect(Rect2(ax - 12.0, cap_y, 24.0, 8.0), Color(0.72, 0.58, 0.36, 0.96))
				draw_rect(Rect2(ax - 12.0, cap_y, 24.0, 2.5), Color(1.0, 0.92, 0.76, 0.35))
				draw_rect(Rect2(ax - 12.0, cap_y + 5.0, 24.0, 2.0), Color(0.32, 0.24, 0.13, 0.8))
			draw_circle(Vector2(ax, h * 0.5), 6.0, Color(0.78, 0.63, 0.40, 0.95))
			draw_circle(Vector2(ax, h * 0.5), 2.6, Color(0.22, 0.16, 0.10, 0.95))
		# 中心上下小金菱形
		for cy in [7.0, h - 7.0]:
			var pts := PackedVector2Array([
				Vector2(w * 0.5, cy - 5.0), Vector2(w * 0.5 + 8.0, cy),
				Vector2(w * 0.5, cy + 5.0), Vector2(w * 0.5 - 8.0, cy),
			])
			draw_colored_polygon(pts, Color(bc, 0.85))

	func _corner(origin: Vector2, sx: float, sy: float) -> void:
		var bc: Color = border_color
		var arm: float = 13.0
		draw_line(origin, origin + Vector2(sx * arm, 0.0), Color(bc, 0.85), 1.4)
		draw_line(origin, origin + Vector2(0.0, sy * arm), Color(bc, 0.85), 1.4)
		var i0: Vector2 = origin + Vector2(sx * 4.0, sy * 4.0)
		draw_line(i0, i0 + Vector2(sx * 6.0, 0.0), Color(bc, 0.4), 1.1)
		draw_line(i0, i0 + Vector2(0.0, sy * 6.0), Color(bc, 0.4), 1.1)


# ============================================================ 对外接口

## 开始一段对话。lines 可以是 Array[String]，也容忍单个 String（用 | 分隔）。
func show_dialogue(speaker: String, lines: Variant, on_finished: Callable = Callable()) -> void:
	_ensure_built()
	var line_list: Array = []
	if lines is Array:
		line_list = lines
	elif lines is String:
		var raw: String = (lines as String).strip_edges()
		if raw.contains("|"):
			line_list = Array(raw.split("|", false))
		elif raw != "":
			line_list = [raw]
	if line_list.is_empty():
		if on_finished.is_valid():
			on_finished.call()
		dialogue_finished.emit()
		return
	_speaker = speaker
	_lines = []
	for item in line_list:
		var s: String = str(item).strip_edges()
		if s != "" and s != "|":
			if s.contains("|"):
				for part in s.split("|", false):
					if str(part).strip_edges() != "":
						_lines.append(str(part).strip_edges())
				continue
			_lines.append(s)
	if _lines.is_empty():
		if on_finished.is_valid():
			on_finished.call()
		dialogue_finished.emit()
		return
	_on_finished = on_finished
	_on_choice = Callable()
	_mode = "dialogue"
	_active = true
	_line_index = 0
	_box.visible = true
	_choice_panel.visible = false
	_clear_choices()
	_speaker_label.text = speaker if speaker != "" else "？？？"
	_mouse_guard = 0.15
	_begin_line()
	visible = true


## 选项对话：prompt + options（Array[String 或 {text:...}]），on_choice(index, option) 或发 choice_made。
func show_choices(prompt: String, options: Array, on_choice: Callable = Callable()) -> void:
	_ensure_built()
	_clear_choices()
	_mode = "choices"
	_active = true
	_options = options.duplicate()
	_on_choice = on_choice
	_on_finished = Callable()
	_box.visible = false
	_choice_prompt.text = prompt if prompt != "" else "……"
	var idx: int = 0
	for opt in _options:
		var label_text: String = _option_text(opt)
		var b := UiTheme.make_button(label_text, 22)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 48)
		var captured: int = idx
		b.pressed.connect(_on_option_pressed.bind(captured))
		_choice_list.add_child(b)
		idx += 1
	_choice_panel.visible = true
	_mouse_guard = 0.15
	visible = true


## 隐藏对话框并清理状态（不发 dialogue_finished）。
func hide_box() -> void:
	_ensure_built()
	_active = false
	_mode = ""
	_typing = false
	_box.visible = false
	_choice_panel.visible = false
	_lines = []
	_on_finished = Callable()
	_on_choice = Callable()
	_clear_choices()
	visible = false


func is_active() -> bool:
	return _active


# ============================================================ 内部逻辑

func _begin_line() -> void:
	_full_text = str(_lines[_line_index])
	_revealed = 0.0
	_typing = true
	_auto_timer = 0.0
	_line_label.text = ""
	_speaker_label.text = _speaker if _speaker != "" else "？？？"
	_progress_label.text = "%d / %d" % [_line_index + 1, _lines.size()]
	_arrow_label.text = "▼ 左键 / 空格 / F 继续"
	_arrow_label.modulate.a = 1.0


func _reveal_all() -> void:
	_revealed = float(_full_text.length())
	_typing = false
	_line_label.text = _full_text
	_arrow_label.text = "▼ 左键 / 空格 / F 继续"


## 推进：打字中则补全；已完整则下一句或结束。
func advance() -> void:
	if not _active:
		return
	if _mode == "dialogue":
		if _mouse_guard > 0.0:
			return
		if _typing:
			_reveal_all()
			return
		_line_index += 1
		if _line_index >= _lines.size():
			_finish_dialogue()
			return
		UiTheme.play_ui_sfx(self, "sfx_ui_dialogue_next", -8.0)
		_begin_line()
	elif _mode == "choices":
		pass  # 选项只能点击选择


func _finish_dialogue() -> void:
	if not _active:
		return
	_active = false
	var callback: Callable = _on_finished
	_mode = ""
	_box.visible = false
	_choice_panel.visible = false
	_lines = []
	_on_finished = Callable()
	_on_choice = Callable()
	_clear_choices()
	visible = false
	# 直接结束（不产生 "跳过" 之外的歧义）：发信号并回调
	dialogue_finished.emit()
	if callback.is_valid():
		callback.call()


func _on_option_pressed(index: int) -> void:
	if not _active or _mode != "choices":
		return
	var opt: Variant = _options[index] if index >= 0 and index < _options.size() else null
	var cb: Callable = _on_choice
	# 先隐藏再回调，回调里可直接开始新对话或继续流程
	_active = false
	_mode = ""
	_choice_panel.visible = false
	_options = []
	_on_choice = Callable()
	_clear_choices()
	visible = false
	UiTheme.play_ui_sfx(self, "sfx_ui_dialogue_option", -8.0)
	choice_made.emit(index, opt)
	if cb.is_valid():
		cb.call(index, opt)


func _on_auto_toggled(on: bool) -> void:
	_auto_advance = on


func _clear_choices() -> void:
	if _choice_list == null:
		return
	for child in _choice_list.get_children():
		_choice_list.remove_child(child)
		child.queue_free()


func _option_text(opt: Variant) -> String:
	if opt is Dictionary:
		return str((opt as Dictionary).get("text", "……"))
	return str(opt)


func _process(delta: float) -> void:
	if not _built or not _active:
		return
	if _mouse_guard > 0.0:
		_mouse_guard -= delta
	_blink += delta
	if _mode == "dialogue":
		if _typing:
			var total: int = _full_text.length()
			_revealed += delta * CHARS_PER_SEC
			if _revealed >= float(total):
				_reveal_all()
			else:
				_line_label.text = _full_text.substr(0, int(_revealed))
		else:
			_arrow_label.modulate.a = 0.55 + 0.45 * absf(sin(_blink * 3.0))
			if _auto_advance:
				_auto_timer += delta
				if _auto_timer >= 1.6:
					_auto_timer = 0.0
					_line_index += 1
					if _line_index >= _lines.size():
						_finish_dialogue()
					else:
						_begin_line()


func _unhandled_input(event: InputEvent) -> void:
	if not _active or _mode != "dialogue":
		return
	var advance_pressed: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance_pressed = true
	elif event is InputEventKey:
		var key: InputEventKey = event
		if key.pressed and not key.echo:
			var kc: int = key.keycode
			if kc == KEY_SPACE or kc == KEY_F or kc == KEY_ENTER or kc == KEY_KP_ENTER:
				advance_pressed = true
	if advance_pressed:
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		advance()
