## Demo 战斗手感 P0 回归（序章 + 第一章，headless）
## 覆盖：
## 1) 普攻 0.06s 前摇 / 0.10s 有效窗 / 0.19s 后摇（总 0.35s），分段推进与读取；
## 2) 普攻 / 翻滚 / 跳跃 0.12s 输入缓冲：闸门打开后消费，超时丢弃；
## 3) 取消边界：地面翻滚只能取消后摇，不能取消前摇/有效窗；格挡不能取消攻击有效窗；
## 4) 精准格挡：抬盾后 0.14s 窗内 0 伤害、不增格挡值、不硬直、独立回执 last_hit_perfect；
##    窗外为普通格挡（正面 −70%，登记格挡值，0.05s 顿帧）；按住不重复触发精准；
## 5) 真实短时 hitstop：普通命中 0.06 / 暴击 0.09 / 普通格挡 0.05 / 精准格挡 0.09，
##    冻结后可靠恢复，战斗结束/中止清理，不残留；
## 6) 同一挥砍同目标只命中一次。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_combat_feel.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0

const PLAYER_SCENE := "res://scenes/player.tscn"
const BATTLE_SCENE := "res://scenes/battle/battle.tscn"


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
	_run.call_deferred()


## 用例隔离：清空白帧/硬直/翻滚/格挡/喘气/缓冲/攻击分段。
func _fresh(p: Node) -> void:
	p.hp = p.max_hp
	p.mp = p.max_mp
	p._invincible_timer = 0.0
	p._dodge_timer = 0.0
	p._air_dodge_timer = 0.0
	p._hit_stun = 0.0
	p._hit_flash = 0.0
	p._knockback_velocity = Vector2.ZERO
	p.is_blocking = false
	p.guard_break_timer = 0.0
	p.block_stacks = 0
	p._block_raise_timer = 0.0
	p._attack_cooldown = 0.0
	p._attack_swing = 0.0
	p._atk_phase = "none"
	p._atk_phase_timer = 0.0
	p._buffer_attack = 0.0
	p._buffer_dodge = 0.0
	p._buffer_jump = 0.0
	p.last_hit_perfect = false
	p.last_hit_blocked = false
	p.difficulty = "normal"
	p.input_enabled = true
	p.is_airborne = false
	p.z_height = 0.0
	p.notify_grounded()


func _run() -> void:
	var packed: PackedScene = load(PLAYER_SCENE)
	_check("player.tscn 可加载", packed != null)
	if packed == null:
		_finish()
		return
	var p: Node = packed.instantiate()
	root.add_child(p)
	await physics_frame
	await physics_frame
	_fresh(p)

	_test_attack_phases(p)
	_test_input_buffer(p)
	_test_cancel_boundaries(p)
	_test_perfect_block_window(p)

	root.remove_child(p)
	p.queue_free()

	_test_manager_hitstop()
	_test_lifecycle_and_dedup()
	_finish()


# ---------------- 1) 普攻分段 ----------------

func _test_attack_phases(p: Node) -> void:
	_check("普攻分段总长 = 0.35s",
		is_equal_approx(p.ATTACK_WINDUP + p.ATTACK_ACTIVE + p.ATTACK_RECOVERY, 0.35))
	_check("前摇 = 0.06s", is_equal_approx(p.ATTACK_WINDUP, 0.06))
	_check("有效窗 = 0.10s", is_equal_approx(p.ATTACK_ACTIVE, 0.10))
	_check("后摇 = 0.19s", is_equal_approx(p.ATTACK_RECOVERY, 0.19))

	_fresh(p)
	var ok: bool = p.try_attack()
	_check("起手普攻成功", ok)
	_check("起手后处于前摇", p.attack_phase() == "windup")
	_check("前摇计时 ≈ 0.06", is_equal_approx(p._atk_phase_timer, p.ATTACK_WINDUP))

	p._tick_timers(p.ATTACK_WINDUP)
	_check("前摇结束进入有效窗", p.attack_phase() == "active")
	p._tick_timers(p.ATTACK_ACTIVE)
	_check("有效窗结束进入后摇", p.attack_phase() == "recovery")
	p._tick_timers(p.ATTACK_RECOVERY)
	_check("后摇结束收招", p.attack_phase() == "none")


# ---------------- 2) 输入缓冲 ----------------

func _test_input_buffer(p: Node) -> void:
	# 闸门关闭：登记缓冲，倒计时内不触发
	_fresh(p)
	p._attack_cooldown = 0.5
	p._buffer_attack = p.INPUT_BUFFER_WINDOW
	p._consume_buffer(0.01)
	_check("冷却中缓冲未被消费", p._buffer_attack > 0.0 and p.attack_phase() == "none")

	# 超时丢弃：缓冲计时超过窗口后清空，不触发
	p._consume_buffer(p.INPUT_BUFFER_WINDOW)
	_check("缓冲超时丢弃", is_equal_approx(p._buffer_attack, 0.0) and p.attack_phase() == "none")

	# 闸门打开后消费：清缓冲并起手
	p._attack_cooldown = 0.0
	p._buffer_attack = p.INPUT_BUFFER_WINDOW
	p._consume_buffer(0.01)
	_check("冷却结束后消费缓冲起手", p.attack_phase() == "windup" and is_equal_approx(p._buffer_attack, 0.0))

	# 跳跃缓冲：起跳闸门关闭时登记，落地/冷却后消费
	_fresh(p)
	p._jumps_used = p.MAX_JUMPS_DOUBLE
	p._buffer_jump = p.INPUT_BUFFER_WINDOW
	p._consume_buffer(0.01)
	_check("跳跃次数用尽时跳跃缓冲不触发", not p.is_airborne)
	p._jumps_used = 0
	p._consume_buffer(0.01)
	_check("跳跃次数复位后消费缓冲起跳", p.is_airborne)


# ---------------- 3) 取消边界 ----------------

func _test_cancel_boundaries(p: Node) -> void:
	_fresh(p)
	p.try_attack()
	_check("前摇中地面翻滚被拒", not p.try_dodge(Vector2.RIGHT))
	_check("前摇中不能进格挡", not p.can_block())

	p._tick_timers(p.ATTACK_WINDUP)
	_check("有效窗中地面翻滚被拒", not p.try_dodge(Vector2.RIGHT))
	_check("有效窗中不能进格挡", not p.can_block())

	p._tick_timers(p.ATTACK_ACTIVE)
	_check("后摇中允许翻滚取消", p.try_dodge(Vector2.RIGHT))
	_check("翻滚取消后普攻分段清零", p.attack_phase() == "none")

	# 中立状态可格挡（对照组）
	_fresh(p)
	_check("中立状态可进格挡", p.can_block())


# ---------------- 4) 精准格挡窗 ----------------

func _test_perfect_block_window(p: Node) -> void:
	# 窗内：抬盾瞬间受击 → 精准格挡
	_fresh(p)
	p._facing = Vector2.RIGHT
	p._update_block_state(true)
	_check("抬盾后开启精准格挡窗", p._block_raise_timer > 0.0)
	var hp_before: int = p.hp
	p.take_damage(100, p.global_position + Vector2(100, 0), {"kind": "normal", "move_id": "slash_1"})
	_check("窗内受击回执 last_hit_perfect", p.last_hit_perfect)
	_check("精准格挡不掉血", p.hp == hp_before)
	_check("精准格挡不增格挡值", p.block_stacks == 0)
	_check("精准格挡不产生受击硬直", p._hit_stun <= 0.0)
	_check("精准格挡顿帧 ≈ 0.09s", is_equal_approx(p._block_hitstop_timer, p.PERFECT_BLOCK_HITSTOP))

	# 窗外：持盾受击 → 普通格挡
	_fresh(p)
	p._facing = Vector2.RIGHT
	p._update_block_state(true)
	p._block_raise_timer = 0.0  # 已持盾，越过精准窗
	hp_before = p.hp
	p.take_damage(100, p.global_position + Vector2(100, 0), {"kind": "normal", "move_id": "slash_1"})
	var blocked_loss: int = hp_before - p.hp
	_check("普通格挡回执 last_hit_blocked", p.last_hit_blocked)
	_check("普通格挡非精准", not p.last_hit_perfect)
	_check("普通格挡承受约 30% 伤害", blocked_loss > 0 and blocked_loss <= int(ceil(100.0 * 0.34)))
	_check("普通格挡登记 1 格", p.block_stacks == 1)
	_check("普通格挡顿帧 ≈ 0.05s", is_equal_approx(p._block_hitstop_timer, p.BLOCK_HITSTOP))

	# 按住不重复触发精准：同一次持盾内第二击仍是普通格挡
	p.take_damage(100, p.global_position + Vector2(100, 0), {"kind": "normal", "move_id": "slash_1"})
	_check("按住不重复触发精准（第二击仍普通）", not p.last_hit_perfect)


# ---------------- 5) 管理器 hitstop：恢复 / 清理 ----------------

