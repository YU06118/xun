## StorySystem 自动加载（M6 剧情与分镜）
## 职责：章节条目与解锁推进、剧情节点播放进度、剧情 flags、四结局条件判定与触发、存档往返。
## 数据来自 data/story/ 下的 chapters/story_nodes/endings/storyboards CSV；脚本不写死大段正文。
## 存档口径：状态同步进 GameState.flags["story"]，与 QuestManager 同模式；to_dict/from_dict 支持旧档容错。
## 测试可注入 probe（origin / clues / affinity / truth_answered / choice）做结局条件判定。

extends Node

signal chapter_done(chapter_id: String)
signal ending_triggered(ending_id: String)

const FLAG_KEY: String = "story"
const PROBE_KEY: String = "story_probe"

var _completed_chapters: Array = []
var _node_pos: Dictionary = {}   # chapter_id -> 当前节点下标（从 0 起）
var _endings_unlocked: Array = []
var _ending_history: Array = []
var _flags: Dictionary = {}


func _ready() -> void:
	var gs := _game_state()
	if gs != null and not gs.state_restored.is_connected(_on_state_restored):
		gs.state_restored.connect(_on_state_restored)


func _on_state_restored() -> void:
	var gs := _game_state()
	if gs != null and gs.flags.has(FLAG_KEY):
		from_dict(gs.flags[FLAG_KEY])


# ---- 章节 ----

## 全部章节条目（按 chapter_no 排序）。
func chapters() -> Array:
	var rows: Array = _dt().get_table("chapters")
	rows = rows.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary):
		return int(a.get("chapter_no", 0)) < int(b.get("chapter_no", 0)))
	return rows


func chapter(chapter_id: String) -> Dictionary:
	if chapter_id == "":
		return {}
	var row: Dictionary = _dt().find_row("chapters", "chapter_id", chapter_id)
	return row


func chapter_ids() -> Array:
	var out: Array = []
	for row in chapters():
		out.append(str(row.get("chapter_id", "")))
	return out


## 章节是否解锁：序章直接解锁；其余要求上一章已完成（unlock_condition=chapter_done:<prev>）。
func is_unlocked(chapter_id: String) -> bool:
	var row := chapter(chapter_id)
	if row.is_empty():
		return false
	var cond: String = str(row.get("unlock_condition", ""))
	if cond == "start":
		return true
	if cond.begins_with("chapter_done:"):
		var prev := cond.substr("chapter_done:".length())
		return _completed_chapters.has(prev)
	return true


func is_completed(chapter_id: String) -> bool:
	return _completed_chapters.has(chapter_id)


## 标记章节完成；重复标记不重复发信号。
func complete_chapter(chapter_id: String) -> void:
	if chapter_id == "" or _completed_chapters.has(chapter_id):
		return
	_completed_chapters.append(chapter_id)
	chapter_done.emit(chapter_id)
	_sync()


# ---- 剧情节点 ----

func nodes(chapter_id: String) -> Array:
	var out: Array = []
	for row in _dt().get_table("story_nodes"):
		if str(row.get("chapter_id", "")) == chapter_id:
			out.append(row)
	out.sort_custom(func(a: Dictionary, b: Dictionary):
		return int(a.get("order", 0)) < int(b.get("order", 0)))
	return out


func node_position(chapter_id: String) -> int:
	return int(_node_pos.get(chapter_id, 0))


## 推进到下一个节点；返回 {ok, node_id, done}。章节播完自动标记完成。
func advance_node(chapter_id: String) -> Dictionary:
	var list := nodes(chapter_id)
	if list.is_empty():
		return {"ok": false, "reason": "no_nodes"}
	var pos := int(_node_pos.get(chapter_id, 0))
	if pos >= list.size():
		return {"ok": false, "reason": "finished", "done": true}
	pos += 1
	if pos >= list.size():
		_node_pos[chapter_id] = list.size()
		complete_chapter(chapter_id)
		return {"ok": true, "node_id": "", "done": true}
	_node_pos[chapter_id] = pos
	_sync()
	return {"ok": true, "node_id": str(list[pos].get("node_id", "")), "done": false}


## 重置某章播放进度（重读本章时调用）。
func reset_node_position(chapter_id: String) -> void:
	_node_pos.erase(chapter_id)
	_sync()


# ---- 结局 ----

func endings() -> Array:
	return _dt().get_table("endings").duplicate()


func ending(ending_id: String) -> Dictionary:
	if ending_id == "":
		return {}
	var row: Dictionary = _dt().find_row("endings", "ending_id", ending_id)
	return row


func is_ending_unlocked(ending_id: String) -> bool:
	return _endings_unlocked.has(ending_id)


func unlocked_endings() -> Array:
	return _endings_unlocked.duplicate()


func ending_history() -> Array:
	return _ending_history.duplicate()


## 构造判定探针：优先用注入字典，缺项从 GameState.flags["story_probe"] 回落。
func build_probe(override: Dictionary = {}) -> Dictionary:
	var gs := _game_state()
	var stored: Dictionary = {}
	if gs != null and gs.flags.get(PROBE_KEY, {}) is Dictionary:
		stored = (gs.flags.get(PROBE_KEY, {}) as Dictionary).duplicate(true)
	for k in override:
		stored[k] = override[k]
	var clues: Array = stored.get("clues", [])
	if clues is Array:
		clues = (clues as Array).duplicate()
	else:
		clues = []
	return {
		"origin": str(stored.get("origin", "")),
		"clues": clues,
		"affinity": float(stored.get("affinity", 0.0)),
		"truth_answered": bool(stored.get("truth_answered", false)),
		"choice": str(stored.get("choice", "")),
	}


## 结局条件判定；返回 {ok, reason}。reason 取值：unknown_ending / truth_required /
## origin_required / clue_lover / clue_waker / affinity_low / choice_mismatch / ok。
func check_ending(ending_id: String, probe: Dictionary = {}) -> Dictionary:
	var row := ending(ending_id)
	if row.is_empty():
		return {"ok": false, "reason": "unknown_ending"}
	var p := build_probe(probe)
	if str(row.get("truth_required", "")) == "true" and not bool(p["truth_answered"]):
		return {"ok": false, "reason": "truth_required"}
	var origin_req := str(row.get("origin_req", ""))
	if origin_req != "" and str(p["origin"]) != origin_req:
		return {"ok": false, "reason": "origin_required"}
	if int(row.get("clue_lover", 0)) == 1 and not (p["clues"] as Array).has("lover"):
		return {"ok": false, "reason": "clue_lover"}
	if int(row.get("clue_waker", 0)) == 1 and not (p["clues"] as Array).has("waker"):
		return {"ok": false, "reason": "clue_waker"}
	var affinity_min := float(row.get("affinity_min", 0))
	if float(p["affinity"]) < affinity_min:
		return {"ok": false, "reason": "affinity_low"}
	var choice_req := str(row.get("choice", ""))
	if choice_req != "" and str(p["choice"]) != choice_req:
		return {"ok": false, "reason": "choice_mismatch"}
	return {"ok": true, "reason": "ok"}


## 触发结局：先判定条件；已触发过不重复入账。返回 {ok, reason, ending_id}。
func trigger_ending(ending_id: String, probe: Dictionary = {}) -> Dictionary:
	if is_ending_unlocked(ending_id):
		return {"ok": false, "reason": "already_triggered", "ending_id": ending_id}
	var check := check_ending(ending_id, probe)
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason": check.get("reason", "unknown"), "ending_id": ending_id}
	_endings_unlocked.append(ending_id)
	_ending_history.append(ending_id)
	var gs := _game_state()
	if gs != null:
		gs.flags["ending_unlocked_" + ending_id] = true
		# 真结局对应成就「问天」；成就表缺条目时 unlock_achievement 内部去重兜底，不报错
		if ending_id == "ending_true" and gs.has_method("unlock_achievement"):
			gs.unlock_achievement("ACH_ENDING_TRUE")
	_sync()
	ending_triggered.emit(ending_id)
	return {"ok": true, "reason": "ok", "ending_id": ending_id}


## 分镜浏览：可按章节/结局过滤；不传参返回全部 44 张。
func storyboards(chapter_id: String = "") -> Array:
	var out: Array = []
	for row in _dt().get_table("storyboards"):
		if chapter_id == "" or str(row.get("chapter_id", "")) == chapter_id:
			out.append(row)
	return out


# ---- 通用 flags / 存档往返 ----

func set_story_flag(key: String, value: Variant) -> void:
	if key == "":
		return
	_flags[key] = value
	_sync()


func get_story_flag(key: String, fallback: Variant = null) -> Variant:
	return _flags.get(key, fallback)


func reset() -> void:
	_completed_chapters.clear()
	_node_pos.clear()
	_endings_unlocked.clear()
	_ending_history.clear()
	_flags.clear()
	_sync()


func to_dict() -> Dictionary:
	return {
		"completed_chapters": _completed_chapters.duplicate(),
		"node_pos": _node_pos.duplicate(true),
		"endings_unlocked": _endings_unlocked.duplicate(),
		"ending_history": _ending_history.duplicate(),
		"flags": _flags.duplicate(true),
	}


## 旧档容错：缺字段保留默认；类型错回落，不抛异常。空字典等价于重置到默认。
func from_dict(d: Dictionary) -> void:
	_completed_chapters = _coerce_string_array(d.get("completed_chapters", []))
	_endings_unlocked = _coerce_string_array(d.get("endings_unlocked", []))
	_ending_history = _coerce_string_array(d.get("ending_history", []))
	var pos: Variant = d.get("node_pos", {})
	_node_pos = pos.duplicate(true) if pos is Dictionary else {}
	var fl: Variant = d.get("flags", {})
	_flags = fl.duplicate(true) if fl is Dictionary else {}


# ---- 内部 ----

func _dt() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("DataTables")


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("GameState")


func _sync() -> void:
	var gs := _game_state()
	if gs != null:
		gs.flags[FLAG_KEY] = to_dict()


func _coerce_string_array(src: Variant) -> Array:
	var out: Array = []
	if src is Array:
		for v in src:
			var s := str(v)
			if s != "" and not out.has(s):
				out.append(s)
	return out
