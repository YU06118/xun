## M3c 酿酒系统测试（headless）
## 覆盖：初始已知三酒、只允许自酿三种、材料不足/未知配方/未期满拒绝且回滚不扣料、
## 正向闭环（选料→发酵按天数→蒸馏→火候三段→出酒）、上品/普通品质、上品 +10% 效果、
## 气运火候容错口径与边界、试错两次记方、存档往返、旧档容错、上品优先消耗。
## 运行：$G --headless --path <xun> --script res://tests/test_m3c_brewing.gd

extends SceneTree

const BrewingScript: GDScript = preload("res://scripts/systems/brewing.gd")
const WineFxScript: GDScript = preload("res://scripts/systems/wine_effects.gd")

## 空表桩：get_table 返回空数组、find_row 返回空字典，模拟 DataTables 缺失/空表回落
class EmptyDT:
	extends RefCounted
	func get_table(_name: String) -> Array:
		return []
	func find_row(_table: String, _key: String, _value: String) -> Dictionary:
		return {}


var _pass: int = 0
var _fail: int = 0

var _gs: Node
var _dt: Node
var _brewing: RefCounted
var _fx: Node


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	if _gs == null:
		_gs = load("res://scripts/autoload/game_state.gd").new()
		root.add_child(_gs)
	_dt = root.get_node_or_null("DataTables")
	if _dt == null:
		_dt = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(_dt)
	_brewing = BrewingScript.new(_gs, _dt)
	_fx = WineFxScript.new()
	root.add_child(_fx)


func _process(_delta: float) -> bool:
	_run()
	_print_result()
	quit(1 if _fail > 0 else 0)
	return false


## 按 starting_inventory.csv 补足材料（测试复位用）
func _restock() -> void:
	_gs.materials.clear()
	for row in _dt.get_table("starting_inventory"):
		if str(row.get("type", "")) == "material":
			_gs.materials[str(row.get("item_id", ""))] = int(row.get("count", 0))


func _row(wine_id: String) -> Dictionary:
	return _dt.find_row("wines", "id", wine_id)


func _run() -> void:
	# ---- 1. 基线：初始已知自酿三酒 ----
	var known: Array = _brewing.known_recipes()
	_check("初始已知浊酒", "zhuojiu" in known)
	_check("初始已知青梅酿", "qingmeiniang" in known)
	_check("初始已知高粱烧", "gaoliangshao" in known)
	_check("可自酿清单共 3 种", _brewing.recipe_ids().size() == 3)

	# ---- 2. 只允许自酿三种：商店/掉落/剧情酒拒绝，不扣料不下单 ----
	_restock()
	var mats_before: Dictionary = _gs.materials.duplicate(true)
	for bad in ["shaodaozi", "zhuyeqing", "nverhong", "zuixianniang", "leiyinjiu", "huangquanniang", "wangchuanlao"]:
		var res: Dictionary = _brewing.can_brew(bad)
		_check("拒绝非自酿酒：" + bad, not bool(res.get("ok", false)) and str(res.get("reason_key", "")) == "brew.reason_unknown_wine")
	_check("拒绝路径不写在酿状态", _gs.active_brew.is_empty())
	_check("拒绝路径不扣材料", _gs.materials == mats_before)

	# ---- 3. 材料不足：拒绝且不扣材料 ----
	_gs.materials.clear()
	var res_no_mat: Dictionary = _brewing.start_brew("zhuojiu")
	_check("材料不足拒绝下单", not bool(res_no_mat.get("ok", false)) and str(res_no_mat.get("reason_key", "")) == "brew.reason_no_material")
	_check("材料不足不写在酿状态", _gs.active_brew.is_empty())

	# ---- 4. 正向闭环：浊酒，发酵 2 天，三段全中出上品 ----
	_restock()
	var jiu_zao_before: int = _gs.material_count("jiu_zao")
	var dao_sui_before: int = _gs.material_count("dao_sui")
	var check_ok: Dictionary = _brewing.can_brew("zhuojiu")
	_check("材料足量可下单", bool(check_ok.get("ok", false)))
	var start: Dictionary = _brewing.start_brew("zhuojiu")
	_check("浊酒下单成功", bool(start.get("ok", false)))
	var active: Dictionary = _gs.active_brew
	_check("在酿阶段为发酵", str(active.get("stage", "")) == "ferment")
	_check("发酵天数从 0 起", int(active.get("fermented_days", -1)) == 0)
	_check("扣酒糟 2 份", _gs.material_count("jiu_zao") == jiu_zao_before - 2)
	_check("扣稻草碎 1 份", _gs.material_count("dao_sui") == dao_sui_before - 1)

	_check("未满天数不可蒸馏", not _brewing.can_distill())
	var distill_early: Dictionary = _brewing.distill()
	_check("未满天数蒸馏被拒", not bool(distill_early.get("ok", false)))

	_brewing.advance_day()
	_brewing.advance_day()
	_check("发酵 2 天期满", _brewing.can_distill())
	var distill_ok: Dictionary = _brewing.distill()
	_check("期满蒸馏成功", bool(distill_ok.get("ok", false)))
	_check("蒸馏后待火候", str(_gs.active_brew.get("stage", "")) == "distilled")

	var zone: Dictionary = _brewing.heat_zone()
	_check("气运 0 黄区半宽=基准", absf(float(zone["half"]) - 0.12) < 1e-6)
	var s1: Dictionary = _brewing.stop_heat(0.5)
	var s2: Dictionary = _brewing.stop_heat(0.5)
	var s3: Dictionary = _brewing.stop_heat(0.5)
	_check("第一段命中黄区", bool(s1.get("hit", false)))
	_check("第二段命中黄区", bool(s2.get("hit", false)))
	_check("第三段命中黄区", bool(s3.get("hit", false)))
	_check("三段记完进入 finished", str(_gs.active_brew.get("stage", "")) == "finished")

	var wine_before := int(_gs.wines.get("zhuojiu", 0))
	var finish: Dictionary = _brewing.finish_brew()
	_check("出酒成功", bool(finish.get("ok", false)))
	_check("三段全中出上品", str(finish.get("quality", "")) == "premium")
	_check("浊酒入库存 +1", int(_gs.wines.get("zhuojiu", 0)) == wine_before + 1)
	_check("上品计数 +1", int(_gs.wine_premium.get("zhuojiu", 0)) == 1)
	_check("出酒后清空在酿", _gs.active_brew.is_empty())

	# ---- 5. 普通品质：一段脱靶，其余命中 ----
	_restock()
	_brewing.start_brew("qingmeiniang")
	_brewing.advance_day()
	_brewing.advance_day()
	_brewing.advance_day()
	_brewing.distill()
	var t1: Dictionary = _brewing.stop_heat(0.0)  # 脱靶
	var t2: Dictionary = _brewing.stop_heat(0.5)
	var t3: Dictionary = _brewing.stop_heat(0.5)
	_check("脱靶段不计中", not bool(t1.get("hit", false)))
	_check("命中段计中", bool(t2.get("hit", false)) and bool(t3.get("hit", false)))
	var finish2: Dictionary = _brewing.finish_brew()
	_check("有脱靶出普通", str(finish2.get("quality", "")) == "common")
	_check("普通酒不计上品", int(_gs.wine_premium.get("qingmeiniang", 0)) == 0)

	# ---- 5b. 边界品质：三段 0 中；三段 2 中 1 脱靶，均出普通 ----
	_restock()
	_brewing.start_brew("gaoliangshao")
	for i in 4:
		_brewing.advance_day()
	_brewing.distill()
	var z1: Dictionary = _brewing.stop_heat(0.0)
	var z2: Dictionary = _brewing.stop_heat(0.0)
	var z3: Dictionary = _brewing.stop_heat(0.0)
	_check("三段 0 中全部脱靶", not bool(z1.get("hit", false)) and not bool(z2.get("hit", false)) and not bool(z3.get("hit", false)))
	var finish0: Dictionary = _brewing.finish_brew()
	_check("三段 0 中出普通", str(finish0.get("quality", "")) == "common")
	_check("0 中不计上品", int(_gs.wine_premium.get("gaoliangshao", 0)) == 0)

	_restock()
	_brewing.start_brew("gaoliangshao")
	for i in 4:
		_brewing.advance_day()
	_brewing.distill()
	var h1: Dictionary = _brewing.stop_heat(0.5)
	var h2: Dictionary = _brewing.stop_heat(0.5)
	var h3: Dictionary = _brewing.stop_heat(0.0)
	_check("两段命中一段脱靶", bool(h1.get("hit", false)) and bool(h2.get("hit", false)) and not bool(h3.get("hit", false)))
	var finish2b: Dictionary = _brewing.finish_brew()
	_check("2 中 1 脱靶出普通", str(finish2b.get("quality", "")) == "common")

	# ---- 5c. 空表回落：DataTables 桩返回空表时接口返回空集/0，不崩 ----
	var b2: RefCounted = BrewingScript.new(null, EmptyDT.new())
	_check("空表配方清单为空", b2.recipe_ids().is_empty())
	_check("空表配方行为空", b2.recipe_row("zhuojiu").is_empty())
	_check("空表材料解析为空", b2.materials_of({}).is_empty())
	_check("空表未知配方天数为 0", b2.required_days("zhuojiu") == 0)

	# ---- 5d. 未知材料 id：解析保留但库存不足，拒绝且不扣材料 ----
	var mats_before_edge: Dictionary = _gs.materials.duplicate(true)
	var unknown_mats: Dictionary = _brewing.materials_of({"materials": "no_such_mat:2"})
	_check("未知材料 id 可解析", int(unknown_mats.get("no_such_mat", 0)) == 2)
	_check("未知材料库存判定不足", not _gs.has_materials(unknown_mats))
	_check("未知材料扣减被拒", not _gs.consume_materials(unknown_mats))
	_check("未知材料路径不扣料", _gs.materials == mats_before_edge)

	# ---- 6. 上品 +10%：效果值与时长对比普通 ----
	var g_row := _row("gaoliangshao")
	var base_value := float(g_row["effect_value"])
	var base_duration := float(g_row["duration"])
	var r_common: Dictionary = _fx.apply_wine("gaoliangshao", {"premium": false})
	_fx.clear()
	var r_premium: Dictionary = _fx.apply_wine("gaoliangshao", {"premium": true})
	var mult := float(_brewing.premium_multiplier())
	_check("上品倍率=CSV 1.10", absf(mult - 1.10) < 1e-6)
	_check("上品效果值 +10%", absf(float(r_premium["value"]) - base_value * mult) < 1e-6)
	_check("普通效果值=CSV 原值", absf(float(r_common["value"]) - base_value) < 1e-6)
	_check("上品时长 +10%", absf(float(r_premium["duration"]) - base_duration * mult) < 1e-6)
	_check("普通时长=CSV 原值", absf(float(r_common["duration"]) - base_duration) < 1e-6)
	_fx.clear()

	# ---- 7. 气运火候容错：+0.3%/点，上下限与边界 ----
	_gs.attrs["气运"] = 20
	var zone20: Dictionary = _brewing.heat_zone()
	# 0.12 + 0.003×20 = 0.18，未超上限 0.20
	_check("气运 20 点半宽 0.18", absf(float(zone20["half"]) - 0.18) < 1e-6)
	var half20 := float(zone20["half"])
	_check("黄区内沿命中", _brewing.in_heat_zone(0.5 - half20, half20))
	_check("黄区外沿命中", _brewing.in_heat_zone(0.5 + half20, half20))
	_check("黄区外一点脱靶", not _brewing.in_heat_zone(0.5 + half20 + 0.01, half20))
	_gs.attrs["气运"] = 100
	var zone_cap: Dictionary = _brewing.heat_zone()
	_check("气运超额按封顶点数 20 计", int(zone_cap["luck_points"]) == 20)
	_check("半宽不超上限 0.20", float(zone_cap["half"]) <= 0.20 + 1e-6)
	# 气运为负：点数钳到 0，半宽回落基准且不低于下限 0.06
	_gs.attrs["气运"] = -5
	var zone_neg: Dictionary = _brewing.heat_zone()
	_check("气运为负点数钳到 0", int(zone_neg["luck_points"]) == 0)
	_check("气运为负半宽=基准 0.12", absf(float(zone_neg["half"]) - 0.12) < 1e-6)
	_check("半宽不低于下限 0.06", float(zone_neg["half"]) >= 0.06 - 1e-6)
	_gs.attrs["气运"] = 0

	# ---- 8. 试错记方：同一配方两次后自动记下 ----
	_gs.known_recipes.clear()
	_gs.trial_fails.clear()
	var tr1: Dictionary = _brewing.attempt_trial("qingmeiniang")
	_check("第一次试错未记下", not bool(tr1.get("known_now", false)) and int(tr1.get("count", 0)) == 1)
	var tr2: Dictionary = _brewing.attempt_trial("qingmeiniang")
	_check("第二次试错自动记下", bool(tr2.get("known_now", false)) and bool(tr2.get("recorded", false)))
	_check("记方列表含青梅酿", "qingmeiniang" in _brewing.known_recipes())
	var tr_bad: Dictionary = _brewing.attempt_trial("shaodaozi")
	_check("试错不接受非自酿酒", not bool(tr_bad.get("ok", false)))

	# ---- 9. 存档往返：已知配方/试错次数/在酿状态/天数/材料/上品计数 ----
	_restock()
	_gs.known_recipes.clear()
	for r in _dt.get_table("brewing_recipes"):
		_gs.known_recipes.append(str(r.get("wine_id", "")))
	_brewing.start_brew("zhuojiu")
	_brewing.advance_day()
	_gs.trial_fails["gaoliangshao"] = 1
	_gs.add_wine("gaoliangshao", 1)
	_gs.add_wine_premium("gaoliangshao", 1)
	var snap: Dictionary = _gs.to_dict()
	var gs2: Node = load("res://scripts/autoload/game_state.gd").new()
	root.add_child(gs2)
	gs2.from_dict(snap)
	_check("读档天数一致", int(gs2.day) == int(_gs.day))
	_check("读档材料一致", gs2.materials == _gs.materials)
	_check("读档上品计数一致", int(gs2.wine_premium.get("gaoliangshao", 0)) == 1)
	_check("读档已知配方一致", gs2.known_recipes == _gs.known_recipes)
	_check("读档试错次数一致", gs2.trial_fails == _gs.trial_fails)
	var ab: Dictionary = gs2.active_brew
	_check("读档在酿酒 id 一致", str(ab.get("wine_id", "")) == "zhuojiu")
	_check("读档发酵天数不丢", int(ab.get("fermented_days", -1)) == 1)
	_check("读档在酿阶段一致", str(ab.get("stage", "")) == "ferment")

	# ---- 10. 旧档容错：缺字段/类型错/越界不崩 ----
	var gs3: Node = load("res://scripts/autoload/game_state.gd").new()
	root.add_child(gs3)
	gs3.from_dict({
		"day": "not_a_number",
		"materials": "bad_type",
		"wine_premium": ["bad"],
		"known_recipes": "bad_type",
		"trial_fails": 42,
		"active_brew": {"wine_id": "", "stage": "bad_stage", "fermented_days": 99999},
	})
	_check("旧档天数回落默认", int(gs3.day) >= 1)
	_check("旧档材料类型错容错不崩", gs3.materials is Dictionary)
	_check("旧档在酿容错为空", gs3.active_brew.is_empty())
	gs3.from_dict({})
	_check("空档不崩且在酿为空", gs3.active_brew.is_empty())

	# ---- 11. 喝酒优先消耗上品 ----
	_gs.wines.clear()
	_gs.wine_premium.clear()
	_gs.add_wine("zhuojiu", 2)
	_gs.add_wine_premium("zhuojiu", 1)
	var q1: String = _gs.consume_wine("zhuojiu")
	_check("首次消耗上品", q1 == "premium")
	_check("上品扣完剩普通 1", int(_gs.wine_premium.get("zhuojiu", 0)) == 0 and int(_gs.wines.get("zhuojiu", 0)) == 1)
	var q2: String = _gs.consume_wine("zhuojiu")
	_check("第二次消耗普通", q2 == "common")
	_check("库存扣空", int(_gs.wines.get("zhuojiu", 0)) == 0)


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _print_result() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
