extends RefCounted
## 《醺》P1 第一章荒废古村 高清像素静态层绘制（方案 B，32 网格）。
## 仅在 HdPixel.is_enabled() 且 area_id == "area_01" 时由 world_area 静态层转发；
## 开关关闭或其它区域回退旧 world_scene_painter / world_props_painter 绘制。
## 不改碰撞、交互、探索点、平台数据；动态层 / 实体层 / 前景层仍走旧逻辑。
## 本脚本不使用 class_name，外部以 preload 引用。

const HdPixel := preload("res://scripts/systems/hd_pixel.gd")
const P := preload("res://scripts/world/world_props_painter.gd")

const TILES_PATH := "res://assets/art/hd_pixel/tiles/world_tiles.png"
const PROPS_PATH := "res://assets/art/hd_pixel/props/world_props.png"
const BUILDINGS_PATH := "res://assets/art/hd_pixel/props/world_buildings.png"

# 地块槽位（与 tools/art/gen_world_pixel.py 的 tiles 顺序一一对应）
const T_DIRT_A := 0
const T_DIRT_B := 1
const T_GRASS_A := 2
const T_GRASS_B := 3
const T_MOSS_A := 4
const T_MOSS_B := 5
const T_MUD_A := 6
const T_MUD_B := 7
const T_STONE_A := 8
const T_STONE_B := 9
const T_FIELD_A := 10
const T_FIELD_B := 11
const T_RIDGE := 12
const T_PUDDLE := 13
const T_GRASS_C := 14

## 路面半宽（世界坐标）；按地块中心覆盖，保持 HD 像素道路连续。
const ROAD_HALF_WIDTH := 36.0

# 小道具图集矩形（props 256×256，32 网格）
const PROP_RECT := {
	"jar": Rect2(0, 0, 64, 64),
	"basket": Rect2(64, 0, 64, 64),
	"vat": Rect2(128, 0, 64, 64),
	"grindstone": Rect2(192, 0, 64, 64),
	"firewood": Rect2(0, 64, 64, 64),
	"stump": Rect2(64, 64, 64, 64),
	"stone": Rect2(128, 64, 64, 64),
	"stele": Rect2(192, 64, 64, 96),
	"fence": Rect2(0, 128, 96, 64),
	"haystack": Rect2(96, 128, 64, 64),
	"clothesline": Rect2(160, 128, 128, 64),
	"brew_station": Rect2(0, 192, 128, 96),
}

# 建筑/地标图集矩形（buildings 320×608，32 网格）
const BUILDING_RECT := {
	"hall": Rect2(0, 0, 224, 160),
	"house_a": Rect2(0, 160, 160, 128),
	"house_b": Rect2(160, 160, 160, 128),
	"house_c": Rect2(0, 288, 160, 128),
	"house_d": Rect2(160, 288, 160, 128),
	"shrine": Rect2(0, 416, 96, 96),
	"well": Rect2(96, 416, 96, 128),
	"tree": Rect2(192, 416, 128, 192),
}

# 旧版场景的斑块分布（圆心 x/y、半宽 rx、半高 ry），保持布局与基线一致。
const GRASS_SPOTS: Array = [
	[160.0, 230.0, 260.0, 200.0], [2450.0, 210.0, 240.0, 180.0],
	[130.0, 1660.0, 280.0, 200.0], [2450.0, 1670.0, 240.0, 190.0],
	[260.0, 1240.0, 270.0, 130.0], [1230.0, 130.0, 340.0, 120.0],
	[2360.0, 900.0, 210.0, 230.0], [880.0, 1640.0, 210.0, 140.0],
	[1760.0, 1630.0, 290.0, 150.0], [420.0, 440.0, 230.0, 150.0],
	[1650.0, 950.0, 130.0, 90.0], [1150.0, 860.0, 150.0, 85.0],
	[720.0, 620.0, 140.0, 90.0],
]
const MUD_SPOTS: Array = [
	[1980.0, 790.0, 340.0, 220.0], [120.0, 1200.0, 160.0, 90.0],
	[900.0, 1130.0, 220.0, 110.0], [1330.0, 760.0, 130.0, 110.0],
	[1560.0, 480.0, 170.0, 110.0], [1080.0, 660.0, 140.0, 90.0],
	[860.0, 930.0, 150.0, 85.0], [2250.0, 1300.0, 220.0, 170.0],
	[420.0, 1500.0, 260.0, 170.0], [1700.0, 1050.0, 180.0, 100.0],
]
const MOSS_SPOTS: Array = [
	[1080.0, 660.0, 120.0, 70.0], [260.0, 1240.0, 120.0, 64.0],
	[880.0, 910.0, 120.0, 64.0], [1350.0, 430.0, 220.0, 50.0],
	[540.0, 730.0, 140.0, 60.0], [1020.0, 1350.0, 130.0, 52.0],
	[1560.0, 550.0, 130.0, 52.0], [2300.0, 585.0, 120.0, 46.0],
	[1740.0, 700.0, 70.0, 50.0], [2220.0, 830.0, 80.0, 50.0],
	[1150.0, 1100.0, 170.0, 90.0],
]
const STONE_SPOTS: Array = [
	[1150.0, 1120.0, 170.0, 96.0], [1350.0, 478.0, 250.0, 68.0],
	[880.0, 950.0, 118.0, 58.0], [1080.0, 690.0, 100.0, 54.0],
	[700.0, 1100.0, 120.0, 62.0], [1480.0, 980.0, 120.0, 56.0],
	[1900.0, 950.0, 100.0, 50.0],
]

# 晒谷场 / 祠堂前 / 庙前 / 井台 / 村口石板（圆心、半宽、半高）
const PLAZA_SPOTS: Array = [
	[1350.0, 482.0, 256.0, 76.0], [880.0, 948.0, 118.0, 58.0],
	[1080.0, 686.0, 100.0, 52.0], [716.0, 1108.0, 112.0, 56.0],
]

static var _tex_tiles: Texture2D = null
static var _tex_props: Texture2D = null
static var _tex_buildings: Texture2D = null
static var _loaded: bool = false


## 当前区域是否走 HD 像素静态层。
static func handles(area_id: String) -> bool:
	return HdPixel.is_enabled() and area_id == "area_01"


static func _load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res
	# headless 未导入时直接读 PNG（与旧 _load_textures 同一回退口径）
	if FileAccess.file_exists(path):
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(path)) == OK:
			return ImageTexture.create_from_image(img)
	return null


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	_tex_tiles = _load_texture(TILES_PATH)
	_tex_props = _load_texture(PROPS_PATH)
	_tex_buildings = _load_texture(BUILDINGS_PATH)


static func _hash(cx: int, cy: int) -> float:
	var n: int = (cx * 374761393 + cy * 668265263) & 0x7FFFFFFF
	n = (n ^ (n >> 13)) * 1274126177 & 0x7FFFFFFF
	return float((n ^ (n >> 16)) % 1000) / 1000.0


static func _draw_tile(ci: CanvasItem, slot: int, cell: Rect2) -> void:
	if _tex_tiles == null:
		return
	var src := Rect2((slot % 5) * 32, int(slot / 5) * 32, 32, 32)
	ci.draw_texture_rect_region(_tex_tiles, cell, src)


## 返回图块与地块边界的交集；防止非 32 对齐的矩形被整块图块撑大。
static func _clip_tile_rect(cell: Rect2, bounds: Rect2) -> Rect2:
	return cell.intersection(bounds)


static func _draw_tile_clipped(ci: CanvasItem, slot: int, cell: Rect2, bounds: Rect2) -> void:
	if _tex_tiles == null:
		return
	var dst := _clip_tile_rect(cell, bounds)
	if dst.size.x <= 0.0 or dst.size.y <= 0.0:
		return
	var src_pos := Vector2((slot % 5) * 32, int(slot / 5) * 32) + dst.position - cell.position
	ci.draw_texture_rect_region(_tex_tiles, dst, Rect2(src_pos, dst.size))


static func _stamp_ellipse(ci: CanvasItem, spot: Array, slot_a: int, slot_b: int) -> void:
	var cx: float = float(spot[0])
	var cy: float = float(spot[1])
	var rx: float = maxf(float(spot[2]), 1.0)
	var ry: float = maxf(float(spot[3]), 1.0)
	var x0: int = int(floor((cx - rx) / 32.0))
	var x1: int = int(floor((cx + rx) / 32.0))
	var y0: int = int(floor((cy - ry) / 32.0))
	var y1: int = int(floor((cy + ry) / 32.0))
	for cyi in range(y0, y1 + 1):
		for cxi in range(x0, x1 + 1):
			var cc := Vector2(cxi * 32 + 16.0, cyi * 32 + 16.0)
			var d: float = ((cc.x - cx) / rx) * ((cc.x - cx) / rx) + ((cc.y - cy) / ry) * ((cc.y - cy) / ry)
			if d <= 1.0:
				var slot: int = slot_b if _hash(cxi, cyi) > 0.5 else slot_a
				_draw_tile(ci, slot, Rect2(cxi * 32, cyi * 32, 32, 32))


static func _stamp_rect(ci: CanvasItem, rect: Rect2, slot_a: int, slot_b: int) -> void:
	var x0: int = int(floor(rect.position.x / 32.0))
	var x1: int = int(floor((rect.position.x + rect.size.x) / 32.0))
	var y0: int = int(floor(rect.position.y / 32.0))
	var y1: int = int(floor((rect.position.y + rect.size.y) / 32.0))
	for cyi in range(y0, y1 + 1):
		for cxi in range(x0, x1 + 1):
			var slot: int = slot_b if _hash(cxi, cyi) > 0.5 else slot_a
			var cell := Rect2(cxi * 32, cyi * 32, 32, 32)
			_draw_tile_clipped(ci, slot, cell, rect)


static func _paint_ground(ci: CanvasItem, w) -> void:
	var W: float = w.world_width
	var H: float = w.world_height
	# 基底泥土
	var cols: int = int(ceil(W / 32.0))
	var rows: int = int(ceil(H / 32.0))
	for cyi in range(rows):
		for cxi in range(cols):
			var slot: int = T_DIRT_B if _hash(cxi, cyi) > 0.5 else T_DIRT_A
			_draw_tile(ci, slot, Rect2(cxi * 32, cyi * 32, 32, 32))
	# 斑块覆盖：草 / 苔 / 泥 / 石
	for spot in GRASS_SPOTS:
		_stamp_ellipse(ci, spot, T_GRASS_A, T_GRASS_B)
	for spot in MOSS_SPOTS:
		_stamp_ellipse(ci, spot, T_MOSS_A, T_MOSS_B)
	for spot in MUD_SPOTS:
		_stamp_ellipse(ci, spot, T_MUD_A, T_MUD_B)
	for spot in STONE_SPOTS:
		_stamp_ellipse(ci, spot, T_STONE_A, T_STONE_B)


static func _paint_fields(ci: CanvasItem, w) -> void:
	for fi in range(w._fields.size()):
		var rect: Rect2 = w._fields[fi]
		_stamp_rect(ci, rect, T_FIELD_A, T_FIELD_B)
		# 田埂：沿四边压土垄块
		var x0: int = int(floor(rect.position.x / 32.0))
		var x1: int = int(floor((rect.position.x + rect.size.x) / 32.0))
		var y0: int = int(floor(rect.position.y / 32.0))
		var y1: int = int(floor((rect.position.y + rect.size.y) / 32.0))
		for cxi in range(x0, x1 + 1):
			_draw_tile_clipped(ci, T_RIDGE, Rect2(cxi * 32, y0 * 32, 32, 32), rect)
			_draw_tile_clipped(ci, T_RIDGE, Rect2(cxi * 32, y1 * 32, 32, 32), rect)
		for cyi in range(y0, y1 + 1):
			_draw_tile_clipped(ci, T_RIDGE, Rect2(x0 * 32, cyi * 32, 32, 32), rect)
			_draw_tile_clipped(ci, T_RIDGE, Rect2(x1 * 32, cyi * 32, 32, 32), rect)


static func _distance_to_segment(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var denom: float = ab.length_squared()
	if denom <= 0.0001:
		return point.distance_to(a)
	var t: float = clampf((point - a).dot(ab) / denom, 0.0, 1.0)
	return point.distance_to(a + ab * t)


static func _road_cell_covered(center: Vector2, a: Vector2, b: Vector2) -> bool:
	return _distance_to_segment(center, a, b) <= ROAD_HALF_WIDTH


static func _paint_roads(ci: CanvasItem, w) -> void:
	# 沿道路中心线扩展到多个相邻图块；按中心点到线段的距离裁出连续路面。
	var drawn_cells: Dictionary = {}
	for ri in range(w._roads.size()):
		var road: Array = w._roads[ri]
		if road.size() < 2:
			continue
		for i in range(road.size() - 1):
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			var x0: int = int(floor((minf(a.x, b.x) - ROAD_HALF_WIDTH - 16.0) / 32.0))
			var x1: int = int(floor((maxf(a.x, b.x) + ROAD_HALF_WIDTH + 16.0) / 32.0))
			var y0: int = int(floor((minf(a.y, b.y) - ROAD_HALF_WIDTH - 16.0) / 32.0))
			var y1: int = int(floor((maxf(a.y, b.y) + ROAD_HALF_WIDTH + 16.0) / 32.0))
			for cyi in range(y0, y1 + 1):
				for cxi in range(x0, x1 + 1):
					var cell_id := Vector2i(cxi, cyi)
					if drawn_cells.has(cell_id):
						continue
					var cell := Rect2(cxi * 32, cyi * 32, 32, 32)
					if not _road_cell_covered(cell.get_center(), a, b):
						continue
					drawn_cells[cell_id] = true
					var slot: int = T_MUD_B if _hash(cxi, cyi) > 0.5 else T_MUD_A
					_draw_tile(ci, slot, cell)


static func _paint_yard_plazas(ci: CanvasItem, w) -> void:
	# 晒谷场
	_stamp_ellipse(ci, [1150.0, 1120.0, 156.0, 92.0], T_STONE_A, T_STONE_B)
	for spot in PLAZA_SPOTS:
		_stamp_ellipse(ci, spot, T_STONE_A, T_STONE_B)


static func _paint_pool(ci: CanvasItem, w) -> void:
	var c: Vector2 = w._pool_center
	var rx: float = w._water_radii.x
	var ry: float = w._water_radii.y
	# 外圈湿泥
	_stamp_ellipse(ci, [c.x, c.y, rx + 40.0, ry + 30.0], T_MUD_A, T_MUD_B)
	# 池底水洼（水体主体由 PoolWater shader 表现）
	_stamp_ellipse(ci, [c.x, c.y, rx, ry], T_PUDDLE, T_PUDDLE)


static func _draw_sprite_at(ci: CanvasItem, tex: Texture2D, rect: Rect2, foot: Vector2) -> void:
	if tex == null:
		return
	var dst := Rect2(foot.x - rect.size.x / 2.0, foot.y - rect.size.y, rect.size.x, rect.size.y)
	ci.draw_texture_rect_region(tex, dst, rect)


static func _paint_buildings(ci: CanvasItem, w) -> void:
	if _tex_buildings == null:
		return
	# 祠堂
	_draw_sprite_at(ci, _tex_buildings, BUILDING_RECT["hall"], w._hall_pos)
	# 四栋旧屋（变体按序号循环）
	var house_keys: Array = ["house_a", "house_b", "house_c", "house_d"]
	for i in range(w._houses.size()):
		var h: Dictionary = w._houses[i]
		var key: String = str(house_keys[i % 4])
		_draw_sprite_at(ci, _tex_buildings, BUILDING_RECT[key], h["pos"])
	# 土地庙 / 枯井（干裂无水）/ 老井（有水辘轳）/ 老槐树
	_draw_sprite_at(ci, _tex_buildings, BUILDING_RECT["shrine"], w._shrine_pos)
	P.well_dry(ci, w._well_pos)
	_draw_sprite_at(ci, _tex_buildings, BUILDING_RECT["well"], w._old_well_pos)
	_draw_sprite_at(ci, _tex_buildings, BUILDING_RECT["tree"], w._tree_pos)


static func _paint_props(ci: CanvasItem, w) -> void:
	# 图集内的道具走贴图；祠堂三件事 / 封坛台等新造型走程序化 P 绘制。
	var programmatic: Dictionary = {
		"altar_table": P.altar_table,
		"oil_lamp": P.oil_lamp,
		"paper_figure": P.paper_figure,
		"seal_altar": P.seal_altar,
	}
	for i in range(w._props_static.size()):
		var prop: Dictionary = w._props_static[i]
		var kind: String = str(prop.get("kind", ""))
		if PROP_RECT.has(kind) and _tex_props != null:
			_draw_sprite_at(ci, _tex_props, PROP_RECT[kind], prop["pos"])
		elif programmatic.has(kind):
			programmatic[kind].call(ci, prop["pos"], float(prop.get("s", 1.0)))


static func _paint_details(ci: CanvasItem, w) -> void:
	# 草簇 / 石子 / 落叶：1 像素级标记，落在整数网格上，不做柔边渐变。
	var grass_col := Color(0.24, 0.38, 0.29, 1.0)
	var pebble_col := Color(0.36, 0.41, 0.41, 1.0)
	var leaf_cols: Array = [
		Color(0.30, 0.38, 0.25, 1.0), Color(0.42, 0.35, 0.19, 1.0), Color(0.34, 0.19, 0.16, 1.0),
	]
	for g in w._grass:
		var p: Vector2 = g["pos"]
		ci.draw_rect(Rect2(p.x - 1.0, p.y - 4.0, 1.0, 4.0), grass_col)
		ci.draw_rect(Rect2(p.x + 1.0, p.y - 3.0, 1.0, 3.0), grass_col)
	for pb in w._pebbles:
		var p: Vector2 = pb["pos"]
		ci.draw_rect(Rect2(p.x - 1.0, p.y - 1.0, 2.0, 2.0), pebble_col)
	for lf in w._leaves:
		var p: Vector2 = lf["pos"]
		var tone: int = int(lf.get("tone", 0)) % leaf_cols.size()
		ci.draw_rect(Rect2(p.x - 1.0, p.y - 1.0, 2.0, 2.0), leaf_cols[tone])


## 静态层入口（由 world_area._paint_static_layer 转发）。
static func paint_static(ci: CanvasItem, w) -> void:
	_ensure()
	_paint_ground(ci, w)
	_paint_fields(ci, w)
	_paint_roads(ci, w)
	_paint_yard_plazas(ci, w)
	_paint_pool(ci, w)
	_paint_buildings(ci, w)
	_paint_props(ci, w)
	_paint_details(ci, w)
