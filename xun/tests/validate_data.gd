extends SceneTree
## 《醺》数据表 Godot headless 校验脚本。
## 不依赖 autoload，直接用 FileAccess 读 CSV；断言各表可解析、行数与关键字段非空。
## 用法：$G --headless --path <xun> --script res://tests/validate_data.gd

var _pass := 0
var _fail := 0

const DATA := "res://data/"

func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("PASS ", msg)
	else:
		_fail += 1
		print("FAIL ", msg)

## 解析一行 CSV（引号感知），返回字符串数组。
func _parse_line(line: String) -> Array:
	var cells: Array = []
	var cur := ""
	var in_quote := false
	var i := 0
	while i < line.length():
		var ch := line[i]
		if ch == "\"":
			if in_quote and i + 1 < line.length() and line[i + 1] == "\"":
				cur += "\""
				i += 2
				continue
			in_quote = not in_quote
		elif ch == "," and not in_quote:
			cells.append(cur)
			cur = ""
		else:
			cur += ch
		i += 1
	cells.append(cur)
	return cells

## 读取 CSV，返回去掉表头与空行后的行数组（每行是字符串数组）。
func _read_csv(path: String) -> Array:
	var out: Array = []
	if not FileAccess.file_exists(path):
		_check(false, "文件存在: " + path)
		return out
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		_check(false, "打开: " + path)
		return out
	var text := fa.get_as_text()
	fa.close()
	var raw_lines := text.split("\n")
	var first := true
	for line in raw_lines:
		if first:
			first = false
			continue
		var trimmed := line.strip_edges()
		if trimmed == "":
			continue
		var cells := _parse_line(trimmed)
		var has_cell := false
		for cell in cells:
			if String(cell).strip_edges() != "":
				has_cell = true
				break
		if has_cell:
			out.append(cells)
	return out

func _row_count(path: String, expect: int, label: String) -> Array:
	var rows := _read_csv(path)
	_check(rows.size() == expect, "%s 行数=%d（期望 %d）" % [label, rows.size(), expect])
	return rows

func _min_count(path: String, min: int, label: String) -> Array:
	var rows := _read_csv(path)
	_check(rows.size() >= min, "%s 行数=%d（期望 ≥%d）" % [label, rows.size(), min])
	return rows

func _init() -> void:
	# 契约行数
	_row_count(DATA + "numbers/realms.csv", 7, "realms")
	_row_count(DATA + "numbers/monsters.csv", 40, "monsters")
	_row_count(DATA + "numbers/bosses.csv", 10, "bosses")
	_row_count(DATA + "numbers/wines.csv", 10, "wines")
	_row_count(DATA + "numbers/classes.csv", 8, "classes")
	_row_count(DATA + "numbers/talents.csv", 10, "talents")
	_min_count(DATA + "numbers/skills.csv", 88, "skills")
	_min_count(DATA + "numbers/faces.csv", 9, "faces")
	_row_count(DATA + "numbers/fire_phases.csv", 4, "fire_phases")
	_row_count(DATA + "numbers/fire_strikes.csv", 4, "fire_strikes")
	_row_count(DATA + "rules/rules.csv", 41, "rules")
	_row_count(DATA + "rules/ghosts.csv", 8, "ghosts")
	_row_count(DATA + "story/quests.csv", 3, "quests")
	_row_count(DATA + "localization/zh_CN.csv", 126, "zh_CN")
	_row_count(DATA + "numbers/brewing_recipes.csv", 3, "brewing_recipes")
	_row_count(DATA + "numbers/brewing_config.csv", 11, "brewing_config")
	_row_count(DATA + "numbers/starting_inventory.csv", 11, "starting_inventory")
	_row_count(DATA + "numbers/breakthrough_mats.csv", 20, "breakthrough_mats")
	_row_count(DATA + "numbers/attrs.csv", 15, "attrs")
	_row_count(DATA + "numbers/stats_rules.csv", 12, "stats_rules")

	# 关键字段非空抽查
	var monsters := _read_csv(DATA + "numbers/monsters.csv")
	var monster_ok := true
	for r in monsters:
		if r.size() < 13 or String(r[1]).strip_edges() == "" or String(r[2]).strip_edges() == "":
			monster_ok = false
			break
	_check(monster_ok, "monsters 名称/区域非空")

	var rules := _read_csv(DATA + "rules/rules.csv")
	var rule_ok := true
	for r in rules:
		if r.size() < 15 or String(r[2]).strip_edges() == "":
			rule_ok = false
			break
	_check(rule_ok, "rules 规则原文非空")

	var ghosts := _read_csv(DATA + "rules/ghosts.csv")
	var ghost_ok := true
	for r in ghosts:
		# taboo(5) / action_1(8) / action_2(9) / action_3(10) / press_line(11)
		if r.size() < 19 or String(r[5]).strip_edges() == "" or String(r[11]).strip_edges() == "":
			ghost_ok = false
			break
	_check(ghost_ok, "ghosts 忌讳/压祟句非空")

	var wines := _read_csv(DATA + "numbers/wines.csv")
	var wine_ok := true
	for r in wines:
		if r.size() < 9 or String(r[1]).strip_edges() == "" or String(r[3]).strip_edges() == "":
			wine_ok = false
			break
	_check(wine_ok, "wines 名称/效果类型非空")

	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
