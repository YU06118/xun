class_name MainMenu
extends CanvasLayer
## 主菜单（契约 4.4.5）：标题《醺》、副标题、按钮「新的微醺 / 继续 / 退出」。
## 信号：start_requested、continue_requested、quit_requested；方法：is_open()、open()、close()。
## 背景程序绘制：墨色底 + 月影晕 + 酒壶倒影。不依赖任何外部素材或场景。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

signal start_requested
signal continue_requested
signal quit_requested

var _built: bool = false
var _signals_connected: bool = false
var _root: Control
var _bg: MenuBackdrop
var _continue_btn: Button
var _start_btn: Button
var _quit_btn: Button
var _hint_label: Label
var _anim_time: float = 0.0


## 程序绘制背景：墨色渐变、冷月与月晕、远处山影、酒壶与倒影、酒气。
class MenuBackdrop extends Control:
	var time: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		# 墨色底
		draw_rect(Rect2(0.0, 0.0, w, h), Color("#101112"))
		# 底色竖向层次（冷青灰向墨黑过渡）
		var bands: int = 18
		for i in range(bands):
			var t: float = float(i) / float(bands)
			var c := Color("#1c2527").lerp(Color("#0b0c0c"), t)
			draw_rect(Rect2(0.0, h * 0.32 * t, w, h * 0.32 / float(bands) + 1.0), c)
		# 底部的酒色地面反光
		draw_rect(Rect2(0.0, h * 0.72, w, h * 0.28), Color(0.10, 0.075, 0.07, 0.9))
		for i in range(10):
			var t2: float = float(i) / 10.0
			draw_rect(Rect2(0.0, h * 0.72 + h * 0.28 * t2, w, h * 0.28 / 10.0 + 1.0), Color(0.18, 0.10, 0.10, 0.10 * (1.0 - t2)))
		# 远山剪影
		# 用逐列竖条画山脊，避免多边形三角化在窄窗口下失败
		var steps: int = 64
		for i in range(steps):
			var t_a: float = float(i) / float(steps)
			var t_b: float = float(i + 1) / float(steps)
			var xa: float = w * t_a
			var xb: float = w * t_b + 1.0
			var ya: float = h * 0.655 - h * 0.065 * (0.6 + 0.4 * sin(t_a * 9.0 + 0.6)) - h * 0.025 * sin(t_a * 23.0)
			draw_rect(Rect2(xa, clampf(ya, h * 0.5, h * 0.70), xb - xa, h * 0.40), Color(0.07, 0.10, 0.11, 0.95))
		for i in range(steps):
			var t_a2: float = 0.40 + 0.60 * float(i) / float(steps)
			var t_b2: float = 0.40 + 0.60 * float(i + 1) / float(steps)
			var xa2: float = w * t_a2
			var xb2: float = w * t_b2 + 1.0
			var ya2: float = h * 0.69 - h * 0.055 * (0.6 + 0.4 * sin(t_a2 * 13.0 + 1.1)) - h * 0.02 * sin(t_a2 * 31.0)
			draw_rect(Rect2(xa2, clampf(ya2, h * 0.58, h * 0.73), xb2 - xa2, h * 0.35), Color(0.055, 0.075, 0.085, 0.98))
		# 左侧冷月 + 月晕
		var moon_pos := Vector2(w * 0.24, h * 0.30)
		var moon_r: float = minf(w, h) * 0.105
		for i in range(7):
			var t3: float = float(i) / 7.0
			draw_circle(moon_pos, moon_r * (2.6 - 1.6 * t3), Color(0.72, 0.78, 0.78, 0.030 + 0.035 * t3))
		draw_circle(moon_pos, moon_r, Color("#d9d6c8"))
		draw_circle(moon_pos + Vector2(moon_r * 0.32, -moon_r * 0.18), moon_r * 0.92, Color("#101112"))
		# 酒壶 + 水面倒影（右侧）
		var pot_pos := Vector2(w * 0.70, h * 0.585)
		_draw_pot(pot_pos, minf(w, h) * 0.17)
		_draw_pot(Vector2(pot_pos.x, h * 0.855), minf(w, h) * 0.17, 0.16)
		# 倒影水波
		for i in range(7):
			var yy: float = h * 0.79 + float(i) * h * 0.028
			var alpha: float = 0.16 * (1.0 - float(i) / 7.0)
			var offset: float = sin(time * 0.9 + float(i) * 1.3) * w * 0.012
			draw_line(Vector2(w * 0.56 + offset, yy), Vector2(w * 0.84 + offset, yy), Color(0.72, 0.62, 0.45, alpha), 2.0)
		# 漂浮酒气微粒
		for i in range(14):
			var seed_f: float = float(i) * 1.7
			var px: float = w * (0.50 + 0.04 * sin(seed_f * 3.1))
			var py: float = h * 0.52 - fmod(time * (9.0 + float(i % 4) * 3.0) + seed_f * 30.0, h * 0.34)
			var pr: float = 1.5 + float(i % 3) * 1.2
			draw_circle(Vector2(px + sin(time * 0.7 + seed_f) * 18.0, py), pr, Color(0.70, 0.55, 0.34, 0.10))
	## 画一只酒壶：壶身两段圆 + 壶嘴 + 壶把 + 壶盖。
	func _draw_pot(pos: Vector2, s: float, alpha: float = 1.0) -> void:
		var body := Color(0.11, 0.12, 0.12, alpha)
		var edge := Color(0.69, 0.553, 0.341, 0.85 * alpha)
		var glow := Color(0.545, 0.184, 0.196, 0.75 * alpha)
		# 壶身
		draw_circle(pos + Vector2(0.0, s * 0.30), s * 0.52, body)
		draw_circle(pos + Vector2(0.0, -s * 0.30), s * 0.36, body)
		# 壶内酒液微光
		draw_circle(pos + Vector2(-s * 0.12, s * 0.34), s * 0.26, glow)
		# 描边
		draw_arc(pos + Vector2(0.0, s * 0.30), s * 0.52, 0.0, TAU, 40, edge, 2.5)
		draw_arc(pos + Vector2(0.0, -s * 0.30), s * 0.36, 0.0, TAU, 32, edge, 2.5)
		# 壶嘴（左上斜出）
		draw_line(pos + Vector2(-s * 0.28, -s * 0.42), pos + Vector2(-s * 0.72, -s * 0.86), body, s * 0.16)
		draw_line(pos + Vector2(-s * 0.28, -s * 0.42), pos + Vector2(-s * 0.72, -s * 0.86), edge, 2.0)
		# 壶把（右侧弧）
		draw_arc(pos + Vector2(s * 0.52, -s * 0.08), s * 0.30, -1.1, 1.1, 20, body, s * 0.13)
		draw_arc(pos + Vector2(s * 0.52, -s * 0.08), s * 0.30, -1.1, 1.1, 20, edge, 2.0)
		# 壶盖与顶钮
		draw_rect(Rect2(pos.x - s * 0.22, pos.y - s * 0.74, s * 0.44, s * 0.12), body)
		draw_circle(pos + Vector2(0.0, -s * 0.84), s * 0.09, body)
		draw_arc(pos + Vector2(0.0, -s * 0.84), s * 0.09, 0.0, TAU, 16, edge, 2.0)


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	_connect_signals()
	refresh_continue_state()


