## FaceSystem 百戏客·无面戏强化线（E1：无面戏 / 无面戏·反串）
## 口径依据：设定稿「百戏客：无面戏强化线」37、43–48；任务书 §4 E1。
## 不占常规主动技能位；换脸次数随角色等级 10/20/30/40/50 = 1/2/3/4/5 次/场；
## 1.2 秒前摇，可被打断并返还次数；戏谱基础 6 格（当前脸 2 + 旧本相最多 4），
## 反串 8 格并额外保留上一张脸的 1 个旧戏法（只留最新，再换脸被替换）；
## 3 个临时上阵位（Alt+Q/E/R）；脱战 10 秒或战斗结算清空。
## 数据读 faces.csv（本相固定、戏法随机），脚本不写死脸谱条目。
## 注意：v1.11 计划书「10 清明/次、清明低于 20 不能换」口径在 v1.3 任务书 §1.1
## 已随清明系统一并移出范围；首版不扣清明，打断返还次数（见 QA 报告【待确认】）。

extends RefCounted
class_name FaceSystem

## 前摇秒数（设定稿 37）
const WINDUP_SEC: float = 1.2
## 临时上阵位数（设定稿 37/47）
const TEMP_SLOT_COUNT: int = 3
## 基础戏谱格数 / 反串戏谱格数
const BASIC_SLOTS: int = 6
const FANSHUAN_SLOTS: int = 8
## 旧本相留存上限（基础与反串一致）
const MAX_OLD_BENXIANG: int = 4
## 等级次数档：[等级下限, 次数]
const LEVEL_TIERS: Array = [[10, 1], [20, 2], [30, 3], [40, 4], [50, 5]]

var _gs: Node = null
var _dt: Node = null
var _rng: RandomNumberGenerator = null

## —— 持久态（随存档往返；戏谱与剩余次数）——
var stage: String = "basic"            # basic / fanshuan
var changes_left: int = 0
var current: Dictionary = {}           # 当前脸 {enemy_id, face_id, face_name, benxiang, xifa}
var benxiang_list: Array = []          # 旧本相列表（上限 MAX_OLD_BENXIANG）
var old_xifa: Dictionary = {}          # 反串：上一张脸留下的旧戏法（{} 表示无）

## —— 战斗内临时态（不随存档往返；脱战/结算清空）——
var _temp_loadout: Array = []          # 临时上阵位：戏谱条目 key 列表，长度 ≤3
var _windup: Dictionary = {}           # {active, remaining, enemy_id}


func _init(game_state: Node, data_tables: Node = null) -> void:
	_gs = game_state
	_dt = data_tables
	_rng = RandomNumberGenerator.new()


func _gs_get(key: String, def: Variant) -> Variant:
	if _gs == null:
		return def
	var v: Variant = _gs.get(key)
	return v if v != null else def


# ————————————————————————————— 查询 —————————————————————————————

## 是否解锁无面戏：百戏客转职自带（侧重/纸命等被动未实装前的最小口径）。
func is_unlocked() -> bool:
	return str(_gs_get("sect", "")) == "baixike"


func is_fanshuan() -> bool:
	return stage == "fanshuan"


func max_slots() -> int:
	return FANSHUAN_SLOTS if is_fanshuan() else BASIC_SLOTS


func temp_slot_count() -> int:
	return TEMP_SLOT_COUNT


## 等级档位次数：10/20/30/40/50 级 = 1/2/3/4/5；未满 10 级为 0。
func times_for_level(level: int) -> int:
	var lv := maxi(0, level)
	var times := 0
	for tier in LEVEL_TIERS:
		if lv >= int(tier[0]):
			times = int(tier[1])
	return times


## faces.csv 中匹配 enemy_id 的全部脸谱行。
func face_rows(enemy_id: String) -> Array:
	if _dt == null or enemy_id == "":
		return []
	var out: Array = []
	for r in _dt.get_table("faces"):
		if str(r.get("enemy_id", "")) == enemy_id:
			out.append(r)
	return out


func face_row_for(enemy_id: String) -> Dictionary:
	var rows := face_rows(enemy_id)
	return rows[0] if not rows.is_empty() else {}


## 可演判定：以 faces.csv 的 performable 标记为准（契约 §3；设定稿 233）。
func is_performable(enemy_id: String) -> bool:
	var row := face_row_for(enemy_id)
	if row.is_empty():
		return false
	return int(row.get("performable", 0)) == 1


## 目标是否配置了可演招式（本相/戏法池非空）；无配置不可演。
func has_config(row: Dictionary) -> bool:
	if row.is_empty():
		return false
	if str(row.get("benxiang", "")).strip_edges() == "":
		return false
	if str(row.get("xifa_pool", "")).strip_edges() == "":
		return false
	return true


