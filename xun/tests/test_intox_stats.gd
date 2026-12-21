## v1.3 醉意档位与属性面板基线测试（headless）
## 覆盖：五档阈值、档位攻击/暴击/移速/隐藏可见、酒量系数、属性 15 项与面板汇总、
## 属性点发放规则、经验入池、暴击率上限。
## 运行：$G --headless --path <xun> --script res://tests/test_intox_stats.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _dt: Node


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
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
	_check("DataTables 已就绪", _dt != null)
	if _gs == null:
		return

	# ---- 五档阈值 ----
	_set_intox(0.0)
	_check("醉意 0 档 0", int(_gs.intox_tier()) == 0)
	_set_intox(19.0)
	_check("醉意 19 仍档 0", int(_gs.intox_tier()) == 0)
	_set_intox(20.0)
	_check("醉意 20 档 1", int(_gs.intox_tier()) == 1)
	_set_intox(39.0)
	_check("醉意 39 档 1", int(_gs.intox_tier()) == 1)
	_set_intox(40.0)
	_check("醉意 40 档 2", int(_gs.intox_tier()) == 2)
	_set_intox(59.0)
	_check("醉意 59 档 2", int(_gs.intox_tier()) == 2)
	_set_intox(60.0)
	_check("醉意 60 档 3", int(_gs.intox_tier()) == 3)
	_set_intox(84.0)
	_check("醉意 84 档 3", int(_gs.intox_tier()) == 3)
	_set_intox(85.0)
	_check("醉意 85 档 4", int(_gs.intox_tier()) == 4)

	# ---- 档位攻击加成 ----
	_set_intox(0.0)
	_check("清醒攻击倍率 1.0", absf(_gs.intox_atk_mult() - 1.0) < 0.001)
	_set_intox(20.0)
	_check("微醺攻击 ×1.08", absf(_gs.intox_atk_mult() - 1.08) < 0.001)
	_set_intox(40.0)
	_check("半醉攻击 ×1.18", absf(_gs.intox_atk_mult() - 1.18) < 0.001)
	_set_intox(60.0)
	_check("大醉攻击 ×1.30", absf(_gs.intox_atk_mult() - 1.30) < 0.001)
	_set_intox(85.0)
	_check("醉生攻击 ×1.50", absf(_gs.intox_atk_mult() - 1.50) < 0.001)

	# ---- 档位暴击追加 ----
	_set_intox(40.0)
	_check("半醉暴击追加 0.10", absf(_gs.intox_crit_add() - 0.10) < 0.001)
	_set_intox(85.0)
	_check("醉生暴击追加 0.20", absf(_gs.intox_crit_add() - 0.20) < 0.001)

	# ---- 档位移速 ----
	_set_intox(20.0)
	_check("微醺移速 ×1.05", absf(_gs.intox_speed_mult() - 1.05) < 0.001)
	_set_intox(40.0)
	_check("半醉移速不加成", absf(_gs.intox_speed_mult() - 1.0) < 0.001)

	# ---- 隐藏物可见性 ----
	_set_intox(60.0)
	_check("大醉可见 level1", bool(_gs.can_see_hidden(1)))
	_check("大醉不可见 level2", not bool(_gs.can_see_hidden(2)))
	_set_intox(85.0)
	_check("醉生可见全部", bool(_gs.can_see_hidden(2)))
	_set_intox(0.0)
	_check("清醒不可见隐藏", not bool(_gs.can_see_hidden(1)))

	# ---- 酒量系数 ----
	_gs.attrs["酒量"] = 0
	_check("酒量 0 醉意增长系数 1.0", absf(_gs.intox_gain_multiplier() - 1.0) < 0.001)
	_gs.attrs["酒量"] = 20
	_check("酒量 20 增长系数 0.90", absf(_gs.intox_gain_multiplier() - 0.90) < 0.001)
	_check("酒量 20 回复系数 1.10", absf(_gs.wine_heal_multiplier() - 1.10) < 0.001)
	_gs.attrs["酒量"] = 0

	# ---- 属性 15 项 ----
	var defs: Dictionary = _gs.stats_system.attr_defs()
	_check("属性定义共 15 项", defs.size() == 15)
	var panel: Dictionary = _gs.stats_system.panel_summary(_gs)
	_check("面板基础项非空", (panel["base"] as Array).size() > 0)
	_check("面板进阶项非空", (panel["adv"] as Array).size() > 0)
	_check("面板特色项非空", (panel["special"] as Array).size() > 0)

	# ---- 属性点发放规则 ----
	_check("1 级可用点 10", _gs.stats_system.expected_granted(1) == 10)
	_check("2 级可用点 15", _gs.stats_system.expected_granted(2) == 15)

	# ---- 经验入池 ----
	var lv_before: int = int(_gs.level)
	var exp_before: int = int(_gs.exp)
	var res: Dictionary = _gs.add_exp(50)
	_check("加经验返回回执", res.has("level"))
	_check("经验入池后等级或经验上升", int(_gs.level) > lv_before or int(_gs.exp) > exp_before)

	# ---- 暴击率上限 ----
	_gs.crit_rate = 0.55
	_set_intox(85.0)
	_check("暴击率上限 0.60", absf(_gs.current_crit_rate() - 0.60) < 0.001)
	_gs.crit_rate = 0.05
	_set_intox(0.0)


func _set_intox(v: float) -> void:
	_gs.intox = v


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
