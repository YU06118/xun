## BossB8Mechanics 第八章关底 Boss「问天·天门一目」专属机制控制器（v1.13 口径）
## 口径依据：v1.13 主计划书 §4.8 行 899–906、§3.5.6、§3.5.10、§G.8 行 2617/2619。
## 身份：天路上没被回答的追问与不敢说出口的真话凝成的一只半睁眼，无脸，不借任何人的模样。
## 数据驱动：阶段阈值读 bosses.csv，机制参数读 boss_special_mech.csv；控制器只跑状态机与回执，
## 不直接改战斗数值。召唤物 id 为占位，落地怪物表由内容代理补；掉落表行同此。

extends RefCounted
class_name BossB8Mechanics

const B8_ID := "b8"
## 召唤物占位 id（怪物表补齐后替换）
const SUMMON_PUPPET := "wenxin_kulei"       # 问心傀儡（阶段一假球）
const SUMMON_REMNANT := "jiumeng_canying"   # 旧梦残影（阶段二干扰）
const SUMMON_CLIMBER := "wulian_dengzhe"   # 无脸登者（阶段二干扰）

var boss_id: String = ""
var chapter: int = 8
var _dt: Node = null
var _mech: Dictionary = {}

## 阶段 1/2/3（按血量百分比推，阈值读 bosses.csv）
var phase: int = 1
var phase2_pct: float = 66.0
var phase3_pct: float = 33.0

# —— 阶段一「问名」——
var answer_balls: Array = []        # {id, is_true, hit}
var peeled_layers: int = 0          # 真球剥落的眼睑层（叙事计数）
var gaze_active: bool = false
var gaze_hold_left: float = 0.0
var name_stolen: int = 0            # 收名层数
var _gaze_timer: float = 0.0

# —— 阶段二「涂字」——
var pillars: Array = []             # {id, rewritten, resolved}
var erased_rules: Array = []         # 被涂掉的规则占位 id
var shrink_stage: int = 0
var _erase_timer: float = 0.0

# —— 阶段三「开眼」——
var eyelayers_left: int = 4
var core_exposed: bool = false
var eye_core_broken: bool = false
var sealed: bool = false
var wake_question_active: bool = false
var wake_timer: float = 0.0

# —— 压祟句 / 收尾 ——
var press_lock: float = 0.0          # 5 秒不能涂改规则簿与改写答案
var gate_question_pending: bool = false
var pending_drops: Array = []
var drop_tianmen_tong: bool = false

var _pending_summons: Array = []
var _snapshot: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init(data_tables: Node = null) -> void:
	_dt = data_tables
	_rng.seed = 8


## 按 boss_id 装载 bosses.csv 阈值与 boss_special_mech.csv 参数；缺表走兜底默认值。
func configure(id: String, data_tables: Node = null) -> void:
	boss_id = id
	if data_tables != null:
		_dt = data_tables
	_mech.clear()
	phase = 1
	phase2_pct = 66.0
	phase3_pct = 33.0
	chapter = 8
	var boss_row: Dictionary = {}
	if _dt != null and _dt.has_table("bosses"):
		boss_row = _dt.get_row("bosses", boss_id, "id")
	if not boss_row.is_empty():
		chapter = _dt.to_int(boss_row.get("chapter", chapter), chapter)
		phase2_pct = _dt.to_number(boss_row.get("phase2_hp", 66.0), 66.0)
		phase3_pct = _dt.to_number(boss_row.get("phase3_hp", 33.0), 33.0)
	if _dt != null and _dt.has_table("boss_special_mech"):
		for r in _dt.get_table("boss_special_mech"):
			if str(r.get("boss_id", "")) != boss_id:
				continue
			var m: String = str(r.get("mechanic", ""))
			if m == "":
				continue
			_mech[m] = {
				"value": _dt.to_number(r.get("value", 0.0), 0.0),
				"raw": str(r.get("value", "")),
				"unit": str(r.get("unit", "")),
				"desc": str(r.get("desc", "")),
			}
	_reset_state()
	_enter_phase1()


func _reset_state() -> void:
	answer_balls.clear()
	pillars.clear()
	erased_rules.clear()
	_pending_summons.clear()
	pending_drops.clear()
	peeled_layers = 0
	name_stolen = 0
	gaze_active = false
	gaze_hold_left = 0.0
	_gaze_timer = 0.0
	shrink_stage = 0
	_erase_timer = 0.0
	eyelayers_left = int(mech_param("eyelayer_count", "value", 4))
	core_exposed = false
	eye_core_broken = false
	sealed = false
	wake_question_active = false
	wake_timer = 0.0
	press_lock = 0.0
	gate_question_pending = false
	drop_tianmen_tong = false
	_snapshot = {}


## 取机制数值参数；CSV 缺键返回 fallback。
func mech_param(mechanic: String, key: String, fallback: Variant) -> Variant:
	var m: Dictionary = _mech.get(mechanic, {})
	if m.is_empty():
		return fallback
	return m.get(key, fallback)


## 取机制原始文本参数（枚举/占位 id 等非数值字段）。
func mech_text(mechanic: String, fallback: String) -> String:
	var m: Dictionary = _mech.get(mechanic, {})
	if m.is_empty():
		return fallback
	return str(m.get("raw", fallback))


## 取本地化文案（DataTables 可用时），缺表回退中文占位。
func label(key: String, fallback: String) -> String:
	if _dt != null and _dt.has_method("t"):
		return str(_dt.t(key, fallback))
	return fallback


func label_name() -> String: return label("boss.special.b8.name", "问天·天门一目")
func label_ball() -> String: return label("boss.special.b8.ball", "答案球")
func label_pillar() -> String: return label("boss.special.b8.pillar", "问柱")
func label_eyelayer() -> String: return label("boss.special.b8.eyelayer", "眼睑")
func label_eye_core() -> String: return label("boss.special.b8.eye_core", "眼核")
func label_gate_question() -> String: return label("boss.special.b8.gate_question", "天门问答")


## 每帧推进。hp_pct 为当前血量百分比 0–100；
## snapshot = {perception: bool}（酒气感知/阴阳眼照改写层能力）。
func tick(delta: float, hp_pct: float, snapshot: Dictionary = {}) -> void:
	if delta <= 0.0:
		return
	if not snapshot.is_empty():
		_snapshot = snapshot
	_update_phase(hp_pct)
	if press_lock > 0.0:
		press_lock = maxf(0.0, press_lock - delta)
	match phase:
		1:
			_tick_phase1(delta)
		2:
			_tick_phase2(delta)
		3:
			_tick_phase3(delta)


func _update_phase(hp_pct: float) -> void:
	var next_phase := phase
	if hp_pct <= phase3_pct:
		next_phase = 3
	elif hp_pct <= phase2_pct:
		next_phase = 2
	else:
		next_phase = 1
	if next_phase == phase:
		return
	phase = next_phase
	match phase:
		1:
			_enter_phase1()
		2:
			_enter_phase2()
		3:
			_enter_phase3()


# ————————————————————————————— 阶段一「问名」 —————————————————————————————

func _enter_phase1() -> void:
	answer_balls.clear()
	var ball_count: int = int(mech_param("ball_count", "value", 3))
	var true_count: int = int(mech_param("true_ball_count", "value", 1))
	for i in range(ball_count):
		answer_balls.append({"id": i, "is_true": i < true_count, "hit": false})
	_gaze_timer = float(mech_param("gaze_cycle", "value", 20.0))
	gaze_active = false
	gaze_hold_left = 0.0


func _tick_phase1(delta: float) -> void:
	# 凝视周期推进
	if gaze_active:
		gaze_hold_left = maxf(0.0, gaze_hold_left - delta)
		if gaze_hold_left <= 0.0:
			gaze_active = false
	else:
		_gaze_timer -= delta
		if _gaze_timer <= 0.0:
			_gaze_timer = float(mech_param("gaze_cycle", "value", 20.0))
			gaze_active = true
			gaze_hold_left = float(mech_param("gaze_hold", "value", 1.5))


## 被凝视期间不能绕背偷袭。
func back_attack_valid() -> bool:
	return not gaze_active


## 选下一枚未命中答案球下标；无剩余返回 -1（战斗层按几何就近选位的占位简化）。
func next_ball_index() -> int:
	for i in range(answer_balls.size()):
		if not bool(answer_balls[i].get("hit", false)):
			return i
	return -1


## 打中一枚答案球。返回 {result: "true"/"false", summons: Array, name_stolen: int}。
func hit_ball(index: int) -> Dictionary:
	if phase != 1 or index < 0 or index >= answer_balls.size():
		return {"result": "invalid", "summons": [], "name_stolen": name_stolen}
	var ball: Dictionary = answer_balls[index]
	if bool(ball.get("hit", false)):
		return {"result": "used", "summons": [], "name_stolen": name_stolen}
	ball["hit"] = true
	if bool(ball.get("is_true", false)):
		peeled_layers += 1
		return {"result": "true", "summons": [], "name_stolen": name_stolen}
	# 假球：叠收名 + 召问心傀儡
	name_stolen += 1
	var n: int = int(mech_param("scout_per_false", "value", 2))
	var summons: Array = []
	for _i in range(n):
		_pending_summons.append(SUMMON_PUPPET)
		summons.append(SUMMON_PUPPET)
	return {"result": "false", "summons": summons, "name_stolen": name_stolen}


# ————————————————————————————— 阶段二「涂字」 —————————————————————————————

func _enter_phase2() -> void:
	pillars.clear()
	var pillar_count: int = int(mech_param("pillar_count", "value", 4))
	for i in range(pillar_count):
		# 0/2 为未被改写的原句，1/3 为改写层（占位排布，待规则簿接入后按真实规则句生成）
		pillars.append({"id": i, "rewritten": i % 2 == 1, "resolved": false})
	# 召旧梦残影与无脸登者干扰
	_pending_summons.append(SUMMON_REMNANT)
	_pending_summons.append(SUMMON_CLIMBER)
	_erase_timer = float(mech_param("erase_duration", "value", 60.0))


func _tick_phase2(delta: float) -> void:
	# 压祟句期间不能涂改规则簿与改写答案
	if not can_rewrite():
		return
	_erase_timer -= delta
	if _erase_timer <= 0.0:
		_erase_timer = float(mech_param("erase_duration", "value", 60.0))
		erased_rules.append("rule_r8_placeholder")


## 是否具备照出改写层的能力（酒气感知 / 阴阳眼）。
func can_perceive() -> bool:
	return bool(_snapshot.get("perception", false))


## 选下一根未解决问柱下标；无剩余返回 -1（战斗层按几何就近选位的占位简化）。
func next_pillar_index() -> int:
	for i in range(pillars.size()):
		if not bool(pillars[i].get("resolved", false)):
			return i
	return -1


## 打中一根问柱。返回 {result: "correct"/"wrong"/"invalid", shrink: bool, name_stolen: int}。
func hit_pillar(index: int) -> Dictionary:
	if phase != 2 or index < 0 or index >= pillars.size():
		return {"result": "invalid", "shrink": false, "name_stolen": name_stolen}
	var pillar: Dictionary = pillars[index]
	if bool(pillar.get("resolved", false)):
		return {"result": "used", "shrink": false, "name_stolen": name_stolen}
	pillar["resolved"] = true
	if not bool(pillar.get("rewritten", false)):
		return {"result": "correct", "shrink": false, "name_stolen": name_stolen}
	# 改写层：打错叠收名并缩圈
	name_stolen += 1
	var shrink: int = int(mech_param("shrink_per_wrong", "value", 1))
	shrink_stage += shrink
	return {"result": "wrong", "shrink": true, "name_stolen": name_stolen}


# ————————————————————————————— 阶段三「开眼」 —————————————————————————————

func _enter_phase3() -> void:
	eyelayers_left = int(mech_param("eyelayer_count", "value", 4))
	core_exposed = false
	eye_core_broken = false
	# 未破时先被强制问一次「醒了吗」（R8-03：不答）
	wake_question_active = true
	wake_timer = float(mech_param("wake_question_window", "value", 5.0))


func _tick_phase3(delta: float) -> void:
	if wake_question_active:
		wake_timer -= delta
		if wake_timer <= 0.0:
			# 窗口内未作答：按 R8-03 不答，合规通过
			wake_question_active = false


## 破眼睑认可的攻击方式集合。
func _valid_break_kinds() -> Array:
	var raw: String = mech_text("valid_break_kinds", "sect_ult_4;guest_ult_2")
	return raw.split(";", false)


## 击破一层眼睑。仅本派大招四 / 客座第二大招有效；醒了吗未了结前不可破。
func break_eyelayer(attack_kind: String) -> bool:
	if phase != 3 or core_exposed or eye_core_broken:
		return false
	if wake_question_active:
		return false
	if not _valid_break_kinds().has(attack_kind):
		return false
	eyelayers_left -= 1
	if eyelayers_left <= 0:
		core_exposed = true
	return true


