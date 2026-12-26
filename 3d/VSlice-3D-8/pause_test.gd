extends SceneTree


const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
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

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame

func _key(k: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = k
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	await physics_frame
	var up := InputEventKey.new()
	up.keycode = k
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame
	await physics_frame

func _mouse_motion(rel: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.relative = rel
	Input.parse_input_event(mm)
	await process_frame
	await process_frame

func _tp(pos: Vector3) -> void:
	main.player.global_position = pos
	main.player.velocity = Vector3.ZERO
	await physics_frame
	await process_frame

func _spawn() -> Node3D:
	var m: Node3D = MAIN_SCENE.instantiate()
	root.add_child(m)
	await physics_frame
	await process_frame
	await process_frame
	return m

func _free_main() -> void:
	if main != null and is_instance_valid(main):
		main.queue_free()
		await process_frame
		await physics_frame

func _to_village() -> void:
	main.prologue.debug_complete_opening()
	main.prologue.debug_complete_wake()
	await _frames(2)

func _run() -> void:
	PrologueSave.clear()
	print("=== VSlice-3D-5 暂停/设置面板验收 ===")

	main = await _spawn()
	var pro = main.prologue
	var pause = main.pause_menu
	await _to_village()

	print("--- 1 正常游玩 Esc 弹暂停（不退出） ---")
	_check("暂停层已构建且默认关闭", pause != null and not pause.is_open and not paused)
	await _key(KEY_ESCAPE)
	_check("Esc 打开暂停而非退出", pause.is_open and paused and is_instance_valid(main))
	_check("暂停时鼠标可见意图 + 相机锁", pause.mouse_mode_intended == Input.MOUSE_MODE_VISIBLE and main.camera_rig.input_locked)
	_check("暂停层自身可处理（ALWAYS）", pause.can_process() and pause.process_mode == Node.PROCESS_MODE_ALWAYS)

	print("--- 2 暂停完全冻结：玩家/Boss/规则/祟醒/相机 ---")
	var pos0: Vector3 = main.player.global_position
	var yaw0: float = main.camera_rig.yaw
	main.player.attack_cd_timer = 1.0
	main.rule_system.mark_layers = 1
	main.rule_system.mark_timer = 5.0
	main.frenzy_active = true
	main.frenzy_timer = 4.0
	var mark0: float = main.rule_system.mark_timer
	var frenzy0: float = main.frenzy_timer
	await _key(KEY_W)
	await _mouse_motion(Vector2(180.0, 0.0))
	await _key(KEY_Q)
	await _frames(12)
	_check("玩家完全冻结（移动/攻击计时）", main.player.global_position.distance_to(pos0) < 0.001 and is_equal_approx(main.player.attack_cd_timer, 1.0))
	_check("报应暗记/祟醒计时冻结", is_equal_approx(main.rule_system.mark_timer, mark0) and is_equal_approx(main.frenzy_timer, frenzy0))
	_check("相机旋转冻结", is_equal_approx(main.camera_rig.yaw, yaw0))
	_check("玩家/Boss/序章/主控均不可处理", not main.player.can_process() and not main.boss.can_process() and not pro.can_process() and not main.can_process())

	print("--- 3 Esc / 继续恢复；鼠标不立刻乱转 ---")
	await _key(KEY_ESCAPE)
	_check("暂停内 Esc 关闭并恢复", not pause.is_open and not paused and pause.resume_count >= 1)
	_check("恢复后鼠标捕获意图 + 相机解锁", pause.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED and not main.camera_rig.input_locked)
	var yaw_resume: float = main.camera_rig.yaw
	await _mouse_motion(Vector2(260.0, 0.0))
	_check("恢复瞬间鼠标不立刻转相机", is_equal_approx(main.camera_rig.yaw, yaw_resume))
	main.camera_rig._resume_guard = 0.0
	await _mouse_motion(Vector2(120.0, 0.0))
	_check("保护期过后鼠标可正常转相机", not is_equal_approx(main.camera_rig.yaw, yaw_resume))
	main.rule_system.mark_layers = 0
	main.rule_system.mark_timer = 0.0
	main.frenzy_active = false
	main.frenzy_timer = 0.0

	print("--- 4 最小设置：灵敏度 / 主音量 / 按钮回调 ---")
	main.open_pause()
	await _frames(2)
	var s0: float = main.get_mouse_sensitivity()
	pause._on_sens_plus()
	pause._on_sens_plus()
	_check("灵敏度 + 生效", is_equal_approx(main.get_mouse_sensitivity(), minf(3.0, s0 + 0.2)))
	pause._on_sens_reset()
	_check("灵敏度重置为 1.0", is_equal_approx(main.get_mouse_sensitivity(), 1.0) and is_equal_approx(main.camera_rig.sensitivity_mult, 1.0))
	pause._on_sens_minus()
	_check("灵敏度 - 生效", is_equal_approx(main.get_mouse_sensitivity(), 0.9))
	pause._on_volume_changed(40.0)
	_check("主音量写回 Master 总线", is_equal_approx(main.get_master_volume_percent(), 40.0) and is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.4)))
	_check("按钮回调已连接且可点击", pause._btn_continue.focus_mode == Control.FOCUS_NONE and pause._btn_restart.pressed.get_connections().size() > 0 and pause._btn_quit.pressed.get_connections().size() > 0)
	var ph: Dictionary = main.get_pause_hooks()
	_check("Hy 暂停 hooks 字段完整", ph.has("paused") and ph.has("pause_open") and ph.has("mouse_sensitivity") and ph.has("master_volume_percent") and ph.get("callbacks", {}).has("restart") and ph.get("esc_policy", {}).size() >= 6)

	print("--- 5 暂停中 R：解除暂停 + 删档 + 请求重载 ---")
	PrologueSave.save_dict({"prologue_done": true, "selection": pro.applied.duplicate(true)})
	var had_save: bool = PrologueSave.exists()
	main.pause_restart_pending = false
	main.restart_from_pause(false)
	await _frames(2)
	_check("R 先解除 paused 并隐藏暂停层", not paused and not pause.is_open)
	_check("R 标记重玩并恢复鼠标捕获意图", main.pause_restart_pending and pause.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED)
	_check("R 删除最小存档（有档时）", not had_save or not PrologueSave.exists())

	print("--- 6 Esc 优先级：开场/选角/规则簿/对话不弹暂停 ---")
	await _free_main()
	main = await _spawn()
	pro = main.prologue
	pause = main.pause_menu
	await _key(KEY_ESCAPE)
	_check("开场的 Esc 只跳过，不弹暂停", not pro.opening_active and not pause.is_open and not paused)
	pro.debug_complete_wake()
	await _frames(2)
	var opened: bool = pro.debug_open_selection(true)
	_check("选角已打开", opened and main.select_ui.is_open)
	await _key(KEY_ESCAPE)
	_check("选角第 1 步 Esc 只弹取消，不弹暂停", not pause.is_open and not paused and main.select_ui._popup.visible)
	main.select_ui.debug_press("popup_exit")
	await _frames(2)
	await _key(KEY_TAB)
	_check("Tab 打开规则簿/系统面板", main.rulebook_open)
	await _key(KEY_ESCAPE)
	_check("规则簿 Esc 只关闭，不弹暂停", not main.rulebook_open and not pause.is_open and not paused)
	await _tp(PrologueConfig.MEMORY_VILLAGER_POS + Vector3(0.0, 0.0, 1.2))
	await _key(KEY_F)
	_check("村民对话已打开", main.dialogue_open)
	await _key(KEY_ESCAPE)
	_check("对话 Esc 只关闭，不弹暂停", not main.dialogue_open and not pause.is_open and not paused)

	print("--- 7 过渡期间暂停：冻结过渡计时 ---")
	await _free_main()
	main = await _spawn()
	pro = main.prologue
	pause = main.pause_menu
	pro.debug_complete_opening()
	await _frames(1)
	pro.wake_elapsed = PrologueConfig.WAKE_WAKEUP_BUFFER + 0.1
	await _tp(PrologueConfig.WAKE_EXIT_POS + Vector3(0.0, 0.0, 0.8))
	await _frames(2)
	if not pro.transition_active:
		pro.tick(0.05)
	_check("自动过渡已开始", pro.transition_active and pro.phase == 2)
	await _key(KEY_ESCAPE)
	_check("过渡中 Esc 可暂停", pause.is_open and paused)
	var tt0: float = pro.transition_timer
	var ta0: float = pro.transition_alpha
	await _frames(12)
	_check("过渡计时/透明度冻结", is_equal_approx(pro.transition_timer, tt0) and is_equal_approx(pro.transition_alpha, ta0))
	pause.resume()
	await _frames(2)
	for i in range(30):
		pro.tick(0.05)
	await _frames(2)
	_check("恢复后过渡可完成进村口", pro.phase == 3 and not pro.transition_active)

	print("--- 8 F10 导出 flow.pause ---")
	var exp: Dictionary = main.export_ue_snapshot()
	_check("F10 导出成功", bool(exp.get("layout", {}).get("ok", false)))
	var layout: Dictionary = {}
	var lp: String = str(exp.get("layout", {}).get("path", ""))
	if lp != "" and FileAccess.file_exists(lp):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(lp))
		if typeof(parsed) == TYPE_DICTIONARY:
			layout = parsed
	var pf: Dictionary = layout.get("flow", {}).get("pause", {})
	_check("flow.pause：开关/Esc 优先级/冻结/鼠标/设置", bool(pf.get("enabled", false)) and pf.get("esc_priority", []).size() >= 6 and pf.get("freeze", []).size() >= 8)
	_check("flow.pause：设置仅灵敏度+音量且重玩解除暂停", pf.get("settings", {}).get("sensitivity", {}).get("max", 0) == 3.0 and pf.get("settings", {}).get("volume", {}).get("bus", "") == "Master" and bool(pf.get("restart_clears_pause", false)))
	_check("导出仍保留序章/第1章字段", layout.get("flow", {}).has("prologue") and layout.get("flow", {}).has("rules") and layout.get("flow", {}).has("boss"))

	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	paused = false
	PrologueSave.clear()
	quit(1 if fails.size() > 0 else 0)
