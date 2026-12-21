## 装备与法宝系统（M4-6，计划书 §6.6 行 1324–1353）
## 规则：
## - 普通装备五格：武器 / 衣服 / 头盔 / 鞋 / 饰品；只分品阶与词条，不强化。
## - 品阶五档：素 / 青 / 湛 / 紫 / 金，词条数 1–2 / 2–3 / 3–4 / 4–5 / 5–6（ranks.csv）。
## - 套装：集齐 2 件触发二件套，4 件触发四件套；五格自由混搭（sets.csv）。
## - 法宝：同时带 2–3 件，走「炼器 + 蕴养 + 器灵 + 少量词条」；只有法宝可强化，
##   失败掉 1 级不碎（artifact_enhance.csv）。
## 状态存 GameState.equipment（slots / artifacts / bag），随存档 to_dict/from_dict 往返；
## 缺表、旧档坏值由 sanitize 兜底，不崩。数值一律读 CSV，脚本不写死规则数值。

extends RefCounted
class_name EquipmentSystem

## 五格槽位 id（与 equipments.csv slot 列一致）
const SLOT_IDS: Array = ["weapon", "armor", "helmet", "boots", "accessory"]
## 词条 / 套装加成属性键 → 面板字段（flat_bonuses 字典键）
const ATTR_KEYS: Array = ["hp", "mp", "atk", "def", "speed", "crit", "dodge", "crit_dmg"]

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

## 普通装备目录行
func equip_rows() -> Array:
	var dt := _tables()
	if dt == null:
		return []
	return dt.get_table("equipments")


func equip_row(id: String) -> Dictionary:
	for r in equip_rows():
		if str(r.get("id", "")) == id:
			return r
	return {}


func rank_row(rank: String) -> Dictionary:
	var dt := _tables()
	if dt == null:
		return {}
	for r in dt.get_table("ranks"):
		if str(r.get("rank", "")) == rank:
			return r
	return {}


func affix_row(id: String) -> Dictionary:
	var dt := _tables()
	if dt == null:
		return {}
	for r in dt.get_table("affixes"):
		if str(r.get("id", "")) == id:
			return r
	return {}


func set_row(set_id: String) -> Dictionary:
	var dt := _tables()
	if dt == null:
		return {}
	for r in dt.get_table("sets"):
		if str(r.get("set_id", "")) == set_id:
			return r
	return {}


func artifact_rows() -> Array:
	var dt := _tables()
	if dt == null:
		return []
	return dt.get_table("artifacts")


func artifact_row(id: String) -> Dictionary:
	for r in artifact_rows():
		if str(r.get("id", "")) == id:
			return r
	return {}


## 规则取值（equipment_rules.csv）；缺失回落 fallback
func rule(key: String, fallback: float) -> float:
	var dt := _tables()
	if dt == null:
		return fallback
	for r in dt.get_table("equipment_rules"):
		if str(r.get("key", "")) == key:
			return _num(r.get("value", fallback), fallback)
	return fallback


# ---- 状态读取（容错）----

func _state() -> Dictionary:
	if _gs == null:
		return {}
	var v: Variant = _gs.get("equipment")
	return v if v is Dictionary else {}


func slots_dict() -> Dictionary:
	var s: Variant = _state().get("slots", {})
	return s if s is Dictionary else {}


func artifacts_list() -> Array:
	var a: Variant = _state().get("artifacts", [])
	return a if a is Array else []


func bag_list() -> Array:
	var b: Variant = _state().get("bag", [])
	return b if b is Array else []


## 指定槽位已装备实例；空槽返回空字典
func slot_equipped(slot: String) -> Dictionary:
	var v: Variant = slots_dict().get(slot, {})
	return v if v is Dictionary else {}


## 已装备普通装备 id 列表
func equipped_ids() -> Array:
	var out: Array = []
	for slot in SLOT_IDS:
		var inst := slot_equipped(slot)
		var id := str(inst.get("id", ""))
		if id != "":
			out.append(id)
	return out


func has_equipment(id: String) -> bool:
	return equipped_ids().has(id)


func artifact_count() -> int:
	return artifacts_list().size()


func artifact_capacity() -> int:
	return int(rule("artifact_slot_max", 3.0))


func artifact_has(id: String) -> bool:
	for inst in artifacts_list():
		if inst is Dictionary and str(inst.get("id", "")) == id:
			return true
	return false


func _artifact_inst(id: String) -> Dictionary:
	for inst in artifacts_list():
		if inst is Dictionary and str(inst.get("id", "")) == id:
			return inst
	return {}


# ---- 普通装备：穿 / 卸 / 替换 ----

## 穿上普通装备。拒绝原因：unknown / already_equipped。
## 同槽旧件自动换下（入 bag 记录）；目录件不校验背包持有（掉落 / 商店入库归后续背包模块）。
func equip(item_id: String) -> Dictionary:
	var row := equip_row(item_id)
	if row.is_empty():
		return {"ok": false, "reason": "unknown"}
	if has_equipment(item_id):
		return {"ok": false, "reason": "already_equipped"}
	var slot := str(row.get("slot", ""))
	if not SLOT_IDS.has(slot):
		return {"ok": false, "reason": "unknown"}
	var slots := slots_dict()
	# 旧件回 bag
	var old: Variant = slots.get(slot, {})
	if old is Dictionary and str(old.get("id", "")) != "":
		_add_bag(str(old.get("id", "")))
	slots[slot] = {"id": item_id}
	_set_slots(slots)
	_refresh_gs()
	return {"ok": true, "reason": ""}


## 卸下指定槽位普通装备。拒绝原因：empty_slot。
func unequip(slot: String) -> Dictionary:
	if not SLOT_IDS.has(slot):
		return {"ok": false, "reason": "empty_slot"}
	var inst := slot_equipped(slot)
	if inst.is_empty():
		return {"ok": false, "reason": "empty_slot"}
	_add_bag(str(inst.get("id", "")))
	var slots := slots_dict()
	slots.erase(slot)
	_set_slots(slots)
	_refresh_gs()
	return {"ok": true, "reason": ""}


# ---- 法宝：入槽 / 卸下 ----

## 法宝入槽。拒绝原因：unknown / already_equipped / slots_full。
func equip_artifact(id: String) -> Dictionary:
	if artifact_row(id).is_empty():
		return {"ok": false, "reason": "unknown"}
	if artifact_has(id):
		return {"ok": false, "reason": "already_equipped"}
	if artifact_count() >= artifact_capacity():
		return {"ok": false, "reason": "slots_full"}
	var arr := artifacts_list()
	arr.append({"id": id, "level": 1, "enhance": 0, "spirit": false})
	_set_artifacts(arr)
	_refresh_gs()
	return {"ok": true, "reason": ""}


## 卸下法宝。拒绝原因：not_equipped。
func unequip_artifact(id: String) -> Dictionary:
	if not artifact_has(id):
		return {"ok": false, "reason": "not_equipped"}
	var arr := artifacts_list()
	for i in range(arr.size() - 1, -1, -1):
		if arr[i] is Dictionary and str(arr[i].get("id", "")) == id:
			arr.remove_at(i)
	_set_artifacts(arr)
	_refresh_gs()
	return {"ok": true, "reason": ""}


# ---- 法宝：炼器 ----

## 炼器：消耗 Boss 主材（artifact 行 craft_material）× craft_count + 普通副材 × refine_common_count，
## 生成 1 件新法宝（蕴养 1 级、强化 +0、未觉醒器灵）。
## 拒绝原因：unknown / already_equipped / slots_full / no_material；材料不足或满员一件不扣。
func refine_artifact(id: String) -> Dictionary:
	var row := artifact_row(id)
	if row.is_empty():
		return {"ok": false, "reason": "unknown"}
	if artifact_has(id):
		return {"ok": false, "reason": "already_equipped"}
	if artifact_count() >= artifact_capacity():
		return {"ok": false, "reason": "slots_full"}
	var main_mat := str(row.get("craft_material", ""))
	var main_cnt := int(_num(row.get("craft_count", 1.0), 1.0))
	var common_mat := str(rule_str("refine_common_material", "dao_sui"))
	var common_cnt := int(rule("refine_common_count", 1.0))
	if not _has_material(main_mat, main_cnt) or not _has_material(common_mat, common_cnt):
		return {"ok": false, "reason": "no_material"}
	_consume_material(main_mat, main_cnt)
	_consume_material(common_mat, common_cnt)
	var arr := artifacts_list()
	arr.append({"id": id, "level": 1, "enhance": 0, "spirit": false})
	_set_artifacts(arr)
	_refresh_gs()
	return {"ok": true, "reason": ""}


# ---- 法宝：蕴养 / 器灵 ----

## 蕴养：消耗浮生钱（base × 当前等级）与灵材，法宝等级 +1；满级且该行有器灵则觉醒器灵。
## 拒绝原因：not_found / max_level / no_money / no_material。
func nourish(id: String) -> Dictionary:
	var inst := _artifact_inst(id)
	if inst.is_empty():
		return {"ok": false, "reason": "not_found"}
	var row := artifact_row(id)
	var max_lv := int(_num(row.get("max_level", 1.0), 1.0))
	var level := int(_num(inst.get("level", 1.0), 1.0))
	if level >= max_lv:
		return {"ok": false, "reason": "max_level"}
	var money_cost := int(rule("artifact_nourish_money_base", 50.0)) * level
	var mat := str(rule_str("artifact_nourish_material", "dao_sui"))
	var mat_cnt := int(rule("artifact_nourish_material_count", 1.0))
	if _money() < money_cost:
		return {"ok": false, "reason": "no_money"}
	if not _has_material(mat, mat_cnt):
		return {"ok": false, "reason": "no_material"}
	_spend_money(money_cost)
	_consume_material(mat, mat_cnt)
	var new_level := level + 1
	var awaken := int(_num(row.get("has_spirit", 0.0), 0.0)) == 1 and new_level >= max_lv
	_replace_artifact(id, {"id": id, "level": new_level, "enhance": int(_num(inst.get("enhance", 0.0), 0.0)), "spirit": awaken})
	_refresh_gs()
	return {"ok": true, "reason": "", "level": new_level, "spirit": awaken}


# ---- 法宝：强化（仅法宝；失败掉 1 级不碎）----

## 强化一件法宝。成功率按目标强化等级查 artifact_enhance.csv；roll ∈ [0,1) 可注入复现两路。
## 成功 enhance+1（封顶 artifact_enhance_max）；失败 max(0, enhance−1)，法宝不碎、不消失。
## 拒绝原因：not_found / max_level。
func enhance(id: String, roll: float = -1.0) -> Dictionary:
	var inst := _artifact_inst(id)
	if inst.is_empty():
		return {"ok": false, "reason": "not_found"}
	var max_enh := int(rule("artifact_enhance_max", 10.0))
	var enhance_lv := clampi(int(_num(inst.get("enhance", 0.0), 0.0)), 0, max_enh)
	if enhance_lv >= max_enh:
		return {"ok": false, "reason": "max_level"}
	var target := enhance_lv + 1
	var rate := _enhance_rate(target)
	var success: bool
	if roll < 0.0:
		success = randf() < rate
	else:
		success = roll < rate
	var new_lv: int
	if success:
		new_lv = enhance_lv + 1
	else:
		new_lv = maxi(0, enhance_lv - 1)
	_replace_artifact(id, {"id": id, "level": int(_num(inst.get("level", 1.0), 1.0)), "enhance": new_lv, "spirit": bool(inst.get("spirit", false))})
	_refresh_gs()
	return {"ok": true, "reason": "", "success": success, "level": new_lv, "rate": rate}


## 目标强化等级对应成功率；表缺省回落 1.0
func _enhance_rate(target: int) -> float:
	var dt := _tables()
	if dt == null:
		return 1.0
	for r in dt.get_table("artifact_enhance"):
		if int(_num(r.get("level_min", 0.0), 0.0)) <= target and target <= int(_num(r.get("level_max", 0.0), 0.0)):
			return _num(r.get("success_rate", 1.0), 1.0)
	return 1.0


# ---- 加成汇总（供 StatsSystem.recalc 接入）----

## 普通装备 + 词条 + 套装 + 法宝 + 器灵 的面板追加（扁平加区）。
## 键：hp/mp/atk/def/speed/crit/dodge/crit_dmg；无装备时全 0，不影响 M4-2 既有断言。
func flat_bonuses(_gs_ref: Node = null) -> Dictionary:
	var out: Dictionary = {}
	for k in ATTR_KEYS:
		out[k] = 0.0
	var set_counts: Dictionary = {}
	# 五格普通装备
	for slot in SLOT_IDS:
		var inst := slot_equipped(slot)
		var row := equip_row(str(inst.get("id", "")))
		if row.is_empty():
			continue
		var rank_mult := _num(rank_row(str(row.get("rank", ""))).get("base_mult", 1.0), 1.0)
		out["atk"] += _num(row.get("base_atk", 0.0), 0.0) * rank_mult
		out["def"] += _num(row.get("base_def", 0.0), 0.0) * rank_mult
		out["hp"] += _num(row.get("base_hp", 0.0), 0.0) * rank_mult
		out["mp"] += _num(row.get("base_mp", 0.0), 0.0) * rank_mult
		out["speed"] += _num(row.get("base_speed", 0.0), 0.0) * rank_mult
		out["crit"] += _num(row.get("crit_add", 0.0), 0.0)
		out["dodge"] += _num(row.get("dodge_add", 0.0), 0.0)
		for aff_id in _split(str(row.get("affixes", ""))):
			var ar := affix_row(aff_id)
			if ar.is_empty():
				continue
			var ak := str(ar.get("attr", ""))
			if out.has(ak):
				out[ak] += _num(ar.get("value", 0.0), 0.0)
		var sid := str(row.get("set_id", ""))
		if sid != "":
			set_counts[sid] = int(set_counts.get(sid, 0)) + 1
	# 套装 2 / 4 件
	for sid in set_counts:
		var srow := set_row(str(sid))
		if srow.is_empty():
			continue
		var n: int = int(set_counts[sid])
		if n >= 2:
			var a2 := str(srow.get("two_attr", ""))
			if out.has(a2):
				out[a2] += _num(srow.get("two_value", 0.0), 0.0)
		if n >= 4:
			var a4 := str(srow.get("four_attr", ""))
			if out.has(a4):
				out[a4] += _num(srow.get("four_value", 0.0), 0.0)
	# 法宝
	var nour_growth := rule("artifact_nourish_growth", 0.10)
	var enh_pct := rule("artifact_enhance_stat_pct", 0.05)
	for inst in artifacts_list():
		if not (inst is Dictionary):
			continue
		var arow := artifact_row(str(inst.get("id", "")))
		if arow.is_empty():
			continue
		var lv := int(_num(inst.get("level", 1.0), 1.0))
		var eh := int(_num(inst.get("enhance", 0.0), 0.0))
		var scale: float = (1.0 + nour_growth * (lv - 1)) * (1.0 + enh_pct * eh)
		out["atk"] += _num(arow.get("base_atk", 0.0), 0.0) * scale
		out["def"] += _num(arow.get("base_def", 0.0), 0.0) * scale
		out["hp"] += _num(arow.get("base_hp", 0.0), 0.0) * scale
		out["mp"] += _num(arow.get("base_mp", 0.0), 0.0) * scale
		out["speed"] += _num(arow.get("base_speed", 0.0), 0.0) * scale
		out["crit"] += _num(arow.get("crit_add", 0.0), 0.0)
		out["dodge"] += _num(arow.get("dodge_add", 0.0), 0.0)
	return out


## 器灵乘区（攻击 / 防御百分比追加）；无器灵全 1.0。
func mult_bonuses() -> Dictionary:
	var out := {"hp": 1.0, "atk": 1.0, "def": 1.0}
	for inst in artifacts_list():
		if not (inst is Dictionary) or not bool(inst.get("spirit", false)):
			continue
		var arow := artifact_row(str(inst.get("id", "")))
		if arow.is_empty():
			continue
		out["atk"] += _num(arow.get("spirit_atk", 0.0), 0.0)
		out["def"] += _num(arow.get("spirit_def", 0.0), 0.0)
	return out


## 套装激活摘要：set_id → {name, count, two_active, four_active}
func set_summary() -> Dictionary:
	var counts: Dictionary = {}
	for slot in SLOT_IDS:
		var row := equip_row(str(slot_equipped(slot).get("id", "")))
		if row.is_empty():
			continue
		var sid := str(row.get("set_id", ""))
		if sid != "":
			counts[sid] = int(counts.get(sid, 0)) + 1
	var out: Dictionary = {}
	for sid in counts:
		var srow := set_row(str(sid))
		if srow.is_empty():
			continue
		var n: int = int(counts[sid])
		out[str(sid)] = {
			"name": str(srow.get("name", sid)),
			"count": n,
			"two_active": n >= 2,
			"four_active": n >= 4,
		}
	return out


