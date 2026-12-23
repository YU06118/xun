class_name MainMenu
extends CanvasLayer
## 主菜单（契约 4.4.5）：标题《醺》、副标题、按钮「新的微醺 / 继续 / 退出」。
## 信号：start_requested、continue_requested、quit_requested；方法：is_open()、open()、close()。
## 背景：水墨酒壶月夜（优先 assets/art/keyart/menu_ink.png，缺失时程序化：远山烟云、月轮、酒壶倒影、
## 流水、萤光、墨点、芦苇）。标题用系统行楷；不依赖外部素材或场景。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const KEYART_PATH := "res://assets/art/keyart/menu_ink.png"

signal start_requested
signal continue_requested
signal quit_requested

var _built: bool = false
var _signals_connected: bool = false
var _root: Control
var _bg: MenuBackdrop
var _continue_btn: Button
var _start_btn: Button
var _quit_btn: Button
var _settings_btn: Button
var _lang_btn: OptionButton
var _settings_overlay: PanelContainer
var _settings: SettingsPanel
var _settings_back: Button
var _hint_label: Label
var _anim_time: float = 0.0


## 墨迹飞白装饰（标题后方笔触）：自绘 Control。
class TitleInk extends Control:
	var time: float = 0.0
	var accent: Color = Color("#B08D57")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		# 底部大笔扫墨（多层半透明弧带）
		for layer in range(4):
			var t: float = float(layer) / 4.0
			var a: float = 0.26 * (1.0 - t * 0.72)
			var y0: float = h * (0.70 + t * 0.045)
			var pts := PackedVector2Array()
			var steps: int = 26
			for i in range(steps + 1):
				var k: float = float(i) / float(steps)
				var x: float = -w * 0.06 + w * 1.08 * k
				var y: float = y0 + sin(k * PI * 0.9) * h * 0.035 + sin(k * 9.0 + time * 0.25) * h * 0.008
				pts.append(Vector2(x, y))
			pts.append(Vector2(w * 1.04, h * (0.86 + t * 0.03)))
			pts.append(Vector2(-w * 0.06, h * (0.86 + t * 0.03)))
			draw_colored_polygon(pts, Color(0.04, 0.045, 0.05, a))
		# 飞白细笔触
		for i in range(9):
			var k: float = float(i) / 8.0
			var yy: float = h * (0.74 + k * 0.10)
			var x1: float = w * (0.04 + 0.10 * sin(float(i) * 1.9))
			var x2: float = w * (0.62 + 0.30 * cos(float(i) * 1.3))
			draw_line(Vector2(x1, yy), Vector2(x2, yy + h * 0.012), Color(0.72, 0.69, 0.62, 0.13 + 0.07 * k), 1.4)
		# 右上角点缀金线
		var fx: float = w * 0.86
		var fy: float = h * 0.06
		for i in range(3):
			draw_arc(Vector2(fx, fy + h * 0.16), h * (0.05 + float(i) * 0.035), -0.4, 1.9, 18, Color(accent, 0.22 - float(i) * 0.05), 1.4)
		# 飞溅墨点
		for i in range(11):
			var sx: float = w * (0.10 + 0.78 * fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0))
			var sy: float = h * (0.84 + 0.10 * fposmod(sin(float(i) * 78.233) * 12543.123, 1.0))
			var r: float = 1.2 + 2.6 * fposmod(sin(float(i) * 3.7) * 913.1, 1.0)
			draw_circle(Vector2(sx, sy), r, Color(0.03, 0.035, 0.04, 0.35))


## 朱砂印章：小方块阴刻，用于题签。
class SealStamp extends Control:
	var text: String = "醉"
	var color: Color = Color("#B53A2E")

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(46, 46)

	func _draw() -> void:
		var s: float = minf(size.x, size.y)
		if s < 8.0:
			return
		var o := (size - Vector2(s, s)) * 0.5
		draw_rect(Rect2(o.x + 1.0, o.y + 1.0, s - 2.0, s - 2.0), Color(color, 0.92))
		draw_rect(Rect2(o.x + 4.5, o.y + 4.5, s - 9.0, s - 9.0), Color(0.96, 0.92, 0.84, 0.55), false, 1.4)
		var f: Font = UiTheme.font_title()
		if f != null:
			var fs: int = int(s * 0.56)
			var tw: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var ascent: float = f.get_ascent(fs)
			draw_string(f, Vector2(o.x + (s - tw) * 0.5, o.y + s * 0.5 + ascent * 0.5 - s * 0.03), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.98, 0.94, 0.86, 0.95))


## 程序绘制背景：墨色渐变、远山三层、烟云、冷月、水面月光、酒壶与倒影、芦苇、萤光、墨点。
class MenuBackdrop extends Control:
	var time: float = 0.0
	var keyart: Texture2D = null
	var _grad_tex: GradientTexture2D = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		if ResourceLoader.exists(KEYART_PATH):
			var res: Resource = load(KEYART_PATH)
			if res is Texture2D:
				keyart = res

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		if keyart != null:
			_draw_keyart(w, h)
			_draw_overlay_mood(w, h)
			return
		# ---------- 墨色天空渐变 ----------
		var bands: int = 26
		for i in range(bands):
			var t: float = float(i) / float(bands - 1)
			var c := Color("#0A1013").lerp(Color("#16201F"), clampf(t * 1.35, 0.0, 1.0))
			c = c.lerp(Color("#1A1613"), clampf((t - 0.62) * 2.4, 0.0, 1.0))
			draw_rect(Rect2(0.0, h * t - 1.0, w, h / float(bands) + 2.0), c)
		# 远处星尘
		for i in range(46):
			var sx: float = w * fposmod(sin(float(i) * 12.9898 + 1.7) * 43758.5453, 1.0)
			var sy: float = h * 0.52 * fposmod(sin(float(i) * 78.233 + 5.1) * 12543.123, 1.0)
			var tw: float = 0.18 + 0.32 * (0.5 + 0.5 * sin(time * (0.5 + float(i % 5) * 0.17) + float(i) * 1.3))
			draw_circle(Vector2(sx, sy), 1.0 + float(i % 3) * 0.4, Color(0.86, 0.88, 0.84, tw * 0.6))
		# ---------- 月轮 ----------
		var moon_pos := Vector2(w * 0.725, h * 0.255)
		var moon_r: float = minf(w, h) * 0.088
		for i in range(9):
			var t3: float = float(i) / 9.0
			draw_circle(moon_pos, moon_r * (3.1 - 2.1 * t3), Color(0.74, 0.80, 0.78, 0.016 + 0.024 * t3))
		draw_circle(moon_pos, moon_r, Color("#DAD6C4"))
		draw_circle(moon_pos + Vector2(moon_r * 0.10, moon_r * 0.06), moon_r * 0.86, Color("#C9C5B1"))
		# 月面阴影斑（淡）
		for i in range(5):
			var ang: float = float(i) * 1.37
			var rr: float = moon_r * (0.22 + 0.14 * float(i % 3))
			draw_circle(moon_pos + Vector2(cos(ang), sin(ang)) * moon_r * (0.34 + 0.12 * float(i % 2)), rr, Color(0.68, 0.67, 0.59, 0.20))
		draw_circle(moon_pos + Vector2(-moon_r * 0.22, -moon_r * 0.24), moon_r * 0.34, Color(0.92, 0.90, 0.80, 0.30))
		# 月前薄云（横向飘移）
		for i in range(4):
			var cy: float = moon_pos.y + moon_r * (0.55 + float(i) * 0.34)
			var drift: float = fposmod(time * (7.0 + float(i) * 2.5) + float(i) * 260.0, w + 620.0) - 310.0
			var span: float = w * (0.34 + 0.08 * float(i % 2))
			draw_arc(Vector2(drift, cy), span, PI + 0.12, TAU - 0.12, 40, Color(0.72, 0.77, 0.75, 0.055), moon_r * 0.42)
			draw_arc(Vector2(drift + span * 0.4, cy + 4.0), span * 0.7, PI + 0.2, TAU - 0.2, 30, Color(0.78, 0.82, 0.80, 0.04), moon_r * 0.28)
		# ---------- 远山三层（逐列竖条） ----------
		_draw_ridge(w, h, 0.585, 0.052, 0.011, 0.42, 1.2, Color("#394B4E"), Color(0.62, 0.72, 0.72, 0.10), 88, 0.85, false)
		_draw_ridge(w, h, 0.655, 0.060, 0.013, 0.30, 0.9, Color("#253538"), Color(0.60, 0.70, 0.69, 0.12), 76, 1.36, true)
		_draw_ridge(w, h, 0.725, 0.052, 0.012, 0.46, 1.04, Color("#131D1F"), Color(0.55, 0.64, 0.62, 0.10), 96, 0.76, true)
		# ---------- 烟云带 ----------
		for i in range(5):
			var my: float = h * (0.60 + float(i) * 0.035)
			var off: float = sin(time * 0.18 + float(i) * 1.7) * w * 0.035 + fposmod(time * (3.0 + float(i) * 1.4), 180.0) - 60.0
			draw_arc(Vector2(w * 0.22 + off, my), w * 0.22, PI + 0.25, TAU - 0.25, 26, Color(0.68, 0.75, 0.74, 0.055), h * 0.014)
			draw_arc(Vector2(w * 0.62 - off * 0.6, my + h * 0.012), w * 0.26, PI + 0.3, TAU - 0.3, 26, Color(0.68, 0.75, 0.74, 0.045), h * 0.012)
		# ---------- 水面 ----------
		_draw_water(w, h, moon_pos, moon_r)
		# ---------- 远处亭台剪影（右侧山脊） ----------
		_draw_pavilion(Vector2(w * 0.885, h * 0.648), minf(w, h) * 0.085)
		# ---------- 酒壶与倒影 ----------
		var pot_pos := Vector2(w * 0.585, h * 0.665)
		var pot_scale: float = minf(w, h) * 0.155
		# 水面倒影（先画，被水波叠上）
		_draw_pot(Vector2(pot_pos.x, h * 0.93), pot_scale, 0.16, true)
		for i in range(8):
			var yy: float = h * 0.845 + float(i) * h * 0.016
			var alpha: float = 0.14 * (1.0 - float(i) / 8.0)
			var roff: float = sin(time * 0.8 + float(i) * 1.4) * w * 0.010
			var rw: float = w * (0.16 - float(i) * 0.012)
			draw_line(Vector2(pot_pos.x - rw + roff, yy), Vector2(pot_pos.x + rw + roff, yy), Color(0.74, 0.64, 0.46, alpha), 1.6)
		_draw_pot(pot_pos, pot_scale, 1.0, false)
		# 酒气青烟（壶嘴上方）
		for i in range(5):
			var sp := Vector2(pot_pos.x - pot_scale * 0.80, pot_pos.y - pot_scale * 0.90)
			var ph: float = time * 0.55 + float(i) * 0.9
			var pts := PackedVector2Array()
			for k in range(9):
				var t4: float = float(k) / 8.0
				pts.append(sp + Vector2(sin(ph + t4 * 4.2) * pot_scale * 0.14 * t4, -t4 * pot_scale * 0.95))
			for k in range(8):
				var a: float = 0.11 * (1.0 - float(k) / 8.0)
				draw_line(pts[k], pts[k + 1], Color(0.82, 0.76, 0.62, a), 2.0 + float(k) * 0.4)
		# ---------- 前景芦苇（左右下角，随风） ----------
		_draw_reeds(w, h)
		# ---------- 萤光粒子 ----------
		_draw_fireflies(w, h, 26)
		# ---------- 四角墨晕压边 ----------
		_draw_corner_ink(w, h)

	func _draw_keyart(w: float, h: float) -> void:
		draw_texture_rect(keyart, Rect2(0.0, 0.0, w, h), false)
		if _grad_tex == null:
			var g := Gradient.new()
			g.set_color(0, Color(0.02, 0.03, 0.035, 0.0))
			g.set_color(1, Color(0.02, 0.03, 0.035, 0.72))
			g.add_point(0.55, Color(0.02, 0.03, 0.035, 0.06))
			_grad_tex = GradientTexture2D.new()
			_grad_tex.gradient = g
			_grad_tex.width = 8
			_grad_tex.height = 64
			_grad_tex.fill_from = Vector2(0.5, 0.0)
			_grad_tex.fill_to = Vector2(0.5, 1.0)
		draw_texture_rect(_grad_tex, Rect2(0.0, 0.0, w, h), false)
		# 左侧压暗，保证标题与按钮可读
		for i in range(10):
			var t: float = float(i) / 10.0
			draw_rect(Rect2(0.0, 0.0, w * (0.42 - 0.36 * t), h), Color(0.015, 0.018, 0.02, 0.085))

	func _draw_overlay_mood(w: float, h: float) -> void:
		# 动态萤光 / 酒气 / 细尘（叠在关键图上，保持画面呼吸感）
		_draw_fireflies(w, h, 22)
		for i in range(4):
			var my: float = h * (0.55 + float(i) * 0.07)
			var off: float = fposmod(time * (4.0 + float(i) * 2.0) + float(i) * 200.0, w + 500.0) - 250.0
			draw_arc(Vector2(off, my), w * 0.2, PI + 0.3, TAU - 0.3, 24, Color(0.72, 0.78, 0.76, 0.04), h * 0.016)
		_draw_corner_ink(w, h)

	func _draw_ridge(w: float, h: float, base: float, amp: float, freq: float, phase: float, speed: float, color: Color, rim: Color, steps: int, seed_w: float, trees: bool) -> void:
		var ys := PackedFloat32Array()
		ys.resize(steps + 1)
		for i in range(steps + 1):
			var x: float = float(i) / float(steps)
			var ridge: float = 0.55 + 0.28 * sin(x * 6.2 * freq + phase) + 0.14 * sin(x * 17.0 * freq + phase * 2.3) + 0.06 * sin(x * 39.0 * freq + seed_w * 5.0)
			ys[i] = h * base - h * amp * ridge
		for i in range(steps):
			var xa: float = w * float(i) / float(steps)
			var xb: float = w * float(i + 1) / float(steps) + 1.0
			var ya: float = ys[i]
			var yb: float = ys[i + 1]
			# 竖条填充到画面底
			draw_rect(Rect2(xa, minf(ya, yb), xb - xa, h * 0.95 - minf(ya, yb)), color)
			# 山脊亮边
			draw_line(Vector2(xa, ya), Vector2(xb, yb), rim, 1.5)
			# 山腰雾气渐变（叠一层浅色竖条）
			draw_rect(Rect2(xa, minf(ya, yb) + 2.0, xb - xa, h * 0.10), Color(rim.r, rim.g, rim.b, 0.035))
			if trees and i % 3 == 0:
				var tx: float = (xa + xb) * 0.5
				var ty: float = minf(ya, yb)
				var th: float = h * (0.012 + 0.012 * fposmod(sin(float(i) * 7.3 + seed_w) * 53.7, 1.0))
				draw_colored_polygon(PackedVector2Array([
					Vector2(tx - th * 0.32, ty + 1.0), Vector2(tx, ty - th), Vector2(tx + th * 0.32, ty + 1.0),
				]), Color(color.darkened(0.18), 0.95))

	func _draw_water(w: float, h: float, moon_pos: Vector2, moon_r: float) -> void:
		# 水面底（由岸线向下加深）
		var top: float = h * 0.735
		var bands: int = 14
		for i in range(bands):
			var t: float = float(i) / float(bands - 1)
			var c := Color("#172224").lerp(Color("#0A1012"), t)
			draw_rect(Rect2(0.0, top + (h - top) * float(i) / float(bands), w, (h - top) / float(bands) + 1.5), c)
		# 岸线细亮边
		draw_line(Vector2(0.0, top), Vector2(w, top), Color(0.58, 0.68, 0.66, 0.16), 1.5)
		# 月光水柱（月下粼粼）
		for i in range(26):
			var t2: float = float(i) / 25.0
			var yy: float = top + h * 0.012 + (h - top) * t2 * 0.90
			var span: float = moon_r * (0.42 + 1.1 * t2)
			var off: float = sin(time * (0.8 + t2 * 1.2) + float(i) * 1.9) * moon_r * 0.55 * t2
			var alpha: float = (0.22 - 0.13 * t2) * (0.65 + 0.35 * sin(time * 1.6 + float(i) * 2.3))
			draw_line(Vector2(moon_pos.x - span + off, yy), Vector2(moon_pos.x + span * 0.9 + off, yy), Color(0.86, 0.84, 0.72, alpha), 2.2 + t2 * 1.2)
		# 横向水纹
		for i in range(22):
			var t3: float = float(i) / 21.0
			var yy2: float = top + 8.0 + (h - top - 10.0) * t3
			var x1: float = fposmod(sin(float(i) * 5.13 + 0.4) * 0.5 + 0.5 + sin(time * 0.12 + float(i)) * 0.02, 1.0) * w
			var len: float = w * (0.04 + 0.09 * fposmod(sin(float(i) * 2.7 + 1.1) * 17.0, 1.0))
			var drift2: float = sin(time * 0.35 + float(i) * 0.9) * w * 0.008
			draw_line(Vector2(x1 + drift2, yy2), Vector2(x1 + len + drift2, yy2), Color(0.62, 0.70, 0.68, 0.06 + 0.05 * t3), 1.4)

	func _draw_pavilion(base: Vector2, s: float) -> void:
		var c := Color("#0E1719")
		# 台基
		draw_rect(Rect2(base.x - s * 0.5, base.y - s * 0.08, s, s * 0.10), c)
		# 立柱
		for i in range(4):
			var px: float = base.x - s * 0.36 + float(i) * s * 0.24
			draw_rect(Rect2(px - 2.0, base.y - s * 0.52, 4.0, s * 0.46), c)
		# 两层翘檐屋顶（折线）
		for lv in range(2):
			var rw: float = s * (0.62 - float(lv) * 0.16)
			var ry: float = base.y - s * (0.50 + float(lv) * 0.28)
			var pts := PackedVector2Array([
				Vector2(base.x - rw, ry), Vector2(base.x - rw * 0.62, ry - s * 0.10),
				Vector2(base.x + rw * 0.62, ry - s * 0.10), Vector2(base.x + rw, ry),
				Vector2(base.x + rw * 0.8, ry + s * 0.045), Vector2(base.x - rw * 0.8, ry + s * 0.045),
			])
			draw_colored_polygon(pts, c)
			# 檐口亮线
			draw_line(Vector2(base.x - rw, ry), Vector2(base.x + rw, ry), Color(0.62, 0.70, 0.68, 0.22), 1.4)
		# 塔刹
		draw_line(Vector2(base.x, base.y - s * 1.06), Vector2(base.x, base.y - s * 1.22), c, 2.4)
		# 灯笼暖光
		var lamp := Vector2(base.x, base.y - s * 0.28)
		for i in range(5):
			var t: float = float(i) / 5.0
			draw_circle(lamp, s * (0.42 - 0.34 * t), Color(0.88, 0.64, 0.35, 0.022 + 0.03 * t))
		draw_circle(lamp, s * 0.055, Color(0.93, 0.70, 0.40, 0.9))
		draw_circle(lamp, s * 0.028, Color(1.0, 0.88, 0.64, 0.95))

	## 画一只酒壶：壶身双层、釉色渐层、高光、壶嘴、壶把、红绳、壶盖、题签。
	func _draw_pot(pos: Vector2, s: float, alpha: float = 1.0, mirror: bool = false) -> void:
		var body := Color(0.10, 0.115, 0.12, alpha)
		var body_hi := Color(0.22, 0.27, 0.27, alpha)
		var edge := Color(0.72, 0.58, 0.36, 0.88 * alpha)
		var glow := Color(0.56, 0.19, 0.21, 0.72 * alpha)
		if mirror:
			# 用低调的倒影：只画壶身暗影，避免水面过亮
			draw_circle(pos + Vector2(0.0, -s * 0.30), s * 0.50, Color(0.04, 0.05, 0.05, 0.55 * alpha))
			return
		# 壶身渐层（下大上小）
		for i in range(5):
			var t: float = float(i) / 4.0
			draw_circle(pos + Vector2(0.0, s * 0.30), s * (0.54 - t * 0.06), body.lerp(body_hi, t * 0.22))
		draw_circle(pos + Vector2(0.0, -s * 0.30), s * 0.38, body)
		draw_circle(pos + Vector2(0.0, -s * 0.31), s * 0.33, body.lerp(body_hi, 0.22))
		# 壶内酒液微光
		draw_circle(pos + Vector2(-s * 0.10, s * 0.36), s * 0.26, glow)
		draw_circle(pos + Vector2(-s * 0.16, s * 0.30), s * 0.12, Color(0.76, 0.34, 0.30, 0.55 * alpha))
		# 釉面高光弧
		draw_arc(pos + Vector2(-s * 0.12, s * 0.20), s * 0.34, -2.35, -0.95, 16, Color(0.85, 0.90, 0.88, 0.26), 3.0)
		draw_arc(pos + Vector2(-s * 0.22, s * 0.20), s * 0.40, -2.85, -2.35, 8, Color(0.90, 0.93, 0.90, 0.34), 2.0)
		# 描边（双线）
		draw_arc(pos + Vector2(0.0, s * 0.30), s * 0.54, 0.0, TAU, 44, edge, 2.6)
		draw_arc(pos + Vector2(0.0, -s * 0.30), s * 0.38, 0.0, TAU, 34, edge, 2.4)
		draw_arc(pos + Vector2(0.0, s * 0.30), s * 0.59, 0.2, 2.6, 22, Color(edge, 0.30), 1.2)
		# 壶嘴（左上斜出，渐细）
		draw_line(pos + Vector2(-s * 0.30, -s * 0.44), pos + Vector2(-s * 0.78, -s * 0.92), body, s * 0.17)
		draw_line(pos + Vector2(-s * 0.30, -s * 0.44), pos + Vector2(-s * 0.78, -s * 0.92), edge, 2.2)
		draw_circle(pos + Vector2(-s * 0.80, -s * 0.94), s * 0.045, Color(edge, 0.9))
		# 壶把（右侧弧 + 红绳缠绕）
		draw_arc(pos + Vector2(s * 0.54, -s * 0.06), s * 0.32, -1.15, 1.15, 22, body, s * 0.14)
		draw_arc(pos + Vector2(s * 0.54, -s * 0.06), s * 0.32, -1.15, 1.15, 22, edge, 2.2)
		for i in range(4):
			var a: float = -0.75 + float(i) * 0.42
			var rp := Vector2(s * 0.54, -s * 0.06) + Vector2(cos(a), sin(a)) * s * 0.32
			draw_circle(rp, s * 0.045, Color(0.62, 0.16, 0.17, 0.9))
		# 壶口细绳与垂穗
		draw_arc(pos + Vector2(0.0, -s * 0.66), s * 0.22, 0.25, PI - 0.25, 14, Color(0.62, 0.16, 0.17, 0.95), 3.0)
		draw_line(pos + Vector2(s * 0.20, -s * 0.62), pos + Vector2(s * 0.26, -s * 0.34), Color(0.62, 0.16, 0.17, 0.9), 2.4)
		draw_circle(pos + Vector2(s * 0.26, -s * 0.32), s * 0.035, Color(0.78, 0.60, 0.34, 0.95))
		# 壶盖与顶钮
		draw_rect(Rect2(pos.x - s * 0.24, pos.y - s * 0.77, s * 0.48, s * 0.12), body)
		draw_rect(Rect2(pos.x - s * 0.24, pos.y - s * 0.77, s * 0.48, s * 0.05), body_hi)
		draw_line(Vector2(pos.x - s * 0.24, pos.y - s * 0.65), Vector2(pos.x + s * 0.24, pos.y - s * 0.65), edge, 2.0)
		draw_circle(pos + Vector2(0.0, -s * 0.86), s * 0.095, body)
		draw_arc(pos + Vector2(0.0, -s * 0.86), s * 0.095, 0.0, TAU, 18, edge, 2.0)
		# 壶身题签（宣纸小方 + 墨字「酒」）
		var tag := Rect2(pos.x - s * 0.19, pos.y + s * 0.08, s * 0.38, s * 0.34)
		draw_rect(tag, Color(0.80, 0.75, 0.62, 0.88))
		draw_rect(tag, Color(0.45, 0.33, 0.20, 0.7), false, 1.2)
		var f: Font = UiTheme.font_title()
		if f != null:
			var fs: int = int(s * 0.30)
			var tw: float = f.get_string_size("酒", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var asc: float = f.get_ascent(fs)
			draw_string(f, Vector2(tag.position.x + (tag.size.x - tw) * 0.5, tag.position.y + tag.size.y * 0.5 + asc * 0.5 - 2.0), "酒", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.14, 0.11, 0.09, 0.92))

	func _draw_reeds(w: float, h: float) -> void:
		var c := Color(0.045, 0.06, 0.058, 0.92)
		var base_y: float = h * 1.02
		for side in range(2):
			var dir: float = 1.0 if side == 0 else -1.0
			var base_x: float = (w * 0.02) if side == 0 else (w * 0.98)
			for i in range(16):
				var t: float = float(i) / 15.0
				var bx: float = base_x + dir * (t * w * 0.105 + 12.0 * sin(float(i) * 5.1))
				var bh: float = h * (0.10 + 0.12 * fposmod(sin(float(i) * 3.7 + 0.4) * 31.0, 1.0))
				var sway: float = sin(time * (0.9 + float(i % 4) * 0.18) + float(i) * 0.8 + float(side) * 1.7) * h * 0.022
				var pts := PackedVector2Array()
				for k in range(6):
					var u: float = float(k) / 5.0
					pts.append(Vector2(bx + dir * (u * u * h * 0.02) + sway * u * u, base_y - bh * u))
				for k in range(5):
					var thick: float = 2.6 if i % 3 == 0 else 1.8
					draw_line(pts[k], pts[k + 1], c, thick)
				# 芦花穗
				if i % 2 == 0:
					var tip: Vector2 = pts[5]
					draw_circle(tip + Vector2(sway * 0.12 - dir * 4.0, -2.0), 3.2, Color(0.35, 0.33, 0.27, 0.75))
					draw_line(tip, tip + Vector2(-dir * 10.0 + sway * 0.1, -14.0), Color(0.40, 0.37, 0.30, 0.65), 2.0)
					draw_line(tip, tip + Vector2(-dir * 4.0 + sway * 0.2, -20.0), Color(0.40, 0.37, 0.30, 0.55), 1.8)

	func _draw_fireflies(w: float, h: float, count: int) -> void:
		for i in range(count):
			var seed_a: float = float(i) * 2.399963
			var seed_b: float = float(i) * 1.618034
			var cx: float = w * (0.14 + 0.74 * fposmod(sin(seed_a * 1.7) * 0.5 + 0.5, 1.0))
			var cy: float = h * (0.42 + 0.40 * fposmod(sin(seed_b * 2.3) * 0.5 + 0.5, 1.0))
			var px: float = cx + sin(time * (0.20 + 0.07 * float(i % 5)) + seed_a) * w * 0.035
			var py: float = cy + cos(time * (0.26 + 0.05 * float(i % 4)) + seed_b) * h * 0.028
			var pulse: float = 0.30 + 0.70 * pow(0.5 + 0.5 * sin(time * (0.8 + 0.13 * float(i % 6)) + seed_b * 3.0), 2.0)
			var r: float = 1.6 + float(i % 3) * 0.8
			draw_circle(Vector2(px, py), r * 4.2, Color(0.92, 0.80, 0.45, 0.035 * pulse))
			draw_circle(Vector2(px, py), r * 1.8, Color(0.95, 0.84, 0.50, 0.10 * pulse))
			draw_circle(Vector2(px, py), r * 0.72, Color(1.0, 0.93, 0.66, 0.85 * pulse))
		# 漂浮墨点
		for i in range(9):
			var fx: float = w * fposmod(sin(float(i) * 9.13 + 0.7) * 0.5 + 0.5, 1.0)
			var fy: float = h * (0.16 + 0.62 * fposmod(sin(float(i) * 3.31) * 0.5 + 0.5, 1.0))
			var fy2: float = fy + sin(time * 0.18 + float(i)) * 14.0
			draw_circle(Vector2(fx + sin(time * 0.11 + float(i) * 2.0) * 18.0, fy2), 2.0 + float(i % 3), Color(0.02, 0.025, 0.03, 0.28))

	func _draw_corner_ink(w: float, h: float) -> void:
		# 四角墨晕（多层圆，压暗边缘）
		var corners := [
			[Vector2(0.0, 0.0), 1.0, 1.0], [Vector2(w, 0.0), -1.0, 1.0],
			[Vector2(0.0, h), 1.0, -1.0], [Vector2(w, h), -1.0, -1.0],
		]
		for c in corners:
			var origin: Vector2 = c[0]
			var sx: float = c[1]
			var sy: float = c[2]
			for i in range(7):
				var t: float = float(i) / 6.0
				var rr: float = minf(w, h) * (0.32 - 0.20 * t)
				draw_circle(origin + Vector2(sx * rr * 0.12, sy * rr * 0.10), rr, Color(0.015, 0.018, 0.02, 0.075))


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	_connect_signals()
	refresh_continue_state()


func _process(delta: float) -> void:
	if _bg != null and visible:
		_anim_time += delta
		_bg.time = _anim_time
		_bg.queue_redraw()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.name = "MainMenuRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_bg = MenuBackdrop.new()
	_bg.name = "Backdrop"
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_root.add_child(_bg)

	# 右侧竖排题诗（行楷）
	var poem := UiTheme.make_title_label("醉\n里\n不\n知\n身\n是\n客", 34, Color(UiTheme.GOLD_BRIGHT, 0.78))
	poem.name = "VerticalPoem"
	poem.anchor_left = 1.0
	poem.anchor_right = 1.0
	poem.anchor_top = 0.0
	poem.anchor_bottom = 0.0
	poem.offset_left = -142.0
	poem.offset_right = -74.0
	poem.offset_top = 156.0
	poem.offset_bottom = 560.0
	poem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	poem.add_theme_constant_override("line_spacing", 6)
	poem.add_theme_constant_override("outline_size", 4)
	poem.add_theme_color_override("font_outline_color", Color(0.02, 0.025, 0.03, 0.75))
	_root.add_child(poem)

	# 诗末小印
	var seal := SealStamp.new()
	seal.name = "PoemSeal"
	seal.text = "醺"
	seal.anchor_left = 1.0
	seal.anchor_right = 1.0
	seal.offset_left = -126.0
	seal.offset_right = -88.0
	seal.offset_top = 578.0
	seal.offset_bottom = 616.0
	_root.add_child(seal)

	var margin := MarginContainer.new()
	margin.name = "MenuMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 118)
	margin.add_theme_constant_override("margin_top", 64)
	margin.add_theme_constant_override("margin_right", 180)
	margin.add_theme_constant_override("margin_bottom", 74)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(col)

	# ---------- 标题区：墨迹 + 行楷「醺」 ----------
	var title_stack := Control.new()
	title_stack.custom_minimum_size = Vector2(560, 280)
	title_stack.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(title_stack)

	var ink := TitleInk.new()
	ink.name = "TitleInk"
	ink.time = 0.0
	ink.position = Vector2(-36, 60)
	ink.size = Vector2(540, 220)
	title_stack.add_child(ink)

	var title := UiTheme.make_title_label("醺", 196, UiTheme.MOON)
	title.name = "TitleLabel"
	title.add_theme_color_override("font_shadow_color", Color(0.42, 0.12, 0.13, 0.62))
	title.add_theme_constant_override("shadow_offset_x", 6)
	title.add_theme_constant_override("shadow_offset_y", 8)
	title.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04, 0.85))
	title.add_theme_constant_override("outline_size", 5)
	title.position = Vector2(10, -6)
	title_stack.add_child(title)

	# 标题右下角小字：题眼
	var title_side := UiTheme.make_title_label("酒", 40, Color(UiTheme.GOLD_BRIGHT, 0.92))
	title_side.position = Vector2(266, 92)
	title_stack.add_child(title_side)
	var title_seal := SealStamp.new()
	title_seal.text = "醉"
	title_seal.position = Vector2(268, 156)
	title_seal.size = Vector2(50, 50)
	title_stack.add_child(title_seal)

	# 分隔线
	var div := UiTheme.make_divider(470, Color(UiTheme.GOLD, 0.72), true)
	div.custom_minimum_size = Vector2(470, 14)
	col.add_child(div)

	var sub := UiTheme.make_label("一 场 醉 梦 　·　 八 区 怪 谈", 27, UiTheme.GOLD_BRIGHT)
	sub.name = "SubtitleLabel"
	UiTheme.add_outline(sub, 3, Color(0.03, 0.028, 0.025, 0.7))
	col.add_child(sub)
	var sp_sub := Control.new()
	sp_sub.custom_minimum_size = Vector2(0, 6)
	col.add_child(sp_sub)
	var sub2 := UiTheme.make_label("规矩在字里，也在字外——古村夜雨，酒壶里住着个老酒鬼。", 19, Color(UiTheme.MIST, 0.92))
	sub2.name = "Subtitle2Label"
	UiTheme.add_outline(sub2, 3, Color(0.03, 0.028, 0.025, 0.7))
	col.add_child(sub2)

	# 弹性空白，把按钮压到下方
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	# ---------- 按钮区：漆器底板 + 卷轴按钮 ----------
	var btn_panel := PanelContainer.new()
	btn_panel.name = "MenuButtonPanel"
	var bp_sb := UiTheme.make_sb(Color(0.042, 0.04, 0.038, 0.56), Color(UiTheme.GOLD, 0.34), 1, 8, 26, 20)
	bp_sb.border_width_left = 3
	bp_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	bp_sb.shadow_size = 18
	bp_sb.shadow_offset = Vector2(0, 8)
	btn_panel.add_theme_stylebox_override("panel", bp_sb)
	btn_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(btn_panel)

	var btn_box := VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 14)
	btn_box.custom_minimum_size = Vector2(430, 0)
	btn_panel.add_child(btn_box)

	_start_btn = UiTheme.make_accent_button(DataTables.t("menu.start", "新的微醺"), 28)
	_start_btn.name = "StartButton"
	_start_btn.custom_minimum_size = Vector2(430, 64)
	_start_btn.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	_start_btn.pressed.connect(_on_start_pressed)
	btn_box.add_child(_start_btn)
	_decorate_button(_start_btn, true)

	_continue_btn = UiTheme.make_button(DataTables.t("menu.continue", "继续"), 26)
	_continue_btn.name = "ContinueButton"
	_continue_btn.custom_minimum_size = Vector2(430, 62)
	_continue_btn.pressed.connect(_on_continue_pressed)
	_continue_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn_box.add_child(_continue_btn)
	_decorate_button(_continue_btn, false)

	# 设置入口（FB-002）：复用共享 SettingsPanel，与暂停菜单同一套逻辑
	_settings_btn = UiTheme.make_button(DataTables.t("settings.title", "设置"), 26)
	_settings_btn.name = "SettingsButton"
	_settings_btn.custom_minimum_size = Vector2(430, 62)
	_settings_btn.pressed.connect(_on_settings_pressed)
	btn_box.add_child(_settings_btn)
	_decorate_button(_settings_btn, false)

	_quit_btn = UiTheme.make_button(DataTables.t("menu.quit", "退出"), 26)
	_quit_btn.name = "QuitButton"
	_quit_btn.custom_minimum_size = Vector2(430, 60)
	_quit_btn.pressed.connect(_on_quit_pressed)
	btn_box.add_child(_quit_btn)
	_decorate_button(_quit_btn, false)

	# M7：主菜单语言快捷选择（与暂停菜单同一套键）
	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 10)
	lang_row.custom_minimum_size = Vector2(430, 0)
	btn_box.add_child(lang_row)
	var lang_label := UiTheme.make_label(DataTables.t("settings.language", "语言"), 18, Color(UiTheme.GOLD, 0.9))
	lang_row.add_child(lang_label)
	_lang_btn = OptionButton.new()
	_lang_btn.name = "LanguageSelect"
	_lang_btn.custom_minimum_size = Vector2(300, 44)
	_lang_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for lang in GameState.LOCALES:
		_lang_btn.add_item(_locale_label(str(lang)))
	_lang_btn.select(_locale_index(GameState.get_language()))
	_lang_btn.item_selected.connect(_on_language_selected)
	lang_row.add_child(_lang_btn)
	UiTheme.style_option_button(_lang_btn)

	# 设置弹层：遮罩 + 共享设置面板 + 返回
	_settings_overlay = PanelContainer.new()
	_settings_overlay.name = "SettingsOverlay"
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_settings_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.022, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.add_child(dim)
	var settings_center := CenterContainer.new()
	settings_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_overlay.add_child(settings_center)
	var settings_panel: PanelContainer = UiTheme.make_decor_panel_container(Color(0.060, 0.056, 0.052, 0.96), Color(UiTheme.GOLD, 0.86), 38, 28)
	settings_panel.name = "SettingsPanelBox"
	settings_panel.custom_minimum_size = Vector2(560, 0)
	settings_center.add_child(settings_panel)
	var settings_v := VBoxContainer.new()
	settings_v.add_theme_constant_override("separation", 14)
	settings_panel.add_child(settings_v)
	var settings_title := UiTheme.make_title_label(DataTables.t("settings.title", "设置"), 38, UiTheme.GOLD_BRIGHT)
	settings_title.name = "SettingsTitle"
	settings_v.add_child(settings_title)
	_settings = SettingsPanel.new()
	_settings.name = "SharedSettings"
	settings_v.add_child(_settings)
	_settings_back = UiTheme.make_button(DataTables.t("common.back", "返回"), 24)
	_settings_back.name = "SettingsBack"
	_settings_back.custom_minimum_size = Vector2(430, 52)
	_settings_back.pressed.connect(_on_settings_back)
	settings_v.add_child(_settings_back)
	_settings_overlay.visible = false

	# 底部提示
	_hint_label = UiTheme.make_label("WASD 移动　·　空格 翻滚　·　左键 普攻　·　F 交互　·　Tab 系统面板　·　Esc 暂停", 16, Color(UiTheme.MIST, 0.78))
	_hint_label.name = "HintLabel"
	_hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_label.offset_left = 120.0
	_hint_label.offset_top = -54.0
	_hint_label.offset_bottom = -28.0
	_hint_label.offset_right = 1320.0
	UiTheme.add_outline(_hint_label, 3, Color(0.02, 0.02, 0.02, 0.6))
	_root.add_child(_hint_label)

	var credits := UiTheme.make_label("彩蛋 NPC 原案：雅", 15, Color(UiTheme.MIST, 0.62))
	credits.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	credits.offset_left = -260.0
	credits.offset_top = -76.0
	credits.offset_bottom = -56.0
	credits.offset_right = -44.0
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(credits)

	var version := UiTheme.make_label("v1.14 霸体 / 格挡破防 / 受击硬直版", 15, Color(UiTheme.MIST, 0.62))
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.offset_left = -260.0
	version.offset_top = -52.0
	version.offset_bottom = -28.0
	version.offset_right = -44.0
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(version)

	_ignore_mouse_except_buttons(_root)
	# 设置弹层与遮罩需要拦截点击，避免穿透到主菜单按钮
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	if _settings_overlay.get_child_count() > 0:
		_settings_overlay.get_child(0).mouse_filter = Control.MOUSE_FILTER_STOP


## 给按钮叠一圈卷轴/漆器装饰笔触（自绘在 Button 的 draw 信号上，不拦截鼠标）。
func _decorate_button(btn: Button, accent: bool) -> void:
	if btn == null:
		return
	btn.draw.connect(_draw_button_deco.bind(btn, accent))


func _draw_button_deco(btn: Button, accent: bool) -> void:
	var w: float = btn.size.x
	var h: float = btn.size.y
	if w < 40.0 or h < 16.0:
		return
	var hot: bool = btn.is_hovered() or btn.has_focus()
	var gold := Color(UiTheme.GOLD_BRIGHT, 0.95 if (hot or accent) else 0.62)
	# 左右两侧小菱形钉 + 细线
	var cy: float = h * 0.5
	_draw_diamond(btn, Vector2(16.0, cy), 4.0, gold)
	_draw_diamond(btn, Vector2(w - 16.0, cy), 4.0, Color(gold, gold.a * 0.8))
	btn.draw_line(Vector2(26.0, cy), Vector2(34.0, cy), Color(gold, gold.a * 0.7), 1.4)
	btn.draw_line(Vector2(w - 34.0, cy), Vector2(w - 26.0, cy), Color(gold, gold.a * 0.6), 1.4)
	# 底部细金线
	btn.draw_line(Vector2(34.0, h - 7.0), Vector2(w - 34.0, h - 7.0), Color(gold, 0.35 if not hot else 0.6), 1.0)
	# 悬停时左侧酒红印点
	if hot:
		btn.draw_circle(Vector2(10.0, cy), 3.0, Color(UiTheme.WINE_BRIGHT, 0.85))


func _draw_diamond(ctrl: Control, center: Vector2, r: float, c: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0, -r), center + Vector2(r * 1.4, 0),
		center + Vector2(0, r), center + Vector2(-r * 1.4, 0),
	])
	ctrl.draw_colored_polygon(pts, c)


## 背景/文字不拦截鼠标，按钮正常响应；根节点保持 STOP（菜单打开时挡住游戏点击）。
func _ignore_mouse_except_buttons(node: Node) -> void:
	if node != _root and node is Control and not (node is Button):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse_except_buttons(child)


func _connect_signals() -> void:
	if _signals_connected:
		return
	_signals_connected = true
	for b in [_start_btn, _continue_btn, _settings_btn, _quit_btn]:
		if b != null:
			b.pressed.connect(_on_any_button_clicked)


func _on_any_button_clicked() -> void:
	UiTheme.play_click(self)


func _on_start_pressed() -> void:
	start_requested.emit()


func _on_continue_pressed() -> void:
	if _continue_btn.disabled:
		return
	continue_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()


func _on_settings_pressed() -> void:
	_settings.refresh()
	_settings.restore_slider_input()
	if _settings_overlay != null:
		_settings_overlay.visible = true


func _on_settings_back() -> void:
	if _settings_overlay != null:
		_settings_overlay.visible = false


func _locale_label(lang: String) -> String:
	match lang:
		"zh_CN": return DataTables.t("settings.lang_zh_CN", "简体中文")
		"zh_TW": return DataTables.t("settings.lang_zh_TW", "繁體中文")
		"en_US": return DataTables.t("settings.lang_en_US", "English")
		"ja_JP": return DataTables.t("settings.lang_ja_JP", "日本語")
		_: return lang


func _locale_index(lang: String) -> int:
	var idx: int = GameState.LOCALES.find(lang)
	return idx if idx >= 0 else 0


func _on_language_selected(idx: int) -> void:
	if idx < 0 or idx >= GameState.LOCALES.size():
		return
	var lang: String = str(GameState.LOCALES[idx])
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_language"):
		gs.call("set_language", lang)
	var dt := get_node_or_null("/root/DataTables")
	if dt != null and dt.has_method("set_locale"):
		dt.call("set_locale", lang)
	if _lang_btn != null:
		for i in GameState.LOCALES.size():
			_lang_btn.set_item_text(i, _locale_label(str(GameState.LOCALES[i])))
		_lang_btn.select(_locale_index(lang))
	_refresh_menu_labels()


## 语言切换后刷新主菜单按钮 / 继续项文案（走 DataTables.t）。
func _refresh_menu_labels() -> void:
	if _start_btn != null:
		_start_btn.text = DataTables.t("menu.start", "新的微醺")
	if _quit_btn != null:
		_quit_btn.text = DataTables.t("menu.quit", "退出")
	refresh_continue_state()


## 根据是否存在存档刷新「继续」按钮状态。
func refresh_continue_state() -> void:
	_ensure_built()
	var sm := get_node_or_null("/root/SaveManager")
	var has_any: bool = false
	var summary_text: String = ""
	if sm != null:
		var slot: String = str(sm.call("latest_slot"))
		if slot != "":
			has_any = true
			var sum_v: Variant = sm.call("slot_summary", slot)
			if sum_v is Dictionary:
				var sum: Dictionary = sum_v
				var level: int = int(sum.get("level", 1))
				var chapter: int = int(sum.get("chapter", 1))
				var nm: String = str(sum.get("name", ""))
				summary_text = "　第%d章 · Lv.%d%s" % [chapter, level, (" · " + nm) if nm != "" else ""]
	_continue_btn.disabled = not has_any
	var continue_base := DataTables.t("menu.continue", "继续")
	var continue_empty := DataTables.t("menu.continue_empty", "继续（暂无存档）")
	_continue_btn.text = (continue_base + summary_text) if has_any else continue_empty


func open() -> void:
	_ensure_built()
	visible = true
	refresh_continue_state()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible
