## SkillSystem 四流派技能与大招（M4-5）
## 状态存 GameState 字段：sect（当前流派）、skill_learned（id -> 等级 1..5）、skill_loadout（上阵主动 id 列表，上限 3）。
## 运行时战斗内冷却存在本节点（不随存档往返）；酒引复用 WineEffects 既有 8 秒 guide 机制。
## 口径：技能名/类型/数量对照计划书 v1.11 §6.4（每派 10 主动）与 §6.5（每派 4 大招）；
## 主动首版倍率/灵力/冷却为合理默认值【待定】，可调 skills.csv；等级倍率系数读 skill_levels.csv。

extends RefCounted
class_name SkillSystem

## 上阵主动位上限（§6.4：只有 3 个能上阵）
const MAX_ACTIVE: int = 3
## 技能等级上限（§6.4.4：技能等级上限 5 级）
const MAX_LEVEL: int = 5
## 等级倍率系数兜底（skill_levels.csv 缺失时回落）：1/2/3/4/5 级 = 1.0/1.2/1.4/1.65/2.0
const FALLBACK_RATIOS: Array = [1.0, 1.2, 1.4, 1.65, 2.0]

var _gs: Node = null
var _dt: Node = null
## 战斗内冷却：skill_id -> 剩余秒数（脱战/战斗结束清空）
var _cooldowns: Dictionary = {}
## 等级倍率缓存：level -> 系数
var _ratio_cache: Dictionary = {}


func _init(game_state: Node, data_tables: Node = null) -> void:
	_gs = game_state
	_dt = data_tables


func _gs_get(key: String, def: Variant) -> Variant:
	if _gs == null:
		return def
	var v: Variant = _gs.get(key)
	return v if v != null else def


func _wine() -> Node:
	if _dt == null:
		return null
	var root := _dt.get_tree().root if _dt.get_tree() != null else null
	if root == null:
		return null
	return root.get_node_or_null("WineEffects")


func _rows() -> Array:
	if _dt == null:
		return []
	return _dt.get_table("skills")


## 当前流派 id（classes.csv 里的 class）
func sect() -> String:
	if _gs == null:
		return ""
	return str(_gs_get("sect", ""))


## 切换流派：校验表内存在；清掉上阵（转派后新流派技能从 1 级学起，§6.4.4）。已学记录保留，按流派过滤展示。
func set_sect(class_id: String) -> Dictionary:
	if class_id == "":
		return {"ok": false, "reason": "流派为空"}
	var found := false
	for r in _rows():
		if str(r.get("id", "")) == class_id:
			found = true
			break
	if not found and _dt != null:
		for r in _dt.get_table("classes"):
			if str(r.get("id", "")) == class_id:
				found = true
				break
	if not found:
		return {"ok": false, "reason": "未知流派：%s" % class_id}
	_gs.set("sect", class_id)
	_gs.set("skill_loadout", [])
	_cooldowns.clear()
	return {"ok": true, "sect": class_id}


## 取技能行；未命中返回空字典
func row(skill_id: String) -> Dictionary:
	if skill_id == "":
		return {}
	for r in _rows():
		if str(r.get("id", "")) == skill_id:
			return r
	return {}


func rows_by_class(class_id: String) -> Array:
	var out: Array = []
	for r in _rows():
		if str(r.get("class", "")) == class_id:
			out.append(r)
	return out


## 主动技能；class_id 为空时取当前流派
func active_rows(class_id: String = "") -> Array:
	var cid := class_id if class_id != "" else sect()
	var out: Array = []
	for r in rows_by_class(cid):
		if str(r.get("kind", "")) == "active":
			out.append(r)
	return out


## 大招；class_id 为空时取当前流派
func ultimate_rows(class_id: String = "") -> Array:
	var cid := class_id if class_id != "" else sect()
	var out: Array = []
	for r in rows_by_class(cid):
		if str(r.get("kind", "")) == "ultimate":
			out.append(r)
	return out


## 已学等级（未学返回 0）
func level_of(skill_id: String) -> int:
	if _gs == null:
		return 0
	var learned: Dictionary = _gs_get("skill_learned", {})
	if not learned.has(skill_id):
		return 0
	return clampi(int(learned[skill_id]), 0, MAX_LEVEL)


func is_learned(skill_id: String) -> bool:
	return level_of(skill_id) > 0


func loadout() -> Array:
	if _gs == null:
		return []
	var lo: Array = _gs_get("skill_loadout", [])
	var out: Array = []
	for v in lo:
		var id := str(v)
		if id != "" and not out.has(id):
			out.append(id)
	return out.slice(0, MAX_ACTIVE)


## 等级倍率系数：读 skill_levels.csv；表缺失/行号越界回落 FALLBACK_RATIOS
func level_ratio(level: int) -> float:
	var lv := clampi(level, 1, MAX_LEVEL)
	if _ratio_cache.has(lv):
		return float(_ratio_cache[lv])
	var ratio: float = FALLBACK_RATIOS[lv - 1] if lv - 1 < FALLBACK_RATIOS.size() else 1.0
	if _dt != null:
		for r in _dt.get_table("skill_levels"):
			if int(r.get("level", 0)) == lv:
				ratio = float(r.get("mult_ratio", ratio))
				break
	_ratio_cache[lv] = ratio
	return ratio


## 有效倍率：基础 mult × 等级系数
func effective_mult(skill_id: String) -> float:
	var r := row(skill_id)
	if r.is_empty():
		return 0.0
	return float(r.get("mult", 0.0)) * level_ratio(level_of(skill_id))


func mp_cost(skill_id: String) -> int:
	var r := row(skill_id)
	if r.is_empty():
		return 0
	return int(r.get("mp_cost", 0))


func cooldown_base(skill_id: String) -> float:
	var r := row(skill_id)
	if r.is_empty():
		return 0.0
	return float(r.get("cooldown", 0.0))


## 有效冷却：基础冷却 × 醉仙酿冷却系数（WineEffects.cooldown_mult，§6.5/§8.4）
func effective_cooldown(skill_id: String) -> float:
	var mult := 1.0
	var w := _wine()
	if w != null:
		mult = float(w.call("cooldown_mult"))
	return cooldown_base(skill_id) * mult


## 大招是否按章节残酿解锁（unlock_chapter <= 当前章节）
func is_ultimate_unlocked(skill_id: String) -> bool:
	var r := row(skill_id)
	if r.is_empty():
		return false
	var chapter := int(r.get("unlock_chapter", 1))
	var cur := 1
	if _gs != null:
		cur = int(_gs_get("current_chapter", 1))
	return chapter <= cur


## 酒引是否到位：大招须先喝下对应酒获得 8 秒酒引（§6.5）；主动技能不要求酒引
func guide_ok(skill_id: String) -> bool:
	var r := row(skill_id)
	if r.is_empty():
		return false
	if str(r.get("kind", "")) != "ultimate":
		return true
	var req := str(r.get("req_wine", ""))
	if req == "":
		return true
	var w := _wine()
	if w == null:
		return false
	return bool(w.call("has_wine_guide", req))


func guide_remaining(skill_id: String) -> float:
	var r := row(skill_id)
	if r.is_empty():
		return 0.0
	var req := str(r.get("req_wine", ""))
	if req == "":
		return 0.0
	var w := _wine()
	if w == null:
		return 0.0
	return float(w.call("guide_remaining", req))


## 学习主动技能：同派、未学、章节达标。返回 {ok, reason}
func learn(skill_id: String) -> Dictionary:
	var r := row(skill_id)
	if r.is_empty():
		return {"ok": false, "reason": "技能不存在"}
	if str(r.get("kind", "")) != "active":
		return {"ok": false, "reason": "只能学习主动技能"}
	if str(r.get("class", "")) != sect():
		return {"ok": false, "reason": "技能不属于当前流派，不能跨派学习"}
	if is_learned(skill_id):
		return {"ok": false, "reason": "已学会该技能"}
	var chapter := int(r.get("unlock_chapter", 1))
	var cur := 1
	if _gs != null:
		cur = int(_gs_get("current_chapter", 1))
	if chapter > cur:
		return {"ok": false, "reason": "章节未达（第 %d 章解锁）" % chapter}
	var learned: Dictionary = _gs_get("skill_learned", {})
	learned[skill_id] = 1
	_gs.set("skill_learned", learned)
	return {"ok": true, "reason": ""}


## 升级闸门：已学、未满 5 级、章节达标。
## 【P2 占位】§6.4.4 要求熟练度/材料/境界/系统强化四项同时满足；首版只做等级与章节闸门，
## 材料与熟练度字段留待后续异常/材料系统接入，可在本表扩展列后在此追加。
func can_upgrade(skill_id: String) -> Dictionary:
	var r := row(skill_id)
	if r.is_empty():
		return {"ok": false, "reason": "技能不存在"}
	var lv := level_of(skill_id)
	if lv <= 0:
		return {"ok": false, "reason": "尚未学会该技能"}
	if lv >= MAX_LEVEL:
		return {"ok": false, "reason": "已达最高等级"}
	var chapter := int(r.get("unlock_chapter", 1))
	var cur := 1
	if _gs != null:
		cur = int(_gs_get("current_chapter", 1))
	if chapter > cur:
		return {"ok": false, "reason": "章节未达（第 %d 章解锁）" % chapter}
	return {"ok": true, "reason": ""}


## 升级一级；返回 {ok, reason, level}
func upgrade(skill_id: String) -> Dictionary:
	var gate := can_upgrade(skill_id)
	if not bool(gate.get("ok", false)):
		return gate
	var learned: Dictionary = _gs_get("skill_learned", {})
	var nv := level_of(skill_id) + 1
	learned[skill_id] = nv
	_gs.set("skill_learned", learned)
	return {"ok": true, "reason": "", "level": nv}


## 上阵：已学主动、同派、未重复、未满 3 位。返回 {ok, reason, slot}
func equip(skill_id: String) -> Dictionary:
	var r := row(skill_id)
	if r.is_empty():
		return {"ok": false, "reason": "技能不存在"}
	if str(r.get("kind", "")) != "active":
		return {"ok": false, "reason": "只能上阵主动技能"}
	if str(r.get("class", "")) != sect():
		return {"ok": false, "reason": "技能不属于当前流派，不能跨派混用"}
	if not is_learned(skill_id):
		return {"ok": false, "reason": "尚未学会该技能"}
	var lo := loadout()
	if lo.has(skill_id):
		return {"ok": false, "reason": "已在上阵位"}
	if lo.size() >= MAX_ACTIVE:
		return {"ok": false, "reason": "上阵位已满（%d/3）" % MAX_ACTIVE}
	lo.append(skill_id)
	_gs.set("skill_loadout", lo)
	return {"ok": true, "reason": "", "slot": lo.size() - 1}


func unequip(skill_id: String) -> void:
	var lo := loadout()
	lo.erase(skill_id)
	_gs.set("skill_loadout", lo)


func slot_id(slot: int) -> String:
	var lo := loadout()
	if slot < 0 or slot >= lo.size():
		return ""
	return str(lo[slot])


## 当前可放的大招：本派已解锁章节中等级最高的那招（§6.5 第 5/6/7/8 章残酿依次解锁）
func current_ultimate() -> String:
	var cands: Array = []
	for r in ultimate_rows():
		if is_ultimate_unlocked(str(r.get("id", ""))):
			cands.append(r)
	if cands.is_empty():
		return ""
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("unlock_chapter", 0)) > int(b.get("unlock_chapter", 0)))
	return str(cands[0].get("id", ""))


func remaining_cooldown(skill_id: String) -> float:
	return maxf(0.0, float(_cooldowns.get(skill_id, 0.0)))


## 施放前闸门：已学（大招另需章节解锁 + 酒引）、不在冷却中、灵力足够。
## 返回 {ok, reason, code}
func can_cast(skill_id: String) -> Dictionary:
	var r := row(skill_id)
	if r.is_empty():
		return {"ok": false, "reason": "技能不存在", "code": "missing"}
	if str(r.get("kind", "")) == "ultimate":
		if not is_ultimate_unlocked(skill_id):
			return {"ok": false, "reason": "大招未解锁（章节残酿）", "code": "locked"}
		if not guide_ok(skill_id):
			return {"ok": false, "reason": "酒引未到位：需先喝下对应酒", "code": "no_guide"}
	else:
		if not is_learned(skill_id):
			return {"ok": false, "reason": "尚未学会该技能", "code": "not_learned"}
	if remaining_cooldown(skill_id) > 0.0:
		return {"ok": false, "reason": "冷却中", "code": "cooldown"}
	var cost := mp_cost(skill_id)
	if _gs != null and float(_gs_get("mp", 0.0)) < cost:
		return {"ok": false, "reason": "灵力不足", "code": "no_mp"}
	return {"ok": true, "reason": "", "code": "ok"}


## 施放：扣灵力、挂冷却、返回结算倍率。伤害数值由战斗管理器按本 mult 结算（M4-7 统一为 CombatFormula）。
func cast(skill_id: String) -> Dictionary:
	var gate := can_cast(skill_id)
	if not bool(gate.get("ok", false)):
		return gate
	var cost := mp_cost(skill_id)
	if _gs != null:
		if not _gs.call("spend_mp", cost):
			return {"ok": false, "reason": "灵力不足", "code": "no_mp"}
		var cd := effective_cooldown(skill_id)
		if cd > 0.0:
			_cooldowns[skill_id] = cd
	return {
		"ok": true,
		"reason": "",
		"id": skill_id,
		"mult": effective_mult(skill_id),
		"mp_cost": cost,
		"cooldown": effective_cooldown(skill_id),
	}


## 战斗内冷却倒计时；delta <= 0 不推进
func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	var expired: Array = []
	for sid in _cooldowns:
		_cooldowns[sid] = float(_cooldowns[sid]) - delta
		if float(_cooldowns[sid]) <= 0.0:
			expired.append(sid)
	for sid in expired:
		_cooldowns.erase(sid)


## 脱战/战斗结束：清空冷却与酒引（§6.5：酒引只在战斗内 8 秒有效）
func reset_battle() -> void:
	_cooldowns.clear()
	var w := _wine()
	if w != null and w.has_method("clear_guides"):
		w.call("clear_guides")


## 数据清洗：丢弃表外技能、等级夹到 1..5、上阵去重夹到 3；读档/初始化调用
func sanitize() -> void:
	# 战斗内冷却不随存档/复位保留，清洗时一并清空
	_cooldowns.clear()
	if _gs == null:
		return
	var known: Dictionary = {}
	for r in _rows():
		known[str(r.get("id", ""))] = true
	var learned: Dictionary = _gs_get("skill_learned", {})
	var cleaned: Dictionary = {}
	for sid in learned:
		var id := str(sid)
		if id == "" or not known.has(id):
			continue
		cleaned[id] = clampi(int(learned[sid]), 1, MAX_LEVEL)
	_gs.set("skill_learned", cleaned)
	var lo := loadout()
	var lo_clean: Array = []
	for sid in lo:
		var id := str(sid)
		if id == "" or not known.has(id) or lo_clean.has(id):
			continue
		if str(row(id).get("kind", "")) != "active":
			continue
		lo_clean.append(id)
		if lo_clean.size() >= MAX_ACTIVE:
			break
	_gs.set("skill_loadout", lo_clean)
