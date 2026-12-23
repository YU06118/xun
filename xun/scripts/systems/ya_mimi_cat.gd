## 雅咪猫节点：程序化像素 + 水墨绘制，六种花色，三态表情（待机/开心/翻脸）。
## 世界模式：约 24 px 高四足小宠，2 帧跑动、左右翻转、顶撞压缩、14×4 贴地阴影。
## 头像模式（portrait_mode=true）：保留原坐姿大头三表情给对话框头像。
## 挂在世界实体层附近；不进战斗、不可被攻击、不加入物理碰撞层。

extends Node2D

## 世界模式尺寸（世界坐标，供测试/探针核对）。
const WORLD_HEIGHT := 24.0
const WORLD_BODY_WIDTH := 24.0
const WORLD_WIDTH_WITH_TAIL := 32.0
const SHADOW_SIZE := Vector2(14.0, 4.0)
## 世界跑动帧率（2 帧循环）。
const RUN_FPS := 9.0

var coat: String = "tortoiseshell"
var expression: String = "idle"
## 头像模式：true 时走原坐姿大头绘制；世界宠物走 24 px 四足绘制。
var portrait_mode: bool = false
## 世界移动与朝向状态（由玩法系统驱动）。
var velocity: Vector2 = Vector2.ZERO
var moving: bool = false
## 顶撞进度：-1 表示未顶撞；0..1 为 0.15 秒顶撞压缩曲线进度。
var bump_t: float = -1.0
var facing: int = 1:
	set(value):
		facing = -1 if value < 0 else 1
		scale.x = float(facing)

var _anim_time: float = 0.0
## 瞬移墨雾计时：-1 无效果；0..0.25 秒淡出。
var _puff_t: float = -1.0

const COAT_PALETTE: Dictionary = {
	"orange": {"base": Color("#D98B3F"), "patch": Color("#B86A2E"), "belly": Color("#E8B37A")},
	"tortoiseshell": {"base": Color("#9A6242"), "patch": Color("#C97B6A"), "belly": Color("#B98A66")},
	"tabby": {"base": Color("#B79A6A"), "patch": Color("#8A7148"), "belly": Color("#CDB68C")},
	"calico": {"base": Color("#EDE7DA"), "patch": Color("#D98B3F"), "belly": Color("#F4EFE4")},
	"white": {"base": Color("#EDE7DA"), "patch": Color("#CFC7B6"), "belly": Color("#F4EFE4")},
	"black": {"base": Color("#2E2A26"), "patch": Color("#1A1714"), "belly": Color("#3D3833")},
}


func _process(delta: float) -> void:
	_anim_time += delta
	if _puff_t >= 0.0:
		_puff_t += delta
		if _puff_t >= 0.25:
			_puff_t = -1.0
	queue_redraw()


## 供玩法系统/测试设置移动状态：速度、是否跑动、按 velocity.x 翻转。
func set_motion(vel: Vector2) -> void:
	velocity = vel
	moving = vel.length_squared() > 1.0
	if absf(vel.x) > 1.0:
		facing = 1 if vel.x > 0.0 else -1


## 供玩法系统设置顶撞压缩进度（0..1）；传 -1 结束顶撞。
func set_bump_progress(t: float) -> void:
	bump_t = t


## 瞬移到主角身后时的一小团墨雾。
func play_teleport_puff() -> void:
	_puff_t = 0.0


## 头像/世界模式切换（头像在加入场景前设置，不影响世界猫）。
func set_portrait_mode(enabled: bool) -> void:
	portrait_mode = enabled


func world_height_px() -> float:
	return WORLD_HEIGHT


func world_screen_height(zoom: float) -> float:
	return WORLD_HEIGHT * zoom


func _palette() -> Dictionary:
	return COAT_PALETTE.get(coat, COAT_PALETTE["tortoiseshell"])


func _draw() -> void:
	if portrait_mode:
		_draw_portrait()
	else:
		_draw_world()


# ============================ 头像模式（原坐姿大头三表情） ============================

func _draw_portrait() -> void:
	var pal := _palette()
	var base: Color = pal["base"]
	var patch: Color = pal["patch"]
	var belly: Color = pal["belly"]
	var bob: float = sin(_anim_time * 1.8) * 1.5

	# 脚底阴影
	_filled_ellipse(Vector2(0, 30 + bob), Vector2(26, 7), Color(0.0, 0.0, 0.0, 0.35))

	# 尾巴（蜷在身侧，按花色分段）
	draw_arc(Vector2(-24, 18 + bob), 16.0, PI * 0.2, PI * 1.2, 12, patch, 4.0)

	# 坐姿身体
	_filled_ellipse(Vector2(0, 10 + bob), Vector2(22, 24), base)
	# 胸腹浅色
	_filled_ellipse(Vector2(0, 16 + bob), Vector2(12, 16), belly)

	# 耳朵（翻脸时压平）
	var ear_tilt := 0.0
	if expression == "angry":
		ear_tilt = 0.5
	_draw_ear(Vector2(-13, -22 + bob), -1.0, ear_tilt, base, patch)
	_draw_ear(Vector2(13, -22 + bob), 1.0, ear_tilt, base, patch)

	# 头
	var head := Vector2(0, -12 + bob)
	_filled_ellipse(head, Vector2(19, 17), base)
	# 花色斑块
	if coat == "tortoiseshell" or coat == "calico":
		_filled_ellipse(head + Vector2(-7, -4), Vector2(7, 6), patch)
	elif coat == "tabby":
		for i in range(3):
			draw_line(head + Vector2(-6 + i * 6, -12), head + Vector2(-6 + i * 6, -6), patch, 2.0)
	elif coat == "orange":
		_filled_ellipse(head + Vector2(8, -5), Vector2(6, 5), patch)

	# 表情
	match expression:
		"happy":
			_draw_happy_eyes(head)
		"angry":
			_draw_angry_eyes(head)
		_:
			_draw_idle_eyes(head)

	# 鼻子 + 嘴
	var nose := head + Vector2(0, 4)
	draw_rect(Rect2(nose - Vector2(2, 1.5), Vector2(4, 3)), Color("#8A3B3B"))
	# 胡须
	var whisker_col := Color(0.92, 0.90, 0.84, 0.8)
	for side in [-1, 1]:
		draw_line(head + Vector2(4 * side, 2), head + Vector2(16 * side, 0), whisker_col, 1.2)
		draw_line(head + Vector2(4 * side, 5), head + Vector2(15 * side, 6), whisker_col, 1.2)


func _draw_ear(pos: Vector2, side: float, tilt: float, base: Color, patch: Color) -> void:
	var spread := 1.0 - tilt
	var pts := PackedVector2Array([
		pos + Vector2(-6 * side, 0),
		pos + Vector2(-10 * side * spread, -12 * spread),
		pos + Vector2(2 * side * spread, -9 * spread),
	])
	draw_colored_polygon(pts, base)
	draw_polyline(pts, patch, 1.2)


func _draw_idle_eyes(head: Vector2) -> void:
	var eye_col := Color("#1A1714")
	for side in [-1, 1]:
		var e := head + Vector2(7 * side, -1)
		_filled_ellipse(e, Vector2(3.0, 3.4), eye_col)
		draw_circle(e + Vector2(-1, -1), 0.8, Color(1, 1, 1, 0.85))


func _draw_happy_eyes(head: Vector2) -> void:
	var line_col := Color("#1A1714")
	for side in [-1, 1]:
		var e := head + Vector2(7 * side, -1)
		draw_arc(e, 4.0, PI * 1.15, PI * 1.85, 8, line_col, 2.0)


func _draw_angry_eyes(head: Vector2) -> void:
	var eye_col := Color("#1A1714")
	var brow_col := Color("#3A2A22")
	for side in [-1, 1]:
		var e := head + Vector2(7 * side, -1)
		# 斜压眉
		draw_line(e + Vector2(-4 * side, -4), e + Vector2(3 * side, -2), brow_col, 2.0)
		_filled_ellipse(e, Vector2(2.4, 2.0), eye_col)


# ============================ 世界模式（24 px 四足小宠） ============================

func _draw_world() -> void:
	var pal := _palette()
	var base: Color = pal["base"]
	var patch: Color = pal["patch"]
	var belly: Color = pal["belly"]
	var far_leg_col := base.darkened(0.28)
	var eye_col := Color("#1A1714")

	# 14×4 贴地阴影：固定在脚底，不随身体起伏/顶撞变化。
	_filled_ellipse(Vector2.ZERO, SHADOW_SIZE * 0.5, Color(0.0, 0.0, 0.0, 0.30))

	# 顶撞压缩回弹：1.08 → 0.94 → 1.0，围绕脚底基线缩放。
	var squash := 1.0
	if bump_t >= 0.0:
		var t := clampf(bump_t, 0.0, 1.0)
		if t < 0.5:
			squash = lerpf(1.08, 0.94, t / 0.5)
		else:
			squash = lerpf(0.94, 1.0, (t - 0.5) / 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(squash, squash))

	# 身体起伏：待机 1 px 慢起伏；跑动 1 px 小碎步弹跳；开心小跳。
	var bob := 0.0
	if moving:
		bob = -absf(sin(_anim_time * RUN_FPS * PI)) * 1.0
	elif expression == "happy":
		bob = -absf(sin(_anim_time * 4.5)) * 1.8
	else:
		bob = -absf(sin(_anim_time * TAU / 1.6)) * 1.0

	# 尾巴：上翘在身后，摆 1 px。
	var tail_sway := sin(_anim_time * (RUN_FPS * PI if moving else TAU / 1.6)) * 1.0
	var tail_pts := PackedVector2Array([
		Vector2(-9.0, -11.0 + bob),
		Vector2(-13.0, -14.0 + bob),
		Vector2(-15.5 + tail_sway, -18.0 + bob),
		Vector2(-14.0 + tail_sway, -21.0 + bob),
	])
	draw_polyline(tail_pts, patch, 2.6)
	draw_circle(tail_pts[3], 1.3, patch)

	# 四条短腿：2 帧交替；A 帧前腿向前、后腿向后，B 帧相反。
	var run_frame := int(floor(_anim_time * RUN_FPS)) % 2
	var front_off := 2.0 if (moving and run_frame == 0) else (-2.0 if moving else 0.0)
	var back_off := -2.0 if (moving and run_frame == 0) else (2.0 if moving else 0.0)
	var leg_top := -6.0 + bob
	var leg_bottom := 0.0 + bob * 0.35
	# 远侧腿先画（深色）
	draw_line(Vector2(-6.0 + back_off * 0.6, leg_top), Vector2(-6.0 + back_off * 0.6, leg_bottom), far_leg_col, 2.4)
	draw_line(Vector2(4.0 + front_off * 0.6, leg_top), Vector2(4.0 + front_off * 0.6, leg_bottom), far_leg_col, 2.4)
	# 近侧腿
	draw_line(Vector2(-2.0 + back_off, leg_top), Vector2(-2.0 + back_off, leg_bottom), base, 2.6)
	draw_line(Vector2(8.0 + front_off, leg_top), Vector2(8.0 + front_off, leg_bottom), base, 2.6)

	# 身体：小身体 21 px 宽，胸腹浅色。
	var body_center := Vector2(-1.0, -10.5 + bob)
	_filled_ellipse(body_center, Vector2(10.5, 6.5), base)
	_filled_ellipse(Vector2(0.5, -8.8 + bob), Vector2(6.5, 3.2), belly)
	_draw_world_body_patch(coat, patch, bob)

	# 耳朵：画在头前，翻脸时压平；耳尖约在 y=-24。
	var ear_tip_y := -21.5 if expression == "angry" else -24.0
	var ear_tip_y2 := -21.0 if expression == "angry" else -23.8
	draw_colored_polygon(PackedVector2Array([
		Vector2(3.0, -20.5 + bob), Vector2(2.0, ear_tip_y + bob), Vector2(7.0, -21.0 + bob)
	]), base)
	draw_colored_polygon(PackedVector2Array([
		Vector2(8.5, -21.0 + bob), Vector2(10.5, ear_tip_y2 + bob), Vector2(13.0, -19.0 + bob)
	]), base)
	draw_line(Vector2(3.3, -21.5 + bob), Vector2(3.0, ear_tip_y + 0.8 + bob), patch, 1.0)

	# 大头：约 16 px 宽，侧视略偏右。
	var head := Vector2(7.0, -15.0 + bob)
	_filled_ellipse(head, Vector2(8.2, 7.0), base)
	_filled_ellipse(Vector2(11.0, -13.2 + bob), Vector2(4.2, 3.0), belly)
	_draw_world_head_patch(coat, patch, bob)

	# 表情：世界模式只做简化眼睛/眉/嘴，精细三表情留给头像。
	var eye_a := Vector2(8.8, -16.6 + bob)
	var eye_b := Vector2(12.6, -16.6 + bob)
	match expression:
		"happy":
			draw_arc(eye_a, 1.5, PI * 1.1, PI * 1.9, 6, eye_col, 1.2)
			draw_arc(eye_b, 1.5, PI * 1.1, PI * 1.9, 6, eye_col, 1.2)
		"angry":
			var brow_col := Color("#3A2A22")
			draw_line(eye_a + Vector2(-1.8, -2.0), eye_a + Vector2(1.4, -0.6), brow_col, 1.4)
			draw_line(eye_b + Vector2(-1.4, -0.6), eye_b + Vector2(1.8, -2.0), brow_col, 1.4)
			_filled_ellipse(eye_a, Vector2(0.9, 0.8), eye_col)
			_filled_ellipse(eye_b, Vector2(0.9, 0.8), eye_col)
		_:
			_filled_ellipse(eye_a, Vector2(1.15, 1.25), eye_col)
			_filled_ellipse(eye_b, Vector2(1.15, 1.25), eye_col)
			draw_circle(eye_a + Vector2(-0.35, -0.35), 0.35, Color(1, 1, 1, 0.85))
			draw_circle(eye_b + Vector2(-0.35, -0.35), 0.35, Color(1, 1, 1, 0.85))

	# 鼻子 + 胡须
	draw_rect(Rect2(Vector2(14.2, -14.8 + bob), Vector2(1.4, 1.2)), Color("#8A3B3B"))
	var whisker_col := Color(0.92, 0.90, 0.84, 0.65)
	draw_line(Vector2(14.0, -13.4 + bob), Vector2(15.4, -12.8 + bob), whisker_col, 0.8)
	draw_line(Vector2(14.0, -13.0 + bob), Vector2(15.2, -11.8 + bob), whisker_col, 0.8)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if _puff_t >= 0.0:
		var a: float = 1.0 - clampf(_puff_t / 0.25, 0.0, 1.0)
		var ink := Color(0.12, 0.10, 0.09, 0.32 * a)
		_filled_ellipse(Vector2(-7.0, -9.0), Vector2(4.5, 3.8), ink)
		_filled_ellipse(Vector2(6.0, -6.0), Vector2(4.0, 3.2), ink)
		_filled_ellipse(Vector2(-1.0, -15.0), Vector2(3.6, 3.0), ink)


func _draw_world_body_patch(coat_name: String, patch: Color, bob: float) -> void:
	match coat_name:
		"tortoiseshell", "calico":
			_filled_ellipse(Vector2(-4.0, -11.5 + bob), Vector2(4.5, 3.4), patch)
		"orange":
			_filled_ellipse(Vector2(-3.0, -12.0 + bob), Vector2(4.0, 2.5), patch)
		"tabby":
			for i in range(3):
				var x := -7.0 + i * 3.0
				draw_line(Vector2(x, -15.0 + bob), Vector2(x + 1.0, -10.5 + bob), patch, 1.3)
		"black":
			_filled_ellipse(Vector2(-4.0, -12.0 + bob), Vector2(4.0, 3.0), patch)
		_:
			pass


func _draw_world_head_patch(coat_name: String, patch: Color, bob: float) -> void:
	match coat_name:
		"tortoiseshell", "calico":
			_filled_ellipse(Vector2(4.5, -18.2 + bob), Vector2(3.4, 2.6), patch)
		"orange":
			_filled_ellipse(Vector2(10.8, -17.2 + bob), Vector2(2.8, 2.2), patch)
		"tabby":
			for i in range(3):
				var x := 3.0 + i * 2.4
				draw_line(Vector2(x, -21.2 + bob), Vector2(x + 0.8, -17.8 + bob), patch, 1.1)
		_:
			pass


## 小椭圆填充（多边形近似）。
func _filled_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	var seg := 24
	for i in range(seg):
		var a := TAU * float(i) / float(seg)
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, color)