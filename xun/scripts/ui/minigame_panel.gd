extends CanvasLayer
## M5 副玩法总面板：钓鱼 / 种田 / 酒令大话骰 三页切换。
## 打开时世界停用；Esc 或「离开」关闭，回到大世界。子面板只读本中枢实例。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const FishingPanel := preload("res://scripts/ui/minigame_fishing_panel.gd")
const FarmingPanel := preload("res://scripts/ui/minigame_farming_panel.gd")
const DicePanel := preload("res://scripts/ui/minigame_dice_panel.gd")

signal panel_closed

const KINDS: Array = [
	{"kind": "fishing", "key": "mg.hub.fishing", "fallback": "钓鱼"},
	{"kind": "farming", "key": "mg.hub.farming", "fallback": "种田"},
	{"kind": "dice", "key": "mg.hub.dice", "fallback": "酒令骰"},
]

var _built: bool = false
var _root: Control
var _body: VBoxContainer
var _tab_row: HBoxContainer
var _tab_buttons: Dictionary = {}
var _hub: RefCounted = null
var _active_kind: String = ""
var _panels: Dictionary = {}


func _ready() -> void:
	layer = 14
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	visible = false


func _hub_ref() -> RefCounted:
	if _hub == null:
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			_hub = gs.get("minigame_hub")
	return _hub


# ============================================================ 构建

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.name = "MinigameRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.022, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	var panel: PanelContainer = UiTheme.make_decor_panel_container(
		Color(0.060, 0.056, 0.052, 0.96), Color(UiTheme.GOLD, 0.86), 38, 28)
	panel.name = "MinigamePanelBody"
	panel.custom_minimum_size = Vector2(1180, 720)
	center.add_child(panel)

	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	panel.add_child(_body)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_body.add_child(head)
	var title := UiTheme.make_title_label(_t("mg.hub.title", "酒肆小游戏"), 40, UiTheme.GOLD_BRIGHT)
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color(UiTheme.INK, 0.85))
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close_btn := UiTheme.make_button(_t("mg.hub.close", "离开（Esc）"), 18)
	close_btn.name = "MinigameCloseButton"
	close_btn.custom_minimum_size = Vector2(170, 44)
	close_btn.pressed.connect(_on_close_pressed)
	head.add_child(close_btn)

	var tab_div := UiTheme.make_divider(0, Color(UiTheme.GOLD, 0.5), true)
	tab_div.custom_minimum_size = Vector2(0, 10)
	_body.add_child(tab_div)

	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 10)
	_body.add_child(_tab_row)
	for entry in KINDS:
		var kind: String = entry["kind"]
		var btn := Button.new()
		btn.name = "Tab_" + kind
		btn.text = _t(entry["key"], entry["fallback"])
		UiTheme.style_button(btn, 24, false, 50.0)
		btn.custom_minimum_size = Vector2(220, 50)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_tab_pressed.bind(kind))
		_tab_row.add_child(btn)
		_tab_buttons[kind] = btn

	var sep := UiTheme.make_divider(0, Color(UiTheme.GOLD, 0.55), true)
	sep.custom_minimum_size = Vector2(0, 12)
	_body.add_child(sep)

	var body_box := VBoxContainer.new()
	body_box.name = "MinigameBodyBox"
	body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(body_box)
	# 子面板挂到 body_box 下，切换时只改可见性
	for entry in KINDS:
		var kind2: String = entry["kind"]
		var inner: Control = _make_inner(kind2)
		inner.name = "Inner_" + kind2
		inner.visible = false
		body_box.add_child(inner)
		_panels[kind2] = inner


func _make_inner(kind: String) -> Control:
	match kind:
		"fishing":
			return FishingPanel.new()
		"farming":
			return FarmingPanel.new()
		"dice":
			return DicePanel.new()
	return Control.new()


# ============================================================ 对外接口

func open_panel(kind: String = "") -> void:
	_ensure_built()
	var hub := _hub_ref()
	if hub == null:
		return
	for inner in _panels.values():
		if inner.has_method("attach"):
			inner.call("attach", hub)
	var target: String = kind if kind != "" else "fishing"
	if not _panels.has(target):
		target = "fishing"
	_set_active(target)
	visible = true


func close_panel() -> void:
	visible = false
	panel_closed.emit()


func is_open() -> bool:
	return visible


func active_panel() -> Control:
	return _panels.get(_active_kind, null)


func active_kind() -> String:
	return _active_kind


# ============================================================ 内部

func _set_active(kind: String) -> void:
	_active_kind = kind
	for entry in _panels.keys():
		var inner: Control = _panels[entry]
		inner.visible = entry == kind
		if inner.visible and inner.has_method("refresh"):
			inner.call("refresh")
		var btn: Button = _tab_buttons.get(entry, null)
		if btn != null:
			UiTheme.style_button(btn, 24, entry == kind, 50.0)


func _on_tab_pressed(kind: String) -> void:
	UiTheme.play_click(self)
	_set_active(kind)


func _on_close_pressed() -> void:
	UiTheme.play_click(self)
	close_panel()


func _t(key: String, fallback: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt != null and dt.has_method("t"):
		return dt.call("t", key, fallback)
	return fallback
