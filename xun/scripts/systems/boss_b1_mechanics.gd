## b1 千面假人专属三阶段机制控制器（RefCounted，无 class_name）。
## 招式池按阶段递进（参数读 boss_special_mech.csv，阶段阈值读 bosses.csv）：
##   一阶段：swipe（近身挥击）；
##   二阶段：swipe + spin_swipe（轮转双臂扫击），周期献脸小假人（击破后 Boss 回血）；
##   三阶段：swipe + spin_swipe + slam（第二个月亮砸地 AoE），本体攻击/攻速强化。
## 与 b7/b8/b7h 控制器同构：configure(id, DataTables) → tick(delta, hp_pct) → drain_*()。
extends RefCounted

var phase: int = 1
var phase2_pct: float = 66.0
var phase3_pct: float = 33.0
var moves: Dictionary = {}          # phase(int) -> Array[String]
var summon_id: String = "m1_1"
var summon_interval: float = 6.0
var face_heal: int = 260
var slam_interval: float = 5.0
var slam_damage: int = 180
var slam_radius: float = 320.0
var enrage: float = 1.2

var _summon_timer: float = 0.0
var _slam_timer: float = 0.0
var _pending_summons: Array[String] = []
var _pending_slams: Array[Dictionary] = []
var _pending_heal: int = 0


func configure(id: String, dt) -> void:
	var boss_row: Dictionary = dt.get_row("bosses", id, "id")
	phase2_pct = dt.to_number(boss_row.get("phase2_hp", 66.0), 66.0)
	phase3_pct = dt.to_number(boss_row.get("phase3_hp", 33.0), 33.0)
	for row in dt.get_table("boss_special_mech"):
		if str(row.get("boss_id", "")) != id:
			continue
		var ph: int = dt.to_int(row.get("phase", 1), 1)
		var mech: String = str(row.get("mechanic", ""))
		var val: Variant = row.get("value", "")
		match mech:
			"move_pool":
				moves[ph] = _split_list(str(val))
			"summon_id":
				summon_id = str(val)
			"summon_interval":
				summon_interval = dt.to_number(val, summon_interval)
			"face_heal":
				face_heal = dt.to_int(val, face_heal)
			"slam_interval":
				slam_interval = dt.to_number(val, slam_interval)
			"slam_damage":
				slam_damage = dt.to_int(val, slam_damage)
			"slam_radius":
				slam_radius = dt.to_number(val, slam_radius)
			"enrage":
				enrage = dt.to_number(val, enrage)
	# 兜底：表缺失时的最小递进招式池
	if moves.is_empty():
		moves[1] = ["swipe"]
		moves[2] = ["swipe", "spin_swipe"]
		moves[3] = ["swipe", "spin_swipe", "slam"]


func _split_list(v: String) -> Array[String]:
	var out: Array[String] = []
	for part in v.split(";", true):
		var t: String = part.strip_edges()
		if t != "":
			out.append(t)
	return out


func tick(delta: float, hp_pct: float) -> void:
	# 阶段判定（与 b7 同口径：血量回升可落回低阶段）
	if hp_pct <= phase3_pct:
		phase = 3
	elif hp_pct <= phase2_pct:
		phase = 2
	else:
		phase = 1
	# 二阶段起：周期召唤献脸假人
	if phase >= 2 and summon_id != "":
		_summon_timer += delta
		if _summon_timer >= summon_interval:
			_summon_timer = 0.0
			_pending_summons.append(summon_id)
	# 三阶段：周期砸地
	if phase >= 3:
		_slam_timer += delta
		if _slam_timer >= slam_interval:
			_slam_timer = 0.0
			_pending_slams.append({"radius": slam_radius, "damage": slam_damage})


## 当前阶段可用招式集合（供 AI / 测试核对）。
func phase_moves() -> Array[String]:
	var arr: Array[String] = moves.get(phase, [])
	return arr.duplicate()


func drain_summons() -> Array[String]:
	var out: Array[String] = _pending_summons.duplicate()
	_pending_summons.clear()
	return out


func drain_slams() -> Array[Dictionary]:
	var out: Array[Dictionary] = _pending_slams.duplicate()
	_pending_slams.clear()
	return out


## 献脸假人被击破：Boss 回血。
func notify_summon_killed() -> void:
	_pending_heal += face_heal


func drain_heal() -> int:
	var h: int = _pending_heal
	_pending_heal = 0
	return h


## 三阶段狂暴：本体攻击倍率；攻速按倍率折算冷却。
func attack_mult() -> float:
	return enrage if phase >= 3 else 1.0


func attack_cooldown_mult() -> float:
	return 1.0 / attack_mult()


func to_dict() -> Dictionary:
	return {"phase": phase, "pending_heal": _pending_heal}


func from_dict(d: Dictionary) -> void:
	phase = clampi(int(d.get("phase", 1)), 1, 3)
	_pending_heal = int(d.get("pending_heal", 0))
