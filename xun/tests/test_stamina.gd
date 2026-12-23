extends SceneTree

var _p: Node = null
var _pass: int = 0
var _fail: int = 0
var _gs: Node = null


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _wait_physics(seconds: float) -> void:
	var frames: int = maxi(1, int(ceil(seconds / (1.0 / 60.0))))
	for i in frames:
		await physics_frame


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_gs = root.get_node_or_null("GameState")
	if _gs == null:
		print("FAIL GameState 不可用")
		print("RESULT pass=0 fail=1")
		quit(1)
		return
	var packed: PackedScene = load("res://scenes/player.tscn")
	if packed == null:
		print("FAIL player.tscn 不可加载")
		print("RESULT pass=0 fail=1")
		quit(1)
		return
	_p = packed.instantiate()
	root.add_child(_p)
	await physics_frame
	await physics_frame
	_p.hp = _p.max_hp
	_p.mp = _p.max_mp
	_p._hit_stun = 0.0
	_p._invincible_timer = 0.0
	_p.difficulty = "normal"
	_gs.set("in_battle", false)

	_s1()
	await _s2()
	await _s3()
	await _s4()
	_s5()
	_s6()
	_s7()
	_s8()
	_s9()
	_s10()
	await _s11()
	await _s12()

	root.remove_child(_p)
	_p.queue_free()
	_finish()


func _fresh() -> void:
	_p.reset_stamina()
	_p.notify_grounded()
	_p._hit_stun = 0.0
	_p._invincible_timer = 0.0
	_p._dodge_timer = 0.0
	_p._dodge_cooldown = 0.0
	_p._air_dodge_timer = 0.0
	_p._air_dodge_used = false
	_p._jumps_used = 0
	_p.is_blocking = false
	_p.guard_break_timer = 0.0
	_p.block_stacks = 0
	_p._attack_cooldown = 0.0
	_p._attack_swing = 0.0
	_p._atk_phase = "none"
	_p._atk_phase_timer = 0.0
	_p._block_raise_timer = 0.0
	_p.difficulty = "normal"
	_gs.set("in_battle", false)


func _s1() -> void:
	_fresh()
	var denied_hits: Array = []
	_p.stamina_denied.connect(func() -> void: denied_hits.append(1))
	var ok_count: int = 0
	for i in 5:
		if _p.try_dodge(Vector2.RIGHT):
			ok_count += 1
		_p._dodge_cooldown = 0.0
		_p._dodge_timer = 0.0
	_check("S1 满体力前 5 次地面翻滚成功", ok_count == 5)
	_check("S1 5 次翻滚后体力为 0", is_equal_approx(float(_p.stamina), 0.0))
	var denied: bool = not _p.try_dodge(Vector2.RIGHT)
	_check("S1 第 6 次翻滚失败", denied)
	_check("S1 失败不产生位移（翻滚计时未启动）", not _p.is_dodging())
	_check("S1 体力仍为 0（不足不扣减）", is_equal_approx(float(_p.stamina), 0.0))
	_check("S1 体力不足触发 denied 信号", denied_hits.size() >= 1)


func _s2() -> void:
	_fresh()
	_p.try_dodge(Vector2.RIGHT)
	_p._dodge_cooldown = 0.0
	_p._dodge_timer = 0.0
	var after_spend: float = float(_p.stamina)
	await _wait_physics(0.5)
	_check("S2 消耗后 0.8 秒内不恢复", is_equal_approx(float(_p.stamina), after_spend))
	await _wait_physics(0.5)
	_check("S2 超过 0.8 秒后开始恢复", float(_p.stamina) > after_spend)


func _s3() -> void:
	_fresh()
	_gs.set("in_battle", true)
	_p.stamina = 0.0
	var before: float = float(_p.stamina)
	await _wait_physics(1.0)
	var gained: float = float(_p.stamina) - before
	_check("S3 战斗内恢复约 18 / 秒", gained >= 16.0 and gained <= 20.0)
	_gs.set("in_battle", false)


func _s4() -> void:
	_fresh()
	_gs.set("in_battle", false)
	_p.stamina = 0.0
	var before: float = float(_p.stamina)
	await _wait_physics(1.0)
	var gained: float = float(_p.stamina) - before
	_check("S4 脱战恢复约 30 / 秒", gained >= 27.0 and gained <= 33.0)


func _s5() -> void:
	_fresh()
	_p.set_double_jump_unlocked(false)
	var jump1: bool = _p.try_jump()
	_check("S5 一段跳成功", jump1)
	_check("S5 一段跳扣 10", is_equal_approx(float(_p.stamina), 90.0))
	var jump2: bool = _p.try_jump()
	_check("S5 未解锁二段跳时第二次起跳失败", not jump2)
	_check("S5 失败不扣体力", is_equal_approx(float(_p.stamina), 90.0))
	_p.notify_grounded()
	_p.set_double_jump_unlocked(true)
	_p.try_jump()
	var before_double: float = float(_p.stamina)
	var jump3: bool = _p.try_jump()
	_check("S5 解锁后二段跳成功", jump3)
	_check("S5 二段跳扣 15", is_equal_approx(float(_p.stamina), before_double - 15.0))


func _s6() -> void:
	_fresh()
	_p.set_double_jump_unlocked(true)
	_p.try_jump()
	var vz_before: float = float(_p.vz)
	var before: float = float(_p.stamina)
	var ok: bool = _p.try_air_dodge(Vector2.RIGHT)
	_check("S6 空中翻滚成功", ok)
	_check("S6 空中翻滚扣 25", is_equal_approx(float(_p.stamina), before - 25.0))
	_check("S6 空中翻滚不改变 vz", is_equal_approx(float(_p.vz), vz_before))
	_check("S6 空中翻滚无敌帧与地面一致", is_equal_approx(_p._invincible_timer, _p.get_dodge_iframe()))
	_p.notify_grounded()


func _s7() -> void:
	_fresh()
	_p.stamina = 0.0
	var pos_before: Vector2 = _p.global_position
	var stun_before: float = float(_p._hit_stun)
	var guard_before: bool = bool(_p.is_blocking)
	var denied_dodge: bool = not _p.try_dodge(Vector2.RIGHT)
	_check("S7 体力不足时翻滚失败", denied_dodge)
	_check("S7 不产生位移", _p.global_position.distance_to(pos_before) < 0.01)
	_check("S7 不进入受击硬直", is_equal_approx(float(_p._hit_stun), stun_before))
	_check("S7 不打断格挡", bool(_p.is_blocking) == guard_before)
	_check("S7 不改变控制锁状态", not _p.is_control_locked())
	_p._hit_stun = 0.0
	_p._invincible_timer = 0.0
	var hp_before: int = int(_p.hp)
	_p.take_damage(30, _p.global_position + Vector2(120, 0), {"kind": "normal"})
	_check("S7 体力不足不影响受击（仍正常掉血）", int(_p.hp) < hp_before)
	_p._hit_stun = 0.0


func _s8() -> void:
	_fresh()
	_p._facing = Vector2.RIGHT
	_p._update_block_state(true)
	_p._block_raise_timer = 0.0
	var hp_before: int = int(_p.hp)
	var stamina_before: float = float(_p.stamina)
	_p._invincible_timer = 0.0
	_p.take_damage(100, _p.global_position + Vector2(100, 0), {"kind": "normal"})
	var blocked_loss: int = hp_before - int(_p.hp)
	_check("S8 格挡成功减伤约 70%", blocked_loss > 0 and blocked_loss <= 35)
	_check("S8 格挡成功不扣体力", is_equal_approx(float(_p.stamina), stamina_before))
	_p._update_block_state(false)
	_p._hit_stun = 0.0
	_p._invincible_timer = 0.0
	_p.guard_break_timer = 2.5
	_p.stamina = 10.0
	await _wait_physics(1.0)
	_check("S8 破防喘气期间体力照常恢复", float(_p.stamina) > 10.0)
	_p.guard_break_timer = 0.0

func _s9() -> void:
	_fresh()
	var before: float = float(_p.stamina)
	var mp_before: float = float(_p.mp)
	_p.try_attack()
	_check("S9 普攻不扣体力", is_equal_approx(float(_p.stamina), before))
	_check("S9 普攻不扣法力", is_equal_approx(float(_p.mp), mp_before))
	var mp_used: bool = _p.use_mp(10)
	_check("S9 技能消耗灵力成功", mp_used and float(_p.mp) < mp_before)
	_check("S9 技能消耗灵力不扣体力", is_equal_approx(float(_p.stamina), before))
	_p.stamina = 0.0
	var can_skill: bool = _p.can_use_skill()
	_check("S9 体力为零仍允许使用技能", can_skill)
	var mp_used2: bool = _p.use_mp(10)
	_check("S9 体力为零时技能仍只扣灵力", mp_used2 and is_equal_approx(float(_p.stamina), 0.0))


func _s10() -> void:
	_fresh()
	_p.difficulty = "easy"
	var before: float = float(_p.stamina)
	_p.try_dodge(Vector2.RIGHT)
	_check("S10 简单难度地面翻滚按 0.8 倍消耗", is_equal_approx(float(_p.stamina), before - 16.0))
	_fresh()
	_p.difficulty = "normal"
	var before_normal: float = float(_p.stamina)
	_p.try_dodge(Vector2.RIGHT)
	_check("S10 普通难度消耗 20", is_equal_approx(float(_p.stamina), before_normal - 20.0))
	_fresh()
	_p.difficulty = "hard"
	var before_hard: float = float(_p.stamina)
	_p.try_dodge(Vector2.RIGHT)
	_check("S10 困难难度消耗 20", is_equal_approx(float(_p.stamina), before_hard - 20.0))


func _s11() -> void:
	_fresh()
	var battle_root := Node2D.new()
	battle_root.name = "Battle"
	root.add_child(battle_root)
	var packed: PackedScene = load("res://scenes/player.tscn")
	var battle_player: Node = packed.instantiate()
	battle_root.add_child(battle_player)
	await physics_frame
	await physics_frame
	battle_player.reset_stamina()
	battle_player.stamina = 35.0
	_gs.set("in_battle", true)
	_gs.set("stamina", -1.0)
	battle_player.call("_push_stamina_state")
	_check("S11 战斗中战斗玩家写入权威体力", is_equal_approx(float(_gs.get("stamina")), 35.0))
	_p.stamina = 90.0
	_p.call("_push_stamina_state")
	_check("S11 战斗中世界玩家不覆盖权威体力", is_equal_approx(float(_gs.get("stamina")), 35.0))
	_gs.set("in_battle", false)
	_p.stamina = 90.0
	_p.call("_push_stamina_state")
	_check("S11 脱战后世界玩家接管权威体力", is_equal_approx(float(_gs.get("stamina")), 90.0))
	battle_root.queue_free()
	battle_player.queue_free()


func _s12() -> void:
	_fresh()
	_gs.set("in_battle", false)
	_p.stamina = 0.0
	_p.call("_push_stamina_state")
	_check("S12 体力为 0 时权威值同步为 0", is_equal_approx(float(_gs.get("stamina")), 0.0))
	_p.reset_stamina()
	_check("S12 脱战复位后权威值为满", is_equal_approx(float(_gs.get("stamina")), 100.0))
