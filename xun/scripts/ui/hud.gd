class_name GameHud
extends CanvasLayer
## HUD（契约 4.4.1）：左上 HP/MP 条 + 等级；左下酒葫芦醉意条（5 档刻度）+ 档位名；
## 右侧任务追踪；底部交互提示；右上 Toast 队列；菸劇字幕条；屏幕边缘暗角 / 报应红边 / 醉意晕影。
## 全部由代码构建，不依赖 tscn；所有 Control 的 mouse_filter 均为 IGNORE，不拦截游戏鼠标输入。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const TIER_TICKS: Array = [20.0, 40.0, 60.0, 85.0, 100.0]

signal toast_shown(text: String, duration: float)

var _built: bool = false
var _signals_connected: bool = false
var _root: Control
var _overlay: Vignette
var _level_label: Label
var _name_label: Label
var _hp_bar: StatBar
var _hp_text: Label
var _mp_bar: StatBar
var _mp_text: Label
var _intox_bar: IntoxBar
var _intox_tier_label: Label
var _intox_value_label: Label
var _gourd: GourdIcon
var _quest_panel: PanelContainer
var _quest_title: Label
var _quest_meta: Label
var _quest_obj_box: VBoxContainer
var _toast_box: VBoxContainer
var _bottom_box: VBoxContainer
var _hint_panel: PanelContainer
var _hint_label: Label
var _sys_panel: PanelContainer
var _sys_label: Label
var _ret_label: Label
var _sys_left: float = 0.0
var _clock: float = 0.0


# ============================================================ 内绘控件

## 简单比例条（HP / MP）。
class StatBar extends Control:
	var value: float = 0.0
	var max_value: float = 1.0
	var fill_color: Color = Color.WHITE
	var back_color: Color = Color(0.04, 0.04, 0.04, 0.82)
	var border_color: Color = Color(0.69, 0.55, 0.34, 0.6)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 18)

	func set_values(v: float, m: float) -> void:
		value = v
		max_value = maxf(m, 1.0)
		queue_redraw()

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		draw_rect(Rect2(0.0, 0.0, w, h), back_color)
		var ratio: float = clampf(value / max_value, 0.0, 1.0)
		if ratio > 0.0:
			var fw: float = maxf((w - 4.0) * ratio, 1.0)
			draw_rect(Rect2(2.0, 2.0, fw, h - 4.0), fill_color)
			draw_rect(Rect2(2.0, 2.0, fw, maxf((h - 4.0) * 0.35, 1.0)), Color(1.0, 1.0, 1.0, 0.16))
		draw_rect(Rect2(0.0, 0.0, w, h), border_color, false, 1.5)


## 醉意条：5 档刻度 20 / 40 / 60 / 85 / 100，颜色随醉意由冷青向酒红过渡。
class IntoxBar extends Control:
	var value: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 44)

	func _fill_color() -> Color:
		var t: float = clampf(value / 100.0, 0.0, 1.0)
		var low := Color("#5C7A80").lerp(Color("#B08D57"), clampf(t * 2.0, 0.0, 1.0))
		return low.lerp(Color("#8C2F32"), clampf((t - 0.5) * 2.0, 0.0, 1.0))

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var bar_h: float = 22.0
		draw_rect(Rect2(0.0, 0.0, w, bar_h), Color(0.04, 0.04, 0.04, 0.82))
		var ratio: float = clampf(value / 100.0, 0.0, 1.0)
		if ratio > 0.0:
			var fw: float = maxf((w - 4.0) * ratio, 1.0)
			draw_rect(Rect2(2.0, 2.0, fw, bar_h - 4.0), _fill_color())
			draw_rect(Rect2(2.0, 2.0, fw, 4.0), Color(1.0, 1.0, 1.0, 0.16))
		# 档位刻度
		for tick in TIER_TICKS:
			var tx: float = 2.0 + (w - 4.0) * float(tick) / 100.0
			draw_line(Vector2(tx, 0.0), Vector2(tx, bar_h), Color(0.91, 0.894, 0.847, 0.55), 1.5)
		draw_rect(Rect2(0.0, 0.0, w, bar_h), Color(0.69, 0.55, 0.34, 0.65), false, 1.5)
		# 刻度数字
		var f: Font = get_theme_default_font()
		if f != null:
			for tick in TIER_TICKS:
				var tx2: float = 2.0 + (w - 4.0) * float(tick) / 100.0
				var label_text: String = str(int(tick))
				var tw: float = f.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				var lx: float = clampf(tx2 - tw * 0.5, 0.0, w - tw)
				draw_string(f, Vector2(lx, bar_h + 16.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.604, 0.639, 0.639, 0.95))


## 酒葫芦图标：按醉意比例在葫芦内画出酒液。
class GourdIcon extends Control:
	var fill_ratio: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(48, 62)

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var cx: float = w * 0.5
		var r_big: float = w * 0.40
		var cy_big: float = h - r_big - 2.0
		var r_small: float = w * 0.26
		var cy_small: float = cy_big - r_big * 0.86 - r_small * 0.5
		var body := Color(0.075, 0.075, 0.07, 0.95)
		var gold := Color(0.69, 0.553, 0.341, 0.8)
		# 葫芦身
		draw_circle(Vector2(cx, cy_big), r_big, body)
		draw_circle(Vector2(cx, cy_small), r_small, body)
		draw_rect(Rect2(cx - 5.0, cy_small - r_small - 9.0, 10.0, 13.0), body)
		# 酒液（小圆随醉意上升）
		var ratio: float = clampf(fill_ratio, 0.0, 1.0)
		if ratio > 0.01:
			var inner_r: float = r_big * 0.62
			var inner_cy: float = lerpf(cy_big + r_big * 0.30, cy_big - r_big * 0.30, ratio)
			draw_circle(Vector2(cx, inner_cy), inner_r, Color(0.549, 0.184, 0.196, 0.9))
		# 描边与塞子
		draw_arc(Vector2(cx, cy_big), r_big, 0.0, TAU, 32, gold, 2.0)
		draw_arc(Vector2(cx, cy_small), r_small, 0.0, TAU, 24, gold, 2.0)
		draw_rect(Rect2(cx - 6.0, cy_small - r_small - 12.0, 12.0, 9.0), Color(0.69, 0.553, 0.341, 0.9))


## 屏幕边缘效果：常驻暗角 + 醉意酒色晕影 / 泛色 + 报应暗记红边脉动。
class Vignette extends Control:
	var time: float = 0.0
	var intoxication: float = 0.0
	var retribution: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _edge(c: Color, depth_ratio: float, steps: int) -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 2.0 or h <= 2.0:
			return
		var depth: float = minf(w, h) * depth_ratio
		var band: float = depth / float(steps)
		for i in range(steps):
			var t: float = float(i) / float(steps)
			var a: float = c.a * (1.0 - t) * (1.0 - t)
			draw_rect(Rect2(i * band, i * band, w - 2.0 * i * band, h - 2.0 * i * band), Color(c.r, c.g, c.b, a), false, band + 1.0)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 2.0 or h <= 2.0:
			return
		# 常驻暗角
		_edge(Color(0.0, 0.0, 0.0, 0.50), 0.15, 12)
		# 醉意高时酒色晕影（半醉及以上）
		if intoxication >= 40.0:
			var ratio: float = clampf((intoxication - 40.0) / 60.0, 0.0, 1.0)
			_edge(Color(0.545, 0.184, 0.196, 0.12 + 0.20 * ratio), 0.12 + 0.10 * ratio, 14)
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.42, 0.20, 0.12, 0.035 + 0.05 * ratio))
		# 报应暗记：红边脉动 + 八角轻微泛红
		if retribution:
			var pulse: float = 0.5 + 0.5 * sin(time * 4.0)
			_edge(Color(0.62, 0.12, 0.14, 0.22 + 0.20 * pulse), 0.10, 16)
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.55, 0.10, 0.12, 0.04 + 0.04 * pulse))


# ============================================================ 生命周期

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	_connect_signals()
	refresh()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.name = "HudRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_overlay = Vignette.new()
	_overlay.name = "Vignette"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_overlay)

	_build_status_panel()
	_build_intox_panel()
	_build_quest_panel()
	_build_toast_box()
	_build_bottom_box()
	_build_ret_label()

	# 整个 HUD 不拦截鼠标
	_ignore_mouse_recursive(_root)


func _ignore_mouse_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse_recursive(child)


func _build_status_panel() -> void:
	var panel := UiTheme.make_panel(Color(0.055, 0.055, 0.055, 0.72), Color(UiTheme.GOLD, 0.38), 1, 8, 14, 10)
	panel.name = "StatusPanel"
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = 24.0
	panel.offset_top = 20.0
	panel.offset_right = 440.0
	panel.offset_bottom = 20.0
	_root.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	_level_label = UiTheme.make_label("Lv.1", 26, UiTheme.GOLD)
	UiTheme.add_outline(_level_label, 5)
	top.add_child(_level_label)
	_name_label = UiTheme.make_label("—", 24, UiTheme.MOON)
	UiTheme.add_outline(_name_label, 5)
	top.add_child(_name_label)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	v.add_child(hp_row)
	var hp_tag := UiTheme.make_label("生命", 17, UiTheme.MIST)
	hp_tag.custom_minimum_size = Vector2(40, 0)
	UiTheme.add_outline(hp_tag, 4)
	hp_row.add_child(hp_tag)
	_hp_bar = StatBar.new()
	_hp_bar.fill_color = Color("#8C2F32")
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(_hp_bar)
	_hp_text = UiTheme.make_label("0 / 0", 17, UiTheme.MOON)
	_hp_text.custom_minimum_size = Vector2(112, 0)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.add_outline(_hp_text, 4)
	hp_row.add_child(_hp_text)

	var mp_row := HBoxContainer.new()
	mp_row.add_theme_constant_override("separation", 8)
	v.add_child(mp_row)
	var mp_tag := UiTheme.make_label("灵力", 17, UiTheme.MIST)
	mp_tag.custom_minimum_size = Vector2(40, 0)
	UiTheme.add_outline(mp_tag, 4)
	mp_row.add_child(mp_tag)
	_mp_bar = StatBar.new()
	_mp_bar.fill_color = Color("#5C7A80")
	_mp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mp_row.add_child(_mp_bar)
	_mp_text = UiTheme.make_label("0 / 0", 17, UiTheme.MOON)
	_mp_text.custom_minimum_size = Vector2(112, 0)
	_mp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.add_outline(_mp_text, 4)
	mp_row.add_child(_mp_text)


func _build_intox_panel() -> void:
	var panel := UiTheme.make_panel(Color(0.055, 0.055, 0.055, 0.72), Color(UiTheme.GOLD, 0.38), 1, 8, 14, 10)
	panel.name = "IntoxPanel"
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 24.0
	panel.offset_right = 440.0
	panel.offset_top = -122.0
	panel.offset_bottom = -22.0
	_root.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	_gourd = GourdIcon.new()
	_gourd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_gourd)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	_intox_tier_label = UiTheme.make_label("醉意 · 清醒", 22, UiTheme.MOON)
	UiTheme.add_outline(_intox_tier_label, 5)
	head.add_child(_intox_tier_label)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_intox_value_label = UiTheme.make_label("0 / 100", 18, UiTheme.MIST)
	UiTheme.add_outline(_intox_value_label, 4)
	head.add_child(_intox_value_label)

	_intox_bar = IntoxBar.new()
	_intox_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_intox_bar)


func _build_quest_panel() -> void:
	_quest_panel = UiTheme.make_panel(Color(0.055, 0.055, 0.055, 0.72), Color(UiTheme.GOLD, 0.38), 1, 8, 14, 10)
	_quest_panel.name = "QuestPanel"
	_quest_panel.anchor_left = 1.0
	_quest_panel.anchor_right = 1.0
	_quest_panel.anchor_top = 0.0
	_quest_panel.anchor_bottom = 0.0
	_quest_panel.offset_left = -404.0
	_quest_panel.offset_right = -24.0
	_quest_panel.offset_top = 20.0
	_quest_panel.offset_bottom = 20.0
	_root.add_child(_quest_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_quest_panel.add_child(v)

	var header := UiTheme.make_label("任务追踪", 18, UiTheme.GOLD)
	UiTheme.add_outline(header, 4)
	v.add_child(header)

	_quest_title = UiTheme.make_label("", 23, UiTheme.MOON)
	_quest_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.add_outline(_quest_title, 5)
	v.add_child(_quest_title)

	_quest_meta = UiTheme.make_label("", 17, UiTheme.MIST)
	UiTheme.add_outline(_quest_meta, 4)
	v.add_child(_quest_meta)

	_quest_obj_box = VBoxContainer.new()
	_quest_obj_box.add_theme_constant_override("separation", 3)
	v.add_child(_quest_obj_box)


func _build_toast_box() -> void:
	_toast_box = VBoxContainer.new()
	_toast_box.name = "ToastBox"
	_toast_box.anchor_left = 1.0
	_toast_box.anchor_right = 1.0
	_toast_box.anchor_top = 0.0
	_toast_box.anchor_bottom = 0.0
	_toast_box.offset_left = -444.0
	_toast_box.offset_right = -24.0
	# 放在任务追踪面板下方，避免与任务追踪重叠（M1 整合调整）
	_toast_box.offset_top = 440.0
	_toast_box.offset_bottom = 440.0
	_toast_box.add_theme_constant_override("separation", 8)
	_root.add_child(_toast_box)


func _build_bottom_box() -> void:
	_bottom_box = VBoxContainer.new()
	_bottom_box.name = "BottomBox"
	_bottom_box.anchor_left = 0.5
	_bottom_box.anchor_right = 0.5
	_bottom_box.anchor_top = 1.0
	_bottom_box.anchor_bottom = 1.0
	_bottom_box.offset_left = -520.0
	_bottom_box.offset_right = 520.0
	_bottom_box.offset_top = -240.0
	_bottom_box.offset_bottom = -26.0
	_bottom_box.alignment = BoxContainer.ALIGNMENT_END
	_bottom_box.add_theme_constant_override("separation", 10)
	_root.add_child(_bottom_box)

	# 菸劇字幕条
	_sys_panel = UiTheme.make_panel(Color(0.05, 0.05, 0.05, 0.82), Color(UiTheme.GOLD, 0.55), 1, 6, 18, 10)
	_sys_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bottom_box.add_child(_sys_panel)
	_sys_label = UiTheme.make_label("", 23, UiTheme.MOON)
	_sys_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sys_panel.add_child(_sys_label)
	_sys_panel.visible = false

	# 交互提示
	_hint_panel = UiTheme.make_panel(Color(0.05, 0.05, 0.05, 0.8), Color(UiTheme.TEAL, 0.7), 1, 6, 18, 8)
	_hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bottom_box.add_child(_hint_panel)
	_hint_label = UiTheme.make_label("", 22, UiTheme.MOON)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_panel.add_child(_hint_label)
	_hint_panel.visible = false


func _build_ret_label() -> void:
	_ret_label = UiTheme.make_label("", 23, Color("#E07A6A"))
	_ret_label.name = "RetributionLabel"
	_ret_label.anchor_left = 0.5
	_ret_label.anchor_right = 0.5
	_ret_label.anchor_top = 0.0
	_ret_label.anchor_bottom = 0.0
	_ret_label.offset_left = -420.0
	_ret_label.offset_right = 420.0
	_ret_label.offset_top = 16.0
	_ret_label.offset_bottom = 52.0
	_ret_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.add_outline(_ret_label, 6)
	_ret_label.visible = false
	_root.add_child(_ret_label)


# ============================================================ 对外方法

## 右上角 Toast（排队，最多同时 5 条）。
func show_toast(text: String, duration: float = 2.5) -> void:
	_ensure_built()
	if text.strip_edges() == "" or not is_inside_tree():
		return
	while _toast_box.get_child_count() >= 5:
		var oldest: Node = _toast_box.get_child(0)
		_toast_box.remove_child(oldest)
		oldest.queue_free()
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiTheme.make_sb(Color(0.055, 0.055, 0.055, 0.9), Color(UiTheme.GOLD, 0.6), 1, 6, 14, 8))
	var lbl := UiTheme.make_label(text, 20, UiTheme.MOON)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(360, 0)
	panel.add_child(lbl)
	panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast_box.add_child(panel)
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)
	tw.tween_interval(maxf(duration, 0.2))
	tw.tween_property(panel, "modulate:a", 0.0, 0.35)
	tw.tween_callback(panel.queue_free)


## 底部交互提示；空串 = 隐藏。
func set_interact_hint(text: String) -> void:
	_ensure_built()
	_hint_label.text = text
	_hint_panel.visible = text.strip_edges() != ""


## 菸劇字幕条（底部居中，定时自动消失）。
func show_system_line(text: String, duration: float = 3.0) -> void:
	_ensure_built()
	_sys_label.text = "菸劇　" + text
	_sys_panel.visible = true
	_sys_left = maxf(duration, 0.2)


## 主动刷新全部 HUD 数值（信号连接时也会自动调用）。
func refresh() -> void:
	_ensure_built()
	var gs := get_node_or_null("/root/GameState")
	var hero: Dictionary = {}
	var intox: float = 0.0
	var tier_name: String = "清醒"
	var tier_id: String = "sober"
	if gs != null:
		var hv: Variant = gs.get("hero")
		if hv is Dictionary:
			hero = hv
		intox = _to_float(gs.get("intoxication"), 0.0)
		var tv: Variant = gs.call("intoxication_tier")
		if tv is Dictionary:
			tier_name = str(tv.get("name", tier_name))
			tier_id = str(tv.get("id", tier_id))
	# 左上：等级 / 名字 / HP / MP
	_level_label.text = "Lv.%d" % _to_int(hero.get("level", 1), 1)
	_name_label.text = str(hero.get("name", "—"))
	var max_hp: float = _to_float(hero.get("max_hp", 0), 0.0)
	var hp: float = _to_float(hero.get("hp", 0), 0.0)
	_hp_bar.set_values(hp, max_hp)
	_hp_text.text = "%d / %d" % [int(round(hp)), int(round(max_hp))]
	var max_mp: float = _to_float(hero.get("max_mp", 0), 0.0)
	var mp: float = _to_float(hero.get("mp", 0), 0.0)
	_mp_bar.set_values(mp, max_mp)
	_mp_text.text = "%d / %d" % [int(round(mp)), int(round(max_mp))]
	# 左下：醉意
	_intox_bar.value = intox
	_intox_bar.queue_redraw()
	_intox_tier_label.text = "醉意 · %s" % tier_name
	_intox_value_label.text = "%d / 100" % int(round(intox))
	_gourd.fill_ratio = clampf(intox / 100.0, 0.0, 1.0)
	_gourd.queue_redraw()
	var tier_color := UiTheme.MOON
	match tier_id:
		"tipsy":
			tier_color = Color("#D9C48A")
		"half":
			tier_color = Color("#D9A066")
		"drunk":
			tier_color = Color("#D07A5E")
		"dead_drunk":
			tier_color = Color("#E0605A")
	_intox_tier_label.add_theme_color_override("font_color", tier_color)
	# 任务追踪
	_refresh_quest()
	# 边缘效果
	_overlay.intoxication = intox


func _refresh_quest() -> void:
	if _quest_obj_box == null:
		return
	for child in _quest_obj_box.get_children():
		_quest_obj_box.remove_child(child)
		child.queue_free()
	var qm := get_node_or_null("/root/QuestManager")
	var quest: Dictionary = {}
	if qm != null:
		var qv: Variant = qm.call("get_tracked_quest")
		if qv is Dictionary:
			quest = qv
	if quest.is_empty():
		_quest_title.text = "（暂无追踪任务）"
		_quest_title.add_theme_color_override("font_color", UiTheme.MIST)
		_quest_meta.text = ""
		return
	_quest_title.add_theme_color_override("font_color", UiTheme.MOON)
	_quest_title.text = str(quest.get("title", "未命名任务"))
	var chapter: int = _to_int(quest.get("chapter", 1), 1)
	_quest_meta.text = "第%d章 · %s" % [chapter, _quest_type_name(str(quest.get("type", "")))]
	var state_v: Variant = quest.get("objectives_state", {})
	var state: Dictionary = state_v if state_v is Dictionary else {}
	for i in range(1, 6):
		var event: String = str(quest.get("objective_%d_event" % i, ""))
		var text: String = str(quest.get("objective_%d_text" % i, ""))
		if event == "" and text == "":
			continue
		var target: int = maxi(_to_int(quest.get("objective_%d_target" % i, 1), 1), 1)
		var current: int = _to_int(state.get("obj_%d" % i, 0), 0)
		var done: bool = current >= target
		if text == "":
			text = event
		var line: String = ("✓ %s  %d/%d" if done else "· %s  %d/%d") % [text, mini(current, target), target]
		var lbl := UiTheme.make_label(line, 18, Color(UiTheme.MIST, 0.85) if done else UiTheme.MOON)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.add_outline(lbl, 4)
		_quest_obj_box.add_child(lbl)


# ============================================================ 信号

func _connect_signals() -> void:
	if _signals_connected:
		return
	_signals_connected = true
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		_connect_node_signal(gs, "intoxication_changed", Callable(self, "_on_any_signal"))
		_connect_node_signal(gs, "hero_profile_changed", Callable(self, "_on_any_signal"))
		_connect_node_signal(gs, "stat_changed", Callable(self, "_on_any_signal"))
		_connect_node_signal(gs, "ability_unlocked", Callable(self, "_on_any_signal"))
		_connect_node_signal(gs, "system_affinity_changed", Callable(self, "_on_any_signal"))
	var qm := get_node_or_null("/root/QuestManager")
	if qm != null:
		_connect_node_signal(qm, "quest_accepted", Callable(self, "_on_any_signal"))
		_connect_node_signal(qm, "quest_progress", Callable(self, "_on_any_signal"))
		_connect_node_signal(qm, "quest_completed", Callable(self, "_on_any_signal"))
		_connect_node_signal(qm, "tracked_changed", Callable(self, "_on_any_signal"))
	var rm := get_node_or_null("/root/RuleManager")
	if rm != null:
		_connect_node_signal(rm, "rule_collected", Callable(self, "_on_rule_collected"))
		_connect_node_signal(rm, "rule_violated", Callable(self, "_on_rule_violated"))
		_connect_node_signal(rm, "retribution_cleared", Callable(self, "_on_retribution_cleared"))
		_connect_node_signal(rm, "retribution_triggered", Callable(self, "_on_retribution_triggered"))


func _connect_node_signal(node: Node, sig: String, handler: Callable) -> void:
	if node == null or not node.has_signal(sig):
		return
	if not node.is_connected(sig, handler):
		node.connect(sig, handler)


## 通用刷新入口：带默认值，可接收 0–4 个信号参数（不绑定参数，绑定会排在信号参数之后造成错位）。
func _on_any_signal(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
	refresh()


func _on_rule_collected(rule_id: Variant = null) -> void:
	var rid: String = str(rule_id)
	var row: Dictionary = _get_row("rules", rid, "rule_id")
	var text: String = str(row.get("text", ""))
	show_toast("规矩已收录：" + (text if text != "" else rid), 2.5)
	refresh()


func _on_rule_violated(_rule_id: Variant = null, _penalty_id: Variant = null) -> void:
	show_toast("踩线了——报应暗记已叠，速按规矩行事。", 2.5)
	refresh()


func _on_retribution_cleared(reason: Variant = null) -> void:
	var reason_text: String = str(reason)
	show_toast("土地庙消账：报应暗记已消" if reason_text == "shrine" else "报应暗记已消", 2.5)


func _on_retribution_triggered(_penalty_id: Variant = null, text: Variant = null) -> void:
	var t: String = str(text) if text != null else ""
	show_toast(("报应爆发：" + t) if t != "" else "报应爆发", 3.5)


# ============================================================ 每帧

func _process(delta: float) -> void:
	if not _built or not visible:
		return
	_clock += delta
	# 菸劇字幕倒计时
	if _sys_left > 0.0:
		_sys_left -= delta
		if _sys_left <= 0.0:
			_sys_panel.visible = false
	# 边缘效果 + 报应倒计时
	var gs := get_node_or_null("/root/GameState")
	var intox: float = 0.0
	if gs != null:
		intox = _to_float(gs.get("intoxication"), 0.0)
	var rm := get_node_or_null("/root/RuleManager")
	var has_ret: bool = false
	var remaining: float = 0.0
	if rm != null:
		has_ret = bool(rm.call("has_retribution"))
		remaining = _to_float(rm.call("get_retribution_remaining"), 0.0)
	_overlay.time = _clock
	_overlay.intoxication = intox
	_overlay.retribution = has_ret
	_overlay.queue_redraw()
	if has_ret:
		_ret_label.visible = true
		var secs: int = int(ceil(maxf(remaining, 0.0)))
		_ret_label.text = "报应暗记：%d 秒　按规矩行事，或去土地庙消账" % secs
	else:
		_ret_label.visible = false


# ============================================================ 小工具

func _get_row(table: String, id_value: String, id_column: String) -> Dictionary:
	var dt := get_node_or_null("/root/DataTables")
	if dt == null:
		return {}
	var res: Variant = dt.call("get_row", table, id_value, id_column)
	if res is Dictionary:
		return res
	return {}


func _quest_type_name(type_id: String) -> String:
	match type_id:
		"main":
			return "主线"
		"side":
			return "支线"
		"bounty":
			return "悬赏"
	return "任务"


func _to_float(value: Variant, default_value: float = 0.0) -> float:
	if value is int or value is float:
		return float(value)
	if value is String:
		var text: String = (value as String).strip_edges()
		if text.is_valid_float():
			return text.to_float()
	return default_value


func _to_int(value: Variant, default_value: int = 0) -> int:
	if value is int:
		return int(value)
	if value is float:
		return int(round(float(value)))
	if value is String:
		var text: String = (value as String).strip_edges()
		if text.is_valid_int():
			return text.to_int()
		if text.is_valid_float():
			return int(round(text.to_float()))
	return default_value
