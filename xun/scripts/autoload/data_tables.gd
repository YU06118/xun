extends Node
## DataTables：读取 data/ 下的 CSV 数据表（设计书 6.8 / 12.4 / 附录 E）
## 约定：CSV 第一行为表头，第一列 id/rule_id 为键；注释行以 # 开头会被忽略。
## 查找顺序：data/index.json（如有）→ 扫描 data/numbers 与 data/rules 目录。

const INDEX_PATH := "res://data/index.json"

var _tables: Dictionary = {}
var _loaded: bool = false
var last_error: String = ""


func _ready() -> void:
	reload()


func reload() -> void:
	_tables.clear()
	_loaded = false
	last_error = ""
	for path in _collect_csv_paths():
		var table_name: String = path.get_file().get_basename()
		_tables[table_name] = _parse_csv(path)
	_loaded = true


func has_table(table_name: String) -> bool:
	if not _loaded:
		reload()
	return _tables.has(table_name)


func get_table(table_name: String) -> Array:
	if not _loaded:
		reload()
	if not _tables.has(table_name):
		last_error = "数据表不存在：%s" % table_name
		push_warning("[DataTables] " + last_error)
		return []
	return _tables[table_name].duplicate(true)


func get_row(table_name: String, id_value: String, id_column: String = "id") -> Dictionary:
	var rows: Array = get_table(table_name)
	for row in rows:
		if str(row.get(id_column, "")) == id_value:
			return row
	return {}


## 把 CSV 字符串转数字；空串或非法值返回 default_value。
static func to_number(value: Variant, default_value: float = 0.0) -> float:
	if value is int or value is float:
		return float(value)
	var text: String = str(value).strip_edges()
	if text == "":
		return default_value
	if text.is_valid_int():
		return float(text.to_int())
	if text.is_valid_float():
		return text.to_float()
	return default_value


static func to_int(value: Variant, default_value: int = 0) -> int:
	return int(round(to_number(value, float(default_value))))


func table_names() -> Array:
	if not _loaded:
		reload()
	return _tables.keys()


func _collect_csv_paths() -> Array:
	var paths: Array = []
	if FileAccess.file_exists(INDEX_PATH):
		var f := FileAccess.open(INDEX_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary and parsed.has("tables"):
				for key in parsed["tables"].keys():
					var p: String = str(parsed["tables"][key])
					if not p.begins_with("res://"):
						p = "res://" + p
					paths.append(p)
	if not paths.is_empty():
		return paths
	for dir_path in ["res://data/numbers", "res://data/rules"]:
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and file_name.get_extension().to_lower() == "csv":
				paths.append(dir_path + "/" + file_name)
			file_name = dir.get_next()
		dir.list_dir_end()
	paths.sort()
	return paths


func _parse_csv(path: String) -> Array:
	var rows: Array = []
	if not FileAccess.file_exists(path):
		return rows
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("[DataTables] 无法读取：" + path)
		return rows
	# 读取表头（跳过 BOM 与注释行）
	var first_line: String = f.get_line()
	while first_line.begins_with("#"):
		first_line = f.get_line()
	var headers: Array = _split_csv_line(_strip_bom(first_line))
	while not f.eof_reached():
		var line: String = f.get_line()
		if line.strip_edges() == "" or line.begins_with("#"):
			continue
		var cells: Array = _split_csv_line(_strip_bom(line))
		if cells.size() == 0:
			continue
		var row: Dictionary = {}
		for i in range(headers.size()):
			var key: String = str(headers[i]).strip_edges()
			if key == "":
				continue
			row[key] = cells[i].strip_edges() if i < cells.size() else ""
		rows.append(row)
	f.close()
	return rows


func _strip_bom(text: String) -> String:
	if text.length() > 0 and text.unicode_at(0) == 0xFEFF:
		return text.substr(1)
	return text


## 轻量 CSV 解析：支持双引号包裹、逗号与换行转义、"" 转义。
func _split_csv_line(line: String) -> Array:
	var cells: Array = []
	var current: String = ""
	var in_quotes: bool = false
	var i: int = 0
	var length: int = line.length()
	while i < length:
		var ch: String = line[i]
		if in_quotes:
			if ch == "\"":
				if i + 1 < length and line[i + 1] == "\"":
					current += "\""
					i += 1
				else:
					in_quotes = false
			else:
				current += ch
		else:
			if ch == "\"":
				in_quotes = true
			elif ch == ",":
				cells.append(current)
				current = ""
			else:
				current += ch
		i += 1
	cells.append(current)
	return cells
