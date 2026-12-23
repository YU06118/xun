## RuleManager 自动加载（M2 实装）
## 规则簿收录、标注、祟域判定、暗记计时、报应爆发、土地庙消账、Boss 规则锁高亮。
## 规则原文、延迟、判定条件全部来自 data/rules/rules.csv，脚本不写死。
## G-3：提供 main/world 可调用的事件入账 API、剩余秒数与报应状态接口；暗记到期爆发为失魂态，
## 土地庙消账同时清暗记与失魂态；失魂效果参数按文档表5（画面变灰、醉意+15、受伤+20%，持续到消账）。
## 存档口径：收录/标注/暗记/失魂态同步进 GameState.flags["rules"]，随 SaveManager 统一序列化；
## 另提供 to_dict/from_dict 供测试往返与容错读取。

extends Node

signal rule_collected(rule_id: String)
signal mark_added(rule_id: String, due_sec: float)
signal penalty_burst(rule_id: String, penalty_id: String)
signal marks_cleared
## 暗记到期爆发为失魂态时发出（土地庙消账解除不发此信号）
signal soul_loss_started(rule_id: String, penalty_id: String)

## 标注合法值：未验证 / 存疑 / 照做 / 已划掉
const NOTE_VALID: Array[String] = ["unverified", "doubt", "follow", "crossed"]

const FLAG_KEY: String = "rules"

## 失魂（报应 P1_hunpo）效果参数：文档表5 R1-03 口径——画面变灰、醉意 +15、受伤 +20%，持续到消账。
## 表现层（player/fx）按旧 v13 口径仍读 legacy 倍率 1.0；这里只暴露参数，供 main/world 与后续模块接线。
const SOUL_LOSS_INTOX_GAIN: int = 15
const SOUL_LOSS_DAMAGE_MULT: float = 1.20
const SOUL_LOSS_GRAYSCALE: bool = true

var _collected: Dictionary = {}   # rule_id -> {note: String, chapter: int, violations: Array}
var _marks: Array = []            # {rule_id, penalty_id, due, chapter, event}
var _active_soul_losses: Array = []  # 已爆发未消账的失魂态 {rule_id, penalty_id, chapter, event}
var _unresolved: Array = []       # 无法解释的条件记录 {rule_id, trigger_cond}


func _ready() -> void:
	# 读档还原只走 GameState.state_restored 信号；启动时 flags 为空，不预读
	var gs := _game_state()
	if gs != null and not gs.state_restored.is_connected(_on_state_restored):
		gs.state_restored.connect(_on_state_restored)


func _on_state_restored() -> void:
	var gs := _game_state()
	if gs != null and gs.flags.has(FLAG_KEY):
		from_dict(gs.flags[FLAG_KEY])


## 首次收录返回 true；重复收录或表内无此规则返回 false
func collect_rule(rule_id: String, _source: String = "") -> bool:
	if rule_id == "" or _collected.has(rule_id):
		return false
	var row := _find_row(rule_id)
	if row.is_empty():
		return false
	_collected[rule_id] = {
		"note": "unverified",
		"chapter": int(row.get("chapter", 0)),
		"violations": [],
	}
	_sync()
	rule_collected.emit(rule_id)
	return true


## 标注；仅接受 NOTE_VALID 内的值；非法标注被拒绝（原标注不变）并返回 false
func set_note(rule_id: String, note: String) -> bool:
	if not _collected.has(rule_id) or not NOTE_VALID.has(note):
		return false
	_collected[rule_id]["note"] = note
	_sync()
	return true


## 合并 rules.csv 行 + 收录状态 + 标注 + 旁证 break_hint + 违反记录
func get_rule(rule_id: String) -> Dictionary:
	var row := _find_row(rule_id)
	if row.is_empty():
		return {}
	var out: Dictionary = row.duplicate()
	var entry: Dictionary = _collected.get(rule_id, {})
	out["collected"] = not entry.is_empty()
	out["note"] = str(entry.get("note", "unverified"))
	var violations: Array = []
	if not entry.is_empty():
		violations = (entry.get("violations", []) as Array).duplicate()
	out["violations"] = violations
	return out


## 是否已收录
func is_collected(rule_id: String) -> bool:
	return _collected.has(rule_id)


## 按章节列出已收录规则；chapter<0 列全部
func collected_rules(chapter: int = -1) -> Array:
	var out: Array = []
	for rule_id in _collected:
		var entry: Dictionary = _collected[rule_id]
		if chapter < 0 or int(entry.get("chapter", 0)) == chapter:
			out.append(get_rule(rule_id))
	return out


## 事件入账：按 rules.csv 的 trigger_event / trigger_cond / enforceable 叠暗记
func on_event(event_name: String, ctx: Dictionary) -> void:
	if event_name == "":
		return
	# 祟醒期间不叠暗记（§3.5.9）
	if _frenzy_active():
		return
	for row in _rules_rows():
		if str(row.get("trigger_event", "")) != event_name:
			continue
		var rule_id := str(row.get("rule_id", ""))
		if not _collected.has(rule_id):
			continue
		if str(row.get("enforceable", "true")) != "true":
			continue
		var cond_raw := str(row.get("trigger_cond", ""))
		var eval_res := _eval_cond(cond_raw, ctx)
		if not bool(eval_res.get("ok", false)):
			_record_unresolved(rule_id, cond_raw, str(eval_res.get("unknown", "")))
			continue
		if not bool(eval_res.get("matches", false)):
			continue
		_add_mark(row, event_name)


## 当前暗记列表（副本）
func get_marks() -> Array:
	return _marks.duplicate(true)


## 剩余暗记秒数：rule_id 为空取全部暗记的最大剩余；无暗记返回 0
func get_remaining_sec(rule_id: String = "") -> float:
	var best := 0.0
	for mark in _marks:
		if rule_id != "" and str(mark.get("rule_id", "")) != rule_id:
			continue
		best = max(best, float(mark.get("due", 0.0)))
	return best


## 是否处于失魂态（暗记已爆发、尚未土地庙消账）
func is_soul_loss_active() -> bool:
	return not _active_soul_losses.is_empty()


## 当前失魂态条目（副本）
func get_active_soul_losses() -> Array:
	return _active_soul_losses.duplicate(true)


## 失魂效果参数（文档表5）：醉意增量、受伤倍率、是否画面变灰
func get_soul_loss_params() -> Dictionary:
	return {
		"intox_gain": SOUL_LOSS_INTOX_GAIN,
		"damage_mult": SOUL_LOSS_DAMAGE_MULT,
		"grayscale": SOUL_LOSS_GRAYSCALE,
	}


## 报应状态快照（main/world 可调用）：暗记/失魂态、剩余秒数、关联规则与报应条目
func get_penalty_state() -> Dictionary:
	var rule_ids: Array = []
	var penalty_ids: Array = []
	for mark in _marks:
		var rid := str(mark.get("rule_id", ""))
		if rid != "" and not rule_ids.has(rid):
			rule_ids.append(rid)
		var pid := str(mark.get("penalty_id", ""))
		if pid != "" and not penalty_ids.has(pid):
			penalty_ids.append(pid)
	var active_rule_ids: Array = []
	var active_penalty_ids: Array = []
	for entry in _active_soul_losses:
		var rid := str(entry.get("rule_id", ""))
		if rid != "" and not active_rule_ids.has(rid):
			active_rule_ids.append(rid)
		var pid := str(entry.get("penalty_id", ""))
		if pid != "" and not active_penalty_ids.has(pid):
			active_penalty_ids.append(pid)
	return {
		"has_mark": not _marks.is_empty(),
		"has_active_soul_loss": not _active_soul_losses.is_empty(),
		"remaining_sec": get_remaining_sec(),
		"rule_ids": rule_ids,
		"penalty_ids": penalty_ids,
		"active_rule_ids": active_rule_ids,
		"active_penalty_ids": active_penalty_ids,
	}


## 最近一条未爆暗记的剩余秒数；无暗记返回 0。供 HUD 报应倒计时反馈。
func get_retribution_remaining() -> float:
	if _marks.is_empty():
		return 0.0
	var min_due := INF
	for mark in _marks:
		min_due = minf(min_due, float(mark.get("due", 0.0)))
	return maxf(min_due, 0.0)


## 暗记倒计时；第 2 格复苏度时延迟已在叠记时减半，这里只做递减
func tick(delta: float) -> void:
	for mark in _marks:
		mark["due"] = float(mark.get("due", 0.0)) - delta


## 结算到期暗记，返回触发的报应条目，并发出 penalty_burst；爆发条目转入失魂态，待土地庙消账
func trigger_due() -> Array:
	var due: Array = []
	var rest: Array = []
	for mark in _marks:
		if float(mark.get("due", 0.0)) <= 0.0:
			due.append(mark)
		else:
			rest.append(mark)
	_marks = rest
	for mark in due:
		var rule_id := str(mark.get("rule_id", ""))
		var penalty_id := str(mark.get("penalty_id", ""))
		penalty_burst.emit(rule_id, penalty_id)
		_record_violation(rule_id, str(mark.get("event", "")))
		_activate_soul_loss(rule_id, penalty_id, int(mark.get("chapter", 0)), str(mark.get("event", "")))
	_sync()
	return due


## 土地庙消账：清指定区未爆暗记与已爆发的失魂态；chapter<0 取当前章节（§3.5.7 本区消账）
func clear_marks_at_shrine(chapter: int = -1) -> void:
	var target := chapter
	if target < 0:
		target = _current_chapter()
	var rest: Array = []
	for mark in _marks:
		if int(mark.get("chapter", 0)) != target:
			rest.append(mark)
	_marks = rest
	var active_rest: Array = []
	for entry in _active_soul_losses:
		if int(entry.get("chapter", 0)) != target:
			active_rest.append(entry)
	_active_soul_losses = active_rest
	marks_cleared.emit()
	_sync()


## 本区 Boss 规则锁条目（rules.csv boss_rule_lock 形如 boss<章>_p<阶段>）
func boss_lock_highlight(chapter: int) -> Array:
	var out: Array = []
	for row in _rules_rows():
		if int(row.get("chapter", 0)) != chapter:
			continue
		var lock := str(row.get("boss_rule_lock", ""))
		if lock.begins_with("boss%d" % chapter):
			out.append(str(row.get("rule_id", "")))
	return out


## 无法解释的条件报告（供 QA 核查）
func get_unresolved() -> Array:
	return _unresolved.duplicate(true)


func to_dict() -> Dictionary:
	return {
		"collected": _collected.duplicate(true),
		"marks": _marks.duplicate(true),
		"active_soul_losses": _active_soul_losses.duplicate(true),
		"unresolved": _unresolved.duplicate(true),
	}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	if d.has("collected") and d["collected"] is Dictionary:
		_collected = (d["collected"] as Dictionary).duplicate(true)
	if d.has("marks") and d["marks"] is Array:
		_marks = (d["marks"] as Array).duplicate(true)
	if d.has("active_soul_losses") and d["active_soul_losses"] is Array:
		_active_soul_losses = (d["active_soul_losses"] as Array).duplicate(true)
	if d.has("unresolved") and d["unresolved"] is Array:
		_unresolved = (d["unresolved"] as Array).duplicate(true)


# ---- 内部 ----

func _rules_rows() -> Array[Dictionary]:
	var dt := _data_tables()
	if dt == null:
		return []
	return dt.get_table("rules")


func _find_row(rule_id: String) -> Dictionary:
	var dt := _data_tables()
	if dt == null:
		return {}
	return dt.find_row("rules", "rule_id", rule_id)


func _add_mark(row: Dictionary, event_name: String) -> void:
	var rule_id := str(row.get("rule_id", ""))
	var delay := float(row.get("delay_sec", 0.0))
	if _revive_level() == 2:
		# §3.5.5：45→22.5 实际按 22 秒记，向下取整
		delay = floor(delay / 2.0)
	var idx := _mark_index(rule_id)
	if idx >= 0:
		# 同规则不重复叠层；剩余时间压到当前剩余与 30 秒中的较小值（§3.5.5）
		var existing: Dictionary = _marks[idx]
		existing["due"] = min(float(existing.get("due", 0.0)), 30.0)
		_sync()
		return
	_marks.append({
		"rule_id": rule_id,
		"penalty_id": str(row.get("penalty_id", "")),
		"due": delay,
		"chapter": int(row.get("chapter", 0)),
		"event": event_name,
	})
	mark_added.emit(rule_id, delay)
	_sync()


func _mark_index(rule_id: String) -> int:
	for i in _marks.size():
		if str(_marks[i].get("rule_id", "")) == rule_id:
			return i
	return -1


## 暗记爆发转入失魂态；同一规则重复爆发替换旧条目
func _activate_soul_loss(rule_id: String, penalty_id: String, chapter: int, event: String) -> void:
	var entry := {"rule_id": rule_id, "penalty_id": penalty_id, "chapter": chapter, "event": event}
	var idx := -1
	for i in _active_soul_losses.size():
		if str(_active_soul_losses[i].get("rule_id", "")) == rule_id:
			idx = i
			break
	if idx >= 0:
		_active_soul_losses[idx] = entry
	else:
		_active_soul_losses.append(entry)
	soul_loss_started.emit(rule_id, penalty_id)


func _record_violation(rule_id: String, event_name: String) -> void:
	if not _collected.has(rule_id):
		return
	var violations: Array = _collected[rule_id].get("violations", [])
	violations.append({"event": event_name, "at": Time.get_ticks_msec()})
	_collected[rule_id]["violations"] = violations


func _record_unresolved(rule_id: String, cond_raw: String, unknown_key: String) -> void:
	for entry in _unresolved:
		if str(entry.get("rule_id", "")) == rule_id:
			return
	_unresolved.append({"rule_id": rule_id, "trigger_cond": cond_raw, "unknown_key": unknown_key})


## 小条件求值：按 CSV trigger_cond 的值类型分派——布尔值看 ctx 真值，数值按
## *_gt / *_within / *_lt 比较，字符串等值；require/not 取布尔，or 为备选键 OR。
## 识别不了的键返回 ok=false，调用方安全跳过并记入报告。
func _eval_cond(cond_raw: String, ctx: Dictionary) -> Dictionary:
	if cond_raw.strip_edges() == "":
		return {"ok": true, "matches": true}
	var parsed: Variant = JSON.parse_string(cond_raw)
	if not parsed is Dictionary:
		return {"ok": false, "matches": false, "unknown": "json"}
	var cond: Dictionary = parsed
	var matched := true
	for key in cond:
		var key_s := str(key)
		var val = cond[key]
		if key_s == "or":
			# 备选条件：主条件 OR 备选键（备选键缺值按布尔真处理）
			var alt_key := str(val)
			var alt_res := _eval_single(alt_key, cond.get(alt_key, true), ctx)
			if not bool(alt_res.get("ok", false)):
				return {"ok": false, "matches": false, "unknown": alt_key}
			matched = matched or bool(alt_res.get("matches", false))
			continue
		var res := _eval_single(key_s, val, ctx)
		if not bool(res.get("ok", false)):
			return {"ok": false, "matches": false, "unknown": key_s}
		matched = matched and bool(res.get("matches", false))
	return {"ok": true, "matches": matched}


func _eval_single(key: String, val, ctx: Dictionary) -> Dictionary:
	if val is bool:
		var truthy := _truthy(ctx.get(key, null))
		return {"ok": true, "matches": truthy == bool(val)}
	if val is float or val is int:
		var cv = ctx.get(key, null)
		if not (cv is float or cv is int):
			return {"ok": false, "matches": false, "unknown": key}
		var num := float(cv)
		var target := float(val)
		var ok := false
		if key.ends_with("_within"):
			ok = num <= target
		elif key.ends_with("_lt"):
			ok = num < target
		else:
			ok = num > target
		return {"ok": true, "matches": ok}
	if key == "require":
		return {"ok": true, "matches": bool(ctx.get(str(val), false))}
	if key == "not":
		return {"ok": true, "matches": not bool(ctx.get(str(val), false))}
	return {"ok": true, "matches": _loose_eq(ctx.get(key, null), val)}


func _truthy(ctx_val) -> bool:
	if ctx_val == null:
		return false
	if ctx_val is bool:
		return bool(ctx_val)
	if ctx_val is float or ctx_val is int:
		return float(ctx_val) != 0.0
	return str(ctx_val) != "" and str(ctx_val) != "false"


func _loose_eq(ctx_val, val) -> bool:
	if ctx_val == null:
		return false
	return str(ctx_val) == str(val)


## 祟醒中（GhostManager 置位）
func _frenzy_active() -> bool:
	var gm := get_tree().root.get_node_or_null("GhostManager")
	return gm != null and bool(gm.is_in_frenzy())


func _current_chapter() -> int:
	var gs := _game_state()
	if gs != null:
		return int(gs.current_chapter)
	return 1


## 复苏度格数：优先 GhostManager，缺失回落 GameState.revive
func _revive_level() -> int:
	var tree := get_tree()
	if tree == null:
		return 0
	var gm := tree.root.get_node_or_null("GhostManager")
	if gm != null and gm.has_method("get_revive"):
		return int(gm.get_revive())
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs != null and "revive" in gs:
		return int(gs.revive)
	return 0


func _data_tables() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("DataTables")


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("GameState")


func _sync() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var gs := tree.root.get_node_or_null("GameState")
	if gs != null:
		gs.flags[FLAG_KEY] = to_dict()


# ---- 旧 Demo 兼容层（表现层按 v13 口径重写后移除）----

func reset() -> void:
	_collected.clear()
	_marks.clear()
	_active_soul_losses.clear()
	_unresolved.clear()


func has_retribution() -> bool:
	return not _marks.is_empty()


func has_active_penalty() -> bool:
	return false


## v13 口径：报应不再叠加受伤倍率；恒为 1.0。
func get_damage_taken_multiplier() -> float:
	return 1.0


## 旧接口：直接对某条规则入账暗记。v13 走 on_event(event, ctx)；此处保留兜底：收录 + 叠一条暗记。
func report_violation(rule_id: String, _delayed_mark: bool = false) -> bool:
	# 祟醒期间不判规则违规、不叠暗记（§3.5.9 行 283 / §8.3.3 行 1002）
	if _frenzy_active():
		return false
	if not collect_rule(rule_id):
		# 已收录也继续叠记
		pass
	var row := _find_row(rule_id)
	if row.is_empty():
		return false
	_add_mark(row, "manual")
	return true
