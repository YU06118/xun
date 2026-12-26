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

func _click(pos: Vector2) -> void:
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

func _rule_collected(rule_id: String) -> bool:
	for r in main.rule_system.rules:
		if str(r.get("id", "")) == rule_id:
			return bool(r.get("collected", false))
	return false

func _markers() -> Array:
	return main.prologue.get_entity_markers()

func _marker(id: String) -> Dictionary:
	for m in _markers():
		if str(m.get("id", "")) == id:
			return m
	return {}

func _run() -> void:
	PrologueSave.clear()
	print("=== VSlice-3D-5 修正版验收（鼠标选角/井边过渡/分步标识）===")

	main = await _spawn()
	var pro = main.prologue
	var sel = main.select_ui

	print("--- 1 开场：可跳过、10 秒上限、开局不自动对话 ---")
	_check("Pro/Select 构建", pro != null and sel != null)
	_check("初始阶段 PROLOGUE_INTRO", pro.phase == 0 and pro.phase_name() == "PROLOGUE_INTRO")
	_check("开场锁定且玩家已在井边场景", pro.opening_active and main.player.controls_locked and main.player.global_position.distance_to(PrologueConfig.WAKE_SPAWN_POS) < 0.3)
	_check("井边边界覆盖生效（不落回古村）", is_equal_approx(main.player.bounds_half.x, PrologueConfig.WAKE_BOUNDS_HALF.x) and is_equal_approx(main.player.bounds_center.x, PrologueConfig.WAKE_CENTER.x))
	_check("开场 3 页且正文非空", pro.opening_page_count == 3 and pro._opening_body.text.length() > 10)
	_check("开局不自动弹对话/开战", not main.dialogue_open and not main.boss.activated and not main.prologue_dummy.activated)
	await _key(KEY_J)
	await _key(KEY_K)
	_check("J/K 均无效果", main.player.attack_cd_timer <= 0.0 and main.player.dodge_cd_timer <= 0.0)
	await _key(KEY_ESCAPE)
	_check("Esc 跳过开场进入井边", not pro.opening_active and pro.opening_skipped and pro.phase == 1 and pro.phase_name() == "PROLOGUE_WAKE")
	_check("井边解锁操作且目标为走向光亮处", not main.player.controls_locked and main.hud.goal_label.text == PrologueConfig.WAKE_GOAL)
	_check("井边台词只出现一次（渐进第一句）", pro.narrator_text == str(PrologueConfig.WAKE_GUIDE_LINES[0]["text"]) and pro._wake_line_shown)
	pro._show_narrator(PrologueConfig.WAKE_LINE, "wake")
	var hist_before: int = pro.narrator_history.size()
	pro._show_narrator(PrologueConfig.WAKE_LINE, "wake")
	pro._show_narrator(PrologueConfig.WAKE_LINE, "wake")
	_check("重复开场提示不叠加", pro.narrator_history.size() == hist_before)
	_check("井边标识：井与光亮处可见、出口高亮", bool(_marker("well").get("visible", false)) and bool(_marker("exit_light").get("visible", false)) and bool(_marker("exit_light").get("highlighted", false)))
	_check("井边不显示村口实体标识", not bool(_marker("memory_villager").get("visible", true)))
	_check("10 秒上限仍有效（内部计时/自动解锁字段）", pro.opening_auto_unlocked or pro.opening_elapsed < PrologueConfig.OPENING_AUTO_UNLOCK_TIME)

	print("--- 2 井边距离 / 醒来缓冲 / 自动触发（不按 F） ---")
	var dist_se: float = PrologueConfig.WAKE_SPAWN_POS.distance_to(PrologueConfig.WAKE_EXIT_POS)
	_check("出生点与出口距离 14~18m", dist_se >= 14.0 and dist_se <= 18.0)
	_check("出生点远离触发圈", dist_se > PrologueConfig.WAKE_TRIGGER_RADIUS + 5.0)
	_check("井边无 F 提示（自动传送）", main.hud.f_prompt_label.text == "")
	pro.wake_elapsed = 0.0
	pro.tick(0.2)
	_check("醒来缓冲未满不触发", not pro.transition_active)
	await _tp(PrologueConfig.WAKE_SPAWN_POS + Vector3(0.0, 0.0, -0.6))
	await _frames(10)
	_check("轻动一步不触发", not pro.transition_active and pro.phase == 1)
	await _key(KEY_F)
	_check("按 F 不再触发传送", not pro.transition_active and pro.phase == 1)
	await _tp(PrologueConfig.WAKE_EXIT_POS + Vector3(0.0, 0.0, 2.4))
	pro.wake_elapsed = PrologueConfig.WAKE_WAKEUP_BUFFER + 0.1
	pro.tick(0.05)
	_check("缓冲满但未进光圈仍不触发", not pro.transition_active)
	await _tp(PrologueConfig.WAKE_EXIT_POS + Vector3(0.0, 0.0, 0.8))
	await _frames(2)
	if not pro.transition_active:
		pro.tick(0.05)
	_check("主动走进光圈自动触发并锁操作", pro.transition_active and pro.phase == 2 and main.player.controls_locked)
	_check("过渡黑屏层可见且锁相机", pro._fade_rect.visible and pro.camera_input_locked and main.camera_rig.input_locked)
	var tcount: int = pro.transition_count
	pro.start_transition_to_village()
	pro.tick(0.05)
	_check("过渡状态锁防一帧多次触发", pro.transition_count == tcount)
	pro.tick(0.4)
	_check("黑屏 hold 阶段瞬移到村口", pro.transition_phase == "hold" and main.player.global_position.distance_to(GameConfig.PLAYER_SPAWN_POS) < 0.3)
	_check("过渡时玩家已回到古村边界", is_equal_approx(main.player.bounds_center.x, 0.0) and is_equal_approx(main.player.bounds_half.x, GameConfig.BOUNDARY_X))
	pro.tick(0.2)
	pro.tick(0.5)
	await _frames(2)
	_check("淡入完成进入 VILLAGE_PROLOGUE", not pro.transition_active and pro.phase == 3 and not main.player.controls_locked)
	_check("过渡不留黑屏且相机解锁", not pro._fade_rect.visible and pro.transition_alpha <= 0.001 and not pro.camera_input_locked)
	_check("村口目标=序章①", main.hud.goal_label.text == PrologueConfig.GOAL_STEP_A and pro.village_step() == 0)

	print("--- 3 村口分步目标与实体标识 ---")
	_check("失忆村民高亮、假人/酒糟池弱化", bool(_marker("memory_villager").get("highlighted", false)) and bool(_marker("prologue_dummy").get("dimmed", false)) and bool(_marker("wine_pool").get("dimmed", false)))
	_check("陈老栓/告示牌/祠堂方向仍可见（非当前步骤）", bool(_marker("chen").get("visible", false)) and bool(_marker("notice").get("visible", false)) and bool(_marker("hall").get("visible", false)))
	_check("村口未绑定菸劇：系统HUD隐藏，目标为可选自由探索", not pro.pool_bound and not pro.mainline_started and main.hud_stage == GameConfig.HUD_STAGE_0 and main.hud.goal_label.text == PrologueConfig.GOAL_STEP_A)
	await _tp(PrologueConfig.MEMORY_VILLAGER_POS + Vector3(0.0, 0.0, 1.2))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("对话村民后进入序章②", pro.memory_talked and pro.village_step() == 1 and main.hud.goal_label.text == PrologueConfig.GOAL_STEP_B)
	_check("高亮切到田埂假人", bool(_marker("prologue_dummy").get("highlighted", false)) and bool(_marker("memory_villager").get("dimmed", false)))
	await _tp(PrologueConfig.PROLOGUE_DUMMY_POS + Vector3(1.5, 0.0, 0.0))
	_check("田埂假人靠近不自动激活（需按 F）", not main.prologue_dummy.activated)
	await _key(KEY_F)
	_check("按 F 才激活田埂假人", main.prologue_dummy.activated and main.prologue_dummy.collision_layer == GameConfig.LAYER_WORLD)
	var to_dummy: Vector3 = main.prologue_dummy.global_position - main.player.global_position
	to_dummy.y = 0.0
	for i in range(4):
		var to_now: Vector3 = main.prologue_dummy.global_position - main.player.global_position
		to_now.y = 0.0
		if to_now.length_squared() < 0.0001:
			to_now = to_dummy
		main.player.player_attacked.emit(main.player.global_position, to_now.normalized())
		await _frames(2)
		main.player.global_position = main.prologue_dummy.global_position - to_now.normalized() * 1.4
		await physics_frame
	_check("击杀后进入序章③", main.prologue_dummy.dead and pro.dummy_defeated and pro.village_step() == 2 and main.hud.goal_label.text == PrologueConfig.GOAL_STEP_C)
	_check("高亮切到酒糟池、假人灰化", bool(_marker("wine_pool").get("highlighted", false)) and bool(_marker("prologue_dummy").get("dimmed", false)))

	print("--- 4 酒糟池绑定 + Tab 面板演示 + 选角入口 ---")
	await _tp(GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0))
	await _key(KEY_F)
	_check("菸劇 4 句绑定开始", pro.binding_active and pro.narrator_speaker == "菸劇" and pro.binding_line_count() == 4)
	for i in range(4):
		await _key(KEY_F)
	_check("绑定完成且未提前打捞", pro.pool_bound and not pro.binding_active and not main.pool_checked and not main.recovered_broth_obtained)
	await _key(KEY_TAB)
	_check("Tab 打开面板并完成演示", main.rulebook_open and pro.panel_demo_done)
	await _key(KEY_TAB)
	await _key(KEY_F)
	_check("池边 F 打开选角并进入 SELECTING", sel.is_open and pro.phase == 5 and main.player.controls_locked)

	print("--- 5 选角输入锁：鼠标可见、相机/移动/攻击/闪避/C 全锁 ---")
	_check("鼠标为可见模式", pro.mouse_mode_intended == Input.MOUSE_MODE_VISIBLE and pro.camera_input_locked)
	_check("相机输入锁已开", pro.camera_input_locked and main.camera_rig.input_locked)
	var yaw0: float = main.camera_rig.yaw
	var pos0: Vector3 = main.player.global_position
	await _mouse_motion(Vector2(320.0, 0.0))
	await _key(KEY_Q)
	await _key(KEY_E)
	await _frames(2)
	_check("鼠标移动/Q/E 不再旋转相机", is_equal_approx(main.camera_rig.yaw, yaw0))
	await _key(KEY_W)
	await _frames(10)
	_check("WASD 不移动玩家", main.player.global_position.distance_to(pos0) < 0.05)
	await _click(Vector2(6.0, 6.0))
	await _key(KEY_SHIFT)
	await _key(KEY_C)
	await _frames(2)
	_check("左键/Shift/C 全部被选角吞掉", main.player.attack_cd_timer <= 0.0 and main.player.dodge_timer <= 0.0 and not main.pressure_verse_used)
	_check("所有选角按钮不接受键盘焦点", (sel._content_buttons["gender_0"] as Button).focus_mode == Control.FOCUS_NONE and (sel._footer_buttons["next"] as Button).focus_mode == Control.FOCUS_NONE)
	_check("面板/遮罩拦截鼠标（不穿透 3D）", sel._bg.mouse_filter == Control.MOUSE_FILTER_STOP and sel._panel.mouse_filter == Control.MOUSE_FILTER_STOP)

	print("--- 6 纯鼠标 5 步流程 ---")
	_check("默认第 1 步", sel.step == 0 and sel.step_name() == "名号出身")
	sel.debug_press("gender_1")
	_check("点击性别按钮生效并切到女名默认栖梧", sel.gender_index == 1 and sel.name_text() == "栖梧")
	sel.debug_press("name_0")
	_check("点击预设名字生效", sel.name_text() == "栖梧")
	sel.debug_press("origin_1")
	_check("灰显出身不可选并提示", sel.origin_index == 0 and sel.last_status.contains("未开放"))
	sel.debug_press("name_1")
	_check("预设名锁定：无自定义按钮/输入框", not sel._content_buttons.has("name_custom") and sel._name_edit == null and sel.name_text() == "归朴")
	sel.debug_press("next")
	_check("第 1 步 → 第 2 步", sel.step == 1 and sel.step_name() == "流派衣衫")
	sel.debug_press("school_0")
	sel.debug_press("look_1")
	_check("流派/衣衫点击生效", sel.school_index == 0 and sel.appearance_index == 1)
	sel.debug_press("next")
	_check("第 2 步 → 第 3 步", sel.step == 2 and sel.step_name() == "天赋")
	sel.debug_press("next")
	_check("天赋不足 3 不可下一步并提示", sel.step == 2 and sel.last_status.contains("天赋"))
	sel.debug_press("talent_0")
	sel.debug_press("talent_1")
	sel.debug_press("talent_2")
	_check("点选 3 天赋", sel.talent_pick.size() == 3)
	sel.debug_press("next")
	_check("第 3 步 → 第 4 步", sel.step == 3 and sel.step_name() == "属性")
	sel.debug_press("next")
	_check("点数未分完不可下一步并提示", sel.step == 3 and sel.last_status.contains("10 点"))
	for i in range(4):
		sel.debug_press("plus_hp")
	for i in range(3):
		sel.debug_press("plus_atk")
	for i in range(3):
		sel.debug_press("plus_spd")
	_check("+ 按钮分配满 10 点", sel.remaining_points() == 0)
	sel.debug_press("points_reset")
	_check("重置本步加点生效", sel.remaining_points() == 10)
	for i in range(4):
		sel.debug_press("plus_hp")
	for i in range(3):
		sel.debug_press("plus_atk")
	for i in range(3):
		sel.debug_press("plus_spd")
	sel.debug_press("minus_hp")
	_check("- 按钮可扣点", sel.remaining_points() == 1)
	sel.debug_press("plus_hp")
	_check("扣点后补满", sel.remaining_points() == 0)
	sel.debug_press("next")
	_check("第 4 步 → 第 5 步摘要", sel.step == 4 and sel.step_name() == "确认")

	print("--- 7 Esc：返回上一步 / 第 1 步取消确认 / 不卡死 ---")
	await _key(KEY_ESCAPE)
	_check("第 5 步 Esc 返回第 4 步", sel.step == 3 and sel.is_open)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	_check("连续 Esc 回到第 1 步", sel.step == 0 and sel.is_open)
	await _key(KEY_ESCAPE)
	_check("第 1 步 Esc 弹出取消确认", sel._popup.visible)
	await _key(KEY_ESCAPE)
	_check("弹窗内 Esc 关闭弹窗继续选角", not sel._popup.visible and sel.is_open)
	await _key(KEY_ESCAPE)
	sel.debug_press("popup_exit")
	await _frames(2)
	_check("退出选角回到 BOUND 且可再进", not sel.is_open and pro.phase == 4 and pro.camera_input_locked == false and not main.player.controls_locked)
	_check("退出后鼠标恢复捕获", pro.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED and not main.camera_rig.input_locked)
	_check("退出不丢已选数据", sel.talent_pick.size() == 3 and sel.name_text() == "归朴" and sel.remaining_points() == 0)
	_check("退出不推进第1章", not main.chen_talked and not main.recovered_broth_obtained and not pro.mainline_started)
	await _key(KEY_F)
	_check("池边 F 可重新进入选角", sel.is_open and pro.phase == 5)
	_check("重进保留已选数据与步骤", sel.talent_pick.size() == 3 and sel.name_text() == "归朴" and sel.remaining_points() == 0)

	print("--- 8 确认定下身份：应用 + 存档 + 恢复相机 ---")
	for i in range(4):
		sel.debug_press("next")
	_check("摘要页确认可用", sel.step == 4 and sel.can_confirm())
	sel.debug_press("next")
	await _frames(3)
	_check("确认后关闭选角并进入 MAINLINE", not sel.is_open and pro.mainline_started and pro.phase == 6)
	_check("相机恢复捕获与输入", not pro.camera_input_locked and not main.camera_rig.input_locked and pro.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED)
	_check("名字/性别/流派/天赋/属性已应用", pro.player_name == "归朴" and pro.gender == "女" and pro.school_name == "剑修" and pro.talents.size() == 3 and sel.remaining_points() == 0)
	_check("生命 132 / 攻击 25 / 攻速 0.88 / 减伤 0.85", main.player.max_hp == 132 and pro.attack_damage() == 25 and is_equal_approx(main.player.attack_cd_mult, 0.88) and is_equal_approx(main.player.damage_taken_mult, 0.85))
	_check("名字标签与衣衫颜色生效", pro.get_hooks()["player_name_label"] == "归朴" and main.player.normal_color.is_equal_approx(PrologueConfig.APPEARANCE[1]["color"]))
	_check("最小存档已写入", PrologueSave.exists() and pro.last_save_ok)
	_check("目标切到第1章主线", main.hud.goal_label.text == GameConfig.GOAL_START)
	_check("主线段隐藏序章实体标识", not bool(_marker("memory_villager").get("visible", true)))

	print("--- 9 第1章不回退 ---")
	await _tp(GameConfig.CHEN_POS + Vector3(0.0, 0.0, 1.4))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("陈老栓收录 R1-03/R1-04", main.chen_talked and _rule_collected("R1-03") and _rule_collected("R1-04"))
	await _tp(GameConfig.NOTICE_POS + Vector3(0.0, 0.0, 1.4))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("告示收录 R1-01/R1-02", main.notice_read and _rule_collected("R1-01") and _rule_collected("R1-02"))
	await _tp(GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("未达 100% 探索度时打捞被拒", not main.recovered_broth_obtained and main.chapter1.brew_ready == false)
	main.debug_complete_exploration()
	_check("调试快进把探索度补到 100%", main.chapter1.brew_ready and int(round(main.exploration_percent())) == 100)
	await _tp(GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("打捞后解锁二段跳/行当/压祟句", main.recovered_broth_obtained and main.player.double_jump_unlocked and main.duty_unlocked and main.pressure_verse_unlocked)
	_check("Boss 仍未自动开战", not main.boss.activated and main.phase == 0)

	print("--- 10 启动清旧档：不续接旧角色 / 回序章开场 ---")
	var old_name: String = pro.player_name
	_check("确认后主动写过存档", PrologueSave.exists() and pro.last_save_ok)
	await _free_main()
	main = await _spawn()
	pro = main.prologue
	sel = main.select_ui
	_check("启动先清掉旧存档", not PrologueSave.exists() and pro.startup_save_discarded)
	_check("启动不续接 MAINLINE，停在序章开场", not pro.resumed_from_save and not pro.mainline_started and pro.opening_active and pro.phase == 0)
	_check("旧角色/132 血/天赋/加点未生效", pro.player_name == "" and not pro.confirmed and pro.applied.is_empty() and pro.talents.is_empty() and pro.points.is_empty() and main.player.max_hp == GameConfig.PLAYER_MAX_HP and main.player.hp == GameConfig.PLAYER_MAX_HP and pro.player_name != old_name)
	_check("回到井边出生点且未自动进村", main.player.global_position.distance_to(PrologueConfig.WAKE_SPAWN_POS) < 0.3 and not pro.transition_active and main.chapter1.exploration_percent() == 0.0)
	pro.wipe_save_for_restart()
	_check("R 优先删档", not PrologueSave.exists() and pro.save_wiped_for_restart)
	await _free_main()
	main = await _spawn()
	pro = main.prologue
	_check("重开回序章开场且在井边", pro.opening_active and pro.phase == 0 and main.player.global_position.distance_to(PrologueConfig.WAKE_SPAWN_POS) < 0.3)
	_check("R 后出生点仍距出口 14m+", main.player.global_position.distance_to(PrologueConfig.WAKE_EXIT_POS) >= 14.0)
	pro.tick(0.8)
	_check("R 后原地停留不误触传送", not pro.transition_active and pro.phase == 0)
	_check("选角/假人/门禁全部复位", not pro.mainline_started and not main.prologue_dummy.dead and not main.chen_talked)
	pro.opening_elapsed = PrologueConfig.OPENING_AUTO_UNLOCK_TIME - 0.02
	await _frames(3)
	_check("10 秒上限自动解锁到井边", not pro.opening_active and pro.phase == 1 and pro.opening_auto_unlocked)

	print("--- 11 Hy 接口 / F10 导出 ---")
	var hooks: Dictionary = pro.get_hooks()
	var miss: Array[String] = []
	for k in PrologueConfig.HY_FIELDS:
		if not hooks.has(str(k)):
			miss.append(str(k))
	_check("Prologue hooks 覆盖全部字段", miss.is_empty())
	if not miss.is_empty():
		print("    missing: ", miss)
	var markers: Array = pro.get_entity_markers()
	var ids: Array = []
	for m in markers:
		ids.append(str(m.get("id", "")))
	_check("实体标识接口含 8 个唯一 ID", markers.size() == 8 and ids.has("memory_villager") and ids.has("exit_light") and ids.has("hall"))
	_check("标识含标签/半径/高亮/弱化/颜色", markers[0].has("label") and markers[0].has("radius") and markers[0].has("highlighted") and markers[0].has("dimmed") and markers[0].has("color"))
	var exp: Dictionary = main.export_ue_snapshot()
	_check("F10 导出成功", bool(exp.get("layout", {}).get("ok", false)))
	var layout_path: String = str(exp.get("layout", {}).get("path", ""))
	var layout: Dictionary = {}
	if layout_path != "" and FileAccess.file_exists(layout_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(layout_path))
		if typeof(parsed) == TYPE_DICTIONARY:
			layout = parsed
	var pflow: Dictionary = layout.get("flow", {}).get("prologue", {})
	_check("导出 7 个序章阶段", pflow.get("phases", []).size() == 7)
	_check("导出启动规则为清旧档从头开始", bool(pflow.get("startup", {}).get("fresh_on_launch", false)) and not bool(pflow.get("startup", {}).get("resume_from_save", true)) and str(pflow.get("save", {}).get("startup_rule", "")).contains("启动"))
	_check("导出井边/过渡/分步目标/标识", pflow.has("wake") and pflow.has("transition") and pflow.get("village_steps", {}).get("steps", []).size() == 3 and pflow.get("entity_markers", {}).get("ids", []).size() == 8)
	var wake: Dictionary = pflow.get("wake", {})
	_check("导出井边距离/自动触发/无 F/缓冲", is_equal_approx(float(wake.get("spawn_exit_distance", 0.0)), PrologueConfig.WAKE_SPAWN_EXIT_DISTANCE) and bool(wake.get("auto_transition", false)) and not bool(wake.get("f_interact", true)) and is_equal_approx(float(wake.get("wakeup_buffer", 0.0)), 0.5) and is_equal_approx(float(wake.get("trigger_radius", 0.0)), 1.5))
	_check("过渡 0.6~1.0s 且单次触发锁", float(pflow.get("transition", {}).get("total", 0.0)) >= 0.6 and float(pflow.get("transition", {}).get("total", 0.0)) <= 1.0 and bool(pflow.get("transition", {}).get("single_trigger_guard", false)))
	_check("导出选角 5 步 + 纯鼠标 + 输入锁", pflow.get("selection", {}).get("step_count", 0) == 5 and bool(pflow.get("selection", {}).get("mouse_only", false)) and bool(pflow.get("selection", {}).get("input_lock", {}).get("camera_mouse_motion", false)))
	_check("导出仍保留第1章规则/报应/土地庙/规则簿", layout.get("flow", {}).has("rules") and layout.get("flow", {}).has("retribution") and layout.get("flow", {}).has("temple") and layout.get("flow", {}).has("rulebook"))

	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	PrologueSave.clear()
	quit(1 if fails.size() > 0 else 0)
