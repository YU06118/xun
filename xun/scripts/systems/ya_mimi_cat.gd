## 雅咪猫节点：程序化像素 + 水墨绘制，六种花色，三态表情（待机/开心/翻脸）。
## 挂在世界实体层附近；不进战斗、不可被攻击。

extends Node2D

var coat: String = "tortoiseshell"
var expression: String = "idle"
var _anim_time: float = 0.0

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
	queue_redraw()


func _palette() -> Dictionary:
	return COAT_PALETTE.get(coat, COAT_PALETTE["tortoiseshell"])


func _draw() -> void:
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


## 小椭圆填充（多边形近似）。
func _filled_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	var seg := 24
	for i in range(seg):
		var a := TAU * float(i) / float(seg)
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, color)
