extends RefCounted
## 《醺》战斗场景静态绘制（无 class_name，由 battle_backdrop.gd 调用）。
## 按区域配色构建夜景古村祠堂前：夜空月轮、远景山脊与村舍屋脊剪影、
## 陈氏宗祠（翘檐瓦顶、屋脊吻兽、匾额、朱柱、窗棂暖光、石阶）、院墙与灯笼、
## 老槐树、透视石板庭院（裂纹/青苔/落叶/碎瓦/水洼/演武石纹）、酒坛与木栏。
## 纯代码确定性生成，颜色统一取区域配色并混入六色板。

const HeroPainter = preload("res://scripts/player/hero_painter.gd")
const HdPixel = preload("res://scripts/systems/hd_pixel.gd")
const HdBattleScene = preload("res://scripts/battle/hd_pixel_battle_scene.gd")

const MOON := Color("#E8E4D8")
const WINE := Color("#8C2F32")
const GOLD := Color("#B08D57")
const BRIGHT_GOLD := Color("#E0B36A")
const TEAL := Color("#5C7A80")
const MIST := Color("#9AA3A3")
const INK := Color("#141414")
const WARM := Color("#E0A458")
const MOSS := Color("#3E5244")
const MOSS_L := Color("#5D6E52")
const WOOD := Color("#3A2C22")
const WOOD_L := Color("#5A4333")
const PLASTER := Color("#6C7775")
const PLASTER_D := Color("#4C5656")
const TILE := Color("#2B3437")
const TILE_L := Color("#3F4B4E")
const TILE_D := Color("#1E2629")


static func _ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, points: int = 24) -> void:
	var pts := PackedVector2Array()
	for i in points:
		var a: float = TAU * float(i) / float(points)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, color)


static func _ellipse_line(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, width: float = 1.0, points: int = 24) -> void:
	var pts := PackedVector2Array()
	for i in points + 1:
		var a: float = TAU * float(i) / float(points)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_polyline(pts, color, width, true)


static func _poly(ci: CanvasItem, pts: Array, color: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), color)


static func _glow(ci: CanvasItem, center: Vector2, radius: float, color: Color, layers: int = 5) -> void:
	# 多层椭圆模拟柔光（外淡内浓）
	for i in layers:
		var k: float = float(i) / float(maxi(1, layers - 1)) if layers > 1 else 0.0
		var r: float = radius * (1.0 - 0.72 * k)
		var a: float = color.a * (0.12 + 0.20 * k)
		_ellipse(ci, center, r, r * 0.62, Color(color.r, color.g, color.b, a), 22)


# ————————————————————————————— 总入口（静态背景） —————————————————————————————
static func draw_static(ci: CanvasItem, area_id: String, bg: Color, ground: Color, accent: Color) -> void:
	if HdPixel.is_enabled() and area_id == "area_01":
		HdBattleScene.draw_static(ci, area_id, bg, ground, accent)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7301 + (abs(area_id.hash()) % 997)
	var palette: Dictionary = _make_palette(bg, ground, accent)
	_draw_sky(ci, palette, rng)
	_draw_far_ridges(ci, palette, rng)
	_draw_far_roofs(ci, palette, rng)
	_draw_tree(ci, Vector2(128.0, 292.0), 1.0, palette, rng, true)
	_draw_tree(ci, Vector2(1508.0, 280.0), 0.82, palette, rng, false)
	_draw_hall(ci, palette, rng)
	_draw_side_walls(ci, palette, rng)
	_draw_lantern_post(ci, Vector2(338.0, 300.0), 1.0, palette)
	_draw_lantern_post(ci, Vector2(1268.0, 296.0), 1.0, palette)
	_draw_ground(ci, palette, rng)
	_draw_courtyard_edge(ci, palette, rng)


static func _make_palette(bg: Color, ground: Color, accent: Color) -> Dictionary:
	var g: Color = ground
	if g.get_luminance() < 0.06:
		g = Color("#3A403C")
	var a: Color = accent
	if a.get_luminance() < 0.15:
		a = GOLD
	var b: Color = bg
	if b.get_luminance() > 0.14:
		b = Color("#141414")
	var warm: Color = WARM.lerp(a, 0.35)
	var accent_red: Color = WINE.lerp(a, 0.15)
	return {
		"sky_top": b.darkened(0.15).lerp(Color("#0C1216"), 0.6),
		"sky_mid": b.lerp(TEAL.darkened(0.5), 0.38),
		"sky_low": b.lerp(Color("#33444A"), 0.55),
		"ridge": b.lerp(TEAL, 0.24),
		"ridge_far": b.lerp(TEAL, 0.34).lerp(MIST, 0.12),
		"ground": g,
		"ground_d": g.darkened(0.32),
		"ground_l": g.lightened(0.16),
		"accent": a,
		"accent_red": accent_red,
		"warm": warm,
		"mist": MIST.lerp(g, 0.35),
		"tile": TILE.lerp(g.darkened(0.35), 0.35),
		"tile_l": TILE_L.lerp(g.lightened(0.2), 0.3),
		"tile_d": TILE_D.lerp(g.darkened(0.5), 0.3),
		"plaster": PLASTER.lerp(g, 0.35),
		"plaster_d": PLASTER_D.lerp(g.darkened(0.2), 0.35),
		"wood": WOOD.lerp(g.darkened(0.4), 0.25),
		"wood_l": WOOD_L.lerp(g.darkened(0.2), 0.25),
		"moss": MOSS.lerp(g, 0.3),
		"moss_l": MOSS_L.lerp(g, 0.25),
		"moon": MOON.lerp(Color("#DCE6E4"), 0.3),
	}


# ————————————————————————————— 夜空、山脊、远景屋脊 —————————————————————————————
static func _draw_sky(ci: CanvasItem, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var sky_top: Color = p["sky_top"]
	var sky_mid: Color = p["sky_mid"]
	var sky_low: Color = p["sky_low"]
	# 分层渐变天空
	var bands: int = 12
	var y0: float = 0.0
	var y1: float = 280.0
	for i in bands:
		var f0: float = float(i) / float(bands)
		var f1: float = float(i + 1) / float(bands)
		var col: Color = sky_top.lerp(sky_mid, clampf(f0 * 2.0, 0.0, 1.0)).lerp(sky_low, clampf((f0 - 0.45) * 1.8, 0.0, 1.0))
		ci.draw_rect(Rect2(0.0, lerpf(y0, y1, f0), 1600.0, (y1 - y0) / float(bands) + 1.0), col)
	# 月轮（外光晕 + 圆盘 + 月海斑纹）
	var moon := Vector2(1232.0, 118.0)
	var moon_col: Color = p["moon"]
	_ellipse(ci, moon, 160.0, 160.0, Color(moon_col.r, moon_col.g, moon_col.b, 0.035), 36)
	_ellipse(ci, moon, 108.0, 108.0, Color(moon_col.r, moon_col.g, moon_col.b, 0.06), 32)
	_ellipse(ci, moon, 70.0, 70.0, Color(moon_col.r, moon_col.g, moon_col.b, 0.10), 30)
	_ellipse(ci, moon, 44.0, 44.0, moon_col, 32)
	_ellipse(ci, moon + Vector2(-10.0, -8.0), 34.0, 35.0, moon_col.lightened(0.12), 30)
	# 月海
	_ellipse(ci, moon + Vector2(-14.0, -12.0), 11.0, 8.0, Color(0.62, 0.68, 0.68, 0.35), 16)
	_ellipse(ci, moon + Vector2(12.0, 8.0), 14.0, 10.0, Color(0.62, 0.68, 0.68, 0.28), 16)
	_ellipse(ci, moon + Vector2(4.0, -22.0), 6.0, 4.0, Color(0.62, 0.68, 0.68, 0.30), 12)
	_ellipse(ci, moon + Vector2(-18.0, 14.0), 5.0, 4.0, Color(0.62, 0.68, 0.68, 0.25), 12)
	# 星点（大小/明暗各异）
	for i in 70:
		var sx: float = rng.randf_range(0.0, 1600.0)
		var sy: float = rng.randf_range(0.0, 200.0)
		var sr: float = rng.randf_range(0.5, 1.7)
		var sa: float = rng.randf_range(0.18, 0.75) * (1.0 - sy / 320.0)
		ci.draw_circle(Vector2(sx, sy), sr, Color(0.86, 0.9, 0.9, sa))
	# 薄云带（横向长条，压在月前与山前）
	var mist: Color = p["mist"]
	for i in 6:
		var cy: float = 92.0 + float(i) * 17.0 + rng.randf_range(-4.0, 4.0)
		var cx: float = rng.randf_range(-60.0, 1500.0)
		var cw: float = rng.randf_range(180.0, 420.0)
		var ch: float = rng.randf_range(5.0, 11.0)
		_ellipse(ci, Vector2(cx + cw * 0.5, cy), cw * 0.5, ch, Color(mist.r, mist.g, mist.b, 0.10), 20)
		_ellipse(ci, Vector2(cx + cw * 0.36, cy - 4.0), cw * 0.3, ch * 0.7, Color(mist.r, mist.g, mist.b, 0.08), 18)
	# 遮月薄云
	_ellipse(ci, moon + Vector2(-12.0, 16.0), 66.0, 9.0, Color(mist.r, mist.g, mist.b, 0.16), 20)
	_ellipse(ci, moon + Vector2(24.0, -18.0), 48.0, 6.0, Color(mist.r, mist.g, mist.b, 0.12), 18)


static func _draw_far_ridges(ci: CanvasItem, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var far: Color = p["ridge_far"]
	var near: Color = p["ridge"]
	# 远山（层叠折线）
	for layer in 2:
		var pts: Array = [Vector2(-20.0, 300.0)]
		var base_y: float = 236.0 + float(layer) * 18.0
		var x: float = -20.0
		while x < 1620.0:
			var h: float = rng.randf_range(14.0, 46.0) - float(layer) * 6.0
			pts.append(Vector2(x, base_y - h))
			x += rng.randf_range(46.0, 96.0)
		pts.append(Vector2(1620.0, 300.0))
		_poly(ci, pts, (far if layer == 0 else near).lerp(p["sky_low"], 0.25 + float(layer) * 0.15))
	# 山间雾带
	var mist: Color = p["mist"]
	for i in 4:
		var my: float = 236.0 + float(i) * 9.0
		_ellipse(ci, Vector2(rng.randf_range(160.0, 1400.0), my), rng.randf_range(160.0, 300.0), 6.0, Color(mist.r, mist.g, mist.b, 0.10), 18)


static func _draw_far_roofs(ci: CanvasItem, p: Dictionary, rng: RandomNumberGenerator) -> void:
	# 村舍屋脊剪影（远近两层，带翘檐与屋脊）
	var far_col: Color = p["ridge"].darkened(0.2)
	var near_col: Color = p["ridge"].darkened(0.36)
	var buildings: Array = []
	# 左侧村舍
	buildings.append({"x": 30.0, "w": 150.0, "y": 258.0, "h": 44.0, "layer": 0})
	buildings.append({"x": 196.0, "w": 90.0, "y": 266.0, "h": 36.0, "layer": 1})
	buildings.append({"x": 300.0, "w": 120.0, "y": 258.0, "h": 46.0, "layer": 0})
	buildings.append({"x": 440.0, "w": 84.0, "y": 264.0, "h": 38.0, "layer": 1})
	# 右侧村舍
	buildings.append({"x": 1086.0, "w": 110.0, "y": 260.0, "h": 44.0, "layer": 0})
	buildings.append({"x": 1210.0, "w": 140.0, "y": 256.0, "h": 48.0, "layer": 0})
	buildings.append({"x": 1366.0, "w": 96.0, "y": 264.0, "h": 38.0, "layer": 1})
	buildings.append({"x": 1474.0, "w": 130.0, "y": 258.0, "h": 44.0, "layer": 0})
	for b in buildings:
		var bx: float = float(b["x"])
		var bw: float = float(b["w"])
		var by: float = float(b["y"])
		var bh: float = float(b["h"])
		var col: Color = far_col if int(b["layer"]) == 0 else near_col
		# 墙体
		ci.draw_rect(Rect2(bx + bw * 0.08, by, bw * 0.84, bh), col.darkened(0.12))
		# 墙上一两点窗光
		if rng.randf() < 0.75:
			var wx: float = bx + bw * rng.randf_range(0.25, 0.7)
			ci.draw_rect(Rect2(wx, by + bh * 0.3, 5.0, 7.0), Color(p["warm"].r, p["warm"].g, p["warm"].b, 0.55))
		# 屋顶（梯形 + 两端翘角）
		var eave_y: float = by - 2.0
		var ridge_y: float = by - bh * 0.62
		_poly(ci, [
			Vector2(bx - bw * 0.06, eave_y + 3.0), Vector2(bx + bw * 0.03, eave_y - 2.0),
			Vector2(bx + bw * 0.2, ridge_y), Vector2(bx + bw * 0.8, ridge_y),
			Vector2(bx + bw * 0.97, eave_y - 2.0), Vector2(bx + bw * 1.06, eave_y + 3.0),
			Vector2(bx + bw * 1.0, eave_y + 6.0), Vector2(bx, eave_y + 6.0),
		], col)
		# 翘角
		_poly(ci, [Vector2(bx - bw * 0.06, eave_y + 3.0), Vector2(bx - bw * 0.11, eave_y - 4.0), Vector2(bx - bw * 0.03, eave_y - 1.0)], col)
		_poly(ci, [Vector2(bx + bw * 1.06, eave_y + 3.0), Vector2(bx + bw * 1.11, eave_y - 4.0), Vector2(bx + bw * 1.03, eave_y - 1.0)], col)
		# 屋脊亮线 + 瓦楞
		ci.draw_line(Vector2(bx + bw * 0.2, ridge_y), Vector2(bx + bw * 0.8, ridge_y), col.lightened(0.25), 2.0, true)
		var tx: float = bx + bw * 0.26
		while tx < bx + bw * 0.8:
			ci.draw_line(Vector2(tx, ridge_y + 3.0), Vector2(tx - 2.0, eave_y + 1.0), col.lightened(0.12), 1.0, true)
			tx += 9.0


# ————————————————————————————— 老槐树（多层树冠 + 红布条） —————————————————————————————
static func _draw_tree(ci: CanvasItem, base: Vector2, scale_f: float, p: Dictionary, rng: RandomNumberGenerator, big: bool) -> void:
	var trunk: Color = Color("#2C2620").lerp(Color("#181A1C"), 0.3)
	var trunk_l: Color = Color("#453A2E")
	var leaf_d: Color = Color("#1E2C28").lerp(p["moss"], 0.35)
	var leaf_m: Color = Color("#2E4238").lerp(p["moss"], 0.30)
	var leaf_l: Color = Color("#48604E").lerp(p["moss_l"], 0.25)
	var s: float = scale_f
	# 树根与树干（弯折主干）
	var b := base
	# 根须
	for i in 4:
		var dirx: float = -1.0 + float(i) * 0.66
		ci.draw_line(b + Vector2(dirx * 12.0 * s, 2.0), b + Vector2(dirx * 36.0 * s, 10.0), trunk, 5.0 * s, true)
	# 主干（下粗上细，分节）
	var segs: int = 5
	var pts: Array = []
	for i in segs:
		var f: float = float(i) / float(segs - 1)
		pts.append(b + Vector2(sin(f * 2.4 + 0.4) * 12.0 * s, -f * 138.0 * s))
	# 用多边形逐段加粗
	for i in segs - 1:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var w0: float = lerpf(26.0, 15.0, float(i) / float(segs))
		var dir: Vector2 = (p1 - p0).normalized()
		var perp := Vector2(-dir.y, dir.x)
		_poly(ci, [p0 + perp * w0 * s, p1 + perp * w0 * 0.78 * s, p1 - perp * w0 * 0.78 * s, p0 - perp * w0 * s], trunk)
		ci.draw_line(p0 - perp * w0 * 0.45 * s, p1 - perp * w0 * 0.32 * s, trunk_l, 3.0 * s, true)
	# 树皮纹理
	for i in 7:
		var ty: float = b.y - float(i) * 16.0 * s
		var tx: float = b.x + sin(float(i) * 1.3) * 5.0 * s
		ci.draw_line(Vector2(tx - 6.0 * s, ty), Vector2(tx + 2.0 * s, ty - 10.0 * s), Color(0.05, 0.05, 0.05, 0.5), 1.6 * s, true)
	# 大枝
	var branches: Array = [
		[pts[3], Vector2(-78.0, -170.0), 11.0],
		[pts[4], Vector2(66.0, -196.0), 10.0],
		[pts[2], Vector2(-56.0, -128.0), 8.0],
		[pts[4], Vector2(-12.0, -206.0), 8.0],
		[pts[3], Vector2(84.0, -150.0), 7.0],
	]
	for br in branches:
		var from: Vector2 = br[0]
		var to: Vector2 = b + (br[1] as Vector2) * s
		var w: float = float(br[2]) * s
		ci.draw_line(from, to, trunk, w, true)
		ci.draw_line(from + Vector2(-w * 0.2, -w * 0.2), to + Vector2(-w * 0.2, 0.0), trunk_l, maxf(1.0, w * 0.28), true)
	# 树冠（多层椭圆团簇：暗底 → 中色 → 亮面高光；每层多个小团）
	var canopy_center: Vector2 = b + Vector2(0.0, -186.0 * s)
	var clusters: Array = [
		[-92.0, -174.0, 58.0, 40.0], [-40.0, -206.0, 66.0, 46.0], [24.0, -212.0, 70.0, 48.0],
		[86.0, -178.0, 60.0, 42.0], [-62.0, -142.0, 48.0, 32.0], [58.0, -144.0, 52.0, 34.0],
		[-106.0, -140.0, 38.0, 28.0], [106.0, -142.0, 36.0, 26.0],
	]
	# 暗底层
	for c in clusters:
		_ellipse(ci, b + Vector2(float(c[0]) * s + 4.0, float(c[1]) * s + 10.0), float(c[2]) * s, float(c[3]) * s, leaf_d, 20)
	# 中色层
	for c in clusters:
		_ellipse(ci, b + Vector2(float(c[0]) * s, float(c[1]) * s), float(c[2]) * s * 0.94, float(c[3]) * s * 0.92, leaf_m, 20)
	# 亮面（受月光，偏左上）
	for c in clusters:
		_ellipse(ci, b + Vector2(float(c[0]) * s - float(c[2]) * s * 0.22, float(c[1]) * s - float(c[3]) * s * 0.26), float(c[2]) * s * 0.52, float(c[3]) * s * 0.46, leaf_l, 16)
	# 叶片高光小点
	for i in 26:
		var c2: Array = clusters[rng.randi() % clusters.size()]
		var lx: float = float(c2[0]) * s + rng.randf_range(-0.6, 0.6) * float(c2[2]) * s
		var ly: float = float(c2[1]) * s + rng.randf_range(-0.6, 0.4) * float(c2[3]) * s
		_ellipse(ci, b + Vector2(lx, ly), rng.randf_range(2.0, 4.6) * s, rng.randf_range(1.2, 2.2) * s, Color(0.55, 0.68, 0.58, rng.randf_range(0.25, 0.55)), 8)
	# 垂挂红布条（祈福带，随风微摆的静态弧线）
	var ribbon_positions: Array = [Vector2(-66.0, -128.0), Vector2(-24.0, -116.0), Vector2(22.0, -120.0), Vector2(70.0, -132.0), Vector2(102.0, -146.0), Vector2(-102.0, -150.0)]
	for i in ribbon_positions.size():
		var rp: Vector2 = b + (ribbon_positions[i] as Vector2) * s
		var len_r: float = rng.randf_range(34.0, 60.0) * s
		var sway: float = rng.randf_range(-10.0, 10.0) * s
		ci.draw_line(rp, rp + Vector2(sway * 0.4, len_r * 0.5), Color(p["accent_red"].r, p["accent_red"].g, p["accent_red"].b, 0.92), 3.4 * s, true)
		ci.draw_line(rp + Vector2(sway * 0.4, len_r * 0.5), rp + Vector2(sway, len_r), Color(p["accent_red"].r, p["accent_red"].g, p["accent_red"].b, 0.85), 2.8 * s, true)
		ci.draw_line(rp + Vector2(sway * 0.4, len_r * 0.5), rp + Vector2(sway + 6.0 * s, len_r * 0.96), Color(0.6, 0.2, 0.2, 0.8), 1.6 * s, true)
		ci.draw_circle(rp, 2.6 * s, Color(p["accent"].r, p["accent"].g, p["accent"].b, 0.9))
	# 树干底部青苔与草丛
	for i in 9:
		var gx: float = b.x + rng.randf_range(-34.0, 34.0) * s
		var gh: float = rng.randf_range(5.0, 13.0) * s
		ci.draw_line(Vector2(gx, b.y + 4.0), Vector2(gx + rng.randf_range(-4.0, 4.0), b.y + 4.0 - gh), leaf_m, 2.0 * s, true)


# ————————————————————————————— 祠堂（主体建筑） —————————————————————————————
static func _draw_hall(ci: CanvasItem, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var tile: Color = p["tile"]
	var tile_l: Color = p["tile_l"]
	var tile_d: Color = p["tile_d"]
	var wood: Color = p["wood"]
	var wood_l: Color = p["wood_l"]
	var plaster: Color = p["plaster"]
	var plaster_d: Color = p["plaster_d"]
	var accent: Color = p["accent"]
	var warm: Color = p["warm"]
	var red: Color = p["accent_red"]

	# 石阶台基（y 296..332，中间宽两侧窄）
	_poly(ci, [Vector2(520.0, 300.0), Vector2(1080.0, 300.0), Vector2(1110.0, 330.0), Vector2(490.0, 330.0)], Color("#3A4444").lerp(p["ground"], 0.4))
	ci.draw_rect(Rect2(520.0, 300.0, 560.0, 6.0), Color("#4B5859"))
	ci.draw_line(Vector2(520.0, 300.0), Vector2(1080.0, 300.0), Color(0.78, 0.84, 0.84, 0.35), 2.0, true)
	for i in 3:
		var sy: float = 310.0 + float(i) * 6.4
		var inset: float = float(i) * 6.0
		ci.draw_line(Vector2(516.0 - inset + 4.0, sy), Vector2(1084.0 + inset - 4.0, sy), Color(0.06, 0.08, 0.09, 0.55), 1.6, true)
		ci.draw_line(Vector2(516.0 - inset + 4.0, sy + 1.8), Vector2(1084.0 + inset - 4.0, sy + 1.8), Color(0.55, 0.62, 0.62, 0.18), 1.0, true)
	# 台阶青苔与裂痕
	for i in 14:
		var mx: float = rng.randf_range(500.0, 1100.0)
		var my: float = rng.randf_range(303.0, 328.0)
		_ellipse(ci, Vector2(mx, my), rng.randf_range(5.0, 14.0), rng.randf_range(1.2, 2.6), Color(p["moss"].r, p["moss"].g, p["moss"].b, 0.55), 8)
	# 两侧抱鼓石
	for s in [-1.0, 1.0]:
		var sx: float = 800.0 + s * 292.0
		_ellipse(ci, Vector2(sx, 296.0), 15.0, 12.0, Color("#39464A"), 18)
		_ellipse(ci, Vector2(sx, 294.0), 11.0, 8.0, Color("#56676B"), 16)
		ci.draw_line(Vector2(sx, 276.0), Vector2(sx, 300.0), Color("#2D383B"), 4.0, true)
		ci.draw_circle(Vector2(sx, 277.0), 3.4, accent.darkened(0.2))

	# —— 墙体（台基之上，y 232..300） ——
	ci.draw_rect(Rect2(548.0, 232.0, 504.0, 68.0), plaster)
	ci.draw_rect(Rect2(548.0, 232.0, 504.0, 10.0), Color(0.05, 0.07, 0.08, 0.35))
	# 墙体斑驳（水渍/剥落）
	for i in 20:
		var bx: float = rng.randf_range(552.0, 1046.0)
		var by: float = rng.randf_range(246.0, 296.0)
		_ellipse(ci, Vector2(bx, by), rng.randf_range(8.0, 26.0), rng.randf_range(3.0, 9.0), Color(plaster_d.r, plaster_d.g, plaster_d.b, rng.randf_range(0.25, 0.55)), 10)
	# 墙脚深色勒脚
	ci.draw_rect(Rect2(548.0, 292.0, 504.0, 8.0), plaster_d.darkened(0.3))
	# 斗拱/额枋（檐下暗带 + 金线 + 回纹）
	ci.draw_rect(Rect2(532.0, 214.0, 536.0, 20.0), wood.darkened(0.25))
	ci.draw_rect(Rect2(532.0, 216.0, 536.0, 2.0), Color(accent.r, accent.g, accent.b, 0.7))
	ci.draw_rect(Rect2(532.0, 231.0, 536.0, 1.6), Color(accent.r, accent.g, accent.b, 0.55))
	for i in 12:
		var dx: float = 540.0 + float(i) * 44.0
		ci.draw_rect(Rect2(dx, 219.0, 20.0, 8.0), wood_l.darkened(0.1))
		ci.draw_rect(Rect2(dx + 3.0, 221.0, 14.0, 4.0), wood.darkened(0.2))
		ci.draw_circle(Vector2(dx + 10.0, 223.0), 1.2, accent)

	# —— 朱漆立柱（前檐四柱） ——
	for cx in [560.0, 690.0, 910.0, 1040.0]:
		ci.draw_rect(Rect2(cx - 7.0, 232.0, 14.0, 68.0), red.darkened(0.35))
		ci.draw_rect(Rect2(cx - 7.0, 232.0, 9.0, 68.0), red.darkened(0.05))
		ci.draw_rect(Rect2(cx - 5.0, 232.0, 2.4, 68.0), red.lightened(0.22))
		ci.draw_rect(Rect2(cx - 9.0, 294.0, 18.0, 8.0), Color("#3A4444").darkened(0.15))  # 柱础
		ci.draw_rect(Rect2(cx - 9.0, 232.0, 18.0, 5.0), wood_l.darkened(0.2))            # 柱头
		ci.draw_rect(Rect2(cx - 9.0, 232.0, 18.0, 1.4), Color(accent.r, accent.g, accent.b, 0.75))

	# —— 中央格扇门（y 236..300，x 716..884） ——
	ci.draw_rect(Rect2(712.0, 236.0, 176.0, 64.0), wood.darkened(0.35))
	ci.draw_rect(Rect2(716.0, 240.0, 168.0, 60.0), Color("#231C18"))
	for door_i in 4:
		var dx0: float = 718.0 + float(door_i) * 41.5
		# 门扇（暖光透出：下段裙板 + 上段窗棂）
		ci.draw_rect(Rect2(dx0, 242.0, 37.0, 56.0), wood_l.darkened(0.08))
		# 上段窗棂（暖光底 + 棂格）
		ci.draw_rect(Rect2(dx0 + 2.6, 244.0, 31.8, 32.0), Color(warm.r, warm.g, warm.b, 0.62))
		ci.draw_rect(Rect2(dx0 + 2.6, 244.0, 31.8, 32.0), Color(warm.r * 1.1, warm.g * 1.05, warm.b, 0.28))
		for gx in 4:
			ci.draw_line(Vector2(dx0 + 5.0 + float(gx) * 8.6, 244.0), Vector2(dx0 + 5.0 + float(gx) * 8.6, 276.0), wood.darkened(0.3), 1.8, true)
		for gy in 4:
			ci.draw_line(Vector2(dx0 + 2.6, 248.0 + float(gy) * 8.0), Vector2(dx0 + 34.4, 248.0 + float(gy) * 8.0), wood.darkened(0.3), 1.8, true)
		# 下段裙板（雕花）
		ci.draw_rect(Rect2(dx0 + 4.0, 280.0, 29.0, 15.0), wood.darkened(0.18))
		ci.draw_rect(Rect2(dx0 + 6.0, 282.0, 25.0, 11.0), wood_l.darkened(0.22))
		ci.draw_line(Vector2(dx0 + 9.0, 287.5), Vector2(dx0 + 28.0, 287.5), Color(accent.r, accent.g, accent.b, 0.5), 1.2, true)
		ci.draw_circle(Vector2(dx0 + 12.0, 292.0), 1.2, accent)
	# 门楣横披（金线）
	ci.draw_rect(Rect2(712.0, 236.0, 176.0, 4.0), accent.darkened(0.25))

	# —— 两侧窗（x 590..670 与 930..1010） ——
	for side in [-1.0, 1.0]:
		var wx: float = 800.0 + side * 175.0 - 38.0
		ci.draw_rect(Rect2(wx - 4.0, 248.0, 84.0, 40.0), wood.darkened(0.3))
		ci.draw_rect(Rect2(wx, 252.0, 76.0, 32.0), Color(warm.r, warm.g, warm.b, 0.34))
		ci.draw_rect(Rect2(wx, 252.0, 76.0, 12.0), Color(warm.r * 1.08, warm.g * 1.05, warm.b, 0.2))
		for gx2 in 7:
			ci.draw_line(Vector2(wx + 6.0 + float(gx2) * 11.0, 252.0), Vector2(wx + 6.0 + float(gx2) * 11.0, 284.0), wood.darkened(0.32), 1.8, true)
		for gy2 in 3:
			ci.draw_line(Vector2(wx, 258.0 + float(gy2) * 9.0), Vector2(wx + 76.0, 258.0 + float(gy2) * 9.0), wood.darkened(0.32), 1.8, true)
		ci.draw_rect(Rect2(wx - 4.0, 288.0, 84.0, 4.0), accent.darkened(0.35))

	# —— 屋顶（悬山顶：屋脊 + 瓦面 + 檐口 + 瓦当 + 吻兽） ——
	# 瓦面（大梯形，四角微翘）
	var eave_y: float = 214.0
	var ridge_y: float = 150.0
	_poly(ci, [
		Vector2(512.0, eave_y + 2.0), Vector2(566.0, eave_y - 6.0), Vector2(622.0, ridge_y - 2.0),
		Vector2(978.0, ridge_y - 2.0), Vector2(1034.0, eave_y - 6.0), Vector2(1088.0, eave_y + 2.0),
		Vector2(1076.0, eave_y + 10.0), Vector2(524.0, eave_y + 10.0),
	], tile)
	# 瓦面受月亮的冷光面（左半稍亮）
	_poly(ci, [
		Vector2(522.0, eave_y - 0.0), Vector2(566.0, eave_y - 6.0), Vector2(622.0, ridge_y - 2.0),
		Vector2(800.0, ridge_y - 2.0), Vector2(800.0, eave_y + 4.0),
	], Color(tile_l.r, tile_l.g, tile_l.b, 0.35))
	# 瓦楞（纵向弧线，从屋脊到檐口，随坡面展开）
	for i in 34:
		var f: float = float(i) / 33.0
		var rx: float = lerpf(628.0, 972.0, f)
		var ex: float = lerpf(524.0, 1076.0, f)
		var mid_x: float = lerpf(rx, ex, 0.55) + (lerpf(0.0, 0.0, f))
		ci.draw_line(Vector2(rx, ridge_y - 2.0), Vector2(mid_x, lerpf(ridge_y, eave_y, 0.55)), Color(tile_d.r, tile_d.g, tile_d.b, 0.75), 2.0, true)
		ci.draw_line(Vector2(mid_x, lerpf(ridge_y, eave_y, 0.55)), Vector2(ex, eave_y + 2.0), Color(tile_d.r, tile_d.g, tile_d.b, 0.75), 2.2, true)
		ci.draw_line(Vector2(rx + 1.6, ridge_y), Vector2(ex + 2.0, eave_y), Color(tile_l.r, tile_l.g, tile_l.b, 0.22), 1.0, true)
	# 檐口瓦当（一排小半圆 + 亮边）
	ci.draw_rect(Rect2(524.0, eave_y + 2.0, 552.0, 8.0), tile_d)
	for i in 30:
		var tx: float = 530.0 + float(i) * 18.2
		_ellipse(ci, Vector2(tx, eave_y + 8.0), 4.6, 3.2, tile_l.darkened(0.15), 10)
		ci.draw_circle(Vector2(tx, eave_y + 8.0), 1.4, Color(tile_l.r, tile_l.g, tile_l.b, 0.9))
		ci.draw_line(Vector2(tx, eave_y + 10.0), Vector2(tx + 0.4, eave_y + 17.0), Color(0.05, 0.07, 0.08, 0.35), 1.2, true)
	# 檐下阴影（向墙面的投影）
	ci.draw_rect(Rect2(530.0, eave_y + 10.0, 540.0, 10.0), Color(0.02, 0.03, 0.04, 0.42))
	# 屋脊（正脊加粗 + 金线 + 脊饰）
	ci.draw_rect(Rect2(618.0, ridge_y - 8.0, 364.0, 10.0), tile_d)
	ci.draw_rect(Rect2(618.0, ridge_y - 8.0, 364.0, 2.6), Color(accent.r, accent.g, accent.b, 0.72))
	ci.draw_rect(Rect2(618.0, ridge_y - 4.0, 364.0, 1.2), Color(tile_l.r, tile_l.g, tile_l.b, 0.5))
	# 脊端吻兽（左右，简化兽形剪影）
	for s2 in [-1.0, 1.0]:
		var ox: float = 800.0 + s2 * 186.0
		_poly(ci, [Vector2(ox, ridge_y - 6.0), Vector2(ox + s2 * 12.0, ridge_y - 26.0), Vector2(ox + s2 * 4.0, ridge_y - 18.0),
			Vector2(ox - s2 * 10.0, ridge_y - 20.0), Vector2(ox - s2 * 6.0, ridge_y - 6.0)], tile_d)
		ci.draw_circle(Vector2(ox + s2 * 2.0, ridge_y - 15.0), 1.6, Color(accent.r, accent.g, accent.b, 0.85))
	# 脊中宝瓶/宝珠
	_ellipse(ci, Vector2(800.0, ridge_y - 14.0), 7.0, 8.0, tile_l.darkened(0.2), 14)
	_ellipse(ci, Vector2(800.0, ridge_y - 24.0), 4.2, 4.6, Color(accent.r, accent.g, accent.b, 0.9), 12)
	ci.draw_line(Vector2(800.0, ridge_y - 30.0), Vector2(800.0, ridge_y - 38.0), accent, 2.0, true)

	# —— 匾额「陈氏宗祠」（黑漆金框，行楷金字） ——
	ci.draw_rect(Rect2(716.0, 188.0, 168.0, 34.0), Color(0.055, 0.07, 0.07, 0.96))
	ci.draw_rect(Rect2(716.0, 188.0, 168.0, 34.0), accent, false, 2.2)
	ci.draw_rect(Rect2(720.0, 192.0, 160.0, 26.0), Color(accent.r, accent.g, accent.b, 0.32), false, 1.0)
	var font: Font = HeroPainter.get_title_font()
	var plaque: String = "陈氏宗祠"
	var fs: int = 20
	var tw: float = font.get_string_size(plaque, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(font, Vector2(800.0 - tw * 0.5, 214.0), plaque, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(accent.r * 1.15, accent.g * 1.08, accent.b, 0.95))
	# 匾额两侧流苏红绸
	for s3 in [-1.0, 1.0]:
		var rx2: float = 800.0 + s3 * 84.0
		ci.draw_line(Vector2(rx2, 190.0), Vector2(rx2 + s3 * 3.0, 206.0), Color(red.r, red.g, red.b, 0.85), 2.4, true)

	# —— 檐下灯笼（两盏，暖光 + 光晕 + 流苏） ——
	for lx in [598.0, 1002.0]:
		_draw_lantern(ci, Vector2(lx, 242.0), 1.0, p, warm)
	# 门内透出的暖光（洒在台阶上）
	_glow(ci, Vector2(800.0, 300.0), 230.0, Color(warm.r, warm.g, warm.b, 0.5), 5)


static func _draw_lantern(ci: CanvasItem, pos: Vector2, scale_f: float, p: Dictionary, warm: Color) -> void:
	var s: float = scale_f
	var red: Color = p["accent_red"]
	var gold: Color = p["accent"]
	# 挂绳
	ci.draw_line(pos + Vector2(0.0, -20.0) * s, pos + Vector2(0.0, -10.0) * s, Color(0.16, 0.13, 0.1), 1.8 * s, true)
	# 光晕
	_glow(ci, pos, 96.0 * s, Color(warm.r, warm.g, warm.b, 0.62), 6)
	# 灯笼体（酒红椭圆 + 骨架 + 高光 + 上下金箍）
	_ellipse(ci, pos, 14.0 * s, 18.0 * s, red.darkened(0.28), 22)
	_ellipse(ci, pos + Vector2(-2.0, -2.0) * s, 12.0 * s, 15.5 * s, red, 22)
	_ellipse(ci, pos + Vector2(-4.0, -5.0) * s, 6.0 * s, 8.0 * s, Color(warm.r, warm.g, warm.b, 0.55), 16)
	_ellipse(ci, pos + Vector2(-5.0, -7.0) * s, 2.6 * s, 3.6 * s, Color(1.0, 0.94, 0.78, 0.75), 12)
	for i in 3:
		var ox: float = (-0.5 + float(i) * 0.5) * 12.0 * s
		ci.draw_line(pos + Vector2(ox, -15.0 * s), pos + Vector2(ox, 15.0 * s), Color(0.3, 0.1, 0.1, 0.35), 1.2 * s, true)
	ci.draw_rect(Rect2(pos + Vector2(-8.0, -20.0) * s, Vector2(16.0, 5.0) * s), gold.darkened(0.25))
	ci.draw_rect(Rect2(pos + Vector2(-8.0, 15.0) * s, Vector2(16.0, 5.0) * s), gold.darkened(0.25))
	ci.draw_rect(Rect2(pos + Vector2(-6.0, -19.0) * s, Vector2(12.0, 1.4) * s), Color(gold.r * 1.25, gold.g * 1.2, gold.b, 0.9))
	# 流苏
	ci.draw_line(pos + Vector2(0.0, 20.0) * s, pos + Vector2(0.0, 34.0) * s, red.darkened(0.1), 2.4 * s, true)
	for i in 3:
		ci.draw_line(pos + Vector2(0.0, 32.0) * s, pos + Vector2((-4.0 + float(i) * 4.0) * s, 44.0 * s), red.darkened(0.25), 1.4 * s, true)
	ci.draw_circle(pos + Vector2(0.0, 21.0) * s, 2.2 * s, gold)


# ————————————————————————————— 院墙、侧屋、灯笼柱 —————————————————————————————
static func _draw_side_walls(ci: CanvasItem, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var plaster: Color = p["plaster"]
	var plaster_d: Color = p["plaster_d"]
	var tile: Color = p["tile"]
	var tile_d: Color = p["tile_d"]
	var accent: Color = p["accent"]
	var warm: Color = p["warm"]
	# 左右院墙：从祠堂向两侧延伸，略矮（y 250..300）
	for side in [-1.0, 1.0]:
		var x0: float = 0.0 if side < 0.0 else 1060.0
		var x1: float = 548.0 if side < 0.0 else 1600.0
		var top: float = 250.0 if side < 0.0 else 246.0
		ci.draw_rect(Rect2(x0, top, x1 - x0, 302.0 - top), plaster.darkened(0.12))
		ci.draw_rect(Rect2(x0, top, x1 - x0, 6.0), Color(0.04, 0.06, 0.07, 0.4))
		ci.draw_rect(Rect2(x0, 292.0, x1 - x0, 10.0), plaster_d.darkened(0.35))
		# 墙头瓦檐（一排半圆瓦）
		ci.draw_rect(Rect2(x0, top - 8.0, x1 - x0, 9.0), tile_d)
		var tx: float = x0 + 4.0
		while tx < x1:
			_ellipse(ci, Vector2(tx, top + 1.0), 5.2, 4.0, tile, 10)
			ci.draw_circle(Vector2(tx, top + 1.0), 1.4, Color(tile.r * 1.4, tile.g * 1.4, tile.b * 1.4, 0.6))
			tx += 11.0
		# 墙面水渍/裂纹/苔藓
		for i in 16:
			var bx: float = rng.randf_range(x0 + 8.0, x1 - 8.0)
			var by: float = rng.randf_range(top + 12.0, 292.0)
			_ellipse(ci, Vector2(bx, by), rng.randf_range(10.0, 34.0), rng.randf_range(3.0, 10.0), Color(plaster_d.r, plaster_d.g, plaster_d.b, rng.randf_range(0.22, 0.5)), 10)
		for i in 4:
			var cx: float = rng.randf_range(x0 + 20.0, x1 - 20.0)
			var cy: float = rng.randf_range(top + 8.0, 270.0)
			var pts: Array = [Vector2(cx, cy)]
			for k in 4:
				pts.append(Vector2(cx + float(k) * 4.0 + rng.randf_range(-3.0, 3.0), cy + float(k + 1) * 7.0))
			ci.draw_polyline(PackedVector2Array(pts), Color(0.08, 0.1, 0.1, 0.55), 1.4, true)
		# 墙根青苔与草丛
		for i in 10:
			var gx: float = rng.randf_range(x0 + 10.0, x1 - 10.0)
			ci.draw_line(Vector2(gx, 302.0), Vector2(gx + rng.randf_range(-3.0, 3.0), 302.0 - rng.randf_range(5.0, 13.0)), Color(p["moss_l"].r, p["moss_l"].g, p["moss_l"].b, 0.85), 2.0, true)
	# 左侧侧屋门洞（暖光小门）
	ci.draw_rect(Rect2(176.0, 262.0, 64.0, 40.0), Color(0.08, 0.07, 0.06))
	ci.draw_rect(Rect2(180.0, 266.0, 56.0, 36.0), Color(warm.r, warm.g, warm.b, 0.22))
	ci.draw_rect(Rect2(176.0, 258.0, 64.0, 5.0), tile_d)
	ci.draw_rect(Rect2(172.0, 256.0, 72.0, 3.0), accent.darkened(0.3))
	# 右侧支窗（透微光）
	ci.draw_rect(Rect2(1326.0, 264.0, 58.0, 26.0), Color(0.08, 0.07, 0.06))
	ci.draw_rect(Rect2(1330.0, 268.0, 50.0, 18.0), Color(warm.r, warm.g, warm.b, 0.26))
	for i in 4:
		ci.draw_line(Vector2(1340.0 + float(i) * 10.0, 268.0), Vector2(1340.0 + float(i) * 10.0, 286.0), Color(0.1, 0.09, 0.08), 1.8, true)


static func _draw_lantern_post(ci: CanvasItem, pos: Vector2, scale_f: float, p: Dictionary) -> void:
	var s: float = scale_f
	var wood: Color = p["wood"]
	var wood_l: Color = p["wood_l"]
	# 木柱 + 底座 + 横挑杆
	ci.draw_rect(Rect2(pos.x - 6.0 * s, pos.y - 128.0 * s, 12.0 * s, 134.0 * s), wood)
	ci.draw_rect(Rect2(pos.x - 6.0 * s, pos.y - 128.0 * s, 4.0 * s, 134.0 * s), wood_l)
	ci.draw_rect(Rect2(pos.x - 12.0 * s, pos.y - 6.0 * s, 24.0 * s, 12.0 * s), wood.darkened(0.25))
	ci.draw_rect(Rect2(pos.x - 10.0 * s, pos.y - 130.0 * s, 20.0 * s, 6.0 * s), wood_l.darkened(0.1))
	ci.draw_line(Vector2(pos.x, pos.y - 120.0 * s), Vector2(pos.x + 34.0 * s, pos.y - 134.0 * s), wood_l, 5.0 * s, true)
	ci.draw_line(Vector2(pos.x - 8.0 * s, pos.y - 100.0 * s), Vector2(pos.x + 22.0 * s, pos.y - 116.0 * s), wood, 3.2 * s, true)
	# 灯笼挂在挑杆端
	var lp := Vector2(pos.x + 34.0 * s, pos.y - 106.0 * s)
	ci.draw_line(Vector2(pos.x + 34.0 * s, pos.y - 134.0 * s), lp + Vector2(0.0, -20.0 * s), Color(0.16, 0.13, 0.1), 1.8 * s, true)
	_draw_lantern(ci, lp, 0.92 * s, p, p["warm"])
	# 柱上残旧红纸符
	ci.draw_rect(Rect2(pos.x - 4.0 * s, pos.y - 86.0 * s, 8.0 * s, 20.0 * s), Color(p["accent_red"].r, p["accent_red"].g, p["accent_red"].b, 0.8))
	ci.draw_line(Vector2(pos.x, pos.y - 82.0 * s), Vector2(pos.x, pos.y - 70.0 * s), Color(0.9, 0.84, 0.7, 0.65), 1.4 * s, true)


# ————————————————————————————— 透视石板庭院 —————————————————————————————
static func _draw_ground(ci: CanvasItem, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var ground: Color = p["ground"]
	var ground_d: Color = p["ground_d"]
	var ground_l: Color = p["ground_l"]
	var accent: Color = p["accent"]
	var red: Color = p["accent_red"]
	var warm: Color = p["warm"]
	var moss: Color = p["moss"]
	var moss_l: Color = p["moss_l"]

	# 庭院底色（远处偏雾、近处偏沉）
	ci.draw_rect(Rect2(0.0, 300.0, 1600.0, 600.0), ground.darkened(0.1))
	ci.draw_rect(Rect2(0.0, 300.0, 1600.0, 70.0), ground.lerp(p["mist"], 0.35).darkened(0.15))
	# 院外两侧泥地/荒田（庭院外缘）
	for side in [-1.0, 1.0]:
		var x_outer: float = 0.0 if side < 0.0 else 1380.0
		var x_inner: float = 150.0 if side < 0.0 else 1600.0
		var pts: Array = [Vector2(x_outer, 300.0), Vector2(x_inner, 300.0), Vector2(x_inner + side * 30.0, 900.0), Vector2(x_outer, 900.0)]
		_poly(ci, pts, ground_d.lerp(Color("#2A2A20"), 0.35))
		# 田垄线
		for i in 6:
			var y: float = 360.0 + float(i) * 90.0
			ci.draw_line(Vector2(x_outer, y), Vector2(x_inner + side * (10.0 + float(i) * 4.0), y - 14.0), Color(0.05, 0.05, 0.04, 0.35), 3.0, true)
		# 干草茬
		for i in 40:
			var gx: float = rng.randf_range(x_outer + 4.0, x_inner - 4.0)
			var gy: float = rng.randf_range(320.0, 880.0)
			var gh: float = rng.randf_range(6.0, 16.0)
			ci.draw_line(Vector2(gx, gy), Vector2(gx + rng.randf_range(-5.0, 5.0), gy - gh), Color(0.55, 0.48, 0.3, rng.randf_range(0.3, 0.6)), 1.8, true)

	# 庭院石铺范围（梯形：上窄下宽）
	var court: Array = [Vector2(150.0, 300.0), Vector2(1380.0, 300.0), Vector2(1600.0, 900.0), Vector2(0.0, 900.0)]
	_poly(ci, court, ground)
	# 透视参数
	var vp := Vector2(800.0, 150.0)
	var row_ys: Array = [300.0, 316.0, 334.0, 355.0, 379.0, 407.0, 440.0, 478.0, 522.0, 574.0, 634.0, 704.0, 786.0, 900.0]
	var bottom_xs: Array = [-520.0, -380.0, -250.0, -130.0, -20.0, 86.0, 190.0, 294.0, 398.0, 502.0, 606.0, 710.0, 800.0,
		890.0, 994.0, 1098.0, 1202.0, 1306.0, 1410.0, 1514.0, 1620.0, 1730.0, 1850.0, 1980.0, 2120.0]
	var rows: int = row_ys.size() - 1
	var cells: int = bottom_xs.size() - 1
	for ri in rows:
		var y0: float = row_ys[ri]
		var y1: float = row_ys[ri + 1]
		var f0: float = (y0 - vp.y) / (900.0 - vp.y)
		var f1: float = (y1 - vp.y) / (900.0 - vp.y)
		var depth_f: float = float(ri) / float(rows - 1)  # 0 远 → 1 近
		for cix in cells:
			var b0: float = bottom_xs[cix]
			var b1: float = bottom_xs[cix + 1]
			var x00: float = vp.x + (b0 - vp.x) * f0
			var x10: float = vp.x + (b1 - vp.x) * f0
			var x01: float = vp.x + (b0 - vp.x) * f1
			var x11: float = vp.x + (b1 - vp.x) * f1
			# 该石板颜色：远近明暗 + 每块随机冷暖/深浅
			var vary: float = rng.randf_range(-0.07, 0.07)
			var warm_mix: float = rng.randf_range(0.0, 0.1) if rng.randf() < 0.3 else 0.0
			var col: Color = ground
			if vary >= 0.0:
				col = ground.lerp(ground_l, vary * 4.0)
			else:
				col = ground.lerp(ground_d, -vary * 4.0)
			if warm_mix > 0.0:
				col = col.lerp(warm.darkened(0.35), warm_mix)
			# 远处石板上雾变淡
			col = col.lerp(p["mist"].darkened(0.1), (1.0 - depth_f) * 0.16)
			# 石缝：留一条暗缝
			var gap: float = lerpf(0.8, 2.2, depth_f)
			var quad: Array = [Vector2(x00, y0), Vector2(x10, y0), Vector2(x11, y1), Vector2(x01, y1)]
			# 内缩形成石缝
			var cx_mid: float = (x00 + x10 + x01 + x11) * 0.25
			var cy_mid: float = (y0 + y1) * 0.5
			var shrunk: Array = []
			for pt in quad:
				shrunk.append((pt as Vector2).lerp(Vector2(cx_mid, cy_mid), 0.035) + Vector2(0.0, (gap * 0.5 if (pt as Vector2).y == y0 else -gap * 0.5)))
			_poly(ci, shrunk, col)
			# 石板内部纹理：横向石纹 / 斑点 / 裂纹
			if rng.randf() < 0.55:
				var ly0: float = lerpf(y0, y1, rng.randf_range(0.2, 0.7))
				var lx0: float = lerpf(x01, x11, rng.randf_range(0.05, 0.45))
				var lx1: float = lerpf(x01, x11, rng.randf_range(0.5, 0.95))
				ci.draw_line(Vector2(lx0, ly0), Vector2(lx1, ly0 + rng.randf_range(-1.5, 1.5)), Color(col.lightened(0.22).r, col.lightened(0.22).g, col.lightened(0.22).b, 0.33), lerpf(0.8, 1.6, depth_f), true)
				ci.draw_line(Vector2(lx0 + 2.0, ly0 + 1.6), Vector2(lx1 - 2.0, ly0 + 1.8), Color(0.02, 0.03, 0.03, 0.35), lerpf(0.8, 1.6, depth_f), true)
			if rng.randf() < 0.28:
				# 裂纹（2~4 段折线）
				var cr_x: float = lerpf(x01, x11, rng.randf_range(0.2, 0.8))
				var cr_y: float = lerpf(y0, y1, rng.randf_range(0.15, 0.7))
				var last := Vector2(cr_x, cr_y)
				for k in 3:
					last += Vector2(rng.randf_range(-9.0, 9.0) * (0.4 + depth_f), rng.randf_range(2.0, 7.0) * (0.5 + depth_f))
					if last.x < minf(x01, x11) or last.x > maxf(x01, x11) or last.y > y1 - 2.0:
						break
					ci.draw_line(Vector2(cr_x, cr_y), last, Color(0.025, 0.03, 0.035, 0.6), lerpf(0.8, 1.7, depth_f), true)
					cr_x = last.x
					cr_y = last.y
			if rng.randf() < 0.25:
				# 石面小坑与斑驳
				var px: float = lerpf(x01, x11, rng.randf_range(0.15, 0.85))
				var py: float = lerpf(y0, y1, rng.randf_range(0.2, 0.8))
				_ellipse(ci, Vector2(px, py), rng.randf_range(2.0, 6.0) * (0.5 + depth_f), rng.randf_range(1.0, 2.8) * (0.5 + depth_f), Color(0.04, 0.05, 0.05, rng.randf_range(0.2, 0.45)), 8)
		# 行间石缝（横线）+ 缝隙青苔
		ci.draw_line(Vector2(0.0, y0), Vector2(1600.0, y0), Color(0.025, 0.03, 0.03, 0.55), lerpf(1.0, 2.2, depth_f), true)
		ci.draw_line(Vector2(0.0, y0 + 1.4), Vector2(1600.0, y0 + 1.4), Color(0.5, 0.58, 0.58, 0.10), 1.0, true)
		if depth_f > 0.25:
			for i in 14:
				var mx: float = rng.randf_range(0.0, 1600.0)
				_ellipse(ci, Vector2(mx, y0 + rng.randf_range(-1.5, 2.5)), rng.randf_range(6.0, 20.0) * (0.5 + depth_f), rng.randf_range(1.2, 3.2) * (0.4 + depth_f), Color(moss.r, moss.g, moss.b, rng.randf_range(0.3, 0.62)), 8)

	# 庭院纵缝（汇向灭点）与高光
	for cix in bottom_xs.size():
		var bx: float = bottom_xs[cix]
		var f_start: float = (300.0 - vp.y) / (900.0 - vp.y)
		var sx: float = vp.x + (bx - vp.x) * f_start
		ci.draw_line(Vector2(sx, 300.0), Vector2(bx, 900.0), Color(0.025, 0.03, 0.03, 0.42), 1.6, true)
		ci.draw_line(Vector2(sx + 1.4, 300.0), Vector2(bx + 2.0, 900.0), Color(0.55, 0.62, 0.6, 0.07), 1.0, true)

	# 中央演武石纹（椭圆透视：同心双环 + 八卦刻度 + 云纹）
	var center := Vector2(800.0, 500.0)
	var ring_col: Color = accent.darkened(0.15)
	_ellipse_line(ci, center, 196.0, 68.0, Color(ring_col.r, ring_col.g, ring_col.b, 0.42), 3.2, 48)
	_ellipse_line(ci, center, 150.0, 52.0, Color(ring_col.r, ring_col.g, ring_col.b, 0.32), 1.8, 44)
	_ellipse_line(ci, center, 74.0, 26.0, Color(ring_col.r, ring_col.g, ring_col.b, 0.3), 1.6, 32)
	_ellipse(ci, center, 190.0, 65.0, Color(0.0, 0.0, 0.0, 0.08), 40)
	for i in 16:
		var a: float = TAU * float(i) / 16.0
		if i % 4 == 0:
			ci.draw_line(center + Vector2(cos(a) * 150.0, sin(a) * 52.0), center + Vector2(cos(a) * 196.0, sin(a) * 68.0), Color(ring_col.r, ring_col.g, ring_col.b, 0.42), 2.4, true)
		else:
			ci.draw_line(center + Vector2(cos(a) * 172.0, sin(a) * 60.0), center + Vector2(cos(a) * 186.0, sin(a) * 64.6), Color(ring_col.r, ring_col.g, ring_col.b, 0.32), 1.6, true)
	# 中心阴阳酒葫芦纹（简化：圆形 + 葫芦小剪影）
	_ellipse_line(ci, center, 74.0, 26.0, Color(ring_col.r, ring_col.g, ring_col.b, 0.4), 2.2, 36)
	_ellipse(ci, center + Vector2(0.0, -3.0), 13.0, 5.0, Color(ring_col.r, ring_col.g, ring_col.b, 0.22), 16)
	_ellipse(ci, center + Vector2(0.0, 4.0), 19.0, 7.0, Color(ring_col.r, ring_col.g, ring_col.b, 0.22), 18)
	# 四角云雷纹石雕（四块小方砖）
	for s in [[-1.0, -1.0], [1.0, -1.0], [-1.0, 1.0], [1.0, 1.0]]:
		var cc: Vector2 = center + Vector2(float(s[0]) * 270.0, float(s[1]) * 92.0)
		ci.draw_rect(Rect2(cc - Vector2(22.0, 8.0), Vector2(44.0, 16.0)), Color(0.0, 0.0, 0.0, 0.16))
		ci.draw_rect(Rect2(cc - Vector2(22.0, 8.0), Vector2(44.0, 16.0)), Color(ring_col.r, ring_col.g, ring_col.b, 0.32), false, 1.4)
		ci.draw_line(cc + Vector2(-13.0, 0.0), cc + Vector2(13.0, 0.0), Color(ring_col.r, ring_col.g, ring_col.b, 0.34), 1.6, true)
		ci.draw_line(cc + Vector2(0.0, -5.0), cc + Vector2(0.0, 5.0), Color(ring_col.r, ring_col.g, ring_col.b, 0.34), 1.6, true)

	# 散落落叶（枯黄/酒红/暗褐，小椭圆 + 叶脉）
	for i in 95:
		var lx: float = rng.randf_range(20.0, 1580.0)
		var ly: float = rng.randf_range(312.0, 890.0)
		var dk: float = (ly - 300.0) / 600.0
		var size2: float = rng.randf_range(2.6, 5.8) * (0.55 + dk * 0.9)
		var leaf_col: Color = Color("#8A6F3E") if rng.randf() < 0.45 else (Color("#6E2F2B") if rng.randf() < 0.4 else Color("#5A4A2E"))
		leaf_col = leaf_col.lerp(ground, 0.25)
		var rot: float = rng.randf_range(0.0, TAU)
		ci.draw_set_transform(Vector2(lx, ly), rot, Vector2(1.0, 0.45))
		_ellipse(ci, Vector2.ZERO, size2, size2 * 0.52, Color(leaf_col.r, leaf_col.g, leaf_col.b, rng.randf_range(0.65, 0.95)), 8)
		ci.draw_line(Vector2(-size2 * 0.7, 0.0), Vector2(size2 * 0.7, 0.0), Color(0.08, 0.06, 0.04, 0.45), 0.8, true)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 碎瓦片（灰青三角形/梯形）
	for i in 22:
		var tx2: float = rng.randf_range(40.0, 1560.0)
		var ty2: float = rng.randf_range(330.0, 880.0)
		var dk2: float = (ty2 - 300.0) / 600.0
		var ws: float = rng.randf_range(4.0, 9.0) * (0.5 + dk2 * 0.9)
		var hs: float = ws * rng.randf_range(0.5, 0.9)
		var ang: float = rng.randf_range(-0.8, 0.8)
		_poly(ci, [Vector2(tx2 - ws, ty2), Vector2(tx2 + ws, ty2 + sin(ang) * 2.0), Vector2(tx2 + ws * 0.3, ty2 - hs)], Color(p["tile"].r, p["tile"].g, p["tile"].b, 0.85))
		ci.draw_line(Vector2(tx2 - ws * 0.5, ty2 - hs * 0.4), Vector2(tx2 + ws * 0.5, ty2 - hs * 0.3), Color(p["tile_l"].r, p["tile_l"].g, p["tile_l"].b, 0.5), 1.0, true)

	# 水洼（三处：反射月色与灯笼暖光）
	var puddles: Array = [Vector2(420.0, 610.0), Vector2(1060.0, 670.0), Vector2(720.0, 790.0), Vector2(238.0, 470.0)]
	for pd in puddles:
		var pc: Vector2 = pd
		_ellipse(ci, pc, 58.0, 14.0, Color(0.04, 0.06, 0.07, 0.5), 22)
		_ellipse(ci, pc + Vector2(0.0, -2.5), 52.0, 11.0, Color(p["sky_low"].r, p["sky_low"].g, p["sky_low"].b, 0.72), 22)
		_ellipse(ci, pc + Vector2(-12.0, -4.0), 26.0, 4.4, Color(p["moon"].r, p["moon"].g, p["moon"].b, 0.28), 16)
		ci.draw_line(pc + Vector2(-44.0, 0.0), pc + Vector2(40.0, 0.6), Color(0.86, 0.9, 0.9, 0.26), 1.4, true)
		ci.draw_line(pc + Vector2(-30.0, -6.4), pc + Vector2(22.0, -6.0), Color(warm.r, warm.g, warm.b, 0.34), 1.4, true)
		ci.draw_line(pc + Vector2(8.0, 5.2), pc + Vector2(40.0, 5.4), Color(0.86, 0.9, 0.9, 0.16), 1.2, true)

	# 酒坛（左三右三，靠院缘；红布封口、草绳、釉面高光）
	var jars: Array = [Vector2(212.0, 372.0), Vector2(264.0, 384.0), Vector2(176.0, 396.0), Vector2(1380.0, 380.0), Vector2(1434.0, 392.0), Vector2(1336.0, 396.0), Vector2(306.0, 430.0), Vector2(1288.0, 436.0)]
	for jd in jars:
		_draw_jar(ci, jd, 1.0 if (jd as Vector2).y < 420.0 else 1.25, p, rng)

	# 残留的酒糟堆（中央偏左：暗金糟粕 + 冒泡酒气）
	for pile in [Vector2(600.0, 420.0), Vector2(1010.0, 440.0)]:
		_ellipse(ci, (pile as Vector2), 46.0, 13.0, Color(0.10, 0.09, 0.07, 0.65), 18)
		_ellipse(ci, (pile as Vector2) + Vector2(0.0, -3.0), 38.0, 10.0, Color(0.42, 0.36, 0.22, 0.8), 18)
		_ellipse(ci, (pile as Vector2) + Vector2(-8.0, -5.0), 20.0, 5.0, Color(0.62, 0.53, 0.32, 0.7), 14)
		for i in 6:
			ci.draw_circle((pile as Vector2) + Vector2(rng.randf_range(-32.0, 32.0), rng.randf_range(-8.0, 4.0)), rng.randf_range(1.0, 2.4), Color(0.7, 0.6, 0.38, 0.55))

	# 灯笼暖光洒地（大椭圆柔光，压在石板上形成光池）
	_glow(ci, Vector2(372.0, 350.0), 300.0, Color(warm.r, warm.g, warm.b, 0.45), 6)
	_glow(ci, Vector2(1302.0, 346.0), 280.0, Color(warm.r, warm.g, warm.b, 0.40), 6)
	_glow(ci, Vector2(800.0, 340.0), 360.0, Color(warm.r, warm.g, warm.b, 0.34), 6)

	# 近景压暗（下缘）
	for i in 6:
		var a: float = 0.05 + float(i) * 0.022
		ci.draw_rect(Rect2(0.0, 900.0 - 18.0 - float(i) * 14.0, 1600.0, 14.0), Color(0.02, 0.03, 0.04, a))


static func _draw_jar(ci: CanvasItem, pos: Vector2, scale_f: float, p: Dictionary, _rng: RandomNumberGenerator) -> void:
	var s: float = scale_f
	# 阴影
	_ellipse(ci, pos + Vector2(2.0, 2.0) * s, 20.0 * s, 6.0 * s, Color(0.0, 0.0, 0.0, 0.4), 16)
	# 坛身（深褐陶 + 左侧釉面高光 + 下腹暗面）
	var clay: Color = Color("#5E4A36")
	var clay_d: Color = Color("#3A2E22")
	var clay_l: Color = Color("#8A7052")
	_ellipse(ci, pos + Vector2(0.0, -8.0) * s, 17.0 * s, 20.0 * s, clay_d, 20)
	_ellipse(ci, pos + Vector2(-1.0, -10.0) * s, 15.5 * s, 18.0 * s, clay, 20)
	_ellipse(ci, pos + Vector2(-7.0, -14.0) * s, 4.4 * s, 8.0 * s, Color(clay_l.r, clay_l.g, clay_l.b, 0.8), 14)
	_ellipse(ci, pos + Vector2(6.0, -2.0) * s, 6.0 * s, 9.0 * s, Color(0.1, 0.08, 0.06, 0.35), 12)
	# 坛口 + 红布封口 + 草绳
	_ellipse(ci, pos + Vector2(0.0, -26.0) * s, 11.0 * s, 5.0 * s, clay_d, 14)
	_ellipse(ci, pos + Vector2(0.0, -28.0) * s, 12.0 * s, 5.5 * s, Color(p["accent_red"].r, p["accent_red"].g, p["accent_red"].b, 0.95), 14)
	_ellipse(ci, pos + Vector2(-3.0, -30.0) * s, 5.5 * s, 2.4 * s, Color(1.0, 0.5, 0.45, 0.28), 10)
	ci.draw_rect(Rect2(pos + Vector2(-12.0, -26.0) * s, Vector2(24.0, 2.6) * s), Color(0.62, 0.5, 0.32, 0.95))
	# 坛身酒红纸标
	ci.draw_rect(Rect2(pos + Vector2(-5.5, -15.0) * s, Vector2(11.0, 11.0) * s), Color(0.72, 0.62, 0.42, 0.85))
	ci.draw_rect(Rect2(pos + Vector2(-5.5, -15.0) * s, Vector2(11.0, 2.0) * s), Color(p["accent_red"].r, p["accent_red"].g, p["accent_red"].b, 0.85))
	ci.draw_line(pos + Vector2(0.0, -11.0) * s, pos + Vector2(0.0, -6.0) * s, Color(0.2, 0.12, 0.1, 0.8), 1.2, true)
	ci.draw_line(pos + Vector2(-3.0, -8.5) * s, pos + Vector2(3.0, -8.5) * s, Color(0.2, 0.12, 0.1, 0.8), 1.2, true)


# ————————————————————————————— 庭院外缘：石栏/木栏 + 荒草 —————————————————————————————
static func _draw_courtyard_edge(ci: CanvasItem, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var wood: Color = p["wood"]
	var wood_l: Color = p["wood_l"]
	var accent: Color = p["accent"]
	# 左右石栏（沿透视边：从左上交到左下）
	for side in [-1.0, 1.0]:
		var top_x: float = 150.0 if side < 0.0 else 1380.0
		var bot_x: float = 0.0 if side < 0.0 else 1600.0
		# 栏杆立柱 5 根
		for i in 6:
			var f: float = float(i) / 5.0
			var x: float = lerpf(top_x, bot_x, f) + side * (8.0 + f * 12.0)
			var y: float = lerpf(306.0, 872.0, f)
			var h: float = lerpf(26.0, 62.0, f)
			ci.draw_rect(Rect2(x - 5.0 * (0.5 + f * 0.6), y - h, 10.0 * (0.5 + f * 0.6), h + 10.0 * f), wood)
			ci.draw_rect(Rect2(x - 5.0 * (0.5 + f * 0.6), y - h, 3.0 * (0.5 + f * 0.6), h + 10.0 * f), wood_l)
			_ellipse(ci, Vector2(x, y - h), 6.0 * (0.5 + f * 0.6), 4.0 * (0.5 + f * 0.6), Color(accent.r, accent.g, accent.b, 0.75), 10)
			ci.draw_circle(Vector2(x, y - h), 1.8 * (0.5 + f * 0.6), Color(0.08, 0.07, 0.06, 0.8))
		# 横栏（两条）
		for k in 2:
			var f2: float = 0.0
			var off: float = float(k) * 14.0
			ci.draw_line(Vector2(lerpf(top_x, bot_x, 0.0) + side * 8.0, 306.0 - 20.0 + off), Vector2(lerpf(top_x, bot_x, 1.0) + side * 20.0, 872.0 - 44.0 + off * 2.0), wood_l.darkened(0.1), 3.0 + float(k), true)
			ci.draw_line(Vector2(lerpf(top_x, bot_x, 0.0) + side * 8.0, 306.0 - 22.0 + off), Vector2(lerpf(top_x, bot_x, 1.0) + side * 20.0, 872.0 - 46.0 + off * 2.0), Color(accent.r, accent.g, accent.b, 0.28), 1.2, true)
	# 边角荒草与芦苇（左右下角，前景遮挡）
	for side2 in [-1.0, 1.0]:
		var base_x: float = 30.0 if side2 < 0.0 else 1570.0
		for i in 26:
			var gx: float = base_x + side2 * rng.randf_range(0.0, 120.0)
			var gy: float = rng.randf_range(690.0, 900.0)
			var gh: float = rng.randf_range(24.0, 70.0)
			var col_g: Color = Color("#3C4A38") if rng.randf() < 0.6 else Color("#5A6040")
			ci.draw_line(Vector2(gx, gy), Vector2(gx + rng.randf_range(-14.0, 14.0), gy - gh), Color(col_g.r, col_g.g, col_g.b, rng.randf_range(0.55, 0.9)), rng.randf_range(1.8, 3.2), true)
			if rng.randf() < 0.3:
				_ellipse(ci, Vector2(gx + rng.randf_range(-10.0, 10.0), gy - gh), 2.6, 5.0, Color(0.5, 0.44, 0.28, 0.8), 8)
