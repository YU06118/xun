## TrialBoss 试炼关底 Boss 机制控制器（E3 食面者 / E4 食火者）
## 口径依据：设定稿「关底 Boss：食面者」50–79、「食火者」110–139；任务书 §4 E3/E4。
## 数据驱动：阶段血量区间与机制参数读 trial_bosses_mech.csv；本控制器只跑状态机与数值乘区，
## 不占主线 Boss 编号（bosses.csv seat=trial），不新增区域。
## 首版简化：抱脸/抱薪读条、吞火吸气、饿火 AOE 与召唤物落地由战斗层按 pending_summons/
## 机制回执接入；纸扎戏子为占位可演人形（faces.csv zhi_za_xizi）。

extends RefCounted
class_name TrialBoss

## 饱胀上限（食面者 / 拆戏人）
const BLOATED_MAX: int = 5
## 炉火上限（食火者）
const FURNACE_MAX: int = 7
## 噎住/胀炉/失衡状态时长兜底（CSV 缺行时回落）
const DEFAULT_CHOKE_SEC: float = 8.0
const DEFAULT_BURST_SEC: float = 8.0
const DEFAULT_STAGGER_SEC: float = 3.0

var boss_id: String = ""
var _dt: Node = null

## 阶段 1/2/3
var phase: int = 1
## 食面者：饱胀 0–5
var bloated: int = 0
## 食火者：炉火 0–7
var furnace: int = 0
## 状态："" / stagger（失衡 3s）/ choke（噎住 8s）/ burst（胀炉 8s）
var status: String = ""
var status_timer: float = 0.0
## 三阶段护盾（吐脸后本体护盾）
var shielded: bool = false
## 待召唤物（战斗层取出后清空）：敌人 id 列表
var pending_summons: Array = []
## 假脸轮换索引（食面者一阶段）
var fake_face_index: int = 0

## 机制参数（读 CSV）：mechanic -> {cycle, duration, stack, count}
var _mech: Dictionary = {}
## 周期计时器
var _grab_timer: float = 0.0
var _breath_timer: float = 0.0
var _hungry_timer: float = 0.0
var _spit_done: bool = false


func _init(data_tables: Node = null) -> void:
	_dt = data_tables


## 按 boss_id 装载 trial_bosses_mech.csv 行；缺表回落空参数（机制走兜底默认值）。
func configure(id: String, data_tables: Node = null) -> void:
	boss_id = id
	if data_tables != null:
		_dt = data_tables
	_mech.clear()
	phase = 1
	bloated = 0
	furnace = 0
	status = ""
	status_timer = 0.0
	shielded = false
	pending_summons.clear()
	fake_face_index = 0
	_spit_done = false
	_grab_timer = mech_param("face_grab", "cycle", 12.0)
	_breath_timer = mech_param("fire_breath", "cycle", 20.0)
	_hungry_timer = mech_param("hungry_fire", "cycle", 30.0)
	if _dt == null:
		return
	for r in _dt.get_table("trial_bosses_mech"):
		if str(r.get("boss_id", "")) != boss_id:
			continue
		var m: String = str(r.get("mechanic", ""))
		if not _mech.has(m):
			_mech[m] = {"cycle": 0.0, "duration": 0.0, "stack": 0, "count": 0}
		var val := _num(r.get("value", 0.0), 0.0)
		match m:
			"face_grab", "firewood_grab", "fire_breath", "hungry_fire":
				_mech[m]["cycle"] = val
			"choke", "furnace_burst":
				_mech[m]["duration"] = val
			"bloated", "furnace":
				_mech[m]["stack"] = int(val)
			"spit_face":
				_mech[m]["count"] = int(val)


## 取机制参数；CSV 缺键返回 fallback。
func mech_param(mechanic: String, key: String, fallback: Variant) -> Variant:
	var m: Dictionary = _mech.get(mechanic, {})
	if m.is_empty():
		return fallback
	return m.get(key, fallback)


func is_shimian() -> bool:
	return boss_id == "shi_mian_zhe"


func is_shihuo() -> bool:
	return boss_id == "shi_huo_zhe"


## 每帧推进。hp_pct 为当前血量百分比 0–100；enemy 供战斗层挂回执（首版不直接操控节点）。
func tick(delta: float, hp_pct: float, _enemy: Variant = null) -> void:
	if delta <= 0.0:
		return
	_update_phase(hp_pct)
	# 状态倒计时
	if status_timer > 0.0:
		status_timer -= delta
		if status_timer <= 0.0:
			_end_status()
	# 周期计时（失衡/噎住/胀炉期间不推进攻击周期）
	if status == "":
		if is_shimian() and phase >= 2:
			_grab_timer -= delta
			if _grab_timer <= 0.0:
				_grab_timer = mech_param("face_grab", "cycle", 12.0)
		if is_shihuo():
			if phase >= 2:
				_breath_timer -= delta
				if _breath_timer <= 0.0:
					_breath_timer = mech_param("fire_breath", "cycle", 20.0)
			_hungry_timer -= delta
			if _hungry_timer <= 0.0:
				_hungry_timer = mech_param("hungry_fire", "cycle", 30.0)
				_trigger_hungry_fire()
	# 三阶段吐脸：血量低于 30% 吐 3 个纸扎戏子并开护盾
	if is_shimian() and phase == 3 and not _spit_done:
		_spit_done = true
		shielded = true
		var n := int(mech_param("spit_face", "count", 3))
		for _i in range(n):
			pending_summons.append("zhi_za_xizi")


func _update_phase(hp_pct: float) -> void:
	if is_shimian():
		if hp_pct <= 30.0:
			phase = 3
		elif hp_pct <= 65.0:
			phase = 2
		else:
			phase = 1
	elif is_shihuo():
		if hp_pct <= 35.0:
			phase = 3
		elif hp_pct <= 70.0:
			phase = 2
		else:
			phase = 1


# ————————————————————————————— 食面者机制 —————————————————————————————

## 饱胀 +n 层（吞脸/吞纸人）；封顶 5。满 5 层触发噎住。
func add_bloated(n: int = 1) -> void:
	if not is_shimian():
		return
	bloated = clampi(bloated + n, 0, BLOATED_MAX)
	if bloated >= BLOATED_MAX and status != "choke":
		_trigger_choke()


## 抱脸命中回执：偷 1 个旧本相或纸人 +1 层饱胀。返回 {ok, bloated}。
func notify_grab_hit() -> Dictionary:
	if phase < 2:
		return {"ok": false, "reason": "一阶段无抱脸", "code": "phase"}
	add_bloated(int(mech_param("bloated", "stack", 1)))
	return {"ok": true, "bloated": bloated}


## 抱脸读条被打断：失衡 3 秒。
func notify_grab_interrupted() -> void:
	_stagger(DEFAULT_STAGGER_SEC)


func _trigger_choke() -> void:
	status = "choke"
	status_timer = mech_param("choke", "duration", DEFAULT_CHOKE_SEC)
	# 噎住吐出 2 个纸扎戏子（设定稿 65）
	for _i in range(2):
		pending_summons.append("zhi_za_xizi")


func _end_status() -> void:
	if status == "choke":
		bloated = 0
	elif status == "burst":
		furnace = 0
	status = ""
	status_timer = 0.0


# ————————————————————————————— 食火者机制 —————————————————————————————

## 炉火 +n 层（抱薪/吞火）；封顶 7。满 7 层触发胀炉。
func add_furnace(n: int = 1) -> void:
	if not is_shihuo():
		return
	furnace = clampi(furnace + n, 0, FURNACE_MAX)
	# 吞到火（抱薪叠炉火/吞火回执）即把饿火计时复位为 30 秒，连续未吞到火才触发饿火。
	_hungry_timer = mech_param("hungry_fire", "cycle", 30.0)
	if furnace >= FURNACE_MAX and status != "burst":
		_trigger_burst()


## 抱薪命中回执：偷 1 层火粮或 1 个火相 +1 层炉火。返回 {ok, furnace}。
func notify_firewood_hit() -> Dictionary:
	if phase < 1:
		return {"ok": false, "reason": "未开场", "code": "phase"}
	add_furnace(int(mech_param("furnace", "stack", 1)))
	return {"ok": true, "furnace": furnace}


## 抱薪被打断：失衡 3 秒。
func notify_firewood_interrupted() -> void:
	_stagger(DEFAULT_STAGGER_SEC)


func _trigger_burst() -> void:
	status = "burst"
	status_timer = mech_param("furnace_burst", "duration", DEFAULT_BURST_SEC)


func _trigger_hungry_fire() -> void:
	# 饿火 AOE 回执：战斗层读取 hungry_fire 标记播放全场火伤；首版占位不直接结算伤害。
	pending_summons.append("__hungry_fire__")


func _stagger(sec: float) -> void:
	if status == "choke" or status == "burst":
		return
	status = "stagger"
	status_timer = sec


# ————————————————————————————— 数值乘区 —————————————————————————————

## 攻击倍率：食面者饱胀≥3 层 +10%；食火者炉火每层 +8%。
func attack_mult() -> float:
	if is_shimian():
		return 1.10 if bloated >= 3 else 1.0
	if is_shihuo():
		return 1.0 + 0.08 * furnace
	return 1.0


## 受伤倍率：食面者饱胀≥3 层 +10%、噎住 +30%；食火者炉火≥5 层 +10%、胀炉 +35%。
func damage_taken_mult() -> float:
	if status == "choke":
		return 1.30
	if status == "burst":
		return 1.35
	if is_shimian():
		return 1.10 if bloated >= 3 else 1.0
	if is_shihuo():
		var m := 1.10 if furnace >= 5 else 1.0
		return m
	return 1.0


## 攻速倍率：食火者炉火每层 +5%。
func speed_mult() -> float:
	if is_shihuo():
		return 1.0 + 0.05 * furnace
	return 1.0


## 滞地/不可移动状态（噎住、胀炉、失衡）。
func is_move_locked() -> bool:
	return status in ["choke", "burst", "stagger"]


## 取出待召唤物（战斗层调用）；返回副本并清空。
func drain_summons() -> Array:
	var out := pending_summons.duplicate()
	pending_summons.clear()
	return out


func _num(v: Variant, fallback: float = 0.0) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback
