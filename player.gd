## VSlice-9 玩家：移动 / 普攻 / 闪避 / 跳跃与二段跳 / 受击 / 扣血 / 贴假脸方向反转与连按挣脱
## 不引用任何 autoload；所有数值都在本文件常量里。
extends Node2D

signal hp_changed(hp: float, max_hp: float)
signal died
signal attack_active(origin: Vector2, dir: Vector2, reach: float, half_arc_deg: float, damage: float)
signal face_mask_changed(active: bool, presses_left: int)
signal face_mask_stripped

# —— 移动 ——
const MAX_HP := 100.0
const MOVE_SPEED := 250.0
const BODY_RADIUS := 14.0
const BOUNDS := Rect2(40.0, 300.0, 1840.0, 720.0)

# —— 普攻 ——
const ATTACK_WINDUP := 0.10
const ATTACK_ACTIVE := 0.09
const ATTACK_RECOVER := 0.20
const ATTACK_REACH := 86.0
const ATTACK_HALF_ARC_DEG := 70.0
const ATTACK_DAMAGE := 24.0

# —— 闪避（K / Shift）——
const DODGE_SPEED := 620.0
const DODGE_TIME := 0.18
const DODGE_COOLDOWN := 0.45
const DODGE_IFRAME := 0.18

# —— 跳跃（空格键；取得糟魂酿后解锁二段跳；jump_height 为离地/离台面的绝对视觉高度）——
const JUMP_KEY_LABEL := "空格"
const JUMP_GRAVITY := 2300.0
const JUMP_VELOCITY := 560.0
const DOUBLE_JUMP_VELOCITY := 600.0
# 角色脚底在本地坐标的 y（袍身底边）；与 vslice0.gd 的 PLAYER_FOOT_LOCAL_Y 保持一致，用于让脚底与台面视觉对齐
const FOOT_LOCAL_Y := 16.0

# —— 受击 ——
const HURT_TIME := 0.22
const HIT_INVULN_TIME := 0.55
const KNOCKBACK_SPEED := 260.0
const KNOCKBACK_DECAY := 1200.0

# —— VSlice-9 贴假脸：左右反转 5 秒，连按 F/J 5 次提前撕掉，不永久锁操作 ——
const FACE_MASK_DURATION := 5.0
const FACE_MASK_STRIP_PRESSES := 5
const FACE_MASK_BREAK_FX_TIME := 0.30

enum State { IDLE, ATTACK_WINDUP, ATTACK_ACTIVE, ATTACK_RECOVER, DODGE, HURT, DEAD }

var hp := MAX_HP
var state := State.IDLE
var facing := Vector2.RIGHT
var input_enabled := true
var double_jump_unlocked := false
var jump_height := 0.0

var _state_t := 0.0
var _dodge_cd := 0.0
var _invuln_t := 0.0
var _dodge_dir := Vector2.ZERO
var _knockback := Vector2.ZERO
var _bounds_override := Rect2()
var _jump_vz := 0.0
var _jumps_used := 0
var _on_platform := false
var _double_jump_fx := 0.0
var _platform_rect := Rect2()
var _platform_height := 0.0
var _face_mask_t := 0.0
var _face_mask_presses := 0
var _face_mask_break_fx := 0.0


func get_max_hp() -> float:
	return MAX_HP


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if try_attack():
				get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if _face_mask_t > 0.0 and (k.keycode == KEY_F or k.keycode == KEY_J):
			_handle_face_mask_press()
			if k.keycode == KEY_F:
				get_viewport().set_input_as_handled()
				return
		if k.keycode == KEY_J:
			if try_attack():
				get_viewport().set_input_as_handled()
		elif k.keycode == KEY_SHIFT or k.physical_keycode == KEY_SHIFT or k.keycode == KEY_K or k.physical_keycode == KEY_K:
			if try_dodge():
				get_viewport().set_input_as_handled()
		elif k.keycode == KEY_SPACE or k.physical_keycode == KEY_SPACE:
			if try_jump():
				get_viewport().set_input_as_handled()


func try_attack() -> bool:
	if state != State.IDLE or not input_enabled:
		return false
	var dir := _move_input()
	if dir != Vector2.ZERO:
		facing = dir
	state = State.ATTACK_WINDUP
	_state_t = ATTACK_WINDUP
	return true


func try_dodge() -> bool:
	if not input_enabled:
		return false
	if state == State.DEAD or state == State.HURT or state == State.DODGE:
		return false
	if _dodge_cd > 0.0:
		return false
	var dir := _move_input()
	if dir == Vector2.ZERO:
		dir = facing
	_dodge_dir = dir.normalized()
	facing = _dodge_dir
	state = State.DODGE
	_state_t = DODGE_TIME
	_dodge_cd = DODGE_COOLDOWN + DODGE_TIME
	_invuln_t = maxf(_invuln_t, DODGE_IFRAME)
	return true


func set_double_jump_unlocked(value: bool) -> void:
	double_jump_unlocked = value


## 配置可站立高台：footprint 为台面在水平地面上的投影矩形，height 为台面高度。
func configure_platform(footprint: Rect2, height: float) -> void:
	_platform_rect = footprint
	_platform_height = height


func is_on_platform() -> bool:
	return _on_platform


func _has_platform() -> bool:
	return _platform_rect.size.x > 0.0 and _platform_rect.size.y > 0.0 and _platform_height > 0.0


## 落台/站台判定矩形：台面投影本身已含边缘容错，视觉台面与判定范围完全一致，不额外外扩。
func _platform_support_rect() -> Rect2:
	return _platform_rect


## 一段跳：地面或台面按空格；二段跳：解锁后空中再按一次空格，只替换一次向上冲量，不改变水平位移。
func try_jump() -> bool:
	if not input_enabled or state == State.DEAD:
		return false
	if _jumps_used == 0:
		_on_platform = false
		_jumps_used = 1
		_jump_vz = JUMP_VELOCITY
		jump_height = maxf(jump_height, 0.01)
		return true
	if double_jump_unlocked and _jumps_used == 1:
		_jumps_used = 2
		_jump_vz = DOUBLE_JUMP_VELOCITY
		jump_height = maxf(jump_height, 0.01)
		_double_jump_fx = 0.22
		return true
	return false


func reset_jump_state() -> void:
	jump_height = 0.0
	_jump_vz = 0.0
	_jumps_used = 0
	_on_platform = false
	_double_jump_fx = 0.0


func is_face_masked() -> bool:
	return _face_mask_t > 0.0


func get_face_mask_remaining() -> float:
	return _face_mask_t


func get_face_mask_presses_left() -> int:
	if _face_mask_t <= 0.0:
		return 0
	return maxi(0, FACE_MASK_STRIP_PRESSES - _face_mask_presses)


## 贴假脸命中：左右移动反转一段时间；已贴脸时不叠加、不续时。
func apply_face_mask(duration: float = FACE_MASK_DURATION) -> bool:
	if state == State.DEAD or _face_mask_t > 0.0:
		return false
	_face_mask_t = maxf(0.1, duration)
	_face_mask_presses = 0
	face_mask_changed.emit(true, get_face_mask_presses_left())
	queue_redraw()
	return true


## 解除贴假脸：不锁状态；restore_full_hp/结算清理直接调用。
func clear_face_mask() -> void:
	if _face_mask_t <= 0.0 and _face_mask_presses == 0:
		return
	_face_mask_t = 0.0
	_face_mask_presses = 0
	face_mask_changed.emit(false, 0)
	queue_redraw()


func _handle_face_mask_press() -> void:
	if _face_mask_t <= 0.0:
		return
	_face_mask_presses += 1
	if _face_mask_presses >= FACE_MASK_STRIP_PRESSES:
		_face_mask_t = 0.0
		_face_mask_presses = 0
		_face_mask_break_fx = FACE_MASK_BREAK_FX_TIME
		face_mask_changed.emit(false, 0)
		face_mask_stripped.emit()
	else:
		face_mask_changed.emit(true, get_face_mask_presses_left())
	queue_redraw()


## 自然竖直运动：受重力下落；下落穿过台面高度且脚底落在台面投影内才落到台面，不横向吸附。
func _update_jump(delta: float) -> void:
	if _double_jump_fx > 0.0:
		_double_jump_fx = maxf(0.0, _double_jump_fx - delta)
	if _on_platform:
		return
	if _jumps_used == 0 and jump_height <= 0.0:
		return
	var prev_height := jump_height
	jump_height += _jump_vz * delta
	_jump_vz -= JUMP_GRAVITY * delta
	if _has_platform() and _jump_vz <= 0.0 and _platform_support_rect().has_point(global_position) and prev_height >= _platform_height - 0.01 and jump_height <= _platform_height:
		jump_height = _platform_height
		_jump_vz = 0.0
		_jumps_used = 0
		_on_platform = true
		_double_jump_fx = 0.0
		return
	if jump_height <= 0.0:
		jump_height = 0.0
		_jump_vz = 0.0
		_jumps_used = 0


## 被敌人的一次挥击判定：在受击半径与攻击者扇形内才生效。
func receive_attack(origin: Vector2, dir: Vector2, reach: float, half_arc_deg: float, damage: float) -> bool:
	if state == State.DEAD:
		return false
	var to_self := global_position - origin
	var dist := to_self.length()
	if dist > reach + BODY_RADIUS:
		return false
	if dist > 0.01 and dir.length_squared() > 0.0001:
		if dir.normalized().dot(to_self / dist) < cos(deg_to_rad(half_arc_deg)):
			return false
	return take_damage(damage, origin)


## 直接扣血：闪避 / 受击后的无敌帧内无效。
func take_damage(amount: float, from_pos: Vector2 = Vector2.ZERO) -> bool:
	if state == State.DEAD or _invuln_t > 0.0:
		return false
	hp = maxf(0.0, hp - amount)
	hp_changed.emit(hp, MAX_HP)
	_invuln_t = HIT_INVULN_TIME
	if hp <= 0.0:
		clear_face_mask()
		state = State.DEAD
		_knockback = Vector2.ZERO
		died.emit()
		return true
	state = State.HURT
	_state_t = HURT_TIME
	var away := global_position - from_pos
	if away.length() > 0.01:
		_knockback = away.normalized() * KNOCKBACK_SPEED
	return true


func _physics_process(delta: float) -> void:
	queue_redraw()
	if _dodge_cd > 0.0:
		_dodge_cd = maxf(0.0, _dodge_cd - delta)
	if _invuln_t > 0.0:
		_invuln_t = maxf(0.0, _invuln_t - delta)
	if _face_mask_break_fx > 0.0:
		_face_mask_break_fx = maxf(0.0, _face_mask_break_fx - delta)
	if _face_mask_t > 0.0:
		_face_mask_t = maxf(0.0, _face_mask_t - delta)
		if _face_mask_t <= 0.0:
			_face_mask_presses = 0
			face_mask_changed.emit(false, 0)

	if state == State.DEAD:
		return
	_update_jump(delta)

	match state:
		State.HURT:
			_state_t -= delta
			_move_knockback(delta)
			if _state_t <= 0.0:
				state = State.IDLE
		State.DODGE:
			_state_t -= delta
			_try_move(_dodge_dir * DODGE_SPEED * delta)
			if _state_t <= 0.0:
				state = State.IDLE
		State.ATTACK_WINDUP:
			_state_t -= delta
			if _state_t <= 0.0:
				state = State.ATTACK_ACTIVE
				_state_t = ATTACK_ACTIVE
				attack_active.emit(global_position, facing, ATTACK_REACH, ATTACK_HALF_ARC_DEG, ATTACK_DAMAGE)
		State.ATTACK_ACTIVE:
			_state_t -= delta
			if _state_t <= 0.0:
				state = State.ATTACK_RECOVER
				_state_t = ATTACK_RECOVER
		State.ATTACK_RECOVER:
			_state_t -= delta
			if input_enabled:
				_try_move(_move_input() * MOVE_SPEED * 0.8 * delta)
			if _state_t <= 0.0:
				state = State.IDLE
		_:
			if input_enabled:
				var dir := _move_input()
				if dir != Vector2.ZERO:
					facing = dir
					_try_move(dir * MOVE_SPEED * delta)
			if _knockback.length_squared() > 1.0:
				_move_knockback(delta)


func _move_knockback(delta: float) -> void:
	if _knockback.length_squared() > 1.0:
		_try_move(_knockback * delta)
		_knockback = _knockback.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)


## 低于台面高度时把台面投影当作实心台壁：不可进入，但可沿边滑动；高于台面后可自然越过边缘。
func _can_enter(pos: Vector2) -> bool:
	if not _has_platform():
		return true
	if not _platform_rect.has_point(pos):
		return true
	return jump_height >= _platform_height - 0.01


## 封坛台预演失败：只在当前位置/场景不重载的前提下恢复满血、清状态，由 vslice0.gd 放回封坛台前。
func restore_full_hp() -> void:
	hp = MAX_HP
	state = State.IDLE
	_state_t = 0.0
	_dodge_cd = 0.0
	_invuln_t = 0.0
	_knockback = Vector2.ZERO
	_dodge_dir = Vector2.ZERO
	_face_mask_presses = 0
	_face_mask_break_fx = 0.0
	clear_face_mask()
	reset_jump_state()
	hp_changed.emit(hp, MAX_HP)
	queue_redraw()


## 带台壁阻挡的水平移动：不推人、不吸附，只按输入位移并做轴分离贴边；被台壁挡住时继续受重力自然下落。
func _try_move(delta_pos: Vector2) -> void:
	if delta_pos == Vector2.ZERO:
		return
	var start := global_position
	var target := start + delta_pos
	if _can_enter(target):
		global_position = target
	else:
		var step_x := Vector2(target.x, start.y)
		if _can_enter(step_x):
			global_position = step_x
		else:
			var step_y := Vector2(start.x, target.y)
			if _can_enter(step_y):
				global_position = step_y
	_clamp_to_bounds()
	if _on_platform and not _platform_support_rect().has_point(global_position):
		_on_platform = false
		_jumps_used = 0


## 进入祠堂等小场景时临时替换移动边界；传空 Rect2 恢复室外默认边界。
func set_bounds_override(rect: Rect2) -> void:
	_bounds_override = rect


func _clamp_to_bounds() -> void:
	var b := BOUNDS
	if _bounds_override.size.x > 0.0 and _bounds_override.size.y > 0.0:
		b = _bounds_override
	global_position.x = clampf(global_position.x, b.position.x, b.end.x)
	global_position.y = clampf(global_position.y, b.position.y, b.end.y)


func _move_input() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	if v.length_squared() > 1.0:
		v = v.normalized()
	if _face_mask_t > 0.0:
		v.x = -v.x
	return v


func _draw() -> void:
	var bob := 0.0
	if state == State.IDLE and _jumps_used == 0 and not _on_platform:
		bob = sin(float(Time.get_ticks_msec()) * 0.006) * 1.2
	# 影子：空中留在落点并随高度缩小变淡；站上台面后落在台面上
	var height_k := clampf(jump_height / 220.0, 0.0, 1.0)
	var shadow_pos := Vector2(0.0, 18.0)
	var shadow_radius := 15.0 * (1.0 - 0.32 * height_k)
	var shadow_alpha := 0.34 * (1.0 - 0.45 * height_k)
	if _on_platform:
		# 脚底在本地 y=FOOT_LOCAL_Y；影子中心贴脚底下方 4px，和台面顶面保持同一坐标系
		shadow_pos.y = FOOT_LOCAL_Y + 4.0 - jump_height
		shadow_radius = 15.0
		shadow_alpha = 0.34
	draw_circle(shadow_pos, shadow_radius, Color(0.0, 0.0, 0.0, shadow_alpha))
	# 身体按跳跃高度上移（纯视觉，地面坐标不变）
	var lift := Vector2(0.0, -jump_height)
	draw_set_transform(lift, 0.0, Vector2.ONE)
	# 闪避残影
	if state == State.DODGE:
		draw_circle(-_dodge_dir * 16.0, 12.0, Color(0.75, 0.86, 0.90, 0.16))
	# 二段跳脚底柔光
	if _double_jump_fx > 0.0:
		var fx_k := clampf(_double_jump_fx / 0.22, 0.0, 1.0)
		draw_arc(Vector2(0.0, 16.0), 18.0 + (1.0 - fx_k) * 14.0, 0.0, TAU, 20, Color(0.86, 0.80, 0.58, 0.35 * fx_k), 2.5)
	var robe := Color(0.32, 0.40, 0.44)
	var skin := Color(0.86, 0.74, 0.56)
	if state == State.HURT:
		robe = robe.lerp(Color(0.95, 0.35, 0.28), 0.65)
		skin = skin.lerp(Color(0.95, 0.35, 0.28), 0.40)
	# 袍身
	draw_rect(Rect2(-11.0, -14.0 + bob, 22.0, 30.0), robe)
	draw_rect(Rect2(-11.0, 6.0 + bob, 22.0, 4.0), Color(0.12, 0.12, 0.13))
	# 头与发
	draw_circle(Vector2(0.0, -22.0 + bob), 10.0, skin)
	draw_arc(Vector2(0.0, -22.0 + bob), 10.0, PI, TAU, 12, Color(0.08, 0.08, 0.09), 3.0)
	# 贴假脸：脸上的纸面具 + 红色轮廓，提示左右反转仍未撕掉
	if _face_mask_t > 0.0:
		var mask_col := Color(0.90, 0.88, 0.80, 0.98)
		draw_rect(Rect2(-8.0, -28.0 + bob, 16.0, 13.0), mask_col)
		draw_rect(Rect2(-8.0, -28.0 + bob, 16.0, 13.0), Color(0.68, 0.20, 0.18, 0.96), false, 2.0)
		draw_line(Vector2(-6.0, -24.0 + bob), Vector2(-2.0, -21.0 + bob), Color(0.14, 0.10, 0.10), 2.0)
		draw_line(Vector2(6.0, -24.0 + bob), Vector2(2.0, -21.0 + bob), Color(0.14, 0.10, 0.10), 2.0)
		draw_arc(Vector2(0.0, -19.0 + bob), 4.0, PI, TAU, 8, Color(0.14, 0.10, 0.10), 1.8)
		var mask_pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.012)
		draw_arc(Vector2(0.0, -6.0 + bob), 24.0, 0.0, TAU, 24, Color(0.90, 0.30, 0.24, 0.22 + 0.18 * mask_pulse), 2.0)
	if _face_mask_break_fx > 0.0:
		var break_k := clampf(_face_mask_break_fx / FACE_MASK_BREAK_FX_TIME, 0.0, 1.0)
		draw_arc(Vector2(0.0, -20.0 + bob), 14.0 + (1.0 - break_k) * 22.0, 0.0, TAU, 20, Color(0.96, 0.82, 0.62, 0.78 * break_k), 2.5)
	# 朝向 / 攻击表现
	var ang := facing.angle()
	if state == State.ATTACK_WINDUP:
		draw_line(Vector2(0.0, -4.0 + bob), facing * 26.0 + Vector2(0.0, -4.0 + bob), Color(0.90, 0.86, 0.72), 3.0)
	elif state == State.ATTACK_ACTIVE:
		var half := deg_to_rad(ATTACK_HALF_ARC_DEG)
		draw_arc(Vector2.ZERO, ATTACK_REACH * 0.82, ang - half, ang + half, 24, Color(1.0, 0.92, 0.72, 0.92), 5.0)
		draw_arc(Vector2.ZERO, ATTACK_REACH * 0.55, ang - half * 0.8, ang + half * 0.8, 18, Color(1.0, 0.85, 0.60, 0.50), 3.0)
	else:
		draw_line(Vector2(0.0, -2.0 + bob), facing * 20.0 + Vector2(0.0, -2.0 + bob), Color(0.82, 0.78, 0.66), 2.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)