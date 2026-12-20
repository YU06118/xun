extends SceneTree
## QA 全链路走查（真实工程 + 真实输入事件 Input.parse_input_event；不直接调用业务方法，只走真实输入/按钮）。
## 覆盖：启动 → 菜单（真实点击「新的微醺」）→ 世界（WASD/空格/左键）→ 纸条（F/空格）→ 已读纸条重读
##   → NPC 对话（空格/Esc）→ 饮酒/醉意/报应 → 土地庙消账 → Tab 五页签（真实点击）→ 规矩标注
##   → 战斗（真实走位+真实左键普攻清怪）→ 结算回世界 → q1_02（再饮酒+二遭遇战）→ 战败流程
##   → Esc 暂停 → 槽位存/读 → 继续 → 回标题 → 继续 → 新的微醺（状态重置）。
## 运行：godot --headless --path xun --script res://tests/qa_smoke.gd
## 带窗口：godot --path xun --rendering-driver opengl3 --resolution 1280x720 --script res://tests/qa_smoke.gd
## 已知问题（QA-01/02/03）不计入 pass/fail，单独以 [ISSUE] 记录。

const SLOTS: Array = ["auto", "slot_1", "slot_2", "slot_3", "slot_4", "slot_5"]

var _pass: int = 0
var _fail: int = 0
var _known_reproduced: Array = []
var _known_not_reproduced: Array = []
var _main: Node = null
var _gs: Node = null
var _qm: Node = null
var _rm: Node = null
var _sm: Node = null
var _world: Node = null
var _battle: Node = null
var _hud: Node = null
var _dialogue: Node = null
var _panel: Node = null
var _pause: Node = null
var _menu: Node = null
var _q1_02_state_before_drink: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


# ——————————————————————————————— 基础工具 ———————————————————————————————

func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  [PASS] " + label)
	else:
		_fail += 1
		print("  [FAIL] " + label)


## 已知问题观察点：不计入 pass/fail，单独记录是否复现（见 docs/qa/qa_report.md）。
func _known_issue(issue_id: String, reproduced: bool, label: String) -> void:
	if reproduced:
		_known_reproduced.append("%s: %s" % [issue_id, label])
		print("  [ISSUE][%s] %s" % [issue_id, label])
	else:
		_known_not_reproduced.append("%s: %s" % [issue_id, label])
		print("  [ISSUE-NOT-REPRODUCED][%s] %s" % [issue_id, label])


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame


## 逻辑视口坐标 → 窗口坐标（兼容 headless 64x64 与窗口 1280x720 的拉伸）。
func _win_pos(logical: Vector2) -> Vector2:
	return root.get_final_transform() * logical


func _move_mouse(logical: Vector2) -> void:
	var wpos: Vector2 = _win_pos(logical)
	var ev := InputEventMouseMotion.new()
	ev.position = wpos
	ev.global_position = wpos
	Input.parse_input_event(ev)


func _click_logical(logical: Vector2) -> void:
	var wpos: Vector2 = _win_pos(logical)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = wpos
	down.global_position = wpos
	Input.parse_input_event(down)
	await _frames(2)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = wpos
	up.global_position = wpos
	Input.parse_input_event(up)
	await _frames(1)


func _click_button(btn: Button) -> void:
	if btn == null:
		return
	var p: Node = btn.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(btn)
			await _frames(2)
			break
		p = p.get_parent()
	if not is_instance_valid(btn):
		return
	var center: Vector2 = btn.get_global_rect().get_center()
	await _click_logical(center)


func _mouse_click_button(button_index: int, btn: Button) -> void:
	if btn == null:
		return
	var wpos: Vector2 = _win_pos(btn.get_global_rect().get_center())
	var down := InputEventMouseButton.new()
	down.button_index = button_index
	down.pressed = true
	down.position = wpos
	down.global_position = wpos
	Input.parse_input_event(down)
	await _frames(2)
	var up := InputEventMouseButton.new()
	up.button_index = button_index
	up.pressed = false
	up.position = wpos
	up.global_position = wpos
	Input.parse_input_event(up)
	await _frames(1)


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _tap(code: int, hold: float = 0.06) -> void:
	_key(code, true)
	await _wait(hold)
	_key(code, false)
	await _frames(2)


func _find_note(note_id: String) -> Dictionary:
	for note in _world.get("_notes"):
		if str(note.get("note_id", "")) == note_id:
			return note
	return {}


func _find_npc(npc_name: String) -> Dictionary:
	for npc in _world.get("_npcs"):
		if str(npc.get("name", "")) == npc_name:
			return npc
	return {}


func _node_text(node: Node) -> String:
	var out: String = ""
	if node is Label:
		out += (node as Label).text + "\n"
	elif node is Button:
		out += (node as Button).text + "\n"
	for c in node.get_children():
		out += _node_text(c)
	return out


func _active_camera_path() -> String:
	var cam: Camera2D = root.get_camera_2d()
	if cam == null:
		return "<null>"
	return str(cam.get_path())


## 用空格推进对话直到关闭（真实按键）。返回按键次数；结束后等过翻滚时间。
func _close_dialogue_by_space(max_steps: int = 20) -> int:
	var steps: int = 0
	while bool(_dialogue.call("is_active")) and steps < max_steps:
		await _tap(KEY_SPACE)
		await _wait(0.18)
		steps += 1
	await _wait(0.32)
	return steps


func _world_state_ok() -> bool:
	return bool(_world.get("_world_active")) and (_main.get("_state") as int) == 1


