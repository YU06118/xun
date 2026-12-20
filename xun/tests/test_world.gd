extends SceneTree
## 世界模块自检（契约 4.2）。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <xun> --script res://tests/test_world.gd
## 说明：--script 主脚本在 autoload 全局名注册之前编译，本文件内不直接写 GameState/RuleManager
## 等全局标识符，统一经 root.get_node 动态访问；世界脚本经 area_01.tscn 运行时加载（autoload 已就绪）。

var _fails: Array = []
var _passes := 0
var _dt: Node = null
var _gs: Node = null
var _rm: Node = null
var _qm: Node = null
var _world: Node = null

var _events: Dictionary = {
	"dialogue": [], "battle": [], "hint": [], "shrine": 0,
	"wine_available": [], "drink": [], "note": [], "killed": 0,
}


func _check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("[ OK ] ", label)
	else:
		_fails.append(label)
		print("[FAIL] ", label)


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## 按事件名查任务目标进度（不写死 obj_N 编号，避免与真实 quests.csv 的列顺序耦合）。
func _objective_progress(quest_id: String, event_name: String) -> int:
	if not _qm.active_quests.has(quest_id):
		return 0
	var row: Dictionary = _dt.get_row("quests", quest_id, "quest_id")
	var objectives: Dictionary = _qm.active_quests[quest_id].get("objectives", {})
	for obj_id in objectives.keys():
		var idx: String = str(obj_id).replace("obj_", "")
		if str(row.get("objective_%s_event" % idx, "")) == event_name:
			return int(objectives[obj_id])
	return 0


func _wait_physics(seconds: float) -> void:
	var frames: int = maxi(1, int(ceil(seconds * 60.0)))
	for i in frames:
		await physics_frame


## 缺表时注入最小夹具，使世界测试不依赖 data 代理的产出进度；真实表存在时不做替换。
func _ensure_fixture_tables() -> void:
	var tables: Dictionary = _dt.get("_tables")
	if tables == null:
		return
	var defaults: Dictionary = {
		"areas": [{
			"area_id": "area_01", "chapter": "1", "name": "荒废古村",
			"map_width": "2600", "map_height": "1800", "spawn_x": "700", "spawn_y": "1100",
			"color_bg": "#11171A", "color_ground": "#2B3A3D", "color_accent": "#9A7A3F",
			"signature_wine": "浊酒",
		}],
		"npcs": [
			{"npc_id": "npc_chen", "name": "陈老栓", "role": "老村长", "x": "920", "y": "1130", "area_id": "area_01", "dialogue_id": "", "quest_id": "q1_01", "description": ""},
			{"npc_id": "npc_shou", "name": "阿寿", "role": "诡异小孩", "x": "1220", "y": "980", "area_id": "area_01", "dialogue_id": "", "quest_id": "", "description": ""},
		],
		"notes": [
			{"note_id": "note_village_gate", "area_id": "area_01", "x": "540", "y": "1280", "rule_id": "R1-01", "title": "村口告示", "text": "白天别信活人，晚上别信假人。", "description": ""},
			{"note_id": "note_hall_door", "area_id": "area_01", "x": "1350", "y": "500", "rule_id": "R1-02", "title": "祠堂门板", "text": "天黑别出门，听到有人叫你名字也别应。", "description": ""},
		],
		"rules": [
			{"rule_id": "R1-01", "rule_domain": "area_01", "text": "白天别信活人，晚上别信假人。", "delay_sec": "180", "penalty_id": "P1_haunt"},
			{"rule_id": "R1-02", "rule_domain": "area_01", "text": "天黑别出门，听到有人叫你名字也别应。", "delay_sec": "180", "penalty_id": "P1_haunt"},
		],
		"penalties": [{"penalty_id": "P1_haunt", "area_id": "area_01", "name": "失魂", "effect_text": "", "duration_sec": "60"}],
		"quests": [
			{
				"quest_id": "q1_01", "chapter": "1", "type": "main", "title": "主线·古村醒", "description": "",
				"objective_1_text": "与村民交谈", "objective_1_event": "talk_npc", "objective_1_target": "1",
				"objective_2_text": "读规则纸条", "objective_2_event": "read_note", "objective_2_target": "1",
				"objective_3_text": "击败田埂假人", "objective_3_event": "enemy_killed", "objective_3_target": "3",
				"reward_exp": "200", "reward_money": "100",
			},
			{
				"quest_id": "q1_02", "chapter": "1", "type": "main", "title": "主线·酒糟池底", "description": "",
				"objective_1_text": "喝酒", "objective_1_event": "wine_drunk", "objective_1_target": "1",
				"objective_2_text": "战斗胜利", "objective_2_event": "battle_won", "objective_2_target": "1",
				"reward_exp": "500", "reward_money": "200",
			},
		],
		"wines": [{"wine_id": "wine_crude", "name": "浊酒", "intox_add": "10", "description": ""}],
	}
	for table_name in defaults.keys():
		if not tables.has(table_name):
			tables[table_name] = defaults[table_name]
	_dt.set("_loaded", true)


func _connect_signals() -> void:
	_world.dialogue_requested.connect(func(speaker: String, lines: Array) -> void:
		_events["dialogue"].append({"speaker": speaker, "lines": lines}))
	_world.battle_requested.connect(func(config: Dictionary) -> void:
		_events["battle"].append(config))
	_world.interact_hint_changed.connect(func(text: String) -> void:
		_events["hint"].append(text))
	_world.shrine_used.connect(func() -> void:
		_events["shrine"] += 1)
	_world.wine_available.connect(func(wine_id: String) -> void:
		_events["wine_available"].append(wine_id))
	_world.drink_wine_requested.connect(func(wine_id: String) -> void:
		_events["drink"].append(wine_id))
	_world.rule_note_read.connect(func(rule_id: String, title: String, text: String) -> void:
		_events["note"].append({"rule_id": rule_id, "title": title, "text": text}))
	_world.enemy_killed_in_world.connect(func() -> void:
		_events["killed"] += 1)


func _run() -> void:
	await process_frame
	_dt = root.get_node_or_null("DataTables")
	_gs = root.get_node_or_null("GameState")
	_rm = root.get_node_or_null("RuleManager")
	_qm = root.get_node_or_null("QuestManager")
	_check(_dt != null and _gs != null and _rm != null and _qm != null, "autoload 就绪")
	if _dt == null or _gs == null or _rm == null or _qm == null:
		_finish()
		return
	_gs.reset()
	_rm.reset()
	_qm.reset()
	_ensure_fixture_tables()
	_rm.reset()

	# —— 1) 场景加载与基础构建 ——
	var packed: PackedScene = load("res://scenes/world/area_01.tscn") as PackedScene
	_check(packed != null, "area_01.tscn 可加载")
	if packed == null:
		_finish()
		return
	var inst: Node = packed.instantiate()
	_check(inst != null and inst is Node2D, "area_01 实例为 Node2D")
	if inst == null:
		_finish()
		return
	_world = inst
	_check(str(_world.get("area_id")) == "area_01", "area_id 默认 area_01")
	_world.visible = false
	root.add_child(_world)
	_connect_signals()
	await _frames(3)

	_check(_world.world_width >= 640.0 and _world.world_height >= 480.0, "世界尺寸合法（%sx%s）" % [str(_world.world_width), str(_world.world_height)])
	var reg_row: Dictionary = _dt.get_row("areas", "area_01", "area_id")
	if reg_row.is_empty():
		_check(is_equal_approx(_world.world_width, 2600.0) and is_equal_approx(_world.world_height, 1800.0), "缺 areas 表时用默认尺寸 2600x1800")
	else:
		_check(is_equal_approx(_world.world_width, _dt.to_number(reg_row.get("map_width", 2600), 2600.0)), "世界宽度读自 areas.csv")
		_check(is_equal_approx(_world.world_height, _dt.to_number(reg_row.get("map_height", 1800), 1800.0)), "世界高度读自 areas.csv")

	var player: Node = _world.get_player()
	_check(player != null and player is Node2D, "get_player() 返回已实例化玩家")
	if player == null:
		_finish()
		return
	_check(player.name == "PlayerCharacter", "玩家节点为 player.tscn 实例")
	_check(player.global_position.distance_to(_world._spawn_point) < 1.0, "玩家位于出生点")
	var cam: Camera2D = player.get_node_or_null("Camera") as Camera2D
	_check(cam != null, "玩家存在 Camera 子节点")
	if cam != null:
		_check(cam.limit_left == 0 and cam.limit_top == 0, "Camera 左上限位为 0")
		_check(cam.limit_right == int(ceil(_world.world_width)) and cam.limit_bottom == int(ceil(_world.world_height)), "Camera 右下限位等于世界尺寸")

	_check(str(_rm.active_rule_domain) == "area_01", "进入时调用 RuleManager.enter_domain(area_01)")
	_check(_world.get_node_or_null("Boundary") is StaticBody2D, "存在边界 StaticBody2D")
	var boundary: Node = _world.get_node_or_null("Boundary")
	if boundary != null:
		_check(boundary.get_child_count() == 4, "边界有四面墙")

	# —— 2) NPC / 纸条 / 遭遇点数据 ——
	var npcs: Array = _world._npcs
	var notes: Array = _world._notes
	var encounters: Array = _world._encounters
	_check(npcs.size() > 0, "NPC 已创建（%d 位）" % npcs.size())
	_check(notes.size() > 0, "纸条已创建（%d 张）" % notes.size())
	_check(encounters.size() >= 1, "遭遇点已创建（%d 个）" % encounters.size())
	for npc in npcs:
		var p: Vector2 = npc["pos"]
		_check(p.x >= 0.0 and p.x <= _world.world_width and p.y >= 0.0 and p.y <= _world.world_height, "NPC %s 位于地图内" % str(npc["name"]))
		_check((npc["lines"] as Array).size() > 0, "NPC %s 有对话台词" % str(npc["name"]))

	# —— 3) 纸条交互 ——
	var note0: Dictionary = notes[0]
	player.global_position = note0["pos"]
	await _frames(3)
	_check(_world.get_current_hint() != "", "靠近纸条时出现交互提示")
	_check(_events["hint"].size() > 0 and str(_events["hint"][_events["hint"].size() - 1]) != "", "interact_hint_changed 发出非空提示")
	_check(_world.interact(), "interact() 触发纸条")
	var note_rule_id: String = str(note0["rule_id"])
	if note_rule_id != "":
		_check(_rm.is_collected(note_rule_id), "纸条收录规则 %s 进规则簿" % note_rule_id)
	_check(_events["dialogue"].size() >= 1, "纸条发 dialogue_requested")
	_check(_events["note"].size() >= 1 and str(_events["note"][0]["rule_id"]) == note_rule_id and str(_events["note"][0]["text"]) != "", "纸条发 rule_note_read")
	var read_count: int = int(_qm.active_quests.get("q1_01", {}).get("objectives", {}).get("obj_2", -1)) if _qm.active_quests.has("q1_01") else 0
	# 任务未接取时 report_event 不报错；接取后再验证一次
	_qm.accept("q1_01")
	var note1: Dictionary = notes[1] if notes.size() > 1 else note0
	player.global_position = note1["pos"]
	await _frames(3)
	var read_before: int = _objective_progress("q1_01", "read_note")
	_world.interact()
	var read_after: int = _objective_progress("q1_01", "read_note")
	_check(read_after == read_before + 1, "读纸条上报 read_note（任务进度 %d→%d）" % [read_before, read_after])
	_check(read_count == 0, "未接任务时读纸条不崩溃")

	# —— 4) NPC 交互 ——
	var npc0: Dictionary = npcs[0]
	player.global_position = npc0["pos"]
	await _frames(3)
	_check(_world.get_current_hint().find(str(npc0["name"])) >= 0, "靠近 NPC 提示包含名字")
	var dlg_before: int = _events["dialogue"].size()
	var talk_before: int = _objective_progress("q1_01", "talk_npc")
	_check(_world.interact(), "interact() 触发 NPC")
	_check(_events["dialogue"].size() == dlg_before + 1, "NPC 发 dialogue_requested")
	var last_dlg: Dictionary = _events["dialogue"][_events["dialogue"].size() - 1]
	_check((last_dlg["lines"] as Array).size() > 0 and str(last_dlg["speaker"]) != "", "NPC 对话有说话人与台词")
	var talk_after: int = _objective_progress("q1_01", "talk_npc")
	_check(talk_after == talk_before + 1, "NPC 交谈上报 talk_npc")
	# 任务接取：找带 quest_id 的 NPC
	var quest_npc: Dictionary = {}
	for npc in npcs:
		if str(npc.get("quest_id", "")) != "":
			quest_npc = npc
			break
	if not quest_npc.is_empty():
		_qm.reset()
		player.global_position = quest_npc["pos"]
		await _frames(3)
		_world.interact()
		_check(_qm.active_quests.has(str(quest_npc["quest_id"])), "对话接取关联任务 %s" % str(quest_npc["quest_id"]))
		_qm.accept("q1_01")

	# —— 5) 土地庙 ——
	_gs.hero["max_hp"] = 1000
	_gs.hero["max_mp"] = 120
	_gs.hero["hp"] = 10
	_gs.hero["mp"] = 5
	_gs.hero_profile_changed.emit()
	player.global_position = _world._shrine_pos
	await _frames(3)
	_check(_world.get_current_hint().find("土地庙") >= 0, "靠近土地庙提示")
	_check(_world.interact(), "interact() 触发土地庙")
	_check(_events["shrine"] == 1, "土地庙发 shrine_used")
	_check(_gs.get_flag("shrine_pos") is Vector2 and (_gs.get_flag("shrine_pos") as Vector2).distance_to(_world._shrine_pos) < 1.0, "记录 shrine_pos 标记")
	_check(int(_gs.hero["hp"]) == 1000 and int(_gs.hero["mp"]) == 120, "土地庙回满 HP/MP")
	_check(int(player.hp) == 1000 and int(player.mp) == 120, "土地庙回满玩家 HP/MP")
	# 消账：叠暗记后进庙清除
	_rm.report_violation("R1-01")
	if _rm.has_retribution():
		player.global_position = _world._shrine_pos
		await _frames(2)
		_world.interact()
		_check(not _rm.has_retribution(), "土地庙清除未爆报应暗记")

	# —— 6) 酒糟池 ——
	player.global_position = _world._wine_pos
	await _frames(3)
	_check(_world.get_current_hint().find("酒") >= 0, "靠近酒糟池提示")
	_check(_world.interact(), "interact() 触发酒糟池")
	_check(_events["wine_available"].size() == 1 and str(_events["wine_available"][0]) != "", "发 wine_available(wine_id)")
	_check(_events["drink"].size() == 1 and str(_events["drink"][0]) == "wine_crude", "发 drink_wine_requested(wine_crude)")

	# —— 7) 遭遇点：interact 触发 + 60s 冷却 + 不重复 ——
	var enc0: Dictionary = encounters[0]
	_events["battle"].clear()
	player.global_position = enc0["pos"]
	await _frames(3)
	_check(_events["battle"].size() == 1, "靠近田埂假人自动发 battle_requested")
	if _events["battle"].size() >= 1:
		var cfg: Dictionary = _events["battle"][0]
		_check(cfg.has("enemies") and cfg.has("boss") and cfg.has("area_id"), "战斗配置包含 enemies/boss/area_id")
		_check(cfg["enemies"] == ["m1_scarecrow", "m1_scarecrow", "m1_scarecrow"], "遭遇敌人为 3 只田埂假人")
		_check(str(cfg["boss"]) == "" and str(cfg["area_id"]) == "area_01", "boss 为空、area_id = area_01")
	await _frames(5)
	_check(_events["battle"].size() == 1, "同一遭遇点不重复触发")
	_world.interact()
	_check(_events["battle"].size() == 1, "冷却期间 interact 不再触发")
	# 战斗胜利 → 移除遭遇点 + battle_won
	var enc_removed_before: int = 0
	_qm.reset()
	_qm.accept("q1_02")
	_world.on_battle_finished({"victory": true, "exp": 50, "money": 10, "enemies_killed": 3, "boss": "", "area_id": "area_01"})
	await _frames(3)
	_check(bool(enc0["defeated"]), "胜利后遭遇点标记已击败")
	_check(_events["killed"] >= 1, "胜利后发 enemy_killed_in_world")
	_check(_objective_progress("q1_02", "battle_won") >= 1, "胜利后上报 battle_won（q1_02 battle_won 进度 %d）" % _objective_progress("q1_02", "battle_won"))
	player.global_position = enc0["pos"]
	await _frames(4)
	_check(_events["battle"].size() == 1, "已击败遭遇点不再触发战斗")
	# 第二个遭遇点：失败 → 保留 + 60s 冷却
	_events["battle"].clear()
	var enc1: Dictionary = encounters[1] if encounters.size() > 1 else encounters[0]
	if encounters.size() > 1:
		player.global_position = enc1["pos"]
		await _frames(3)
		_check(_events["battle"].size() == 1, "第二遭遇点可触发战斗")
		_world.on_battle_finished({"victory": false})
		_check(not bool(enc1["defeated"]), "失败后遭遇点保留")
		_events["battle"].clear()
		player.global_position = enc1["pos"]
		await _frames(4)
		_check(_events["battle"].size() == 0, "失败后 60s 冷却内不再触发")

	# —— 8) set_world_active(false) ——
	_world.set_world_active(false)
	_check(not bool(player.input_enabled), "set_world_active(false) 禁用玩家输入")
	var hint_before: int = _events["hint"].size()
	player.global_position = npcs[0]["pos"]
	await _frames(3)
	_check(_world.get_current_hint() == "", "停用后交互提示清空")
	_check(_events["hint"].size() >= hint_before and str(_events["hint"][_events["hint"].size() - 1]) == "", "停用后 interact_hint_changed 发出空串")
	var battle_before: int = _events["battle"].size()
	_check(not _world.interact(), "停用后 interact 不触发")
	_check(_events["battle"].size() == battle_before, "停用后不触发战斗")
	_world.set_world_active(true)
	_check(bool(player.input_enabled), "set_world_active(true) 恢复玩家输入")

	# 玩家死亡时不可交互
	player.take_damage(999999, player.global_position)
	await _frames(2)
	_check(player.is_dead(), "玩家可被击倒（测试夹具）")
	_check(not _world.interact(), "玩家死亡时 interact 返回 false")
	_world.on_battle_finished({"victory": false, "area_id": "area_01"})

	# —— 9) reset_world ——
	_gs.hero["hp"] = 500
	_gs.hero["mp"] = 60
	_world.reset_world(true)
	await _frames(3)
	_check(int(_gs.hero["hp"]) == 500 and int(player.hp) == 500, "reset_world(preserve_vitals=true) 保留存档 HP/MP（QA-02）")
	_check(int(_gs.hero["mp"]) == 60 and int(player.mp) == 60, "reset_world(preserve_vitals=true) 保留灵力")
	_world.reset_world(false)
	await _frames(3)
	_check(not bool(enc0["defeated"]), "reset_world 清除已击败遭遇点")
	_check(_world._read_notes.is_empty(), "reset_world 清除已读纸条")
	_check(player.global_position.distance_to(_world._spawn_point) < 1.0, "reset_world 玩家回出生点")
	_check(not player.is_dead(), "reset_world 后玩家存活")
	_check(int(_gs.hero["hp"]) == int(_gs.hero["max_hp"]) and int(player.hp) == int(player.max_hp), "reset_world 恢复生命并同步")
	_check(bool(player.input_enabled), "reset_world 恢复输入")
	_check(str(_rm.active_rule_domain) == "area_01", "reset_world 重新进入规则域")

	# —— 10) 边界限制 ——
	player.global_position = Vector2(-500.0, -500.0)
	await _frames(3)
	_check(player.global_position.x >= 0.0 and player.global_position.y >= 0.0, "玩家被限制在世界范围内（左上）")
	player.global_position = Vector2(_world.world_width + 500.0, _world.world_height + 500.0)
	await _frames(3)
	_check(player.global_position.x <= _world.world_width and player.global_position.y <= _world.world_height, "玩家被限制在世界范围内（右下）")

	# 清理
	root.remove_child(_world)
	_world.queue_free()
	_gs.reset()
	_rm.reset()
	_qm.reset()
	_finish()


func _finish() -> void:
	print("[test_world] passed=%d failed=%d" % [_passes, _fails.size()])
	if _fails.is_empty():
		print("[test_world] ALL PASS")
		quit(0)
	else:
		print("[test_world] FAILURES: ", _fails)
		quit(1)
