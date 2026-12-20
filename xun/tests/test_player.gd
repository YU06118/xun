extends SceneTree
## 玩家模块最小测试（契约 4.1）。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <xun> --script res://tests/test_player.gd
## 说明：--script 主脚本在 autoload 全局名注册之前编译，主脚本内不直接写 GameState 标识符，
## 统一经 root.get_node("GameState") 访问；玩家脚本经 player.tscn 动态加载（此时 autoload 已就绪）。
## 逐项验证：场景结构 / 输入开关与移动 / 翻滚无敌与冷却 / 普攻信号与冷却 / 受击击退 /
## 回血回蓝 / 死亡 / reset_state / hero_profile_changed 同步。

var _fails: Array = []
var _passes := 0
var _gs: Node = null


func _check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
	else:
		_fails.append(label)
		print("[FAIL] ", label)


func _wait_physics(seconds: float) -> void:
	var frames: int = maxi(1, int(ceil(seconds * 60.0)))
	for i in frames:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_gs = root.get_node_or_null("GameState")
	_check(_gs != null, "autoload GameState 可用")
	if _gs == null:
		_finish()
		return

	# —— 1) 场景结构 ——
	var packed: PackedScene = load("res://scenes/player.tscn")
	_check(packed != null, "player.tscn 可加载")
	if packed == null:
		_finish()
		return
	var p: Variant = packed.instantiate()
	_check(p != null and p is CharacterBody2D, "player.tscn 实例为 CharacterBody2D")
	if p == null:
		_finish()
		return
	root.add_child(p)
	await physics_frame
	await physics_frame
	var cam: Node = p.get_node_or_null("Camera")
	_check(cam != null and cam is Camera2D, "存在 Camera2D 子节点 Camera")
	if cam is Camera2D:
		_check(is_equal_approx((cam as Camera2D).zoom.x, 3.0), "Camera zoom = 3")
		_check((cam as Camera2D).position_smoothing_enabled, "Camera 平滑开启")
	_check(p.get_node_or_null("CollisionShape2D") is CollisionShape2D, "存在 CollisionShape2D")

	# —— 2) GameState 同步 ——
	_gs.reset()
	p.sync_from_game_state()
	_check(p.max_hp == int(_gs.hero["max_hp"]) and p.hp == int(_gs.hero["hp"]), "初始 HP 读自 GameState.hero")
	_check(p.max_mp == int(_gs.hero["max_mp"]) and p.mp == int(_gs.hero["mp"]), "初始 MP 读自 GameState.hero")
	_check(p.attack_power == int(_gs.hero["attack"]), "攻击力读自 GameState.hero")
	_check(is_equal_approx(float(p.move_speed), float(_gs.hero["speed"])), "速度读自 GameState.hero")

	# —— 3) 输入开关与移动 ——
	p.global_position = Vector2(200, 200)
	p.velocity = Vector2.ZERO
	p.set_input_enabled(false)
	Input.action_press("move_down")
	await _wait_physics(0.2)
	_check(p.global_position.distance_to(Vector2(200, 200)) < 1.0, "input_enabled=false 时不移动")
	Input.action_release("move_down")
	p.set_input_enabled(true)
	var before: Vector2 = p.global_position
	Input.action_press("move_down")
	await _wait_physics(0.2)
	Input.action_release("move_down")
	_check(p.global_position.y > before.y + 10.0, "WASD 输入可移动（move_down）")

	# —— 4) 普攻：信号 + 0.35s 冷却 ——
	var attacks: Array = []
	p.attack_requested.connect(func(origin: Vector2, direction: Vector2, damage: int, reach: float) -> void:
		attacks.append({"origin": origin, "direction": direction, "damage": damage, "reach": reach}))
	p._attack_cooldown = 0.0
	var ok1: bool = p.try_attack()
	_check(ok1 and attacks.size() == 1, "普攻发出 attack_requested")
	if attacks.size() == 1:
		var a: Dictionary = attacks[0]
		_check(int(a["damage"]) == p.attack_power, "attack_requested damage = 攻击力")
		_check(is_equal_approx(float(a["reach"]), 90.0), "attack_requested reach = 90")
		_check((a["direction"] as Vector2).is_normalized(), "攻击方向已归一化")
		_check((a["origin"] as Vector2).distance_to(p.global_position) < 1.0, "攻击原点 = 玩家位置")
	var ok2: bool = p.try_attack()
	_check(not ok2 and attacks.size() == 1, "普攻冷却中不可再出手")
	await _wait_physics(0.40)
	_check(p.try_attack(), "0.35s 冷却后可再次普攻")
	attacks.clear()

	# —— 5) 翻滚：0.22s 无敌 + 0.7s 冷却 ——
	p.global_position = Vector2(400, 400)
	p.velocity = Vector2.ZERO
	p._attack_cooldown = 0.0
	p._dodge_cooldown = 0.0
	p._invincible_timer = 0.0
	p._hit_stun = 0.0
	p.hp = p.max_hp
	_gs.hero["hp"] = p.hp
	var hp_before: int = p.hp
	var dodge_ok: bool = p.try_dodge(Vector2.RIGHT)
	_check(dodge_ok and p.is_dodging(), "翻滚成功进入无敌")
	_check(not p.try_dodge(Vector2.RIGHT), "翻滚中不可再次翻滚")
	p.take_damage(100, p.global_position + Vector2(-10, 0))
	_check(p.hp == hp_before, "翻滚无敌帧内免疫伤害")
	var pos_before_dodge: Vector2 = p.global_position
	await _wait_physics(0.26)
	_check(p.global_position.x > pos_before_dodge.x + 40.0, "翻滚产生位移（0.22s）")
	_check(not p.is_dodging(), "0.22s 后翻滚结束")
	_check(not p.try_dodge(Vector2.RIGHT), "0.7s 冷却内不可再翻滚")

	# 翻滚结束后无敌消失，可受击
	var pos_a: Vector2 = p.global_position
	p.take_damage(100, p.global_position + Vector2(-10, 0))
	_check(p.hp == hp_before - 100, "受击扣血")
	_check(int(_gs.hero["hp"]) == p.hp, "受击后同步 GameState.hero.hp")
	await _wait_physics(0.12)
	_check(p.global_position.x > pos_a.x + 5.0, "受击产生击退位移（远离来源）")
	p.take_damage(100, p.global_position + Vector2(-10, 0))
	_check(p.hp == hp_before - 100, "受击保护期内免疫连续伤害")
	await _wait_physics(0.36)
	_check(p.try_dodge(Vector2.LEFT), "0.7s 冷却后可再次翻滚")
	await _wait_physics(0.26)

	# —— 6) 回血 / 回蓝 / 消耗 / 回满 ——
	var hp_mid: int = p.hp
	p.heal(30)
	_check(p.hp == min(hp_mid + 30, p.max_hp), "heal 回血")
	p.heal(99999)
	_check(p.hp == p.max_hp and int(_gs.hero["hp"]) == p.max_hp, "heal 不超上限并同步")
	p.mp = 10
	p.restore_mp(50)
	_check(p.mp == 60 and int(_gs.hero["mp"]) == 60, "restore_mp 回蓝并同步")
	_check(not p.use_mp(1000), "MP 不足时 use_mp 返回 false")
	_check(p.mp == 60, "MP 不足时不扣法力")
	_check(p.use_mp(20) and p.mp == 40 and int(_gs.hero["mp"]) == 40, "use_mp 扣蓝并同步")
	p.hp = 1
	p.refill()
	_check(p.hp == p.max_hp and p.mp == p.max_mp, "refill 回满")
	_check(int(_gs.hero["hp"]) == p.max_hp and int(_gs.hero["mp"]) == p.max_mp, "refill 同步 GameState")

	# —— 7) 死亡 → died + deaths+1 → reset_state ——
	var deaths_before: int = int(_gs.stats.get("deaths", 0))
	var died_count: Array = [0]
	p.died.connect(func() -> void: died_count[0] += 1)
	p._invincible_timer = 0.0
	p._dodge_timer = 0.0
	p._hit_stun = 0.0
	p.hp = 10
	_gs.hero["hp"] = 10
	p.take_damage(50, p.global_position + Vector2(-10, 0))
	_check(p.hp == 0 and p.is_dead(), "HP 归零进入死亡")
	_check(died_count[0] == 1, "死亡发 died 信号一次")
	_check(int(_gs.stats.get("deaths", 0)) == deaths_before + 1, "死亡使 GameState.stats.deaths +1")
	_check(int(_gs.hero["hp"]) == 0, "死亡写入 GameState.hero.hp = 0")
	_check(not p.try_attack(), "死亡后不可普攻")
	_check(not p.try_dodge(Vector2.RIGHT), "死亡后不可翻滚")
	p.take_damage(50, Vector2.ZERO)
	_check(died_count[0] == 1, "死亡后不再重复发 died")
	p.reset_state(Vector2(700, 1100))
	_check(p.global_position == Vector2(700, 1100) and not p.is_dead(), "reset_state 复位位置与存活")
	_check(p.hp == p.max_hp and int(_gs.hero["hp"]) == p.max_hp, "reset_state 死亡后恢复满血并同步")
	_check(p.input_enabled, "reset_state 恢复输入")

	# —— 8) 读档/升级同步（hero_profile_changed）——
	_gs.hero["max_hp"] = 1200
	_gs.hero["hp"] = 700
	_gs.hero["max_mp"] = 140
	_gs.hero["mp"] = 40
	_gs.hero["attack"] = 135
	_gs.hero_profile_changed.emit()
	_check(p.max_hp == 1200 and p.hp == 700, "hero_profile_changed 同步 HP")
	_check(p.max_mp == 140 and p.mp == 40, "hero_profile_changed 同步 MP")
	_check(p.attack_power == 135, "hero_profile_changed 同步攻击")

	# 清理
	root.remove_child(p)
	p.queue_free()
	_gs.reset()
	_finish()


func _finish() -> void:
	print("[test_player] passed=%d failed=%d" % [_passes, _fails.size()])
	if _fails.is_empty():
		print("[test_player] ALL PASS")
		quit(0)
	else:
		print("[test_player] FAILURES: ", _fails)
		quit(1)
