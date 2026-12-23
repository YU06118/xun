## DataTables 自动加载
## 读取 res://data/numbers、data/rules、data/localization、data/story、data/world 下的 CSV。
## 目录不存在或表缺失不崩：get_table 返回空数组，find_row 返回空字典。
## CSV 约定：UTF-8，首行表头；空值留空；数字解析失败回落 0。

extends Node

signal locale_changed(locale: String)

## 表名（去 .csv 后缀）-> 行字典数组
var tables: Dictionary = {}
## 当前加载根目录
var root_dir: String = "res://data"
## 当前语言（t() 先查该语言表，缺失回落 zh_CN）
var locale: String = "zh_CN"

## 已确认可用的语言清单（M7 四语）
const LOCALES: Array = ["zh_CN", "zh_TW", "en_US", "ja_JP"]

const _SUBDIRS: Array[String] = ["numbers", "rules", "localization", "story", "generated", "legacy", "world"]


func _ready() -> void:
	load_all(root_dir)


## 加载根目录下全部子表；目录不存在时静默跳过
func load_all(dir: String = "res://data") -> void:
	root_dir = dir
	tables.clear()
	for sub in _SUBDIRS:
		_load_dir(dir.path_join(sub))


## 重新加载当前根目录
func reload() -> void:
	load_all(root_dir)


## 取表；表不存在返回空数组。--script 模式下 _ready 可能早于文件系统就绪，这里兜底重载一次。
func get_table(name: String) -> Array[Dictionary]:
	if tables.is_empty() and DirAccess.dir_exists_absolute(root_dir):
		load_all(root_dir)
	if tables.has(name):
		return tables[name]
	return []


## 按 key=value 查一行；未命中返回空字典
func find_row(table: String, key: String, value: String) -> Dictionary:
	for row in get_table(table):
		if row.has(key) and str(row[key]) == value:
			return row
	return {}


func _load_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.get_extension().to_lower() == "csv":
			_load_csv(path.path_join(file_name))
		file_name = dir.get_next()
	dir.list_dir_end()


func _load_csv(file_path: String) -> void:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return
	var header: Array = file.get_csv_line()
	if header.is_empty():
		file.close()
		return
	var rows: Array[Dictionary] = []
	while not file.eof_reached():
		var line: Array = file.get_csv_line()
		if line.is_empty():
			continue
		var all_empty := true
		for cell in line:
			if str(cell).strip_edges() != "":
				all_empty = false
				break
		if all_empty:
			continue
		var row: Dictionary = {}
		for i in header.size():
			var cell: String = ""
			if i < line.size():
				cell = str(line[i])
			row[header[i]] = _coerce(cell)
		rows.append(row)
	file.close()
	var table_name := file_path.get_file().get_basename()
	tables[table_name] = rows


## 数字字段尽量转 int/float，失败保留字符串；空串回落空字符串
func _coerce(cell: String):
	if cell == "":
		return ""
	if cell.is_valid_int():
		return int(cell)
	if cell.is_valid_float():
		return float(cell)
	return cell

# ---- 旧 Demo 适配层（逐步替换表现层调用后可移除）----

func get_row(table: String, id: String, key: String = "id") -> Dictionary:
	return find_row(table, key, id)


func has_table(table: String) -> bool:
	return tables.has(table)


func to_number(cell: Variant, fallback: float = 0.0) -> float:
	if cell is float or cell is int:
		return float(cell)
	if cell is String and (cell as String).is_valid_float():
		return float(cell)
	return fallback


func to_int(cell: Variant, fallback: int = 0) -> int:
	return int(to_number(cell, float(fallback)))


## 切换当前语言；非法取值回落 zh_CN。变更后发 locale_changed，供可见界面刷新文案。
func set_locale(lang: String) -> void:
	var normalized := str(lang).strip_edges()
	if not LOCALES.has(normalized):
		normalized = "zh_CN"
	if normalized != locale:
		locale = normalized
		locale_changed.emit(locale)


func t(key: String, fallback: String = "") -> String:
	if locale != "zh_CN":
		var row_loc := find_row(locale, "key", key)
		if not row_loc.is_empty():
			return str(row_loc.get("text", fallback))
	var row := find_row("zh_CN", "key", key)
	if row.is_empty():
		return fallback
	return str(row.get("text", fallback))
