extends SceneTree
const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const PrologueSave := preload("res://scripts/PrologueSave.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
var main: Node3D = null
var checks: int = 0
var fails: Array[String] = []
var out_dir: String = "res://export"
func _initialize() -> void:
	_run.call_deferred()
func _check(label: String, cond: bool) -> void:
	checks += 1
	if cond:
		print("  OK  ", label)
	else:
		fails.append(label)
		print("  FAIL", label)
func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame
func _inside(r: Rect2, vp: Vector2) -> bool:
	return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vp.x + 0.5 and r.end.y <= vp.y + 0.5
func _shot(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(out_dir + "/" + name + ".png")
func _click_at(pos: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	Input.parse_input_event(down)
	await process_frame
	await physics_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	Input.parse_input_event(up)
	await _frames(2)
func _click_btn(sel, id: String) -> void:
	var b: Button = sel._content_buttons.get(id)
	if b == null:
		b = sel._footer_buttons.get(id)
	if b != null:
		await _click_at(b.get_global_rect().get_center())
func _key(code: int) -> void:
	var ke := InputEventKey.new()
	ke.keycode = code
	ke.pressed = true
	Input.parse_input_event(ke)
	await process_frame
	await physics_frame
	ke.pressed = false
	Input.parse_input_event(ke)
	await _frames(2)
func _run() -> void:
	PrologueSave.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	await _frames(4)
	var vp: Vector2 = Vector2(root.size)
	var pro = main.prologue
	var sel = main.select_ui
	var hud = main.hud
	print("--- 1 开场提示去重 ---")
	var body: String = pro._opening_body.text
	_check("开场正文不含重复操作提示", not body.contains("F / Space 继续") and not body.contains("B 回看") and not body.contains("Esc 跳过"))
	_check("底部只有一处简洁提示", pro._opening_hint.text == PrologueConfig.OPENING_HINT and pro._opening_hint.visible)
	_check("开场提示在视口内", _inside(pro._opening_hint.get_global_rect(), vp))
	await _shot("hy5b_opening")
	_check("开场目标非村口标识期", hud.goal_label.text == PrologueConfig.GOAL_WAKE)
	print("--- 2 井边独立醒来 ---")
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check("进入井边阶段", pro.phase == 1 and pro.phase_name() == "PROLOGUE_WAKE")
	_check("井边目标清晰且为自动提示", hud.goal_label.text == PrologueConfig.WAKE_GOAL and hud.goal_label.text.contains("自动"))
	_check("底部提示为自动走向且无按F", hud.wake_hint_label.text == PrologueConfig.WAKE_AUTO_HINT and hud.wake_hint_label.visible and hud.f_prompt_label.text == "" and not hud.wake_hint_label.text.contains("按 F"))
	var exit_dist: float = Vector2(PrologueConfig.WAKE_EXIT_POS.x - PrologueConfig.WAKE_SPAWN_POS.x, PrologueConfig.WAKE_EXIT_POS.z - PrologueConfig.WAKE_SPAWN_POS.z).length()
	_check("出口距出生点 7~10m", exit_dist >= 7.0 and exit_dist <= 10.0)
	_check("井边井与光亮处标识可见", pro._marker_labels["well"].visible and pro._marker_labels["exit_light"].visible)
	_check("出口标牌标注自动", str(pro._marker_labels["exit_light"].text).contains("自动"))
	_check("井边不显示村口标识", not pro._marker_labels["memory_villager"].visible)
	_check("当前目标高亮圈显示", pro._step_ring != null and pro._step_ring.visible and pro._step_ring.position.distance_to(Vector3(PrologueConfig.WAKE_EXIT_POS.x, 0.06, PrologueConfig.WAKE_EXIT_POS.z)) < 0.05)
	_check("井边菸劇醒来提示", hud.narrator_label.text.contains("酒气先醒") or pro.narrator_text.contains("酒气先醒"))
	_check("井边底部提示不与角色/出口标牌重叠", _inside(hud.wake_hint_label.get_global_rect(), vp) and hud.wake_hint_label.get_global_rect().position.y > 540.0)
	await _shot("hy5b_wake")
	print("--- 3 井边→村口自动平滑过渡 ---")
	pro.wake_elapsed = PrologueConfig.WAKE_WAKEUP_BUFFER + 0.05
	main.player.global_position = PrologueConfig.WAKE_EXIT_POS
	await _frames(2)
	_check("进入自动过渡且黑幕遮罩生效", pro.transition_active and pro._fade_rect.visible and pro._fade_rect.color.a > 0.0)
	_check("过渡期隐藏交互提示", hud.f_prompt_label.text == "" and not hud.wake_hint_label.visible)
	_check("过渡时长 0.6~1.0s", PrologueConfig.FADE_OUT_TIME + PrologueConfig.FADE_HOLD_TIME + PrologueConfig.FADE_IN_TIME >= 0.6 and PrologueConfig.FADE_OUT_TIME + PrologueConfig.FADE_HOLD_TIME + PrologueConfig.FADE_IN_TIME <= 1.0)
	await _shot("hy5b_transition")
	for i in range(40):
		pro.tick(0.05)
	await _frames(3)
	_check("过渡结束进入村口", pro.phase == 3 and not pro.transition_active and not pro._fade_rect.visible)
	_check("村口目标=序章①", hud.goal_label.text == PrologueConfig.GOAL_STEP_A)
	_check("过渡后恢复 HUD 且无按F自动提示残留", hud.goal_label.visible and not hud.f_prompt_label.text.contains("光亮处"))
	print("--- 4 村口实体标识与高亮 ---")
	_check("失忆村民头顶牌可见且为当前高亮", pro._marker_labels["memory_villager"].visible and pro._marker_labels["memory_villager"].modulate.is_equal_approx(PrologueConfig.MARK_HIGHLIGHT_COLOR))
	_check("田埂假人/酒糟池弱化", pro._marker_labels["prologue_dummy"].modulate.is_equal_approx(PrologueConfig.MARK_DIM_COLOR) and pro._marker_labels["wine_pool"].modulate.is_equal_approx(PrologueConfig.MARK_DIM_COLOR))
	_check("陈老栓/告示牌/祠堂方向可辨", pro._marker_labels["chen"].visible and pro._marker_labels["notice"].visible and pro._marker_labels["hall"].visible)
	_check("标识文案含试打/西边", str(pro._marker_labels["prologue_dummy"].text).contains("可试打") and str(pro._marker_labels["wine_pool"].text).contains("西边"))
	_check("高亮圈在失忆村民脚下", pro._step_ring.visible and pro._step_ring.position.distance_to(Vector3(PrologueConfig.MEMORY_VILLAGER_POS.x, 0.06, PrologueConfig.MEMORY_VILLAGER_POS.z)) < 0.05)
	main.player.global_position = PrologueConfig.MEMORY_VILLAGER_POS + Vector3(0.0, 0.0, -4.0)
	main.camera_rig.yaw = 180.0
	await _frames(4)
	await _shot("hy5b_village_markers")
	print("--- 5 选角 Step1~5 纯鼠标 ---")
	_check("系统面板页签仍为五页签", pro.panel_tabs.size() == 5)
	pro.memory_talked = true
	pro.dummy_defeated = true
	pro.pool_bound = true
	pro.panel_demo_done = true
	pro.phase = 4
	pro.binding_active = false
	pro._refresh_village_task()
	pro.open_selection()
	await _frames(4)
	_check("选角打开时鼠标可见且不锁相机", sel.is_open and pro.mouse_mode_intended == Input.MOUSE_MODE_VISIBLE and main.camera_rig.input_locked)
	_check("无键盘选角提示", not sel._hint_label.text.contains("W/S") and not sel._hint_label.text.contains("Q/E") and not sel._hint_label.text.contains("Space") and not sel._hint_label.text.contains("A/D"))
	_check("Step1 标题", sel.step == 0 and sel.step_name() == "名号出身")
	await _shot("hy5b_step1")
	await _click_btn(sel, "gender_1")
	_check("纯鼠标点性别生效", sel.gender_index == 1)
	await _click_btn(sel, "name_0")
	_check("纯鼠标点预设名生效", sel.name_text() == "沈酩")
	await _click_btn(sel, "random_name")
	_check("随机名按钮生效", sel.name_index == PrologueConfig.NAME_CUSTOM_INDEX and sel.name_text() != "")
	await _click_btn(sel, "origin_1")
	_check("未开放出身点不动", sel.origin_index == 0)
	await _click_btn(sel, "next")
	await _frames(2)
	_check("Step2 流派衣衫", sel.step == 1 and sel.step_name() == "流派衣衫")
	await _shot("hy5b_step2")
	await _click_btn(sel, "school_1")
	await _click_btn(sel, "look_2")
	_check("纯鼠标选流派与外貌生效", sel.school_index == 1 and sel.appearance_index == 2)
	await _click_btn(sel, "next")
	await _frames(2)
	_check("Step3 天赋 10 选 3", sel.step == 2 and sel.talent_pick.size() == 0)
	_check("未满3下一步禁用并提示", sel._btn_next.disabled and sel._status_label.text.contains("3"))
	await _shot("hy5b_step3_block")
	await _click_btn(sel, "talent_0")
	await _click_btn(sel, "talent_1")
	await _click_btn(sel, "talent_2")
	_check("点满3个天赋后下一步可用", sel.talent_pick.size() == 3 and not sel._btn_next.disabled)
	await _shot("hy5b_step3")
	await _click_btn(sel, "next")
	await _frames(2)
	_check("Step4 初始10点分配", sel.step == 3 and sel.remaining_points() == 10)
	_check("未分完下一步禁用并提示", sel._btn_next.disabled and sel._status_label.text.contains("10"))
	await _shot("hy5b_step4_block")
	for i in range(4):
		await _click_btn(sel, "plus_hp")
	for i in range(3):
		await _click_btn(sel, "plus_atk")
	for i in range(3):
		await _click_btn(sel, "plus_spd")
	_check("加减号分满10点", sel.remaining_points() == 0 and not sel._btn_next.disabled)
	await _click_btn(sel, "minus_hp")
	_check("减号生效并提示未分完", sel.remaining_points() == 1 and sel._btn_next.disabled)
	await _click_btn(sel, "plus_hp")
	await _click_btn(sel, "points_reset")
	_check("重置本步加点生效", sel.remaining_points() == 10)
	for i in range(4):
		await _click_btn(sel, "plus_hp")
	for i in range(3):
		await _click_btn(sel, "plus_atk")
	for i in range(3):
		await _click_btn(sel, "plus_spd")
	await _shot("hy5b_step4")
	await _click_btn(sel, "next")
	await _frames(2)
	_check("Step5 确认摘要", sel.step == 4 and sel.can_confirm())
	_check("确认按钮文案", sel._btn_next.text == PrologueConfig.SELECT_CONFIRM_TEXT)
	await _shot("hy5b_step5")
	print("--- 6 Esc 可见响应 ---")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_check("Esc 从 Step5 返回 Step4 并提示", sel.step == 3 and sel._status_label.text == PrologueConfig.SELECT_BACK_TEXT)
	await _shot("hy5b_esc_back")
	for i in range(3):
		await _click_btn(sel, "prev")
	await _frames(2)
	_check("回到 Step1", sel.step == 0)
	await _key(KEY_ESCAPE)
	await _frames(2)
	_check("Step1 Esc 弹出取消确认", sel._popup.visible and sel._status_label.text == PrologueConfig.SELECT_POPUP_OPEN_TEXT)
	await _shot("hy5b_esc_popup")
	await _click_btn(sel, "popup_stay")
	_check("继续选角关闭弹窗", not sel._popup.visible and sel.is_open)
	await _click_btn(sel, "cancel")
	_check("取消按钮弹出确认", sel._popup.visible)
	await _click_btn(sel, "popup_exit")
	await _frames(2)
	_check("退出选角恢复鼠标捕获", not sel.is_open and pro.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED and not main.camera_rig.input_locked)
	_check("各步面板与按钮均在视口内", _inside(sel._panel.get_global_rect(), vp) and _inside(sel._btn_next.get_global_rect(), vp))
	var all_buttons_no_focus: bool = true
	for k in sel._content_buttons.keys():
		if (sel._content_buttons[k] as Button).focus_mode != Control.FOCUS_NONE:
			all_buttons_no_focus = false
	for k in sel._footer_buttons.keys():
		if (sel._footer_buttons[k] as Button).focus_mode != Control.FOCUS_NONE:
			all_buttons_no_focus = false
	_check("所有选角按钮不接受键盘焦点", all_buttons_no_focus and sel._btn_next.focus_mode == Control.FOCUS_NONE)
	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	PrologueSave.clear()
	quit(1 if fails.size() > 0 else 0)
