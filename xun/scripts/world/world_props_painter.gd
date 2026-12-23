extends RefCounted
## 大世界物件的程序化精细回退绘制（贴图缺失时使用，绝不回退到色块平涂）。
## 尺寸与 art 代理贴图锚点约定一致：房屋脚点居中、祠堂 (208,224) 对应 416×240 等。
## 仅被 scripts/world 以 preload 静态调用。

const U := preload("res://scripts/world/world_paint_util.gd")


static func _strip_quad(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	# 凸四边形拆两个三角形（绕序一致），避免自交/凹陷导致的三角化失败
	ci.draw_colored_polygon(PackedVector2Array([a, b, c]), col)
	ci.draw_colored_polygon(PackedVector2Array([a, c, d]), col)


static func _fake_text(ci: CanvasItem, font: Font, center: Vector2, text: String, size: int, col: Color) -> void:
	if text == "":
		return
	if font != null:
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		ci.draw_string(font, Vector2(center.x - w * 0.5, center.y + float(size) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	else:
		U.draw_brush_text(ci, center - Vector2(text.length() * float(size) * 0.5, float(size) * 0.5), float(text.length()) * float(size), 1, float(size) * 0.8, col, 77)


# ——————————————————————————————— 墙面/砖石基础 ———————————————————————————————

static func plaster_wall(ci: CanvasItem, r: Rect2, base: Color, seed_id: int) -> void:
	U.vgrad_rect4(ci, r, base, base.darkened(0.24))
	for i in range(12):
		var px: float = r.position.x + U.h01(seed_id, i * 3 + 1) * r.size.x
		var py: float = r.position.y + U.h01(seed_id, i * 3 + 2) * r.size.y
		var rx: float = 7.0 + 24.0 * U.h01(seed_id, i * 3 + 3)
		var ry: float = 5.0 + 15.0 * U.h01(seed_id, i * 5 + 1)
		U.soft_ellipse(ci, Vector2(px, py), rx, ry, U.with_a(base.darkened(0.28), 0.34), 2)
	for i in range(7):
		var x: float = r.position.x + U.h01(seed_id, 100 + i) * r.size.x
		var l: float = 8.0 + 30.0 * U.h01(seed_id, 120 + i)
		ci.draw_line(Vector2(x, r.position.y), Vector2(x + U.hs(seed_id, 140 + i) * 2.5, r.position.y + l), U.with_a(base.darkened(0.42), 0.42), 1.4, true)
	for i in range(3):
		var a := Vector2(r.position.x + U.h01(seed_id, 200 + i) * r.size.x, r.position.y + 3.0)
		var pts := PackedVector2Array([a])
		for k in range(4):
			a += Vector2(U.hs(seed_id, 220 + i * 7 + k) * 6.0, 7.0 + 6.0 * U.h01(seed_id, 240 + i * 7 + k))
			pts.append(a)
		ci.draw_polyline(pts, U.with_a(U.INK, 0.55), 1.2, true)
	# 露砖斑块
	for i in range(2):
		var br := Rect2(r.position.x + U.h01(seed_id, 300 + i) * maxf(1.0, r.size.x - 26.0), r.position.y + (0.25 + 0.4 * U.h01(seed_id, 310 + i)) * r.size.y, 22.0, 13.0)
		ci.draw_rect(br, U.with_a(U.with_a(base, 0.0).blend(Color(0.38, 0.26, 0.2, 0.75)), 0.8))
		for k in range(3):
			ci.draw_line(Vector2(br.position.x, br.position.y + 4.0 + float(k) * 4.0), Vector2(br.end.x, br.position.y + 4.0 + float(k) * 4.0), U.with_a(U.INK, 0.35), 1.0)
		ci.draw_line(Vector2(br.position.x + 11.0, br.position.y), Vector2(br.position.x + 11.0, br.end.y), U.with_a(U.INK, 0.35), 1.0)


static func brick_plinth(ci: CanvasItem, r: Rect2, col: Color, seed_id: int, moss: float = 0.4) -> void:
	ci.draw_rect(r, col.darkened(0.3))
	var bh: float = 7.0
	var bw: float = 15.0
	var rows: int = int(ceil(r.size.y / bh))
	for row_i in range(rows):
		var y: float = r.position.y + float(row_i) * bh
		var hh: float = minf(bh - 1.0, r.end.y - y)
		if hh <= 0.5:
			break
		var off: float = bw * 0.5 if (row_i & 1) == 1 else 0.0
		var x: float = r.position.x - off
		var col_i: int = 0
		while x < r.end.x:
			if U.h01(seed_id, row_i * 37 + col_i * 3) > 0.1:
				var x0: float = maxf(x, r.position.x)
				var x1: float = minf(x + bw - 1.2, r.end.x)
				if x1 - x0 > 2.0:
					var tone: float = U.h01(seed_id, row_i * 41 + col_i * 5)
					var bcol: Color = U.mix(col, col.lightened(0.22), tone * 0.55).darkened(0.06 + 0.12 * float(row_i % 2))
					ci.draw_rect(Rect2(x0, y, x1 - x0, hh), bcol)
					ci.draw_line(Vector2(x0, y + 0.6), Vector2(x1, y + 0.6), U.with_a(bcol.lightened(0.34), 0.34), 1.0)
					ci.draw_line(Vector2(x0, y + hh - 0.4), Vector2(x1, y + hh - 0.4), U.with_a(U.INK, 0.5), 1.0)
			x += bw
			col_i += 1
	ci.draw_rect(Rect2(r.position.x - 2.0, r.position.y - 3.2, r.size.x + 4.0, 3.6), col.lightened(0.18))
	ci.draw_line(Vector2(r.position.x - 2.0, r.position.y - 3.2), Vector2(r.end.x + 2.0, r.position.y - 3.2), U.with_a(U.MOON.lerp(U.TEAL, 0.5), 0.3), 1.0)
	if moss > 0.0:
		var n: int = int(r.size.x * moss * 0.14) + 1
		for i in range(n):
			var mx: float = r.position.x + U.h01(seed_id, 500 + i) * r.size.x
			var my: float = r.end.y - 1.0 - U.h01(seed_id, 520 + i) * r.size.y * 0.55
			U.fill_ellipse(ci, Vector2(mx, my), 3.0 + 4.0 * U.h01(seed_id, 540 + i), 1.8 + 2.0 * U.h01(seed_id, 560 + i), U.with_a(U.MOSS, 0.55), 8)


static func wood_post(ci: CanvasItem, x: float, top: float, bottom: float, width: float, col: Color = U.WOOD) -> void:
	ci.draw_rect(Rect2(x - width * 0.5, top, width, bottom - top), col)
	ci.draw_rect(Rect2(x - width * 0.5, top, width * 0.34, bottom - top), col.darkened(0.3))
	ci.draw_line(Vector2(x + width * 0.16, top + 2.0), Vector2(x + width * 0.16, bottom - 2.0), U.with_a(col.lightened(0.34), 0.6), 1.0)
	for i in range(3):
		ci.draw_line(Vector2(x - width * 0.2, top + (bottom - top) * (0.2 + 0.27 * float(i))), Vector2(x + width * 0.22, top + (bottom - top) * (0.2 + 0.27 * float(i))), U.with_a(col.darkened(0.4), 0.5), 1.0)
	# 石鼓柱础
	var base_w: float = width + 5.0
	ci.draw_rect(Rect2(x - base_w * 0.5, bottom - 5.0, base_w, 5.0), U.STONE)
	ci.draw_line(Vector2(x - base_w * 0.5, bottom - 5.0), Vector2(x + base_w * 0.5, bottom - 5.0), U.with_a(U.STONE_LIGHT, 0.6), 1.0)
	ci.draw_rect(Rect2(x - base_w * 0.5, bottom - 1.4, base_w, 1.4), U.STONE_DARK)


static func lattice_window(ci: CanvasItem, r: Rect2, warm: bool, seed_id: int) -> void:
	# 外框木 + 窗内暖光/冷暗 + 木格窗棂
	if warm:
		var pulse: float = 0.85 + 0.15 * U.h01(seed_id, 9)
		ci.draw_rect(r, U.mix(Color(0.56, 0.38, 0.17), Color(0.86, 0.63, 0.3), pulse))
		U.soft_ellipse(ci, r.get_center() + Vector2(0.0, r.size.y * 0.15), r.size.x * 0.5, r.size.y * 0.45, Color(0.98, 0.8, 0.42, 0.55), 3)
		# 窗纸残破处
		U.fill_ellipse(ci, r.position + Vector2(r.size.x * 0.72, r.size.y * 0.26), 4.0, 3.0, Color(0.4, 0.28, 0.14, 0.55), 8)
		U.fill_ellipse(ci, r.position + Vector2(r.size.x * 0.24, r.size.y * 0.72), 3.0, 2.2, Color(0.4, 0.28, 0.14, 0.5), 8)
	else:
		ci.draw_rect(r, Color(0.055, 0.07, 0.08, 1.0))
		U.fill_ellipse(ci, r.get_center() + Vector2(3.0, 2.0), r.size.x * 0.32, r.size.y * 0.3, Color(0.09, 0.12, 0.14, 0.8), 10)
	# 窗格：横竖棂条 + 回纹小格
	var frame: Color = Color(0.3, 0.22, 0.15, 1.0)
	var col_n: int = maxi(3, int(r.size.x / 7.0))
	var row_n: int = maxi(3, int(r.size.y / 7.0))
	for i in range(1, col_n):
		var x: float = r.position.x + r.size.x * float(i) / float(col_n)
		ci.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), frame, 1.5)
		ci.draw_line(Vector2(x + 0.8, r.position.y), Vector2(x + 0.8, r.end.y), U.with_a(frame.lightened(0.35), 0.5), 0.8)
	for j in range(1, row_n):
		var y: float = r.position.y + r.size.y * float(j) / float(row_n)
		ci.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), frame, 1.5)
		ci.draw_line(Vector2(r.position.x, y + 0.8), Vector2(r.end.x, y + 0.8), U.with_a(frame.lightened(0.35), 0.5), 0.8)
	# 内框横档
	ci.draw_rect(Rect2(r.position.x, r.position.y + r.size.y * 0.5 - 1.6, r.size.x, 3.2), frame.darkened(0.12))
	# 外框与窗台
	ci.draw_rect(r.grow(2.6), frame.darkened(0.2), false, 3.0)
	ci.draw_rect(Rect2(r.position.x - 4.0, r.end.y + 1.5, r.size.x + 8.0, 3.6), U.WOOD_LIGHT.darkened(0.1))
	ci.draw_line(Vector2(r.position.x - 4.0, r.end.y + 1.5), Vector2(r.end.x + 4.0, r.end.y + 1.5), U.with_a(U.WOOD_LIGHT.lightened(0.35), 0.6), 1.0)


static func door_leaf(ci: CanvasItem, r: Rect2, col: Color = U.RED_CLOTH.darkened(0.22), seed_id: int = 1, ajar: bool = false) -> void:
	# 木门扇：竖板 + 铜钉 + 门环
	ci.draw_rect(r, col.darkened(0.42))
	var mid: float = r.position.x + r.size.x * 0.5
	for side in [0, 1]:
		var leaf: Rect2 = Rect2(r.position.x + 1.0 + (mid - r.position.x - 1.0) * float(side), r.position.y + 1.0, mid - r.position.x - 2.0, r.size.y - 2.0)
		if ajar and side == 1:
			ci.draw_rect(leaf, Color(0.03, 0.035, 0.04, 1.0))
			ci.draw_rect(Rect2(leaf.position.x, leaf.position.y, 4.0, leaf.size.y), col.darkened(0.5))
		else:
			ci.draw_rect(leaf, col)
			# 竖木纹
			var n: int = int(leaf.size.x / 4.0)
			for i in range(1, n):
				var x: float = leaf.position.x + float(i) * leaf.size.x / float(maxi(1, n))
				ci.draw_line(Vector2(x, leaf.position.y), Vector2(x, leaf.end.y), U.with_a(col.darkened(0.4), 0.5), 1.0)
				ci.draw_line(Vector2(x + 0.7, leaf.position.y), Vector2(x + 0.7, leaf.end.y), U.with_a(col.lightened(0.16), 0.25), 0.8)
			# 上下横抹头
			ci.draw_rect(Rect2(leaf.position.x, leaf.position.y + 2.0, leaf.size.x, 3.0), col.lightened(0.12))
			ci.draw_rect(Rect2(leaf.position.x, leaf.end.y - 5.5, leaf.size.x, 3.2), col.lightened(0.08))
			# 门钉（3 列 × 4 行铜钉）
			for i in range(3):
				for j in range(4):
					var px: float = leaf.position.x + leaf.size.x * (0.22 + 0.28 * float(i))
					var py: float = leaf.position.y + leaf.size.y * (0.14 + 0.22 * float(j))
					ci.draw_circle(Vector2(px, py), 1.5, U.GOLD.darkened(0.2))
					ci.draw_circle(Vector2(px - 0.4, py - 0.4), 0.6, U.GOLD.lightened(0.35))
			# 门环（铺首）
			var ring_c := Vector2(leaf.position.x + leaf.size.x * (0.72 if side == 0 else 0.28), leaf.position.y + leaf.size.y * 0.55)
			ci.draw_circle(ring_c, 3.2, U.GOLD.darkened(0.35))
			ci.draw_arc(ring_c + Vector2(0.0, 3.0), 3.6, 0.0, TAU, 12, U.GOLD.lightened(0.15), 1.4, true)
			ci.draw_circle(ring_c + Vector2(-0.8, -0.8), 1.0, U.GOLD.lightened(0.4))
		# 门扇中缝
	ci.draw_line(Vector2(mid, r.position.y + 1.0), Vector2(mid, r.end.y - 1.0), U.with_a(U.INK, 0.7), 1.4)
	# 门框
	ci.draw_rect(r.grow(3.0), U.WOOD_DARK, false, 3.2)
	ci.draw_line(Vector2(r.position.x - 3.4, r.position.y - 3.4), Vector2(r.end.x + 3.4, r.position.y - 3.4), U.with_a(U.WOOD_LIGHT, 0.8), 1.6)
	ci.draw_line(Vector2(r.position.x - 3.4, r.position.y - 3.4), Vector2(r.position.x - 3.4, r.end.y + 3.4), U.with_a(U.WOOD_LIGHT, 0.5), 1.2)


static func red_lantern(ci: CanvasItem, top: Vector2, scale_f: float = 1.0, sway: float = 0.0, lit: bool = true) -> void:
	# 灯笼：绳/挂钩 + 提梁 + 灯身 + 金箍 + 流苏
	var c: Vector2 = top + Vector2(sway * 0.4, 8.0 * scale_f)
	ci.draw_line(top, top + Vector2(sway, 3.0 * scale_f), Color(0.12, 0.1, 0.09, 1.0), 1.4)
	if lit:
		U.soft_circle(ci, c, 26.0 * scale_f, Color(0.95, 0.62, 0.28, 0.22), 3, 16)
	ci.draw_rect(Rect2(c.x - 5.0 * scale_f, c.y - 10.0 * scale_f, 10.0 * scale_f, 3.0 * scale_f), U.WOOD_DARK)
	U.fill_ellipse(ci, c, 8.5 * scale_f, 10.5 * scale_f, U.RED_BRIGHT.darkened(0.2), 16)
	U.fill_ellipse(ci, c + Vector2(-2.0 * scale_f - sway * 0.05, -2.0 * scale_f), 4.0 * scale_f, 6.0 * scale_f, U.with_a(U.LAMP.lightened(0.1), 0.75), 10)
	U.fill_ellipse(ci, c + Vector2(2.8 * scale_f, 1.5 * scale_f), 3.6 * scale_f, 7.0 * scale_f, U.with_a(U.WINE.darkened(0.3), 0.6), 10)
	for i in range(3):
		ci.draw_line(c + Vector2(-6.0 + 6.0 * float(i), -9.0) * scale_f, c + Vector2(-6.0 + 6.0 * float(i), 9.0) * scale_f, U.with_a(U.INK, 0.35), 1.0)
	ci.draw_rect(Rect2(c.x - 5.0 * scale_f, c.y - 11.0 * scale_f, 10.0 * scale_f, 2.2 * scale_f), U.GOLD.darkened(0.15))
	ci.draw_rect(Rect2(c.x - 4.4 * scale_f, c.y + 9.0 * scale_f, 8.8 * scale_f, 2.2 * scale_f), U.GOLD.darkened(0.15))
	# 流苏
	for i in range(4):
		var fx: float = c.x - 3.0 * scale_f + float(i) * 2.0 * scale_f
		ci.draw_line(Vector2(fx, c.y + 11.0 * scale_f), Vector2(fx + sway * 0.3, c.y + (19.0 + 2.5 * float(i % 2)) * scale_f), U.with_a(U.WINE.lightened(0.15), 0.9), 1.2)


static func _eave_drips(ci: CanvasItem, a: Vector2, b: Vector2, seed_id: int, col: Color) -> void:
	# 檐口滴水瓦：沿檐口排半圆瓦头 + 高光
	var length: float = a.distance_to(b)
	var n: int = maxi(2, int(length / 8.0))
	var dir: Vector2 = (b - a) / maxf(1.0, length)
	for i in range(n):
		var p: Vector2 = a + dir * (float(i) + 0.5) * length / float(n)
		var broken: bool = U.h01(seed_id, i * 13) < 0.08
		if broken:
			continue
		U.fill_ellipse(ci, p + Vector2(0.0, 1.6), 3.0, 2.6, col.darkened(0.25), 8)
		ci.draw_line(p + Vector2(-2.2, 0.4), p + Vector2(2.2, 0.4), U.with_a(col.lightened(0.34), 0.55), 1.0)
		if U.h01(seed_id, i * 17 + 1) > 0.6:
			ci.draw_line(p + Vector2(0.0, 3.6), p + Vector2(0.0, 6.0), U.with_a(U.STONE_LIGHT, 0.35), 1.0)


# ——————————————————————————————— 旧屋 / 祠堂 ———————————————————————————————

