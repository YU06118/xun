## 等级与境界系统（M4-1）
## 规则集中在本脚本：全局等级上限 60、大境等级封顶、经验入池与多级连升、小阶自动晋阶、
## 由等级取基准生命/攻击/防御。突破成功率与材料判定归 M4-4；本脚本只给最小接口占位，
## 不在本模块写突破判定/成功率。
## 状态存 GameState（level/exp/realm），随存档 to_dict/from_dict 往返；规则与数值一律读 CSV，脚本不写死。
## 依据：v1.3 §6.1 表40（行 748–759）、§6.2 表41（行 760–777，M4-1 只管基准生命/攻击/防御）、
## §6.7 表47（行 852–862）、附录 E 表73（行 1529：等级上限 60）。

extends RefCounted
class_name RealmSystem

signal level_changed(level: int)
signal realm_changed(realm: String)

## 全局等级硬上限（§6.1 行 749、表73 行 1529）
const LEVEL_MAX: int = 60
## 小阶段位名：初 / 中 / 后（§6.1 表40）
const SUB_STAGE_NAMES: Array[String] = ["初", "中", "后"]

var _gs: Node = null
var _dt: Node = null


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


## 全部大境行（realms.csv，7 行）
func realm_rows() -> Array[Dictionary]:
	var dt := _tables()
	if dt == null:
		return []
	return dt.get_table("realms")


## 按大境名查行；未命中返回空字典
func realm_row(realm: String) -> Dictionary:
	for row in realm_rows():
		if str(row.get("realm", "")) == realm:
			return row
	return {}


## 按等级定位所在大境行；未命中返回空字典
func row_for_level(level: int) -> Dictionary:
	for row in realm_rows():
		var lmin := int(row.get("level_min", 0))
		var lmax := int(row.get("level_max", 0))
		if level >= lmin and level <= lmax:
			return row
	return {}


## 等级所属大境名；未命中返回空串
func realm_for_level(level: int) -> String:
	var row := row_for_level(level)
	return str(row.get("realm", ""))


## 当前大境等级上限（夹到全局 60）
func level_cap(realm: String) -> int:
	var row := realm_row(realm)
	if row.is_empty():
		return LEVEL_MAX
	return mini(int(row.get("level_max", LEVEL_MAX)), LEVEL_MAX)


## 小阶：按等级在本境区间内三段均分（初/中/后），自动晋阶无失败（§6.1 表40）
func sub_stage(level: int) -> String:
	var row := row_for_level(level)
	if row.is_empty():
		return ""
	var lmin := int(row.get("level_min", level))
	var lmax := int(row.get("level_max", level))
	var span: int = maxi(lmax - lmin, 1)
	var offset := level - lmin
	var third := clampi(int(offset * 3 / (span + 1)), 0, 2)
	return SUB_STAGE_NAMES[third]


## 本境累计经验数值；终境「满级」等非数值占位返回 0。
func exp_total(row: Dictionary) -> int:
	if row.is_empty():
		return 0
	var total_raw := str(row.get("exp_total", "")).strip_edges()
	if total_raw == "" or not total_raw.is_valid_int():
		return 0
	return int(total_raw)


## 本境每级所需经验：升满本境累计经验 / 本境等级数（与 build_data.py per_level 口径一致）；
## 终境“满级”无下一级，返回 0。
func exp_per_level(row: Dictionary) -> float:
	if row.is_empty():
		return 0.0
	var lmin := int(row.get("level_min", 1))
	var lmax := int(row.get("level_max", lmin))
	var count: int = maxi(lmax - lmin + 1, 1)
	return float(exp_total(row)) / float(count)


## 读 stats_rules.csv 规则值；表缺失或类型错回落 fallback（首版默认值口径见表41）。
func _rule_num(key: String, fallback: float) -> float:
	var dt := _tables()
	if dt == null:
		return fallback
	for row in dt.get_table("stats_rules"):
		if str(row.get("key", "")) == key:
			var v: Variant = row.get("value", fallback)
			if v is float or v is int:
				return float(v)
			if v is String and (v as String).is_valid_float():
				return float(v)
			break
	return fallback


## 当前是否已达本境等级上限（等待突破）。
func is_at_cap(gs: Node) -> bool:
	return int(gs.level) >= level_cap(str(gs.realm))


## 本级经验预算：未封顶为本境每级经验；封顶时返回本境累计经验（界面显示“等待突破”）。
func exp_budget(gs: Node) -> float:
	var row := realm_row(str(gs.realm))
	if row.is_empty():
		return 0.0
	if is_at_cap(gs):
		return float(exp_total(row))
	return exp_per_level(row)


## 由等级取基准三围：生命/灵力/攻击/防御/速度/暴击/闪避。
## 生命/攻击/防御优先派生表 realm_levels.csv（build_data.py 按 realms.csv 区间线性插值生成），
## 派生表缺行时兜底按 realms.csv 区间线性插值；端点口径见表47。
## 灵力/速度/暴击/闪避取 stats_rules.csv 首版默认基准（表41 行 768–772），加点叠加归 StatsSystem。
func base_attrs(level: int) -> Dictionary:
	var lvl := clampi(level, 1, LEVEL_MAX)
	var base := {
		"hp": 0.0, "mp": _rule_num("base_mp", 100.0),
		"atk": 0.0, "def": 0.0,
		"speed": _rule_num("base_speed", 220.0),
		"crit": _rule_num("crit_base", 0.05),
		"dodge": _rule_num("dodge_base", 0.0),
	}
	var dt := _tables()
	if dt != null:
		for row in dt.get_table("realm_levels"):
			if int(row.get("level", 0)) == lvl:
				base["hp"] = float(row.get("hp", 0))
				base["atk"] = float(row.get("atk", 0))
				base["def"] = float(row.get("def", 0))
				return base
	var row := row_for_level(lvl)
	if row.is_empty():
		return base
	var lmin := int(row.get("level_min", lvl))
	var lmax := int(row.get("level_max", lvl))
	var span: int = maxi(lmax - lmin, 1)
	var t: float = float(lvl - lmin) / float(span)
	base["hp"] = float(row.get("hp_min", 0)) + (float(row.get("hp_max", 0)) - float(row.get("hp_min", 0))) * t
	base["atk"] = float(row.get("atk_min", 0)) + (float(row.get("atk_max", 0)) - float(row.get("atk_min", 0))) * t
	base["def"] = float(row.get("def_min", 0)) + (float(row.get("def_max", 0)) - float(row.get("def_min", 0))) * t
	return base


# ---- 经验与成长 ----

## 经验入池，逐级结算可连升多级。
## 封顶策略（首版口径，写清）：
##   1. 等级封顶在当前大境上限（突破前不可越过 break_to 级别，M4-4 突破后放行）；
##   2. 已达上限后再获经验不结转下一境，记为满经验（exp_total）等待突破；
##   3. 本级经验不足一级时入池留存，不溢出。
## 升级联动：max_hp/attack/defense 刷新为新等级基准；当前生命补满到新上限，
## 当前灵力补到现有 max_mp（灵力基准成长归 M4-2，本模块不自行改动）。
func add_exp(gs: Node, amount: int) -> Dictionary:
	if amount <= 0:
		return {"leveled": false, "reason": "exp_non_positive"}
	var row := realm_row(str(gs.realm))
	if row.is_empty():
		return {"leveled": false, "reason": "realm_not_found"}
	var cap := level_cap(str(gs.realm))
	var per_level := exp_per_level(row)
	var leveled := false
	# 存量经验并入本轮判定；不足一级的残量保留为本级经验，不溢出、不清零
	var leftover: float = float(amount) + float(gs.exp)
	gs.exp = 0

	while int(gs.level) < cap and leftover > 0.0:
		if per_level <= 0.0:
			break
		if leftover < per_level:
			gs.exp = int(round(leftover))
			leftover = 0.0
			break
		leftover -= per_level
		gs.level = int(gs.level) + 1
		gs.exp = 0
		leveled = true

	# 封顶：剩余经验丢弃，经验记满便于 UI 显示“等待突破”；超出部分不结转下一境
	if int(gs.level) >= cap:
		gs.exp = exp_total(row)
		leftover = 0.0

	refresh_base_stats(gs)
	if leveled:
		level_changed.emit(int(gs.level))
	return {"leveled": leveled, "level": int(gs.level), "exp": int(gs.exp)}


## 升级/突破口径：刷新基准三围，当前生命/灵力补满到新上限。
func refresh_base_stats(gs: Node) -> void:
	recalc_base_only(gs)
	gs.hp = gs.max_hp
	gs.mp = gs.max_mp
	gs.hp_changed.emit(gs.hp, gs.max_hp)
	gs.mp_changed.emit(gs.mp, gs.max_mp)


## 读档口径：只按还原等级重算基准上限与攻防，不动当前生命/灵力（由调用方夹取保留）。
func recalc_base_only(gs: Node) -> void:
	var attrs := base_attrs(int(gs.level))
	gs.max_hp = attrs["hp"]
	gs.attack = attrs["atk"]
	gs.defense = attrs["def"]


# ---- 突破占位接口（完整判定归 M4-4）----

## 是否达到突破条件：当前等级等于本境上限且存在下一大境。
## 成功率/材料校验由 M4-4 接入，本模块不写突破判定。
func can_breakthrough(gs: Node) -> bool:
	var row := realm_row(str(gs.realm))
	if row.is_empty():
		return false
	if str(row.get("break_to", "")) == "":
		return false
	return int(gs.level) == int(row.get("level_max", int(gs.level)))


## 占位突破：直接切换到下一大境、等级落到新境下限、经验清零并刷新基准属性。
## 注意：突破是否成功（成功率 + 材料）由 M4-4 判定；本接口不校验成功率，仅供 M4-4 与测试调用。
func apply_breakthrough(gs: Node) -> Dictionary:
	if not can_breakthrough(gs):
		return {"ok": false, "reason": "not_ready"}
	var row := realm_row(str(gs.realm))
	var next_realm := str(row.get("break_to", ""))
	var next_row := realm_row(next_realm)
	if next_row.is_empty():
		return {"ok": false, "reason": "next_realm_not_found"}
	gs.realm = next_realm
	gs.level = int(next_row.get("level_min", int(gs.level)))
	gs.exp = 0
	refresh_base_stats(gs)
	realm_changed.emit(str(gs.realm))
	return {"ok": true, "realm": str(gs.realm), "level": int(gs.level)}
