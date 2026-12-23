## GhostManager 自动加载（M3b 实装）
## 主祟/行当数据、戏份/入戏/出戏、复苏度三格、压祟句每场一次标记、祟醒 12 秒模板。
## 行当文案、忌讳、三件事、压祟句全部来自 data/rules/ghosts.csv，脚本不写死规则文案。
## 存档口径：各区状态与复苏度同步进 GameState.flags["ghosts"]，复苏度同时镜像到
## GameState.revive；另提供 to_dict/from_dict 供测试往返与容错读取。
## 口径依据：v1.3 全文 §3.5.8（行 264–270）、§3.5.9（行 274–283）、§8.3.3（行 991–1002）、§5.3（行 713）。

extends Node

## 祟醒失控动作模板钩子（接入 player 自动走位）：章节 + ghosts.csv 的 frenzy_behavior
signal frenzy_action_requested(chapter: int, behavior: String)
signal frenzy_ended(chapter: int)
signal revive_changed(revive: int)

## 祟醒失控时长（§3.5.9 行 281/283：失控 12 秒）
const FRENZY_DURATION: float = 12.0
## 祟醒结束醉意绝对增量（§8.3.3 表 53 行 998：醉意加 20，不乘酒量系数）
const FRENZY_END_INTOX: float = 20.0
const REVIVE_MAX: int = 3
const FLAG_KEY: String = "ghosts"

var _states: Dictionary = {}          # chapter -> {role_claimed, scene_count, actions_done: Array, in_role}
var _revive: int = 0
var _frenzy_chapter: int = -1
var _frenzy_left: float = 0.0
var _press_line_used: Dictionary = {} # chapter -> bool
var _current_chapter: int = 1


func _ready() -> void:
	# 读档还原只走 GameState.state_restored 信号；启动时 flags 为空，不预读
	var gs := _game_state()
	if gs != null and not gs.state_restored.is_connected(_on_state_restored):
		gs.state_restored.connect(_on_state_restored)
	_sync_chapter_from_state()


func _on_state_restored() -> void:
	var gs := _game_state()
	if gs != null and gs.flags.has(FLAG_KEY):
		from_dict(gs.flags[FLAG_KEY])
	# 旧档/中断档若残留 protect 但 GM 不在祟醒，复位保护标志，避免生命被锁 1
	if gs != null and gs.frenzy_protect and not is_in_frenzy():
		gs.frenzy_protect = false
	_sync_chapter_from_state()


func _process(delta: float) -> void:
	tick(delta)


## 取本区主祟/行当数据（CSV 行 + 当前区状态合并）
func get_ghost(chapter: int) -> Dictionary:
	var row := _row(chapter)
	var state: Dictionary = _states.get(chapter, _default_state())
	var out: Dictionary = row.duplicate() if not row.is_empty() else {}
	out["role_claimed"] = bool(state.get("role_claimed", false))
	out["scene_count"] = int(state.get("scene_count", 0))
	out["actions_done"] = (state.get("actions_done", []) as Array).duplicate()
	out["in_role"] = bool(state.get("in_role", false))
	return out


## 领行当；重复领取不重复计入；CSV 无此区返回 false
func claim_role(chapter: int) -> bool:
	if _row(chapter).is_empty():
		return false
	if not _states.has(chapter):
		_states[chapter] = _default_state()
	if bool(_states[chapter].get("role_claimed", false)):
		return false
	_states[chapter]["role_claimed"] = true
	_sync()
	return true


## 行当动作：三件事各 +1 戏份，同一件本轮不重复计；满 3 入戏。
## 返回 {ok, reason, scene_count, in_role}
func do_role_action(chapter: int, action_id: String) -> Dictionary:
	if action_id == "":
		return {"ok": false, "reason": "empty_action"}
	if not _states.has(chapter) or not bool(_states[chapter].get("role_claimed", false)):
		return {"ok": false, "reason": "no_role"}
	var row := _row(chapter)
	var actions := [
		str(row.get("action_1", "")),
		str(row.get("action_2", "")),
		str(row.get("action_3", "")),
	]
	if not actions.has(action_id):
		return {"ok": false, "reason": "unknown_action"}
	var state: Dictionary = _states[chapter]
	var done: Array = state.get("actions_done", [])
	if done.has(action_id):
		return {"ok": false, "reason": "repeat"}
	done.append(action_id)
	state["actions_done"] = done
	state["scene_count"] = int(state.get("scene_count", 0)) + 1
	if int(state["scene_count"]) >= 3:
		state["in_role"] = true
	_sync()
	return {"ok": true, "scene_count": state["scene_count"], "in_role": state["in_role"]}


## 忌讳违反：已领行当则出戏清戏份；戏份>0 时复苏度 +1，戏份 0 只提示不加；未领取不结算。
## 祟醒期间不判违规、不出戏（§3.5.9 行 283 / §8.3.3 行 1002）。
func taboo_violation(chapter: int, event: String) -> void:
	if event == "" or is_in_frenzy():
		return
	if not _states.has(chapter) or not bool(_states[chapter].get("role_claimed", false)):
		return
	var state: Dictionary = _states[chapter]
	var had_scene := int(state.get("scene_count", 0)) > 0
	if had_scene:
		add_revive("taboo", chapter)
	_clear_chapter_state(chapter)
	_sync()


## 复苏度 +1（封顶 3）；入戏保护：source 为残酿技/压祟句且该区 in_role 时最多停在 2。
## source 取值："mechanic" 残酿技 / "press_line" 压祟句 / "taboo" 做错忌讳。返回当前格数。
## 祟醒期间复苏锁定不变（§3.5.9 行 283）。
func add_revive(source: String, area: int = 0) -> int:
	if is_in_frenzy():
		return _revive
	var protected := source in ["mechanic", "press_line"]
	var in_role := false
	if _states.has(area):
		in_role = bool(_states[area].get("in_role", false))
	var cap := 2 if (protected and in_role) else REVIVE_MAX
	var prev := _revive
	_revive = clamp(_revive + 1, 0, cap)
	_mirror_revive()
	_sync()
	# 第 1 格预警：菸劇说一句反话（§8.3.3 表 53 行 996）
	if prev == 0 and _revive == 1:
		_say_retort()
	# 达到本区祟醒阈值（ghosts.csv frenzy_threshold，缺省 3）自动进入祟醒
	if _revive >= _frenzy_threshold(area):
		start_frenzy(area)
	return _revive


## 土地庙供奉：复苏度 -1，供一碗酒（库存第一瓶）；库存为空时仍可供奉但不扣酒（白盒占位口径）。
## 返回剩余格数。
func shrine_offering() -> int:
	_consume_one_wine()
	_revive = clamp(_revive - 1, 0, REVIVE_MAX)
	_mirror_revive()
	_sync()
	return _revive


## 压祟句每场 Boss 一次标记；已用过返回 false
func mark_press_line_used(chapter: int) -> bool:
	if bool(_press_line_used.get(chapter, false)):
		return false
	_press_line_used[chapter] = true
	_sync()
	return true


## 压祟句本场是否已用过（战斗层查询是否施加 5 秒机制锁）。
func is_press_line_used(chapter: int) -> bool:
	return bool(_press_line_used.get(chapter, false))


## 当前章节压祟句是否已用过（HUD 状态位用，章节口径与内部 _current_chapter 一致）。
func press_line_used_current() -> bool:
	return is_press_line_used(_current_chapter)


## 清本场压祟句标记（换场/重开 Boss 时调用）
func reset_battle_marks() -> void:
	_press_line_used.clear()
	_sync()


## 启动祟醒：12 秒；结束时复苏清零、醉意 +20（绝对，不乘酒量系数）、清当前区戏份。
## 失控走位模板由 player 接入；已在祟醒中不重复触发。
func start_frenzy(chapter: int) -> void:
	if is_in_frenzy():
		return
	_frenzy_chapter = chapter
	_frenzy_left = FRENZY_DURATION
	var gs := _game_state()
	if gs != null:
		gs.frenzy_protect = true
	var row := _row(chapter)
	frenzy_action_requested.emit(chapter, str(row.get("frenzy_behavior", "")))
	_say_frenzy_line()
	_sync()


func is_in_frenzy() -> bool:
	return _frenzy_chapter >= 0 and _frenzy_left > 0.0


## 祟醒倒计时；结束结算复苏清零 / 醉意 +20 / 清戏份 / 复位保护 / 发 frenzy_ended
func tick(delta: float) -> void:
	if _frenzy_chapter < 0:
		return
	_frenzy_left -= delta
	if _frenzy_left <= 0.0:
		var ended := _frenzy_chapter
		_revive = 0
		_mirror_revive()
		var gs := _game_state()
		if gs != null:
			gs.frenzy_protect = false
			gs.add_intox_absolute(FRENZY_END_INTOX)
		_clear_chapter_state(ended)
		_frenzy_chapter = -1
		_sync()
		frenzy_ended.emit(ended)


## 当前区编号（与 GameState.current_chapter 双向同步）
func current_chapter() -> int:
	return _current_chapter


## HUD 复苏度状态：{revive, max, in_role, frenzy}
func get_revive_hud_state() -> Dictionary:
	var state: Dictionary = _states.get(_current_chapter, {})
	return {
		"revive": _revive,
		"max": REVIVE_MAX,
		"in_role": bool(state.get("in_role", false)),
		"frenzy": is_in_frenzy(),
	}


## 祟醒目标信息（player 自动走位用）：{chapter, taboo_event, taboo_cond, behavior, left}
func get_frenzy_target() -> Dictionary:
	var row := _row(_frenzy_chapter)
	return {
		"chapter": _frenzy_chapter,
		"taboo_event": str(row.get("taboo_event", "")),
		"taboo_cond": str(row.get("taboo_cond", "")),
		"behavior": str(row.get("frenzy_behavior", "")),
		"left": _frenzy_left,
	}


## 切换当前区（HUD 金边与行当区块按区显示）；同步写回 GameState.current_chapter
func set_current_chapter(chapter: int) -> void:
	_current_chapter = chapter
	var gs := _game_state()
	if gs != null:
		gs.current_chapter = chapter


func get_revive() -> int:
	return _revive


## 新游戏/重开：清行当状态、复苏、压祟句标记与祟醒瞬态；复位保护标志
func reset() -> void:
	_states.clear()
	_revive = 0
	_frenzy_chapter = -1
	_frenzy_left = 0.0
	_press_line_used.clear()
	var gs := _game_state()
	if gs != null:
		gs.frenzy_protect = false
	_mirror_revive()
	_sync()


func to_dict() -> Dictionary:
	return {
		"states": _states.duplicate(true),
		"revive": _revive,
		"press_line_used": _press_line_used.duplicate(true),
		"current_chapter": _current_chapter,
		"frenzy_chapter": _frenzy_chapter,
		"frenzy_left": _frenzy_left,
	}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	if d.has("states") and d["states"] is Dictionary:
		_states = _int_key_dict(d["states"])
	if d.has("revive"):
		_revive = clamp(_safe_int(d["revive"], 0), 0, REVIVE_MAX)
	if d.has("press_line_used") and d["press_line_used"] is Dictionary:
		_press_line_used = _int_key_dict(d["press_line_used"])
	if d.has("current_chapter"):
		_current_chapter = _safe_int(d["current_chapter"], 1)
	# 祟醒瞬态随存档往返；缺字段/类型错/越界容错，不崩
	if d.has("frenzy_chapter"):
		_frenzy_chapter = _safe_int(d["frenzy_chapter"], -1)
	else:
		_frenzy_chapter = -1
	if d.has("frenzy_left"):
		_frenzy_left = max(0.0, float(d["frenzy_left"]) if d["frenzy_left"] is float or d["frenzy_left"] is int else 0.0)
	else:
		_frenzy_left = 0.0
	if _frenzy_chapter < 0:
		_frenzy_left = 0.0
	_mirror_revive()
	# 章节字段写回 GameState.current_chapter
	var gs := _game_state()
	if gs != null:
		gs.current_chapter = _current_chapter
	_sync()


## JSON 往返后章节键会变成字符串，统一归一为 int
func _int_key_dict(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in src:
		out[int(k)] = src[k]
	return out


# ---- 内部 ----

func _default_state() -> Dictionary:
	return {"role_claimed": false, "scene_count": 0, "actions_done": [], "in_role": false}


func _row(chapter: int) -> Dictionary:
	var dt := _data_tables()
	if dt == null:
		return {}
	return dt.find_row("ghosts", "chapter", str(chapter))


## 本区祟醒阈值（ghosts.csv frenzy_threshold，缺省 3）
func _frenzy_threshold(chapter: int) -> int:
	var row := _row(chapter)
	if row.is_empty():
		return REVIVE_MAX
	return int(row.get("frenzy_threshold", REVIVE_MAX))


func _clear_chapter_state(chapter: int) -> void:
	if not _states.has(chapter):
		return
	_states[chapter]["scene_count"] = 0
	_states[chapter]["actions_done"] = []
	_states[chapter]["in_role"] = false


func _mirror_revive() -> void:
	var gs := _game_state()
	if gs != null:
		gs.revive = _revive
	revive_changed.emit(_revive)


## 安全整数解析：类型错/空串回落 fallback（旧档容错）
func _safe_int(v, fallback: int) -> int:
	if v is int:
		return v
	if v is float:
		return int(v)
	if v is String and (v as String).is_valid_int():
		return int(v)
	return fallback


## 从 GameState.current_chapter 拉取章节
func _sync_chapter_from_state() -> void:
	var gs := _game_state()
	if gs != null:
		_current_chapter = int(gs.current_chapter)


## 第 1 格菸劇反话（文案走 zh_CN.csv，不写死）
func _say_retort() -> void:
	var hud := _hud()
	if hud != null:
		hud.call("show_system_line", DataTables.t("ghost.retort_l1", "瞧你这样，稳得很，什么事都不会出。"), 3.0)


## 祟醒触发台词（文案走 zh_CN.csv）；失控提示另走 toast，避免与菸劇台词挤在同一行
func _say_frenzy_line() -> void:
	var hud := _hud()
	if hud == null:
		return
	hud.call("show_system_line", DataTables.t("ghost.frenzy_line", "灯灭了，可别顺着声回头。"), 3.0)
	hud.call("show_toast", DataTables.t("ghost.frenzy_warning", "祟醒失控：意识被牵着手往忌讳处去，撑住。"), 3.0)


## 供酒消耗库存第一瓶；无库存不扣（白盒占位口径）
func _consume_one_wine() -> void:
	var gs := _game_state()
	if gs == null:
		return
	for wine_id in gs.wines.keys():
		var left := int(gs.wines[wine_id]) - 1
		if left <= 0:
			gs.wines.erase(wine_id)
		else:
			gs.wines[wine_id] = left
		gs.wine_slots_changed.emit()
		return


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("GameState")


func _data_tables() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("DataTables")


func _hud() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("Hud")


func _sync() -> void:
	var gs := _game_state()
	if gs != null:
		gs.flags[FLAG_KEY] = to_dict()
