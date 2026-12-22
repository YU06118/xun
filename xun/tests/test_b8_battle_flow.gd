## b8 问天·天门一目 战斗层流程测试（v1.13 口径，headless）
## 不经控制器直调，而是通过 BattleManager 的命中分发/背击守卫/结算回执走通三阶段：
## 一阶段答案球辨真假 → 二阶段问柱辨原句 → 三阶段仅大招破眼睑、眼核显形封坛；
## 并校验背击守卫、胜利/失败结算回执差异、非合格方式不能绕过眼睑。
## 运行：$G --headless --path . --script res://tests/test_b8_battle_flow.gd

extends SceneTree

var _pass := 0
var _fail := 0
var _dt: Node = null
var _results: Array = []


func _initialize() -> void:
	_dt = root.get_node_or_null("DataTables")
	if _dt == null:
		_dt = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(_dt)
	_run.call_deferred()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _on_finished(result: Dictionary) -> void:
	_results.append(result.duplicate(true))


func _run() -> void:
	var packed := load("res://scenes/battle/battle.tscn") as PackedScene
	_check("战斗场景可加载", packed != null)
	if packed == null:
		_finish()
		return
	var mgr: Node = packed.instantiate()
	root.add_child(mgr)
	mgr.connect("battle_finished", Callable(self, "_on_finished"))
	mgr.call("start_battle", {"boss": "b8", "area_id": "area_08", "enemies": []})

	var ctl: RefCounted = mgr.call("b8_controller")
	_check("b8 控制器已挂载", ctl != null)
	var boss = mgr.call("_b8_boss_enemy")
	_check("b8 主祟本体已落地", boss != null)
	if ctl == null or boss == null:
		_finish()
		return

	# —— 阶段一「问名」：经管理器命中分发 ——
	_check("开局处于阶段一", int(ctl.phase) == 1)
	mgr.call("_b8_on_boss_hit", boss, "normal")
	_check("真球命中剥落一层眼睑", int(ctl.peeled_layers) == 1)
	mgr.call("_b8_on_boss_hit", boss, "normal")
	_check("假球命中叠收名", int(ctl.name_stolen) == 1)

	# —— 阶段二「涂字」：问柱辨原句 ——
	ctl.call("tick", 0.1, 50.0)
	_check("进入阶段二", int(ctl.phase) == 2)
	mgr.call("_b8_on_boss_hit", boss, "normal")
	_check("原句问柱打对不叠收名", int(ctl.name_stolen) == 1)
	var pillar0: Dictionary = ctl.pillars[0]
	_check("原句问柱已解决", bool(pillar0.get("resolved", false)))
	mgr.call("_b8_on_boss_hit", boss, "normal")
	_check("改写层问柱打错叠收名", int(ctl.name_stolen) == 2)
	_check("打错触发缩圈一档", int(ctl.shrink_stage) == 1)

	# —— 阶段三「开眼」 ——
	ctl.call("tick", 0.1, 20.0)
	_check("进入阶段三", int(ctl.phase) == 3)
	# 压低主祟血量，使管理器每帧推进的血量百分比与阶段三一致；
	# 管理器 tick 内醒了吗默认静默不答（R8-03）
	boss.hp = int(boss.max_hp * 0.2)
	mgr.call("_tick_b8", 0.1)
	_check("醒了吗默认不答合规", not bool(ctl.wake_question_active))

	# 非大招命中不能破眼睑
	_check("眼睑初始四层", int(ctl.eyelayers_left) == 4)
	mgr.call("_b8_on_boss_hit", boss, "normal")
	_check("普攻不破眼睑", int(ctl.eyelayers_left) == 4)
	_check("普通攻击方式破层无效", not bool(ctl.call("break_eyelayer", "normal_slash")))
	_check("无效方式不掉层", int(ctl.eyelayers_left) == 4)

	# 本派大招四 / 客座第二大招各破一层
	mgr.call("_b8_on_boss_hit", boss, "ult", "sect_ult_4")
	_check("本派大招四破一层", int(ctl.eyelayers_left) == 3)
	mgr.call("_b8_on_boss_hit", boss, "ult", "guest_ult_2")
	_check("客座第二大招破一层", int(ctl.eyelayers_left) == 2)
	mgr.call("_b8_on_boss_hit", boss, "ult", "sect_ult_4")
	mgr.call("_b8_on_boss_hit", boss, "ult", "sect_ult_4")
	_check("四层破完眼核显形", bool(ctl.core_exposed))

	# 眼核显形后命中走封坛收束
	mgr.call("_b8_on_boss_hit", boss, "normal")
	_check("封坛收束成功", bool(ctl.sealed))
	_check("眼核已破碎", bool(ctl.eye_core_broken))
	_check("封坛挂天门问答钩子", bool(ctl.gate_question_pending))
	_check("回执含问天眼核", (ctl.pending_drops as Array).has("tianyan_core"))
	_check("回执含浮生钱", (ctl.pending_drops as Array).has("fusheng_qian"))

	# —— 背击守卫 ——
	ctl.gaze_active = false
	_check("凝视未激活背击有效", bool(mgr.call("_b8_backstab_valid")))
	ctl.gaze_active = true
	_check("凝视锁定背击失效", not bool(mgr.call("_b8_backstab_valid")))

	# —— 胜利结算回执 ——
	mgr.call("_finish", true)
	var victory: Dictionary = _results[-1] if not _results.is_empty() else {}
	_check("胜利回执 victory=true", bool(victory.get("victory", false)))
	_check("胜利回执带天门问答钩子", bool(victory.get("gate_question_pending", false)))
	_check("胜利回执带 Boss 掉落", not (victory.get("boss_drops", []) as Array).is_empty())

	# —— 失败结算不挂钩子、不落掉落 ——
	var mgr2: Node = packed.instantiate()
	root.add_child(mgr2)
	mgr2.connect("battle_finished", Callable(self, "_on_finished"))
	mgr2.call("start_battle", {"boss": "b8", "area_id": "area_08", "enemies": []})
	var ctl2: RefCounted = mgr2.call("b8_controller")
	mgr2.call("_finish", false)
	var defeat: Dictionary = _results[-1] if not _results.is_empty() else {}
	_check("失败回执 victory=false", not bool(defeat.get("victory", true)))
	_check("失败回执不挂天门问答钩子", not bool(defeat.get("gate_question_pending", false)))
	_check("失败回执不带 Boss 掉落", not defeat.has("boss_drops"))
	_check("失败不置位控制器问答钩子", ctl2 == null or not bool(ctl2.gate_question_pending))

	_finish()


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(_fail)