func _process(delta: float) -> void:
	if _bg != null and visible:
		_anim_time += delta
		_bg.time = _anim_time
		_bg.queue_redraw()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.name = "MainMenuRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_bg = MenuBackdrop.new()
	_bg.name = "Backdrop"
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_bg)

	# 墨色压暗层，保证文字可读
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.03, 0.035, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 132)
	margin.add_theme_constant_override("margin_top", 96)
	margin.add_theme_constant_override("margin_right", 132)
	margin.add_theme_constant_override("margin_bottom", 72)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(col)

	# 标题
	var title := UiTheme.make_label("醺", 132, UiTheme.MOON)
	title.add_theme_color_override("font_shadow_color", Color(0.545, 0.184, 0.196, 0.55))
	title.add_theme_constant_override("shadow_offset_x", 4)
	title.add_theme_constant_override("shadow_offset_y", 5)
	title.add_theme_color_override("font_outline_color", Color(UiTheme.GOLD, 0.55))
	title.add_theme_constant_override("outline_size", 3)
	col.add_child(title)

	var title_line := ColorRect.new()
	title_line.color = Color(UiTheme.GOLD, 0.75)
	title_line.custom_minimum_size = Vector2(300, 2)
	title_line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(title_line)

	var sub := UiTheme.make_label("醉 里 不 知 身 是 客", 28, UiTheme.GOLD)
	col.add_child(sub)
	var sub2 := UiTheme.make_label("一场醉梦 · 八区怪谈 · 规矩在字里，也在字外", 19, UiTheme.MIST)
	col.add_child(sub2)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 64)
	col.add_child(gap)

	# 按钮列
	var btn_box := VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 14)
	btn_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn_box.custom_minimum_size = Vector2(340, 0)
	col.add_child(btn_box)

	_start_btn = UiTheme.make_button("新的微醺", 26)
	_start_btn.name = "StartButton"
	_start_btn.custom_minimum_size = Vector2(340, 58)
	_start_btn.add_theme_color_override("font_color", UiTheme.GOLD)
	_start_btn.pressed.connect(_on_start_pressed)
	btn_box.add_child(_start_btn)

	_continue_btn = UiTheme.make_button("继续", 26)
	_continue_btn.name = "ContinueButton"
	_continue_btn.custom_minimum_size = Vector2(340, 58)
	_continue_btn.pressed.connect(_on_continue_pressed)
	btn_box.add_child(_continue_btn)

	_quit_btn = UiTheme.make_button("退出", 26)
	_quit_btn.name = "QuitButton"
	_quit_btn.custom_minimum_size = Vector2(340, 58)
	_quit_btn.pressed.connect(_on_quit_pressed)
	btn_box.add_child(_quit_btn)

	# 底部提示
	_hint_label = UiTheme.make_label("M1 骨架版 v0.1　·　WASD 移动　空格 翻滚　左键 普攻　F 交互　Tab 打开系统面板　Esc 暂停", 17, Color(UiTheme.MIST, 0.75))
	_hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_label.offset_left = 132.0
	_hint_label.offset_top = -58.0
	_hint_label.offset_bottom = -28.0
	_hint_label.offset_right = 1700.0
	_root.add_child(_hint_label)

	var version := UiTheme.make_label("v0.1", 16, Color(UiTheme.MIST, 0.6))
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.offset_left = -120.0
	version.offset_top = -52.0
	version.offset_bottom = -26.0
	version.offset_right = -32.0
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(version)

	_ignore_mouse_except_buttons(_root)


## 背景/文字不拦截鼠标，按钮正常响应；根节点保持 STOP（菜单打开时挡住游戏点击）。
func _ignore_mouse_except_buttons(node: Node) -> void:
	if node != _root and node is Control and not (node is Button):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse_except_buttons(child)


func _connect_signals() -> void:
	if _signals_connected:
		return
	_signals_connected = true
	# 按钮点击音（AudioManager 存在时）
	for b in [_start_btn, _continue_btn, _quit_btn]:
		if b != null:
			b.pressed.connect(_on_any_button_clicked)


func _on_any_button_clicked() -> void:
	UiTheme.play_click(self)


func _on_start_pressed() -> void:
	start_requested.emit()


func _on_continue_pressed() -> void:
	if _continue_btn.disabled:
		return
	continue_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()


## 根据是否存在存档刷新「继续」按钮状态。
func refresh_continue_state() -> void:
	_ensure_built()
	var sm := get_node_or_null("/root/SaveManager")
	var has_any: bool = false
	var summary_text: String = ""
	if sm != null:
		var slot: String = str(sm.call("latest_slot"))
		if slot != "":
			has_any = true
			var sum_v: Variant = sm.call("slot_summary", slot)
			if sum_v is Dictionary:
				var sum: Dictionary = sum_v
				var level: int = int(sum.get("level", 1))
				var chapter: int = int(sum.get("chapter", 1))
				var nm: String = str(sum.get("name", ""))
				summary_text = "　第%d章 · Lv.%d%s" % [chapter, level, (" · " + nm) if nm != "" else ""]
	_continue_btn.disabled = not has_any
	_continue_btn.text = ("继续" + summary_text) if has_any else "继续（暂无存档）"


func open() -> void:
	_ensure_built()
	visible = true
	refresh_continue_state()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible
