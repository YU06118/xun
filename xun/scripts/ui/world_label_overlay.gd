class_name WorldLabelOverlay
extends CanvasLayer
## 大世界高清文字层：在 1920×1080 屏幕空间绘制 NPC / 纸条 / 遭遇点名牌。
## 世界相机 zoom=3 时，世界空间字体纹理会按 3 倍最近邻放大而发糊；
## 本层用 viewport canvas_transform 把世界坐标换算到屏幕坐标，文字按逻辑分辨率 1:1 绘制，
## 字体大小不再乘以相机缩放，位置仍与场景物件逐帧对齐。layer=3（世界之上、氛围(4)/HUD(5) 之下）。
## 逻辑与数据仍在 WorldArea.get_screen_labels()，本层只负责画。

var world: Node = null
var _canvas: LabelCanvas = null


class LabelCanvas extends Control:
	var world: Node = null

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		# 屏幕空间 1:1 绘制时用线性过滤，避免系统楷体边缘出现锯齿/像素块。
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		set_process(true)

	func _process(_delta: float) -> void:
		if world == null or not is_instance_valid(world):
			visible = false
			return
		var shown: bool = bool(world.get("visible")) and bool(world.get("_world_active"))
		if visible != shown:
			visible = shown
		if shown:
			queue_redraw()

	func _draw() -> void:
		if world == null or not is_instance_valid(world) or not visible:
			return
		var font: Font = world.get("_font") as Font
		if font == null:
			font = ThemeDB.fallback_font
		var xf: Transform2D = get_viewport().get_canvas_transform()
		var vp: Vector2 = get_viewport_rect().size
		var labels: Array = world.call("get_screen_labels")
		for entry in labels:
			if not (entry is Dictionary):
				continue
			_draw_label(font, xf, vp, entry)

	func _draw_label(font: Font, xf: Transform2D, vp: Vector2, entry: Dictionary) -> void:
		var text: String = str(entry.get("text", "")).strip_edges()
		if text == "":
			return
		var wp: Vector2 = entry.get("world_pos", Vector2.ZERO)
		var sp: Vector2 = xf * wp
		var fsize: int = int(entry.get("size", 28))
		var col: Color = entry.get("color", Color(0.93, 0.9, 0.82, 1.0))
		# 粗略视口裁剪，减少不可见名牌的绘制开销。
		if sp.x < -260.0 or sp.x > vp.x + 260.0 or sp.y < -120.0 or sp.y > vp.y + 120.0:
			return
		var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var pad_x: float = 13.0
		var pad_y: float = 5.0
		var plate_w: float = maxf(tw + pad_x * 2.0, 52.0)
		var plate_h: float = float(fsize) + pad_y * 2.0
		var plate := Rect2(
			roundf(sp.x - plate_w * 0.5),
			roundf(sp.y - plate_h * 0.5),
			roundf(plate_w),
			roundf(plate_h)
		)
		# 漆器底 + 金线双框，和 HUD/系统面板保持同一套视觉语言。
		draw_rect(plate.grow(2.0), Color(0.0, 0.0, 0.0, 0.42))
		draw_rect(plate, Color(0.045, 0.055, 0.06, 0.90))
		draw_rect(Rect2(plate.position + Vector2(0.0, 0.0), Vector2(plate.size.x, 2.0)), Color(1.0, 0.94, 0.8, 0.10))
		draw_rect(plate, Color(0.69, 0.55, 0.34, 0.78), false, 1.5)
		draw_rect(plate.grow(-3.0), Color(1.0, 0.93, 0.78, 0.10), false, 1.0)
		# 左右小菱形装饰，收束名牌两端。
		for s in [-1.0, 1.0]:
			var dx: float = plate.position.x + (plate.size.x if s > 0.0 else 0.0)
			var cy: float = plate.position.y + plate.size.y * 0.5
			var dia := PackedVector2Array([Vector2(dx, cy - 3.2), Vector2(dx + 3.2, cy), Vector2(dx, cy + 3.2), Vector2(dx - 3.2, cy)])
			draw_colored_polygon(dia, Color(0.78, 0.62, 0.38, 0.9))
		var baseline := Vector2(roundf(sp.x - tw * 0.5), roundf(sp.y + float(fsize) * 0.36))
		draw_string_outline(font, baseline + Vector2(1.2, 1.8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 3, Color(0.0, 0.0, 0.0, 0.62))
		draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 3, Color(0.025, 0.03, 0.032, 0.94))
		draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


func _init() -> void:
	layer = 3


func _ready() -> void:
	layer = 3
	_canvas = LabelCanvas.new()
	_canvas.name = "LabelCanvas"
	_canvas.world = world
	add_child(_canvas)