# ---- 清洗 / 容错（旧档坏值、表外 id 剔除）----

## 清洗 gs.equipment：槽位 / 法宝 / bag 只保留目录内 id；等级 / 强化 / 器灵夹取与折算。
func sanitize() -> void:
	if _gs == null:
		return
	var known_eq: Dictionary = {}
	for r in equip_rows():
		known_eq[str(r.get("id", ""))] = r
	var known_art: Dictionary = {}
	for r in artifact_rows():
		known_art[str(r.get("id", ""))] = r
	var max_enh := int(rule("artifact_enhance_max", 10.0))

	var clean_slots: Dictionary = {}
	var raw_slots: Variant = _state().get("slots", {})
	if raw_slots is Dictionary:
		for slot in SLOT_IDS:
			var v: Variant = raw_slots.get(slot, {})
			if v is Dictionary and known_eq.has(str(v.get("id", ""))):
				clean_slots[slot] = {"id": str(v.get("id", ""))}

	var clean_art: Array = []
	var raw_art: Variant = _state().get("artifacts", [])
	if raw_art is Array:
		for v in raw_art:
			if not (v is Dictionary):
				continue
			var aid := str(v.get("id", ""))
			if not known_art.has(aid):
				continue
			var arow: Dictionary = known_art[aid]
			var max_lv := int(_num(arow.get("max_level", 1.0), 1.0))
			var lv := clampi(int(_num(v.get("level", 1.0), 1.0)), 1, max_lv)
			var eh := clampi(int(_num(v.get("enhance", 0.0), 0.0)), 0, max_enh)
			var sp: bool = bool(v.get("spirit", false)) and int(_num(arow.get("has_spirit", 0.0), 0.0)) == 1 and lv >= max_lv
			clean_art.append({"id": aid, "level": lv, "enhance": eh, "spirit": sp})

	var clean_bag: Array = []
	var raw_bag: Variant = _state().get("bag", [])
	if raw_bag is Array:
		for v in raw_bag:
			var bid := str(v)
			if bid != "" and known_eq.has(bid) and not clean_bag.has(bid):
				clean_bag.append(bid)

	_gs.set("equipment", {"slots": clean_slots, "artifacts": clean_art, "bag": clean_bag})


# ---- 内部写回 ----

func _set_slots(slots: Dictionary) -> void:
	var st := _state()
	st["slots"] = slots
	_gs.set("equipment", st)


func _set_artifacts(arr: Array) -> void:
	var st := _state()
	st["artifacts"] = arr
	_gs.set("equipment", st)


func _replace_artifact(id: String, inst: Dictionary) -> void:
	var arr := artifacts_list()
	for i in range(arr.size()):
		if arr[i] is Dictionary and str(arr[i].get("id", "")) == id:
			arr[i] = inst
			break
	_set_artifacts(arr)


func _add_bag(id: String) -> void:
	if id == "":
		return
	var bag := bag_list()
	if not bag.has(id):
		bag.append(id)
	var st := _state()
	st["bag"] = bag
	_gs.set("equipment", st)


func _has_material(mat_id: String, count: int) -> bool:
	if mat_id == "":
		return count <= 0
	if _gs == null:
		return false
	return _gs.material_count(mat_id) >= count


func _consume_material(mat_id: String, count: int) -> void:
	if _gs != null:
		_gs.consume_materials({mat_id: count})


func _money() -> int:
	if _gs == null:
		return 0
	return int(_num(_gs.flags.get("money", 0.0), 0.0))


func _spend_money(n: int) -> void:
	if _gs == null:
		return
	_gs.flags["money"] = maxi(0, _money() - n)


func _refresh_gs() -> void:
	if _gs != null and _gs.has_method("recalc_after_equipment_change"):
		_gs.recalc_after_equipment_change()


func _split(s: String) -> Array:
	var out: Array = []
	if s.strip_edges() == "":
		return out
	for part in s.split(";"):
		var p := part.strip_edges()
		if p != "":
			out.append(p)
	return out


func rule_str(key: String, fallback: String) -> String:
	var dt := _tables()
	if dt == null:
		return fallback
	for r in dt.get_table("equipment_rules"):
		if str(r.get("key", "")) == key:
			return str(r.get("value", fallback))
	return fallback


func _num(v, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback
