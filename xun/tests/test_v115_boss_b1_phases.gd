## FB-028 b1 千面假人三阶段招式递进测试（headless）。
## 覆盖：三阶段招式池确有递进（一阶段 swipe；二阶段 +spin_swipe；三阶段 +slam）；
## 阶段切换与阈值 66/33 不变；二阶段献脸假人召唤与击破回血；三阶段砸地 AoE 与狂暴倍率；
## 存档往返；b1 机制表行齐全、召唤假人在怪物表；战斗层控制器挂载与阶段推进。
## 运行：$G --headless --path . --script res://tests/test_v115_boss_b1_phases.gd

extends SceneTree

var _pass := 0
var _fail := 0
var _dt: Node = null


func _initialize() -> void:
	_dt = root.get_node_or_null("DataTables")
	if _dt == null:
		_dt = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(_dt)
	_run.call_deferred()


func _run() -> void:
	_test_controller_phases()
	_test_controller_timers()
	_test_controller_heal_enrage()
	_test_roundtrip()
	_test_data_rows()
	await _test_battle_layer()
	_finish()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _ctl() -> RefCounted:
	var c: RefCounted = load("res://scripts/systems/boss_b1_mechanics.gd").new()
	c.configure("b1", _dt)
	return c


# ————————————————————————————— 阶段与招式池递进 —————————————————————————————

func _test_controller_phases() -> void:
	var t := _ctl()
	_check("b1 开场一阶段", int(t.phase) == 1)
	_check("b1 阶段二阈值读 CSV 66", absf(float(t.phase2_pct) - 66.0) < 0.01)
	_check("b1 阶段三阈值读 CSV 33", absf(float(t.phase3_pct) - 33.0) < 0.01)
	t.call("tick", 0.1, 90.0)
	_check("90% 为一阶段", int(t.phase) == 1)
	_check("一阶段招式仅 swipe", t.phase_moves() == ["swipe"])
	t.call("tick", 0.1, 50.0)
	_check("50% 进二阶段", int(t.phase) == 2)
	_check("二阶段招式含 spin_swipe、无 slam", t.phase_moves().has("spin_swipe") and not t.phase_moves().has("slam"))
	t.call("tick", 0.1, 20.0)
	_check("20% 进三阶段", int(t.phase) == 3)
	_check("三阶段招式含 slam", t.phase_moves().has("slam"))
	_check("三阶段招式齐全", t.phase_moves() == ["swipe", "spin_swipe", "slam"])
	t.call("tick", 0.1, 90.0)
	_check("血量回升落回一阶段", int(t.phase) == 1)
	# 招式集合确有差异：二阶段独有 spin_swipe，三阶段独有 slam
	var p1: Array = _ctl().phase_moves()
	var t2 := _ctl()
	t2.call("tick", 0.1, 50.0)
	var p2: Array = t2.phase_moves()
	var t3 := _ctl()
	t3.call("tick", 0.1, 20.0)
	var p3: Array = t3.phase_moves()
	_check("二阶段招式多于一阶段", p2.size() > p1.size())
	_check("三阶段招式多于二阶段", p3.size() > p2.size())
	_check("spin_swipe 不属于一阶段", not p1.has("spin_swipe"))
	_check("slam 不属于一、二阶段", not p1.has("slam") and not p2.has("slam"))


# ————————————————————————————— 召唤 / 砸地周期 —————————————————————————————

func _test_controller_timers() -> void:
	var t := _ctl()
	t.call("tick", 0.1, 50.0)  # 二阶段
	_check("二阶段开场未到周期不放召唤", t.call("drain_summons").is_empty())
	t.call("tick", 6.1, 50.0)
	var summons: Array = t.call("drain_summons")
	_check("一个周期后放出献脸假人", summons.size() == 1 and str(summons[0]) == "m1_1")
	var t3 := _ctl()
	t3.call("tick", 0.1, 20.0)  # 三阶段
	_check("三阶段开场未到周期不放砸地", t3.call("drain_slams").is_empty())
	t3.call("tick", 5.1, 20.0)
	var slams: Array = t3.call("drain_slams")
	_check("一个周期后放出砸地", slams.size() == 1)
	if not slams.is_empty():
		_check("砸地半径/伤害读 CSV", absf(float(slams[0].get("radius", 0.0)) - 320.0) < 0.01 and int(slams[0].get("damage", 0)) == 180)


# ————————————————————————————— 回血 / 狂暴倍率 —————————————————————————————

func _test_controller_heal_enrage() -> void:
	var t := _ctl()
	t.call("notify_summon_killed")
	_check("献脸回血额读 CSV 260", int(t.call("drain_heal")) == 260)
	t.call("tick", 0.1, 50.0)
	_check("二阶段攻击倍率 1.0", absf(float(t.attack_mult()) - 1.0) < 0.01)
	t.call("tick", 0.1, 20.0)
	_check("三阶段攻击倍率 1.2", absf(float(t.attack_mult()) - 1.2) < 0.01)
	_check("三阶段冷却倍率 1/1.2", absf(float(t.attack_cooldown_mult()) - 1.0 / 1.2) < 0.001)


# ————————————————————————————— 存档往返 —————————————————————————————

func _test_roundtrip() -> void:
	var t := _ctl()
	t.call("tick", 0.1, 20.0)
	t.call("notify_summon_killed")
	var snap: Dictionary = t.to_dict()
	var fresh := _ctl()
	fresh.from_dict(snap)
	_check("往返阶段保留", int(fresh.phase) == 3)
	_check("往返回血额保留", int(fresh.call("drain_heal")) == 260)
	var bad := _ctl()
	bad.from_dict({"phase": 99, "pending_heal": "x"})
	_check("坏档阶段钳制到 3", int(bad.phase) == 3)


# ————————————————————————————— 数据表校验 —————————————————————————————

func _test_data_rows() -> void:
	var rows: Array = _dt.get_table("boss_special_mech")
	var b1: Array = rows.filter(func(r): return str(r.get("boss_id", "")) == "b1")
	_check("b1 机制行齐全（11 行）", b1.size() == 11)
	var m11: Dictionary = _dt.get_row("monsters", "m1_1", "id")
	_check("召唤假人 m1_1 在怪物表", not m11.is_empty())
	var pools := b1.filter(func(r): return str(r.get("mechanic", "")) == "move_pool")
	_check("三个阶段各有一条招式池", pools.size() == 3)
	for row in pools:
		_check("招式池非空", str(row.get("value", "")).strip_edges() != "")


# ————————————————————————————— 战斗层挂载与推进 —————————————————————————————

func _test_battle_layer() -> void:
	var packed := load("res://scenes/battle/battle.tscn") as PackedScene
	if packed == null:
		_check("battle.tscn 可加载", false)
		return
	var bm = packed.instantiate()
	root.add_child(bm)
	await process_frame
	bm.start_battle({"boss": "b1", "area_id": "area_01"})
	_check("b1 战斗启动", bm.is_active() and not bm.get_enemies().is_empty())
	var ctl = bm.b1_controller()
	_check("b1 挂载专属控制器", ctl != null)
	if ctl == null:
		bm.queue_free()
		await process_frame
		return
	var boss = bm.get_enemies()[0]
	_check("Boss 阶段阈值 66/33 未变", absf(float(boss.phase2_pct) - 66.0) < 0.01 and absf(float(boss.phase3_pct) - 33.0) < 0.01)
	boss.hp = int(boss.max_hp * 0.5)
	bm.call("_tick_b1", 0.1)
	_check("压到 50% 控制器进二阶段", int(ctl.phase) == 2)
	_check("二阶段招式含 spin_swipe", ctl.phase_moves().has("spin_swipe"))
	boss.hp = int(boss.max_hp * 0.2)
	bm.call("_tick_b1", 0.1)
	_check("压到 20% 控制器进三阶段", int(ctl.phase) == 3)
	_check("三阶段招式含 slam", ctl.phase_moves().has("slam"))
	bm.queue_free()
	await process_frame


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
