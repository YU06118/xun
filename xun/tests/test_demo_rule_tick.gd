## 《醺》Demo 流程：RuleManager 倒计时接入主循环 + 报应剩余秒数回归（headless）
## 覆盖：叠记后 get_retribution_remaining 返回剩余；tick 递减；trigger_due 清空归 0；
## Main._process 在 WORLD 态驱动 RuleManager.tick/trigger_due。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_rule_tick.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null

const RULE_ID := "R1-03"  # consume_village_food / enforceable true / delay 180s


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rm := root.get_node_or_null("RuleManager")
	_check("RuleManager 已就绪", rm != null)
	if rm == null:
		_finish()
		return

	# ---- 层 A：RuleManager 自身倒计时 / 结算行为 ----
	rm.reset()
	rm.report_violation(RULE_ID)
	var marks0: Array = rm.get_marks()
	_check("已叠一条暗记", marks0.size() == 1)
	var due0: float = float(marks0[0].get("due", 0.0))
	var rem0: float = rm.get_retribution_remaining()
	_check("叠记后剩余 >0", rem0 > 0.0)
	_check("剩余等于初始到期", absf(rem0 - due0) < 0.001)

	rm.tick(1.0)
	var rem1: float = rm.get_retribution_remaining()
	_check("tick 后剩余递减", rem1 < rem0)

	rm.tick(200.0)  # 压到到期
	rm.trigger_due()
	_check("到期结算后暗记清空", rm.get_marks().is_empty())
	_check("清空后剩余归 0", rm.get_retribution_remaining() == 0.0)

	# ---- 层 B：Main 主循环接线（WORLD 态调用 RuleManager.tick/trigger_due）----
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check("main.tscn 可加载", packed != null)
	if packed == null:
		_finish()
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(0.6).timeout
	_main.call("_on_start_requested")
	await create_timer(0.6).timeout

	rm.reset()
	rm.report_violation(RULE_ID)
	var rem_b0: float = rm.get_retribution_remaining()
	_check("Main 内叠记剩余 >0", rem_b0 > 0.0)
	# 推进一个大于 180s 的帧：Main._process 内部先 tick 再 trigger_due，应把暗记结算清空。
	_main.call("_process", 200.0)
	_check("主循环结算后暗记清空", rm.get_marks().is_empty())
	_check("主循环结算后剩余归 0", rm.get_retribution_remaining() == 0.0)

	_main.queue_free()
	await process_frame
	_finish()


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
