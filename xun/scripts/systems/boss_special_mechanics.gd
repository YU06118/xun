## BossSpecialMechanics 主线关底 Boss 专属机制控制器（b7 梦外大将 / b8 上一世的自己）
## 口径依据：v1.3 §4.7 行 1000–1004、Boss 规则锁 2824；§4.8 行 1075–1079、规则锁 2843。
## 数据驱动：阶段阈值读 bosses.csv，机制参数读 boss_special_mech.csv；控制器只跑状态机与回执，
## 不直接改战斗数值。待落地刀路 / 斥候由 BattleManager 取出落地（drain_* 回执）。
## 首版简化：b8 四残酿能力全开为占位池；封坛后天门问答只写事件标记，过场接 M6 剧情。

extends RefCounted
class_name BossSpecialMechanics

const B7_ID := "b7"
const B8_ID := "b8"
## 基础四派（b8 二阶段轮换池）
const BASE_SECTS: Array[String] = ["jianxiu", "jiuxiu", "tixiu", "pangmen"]

var boss_id: String = ""
var chapter: int = 7
var _dt: Node = null
var _mech: Dictionary = {}

## 阶段 1/2/3（按血量百分比推，阈值读 bosses.csv）
var phase: int = 1
var phase2_pct: float = 66.0
var phase3_pct: float = 33.0

# —— b7 梦外大将 ——
var footholds: int = 6            # 二阶段剩余落脚点
var grabbed_points: int = 0      # 三阶段已抢回落脚点次数
var scout_kills: int = 0         # 已清斥候数
var eye_core_hp: int = 3         # 眼形核心剩余层数
var eye_core_broken: bool = false
var rift_drag_disabled: float = 0.0   # 压祟句：禁撕隙剩余秒数
var _blade_timer: float = 0.0
var _rift_timer: float = 0.0
var _pending_blades: Array = []   # 待落地刀路 {pos, dir, width, reach}
var _pending_scouts: Array = []   # 待落地斥候 enemy id

# —— b8 上一世的自己 ——
var mirror_enabled: bool = true
var mirrored_sect: String = ""
var mirrored_skills: Array = []
var current_swapped_sect: String = ""
var open_wines: Array = []
var volley_index: int = 0
var volley_disarmed: int = 0
var mirror_lock: float = 0.0       # 压祟句：禁复制流派/残酿剩余秒数
var gate_question_pending: bool = false
var _swap_timer: float = 0.0
var _shrink_timer: float = 0.0
var _volley_timer: float = 0.0
var _shrink_stage: int = 0
var _snapshot: Dictionary = {}


func _init(data_tables: Node = null) -> void:
	_dt = data_tables


## 按 boss_id 装载 bosses.csv 阈值与 boss_special_mech.csv 参数；缺表走兜底默认值。
func configure(id: String, data_tables: Node = null) -> void:
	boss_id = id
	if data_tables != null:
		_dt = data_tables
	_mech.clear()
	phase = 1
	phase2_pct = 66.0
	phase3_pct = 33.0
	chapter = 7 if is_b7() else 8
	# bosses.csv 阶段阈值 / 章节
	var boss_row: Dictionary = {}
	if _dt != null and _dt.has_table("bosses"):
		boss_row = _dt.get_row("bosses", boss_id, "id")
	if not boss_row.is_empty():
		chapter = _dt.to_int(boss_row.get("chapter", chapter), chapter)
		phase2_pct = _dt.to_number(boss_row.get("phase2_hp", 66.0), 66.0)
		phase3_pct = _dt.to_number(boss_row.get("phase3_hp", 33.0), 33.0)
	# 机制参数
	if _dt != null and _dt.has_table("boss_special_mech"):
		for r in _dt.get_table("boss_special_mech"):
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
	# 状态初值（读 CSV 兜底）
	footholds = int(mech_param("foothold_init", "value", 6))
	eye_core_hp = int(mech_param("eye_core_hp", "value", 3))
	volley_index = 0
	volley_disarmed = 0
	grabbed_points = 0
	scout_kills = 0
	eye_core_broken = false
	rift_drag_disabled = 0.0
	mirror_lock = 0.0
	gate_question_pending = false
	_pending_blades.clear()
	_pending_scouts.clear()
	_blade_timer = 0.0
	_rift_timer = 0.0
	_swap_timer = 0.0
	_shrink_timer = 0.0
	_volley_timer = 0.0
	_shrink_stage = 0
	_snapshot = {}
	mirror_enabled = true
	mirrored_sect = ""
	mirrored_skills = []
	current_swapped_sect = ""
	open_wines = []


## 取机制参数；CSV 缺键返回 fallback。
func mech_param(mechanic: String, key: String, fallback: Variant) -> Variant:
	var m: Dictionary = _mech.get(mechanic, {})
	if m.is_empty():
		return fallback
	return m.get(key, fallback)


func is_b7() -> bool:
	return boss_id == B7_ID


func is_b8() -> bool:
	return boss_id == B8_ID


## 每帧推进。hp_pct 为当前血量百分比 0–100；snapshot = {sect, skills: Array, wines: Array}。
func tick(delta: float, hp_pct: float, snapshot: Dictionary = {}) -> void:
	if delta <= 0.0:
		return
	if not snapshot.is_empty():
		_snapshot = snapshot
	_update_phase(hp_pct)
	if rift_drag_disabled > 0.0:
		rift_drag_disabled = maxf(0.0, rift_drag_disabled - delta)
	if mirror_lock > 0.0:
		mirror_lock = maxf(0.0, mirror_lock - delta)
	if is_b7():
		_tick_b7(delta)
	elif is_b8():
		_tick_b8(delta)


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
		# 直线几何刀路周期放出
		_blade_timer -= delta
		if _blade_timer <= 0.0:
			_blade_timer = float(mech_param("blade_path_cycle", "value", 3.0))
			_spawn_blade()
	elif phase == 2:
		# 撕隙放斥候 + 拉走落脚点；压祟句期间禁撕隙
		_rift_timer -= delta
		if _rift_timer <= 0.0:
			_rift_timer = float(mech_param("rift_drag_cycle", "value", 6.0))
			if can_rift_drag():
				_drag_foothold()
			# 被禁期间不额外推进，等待压祟句结束后下一拍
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
		_pending_scouts.append("mengwai_chihou")


## 压祟句：5 秒内不能撕隙拉走落脚点。
func can_rift_drag() -> bool:
	return rift_drag_disabled <= 0.0


## 斥候被击杀回执（战斗层在普通召唤物死亡时调用）。
func notify_scout_killed() -> void:
	scout_kills += 1


## 三阶段抢回落脚点（玩家本派大招落在落脚点上时调用）。返回是否已抢满、核心暴露。
func grab_point() -> bool:
	if phase != 3:
		return false
	var need: int = int(mech_param("required_grabs", "value", 3))
	grabbed_points = mini(need, grabbed_points + 1)
	return core_exposed()


## 眼形核心是否已暴露（抢满 3 次落脚点）。
func core_exposed() -> bool:
	var need: int = int(mech_param("required_grabs", "value", 3))
	return grabbed_points >= need


## 打碎一层眼形核心；核心未暴露时无效。返回核心是否已破碎。
func damage_eye_core() -> bool:
	if eye_core_broken or not core_exposed():
		return false
	eye_core_hp = maxi(0, eye_core_hp - 1)
	if eye_core_hp <= 0:
		eye_core_broken = true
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


# ————————————————————————————— b8 上一世的自己 —————————————————————————————

func _tick_b8(delta: float) -> void:
	if phase == 1:
		# 镜像玩家流派与已装备技能；压祟句期间禁止复制
		if mirror_allowed():
			mirrored_sect = str(_snapshot.get("sect", ""))
			mirrored_skills = (_snapshot.get("skills", []) as Array).duplicate()
			mirror_enabled = mirrored_sect != ""
		else:
			mirror_enabled = false
	elif phase == 2:
		# 四流派轮换
		_swap_timer -= delta
		if _swap_timer <= 0.0:
			_swap_timer = float(mech_param("sect_swap_cycle", "value", 8.0))
			_rotate_sect()
		# 四种残酿能力全开（占位池，随轮换刷新）
		var wine_count: int = int(mech_param("open_wine_count", "value", 4))
		if open_wines.size() != wine_count:
			open_wines = _residual_wine_pool().slice(0, wine_count)
		# 场地缩圈（仅记录阶段计数，表现层读 shrink_stage）
		_shrink_timer -= delta
		if _shrink_timer <= 0.0:
			_shrink_timer = float(mech_param("arena_shrink_cycle", "value", 10.0))
			_shrink_stage = mini(4, _shrink_stage + 1)

	elif phase == 3:
		# 十六式轮番轰下
		_volley_timer -= delta
		var total: int = int(mech_param("volley_total", "value", 16))
		if _volley_timer <= 0.0 and volley_index < total:
			_volley_timer = float(mech_param("volley_interval", "value", 1.6))
			volley_index = mini(total, volley_index + 1)


func _rotate_sect() -> void:
	if BASE_SECTS.is_empty():
		return
	var idx: int = BASE_SECTS.find(current_swapped_sect)
	idx = (idx + 1) % BASE_SECTS.size()
	current_swapped_sect = BASE_SECTS[idx]


func _residual_wine_pool() -> Array:
	# 四种残酿能力占位池（山鬼酿 / 问天酿等章节残酿 id 由 ghosts.wine_id 体系管理）
	return ["shan_gui_niang", "wen_tian_niang", "bu_gui_niang", "he_deng_niang"]


## 压祟句期间禁止复制流派与残酿。
func mirror_allowed() -> bool:
	return mirror_lock <= 0.0


## 玩家拆掉一式大招回执。
func notify_volley_disarmed() -> void:
	volley_disarmed += 1


## 压祟句生效：b7 禁撕隙 / b8 禁复制，时长秒数读 CSV。
func apply_press_lock() -> void:
	var sec: float = float(mech_param("press_lock_sec", "value", 5.0))
	if is_b7():
		rift_drag_disabled = sec
	elif is_b8():
		mirror_lock = sec


## 战斗结束回执：b8 封坛后挂天门问答占位钩子。
func notify_boss_defeated() -> void:
	if is_b8():
		gate_question_pending = true


## 场地缩圈阶段（0–4），表现层可读。
func shrink_stage() -> int:
	return _shrink_stage


# ————————————————————————————— 存档往返 / 容错 —————————————————————————————

func to_dict() -> Dictionary:
	return {
		"boss_id": boss_id, "phase": phase,
		"footholds": footholds, "grabbed_points": grabbed_points,
		"scout_kills": scout_kills, "eye_core_hp": eye_core_hp,
		"eye_core_broken": eye_core_broken, "rift_drag_disabled": rift_drag_disabled,
		"mirror_enabled": mirror_enabled, "mirrored_sect": mirrored_sect,
		"mirrored_skills": mirrored_skills.duplicate(), "current_swapped_sect": current_swapped_sect,
		"open_wines": open_wines.duplicate(), "volley_index": volley_index,
		"volley_disarmed": volley_disarmed, "mirror_lock": mirror_lock,
		"gate_question_pending": gate_question_pending, "_shrink_stage": _shrink_stage,
	}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	footholds = _safe_int(d.get("footholds", footholds), footholds)
	grabbed_points = _safe_int(d.get("grabbed_points", grabbed_points), grabbed_points)
	scout_kills = _safe_int(d.get("scout_kills", scout_kills), scout_kills)
	eye_core_hp = _safe_int(d.get("eye_core_hp", eye_core_hp), eye_core_hp)
	eye_core_broken = bool(d.get("eye_core_broken", eye_core_broken))
	rift_drag_disabled = _safe_float(d.get("rift_drag_disabled", 0.0), 0.0)
	mirror_enabled = bool(d.get("mirror_enabled", mirror_enabled))
	mirrored_sect = str(d.get("mirrored_sect", mirrored_sect))
	var ms: Variant = d.get("mirrored_skills", [])
	mirrored_skills = ms.duplicate() if ms is Array else []
	current_swapped_sect = str(d.get("current_swapped_sect", current_swapped_sect))
	var ow: Variant = d.get("open_wines", [])
	open_wines = ow.duplicate() if ow is Array else []
	volley_index = _safe_int(d.get("volley_index", volley_index), volley_index)
	volley_disarmed = _safe_int(d.get("volley_disarmed", volley_disarmed), volley_disarmed)
	mirror_lock = _safe_float(d.get("mirror_lock", 0.0), 0.0)
	gate_question_pending = bool(d.get("gate_question_pending", false))
	_shrink_stage = _safe_int(d.get("_shrink_stage", 0), 0)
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
