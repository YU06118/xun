extends RefCounted

const GameConfig = preload("res://scripts/GameConfig.gd")

# VSlice-3D-8 最小单槽存档：只序列化白盒可恢复状态，不接入正式存档系统。

static func save_dict(data: Dictionary) -> bool:
	var f: FileAccess = FileAccess.open(GameConfig.SAVE_PATH_RUN, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t", false))
	f.close()
	return true

static func load_dict() -> Dictionary:
	if not exists():
		return {}
	var f: FileAccess = FileAccess.open(GameConfig.SAVE_PATH_RUN, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = parsed
	if int(d.get("version", 0)) != GameConfig.SAVE_VERSION_RUN:
		return {}
	return d

static func exists() -> bool:
	return FileAccess.file_exists(GameConfig.SAVE_PATH_RUN)

static func clear() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameConfig.SAVE_PATH_RUN))
