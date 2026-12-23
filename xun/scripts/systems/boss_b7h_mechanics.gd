## BossB7hMechanics 第七章章末终章 Boss「淮」专属机制控制器
## 口径依据：《醺·第七章章末终章Boss「淮」设定定稿》（v1.0，2026-12-22）。
## 数据驱动：阶段阈值读 bosses.csv b7h 行（100/66/33）；机制参数与招式表读 boss_b7h_mech.csv。
## 控制器只跑状态机与回执，不直接改战斗公式；伤害/受击/魂火落地由 BattleManager 接入。
## 已定稿规则：三阶段（显形/定则/封坛）、癫狂琉璃盏、魂浴、阶段二魂火、防反计数、压祟句 5 秒锁、
## 阶段三封坛（封禁条归零即胜）。未定稿数值（倍率/前摇/冷却/范围/掉落属性等）只保留占位字段，不编造。

extends RefCounted
class_name BossB7hMechanics

const B7H_ID := "b7h"
const MOVE_PREFIX := "move."

var boss_id: String = ""
var chapter: int = 7
var _dt: Node = null
var _mech: Dictionary = {}
var _moves: Dictionary = {}
var _move_order: Array[String] = []

## 阶段 1/2/3（显形 / 定则 / 封坛）；阶段二 66% 或开战满 600 秒，先到先算。
var phase: int = 1
var phase2_pct: float = 66.0
var phase3_pct: float = 33.0
var phase2_time_limit: float = 600.0
var phase2_forced_by_time: bool = false
var elapsed: float = 0.0
var _phase2_reached: bool = false
var _phase3_reached: bool = false

# —— 癫狂琉璃盏 ——
var lantern_max: int = 6
var lantern_hp: int = 6
var lantern_broken: bool = false
var lantern_exposed: bool = false
var unbroken_damage_reduction_pct: float = 45.0
var broken_taken_bonus_pct: float = 25.0
var lantern_cost_normal: int = 1
var lantern_cost_skill: int = 1
var lantern_cost_ultimate: int = 4

# —— 魂浴（开局全局常驻）——
var soul_bath_active: bool = true
var miss_chance: float = 0.35
var madness_duration: float = 300.0
var madness_timer: float = 0.0
var hit_stun_normal: float = 0.45
var hit_stun_madness: float = 0.6

# —— 魂火（阶段二起，命中后持续到战斗结束）——
var soul_fire_active: bool = false
var soul_fire_dps_pct: float = 0.5
var soul_fire_taken_bonus_pct: float = 25.0
var _soul_fire_pool: float = 0.0

# —— 防反（计数可记录/触发；细节待补，不编伤害与招式）——
var counter_block_needed: int = 4
var counter_iframe_needed: int = 4
var block_count: int = 0
var iframe_count: int = 0
var counter_triggered: bool = false
var counter_trigger_source: String = ""

# —— 压祟句「三声别动，四声再退」：5 秒不能虚化/不能召分身 ——
var press_lock_sec: float = 5.0
var press_lock_remaining: float = 0.0

# —— 阶段三封坛 ——
var sealed: bool = false


func _init(data_tables: Node = null) -> void:
	_dt = data_tables


## 按 boss_id 装载 bosses.csv 阈值与 boss_b7h_mech.csv 参数/招式；缺表走兜底默认值。
func configure(id: String, data_tables: Node = null) -> void:
	boss_id = id
	if data_tables != null:
		_dt = data_tables
	_mech.clear()
	_moves.clear()
	_move_order.clear()
	phase = 1
	_phase2_reached = false
	_phase3_reached = false
	phase2_forced_by_time = false
	elapsed = 0.0
	chapter = 7
	phase2_pct = 66.0
	phase3_pct = 33.0
	if _dt != null:
		if _dt.has_table("bosses"):
			var boss_row: Dictionary = _dt.get_row("bosses", boss_id, "id")
			if not boss_row.is_empty():
				chapter = _dt.to_int(boss_row.get("chapter", chapter), chapter)
				phase2_pct = _dt.to_number(boss_row.get("phase2_hp", phase2_pct), phase2_pct)
				phase3_pct = _dt.to_number(boss_row.get("phase3_hp", phase3_pct), phase3_pct)
		if _dt.has_table("boss_b7h_mech"):
			for r in _dt.get_table("boss_b7h_mech"):
				if str(r.get("boss_id", "")).strip_edges() != boss_id:
					continue
				var m: String = str(r.get("mechanic", "")).strip_edges()
				if m == "":
					continue
				if m.begins_with(MOVE_PREFIX):
					_register_move(m, r)
				else:
					_mech[m] = {
						"value": r.get("value", ""),
						"unit": str(r.get("unit", "")),
						"desc": str(r.get("desc", "")),
					}
	# 从表值刷新定稿参数（缺键回落定稿常量）
	lantern_max = maxi(1, int(round(mech_param("lantern_durability", 6.0))))
	lantern_hp = lantern_max
	lantern_broken = false
	lantern_exposed = false
	unbroken_damage_reduction_pct = mech_param("unbroken_lantern_damage_reduction", 45.0)
	broken_taken_bonus_pct = mech_param("broken_lantern_taken_bonus", 25.0)
	lantern_cost_normal = maxi(1, int(round(mech_param("lantern_cost_normal", 1.0))))
	lantern_cost_skill = maxi(1, int(round(mech_param("lantern_cost_skill", 1.0))))
	lantern_cost_ultimate = maxi(1, int(round(mech_param("lantern_cost_ultimate", 4.0))))
	soul_bath_active = mech_param("soul_bath_always_on", 1.0) > 0.5
	miss_chance = clampf(mech_param("soul_bath_miss", 35.0) / 100.0, 0.0, 1.0)
	madness_duration = mech_param("madness_duration", 300.0)
	madness_timer = 0.0
	hit_stun_normal = mech_param("hit_stun_normal", 0.45)
	hit_stun_madness = mech_param("hit_stun_madness", 0.6)
	phase2_time_limit = mech_param("phase2_trigger_time", 600.0)
	soul_fire_dps_pct = mech_param("soul_fire_dps_pct", 0.5)
	soul_fire_taken_bonus_pct = mech_param("soul_fire_taken_bonus", 25.0)
	soul_fire_active = false
	_soul_fire_pool = 0.0
	counter_block_needed = maxi(1, int(round(mech_param("counter_block_needed", 4.0))))
	counter_iframe_needed = maxi(1, int(round(mech_param("counter_iframe_needed", 4.0))))
	block_count = 0
	iframe_count = 0
	counter_triggered = false
	counter_trigger_source = ""
	press_lock_sec = mech_param("press_lock_sec", 5.0)
	press_lock_remaining = 0.0
	sealed = false


func _register_move(mechanic_key: String, row: Dictionary) -> void:
	var key: String = mechanic_key.substr(MOVE_PREFIX.length())
	var desc: String = str(row.get("desc", ""))
	var fields: Dictionary = {"trigger": "", "action": "", "note": "", "params": ""}
	for part in desc.split("｜"):
		var p: String = str(part).strip_edges()
		if p == "":
			continue
		var idx: int = p.find("：")
		if idx <= 0:
			idx = p.find(":")
		if idx <= 0:
			continue
		var label: String = p.substr(0, idx).strip_edges()
		var val: String = p.substr(idx + 1).strip_edges()
		match label:
			"触发":
				fields["trigger"] = val
			"动作":
				fields["action"] = val
			"备注":
				fields["note"] = val
			"数值":
				fields["params"] = val
	var trigger_txt: String = str(fields.get("trigger", ""))
	var params_txt: String = str(fields.get("params", ""))
	var placeholder: bool = params_txt.contains("待补") or trigger_txt.contains("待补") or trigger_txt.contains("待原案作者补")
	_moves[key] = {
		"id": key,
		"mechanic": mechanic_key,
		"name": str(row.get("value", key)),
		"phase": int(round(_num(row.get("phase", 1), 1.0))),
		"trigger": trigger_txt,
		"action": str(fields.get("action", "")),
		"note": str(fields.get("note", "")),
		"params": params_txt,
		"placeholder": placeholder,
		"order": _move_order.size(),
	}
	_move_order.append(key)


func _num(v: Variant, fallback: float) -> float:
	if v is int or v is float:
		return float(v)
	if v is String:
		var s: String = (v as String).strip_edges()
		if s.is_valid_float():
			return float(s)
	return fallback


## 取机制参数数值；CSV 缺键返回 fallback。
func mech_param(mechanic: String, fallback: float = 0.0) -> float:
	var m: Dictionary = _mech.get(mechanic, {})
	if m.is_empty():
		return fallback
	return _num(m.get("value", fallback), fallback)


## 取机制参数原始行（含 value/unit/desc）；缺键返回空字典。
func mech_row(mechanic: String) -> Dictionary:
	return (_mech.get(mechanic, {}) as Dictionary).duplicate(true)


func describe(mechanic: String) -> String:
	var m: Dictionary = _mech.get(mechanic, {})
	return str(m.get("desc", ""))


func is_b7h() -> bool:
	return boss_id == B7H_ID


# ————————————————————————————— 招式表（数据驱动 + 占位结构） ———————————————

## 取招式（key 支持 "p1.s1" 或 "move.p1.s1"）；缺失返回空字典。
func get_move(key: String) -> Dictionary:
	var k: String = key
	if k.begins_with(MOVE_PREFIX):
		k = k.substr(MOVE_PREFIX.length())
	return (_moves.get(k, {}) as Dictionary).duplicate(true)


## 指定阶段可用招式列表（按表中顺序）；阶段三沿用阶段二招式并含封坛收束行。
func moves_for_phase(phase_num: int) -> Array:
	var out: Array = []
	for key in _move_order:
		var mv: Dictionary = _moves.get(key, {})
		if mv.is_empty():
			continue
		var mp: int = int(mv.get("phase", 1))
		if phase_num >= 3:
			if mp == 2:
				out.append(mv.duplicate(true))
		elif mp == phase_num:
			out.append(mv.duplicate(true))
	return out


func move_names_for_phase(phase_num: int) -> Array:
	var names: Array = []
	for mv in moves_for_phase(phase_num):
		names.append(str(mv.get("name", "")))
	return names


func is_vanish_move(key: String) -> bool:
	var k: String = key.substr(MOVE_PREFIX.length()) if key.begins_with(MOVE_PREFIX) else key
	return k == "p2.s1"


func is_summon_move(key: String) -> bool:
	var k: String = key.substr(MOVE_PREFIX.length()) if key.begins_with(MOVE_PREFIX) else key
	return k == "p1.s2" or k == "p1.s3"


## 行动是否受压祟句锁定（不能虚化 / 不能召分身）。
func can_use_move(key: String) -> bool:
	if is_vanish_move(key) and not can_vanish():
		return false
	if is_summon_move(key) and not can_summon_clone():
		return false
	return true


# ————————————————————————————— 每帧推进 ———————————————————————————————

## 每帧推进，返回事件回执：{phase_changed, phase, soul_fire_damage, sealed, phase2_forced_by_time}。
## hp_pct 为当前血量百分比 0–100；player_max_hp 用于魂火 DoT 折算（0 则不结算 DoT）。
func tick(delta: float, hp_pct: float, player_max_hp: float = 0.0) -> Dictionary:
	var events: Dictionary = {
		"phase_changed": false,
		"phase": phase,
		"soul_fire_damage": 0,
		"sealed": sealed,
		"phase2_forced_by_time": phase2_forced_by_time,
	}
	if delta <= 0.0:
		return events
	elapsed += delta
	if madness_timer > 0.0:
		madness_timer = maxf(0.0, madness_timer - delta)
	if press_lock_remaining > 0.0:
		press_lock_remaining = maxf(0.0, press_lock_remaining - delta)
	var prev_phase: int = phase
	_update_phase(hp_pct)
	events["phase_changed"] = phase != prev_phase
	events["phase"] = phase
	events["phase2_forced_by_time"] = phase2_forced_by_time
	if soul_fire_active and player_max_hp > 0.0:
		_soul_fire_pool += player_max_hp * (soul_fire_dps_pct / 100.0) * delta
		var whole: int = int(floor(_soul_fire_pool))
		if whole > 0:
			_soul_fire_pool -= float(whole)
			events["soul_fire_damage"] = whole
	return events


## 按血量百分比与开战时长推进阶段（先到先算；进入二/三阶段后不回退）。
func _update_phase(hp_pct: float) -> void:
	if hp_pct <= phase3_pct:
		_phase2_reached = true
		_phase3_reached = true
	elif hp_pct <= phase2_pct:
		_phase2_reached = true
	elif not _phase2_reached and elapsed >= phase2_time_limit:
		_phase2_reached = true
		phase2_forced_by_time = true
	if _phase3_reached:
		phase = 3
	elif _phase2_reached:
		phase = 2
	else:
		phase = 1


## 外部（战斗层）在每次结算玩家伤害前同步当前血量用：只更新阶段，不计时。
func sync_hp(hp_pct: float) -> void:
	_update_phase(hp_pct)


# ————————————————————————————— 癫狂琉璃盏 ———————————————————————————————

func set_lantern_exposed(exposed: bool) -> void:
	lantern_exposed = exposed


## 未破灯：无法陷入硬直；破灯后恢复可硬直（具体硬直表现待补，仅回执状态）。
func is_stagger_immune() -> bool:
	return not lantern_broken


## 未破灯 45% 减伤（乘算），破灯永久改受伤 +25%。
func boss_damage_taken_mult() -> float:
	if lantern_broken:
		return 1.0 + broken_taken_bonus_pct / 100.0
	return 1.0 - unbroken_damage_reduction_pct / 100.0


## 主角命中琉璃盏：仅在出招露出时可打；普攻/技能 −1，大招 −4；归零即碎且本场不可逆。
## attack_kind: "normal" / "skill" / "active" / "ult" / "ultimate"；其他（如 dot）不扣耐久。
func player_hit_lantern(attack_kind: String, exposed: bool) -> Dictionary:
	if lantern_broken:
		return {"hit": false, "broken": true, "hp": 0, "reason": "already_broken"}
	if not exposed:
		return {"hit": false, "broken": false, "hp": lantern_hp, "reason": "not_exposed"}
	var cost: int = lantern_cost(attack_kind)
	if cost <= 0:
		return {"hit": false, "broken": false, "hp": lantern_hp, "reason": "unsupported_kind"}
	lantern_hp = maxi(0, lantern_hp - cost)
	if lantern_hp <= 0:
		lantern_broken = true
		return {"hit": true, "broken": true, "hp": 0, "reason": "broken"}
	return {"hit": true, "broken": false, "hp": lantern_hp, "reason": ""}


func lantern_cost(attack_kind: String) -> int:
	match attack_kind:
		"ult", "ultimate":
			return lantern_cost_ultimate
		"skill", "active":
			return lantern_cost_skill
		"normal":
			return lantern_cost_normal
	return 0


# ————————————————————————————— 魂浴 / 癫狂 / 魂火 ———————————————————————————————

## 魂浴：主角所有伤害 35% 概率 miss。roll 取值 [0, 1)。
func roll_player_miss(roll: float) -> bool:
	if not soul_bath_active:
		return false
	return roll < miss_chance


## 被淮命中：进入/刷新癫狂 300 秒；阶段二起同时进入魂火。
func on_boss_hit_lands() -> Dictionary:
	madness_timer = madness_duration
	if phase >= 2:
		soul_fire_active = true
	return {
		"madness_refreshed": true,
		"madness_timer": madness_timer,
		"soul_fire_active": soul_fire_active,
	}


func is_madness_active() -> bool:
	return madness_timer > 0.0


## 主角受击硬直时长：癫狂期间 0.6 秒，常态 0.45 秒。
func player_hit_stun_time() -> float:
	return hit_stun_madness if is_madness_active() else hit_stun_normal


## 魂火期间主角受到伤害 +25%（独立 DoT 的持续伤害见 tick）。
func player_damage_taken_mult() -> float:
	if soul_fire_active:
		return 1.0 + soul_fire_taken_bonus_pct / 100.0
	return 1.0


# ————————————————————————————— 防反计数 ———————————————————————————————

func notify_player_block() -> Dictionary:
	if counter_triggered:
		return {"triggered": false, "count": block_count, "needed": counter_block_needed, "source": ""}
	block_count += 1
	if block_count >= counter_block_needed:
		counter_triggered = true
		counter_trigger_source = "block"
		return {"triggered": true, "count": block_count, "needed": counter_block_needed, "source": "block", "details": "pending"}
	return {"triggered": false, "count": block_count, "needed": counter_block_needed, "source": ""}


func notify_player_iframe() -> Dictionary:
	if counter_triggered:
		return {"triggered": false, "count": iframe_count, "needed": counter_iframe_needed, "source": ""}
	iframe_count += 1
	if iframe_count >= counter_iframe_needed:
		counter_triggered = true
		counter_trigger_source = "iframe"
		return {"triggered": true, "count": iframe_count, "needed": counter_iframe_needed, "source": "iframe", "details": "pending"}
	return {"triggered": false, "count": iframe_count, "needed": counter_iframe_needed, "source": ""}


func counter_state() -> Dictionary:
	return {
		"block_count": block_count,
		"iframe_count": iframe_count,
		"block_needed": counter_block_needed,
		"iframe_needed": counter_iframe_needed,
		"triggered": counter_triggered,
		"source": counter_trigger_source,
		"details": "pending",
	}


