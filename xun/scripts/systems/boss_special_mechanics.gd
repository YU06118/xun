## BossSpecialMechanics 第 7 章主祟 Boss「梦外大将」专属三阶段机制控制器
## 口径依据：v1.12 §4.7（801 行起）、§4.11 第 7 章行、§G.7 Boss 规则锁（2593 行）。
## 数据驱动：阶段阈值读 bosses.csv b7 行（66/33）；机制参数读 boss_b7_mech.csv；
## 控制器只跑状态机与回执，不直接改战斗公式。刀路 / 斥候由 BattleManager 经 drain_* 回执落地。
## 三阶段：显形（100–66）直线几何刀路；定则（66–33）撕隙放斥候、拉走落脚点；
## 封坛（33–0）抢落 3 次落脚点后暴露胸口感官核心，打碎核心即封坛成功（封禁条归零，非击杀）。

extends RefCounted
class_name BossSpecialMechanics

const B7_ID := "b7"
## 二阶段斥候召唤物 id（monsters 表缺行时战斗层走占位模板，见 QA 待确认）
const SCOUT_ID := "mengwai_chihou"

var boss_id: String = ""
var chapter: int = 7
var _dt: Node = null
var _mech: Dictionary = {}

## 阶段 1/2/3（按血量百分比推，阈值读 bosses.csv）
var phase: int = 1
var phase2_pct: float = 66.0
var phase3_pct: float = 33.0

# 二阶段：剩余落脚点 / 已清斥候数
var footholds: int = 6
var scout_kills: int = 0
# 三阶段：已抢回落脚点次数 / 眼形核心层数 / 是否已破碎封坛
var grabbed_points: int = 0
var eye_core_hp: int = 3
var eye_core_broken: bool = false
var sealed: bool = false
## 压祟句：禁撕隙剩余秒数
var rift_drag_disabled: float = 0.0

var _blade_timer: float = 0.0
var _rift_timer: float = 0.0
var _pending_blades: Array = []   # 待落地刀路 {pos, dir, width, reach}
var _pending_scouts: Array = []  # 待落地斥候 enemy id


func _init(data_tables: Node = null) -> void:
	_dt = data_tables


## 按 boss_id 装载 bosses.csv 阈值与 boss_b7_mech.csv 参数；缺表走兜底默认值。
func configure(id: String, data_tables: Node = null) -> void:
	boss_id = id
	if data_tables != null:
		_dt = data_tables
	_mech.clear()
	phase = 1
	phase2_pct = 66.0
	phase3_pct = 33.0
	chapter = 7
	var boss_row: Dictionary = {}
	if _dt != null and _dt.has_table("bosses"):
		boss_row = _dt.get_row("bosses", boss_id, "id")
	if not boss_row.is_empty():
		chapter = _dt.to_int(boss_row.get("chapter", chapter), chapter)
		phase2_pct = _dt.to_number(boss_row.get("phase2_hp", 66.0), 66.0)
		phase3_pct = _dt.to_number(boss_row.get("phase3_hp", 33.0), 33.0)
	if _dt != null and _dt.has_table("boss_b7_mech"):
		for r in _dt.get_table("boss_b7_mech"):
			if str(r.get("boss_id", "")) != boss_id:
				continue
			var m: String = str(r.get("mechanic", ""))
			if m == "":
				continue
			_mech[m] = {
				"value": _dt.to_number(r.get("value", 0.0), 0.0),
				"unit": str(r.get("unit", "")),
				"desc": str(r.get("desc", "")),
			}
	footholds = int(mech_param("foothold_init", "value", 6))
	eye_core_hp = int(mech_param("eye_core_hp", "value", 3))
	grabbed_points = 0
	scout_kills = 0
	eye_core_broken = false
	sealed = false
	rift_drag_disabled = 0.0
	_pending_blades.clear()
	_pending_scouts.clear()
	_blade_timer = float(mech_param("blade_path_cycle", "value", 3.0))
	_rift_timer = float(mech_param("rift_drag_cycle", "value", 6.0))


## 取机制参数；CSV 缺键返回 fallback。
func mech_param(mechanic: String, key: String, fallback: Variant) -> Variant:
	var m: Dictionary = _mech.get(mechanic, {})
	if m.is_empty():
		return fallback
	return m.get(key, fallback)


func is_b7() -> bool:
	return boss_id == B7_ID


## 封坛是否成功（眼形核心破碎）。
func is_sealed() -> bool:
	return sealed


## 每帧推进。hp_pct 为当前血量百分比 0–100。
func tick(delta: float, hp_pct: float) -> void:
	if delta <= 0.0:
		return
	_update_phase(hp_pct)
	if rift_drag_disabled > 0.0:
		rift_drag_disabled = maxf(0.0, rift_drag_disabled - delta)
	_tick_b7(delta)


func _update_phase(hp_pct: float) -> void:
	if hp_pct <= phase3_pct:
		phase = 3
	elif hp_pct <= phase2_pct:
		phase = 2
	else:
		phase = 1


# ————————————————————————————— b7 梦外大将 —————————————————————————————

func _tick_b7(delta: float) -> void:
	if phase == 1:
		# 显形：直线几何刀路周期放出
		_blade_timer -= delta
		if _blade_timer <= 0.0:
			_blade_timer = float(mech_param("blade_path_cycle", "value", 3.0))
			_spawn_blade()
	elif phase == 2:
		# 定则：撕隙放斥候 + 拉走落脚点；压祟句期间禁撕隙
		_rift_timer -= delta
		if _rift_timer <= 0.0:
			_rift_timer = float(mech_param("rift_drag_cycle", "value", 6.0))
			if can_rift_drag():
				_drag_foothold()
	# 三阶段：抢点与眼形核心由玩家大招 / 拆招回执推进，无自动周期


