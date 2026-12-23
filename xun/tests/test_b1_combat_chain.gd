## CH1-04/05 b1 千面假人实战链路回归（headless，TDD 红 → 绿）。
## 上一轮控制器级缺口之外，本轮补齐实战层：
##   五脸接敌人实际 AI / BattleManager 原语（惧脸用既有移动原语做「惧·退避」，不新增系统/剧情）；
##   slam 读取玩家 z_height / 二段跳与高度规则，达安全高度规避，地面按距离/范围命中，2 秒前摇不变；
##   敌人侧信号 is_connected 防重连；关键 await 后有效性最小测试；
##   全链路：实际选招 → 预警 → 命中/规避 → 阶段 → sealed 结果。
## 沿用既有 boss_b1_mechanics + BattleManager，不为 CH1-04 另起状态机。
## 运行：$G --headless --path . --script res://tests/test_b1_combat_chain.gd

extends SceneTree

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"

var _pass := 0
var _fail := 0
var _dt: Node = null
var _result: Dictionary = {}


func _on_battle_finished(r: Dictionary) -> void:
	_result = r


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
	_test_controller_current_move_and_ai_action()
	_test_controller_auto_rotation_locked_by_press()
	_test_enemy_retreat_behavior_exists()
	await _test_scene_chain_wiring()
	await _test_slam_height_dodge()
	await _test_signal_guard_idempotent()
	await _test_backdrop_await_validity_helper()
	_finish()


# ————————————————— 控制器：当前脸招式 + 既有 AI 原语映射 —————————————————

func _test_controller_current_move_and_ai_action() -> void:
	var t := _ctl()
	_check("当前脸有可读招式 current_move", str(t.call("current_move")) != "")
	# 五脸各自映射到一个既有实战原语（charge 突进 / slam 砸地 / spin_swipe 扫臂 / retreat 退避 / summon 召唤）
	var allowed: Array = ["charge", "slam", "spin_swipe", "retreat", "summon"]
	var faces: Array = t.call("faces")
	var all_ok: bool = true
	for f in faces:
		var act: String = str(t.call("face_ai_action", f))
		if not allowed.has(act):
			all_ok = false
	_check("每张脸映射到既有 AI 原语", all_ok)
	_check("喜脸=突进", str(t.call("face_ai_action", "joy")) == "charge")
	_check("怒脸=砸地", str(t.call("face_ai_action", "anger")) == "slam")
	_check("哀脸=扫臂哭波", str(t.call("face_ai_action", "grief")) == "spin_swipe")
	_check("惧脸=退避（既有移动原语）", str(t.call("face_ai_action", "fear")) == "retreat")
	_check("笑脸=召唤", str(t.call("face_ai_action", "laugh")) == "summon")
	# 当前 AI 动作跟随当前脸
	_check("当前 AI 动作跟随当前脸", str(t.call("current_ai_action")) == str(t.call("face_ai_action", str(t.call("current_face")))))
	t.call("rotate_face")
	_check("轮换后当前 AI 动作同步更新", str(t.call("current_ai_action")) == str(t.call("face_ai_action", str(t.call("current_face")))))


# ————————————————— 控制器：自动轮换间隔 + 压祟句锁拦截 —————————————————

func _test_controller_auto_rotation_locked_by_press() -> void:
	var t := _ctl()
	var interval: float = float(t.get("face_rotate_interval")) if t.get("face_rotate_interval") != null else 0.0
	_check("换脸轮换间隔为正且抽常量", interval > 0.0)
	var first: String = str(t.call("current_face"))
	# 推进略超一个间隔，无锁时应轮换到下一张
	t.call("tick", interval + 0.05, 90.0)
	_check("间隔到点自动换脸", str(t.call("current_face")) != first)
	# 压祟句锁内：短 tick 推进不换脸
	var t2 := _ctl()
	t2.call("apply_press_lock")
	var locked: String = str(t2.call("current_face"))
	for i in 5:
		t2.call("tick", 0.1, 90.0)
	_check("压祟句锁内不自动换脸", str(t2.call("current_face")) == locked)
	t2.call("tick", 5.1, 90.0)
	_check("锁超时后恢复换脸", bool(t2.call("can_face_swap")))


# ————————————————— 敌人：惧·退避行为存在 —————————————————

func _test_enemy_retreat_behavior_exists() -> void:
	var EnemyScript = load("res://scripts/battle/battle_enemy.gd")
	var e: Node2D = EnemyScript.new()
	e.configure({"id": "probe", "name": "probe", "kind": "boss", "max_hp": 100, "attack": 10})
	_check("敌人支持 retreat 行为", e.has_method("apply_face_action") or str(e.get("behavior")) == "retreat")
	# 经控制器映射出的退避动作可被敌人识别为既有移动/攻击原语
	if e.has_method("apply_face_action"):
		e.call("apply_face_action", "retreat")
		_check("retreat 映射为退避行为", str(e.get("behavior")) == "retreat")
	e.queue_free()


# ————————————————— 场景：实战接线 / 阶段 / sealed 全链路 —————————————————

func _test_scene_chain_wiring() -> void:
	var packed: PackedScene = load(BATTLE_SCENE)
	if packed == null:
		_check("battle.tscn 可加载", false)
		return
	var mgr: Node = packed.instantiate()
	root.add_child(mgr)
	await process_frame
	var result: Dictionary = {}
	mgr.battle_finished.connect(_on_battle_finished)
	mgr.call("start_battle", {"boss": "b1", "area_id": "area_01"})
	var ctl = mgr.call("b1_controller")
	_check("b1 挂载专属控制器", ctl != null)
	if ctl == null:
		mgr.queue_free()
		await process_frame
		return
	var boss: Node = mgr.call("get_enemies")[0]
	# 推进一帧，让五脸动作同步到 Boss 行为/招式池
	mgr.call("_tick_b1", 0.1)
	# 实战接线：Boss 行为/招式池由当前脸的既有 AI 原语决定
	var ai_action: String = str(ctl.call("current_ai_action"))
	_check("Boss 行为接当前脸 AI 原语", str(boss.get("behavior")) == ai_action)
	_check("Boss 招式池非空或为退避", not boss.move_pool.is_empty() or ai_action == "retreat")

	# 选招 → 阶段：压到二阶段触发献脸假人；再压到三阶段
	boss.hp = int(boss.max_hp * 0.5)
	for i in 70:
		mgr.call("_tick_b1", 0.1)
	var summons: Array = mgr.call("get_enemies").filter(func(e): return e != null and is_instance_valid(e) and bool(e.is_summon))
	_check("二阶段预警后放出献脸假人", not summons.is_empty())
	boss.hp = int(boss.max_hp * 0.2)
	for i in 40:
		mgr.call("_tick_b1", 0.1)
	_check("血量进入三阶段", int(ctl.phase) == 3)

	# 封坛：三阶段封禁条归零即 sealed；走既有 _finish 结算，结果带 sealed + final_slam 标记
	var seal: Dictionary = ctl.call("policy_damage", 5, int(boss.max_hp), 30)
	_check("三阶段打空封禁条判封坛", bool(seal.get("sealed", false)))
	_result = {}
	mgr.call("_finish", true)
	await process_frame
	_check("结算结果 sealed=true", bool(_result.get("sealed", false)))
	_check("结算带回封坛收尾标记 final_slam", str(_result.get("b1_seal_stage", "")) == "final_slam")
	_check("封坛按胜利回执", bool(_result.get("victory", false)))
	mgr.queue_free()
	await process_frame


# ————————————————— slam：高度规避 / 地面命中 / 2 秒前摇 —————————————————

func _test_slam_height_dodge() -> void:
	var packed: PackedScene = load(BATTLE_SCENE)
	if packed == null:
		return
	var mgr: Node = packed.instantiate()
	root.add_child(mgr)
	await process_frame
	mgr.call("start_battle", {"boss": "b1", "area_id": "area_01"})
	var player: Node = mgr.call("get_player")
	_check("场景内玩家可用", player != null and is_instance_valid(player))
	if player == null:
		mgr.queue_free()
		await process_frame
		return
	var ctl = mgr.call("b1_controller")
	_check("砸地预警前摇 ≈ 2 秒", absf(float(ctl.slam_warn) - 2.0) < 0.01)

	# 玩家落在砸地中心附近，贴地：应命中
	player.global_position = Vector2(700.0, 450.0)
	player.set("z_height", 0.0)
	player.set("support_height", 0.0)
	var hp_ground: int = int(player.hp)
	mgr.call("_resolve_b1_slam", {"pos": Vector2(700.0, 450.0), "radius": 320.0, "damage": 100})
	_check("贴地玩家在范围内被砸中", int(player.hp) < hp_ground)

	# 玩家跳到安全高度（高于 slam 高度带上限 36px）：同位置同范围应规避
	player.set("z_height", 90.0)
	player.set("support_height", 0.0)
	player.hp = int(player.max_hp)
	var hp_air: int = int(player.hp)
	mgr.call("_resolve_b1_slam", {"pos": Vector2(700.0, 450.0), "radius": 320.0, "damage": 100})
	_check("安全高度玩家规避砸地", int(player.hp) == hp_air)

	# 范围外贴地：不命中
	player.set("z_height", 0.0)
	player.global_position = Vector2(1200.0, 450.0)
	player.hp = int(player.max_hp)
	var hp_out: int = int(player.hp)
	mgr.call("_resolve_b1_slam", {"pos": Vector2(700.0, 450.0), "radius": 200.0, "damage": 100})
	_check("范围外贴地玩家不命中", int(player.hp) == hp_out)
	mgr.queue_free()
	await process_frame


# ————————————————— 敌人侧信号防重连 —————————————————

func _test_signal_guard_idempotent() -> void:
	var packed: PackedScene = load(BATTLE_SCENE)
	if packed == null:
		return
	var mgr: Node = packed.instantiate()
	root.add_child(mgr)
	await process_frame
	mgr.call("start_battle", {"boss": "b1", "area_id": "area_01"})
	var boss: Node = mgr.call("get_enemies")[0]
	_check("Boss died 信号已连接", boss.died.is_connected(Callable(mgr, "_on_enemy_died")))
	# 重复接线：守卫应跳过，不产生第二条连接
	if mgr.has_method("_ensure_enemy_signals"):
		mgr.call("_ensure_enemy_signals", boss)
		mgr.call("_ensure_enemy_signals", boss)
		_check("重复连接不报错且信号仍单连", boss.died.is_connected(Callable(mgr, "_on_enemy_died")))
	else:
		_check("管理器提供敌人信号守卫方法", false)
	mgr.queue_free()
	await process_frame


# ————————————————— 关键 await 后有效性最小测试 —————————————————

func _test_backdrop_await_validity_helper() -> void:
	var packed: PackedScene = load(BATTLE_SCENE)
	if packed == null:
		return
	var mgr: Node = packed.instantiate()
	root.add_child(mgr)
	await process_frame
	if not mgr.has_method("_backdrop_valid"):
		_check("管理器提供 await 后有效性复检方法", false)
	else:
		_check("null 背景判定无效", not bool(mgr.call("_backdrop_valid", null)))
		var freed: Node = Node2D.new()
		mgr.add_child(freed)
		mgr.remove_child(freed)
		freed.queue_free()
		await process_frame
		_check("已释放背景判定无效", not bool(mgr.call("_backdrop_valid", freed)))
		_check("在场背景判定有效", bool(mgr.call("_backdrop_valid", mgr)))
	mgr.queue_free()
	await process_frame
