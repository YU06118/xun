## 酿酒面板 UI（M3c；旧 Demo 水墨漆器风格，1920×1080 原生字号与间距）
## 流程页：选料 → 发酵（需 N 天/已 N 天，歇一日推进占位）→ 蒸馏 → 火候三段（光标 + 黄区可视化，停火）→ 出酒。
## 打开时树暂停，面板 PROCESS_MODE_ALWAYS 仍可响应；Esc / 关闭按钮 / 交互键在暂停态可用。
## 配色/字体/控件沿用 UiTheme（墨黑 + 冷青灰 + 月白 + 酒红 + 鎏金 + 雾灰），火候轨为自绘控件。
## 文案读 zh_CN.csv，规则与数值读 brewing_recipes.csv / brewing_config.csv。

extends CanvasLayer
## 面板关闭信号（Main 收到后恢复世界）
signal panel_closed

const BrewingScript := preload("res://scripts/systems/brewing.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")

## 火候轨道自绘控件：墨底槽轨 + 刻度 + 鎏金黄区高亮 + 随区变色的移动指针 + 命中段数点
class HeatTrack extends Control:
	var zone: Dictionary = {}
	var cursor: float = 0.5
	var hits: Array = []
	## 最近一段判定结果：null 未停火 / true 命中 / false 脱靶
	var last_hit: Variant = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(1180.0, 180.0)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var bar := Rect2(0.0, h * 0.30, w, h * 0.40)
		var center := float(zone.get("center", 0.5))
		var half := float(zone.get("half", 0.12))
		var zx := (center - half) * w
		var zw := half * 2.0 * w
		# 槽轨墨底
		draw_rect(bar, Color(0.07, 0.075, 0.08, 0.96), true)
		draw_rect(bar, Color(0.69, 0.553, 0.341, 0.5), false, 1.4)
		# 目标区高亮：鎏金上下分层 + 外圈淡金描边
		draw_rect(Rect2(zx, h * 0.30, zw, h * 0.20), Color(0.85, 0.68, 0.25, 0.55), true)
		draw_rect(Rect2(zx, h * 0.50, zw, h * 0.20), Color(0.69, 0.52, 0.18, 0.72), true)
		draw_rect(Rect2(zx, h * 0.30, zw, h * 0.40), Color(0.85, 0.68, 0.25, 0.30), false, 1.6)
		# 刻度：0–1 每 0.1 一格，端点与中点为长刻线
		for i in range(11):
			var t := float(i) / 10.0
			var tx := t * w
			var major := i == 0 or i == 10 or i == 5
			var ty0 := h * 0.70
			var ty1 := ty0 - (h * 0.07 if major else h * 0.04)
			draw_line(Vector2(tx, ty0), Vector2(tx, ty1), Color(0.72, 0.66, 0.50, 0.55 if major else 0.35), 1.2)
		# 中心参考线
		draw_line(Vector2(center * w, h * 0.18), Vector2(center * w, h * 0.82), Color(0.9, 0.87, 0.8, 0.22), 1.0)
		# 指针：在黄区内转鎏金，区外月白；竖线 + 顶部小尖 + 轨上菱形
		var cx := clampf(cursor, 0.0, 1.0) * w
		var in_zone := absf(cursor - center) <= half + 1e-6
		var pointer := Color(0.85, 0.68, 0.25) if in_zone else Color(0.91, 0.89, 0.83)
		draw_line(Vector2(cx, h * 0.12), Vector2(cx, h * 0.88), pointer, 3.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 7.0, h * 0.12), Vector2(cx + 7.0, h * 0.12), Vector2(cx, h * 0.02)]),
			pointer)
		var diamond := PackedVector2Array([
			Vector2(cx, h * 0.30), Vector2(cx + 6.0, h * 0.50),
			Vector2(cx, h * 0.70), Vector2(cx - 6.0, h * 0.50)])
		draw_colored_polygon(diamond, pointer)
		# 段数命中点
		var n := maxi(hits.size(), 1)
		for i in hits.size():
			var dot_x := w * (float(i) + 0.5) / float(n)
			var dot_color := Color(0.42, 0.78, 0.46) if bool(hits[i]) else Color(0.78, 0.34, 0.32)
			draw_circle(Vector2(dot_x, h * 0.9), 8.0, dot_color)
			draw_circle(Vector2(dot_x, h * 0.9), 3.5, Color(0.1, 0.1, 0.1, 0.6))


var _brewing: RefCounted = null
var _page: String = "select"
var _track: HeatTrack = null
var _cursor: float = 0.5
var _phase: float = 0.0
var _result: Dictionary = {}

