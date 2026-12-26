## VSlice-4 特殊假人：装死(笑脸面具) → 玩家靠近或受击激活 → 首次受击面具碎裂短暂硬直 → 继续攻击
## 天黑后可用 revive_at() 在祠堂附近重新激活为“借皮客/笑脸假人”，慢步靠近、前摇停顿后攻击。
## 由 vslice0.gd 调用 set_target() 注入目标；不直接引用其它脚本。
extends Node2D

signal hp_changed(hp: float, max_hp: float)
signal died
signal attack_swing(origin: Vector2, dir: Vector2, reach: float, half_arc_deg: float, damage: float)

# —— 数值常量 ——
const MAX_HP := 96.0
const MOVE_SPEED := 64.0
const BODY_RADIUS := 16.0
const ACTIVATE_RADIUS := 130.0
const ATTACK_RANGE := 74.0
const ATTACK_REACH := 98.0
const ATTACK_HALF_ARC_DEG := 55.0
const WINDUP_TIME := 0.70
const SWING_TIME := 0.12
const RECOVER_TIME := 0.85
const ATTACK_DAMAGE := 16.0
const HIT_FLASH_TIME := 0.12
const HURT_KNOCKBACK := 140.0
const KNOCKBACK_DECAY := 900.0
const STAGGER_TIME := 0.65
const HIT_STUN_TIME := 0.16
const ACTIVATE_TIME := 0.35
const DEATH_FADE_TIME := 0.7

enum State { DORMANT, RISE, CHASE, WINDUP, SWING, RECOVER, STUN, DEAD }

var hp := MAX_HP
var state := State.DORMANT
var facing := Vector2.LEFT
var mask_broken := false

var _target: Node2D = null
var _state_t := 0.0
var _flash_t := 0.0
var _dead_t := 0.0
var _knockback := Vector2.ZERO


func set_target(node: Node2D) -> void:
	_target = node


func _has_target() -> bool:
	return _target != null and is_instance_valid(_target)


func _activate() -> void:
	if state != State.DORMANT:
		return
	state = State.RISE
	_state_t = ACTIVATE_TIME


## 天黑阶段复用：在指定位置重新出现并直接进入追击（满血、完整笑脸面具、可行动）。
func revive_at(pos: Vector2) -> void:
	global_position = pos
	hp = MAX_HP
	mask_broken = false
	facing = Vector2.LEFT
	state = State.CHASE
	_state_t = 0.0
	_flash_t = 0.0
	_dead_t = 0.0
	_knockback = Vector2.ZERO
	visible = true
	set_physics_process(true)
	queue_redraw()
	hp_changed.emit(hp, MAX_HP)


func _physics_process(delta: float) -> void:
	queue_redraw()
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
	if state == State.DEAD:
		_dead_t += delta
		if _dead_t >= DEATH_FADE_TIME and visible:
			visible = false
			set_physics_process(false)
		return
	if _knockback.length_squared() > 9.0:
		global_position += _knockback * delta
		_knockback = _knockback.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)

	match state:
		State.DORMANT:
			if _has_target() and global_position.distance_to(_target.global_position) <= ACTIVATE_RADIUS:
				_activate()
		State.RISE:
			_state_t -= delta
			if _state_t <= 0.0:
				state = State.CHASE
		State.CHASE:
			if not _has_target():
				state = State.DORMANT
				return
			var to_target := _target.global_position - global_position
			var dist := to_target.length()
			if dist > 0.01:
				facing = to_target / dist
			if dist <= ATTACK_RANGE:
				state = State.WINDUP
				_state_t = WINDUP_TIME
			else:
				global_position += facing * MOVE_SPEED * delta
		State.WINDUP:
			_state_t -= delta
			if _state_t <= 0.0:
				state = State.SWING
				_state_t = SWING_TIME
				attack_swing.emit(global_position, facing, ATTACK_REACH, ATTACK_HALF_ARC_DEG, ATTACK_DAMAGE)
		State.SWING:
			_state_t -= delta
			if _state_t <= 0.0:
				state = State.RECOVER
				_state_t = RECOVER_TIME
		State.RECOVER:
			_state_t -= delta
			if _state_t <= 0.0:
				state = State.CHASE
		State.STUN:
			_state_t -= delta
			if _state_t <= 0.0:
				state = State.CHASE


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
	if state == State.DORMANT:
		_activate()
	return take_damage(damage, origin)


func take_damage(amount: float, from_pos: Vector2 = Vector2.ZERO) -> bool:
	if state == State.DEAD:
		return false
	hp = maxf(0.0, hp - amount)
	hp_changed.emit(hp, MAX_HP)
	_flash_t = HIT_FLASH_TIME
	var away := global_position - from_pos
	if away.length() > 0.01:
		_knockback = away.normalized() * HURT_KNOCKBACK
	if hp <= 0.0:
		_die()
		return true
	if not mask_broken:
		mask_broken = true
		state = State.STUN
		_state_t = STAGGER_TIME
	else:
		state = State.STUN
		_state_t = HIT_STUN_TIME
	return true


func _die() -> void:
	state = State.DEAD
	_dead_t = 0.0
	_knockback = Vector2.ZERO
	died.emit()


func _sector_points(radius: float, half_arc: float, steps: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(Vector2.ZERO)
	var base := facing.angle()
	for i in range(steps + 1):
		var a := base - half_arc + 2.0 * half_arc * float(i) / float(steps)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


func _draw() -> void:
	var fade := 1.0
	if state == State.DEAD:
		fade = clampf(1.0 - _dead_t / DEATH_FADE_TIME, 0.0, 1.0)
		if fade <= 0.0:
			return
	var flash := _flash_t > 0.0
	var straw := Color(0.72, 0.60, 0.36, fade)
	var skin := Color(0.80, 0.68, 0.46, fade)
	var dark := Color(0.16, 0.12, 0.08, fade)
	var mask_col := Color(0.93, 0.90, 0.82, fade)
	if flash:
		straw = straw.lerp(Color(1.0, 0.97, 0.88, fade), 0.75)
		skin = skin.lerp(Color(1.0, 0.97, 0.88, fade), 0.75)
		mask_col = mask_col.lerp(Color(1.0, 1.0, 1.0, fade), 0.85)

	# —— 装死：横躺 + 笑脸面具 ——
	if state == State.DORMANT:
		draw_circle(Vector2(0.0, 9.0), 19.0, Color(0.0, 0.0, 0.0, 0.30))
		draw_rect(Rect2(-25.0, -6.0, 40.0, 14.0), straw)
		draw_line(Vector2(-25.0, -1.0), Vector2(15.0, -1.0), dark, 2.5)
		draw_line(Vector2(-31.0, 12.0), Vector2(14.0, 14.0), Color(0.45, 0.32, 0.18, fade), 3.0)
		draw_circle(Vector2(22.0, -6.0), 11.0, mask_col)
		draw_arc(Vector2(22.0, -6.0), 11.0, 0.0, TAU, 20, Color(0.24, 0.20, 0.16, fade), 1.5)
		draw_circle(Vector2(18.0, -9.0), 1.7, Color(0.18, 0.14, 0.10, fade))
		draw_circle(Vector2(26.0, -9.0), 1.7, Color(0.18, 0.14, 0.10, fade))
		draw_arc(Vector2(22.0, -6.0), 6.5, 0.2 * PI, 0.8 * PI, 10, Color(0.18, 0.14, 0.10, fade), 2.0)
		return

	# 影子
	draw_circle(Vector2(0.0, 18.0), 16.0, Color(0.0, 0.0, 0.0, 0.32 * fade))
	# 前摇 / 挥击扇形预警
	if state == State.WINDUP or state == State.SWING:
		var half := deg_to_rad(ATTACK_HALF_ARC_DEG)
		var pts := _sector_points(ATTACK_REACH, half)
		if state == State.WINDUP:
			var p := 1.0 - clampf(_state_t / WINDUP_TIME, 0.0, 1.0)
			draw_colored_polygon(pts, Color(0.95, 0.35, 0.22, 0.06 + 0.10 * p))
			draw_arc(Vector2.ZERO, ATTACK_REACH, facing.angle() - half, facing.angle() + half, 20, Color(0.95, 0.45, 0.30, 0.35 + 0.35 * p), 2.0)
		else:
			draw_colored_polygon(pts, Color(1.0, 0.85, 0.60, 0.38))
	# 起身 / 硬直 / 倒地
	var lift := 0.0
	if state == State.RISE:
		var rp := 1.0 - clampf(_state_t / ACTIVATE_TIME, 0.0, 1.0)
		lift = (1.0 - rp) * 10.0
	elif state == State.DEAD:
		lift = clampf(_dead_t / DEATH_FADE_TIME, 0.0, 1.0) * 14.0
	var body_h := 32.0 - lift * 0.5
	# 稻草身体 + 横杆
	draw_rect(Rect2(-12.0, -8.0 + lift, 24.0, body_h), straw)
	draw_line(Vector2(-17.0, 2.0 + lift * 0.5), Vector2(17.0, 2.0 + lift * 0.5), dark, 3.0)
	draw_line(Vector2(-12.0, 14.0), Vector2(12.0, 14.0), dark, 1.5)
	# 头：完整笑脸面具 / 碎裂后露草脸
	var head_pos := Vector2(0.0, -20.0 + lift)
	if not mask_broken:
		draw_circle(head_pos, 12.0, mask_col)
		draw_arc(head_pos, 12.0, 0.0, TAU, 20, Color(0.24, 0.20, 0.16, fade), 1.5)
		draw_circle(head_pos + Vector2(-4.5, -3.0), 1.8, Color(0.18, 0.14, 0.10, fade))
		draw_circle(head_pos + Vector2(4.5, -3.0), 1.8, Color(0.18, 0.14, 0.10, fade))
		draw_arc(head_pos, 7.0, 0.2 * PI, 0.8 * PI, 10, Color(0.18, 0.14, 0.10, fade), 2.0)
	else:
		draw_circle(head_pos, 10.0, skin)
		draw_line(head_pos + Vector2(-6.0, -4.0), head_pos + Vector2(-1.0, 1.0), dark, 2.0)
		draw_line(head_pos + Vector2(-1.0, -4.0), head_pos + Vector2(-6.0, 1.0), dark, 2.0)
		draw_line(head_pos + Vector2(1.0, -4.0), head_pos + Vector2(6.0, 1.0), dark, 2.0)
		draw_line(head_pos + Vector2(6.0, -4.0), head_pos + Vector2(1.0, 1.0), dark, 2.0)
		# 地上的碎面具片
		draw_colored_polygon(PackedVector2Array([
			Vector2(15.0 + lift, 13.0), Vector2(26.0 + lift, 9.0), Vector2(28.0 + lift, 17.0), Vector2(18.0 + lift, 20.0)]),
			Color(0.86, 0.83, 0.74, fade * 0.92))
	# 锄头
	var side := 1.0 if facing.x >= 0.0 else -1.0
	var hand := Vector2(12.0 * side, -2.0 + lift)
	var hoe_ang := 0.25
	if state == State.WINDUP:
		var p2 := 1.0 - clampf(_state_t / WINDUP_TIME, 0.0, 1.0)
		hoe_ang = lerp(0.25, -1.35, p2)
	elif state == State.SWING:
		hoe_ang = 0.90
	var hoe_dir := Vector2(cos(hoe_ang) * side, sin(hoe_ang))
	var hoe_len := 30.0
	draw_line(hand, hand + hoe_dir * hoe_len, Color(0.45, 0.32, 0.18, fade), 3.0)
	draw_line(hand + hoe_dir * hoe_len, hand + hoe_dir * (hoe_len + 12.0) + Vector2(0.0, 6.0), Color(0.62, 0.65, 0.66, fade), 5.0)
	# 血条
	if state != State.DEAD and hp < MAX_HP:
		var bw := 46.0
		var r := clampf(hp / MAX_HP, 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1.0, -58.0, bw + 2.0, 7.0), Color(0.03, 0.03, 0.03, 0.75))
		draw_rect(Rect2(-bw * 0.5, -57.0, bw * r, 5.0), Color(0.78, 0.30, 0.22, 0.95))
	# 硬直星点
	if state == State.STUN:
		for i in range(3):
			var sx := (float(i) - 1.0) * 12.0
			draw_circle(Vector2(sx, -50.0 + lift), 2.4, Color(0.96, 0.90, 0.66, 0.92))