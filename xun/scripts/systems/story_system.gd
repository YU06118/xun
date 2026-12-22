## 剧情系统（M6）
## 章节解锁链 / 节点推进 / 四结局判定与触发 / 二周目继承与重置 / 隐藏出身。
## 状态存 GameState（随存档 to_dict/from_dict 往返）；章节、节点、结局、分镜、台词一律读 CSV，脚本不写死。
## 依据：计划书 §3.2 真相分层、§3.3 八章总览、§3.4 题记、§3.6 四结局/二周目/隐藏出身、§5.7 菸劇台词规范、§10.5 分镜。
## 接入：由 GameState 构造；玩法层在封坛处调 complete_chapter，天门问答调 resolve_ending_choice；
## 好感 / 线索 / 出身 / 如实回答由玩法层写入 GameState.flags，本系统读取，不自行编造。

extends RefCounted
class_name StorySystem

signal chapter_completed(chapter_id: String)
signal ending_triggered(ending_id: String)

## 出身取值
const ORIGIN_NORMAL: String = "normal"
const ORIGIN_WAKER: String = "waker"
## 二周目隐藏出身 id（ngplus.csv hidden_origin 行）
const WAKER_ORIGIN_ID: String = "waker_hand"

var _gs: Node = null
var _dt: Node = null

# ---- 持久态 ----
var completed_chapters: Array = []
## chapter_id -> 当前节点下标（0 起；首节点不跳过）
var node_pos: Dictionary = {}
var triggered_endings: Array = []
var origin: String = ORIGIN_NORMAL
var ngplus: bool = false
## 如实回答标记（玩法层写入 flags 后由本系统读取；存档字段兜底）
var answered_truthful: bool = false


func _init(gs: Node = null, dt: Node = null) -> void:
	_gs = gs
	_dt = dt


func _tables() -> Node:
	if _dt != null:
		return _dt
	var loop := Engine.get_main_loop()
	if loop == null:
		return null
	return loop.root.get_node_or_null("DataTables")


func _flags() -> Dictionary:
	if _gs != null and _gs.flags is Dictionary:
		return _gs.flags
	return {}


# ================= 章节 =================

## 章节行（chapters.csv，序章 + 八卷）
func chapter_rows() -> Array[Dictionary]:
	var dt := _tables()
	if dt == null:
		return []
	return dt.get_table("chapters")


func chapter_row(id: String) -> Dictionary:
	for row in chapter_rows():
		if str(row.get("id", "")) == id:
			return row
	return {}


## 按 order 排序的章节数组
func chapters_ordered() -> Array:
	var rows := chapter_rows()
	rows.sort_custom(func(a: Dictionary, b: Dictionary):
		return int(a.get("order", 0)) < int(b.get("order", 0)))
	return rows


## 章节是否解锁：start 直接解锁；chapter_done:<id> 查已完成集合；未知条件回落解锁（容错不卡流程）
func is_chapter_unlocked(id: String) -> bool:
	var row := chapter_row(id)
	if row.is_empty():
		return false
	var unlock := str(row.get("unlock", "start"))
	if unlock == "start" or unlock == "":
		return true
	if unlock.begins_with("chapter_done:"):
		var prev := unlock.substr("chapter_done:".length())
		return completed_chapters.has(prev)
	return true


func is_chapter_completed(id: String) -> bool:
	return completed_chapters.has(id)


## 完成章节；幂等：重复调用返回 already。未知 id 返回 {ok:false, reason}。
func complete_chapter(id: String) -> Dictionary:
	if id == "":
		return {"ok": false, "reason": "empty_id"}
	if chapter_row(id).is_empty():
		return {"ok": false, "reason": "unknown_chapter"}
	if completed_chapters.has(id):
		return {"ok": true, "reason": "already", "chapter_id": id}
	completed_chapters.append(id)
	chapter_completed.emit(id)
	return {"ok": true, "reason": "completed", "chapter_id": id}


# ================= 节点 =================

## 章节节点（story_nodes.csv），按 order 排序
func chapter_nodes(id: String) -> Array:
	var dt := _tables()
	if dt == null:
		return []
	var nodes: Array = []
	for row in dt.get_table("story_nodes"):
		if str(row.get("chapter_id", "")) == id:
			nodes.append(row)
	nodes.sort_custom(func(a: Dictionary, b: Dictionary):
		return int(a.get("order", 0)) < int(b.get("order", 0)))
	return nodes


## 当前节点（首节点不跳过；未推进时返回第一个）
func current_node(id: String) -> Dictionary:
	var nodes := chapter_nodes(id)
	if nodes.is_empty():
		return {}
	var pos := int(node_pos.get(id, 0))
	pos = clampi(pos, 0, nodes.size() - 1)
	return nodes[pos]


## 推进到下一节点；首节点就位后再推进，不跳首段。
## 返回 {ok, node, finished}；已到末节点返回 finished=true 且 node 为空。
func advance_node(id: String) -> Dictionary:
	var nodes := chapter_nodes(id)
	if nodes.is_empty():
		return {"ok": false, "reason": "no_nodes", "finished": false}
	var pos := int(node_pos.get(id, 0))
	pos = clampi(pos, 0, nodes.size() - 1)
	if pos >= nodes.size() - 1:
		node_pos[id] = nodes.size() - 1
		return {"ok": true, "node": {}, "finished": true}
	pos += 1
	node_pos[id] = pos
	return {"ok": true, "node": nodes[pos], "finished": false}


# ================= 结局 =================

func ending_rows() -> Array[Dictionary]:
	var dt := _tables()
	if dt == null:
		return []
	return dt.get_table("endings")


func ending_row(id: String) -> Dictionary:
	for row in ending_rows():
		if str(row.get("id", "")) == id:
			return row
	return {}


## 结局判定。choice 取值 wake / stay / succeed。
## 输入状态：如实回答、出身、双线索、好感、二周目，全部从 GameState.flags 读取（玩法层写入）。
## 返回 {ending: 结局 id 或 "", reason}；真结局条件优先于普通醒结局。
func check_ending(choice: String) -> Dictionary:
	if choice == "":
		return {"ending": "", "reason": "empty_choice"}
	var flags := _flags()
	var truthful := bool(flags.get("answered_truthful", answered_truthful))
	if not truthful:
		return {"ending": "", "reason": "not_truthful"}
	var cur_origin := str(flags.get("origin", origin))
	var is_ngplus := bool(flags.get("ngplus", ngplus))
	var clue_lover := bool(flags.get("clue_lover", false))
	var clue_waker := bool(flags.get("clue_waker", false))
	var affinity := int(flags.get("affinity", 0))

	var rows := ending_rows()
	# 同 choice 内按 priority 降序（真结局优先）
	rows.sort_custom(func(a: Dictionary, b: Dictionary):
		return int(a.get("priority", 0)) > int(b.get("priority", 0)))
	for row in rows:
		if str(row.get("choice", "")) != choice:
			continue
		if int(row.get("requires_ngplus", 0)) == 1 and not is_ngplus:
			continue
		var need_origin := str(row.get("origin", ""))
		if need_origin != "" and cur_origin != need_origin:
			continue
		if int(row.get("need_clue_lover", 0)) == 1 and not clue_lover:
			continue
		if int(row.get("need_clue_waker", 0)) == 1 and not clue_waker:
			continue
		if affinity < int(row.get("affinity_min", 0)):
			continue
		return {"ending": str(row.get("id", "")), "reason": "ok", "row": row}
	return {"ending": "", "reason": "conditions_not_met"}


## 触发结局；幂等：重复触发返回 already。成就 id 读 endings.csv，不另造 id。
func trigger_ending(id: String) -> Dictionary:
	if id == "":
		return {"ok": false, "reason": "empty_id"}
	var row := ending_row(id)
	if row.is_empty():
		return {"ok": false, "reason": "unknown_ending"}
	if triggered_endings.has(id):
		return {"ok": true, "reason": "already", "ending_id": id}
	triggered_endings.append(id)
	var ach_id := str(row.get("achievement_id", ""))
	if _gs != null and ach_id != "" and _gs.has_method("unlock_achievement"):
		_gs.unlock_achievement(ach_id)
	ending_triggered.emit(id)
	return {"ok": true, "reason": "triggered", "ending_id": id, "achievement_id": ach_id}


## 天门问答入口：判定 → 触发，一条龙。返回 check + trigger 合并结果。
func resolve_ending_choice(choice: String) -> Dictionary:
	var checked := check_ending(choice)
	var ending_id := str(checked.get("ending", ""))
	if ending_id == "":
		return {"ok": false, "reason": checked.get("reason", "no_ending"), "checked": checked}
	var triggered := trigger_ending(ending_id)
	return {"ok": bool(triggered.get("ok", false)), "ending_id": ending_id,
		"trigger": triggered, "checked": checked}


func is_ending_triggered(id: String) -> bool:
	return triggered_endings.has(id)


## 是否已达成任意结局（隐藏出身解锁条件）
func has_any_ending() -> bool:
	return not triggered_endings.is_empty()


# ================= 二周目 / 隐藏出身 =================

## 二周目保留白名单（ngplus.csv section=keep）
func ngplus_whitelist() -> Array:
	return _ngplus_keys("keep")


