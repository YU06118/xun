extends RefCounted
## 大世界绘制工具库：调色板、几何/渐变/木石草叶等基础笔触。
## 仅被 scripts/world 下渲染脚本以 preload 静态调用（不注册 class_name，避免全局类名依赖）。

# —— 统一色板（计划书 10.1 六色 + 同色系明暗与辅助色）——
const INK := Color("141414")
const TEAL := Color("5C7A80")
const MOON := Color("E8E4D8")
const WINE := Color("8C2F32")
const GOLD := Color("B08D57")
const MIST := Color("9AA3A3")
const BAMBOO := Color("2E4A3C")
const WINE_GOLD := Color("C9A14A")
const LAMP := Color("E0A458")
const MOSS := Color("3E5A45")
const MOSS_LIGHT := Color("61795A")
const WOOD_DARK := Color("241B14")
const WOOD := Color("433225")
const WOOD_LIGHT := Color("685038")
const STONE_DARK := Color("1F2627")
const STONE := Color("485251")
const STONE_LIGHT := Color("7A8482")
const EARTH_DARK := Color("2A2C24")
const PAPER := Color("D8D0B8")
const PAPER_DARK := Color("A79C80")
const PAPER_SHADE := Color("7E755F")
const SKIN := Color("B99C7D")
const SKIN_SHADE := Color("8E7055")
const SKIN_PALE := Color("C9BBA6")
const HAIR := Color("17191A")
const HAIR_GREY := Color("9A9C96")
const RED_CLOTH := Color("7E2628")
const RED_BRIGHT := Color("A23A38")


## 径向渐变贴图（中心 alpha 1 → 边缘 0，高斯平滑），供所有光晕/柔影/雾使用，避免多层多边形色带。
static var _halo_tex: ImageTexture = null
static var _beam_tex: ImageTexture = null


static func halo_tex() -> Texture2D:
	if _halo_tex != null:
		return _halo_tex
	var n: int = 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var half: float = float(n) * 0.5
	for y in range(n):
		for x in range(n):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = 0.0
			if d < 1.0:
				var t: float = 1.0 - d
				a = t * t * (3.0 - 2.0 * t)
				a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_halo_tex = ImageTexture.create_from_image(img)
	return _halo_tex


## 斜射光柱贴图：横向（长度方向）由平缓到消隐，纵向（宽度方向）余弦柔边。
static func beam_tex() -> Texture2D:
	if _beam_tex != null:
		return _beam_tex
	var w: int = 128
	var h: int = 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var v: float = (float(y) + 0.5) / float(h) * 2.0 - 1.0
		var across: float = cos(v * PI * 0.5)
		across = across * across
		for x in range(w):
			var u: float = (float(x) + 0.5) / float(w)
			var along: float = sin(minf(1.0, u * 1.55) * PI * 0.5) * (1.0 - u * u * 0.92)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(across * along, 0.0, 1.0)))
	_beam_tex = ImageTexture.create_from_image(img)
	return _beam_tex


## 画一道斜射光柱（base 为起点，dir 为方向，length/width 为世界尺寸）。
static func draw_beam(ci: CanvasItem, base: Vector2, dir: Vector2, length: float, width: float, col: Color) -> void:
	if length <= 1.0 or width <= 1.0 or col.a <= 0.002:
		return
	ci.draw_set_transform(base, dir.angle(), Vector2.ONE)
	ci.draw_texture_rect(beam_tex(), Rect2(0.0, -width * 0.5, length, width), false, col)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func with_a(col: Color, a: float) -> Color:
	return Color(col.r, col.g, col.b, clampf(a, 0.0, 1.0))


static func mix(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, clampf(t, 0.0, 1.0))


## 确定性哈希（0..1），静态层与动态层共用，避免依赖帧间 RNG。
static func h01(i: int, salt: int = 0) -> float:
	var n: int = (i * 374761393 + salt * 668265263 + 1013904223) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	n = n ^ (n >> 16)
	return float(n & 0xFFFFF) / 1048575.0


static func hs(i: int, salt: int = 0) -> float:
	return h01(i, salt) * 2.0 - 1.0


static func ellipse_pts(c: Vector2, rx: float, ry: float, n: int = 20, rot: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if rx <= 0.0 or ry <= 0.0:
		return pts
	var cr: float = cos(rot)
	var sr: float = sin(rot)
	for i in range(n):
		var a: float = TAU * float(i) / float(n)
		var x: float = cos(a) * rx
		var y: float = sin(a) * ry
		pts.append(c + Vector2(x * cr - y * sr, x * sr + y * cr))
	return pts


static func fill_ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, n: int = 20, rot: float = 0.0) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	ci.draw_colored_polygon(ellipse_pts(c, rx, ry, n, rot), col)


static func arc_pts(c: Vector2, rx: float, ry: float, a0: float, a1: float, n: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n + 1):
		var a: float = lerpf(a0, a1, float(i) / float(n))
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func fill_poly(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3:
		ci.draw_colored_polygon(pts, col)


static func fill_poly_grad(ci: CanvasItem, pts: PackedVector2Array, cols: Array) -> void:
	if pts.size() >= 3 and cols.size() == pts.size():
		var packed := PackedColorArray()
		for i in range(cols.size()):
			packed.append(cols[i])
		ci.draw_polygon(pts, packed)


static func stroke(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, width: float = 1.0) -> void:
	ci.draw_line(a, b, col, width, true)


static func stroke_pts(ci: CanvasItem, pts: PackedVector2Array, col: Color, width: float = 1.0, closed: bool = false) -> void:
	if pts.size() < 2:
		return
	if closed:
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		ci.draw_polyline(loop, col, width, true)
	else:
		ci.draw_polyline(pts, col, width, true)


static func quad(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y),
	])


static func vgrad_rect(ci: CanvasItem, rect: Rect2, top_col: Color, bottom_col: Color) -> void:
	var top_c := Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.5))
	var bot_c := Rect2(Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5), Vector2(rect.size.x, rect.size.y * 0.5))
	fill_poly(ci, quad(top_c), top_col)
	fill_poly(ci, quad(bot_c), bottom_col)


## 竖向四段渐变（上→下），比单段平滑。
static func vgrad_rect4(ci: CanvasItem, rect: Rect2, c_top: Color, c_bottom: Color) -> void:
	for i in range(4):
		var t0: float = float(i) / 4.0
		var t1: float = float(i + 1) / 4.0
		var r := Rect2(rect.position.x, rect.position.y + rect.size.y * t0, rect.size.x, rect.size.y * (t1 - t0))
		fill_poly(ci, quad(r), c_top.lerp(c_bottom, (t0 + t1) * 0.5))


static func hgrad_rect(ci: CanvasItem, rect: Rect2, left_col: Color, right_col: Color) -> void:
	# 分四段近似横向渐变
	for i in range(4):
		var t0: float = float(i) / 4.0
		var t1: float = float(i + 1) / 4.0
		var r := Rect2(rect.position.x + rect.size.x * t0, rect.position.y, rect.size.x * (t1 - t0), rect.size.y)
		fill_poly(ci, quad(r), left_col.lerp(right_col, (t0 + t1) * 0.5))


## 柔和圆斑（径向渐变贴图，平滑无多边形色带）。
static func soft_circle(ci: CanvasItem, c: Vector2, radius: float, col: Color, _layers: int = 5, _n: int = 20) -> void:
	if radius <= 0.0 or col.a <= 0.002:
		return
	ci.draw_texture_rect(halo_tex(), Rect2(c.x - radius, c.y - radius, radius * 2.0, radius * 2.0), false, Color(col.r, col.g, col.b, clampf(col.a * 1.7, 0.0, 1.0)))


static func soft_ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, _layers: int = 4) -> void:
	if rx <= 0.0 or ry <= 0.0 or col.a <= 0.002:
		return
	ci.draw_texture_rect(halo_tex(), Rect2(c.x - rx, c.y - ry, rx * 2.0, ry * 2.0), false, Color(col.r, col.g, col.b, clampf(col.a * 1.7, 0.0, 1.0)))


static func shadow_ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, alpha: float = 0.34) -> void:
	soft_ellipse(ci, c, rx, ry, Color(0.02, 0.03, 0.03, alpha * 0.62), 3)


## 叶片：两段折线/小多边形。
static func draw_leaf(ci: CanvasItem, p: Vector2, size: float, ang: float, col: Color) -> void:
	var d := Vector2(cos(ang), sin(ang)) * size
	var n := Vector2(-sin(ang), cos(ang)) * size * 0.42
	var pts := PackedVector2Array([p - d, p + n, p + d * 0.72, p - n])
	ci.draw_colored_polygon(pts, col)


## 草簇：底部暗影 + 多片叶（弯折），可随风轻摆。p 为根部。
static func draw_grass_tuft(ci: CanvasItem, p: Vector2, height: float, dry: bool, tint_seed: int, sway: float = 0.0) -> void:
	var blades: int = 3 + int(h01(tint_seed, 1) * 3.0)
	shadow_ellipse(ci, p + Vector2(0.0, 1.0), height * 0.85, height * 0.26, 0.22)
	for i in range(blades):
		var h: float = height * (0.62 + 0.5 * h01(tint_seed, 10 + i))
		var lean: float = hs(tint_seed, 20 + i) * height * 0.5 + sway * (0.4 + 0.5 * h01(tint_seed, 30 + i))
		var base := p + Vector2((float(i) - float(blades - 1) * 0.5) * 1.6, 0.0)
		var mid: Vector2 = base + Vector2(lean * 0.35, -h * 0.6)
		var tip: Vector2 = base + Vector2(lean, -h)
		var col: Color
		if dry:
			col = mix(Color("7B6B45"), Color("A08A55"), h01(tint_seed, 40 + i))
		else:
			col = mix(Color("2F4A3B"), Color("5E7C62"), h01(tint_seed, 50 + i))
		col.a = 0.86
		ci.draw_polyline(PackedVector2Array([base, mid, tip]), col, 1.6, true)
		if h > 6.0:
			ci.draw_line(base + Vector2(0.6, 0.0), mid + Vector2(0.5, -0.3), with_a(col.lightened(0.22), 0.6), 1.0, true)


static func draw_pebble(ci: CanvasItem, p: Vector2, r: float, tint_seed: int) -> void:
	var base: Color = mix(STONE_DARK, STONE_LIGHT, 0.25 + 0.45 * h01(tint_seed, 3))
	fill_ellipse(ci, p + Vector2(0.0, r * 0.35), r * 1.15, r * 0.55, Color(0.0, 0.0, 0.0, 0.32), 8)
	fill_ellipse(ci, p, r, r * 0.72, base, 8)
	fill_ellipse(ci, p + Vector2(-r * 0.22, -r * 0.2), r * 0.5, r * 0.3, with_a(base.lightened(0.3), 0.8), 6)


## 木纹板：在 rect 内画横向或纵向木纹（含暗边、亮边、节疤）。
static func draw_planks(ci: CanvasItem, rect: Rect2, horizontal: bool, col: Color, seed_id: int, plank_w: float = 7.0) -> void:
	ci.draw_rect(rect, col.darkened(0.22))
	if horizontal:
		var y: float = rect.position.y
		var idx: int = 0
		while y < rect.end.y:
			var ph: float = minf(plank_w, rect.end.y - y)
			var pc: Color = mix(col, col.lightened(0.14), h01(seed_id, idx * 7 + 1))
			ci.draw_rect(Rect2(rect.position.x, y, rect.size.x, ph - 1.0), pc)
			ci.draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), with_a(col.lightened(0.28), 0.5), 1.0)
			ci.draw_line(Vector2(rect.position.x, y + ph - 1.0), Vector2(rect.end.x, y + ph - 1.0), with_a(col.darkened(0.45), 0.8), 1.0)
			# 木纹短纹
			for k in range(3):
				var gx: float = rect.position.x + h01(seed_id, idx * 31 + k) * maxf(1.0, rect.size.x - 14.0)
				var gy: float = y + ph * (0.3 + 0.4 * h01(seed_id, idx * 47 + k))
				ci.draw_line(Vector2(gx, gy), Vector2(gx + 4.0 + h01(seed_id, idx * 53 + k) * 10.0, gy), with_a(col.darkened(0.35), 0.55), 1.0)
			# 钉头
			if h01(seed_id, idx * 61 + 2) > 0.4:
				ci.draw_circle(Vector2(rect.position.x + 3.0 + h01(seed_id, idx * 67) * (rect.size.x - 6.0), y + ph * 0.5), 1.0, with_a(STONE_LIGHT, 0.55))
			y += plank_w
			idx += 1
	else:
		var x: float = rect.position.x
		var jdx: int = 0
		while x < rect.end.x:
			var pw: float = minf(plank_w, rect.end.x - x)
			var pcc: Color = mix(col, col.lightened(0.12), h01(seed_id, jdx * 7 + 1))
			ci.draw_rect(Rect2(x, rect.position.y, pw - 1.0, rect.size.y), pcc)
			ci.draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), with_a(col.lightened(0.26), 0.42), 1.0)
			ci.draw_line(Vector2(x + pw - 1.0, rect.position.y), Vector2(x + pw - 1.0, rect.end.y), with_a(col.darkened(0.45), 0.8), 1.0)
			for k in range(2):
				var gy2: float = rect.position.y + h01(seed_id, jdx * 31 + k) * maxf(1.0, rect.size.y - 12.0)
				var gx2: float = x + pw * 0.5
				ci.draw_line(Vector2(gx2, gy2), Vector2(gx2, gy2 + 5.0 + h01(seed_id, jdx * 37 + k) * 8.0), with_a(col.darkened(0.35), 0.5), 1.0)
			x += plank_w
			jdx += 1


## 瓦片屋面（梯形/任意四边形屋面）：按行叠瓦、每列半圆瓦脊 + 高光 + 暗影 + 缺瓦。
## pts 顺序：左上、右上、右下、左下（屋脊在左上的边，檐口在右下的边）。rows 行瓦片。
static func draw_tile_roof(ci: CanvasItem, top_left: Vector2, top_right: Vector2, bottom_right: Vector2, bottom_left: Vector2, rows: int, cols: int, base_col: Color, seed_id: int, damaged: float = 0.08) -> void:
	# 屋面底色（上亮下暗）
	var quad_pts := PackedVector2Array([top_left, top_right, bottom_right, bottom_left])
	fill_poly(ci, quad_pts, base_col)
	# 纵向筒瓦列
	for row_i in range(rows):
		var v0: float = float(row_i) / float(rows)
		var v1: float = float(row_i + 1) / float(rows)
		var row_dark: float = 0.26 * v1
		for col_i in range(cols):
			var u0: float = float(col_i) / float(cols)
			var u1: float = float(col_i + 1) / float(cols)
			if h01(seed_id, row_i * 131 + col_i * 17) < damaged:
				# 缺瓦：露椽木
				var p00: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u0 + 0.02, v0 + 0.15)
				var p10: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u1 - 0.02, v0 + 0.15)
				var p11: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u1 - 0.02, v1)
				var p01: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u0 + 0.02, v1)
				fill_poly(ci, PackedVector2Array([p00, p10, p11, p01]), with_a(WOOD_DARK, 0.92))
				continue
			var tone: float = h01(seed_id, row_i * 197 + col_i * 29)
			var tile_col: Color = base_col.lerp(base_col.lightened(0.2), tone * 0.45).darkened(row_dark)
			var a: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u0 + 0.006, v0)
			var b: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u0 + 0.006, v1)
			var c: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u1 - 0.006, v1)
			var d: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u1 - 0.006, v0)
			fill_poly(ci, PackedVector2Array([a, d, c, b]), tile_col)
			# 瓦垄高光（左侧）与暗影（右侧）
			var hl_a: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u0 + 0.03, v0 + 0.04)
			var hl_b: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u0 + 0.03, v1 - 0.02)
			ci.draw_line(hl_a, hl_b, with_a(MOON.lerp(TEAL, 0.55), 0.16 + 0.1 * tone), 1.0, true)
			var sh_a: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u1 - 0.03, v0 + 0.04)
			var sh_b: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, u1 - 0.03, v1 - 0.02)
			ci.draw_line(sh_a, sh_b, with_a(INK, 0.34), 1.4, true)
		# 每行瓦头的弧形暗缝
		var seam_l: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, 0.0, v1)
		var seam_r: Vector2 = _roof_pt(top_left, top_right, bottom_right, bottom_left, 1.0, v1)
		ci.draw_line(seam_l, seam_r, with_a(INK, 0.38), 1.0, true)
	# 屋面顶部亮棱与檐口暗边
	ci.draw_line(top_left, top_right, with_a(MOON.lerp(TEAL, 0.6), 0.28), 1.6, true)
	ci.draw_line(bottom_left, bottom_right, with_a(INK, 0.66), 2.2, true)
	ci.draw_line(top_left, bottom_left, with_a(INK, 0.42), 1.6, true)
	ci.draw_line(top_right, bottom_right, with_a(INK, 0.5), 1.8, true)
	# 屋脊压顶
	ci.draw_line(top_left + Vector2(0.0, -2.0), top_right + Vector2(0.0, -2.0), with_a(base_col.lightened(0.36), 0.95), 2.4, true)


static func _roof_pt(tl: Vector2, tr: Vector2, br: Vector2, bl: Vector2, u: float, v: float) -> Vector2:
	# 双线性插值（支持梯形/斜屋面）
	var top: Vector2 = tl.lerp(tr, u)
	var bot: Vector2 = bl.lerp(br, u)
	return top.lerp(bot, v)


## 在椭圆范围内按网格散布不规则石板（用于广场/祠堂前/井台），
## 每块石板有亮棱、暗缝、裂纹与苔藓，边缘按椭圆裁切（只保留中心在范围内的石板）。
static func draw_flagstones_ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, cell: Vector2, base_col: Color, seed_id: int, moss: float = 0.25) -> void:
	var cols: int = int(ceil(rx * 2.0 / cell.x)) + 1
	var rows: int = int(ceil(ry * 2.0 / cell.y)) + 1
	for row_i in range(-rows, rows + 1):
		for col_i in range(-cols, cols + 1):
			var offset_x: float = (cell.x * 0.5 if (row_i & 1) == 1 else 0.0)
			var cx: float = center.x + float(col_i) * cell.x + offset_x + hs(seed_id, row_i * 71 + col_i * 13) * 2.2
			var cy: float = center.y + float(row_i) * cell.y + hs(seed_id, row_i * 83 + col_i * 19) * 1.6
			var ex: float = (cx - center.x) / rx
			var ey: float = (cy - center.y) / ry
			var dist: float = ex * ex + ey * ey
			if dist > 1.0:
				continue
			var inner: float = clampf(1.0 - dist, 0.0, 1.0)
			# 边缘区 smoother 地跳过
			if inner < 0.12 and h01(seed_id, row_i * 7 + col_i * 3) > 0.35:
				continue
			var w: float = cell.x - 5.0 - h01(seed_id, row_i * 91 + col_i * 5) * 2.4
			var h: float = cell.y - 4.0 - h01(seed_id, row_i * 97 + col_i * 11) * 1.8
			var tone: float = h01(seed_id, row_i * 107 + col_i * 23)
			var slab: Color = base_col.lerp(base_col.lightened(0.1), tone * 0.55).lerp(base_col.darkened(0.1), (1.0 - tone) * 0.4)
			# 不规则多边形石板（偶发缺角），比纯矩形更自然
			var r := Rect2(cx - w * 0.5, cy - h * 0.5, w, h)
			var slab_pts := _slab_poly(r, row_i, col_i, seed_id)
			# 缝隙暗影（柔和低对比，避免像整齐砖墙）
			ci.draw_colored_polygon(_offset_poly(slab_pts, Vector2(1.0, 1.0)), with_a(INK, 0.38))
			ci.draw_colored_polygon(_offset_poly(slab_pts, Vector2(-0.8, -0.8)), with_a(INK, 0.22))
			ci.draw_colored_polygon(slab_pts, slab)
			# 上/左亮棱，下/右暗棱
			var p_tl: Vector2 = r.position + Vector2(1.2, 1.0)
			var p_tr: Vector2 = Vector2(r.end.x - 1.4, r.position.y + 1.0)
			var p_bl: Vector2 = Vector2(r.position.x + 1.2, r.end.y - 1.4)
			var p_br: Vector2 = Vector2(r.end.x - 1.4, r.end.y - 1.4)
			ci.draw_line(p_tl, p_tr, with_a(slab.lightened(0.24), 0.3), 1.0, true)
			ci.draw_line(p_tl, p_bl, with_a(slab.lightened(0.18), 0.24), 1.0, true)
			ci.draw_line(p_bl + Vector2(1.0, 0.0), p_br, with_a(INK, 0.4), 1.2, true)
			ci.draw_line(p_tr + Vector2(0.0, 1.0), p_br, with_a(INK, 0.34), 1.2, true)
			# 板面层理/斑驳
			for k in range(2):
				var sx2: float = r.position.x + r.size.x * (0.2 + 0.5 * h01(seed_id + row_i + col_i, k * 7 + 3))
				var sy2: float = r.position.y + r.size.y * (0.25 + 0.5 * h01(seed_id + row_i + col_i, k * 7 + 4))
				ci.draw_line(Vector2(sx2, sy2), Vector2(sx2 + r.size.x * 0.22, sy2 + r.size.y * 0.08), with_a(slab.darkened(0.25), 0.22), 1.0, true)
			# 缝隙杂草（沿板边缝隙长出，而不是板面上）
			if h01(seed_id, row_i * 131 + col_i * 41) < moss * 0.7:
				var mp := Vector2(r.position.x + h01(seed_id, row_i * 3 + col_i * 59) * w, r.position.y - 2.2)
				ci.draw_line(mp, mp + Vector2(2.2 + h01(seed_id, row_i + col_i * 5) * 2.4, 2.2), with_a(MOSS, 0.6), 1.6)
				ci.draw_line(mp + Vector2(1.0, 0.0), mp + Vector2(1.6, -2.0), with_a(MOSS_LIGHT, 0.45), 1.0)


## 石板多边形：八边圆角 + 每块板的角点微扰（偶尔缺角/崩边）。
static func _slab_poly(r: Rect2, row_i: int, col_i: int, seed_id: int) -> PackedVector2Array:
	var c: float = minf(r.size.x, r.size.y) * 0.2
	var pts := PackedVector2Array([
		Vector2(r.position.x + c, r.position.y), Vector2(r.end.x - c, r.position.y),
		Vector2(r.end.x, r.position.y + c), Vector2(r.end.x, r.end.y - c),
		Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y),
		Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c),
	])
	for i in range(pts.size()):
		var jx: float = hs(seed_id + row_i * 13 + col_i * 29, i * 3 + 1) * 1.3
		var jy: float = hs(seed_id + row_i * 17 + col_i * 31, i * 3 + 2) * 1.0
		pts[i] += Vector2(jx, jy)
	# 偶尔崩掉一个角（用斜切线替换角点）
	if h01(seed_id + row_i * 7 + col_i * 11, 91) > 0.78:
		var k: int = 2 * int(h01(seed_id + row_i * 3 + col_i * 5, 92) * 4.0) % 8
		pts[k] = pts[k].lerp(pts[(k + 1) % 8], 0.45)
	return pts


static func _offset_poly(pts: PackedVector2Array, off: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + off)
	return out


## 矩形铺地石板（无条件裁切，用于门前台阶/栈道）。
static func draw_flagstones_rect(ci: CanvasItem, rect: Rect2, cell: Vector2, base_col: Color, seed_id: int, moss: float = 0.2) -> void:
	var rows: int = int(ceil(rect.size.y / cell.y))
	var cols: int = int(ceil(rect.size.x / cell.x)) + 1
	for row_i in range(rows):
		for col_i in range(cols):
			var offset_x: float = (cell.x * 0.5 if (row_i & 1) == 1 else 0.0)
			var x: float = rect.position.x + float(col_i) * cell.x + offset_x - cell.x * 0.5
			var y: float = rect.position.y + float(row_i) * cell.y
			var w: float = minf(cell.x - 2.0, rect.end.x - x)
			var h: float = minf(cell.y - 2.0, rect.end.y - y)
			if x < rect.position.x - 1.0 or w < 4.0:
				continue
			var x0: float = maxf(x, rect.position.x)
			var ww: float = minf(x + w, rect.end.x) - x0
			var tone: float = h01(seed_id, row_i * 109 + col_i * 27)
			var slab: Color = base_col.lerp(base_col.lightened(0.15), tone * 0.5).lerp(base_col.darkened(0.12), (1.0 - tone) * 0.4)
			var r := Rect2(x0, y, ww, h)
			ci.draw_rect(Rect2(r.position - Vector2(1.0, 1.0), r.size + Vector2(2.0, 2.0)), with_a(INK, 0.5))
			ci.draw_rect(r, slab)
			ci.draw_line(r.position + Vector2(1.0, 0.5), Vector2(r.end.x - 0.5, r.position.y + 0.5), with_a(slab.lightened(0.3), 0.5), 1.0)
			ci.draw_line(Vector2(r.position.x + 0.5, r.end.y - 0.5), Vector2(r.end.x, r.end.y - 0.5), with_a(INK, 0.55), 1.0)
			if h01(seed_id, row_i * 131 + col_i * 43) < moss:
				ci.draw_line(Vector2(r.position.x + ww * 0.3, r.position.y - 0.4), Vector2(r.position.x + ww * 0.3 + 2.5, r.position.y + 1.0), with_a(MOSS_LIGHT, 0.55), 1.4)


## 麻布/宣纸纹理：在 rect 内撒细纤维与斑点（供纸张、草人、招牌使用）。
static func draw_weave(ci: CanvasItem, rect: Rect2, base_col: Color, line_col: Color, seed_id: int, step: int = 4, alpha: float = 0.16) -> void:
	var y: float = rect.position.y + 1.0
	var idx: int = 0
	while y < rect.end.y:
		ci.draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), with_a(line_col, alpha), 1.0)
		y += float(step)
		idx += 1
	var x: float = rect.position.x + 1.0
	while x < rect.end.x:
		ci.draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), with_a(line_col, alpha * 0.7), 1.0)
		x += float(step + 1)
	for i in range(int(rect.size.x * rect.size.y / 90.0)):
		var px: float = rect.position.x + h01(seed_id, i * 3 + 1) * rect.size.x
		var py: float = rect.position.y + h01(seed_id, i * 3 + 2) * rect.size.y
		ci.draw_circle(Vector2(px, py), 0.9, with_a(base_col.darkened(0.3), 0.28 + 0.2 * h01(seed_id, i * 3 + 3)))


## 横向分层柔和渐变带（用于前景雾/暗角，alpha 从 a0 到 a1）。
static func draw_vgrad_strip(ci: CanvasItem, rect: Rect2, col0: Color, col1: Color, flip: bool = false) -> void:
	var c := PackedColorArray([col0, col0, col1, col1])
	if flip:
		c = PackedColorArray([col1, col1, col0, col0])
	ci.draw_polygon(quad(rect), c)


## 贴图椭圆斑块：单条 polygon 命令（内圈不透明 → 外圈 alpha 0 柔边），UV 按世界坐标平铺。
## 用于草地/青苔/泥地/石板/水面等大区域，避免逐格绘制产生的重复感。
static func tex_ellipse(ci: CanvasItem, tex: Texture2D, center: Vector2, rx: float, ry: float, modulate: Color, tile: float = 128.0, soft: float = 0.36, seed_id: int = 0, n: int = 28, uv_offset: Vector2 = Vector2.ZERO) -> void:
	if tex == null or rx <= 0.0 or ry <= 0.0 or modulate.a <= 0.004:
		return
	var inner_scale: float = 1.0 - clampf(soft, 0.02, 0.9)
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for i in range(n):
		var a: float = TAU * float(i) / float(n)
		var wob: float = 1.0
		var wob2: float = 1.0
		if seed_id != 0:
			wob = 1.0 + 0.05 * hs(seed_id, i) * (0.5 + 0.5 * float(i % 2))
			wob2 = 1.0 + 0.08 * hs(seed_id, i + 97)
		inner.append(center + Vector2(cos(a) * rx * inner_scale * wob, sin(a) * ry * inner_scale * wob))
		outer.append(center + Vector2(cos(a) * rx * wob2, sin(a) * ry * wob2))
	# 内圈：整块不透明
	var in_cols := PackedColorArray()
	var in_uvs := PackedVector2Array()
	for i in range(n):
		in_cols.append(modulate)
		in_uvs.append((inner[i] + uv_offset) / tile)
	ci.draw_polygon(inner, in_cols, in_uvs, tex)
	# 外圈：每段拆成两个三角形，由内圈不透明渐隐到外圈 alpha 0
	var col_in := modulate
	var col_out := Color(modulate.r, modulate.g, modulate.b, 0.0)
	for i in range(n):
		var j: int = (i + 1) % n
		var pi: Vector2 = inner[i]
		var pj: Vector2 = inner[j]
		var qj: Vector2 = outer[j]
		var qi: Vector2 = outer[i]
		ci.draw_polygon(PackedVector2Array([pi, pj, qj]), PackedColorArray([col_in, col_in, col_out]),
			PackedVector2Array([(pi + uv_offset) / tile, (pj + uv_offset) / tile, (qj + uv_offset) / tile]), tex)
		ci.draw_polygon(PackedVector2Array([pi, qj, qi]), PackedColorArray([col_in, col_out, col_out]),
			PackedVector2Array([(pi + uv_offset) / tile, (qj + uv_offset) / tile, (qi + uv_offset) / tile]), tex)


## 贴图多边形（UV 按世界坐标平铺，单色 modulate，凸四边形拆两个三角形更稳）。
static func tex_poly(ci: CanvasItem, tex: Texture2D, pts: PackedVector2Array, modulate: Color, tile: float = 128.0, uv_offset: Vector2 = Vector2.ZERO) -> void:
	if tex == null:
		return
	if pts.size() == 4:
		for tri in [[pts[0], pts[1], pts[2]], [pts[0], pts[2], pts[3]]]:
			var tp := PackedVector2Array(tri)
			ci.draw_polygon(tp, PackedColorArray([modulate, modulate, modulate]),
				PackedVector2Array([(tp[0] + uv_offset) / tile, (tp[1] + uv_offset) / tile, (tp[2] + uv_offset) / tile]), tex)
		return
	if pts.size() < 3:
		return
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for i in range(pts.size()):
		cols.append(modulate)
		uvs.append((pts[i] + uv_offset) / tile)
	ci.draw_polygon(pts, cols, uvs, tex)


## 两点之间按步长采样（沿折线），返回 [{pos, dir}]。
static func walk_polyline(pts: Array, step: float, start_offset: float = 0.0) -> Array:
	var out: Array = []
	if pts.size() < 2 or step <= 0.0:
		return out
	var acc: float = -start_offset
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg: Vector2 = b - a
		var length: float = seg.length()
		if length < 0.01:
			continue
		var dir: Vector2 = seg / length
		var d: float = acc
		while d < length:
			if d >= 0.0:
				out.append({"pos": a + dir * d, "dir": dir})
			d += step
		acc = d - length
	return out


## 用贴图按网格铺满椭圆范围（带柔边裁切）：cell 需整除 tile_size，且网格对齐到 cell 整数倍。
## 贴图档位缺失时不调用（调用方走程序化回退）。
static func draw_tex_ellipse(ci: CanvasItem, tex: Texture2D, center: Vector2, rx: float, ry: float, modulate: Color, cell: float = 32.0, tile_size: float = 128.0, soft: float = 0.26) -> void:
	if tex == null or rx <= 0.0 or ry <= 0.0:
		return
	var x0: float = floorf((center.x - rx) / cell) * cell
	var y0: float = floorf((center.y - ry) / cell) * cell
	var x: float = x0
	while x < center.x + rx:
		var y: float = y0
		while y < center.y + ry:
			var cx: float = x + cell * 0.5
			var cy: float = y + cell * 0.5
			var ex: float = (cx - center.x) / rx
			var ey: float = (cy - center.y) / ry
			var d: float = sqrt(ex * ex + ey * ey)
			if d < 1.0:
				var edge: float = clampf((1.0 - d) / soft, 0.0, 1.0)
				var a: float = modulate.a * edge
				if a > 0.012:
					var src_x: float = fposmod(x, tile_size)
					var src_y: float = fposmod(y, tile_size)
					var w: float = minf(cell, tile_size - src_x)
					var h: float = minf(cell, tile_size - src_y)
					ci.draw_texture_rect_region(tex, Rect2(x, y, w, h), Rect2(src_x, src_y, w, h), Color(modulate.r, modulate.g, modulate.b, a))
			y += cell
		x += cell


## 用贴图按网格铺满矩形（可选柔边）。src 对齐世界坐标。
static func draw_tex_rect(ci: CanvasItem, tex: Texture2D, rect: Rect2, modulate: Color, cell: float = 32.0, tile_size: float = 128.0) -> void:
	if tex == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var x: float = floorf(rect.position.x / cell) * cell
	while x < rect.end.x:
		var y: float = floorf(rect.position.y / cell) * cell
		while y < rect.end.y:
			var rx0: float = maxf(x, rect.position.x)
			var ry0: float = maxf(y, rect.position.y)
			var rx1: float = minf(x + cell, rect.end.x)
			var ry1: float = minf(y + cell, rect.end.y)
			if rx1 - rx0 > 0.5 and ry1 - ry0 > 0.5:
				var src_x: float = fposmod(rx0, tile_size)
				var src_y: float = fposmod(ry0, tile_size)
				var w: float = minf(rx1 - rx0, tile_size - src_x)
				var h: float = minf(ry1 - ry0, tile_size - src_y)
				# 若贴图不够一格（例如小贴图），直接用整图缩放
				if w > 0.5 and h > 0.5:
					ci.draw_texture_rect_region(tex, Rect2(rx0, ry0, w, h), Rect2(src_x, src_y, w, h), modulate)
			y += cell
		x += cell


## 圆角/暗底标签牌（细金线 + 墨色渐层），返回牌面 Rect2。
static func draw_label_plate(ci: CanvasItem, center: Vector2, w: float, h: float, col: Color, line_col: Color, alpha: float = 0.62) -> Rect2:
	var r := Rect2(center.x - w * 0.5, center.y - h * 0.5, w, h)
	ci.draw_rect(r, with_a(col, alpha))
	# 上下渐层
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, h * 0.45), with_a(col.lightened(0.12), alpha * 0.5))
	# 细线描边 + 四角短金线
	ci.draw_rect(r, with_a(line_col, 0.42), false, 1.0)
	var c_len: float = minf(8.0, h * 0.5)
	for corner in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var dx: float = 1.0 if corner.x <= center.x else -1.0
		var dy: float = 1.0 if corner.y <= center.y else -1.0
		ci.draw_line(corner, corner + Vector2(c_len * dx, 0.0), with_a(line_col, 0.85), 1.4, true)
		ci.draw_line(corner, corner + Vector2(0.0, c_len * dy), with_a(line_col, 0.85), 1.4, true)
	return r


## 毛笔字迹：按“字”的布局生成短横、竖、撇、点，模拟手写（不依赖字体；标签用系统楷体另行绘制）。
static func draw_brush_text(ci: CanvasItem, origin: Vector2, width: float, line_count: int, char_size: float, ink: Color, seed_id: int, vertical: bool = false) -> void:
	if vertical:
		var col_x: float = origin.x
		var col_i: int = 0
		while col_x < origin.x + width:
			var y: float = origin.y
			var rows: int = line_count
			for r in range(rows):
				_draw_fake_char(ci, Vector2(col_x, y), char_size, ink, seed_id + col_i * 37 + r * 7)
				y += char_size * 1.18
			col_x += char_size * 1.25
			col_i += 1
	else:
		for l in range(line_count):
			var y2: float = origin.y + float(l) * char_size * 1.35
			var x: float = origin.x
			var chars: int = int(maxf(1.0, width / (char_size * 1.08)))
			for c in range(chars):
				_draw_fake_char(ci, Vector2(x, y2), char_size, ink, seed_id + l * 53 + c * 11)
				x += char_size * 1.08


static func _draw_fake_char(ci: CanvasItem, top_left: Vector2, size: float, ink: Color, seed_id: int) -> void:
	var s: float = size
	var strokes: int = 4 + int(h01(seed_id, 1) * 3.99)
	for k in range(strokes):
		var kind: float = h01(seed_id, k * 5 + 2)
		var ax: float = top_left.x + s * (0.12 + 0.72 * h01(seed_id, k * 7 + 3))
		var ay: float = top_left.y + s * (0.12 + 0.72 * h01(seed_id, k * 11 + 4))
		var col: Color = with_a(ink, ink.a * (0.68 + 0.32 * h01(seed_id, k * 13 + 5)))
		if kind < 0.42:
			# 横
			var len_h: float = s * (0.3 + 0.36 * h01(seed_id, k * 17 + 6))
			ci.draw_line(Vector2(ax, ay), Vector2(ax + len_h, ay + s * 0.04), col, 1.3, true)
		elif kind < 0.72:
			# 竖 / 撇
			var len_v: float = s * (0.32 + 0.32 * h01(seed_id, k * 19 + 7))
			ci.draw_line(Vector2(ax, ay), Vector2(ax - s * 0.08 + s * 0.16 * h01(seed_id, k * 23), ay + len_v), col, 1.3, true)
		elif kind < 0.9:
			# 点
			ci.draw_circle(Vector2(ax, ay), s * 0.075, col)
		else:
			# 折
			ci.draw_polyline(PackedVector2Array([Vector2(ax, ay), Vector2(ax + s * 0.24, ay + s * 0.02), Vector2(ax + s * 0.22, ay + s * 0.24)]), col, 1.2, true)
