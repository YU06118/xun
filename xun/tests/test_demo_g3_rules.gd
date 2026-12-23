## Demo G-3 规则回归（headless）
## 覆盖：四条基础规则原文/载体/交叉验证字段；H1「别应池底的声音」下池允许、仅明确回应叠失魂暗记；
## 180 秒倒计时与剩余秒数/状态接口；土地庙消账；失魂参数按文档；事件 API 与序列化往返。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_g3_rules.gd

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


func _run() -> void:
	_check("RuleManager 已就绪", _rm != null)
	_check("DataTables 已就绪", _dt != null)
	if _rm == null or _dt == null:
		return

	# ---- 四条基础规则原文 / 载体 / 交叉验证字段 ----
	var expected: Dictionary = {
		"R1-01": "白天别信活人，晚上别信假人。",
		"R1-02": "天黑别出门，听到有人叫你名字也别应。",
		"R1-03": "别喝别吃村里的东西。",
		"R1-04": "一进村看到第二个月亮，就往上跑。",
	}
	for rid in expected:
		var row: Dictionary = _rm.get_rule(rid)
		_check("%s 规则原文落地" % rid, str(row.get("text", "")) == expected[rid])
		_check("%s 载体（source）非空" % rid, str(row.get("source", "")).strip_edges() != "")
		_check("%s 交叉验证（cross_check）非空" % rid, str(row.get("cross_check", "")).strip_edges() != "")

	# ---- H1 隐藏条文 ----
	var h1: Dictionary = _rm.get_rule("G.1-H")
	_check("H1 规则行存在", not h1.is_empty())
	_check("H1 原文为「别应池底的声音」", str(h1.get("text", "")) == "别应池底的声音。")
	_check("H1 为可执行条文（应声才判罚）", str(h1.get("enforceable", "")) == "true")
	_check("H1 报应条目为 P1_hunpo", str(h1.get("penalty_id", "")) == "P1_hunpo")
	_check("H1 延迟为 180 秒", float(h1.get("delay_sec", 0.0)) == 180.0)
	_check("H1 试探场景已写明", str(h1.get("probe_scene", "")).contains("试探") or str(h1.get("probe_scene", "")).contains("回应"))
	_check("H1 破法已写明", str(h1.get("break_hint", "")).strip_edges() != "")
	var h1_cond: Dictionary = JSON.parse_string(str(h1.get("trigger_cond", "{}")))
	_check("H1 判定条件为明确回应（answered）", h1_cond.get("answered", null) == true)

	# ---- H1：下池允许，仅明确回应叠暗记 ----
	_check("收录 H1", bool(_rm.collect_rule("G.1-H")))
	var h1_event := str(h1.get("trigger_event", "pool_voice_reply"))
	_rm.on_event(h1_event, {"answered": false})
	_check("未回应不叠暗记", _rm.get_marks().is_empty())
	_rm.on_event(h1_event, {"answered": true})
	var marks: Array = _rm.get_marks()
	_check("明确回应叠一条失魂暗记", marks.size() == 1)
	_check("H1 暗记归属正确", marks.size() == 1 and str(marks[0].get("rule_id", "")) == "G.1-H")

	# ---- 剩余秒数 / 状态接口 ----
	_check("提供 get_remaining_sec 接口", _rm.has_method("get_remaining_sec"))
	_check("提供 get_penalty_state 接口", _rm.has_method("get_penalty_state"))
	if _rm.has_method("get_remaining_sec"):
		_check("初始剩余秒数约 180", abs(float(_rm.call("get_remaining_sec")) - 180.0) < 0.01)
		_rm.tick(60.0)
		_check("倒计时递减后剩余约 120", abs(float(_rm.call("get_remaining_sec")) - 120.0) < 0.01)
	if _rm.has_method("get_penalty_state"):
		var state: Dictionary = _rm.call("get_penalty_state")
		_check("状态含暗记标记", bool(state.get("has_mark", false)))
		_check("状态带回剩余秒数", float(state.get("remaining_sec", 0.0)) > 0.0)
		_check("状态带回规则 id", not (state.get("rule_ids", []) as Array).is_empty())

	# ---- 到期爆发为失魂态 ----
	_rm.tick(120.0)
	var due: Array = _rm.trigger_due()
	_check("到期暗记被结算", due.size() == 1)
	_check("提供 is_soul_loss_active 接口", _rm.has_method("is_soul_loss_active"))
	_check("提供 get_active_soul_losses 接口", _rm.has_method("get_active_soul_losses"))
	_check("提供 get_soul_loss_params 接口", _rm.has_method("get_soul_loss_params"))
	if _rm.has_method("is_soul_loss_active"):
		_check("爆发后进入失魂态", bool(_rm.call("is_soul_loss_active")))
	if _rm.has_method("get_active_soul_losses"):
		_check("失魂态条目一条", (_rm.call("get_active_soul_losses") as Array).size() == 1)
	if _rm.has_method("get_soul_loss_params"):
		var params: Dictionary = _rm.call("get_soul_loss_params")
		_check("失魂醉意 +15", int(params.get("intox_gain", 0)) == 15)
		_check("失魂受伤倍率 +20%", abs(float(params.get("damage_mult", 1.0)) - 1.20) < 0.001)
		_check("失魂画面变灰标记", bool(params.get("grayscale", false)))

	# ---- 土地庙消账：清暗记与失魂态 ----
	_rm.clear_marks_at_shrine(1)
	_check("消账后无暗记", _rm.get_marks().is_empty())
	if _rm.has_method("is_soul_loss_active"):
		_check("消账后失魂态解除", not bool(_rm.call("is_soul_loss_active")))
	if _rm.has_method("get_penalty_state"):
		var cleared: Dictionary = _rm.call("get_penalty_state")
		_check("消账后状态为空", not bool(cleared.get("has_mark", false)) and not bool(cleared.get("has_active_soul_loss", false)))

	# ---- 序列化往返：失魂态保留 ----
	_check("收录 R1-03", bool(_rm.collect_rule("R1-03")))
	_rm.on_event("consume_village_food", {"item": "village_food"})
	_rm.tick(300.0)
	_rm.trigger_due()
	var snap: Dictionary = _rm.to_dict()
	_rm.reset()
	if _rm.has_method("is_soul_loss_active"):
		_check("清空后失魂态解除", not bool(_rm.call("is_soul_loss_active")))
	_rm.from_dict(snap)
	if _rm.has_method("is_soul_loss_active"):
		_check("读档还原失魂态", bool(_rm.call("is_soul_loss_active")))

	# ---- rules.md 文本稿与 CSV 口径一致（H1） ----
	var md_text := _read_text_file("res://data/story/texts/rules.md")
	_check("rules.md 可读", md_text != "")
	if md_text != "":
		_check("rules.md 不含旧 H1「别下池底」", not md_text.contains("别下池底"))
		var lines := md_text.split("\n")
		var h1_idx := -1
		for i in lines.size():
			if str(lines[i]).begins_with("- **G.1-H**"):
				h1_idx = i
				break
		_check("rules.md 含 G.1-H 条目", h1_idx >= 0)
		if h1_idx >= 0:
			var block := lines.slice(h1_idx, mini(h1_idx + 3, lines.size()))
			var block_text := "\n".join(block)
			_check("rules.md H1 原文为「别应池底的声音」", block_text.contains("别应池底的声音。"))
			_check("rules.md H1 破法写明下池不违规", block_text.contains("下池") and block_text.contains("不违规"))
			_check("rules.md H1 破法写明 180 秒内土地庙消账", block_text.contains("180") and block_text.contains("土地庙消账"))
			_check("rules.md H1 试探写明不回应不判罚", block_text.contains("不回应不判罚"))
			_check("rules.md H1 试探写明明确回应才触发", block_text.contains("明确回应") or block_text.contains("确认交互应答"))


func _read_text_file(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var txt := f.get_as_text()
	f.close()
	return txt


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
