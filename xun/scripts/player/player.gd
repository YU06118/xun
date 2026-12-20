class_name PlayerCharacter
extends CharacterBody2D
## 《醺》玩家角色（契约 4.1）
## 俯视角移动：WASD 走位、空格翻滚（0.22s 位移 + 无敌帧，冷却 0.7s）、
## 鼠标左键普攻（0.35s 冷却，朝鼠标方向发 attack_requested）。
## 带 Camera 子节点与纯程序化像素人物绘制（暗色旧袍 + 酒葫芦），不依赖外部素材。

signal health_changed(hp: int, max_hp: int)
signal mana_changed(mp: int, max_mp: int)
signal died
signal attack_requested(origin: Vector2, direction: Vector2, damage: int, reach: float)

# —— 手感数值（契约 4.1 / 计划书 7.3）——
const DODGE_DURATION := 0.22
const DODGE_COOLDOWN := 0.7
const DODGE_SPEED := 560.0
const ATTACK_COOLDOWN := 0.35
const ATTACK_REACH := 90.0
const ATTACK_SWING_TIME := 0.18
const HIT_INVINCIBLE_TIME := 0.35
const HIT_FLASH_TIME := 0.16
const HIT_STUN_TIME := 0.20  # 受击硬直约 0.2 秒（计划书 7.3）
const KNOCKBACK_SPEED := 300.0
const DEFAULT_SPEED := 220.0

# —— 外部可读状态 ——
var input_enabled: bool = true
var hp: int = 1000
var max_hp: int = 1000
var mp: int = 120
var max_mp: int = 120
var attack_power: int = 120
var move_speed: float = DEFAULT_SPEED

# —— 内部状态 ——
var _dead := false
var _dodge_timer := 0.0
var _dodge_cooldown := 0.0
var _dodge_dir := Vector2.ZERO
var _invincible_timer := 0.0
var _attack_cooldown := 0.0
var _attack_swing := 0.0
var _attack_dir := Vector2.DOWN
var _hit_flash := 0.0
var _hit_stun := 0.0
var _knockback_velocity := Vector2.ZERO
var _facing := Vector2.DOWN
var _anim_time := 0.0
var _moving := false
var _trail: Array = []  # 闪避拖影 [{pos: Vector2, life: float}]
var _warned_missing := false


## 兜底键位注册（与 InputSetup 一致；仅在动作缺失时补上，不覆盖已有映射）
func _ensure_input_actions() -> void:
	var key_actions: Dictionary = {
		"move_up": KEY_W, "move_down": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
		"dodge": KEY_SPACE,
	}
	for action_name in key_actions.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			var ev := InputEventKey.new()
			ev.physical_keycode = key_actions[action_name]
			InputMap.action_add_event(action_name, ev)
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
	if InputMap.action_get_events("attack").is_empty():
		var mouse_ev := InputEventMouseButton.new()
		mouse_ev.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", mouse_ev)


func _ready() -> void:
	# 输入动作由 InputSetup 在代码中注册；若 Main 尚未调用则此处兜底，避免无按键映射
	_ensure_input_actions()
	_load_from_hero()
	if not GameState.hero_profile_changed.is_connected(_on_hero_profile_changed):
		GameState.hero_profile_changed.connect(_on_hero_profile_changed)
	queue_redraw()


func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	if _dead:
		velocity = Vector2.ZERO
		_moving = false
		queue_redraw()
		return

	# —— 读取输入（禁用输入时只保留翻滚收尾与物理/受击）——
	var input_dir := Vector2.ZERO
	if input_enabled:
		input_dir = Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
		)
		if _attack_cooldown <= 0.0 and Input.is_action_just_pressed("attack"):
			try_attack()
		if _dodge_cooldown <= 0.0 and _dodge_timer <= 0.0 and Input.is_action_just_pressed("dodge"):
			var dd: Vector2 = input_dir.normalized() if input_dir.length() > 0.01 else _facing
			try_dodge(dd)

	# —— 位移：受击硬直 > 翻滚 > 常规移动 ——
	if _hit_stun > 0.0:
		velocity = _knockback_velocity
		_moving = false
	elif _dodge_timer > 0.0:
		velocity = _dodge_dir * DODGE_SPEED
		_moving = false
		# 记录拖影
		if _trail.is_empty() or global_position.distance_to(_trail[_trail.size() - 1]["pos"]) > 7.0:
			_trail.append({"pos": global_position, "life": DODGE_DURATION})
	elif input_dir.length() > 0.01:
		var dir: Vector2 = input_dir.normalized()
		velocity = dir * move_speed
		_facing = dir
		_moving = true
	else:
		velocity = Vector2.ZERO
		_moving = false

	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_SPEED * 5.0 * delta)
	move_and_slide()

	# 非攻击挥砍时，朝向跟随鼠标（俯视角 360° 瞄准，绘制用四向）
	if input_enabled and _attack_swing <= 0.0 and _hit_stun <= 0.0:
		var mouse_dir: Vector2 = get_global_mouse_position() - global_position
		if mouse_dir.length() > 4.0:
			_facing = mouse_dir
	queue_redraw()


func _tick_timers(delta: float) -> void:
	_anim_time += delta
	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - delta)
	if _dodge_cooldown > 0.0:
		_dodge_cooldown = maxf(0.0, _dodge_cooldown - delta)
	if _invincible_timer > 0.0:
		_invincible_timer = maxf(0.0, _invincible_timer - delta)
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _attack_swing > 0.0:
		_attack_swing = maxf(0.0, _attack_swing - delta)
	if _hit_stun > 0.0:
		_hit_stun = maxf(0.0, _hit_stun - delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	# 受击泛红
	if _hit_flash > 0.0:
		var k: float = clampf(_hit_flash / HIT_FLASH_TIME, 0.0, 1.0)
		self_modulate = Color(1, 1, 1).lerp(Color(1.0, 0.38, 0.32), k)
	elif self_modulate != Color.WHITE:
		self_modulate = Color.WHITE
	# 闪避拖影寿命
	for i in range(_trail.size() - 1, -1, -1):
		_trail[i]["life"] = float(_trail[i]["life"]) - delta
		if float(_trail[i]["life"]) <= 0.0:
			_trail.remove_at(i)


# ——————————————————————————————— 外部接口 ———————————————————————————————

func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	if not enabled:
		_moving = false


func is_dead() -> bool:
	return _dead


## 读回 GameState.hero 的 hp/mp/属性（存档读取、升级后调用）
func sync_from_game_state() -> void:
	_load_from_hero()
	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)


## 重置到指定位置并恢复可操作（失败回世界 / 世界重置用）。
## 生命从 GameState.hero 读取；若为 0（刚死亡）则回满，避免原地复活即死。
func reset_state(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	_dead = false
	input_enabled = true
	_dodge_timer = 0.0
	_dodge_cooldown = 0.0
	_invincible_timer = 0.0
	_attack_cooldown = 0.0
	_attack_swing = 0.0
	_hit_flash = 0.0
	_hit_stun = 0.0
	_knockback_velocity = Vector2.ZERO
	_trail.clear()
	_facing = Vector2.DOWN
	_moving = false
	self_modulate = Color.WHITE
	_load_from_hero()
	if hp <= 0:
		hp = max_hp
	_sync_hero()
	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)
	queue_redraw()


func get_attack_damage() -> int:
	# 醉意增伤由 BattleManager 结算（契约 4.3），这里只发基础攻击
	return maxi(0, attack_power)


## 普攻：朝鼠标方向发 attack_requested(origin, direction, damage, reach)。
## 返回是否成功出手（冷却中 / 死亡返回 false）。
func try_attack() -> bool:
	if _dead or _attack_cooldown > 0.0:
		return false
	var dir: Vector2 = get_global_mouse_position() - global_position
	if dir.length() < 1.0:
		dir = _facing
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	dir = dir.normalized()
	_facing = dir
	_attack_dir = dir
	_attack_cooldown = ATTACK_COOLDOWN
	_attack_swing = ATTACK_SWING_TIME
	attack_requested.emit(global_position, dir, get_attack_damage(), ATTACK_REACH)
	return true


## 翻滚：0.22s 位移 + 无敌帧，冷却 0.7s（从触发时计）。返回是否成功。
func try_dodge(direction: Vector2 = Vector2.ZERO) -> bool:
	if _dead or _dodge_cooldown > 0.0 or _dodge_timer > 0.0:
		return false
	var dir: Vector2 = direction
	if dir.length() < 0.01:
		dir = _facing
	if dir.length() < 0.01:
		dir = Vector2.DOWN
	_dodge_dir = dir.normalized()
	_dodge_timer = DODGE_DURATION
	_dodge_cooldown = DODGE_COOLDOWN
	_facing = _dodge_dir
	_hit_stun = 0.0
	_knockback_velocity = Vector2.ZERO
	_trail.append({"pos": global_position, "life": DODGE_DURATION})
	return true


func is_dodging() -> bool:
	return _dodge_timer > 0.0


func is_invincible() -> bool:
	return _dodge_timer > 0.0 or _invincible_timer > 0.0


## 受击：翻滚/受击保护中免疫；扣血、写回 GameState.hero.hp、击退、闪红；死亡发 died。
func take_damage(amount: int, from_position: Vector2 = Vector2.ZERO) -> void:
	if _dead or amount <= 0:
		return
	if _dodge_timer > 0.0 or _invincible_timer > 0.0:
		return
	hp = clampi(hp - amount, 0, max_hp)
	_invincible_timer = HIT_INVINCIBLE_TIME
	_hit_flash = HIT_FLASH_TIME
	_hit_stun = HIT_STUN_TIME
	_attack_swing = 0.0
	var push: Vector2 = global_position - from_position
	if push.length() > 0.01:
		_knockback_velocity = push.normalized() * KNOCKBACK_SPEED
	GameState.hero["hp"] = hp
	health_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()


func heal(amount: int) -> void:
	if _dead or amount <= 0:
		return
	hp = clampi(hp + amount, 0, max_hp)
	_sync_hero()
	health_changed.emit(hp, max_hp)


func restore_mp(amount: int) -> void:
	if amount <= 0:
		return
	mp = clampi(mp + amount, 0, max_mp)
	_sync_hero()
	mana_changed.emit(mp, max_mp)


## 消耗法力：不足返回 false 且不扣。
func use_mp(amount: int) -> bool:
	if amount < 0 or mp < amount:
		return false
	mp -= amount
	_sync_hero()
	mana_changed.emit(mp, max_mp)
	return true


## 回满生命与法力并写回 GameState（土地庙 / 世界重置用）。
func refill() -> void:
	_dead = false
	hp = max_hp
	mp = max_mp
	_sync_hero()
	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)


func _die() -> void:
	if _dead:
		return
	_dead = true
	_moving = false
	velocity = Vector2.ZERO
	_knockback_velocity = Vector2.ZERO
	_hit_stun = 0.0
	_dodge_timer = 0.0
	GameState.hero["hp"] = 0
	if not GameState.stats.has("deaths"):
		GameState.stats["deaths"] = 0
	GameState.stats["deaths"] = int(GameState.stats.get("deaths", 0)) + 1
	health_changed.emit(hp, max_hp)
	died.emit()


func _sync_hero() -> void:
	GameState.hero["hp"] = hp
	GameState.hero["mp"] = mp


func _load_from_hero() -> void:
	var hero: Dictionary = GameState.hero
	if hero.is_empty():
		_warn_missing("GameState.hero 为空")
		max_hp = 1000
		hp = max_hp
		max_mp = 120
		mp = max_mp
		attack_power = 120
		move_speed = DEFAULT_SPEED
		return
	if not _warned_missing:
		for key in ["hp", "max_hp", "mp", "max_mp", "attack", "speed"]:
			if not hero.has(key):
				_warn_missing("GameState.hero 缺少字段 %s，使用默认值" % key)
		_warned_missing = true
	var fallback_hp: int = int(hero.get("max_hp", 1000))
	max_hp = maxi(1, int(hero.get("max_hp", 1000)))
	hp = clampi(int(hero.get("hp", fallback_hp)), 0, max_hp)
	max_mp = maxi(0, int(hero.get("max_mp", 120)))
	mp = clampi(int(hero.get("mp", max_mp)), 0, max_mp)
	attack_power = maxi(0, int(hero.get("attack", 120)))
	var spd: float = float(hero.get("speed", DEFAULT_SPEED))
	move_speed = spd if spd > 0.0 else DEFAULT_SPEED


func _warn_missing(msg: String) -> void:
	push_warning("PlayerCharacter: " + msg)


func _on_hero_profile_changed() -> void:
	# 读档 / 升级后同步上限与数值（gain_exp 会把 hero.hp 回满，这里跟随）
	_load_from_hero()
	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)


# ——————————————————————————————— 程序化绘制 ———————————————————————————————

func _get_facing4() -> int:
	# 0 下 1 左 2 右 3 上
	if absf(_facing.x) > absf(_facing.y):
		return 1 if _facing.x < 0.0 else 2
	return 3 if _facing.y < 0.0 else 0


func _draw_ellipse(center: Vector2, rx: float, ry: float, color: Color, points: int = 20) -> void:
	var pts := PackedVector2Array()
	for i in points:
		var a: float = TAU * float(i) / float(points)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


func _draw() -> void:
	# 1) 闪避拖影（旧袍残影）
	for t in _trail:
		var life: float = clampf(float(t["life"]) / DODGE_DURATION, 0.0, 1.0)
		var ghost_pos: Vector2 = to_local(t["pos"])
		_draw_figure(ghost_pos, false, 0, 0.0, Color(0.32, 0.36, 0.38, 0.42 * life))

	# 2) 淡色阴影椭圆
	_draw_ellipse(Vector2(0, 14), 14.0, 5.5, Color(0.0, 0.0, 0.0, 0.36))

	# 3) 人物本体（行走上下轻摆）
	var bob := 0.0
	if _moving and _dodge_timer <= 0.0:
		bob = absf(sin(_anim_time * 9.0)) * 2.0
	var facing4: int = _get_facing4()
	var robe_color := Color(0.16, 0.155, 0.15, 1.0)      # 暗色旧袍
	var robe_shade := Color(0.115, 0.11, 0.11, 1.0)
	var trim_color := Color(0.49, 0.18, 0.2, 1.0)        # 酒红滚边
	var skin_color := Color(0.84, 0.75, 0.62, 1.0)
	var hair_color := Color(0.07, 0.07, 0.08, 1.0)
	var gourd_color := Color(0.72, 0.58, 0.36, 1.0)
	var gourd_shade := Color(0.55, 0.42, 0.25, 1.0)
	_draw_figure(Vector2(0, -bob), true, facing4, _hit_flash, robe_color, robe_shade, trim_color, skin_color, hair_color, gourd_color, gourd_shade)

	# 4) 受击保护 / 翻滚无敌泛白
	if (_invincible_timer > 0.0 or _dodge_timer > 0.0) and _dead == false:
		_draw_ellipse(Vector2(0, -18), 18.0, 26.0, Color(0.85, 0.9, 0.9, 0.08))

	# 5) 攻击扇形（酒红弧光）
	if _attack_swing > 0.0 and not _dead:
		var alpha: float = clampf(_attack_swing / ATTACK_SWING_TIME, 0.0, 1.0)
		var base_angle: float = _attack_dir.angle()
		var half: float = deg_to_rad(58.0)
		var radius: float = ATTACK_REACH * 0.82
		draw_arc(Vector2.ZERO, radius, base_angle - half, base_angle + half, 18, Color(0.86, 0.42, 0.36, 0.75 * alpha), 7.0, true)
		draw_arc(Vector2.ZERO, radius * 0.6, base_angle - half * 0.8, base_angle + half * 0.8, 14, Color(0.94, 0.86, 0.7, 0.55 * alpha), 3.0, true)

	# 6) 翻滚时脚下小尘圈
	if _dodge_timer > 0.0:
		var k: float = _dodge_timer / DODGE_DURATION
		draw_arc(Vector2(0, 13), 12.0 + (1.0 - k) * 10.0, 0.0, TAU, 20, Color(0.7, 0.68, 0.6, 0.35 * k), 2.0, true)


## 画一个旧袍人物。为拖影简化时仅画袍身与头部剪影。
func _draw_figure(foot: Vector2, detailed: bool, facing4: int, _flash: float,
		robe_a: Color = Color(0.16, 0.155, 0.15), robe_b: Color = Color(0.115, 0.11, 0.11),
		trim: Color = Color(0.49, 0.18, 0.2), skin: Color = Color(0.84, 0.75, 0.62),
		hair: Color = Color(0.07, 0.07, 0.08), gourd: Color = Color(0.72, 0.58, 0.36),
		gourd_shade: Color = Color(0.55, 0.42, 0.25)) -> void:
	# 旧袍：肩窄下摆宽的梯形 + 左侧暗面
	var robe := PackedVector2Array([
		foot + Vector2(-9, -26), foot + Vector2(-11, 9),
		foot + Vector2(11, 9), foot + Vector2(9, -26),
	])
	draw_colored_polygon(robe, robe_a)
	var shade := PackedVector2Array([
		foot + Vector2(-9, -26), foot + Vector2(-11, 9),
		foot + Vector2(-2, 9), foot + Vector2(-3, -26),
	])
	draw_colored_polygon(shade, robe_b)
	# 下摆酒红滚边
	draw_line(foot + Vector2(-11, 8), foot + Vector2(11, 8), trim, 2.0)
	if not detailed:
		# 拖影剪影：加头与发髻
		_draw_ellipse(foot + Vector2(0, -34), 7.5, 8.0, robe_a)
		_draw_ellipse(foot + Vector2(0, -43), 3.2, 3.2, robe_b)
		return

	# 腰带（酒红）
	draw_line(foot + Vector2(-10, -7), foot + Vector2(10, -7), trim, 2.5)

	# 头与发
	var head_c := foot + Vector2(0, -34)
	_draw_ellipse(head_c, 8.0, 8.5, skin)
	_draw_ellipse(head_c + Vector2(0, -5.5), 8.6, 5.0, hair)  # 发顶
	_draw_ellipse(foot + Vector2(0, -44), 3.6, 3.4, hair)       # 发髻
	draw_line(foot + Vector2(-3, -46), foot + Vector2(3, -46), trim, 1.5)  # 发带

	# 朝向五官
	match facing4:
		0:  # 下（正面）
			_draw_ellipse(head_c + Vector2(-3, 1), 1.3, 1.6, hair)
			_draw_ellipse(head_c + Vector2(3, 1), 1.3, 1.6, hair)
			draw_line(foot + Vector2(-7, -27), foot + Vector2(0, -22), trim, 1.5)  # 衣领
			draw_line(foot + Vector2(7, -27), foot + Vector2(0, -22), trim, 1.5)
		1, 2:  # 左 / 右（侧脸）
			var s: float = 1.0 if facing4 == 2 else -1.0
			_draw_ellipse(head_c + Vector2(4.0 * s, 1), 1.3, 1.6, hair)
			_draw_ellipse(head_c + Vector2(-6.5 * s, -2), 3.2, 5.0, hair)  # 后脑发
		3:  # 上（背面）
			_draw_ellipse(head_c + Vector2(0, 0.5), 8.0, 8.2, hair)
			draw_line(foot + Vector2(-4, -40), foot + Vector2(0, -30), robe_b, 1.5)

	# 酒葫芦：挂在腰间一侧（随朝向换边）
	var side := 1.0
	if facing4 == 1:
		side = 1.0
	elif facing4 == 2:
		side = -1.0
	var gourd_c := foot + Vector2(12.0 * side, -2)
	# 挂绳
	draw_line(foot + Vector2(9.0 * side, -8), gourd_c + Vector2(0, -7), Color(0.55, 0.22, 0.2), 1.5)
	_draw_ellipse(gourd_c + Vector2(0, -5), 3.2, 3.4, gourd)         # 上小肚
	_draw_ellipse(gourd_c + Vector2(0, 2), 5.4, 5.6, gourd)          # 下大肚
	_draw_ellipse(gourd_c + Vector2(-1.5, 3), 2.6, 3.2, gourd_shade) # 阴影
	draw_line(gourd_c + Vector2(0, -8.5), gourd_c + Vector2(0, -10.5), Color(0.42, 0.3, 0.18), 2.0)  # 葫芦塞
