## CH1-04/05 b1 千面假人机制缺口回归（headless，TDD 红 → 绿）。
## 覆盖权威设定（序章第一章剧情规划 v1.1 表1/表3/表5/表6）：
##   五脸各自可读招式；二阶段献脸假人 target/bounds/信号、击破回血、贴假脸约 5 秒方向反转 + 连按撕掉；
##   压祟句 5 秒禁换脸；三阶段第二个月亮 2 秒前摇/预警与躲避；封禁条归零=封坛成功（非普通击杀）；
##   _finish 前清 dead 引用。沿用既有 boss_b1_mechanics + BattleManager，不为 CH1-04 另起状态机。
## 运行：$G --headless --path . --script res://tests/test_b1_faces_seal.gd

extends SceneTree

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"

var _pass := 0
var _fail := 0
var _dt: Node = null


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _initialize() -> void:
	_dt = root.get_node_or_null("DataTables")
	if _dt == null:
		_dt = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(_dt)
	_run.call_deferred()


func _ctl() -> RefCounted:
	var c: RefCounted = load("res://scripts/systems/boss_b1_mechanics.gd").new()
	c.configure("b1", _dt)
	return c


func _run() -> void:
	_test_faces_readable_moves()
	_test_press_lock_blocks_face_swap()
	_test_face_swap_duration_and_tear()
	_test_slam_warn_two_seconds()
	_test_seal_policy_not_normal_kill()
	await _test_scene_summon_wiring_and_cleanup()
	_finish()


# ————————————————————————————— 五脸各自可读招式 —————————————————————————————

func _test_faces_readable_moves() -> void:
	var t := _ctl()
	var faces: Array = t.call("faces")
	_check("五脸齐全（喜/怒/哀/惧/笑）", faces.size() == 5 and faces == ["joy", "anger", "grief", "fear", "laugh"])
	var moves: Array = []
	var tells_ok: bool = true
	for f in faces:
		var mv: String = str(t.call("face_move", f))
		var tell: float = float(t.call("face_tell", f))
		moves.append(mv)
		if mv == "" or tell <= 0.0:
			tells_ok = false
	_check("每张脸映射到一个非空可读招式", not moves.has("") and moves.size() == 5)
	_check("每张脸有大于 0 的前摇预警", tells_ok)
	# 喜扑咬 / 怒砸地 / 哀哭波 / 惧撤步 / 笑召小假人
	_check("喜脸=扑咬", str(t.call("face_move", "joy")) == "pounce")
	_check("怒脸=砸地", str(t.call("face_move", "anger")) == "stomp")
	_check("哀脸=哭波", str(t.call("face_move", "grief")) == "wail")
	_check("惧脸=撤步", str(t.call("face_move", "fear")) == "drone")
	_check("笑脸=召唤", str(t.call("face_move", "laugh")) == "summon")
	# 轮换：连续取脸依次走过五张脸（advance 后返回新当前脸）
	_check("初始脸=喜", str(t.call("current_face")) == "joy")
	var seq: Array = []
	for i in 5:
		seq.append(t.call("rotate_face"))
	_check("轮换依次走过五张脸", seq == ["anger", "grief", "fear", "laugh", "joy"])
	_check("当前脸跟随轮换", str(t.call("current_face")) == "joy")


# ————————————————————————————— 压祟句 5 秒禁换脸 —————————————————————————————

func _test_press_lock_blocks_face_swap() -> void:
	var t := _ctl()
	t.call("apply_press_lock")
	_check("压祟句生效后禁换脸", not bool(t.call("can_face_swap")))
	var remaining: float = float(t.press_lock_remaining)
	_check("压祟句锁 ≈ 5 秒", is_equal_approx(remaining, float(t.press_lock_sec)) and absf(remaining - 5.0) < 0.01)
	var locked_face: String = str(t.call("current_face"))
	t.call("rotate_face")
	_check("锁内轮换不换脸", str(t.call("current_face")) == locked_face)
	t.call("tick", 5.1, 90.0)
	_check("锁超时后恢复换脸", bool(t.call("can_face_swap")))


# ————————————————————————————— 贴假脸约 5 秒反转 + 连按撕掉 —————————————————————————————

