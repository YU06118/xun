## b8 问天·天门一目 专属机制测试（v1.13 口径，headless）
## 覆盖：三阶段阈值；一阶段三枚答案球辨真/假球收名召傀儡、凝视定身与背击失效；
## 二阶段四根问柱辨原句/改写层、打错收名缩圈、规则簿涂掉、压祟句禁涂改；
## 三阶段四层眼睑仅本派大招四/客座第二大招可破、「醒了吗」不答判定、眼核显形封坛与掉落回执；
## 压祟句锁；area_08 封印入口链路；存档往返与坏档容错；机制 CSV 与四语本地化齐全。
## 运行：$G --headless --path . --script res://tests/test_b8_boss_mechanics.gd

extends SceneTree

var _pass := 0
var _fail := 0
var _dt: Node = null
var _main: Node = null
var _world: Node = null
var _player: Node = null
var _battle_configs: Array = []

const NEW_KEYS: Array[String] = [
	"boss.special.b8.name", "boss.special.b8.ball", "boss.special.b8.pillar",
	"boss.special.b8.eyelayer", "boss.special.b8.eye_core", "boss.special.b8.gate_question",
	"world.boss_seal.hint", "world.boss_seal.sealed",
]


func _initialize() -> void:
	_dt = root.get_node_or_null("DataTables")
	if _dt == null:
		_dt = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(_dt)
	_run.call_deferred()


func _run() -> void:
	_test_phases()
	_test_phase1_balls_gaze()
	_test_phase2_pillars_erase()
	_test_phase3_eyelayers_core()
	_test_press_lock()
	_test_data_mapping()
	_test_roundtrip_bad_save()
	_test_localization()
	await _world_link_test()
	_finish()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _ctl() -> RefCounted:
	var c: RefCounted = load("res://scripts/systems/boss_b8_mechanics.gd").new()
	c.configure("b8", _dt)
	return c


# ————————————————————————————— 阶段阈值 —————————————————————————————

func _test_phases() -> void:
	var t := _ctl()
	_check("b8 开场一阶段", int(t.phase) == 1)
	_check("阶段二阈值读 CSV 66", absf(float(t.phase2_pct) - 66.0) < 0.01)
	_check("阶段三阈值读 CSV 33", absf(float(t.phase3_pct) - 33.0) < 0.01)
	t.call("tick", 0.1, 60.0)
	_check("60% 以下进二阶段", int(t.phase) == 2)
	t.call("tick", 0.1, 30.0)
	_check("30% 以下进三阶段", int(t.phase) == 3)


# ————————————————————————————— 阶段一「问名」 —————————————————————————————

func _test_phase1_balls_gaze() -> void:
	var t := _ctl()
	_check("三枚答案球", (t.answer_balls as Array).size() == 3)
	var true_count := (t.answer_balls as Array).filter(func(b): return bool(b.get("is_true", false))).size()
	_check("真球 1 枚", true_count == 1)
	var true_idx := -1
	for i in range((t.answer_balls as Array).size()):
		if bool(t.answer_balls[i].get("is_true", false)):
			true_idx = i
	var false_idx := 1 if true_idx == 0 else 0
	# 打中真球
	var r_true: Dictionary = t.call("hit_ball", true_idx)
	_check("真球结果 true", str(r_true.get("result", "")) == "true")
	_check("真球剥落一层眼睑", int(t.peeled_layers) == 1)
	_check("真球不召傀儡", (r_true.get("summons", []) as Array).is_empty())
	# 打中假球
	var r_false: Dictionary = t.call("hit_ball", false_idx)
	_check("假球结果 false", str(r_false.get("result", "")) == "false")
	_check("假球叠收名 1 层", int(t.name_stolen) == 1)
	_check("假球召 2 只问心傀儡", (r_false.get("summons", []) as Array).size() == 2)
	# 重复命中
	var r_used: Dictionary = t.call("hit_ball", true_idx)
	_check("已命中球不重复结算", str(r_used.get("result", "")) == "used")
	# 无效下标
	var r_bad: Dictionary = t.call("hit_ball", 99)
	_check("无效下标返回 invalid", str(r_bad.get("result", "")) == "invalid")
	# 凝视周期
	t.call("tick", 20.1, 90.0)
	_check("20 秒后进入凝视", bool(t.gaze_active))
	_check("凝视期间背击失效", not bool(t.back_attack_valid()))
	t.call("tick", 1.6, 90.0)
	_check("凝视结束后背击恢复", bool(t.back_attack_valid()))


# ————————————————————————————— 阶段二「涂字」 —————————————————————————————

func _test_phase2_pillars_erase() -> void:
	var t := _ctl()
	t.call("tick", 0.1, 50.0)  # 进二阶段
	_check("四根问柱", (t.pillars as Array).size() == 4)
	# 0/2 原句，1/3 改写层
	_check("0 号为未改写原句", not bool(t.pillars[0].get("rewritten", false)))
	_check("1 号为改写层", bool(t.pillars[1].get("rewritten", false)))
	# 进入二阶段召唤旧梦残影 + 无脸登者
	var summons: Array = t.drain_summons()
	_check("二阶段召旧梦残影与无脸登者", summons.has("jiumeng_canying") and summons.has("wulian_dengzhe"))
	# 打对原句
	var r_ok: Dictionary = t.call("hit_pillar", 0)
	_check("原句打对", str(r_ok.get("result", "")) == "correct")
	_check("打对不缩圈", not bool(r_ok.get("shrink", false)))
	# 打错改写层
	var r_wrong: Dictionary = t.call("hit_pillar", 1)
	_check("改写层打错", str(r_wrong.get("result", "")) == "wrong")
	_check("打错缩圈一档", int(t.shrink_stage) == 1)
	_check("打错叠收名", int(t.name_stolen) == 1)
	# 重复命中
	var r_used: Dictionary = t.call("hit_pillar", 0)
	_check("已破问柱不重复结算", str(r_used.get("result", "")) == "used")
	# 规则簿涂掉周期
	t.call("tick", 60.1, 50.0)
	_check("周期后规则被涂掉一条", (t.erased_rules as Array).size() == 1)
	_check("无感知能力时改写层不可照出", not bool(t.can_perceive()))


# ————————————————————————————— 阶段三「开眼」 —————————————————————————————

func _test_phase3_eyelayers_core() -> void:
	var t := _ctl()
	t.call("tick", 0.1, 20.0)  # 进三阶段
	_check("四层眼睑", int(t.eyelayers_left) == 4)
	_check("开局被问「醒了吗」", bool(t.wake_question_active))
	# 未了结问话前不可破眼睑
	_check("问话未了结不可破眼睑", not bool(t.call("break_eyelayer", "sect_ult_4")))
	# R8-03 不答 → 合规
	var r_silent: Dictionary = t.call("answer_wake", false)
	_check("不答判定合规", bool(r_silent.get("valid", false)) and not bool(r_silent.get("penalty", false)))
	# 普通攻击无效
	_check("普通攻击破眼睑无效", not bool(t.call("break_eyelayer", "normal_slash")))
	_check("无效方式不掉层", int(t.eyelayers_left) == 4)
	# 本派大招四 / 客座第二大招可破
	_check("本派大招四破一层", bool(t.call("break_eyelayer", "sect_ult_4")))
	_check("客座第二大招破一层", bool(t.call("break_eyelayer", "guest_ult_2")))
	_check("剩余两层", int(t.eyelayers_left) == 2)
	t.call("break_eyelayer", "sect_ult_4")
	t.call("break_eyelayer", "sect_ult_4")
	_check("四层破完眼核显形", bool(t.core_exposed))
	# 回答「醒了吗」→ 假醒收名
	var t2 := _ctl()
	t2.call("tick", 0.1, 20.0)
	var r_answer: Dictionary = t2.call("answer_wake", true)
	_check("作答判假醒", not bool(r_answer.get("valid", false)) and bool(r_answer.get("penalty", false)))
	_check("假醒叠收名", int(t2.name_stolen) == 1)
	# 封坛一击收束
	var t3 := _ctl()
	t3.call("tick", 0.1, 20.0)
	_check("眼核未显形不可封坛", not bool(t3.call("strike_core")))
	_check("封坛一击收束成功", bool(t.call("strike_core")))
	_check("眼核已破碎", bool(t.eye_core_broken))
	_check("封坛标记置位", bool(t.sealed))
	_check("封坛后挂天门问答钩子", bool(t.gate_question_pending))
	_check("掉落含问天眼核", (t.pending_drops as Array).has("tianyan_core"))
	_check("掉落含浮生钱", (t.pending_drops as Array).has("fusheng_qian"))


# ————————————————————————————— 压祟句 —————————————————————————————

func _test_press_lock() -> void:
	var t := _ctl()
	t.call("apply_press_lock")
	_check("压祟句期间禁涂改", not bool(t.can_rewrite()))
	_check("锁定时长读 CSV 5 秒", absf(float(t.press_lock) - 5.0) < 0.01)
	t.call("tick", 5.1, 50.0)
	_check("5 秒后恢复涂改", bool(t.can_rewrite()))
	# 锁定期二阶段不涂规则簿（在 5 秒锁定时内观察）
	var t2 := _ctl()
	t2.call("apply_press_lock")
	t2.call("tick", 0.1, 50.0)
	t2.call("tick", 3.0, 50.0)
	_check("锁定期规则簿不被涂掉", (t2.erased_rules as Array).is_empty())


# ————————————————————————————— 数据映射 —————————————————————————————

func _test_data_mapping() -> void:
	var a8: Dictionary = _dt.get_row("areas", "area_08", "area_id")
	_check("area_08 映射 b8", str(a8.get("boss_id", "")) == "b8")
	_check("area_08 主祟 G8", str(a8.get("ghost_id", "")) == "G8")
	var b8: Dictionary = _dt.get_row("bosses", "b8", "id")
	_check("b8 属第 8 章", int(b8.get("chapter", 0)) == 8)
	var g8: Dictionary = _dt.find_row("ghosts", "chapter", "8")
	_check("G8 关联 b8", str(g8.get("boss_id", "")) == "b8")
	var rows: Array = _dt.get_table("boss_special_mech")
	var b8_rows := rows.filter(func(r): return str(r.get("boss_id", "")) == "b8")
	_check("机制表 b8 参数齐全（16 行）", b8_rows.size() == 16)
	_check("机制表不含 b7 行", rows.filter(func(r): return str(r.get("boss_id", "")) == "b7").is_empty())
	_check("眼睑层数读 CSV 4", int(_mech_value(b8_rows, "eyelayer_count")) == 4)
	_check("答案球读 CSV 3", int(_mech_value(b8_rows, "ball_count")) == 3)


func _mech_value(rows: Array, mechanic: String) -> float:
	for r in rows:
		if str(r.get("mechanic", "")) == mechanic:
			return _dt.to_number(r.get("value", 0.0), 0.0)
	return 0.0


# ————————————————————————————— 存档往返 / 坏档容错 —————————————————————————————

func _test_roundtrip_bad_save() -> void:
	var t := _ctl()
	t.call("tick", 0.1, 20.0)
	t.call("answer_wake", false)
	t.call("break_eyelayer", "sect_ult_4")
	var snap: Dictionary = t.to_dict()
	var fresh := _ctl()
	fresh.from_dict(snap)
	_check("往返眼睑层数保留", int(fresh.eyelayers_left) == 3)
	_check("往返阶段保留", int(fresh.phase) == 3)
	_check("往返问答标记保留", bool(fresh.gate_question_pending) == bool(t.gate_question_pending))
	var bad := _ctl()
	bad.from_dict({"eyelayers_left": "bad", "phase": 99, "press_lock": "x"})
	_check("坏档眼睑回落默认", int(bad.eyelayers_left) == 4)
	_check("坏档阶段钳制到 3", int(bad.phase) == 3)
	var empty := _ctl()
	empty.from_dict({})
	_check("空字典往返不崩", int(empty.eyelayers_left) == 4)


# ————————————————————————————— 本地化齐全 —————————————————————————————

func _read_locale(fname: String) -> Dictionary:
	var map := {}
	var path := "res://data/localization/" + fname
	if not FileAccess.file_exists(path):
		return map
	var fa := FileAccess.open(path, FileAccess.READ)
	var text := fa.get_as_text()
	fa.close()
	var first := true
	for line in text.split("\n"):
		if first:
			first = false
			continue
		var trimmed := line.strip_edges()
		if trimmed == "":
			continue
		var cells := trimmed.split(",", true, 2)
		if cells.size() >= 2:
			map[cells[0].strip_edges()] = cells[1].strip_edges()
	return map


func _test_localization() -> void:
	for lang in ["zh_CN.csv", "en_US.csv", "ja_JP.csv", "zh_TW.csv"]:
		var m := _read_locale(lang)
		for k in NEW_KEYS:
			_check("%s 含键 %s" % [lang, k], m.has(k) and str(m.get(k, "")) != "")


# ————————————————————————————— 世界入口链路 —————————————————————————————

func _find_seal() -> Dictionary:
	for item in _world.get_interactables():
		if str(item.get("kind", "")) in ["boss_seal", "boss_seal_sealed"]:
			return item
	return {}


func _world_link_test() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_check("main.tscn 可加载", false)
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(0.6).timeout
	if _main.has_method("_on_start_requested"):
		_main.call("_on_start_requested")
	await create_timer(0.6).timeout
	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		return
	if not _world.is_connected("battle_requested", Callable(self, "_on_battle_requested")):
		_world.connect("battle_requested", Callable(self, "_on_battle_requested"))
	_player = _world.call("get_player")
	# 测试直达第八章：压上前七章主祟封坛位，绕过区域开放闸门
	var gs := root.get_node_or_null("GameState")
	if gs != null:
		for g in ["G1", "G2", "G3", "G4", "G5", "G6", "G7"]:
			gs.call("set_sealed", g)
	_world.call("switch_area", "area_08")
	await create_timer(0.2).timeout
	var seal := _find_seal()
	_check("area_08 存在主祟封印入口", not seal.is_empty())
	_check("封印指向 b8", str(seal.get("boss_id", "")) == "b8")
	if seal.is_empty():
		return
	if _player != null:
		_player.global_position = seal["pos"] + Vector2(12.0, 12.0)
	# FB-019：封印开放门槛——主线已接取 / 规则收录 ≥2 / 探索点 ≥3；未达标前 interact 只给锁定提示
	var qm := root.get_node_or_null("QuestManager")
	if qm != null:
		qm.accept("q1_main")
	var rm := root.get_node_or_null("RuleManager")
	if rm != null:
		rm.collect_rule("R1-01")
		rm.collect_rule("R1-02")
	if gs != null:
		gs.mark_explore("area_08", "fb19_n1")
		gs.mark_explore("area_08", "fb19_n2")
		gs.mark_explore("area_08", "fb19_n3")
	_world.call("interact")
	await create_timer(0.2).timeout
	var last: Dictionary = _battle_configs[-1] if not _battle_configs.is_empty() else {}
	_check("战斗回执带 boss=b8", str(last.get("boss", "")) == "b8")
	_check("回执 area_id 为 area_08", str(last.get("area_id", "")) == "area_08")


func _on_battle_requested(config: Dictionary) -> void:
	_battle_configs.append(config.duplicate(true))


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
