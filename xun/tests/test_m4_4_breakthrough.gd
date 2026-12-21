## M4-4 大境界突破测试（headless）
## 覆盖：条件闸门（未满级 / 终境 / 未知境 / 封顶通过）、材料不足 / 足量 / 映射兜底、
## 成功率公式（首次 100%、基础 70%、悟性 10/30/100 → 72%/76%/90% 夹取）、
## RNG 注入复现成功 / 失败两路、失败冷却与战斗结算解除、成功后落新境下限 + 经验清零 +
## 加点 / 天赋乘区保留 + hp/mp 夹取、存档 v2 往返与坏档容错；
## 冷却解除后面板旧失败反馈字符串 / 标志清空（P1-1）；拒绝回执材料与成功率字段补齐（P2-1）。
## 运行：$G --headless --path . --script res://tests/test_m4_4_breakthrough.gd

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

## 全新 GameState（复用项目 autoload 节点并 reset，避免重复实例导致信号链路错位；
## 挂到 root 触发 _ready，构建 realm/stats/talent 系统并读 CSV 刷新基准三围）
func _fresh_gs() -> Node:
	var gs: Node = root.get_node_or_null("GameState")
	if gs == null:
		gs = load("res://scripts/autoload/game_state.gd").new()
		gs.name = "GameState"
		root.add_child(gs)
	gs.reset()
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
	_test_gate_not_ready()
	_test_gate_final_realm()
	_test_gate_unknown_realm()
	_test_gate_capped_ok()
	_test_material_insufficient()
	_test_rate_formula()
	_test_success_path_first()
	_test_failure_cooldown_and_clear()
	_test_success_keeps_allocation_and_talent()
	_test_save_roundtrip_and_tolerance()
	_test_panel_status_cleared_on_cooldown_cleared()


## 1) 闸门：1 级未满级拒绝，境界 / 等级 / 材料不变
func _test_gate_not_ready() -> void:
	var gs := _fresh_gs()
	var ready: Dictionary = gs.breakthrough_ready()
	_check("1 级闸门拒绝", not bool(ready.get("ok", false)))
	_check("1 级拒绝原因 not_ready", str(ready.get("reason", "")) == "not_ready")
	_check("1 级境界仍一酌", str(gs.realm) == "一酌")
	_check("1 级等级仍 1", int(gs.level) == 1)
	# P2-1：拒绝回执同样带材料需求与成功率
	var nr_req: Dictionary = ready.get("materials_required", {})
	_check("未满级拒绝回执材料 3 种", nr_req.size() == 3)
	_check("未满级拒绝回执成功率在位", ready.has("success_rate"))
	_check("首次突破回执成功率 100%", absf(float(ready.get("success_rate", 0.0)) - 1.0) < 1e-6)
	var before: Dictionary = gs.materials.duplicate()
	var res: Dictionary = gs.attempt_breakthrough(null, 0.5)
	_check("未满级提交被拒", not bool(res.get("ok", false)))
	_check("拒绝后材料不变", gs.materials == before)


## 2) 闸门：终境（开天门 60 级）拒绝，reason=no_next_realm
func _test_gate_final_realm() -> void:
	var gs := _fresh_gs()
	gs.realm = "开天门"
	gs.level = 60
	var ready: Dictionary = gs.breakthrough_ready()
	_check("终境闸门拒绝", not bool(ready.get("ok", false)))
	_check("终境拒绝原因 no_next_realm", str(ready.get("reason", "")) == "no_next_realm")
	var res: Dictionary = gs.attempt_breakthrough(null, 0.5)
	_check("终境提交被拒", not bool(res.get("ok", false)))
	_check("终境境界不变", str(gs.realm) == "开天门")
	_check("终境等级不变", int(gs.level) == 60)


## 3) 闸门：未知境界拒绝且不崩
func _test_gate_unknown_realm() -> void:
	var gs := _fresh_gs()
	gs.realm = "不存在的境界"
	var ready: Dictionary = gs.breakthrough_ready()
	_check("未知境闸门拒绝", not bool(ready.get("ok", false)))
	_check("未知境拒绝原因 not_ready", str(ready.get("reason", "")) == "not_ready")
	var res: Dictionary = gs.attempt_breakthrough(null, 0.5)
	_check("未知境提交被拒不崩", not bool(res.get("ok", false)))


## 4) 闸门：等级封顶且有下境 → 通过
func _test_gate_capped_ok() -> void:
	var gs := _fresh_gs()
	gs.realm_system.add_exp(gs, 1200)
	_check("喂经验到一酌 9 级", int(gs.level) == 9 and str(gs.realm) == "一酌")
	var ready: Dictionary = gs.breakthrough_ready()
	_check("封顶闸门通过", bool(ready.get("ok", false)))
	_check("闸门回执目标境两盏", str(ready.get("next_realm", "")) == "两盏")
	var req: Dictionary = ready.get("materials_required", {})
	_check("首次突破材料 3 种", req.size() == 3)
	_check("闸门回执成功率字段在位", ready.has("success_rate"))
	_check("闸门回执冷却标记在位", ready.has("on_cooldown"))


## 5) 材料不足：拒绝，一件不扣
func _test_material_insufficient() -> void:
	var gs := _fresh_gs()
	gs.realm_system.add_exp(gs, 1200)
	gs.materials = {}
	var ready: Dictionary = gs.breakthrough_ready()
	_check("材料不足闸门拒绝", not bool(ready.get("ok", false)))
	_check("材料不足原因 no_materials", str(ready.get("reason", "")) == "no_materials")
	var res: Dictionary = gs.attempt_breakthrough(null, 0.5)
	_check("材料不足提交被拒", not bool(res.get("ok", false)))
	_check("材料不足后库存仍空", gs.materials.is_empty())
	_check("材料不足境界不变", str(gs.realm) == "一酌")
	_check("材料不足等级不变", int(gs.level) == 9)


## 6) 成功率公式：首次 100%；非首次基础 70%；悟性 10/30/100 → 72%/76%/90%；悟性 0 → 70%
func _test_rate_formula() -> void:
	var first := _fresh_gs()
	first.realm_system.add_exp(first, 1200)
	_check("首次突破成功率 100%", absf(first.breakthrough_success_rate() - 1.0) < 1e-6)

	var cases: Array = [
		{"insight": 0, "expect": 0.70},
		{"insight": 10, "expect": 0.72},
		{"insight": 30, "expect": 0.76},
		{"insight": 100, "expect": 0.90},
	]
	for c in cases:
		var gs := _fresh_gs()
		gs.realm = "两盏"
		gs.level = 18
		gs.attrs["悟性"] = int(c["insight"])
		var rate: float = gs.breakthrough_success_rate()
		_check("悟性 %d 点成功率 %.2f" % [int(c["insight"]), float(c["expect"])],
			absf(rate - float(c["expect"])) < 1e-6)
		_check("成功率夹在 [0,1]", rate >= 0.0 and rate <= 1.0)
	# 悟性 100 超上限夹到 +20%：min(100×0.002, 0.20)=0.20，0.70+0.20=0.90
	var over := _fresh_gs()
	over.realm = "两盏"
	over.level = 18
	over.attrs["悟性"] = 100
	_check("悟性加成夹到 +20%", absf(float(over.stats_system.insight_breakthrough_bonus(over)) - 0.20) < 1e-6)


## 7) 成功路径（首次教学突破）：落新境下限、经验清零、材料扣除、记账
func _test_success_path_first() -> void:
	var gs := _fresh_gs()
	gs.realm_system.add_exp(gs, 1200)
	# 首次需求材料：dao_sui / zhu_xie / xiang_hui 各 1；起始库存足量
	var before_dao: int = gs.material_count("dao_sui")
	var before_zhu: int = gs.material_count("zhu_xie")
	var before_xiang: int = gs.material_count("xiang_hui")
	var res: Dictionary = gs.attempt_breakthrough(null, 0.0)
	_check("首次突破成功", bool(res.get("ok", false)))
	_check("突破后境界两盏", str(gs.realm) == "两盏")
	_check("突破后等级 10", int(gs.level) == 10)
	_check("突破后经验清零", int(gs.exp) == 0)
	_check("突破次数记账 1", int(gs.breakthrough_count) == 1)
	_check("回执目标境两盏", str(res.get("next_realm", "")) == "两盏")
	_check("回执成功率在位", float(res.get("success_rate", 0.0)) > 0.0)
	_check("回执随机值在位", float(res.get("rolled", -1.0)) >= 0.0)
	# 材料无论成败都扣：首次三种各扣 1
	_check("首次扣稻草碎 1", gs.material_count("dao_sui") == before_dao - 1)
	_check("首次扣竹屑 1", gs.material_count("zhu_xie") == before_zhu - 1)
	_check("首次扣香灰 1", gs.material_count("xiang_hui") == before_xiang - 1)
	# 基准三围按新等级刷新
	var base10: Dictionary = gs.base_attrs()
	_check("10 级基准生命 15000", float(base10.get("hp", 0.0)) == 15000.0)
	_check("10 级基准攻击 600", float(base10.get("atk", 0.0)) == 600.0)
	_check("10 级基准防御 200", float(base10.get("def", 0.0)) == 200.0)


## 8) 失败与冷却：不掉级 / 不清经验 / 不改境界；材料扣；冷却置位；冷却中再拒；战斗结算解除
func _test_failure_cooldown_and_clear() -> void:
	var gs := _fresh_gs()
	gs.realm = "两盏"
	gs.level = 18
	gs.exp = 0
	# 两盏→三巡材料：he_sha / jiu_zao / tie_xie 各 1（起始库存 he_sha 2、jiu_zao 5、tie_xie 2）
	var ready: Dictionary = gs.breakthrough_ready()
	_check("非首次封顶闸门通过", bool(ready.get("ok", false)))
	# 注入高随机值 0.95（成功率 0.70）→ 失败
	var res: Dictionary = gs.attempt_breakthrough(null, 0.95)
	_check("高随机判定失败", not bool(res.get("ok", false)))
	_check("失败原因 failed", str(res.get("reason", "")) == "failed")
	_check("失败境界不变两盏", str(gs.realm) == "两盏")
	_check("失败等级不变 18", int(gs.level) == 18)
	_check("失败经验不变 0", int(gs.exp) == 0)
	_check("失败材料已扣河沙", gs.material_count("he_sha") == 1)
	_check("失败材料已扣酒糟", gs.material_count("jiu_zao") == 4)
	_check("失败材料已扣铁锈", gs.material_count("tie_xie") == 1)
	_check("失败冷却置位", bool(gs.break_cooldown))

	# 冷却中再次提交：拒绝 on_cooldown
	var cd_ready: Dictionary = gs.breakthrough_ready()
	_check("冷却中闸门拒绝", not bool(cd_ready.get("ok", false)))
	_check("冷却中原因 on_cooldown", str(cd_ready.get("reason", "")) == "on_cooldown")
	# P2-1：冷却拒绝回执同样带材料需求与成功率
	var cd_req: Dictionary = cd_ready.get("materials_required", {})
	_check("冷却拒绝回执材料 3 种", cd_req.size() == 3)
	_check("冷却拒绝回执成功率 70%", absf(float(cd_ready.get("success_rate", 0.0)) - 0.70) < 1e-6)
	var cd_res: Dictionary = gs.attempt_breakthrough(null, 0.1)
	_check("冷却中提交被拒", not bool(cd_res.get("ok", false)))
	_check("冷却中材料未再扣", gs.material_count("jiu_zao") == 4)

	# 模拟一场战斗结算（胜 / 负均解除）：解除冷却后可再提交
	gs.clear_breakthrough_cooldown()
	_check("战斗结算后冷却解除", not bool(gs.break_cooldown))
	var after_ready: Dictionary = gs.breakthrough_ready()
	_check("冷却解除后闸门通过", bool(after_ready.get("ok", false)))
	# 注入低随机值 0.30 → 成功，落到三巡 19 级
	var ok_res: Dictionary = gs.attempt_breakthrough(null, 0.30)
	_check("解除后再突破成功", bool(ok_res.get("ok", false)))
	_check("突破后境界三巡", str(gs.realm) == "三巡")
	_check("突破后等级 19", int(gs.level) == 19)
	_check("突破后经验清零", int(gs.exp) == 0)
	_check("二次突破记账 1", int(gs.breakthrough_count) == 1)


## 9) 成功后保留加点与天赋乘区；hp/mp 夹取合法
func _test_success_keeps_allocation_and_talent() -> void:
	var gs := _fresh_gs()
	gs.realm_system.add_exp(gs, 1200)
	# 突破前加点：攻击 3、生命 2；选 t4 血厚（生命 ×1.20）
	gs.stats_system.allocate(gs, "攻击", 3)
	gs.stats_system.allocate(gs, "生命", 2)
	gs.talents = ["t4"]
	gs.talent_system.sanitize()
	gs.stats_system.recalc(gs)
	# 压半血 / 残灵：突破后保留现状并夹取，不出现半血满上限观感
	gs.hp = 1000.0
	gs.mp = 30.0
	var pre_atk: float = float(gs.attack)
	var pre_hp: float = float(gs.max_hp)

	var res: Dictionary = gs.attempt_breakthrough(null, 0.0)
	_check("保留场景突破成功", bool(res.get("ok", false)))
	_check("保留场景落到两盏 10 级", str(gs.realm) == "两盏" and int(gs.level) == 10)

	var base10: Dictionary = gs.base_attrs()
	var expect_atk: float = float(base10["atk"]) + 3.0 * gs.stats_system.attr_per_point("攻击")
	var expect_hp: float = (float(base10["hp"]) + 2.0 * gs.stats_system.attr_per_point("生命")) * gs.talent_system.hp_mult()
	_check("突破后攻击保留 3 点加点", absf(float(gs.attack) - expect_atk) < 0.01)
	_check("突破后生命上限保留 2 点加点 + t4 乘区", absf(float(gs.max_hp) - expect_hp) < 0.01)
	_check("突破后攻击不低于突破前", float(gs.attack) >= pre_atk - 0.01)
	_check("突破后生命上限不低于突破前", float(gs.max_hp) >= pre_hp - 0.01)
	# 天赋乘区未被清掉
	_check("t4 生命乘区仍在位", absf(gs.talent_system.hp_mult() - 1.20) < 1e-6)
	# hp/mp 夹取：半血 / 残灵保留现状，不超出新上限
	_check("半血保留 1000", absf(float(gs.hp) - 1000.0) < 0.01)
	_check("残灵保留 30", absf(float(gs.mp) - 30.0) < 0.01)
	_check("当前生命不超上限", float(gs.hp) <= float(gs.max_hp) + 0.01)
	_check("当前灵力不超上限", float(gs.mp) <= float(gs.max_mp) + 0.01)


## 10) 存档 v2 往返：境界 / 等级 / 加点 / 冷却 / 次数一致；坏档容错；空字典；M3 字段不冲突
func _test_save_roundtrip_and_tolerance() -> void:
	var gs := _fresh_gs()
	gs.realm_system.add_exp(gs, 1200)
	gs.stats_system.allocate(gs, "攻击", 3)
	gs.attempt_breakthrough(null, 0.0)
	gs.break_cooldown = false
	gs.wines = {"zhuojiu": 2, "qingmeiniang": 1}
	gs.intox = 30.0
	gs.revive = 1
	var data: Dictionary = gs.to_dict()

	# 信封 v2 单层结构往返
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.clear_slot(4)
		_check("v2 信封写入成功", bool(sm.save(4, data)))
		var loaded: Dictionary = sm.load(4)
		_check("v2 信封读取非空", not loaded.is_empty())
		_check("信封版本 2", int(sm.load_version(4)) == 2)

	var gs2 := _fresh_gs()
	gs2.from_dict(data)
	_check("往返境界一致", str(gs2.realm) == "两盏")
	_check("往返等级一致", int(gs2.level) == 10)
	_check("往返攻击加点一致", int(gs2.attrs.get("攻击", 0)) == 3)
	_check("往返突破次数一致", int(gs2.breakthrough_count) == 1)
	_check("往返冷却标记一致", bool(gs2.break_cooldown) == false)
	_check("往返 M3 酒库存一致", int(gs2.wines.get("zhuojiu", 0)) == 2)
	_check("往返 M3 醉意一致", absf(float(gs2.intox) - 30.0) < 0.001)
	_check("往返 M3 复苏度一致", int(gs2.revive) == 1)

	# 坏档：类型错 / 越界 / 未知键，回落默认不崩
	var gs3 := _fresh_gs()
	gs3.from_dict({"break_cooldown": "yes", "breakthrough_count": "-9", "unknown_key": 1})
	_check("坏档冷却按非布尔回落 false", bool(gs3.break_cooldown) == false)
	_check("坏档次数夹到 0", int(gs3.breakthrough_count) == 0)
	_check("坏档不保留未知键入冷却字段", gs3.get("unknown_key") == null)

	# 缺字段：回落默认
	var gs4 := _fresh_gs()
	gs4.from_dict({"level": 1})
	_check("缺字段冷却默认 false", bool(gs4.break_cooldown) == false)
	_check("缺字段次数默认 0", int(gs4.breakthrough_count) == 0)

	# 空字典：保留默认不崩
	var gs5 := _fresh_gs()
	gs5.from_dict({})
	_check("空字典读档不崩", int(gs5.level) >= 1 and float(gs5.max_hp) > 0.0)

	if sm != null:
		sm.clear_slot(4)


## 11) P1-1：失败红反馈在战斗结算解除冷却后清空；重开面板不回显旧瞬态文案
func _test_panel_status_cleared_on_cooldown_cleared() -> void:
	var gs := _fresh_gs()
	gs.realm = "两盏"
	gs.level = 18
	gs.exp = 0
	var panel: Node = load("res://scripts/ui/system_panel.gd").new()
	root.add_child(panel)
	panel.open()

	# 注入 0.95（成功率 0.70）复现失败，走面板提交入口写回红反馈
	var res: Dictionary = panel.call("submit_breakthrough", 0.95)
	_check("面板提交失败", not bool(res.get("ok", false)))
	_check("失败红反馈文案在位", str(panel.get("_breakthrough_status")) != "")
	_check("失败反馈标志为否", bool(panel.get("_breakthrough_status_ok")) == false)
	var stale_label := panel.find_child("BreakthroughStatusLabel", true, false)
	_check("失败反馈标签已渲染", stale_label != null)

	# 战斗结算收口（胜 / 负均解除）：信号驱动面板清状态，字段与标签都不应残留
	gs.clear_breakthrough_cooldown()
	_check("结算后冷却解除", not bool(gs.break_cooldown))
	_check("结算后失败文案清空", str(panel.get("_breakthrough_status")) == "")
	_check("结算后反馈标志复位", bool(panel.get("_breakthrough_status_ok")) == false)
	var cleared_label := panel.find_child("BreakthroughStatusLabel", true, false)
	_check("结算后旧失败标签节点移除", cleared_label == null)

	# 再失败一次后关闭面板再重开：open() 不回显上一次瞬态反馈
	var res2: Dictionary = panel.call("submit_breakthrough", 0.95)
	_check("二次面板提交失败", not bool(res2.get("ok", false)))
	_check("二次失败文案在位", str(panel.get("_breakthrough_status")) != "")
	panel.call("close")
	panel.call("open")
	_check("重开面板后旧失败文案清空", str(panel.get("_breakthrough_status")) == "")

	panel.queue_free()