## 戏法池拆分（xifa_pool 多值用「;」分隔；单值原样保留）。
func _xifa_pool(row: Dictionary) -> Array:
	var pool: Array = []
	for part in str(row.get("xifa_pool", "")).split(";"):
		var s := part.strip_edges()
		if s != "":
			pool.append(s)
	return pool


# ————————————————————————————— 换脸流程 —————————————————————————————

## 每场战斗重置：次数按等级档位回满，戏谱/临时位/前摇清空（脱战 10 秒或结算调用）。
func reset_battle() -> void:
	changes_left = times_for_level(int(_gs_get("level", 1)))
	current = {}
	benxiang_list = []
	old_xifa = {}
	_temp_loadout.clear()
	_windup = {}


## 开始换脸前摇。返回 {ok, reason, code}；闸门通过后扣 1 次次数并进入 1.2 秒前摇。
func begin_face_change(enemy_id: String) -> Dictionary:
	if not is_unlocked():
		return {"ok": false, "reason": "无面戏未解锁", "code": "locked"}
	if _windup.get("active", false):
		return {"ok": false, "reason": "换脸前摇进行中", "code": "windup"}
	if changes_left <= 0:
		return {"ok": false, "reason": "本场换脸次数已用完", "code": "no_changes"}
	if not is_performable(enemy_id):
		return {"ok": false, "reason": "目标不可演（performable=0）", "code": "not_performable"}
	var row := face_row_for(enemy_id)
	if not has_config(row):
		return {"ok": false, "reason": "目标无可演招式配置", "code": "no_config"}
	# v1.11 §6.4.3：清明低于 20 不可换脸；每次换脸消耗 10 清明。
	if _gs != null:
		if float(_gs.sanity) < float(_gs.sanity_face_min()):
			return {"ok": false, "reason": "清明不足，无法换脸", "code": "low_sanity"}
		if not bool(_gs.spend_sanity(_gs.sanity_face_cost())):
			return {"ok": false, "reason": "清明不足，无法换脸", "code": "low_sanity"}
	changes_left -= 1
	_windup = {"active": true, "remaining": WINDUP_SEC, "enemy_id": enemy_id}
	return {"ok": true, "reason": "", "code": "ok", "windup": WINDUP_SEC}


## 前摇推进；走完自动结算换脸。delta ≤ 0 不推进。
func tick(delta: float) -> void:
	if delta <= 0.0 or not _windup.get("active", false):
		return
	_windup["remaining"] = float(_windup["remaining"]) - delta
	if float(_windup["remaining"]) <= 0.0:
		_resolve_face_change()


## 打断前摇：返还扣除的次数与清明；返回是否打断了进行中的前摇。
func interrupt_windup(_reason: String = "") -> bool:
	if not _windup.get("active", false):
		return false
	changes_left += 1
	if _gs != null:
		_gs.add_sanity(_gs.sanity_face_cost())
	_windup = {}
	return true


func has_active_windup() -> bool:
	return bool(_windup.get("active", false))


## 结算换脸：抽取固定本相 + 随机戏法，按留存规则写入戏谱。
func _resolve_face_change() -> void:
	var enemy_id := str(_windup.get("enemy_id", ""))
	_windup = {}
	var row := face_row_for(enemy_id)
	if row.is_empty() or not has_config(row):
		return
	# 旧脸留存：本相进旧本相列表；基础模式旧戏法消失，反串模式旧戏法只留最新一张。
	if not current.is_empty():
		var old_bx: Dictionary = {
			"enemy_id": str(current.get("enemy_id", "")),
			"face_id": str(current.get("face_id", "")),
			"face_name": str(current.get("face_name", "")),
			"benxiang": str(current.get("benxiang", "")),
		}
		benxiang_list.append(old_bx)
		while benxiang_list.size() > MAX_OLD_BENXIANG:
			benxiang_list.pop_front()
		if is_fanshuan():
			old_xifa = {
				"enemy_id": str(current.get("enemy_id", "")),
				"face_id": str(current.get("face_id", "")),
				"face_name": str(current.get("face_name", "")),
				"xifa": str(current.get("xifa", "")),
			}
	# 新脸：本相固定取 row；戏法从池内随机抽取（单值池即固定）。
	var pool := _xifa_pool(row)
	var xifa := str(pool[0]) if pool.size() == 1 else str(pool[_rng.randi_range(0, pool.size() - 1)])
	current = {
		"enemy_id": enemy_id,
		"face_id": str(row.get("face_id", "")),
		"face_name": str(row.get("face_name", "")),
		"benxiang": str(row.get("benxiang", "")),
		"xifa": xifa,
	}
	_temp_loadout.clear()


# ————————————————————————————— 戏谱与临时位 —————————————————————————————

## 戏谱全部可上阵条目（当前脸本相/戏法 + 旧本相 + 反串旧戏法），供临时位轮换。
func spectrum_entries() -> Array:
	var out: Array = []
	if not current.is_empty():
		out.append(_entry("current_benxiang", str(current.get("face_name", "")), str(current.get("benxiang", "")), current))
		out.append(_entry("current_xifa", str(current.get("face_name", "")), str(current.get("xifa", "")), current))
	for bx in benxiang_list:
		out.append(_entry("old_benxiang", str(bx.get("face_name", "")), str(bx.get("benxiang", "")), bx))
	if is_fanshuan() and not old_xifa.is_empty():
		out.append(_entry("old_xifa", str(old_xifa.get("face_name", "")), str(old_xifa.get("xifa", "")), old_xifa))
	for i in out.size():
		out[i]["key"] = "f%d" % i
	return out


func _entry(kind: String, face_name: String, move: String, src: Dictionary) -> Dictionary:
	return {"kind": kind, "face_name": face_name, "move": move, "src": src}


## 临时上阵位当前条目（slot 0/1/2）；空槽返回空字典。
func temp_loadout() -> Array:
	return _temp_loadout.duplicate()


## 把戏谱条目 key 装入临时位；满员/重复/越界拒绝。返回 {ok, reason, code}。
func equip_temp(slot: int, entry_key: String) -> Dictionary:
	if slot < 0 or slot >= TEMP_SLOT_COUNT:
		return {"ok": false, "reason": "临时位越界", "code": "slot"}
	if entry_key == "":
		return {"ok": false, "reason": "条目为空", "code": "empty"}
	if _temp_loadout.has(entry_key):
		return {"ok": false, "reason": "已在临时位", "code": "dup"}
	# 补齐到 slot 长度（中间空槽填空串）
	while _temp_loadout.size() < slot:
		_temp_loadout.append("")
	if slot < _temp_loadout.size():
		_temp_loadout[slot] = entry_key
	else:
		_temp_loadout.append(entry_key)
	return {"ok": true, "reason": "", "code": "ok"}


func clear_temp() -> void:
	_temp_loadout.clear()


# ————————————————————————————— 持久化 / 容错 —————————————————————————————

func to_dict() -> Dictionary:
	return {
		"stage": stage,
		"changes_left": changes_left,
		"current": current.duplicate(true),
		"benxiang_list": benxiang_list.duplicate(true),
		"old_xifa": old_xifa.duplicate(true),
	}


func from_dict(d: Dictionary) -> void:
	stage = str(d.get("stage", "basic"))
	if stage not in ["basic", "fanshuan"]:
		stage = "basic"
	changes_left = clampi(int(_num(d.get("changes_left", 0))), 0, 999)
	current = _coerce_entry(d.get("current", {}))
	benxiang_list = []
	for v in d.get("benxiang_list", []):
		if v is Dictionary:
			benxiang_list.append(_coerce_entry(v))
	old_xifa = _coerce_entry(d.get("old_xifa", {}))


## 旧档/坏值清洗：丢弃表外脸谱条目，夹取次数与格数。
func sanitize() -> void:
	changes_left = clampi(changes_left, 0, times_for_level(int(_gs_get("level", 1))) + 2)
	if not current.is_empty():
		if str(current.get("benxiang", "")).strip_edges() == "" and str(current.get("xifa", "")).strip_edges() == "":
			current = {}
	var clean_bx: Array = []
	for bx in benxiang_list:
		if str(bx.get("benxiang", "")).strip_edges() != "":
			clean_bx.append(bx)
	benxiang_list = clean_bx.slice(0, MAX_OLD_BENXIANG)
	if not old_xifa.is_empty() and str(old_xifa.get("xifa", "")).strip_edges() == "":
		old_xifa = {}
	_temp_loadout.clear()
	_windup = {}


func _coerce_entry(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	var src := v as Dictionary
	if src.is_empty():
		return {}
	return {
		"enemy_id": str(src.get("enemy_id", "")),
		"face_id": str(src.get("face_id", "")),
		"face_name": str(src.get("face_name", "")),
		"benxiang": str(src.get("benxiang", "")),
		"xifa": str(src.get("xifa", "")),
	}


func _num(v: Variant, fallback: float = 0.0) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback
