## v1.3 核心状态基线测试（headless，不依赖场景/玩家节点）
## 断言：数据表加载、GameState 扁平字段与醉意档位、受伤/回复、经验、存档往返与容错、
## 规则收录、酒效结算。
## 运行：$G --headless --path <xun> --script res://tests/test_state_core.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _sm: Node
var _rm: Node
var _fx: Node
var _dt: Node


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_sm = root.get_node_or_null("SaveManager")
	_rm = root.get_node_or_null("RuleManager")
	_fx = root.get_node_or_null("WineEffects")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _run() -> void:
	_check("数据表自动加载", _dt != null)
	_check("GameState 已就绪", _gs != null)
	_check("SaveManager 已就绪", _sm != null)
	_check("RuleManager 已就绪", _rm != null)
	_check("WineEffects 已就绪", _fx != null)

	# ---- GameState 扁平字段 ----
	if _gs != null:
		_check("初始生命为正", float(_gs.max_hp) > 0.0 and float(_gs.hp) > 0.0)
		_check("初始醉意为 0", float(_gs.intox) == 0.0)
		_check("初始醉意档位为 0", int(_gs.intox_tier()) == 0)
		var before: float = float(_gs.hp)
		_gs.take_damage(50.0)
		_check("受伤扣血", float(_gs.hp) < before)
		_gs.heal(999999)
		_check("回血回满", float(_gs.hp) >= float(_gs.max_hp))
		var intox_before: float = float(_gs.intox)
		_gs.add_intox(30.0)
		_check("加醉意生效", float(_gs.intox) > intox_before)
		_check("醉意档位 0..4 区间", int(_gs.intox_tier()) >= 0 and int(_gs.intox_tier()) <= 4)
		var exp_res: Dictionary = _gs.add_exp(100)
		_check("加经验返回字典", exp_res.has("level") or exp_res.has("exp"))

		# 存档往返与容错
		_gs.hp = 1234.0
		_gs.mp = 88.0
		var ok: bool = bool(_sm.save(1, _gs.to_dict())) if _sm != null else false
		_check("存档写入成功", ok)
		var loaded: Dictionary = _sm.load(1) if _sm != null else {}
		_check("存档读取往返一致", not loaded.is_empty() and float(loaded.get("hp", 0.0)) == 1234.0 and float(loaded.get("mp", 0.0)) == 88.0)
		_gs.from_dict({})
		_check("空字典读档不崩", float(_gs.hp) >= 0.0)
		_gs.from_dict({"hp": "bad_value", "revive": 99})
		_check("类型错/越界字段容错", float(_gs.hp) >= 0.0 and int(_gs.revive) <= 3)
		if _sm != null:
			_sm.clear_slot(1)
			_check("清空槽位后无档", not bool(_sm.has_save(1)))

	# ---- 规则收录 ----
	if _rm != null and _dt != null and _dt.has_table("rules"):
		var rows: Array = _dt.get_table("rules")
		if not rows.is_empty():
			var rid: String = str(rows[0].get("rule_id", ""))
			var collected: bool = bool(_rm.collect_rule(rid))
			_check("规则收录返回成功", collected)
			_check("收录后可查到", bool(_rm.is_collected(rid)))
			var row: Dictionary = _rm.get_rule(rid)
			_check("规则行含正文", str(row.get("text", "")) != "")

	# ---- 酒效结算 ----
	if _fx != null and _dt != null and _dt.has_table("wines"):
		var wrows: Array = _dt.get_table("wines")
		if not wrows.is_empty():
			var wid: String = str(wrows[0].get("id", ""))
			var res: Dictionary = _fx.apply_wine(wid, {})
			_check("酒效结算返回结果", res.has("ok"))
			_check("酒效为已知酒", bool(res.get("ok", false)) or str(res.get("reason", "")) != "")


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
