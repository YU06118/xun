## M4-2 属性体系与加点 / 洗点测试（headless）
## 覆盖：初始 10 点、每级 5 点与升级联动（跨多级连升、读档不重复发）、加点上限/点数不足拒绝、
## 洗尘丹全额返还与无道具/无点拒绝、十五项属性换算、暴击/闪避/防御减伤上限、
## 与 M3a 酒量系数 / M3c 气运容错 / M4-1 基准三围兼容、旧档坏档容错、存档往返、后续模块复用口径。
## 运行：$G --headless --path . --script res://tests/test_m4_2_stats.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	if root.get_node_or_null("DataTables") == null:
		var dt: Node = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(dt)


func _process(_delta: float) -> bool:
	_run()
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return false


# ---- 工具 ----

## 全新 GameState（挂到 root 触发 _ready，构建 realm_system/stats_system 并读 CSV 刷新基准三围）
func _fresh_gs() -> Node:
	var gs: Node = load("res://scripts/autoload/game_state.gd").new()
	root.add_child(gs)
	return gs


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


# ---- 用例 ----

func _run() -> void:
	_test_initial_points()
	_test_level_up_grant()
	_test_multi_level_grant()
	_test_save_roundtrip_no_double_grant()
	_test_allocate()
	_test_not_enough_reject()
	_test_cap_reject()
	_test_wash_refund()
	_test_wash_no_item_reject()
	_test_wash_no_points_reject()
	_test_derived_recalc()
	_test_caps_and_reduction()
	_test_m3_compat()
	_test_bad_save_tolerance()
	_test_attr_save_roundtrip()
	_test_total_points_at_60()
	_test_reuse_accessors()
	_test_reject_unknown_and_invalid()
	_test_levelup_keeps_allocation()
	_test_breakthrough_keeps_allocation()


## 1. 初始自由点 10，十五项属性键在位且为 0（§6.3 行779）
func _test_initial_points() -> void:
	var gs := _fresh_gs()
	_check("初始可用属性点为 10", int(gs.attr_points) == 10)
	var names: Array[String] = gs.stats_system.allocatable_names()
	_check("可加点为七项基础", names.size() == 7)
	var defs: Dictionary = gs.stats_system.attr_defs()
	_check("属性定义共 15 项", defs.size() == 15)
	for cn in defs:
		_check("属性 %s 初始为 0" % cn, int(gs.attrs.get(cn, -1)) == 0)
	# 七项基础名单与表41一致
	for cn in ["生命", "灵力", "攻击", "防御", "速度", "暴击", "闪避"]:
		_check("基础属性 %s 可加点" % cn, gs.stats_system.is_allocatable(cn))
	for cn in ["破甲", "韧性", "吸血", "霸体", "酒量", "悟性", "气运", "魅力"]:
		_check("进阶/特色 %s 不可加点" % cn, not gs.stats_system.is_allocatable(cn))


## 2. 升 1 级发 5 点（与 M4-1 升级信号联动）
func _test_level_up_grant() -> void:
	var gs := _fresh_gs()
	# 模拟 M4-1 升级回执：等级已由 realm_system 写到 2，按 1→2 差额补发
	gs.level = 2
	gs.stats_system.on_level_up(gs, 1, 2)
	_check("升 1 级后属性点 15（10+5）", int(gs.attr_points) == 15)
	_check("回执后同步等级记到 2", int(gs.level) == 2)


## 3. 跨多级连升：每级 5 点差额一次性补齐
func _test_multi_level_grant() -> void:
	var gs := _fresh_gs()
	gs.add_exp(999999)
	var lv := int(gs.level)
	_check("喂大量经验后等级 ≥ 2", lv >= 2)
	var expect: int = gs.stats_system.expected_granted(lv)
	_check("连升后属性点=应发口径", int(gs.attr_points) == expect)
	_check("60 级前点数不超 305", int(gs.attr_points) <= 305)


## 4. 存档往返不重复发点：还原后点数与存档时一致
func _test_save_roundtrip_no_double_grant() -> void:
	var gs := _fresh_gs()
	gs.add_exp(999999)
	var lv := int(gs.level)
	var expect: int = gs.stats_system.expected_granted(lv)
	var d: Dictionary = gs.to_dict()
	var gs2 := _fresh_gs()
	gs2.from_dict(d)
	_check("读档后等级一致", int(gs2.level) == lv)
	_check("读档后属性点不重复发放", int(gs2.attr_points) == expect)
	_check("读档后已加点一致", int(gs2.attrs.get("攻击", 0)) == 0)


## 5. 加点：扣可用点、写 attrs、最终攻击按每点效果叠加
func _test_allocate() -> void:
	var gs := _fresh_gs()
	var base: Dictionary = gs.base_attrs()
	var res: Dictionary = gs.stats_system.allocate(gs, "攻击", 3)
	_check("加攻击 3 点成功", bool(res.get("ok", false)))
	_check("加点后可用点 7", int(gs.attr_points) == 7)
	_check("攻击 attrs 记 3", int(gs.attrs.get("攻击", 0)) == 3)
	var expect_atk: float = float(base["atk"]) + 3.0 * gs.stats_system.attr_per_point("攻击")
	_check("最终攻击=基准+加点", absf(float(gs.attack) - expect_atk) < 0.01)
	# 生命加点抬高生命上限；上限提升时当前生命跟随补满，不出现 3000/3100 半血观感
	var hp_before: float = float(gs.max_hp)
	var res_hp: Dictionary = gs.stats_system.allocate(gs, "生命", 2)
	_check("加生命 2 点成功", bool(res_hp.get("ok", false)))
	_check("生命上限随加点抬高", float(gs.max_hp) > hp_before)
	_check("加点后当前生命补到新上限", absf(float(gs.hp) - float(gs.max_hp)) < 0.01)


## 6. 点数不足拒绝：状态不变
func _test_not_enough_reject() -> void:
	var gs := _fresh_gs()
	for i in 10:
		var res: Dictionary = gs.stats_system.allocate(gs, "生命", 1)
		_check("逐点加生命第 %d 次成功" % (i + 1), bool(res.get("ok", false)))
	_check("点数耗尽后可用点 0", int(gs.attr_points) == 0)
	var before: Dictionary = gs.attrs.duplicate()
	var res2: Dictionary = gs.stats_system.allocate(gs, "攻击", 1)
	_check("点数不足拒绝加点", not bool(res2.get("ok", false)))
	_check("拒绝后 attrs 不变", gs.attrs == before)
	_check("拒绝后点数不变", int(gs.attr_points) == 0)


## 7. 触顶拒绝：超上限加点被拒，状态不变
func _test_cap_reject() -> void:
	var gs := _fresh_gs()
	gs.attr_points = 1000
	var res: Dictionary = gs.stats_system.allocate(gs, "暴击", 61)
	_check("暴击超上限拒绝", not bool(res.get("ok", false)))
	_check("拒绝后暴击点数 0", int(gs.attrs.get("暴击", 0)) == 0)
	var ok: Dictionary = gs.stats_system.allocate(gs, "暴击", 60)
	_check("暴击加满 60 点成功", bool(ok.get("ok", false)))
	_check("暴击概率封顶 60%", absf(float(gs.crit_rate) - 0.60) < 1e-6)
	# 闪避上限 30 点
	var dodge_ok: Dictionary = gs.stats_system.allocate(gs, "闪避", 30)
	_check("闪避加满 30 点成功", bool(dodge_ok.get("ok", false)))
	_check("闪避率封顶 30%", absf(float(gs.dodge_rate) - 0.30) < 1e-6)
	var dodge_over: Dictionary = gs.stats_system.allocate(gs, "闪避", 1)
	_check("闪避触顶再加点拒绝", not bool(dodge_over.get("ok", false)))


## 8. 洗尘丹洗点：已加点数全额返还，七项基础清零，扣 1 个道具
func _test_wash_refund() -> void:
	var gs := _fresh_gs()
	gs.add_consumable("xichen_dan", 2)
	gs.stats_system.allocate(gs, "攻击", 3)
	gs.stats_system.allocate(gs, "防御", 2)
	_check("洗前已加点 5", gs.stats_system.allocated_total(gs) == 5)
	var res: Dictionary = gs.stats_system.wash(gs)
	_check("洗点成功", bool(res.get("ok", false)))
	_check("全额返还 5 点", int(res.get("refund", 0)) == 5)
	_check("洗后可用点回到 10", int(gs.attr_points) == 10)
	_check("洗后攻击点数清零", int(gs.attrs.get("攻击", 0)) == 0)
	_check("洗后防御点数清零", int(gs.attrs.get("防御", 0)) == 0)
	_check("洗后消耗品剩 1", gs.consumable_count("xichen_dan") == 1)
	# 洗后可重新分配
	var re: Dictionary = gs.stats_system.allocate(gs, "灵力", 4)
	_check("洗后可重分灵力 4 点", bool(re.get("ok", false)) and int(gs.attrs.get("灵力", 0)) == 4)


## 9. 无洗尘丹拒绝：不扣道具、不退点、状态不变
func _test_wash_no_item_reject() -> void:
	var gs := _fresh_gs()
	gs.stats_system.allocate(gs, "攻击", 3)
	var before_points := int(gs.attr_points)
	var before_atk := int(gs.attrs.get("攻击", 0))
	var res: Dictionary = gs.stats_system.wash(gs)
	_check("无洗尘丹洗点拒绝", not bool(res.get("ok", false)))
	_check("拒绝后点数不变", int(gs.attr_points) == before_points)
	_check("拒绝后攻击点数不变", int(gs.attrs.get("攻击", 0)) == before_atk)


## 10. 无可洗点数拒绝：不消耗道具
func _test_wash_no_points_reject() -> void:
	var gs := _fresh_gs()
	gs.add_consumable("xichen_dan", 1)
	var res: Dictionary = gs.stats_system.wash(gs)
	_check("未加点洗点拒绝", not bool(res.get("ok", false)))
	_check("无点拒绝不扣道具", gs.consumable_count("xichen_dan") == 1)


## 11. 十五项换算：最终三围与速率字段齐全且在合理区间
func _test_derived_recalc() -> void:
	var gs := _fresh_gs()
	var derived: Dictionary = gs.stats_system.recalc(gs)
	_check("max_hp 为正", float(derived["max_hp"]) > 0.0)
	_check("max_mp 为正", float(derived["max_mp"]) > 0.0)
	_check("attack 为正", float(derived["attack"]) > 0.0)
	_check("defense 为正", float(derived["defense"]) > 0.0)
	_check("speed 为正", float(derived["speed"]) > 0.0)
	_check("暴击率在 [0,60%]", float(derived["crit_rate"]) >= 0.0 and float(derived["crit_rate"]) <= 0.60)
	_check("闪避率在 [0,30%]", float(derived["dodge_rate"]) >= 0.0 and float(derived["dodge_rate"]) <= 0.30)
	var defs: Dictionary = gs.stats_system.attr_defs()
	for cn in ["破甲", "韧性", "吸血", "霸体", "酒量", "悟性", "气运", "魅力"]:
		_check("进阶/特色 %s 在位" % cn, defs.has(cn))
	# 基础加点后灵力上限抬高
	var mp_base: float = float(gs.max_mp)
	gs.stats_system.allocate(gs, "灵力", 5)
	_check("灵力 5 点抬高上限", float(gs.max_mp) > mp_base)


## 12. 暴击/闪避上限与防御减伤公式（§6.7 行866、表73 行1533）
func _test_caps_and_reduction() -> void:
	var gs := _fresh_gs()
	var standard: float = gs.stats_system.standard_defense(gs)
	_check("同级标准防御为正", standard > 0.0)
	# 防御 == 标准防御：减伤 = 1/(1+3) = 0.25
	var mid: float = gs.stats_system.defense_reduction(standard, standard)
	_check("防御=标准防御时减伤 25%", absf(mid - 0.25) < 1e-6)
	# 超高防御：减伤封顶 75%
	var huge: float = gs.stats_system.defense_reduction(standard * 100.0, standard)
	_check("超高防御减伤封顶 75%", absf(huge - 0.75) < 1e-6)
	# 零防御：减伤 0
	_check("零防御减伤为 0", gs.stats_system.defense_reduction(0.0, standard) == 0.0)
	# 暴击基础 5%，闪避基础 0
	_check("暴击基础 5%", absf(float(gs.crit_rate) - 0.05) < 1e-6)
	_check("闪避基础 0", float(gs.dodge_rate) == 0.0)


## 13. 与 M3a 酒量系数 / M3c 气运 / M4-1 基准三围兼容
func _test_m3_compat() -> void:
	var gs := _fresh_gs()
	# M3a：酒量 20 点醉意增长系数 0.90、酒回复 1.10（既有实现不改）
	gs.attrs["酒量"] = 20
	_check("M3a 酒量 20 增长系数 0.90", absf(gs.intox_gain_multiplier() - 0.90) < 0.001)
	_check("M3a 酒量 20 回复系数 1.10", absf(gs.wine_heal_multiplier() - 1.10) < 0.001)
	# M3c：气运 20 点派生值 0.06（每点 0.3%，上限 20%）
	gs.attrs["气运"] = 20
	_check("M3c 气运 20 派生 0.06", absf(gs.stats_system.derived_value(gs, "气运") - 0.06) < 1e-6)
	# M4-1：基准三围非空
	var base: Dictionary = gs.base_attrs()
	_check("M4-1 基准生命为正", float(base["hp"]) > 0.0)
	_check("M4-1 基准攻击为正", float(base["atk"]) > 0.0)
	_check("M4-1 基准防御为正", float(base["def"]) > 0.0)


## 14. 旧档 / 坏档容错：缺字段、类型错、越界负值都被钳制且不崩
func _test_bad_save_tolerance() -> void:
	var gs := _fresh_gs()
	var bad := {
		"attr_points": "-7",
		"attrs": {"生命": "200", "攻击": -5, "未知键": "3"},
		"consumables": {"xichen_dan": "3", "bad_item": -2},
	}
	gs.from_dict(bad)
	_check("坏档点数钳到 0", int(gs.attr_points) == 0)
	_check("坏档生命点数按上限钳制", int(gs.attrs.get("生命", -1)) >= 0)
	_check("坏档攻击负值钳到 0", int(gs.attrs.get("攻击", -1)) == 0)
	_check("坏档未知键保留", gs.attrs.has("未知键"))
	_check("坏档消耗品数值钳制", gs.consumable_count("xichen_dan") == 3)
	_check("坏档负消耗品钳到 0", int(gs.consumables.get("bad_item", -1)) == 0)
	# 完全缺属性字段：回落空字典再补齐
	var gs2 := _fresh_gs()
	gs2.from_dict({"level": 1})
	_check("缺属性字段读档不崩", int(gs2.attr_points) == 10)
	_check("缺属性字段 attrs 补齐", gs2.attrs.size() == 15)


## 15. 存档往返：点数 / 加点 / 消耗品还原一致
func _test_attr_save_roundtrip() -> void:
	var gs := _fresh_gs()
	gs.add_exp(300)
	gs.stats_system.allocate(gs, "生命", 2)
	gs.stats_system.allocate(gs, "暴击", 4)
	gs.add_consumable("xichen_dan", 3)
	var d: Dictionary = gs.to_dict()
	var gs2 := _fresh_gs()
	gs2.from_dict(d)
	_check("往返可用点一致", int(gs2.attr_points) == int(gs.attr_points))
	_check("往返生命加点一致", int(gs2.attrs.get("生命", 0)) == 2)
	_check("往返暴击加点一致", int(gs2.attrs.get("暴击", 0)) == 4)
	_check("往返洗尘丹数量一致", gs2.consumable_count("xichen_dan") == 3)


## 16. 60 级累计点数口径：10 + 5×59 = 305（§6.3 行779、表73 行1530）
func _test_total_points_at_60() -> void:
	var gs := _fresh_gs()
	_check("1 级应发 10 点", gs.stats_system.expected_granted(1) == 10)
	_check("60 级累计 305 点", gs.stats_system.expected_granted(60) == 305)
	var rule_total := int(gs.stats_system.rule("total_attr_points_at_60", 0.0))
	_check("规则表 60 级累计 305", rule_total == 305)


## 17. 后续模块复用口径：悟性突破加成、暴伤上限、进阶/特色派生值
func _test_reuse_accessors() -> void:
	var gs := _fresh_gs()
	gs.attrs["悟性"] = 100
	_check("悟性 100 点突破加成夹到 +20%", absf(gs.stats_system.insight_breakthrough_bonus(gs) - 0.20) < 1e-6)
	gs.attrs["悟性"] = 10
	_check("悟性 10 点突破加成 +2%", absf(gs.stats_system.insight_breakthrough_bonus(gs) - 0.02) < 1e-6)
	_check("暴伤上限 400% 口径", absf(gs.stats_system.crit_damage_cap() - 4.0) < 1e-6)
	gs.attrs["霸体"] = 2
	_check("霸体层数派生值为点数", int(gs.stats_system.derived_value(gs, "霸体")) == 2)
	gs.attrs["破甲"] = 10
	_check("破甲派生 10%", absf(gs.stats_system.derived_value(gs, "破甲") - 0.10) < 1e-6)


## 18. 未知属性 / 非法加点数拒绝
func _test_reject_unknown_and_invalid() -> void:
	var gs := _fresh_gs()
	var unknown: Dictionary = gs.stats_system.allocate(gs, "不存在", 1)
	_check("未知属性拒绝", not bool(unknown.get("ok", false)))
	var invalid: Dictionary = gs.stats_system.allocate(gs, "攻击", 0)
	_check("非法加点数拒绝", not bool(invalid.get("ok", false)))
	var neg: Dictionary = gs.stats_system.allocate(gs, "攻击", -3)
	_check("负加点数拒绝", not bool(neg.get("ok", false)))
	# 拒绝后状态不变
	_check("拒绝后点数仍为 10", int(gs.attr_points) == 10)
	_check("拒绝后攻击加点 0", int(gs.attrs.get("攻击", 0)) == 0)


## 19. 升级同会话保留加点：升 1 级 / 跨多级连升后攻击、生命上限叠入加点；读档往返一致
func _test_levelup_keeps_allocation() -> void:
	var gs := _fresh_gs()
	gs.stats_system.allocate(gs, "攻击", 3)
	gs.stats_system.allocate(gs, "生命", 2)
	# 升 1 级（一酌每级经验 ≈133，150 经验只到 2 级）
	gs.add_exp(150)
	_check("升 1 级后等级 2", int(gs.level) == 2)
	var base2: Dictionary = gs.base_attrs()
	var expect_atk: float = float(base2["atk"]) + 3.0 * gs.stats_system.attr_per_point("攻击")
	var expect_hp: float = float(base2["hp"]) + 2.0 * gs.stats_system.attr_per_point("生命")
	_check("升级后攻击保留 3 点加点", absf(float(gs.attack) - expect_atk) < 0.01)
	_check("升级后生命上限保留 2 点加点", absf(float(gs.max_hp) - expect_hp) < 0.01)
	# 跨多级连升到本境封顶
	gs.add_exp(999999)
	var base_cap: Dictionary = gs.base_attrs()
	expect_atk = float(base_cap["atk"]) + 3.0 * gs.stats_system.attr_per_point("攻击")
	expect_hp = float(base_cap["hp"]) + 2.0 * gs.stats_system.attr_per_point("生命")
	_check("连升封顶后攻击仍保留加点", absf(float(gs.attack) - expect_atk) < 0.01)
	_check("连升封顶后生命上限仍保留加点", absf(float(gs.max_hp) - expect_hp) < 0.01)
	# 读档往返一致
	var d: Dictionary = gs.to_dict()
	var gs2 := _fresh_gs()
	gs2.from_dict(d)
	_check("读档后攻击加点一致", absf(float(gs2.attack) - expect_atk) < 0.01)
	_check("读档后生命上限加点一致", absf(float(gs2.max_hp) - expect_hp) < 0.01)


## 20. 突破后保留加点：一酌封顶突破到两盏，攻击/生命上限叠入加点，不掉回基准
func _test_breakthrough_keeps_allocation() -> void:
	var gs := _fresh_gs()
	gs.add_exp(999999)
	_check("经验喂满到一酌 9 级", int(gs.level) == 9)
	gs.stats_system.allocate(gs, "攻击", 3)
	var pre_atk: float = float(gs.attack)
	var pre_hp: float = float(gs.max_hp)
	var res: Dictionary = gs.apply_breakthrough()
	_check("占位突破成功", bool(res.get("ok", false)))
	_check("突破后落到两盏 10 级", str(gs.realm) == "两盏" and int(gs.level) == 10)
	var base10: Dictionary = gs.base_attrs()
	var expect_atk: float = float(base10["atk"]) + 3.0 * gs.stats_system.attr_per_point("攻击")
	_check("突破后攻击保留 3 点加点", absf(float(gs.attack) - expect_atk) < 0.01)
	_check("突破后攻击不低于突破前", float(gs.attack) >= pre_atk - 0.01)
	_check("突破后生命上限不低于突破前", float(gs.max_hp) >= pre_hp - 0.01)