## 回答/不回答「醒了吗」。返回 {valid: bool, penalty: bool, reason: String}。
func answer_wake(answered: bool) -> Dictionary:
	if not wake_question_active:
		return {"valid": false, "penalty": false, "reason": "inactive"}
	wake_question_active = false
	if answered:
		# R8-03：窗口内作答判假醒，叠收名
		name_stolen += 1
		return {"valid": false, "penalty": true, "reason": "false_awake"}
	return {"valid": true, "penalty": false, "reason": "silent_ok"}


## 眼核显形后封坛一击收束。返回是否收束成功。
func strike_core() -> bool:
	if not core_exposed or eye_core_broken:
		return false
	eye_core_broken = true
	sealed = true
	gate_question_pending = true
	_build_drops()
	return true


func _build_drops() -> void:
	pending_drops = ["tianyan_core", "fusheng_qian"]
	var prob: float = float(mech_param("drop_tianmen_tong_prob", "value", 0.25))
	drop_tianmen_tong = _rng.randf() < prob
	if drop_tianmen_tong:
		pending_drops.append("tianmen_tong")


# ————————————————————————————— 压祟句 / 收尾 —————————————————————————————

## 压祟句期间能否涂改规则簿与改写答案。
func can_rewrite() -> bool:
	return press_lock <= 0.0


## 压祟句「只答所问，不答所求」：5 秒不能涂改规则簿与改写答案。
## 一场一次幂等：已在锁定期不重复刷新计时。
func apply_press_lock() -> void:
	if press_lock > 0.0:
		return
	press_lock = float(mech_param("press_lock_sec", "value", 5.0))


## 战斗结束回执：封坛后挂天门问答占位钩子。
func notify_boss_defeated() -> void:
	gate_question_pending = true


## 取出待落地召唤物（战斗层调用）；返回副本并清空。
func drain_summons() -> Array:
	var out := _pending_summons.duplicate()
	_pending_summons.clear()
	return out


# ————————————————————————————— 存档往返 / 容错 —————————————————————————————

func to_dict() -> Dictionary:
	return {
		"boss_id": boss_id, "phase": phase,
		"peeled_layers": peeled_layers, "name_stolen": name_stolen,
		"gaze_active": gaze_active, "gaze_hold_left": gaze_hold_left,
		"pillars_resolved": pillars.filter(func(p): return bool(p.get("resolved", false))).map(func(p): return p.get("id")),
		"erased_rules": erased_rules.duplicate(), "shrink_stage": shrink_stage,
		"eyelayers_left": eyelayers_left, "core_exposed": core_exposed,
		"eye_core_broken": eye_core_broken, "sealed": sealed,
		"wake_question_active": wake_question_active, "wake_timer": wake_timer,
		"press_lock": press_lock, "gate_question_pending": gate_question_pending,
		"pending_drops": pending_drops.duplicate(), "drop_tianmen_tong": drop_tianmen_tong,
	}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	peeled_layers = _safe_int(d.get("peeled_layers", 0), 0)
	name_stolen = _safe_int(d.get("name_stolen", 0), 0)
	gaze_active = bool(d.get("gaze_active", false))
	gaze_hold_left = _safe_float(d.get("gaze_hold_left", 0.0), 0.0)
	erased_rules = d.get("erased_rules", []) if d.get("erased_rules", []) is Array else []
	shrink_stage = _safe_int(d.get("shrink_stage", 0), 0)
	eyelayers_left = _safe_int(d.get("eyelayers_left", eyelayers_left), eyelayers_left)
	core_exposed = bool(d.get("core_exposed", false))
	eye_core_broken = bool(d.get("eye_core_broken", false))
	sealed = bool(d.get("sealed", false))
	wake_question_active = bool(d.get("wake_question_active", false))
	wake_timer = _safe_float(d.get("wake_timer", 0.0), 0.0)
	press_lock = _safe_float(d.get("press_lock", 0.0), 0.0)
	gate_question_pending = bool(d.get("gate_question_pending", false))
	var pd: Variant = d.get("pending_drops", [])
	pending_drops = pd.duplicate() if pd is Array else []
	drop_tianmen_tong = bool(d.get("drop_tianmen_tong", false))
	if d.has("phase"):
		phase = clampi(_safe_int(d.get("phase", phase), phase), 1, 3)
	# 回读问柱已解决位（P2-1）
	var resolved: Variant = d.get("pillars_resolved", [])
	if resolved is Array:
		for pid in resolved:
			var pi := _safe_int(pid, -1)
			if pi >= 0 and pi < pillars.size():
				pillars[pi]["resolved"] = true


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
