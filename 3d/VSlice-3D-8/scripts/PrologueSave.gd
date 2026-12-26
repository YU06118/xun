extends RefCounted


const PrologueConfig = preload("res://scripts/PrologueConfig.gd")

static func exists() -> bool:
	return FileAccess.file_exists(PrologueConfig.SAVE_PATH)

static func load_dict() -> Dictionary:
	if not exists():
		return {}
	var f: FileAccess = FileAccess.open(PrologueConfig.SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	if text.strip_edges() == "":
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = parsed
	if str(d.get("magic", "")) != PrologueConfig.SAVE_MAGIC:
		return {}
	if int(d.get("version", -1)) != PrologueConfig.SAVE_VERSION:
		return {}
	if not bool(d.get("prologue_done", false)):
		return {}
	return d

static func save_dict(payload: Dictionary) -> bool:
	var data: Dictionary = payload.duplicate(true)
	data["magic"] = PrologueConfig.SAVE_MAGIC
	data["version"] = PrologueConfig.SAVE_VERSION
	data["saved_at_unix"] = Time.get_unix_time_from_system()
	var dir_path: String = PrologueConfig.SAVE_PATH.get_base_dir()
	var dir_global: String = ProjectSettings.globalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(dir_global):
		DirAccess.make_dir_recursive_absolute(dir_global)
	var f: FileAccess = FileAccess.open(PrologueConfig.SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t", false))
	f.flush()
	f.close()
	return FileAccess.file_exists(PrologueConfig.SAVE_PATH)

static func clear() -> bool:
	if not exists():
		return true
	var err: int = DirAccess.remove_absolute(ProjectSettings.globalize_path(PrologueConfig.SAVE_PATH))
	return err == OK or not exists()

static func default_payload() -> Dictionary:
	return {
		"magic": PrologueConfig.SAVE_MAGIC,
		"version": PrologueConfig.SAVE_VERSION,
		"prologue_done": true,
		"mainline_started": true,
		"selection": {},
		"applied": {},
		"progress": {
			"memory_talked": false,
			"dummy_defeated": false,
			"pool_bound": true,
			"panel_demo_done": true,
		},
	}
