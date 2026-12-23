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

# —— 五脸 / 压祟句 / 贴假脸 / 封坛（窗口与帧数抽常量，CSV 可覆盖）——
const FACES: Array[String] = ["joy", "anger", "grief", "fear", "laugh"]  # 喜/怒/哀/惧/笑
const FACE_MOVE: Dictionary = {
	"joy": "pounce", "anger": "stomp", "grief": "wail", "fear": "drone", "laugh": "summon",
}
## 五脸 -> 敌人既有 AI 原语（惧脸设定稿未定，用既有移动原语做可读「惧·退避」，不新增系统/剧情）。
const FACE_AI_ACTION: Dictionary = {
	"joy": "charge", "anger": "slam", "grief": "spin_swipe", "fear": "retreat", "laugh": "summon",
}
const FACE_TELL: Dictionary = {
	"joy": 0.35, "anger": 0.45, "grief": 0.40, "fear": 0.30, "laugh": 0.50,
}
var face_swap_duration: float = 5.0   # 贴假脸方向反转秒数（表5：约 5 秒）
var press_lock_sec: float = 5.0       # 压祟句禁换脸秒数（G1 boss1_no_face_swap_5s）
var slam_warn: float = 2.0            # 三阶段第二个月亮砸地前摇/预警秒数（表5：2 秒）
var tear_presses: int = 3             # 连按撕掉假脸所需按压次数
var face_rotate_interval: float = 4.0  # 五脸自动轮换间隔（秒，CSV 可覆盖）
var face_index: int = 0
var press_lock_remaining: float = 0.0
var sealed: bool = false
var _tear_count: int = 0
var _face_swapped: bool = false
var _face_rotate_timer: float = 0.0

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
			"face_swap_duration":
				face_swap_duration = dt.to_number(val, face_swap_duration)
			"press_lock_sec":
				press_lock_sec = dt.to_number(val, press_lock_sec)
			"slam_warn":
				slam_warn = dt.to_number(val, slam_warn)
			"tear_presses":
				tear_presses = dt.to_int(val, tear_presses)
			"face_rotate_interval":
				face_rotate_interval = dt.to_number(val, face_rotate_interval)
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
	# 压祟句锁倒计时；锁内禁止换脸
	if press_lock_remaining > 0.0:
		press_lock_remaining = maxf(0.0, press_lock_remaining - delta)
	# 五脸自动轮换：间隔到点且未被压祟句锁住才换脸
	if can_face_swap():
		_face_rotate_timer += delta
		if _face_rotate_timer >= face_rotate_interval:
			_face_rotate_timer = 0.0
			rotate_face()
	else:
		_face_rotate_timer = 0.0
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


# ————————————————————————————— 五脸轮换 / 可读招式 —————————————————————————————

func faces() -> Array[String]:
	return FACES.duplicate()


func current_face() -> String:
	return FACES[face_index % FACES.size()]


func face_move(face: String) -> String:
	return str(FACE_MOVE.get(face, ""))


## 某张脸对应的敌人既有 AI 原语（charge/slam/spin_swipe/retreat/summon）。
func face_ai_action(face: String) -> String:
	return str(FACE_AI_ACTION.get(face, ""))


## 当前脸的可读招式名。
func current_move() -> String:
	return face_move(current_face())


## 当前脸对应的敌人既有 AI 原语。
func current_ai_action() -> String:
	return face_ai_action(current_face())


func face_tell(face: String) -> float:
	return float(FACE_TELL.get(face, 0.0))


## 轮换到下一张脸；压祟句锁内不换脸。返回当前脸。
func rotate_face() -> String:
	if can_face_swap():
		face_index = (face_index + 1) % FACES.size()
	return current_face()


# ————————————————————————————— 压祟句 / 贴假脸撕掉 —————————————————————————————

func can_face_swap() -> bool:
	return press_lock_remaining <= 0.0


func apply_press_lock() -> void:
	press_lock_remaining = maxf(0.0, press_lock_sec)


## 连按撕掉假脸；撕满 tear_presses 次返回 true 并复位计数。
func tear_off_press() -> bool:
	_tear_count += 1
	if _tear_count >= tear_presses:
		_tear_count = 0
		_face_swapped = false
		return true
	return false


func is_face_swapped() -> bool:
	return _face_swapped


## 命中贴脸后由管理器标记假脸已贴（与玩家方向反转计时同步）。
func apply_face_swapped() -> void:
	_face_swapped = true


## 封坛收尾阶段标记：封坛成功后由流程分支播最后一砸回酒池封坛台的强制演出（战斗层不演世界事务）。
func seal_stage() -> String:
	return "final_slam" if sealed else ""


# ————————————————————————————— 封坛伤害策略（非普通击杀）—————————————————————————————

## 返回 {damage, sealed, blocked, reason}。前两阶段血条钳在阶段三门口；三阶段封禁条归零即封坛。
func policy_damage(current_hp: int, max_hp: int, amount: int) -> Dictionary:
	if sealed:
		return {"damage": 0, "sealed": true, "blocked": true, "reason": "already_sealed"}
	if phase < 3:
		var floor_hp: int = maxi(1, int(ceil(float(max_hp) * phase3_pct / 100.0)))
		if current_hp <= floor_hp:
			return {"damage": 0, "sealed": false, "blocked": true, "reason": "hp_floor"}
		return {"damage": mini(maxi(1, amount), current_hp - floor_hp), "sealed": false, "blocked": false, "reason": ""}
	var seal_dmg: int = mini(maxi(1, amount), current_hp)
	if current_hp > 0 and seal_dmg >= current_hp:
		sealed = true
		return {"damage": seal_dmg, "sealed": true, "blocked": false, "reason": ""}
	return {"damage": seal_dmg, "sealed": false, "blocked": seal_dmg <= 0, "reason": ""}


func is_sealed() -> bool:
	return sealed


func to_dict() -> Dictionary:
	return {
		"phase": phase, "pending_heal": _pending_heal, "face_index": face_index,
		"press_lock_remaining": press_lock_remaining, "sealed": sealed,
		"_tear_count": _tear_count, "_face_swapped": _face_swapped,
	}


func from_dict(d: Dictionary) -> void:
	phase = clampi(int(d.get("phase", 1)), 1, 3)
	_pending_heal = int(d.get("pending_heal", 0))
	face_index = clampi(int(d.get("face_index", 0)), 0, FACES.size() - 1)
	press_lock_remaining = maxf(0.0, float(d.get("press_lock_remaining", 0.0)))
	sealed = bool(d.get("sealed", false))
	_tear_count = int(d.get("_tear_count", 0))
	_face_swapped = bool(d.get("_face_swapped", false))
