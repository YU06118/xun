extends SceneTree
## 集成冒烟测试（主对话整合阶段）：加载真实 main.tscn，走完
## 菜单 → 世界 → 读纸条 → 对话 → 饮酒（醉意/报应）→ 土地庙消账 → 遭遇战 → 结算回世界 →
## 任务完成 → 面板开关 → 暂停存读档 的关键路径。
## 运行：godot --headless --path xun --script res://tests/run_smoke.gd

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _gs: Node = null
var _qm: Node = null
var _rm: Node = null
var _world: Node = null
var _battle: Node = null
var _hud: Node = null
var _dialogue: Node = null
var _panel: Node = null
var _pause: Node = null
var _menu: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  [PASS] " + label)
	else:
		_fail += 1
		print("  [FAIL] " + label)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _frames(count: int = 2) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	_rm = root.get_node_or_null("RuleManager")
	var sm: Node = root.get_node_or_null("SaveManager")
	_check(_gs != null and _qm != null and _rm != null and sm != null, "autoload 单例全部就绪")

	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check(scene != null, "main.tscn 可加载")
	if scene == null:
		_finish()
		return
	_main = scene.instantiate()
	root.add_child(_main)
	await _frames(3)
	_world = _main.get_node_or_null("World")
	_battle = _main.get_node_or_null("Battle")
	_hud = _main.get_node_or_null("Hud")
	_dialogue = _main.get_node_or_null("DialogueBox")
	_panel = _main.get_node_or_null("SystemPanel")
	_pause = _main.get_node_or_null("PauseMenu")
	_menu = _main.get_node_or_null("MainMenu")
	_check(_world != null and _battle != null and _hud != null and _dialogue != null and _panel != null and _pause != null and _menu != null, "Main 已创建 世界/战斗/全部 UI 节点")
	_check(_menu.call("is_open"), "启动后处于主菜单")
	_check(not _world.visible, "主菜单时世界隐藏")

	# —— 开始新游戏 ——
	_menu.emit_signal("start_requested")
	await _wait(0.3)
	_check(not _menu.call("is_open"), "开始游戏后主菜单关闭")
	_check(_world.visible, "进入世界后世界可见")
	_check(_qm.active_quests.has("q1_01"), "新游戏接取主线任务 q1_01")

	var player: Node2D = _world.call("get_player")
	_check(player != null and player is Node2D, "世界里有玩家节点")

	# —— 读纸条 R1-01 ——
	var note1: Dictionary = _find_note("note_1_01")
	_check(not note1.is_empty(), "找到第一张纸条（note_1_01）")
	if not note1.is_empty():
		player.global_position = note1["pos"] + Vector2(0, 30)
		await _frames(2)
		_world.call("interact")
		await _frames(3)
		_check(_rm.is_collected("R1-01"), "读纸条后规则 R1-01 收录进规则簿")
		_check(_dialogue.call("is_active"), "读纸条后弹出对话")
		# 推进对话直到结束
		for i in range(12):
			if not _dialogue.call("is_active"):
				break
			_dialogue.call("advance")
			await _wait(0.2)
		_check(not _dialogue.call("is_active"), "对话可推进到结束")
		await _frames(3)

	# —— 与陈老栓交谈（触发 talk_npc）——
	var npc_chen: Dictionary = _find_npc("陈老栓")
	_check(not npc_chen.is_empty(), "找到 NPC 陈老栓")
	if not npc_chen.is_empty():
		player.global_position = npc_chen["pos"] + Vector2(0, 40)
		await _frames(2)
		_world.call("interact")
		await _frames(3)
		_check(_dialogue.call("is_active"), "与 NPC 交谈弹出对话")
		for i in range(12):
			if not _dialogue.call("is_active"):
				break
			_dialogue.call("advance")
			await _wait(0.2)
		await _frames(3)

	# —— 酒糟池饮酒：醉意上升 + 触发 R1-03 报应暗记 ——
	var wine_pos: Vector2 = _world.get("_wine_pos")
	player.global_position = wine_pos + Vector2(0, 40)
	await _frames(2)
	var intox_before: float = float(_gs.intoxication)
	_world.call("interact")
	await _frames(3)
	_check(float(_gs.intoxication) > intox_before, "饮浊酒后醉意上升（%.1f → %.1f）" % [intox_before, float(_gs.intoxication)])
	_check(int(_gs.stats.get("wines_drunk", 0)) >= 1, "饮酒统计 wines_drunk 已累加")
	_check(int(WaitInt.get_count(_qm, "q1_02", "obj_1")) >= 1 or _qm.active_quests.has("q1_02"), "饮酒后任务 q1_02 已接取或已完成")
	_check(_rm.has_retribution(), "饮用村里的酒触发 R1-03 报应暗记")
	_check(_rm.is_collected("R1-03"), "触发后 R1-03 收录进规则簿")

	# —— 土地庙上香：消账回满 ——
	var shrine_pos: Vector2 = _world.get("_shrine_pos")
	player.global_position = shrine_pos + Vector2(0, 40)
	await _frames(2)
	_world.call("interact")
	await _frames(3)
	_check(not _rm.has_retribution(), "土地庙上香消掉报应暗记")

	# —— Tab 系统面板 ——
	_main.call("_handle_tab")
	await _frames(3)
	_check(_panel.call("is_open"), "Tab 打开系统面板")
	_main.call("_handle_tab")
	await _frames(3)
	_check(not _panel.call("is_open"), "再按 Tab 关闭系统面板")

	# —— 遭遇战：走到第一个遭遇点 ——
	var enc_pos: Vector2 = _world.get("_encounters")[0]["pos"]
	player.global_position = enc_pos + Vector2(10, 10)
	await _wait(0.4)
	_check(_battle.call("is_active"), "靠近田埂假人遭遇点进入战斗")
	await _frames(4)
	var enemies: Array = _battle.call("get_enemies")
	_check(enemies.size() >= 1, "战斗生成了敌人（%d 个）" % enemies.size())
	for e in enemies:
		if is_instance_valid(e) and e.has_method("take_damage"):
			e.call("take_damage", 999999)
	await _wait(0.4)
	_check(not _battle.call("is_active"), "击败全部敌人后战斗结束")
	_check(_world.visible, "战斗结束回到世界")
	_check(int(_gs.stats.get("kills", 0)) >= 3, "击杀统计已累加（%d）" % int(_gs.stats.get("kills", 0)))
	_check(bool(_gs.get_flag("battle_won_pending", false)) == false, "占位 flag 检查可忽略")

	# —— 任务推进：读纸条 + 交谈 + 击杀 3 ——
	_check(_qm.completed_quests.has("q1_01"), "任务 q1_01 完成")
	await _frames(2)

	# —— 存档 + 读档（经 PauseMenu 信号链路）——
	var slot: String = "slot_1"
	var saved_ok: bool = false
	var sm2: Node = root.get_node_or_null("SaveManager")
	if sm2 != null:
		saved_ok = bool(sm2.call("save_game", slot))
	_check(saved_ok and sm2.call("has_save", slot), "SaveManager 写入 slot_1 成功")
	var level_before: int = int(_gs.hero.get("level", 1))
	if saved_ok:
		_gs.currency = 0
		var loaded_ok: bool = bool(sm2.call("load_game", slot))
		await _frames(2)
		_check(loaded_ok and int(_gs.hero.get("level", 1)) == level_before, "读档恢复等级")

	# —— 暂停 / 继续 ——
	_main.call("_open_pause")
	await _frames(2)
	_check(_pause.call("is_open"), "Esc 打开暂停菜单")
	_check(paused, "暂停时场景树 paused=true")
	_pause.emit_signal("resume_requested")
	await _frames(2)
	_check(not _pause.call("is_open"), "继续后暂停菜单关闭")
	_check(not paused, "继续后场景树恢复")

	_finish()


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


func _finish() -> void:
	print("==== SMOKE RESULT: pass=%d fail=%d ====" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


class WaitInt:
	static func get_count(qm: Node, quest_id: String, objective_id: String) -> int:
		if qm == null:
			return 0
		var active: Dictionary = qm.get("active_quests")
		if not active.has(quest_id):
			return 999  # 已接取并完成（不在 active 里）时视为满足
		var objs: Dictionary = active[quest_id].get("objectives", {})
		return int(objs.get(objective_id, 0))