## 二周目重置清单（ngplus.csv section=reset）
func ngplus_reset_list() -> Array:
	return _ngplus_keys("reset")


func _ngplus_keys(section: String) -> Array:
	var dt := _tables()
	if dt == null:
		return []
	var out: Array = []
	for row in dt.get_table("ngplus"):
		if str(row.get("section", "")) == section:
			out.append(str(row.get("key", "")))
	return out


## 隐藏出身是否可解锁：完成任意结局后开放（二周目建角选择）。
func is_waker_origin_unlocked() -> bool:
	return has_any_ending()


## 设置出身；非解锁状态下选 waker 被拒绝。空值回落 normal。
func set_origin(value: String) -> Dictionary:
	if value == "":
		origin = ORIGIN_NORMAL
		return {"ok": true, "origin": origin}
	if value == ORIGIN_WAKER:
		if not is_waker_origin_unlocked():
			return {"ok": false, "reason": "origin_locked"}
		origin = ORIGIN_WAKER
		return {"ok": true, "origin": origin}
	origin = ORIGIN_NORMAL
	return {"ok": true, "origin": origin}


## 开启二周目：置 ngplus 标记；保留/重置清单由本系统给出，实际清理由玩法层按 GameState 字段执行。
func start_ngplus() -> Dictionary:
	ngplus = true
	return {"ok": true, "ngplus": true, "kept": ngplus_whitelist(), "reset": ngplus_reset_list()}


# ================= 文本 / 分镜 / 台词读取 =================

## 章节正文（texts/chNN.md）；文件缺失或为空返回兜底文案，不崩。
func chapter_text(id: String) -> String:
	var row := chapter_row(id)
	var ref := str(row.get("text_ref", "")) if row.has("text_ref") else ""
	if ref == "":
		ref = "texts/%s.md" % id
	return _read_text_file(ref)


## 结局文本（endings.csv text_file）
func ending_text(id: String) -> String:
	var row := ending_row(id)
	if row.is_empty():
		return "（正文缺失）"
	return _read_text_file(str(row.get("text_file", "")))


func storyboard_rows() -> Array[Dictionary]:
	var dt := _tables()
	if dt == null:
		return []
	return dt.get_table("storyboards")


func system_line_rows() -> Array[Dictionary]:
	var dt := _tables()
	if dt == null:
		return []
	return dt.get_table("system_lines")


func npc_line_rows() -> Array[Dictionary]:
	var dt := _tables()
	if dt == null:
		return []
	return dt.get_table("npc_lines")


func _read_text_file(ref: String) -> String:
	if ref == "":
		return "（正文缺失）"
	var path := "res://data/story/" + ref
	if not FileAccess.file_exists(path):
		return "（正文缺失）"
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		return "（正文缺失）"
	var text := fa.get_as_text()
	fa.close()
	if text.strip_edges() == "":
		return "（正文缺失）"
	return text


# ================= 存档往返 =================

func to_dict() -> Dictionary:
	return {
		"completed_chapters": completed_chapters.duplicate(),
		"node_pos": node_pos.duplicate(true),
		"triggered_endings": triggered_endings.duplicate(),
		"origin": origin,
		"ngplus": ngplus,
		"answered_truthful": answered_truthful,
	}


## 读档：缺字段保留默认；坏类型回落默认，不抛异常。
func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	completed_chapters = _coerce_string_array(d.get("completed_chapters", []))
	triggered_endings = _coerce_string_array(d.get("triggered_endings", []))
	if d.has("node_pos") and d["node_pos"] is Dictionary:
		var np := d["node_pos"] as Dictionary
		node_pos.clear()
		for k in np:
			node_pos[str(k)] = clampi(int(_num(np[k], 0.0)), 0, 9999)
	else:
		node_pos = {}
	origin = str(d.get("origin", ORIGIN_NORMAL))
	if origin != ORIGIN_WAKER:
		origin = ORIGIN_NORMAL
	var ng: Variant = d.get("ngplus", false)
	ngplus = bool(ng) if ng is bool else (int(_num(ng, 0.0)) != 0)
	var at: Variant = d.get("answered_truthful", false)
	answered_truthful = bool(at) if at is bool else (int(_num(at, 0.0)) != 0)


func reset() -> void:
	completed_chapters.clear()
	node_pos.clear()
	triggered_endings.clear()
	origin = ORIGIN_NORMAL
	ngplus = false
	answered_truthful = false


func _coerce_string_array(src: Variant) -> Array:
	var out: Array = []
	if not (src is Array):
		return out
	for v in (src as Array):
		var s := str(v)
		if s != "" and not out.has(s):
			out.append(s)
	return out


func _num(v: Variant, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback
