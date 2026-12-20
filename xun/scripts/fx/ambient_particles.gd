class_name XunAmbientParticles
extends Control
## 《醺》屏幕空间环境粒子（契约 4.5）：浮尘 / 萤光 / 落叶 / 薄雾 / 斜射光。
## 纯自绘（Control._draw，零贴图依赖，GL Compatibility 安全）；位置用归一化坐标存储，
## 尺寸按视口高度等比缩放，因此 1280×720 / 1920×1080 / 超宽屏都能自适应。
## 由 XunAtmosphere 持有并驱动；不拦截鼠标（MOUSE_FILTER_IGNORE），headless 下仅 no-op 绘制。

const SEED := 20261220
const BASE_W := 1920.0
const BASE_H := 1080.0

# 色板（计划书 10.1 + 辅助色）
const COL_DUST := Color(0.91, 0.894, 0.847)
const COL_FIREFLY := Color(0.878, 0.643, 0.345)
const COL_FIREFLY_GOLD := Color(0.788, 0.631, 0.290)
const COL_LEAF_GREEN := Color(0.180, 0.290, 0.235)
const COL_LEAF_GOLD := Color(0.788, 0.631, 0.290)
const COL_LEAF_WINE := Color(0.549, 0.184, 0.196)
const COL_LEAF_MIST := Color(0.604, 0.639, 0.639)
const COL_MIST := Color(0.604, 0.639, 0.639)
const COL_SHAFT := Color(0.91, 0.894, 0.847)

# 模式权重（普通粒子）：[dust, firefly, leaf, mist, shaft]
const MODE_WEIGHTS := {
	"menu": [0.55, 0.50, 0.45, 0.70, 0.45],
	"world": [1.0, 1.0, 1.0, 1.0, 1.0],
	"battle": [0.50, 1.0, 0.35, 0.70, 0.65],
	"panel": [0.30, 0.20, 0.10, 0.25, 0.10],
	"pause": [0.25, 0.15, 0.10, 0.25, 0.10],
	"dialogue": [0.35, 0.30, 0.20, 0.35, 0.25],
}

const DUST_COUNT := 44
const FIREFLY_COUNT := 16
const LEAF_COUNT := 18
const MIST_COUNT := 4
const SHAFT_COUNT := 3


class Particle:
	var kind: int = 0          # 0 dust / 1 firefly / 2 leaf / 3 mist
	var x: float = 0.0         # 归一化 0..1
	var y: float = 0.0
	var vx: float = 0.0        # 归一化 / 秒
	var vy: float = 0.0
	var r: float = 1.0         # 基准像素（1080p 逻辑坐标）
	var phase: float = 0.0
	var speed: float = 1.0
	var alpha: float = 1.0
	var tone: int = 0
	var rot: float = 0.0
	var rot_v: float = 0.0
	var tumble: float = 0.0
	var tumble_v: float = 0.0
	var length: float = 10.0
	var width: float = 4.0
	var scale: float = 1.0


class Shaft:
	var x: float = 0.2         # 顶部中心归一化 x
	var w_top: float = 0.06    # 顶部宽度归一化
	var w_bot: float = 0.12    # 底部宽度归一化
	var lean: float = 0.16     # 底部相对顶部右移（归一化）
	var phase: float = 0.0
	var alpha: float = 0.03
	var speed: float = 0.25


var _particles: Array = []
var _shafts: Array = []
var _time: float = 0.0
var _mode: String = "world"
var _intensity: float = 1.0
var _weights: Array = MODE_WEIGHTS["world"]
var _built: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	set_process(true)


func _build() -> void:
	if _built:
		return
	_built = true
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	# 浮尘：细小微粒，缓慢斜向漂移
	for i in range(DUST_COUNT):
		var p := Particle.new()
		p.kind = 0
		p.x = rng.randf()
		p.y = rng.randf()
		p.vx = rng.randf_range(0.002, 0.011) * (1.0 if rng.randf() < 0.5 else -1.0)
		p.vy = rng.randf_range(-0.012, -0.003)
		p.r = rng.randf_range(0.9, 2.4)
		p.phase = rng.randf_range(0.0, TAU)
		p.speed = rng.randf_range(0.25, 0.75)
		p.alpha = rng.randf_range(0.12, 0.40)
		p.tone = 0 if rng.randf() < 0.75 else 1
		_particles.append(p)
	# 萤光：暖橙/酒糟金，带呼吸式明灭与游走
	for i in range(FIREFLY_COUNT):
		var p := Particle.new()
		p.kind = 1
		p.x = rng.randf()
		p.y = rng.randf_range(0.20, 1.0)
		p.vx = rng.randf_range(-0.010, 0.010)
		p.vy = rng.randf_range(-0.008, 0.004)
		p.r = rng.randf_range(1.5, 2.7)
		p.phase = rng.randf_range(0.0, TAU)
		p.speed = rng.randf_range(0.7, 1.9)
		p.alpha = rng.randf_range(0.55, 0.95)
		p.tone = 0 if rng.randf() < 0.6 else 1
		_particles.append(p)
	# 落叶：旋落 + 左右摇摆 + 翻面宽度变化
	for i in range(LEAF_COUNT):
		var p := Particle.new()
		p.kind = 2
		p.x = rng.randf()
		p.y = rng.randf()
		p.vx = rng.randf_range(0.004, 0.016) * (1.0 if rng.randf() < 0.35 else -1.0)
		p.vy = rng.randf_range(0.016, 0.042)
		p.phase = rng.randf_range(0.0, TAU)
		p.speed = rng.randf_range(0.5, 1.1)
		p.alpha = rng.randf_range(0.45, 0.82)
		p.rot = rng.randf_range(0.0, TAU)
		p.rot_v = rng.randf_range(-1.1, 1.1)
		p.tumble = rng.randf_range(0.0, TAU)
		p.tumble_v = rng.randf_range(0.8, 2.2)
		p.length = rng.randf_range(7.0, 14.0)
		p.width = p.length * rng.randf_range(0.36, 0.55)
		var roll := rng.randf()
		if roll < 0.36:
			p.tone = 0
		elif roll < 0.72:
			p.tone = 1
		elif roll < 0.88:
			p.tone = 2
		else:
			p.tone = 3
		_particles.append(p)
	# 薄雾：大而淡的雾团，极慢漂移
	for i in range(MIST_COUNT):
		var p := Particle.new()
		p.kind = 3
		p.x = rng.randf()
		p.y = rng.randf_range(0.25, 0.95)
		p.vx = rng.randf_range(0.002, 0.007) * (1.0 if rng.randf() < 0.5 else -1.0)
		p.vy = rng.randf_range(-0.002, 0.002)
		p.r = rng.randf_range(190.0, 330.0)
		p.phase = rng.randf_range(0.0, TAU)
		p.speed = rng.randf_range(0.12, 0.28)
		p.alpha = rng.randf_range(0.55, 1.0)
		p.scale = rng.randf_range(1.35, 2.1)
		_particles.append(p)
	# 暖色酒气浮游点：贴近中下层，缓慢上升并明灭（menu/world 通用）
	for i in range(DUST_COUNT / 4):
		var p := Particle.new()
		p.kind = 0
		p.x = rng.randf()
		p.y = rng.randf_range(0.55, 1.0)
		p.vx = rng.randf_range(-0.004, 0.004)
		p.vy = rng.randf_range(-0.020, -0.009)
		p.r = rng.randf_range(1.4, 2.8)
		p.phase = rng.randf_range(0.0, TAU)
		p.speed = rng.randf_range(0.35, 0.80)
		p.alpha = rng.randf_range(0.20, 0.46)
		p.tone = 1
		_particles.append(p)
	# 斜射光：自左上斜下的光带
	for i in range(SHAFT_COUNT):
		var s := Shaft.new()
		s.x = 0.12 + 0.30 * float(i) + rng.randf_range(-0.03, 0.03)
		s.w_top = rng.randf_range(0.030, 0.050)
		s.w_bot = s.w_top * rng.randf_range(1.8, 2.4)
		s.lean = rng.randf_range(0.10, 0.18)
		s.phase = rng.randf_range(0.0, TAU)
		s.alpha = rng.randf_range(0.020, 0.034)
		s.speed = rng.randf_range(0.15, 0.32)
		_shafts.append(s)


func set_mode(mode: String) -> void:
	_mode = mode
	_weights = MODE_WEIGHTS.get(mode, MODE_WEIGHTS["world"])


func get_mode() -> String:
	return _mode


## 0..1 全局氛围强度（XunAtmosphere 按模式/开关平滑驱动）。<=0 时停止刷新以省 CPU。
func set_intensity(value: float) -> void:
	_intensity = clampf(value, 0.0, 1.5)
	var active: bool = _intensity > 0.004
	if active != is_processing():
		set_process(active)
		queue_redraw()


func get_intensity() -> float:
	return _intensity


func _process(delta: float) -> void:
	if _intensity <= 0.004:
		return
	if not _built:
		_build()
	_time += delta
	for p in _particles:
		match p.kind:
			0:
				p.x += p.vx * delta
				p.y += p.vy * delta
			1:
				p.x += (p.vx + sin(_time * 0.63 + p.phase) * 0.011) * delta
				p.y += (p.vy + cos(_time * 0.47 + p.phase * 1.7) * 0.009) * delta
			2:
				p.x += (p.vx + sin(_time * 0.85 * p.speed + p.phase) * 0.020) * delta
				p.y += p.vy * delta
				p.rot += p.rot_v * delta
				p.tumble += p.tumble_v * delta
			3:
				p.x += p.vx * delta
				p.y += sin(_time * p.speed + p.phase) * 0.003 * delta
		_wrap(p, 0.06)
	queue_redraw()


