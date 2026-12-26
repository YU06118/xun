extends RefCounted

const GameConfig = preload("res://scripts/GameConfig.gd")

# VSlice-3D-7 战斗深度最小闭环：醉意/酒/格挡值/霸体/体力/灵力/高度带/暴击闪避。
# 只做状态与纯数值；具体命中与表现由 Main / PlayerController / BossEnemy 调用。

var tipsy: float = 0.0
var stamina: float = GameConfig.STAMINA_MAX
var mp: int = GameConfig.MP_MAX
var max_mp: int = GameConfig.MP_MAX
var _mp_frac: float = 0.0

var block_pips: int = 0
var block_gain_cd: float = 0.0
var block_idle_timer: float = 0.0
var block_decay_acc: float = 0.0
var block_break_timer: float = 0.0
var blocking: bool = false
var block_effect: float = 1.0
var block_hold_timer: float = 0.0
var block_feedback_timer: float = 0.0
var block_requires_release: bool = false
var block_exhausted: bool = false
var block_exhaust_count: int = 0
var block_break_count: int = 0
var block_last_stop_reason: String = ""
var last_block_event: Dictionary = {}
var parry_timer: float = 0.0
var parry_tier_armed: bool = false

var drink_slot: int = -1
var drink_timer: float = 0.0
var drink_finished_slot: int = -1
var wine_lure_timer: float = 0.0
var wine_counts: Array[int] = []
var skill_cd: Dictionary = {"q": 0.0, "e": 0.0, "ctrl": 0.0}
var sword_qi: int = 0

var attack_buff_timer: float = 0.0
var attack_buff_value: float = 0.0
var dodge_buff_timer: float = 0.0
var dodge_buff_value: float = 0.0

var stamina_regen_delay: float = 0.0
var stamina_flash_requested: bool = false
var tipsy_decay_acc: float = 0.0

var tipsy_gain_mult: float = 1.0
var liquor_capacity: float = 0.0
var crit_bonus_stat: float = 0.0
var dodge_bonus_stat: float = 0.0
var drunk_attack_bonus: float = 0.0
var stunned_damage_bonus: float = 0.0
var attack_mult_stat: float = 0.0
var tipsy_revision: int = 0
var tipsy_change_source: String = "none"
var tipsy_last_delta: int = 0

var last_attack_event: Dictionary = {}
var last_damage_event: Dictionary = {}
var last_height_event: Dictionary = {}
var last_tipsy_event: Dictionary = {}
var perfect_dodge_count: int = 0
var last_perfect_dodge: Dictionary = {}
var last_hit_feedback: Dictionary = {}
var empty_slot_events: Array[Dictionary] = []

var debug_force_crit: bool = false
var debug_force_no_crit: bool = false
var debug_force_dodge: bool = false
var debug_force_no_dodge: bool = false

var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()
	reset()

func reset() -> void:
	tipsy = 0.0
	stamina = GameConfig.STAMINA_MAX
	max_mp = GameConfig.MP_MAX
	mp = max_mp
	_mp_frac = 0.0
	block_pips = 0
	block_gain_cd = 0.0
	block_idle_timer = 0.0
	block_decay_acc = 0.0
	block_break_timer = 0.0
	blocking = false
	block_effect = 1.0
	block_hold_timer = 0.0
	block_feedback_timer = 0.0
	block_requires_release = false
	block_exhausted = false
	block_exhaust_count = 0
	block_break_count = 0
	block_last_stop_reason = ""
	last_block_event = {}
	parry_timer = 0.0
	parry_tier_armed = false
	drink_slot = -1
	drink_timer = 0.0
	drink_finished_slot = -1
	wine_lure_timer = 0.0
	skill_cd = {"q": 0.0, "e": 0.0, "ctrl": 0.0}
	sword_qi = 0
	attack_buff_timer = 0.0
	attack_buff_value = 0.0
	dodge_buff_timer = 0.0
	dodge_buff_value = 0.0
	stamina_regen_delay = 0.0
	stamina_flash_requested = false
	tipsy_decay_acc = 0.0
	tipsy_revision = 0
	tipsy_change_source = "none"
	tipsy_last_delta = 0
	last_attack_event = {}
	last_damage_event = {}
	last_height_event = {}
	last_tipsy_event = {}
	perfect_dodge_count = 0
	last_perfect_dodge = {}
	last_hit_feedback = {}
	empty_slot_events.clear()
	wine_counts.clear()
	for i in range(GameConfig.WINES.size()):
		wine_counts.append(GameConfig.WINE_DEFAULT_COUNT)
	_apply_default_loadout()

func _apply_default_loadout() -> void:
	tipsy_gain_mult = 1.0
	liquor_capacity = 0.0
	crit_bonus_stat = 0.0
	dodge_bonus_stat = 0.0
	drunk_attack_bonus = 0.0
	stunned_damage_bonus = 0.0
	attack_mult_stat = 0.0

func apply_bonuses(bonuses: Dictionary) -> void:
	_apply_default_loadout()
	if bonuses.is_empty():
		return
	attack_mult_stat = float(bonuses.get("attack_mult", 0.0))
	tipsy_gain_mult = float(bonuses.get("tipsy_gain_mult", 1.0))
	liquor_capacity = float(bonuses.get("liquor_capacity", 0.0))
	crit_bonus_stat = float(bonuses.get("crit_bonus", 0.0))
	dodge_bonus_stat = float(bonuses.get("dodge_bonus", 0.0))
	drunk_attack_bonus = float(bonuses.get("drunk_attack_bonus", 0.0))
	stunned_damage_bonus = float(bonuses.get("stunned_damage_bonus", 0.0))
	max_mp = GameConfig.MP_MAX + int(bonuses.get("mp_flat", 0))
	mp = max_mp

# ---------- 醉意 ----------

func tier() -> int:
	var t: int = 0
	for i in range(GameConfig.TIPSY_TIER_THRESHOLDS.size()):
		if int(round(tipsy)) >= int(GameConfig.TIPSY_TIER_THRESHOLDS[i]):
			t = i
	return t

func tier_name() -> String:
	return String(GameConfig.TIPSY_TIER_NAMES[tier()])

func tier_desc() -> String:
	return String(GameConfig.TIPSY_TIER_DESC[tier()])

func tipsy_attack_mult() -> float:
	return float(GameConfig.TIPSY_TIER_ATTACK[tier()])

func tipsy_speed_mult() -> float:
	return 1.0 + float(GameConfig.TIPSY_TIER_SPEED[tier()])

func tipsy_crit_bonus() -> float:
	return float(GameConfig.TIPSY_TIER_CRIT[tier()])

func hidden_reveal_level() -> int:
	var t: int = tier()
	if t >= GameConfig.TIPSY_HIDDEN_ALL_TIER:
		return 2
	if t >= GameConfig.TIPSY_HIDDEN_PARTIAL_TIER:
		return 1
	return 0

func add_tipsy(points: int, ignore_gain_reduction: bool = false) -> Dictionary:
	var before: int = tier()
	var before_value: int = int(round(tipsy))
	var amount: int = points
	if not ignore_gain_reduction:
		var reduction: float = clampf(liquor_capacity * GameConfig.LIQUOR_GAIN_REDUCTION_PER_POINT, 0.0, GameConfig.LIQUOR_GAIN_REDUCTION_CAP)
		var mult: float = maxf(tipsy_gain_mult, 0.0) * (1.0 - reduction)
		amount = int(round(float(points) * mult))
	amount = maxi(amount, 0)
	tipsy = clampf(tipsy + float(amount), 0.0, float(GameConfig.TIPSINESS_MAX))
	var after_value: int = int(round(tipsy))
	if after_value != before_value:
		tipsy_revision += 1
		tipsy_change_source = "gain"
		tipsy_last_delta = after_value - before_value
	var after: int = tier()
	var granted: bool = false
	if after >= GameConfig.TIPSY_PARRY_TIER and before < GameConfig.TIPSY_PARRY_TIER and not parry_tier_armed:
		parry_timer = maxf(parry_timer, GameConfig.TIPSY_PARRY_TIME)
		parry_tier_armed = true
		granted = true
	if after < GameConfig.TIPSY_PARRY_TIER:
		parry_tier_armed = false
	last_tipsy_event = {
		"gain": amount,
		"tier": after,
		"tier_name": String(GameConfig.TIPSY_TIER_NAMES[after]),
		"changed": after != before,
		"parry_granted": granted,
		"value": after_value,
	}
	return last_tipsy_event

func set_tipsy(value: int) -> void:
	var before_value: int = int(round(tipsy))
	tipsy = clampf(float(value), 0.0, float(GameConfig.TIPSINESS_MAX))
	var after_value: int = int(round(tipsy))
	if after_value != before_value:
		tipsy_revision += 1
		tipsy_change_source = "set"
		tipsy_last_delta = after_value - before_value
	if tier() < GameConfig.TIPSY_PARRY_TIER:
		parry_tier_armed = false

# ---------- 体力 / 灵力 ----------

func spend_stamina(cost: float) -> bool:
	if cost <= 0.0:
		return true
	if stamina + 0.0001 < cost:
		stamina_flash_requested = true
		return false
	stamina = maxf(0.0, stamina - cost)
	stamina_regen_delay = GameConfig.STAMINA_REGEN_DELAY
	return true

func stamina_ratio() -> float:
	return clampf(stamina / GameConfig.STAMINA_MAX, 0.0, 1.0)

func spend_mp(cost: int) -> bool:
	if cost <= 0:
		return true
	if mp < cost:
		return false
	mp -= cost
	return true

func mp_ratio() -> float:
	return clampf(float(mp) / float(max(max_mp, 1)), 0.0, 1.0)

# ---------- 格挡 / 霸体 ----------

func on_block_success() -> Dictionary:
	block_idle_timer = 0.0
	block_decay_acc = 0.0
	if block_break_timer > 0.0:
		return {"pip": block_pips, "break": false, "ignored": true}
	if block_gain_cd > 0.0:
		return {"pip": block_pips, "break": false, "ignored": true}
	block_pips = mini(block_pips + 1, GameConfig.BLOCK_MAX_PIPS)
	block_gain_cd = GameConfig.BLOCK_PIP_INTERVAL
	if block_pips >= GameConfig.BLOCK_MAX_PIPS:
		block_break_timer = GameConfig.BLOCK_BREAK_TIME
		blocking = false
		block_requires_release = true
		block_exhausted = false
		block_break_count += 1
		block_last_stop_reason = "break"
		return {"pip": block_pips, "break": true, "ignored": false}
	return {"pip": block_pips, "break": false, "ignored": false}

func ack_block_input_released() -> void:
	block_requires_release = false
	block_exhausted = false

func block_can_start() -> bool:
	return block_break_timer <= 0.0 and not block_requires_release and block_effect > 0.0001

func block_effect_mult() -> float:
	return clampf(block_effect, 0.0, 1.0)

func register_block_success(final_damage: int, effect: float) -> void:
	block_feedback_timer = GameConfig.BLOCK_FEEDBACK_TIME
	last_block_event = {
		"damage": final_damage,
		"effect": snappedf(effect, 0.01),
		"pips": block_pips,
		"front": true,
		"perfect": effect >= 0.99,
	}
	if block_pips >= GameConfig.BLOCK_MAX_PIPS:
		last_block_event["break"] = true

func register_perfect_dodge(source: String, remaining_invuln: float) -> void:
	perfect_dodge_count += 1
	last_perfect_dodge = {
		"source": source,
		"remaining_invuln": snappedf(remaining_invuln, 0.001),
		"window": GameConfig.PERFECT_DODGE_WINDOW,
		"count": perfect_dodge_count,
	}

func register_empty_slot(slot: int) -> void:
	empty_slot_events.append({"slot": slot, "time": Time.get_ticks_msec()})
	if empty_slot_events.size() > 12:
		empty_slot_events.pop_front()

func record_hit_feedback(damage: int, crit: bool, source: String) -> void:
	last_hit_feedback = {
		"damage": damage,
		"crit": crit,
		"source": source,
		"hitstop": GameConfig.HITSTOP_CRIT if crit else GameConfig.HITSTOP_SKILL,
		"shake": 1.0 if crit else 0.6,
		"flash": 0.14 if crit else 0.10,
	}

func break_ratio() -> float:
	if block_break_timer <= 0.0:
		return 0.0
	return clampf(block_break_timer / GameConfig.BLOCK_BREAK_TIME, 0.0, 1.0)

func can_act() -> bool:
	return block_break_timer <= 0.0 and drink_timer <= 0.0

# ---------- 酒 / 酒引 ----------

func wine_by_slot(slot: int) -> Dictionary:
	for w in GameConfig.WINES:
		if int(w.get("slot", 0)) == slot:
			return w
	return {}

func wine_index(slot: int) -> int:
	for i in range(GameConfig.WINES.size()):
		if int(GameConfig.WINES[i].get("slot", 0)) == slot:
			return i
	return -1

func request_drink(slot: int) -> Dictionary:
	var idx: int = wine_index(slot)
	if idx < 0:
		return {"ok": false, "reason": "no_wine"}
	if block_break_timer > 0.0:
		return {"ok": false, "reason": "break"}
	if drink_timer > 0.0:
		return {"ok": false, "reason": "drinking"}
	if wine_counts[idx] <= 0:
		return {"ok": false, "reason": "empty"}
	if not GameConfig.WINE_INFINITE:
		wine_counts[idx] -= 1
	drink_slot = slot
	drink_timer = GameConfig.DRINK_TIME
	drink_finished_slot = -1
	return {"ok": true, "wine": GameConfig.WINES[idx], "count": wine_counts[idx]}

func drink_progress() -> float:
	if drink_timer <= 0.0:
		return 0.0
	return clampf(1.0 - drink_timer / GameConfig.DRINK_TIME, 0.0, 1.0)

func interrupt_drink() -> bool:
	if drink_timer <= 0.0:
		return false
	drink_timer = 0.0
	drink_slot = -1
	drink_finished_slot = -1
	return true

func consume_finished_drink() -> int:
	var slot: int = drink_finished_slot
	drink_finished_slot = -1
	return slot

func apply_wine_effect(wine: Dictionary, player_max_hp: int, player_hp: int) -> Dictionary:
	var out: Dictionary = {"name": String(wine.get("name", "")), "heal": 0, "mp": 0, "buff": "", "tipsy": 0}
	var liquor_bonus: float = clampf(liquor_capacity * GameConfig.LIQUOR_HEAL_PER_POINT, 0.0, 0.50)
	var effect: String = String(wine.get("effect", ""))
	var value: float = float(wine.get("value", 0.0))
	if effect == "heal":
		out["heal"] = int(round(float(player_max_hp) * value * (1.0 + liquor_bonus)))
		out["hp_target"] = mini(player_max_hp, player_hp + int(out["heal"]))
	elif effect == "mp":
		var gain: int = int(round(float(max_mp) * value))
		mp = mini(max_mp, mp + gain)
		out["mp"] = gain
	elif effect == "attack":
		attack_buff_value = maxf(attack_buff_value, value)
		attack_buff_timer = maxf(attack_buff_timer, float(wine.get("duration", 0.0)))
		out["buff"] = "attack"
	elif effect == "dodge":
		dodge_buff_value = maxf(dodge_buff_value, value)
		dodge_buff_timer = maxf(dodge_buff_timer, float(wine.get("duration", 0.0)))
		out["buff"] = "dodge"
	var tipsy_result: Dictionary = add_tipsy(int(wine.get("tipsy", 0)))
	out["tipsy"] = int(tipsy_result.get("gain", 0))
	out["tier"] = int(tipsy_result.get("tier", 0))
	out["parry"] = bool(tipsy_result.get("parry_granted", false))
	wine_lure_timer = GameConfig.WINE_LURE_TIME
	return out

func has_wine_lure() -> bool:
	return wine_lure_timer > 0.0

# ---------- 技能 ----------

func skill_def(school_id: String, slot: String) -> Dictionary:
	var school: Dictionary = GameConfig.SKILLS.get(school_id, {})
	return school.get(slot, {})

func skill_cooldown(slot: String) -> float:
	return float(skill_cd.get(slot, 0.0))

func skill_ready(school_id: String, slot: String) -> bool:
	if slot == "ctrl":
		return not GameConfig.SKILL3_EMPTY
	if skill_def(school_id, slot).is_empty():
		return false
	if skill_cooldown(slot) > 0.0:
		return false
	return true

func try_start_skill(school_id: String, slot: String) -> Dictionary:
	if slot == "ctrl":
		return {"ok": false, "reason": "empty"}
	var def: Dictionary = skill_def(school_id, slot)
	if def.is_empty():
		return {"ok": false, "reason": "no_school"}
	if block_break_timer > 0.0 or drink_timer > 0.0:
		return {"ok": false, "reason": "state"}
	if skill_cooldown(slot) > 0.0:
		return {"ok": false, "reason": "cd"}
	var cost: int = int(def.get("mp", 0))
	if not spend_mp(cost):
		return {"ok": false, "reason": "mp"}
	skill_cd[slot] = float(def.get("cd", 1.0))
	return {"ok": true, "skill": def, "mp_cost": cost}

# ---------- 暴击 / 闪避 / 高度带 ----------

func crit_chance() -> float:
	return clampf(GameConfig.CRIT_BASE + crit_bonus_stat + tipsy_crit_bonus(), 0.0, GameConfig.CRIT_CAP)

func dodge_chance() -> float:
	return clampf(dodge_bonus_stat + dodge_buff_value, 0.0, GameConfig.DODGE_RATE_CAP)

func attack_multiplier() -> float:
	var m: float = 1.0 + tipsy_attack_mult()
	m *= 1.0 + attack_buff_value
	if tipsy >= 60.0:
		m *= 1.0 + drunk_attack_bonus
	return m

func stunned_multiplier() -> float:
	return 1.0 + stunned_damage_bonus

func roll_crit() -> bool:
	if debug_force_crit:
		return true
	if debug_force_no_crit:
		return false
	return _rng.randf() < crit_chance()

func roll_dodge() -> bool:
	if debug_force_dodge:
		return true
	if debug_force_no_dodge:
		return false
	return _rng.randf() < dodge_chance()

func crit_damage_mult() -> float:
	return GameConfig.CRIT_DAMAGE_MULT

func height_band_ok(tag: String, attacker_y: float, target_y: float) -> bool:
	var band: Vector2 = GameConfig.HEIGHT_BANDS.get(tag, Vector2(-99.0, 99.0))
	var rel: float = target_y - attacker_y
	var ok: bool = rel >= band.x - 0.0001 and rel <= band.y + 0.0001
	last_height_event = {
		"tag": tag,
		"relative_y": snappedf(rel, 0.0001),
		"min": band.x,
		"max": band.y,
		"ok": ok,
	}
	return ok

func record_attack_event(target: String, damage: int, crit: bool, tag: String, ok: bool, source: String = "attack") -> void:
	last_attack_event = {
		"source": source,
		"target": target,
		"damage": damage,
		"crit": crit,
		"height_tag": tag,
		"height_ok": ok,
	}

func record_damage_event(source: String, raw: int, final_amount: int, blocked: bool, parried: bool, dodged: bool) -> void:
	last_damage_event = {
		"source": source,
		"raw": raw,
		"final": final_amount,
		"blocked": blocked,
		"parried": parried,
		"dodged": dodged,
	}

# ---------- 每帧 ----------

func tick(delta: float, in_combat: bool, active: bool, _player: Node = null) -> Dictionary:
	var finished_slot: int = -1
	if block_gain_cd > 0.0:
		block_gain_cd = maxf(0.0, block_gain_cd - delta)
	if block_feedback_timer > 0.0:
		block_feedback_timer = maxf(0.0, block_feedback_timer - delta)
	if parry_timer > 0.0:
		parry_timer = maxf(0.0, parry_timer - delta)
	if block_break_timer > 0.0:
		block_break_timer = maxf(0.0, block_break_timer - delta)
		blocking = false
		block_effect = 0.0
		if block_break_timer <= 0.0:
			block_pips = 0
			block_gain_cd = 0.0
			block_effect = 1.0
			block_hold_timer = 0.0
	else:
		if blocking:
			block_hold_timer = minf(GameConfig.BLOCK_HOLD_DECAY_TIME, block_hold_timer + delta)
		else:
			block_hold_timer = maxf(0.0, block_hold_timer - delta * (GameConfig.BLOCK_HOLD_DECAY_TIME / maxf(GameConfig.BLOCK_RECOVER_TIME, 0.01)))
		block_effect = clampf(1.0 - block_hold_timer / maxf(GameConfig.BLOCK_HOLD_DECAY_TIME, 0.01), 0.0, 1.0)
		if blocking and block_effect <= 0.0001:
			block_effect = 0.0
			blocking = false
			block_requires_release = true
			block_exhausted = true
			block_exhaust_count += 1
			block_last_stop_reason = "decay"
		if block_pips > 0 and not blocking:
			block_idle_timer += delta
			if block_idle_timer >= GameConfig.BLOCK_DECAY_DELAY:
				block_decay_acc += delta
				while block_decay_acc >= GameConfig.BLOCK_DECAY_INTERVAL and block_pips > 0:
					block_decay_acc -= GameConfig.BLOCK_DECAY_INTERVAL
					block_pips -= 1
		if blocking and block_pips > 0:
			block_idle_timer = 0.0
			block_decay_acc = 0.0

	if drink_timer > 0.0:
		drink_timer = maxf(0.0, drink_timer - delta)
		if drink_timer <= 0.0:
			finished_slot = drink_slot
			drink_finished_slot = drink_slot
			drink_slot = -1
	if wine_lure_timer > 0.0:
		wine_lure_timer = maxf(0.0, wine_lure_timer - delta)
	if attack_buff_timer > 0.0:
		attack_buff_timer = maxf(0.0, attack_buff_timer - delta)
		if attack_buff_timer <= 0.0:
			attack_buff_value = 0.0
	else:
		attack_buff_value = 0.0
	if dodge_buff_timer > 0.0:
		dodge_buff_timer = maxf(0.0, dodge_buff_timer - delta)
		if dodge_buff_timer <= 0.0:
			dodge_buff_value = 0.0
	else:
		dodge_buff_value = 0.0
	for slot in skill_cd.keys():
		skill_cd[slot] = maxf(0.0, float(skill_cd[slot]) - delta)

	if stamina_regen_delay > 0.0:
		stamina_regen_delay = maxf(0.0, stamina_regen_delay - delta)
	elif stamina < GameConfig.STAMINA_MAX:
		var rate: float = GameConfig.STAMINA_REGEN_COMBAT if in_combat else GameConfig.STAMINA_REGEN_IDLE
		stamina = minf(GameConfig.STAMINA_MAX, stamina + rate * delta)

	var mp_rate: float = GameConfig.MP_REGEN_COMBAT if in_combat else GameConfig.MP_REGEN_IDLE
	_mp_frac += mp_rate * delta
	if _mp_frac >= 1.0:
		var add: int = int(floor(_mp_frac))
		_mp_frac -= float(add)
		mp = mini(max_mp, mp + add)

	if active and drink_timer <= 0.0 and block_break_timer <= 0.0:
		var interval: float = GameConfig.TIPSY_DECAY_COMBAT if in_combat else GameConfig.TIPSY_DECAY_IDLE
		tipsy_decay_acc += delta
		while tipsy_decay_acc >= interval and tipsy > 0.0:
			tipsy_decay_acc -= interval
			var before_decay_value: int = int(round(tipsy))
			tipsy = maxf(0.0, tipsy - 1.0)
			var after_decay_value: int = int(round(tipsy))
			if after_decay_value != before_decay_value:
				tipsy_revision += 1
				tipsy_change_source = "decay"
				tipsy_last_delta = after_decay_value - before_decay_value
			if tier() < GameConfig.TIPSY_PARRY_TIER:
				parry_tier_armed = false
	return {"drink_finished": finished_slot, "tier": tier(), "hidden_level": hidden_reveal_level()}

# ---------- 给 HUD / Hy ----------

func get_hud_state(school_id: String, player_max_hp: int, player_hp: int) -> Dictionary:
	var skills: Array = []
	for slot in ["q", "e"]:
		var def: Dictionary = skill_def(school_id, slot)
		if def.is_empty():
			continue
		skills.append({
			"slot": slot,
			"key": "Q" if slot == "q" else "E",
			"name": String(def.get("name", "")),
			"cd": snappedf(skill_cooldown(slot), 0.01),
			"cd_max": float(def.get("cd", 0.0)),
			"mp": int(def.get("mp", 0)),
			"ready": skill_cooldown(slot) <= 0.0 and mp >= int(def.get("mp", 0)),
		})
	var wines: Array = []
	for i in range(GameConfig.WINES.size()):
		var w: Dictionary = GameConfig.WINES[i]
		wines.append({
			"slot": int(w.get("slot", 0)),
			"name": String(w.get("name", "")),
			"count": int(wine_counts[i]) if i < wine_counts.size() else 0,
			"desc": String(w.get("desc", "")),
		})
	return {
		"hp": player_hp,
		"hp_max": player_max_hp,
		"mp": mp,
		"mp_max": max_mp,
		"mp_ratio": mp_ratio(),
		"stamina": stamina,
		"stamina_max": GameConfig.STAMINA_MAX,
		"stamina_ratio": stamina_ratio(),
		"tipsy": int(round(tipsy)),
		"tipsy_tier": tier(),
		"tipsy_tier_name": tier_name(),
		"tipsy_desc": tier_desc(),
		"hidden_level": hidden_reveal_level(),
		"block_pips": block_pips,
		"block_max": GameConfig.BLOCK_MAX_PIPS,
		"block_break": block_break_timer,
		"blocking": blocking and block_effect > 0.0001,
		"block_effect": block_effect,
		"block_requires_release": block_requires_release,
		"block_exhausted": block_exhausted,
		"block_can_restart": block_can_start(),
		"block_stop_reason": block_last_stop_reason,
		"tipsy_changing": false,
		"tipsy_direction": 0,
		"tipsy_change_seq": tipsy_revision,
		"tipsy_change_source": tipsy_change_source,
		"parry": parry_timer,
		"drink_slot": drink_slot,
		"drink_progress": drink_progress(),
		"wine_lure": wine_lure_timer,
		"wines": wines,
		"skills": skills,
		"school_id": school_id,
		"sword_qi": sword_qi,
		"attack_buff": attack_buff_timer,
		"dodge_buff": dodge_buff_timer,
		"crit_chance": crit_chance(),
		"dodge_chance": dodge_chance(),
	}

