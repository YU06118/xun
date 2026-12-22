## GuestFoe 克制职业首版敌方简化模板（E5 拆戏人 / E6 熄炉人）
## 口径依据：设定稿「克制职业一：拆戏人」141–178、「克制职业二：熄炉人」180–217；任务书 §4 E5/E6。
## 首版只做敌方模板：资源层、被动乘区、6 主动 + 2 大招的冷却与简化效果；
## 完整可玩版（12 主动 + 4 大招）留二周目/DLC，不在本模块范围（见 QA 报告遗留）。
## 资源为敌方实例字段，不进玩家存档。技能冷却/倍率读 skills.csv，脚本不写死。

extends RefCounted
class_name GuestFoe

const CHAI: String = "chaixiren"
const XI: String = "xiluren"

## 饱胀上限（拆戏人）/ 炉垢上限（熄炉人）
const BLOATED_MAX: int = 5
const GRIME_MAX: int = 7
## 满层破绽时长（设定稿 152/191）
const CHOKE_SEC: float = 3.0
## 被动乘区（设定稿 153/154/184/192）
const CHAI_PAPER_TAKEN_MULT: float = 0.85   # 纸人类对拆戏人伤害 −15%
const CHAI_PAPER_DEALT_MULT: float = 1.30   # 拆戏人对纸类目标 +30%
const XI_FIRE_TAKEN_MULT: float = 0.65      # 熄炉人火焰伤害 −35%
const GRIME_PASSIVE_COOLDOWN: float = 2.0   # 灰衣/吞火被动 2 秒触发上限

var kind: String = ""
var _dt: Node = null

## 资源层：拆戏人饱胀 / 熄炉人炉垢
var bloated: int = 0
var grime: int = 0
## 满层破绽状态："" / choke（噎住）/ smother（闷炉）
var status: String = ""
var status_timer: float = 0.0
var shield: bool = false
## 战斗内冷却：skill_id -> 剩余秒数
var _cooldowns: Dictionary = {}
## 熄炉人被动：火系命中叠垢 2 秒冷却
var _grime_hit_cd: float = 0.0
## 拆戏人吞下的存货（反刍吐出）
var _stored: Array = []


func _init(foe_kind: String = "", data_tables: Node = null) -> void:
	kind = foe_kind
	_dt = data_tables


func configure(foe_kind: String, data_tables: Node = null) -> void:
	kind = foe_kind
	if data_tables != null:
		_dt = data_tables
	bloated = 0
	grime = 0
	status = ""
	status_timer = 0.0
	shield = false
	_cooldowns.clear()
	_grime_hit_cd = 0.0
	_stored.clear()


func is_chai() -> bool:
	return kind == CHAI


func is_xi() -> bool:
	return kind == XI


func resource_max() -> int:
	return BLOATED_MAX if is_chai() else GRIME_MAX


func resource_value() -> int:
	return bloated if is_chai() else grime


func resource_name() -> String:
	return "饱胀" if is_chai() else "炉垢"


# ————————————————————————————— 被动乘区 —————————————————————————————

## 拆戏人：performable=0，无面戏不能对它换脸。
func performable() -> int:
	return 0


## 纸人类目标对本模板的受伤倍率（拆戏人 −15%）。
func paper_taken_mult() -> float:
	return CHAI_PAPER_TAKEN_MULT if is_chai() else 1.0


## 对纸类目标的造成伤害倍率（拆戏人 +30%）。
func paper_dealt_mult() -> float:
	return CHAI_PAPER_DEALT_MULT if is_chai() else 1.0


## 火焰受伤倍率（熄炉人 −35%）。
func fire_taken_mult() -> float:
	return XI_FIRE_TAKEN_MULT if is_xi() else 1.0


## 满层破绽期间受伤倍率：噎住/闷炉 1.30，其余 1.0（设定稿 152/191；任务书 E5/E6 验收）。
func damage_taken_mult() -> float:
	if status in ["choke", "smother"]:
		return 1.30
	return 1.0


# ————————————————————————————— 资源增减 —————————————————————————————

## 叠资源。target_kind：paper（纸人/纸兵/纸偶/脸谱）/ fire（火印/烬域/火粮/火相）/ none。
## 弱点口径：拆戏人只吃纸脸、熄炉人只吃火；不匹配的目标叠不到资源（设定稿 177/216）。
func add_resource(n: int, target_kind: String) -> Dictionary:
	if n <= 0:
		return {"ok": false, "reason": "层数非法", "code": "amount"}
	var matches := (is_chai() and target_kind == "paper") or (is_xi() and target_kind == "fire")
	if not matches:
		return {"ok": false, "reason": "无可吞资源，不叠%s" % resource_name(), "code": "no_match"}
	if is_chai():
		bloated = clampi(bloated + n, 0, BLOATED_MAX)
		if bloated >= BLOATED_MAX and status != "choke":
			_trigger_choke()
	else:
		grime = clampi(grime + n, 0, GRIME_MAX)
		if grime >= GRIME_MAX and status != "smother":
			_trigger_smother()
	return {"ok": true, "reason": "", "code": "ok", "value": resource_value()}


## 熄炉人被动：被火系技能命中 +1 炉垢，2 秒内不重复触发（设定稿 193）。
func notify_fire_hit() -> Dictionary:
	if not is_xi():
		return {"ok": false, "code": "kind"}
	if _grime_hit_cd > 0.0:
		return {"ok": false, "reason": "2 秒冷却内", "code": "cooldown"}
	_grime_hit_cd = GRIME_PASSIVE_COOLDOWN
	return add_resource(1, "fire")


## 泄压：撑嗝（拆戏人，耗 2 饱胀）/ 退火（熄炉人，耗 2 炉垢），清负面、防满层破绽。
func suppress() -> Dictionary:
	var cost := 2
	if resource_value() < cost:
		return {"ok": false, "reason": "%s不足 2 层" % resource_name(), "code": "no_resource"}
	if is_chai():
		bloated -= cost
	else:
		grime -= cost
	if status in ["choke", "smother"]:
		status = ""
		status_timer = 0.0
	return {"ok": true, "reason": "", "code": "ok"}


func _trigger_choke() -> void:
	status = "choke"
	status_timer = CHOKE_SEC


func _trigger_smother() -> void:
	status = "smother"
	status_timer = CHOKE_SEC


# ————————————————————————————— 技能（冷却读 skills.csv）————————————————————————————

func skill_row(skill_id: String) -> Dictionary:
	if _dt == null or skill_id == "":
		return {}
	return _dt.find_row("skills", "id", skill_id)


func cooldown_base(skill_id: String) -> float:
	var r := skill_row(skill_id)
	if r.is_empty():
		return 0.0
	return float(r.get("cooldown", 0.0))


func remaining_cooldown(skill_id: String) -> float:
	return maxf(0.0, float(_cooldowns.get(skill_id, 0.0)))


## 施放闸门：冷却中拒绝；资源需求按技能口径在 effect 回执里带简化标记。
func can_cast(skill_id: String) -> Dictionary:
	if skill_row(skill_id).is_empty():
		return {"ok": false, "reason": "技能不存在", "code": "missing"}
	if remaining_cooldown(skill_id) > 0.0:
		return {"ok": false, "reason": "冷却中", "code": "cooldown"}
	return {"ok": true, "reason": "", "code": "ok"}


## 简化施放：挂冷却，按技能 id 走最小效果回执。ctx 带目标类型/场上对象计数供效果判定。
## 完整动作、特效与平衡留二周目/DLC；首版回执只验证资源/冷却/克制规则成立。
func cast(skill_id: String, ctx: Dictionary = {}) -> Dictionary:
	var gate := can_cast(skill_id)
	if not bool(gate.get("ok", false)):
		return gate
	var target_kind := str(ctx.get("target_kind", "none"))
	var zone_count := int(ctx.get("zone_count", 0))
	var effect := "none"
	match skill_id:
		"cx_a1": # 抱吞：吞纸人/临时脸谱 +1 饱胀；命中前摇可打断并抢脸谱
			add_resource(1, target_kind)
			effect = "grab"
		"cx_a2": # 反刍：耗 1 饱胀，吐出存货，伤害按 70% 结算
			if bloated >= 1:
				bloated -= 1
				if not _stored.is_empty():
					_stored.pop_back()
				effect = "regurgitate"
			else:
				return {"ok": false, "reason": "无饱胀可反刍", "code": "no_resource"}
		"cx_a3": # 拆台：清范围内纸人/纸兵/火印，每清一个 +1 饱胀
			add_resource(zone_count, "paper")
			effect = "sweep"
		"cx_a4": # 揭脸：3 秒内不能换脸、不能用临时戏法
			effect = "seal_face"
		"cx_a5": # 勾脸：拉吞纸人/纸兵 +1 饱胀，可打断远距离换脸
			add_resource(1, target_kind)
			effect = "hook"
		"cx_a6": # 撑嗝：耗 2 饱胀回血清负面
			var sup := suppress()
			if not bool(sup.get("ok", false)):
				return sup
			effect = "suppress"
		"cx_u1": # 开席：吸场吞纸人，每个 +1 饱胀并得护盾
			add_resource(zone_count, "paper")
			shield = true
			effect = "banquet"
		"cx_u2": # 散场：耗全部饱胀，满 5 层 +50% 伤害，之后噎住 3 秒
			var power := bloated
			bloated = 0
			effect = "finale"
			_trigger_choke()
			return {"ok": true, "code": "ok", "effect": effect, "resource": power, "bonus": 1.50 if power >= BLOATED_MAX else 1.0}
		"xl_a1": # 抱薪：偷火粮/炉火 +1 炉垢；打断开炉抢火相杀式
			add_resource(1, target_kind)
			effect = "grab_fire"
		"xl_a2": # 吸炉：引导 1 秒，最多吸 2 个火印/火墙/烬域，每个 +1 炉垢
			add_resource(mini(2, zone_count), "fire")
			effect = "drain"
		"xl_a3": # 扬灰：熄场削 1 火粮减速，每熄一个 +1 炉垢
			add_resource(zone_count, "fire")
			effect = "ash_wave"
		"xl_a4": # 封炉：封目标炉口 4 秒，禁火粮禁开炉
			effect = "seal_furnace"
		"xl_a5": # 泼灰：远程打断施法剥 1 火粮
			effect = "ash_bolt"
		"xl_a6": # 退火：耗 2 炉垢回血清负面
			var sup := suppress()
			if not bool(sup.get("ok", false)):
				return sup
			effect = "suppress"
		"xl_u1": # 熄炉：清场偷全部火粮/炉火得护盾，目标 5 秒不得火粮
			add_resource(zone_count, "fire")
			shield = true
			effect = "extinguish"
		"xl_u2": # 冷灰雨：8 秒领域，火系减半、禁生成新火印烬域
			effect = "cold_rain"
		_:
			return {"ok": false, "reason": "未知技能", "code": "missing"}
	_cooldowns[skill_id] = cooldown_base(skill_id)
	return {"ok": true, "code": "ok", "effect": effect, "resource": resource_value()}


## 战斗内倒计时；熄炉人被动 2 秒冷却推进。
func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	if status_timer > 0.0:
		status_timer -= delta
		if status_timer <= 0.0:
			status = ""
			status_timer = 0.0
	if _grime_hit_cd > 0.0:
		_grime_hit_cd = maxf(0.0, _grime_hit_cd - delta)
	var expired: Array = []
	for sid in _cooldowns:
		_cooldowns[sid] = float(_cooldowns[sid]) - delta
		if float(_cooldowns[sid]) <= 0.0:
			expired.append(sid)
	for sid in expired:
		_cooldowns.erase(sid)
