## 《醺》第一章审查清单 CH1-07 / CH1-11 回归测试（headless）
## 覆盖：
## ① q2_side step_events 为专用事件且不含 explore_mark；
## ② report_event("explore_mark") 不推进 q2_side；未接取时无躲藏点；
## ③ 接取并完成第 0 步后第 1 个躲藏点出现，交互上报 ashou_hide_1 → step=2，
##    第 2 点出现，交互 → step=3，第 3 步不再注册躲藏点；
## ④ step==3 交互老井上报 ashou_well → q2_side 完成，flag 置位，台词含枯井/洞府；
## ⑤ 老井在未接取 / 已完成状态台词与 hint 正确；
## ⑥ 不可在错误步误推进 / 重复领。
## 运行：$G --headless --path <xun> --script res://tests/test_ch1_p1_ashou_well.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null
var _player: Node = null
var _dialogue_lines: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_check("main.tscn 可加载", false)
		_finish()
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(0.6).timeout
	_main.call("_on_start_requested")
	await create_timer(0.6).timeout
	# _on_start_requested 会 reset 新档 flag 触发必遇猫，须在开局后收猫并恢复 world_active，避免帧时序偶发遮挡 F 交互
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
		ys.call("_despawn_cat")
	_world = _main.get_node_or_null("World")
	if _world != null:
		_world.call("set_world_active", true)
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return
	_player = _world.get_player()
	_check("玩家节点已生成", _player != null)
	_world.connect("dialogue_requested", Callable(self, "_on_dialogue"))

	await _test_table_events()
	await _test_well_pre_quest()
	await _test_unstarted_no_spot()
	await _test_hide_flow()
	await _test_well_third_lead()
	await _test_well_after_complete()

	_main.queue_free()
	await process_frame
	await process_frame
	_finish()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _gs() -> Node:
	return root.get_node("GameState")


func _qm() -> Node:
	return root.get_node("QuestManager")


func _find_by_key(key: String) -> Dictionary:
	for item in _world.get_interactables():
		if str(item.get("key", "")) == key:
			return item
	return {}


func _find_hide() -> Array:
	var out: Array = []
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == "ashou_hide":
			out.append(item)
	return out


func _interact(item: Dictionary) -> bool:
	_player.global_position = (item["pos"] as Vector2) + Vector2(10.0, 10.0)
	var acted: bool = bool(_world.call("interact"))
	await _close_dialogue()
	return acted


func _close_dialogue() -> void:
	var d: Node = _main.get("_dialogue")
	if d != null and d.has_method("hide_box"):
		d.call("hide_box")
	if _main.has_method("_on_dialogue_finished"):
		_main.call("_on_dialogue_finished")
	await process_frame
	await process_frame
	_world.call("set_world_active", true)


func _on_dialogue(_speaker: String, lines: Array) -> void:
	_dialogue_lines.append_array(lines)


func _lines_text() -> String:
	var out: Array = []
	for l in _dialogue_lines:
		out.append(str(l))
	return "｜".join(out)


## 直接构造 QuestManager 状态后，手动重建交互点（游戏内由钩子函数触发重建）。
func _refresh_world() -> void:
	_world.call("_rebuild_interactables")
	_world.call("_update_hint")


func _well_hint() -> String:
	var well := _find_by_key("well")
	if well.is_empty():
		return ""
	_player.global_position = (well["pos"] as Vector2) + Vector2(12.0, 12.0)
	_world.call("_update_hint")
	return _world.get_current_hint()


# ————————————————————————————— ① 表内事件为专用事件 —————————————————————————————

func _test_table_events() -> void:
	var dt := root.get_node("DataTables")
	var row: Dictionary = dt.find_row("quests", "id", "q2_side")
	_check("CH1-07 quests 表存在 q2_side", not row.is_empty())
	if row.is_empty():
		return
	var evs: Array = str(row.get("step_events", "")).split(";")
	_check("CH1-07 step_events 为 talk_npc;ashou_hide_1;ashou_hide_2;ashou_well",
		evs == ["talk_npc", "ashou_hide_1", "ashou_hide_2", "ashou_well"])
	_check("CH1-07 step_events 不再含 explore_mark", not evs.has("explore_mark"))


# ————————————————————————————— ⑤ 未接取时老井台词与 hint —————————————————————————————

func _test_well_pre_quest() -> void:
	var qm := _qm()
	qm.reset()
	_dialogue_lines.clear()
	var well := _find_by_key("well")
	_check("CH1-11 老井交互点已注册", not well.is_empty())
	if well.is_empty():
		return
	await _interact(well)
	var text := _lines_text()
	_check("CH1-11 任务前老井保留井绳 / 回声氛围文案", text.contains("井绳") and text.contains("井底"))
	_check("CH1-11 任务前 q2_side 未接取", not qm.is_active("q2_side"))
	_check("CH1-11 任务前 hint 为查看老井", _well_hint() == "F 查看老井")


# ————————————————————————————— ② 未接取 / explore_mark 不误推进 —————————————————————————————

func _test_unstarted_no_spot() -> void:
	var qm := _qm()
	qm.reset()
	_check("CH1-07 未接取时不注册躲藏点", _find_hide().is_empty())
	_check("CH1-07 未接取时 current_spot 为空", _world.call("_ashou_current_spot").is_empty())
	qm.report_event("explore_mark")
	_check("CH1-07 explore_mark 不会接取 q2_side", not qm.is_active("q2_side"))


# ————————————————————————————— ③⑥ 捉迷藏流程 + 错误步守卫 —————————————————————————————

