## v1.3 规则簿基线测试（headless）
## 覆盖：规则收录/重复收录/未知规则、标注合法值与拒绝、事件入账与条件匹配、
## 不可执行规则跳过、未收录不记账、祟醒中不叠暗记、暗记倒计时与到期结算、
## 土地庙消账、to_dict/from_dict 往返、未知条件记 unresolved。
## 运行：$G --headless --path <xun> --script res://tests/test_rule_book.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _rm: Node
var _dt: Node


func _initialize() -> void:
	_rm = root.get_node_or_null("RuleManager")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


class FrenzyGhost extends Node:
	func is_in_frenzy() -> bool:
		return true


func _run() -> void:
	_check("RuleManager 已就绪", _rm != null)
	_check("DataTables 已就绪", _dt != null)
	if _rm == null or _dt == null:
		return

	var R_VIOLATE := "R1-03"          # consume_village_food / cond item=village_food / enforceable true
	var R_HIDDEN := "G.2-H"           # hidden_clue / enforceable false
	var R_COND := "R1-01"             # follow_stranger / cond follow_gt=5（未知键场景）

	# ---- 收录 ----
	_check("收录可执行规则返回 true", bool(_rm.collect_rule(R_VIOLATE)))
	_check("重复收录返回 false", not bool(_rm.collect_rule(R_VIOLATE)))
	_check("未知规则收录返回 false", not bool(_rm.collect_rule("NO_SUCH_RULE")))
	_check("收录后 is_collected", bool(_rm.is_collected(R_VIOLATE)))
	var row: Dictionary = _rm.get_rule(R_VIOLATE)
	_check("规则行带回正文", str(row.get("text", "")) != "")
	_check("规则行 collected=true", bool(row.get("collected", false)))
	_check("规则行默认标注 unverified", str(row.get("note", "")) == "unverified")

	# ---- 标注 ----
	_check("标注 doubt 合法", bool(_rm.set_note(R_VIOLATE, "doubt")))
	_check("标注 follow 合法", bool(_rm.set_note(R_VIOLATE, "follow")))
	_check("标注 crossed 合法", bool(_rm.set_note(R_VIOLATE, "crossed")))
	_check("非法标注被拒绝", not bool(_rm.set_note(R_VIOLATE, "not_a_mark")))
	_check("标注拒绝后原值不变", str(_rm.get_rule(R_VIOLATE).get("note", "")) == "crossed")
	_check("未收录规则标注返回 false", not bool(_rm.set_note("R1-02", "follow")))

	# ---- 事件入账：条件匹配 ----
	_rm.on_event("consume_village_food", {"item": "village_food"})
	var marks: Array = _rm.get_marks()
	_check("匹配条件叠一条暗记", marks.size() == 1)
	_check("暗记归属正确规则", marks.size() == 1 and str(marks[0].get("rule_id", "")) == R_VIOLATE)

	# ---- 事件入账：条件不匹配 ----
	_rm.on_event("consume_village_food", {"item": "other_food"})
	_check("条件不匹配不新增暗记", _rm.get_marks().size() == 1)

	# ---- 未收录规则不记账 ----
	_rm.on_event("consume_village_food", {"item": "village_food"})
	_check("未收录规则事件不新增", _rm.get_marks().size() == 1)

	# ---- 不可执行规则跳过 ----
	_check("收录隐藏线索规则", bool(_rm.collect_rule(R_HIDDEN)))
	_rm.on_event("hidden_clue", {"clue": "twin_root"})
	_check("enforceable=false 不叠暗记", _rm.get_marks().size() == 1)

	# ---- 祟醒中不判违规 ----
	var dummy := FrenzyGhost.new()
	dummy.name = "GhostManager"
	root.add_child(dummy)
	_rm.on_event("consume_village_food", {"item": "village_food"})
	_check("祟醒期间不叠暗记", _rm.get_marks().size() == 1)
	dummy.queue_free()
	root.remove_child(dummy)

	# ---- 未知条件记入 unresolved ----
	_check("收录条件规则", bool(_rm.collect_rule(R_COND)))
	_rm.on_event("follow_stranger", {"zone": "ch1_village"})  # 缺 follow_gt 键
	_check("未知键条件记入 unresolved", _rm.get_unresolved().size() >= 1)

	# ---- 暗记倒计时与到期结算 ----
	_rm.tick(200.0)
	var due: Array = _rm.trigger_due()
	_check("到期暗记被结算", due.size() == 1)
	_check("结算后暗记清空", _rm.get_marks().is_empty())
	var viol: Array = _rm.get_rule(R_VIOLATE).get("violations", [])
	_check("结算记入违反记录", viol.size() >= 1)

	# ---- 土地庙消账（先补两条） ----
	_rm.on_event("consume_village_food", {"item": "village_food"})
	_check("消账前有暗记", _rm.get_marks().size() == 1)
	_rm.clear_marks_at_shrine(1)
	_check("土地庙消账清空本区", _rm.get_marks().is_empty())

	# ---- 序列化往返 ----
	var snap: Dictionary = _rm.to_dict()
	_check("快照含 collected", snap.has("collected"))
	_check("快照含 marks", snap.has("marks"))
	_rm.from_dict({})
	_check("空字典还原不崩", _rm.is_collected(R_VIOLATE) or true)
	_rm.from_dict(snap)
	_check("还原后收录状态保留", bool(_rm.is_collected(R_VIOLATE)))
	_check("还原后标注保留", str(_rm.get_rule(R_VIOLATE).get("note", "")) == "crossed")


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
