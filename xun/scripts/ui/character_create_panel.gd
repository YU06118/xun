## 开局建角页（Demo）：姓名 / 性别 / 出身 / 剑修道院（流派）选择。
## 只接入现有 GameState 字段（sect 已有；hero_name/gender/origin 本次新增），不另造天赋/外观/属性新系统。
## 选择结果经 confirmed 信号交给 Main 写入 GameState；随存档 to_dict/from_dict 往返。

class_name CharacterCreatePanel
extends CanvasLayer

signal confirmed(dict: Dictionary)

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

## 可选出身（id / l10n 键 / 中文回落）；世俗出身，区别于剧情隐藏出身 origin。
const ORIGIN_OPTIONS: Array = [
	{"id": "peasant", "key": "char.origin_peasant", "fallback": "农家"},
	{"id": "hunter", "key": "char.origin_hunter", "fallback": "猎户"},
	{"id": "merchant", "key": "char.origin_merchant", "fallback": "商贩"},
	{"id": "scholar", "key": "char.origin_scholar", "fallback": "书生"},
]
## 可选教派（classes.csv 四派基础流派）；客座 / 隐藏职业不进 Demo 建角。
const SECT_OPTIONS: Array = [
	{"id": "jianxiu", "key": "char.sect_jianxiu", "fallback": "剑修"},
	{"id": "jiuxiu", "key": "char.sect_jiuxiu", "fallback": "酒修"},
	{"id": "tixiu", "key": "char.sect_tixiu", "fallback": "体修"},
	{"id": "pangmen", "key": "char.sect_pangmen", "fallback": "旁门"},
]
## 可选性别（id / l10n 键 / 中文回落）。
const GENDER_OPTIONS: Array = [
	{"id": "male", "key": "char.gender_male", "fallback": "男"},
	{"id": "female", "key": "char.gender_female", "fallback": "女"},
]
## 姓名留空时的默认称谓。
const DEFAULT_NAME := "旅人"

var _root: Control
var _name_edit: LineEdit
var _gender: String = "male"
var _origin: String = "peasant"
var _sect: String = "jianxiu"
var _gender_buttons: Dictionary = {}
var _origin_buttons: Dictionary = {}
var _sect_buttons: Dictionary = {}


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	visible = false


func open() -> void:
	_ensure_built()
	_gender = "male"
	_origin = "peasant"
	_sect = "jianxiu"
	if _name_edit != null:
		_name_edit.text = ""
	visible = true
	_refresh_buttons()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


## 当前选择汇总；姓名留空回落默认称谓。
func get_character() -> Dictionary:
	var nm := _name_edit.text.strip_edges() if _name_edit != null else ""
	return {
		"name": nm if nm != "" else DEFAULT_NAME,
		"gender": _gender,
		"origin": _origin,
		"sect": _sect,
	}


func set_hero_name(text: String) -> void:
	if _name_edit != null:
		_name_edit.text = text


func set_gender(id: String) -> void:
	if _has_option(GENDER_OPTIONS, id):
		_gender = id
		_refresh_buttons()


func set_origin(id: String) -> void:
	if _has_option(ORIGIN_OPTIONS, id):
		_origin = id
		_refresh_buttons()


func set_sect(id: String) -> void:
	if _has_option(SECT_OPTIONS, id):
		_sect = id
		_refresh_buttons()


## 确认：携带当前选择发出 confirmed，并关闭面板。
func confirm() -> void:
	var dict := get_character()
	close()
	confirmed.emit(dict)


func _has_option(options: Array, id: String) -> bool:
	for opt in options:
		if str(opt.get("id", "")) == id:
			return true
	return false


func _ensure_built() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.name = "CharacterCreateRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.024, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel: PanelContainer = UiTheme.make_decor_panel_container(
		Color(0.060, 0.056, 0.052, 0.96), Color(UiTheme.GOLD, 0.86), 38, 28)
	panel.custom_minimum_size = Vector2(880, 620)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)

	var title := UiTheme.make_title_label(DataTables.t("char.title", "立名入村"), 30, UiTheme.GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	# 姓名
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	v.add_child(name_row)
	var name_label := UiTheme.make_label(DataTables.t("char.name", "姓名"), 20, UiTheme.MOON)
	name_label.custom_minimum_size = Vector2(120, 44)
	name_row.add_child(name_label)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = DEFAULT_NAME
	_name_edit.custom_minimum_size = Vector2(360, 44)
	_name_edit.max_length = 12
	name_row.add_child(_name_edit)

	_gender_buttons = _build_option_row(v, DataTables.t("char.gender", "性别"), GENDER_OPTIONS, _gender, Callable(self, "set_gender"), _gender_buttons)
	_origin_buttons = _build_option_row(v, DataTables.t("char.origin", "出身"), ORIGIN_OPTIONS, _origin, Callable(self, "set_origin"), _origin_buttons)
	_sect_buttons = _build_option_row(v, DataTables.t("char.sect", "教派"), SECT_OPTIONS, _sect, Callable(self, "set_sect"), _sect_buttons)

	var confirm_btn := UiTheme.make_accent_button(DataTables.t("char.confirm", "踏入村口"), 20)
	confirm_btn.custom_minimum_size = Vector2(220, 50)
	confirm_btn.pressed.connect(confirm)
	v.add_child(confirm_btn)


## 构建一行选项按钮；返回 id -> Button 字典。
func _build_option_row(parent: VBoxContainer, row_label: String, options: Array, current: String, on_pick: Callable, out: Dictionary) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var label := UiTheme.make_label(row_label, 20, UiTheme.MOON)
	label.custom_minimum_size = Vector2(120, 44)
	row.add_child(label)
	for opt in options:
		var id := str(opt.get("id", ""))
		var opt_label: String = DataTables.t(str(opt.get("key", "")), str(opt.get("fallback", "")))
		var btn := UiTheme.make_button(opt_label, 18)
		btn.custom_minimum_size = Vector2(120, 44)
		btn.pressed.connect(on_pick.bind(id))
		row.add_child(btn)
		out[id] = btn
	return out


## 刷新各选项按钮选中态：选中高亮金亮，未选月白。
func _refresh_buttons() -> void:
	_paint_row(_gender_buttons, _gender)
	_paint_row(_origin_buttons, _origin)
	_paint_row(_sect_buttons, _sect)


func _paint_row(buttons: Dictionary, current: String) -> void:
	for id in buttons:
		var b: Button = buttons[id]
		if b == null:
			continue
		b.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT if str(id) == current else UiTheme.MOON)