static func old_house(ci: CanvasItem, foot: Vector2, w: float, h: float, variant: int, warm: bool, font: Font = null) -> void:
	var seed_id: int = 31 + variant * 17
	var left: float = foot.x - w * 0.5
	var right: float = foot.x + w * 0.5
	var wall_top: float = foot.y - h
	var roof_h: float = h * 0.64
	var roof_top: float = wall_top - roof_h
	# 披屋（variant 0 / 3 在右侧；1 在左侧）
	var shed_left: bool = variant == 1
	var has_shed: bool = variant == 0 or variant == 1 or variant == 3
	var shed_w: float = w * 0.24
	if has_shed:
		var sx0: float = left - shed_w if shed_left else right
		var sx1: float = left if shed_left else right + shed_w
		var sy_top: float = wall_top + h * 0.16
		var shed_base: Color = Color(0.17, 0.2, 0.2, 1.0)
		ci.draw_rect(Rect2(sx0, sy_top, sx1 - sx0, foot.y - sy_top), shed_base)
		U.vgrad_rect4(ci, Rect2(sx0, sy_top, sx1 - sx0, foot.y - sy_top), shed_base.lightened(0.06), shed_base.darkened(0.3))
		for i in range(3):
			ci.draw_line(Vector2(sx0 + 3.0, sy_top + 6.0 + float(i) * 14.0), Vector2(sx1 - 3.0, sy_top + 6.0 + float(i) * 14.0), U.with_a(U.INK, 0.3), 1.0)
		# 披屋单坡瓦檐
		U.draw_tile_roof(ci, Vector2(sx0 - 4.0, sy_top - 16.0), Vector2(sx1 + 4.0, sy_top - 16.0), Vector2(sx1 + 6.0, sy_top + 2.0), Vector2(sx0 - 6.0, sy_top + 2.0), 3, maxi(3, int((sx1 - sx0) / 9.0)), Color(0.16, 0.19, 0.21, 1.0), seed_id + 5, 0.1)
		# 披屋门洞/杂物
		ci.draw_rect(Rect2(sx0 + 6.0, sy_top + 22.0, 12.0, foot.y - sy_top - 26.0), U.with_a(U.INK, 0.72))
		ci.draw_rect(Rect2(sx1 - 18.0, foot.y - 16.0, 12.0, 12.0), U.WOOD.darkened(0.2))
		ci.draw_line(Vector2(sx1 - 18.0, foot.y - 12.0), Vector2(sx1 - 6.0, foot.y - 12.0), U.with_a(U.WOOD_LIGHT, 0.5), 1.0)
	# 墙体
	var wall_rect := Rect2(left, wall_top, w, h)
	plaster_wall(ci, wall_rect, Color(0.33, 0.37, 0.36, 1.0), seed_id)
	# 两侧木柱
	wood_post(ci, left + 4.0, wall_top, foot.y, 6.0, U.WOOD.darkened(0.08))
	wood_post(ci, right - 4.0, wall_top, foot.y, 6.0, U.WOOD.darkened(0.08))
	# 墙裙砖石
	brick_plinth(ci, Rect2(left, foot.y - h * 0.3, w, h * 0.3), Color(0.34, 0.38, 0.39, 1.0), seed_id + 3, 0.7)
	# 檐下横枋
	ci.draw_rect(Rect2(left - 4.0, wall_top, w + 8.0, 7.0), U.WOOD.darkened(0.05))
	ci.draw_line(Vector2(left - 4.0, wall_top + 1.0), Vector2(right + 4.0, wall_top + 1.0), U.with_a(U.WOOD_LIGHT.lightened(0.2), 0.6), 1.2)
	ci.draw_line(Vector2(left - 4.0, wall_top + 7.0), Vector2(right + 4.0, wall_top + 7.0), U.with_a(U.INK, 0.7), 1.6)
	# 雀替（檐下小木托）
	for sx in [left + 5.0, right - 5.0]:
		var tri := PackedVector2Array([Vector2(sx, wall_top + 7.0), Vector2(sx + (8.0 if sx < foot.x else -8.0), wall_top + 7.0), Vector2(sx, wall_top + 15.0)])
		ci.draw_colored_polygon(tri, U.WOOD)
	# 门（偏左或居中）
	var door_w: float = minf(38.0, w * 0.2)
	var door_x: float = foot.x - w * 0.08 + (w * 0.14 if variant % 2 == 1 else 0.0)
	door_leaf(ci, Rect2(door_x - door_w * 0.5, foot.y - h * 0.64, door_w, h * 0.64 - 2.0), U.RED_CLOTH.darkened(0.26), seed_id, variant == 2)
	# 门槛石与台阶
	ci.draw_rect(Rect2(door_x - door_w * 0.5 - 5.0, foot.y - 3.0, door_w + 10.0, 4.0), U.STONE)
	ci.draw_line(Vector2(door_x - door_w * 0.5 - 5.0, foot.y - 3.0), Vector2(door_x + door_w * 0.5 + 5.0, foot.y - 3.0), U.with_a(U.STONE_LIGHT, 0.5), 1.0)
	ci.draw_rect(Rect2(door_x - door_w * 0.5 - 9.0, foot.y + 1.0, door_w + 18.0, 4.0), U.STONE.darkened(0.15))
	ci.draw_line(Vector2(door_x - door_w * 0.5 - 9.0, foot.y + 1.0), Vector2(door_x + door_w * 0.5 + 9.0, foot.y + 1.0), U.with_a(U.STONE_LIGHT, 0.4), 1.0)
	# 春联 / 褪色红纸条（门两侧）
	for side in [-1.0, 1.0]:
		var cx: float = door_x + side * (door_w * 0.5 + 6.0)
		var strip := Rect2(cx - 3.0, foot.y - h * 0.62, 6.0, h * 0.42)
		ci.draw_rect(strip, U.with_a(U.RED_CLOTH.darkened(0.08), 0.88))
		ci.draw_rect(Rect2(strip.position.x, strip.end.y - 6.0 + 4.0 * float(variant % 2), strip.size.x, 5.0 - 4.0 * float(variant % 2)), U.with_a(Color(0.45, 0.42, 0.34), 0.0))
		for k in range(4):
			ci.draw_line(Vector2(cx - 1.6, strip.position.y + 5.0 + float(k) * 8.0), Vector2(cx + 1.6, strip.position.y + 8.0 + float(k) * 8.0), U.with_a(U.GOLD.darkened(0.15), 0.55), 1.2)
	# 窗（左右各一，按 variant 决定亮灯）
	var win_y: float = wall_top + h * 0.26
	var win_w: float = 30.0
	var win_h: float = 24.0
	for side in [-1.0, 1.0]:
		var wx: float = foot.x + side * w * 0.3 - win_w * 0.5 + (w * 0.1 if variant == 2 else 0.0)
		if variant == 1 and side < 0.0:
			# 左窗改为木格告示栏
			var board := Rect2(wx - 2.0, win_y - 2.0, win_w + 4.0, win_h + 4.0)
			U.draw_planks(ci, board, false, U.WOOD_LIGHT.darkened(0.25), seed_id + 61, 6.0)
			ci.draw_rect(board.grow(1.5), U.WOOD_DARK, false, 2.0)
			ci.draw_rect(Rect2(wx + 3.0, win_y + 3.0, 13.0, 16.0), U.PAPER.darkened(0.08))
			U.draw_brush_text(ci, Vector2(wx + 5.0, win_y + 5.0), 11.0, 3, 3.6, U.with_a(U.INK, 0.8), seed_id + 70)
			continue
		var is_warm: bool = warm and (side < 0.0 or variant != 0)
		lattice_window(ci, Rect2(wx, win_y, win_w, win_h), is_warm, seed_id + int(side) + 5)
		# 木棂上挂的小物：草帘/风干物
		if variant == 2 and side > 0.0:
			ci.draw_rect(Rect2(wx - 4.0, win_y - 6.0, win_w + 8.0, 5.0), Color(0.5, 0.43, 0.24, 1.0))
			for k in range(8):
				ci.draw_line(Vector2(wx - 3.0 + float(k) * 4.7, win_y - 2.0), Vector2(wx - 3.0 + float(k) * 4.7, win_y + 3.0 + 2.0 * float(k % 2)), Color(0.42, 0.36, 0.2, 0.9), 1.4)
	# 挂灯笼 / 风干物（檐下）
	if warm or variant % 2 == 0:
		red_lantern(ci, Vector2(left + w * 0.2, wall_top + 8.0), 0.85, 2.0 * float(variant % 2), warm)
	if variant == 3:
		for k in range(3):
			var hx: float = foot.x + 14.0 + float(k) * 12.0
			var hy: float = wall_top + 10.0
			ci.draw_line(Vector2(hx, hy), Vector2(hx, hy + 5.0), U.with_a(U.INK, 0.6), 1.2)
			U.fill_ellipse(ci, Vector2(hx, hy + 9.0), 3.6, 5.4, Color(0.45, 0.34, 0.17, 1.0) if k != 1 else Color(0.5, 0.16, 0.14, 1.0), 8)
			ci.draw_line(Vector2(hx, hy + 5.0), Vector2(hx, hy + 7.0), U.with_a(U.INK, 0.5), 1.0)
	# 屋顶（梯形瓦面）
	var r_tl := Vector2(left - 12.0, roof_top)
	var r_tr := Vector2(right + 12.0, roof_top)
	var r_br := Vector2(right + 26.0, wall_top + 2.0)
	var r_bl := Vector2(left - 26.0, wall_top + 2.0)
	U.draw_tile_roof(ci, r_tl, r_tr, r_br, r_bl, 9, maxi(8, int(w / 7.0)), Color(0.17, 0.2, 0.22, 1.0), seed_id + 9, 0.075)
	# 翘角
	for side in [-1.0, 1.0]:
		var tip: Vector2 = Vector2(foot.x + side * (w * 0.5 + 26.0), wall_top + 2.0)
		var horn := PackedVector2Array([tip, tip + Vector2(side * 10.0, -9.0), tip + Vector2(-side * 6.0, 2.0)])
		ci.draw_colored_polygon(horn, Color(0.13, 0.16, 0.18, 1.0))
		ci.draw_line(tip, tip + Vector2(side * 10.0, -9.0), U.with_a(U.MOON.lerp(U.TEAL, 0.5), 0.35), 1.2)
	# 屋脊：压顶瓦条 + 脊兽/翘尾 + 破损
	ci.draw_rect(Rect2(r_tl.x - 2.0, r_tl.y - 4.0, r_tr.x - r_tl.x + 4.0, 4.5), Color(0.22, 0.25, 0.26, 1.0))
	ci.draw_line(Vector2(r_tl.x - 2.0, r_tl.y - 4.0), Vector2(r_tr.x + 2.0, r_tl.y - 4.0), U.with_a(U.MOON.lerp(U.TEAL, 0.55), 0.5), 1.2)
	for side in [-1.0, 1.0]:
		var endp: Vector2 = Vector2(foot.x + side * (w * 0.5 + 12.0), roof_top - 4.0)
		ci.draw_colored_polygon(PackedVector2Array([endp, endp + Vector2(side * 7.0, -8.0), endp + Vector2(side * 3.0, -6.0), endp + Vector2(-side * 2.0, 2.0)]), Color(0.2, 0.23, 0.24, 1.0))
	# 檐口瓦头
	_eave_drips(ci, r_bl + Vector2(2.0, 0.0), r_br + Vector2(-2.0, 0.0), seed_id + 21, Color(0.15, 0.18, 0.2, 1.0))
	# 檐下阴影
	ci.draw_rect(Rect2(left - 2.0, wall_top + 2.0, w + 4.0, 5.0), U.with_a(U.INK, 0.4))
	# 烟囱（variant 0/1）
	if variant == 0 or variant == 1:
		var chx: float = right - w * 0.24
		ci.draw_rect(Rect2(chx - 5.0, roof_top - h * 0.2, 10.0, h * 0.3), Color(0.22, 0.23, 0.22, 1.0))
		brick_plinth(ci, Rect2(chx - 5.0, roof_top - h * 0.2, 10.0, h * 0.3), Color(0.28, 0.26, 0.24, 1.0), seed_id + 30, 0.0)
		ci.draw_rect(Rect2(chx - 7.0, roof_top - h * 0.2 - 4.0, 14.0, 4.5), Color(0.2, 0.2, 0.19, 1.0))
	# 后记：墙根散落碎瓦/杂草/木桶
	for i in range(3):
		var dx: float = left + U.h01(seed_id, 800 + i) * w
		U.fill_ellipse(ci, Vector2(dx, foot.y + 3.0 + float(i % 2)), 5.0, 2.2, Color(0.2, 0.23, 0.24, 0.9), 8)


static func house_hall(ci: CanvasItem, foot: Vector2, font: Font = null) -> void:
	# 祠堂：重檐 + 匾额「祠堂」+ 双红灯笼 + 石阶 + 砖裙
	var seed_id: int = 7
	var w: float = 416.0
	var hh: float = 240.0
	var left: float = foot.x - 208.0
	# 阴影
	U.shadow_ellipse(ci, foot + Vector2(0.0, 8.0), w * 0.56, 26.0, 0.5)
	# 台基（3 层石台）
	ci.draw_rect(Rect2(left - 14.0, foot.y - 22.0, w + 28.0, 24.0), U.STONE_DARK)
	ci.draw_rect(Rect2(left - 10.0, foot.y - 26.0, w + 20.0, 10.0), U.STONE)
	ci.draw_line(Vector2(left - 10.0, foot.y - 26.0), Vector2(left + w + 10.0, foot.y - 26.0), U.with_a(U.STONE_LIGHT, 0.7), 1.5)
	for i in range(14):
		var sx: float = left + 6.0 + float(i) * (w - 12.0) / 13.0
		ci.draw_line(Vector2(sx, foot.y - 20.0), Vector2(sx, foot.y + 1.0), U.with_a(U.INK, 0.45), 1.2)
		U.fill_ellipse(ci, Vector2(sx, foot.y - 4.0 + 3.0 * U.h01(seed_id, i)), 4.0, 2.0, U.with_a(U.MOSS, 0.6), 6)
	# 中央石阶
	for i in range(4):
		ci.draw_rect(Rect2(foot.x - 46.0 + float(i) * 3.0, foot.y - 4.0 + float(i) * 3.5, 92.0 - float(i) * 6.0, 4.0), U.STONE.lightened(0.06 * float(i)))
		ci.draw_line(Vector2(foot.x - 46.0 + float(i) * 3.0, foot.y - 4.0 + float(i) * 3.5), Vector2(foot.x + 46.0 - float(i) * 3.0, foot.y - 4.0 + float(i) * 3.5), U.with_a(U.MOON.lerp(U.TEAL, 0.6), 0.35), 1.0)
	# 墙体（前廊 + 砖裙）
	var wall_top: float = foot.y - 132.0
	plaster_wall(ci, Rect2(left + 22.0, wall_top, w - 44.0, 110.0), Color(0.34, 0.38, 0.38, 1.0), seed_id)
	brick_plinth(ci, Rect2(left + 22.0, foot.y - 44.0, w - 44.0, 44.0), Color(0.35, 0.39, 0.4, 1.0), seed_id + 3, 0.6)
	# 廊柱 4 根
	for px in [left + 28.0, left + 106.0, foot.x + 108.0, left + w - 28.0]:
		wood_post(ci, px, wall_top - 14.0, foot.y - 8.0, 11.0, U.RED_CLOTH.darkened(0.42))
	# 门（三开间中门 + 侧窗）
	var door_r := Rect2(foot.x - 32.0, foot.y - 96.0, 64.0, 74.0)
	door_leaf(ci, door_r, U.RED_CLOTH.darkened(0.25), seed_id + 4, false)
	# 门上匾额小横披
	ci.draw_rect(Rect2(foot.x - 30.0, door_r.position.y - 12.0, 60.0, 10.0), Color(0.1, 0.09, 0.08, 1.0))
	ci.draw_rect(Rect2(foot.x - 30.0, door_r.position.y - 12.0, 60.0, 10.0), U.GOLD.darkened(0.2), false, 1.2)
	lattice_window(ci, Rect2(foot.x - 78.0, foot.y - 92.0, 34.0, 30.0), true, seed_id + 14)
	lattice_window(ci, Rect2(foot.x + 44.0, foot.y - 92.0, 34.0, 30.0), true, seed_id + 15)
	# 门两侧楹联
	for side in [-1.0, 1.0]:
		var cx: float = foot.x + side * 40.0
		ci.draw_rect(Rect2(cx - 3.0, door_r.position.y, 6.0, 66.0), U.with_a(U.RED_CLOTH.darkened(0.1), 0.9))
		for k in range(7):
			ci.draw_line(Vector2(cx - 1.6, door_r.position.y + 5.0 + float(k) * 8.4), Vector2(cx + 1.6, door_r.position.y + 8.0 + float(k) * 8.4), U.with_a(U.GOLD.darkened(0.1), 0.6), 1.2)
	# 下层屋檐
	var eave_top: float = wall_top - 46.0
	U.draw_tile_roof(ci, Vector2(left + 4.0, foot.y - 190.0), Vector2(left + w - 4.0, foot.y - 190.0), Vector2(left + w + 4.0, eave_top + 16.0), Vector2(left - 4.0, eave_top + 16.0), 6, 40, Color(0.15, 0.18, 0.2, 1.0), seed_id + 9, 0.06)
	_eave_drips(ci, Vector2(left - 4.0, eave_top + 16.0), Vector2(left + w + 4.0, eave_top + 16.0), seed_id + 19, Color(0.12, 0.15, 0.17, 1.0))
	# 檐下斗拱简化：一排小木块
	for i in range(21):
		var bx: float = left + 12.0 + float(i) * (w - 24.0) / 20.0
		ci.draw_rect(Rect2(bx - 4.0, eave_top + 17.0, 8.0, 5.0), U.WOOD.darkened(0.15))
		ci.draw_rect(Rect2(bx - 6.0, eave_top + 22.0, 12.0, 3.0), U.WOOD)
		ci.draw_line(Vector2(bx - 4.0, eave_top + 17.0), Vector2(bx + 4.0, eave_top + 17.0), U.with_a(U.WOOD_LIGHT, 0.55), 1.0)
	# 上层屋顶
	var up_tl := Vector2(left + 48.0, foot.y - 226.0)
	var up_tr := Vector2(left + w - 48.0, foot.y - 226.0)
	var up_br := Vector2(left + w - 10.0, foot.y - 186.0)
	var up_bl := Vector2(left + 10.0, foot.y - 186.0)
	U.draw_tile_roof(ci, up_tl, up_tr, up_br, up_bl, 5, 34, Color(0.16, 0.19, 0.21, 1.0), seed_id + 11, 0.06)
	_eave_drips(ci, up_bl, up_br, seed_id + 23, Color(0.12, 0.15, 0.17, 1.0))
	# 正脊 + 鸱吻
	ci.draw_rect(Rect2(up_tl.x - 6.0, up_tl.y - 8.0, up_tr.x - up_tl.x + 12.0, 7.0), Color(0.2, 0.23, 0.25, 1.0))
	ci.draw_line(Vector2(up_tl.x - 6.0, up_tl.y - 8.0), Vector2(up_tr.x + 6.0, up_tl.y - 8.0), U.with_a(U.MOON.lerp(U.TEAL, 0.55), 0.55), 1.4)
	for side in [-1.0, 1.0]:
		var ex: float = foot.x + side * (w * 0.5 - 48.0)
		var horn := PackedVector2Array([
			Vector2(ex, up_tl.y - 6.0), Vector2(ex + side * 16.0, up_tl.y - 22.0),
			Vector2(ex - side * 4.0, up_tl.y + 2.0),
		])
		ci.draw_colored_polygon(horn, Color(0.2, 0.23, 0.25, 1.0))
		ci.draw_polyline(horn, U.with_a(U.MOON.lerp(U.TEAL, 0.5), 0.4), 1.2, true)
	# 下层翘角
	for side in [-1.0, 1.0]:
		var tip: Vector2 = Vector2(foot.x + side * (w * 0.5 - 4.0), eave_top + 16.0)
		ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(side * 15.0, -12.0), tip + Vector2(-side * 6.0, 2.0)]), Color(0.14, 0.17, 0.19, 1.0))
	# 匾额「祠堂」
	var plaque := Rect2(foot.x - 52.0, foot.y - 176.0, 104.0, 30.0)
	ci.draw_rect(plaque.grow(4.0), U.WOOD_DARK)
	ci.draw_rect(plaque, Color(0.07, 0.06, 0.055, 1.0))
	ci.draw_rect(plaque.grow(1.0), U.GOLD.darkened(0.12), false, 2.0)
	ci.draw_rect(plaque.grow(4.0), U.GOLD.darkened(0.3), false, 1.2)
	for corner in [plaque.position, Vector2(plaque.end.x, plaque.position.y), Vector2(plaque.position.x, plaque.end.y), plaque.end]:
		ci.draw_circle(corner, 2.0, U.GOLD.darkened(0.05))
	_fake_text(ci, font, plaque.get_center() + Vector2(0.0, 1.0), "祠堂", 23, Color(0.87, 0.72, 0.42, 1.0))
	# 双红灯笼（挂在廊柱前）
	red_lantern(ci, Vector2(foot.x - 118.0, wall_top - 30.0), 1.5, 0.0, true)
	red_lantern(ci, Vector2(foot.x + 118.0, wall_top - 30.0), 1.5, 0.0, true)
	# 石阶前香炉/石狮
	for side in [-1.0, 1.0]:
		var bx: float = foot.x + side * 72.0
		U.shadow_ellipse(ci, Vector2(bx, foot.y + 9.0), 13.0, 5.0, 0.4)
		ci.draw_rect(Rect2(bx - 10.0, foot.y - 2.0, 20.0, 9.0), U.STONE_DARK)
		ci.draw_rect(Rect2(bx - 10.0, foot.y - 2.0, 20.0, 2.5), U.STONE_LIGHT.darkened(0.1))
		U.fill_ellipse(ci, Vector2(bx, foot.y - 12.0), 9.0, 12.0, U.STONE, 12)
		U.fill_ellipse(ci, Vector2(bx, foot.y - 24.0), 8.0, 7.0, U.STONE.lightened(0.08), 10)
		ci.draw_circle(Vector2(bx - 2.5, foot.y - 25.0), 1.2, U.with_a(U.INK, 0.8))
		ci.draw_circle(Vector2(bx + 2.5, foot.y - 25.0), 1.2, U.with_a(U.INK, 0.8))
		ci.draw_line(Vector2(bx - 4.0, foot.y - 19.0), Vector2(bx + 4.0, foot.y - 19.0), U.with_a(U.INK, 0.6), 1.2)


