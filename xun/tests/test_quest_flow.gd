## v1.3 任务链路 + 报应收口基线测试（headless，不依赖场景/玩家节点）
## 覆盖：任务接取→追踪→逐步完成→领奖全链；未知 id / 重复接取 / 跳步拒绝；存档往返；
## 饮酒违规（R1-03）经 report_violation 收录并叠暗记、信号触发、土地庙消账清空。
## 运行：$G --headless --path <xun> --script res://tests/test_quest_flow.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _qm: Node
var _rm: Node
var _dt: Node

var _quest_started_count: int = 0
var _step_done_count: int = 0
var _quest_completed_count: int = 0
var _mark_added_count: int = 0
var _marks_cleared_count: int = 0


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	_rm = root.get_node_or_null("RuleManager")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _run() -> void:
	_check("QuestManager 已就绪", _qm != null)
	_check("RuleManager 已就绪", _rm != null)
	_check("DataTables 已就绪", _dt != null)
	if _qm == null or _rm == null or _dt == null:
		return

	_connect_signals()

	# ---- 任务表 id 口径（P1-①：旧 q1_01/q1_02 不得残留）----
	var quest_ids: Array = []
	for row in _dt.get_table("quests"):
		quest_ids.append(str(row.get("id", "")))
	_check("任务表含 q1_main", quest_ids.has("q1_main"))
	_check("任务表含 q2_side", quest_ids.has("q2_side"))
	_check("旧错误 id q1_01 已移除", not quest_ids.has("q1_01"))
	_check("旧错误 id q1_02 已移除", not quest_ids.has("q1_02"))

	# ---- 接取 → 追踪 ----
	var accepted: bool = bool(_qm.start_quest("q1_main"))
	_check("接取 q1_main 成功", accepted)
	_check("q1_main 处于进行中", bool(_qm.is_active("q1_main")))
	_check("追踪文本含任务标题", str(_qm.get_tracker_text()).contains("初入荒村"))
	var active: Array = _qm.get_active()
	_check("进行中列表含 q1_main", active.size() == 1 and str(active[0].get("id", "")) == "q1_main")
	var merged: Dictionary = active[0]
	_check("合并行标题非空", str(merged.get("title", "")) != "")
	_check("合并行步骤数为 4", merged.get("steps_list", []).size() == 4)

	# 非法接取
	_check("未知 id 接取返回 false", not bool(_qm.start_quest("q9_missing")))
	_check("重复接取返回 false", not bool(_qm.start_quest("q1_main")))

	# ---- 逐步完成（跳步拒绝）----
	var skip: Dictionary = _qm.complete_step("q1_main", 2)
	_check("跳步被拒绝", not bool(skip.get("ok", false)) and str(skip.get("reason", "")) == "skip_step")

	var steps: Array = merged.get("steps_list", [])
	for i in range(steps.size()):
		var res: Dictionary = _qm.complete_step("q1_main", i)
		_check("完成第 %d 步" % (i + 1), bool(res.get("ok", false)))
	_check("逐步完成后任务已结", bool(_qm.is_completed("q1_main")))
	_check("步骤完成信号触发", _step_done_count == steps.size())
	_check("任务完成信号触发", _quest_completed_count == 1)

	# ---- 领奖 ----
	var money_before: int = int(_gs.flags.get("money", 0))
	var reward: Dictionary = _qm.claim_reward("q1_main")
	_check("领奖成功", bool(reward.get("ok", false)))
	_check("浮生钱入账 +50", int(_gs.flags.get("money", 0)) == money_before + 50)
	var clues: Array = _gs.flags.get("quest_clues", [])
	_check("线索文本持久化", clues.size() > 0)
	var second_claim: Dictionary = _qm.claim_reward("q1_main")
	_check("重复领奖被拒绝", not bool(second_claim.get("ok", false)))

	# ---- 存档往返 ----
	var snap: Dictionary = _qm.to_dict()
	_qm.from_dict(snap)
	_check("读档后任务已结保留", bool(_qm.is_completed("q1_main")))
	var all_after: Array = _qm.get_all()
	_check("往返后任务条目保留", all_after.size() == 1)

	# ---- 饮酒违规收口（P1-②：快捷栏与酒池共用 report_violation）----
	_check("开场无暗记", not bool(_rm.has_retribution()))
	var violated: bool = bool(_rm.report_violation("R1-03"))
	_check("饮酒违规入账成功", violated)
	_check("规则已收录", bool(_rm.is_collected("R1-03")))
	var marks: Array = _rm.get_marks()
	var has_mark: bool = false
	for mark in marks:
		if str(mark.get("rule_id", "")) == "R1-03":
			has_mark = true
			_check("暗记惩罚条目为 P1_hunpo", str(mark.get("penalty_id", "")) == "P1_hunpo")
			_check("暗记到期时间为正", float(mark.get("due", 0.0)) > 0.0)
	_check("暗记已叠到 R1-03", has_mark)
	_check("暗记入账信号触发", _mark_added_count == 1)
	_check("入账后有报应暗记", bool(_rm.has_retribution()))

	# 土地庙消账
	_rm.clear_marks_at_shrine()
	_check("消账后无暗记", not bool(_rm.has_retribution()))
	_check("消账信号触发", _marks_cleared_count == 1)


func _connect_signals() -> void:
	if not _qm.quest_started.is_connected(Callable(self, "_on_q_started")):
		_qm.quest_started.connect(Callable(self, "_on_q_started"))
	if not _qm.step_done.is_connected(Callable(self, "_on_q_step_done")):
		_qm.step_done.connect(Callable(self, "_on_q_step_done"))
	if not _qm.quest_completed.is_connected(Callable(self, "_on_q_completed")):
		_qm.quest_completed.connect(Callable(self, "_on_q_completed"))
	if not _rm.mark_added.is_connected(Callable(self, "_on_mark_added")):
		_rm.mark_added.connect(Callable(self, "_on_mark_added"))
	if not _rm.marks_cleared.is_connected(Callable(self, "_on_marks_cleared")):
		_rm.marks_cleared.connect(Callable(self, "_on_marks_cleared"))


func _on_q_started(_id: String) -> void:
	_quest_started_count += 1


func _on_q_step_done(_id: String, _step: int) -> void:
	_step_done_count += 1


func _on_q_completed(_id: String) -> void:
	_quest_completed_count += 1


func _on_mark_added(_rule_id: String, _due_sec: float) -> void:
	_mark_added_count += 1


func _on_marks_cleared() -> void:
	_marks_cleared_count += 1


func _finish() -> void:
	_print_result()
	quit(1 if _fail > 0 else 0)


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _print_result() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
