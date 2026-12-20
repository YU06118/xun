extends Node
## RuleManager：规则怪谈判定器、报应暗记倒计时、规则簿收录（设计书 3.5 / 附录 G）
## 所有规则数据来自 data/rules/rules.csv，本脚本不写死规则文本与延迟。

signal rule_collected(rule_id: String)
signal rule_violated(rule_id: String, penalty_id: String)
signal retribution_started(rule_id: String, penalty_id: String, duration: float)
signal retribution_tick(remaining: float)
signal retribution_triggered(penalty_id: String, text: String)
signal retribution_cleared(reason: String)
signal rule_annotation_changed(rule_id: String, mark: String)

const VALID_MARKS: Array = ["unverified", "doubt", "followed", "crossed"]

# R1-03「别喝别吃村里的东西」报应 P1_haunt「失魂」（计划书 R1-03 · 真）：
# 暗记到期爆发后一次性醉意 +15（上限 100，不经酒量折算），受到伤害 +20%（1.2 倍），
# 失魂持续到土地庙上香消账，不自动过期。
const HAUNT_PENALTY_ID := "P1_haunt"
const HAUNT_INTOXICATION_ADD := 15.0
const HAUNT_DAMAGE_MULTIPLIER := 1.2
const BASE_DAMAGE_MULTIPLIER := 1.0

var collected_rules: Dictionary = {}       # rule_id -> {mark, sources, clues, violations}
var active_rule_domain: String = ""        # 当前规则域 id（区域 id）
var domain_rules: Array = []               # 当前规则域内生效规则（按当前区域过滤）
var retribution: Dictionary = {}            # 未爆发暗记：{rule_id, penalty_id, remaining, total, level}
var active_retribution: Dictionary = {}    # 已爆发的失魂持续态：{rule_id, penalty_id, name, level}

var _tick_accumulator: float = 0.0


func _ready() -> void:
	reset()


func reset() -> void:
	collected_rules.clear()
	active_rule_domain = ""
	domain_rules.clear()
	retribution = {}
	active_retribution = {}
	_tick_accumulator = 0.0


func _process(delta: float) -> void:
	if retribution.is_empty():
		return
	retribution["remaining"] = float(retribution["remaining"]) - delta
	retribution_tick.emit(float(retribution["remaining"]))
	if float(retribution["remaining"]) <= 0.0:
		_trigger_retribution()


## 进入规则域：按 area_id 从 rules.csv 过滤规则（区域 id 形如 area_01）。
func enter_domain(domain_id: String) -> void:
	active_rule_domain = domain_id
	domain_rules = rules_for_domain(domain_id)


func leave_domain() -> void:
	active_rule_domain = ""
	domain_rules = []


func rules_for_domain(domain_id: String) -> Array:
	var rows: Array = _table("rules")
	var result: Array = []
	for row in rows:
		if _rule_domain_id(row) == domain_id:
			result.append(row)
	return result


## 规则所属区域：优先读 rule_domain 列；否则按 chapter 推出 area_01..08。
func _rule_domain_id(row: Dictionary) -> String:
	if row.has("rule_domain") and str(row["rule_domain"]).strip_edges() != "":
		return str(row["rule_domain"]).strip_edges()
	if row.has("area_id") and str(row["area_id"]).strip_edges() != "":
		return str(row["area_id"]).strip_edges()
	var chapter_value: int = DataTables.to_int(row.get("chapter", 1), 1)
	return "area_%02d" % chapter_value


## 收录规则进规则簿。首次收录发信号；重复收录只追加出处。
func collect_rule(rule_id: String, source: String = "") -> Dictionary:
	if not collected_rules.has(rule_id):
		collected_rules[rule_id] = {
			"mark": "unverified",
			"sources": [],
			"clues": [],
			"violations": 0,
			"first_location": "",
		}
		var row: Dictionary = _rule_by_id(rule_id)
		if not row.is_empty():
			var default_source: String = str(row.get("source", ""))
			if default_source != "":
				# 出处可能有多个（“；”分隔），拆开收录并去重
				for src_part in default_source.split("；", false):
					var src_text: String = str(src_part).strip_edges()
					if src_text != "" and not collected_rules[rule_id]["sources"].has(src_text):
						collected_rules[rule_id]["sources"].append(src_text)
		rule_collected.emit(rule_id)
	if source != "" and not collected_rules[rule_id]["sources"].has(source):
		collected_rules[rule_id]["sources"].append(source)
	return collected_rules[rule_id].duplicate(true)


func set_mark(rule_id: String, mark: String) -> void:
	if not VALID_MARKS.has(mark):
		return
	if not collected_rules.has(rule_id):
		collect_rule(rule_id)
	collected_rules[rule_id]["mark"] = mark
	rule_annotation_changed.emit(rule_id, mark)


func is_collected(rule_id: String) -> bool:
	return collected_rules.has(rule_id)


func get_rule_row(rule_id: String) -> Dictionary:
	return _rule_by_id(rule_id)


## 玩家触发某规则判定（由世界/战斗脚本调用，传事件名或规则 id）。
## 返回 true 表示成功叠上暗记。
func report_violation(rule_id: String, player_has_delayed_mark: bool = false) -> bool:
	var row: Dictionary = _rule_by_id(rule_id)
	if row.is_empty():
		push_warning("[RuleManager] 未知规则：" + rule_id)
		return false
	collect_rule(rule_id)
	collected_rules[rule_id]["violations"] = int(collected_rules[rule_id].get("violations", 0)) + 1
	GameState.stats["rules_broken"] = int(GameState.stats.get("rules_broken", 0)) + 1
	var delay: float = DataTables.to_number(row.get("delay_sec", 120), 120.0)
	var penalty_id: String = str(row.get("penalty_id", "P_unseen"))
	rule_violated.emit(rule_id, penalty_id)

	if not retribution.is_empty():
		# 已有暗记：不叠层，剩余时间压到 30 秒，报应升一档（设计书 3.5.5）
		retribution["remaining"] = min(float(retribution["remaining"]), 30.0)
		retribution["level"] = int(retribution.get("level", 1)) + 1
		return true

	retribution = {
		"rule_id": rule_id,
		"penalty_id": penalty_id,
		"remaining": delay,
		"total": delay,
		"level": 1,
	}
	retribution_started.emit(rule_id, penalty_id, delay)
	return true


## 暗记倒计时（供 UI 与测试读取）。
func get_retribution_remaining() -> float:
	if retribution.is_empty():
		return 0.0
	return float(retribution.get("remaining", 0.0))


func has_retribution() -> bool:
	return not retribution.is_empty()


## 是否已爆发失魂持续态。
func has_active_penalty() -> bool:
	return not active_retribution.is_empty()


func get_active_penalty_id() -> String:
	return str(active_retribution.get("penalty_id", ""))


func get_active_penalty_name() -> String:
	var name: String = str(active_retribution.get("name", ""))
	return name if name != "" else get_active_penalty_id()


## 受伤倍率：仅当已爆发报应为失魂（P1_haunt）时 1.2，否则 1.0；只在玩家受击结算处乘一次。
func get_damage_taken_multiplier() -> float:
	if get_active_penalty_id() == HAUNT_PENALTY_ID:
		return HAUNT_DAMAGE_MULTIPLIER
	return BASE_DAMAGE_MULTIPLIER


## 土地庙消账（设计书 3.5.5）：同时清掉未爆发暗记与已爆发的失魂态。
## 返回是否清掉了东西；有清除时发 retribution_cleared("shrine")。
func clear_retribution_at_shrine() -> bool:
	var cleared: bool = false
	if not retribution.is_empty():
		retribution = {}
		cleared = true
	if not active_retribution.is_empty():
		active_retribution = {}
		cleared = true
	if cleared:
		retribution_cleared.emit("shrine")
	return cleared


func _trigger_retribution() -> void:
	if retribution.is_empty():
		return
	var rule_id: String = str(retribution.get("rule_id", ""))
	var penalty_id: String = str(retribution.get("penalty_id", "P_unseen"))
	var level: int = int(retribution.get("level", 1))
	var penalty: Dictionary = _penalty_info(penalty_id)
	retribution = {}
	# 失魂（P1_haunt）：一次性醉意 +15，clamp 到 100，发 intoxication_changed；
	# 不走 add_intoxication 的酒量折算。其余报应效果留待 M2+ 实现。
	if penalty_id == HAUNT_PENALTY_ID:
		GameState.set_intoxication(GameState.intoxication + HAUNT_INTOXICATION_ADD)
	active_retribution = {
		"rule_id": rule_id,
		"penalty_id": penalty_id,
		"name": str(penalty.get("name", penalty_id)),
		"level": level,
	}
	retribution_triggered.emit(penalty_id, str(penalty.get("name", penalty_id)))


func _penalty_info(penalty_id: String) -> Dictionary:
	# 报应签名表（设计书 3.5.5）：先查 CSV，再退回代码内默认表
	var row: Dictionary = _rule_by_penalty(penalty_id)
	if not row.is_empty():
		return row
	var defaults: Dictionary = {
		"P1_haunt": {"name": "失魂", "area": "area_01"},
		"P2_mist": {"name": "迷向", "area": "area_02"},
		"P3_substitute": {"name": "替身", "area": "area_03"},
		"P4_sink": {"name": "沉河", "area": "area_04"},
		"P5_drunkkill": {"name": "醉杀", "area": "area_05"},
		"P6_siege": {"name": "围阵", "area": "area_06"},
		"P7_nightmarch": {"name": "山魈夜行", "area": "area_07"},
		"P8_collect_name": {"name": "收名", "area": "area_08"},
	}
	return defaults.get(penalty_id, {"name": penalty_id, "area": ""})


func _table(table_name: String) -> Array:
	if not has_node("/root/DataTables"):
		return []
	return DataTables.get_table(table_name)


func _rule_by_id(rule_id: String) -> Dictionary:
	for row in _table("rules"):
		if str(row.get("rule_id", "")) == rule_id:
			return row
	return {}


func _rule_by_penalty(penalty_id: String) -> Dictionary:
	for row in _table("penalties"):
		if str(row.get("penalty_id", "")) == penalty_id:
			return row
	return {}


## 规则簿条目（合并规则 CSV 与玩家标注）。
func get_journal_entries(domain_id: String = "") -> Array:
	var entries: Array = []
	for row in _table("rules"):
		if domain_id != "" and _rule_domain_id(row) != domain_id:
			continue
		var rule_id: String = str(row.get("rule_id", ""))
		if not collected_rules.has(rule_id):
			continue
		var entry: Dictionary = row.duplicate(true)
		var mark_info: Dictionary = collected_rules[rule_id]
		entry["mark"] = str(mark_info.get("mark", "unverified"))
		entry["sources"] = (mark_info.get("sources", []) as Array).duplicate(true)
		# 旁证线索：玩家记录 + CSV 中该规则的旁证列（“；”分隔），合并去重
		var clues: Array = (mark_info.get("clues", []) as Array).duplicate(true)
		var raw_clues: String = str(row.get("clues", "")).strip_edges()
		if raw_clues != "":
			for clue_part in raw_clues.split("；", false):
				var clue_text: String = str(clue_part).strip_edges()
				if clue_text != "" and not clues.has(clue_text):
					clues.append(clue_text)
		entry["clues"] = clues
		entry["violations"] = int(mark_info.get("violations", 0))
		entries.append(entry)
	return entries


func to_dict() -> Dictionary:
	return {
		"collected_rules": collected_rules.duplicate(true),
		"retribution": retribution.duplicate(true),
		"active_retribution": active_retribution.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	var rules_raw: Variant = data.get("collected_rules", {})
	collected_rules = (rules_raw as Dictionary).duplicate(true) if rules_raw is Dictionary else {}
	var pending: Variant = data.get("retribution", {})
	retribution = (pending as Dictionary).duplicate(true) if pending is Dictionary else {}
	var active: Variant = data.get("active_retribution", {})
	active_retribution = (active as Dictionary).duplicate(true) if active is Dictionary else {}
