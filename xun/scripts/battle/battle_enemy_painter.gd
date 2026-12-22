extends RefCounted
## 《醺》敌人精细程序化绘制（无 class_name，由 battle_enemy.gd preload）。
## 按敌人类型绘制有辨识度的造型：
##   scarecrow 田埂假人（斗笠/麻布头/草束/红纸符/十字木架）
##   straw_king 稻草大王（草冠/巨躯/多重草臂/红披风/竹骨）
##   lotus 藕鬼（藕节臂/莲蓬头/泥浆滴落）
##   skinchanger 借皮客（披皮/缝线/手持面具/剥落皮边）
##   crier 哭丧傀（白孝帽/长袖/泪痕/招魂幡）
##   boss 千面假人（巨面/六臂/鎏金角/酒红袍）
##   其余为通用山野精怪。
## 所有颜色取自六色板及同色明暗阶；坐标系以敌人节点原点为中心，脚底在 y=+r*0.95。

const HdEnemyPainter := preload("res://scripts/battle/hd_enemy_painter.gd")

const MOON := Color("#E8E4D8")
const WINE := Color("#8C2F32")
const GOLD := Color("#B08D57")
const GOLD_L := Color("#D9BD85")
const GOLD_D := Color("#7A5C38")
const INK := Color("#141414")
const TEAL := Color("#5C7A80")
const MIST := Color("#9AA3A3")

const STRAW := Color("#C2A566")
const STRAW_D := Color("#8E7444")
const STRAW_L := Color("#E2C98D")
const BURLAP := Color("#A88F67")
const BURLAP_D := Color("#74603F")
const WOOD := Color("#4A3A2A")
const WOOD_L := Color("#6B5440")
const ROPE := Color("#7C6848")
const RED_PAPER := Color("#9C2F2E")


static func _t(col: Color, flash: float) -> Color:
	if flash <= 0.001:
		return col
	return col.lerp(Color(1.0, 0.98, 0.92, col.a), clampf(flash, 0.0, 1.0) * 0.8)


static func ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, points: int = 22) -> void:
	var pts := PackedVector2Array()
	for i in points:
		var a: float = TAU * float(i) / float(points)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, color)


static func ellipse_line(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, width: float = 1.0, points: int = 20) -> void:
	var pts := PackedVector2Array()
	for i in points + 1:
		var a: float = TAU * float(i) / float(points)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_polyline(pts, color, width, true)


static func poly(ci: CanvasItem, pts: Array, color: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), color)


static func _shadow(ci: CanvasItem, r: float) -> void:
	# 多层脚底影（外淡内实）
	ellipse(ci, Vector2(0.0, r * 0.98), r * 1.25, r * 0.46, Color(0.0, 0.0, 0.0, 0.18), 22)
	ellipse(ci, Vector2(0.0, r * 0.96), r * 1.0, r * 0.36, Color(0.0, 0.0, 0.0, 0.32), 20)
	ellipse(ci, Vector2(0.0, r * 0.94), r * 0.66, r * 0.24, Color(0.0, 0.0, 0.0, 0.42), 16)


## 入口：绘制一个敌人。key 为敌人类别（scarecrow/straw_king/lotus/skinchanger/crier/boss/default）。
## enemy_id/attack/hit_flash 为 HD 像素绘制补充参数；缺省回退旧表现。
static func draw_enemy(ci: CanvasItem, key: String, r: float, is_boss: bool, kind: String, phase: int,
		walk: float, windup: float, flash: float, time: float, facing: float,
		enemy_id := "", attack := 0.0, hit_flash := 0.0) -> void:
	_shadow(ci, r)
	var bob: float = sin(walk) * r * 0.06
	var dir: float = 1.0 if facing >= 0.0 else -1.0
	# HD 像素：已出图 id 由 HdEnemyPainter 绘制；未出图或开关关闭回退下方旧程序化绘制。
	if HdEnemyPainter.draw_enemy(ci, enemy_id, key, r, is_boss, kind, phase, walk, windup, flash, time, facing, bob, attack, hit_flash):
		if flash > 0.0:
			ellipse(ci, Vector2(0.0, -r * 0.4), r * 1.25, r * 1.5, Color(1.0, 0.96, 0.88, 0.20 * flash), 24)
		return
	match key:
		"straw_king":
			_draw_straw_king(ci, r, walk, windup, flash, time, dir, bob)
		"scarecrow":
			_draw_scarecrow(ci, r, walk, windup, flash, time, dir, bob)
		"lotus":
			_draw_lotus(ci, r, walk, windup, flash, time, dir, bob)
		"skinchanger":
			_draw_skinchanger(ci, r, walk, windup, flash, time, dir, bob)
		"crier":
			_draw_crier(ci, r, walk, windup, flash, time, dir, bob)
		"boss":
			_draw_boss(ci, r, phase, walk, windup, flash, time, dir, bob)
		_:
			_draw_fallback(ci, r, is_boss, kind, walk, windup, flash, time, dir, bob)
	if flash > 0.02:
		ellipse(ci, Vector2(0.0, -r * 0.4), r * 1.25, r * 1.5, Color(1.0, 0.96, 0.88, 0.20 * flash), 24)


static func _windup_arc(ci: CanvasItem, r: float, windup: float, time: float, color: Color = Color(0.93, 0.72, 0.30)) -> void:
	if windup < 0.0:
		return
	var pulse: float = 0.5 + 0.5 * sin(time * 22.0 + windup * 18.0)
	var rr: float = r + 10.0 + pulse * 5.0
	ellipse_line(ci, Vector2(0.0, 0.0), rr, rr * 0.6, Color(color.r, color.g, color.b, 0.85), 3.0, 28)
	ellipse_line(ci, Vector2(0.0, 0.0), rr * 0.78, rr * 0.46, Color(color.r, color.g, color.b, 0.38), 1.6, 24)


## 攻击预警三角符号（由 battle_enemy.gd 在名字/血条下方、造型之上方调用）。
static func draw_windup_triangle(ci: CanvasItem, tip: Vector2, pulse: float = 0.0) -> void:
	poly(ci, [tip, tip + Vector2(-7.0, 12.0), tip + Vector2(7.0, 12.0)], Color(0.96, 0.82, 0.42, 0.95))
	poly(ci, [tip, tip + Vector2(-2.2, 12.0), tip + Vector2(2.2, 12.0)], Color(0.12, 0.09, 0.08, 0.95))
	ci.draw_rect(Rect2(tip + Vector2(-1.3, 4.2), Vector2(2.6, 4.6)), Color(0.12, 0.09, 0.08, 0.95))
	if pulse > 0.01:
		ellipse_line(ci, tip + Vector2(0.0, 6.0), 10.0 + pulse * 4.0, 10.0 + pulse * 4.0, Color(0.98, 0.86, 0.5, 0.35 * pulse), 1.6, 14)


# ————————————————————————————— 田埂假人（scarecrow） —————————————————————————————
static func _draw_scarecrow(ci: CanvasItem, r: float, walk: float, windup: float, flash: float, time: float, dir: float, bob: float) -> void:
	var c_straw := _t(STRAW, flash)
	var c_straw_d := _t(STRAW_D, flash)
	var c_straw_l := _t(STRAW_L, flash)
	var c_burlap := _t(BURLAP, flash)
	var c_burlap_d := _t(BURLAP_D, flash)
	var c_wood := _t(WOOD, flash)
	var c_wood_l := _t(WOOD_L, flash)
	var c_rope := _t(ROPE, flash)
	var c_red := _t(RED_PAPER, flash)

	var sway: float = sin(walk) * 0.06 + sin(time * 1.4) * 0.03
	var y := -bob
	# 十字木架（竖杆 + 横杆）
	ci.draw_line(Vector2(0.0, r * 0.92 + y), Vector2(0.0, -r * 0.62 + y), c_wood, r * 0.16, true)
	ci.draw_line(Vector2(-2.0, r * 0.92 + y), Vector2(-2.0, -r * 0.62 + y), c_wood_l, r * 0.05, true)
	ci.draw_line(Vector2(-r * 0.86 + sway * 12.0, -r * 0.42 + y), Vector2(r * 0.86 + sway * 12.0, -r * 0.46 + y), c_wood, r * 0.13, true)
	ci.draw_line(Vector2(-r * 0.8 + sway * 12.0, -r * 0.46 + y), Vector2(r * 0.8 + sway * 12.0, -r * 0.49 + y), c_wood_l, r * 0.04, true)
	# 横杆两端旧布破袖
	poly(ci, [Vector2(-r * 0.9 + sway * 10.0, -r * 0.52 + y), Vector2(-r * 1.28 + sway * 16.0, -r * 0.34 + y),
		Vector2(-r * 1.16 + sway * 16.0, -r * 0.02 + y), Vector2(-r * 0.86 + sway * 10.0, -r * 0.08 + y)], Color(0.28, 0.30, 0.30, 0.95))
	poly(ci, [Vector2(r * 0.9 + sway * 10.0, -r * 0.52 + y), Vector2(r * 1.26 + sway * 16.0, -r * 0.32 + y),
		Vector2(r * 1.12 + sway * 16.0, -r * 0.02 + y), Vector2(r * 0.86 + sway * 10.0, -r * 0.08 + y)], Color(0.24, 0.26, 0.27, 0.95))
	# 袖口流出的稻草
	for i in 3:
		var sx: float = -r * 1.18 + float(i) * r * 0.09
		ci.draw_line(Vector2(sx + sway * 16.0, -r * 0.06 + y), Vector2(sx - r * 0.12 + sway * 20.0, r * 0.26 + float(i) * 2.0 + y), c_straw_d, r * 0.07, true)
		ci.draw_line(Vector2(-sx + sway * 16.0, -r * 0.06 + y), Vector2(-sx + r * 0.1 + sway * 20.0, r * 0.22 + float(i) * 2.0 + y), c_straw, r * 0.06, true)
	# 稻草裙摆（多束草绳束起，下缘参差）
	for i in 7:
		var f: float = float(i) / 6.0
		var x0: float = lerpf(-r * 0.55, r * 0.55, f)
		var len_i: float = r * (0.62 + 0.16 * sin(float(i) * 2.1 + 1.2))
		var sway2: float = sway * (10.0 + float(i) * 2.0)
		ci.draw_line(Vector2(x0 * 0.8, -r * 0.28 + y), Vector2(x0 + sway2, -r * 0.28 + len_i + y), c_straw_d if i % 2 == 0 else c_straw, r * 0.16, true)
		ci.draw_line(Vector2(x0 * 0.8 - 1.5, -r * 0.28 + y), Vector2(x0 + sway2 - 1.5, -r * 0.28 + len_i * 0.9 + y), c_straw_l, r * 0.05, true)
	# 草束腰绳
	ci.draw_rect(Rect2(-r * 0.56, -r * 0.46 + y, r * 1.12, r * 0.18), c_rope)
	ci.draw_rect(Rect2(-r * 0.56, -r * 0.46 + y, r * 1.12, r * 0.05), Color(0.62, 0.52, 0.36, 0.9))
	for i in 4:
		ci.draw_line(Vector2(-r * 0.4 + float(i) * r * 0.27, -r * 0.46 + y), Vector2(-r * 0.4 + float(i) * r * 0.27 + 1.0, -r * 0.28 + y), Color(0.24, 0.20, 0.14, 0.7), 1.2, true)
	# 躯干麻布衣（肩宽、下摆撕口）
	poly(ci, [Vector2(-r * 0.62, -r * 0.72 + y), Vector2(r * 0.62, -r * 0.72 + y), Vector2(r * 0.72, -r * 0.30 + y), Vector2(-r * 0.72, -r * 0.30 + y)], c_burlap)
	poly(ci, [Vector2(-r * 0.62, -r * 0.72 + y), Vector2(-r * 0.16, -r * 0.72 + y), Vector2(-r * 0.2, -r * 0.30 + y), Vector2(-r * 0.72, -r * 0.30 + y)], c_burlap_d)
	# 麻布补丁与缝线
	ci.draw_rect(Rect2(r * 0.12, -r * 0.62 + y, r * 0.32, r * 0.22), Color(0.42, 0.34, 0.24, 0.85))
	for i in 3:
		ci.draw_line(Vector2(r * 0.16 + float(i) * r * 0.1, -r * 0.62 + y), Vector2(r * 0.16 + float(i) * r * 0.1, -r * 0.5 + y), Color(0.78, 0.68, 0.5, 0.7), 1.0, true)
	# 胸前红纸符
	ci.draw_rect(Rect2(-r * 0.22, -r * 0.66 + y, r * 0.34, r * 0.44), c_red)
	ci.draw_rect(Rect2(-r * 0.22, -r * 0.66 + y, r * 0.34, r * 0.06), Color(0.7, 0.2, 0.2, 0.9))
	ci.draw_line(Vector2(-r * 0.06, -r * 0.58 + y), Vector2(-r * 0.06, -r * 0.28 + y), Color(0.94, 0.86, 0.7, 0.85), 1.4, true)
	ci.draw_line(Vector2(-r * 0.16, -r * 0.5 + y), Vector2(r * 0.04, -r * 0.5 + y), Color(0.94, 0.86, 0.7, 0.85), 1.2, true)
	ci.draw_line(Vector2(-r * 0.14, -r * 0.42 + y), Vector2(r * 0.02, -r * 0.42 + y), Color(0.94, 0.86, 0.7, 0.85), 1.2, true)
	ci.draw_line(Vector2(-r * 0.06, -r * 0.36 + y), Vector2(r * 0.04, -r * 0.32 + y), Color(0.94, 0.86, 0.7, 0.85), 1.2, true)

	# —— 头：粗麻布袋 + 缝线五官 + 斗笠 ——
	var hc := Vector2(0.0, -r * 1.02 + y)
	# 麻布袋头
	ellipse(ci, hc, r * 0.5, r * 0.52, c_burlap)
	ellipse(ci, hc + Vector2(-r * 0.12, r * 0.04), r * 0.36, r * 0.44, c_burlap_d)
	ellipse(ci, hc + Vector2(r * 0.1, -r * 0.08), r * 0.32, r * 0.36, c_burlap)
	# 袋口扎绳（颈）
	ci.draw_line(hc + Vector2(-r * 0.3, r * 0.44), hc + Vector2(r * 0.3, r * 0.44), c_rope, r * 0.12, true)
	# 缝线眼睛（× 形）与咧开的嘴
	for s in [-1.0, 1.0]:
		var ec: Vector2 = hc + Vector2(r * 0.17 * s, -r * 0.08)
		ci.draw_line(ec + Vector2(-r * 0.1, -r * 0.1), ec + Vector2(r * 0.1, r * 0.1), Color(0.1, 0.08, 0.07, 0.95), 2.0, true)
		ci.draw_line(ec + Vector2(r * 0.1, -r * 0.1), ec + Vector2(-r * 0.1, r * 0.1), Color(0.1, 0.08, 0.07, 0.95), 2.0, true)
		ci.draw_circle(ec, 1.3, Color(0.78, 0.22, 0.2, 0.85))
	# 嘴（缝合线 + 竖针脚）
	ci.draw_line(hc + Vector2(-r * 0.24, r * 0.18), hc + Vector2(r * 0.24, r * 0.18), Color(0.1, 0.08, 0.07, 0.95), 1.8, true)
	for i in 5:
		var mx: float = -r * 0.2 + float(i) * r * 0.1
		ci.draw_line(hc + Vector2(mx, r * 0.1), hc + Vector2(mx, r * 0.26), Color(0.14, 0.1, 0.08, 0.9), 1.2, true)
	# 斗笠（竹编：宽檐 + 锥顶 + 编织纹 + 红绳）
	var hat_y: float = hc.y - r * 0.3
	poly(ci, [Vector2(-r * 0.82, hat_y), Vector2(-r * 0.62, hat_y - r * 0.12), Vector2(-r * 0.26, hat_y - r * 0.5), Vector2(r * 0.26, hat_y - r * 0.5),
		Vector2(r * 0.62, hat_y - r * 0.12), Vector2(r * 0.82, hat_y)], Color("#B79B63"))
	poly(ci, [Vector2(-r * 0.82, hat_y), Vector2(-r * 0.62, hat_y - r * 0.12), Vector2(r * 0.0, hat_y - r * 0.14), Vector2(r * 0.0, hat_y)], Color("#8F7646"))
	poly(ci, [Vector2(-r * 0.26, hat_y - r * 0.5), Vector2(r * 0.26, hat_y - r * 0.5), Vector2(r * 0.1, hat_y - r * 0.56), Vector2(-r * 0.1, hat_y - r * 0.56)], Color("#D6BD86"))
	for i in 4:
		var yy: float = hat_y - r * 0.1 - float(i) * r * 0.1
		var ww: float = r * (0.62 - float(i) * 0.11)
		ci.draw_line(Vector2(-ww, yy), Vector2(ww, yy), Color(0.34, 0.26, 0.15, 0.55), 1.0, true)
	for i in 5:
		var f2: float = float(i) / 4.0
		ci.draw_line(Vector2(lerpf(-r * 0.5, 0.0, f2), hat_y - r * 0.1), Vector2(lerpf(-r * 0.22, 0.0, f2), hat_y - r * 0.48), Color(0.34, 0.26, 0.15, 0.4), 1.0, true)
		ci.draw_line(Vector2(lerpf(r * 0.5, 0.0, f2), hat_y - r * 0.1), Vector2(lerpf(r * 0.22, 0.0, f2), hat_y - r * 0.48), Color(0.34, 0.26, 0.15, 0.4), 1.0, true)
	ci.draw_arc(Vector2(0.0, hat_y), r * 0.76, deg_to_rad(8.0), deg_to_rad(172.0), 18, Color(0.28, 0.2, 0.12, 0.7), 1.6, true)
	# 帽下红绳系带
	ci.draw_line(hc + Vector2(-r * 0.44, -r * 0.06), hc + Vector2(-r * 0.3, r * 0.42), c_red, 1.6, true)
	ci.draw_line(hc + Vector2(r * 0.44, -r * 0.06), hc + Vector2(r * 0.3, r * 0.42), c_red, 1.6, true)
	# 斗笠下露出的草束头发
	for i in 4:
		var hx: float = (-1.5 + float(i)) * r * 0.2
		ci.draw_line(Vector2(hx, hat_y + 2.0), Vector2(hx * 1.2 + dir * r * 0.08, hat_y + r * 0.22), c_straw_d, r * 0.06, true)

	# 攻击前摇：假人抬臂横扫（前倾 + 黄色环）
	if windup >= 0.0:
		var tilt: float = 1.0 - clampf(windup / 0.28, 0.0, 1.0)
		ci.draw_line(Vector2(r * 0.86, -r * 0.46 + y), Vector2(r * (1.15 + 0.25 * tilt), -r * (0.3 + 0.55 * (1.0 - tilt)) + y), c_straw, r * 0.18, true)
		ci.draw_line(Vector2(r * 1.15 + r * 0.25 * tilt, -r * 0.3 - r * 0.55 * (1.0 - tilt) + y), Vector2(r * 1.6, -r * 0.42 + y - 6.0 * tilt), c_straw_l, r * 0.1, true)
	_windup_arc(ci, r, windup, time)


# ————————————————————————————— 稻草大王（straw_king, elite） —————————————————————————————
static func _draw_straw_king(ci: CanvasItem, r: float, walk: float, windup: float, flash: float, time: float, dir: float, bob: float) -> void:
	var c_straw := _t(STRAW, flash)
	var c_straw_d := _t(STRAW_D, flash)
	var c_straw_l := _t(STRAW_L, flash)
	var c_wood := _t(WOOD, flash)
	var c_wood_l := _t(WOOD_L, flash)
	var c_rope := _t(ROPE, flash)
	var c_red := _t(RED_PAPER, flash)
	var c_wine := _t(WINE, flash)
	var c_wine_d := _t(Color("#5E1E22"), flash)
	var c_gold := _t(GOLD, flash)
	var c_gold_l := _t(GOLD_L, flash)
	var y := -bob
	var sway: float = sin(walk) * 0.08 + sin(time * 1.2) * 0.03

	# 背后破竹架（两根交叉竹竿 + 残旗）
	ci.draw_line(Vector2(-r * 0.8, r * 0.9 + y), Vector2(-r * 0.56, -r * 1.3 + y), c_wood, r * 0.11, true)
	ci.draw_line(Vector2(r * 0.8, r * 0.9 + y), Vector2(r * 0.56, -r * 1.3 + y), c_wood, r * 0.11, true)
	ci.draw_line(Vector2(-r * 0.74, -r * 0.2 + y), Vector2(r * 0.74, -r * 0.24 + y), c_wood_l, r * 0.09, true)
	# 残破酒红披风（在身后飘动）
	poly(ci, [
		Vector2(-r * 0.66, -r * 0.86 + y), Vector2(r * 0.66, -r * 0.86 + y),
		Vector2(r * (0.98 + sway * 0.6), r * 0.36 + y), Vector2(r * 0.52 + sway * 8.0, r * 0.22 + y),
		Vector2(r * 0.24 + sway * 6.0, r * 0.52 + y), Vector2(-r * 0.2 + sway * 6.0, r * 0.3 + y),
		Vector2(-r * 0.6 + sway * 8.0, r * 0.56 + y), Vector2(-r * (0.94 + sway * 0.6), r * 0.3 + y),
	], c_wine_d)
	poly(ci, [
		Vector2(-r * 0.5, -r * 0.8 + y), Vector2(r * 0.5, -r * 0.8 + y),
		Vector2(r * 0.8, r * 0.1 + y), Vector2(r * 0.3, r * 0.02 + y), Vector2(0.0, r * 0.3 + y),
		Vector2(-r * 0.34, r * 0.08 + y), Vector2(-r * 0.78, r * 0.2 + y),
	], c_wine)
	ci.draw_line(Vector2(-r * 0.72, r * 0.22 + y), Vector2(r * 0.76, r * 0.14 + y), c_gold, 2.0, true)

	# 巨大草垛躯干（多层草束叠压：暗底、主层、亮面、纹理）
	poly(ci, [Vector2(-r * 0.62, -r * 0.68 + y), Vector2(r * 0.62, -r * 0.68 + y), Vector2(r * 0.86, r * 0.2 + y), Vector2(r * 0.5, r * 0.62 + y), Vector2(-r * 0.5, r * 0.62 + y), Vector2(-r * 0.86, r * 0.2 + y)], c_straw_d)
	poly(ci, [Vector2(-r * 0.5, -r * 0.66 + y), Vector2(r * 0.58, -r * 0.66 + y), Vector2(r * 0.76, r * 0.16 + y), Vector2(r * 0.42, r * 0.54 + y), Vector2(-r * 0.4, r * 0.54 + y), Vector2(-r * 0.72, r * 0.14 + y)], c_straw)
	poly(ci, [Vector2(r * 0.1, -r * 0.62 + y), Vector2(r * 0.52, -r * 0.62 + y), Vector2(r * 0.68, r * 0.14 + y), Vector2(r * 0.36, r * 0.46 + y), Vector2(r * 0.06, r * 0.44 + y)], c_straw_l)
	# 草束分股纹理
	for i in 9:
		var f: float = float(i) / 8.0
		var tx: float = lerpf(-r * 0.62, r * 0.66, f)
		ci.draw_line(Vector2(tx * 0.7, -r * 0.5 + y), Vector2(tx + sway * 4.0, r * 0.5 + y), Color(0.32, 0.24, 0.12, 0.42), 1.5, true)
	# 胸前巨大红纸符（两道 + 朱砂符纹）
	ci.draw_rect(Rect2(-r * 0.28, -r * 0.52 + y, r * 0.48, r * 0.72), c_red)
	ci.draw_rect(Rect2(-r * 0.28, -r * 0.52 + y, r * 0.48, r * 0.08), Color(0.62, 0.18, 0.18, 0.95))
	ci.draw_rect(Rect2(-r * 0.22, -r * 0.42 + y, r * 0.36, r * 0.52), Color(0.7, 0.78, 0.68, 0.9))
	ci.draw_line(Vector2(-r * 0.06, -r * 0.4 + y), Vector2(-r * 0.06, r * 0.04 + y), c_red, 2.2, true)
	ci.draw_line(Vector2(-r * 0.18, -r * 0.28 + y), Vector2(r * 0.06, -r * 0.28 + y), c_red, 1.8, true)
	ci.draw_line(Vector2(-r * 0.16, -r * 0.14 + y), Vector2(r * 0.04, -r * 0.14 + y), c_red, 1.8, true)
	ci.draw_line(Vector2(-r * 0.08, -r * 0.02 + y), Vector2(-r * 0.08, r * 0.02 + y), c_red, 2.4, true)
	ci.draw_line(Vector2(-r * 0.02, -r * 0.36 + y), Vector2(-r * 0.14, -r * 0.18 + y), c_red, 1.8, true)
	# 粗麻腰绳（多圈 + 结）
	ci.draw_rect(Rect2(-r * 0.7, -r * 0.14 + y, r * 1.4, r * 0.16), c_rope)
	ci.draw_rect(Rect2(-r * 0.7, -r * 0.14 + y, r * 1.4, r * 0.05), Color(0.62, 0.5, 0.32, 0.9))
	ci.draw_rect(Rect2(-r * 0.7, r * 0.0 + y, r * 1.4, r * 0.06), Color(0.26, 0.2, 0.13, 0.8))
	ellipse(ci, Vector2(r * 0.42, -r * 0.06 + y), r * 0.16, r * 0.14, c_rope)
	ci.draw_line(Vector2(r * 0.42, -r * 0.02 + y), Vector2(r * 0.5 + sway * 6.0, r * 0.3 + y), c_rope, r * 0.07, true)
	# 腰间悬挂小酒坛
	ellipse(ci, Vector2(-r * 0.52, r * 0.14 + y), r * 0.16, r * 0.18, Color("#6B5A44"))
	ci.draw_rect(Rect2(-r * 0.58, r * 0.0 + y, r * 0.12, r * 0.07), c_gold)

	# 四只草臂（两侧上举 + 折向前方）
	for s in [-1.0, 1.0]:
		var up: float = 0.8 + 0.2 * sin(time * 1.6 + s)
		# 上臂
		ci.draw_line(Vector2(s * r * 0.62, -r * 0.5 + y), Vector2(s * r * 1.16, -r * (0.86 + 0.1 * up) + y), c_straw_d, r * 0.28, true)
		ci.draw_line(Vector2(s * r * 0.62, -r * 0.52 + y), Vector2(s * r * 1.12, -r * (0.9 + 0.1 * up) + y), c_straw, r * 0.18, true)
		# 前臂（伸向玩家一侧）
		var hand := Vector2(s * r * 1.36, -r * (0.62 + 0.1 * up) + y)
		ci.draw_line(Vector2(s * r * 1.16, -r * (0.86 + 0.1 * up) + y), hand, c_straw, r * 0.24, true)
		ci.draw_line(Vector2(s * r * 1.16, -r * (0.88 + 0.1 * up) + y), hand + Vector2(0.0, -r * 0.03), c_straw_l, r * 0.1, true)
		# 草爪（三指）
		for k in 3:
			var ang: float = -0.5 + float(k) * 0.5
			var tip: Vector2 = hand + Vector2(s * cos(ang) * r * 0.44, sin(ang) * r * 0.4 - r * 0.1)
			ci.draw_line(hand, tip, c_straw_d, r * 0.1, true)
			ci.draw_line(hand + Vector2(0.0, -1.0), tip - Vector2(s * 4.0, 0.0), c_straw_l, r * 0.04, true)

	# 前伸主臂（攻击前摇：抬起蓄力再砸下）
	var arm_phase: float = 0.0
	if windup >= 0.0:
		arm_phase = clampf(1.0 - windup / 0.28, 0.0, 1.0)
	var main_hand := Vector2(dir * r * (1.3 + 0.5 * arm_phase), -r * (0.3 + 0.9 * sin(arm_phase * PI)) + y)
	ci.draw_line(Vector2(dir * r * 0.4, -r * 0.36 + y), main_hand, c_straw_d, r * 0.32, true)
	ci.draw_line(Vector2(dir * r * 0.4, -r * 0.4 + y), main_hand + Vector2(0.0, -r * 0.04), c_straw, r * 0.2, true)
	ci.draw_line(main_hand + Vector2(-r * 0.1, 0.0), main_hand + Vector2(-r * 0.1, -r * 0.06), c_straw_l, r * 0.08, true)
	ellipse(ci, main_hand + Vector2(dir * r * 0.16, 0.0), r * 0.2, r * 0.22, c_straw_d)

	# —— 头：粗麻头 + 愤怒草眉 + 燃烧的草茬 + 草编王冠 ——
	var hc := Vector2(0.0, -r * 1.16 + y)
	ellipse(ci, hc, r * 0.46, r * 0.48, c_straw)
	ellipse(ci, hc + Vector2(-r * 0.1, r * 0.04), r * 0.34, r * 0.4, c_straw_d)
	ellipse(ci, hc + Vector2(r * 0.08, -r * 0.06), r * 0.32, r * 0.34, c_straw_l)
	# 眼睛（幽绿/金色发光，前摇时变亮）
	var eye_boost: float = 0.0 if windup < 0.0 else 0.35
	for s in [-1.0, 1.0]:
		var ec: Vector2 = hc + Vector2(r * 0.18 * s, -r * 0.04)
		ellipse(ci, ec, r * 0.11, r * 0.08, Color(0.1, 0.07, 0.05, 0.95))
		ellipse(ci, ec, r * 0.075, r * 0.055, Color(0.95, 0.72, 0.28, 1.0))
		ellipse(ci, ec + Vector2(r * 0.02, 0.0), r * 0.04, r * 0.03, Color(1.0, 0.95, 0.7, 0.95 + eye_boost))
		# 草眉（倒八字）
		ci.draw_line(hc + Vector2(s * r * 0.34, -r * 0.22), hc + Vector2(s * r * 0.06, -r * 0.12), c_wood, r * 0.08, true)
	# 锯齿草嘴
	poly(ci, [hc + Vector2(-r * 0.24, r * 0.16), hc + Vector2(-r * 0.1, r * 0.26), hc + Vector2(0.0, r * 0.18),
		hc + Vector2(r * 0.1, r * 0.27), hc + Vector2(r * 0.24, r * 0.16), hc + Vector2(r * 0.16, r * 0.3),
		hc + Vector2(0.0, r * 0.34), hc + Vector2(-r * 0.16, r * 0.3)], Color(0.14, 0.08, 0.06, 0.95))
	# 草茬乱发 + 草编王冠（竹片 + 红绳 + 金饰）
	for i in 7:
		var hx: float = (-3.0 + float(i)) * r * 0.13
		var hh: float = r * (0.28 + 0.16 * sin(float(i) * 1.7))
		ci.draw_line(hc + Vector2(hx, -r * 0.36), hc + Vector2(hx * 1.2, -r * 0.36 - hh), c_straw_d, r * 0.08, true)
		ci.draw_line(hc + Vector2(hx - 1.0, -r * 0.38), hc + Vector2(hx * 1.2 - 1.0, -r * 0.36 - hh * 0.85), c_straw_l, r * 0.035, true)
	var crown_pts: Array = []
	for i in 7:
		var f: float = float(i) / 6.0
		var cx: float = lerpf(-r * 0.5, r * 0.5, f)
		var top_y: float = -r * (0.72 + (0.42 if i % 2 == 0 else 0.16))
		crown_pts.append(hc + Vector2(cx, top_y))
	var crown_poly: Array = []
	for p in crown_pts:
		crown_poly.append(p)
	crown_poly.append(hc + Vector2(r * 0.5, -r * 0.32))
	crown_poly.append(hc + Vector2(-r * 0.5, -r * 0.32))
	poly(ci, crown_poly, c_wood)
	for i in 7:
		var p2: Vector2 = crown_pts[i]
		ci.draw_line(p2, p2 + Vector2(0.0, r * 0.34), c_gold if i % 2 == 0 else c_red, r * 0.06, true)
	ci.draw_line(hc + Vector2(-r * 0.52, -r * 0.36), hc + Vector2(r * 0.52, -r * 0.36), c_red, r * 0.1, true)
	ci.draw_circle(hc + Vector2(0.0, -r * 0.66), r * 0.09, c_gold_l)
	ci.draw_circle(hc + Vector2(-r * 0.24, -r * 0.62), r * 0.06, c_gold)
	ci.draw_circle(hc + Vector2(r * 0.24, -r * 0.62), r * 0.06, c_gold)

	# 前摇地面砸击预警圈
	if windup >= 0.0:
		var k: float = clampf(1.0 - windup / 0.28, 0.0, 1.0)
		ellipse_line(ci, Vector2(dir * r * 0.9, r * 0.82), r * (0.8 + 0.5 * k), r * (0.3 + 0.2 * k), Color(0.95, 0.72, 0.28, 0.75), 3.0, 26)
	_windup_arc(ci, r * 1.1, windup, time)


# ————————————————————————————— 糟池藕鬼（lotus） —————————————————————————————
static func _draw_lotus(ci: CanvasItem, r: float, walk: float, windup: float, flash: float, time: float, dir: float, bob: float) -> void:
	var c_skin := _t(Color("#A9B8A6"), flash)       # 藕肉灰白青
	var c_skin_d := _t(Color("#7C8E80"), flash)
	var c_skin_l := _t(Color("#D6DACB"), flash)
	var c_mud := _t(Color("#3E3A2E"), flash)
	var c_mud_l := _t(Color("#5A523E"), flash)
	var c_mud_d := _t(Color("#26231B"), flash)
	var c_pink := _t(Color("#B98386"), flash)
	var c_ooz := _t(Color("#4F5A3E"), flash)
	var y := -bob
	var sway: float = sin(walk) * 0.08 + sin(time * 1.5) * 0.04

	# 脚下一滩酒糟泥（带气泡）
	ellipse(ci, Vector2(0.0, r * 0.94), r * 1.28, r * 0.34, Color(0.16, 0.15, 0.12, 0.55), 22)
	ellipse(ci, Vector2(0.0, r * 0.9), r * 0.9, r * 0.22, c_mud_d, 20)
	for i in 3:
		var bx: float = (-1.0 + float(i)) * r * 0.5 + sin(time * 1.7 + float(i)) * 3.0
		var bub: float = fmod(time * 0.7 + float(i) * 0.37, 1.0)
		ellipse_line(ci, Vector2(bx, r * 0.9 - bub * 6.0), 3.5 * (1.0 - bub * 0.5), 2.2 * (1.0 - bub * 0.5), Color(0.62, 0.68, 0.5, 0.5 * (1.0 - bub)), 1.2, 10)

	# 下半身：泥浆裙（藕身没入泥中，泥浪翻卷）
	poly(ci, [Vector2(-r * 0.52, -r * 0.1 + y), Vector2(r * 0.52, -r * 0.1 + y), Vector2(r * 0.78, r * 0.72 + y), Vector2(r * 0.34, r * 0.86 + y),
		Vector2(r * 0.08, r * 0.7 + y), Vector2(-r * 0.3, r * 0.88 + y), Vector2(-r * 0.8, r * 0.66 + y)], c_mud)
	poly(ci, [Vector2(-r * 0.42, -r * 0.06 + y), Vector2(r * 0.36, -r * 0.06 + y), Vector2(r * 0.56, r * 0.6 + y), Vector2(r * 0.18, r * 0.74 + y),
		Vector2(-r * 0.12, r * 0.58 + y), Vector2(-r * 0.56, r * 0.66 + y)], c_mud_l)
	# 泥中露出的藕节（带孔）
	for i in 3:
		var lx: float = (-0.9 + float(i) * 0.9) * r + sway * 5.0
		ellipse(ci, Vector2(lx, r * (0.48 + 0.06 * (i % 2)) + y), r * 0.14, r * 0.2, c_skin_d)
		ci.draw_circle(Vector2(lx - 2.0, r * (0.48 + 0.06 * (i % 2)) + y), 1.6, c_mud_d)
		ci.draw_circle(Vector2(lx + 2.4, r * (0.46 + 0.06 * (i % 2)) + y), 1.3, c_mud_d)

	# 躯干藕身（分节：上节 + 中节 + 下节，带藕孔与泥斑）
	for i in 3:
		var seg_y: float = (-r * 0.62 + float(i) * r * 0.26) + y
		var seg_w: float = r * (0.42 + 0.03 * float(i))
		ellipse(ci, Vector2(sway * 4.0 * float(3 - i) / 3.0, seg_y), seg_w, r * 0.17, c_skin_d)
		ellipse(ci, Vector2(sway * 4.0 * float(3 - i) / 3.0 - r * 0.04, seg_y - r * 0.02), seg_w * 0.9, r * 0.14, c_skin)
		ellipse(ci, Vector2(sway * 4.0 * float(3 - i) / 3.0 - r * 0.16, seg_y - r * 0.05), seg_w * 0.42, r * 0.07, c_skin_l)
		# 藕节连接处泥线
		ci.draw_line(Vector2(-seg_w * 0.8, seg_y + r * 0.15), Vector2(seg_w * 0.8, seg_y + r * 0.15), Color(0.2, 0.2, 0.14, 0.55), 1.6, true)
	# 胸前藕孔（莲藕切面：三个孔）
	ellipse(ci, Vector2(0.0, -r * 0.38 + y), r * 0.2, r * 0.24, c_skin_l)
	ci.draw_circle(Vector2(-r * 0.07, -r * 0.42 + y), r * 0.045, c_mud_d)
	ci.draw_circle(Vector2(r * 0.07, -r * 0.42 + y), r * 0.045, c_mud_d)
	ci.draw_circle(Vector2(0.0, -r * 0.32 + y), r * 0.045, c_mud_d)
	# 体表泥斑与藤须
	for i in 4:
		var f: float = float(i) / 3.0
		ellipse(ci, Vector2(lerpf(-r * 0.3, r * 0.32, f), lerpf(-r * 0.55, r * 0.0, f) + y), r * 0.1, r * 0.07, Color(0.24, 0.22, 0.15, 0.6))

	# 藕臂：两条从泥里伸出的长藕节臂（前摇抬起）
	var lift: float = 0.0
	if windup >= 0.0:
		lift = sin(clampf(1.0 - windup / 0.28, 0.0, 1.0) * PI * 0.5)
	for s in [-1.0, 1.0]:
		var sh := Vector2(s * r * 0.34, -r * 0.56 + y)
		var elbow := Vector2(s * r * (0.86 + 0.1 * lift), -r * (0.26 + 0.34 * lift) + y)
		var hand := Vector2(dir * r * (0.7 + 0.5 * lift) + s * r * 0.36, -r * (0.0 + 0.56 * lift) + y)
		ci.draw_line(sh, elbow, c_skin_d, r * 0.24, true)
		ci.draw_line(sh, elbow, c_skin, r * 0.17, true)
		ci.draw_line(elbow, hand, c_skin_d, r * 0.21, true)
		ci.draw_line(elbow, hand, c_skin, r * 0.14, true)
		# 臂上藕节环
		for k in 2:
			var p: Vector2 = sh.lerp(elbow, 0.35 + 0.4 * float(k))
			ci.draw_line(p + Vector2(-r * 0.1, 0.0), p + Vector2(r * 0.1, 0.0), c_mud, 2.2, true)
		# 藕指（三根细长手指，带泥）
		for k2 in 3:
			var ang: float = -0.45 + float(k2) * 0.45
			var ftip: Vector2 = hand + Vector2(cos(ang) * r * 0.42 * (dir if absf(dir) > 0.1 else 1.0), sin(ang) * r * 0.42 + 0.0)
			ci.draw_line(hand, ftip, c_skin_d, r * 0.07, true)
			ci.draw_line(hand, ftip - Vector2(1.5, 0.0), c_skin_l, r * 0.03, true)
			ci.draw_circle(ftip, r * 0.045, c_mud_l)
		# 臂上垂落泥浆
		for k3 in 2:
			var dp: Vector2 = elbow.lerp(hand, 0.3 + 0.4 * float(k3))
			var drip: float = fmod(time * 0.9 + float(k3) * 0.4 + (s + 1.0) * 0.2, 1.0)
			ci.draw_line(dp, dp + Vector2(0.0, drip * r * 0.36), Color(0.28, 0.26, 0.18, 0.75 * (1.0 - drip)), 2.0, true)

	# —— 头：莲蓬头（倒锥形，孔洞为眼，底部根须漂动） ——
	var hc := Vector2(sway * 6.0, -r * 1.02 + y)
	# 颈须（根须/水草摆动）
	for i in 6:
		var nx: float = (-2.5 + float(i)) * r * 0.09
		var swing: float = sin(time * 2.0 + float(i) * 0.9) * r * 0.16
		ci.draw_line(Vector2(nx * 0.6, hc.y + r * 0.16), Vector2(nx + swing, hc.y + r * 0.52), c_ooz, r * 0.06, true)
	# 莲蓬主体（上宽下窄）
	poly(ci, [Vector2(-r * 0.52, hc.y - r * 0.24), Vector2(r * 0.52, hc.y - r * 0.24), Vector2(r * 0.36, hc.y + r * 0.22), Vector2(-r * 0.36, hc.y + r * 0.22)], c_skin_d)
	poly(ci, [Vector2(-r * 0.44, hc.y - r * 0.22), Vector2(r * 0.46, hc.y - r * 0.22), Vector2(r * 0.28, hc.y + r * 0.14), Vector2(-r * 0.3, hc.y + r * 0.14)], c_skin)
	# 莲蓬顶面（椭圆切面 + 7 个孔）
	ellipse(ci, Vector2(0.0, hc.y - r * 0.26), r * 0.56, r * 0.36, c_skin_l)
	ellipse_line(ci, Vector2(0.0, hc.y - r * 0.26), r * 0.56, r * 0.36, c_skin_d, 2.0, 22)
	for i in 7:
		var a: float = TAU * float(i) / 5.0
		var hole := Vector2(cos(a) * r * 0.26, hc.y - r * 0.26 + sin(a) * r * 0.15)
		if i == 5:
			hole = Vector2(0.0, hc.y - r * 0.24)
		ellipse(ci, hole, r * 0.085, r * 0.06, c_mud_d)
		if i == 6:
			ellipse(ci, hole, r * 0.06, r * 0.04, Color(0.82, 0.36, 0.32, 0.9))  # 孔中一点朱砂红
	# 藕孔双眼（在正面，幽绿微光）
	var eye_glow: float = 0.0 if windup < 0.0 else 0.4
	for s2 in [-1.0, 1.0]:
		var ec2 := Vector2(s2 * r * 0.2, hc.y + r * 0.02)
		ellipse(ci, ec2, r * 0.12, r * 0.11, c_mud_d)
		ellipse(ci, ec2, r * 0.07, r * 0.06, Color(0.62, 0.78, 0.56, 0.9 + eye_glow))
		ci.draw_circle(ec2 + Vector2(1.0, -1.0), r * 0.03, Color(0.95, 0.95, 0.8, 0.9))
	# 藕丝嘴（拉扯的丝）
	for i in 3:
		var my: float = hc.y + r * (0.14 + float(i) * 0.05)
		ci.draw_line(Vector2(-r * 0.16, my), Vector2(r * 0.16, my + 1.5), Color(0.78, 0.84, 0.74, 0.5), 1.2, true)
	# 头顶枯荷残叶（一片耷拉的褐叶）
	poly(ci, [Vector2(r * 0.2, hc.y - r * 0.44), Vector2(r * 0.66, hc.y - r * 0.72), Vector2(r * 0.86, hc.y - r * 0.46), Vector2(r * 0.6, hc.y - r * 0.32)], c_mud)
	ci.draw_line(Vector2(r * 0.2, hc.y - r * 0.44), Vector2(r * 0.84, hc.y - r * 0.48), c_mud_l, 1.4, true)

	# 身上滴落的泥浆/酒糟
	for i in 3:
		var dx: float = (-1.0 + float(i)) * r * 0.5
		var drip2: float = fmod(time * 0.8 + float(i) * 0.33, 1.0)
		ci.draw_circle(Vector2(dx + sway * 4.0, r * 0.24 + drip2 * r * 0.6 + y), r * 0.06, Color(0.3, 0.28, 0.18, 0.8 * (1.0 - drip2)))
	_windup_arc(ci, r, windup, time)


# ————————————————————————————— 借皮客（skinchanger） —————————————————————————————
static func _draw_skinchanger(ci: CanvasItem, r: float, walk: float, windup: float, flash: float, time: float, dir: float, bob: float) -> void:
	var c_skin := _t(Color("#D9C6BC"), flash)      # 借来的人皮
	var c_skin_d := _t(Color("#9E8B93"), flash)
	var c_skin_dd := _t(Color("#6E5B6E"), flash)
	var c_robe := _t(Color("#3A3040"), flash)      # 紫黑破袍
	var c_robe_d := _t(Color("#241E2B"), flash)
	var c_robe_l := _t(Color("#51445C"), flash)
	var c_purple := _t(Color("#7A5C8A"), flash)
	var c_purple_l := _t(Color("#A88CB8"), flash)
	var c_red := _t(Color("#A8323A"), flash)
	var c_hair := _t(Color("#15131C"), flash)
	var c_hair_l := _t(Color("#3B3550"), flash)
	var c_gold := _t(GOLD, flash)
	var y := -bob
	var sway: float = sin(walk) * 0.07 + sin(time * 1.2) * 0.03
	var dirf: float = 1.0 if dir >= 0.0 else -1.0

	# 破袍下摆（参差布条，飘动）
	for i in 5:
		var f: float = float(i) / 4.0
		var x: float = lerpf(-r * 0.8, r * 0.8, f)
		var len_i: float = r * (0.5 + 0.18 * sin(float(i) * 2.3 + 0.6))
		var sw: float = sway * (8.0 + float(i) * 2.0)
		poly(ci, [Vector2(x * 0.7, r * 0.06 + y), Vector2(x + r * 0.2, r * 0.06 + y), Vector2(x + sw + r * 0.1, r * 0.06 + len_i + y), Vector2(x + sw - r * 0.14, r * 0.06 + len_i * 0.86 + y)],
			c_robe_d if i % 2 == 0 else c_robe)
	# 双腿（瘦长、赤足/草鞋）
	for s in [-1.0, 1.0]:
		var leg_x: float = s * r * 0.24
		ci.draw_line(Vector2(leg_x, r * 0.12 + y), Vector2(leg_x + s * r * 0.06, r * 0.72 + y), c_robe_d, r * 0.17, true)
		ellipse(ci, Vector2(leg_x + s * r * 0.1, r * 0.82 + y), r * 0.2, r * 0.1, c_skin_dd)
		ci.draw_line(Vector2(leg_x + s * r * 0.02, r * 0.7 + y), Vector2(leg_x + s * r * 0.2, r * 0.72 + y), c_skin_d, 2.0, true)

	# 袍身（瘦削、肩窄下摆宽、破口露皮）
	poly(ci, [Vector2(-r * 0.46, -r * 0.72 + y), Vector2(r * 0.46, -r * 0.72 + y), Vector2(r * 0.78, r * 0.14 + y), Vector2(-r * 0.78, r * 0.14 + y)], c_robe)
	poly(ci, [Vector2(-r * 0.46, -r * 0.72 + y), Vector2(-r * 0.14, -r * 0.72 + y), Vector2(-r * 0.22, r * 0.14 + y), Vector2(-r * 0.78, r * 0.14 + y)], c_robe_d)
	poly(ci, [Vector2(r * 0.24, -r * 0.7 + y), Vector2(r * 0.46, -r * 0.7 + y), Vector2(r * 0.76, r * 0.12 + y), Vector2(r * 0.44, r * 0.12 + y)], c_robe_l)
	# 破口：肋骨般的人皮外露 + 血线
	poly(ci, [Vector2(-r * 0.34, -r * 0.36 + y), Vector2(-r * 0.02, -r * 0.42 + y), Vector2(-r * 0.06, -r * 0.06 + y), Vector2(-r * 0.38, -r * 0.02 + y)], c_skin)
	for i in 3:
		ci.draw_line(Vector2(-r * 0.32, -r * (0.3 - float(i) * 0.08) + y), Vector2(-r * 0.08, -r * (0.33 - float(i) * 0.08) + y), c_skin_dd, 1.8, true)
	ci.draw_line(Vector2(-r * 0.3, -r * 0.18 + y), Vector2(-r * 0.1, -r * 0.12 + y), c_red, 1.6, true)
	# 腰间系带（紫色布带 + 挂着数张撕下的脸皮面具）
	ci.draw_rect(Rect2(-r * 0.64, -r * 0.24 + y, r * 1.28, r * 0.13), c_robe_d)
	ci.draw_rect(Rect2(-r * 0.64, -r * 0.24 + y, r * 1.28, r * 0.04), c_purple)
	for i in 2:
		var mx2: float = -r * (0.42 - float(i) * 0.3)
		var msw: float = sway * 10.0
		ellipse(ci, Vector2(mx2 + msw, r * 0.02 + y), r * 0.13, r * 0.16, c_skin_d)
		ci.draw_circle(Vector2(mx2 + msw - 3.0, r * 0.0 + y), 1.4, c_robe_d)
		ci.draw_circle(Vector2(mx2 + msw + 3.0, r * 0.0 + y), 1.4, c_robe_d)
		ci.draw_line(Vector2(mx2 + msw - 2.2, r * 0.07 + y), Vector2(mx2 + msw + 2.2, r * 0.07 + y), c_red, 1.3, true)

	# 左臂：抬起并提着刚剥下的人皮面具（有五官、边缘带血）
	var left_hand := Vector2(-r * 1.06, -r * 0.72 + y + sin(time * 1.6) * 2.0)
	ci.draw_line(Vector2(-r * 0.44, -r * 0.6 + y), Vector2(-r * 0.84, -r * 0.46 + y), c_robe_d, r * 0.2, true)
	ci.draw_line(Vector2(-r * 0.84, -r * 0.46 + y), left_hand, c_robe, r * 0.16, true)
	ellipse(ci, left_hand, r * 0.12, r * 0.12, c_skin_d)
	# 面具（歪斜、半边剥落）
	var mask_c := Vector2(-r * 1.12, -r * 0.98 + y + sin(time * 1.6) * 2.4)
	ellipse(ci, mask_c, r * 0.26, r * 0.32, c_skin)
	ellipse(ci, mask_c + Vector2(-r * 0.06, r * 0.03), r * 0.18, r * 0.26, c_skin_d)
	# 面具五官（空洞眼 + 裂口笑）
	ellipse(ci, mask_c + Vector2(-r * 0.09, -r * 0.05), r * 0.06, r * 0.085, c_robe_d)
	ellipse(ci, mask_c + Vector2(r * 0.09, -r * 0.05), r * 0.06, r * 0.085, c_robe_d)
	ci.draw_arc(mask_c + Vector2(0.0, r * 0.04), r * 0.14, deg_to_rad(20.0), deg_to_rad(160.0), 8, c_red, 1.8, true)
	ci.draw_line(mask_c + Vector2(r * 0.16, -r * 0.28), mask_c + Vector2(r * 0.02, r * 0.28), c_robe_d, 1.8, true)
	ci.draw_line(left_hand, mask_c + Vector2(0.0, r * 0.24), c_purple, 1.6, true)

	# 右臂（持刀，前摇高举反手刺）
	var arm_raise: float = 0.0
	if windup >= 0.0:
		arm_raise = clampf(1.0 - windup / 0.28, 0.0, 1.0)
	var right_hand := Vector2(dirf * r * (0.88 + 0.1 * arm_raise), -r * (0.46 + 0.34 * arm_raise) + y)
	ci.draw_line(Vector2(r * 0.44, -r * 0.6 + y), Vector2(dirf * r * 0.78, -r * 0.4 + y), c_robe, r * 0.2, true)
	ci.draw_line(Vector2(dirf * r * 0.78, -r * 0.4 + y), right_hand, c_robe_l, r * 0.15, true)
	ellipse(ci, right_hand, r * 0.11, r * 0.11, c_skin)
	# 剥皮小刀（弯刃带血）
	var blade_dir := Vector2(dirf * 0.86, -0.5 + 0.7 * arm_raise).normalized()
	var blade_tip: Vector2 = right_hand + blade_dir * r * 0.72
	ci.draw_line(right_hand, right_hand + blade_dir * r * 0.16, Color("#3A2A20"), r * 0.1, true)
	poly(ci, [right_hand + blade_dir * r * 0.14 + Vector2(-blade_dir.y, blade_dir.x) * r * 0.07,
		blade_tip, right_hand + blade_dir * r * 0.14 - Vector2(-blade_dir.y, blade_dir.x) * r * 0.05], Color(0.78, 0.82, 0.84, 0.95))
	ci.draw_line(right_hand + blade_dir * r * 0.22, blade_tip - blade_dir * r * 0.12, c_red, 1.6, true)

	# —— 头：披着不合身的人皮（半张脸滑落，露出下面的紫黑本体） ——
	var hc := Vector2(0.0, -r * 1.04 + y)
	# 本体头颅（暗紫）
	ellipse(ci, hc, r * 0.44, r * 0.47, c_robe_d)
	# 披着的人皮（偏移、扭曲）
	ellipse(ci, hc + Vector2(-r * 0.05, -r * 0.02), r * 0.4, r * 0.44, c_skin)
	ellipse(ci, hc + Vector2(-r * 0.12, r * 0.04), r * 0.28, r * 0.36, c_skin_d)
	# 滑落的皮边（右侧卷起，露出紫色本体 + 血肉边）
	poly(ci, [hc + Vector2(r * 0.16, -r * 0.4), hc + Vector2(r * 0.46, -r * 0.16), hc + Vector2(r * 0.34, r * 0.24), hc + Vector2(r * 0.08, r * 0.42), hc + Vector2(r * 0.2, -r * 0.02)], c_robe_d)
	ci.draw_line(hc + Vector2(r * 0.2, -r * 0.36), hc + Vector2(r * 0.44, -r * 0.12), c_red, 2.0, true)
	ci.draw_line(hc + Vector2(r * 0.44, -r * 0.12), hc + Vector2(r * 0.32, r * 0.2), c_red, 2.0, true)
	# 皮上缝线（从额到颊）
	for i in 4:
		ci.draw_line(hc + Vector2(-r * 0.2 + float(i) * r * 0.08, -r * 0.3), hc + Vector2(-r * 0.16 + float(i) * r * 0.08, r * 0.2), Color(0.2, 0.14, 0.18, 0.8), 1.2, true)
	# 眼睛：单眼在皮上（眯笑），另一眼在皮外（紫色发光）
	ci.draw_line(hc + Vector2(-r * 0.3, -r * 0.1), hc + Vector2(-r * 0.1, -r * 0.04), c_hair, 2.2, true)
	ellipse(ci, hc + Vector2(-r * 0.2, r * 0.02), r * 0.06, r * 0.035, c_hair)
	ellipse(ci, hc + Vector2(r * 0.16, -r * 0.02), r * 0.08, r * 0.07, Color(0.66, 0.44, 0.86, 1.0))
	ci.draw_circle(hc + Vector2(r * 0.17, -r * 0.03), r * 0.03, Color(0.95, 0.86, 1.0, 0.95))
	# 嘴（皮上的笑口裂到耳根）
	ci.draw_arc(hc + Vector2(-r * 0.12, r * 0.08), r * 0.2, deg_to_rad(15.0), deg_to_rad(150.0), 8, c_red, 2.0, true)
	for i in 3:
		ci.draw_line(hc + Vector2(-r * 0.22 + float(i) * r * 0.08, r * 0.22), hc + Vector2(-r * 0.22 + float(i) * r * 0.08, r * 0.3), Color(0.95, 0.9, 0.8, 0.8), 1.2, true)
	# 头顶蓬乱长发 + 半挂着的发冠（假扮村民）
	ellipse(ci, hc + Vector2(-r * 0.06, -r * 0.32), r * 0.42, r * 0.24, c_hair)
	for i in 5:
		var hx2: float = (-2.0 + float(i)) * r * 0.16
		ci.draw_line(hc + Vector2(hx2, -r * 0.34), hc + Vector2(hx2 + sway * 10.0 - r * 0.06, r * 0.3), c_hair, r * 0.07, true)
		ci.draw_line(hc + Vector2(hx2 - 1.0, -r * 0.32), hc + Vector2(hx2 + sway * 10.0 - r * 0.07, r * 0.16), c_hair_l, r * 0.025, true)
	ci.draw_line(hc + Vector2(-r * 0.3, -r * 0.44), hc + Vector2(r * 0.2, -r * 0.52), c_gold, 2.2, true)
	ci.draw_circle(hc + Vector2(r * 0.22, -r * 0.53), r * 0.07, c_purple_l)

	# 前摇：刀光预警 + 环
	if windup >= 0.0:
		var k: float = clampf(1.0 - windup / 0.28, 0.0, 1.0)
		ci.draw_arc(hc + Vector2(dirf * r * 0.2, r * 0.9), r * (0.7 + 0.3 * k), 0.0, PI, 12, Color(0.86, 0.42, 0.5, 0.7), 2.4, true)
	_windup_arc(ci, r, windup, time, Color(0.86, 0.5, 0.62))


# ————————————————————————————— 哭丧傀（crier） —————————————————————————————
static func _draw_crier(ci: CanvasItem, r: float, walk: float, windup: float, flash: float, time: float, dir: float, bob: float) -> void:
	var c_white := _t(Color("#D7D5CE"), flash)     # 孝布白
	var c_white_d := _t(Color("#A7A6A0"), flash)
	var c_white_dd := _t(Color("#7A7B7A"), flash)
	var c_grey := _t(Color("#8A8A8A"), flash)
	var c_grey_d := _t(Color("#5E6062"), flash)
	var c_ink := _t(Color("#262A2C"), flash)
	var c_tear := _t(Color("#8FA9B4"), flash)
	var c_red := _t(Color("#9C2F2E"), flash)
	var c_paper := _t(Color("#E6D9B8"), flash)
	var c_wood := _t(Color("#4A3A2A"), flash)
	var y := -bob
	var sway: float = sin(walk) * 0.05 + sin(time * 1.3) * 0.04

	# 脚下一张张散落的纸钱（3 张，微飘）
	for i in 3:
		var px: float = (-0.8 + float(i) * 0.8) * r + sin(time * 1.4 + float(i) * 1.1) * r * 0.16
		var py: float = r * (0.86 + 0.08 * sin(time * 0.8 + float(i) * 2.0))
		ci.draw_set_transform(Vector2(px, py), sin(time * 1.2 + float(i)) * 0.3, Vector2(1.0, 0.55))
		ci.draw_rect(Rect2(-r * 0.16, -r * 0.1, r * 0.32, r * 0.2), c_paper)
		ci.draw_circle(Vector2.ZERO, r * 0.05, c_white_dd)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 招魂幡（挂在身后竹竿上，随风飘）
	var pole_top := Vector2(r * 0.78, -r * 1.72 + y)
	ci.draw_line(Vector2(r * 0.72, r * 0.9 + y), pole_top, c_wood, r * 0.09, true)
	ci.draw_line(Vector2(r * 0.74, r * 0.86 + y), pole_top + Vector2(-1.0, 4.0), Color(0.36, 0.3, 0.22, 0.8), r * 0.03, true)
	var flag_pts: Array = []
	for i in 4:
		var f: float = float(i) / 3.0
		var fx: float = pole_top.x - f * r * 0.86 + sway * 14.0 * f
		flag_pts.append(Vector2(fx, pole_top.y + r * 0.12 + sin(time * 2.2 + f * 2.4) * r * 0.08 * f))
	var flag_bottom: Array = []
	for i in range(3, -1, -1):
		var f2: float = float(i) / 3.0
		flag_bottom.append(Vector2(pole_top.x - f2 * r * 0.82 + sway * 18.0 * f2, pole_top.y + r * 0.92 - f2 * r * 0.1 + sin(time * 2.2 + f2 * 2.4 + 0.6) * r * 0.1 * f2))
	poly(ci, flag_pts + flag_bottom, c_paper)
	# 幡上朱砂符文
	ci.draw_line(pole_top + Vector2(-r * 0.22, r * 0.34), pole_top + Vector2(-r * 0.28, r * 0.66), c_red, 2.2, true)
	ci.draw_line(pole_top + Vector2(-r * 0.34, r * 0.44), pole_top + Vector2(-r * 0.14, r * 0.4), c_red, 1.8, true)
	ci.draw_line(pole_top + Vector2(-r * 0.32, r * 0.54), pole_top + Vector2(-r * 0.16, r * 0.52), c_red, 1.8, true)
	for i in 3:
		ci.draw_line(pole_top + Vector2(-r * 0.06 - float(i) * r * 0.22, r * 0.86), pole_top + Vector2(-r * 0.08 - float(i) * r * 0.22, r * 1.05), c_paper, 1.8, true)

	# 孝服（白色长袍，直垂到地，层层衣褶 + 麻绳束腰）
	poly(ci, [Vector2(-r * 0.48, -r * 0.7 + y), Vector2(r * 0.48, -r * 0.7 + y), Vector2(r * 0.74, r * 0.84 + y), Vector2(-r * 0.74, r * 0.84 + y)], c_white)
	poly(ci, [Vector2(-r * 0.48, -r * 0.7 + y), Vector2(-r * 0.12, -r * 0.7 + y), Vector2(-r * 0.2, r * 0.84 + y), Vector2(-r * 0.74, r * 0.84 + y)], c_white_d)
	poly(ci, [Vector2(r * 0.2, -r * 0.68 + y), Vector2(r * 0.48, -r * 0.68 + y), Vector2(r * 0.72, r * 0.82 + y), Vector2(r * 0.38, r * 0.82 + y)], Color(0.94, 0.93, 0.89, 0.9))
	for i in 4:
		var fx2: float = -r * 0.5 + float(i) * r * 0.3
		ci.draw_line(Vector2(fx2 * 0.8, -r * 0.4 + y), Vector2(fx2 + sway * 6.0, r * 0.82 + y), Color(0.42, 0.42, 0.4, 0.4), 1.6, true)
	# 下摆毛边
	for i in 6:
		var hx: float = -r * 0.68 + float(i) * r * 0.26
		ci.draw_line(Vector2(hx, r * 0.82 + y), Vector2(hx + sway * 6.0 + 1.0, r * 0.94 + y), c_white_d, 2.0, true)
	# 腰间麻绳 + 白花
	ci.draw_rect(Rect2(-r * 0.56, -r * 0.2 + y, r * 1.12, r * 0.12), c_grey_d)
	ci.draw_rect(Rect2(-r * 0.56, -r * 0.2 + y, r * 1.12, r * 0.04), Color(0.72, 0.72, 0.68, 0.9))
	ellipse(ci, Vector2(0.0, -r * 0.14 + y), r * 0.1, r * 0.1, c_white)
	ci.draw_circle(Vector2(0.0, -r * 0.14 + y), r * 0.035, c_grey)
	ci.draw_line(Vector2(-r * 0.2, -r * 0.14 + y), Vector2(-r * 0.5 + sway * 8.0, r * 0.26 + y), c_grey, 2.0, true)
	ci.draw_line(Vector2(r * 0.2, -r * 0.14 + y), Vector2(r * 0.5 + sway * 8.0, r * 0.3 + y), c_grey, 2.0, true)

	# 长袖（两条超长白袖，随哭丧摆动；前摇时抬起掩面）
	var raise: float = 0.0
	if windup >= 0.0:
		raise = clampf(1.0 - windup / 0.28, 0.0, 1.0)
	for s in [-1.0, 1.0]:
		var sh2 := Vector2(s * r * 0.46, -r * 0.56 + y)
		var hand2 := Vector2(s * r * (0.96 - 0.2 * raise), -r * (0.12 + 0.68 * raise) + y + sin(time * 2.0 + s) * 2.0)
		var sleeve_end := hand2 + Vector2(s * r * 0.1, r * (0.56 + 0.06 * sin(time * 1.8 + s)))
		poly(ci, [sh2, hand2 + Vector2(s * r * 0.14, -r * 0.1), sleeve_end + Vector2(s * r * 0.12, 0.0), sleeve_end + Vector2(-s * r * 0.16, -r * 0.1), sh2 + Vector2(0.0, r * 0.24)], c_white)
		ci.draw_line(sh2 + Vector2(s * r * 0.02, r * 0.04), hand2 + Vector2(-s * r * 0.08, r * 0.06), c_white_d, 1.6, true)
		ci.draw_line(hand2 + Vector2(s * r * 0.12, -r * 0.08), sleeve_end + Vector2(s * r * 0.1, r * 0.0), c_grey, 2.0, true)
		ci.draw_line(sleeve_end, sleeve_end + Vector2(s * r * 0.04, r * 0.14), c_white_d, 2.2, true)
		# 苍白的手（只有哭时抬起的手可见）
		ellipse(ci, hand2 + Vector2(-s * r * 0.04, r * 0.02), r * 0.08, r * 0.1, c_grey)
	# 白色孝带（从肩到腰的斜披，带朱砂印）
	poly(ci, [Vector2(-r * 0.44, -r * 0.72 + y), Vector2(-r * 0.18, -r * 0.72 + y), Vector2(r * 0.62, r * 0.06 + y), Vector2(r * 0.38, r * 0.16 + y)], c_paper)
	ci.draw_rect(Rect2(r * 0.16, -r * 0.34 + y, r * 0.14, r * 0.14), c_red)
	ci.draw_line(Vector2(r * 0.34, -r * 0.14 + y), Vector2(r * 0.6, -r * 0.02 + y), c_white_d, 1.6, true)

	# —— 头：孝帽（白布高帽）+ 纸扎脸（两颊胭脂、泪痕） ——
	var hc := Vector2(0.0, -r * 1.02 + y)
	# 高孝帽（倒梯形白帽 + 麻布箍）
	poly(ci, [Vector2(-r * 0.42, hc.y + r * 0.02), Vector2(-r * 0.34, hc.y - r * 0.62), Vector2(r * 0.34, hc.y - r * 0.62), Vector2(r * 0.42, hc.y + r * 0.02)], c_white)
	poly(ci, [Vector2(-r * 0.42, hc.y + r * 0.02), Vector2(-r * 0.34, hc.y - r * 0.62), Vector2(-r * 0.06, hc.y - r * 0.62), Vector2(-r * 0.1, hc.y + r * 0.02)], c_white_d)
	ci.draw_rect(Rect2(-r * 0.44, hc.y - r * 0.12, r * 0.88, r * 0.1), c_grey)
	ci.draw_rect(Rect2(-r * 0.36, hc.y - r * 0.62, r * 0.72, r * 0.08), c_white_dd)
	# 帽顶白绒球
	ellipse(ci, Vector2(0.0, hc.y - r * 0.68), r * 0.12, r * 0.1, c_white)
	# 脸（纸白色，无血色）
	ellipse(ci, hc + Vector2(0.0, r * 0.12), r * 0.38, r * 0.4, c_white_dd)
	ellipse(ci, hc + Vector2(-r * 0.04, r * 0.12), r * 0.32, r * 0.35, c_white)
	# 两颊胭脂（圆点，纸扎感）
	ellipse(ci, hc + Vector2(-r * 0.22, r * 0.2), r * 0.09, r * 0.06, Color(0.76, 0.42, 0.42, 0.75))
	ellipse(ci, hc + Vector2(r * 0.22, r * 0.2), r * 0.09, r * 0.06, Color(0.76, 0.42, 0.42, 0.75))
	# 空洞眼窝 + 流不尽的泪
	for s2 in [-1.0, 1.0]:
		var ec3 := hc + Vector2(s2 * r * 0.17, r * 0.02)
		ellipse(ci, ec3, r * 0.09, r * 0.12, c_ink)
		ellipse(ci, ec3 + Vector2(0.0, r * 0.02), r * 0.045, r * 0.055, Color(0.72, 0.82, 0.86, 0.9))
		# 泪痕（波浪长线垂到下巴，随时间流动）
		var tear_len: float = r * (0.34 + 0.16 * sin(time * 2.2 + s2))
		for k in 4:
			var ty0: float = ec3.y + r * 0.1 + tear_len * float(k) / 4.0
			var ty1: float = ec3.y + r * 0.1 + tear_len * float(k + 1) / 4.0
			ci.draw_line(Vector2(ec3.x + sin(time * 3.0 + float(k) + s2) * 1.6, ty0), Vector2(ec3.x + sin(time * 3.0 + float(k + 1) + s2) * 1.6, ty1), Color(c_tear.r, c_tear.g, c_tear.b, 0.85), r * 0.045, true)
		ci.draw_circle(Vector2(ec3.x, ec3.y + r * 0.1 + tear_len), r * 0.045, c_tear)
	# 哭口（大张的黑色椭圆 + 下方滴落的纸泪）
	ellipse(ci, hc + Vector2(0.0, r * 0.34), r * 0.1, r * 0.14, c_ink)
	ci.draw_line(hc + Vector2(-r * 0.1, r * 0.28), hc + Vector2(r * 0.1, r * 0.28), c_white_d, 1.4, true)
	# 纸扎额头符（小黄纸 + 朱砂）
	ci.draw_rect(Rect2(hc.x - r * 0.08, hc.y - r * 0.03, r * 0.16, r * 0.2), c_paper)
	ci.draw_line(hc + Vector2(0.0, -r * 0.02), hc + Vector2(0.0, r * 0.14), c_red, 1.6, true)
	ci.draw_line(hc + Vector2(-r * 0.04, r * 0.04), hc + Vector2(r * 0.04, r * 0.04), c_red, 1.4, true)

	# 前摇预警：白色哭嚎声波（同心弧）
	if windup >= 0.0:
		var k2: float = 1.0 - clampf(windup / 0.28, 0.0, 1.0)
		for j in 3:
			var rr: float = r * (0.8 + 0.5 * k2 + float(j) * 0.35)
			ci.draw_arc(Vector2(0.0, -r * 0.4), rr, deg_to_rad(-70.0), deg_to_rad(70.0), 14, Color(0.86, 0.92, 0.96, 0.55 * (1.0 - float(j) * 0.22)), 2.6, true)
	_windup_arc(ci, r, windup, time, Color(0.8, 0.86, 0.9))


# ————————————————————————————— Boss 千面假人（boss） —————————————————————————————
static func _draw_boss(ci: CanvasItem, r: float, phase: int, walk: float, windup: float, flash: float, time: float, dir: float, bob: float) -> void:
	var c_wine := _t(Color("#8C2F32"), flash)
	var c_wine_d := _t(Color("#5A1C20"), flash)
	var c_wine_l := _t(Color("#B2494C"), flash)
	var c_gold := _t(GOLD, flash)
	var c_gold_l := _t(GOLD_L, flash)
	var c_gold_d := _t(GOLD_D, flash)
	var c_mask := _t(Color("#E4D9C4"), flash)       # 千面面具（旧纸白）
	var c_mask_d := _t(Color("#B3A58C"), flash)
	var c_mask_dd := _t(Color("#85785F"), flash)
	var c_ink := _t(Color("#1A1414"), flash)
	var c_ink_l := _t(Color("#3A3030"), flash)
	var c_paper := _t(Color("#CDB78F"), flash)
	var c_red := _t(Color("#B23A3A"), flash)
	var y := -bob
	var phase_glow: float = 0.0 if phase <= 1 else (0.35 if phase == 2 else 0.7)
	var sway: float = sin(walk) * 0.06 + sin(time * 1.1) * 0.03

	# 脚下墨色法阵（双层圆环 + 八卦刻度，随阶段增强）
	ellipse(ci, Vector2(0.0, r * 0.94), r * 1.42, r * 0.44, Color(0.0, 0.0, 0.0, 0.35), 28)
	ellipse_line(ci, Vector2(0.0, r * 0.96), r * 1.3, r * 0.4, Color(c_gold.r, c_gold.g, c_gold.b, 0.45 + phase_glow * 0.4), 2.4, 30)
	ellipse_line(ci, Vector2(0.0, r * 0.96), r * 1.04, r * 0.31, Color(c_wine_l.r, c_wine_l.g, c_wine_l.b, 0.5 + phase_glow * 0.3), 1.8, 26)
	for i in 8:
		var a: float = TAU * float(i) / 8.0 + time * 0.15
		var p0 := Vector2(cos(a) * r * 1.06, r * 0.96 + sin(a) * r * 0.32)
		var p1 := Vector2(cos(a) * r * 1.28, r * 0.96 + sin(a) * r * 0.39)
		ci.draw_line(p0, p1, Color(c_gold.r, c_gold.g, c_gold.b, 0.55), 2.0, true)
	# 阶段气场（二阶段红光、三阶段红金光环）
	if phase >= 2:
		var p_glow: float = (0.5 + 0.5 * sin(time * 3.0)) * (0.18 if phase == 2 else 0.32)
		ellipse(ci, Vector2(0.0, -r * 0.3), r * 1.5, r * 1.6, Color(0.86, 0.3, 0.3, p_glow * 0.5), 28)
		ellipse_line(ci, Vector2(0.0, -r * 0.3), r * 1.5 + p_glow * 10.0, r * 1.6 + p_glow * 10.0, Color(0.9, 0.42, 0.36, 0.25 + p_glow), 2.0, 30)

	# 背后六臂（三对：上兜头、前探、下垂；厚袍袖 + 傀儡木臂，不再细短对称张开）
	var arm_k: float = 0.0
	if windup >= 0.0:
		arm_k = clampf(1.0 - windup / 0.28, 0.0, 1.0)
	# 三组手臂：肩点 / 肘点 / 手点（左右各一，y 偏移稍后补）
	var arms: Array = [
		# 上组：屈肘兜在头侧，收拢不张开
		[[Vector2(-r * 0.42, -r * 0.62), Vector2(-r * 1.02, -r * 1.12), Vector2(-r * 0.84, -r * 0.7)],
			[Vector2(r * 0.42, -r * 0.62), Vector2(r * 1.02, -r * 1.12), Vector2(r * 0.84, -r * 0.7)]],
		# 中组：前探微垂，前摇时朝玩家一侧抬臂
		[[Vector2(-r * 0.55, -r * 0.42), Vector2(-r * 1.14, -r * 0.3), Vector2(-r * 1.3, r * 0.02)],
			[Vector2(r * 0.55, -r * 0.42), Vector2(r * 1.14, -r * 0.3), Vector2(r * 1.3, r * 0.02)]],
		# 下组：垂落袍侧，末端收在袍摆边，不外张
		[[Vector2(-r * 0.5, -r * 0.1), Vector2(-r * 0.96, r * 0.34), Vector2(-r * 0.9, r * 0.62)],
			[Vector2(r * 0.5, -r * 0.1), Vector2(r * 0.96, r * 0.34), Vector2(r * 0.9, r * 0.62)]],
	]
	for pair_i in arms.size():
		for s in [-1.0, 1.0]:
			var idx: int = 0 if s < 0.0 else 1
			var pts: Array = arms[pair_i][idx]
			var sh: Vector2 = pts[0] + Vector2(0.0, y)
			var el: Vector2 = pts[1] + Vector2(0.0, y)
			var hd: Vector2 = pts[2] + Vector2(0.0, y)
			if pair_i == 1 and arm_k > 0.0 and s == dir:
				el = el.lerp(Vector2(s * r * 1.3, -r * 0.55), arm_k)
				hd = hd.lerp(Vector2(s * r * 1.5, -r * 0.3), arm_k)
			# 上臂（厚袍袖，暗底 + 主色 + 亮边）
			ci.draw_line(sh, el, c_wine_d, r * 0.3, true)
			ci.draw_line(sh, el, c_wine, r * 0.2, true)
			ci.draw_line(sh, el, Color(c_wine_l.r, c_wine_l.g, c_wine_l.b, 0.5), r * 0.06, true)
			# 前臂（傀儡木臂 + 金环）
			ci.draw_line(el, hd, WOOD, r * 0.18, true)
			ci.draw_line(el, hd, WOOD_L, r * 0.11, true)
			ci.draw_line(el, hd, c_gold, r * 0.05, true)
			var wrist: Vector2 = el.lerp(hd, 0.78)
			ci.draw_line(wrist + Vector2(-r * 0.07, -r * 0.05), wrist + Vector2(r * 0.07, r * 0.05), c_gold_l, r * 0.1, true)
			# 傀儡手（三指，粗短收拢）
			for k in 3:
				var fa: float = -0.55 + float(k) * 0.55
				var ftip: Vector2 = hd + Vector2(s * cos(fa) * r * 0.24, sin(fa) * r * 0.24)
				ci.draw_line(hd, ftip, c_mask_d, r * 0.07, true)
				ci.draw_line(hd + Vector2(0.0, -1.0), ftip, c_gold, r * 0.025, true)

	# 厚重长袍（宽肩垂坠，下摆贴地成压场袍影，不再灯笼状）
	# 背后暗廓（比袍身大一圈，压出体量感）
	poly(ci, [Vector2(-r * 0.86, -r * 0.72 + y), Vector2(r * 0.86, -r * 0.72 + y), Vector2(r * 1.12, r * 0.3 + y),
		Vector2(r * 1.3, r * 0.8 + y), Vector2(r * 0.5, r * 0.84 + y), Vector2(0.0, r * 0.78 + y),
		Vector2(-r * 0.5, r * 0.84 + y), Vector2(-r * 1.3, r * 0.8 + y), Vector2(-r * 1.12, r * 0.3 + y)], c_ink_l)
	# 袍身主层（上窄下宽，垂坠到地）
	poly(ci, [Vector2(-r * 0.72, -r * 0.7 + y), Vector2(r * 0.72, -r * 0.7 + y), Vector2(r * 0.66, -r * 0.18 + y),
		Vector2(r * 1.18, r * 0.72 + y), Vector2(r * 0.42, r * 0.7 + y), Vector2(0.0, r * 0.64 + y),
		Vector2(-r * 0.42, r * 0.7 + y), Vector2(-r * 1.18, r * 0.72 + y), Vector2(-r * 0.66, -r * 0.18 + y)], c_wine)
	# 袍身亮面（左）与暗面（右），两层明暗
	poly(ci, [Vector2(-r * 0.66, -r * 0.66 + y), Vector2(-r * 0.12, -r * 0.66 + y), Vector2(-r * 0.16, r * 0.58 + y),
		Vector2(-r * 0.42, r * 0.66 + y), Vector2(-r * 1.06, r * 0.66 + y)], c_wine_l)
	poly(ci, [Vector2(r * 0.66, -r * 0.66 + y), Vector2(r * 0.16, -r * 0.66 + y), Vector2(r * 0.16, r * 0.58 + y),
		Vector2(r * 0.42, r * 0.66 + y), Vector2(r * 1.06, r * 0.66 + y)], c_wine_d)
	# 竖向褶裥
	for i in 6:
		var f: float = float(i) / 5.0
		var x0: float = lerpf(-r * 0.5, r * 0.5, f) * 0.7
		var x1: float = lerpf(-r * 1.0, r * 1.0, f) + sway * 5.0
		ci.draw_line(Vector2(x0, -r * 0.5 + y), Vector2(x1, r * 0.6 + y), Color(0.12, 0.04, 0.05, 0.35), 1.8, true)
	# 下摆鎏金压边
	ci.draw_line(Vector2(-r * 1.12 + sway * 5.0, r * 0.66 + y), Vector2(r * 1.12 + sway * 5.0, r * 0.66 + y), c_gold, 2.2, true)

	# 胸前交领（月白内衬 + 金纹） + 腰封（鎏金大带扣）
	poly(ci, [Vector2(-r * 0.24, -r * 0.76 + y), Vector2(0.0, -r * 0.36 + y), Vector2(r * 0.24, -r * 0.76 + y), Vector2(r * 0.1, -r * 0.8 + y), Vector2(0.0, -r * 0.56 + y), Vector2(-r * 0.1, -r * 0.8 + y)], c_mask_d)
	ci.draw_line(Vector2(-r * 0.3, -r * 0.76 + y), Vector2(0.0, -r * 0.34 + y), c_gold, 2.6, true)
	ci.draw_line(Vector2(r * 0.3, -r * 0.76 + y), Vector2(0.0, -r * 0.34 + y), c_gold, 2.6, true)
	ci.draw_rect(Rect2(-r * 0.62, -r * 0.26 + y, r * 1.24, r * 0.2), c_gold_d)
	ci.draw_rect(Rect2(-r * 0.62, -r * 0.26 + y, r * 1.24, r * 0.07), c_gold)
	ci.draw_rect(Rect2(-r * 0.62, -r * 0.12 + y, r * 1.24, r * 0.05), c_wine_d)
	ellipse(ci, Vector2(0.0, -r * 0.16 + y), r * 0.15, r * 0.15, c_gold)
	ellipse(ci, Vector2(0.0, -r * 0.16 + y), r * 0.1, r * 0.1, c_wine)
	ellipse(ci, Vector2(0.0, -r * 0.16 + y), r * 0.05, r * 0.05, c_gold_l)
	# 垂挂腰间的小面具（3 张，随动作轻晃）
	for i in 3:
		var mx: float = (-1.0 + float(i)) * r * 0.3
		var msw: float = sin(time * 1.8 + float(i) * 0.8) * r * 0.06
		var my: float = -r * 0.04 + r * 0.2
		ci.draw_line(Vector2(mx, -r * 0.1 + y), Vector2(mx + msw, my + y), c_gold_d, 2.0, true)
		ellipse(ci, Vector2(mx + msw, my + r * 0.08 + y), r * 0.09, r * 0.11, c_mask_d if i != 1 else c_mask)
		ci.draw_circle(Vector2(mx + msw - 2.4, my + r * 0.05 + y), 1.2, c_ink)
		ci.draw_circle(Vector2(mx + msw + 2.4, my + r * 0.05 + y), 1.2, c_ink)

	# 主臂（右侧前伸持扇形兵刃/面具链）
	if windup >= 0.0:
		var hx2: float = dir * r * (1.1 + 0.3 * arm_k)
		var hy2: float = -r * (0.5 + 0.5 * arm_k) + y
		ci.draw_line(Vector2(dir * r * 0.5, -r * 0.5 + y), Vector2(hx2, hy2), c_wine_d, r * 0.26, true)
		ci.draw_line(Vector2(dir * r * 0.5, -r * 0.52 + y), Vector2(hx2, hy2), c_wine, r * 0.18, true)
		ci.draw_line(Vector2(hx2, hy2), Vector2(hx2 + dir * r * 0.7, hy2 + r * 0.2), c_gold, r * 0.08, true)
		poly(ci, [Vector2(hx2 + dir * r * 0.66, hy2 + r * 0.12), Vector2(hx2 + dir * r * 0.95, hy2 + r * 0.3), Vector2(hx2 + dir * r * 0.7, hy2 + r * 0.38)], Color(0.86, 0.88, 0.86, 0.95))

	# —— 主头：巨大的千面主面（多层脸谱叠加，正中主面清晰） ——
	var hc := Vector2(0.0, -r * 1.08 + y)
	# 后层错位面具（左 / 右 / 后上三张，歪斜叠着，叠出"千面"层次）
	var rear: Array = [
		[Vector2(-r * 0.46, r * 0.1), c_mask_d],
		[Vector2(r * 0.46, r * 0.1), c_mask_d],
		[Vector2(0.0, -r * 0.26), c_mask_dd],
	]
	for rm in rear:
		var oc: Vector2 = hc + rm[0]
		ellipse(ci, oc, r * 0.3, r * 0.4, rm[1])
		ellipse_line(ci, oc, r * 0.3, r * 0.4, c_gold_d, 2.0, 18)
		ellipse(ci, oc + Vector2(0.0, -r * 0.02), r * 0.07, r * 0.1, c_ink)
		ci.draw_arc(oc + Vector2(0.0, r * 0.1), r * 0.13, deg_to_rad(20.0), deg_to_rad(160.0), 8, c_wine_d, 2.0, true)
		ci.draw_line(oc + Vector2(rm[0].x * 0.4, -r * 0.28), oc + Vector2(rm[0].x * 0.26, r * 0.3), c_mask_dd, 1.4, true)
	# 主面轮廓（大面具，略呈面具弧线，下巴尖）
	poly(ci, [hc + Vector2(-r * 0.48, -r * 0.34), hc + Vector2(0.0, -r * 0.58), hc + Vector2(r * 0.48, -r * 0.34), hc + Vector2(r * 0.46, r * 0.1),
		hc + Vector2(r * 0.28, r * 0.42), hc + Vector2(0.0, r * 0.55), hc + Vector2(-r * 0.28, r * 0.42), hc + Vector2(-r * 0.46, r * 0.1)], c_mask_d)
	poly(ci, [hc + Vector2(-r * 0.43, -r * 0.32), hc + Vector2(0.0, -r * 0.54), hc + Vector2(r * 0.43, -r * 0.32), hc + Vector2(r * 0.41, r * 0.08),
		hc + Vector2(r * 0.24, r * 0.38), hc + Vector2(0.0, r * 0.48), hc + Vector2(-r * 0.24, r * 0.38), hc + Vector2(-r * 0.41, r * 0.08)], c_mask)
	# 面具左侧阴影面
	poly(ci, [hc + Vector2(-r * 0.43, -r * 0.32), hc + Vector2(-r * 0.08, -r * 0.5), hc + Vector2(-r * 0.04, r * 0.46), hc + Vector2(-r * 0.24, r * 0.38), hc + Vector2(-r * 0.41, r * 0.08)], c_mask_d)
	# 金色面具边饰（额前鎏金云纹冠 + 两侧垂饰）
	ci.draw_arc(hc + Vector2(0.0, -r * 0.3), r * 0.4, deg_to_rad(200.0), deg_to_rad(340.0), 10, c_gold, 3.0, true)
	poly(ci, [hc + Vector2(-r * 0.14, -r * 0.5), hc + Vector2(0.0, -r * 0.74), hc + Vector2(r * 0.14, -r * 0.5), hc + Vector2(r * 0.06, -r * 0.44), hc + Vector2(0.0, -r * 0.58), hc + Vector2(-r * 0.06, -r * 0.44)], c_gold)
	ci.draw_circle(hc + Vector2(0.0, -r * 0.6), r * 0.06, c_red)
	for s2 in [-1.0, 1.0]:
		ci.draw_line(hc + Vector2(s2 * r * 0.4, -r * 0.2), hc + Vector2(s2 * r * 0.5, r * 0.26), c_gold_d, 2.4, true)
		ci.draw_circle(hc + Vector2(s2 * r * 0.5, r * 0.3), r * 0.06, c_gold)
	# 眼：主眼（细长凤眼、朱砂眼尾；随阶段亮起）
	var eye_glow: float = 0.45 + phase_glow * 0.5
	for s3 in [-1.0, 1.0]:
		var ec4: Vector2 = hc + Vector2(s3 * r * 0.18, -r * 0.04)
		poly(ci, [ec4 + Vector2(-s3 * r * 0.13, 0.0), ec4 + Vector2(0.0, -r * 0.075), ec4 + Vector2(s3 * r * 0.15, -r * 0.03), ec4 + Vector2(s3 * r * 0.06, r * 0.04)], c_ink)
		ellipse(ci, ec4 + Vector2(s3 * r * 0.02, -r * 0.02), r * 0.055, r * 0.035, Color(0.86, 0.66, 0.3, eye_glow))
		ci.draw_circle(ec4 + Vector2(s3 * r * 0.03, -r * 0.025), r * 0.02, Color(1.0, 0.94, 0.72, 0.95))
		# 朱砂眼尾 + 眉（上挑）
		ci.draw_line(ec4 + Vector2(s3 * r * 0.15, -r * 0.03), ec4 + Vector2(s3 * r * 0.24, -r * 0.09), c_red, 2.2, true)
		ci.draw_line(hc + Vector2(s3 * r * 0.32, -r * 0.2), hc + Vector2(s3 * r * 0.06, -r * 0.14), c_ink, 2.8, true)
		ci.draw_line(hc + Vector2(s3 * r * 0.28, -r * 0.21), hc + Vector2(s3 * r * 0.2, -r * 0.25), c_ink, 1.8, true)
	# 眼下朱砂纹与裂纹（随阶段增多，面具有裂痕）
	ci.draw_line(hc + Vector2(0.0, -r * 0.14), hc + Vector2(r * 0.03, r * 0.1), c_mask_dd, 1.6, true)
	ci.draw_line(hc + Vector2(r * 0.2, -r * 0.3), hc + Vector2(r * 0.14, -r * 0.14), c_mask_dd, 1.4, true)
	if phase >= 2:
		ci.draw_line(hc + Vector2(-r * 0.24, -r * 0.34), hc + Vector2(-r * 0.1, -r * 0.16), c_red, 1.8, true)
	if phase >= 3:
		ci.draw_line(hc + Vector2(r * 0.3, -r * 0.26), hc + Vector2(r * 0.18, r * 0.04), c_red, 2.0, true)
		ci.draw_line(hc + Vector2(0.0, -r * 0.46), hc + Vector2(0.0, -r * 0.26), c_red, 2.0, true)
	# 额心朱砂竖纹
	ci.draw_line(hc + Vector2(0.0, -r * 0.38), hc + Vector2(0.0, -r * 0.24), c_red, 2.4, true)
	# 嘴：诡异上扬的朱砂裂口，露出金齿
	ci.draw_arc(hc + Vector2(0.0, r * 0.02), r * 0.24, deg_to_rad(15.0), deg_to_rad(165.0), 10, c_ink, 3.0, true)
	for i in 4:
		var tx: float = -r * 0.13 + float(i) * r * 0.09
		ci.draw_line(hc + Vector2(tx, r * 0.2), hc + Vector2(tx, r * 0.27), c_gold_l, 1.6, true)
	ci.draw_line(hc + Vector2(-r * 0.24, r * 0.04), hc + Vector2(-r * 0.34, r * 0.0), c_red, 1.8, true)
	ci.draw_line(hc + Vector2(r * 0.24, r * 0.04), hc + Vector2(r * 0.34, r * 0.0), c_red, 1.8, true)
	# 面具右颊垂落的纸穗
	for i in 3:
		var fx3: float = r * (0.3 + float(i) * 0.05)
		ci.draw_line(hc + Vector2(fx3, r * 0.24), hc + Vector2(fx3 + sway * 12.0, r * (0.5 + float(i) * 0.1)), c_red if i == 1 else c_gold_d, 1.6, true)

	# 前摇预警：巨大红色弧环 + 面具重影
	if windup >= 0.0:
		var k2: float = clampf(1.0 - windup / 0.28, 0.0, 1.0)
		ellipse_line(ci, Vector2(dir * r * 0.6, 0.0), r * (0.9 + 0.6 * k2), r * (0.9 + 0.6 * k2), Color(0.92, 0.42, 0.36, 0.75), 4.0, 30)
		ellipse_line(ci, Vector2(0.0, 0.0), r * (1.05 + 0.5 * k2), r * (1.05 + 0.5 * k2), Color(0.95, 0.8, 0.45, 0.5), 2.4, 30)
	_windup_arc(ci, r * 1.05, windup, time, Color(0.95, 0.6, 0.42))


# ————————————————————————————— 通用山野精怪（兜底） —————————————————————————————
static func _draw_fallback(ci: CanvasItem, r: float, is_boss: bool, kind: String, walk: float, windup: float, flash: float, time: float, dir: float, bob: float) -> void:
	var base := Color("#7A8A6A")
	var dark := base.darkened(0.32)
	var light := base.lightened(0.22)
	if is_boss:
		base = WINE
		dark = WINE.darkened(0.35)
		light = WINE.lightened(0.25)
	elif kind == "elite":
		base = Color("#B05A3C")
		dark = base.darkened(0.32)
		light = base.lightened(0.22)
	base = _t(base, flash)
	dark = _t(dark, flash)
	light = _t(light, flash)
	var c_gold := _t(GOLD, flash)
	var y := -bob
	# 岩土精怪：团块身体 + 苔藓 + 发光眼
	ellipse(ci, Vector2(0.0, -r * 0.2 + y), r * 0.82, r * 0.9, dark)
	ellipse(ci, Vector2(sway_x(walk, 3.0), -r * 0.3 + y), r * 0.72, r * 0.78, base)
	ellipse(ci, Vector2(-r * 0.22, -r * 0.48 + y), r * 0.36, r * 0.32, light)
	# 苔藓与小草
	for i in 4:
		var f: float = float(i) / 3.0
		var mx: float = lerpf(-r * 0.5, r * 0.5, f)
		ci.draw_line(Vector2(mx, -r * 0.86 + y), Vector2(mx + dir * 2.0, -r * 1.02 + y), Color(0.28, 0.4, 0.3, 0.9), 1.8, true)
	ci.draw_arc(Vector2(0.0, -r * 0.3 + y), r * 0.62, deg_to_rad(200.0), deg_to_rad(340.0), 10, Color(0.25, 0.36, 0.28, 0.55), 2.0, true)
	# 眼
	for s in [-1.0, 1.0]:
		var ec := Vector2(s * r * 0.24, -r * 0.28 + y)
		ellipse(ci, ec, r * 0.1, r * 0.075, Color(0.08, 0.07, 0.06, 0.95))
		ellipse(ci, ec, r * 0.05, r * 0.04, Color(0.95, 0.76, 0.32, 1.0))
	# 嘴
	ci.draw_line(Vector2(-r * 0.18, r * 0.0 + y), Vector2(r * 0.18, r * 0.0 + y), Color(0.08, 0.07, 0.06, 0.95), 2.0, true)
	# 足
	ellipse(ci, Vector2(-r * 0.36, r * 0.66 + y), r * 0.26, r * 0.14, dark)
	ellipse(ci, Vector2(r * 0.36, r * 0.66 + y), r * 0.26, r * 0.14, dark)
	if is_boss or kind == "elite":
		# 角/冠
		for s2 in [-1.0, 1.0]:
			poly(ci, [Vector2(s2 * r * 0.36, -r * 0.82 + y), Vector2(s2 * r * 0.68, -r * 1.36 + y), Vector2(s2 * r * 0.2, -r * 1.0 + y)], c_gold)
		ci.draw_arc(Vector2(0.0, -r * 0.2 + y), r * 0.92, 0.0, TAU, 30, c_gold, 3.0, true)
	_windup_arc(ci, r, windup, time)


static func sway_x(walk: float, amp: float) -> float:
	return sin(walk) * amp
