extends RefCounted

const GameConfig = preload("res://scripts/GameConfig.gd")

signal rule_collected(rule_id: String)
signal annotation_changed(rule_id: String, annotation: String)
signal violation_triggered(rule_id: String, reason: String)
signal mark_stacked(rule_id: String, timer: float)
signal mark_compressed(remaining: float)
signal warn_stage_changed(stage: int)
signal lost_soul_started()
signal lost_soul_ended()
signal temple_cleared()
signal narrator_changed(speaker: String, text: String, tag: String)

const RULES: Array[Dictionary] = [
	{
		"id": "R1-01",
		"text": "白天别信活人，晚上别信假人。",
		"source": "祠堂告示（实体文字）",
		"first_seen": "祠堂告示牌（村中）",
		"evidence": ["祠堂告示第 1 条", "菸劇：白天跟人走、夜里跟假人走，都是嫌命长。", "入夜后村口灯笼全变红"],
		"judgement": "白天按 F 跟村民走（信活人），或夜晚按 F 跟假人走（信假人）",
		"cost": "叠 1 层失魂暗记（到达延迟后爆发失魂 60 秒）",
	},
	{
		"id": "R1-02",
		"text": "天黑别出门，听到有人叫你名字也别应。",
		"source": "祠堂告示（实体文字）",
		"first_seen": "祠堂告示牌（村中）",
		"evidence": ["祠堂告示第 2 条", "天黑后村口会响铃", "菸劇：半夜有人喊你名字，别回头，也别答应。"],
		"judgement": "夜晚按 F 天黑出门，或夜晚按 F 应答叫名",
		"cost": "叠 1 层失魂暗记（到达延迟后爆发失魂 60 秒）",
	},
	{
		"id": "R1-03",
		"text": "别喝别吃村里的东西。",
		"source": "陈老栓口传（NPC）",
		"first_seen": "陈老栓（村口）",
		"evidence": ["陈老栓：村里的供品别碰", "酒糟池边有吃剩的供果", "菸劇：嘴馋就把命搭进去。"],
		"judgement": "按 F 吃村里的供品（任意时段都算）",
		"cost": "叠 1 层失魂暗记（到达延迟后爆发失魂 60 秒）",
	},
	{
		"id": "R1-04",
		"text": "一进村看到第二个月亮，就往上跑。",
		"source": "陈老栓口传（NPC）",
		"first_seen": "陈老栓（村口）",
		"evidence": ["陈老栓：看到第二个月亮就往高处跑", "祠堂屋顶与房梁是附近的高处", "菸劇：月亮不对劲时，别站地上。"],
		"judgement": "Boss 封坛阶段第二个月亮砸地时，未站在房梁/高处安全区（月砸伤害大于 0）",
		"cost": "叠 1 层失魂暗记（到达延迟后爆发失魂 60 秒）",
	},
]

var rules: Array[Dictionary] = []
var delay_override: float = -1.0

var last_violated_rule_id: String = ""
var last_violation_reason: String = ""
var last_violation_feedback_timer: float = 0.0
var violation_flash_rule_id: String = ""
var violation_count: int = 0
var violation_log: Array[Dictionary] = []

var mark_layers: int = 0
var mark_rule_id: String = ""
var mark_reason: String = ""
var mark_timer: float = 0.0
var mark_total: float = 0.0
var mark_base_delay: float = 0.0
var mark_pip2_halved: bool = false
var mark_compressed_count: int = 0
var mark_stack_count: int = 0
var last_burst_rule_id: String = ""

var warn_stage: int = 0
var warn_stage1_active: bool = false
var warn_stage2_active: bool = false
var warn_stage3_active: bool = false
var warn_anomaly_played: bool = false
var warn_stage1_time: float = GameConfig.RETRIBUTION_WARN_STAGE1_TIME
var warn_stage2_time: float = GameConfig.RETRIBUTION_WARN_STAGE2_TIME
var warn_stage3_time: float = GameConfig.RETRIBUTION_WARN_STAGE3_TIME

var lost_soul_active: bool = false
var lost_soul_timer: float = 0.0
var lost_soul_total: float = 0.0
var lost_soul_burst_count: int = 0
var lost_soul_spawn_specs: Array[Dictionary] = []

var temple_clear_count: int = 0
var temple_last_result: String = ""

var narrator_speaker: String = GameConfig.NARRATOR_SPEAKER
var narrator_line: String = ""
var narrator_tag: String = ""
var narrator_line_timer: float = 0.0
var narrator_history: Array[Dictionary] = []

func _init() -> void:
	reset_all()

func reset_all() -> void:
	rules = _build_rules()
	delay_override = -1.0
	last_violated_rule_id = ""
	last_violation_reason = ""
	last_violation_feedback_timer = 0.0
	violation_flash_rule_id = ""
	violation_count = 0
	violation_log.clear()
	mark_layers = 0
	mark_rule_id = ""
	mark_reason = ""
	mark_timer = 0.0
	mark_total = 0.0
	mark_base_delay = 0.0
	mark_pip2_halved = false
	mark_compressed_count = 0
	mark_stack_count = 0
	last_burst_rule_id = ""
	_reset_warn_fields()
	lost_soul_active = false
	lost_soul_timer = 0.0
	lost_soul_total = 0.0
	lost_soul_burst_count = 0
	lost_soul_spawn_specs.clear()
	temple_clear_count = 0
	temple_last_result = ""
	narrator_speaker = GameConfig.NARRATOR_SPEAKER
	narrator_line = ""
	narrator_tag = ""
	narrator_line_timer = 0.0
	narrator_history.clear()

func _build_rules() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for def in RULES:
		var r: Dictionary = def.duplicate(true)
		r["collected"] = false
		r["annotation"] = GameConfig.RULEBOOK_ANNOTATIONS[0]
		r["triggered"] = false
		r["trigger_count"] = 0
		r["last_reason"] = ""
		out.append(r)
	return out

func _find_rule_index(rule_id: String) -> int:
	for i in range(rules.size()):
		if str(rules[i].get("id", "")) == rule_id:
			return i
	return -1

func get_rule(rule_id: String) -> Dictionary:
	var idx: int = _find_rule_index(rule_id)
	return rules[idx] if idx >= 0 else {}

func get_rules() -> Array[Dictionary]:
	return rules

func get_rule_ids() -> Array[String]:
	var ids: Array[String] = []
	for r in rules:
		ids.append(str(r.get("id", "")))
	return ids

func get_collected_rules() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in rules:
		if bool(r.get("collected", false)):
			out.append(r)
	return out

func get_collected_count() -> int:
	var n: int = 0
	for r in rules:
		if bool(r.get("collected", false)):
			n += 1
	return n

func is_collected(rule_id: String) -> bool:
	var r: Dictionary = get_rule(rule_id)
	return bool(r.get("collected", false)) if not r.is_empty() else false

func collect_rule(rule_id: String) -> bool:
	var idx: int = _find_rule_index(rule_id)
	if idx < 0:
		return false
	if bool(rules[idx].get("collected", false)):
		return false
	rules[idx]["collected"] = true
	rule_collected.emit(rule_id)
	return true

func set_annotation(rule_id: String, annotation: String) -> bool:
	if not GameConfig.RULEBOOK_ANNOTATIONS.has(annotation):
		return false
	var idx: int = _find_rule_index(rule_id)
	if idx < 0 or not bool(rules[idx].get("collected", false)):
		return false
	if str(rules[idx].get("annotation", "")) == annotation:
		return true
	rules[idx]["annotation"] = annotation
	annotation_changed.emit(rule_id, annotation)
	return true

func set_annotation_index(rule_id: String, annotation_index: int) -> bool:
	if annotation_index < 0 or annotation_index >= GameConfig.RULEBOOK_ANNOTATIONS.size():
		return false
	return set_annotation(rule_id, GameConfig.RULEBOOK_ANNOTATIONS[annotation_index])

func cycle_annotation(rule_id: String) -> String:
	var r: Dictionary = get_rule(rule_id)
	if r.is_empty() or not bool(r.get("collected", false)):
		return ""
	var cur: String = str(r.get("annotation", GameConfig.RULEBOOK_ANNOTATIONS[0]))
	var idx: int = GameConfig.RULEBOOK_ANNOTATIONS.find(cur)
	var nxt: int = (idx + 1) % GameConfig.RULEBOOK_ANNOTATIONS.size()
	set_annotation_index(rule_id, nxt)
	return GameConfig.RULEBOOK_ANNOTATIONS[nxt]

func set_delay_override(value: float) -> void:
	delay_override = value

func set_warn_stage_times(stage1: float, stage2: float, stage3: float) -> void:
	warn_stage1_time = stage1
	warn_stage2_time = stage2
	warn_stage3_time = stage3

func set_narrator(text: String, tag: String = "", duration: float = 2.5) -> void:
	narrator_speaker = GameConfig.NARRATOR_SPEAKER
	narrator_line = text
	narrator_tag = tag if text != "" else ""
	narrator_line_timer = duration if text != "" else 0.0
	if text != "":
		narrator_history.append({"speaker": narrator_speaker, "text": text, "tag": narrator_tag})
		if narrator_history.size() > 40:
			narrator_history.pop_front()
	narrator_changed.emit(narrator_speaker, narrator_line, narrator_tag)

func _reset_warn_fields() -> void:
	warn_stage = 0
	warn_stage1_active = false
	warn_stage2_active = false
	warn_stage3_active = false
	warn_anomaly_played = false

func _calc_warn_stage() -> int:
	if mark_layers <= 0 or mark_timer <= 0.0:
		return 0
	if mark_timer <= warn_stage3_time:
		return 3
	if mark_timer <= warn_stage2_time:
		return 2
	if mark_timer <= warn_stage1_time:
		return 1
	return 0

func _update_warn_stage() -> void:
	var new_stage: int = _calc_warn_stage()
	warn_stage1_active = new_stage >= 1
	warn_stage2_active = new_stage >= 2
	warn_stage3_active = new_stage >= 3
	if new_stage > warn_stage:
		warn_stage = new_stage
		warn_stage_changed.emit(warn_stage)
	_maybe_play_anomaly()

func _maybe_play_anomaly() -> void:
	if warn_stage >= 3 and not warn_anomaly_played and mark_layers > 0 and last_violation_feedback_timer <= 0.0:
		warn_anomaly_played = true
		set_narrator(GameConfig.NARRATOR_PREBURST_ANOMALY, "preburst", 2.5)

func judge_rule(rule_id: String, reason: String, ctx: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {
		"violated": false,
		"ignored": "",
		"rule_id": rule_id,
		"reason": reason,
		"stacked": false,
		"compressed": false,
		"mark_layers": mark_layers,
		"mark_timer": mark_timer,
	}
	if bool(ctx.get("frenzy_active", false)):
		result["ignored"] = "frenzy"
		return result
	if not bool(ctx.get("rules_active", true)):
		result["ignored"] = "inactive"
		return result
	var idx: int = _find_rule_index(rule_id)
	if idx < 0:
		result["ignored"] = "unknown_rule"
		return result
	result["violated"] = true
	rules[idx]["triggered"] = true
	rules[idx]["trigger_count"] = int(rules[idx].get("trigger_count", 0)) + 1
	rules[idx]["last_reason"] = reason
	violation_count += 1
	last_violated_rule_id = rule_id
	last_violation_reason = reason
	last_violation_feedback_timer = GameConfig.RULE_VIOLATION_FEEDBACK_TIME
	violation_flash_rule_id = rule_id
	violation_log.append({"rule_id": rule_id, "reason": reason, "time_ms": Time.get_ticks_msec()})
	if violation_log.size() > 40:
		violation_log.pop_front()
	var line: String = str(GameConfig.NARRATOR_VIOLATION_LINES.get(rule_id, GameConfig.NARRATOR_VIOLATION_DEFAULT))
	set_narrator(line, "violation", 2.4)
	violation_triggered.emit(rule_id, reason)
	if mark_layers >= GameConfig.RETRIBUTION_MAX_LAYERS:
		var old_timer: float = mark_timer
		var new_timer: float = minf(old_timer, GameConfig.RETRIBUTION_RECUR_COMPRESS)
		mark_timer = new_timer
		result["compressed"] = true
		if new_timer < old_timer - 0.0001:
			mark_compressed_count += 1
			mark_compressed.emit(mark_timer)
		_update_warn_stage()
		result["mark_layers"] = mark_layers
		result["mark_timer"] = mark_timer
	else:
		var base_delay: float = GameConfig.RETRIBUTION_DELAY_DEFAULT
		if delay_override > 0.0:
			base_delay = delay_override
		var effective: float = base_delay
		var pip2: bool = int(ctx.get("recovery_pips", 0)) == 2
		if pip2:
			effective *= GameConfig.RETRIBUTION_PIP2_DELAY_MULT
		mark_layers = 1
		mark_rule_id = rule_id
		mark_reason = reason
		mark_base_delay = base_delay
		mark_total = effective
		mark_timer = effective
		mark_pip2_halved = pip2
		mark_stack_count += 1
		_reset_warn_fields()
		mark_stacked.emit(rule_id, effective)
		_update_warn_stage()
		result["stacked"] = true
		result["mark_layers"] = mark_layers
		result["mark_timer"] = mark_timer
	return result

func on_recovery_pips_changed(pips: int) -> void:
	if pips != 2 or mark_layers <= 0 or mark_pip2_halved:
		return
	mark_pip2_halved = true
	mark_timer *= GameConfig.RETRIBUTION_PIP2_DELAY_MULT
	mark_total = maxf(mark_timer, mark_total * GameConfig.RETRIBUTION_PIP2_DELAY_MULT)
	_update_warn_stage()

func tick(delta: float, ctx: Dictionary = {}) -> void:
	if last_violation_feedback_timer > 0.0:
		last_violation_feedback_timer = maxf(0.0, last_violation_feedback_timer - delta)
		if last_violation_feedback_timer <= 0.0:
			violation_flash_rule_id = ""
	if narrator_line_timer > 0.0:
		narrator_line_timer = maxf(0.0, narrator_line_timer - delta)
		if narrator_line_timer <= 0.0:
			narrator_line = ""
			narrator_tag = ""
			narrator_changed.emit(narrator_speaker, "", "")
	var rules_active: bool = bool(ctx.get("rules_active", true))
	var frenzy: bool = bool(ctx.get("frenzy_active", false))
	if rules_active and not frenzy and mark_layers > 0:
		mark_timer = maxf(0.0, mark_timer - delta)
		_update_warn_stage()
		if mark_timer <= 0.0:
			_burst_lost_soul()
	if rules_active and lost_soul_active:
		lost_soul_timer = maxf(0.0, lost_soul_timer - delta)
		if lost_soul_timer <= 0.0:
			_finish_lost_soul()

func _burst_lost_soul() -> void:
	var burst_rule: String = mark_rule_id
	mark_layers = 0
	mark_timer = 0.0
	mark_total = 0.0
	mark_rule_id = ""
	mark_reason = ""
	mark_pip2_halved = false
	last_burst_rule_id = burst_rule
	_reset_warn_fields()
	lost_soul_active = true
	lost_soul_total = GameConfig.LOST_SOUL_DURATION
	lost_soul_timer = lost_soul_total
	lost_soul_burst_count += 1
	lost_soul_spawn_specs.clear()
	for item in GameConfig.LOST_SOUL_SPAWN_PLAN:
		lost_soul_spawn_specs.append(item.duplicate())
	set_narrator(GameConfig.NARRATOR_LOST_SOUL_START, "lost_soul_start", 3.0)
	lost_soul_started.emit()

func _finish_lost_soul() -> void:
	if not lost_soul_active:
		return
	lost_soul_active = false
	lost_soul_timer = 0.0
	lost_soul_spawn_specs.clear()
	set_narrator(GameConfig.NARRATOR_LOST_SOUL_END, "lost_soul_end", 2.5)
	lost_soul_ended.emit()

func force_clear_mark() -> void:
	mark_layers = 0
	mark_timer = 0.0
	mark_total = 0.0
	mark_rule_id = ""
	mark_reason = ""
	mark_pip2_halved = false
	last_violation_feedback_timer = 0.0
	violation_flash_rule_id = ""
	_reset_warn_fields()

func force_clear_lost_soul() -> void:
	lost_soul_active = false
	lost_soul_timer = 0.0
	lost_soul_spawn_specs.clear()

func can_temple_clear() -> bool:
	return mark_layers > 0 and not lost_soul_active

func clear_mark_at_temple() -> Dictionary:
	if lost_soul_active:
		temple_last_result = "burst_cannot_clear"
		set_narrator(GameConfig.NARRATOR_TEMPLE_BURST, "temple", 2.2)
		return {"cleared": false, "reason": "burst_cannot_clear"}
	if mark_layers <= 0:
		temple_last_result = "no_mark"
		set_narrator(GameConfig.NARRATOR_TEMPLE_NONE, "temple", 1.8)
		return {"cleared": false, "reason": "no_mark"}
	force_clear_mark()
	temple_clear_count += 1
	temple_last_result = "cleared"
	set_narrator(GameConfig.NARRATOR_TEMPLE_CLEAR, "temple", 2.2)
	temple_cleared.emit()
	return {"cleared": true, "reason": "cleared"}

func get_retribution_state() -> Dictionary:
	return {
		"mark_layers": mark_layers,
		"mark_rule_id": mark_rule_id,
		"mark_reason": mark_reason,
		"mark_timer": mark_timer,
		"mark_total": mark_total,
		"mark_base_delay": mark_base_delay,
		"mark_pip2_halved": mark_pip2_halved,
		"mark_compressed_count": mark_compressed_count,
		"mark_stack_count": mark_stack_count,
		"last_violated_rule_id": last_violated_rule_id,
		"last_violation_reason": last_violation_reason,
		"last_violation_feedback_timer": last_violation_feedback_timer,
		"violation_flash_rule_id": violation_flash_rule_id,
		"violation_count": violation_count,
		"warn_stage": warn_stage,
		"warn_stage1_active": warn_stage1_active,
		"warn_stage2_active": warn_stage2_active,
		"warn_stage3_active": warn_stage3_active,
		"warn_anomaly_played": warn_anomaly_played,
		"lost_soul_active": lost_soul_active,
		"lost_soul_timer": lost_soul_timer,
		"lost_soul_total": lost_soul_total,
		"lost_soul_burst_count": lost_soul_burst_count,
		"lost_soul_spawn_specs": lost_soul_spawn_specs.duplicate(true),
		"temple_clear_available": can_temple_clear(),
		"temple_clear_count": temple_clear_count,
		"temple_last_result": temple_last_result,
		"narrator_speaker": narrator_speaker,
		"narrator_line": narrator_line,
		"narrator_tag": narrator_tag,
		"narrator_line_timer": narrator_line_timer,
	}

func get_hooks() -> Dictionary:
	var out: Dictionary = get_retribution_state()
	var rule_states: Array[Dictionary] = []
	for r in rules:
		rule_states.append({
			"id": r.get("id", ""),
			"text": r.get("text", ""),
			"source": r.get("source", ""),
			"first_seen": r.get("first_seen", ""),
			"evidence": r.get("evidence", []),
			"collected": bool(r.get("collected", false)),
			"annotation": r.get("annotation", ""),
			"triggered": bool(r.get("triggered", false)),
			"trigger_count": int(r.get("trigger_count", 0)),
			"last_reason": r.get("last_reason", ""),
		})
	out["zone_id"] = GameConfig.RULE_ZONE_ID
	out["rule_list"] = rule_states
	out["collected_count"] = get_collected_count()
	out["rule_count"] = rules.size()
	return out
