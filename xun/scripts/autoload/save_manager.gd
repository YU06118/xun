extends Node
## SaveManager：5 槽手动 + 1 槽自动存档（设计书 7.7 / 10.2 / 12.4）
## 存档写入 user://saves/，单文件 JSON。

signal save_completed(slot: String)
signal load_completed(slot: String)

const SAVE_DIR := "user://saves"
const MANUAL_SLOTS: Array = ["slot_1", "slot_2", "slot_3", "slot_4", "slot_5"]
const AUTO_SLOT := "auto"
const SAVE_VERSION := 1


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


func save_game(slot: String = "auto") -> bool:
	var data: Dictionary = {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"game_state": GameState.to_dict(),
		"quests": QuestManager.to_dict(),
		"rules": RuleManager.to_dict(),
	}
	var path: String = _slot_path(slot)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[SaveManager] 无法写入存档：" + path)
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	save_completed.emit(slot)
	return true


func load_game(slot: String = "auto") -> bool:
	var path: String = _slot_path(slot)
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed
	GameState.from_dict(data.get("game_state", {}))
	QuestManager.from_dict(data.get("quests", {}))
	RuleManager.from_dict(data.get("rules", {}))
	load_completed.emit(slot)
	return true


func has_save(slot: String) -> bool:
	return FileAccess.file_exists(_slot_path(slot))


func slot_summary(slot: String) -> Dictionary:
	var path: String = _slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {}
	var data: Dictionary = parsed
	var state: Dictionary = data.get("game_state", {})
	var hero: Dictionary = state.get("hero", {})
	return {
		"slot": slot,
		"saved_at": str(data.get("saved_at", "")),
		"chapter": int(state.get("chapter", 1)),
		"level": int(hero.get("level", 1)),
		"name": str(hero.get("name", "")),
	}


func latest_slot() -> String:
	if has_save(AUTO_SLOT):
		return AUTO_SLOT
	for slot in MANUAL_SLOTS:
		if has_save(slot):
			return slot
	return ""


func _slot_path(slot: String) -> String:
	return "%s/%s.json" % [SAVE_DIR, slot]
