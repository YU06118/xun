extends Node
## QuestManager：任务接取、进度、奖励与追踪（设计书 5.4 / 12.4）
## 数据来源：data/story/quests.csv（章节任务）；任务目标事件由外部调用 report_event()。

signal quest_accepted(quest_id: String)
signal quest_progress(quest_id: String, objective_id: String, current: int, target: int)
signal quest_completed(quest_id: String)
signal tracked_changed(quest_id: String)

var active_quests: Dictionary = {}   # quest_id -> {state, objectives:{objective_id: current}}
var completed_quests: Array = []
var tracked_quest_id: String = ""


func _ready() -> void:
	pass


func reset() -> void:
	active_quests.clear()
	completed_quests.clear()
	tracked_quest_id = ""


func accept(quest_id: String) -> bool:
	if active_quests.has(quest_id) or completed_quests.has(quest_id):
		return false
	var row: Dictionary = _quest_row(quest_id)
	if row.is_empty():
		push_warning("[QuestManager] 未知任务：" + quest_id)
		return false
	var objectives: Dictionary = {}
	for obj_id in _objective_ids(row):
		objectives[obj_id] = 0
	active_quests[quest_id] = {"state": "active", "objectives": objectives}
	quest_accepted.emit(quest_id)
	if tracked_quest_id == "":
		tracked_quest_id = quest_id
		tracked_changed.emit(quest_id)
	return true


func track(quest_id: String) -> void:
	if active_quests.has(quest_id):
		tracked_quest_id = quest_id
		tracked_changed.emit(quest_id)


func report_event(event_name: String, amount: int = 1) -> void:
	# 任务目标列：objective_1_event / objective_1_target / objective_1_text
	for quest_id in active_quests.keys():
		var row: Dictionary = _quest_row(quest_id)
		if row.is_empty():
			continue
		var changed: bool = false
		for obj_id in active_quests[quest_id]["objectives"].keys():
			var key_index: String = str(obj_id).replace("obj_", "")
			if str(row.get("objective_%s_event" % key_index, "")) != event_name:
				continue
			var current: int = int(active_quests[quest_id]["objectives"][obj_id])
			var target: int = DataTables.to_int(row.get("objective_%s_target" % key_index, 1), 1)
			if current < target:
				current = mini(current + amount, target)
				active_quests[quest_id]["objectives"][obj_id] = current
				quest_progress.emit(quest_id, obj_id, current, target)
				changed = true
		if changed and _is_complete(quest_id):
			_complete(quest_id)


func _is_complete(quest_id: String) -> bool:
	var row: Dictionary = _quest_row(quest_id)
	if row.is_empty():
		return false
	for obj_id in active_quests[quest_id]["objectives"].keys():
		var key_index: String = str(obj_id).replace("obj_", "")
		var target: int = DataTables.to_int(row.get("objective_%s_target" % key_index, 1), 1)
		if int(active_quests[quest_id]["objectives"][obj_id]) < target:
			return false
	return true


func _complete(quest_id: String) -> void:
	var row: Dictionary = _quest_row(quest_id)
	active_quests[quest_id]["state"] = "completed"
	active_quests.erase(quest_id)
	completed_quests.append(quest_id)
	_grant_rewards(row)
	quest_completed.emit(quest_id)
	if tracked_quest_id == quest_id:
		tracked_quest_id = ""
		for candidate in active_quests.keys():
			tracked_quest_id = candidate
			break
		tracked_changed.emit(tracked_quest_id)


func _grant_rewards(row: Dictionary) -> void:
	var exp_reward: int = DataTables.to_int(row.get("reward_exp", 0), 0)
	if exp_reward > 0:
		GameState.gain_exp(exp_reward)
	var money_reward: int = DataTables.to_int(row.get("reward_money", 0), 0)
	if money_reward > 0:
		GameState.add_currency(money_reward)


func get_tracked_quest() -> Dictionary:
	if tracked_quest_id == "":
		return {}
	var row: Dictionary = _quest_row(tracked_quest_id)
	if row.is_empty():
		return {}
	var result: Dictionary = row.duplicate(true)
	result["state"] = str(active_quests.get(tracked_quest_id, {}).get("state", "completed"))
	result["objectives_state"] = active_quests.get(tracked_quest_id, {}).get("objectives", {})
	return result


func _quest_row(quest_id: String) -> Dictionary:
	if not has_node("/root/DataTables"):
		return {}
	for row in DataTables.get_table("quests"):
		if str(row.get("quest_id", "")) == quest_id:
			return row
	return {}


func _objective_ids(row: Dictionary) -> Array:
	var ids: Array = []
	for i in range(1, 6):
		if str(row.get("objective_%d_event" % i, "")) != "":
			ids.append("obj_%d" % i)
	return ids


func to_dict() -> Dictionary:
	return {
		"active_quests": active_quests.duplicate(true),
		"completed_quests": completed_quests.duplicate(true),
		"tracked_quest_id": tracked_quest_id,
	}


func from_dict(data: Dictionary) -> void:
	active_quests = (data.get("active_quests", {}) as Dictionary).duplicate(true)
	completed_quests = (data.get("completed_quests", []) as Array).duplicate(true)
	tracked_quest_id = str(data.get("tracked_quest_id", ""))