func _wrap(p: Particle, margin: float) -> void:
	var m: float = margin
	if p.kind == 3:
		m = 0.25
	elif p.kind == 2:
		m = 0.05
	if p.x < -m:
		p.x += 1.0 + 2.0 * m
	elif p.x > 1.0 + m:
		p.x -= 1.0 + 2.0 * m
	if p.y < -m:
		p.y += 1.0 + 2.0 * m
	elif p.y > 1.0 + m:
		p.y -= 1.0 + 2.0 * m


func _draw() -> void:
	var sz: Vector2 = size
	if sz.x < 8.0 or sz.y < 8.0 or _intensity <= 0.004:
		return
	var u: float = clampf(minf(sz.x / BASE_W, sz.y / BASE_H), 0.5, 1.6)
	var w_dust: float = _weights[0] * _intensity
	var w_firefly: float = _weights[1] * _intensity
	var w_leaf: float = _weights[2] * _intensity
	var w_mist: float = _weights[3] * _intensity
	var w_shaft: float = _weights[4] * _intensity

	# 1) 斜射光（最底层）
	if w_shaft > 0.01:
		for s in _shafts:
			var sway: float = sin(_time * s.speed + s.phase) * 0.012
			var cx: float = (s.x + sway) * sz.x
			var top_y: float = -24.0
			var bot_y: float = sz.y + 24.0
			var lean_px: float = (s.lean + sin(_time * s.speed * 0.6 + s.phase) * 0.01) * sz.y
			var wt: float = s.w_top * sz.x
			var wb: float = s.w_bot * sz.x
			var c_top := Vector2(cx, top_y)
			var c_bot := Vector2(cx + lean_px, bot_y)
			# 外层柔边（更宽更淡）+ 核心
			var a: float = s.alpha * w_shaft * (0.75 + 0.25 * sin(_time * 0.5 + s.phase))
			var outer := PackedVector2Array([
				c_top + Vector2(-wt * 1.5, 0), c_top + Vector2(wt * 1.5, 0),
				c_bot + Vector2(wb * 1.5, 0), c_bot + Vector2(-wb * 1.5, 0),
			])
			draw_colored_polygon(outer, Color(COL_SHAFT.r, COL_SHAFT.g, COL_SHAFT.b, a * 0.45))
			var core := PackedVector2Array([
				c_top + Vector2(-wt, 0), c_top + Vector2(wt, 0),
				c_bot + Vector2(wb, 0), c_bot + Vector2(-wb, 0),
			])
			draw_colored_polygon(core, Color(COL_SHAFT.r, COL_SHAFT.g, COL_SHAFT.b, a))

	# 2) 薄雾（大而淡，圆环叠加出柔和边缘）
	if w_mist > 0.01:
		for p in _particles:
			if p.kind != 3:
				continue
			var base := Vector2(p.x * sz.x, p.y * sz.y)
			var rr: float = p.r * u
			var a0: float = p.alpha * w_mist * (0.72 + 0.28 * sin(_time * p.speed + p.phase)) * 0.085
			var drift := Vector2(sin(_time * 0.17 + p.phase) * 22.0 * u, 0.0)
			# 多环径向渐隐圆盘：外圈幾乎透明、内圈稍浓，叠出柔边雾团（无硬边）
			_draw_soft_disc(base + drift, rr * 1.55, COL_MIST, a0 * 0.85, 10)
			# 横向拉伸的雾带：更扁、更淡，形成贴地薄霭
			_draw_soft_ellipse(base + drift * 0.6 + Vector2(0.0, rr * 0.22), Vector2(rr * p.scale * 1.35, rr * 0.40), COL_MIST, a0 * 0.55, 9)

	# 3) 浮尘
	if w_dust > 0.01:
		for p in _particles:
			if p.kind != 0:
				continue
			var px: float = p.x * sz.x + sin(_time * 0.35 + p.phase) * 16.0 * u
			var py: float = p.y * sz.y + cos(_time * 0.28 + p.phase * 1.3) * 10.0 * u
			var tw: float = 0.55 + 0.45 * sin(_time * p.speed * 1.4 + p.phase)
			var col := COL_DUST if p.tone == 0 else COL_LEAF_GOLD
			var a_d: float = p.alpha * w_dust * tw
			if p.r > 1.9:
				# 稍大颗粒带一圈极淡光晕，避免“点状像素噪点”
				draw_circle(Vector2(px, py), p.r * u * 2.4, Color(col.r, col.g, col.b, a_d * 0.22))
			draw_circle(Vector2(px, py), maxf(0.8, p.r * u), Color(col.r, col.g, col.b, a_d))

	# 4) 萤光
	if w_firefly > 0.01:
		for p in _particles:
			if p.kind != 1:
				continue
			var px: float = p.x * sz.x
			var py: float = p.y * sz.y
			var blink: float = 0.30 + 0.70 * pow(0.5 + 0.5 * sin(_time * p.speed + p.phase), 1.6)
			var a: float = p.alpha * w_firefly * blink
			var col := COL_FIREFLY if p.tone == 0 else COL_FIREFLY_GOLD
			var rr: float = p.r * u
			# 四层同心衰减 + 一枚暖白核心：近似径向渐变光点
			draw_circle(Vector2(px, py), rr * 5.2, Color(col.r, col.g, col.b, a * 0.055))
			draw_circle(Vector2(px, py), rr * 3.6, Color(col.r, col.g, col.b, a * 0.11))
			draw_circle(Vector2(px, py), rr * 2.1, Color(col.r, col.g, col.b, a * 0.26))
			draw_circle(Vector2(px, py), rr, Color(1.0, 0.93, 0.78, a * 0.95))

	# 5) 落叶（最上层）
	if w_leaf > 0.01:
		for p in _particles:
			if p.kind != 2:
				continue
			var col := COL_LEAF_GREEN
			match p.tone:
				1:
					col = COL_LEAF_GOLD
				2:
					col = COL_LEAF_WINE
				3:
					col = COL_LEAF_MIST
			var px: float = p.x * sz.x
			var py: float = p.y * sz.y
			var half_l: float = p.length * u * 0.5
			var half_w: float = p.width * u * 0.5 * (0.28 + 0.72 * absf(cos(p.tumble)))
			var cs: float = cos(p.rot)
			var sn: float = sin(p.rot)
			var pts := PackedVector2Array()
			# 叶片轮廓（沿长度方向的橄榄形，六点）
			for k in range(6):
				var ang: float = TAU * float(k) / 6.0
				var lx: float = cos(ang) * half_l
				var ly: float = sin(ang) * half_w * (0.72 + 0.28 * absf(sin(ang + 0.6)))
				pts.append(Vector2(px + lx * cs - ly * sn, py + lx * sn + ly * cs))
			var a: float = p.alpha * w_leaf
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, a))
			# 叶脉细线：沿长度一小段更亮的线
			var tip := Vector2(px + half_l * 0.72 * cs, py + half_l * 0.72 * sn)
			var root := Vector2(px - half_l * 0.72 * cs, py - half_l * 0.72 * sn)
			draw_line(root, tip, Color(minf(col.r + 0.18, 1.0), minf(col.g + 0.18, 1.0), minf(col.b + 0.18, 1.0), a * 0.55), maxf(1.0, u * 0.8), true)


## 径向渐隐软圆盘：从外到内叠加 10 圈，每圈 alpha 按二次衰减分配，近似高斯雾团。
func _draw_soft_disc(center: Vector2, radius: float, color: Color, peak_alpha: float, rings: int) -> void:
	var c := Color(color.r, color.g, color.b, 0.0)
	for k in range(rings):
		# 第 k 圈覆盖半径 radius*(k+1)/rings，越靠内越浓
		var t: float = float(k + 1) / float(rings)
		var rad: float = radius * t
		var prev_t: float = float(k) / float(rings)
		# 使叠加后的中心累计 alpha ≈ peak_alpha * (1 - r^2/radius^2)
		var a: float = peak_alpha * (1.0 - prev_t * prev_t) * (1.0 - prev_t * prev_t) / float(rings) * 2.2
		c.a = clampf(a, 0.0, 1.0)
		draw_circle(center, rad, c)


## 径向渐隐椭圆软块：同软圆盘思路，按横向拉伸画多边形。
func _draw_soft_ellipse(center: Vector2, radii: Vector2, color: Color, peak_alpha: float, rings: int) -> void:
	var c := Color(color.r, color.g, color.b, 0.0)
	var steps: int = 14
	for k in range(rings):
		var t: float = float(k + 1) / float(rings)
		var prev_t: float = float(k) / float(rings)
		var a: float = peak_alpha * (1.0 - prev_t * prev_t) * (1.0 - prev_t * prev_t) / float(rings) * 2.2
		c.a = clampf(a, 0.0, 1.0)
		var pts := PackedVector2Array()
		for i in range(steps):
			var ang: float = TAU * float(i) / float(steps)
			pts.append(center + Vector2(cos(ang) * radii.x * t, sin(ang) * radii.y * t))
		draw_colored_polygon(pts, c)