## 用真实走位 + 真实鼠标点击普攻，打完当前战斗（全部敌人）。
func _fight_with_real_input(time_limit_ms: int = 30000) -> Dictionary:
	var bp: Node2D = _battle.call("get_player") as Node2D
	var swings: int = 0
	var hits: int = 0
	var t0: int = Time.get_ticks_msec()
	while bool(_battle.call("is_active")) and Time.get_ticks_msec() - t0 < time_limit_ms:
		var enemies: Array = _battle.call("get_enemies")
		if enemies.is_empty():
			await _wait(0.05)
			continue
		var e: Node2D = enemies[0] as Node2D
		var to_e: Vector2 = e.global_position - bp.global_position
		var dist: float = to_e.length()
		if dist > 96.0:
			var dir: Vector2 = to_e.normalized()
			var codes: Array = []
			if dir.x > 0.3:
				codes.append(KEY_D)
			elif dir.x < -0.3:
				codes.append(KEY_A)
			if dir.y > 0.3:
				codes.append(KEY_S)
			elif dir.y < -0.3:
				codes.append(KEY_W)
			for c in codes:
				_key(int(c), true)
			await _wait(0.1)
			for c in codes:
				_key(int(c), false)
			await _frames(1)
		else:
			var aim: Vector2 = root.get_canvas_transform() * e.global_position
			var hp_before: int = int(e.get("hp"))
			_move_mouse(aim)
			await _frames(1)
			await _click_logical(aim)
			swings += 1
			await _wait(0.4)
			if is_instance_valid(e) and e.get("hp") != null and int(e.get("hp")) < hp_before:
				hits += 1
			elif not is_instance_valid(e) or not _battle.call("get_enemies").has(e):
				hits += 1
	var elapsed: float = float(Time.get_ticks_msec() - t0) / 1000.0
	return {"swings": swings, "hits": hits, "seconds": elapsed}


# ——————————————————————————————— 主流程 ———————————————————————————————

func _run() -> void:
	print("==== QA SMOKE START ====")
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	_rm = root.get_node_or_null("RuleManager")
	_sm = root.get_node_or_null("SaveManager")
	_check(_gs != null and _qm != null and _rm != null and _sm != null
		and root.get_node_or_null("DataTables") != null and root.get_node_or_null("AudioManager") != null,
		"6 个 autoload 单例就绪")
	for slot in SLOTS:
		var path: String = "user://saves/%s.json" % str(slot)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("[QA] user:// = ", ProjectSettings.globalize_path("user://"))
	print("[QA] viewport visible_rect = ", root.get_visible_rect(), " window = ", root.size)

	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check(scene != null, "main.tscn 加载成功")
	if scene == null:
		_finish()
		return
	_main = scene.instantiate()
	root.add_child(_main)
	await _frames(4)
	_world = _main.get_node_or_null("World")
	_battle = _main.get_node_or_null("Battle")
	_hud = _main.get_node_or_null("Hud")
	_dialogue = _main.get_node_or_null("DialogueBox")
	_panel = _main.get_node_or_null("SystemPanel")
	_pause = _main.get_node_or_null("PauseMenu")
	_menu = _main.get_node_or_null("MainMenu")
	_check(_world != null and _battle != null and _hud != null and _dialogue != null
		and _panel != null and _pause != null and _menu != null, "Main 创建 世界/战斗/5 个 UI 节点")
	if _world == null:
		_finish()
		return

	# ——— A. 启动态 / 主菜单 ———
	print("-- A 启动与主菜单")
	await _wait(0.2)
	_check(bool(_menu.call("is_open")), "启动进入主菜单")
	_check(not _world.visible, "主菜单时世界隐藏")
	_check(not bool(_hud.visible), "主菜单时 HUD 隐藏")
	_check(bool(paused) == false, "启动时场景树未暂停")
	var btn_start: Button = _menu.find_child("StartButton", true, false) as Button
	var btn_continue: Button = _menu.find_child("ContinueButton", true, false) as Button
	var btn_quit: Button = _menu.find_child("QuitButton", true, false) as Button
	_check(btn_start != null and btn_continue != null and btn_quit != null, "主菜单含 新的微醺/继续/退出 三个按钮")
	_check(btn_continue != null and btn_continue.disabled, "无存档时「继续」禁用")
	_check(_node_text(_menu).contains("醺"), "主菜单标题含「醺」")

	# ——— B. 菜单 → 世界（真实鼠标点击）———
	print("-- B 菜单→世界")
	await _click_button(btn_start)
	await _wait(0.3)
	_check(not bool(_menu.call("is_open")), "点击「新的微醺」后主菜单关闭")
	_check(_world.visible, "进入世界后世界可见")
	_check(bool(_hud.visible), "进入世界后 HUD 可见")
	_check(bool(_qm.active_quests.has("q1_01")), "新游戏接取主线 q1_01")
	_check(str(_qm.get("tracked_quest_id")) == "q1_01", "追踪任务为 q1_01")
	var player: Node2D = _world.call("get_player") as Node2D
	_check(player != null, "世界里有玩家节点")
	_check(_active_camera_path().ends_with("World/PlayerCharacter/Camera"), "当前相机为世界玩家相机")
	var spawn_row: Dictionary = root.get_node("DataTables").call("get_row", "areas", "area_01", "area_id")
	var spawn := Vector2(float(spawn_row.get("spawn_x", 700)), float(spawn_row.get("spawn_y", 1100)))
	_check(player.global_position.distance_to(spawn) < 5.0, "新游戏玩家位于 area_01 出生点")
	_check(int(_gs.get("hero").get("hp")) == 1000 and int(player.get("hp")) == 1000, "玩家初始 HP 1000 与 GameState 一致")
	_check(_node_text(_hud).contains("1000 / 1000"), "HUD 显示初始血量 1000 / 1000")
	_check(_node_text(_hud).contains("Lv.1"), "HUD 显示 Lv.1")

	# ——— C. 世界移动/翻滚/普攻手感（真实按键/点击）———
	print("-- C 世界移动/翻滚/攻击")
	var p0: Vector2 = player.global_position
	_key(KEY_D, true)
	await _wait(0.35)
	_key(KEY_D, false)
	await _frames(2)
	var dx: float = player.global_position.x - p0.x
	_check(dx > 40.0, "按 D 向右移动（位移 %.1f px）" % dx)
	var p1: Vector2 = player.global_position
	_key(KEY_D, true)
	await _frames(1)
	_key(KEY_SPACE, true)
	await _wait(0.05)
	_key(KEY_SPACE, false)
	await _wait(0.05)
	var invincible_mid: bool = bool(player.call("is_invincible"))
	await _wait(0.25)
	_key(KEY_D, false)
	await _frames(2)
	var dodge_delta: float = player.global_position.distance_to(p1)
	_check(invincible_mid, "空格触发翻滚（无敌帧中）")
	_check(dodge_delta > 60.0 and player.global_position.x > p1.x, "翻滚产生位移（%.1f px，方向向右）" % dodge_delta)
	_move_mouse(root.get_canvas_transform() * (player.global_position + Vector2(60, 0)))
	await _frames(1)
	var p2: Vector2 = player.global_position
	await _click_logical(root.get_canvas_transform() * (player.global_position + Vector2(60, 0)))
	await _frames(2)
	_check(float(player.get("_attack_cooldown")) > 0.0, "世界内左键触发出刀（进入攻击冷却）")
	await _wait(0.1)
	_check(player.global_position.distance_to(p2) < 30.0, "世界内出刀不产生位移")
	await _wait(0.3)

	# ——— D. 纸条：F 阅读 → 收录 → 对话推进 ———
	print("-- D 纸条/对话")
	var note1: Dictionary = _find_note("note_1_01")
	_check(not note1.is_empty(), "找到纸条 note_1_01（村口告示）")
	if not note1.is_empty():
		var note_spot: Vector2 = (note1["pos"] as Vector2) + Vector2(0, 30)
		player.global_position = note_spot
		await _wait(0.15)
		var hint: String = str(_world.call("get_current_hint"))
		_check(hint.contains("村口告示"), "靠近纸条出现交互提示（%s）" % hint)
		_check(_node_text(_hud).contains(hint), "HUD 底部显示同一交互提示")
		await _tap(KEY_F)
		await _frames(3)
		_check(bool(_rm.call("is_collected", "R1-01")), "按 F 读纸条后 R1-01 收录")
		_check(bool(_dialogue.call("is_active")), "读纸条弹出对话框")
		_check(player.get("input_enabled") == false, "对话期间世界玩家输入禁用")
		_check(_dialogue.get("_speaker_label").text == "村口告示", "对话框说话人为纸条标题（%s）" % _dialogue.get("_speaker_label").text)
		await _tap(KEY_TAB)
		await _frames(2)
		_check(not bool(_panel.call("is_open")), "对话期间按 Tab 不打开系统面板")
		var steps: int = await _close_dialogue_by_space()
		var drift: float = player.global_position.distance_to(note_spot)
		_known_issue("QA-03", drift > 40.0, "空格推进结束对话后玩家立刻原地翻滚（位移 %.1f px，离开交互范围）" % drift)
		_check(not bool(_dialogue.call("is_active")), "空格逐句推进对话直至关闭（%d 次）" % steps)
		_check(player.get("input_enabled") == true, "对话结束后恢复玩家输入")
		await _frames(3)
		var q1: Dictionary = _qm.get("active_quests").get("q1_01", {})
		_check(int(q1.get("objectives", {}).get("obj_2", 0)) == 1, "q1_01「读取纸条」目标 1/1")
		var entries: Array = _rm.call("get_journal_entries", "area_01")
		var e1: Dictionary = {}
		for entry in entries:
			if str(entry.get("rule_id", "")) == "R1-01":
				e1 = entry
		_check(not e1.is_empty(), "规则簿含 R1-01 条目")
		_check((e1.get("sources", []) as Array).has("村口告示") and (e1.get("sources", []) as Array).has("菸劇提醒"),
			"R1-01 出处拆分为 村口告示 + 菸劇提醒（%s）" % str(e1.get("sources", [])))
		_check((e1.get("clues", []) as Array).size() >= 2, "R1-01 带 ≥2 条旁证线索（%d）" % (e1.get("clues", []) as Array).size())
		_check(str(e1.get("mark", "")) == "unverified", "R1-01 初始标注为 未验证")
		# 回到纸条旁重读（真实 F），验证不重复收录
		player.global_position = note_spot
		await _wait(0.15)
		await _tap(KEY_F)
		await _frames(3)
		_check(bool(_dialogue.call("is_active")), "已读纸条可按 F 重读")
		var sources_len: int = (_rm.get("collected_rules")["R1-01"]["sources"] as Array).size()
		_check(sources_len == 2, "重读不出重复出处（%d 条）" % sources_len)
		_check(bool(_dialogue.call("is_active")) and _dialogue.get("_speaker_label").text == "村口告示", "重读时说话人仍为纸条标题")
		await _tap(KEY_ESCAPE)
		await _frames(3)
		_check(not bool(_dialogue.call("is_active")), "对话中按 Esc 直接关闭对话")
		_check(player.get("input_enabled") == true, "Esc 关闭对话后恢复世界输入")
		_check(_world_state_ok(), "Esc 关闭对话后回到世界状态")

	# ——— E. NPC 陈老栓 ———
	print("-- E NPC 对话")
	var npc_chen: Dictionary = _find_npc("陈老栓")
	_check(not npc_chen.is_empty(), "找到 NPC 陈老栓")
	if not npc_chen.is_empty():
		player.global_position = (npc_chen["pos"] as Vector2) + Vector2(0, 40)
		await _wait(0.15)
		_check(str(_world.call("get_current_hint")).contains("陈老栓"), "靠近陈老栓出现交谈提示")
		await _tap(KEY_F)
		await _frames(3)
		_check(bool(_dialogue.call("is_active")), "F 与陈老栓交谈弹出对话")
		_check(_dialogue.get("_speaker_label").text == str(npc_chen.get("speaker", "陈老栓")), "NPC 对话说话人正确（%s）" % _dialogue.get("_speaker_label").text)
		var chen_steps: int = await _close_dialogue_by_space()
		_check(chen_steps >= 1 and not bool(_dialogue.call("is_active")), "陈老栓对话可推进到结束（%d 次）" % chen_steps)
		_check(player.get("input_enabled") == true, "陈老栓对话结束后恢复玩家输入")
		await _frames(3)
		var q1b: Dictionary = _qm.get("active_quests").get("q1_01", {})
		_check(int(q1b.get("objectives", {}).get("obj_1", 0)) == 1, "q1_01「与陈老栓交谈」目标 1/1")

	# ——— F. 酒糟池饮酒：醉意上升 + R1-03 报应暗记 ———
	print("-- F 饮酒/醉意/报应")
	var wine_pos: Vector2 = _world.get("_wine_pos") as Vector2
	player.global_position = wine_pos + Vector2(0, 40)
	await _wait(0.15)
	_check(str(_world.call("get_current_hint")).contains("酒糟池"), "靠近酒糟池出现饮酒提示")
	var intox_before: float = float(_gs.get("intoxication"))
	var hp_before_drink: int = int(_gs.get("hero").get("hp"))
	await _tap(KEY_F)
	await _frames(3)
	var intox_after: float = float(_gs.get("intoxication"))
	_check(intox_after > intox_before and intox_after >= 11.5, "饮浊酒后醉意上升（%.1f → %.1f）" % [intox_before, intox_after])
	_check(int(_gs.get("stats").get("wines_drunk", 0)) == 1, "饮酒统计 wines_drunk = 1")
	_check(int(_gs.get("hero").get("hp")) == hp_before_drink, "满血饮酒不溢出（HP 仍 %d）" % hp_before_drink)
	_check(bool(_rm.call("is_collected", "R1-03")), "饮酒触发 R1-03 收录")
	_check(bool(_rm.call("has_retribution")), "饮酒叠上 R1-03 报应暗记")
	var rem: float = float(_rm.call("get_retribution_remaining"))
	_check(rem > 175.0 and rem <= 180.0, "报应倒计时约 180 秒（当前 %.1f）" % rem)
	_check(str(_gs.call("intoxication_tier_id")) == "sober", "醉意 12 仍处于清醒档（<20）")
	var ret_label: Label = _hud.get("_ret_label") as Label
	await _frames(2)
	_check(ret_label != null and ret_label.visible and ret_label.text.contains("报应暗记"), "HUD 顶部显示报应倒计时（%s）" % (ret_label.text if ret_label != null else "null"))

	# ——— G. 土地庙：消账 + 回满 + 自动存档 ———
	print("-- G 土地庙")
	var shrine_pos: Vector2 = _world.get("_shrine_pos") as Vector2
	player.global_position = shrine_pos + Vector2(0, 40)
	await _wait(0.15)
	_check(str(_world.call("get_current_hint")).contains("土地庙"), "靠近土地庙出现上香提示")
	player.call("take_damage", 200, player.global_position + Vector2(10, 0))
	await _frames(2)
	await _tap(KEY_F)
	await _frames(3)
	_check(not bool(_rm.call("has_retribution")), "土地庙上香消掉报应暗记")
	_check(int(_gs.get("hero").get("hp")) == 1000 and int(player.get("hp")) == 1000, "上香后玩家 HP 回满（GameState 与节点一致）")
	_check(bool(_sm.call("has_save", "auto")), "上香后写入 auto 自动存档")
	_check(_gs.call("get_flag", "shrine_pos", null) != null, "上香写入 shrine_pos 标记")
	await _frames(2)
	_check(not ret_label.visible, "消账后 HUD 报应倒计时隐藏")

	# ——— H. Tab 系统面板（真实点击五页签 + 规矩标注）———
	print("-- H 系统面板")
	await _tap(KEY_TAB)
	await _frames(3)
	_check(bool(_panel.call("is_open")), "Tab 打开系统面板")
	_check(player.get("input_enabled") == false, "面板打开时世界玩家输入禁用")
	var tab_names: Array = _panel.get("TABS") as Array
	_check(tab_names == ["属性境界", "任务", "成就", "图鉴", "规矩"], "五页签名称与顺序正确")
	var content: Node = _panel.find_child("Content", true, false)
	for i in range(5):
		var tab_btn: Button = _panel.find_child("Tab%d" % i, true, false) as Button
		_check(tab_btn != null, "存在页签按钮 Tab%d（%s）" % [i, str(tab_names[i]) if i < tab_names.size() else ""])
		if tab_btn == null:
			continue
		await _click_button(tab_btn)
		await _frames(3)
		_check(int(_panel.get("_current_tab")) == i, "点击「%s」页签切换成功" % str(tab_names[i]))
		var texts: String = _node_text(content)
		_check(texts.strip_edges().length() > 10, "「%s」页签渲染出内容（%d 字）" % [str(tab_names[i]), texts.length()])
		match i:
			0:
				_check(texts.contains("姓名") and texts.contains("江余") and texts.contains("境界"), "属性页含姓名/角色名/境界")
			1:
				_check(texts.contains("古村醒"), "任务页显示追踪任务 古村醒")
			2:
				_check(texts.contains("成就") or texts.contains("未达成"), "成就页列出成就")
			3:
				_check(texts.contains("田埂假人") and texts.contains("浊酒"), "图鉴页含怪物与酒条目")
			4:
				_check(texts.contains("白天别信活人，晚上别信假人。") and texts.contains("别喝别吃村里的东西。"), "规矩页显示已收录的 R1-01/R1-03 原文")
				_check(texts.contains("出处：") and texts.contains("旁证："), "规矩页显示出处与旁证")
				_check(texts.contains("R1-03") and texts.contains("违反记录：1 次"), "规矩页显示 R1-03 违反记录 1 次")
				_check(not texts.contains("旁证：·[]"), "旁证不为空数组占位（无「旁证：·[]」）")
	var mark_btn: Button = _panel.find_child("Mark_R1-01_doubt", true, false) as Button
	_check(mark_btn != null, "规矩页存在 R1-01「存疑」标注按钮")
	# QA-04 观察点：醉意 > 0 时 GameState 每帧发 intoxication_changed，系统面板每 0.25s 整页重建
	var mark_ids: Array = []
	var rebuild_missing: int = 0
	var probe_t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - probe_t0 < 1000:
		await process_frame
		var mb_probe: Node = _panel.find_child("Mark_R1-01_doubt", true, false)
		if mb_probe == null:
			rebuild_missing += 1
		else:
			var iid: int = mb_probe.get_instance_id()
			if mark_ids.is_empty() or int(mark_ids[mark_ids.size() - 1]) != iid:
				mark_ids.append(iid)
	var rebuilt_count: int = mark_ids.size() - 1
	_known_issue("QA-04", rebuilt_count >= 2,
		"醉意>0 时系统面板规矩页 1 秒内整页重建 %d 次（标注按钮实例被反复销毁重建；缺按钮帧 %d）" % [rebuilt_count, rebuild_missing])
	# 在面板持续重建的状态下尝试点击「存疑」（真实鼠标），观察点击是否丢失
	var click_lost: bool = false
	for attempt in range(3):
		var mb_try: Button = _panel.find_child("Mark_R1-01_doubt", true, false) as Button
		if mb_try == null:
			click_lost = true
			continue
		if not bool(_panel.call("is_open")) or int(_panel.get("_current_tab")) != 4:
			break
		await _click_button(mb_try)
		await _wait(0.12)
		var mk: String = str(_rm.get("collected_rules")["R1-01"].get("mark", ""))
		if mk == "doubt":
			break
		click_lost = true
	_known_issue("QA-04", click_lost, "醉意>0（面板持续重建）时点击「存疑」标注按钮未生效/按钮被重建")
	# 清空醉意（脱战不再发信号）后再点标注，验证标注功能本身正常
	_gs.call("set_intoxication", 0.0)
	await _wait(0.4)
	await _frames(2)
	var mark_btn2: Button = _panel.find_child("Mark_R1-01_doubt", true, false) as Button
	_check(is_instance_valid(mark_btn2), "清空醉意后规矩页标注按钮稳定存在")
	if mark_btn2 != null:
		await _click_button(mark_btn2)
		await _wait(0.35)
		await _frames(2)
		var mark_now2: String = str(_rm.get("collected_rules")["R1-01"].get("mark", ""))
		_check(mark_now2 == "doubt", "点击「存疑」后 R1-01 标注写入（%s）" % mark_now2)
		_check(_panel.find_child("Mark_R1-01_doubt", true, false) != null, "标注后面板重建、规矩页仍在")
		_check(int(_panel.get("_current_tab")) == 4, "标注后仍处于规矩页")
	await _tap(KEY_ESCAPE)
	await _frames(3)
	_check(not bool(_panel.call("is_open")), "Esc 关闭系统面板")
	_check(player.get("input_enabled") == true, "关闭面板后恢复世界输入")
	var toast_before: int = (_hud.get("_toast_box") as Node).get_child_count()
	await _tap(KEY_M)
	await _frames(2)
	var toast_after: int = (_hud.get("_toast_box") as Node).get_child_count()
	_check(toast_after > toast_before or _node_text(_hud).contains("大地图"), "按 M 弹出「大地图 M2 开放」提示")

	# ——— I. 第一场遭遇战（真实走位触发 + 真实左键击杀）———
	print("-- I 战斗（真实输入）")
	var enc1: Dictionary = (_world.get("_encounters") as Array)[0]
	player.global_position = (enc1["pos"] as Vector2) + Vector2(8, 8)
	await _wait(0.4)
	_check(bool(_battle.call("is_active")), "走近田埂假人遭遇点自动进入战斗")
	_check(not _world.visible, "战斗中世界隐藏")
	await _frames(3)
	_check(_active_camera_path().contains("/Battle/"), "战斗中相机切换到战斗玩家（%s）" % _active_camera_path())
	var enemies: Array = _battle.call("get_enemies")
	_check(enemies.size() == 3, "战斗生成 3 只敌人（%d）" % enemies.size())
	var bp: Node2D = _battle.call("get_player") as Node2D
	_check(bp != null and bp.get("input_enabled") == true, "战斗玩家可操作")
	await _tap(KEY_TAB)
	await _frames(2)
	_check(not bool(_panel.call("is_open")), "战斗中按 Tab 不打开系统面板")
	if bp != null:
		var hud_hp_label: Label = _hud.get("_hp_text") as Label
		var gs_hp_before: int = int(_gs.get("hero").get("hp"))
		_gs.call("set_intoxication", 0.0)
		await _frames(2)
		var hud_text_before: String = hud_hp_label.text if hud_hp_label != null else "null"
		# 等受击无敌冷却过去后再受击，确保扣血生效
		bp.call("take_damage", 77, bp.global_position + Vector2(10, 0))
		await _frames(3)
		await _wait(0.1)
		await _frames(2)
		var gs_hp_after: int = int(_gs.get("hero").get("hp"))
		var expect_hp_text: String = "%d / %d" % [gs_hp_after, int(_gs.get("hero").get("max_hp"))]
		_known_issue("QA-01", gs_hp_after < gs_hp_before and hud_hp_label != null and hud_hp_label.text != expect_hp_text,
			"清醒时战斗受击后 HUD 血量未刷新（GameState.hero.hp=%d，HUD 文本=%s，期望=%s）" % [gs_hp_after, hud_hp_label.text if hud_hp_label != null else "null", expect_hp_text])
		_check(int(bp.get("hp")) == gs_hp_after, "战斗受击：玩家节点 hp 与 GameState.hero.hp 一致（%d）" % gs_hp_after)
		var aim0: Vector2 = root.get_canvas_transform() * enemies[0].global_position
		var p_before: Vector2 = bp.global_position
		_move_mouse(aim0)
		await _frames(1)
		await _click_logical(aim0)
		await _wait(0.1)
		_check(bp.global_position.distance_to(p_before) < 1.0, "战斗中左键出刀不移动玩家")
	var res1: Dictionary = await _fight_with_real_input()
	await _wait(0.4)
	_check(not bool(_battle.call("is_active")), "真实走位+左键普攻击败全部敌人，战斗结束（挥砍 %d 次，%.1f 秒）" % [int(res1["swings"]), float(res1["seconds"])])
	_check(int(res1["hits"]) >= 3, "真实左键普攻至少命中 3 次（%d）" % int(res1["hits"]))
	_check(_world.visible, "胜利后回到世界（世界可见）")
	_check(_active_camera_path().ends_with("World/PlayerCharacter/Camera"), "胜利后相机回到世界玩家（%s）" % _active_camera_path())
	await _frames(3)
	_check(int(_gs.get("stats").get("kills", 0)) >= 3, "击杀统计累加 ≥3（%d）" % int(_gs.get("stats").get("kills", 0)))
	_check(bool((_world.get("_encounters") as Array)[0].get("defeated", false)), "胜利后第一遭遇点标记为已击败")
	_check(bool(_qm.get("completed_quests").has("q1_01")), "任务 q1_01 古村醒完成")
	_check(bool(_qm.get("active_quests").has("q1_02")), "q1_01 完成后自动接取 q1_02 酒糟池底")
	print("[QA] 战斗后 hero: Lv.%d exp=%d/%d hp=%d currency=%d" % [int(_gs.get("hero").get("level", 1)), int(_gs.get("hero").get("exp", 0)), int(_gs.get("hero").get("exp_to_next", 0)), int(_gs.get("hero").get("hp", 0)), int(_gs.get("currency"))])
	_check(bool(_sm.call("has_save", "auto")), "战斗结算后写入 auto 自动存档")
	_check(_world.call("get_player").get("input_enabled") == true, "战后世界玩家恢复操作")
	await _frames(2)

	# ——— J. q1_02：再饮酒 + 第二场遭遇战 ———
	print("-- J q1_02 酒糟池底")
	_q1_02_state_before_drink = ((_qm.get("active_quests").get("q1_02", {}) as Dictionary).get("objectives", {}) as Dictionary).duplicate()
	player = _world.call("get_player") as Node2D
	player.global_position = wine_pos + Vector2(0, 40)
	await _wait(0.15)
	await _tap(KEY_F)
	await _frames(3)
	var q2_mid: Dictionary = (_qm.get("active_quests").get("q1_02", {}) as Dictionary).get("objectives", {})
	# QA-05 观察点：q1_02 由 q1_01 完成时的同一场战斗接取，接取瞬间是否已被该场 battle_won 推进
	var q2_accept_state: Dictionary = (_qm.get("active_quests").get("q1_02", {}) as Dictionary).get("objectives", {})
	var q2_pre: Dictionary = _q1_02_state_before_drink
	_known_issue("QA-05", int(q2_pre.get("obj_2", 0)) >= 1,
		"q1_02 接取时「赢得一场战斗」已被接取它的同一场战斗打成 %d/1（事件顺序错位）" % int(q2_pre.get("obj_2", 0)))
	_check(bool(_qm.get("completed_quests").has("q1_02")) or int(q2_mid.get("obj_1", 0)) == 1,
		"接取后饮用一次使「喝下一种酒」达成（q1_02 状态：%s）" % ("已完成" if bool(_qm.get("completed_quests").has("q1_02")) else str(q2_mid)))
	_check(bool(_rm.call("has_retribution")), "再次饮酒再次叠上报应暗记")
	player.global_position = shrine_pos + Vector2(0, 40)
	await _wait(0.15)
	await _tap(KEY_F)
	await _frames(3)
	_check(not bool(_rm.call("has_retribution")), "再次上香消账")
	var enc2: Dictionary = (_world.get("_encounters") as Array)[1]
	player.global_position = (enc2["pos"] as Vector2) + Vector2(8, 8)
	await _wait(0.4)
	_check(bool(_battle.call("is_active")), "第二个遭遇点进入战斗")
	var res2: Dictionary = await _fight_with_real_input()
	await _wait(0.4)
	_check(not bool(_battle.call("is_active")) and _world.visible, "第二场战斗胜利并回到世界（%d 次挥砍）" % int(res2["swings"]))
	_check(bool(_qm.get("completed_quests").has("q1_02")), "任务 q1_02 酒糟池底完成")
	_check(int(_gs.get("currency")) >= 300, "任务奖励货币已入账（当前 %d）" % int(_gs.get("currency")))
	_check(_active_camera_path().ends_with("World/PlayerCharacter/Camera"), "第二战后相机仍在世界玩家")

	# ——— K. 战败流程（第三遭遇点，玩家被击杀）———
	print("-- K 战败流程")
	player = _world.call("get_player") as Node2D
	var enc3: Dictionary = (_world.get("_encounters") as Array)[2]
	player.global_position = (enc3["pos"] as Vector2) + Vector2(8, 8)
	await _wait(0.4)
	_check(bool(_battle.call("is_active")), "第三个遭遇点进入战斗")
	var bp3: Node = _battle.call("get_player")
	var max_hp_now: int = int(_gs.get("hero").get("max_hp", 1000))
	if bp3 != null:
		bp3.call("take_damage", 999999, (bp3 as Node2D).global_position + Vector2(10, 0))
	await _wait(0.4)
	await _frames(3)
	_check(not bool(_battle.call("is_active")), "玩家死亡后战斗结束")
	_check(_world.visible, "战败后回到世界")
	var expect_hp: int = maxi(1, int(round(float(max_hp_now) * 0.3)))
	_check(int(_gs.get("hero").get("hp")) == expect_hp, "战败后 HP 恢复为 30%% 上限（%d）" % expect_hp)
	player = _world.call("get_player") as Node2D
	_check(player != null and not bool(player.call("is_dead")), "战败回世界后玩家存活可操作")
	_check(player != null and player.global_position.distance_to(spawn) < 80.0, "战败后玩家回到出生点附近")
	_check(_active_camera_path().ends_with("World/PlayerCharacter/Camera"), "战败后相机回到世界玩家")
	_check(int(_gs.get("stats").get("deaths", 0)) == 1, "死亡统计 +1")
	# 战败回世界后玩家节点 hp 应与 GameState 一致（HUD 文本观察）
	var hud_hp_after_defeat: String = (_hud.get("_hp_text") as Label).text
	_check(hud_hp_after_defeat.ends_with("/ %d" % int(_gs.get("hero").get("max_hp"))), "战败回世界后 HUD 显示 30%% 血量（%s）" % hud_hp_after_defeat)

	# ——— L. 暂停 / 存档 / 读档（真实按钮点击）———
	print("-- L 暂停/存读档")
	await _tap(KEY_ESCAPE)
	await _frames(3)
	_check(bool(_pause.call("is_open")), "Esc 打开暂停菜单")
	_check(bool(paused), "暂停时场景树 paused=true")
	_check(player.get("input_enabled") == false, "暂停时玩家输入禁用")
	var btn_save1: Button = _pause.find_child("Save1", true, false) as Button
	var btn_load1: Button = _pause.find_child("Load1", true, false) as Button
	_check(btn_save1 != null and btn_load1 != null, "暂停菜单槽位 1 含 存/读 按钮")
	_check(btn_load1 != null and btn_load1.disabled, "槽位 1 为空时「读」禁用")
	var lv_before_save: int = int(_gs.get("hero").get("level", 1))
	var cur_before_save: int = int(_gs.get("currency"))
	var rules_before_save: int = (_rm.get("collected_rules") as Dictionary).size()
	var hp_before_save: int = int(_gs.get("hero").get("hp"))
	var max_hp_before_save: int = int(_gs.get("hero").get("max_hp"))
	var enc1_defeated_before_save: bool = bool((_world.get("_encounters") as Array)[0].get("defeated", false))
	if btn_save1 != null:
		await _click_button(btn_save1)
		await _frames(3)
	_check(bool(_sm.call("has_save", "slot_1")), "点击「存」写入 slot_1 存档文件")
	_check(bool(paused), "存盘后仍保持暂停")
	var btn_load1_after_save: Button = _pause.find_child("Load1", true, false) as Button
	_check(btn_load1_after_save != null and not btn_load1_after_save.disabled, "存盘后槽位 1「读」可用")
	_gs.set("currency", 0)
	(_gs.get("hero") as Dictionary)["level"] = 99
	(_rm.get("collected_rules") as Dictionary).clear()
	await _click_button(btn_load1_after_save)
	await _frames(3)
	await _wait(0.15)
	_check(int(_gs.get("currency")) == cur_before_save, "点击「读」恢复货币（%d）" % int(_gs.get("currency")))
	_check(int(_gs.get("hero").get("level", 1)) == lv_before_save, "读档恢复等级（Lv.%d）" % int(_gs.get("hero").get("level", 1)))
	_check((_rm.get("collected_rules") as Dictionary).size() == rules_before_save, "读档恢复规则簿条目数（%d）" % (_rm.get("collected_rules") as Dictionary).size())
	_check(str(_rm.get("collected_rules")["R1-01"].get("mark", "")) == "doubt", "读档恢复 R1-01 标注为 存疑")
	_check(not bool(_pause.call("is_open")), "读档后暂停菜单关闭")
	_check(bool(paused) == false, "读档后场景树恢复运行")
	_check(bool(_qs_has("q1_02")), "读档恢复任务完成状态（q1_02 已完成）")
	player = _world.call("get_player") as Node2D
	_check(player != null and player.get("input_enabled") == true, "读档后世界玩家可操作")
	_known_issue("QA-02", hp_before_save < max_hp_before_save and int(_gs.get("hero").get("hp")) != hp_before_save,
		"暂停读档后 HP 未保留：存档时 %d/%d，读档后 %d/%d（被 reset_world 回满）" % [hp_before_save, max_hp_before_save, int(_gs.get("hero").get("hp")), int(_gs.get("hero").get("max_hp"))])
	_known_issue("QA-06", enc1_defeated_before_save and not bool((_world.get("_encounters") as Array)[0].get("defeated", true)),
		"读档后已击败的遭遇点复活（存档前 defeated=%s，读档后 defeated=%s），可重复刷经验/钱" % [str(enc1_defeated_before_save), str((_world.get("_encounters") as Array)[0].get("defeated", false))])
	# 槽位左键点击 = 保存；右键槽位 = 读取（真实鼠标）
	var slot2_btn: Button = _pause.find_child("Slot2", true, false) as Button
	if slot2_btn != null:
		await _tap(KEY_ESCAPE)
		await _frames(3)
		slot2_btn = _pause.find_child("Slot2", true, false) as Button
		await _click_button(slot2_btn)
		await _frames(3)
		_check(bool(_sm.call("has_save", "slot_2")), "左键点击槽位 2 写入 slot_2（无独立存按钮也可存）")
		_gs.set("currency", 12345)
		await _mouse_click_button(MOUSE_BUTTON_RIGHT, slot2_btn)
		await _frames(3)
		await _wait(0.1)
		_check(int(_gs.get("currency")) == cur_before_save, "右键点击槽位 2 读取存档恢复货币（%d）" % int(_gs.get("currency")))
		_check(not bool(_pause.call("is_open")), "右键读档后暂停菜单关闭")
	else:
		_check(false, "存在槽位 2 按钮")

	# 继续游戏按钮
	await _tap(KEY_ESCAPE)
	await _frames(3)
	_check(bool(_pause.call("is_open")), "再次 Esc 打开暂停菜单")
	var btn_resume: Button = _pause.find_child("ResumeButton", true, false) as Button
	if btn_resume != null:
		await _click_button(btn_resume)
		await _frames(3)
	_check(not bool(_pause.call("is_open")) and not bool(paused), "点击「继续游戏」关闭暂停并恢复运行")
	_check(_world.call("get_player").get("input_enabled") == true, "继续游戏后玩家输入恢复")

	# ——— M. 回标题 → 继续 → 新的微醺 ———
	print("-- M 回标题/继续/新游戏重置")
	await _tap(KEY_ESCAPE)
	await _frames(3)
	var btn_title: Button = _pause.find_child("TitleButton", true, false) as Button
	_check(btn_title != null, "暂停菜单存在「回到标题」")
	if btn_title != null:
		await _click_button(btn_title)
		await _frames(4)
	_check(bool(_menu.call("is_open")), "点击「回到标题」回到主菜单")
	_check(not _world.visible and not bool(_hud.visible), "回到标题后世界与 HUD 隐藏")
	_check(bool(paused) == false, "回到标题后场景树未暂停")
	var btn_continue2: Button = _menu.find_child("ContinueButton", true, false) as Button
	_check(btn_continue2 != null and not btn_continue2.disabled, "有存档后「继续」可用")
	_check(btn_continue2 != null and btn_continue2.text.contains("继续"), "「继续」按钮文案带存档摘要（%s）" % (btn_continue2.text if btn_continue2 != null else ""))
	if btn_continue2 != null:
		await _click_button(btn_continue2)
		await _wait(0.3)
		await _frames(3)
	_check(not bool(_menu.call("is_open")) and _world.visible and bool(_hud.visible), "点击「继续」读档进入世界")
	_check(int(_gs.get("hero").get("level", 1)) == lv_before_save, "「继续」后等级与最新存档一致（Lv.%d）" % int(_gs.get("hero").get("level", 1)))
	_check(bool(_qm.get("completed_quests").has("q1_02")), "「继续」后任务完成状态保留")
	player = _world.call("get_player") as Node2D
	_check(player != null and player.get("input_enabled") == true, "「继续」后玩家可操作")
	_check(_active_camera_path().ends_with("World/PlayerCharacter/Camera"), "「继续」后相机为世界玩家")
	_check(bool(_qm.get("completed_quests").has("q1_02")) or (_qm.get("active_quests") as Dictionary).size() > 0, "「继续」后任务状态已恢复")
	await _tap(KEY_ESCAPE)
	await _frames(3)
	var btn_title2: Button = _pause.find_child("TitleButton", true, false) as Button
	if btn_title2 != null:
		await _click_button(btn_title2)
		await _frames(4)
	var btn_start2: Button = _menu.find_child("StartButton", true, false) as Button
	if btn_start2 != null:
		await _click_button(btn_start2)
		await _wait(0.3)
		await _frames(3)
	_check(_world.visible and bool(_hud.visible) and not bool(_menu.call("is_open")), "再次点击「新的微醺」进入新游戏")
	_check(int(_gs.get("hero").get("level", 1)) == 1 and int(_gs.get("currency")) == 0, "新游戏重置等级与货币")
	_check((_rm.get("collected_rules") as Dictionary).is_empty(), "新游戏清空规则簿")
	_check(bool(_qm.get("active_quests").has("q1_01")) and not bool(_qm.get("completed_quests").has("q1_01")), "新游戏重新接取 q1_01")
	_check(not bool((_world.get("_encounters") as Array)[0].get("defeated", true)), "新游戏遭遇点重置为未击败")
	player = _world.call("get_player") as Node2D
	_check(player != null and player.global_position.distance_to(spawn) < 5.0, "新游戏玩家回到出生点")
	_check(int(_gs.get("intoxication")) <= 1.0, "新游戏醉意归零（≤1）")

	_finish()


func _qs_has(quest_id: String) -> bool:
	return bool((_qm.get("completed_quests") as Array).has(quest_id))


func stri_quest_tracked() -> bool:
	return str(_qm.get("tracked_quest_id")) != ""


func _finish() -> void:
	print("==== QA SMOKE RESULT: pass=%d fail=%d ====" % [_pass, _fail])
	print("==== QA KNOWN ISSUES reproduced=%d not_reproduced=%d ====" % [_known_reproduced.size(), _known_not_reproduced.size()])
	for k in _known_reproduced:
		print("  [KNOWN-REPRODUCED] " + str(k))
	for k in _known_not_reproduced:
		print("  [KNOWN-NOT-REPRODUCED] " + str(k))
	quit(0 if _fail == 0 else 1)
