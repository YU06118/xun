## QuestManager 自动加载（M2 实装）
## 任务接取 / 进度 / 奖励 / 追踪。任务数据来自 data/story/quests.csv。
## 存档口径：任务状态同步进 GameState.flags["quests"]，浮生钱存 GameState.flags["money"]，
## 经验存 GameState.exp；另提供 to_dict/from_dict 供测试往返。

extends Node

signal quest_started(quest_id: String)
signal step_done(quest_id: String, step_index: int)
signal quest_completed(quest_id: String)
signal tracker_changed()
## G-1：主线末步完成、Boss 入口就绪时发出（闸门/UI 监听）。
signal boss_ready(quest_id: String)

const FLAG_KEY: String = "quests"

## 主线任务规范 id（G-1 门槛判定用）。
const Q1_MAIN: String = "q1_main"

## CH1-09：重复支线别名（sq1_03 与 q3_side 同一件事；不物理删行，接取时重定向到规范 id）。
## 规范 id 始终用 q3_side；外部传别名走 _canonical 归一。
const QUEST_ALIAS: Dictionary = {"sq1_03": "q3_side"}

## G-1：单步多事件备选分隔符；单元格内 `read_note|explore_mark` 表示任一命中即推进。
const EVENT_ALT_SEP: String = "|"

## G-1：step0 走访去重需对话的不同 npc_id 数量（v1.1 表3 第1步）。
const Q1_VISIT_NPC_COUNT: int = 3
## G-1：step3 祠堂/池底/阁楼需登记的不同地点数量。
const Q1_SITE_COUNT: int = 3

var _quests: Dictionary = {}   # id -> {status: active/completed/claimed, step: int, reward_claimed: bool}


func _ready() -> void:
	var gs := _game_state()
	if gs != null and not gs.state_restored.is_connected(_on_state_restored):
		gs.state_restored.connect(_on_state_restored)


func _on_state_restored() -> void:
	var gs := _game_state()
	if gs != null and gs.flags.has(FLAG_KEY):
		from_dict(gs.flags[FLAG_KEY])


## 接取任务；重复接取或表内无此任务返回 false
func start_quest(id: String) -> bool:
	if id == "":
		return false
	var c := _canonical(id)
	if _quests.has(c):
		return false
	if _row(c).is_empty():
		return false
	_quests[c] = {"status": "active", "step": 0, "reward_claimed": false, "visited": [], "sites": [], "boss_ready": false}
	# visited 记录走访 npc_id；sites 记录 step3 已登记地点；均去重持久化。
	quest_started.emit(c)
	tracker_changed.emit()
	_sync()
	return true


func is_active(id: String) -> bool:
	var c := _canonical(id)
	return _quests.has(c) and str(_quests[c].get("status", "")) == "active"


## 当前步进度（未接取返回 0）
func get_step(id: String) -> int:
	var c := _canonical(id)
	if not _quests.has(c):
		return 0
	return int(_quests[c].get("step", 0))


func is_completed(id: String) -> bool:
	var c := _canonical(id)
	if not _quests.has(c):
		return false
	return str(_quests[c].get("status", "")) in ["completed", "claimed"]


## 按顺序推进一步；跳步 / 越界 / 未接取均返回 {ok:false, reason}
func complete_step(quest_id: String, step_index: int) -> Dictionary:
	var c := _canonical(quest_id)
	if not _quests.has(c):
		return {"ok": false, "reason": "not_started"}
	var state: Dictionary = _quests[c]
	if str(state.get("status", "")) != "active":
		return {"ok": false, "reason": "not_active"}
	var steps := _steps(c)
	if step_index < 0 or step_index >= steps.size():
		return {"ok": false, "reason": "out_of_range"}
	if step_index != int(state.get("step", 0)):
		return {"ok": false, "reason": "skip_step"}
	state["step"] = step_index + 1
	step_done.emit(c, step_index)
	if int(state["step"]) >= steps.size():
		state["status"] = "completed"
		quest_completed.emit(c)
	tracker_changed.emit()
	_sync()
	return {"ok": true, "step": state["step"], "completed": state["status"] == "completed"}


## 当前进行中的任务（CSV 行 + 状态合并）
func get_active() -> Array:
	var out: Array = []
	for id in _quests:
		if str(_quests[id].get("status", "")) == "active":
			out.append(_merged(id))
	return out


## 全部任务（面板分组用）
func get_all() -> Array:
	var out: Array = []
	for id in _quests:
		out.append(_merged(id))
	return out


## 追踪文本：当前进行中第一条「标题（n/m）」；无进行中返回空串
func get_tracker_text() -> String:
	for id in _quests:
		if str(_quests[id].get("status", "")) != "active":
			continue
		var row := _row(id)
		var steps := _steps(id)
		var step := int(_quests[id].get("step", 0))
		if row.is_empty():
			return id
		return "%s（%d/%d）" % [str(row.get("title", id)), step, steps.size()]
	return ""


## 领奖：完成且未领；解析奖励入账（浮生钱入 flags["money"]，经验入 GameState.exp）
func claim_reward(id: String) -> Dictionary:
	var c := _canonical(id)
	if not _quests.has(c):
		return {"ok": false, "reason": "not_started"}
	var state: Dictionary = _quests[c]
	if str(state.get("status", "")) != "completed":
		return {"ok": false, "reason": "not_completed"}
	if bool(state.get("reward_claimed", false)):
		return {"ok": false, "reason": "claimed"}
	var row := _row(c)
	var parsed := _parse_reward(str(row.get("reward", "")))
	var gs := _game_state()
	if gs != null:
		var money := int(parsed.get("money", 0))
		if money != 0:
			gs.flags["money"] = int(gs.flags.get("money", 0)) + money
		var exp := int(parsed.get("exp", 0))
		if exp != 0:
			gs.exp = int(gs.exp) + exp
		# 线索文本持久化进 flags["quest_clues"]（去重）
		var clues: Array = gs.flags.get("quest_clues", [])
		for text in parsed.get("texts", []):
			var t := str(text)
			if t != "" and not clues.has(t):
				clues.append(t)
		gs.flags["quest_clues"] = clues
	state["reward_claimed"] = true
	state["status"] = "claimed"
	_sync()
	return {"ok": true, "reward": parsed}


## 任务分组：id 含 main 算主线，其余支线；悬赏列首版留空
func quest_type(id: String) -> String:
	if id.contains("main"):
		return "main"
	return "side"


func to_dict() -> Dictionary:
	return {"quests": _quests.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	if d.has("quests") and d["quests"] is Dictionary:
		_quests = (d["quests"] as Dictionary).duplicate(true)


# ---- 内部 ----

## 别名归一：sq1_03 → q3_side；非别名原样返回。
func _canonical(id: String) -> String:
	return str(QUEST_ALIAS.get(id, id))


func _row(id: String) -> Dictionary:
	var dt := _data_tables()
	if dt == null:
		return {}
	var r: Dictionary = dt.find_row("quests", "id", id)
	if r.is_empty():
		r = dt.find_row("sidequests", "id", id)
	return r


## 支线步骤绑定事件（step_events 列，逐行对齐 steps；空事件表示手动推进）。
func _step_events(id: String) -> Array:
	var row := _row(id)
	if row.is_empty():
		return []
	return str(row.get("step_events", "")).split(";")


## G-1：取某一步的备选事件集合；单元格按 EVENT_ALT_SEP 拆分（如 `read_note|explore_mark`）。
func _step_event_alts(id: String, step: int) -> Array:
	var evs := _step_events(id)
	if step < 0 or step >= evs.size():
		return []
	var out: Array = []
	for alt in str(evs[step]).split(EVENT_ALT_SEP):
		var a := alt.strip_edges()
		if a != "" and not out.has(a):
			out.append(a)
	return out


## G-1：step0 走访去重门槛（q1_main 第 0 步 talk_npc）。
func _is_npc_gate(id: String, step: int, event_name: String) -> bool:
	return id == Q1_MAIN and step == 0 and event_name == "talk_npc"


## G-1：step3 三地点登记门槛（q1_main 末步 explore_mark）。
func _is_site_gate(id: String, step: int, event_name: String) -> bool:
	return id == Q1_MAIN and step == _steps(id).size() - 1 and event_name == "explore_mark"


func _steps(id: String) -> Array:
	var row := _row(id)
	if row.is_empty():
		return []
	return str(row.get("steps", "")).split(";")


func _merged(id: String) -> Dictionary:
	var row := _row(id)
	var state: Dictionary = _quests.get(id, {})
	var out: Dictionary = row.duplicate() if not row.is_empty() else {"id": id}
	out["status"] = str(state.get("status", "unstarted"))
	out["step"] = int(state.get("step", 0))
	out["reward_claimed"] = bool(state.get("reward_claimed", false))
	out["steps_list"] = _steps(id)
	return out


## 奖励解析：「浮生钱×50」→ money；「经验×30」→ exp；其余文本进 texts。
## 首样例任务奖励无经验数值，解析只认写明的数字。
func _parse_reward(reward_raw: String) -> Dictionary:
	var parsed := {"money": 0, "exp": 0, "texts": []}
	if reward_raw.strip_edges() == "":
		return parsed
	for token in reward_raw.split(";"):
		var t := token.strip_edges()
		if t == "":
			continue
		var money := _extract_number(t, "浮生钱")
		if money >= 0:
			parsed["money"] = int(parsed.get("money", 0)) + money
			continue
		var exp := _extract_number(t, "经验")
		if exp >= 0:
			parsed["exp"] = int(parsed.get("exp", 0)) + exp
			continue
		(parsed["texts"] as Array).append(t)
	return parsed


func _extract_number(token: String, label: String) -> int:
	if not token.contains(label):
		return -1
	var re := RegEx.new()
	re.compile(label + "[×xX]?(\\d+)")
	var m := re.search(token)
	if m == null:
		return 0
	return int(m.get_string(1))


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("GameState")


func _data_tables() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("DataTables")


func _sync() -> void:
	var gs := _game_state()
	if gs != null:
		gs.flags[FLAG_KEY] = to_dict()


# ---- 旧 Demo 兼容层（表现层按 v13 口径重写后移除）----

func reset() -> void:
	_quests.clear()


## 旧入口别名：接取任务（v13 走 start_quest）。追踪条目由 get_tracker_text 按首个进行中任务派生。
func accept(id: String) -> bool:
	return start_quest(id)


## 事件入账：legacy 事件计数保留；进行中任务当前步绑定事件命中即推进一步。
## 事件集合：talk_npc / read_note / enemy_killed / wine_drunk / battle_won / explore_mark /
## night_ring_enter_house / boss_ready 等 CSV step_events 声明的事件。
## entity_id 用于走访去重登记（如 npc_id）；不传则只按事件名匹配。
func report_event(event_name: String, amount: int = 1, entity_id: String = "") -> void:
	if event_name == "":
		return
	var legacy: Dictionary = flags_legacy_events()
	legacy[event_name] = int(legacy.get(event_name, 0)) + amount
	for id in _quests.keys():
		var state: Dictionary = _quests[id]
		if str(state.get("status", "")) != "active":
			continue
		var step := int(state.get("step", 0))
		var alts := _step_event_alts(id, step)
		if alts.is_empty() or not alts.has(event_name):
			continue
		# step0 走访去重：同一 npc_id 重复入账不计数，凑齐不同 npc_id 才推进。
		if _is_npc_gate(id, step, event_name):
			var visited: Array = state.get("visited", [])
			if entity_id != "" and not visited.has(entity_id):
				visited.append(entity_id)
				state["visited"] = visited
			if visited.size() < Q1_VISIT_NPC_COUNT:
				continue
		# step3 三地点登记：祠堂/池底/阁楼各一次，齐套才推进。
		elif _is_site_gate(id, step, event_name):
			var sites: Array = state.get("sites", [])
			if entity_id != "" and not sites.has(entity_id):
				sites.append(entity_id)
				state["sites"] = sites
			if sites.size() < Q1_SITE_COUNT:
				continue
		complete_step(id, step)
		# G-1：主线末步完成即 Boss 入口就绪，置位并发 boss_ready 信号。
		if step == _steps(id).size() - 1:
			state["boss_ready"] = true
			boss_ready.emit(id)


## G-1：任务 Boss 入口是否就绪（主线走到末步并完成后为真）。
func is_boss_ready(id: String) -> bool:
	var c := _canonical(id)
	if not _quests.has(c):
		return false
	return bool(_quests[c].get("boss_ready", false))


func flags_legacy_events() -> Dictionary:
	var gs := _game_state()
	if gs == null:
		return {}
	if not gs.flags.has("legacy_events"):
		gs.flags["legacy_events"] = {}
	return gs.flags["legacy_events"]