# ——————————————————————————————— 土地庙 ———————————————————————————————

static func shrine(ci: CanvasItem, foot: Vector2, font: Font = null) -> void:
	var seed_id: int = 53
	# 地面投影
	U.shadow_ellipse(ci, foot + Vector2(0.0, 2.0), 70.0, 20.0, 0.45)
	# 石台两层
	ci.draw_rect(Rect2(foot.x - 64.0, foot.y - 12.0, 128.0, 15.0), U.STONE_DARK)
	brick_plinth(ci, Rect2(foot.x - 64.0, foot.y - 12.0, 128.0, 15.0), Color(0.33, 0.35, 0.34, 1.0), seed_id, 0.8)
	ci.draw_rect(Rect2(foot.x - 50.0, foot.y - 22.0, 100.0, 11.0), U.STONE)
	ci.draw_line(Vector2(foot.x - 50.0, foot.y - 22.0), Vector2(foot.x + 50.0, foot.y - 22.0), U.with_a(U.STONE_LIGHT, 0.7), 1.2)
	# 庙身
	var body := Rect2(foot.x - 36.0, foot.y - 62.0, 72.0, 40.0)
	plaster_wall(ci, body, Color(0.36, 0.37, 0.34, 1.0), seed_id + 1)
	brick_plinth(ci, Rect2(body.position.x, body.end.y - 12.0, body.size.x, 12.0), Color(0.33, 0.35, 0.34, 1.0), seed_id + 2, 0.5)
	# 门洞与土地公牌位/神像
	ci.draw_rect(Rect2(foot.x - 13.0, foot.y - 52.0, 26.0, 30.0), Color(0.05, 0.045, 0.04, 1.0))
	ci.draw_rect(Rect2(foot.x - 13.0, foot.y - 52.0, 26.0, 30.0), U.WOOD_DARK, false, 2.0)
	U.fill_ellipse(ci, Vector2(foot.x, foot.y - 36.0), 7.0, 5.0, Color(0.52, 0.37, 0.2, 1.0), 10)
	U.fill_ellipse(ci, Vector2(foot.x, foot.y - 28.0), 8.5, 8.0, Color(0.58, 0.42, 0.24, 1.0), 10)
	U.fill_ellipse(ci, Vector2(foot.x, foot.y - 44.0), 5.5, 5.5, U.GOLD.darkened(0.25), 10)
	ci.draw_circle(Vector2(foot.x - 2.0, foot.y - 44.0), 0.9, Color(0.14, 0.1, 0.06, 1.0))
	ci.draw_circle(Vector2(foot.x + 2.0, foot.y - 44.0), 0.9, Color(0.14, 0.1, 0.06, 1.0))
	ci.draw_line(Vector2(foot.x - 3.0, foot.y - 40.0), Vector2(foot.x + 3.0, foot.y - 40.0), Color(0.16, 0.1, 0.06, 1.0), 1.2)
	# 香炉（三足石炉）
	U.shadow_ellipse(ci, Vector2(foot.x, foot.y - 17.0), 16.0, 4.0, 0.35)
	U.fill_ellipse(ci, Vector2(foot.x, foot.y - 24.0), 13.0, 8.0, U.STONE_DARK.lightened(0.15), 14)
	U.fill_ellipse(ci, Vector2(foot.x, foot.y - 26.0), 12.0, 5.0, U.STONE, 14)
	ci.draw_rect(Rect2(foot.x - 9.0, foot.y - 23.0, 18.0, 3.0), U.GOLD.darkened(0.35))
	for i in range(3):
		var sx: float = foot.x - 8.0 + float(i) * 8.0
		ci.draw_line(Vector2(sx, foot.y - 27.0), Vector2(sx + (float(i) - 1.0) * 1.5, foot.y - 40.0), Color(0.42, 0.27, 0.15, 1.0), 1.6)
		ci.draw_circle(Vector2(sx + (float(i) - 1.0) * 1.5, foot.y - 41.0), 1.8, U.LAMP)
		U.soft_circle(ci, Vector2(sx + (float(i) - 1.0) * 1.5, foot.y - 41.0), 6.0, Color(1.0, 0.66, 0.3, 0.5), 2, 8)
	# 供碗/橘子
	U.fill_ellipse(ci, Vector2(foot.x - 28.0, foot.y - 20.0), 5.0, 3.0, U.PAPER_DARK, 8)
	U.fill_ellipse(ci, Vector2(foot.x + 28.0, foot.y - 20.0), 4.0, 4.0, Color(0.72, 0.45, 0.16, 1.0), 8)
	# 翘檐瓦顶
	U.draw_tile_roof(ci, Vector2(foot.x - 22.0, foot.y - 84.0), Vector2(foot.x + 22.0, foot.y - 84.0), Vector2(foot.x + 64.0, foot.y - 58.0), Vector2(foot.x - 64.0, foot.y - 58.0), 4, 16, Color(0.15, 0.18, 0.2, 1.0), seed_id + 5, 0.07)
	_eave_drips(ci, Vector2(foot.x - 64.0, foot.y - 58.0), Vector2(foot.x + 64.0, foot.y - 58.0), seed_id + 6, Color(0.12, 0.15, 0.17, 1.0))
	# 屋檐翘角
	for side in [-1.0, 1.0]:
		var tip := Vector2(foot.x + side * 64.0, foot.y - 58.0)
		ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(side * 13.0, -11.0), tip + Vector2(-side * 5.0, 2.0)]), Color(0.14, 0.17, 0.19, 1.0))
		ci.draw_line(tip, tip + Vector2(side * 13.0, -11.0), U.with_a(U.MOON.lerp(U.TEAL, 0.5), 0.45), 1.2)
	# 正脊与宝顶
	ci.draw_rect(Rect2(foot.x - 24.0, foot.y - 89.0, 48.0, 5.0), Color(0.2, 0.23, 0.25, 1.0))
	U.fill_ellipse(ci, Vector2(foot.x, foot.y - 94.0), 4.5, 6.0, U.GOLD.darkened(0.15), 10)
	U.fill_ellipse(ci, Vector2(foot.x, foot.y - 101.0), 2.4, 3.0, U.GOLD.lightened(0.1), 8)
	# 红布条（两侧系挂）
	for side in [-1.0, 1.0]:
		var top := Vector2(foot.x + side * 22.0, foot.y - 84.0)
		ci.draw_polyline(PackedVector2Array([top, top + Vector2(side * 3.0, 8.0), top + Vector2(side * 1.0, 18.0), top + Vector2(side * 3.0, 26.0)]), U.with_a(U.RED_CLOTH.lightened(0.08), 0.95), 2.6, true)
		ci.draw_line(top + Vector2(side * 1.0, 18.0), top + Vector2(side * 1.0, 22.0), U.with_a(U.GOLD, 0.8), 1.0)
	# 小匾
	ci.draw_rect(Rect2(foot.x - 19.0, foot.y - 56.0, 38.0, 11.0), Color(0.08, 0.07, 0.06, 1.0))
	ci.draw_rect(Rect2(foot.x - 19.0, foot.y - 56.0, 38.0, 11.0), U.GOLD.darkened(0.25), false, 1.2)
	_fake_text(ci, font, Vector2(foot.x, foot.y - 50.5), "土地", 9, Color(0.86, 0.7, 0.4, 1.0))
	# 台前青苔/草
	for i in range(6):
		var gx: float = foot.x - 60.0 + U.h01(seed_id, 60 + i) * 120.0
		U.draw_grass_tuft(ci, Vector2(gx, foot.y + 3.0), 7.0 + 6.0 * U.h01(seed_id, 70 + i), false, seed_id + i, 0.0)


# ——————————————————————————————— 枯井 ———————————————————————————————

static func well(ci: CanvasItem, pos: Vector2) -> void:
	var seed_id: int = 71
	# pos 为井心；整体范围 y -74 .. +40（对齐贴图 144×144 井心 (72,104)）
	U.shadow_ellipse(ci, pos + Vector2(2.0, 22.0), 62.0, 22.0, 0.48)
	# 井周碎石与潮土
	U.fill_ellipse(ci, pos + Vector2(0.0, 16.0), 58.0, 24.0, Color(0.17, 0.16, 0.12, 0.8), 22)
	# 井栏外圈石块（12 块石碾成环）
	var rx: float = 46.0
	var ry: float = 26.0
	for i in range(14):
		var a: float = TAU * float(i) / 14.0 + 0.12
		var p: Vector2 = pos + Vector2(cos(a) * rx, sin(a) * ry + 8.0)
		var tone: float = U.h01(seed_id, i * 3 + 1)
		var stone_col: Color = U.mix(U.STONE_DARK, U.STONE_LIGHT, 0.22 + tone * 0.38)
		U.fill_ellipse(ci, p + Vector2(1.0, 2.5), 9.5, 8.0, U.with_a(U.INK, 0.55), 10)
		U.fill_ellipse(ci, p, 9.0, 7.4, stone_col, 10)
		U.fill_ellipse(ci, p + Vector2(-2.2, -2.4), 5.0, 3.2, U.with_a(stone_col.lightened(0.32), 0.7), 8)
		ci.draw_line(p + Vector2(-6.0, 4.0), p + Vector2(5.0, 5.2), U.with_a(U.INK, 0.45), 1.2)
		# 青苔
		if tone > 0.5:
			U.fill_ellipse(ci, p + Vector2(2.0, 3.6), 4.0, 2.0, U.with_a(U.MOSS, 0.65), 6)
	# 井口内壁（砖层环）与井水
	U.fill_ellipse(ci, pos + Vector2(0.0, 8.0), 34.0, 19.0, Color(0.07, 0.08, 0.09, 1.0), 22)
	for i in range(3):
		var ring_rx: float = 33.0 - float(i) * 3.6
		var ring_ry: float = 18.0 - float(i) * 2.0
		var ring_col: Color = U.mix(Color(0.16, 0.18, 0.19), Color(0.09, 0.1, 0.11), float(i) / 3.0)
		ci.draw_polyline(U.arc_pts(pos + Vector2(0.0, 8.0 + float(i) * 2.2), ring_rx, ring_ry, 0.0, TAU, 24), U.with_a(ring_col, 0.9), 2.0, true)
	# 井底微光水面
	U.fill_ellipse(ci, pos + Vector2(0.0, 12.0), 22.0, 10.5, Color(0.06, 0.1, 0.12, 1.0), 20)
	U.fill_ellipse(ci, pos + Vector2(-4.0, 10.5), 11.0, 3.4, U.with_a(Color(0.36, 0.5, 0.54), 0.4), 12)
	ci.draw_line(pos + Vector2(-9.0, 10.0), pos + Vector2(2.0, 9.6), U.with_a(U.MOON, 0.28), 1.0)
	# 井口内沿高光
	ci.draw_polyline(U.arc_pts(pos + Vector2(0.0, 8.0), 35.0, 19.6, PI * 1.02, PI * 1.98, 14), U.with_a(U.STONE_LIGHT, 0.55), 1.8, true)
	# 井栏上沿压石（后半环）
	for i in range(9):
		var a2: float = PI + 0.25 + float(i) * (PI - 0.5) / 8.0
		var p2: Vector2 = pos + Vector2(cos(a2) * 42.0, sin(a2) * 22.0 + 4.0)
		U.fill_ellipse(ci, p2, 8.0, 4.6, U.STONE.lightened(0.1), 8)
		ci.draw_line(p2 + Vector2(-5.0, 1.2), p2 + Vector2(5.0, 1.2), U.with_a(U.INK, 0.4), 1.0)
	# 辘轳架：右后立柱 + 横梁 + 卷筒 + 摇把
	var post_top: Vector2 = pos + Vector2(38.0, -70.0)
	ci.draw_line(pos + Vector2(38.0, -48.0), post_top, U.INK, 9.0, true)
	ci.draw_line(pos + Vector2(38.0, -48.0), post_top, U.WOOD, 6.6, true)
	ci.draw_line(pos + Vector2(40.0, -52.0), post_top + Vector2(1.6, 0.0), U.with_a(U.WOOD_LIGHT, 0.75), 1.6, true)
	# 斜撑
	ci.draw_line(pos + Vector2(24.0, -56.0), pos + Vector2(37.0, -32.0), U.WOOD_DARK, 3.0, true)
	ci.draw_line(pos + Vector2(25.0, -56.0), pos + Vector2(38.0, -33.0), U.with_a(U.WOOD_LIGHT, 0.5), 1.0, true)
	# 左立柱（矮）
	ci.draw_line(pos + Vector2(-42.0, -42.0), pos + Vector2(-42.0, -64.0), U.INK, 8.0, true)
	ci.draw_line(pos + Vector2(-42.0, -42.0), pos + Vector2(-42.0, -64.0), U.WOOD, 5.6, true)
	# 横轴与卷绳筒
	ci.draw_line(pos + Vector2(-44.0, -62.0), post_top + Vector2(4.0, -2.0), U.INK, 7.0, true)
	ci.draw_line(pos + Vector2(-44.0, -62.0), post_top + Vector2(4.0, -2.0), U.WOOD_LIGHT.darkened(0.3), 4.4, true)
	ci.draw_rect(Rect2(pos.x - 26.0, pos.y - 67.0, 38.0, 11.0), U.WOOD.lightened(0.08))
	for k in range(7):
		ci.draw_line(Vector2(pos.x - 25.0 + float(k) * 5.4, pos.y - 67.0), Vector2(pos.x - 25.0 + float(k) * 5.4, pos.y - 56.0), U.with_a(U.INK, 0.45), 1.2)
	ci.draw_line(Vector2(pos.x - 26.0, pos.y - 67.0), Vector2(pos.x + 12.0, pos.y - 67.0), U.with_a(U.WOOD_LIGHT.lightened(0.2), 0.7), 1.2)
	# 摇把
	ci.draw_line(pos + Vector2(44.0, -66.0), pos + Vector2(54.0, -70.0), U.WOOD_DARK, 3.6, true)
	ci.draw_line(pos + Vector2(54.0, -70.0), pos + Vector2(54.0, -80.0), U.WOOD, 3.2, true)
	U.fill_ellipse(ci, pos + Vector2(54.0, -81.0), 3.4, 3.4, U.WOOD_LIGHT, 8)
	# 绳索（卷筒垂下 + 断头散绳）
	var rope := PackedVector2Array([
		pos + Vector2(-8.0, -56.0), pos + Vector2(-7.0, -44.0), pos + Vector2(-9.0, -34.0),
		pos + Vector2(-8.0, -24.0), pos + Vector2(-10.0, -16.0),
	])
	ci.draw_polyline(rope, U.with_a(U.INK, 0.9), 3.0, true)
	ci.draw_polyline(rope, Color(0.62, 0.54, 0.36, 1.0), 1.7, true)
	ci.draw_line(pos + Vector2(-10.0, -16.0), pos + Vector2(-13.0, -10.0), Color(0.62, 0.54, 0.36, 0.9), 1.4, true)
	ci.draw_line(pos + Vector2(-10.0, -16.0), pos + Vector2(-5.0, -11.0), Color(0.5, 0.44, 0.3, 0.9), 1.4, true)
	# 悬着的破木桶
	var bucket := pos + Vector2(-8.5, -8.0)
	U.fill_ellipse(ci, bucket + Vector2(0.0, 6.0), 9.0, 6.5, U.WOOD.lightened(0.05), 10)
	U.fill_ellipse(ci, bucket, 8.4, 3.6, U.WOOD_DARK, 10)
	ci.draw_arc(bucket + Vector2(0.0, 0.0), 8.0, 0.2, PI - 0.2, 8, U.with_a(U.STONE_LIGHT, 0.8), 1.4, true)
	for k in range(3):
		ci.draw_line(bucket + Vector2(-6.0 + float(k) * 6.0, -2.0), bucket + Vector2(-6.0 + float(k) * 6.0, 6.0), U.with_a(U.INK, 0.5), 1.2)
	# 井栏前青苔与草
	for i in range(7):
		var gx2: float = pos.x - 44.0 + U.h01(seed_id, 120 + i) * 88.0
		var gy2: float = pos.y + 16.0 + U.h01(seed_id, 140 + i) * 14.0
		if absf(gx2 - pos.x) < 26.0:
			gy2 += 10.0
		U.draw_grass_tuft(ci, Vector2(gx2, gy2), 8.0 + 7.0 * U.h01(seed_id, 160 + i), U.h01(seed_id, 180 + i) > 0.4, seed_id + 40 + i, 0.0)


## 枯井：裂口干涸、无水面、辘轳断桩（与有水的 well 区分）。pos 为井心。
static func well_dry(ci: CanvasItem, pos: Vector2) -> void:
	U.shadow_ellipse(ci, pos + Vector2(2.0, 20.0), 56.0, 20.0, 0.42)
	U.fill_ellipse(ci, pos + Vector2(0.0, 14.0), 52.0, 22.0, Color(0.16, 0.15, 0.11, 0.8), 20)
	for i in range(14):
		var a: float = TAU * float(i) / 14.0 + 0.12
		var p: Vector2 = pos + Vector2(cos(a) * 42.0, sin(a) * 23.0 + 8.0)
		var tone: float = U.h01(72, i * 3 + 1)
		var stone_col: Color = U.mix(U.STONE_DARK, U.STONE_LIGHT, 0.18 + tone * 0.3)
		U.fill_ellipse(ci, p + Vector2(1.0, 2.5), 9.0, 7.4, U.with_a(U.INK, 0.5), 10)
		U.fill_ellipse(ci, p, 8.5, 7.0, stone_col, 10)
	# 干裂深色空口，无水光
	U.fill_ellipse(ci, pos + Vector2(0.0, 8.0), 30.0, 16.0, Color(0.05, 0.05, 0.05, 1.0), 20)
	ci.draw_polyline(PackedVector2Array([pos + Vector2(-18.0, 6.0), pos + Vector2(-6.0, 10.0), pos + Vector2(4.0, 8.0), pos + Vector2(16.0, 12.0)]), Color(0.2, 0.19, 0.16, 0.7), 1.2, true)
	ci.draw_polyline(PackedVector2Array([pos + Vector2(-4.0, 14.0), pos + Vector2(6.0, 10.0), pos + Vector2(14.0, 6.0)]), Color(0.18, 0.17, 0.14, 0.7), 1.0, true)
	# 断桩（辘轳架只剩半截立柱）
	ci.draw_line(pos + Vector2(36.0, -40.0), pos + Vector2(36.0, -18.0), U.INK, 8.0, true)
	ci.draw_line(pos + Vector2(36.0, -40.0), pos + Vector2(36.0, -18.0), U.WOOD_DARK, 5.0, true)
	U.draw_grass_tuft(ci, pos + Vector2(-34.0, 14.0), 9.0, true, 731, 0.0)
	U.draw_grass_tuft(ci, pos + Vector2(32.0, 16.0), 8.0, true, 732, 0.0)


## 供桌（祠堂前木桌，摆供果）。pos 为桌心。
static func altar_table(ci: CanvasItem, pos: Vector2, s: float = 1.0) -> void:
	U.shadow_ellipse(ci, pos + Vector2(2.0, 10.0), 34.0 * s, 10.0 * s, 0.4)
	# 桌腿
	ci.draw_rect(Rect2(pos.x - 22.0 * s, pos.y - 4.0 * s, 7.0 * s, 14.0 * s), U.WOOD_DARK)
	ci.draw_rect(Rect2(pos.x + 15.0 * s, pos.y - 4.0 * s, 7.0 * s, 14.0 * s), U.WOOD_DARK)
	# 桌面
	ci.draw_rect(Rect2(pos.x - 26.0 * s, pos.y - 14.0 * s, 52.0 * s, 12.0 * s), U.WOOD)
	ci.draw_rect(Rect2(pos.x - 26.0 * s, pos.y - 14.0 * s, 52.0 * s, 3.0 * s), U.WOOD_LIGHT)
	# 供果碗
	U.fill_ellipse(ci, pos + Vector2(-10.0, -16.0) * s, 7.0 * s, 3.6 * s, U.STONE_DARK, 10)
	U.fill_ellipse(ci, pos + Vector2(10.0, -16.0) * s, 7.0 * s, 3.6 * s, U.STONE_DARK, 10)
	U.fill_ellipse(ci, pos + Vector2(-10.0, -17.0) * s, 4.0 * s, 3.0 * s, U.MOSS, 8)
	U.fill_ellipse(ci, pos + Vector2(10.0, -17.0) * s, 4.0 * s, 3.0 * s, U.RED_CLOTH, 8)


## 长明灯（立式灯架 + 常明火光）。pos 为灯座。
static func oil_lamp(ci: CanvasItem, pos: Vector2, s: float = 1.0) -> void:
	U.shadow_ellipse(ci, pos + Vector2(2.0, 8.0), 12.0 * s, 5.0 * s, 0.4)
	# 立柱与横托
	ci.draw_line(pos + Vector2(0.0, -6.0) * s, pos + Vector2(0.0, -44.0) * s, U.INK, 7.0 * s, true)
	ci.draw_line(pos + Vector2(0.0, -6.0) * s, pos + Vector2(0.0, -44.0) * s, U.WOOD, 4.6 * s, true)
	# 灯盏与火苗
	ci.draw_rect(Rect2(pos.x - 8.0 * s, pos.y - 52.0 * s, 16.0 * s, 10.0 * s), U.STONE_DARK)
	U.fill_ellipse(ci, pos + Vector2(0.0, -55.0) * s, 4.0 * s, 5.0 * s, U.GOLD, 8)
	U.fill_ellipse(ci, pos + Vector2(0.0, -56.0) * s, 2.0 * s, 3.0 * s, U.MOON, 8)


## 红纸人（祠堂前扎纸人，红纸衣衫）。pos 为脚点。
static func paper_figure(ci: CanvasItem, pos: Vector2, s: float = 1.0) -> void:
	U.shadow_ellipse(ci, pos + Vector2(2.0, 4.0), 12.0 * s, 4.0 * s, 0.35)
	# 纸身
	ci.draw_rect(Rect2(pos.x - 8.0 * s, pos.y - 34.0 * s, 16.0 * s, 30.0 * s), U.RED_CLOTH)
	ci.draw_rect(Rect2(pos.x - 8.0 * s, pos.y - 34.0 * s, 16.0 * s, 5.0 * s), U.RED_BRIGHT)
	# 纸头
	U.fill_ellipse(ci, pos + Vector2(0.0, -40.0) * s, 7.0 * s, 8.0 * s, U.MOON, 10)
	ci.draw_circle(pos + Vector2(-2.5 * s, -41.0 * s), 1.0 * s, U.INK)
	ci.draw_circle(pos + Vector2(2.5 * s, -41.0 * s), 1.0 * s, U.INK)


## 封坛台（酒糟池岸石坛，环摆酒坛与泥封圈）。pos 为坛心。
static func seal_altar(ci: CanvasItem, pos: Vector2, s: float = 1.0) -> void:
	U.shadow_ellipse(ci, pos + Vector2(3.0, 12.0), 40.0 * s, 13.0 * s, 0.42)
	# 石坛台
	U.fill_ellipse(ci, pos, 38.0 * s, 15.0 * s, Color(0.2, 0.23, 0.23, 1.0), 18)
	U.fill_ellipse(ci, pos + Vector2(0.0, -3.0) * s, 32.0 * s, 11.0 * s, Color(0.28, 0.31, 0.3, 1.0), 18)
	# 泥封圈（金灰环）
	for i in range(6):
		var a: float = TAU * float(i) / 6.0
		var p: Vector2 = pos + Vector2(cos(a) * 24.0 * s, sin(a) * 8.0 * s)
		U.fill_ellipse(ci, p, 5.0 * s, 4.0 * s, U.GOLD, 8)
	# 中央封坛泥印
	U.fill_ellipse(ci, pos, 8.0 * s, 5.0 * s, U.RED_CLOTH, 10)


# ——————————————————————————————— 老槐树 ———————————————————————————————

static func tree_huai(ci: CanvasItem, foot: Vector2) -> void:
	# foot 为脚点；对齐贴图 352×352（脚点 (176,304)）
	var seed_id: int = 97
	# 树根与土台
	U.fill_ellipse(ci, foot + Vector2(0.0, 4.0), 86.0, 22.0, Color(0.15, 0.15, 0.12, 0.85), 20)
	for i in range(7):
		var ang: float = PI * (0.08 + 0.84 * float(i) / 6.0)
		var root_end: Vector2 = foot + Vector2(cos(ang) * (60.0 + 20.0 * U.h01(seed_id, i)), 4.0 + 8.0 * U.h01(seed_id, i + 10) + sin(ang) * 6.0)
		ci.draw_line(foot + Vector2((float(i) - 3.0) * 6.0, -6.0), root_end, U.INK, 7.0, true)
		ci.draw_line(foot + Vector2((float(i) - 3.0) * 6.0, -6.0), root_end, U.WOOD.darkened(0.12), 4.6, true)
		ci.draw_line(foot + Vector2((float(i) - 3.0) * 6.0, -9.0), root_end + Vector2(0.0, -1.6), U.with_a(U.WOOD_LIGHT, 0.55), 1.2, true)
	# 树干（带弯折）
	var trunk_l := PackedVector2Array([
		foot + Vector2(-30.0, 2.0), foot + Vector2(-26.0, -40.0), foot + Vector2(-20.0, -86.0),
		foot + Vector2(-16.0, -120.0), foot + Vector2(-10.0, -146.0),
	])
	var trunk_r := PackedVector2Array([
		foot + Vector2(10.0, -146.0), foot + Vector2(18.0, -120.0), foot + Vector2(22.0, -84.0),
		foot + Vector2(28.0, -40.0), foot + Vector2(34.0, 2.0),
	])
	# 树干（带弯折）：用逐段四边条绘制，避免凹多边形三角化失败
	for i in range(trunk_l.size() - 1):
		_strip_quad(ci, trunk_l[i], trunk_l[i + 1], trunk_r[i + 1], trunk_r[i], U.INK)
	# 树干亮面（略收进去）
	for i in range(trunk_l.size() - 1):
		_strip_quad(ci, trunk_l[i] + Vector2(2.2, 0.0), trunk_l[i + 1] + Vector2(2.2, 0.0), trunk_r[i + 1] - Vector2(2.2, 0.0), trunk_r[i] - Vector2(2.2, 0.0), Color(0.32, 0.26, 0.2, 1.0))
	# 树皮纵沟与受光侧（左亮带）
	for i in range(trunk_l.size() - 1):
		_strip_quad(ci, trunk_l[i] + Vector2(5.0, 0.0), trunk_l[i + 1] + Vector2(5.0, 0.0), trunk_l[i + 1] + Vector2(17.0, 0.0), trunk_l[i] + Vector2(17.0, 0.0), Color(0.43, 0.35, 0.26, 0.85))
	for k in range(9):
		var t: float = float(k) / 8.0
		var x0: float = foot.x - 22.0 + 40.0 * U.h01(seed_id, 200 + k)
		var y0: float = foot.y - 10.0 - t * 118.0
		ci.draw_polyline(PackedVector2Array([
			Vector2(x0, y0), Vector2(x0 + U.hs(seed_id, 220 + k) * 3.0, y0 - 10.0),
			Vector2(x0 + U.hs(seed_id, 240 + k) * 4.0, y0 - 22.0),
		]), U.with_a(U.INK, 0.45), 1.4, true)
	# 树瘤与树洞
	var knot_center := foot + Vector2(6.0, -70.0)
	U.fill_ellipse(ci, knot_center, 11.0, 15.0, U.INK, 14)
	U.fill_ellipse(ci, knot_center + Vector2(-2.0, 1.0), 6.0, 9.0, Color(0.05, 0.045, 0.04, 1.0), 12)
	ci.draw_arc(knot_center, 12.0, 0.6, 2.6, 10, U.with_a(U.WOOD_LIGHT, 0.5), 1.6, true)
	# 红布条/祈愿签（挂在树洞下方）
	ci.draw_line(foot + Vector2(10.0, -56.0), foot + Vector2(11.0, -44.0), U.with_a(U.RED_CLOTH.lightened(0.12), 0.9), 2.0, true)
	ci.draw_rect(Rect2(foot.x + 7.0, foot.y - 46.0, 7.0, 6.0), Color(0.68, 0.58, 0.36, 0.95))
	# 主枝（4 根粗枝伸向树冠）
	var branch_ends: Array = [
		Vector2(-108.0, -168.0), Vector2(-52.0, -210.0), Vector2(46.0, -216.0), Vector2(104.0, -160.0), Vector2(-8.0, -196.0),
	]
	for i in range(branch_ends.size()):
		var be: Vector2 = foot + branch_ends[i]
		var bs: Vector2 = foot + Vector2((float(i) - 2.0) * 5.0, -128.0)
		var mid: Vector2 = (bs + be) * 0.5 + Vector2(U.hs(seed_id, 300 + i) * 8.0, -10.0)
		ci.draw_polyline(PackedVector2Array([bs, mid, be]), U.INK, 12.0, true)
		ci.draw_polyline(PackedVector2Array([bs, mid, be]), U.WOOD.darkened(0.12), 8.0, true)
		ci.draw_polyline(PackedVector2Array([bs + Vector2(0.0, -2.0), mid + Vector2(0.0, -2.0), be + Vector2(0.0, -1.0)]), U.with_a(U.WOOD_LIGHT, 0.6), 2.0, true)
		# 细枝
		for k in range(2):
			var tw_end: Vector2 = be + Vector2(U.hs(seed_id, 320 + i * 5 + k) * 26.0, -14.0 - 14.0 * U.h01(seed_id, 340 + i * 5 + k))
			ci.draw_line(be, tw_end, U.WOOD.darkened(0.2), 3.0, true)
	# 树冠：多层叶簇（由暗到亮，再点高光与透光斑）
	var blobs: Array = [
		# [cx, cy, rx, ry, tone]
		[-108.0, -176.0, 66.0, 44.0, 0], [-44.0, -226.0, 74.0, 48.0, 0], [42.0, -232.0, 70.0, 46.0, 0],
		[106.0, -186.0, 62.0, 42.0, 0], [-70.0, -150.0, 56.0, 32.0, 0], [70.0, -156.0, 58.0, 32.0, 0],
		[-86.0, -196.0, 50.0, 32.0, 1], [-10.0, -214.0, 60.0, 38.0, 1], [66.0, -206.0, 50.0, 32.0, 1],
		[-40.0, -184.0, 42.0, 24.0, 1], [36.0, -182.0, 44.0, 24.0, 1],
		[-72.0, -214.0, 34.0, 20.0, 2], [0.0, -236.0, 36.0, 20.0, 2], [70.0, -226.0, 30.0, 18.0, 2], [102.0, -196.0, 22.0, 14.0, 2],
	]
	var tones: Array = [
		Color(0.09, 0.16, 0.145, 1.0), Color(0.13, 0.22, 0.19, 1.0), Color(0.19, 0.3, 0.24, 1.0),
	]
	for i in range(blobs.size()):
		var b: Array = blobs[i]
		var c: Vector2 = foot + Vector2(float(b[0]), float(b[1]))
		var rx: float = float(b[2])
		var ry: float = float(b[3])
		var tone: int = int(b[4])
		var base_col: Color = tones[tone]
		# 叶簇的蓬松边缘：多层小圆
		for k in range(7):
			var ang: float = TAU * float(k) / 7.0 + U.h01(seed_id, i * 7 + k) * 1.2
			var off := Vector2(cos(ang) * rx * 0.68, sin(ang) * ry * 0.68)
			U.fill_ellipse(ci, c + off + Vector2(0.0, 2.0), rx * 0.52, ry * 0.52, base_col.darkened(0.1), 14)
		U.fill_ellipse(ci, c, rx, ry, base_col, 20)
		# 叶面：密点叶片（每簇 20 片）
		for k in range(22):
			var ang2: float = TAU * U.h01(seed_id, i * 31 + k * 3 + 1)
			var rr: float = sqrt(U.h01(seed_id, i * 37 + k * 3 + 2))
			var lp: Vector2 = c + Vector2(cos(ang2) * rx * 0.86 * rr, sin(ang2) * ry * 0.86 * rr - ry * 0.08)
			var bright: float = 0.25 + 0.75 * U.h01(seed_id, i * 41 + k * 3 + 3) + float(tone) * 0.14 - rr * 0.18
			var lcol: Color = base_col.lightened(0.34 * clampf(bright, 0.0, 1.0)).lerp(U.MOSS_LIGHT.lerp(U.MOON, 0.2), 0.18 * clampf(bright, 0.0, 1.0))
			if i % 3 == 0 and k % 2 == 0:
				lcol = U.with_a(U.MOON.lerp(U.TEAL, 0.4), 0.28)
			U.draw_leaf(ci, lp, 3.4 + 2.2 * U.h01(seed_id, i * 43 + k), ang2 + 0.6, lcol)
		# 底部暗影压边
		ci.draw_polyline(U.arc_pts(c + Vector2(0.0, ry * 0.22), rx * 0.92, ry * 0.72, 0.12, PI - 0.12, 12), U.with_a(U.INK, 0.4), 2.4, true)
	# 透光光斑（金黄小斑，集中在树冠左上受光处）
	for k in range(16):
		var gx: float = foot.x - 96.0 + 190.0 * U.h01(seed_id, 500 + k)
		var gy: float = foot.y - 236.0 + 74.0 * U.h01(seed_id, 520 + k)
		if U.h01(seed_id, 540 + k) < 0.5:
			gx = foot.x - 70.0 + 120.0 * U.h01(seed_id, 560 + k)
		U.fill_ellipse(ci, Vector2(gx, gy), 3.0 + 3.0 * U.h01(seed_id, 580 + k), 2.0 + 1.6 * U.h01(seed_id, 600 + k), U.with_a(Color(0.88, 0.82, 0.56), 0.42 + 0.2 * U.h01(seed_id, 620 + k)), 8)
	# 红布条（挂枝 7 条，随风向垂）
	var ribbons: Array = [
		[-66.0, -180.0, -2.0, 34.0], [-36.0, -204.0, 1.5, 30.0], [-6.0, -214.0, -1.5, 36.0],
		[24.0, -202.0, 2.5, 32.0], [52.0, -184.0, -2.0, 30.0], [84.0, -170.0, 1.0, 28.0], [8.0, -176.0, 3.0, 26.0],
	]
	for i in range(ribbons.size()):
		var rb: Array = ribbons[i]
		var top: Vector2 = foot + Vector2(float(rb[0]), float(rb[1]))
		var pts := PackedVector2Array([top])
		var segs: int = 5
		var length: float = float(rb[3])
		for k in range(1, segs + 1):
			var t: float = float(k) / float(segs)
			pts.append(top + Vector2(sin(t * 4.0 + float(i)) * 3.2 + float(rb[2]) * t, length * t))
		ci.draw_polyline(pts, U.with_a(U.INK, 0.85), 4.6, true)
		ci.draw_polyline(pts, U.mix(U.RED_CLOTH, U.RED_BRIGHT, 0.35 + 0.3 * U.h01(seed_id, 700 + i)), 3.0, true)
		ci.draw_line(top + Vector2(-3.0, 0.0), top + Vector2(4.0, 1.0), U.with_a(U.GOLD, 0.8), 1.4, true)
		ci.draw_line(pts[pts.size() - 1], pts[pts.size() - 1] + Vector2(1.5, 5.0), U.with_a(U.WINE.lightened(0.2), 0.8), 1.2, true)
	# 树下草丛与落花/落叶
	for i in range(8):
		var gx2: float = foot.x - 80.0 + 160.0 * U.h01(seed_id, 800 + i)
		U.draw_grass_tuft(ci, Vector2(gx2, foot.y + 10.0 + 8.0 * U.h01(seed_id, 820 + i)), 7.0 + 6.0 * U.h01(seed_id, 840 + i), false, seed_id + 80 + i, 0.0)


# ——————————————————————————————— 酒糟池沿（程序化回退） ———————————————————————————————

static func pool_edge(ci: CanvasItem, center: Vector2, rx: float, ry: float, font: Font = null) -> void:
	# rx, ry 为水面半径；池沿向外扩到 ~1.4 倍
	var seed_id: int = 113
	# 外圈烂泥
	U.soft_ellipse(ci, center + Vector2(0.0, 12.0), rx + 66.0, ry + 54.0, Color(0.13, 0.11, 0.07, 0.85), 3)
	# 环石（28 块）
	var ring_n: int = 30
	for i in range(ring_n):
		var a: float = TAU * float(i) / float(ring_n) + U.hs(seed_id, i) * 0.05
		var out: float = 1.16 + 0.06 * U.h01(seed_id, i + 40)
		var p := center + Vector2(cos(a) * (rx + 22.0) * out, sin(a) * (ry + 22.0) * out + 8.0)
		var tone: float = U.h01(seed_id, i * 3 + 2)
		var stone_col: Color = U.mix(U.STONE_DARK, U.STONE_LIGHT, 0.2 + tone * 0.35)
		var srx: float = 15.0 + 6.0 * U.h01(seed_id, i + 70)
		var sry: float = 9.0 + 3.0 * U.h01(seed_id, i + 80)
		U.fill_ellipse(ci, p + Vector2(2.0, 4.0), srx + 2.0, sry + 2.5, U.with_a(U.INK, 0.55), 12)
		U.fill_ellipse(ci, p, srx, sry, stone_col, 12)
		U.fill_ellipse(ci, p + Vector2(-srx * 0.25, -sry * 0.32), srx * 0.56, sry * 0.42, U.with_a(stone_col.lightened(0.36), 0.7), 10)
		ci.draw_polyline(U.arc_pts(p, srx * 0.95, sry * 0.9, 0.15, PI - 0.2, 8), U.with_a(U.INK, 0.5), 1.2, true)
		if tone > 0.45:
			U.fill_ellipse(ci, p + Vector2(3.0, sry * 0.5), srx * 0.5, sry * 0.36, U.with_a(U.MOSS, 0.6), 8)
	# 池沿内壁（烂泥唇）
	ci.draw_polyline(U.arc_pts(center + Vector2(0.0, 6.0), rx + 12.0, ry + 12.0, 0.0, TAU, 40), Color(0.09, 0.075, 0.05, 0.95), 12.0, true)
	ci.draw_polyline(U.arc_pts(center + Vector2(0.0, 4.0), rx + 6.0, ry + 6.0, 0.0, TAU, 40), Color(0.19, 0.15, 0.09, 0.9), 6.0, true)
	# 左侧木栈（通向酒点）
	var plank_top: float = center.y - 20.0
	var plank := Rect2(center.x - rx - 36.0, plank_top, 88.0, 40.0)
	U.shadow_ellipse(ci, Vector2(plank.get_center().x, plank.end.y + 8.0), 54.0, 12.0, 0.4)
	U.draw_planks(ci, plank, true, U.WOOD_LIGHT.darkened(0.12), seed_id + 11, 8.0)
	ci.draw_rect(plank, U.INK, false, 2.0)
	for px in [plank.position.x + 4.0, plank.position.x + 42.0, plank.end.x - 4.0]:
		ci.draw_rect(Rect2(px - 3.0, plank.position.y - 5.0, 6.0, plank.size.y + 16.0), U.WOOD.darkened(0.2))
		ci.draw_line(Vector2(px - 2.4, plank.position.y - 4.0), Vector2(px - 2.4, plank.end.y + 10.0), U.with_a(U.WOOD_LIGHT, 0.5), 1.0)
		ci.draw_circle(Vector2(px, plank.position.y + 3.0), 1.6, U.GOLD.darkened(0.2))
	# 右侧酒旗与矮栏
	var pole_x: float = center.x + rx + 44.0
	ci.draw_line(Vector2(pole_x, center.y - 30.0), Vector2(pole_x, center.y - 120.0), U.INK, 5.0, true)
	ci.draw_line(Vector2(pole_x, center.y - 30.0), Vector2(pole_x, center.y - 120.0), U.WOOD_LIGHT.darkened(0.18), 3.2, true)
	var flag := PackedVector2Array([Vector2(pole_x, center.y - 118.0), Vector2(pole_x + 40.0, center.y - 112.0), Vector2(pole_x + 36.0, center.y - 76.0), Vector2(pole_x + 2.0, center.y - 72.0)])
	ci.draw_colored_polygon(flag, U.RED_CLOTH.darkened(0.08))
	ci.draw_polyline(flag, U.with_a(U.GOLD.darkened(0.1), 0.8), 1.6, true)
	_fake_text(ci, font, Vector2(pole_x + 20.0, center.y - 96.0), "酒", 22, Color(0.9, 0.78, 0.5, 0.95))
	# 酒坛堆（池边右侧/左侧）
	for k in range(3):
		jar(ci, Vector2(center.x - rx - 36.0 + float(k) * 5.0, center.y + ry + 24.0 - float(k) * 4.0), 0.9 - 0.08 * float(k), seed_id + 30 + k)
	# 池边芦苇
	for i in range(14):
		var a2: float = TAU * U.h01(seed_id, 900 + i)
		if sin(a2) < -0.2 and absf(cos(a2)) > 0.5:
			continue
		var p2 := center + Vector2(cos(a2) * (rx + 42.0 + 16.0 * U.h01(seed_id, 920 + i)), sin(a2) * (ry + 38.0) + 10.0)
		U.draw_grass_tuft(ci, p2, 14.0 + 12.0 * U.h01(seed_id, 940 + i), U.h01(seed_id, 960 + i) > 0.35, seed_id + 60 + i, 0.0)


# ——————————————————————————————— 田埂假人（稻草人） ———————————————————————————————

static func scarecrow(ci: CanvasItem, foot: Vector2, sway: float = 0.0, cooling: bool = false) -> void:
	# foot 为脚点；高约 88px（对齐贴图 64×96，脚点 (32,88)）
	var seed_id: int = 131
	var dim: float = 0.7 if cooling else 1.0
	# 地面投影
	U.shadow_ellipse(ci, foot + Vector2(6.0, 3.0), 30.0, 10.0, 0.42)
	# 木桩（略微歪斜）
	var pole_top: Vector2 = foot + Vector2(sway * 0.35, -80.0)
	ci.draw_line(foot + Vector2(0.0, 2.0), pole_top, U.INK, 8.0, true)
	ci.draw_line(foot + Vector2(0.0, 2.0), pole_top, U.WOOD.darkened(0.12), 5.6, true)
	ci.draw_line(foot + Vector2(-1.4, 0.0), pole_top + Vector2(-1.4, 0.0), U.with_a(U.WOOD_LIGHT, 0.5), 1.2, true)
	# 横杆
	var arm_y: float = -56.0
	var arm_l: Vector2 = foot + Vector2(-34.0, arm_y)
	var arm_r: Vector2 = foot + Vector2(34.0, arm_y)
	ci.draw_line(arm_l, arm_r + Vector2(sway * 0.5, 0.0), U.INK, 6.5, true)
	ci.draw_line(arm_l, arm_r + Vector2(sway * 0.5, 0.0), U.WOOD.darkened(0.1), 4.4, true)
	ci.draw_line(arm_l + Vector2(0.0, -1.4), arm_r + Vector2(sway * 0.5, -1.4), U.with_a(U.WOOD_LIGHT, 0.5), 1.0, true)
	# 草束手臂（左右，末端散草 + 麻绳绑扎）
	for side in [-1.0, 1.0]:
		var shoulder: Vector2 = foot + Vector2(24.0 * side, arm_y + 2.0)
		var tip: Vector2 = foot + Vector2(46.0 * side + sway * 0.4 * side, arm_y + 4.0 + 2.0 * sin(swayAlive(sway) * 2.0 + side))
		ci.draw_line(shoulder, tip, U.with_a(Color(0.42, 0.33, 0.16), 0.95), 5.0, true)
		for k in range(5):
			var ang: float = (0.9 * side) + (float(k) - 2.0) * 0.24
			var endp: Vector2 = tip + Vector2(cos(ang) * side * 9.0, absf(sin(ang)) * 5.0 - 1.0 + float(k % 2) * 2.0)
			ci.draw_line(tip, endp, Color(0.55, 0.45, 0.22, 0.95), 1.5, true)
			ci.draw_line(tip + Vector2(0.0, 1.0), endp + Vector2(1.5 * side, 2.0), Color(0.36, 0.29, 0.14, 0.9), 1.2, true)
		# 麻绳袖口
		var cuff: Vector2 = shoulder.lerp(tip, 0.72)
		for k in range(2):
			ci.draw_line(cuff + Vector2(-3.0, float(k) * 2.0), cuff + Vector2(3.0, float(k) * 2.0 + 0.6), Color(0.72, 0.62, 0.4, 0.95), 1.4, true)
	# 身：稻草裙（多层，由暗到亮）
	var body_top: float = -52.0
	var body_bot: float = -8.0
	var skirt := PackedVector2Array([
		foot + Vector2(-20.0, body_top), foot + Vector2(20.0, body_top),
		foot + Vector2(25.0, body_bot), foot + Vector2(-25.0, body_bot),
	])
	ci.draw_colored_polygon(skirt, U.with_a(Color(0.28, 0.22, 0.11), 1.0))
	# 稻草竖束（一圈）
	for k in range(26):
		var u: float = float(k) / 25.0
		var top_p: Vector2 = foot + Vector2(lerpf(-20.0, 20.0, u), body_top + 2.0)
		var bot_p: Vector2 = foot + Vector2(lerpf(-24.0, 24.0, u) + U.hs(seed_id, k) * 3.0, body_bot + 6.0 + 6.0 * U.h01(seed_id, k + 30))
		var sc: Color = U.mix(Color(0.42, 0.34, 0.17), Color(0.62, 0.5, 0.26), U.h01(seed_id, k + 60)).darkened(0.18 if k < 6 else 0.0)
		ci.draw_line(top_p, bot_p, sc, 1.9, true)
		ci.draw_line(top_p + Vector2(0.8, 0.0), bot_p + Vector2(0.8, 0.0), U.with_a(sc.lightened(0.22), 0.5), 0.9, true)
	# 破麻布短褂
	var jacket := PackedVector2Array([
		foot + Vector2(-22.0, -54.0), foot + Vector2(22.0, -54.0), foot + Vector2(19.0, -34.0),
		foot + Vector2(13.0, -39.0), foot + Vector2(11.0, -27.0), foot + Vector2(-11.0, -30.0),
		foot + Vector2(-14.0, -38.0), foot + Vector2(-19.0, -33.0),
	])
	ci.draw_colored_polygon(jacket, U.with_a(Color(0.19, 0.2, 0.2), 1.0))
	ci.draw_polyline(PackedVector2Array([jacket[0], jacket[1], jacket[2], jacket[3]]), U.with_a(Color(0.34, 0.35, 0.33), 0.75), 1.4, true)
	# 补丁（红/灰布块 + 针脚）
	ci.draw_rect(Rect2(foot.x - 16.0, foot.y - 46.0, 9.0, 8.0), U.with_a(U.RED_CLOTH, 0.85))
	ci.draw_rect(Rect2(foot.x + 6.0, foot.y - 44.0, 8.0, 7.0), U.with_a(Color(0.4, 0.38, 0.32), 0.85))
	for k in range(4):
		ci.draw_line(foot + Vector2(-15.0 + float(k) * 2.6, -46.6), foot + Vector2(-15.0 + float(k) * 2.6, -45.4), U.with_a(U.PAPER_DARK, 0.9), 0.9)
	# 腰间麻绳（打结垂头）
	ci.draw_line(foot + Vector2(-19.0, -34.0), foot + Vector2(19.0, -33.0), U.with_a(U.INK, 0.9), 3.4, true)
	ci.draw_line(foot + Vector2(-19.0, -34.0), foot + Vector2(19.0, -33.0), Color(0.66, 0.55, 0.34, 1.0), 2.0, true)
	for k in range(7):
		ci.draw_line(foot + Vector2(-16.0 + float(k) * 5.0, -35.2), foot + Vector2(-13.0 + float(k) * 5.0, -32.2), U.with_a(Color(0.3, 0.24, 0.13), 0.7), 1.0, true)
	ci.draw_line(foot + Vector2(12.0, -33.0), foot + Vector2(15.0, -21.0), Color(0.62, 0.52, 0.32, 0.95), 1.8, true)
	ci.draw_line(foot + Vector2(14.0, -21.0), foot + Vector2(17.0, -15.0), Color(0.52, 0.43, 0.26, 0.95), 1.4, true)
	# 红纸符（贴在胸口，朱砂画符 + 金字）
	var charm := Rect2(foot.x - 5.0 + sway * 0.25, foot.y - 50.0, 11.0, 17.0)
	ci.draw_rect(Rect2(charm.position + Vector2(1.0, 1.0), charm.size), U.with_a(U.INK, 0.4))
	ci.draw_rect(charm, U.with_a(Color(0.62, 0.16, 0.14), 0.98))
	ci.draw_rect(charm, U.with_a(U.GOLD.darkened(0.15), 0.6), false, 0.8)
	for k in range(4):
		var cy: float = charm.position.y + 3.0 + float(k) * 3.4
		ci.draw_polyline(PackedVector2Array([
			Vector2(charm.position.x + 2.0, cy), Vector2(charm.position.x + 8.6, cy + 0.4),
			Vector2(charm.position.x + 5.2, cy + 1.8), Vector2(charm.position.x + 9.0, cy + 3.0),
		]), U.with_a(Color(0.92, 0.78, 0.42), 0.85), 1.0, true)
	# 头：麻布头 + 草发 + 五官 + 斗笠
	var head_c: Vector2 = foot + Vector2(sway * 0.5, -66.0)
	# 草发（从帽檐垂下）
	for k in range(8):
		var hx: float = -9.0 + float(k) * 2.6
		ci.draw_line(head_c + Vector2(hx, -4.0), head_c + Vector2(hx + U.hs(seed_id, k + 90) * 3.0, 5.0 + float(k % 2) * 2.0), Color(0.56, 0.46, 0.24, 0.95), 1.4, true)
	# 脸（麻布/麻袋，带缝线与阴影）
	U.fill_ellipse(ci, head_c + Vector2(1.5, 2.0), 13.0, 12.0, U.with_a(U.INK, 0.8), 14)
	U.fill_ellipse(ci, head_c, 12.0, 11.0, Color(0.56, 0.47, 0.31, 1.0), 14)
	U.fill_ellipse(ci, head_c + Vector2(-3.0, -2.4), 7.0, 6.0, Color(0.66, 0.56, 0.38, 0.85), 12)
	U.fill_ellipse(ci, head_c + Vector2(4.5, 3.0), 6.0, 6.6, Color(0.4, 0.33, 0.21, 0.5), 10)
	U.draw_weave(ci, Rect2(head_c.x - 11.0, head_c.y - 8.0, 22.0, 17.0), Color(0.5, 0.42, 0.27), Color(0.24, 0.19, 0.11), seed_id + 33, 4, 0.22)
	# 眼睛（黑线交叉缝 + 红瞳微光）
	for side in [-1.0, 1.0]:
		var ep: Vector2 = head_c + Vector2(5.2 * side, -1.0)
		ci.draw_line(ep + Vector2(-3.0, -2.4), ep + Vector2(3.0, 2.4), U.with_a(U.INK, 0.9), 1.8, true)
		ci.draw_line(ep + Vector2(3.0, -2.4), ep + Vector2(-3.0, 2.4), U.with_a(U.INK, 0.9), 1.8, true)
		ci.draw_circle(ep, 1.5, U.with_a(U.RED_BRIGHT.lightened(0.2), 0.95 if not cooling else 0.4))
		if not cooling:
			U.fill_ellipse(ci, ep, 4.0, 3.4, U.with_a(U.LAMP, 0.22), 8)
	# 鼻（小裂缝）与嘴（歪斜缝合线）
	ci.draw_line(head_c + Vector2(-0.6, 1.0), head_c + Vector2(1.2, 3.0), U.with_a(U.INK, 0.6), 1.2, true)
	ci.draw_polyline(PackedVector2Array([head_c + Vector2(-5.5, 5.6), head_c + Vector2(-1.5, 6.6), head_c + Vector2(2.0, 5.8), head_c + Vector2(5.5, 6.8)]), U.with_a(U.INK, 0.85), 1.4, true)
	for k in range(4):
		var mx: float = -4.0 + float(k) * 2.6
		ci.draw_line(head_c + Vector2(mx, 5.6), head_c + Vector2(mx + 0.8, 7.8), U.with_a(U.INK, 0.7), 1.0, true)
	# 斗笠（竹篾锥形，带放射竹骨、破边、高光）
	var hat_c: Vector2 = head_c + Vector2(sway * 0.25, -2.0)
	var hat_pts := PackedVector2Array([
		hat_c + Vector2(-25.0, 5.0), hat_c + Vector2(-13.0, -10.0), hat_c + Vector2(0.0, -22.0),
		hat_c + Vector2(13.0, -10.0), hat_c + Vector2(25.0, 5.0), hat_c + Vector2(10.0, 9.0),
		hat_c + Vector2(-10.0, 9.0),
	])
	ci.draw_colored_polygon(hat_pts, Color(0.31, 0.25, 0.13, 1.0))
	# 左半受光
	ci.draw_colored_polygon(PackedVector2Array([
		hat_c + Vector2(-25.0, 5.0), hat_c + Vector2(-13.0, -10.0), hat_c + Vector2(0.0, -22.0),
		hat_c + Vector2(0.0, 8.4), hat_c + Vector2(-10.0, 9.0),
	]), Color(0.45, 0.37, 0.2, 0.85))
	# 竹骨：从笠尖放射到檐口
	for k in range(7):
		var u: float = float(k) / 6.0
		var edge: Vector2 = hat_c + Vector2(lerpf(-25.0, 25.0, u), 5.0 + 4.0 * sin(u * PI))
		ci.draw_line(hat_c + Vector2(0.0, -22.0), edge, U.with_a(Color(0.17, 0.13, 0.07), 0.65), 1.2, true)
		ci.draw_line(hat_c + Vector2(0.0, -20.0), edge + Vector2(0.0, -2.0), U.with_a(Color(0.72, 0.6, 0.34), 0.32), 0.9, true)
	# 篾箍两圈
	for ring_t in [0.62, 0.86]:
		var rw: float = 25.0 * ring_t
		var ry: float = 5.0 + 4.0 * sin(ring_t * PI * 0.5)
		ci.draw_line(hat_c + Vector2(-rw, lerpf(-22.0, 5.0, ring_t) + 6.0), hat_c + Vector2(rw, lerpf(-22.0, 5.0, ring_t) + 6.0), U.with_a(Color(0.2, 0.15, 0.08), 0.55), 1.0, true)
	ci.draw_polyline(PackedVector2Array([hat_c + Vector2(-25.0, 5.0), hat_c + Vector2(-10.0, 9.0), hat_c + Vector2(10.0, 9.0), hat_c + Vector2(25.0, 5.0)]), U.with_a(Color(0.12, 0.1, 0.06), 0.9), 2.0, true)
	ci.draw_polyline(PackedVector2Array([hat_c + Vector2(-25.0, 5.0), hat_c + Vector2(-13.0, -10.0), hat_c + Vector2(0.0, -22.0)]), U.with_a(Color(0.7, 0.6, 0.36), 0.55), 1.3, true)
	# 破口（右檐缺一角）
	ci.draw_colored_polygon(PackedVector2Array([hat_c + Vector2(16.0, 2.0), hat_c + Vector2(25.0, 5.0), hat_c + Vector2(17.0, 6.4)]), U.with_a(Color(0.06, 0.07, 0.08), 0.75))
	# 笠绳（系到下巴）
	ci.draw_polyline(PackedVector2Array([hat_c + Vector2(-19.0, 6.0), head_c + Vector2(-8.0, 10.0), head_c + Vector2(0.0, 13.0), head_c + Vector2(8.0, 10.0), hat_c + Vector2(19.0, 6.0)]), U.with_a(Color(0.6, 0.5, 0.3), 0.85), 1.2, true)
	# 冷却/削弱时整体压暗一层
	if cooling:
		ci.draw_colored_polygon(PackedVector2Array([
			foot + Vector2(-30.0, -90.0), foot + Vector2(30.0, -90.0), foot + Vector2(30.0, 4.0), foot + Vector2(-30.0, 4.0),
		]), Color(0.05, 0.06, 0.07, 0.32))


static func swayAlive(sway: float) -> float:
	# 让摆幅可作相位输入（保持形象在 0 附近摆动的别名）
	return sway * 0.2


# ——————————————————————————————— 小物件 ———————————————————————————————

static func note_scroll(ci: CanvasItem, center: Vector2, ang: float, read: bool, title_col: Color, font: Font) -> void:
	# 中心对齐，约 48×44；卷边、纸纹、字迹、红印、飘带
	ci.draw_set_transform(center + Vector2(2.0, 2.0), ang, Vector2.ONE)
	U.fill_ellipse(ci, Vector2(0.0, 20.0), 20.0, 6.0, Color(0.0, 0.0, 0.0, 0.28), 12)
	# 纸面（带破角与卷边）
	var paper_col: Color = U.PAPER.darkened(0.45) if read else U.PAPER
	var paper := PackedVector2Array([
		Vector2(-19.0, -19.0), Vector2(18.0, -20.0), Vector2(20.0, -16.0), Vector2(19.0, 17.0),
		Vector2(13.0, 21.0), Vector2(-14.0, 20.0), Vector2(-20.0, 16.0), Vector2(-20.0, -15.0),
	])
	ci.draw_colored_polygon(paper, paper_col)
	# 上亮下暗
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-19.0, -19.0), Vector2(18.0, -20.0), Vector2(19.0, -4.0), Vector2(-20.0, -2.0)]), U.with_a(Color(0.98, 0.95, 0.86), 0.32))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-20.0, 6.0), Vector2(19.0, 6.0), Vector2(19.0, 17.0), Vector2(13.0, 21.0), Vector2(-14.0, 20.0), Vector2(-20.0, 16.0)]), U.with_a(U.PAPER_SHADE, 0.45))
	# 纸纹与污渍
	U.draw_weave(ci, Rect2(-18.0, -17.0, 36.0, 36.0), paper_col, U.PAPER_SHADE, 17, 5, 0.14)
	U.fill_ellipse(ci, Vector2(8.0, -12.0), 6.0, 4.0, U.with_a(U.PAPER_SHADE, 0.35), 8)
	U.fill_ellipse(ci, Vector2(-11.0, 13.0), 5.0, 3.0, U.with_a(U.PAPER_SHADE, 0.3), 8)
	# 上下卷轴木杆
	for yv in [-19.0, 19.0]:
		ci.draw_rect(Rect2(-22.0, yv - 2.4, 44.0, 4.8), U.WOOD_DARK.darkened(0.2))
		ci.draw_rect(Rect2(-22.0, yv - 2.4, 44.0, 1.8), U.WOOD_LIGHT.darkened(0.1))
		ci.draw_circle(Vector2(-23.0, yv), 2.4, U.WOOD_LIGHT)
		ci.draw_circle(Vector2(23.0, yv), 2.4, U.WOOD_LIGHT)
	# 卷角（右下翻起）
	ci.draw_colored_polygon(PackedVector2Array([Vector2(19.0, 9.0), Vector2(19.0, 17.0), Vector2(13.0, 21.0), Vector2(11.0, 14.0)]), U.PAPER.lightened(0.12))
	ci.draw_line(Vector2(11.0, 14.0), Vector2(14.0, 17.0), U.with_a(U.INK, 0.4), 1.0)
	# 字迹（竖排或横排）
	U.draw_brush_text(ci, Vector2(-12.5, -13.0), 17.0, 4, 3.9, U.with_a(U.INK, 0.84 if not read else 0.5), 23)
	# 红印（朱砂方印 + 印文）
	ci.draw_rect(Rect2(6.0, 5.0, 9.0, 9.0), U.with_a(U.RED_BRIGHT.darkened(0.25), 0.92 if not read else 0.5))
	ci.draw_rect(Rect2(7.0, 6.0, 7.0, 7.0), U.with_a(Color(0.86, 0.72, 0.6), 0.55), false, 1.0)
	ci.draw_line(Vector2(8.0, 8.0), Vector2(13.0, 8.0), U.with_a(Color(0.95, 0.85, 0.8), 0.75), 1.0)
	ci.draw_line(Vector2(10.5, 7.0), Vector2(10.5, 12.0), U.with_a(Color(0.95, 0.85, 0.8), 0.75), 1.0)
	# 边线阴影
	for i in range(paper.size()):
		ci.draw_line(paper[i], paper[(i + 1) % paper.size()], U.with_a(U.INK, 0.5), 1.4)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func jar(ci: CanvasItem, foot: Vector2, s: float = 1.0, seed_id: int = 0) -> void:
	# 酒坛（脚点对齐，高约 42*s）
	U.shadow_ellipse(ci, foot + Vector2(0.0, 1.0), 15.0 * s, 5.0 * s, 0.42)
	U.fill_ellipse(ci, foot + Vector2(0.0, -16.0 * s), 14.0 * s, 16.0 * s, Color(0.17, 0.12, 0.08, 1.0), 16)
	U.fill_ellipse(ci, foot + Vector2(0.0, -16.0 * s), 12.4 * s, 14.6 * s, Color(0.3, 0.21, 0.13, 1.0), 16)
	# 受光面
	U.fill_ellipse(ci, foot + Vector2(-4.2 * s, -20.0 * s), 4.6 * s, 8.0 * s, U.with_a(Color(0.52, 0.38, 0.23), 0.75), 10)
	U.fill_ellipse(ci, foot + Vector2(-5.4 * s, -24.0 * s), 2.0 * s, 3.2 * s, U.with_a(Color(0.72, 0.6, 0.42), 0.6), 8)
	# 坛口与红布封
	ci.draw_rect(Rect2(foot.x - 7.0 * s, foot.y - 36.0 * s, 14.0 * s, 5.0 * s), Color(0.25, 0.17, 0.1, 1.0))
	U.fill_ellipse(ci, foot + Vector2(0.0, -36.0 * s), 8.4 * s, 4.2 * s, U.with_a(U.INK, 0.85), 12)
	U.fill_ellipse(ci, foot + Vector2(0.0, -37.5 * s), 9.2 * s, 4.6 * s, U.RED_CLOTH, 12)
	U.fill_ellipse(ci, foot + Vector2(-2.6 * s, -38.6 * s), 3.8 * s, 1.6 * s, U.with_a(U.RED_BRIGHT.lightened(0.1), 0.7), 8)
	ci.draw_line(foot + Vector2(-8.0 * s, -35.0 * s), foot + Vector2(8.0 * s, -34.0 * s), Color(0.62, 0.5, 0.3, 1.0), 1.6 * s, true)
	# 封条纸（金字）
	ci.draw_rect(Rect2(foot.x - 3.2 * s, foot.y - 31.0 * s, 6.4 * s, 9.0 * s), U.with_a(U.PAPER_DARK, 0.95))
	ci.draw_line(foot + Vector2(0.0, -30.0 * s), foot + Vector2(0.0, -23.0 * s), U.with_a(U.INK, 0.7), 1.2 * s)
	ci.draw_line(foot + Vector2(-2.0 * s, -28.0 * s), foot + Vector2(2.0 * s, -28.0 * s), U.with_a(U.INK, 0.7), 1.2 * s)
	ci.draw_line(foot + Vector2(-2.0 * s, -25.0 * s), foot + Vector2(2.0 * s, -25.0 * s), U.with_a(U.INK, 0.7), 1.2 * s)
	# 坛底暗部
	U.fill_ellipse(ci, foot + Vector2(1.0 * s, -3.0 * s), 12.0 * s, 3.0 * s, U.with_a(U.INK, 0.45), 12)


static func basket(ci: CanvasItem, foot: Vector2, s: float = 1.0) -> void:
	U.shadow_ellipse(ci, foot + Vector2(0.0, 1.0), 20.0 * s, 7.0 * s, 0.42)
	# 竹篮（编织纹）
	U.fill_ellipse(ci, foot + Vector2(0.0, -12.0 * s), 20.0 * s, 13.0 * s, U.WOOD_DARK, 16)
	U.fill_ellipse(ci, foot + Vector2(0.0, -12.0 * s), 18.4 * s, 11.4 * s, Color(0.46, 0.35, 0.19, 1.0), 16)
	for k in range(4):
		var yy: float = -20.0 + float(k) * 5.0
		ci.draw_line(foot + Vector2(-16.0 * s, yy * s), foot + Vector2(16.0 * s, yy * s), U.with_a(U.INK, 0.35), 1.0)
	for k in range(7):
		var xx: float = -15.0 + float(k) * 5.0
		ci.draw_line(foot + Vector2(xx * s, -22.0 * s), foot + Vector2((xx * 0.8) * s, -3.0 * s), U.with_a(U.INK, 0.3), 1.0)
	# 篮口
	U.fill_ellipse(ci, foot + Vector2(0.0, -23.0 * s), 19.0 * s, 5.0 * s, U.with_a(U.INK, 0.85), 16)
	U.fill_ellipse(ci, foot + Vector2(0.0, -23.5 * s), 17.4 * s, 3.8 * s, Color(0.2, 0.14, 0.08, 1.0), 16)
	# 提梁
	ci.draw_polyline(U.arc_pts(foot + Vector2(0.0, -23.0 * s), 16.0 * s, 14.0 * s, PI, TAU, 12), U.INK, 3.2 * s, true)
	ci.draw_polyline(U.arc_pts(foot + Vector2(0.0, -23.0 * s), 16.0 * s, 14.0 * s, PI, TAU, 12), Color(0.56, 0.43, 0.24, 1.0), 1.8 * s, true)
	# 篮中物：布盖一角 / 干果
	U.fill_ellipse(ci, foot + Vector2(-4.0 * s, -26.0 * s), 9.0 * s, 3.6 * s, U.with_a(U.PAPER_SHADE, 0.85), 10)
	ci.draw_circle(foot + Vector2(6.0 * s, -26.5 * s), 2.6 * s, Color(0.58, 0.4, 0.16, 1.0))
	ci.draw_circle(foot + Vector2(9.6 * s, -25.0 * s), 2.2 * s, Color(0.5, 0.3, 0.14, 1.0))


static func stump(ci: CanvasItem, foot: Vector2, s: float = 1.0) -> void:
	U.shadow_ellipse(ci, foot + Vector2(2.0, 2.0), 36.0 * s, 12.0 * s, 0.45)
	# 树桩侧面
	ci.draw_rect(Rect2(foot.x - 26.0 * s, foot.y - 24.0 * s, 52.0 * s, 26.0 * s), U.INK)
	ci.draw_rect(Rect2(foot.x - 24.0 * s, foot.y - 26.0 * s, 48.0 * s, 26.0 * s), U.WOOD.darkened(0.15))
	for k in range(7):
		var xx: float = -22.0 + float(k) * 7.0
		ci.draw_line(foot + Vector2(xx * s, -24.0 * s), foot + Vector2((xx + U.hs(k, 5) * 3.0) * s, 0.0), U.with_a(U.INK, 0.45), 1.6)
		if k % 2 == 0:
			ci.draw_line(foot + Vector2((xx + 1.6) * s, -22.0 * s), foot + Vector2((xx + 2.2) * s, -2.0), U.with_a(U.WOOD_LIGHT, 0.42), 1.0)
	# 年轮截面
	U.fill_ellipse(ci, foot + Vector2(0.0, -26.0 * s), 24.0 * s, 9.0 * s, U.INK, 18)
	U.fill_ellipse(ci, foot + Vector2(0.0, -26.0 * s), 22.4 * s, 8.0 * s, Color(0.5, 0.38, 0.24, 1.0), 18)
	for ring_i in range(3):
		ci.draw_polyline(U.arc_pts(foot + Vector2(0.0, -26.0 * s), (17.0 - float(ring_i) * 5.0) * s, (6.0 - float(ring_i) * 1.8) * s, 0.0, TAU, 16), U.with_a(U.WOOD_DARK, 0.65), 1.2 * s, true)
	U.fill_ellipse(ci, foot + Vector2(0.0, -26.0 * s), 2.0 * s, 1.0 * s, U.with_a(U.WOOD_DARK, 0.8), 8)
	# 苔与草
	U.fill_ellipse(ci, foot + Vector2(-14.0 * s, -3.0 * s), 8.0 * s, 3.4 * s, U.with_a(U.MOSS, 0.75), 8)
	U.draw_grass_tuft(ci, foot + Vector2(20.0 * s, 1.0), 9.0 * s, false, 41, 0.0)


static func lantern_post(ci: CanvasItem, foot: Vector2, seed_id: int = 0) -> void:
	# 木灯柱（挂灯笼由动态层另画）：脚点柱底，高约 74
	U.shadow_ellipse(ci, foot + Vector2(6.0, 2.0), 16.0, 5.0, 0.42)
	ci.draw_rect(Rect2(foot.x - 3.6, foot.y - 70.0, 7.2, 72.0), U.INK)
	ci.draw_rect(Rect2(foot.x - 2.6, foot.y - 68.0, 5.2, 68.0), U.WOOD)
	ci.draw_line(Vector2(foot.x - 1.4, foot.y - 64.0), Vector2(foot.x - 1.4, foot.y - 4.0), U.with_a(U.WOOD_LIGHT, 0.5), 1.0)
	# 横挑臂
	ci.draw_line(Vector2(foot.x - 2.0, foot.y - 66.0), Vector2(foot.x + 22.0, foot.y - 70.0), U.INK, 5.0, true)
	ci.draw_line(Vector2(foot.x - 2.0, foot.y - 66.0), Vector2(foot.x + 22.0, foot.y - 70.0), U.WOOD.darkened(0.05), 3.2, true)
	ci.draw_line(Vector2(foot.x + 2.0, foot.y - 58.0), Vector2(foot.x + 14.0, foot.y - 68.0), U.WOOD_DARK, 2.0, true)
	ci.draw_line(Vector2(foot.x + 20.0, foot.y - 69.4), Vector2(foot.x + 20.0, foot.y - 63.0), U.with_a(U.INK, 0.8), 1.0)
	# 柱基石与藤
	ci.draw_rect(Rect2(foot.x - 7.0, foot.y - 4.0, 14.0, 6.0), U.STONE)
	ci.draw_line(Vector2(foot.x - 7.0, foot.y - 4.0), Vector2(foot.x + 7.0, foot.y - 4.0), U.with_a(U.STONE_LIGHT, 0.6), 1.0)
	ci.draw_polyline(PackedVector2Array([foot + Vector2(-2.0, -4.0), foot + Vector2(-4.0, -18.0), foot + Vector2(1.0, -30.0), foot + Vector2(-1.0, -42.0)]), U.with_a(U.MOSS_LIGHT, 0.7), 2.0, true)
	ci.draw_leaf(ci, foot + Vector2(-4.0, -18.0), 5.0, 2.4, Color(0.3, 0.45, 0.34, 0.9))
	ci.draw_leaf(ci, foot + Vector2(1.0, -28.0), 4.6, 0.4, Color(0.24, 0.38, 0.3, 0.9))
	ci.draw_leaf(ci, foot + Vector2(-1.0, -42.0), 4.4, -0.6, Color(0.32, 0.48, 0.36, 0.9))


# ——————————————————————————————— NPC 程序化回退（差异化造型） ———————————————————————————————

static func npc_kind(npc_id: String, role: String, npc_name: String) -> String:
	var key: String = npc_id + "|" + role + "|" + npc_name
	if key.find("chen") >= 0 or key.find("陈老栓") >= 0 or key.find("村长") >= 0:
		return "chen"
	if key.find("zhou") >= 0 or key.find("老周") >= 0 or key.find("货郎") >= 0:
		return "zhou"
	if key.find("qingyang") >= 0 or key.find("青阳子") >= 0 or key.find("道人") >= 0:
		return "qingyang"
	if key.find("baiwu") >= 0 or key.find("白五") >= 0 or key.find("外来") >= 0:
		return "baiwu"
	if key.find("ashou") >= 0 or key.find("阿寿") >= 0 or key.find("小孩") >= 0:
		return "ashou"
	return "villager"


static func npc_tex_name(npc_id: String, role: String, npc_name: String) -> String:
	return "npc_" + npc_kind(npc_id, role, npc_name) + ".png"


static func draw_npc(ci: CanvasItem, foot: Vector2, npc_id: String, role: String, npc_name: String, t: float) -> void:
	# foot 为脚底中心；身高约 74（小孩 54）；慢速呼吸摆动
	var kind: String = npc_kind(npc_id, role, npc_name)
	var seed_id: int = kind.hash() & 0xFFF
	var scale_f: float = 1.0
	if kind == "ashou":
		scale_f = 0.74
	var bob: float = sin(t * 1.6 + float(seed_id % 7)) * 1.5
	var base: Vector2 = foot + Vector2(0.0, 0.0)
	# 地面阴影（贴图角色由动态层另画阴影；此函数含自身影子）
	U.shadow_ellipse(ci, base + Vector2(0.0, 1.0), 17.0 * scale_f, 6.0 * scale_f, 0.42)
	# 局部坐标辅助
	var top: Vector2 = base + Vector2(0.0, bob)
	# —— 形体配色（旧、暗、克制）——
	var robe: Color = Color(0.22, 0.27, 0.28, 1.0)
	var robe2: Color = Color(0.16, 0.2, 0.21, 1.0)
	var accent: Color = Color(0.5, 0.36, 0.22, 1.0)
	var skin: Color = U.SKIN
	var hair_col: Color = U.HAIR
	var hat_kind: int = 0
	match kind:
		"chen":
			robe = Color(0.2, 0.24, 0.25, 1.0)
			robe2 = Color(0.14, 0.17, 0.18, 1.0)
			accent = Color(0.42, 0.3, 0.19, 1.0)
			skin = Color(0.75, 0.66, 0.54, 1.0)
			hair_col = U.HAIR_GREY
		"zhou":
			robe = Color(0.34, 0.27, 0.18, 1.0)
			robe2 = Color(0.23, 0.18, 0.12, 1.0)
			accent = Color(0.48, 0.3, 0.2, 1.0)
			hat_kind = 1
		"qingyang":
			robe = Color(0.25, 0.33, 0.35, 1.0)
			robe2 = Color(0.17, 0.23, 0.26, 1.0)
			accent = Color(0.8, 0.78, 0.68, 1.0)
			hat_kind = 2
		"baiwu":
			robe = Color(0.22, 0.23, 0.28, 1.0)
			robe2 = Color(0.15, 0.16, 0.2, 1.0)
			accent = U.RED_CLOTH.darkened(0.25)
			skin = U.SKIN_PALE
		"ashou":
			robe = Color(0.35, 0.22, 0.2, 1.0)
			robe2 = Color(0.24, 0.15, 0.14, 1.0)
			accent = Color(0.72, 0.56, 0.3, 1.0)
			skin = U.SKIN_PALE
			hair_col = Color(0.08, 0.08, 0.09, 1.0)
		_:
			pass
	# —— 后层：背剑 / 担子 / 包袱 ——
	if kind == "qingyang":
		# 背剑（斜负于背后，剑柄露出右肩）
		var hilt: Vector2 = top + Vector2(13.0, -58.0) * scale_f
		var scab_end: Vector2 = top + Vector2(-10.0, -12.0) * scale_f
		ci.draw_line(scab_end, hilt, U.INK, 4.6 * scale_f, true)
		ci.draw_line(scab_end, hilt, Color(0.36, 0.25, 0.16, 1.0), 3.0 * scale_f, true)
		ci.draw_line(hilt, hilt + Vector2(4.0, -6.0) * scale_f, U.INK, 4.0 * scale_f, true)
		ci.draw_line(hilt + Vector2(0.6, -0.6) * scale_f, hilt + Vector2(4.2, -6.2) * scale_f, accent, 2.0 * scale_f, true)
		ci.draw_line(hilt + Vector2(-4.0, 2.0) * scale_f, hilt + Vector2(5.0, -2.0) * scale_f, accent.darkened(0.2), 2.4 * scale_f, true)
	elif kind == "zhou":
		# 货郎担：扁担 + 前后两只竹筐（筐高到肩下）
		var pole_a: Vector2 = top + Vector2(-34.0, -42.0) * scale_f
		var pole_b: Vector2 = top + Vector2(34.0, -44.0) * scale_f
		ci.draw_line(pole_a, pole_b, U.INK, 4.4 * scale_f, true)
		ci.draw_line(pole_a, pole_b, U.WOOD_LIGHT.darkened(0.12), 2.8 * scale_f, true)
		ci.draw_line(pole_a + Vector2(0.0, -2.0) * scale_f, pole_b + Vector2(0.0, -2.0) * scale_f, U.with_a(U.WOOD_LIGHT.lightened(0.3), 0.5), 1.0)
		# 右侧筐（悬绳 → 篮）
		for side in [-1.0, 1.0]:
			var hook: Vector2 = top + Vector2(30.0 * side, -43.0) * scale_f
			for k in range(2):
				ci.draw_line(hook + Vector2(float(k) * 2.0 - 1.0, 0.0) * scale_f, top + Vector2((28.0 + float(k) * 8.0) * side, -16.0) * scale_f, U.with_a(Color(0.55, 0.46, 0.3), 0.9), 1.2 * scale_f, true)
			var bc: Vector2 = top + Vector2(32.0 * side, -4.0) * scale_f
			U.fill_ellipse(ci, bc, 12.0 * scale_f, 9.0 * scale_f, U.INK, 14)
			U.fill_ellipse(ci, bc, 10.6 * scale_f, 7.6 * scale_f, Color(0.44, 0.33, 0.18, 1.0), 14)
			for k in range(3):
				ci.draw_line(bc + Vector2(-8.0, -4.0 + float(k) * 3.6) * scale_f, bc + Vector2(8.0, -4.0 + float(k) * 3.6) * scale_f, U.with_a(U.INK, 0.4), 1.0 * scale_f, true)
			U.fill_ellipse(ci, bc + Vector2(0.0, -7.0) * scale_f, 10.0 * scale_f, 3.0 * scale_f, U.with_a(U.INK, 0.8), 12)
			if side > 0.0:
				# 筐里露出酒坛口与布
				U.fill_ellipse(ci, bc + Vector2(-2.0, -8.0) * scale_f, 4.4 * scale_f, 3.0 * scale_f, U.RED_CLOTH, 8)
				U.fill_ellipse(ci, bc + Vector2(3.0, -8.4) * scale_f, 5.0 * scale_f, 2.4 * scale_f, U.PAPER_DARK, 8)
	# 行人包袱/褡裢（baiwu：斜挎布包）
	var has_satchel: bool = kind == "baiwu"
	# —— 腿脚 ——
	var leg_col: Color = Color(0.13, 0.13, 0.14, 1.0)
	for side in [-1.0, 1.0]:
		var lx: float = base.x + 4.2 * side * scale_f
		ci.draw_rect(Rect2(lx - 2.6 * scale_f, base.y - 12.0 * scale_f, 5.2 * scale_f, 11.0 * scale_f), leg_col)
		U.fill_ellipse(ci, Vector2(lx + 0.8 * side * scale_f, base.y - 1.0 * scale_f), 4.6 * scale_f, 2.4 * scale_f, Color(0.07, 0.07, 0.08, 1.0), 10)
	# —— 长衫下摆（梯形，带衣褶与破边）——
	var hem_half: float = 13.0 * scale_f
	var hem_bot: float = -11.0 * scale_f
	var torso_top: float = -50.0 * scale_f
	var robe_pts := PackedVector2Array([
		top + Vector2(-11.0 * scale_f, torso_top), top + Vector2(11.0 * scale_f, torso_top),
		top + Vector2(hem_half, hem_bot), top + Vector2(7.0 * scale_f, hem_bot + 1.6 * scale_f),
		top + Vector2(1.0 * scale_f, hem_bot - 0.4 * scale_f), top + Vector2(-5.0 * scale_f, hem_bot + 1.2 * scale_f),
		top + Vector2(-hem_half + 0.6 * scale_f, hem_bot - 0.6 * scale_f),
	])
	ci.draw_colored_polygon(robe_pts, robe2)
	ci.draw_polyline(PackedVector2Array([robe_pts[0], robe_pts[1], robe_pts[2], robe_pts[3], robe_pts[4], robe_pts[5], robe_pts[6], robe_pts[0]]), U.with_a(U.INK, 0.9), 1.8 * scale_f, true)
	# 左侧受光衣面
	ci.draw_colored_polygon(PackedVector2Array([
		top + Vector2(-10.0 * scale_f, torso_top + 2.0 * scale_f), top + Vector2(-2.0 * scale_f, torso_top + 2.0 * scale_f),
		top + Vector2(-4.0 * scale_f, hem_bot - 3.0 * scale_f), top + Vector2(-hem_half + 2.0 * scale_f, hem_bot - 2.0 * scale_f),
	]), robe.lightened(0.06))
	# 衣褶（暗线 + 亮线）
	for k in range(4):
		var fx: float = -8.0 + float(k) * 5.0
		ci.draw_line(top + Vector2(fx * 0.55 * scale_f, torso_top + 16.0 * scale_f), top + Vector2(fx * scale_f, hem_bot - 2.0 * scale_f), U.with_a(U.INK, 0.36), 1.4 * scale_f, true)
		ci.draw_line(top + Vector2((fx * 0.55 + 1.2) * scale_f, torso_top + 16.0 * scale_f), top + Vector2((fx + 1.2) * scale_f, hem_bot - 3.0 * scale_f), U.with_a(robe.lightened(0.25), 0.3), 1.0 * scale_f, true)
	# 腰带 + 垂绦
	var belt_y: float = top.y - 26.0 * scale_f
	ci.draw_rect(Rect2(top.x - 11.6 * scale_f, belt_y, 23.2 * scale_f, 3.8 * scale_f), accent.darkened(0.2))
	ci.draw_line(Vector2(top.x - 11.6 * scale_f, belt_y + 0.6 * scale_f), Vector2(top.x + 11.6 * scale_f, belt_y + 0.6 * scale_f), U.with_a(accent.lightened(0.3), 0.5), 1.0)
	ci.draw_rect(Rect2(top.x - 2.2 * scale_f, belt_y - 0.4 * scale_f, 4.4 * scale_f, 4.8 * scale_f), U.GOLD.darkened(0.1))
	ci.draw_line(Vector2(top.x + 2.0 * scale_f, belt_y + 3.8 * scale_f), Vector2(top.x + 3.6 * scale_f, belt_y + 14.0 * scale_f), accent, 1.8 * scale_f, true)
	ci.draw_line(Vector2(top.x + 3.6 * scale_f, belt_y + 14.0 * scale_f), Vector2(top.x + 2.2 * scale_f, belt_y + 19.0 * scale_f), accent.darkened(0.2), 1.4 * scale_f, true)
	# —— 交领（右衽 V 字白领 + 内衬）——
	ci.draw_colored_polygon(PackedVector2Array([
		top + Vector2(-4.0 * scale_f, torso_top), top + Vector2(0.0, torso_top), top + Vector2(5.0 * scale_f, torso_top + 16.0 * scale_f),
		top + Vector2(2.0 * scale_f, torso_top + 16.0 * scale_f),
	]), accent.darkened(0.05))
	ci.draw_polyline(PackedVector2Array([top + Vector2(-5.0 * scale_f, torso_top), top + Vector2(6.0 * scale_f, torso_top + 19.0 * scale_f)]), accent.lightened(0.25), 1.8 * scale_f, true)
	ci.draw_polyline(PackedVector2Array([top + Vector2(5.0 * scale_f, torso_top), top + Vector2(-1.0 * scale_f, torso_top + 14.0 * scale_f)]), U.with_a(U.PAPER, 0.75), 1.6 * scale_f, true)
	# 补丁/磨损
	if U.h01(seed_id, 31) > 0.3:
		ci.draw_rect(Rect2(top.x - 9.0 * scale_f, top.y - 20.0 * scale_f, 5.0 * scale_f, 5.4 * scale_f), U.with_a(U.with_a(U.PAPER, 0.0).blend(Color(0.3, 0.26, 0.2, 0.8)), 0.8))
		ci.draw_line(top + Vector2(-9.0 * scale_f, -20.0 * scale_f), top + Vector2(-4.0 * scale_f, -20.0 * scale_f), U.with_a(U.PAPER_DARK, 0.7), 0.9 * scale_f, true)
	# —— 袖与手 ——
	var arm_out: float = 15.0 * scale_f
	for side in [-1.0, 1.0]:
		# 大袖
		var sleeve := PackedVector2Array([
			top + Vector2(9.0 * side * scale_f, torso_top + 3.0 * scale_f),
			top + Vector2(arm_out * side, torso_top + 16.0 * scale_f),
			top + Vector2((arm_out + (3.0 if kind == "qingyang" else 0.0)) * side, torso_top + 34.0 * scale_f),
			top + Vector2(8.0 * side * scale_f, torso_top + 30.0 * scale_f),
		])
		ci.draw_colored_polygon(sleeve, robe if side < 0.0 else robe2)
		ci.draw_polyline(PackedVector2Array([sleeve[0], sleeve[1], sleeve[2], sleeve[3]]), U.with_a(U.INK, 0.85), 1.6 * scale_f, true)
		ci.draw_line(top + Vector2(10.0 * side * scale_f, torso_top + 10.0 * scale_f), top + Vector2((arm_out - 1.0) * side, torso_top + 22.0 * scale_f), U.with_a(robe.lightened(0.22), 0.3), 1.2 * scale_f, true)
		# 袖口白边（道人/文人）
		if kind == "qingyang" or kind == "baiwu":
			ci.draw_line(top + Vector2((arm_out + 2.0) * side, torso_top + 28.0 * scale_f), top + Vector2((arm_out - 2.0) * side, torso_top + 34.0 * scale_f), U.with_a(U.PAPER, 0.7), 1.6 * scale_f, true)
		# 手
		var hand: Vector2 = top + Vector2((arm_out - 1.0 + (1.5 if kind == "qingyang" else 0.0)) * side, torso_top + 34.0 * scale_f)
		U.fill_ellipse(ci, hand, 3.4 * scale_f, 3.8 * scale_f, U.INK, 8)
		U.fill_ellipse(ci, hand, 2.4 * scale_f, 2.8 * scale_f, skin.darkened(0.08), 8)
	# —— 身份道具（手前层）——
	if kind == "chen":
		# 拐杖（右手拄地，杖头弯曲 + 铜环）
		var cane_top: Vector2 = top + Vector2(17.0, -46.0) * scale_f
		var cane_bot: Vector2 = base + Vector2(19.0, -1.0) * scale_f
		ci.draw_line(cane_bot, cane_top, U.INK, 4.4 * scale_f, true)
		ci.draw_line(cane_bot + Vector2(0.0, -1.0) * scale_f, cane_top + Vector2(0.0, -1.0) * scale_f, Color(0.45, 0.32, 0.19, 1.0), 2.8 * scale_f, true)
		ci.draw_arc(cane_top + Vector2(-3.0, 3.0) * scale_f, 5.0 * scale_f, -PI * 0.15, PI * 0.8, 8, U.INK, 4.2 * scale_f, true)
		ci.draw_arc(cane_top + Vector2(-3.0, 3.0) * scale_f, 5.0 * scale_f, -PI * 0.15, PI * 0.8, 8, Color(0.52, 0.38, 0.22, 1.0), 2.6 * scale_f, true)
		ci.draw_circle(cane_top + Vector2(1.6, 7.0) * scale_f, 1.8 * scale_f, U.GOLD.darkened(0.1))
		# 烟杆/腰牌
		ci.draw_rect(Rect2(top.x - 4.0 * scale_f, belt_y + 5.0 * scale_f, 5.0 * scale_f, 7.0 * scale_f), U.with_a(U.GOLD.darkened(0.3), 0.9))
	elif kind == "qingyang":
		# 拂尘（左手：竹柄 + 白尾拂丝）
		var fx0: Vector2 = top + Vector2(-16.0, -32.0) * scale_f
		ci.draw_line(fx0, fx0 + Vector2(-5.0, -26.0) * scale_f, U.INK, 3.2 * scale_f, true)
		ci.draw_line(fx0 + Vector2(0.4, -0.6) * scale_f, fx0 + Vector2(-4.6, -25.4) * scale_f, Color(0.5, 0.36, 0.2, 1.0), 2.0 * scale_f, true)
		for k in range(5):
			var a: float = -PI * (0.72 + 0.12 * float(k))
			var tail_end: Vector2 = fx0 + Vector2(-5.0, -26.0) * scale_f + Vector2(cos(a), sin(a)) * 13.0 * scale_f
			ci.draw_line(fx0 + Vector2(-5.0, -26.0) * scale_f, tail_end, U.with_a(U.PAPER.lightened(0.1), 0.9), 1.5 * scale_f, true)
	elif kind == "zhou":
		# 拨浪鼓（右手摇鼓） + 汗巾
		var drum_c: Vector2 = top + Vector2(19.0, -6.0) * scale_f
		ci.draw_line(drum_c, drum_c + Vector2(0.0, 12.0) * scale_f, U.INK, 2.8 * scale_f, true)
		ci.draw_line(drum_c + Vector2(0.6, 0.0) * scale_f, drum_c + Vector2(0.6, 12.0) * scale_f, Color(0.5, 0.36, 0.2, 1.0), 1.6 * scale_f, true)
		U.fill_ellipse(ci, drum_c, 8.4 * scale_f, 3.0 * scale_f, U.INK, 12)
		U.fill_ellipse(ci, drum_c + Vector2(0.0, -1.0) * scale_f, 7.4 * scale_f, 2.6 * scale_f, U.RED_CLOTH.lightened(0.1), 12)
		ci.draw_circle(drum_c + Vector2(-7.6, 0.0) * scale_f, 1.3 * scale_f, U.PAPER_DARK)
		ci.draw_circle(drum_c + Vector2(7.6, 0.0) * scale_f, 1.3 * scale_f, U.PAPER_DARK)
	elif kind == "ashou":
		# 手里攥着染红的小纸鸢/竹蜻蜓
		var toy_c: Vector2 = top + Vector2(15.0, -30.0) * scale_f
		ci.draw_line(toy_c, toy_c + Vector2(0.0, 12.0) * scale_f, U.INK, 2.4 * scale_f, true)
		ci.draw_line(toy_c + Vector2(0.6, 0.0) * scale_f, toy_c + Vector2(0.6, 12.0) * scale_f, U.WOOD_LIGHT, 1.4 * scale_f, true)
		for k in range(3):
			var a2: float = TAU * float(k) / 3.0 + 0.3
			U.draw_leaf(ci, toy_c + Vector2(cos(a2), sin(a2)) * 5.0 * scale_f, 6.0 * scale_f, a2, U.with_a(U.RED_BRIGHT, 0.95))
		ci.draw_circle(toy_c, 1.8 * scale_f, U.GOLD)
	elif kind == "baiwu":
		# 斜挎布包 + 腰侧折扇
		ci.draw_line(top + Vector2(8.0, torso_top + 4.0) * scale_f, top + Vector2(-10.0, -16.0) * scale_f, Color(0.4, 0.3, 0.2, 0.95), 2.2 * scale_f, true)
		var bag := Rect2(top.x + 7.0 * scale_f, top.y - 22.0 * scale_f, 11.0 * scale_f, 12.0 * scale_f)
		ci.draw_rect(bag, U.INK)
		ci.draw_rect(bag.grow(-1.2 * scale_f), Color(0.33, 0.25, 0.17, 1.0))
		ci.draw_rect(Rect2(bag.position.x + 0.6 * scale_f, bag.position.y + 1.0 * scale_f, bag.size.x - 1.2 * scale_f, 4.0 * scale_f), Color(0.4, 0.31, 0.2, 1.0))
		ci.draw_circle(bag.position + Vector2(5.5, 6.0) * scale_f, 1.4 * scale_f, U.GOLD.darkened(0.1))
		# 围巾尾
		ci.draw_polyline(PackedVector2Array([top + Vector2(8.0, torso_top + 2.0) * scale_f, top + Vector2(13.0, torso_top + 16.0) * scale_f, top + Vector2(12.0, torso_top + 26.0) * scale_f]), accent, 3.0 * scale_f, true)
	# —— 头颈 ——
	var neck: Vector2 = top + Vector2(0.0, -52.0) * scale_f
	if kind == "ashou":
		neck = top + Vector2(0.0, -54.0) * scale_f
	ci.draw_rect(Rect2(neck.x - 3.4 * scale_f, neck.y - 2.0 * scale_f, 6.8 * scale_f, 7.0 * scale_f), skin.darkened(0.16))
	var head_c: Vector2 = neck + Vector2(0.0, -11.0) * scale_f
	if kind == "ashou":
		head_c = neck + Vector2(0.0, -10.0) * scale_f
	var head_r: float = 9.6 * scale_f
	# 后发
	U.fill_ellipse(ci, head_c + Vector2(0.6, -2.4) * scale_f, head_r + 1.8 * scale_f, head_r + 2.4 * scale_f, U.with_a(U.INK, 0.95), 16)
	# 脸（受光左面 + 暗右面）
	U.fill_ellipse(ci, head_c + Vector2(0.0, 1.0) * scale_f, head_r - 0.6 * scale_f, head_r - 0.2 * scale_f, skin.darkened(0.1), 16)
	U.fill_ellipse(ci, head_c + Vector2(-2.2, 0.2) * scale_f, head_r * 0.6 * scale_f, head_r * 0.78 * scale_f, skin.lightened(0.08), 12)
	# 头发（额发/鬓角）
	U.fill_ellipse(ci, head_c + Vector2(0.0, -4.4) * scale_f, head_r + 0.4 * scale_f, head_r * 0.68 * scale_f, hair_col, 16)
	U.fill_ellipse(ci, head_c + Vector2(-6.6, -1.6) * scale_f, 3.4 * scale_f, 5.6 * scale_f, hair_col, 10)
	U.fill_ellipse(ci, head_c + Vector2(6.6, -1.6) * scale_f, 3.4 * scale_f, 5.6 * scale_f, hair_col, 10)
	# 发丝高光
	ci.draw_line(head_c + Vector2(-4.0, -9.0) * scale_f, head_c + Vector2(3.0, -10.4) * scale_f, U.with_a(hair_col.lightened(0.4), 0.5), 1.2 * scale_f, true)
	# 五官（眼、眉、鼻、口），差异：村长老眼眉白须；道人长须；小孩大眼；货郎笑纹；外来客沉眼
	var eye_y: float = head_c.y + 1.0 * scale_f
	for side in [-1.0, 1.0]:
		var ex: float = head_c.x + 3.4 * side * scale_f
		if kind == "ashou":
			U.fill_ellipse(ci, Vector2(ex, eye_y), 2.2 * scale_f, 2.5 * scale_f, Color(0.06, 0.06, 0.08, 0.96), 10)
			ci.draw_circle(Vector2(ex - 0.6 * side * scale_f, eye_y - 0.7 * scale_f), 0.7 * scale_f, U.with_a(U.MOON, 0.85))
		else:
			ci.draw_line(Vector2(ex - 1.8 * scale_f, eye_y), Vector2(ex + 1.8 * scale_f, eye_y), Color(0.07, 0.06, 0.06, 0.95), 1.7 * scale_f, true)
			ci.draw_circle(Vector2(ex, eye_y), 0.8 * scale_f, U.with_a(U.INK, 0.9))
		# 眉（白/灰/黑 按身份）
		var brow_col: Color = hair_col.darkened(0.1) if kind in ["chen", "qingyang"] else U.INK
		ci.draw_line(Vector2(ex - 2.4 * scale_f, eye_y - 3.4 * scale_f), Vector2(ex + 2.2 * scale_f, eye_y - 3.8 * scale_f + (0.8 if kind == "chen" else 0.0) * scale_f), U.with_a(brow_col, 0.9), 1.4 * scale_f, true)
	# 鼻影与嘴
	ci.draw_line(head_c + Vector2(0.2, 1.6) * scale_f, head_c + Vector2(0.8, 4.0) * scale_f, U.with_a(U.INK, 0.4), 1.0 * scale_f, true)
	var mouth_y: float = head_c.y + 5.8 * scale_f
	if kind == "ashou":
		ci.draw_line(Vector2(head_c.x - 2.0 * scale_f, mouth_y), Vector2(head_c.x + 2.0 * scale_f, mouth_y - 0.4 * scale_f), Color(0.4, 0.16, 0.14, 0.9), 1.4 * scale_f, true)
	else:
		ci.draw_line(Vector2(head_c.x - 2.6 * scale_f, mouth_y), Vector2(head_c.x + 2.6 * scale_f, mouth_y), Color(0.24, 0.13, 0.11, 0.9), 1.3 * scale_f, true)
		ci.draw_line(Vector2(head_c.x - 2.4 * scale_f, mouth_y - 0.8 * scale_f), Vector2(head_c.x - 3.0 * scale_f, mouth_y - 2.2 * scale_f), U.with_a(U.INK, 0.3), 1.0 * scale_f, true)
	# 皱纹（年长者）
	if kind == "chen" or kind == "zhou":
		for k in range(2):
			ci.draw_line(head_c + Vector2(-6.0, -0.6 + float(k) * 1.6) * scale_f, head_c + Vector2(-3.6, 0.2 + float(k) * 1.6) * scale_f, U.with_a(U.INK, 0.35), 0.9 * scale_f, true)
		ci.draw_line(head_c + Vector2(1.0, -5.0) * scale_f, head_c + Vector2(4.0, -5.2) * scale_f, U.with_a(U.INK, 0.3), 0.9 * scale_f, true)
	# —— 头发造型 / 头饰 ——
	match kind:
		"chen":
			# 发髻 + 木簪；长白须垂胸
			U.fill_ellipse(ci, head_c + Vector2(0.0, -10.6) * scale_f, 5.4 * scale_f, 4.4 * scale_f, U.HAIR_GREY.darkened(0.15), 12)
			ci.draw_line(head_c + Vector2(-6.0, -11.6) * scale_f, head_c + Vector2(6.0, -12.4) * scale_f, U.WOOD_LIGHT, 2.0 * scale_f, true)
			# 长须（3 绺，白/灰）
			for k in range(3):
				var bx: float = -4.0 + float(k) * 4.0
				ci.draw_polyline(PackedVector2Array([
					head_c + Vector2(bx, 6.0) * scale_f, head_c + Vector2(bx + float(k - 1) * 0.8, 16.0) * scale_f,
					head_c + Vector2(bx + float(k - 1) * 1.8, 27.0 + float(k % 2) * 2.0) * scale_f,
				]), U.with_a(Color(0.8, 0.8, 0.77), 0.95) if k != 1 else U.with_a(Color(0.66, 0.66, 0.63), 0.9), 2.2 * scale_f, true)
			# 八字胡
			for side in [-1.0, 1.0]:
				ci.draw_line(head_c + Vector2(1.0 * side, 4.8) * scale_f, head_c + Vector2(5.0 * side, 5.6) * scale_f, Color(0.78, 0.78, 0.75, 0.9), 1.8 * scale_f, true)
		"qingyang":
			# 道冠（黑色小冠 + 金饰 + 横簪）+ 山羊须
			ci.draw_rect(Rect2(head_c.x - 5.6 * scale_f, head_c.y - 17.0 * scale_f, 11.2 * scale_f, 6.6 * scale_f), Color(0.12, 0.13, 0.15, 1.0))
			ci.draw_rect(Rect2(head_c.x - 3.0 * scale_f, head_c.y - 20.4 * scale_f, 6.0 * scale_f, 4.2 * scale_f), Color(0.14, 0.15, 0.17, 1.0))
			U.fill_ellipse(ci, head_c + Vector2(0.0, -20.8) * scale_f, 2.2 * scale_f, 2.0 * scale_f, U.GOLD.darkened(0.1), 8)
			ci.draw_line(head_c + Vector2(-9.0, -15.0) * scale_f, head_c + Vector2(9.0, -15.6) * scale_f, U.GOLD.darkened(0.15), 1.8 * scale_f, true)
			ci.draw_rect(Rect2(head_c.x - 1.6 * scale_f, head_c.y - 12.0 * scale_f, 3.2 * scale_f, 3.2 * scale_f), U.GOLD.darkened(0.3))
			for k in range(2):
				var gx: float = -2.0 + float(k) * 4.0
				ci.draw_polyline(PackedVector2Array([
					head_c + Vector2(gx, 6.4) * scale_f, head_c + Vector2(gx * 0.8, 15.0) * scale_f, head_c + Vector2(gx * 0.4, 23.0) * scale_f,
				]), U.with_a(Color(0.1, 0.1, 0.11), 0.92), 2.0 * scale_f, true)
		"zhou":
			# 斗笠 + 系绳 + 耳后汗巾
			var hat_top: Vector2 = head_c + Vector2(0.0, -6.0) * scale_f
			var hat := PackedVector2Array([
				hat_top + Vector2(-19.0, 4.0) * scale_f, hat_top + Vector2(-10.0, -8.0) * scale_f,
				hat_top + Vector2(0.0, -15.0) * scale_f, hat_top + Vector2(10.0, -8.0) * scale_f,
				hat_top + Vector2(19.0, 4.0) * scale_f, hat_top + Vector2(9.0, 7.0) * scale_f, hat_top + Vector2(-9.0, 7.0) * scale_f,
			])
			ci.draw_colored_polygon(hat, Color(0.32, 0.26, 0.14, 1.0))
			ci.draw_colored_polygon(PackedVector2Array([hat[0], hat[1], hat[2], hat_top + Vector2(0.0, 6.4) * scale_f, hat[6]]), Color(0.46, 0.38, 0.21, 0.85))
			for k in range(5):
				var u: float = float(k) / 4.0
				ci.draw_line(hat_top + Vector2(0.0, -15.0) * scale_f, hat_top + Vector2(lerpf(-19.0, 19.0, u), 4.0 + 3.0 * sin(u * PI)) * scale_f, U.with_a(Color(0.17, 0.13, 0.07), 0.6), 1.1 * scale_f, true)
			ci.draw_polyline(PackedVector2Array([hat[0], hat[6], hat[5], hat[4]]), U.with_a(U.INK, 0.85), 1.6 * scale_f, true)
			ci.draw_polyline(PackedVector2Array([hat_top + Vector2(-15.0, 6.0) * scale_f, head_c + Vector2(-6.0, 9.0) * scale_f, head_c + Vector2(0.0, 11.6) * scale_f, head_c + Vector2(6.0, 9.0) * scale_f, hat_top + Vector2(15.0, 6.0) * scale_f]), U.with_a(Color(0.6, 0.5, 0.3), 0.8), 1.2 * scale_f, true)
			# 蓑衣肩（稻草披肩）
			for k in range(9):
				var sx2: float = -14.0 + float(k) * 3.5
				ci.draw_line(top + Vector2(sx2, torso_top + 1.0) * scale_f, top + Vector2(sx2 + (float(k) - 4.0) * 0.6, torso_top + 12.0 + 3.0 * float(k % 2)) * scale_f, Color(0.5, 0.4, 0.21, 0.85), 1.6 * scale_f, true)
		"ashou":
			# 双髻（两个小揪揪）+ 红头绳
			for side in [-1.0, 1.0]:
				U.fill_ellipse(ci, head_c + Vector2(6.6 * side, -9.4) * scale_f, 3.8 * scale_f, 3.8 * scale_f, hair_col, 12)
				ci.draw_line(head_c + Vector2(4.6 * side, -7.0) * scale_f, head_c + Vector2(8.2 * side, -7.4) * scale_f, U.RED_BRIGHT, 1.8 * scale_f, true)
				ci.draw_line(head_c + Vector2(7.0 * side, -6.2) * scale_f, head_c + Vector2(9.0 * side, -1.0) * scale_f, U.with_a(U.RED_BRIGHT, 0.85), 1.4 * scale_f, true)
			# 虎头帽/肚兜红边
			ci.draw_line(head_c + Vector2(-8.0, -6.0) * scale_f, head_c + Vector2(8.0, -6.0) * scale_f, U.with_a(U.RED_CLOTH.lightened(0.15), 0.8), 1.4 * scale_f, true)
			# 红肚兜边
			ci.draw_line(top + Vector2(-7.0, torso_top + 12.0) * scale_f, top + Vector2(0.0, torso_top + 20.0) * scale_f, U.RED_BRIGHT.darkened(0.1), 2.4 * scale_f, true)
			ci.draw_line(top + Vector2(7.0, torso_top + 12.0) * scale_f, top + Vector2(0.0, torso_top + 20.0) * scale_f, U.RED_BRIGHT.darkened(0.1), 2.4 * scale_f, true)
		"baiwu":
			# 外来客：短发 + 围巾 + 呢帽檐（或无帽）
			U.fill_ellipse(ci, head_c + Vector2(0.0, -5.6) * scale_f, head_r + 1.0 * scale_f, 5.6 * scale_f, Color(0.15, 0.13, 0.12, 1.0), 14)
			ci.draw_line(head_c + Vector2(-8.0, -5.0) * scale_f, head_c + Vector2(7.0, -7.4) * scale_f, U.with_a(Color(0.32, 0.26, 0.2), 0.8), 1.4 * scale_f, true)
			ci.draw_rect(Rect2(head_c.x - 8.6 * scale_f, head_c.y + 7.6 * scale_f, 17.2 * scale_f, 5.0 * scale_f), accent.darkened(0.05))
			ci.draw_line(head_c + Vector2(-8.0, 8.4) * scale_f, head_c + Vector2(8.0, 8.4) * scale_f, U.with_a(accent.lightened(0.3), 0.5), 1.0 * scale_f, true)
			ci.draw_line(head_c + Vector2(-9.0, -6.4) * scale_f, head_c + Vector2(-11.0, -12.0) * scale_f, Color(0.15, 0.13, 0.12, 1.0), 2.2 * scale_f, true)
		_:
			U.fill_ellipse(ci, head_c + Vector2(0.0, -10.0) * scale_f, 4.6 * scale_f, 3.8 * scale_f, hair_col, 10)
	# 头部外描边（墨线，统一轮廓）
	ci.draw_arc(head_c + Vector2(0.0, 0.4) * scale_f, head_r + 0.8 * scale_f, 0.0, TAU, 20, U.with_a(U.INK, 0.85), 1.5 * scale_f, true)
	# 体描边（衣摆轮廓）
	ci.draw_polyline(PackedVector2Array([
		top + Vector2(-11.0 * scale_f, torso_top), top + Vector2(-hem_half, hem_bot),
		top + Vector2(-hem_half + 0.6 * scale_f, hem_bot - 0.6 * scale_f), top + Vector2(hem_half, hem_bot),
		top + Vector2(11.0 * scale_f, torso_top),
	]), U.with_a(U.INK, 0.85), 1.7 * scale_f, true)


static func draw_npc_placeholder(ci: CanvasItem, foot: Vector2, kind: String, t: float) -> void:
	# 通用入口（供测试或缺数据时调用）
	draw_npc(ci, foot, kind, kind, kind, t)
