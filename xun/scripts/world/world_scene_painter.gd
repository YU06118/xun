extends RefCounted
## 荒废古村场景绘制（分层：静态背景 / 动态物件 / 前景氛围）。
## 静态层只画一次；动态层每帧重绘；前景层在玩家之上（雾、光柱、树影、暗角）。
## 所有静态函数由 scripts/world/world_area.gd 的 Canvas 子节点调用；贴图存在则用贴图，
## 缺失时回退到 world_props_painter.gd 的程序化精细绘制。

const U := preload("res://scripts/world/world_paint_util.gd")
const P := preload("res://scripts/world/world_props_painter.gd")

const POOL_TEX_SCALE := 1.3125
const ANCH_HALL := Vector2(0.5, 224.0 / 240.0)
const ANCH_HOUSE := Vector2(0.5, 176.0 / 192.0)
const ANCH_SHRINE := Vector2(0.5, 112.0 / 128.0)
const ANCH_WELL := Vector2(0.5, 104.0 / 144.0)
const ANCH_TREE := Vector2(0.5, 304.0 / 352.0)
const ANCH_SCARE := Vector2(0.5, 88.0 / 96.0)
const ANCH_LANTERN := Vector2(0.5, 6.0 / 64.0)
const ANCH_JAR := Vector2(0.5, 88.0 / 96.0)
const ANCH_BASKET := Vector2(0.5, 58.0 / 64.0)
const ANCH_STUMP := Vector2(0.5, 84.0 / 96.0)
const ANCH_NPC := Vector2(0.5, 76.0 / 80.0)

const C_LABEL := Color(0.93, 0.9, 0.82, 1.0)
const C_LABEL_DIM := Color(0.6, 0.63, 0.63, 0.9)


static func _tex(w, key: String) -> Texture2D:
	return w._textures.get(key, null) as Texture2D


static func _draw_sprite(ci: CanvasItem, w, key: String, foot: Vector2, anchor_ratio: Vector2, modulate: Color = Color.WHITE, scale_f: float = 1.0) -> bool:
	var tex: Texture2D = _tex(w, key)
	if tex == null:
		return false
	var size: Vector2 = tex.get_size() * scale_f
	ci.draw_texture_rect(tex, Rect2(foot - size * anchor_ratio, size), false, modulate)
	return true


static func _label(ci: CanvasItem, w, text: String, center: Vector2, font_size: int = 15, col: Color = C_LABEL, with_bg: bool = true) -> void:
	if text == "":
		return
	# 高清文字层就绪后，名牌改由 WorldLabelOverlay 在屏幕空间 1:1 绘制；
	# 这里保留原世界空间回退路径，供无 CanvasLayer 的测试/降级场景使用。
	if w != null and bool(w.get("_screen_labels_ready")):
		return
	var font: Font = w._font
	if font == null:
		font = ThemeDB.fallback_font
	var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var wd: float = maxf(tw + 24.0, 48.0)
	var ht: float = float(font_size) + 12.0
	if with_bg:
		U.draw_label_plate(ci, center, wd, ht, Color(0.045, 0.055, 0.06, 1.0), U.GOLD, 0.68)
	var baseline := Vector2(center.x - tw * 0.5, center.y + float(font_size) * 0.36)
	ci.draw_string(font, baseline + Vector2(1.2, 1.2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.02, 0.02, 0.025, 0.85))
	ci.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


## 实体排序键：地面 y + z_height（高台分层）。供 _entities 排序与回归测试共用。
static func _entity_sort_key(it: Dictionary) -> float:
	return float(it.get("y", 0.0)) + float(it.get("z", 0.0))


static func _entity_less(a: Dictionary, b: Dictionary) -> bool:
	return _entity_sort_key(a) < _entity_sort_key(b)


# ——————————————————————————————— 静态层：地面 ———————————————————————————————

static func paint_static(ci: CanvasItem, w) -> void:
	_ground(ci, w)
	_environment_detail_pass(ci, w)
	_roads(ci, w)
	_fields(ci, w)
	_yard(ci, w)
	_pool_ground(ci, w)
	_plazas(ci, w)
	_buildings(ci, w)
	_shrine_static(ci, w)
	_well_static(ci, w)
	_old_well_static(ci, w)
	_tree_static(ci, w)
	_scatter_static(ci, w)
	_static_border(ci, w)


## V1 环境重构：以“可读的地表分区 + 路径边缘 + 局部生活痕迹”打破大面积重复地面。
## 只绘制静态装饰，不修改碰撞、交互点、NPC/任务数据或地图尺寸。
static func _environment_detail_pass(ci: CanvasItem, w) -> void:
	var W: float = w.world_width
	var H: float = w.world_height

	# 村外边缘的疏密植被带：边缘更密、村道与活动空间更干净。
	var bands: Array = [
		[90.0, 190.0, 560.0, 0.72], [W - 90.0, 190.0, 560.0, 0.72],
		[100.0, H - 150.0, 620.0, 0.68], [W - 110.0, H - 150.0, 620.0, 0.68],
		[W * 0.50, 95.0, 760.0, 0.48], [W * 0.50, H - 80.0, 820.0, 0.58],
	]
	for bi in range(bands.size()):
		var band: Array = bands[bi]
		var center := Vector2(float(band[0]), float(band[1]))
		var spread: float = float(band[2])
		var density: float = float(band[3])
		for i in range(34):
			var seed_id: int = 7100 + bi * 101 + i
			if U.h01(seed_id, 1) > density:
				continue
			var p := center + Vector2(
				U.hs(seed_id, 2) * spread,
				U.hs(seed_id, 3) * 88.0
			)
			if p.x < 28.0 or p.x > W - 28.0 or p.y < 28.0 or p.y > H - 28.0:
				continue
			var scale_f: float = 0.72 + U.h01(seed_id, 4) * 0.72
			U.soft_ellipse(ci, p + Vector2(0.0, 4.0), 12.0 * scale_f, 5.0 * scale_f, Color(0.018, 0.035, 0.03, 0.34), 2)
			U.draw_grass_tuft(ci, p, 8.0 + 8.0 * scale_f, U.h01(seed_id, 5) > 0.48, seed_id, 0.0)
			if U.h01(seed_id, 6) > 0.66:
				U.fill_ellipse(ci, p + Vector2(7.0, 2.0), 3.8, 2.2, Color(0.24, 0.29, 0.25, 0.72), 8)

	# 路边脚印/碎石：沿现有道路采样，强调“有人走过”的生活痕迹。
	for ri in range(w._roads.size()):
		var road: Array = w._roads[ri]
		if road.size() < 2:
			continue
		var samples: Array = U.walk_polyline(road, 76.0, 29.0)
		for si in range(samples.size()):
			var sample: Dictionary = samples[si]
			var pos: Vector2 = sample["pos"]
			var dir: Vector2 = sample["dir"]
			var normal := Vector2(-dir.y, dir.x)
			var seed_id: int = 8200 + ri * 173 + si
			if U.h01(seed_id, 1) > 0.58:
				continue
			var side: float = -1.0 if U.h01(seed_id, 2) > 0.5 else 1.0
			var p: Vector2 = pos + normal * side * (51.0 + U.h01(seed_id, 3) * 17.0)
			var radius: float = 2.0 + U.h01(seed_id, 4) * 3.0
			U.fill_ellipse(ci, p + Vector2(1.0, 2.0), radius * 1.5, radius * 0.72, Color(0.018, 0.024, 0.022, 0.30), 8)
			U.fill_ellipse(ci, p, radius * 1.25, radius * 0.68, Color(0.34, 0.36, 0.32, 0.64), 8)
			ci.draw_line(p + Vector2(-radius, -1.0), p + Vector2(radius * 0.5, -1.0), Color(0.62, 0.62, 0.53, 0.28), 1.0, true)

	# 低洼积水与冷色反光，分布在道路转折和池塘以外的空地。
	var puddles: Array = [
		[620.0, 1000.0, 36.0, 11.0], [980.0, 1000.0, 29.0, 9.0],
		[1450.0, 890.0, 42.0, 12.0], [1690.0, 960.0, 31.0, 10.0],
		[1180.0, 760.0, 26.0, 8.0], [760.0, 1460.0, 34.0, 10.0],
	]
	for i in range(puddles.size()):
		var item: Array = puddles[i]
		var c := Vector2(float(item[0]), float(item[1]))
		var rx: float = float(item[2])
		var ry: float = float(item[3])
		U.soft_ellipse(ci, c + Vector2(0.0, 3.0), rx + 5.0, ry + 3.0, Color(0.012, 0.025, 0.028, 0.42), 2)
		U.fill_ellipse(ci, c, rx, ry, Color(0.10, 0.17, 0.18, 0.34), 16)
		ci.draw_arc(c, rx * 0.72, PI * 1.08, PI * 1.86, 18, Color(0.68, 0.75, 0.70, 0.30), 1.4, true)
		ci.draw_line(c + Vector2(-rx * 0.36, -1.0), c + Vector2(rx * 0.22, -1.0), Color(0.78, 0.79, 0.69, 0.26), 1.0, true)

	# 建筑/树木落地阴影加强：让大物件与地面产生接触关系，而非像贴纸一样浮在地表。
	var anchors: Array = []
	for house in w._houses:
		anchors.append([house["pos"], float(house["w"]) * 0.58, 13.0])
	anchors.append([w._hall_pos, 250.0, 26.0])
	anchors.append([w._tree_pos, 142.0, 24.0])
	anchors.append([w._shrine_pos, 62.0, 13.0])
	anchors.append([w._well_pos, 48.0, 10.0])
	for anchor in anchors:
		var p: Vector2 = anchor[0]
		var rx: float = float(anchor[1])
		var ry: float = float(anchor[2])
		U.soft_ellipse(ci, p + Vector2(0.0, 5.0), rx, ry, Color(0.012, 0.018, 0.018, 0.34), 3)


static func _ground(ci: CanvasItem, w) -> void:
	var W: float = w.world_width
	var H: float = w.world_height
	var dirt: Texture2D = _tex(w, "tile_dirt")
	ci.draw_rect(Rect2(0.0, 0.0, W, H), Color(0.075, 0.09, 0.095, 1.0))
	if dirt != null:
		U.tex_poly(ci, dirt, U.quad(Rect2(0.0, 0.0, W, H)), Color(1.0, 1.0, 0.96, 1.0), 128.0)
		ci.draw_rect(Rect2(0.0, 0.0, W, H), Color(0.06, 0.1, 0.12, 0.12))
	else:
		_ground_fallback(ci, w)

	var grass: Texture2D = _tex(w, "tile_grass")
	var moss: Texture2D = _tex(w, "tile_moss")
	var mud: Texture2D = _tex(w, "tile_mud")
	var stone: Texture2D = _tex(w, "tile_stone")

	# 草地大斑（村外围与树下）
	var grass_spots: Array = [
		[160.0, 230.0, 260.0, 200.0, 0.82], [2450.0, 210.0, 240.0, 180.0, 0.82],
		[130.0, 1660.0, 280.0, 200.0, 0.82], [2450.0, 1670.0, 240.0, 190.0, 0.84],
		[260.0, 1240.0, 270.0, 130.0, 0.9], [1230.0, 130.0, 340.0, 120.0, 0.72],
		[2360.0, 900.0, 210.0, 230.0, 0.78], [880.0, 1640.0, 210.0, 140.0, 0.72],
		[1760.0, 1630.0, 290.0, 150.0, 0.74], [420.0, 440.0, 230.0, 150.0, 0.72],
		[1650.0, 950.0, 130.0, 90.0, 0.62], [1150.0, 860.0, 150.0, 85.0, 0.55],
		[720.0, 620.0, 140.0, 90.0, 0.55],
	]
	for i in range(grass_spots.size()):
		var gs: Array = grass_spots[i]
		var gp := Vector2(float(gs[0]), float(gs[1]))
		if grass != null:
			U.tex_ellipse(ci, grass, gp, float(gs[2]), float(gs[3]), Color(0.74, 0.88, 0.82, float(gs[4])), 128.0, 0.42, 1000 + i)
		else:
			U.soft_ellipse(ci, gp, float(gs[2]) * 0.9, float(gs[3]) * 0.9, Color(0.15, 0.24, 0.19, 0.55), 3)

	# 泥地斑（池边、路边、田边）
	var mud_spots: Array = [
		[1980.0, 790.0, 340.0, 220.0, 0.92], [120.0, 1200.0, 160.0, 90.0, 0.8],
		[900.0, 1130.0, 220.0, 110.0, 0.5], [1330.0, 760.0, 130.0, 110.0, 0.55],
		[1560.0, 480.0, 170.0, 110.0, 0.6], [1080.0, 660.0, 140.0, 90.0, 0.55],
		[860.0, 930.0, 150.0, 85.0, 0.55], [2250.0, 1300.0, 220.0, 170.0, 0.6],
		[420.0, 1500.0, 260.0, 170.0, 0.5], [1700.0, 1050.0, 180.0, 100.0, 0.6],
	]
	for i in range(mud_spots.size()):
		var ms: Array = mud_spots[i]
		var mp := Vector2(float(ms[0]), float(ms[1]))
		if mud != null:
			U.tex_ellipse(ci, mud, mp, float(ms[2]), float(ms[3]), Color(0.86, 0.84, 0.76, float(ms[4])), 128.0, 0.45, 1100 + i)
		else:
			U.soft_ellipse(ci, mp, float(ms[2]) * 0.85, float(ms[3]) * 0.85, Color(0.2, 0.19, 0.14, 0.5), 3)

	# 青苔斑（井台、池沿、树根、墙根、石缝）
	var moss_spots: Array = [
		[1080.0, 660.0, 120.0, 70.0, 0.8], [260.0, 1240.0, 120.0, 64.0, 0.8],
		[880.0, 910.0, 120.0, 64.0, 0.72], [1350.0, 430.0, 220.0, 50.0, 0.55],
		[540.0, 730.0, 140.0, 60.0, 0.55], [1020.0, 1350.0, 130.0, 52.0, 0.55],
		[1560.0, 550.0, 130.0, 52.0, 0.5], [2300.0, 585.0, 120.0, 46.0, 0.5],
		[1740.0, 700.0, 70.0, 50.0, 0.6], [2220.0, 830.0, 80.0, 50.0, 0.6],
		[1150.0, 1100.0, 170.0, 90.0, 0.35],
	]
	for i in range(moss_spots.size()):
		var mos: Array = moss_spots[i]
		var mop := Vector2(float(mos[0]), float(mos[1]))
		if moss != null:
			U.tex_ellipse(ci, moss, mop, float(mos[2]), float(mos[3]), Color(0.82, 0.92, 0.82, float(mos[4]) * 0.9), 128.0, 0.5, 1200 + i)
		else:
			U.soft_ellipse(ci, mop, float(mos[2]) * 0.8, float(mos[3]) * 0.8, Color(0.17, 0.27, 0.2, 0.55), 3)

	# 石板斑（晒谷场、祠堂前、土地庙前、井台、村口）
	var stone_spots: Array = [
		[1150.0, 1120.0, 170.0, 96.0, 0.95], [1350.0, 478.0, 250.0, 68.0, 0.95],
		[880.0, 950.0, 118.0, 58.0, 0.9], [1080.0, 690.0, 100.0, 54.0, 0.88],
		[700.0, 1100.0, 120.0, 62.0, 0.62], [1480.0, 980.0, 120.0, 56.0, 0.55],
		[1900.0, 950.0, 100.0, 50.0, 0.5],
	]
	for i in range(stone_spots.size()):
		var ss: Array = stone_spots[i]
		var sp := Vector2(float(ss[0]), float(ss[1]))
		if stone != null:
			U.tex_ellipse(ci, stone, sp, float(ss[2]), float(ss[3]), Color(0.86, 0.9, 0.88, float(ss[4])), 128.0, 0.3, 1300 + i)
		else:
			U.soft_ellipse(ci, sp, float(ss[2]) + 16.0, float(ss[3]) + 12.0, Color(0.12, 0.115, 0.095, 0.7), 3)
			U.draw_flagstones_ellipse(ci, sp, float(ss[2]), float(ss[3]), Vector2(46.0, 25.0), Color(0.225, 0.255, 0.262, 1.0), 1300 + i, 0.42)


static func _ground_fallback(ci: CanvasItem, w) -> void:
	var W: float = w.world_width
	var H: float = w.world_height
	U.vgrad_rect4(ci, Rect2(0.0, 0.0, W, H), Color(0.14, 0.17, 0.165), Color(0.105, 0.125, 0.12))
	for p in w._patches:
		U.soft_ellipse(ci, p["pos"], float(p["size"].x) * 0.5, float(p["size"].y) * 0.5, p["color"], 3)
	for i in range(1300):
		var x: float = U.h01(i, 11) * W
		var y: float = U.h01(i, 12) * H
		var c: Color = Color(0.2, 0.24, 0.22, 0.25) if i % 3 != 0 else Color(0.08, 0.1, 0.09, 0.3)
		ci.draw_circle(Vector2(x, y), 1.0 + 1.5 * U.h01(i, 13), c)
	for i in range(36):
		var px: float = U.h01(i, 21) * W
		var py: float = U.h01(i, 22) * H
		var pts := PackedVector2Array([Vector2(px, py)])
		for k in range(3):
			px += U.hs(i * 7 + k, 23) * 22.0
			py += 8.0 + U.h01(i * 5 + k, 24) * 14.0
			pts.append(Vector2(px, py))
		ci.draw_polyline(pts, Color(0.05, 0.06, 0.055, 0.45), 1.2, true)


static func _roads(ci: CanvasItem, w) -> void:
	var mud: Texture2D = _tex(w, "tile_mud")
	for ri in range(w._roads.size()):
		var road: Array = w._roads[ri]
		if road.size() < 2:
			continue
		var pts := PackedVector2Array(road)
		ci.draw_polyline(pts, Color(0.055, 0.07, 0.065, 0.85), 98.0, true)
		ci.draw_polyline(pts, Color(0.2, 0.215, 0.18, 0.96), 84.0, true)
		ci.draw_polyline(pts, Color(0.265, 0.265, 0.215, 0.5), 62.0, true)
		if mud != null:
			var samples: Array = U.walk_polyline(road, 44.0, 15.0)
			for s in samples:
				var sp: Vector2 = s["pos"]
				U.tex_ellipse(ci, mud, sp + Vector2(0.0, 4.0), 52.0, 30.0, Color(0.82, 0.82, 0.76, 0.6), 128.0, 0.55, 0, 14)
		var samples2: Array = U.walk_polyline(road, 34.0, 7.0)
		for s2 in samples2:
			var pos: Vector2 = s2["pos"]
			var dir: Vector2 = s2["dir"]
			var n := Vector2(-dir.y, dir.x)
			for side in [-1.0, 1.0]:
				var c: Vector2 = pos + n * 11.0 * side
				ci.draw_line(c - dir * 10.0, c + dir * 10.0, Color(0.09, 0.09, 0.07, 0.28), 2.2, true)
				ci.draw_line(c - dir * 10.0 + Vector2(0.0, 1.6), c + dir * 10.0 + Vector2(0.0, 1.6), Color(0.36, 0.35, 0.29, 0.22), 1.0, true)
			var hval: float = U.h01(int(pos.x * 3.0 + pos.y * 7.0), ri * 17)
			if hval > 0.6:
				var sp2: Vector2 = pos + n * U.hs(int(pos.x + ri * 31), 3) * 30.0
				ci.draw_circle(sp2, 1.4, Color(0.5, 0.52, 0.5, 0.5))
				ci.draw_circle(sp2 + Vector2(0.6, 0.6), 0.9, Color(0.08, 0.09, 0.09, 0.4))
		var samples3: Array = U.walk_polyline(road, 62.0, 23.0)
		for s3 in samples3:
			var p3: Vector2 = s3["pos"]
			var n2 := Vector2(-(s3["dir"] as Vector2).y, (s3["dir"] as Vector2).x)
			for side in [-1.0, 1.0]:
				if U.h01(int(p3.x * 3.0 + ri * 11.0), int(side) + 5) > 0.42:
					var gp: Vector2 = p3 + n2 * (44.0 + 7.0 * U.h01(int(p3.y), 9)) * side
					U.draw_grass_tuft(ci, gp, 9.0 + 5.0 * U.h01(int(gp.x), 5), U.h01(int(gp.x + gp.y), 7) > 0.5, int(gp.x * 7.0 + side * 3.0), 0.0)


static func _fields(ci: CanvasItem, w) -> void:
	var mud: Texture2D = _tex(w, "tile_mud")
	for fi in range(w._fields.size()):
		var rect: Rect2 = w._fields[fi]
		# 田土
		ci.draw_rect(rect.grow(8.0), Color(0.075, 0.075, 0.055, 0.95))
		ci.draw_rect(rect, Color(0.13, 0.125, 0.085, 1.0))
		if mud != null:
			U.tex_poly(ci, mud, U.quad(rect), Color(0.92, 0.88, 0.76, 0.9), 128.0)
			ci.draw_rect(rect, Color(0.2, 0.16, 0.08, 0.16))
		# 田埂（四周土垄：暗沟 + 亮脊 + 草）
		var edges: Array = [
			[rect.position, Vector2(rect.end.x, rect.position.y)],
			[rect.position, Vector2(rect.position.x, rect.end.y)],
			[Vector2(rect.end.x, rect.position.y), rect.end],
			[Vector2(rect.position.x, rect.end.y), rect.end],
		]
		for e in edges:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			ci.draw_line(a, b, Color(0.06, 0.065, 0.045, 0.9), 11.0, true)
			ci.draw_line(a, b, Color(0.26, 0.23, 0.145, 0.95), 7.0, true)
			ci.draw_line(a + Vector2(0.0, -1.6), b + Vector2(0.0, -1.6), Color(0.38, 0.34, 0.22, 0.5), 1.6, true)
		var rng_seed: int = 4100 + fi * 37
		# 垄沟 + 稻茬
		var row_y: float = rect.position.y + 26.0
		var row_i: int = 0
		while row_y < rect.end.y - 14.0:
			ci.draw_line(Vector2(rect.position.x + 12.0, row_y), Vector2(rect.end.x - 12.0, row_y), Color(0.055, 0.055, 0.04, 0.78), 6.0, true)
			ci.draw_line(Vector2(rect.position.x + 12.0, row_y + 4.6), Vector2(rect.end.x - 12.0, row_y + 4.6), Color(0.25, 0.22, 0.13, 0.55), 2.0, true)
			# 稀疏稻茬
			var x: float = rect.position.x + 24.0 + fposmod(float(row_i) * 11.0, 22.0)
			while x < rect.end.x - 16.0:
				if U.h01(int(x) + row_i * 7, rng_seed) > 0.35:
					var th: float = 5.0 + 5.0 * U.h01(int(x) + row_i * 13, rng_seed + 1)
					ci.draw_line(Vector2(x, row_y + 1.0), Vector2(x + U.hs(int(x) + row_i, rng_seed + 2) * 2.4, row_y - th), Color(0.52, 0.44, 0.25, 0.8), 1.5, true)
					ci.draw_line(Vector2(x + 1.6, row_y + 1.0), Vector2(x + 1.6 + 2.0 * U.hs(int(x), rng_seed + 3), row_y - th * 0.7), Color(0.4, 0.34, 0.19, 0.75), 1.1, true)
				x += 26.0 + 12.0 * U.h01(int(x), rng_seed + 4)
			row_y += 30.0
			row_i += 1
		# 田间积水反光（一两条水洼）
		for k in range(2):
			var wx: float = rect.position.x + rect.size.x * (0.25 + 0.42 * U.h01(fi + k * 5, 61))
			var wy: float = rect.position.y + rect.size.y * (0.3 + 0.42 * U.h01(fi + k * 7, 62))
			U.fill_ellipse(ci, Vector2(wx, wy), 22.0 + 14.0 * U.h01(fi + k, 63), 6.0 + 3.0 * U.h01(fi + k, 64), Color(0.07, 0.1, 0.11, 0.6), 12)
			ci.draw_line(Vector2(wx - 10.0, wy - 1.0), Vector2(wx + 8.0, wy - 1.0), Color(0.6, 0.7, 0.68, 0.28), 1.4, true)
		# 田角界石与草
		for corner in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
			var cp: Vector2 = corner
			U.fill_ellipse(ci, cp + Vector2(0.0, -3.0), 6.0, 5.0, Color(0.05, 0.06, 0.06, 0.85), 8)
			U.fill_ellipse(ci, cp + Vector2(0.0, -5.0), 5.0, 4.2, U.STONE, 8)
			U.fill_ellipse(ci, cp + Vector2(-1.4, -6.4), 2.6, 1.8, Color(0.55, 0.62, 0.6, 0.55), 6)
		for k in range(10):
			var gx: float = rect.position.x + 20.0 + (rect.size.x - 40.0) * U.h01(fi * 13 + k, 71)
			var gy: float = rect.position.y + 8.0 + (rect.size.y - 16.0) * U.h01(fi * 13 + k, 72)
			U.draw_grass_tuft(ci, Vector2(gx, gy), 7.0 + 5.0 * U.h01(fi + k, 73), U.h01(fi * 3 + k, 74) > 0.45, 4400 + fi * 20 + k, 0.0)


static func _yard(ci: CanvasItem, w) -> void:
	# 晒谷场：圆心 (1150, 1120)
	var c := Vector2(1150.0, 1120.0)
	var rx: float = 156.0
	var ry: float = 92.0
	var stone: Texture2D = _tex(w, "tile_stone")
	# 外圈土埂
	ci.draw_polyline(U.arc_pts(c, rx + 9.0, ry + 9.0, 0.0, TAU, 40), Color(0.06, 0.07, 0.06, 0.85), 10.0, true)
	ci.draw_polyline(U.arc_pts(c, rx + 7.0, ry + 7.0, 0.0, TAU, 40), Color(0.25, 0.25, 0.2, 0.9), 6.0, true)
	if stone != null:
		U.tex_ellipse(ci, stone, c, rx, ry, Color(0.86, 0.9, 0.87, 0.96), 128.0, 0.14, 111)
	else:
		U.draw_flagstones_ellipse(ci, c, rx, ry, Vector2(42.0, 24.0), Color(0.3, 0.33, 0.34, 1.0), 111, 0.35)
	# 扫帚纹（从中心向外的细弧）
	for i in range(14):
		var a: float = TAU * float(i) / 14.0 + 0.2
		var p1: Vector2 = c + Vector2(cos(a) * rx * 0.22, sin(a) * ry * 0.22 + 2.0)
		var p2: Vector2 = c + Vector2(cos(a) * rx * 0.78, sin(a) * ry * 0.78 + 2.0)
		ci.draw_line(p1, p2, Color(0.5, 0.46, 0.36, 0.1), 2.0, true)
	# 谷堆（金色小丘 + 谷粒）
	for k in range(3):
		var gc: Vector2 = c + Vector2(-62.0 + float(k) * 56.0, -8.0 + float(k % 2) * 16.0)
		U.soft_ellipse(ci, gc + Vector2(2.0, 6.0), 30.0, 10.0, Color(0.02, 0.02, 0.02, 0.4), 2)
		U.fill_ellipse(ci, gc, 26.0, 12.0, Color(0.45, 0.36, 0.17, 1.0), 16)
		U.fill_ellipse(ci, gc + Vector2(-3.0, -3.0), 18.0, 8.0, Color(0.62, 0.5, 0.25, 0.95), 14)
		U.fill_ellipse(ci, gc + Vector2(-6.0, -5.0), 10.0, 4.0, Color(0.76, 0.63, 0.34, 0.85), 10)
		for j in range(14):
			var gx: float = gc.x - 26.0 + 52.0 * U.h01(k * 11 + j, 201)
			var gy: float = gc.y + 8.0 + 8.0 * U.h01(k * 11 + j, 202)
			ci.draw_circle(Vector2(gx, gy), 1.2, Color(0.68, 0.56, 0.3, 0.8))
	# 竹耙（长柄 + 耙齿）
	var handle_a: Vector2 = c + Vector2(60.0, -34.0)
	var handle_b: Vector2 = c + Vector2(-14.0, 2.0)
	ci.draw_line(handle_a + Vector2(1.0, 2.0), handle_b + Vector2(1.0, 2.0), Color(0.02, 0.02, 0.02, 0.35), 5.0, true)
	ci.draw_line(handle_a, handle_b, Color(0.45, 0.36, 0.21, 1.0), 3.0, true)
	ci.draw_line(handle_a + Vector2(0.0, -1.0), handle_b + Vector2(0.0, -1.0), Color(0.66, 0.55, 0.34, 0.6), 1.0, true)
	var hdir: Vector2 = (handle_b - handle_a).normalized()
	var hn := Vector2(-hdir.y, hdir.x)
	var head_c: Vector2 = handle_b + hdir * 4.0
	ci.draw_line(head_c - hn * 18.0, head_c + hn * 18.0, Color(0.28, 0.2, 0.12, 1.0), 3.6, true)
	for k in range(7):
		var tp: Vector2 = head_c - hn * 16.0 + hn * float(k) * 5.3
		ci.draw_line(tp, tp + hdir * (10.0 + float(k % 2) * 3.0), Color(0.36, 0.28, 0.16, 0.95), 1.8, true)
	# 木桶（场边）
	var bucket := c + Vector2(122.0, 34.0)
	U.shadow_ellipse(ci, bucket + Vector2(2.0, 2.0), 16.0, 5.0, 0.42)
	U.fill_ellipse(ci, bucket + Vector2(0.0, -10.0), 13.0, 14.0, Color(0.2, 0.14, 0.09, 1.0), 14)
	U.fill_ellipse(ci, bucket + Vector2(0.0, -10.0), 11.6, 12.6, Color(0.36, 0.26, 0.16, 1.0), 14)
	for k in range(2):
		ci.draw_line(bucket + Vector2(-12.0, -16.0 + float(k) * 12.0), bucket + Vector2(12.0, -16.0 + float(k) * 12.0), Color(0.2, 0.2, 0.2, 0.9), 2.0, true)
	U.fill_ellipse(ci, bucket + Vector2(0.0, -21.0), 11.4, 3.4, Color(0.07, 0.065, 0.05, 1.0), 14)
	ci.draw_line(bucket + Vector2(-9.0, -22.0), bucket + Vector2(8.0, -22.0), Color(0.45, 0.38, 0.24, 0.5), 1.2, true)
	# 散落谷粒与谷草
	for i in range(24):
		var gp: Vector2 = c + Vector2((U.h01(i, 211) - 0.5) * rx * 1.7, (U.h01(i, 212) - 0.5) * ry * 1.5)
		ci.draw_circle(gp, 1.1, Color(0.62, 0.5, 0.28, 0.55))
	for i in range(6):
		var sx: float = c.x - 100.0 + 40.0 * U.h01(i, 213)
		var sy: float = c.y + 46.0 + 24.0 * U.h01(i, 214)
		ci.draw_line(Vector2(sx, sy), Vector2(sx + 16.0 + 10.0 * U.h01(i, 215), sy - 3.0), Color(0.6, 0.5, 0.28, 0.55), 1.6, true)


static func _pool_ground(ci: CanvasItem, w) -> void:
	var c: Vector2 = w._pool_center
	var rx: float = w._water_radii.x
	var ry: float = w._water_radii.y
	var tex: Texture2D = _tex(w, "pool_edge")
	# 外围湿泥
	U.soft_ellipse(ci, c + Vector2(0.0, 14.0), rx + 95.0, ry + 72.0, Color(0.075, 0.065, 0.04, 0.82), 3)
	# 池底暗 underlay：水体主体（暗黄酒汤/细波/扫光高光/浑浊流动）由 PoolWater 节点上的
	# pool_water.gdshader 表现，这里只留一层深色垫底，避免 shader 透明处透出地面。
	U.fill_ellipse(ci, c + Vector2(0.0, 3.0), rx + 8.0, ry + 7.0, Color(0.035, 0.03, 0.025, 1.0), 40)
	# 池沿：贴图优先，缺失走程序化回退
	if tex != null:
		var size: Vector2 = tex.get_size() * POOL_TEX_SCALE
		ci.draw_texture_rect(tex, Rect2(c - size * 0.5, size), false, Color.WHITE)
	else:
		P.pool_edge(ci, c, rx, ry, w._font)
	# 池边草丛
	for i in range(10):
		var a2: float = TAU * U.h01(i, 331)
		if sin(a2) < -0.25 and absf(cos(a2)) > 0.45:
			continue
		var gp: Vector2 = c + Vector2(cos(a2) * (rx + 62.0 + 20.0 * U.h01(i, 332)), sin(a2) * (ry + 58.0) + 12.0)
		U.draw_grass_tuft(ci, gp, 10.0 + 8.0 * U.h01(i, 333), U.h01(i, 334) > 0.4, 300 + i, 0.0)


static func _plazas(ci: CanvasItem, w) -> void:
	var stone: Texture2D = _tex(w, "tile_stone")
	# 祠堂前广场
	if stone != null:
		U.tex_ellipse(ci, stone, Vector2(1350.0, 482.0), 256.0, 76.0, Color(0.84, 0.88, 0.86, 0.96), 128.0, 0.26, 601)
	else:
		U.soft_ellipse(ci, Vector2(1350.0, 482.0), 272.0, 90.0, Color(0.1, 0.105, 0.1, 0.75), 3)
		U.draw_flagstones_ellipse(ci, Vector2(1350.0, 482.0), 256.0, 76.0, Vector2(48.0, 26.0), Color(0.215, 0.245, 0.255, 1.0), 601, 0.42)
	# 土地庙前
	if stone != null:
		U.tex_ellipse(ci, stone, Vector2(880.0, 948.0), 118.0, 58.0, Color(0.82, 0.86, 0.84, 0.92), 128.0, 0.32, 602)
	else:
		U.soft_ellipse(ci, Vector2(880.0, 948.0), 134.0, 70.0, Color(0.1, 0.105, 0.1, 0.75), 3)
		U.draw_flagstones_ellipse(ci, Vector2(880.0, 948.0), 118.0, 58.0, Vector2(38.0, 22.0), Color(0.215, 0.245, 0.255, 1.0), 602, 0.46)
	# 井台
	if stone != null:
		U.tex_ellipse(ci, stone, Vector2(1080.0, 686.0), 100.0, 52.0, Color(0.8, 0.84, 0.82, 0.88), 128.0, 0.36, 603)
	else:
		U.soft_ellipse(ci, Vector2(1080.0, 686.0), 116.0, 64.0, Color(0.1, 0.105, 0.1, 0.75), 3)
		U.draw_flagstones_ellipse(ci, Vector2(1080.0, 686.0), 100.0, 52.0, Vector2(34.0, 20.0), Color(0.21, 0.24, 0.25, 1.0), 603, 0.5)
	# 村口石板（出生点附近）
	if stone != null:
		U.tex_ellipse(ci, stone, Vector2(716.0, 1108.0), 112.0, 56.0, Color(0.76, 0.8, 0.78, 0.72), 128.0, 0.4, 604)
	else:
		U.soft_ellipse(ci, Vector2(716.0, 1108.0), 104.0, 52.0, Color(0.11, 0.115, 0.105, 0.66), 3)
		U.draw_flagstones_ellipse(ci, Vector2(716.0, 1108.0), 88.0, 42.0, Vector2(34.0, 20.0), Color(0.19, 0.22, 0.23, 1.0), 604, 0.5)
	# 广场边缘石条
	for i in range(8):
		var px: float = 1350.0 - 220.0 + float(i) * 62.0
		U.fill_ellipse(ci, Vector2(px, 552.0 + 7.0 * sin(float(i) * 0.8)), 7.0, 4.6, Color(0.06, 0.07, 0.07, 0.7), 8)
		U.fill_ellipse(ci, Vector2(px, 550.0 + 7.0 * sin(float(i) * 0.8)), 6.2, 4.0, Color(0.33, 0.37, 0.37, 0.95), 8)
		U.fill_ellipse(ci, Vector2(px - 1.4, 548.6 + 7.0 * sin(float(i) * 0.8)), 3.0, 1.8, Color(0.58, 0.64, 0.62, 0.5), 6)


# ——————————————————————————————— 静态层：建筑与地标 ———————————————————————————————

static func _buildings(ci: CanvasItem, w) -> void:
	var hall_pos: Vector2 = w._hall_pos
	if not _draw_sprite(ci, w, "house_hall", hall_pos, ANCH_HALL):
		P.house_hall(ci, hall_pos, w._font)
	var keys: Array = ["house_a", "house_b", "house_c", "house_d"]
	for i in range(w._houses.size()):
		var h: Dictionary = w._houses[i]
		var foot: Vector2 = h["pos"]
		if not _draw_sprite(ci, w, keys[i % 4], foot, ANCH_HOUSE):
			P.old_house(ci, foot, float(h["w"]), float(h["h"]), i % 4, bool(h["warm"]), w._font)


static func _shrine_static(ci: CanvasItem, w) -> void:
	var foot: Vector2 = w._shrine_pos
	# 土地庙本体：贴图优先，缺失走程序化精细回退
	if not _draw_sprite(ci, w, "shrine", foot, ANCH_SHRINE):
		P.shrine(ci, foot, w._font)
	# 庙前石灯（左右各一，静态石座/灯室，火光在动态层闪烁）
	for side in [-1.0, 1.0]:
		var sx: float = foot.x + side * 78.0
		var sy: float = foot.y + 10.0
		U.shadow_ellipse(ci, Vector2(sx, sy + 3.0), 13.0, 5.0, 0.4)
		ci.draw_rect(Rect2(sx - 8.0, sy - 6.0, 16.0, 8.0), Color(0.24, 0.27, 0.27, 1.0))
		ci.draw_rect(Rect2(sx - 5.0, sy - 24.0, 10.0, 18.0), Color(0.3, 0.33, 0.33, 1.0))
		ci.draw_rect(Rect2(sx - 6.0, sy - 30.0, 12.0, 6.0), Color(0.2, 0.23, 0.23, 1.0))
		ci.draw_rect(Rect2(sx - 3.0, sy - 21.0, 6.0, 8.0), Color(0.85, 0.6, 0.28, 0.85))
		ci.draw_line(Vector2(sx - 8.0, sy - 6.0), Vector2(sx + 8.0, sy - 6.0), Color(0.55, 0.62, 0.6, 0.5), 1.2)
		ci.draw_line(Vector2(sx - 5.0, sy - 24.0), Vector2(sx - 5.0, sy - 6.0), Color(0.5, 0.56, 0.54, 0.4), 1.0)


## 枯井（既有支线 / 隐藏洞府触发点）：裂口干涸、无水面、辘轳断桩。
static func _well_static(ci: CanvasItem, w) -> void:
	P.well_dry(ci, w._well_pos)


## 老井（纯氛围查看点）：有水、完整辘轳；贴图优先，缺失回退程序化 P.well。
static func _old_well_static(ci: CanvasItem, w) -> void:
	var pos: Vector2 = w._old_well_pos
	if not _draw_sprite(ci, w, "well", pos, ANCH_WELL):
		P.well(ci, pos)


static func _tree_static(ci: CanvasItem, w) -> void:
	var foot: Vector2 = w._tree_pos
	# 贴地柔接触影（只压树根附近，不再是铺到路上的大投影椭圆；FB-006）
	U.shadow_ellipse(ci, foot + Vector2(6.0, 6.0), 56.0, 15.0, 0.30)
	if not _draw_sprite(ci, w, "tree_huai", foot, ANCH_TREE):
		P.tree_huai(ci, foot)


static func _scatter_static(ci: CanvasItem, w) -> void:
	for g in w._grass:
		U.draw_grass_tuft(ci, g["pos"], float(g["h"]), bool(g["dry"]), int(g["seed"]), 0.0)
	for pb in w._pebbles:
		U.draw_pebble(ci, pb["pos"], float(pb["r"]), int(pb["seed"]))
	for lf in w._leaves:
		var lc: Color = Color(0.34, 0.42, 0.28, 0.8) if int(lf["tone"]) == 0 else Color(0.5, 0.42, 0.22, 0.78)
		if int(lf["tone"]) == 2:
			lc = Color(0.4, 0.2, 0.16, 0.75)
		U.draw_leaf(ci, lf["pos"], float(lf["size"]), float(lf["ang"]), lc)
	for ck in w._cracks:
		var pts: PackedVector2Array = ck["pts"]
		ci.draw_polyline(pts, Color(0.04, 0.05, 0.05, 0.5), float(ck["w"]), true)
		var hl := PackedVector2Array()
		for p in pts:
			hl.append(p + Vector2(0.9, 1.0))
		ci.draw_polyline(hl, Color(0.56, 0.58, 0.52, 0.14), 1.0, true)
	for prop in w._props_static:
		_prop_static(ci, w, prop)
	# 世界边缘的碎石与枯草带
	for i in range(110):
		var edge_i: int = i % 4
		var t: float = U.h01(i, 801)
		var x: float = 0.0
		var y: float = 0.0
		if edge_i == 0:
			x = 30.0 + t * (w.world_width - 60.0)
			y = 14.0 + 28.0 * U.h01(i, 802)
		elif edge_i == 1:
			x = 30.0 + t * (w.world_width - 60.0)
			y = w.world_height - 14.0 - 28.0 * U.h01(i, 803)
		elif edge_i == 2:
			x = 14.0 + 28.0 * U.h01(i, 804)
			y = 30.0 + t * (w.world_height - 60.0)
		else:
			x = w.world_width - 14.0 - 28.0 * U.h01(i, 805)
			y = 30.0 + t * (w.world_height - 60.0)
		if i % 3 == 0:
			U.draw_pebble(ci, Vector2(x, y), 3.0 + 5.0 * U.h01(i, 806), 700 + i)
		else:
			U.draw_grass_tuft(ci, Vector2(x, y), 9.0 + 8.0 * U.h01(i, 807), U.h01(i, 808) > 0.35, 700 + i, 0.0)


static func _prop_static(ci: CanvasItem, w, prop: Dictionary) -> void:
	var pos: Vector2 = prop["pos"]
	var s: float = float(prop.get("s", 1.0))
	var seed_id: int = int(prop.get("seed", 1))
	match str(prop.get("kind", "")):
		"jar":
			if not _draw_sprite(ci, w, "jar_wine", pos, ANCH_JAR, Color.WHITE, s):
				P.jar(ci, pos, s, seed_id)
		"basket":
			if not _draw_sprite(ci, w, "basket", pos, ANCH_BASKET, Color.WHITE, s):
				P.basket(ci, pos, s)
		"stump":
			if not _draw_sprite(ci, w, "stump", pos, ANCH_STUMP, Color.WHITE, s):
				P.stump(ci, pos, s)
		"stone":
			_stone_cluster(ci, pos, s, seed_id)
		"stele":
			_stele(ci, w, pos, s)
		"firewood":
			_firewood(ci, pos, s)
		"grindstone":
			_grindstone(ci, pos, s)
		"brew_station":
			_brew_station(ci, w, pos, s)
		"vat":
			_vat(ci, pos, s)
		"clothesline":
			_clothesline(ci, pos, s, seed_id)
		"haystack":
			_haystack(ci, pos, s)
		"fence":
			_fence(ci, pos, s)
		"well_bucket":
			P.basket(ci, pos, s)
		"altar_table":
			P.altar_table(ci, pos, s)
		"oil_lamp":
			P.oil_lamp(ci, pos, s)
		"paper_figure":
			P.paper_figure(ci, pos, s)
		"seal_altar":
			P.seal_altar(ci, pos, s)


static func _stone_cluster(ci: CanvasItem, pos: Vector2, s: float, seed_id: int) -> void:
	for k in range(3):
		var off := Vector2((float(k) - 1.0) * 12.0 * s, -2.0 + float(k % 2) * 4.0)
		var p: Vector2 = pos + off
		var rr: float = (8.0 + 5.0 * U.h01(seed_id + k, 3)) * s
		U.shadow_ellipse(ci, p + Vector2(1.5, rr * 0.3), rr * 1.2, rr * 0.5, 0.4)
		U.fill_ellipse(ci, p, rr, rr * 0.72, Color(0.07, 0.08, 0.085, 0.95), 12)
		U.fill_ellipse(ci, p, rr - 1.4, rr * 0.72 - 1.2, Color(0.3, 0.34, 0.34, 1.0), 12)
		U.fill_ellipse(ci, p + Vector2(-rr * 0.24, -rr * 0.22), rr * 0.54, rr * 0.3, Color(0.52, 0.58, 0.55, 0.7), 8)
		if k == 1:
			U.fill_ellipse(ci, p + Vector2(rr * 0.3, rr * 0.3), rr * 0.5, rr * 0.26, Color(0.22, 0.34, 0.26, 0.7), 8)
	U.draw_grass_tuft(ci, pos + Vector2(-10.0 * s, 2.0), 8.0 * s, false, seed_id + 9, 0.0)


static func _stele(ci: CanvasItem, w, pos: Vector2, s: float) -> void:
	U.shadow_ellipse(ci, pos + Vector2(4.0, 2.0), 26.0 * s, 8.0 * s, 0.46)
	# 石座
	ci.draw_rect(Rect2(pos.x - 20.0 * s, pos.y - 8.0 * s, 40.0 * s, 10.0 * s), Color(0.08, 0.09, 0.09, 1.0))
	ci.draw_rect(Rect2(pos.x - 18.0 * s, pos.y - 11.0 * s, 36.0 * s, 8.0 * s), U.STONE.darkened(0.1))
	ci.draw_line(Vector2(pos.x - 18.0 * s, pos.y - 11.0 * s), Vector2(pos.x + 18.0 * s, pos.y - 11.0 * s), Color(0.55, 0.62, 0.6, 0.55), 1.4)
	# 碑身（顶部斜角 + 裂纹 + 青苔）
	var body := PackedVector2Array([
		pos + Vector2(-14.0, -10.0) * s, pos + Vector2(-13.0, -58.0) * s, pos + Vector2(-5.0, -66.0) * s,
		pos + Vector2(8.0, -64.0) * s, pos + Vector2(14.0, -56.0) * s, pos + Vector2(15.0, -10.0) * s,
	])
	ci.draw_colored_polygon(PackedVector2Array([body[0], body[1], body[2], body[3], body[4], body[5]]), Color(0.05, 0.06, 0.06, 0.95))
	for i in range(body.size()):
		body[i] = body[i] + Vector2(0.0, -1.0) * 1.0
	ci.draw_colored_polygon(PackedVector2Array([
		body[0] + Vector2(2.0, 0.0), body[1] + Vector2(2.0, 1.0), body[2] + Vector2(2.0, 1.0), body[3] + Vector2(0.0, 1.0),
		body[4] + Vector2(-1.5, 1.0), body[5] + Vector2(-2.0, 0.0),
	]), Color(0.31, 0.35, 0.34, 1.0))
	U.fill_ellipse(ci, pos + Vector2(-6.0, -40.0) * s, 5.0 * s, 16.0 * s, Color(0.4, 0.46, 0.44, 0.4), 10)
	ci.draw_line(pos + Vector2(6.0, -54.0) * s, pos + Vector2(4.0, -34.0) * s, Color(0.05, 0.06, 0.06, 0.6), 1.4, true)
	ci.draw_line(pos + Vector2(4.0, -34.0) * s, pos + Vector2(8.0, -22.0) * s, Color(0.05, 0.06, 0.06, 0.6), 1.2, true)
	# 碑文（楷体竖排：荒村）
	var font: Font = w._font
	if font != null:
		var chars: Array = ["荒", "村"]
		for i in range(chars.size()):
			var cf: String = str(chars[i])
			var cw: float = font.get_string_size(cf, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			ci.draw_string(font, Vector2(pos.x - cw * 0.5, pos.y - 44.0 * s + float(i) * 20.0 * s), cf, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.08, 0.09, 0.09, 0.85))
			ci.draw_string(font, Vector2(pos.x - cw * 0.5 + 0.8, pos.y - 44.0 * s + float(i) * 20.0 * s + 0.8), cf, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.5, 0.56, 0.53, 0.35))
	# 青苔与草
	U.fill_ellipse(ci, pos + Vector2(-12.0, -12.0) * s, 7.0 * s, 3.6 * s, Color(0.2, 0.32, 0.24, 0.8), 8)
	U.fill_ellipse(ci, pos + Vector2(10.0, -9.0) * s, 6.0 * s, 3.0 * s, Color(0.18, 0.29, 0.22, 0.75), 8)
	U.draw_grass_tuft(ci, pos + Vector2(16.0 * s, 1.0), 8.0 * s, true, 93, 0.0)


static func _firewood(ci: CanvasItem, pos: Vector2, s: float) -> void:
	U.shadow_ellipse(ci, pos + Vector2(3.0, 2.0), 34.0 * s, 11.0 * s, 0.46)
	# 交错堆叠的原木（截面年轮朝外）
	for row_i in range(3):
		var n: int = 3 - row_i + (row_i % 2)
		for k in range(n):
			var cx: float = pos.x - 24.0 * s + float(k) * 16.0 * s + float(row_i % 2) * 7.0 * s
			var cy: float = pos.y - 6.0 * s - float(row_i) * 9.0 * s
			ci.draw_rect(Rect2(cx - 5.0 * s, cy - 16.0 * s, 10.0 * s, 16.0 * s), Color(0.07, 0.06, 0.05, 0.95))
			ci.draw_rect(Rect2(cx - 4.0 * s, cy - 15.0 * s, 8.6 * s, 14.0 * s), Color(0.3, 0.23, 0.15, 1.0))
			ci.draw_line(Vector2(cx - 2.4 * s, cy - 14.0 * s), Vector2(cx - 2.4 * s, cy - 2.0 * s), Color(0.45, 0.36, 0.24, 0.55), 1.0)
			U.fill_ellipse(ci, Vector2(cx + 0.4 * s, cy - 16.2 * s), 5.4 * s, 3.4 * s, Color(0.06, 0.05, 0.04, 1.0), 10)
			U.fill_ellipse(ci, Vector2(cx + 0.4 * s, cy - 16.2 * s), 4.2 * s, 2.4 * s, Color(0.62, 0.49, 0.3, 1.0), 10)
			ci.draw_arc(Vector2(cx + 0.4 * s, cy - 16.2 * s), 2.0 * s, 0.0, TAU, 8, Color(0.34, 0.25, 0.14, 0.8), 1.0, true)
			ci.draw_circle(Vector2(cx + 0.4 * s, cy - 16.2 * s), 0.8 * s, Color(0.3, 0.22, 0.12, 0.9))
	ci.draw_line(pos + Vector2(-28.0, -6.0) * s, pos + Vector2(28.0, -8.0) * s, Color(0.5, 0.4, 0.24, 0.8), 1.6 * s, true)
	U.draw_grass_tuft(ci, pos + Vector2(-30.0, 0.0) * s, 8.0 * s, true, 95, 0.0)


static func _grindstone(ci: CanvasItem, pos: Vector2, s: float) -> void:
	U.shadow_ellipse(ci, pos + Vector2(2.0, 3.0), 32.0 * s, 12.0 * s, 0.46)
	# 底座
	U.fill_ellipse(ci, pos + Vector2(0.0, -3.0) * s, 26.0 * s, 12.0 * s, Color(0.07, 0.08, 0.08, 1.0), 16)
	U.fill_ellipse(ci, pos + Vector2(0.0, -5.0) * s, 25.0 * s, 11.0 * s, U.STONE.darkened(0.05), 16)
	U.fill_ellipse(ci, pos + Vector2(0.0, -8.0) * s, 23.0 * s, 9.0 * s, U.STONE.lightened(0.05), 16)
	# 石磨盘
	U.fill_ellipse(ci, pos + Vector2(0.0, -16.0) * s, 21.0 * s, 9.5 * s, Color(0.06, 0.07, 0.07, 1.0), 18)
	U.fill_ellipse(ci, pos + Vector2(0.0, -17.0) * s, 19.6 * s, 8.6 * s, Color(0.36, 0.4, 0.39, 1.0), 18)
	for k in range(3):
		var a: float = float(k) * 2.1
		ci.draw_line(pos + Vector2(cos(a) * 5.0, sin(a) * 2.4 - 17.0) * s, pos + Vector2(cos(a) * 17.0, sin(a) * 7.4 - 17.0) * s, Color(0.2, 0.23, 0.22, 0.7), 1.4 * s, true)
	U.fill_ellipse(ci, pos + Vector2(-5.0, -19.0) * s, 8.0 * s, 3.0 * s, Color(0.58, 0.64, 0.6, 0.35), 10)
	U.fill_ellipse(ci, pos + Vector2(0.0, -17.0) * s, 2.6 * s, 1.6 * s, Color(0.05, 0.055, 0.05, 1.0), 8)
	# 木推杆
	ci.draw_line(pos + Vector2(10.0, -24.0) * s, pos + Vector2(34.0, -30.0) * s, Color(0.07, 0.06, 0.05, 0.95), 4.4 * s, true)
	ci.draw_line(pos + Vector2(10.0, -24.0) * s, pos + Vector2(34.0, -30.0) * s, Color(0.44, 0.34, 0.2, 1.0), 2.6 * s, true)
	ci.draw_line(pos + Vector2(11.0, -25.0) * s, pos + Vector2(33.0, -31.0) * s, Color(0.6, 0.5, 0.32, 0.4), 1.0 * s, true)
	# 磨出的米浆/谷粉
	U.fill_ellipse(ci, pos + Vector2(-26.0, -2.0) * s, 10.0 * s, 4.0 * s, Color(0.78, 0.74, 0.62, 0.6), 10)


static func _vat(ci: CanvasItem, pos: Vector2, s: float) -> void:
	U.shadow_ellipse(ci, pos + Vector2(0.0, 2.0), 22.0 * s, 8.0 * s, 0.46)
	# 水缸
	U.fill_ellipse(ci, pos + Vector2(0.0, -14.0) * s, 19.0 * s, 18.0 * s, Color(0.06, 0.06, 0.055, 1.0), 18)
	U.fill_ellipse(ci, pos + Vector2(0.0, -14.0) * s, 17.4 * s, 16.4 * s, Color(0.23, 0.21, 0.19, 1.0), 18)
	U.fill_ellipse(ci, pos + Vector2(-5.0, -17.0) * s, 6.0 * s, 10.0 * s, Color(0.36, 0.35, 0.32, 0.7), 12)
	U.fill_ellipse(ci, pos + Vector2(-7.0, -22.0) * s, 2.4 * s, 4.2 * s, Color(0.6, 0.6, 0.55, 0.45), 8)
	# 缸口与水面
	U.fill_ellipse(ci, pos + Vector2(0.0, -28.0) * s, 15.0 * s, 5.6 * s, Color(0.07, 0.07, 0.065, 1.0), 16)
	U.fill_ellipse(ci, pos + Vector2(0.0, -27.4) * s, 13.0 * s, 4.4 * s, Color(0.2, 0.27, 0.28, 1.0), 16)
	U.fill_ellipse(ci, pos + Vector2(-3.0, -28.0) * s, 6.0 * s, 1.8 * s, Color(0.6, 0.72, 0.7, 0.4), 10)
	# 水纹与浮叶
	ci.draw_line(pos + Vector2(2.0, -26.0) * s, pos + Vector2(8.0, -26.0) * s, Color(0.8, 0.88, 0.84, 0.3), 1.2 * s, true)
	U.draw_leaf(ci, pos + Vector2(6.0, -27.0) * s, 3.6 * s, 0.5, Color(0.3, 0.42, 0.28, 0.9))
	# 缸沿青苔
	U.fill_ellipse(ci, pos + Vector2(-12.0, -29.0) * s, 4.4 * s, 2.0 * s, Color(0.2, 0.31, 0.23, 0.8), 8)


# M3c 酿酒台：灶釜 + 酒坛 + 晾架（程序化绘制，配色沿用旧 Demo 水墨木器/石器/漆器）
static func _brew_station(ci: CanvasItem, w, pos: Vector2, s: float) -> void:
	# 落地阴影与石台
	U.shadow_ellipse(ci, pos + Vector2(0.0, 3.0), 46.0 * s, 12.0 * s, 0.46)
	U.fill_ellipse(ci, pos + Vector2(0.0, -2.0) * s, 40.0 * s, 9.0 * s, Color(0.12, 0.13, 0.13, 0.95), 16)

	# 左侧灶釜：石灶基座 + 陶釜
	var stove := pos + Vector2(-24.0, 0.0) * s
	ci.draw_rect(Rect2(stove.x - 18.0 * s, stove.y - 16.0 * s, 36.0 * s, 16.0 * s), U.STONE_DARK, true)
	ci.draw_rect(Rect2(stove.x - 18.0 * s, stove.y - 16.0 * s, 36.0 * s, 3.0 * s), U.STONE, true)
	# 陶釜腹
	U.fill_ellipse(ci, stove + Vector2(0.0, -26.0) * s, 17.0 * s, 15.0 * s, Color(0.07, 0.06, 0.055, 1.0), 18)
	U.fill_ellipse(ci, stove + Vector2(0.0, -26.0) * s, 15.2 * s, 13.2 * s, Color(0.30, 0.22, 0.18, 1.0), 18)
	U.fill_ellipse(ci, stove + Vector2(-5.0, -30.0) * s, 5.0 * s, 8.0 * s, Color(0.42, 0.32, 0.26, 0.7), 10)
	# 釜口
	U.fill_ellipse(ci, stove + Vector2(0.0, -38.0) * s, 13.0 * s, 4.4 * s, Color(0.06, 0.055, 0.05, 1.0), 14)
	# 蒸汽（静态细弧线，淡月白）
	for k in range(2):
		var sx := stove.x + (-4.0 + 8.0 * float(k)) * s
		var steam := PackedVector2Array([
			Vector2(sx, stove.y - 40.0 * s),
			Vector2(sx - 3.0 * s, stove.y - 50.0 * s),
			Vector2(sx + 2.0 * s, stove.y - 58.0 * s),
		])
		ci.draw_polyline(steam, Color(0.88, 0.86, 0.8, 0.28), 1.2 * s, true)

	# 中间酒坛
	P.jar(ci, pos + Vector2(10.0, 0.0) * s, 0.9 * s, 27)

	# 右侧晾架：双柱 + 横竿
	var rack_l := pos + Vector2(30.0, 0.0) * s
	var rack_r := pos + Vector2(56.0, 0.0) * s
	for foot in [rack_l, rack_r]:
		U.shadow_ellipse(ci, foot + Vector2(1.0, 1.0), 8.0, 3.2, 0.4)
		ci.draw_line(foot, foot + Vector2(0.0, -52.0) * s, Color(0.06, 0.05, 0.04, 1.0), 4.0 * s, true)
		ci.draw_line(foot, foot + Vector2(0.0, -52.0) * s, Color(0.36, 0.27, 0.18, 1.0), 2.4 * s, true)
	ci.draw_line(rack_l + Vector2(0.0, -52.0) * s, rack_r + Vector2(0.0, -52.0) * s, Color(0.06, 0.05, 0.04, 1.0), 3.2 * s, true)
	ci.draw_line(rack_l + Vector2(0.0, -52.0) * s, rack_r + Vector2(0.0, -52.0) * s, Color(0.56, 0.44, 0.26, 1.0), 1.6 * s, true)
	# 晾着的麯块/布巾
	ci.draw_rect(Rect2(rack_l.x + 4.0 * s, rack_l.y - 48.0 * s, 10.0 * s, 14.0 * s), Color(0.32, 0.26, 0.17, 0.92), true)
	ci.draw_rect(Rect2(rack_l.x + 18.0 * s, rack_l.y - 48.0 * s, 10.0 * s, 11.0 * s), Color(0.28, 0.3, 0.24, 0.9), true)


static func _clothesline(ci: CanvasItem, pos: Vector2, s: float, seed_id: int) -> void:
	# 两根竹竿 + 麻绳 + 晾晒衣物
	var left_top: Vector2 = pos + Vector2(-58.0, -66.0) * s
	var right_top: Vector2 = pos + Vector2(58.0, -62.0) * s
	for top in [left_top, right_top]:
		var foot := Vector2(top.x, pos.y + 2.0)
		U.shadow_ellipse(ci, foot + Vector2(2.0, 1.0), 10.0, 4.0, 0.42)
		ci.draw_line(foot, top, Color(0.06, 0.055, 0.045, 1.0), 5.6 * s, true)
		ci.draw_line(foot, top, Color(0.42, 0.34, 0.2, 1.0), 3.6 * s, true)
		ci.draw_line(foot + Vector2(-0.8, 0.0), top + Vector2(-0.8, 0.0), Color(0.62, 0.52, 0.32, 0.5), 1.0 * s, true)
		for k in range(3):
			ci.draw_line(foot + Vector2(-2.0, -6.0 - float(k) * 4.0), foot + Vector2(3.0, -6.0 - float(k) * 4.0), Color(0.2, 0.16, 0.09, 0.8), 1.2 * s, true)
	# 麻绳（微垂弧线）
	var sag: float = 6.0 * s
	var rope_pts := PackedVector2Array()
	for i in range(9):
		var t: float = float(i) / 8.0
		rope_pts.append(left_top.lerp(right_top, t) + Vector2(0.0, sag * sin(t * PI)))
	ci.draw_polyline(rope_pts, Color(0.06, 0.055, 0.045, 0.9), 3.2 * s, true)
	ci.draw_polyline(rope_pts, Color(0.56, 0.46, 0.28, 1.0), 1.8 * s, true)
	# 衣物：破布衣、长衫、小褂（三件），颜色旧而暗：[挂点 t, 宽, 高, 颜色]
	var cloths: Array = [
		[0.2, 34.0, 24.0, Color(0.32, 0.34, 0.33, 0.95)],
		[0.48, 26.0, 36.0, Color(0.4, 0.27, 0.22, 0.95)],
		[0.74, 22.0, 20.0, Color(0.42, 0.38, 0.28, 0.95)],
	]
	for c in cloths:
		var t0: float = float(c[0])
		var top_c: Vector2 = left_top.lerp(right_top, t0) + Vector2(0.0, sag * sin(t0 * PI))
		var w0: float = float(c[1]) * s
		var h0: float = float(c[2]) * s
		var ccol: Color = c[3]
		var r := Rect2(top_c.x - w0 * 0.5, top_c.y + 2.0, w0, h0)
		var sway2: float = sin(float(seed_id) * 0.7) * 1.5
		ci.draw_colored_polygon(PackedVector2Array([
			r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x + sway2, r.end.y),
			Vector2(r.position.x - sway2 * 0.6, r.end.y - 2.0),
		]), ccol.darkened(0.35))
		ci.draw_colored_polygon(PackedVector2Array([
			r.position + Vector2(1.0, 1.0), Vector2(r.end.x - 1.0, r.position.y + 1.0),
			Vector2(r.end.x - 2.0 + sway2, r.end.y - 1.0), Vector2(r.position.x + 1.0 - sway2 * 0.6, r.end.y - 3.0),
		]), ccol)
		for k in range(3):
			var lx: float = r.position.x + r.size.x * (0.25 + 0.25 * float(k))
			ci.draw_line(Vector2(lx, r.position.y + 3.0), Vector2(lx + sway2, r.end.y - 3.0), Color(0.06, 0.06, 0.06, 0.28), 1.2, true)
		# 夹子
		ci.draw_rect(Rect2(top_c.x - 2.0, top_c.y - 1.0, 4.0, 5.0), Color(0.55, 0.45, 0.27, 0.95))


static func _haystack(ci: CanvasItem, pos: Vector2, s: float) -> void:
	U.shadow_ellipse(ci, pos + Vector2(4.0, 3.0), 50.0 * s, 16.0 * s, 0.46)
	# 中心木桩
	ci.draw_line(pos + Vector2(0.0, 0.0), pos + Vector2(2.0, -68.0) * s, Color(0.06, 0.055, 0.045, 0.95), 4.6 * s, true)
	ci.draw_line(pos + Vector2(0.0, 0.0), pos + Vector2(2.0, -68.0) * s, Color(0.36, 0.28, 0.17, 1.0), 2.8 * s, true)
	# 草垛三层（梯形草堆）
	for layer in range(3):
		var lw: float = (42.0 - float(layer) * 10.0) * s
		var ly: float = pos.y - float(layer) * 17.0 * s
		U.fill_ellipse(ci, Vector2(pos.x, ly - 6.0 * s), lw, 13.0 * s, Color(0.16, 0.12, 0.06, 0.95), 18)
		U.fill_ellipse(ci, Vector2(pos.x - 2.0 * s, ly - 8.0 * s), lw - 2.0 * s, 11.0 * s, Color(0.42, 0.33, 0.16, 1.0), 18)
		U.fill_ellipse(ci, Vector2(pos.x - 6.0 * s, ly - 12.0 * s), lw * 0.56, 5.0 * s, Color(0.6, 0.49, 0.25, 0.8), 14)
		for k in range(14):
			var a: float = PI + PI * float(k) / 13.0
			var p0: Vector2 = Vector2(pos.x, ly - 8.0 * s) + Vector2(cos(a) * lw * 0.8, sin(a) * 8.0 * s)
			ci.draw_line(p0, p0 + Vector2(cos(a) * 8.0 * s, 4.0 * s + 2.0 * float(k % 2) * s), Color(0.56, 0.45, 0.22, 0.75) if k % 2 == 0 else Color(0.3, 0.24, 0.12, 0.8), 1.6 * s, true)
	# 草捆/散草
	U.fill_ellipse(ci, pos + Vector2(36.0, -4.0) * s, 12.0 * s, 6.0 * s, Color(0.38, 0.3, 0.15, 0.95), 10)
	U.fill_ellipse(ci, pos + Vector2(36.0, -7.0) * s, 8.0 * s, 3.0 * s, Color(0.55, 0.44, 0.22, 0.8), 8)


static func _fence(ci: CanvasItem, pos: Vector2, s: float) -> void:
	# 三步长篱笆（横杆 + 桩 + 绳结）
	var x0: float = pos.x - 48.0 * s
	var x1: float = pos.x + 48.0 * s
	U.shadow_ellipse(ci, pos + Vector2(0.0, 2.0), 56.0 * s, 9.0 * s, 0.36)
	for k in range(4):
		var px: float = x0 + float(k) * (x1 - x0) / 3.0
		var lean: float = U.hs(k + int(pos.x), 3) * 3.0 * s
		ci.draw_line(Vector2(px, pos.y + 2.0), Vector2(px + lean, pos.y - 34.0 * s), Color(0.06, 0.055, 0.045, 0.95), 6.0 * s, true)
		ci.draw_line(Vector2(px, pos.y + 1.0), Vector2(px + lean, pos.y - 33.0 * s), Color(0.38, 0.3, 0.18, 1.0), 4.0 * s, true)
		ci.draw_line(Vector2(px - 1.0, pos.y), Vector2(px + lean - 1.0, pos.y - 32.0 * s), Color(0.58, 0.48, 0.3, 0.5), 1.2 * s, true)
		ci.draw_line(Vector2(px + lean * 0.5, pos.y - 16.0 * s), Vector2(px + lean * 0.5 + 8.0 * s, pos.y - 18.0 * s), Color(0.56, 0.46, 0.28, 0.9), 1.6 * s, true)
	for rail in [18.0, 30.0]:
		ci.draw_line(Vector2(x0 - 4.0, pos.y - rail * s), Vector2(x1 + 4.0, pos.y - (rail - 2.0) * s), Color(0.06, 0.055, 0.045, 0.95), 5.0 * s, true)
		ci.draw_line(Vector2(x0 - 4.0, pos.y - rail * s - 0.6), Vector2(x1 + 4.0, pos.y - (rail - 2.0) * s - 0.6), Color(0.4, 0.31, 0.19, 1.0), 3.0 * s, true)
		ci.draw_line(Vector2(x0 - 2.0, pos.y - rail * s - 1.6), Vector2(x1 + 2.0, pos.y - (rail - 2.0) * s - 1.6), Color(0.64, 0.53, 0.33, 0.4), 1.0 * s, true)
	# 藤蔓与草
	ci.draw_polyline(PackedVector2Array([
		Vector2(x0 + 10.0, pos.y - 2.0), Vector2(x0 + 14.0, pos.y - 14.0 * s), Vector2(x0 + 9.0, pos.y - 24.0 * s), Vector2(x0 + 12.0, pos.y - 34.0 * s),
	]), Color(0.22, 0.34, 0.25, 0.8), 2.0 * s, true)
	for k in range(3):
		U.draw_leaf(ci, Vector2(x0 + 12.0 + float(k) * 1.5, pos.y - (12.0 + float(k) * 8.0) * s), 4.6 * s, 0.6 + float(k), Color(0.26, 0.4, 0.3, 0.9))
	U.draw_grass_tuft(ci, Vector2(x1 + 2.0, pos.y + 2.0), 9.0 * s, false, 97, 0.0)


static func _static_border(ci: CanvasItem, w) -> void:
	var W: float = w.world_width
	var H: float = w.world_height
	# 地图边界：向内渐变的柔边暗带，去掉纯色硬边、亮压边线与砖缝线条（FB-005）
	var band: float = 70.0
	var edge := Color(0.035, 0.045, 0.05, 0.62)
	var clear := Color(0.035, 0.045, 0.05, 0.0)
	U.vgrad_rect4(ci, Rect2(0.0, 0.0, W, band), edge, clear)
	U.vgrad_rect4(ci, Rect2(0.0, H - band, W, band), clear, edge)
	U.hgrad_rect(ci, Rect2(0.0, 0.0, band, H), edge, clear)
	U.hgrad_rect(ci, Rect2(W - band, 0.0, band, H), clear, edge)


# ——————————————————————————————— 动态层（环境）———————————————————————————————

static func paint_dynamic_env(ci: CanvasItem, w) -> void:
	var t: float = w._anim_time
	_pool_dynamic(ci, w, t)
	_shrine_dynamic(ci, w, t)
	_lamps_dynamic(ci, w, t)
	_tree_dynamic(ci, w, t)


# ——————————————————————————————— 动态层（人物/纸条/假人/高亮）———————————————————————————————

static func paint_entities(ci: CanvasItem, w) -> void:
	var t: float = w._anim_time
	_entities(ci, w, t)
	_highlight_ring(ci, w, t)


static func _pool_dynamic(ci: CanvasItem, w, t: float) -> void:
	var c: Vector2 = w._pool_center
	var rx: float = w._water_radii.x
	var ry: float = w._water_radii.y
	# 水面流动高光已由 pool_water.gdshader 的斜向扫光提供，这里不再叠程序化高光，避免视觉打架。
	# 涟漪（椭圆环 + 高光点）
	for i in range(w._ripples.size()):
		var rip: Dictionary = w._ripples[i]
		var phase: float = fmod(t * 0.32 + float(rip["phase"]), 1.0)
		var rr: float = 8.0 + phase * 46.0
		var alpha: float = (1.0 - phase) * 0.42
		var rp: Vector2 = rip["pos"]
		ci.draw_polyline(U.arc_pts(rp + Vector2(0.0, 2.0), rr, rr * 0.46, 0.0, TAU, 22), Color(0.82, 0.66, 0.36, alpha), 2.0, true)
		ci.draw_polyline(U.arc_pts(rp + Vector2(0.0, 2.0), rr * 0.72, rr * 0.33, 0.3, 2.4, 10), Color(1.0, 0.9, 0.68, alpha * 0.75), 1.4, true)
		if phase < 0.35:
			ci.draw_circle(rp + Vector2(rr * 0.5, 2.0 - rr * 0.16), 1.6, Color(1.0, 0.92, 0.7, (0.35 - phase) * 1.6))
	# 踩踏涟漪（玩家在池内走动时由 world_area 生成，FB-015）
	for i in range(w._foot_ripples.size()):
		var rip: Dictionary = w._foot_ripples[i]
		var rip_phase: float = clampf(float(rip["age"]) / float(rip["life"]), 0.0, 1.0)
		var rip_rr: float = 8.0 + rip_phase * 40.0
		var rip_alpha: float = (1.0 - rip_phase) * 0.45
		var rip_pos: Vector2 = rip["pos"]
		ci.draw_polyline(U.arc_pts(rip_pos + Vector2(0.0, 2.0), rip_rr, rip_rr * 0.46, 0.0, TAU, 22), Color(0.82, 0.66, 0.36, rip_alpha), 2.0, true)
		ci.draw_polyline(U.arc_pts(rip_pos + Vector2(0.0, 2.0), rip_rr * 0.72, rip_rr * 0.33, 0.3, 2.4, 10), Color(1.0, 0.9, 0.68, rip_alpha * 0.75), 1.4, true)
	# 气泡（酒气咕嘟）
	for i in range(w._bubbles.size()):
		var bub: Dictionary = w._bubbles[i]
		var phase2: float = fmod(t * float(bub["speed"]) + float(bub["phase"]), 1.0)
		var bp := Vector2(float(bub["x"]), float(bub["y"]) - phase2 * 46.0)
		var r: float = float(bub["radius"]) * (0.6 + 0.4 * phase2)
		var ba: float = 0.55 * (1.0 - phase2 * 0.55)
		ci.draw_circle(bp, r, Color(0.78, 0.66, 0.38, ba * 0.8))
		ci.draw_arc(bp, r + 2.0, 0.0, TAU, 12, Color(0.92, 0.82, 0.54, ba * 0.6), 1.5, true)
		ci.draw_circle(bp + Vector2(-r * 0.35, -r * 0.35), r * 0.3, Color(1.0, 0.94, 0.78, ba * 0.85))
	# 酒气：5 缕上升的暖黄雾团
	for i in range(5):
		var ph3: float = float(i) * 0.83
		var life: float = fmod(t * 0.16 + float(i) * 0.21, 1.0)
		var sx: float = c.x - rx * 0.5 + rx * 0.24 * float(i) + sin(t * 0.5 + ph3) * 14.0 + life * 12.0
		var sy: float = c.y - ry * 0.35 - life * 86.0
		var rr2: float = 12.0 + life * 26.0
		U.soft_circle(ci, Vector2(sx, sy), rr2, Color(0.88, 0.76, 0.46, 0.13 * (1.0 - life) * (0.6 + 0.4 * sin(t * 1.1 + ph3))), 3, 14)
	# 池面游动的光斑（暖色微小亮点）
	for i in range(6):
		var a: float = t * 0.3 + float(i) * 1.9
		var pp: Vector2 = c + Vector2(cos(a) * rx * 0.6, sin(a * 1.3) * ry * 0.5)
		var tw: float = 0.5 + 0.5 * sin(t * 1.6 + float(i) * 1.1)
		ci.draw_circle(pp, 1.5, Color(0.98, 0.86, 0.56, 0.25 + 0.3 * tw))


static func _shrine_dynamic(ci: CanvasItem, w, t: float) -> void:
	var foot: Vector2 = w._shrine_pos
	var pulse: float = 0.5 + 0.5 * sin(t * 1.6)
	# 香火暖光（地面光晕 + 神龛内暖光）
	U.soft_ellipse(ci, foot + Vector2(0.0, -6.0), 104.0 + pulse * 8.0, 58.0 + pulse * 5.0, Color(0.95, 0.66, 0.3, 0.09 + 0.04 * pulse), 3)
	U.soft_circle(ci, foot + Vector2(0.0, -36.0), 46.0 + pulse * 4.0, Color(1.0, 0.72, 0.36, 0.12), 3, 14)
	# 三缕青烟（正弦上升，扩散变淡）
	for i in range(3):
		var sx: float = foot.x - 8.0 + float(i) * 8.0
		var sy: float = foot.y - 40.0
		for k in range(3):
			var life: float = fmod(t * 0.26 + float(i) * 0.31 + float(k) * 0.33, 1.0)
			var p: Vector2 = Vector2(sx + sin(life * 5.0 + float(i) * 1.7 + float(k)) * (4.0 + life * 10.0), sy - life * 64.0)
			U.soft_circle(ci, p, 5.0 + life * 10.0, Color(0.84, 0.86, 0.82, 0.2 * (1.0 - life)), 2, 10)
	# 香头火光
	for i in range(3):
		var fx: float = foot.x - 8.0 + float(i) * 8.0
		var fy: float = foot.y - 42.0
		var tw: float = 0.65 + 0.35 * sin(t * 3.3 + float(i) * 1.9)
		ci.draw_circle(Vector2(fx, fy), 1.8 + 0.6 * tw, Color(1.0, 0.66, 0.3, 0.9))
		U.soft_circle(ci, Vector2(fx, fy), 7.0, Color(1.0, 0.62, 0.28, 0.35 * tw), 2, 8)


static func _lamps_dynamic(ci: CanvasItem, w, t: float) -> void:
	for i in range(w._lamp_posts.size()):
		var lp: Dictionary = w._lamp_posts[i]
		var foot: Vector2 = lp["pos"]
		var ph: float = float(lp.get("phase", float(i) * 1.7))
		var sway: float = sin(t * 1.25 + ph) * 2.2
		var top: Vector2 = foot + Vector2(20.0, -68.0)
		# 暖光光晕
		var tw: float = 0.5 + 0.5 * sin(t * 2.2 + ph)
		U.soft_circle(ci, top + Vector2(sway * 0.6, 28.0), 70.0 + tw * 8.0, Color(1.0, 0.66, 0.3, 0.1 + 0.04 * tw), 4, 18)
		U.soft_circle(ci, top + Vector2(sway * 0.6, 28.0), 26.0, Color(1.0, 0.8, 0.45, 0.14 + 0.06 * tw), 3, 12)
		# 灯笼本体（贴图或回退）
		if not _draw_sprite(ci, w, "lantern", top + Vector2(sway, 0.0), ANCH_LANTERN):
			P.red_lantern(ci, top + Vector2(sway * 0.4, 0.0), 1.0, sway, true)
		# 光晕落在附近地面上的暖色椭圆
		U.soft_ellipse(ci, foot + Vector2(14.0, 4.0), 36.0, 14.0, Color(1.0, 0.68, 0.34, 0.07 + 0.03 * tw), 2)


static func _tree_dynamic(ci: CanvasItem, w, t: float) -> void:
	var foot: Vector2 = w._tree_pos
	# 树冠透光光斑（金绿暖光，缓慢明灭）
	for i in range(7):
		var gx: float = foot.x - 100.0 + 190.0 * U.h01(i, 601)
		var gy: float = foot.y - 252.0 + 92.0 * U.h01(i, 602)
		var tw: float = 0.5 + 0.5 * sin(t * (0.7 + 0.6 * U.h01(i, 603)) + float(i) * 1.3)
		U.soft_ellipse(ci, Vector2(gx + sin(t * 0.3 + float(i)) * 3.0, gy), 14.0 + 8.0 * U.h01(i, 604), 7.0 + 4.0 * U.h01(i, 605), Color(1.0, 0.9, 0.56, 0.08 + 0.11 * tw), 2)
	# 树上祈福红布条（随风摆动）
	for i in range(w._ribbons.size()):
		var rb: Dictionary = w._ribbons[i]
		var top: Vector2 = rb["pos"]
		var length: float = float(rb["len"])
		var phase: float = float(rb["phase"])
		var pts := PackedVector2Array([top])
		var segs: int = 6
		for k in range(1, segs + 1):
			var u: float = float(k) / float(segs)
			pts.append(top + Vector2(sin(t * 1.3 + phase + u * 3.6) * (2.0 + 4.0 * u), length * u))
		ci.draw_polyline(pts, Color(0.06, 0.03, 0.03, 0.85), 4.8, true)
		ci.draw_polyline(pts, U.mix(U.RED_CLOTH, U.RED_BRIGHT, 0.3 + 0.25 * U.h01(i, 611)), 3.0, true)
		ci.draw_line(pts[segs], pts[segs] + Vector2(1.6, 5.0), Color(0.62, 0.2, 0.18, 0.85), 1.4, true)
		ci.draw_circle(top, 2.0, Color(0.78, 0.62, 0.32, 0.9))
	# 树洞微光（暖色呼吸）
	var hollow: Vector2 = foot + Vector2(5.0, -74.0)
	var tw2: float = 0.5 + 0.5 * sin(t * 1.1)
	U.soft_circle(ci, hollow, 14.0 + tw2 * 3.0, Color(0.9, 0.6, 0.3, 0.1 + 0.08 * tw2), 2, 10)


static func _entities(ci: CanvasItem, w, t: float) -> void:
	var items: Array = []
	for i in range(w._npcs.size()):
		var n: Dictionary = w._npcs[i]
		items.append({"y": (n["pos"] as Vector2).y, "kind": "npc", "i": i, "ref": n,
			"z": float(n.get("z_height", 0.0))})
	for i in range(w._notes.size()):
		var n2: Dictionary = w._notes[i]
		items.append({"y": (n2["pos"] as Vector2).y, "kind": "note", "i": i, "ref": n2,
			"z": float(n2.get("z_height", 0.0))})
	for i in range(w._encounters.size()):
		var e: Dictionary = w._encounters[i]
		items.append({"y": (e["pos"] as Vector2).y, "kind": "enc", "i": i, "ref": e,
			"z": float(e.get("z_height", 0.0))})
	items.append({"y": (w.DUMMY_POS as Vector2).y, "kind": "dummy", "i": 0, "ref": {}})
	# 排序键 = 地面 y + 实体 z_height（高处分层：台上实体压在台下实体之后绘制）。
	items.sort_custom(_entity_less)
	for it in items:
		match str(it["kind"]):
			"npc":
				_draw_npc_entity(ci, w, it["ref"], int(it["i"]), t)
			"note":
				_draw_note_entity(ci, w, it["ref"], int(it["i"]), t)
			"enc":
				_draw_enc_entity(ci, w, it["ref"], int(it["i"]), t)
			"dummy":
				_draw_dummy_entity(ci, w, t)


# 训练木桩（假人）尺寸常量：柱半径 / 柱高 / 横杆半长，避免魔法数字。
const DUMMY_POST_HALF := 4.0
const DUMMY_POST_HEIGHT := 78.0
const DUMMY_BAR_HALF := 18.0
const DUMMY_WRAP_HALF := 7.0
const DUMMY_WRAP_HALF_Y := 10.0


static func _draw_dummy_entity(ci: CanvasItem, w, t: float) -> void:
	var pos: Vector2 = w.DUMMY_POS
	var pulse: float = 0.5 + 0.5 * sin(t * 1.6)
	# 烘焙接触影（低 α 硬边椭圆，不做柔边渐变）
	U.shadow_ellipse(ci, pos + Vector2(2.0, 3.0), 20.0, 7.0, 0.40)

	# 独立造型：木桩 + 横杆 + 草绳捆扎 + 红布结，区别于稻草人敌人与村民 NPC。
	# 支撑斜腿
	ci.draw_line(pos + Vector2(-2.0, -6.0), pos + Vector2(-12.0, 0.0), U.WOOD_DARK, 3.0, true)
	ci.draw_line(pos + Vector2(2.0, -6.0), pos + Vector2(12.0, 0.0), U.WOOD_DARK, 3.0, true)
	# 主柱（暗边 + 木色 + 左侧受光条）
	ci.draw_rect(Rect2(pos.x - DUMMY_POST_HALF, pos.y - DUMMY_POST_HEIGHT,
		DUMMY_POST_HALF * 2.0, DUMMY_POST_HEIGHT), U.WOOD_DARK)
	ci.draw_rect(Rect2(pos.x - DUMMY_POST_HALF + 1.0, pos.y - DUMMY_POST_HEIGHT + 1.0,
		DUMMY_POST_HALF * 2.0 - 2.0, DUMMY_POST_HEIGHT - 2.0), U.WOOD)
	ci.draw_rect(Rect2(pos.x - DUMMY_POST_HALF + 1.0, pos.y - DUMMY_POST_HEIGHT + 1.0,
		2.0, DUMMY_POST_HEIGHT - 2.0), U.WOOD_LIGHT)
	# 顶部木梢
	ci.draw_rect(Rect2(pos.x - 2.0, pos.y - DUMMY_POST_HEIGHT - 4.0, 4.0, 4.0), U.WOOD_LIGHT)
	# 横杆
	ci.draw_rect(Rect2(pos.x - DUMMY_BAR_HALF, pos.y - 64.0,
		DUMMY_BAR_HALF * 2.0, 6.0), U.WOOD_DARK)
	ci.draw_rect(Rect2(pos.x - DUMMY_BAR_HALF + 1.0, pos.y - 64.0,
		DUMMY_BAR_HALF * 2.0 - 2.0, 3.0), U.WOOD_LIGHT)
	# 草绳捆扎（中层草束 + 垂落纤维）
	U.fill_ellipse(ci, pos + Vector2(0.0, -51.0), DUMMY_WRAP_HALF, DUMMY_WRAP_HALF_Y, U.PAPER_DARK, 12)
	for k in range(5):
		var fx: float = pos.x - 5.0 + float(k) * 2.5
		ci.draw_line(Vector2(fx, pos.y - 58.0), Vector2(fx - 1.0, pos.y - 42.0), U.PAPER, 1.0, true)
	# 红布结与双尾
	ci.draw_rect(Rect2(pos.x - 2.0, pos.y - 63.0, 4.0, 4.0), U.RED_CLOTH)
	ci.draw_line(pos + Vector2(-1.0, -60.0), pos + Vector2(-3.0, -50.0), U.RED_CLOTH, 2.0, true)
	ci.draw_line(pos + Vector2(1.0, -60.0), pos + Vector2(3.0, -50.0), U.RED_BRIGHT, 2.0, true)

	_label(ci, w, "历练木桩", pos + Vector2(0.0, -100.0), 15,
		Color(0.86, 0.78, 0.58, 0.95 + 0.05 * pulse))


static func _draw_npc_entity(ci: CanvasItem, w, npc: Dictionary, idx: int, t: float) -> void:
	var pos: Vector2 = npc["pos"]
	var npc_id: String = str(npc.get("npc_id", ""))
	var role: String = str(npc.get("role", ""))
	var npc_name: String = str(npc.get("name", "村民"))
	var bob: float = sin(t * 1.6 + float(idx) * 1.1) * 1.4
	var ft: Vector2 = pos + Vector2(0.0, bob)
	U.shadow_ellipse(ci, pos + Vector2(1.0, 2.0), 19.0, 7.0, 0.46)
	var key: String = "npc_" + P.npc_kind(npc_id, role, npc_name)
	if not _draw_sprite(ci, w, key, ft, ANCH_NPC):
		P.draw_npc(ci, ft, npc_id, role, npc_name, t)
	_label(ci, w, npc_name, pos + Vector2(0.0, -94.0 + bob * 0.4), 15, C_LABEL)
	if str(npc.get("quest_id", "")) != "":
		var qp: float = 0.5 + 0.5 * sin(t * 2.6 + float(idx))
		var qpos: Vector2 = pos + Vector2(0.0, -122.0 - 3.0 * qp)
		# 柔光 + 八角星芒 + 金菱（任务标记）
		U.soft_circle(ci, qpos, 15.0, Color(0.95, 0.76, 0.4, 0.16 + 0.1 * qp), 2, 10)
		ci.draw_line(qpos + Vector2(-10.0, 0.0), qpos + Vector2(10.0, 0.0), Color(1.0, 0.9, 0.62, 0.25 + 0.3 * qp), 1.2, true)
		ci.draw_line(qpos + Vector2(0.0, -10.0), qpos + Vector2(0.0, 10.0), Color(1.0, 0.9, 0.62, 0.25 + 0.3 * qp), 1.2, true)
		var dia := PackedVector2Array([qpos + Vector2(0.0, -9.0), qpos + Vector2(6.5, 0.0), qpos + Vector2(0.0, 9.0), qpos + Vector2(-6.5, 0.0)])
		ci.draw_colored_polygon(dia, Color(0.06, 0.06, 0.055, 0.92))
		ci.draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), Color(0.9, 0.72, 0.38, 0.75 + 0.25 * qp), 1.6, true)
		ci.draw_colored_polygon(PackedVector2Array([qpos + Vector2(0.0, -5.0), qpos + Vector2(3.6, 0.0), qpos + Vector2(0.0, 5.0), qpos + Vector2(-3.6, 0.0)]), Color(0.86, 0.68, 0.34, 0.85 + 0.15 * qp))
		ci.draw_circle(qpos + Vector2(-1.0, -1.6), 1.2, Color(1.0, 0.92, 0.7, 0.9))


static func _draw_note_entity(ci: CanvasItem, w, note: Dictionary, idx: int, t: float) -> void:
	var pos: Vector2 = note["pos"]
	var nid: String = str(note.get("note_id", ""))
	var read: bool = w._read_notes.has(nid)
	var pulse: float = 0.5 + 0.5 * sin(t * 2.4 + float(idx) * 1.3)
	var c: Vector2 = pos + Vector2(0.0, -27.0)
	var ang: float = -0.13 + float(idx % 3) * 0.09
	U.shadow_ellipse(ci, pos + Vector2(1.0, 3.0), 26.0, 9.0, 0.42)
	if not read:
		var r1: float = 34.0 + pulse * 5.0
		ci.draw_polyline(U.arc_pts(pos + Vector2(0.0, -2.0), r1, r1 * 0.55, 0.0, TAU, 26), Color(0.88, 0.7, 0.38, 0.28 + 0.22 * pulse), 2.2, true)
		ci.draw_polyline(U.arc_pts(pos + Vector2(0.0, -2.0), r1 * 0.82, r1 * 0.45, 0.0, TAU, 22), Color(0.95, 0.84, 0.54, 0.16 + 0.14 * pulse), 1.4, true)
		# 纸页飘起的小光点
		for k in range(3):
			var a: float = t * 0.8 + float(k) * 2.1 + float(idx)
			var gp: Vector2 = c + Vector2(cos(a) * 26.0, -14.0 - fmod(t * 9.0 + float(k) * 6.0, 18.0))
			ci.draw_circle(gp, 1.4, Color(0.96, 0.86, 0.58, 0.4 + 0.25 * pulse))
	var tex: Texture2D = _tex(w, "note_scroll")
	if tex != null:
		ci.draw_set_transform(c + Vector2(0.0, 2.0), ang, Vector2.ONE)
		var m: Color = Color(0.6, 0.6, 0.58, 0.86) if read else Color.WHITE
		ci.draw_texture_rect(tex, Rect2(-24.0, -24.0, 48.0, 48.0), false, m)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		P.note_scroll(ci, c, ang, read, Color.WHITE, w._font)
	var title_col: Color = C_LABEL_DIM if read else C_LABEL
	_label(ci, w, str(note.get("title", "告示")), pos + Vector2(0.0, -78.0), 14, title_col)


static func _draw_enc_entity(ci: CanvasItem, w, enc: Dictionary, idx: int, t: float) -> void:
	var pos: Vector2 = enc["pos"]
	var defeated: bool = bool(enc.get("defeated", false))
	var cooling: bool = w._clock < float(enc.get("ready_at", 0.0))
	U.shadow_ellipse(ci, pos + Vector2(2.0, 4.0), 34.0, 11.0, 0.46)
	if defeated:
		_draw_scarecrow_remains(ci, pos, idx)
		_label(ci, w, "假人残骸", pos + Vector2(0.0, 30.0), 14, Color(0.58, 0.61, 0.59, 0.92))
		return
	var pulse: float = 0.5 + 0.5 * sin(t * 1.8 + float(idx) * 1.7)
	if not cooling:
		# 警戒范围：双环 + 旋转刻度（比原版更精细）
		ci.draw_polyline(U.arc_pts(pos + Vector2(0.0, 4.0), 72.0, 34.0, 0.0, TAU, 40), Color(0.72, 0.34, 0.28, 0.16 + 0.1 * pulse), 2.0, true)
		ci.draw_polyline(U.arc_pts(pos + Vector2(0.0, 4.0), 60.0 + pulse * 3.0, 28.0 + pulse * 1.5, 0.0, TAU, 32), Color(0.82, 0.42, 0.32, 0.12 + 0.09 * pulse), 1.4, true)
		for k in range(10):
			var a: float = TAU * float(k) / 10.0 + t * 0.25
			var p1: Vector2 = pos + Vector2(cos(a) * 66.0, sin(a) * 31.0 + 4.0)
			var p2: Vector2 = pos + Vector2(cos(a) * 72.0, sin(a) * 34.0 + 4.0)
			ci.draw_line(p1, p2, Color(0.82, 0.45, 0.34, 0.3 + 0.2 * pulse), 1.4, true)
	var sway: float = sin(t * 1.1 + float(idx)) * 2.2
	var modulate: Color = Color(0.62, 0.66, 0.7, 1.0) if cooling else Color.WHITE
	if not _draw_sprite(ci, w, "scarecrow", pos + Vector2(sway * 0.4, 0.0), ANCH_SCARE, modulate):
		P.scarecrow(ci, pos, sway, cooling)
	var label_col: Color = Color(0.6, 0.63, 0.61, 0.9) if cooling else Color(0.94, 0.64, 0.52, 1.0)
	_label(ci, w, "田埂假人", pos + Vector2(0.0, -102.0), 15, label_col)


static func _draw_scarecrow_remains(ci: CanvasItem, pos: Vector2, idx: int) -> void:
	# 倒下的木桩与横杆
	ci.draw_line(pos + Vector2(-34.0, -2.0), pos + Vector2(30.0, -14.0), Color(0.05, 0.05, 0.05, 0.9), 8.0, true)
	ci.draw_line(pos + Vector2(-34.0, -2.0), pos + Vector2(30.0, -14.0), U.WOOD.darkened(0.12), 5.4, true)
	ci.draw_line(pos + Vector2(-30.0, -5.0), pos + Vector2(26.0, -16.0), Color(0.42, 0.32, 0.2, 0.6), 1.4, true)
	# 散落稻草（两堆）
	for k in range(2):
		var base: Vector2 = pos + Vector2(-18.0 + 34.0 * float(k), 2.0 + 2.0 * float(k))
		U.fill_ellipse(ci, base, 22.0, 8.0, Color(0.24, 0.19, 0.1, 0.95), 14)
		for j in range(12):
			var a: float = -2.9 + 0.32 * float(j) + 0.15 * float(k)
			var len_s: float = 14.0 + 8.0 * U.h01(idx * 17 + k, j)
			ci.draw_line(base, base + Vector2(cos(a) * len_s, sin(a) * len_s * 0.45), Color(0.5, 0.4, 0.2, 0.9) if j % 2 == 0 else Color(0.36, 0.29, 0.14, 0.9), 1.6, true)
	# 斜倒的破斗笠
	var hc: Vector2 = pos + Vector2(20.0, -8.0)
	var hat := PackedVector2Array([hc + Vector2(-20.0, 2.0), hc + Vector2(-6.0, -12.0), hc + Vector2(8.0, -13.0), hc + Vector2(22.0, 0.0), hc + Vector2(10.0, 7.0), hc + Vector2(-12.0, 8.0)])
	ci.draw_colored_polygon(hat, Color(0.05, 0.05, 0.05, 0.85))
	for i in range(hat.size()):
		ci.draw_line(hat[i], hat[(i + 1) % hat.size()], Color(0.35, 0.28, 0.15, 0.95), 1.6, true)
	for i in range(4):
		var hp: Vector2 = hc + Vector2(-14.0 + float(i) * 9.0, 2.0)
		ci.draw_line(hp + Vector2(0.0, -2.0), hc + Vector2(2.0, -11.0), Color(0.28, 0.22, 0.11, 0.75), 1.0, true)
	# 红纸符碎片
	ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-6.0, -8.0), pos + Vector2(6.0, -11.0), pos + Vector2(9.0, -1.0), pos + Vector2(-3.0, 3.0)]), U.RED_CLOTH.darkened(0.05))
	ci.draw_line(pos + Vector2(-3.0, -5.0), pos + Vector2(5.0, -8.0), Color(0.9, 0.75, 0.4, 0.8), 1.2, true)
	ci.draw_line(pos + Vector2(0.0, -7.0), pos + Vector2(1.0, -1.0), Color(0.9, 0.75, 0.4, 0.75), 1.0, true)
	# 破麻布片
	ci.draw_colored_polygon(PackedVector2Array([pos + Vector2(-26.0, 4.0), pos + Vector2(-14.0, 0.0), pos + Vector2(-8.0, 8.0), pos + Vector2(-20.0, 11.0)]), Color(0.19, 0.2, 0.2, 0.95))
	ci.draw_line(pos + Vector2(-24.0, 6.0), pos + Vector2(-10.0, 3.0), Color(0.35, 0.36, 0.34, 0.6), 1.0, true)


static func _highlight_ring(ci: CanvasItem, w, t: float) -> void:
	if not w._world_active or w._nearest.is_empty():
		return
	var pos: Vector2 = w._nearest["pos"]
	var kind: String = str(w._nearest.get("kind", ""))
	var enc_like: bool = kind == "encounter"
	var gold := Color(0.96, 0.8, 0.47, 1.0) if not enc_like else Color(0.94, 0.56, 0.42, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(t * 4.0)
	# 地面柔光
	U.soft_ellipse(ci, pos + Vector2(0.0, 2.0), 64.0 + pulse * 4.0, 32.0 + pulse * 2.0, Color(gold.r, gold.g, gold.b, 0.1), 3)
	# 外环（虚线，慢转）
	var rot: float = t * 0.55
	for i in range(18):
		var a0: float = rot + TAU * float(i) / 18.0
		var a1: float = a0 + TAU / 18.0 * 0.55
		var pts := PackedVector2Array()
		for k in range(5):
			var a: float = lerpf(a0, a1, float(k) / 4.0)
			pts.append(pos + Vector2(cos(a) * (54.0 + pulse * 3.0), sin(a) * (27.0 + pulse * 1.5) + 3.0))
		ci.draw_polyline(pts, Color(gold.r, gold.g, gold.b, 0.62 + 0.25 * pulse), 2.4, true)
	# 内环
	ci.draw_polyline(U.arc_pts(pos + Vector2(0.0, 3.0), 44.0 + pulse * 2.0, 21.5 + pulse, 0.0, TAU, 36), Color(gold.r, gold.g, gold.b, 0.45 + 0.25 * pulse), 1.8, true)
	# 刻度
	for i in range(8):
		var a2: float = -rot * 0.6 + TAU * float(i) / 8.0
		var d := Vector2(cos(a2) * 48.0, sin(a2) * 24.0)
		var d2 := Vector2(cos(a2) * 54.5, sin(a2) * 27.2)
		ci.draw_line(pos + Vector2(0.0, 3.0) + d, pos + Vector2(0.0, 3.0) + d2, Color(0.98, 0.9, 0.7, 0.55), 1.6, true)
	# 四个浮动菱形
	for i in range(4):
		var ang: float = TAU * float(i) / 4.0 + PI * 0.25
		var fp: Vector2 = pos + Vector2(cos(ang) * 63.0, sin(ang) * 31.0 + 3.0)
		fp.y += sin(t * 2.2 + float(i) * 1.3) * 2.4
		var s: float = 4.2 + 0.6 * sin(t * 3.0 + float(i))
		var dia := PackedVector2Array([fp + Vector2(0.0, -s), fp + Vector2(s, 0.0), fp + Vector2(0.0, s), fp + Vector2(-s, 0.0)])
		ci.draw_colored_polygon(dia, Color(0.06, 0.07, 0.075, 0.9))
		ci.draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), gold, 1.4, true)
		ci.draw_circle(fp, 1.2, Color(0.98, 0.92, 0.74, 0.9))
	# 顶部浮动符号：F 按键徽章（高于名字牌与任务菱形，避免遮挡）
	var badge: Vector2 = pos + Vector2(0.0, -146.0 + sin(t * 2.2) * 2.5)
	_draw_key_badge(ci, w, badge, "F", gold, pulse)


static func _draw_key_badge(ci: CanvasItem, w, c: Vector2, text: String, accent: Color, pulse: float) -> void:
	U.soft_circle(ci, c, 28.0, Color(accent.r, accent.g, accent.b, 0.12 + 0.08 * pulse), 2, 14)
	var hw: float = 19.0
	var hh: float = 15.0
	var ch: float = 4.0
	# 圆角八角键帽
	var pts := PackedVector2Array([
		c + Vector2(-hw + ch, -hh - 2.0), c + Vector2(hw - ch, -hh - 2.0), c + Vector2(hw, -hh - 2.0 + ch), c + Vector2(hw, hh - 2.0 - ch),
		c + Vector2(hw - ch, hh - 2.0), c + Vector2(-hw + ch, hh - 2.0), c + Vector2(-hw, hh - 2.0 - ch), c + Vector2(-hw, -hh - 2.0 + ch),
	])
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-hw + ch, -hh + 3.0), c + Vector2(hw - ch, -hh + 3.0), c + Vector2(hw + 1.0, -hh + 3.0 + ch), c + Vector2(hw + 1.0, hh + 2.0),
		c + Vector2(-hw - 1.0, hh + 2.0), c + Vector2(-hw - 1.0, -hh + 3.0 + ch),
	]), Color(0.0, 0.0, 0.0, 0.45))
	ci.draw_colored_polygon(pts, Color(0.06, 0.07, 0.075, 0.95))
	ci.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[6], pts[7], pts[0]]), accent, 1.8, true)
	# 内描金线与高光
	ci.draw_line(c + Vector2(-hw + 4.0, -hh + 0.5), c + Vector2(hw - 4.0, -hh + 0.5), Color(1.0, 0.94, 0.76, 0.45), 1.2, true)
	ci.draw_line(c + Vector2(-hw + 2.5, hh - 4.5), c + Vector2(hw - 2.5, hh - 4.5), Color(0.0, 0.0, 0.0, 0.5), 1.6, true)
	# 底部小三角指向目标
	var tip := PackedVector2Array([c + Vector2(-5.0, hh - 1.0), c + Vector2(5.0, hh - 1.0), c + Vector2(0.0, hh + 5.5)])
	ci.draw_colored_polygon(tip, Color(0.06, 0.07, 0.075, 0.95))
	ci.draw_polyline(PackedVector2Array([tip[0], tip[2], tip[1]]), accent, 1.4, true)
	# 字母
	var font: Font = w._font
	if font == null:
		font = ThemeDB.fallback_font
	var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var base := Vector2(c.x - tw * 0.5, c.y + 5.0)
	ci.draw_string(font, base + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.0, 0.0, 0.0, 0.8))
	ci.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.98, 0.93, 0.8, 1.0))


static func _world_ambient(ci: CanvasItem, w, t: float) -> void:
	var W: float = w.world_width
	var H: float = w.world_height
	# 世界范围内固定锚点的浮尘：只做局部小幅摆动，不随玩家平移（FB-012）
	for i in range(24):
		var ph: float = U.h01(i, 501) * TAU
		var bx: float = U.h01(i, 503) * W
		var by: float = U.h01(i, 504) * H
		var p: Vector2 = Vector2(bx, by) + Vector2(sin(t * 0.4 + ph) * 14.0, cos(t * 0.3 + ph) * 8.0)
		var tw: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * (0.8 + 1.2 * U.h01(i, 505)) + ph))
		var col: Color = Color(0.95, 0.88, 0.68, 0.22 * tw) if i % 3 != 0 else Color(0.82, 0.9, 0.88, 0.18 * tw)
		U.fill_ellipse(ci, p, 1.6 + 1.4 * U.h01(i, 506), 1.6 + 1.4 * U.h01(i, 507), col, 6)
	# 世界固定萤光/光点（树下、池边、庙前）
	for g in w._glow_spots:
		var gpos: Vector2 = g["pos"]
		var phase: float = float(g["phase"])
		var tw2: float = 0.5 + 0.5 * sin(t * float(g.get("speed", 1.2)) + phase)
		var drift := Vector2(sin(t * 0.5 + phase) * float(g.get("drift", 10.0)), cos(t * 0.4 + phase * 1.3) * float(g.get("drift", 10.0)) * 0.5)
		var gp: Vector2 = gpos + drift
		U.soft_circle(ci, gp, float(g.get("r", 9.0)) * (0.7 + 0.5 * tw2), Color(0.95, 0.76, 0.4, 0.18 + 0.26 * tw2), 3, 10)
		ci.draw_circle(gp, 1.7, Color(0.98, 0.9, 0.65, 0.5 + 0.35 * tw2))
	# 树下飘落的三片叶子
	for i in range(3):
		var lt: float = fmod(t * 0.12 + float(i) * 0.33, 1.0)
		var lp: Vector2 = w._tree_pos + Vector2(-150.0 + 130.0 * float(i) + sin(t * 1.3 + float(i)) * 22.0 + lt * 60.0, -150.0 + lt * 150.0)
		var lang: float = t * 1.8 + float(i) * 1.7
		U.draw_leaf(ci, lp, 5.0, lang, Color(0.36, 0.48, 0.3, 0.85 * (1.0 - absf(lt - 0.5) * 1.4)))


# ——————————————————————————————— 前景层：光柱 / 薄雾 / 树影 / 暗角 ———————————————————————————————

static func paint_front(ci: CanvasItem, w) -> void:
	var t: float = w._anim_time
	_world_ambient(ci, w, t)
	# 1) 斜射光柱（世界固定位置，沿左上→右下斜落；径向柔边贴图，无硬边）
	var beam_dir := Vector2(0.55, 0.83).normalized()
	for sh in w._sun_shafts:
		var base: Vector2 = sh["pos"]
		var length: float = float(sh["len"])
		var w0: float = float(sh["w"])
		var a: float = float(sh["alpha"]) * (0.7 + 0.3 * sin(t * 0.22 + float(sh["phase"])))
		U.draw_beam(ci, base, beam_dir, length, w0 * 4.2, Color(1.0, 0.93, 0.74, a * 1.5))
	# 2) 薄雾带（世界固定锚点，只缓慢漂移，不跟随玩家；FB-003）
	for mb in w._mist_bands:
		var phase: float = float(mb["phase"])
		var drift: float = float(mb["drift"])
		var center: Vector2 = mb["pos"] + Vector2(sin(t * 0.11 + phase) * drift, cos(t * 0.09 + phase) * drift * 0.5)
		var mist_a: float = float(mb["alpha"]) * (0.75 + 0.25 * sin(t * 0.27 + phase))
		U.soft_ellipse(ci, center, float(mb["rx"]), float(mb["ry"]), Color(0.7, 0.79, 0.78, mist_a * 1.8), 1)
		U.soft_ellipse(ci, center - Vector2(130.0, -14.0), float(mb["rx"]) * 0.58, float(mb["ry"]) * 0.66, Color(0.66, 0.76, 0.76, mist_a * 1.2), 1)
	# 3) 前景树影（老槐树下缘的深色叶簇，玩家走到树后会部分被遮）
	_foreground_tree(ci, w, t)
	# 4) 世界边缘暗角
	var W: float = w.world_width
	var H: float = w.world_height
	var edge := Color(0.012, 0.018, 0.02, 0.56)
	var clear := Color(0.012, 0.018, 0.02, 0.0)
	var band: float = 78.0
	ci.draw_polygon(U.quad(Rect2(0.0, 0.0, W, band)), PackedColorArray([edge, edge, clear, clear]))
	ci.draw_polygon(U.quad(Rect2(0.0, H - band, W, band)), PackedColorArray([clear, clear, edge, edge]))
	ci.draw_polygon(U.quad(Rect2(0.0, 0.0, band, H)), PackedColorArray([edge, clear, clear, edge]))
	ci.draw_polygon(U.quad(Rect2(W - band, 0.0, band, H)), PackedColorArray([clear, edge, edge, clear]))
	# 四角加深三角
	var c_edge := Color(0.012, 0.018, 0.02, 0.46)
	var c_clear := Color(0.012, 0.018, 0.02, 0.0)
	var cb: float = band * 1.5
	ci.draw_polygon(PackedVector2Array([Vector2(0.0, 0.0), Vector2(cb, 0.0), Vector2(0.0, cb)]), PackedColorArray([c_edge, c_clear, c_clear]))
	ci.draw_polygon(PackedVector2Array([Vector2(W, 0.0), Vector2(W, cb), Vector2(W - cb, 0.0)]), PackedColorArray([c_edge, c_clear, c_clear]))
	ci.draw_polygon(PackedVector2Array([Vector2(0.0, H), Vector2(0.0, H - cb), Vector2(cb, H)]), PackedColorArray([c_edge, c_clear, c_clear]))
	ci.draw_polygon(PackedVector2Array([Vector2(W, H), Vector2(W - cb, H), Vector2(W, H - cb)]), PackedColorArray([c_edge, c_clear, c_clear]))


## 树冠遮挡系数：玩家落在树根附近的纵向带内才被树冠遮挡，带外为 0（FB-007）。
static func _tree_canopy_occlusion(foot: Vector2, p: Vector2) -> float:
	var band_top: float = foot.y - 150.0
	var band_bot: float = foot.y + 16.0
	if p.y < band_top or p.y > band_bot:
		return 0.0
	var dx: float = absf(p.x - foot.x) / 150.0
	var vert: float = 1.0 - absf(p.y - foot.y) / 166.0
	return clampf((1.0 - dx) * vert, 0.0, 1.0)


static func _foreground_tree(ci: CanvasItem, w, t: float) -> void:
	var foot: Vector2 = w._tree_pos
	var pp: Vector2 = w._player.global_position if w._player != null else w._spawn_point
	var occ: float = _tree_canopy_occlusion(foot, pp)
	var alpha_k: float = 0.30 + 0.70 * occ
	var sway: float = sin(t * 0.6) * 4.0
	# 树冠下层前景叶簇（深色剪影 + 少量受光叶缘）；靠近树根的低位叶簇遮挡站在树下的玩家
	var clusters: Array = [
		[-112.0, -92.0, 46.0, 24.0], [-58.0, -74.0, 40.0, 20.0], [4.0, -70.0, 34.0, 18.0],
		[62.0, -80.0, 42.0, 20.0], [114.0, -100.0, 40.0, 22.0], [150.0, -128.0, 30.0, 18.0],
		[-148.0, -124.0, 32.0, 18.0],
		# 低位近根叶簇：贴在树干根部，玩家站到树下时压住上半身
		[-34.0, -16.0, 30.0, 14.0], [26.0, -12.0, 26.0, 13.0], [0.0, -8.0, 24.0, 12.0],
	]
	for i in range(clusters.size()):
		var cl: Array = clusters[i]
		var c: Vector2 = foot + Vector2(float(cl[0]) + sway * (0.3 + 0.06 * float(i)), float(cl[1]))
		var rx: float = float(cl[2])
		var ry: float = float(cl[3])
		var dark := Color(0.055, 0.095, 0.09, 0.93 * alpha_k)
		U.fill_ellipse(ci, c + Vector2(0.0, 2.0), rx + 4.0, ry + 3.0, Color(0.02, 0.035, 0.035, 0.55 * alpha_k), 18)
		U.fill_ellipse(ci, c, rx, ry, dark, 18)
		# 叶簇边缘的锯齿叶
		for k in range(9):
			var a: float = TAU * float(k) / 9.0 + float(i) * 0.7
			var lp: Vector2 = c + Vector2(cos(a) * rx * 0.86, sin(a) * ry * 0.82)
			U.draw_leaf(ci, lp, 8.0 + 3.0 * U.h01(i * 9 + k, 1), a + 0.5, Color(0.065, 0.115, 0.105, 0.94 * alpha_k))
		# 上缘受光叶（青绿/受月光）
		for k in range(6):
			var lx: float = -rx * 0.7 + rx * 1.4 * U.h01(i * 7 + k, 2)
			var ly: float = -ry * 0.72 + 3.0 * U.h01(i * 7 + k, 3)
			var lit: float = 0.85 if k % 2 == 0 else 0.8
			var lcol: Color = Color(0.2, 0.31, 0.26, lit * alpha_k) if k % 2 == 0 else Color(0.3, 0.43, 0.34, lit * alpha_k)
			U.draw_leaf(ci, c + Vector2(lx, ly), 6.0 + 3.0 * U.h01(i * 11 + k, 4), -0.5 + 1.0 * U.h01(i * 11 + k, 5), lcol)
	# 垂下的两缕细枝（带红布条）
	for k in range(2):
		var top: Vector2 = foot + Vector2(-30.0 + 70.0 * float(k) + sway * 0.5, -100.0)
		var pts := PackedVector2Array([top])
		for j in range(1, 6):
			var u: float = float(j) / 5.0
			pts.append(top + Vector2(sin(t * 1.1 + float(k) * 1.9 + u * 2.6) * (3.0 + 4.0 * u), 30.0 * u))
		ci.draw_polyline(pts, Color(0.035, 0.05, 0.045, 0.95 * alpha_k), 3.0, true)
		ci.draw_polyline(pts, Color(0.2, 0.28, 0.22, 0.8 * alpha_k), 1.4, true)
		ci.draw_line(pts[5], pts[5] + Vector2(1.5, 8.0), Color(0.6, 0.18, 0.16, 0.9 * alpha_k), 2.4, true)
