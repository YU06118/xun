## WineEffects 十种酒效果与临时 buff 管理（M3a）
## 状态存本节点；持久化字段镜像到 GameState.wine_buffs，存档往返由 GameState 负责。
## 运行时由 main.gd 挂到主场景并加入 group "wine_effects"；headless 测试可自行实例化，
## 直接调用 tick(delta) 推进时间。
## 口径：数值/酒名/效果文本一律从 wines.csv 读，脚本不写死效果数值。

extends Node

## 酒引时长（§6.5：喝下对应酒后 8 秒内可放大招；大招施放留 M4）
const GUIDE_TIME: float = 8.0
## 灼烧：叠层上限 5 层、持续 5 秒、每层每秒攻击力 1.5%（§7.6）
const BURN_MAX_STACKS: int = 5
const BURN_DURATION: float = 5.0
const BURN_DPS_PER_STACK: float = 0.015
## 特攻标签（monsters.csv 暂无专门标签列，待入表；见 QA 报告）
const TAG_THUNDER: String = "阴邪"
const TAG_GHOST: String = "鬼"

signal wine_guide_granted(wine_id: String)
signal wine_guide_expired(wine_id: String)

## 临时 buff：key -> {value: float, remaining: float, duration: float, tags: Array}
var _buffs: Dictionary = {}
## 烧刀子：下次普攻待触发的灼烧层数与触发时攻击力
var _pending_burn: int = 0
var _pending_burn_atk: float = 0.0
## M4-7：最近一次成功饮用的酒 id（供 CombatFormula 酒类特攻匹配；内存态，不持久化）
var _last_wine_id: String = ""
## 酒引：wine_id -> 剩余秒数
var _guides: Dictionary = {}
## 醉意自然消退累计计时器
var _decay_acc: float = 0.0
var _last_in_battle: bool = false

var _gs: Node = null
var _dt: Node = null


func _ready() -> void:
	add_to_group("wine_effects")
	_gs = get_tree().root.get_node_or_null("GameState")
	_dt = get_tree().root.get_node_or_null("DataTables")
	# 初始快照恢复（读档后由调用方显式调用 load_state，避免状态变更时重载旧快照）
	if _gs != null and not _gs.wine_buffs.is_empty():
		load_state(_gs.wine_buffs)


func _game_state() -> Node:
	if _gs == null:
		_gs = get_tree().root.get_node_or_null("GameState")
	return _gs


func _data_tables() -> Node:
	if _dt == null:
		_dt = get_tree().root.get_node_or_null("DataTables")
	return _dt


## 查 wines.csv 一行；未命中返回空字典
func _wine_row(wine_id: String) -> Dictionary:
	var dt := _data_tables()
	if dt == null:
		return {}
	return dt.find_row("wines", "id", wine_id)


## 上品倍率（brewing_config.csv premium_mult；表缺失回落 1.0，即无加成）
func _premium_mult() -> float:
	var dt := _data_tables()
	if dt == null:
		return 1.0
	var row: Dictionary = dt.find_row("brewing_config", "key", "premium_mult")
	if row.is_empty():
		return 1.0
	return float(row.get("value", 1.0))


## 喝一坛酒：按 CSV 效果类型结算即时效果与临时 buff。
## ctx 可带 attacker_atk（灼烧层数按触发时攻击力计算）。
## 返回 {ok=true, wine_id, name, effect_type, value, duration, intox_gain, guide}；
## 失败 {ok=false, reason}。醉意增长不在此结算，由喝酒流程乘酒量系数后 add_intox。
func apply_wine(wine_id: String, ctx: Dictionary = {}) -> Dictionary:
	var row := _wine_row(wine_id)
	if row.is_empty():
		return {"ok": false, "reason": "未找到酒：%s" % wine_id}
	var gs := _game_state()
	if gs == null:
		return {"ok": false, "reason": "GameState 缺失"}

	var effect_type := str(row.get("effect_type", ""))
	var value := float(row.get("effect_value", 0.0))
	var duration := float(row.get("duration", 0.0))
	var intox_gain := float(row.get("intox_gain", 0.0))
	# 上品酒：效果值与时长 ×上品倍率（§1023，倍率读 brewing_config.csv）；普通酒不乘
	var premium := bool(ctx.get("premium", false))
	if premium:
		var mult := _premium_mult()
		value *= mult
		duration *= mult
	var attacker_atk := float(ctx.get("attacker_atk", gs.attack))
	_last_wine_id = wine_id

	match effect_type:
		"heal_pct":
			gs.heal(gs.max_hp * value * gs.wine_heal_multiplier())
		"mp_pct":
			gs.restore_mp(gs.max_mp * value * gs.wine_heal_multiplier())
		"atk_pct_temp":
			_buffs["atk_pct"] = {"value": value, "remaining": duration, "duration": duration}
		"burn_next_attack":
			_pending_burn = int(value)
			_pending_burn_atk = attacker_atk
		"dodge_temp":
			_buffs["dodge"] = {"value": value, "remaining": duration, "duration": duration}
		"heal_pct_cleanse":
			gs.heal(gs.max_hp * value * gs.wine_heal_multiplier())
			gs.clear_poison()
		"cd_reduce_temp":
			_buffs["cd_reduce"] = {"value": value, "remaining": duration, "duration": duration}
		"thunder_temp":
			_buffs["thunder"] = {"value": value, "remaining": duration, "duration": duration, "tags": [TAG_THUNDER]}
		"ghost_bonus_temp":
			_buffs["ghost"] = {"value": value, "remaining": duration, "duration": duration, "tags": [TAG_GHOST]}
		"clear_intox_full":
			gs.intox = 0.0
			gs.add_intox(0.0)  # 触发 intox_changed 通知
			gs.heal(gs.max_hp)
			gs.restore_mp(gs.max_mp)
		_:
			return {"ok": false, "reason": "未知效果类型：%s" % effect_type}

	# 大招前置酒引：skills.csv 中存在 req_wine=本酒的 ultimate 技能则登记 8 秒酒引
	var granted := false
	if _has_ultimate_req_wine(wine_id):
		grant_wine_guide(wine_id)
		granted = true

	_sync_to_state()
	return {
		"ok": true,
		"wine_id": wine_id,
		"name": str(row.get("name", "")),
		"effect_type": effect_type,
		"value": value,
		"duration": duration,
		"intox_gain": intox_gain,
		"guide": granted,
		"premium": premium,
	}


## 该酒是否对应某个大招（skills.csv kind=ultimate 且 req_wine 命中）
func _has_ultimate_req_wine(wine_id: String) -> bool:
	var dt := _data_tables()
	if dt == null:
		return false
	for row in dt.get_table("skills"):
		if str(row.get("kind", "")) == "ultimate" and str(row.get("req_wine", "")) == wine_id:
			return true
	return false


## 每帧推进：递减临时 buff 时长并到期移除；酒引倒计时；醉意自然消退。
## 脱战每 4 秒 −1，战斗中每 8 秒 −1（§8.4），按 GameState.in_battle 判定。
func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	# 临时 buff 到期移除
	var expired: Array = []
	for key in _buffs:
		var buff: Dictionary = _buffs[key]
		buff["remaining"] = float(buff.get("remaining", 0.0)) - delta
		if float(buff["remaining"]) <= 0.0:
			expired.append(key)
	for key in expired:
		_buffs.erase(key)

	# 酒引到期
	var guide_expired: Array = []
	for wine_id in _guides:
		_guides[wine_id] = float(_guides[wine_id]) - delta
		if float(_guides[wine_id]) <= 0.0:
			guide_expired.append(wine_id)
	for wine_id in guide_expired:
		_guides.erase(wine_id)
		wine_guide_expired.emit(wine_id)

	# 醉意自然消退（切战斗状态时清零累计，避免阈值跨档跳变）
	var gs := _game_state()
	if gs != null:
		if bool(gs.in_battle) != _last_in_battle:
			_decay_acc = 0.0
			_last_in_battle = bool(gs.in_battle)
		var threshold := 8.0 if bool(gs.in_battle) else 4.0
		_decay_acc += delta
		while _decay_acc >= threshold:
			_decay_acc -= threshold
			if gs.intox > 0.0:
				gs.add_intox(-1.0)

	_sync_to_state()


func get_buffs() -> Dictionary:
	return _buffs.duplicate(true)


## 伤害汇总乘区：醉意档位攻击加成 + 高粱烧 + 雷音（阴邪）+ 黄泉（鬼类）。
## target_tags 为敌人标签数组；标签列待入表前为空数组，特攻不触发。
func get_damage_multiplier(target_tags: Array) -> float:
	var gs := _game_state()
	var mult := 1.0
	if gs != null:
		mult *= gs.intox_atk_mult()
	if _buffs.has("atk_pct"):
		mult += float(_buffs["atk_pct"].get("value", 0.0))
	if _buffs.has("thunder") and TAG_THUNDER in target_tags:
		mult += float(_buffs["thunder"].get("value", 0.0))
	if _buffs.has("ghost") and TAG_GHOST in target_tags:
		mult += float(_buffs["ghost"].get("value", 0.0))
	return mult


## 黄泉酿：命中鬼类的攻击加成缓冲；tags 供 CombatFormula 标签特攻匹配。
func active_tags() -> Array:
	var out: Array = []
	for key in _buffs:
		var buff: Dictionary = _buffs[key]
		for t in buff.get("tags", []):
			if not out.has(t):
				out.append(t)
	return out


## 闪避加成（竹叶青），供 M4 属性/闪避判定接入
func dodge_bonus() -> float:
	if _buffs.has("dodge"):
		return float(_buffs["dodge"].get("value", 0.0))
	return 0.0


## 醉仙酿冷却系数：有 buff 时 1 − 25% = 0.75；无 buff 1.0（M4 技能冷却接入）
func cooldown_mult() -> float:
	if _buffs.has("cd_reduce"):
		return 1.0 - float(_buffs["cd_reduce"].get("value", 0.0))
	return 1.0


## 烧刀子：取下一次普攻待触发的灼烧层数并消耗（只触发一次）
func consume_burn_on_attack() -> int:
	var stacks := _pending_burn
	_pending_burn = 0
	_pending_burn_atk = 0.0
	return stacks


## 待触发灼烧层数（只读）
func pending_burn() -> int:
	return _pending_burn


## M4-7：最近一次成功饮用的酒 id（酒类特攻匹配用；无则空串）
func active_wine_id() -> String:
	return _last_wine_id


## 触发灼烧时记录的攻击力（敌人按此算 DOT）
func pending_burn_atk() -> float:
	return _pending_burn_atk


## 登记 8 秒酒引
func grant_wine_guide(wine_id: String) -> void:
	if wine_id == "":
		return
	_guides[wine_id] = GUIDE_TIME
	_sync_to_state()
	wine_guide_granted.emit(wine_id)


func has_wine_guide(wine_id: String) -> bool:
	return _guides.has(wine_id) and float(_guides[wine_id]) > 0.0


func guide_remaining(wine_id: String) -> float:
	if not _guides.has(wine_id):
		return 0.0
	return maxf(0.0, float(_guides[wine_id]))


## 清空全部临时状态（测试复位/切场景用；与 load_state({}) 早退区分）
func clear() -> void:
	_buffs.clear()
	_pending_burn = 0
	_pending_burn_atk = 0.0
	_last_wine_id = ""
	_guides.clear()
	_sync_to_state()


## 只清空酒引（大招前置），保留临时 buff 与灼烧待触发（M4-5 脱战/战斗结束用）
func clear_guides() -> void:
	_guides.clear()
	_sync_to_state()


## 持久化快照（存档往返：buff 剩余/灼烧待触发/酒引剩余）
func save_state() -> Dictionary:
	return {
		"buffs": _buffs.duplicate(true),
		"pending_burn": _pending_burn,
		"pending_burn_atk": _pending_burn_atk,
		"guides": _guides.duplicate(true),
	}


func load_state(d: Dictionary) -> void:
	if d.is_empty():
		return
	if d.has("buffs") and d["buffs"] is Dictionary:
		_buffs = (d["buffs"] as Dictionary).duplicate(true)
	if d.has("pending_burn"):
		_pending_burn = int(d["pending_burn"])
	if d.has("pending_burn_atk"):
		_pending_burn_atk = float(d["pending_burn_atk"])
	if d.has("guides") and d["guides"] is Dictionary:
		_guides = (d["guides"] as Dictionary).duplicate(true)
	_sync_to_state()


## 镜像到 GameState.wine_buffs，随存档一起往返
func _sync_to_state() -> void:
	var gs := _game_state()
	if gs == null:
		return
	gs.wine_buffs = {
		"buffs": _buffs.duplicate(true),
		"pending_burn": _pending_burn,
		"pending_burn_atk": _pending_burn_atk,
		"guides": _guides.duplicate(true),
	}


# ================= 旧 Demo 静态调用兼容层（表现层按 v13 口径重写后移除） =================
# 旧数值常量（旧 battle_manager / player.gd 引用；新口径以 v13 BURN_* 为准）
const BURN_TICK: float = 0.5
const BURN_STACKS_MAX: int = BURN_MAX_STACKS
const DODGE_DURATION_MULT: float = 1.2
const DODGE_COOLDOWN_MULT: float = 0.8

static func _node() -> Node:
	var loop := Engine.get_main_loop()
	if loop == null:
		return null
	return loop.root.get_node_or_null("WineEffects")


static func apply_wine_compat(wine_id: String, _player: Node = null, quality: Variant = "common") -> Dictionary:
	var n := _node()
	if n == null:
		return {"error": "WineEffects 缺失", "applied": [], "buff": {}, "burn_next": 0, "notes": [], "heal": 0, "mp": 0}
	# 品质入参兼容：字符串 "premium" / 数字倍率(>1.0) / 布尔 premium；默认普通不乘
	var is_premium := false
	if quality is bool:
		is_premium = bool(quality)
	elif quality is String:
		is_premium = str(quality) == "premium"
	elif quality is float or quality is int:
		is_premium = float(quality) > 1.0
	var ctx := {"premium": is_premium}
	var res: Dictionary = n.apply_wine(wine_id, ctx)
	var out: Dictionary = {"applied": [], "heal": 0, "mp": 0, "buff": {}, "burn_next": 0, "notes": [], "error": ""}
	if not bool(res.get("ok", false)):
		out["error"] = str(res.get("reason", ""))
		return out
	out["applied"].append(str(res.get("effect_type", "")))
	out["buff"] = n.get_buffs()
	out["burn_next"] = n.pending_burn()
	out["premium"] = bool(res.get("premium", false))
	out["effect_type"] = str(res.get("effect_type", ""))
	out["value"] = float(res.get("value", 0.0))
	out["duration"] = float(res.get("duration", 0.0))
	return out