# ————————————————————————————— 压祟句 ———————————————————————————————

## 压祟句生效：5 秒内不能虚化、不能召分身（时长读 CSV）。
func apply_press_lock() -> void:
	press_lock_remaining = maxf(0.0, press_lock_sec)


func can_vanish() -> bool:
	return press_lock_remaining <= 0.0


func can_summon_clone() -> bool:
	return press_lock_remaining <= 0.0


# ————————————————————————————— 阶段三：封坛 ———————————————————————————————

## 伤害策略：前两阶段血量停在阶段三门口（不归零）；阶段三血条即封禁条，归零即封坛成功（不是击杀）。
## 返回 {damage, sealed, blocked, reason}。
func policy_damage(current_hp: int, max_hp: int, amount: int) -> Dictionary:
	if sealed:
		return {"damage": 0, "sealed": true, "blocked": true, "reason": "already_sealed"}
	var hp: int = maxi(0, current_hp)
	if max_hp > 0:
		sync_hp(float(hp) / float(max_hp) * 100.0)
	if phase < 3:
		var floor_hp: int = maxi(1, int(ceil(float(max_hp) * phase3_pct / 100.0)))
		if hp <= floor_hp:
			return {"damage": 0, "sealed": false, "blocked": true, "reason": "hp_floor"}
		var dmg: int = mini(maxi(1, amount), hp - floor_hp)
		return {"damage": dmg, "sealed": false, "blocked": dmg <= 0, "reason": ""}
	var seal_dmg: int = mini(maxi(1, amount), hp)
	if hp > 0 and seal_dmg >= hp:
		sealed = true
		return {"damage": seal_dmg, "sealed": true, "blocked": false, "reason": ""}
	return {"damage": seal_dmg, "sealed": false, "blocked": seal_dmg <= 0, "reason": ""}


func is_sealed() -> bool:
	return sealed


func notify_boss_defeated() -> void:
	pass


# ————————————————————————————— 存档往返 / 容错 ———————————————————————————————

func to_dict() -> Dictionary:
	return {
		"boss_id": boss_id, "phase": phase, "elapsed": elapsed,
		"phase2_reached": _phase2_reached, "phase3_reached": _phase3_reached,
		"phase2_forced_by_time": phase2_forced_by_time,
		"lantern_max": lantern_max, "lantern_hp": lantern_hp,
		"lantern_broken": lantern_broken, "lantern_exposed": lantern_exposed,
		"madness_timer": madness_timer, "soul_fire_active": soul_fire_active,
		"block_count": block_count, "iframe_count": iframe_count,
		"counter_triggered": counter_triggered, "counter_trigger_source": counter_trigger_source,
		"press_lock_remaining": press_lock_remaining, "sealed": sealed,
	}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	phase = clampi(_safe_int(d.get("phase", phase), phase), 1, 3)
	elapsed = _safe_float(d.get("elapsed", elapsed), elapsed)
	_phase2_reached = bool(d.get("phase2_reached", _phase2_reached or phase >= 2))
	_phase3_reached = bool(d.get("phase3_reached", _phase3_reached or phase >= 3))
	phase2_forced_by_time = bool(d.get("phase2_forced_by_time", phase2_forced_by_time))
	lantern_max = maxi(1, _safe_int(d.get("lantern_max", lantern_max), lantern_max))
	lantern_hp = clampi(_safe_int(d.get("lantern_hp", lantern_hp), lantern_hp), 0, lantern_max)
	lantern_broken = bool(d.get("lantern_broken", lantern_broken))
	lantern_exposed = bool(d.get("lantern_exposed", lantern_exposed))
	madness_timer = maxf(0.0, _safe_float(d.get("madness_timer", madness_timer), madness_timer))
	soul_fire_active = bool(d.get("soul_fire_active", soul_fire_active))
	block_count = maxi(0, _safe_int(d.get("block_count", block_count), block_count))
	iframe_count = maxi(0, _safe_int(d.get("iframe_count", iframe_count), iframe_count))
	counter_triggered = bool(d.get("counter_triggered", counter_triggered))
	counter_trigger_source = str(d.get("counter_trigger_source", counter_trigger_source))
	press_lock_remaining = maxf(0.0, _safe_float(d.get("press_lock_remaining", press_lock_remaining), press_lock_remaining))
	sealed = bool(d.get("sealed", sealed))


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