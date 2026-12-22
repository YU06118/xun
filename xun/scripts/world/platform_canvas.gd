extends Node2D
## 《醺》2.5D 高度分层（B 方案）大世界平台白盒画布。
## 独立于 world_scene_painter / world_props_painter：先用半透明色块 + 轮廓绘制平台顶面、
## 侧面厚度与护栏线，验证高度与跳跃手感；白盒稳定后再并入场景绘制器。
## 坐标约定与 HeightRules 一致：rect 为地面平面占位，顶面按 height（layer * 56）上移。
## 实体排序仍按地面 y 进行（见 world_area 实体层），本画布只负责平台自身按地面 y 先后绘制。

const Rules := preload("res://scripts/systems/height_rules.gd")
const HdPixel := preload("res://scripts/systems/hd_pixel.gd")

# 层 1 / 层 2 的顶面填充、轮廓与侧面配色（色相 / 亮度可区分两层）。
const _TOP_COLORS: Dictionary = {
	1: Color(0.55, 0.48, 0.30, 0.34),
	2: Color(0.42, 0.52, 0.62, 0.34),
}
const _OUTLINE_COLORS: Dictionary = {
	1: Color(0.86, 0.74, 0.46, 0.90),
	2: Color(0.62, 0.78, 0.92, 0.90),
}
const _SIDE_COLORS: Dictionary = {
	1: Color(0.30, 0.26, 0.16, 0.85),
	2: Color(0.22, 0.28, 0.34, 0.85),
}

var _platforms: Array = []

## FB-014：白盒调试绘制开关。正式美术未接入前默认关（不画色块）；
## 平台高度数据 / 碰撞 / 2.5D 分层逻辑不受影响。排查高度与手感时由 world_area 置 true。
@export var debug_draw_boxes: bool = false


## 注入当前区域平台表（标准化字典数组）；切换区域时调用并触发重绘。
func set_platforms(platforms: Array) -> void:
	_platforms = platforms.duplicate(true)
	queue_redraw()


## FB-014：调试开关入口（headless / 现场排查时开启白盒绘制）。
func set_debug_draw(enabled: bool) -> void:
	debug_draw_boxes = enabled
	queue_redraw()


func get_platforms() -> Array:
	return _platforms.duplicate(true)


func _draw() -> void:
	# FB-014：默认隐藏白盒；调试开关打开后才绘制色块。
	# P0 高清像素：正式画面一律不画白盒（即使调试开关打开），保留节点与平台数据接口。
	if not HdPixel.should_draw_whitebox(debug_draw_boxes):
		return
	if _platforms.is_empty():
		return
	# 按地面 y（rect.end.y）升序绘制，与实体层“先按地面 y 排序”的规则保持一致。
	var sorted: Array = _platforms.duplicate(true)
	sorted.sort_custom(func(a: Variant, b: Variant) -> bool:
		var pa: Dictionary = Rules.normalize_platform(a)
		var pb: Dictionary = Rules.normalize_platform(b)
		if pa.is_empty() or pb.is_empty():
			return false
		return float((pa["rect"] as Rect2).end.y) < float((pb["rect"] as Rect2).end.y)
	)
	for raw in sorted:
		_draw_platform(raw)


func _draw_platform(raw: Variant) -> void:
	var plat: Dictionary = Rules.normalize_platform(raw)
	if plat.is_empty():
		return
	var rect: Rect2 = plat["rect"]
	var h: float = float(plat["height"])
	var layer: int = int(plat["layer"])
	if layer <= 0:
		return
	var top_rect := Rect2(rect.position - Vector2(0.0, h), rect.size)
	# 侧面：顶面前沿到地面前沿之间的竖向厚度带（俯视角下可见的正面）。
	var side_rect := Rect2(rect.position.x, rect.end.y - h, rect.size.x, h)
	var top_fill: Color = _TOP_COLORS.get(layer, _TOP_COLORS[1])
	var outline: Color = _OUTLINE_COLORS.get(layer, _OUTLINE_COLORS[1])
	var side_color: Color = _SIDE_COLORS.get(layer, _SIDE_COLORS[1])

	draw_rect(side_rect, side_color, true)
	draw_rect(top_rect, top_fill, true)
	draw_rect(top_rect, outline, false, 2.0)
	# 护栏线：顶面上沿（后缘）一条亮色细线。
	draw_line(top_rect.position, Vector2(top_rect.end.x, top_rect.position.y), outline, 1.5)
