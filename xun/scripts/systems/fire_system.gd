## FireSystem 司烬客·吞火戏强化线（E2：吞火戏 / 吞火戏·回炉）
## 口径依据：设定稿「司烬客：吞火戏强化线」83–108；任务书 §4 E2。
## 仅噬火（杀伐）侧重解锁；不占常规主动技能位；收烬只对 burnable=1 敌人生效；
## 火相固定（爆/灼/破/噬）、杀式随机（火雨/火环/火链/火柱）；烬谱 6 格（当前烬 2 + 旧火相最多 4），
## 回炉 8 格；开炉 1.2 秒前摇、代价 1 层火粮，可打断返还；脱战 10 秒或结算清空。
## 回炉：开炉后打断或击杀目标返还 1 层火粮，每场前 2 次生效。
## 数据读 fire_phases.csv / fire_strikes.csv / monsters.csv，脚本不写死条目。
## 【待定】火粮上限：计划书 6.4.2 口径基础 5 层、噬火 7 层；侧重选择 UI 未实装，
## 首版默认 5 层上限，噬火 7 层待哲确认后随侧重开关落地。

extends RefCounted
class_name FireSystem

## 前摇秒数（设定稿 95）
const WINDUP_SEC: float = 1.2
## 临时上阵位数（同无面戏，设定稿 93/235）
const TEMP_SLOT_COUNT: int = 3
## 烬谱格数 / 回炉格数
const BASIC_SLOTS: int = 6
const HUILU_SLOTS: int = 8
## 旧火相留存上限
const MAX_OLD_PHASE: int = 4
## 火粮基础上限【待定：噬火侧重 7 层】
const GRAIN_CAP: int = 5
## 噬火侧重火粮上限（v1.11 §6.4.2：火粮上限 5→7）
const GRAIN_CAP_SHIHUO: int = 7
## 合法侧重：暖烬（治疗）/ 烬域（控制）/ 噬火（杀伐）
const VALID_FOCUS: Array = ["nuanjin", "jinyu", "shihuo"]
## 回炉每场返还次数上限（设定稿 106）
const HUILU_REFUND_CAP: int = 2
## 等级次数档：[等级下限, 次数]（设定稿 94）
const LEVEL_TIERS: Array = [[10, 1], [20, 2], [30, 3], [40, 4], [50, 5]]

var _gs: Node = null
var _dt: Node = null
var _rng: RandomNumberGenerator = null

## —— 持久态 ——
var stage: String = "basic"            # basic / huilu
var focus: String = ""                # 侧重：shihuo=噬火（杀伐）；其余侧重不获得吞火戏
var grains: int = 0
var changes_left: int = 0
var current: Dictionary = {}          # 当前烬 {phase_id, phase_name, strike_id, strike_name, phase_mult, strike_mult}
var phase_list: Array = []             # 旧火相列表（上限 MAX_OLD_PHASE）
var huilu_refunds_left: int = 0

## —— 战斗内临时态 ——
var _temp_loadout: Array = []
var _windup: Dictionary = {}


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

## 解锁：司烬客 + 噬火侧重。侧重选择 UI 未实装前由测试/外部直接 set_focus。
func is_unlocked() -> bool:
	return str(_gs_get("sect", "")) == "sijinke" and focus == "shihuo"


func set_focus(f: String) -> void:
	focus = f if VALID_FOCUS.has(f) else ""
	# 切换侧重后超出新上限的火粮立即夹到新上限（不返还、不保留超额）。
	grains = clampi(grains, 0, grain_cap())


func is_huilu() -> bool:
	return stage == "huilu"


func max_slots() -> int:
	return HUILU_SLOTS if is_huilu() else BASIC_SLOTS


func temp_slot_count() -> int:
	return TEMP_SLOT_COUNT


func grain_cap() -> int:
	return GRAIN_CAP_SHIHUO if focus == "shihuo" else GRAIN_CAP


func times_for_level(level: int) -> int:
	var lv := maxi(0, level)
	var times := 0
	for tier in LEVEL_TIERS:
		if lv >= int(tier[0]):
			times = int(tier[1])
	return times


## 可燃判定：monsters.csv 的 burnable 标记（设定稿 90）。
func is_burnable(enemy_id: String) -> bool:
	var row := _monster_row(enemy_id)
	if row.is_empty():
		return false
	return int(row.get("burnable", 0)) == 1


func _monster_row(enemy_id: String) -> Dictionary:
	if _dt == null or enemy_id == "":
		return {}
	return _dt.find_row("monsters", "id", enemy_id)


func phase_row_for(enemy_id: String) -> Dictionary:
	if _dt == null or enemy_id == "":
		return {}
	for r in _dt.get_table("fire_phases"):
		if str(r.get("enemy_id", "")) == enemy_id:
			return r
	return {}


func _strike_rows() -> Array:
	if _dt == null:
		return []
	return _dt.get_table("fire_strikes")


# ————————————————————————————— 收烬 —————————————————————————————

## 击杀可燃敌人后收烬：1 个固定火相（按敌人 id 命中 fire_phases.csv）+ 1 个随机杀式。
## 不可燃返回 {ok:false, code:not_burnable}；缺火相配置返回 no_phase。
func collect_ember(enemy_id: String) -> Dictionary:
	if not is_burnable(enemy_id):
		return {"ok": false, "reason": "目标不可收烬（burnable=0）", "code": "not_burnable"}
	var phase := phase_row_for(enemy_id)
	if phase.is_empty():
		return {"ok": false, "reason": "敌人无固定火相配置", "code": "no_phase"}
	var strikes := _strike_rows()
	if strikes.is_empty():
		return {"ok": false, "reason": "杀式池为空", "code": "no_strike"}
	var strike: Dictionary = strikes[_rng.randi_range(0, strikes.size() - 1)]
	# 旧烬留存：上一个火相进旧火相列表（回炉同口径），杀式不保留旧值。
	if not current.is_empty():
		phase_list.append({
			"phase_id": str(current.get("phase_id", "")),
			"phase_name": str(current.get("phase_name", "")),
			"phase_mult": float(current.get("phase_mult", 1.0)),
		})
		while phase_list.size() > MAX_OLD_PHASE:
			phase_list.pop_front()
	current = {
		"phase_id": str(phase.get("id", "")),
		"phase_name": str(phase.get("name", "")),
		"phase_mult": float(phase.get("mult", 1.0)),
		"strike_id": str(strike.get("id", "")),
		"strike_name": str(strike.get("name", "")),
		"strike_mult": float(strike.get("mult", 1.0)),
	}
	return {"ok": true, "reason": "", "code": "ok", "ember": current.duplicate(true)}


# ————————————————————————————— 开炉 —————————————————————————————

## 每场战斗重置：次数按档位回满，火粮保留脱战口径由外部决定；烬谱/临时位/前摇清空。
func reset_battle() -> void:
	changes_left = times_for_level(int(_gs_get("level", 1)))
	current = {}
	phase_list = []
	_temp_loadout.clear()
	_windup = {}
	huilu_refunds_left = HUILU_REFUND_CAP if is_huilu() else 0


## 开始开炉前摇。闸门：解锁、前摇未在进行、次数有余、火粮 ≥1。
func begin_furnace() -> Dictionary:
	if not is_unlocked():
		return {"ok": false, "reason": "吞火戏未解锁（需噬火侧重）", "code": "locked"}
	if _windup.get("active", false):
		return {"ok": false, "reason": "开炉前摇进行中", "code": "windup"}
	if changes_left <= 0:
		return {"ok": false, "reason": "本场开炉次数已用完", "code": "no_changes"}
	if grains <= 0:
		return {"ok": false, "reason": "火粮不足", "code": "no_grain"}
	grains -= 1
	changes_left -= 1
	_windup = {"active": true, "remaining": WINDUP_SEC}
	return {"ok": true, "reason": "", "code": "ok", "windup": WINDUP_SEC}


func tick(delta: float) -> void:
	if delta <= 0.0 or not _windup.get("active", false):
		return
	_windup["remaining"] = float(_windup["remaining"]) - delta
	if float(_windup["remaining"]) <= 0.0:
		_windup = {}


## 打断前摇：返还 1 层火粮与 1 次次数；返回是否打断了进行中的前摇。
func interrupt_windup(_reason: String = "") -> bool:
	if not _windup.get("active", false):
		return false
	grains = mini(grain_cap(), grains + 1)
	changes_left += 1
	_windup = {}
	return true


func has_active_windup() -> bool:
	return bool(_windup.get("active", false))


## 回炉回执：开炉后打断或击杀目标，返还 1 层火粮，每场前 2 次生效（设定稿 106）。
func notify_target_killed() -> void:
	_huilu_refund()


func notify_interrupt_success() -> void:
	_huilu_refund()


func _huilu_refund() -> void:
	if not is_huilu():
		return
	if huilu_refunds_left <= 0:
		return
	huilu_refunds_left -= 1
	grains = mini(grain_cap(), grains + 1)


# ————————————————————————————— 烬谱与临时位 —————————————————————————————

func spectrum_entries() -> Array:
	var out: Array = []
	if not current.is_empty():
		out.append({"kind": "current_phase", "move": str(current.get("phase_name", "")), "src": current})
		out.append({"kind": "current_strike", "move": str(current.get("strike_name", "")), "src": current})
	for ph in phase_list:
		out.append({"kind": "old_phase", "move": str(ph.get("phase_name", "")), "src": ph})
	for i in out.size():
		out[i]["key"] = "r%d" % i
	return out


func temp_loadout() -> Array:
	return _temp_loadout.duplicate()


func equip_temp(slot: int, entry_key: String) -> Dictionary:
	if slot < 0 or slot >= TEMP_SLOT_COUNT:
		return {"ok": false, "reason": "临时位越界", "code": "slot"}
	if entry_key == "":
		return {"ok": false, "reason": "条目为空", "code": "empty"}
	if _temp_loadout.has(entry_key):
		return {"ok": false, "reason": "已在临时位", "code": "dup"}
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

func add_grain(n: int = 1) -> void:
	grains = clampi(grains + n, 0, grain_cap())


func spend_grain(n: int = 1) -> bool:
	if grains < n:
		return false
	grains -= n
	return true


func to_dict() -> Dictionary:
	return {
		"stage": stage,
		"focus": focus,
		"grains": grains,
		"changes_left": changes_left,
		"current": current.duplicate(true),
		"phase_list": phase_list.duplicate(true),
		"huilu_refunds_left": huilu_refunds_left,
	}


func from_dict(d: Dictionary) -> void:
	stage = str(d.get("stage", "basic"))
	if stage not in ["basic", "huilu"]:
		stage = "basic"
	var focus_raw := str(d.get("focus", ""))
	focus = focus_raw if VALID_FOCUS.has(focus_raw) else ""
	grains = clampi(int(_num(d.get("grains", 0))), 0, grain_cap())
	changes_left = clampi(int(_num(d.get("changes_left", 0))), 0, 999)
	current = _coerce_entry(d.get("current", {}))
	phase_list = []
	for v in d.get("phase_list", []):
		if v is Dictionary:
			phase_list.append(_coerce_phase(v))
	huilu_refunds_left = clampi(int(_num(d.get("huilu_refunds_left", 0))), 0, HUILU_REFUND_CAP)


func sanitize() -> void:
	if not VALID_FOCUS.has(focus):
		focus = ""
	grains = clampi(grains, 0, grain_cap())
	changes_left = clampi(changes_left, 0, times_for_level(int(_gs_get("level", 1))) + 2)
	if not current.is_empty() and str(current.get("phase_id", "")) == "":
		current = {}
	var clean: Array = []
	for ph in phase_list:
		if str(ph.get("phase_id", "")) != "":
			clean.append(ph)
	phase_list = clean.slice(0, MAX_OLD_PHASE)
	_temp_loadout.clear()
	_windup = {}


func _coerce_entry(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	var src := v as Dictionary
	if src.is_empty():
		return {}
	return {
		"phase_id": str(src.get("phase_id", "")),
		"phase_name": str(src.get("phase_name", "")),
		"phase_mult": _num(src.get("phase_mult", 1.0), 1.0),
		"strike_id": str(src.get("strike_id", "")),
		"strike_name": str(src.get("strike_name", "")),
		"strike_mult": _num(src.get("strike_mult", 1.0), 1.0),
	}


func _coerce_phase(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	var src := v as Dictionary
	if src.is_empty():
		return {}
	return {
		"phase_id": str(src.get("phase_id", "")),
		"phase_name": str(src.get("phase_name", "")),
		"phase_mult": _num(src.get("phase_mult", 1.0), 1.0),
	}


func _num(v: Variant, fallback: float = 0.0) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback
