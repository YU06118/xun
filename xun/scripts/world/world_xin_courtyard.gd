## 无月天井院子程序化绘制（第五章隐藏支线「鑫」）
## 口径依据：《醺·第五章无月天井与隐藏Boss「鑫」设定稿》方案 A。
## 天方地圆天坑、竹林院子、枯坟 / 坑 / 棺材、半圆形地底庙与庙内陈设、四角四象符位。
## 首版为程序化占位美术：复用矿区 / 酒窖配色与水墨木器石器风格，未挂独立贴图素材。
## 位置排布为占位布局，待 M5 场景落地替换；控制器只画静态陈设，动画（纸扇自转 / 长明灯焰）留占位。

extends Node2D
class_name WorldXinCourtyard

const PaintUtil = preload("res://scripts/world/world_paint_util.gd")

var world: Node = null
var _w: float = 2600.0
var _h: float = 1800.0
var _bg: Color = Color("#0D0F14")
var _ground: Color = Color("#26302A")
var _accent: Color = Color("#C9B79C")

## 四角四象符位世界坐标（与 Boss 战 PLATFORM_RECTS 同方位，比例不同）。
const TALISMAN_POS: Array = [
	Vector2(260.0, 320.0),
	Vector2(2340.0, 320.0),
	Vector2(260.0, 1480.0),
	Vector2(2340.0, 1480.0),
]


func setup(world_node: Node) -> void:
	world = world_node
	if world == null:
		return
	_w = _num(world.get("world_width"), _w)
	_h = _num(world.get("world_height"), _h)
	_bg = world.get("_bg_color") as Color if world.get("_bg_color") != null else _bg
	_ground = world.get("_ground_color") as Color if world.get("_ground_color") != null else _ground
	_accent = world.get("_accent_color") as Color if world.get("_accent_color") != null else _accent
	queue_redraw()


func _num(v: Variant, fallback: float) -> float:
	if v == null or str(v).strip_edges() == "":
		return fallback
	return float(v)


func _draw() -> void:
	_draw_sky_opening()
	_draw_bamboo()
	_draw_grave()
	_draw_pit()
	_draw_coffin()
	_draw_temple()
	_draw_talismans()


## 顶上一方漏天：方形天坑口 + 夜空星点（天方地圆之「天方」）。
func _draw_sky_opening() -> void:
	var mouth := Rect2(_w * 0.32, 0.0, _w * 0.36, 240.0)
	draw_rect(mouth, Color(0.03, 0.04, 0.07, 0.95))
	# 坑口石沿
	draw_rect(Rect2(mouth.position.x - 14.0, mouth.end.y - 18.0, mouth.size.x + 28.0, 18.0), _ground.darkened(0.15))
	# 星点（固定伪随机，避免每帧抖动）
	for i in range(26):
		var sx: float = PaintUtil.h01(i, 11) * mouth.size.x + mouth.position.x
		var sy: float = PaintUtil.h01(i, 23) * (mouth.size.y - 30.0) + 12.0
		var c := Color(0.8, 0.85, 0.9, 0.55)
		draw_circle(Vector2(sx, sy), 1.6, c)


## 院落四周竹林（竿 + 节 + 几片叶），左右两排与顶部一排。
func _draw_bamboo() -> void:
	var stalk_col := Color("#3A5A44")
	var leaf_col := Color("#4E7A5C")
	var rows: Array = [
		Rect2(40.0, 260.0, 120.0, _h - 320.0),
		Rect2(_w - 160.0, 260.0, 120.0, _h - 320.0),
		Rect2(200.0, 40.0, _w - 400.0, 120.0),
	]
	for r_i in range(rows.size()):
		var r: Rect2 = rows[r_i]
		var count := 7
		for i in range(count):
			var t: float = float(i) / float(count - 1)
			var bx: float = r.position.x + t * r.size.x
			var by: float = r.position.y + PaintUtil.h01(i, r_i * 31) * r.size.y
			var bh: float = 150.0 + PaintUtil.hs(i, r_i * 7) * 70.0
			draw_line(Vector2(bx, by), Vector2(bx, by - bh), stalk_col, 7.0)
			# 竹节
			for k in range(1, 4):
				var ny: float = by - bh * float(k) / 4.0
				draw_line(Vector2(bx - 5.0, ny), Vector2(bx + 5.0, ny), stalk_col.lightened(0.1), 2.0)
			# 叶
			var leaf := PackedVector2Array([
				Vector2(bx, by - bh * 0.7), Vector2(bx + 26.0, by - bh * 0.82),
				Vector2(bx + 18.0, by - bh * 0.6),
			])
			PaintUtil.fill_poly(self, leaf, leaf_col)


## 枯坟：院子中间偏右；土丘 + 无字碑。
func _draw_grave() -> void:
	var grave := Vector2(_w * 0.62, _h * 0.55)
	PaintUtil.fill_ellipse(self, grave, 150.0, 58.0, _ground.darkened(0.1))
	# 墓碑
	var slab := Rect2(grave.x - 16.0, grave.y - 120.0, 32.0, 96.0)
	draw_rect(slab, _ground.lightened(0.12))
	draw_rect(Rect2(slab.position.x - 4.0, slab.position.y - 8.0, slab.size.x + 8.0, 12.0), _ground.lightened(0.16))


## 坑：坟前暗色椭圆洼地。
func _draw_pit() -> void:
	var pit := Vector2(_w * 0.60, _h * 0.68)
	PaintUtil.fill_ellipse(self, pit, 92.0, 34.0, Color("#101410"))
	PaintUtil.stroke(self, pit + Vector2(-92.0, 0.0), pit + Vector2(92.0, 0.0), Color("#1C241C"), 3.0)


## 棺材：坟侧长条棺木（占位简笔）。
func _draw_coffin() -> void:
	var coffin := Vector2(_w * 0.74, _h * 0.57)
	var body := Rect2(coffin.x - 110.0, coffin.y - 34.0, 220.0, 68.0)
	draw_rect(body, Color("#3E2E22"))
	draw_rect(Rect2(body.position.x, body.position.y, body.size.x, 12.0), Color("#4E3A2A"))
	# 两端收窄
	var left := PackedVector2Array([Vector2(body.position.x, body.position.y), Vector2(body.position.x - 18.0, body.position.y + 16.0), Vector2(body.position.x - 18.0, body.end.y - 16.0), Vector2(body.position.x, body.end.y)])
	var right := PackedVector2Array([Vector2(body.end.x, body.position.y), Vector2(body.end.x + 18.0, body.position.y + 16.0), Vector2(body.end.x + 18.0, body.end.y - 16.0), Vector2(body.end.x, body.end.y)])
	PaintUtil.fill_poly(self, left, Color("#35261B"))
	PaintUtil.fill_poly(self, right, Color("#35261B"))


## 半圆形地底庙：棺材左方；拱门面阔、门洞、两盏长明灯、自转纸扇（静态占位）。
func _draw_temple() -> void:
	var temple := Vector2(_w * 0.36, _h * 0.52)
	var tw: float = 420.0
	var th: float = 300.0
	# 半圆拱顶
	var arch := PackedVector2Array()
	for i in range(17):
		var a: float = PI - float(i) / 16.0 * PI
		arch.append(Vector2(temple.x + cos(a) * tw * 0.5, temple.y + sin(a) * th * 0.55))
	arch.append(Vector2(temple.x + tw * 0.5, temple.y + th * 0.55))
	arch.append(Vector2(temple.x - tw * 0.5, temple.y + th * 0.55))
	PaintUtil.fill_poly(self, arch, _ground.darkened(0.05))
	# 门洞
	var door := Rect2(temple.x - 56.0, temple.y - 40.0, 112.0, th * 0.55)
	draw_rect(door, Color("#0B0D0A"))
	# 长明灯（左右）
	for side in [-1.0, 1.0]:
		var lamp := Vector2(temple.x + side * 128.0, temple.y + 10.0)
		draw_line(lamp + Vector2(0.0, -34.0), lamp + Vector2(0.0, 26.0), Color("#6B5A3A"), 5.0)
		draw_circle(lamp, 12.0, Color(0.95, 0.78, 0.4, 0.9))
	# 自转纸扇（占位：扇面 + 辐条，不转）
	var fan := Vector2(temple.x, temple.y - 20.0)
	draw_circle(fan, 26.0, Color("#E8DCC0"))
	for k in range(6):
		var ang: float = k * PI / 3.0
		PaintUtil.stroke(self, fan, fan + Vector2(cos(ang), sin(ang)) * 26.0, Color("#B8A888"), 2.0)


## 四角四象符位：固定四角，不随机；黄符叠层在战斗层表现，院子只立符位。
func _draw_talismans() -> void:
	for pos in TALISMAN_POS:
		# 符石基座
		PaintUtil.fill_ellipse(self, pos, 34.0, 14.0, _ground.lightened(0.1))
		# 符纸
		var paper := Rect2(pos.x - 12.0, pos.y - 56.0, 24.0, 44.0)
		draw_rect(paper, Color("#EDE3C8"))
		draw_line(paper.position + Vector2(6.0, 10.0), paper.position + Vector2(18.0, 10.0), _accent.darkened(0.2), 2.0)
		draw_line(paper.position + Vector2(6.0, 22.0), paper.position + Vector2(18.0, 22.0), _accent.darkened(0.2), 2.0)
		draw_line(paper.position + Vector2(6.0, 34.0), paper.position + Vector2(14.0, 34.0), _accent.darkened(0.2), 2.0)


## 供测试 / 外部读取符位坐标。
func talisman_positions() -> Array:
	return TALISMAN_POS.duplicate(true)