func _test_hide_flow() -> void:
	var qm := _qm()
	var gs := _gs()
	qm.reset()
	gs.flags["ashou_hide_count"] = 0

	qm.start_quest("q2_side")
	_check("CH1-07 接取后停在第 0 步", int(qm.get_step("q2_side")) == 0)
	# 最终契约：accept 后 report_event("talk_npc") 完成第 0 步；测试直接构造该状态
	qm.report_event("talk_npc")
	_refresh_world()
	_check("CH1-07 完成第 0 步后进入第 1 步", int(qm.get_step("q2_side")) == 1)

	# ② explore_mark 在进行中也不误推进
	qm.report_event("explore_mark")
	_check("CH1-07 进行中 explore_mark 不误推进", int(qm.get_step("q2_side")) == 1)

	var spot1 := _find_by_key("ashou_hide_1")
	_check("CH1-07 第 1 个躲藏点（晒谷场）已注册", not spot1.is_empty())
	_check("CH1-07 第 2 个躲藏点尚未出现", _find_by_key("ashou_hide_2").is_empty())
	if spot1.is_empty():
		return

	# ⑥ 错误点位 / 错误步不推进：伪造第 2 个点的字典在第 1 步交互
	var fake_spot := {"key": "ashou_hide_2", "label": "祠堂后", "event": "ashou_hide_2", "pos": Vector2(1350.0, 250.0)}
	_world.call("_interact_ashou_hide", {"spot": fake_spot})
	_check("CH1-07 错误步交互不推进", int(qm.get_step("q2_side")) == 1)

	# ③ 第一次躲藏
	_dialogue_lines.clear()
	await _interact(spot1)
	_check("CH1-07 找到阿寿后推进到第 2 步", int(qm.get_step("q2_side")) == 2)
	_check("CH1-07 躲藏计数记为 1", int(gs.flags.get("ashou_hide_count", -1)) == 1)
	_check("CH1-07 第 1 个躲藏点完成后不再出现", _find_by_key("ashou_hide_1").is_empty())
	var spot2 := _find_by_key("ashou_hide_2")
	_check("CH1-07 第 2 个躲藏点（祠堂后）已注册", not spot2.is_empty())

	# ⑥ 进行中其他步（第 2 步）交互老井不完成任务
	var well := _find_by_key("well")
	if not well.is_empty():
		_dialogue_lines.clear()
		await _interact(well)
		_check("CH1-11 第 3 步前交互老井不完成 q2_side", not qm.is_completed("q2_side") and qm.is_active("q2_side"))

	# ③ 第二次躲藏
	_dialogue_lines.clear()
	await _interact(spot2)
	_check("CH1-07 找到阿寿后推进到第 3 步", int(qm.get_step("q2_side")) == 3)
	_check("CH1-07 躲藏计数记为 2", int(gs.flags.get("ashou_hide_count", -1)) == 2)
	_check("CH1-07 第 3 步不再注册躲藏点", _find_hide().is_empty())
	_check("CH1-07 current_spot 在第 3 步为空", _world.call("_ashou_current_spot").is_empty())


# ————————————————————————————— ④ 第三次枯井带路 + 洞府入口 —————————————————————————————

func _test_well_third_lead() -> void:
	var qm := _qm()
	var gs := _gs()
	_check("CH1-11 进入第 3 步", qm.is_active("q2_side") and int(qm.get_step("q2_side")) == 3)
	var well := _find_by_key("well")
	if well.is_empty():
		return
	# 交互前先取第 3 步 hint（完成后会切换为已完成口径）
	var lead_hint := _well_hint()
	_dialogue_lines.clear()
	await _interact(well)
	_check("CH1-11 井边交互完成 q2_side", qm.is_completed("q2_side"))
	# 探索未到 75%：带路到井边但洞府暗缝仍被枯藤封住，入口 flag 不置位。
	_check("CH1-11 探索未到 75% 入口不置位", not bool(gs.flags.get("ashou_well_entrance_shown", false)))
	var text := _lines_text()
	_check("CH1-11 第三次台词含枯井 / 暗缝", text.contains("枯井") and text.contains("暗缝"))
	_check("CH1-11 第 3 步 hint 为跟随阿寿", lead_hint == "F 枯井边·跟随阿寿")


# ————————————————————————————— ⑤ 已完成后台词与 hint —————————————————————————————

func _test_well_after_complete() -> void:
	var qm := _qm()
	var gs := _gs()
	_check("CH1-11 q2_side 已完成", qm.is_completed("q2_side"))
	# 先凑探索到 75%（18/24），枯井洞府暗缝才开放并置入口 flag。
	_mark_explore_points(18)
	_dialogue_lines.clear()
	var well := _find_by_key("well")
	if well.is_empty():
		return
	await _interact(well)
	var text := _lines_text()
	_check("CH1-11 完成后台词提及井壁暗缝 / 洞府", text.contains("暗缝") or text.contains("洞府"))
	_check("CH1-11 探索到 75% 入口 flag 置位", bool(gs.flags.get("ashou_well_entrance_shown", false)))
	_check("CH1-11 完成后 hint 为隐藏洞府入口", _well_hint() == "F 查看枯井（隐藏洞府入口）")
	_check("CH1-11 完成后再看井仍记探索点", gs.explore_visited("area_01").has("well"))

	# 清理本测试写入的状态
	qm.reset()
	gs.flags["ashou_hide_count"] = 0
	gs.flags["ashou_well_entrance_shown"] = false


## 手动凑 n 个探索点（验证 75% 枯井洞府门槛）。
func _mark_explore_points(n: int) -> void:
	var gs := _gs()
	for i in range(n):
		gs.mark_explore("area_01", "test_marker_%d" % i)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
