extends RefCounted
## 《醺》主角精细像素/水墨绘制助手（供 player.gd preload 使用，无 class_name）。
## 人物正常比例（约 68px 高），暗色旧袍 + 酒红滚边 + 鎏金发带 + 酒葫芦 + 剑鞘；
## 四向（0 下 / 1 左 / 2 右 / 3 上）、行走摆动、攻击出剑、受击闪白与残影剪影。
## 颜色取自计划书 10.1 六色板并叠加同色系明暗阶。所有绘制均为纯代码，无外部素材依赖。

const HdPixel = preload("res://scripts/systems/hd_pixel.gd")
const HdBattleScene = preload("res://scripts/battle/hd_pixel_battle_scene.gd")

const MOON := Color("#E8E4D8")
const WINE := Color("#8C2F32")
const WINE_DARK := Color("#5E1E22")
const WINE_LIGHT := Color("#B2494C")
const GOLD := Color("#B08D57")
const GOLD_LIGHT := Color("#D9BD85")
const GOLD_DARK := Color("#7A5C38")
const TEAL := Color("#5C7A80")
const TEAL_LIGHT := Color("#7C989D")
const TEAL_DARK := Color("#3A4E52")
const MIST := Color("#9AA3A3")
const INK := Color("#141414")

const SKIN := Color("#DCC7A6")
const SKIN_SHADE := Color("#B79E7C")
const SKIN_DARK := Color("#8E775B")
const HAIR := Color("#171A1F")
const HAIR_HI := Color("#30363F")
const ROBE := Color("#2C3639")
const ROBE_DARK := Color("#1C2528")
const ROBE_LIGHT := Color("#42545A")
const ROBE_INNER := Color("#C9C0AC")
const BOOT := Color("#1B1D20")
const SCABBARD := Color("#232A2E")

static var _font_kai: Font = null
static var _font_title: Font = null
static var _font_body: Font = null


# ————————————————————————————— 字体（系统字体，仅运行时加载） —————————————————————————————
static func get_kai_font() -> Font:
	if _font_kai != null:
		return _font_kai
	_font_kai = _try_load_font([
		"C:/Windows/Fonts/STKAITI.TTF", "C:/Windows/Fonts/simkai.ttf",
		"C:/Windows/Fonts/STXINGKA.TTF", "C:/Windows/Fonts/simfang.ttf",
	])
	if _font_kai == null:
		_font_kai = ThemeDB.fallback_font
	return _font_kai


static func get_title_font() -> Font:
	if _font_title != null:
		return _font_title
	_font_title = _try_load_font([
		"C:/Windows/Fonts/STXINGKA.TTF", "C:/Windows/Fonts/STKAITI.TTF",
		"C:/Windows/Fonts/simkai.ttf",
	])
	if _font_title == null:
		_font_title = get_kai_font()
	return _font_title


static func _try_load_font(paths: Array) -> Font:
	for p in paths:
		var path: String = str(p)
		if not FileAccess.file_exists(path):
			continue
		var f := FontFile.new()
		var err: int = f.load_dynamic_font(path)
		if err == OK:
			return f
	return null


# ————————————————————————————— 基础图元 —————————————————————————————
static func ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, points: int = 24) -> void:
	var pts := PackedVector2Array()
	for i in points:
		var a: float = TAU * float(i) / float(points)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, color)


static func ellipse_line(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, width: float = 1.0, points: int = 24) -> void:
	var pts := PackedVector2Array()
	for i in points + 1:
		var a: float = TAU * float(i) / float(points)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_polyline(pts, color, width, true)


static func poly(ci: CanvasItem, pts: Array, color: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), color)


static func _t(col: Color, flash: float) -> Color:
	if flash <= 0.001:
		return col
	return col.lerp(Color(1.0, 1.0, 1.0, col.a), clampf(flash, 0.0, 1.0) * 0.85)


static func _pt(x: float, y: float, dir: float = 1.0) -> Vector2:
	return Vector2(x * dir, y)


# ————————————————————————————— 主角本体 —————————————————————————————
## facing4: 0 下 1 左 2 右 3 上；walk: 行走相位；moving: 是否移动；
## atk_t: 攻击剩余时间比例(0 表示未攻击)；atk_dir: 攻击方向（局部坐标方向）；
## flash: 受击闪白 0..1；time: 累计时间；silhouette.a>0 时只画残影剪影。
static func draw_hero(ci: CanvasItem, facing4: int, walk: float, moving: bool, atk_t: float, atk_dir: Vector2, flash: float, time: float, silhouette: Color = Color(0, 0, 0, 0)) -> void:
	var mv: float = 1.0 if moving else 0.0
	var sw: float = sin(walk)
	var step_l: float = maxf(0.0, sw) * 3.0 * mv
	var step_r: float = maxf(0.0, -sw) * 3.0 * mv
	var sleeve_sw: float = sw * 2.2 * mv
	var hem: float = sw * 1.6 * mv + sin(time * 1.7) * 0.55
	var gourd_sway: float = sin(walk * 0.5 + time * 1.3) * 1.3

	if silhouette.a > 0.001:
		# 残影剪影：袍身 + 头 + 发髻 + 葫芦
		poly(ci, [Vector2(-14, -35), Vector2(14, -35), Vector2(18 + hem, 2), Vector2(-18 + hem, 2)], silhouette)
		ellipse(ci, Vector2(0, -47), 9.0, 9.5, silhouette)
		ellipse(ci, Vector2(0, -61.5), 4.6, 4.2, silhouette)
		ellipse(ci, Vector2(13.5, -10), 6.4, 7.0, silhouette)
		return

	# 受击闪白时的整体色调
	var c_robe := _t(ROBE, flash)
	var c_robe_d := _t(ROBE_DARK, flash)
	var c_robe_l := _t(ROBE_LIGHT, flash)
	var c_trim := _t(WINE, flash)
	var c_trim_d := _t(WINE_DARK, flash)
	var c_trim_l := _t(WINE_LIGHT, flash)
	var c_gold := _t(GOLD, flash)
	var c_gold_l := _t(GOLD_LIGHT, flash)
	var c_gold_d := _t(GOLD_DARK, flash)
	var c_skin := _t(SKIN, flash)
	var c_skin_d := _t(SKIN_SHADE, flash)
	var c_skin_dd := _t(SKIN_DARK, flash)
	var c_hair := _t(HAIR, flash)
	var c_hair_h := _t(HAIR_HI, flash)
	var c_inner := _t(ROBE_INNER, flash)
	var c_boot := _t(BOOT, flash)
	var c_sheath := _t(SCABBARD, flash)

	var attack_active: bool = atk_t > 0.001
	var adir: Vector2 = atk_dir.normalized() if atk_dir.length() > 0.001 else Vector2.DOWN

	match facing4:
		1, 2:
			_draw_side(ci, 1.0 if facing4 == 2 else -1.0, step_l, step_r, sleeve_sw, hem, gourd_sway, time,
				attack_active, atk_t, adir,
				c_robe, c_robe_d, c_robe_l, c_trim, c_trim_d, c_trim_l, c_gold, c_gold_l, c_gold_d,
				c_skin, c_skin_d, c_skin_dd, c_hair, c_hair_h, c_inner, c_boot, c_sheath)
		3:
			_draw_back(ci, step_l, step_r, sleeve_sw, hem, gourd_sway, time,
				attack_active, atk_t, adir,
				c_robe, c_robe_d, c_robe_l, c_trim, c_trim_d, c_trim_l, c_gold, c_gold_l, c_gold_d,
				c_skin, c_skin_d, c_skin_dd, c_hair, c_hair_h, c_inner, c_boot, c_sheath)
		_:
			_draw_front(ci, step_l, step_r, sleeve_sw, hem, gourd_sway, time,
				attack_active, atk_t, adir,
				c_robe, c_robe_d, c_robe_l, c_trim, c_trim_d, c_trim_l, c_gold, c_gold_l, c_gold_d,
				c_skin, c_skin_d, c_skin_dd, c_hair, c_hair_h, c_inner, c_boot, c_sheath)

	# 受击闪白泛光
	if flash > 0.02:
		ellipse(ci, Vector2(0, -30), 20, 30, Color(1.0, 0.96, 0.9, 0.22 * flash))
		ellipse(ci, Vector2(0, -46), 11, 12, Color(1.0, 1.0, 1.0, 0.30 * flash))


static func _draw_boots_front(ci: CanvasItem, step_l: float, step_r: float, c_boot: Color, c_robe_d: Color) -> void:
	# 左靴（画面左）
	ci.draw_rect(Rect2(-10.5, -2.0 + step_l, 8.0, 7.0), c_boot)
	ci.draw_rect(Rect2(-10.5, -2.0 + step_l, 8.0, 1.5), Color(0.32, 0.35, 0.38, 0.7))
	ci.draw_rect(Rect2(-10.5, 3.5 + step_l, 8.6, 1.8), Color(0.06, 0.07, 0.08, 0.9))
	# 右靴
	ci.draw_rect(Rect2(2.5, -2.0 + step_r, 8.0, 7.0), c_boot)
	ci.draw_rect(Rect2(2.5, -2.0 + step_r, 8.0, 1.5), Color(0.32, 0.35, 0.38, 0.7))
	ci.draw_rect(Rect2(2.5, 3.5 + step_r, 8.6, 1.8), Color(0.06, 0.07, 0.08, 0.9))
	# 绑腿旧布
	ci.draw_rect(Rect2(-9.5, -6.0 + step_l, 6.0, 4.2), c_robe_d)
	ci.draw_rect(Rect2(3.5, -6.0 + step_r, 6.0, 4.2), c_robe_d)


static func _draw_gourd(ci: CanvasItem, gx: float, gy: float, sway: float, c_gold: Color, c_gold_l: Color, c_gold_d: Color, c_trim: Color) -> void:
	# 细绳（从腰间到葫芦口）
	ci.draw_line(Vector2(gx - 2.0, gy - 15.0), Vector2(gx + sway * 0.4, gy - 9.0), c_trim, 1.4, true)
	# 下大肚
	ellipse(ci, Vector2(gx + sway, gy), 6.6, 7.4, c_gold_d)
	ellipse(ci, Vector2(gx + sway - 0.7, gy - 0.6), 5.9, 6.8, c_gold)
	ellipse(ci, Vector2(gx + sway - 2.4, gy - 2.2), 2.6, 3.4, c_gold_l)
	# 上小肚
	ellipse(ci, Vector2(gx + sway * 0.8, gy - 8.2), 4.2, 4.4, c_gold_d)
	ellipse(ci, Vector2(gx + sway * 0.8 - 0.6, gy - 8.4), 3.5, 3.9, c_gold)
	ellipse(ci, Vector2(gx + sway * 0.8 - 1.8, gy - 9.4), 1.4, 1.8, c_gold_l)
	# 葫芦塞 + 红绳结
	ci.draw_rect(Rect2(gx + sway * 0.8 - 1.6, gy - 14.0, 3.2, 2.6), Color(0.30, 0.22, 0.14))
	ci.draw_line(Vector2(gx + sway - 1.8, gy - 4.6), Vector2(gx + sway + 1.8, gy - 4.6), c_trim, 1.6, true)
	# 红纸小符
	ci.draw_rect(Rect2(gx + sway + 1.4, gy + 1.0, 2.6, 3.6), c_trim)
	ci.draw_line(Vector2(gx + sway + 2.7, gy + 1.6), Vector2(gx + sway + 2.7, gy + 4.0), Color(0.95, 0.88, 0.75, 0.75), 0.8, true)


static func _draw_sword_arm(ci: CanvasItem, shoulder: Vector2, dir: Vector2, atk_t: float, sleeve_col: Color, trim_col: Color, skin_col: Color, gold_col: Color) -> void:
	# 出剑手臂 + 剑刃（沿攻击方向）
	var reach_arm: float = 20.0 + 4.0 * (1.0 - atk_t)
	var hand: Vector2 = shoulder + dir * reach_arm
	ci.draw_line(shoulder, hand, sleeve_col, 7.0, true)
	ci.draw_line(shoulder + dir * 2.0, hand, Color(0.0, 0.0, 0.0, 0.18), 1.4, true)
	# 袖口
	var perp := Vector2(-dir.y, dir.x)
	ci.draw_line(hand - dir * 3.0 + perp * 4.0, hand - dir * 3.0 - perp * 4.0, trim_col, 2.2, true)
	ellipse(ci, hand, 3.4, 3.4, skin_col)
	draw_blade(ci, hand + dir * 2.0, dir, 40.0, gold_col, skin_col)


## 绘制一把带金格与剑脊高光的剑（hand 为剑柄末端）。
static func draw_blade(ci: CanvasItem, hand: Vector2, dir: Vector2, length: float, gold_col: Color, _skin_col: Color) -> void:
	var d: Vector2 = dir.normalized() if dir.length() > 0.001 else Vector2.RIGHT
	var p := Vector2(-d.y, d.x)
	# 剑柄
	ci.draw_line(hand - d * 7.0, hand + d * 1.0, Color("#3A2A20"), 3.2, true)
	ci.draw_line(hand - d * 7.0, hand, Color("#6B4E36"), 1.0, true)
	# 格（护手）
	ci.draw_line(hand + d * 1.5 + p * 5.0, hand + d * 1.5 - p * 5.0, gold_col, 2.8, true)
	ci.draw_circle(hand + d * 1.5, 2.0, gold_col)
	# 剑身（暗边 + 亮面 + 脊线）
	var tip: Vector2 = hand + d * (length + 2.0)
	poly(ci, [hand + d * 3.5 + p * 3.4, hand + d * (length * 0.86) + p * 2.6, tip,
		hand + d * (length * 0.86) - p * 2.6, hand + d * 3.5 - p * 3.4], Color(0.55, 0.60, 0.62, 0.95))
	poly(ci, [hand + d * 3.5 + p * 1.3, hand + d * (length * 0.86) + p * 0.9, tip - d * 3.0,
		hand + d * 3.5 - p * 1.3], Color(0.93, 0.95, 0.94, 0.98))
	ci.draw_line(hand + d * 4.0, tip - d * 2.0, Color(1, 1, 1, 0.9), 1.0, true)
	# 剑穗
	ci.draw_line(hand - d * 1.5, hand - d * 6.0 + p * 3.0, WINE, 1.6, true)


static func _draw_front(ci: CanvasItem, step_l: float, step_r: float, sleeve_sw: float, hem: float, gourd_sway: float, time: float,
		attack_active: bool, atk_t: float, atk_dir: Vector2,
		c_robe: Color, c_robe_d: Color, c_robe_l: Color, c_trim: Color, c_trim_d: Color, c_trim_l: Color,
		c_gold: Color, c_gold_l: Color, c_gold_d: Color, c_skin: Color, c_skin_d: Color, c_skin_dd: Color,
		c_hair: Color, c_hair_h: Color, c_inner: Color, c_boot: Color, c_sheath: Color) -> void:
	_draw_boots_front(ci, step_l, step_r, c_boot, c_robe_d)

	# —— 袍身（肩窄下摆宽，带暗面/亮面/衣褶/破边） ——
	var hl: float = -18.5 + hem
	var hr: float = 18.5 + hem
	poly(ci, [Vector2(-14, -35), Vector2(14, -35), Vector2(13, -22), Vector2(hr, 2), Vector2(hl, 2), Vector2(-13, -22)], c_robe)
	# 左侧暗面
	poly(ci, [Vector2(-14, -35), Vector2(-4, -35), Vector2(-5.5, -22), Vector2(-6.5 + hem, 2), Vector2(hl, 2), Vector2(-13, -22)], c_robe_d)
	# 右侧亮面
	poly(ci, [Vector2(10.5, -35), Vector2(14, -35), Vector2(13, -22), Vector2(hr, 2), Vector2(hr - 4.5, 2), Vector2(9.5, -22)], c_robe_l)
	# 衣褶
	ci.draw_line(Vector2(-9.5, -21), Vector2(-11.0 + hem * 0.6, 2), Color(0.06, 0.09, 0.10, 0.55), 1.4, true)
	ci.draw_line(Vector2(1.0, -21), Vector2(1.5 + hem * 0.3, 2), Color(0.06, 0.09, 0.10, 0.45), 1.2, true)
	ci.draw_line(Vector2(7.5, -21), Vector2(9.5 + hem * 0.6, 2), Color(0.06, 0.09, 0.10, 0.35), 1.0, true)
	# 下摆酒红滚边 + 破布缺口
	ci.draw_line(Vector2(hl + 1.0, 1.5), Vector2(hr - 1.0, 1.5), c_trim, 2.4, true)
	ci.draw_line(Vector2(hl + 2.0, 0.2), Vector2(hr - 2.0, 0.2), c_trim_d, 1.0, true)
	ci.draw_rect(Rect2(-11.0 + hem * 0.3, 2.4, 4.0, 2.2), c_robe_d)
	ci.draw_rect(Rect2(6.5, 2.4, 3.4, 2.8), c_robe_d)

	# —— 下摆内衬（开衩处露出） ——
	poly(ci, [Vector2(-2.2, -8), Vector2(2.2, -8), Vector2(1.2, 2), Vector2(-1.2, 2)], Color(0.10, 0.12, 0.13, 0.85))

	# —— 腰带（酒红 + 鎏金扣 + 垂带） ——
	ci.draw_rect(Rect2(-14.2, -26.0, 28.4, 5.6), c_trim)
	ci.draw_rect(Rect2(-14.2, -21.6, 28.4, 1.2), c_trim_d)
	ci.draw_rect(Rect2(-14.2, -26.0, 28.4, 1.0), c_trim_l)
	ci.draw_rect(Rect2(-3.2, -26.6, 6.4, 6.8), c_gold)
	ci.draw_rect(Rect2(-2.0, -25.4, 4.0, 4.4), c_trim_d)
	ci.draw_rect(Rect2(-1.4, -24.8, 2.8, 3.2), c_gold_l)
	# 左侧垂带
	var sway: float = sin(time * 2.0) * 1.6
	ci.draw_line(Vector2(-11.0, -21.0), Vector2(-13.0 + sway, -11.0), c_trim, 2.2, true)
	ci.draw_line(Vector2(-13.0 + sway, -11.0), Vector2(-12.0 + sway * 1.4, -5.0), c_trim_d, 2.0, true)
	ci.draw_circle(Vector2(-12.0 + sway * 1.4, -4.4), 1.6, c_gold)

	# —— 衣领（交领 + 月白内衬） ——
	poly(ci, [Vector2(-7.0, -35.0), Vector2(0.0, -25.5), Vector2(7.0, -35.0), Vector2(3.0, -36.5), Vector2(0.0, -31.0), Vector2(-3.0, -36.5)], c_inner)
	ci.draw_line(Vector2(-8.5, -35.0), Vector2(0.0, -24.0), Color(0.36, 0.46, 0.48, 1.0), 2.2, true)
	ci.draw_line(Vector2(8.5, -35.0), Vector2(0.0, -24.0), Color(0.30, 0.40, 0.42, 1.0), 2.2, true)
	ci.draw_line(Vector2(0.0, -24.0), Vector2(0.0, -16.0), c_trim_d, 1.4, true)

	# —— 剑鞘：斜背左后（露出剑柄与鞘尾） ——
	ci.draw_line(Vector2(-17.0, -8.0), Vector2(-10.0, -31.0), c_sheath, 4.0, true)
	ci.draw_line(Vector2(-16.6, -9.0), Vector2(-10.2, -30.0), Color(0.38, 0.44, 0.46, 0.6), 1.0, true)
	ci.draw_line(Vector2(-17.2, -7.0), Vector2(-16.0, -11.0), c_gold, 2.6, true)
	ci.draw_line(Vector2(-11.4, -28.0), Vector2(-9.6, -33.0), c_gold, 2.6, true)
	# 剑柄（从右肩后露出）
	ci.draw_line(Vector2(9.0, -35.0), Vector2(13.5, -43.5), Color("#4A3526"), 3.0, true)
	ci.draw_line(Vector2(12.0, -40.5), Vector2(15.0, -39.0), c_gold, 2.2, true)
	ci.draw_circle(Vector2(14.0, -44.8), 1.8, c_gold_l)

	# —— 袖子 ——
	# 左袖
	poly(ci, [Vector2(-14, -35), Vector2(-19.5, -30 + sleeve_sw * 0.5), Vector2(-21.0, -11 + sleeve_sw), Vector2(-14.5, -9 + sleeve_sw), Vector2(-12.5, -24)], c_robe_d)
	ci.draw_line(Vector2(-21.0, -11 + sleeve_sw), Vector2(-14.5, -9 + sleeve_sw), c_trim, 2.0, true)
	ci.draw_line(Vector2(-19.0, -29 + sleeve_sw * 0.5), Vector2(-20.0, -14 + sleeve_sw), Color(0.05, 0.08, 0.09, 0.5), 1.2, true)
	ellipse(ci, Vector2(-17.8, -7.4 + sleeve_sw), 3.3, 3.5, c_skin)
	ellipse(ci, Vector2(-18.6, -6.4 + sleeve_sw), 1.4, 1.5, c_skin_d)
	if not attack_active or atk_dir.y < 0.35:
		# 右袖（自然下垂）
		poly(ci, [Vector2(14, -35), Vector2(19.5, -30 - sleeve_sw * 0.5), Vector2(21.0, -11 - sleeve_sw), Vector2(14.5, -9 - sleeve_sw), Vector2(12.5, -24)], c_robe)
		ci.draw_line(Vector2(14.5, -9 - sleeve_sw), Vector2(21.0, -11 - sleeve_sw), c_trim, 2.0, true)
		ci.draw_line(Vector2(15.5, -30), Vector2(16.2, -13 - sleeve_sw), Color(0.25, 0.32, 0.34, 0.8), 1.2, true)
		ellipse(ci, Vector2(17.8, -7.4 - sleeve_sw), 3.3, 3.5, c_skin)
		ellipse(ci, Vector2(18.6, -6.4 - sleeve_sw), 1.4, 1.5, c_skin_d)
		if attack_active:
			# 攻击时右臂持剑向前
			_draw_sword_arm(ci, Vector2(15.0, -30.0), atk_dir, atk_t, c_robe, c_trim, c_skin, c_gold)

	# —— 酒葫芦（右下腰） ——
	_draw_gourd(ci, 14.8, -10.0, gourd_sway, c_gold, c_gold_l, c_gold_d, c_trim)

	# —— 头部（正面） ——
	# 颈
	ci.draw_rect(Rect2(-3.6, -38.5, 7.2, 4.0), c_skin_d)
	# 后发底
	ellipse(ci, Vector2(0, -47.5), 9.8, 10.4, c_hair)
	# 耳
	ellipse(ci, Vector2(-8.9, -45.6), 1.9, 2.8, c_skin_d)
	ellipse(ci, Vector2(8.9, -45.6), 1.9, 2.8, c_skin_d)
	# 脸
	ellipse(ci, Vector2(0, -45.4), 8.2, 8.9, c_skin)
	ellipse(ci, Vector2(2.8, -43.6), 4.6, 6.0, Color(1.0, 0.93, 0.82, 0.22))
	ellipse(ci, Vector2(-4.6, -43.0), 3.0, 5.0, c_skin_d)
	# 下颌阴影
	ci.draw_line(Vector2(-4.4, -38.6), Vector2(4.4, -38.6), Color(0.36, 0.28, 0.20, 0.35), 1.4, true)
	# 眉
	ci.draw_line(Vector2(-5.6, -47.8), Vector2(-2.0, -48.4), c_hair, 1.8, true)
	ci.draw_line(Vector2(5.6, -47.8), Vector2(2.0, -48.4), c_hair, 1.8, true)
	# 眼（带高光）
	ellipse(ci, Vector2(-3.4, -45.6), 1.7, 2.0, c_hair)
	ellipse(ci, Vector2(3.4, -45.6), 1.7, 2.0, c_hair)
	ci.draw_circle(Vector2(-2.9, -46.3), 0.55, c_inner)
	ci.draw_circle(Vector2(3.9, -46.3), 0.55, c_inner)
	# 眼下倦色
	ci.draw_line(Vector2(-4.8, -43.2), Vector2(-2.2, -43.1), Color(0.35, 0.28, 0.22, 0.4), 1.0, true)
	ci.draw_line(Vector2(4.8, -43.2), Vector2(2.2, -43.1), Color(0.35, 0.28, 0.22, 0.4), 1.0, true)
	# 鼻与嘴
	ci.draw_line(Vector2(0.4, -43.6), Vector2(1.2, -41.4), c_skin_dd, 1.2, true)
	ci.draw_line(Vector2(-2.0, -39.2), Vector2(2.0, -39.2), Color(0.38, 0.24, 0.22, 0.9), 1.6, true)
	ci.draw_line(Vector2(0.0, -38.6), Vector2(1.5, -38.2), Color(0.38, 0.24, 0.22, 0.5), 1.0, true)
	# 鬓发 + 额前碎发
	poly(ci, [Vector2(-9.4, -50.0), Vector2(-7.2, -54.5), Vector2(-7.4, -46.0), Vector2(-9.2, -44.0)], c_hair)
	poly(ci, [Vector2(9.4, -50.0), Vector2(7.2, -54.5), Vector2(7.4, -46.0), Vector2(9.2, -44.0)], c_hair)
	# 发顶（覆盖上额）
	ellipse(ci, Vector2(0, -53.0), 9.4, 6.2, c_hair)
	poly(ci, [Vector2(-8.6, -53.0), Vector2(-6.4, -49.0), Vector2(-3.2, -52.0), Vector2(1.0, -50.0), Vector2(4.6, -52.6), Vector2(7.6, -49.6), Vector2(8.8, -53.0)], c_hair)
	ci.draw_line(Vector2(-6.4, -55.6), Vector2(-1.4, -57.2), c_hair_h, 1.4, true)
	ci.draw_line(Vector2(0.8, -57.6), Vector2(5.2, -55.8), c_hair_h, 1.2, true)
	# 发髻 + 鎏金发簪 + 酒红发带
	ellipse(ci, Vector2(0, -62.0), 4.8, 4.4, c_hair)
	ellipse(ci, Vector2(-1.4, -63.2), 2.2, 1.8, c_hair_h)
	ci.draw_line(Vector2(-6.4, -61.4), Vector2(6.6, -62.6), c_gold, 1.8, true)
	ci.draw_circle(Vector2(6.9, -62.7), 1.7, c_gold_l)
	var ribbon: float = sin(time * 2.6) * 2.4
	ci.draw_line(Vector2(-4.4, -61.0), Vector2(-9.5 + ribbon, -55.0), c_trim, 2.0, true)
	ci.draw_line(Vector2(-9.5 + ribbon, -55.0), Vector2(-11.5 + ribbon * 1.5, -49.0), c_trim_l, 1.4, true)
	ci.draw_line(Vector2(-4.0, -59.6), Vector2(-7.6 + ribbon, -53.0), c_trim_d, 1.4, true)


static func _draw_side(ci: CanvasItem, dir: float, step_l: float, step_r: float, sleeve_sw: float, hem: float, gourd_sway: float, time: float,
		attack_active: bool, atk_t: float, atk_dir: Vector2,
		c_robe: Color, c_robe_d: Color, c_robe_l: Color, c_trim: Color, c_trim_d: Color, c_trim_l: Color,
		c_gold: Color, c_gold_l: Color, c_gold_d: Color, c_skin: Color, c_skin_d: Color, c_skin_dd: Color,
		c_hair: Color, c_hair_h: Color, c_inner: Color, c_boot: Color, c_sheath: Color) -> void:
	# 后脚与前脚（左右错开）
	var back_foot: float = step_l
	var front_foot: float = step_r
	ci.draw_rect(Rect2(-8.0 * dir + (2.0 if dir > 0 else -2.0) * 0.0 - 4.0, -2.0 + back_foot, 8.5, 7.0), c_boot)
	ci.draw_rect(Rect2(-8.0 * dir - 4.0, -2.0 + back_foot, 8.5, 1.4), Color(0.30, 0.33, 0.36, 0.7))
	ci.draw_rect(Rect2(3.0 * dir - 4.5, -2.0 + front_foot, 9.0, 7.2), c_boot)
	ci.draw_rect(Rect2(3.0 * dir - 4.5, -2.0 + front_foot, 9.0, 1.4), Color(0.30, 0.33, 0.36, 0.7))
	ci.draw_rect(Rect2(3.0 * dir - 4.5, 3.6 + front_foot, 9.6, 1.8), Color(0.06, 0.07, 0.08, 0.9))

	# —— 袍身（侧视：前襟挺出，后摆拖曳） ——
	poly(ci, [
		Vector2(-11.0 * dir, -35.0), Vector2(11.5 * dir, -35.0), Vector2(13.5 * dir, -22.0),
		Vector2(15.5 * dir + hem, 2.0), Vector2(-15.0 * dir + hem, 2.0), Vector2(-12.0 * dir, -22.0),
	], c_robe)
	# 背面暗面
	poly(ci, [
		Vector2(-11.0 * dir, -35.0), Vector2(-3.0 * dir, -35.0), Vector2(-4.0 * dir, -22.0),
		Vector2(-5.0 * dir + hem, 2.0), Vector2(-15.0 * dir + hem, 2.0), Vector2(-12.0 * dir, -22.0),
	], c_robe_d)
	# 前襟亮面
	poly(ci, [
		Vector2(7.5 * dir, -35.0), Vector2(11.5 * dir, -35.0), Vector2(13.5 * dir, -22.0),
		Vector2(15.5 * dir + hem, 2.0), Vector2(10.5 * dir + hem, 2.0), Vector2(8.5 * dir, -22.0),
	], c_robe_l)
	# 衣褶
	ci.draw_line(Vector2(-4.5 * dir, -21.0), Vector2(-6.0 * dir + hem * 0.7, 2.0), Color(0.06, 0.09, 0.10, 0.55), 1.4, true)
	ci.draw_line(Vector2(3.0 * dir, -21.0), Vector2(3.8 * dir + hem * 0.4, 2.0), Color(0.06, 0.09, 0.10, 0.42), 1.2, true)
	# 下摆滚边
	ci.draw_line(Vector2(-15.0 * dir + hem + 1.0, 1.6), Vector2(15.5 * dir + hem - 1.0, 1.6), c_trim, 2.4, true)
	ci.draw_rect(Rect2(-10.0 * dir + hem - 2.0, 2.4, 4.0, 2.4), c_robe_d)

	# —— 剑鞘（背后斜挂） ——
	ci.draw_line(Vector2(-17.0 * dir + hem, 0.0), Vector2(-11.0 * dir, -33.0), c_sheath, 4.2, true)
	ci.draw_line(Vector2(-16.4 * dir + hem, -1.0), Vector2(-11.0 * dir, -31.0), Color(0.40, 0.46, 0.48, 0.55), 1.0, true)
	ci.draw_line(Vector2(-17.2 * dir + hem, 1.0), Vector2(-16.0 * dir + hem, -3.0), c_gold, 2.6, true)
	ci.draw_line(Vector2(-11.6 * dir, -31.0), Vector2(-10.2 * dir, -36.0), c_gold, 2.6, true)
	ci.draw_line(Vector2(-10.4 * dir, -36.5), Vector2(-8.2 * dir, -43.0), Color("#4A3526"), 3.0, true)
	ci.draw_line(Vector2(-9.4 * dir, -40.5), Vector2(-10.4 * dir, -39.0), c_gold, 2.2, true)
	ci.draw_circle(Vector2(-8.0 * dir, -44.2), 1.7, c_gold_l)

	# —— 腰带 ——
	ci.draw_rect(Rect2(-12.4 if dir > 0 else -12.6, -26.0, 25.0, 5.4), c_trim)
	ci.draw_rect(Rect2(-12.4 if dir > 0 else -12.6, -21.8, 25.0, 1.2), c_trim_d)
	ci.draw_rect(Rect2(4.5 * dir - 3.0, -26.5, 6.0, 6.4), c_gold)
	ci.draw_rect(Rect2(4.5 * dir - 1.8, -25.3, 3.6, 4.0), c_trim_d)
	ci.draw_rect(Rect2(4.5 * dir - 1.2, -24.7, 2.4, 2.8), c_gold_l)
	var sway: float = sin(time * 2.0 + 0.6) * 1.6
	ci.draw_line(Vector2(-9.5 * dir, -21.0), Vector2(-11.0 * dir + sway, -11.0), c_trim, 2.0, true)
	ci.draw_line(Vector2(-11.0 * dir + sway, -11.0), Vector2(-10.0 * dir + sway * 1.3, -5.0), c_trim_d, 1.8, true)
	# 肩部披挂暗色短氅
	poly(ci, [
		Vector2(-12.0 * dir, -35.5), Vector2(9.0 * dir, -35.5), Vector2(11.0 * dir, -27.0),
		Vector2(-9.0 * dir, -26.0),
	], Color(0.12, 0.16, 0.18, 0.85))
	ci.draw_line(Vector2(-9.0 * dir, -26.0), Vector2(11.0 * dir, -27.0), c_trim_d, 2.0, true)

	# —— 袖子（近侧手臂） ——
	poly(ci, [
		Vector2(2.0 * dir, -35.0), Vector2(12.5 * dir, -32.0), Vector2(16.0 * dir, -12.0 + sleeve_sw),
		Vector2(8.5 * dir, -9.0 + sleeve_sw), Vector2(3.0 * dir, -22.0),
	], c_robe)
	ci.draw_line(Vector2(8.5 * dir, -9.0 + sleeve_sw), Vector2(16.0 * dir, -12.0 + sleeve_sw), c_trim, 2.0, true)
	ci.draw_line(Vector2(7.0 * dir, -30.0), Vector2(11.0 * dir, -14.0 + sleeve_sw), Color(0.05, 0.08, 0.09, 0.45), 1.2, true)
	if not attack_active:
		ellipse(ci, Vector2(13.0 * dir, -7.2 + sleeve_sw), 3.3, 3.5, c_skin)
		ellipse(ci, Vector2(13.8 * dir, -6.2 + sleeve_sw), 1.4, 1.5, c_skin_d)
	else:
		_draw_sword_arm(ci, Vector2(10.0 * dir, -30.0), atk_dir, atk_t, c_robe, c_trim, c_skin, c_gold)

	# —— 酒葫芦（腰前侧） ——
	_draw_gourd(ci, 11.0 * dir, -10.0, gourd_sway, c_gold, c_gold_l, c_gold_d, c_trim)

	# —— 头（侧脸） ——
	ci.draw_rect(Rect2(-3.4 * dir - 0.0, -38.8, 6.8, 4.2), c_skin_d)
	# 后脑头发
	ellipse(ci, Vector2(-2.4 * dir, -48.0), 9.4, 10.2, c_hair)
	# 脸（偏前）
	ellipse(ci, Vector2(2.6 * dir, -45.2), 7.0, 8.4, c_skin)
	# 鼻尖轮廓
	ellipse(ci, Vector2(9.4 * dir, -43.8), 1.9, 2.2, c_skin)
	# 下颌阴影
	ci.draw_line(Vector2(2.0 * dir, -38.8), Vector2(7.4 * dir, -40.2), Color(0.36, 0.28, 0.20, 0.4), 1.4, true)
	# 脸颊阴影（后侧）
	ellipse(ci, Vector2(-0.6 * dir, -43.6), 2.8, 5.2, c_skin_d)
	# 耳朵
	ellipse(ci, Vector2(-1.8 * dir, -45.8), 2.0, 2.8, c_skin_d)
	ci.draw_line(Vector2(-2.0 * dir, -46.6), Vector2(-1.6 * dir, -44.8), c_skin_dd, 1.0, true)
	# 眉与眼
	ci.draw_line(Vector2(3.6 * dir, -48.0), Vector2(7.2 * dir, -47.6), c_hair, 1.8, true)
	ellipse(ci, Vector2(5.6 * dir, -45.6), 1.6, 2.0, c_hair)
	ci.draw_circle(Vector2(6.0 * dir, -46.3), 0.5, c_inner)
	ci.draw_line(Vector2(4.6 * dir, -43.4), Vector2(7.0 * dir, -43.2), Color(0.35, 0.28, 0.22, 0.4), 1.0, true)
	# 嘴
	ci.draw_line(Vector2(5.0 * dir, -39.6), Vector2(8.0 * dir, -39.9), Color(0.38, 0.24, 0.22, 0.9), 1.5, true)
	# 鬓发与额发
	poly(ci, [Vector2(-3.6 * dir, -54.0), Vector2(1.0 * dir, -56.6), Vector2(5.0 * dir, -53.4), Vector2(2.4 * dir, -51.2), Vector2(0.2 * dir, -48.0), Vector2(-2.6 * dir, -43.6), Vector2(-4.4 * dir, -47.0)], c_hair)
	ellipse(ci, Vector2(-1.8 * dir, -53.2), 8.6, 5.8, c_hair)
	ci.draw_line(Vector2(-4.4 * dir, -55.6), Vector2(0.6 * dir, -56.8), c_hair_h, 1.4, true)
	ci.draw_line(Vector2(-6.0 * dir, -49.4), Vector2(-5.2 * dir, -44.0), c_hair_h, 1.0, true)
	# 发髻（偏后）+ 发簪 + 发带
	ellipse(ci, Vector2(-3.0 * dir, -62.0), 4.5, 4.3, c_hair)
	ellipse(ci, Vector2(-4.4 * dir, -63.2), 2.0, 1.7, c_hair_h)
	ci.draw_line(Vector2(-8.6 * dir, -61.2), Vector2(3.0 * dir, -62.8), c_gold, 1.8, true)
	ci.draw_circle(Vector2(3.4 * dir, -63.0), 1.7, c_gold_l)
	var ribbon: float = sin(time * 2.6 + 0.4) * 2.4
	ci.draw_line(Vector2(-6.6 * dir, -61.4), Vector2(-12.0 * dir + ribbon, -55.5), c_trim, 2.0, true)
	ci.draw_line(Vector2(-12.0 * dir + ribbon, -55.5), Vector2(-14.0 * dir + ribbon * 1.5, -49.5), c_trim_l, 1.4, true)


static func _draw_back(ci: CanvasItem, step_l: float, step_r: float, sleeve_sw: float, hem: float, gourd_sway: float, time: float,
		attack_active: bool, atk_t: float, atk_dir: Vector2,
		c_robe: Color, c_robe_d: Color, c_robe_l: Color, c_trim: Color, c_trim_d: Color, c_trim_l: Color,
		c_gold: Color, c_gold_l: Color, c_gold_d: Color, c_skin: Color, c_skin_d: Color, c_skin_dd: Color,
		c_hair: Color, c_hair_h: Color, c_inner: Color, c_boot: Color, c_sheath: Color) -> void:
	# 靴（从背面看到鞋跟）
	ci.draw_rect(Rect2(-10.5, -2.0 + step_l, 8.0, 7.0), c_boot)
	ci.draw_rect(Rect2(-10.5, 3.6 + step_l, 8.4, 1.8), Color(0.06, 0.07, 0.08, 0.9))
	ci.draw_rect(Rect2(2.5, -2.0 + step_r, 8.0, 7.0), c_boot)
	ci.draw_rect(Rect2(2.5, 3.6 + step_r, 8.4, 1.8), Color(0.06, 0.07, 0.08, 0.9))
	ci.draw_rect(Rect2(-9.5, -6.0 + step_l, 6.0, 4.2), c_robe_d)
	ci.draw_rect(Rect2(3.5, -6.0 + step_r, 6.0, 4.2), c_robe_d)

	# —— 袍身（背面） ——
	var hl: float = -18.5 + hem
	var hr: float = 18.5 + hem
	poly(ci, [Vector2(-14, -35), Vector2(14, -35), Vector2(13, -22), Vector2(hr, 2), Vector2(hl, 2), Vector2(-13, -22)], c_robe)
	poly(ci, [Vector2(-14, -35), Vector2(-4, -35), Vector2(-5.5, -22), Vector2(-6.5 + hem, 2), Vector2(hl, 2), Vector2(-13, -22)], c_robe_d)
	poly(ci, [Vector2(10.5, -35), Vector2(14, -35), Vector2(13, -22), Vector2(hr, 2), Vector2(hr - 4.5, 2), Vector2(9.5, -22)], c_robe_l)
	# 背部衣褶与中缝
	ci.draw_line(Vector2(0.0, -32.0), Vector2(0.5 + hem * 0.3, 2.0), Color(0.05, 0.08, 0.09, 0.55), 1.5, true)
	ci.draw_line(Vector2(-9.0, -21.0), Vector2(-11.0 + hem * 0.6, 2.0), Color(0.05, 0.08, 0.09, 0.5), 1.3, true)
	ci.draw_line(Vector2(8.5, -21.0), Vector2(10.0 + hem * 0.6, 2.0), Color(0.05, 0.08, 0.09, 0.4), 1.1, true)
	# 背部披挂短氅（肩线 + 酒红滚边 + 金纹）
	poly(ci, [Vector2(-14.5, -35.5), Vector2(14.5, -35.5), Vector2(15.5, -28.5), Vector2(0.0, -26.0), Vector2(-15.5, -28.5)], Color(0.13, 0.17, 0.19, 0.92))
	ci.draw_line(Vector2(-15.5, -28.5), Vector2(0.0, -26.0), c_trim, 2.0, true)
	ci.draw_line(Vector2(0.0, -26.0), Vector2(15.5, -28.5), c_trim, 2.0, true)
	ci.draw_line(Vector2(-12.0, -34.0), Vector2(12.0, -34.0), Color(0.28, 0.36, 0.38, 0.8), 1.2, true)
	# 下摆滚边 + 破边
	ci.draw_line(Vector2(hl + 1.0, 1.5), Vector2(hr - 1.0, 1.5), c_trim, 2.4, true)
	ci.draw_line(Vector2(hl + 2.0, 0.2), Vector2(hr - 2.0, 0.2), c_trim_d, 1.0, true)
	ci.draw_rect(Rect2(-9.0 + hem * 0.3, 2.4, 4.0, 2.2), c_robe_d)
	ci.draw_rect(Rect2(5.0, 2.4, 3.4, 2.8), c_robe_d)

	# —— 腰带（背面，无扣，红色带结） ——
	ci.draw_rect(Rect2(-14.2, -26.0, 28.4, 5.6), c_trim)
	ci.draw_rect(Rect2(-14.2, -21.6, 28.4, 1.2), c_trim_d)
	ci.draw_rect(Rect2(-14.2, -26.0, 28.4, 1.0), c_trim_l)
	# 背结与垂带
	ellipse(ci, Vector2(0.0, -23.2), 4.6, 3.4, c_trim_d)
	ellipse(ci, Vector2(0.0, -23.4), 3.2, 2.2, c_trim_l)
	var sway2: float = sin(time * 2.0 + 1.0) * 1.8
	ci.draw_line(Vector2(-1.5, -21.0), Vector2(-4.0 + sway2, -10.0), c_trim, 2.2, true)
	ci.draw_line(Vector2(1.5, -21.0), Vector2(3.0 + sway2, -12.0), c_trim_d, 2.0, true)
	ci.draw_line(Vector2(-4.0 + sway2, -10.0), Vector2(-3.6 + sway2 * 1.4, -5.0), c_trim_l, 1.6, true)
	ci.draw_circle(Vector2(-3.6 + sway2 * 1.4, -4.4), 1.5, c_gold)

	# —— 剑鞘（背面斜跨，醒目） ——
	ci.draw_line(Vector2(-12.0, -33.0), Vector2(16.0, -6.0), c_sheath, 5.4, true)
	ci.draw_line(Vector2(-11.4, -32.0), Vector2(15.2, -5.6), Color(0.42, 0.48, 0.50, 0.6), 1.2, true)
	ci.draw_line(Vector2(-13.0, -32.0), Vector2(-9.0, -35.6), c_gold, 2.8, true)
	ci.draw_line(Vector2(11.0, -10.0), Vector2(16.0, -6.0), c_gold, 3.0, true)
	ci.draw_line(Vector2(-9.6, -38.4), Vector2(-14.6, -31.4) + Vector2(0, 0), Color("#4A3526"), 3.2, true)
	ci.draw_line(Vector2(-11.6, -36.4), Vector2(-10.0, -38.4), c_gold, 2.2, true)

	# —— 袖子（背面） ——
	poly(ci, [Vector2(-14, -34), Vector2(-19.5, -29 + sleeve_sw * 0.5), Vector2(-21.0, -11 + sleeve_sw), Vector2(-14.5, -9 + sleeve_sw), Vector2(-12.5, -23)], c_robe_d)
	ci.draw_line(Vector2(-21.0, -11 + sleeve_sw), Vector2(-14.5, -9 + sleeve_sw), c_trim, 2.0, true)
	ellipse(ci, Vector2(-17.8, -7.4 + sleeve_sw), 3.2, 3.4, c_skin)
	poly(ci, [Vector2(14, -34), Vector2(19.5, -29 - sleeve_sw * 0.5), Vector2(21.0, -11 - sleeve_sw), Vector2(14.5, -9 - sleeve_sw), Vector2(12.5, -23)], c_robe)
	ci.draw_line(Vector2(14.5, -9 - sleeve_sw), Vector2(21.0, -11 - sleeve_sw), c_trim, 2.0, true)
	ci.draw_line(Vector2(16.0, -30), Vector2(17.0, -13 - sleeve_sw), Color(0.25, 0.32, 0.34, 0.7), 1.1, true)
	ellipse(ci, Vector2(17.8, -7.4 - sleeve_sw), 3.2, 3.4, c_skin)
	if attack_active:
		_draw_sword_arm(ci, Vector2(0.0, -30.0), atk_dir, atk_t, c_robe, c_trim, c_skin, c_gold)

	# —— 酒葫芦（左侧腰，背向可见绳结） ——
	_draw_gourd(ci, -14.8, -10.0, gourd_sway, c_gold, c_gold_l, c_gold_d, c_trim)

	# —— 后脑（整片头发 + 发髻 + 长辫/发带） ——
	ci.draw_rect(Rect2(-3.6, -38.8, 7.2, 4.2), c_skin_d)
	ellipse(ci, Vector2(-8.9, -45.6), 1.8, 2.8, c_skin_d)
	ellipse(ci, Vector2(8.9, -45.6), 1.8, 2.8, c_skin_d)
	ellipse(ci, Vector2(0, -47.4), 9.8, 10.6, c_hair)
	# 后脑发丝
	ci.draw_line(Vector2(-5.6, -52.0), Vector2(-6.4, -40.8), c_hair_h, 1.3, true)
	ci.draw_line(Vector2(0.0, -55.4), Vector2(0.6, -38.8), c_hair_h, 1.2, true)
	ci.draw_line(Vector2(5.2, -51.6), Vector2(6.0, -41.0), c_hair_h, 1.3, true)
	ci.draw_arc(Vector2(0, -47.4), 7.6, deg_to_rad(25.0), deg_to_rad(155.0), 10, Color(0.42, 0.48, 0.52, 0.5), 1.2, true)
	# 发髻
	ellipse(ci, Vector2(0, -62.0), 4.9, 4.4, c_hair)
	ellipse(ci, Vector2(-1.4, -63.2), 2.2, 1.8, c_hair_h)
	ci.draw_line(Vector2(-6.4, -61.4), Vector2(6.6, -62.6), c_gold, 1.8, true)
	ci.draw_circle(Vector2(6.9, -62.7), 1.7, c_gold_l)
	# 酒红发带（两条飘带）
	var ribbon: float = sin(time * 2.6 + 0.8) * 2.6
	ci.draw_line(Vector2(-4.4, -61.0), Vector2(-8.4 + ribbon, -54.4), c_trim, 2.0, true)
	ci.draw_line(Vector2(-8.4 + ribbon, -54.4), Vector2(-10.0 + ribbon * 1.5, -48.0), c_trim_l, 1.4, true)
	ci.draw_line(Vector2(-3.6, -59.6), Vector2(-6.6 + ribbon, -52.6), c_trim_d, 1.4, true)


## 攻击弧光：progress 0→1；dir 为攻击方向（局部坐标）；reach 为半径。
## 多层笔触扇面（酒红半透 + 月白亮面 + 流光细线）+ 弧形剑光。
static func draw_slash(ci: CanvasItem, progress: float, dir: Vector2, reach: float, strength: float = 1.0) -> void:
	if HdPixel.is_enabled():
		HdBattleScene.draw_slash_fx(ci, Vector2.ZERO, dir, clampf(progress, 0.0, 1.0), reach)
		return
	var p: float = clampf(progress, 0.0, 1.0)
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	var fwd: Vector2 = dir.normalized()
	var side := Vector2(-fwd.y, fwd.x)
	var sweep: float = clampf(p * 1.25, 0.0, 1.0)
	var fade: float = clampf(1.0 - pow(p, 1.7), 0.0, 1.0)
	if fade <= 0.001:
		return
	var k: float = clampf(strength, 0.0, 1.0) * fade
	var half: float = deg_to_rad(58.0)
	var a0: float = -half
	var a1: float = a0 + 2.0 * half * sweep
	var fan_r: float = reach * 0.96

	# 1) 酒红扇面底（挥砍扫过的范围，随 sweep 展开）
	var fan := PackedVector2Array([Vector2.ZERO])
	for i in 9:
		var a: float = lerpf(a0, a1, float(i) / 8.0)
		fan.append(fwd * cos(a) * fan_r + side * sin(a) * fan_r)
	ci.draw_colored_polygon(fan, Color(0.55, 0.17, 0.19, 0.16 * k))

	# 2) 刀锋主体：外层酒红粗线 + 内缘月白刃光，沿攻击方向居中
	var blade_r: float = reach * 0.92
	var bpts := PackedVector2Array()
	for i in 13:
		var a: float = lerpf(a0, a1, float(i) / 12.0)
		bpts.append(fwd * cos(a) * blade_r + side * sin(a) * blade_r)
	ci.draw_polyline(bpts, Color(0.86, 0.3, 0.32, 0.32 * k), 5.0, true)
	ci.draw_polyline(bpts, Color(1.0, 0.97, 0.9, 0.86 * k), 2.6, true)

	# 3) 拖尾：两层渐淡短弧，收在刀锋内侧
	for t in [0.14, 0.28]:
		var tr: float = blade_r * (1.0 - t)
		var tpts := PackedVector2Array()
		for i in 11:
			var a: float = lerpf(a0, a1, float(i) / 10.0)
			tpts.append(fwd * cos(a) * tr + side * sin(a) * tr)
		ci.draw_polyline(tpts, Color(0.95, 0.88, 0.76, 0.2 * k * (1.0 - t / 0.32)), 1.8, true)

	# 4) 命中闪白 / 火星：刀锋前沿中段显白，前后淡出
	var spark_k: float = clampf(1.0 - absf(sweep - 0.5) * 2.0, 0.0, 1.0)
	if spark_k > 0.01:
		var mid: float = (a0 + a1) * 0.5
		var tip: Vector2 = fwd * cos(mid) * blade_r + side * sin(mid) * blade_r
		ellipse(ci, tip, 7.0, 6.0, Color(1.0, 0.97, 0.9, 0.22 * spark_k * k), 16)
		ellipse(ci, tip, 3.6, 3.2, Color(1.0, 0.98, 0.92, 0.55 * spark_k * k), 12)
		for d in [Vector2(1, 0), Vector2(0, 1)]:
			ci.draw_line(tip - d * 6.0, tip + d * 6.0, Color(1.0, 0.96, 0.86, 0.45 * spark_k * k), 1.6, true)


## 翻滚尘土（单粒）：pos 为世界坐标（已转换为局部）；radius 为初始半径；
## age_ratio 0..1（0 为刚生成，1 为消散）。
static func draw_dust(ci: CanvasItem, pos: Vector2, radius: float, age_ratio: float, tint: Color = Color(0.72, 0.70, 0.62)) -> void:
	var k: float = clampf(age_ratio, 0.0, 1.0)
	var a: float = (1.0 - k) * (1.0 - k) * 0.62
	if a <= 0.004:
		return
	var r: float = radius * (0.7 + k * 1.4)
	ellipse(ci, pos, r, r * 0.62, Color(tint.r, tint.g, tint.b, a * 0.55), 14)
	ellipse(ci, pos + Vector2(-r * 0.22, -r * 0.22), r * 0.55, r * 0.34, Color(0.95, 0.93, 0.86, a * 0.45), 12)
	ellipse(ci, pos + Vector2(r * 0.25, r * 0.08), r * 0.34, r * 0.22, Color(0.16, 0.18, 0.18, a * 0.35), 10)
