extends CanvasLayer


const GameConfig = preload("res://scripts/GameConfig.gd")

signal pause_opened()
signal pause_resumed()
signal pause_restart_requested()
signal pause_quit_requested()

var main = null
var is_open: bool = false
var mouse_mode_intended: int = Input.MOUSE_MODE_CAPTURED
var sensitivity_value: float = 1.0
var volume_percent: float = 100.0
var open_count: int = 0
var resume_count: int = 0
var restart_count: int = 0
var quit_count: int = 0

var _bg: ColorRect
var _panel: ColorRect
var _title: Label
var _sens_label: Label
var _sens_value: Label
var _vol_label: Label
var _vol_value: Label
var _volume_slider: HSlider
var _help_label: Label
var _hint_label: Label
var _btn_continue: Button
var _btn_restart: Button
var _btn_quit: Button
var _btn_save: Button
var _btn_load: Button
var _btn_settings: Button
var _btn_title: Button
var _btn_window: Button
var _btn_quality: Button
var _btn_shake: Button
var _settings_visible: bool = false
var _btn_minus: Button
var _btn_plus: Button
var _btn_reset: Button
var _ui_font: Font

func _ready() -> void:
	layer = 20
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_font = _build_cjk_font()
	_build_ui()

func setup(main_node) -> void:
	main = main_node
	if main != null and main.has_method("get_mouse_sensitivity"):
		sensitivity_value = float(main.get_mouse_sensitivity())
	if main != null and main.has_method("get_master_volume_percent"):
		volume_percent = float(main.get_master_volume_percent())
	_refresh_values()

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

func _mk_button(text: String, cb: Callable, rect: Array, size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_color_override("font_color", Color(0.93, 0.95, 0.97))
	_rect(b, 0.5, 0.5, 0.5, 0.5, rect[0], rect[1], rect[2], rect[3])
	_apply_font(b, size)
	b.pressed.connect(cb)
	add_child(b)
	return b

func _mk_label(text: String, size: int, color: Color, rect: Array, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect(l, 0.5, 0.5, 0.5, 0.5, rect[0], rect[1], rect[2], rect[3])
	_apply_font(l, size)
	add_child(l)
	return l

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.015, 0.018, 0.026, 0.72)
	_rect(_bg, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)

	_panel = ColorRect.new()
	_panel.color = Color(0.055, 0.065, 0.080, 0.97)
	_rect(_panel, 0.5, 0.5, 0.5, 0.5, -380.0, -215.0, 380.0, 305.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	_title = _mk_label("暂停", 28, Color(1.0, 0.92, 0.72), [-340.0, -187.0, 340.0, -143.0], HORIZONTAL_ALIGNMENT_CENTER)

	_btn_continue = _mk_button("继续游戏", _on_continue, [-340.0, -125.0, -40.0, -81.0])
	_btn_restart = _mk_button("重新开始（R）", _on_restart, [20.0, -125.0, 200.0, -81.0])
	_btn_quit = _mk_button("退出游戏", _on_quit, [220.0, -125.0, 340.0, -81.0])
	_btn_save = _mk_button("存档", _on_save, [-340.0, -75.0, -180.0, -35.0])
	_btn_load = _mk_button("读档", _on_load, [-160.0, -75.0, 0.0, -35.0])
	_btn_settings = _mk_button("设置", _on_settings, [20.0, -75.0, 180.0, -35.0])
	_btn_title = _mk_button("回到标题", _on_title, [200.0, -75.0, 340.0, -35.0])

	_sens_label = _mk_label("鼠标灵敏度", 16, Color(0.88, 0.92, 0.96), [-340.0, -55.0, -170.0, -23.0])
	_sens_value = _mk_label("× 1.00", 16, Color(1.0, 0.86, 0.42), [-160.0, -55.0, -60.0, -23.0], HORIZONTAL_ALIGNMENT_CENTER)
	_btn_minus = _mk_button("－", _on_sens_minus, [-50.0, -57.0, -10.0, -21.0], 16)
	_btn_plus = _mk_button("＋", _on_sens_plus, [0.0, -57.0, 40.0, -21.0], 16)
	_btn_reset = _mk_button("重置", _on_sens_reset, [50.0, -57.0, 130.0, -21.0], 15)

	_vol_label = _mk_label("主音量", 16, Color(0.88, 0.92, 0.96), [-340.0, -5.0, -200.0, 27.0])
	_vol_value = _mk_label("100%", 15, Color(1.0, 0.86, 0.42), [180.0, -5.0, 260.0, 27.0], HORIZONTAL_ALIGNMENT_CENTER)
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 100.0
	_volume_slider.step = 1.0
	_volume_slider.value = 100.0
	_volume_slider.focus_mode = Control.FOCUS_NONE
	_volume_slider.mouse_filter = Control.MOUSE_FILTER_STOP
	_rect(_volume_slider, 0.5, 0.5, 0.5, 0.5, -190.0, -7.0, 170.0, 25.0)
	_volume_slider.value_changed.connect(_on_volume_changed)
	add_child(_volume_slider)

	_help_label = _mk_label(
		"操作说明（键位不再常驻 HUD）：\nWASD 移动 · 鼠标旋转视角 · 左键 攻击 · 右键 格挡（长按渐衰）\nSpace 跳跃/二段跳 · Shift 闪避 · F 交互 · C 压祟句\nTab 规则簿/系统面板 · M 地图/背包/图鉴 · R 重玩 · Esc 暂停",
		14, Color(0.78, 0.84, 0.90), [-340.0, 45.0, 340.0, 150.0])
	_help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_btn_window = _mk_button("窗口模式", _on_window_mode, [-340.0, 160.0, -120.0, 194.0], 14)
	_btn_quality = _mk_button("画质：中", _on_quality, [-100.0, 160.0, 120.0, 194.0], 14)
	_btn_shake = _mk_button("镜头晃动：1.0", _on_shake, [140.0, 160.0, 340.0, 194.0], 14)

	_hint_label = _mk_label("Esc 继续游戏 · R 重新开始（回到序章井边）", 15, Color(0.72, 0.78, 0.84), [-340.0, 255.0, 340.0, 290.0], HORIZONTAL_ALIGNMENT_CENTER)

func _refresh_values() -> void:
	if _sens_value != null:
		_sens_value.text = "× %.2f" % sensitivity_value
	if _vol_value != null:
		_vol_value.text = "%d%%" % int(round(volume_percent))
	if _volume_slider != null and not is_equal_approx(_volume_slider.value, volume_percent):
		_volume_slider.set_value_no_signal(volume_percent)
	if _btn_window != null and main != null and main.has_method("get_settings_state"):
		var st: Dictionary = main.get_settings_state()
		_btn_window.text = "窗口：" + str(st.get("window_mode_name", "窗口"))
		_btn_quality.text = "画质：" + str(st.get("quality_name", "中"))
		_btn_shake.text = "镜头晃动：%.1f" % float(st.get("camera_shake", 1.0))
	if _btn_window != null:
		_btn_window.visible = _settings_visible
	if _btn_quality != null:
		_btn_quality.visible = _settings_visible
	if _btn_shake != null:
		_btn_shake.visible = _settings_visible

func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	open_count += 1
	_settings_visible = false
	if main != null and main.has_method("force_release_block"):
		main.force_release_block()
	if main != null and main.has_method("get_mouse_sensitivity"):
		sensitivity_value = float(main.get_mouse_sensitivity())
	if main != null and main.has_method("get_master_volume_percent"):
		volume_percent = float(main.get_master_volume_percent())
	_refresh_values()
	mouse_mode_intended = Input.MOUSE_MODE_VISIBLE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	pause_opened.emit()

func resume() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	resume_count += 1
	get_tree().paused = false
	mouse_mode_intended = Input.MOUSE_MODE_CAPTURED
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	pause_resumed.emit()
	if main != null and main.has_method("_on_pause_resumed"):
		main._on_pause_resumed()

func _on_continue() -> void:
	resume()

func _on_restart() -> void:
	restart_count += 1
	pause_restart_requested.emit()
	if main != null and main.has_method("restart_from_pause"):
		main.restart_from_pause()

func _on_quit() -> void:
	quit_count += 1
	pause_quit_requested.emit()
	if main != null and main.has_method("quit_from_pause"):
		main.quit_from_pause()

func _on_save() -> void:
	if main != null and main.has_method("save_run"):
		var ok: bool = bool(main.save_run())
		_hint_label.text = "存档成功（单槽）" if ok else "存档失败：战斗中或状态不允许"
		_refresh_values()

func _on_load() -> void:
	if main != null and main.has_method("load_run"):
		var ok: bool = bool(main.load_run())
		_hint_label.text = "读档成功" if ok else "没有可读取的存档"
		if ok:
			resume()

func _on_settings() -> void:
	_settings_visible = not _settings_visible
	_refresh_values()

func _on_title() -> void:
	if main != null and main.has_method("return_to_title"):
		main.return_to_title()

func _on_window_mode() -> void:
	if main != null and main.has_method("cycle_window_mode"):
		main.cycle_window_mode()
	_refresh_values()

func _on_quality() -> void:
	if main != null and main.has_method("cycle_quality"):
		main.cycle_quality()
	_refresh_values()

func _on_shake() -> void:
	if main != null and main.has_method("cycle_camera_shake"):
		main.cycle_camera_shake()
	_refresh_values()

func _on_sens_minus() -> void:
	if main != null and main.has_method("adjust_mouse_sensitivity"):
		sensitivity_value = float(main.adjust_mouse_sensitivity(-0.1))
	_refresh_values()

func _on_sens_plus() -> void:
	if main != null and main.has_method("adjust_mouse_sensitivity"):
		sensitivity_value = float(main.adjust_mouse_sensitivity(0.1))
	_refresh_values()

func _on_sens_reset() -> void:
	if main != null and main.has_method("reset_mouse_sensitivity"):
		sensitivity_value = float(main.reset_mouse_sensitivity())
	_refresh_values()

func _on_volume_changed(value: float) -> void:
	volume_percent = value
	if main != null and main.has_method("set_master_volume_percent"):
		main.set_master_volume_percent(value)
	_refresh_values()

func handle_key(ke: InputEventKey) -> bool:
	if not is_open or ke == null or not ke.pressed or ke.echo:
		return is_open
	if ke.keycode == KEY_ESCAPE:
		resume()
		return true
	if ke.keycode == KEY_R:
		_on_restart()
		return true
	return true

func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo and (ke.keycode == KEY_ESCAPE or ke.keycode == KEY_R):
			get_viewport().set_input_as_handled()
			handle_key(ke)

func get_hooks() -> Dictionary:
	return {
		"is_open": is_open,
		"paused": get_tree().paused if is_inside_tree() else false,
		"mouse_mode_intended": mouse_mode_intended,
		"mouse_mode": int(Input.mouse_mode),
		"sensitivity": sensitivity_value,
		"volume_percent": volume_percent,
		"open_count": open_count,
		"resume_count": resume_count,
		"restart_count": restart_count,
		"quit_count": quit_count,
		"buttons": {
			"continue": "PauseMenuController._on_continue",
			"restart": "PauseMenuController._on_restart / Main.restart_from_pause",
			"quit": "PauseMenuController._on_quit / Main.quit_from_pause",
			"save": "PauseMenuController._on_save / Main.save_run",
			"load": "PauseMenuController._on_load / Main.load_run",
			"settings": "PauseMenuController._on_settings",
			"title": "PauseMenuController._on_title / Main.return_to_title",
			"sensitivity_minus": "PauseMenuController._on_sens_minus",
			"sensitivity_plus": "PauseMenuController._on_sens_plus",
			"sensitivity_reset": "PauseMenuController._on_sens_reset",
			"volume": "PauseMenuController._on_volume_changed",
			"window_mode": "PauseMenuController._on_window_mode / Main.cycle_window_mode",
			"quality": "PauseMenuController._on_quality / Main.cycle_quality",
			"camera_shake": "PauseMenuController._on_shake / Main.cycle_camera_shake",
		},
		"signals": ["pause_opened", "pause_resumed", "pause_restart_requested", "pause_quit_requested"],
		"settings_scope": "sensitivity + master volume + window mode + quality + camera shake + keys text",
	}
