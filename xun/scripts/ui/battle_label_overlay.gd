class_name BattleLabelOverlay
extends CanvasLayer
## 战斗高清文字层：敌人名牌、Boss 血量数字、伤害飘字在屏幕空间 1:1 绘制。
## 战斗相机 zoom=2.2 时，原世界空间文字会被最近邻放大发糊；本层通过
## viewport canvas_transform 把世界坐标映射到屏幕坐标，再用系统楷体/行楷按逻辑像素绘制。
## layer=5：位于氛围层(4)之上、HUD(5) 之后加入，故被 HUD 覆盖而不遮挡 HUD。
## 血条/预警圈等图形仍由 BattleEnemy 在世界空间绘制，保证与角色贴合。

var mgr: Node = null
var _canvas: LabelCanvas = null


class LabelCanvas extends Control:
	var mgr: Node = null

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		set_process(true)

	func _process(_delta: float) -> void:
		var shown: bool = mgr != null and is_instance_valid(mgr) and bool(mgr.get("_active")) and bool(mgr.get("visible"))
		if visible != shown:
			visible = shown
		if shown:
			queue_redraw()

	func _draw() -> void:
		if mgr == null or not is_instance_valid(mgr) or not visible:
			return
		var body_font: Font = mgr.get("_body_font") as Font
		if body_font == null:
			body_font = ThemeDB.fallback_font
		var title_font: Font = mgr.get("_title_font") as Font
		if title_font == null:
			title_font = body_font
		var xf: Transform2D = get_viewport().get_canvas_transform()
		var vp: Vector2 = get_viewport_rect().size
		var enemies: Array = mgr.get("_enemies")
		for e in enemies:
			if e == null or not is_instance_valid(e) or bool(e.get("dead")) or not bool(e.get("active")):
				continue
			_draw_enemy_plate(e, xf, vp, body_font, title_font)
		_draw_float_texts(xf, vp, body_font, title_font)

	func _draw_enemy_plate(e: Node, xf: Transform2D, vp: Vector2, body_font: Font, title_font: Font) -> void:
		if not e.has_method("get_plate_layout"):
			return
		var layout: Dictionary = e.call("get_plate_layout")
		if layout.is_empty():
			return
		var is_boss: bool = bool(layout.get("is_boss", false))
		var kind: String = str(layout.get("kind", "normal"))
		var font: Font = title_font if is_boss else body_font
		var title: String = str(layout.get("title", ""))
		var name_anchor: Vector2 = layout.get("name_anchor", Vector2.ZERO)
		var screen_base: Vector2 = xf * (e as Node2D).to_global(name_anchor)
		var fsize: int = 32 if is_boss else (26 if kind == "elite" else 24)
		# 受击瞬间隐去名字（同旧世界空间版本：避免与伤害飘字叠在一起），血条与 Boss 血量数字仍显示
		var hit_flash: float = float(e.get("_hit_flash"))
		# 与旧世界空间字号等价：11/14 世界像素 × 相机 2.2 ≈ 24/31 屏幕像素。
		var text_w: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		if hit_flash <= 0.0 and screen_base.x > -text_w and screen_base.x < vp.x + text_w and screen_base.y > -60.0 and screen_base.y < vp.y + 80.0:
			var name_col: Color = layout.get("name_color", Color("#E8E4D8"))
			var pos2 := Vector2(roundf(screen_base.x - text_w * 0.5), roundf(screen_base.y))
			draw_string_outline(font, pos2 + Vector2(1.6, 2.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 4, Color(0.0, 0.0, 0.0, 0.5))
			draw_string_outline(font, pos2, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 6 if is_boss else 4, Color(0.04, 0.04, 0.05, 0.95))
			draw_string(font, pos2, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, name_col)
			if is_boss:
				_draw_boss_title_ornament(font, screen_base, text_w, fsize)
		# Boss 血量数字：贴着血条左侧右对齐；贴到屏幕左缘时钳制，避免出屏裁切。
		if is_boss and bool(layout.get("show_bar", false)):
			var bar_pos: Vector2 = layout.get("bar_pos", Vector2.ZERO)
			var bar_size: Vector2 = layout.get("bar_size", Vector2(150.0, 10.0))
			var p_tl: Vector2 = xf * (e as Node2D).to_global(bar_pos)
			var p_br: Vector2 = xf * (e as Node2D).to_global(bar_pos + bar_size)
			if p_br.x > 0.0 and p_tl.x < vp.x and p_br.y > 0.0 and p_tl.y < vp.y:
				var hp_txt: String = "%d / %d" % [int(e.get("hp")), int(e.get("max_hp"))]
				var hfs: int = 20
				var hw: float = body_font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs).x
				var hx: float = roundf(clampf(p_tl.x - hw - 10.0, 8.0, maxf(8.0, vp.x - hw - 8.0)))
				var hy: float = roundf(p_br.y - 3.0)
				draw_string_outline(body_font, Vector2(hx + 1.2, hy + 1.4), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, 3, Color(0.0, 0.0, 0.0, 0.5))
				draw_string_outline(body_font, Vector2(hx, hy), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, 4, Color(0.03, 0.03, 0.03, 0.94))
				draw_string(body_font, Vector2(hx, hy), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, Color("#E8D9B8"))

	func _draw_boss_title_ornament(font: Font, baseline_center: Vector2, text_w: float, fsize: int) -> void:
		var mid_y: float = roundf(baseline_center.y - float(fsize) * 0.34)
		for s in [-1.0, 1.0]:
			var dx: float = baseline_center.x + s * (text_w * 0.5 + 16.0)
			draw_line(Vector2(dx, mid_y), Vector2(dx + s * 22.0, mid_y), Color(0.69, 0.55, 0.34, 0.85), 2.0, true)
			var dia := Vector2(dx, mid_y)
			draw_colored_polygon(PackedVector2Array([dia + Vector2(0.0, -4.4), dia + Vector2(4.4, 0.0), dia + Vector2(0.0, 4.4), dia + Vector2(-4.4, 0.0)]), Color("#B08D57"))
			draw_colored_polygon(PackedVector2Array([dia + Vector2(0.0, -2.0), dia + Vector2(2.0, 0.0), dia + Vector2(0.0, 2.0), dia + Vector2(-2.0, 0.0)]), Color("#8C2F32"))

	func _draw_float_texts(xf: Transform2D, vp: Vector2, body_font: Font, title_font: Font) -> void:
		var items: Array = mgr.get("_fx")
		for item in items:
			if not (item is Dictionary):
				continue
			var age: float = float(item.get("age", 0.0))
			var dur: float = maxf(0.001, float(item.get("duration", 0.8)))
			var t: float = clampf(age / dur, 0.0, 1.0)
			var wp: Vector2 = item.get("pos", Vector2.ZERO) + (item.get("drift", Vector2.ZERO) as Vector2) * (1.0 - pow(1.0 - t, 2.4))
			var sp: Vector2 = xf * wp
			if sp.x < -160.0 or sp.x > vp.x + 160.0 or sp.y < -80.0 or sp.y > vp.y + 120.0:
				continue
			var col: Color = item.get("color", Color("#F4EFE2"))
			var alpha: float = 1.0 if t < 0.62 else clampf(1.0 - (t - 0.62) / 0.38, 0.0, 1.0)
			var big: bool = bool(item.get("big", false))
			var txt: String = str(item.get("text", ""))
			var font: Font = title_font if big else body_font
			var fs: int = maxi(20, int(round(float(int(item.get("size", 14))) * 2.2)))
			var pop: float = 1.0
			if age < 0.14:
				pop = 1.0 + (0.24 if big else 0.14) * (1.0 - age / 0.14)
			var draw_fs: int = maxi(16, int(round(float(fs) * pop)))
			var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_fs).x
			var pos2 := Vector2(roundf(sp.x - tw * 0.5), roundf(sp.y))
			draw_string_outline(font, pos2 + Vector2(1.4, 1.8), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_fs, 2, Color(0.0, 0.0, 0.0, 0.5 * alpha))
			# 数字笔画细，描边收窄到 3（大字 4），避免粗描边把 1/4/6 这类字形糊成一团。
			draw_string_outline(font, pos2, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_fs, 4 if big else 3, Color(0.04, 0.035, 0.035, 0.96 * alpha))
			draw_string(font, pos2, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_fs, Color(col.r, col.g, col.b, alpha))
			if big and alpha > 0.2:
				draw_line(Vector2(sp.x - tw * 0.42, sp.y + 5.0), Vector2(sp.x + tw * 0.42, sp.y + 5.0), Color(col.r, col.g, col.b, 0.35 * alpha), 2.2, true)


func _init() -> void:
	layer = 5


func _ready() -> void:
	layer = 5
	_canvas = LabelCanvas.new()
	_canvas.name = "LabelCanvas"
	_canvas.mgr = mgr
	add_child(_canvas)