var _root_ctrl: Control = null
var _body: VBoxContainer = null
var _bottom: HBoxContainer = null
var _feedback_label: Label = null
var _last_hit: Variant = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_brewing = BrewingScript.new()
	_build()
	visible = false


# ---- 对外接口 ----

func open_panel() -> void:
	_result = {}
	_last_hit = null
	var active: Dictionary = _active_brew()
	if active.is_empty():
		_page = "select"
	else:
		_page = _page_for_stage(str(active.get("stage", "")))
	visible = true
	_refresh()


func close_panel() -> void:
	visible = false
	panel_closed.emit()


func is_open() -> bool:
	return visible


func _page_for_stage(stage: String) -> String:
	match stage:
		"ferment":
			return "ferment"
		"distilled":
			return "distilled"
		"heat":
			return "heat"
		"finished":
			return "result"
	return "ferment"


# ---- 搭建 ----

func _build() -> void:
	_root_ctrl = Control.new()
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.04, 0.05, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root_ctrl.add_child(dim)

	# 居中漆器面板
	var panel := UiTheme.make_decor_panel_container(Color(0.075, 0.07, 0.068, 0.96), UiTheme.GOLD, 30, 22)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -640.0
	panel.offset_top = -410.0
	panel.offset_right = 640.0
	panel.offset_bottom = 410.0
	_root_ctrl.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)

	var title := UiTheme.make_title_label(_loc("brew.title", "酿酒"), 36, UiTheme.MOON)
	box.add_child(title)

	_body = VBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 16)
	box.add_child(_body)

	_bottom = HBoxContainer.new()
	_bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	_bottom.add_theme_constant_override("separation", 24)
	box.add_child(_bottom)


func _refresh() -> void:
	for c in _body.get_children():
		c.queue_free()
	for c in _bottom.get_children():
		c.queue_free()
	match _page:
		"select":
			_build_select()
		"ferment":
			_build_ferment()
		"distilled":
			_build_distill()
		"heat":
			_build_heat()
		"result":
			_build_result()


# ---- 选料 ----

func _build_select() -> void:
	var head := UiTheme.make_label(_loc("brew.page_select", "选料"), 26, UiTheme.GOLD_BRIGHT)
	_body.add_child(head)

	var known: Array = _brewing.known_recipes()
	if known.is_empty():
		_add_row(_body, "", _loc("brew.reason_unknown_recipe", "配方尚未记下"))
	var idx := 0
	for wine_id in known:
		var row: Dictionary = _brewing.recipe_row(wine_id)
		if row.is_empty():
			continue
		idx += 1
		var status: Dictionary = _brewing.can_brew(wine_id)
		var mat_text := _material_text(row)
		var day_suffix := _loc("brew.ferment_day_suffix", "天")
		var btn := UiTheme.make_button(
			"%s｜%s｜%s%s" % [str(row.get("name", wine_id)), mat_text, str(row.get("ferment_days", 0)), day_suffix], 22)
		btn.disabled = not bool(status.get("ok", false))
		btn.set_meta("wine_id", wine_id)
		btn.set_meta("slot", idx)
		btn.pressed.connect(_on_select_button.bind(wine_id))
		_body.add_child(btn)
		if not bool(status.get("ok", false)):
			var reason := str(status.get("reason", ""))
			if str(status.get("reason_key", "")) == "brew.reason_no_material":
				reason = _material_shortfall_text(row)
			_add_row(_body, _loc("brew.materials", "材料"), reason)
		var desc := str(row.get("desc", ""))
		if desc != "":
			var d := UiTheme.make_label(desc, 18, UiTheme.PAPER_DIM)
			_body.add_child(d)

	var note := UiTheme.make_label(_loc("brew.trial_note", "同一配方试错两次后自动记下"), 18, UiTheme.MIST)
	_body.add_child(note)
	_add_close_button()


func _on_select_button(wine_id: String) -> void:
	var res: Dictionary = _brewing.start_brew(wine_id)
	if not bool(res.get("ok", false)):
		return
	_page = "ferment"
	_refresh()


# ---- 发酵 ----

func _build_ferment() -> void:
	var status: Dictionary = _brewing.ferment_status()
	var head := UiTheme.make_label(_loc("brew.page_ferment", "发酵"), 26, UiTheme.GOLD_BRIGHT)
	_body.add_child(head)
	if status.is_empty():
		_page = "select"
		_refresh()
		return
	var row: Dictionary = _brewing.recipe_row(str(status.get("wine_id", "")))
	_add_row(_body, str(row.get("name", "")), _loc("brew.ferment_progress", "发酵进度"))
	_add_row(_body, _loc("brew.ferment_days", "天数"),
		"%d / %d" % [int(status.get("days", 0)), int(status.get("required", 0))])

	var day_btn := UiTheme.make_button(_loc("brew.advance_day", "歇一日"), 22)
	day_btn.pressed.connect(func() -> void:
		_brewing.advance_day()
		_refresh())
	_body.add_child(day_btn)

	var distill_btn := UiTheme.make_accent_button(_loc("brew.start_distill", "入甑蒸馏"), 22)
	distill_btn.disabled = not bool(status.get("ready", false))
	distill_btn.pressed.connect(func() -> void:
		var r: Dictionary = _brewing.distill()
		if bool(r.get("ok", false)):
			_page = "distilled"
			_refresh())
	_body.add_child(distill_btn)
	_add_close_button()


# ---- 蒸馏 ----

func _build_distill() -> void:
	var head := UiTheme.make_label(_loc("brew.page_distill", "蒸馏"), 26, UiTheme.GOLD_BRIGHT)
	_body.add_child(head)
	_add_row(_body, "", _loc("brew.distill_placeholder", "蒸馏占位过场（M5 接真实表现）"))
	var heat_btn := UiTheme.make_accent_button(_loc("brew.start_heat", "看火"), 22)
	heat_btn.pressed.connect(func() -> void:
		_phase = 0.0
		_page = "heat"
		_refresh())
	_body.add_child(heat_btn)
	_add_close_button()


# ---- 火候 ----

func _build_heat() -> void:
	var head := UiTheme.make_label(_loc("brew.page_heat", "火候"), 26, UiTheme.GOLD_BRIGHT)
	_body.add_child(head)
	var zone: Dictionary = _brewing.heat_zone()
	var active: Dictionary = _active_brew()
	var hits: Array = active.get("heat_hits", [])
	_track = HeatTrack.new()
	_track.zone = zone
	_track.hits = hits
	_track.cursor = _cursor
	_track.last_hit = _last_hit
	_body.add_child(_track)
	_add_row(_body, _loc("brew.heat_segment", "火候段"),
		"%d / %d" % [hits.size(), _brewing.heat_segment_count()])
	_feedback_label = UiTheme.make_label("", 20, UiTheme.MOON)
	if _last_hit != null:
		_feedback_label.text = _loc("brew.heat_hit", "正中火候！") if bool(_last_hit) else _loc("brew.heat_miss", "火候偏了……")
		_feedback_label.add_theme_color_override("font_color",
			Color(0.42, 0.78, 0.46) if bool(_last_hit) else Color(0.78, 0.34, 0.32))
	_body.add_child(_feedback_label)
	var confirm_btn := UiTheme.make_accent_button(_loc("brew.confirm", "停火"), 22)
	confirm_btn.pressed.connect(_on_confirm_heat)
	_body.add_child(confirm_btn)
	_add_close_button()


func _on_confirm_heat() -> void:
	UiTheme.play_click(self)
	var res: Dictionary = _brewing.stop_heat(_cursor)
	if not bool(res.get("ok", false)):
		return
	var hit: bool = bool(res.get("hit", false))
	_last_hit = hit
	if _track != null:
		_track.last_hit = hit
	if _feedback_label != null:
		_feedback_label.text = _loc("brew.heat_hit", "正中火候！") if hit else _loc("brew.heat_miss", "火候偏了……")
		_feedback_label.add_theme_color_override("font_color",
			Color(0.42, 0.78, 0.46) if hit else Color(0.78, 0.34, 0.32))
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx_id", "sfx_ui_brew_good" if hit else "sfx_ui_brew_fail")
	var active: Dictionary = _active_brew()
	if str(active.get("stage", "")) == "finished":
		_result = _brewing.finish_brew()
		_page = "result"
	else:
		_phase = 0.0
	_refresh()


# ---- 出酒 ----

func _build_result() -> void:
	var head := UiTheme.make_label(_loc("brew.page_result", "出酒"), 26, UiTheme.GOLD_BRIGHT)
	_body.add_child(head)
	var quality := str(_result.get("quality", "common"))
	var q_text := _loc("brew.quality_premium", "上品") if quality == "premium" else _loc("brew.quality_common", "普通")
	_add_row(_body, str(_result.get("name", "")), q_text)
	_add_row(_body, "", _loc("brew.result_added", "一坛已入库存"))
	_add_close_button()


# ---- 进程与输入 ----

func _process(delta: float) -> void:
	if not visible or _page != "heat":
		return
	var speed := 1.6
	var amplitude := 0.38
	var dt := _data_tables()
	if dt != null:
		var row_spd: Dictionary = dt.find_row("brewing_config", "key", "heat_cursor_speed")
		if not row_spd.is_empty():
			speed = float(row_spd.get("value", speed))
		var row_amp: Dictionary = dt.find_row("brewing_config", "key", "heat_cursor_amplitude")
		if not row_amp.is_empty():
			amplitude = float(row_amp.get("value", amplitude))
	_phase += delta * speed
	_cursor = 0.5 + amplitude * sin(_phase)
	if _track != null:
		_track.cursor = _cursor
		_track.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.is_action_pressed("pause") or ke.keycode == KEY_ESCAPE:
			close_panel()
			get_viewport().set_input_as_handled()
			return
		if ke.is_action_pressed("interact"):
			if _page == "heat":
				_on_confirm_heat()
			get_viewport().set_input_as_handled()
			return
		# 选料页数字键 1/2/3
		if _page == "select":
			var slot := -1
			if ke.keycode >= KEY_1 and ke.keycode <= KEY_3:
				slot = int(ke.keycode - KEY_1)
			var btns := _body.find_children("*", "Button", true, false)
			var pick := 0
			for b in btns:
				if str(b.get_meta("wine_id", "")) == "":
					continue
				if (b as Button).disabled:
					continue
				if pick == slot:
					b.emit_signal("pressed")
					get_viewport().set_input_as_handled()
					return
				pick += 1
			return
		# 空格/回车：发酵页歇一日、蒸馏页看火、火候页停火
		if ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER:
			match _page:
				"ferment":
					var day_btn := _find_action_button(_loc("brew.advance_day", "歇一日"))
					if day_btn != null:
						day_btn.emit_signal("pressed")
				"distilled":
					var heat_btn := _find_action_button(_loc("brew.start_heat", "看火"))
					if heat_btn != null:
						heat_btn.emit_signal("pressed")
				"heat":
					_on_confirm_heat()
			get_viewport().set_input_as_handled()


func _find_action_button(label_prefix: String) -> Button:
	for b in _body.find_children("*", "Button", true, false):
		if str((b as Button).text).begins_with(label_prefix):
			return b as Button
	return null


# ---- 小部件 ----

func _add_row(box: VBoxContainer, key: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var k := UiTheme.make_label(key, 22, UiTheme.PAPER_DIM)
	k.custom_minimum_size = Vector2(220.0, 0.0)
	var v := UiTheme.make_label(value, 22, UiTheme.MOON)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(k)
	row.add_child(v)
	box.add_child(row)


func _add_close_button() -> void:
	var close_btn := UiTheme.make_button(_loc("brew.close", "封坛离开"), 22)
	close_btn.pressed.connect(close_panel)
	_bottom.add_child(close_btn)


func _material_text(row: Dictionary) -> String:
	var gs := _game_state()
	var parts: Array[String] = []
	var mats: Dictionary = _brewing.materials_of(row)
	for mat_id in mats:
		var have: int = gs.material_count(str(mat_id)) if gs != null else 0
		parts.append("%s×%d(%d)" % [_brewing.material_name(str(mat_id)), int(mats[mat_id]), have])
	return " ".join(parts)


## 材料不足时列出每种材料「现有/需求」：成品酒（浊酒/青梅酿/高粱烧）不算酿酒材料，
## 这里只按配方 materials 字段核对背包。
func _material_shortfall_text(row: Dictionary) -> String:
	var gs := _game_state()
	var mats: Dictionary = _brewing.materials_of(row)
	var parts: Array[String] = []
	for mat_id in mats:
		var need := int(mats[mat_id])
		var have: int = gs.material_count(str(mat_id)) if gs != null else 0
		parts.append("%s %d/%d" % [_brewing.material_name(str(mat_id)), have, need])
	return "、".join(parts)


# ---- 取数 ----

func _game_state() -> Node:
	var root := _root()
	return root.get_node_or_null("GameState") if root != null else null


func _data_tables() -> Node:
	var root := _root()
	return root.get_node_or_null("DataTables") if root != null else null


func _root() -> Node:
	var loop := Engine.get_main_loop()
	return loop.root if loop != null else null


func _active_brew() -> Dictionary:
	var gs := _game_state()
	if gs == null:
		return {}
	return gs.active_brew


func _loc(key: String, fallback: String) -> String:
	var dt := _data_tables()
	if dt == null:
		return fallback
	var row: Dictionary = dt.find_row("zh_CN", "key", key)
	if row.is_empty():
		return fallback
	var text := str(row.get("text", ""))
	return text if text != "" else fallback
