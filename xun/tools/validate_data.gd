extends SceneTree
## 《醺》M1 数据表 Godot 侧校验（data 代理）
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <工程根> --script res://tools/validate_data.gd
## 校验内容：
##   1) data/index.json 可解析、14 张表全部登记；
##   2) 通过 DataTables autoload（若可用）读表，行数与必填列正确；不可用时用内置解析器兜底并给出警告；
##   3) rules 关键枚举、q1_01/q1_02 目标事件、area_01 尺寸与出生点、第一区 NPC/纸条。
## 退出码：0 通过，1 失败（调用 quit(1)）。

const TABLE_SPEC := [
	# [表名, 期望行数(-1=不限), 必填列...]
	["monsters", 40, "monster_id", "name", "area_id", "kind", "level", "hp", "attack", "defense", "speed", "attack_range", "attack_cooldown", "exp", "drop_money"],
	["bosses", 8, "boss_id", "name", "area_id", "level", "max_hp", "attack", "defense", "speed", "phase2_pct", "phase3_pct", "exp", "drop_money", "rule_lock"],
	["wines", 10, "wine_id", "name", "category", "price", "heal_pct", "mp_pct", "intox_add", "effect_type", "effect_value", "duration"],
	["skills", 56, "skill_id", "name", "sect", "type", "multiplier", "mp_cost", "cooldown", "level_req", "ultimate_slot"],
	["realms", 7, "realm_id", "name", "level_min", "level_max", "base_hp_min", "base_hp_max", "base_attack_min", "base_attack_max", "base_defense_min", "base_defense_max", "exp_to_clear"],
	["areas", 8, "area_id", "chapter", "name", "recommended_level_min", "recommended_level_max", "boss_id", "residue_name", "residue_effect", "signature_wine", "bgm_name", "color_bg", "color_ground", "color_accent", "spawn_x", "spawn_y", "map_width", "map_height", "description"],
	["talents", 10, "talent_id", "name", "effect", "value", "description"],
	["achievements", 42, "achievement_id", "name", "category", "condition", "description"],
	["rules", 41, "rule_id", "chapter", "rule_domain", "text", "truth_type", "source", "trigger_event", "trigger_cond", "delay_sec", "penalty_id", "break_hint", "clues", "hidden_clause", "is_boss_lock"],
	["penalties", 8, "penalty_id", "area_id", "name", "effect_text", "duration_sec"],
	["quests", 9, "quest_id", "chapter", "type", "title", "description", "objective_1_text", "objective_1_event", "objective_1_target", "reward_exp", "reward_money", "reward_text"],
	["dialogues", -1, "dialogue_id", "speaker", "lines"],
	["npcs", 5, "npc_id", "name", "role", "x", "y", "area_id", "dialogue_id", "description"],
	["notes", 4, "note_id", "area_id", "x", "y", "rule_id", "title", "text", "description"],
]

var _errors: Array = []
var _using_autoload: bool = false


func _initialize() -> void:
	var tables := _load_tables()
	print("== Godot 数据校验（%s）==" % ("DataTables autoload" if _using_autoload else "内置 CSV 兜底解析"))
	var total: int = 0
	for spec in TABLE_SPEC:
		var name: String = spec[0]
		var expected: int = spec[1]
		var rows: Array = tables.get(name, [])
		total += rows.size()
		var ok: bool = true
		if expected >= 0 and rows.size() != expected:
			_error("%s 行数 %d != 期望 %d" % [name, rows.size(), expected])
			ok = false
		# 必填列：逐行检查存在且非空
		for i in range(2, spec.size()):
			var col: String = spec[i]
			for row in rows:
				if not row.has(col) or str(row[col]).strip_edges() == "":
					_error("%s 第 %d 行必填列 %s 为空" % [name, rows.find(row) + 2, col])
					ok = false
					break
		print("  %-13s %3d 行  %s" % [name, rows.size(), "OK" if ok else "!!"])
	print("  合计 %d 行，%d 张表" % [total, TABLE_SPEC.size()])

	# 规则专项
	var rules: Array = tables.get("rules", [])
	var base_n := 0
	var hidden_n := 0
	var fake_n := 0
	for r in rules:
		if str(r.get("hidden_clause", "")).to_lower() == "true":
			hidden_n += 1
			if _to_int(r.get("delay_sec", 0)) != 0:
				_error("隐藏条文 %s delay_sec 应为 0" % r.get("rule_id", "?"))
		elif str(r.get("rule_id", "")) == "R5-F":
			if str(r.get("truth_type", "")) != "fake":
				_error("R5-F truth_type 应为 fake")
		else:
			base_n += 1
			if str(r.get("truth_type", "")) == "fake":
				fake_n += 1
		if not str(r.get("rule_domain", "")).begins_with("area_"):
			_error("规则 %s rule_domain 非法：%s" % [r.get("rule_id", "?"), r.get("rule_domain", "")])
		if str(r.get("text", "")).length() > 22:
			_error("规则 %s 原文超过 22 字" % r.get("rule_id", "?"))
	print("  规则：基础 %d + 隐藏 %d + 伪造 1 = %d" % [base_n, hidden_n, rules.size()])
	if base_n != 32 or hidden_n != 8 or rules.size() != 41:
		_error("规则构成不符：期望 32 基础 + 8 隐藏 + 1 伪造")
	if fake_n != 1:
		_error("truth_type=fake 的基础规则数 %d != 1（R7-04）" % fake_n)

	# 第一区与任务专项
	var area1: Dictionary = {}
	for a in tables.get("areas", []):
		if str(a.get("area_id", "")) == "area_01":
			area1 = a
	if area1.is_empty():
		_error("缺少 area_01")
	else:
		if _to_int(area1.get("map_width", 0)) != 2600 or _to_int(area1.get("map_height", 0)) != 1800:
			_error("area_01 应为 2600x1800")
		if _to_int(area1.get("spawn_x", 0)) != 700 or _to_int(area1.get("spawn_y", 0)) != 1100:
			_error("area_01 spawn 应为 (700,1100)")
		if str(area1.get("name", "")) != "荒废古村":
			_error("area_01 名称应为 荒废古村")
		if str(area1.get("signature_wine", "")) != "浊酒" or str(area1.get("residue_name", "")) != "糟魂酿":
			_error("area_01 特攻酒/残酿不符")
	var quests := {}
	for q in tables.get("quests", []):
		quests[str(q.get("quest_id", ""))] = q
	if quests.has("q1_01"):
		var q: Dictionary = quests["q1_01"]
		if str(q.get("objective_1_event", "")) != "talk_npc" or _to_int(q.get("objective_1_target", 0)) != 1 \
				or str(q.get("objective_2_event", "")) != "read_note" or _to_int(q.get("objective_2_target", 0)) != 1 \
				or str(q.get("objective_3_event", "")) != "enemy_killed" or _to_int(q.get("objective_3_target", 0)) != 3 \
				or _to_int(q.get("reward_exp", 0)) != 200 or _to_int(q.get("reward_money", 0)) != 100:
			_error("q1_01 目标/奖励不符")
	else:
		_error("缺少 q1_01")
	if quests.has("q1_02"):
		var q2: Dictionary = quests["q1_02"]
		if str(q2.get("objective_1_event", "")) != "wine_drunk" or _to_int(q2.get("objective_1_target", 0)) != 1 \
				or str(q2.get("objective_2_event", "")) != "battle_won" or _to_int(q2.get("objective_2_target", 0)) != 1 \
				or _to_int(q2.get("reward_exp", 0)) != 500 or _to_int(q2.get("reward_money", 0)) != 200:
			_error("q1_02 目标/奖励不符")
	else:
		_error("缺少 q1_02")
	for i in range(2, 9):
		if not quests.has("q%d_01" % i):
			_error("缺少区域占位主线 q%d_01" % i)
	# 第一区 NPC 坐标在 2600×1800 内且对话存在
	var dialogue_ids := {}
	for d in tables.get("dialogues", []):
		dialogue_ids[str(d.get("dialogue_id", ""))] = true
	for n in tables.get("npcs", []):
		var nx: float = _to_num(n.get("x", 0))
		var ny: float = _to_num(n.get("y", 0))
		if nx < 0 or nx > 2600 or ny < 0 or ny > 1800:
			_error("NPC %s 坐标越界" % n.get("npc_id", "?"))
		if not dialogue_ids.has(str(n.get("dialogue_id", ""))):
			_error("NPC %s dialogue_id 不存在" % n.get("npc_id", "?"))
	# 第一区纸条 rule_id 对应 R1-01..R1-04
	var note_rules := []
	for note in tables.get("notes", []):
		note_rules.append(str(note.get("rule_id", "")))
	note_rules.sort()
	if note_rules != ["R1-01", "R1-02", "R1-03", "R1-04"]:
		_error("第一区纸条 rule_id 应为 R1-01..R1-04，实际 %s" % str(note_rules))

	# 找到关键行（player/battle/world 会用 get_row 取）
	for s in tables.get("skills", []):
		if str(s.get("type", "")) == "ultimate" and str(s.get("required_wine", "")).strip_edges() == "":
			_error("大招 %s 缺少 required_wine" % s.get("skill_id", "?"))
	if _to_int(_row(tables, "wines", "wine_id", "wine_crude").get("intox_add", ""), -1) != 12:
		_error("wine_crude 行缺失或 intox_add 不为 12")
	if _row(tables, "monsters", "monster_id", "m1_scarecrow").is_empty():
		_error("缺少 m1_scarecrow")
	if _row(tables, "monsters", "monster_id", "m1_straw_king").get("kind", "") != "elite":
		_error("m1_straw_king 应为 elite")
	if _row(tables, "bosses", "boss_id", "boss_01_qianmian").is_empty():
		_error("缺少 boss_01_qianmian")

	if _errors.is_empty():
		print("== Godot 校验通过（0 错误）==")
		quit(0)
	else:
		print("== Godot 校验失败：%d 项错误 ==" % _errors.size())
		for e in _errors:
			print("  ERR  " + e)
		quit(1)


func _row(tables: Dictionary, table: String, id_col: String, id_value: String) -> Dictionary:
	for row in tables.get(table, []):
		if str(row.get(id_col, "")) == id_value:
			return row
	return {}


func _error(msg: String) -> void:
	_errors.append(msg)


func _load_tables() -> Dictionary:
	var result := {}
	# 优先走 DataTables autoload（验证 index.json → get_table 的真实链路）
	var dt: Node = root.get_node_or_null("DataTables")
	if dt != null and dt.has_method("get_table"):
		_using_autoload = true
		for spec in TABLE_SPEC:
			result[spec[0]] = dt.call("get_table", spec[0])
		# 若 autoload 没读到任何表，则退回内置解析
		var any := false
		for spec in TABLE_SPEC:
			if not (result[spec[0]] as Array).is_empty():
				any = true
				break
		if any:
			return result
		_using_autoload = false
		result.clear()
	# 兜底：直接解析 data/index.json 指向的 CSV
	var parsed: Variant = _read_json("res://data/index.json")
	if parsed is Dictionary and (parsed as Dictionary).has("tables"):
		var map: Dictionary = parsed["tables"]
		print("  [提示] DataTables autoload 不可用或为空，改用内置解析 index.json")
		for key in map.keys():
			result[str(key)] = _parse_csv(str(map[key]))
	else:
		_error("data/index.json 缺失或格式错误")
	return result


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text: String = f.get_as_text()
	if text.length() > 0 and text.unicode_at(0) == 0xFEFF:
		text = text.substr(1)
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data


func _parse_csv(path: String) -> Array:
	var rows: Array = []
	if not FileAccess.file_exists(path):
		_error("CSV 不存在：%s" % path)
		return rows
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_error("CSV 无法读取：%s" % path)
		return rows
	var headers: Array = _split_line(f.get_line())
	while not f.eof_reached():
		var line: String = f.get_line()
		if line.strip_edges() == "" or line.begins_with("#"):
			continue
		var cells: Array = _split_line(line)
		var row := {}
		for i in range(headers.size()):
			row[str(headers[i]).strip_edges()] = cells[i].strip_edges() if i < cells.size() else ""
		rows.append(row)
	f.close()
	if rows.is_empty():
		_error("CSV 为空：%s" % path)
	return rows


func _split_line(line: String) -> Array:
	var cells: Array = []
	var cur := ""
	var in_quotes := false
	var i := 0
	while i < line.length():
		var ch: String = line[i]
		if in_quotes:
			if ch == "\"":
				if i + 1 < line.length() and line[i + 1] == "\"":
					cur += "\""
					i += 1
				else:
					in_quotes = false
			else:
				cur += ch
		else:
			if ch == "\"":
				in_quotes = true
			elif ch == ",":
				cells.append(cur)
				cur = ""
			else:
				cur += ch
		i += 1
	cells.append(cur)
	return cells

func _to_num(value: Variant, default_value: float = 0.0) -> float:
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


func _to_int(value: Variant, default_value: int = 0) -> int:
	return int(round(_to_num(value, float(default_value))))