func _spawn_blade() -> void:
	var reach: float = float(mech_param("blade_reach", "value", 1600.0))
	var width: float = float(mech_param("blade_width", "value", 46.0))
	# 刀路从 Boss 一侧横向贯穿；方向由战斗层按 Boss→玩家校正，这里给占位方向
	_pending_blades.append({
		"pos": Vector2(0.0, 450.0),
		"dir": Vector2.RIGHT,
		"width": width,
		"reach": reach,
	})


func _drag_foothold() -> void:
	var min_floor: int = int(mech_param("foothold_min", "value", 2))
	footholds = maxi(min_floor, footholds - 1)
	var n: int = int(mech_param("scout_per_rift", "value", 1))
	for _i in range(n):
		_pending_scouts.append(SCOUT_ID)


## 压祟句：5 秒内不能撕隙拉走落脚点。
func can_rift_drag() -> bool:
	return rift_drag_disabled <= 0.0


## 斥候被击杀回执（战斗层在召唤物死亡时调用）。
func notify_scout_killed() -> void:
	scout_kills += 1


## 三阶段抢回落脚点回执。valid=false（非大招三 / 客座第 5 章大招或职业机制）不计次数。
## 返回抢满后核心是否暴露。
func grab_point(valid: bool = true) -> bool:
	if phase != 3:
		return false
	if not valid:
		return false
	var need: int = int(mech_param("required_grabs", "value", 3))
	grabbed_points = mini(need, grabbed_points + 1)
	return core_exposed()


## 眼形核心是否已暴露（抢满 3 次落脚点）。
func core_exposed() -> bool:
	var need: int = int(mech_param("required_grabs", "value", 3))
	return grabbed_points >= need


## 打碎一层眼形核心；核心未暴露时无效。返回核心是否已破碎（破碎即封坛成功）。
func damage_eye_core() -> bool:
	if eye_core_broken or not core_exposed():
		return false
	eye_core_hp = maxi(0, eye_core_hp - 1)
	if eye_core_hp <= 0:
		eye_core_broken = true
		sealed = true
	return eye_core_broken


## 刀路命中判定：点是否落在某道刀路的矩形条带内（侧移出宽度即闪避）。
func blade_hit_test(blade: Dictionary, point: Vector2) -> bool:
	var pos: Vector2 = blade.get("pos", Vector2.ZERO)
	var dir: Vector2 = (blade.get("dir", Vector2.RIGHT) as Vector2).normalized()
	var width: float = float(blade.get("width", 46.0))
	var reach: float = float(blade.get("reach", 1600.0))
	var rel: Vector2 = point - pos
	var along: float = rel.dot(dir)
	if along < 0.0 or along > reach:
		return false
	var perp: float = absf(rel.dot(Vector2(-dir.y, dir.x)))
	return perp <= width * 0.5


## 取出待落地刀路（战斗层调用）；返回副本并清空。
func drain_blades() -> Array:
	var out := _pending_blades.duplicate()
	_pending_blades.clear()
	return out


## 取出待落地斥候（战斗层调用）；返回副本并清空。
func drain_scouts() -> Array:
	var out := _pending_scouts.duplicate()
	_pending_scouts.clear()
	return out


## 压祟句生效：b7 禁撕隙拉落脚点，时长秒数读 CSV。
func apply_press_lock() -> void:
	var sec: float = float(mech_param("press_lock_sec", "value", 5.0))
	rift_drag_disabled = sec


## 战斗结束回执（占位：b7 封坛后由 Main 走封档链路，控制器不挂后续剧情钩子）。
func notify_boss_defeated() -> void:
	pass


# ————————————————————————————— 存档往返 / 容错 —————————————————————————————

func to_dict() -> Dictionary:
	return {
		"boss_id": boss_id, "phase": phase,
		"footholds": footholds, "grabbed_points": grabbed_points,
		"scout_kills": scout_kills, "eye_core_hp": eye_core_hp,
		"eye_core_broken": eye_core_broken, "sealed": sealed,
		"rift_drag_disabled": rift_drag_disabled,
		"phase2_pct": phase2_pct, "phase3_pct": phase3_pct,
	}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	footholds = _safe_int(d.get("footholds", footholds), footholds)
	grabbed_points = _safe_int(d.get("grabbed_points", grabbed_points), grabbed_points)
	scout_kills = _safe_int(d.get("scout_kills", scout_kills), scout_kills)
	eye_core_hp = _safe_int(d.get("eye_core_hp", eye_core_hp), eye_core_hp)
	eye_core_broken = bool(d.get("eye_core_broken", eye_core_broken))
	sealed = bool(d.get("sealed", sealed))
	rift_drag_disabled = _safe_float(d.get("rift_drag_disabled", 0.0), 0.0)
	phase2_pct = _safe_float(d.get("phase2_pct", phase2_pct), phase2_pct)
	phase3_pct = _safe_float(d.get("phase3_pct", phase3_pct), phase3_pct)
	if d.has("phase"):
		phase = clampi(_safe_int(d.get("phase", phase), phase), 1, 3)


func _safe_int(v: Variant, fallback: int) -> int:
	if v is int:
		return v
	if v is float:
		return int(v)
	if v is String and (v as String).is_valid_int():
		return int(v)
	return fallback


func _safe_float(v: Variant, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback
