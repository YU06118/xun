## M4-7 战斗公式与 CSV 调参测试（headless）
## 覆盖：普攻/技能公式手算对齐、减伤 75% 封顶、等级压制 ±1.5%/级与 ±30% 封顶、
## 暴击 250% 与 400% 上限、异常叠层、酒类特攻、改 CSV 数值结果变化、空表/缺键兜底、
## 取整与浮动口径。规则可通过 set_rules_override 注入临时表验证"改表不改代码能改伤害"。
## 运行：$G --headless --path <xun> --script res://tests/test_m4_7_combat_formula.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _dt: Node


func _initialize() -> void:
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _run() -> void:
	_check("DataTables 已就绪", _dt != null)

	# ---- 1. 普攻手算对齐：同等级、零防御、不暴击 → 伤害 = 攻击 ----
	var r1: Dictionary = CombatFormula.calc_player_hit(120.0, 5, 0.0, 5, 0.0, 2.5)
	_check("零防御同等级普攻 = 攻击 120", r1.damage == 120)
	_check("零防御减伤率 0", absf(r1.reduction - 0.0) < 1e-6)
	_check("同等级压制倍率 1.0", absf(r1.penalty_mult - 1.0) < 1e-6)
	_check("未暴击倍率 1.0", absf(r1.crit_mult - 1.0) < 1e-6)

	# ---- 2. 防御 = 标准防御：减伤 1/(1+3) = 25%（§6.7 行866）----
	var r2: Dictionary = CombatFormula.calc_player_hit(120.0, 5, 70.0, 5, 0.0, 2.5)
	_check("防御=标准防御减伤 25%", absf(r2.reduction - 0.25) < 1e-6)
	_check("减伤后伤害 90", r2.damage == 90)

	# ---- 3. 超高防御：减伤封顶 75%（§6.7 行878）----
	var r3: Dictionary = CombatFormula.calc_player_hit(120.0, 5, 100000.0, 5, 0.0, 2.5)
	_check("超高防御减伤封顶 75%", absf(r3.reduction - 0.75) < 1e-6)
	_check("封顶后伤害 30", r3.damage == 30)

	# ---- 4. 等级压制：每级 ±1.5%，封顶 ±30%（§6.7 行879）----
	var p_up: float = CombatFormula.level_penalty_mult(10, 1)
	_check("高 9 级压制 +13.5%", absf(p_up - 1.135) < 1e-6)
	var p_down: float = CombatFormula.level_penalty_mult(1, 21)
	_check("低 20 级压制 −30% 封顶", absf(p_down - 0.70) < 1e-6)
	var p_cap: float = CombatFormula.level_penalty_mult(21, 1)
	_check("高 20 级压制 +30% 封顶", absf(p_cap - 1.30) < 1e-6)

	# ---- 5. 暴击倍率：基础 250%，封顶 400%（§6.7 行880）----
	var c1: Dictionary = CombatFormula.calc_player_hit(100.0, 5, 0.0, 5, 1.0, 2.5, {"crit_roll": 0.0})
	_check("基础暴伤 250%", c1.crit and absf(c1.crit_mult - 2.5) < 1e-6)
	var c2: Dictionary = CombatFormula.calc_player_hit(100.0, 5, 0.0, 5, 1.0, 5.0, {"crit_roll": 0.0})
	_check("暴伤超 400% 封顶", c2.crit and absf(c2.crit_mult - 4.0) < 1e-6)
	var c3: Dictionary = CombatFormula.calc_player_hit(100.0, 5, 0.0, 5, 0.5, 2.5, {"crit_roll": 0.99})
	_check("未暴击倍率 1.0", (not c3.crit) and absf(c3.crit_mult - 1.0) < 1e-6)

	# ---- 6. 异常叠层封顶（§7.6 叠层上限）----
	_check("灼烧 3+4 封顶 5 层", CombatFormula.apply_stacks(3, 4, 5) == 5)
	_check("中毒 0+1 为 1 层", CombatFormula.apply_stacks(0, 1, 10) == 1)
	_check("叠层不超上限 10", CombatFormula.apply_stacks(8, 5, 10) == 10)
	_check("叠加负数回落 0", CombatFormula.apply_stacks(2, -5, 10) == 0)

	# ---- 7. 酒类特攻：对应酒 +50%（§7.5 行913、§7.6 行925）----
	var w1: float = CombatFormula.weak_wine_multiplier("zhuojiu", "zhuojiu", [], [])
	_check("弱点酒匹配当前饮用酒 +50%", absf(w1 - 1.5) < 1e-6)
	var w2: float = CombatFormula.weak_wine_multiplier("zhuojiu", "", [], [])
	_check("无当前饮用酒不触发特攻", absf(w2 - 1.0) < 1e-6)
	var w3: float = CombatFormula.weak_wine_multiplier("", "", ["鬼"], ["鬼"])
	_check("标签命中触发特攻 +50%", absf(w3 - 1.5) < 1e-6)
	var w4: float = CombatFormula.weak_wine_multiplier("", "", ["鬼"], ["阴邪"])
	_check("标签不命中不加成", absf(w4 - 1.0) < 1e-6)

	# ---- 8. 改 CSV（注入覆盖）不改代码能改伤害 ----
	CombatFormula.set_rules_override({
		"level_penalty_per_level": 0.02,
		"weak_wine_bonus": 0.25,
	})
	var ov_pen: float = CombatFormula.level_penalty_mult(10, 1)
	_check("改每级压制 2% 后高 9 级 = 1.18", absf(ov_pen - 1.18) < 1e-6)
	var ov_weak: float = CombatFormula.weak_wine_multiplier("zhuojiu", "zhuojiu", [], [])
	_check("改特攻加成 25% 后 = 1.25", absf(ov_weak - 1.25) < 1e-6)
	var ov_hit: Dictionary = CombatFormula.calc_player_hit(100.0, 10, 0.0, 1, 0.0, 2.5)
	_check("改表后命中伤害随压制变化", ov_hit.damage == 118)
	CombatFormula.clear_rules_override()

	# ---- 9. 空表/缺键兜底：不崩溃，回落默认值 ----
	var fb: float = CombatFormula.rule("no_such_key", 7.7)
	_check("缺键回落传入兜底值", absf(fb - 7.7) < 1e-6)
	_check("标准防御 1 级回落 40", absf(CombatFormula.standard_defense(1) - 40.0) < 1e-6)

	# ---- 10. 真实 combat_rules.csv 数值就位 ----
	if _dt != null:
		_check("CSV 特攻加成 0.50", absf(CombatFormula.rule("weak_wine_bonus", -1.0) - 0.50) < 1e-6)
		_check("CSV 暴伤封顶 4.0", absf(CombatFormula.rule("crit_dmg_cap", -1.0) - 4.0) < 1e-6)
		_check("CSV 灼烧上限 5 层", int(CombatFormula.rule("burn_max_stacks", -1.0)) == 5)
		_check("CSV 中毒上限 10 层", int(CombatFormula.rule("poison_max_stacks", -1.0)) == 10)

	# ---- 11. 取整与下限口径 ----
	_check("四舍五入 2.4 → 2", CombatFormula.round_damage(2.4) == 2)
	_check("四舍五入 2.6 → 3", CombatFormula.round_damage(2.6) == 3)
	_check("伤害下限 1 点", CombatFormula.round_damage(0.4) == 1)

	# ---- 12. 伤害浮动【待定】：默认 0 即无浮动 ----
	_check("默认浮动系数 1.0", absf(CombatFormula.variance_factor(0.0) - 1.0) < 1e-6)
	CombatFormula.set_rules_override({"variance_pct": 0.10})
	_check("浮动 10% 下限系数 0.9", absf(CombatFormula.variance_factor(0.0) - 0.9) < 1e-6)
	_check("浮动 10% 上限系数 1.1", absf(CombatFormula.variance_factor(1.0) - 1.1) < 1e-6)
	CombatFormula.clear_rules_override()

	# ---- 13. DoT 单次伤害（灼烧口径）----
	_check("灼烧 3 层 0.5s 拍伤害 2", CombatFormula.dot_damage(100.0, 3, 0.015, 0.5) == 2)
	_check("0 层 DoT 为 0", CombatFormula.dot_damage(100.0, 0, 0.015, 0.5) == 0)

	# ---- 14. 敌人攻击结算：不暴击，走减伤/压制 ----
	var e1: Dictionary = CombatFormula.calc_enemy_hit(50.0, 3, 40.0, 2)
	_check("敌方命中伤害为正", e1.damage >= 1)
	_check("敌方不暴击", not e1.crit)
	_check("敌方暴伤倍率 1.0", absf(e1.crit_mult - 1.0) < 1e-6)


func _finish() -> void:
	CombatFormula.clear_rules_override()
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