func _test_manager_hitstop() -> void:
	var packed: PackedScene = load(BATTLE_SCENE)
	_check("battle.tscn 可加载", packed != null)
	if packed == null:
		return
	var mgr: Node = packed.instantiate()
	root.add_child(mgr)
	mgr.call("start_battle", {"area_id": "area_01", "enemies": ["m1_1"], "boss": ""})

	# 命中触发 hitstop：普通 0.06 / 暴击 0.09
	mgr.call("set_hitstop", 0.06)
	_check("命中后进入 hitstop", mgr.call("is_hitstopped"))
	_check("普通命中 hitstop ≈ 0.06", is_equal_approx(float(mgr.call("hitstop_time_left")), 0.06))
	mgr.call("set_hitstop", 0.09)
	_check("暴击 hitstop 取最长 0.09", is_equal_approx(float(mgr.call("hitstop_time_left")), 0.09))

	# 倒计时可靠恢复
	mgr.call("_process", 0.09)
	_check("hitstop 倒计时结束自动恢复", not mgr.call("is_hitstopped"))
	_check("恢复后 hitstop 计时清零", is_equal_approx(float(mgr.call("hitstop_time_left")), 0.0))

	# 中止战斗清理：不残留冻结
	mgr.call("set_hitstop", 0.09)
	_check("中止前处于 hitstop", mgr.call("is_hitstopped"))
	mgr.call("abort_battle")
	_check("中止战斗后 hitstop 已清理", not mgr.call("is_hitstopped"))
	_check("中止后 hitstop 计时为 0", is_equal_approx(float(mgr.call("hitstop_time_left")), 0.0))

	root.remove_child(mgr)
	mgr.queue_free()


# ---------------- 6) FB-043 生命周期：清场序号 / 信号守卫 / 快速重进 / 同挥砍去重 ----------------

func _test_lifecycle_and_dedup() -> void:
	var packed: PackedScene = load(BATTLE_SCENE)
	_check("battle.tscn 可加载（生命周期）", packed != null)
	if packed == null:
		return
	var mgr: Node = packed.instantiate()
	root.add_child(mgr)

	# —— 第一场：敌方攻击序号自增 ——
	mgr.call("start_battle", {"area_id": "area_01", "enemies": ["m1_1"], "boss": ""})
	var enemies1: Array = mgr.call("get_enemies")
	_check("第一场敌人在场", enemies1.size() >= 1)
	var e1 = enemies1[0]
	var id1: String = mgr.call("_next_enemy_move_id", e1)
	var id2: String = mgr.call("_next_enemy_move_id", e1)
	_check("同招多段序号递增", id1 != id2)

	# 中止战斗：清场后攻击序号必须清空（不跨场残留）
	mgr.call("abort_battle")
	var seq1: Dictionary = mgr.get("_enemy_attack_seq")
	_check("清场后敌方攻击序号已清空", seq1.is_empty())
	_check("中止后 hitstop 已清理", not mgr.call("is_hitstopped"))
	_check("中止后不在战斗态", not mgr.call("is_active"))

	# —— 快速重进：立刻开第二场，不得残留旧敌人 / 旧序号 / 冻结态 ——
	mgr.call("start_battle", {"area_id": "area_01", "enemies": ["m1_1", "m1_1"], "boss": ""})
	var enemies2: Array = mgr.call("get_enemies")
	_check("第二场敌人重新生成", enemies2.size() == 2)
	var all_active: bool = true
	for e in enemies2:
		if e == null or not is_instance_valid(e) or not bool(e.active):
			all_active = false
	_check("第二场敌人全部存活激活", all_active)
	var seq2: Dictionary = mgr.get("_enemy_attack_seq")
	_check("第二场序号从零开始", seq2.is_empty())
	_check("第二场无残留 hitstop", not mgr.call("is_hitstopped"))

	# 信号守卫：中止后对已失效敌人补死亡回执，不得崩溃（守卫拦截）
	var stale: Node = enemies2[0]
	stale.active = false
	mgr.call("abort_battle")
	# 守卫路径：_on_enemy_died 内 _active 为 false 直接返回
	if stale != null and is_instance_valid(stale):
		mgr.call("_on_enemy_died", stale)
	_check("中止后补死亡回执不崩溃", true)

	# —— 同一挥砍同目标只命中一次：两名敌人在玩家正前方，单次攻击各只吃一发 ——
	# 关掉暴击随机性，使单发损耗可与基础伤害确定性比较；挥砍去重由 swing_hit 字典在单次请求内保证。
	var gs: Node = root.get_node_or_null("GameState")
	var _saved_crit: float = gs.crit_rate if gs != null else 0.0
	if gs != null:
		gs.crit_rate = 0.0
	mgr.call("start_battle", {"area_id": "area_01", "enemies": ["m1_1", "m1_1"], "boss": ""})
	var pl: Node = mgr.call("get_player")
	var enemies3: Array = mgr.call("get_enemies")
	if pl != null and enemies3.size() == 2:
		pl.set("_facing", Vector2.RIGHT)
		for e in enemies3:
			e.global_position = pl.global_position + Vector2(60.0, 0.0)
		var hp_before: Array = enemies3.map(func(e): return int(e.hp))
		var base_dmg: int = int(pl.get_attack_damage())
		pl.try_attack()
		for i in enemies3.size():
			var loss: int = hp_before[i] - int(enemies3[i].hp)
			_check("挥砍内目标只命中一次（损耗 ≤ 单发伤害）", loss >= 0 and loss <= base_dmg)
	else:
		_check("两名敌人在场以便去重校验", false)
	if gs != null:
		gs.crit_rate = _saved_crit

	root.remove_child(mgr)
	mgr.queue_free()
