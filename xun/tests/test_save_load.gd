## v1.3 存档基线测试（headless）
## 覆盖：整数槽位存读档往返字段一致、空槽/坏档/空文件/旧 v1.10 档拒绝、版本号识别、
## 非法槽位、清槽、旧字符串槽位兼容接口、GameState 容错读取。
## 运行：$G --headless --path <xun> --script res://tests/test_save_load.gd

extends SceneTree

const SLOT := 1
const LEGACY_SLOT := 2

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _sm: Node


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_sm = root.get_node_or_null("SaveManager")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _run() -> void:
	_check("GameState 已就绪", _gs != null)
	_check("SaveManager 已就绪", _sm != null)
	if _sm == null:
		return

	# 清理测试槽
	_sm.clear_slot(SLOT)
	_sm.clear_slot(LEGACY_SLOT)

	# ---- 往返字段一致 ----
	if _gs != null:
		_gs.hp = 1500.0
		_gs.mp = 77.0
		_gs.intox = 33.0
		_gs.exp = 120
		_gs.wines = {"zhuojiu": 2, "qingmeiniang": 1}
		_gs.materials = {"dao_sui": 4}
		_gs.attrs = {"生命": 3, "酒量": 2}
		_gs.flags = {"kills": 7, "money": 210}

	_check("合法槽位写入成功", bool(_sm.save(SLOT, _gs.to_dict())))
	var loaded: Dictionary = _sm.load(SLOT)
	_check("合法档读取非空", not loaded.is_empty())
	_check("往返 hp 一致", float(loaded.get("hp", -1)) == 1500.0)
	_check("往返 mp 一致", float(loaded.get("mp", -1)) == 77.0)
	_check("往返 intox 一致", float(loaded.get("intox", -1)) == 33.0)
	_check("往返 exp 一致", int(loaded.get("exp", -1)) == 120)
	_check("往返 wines 一致", loaded.get("wines", {}).get("zhuojiu", 0) == 2)
	_check("往返 materials 一致", loaded.get("materials", {}).get("dao_sui", 0) == 4)
	_check("往返 attrs 一致", loaded.get("attrs", {}).get("酒量", 0) == 2)
	_check("往返 flags 一致", loaded.get("flags", {}).get("money", 0) == 210)

	# ---- 空槽 ----
	_sm.clear_slot(SLOT)
	_check("空槽读取返回空字典", _sm.load(SLOT).is_empty())
	_check("空槽 has_save=false", not bool(_sm.has_save(SLOT)))

	# ---- 坏档：非 JSON ----
	_write_raw(LEGACY_SLOT, "这不是一段 JSON")
	_check("坏档读取返回空字典", _sm.load(LEGACY_SLOT).is_empty())
	_check("坏档版本号解析为 -1", int(_sm.load_version(LEGACY_SLOT)) == -1)

	# ---- 空文件 ----
	_write_raw(LEGACY_SLOT, "")
	_check("空文件读取返回空字典", _sm.load(LEGACY_SLOT).is_empty())

	# ---- 旧 v1.10 档拒绝（version=1） ----
	_write_raw(LEGACY_SLOT, JSON.stringify({"version": 1, "state": {"hp": 999}}))
	_check("旧档版本号识别为 1", int(_sm.load_version(LEGACY_SLOT)) == 1)
	_check("旧档拒绝读取（空字典）", _sm.load(LEGACY_SLOT).is_empty())
	_check("旧档未被静默覆盖", int(_sm.load_version(LEGACY_SLOT)) == 1)

	# ---- 信封缺 state 拒绝 ----
	_write_raw(LEGACY_SLOT, JSON.stringify({"version": 2, "other": {}}))
	_check("缺 state 读取为空", _sm.load(LEGACY_SLOT).is_empty())

	# ---- 非法槽位 ----
	_check("槽位 -1 写入失败", not bool(_sm.save(-1, {})))
	_check("槽位 6 写入失败", not bool(_sm.save(6, {})))
	_check("非法槽位 has_save=false", not bool(_sm.has_save(-1)))

	# ---- 旧字符串槽位兼容接口 ----
	_check("旧接口 save_game(auto) 成功", bool(_sm.save_game("auto")))
	_check("旧接口 has_save_named(auto)", bool(_sm.has_save_named("auto")))
	_check("旧接口 latest_slot=auto", str(_sm.latest_slot()) == "auto")
	var summary: Dictionary = _sm.slot_summary("auto")
	_check("槽位摘要版本兼容", int(summary.get("version", 0)) == 2 and bool(summary.get("compatible", false)))
	_check("旧接口 load_game(auto) 成功", bool(_sm.load_game("auto")))

	# ---- GameState 容错读取 ----
	if _gs != null:
		_gs.from_dict({"hp": "坏值", "revive": 99, "attrs": "not_dict", "wines": 123})
		_check("类型错容错 hp 不崩", float(_gs.hp) >= 0.0)
		_check("revive 越界夹到 3", int(_gs.revive) <= 3)
		_check("坏 attrs 回落为空字典", _gs.attrs is Dictionary)

	_sm.clear_slot(SLOT)
	_sm.clear_slot(LEGACY_SLOT)
	_sm.clear_slot(0)


func _write_raw(slot: int, text: String) -> void:
	var file := FileAccess.open("user://saves/slot_%d.json" % slot, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()


func _finish() -> void:
	_print_result()
	quit(1 if _fail > 0 else 0)


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _print_result() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
