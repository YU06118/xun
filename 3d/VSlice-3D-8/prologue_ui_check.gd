extends SceneTree


const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const PrologueSave := preload("res://scripts/PrologueSave.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")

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
	print("=== VSlice-3D-5 修正版真窗口 UI 检查 ===")
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	await _frames(4)
	var vp: Vector2 = Vector2(root.size)
	_check("窗口与视口 1280×720", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0 and vp.y >= 720.0)

	var pro = main.prologue
	var sel = main.select_ui
	var band: Control = pro._opening_root.get_child(1)
	_check("开场文字板不越界", _inside(band.get_global_rect(), vp))
	_check("开场正文 3 行不截断", pro._opening_body.get_line_count() <= 6 and pro._opening_body.get_minimum_size().y <= pro._opening_body.size.y + 1.0)

	pro.debug_complete_opening()
	await _frames(2)
	var opened: bool = pro.debug_open_selection(false)
	await _frames(4)
	_check("5 步选角面板已打开", opened and sel.is_open)
	_check("选角时释放鼠标并锁相机", pro.mouse_mode_intended == Input.MOUSE_MODE_VISIBLE and main.camera_rig.input_locked)
	var panel: Rect2 = sel._panel.get_global_rect()
	_check("选角面板不越界", _inside(panel, vp))
	_check("标题/步骤/正文在面板内", panel.encloses(sel._title_label.get_global_rect()) and panel.encloses(sel._step_label.get_global_rect()) and panel.encloses(sel._content.get_global_rect()))
	_check("状态/提示在面板内", panel.encloses(sel._status_label.get_global_rect()) and panel.encloses(sel._hint_label.get_global_rect()))
	_check("底部四按钮在面板内", panel.encloses(sel._btn_prev.get_global_rect()) and panel.encloses(sel._btn_reset.get_global_rect()) and panel.encloses(sel._btn_cancel.get_global_rect()) and panel.encloses(sel._btn_next.get_global_rect()))
	_check("按钮不接受键盘焦点", sel._btn_next.focus_mode == Control.FOCUS_NONE and (sel._content_buttons["gender_0"] as Button).focus_mode == Control.FOCUS_NONE)
	_check("取消弹窗默认隐藏", not sel._popup.visible)
	var gender_btn: Button = sel._content_buttons["gender_1"]
	await _click_at(gender_btn.get_global_rect().get_center())
	_check("真实鼠标点击性别按钮生效且不穿透攻击", sel.gender_index == 1 and main.player.attack_cd_timer <= 0.0)
	_check("选角仅附录 A 五预设名，无自定义/随机入口", sel._name_edit == null and not sel._content_buttons.has("name_custom") and not sel._content_buttons.has("random_name"))
	_check("第 1 步内容不截断", sel._content.get_minimum_size().y <= sel._content.size.y + 2.0)
	sel.debug_press("next")
	await _frames(1)
	_check("第 2 步内容不截断", sel.step == 1 and sel._content.get_minimum_size().y <= sel._content.size.y + 2.0)
	sel.debug_press("next")
	await _frames(1)
	_check("第 3 步 10 张天赋卡不截断", sel.step == 2 and sel._content.get_minimum_size().y <= sel._content.size.y + 2.0)
	sel.debug_press("next")
	sel.debug_press("talent_0")
	sel.debug_press("talent_1")
	sel.debug_press("talent_2")
	sel.debug_press("next")
	await _frames(3)
	_check("第 4 步 7 行加减不截断", sel.step == 3 and sel._content.get_minimum_size().y <= sel._content.size.y + 2.0)
	for i in range(4):
		sel.debug_press("plus_hp")
	for i in range(3):
		sel.debug_press("plus_atk")
	for i in range(3):
		sel.debug_press("plus_spd")
	sel.debug_press("next")
	await _frames(1)
	_check("第 5 步摘要不截断", sel.step == 4 and sel._content.get_minimum_size().y <= sel._content.size.y + 2.0)
	_check("摘要确认按钮可用", sel.can_confirm() and not sel._btn_next.disabled)

	await _frames(3)
	var img: Image = root.get_texture().get_image()
	if img != null:
		var dir_ok: bool = DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://export"))
		if not dir_ok:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://export"))
		img.save_png("res://export/v5_select_step5_mouse.png")
		_check("选角实窗截图已保存", FileAccess.file_exists("res://export/v5_select_step5_mouse.png"))
	else:
		_check("选角实窗截图已保存", false)

	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	PrologueSave.clear()
	quit(1 if fails.size() > 0 else 0)
