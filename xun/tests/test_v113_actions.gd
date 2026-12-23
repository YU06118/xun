## v1.13 动作特性回归测试（空中翻滚 / 通用格挡 / 跳跃离地 / InputMap 手柄补全）
## 运行：$G --headless --path <xun> --script res://tests/test_v113_actions.gd
## 数值来源：计划书 7.1 / 7.3 / 7.7 / 4.10 / 附录 E / 12.2 M0。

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


func _events(action: String) -> Array:
	return InputMap.action_get_events(action)


func _has_key(action: String, key: int) -> bool:
	for ev in _events(action):
		if ev is InputEventKey and ev.physical_keycode == key:
			return true
	return false


func _has_joy_button(action: String, btn: int) -> bool:
	for ev in _events(action):
		if ev is InputEventJoypadButton and ev.button_index == btn:
			return true
	return false


func _joy_button_indices(action: String) -> Array:
	var out: Array = []
	for ev in _events(action):
		if ev is InputEventJoypadButton:
			out.append(int(ev.button_index))
	return out


func _has_joy_axis(action: String, axis: int, axis_value: float) -> bool:
	for ev in _events(action):
		if ev is InputEventJoypadMotion and ev.axis == axis and is_equal_approx(float(ev.axis_value), axis_value):
			return true
	return false


func _wait_physics(seconds: float) -> void:
	var frames: int = maxi(1, int(ceil(seconds * 60.0)))
	for i in frames:
		await physics_frame


func _run() -> void:
	InputSetup.ensure_actions()

	# ———————————————— 1) InputMap 动作存在与键鼠/手柄双事件 ————————————————
	_check("block 动作已注册", InputMap.has_action("block"))
	_check("press_line 动作已注册", InputMap.has_action("press_line"))
	_check("ultimate 动作已注册", InputMap.has_action("ultimate"))
	_check("jump 动作已注册（7.1 未定键位，默认 K 可配置）", InputMap.has_action("jump"))
	_check("dodge 动作已注册", InputMap.has_action("dodge"))

	_check("block 键鼠 = 左 Shift", _has_key("block", KEY_SHIFT))
	_check("block 手柄 = LB", _has_joy_button("block", JOY_BUTTON_LEFT_SHOULDER))
	_check("press_line 键鼠 = C", _has_key("press_line", KEY_C))
	_check("press_line 手柄 = RT", _has_joy_axis("press_line", JOY_AXIS_TRIGGER_RIGHT, 1.0))
	_check("ultimate 键鼠 = X", _has_key("ultimate", KEY_X))
	_check("ultimate 手柄 = R3（右摇杆按下）", _has_joy_button("ultimate", JOY_BUTTON_RIGHT_STICK))
	_check("ultimate 手柄不再含 LB", not _joy_button_indices("ultimate").has(JOY_BUTTON_LEFT_SHOULDER))
	_check("dodge 键鼠 = 空格", _has_key("dodge", KEY_SPACE))
	_check("dodge 手柄 = B", _has_joy_button("dodge", JOY_BUTTON_B))
	_check("attack 手柄 = A", _has_joy_button("attack", JOY_BUTTON_A))
	_check("skill_1 手柄 = X", _has_joy_button("skill_1", JOY_BUTTON_X))
	_check("skill_2 手柄 = Y", _has_joy_button("skill_2", JOY_BUTTON_Y))
	_check("skill_3 手柄 = RB", _has_joy_button("skill_3", JOY_BUTTON_RIGHT_SHOULDER))
	_check("interact 手柄 = LT", _has_joy_axis("interact", JOY_AXIS_TRIGGER_LEFT, 1.0))
	_check("system_panel 手柄 = Back", _has_joy_button("system_panel", JOY_BUTTON_BACK))
	_check("map 手柄 = Start", _has_joy_button("map", JOY_BUTTON_START))
	_check("pause 手柄 = 菜单键", _has_joy_button("pause", JOY_BUTTON_GUIDE))

	# 幂等：重复注册不叠加事件
	var block_before: int = _events("block").size()
	InputSetup.ensure_actions()
	_check("InputSetup 重复调用不重复加事件", _events("block").size() == block_before)

	# ———————————————— 2) 玩家实例 ————————————————
	var packed: PackedScene = load("res://scenes/player.tscn")
	_check("player.tscn 可加载", packed != null)
	if packed == null:
		_finish()
		return
	_p = packed.instantiate()
	root.add_child(_p)
	await physics_frame
	await physics_frame

	_p.hp = _p.max_hp
	_p.mp = _p.max_mp
	_p._invincible_timer = 0.0
	_p._dodge_timer = 0.0
	_p._air_dodge_timer = 0.0
	_p._hit_stun = 0.0
	_p.super_armor_timer = 0.0

	# ———————————————— 3) 跳跃 / 离地高度 ————————————————
	_check("初始贴地", not _p.is_in_air() and is_equal_approx(_p.z_height, 0.0))
	var jump_ok: bool = _p.try_jump()
	_check("地面起跳成功", jump_ok)
	_check("起跳后 vz > 0 且离地", _p.vz > 0.0 and _p.is_in_air())
	_check("跳跃计数 = 1", _p._jumps_used == 1)
	var vz_after_up: float = _p.vz
	_p._integrate_vertical(0.1)
	_check("重力使 vz 下降", _p.vz < vz_after_up)

	# 二段跳：未解锁时第二次起跳失败；解锁后成功（钩子预留，糟魂酿获取途径未接入）
	_p.notify_grounded()
	_p.double_jump_unlocked = false
	_p.reset_stamina()
	_p.try_jump()
	_check("未解锁二段跳：空中不可第二次起跳", not _p.try_jump())
	_p.notify_grounded()
	_p.set_double_jump_unlocked(true)
	_p.reset_stamina()
	_p.try_jump()
	_check("解锁二段跳：空中可第二次起跳", _p.try_jump())
	_p.notify_grounded()

	# ———————————————— 4) 空中翻滚 ————————————————
	# 地面不能触发空中翻滚
	_check("地面不触发空中翻滚", not _p.try_air_dodge(Vector2.RIGHT))

	# 进入空中
	_p.reset_stamina()
	_p.try_jump()
	var vz_before: float = _p.vz
	var air_ok: bool = _p.try_air_dodge(Vector2.RIGHT)
	_check("空中可触发空中翻滚", air_ok)
	_check("空中翻滚进行中", _p.is_air_dodging())
	_check("方向取移动输入（右）", is_equal_approx(_p._air_dodge_dir.x, 1.0))
	_check("空中翻滚不改变垂直速度 vz", is_equal_approx(_p.vz, vz_before))
	_check("空中翻滚标记本轮已用", _p.air_dodge_used())
	_check("空中翻滚不耗法力", _p.mp == _p.max_mp)

	# 无输入方向沿面朝方向
	_p.notify_grounded()
	_p._facing = Vector2.UP
	_p.reset_stamina()
	_p.try_jump()
	_p.reset_stamina()
	_p.try_air_dodge(Vector2.ZERO)
	_check("无输入时沿面朝方向翻滚", is_equal_approx(_p._air_dodge_dir.y, -1.0))
	_p.notify_grounded()

	# 每轮离地仅 1 次
	_p.reset_stamina()
	_p.try_jump()
	_p.reset_stamina()
	_p.try_air_dodge(Vector2.RIGHT)
	_check("同一轮离地不可第二次空中翻滚", not _p.try_air_dodge(Vector2.RIGHT))

	# 二段跳不刷新空中翻滚次数
	_p.set_double_jump_unlocked(true)
	_p.reset_stamina()
	_p.try_jump()
	_check("二段跳不刷新空中翻滚次数", _p.air_dodge_used())

	# 落地 / 抓边 / 站台重置
	_p.notify_grounded()
	_check("落地后重置空中翻滚次数", not _p.air_dodge_used() and not _p.is_in_air())

	# 位移约一个身位（72px，容差 ±14px）
	_p.global_position = Vector2(300, 300)
	_p.reset_stamina()
	_p.try_jump()
	_p.reset_stamina()
	_p.try_air_dodge(Vector2.RIGHT)
	await _wait_physics(0.26)
	var dx: float = _p.global_position.x - 300.0
	_check("空中翻滚水平位移约一个身位（72px）", absf(dx - 72.0) <= 14.0)
	_p.notify_grounded()

	# 取消空中普攻后摇
	_p.reset_stamina()
	_p.try_jump()
	_p._attack_swing = 0.18
	_p.reset_stamina()
	_p.try_air_dodge(Vector2.RIGHT)
	_check("空中翻滚取消普攻后摇", is_equal_approx(_p._attack_swing, 0.0))
	_p.notify_grounded()

	# 硬直 / 眩晕 / 失魂拒绝
	_p.reset_stamina()
	_p.try_jump()
	_p._hit_stun = 0.20
	_check("受击硬直中不可空中翻滚", not _p.try_air_dodge(Vector2.RIGHT))
	_p._hit_stun = 0.0
	_p.notify_grounded()
	_p.reset_stamina()
	_p.try_jump()
	root.get_node("GameState").flags["stunned"] = true
	_check("眩晕中不可空中翻滚", not _p.try_air_dodge(Vector2.RIGHT))
	root.get_node("GameState").flags["stunned"] = false
	_p.notify_grounded()
	_p.reset_stamina()
	_p.try_jump()
	root.get_node("GameState").flags["soul_loss"] = true
	_check("失魂中不可空中翻滚", not _p.try_air_dodge(Vector2.RIGHT))
	root.get_node("GameState").flags["soul_loss"] = false
	_p.notify_grounded()

	# 难度无敌帧四档（7.7 表：0.40 / 0.30 / 0.22 / 0.16）
	_p.difficulty = "easy"
	_check("简单难度无敌帧 0.40s", is_equal_approx(_p.get_dodge_iframe(), 0.40))
	_p.difficulty = "normal"
	_check("普通难度无敌帧 0.30s", is_equal_approx(_p.get_dodge_iframe(), 0.30))
	_p.difficulty = "hard"
	_check("困难难度无敌帧 0.22s", is_equal_approx(_p.get_dodge_iframe(), 0.22))
	_p.difficulty = "hell"
	_check("地狱难度无敌帧 0.16s", is_equal_approx(_p.get_dodge_iframe(), 0.16))
	_p.difficulty = "normal"

	# 地面翻滚仍正常
	_check("地面翻滚可触发", _p.try_dodge(Vector2.RIGHT))
	_check("地面翻滚进行中", _p.is_dodging())

	# ———————————————— 5) 通用格挡 ————————————————
	_p.notify_grounded()
	_p._facing = Vector2.RIGHT
	_p._update_block_state(true)
	_check("地面按住格挡键进入格挡姿态", _p.is_block_active())
	_check("格挡期间判定接口为 true", _p.is_block_active())

	# 格挡期间禁普攻 / 闪避 / 技能
	_check("格挡期间不可普攻", not _p.try_attack())
	_check("格挡期间不可闪避", not _p.try_dodge(Vector2.RIGHT))

	# 正面普通攻击 −70%（承受 30%）
	var gs: Node = root.get_node("GameState")
	_p._update_block_state(false)
	var unblocked_loss: int = _deal_damage(100, Vector2(100, 0), {"kind": "normal"})
	_p._update_block_state(true)
	_p._block_raise_timer = 0.0  # 夹具：已持盾状态，走普通格挡（非抬盾瞬间精准格挡）
	var blocked_loss: int = _deal_damage(100, Vector2(100, 0), {"kind": "normal"})
	_check("正面普通攻击减伤约 70%（承受约 30%）", blocked_loss > 0 and blocked_loss <= int(ceil(unblocked_loss * 0.34)))
	_check("挡下后触发 0.05s 顿帧钩子", is_equal_approx(_p._block_hitstop_timer, 0.05))

	# 背击不格挡
	_p._update_block_state(true)
	var back_loss: int = _deal_damage(100, Vector2(-100, 0), {"kind": "normal"})
	_check("背击不减伤", back_loss >= int(floor(unblocked_loss * 0.96)))

	# 规则报应 / DoT / Boss 红光 / unblockable 标记无效
	_p._update_block_state(true)
	var rule_loss: int = _deal_damage(100, Vector2(100, 0), {"kind": "rule_punish"})
	_check("规则报应不可格挡", rule_loss >= int(floor(unblocked_loss * 0.96)))
	_p._update_block_state(true)
	var dot_loss: int = _deal_damage(100, Vector2(100, 0), {"kind": "dot"})
	_check("持续伤害不可格挡", dot_loss >= int(floor(unblocked_loss * 0.96)))
	_p._update_block_state(true)
	var red_loss: int = _deal_damage(100, Vector2(100, 0), {"kind": "red"})
	_check("Boss 红光攻击不可格挡", red_loss >= int(floor(unblocked_loss * 0.96)))
	_p._update_block_state(true)
	var nb_loss: int = _deal_damage(100, Vector2(100, 0), {"unblockable": true})
	_check("unblockable 标记不可格挡", nb_loss >= int(floor(unblocked_loss * 0.96)))

	# 松开收招
	_p._update_block_state(false)
	_check("松开格挡键收招", not _p.is_block_active())

	# 空中 / 跳跃中不可格挡
	_p.reset_stamina()
	_p.try_jump()
	_p._update_block_state(true)
	_check("空中不可格挡", not _p.is_block_active())
	_p.notify_grounded()

	# 格挡不耗资源
	_check("格挡不耗法力", _p.mp == _p.max_mp)

	# 移速 −45% 常量
	_check("格挡移速系数 0.55（−45%）", is_equal_approx(_p.BLOCK_SPEED_MULT, 0.55))
	_check("格挡正面减伤系数 0.30（−70%）", is_equal_approx(_p.BLOCK_DAMAGE_TAKEN, 0.30))

	# 格挡面向最近敌人
	var dummy := Node2D.new()
	dummy.add_to_group("enemy")
	dummy.global_position = Vector2(80, 0)
	root.add_child(dummy)
	_p.global_position = Vector2(0, 0)
	_p._facing = Vector2.DOWN
	_p._update_block_state(true)
	_check("格挡时面向最近敌人", _p._facing.x > 0.5)
	_p._update_block_state(false)
	root.remove_child(dummy)
	dummy.queue_free()

	# ———————————————— 5) v1.15 朝向跟随 WASD 方向（不再跟随鼠标指针） ————————————————
	_p.input_enabled = true
	_p._facing = Vector2.DOWN
	_p._hit_stun = 0.0
	_p._attack_swing = 0.0
	_p._attack_cooldown = 0.0
	_p.is_blocking = false
	Input.action_press("move_left")
	await _wait_physics(0.1)
	_check("按住 A（move_left）时朝向为左", _p._facing.x < -0.9)
	Input.action_release("move_left")
	Input.action_press("move_up")
	await _wait_physics(0.1)
	_check("按住 W（move_up）时朝向为上", _p._facing.y < -0.9)
	Input.action_release("move_up")
	await _wait_physics(0.1)
	_check("松开方向键后保持最后朝向（不回到鼠标）", _p._facing.y < -0.9)
	# 普攻方向跟随 WASD 输入
	var captured_dirs: Array = []
	var capture_cb := func(_origin: Vector2, direction: Vector2, _damage: int, _reach: float) -> void:
		captured_dirs.append(direction)
	_p.attack_requested.connect(capture_cb)
	Input.action_press("move_right")
	_p._attack_cooldown = 0.0
	var attacked: bool = _p.try_attack()
	Input.action_release("move_right")
	_p.attack_requested.disconnect(capture_cb)
	_check("普攻方向跟随 WASD（右）", attacked and captured_dirs.size() == 1 and (captured_dirs[0] as Vector2).x > 0.9)

	root.remove_child(_p)
	_p.queue_free()
	_finish()


## 结算一次伤害，返回实际扣血量；source_pos 为相对玩家的方向偏移，每次前清无敌/硬直干扰。
func _deal_damage(amount: int, source_pos: Vector2, source: Dictionary) -> int:
	_p._invincible_timer = 0.0
	_p._dodge_timer = 0.0
	_p._air_dodge_timer = 0.0
	_p._hit_stun = 0.0
	_p.hp = _p.max_hp
	var before: int = _p.hp
	var abs_pos: Vector2 = _p.global_position + source_pos
	_p.take_damage(amount, abs_pos, source)
	var loss: int = before - _p.hp
	# 用例隔离：未格挡命中会留下受击硬直（期间不可再进格挡），测完即清，避免污染下一条格挡断言
	_p._hit_stun = 0.0
	_p._invincible_timer = 0.0
	return loss