func get_hooks() -> Dictionary:
	return {
		"tipsy": int(round(tipsy)),
		"tipsy_tier": tier(),
		"tipsy_tier_name": tier_name(),
		"tipsy_attack_mult": tipsy_attack_mult(),
		"tipsy_speed_mult": tipsy_speed_mult(),
		"hidden_reveal_level": hidden_reveal_level(),
		"stamina": snappedf(stamina, 0.01),
		"stamina_max": GameConfig.STAMINA_MAX,
		"stamina_ratio": snappedf(stamina_ratio(), 0.0001),
		"stamina_insufficient": stamina_flash_requested,
		"mp": mp,
		"mp_max": max_mp,
		"block_pips": block_pips,
		"block_max": GameConfig.BLOCK_MAX_PIPS,
		"block_break_timer": snappedf(block_break_timer, 0.01),
		"blocking": blocking and block_effect > 0.0001,
		"block_effect": snappedf(block_effect, 0.01),
		"block_hold_decay_time": GameConfig.BLOCK_HOLD_DECAY_TIME,
		"block_recover_time": GameConfig.BLOCK_RECOVER_TIME,
		"block_rearm_delay": GameConfig.BLOCK_REARM_DELAY,
		"block_effect_ratio": snappedf(block_effect, 0.0001),
		"block_decay_remaining": snappedf(maxf(0.0, (1.0 - block_effect) * GameConfig.BLOCK_HOLD_DECAY_TIME) if blocking else 0.0, 0.01),
		"block_requires_release": block_requires_release,
		"block_exhausted": block_exhausted,
		"block_can_restart": block_can_start(),
		"block_last_stop_reason": block_last_stop_reason,
		"block_exhaust_count": block_exhaust_count,
		"block_break_count": block_break_count,
		"block_feedback_timer": snappedf(block_feedback_timer, 0.01),
		"last_block_event": last_block_event.duplicate(true),
		"tipsy_revision": tipsy_revision,
		"tipsy_change_source": tipsy_change_source,
		"tipsy_last_delta": tipsy_last_delta,
		"perfect_dodge_count": perfect_dodge_count,
		"last_perfect_dodge": last_perfect_dodge.duplicate(true),
		"last_hit_feedback": last_hit_feedback.duplicate(true),
		"empty_slot_events": empty_slot_events.duplicate(true),
		"parry_timer": snappedf(parry_timer, 0.01),
		"drink_slot": drink_slot,
		"drink_timer": snappedf(drink_timer, 0.01),
		"drink_progress": snappedf(drink_progress(), 0.01),
		"wine_lure_timer": snappedf(wine_lure_timer, 0.01),
		"wine_counts": wine_counts.duplicate(),
		"skill_cooldowns": skill_cd.duplicate(),
		"sword_qi": sword_qi,
		"attack_buff_timer": snappedf(attack_buff_timer, 0.01),
		"dodge_buff_timer": snappedf(dodge_buff_timer, 0.01),
		"crit_chance": snappedf(crit_chance(), 0.0001),
		"dodge_chance": snappedf(dodge_chance(), 0.0001),
		"last_attack_event": last_attack_event.duplicate(true),
		"last_damage_event": last_damage_event.duplicate(true),
		"last_height_event": last_height_event.duplicate(true),
		"last_tipsy_event": last_tipsy_event.duplicate(true),
	}
