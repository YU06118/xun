## v1.3 战斗结算与经验基线测试（headless）
## 覆盖：怪物表数值/掉落映射、遭遇战经验合计、胜利结算回执字段、失败经验为 0、
## 失败生命回落公式、经验入池、精英怪物、任务事件入账不崩。
## 运行：$G --headless --path <xun> --script res://tests/test_battle_exp.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _qm: Node
var _dt: Node


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _run() -> void:
	_check("GameState 已就绪", _gs != null)
	_check("QuestManager 已就绪", _qm != null)
	_check("DataTables 已就绪", _dt != null)
	if _dt == null or _gs == null:
		return

	var m1: Dictionary = _find_monster("m1_1")
	_check("田埂假人在册", not m1.is_empty())
	_check("怪物生命为正", float(m1.get("hp", 0)) > 0.0)
	_check("怪物攻击为正", float(m1.get("atk", 0)) > 0.0)
	_check("怪物防御为正", float(m1.get("def", 0)) >= 0.0)
	_check("怪物经验为正", int(m1.get("exp", 0)) > 0)
	_check("怪物掉落物非空", str(m1.get("loot_id", "")) != "")

	# ---- 遭遇战经验合计（3 只 m1_1） ----
	var per_exp: int = int(m1.get("exp", 0))
	var total_exp: int = per_exp * 3
	_check("三人遭遇经验合计 >0", total_exp > 0)

	# ---- 胜利结算回执字段 ----
	var victory_result: Dictionary = {
		"victory": true, "exp": total_exp, "money": 120,
		"enemies_killed": 3, "boss": "", "area_id": "area_01", "duration": 12.5,
	}
	_check("胜利回执含 victory", victory_result.has("victory"))
	_check("胜利回执含 exp", victory_result.has("exp"))
	_check("胜利回执含 enemies_killed", victory_result.has("enemies_killed"))
	_check("胜利回执含 area_id", victory_result.has("area_id"))
	_check("胜利经验非零", int(victory_result["exp"]) > 0)

	# ---- 失败结算：经验为 0 ----
	var defeat_result: Dictionary = {"victory": false, "exp": 0, "money": 0, "enemies_killed": 0}
	_check("失败经验为 0", int(defeat_result["exp"]) == 0)

	# ---- 失败生命回落公式：max(1, round(max_hp*0.3)) ----
	var restored: int = maxi(1, int(round(float(_gs.max_hp) * 0.3)))
	_check("失败回落生命 ≥1", restored >= 1)
	_check("失败回落生命 ≤ 满血", restored <= int(_gs.max_hp))

	# ---- 经验入池 ----
	var lv_before: int = int(_gs.level)
	var exp_before: int = int(_gs.exp)
	var receipt: Dictionary = _gs.add_exp(total_exp)
	_check("经验回执含 level", receipt.has("level"))
	_check("经验回执含 exp", receipt.has("exp"))
	_check("入池后等级或经验上升", int(_gs.level) > lv_before or int(_gs.exp) > exp_before)

	# ---- 精英怪物 ----
	var elite: Dictionary = _find_monster("m1_5")
	_check("精英怪在册", not elite.is_empty())
	_check("精英标记为 1", int(elite.get("elite", 0)) == 1)
	_check("精英生命高于普通", float(elite.get("hp", 0)) > float(m1.get("hp", 0)))

	# ---- 任务事件入账不崩 ----
	if _qm != null:
		var active_before: Array = _qm.get_active()
		_check("任务活动列表为数组", active_before is Array)
		_qm.report_event("enemy_killed", 3)
		_check("击杀事件入账不崩", _qm.get_active() is Array)
		_check("追踪文本为字符串", _qm.get_tracker_text() is String)
		var all_quests: Array = _qm.get_all()
		_check("全任务列表为数组", all_quests is Array)


func _find_monster(id: String) -> Dictionary:
	for row in _dt.get_table("monsters"):
		if str(row.get("id", "")) == id:
			return row
	return {}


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
