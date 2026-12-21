## SaveManager 自动加载（v1.3 规则基线口径）
## 6 个槽位：自动槽 0 + 手动槽 1–5，JSON 读写 user://saves/slot_<n>.json。
## 单层 GameState 序列化：信封 {version:2, state:{...}}；旧 v1.10 存档首版拒绝（不崩、不静默覆盖）。
## 读写失败返回 false / 空字典，不抛异常。

extends Node

signal save_completed(slot: String)
signal load_completed(slot: String)

const SLOT_AUTO: int = 0
const SLOT_MIN: int = 1
const SLOT_MAX: int = 5
const SAVE_DIR: String = "user://saves"
const SAVE_VERSION: int = 2
## 旧版存档版本号（v1.10 口径），用于识别并拒绝
const LEGACY_VERSION: int = 1

# 旧 Demo 字符串槽位名 → 整数槽位
const _SLOT_BY_NAME: Dictionary = {
	"auto": 0,
	"slot_1": 1,
	"slot_2": 2,
	"slot_3": 3,
	"slot_4": 4,
	"slot_5": 5,
}
# 旧 Demo 兼容常量
const AUTO_SLOT: String = "auto"
const MANUAL_SLOTS: Array = ["slot_1", "slot_2", "slot_3", "slot_4", "slot_5"]


# ---- v13 整数槽位接口 ----

## 存槽；成功返回 true
func save(slot: int, data: Dictionary) -> bool:
	if not _valid_slot(slot):
		return false
	_ensure_dir()
	var file := FileAccess.open(_path(slot), FileAccess.WRITE)
	if file == null:
		return false
	var envelope: Dictionary = {"version": SAVE_VERSION, "state": data}
	file.store_string(JSON.stringify(envelope))
	file.close()
	return true


## 读槽；不存在 / 损坏 / 空文件 / 旧版存档均返回空字典（拒绝不崩）
func load(slot: int) -> Dictionary:
	if not _valid_slot(slot) or not has_save(slot):
		return {}
	var file := FileAccess.open(_path(slot), FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	if text.strip_edges() == "":
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {}
	var data: Dictionary = parsed
	# 版本不符：旧 v1.10 存档拒绝，不迁移、不覆盖为空白
	var ver: int = int(_num(data.get("version", SAVE_VERSION), SAVE_VERSION))
	if ver != SAVE_VERSION:
		return {}
	if not data.has("state"):
		return {}
	var state: Variant = data["state"]
	var out: Dictionary = {}
	if state is Dictionary:
		out = state
	return out


## 存档版本号；无档返回 0，无法解析返回 -1。供探针识别旧档拒绝。
func load_version(slot: int) -> int:
	if not _valid_slot(slot) or not has_save(slot):
		return 0
	var file := FileAccess.open(_path(slot), FileAccess.READ)
	if file == null:
		return -1
	var text := file.get_as_text()
	file.close()
	if text.strip_edges() == "":
		return 0
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return -1
	return int(_num((parsed as Dictionary).get("version", 0), 0.0))


func has_save(slot: int) -> bool:
	if not _valid_slot(slot):
		return false
	return FileAccess.file_exists(_path(slot))


## 自动存档：序列化当前 GameState
func auto_save() -> bool:
	var gs := _game_state()
	if gs == null:
		return false
	return save(SLOT_AUTO, gs.to_dict())


## 自动读档；无档返回空字典
func auto_load() -> Dictionary:
	return self.load(SLOT_AUTO)

## 列出全部槽位状态：[{slot, has_save}]
func list_slots() -> Array:
	var out: Array = []
	for slot in range(SLOT_AUTO, SLOT_MAX + 1):
		out.append({"slot": slot, "has_save": has_save(slot)})
	return out


## 清空指定槽位（删除文件）
func clear_slot(slot: int) -> bool:
	if not _valid_slot(slot) or not has_save(slot):
		return false
	var dir := DirAccess.open(SAVE_DIR)
	if dir == null:
		return false
	return dir.remove(_path(slot)) == OK


# ---- 旧 Demo 字符串槽位兼容接口 ----

func _resolve_slot(slot: String) -> int:
	return int(_SLOT_BY_NAME.get(slot, -1))


func save_game(slot: String = "auto") -> bool:
	var idx := _resolve_slot(slot)
	if idx < 0:
		return false
	var gs := _game_state()
	if gs == null:
		return false
	var ok := save(idx, gs.to_dict())
	if ok:
		save_completed.emit(slot)
	return ok


func load_game(slot: String = "auto") -> bool:
	var idx := _resolve_slot(slot)
	if idx < 0:
		return false
	var loaded: Dictionary = self.load(idx)
	if loaded.is_empty():
		return false
	var gs := _game_state()
	if gs != null:
		gs.from_dict(loaded)
	load_completed.emit(slot)
	return true


func has_save_named(slot: String) -> bool:
	var idx := _resolve_slot(slot)
	return idx >= 0 and has_save(idx)


func slot_summary(slot: String) -> Dictionary:
	var idx := _resolve_slot(slot)
	if idx < 0 or not has_save(idx):
		return {}
	var ver := load_version(idx)
	return {"slot": slot, "version": ver, "compatible": ver == SAVE_VERSION}


func latest_slot() -> String:
	if has_save_named(AUTO_SLOT):
		return AUTO_SLOT
	for slot in MANUAL_SLOTS:
		if has_save_named(slot):
			return slot
	return ""


func _valid_slot(slot: int) -> bool:
	return slot == SLOT_AUTO or (slot >= SLOT_MIN and slot <= SLOT_MAX)


func _path(slot: int) -> String:
	return SAVE_DIR.path_join("slot_%d.json" % slot)


func _ensure_dir() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)


## --script 模式下 autoload 可能未实例化，取到时返回 null 由调用方容错
func _game_state() -> Node:
	return get_tree().root.get_node_or_null("GameState")


func _num(v: Variant, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback
