## 雅咪彩蛋对话框：底部黑金面板 + 猫头像 + 显示名；只有「哈喽」「无视它」两项，不能关闭/逃跑。
## 键鼠（鼠标 / 方向键 + 确认）与手柄（摇杆/十字键 + 确认）均可操作；对话中暂停玩家输入与场景交互。

extends CanvasLayer

signal choice_made(hello: bool)

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const CAT_SCRIPT := preload("res://scripts/systems/ya_mimi_cat.gd")

var coat: String = "tortoiseshell"
var expression: String = "idle"

var _built: bool = false
var _root: Control
var _portrait: Node2D
var _name_label: Label
var _buttons: Array[Button] = []
var _selected: int = 0
var _active: bool = false


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.name = "YaMimiRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	# 底部黑金面板
	var panel := UiTheme.make_decor_panel_container(
		Color(0.056, 0.053, 0.050, 0.96), Color(UiTheme.GOLD, 0.88), 30, 22)
	panel.name = "Panel"
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 150.0
	panel.offset_right = -150.0
	panel.offset_top = -250.0
	panel.offset_bottom = -36.0
	_root.add_child(panel)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	panel.add_child(h)

	# 猫头像（复用猫节点，放大为头像；Node2D 包一层 Control 进布局）
	var portrait_wrap := Control.new()
	portrait_wrap.name = "PortraitWrap"
	portrait_wrap.custom_minimum_size = Vector2(120, 120)
	h.add_child(portrait_wrap)
	_portrait = CAT_SCRIPT.new() as Node2D
	_portrait.set("portrait_mode", true)
	_portrait.scale = Vector2(1.5, 1.5)
	_portrait.position = Vector2(60, 60)
	portrait_wrap.add_child(_portrait)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)

	_name_label = UiTheme.make_title_label("", 28, UiTheme.GOLD_BRIGHT)
	_name_label.add_theme_constant_override("outline_size", 2)
	v.add_child(_name_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)

	var hello_text := DataTables.t("npc.ya_mimi.option.hello", "哈喽")
	var ignore_text := DataTables.t("npc.ya_mimi.option.ignore", "无视它")
	_make_button(row, hello_text, true)
	_make_button(row, ignore_text, false)


func _make_button(parent: Control, text: String, hello: bool) -> void:
	var b := UiTheme.make_button(text, 22)
	b.custom_minimum_size = Vector2(180, 48)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(_on_pressed.bind(hello))
	parent.add_child(b)
	_buttons.append(b)


func open() -> void:
	_ensure_built()
	_active = true
	_selected = 0
	if _portrait != null:
		_portrait.set("coat", coat)
		_portrait.set("expression", expression)
	if _name_label != null:
		_name_label.text = DataTables.t("npc.ya_mimi.name", "一只传说中的雅咪")
	_refresh_selection()
	visible = true


func close() -> void:
	_active = false
	visible = false


func is_active() -> bool:
	return _active


func _on_pressed(hello: bool) -> void:
	if not _active:
		return
	choice_made.emit(hello)


func _select(index: int) -> void:
	if _buttons.is_empty():
		return
	_selected = clampi(index, 0, _buttons.size() - 1)
	_refresh_selection()


func _refresh_selection() -> void:
	for i in range(_buttons.size()):
		var b: Button = _buttons[i]
		var sel: bool = i == _selected
		var sb := UiTheme.make_sb(
			Color(0.12, 0.10, 0.08, 0.96) if not sel else Color(0.72, 0.58, 0.36, 0.96),
			Color(UiTheme.GOLD_BRIGHT, 0.95 if sel else 0.5), 1, 5, 12, 3)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_color_override("font_pressed_color", UiTheme.INK_DEEP)
		b.modulate = Color(1.0, 1.0, 1.0, 1.0) if sel else Color(0.82, 0.80, 0.76, 1.0)


func _input(event: InputEvent) -> void:
	if not _active:
		return
	var confirm := false
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		match k.keycode:
			KEY_UP, KEY_LEFT:
				_select((_selected - 1 + _buttons.size()) % _buttons.size())
			KEY_DOWN, KEY_RIGHT:
				_select((_selected + 1) % _buttons.size())
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				confirm = true
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		match jb.button_index:
			0:
				confirm = true
			14, 15:
				_select((_selected + (jb.button_index - 14) * 2 - 1 + _buttons.size()) % _buttons.size())
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) < 0.6:
			return
		if jm.axis == 0:
			_select((_selected + (1 if jm.axis_value > 0 else -1) + _buttons.size()) % _buttons.size())
		elif jm.axis == 1:
			_select((_selected + (1 if jm.axis_value > 0 else -1) + _buttons.size()) % _buttons.size())
	if confirm:
		_on_pressed(_selected == 0)
		get_viewport().set_input_as_handled()
