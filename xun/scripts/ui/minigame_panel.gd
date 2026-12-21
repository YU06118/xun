## M5-S5 副玩法总面板（钓鱼 / 种田 / 酒令骰）
## 三页签切换；内部三个子面板只做表现转发，规则与数值归 EXT-03 模块与中枢。
## 打开时由 Main 切到 State.MINIGAME，世界停用、HUD 压暗；Esc / 关闭按钮回世界。

extends CanvasLayer

signal panel_closed

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const FishingPanel := preload("res://scripts/ui/minigame_fishing_panel.gd")
const FarmingPanel := preload("res://scripts/ui/minigame_farming_panel.gd")
const DicePanel := preload("res://scripts/ui/minigame_dice_panel.gd")

const KINDS: Array = ["fishing", "farming", "dice"]

var _hub: MinigameHub = null
var _open_kind: String = "fishing"
var _is_open: bool = false

var _tab_buttons: Dictionary = {}
var _panels: Dictionary = {}
var _content: VBoxContainer


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func setup(hub: MinigameHub) -> void:
	_hub = hub
	for kind in KINDS:
		(_panels[kind] as Control).setup(hub)


func open_panel(kind: String = "fishing") -> void:
	if not KINDS.has(kind):
		kind = "fishing"
	_open_kind = kind
	_is_open = true
	visible = true
	_select_tab(kind)


func close_panel() -> void:
	_is_open = false
	visible = false
	panel_closed.emit()


func is_open() -> bool:
	return _is_open


func current_kind() -> String:
	return _open_kind


func _build() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.025, 0.026, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 132)
	margin.add_theme_constant_override("margin_right", 132)
	margin.add_theme_constant_override("margin_top", 64)
	margin.add_theme_constant_override("margin_bottom", 64)
	root.add_child(margin)

	var panel := UiTheme.make_decor_panel_container(Color(0.062, 0.058, 0.055, 0.96), Color(UiTheme.GOLD, 0.86), 34, 26)
	margin.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	box.add_child(head)
	var title := UiTheme.make_title_label(_loc("mg.hub.title", "酒肆小游戏"), 36, UiTheme.GOLD_BRIGHT)
	title.add_theme_constant_override("outline_size", 4)
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close_btn := UiTheme.make_button(_loc("mg.hub.close", "离开（Esc）"), 18)
	close_btn.custom_minimum_size = Vector2(150, 40)
	close_btn.pressed.connect(close_panel)
	head.add_child(close_btn)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	box.add_child(tab_row)
	for kind in KINDS:
		var tb := UiTheme.make_button(_tab_label(kind), 22)
		tb.custom_minimum_size = Vector2(176, 46)
		tb.pressed.connect(_select_tab.bind(kind))
		tab_row.add_child(tb)
		_tab_buttons[kind] = tb

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 320)
	box.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	scroll.add_child(_content)

	_panels["fishing"] = FishingPanel.new()
	_panels["farming"] = FarmingPanel.new()
	_panels["dice"] = DicePanel.new()
	for kind in KINDS:
		var p: Control = _panels[kind]
		p.visible = false
		_content.add_child(p)


func _select_tab(kind: String) -> void:
	if not KINDS.has(kind):
		return
	_open_kind = kind
	for k in KINDS:
		var p: Control = _panels[k]
		p.visible = k == kind
		var tb: Button = _tab_buttons[k]
		UiTheme.style_button(tb, 22, k == kind, 46.0)
	if _hub != null:
		(_panels[kind] as Control).refresh()


func _tab_label(kind: String) -> String:
	match kind:
		"farming": return _loc("mg.hub.tab_farming", "种田")
		"dice": return _loc("mg.hub.tab_dice", "酒令骰")
	return _loc("mg.hub.tab_fishing", "钓鱼")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.is_action_pressed("pause") or ke.keycode == KEY_ESCAPE:
			close_panel()
			get_viewport().set_input_as_handled()


func _loc(key: String, fallback: String) -> String:
	var dt := _root_datatables()
	if dt == null:
		return fallback
	return dt.t(key, fallback)


func _root_datatables() -> Node:
	var loop := Engine.get_main_loop()
	if loop == null:
		return null
	return loop.root.get_node_or_null("DataTables")