func _test_face_swap_duration_and_tear() -> void:
	var t := _ctl()
	_check("贴假脸反转 ≈ 5 秒", absf(float(t.face_swap_duration) - 5.0) < 0.01)
	var presses: int = int(t.tear_presses)
	_check("连按撕掉所需次数 ≥ 2", presses >= 2)
	var torn: bool = false
	for i in presses - 1:
		torn = bool(t.call("tear_off_press"))
		_check("未撕满前不提前撕掉", not torn)
	torn = bool(t.call("tear_off_press"))
	_check("撕满后撕掉假脸", torn)
	# 撕掉后再次按压重新计数
	var again: bool = bool(t.call("tear_off_press"))
	_check("撕掉后计数复位", not again)


# ————————————————————————————— 三阶段月亮砸地 2 秒前摇 —————————————————————————————

func _test_slam_warn_two_seconds() -> void:
	var t := _ctl()
	_check("三阶段砸地预警前摇 ≈ 2 秒", absf(float(t.slam_warn) - 2.0) < 0.01)


# ————————————————————————————— 封禁条归零=封坛成功（非普通击杀）—————————————————————————————

func _test_seal_policy_not_normal_kill() -> void:
	var t := _ctl()
	# 一/二阶段：伤害压在血条门口，不归零、不封坛
	t.call("tick", 0.1, 50.0)
	var floor_policy: Dictionary = t.call("policy_damage", 20, 100, 30)
	_check("前两阶段血条钳制在 1 点", int(floor_policy.get("damage", 0)) <= 1)
	_check("前两阶段不封坛", not bool(floor_policy.get("sealed", false)))
	# 三阶段：封禁条归零即封坛成功
	t.call("tick", 0.1, 20.0)
	var seal_policy: Dictionary = t.call("policy_damage", 5, 100, 30)
	_check("三阶段打空封禁条判封坛", bool(seal_policy.get("sealed", false)))
	_check("封坛后控制器 sealed 置位", bool(t.call("is_sealed")))
	_check("封坛收尾阶段标记 final_slam", str(t.call("seal_stage")) == "final_slam")
	# 已封坛后不再吃普通伤害
	var after: Dictionary = t.call("policy_damage", 0, 100, 30)
	_check("已封坛后伤害归零", int(after.get("damage", 0)) == 0)
	_check("已封坛后不再重复结算", bool(after.get("blocked", false)))


# ————————————————————————————— 战斗层：召唤物接线与结算清理 —————————————————————————————

func _test_scene_summon_wiring_and_cleanup() -> void:
	var packed: PackedScene = load(BATTLE_SCENE)
	if packed == null:
		_check("battle.tscn 可加载", false)
		return
	var mgr: Node = packed.instantiate()
	root.add_child(mgr)
	await process_frame
	mgr.call("start_battle", {"boss": "b1", "area_id": "area_01"})
	var ctl = mgr.call("b1_controller")
	_check("b1 挂载专属控制器", ctl != null)
	if ctl == null:
		mgr.queue_free()
		await process_frame
		return

	# 推进到二阶段并触发一次献脸假人召唤
	var boss: Node = mgr.call("get_enemies")[0]
	boss.hp = int(boss.max_hp * 0.5)
	mgr.call("_tick_b1", 0.1)
	# 排空周期后再触发召唤
	for i in 70:
		mgr.call("_tick_b1", 0.1)
	var enemies: Array = mgr.call("get_enemies")
	var summons: Array = enemies.filter(func(e): return e != null and is_instance_valid(e) and bool(e.is_summon))
	if summons.is_empty():
		_check("二阶段放出献脸假人", false)
	else:
		_check("二阶段放出献脸假人", true)
		var s: Node = summons[0]
		_check("召唤物有攻击目标", s.target != null and is_instance_valid(s.target))
		_check("召唤物有合法边界", s.bounds != null and s.bounds.size.x > 0.0 and s.bounds.size.y > 0.0)
		_check("召唤物 died 信号已连接", s.died.is_connected(Callable(mgr, "_on_enemy_died")))
		# 击破召唤物 → 管理器登记回血；dead 引用在 _finish 前清掉
		var hp_before: int = int(boss.hp)
		s.take_damage(9999, s.global_position)
		mgr.call("_tick_b1", 0.1)
		_check("献脸假人击破触发 Boss 回血", int(boss.hp) > hp_before or int(ctl.call("drain_heal")) > 0)
		# _finish 前清理：无效/dead 引用不入结算
		for e in mgr.call("get_enemies"):
			_check("结算前无 dead/无效残留引用", e != null and is_instance_valid(e) and not bool(e.dead))

	mgr.queue_free()
	await process_frame
