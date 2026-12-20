extends SceneTree
## UI 模块自测（可被 headless --script 直接运行）：
## 1) 实例化主菜单/对话/暂停/系统面板/HUD，不接任何信号也不报错；
## 2) 驱动关键接口：主菜单信号、对话逐字与推进、选项回调、暂停菜单 5 槽存读档、系统面板五页签与规矩标注切换；
## 3) HUD 所有 Control 的 mouse_filter 均为 IGNORE；缺表缺数据时页面不崩溃。
## 注意：--script 模式下不把 autoload 注册为编译期全局名，统一用 root.get_node_or_null("Xxx") 取。

var _failures: Array = []
var _checks: int = 0

var _gs: Node
var _qm: Node
var _rm: Node
var _sm: Node
var _dt: Node


func _initialize() -> void:
	call_deferred("_run")
	# 看门狗：脚本中途解析/运行错误导致协程中断时，避免 headless 进程永久挂起
	create_timer(45.0).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("==== UI test TIMEOUT（可能因脚本错误中断） ====")
	quit(2)


func _ok(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  [PASS] " + label)
	else:
		_failures.append(label)
		print("  [FAIL] " + label)


func _settle(frames: int = 2) -> void:
	for i in range(frames):
		await process_frame


func _run() -> void:
	print("==== UI test begin ====")
	await _settle(2)
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	_rm = root.get_node_or_null("RuleManager")
	_sm = root.get_node_or_null("SaveManager")
	_dt = root.get_node_or_null("DataTables")
	_ok(_gs != null and _qm != null and _rm != null and _sm != null and _dt != null, "autoload 已加载")
	if _gs == null or _qm == null or _rm == null or _sm == null:
		print("FAILED: autoload 缺失，无法继续")
		quit(1)
		return

	# ---------- 0. 基础数据状态 ----------
	_gs.call("reset")
	_qm.call("reset")
	_rm.call("reset")
	_rm.call("enter_domain", "area_01")
	_qm.call("accept", "q1_01")
	_gs.call("set_intoxication", 45.0)

	# ---------- 1. 主菜单 ----------
	print("[1] MainMenu")
	var menu: Node = load("res://scripts/ui/main_menu.gd").new()
	_ok(true, "MainMenu 未连接信号即可实例化")
	root.add_child(menu)
	await _settle(2)
	_ok(menu.call("is_open"), "MainMenu 默认打开")
	var startup: Array = []
	menu.start_requested.connect(func(): startup.append("start"))
	menu.continue_requested.connect(func(): startup.append("continue"))
	menu.quit_requested.connect(func(): startup.append("quit"))
	var start_btn: Button = _find_button(menu, "StartButton")
	var cont_btn: Button = _find_button(menu, "ContinueButton")
	var quit_btn: Button = _find_button(menu, "QuitButton")
	_ok(start_btn != null and cont_btn != null and quit_btn != null, "MainMenu 包含开始/继续/退出按钮")
	if start_btn != null:
		start_btn.pressed.emit()
	if quit_btn != null:
		quit_btn.pressed.emit()
	_ok(startup == ["start", "quit"], "MainMenu 发射 start_requested / quit_requested")
	menu.call("close")
	_ok(not menu.call("is_open"), "MainMenu close() 后关闭")
	menu.call("open")
	_ok(menu.call("is_open"), "MainMenu open() 后打开")
	menu.queue_free()
	await _settle(1)

	# ---------- 2. 对话 ----------
	print("[2] DialogueBox")
	var dlg: Node = load("res://scripts/ui/dialogue_box.gd").new()
	root.add_child(dlg)
	await _settle(2)
	_ok(not dlg.call("is_active"), "DialogueBox 初始不激活")
	var finished_count: Array = [0]
	var cb_count: Array = [0]
	dlg.dialogue_finished.connect(func(): finished_count[0] += 1)
	dlg.call("show_dialogue", "菸劇", ["喂，醒醒。老子在你酒葫芦里。", "别看了，葫芦里没酒。"], func(): cb_count[0] += 1)
	_ok(dlg.call("is_active"), "show_dialogue 后 is_active() == true")
	await _settle(1)
	dlg.set("_mouse_guard", 0.0)
	# 第一句：先补全，再推进到第二句
	dlg.call("advance")
	dlg.call("advance")
	dlg.set("_mouse_guard", 0.0)
	dlg.call("advance")   # 补全第二句
	dlg.set("_mouse_guard", 0.0)
	dlg.call("advance")   # 结束
	_ok(finished_count[0] == 1 and cb_count[0] == 1, "对话推进结束发 dialogue_finished 并调用 on_finished")
	_ok(not dlg.call("is_active"), "对话结束 is_active() == false")
	# | 分隔字符串
	dlg.call("show_dialogue", "陈老栓", ["第一句|第二句|第三句"])
	_ok(dlg.call("is_active") and (dlg.get("_lines") as Array).size() == 3, "show_dialogue 支持 | 分隔多句")
	dlg.call("hide_box")
	dlg.call("show_dialogue", "陈老栓", "甲|乙")
	_ok(dlg.call("is_active") and (dlg.get("_lines") as Array).size() == 2, "show_dialogue 容忍纯字符串 lines")
	dlg.call("hide_box")
	_ok(not dlg.call("is_active"), "hide_box() 后不激活")
	# 选项
	var picked: Array = []
	dlg.call("show_choices", "喝不喝？", ["喝", "不喝"], func(idx, _opt): picked.append(idx))
	_ok(dlg.call("is_active"), "show_choices 后激活")
	dlg.call("_on_option_pressed", 1)
	_ok(picked == [1] and not dlg.call("is_active"), "选项回调收到 index，并自动收起")
	dlg.queue_free()
	await _settle(1)

	# ---------- 3. 暂停菜单 / 存档 ----------
	print("[3] PauseMenu")
	var pm: Node = load("res://scripts/ui/pause_menu.gd").new()
	root.add_child(pm)
	await _settle(2)
	_ok(not pm.call("is_open"), "PauseMenu 初始关闭")
	pm.call("open")
	_ok(pm.call("is_open"), "PauseMenu open() 后打开")
	var ev_log: Array = []
	pm.resume_requested.connect(func(): ev_log.append("resume"))
	pm.saved.connect(func(slot): ev_log.append("saved:" + str(slot)))
	pm.loaded.connect(func(slot): ev_log.append("loaded:" + str(slot)))
	pm.quit_to_title_requested.connect(func(): ev_log.append("title"))
	pm.quit_game_requested.connect(func(): ev_log.append("quit"))
	# 5 槽按钮存在
	var slot_ok: bool = true
	for i in range(1, 6):
		if _find_button(pm, "Slot%d" % i) == null or _find_button(pm, "Save%d" % i) == null or _find_button(pm, "Load%d" % i) == null:
			slot_ok = false
	_ok(slot_ok, "PauseMenu 存在 5 个槽位及其 存/读 按钮")
	# 保存 slot_2
	(_gs.get("hero") as Dictionary)["hp"] = 123
	pm.call("_on_save_slot", "slot_2")
	_ok(_sm.call("has_save", "slot_2"), "SaveManager.save_game('slot_2') 写入成功")
	_ok(ev_log.has("saved:slot_2"), "PauseMenu 发 saved(slot_2)")
	# 改动状态后读档
	(_gs.get("hero") as Dictionary)["hp"] = 1
	pm.call("_on_load_slot", "slot_2")
	_ok(int((_gs.get("hero") as Dictionary).get("hp", 0)) == 123, "读取存档恢复 GameState.hero.hp")
	_ok(ev_log.has("loaded:slot_2"), "PauseMenu 发 loaded(slot_2)")
	# 空槽读取不崩、不发 loaded
	pm.call("_on_load_slot", "slot_5")
	_ok(not ev_log.has("loaded:slot_5"), "空槽读取被拒绝")
	_find_button(pm, "ResumeButton").pressed.emit()
	_find_button(pm, "TitleButton").pressed.emit()
	_find_button(pm, "QuitButton").pressed.emit()
	_ok(ev_log.has("resume") and ev_log.has("title") and ev_log.has("quit"), "PauseMenu 发 resume/title/quit 信号")
	pm.call("close")
	_ok(not pm.call("is_open"), "PauseMenu close() 后关闭")
	pm.queue_free()
	await _settle(1)
	# 清理测试存档
	for slot in ["slot_1", "slot_2", "slot_3", "slot_4", "slot_5"]:
		if _sm.call("has_save", slot):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://saves/%s.json" % slot))

	# ---------- 4. 系统面板 ----------
	print("[4] SystemPanel")
	_rm.call("collect_rule", "R1-01")
	_rm.call("collect_rule", "R1-02")
	_rm.call("set_mark", "R1-02", "doubt")
	_rm.call("report_violation", "R1-01")
	_gs.call("unlock_ability", "wine_sense")
	var sp: Node = load("res://scripts/ui/system_panel.gd").new()
	root.add_child(sp)
	await _settle(2)
	_ok(not sp.call("is_open"), "SystemPanel 初始关闭")
	sp.call("open")
	_ok(sp.call("is_open"), "SystemPanel open() 后打开")
	var tab_names: Array = []
	for i in range(5):
		sp.call("set_tab", i)
		await _settle(1)
		var tb: Button = _find_button(sp, "Tab%d" % i)
		if tb != null:
			tab_names.append(tb.text)
	_ok(tab_names == ["属性境界", "任务", "成就", "图鉴", "规矩"], "SystemPanel 五个页签名称与顺序正确")
	sp.call("set_tab", 4)
	await _settle(1)
	var label_texts: Array = []
	_collect_labels(sp, label_texts)
	var mark_buttons_1: Array = []
	var mark_buttons_2: Array = []
	for rid in ["R1-01", "R1-02"]:
		for m in ["unverified", "doubt", "followed", "crossed"]:
			var b: Button = _find_button(sp, "Mark_%s_%s" % [rid, m])
			if b != null:
				if rid == "R1-01":
					mark_buttons_1.append(b)
				else:
					mark_buttons_2.append(b)
	_ok(mark_buttons_1.size() == 4 and mark_buttons_2.size() == 4, "规矩页包含 4 档标注按钮（2 条规则 × 4）")
	var found_rule_text: bool = false
	for row_v in _rm.call("get_journal_entries", "area_01"):
		if row_v is Dictionary:
			var t: String = str((row_v as Dictionary).get("text", ""))
			if t != "" and label_texts.has(t):
				found_rule_text = true
				break
	_ok(found_rule_text, "规矩页显示规则原文")
	# 点击标注切换
	_find_button(sp, "Mark_R1-01_followed").pressed.emit()
	await _settle(1)
	_ok(str((_rm.get("collected_rules") as Dictionary)["R1-01"]["mark"]) == "followed", "点击「照做」调用 RuleManager.set_mark 成功")
	_find_button(sp, "Mark_R1-01_crossed").pressed.emit()
	await _settle(1)
	_ok(str((_rm.get("collected_rules") as Dictionary)["R1-01"]["mark"]) == "crossed", "点击「已划掉」切换标注成功")
	# 标注切换后规矩页重绘仍能找到按钮
	_ok(_find_button(sp, "Mark_R1-01_crossed") != null, "标注切换后规矩页重绘成功")
	# 切换追踪
	sp.call("set_tab", 1)
	await _settle(1)
	_ok(sp.call("is_open"), "任务页正常渲染")
	sp.call("close")
	_ok(not sp.call("is_open"), "SystemPanel close() 后关闭")
	sp.call("toggle")
	_ok(sp.call("is_open"), "SystemPanel toggle() 重新打开")
	sp.call("close")
	sp.queue_free()
	await _settle(1)
	_rm.call("clear_retribution_at_shrine")

	# ---------- 5. HUD ----------
	print("[5] GameHud")
	var hud: Node = load("res://scripts/ui/hud.gd").new()
	root.add_child(hud)
	await _settle(2)
	_ok(true, "GameHud 未连接信号可实例化")
	# 所有 Control mouse_filter == IGNORE
	var bad: Array = []
	_check_mouse_ignore(hud, bad)
	_ok(bad.is_empty(), "HUD 内所有 Control 的 mouse_filter 均为 IGNORE（若失败：%s）" % str(bad))
	hud.call("show_toast", "测试 Toast", 0.2)
	hud.call("show_toast", "第二条", 0.2)
	hud.call("set_interact_hint", "按 F 与 陈老栓 交谈")
	hud.call("show_system_line", "手别抖。打它下巴。", 0.2)
	hud.call("refresh")
	await _settle(2)
	var toast_box: Node = hud.get("_toast_box")
	_ok(toast_box.get_child_count() == 2, "show_toast 生成 2 条 Toast")
	var hint_panel: Control = hud.get("_hint_panel")
	var hint_label: Label = hud.get("_hint_label")
	_ok(hint_panel.visible and hint_label.text == "按 F 与 陈老栓 交谈", "set_interact_hint 更新提示")
	var sys_panel: Control = hud.get("_sys_panel")
	_ok(sys_panel.visible, "show_system_line 显示菸劇字幕")
	hud.call("set_interact_hint", "")
	_ok(not hint_panel.visible, "空串隐藏交互提示")
	_gs.call("set_intoxication", 90.0)
	await _settle(2)
	var intox_bar: Control = hud.get("_intox_bar")
	_ok(is_equal_approx(float(intox_bar.get("value")), float(_gs.get("intoxication"))), "HUD 醉意条跟随 GameState.intoxication")
	await _settle(40)
	_ok(not sys_panel.visible, "菸劇字幕到期自动隐藏")
	(_gs.get("hero") as Dictionary)["hp"] = 321
	(_gs.get("hero") as Dictionary)["max_hp"] = 1000
	hud.call("refresh")
	await _settle(1)
	var hp_text: Label = hud.get("_hp_text")
	_ok(hp_text.text == "321 / 1000", "HUD HP 文本随 refresh 更新")
	# 报应暗记时 HUD 显示倒计时
	_rm.call("report_violation", "R1-01")
	await _settle(13)
	var ret_label: Label = hud.get("_ret_label")
	_ok(ret_label.visible, "有报应暗记时 HUD 显示倒计时")
	hud.queue_free()
	await _settle(1)
	_rm.call("clear_retribution_at_shrine")

	# ---------- 6. 缺数据/空状态 ----------
	print("[6] fallback")
	_gs.call("reset")
	_qm.call("reset")
	_rm.call("reset")
	var empty_panel: Node = load("res://scripts/ui/system_panel.gd").new()
	root.add_child(empty_panel)
	await _settle(2)
	empty_panel.call("open")
	for i in range(5):
		empty_panel.call("set_tab", i)
		await _settle(1)
	_ok(empty_panel.call("is_open"), "空状态（无任务/无规则）五页签均不崩溃")
	empty_panel.call("close")
	empty_panel.queue_free()
	await _settle(1)

	print("==== UI test done: checks=%d failures=%d ====" % [_checks, _failures.size()])
	if not _failures.is_empty():
		print("FAILED: " + str(_failures))
		quit(1)
	else:
		quit(0)


# ============================================================ 遍历辅助

func _find_button(node: Node, btn_name: String) -> Button:
	if node is Button and node.name == btn_name:
		return node
	for child in node.get_children():
		var res: Button = _find_button(child, btn_name)
		if res != null:
			return res
	return null


func _collect_labels(node: Node, out: Array) -> void:
	if node is Label:
		out.append((node as Label).text)
	for child in node.get_children():
		_collect_labels(child, out)


func _check_mouse_ignore(node: Node, bad: Array) -> void:
	if node is Control:
		if (node as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			bad.append(str(node.get_path()))
	for child in node.get_children():
		_check_mouse_ignore(child, bad)
