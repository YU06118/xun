## v1.14 战斗规则回归测试（格挡值 / 破防喘气 / 霸体减伤取最高 / 受击硬直 0.45 / 难度受击保护）
## 运行：$G --headless --path <xun> --script res://tests/test_v114_combat_rules.gd
## 数值来源：计划书 7.3 / 7.6 / 7.7 / 附录 E，交接说明 v1.14 第 5 节验收清单。

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _p: Node = null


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


## 用例隔离：清空无敌 / 硬直 / 翻滚 / 格挡 / 喘气 / 霸体 / 血量与控制标记。
func _reset_case() -> void:
	_p.hp = _p.max_hp
	_p.mp = _p.max_mp
	_p._invincible_timer = 0.0
	_p._dodge_timer = 0.0
	_p._air_dodge_timer = 0.0
	_p._hit_stun = 0.0
	_p._hit_flash = 0.0
	_p._knockback_velocity = Vector2.ZERO
	_p.is_blocking = false
	_p._block_raise_timer = 0.0
	_p.block_stacks = 0
	_p.guard_break_timer = 0.0
	_p._block_gain_windows.clear()
	_p._block_stop_timer = 0.0
	_p._block_decay_accum = 0.0
	_p._guard_break_fx_timer = 0.0
	_p.super_armor_timer = 0.0
	_p._armor_dr_taken = 1.0
	_p.difficulty = "normal"
	var gs: Node = root.get_node("GameState")
	if gs != null:
		gs.flags["stunned"] = false
		gs.flags["soul_loss"] = false


## 结算一次伤害，返回实际扣血量；source_pos 为相对玩家的方向偏移。
## 进入前清状态，结算后保留受击结果（硬直 / 无敌帧）供断言读取。
func _deal(amount: int, source_pos: Vector2, source: Dictionary) -> int:
	_p._invincible_timer = 0.0
	_p._dodge_timer = 0.0
	_p._air_dodge_timer = 0.0
	_p._hit_stun = 0.0
	_p.hp = _p.max_hp
	var before: int = _p.hp
	var abs_pos: Vector2 = _p.global_position + source_pos
	_p.take_damage(amount, abs_pos, source)
	return before - _p.hp


func _run() -> void:
	InputSetup.ensure_actions()
	var packed: PackedScene = load("res://scenes/player.tscn")
	_check("player.tscn 可加载", packed != null)
	if packed == null:
		_finish()
		return
	_p = packed.instantiate()
	root.add_child(_p)
	await physics_frame
	await physics_frame
	_reset_case()

	# ———————————————— 1) 格挡值与破防喘气 ————————————————
	_check("初始格挡值 0 格", _p.block_stacks == 0)
	_check("初始不在破防喘气", not _p.is_guard_break())

	# 正面普通攻击格挡成功 +1 格
	_p._facing = Vector2.RIGHT
	_p._update_block_state(true)
	_p._block_raise_timer = 0.0  # 夹具：已持盾状态，走普通格挡（非抬盾瞬间的精准格挡）
	var baseline: int = _deal(100, Vector2(100, 0), {"kind": "normal", "move_id": "slash_1"})
	_check("正面格挡成功登记 1 格", _p.block_stacks == 1)
	_check("正面格挡承受约 30% 伤害", baseline > 0 and baseline <= int(ceil(100.0 * 0.34)))

	# 同一招式多段 0.5 秒窗口内只计 1 次：紧接着第二段不计数
	var second: int = _deal(100, Vector2(100, 0), {"kind": "normal", "move_id": "slash_1"})
	_check("同招 0.5 秒内第二段格挡不叠加格挡值", _p.block_stacks == 1)
	# 不同招式在 0.5 秒内互不吞格
	var other: int = _deal(100, Vector2(100, 0), {"kind": "normal", "move_id": "thrust_2"})
	_check("同 0.5 秒内不同招式各计 1 格", _p.block_stacks == 2)
	_deal(100, Vector2(100, 0), {"kind": "normal", "move_id": "thrust_2"})
	_check("不同招式自身多段仍只计 1 次", _p.block_stacks == 2)
	# 0.5 秒窗口结束后同一招式再挡：计 1 次
	_p._tick_timers(0.5)
	var third: int = _deal(100, Vector2(100, 0), {"kind": "normal", "move_id": "slash_1"})
	_check("窗口结束后同招格挡再计 1 格", _p.block_stacks == 3)
	_check("格挡仍承受约 30%", other > 0 and third > 0 and third <= int(ceil(100.0 * 0.34)))

	# 累积到 5 格 → 立即进入 2.5 秒破防喘气
	_reset_case()
	_p._facing = Vector2.RIGHT
	_p._update_block_state(true)
	_p._block_raise_timer = 0.0  # 夹具：已持盾状态，走普通格挡
	for i in 5:
		_deal(100, Vector2(100, 0), {"kind": "normal", "move_id": "combo_%d" % i})
	_check("满 5 格触发破防喘气", _p.block_stacks == 5 and _p.is_guard_break())
	_check("破防喘气时长 ≈2.5 秒", is_equal_approx(_p.guard_break_timer, 2.5))

	# 喘气期间动作全禁：移动外的主动入口逐个拒绝
	_check("喘气中不可普攻", not _p.try_attack())
	_check("喘气中不可地面翻滚", not _p.try_dodge(Vector2.RIGHT))
	_check("喘气中不可跳跃", not _p.try_jump())
	_check("喘气中不可进入格挡", not _p.can_block())
	_check("喘气中不可放技能", not _p.can_use_skill())
	_check("喘气中不可用快捷栏", not _p.can_use_quick_slot())
	_p.try_jump()
	_check("喘气中不可空中翻滚", not _p.try_air_dodge(Vector2.RIGHT))

	# 喘气期间受击不刷新受击硬直
	_p._hit_stun = 0.0
	_deal(100, Vector2(100, 0), {"kind": "normal"})
	_check("喘气中受击不刷新受击硬直", _p._hit_stun <= 0.0)

	# 喘气结束：清空格挡值，回到可操作
	_p._tick_timers(2.5)
	_check("喘气结束清空格挡值", _p.block_stacks == 0)
	_check("喘气结束解除状态", not _p.is_guard_break())
	_check("喘气结束可普攻", _p.try_attack())

	# 停止格挡 4 秒后每 1 秒 −1 格，直到 0
	_reset_case()
	_p.block_stacks = 3
	_p.is_blocking = false
	_p._tick_timers(3.99)
	_check("停止格挡 4 秒内不衰减", _p.block_stacks == 3)
	_p._tick_timers(1.0)
	_check("4 秒后每 1 秒 −1 格（3→2）", _p.block_stacks == 2)
	_p._tick_timers(1.0)
	_check("再 1 秒 −1 格（2→1）", _p.block_stacks == 1)
	_p._tick_timers(1.0)
	_check("衰减到 0 为止", _p.block_stacks == 0)

	# 格挡成功不触发受击硬直 / 无敌帧 / 击退
	_reset_case()
	_p._facing = Vector2.RIGHT
	_p._update_block_state(true)
	_p._block_raise_timer = 0.0
	_deal(100, Vector2(100, 0), {"kind": "normal"})
	_check("格挡成功不触发受击硬直", _p._hit_stun <= 0.0)
	_check("格挡成功不给受击无敌帧", _p._invincible_timer <= 0.0)
	_check("格挡成功无击退位移", _p._knockback_velocity.length() <= 0.0)

	# ———————————————— 2) 霸体：免控 + 减伤 30%，取最高不叠加 ————————————————
	_reset_case()
	_p.apply_super_armor(3.0, _p.SUPER_ARMOR_DAMAGE_TAKEN)
	_check("霸体状态可读", _p.is_super_armor())
	var armor_loss: int = _deal(100, Vector2(100, 0), {"kind": "normal"})
	_check("霸体受伤 ×0.70（减伤 30%）", armor_loss > 0 and armor_loss <= int(ceil(100.0 * 0.74)))
	_check("霸体免疫受击硬直", _p._hit_stun <= 0.0)
	_check("霸体免疫击退", _p._knockback_velocity.length() <= 0.0)

	# 更高减伤取最高值，不叠乘：0.70 与 0.20 同时存在 → 受伤 0.20
	_reset_case()
	_p.apply_super_armor(3.0, 0.70)
	_p.apply_super_armor(5.0, 0.20)
	_check("多来源减伤取最高（受伤 0.20，不叠乘）", is_equal_approx(_p.get_incoming_damage_multiplier(), 0.20))
	var high_loss: int = _deal(100, Vector2(100, 0), {"kind": "normal"})
	_check("金刚不坏 80% 减伤按受伤 ×0.20 结算", high_loss > 0 and high_loss <= int(ceil(100.0 * 0.24)))

	# 霸体不防规则报应：报应全额，不吃霸体减伤
	_reset_case()
	_p.apply_super_armor(3.0, 0.70)
	var punish_loss: int = _deal(100, Vector2(100, 0), {"kind": "rule_punish"})
	_check("规则报应穿透霸体减伤", punish_loss >= int(floor(100.0 * 0.96)))

	# 霸体不免疫失魂 / 眩晕标记（标记由对应状态机置位，霸体不清空）
	_reset_case()
	_p.apply_super_armor(3.0, 0.70)
	root.get_node("GameState").flags["soul_loss"] = true
	root.get_node("GameState").flags["stunned"] = true
	_deal(100, Vector2(100, 0), {"kind": "normal"})
	_check("霸体不清空失魂标记", bool(root.get_node("GameState").flags.get("soul_loss", false)))
	_check("霸体不清空眩晕标记", bool(root.get_node("GameState").flags.get("stunned", false)))
	root.get_node("GameState").flags["soul_loss"] = false
	root.get_node("GameState").flags["stunned"] = false

	# 霸体不免疫破防喘气：满 5 格照样进喘气
	_reset_case()
	_p.apply_super_armor(3.0, 0.70)
	_p._facing = Vector2.RIGHT
	_p._update_block_state(true)
	_p._block_raise_timer = 0.0  # 夹具：已持盾状态，走普通格挡
	for i in 5:
		_deal(100, Vector2(100, 0), {"kind": "normal", "move_id": "armored_%d" % i})
	_check("霸体期间满格挡值仍破防喘气", _p.is_guard_break())

	# 技能霸体映射表：金刚不坏 5 秒 / 受伤 0.20；金钟 3 秒 / 受伤 0.70
	var Bm := load("res://scripts/battle/battle_manager.gd")
	_check("金刚不坏霸体 5 秒", is_equal_approx(float(Bm.SKILL_ARMOR_BUFFS["tx_u1"]["duration"]), 5.0))
	_check("金刚不坏受伤系数 0.20（减伤 80%）", is_equal_approx(float(Bm.SKILL_ARMOR_BUFFS["tx_u1"]["dr_taken"]), 0.20))
	_check("金钟霸体 3 秒", is_equal_approx(float(Bm.SKILL_ARMOR_BUFFS["tixiu_a9"]["duration"]), 3.0))
	_check("金钟受伤系数 0.70（默认减伤 30%）", is_equal_approx(float(Bm.SKILL_ARMOR_BUFFS["tixiu_a9"]["dr_taken"]), 0.70))

	# ———————————————— 3) 受击硬直 0.45 秒与动作闸门 ————————————————
	_check("受击硬直常量 0.45 秒", is_equal_approx(_p.HIT_STUN_TIME, 0.45))
	_reset_case()
	_deal(100, Vector2(100, 0), {"kind": "normal"})
	_check("普通受击进入 0.45 秒硬直", is_equal_approx(_p._hit_stun, 0.45))
	_check("硬直中不可普攻", not _p.try_attack())
	_check("硬直中不可地面翻滚", not _p.try_dodge(Vector2.RIGHT))
	_check("硬直中不可跳跃", not _p.try_jump())
	_check("硬直中不可进入格挡", not _p.can_block())
	_check("硬直中不可放技能", not _p.can_use_skill())
	_check("硬直中不可用快捷栏", not _p.can_use_quick_slot())
	# 空中硬直：先起跳再挂硬直，验证空中翻滚被控制锁拒绝
	_reset_case()
	_p.try_jump()
	_p._hit_stun = 0.45
	_check("硬直中（空中）不可空中翻滚", not _p.try_air_dodge(Vector2.RIGHT))
	_p.notify_grounded()

	# 受击保护仅简单难度：普通 / 困难 / 地狱受击后不给无敌帧
	_reset_case()
	_p.difficulty = "normal"
	_deal(100, Vector2(100, 0), {"kind": "normal"})
	_check("普通难度受击后无无敌帧", _p._invincible_timer <= 0.0)
	_reset_case()
	_p.difficulty = "hard"
	_deal(100, Vector2(100, 0), {"kind": "normal"})
	_check("困难难度受击后无无敌帧", _p._invincible_timer <= 0.0)
	_reset_case()
	_p.difficulty = "hell"
	_deal(100, Vector2(100, 0), {"kind": "normal"})
	_check("地狱难度受击后无无敌帧", _p._invincible_timer <= 0.0)
	# 简单难度保留受击保护
	_reset_case()
	_p.difficulty = "easy"
	_deal(100, Vector2(100, 0), {"kind": "normal"})
	_check("简单难度受击后有无敌帧", _p._invincible_timer > 0.0)

	# 眩晕 / 失魂标记同样锁住空中翻滚
	_reset_case()
	_p.try_jump()
	root.get_node("GameState").flags["stunned"] = true
	_check("眩晕中不可空中翻滚", not _p.try_air_dodge(Vector2.RIGHT))
	root.get_node("GameState").flags["stunned"] = false
	root.get_node("GameState").flags["soul_loss"] = true
	_check("失魂中不可空中翻滚", not _p.try_air_dodge(Vector2.RIGHT))
	root.get_node("GameState").flags["soul_loss"] = false
	_p.notify_grounded()

	# 难度无敌帧四档保持不变（7.7 表）
	_p.difficulty = "easy"
	_check("简单难度翻滚无敌帧 0.40", is_equal_approx(_p.get_dodge_iframe(), 0.40))
	_p.difficulty = "normal"
	_check("普通难度翻滚无敌帧 0.30", is_equal_approx(_p.get_dodge_iframe(), 0.30))
	_p.difficulty = "hard"
	_check("困难难度翻滚无敌帧 0.22", is_equal_approx(_p.get_dodge_iframe(), 0.22))
	_p.difficulty = "hell"
	_check("地狱难度翻滚无敌帧 0.16", is_equal_approx(_p.get_dodge_iframe(), 0.16))

	# 难度接 GameState.settings：动态读取，旧档缺字段回落普通
	var gs: Node = root.get_node("GameState")
	_reset_case()
	_p._difficulty_override = ""
	gs.set_difficulty("easy")
	_check("GameState 难度被玩家动态读取（简单）", _p.difficulty == "easy" and is_equal_approx(_p.get_dodge_iframe(), 0.40))
	_deal(100, Vector2(100, 0), {"kind": "normal", "move_id": "diff_easy"})
	_check("GameState 简单难度受击保护真实生效", _p._invincible_timer > 0.0)
	_reset_case()
	_p._difficulty_override = ""
	gs.set_difficulty("normal")
	_deal(100, Vector2(100, 0), {"kind": "normal", "move_id": "diff_normal"})
	_check("GameState 普通难度受击无保护", _p._invincible_timer <= 0.0)
	gs.set_difficulty("bogus")
	_check("非法难度回落普通", gs.get_difficulty() == "normal")
	_check("玩家读取回落后的普通难度", _p.difficulty == "normal" and is_equal_approx(_p.get_dodge_iframe(), 0.30))
	gs.set_difficulty("normal")

	root.remove_child(_p)
	_p.queue_free()
	_finish()
