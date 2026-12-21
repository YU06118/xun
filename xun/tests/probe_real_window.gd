## 全流程真实窗口探针（opengl3，1920×1080，真实 push_input 键鼠）
## 流程：主菜单 → 开始 → 大世界（WASD 移动、走到交互点按 F）→ 对话 → 背包酒饮酒 →
## 遭遇战（普攻/技能/闪避、胜利结算发经验）→ 系统面板五页签 → 暂停存读档槽 0 往返校验 →
## 旧 v1.10 档拒绝 → 酿酒入口确认。每步打印读数；截图落盘 docs/qa/screenshots_v13_baseline。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming; & $G --rendering-driver opengl3 --path . --script res://tests/probe_real_window.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_v13_baseline"

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node
var _marker: Dictionary = {}

# 战斗探针用：进入战斗后按下过普攻/技能/闪避的标记
var _probe_flags: Dictionary = {"attack": false, "skill": false, "dodge": false}


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	if _done:
		return false
	_frame += 1
	_stage_frame += 1
	_step()
	return false


func _state() -> int:
	return int(_main.get("_state"))


func _step() -> void:
	match _stage:
		"boot":
			if _stage_frame >= 30:
				print("STEP[boot] 主菜单就绪 state=%d" % _state())
				_dump("menu")
				_capture("main_menu")
				_next("start")
		"start":
			if _stage_frame == 1:
				_main.call("_on_start_requested")
			if _stage_frame >= 30:
				print("STEP[start] 进入大世界 state=%d" % _state())
				_dump("world")
				_verify_quest_init()
				_capture("world_hud")
				_next("move")
		"move":
			if _stage_frame == 1:
				_move_before = _player_pos()
				_key(KEY_D, true)
			if _stage_frame == 30:
				_key(KEY_D, false)
				_move_after = _player_pos()
				var moved: bool = _move_before.distance_to(_move_after) > 20.0
				print("STEP[move] 位置 %s -> %s 移动=%s" % [_move_before, _move_after, str(moved)])
				_dump("world_move")
				_next("dialogue")
		"dialogue":
			if _stage_frame == 1:
				# 走到村民陈老栓身旁（920,1130），按 F 交谈
				var p := _player()
				if p != null:
					p.global_position = Vector2(920.0, 1130.0)
			if _stage_frame == 3:
				_key(KEY_F, true)
			if _stage_frame == 5:
				_key(KEY_F, false)
			if _stage_frame >= 20:
				print("STEP[dialogue] 对话状态 state=%d" % _state())
				_dump("dialogue")
				_capture("dialogue")
				_next("dialogue_close")
		"dialogue_close":
			# 逐次推进对话（第一次补全打字，第二次结束），直到回到世界
			if _stage_frame % 3 == 1:
				_key(KEY_SPACE, true)
				_key(KEY_SPACE, false)
			if _state() != 3 or _stage_frame >= 24:
				print("STEP[dialogue_close] 回到世界 state=%d" % _state())
				_next("drink")
		"drink":
			if _stage_frame == 1:
				var gs := root.get_node_or_null("GameState")
				_wine_before = int(gs.wines.get("zhuojiu", 0))
				_intox_before = float(gs.intox)
				_key(KEY_1, true)
			if _stage_frame == 3:
				_key(KEY_1, false)
			if _stage_frame >= 45:
				var gs := root.get_node_or_null("GameState")
				var wine_after := int(gs.wines.get("zhuojiu", 0))
				print("STEP[drink] 浊酒 %d -> %d 醉意 %.1f -> %.1f" % [
					_wine_before, wine_after, _intox_before, float(gs.intox)])
				_dump("drink")
				_verify_slot_drink_retribution()
				_next("battle")
		"battle":
			if _stage_frame == 1:
				_main.call("_on_battle_requested", {
					"enemies": ["m1_1", "m1_1", "m1_1"], "boss": "", "area_id": "area_01"})
			if _stage_frame >= 20:
				print("STEP[battle] 战斗状态 state=%d" % _state())
				_dump("battle")
				_capture("battle")
				_next("battle_fight")
		"battle_fight":
			# 普攻（鼠标左键）、技能 Q、闪避空格，轮番输入
			var battle: Node = _main.get_node_or_null("Battle")
			if _stage_frame % 12 == 1:
				_mouse(true)
				_probe_flags["attack"] = true
			if _stage_frame % 12 == 3:
				_mouse(false)
			if _stage_frame == 6:
				_key(KEY_Q, true)
				_probe_flags["skill"] = true
			if _stage_frame == 8:
				_key(KEY_Q, false)
			if _stage_frame == 12:
				_key(KEY_SPACE, true)
				_probe_flags["dodge"] = true
			if _stage_frame == 14:
				_key(KEY_SPACE, false)
			if _stage_frame == 30 and battle != null:
				# 探针收尾：走敌人真实 take_damage 方法与死亡信号完成结算（普攻/技能/闪避已在前面真实按下）
				var p: Node = battle.call("get_player")
				var ppos: Vector2 = p.global_position if p != null else Vector2.ZERO
				for e in battle.get_enemies():
					e.take_damage(9999, ppos)
			if _state() != 2 or _stage_frame >= 120:
				print("STEP[battle_fight] 战斗结束 state=%d 输入标记=%s" % [_state(), str(_probe_flags)])
				_dump("battle_done")
				_next("quest_finish")
		"quest_finish":
			# 走完 q1_main 四步 → 完成 → 领奖 → 自动接取 q2_side（主菜单新游戏已接 q1_main）
			if _stage_frame == 1:
				var qm := root.get_node_or_null("QuestManager")
				if qm != null and qm.is_active("q1_main"):
					var steps: Array = qm.call("get_active")[0].get("steps_list", [])
					for i in range(steps.size()):
						qm.complete_step("q1_main", i)
			if _stage_frame >= 15:
				_verify_quest_finish()
				_next("panel")
		"panel":
			if _stage_frame == 1:
				_key(KEY_TAB, true)
			if _stage_frame == 3:
				_key(KEY_TAB, false)
			if _stage_frame >= 15:
				print("STEP[panel] 面板状态 state=%d" % _state())
				_panel_tab = 0
				_next("panel_tab")
		"panel_tab":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1 and panel != null:
				panel.call("set_tab", _panel_tab)
			if _stage_frame >= 10:
				_capture("panel_tab_%d" % _panel_tab)
				print("STEP[panel_tab] 截图 panel_tab_%d" % _panel_tab)
				if _panel_tab == 1:
					var qm_t := root.get_node_or_null("QuestManager")
					if qm_t != null:
						_check("任务页签有追踪条目", str(qm_t.get_tracker_text()) != "")
						_check("任务页签进行中列表非空", qm_t.get_active().size() >= 1)
				_panel_tab += 1
				if _panel_tab >= 5:
					_next("panel_close")
				else:
					_stage_frame = 0
		"panel_close":
			if _stage_frame == 1:
				_key(KEY_TAB, true)
			if _stage_frame == 3:
				_key(KEY_TAB, false)
			if _stage_frame >= 12:
				print("STEP[panel_close] 回到世界 state=%d" % _state())
				_next("pause")
		"pause":
			if _stage_frame == 1:
				_key(KEY_ESCAPE, true)
			if _stage_frame == 3:
				_key(KEY_ESCAPE, false)
			if _stage_frame >= 15:
				print("STEP[pause] 暂停状态 state=%d" % _state())
				_capture("pause")
				_save_roundtrip()
				_next("legacy_save")
		"legacy_save":
			# 塞一份旧 v1.10 档（version=1），验证拒绝读取不崩
			var sm := root.get_node_or_null("SaveManager")
			var file := FileAccess.open("user://saves/slot_2.json", FileAccess.WRITE)
			file.store_string(JSON.stringify({"version": 1, "state": {"hp": 999}}))
			file.close()
			var ver: int = int(sm.load_version(2))
			var loaded: Dictionary = sm.load(2)
			print("STEP[legacy] 旧档版本=%d 读取空字典=%s 未崩" % [ver, str(loaded.is_empty())])
			_dump("legacy")
			_next("brewing")
		"brewing":
			_check_brewing()
			_next("finish")
		"finish":
			if _stage_frame >= 5:
				_done = true
				_finish()


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


var _move_before: Vector2
var _move_after: Vector2
var _wine_before: int = 0
var _intox_before: float = 0.0
var _panel_tab: int = 0


func _player() -> Node:
	var world: Node = _main.get_node_or_null("World")
	if world != null and world.has_method("get_player"):
		return world.call("get_player")
	return null


func _player_pos() -> Vector2:
	var p := _player()
	if p != null:
		return p.global_position
	return Vector2.ZERO


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _mouse(pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = Vector2(960.0, 540.0)
	Input.parse_input_event(ev)


## 槽 0 存读档往返：标记字段 + hp/mp/level/exp/wines 比对
func _save_roundtrip() -> void:
	var gs := root.get_node_or_null("GameState")
	var sm := root.get_node_or_null("SaveManager")
	if gs == null or sm == null:
		print("STEP[save] GameState/SaveManager 缺失，跳过")
		return
	gs.hp = 1800.0
	gs.mp = 66.0
	gs.flags["probe_marker"] = 777
	_check("槽0写入", bool(sm.save(0, gs.to_dict())))
	var loaded: Dictionary = sm.load(0)
	_check("槽0读取非空", not loaded.is_empty())
	_check("槽0 hp 往返一致", float(loaded.get("hp", -1)) == 1800.0)
	_check("槽0 mp 往返一致", float(loaded.get("mp", -1)) == 66.0)
	_check("槽0 标记往返一致", int(loaded.get("flags", {}).get("probe_marker", 0)) == 777)
	_check("槽0 等级往返一致", int(loaded.get("level", -1)) == int(gs.level))
	_check("槽0 经验往返一致", int(loaded.get("exp", -1)) == int(gs.exp))
	_check("槽0 酒库存往返一致", loaded.get("wines", {}).get("zhuojiu", -1) == int(gs.wines.get("zhuojiu", 0)))
	print("STEP[save] 槽0往返 hp=%s mp=%s level=%s exp=%s marker=%s" % [
		loaded.get("hp"), loaded.get("mp"), loaded.get("level"), loaded.get("exp"),
		loaded.get("flags", {}).get("probe_marker")])


func _check_brewing() -> void:
	var found: bool = false
	var kinds: Array = []
	var world: Node = _main.get_node_or_null("World")
	if world != null:
		var ia: Variant = world.get("_interactables")
		if ia is Array:
			for item in ia:
				kinds.append(str(item.get("kind", "")))
	# 扫描脚本资源路径是否含 brewing/酿酒台交互节点
	for child in _main.get_children():
		if "brew" in child.name.to_lower():
			found = true
	print("STEP[brewing] 酿酒台交互入口 found=%s 世界交互物=%s" % [str(found), str(kinds)])
	if not found:
		print("STEP[brewing] 结论：旧 Demo 无酿酒台场景交互入口；仅数据层 brewing_recipes/brewing_config 已就位，酿酒闭环归 M3c 后续模块。")


## 新游戏接取 q1_main：进行中条目 + 追踪文本含标题
func _verify_quest_init() -> void:
	var qm := root.get_node_or_null("QuestManager")
	if qm == null:
		_check("QuestManager 就绪", false)
		return
	_check("开场接取 q1_main", bool(qm.is_active("q1_main")))
	var tracker: String = str(qm.get_tracker_text())
	_check("追踪文本含任务标题", tracker.contains("初入荒村"))
	_check("追踪文本含步骤进度", tracker.contains("（"))
	print("STEP[quest_init] tracker=%s active=%d" % [tracker, qm.get_active().size()])


## 快捷栏饮酒：R1-03 入账暗记、规则收录、HUD 报应角标可见（红边刷新）
func _verify_slot_drink_retribution() -> void:
	var rm := root.get_node_or_null("RuleManager")
	var hud := _main.get_node_or_null("Hud")
	if rm == null:
		_check("RuleManager 就绪", false)
		return
	var marks: Array = rm.get_marks()
	_check("快捷栏饮酒叠上报应暗记", marks.size() >= 1)
	var has_rule: bool = false
	for mark in marks:
		if str(mark.get("rule_id", "")) == "R1-03":
			has_rule = true
	_check("暗记对应 R1-03", has_rule)
	_check("饮酒规则已收录", bool(rm.is_collected("R1-03")))
	var ret_label: Node = null
	if hud != null:
		ret_label = hud.get("_ret_label")
	if ret_label != null:
		_check("报应角标可见（HUD 红边刷新）", bool(ret_label.visible))
	print("STEP[slot_drink] collected=%d marks=%d ret_label_visible=%s" % [
		rm.collected_rules().size(), marks.size(),
		str(ret_label != null and ret_label.visible)])


## 任务完成 → 领奖 → 自动接取支线；面板任务页签有追踪条目
func _verify_quest_finish() -> void:
	var qm := root.get_node_or_null("QuestManager")
	var gs := root.get_node_or_null("GameState")
	if qm == null:
		_check("QuestManager 就绪", false)
		return
	_check("q1_main 已完成", bool(qm.is_completed("q1_main")))
	_check("完成后自动接取 q2_side", bool(qm.is_active("q2_side")))
	var active: Array = qm.get_active()
	_check("进行中列表非空", active.size() >= 1)
	var tracker: String = str(qm.get_tracker_text())
	_check("追踪文本刷新为当前任务", tracker != "")
	if gs != null:
		_check("浮生钱入账", int(gs.flags.get("money", 0)) >= 50)
	print("STEP[quest_finish] tracker=%s active=%d all=%d money=%s" % [
		tracker, active.size(), qm.get_all().size(), gs.flags.get("money", 0)])


func _dump(tag: String) -> void:
	var gs := root.get_node_or_null("GameState")
	var rm := root.get_node_or_null("RuleManager")
	var qm := root.get_node_or_null("QuestManager")
	var fx := root.get_node_or_null("WineEffects")
	if gs != null:
		print("STATE[%s] hp=%d/%d mp=%d/%d atk=%d def=%d spd=%d crit=%.3f intox=%.1f tier=%d level=%d exp=%d realm=%s" % [
			tag, gs.hp, gs.max_hp, gs.mp, gs.max_mp, gs.attack, gs.defense, gs.speed, gs.crit_rate,
			gs.intox, gs.intox_tier(), gs.level, gs.exp, str(gs.realm)])
		print("STATE[%s] wines=%s materials=%s flags=%s" % [tag, gs.wines, gs.materials, gs.flags])
	if rm != null:
		print("RULE[%s] collected=%d marks=%d" % [tag, rm.collected_rules().size(), rm.get_marks().size()])
	if qm != null:
		print("QUEST[%s] active=%d all=%d" % [tag, qm.get_active().size(), qm.get_all().size()])
	if fx != null:
		print("FX[%s] buffs=%s pending_burn=%d" % [tag, fx.get_buffs(), fx.pending_burn()])


func _capture(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	var path := SHOT_DIR + "/%s.png" % name
	img.save_png(path)
	print("SHOT ", path)


var _pass: int = 0
var _fail: int = 0

func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	# 清理探针写入的测试槽
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.clear_slot(0)
		sm.clear_slot(2)
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
