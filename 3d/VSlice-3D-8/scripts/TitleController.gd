extends CanvasLayer

# VSlice-3D-8 最小标题层：开始游戏 / 继续 / 读档 / 设置 / 退出。
# 只在玩家从暂停菜单主动回到标题时显示，启动仍直接进序章，避免旧档跳过选角。

var main = null
var is_open: bool = false
var open_count: int = 0
var _panel: ColorRect
var _status: Label
var _font: Font

func setup(main_node) -> void:
	main = main_node

func _ready() -> void:
	layer = 30
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = _build_font()
	_build_ui()

func _build_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "sans-serif"])
	sf.allow_system_fallback = true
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

func _button(text: String, cb: Callable, rect: Array) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 18)
	_rect(b, rect[0], rect[1], rect[2], rect[3])
	b.pressed.connect(cb)
	_panel.add_child(b)
	return b

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.035, 0.96)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	add_child(bg)
	_panel = ColorRect.new()
	_panel.color = Color(0.06, 0.07, 0.085, 0.98)
	_rect(_panel, -300.0, -250.0, 300.0, 250.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var title := Label.new()
	title.text = "醺 · 荒村假人"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.66))
	_rect(title, -280.0, -225.0, 280.0, -170.0)
	_panel.add_child(title)
	_button("开始游戏（新局）", _on_start, [-220.0, -130.0, 220.0, -86.0])
	_button("继续 / 读档", _on_load, [-220.0, -72.0, 220.0, -28.0])
	_button("设置", _on_settings, [-220.0, -14.0, 220.0, 30.0])
	_button("退出游戏", _on_quit, [-220.0, 44.0, 220.0, 88.0])
	_status = Label.new()
	_status.text = ""
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_override("font", _font)
	_status.add_theme_font_size_override("font_size", 14)
	_status.add_theme_color_override("font_color", Color(0.76, 0.82, 0.88))
	_rect(_status, -260.0, 110.0, 260.0, 210.0)
	_panel.add_child(_status)

func open() -> void:
	is_open = true
	visible = true
	open_count += 1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if get_tree().paused:
		get_tree().paused = false
	_refresh()

func close() -> void:
	is_open = false
	visible = false
	if get_tree().paused:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _refresh() -> void:
	var has_save: bool = false
	if main != null and main.has_method("has_run_save"):
		has_save = bool(main.has_run_save())
	_status.text = "单槽存档：" + ("已有（需主动读档，不会自动跳过序章）" if has_save else "无") + "\n设置入口会打开暂停菜单的设置项。"

func _on_start() -> void:
	close()
	if main != null and main.has_method("start_new_run_from_title"):
		main.start_new_run_from_title()

func _on_load() -> void:
	if main == null or not main.has_method("load_run"):
		return
	var ok: bool = bool(main.load_run())
	if ok:
		close()
	else:
		_status.text = "没有可读取的单槽存档。"

func _on_settings() -> void:
	if main != null and main.has_method("open_settings_from_title"):
		main.open_settings_from_title()

func _on_quit() -> void:
	if main != null and main.has_method("quit_from_pause"):
		main.quit_from_pause()
	else:
		get_tree().quit()

func handle_key(ke: InputEventKey) -> bool:
	if not is_open or ke == null or not ke.pressed or ke.echo:
		return is_open
	if ke.keycode == KEY_ESCAPE:
		close()
		return true
	return true

func get_hooks() -> Dictionary:
	return {
		"is_open": is_open,
		"open_count": open_count,
		"buttons": ["开始游戏", "继续/读档", "设置", "退出游戏"],
		"save_on_start": false,
		"active_load_only": true,
	}
