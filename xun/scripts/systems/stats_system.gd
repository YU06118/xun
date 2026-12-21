## 属性体系与加点 / 洗点（M4-2）
## 规则集中在本脚本：15 项属性定义、每点效果与上限、加点、洗尘丹全额返还、
## 由 attrs + 等级/境界基准重算最终三围与暴击/闪避/速度；防御减伤率公式供 M4-7 复用。
## 数值一律读 CSV（data/numbers/attrs.csv、data/numbers/stats_rules.csv），脚本不写死规则数值。
## 依据：v1.3 §6.2 表41（行 760–777）、§6.3 属性点/洗点（行 778–781）、
## §6.7 表47 与战斗公式（行 852–866）、附录 E 表73（行 1527–1533）。
## 状态存 GameState（attr_points/attrs/consumables），随存档 to_dict/from_dict 往返。

extends RefCounted
class_name StatsSystem

## 属性变化信号：cn_name 为表41 中文名，points 为该项当前加点数
signal attr_changed(cn_name: String, points: int)
## 可用属性点变化信号：free_points 为当前未分配点数
signal points_changed(free_points: int)

var _gs: Node = null
var _dt: Node = null

# 缓存：cn_name -> 属性定义行（attrs.csv）
var _defs: Dictionary = {}
# 可加点属性中文名顺序（七项基础）
var _allocatable: Array[String] = []
# 规则键值（stats_rules.csv）
var _rules: Dictionary = {}


func _init(gs: Node = null, dt: Node = null) -> void:
	_gs = gs
	_dt = dt


# ---- 取数 ----

## 解析 DataTables 单例；_dt 未注入时从主循环兜底查找
static func _resolve_dt() -> Node:
	var loop := Engine.get_main_loop()
	if loop == null:
		return null
	return loop.root.get_node_or_null("DataTables")


func _tables() -> Node:
	if _dt != null:
		return _dt
	return _resolve_dt()


## 懒加载 CSV 表；表缺失或为空时回落空字典，不崩
func _ensure_loaded() -> void:
	if not _defs.is_empty():
		return
	_defs.clear()
	_allocatable.clear()
	_rules.clear()
	var dt := _tables()
	if dt == null:
		return
	for row in dt.get_table("attrs"):
		var cn := str(row.get("cn_name", ""))
		if cn == "":
			continue
		_defs[cn] = row
		if int(row.get("allocatable", 0)) == 1:
			_allocatable.append(cn)
	for row in dt.get_table("stats_rules"):
		var key := str(row.get("key", ""))
		if key == "":
			continue
		_rules[key] = row.get("value", 0)


## 规则取值；缺失回落 fallback
func rule(key: String, fallback: float) -> float:
	_ensure_loaded()
	if _rules.has(key):
		return _num(_rules[key], fallback)
	return fallback


## 全部属性定义行：cn_name -> 行字典
func attr_defs() -> Dictionary:
	_ensure_loaded()
	return _defs.duplicate(true)


## 可加点属性中文名（七项基础）
func allocatable_names() -> Array[String]:
	_ensure_loaded()
	return _allocatable.duplicate()


## 按中文名查定义行；未命中返回空字典
func attr_row(cn: String) -> Dictionary:
	_ensure_loaded()
	return _defs.get(cn, {})


func attr_cap(cn: String) -> float:
	var row := attr_row(cn)
	if row.is_empty():
		return 0.0
	return _num(row.get("cap", 0.0), 0.0)


## 该项可加的最大点数：比例上限按每点效果折算（暴击 60% / 1% = 60 点）
func max_points(cn: String) -> int:
	var pp := attr_per_point(cn)
	if pp <= 0.0:
		return 999999
	return int(floor(attr_cap(cn) / pp))


func attr_per_point(cn: String) -> float:
	var row := attr_row(cn)
	if row.is_empty():
		return 0.0
	return _num(row.get("per_point", 0.0), 0.0)


func is_allocatable(cn: String) -> bool:
	_ensure_loaded()
	return cn in _allocatable


# ---- 属性点发放（与 M4-1 升级联动）----

## 某等级按规则应累计发放的自由点：初始 10 + 每级 5 ×（等级 −1）
## 60 级口径：10 + 5×59 = 305（§6.3 行779、表73 行1530）
func expected_granted(level: int) -> int:
	var lv := clampi(level, 1, int(rule("level_max", 60.0)))
	return int(rule("initial_attr_points", 10.0)) + int(rule("attr_points_per_level", 5.0)) * (lv - 1)


## 直接补发 delta 点（delta>0）；读档/突破不走这里，避免重复发点
func grant_delta(gs: Node, delta: int) -> void:
	if delta <= 0:
		return
	gs.attr_points = int(gs.attr_points) + delta
	points_changed.emit(int(gs.attr_points))
	gs.state_changed.emit()


## 升级联动：旧等级到新等级，按每级 5 点补发差额；脚本升级/读档/突破口径一致
func on_level_up(gs: Node, old_level: int, new_level: int) -> void:
	var delta := int(rule("attr_points_per_level", 5.0)) * (new_level - old_level)
	grant_delta(gs, delta)


# ---- 加点 / 洗点 ----

## 已分配总点数（只计七项基础；进阶/特色不可加点）
func allocated_total(gs: Node) -> int:
	var total := 0
	for cn in _allocatable:
		total += int(_num(gs.attrs.get(cn, 0), 0.0))
	return total


## 给指定基础属性加 n 点。
## 返回 {ok, reason}；失败时不改任何状态。
## 拒绝原因：attr_unknown / not_allocatable / invalid_amount / not_enough / over_cap
func allocate(gs: Node, cn: String, n: int = 1) -> Dictionary:
	var row := attr_row(cn)
	if row.is_empty():
		return {"ok": false, "reason": "attr_unknown"}
	if not is_allocatable(cn):
		return {"ok": false, "reason": "not_allocatable"}
	if n <= 0:
		return {"ok": false, "reason": "invalid_amount"}
	var free := int(gs.attr_points)
	if free < n:
		return {"ok": false, "reason": "not_enough"}
	var current := int(_num(gs.attrs.get(cn, 0), 0.0))
	var max_p := max_points(cn)
	if current + n > max_p:
		return {"ok": false, "reason": "over_cap"}
	gs.attr_points = free - n
	gs.attrs[cn] = current + n
	recalc(gs)
	attr_changed.emit(cn, current + n)
	points_changed.emit(int(gs.attr_points))
	gs.state_changed.emit()
	return {"ok": true, "reason": ""}


## 洗尘丹洗点：已加点数按返还比例全额退回为可用点，七项基础加点清零，扣 1 个洗尘丹。
## 返回 {ok, reason, refund, washed}；无道具 / 无可洗点数时拒绝且状态不变。
## 拒绝原因：no_item / no_points
func wash(gs: Node) -> Dictionary:
	var allocated := allocated_total(gs)
	if allocated <= 0:
		return {"ok": false, "reason": "no_points", "refund": 0, "washed": 0}
	if not gs.consume_consumable("xichen_dan"):
		return {"ok": false, "reason": "no_item", "refund": 0, "washed": 0}
	var ratio := rule("wash_return_ratio", 1.0)
	var refund := int(round(float(allocated) * ratio))
	for cn in _allocatable:
		gs.attrs[cn] = 0
	gs.attr_points = int(gs.attr_points) + refund
	recalc(gs)
	for cn in _allocatable:
		attr_changed.emit(cn, 0)
	points_changed.emit(int(gs.attr_points))
	gs.state_changed.emit()
	return {"ok": true, "reason": "", "refund": refund, "washed": allocated}


# ---- 最终数值换算 ----

## 同级标准防御：取当前等级境界基准防御（表47）；供减伤率公式使用
func standard_defense(gs: Node) -> float:
	if gs.realm_system == null:
		return 0.0
	var base: Dictionary = gs.realm_system.base_attrs(int(gs.level))
	return _num(base.get("def", 0.0), 0.0)


## 防御减伤率公式（§6.7 行866、表73 行1533）：
## 减伤率 = 防御 /（防御 + 同级标准防御 × 3），上限 75%。
## 本模块只给口径与函数，完整战斗公式归 M4-7。
func defense_reduction(defense: float, standard_def: float) -> float:
	var mult := rule("defense_standard_mult", 3.0)
	var cap := rule("defense_reduction_cap", 0.75)
	if defense <= 0.0 or standard_def <= 0.0:
		return 0.0
	var reduction := defense / (defense + standard_def * mult)
	return clampf(reduction, 0.0, cap)


## 由 attrs + 等级/境界基准重算最终 max_hp/max_mp/attack/defense/速度/暴击/闪避。
## 天赋乘区之后叠 M4-6 装备/法宝追加（扁平加区 + 器灵乘区）；无装备时加区全 0、乘区全 1，既有口径不变。
func recalc(gs: Node) -> Dictionary:
	var base: Dictionary = {}
	if gs.realm_system != null:
		base = gs.realm_system.base_attrs(int(gs.level))
	var hp_p := _points(gs, "生命")
	var mp_p := _points(gs, "灵力")
	var atk_p := _points(gs, "攻击")
	var def_p := _points(gs, "防御")
	var spd_p := _points(gs, "速度")
	var crit_p := _points(gs, "暴击")
	var dodge_p := _points(gs, "闪避")

	var old_max_hp: float = gs.max_hp
	var old_max_mp: float = gs.max_mp
	# M4-3：天赋静态乘区/追加（t1 攻击、t3 防御、t4 生命、t5 暴击、t6 闪避）；
	# t9 醉意条件攻击、t10 对眩晕/倒地加成在战斗结算按目标动态叠加。
	var ts: Variant = gs.get("talent_system")
	var hp_mult := 1.0
	var atk_mult := 1.0
	var def_mult := 1.0
	var crit_add := 0.0
	var dodge_add := 0.0
	if ts != null:
		hp_mult = ts.hp_mult()
		atk_mult = ts.attack_static_mult()
		def_mult = ts.defense_mult()
		crit_add = ts.crit_add()
		dodge_add = ts.dodge_add()
	# M4-6：装备/法宝追加（扁平加区）与器灵乘区；系统缺省回落全 0 / 全 1
	var es: Variant = gs.get("equipment_system")
	var eq_flat: Dictionary = {"hp": 0.0, "mp": 0.0, "atk": 0.0, "def": 0.0, "speed": 0.0, "crit": 0.0, "dodge": 0.0}
	var eq_mult: Dictionary = {"hp": 1.0, "atk": 1.0, "def": 1.0}
	if es != null:
		eq_flat = es.flat_bonuses(gs)
		eq_mult = es.mult_bonuses()

	# 基准 + 加点 → 天赋乘区 → 器灵乘区 → 装备扁平加区
	gs.max_hp = (_num(base.get("hp", 0.0), 0.0) + hp_p * attr_per_point("生命")) * hp_mult * _num(eq_mult.get("hp", 1.0), 1.0) + _num(eq_flat.get("hp", 0.0), 0.0)
	gs.max_mp = rule("base_mp", 100.0) + mp_p * attr_per_point("灵力") + _num(eq_flat.get("mp", 0.0), 0.0)
	gs.attack = (_num(base.get("atk", 0.0), 0.0) + atk_p * attr_per_point("攻击")) * atk_mult * _num(eq_mult.get("atk", 1.0), 1.0) + _num(eq_flat.get("atk", 0.0), 0.0)
	gs.defense = (_num(base.get("def", 0.0), 0.0) + def_p * attr_per_point("防御")) * def_mult * _num(eq_mult.get("def", 1.0), 1.0) + _num(eq_flat.get("def", 0.0), 0.0)
	gs.speed = rule("base_speed", 220.0) + spd_p * attr_per_point("速度") + _num(eq_flat.get("speed", 0.0), 0.0)
	gs.crit_rate = clampf(rule("crit_base", 0.05) + crit_p * attr_per_point("暴击") + crit_add + _num(eq_flat.get("crit", 0.0), 0.0),
		0.0, attr_cap("暴击"))
	gs.dodge_rate = clampf(rule("dodge_base", 0.0) + dodge_p * attr_per_point("闪避") + dodge_add + _num(eq_flat.get("dodge", 0.0), 0.0),
		0.0, attr_cap("闪避"))

	gs.hp = clampf(float(gs.hp), 0.0, gs.max_hp)
	gs.mp = clampf(float(gs.mp), 0.0, gs.max_mp)
	# 上限提升且当前值原本已满，当前值随上限补满；半血/读档保留现状并夹取
	if gs.max_hp > old_max_hp and gs.hp >= old_max_hp - 0.001:
		gs.hp = gs.max_hp
	if gs.max_mp > old_max_mp and gs.mp >= old_max_mp - 0.001:
		gs.mp = gs.max_mp
	gs.hp_changed.emit(gs.hp, gs.max_hp)
	gs.mp_changed.emit(gs.mp, gs.max_mp)
	return {
		"max_hp": gs.max_hp, "max_mp": gs.max_mp, "attack": gs.attack,
		"defense": gs.defense, "speed": gs.speed,
		"crit_rate": gs.crit_rate, "dodge_rate": gs.dodge_rate,
	}


## 面板汇总：七项基础带点数与换算值，进阶/特色带点数与口径说明
func panel_summary(gs: Node) -> Dictionary:
	var out: Dictionary = {"base": [], "adv": [], "special": []}
	for cn in _allocatable:
		var p := _points(gs, cn)
		out["base"].append({"name": cn, "points": p, "per_point": attr_per_point(cn),
			"cap": attr_cap(cn), "unit": str(attr_row(cn).get("unit", "point"))})
	for cn in _defs:
		if is_allocatable(cn):
			continue
		var row: Dictionary = _defs[cn]
		var category := str(row.get("category", ""))
		var bucket := "adv" if category == "adv" else "special"
		out[bucket].append({"name": cn, "points": _points(gs, cn), "per_point": attr_per_point(cn),
			"cap": attr_cap(cn), "unit": str(row.get("unit", "point"))})
	return out


# ---- 后续模块复用口径（M4-4 悟性突破 / M4-5 灵力·暴击 / M4-7 减伤·暴伤上限）----

## 悟性·突破成功率加成：加点 × 每点 0.2%，夹到 +20%（表41 悟性行）。M4-4 突破判定取本值。
func insight_breakthrough_bonus(gs: Node) -> float:
	return clampf(float(_points(gs, "悟性")) * attr_per_point("悟性"), 0.0, attr_cap("悟性"))


## 暴伤上限：基础 250%，封顶 400%（§6.7 行868，规则键 crit_dmg_cap=4.0）。
## 本模块只给封顶口径，M4-7 伤害结算复用；装备/天赋对暴伤上限的加成未接入。
func crit_damage_cap() -> float:
	return rule("crit_dmg_cap", 4.0)


## 进阶/特色属性换算值（比率夹到上限；层数/点数原样返回）。基础属性走 gs 最终字段。
func derived_value(gs: Node, cn: String) -> float:
	var row := attr_row(cn)
	if row.is_empty():
		return 0.0
	var v := float(_points(gs, cn)) * attr_per_point(cn)
	if str(row.get("unit", "point")) == "ratio":
		return clampf(v, 0.0, attr_cap(cn))
	return v


func _points(gs: Node, cn: String) -> int:
	return int(_num(gs.attrs.get(cn, 0), 0.0))


func _num(v, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback
