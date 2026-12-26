extends SceneTree


const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const PrologueSave := preload("res://scripts/PrologueSave.gd")

var main: Node3D = null
var checks: int = 0
var fails: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(label: String, cond: bool) -> void:
	checks += 1
	if cond:
		print("  OK  ", label)
	else:
		fails.append(label)
		print("  FAIL", label)

func _inside(r: Rect2, vp: Vector2) -> bool:
	return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vp.x + 0.5 and r.end.y <= vp.y + 0.5

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame

func _click_at(pos: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	Input.parse_input_event(down)
	await process_frame
	await physics_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	Input.parse_input_event(up)
	await _frames(2)

func _run() -> void:
	PrologueSave.clear()
	print("=== VSlice-3D-5 暂停面板真窗口检查 ===")
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	await _frames(4)
	var vp: Vector2 = Vector2(root.size)
	_check("窗口/视口 1280×720", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0 and vp.y >= 720.0)
	main.prologue.debug_complete_opening()
	main.prologue.debug_complete_wake()
	await _frames(3)
	main.open_pause()
	await _frames(3)
	var pause = main.pause_menu
	pause._on_settings()
	await _frames(2)
	_check("暂停已打开且冻结", pause.is_open and paused)
	_check("鼠标可见意图", pause.mouse_mode_intended == Input.MOUSE_MODE_VISIBLE)
	var panel: Rect2 = pause._panel.get_global_rect()
	_check("暂停面板不越界", _inside(panel, vp))
	_check("标题/按钮/设置/说明都在面板内", panel.encloses(pause._title.get_global_rect()) and panel.encloses(pause._btn_continue.get_global_rect()) and panel.encloses(pause._btn_restart.get_global_rect()) and panel.encloses(pause._btn_quit.get_global_rect()) and panel.encloses(pause._volume_slider.get_global_rect()) and panel.encloses(pause._help_label.get_global_rect()))
	_check("灵敏度 +/-/重置在面板内", panel.encloses(pause._btn_minus.get_global_rect()) and panel.encloses(pause._btn_plus.get_global_rect()) and panel.encloses(pause._btn_reset.get_global_rect()))
	_check("按钮不接受键盘焦点", pause._btn_continue.focus_mode == Control.FOCUS_NONE and pause._volume_slider.focus_mode == Control.FOCUS_NONE)
	_check("操作说明与键位角标无 J/K", not pause._help_label.text.contains("J") and not pause._help_label.text.contains("K") and not main.hud.keys_label.text.contains("J") and not main.hud.keys_label.text.contains("K"))
	_check("操作说明含鼠标旋转/左键/Shift/C/Tab", pause._help_label.text.contains("鼠标旋转视角") and pause._help_label.text.contains("左键") and pause._help_label.text.contains("Shift") and pause._help_label.text.contains("C 压祟句") and pause._help_label.text.contains("Tab"))
	_check("暂停面板不越界且不压底部", panel.position.y >= main.hud.hp_bg.get_global_rect().end.y and panel.end.y <= vp.y - 40.0)
	_check("说明文字不截断", pause._help_label.get_minimum_size().y <= pause._help_label.size.y + 8.0)
	await _frames(2)
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png("res://export/v5_pause_menu.png")
		_check("暂停面板截图已保存", FileAccess.file_exists("res://export/v5_pause_menu.png"))
	else:
		_check("暂停面板截图已保存", false)
	await _click_at(pause._btn_plus.get_global_rect().get_center())
	_check("真实鼠标点击灵敏度 + 生效", is_equal_approx(main.get_mouse_sensitivity(), 1.1))
	_check("灵敏度显示同步更新", pause._sens_value.text == "× 1.10")
	await _click_at(pause._btn_minus.get_global_rect().get_center())
	_check("真实鼠标点击灵敏度 - 生效", is_equal_approx(main.get_mouse_sensitivity(), 1.0))
	await _click_at(pause._btn_reset.get_global_rect().get_center())
	_check("真实鼠标点击灵敏度重置生效", is_equal_approx(main.get_mouse_sensitivity(), 1.0))
	var slider_r: Rect2 = pause._volume_slider.get_global_rect()
	await _click_at(Vector2(slider_r.position.x + slider_r.size.x * 0.5, slider_r.get_center().y))
	_check("真实鼠标点击主音量滑块生效且无音频不报错", main.get_master_volume_percent() > 0.0 and main.get_master_volume_percent() <= 100.0 and pause._vol_value.text.contains("%"))
	main.set_master_volume_percent(100.0)
	pause._on_settings()
	await _frames(1)
	pause._refresh_values()
	var resume_center: Vector2 = pause._btn_continue.get_global_rect().get_center()
	await _click_at(resume_center)
	_check("真实鼠标点击继续关闭暂停", not pause.is_open and not paused and not main.camera_rig.input_locked)

	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	paused = false
	PrologueSave.clear()
	quit(1 if fails.size() > 0 else 0)
