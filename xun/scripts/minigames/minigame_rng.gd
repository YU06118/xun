extends RefCounted

static func make_rng(seed_value: int = 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

static func load_csv(path: String) -> Array:
	var rows: Array = []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return rows
	var header: PackedStringArray = PackedStringArray()
	var first := true
	while not f.eof_reached():
		var line := f.get_line()
		if line.strip_edges() == "":
			continue
		var cells := _parse_csv_line(line)
		if first:
			header = cells
			first = false
			continue
		if cells.size() != header.size():
			continue
		var row: Dictionary = {}
		for i in range(header.size()):
			row[header[i]] = cells[i]
		rows.append(row)
	f.close()
	return rows

static func _parse_csv_line(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	var in_quote := false
	var i := 0
	while i < line.length():
		var ch := line.substr(i, 1)
		if ch == "\"":
			if in_quote and i + 1 < line.length() and line.substr(i + 1, 1) == "\"":
				cur += "\""
				i += 2
				continue
			in_quote = not in_quote
		elif ch == "," and not in_quote:
			out.append(cur)
			cur = ""
		else:
			cur += ch
		i += 1
	out.append(cur)
	return out

static func to_int(v: Variant, fallback: int = 0) -> int:
	if v is int:
		return int(v)
	if v is float:
		return int(v)
	if v is String:
		var s := v as String
		if s.is_valid_int():
			return s.to_int()
		if s.is_valid_float():
			return int(s.to_float())
	return fallback

static func to_float(v: Variant, fallback: float = 0.0) -> float:
	if v is int or v is float:
		return float(v)
	if v is String:
		var s := v as String
		if s.is_valid_float():
			return s.to_float()
	return fallback

static func to_str(v: Variant) -> String:
	return str(v)
