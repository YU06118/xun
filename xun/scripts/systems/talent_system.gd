## 天赋系统（M4-3，v1.3 §6.3 表42 / 行 781）
## 规则：10 选 3；未满时可直接选/卸（确认前可重选）；满员后更换须消耗 1 个「忘忧散」，一次换一个。
## 天赋行读 data/numbers/talents.csv；已选天赋存 GameState.talents（id 列表），随存档往返。
## 效果：静态乘区（攻防/生命/暴击/闪避/酒量/醉意增长）在属性重算与醉意结算落点；
## 动态攻击加成（醉意≥60 攻击、对眩晕/倒地敌人）在战斗结算按目标叠加。
## 依据：v1.3 立项版全文 行 781「天赋 10 选 3，确认前可重选；之后用『忘忧散』更换，一次换一个」、
## 表42 行 783–793；任务书 M4-3（行 82）。

extends RefCounted
class_name TalentSystem

## 已选天赋变化信号；selected 为当前已选 id 列表
signal talents_changed(selected: Array)

const MAX_SELECTED: int = 3
## 忘忧散道具 id（loot.csv consumable，行 8）
const WANGYOU_ID: String = "wangyou_san"
## 契约内有效天赋 id（talents.csv 10 行）；表缺失降级路径兜底用，避免保留表外 id
const VALID_IDS: Array = ["t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8", "t9", "t10"]

var _gs: Node = null
var _dt: Node = null


func _init(gs: Node = null, dt: Node = null) -> void:
	_gs = gs
	_dt = dt


func _tables() -> Node:
	if _dt != null:
		return _dt
	var loop := Engine.get_main_loop()
	if loop == null:
		return null
	return loop.root.get_node_or_null("DataTables")


# ---- 取数 ----

## 天赋全表（talents.csv）行字典
func rows() -> Array:
	var dt := _tables()
	if dt == null:
		return []
	return dt.get_table("talents")


## 按 id 查行；未命中返回空字典
func row(id: String) -> Dictionary:
	for r in rows():
		if str(r.get("id", "")) == id:
			return r
	return {}


## 已选天赋 id 列表（副本）
func selected() -> Array:
	if _gs == null:
		return []
	var arr: Variant = _gs.get("talents")
	if arr is Array:
		return (arr as Array).duplicate()
	return []


func has(id: String) -> bool:
	return selected().has(id)


func selected_count() -> int:
	return selected().size()


func is_full() -> bool:
	return selected_count() >= MAX_SELECTED


func remaining_slots() -> int:
	return maxi(0, MAX_SELECTED - selected_count())


## 数值取值（容错：非数字回落 0）
func _value(id: String) -> float:
	var r := row(id)
	return _num(r.get("value", 0.0), 0.0)


# ---- 选择 / 卸下 / 替换 ----

## 是否已确认锁定（确认后直选/直卸拒绝，只能走忘忧散换一）
func is_confirmed() -> bool:
	if _gs == null:
		return false
	var v: Variant = _gs.get("talent_confirmed")
	if v is bool:
		return v
	return int(_num(v, 0.0)) != 0


## 确认天赋：必须选满 3 个；确认后锁定，后续更换消耗忘忧散一次换一。
## 拒绝原因：not_full。
func confirm() -> Dictionary:
	if selected_count() < MAX_SELECTED:
		return {"ok": false, "reason": "not_full"}
	_gs.set("talent_confirmed", true)
	_emit_changed()
	_refresh_gs()
	return {"ok": true, "reason": ""}


## 未满状态下直接选入。拒绝原因：unknown / already_selected / slots_full / locked。
func select(id: String) -> Dictionary:
	if is_confirmed():
		return {"ok": false, "reason": "locked"}
	if row(id).is_empty():
		return {"ok": false, "reason": "unknown"}
	if has(id):
		return {"ok": false, "reason": "already_selected"}
	if is_full():
		return {"ok": false, "reason": "slots_full"}
	_append(id)
	_emit_changed()
	_refresh_gs()
	return {"ok": true, "reason": ""}


## 直接卸下（确认前重选用；确认后/满员更换走 replace）。拒绝原因：remove_not_selected / locked。
func unselect(id: String) -> Dictionary:
	if is_confirmed():
		return {"ok": false, "reason": "locked"}
	if not has(id):
		return {"ok": false, "reason": "remove_not_selected"}
	_remove(id)
	_emit_changed()
	_refresh_gs()
	return {"ok": true, "reason": ""}


## 忘忧散一次换一：卸下 remove_id，换选 add_id；消耗 1 个忘忧散。
## 失败原因：remove_not_selected / unknown / same_talent / add_already_selected / no_wangsan；
## 任一失败都不改状态、不扣道具。
func replace(remove_id: String, add_id: String) -> Dictionary:
	if not has(remove_id):
		return {"ok": false, "reason": "remove_not_selected"}
	if row(add_id).is_empty():
		return {"ok": false, "reason": "unknown"}
	if add_id == remove_id:
		return {"ok": false, "reason": "same_talent"}
	if has(add_id):
		return {"ok": false, "reason": "add_already_selected"}
	if _gs == null or _gs.consumable_count(WANGYOU_ID) <= 0:
		return {"ok": false, "reason": "no_wangsan"}
	_remove(remove_id)
	_append(add_id)
	# 先扣道具再记账；扣不到时回滚，保证状态与库存一致
	if not _gs.consume_consumable(WANGYOU_ID):
		_remove(add_id)
		_append(remove_id)
		return {"ok": false, "reason": "no_wangsan"}
	var used: int = int(_num(_gs.get("talent_wangsan_used"), 0.0))
	_gs.set("talent_wangsan_used", used + 1)
	_emit_changed()
	_refresh_gs()
	return {"ok": true, "reason": ""}


## 变更后通知 GameState 重算三围并刷新 HUD/面板（P1-1）
func _refresh_gs() -> void:
	if _gs != null and _gs.has_method("recalc_after_talent_change"):
		_gs.recalc_after_talent_change()


## 清洗已选列表：去重、丢弃表外未知 id、夹到 3 个；表缺失时按 VALID_IDS 兜底（P2-6）
func sanitize() -> void:
	var known: Array = []
	for r in rows():
		known.append(str(r.get("id", "")))
	if known.is_empty():
		known = VALID_IDS.duplicate()
	var out: Array = []
	for v in selected():
		var id := str(v)
		if id == "" or out.has(id) or not known.has(id):
			continue
		out.append(id)
	_gs.set("talents", out.slice(0, MAX_SELECTED))


func _append(id: String) -> void:
	var arr: Variant = _gs.get("talents")
	if not (arr is Array):
		arr = []
	arr.append(id)
	_gs.set("talents", arr)


func _remove(id: String) -> void:
	var arr: Variant = _gs.get("talents")
	if arr is Array:
		arr.erase(id)
		_gs.set("talents", arr)


func _emit_changed() -> void:
	talents_changed.emit(selected())


# ---- 效果查询 ----

## 攻击静态乘区（t1 力大无穷 攻击 +12%）；t9 醉意条件加成在战斗结算动态叠加
func attack_static_mult() -> float:
	var m := 1.0
	if has("t1"):
		m += _value("t1")
	return m


## 防御乘区（t3 铁骨头 防御 +15%）
func defense_mult() -> float:
	var m := 1.0
	if has("t3"):
		m += _value("t3")
	return m


## 生命乘区（t4 血厚 生命 +20%）
func hp_mult() -> float:
	var m := 1.0
	if has("t4"):
		m += _value("t4")
	return m


## 暴击追加（t5 眼尖 暴击率 +8%，绝对值）
func crit_add() -> float:
	return _value("t5") if has("t5") else 0.0


## 闪避追加（t6 灵巧 闪避 +6%，绝对值）
func dodge_add() -> float:
	return _value("t6") if has("t6") else 0.0


## 酒量点数（t7 大酒量 酒量 +20）
func liquor_points() -> int:
	return int(_value("t7")) if has("t7") else 0


## 醉意增长乘区（t8 千杯不醉：−25% → 0.75）
func intox_gain_mult() -> float:
	var m := 1.0
	if has("t8"):
		m *= (1.0 + _value("t8"))
	return m


## 攻速乘区（t2 手快：+12%）
func attack_speed_mult() -> float:
	return 1.0 + _value("t2") if has("t2") else 1.0


## 连击窗口追加秒数（t2：+0.3 秒；从 effect 文本解析，缺回落 0）
func combo_window_add() -> float:
	if not has("t2"):
		return 0.0
	var eff: String = str(row("t2").get("effect", ""))
	var re := RegEx.create_from_string("连击窗口\\s*([+-]?[\\d.]+)")
	var match := re.search(eff)
	if match == null:
		return 0.0
	return _num(match.get_string(1), 0.0)


## 动态攻击乘区：t9 醉意≥60 攻击 +15%；t10 对眩晕/倒地敌人 +20%。
## enemy 为战斗敌人节点；控制状态系统未接入前 t10 暂为占位（返回 1.0）。
func dynamic_attack_mult(enemy: Variant) -> float:
	var m := 1.0
	if has("t9") and _gs != null and _num(_gs.get("intox"), 0.0) >= 60.0:
		m += _value("t9")
	if has("t10") and _is_cced(enemy):
		m += _value("t10")
	return m


## 敌人是否处于眩晕/倒地（控制流状态；M4-7 控制状态系统接入前恒为 false）
func _is_cced(enemy: Variant) -> bool:
	if enemy == null:
		return false
	if enemy.get("stunned") == true or enemy.get("downed") == true:
		return true
	var tags: Variant = enemy.get("tags", [])
	if tags is Array:
		for t in tags:
			if str(t) in ["眩晕", "倒地"]:
				return true
	return false


func _num(v, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback
