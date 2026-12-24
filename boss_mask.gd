## VSlice-9 千面假人：一阶段三脸招 + 66% 二阶段定则（扫击 spin_swipe）
## V7.1/V7.2：扑咬与砸地前摇/出招全程霸体，命中只扣血+闪白，不打断/不重置计时；招式计时用真实时间步长。
## V9：血量到 66% 进入二阶段，面具裂纹/换色，招式轮换加入定则扫击；不做三阶段屋顶月亮、压祟句或行当系统。
## 由 vslice0.gd 注入目标并监听信号；不引用任何 autoload 或其它脚本。
extends Node2D

signal hp_changed(hp: float, max_hp: float)
signal face_changed(face_id: String, face_label: String, face_color: Color)
signal dash_hit(origin: Vector2, damage: float)
signal slam_attack(center: Vector2, radius: float, damage: float)
signal spin_attack(center: Vector2, radius: float, damage: float)
signal face_grab_hit(origin: Vector2)
signal face_grab_miss(origin: Vector2)
signal moon_warning(active: bool)
signal moon_slam(center: Vector2, radius: float, damage: float)
signal phase_changed(phase: int)
signal died

const FONT_NAMES := ["Microsoft YaHei", "微软雅黑", "SimHei", "PingFang SC", "Noto Sans CJK SC", "WenQuanYi Zen Hei"]

# —— 战斗数值 ——
const MAX_HP := 288.0
const BODY_RADIUS := 24.0
const CHASE_SPEED := 78.0
const PREFERRED_RANGE := 154.0
const INTRO_TIME := 0.5
const IDLE_TIME := 0.45

# 喜脸扑咬：0.45s 前摇 + 0.28s 直线短冲，可闪避
const PLEASED_WINDUP_TIME := 0.45
const PLEASED_DASH_SPEED := 560.0
const PLEASED_DASH_TIME := 0.28
const PLEASED_RECOVER_TIME := 0.65
const PLEASED_DASH_DAMAGE := 14.0
const DASH_HIT_PADDING := 18.0

# 怒脸砸地：0.82s 长前摇 + 地面预警圈，可走位或跳起躲避
const ANGRY_WINDUP_TIME := 1.2
const SLAM_FINAL_WARN_WINDOW := 0.2
const ANGRY_IMPACT_TIME := 0.16
const ANGRY_RECOVER_TIME := 0.72
const SLAM_RADIUS := 96.0
const ANGRY_SLAM_DAMAGE := 22.0

# 哀脸/惧脸停顿：0.32s 后缩后进入 1.45s 无伤输出窗
const SAD_WINDUP_TIME := 0.32
const SAD_WINDOW_TIME := 1.45
const SAD_RECOVER_TIME := 0.35

# VSlice-9 二阶段定则：0.66 血量切换；定则扫击有清晰前摇 + 范围圈，可闪避/二段跳躲
const PHASE2_HP_RATIO := 0.66
const PHASE3_HP_RATIO := 0.33
const MOON_WINDUP_TIME := 2.0
const MOON_IMPACT_TIME := 0.22
const MOON_RECOVER_TIME := 1.4
const MOON_RADIUS := 1200.0
const MOON_DAMAGE := 18.0
const SPIN_WINDUP_TIME := 0.68
const SPIN_ACTIVE_TIME := 0.18
const SPIN_RECOVER_TIME := 0.80
const SPIN_RADIUS := 162.0
const SPIN_DAMAGE := 16.0

const FACE_GRAB_WINDUP_TIME := 0.62
const FACE_GRAB_DASH_SPEED := 520.0
const FACE_GRAB_DASH_TIME := 0.26
const FACE_GRAB_HIT_PADDING := 52.0
const FACE_GRAB_HIT_PAUSE := 1.6
const FACE_GRAB_MISS_PAUSE := 1.3
const FACE_GRAB_MIN_INTERVAL := 8.0
const FACE_GRAB_MAX_INTERVAL := 12.0

# 受击反馈与死亡淡出
const HIT_FLASH_TIME := 0.12
const HIT_STAGGER_TIME := 0.10
const DEATH_TIME := 0.9

enum State {
	HIDDEN,
	INTRO,
	IDLE,
	PLEASED_WINDUP,
	PLEASED_DASH,
	ANGRY_WINDUP,
	ANGRY_IMPACT,
	SPIN_WINDUP,
	SPIN_ACTIVE,
	FACE_GRAB_WINDUP,
	FACE_GRAB_DASH,
	FACE_GRAB_PAUSE,
	MOON_WINDUP,
	MOON_IMPACT,
	RECOVER,
	SAD_WINDUP,
	SAD_WINDOW,
	DEAD,
}

var hp := MAX_HP
var state := State.HIDDEN
var phase := 1

var _target: Node2D = null
var _font: Font
var _state_t := 0.0
var _flash_t := 0.0
var _stagger_t := 0.0
var _dead_t := 0.0
var _face_id := "intro"
var _face_label := "千面假人"
var _move_cursor := 0
var _move_count := 0
var _facing_dir := Vector2.LEFT
var _dash_dir := Vector2.LEFT
var _dash_hit_done := false
var _slam_center := Vector2.ZERO
var _slam_telegraph := false
var _heal_flash_t := 0.0
var _face_grab_hit_done := false
var _face_grab_pause_time := 0.0
var _face_grab_timer := 0.0
var _face_grab_next_in := FACE_GRAB_MIN_INTERVAL
var _moon_timer := 0.0
var _moon_next_in := 8.0
var _arena_bounds := Rect2()  # VSlice-8：独立预演场内限制 Boss 移动与砸地落点，空 Rect2 时用旧世界默认范围


func _ready() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(FONT_NAMES)
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func set_target(node: Node2D) -> void:
	_target = node


func set_arena_bounds(rect: Rect2) -> void:
	_arena_bounds = rect


func _clamp_to_bounds() -> void:
	if _arena_bounds.size.x > 0.0 and _arena_bounds.size.y > 0.0:
		global_position.x = clampf(global_position.x, _arena_bounds.position.x, _arena_bounds.end.x)
		global_position.y = clampf(global_position.y, _arena_bounds.position.y, _arena_bounds.end.y)
	else:
		global_position.x = clampf(global_position.x, 80.0, 1840.0)
		global_position.y = clampf(global_position.y, 300.0, 720.0)


func _target_pos() -> Vector2:
	if _target != null and is_instance_valid(_target):
		return _target.global_position
	return global_position + Vector2(-140.0, 0.0)


## 封坛台触发后的现身演出：只做现身与待机，等菸劇台词确认后由 start_fight() 起手。
func begin_intro(pos: Vector2) -> void:
	global_position = pos
	hp = MAX_HP
	phase = 1
	state = State.INTRO
	_state_t = INTRO_TIME
	_flash_t = 0.0
	_stagger_t = 0.0
	_dead_t = 0.0
	_face_id = "intro"
	_face_label = "千面假人"
	_move_cursor = 0
	_move_count = 0
	_dash_hit_done = false
	_slam_telegraph = false
	_slam_center = Vector2.ZERO
	_heal_flash_t = 0.0
	_face_grab_hit_done = false
	_face_grab_pause_time = 0.0
	_face_grab_timer = 0.0
	_face_grab_next_in = randf_range(FACE_GRAB_MIN_INTERVAL, FACE_GRAB_MAX_INTERVAL)
	_moon_timer = 0.0
	_moon_next_in = 8.0
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	set_physics_process(true)
	hp_changed.emit(hp, MAX_HP)
	queue_redraw()


func start_fight() -> void:
	if state != State.INTRO:
		return
	state = State.IDLE
	_state_t = IDLE_TIME
	_move_cursor = 0
	_move_count = 0
	queue_redraw()


## 玩家败或退出预演：立即停掉所有计时/预警/伤害判定并隐藏，不留碰撞或残留提示。
func reset_preview() -> void:
	state = State.HIDDEN
	hp = MAX_HP
	phase = 1
	visible = false
	_state_t = 0.0
	_flash_t = 0.0
	_stagger_t = 0.0
	_dead_t = 0.0
	_dash_hit_done = false
	_slam_telegraph = false
	_slam_center = Vector2.ZERO
	_heal_flash_t = 0.0
	_face_grab_hit_done = false
	_face_grab_pause_time = 0.0
	_face_grab_timer = 0.0
	_moon_timer = 0.0
	process_mode = Node.PROCESS_MODE_DISABLED
	set_physics_process(false)
	queue_redraw()


func is_intro_animating() -> bool:
	return state == State.INTRO


func is_fading() -> bool:
	return state == State.DEAD and visible


func is_slam_telegraph_active() -> bool:
	return _slam_telegraph


func is_spin_warning_active() -> bool:
	return state == State.SPIN_WINDUP


func is_dashing() -> bool:
	return state == State.PLEASED_DASH


func is_output_window() -> bool:
	return state == State.SAD_WINDOW


func get_max_hp() -> float:
	return MAX_HP


func get_phase() -> int:
	return phase


func is_phase_two() -> bool:
	return phase >= 2


## 施法霸体：扑咬（前摇+冲刺）、怒脸砸地（前摇+落锤）与二阶段定则扫击（前摇+出招）全程不受硬直；哀脸/停顿/收招/待机仍允许受击硬直。
func is_super_armored() -> bool:
	return state == State.PLEASED_WINDUP or state == State.PLEASED_DASH or state == State.ANGRY_WINDUP or state == State.ANGRY_IMPACT or state == State.SPIN_WINDUP or state == State.SPIN_ACTIVE or state == State.FACE_GRAB_WINDUP or state == State.FACE_GRAB_DASH or state == State.MOON_WINDUP or state == State.MOON_IMPACT


func get_face_id() -> String:
	return _face_id


func get_face_label() -> String:
	return _face_label


func get_move_count() -> int:
	return _move_count


func get_slam_center() -> Vector2:
	return _slam_center


func get_slam_radius() -> float:
	return SLAM_RADIUS


func get_state_name() -> String:
	return String(State.keys()[state])


func receive_attack(origin: Vector2, dir: Vector2, reach: float, half_arc_deg: float, damage: float) -> bool:
	if state == State.HIDDEN or state == State.DEAD or state == State.INTRO:
		return false
	var to_self := global_position - origin
	var dist := to_self.length()
	if dist > reach + BODY_RADIUS:
		return false
	if dist > 0.01 and dir.length_squared() > 0.0001:
		if dir.normalized().dot(to_self / dist) < cos(deg_to_rad(half_arc_deg)):
			return false
	return take_damage(damage, origin)


func take_damage(amount: float, _from_pos: Vector2 = Vector2.ZERO) -> bool:
	if state == State.HIDDEN or state == State.DEAD or state == State.INTRO:
		return false
	hp = maxf(0.0, hp - amount)
	hp_changed.emit(hp, MAX_HP)
	_flash_t = HIT_FLASH_TIME
	if is_super_armored():
		# 霸体只播闪白，不进入受击硬直、不暂停/重置招式计时、不取消当前招式
		_stagger_t = 0.0
	else:
		_stagger_t = HIT_STAGGER_TIME
	if hp <= 0.0:
		_die()
		return true
	if phase == 1 and hp <= MAX_HP * PHASE2_HP_RATIO:
		_enter_phase_two()
	if phase == 2 and hp > 0.0 and hp <= MAX_HP * PHASE3_HP_RATIO:
		_enter_phase_three()
	return true


## 二阶段定则：血量首次降到 66% 即切换，面具裂开/换色；下一招排入扫击。
func _enter_phase_two() -> void:
	phase = 2
	_move_cursor = 4
	_face_grab_timer = 0.0
	_face_grab_next_in = 0.0
	_stagger_t = 0.0
	phase_changed.emit(2)
	queue_redraw()


func _enter_phase_three() -> void:
	phase = 3
	_move_cursor = 5
	_moon_timer = 0.0
	_moon_next_in = 0.0
	_face_grab_timer = 0.0
	_stagger_t = 0.0
	phase_changed.emit(3)
	queue_redraw()


## 献脸小假人走到身边时的少量回血（不跨过死亡/隐藏/现身状态，不重置阶段）。
func heal(amount: float) -> void:
	if state == State.HIDDEN or state == State.DEAD or state == State.INTRO:
		return
	if hp <= 0.0 or amount <= 0.0:
		return
	var before := hp
	hp = minf(MAX_HP, hp + amount)
	if hp > before:
		_heal_flash_t = HIT_FLASH_TIME
		hp_changed.emit(hp, MAX_HP)
		queue_redraw()


func _die() -> void:
	hp = 0.0
	_slam_telegraph = false
	_slam_center = Vector2.ZERO
	_dash_hit_done = true
	_stagger_t = 0.0
	_slam_telegraph = false
	_moon_timer = 0.0
	moon_warning.emit(false)
	state = State.DEAD
	_dead_t = 0.0
	died.emit()
	queue_redraw()


func _enter_recover(seconds: float) -> void:
	state = State.RECOVER
	_state_t = seconds
	_slam_telegraph = false
	_slam_center = Vector2.ZERO


func _begin_next_move() -> void:
	var cycle := 6 if phase >= 3 else (5 if phase >= 2 else 3)
	var move_id := _move_cursor % cycle
	_move_cursor += 1
	_move_count += 1
	var to_target := _target_pos() - global_position
	if to_target.length() > 0.01:
		_facing_dir = to_target.normalized()
	if phase >= 3 and _moon_timer >= _moon_next_in and move_id != 5:
		move_id = 5
	if phase >= 2 and _face_grab_timer >= _face_grab_next_in and move_id != 4 and move_id != 5:
		move_id = 4
	if move_id == 5:
		_face_id = "moon"
		_face_label = "第二个月亮 · 全屏砸地"
		_moon_timer = 0.0
		_moon_next_in = randf_range(8.0, 12.0)
		_stagger_t = 0.0
		_slam_telegraph = false
		state = State.MOON_WINDUP
		_state_t = MOON_WINDUP_TIME
		moon_warning.emit(true)
	elif move_id == 4:
		_face_id = "grab"
		_face_label = "贴假脸 · 扑抓"
		_dash_dir = _facing_dir
		_face_grab_hit_done = false
		_face_grab_timer = 0.0
		_face_grab_next_in = randf_range(FACE_GRAB_MIN_INTERVAL, FACE_GRAB_MAX_INTERVAL)
		_stagger_t = 0.0
		_slam_telegraph = false
		state = State.FACE_GRAB_WINDUP
		_state_t = FACE_GRAB_WINDUP_TIME
	elif move_id == 0:
		_face_id = "pleased"
		_face_label = "喜脸 · 扑咬"
		_dash_dir = _facing_dir
		_stagger_t = 0.0
		_slam_telegraph = false
		state = State.PLEASED_WINDUP
		_state_t = PLEASED_WINDUP_TIME
	elif move_id == 1:
		_face_id = "angry"
		_face_label = "怒脸 · 砸地"
		_slam_center = global_position + _facing_dir * 64.0
		if _arena_bounds.size.x > 0.0 and _arena_bounds.size.y > 0.0:
			_slam_center.x = clampf(_slam_center.x, _arena_bounds.position.x, _arena_bounds.end.x)
			_slam_center.y = clampf(_slam_center.y, _arena_bounds.position.y, _arena_bounds.end.y)
		else:
			_slam_center.x = clampf(_slam_center.x, 60.0, 1860.0)
			_slam_center.y = clampf(_slam_center.y, 320.0, 1000.0)
		_slam_telegraph = true
		_stagger_t = 0.0
		state = State.ANGRY_WINDUP
		_state_t = ANGRY_WINDUP_TIME
	elif move_id == 3:
		_face_id = "spin"
		_face_label = "定则 · 扫击"
		_dash_hit_done = true
		_slam_telegraph = false
		_stagger_t = 0.0
		state = State.SPIN_WINDUP
		_state_t = SPIN_WINDUP_TIME
	else:
		_face_id = "sad"
		_face_label = "哀脸 · 停顿"
		_slam_telegraph = false
		state = State.SAD_WINDUP
		_state_t = SAD_WINDUP_TIME
	face_changed.emit(_face_id, _face_label, _face_color())
	queue_redraw()


## 招式计时/预警圈/砸地/移动使用真实时间步长：即使引擎因别的命中顿帧降低 time_scale，
## Boss 的前摇→预警圈→砸地→收招仍按真实时间一次走完，不被拖慢或暂停。
func _timing_delta(delta: float) -> float:
	var ts := Engine.time_scale
	if ts > 0.001 and ts < 0.999:
		return delta / ts
	return delta


func _physics_process(delta: float) -> void:
	var dt := _timing_delta(delta)
	queue_redraw()
	if state == State.HIDDEN:
		return
	if state == State.DEAD:
		_dead_t += dt
		if _dead_t >= DEATH_TIME and visible:
			visible = false
			set_physics_process(false)
		return
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - dt)
	if _heal_flash_t > 0.0:
		_heal_flash_t = maxf(0.0, _heal_flash_t - dt)
	if phase >= 2:
		_face_grab_timer += dt
	if phase >= 3:
		_moon_timer += dt
	if _stagger_t > 0.0:
		# 仅非霸体状态（哀脸停顿/收招/待机）会进入短暂受击硬直；霸体招式在 take_damage 里不写 _stagger_t
		_stagger_t = maxf(0.0, _stagger_t - dt)
		return
	match state:
		State.INTRO:
			_state_t = maxf(0.0, _state_t - dt)
		State.IDLE:
			var to_target := _target_pos() - global_position
			var dist := to_target.length()
			if dist > 0.01:
				_facing_dir = to_target / dist
				if dist > PREFERRED_RANGE:
					global_position += _facing_dir * CHASE_SPEED * dt
					_clamp_to_bounds()
			_state_t -= dt
			if _state_t <= 0.0:
				_begin_next_move()
		State.PLEASED_WINDUP:
			_state_t -= dt
			if _state_t <= 0.0:
				state = State.PLEASED_DASH
				_state_t = PLEASED_DASH_TIME
				_dash_hit_done = false
		State.PLEASED_DASH:
			global_position += _dash_dir * PLEASED_DASH_SPEED * dt
			_clamp_to_bounds()
			if not _dash_hit_done:
				if global_position.distance_to(_target_pos()) <= BODY_RADIUS + DASH_HIT_PADDING:
					_dash_hit_done = true
					dash_hit.emit(global_position, PLEASED_DASH_DAMAGE)
					if state != State.PLEASED_DASH:
						return
			_state_t -= dt
			if _state_t <= 0.0:
				_enter_recover(PLEASED_RECOVER_TIME)
		State.ANGRY_WINDUP:
			_state_t -= dt
			if _state_t <= 0.0:
				_slam_telegraph = false
				state = State.ANGRY_IMPACT
				_state_t = ANGRY_IMPACT_TIME
				slam_attack.emit(_slam_center, SLAM_RADIUS, ANGRY_SLAM_DAMAGE)
				if state != State.ANGRY_IMPACT:
					return
		State.ANGRY_IMPACT:
			_state_t -= dt
			if _state_t <= 0.0:
				_enter_recover(ANGRY_RECOVER_TIME)
		State.SPIN_WINDUP:
			_state_t -= dt
			if _state_t <= 0.0:
				state = State.SPIN_ACTIVE
				_state_t = SPIN_ACTIVE_TIME
				spin_attack.emit(global_position, SPIN_RADIUS, SPIN_DAMAGE)
				if state != State.SPIN_ACTIVE:
					return
		State.SPIN_ACTIVE:
			_state_t -= dt
			if _state_t <= 0.0:
				_enter_recover(SPIN_RECOVER_TIME)
		State.FACE_GRAB_WINDUP:
			_state_t -= dt
			if _state_t <= 0.0:
				var to_target := _target_pos() - global_position
				if to_target.length() > 0.01:
					_dash_dir = to_target.normalized()
				_face_grab_hit_done = false
				state = State.FACE_GRAB_DASH
				_state_t = FACE_GRAB_DASH_TIME
		State.FACE_GRAB_DASH:
			global_position += _dash_dir * FACE_GRAB_DASH_SPEED * dt
			_clamp_to_bounds()
			if not _face_grab_hit_done and global_position.distance_to(_target_pos()) <= BODY_RADIUS + FACE_GRAB_HIT_PADDING:
				_face_grab_hit_done = true
				_face_grab_pause_time = FACE_GRAB_HIT_PAUSE
				_face_grab_timer = 0.0
				_face_grab_next_in = randf_range(FACE_GRAB_MIN_INTERVAL, FACE_GRAB_MAX_INTERVAL)
				state = State.FACE_GRAB_PAUSE
				_state_t = _face_grab_pause_time
				face_grab_hit.emit(global_position)
				return
			_state_t -= dt
			if _state_t <= 0.0:
				_face_grab_pause_time = FACE_GRAB_MISS_PAUSE
				state = State.FACE_GRAB_PAUSE
				_state_t = _face_grab_pause_time
				face_grab_miss.emit(global_position)
		State.FACE_GRAB_PAUSE:
			_state_t -= dt
			if _state_t <= 0.0:
				state = State.IDLE
				_state_t = IDLE_TIME
		State.MOON_WINDUP:
			_state_t -= dt
			if _state_t <= 0.0:
				state = State.MOON_IMPACT
				_state_t = MOON_IMPACT_TIME
				moon_warning.emit(false)
				moon_slam.emit(global_position, MOON_RADIUS, MOON_DAMAGE)
				if state != State.MOON_IMPACT:
					return
		State.MOON_IMPACT:
			_state_t -= dt
			if _state_t <= 0.0:
				_enter_recover(MOON_RECOVER_TIME)
		State.SAD_WINDUP:
			_state_t -= dt
			if _state_t <= 0.0:
				state = State.SAD_WINDOW
				_state_t = SAD_WINDOW_TIME
		State.SAD_WINDOW:
			_state_t -= dt
			if _state_t <= 0.0:
				_enter_recover(SAD_RECOVER_TIME)
		State.RECOVER:
			_state_t -= dt
			if _state_t <= 0.0:
				state = State.IDLE
				_state_t = IDLE_TIME


func _face_color() -> Color:
	match _face_id:
		"pleased":
			return Color(0.96, 0.76, 0.34)
		"angry":
			return Color(0.94, 0.36, 0.28)
		"sad":
			return Color(0.52, 0.72, 0.86)
		"spin":
			return Color(0.90, 0.40, 0.28)
		"grab":
			return Color(0.96, 0.32, 0.52)
		"moon":
			return Color(0.92, 0.86, 0.66)
		_:
			return Color(0.84, 0.76, 0.58)


func _draw() -> void:
	if state == State.HIDDEN:
		return
	var fade := 1.0
	if state == State.DEAD:
		fade = clampf(1.0 - _dead_t / DEATH_TIME, 0.0, 1.0)
		if fade <= 0.0:
			return
	if state == State.ANGRY_WINDUP:
		_draw_slam_warning(fade)
	elif state == State.ANGRY_IMPACT:
		_draw_slam_impact(fade)
	if state == State.SPIN_WINDUP:
		_draw_spin_warning(fade)
	elif state == State.SPIN_ACTIVE:
		_draw_spin_impact(fade)
	if state == State.PLEASED_WINDUP:
		_draw_dash_warning(fade)
	if state == State.FACE_GRAB_WINDUP:
		_draw_face_grab_warning(fade)
	if state == State.MOON_WINDUP:
		_draw_moon_warning(fade)
	if state == State.SAD_WINDOW:
		_draw_sad_window(fade)
	var rise := 0.0
	var appear := 1.0
	if state == State.INTRO:
		var intro_k := 1.0 - clampf(_state_t / INTRO_TIME, 0.0, 1.0)
		rise = (1.0 - intro_k) * 18.0
		appear = 0.35 + 0.65 * intro_k
	var body_fade := fade * appear
	draw_circle(Vector2(0.0, 18.0 + rise), 22.0, Color(0.0, 0.0, 0.0, 0.32 * body_fade))
	if phase >= 2 and state != State.DEAD:
		var aura := 0.72 + 0.28 * sin(float(Time.get_ticks_msec()) * 0.006)
		draw_arc(Vector2(0.0, 12.0 + rise), 34.0, 0.0, TAU, 32, Color(0.86, 0.28, 0.22, 0.30 * aura * body_fade), 3.0)
		draw_arc(Vector2(0.0, 12.0 + rise), 44.0, 0.0, TAU, 36, Color(0.70, 0.18, 0.16, 0.16 * aura * body_fade), 2.0)
	var shake := 0.0
	if _stagger_t > 0.0:
		shake = sin(float(Time.get_ticks_msec()) * 0.09) * 2.5
	draw_set_transform(Vector2(shake, rise), 0.0, Vector2.ONE)
	_draw_body(body_fade)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_face_label(body_fade, rise)


func _draw_body(fade: float) -> void:
	var flash := _flash_t > 0.0
	var clay := Color(0.32, 0.27, 0.23, fade)
	var clay_dark := Color(0.16, 0.13, 0.12, fade)
	var mask_base := Color(0.88, 0.83, 0.72, fade).lerp(_face_color(), 0.32)
	if phase >= 2:
		# 二阶段：污红泥身与裂开的暗红面具底色
		clay = clay.lerp(Color(0.34, 0.15, 0.14, fade), 0.42)
		clay_dark = clay_dark.lerp(Color(0.20, 0.08, 0.08, fade), 0.35)
		mask_base = mask_base.lerp(Color(0.72, 0.26, 0.24, fade), 0.30)
	if _heal_flash_t > 0.0 and not flash:
		clay = clay.lerp(Color(0.62, 0.30, 0.26, fade), 0.35)
		mask_base = mask_base.lerp(Color(0.96, 0.66, 0.54, fade), 0.45)
	if flash:
		clay = clay.lerp(Color(1.0, 0.97, 0.88, fade), 0.70)
		mask_base = mask_base.lerp(Color(1.0, 0.98, 0.92, fade), 0.75)
	# 泥身与底边
	draw_rect(Rect2(-18.0, -18.0, 36.0, 36.0), clay)
	draw_rect(Rect2(-18.0, 14.0, 36.0, 5.0), clay_dark)
	draw_line(Vector2(-10.0, -10.0), Vector2(-5.0, 2.0), clay_dark, 2.0)
	draw_line(Vector2(8.0, -4.0), Vector2(13.0, 10.0), clay_dark, 2.0)
	# 肩侧小面具，提示“千面”
	draw_circle(Vector2(-25.0, -8.0), 7.0, mask_base.darkened(0.22))
	draw_circle(Vector2(25.0, -8.0), 7.0, mask_base.darkened(0.30))
	draw_circle(Vector2(-25.0, -9.0), 1.4, clay_dark)
	draw_circle(Vector2(-21.0, -9.0), 1.4, clay_dark)
	draw_circle(Vector2(22.0, -9.0), 1.4, clay_dark)
	draw_circle(Vector2(26.0, -9.0), 1.4, clay_dark)
	# 主面具
	var c := Vector2(0.0, -34.0)
	draw_circle(c + Vector2(2.0, 2.0), 21.0, Color(0.0, 0.0, 0.0, 0.22 * fade))
	draw_circle(c, 20.0, mask_base)
	draw_arc(c, 20.0, 0.0, TAU, 28, Color(0.12, 0.10, 0.09, 0.90 * fade), 2.5)
	_draw_face_features(c, fade)
	if phase >= 3 and state != State.DEAD:
		var arm_col := clay.lerp(Color(0.42, 0.20, 0.18, fade), 0.55)
		var sway := sin(float(Time.get_ticks_msec()) * 0.005) * 6.0
		for side_i in range(2):
			var side: float = -1.0 if side_i == 0 else 1.0
			for j in range(3):
				var y0: float = -8.0 + float(j) * 12.0
				var x1: float = side * (28.0 + float(j) * 8.0)
				var y1: float = y0 - 22.0 + sway * (float(j) + 1.0) * 0.4
				draw_line(Vector2(side * 14.0, y0), Vector2(x1, y1), arm_col, 4.5)
				draw_circle(Vector2(x1, y1), 4.0, mask_base)
		draw_arc(c, 27.0, 0.0, TAU, 32, Color(0.72, 0.18, 0.16, 0.85 * fade), 3.0)
	if phase >= 2 and state != State.DEAD:
		# 二阶段面具碎裂裂纹
		var phase_crack := Color(0.14, 0.05, 0.05, 0.92 * fade)
		draw_polyline(PackedVector2Array([
			c + Vector2(-15.0, -13.0), c + Vector2(-7.0, -4.0),
			c + Vector2(-11.0, 4.0), c + Vector2(-2.0, 14.0)]), phase_crack, 2.2)
		draw_polyline(PackedVector2Array([
			c + Vector2(11.0, -15.0), c + Vector2(5.0, -5.0),
			c + Vector2(12.0, 3.0), c + Vector2(7.0, 12.0)]), phase_crack, 2.0)
		draw_line(c + Vector2(-7.0, -4.0), c + Vector2(5.0, -5.0), phase_crack, 1.6)
	if state == State.DEAD:
		# 泥皮裂开：面具与躯干上的裂纹
		var crack := Color(0.08, 0.06, 0.05, 0.95 * fade)
		draw_polyline(PackedVector2Array([
			c + Vector2(-13.0, -10.0), c + Vector2(-4.0, -2.0),
			c + Vector2(-8.0, 6.0), c + Vector2(3.0, 15.0)]), crack, 2.5)
		draw_polyline(PackedVector2Array([
			c + Vector2(10.0, -15.0), c + Vector2(5.0, -5.0),
			c + Vector2(12.0, 3.0)]), crack, 2.0)
		draw_polyline(PackedVector2Array([
			Vector2(-12.0, -12.0), Vector2(-4.0, -2.0), Vector2(-9.0, 10.0)]), crack, 2.2)
		draw_polyline(PackedVector2Array([
			Vector2(10.0, 4.0), Vector2(4.0, 10.0), Vector2(12.0, 16.0)]), crack, 2.0)


func _draw_face_features(c: Vector2, fade: float) -> void:
	var dark := Color(0.10, 0.08, 0.08, 0.95 * fade)
	if _face_id == "pleased":
		draw_arc(c + Vector2(-7.0, -3.0), 4.5, PI, TAU, 10, dark, 2.2)
		draw_arc(c + Vector2(7.0, -3.0), 4.5, PI, TAU, 10, dark, 2.2)
		draw_arc(c + Vector2(0.0, 3.0), 8.5, 0.0, PI, 14, dark, 2.6)
		draw_circle(c + Vector2(-12.0, 4.0), 3.2, Color(0.92, 0.42, 0.30, 0.35 * fade))
		draw_circle(c + Vector2(12.0, 4.0), 3.2, Color(0.92, 0.42, 0.30, 0.35 * fade))
	elif _face_id == "angry":
		draw_line(c + Vector2(-12.0, -8.0), c + Vector2(-3.0, -3.0), dark, 3.0)
		draw_line(c + Vector2(12.0, -8.0), c + Vector2(3.0, -3.0), dark, 3.0)
		draw_circle(c + Vector2(-7.0, -1.0), 2.4, dark)
		draw_circle(c + Vector2(7.0, -1.0), 2.4, dark)
		draw_arc(c + Vector2(0.0, 10.0), 8.0, PI, TAU, 12, dark, 3.0)
	elif _face_id == "spin":
		draw_line(c + Vector2(-12.0, -8.0), c + Vector2(-3.0, -4.0), dark, 3.0)
		draw_line(c + Vector2(12.0, -8.0), c + Vector2(3.0, -4.0), dark, 3.0)
		draw_circle(c + Vector2(-7.0, -1.0), 2.4, dark)
		draw_circle(c + Vector2(7.0, -1.0), 2.4, dark)
		draw_arc(c + Vector2(0.0, 7.0), 9.0, 0.0, TAU, 16, dark, 2.6)
		draw_arc(c + Vector2(0.0, 7.0), 5.0, 0.0, TAU, 12, dark, 1.8)
	elif _face_id == "moon":
		draw_arc(c, 13.0, 0.0, TAU, 24, Color(0.98, 0.80, 0.52, fade), 2.2)
		draw_circle(c + Vector2(-7.0, -2.0), 2.6, dark)
		draw_circle(c + Vector2(7.0, -2.0), 2.6, dark)
		draw_arc(c + Vector2(0.0, 9.0), 8.0, 0.0, TAU, 16, Color(0.84, 0.24, 0.20, fade), 2.6)
	elif _face_id == "grab":
		draw_line(c + Vector2(-12.0, -9.0), c + Vector2(-3.0, -3.0), dark, 3.0)
		draw_line(c + Vector2(12.0, -9.0), c + Vector2(3.0, -3.0), dark, 3.0)
		draw_circle(c + Vector2(-7.0, 0.0), 2.6, dark)
		draw_circle(c + Vector2(7.0, 0.0), 2.6, dark)
		draw_arc(c + Vector2(0.0, 10.0), 9.0, 0.0, PI, 14, dark, 3.0)
		draw_line(c + Vector2(-8.0, 10.0), c + Vector2(8.0, 10.0), Color(0.96, 0.30, 0.24, fade), 2.0)
	elif _face_id == "sad":
		draw_line(c + Vector2(-12.0, -6.0), c + Vector2(-4.0, -8.0), dark, 2.0)
		draw_line(c + Vector2(12.0, -6.0), c + Vector2(4.0, -8.0), dark, 2.0)
		draw_circle(c + Vector2(-6.0, 0.0), 2.0, dark)
		draw_circle(c + Vector2(6.0, 0.0), 2.0, dark)
		draw_arc(c + Vector2(0.0, 9.0), 5.0, PI, TAU, 10, dark, 2.0)
		draw_circle(c + Vector2(-7.0, 7.0), 2.6, Color(0.62, 0.82, 0.95, 0.80 * fade))
		draw_circle(c + Vector2(7.0, 7.0), 2.6, Color(0.62, 0.82, 0.95, 0.80 * fade))
	else:
		draw_circle(c + Vector2(-6.0, -2.0), 2.0, dark)
		draw_circle(c + Vector2(6.0, -2.0), 2.0, dark)
		draw_line(c + Vector2(-4.0, 8.0), c + Vector2(4.0, 8.0), dark, 2.0)


func _draw_dash_warning(fade: float) -> void:
	var prog := 1.0 - clampf(_state_t / PLEASED_WINDUP_TIME, 0.0, 1.0)
	var length := PLEASED_DASH_SPEED * PLEASED_DASH_TIME
	var side := Vector2(-_dash_dir.y, _dash_dir.x) * 18.0
	var p0 := _dash_dir * 20.0
	var p1 := p0 + _dash_dir * length
	draw_colored_polygon(PackedVector2Array([p0 - side, p1 - side, p1 + side, p0 + side]), Color(0.96, 0.66, 0.28, (0.10 + 0.08 * prog) * fade))
	draw_polyline(PackedVector2Array([p0 - side, p1 - side, p1 + side, p0 + side]), Color(0.96, 0.68, 0.30, (0.42 + 0.34 * prog) * fade), 2.0)
	for i in range(3):
		var k := (float(i) + 0.5) / 3.0
		var c := p0.lerp(p1, k)
		var back := -_dash_dir * 10.0
		draw_polyline(PackedVector2Array([c + back - side * 0.45, c, c + back + side * 0.45]), Color(0.98, 0.78, 0.42, (0.35 + 0.45 * prog) * fade), 2.5)
	_label_outlined("扑咬", p0.lerp(p1, 0.55) + Vector2(0.0, -6.0), 15, Color(0.98, 0.82, 0.48, 0.95 * fade), fade)


func _draw_face_grab_warning(fade: float) -> void:
	var prog := 1.0 - clampf(_state_t / FACE_GRAB_WINDUP_TIME, 0.0, 1.0)
	var length := FACE_GRAB_DASH_SPEED * FACE_GRAB_DASH_TIME
	var side := Vector2(-_dash_dir.y, _dash_dir.x) * 28.0
	var p0 := _dash_dir * 18.0
	var p1 := p0 + _dash_dir * length
	draw_colored_polygon(PackedVector2Array([p0 - side, p1 - side, p1 + side, p0 + side]), Color(0.96, 0.28, 0.48, (0.12 + 0.10 * prog) * fade))
	draw_polyline(PackedVector2Array([p0 - side, p1 - side, p1 + side, p0 + side]), Color(1.0, 0.42, 0.58, (0.50 + 0.36 * prog) * fade), 2.6)
	draw_arc(p1, 20.0 + 8.0 * prog, 0.0, TAU, 24, Color(1.0, 0.50, 0.62, (0.45 + 0.40 * prog) * fade), 3.0)
	_label_outlined("贴假脸", p0.lerp(p1, 0.55) + Vector2(0.0, -12.0), 16, Color(1.0, 0.66, 0.72, 0.96 * fade), fade)


func _draw_moon_warning(fade: float) -> void:
	var prog := 1.0 - clampf(_state_t / MOON_WINDUP_TIME, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.03)
	var mc := Vector2(0.0, -176.0)
	var r := 24.0 + 14.0 * prog
	draw_circle(mc, r + 12.0, Color(0.90, 0.32, 0.28, (0.08 + 0.08 * prog) * fade))
	draw_circle(mc, r, Color(0.96, 0.84, 0.64, (0.65 + 0.30 * prog) * fade))
	draw_arc(mc, r, 0.0, TAU, 32, Color(0.86, 0.20, 0.18, (0.55 + 0.40 * pulse) * fade), 3.0 + 2.0 * prog)
	draw_circle(mc + Vector2(6.0, -4.0), r * 0.82, Color(0.58, 0.12, 0.12, 0.35 * fade))
	if _state_t <= 0.35:
		_label_outlined("第二个月亮", mc + Vector2(0.0, -r - 18.0), 18, Color(1.0, 0.42, 0.34, 0.98 * fade), fade)


func _draw_slam_warning(fade: float) -> void:
	var c := to_local(_slam_center)
	var prog := 1.0 - clampf(_state_t / ANGRY_WINDUP_TIME, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.025)
	var final_warn := _state_t <= SLAM_FINAL_WARN_WINDOW
	draw_circle(c, SLAM_RADIUS, Color(0.92, 0.24 + 0.14 * pulse, 0.18, (0.08 + 0.12 * prog + 0.04 * pulse) * fade))
	draw_arc(c, SLAM_RADIUS, 0.0, TAU, 56, Color(1.0, 0.36 + 0.16 * pulse, 0.24, (0.55 + 0.40 * prog) * fade), 3.0 + 2.0 * prog)
	var inner := SLAM_RADIUS * (0.18 + 0.82 * prog)
	draw_arc(c, inner, 0.0, TAU, 42, Color(1.0, 0.55, 0.36, (0.45 + 0.35 * prog) * fade), 2.0 + 1.5 * prog)
	draw_circle(c, 8.0 + 6.0 * pulse + 6.0 * prog, Color(0.98, 0.42, 0.30, (0.22 + 0.20 * prog) * fade))
	if final_warn:
		var tighten := SLAM_RADIUS * (0.72 + 0.20 * (1.0 - _state_t / SLAM_FINAL_WARN_WINDOW))
		draw_arc(c, tighten, 0.0, TAU, 48, Color(1.0, 0.18, 0.14, (0.75 + 0.20 * pulse) * fade), 5.0)
		draw_circle(c, SLAM_RADIUS, Color(1.0, 0.16, 0.12, (0.10 + 0.08 * pulse) * fade))
		_label_outlined("即将落下", c + Vector2(0.0, SLAM_RADIUS + 24.0), 17, Color(1.0, 0.42, 0.30, 0.98 * fade), fade)
	else:
		_label_outlined("砸地预警", c + Vector2(0.0, SLAM_RADIUS + 24.0), 16, Color(0.98, 0.58, 0.44, 0.95 * fade), fade)


func _draw_slam_impact(fade: float) -> void:
	var c := to_local(_slam_center)
	var prog := 1.0 - clampf(_state_t / ANGRY_IMPACT_TIME, 0.0, 1.0)
	draw_circle(c, SLAM_RADIUS, Color(0.96, 0.52, 0.28, (0.18 - 0.08 * prog) * fade))
	draw_arc(c, SLAM_RADIUS * (0.75 + 0.25 * prog), 0.0, TAU, 56, Color(1.0, 0.78, 0.48, (0.75 - 0.35 * prog) * fade), 5.0)
	draw_arc(c, SLAM_RADIUS * 0.55, 0.0, TAU, 40, Color(1.0, 0.88, 0.62, (0.45 - 0.20 * prog) * fade), 3.0)


## 二阶段定则扫击：以 Boss 为圆心的清晰前摇圈 + 旋转扇形指示；可走出范围、闪避或二段跳躲。
func _draw_spin_warning(fade: float) -> void:
	var prog := 1.0 - clampf(_state_t / SPIN_WINDUP_TIME, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.02)
	draw_circle(Vector2.ZERO, SPIN_RADIUS, Color(0.92, 0.30, 0.24, (0.07 + 0.07 * prog + 0.02 * pulse) * fade))
	draw_arc(Vector2.ZERO, SPIN_RADIUS, 0.0, TAU, 56, Color(1.0, 0.46, 0.32, (0.55 + 0.38 * prog) * fade), 3.0)
	var inner := SPIN_RADIUS * (0.24 + 0.76 * prog)
	draw_arc(Vector2.ZERO, inner, 0.0, TAU, 44, Color(1.0, 0.66, 0.42, 0.46 * fade), 2.0)
	var a0 := float(Time.get_ticks_msec()) * 0.006
	draw_arc(Vector2.ZERO, SPIN_RADIUS - 10.0, a0, a0 + PI * 0.85, 26, Color(1.0, 0.82, 0.48, (0.48 + 0.42 * prog) * fade), 5.0)
	draw_arc(Vector2.ZERO, SPIN_RADIUS - 22.0, a0 + PI, a0 + PI * 1.6, 20, Color(1.0, 0.68, 0.40, (0.36 + 0.30 * prog) * fade), 3.0)
	var label_y := minf(SPIN_RADIUS + 24.0, 862.0 - global_position.y)
	_label_outlined("扫击预警", Vector2(0.0, maxf(96.0, label_y)), 16, Color(1.0, 0.64, 0.48, 0.95 * fade), fade)


func _draw_spin_impact(fade: float) -> void:
	var prog := 1.0 - clampf(_state_t / SPIN_ACTIVE_TIME, 0.0, 1.0)
	var r := SPIN_RADIUS * (0.84 + 0.16 * prog)
	draw_circle(Vector2.ZERO, SPIN_RADIUS, Color(0.96, 0.42, 0.26, (0.20 - 0.10 * prog) * fade))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, Color(1.0, 0.82, 0.50, (0.85 - 0.40 * prog) * fade), 6.0)
	for i in range(2):
		var a := prog * PI + float(i) * PI
		draw_arc(Vector2.ZERO, r - 12.0, a, a + 1.15, 18, Color(1.0, 0.92, 0.70, (0.76 - 0.36 * prog) * fade), 4.0)


func _draw_sad_window(fade: float) -> void:
	var t := 1.0 - clampf(_state_t / SAD_WINDOW_TIME, 0.0, 1.0)
	for i in range(2):
		var k := fposmod(float(i) * 0.5 + t, 1.0)
		var rad := 24.0 + k * 38.0
		draw_arc(Vector2(0.0, 4.0), rad, PI * 0.15, PI * 0.85, 18, Color(0.55, 0.78, 0.95, (1.0 - k) * 0.40 * fade), 2.0)
		draw_arc(Vector2(0.0, 4.0), rad, PI * 1.15, PI * 1.85, 18, Color(0.55, 0.78, 0.95, (1.0 - k) * 0.40 * fade), 2.0)


func _draw_face_label(fade: float, rise: float) -> void:
	if state == State.DEAD:
		return
	var label_col := _face_color()
	label_col.a = 0.95 * fade
	_label_outlined(_face_label, Vector2(0.0, -70.0 + rise), 19, label_col, fade)
	if state == State.SAD_WINDOW:
		_label_outlined("输出窗口", Vector2(0.0, -94.0 + rise), 15, Color(0.72, 0.90, 1.0, 0.95 * fade), fade)


func _label_outlined(text: String, pos: Vector2, font_size: int, color: Color, fade: float) -> void:
	if _font == null:
		return
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var base := Vector2(pos.x - w * 0.5, pos.y)
	var shadow := Color(0.02, 0.02, 0.025, 0.90 * fade)
	draw_string(_font, base + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, shadow)
	draw_string(_font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)