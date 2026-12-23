## 《醺》Demo G-1 主线任务事件名 / QuestManager 推进契约测试（headless，严格口径）
## 覆盖：
## ① quests.csv q1_main 四步事件对齐 v1.1 表3：走访去重 → 纸条/异常 → night_ring_enter_house → 祠堂/池底/阁楼 explore_mark + boss_ready；
## ② step0 仅三个不同 npc_id 才完成，重复 npc_id 不推进；
## ③ step1 只认实体规则/异常事件（read_note|explore_mark），不接受 q1_visit_three；
## ④ step2 只接受 night_ring_enter_house；
## ⑤ step3 需 shrine/pool_bottom/attic 三个不同地点各登记一次后才 boss_ready，无 q1_high_point 兼容捷径；
## ⑥ q2/q3 支线只守数据契约：专用事件推进，通用 explore_mark/read_note 不误推；sq1_03 别名重定向 q3_side；
## ⑦ 存档往返：走访/地点登记与 boss_ready 标记持久化。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_g1_quest_contract.gd

extends SceneTree

const Q1_MAIN := "q1_main"

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _qm: Node
var _dt: Node

var _boss_ready_count: int = 0


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _run() -> void:
	_check("GameState 已就绪", _gs != null)
	_check("QuestManager 已就绪", _qm != null)
	_check("DataTables 已就绪", _dt != null)
	if _qm == null or _dt == null:
		return

	_qm.boss_ready.connect(Callable(self, "_on_boss_ready"))

	_test_table_contract()
	_test_q1_four_steps()
	_test_side_contract()
	_test_save_restore()


# ————————————————————————————— ① 表数据契约 —————————————————————————————

func _row(qid: String) -> Dictionary:
	return _dt.find_row("quests", "id", qid)


func _events(qid: String) -> Array:
	var row := _row(qid)
	return str(row.get("step_events", "")).split(";")


func _alts(cell: String) -> Array:
	var out: Array = []
	for a in cell.split("|"):
		var s := a.strip_edges()
		if s != "":
			out.append(s)
	return out


func _test_table_contract() -> void:
	# q1_main 四步事件对齐契约
	var q1: Dictionary = _row(Q1_MAIN)
	_check("G-1 quests 表存在 q1_main", not q1.is_empty())
	if q1.is_empty():
		return
	var steps: Array = str(q1.get("steps", "")).split(";")
	_check("G-1 q1_main 保持 4 步", steps.size() == 4)
	var evs: Array = _events(Q1_MAIN)
	_check("G-1 第1步事件为 talk_npc（走访去重）", evs[0] == "talk_npc")
	var step1_alts := _alts(evs[1])
	_check("G-1 第2步备选含 read_note（实体规则纸条）", step1_alts.has("read_note"))
	_check("G-1 第2步备选含 explore_mark（异常线索）", step1_alts.has("explore_mark"))
	_check("G-1 第2步不接受旧专用事件 q1_visit_three", not step1_alts.has("q1_visit_three"))
	_check("G-1 第3步事件为 night_ring_enter_house", evs[2] == "night_ring_enter_house")
	var step3_alts := _alts(evs[3])
	_check("G-1 第4步备选含 explore_mark（祠堂/池底/阁楼）", step3_alts.has("explore_mark"))
	_check("G-1 第4步不接受旧专用事件 q1_high_point", not step3_alts.has("q1_high_point"))

	# q2_side / q3_side 既有支线数据契约
	var q2: Array = _events("q2_side")
	_check("G-1 q2_side 事件为 talk_npc;ashou_hide_1;ashou_hide_2;ashou_well",
		q2 == ["talk_npc", "ashou_hide_1", "ashou_hide_2", "ashou_well"])
	var q3: Array = _events("q3_side")
	_check("G-1 q3_side 事件为 talk_npc;baiwu_find_wine;talk_npc",
		q3 == ["talk_npc", "baiwu_find_wine", "talk_npc"])

	# sq1_03 别名重定向 q3_side
	_check("G-1 sq1_03 别名重定向到 q3_side", _qm.accept("sq1_03"))
	_check("G-1 别名接取后 q3_side 进行中", _qm.is_active("q3_side"))
	_check("G-1 别名不另开 sq1_03 条目", not _qm._quests.has("sq1_03"))
	_qm.reset()


# ————————————————————————————— ②③④ q1 四步推进 —————————————————————————————

func _test_q1_four_steps() -> void:
	_qm.start_quest(Q1_MAIN)
	_check("G-1 接取后停在第 0 步", int(_qm.get_step(Q1_MAIN)) == 0)
	_check("G-1 未到末步前 boss_ready 为否", not bool(_qm.is_boss_ready(Q1_MAIN)))

	# step0：同一 npc_id 重复入账只记一次，未满三个不同 npc_id 不推进
	_qm.report_event("talk_npc", 1, "npc_01_chen")
	_qm.report_event("talk_npc", 1, "npc_01_chen")
	_check("G-1 重复同一 npc_id 走访登记不重复", int(_qm._quests[Q1_MAIN].get("visited", []).size()) == 1)
	_check("G-1 未满三户不推进 step0", int(_qm.get_step(Q1_MAIN)) == 0)
	_qm.report_event("talk_npc", 1, "npc_01_laozhou")
	_check("G-1 两户仍不推进 step0", int(_qm.get_step(Q1_MAIN)) == 0)
	_qm.report_event("talk_npc", 1, "npc_01_qingyang")
	_check("G-1 三户不同 npc_id 凑齐后推进到第 2 步", int(_qm.get_step(Q1_MAIN)) == 1)

	# step1：错误事件不跳步；旧专用事件 q1_visit_three 不再被接受
	_qm.report_event("enemy_killed")
	_check("G-1 错误事件不推进", int(_qm.get_step(Q1_MAIN)) == 1)
	_qm.report_event("q1_visit_three")
	_check("G-1 q1_visit_three 不再推进 step1", int(_qm.get_step(Q1_MAIN)) == 1)

	# step1：实体规则纸条 read_note 入账推进（备选 explore_mark 同组）
	_qm.report_event("read_note")
	_check("G-1 读纸条推进到第 3 步（备夜完成）", int(_qm.get_step(Q1_MAIN)) == 2)

	# step2：只接受 night_ring_enter_house；其余事件在此步不推进
	_qm.report_event("explore_mark")
	_qm.report_event("read_note")
	_qm.report_event("talk_npc")
	_check("G-1 非躲屋事件在 step2 不推进", int(_qm.get_step(Q1_MAIN)) == 2)
	_qm.report_event("night_ring_enter_house")
	_check("G-1 night_ring_enter_house 推进到第 4 步", int(_qm.get_step(Q1_MAIN)) == 3)

	# step3：祠堂/池底/阁楼三个不同地点各登记一次，齐套才完成并 boss_ready
	_qm.report_event("explore_mark", 1, "shrine")
	_check("G-1 祠堂登记后仍在 step3", int(_qm.get_step(Q1_MAIN)) == 3)
	_qm.report_event("explore_mark", 1, "pool_bottom")
	_check("G-1 池底登记后仍在 step3", int(_qm.get_step(Q1_MAIN)) == 3)
	_check("G-1 两地点未齐不完成", not bool(_qm.is_completed(Q1_MAIN)))
	_qm.report_event("explore_mark", 1, "attic")
	_check("G-1 三地点齐套后主线完成", bool(_qm.is_completed(Q1_MAIN)))
	_check("G-1 末步完成后 boss_ready 为是", bool(_qm.is_boss_ready(Q1_MAIN)))
	_check("G-1 boss_ready 信号触发一次", _boss_ready_count == 1)

	# boss_ready 事件入账（主线闸门就绪上报），重复上报幂等不报错
	_qm.report_event("boss_ready")
	_check("G-1 boss_ready 重复上报幂等不报错", bool(_qm.is_completed(Q1_MAIN)))


# ————————————————————————————— ⑤ 支线数据契约 —————————————————————————————

func _test_side_contract() -> void:
	_qm.start_quest("q3_side")
	_check("G-1 q3_side 接取后第 0 步", int(_qm.get_step("q3_side")) == 0)
	# 通用事件不误推找酒步
	_qm.report_event("explore_mark")
	_qm.report_event("read_note")
	_check("G-1 通用 explore_mark/read_note 不误推 q3_side", int(_qm.get_step("q3_side")) == 0)
	# 与白五对话 → 进入找酒步；专用事件推进
	_qm.report_event("talk_npc")
	_check("G-1 talk_npc 完成 q3_side 第 0 步", int(_qm.get_step("q3_side")) == 1)
	_qm.report_event("baiwu_find_wine")
	_check("G-1 baiwu_find_wine 推进 q3_side 到第 2 步", int(_qm.get_step("q3_side")) == 2)
	_qm.report_event("talk_npc")
	_check("G-1 回报 talk_npc 完成 q3_side", bool(_qm.is_completed("q3_side")))

	_qm.start_quest("q2_side")
	_qm.report_event("explore_mark")
	_check("G-1 explore_mark 不误推 q2_side", int(_qm.get_step("q2_side")) == 0)
	_qm.report_event("talk_npc")
	_check("G-1 talk_npc 完成 q2_side 第 0 步", int(_qm.get_step("q2_side")) == 1)
	_qm.report_event("ashou_hide_1")
	_check("G-1 ashou_hide_1 推进 q2_side 到第 2 步", int(_qm.get_step("q2_side")) == 2)
	_qm.report_event("ashou_hide_2")
	_check("G-1 ashou_hide_2 推进 q2_side 到第 3 步", int(_qm.get_step("q2_side")) == 3)
	_qm.report_event("ashou_well")
	_check("G-1 ashou_well 完成 q2_side", bool(_qm.is_completed("q2_side")))
	_qm.reset()


# ————————————————————————————— ⑥ 存档往返 —————————————————————————————

func _test_save_restore() -> void:
	_qm.start_quest(Q1_MAIN)
	_qm.report_event("talk_npc", 1, "npc_01_chen")
	_qm.report_event("talk_npc", 1, "npc_01_laozhou")
	var snap: Dictionary = _qm.to_dict()
	_qm.from_dict({})
	_qm.from_dict(snap)
	_check("G-1 读档后 q1_main 仍在进行中", _qm.is_active(Q1_MAIN))
	var visited: Array = _qm._quests[Q1_MAIN].get("visited", [])
	_check("G-1 走访 npc_id 登记随存档保留", visited.has("npc_01_chen") and visited.has("npc_01_laozhou"))
	_check("G-1 读档后 boss_ready 标记保留", bool(_qm.is_boss_ready(Q1_MAIN)) == false)
	_qm.reset()


# ————————————————————————————— 工具 —————————————————————————————

func _on_boss_ready(_id: String) -> void:
	_boss_ready_count += 1


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
