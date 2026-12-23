class_name RegionPanel
extends CanvasLayer
## M5 区域面板（只读展示）：八区 / 探索度 / 行当 / 酒肆夜话 / 规则收录 / 封坛状态。
## M 键由 Main 打开；Esc 关闭；选中区域发 area_selected，关闭发 panel_closed。
## 数据全部读 DataTables / RuleManager / GameState，面板不写业务状态。

signal area_selected(area_id: String)
signal panel_closed

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

var _built: bool = false
var _is_open: bool = false
var _root: Control
var _list: VBoxContainer


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


func _build() -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.02, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var panel := UiTheme.make_decor_panel_container()
	panel.anchor_left = 0.10
	panel.anchor_right = 0.90
	panel.anchor_top = 0.08
	panel.anchor_bottom = 0.92
	_root.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var dt := get_node_or_null("/root/DataTables")
	var title := UiTheme.make_title_label(dt.t("ui.region_panel.title", "区域总览") if dt else "区域总览", 30)
	box.add_child(title)
	var hint := UiTheme.make_label(dt.t("ui.region_panel.close_hint", "Esc 关闭") if dt else "Esc 关闭", 15, UiTheme.MIST)
	box.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)


func open() -> void:
	if not _built:
		_build()
	refresh()
	visible = true
	_is_open = true


func close() -> void:
	visible = false
	_is_open = false
	panel_closed.emit()


func is_open() -> bool:
	return _is_open


## 重建八区卡片：探索进度 / 行当 / 夜话 / 规则收录 / 封坛。
func refresh() -> void:
	if not _built:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var dt := get_node_or_null("/root/DataTables")
	var rm := get_node_or_null("/root/RuleManager")
	var gs := get_node_or_null("/root/GameState")
	if dt == null:
		return
	var tier_names: Array = [
		dt.t("ui.explore.tier.0", "未到访"),
		dt.t("ui.explore.tier.1", "粗探"),
		dt.t("ui.explore.tier.2", "深访"),
		dt.t("ui.explore.tier.3", "尽览"),
	]
	for row in dt.get_table("areas"):
		if not _is_main_area(str(row.get("area_id", ""))):
			continue
		_add_card(dt, rm, gs, row, tier_names)


## 主章节区域 id 形如 area_01；隐藏子区（如 area_05_xin）不在总览提前展示。
func _is_main_area(aid: String) -> bool:
	return aid.begins_with("area_0") and aid.length() == 7


func _add_card(dt: Node, rm: Node, gs: Node, row: Dictionary, tier_names: Array) -> void:
	var aid := str(row.get("area_id", ""))
	var name := str(row.get("name", aid))
	var title := str(row.get("title", ""))
	var chapter := int(row.get("chapter", 1))
	var visited: Array = gs.explore_visited(aid) if gs != null else []
	var total: int = dt.to_int(row.get("explore_points", 8), 8)
	var tier := _tier(visited.size(), total)
	var role := str(row.get("role_name", ""))
	var tavern := str(row.get("tavern_line", ""))
	var conflict := str(row.get("tavern_conflict", ""))
	var ghost := str(row.get("ghost_id", ""))
	var sealed: bool = gs.is_sealed(ghost) if gs != null else false

	var card := UiTheme.make_card(_list)
	var head := HBoxContainer.new()
	card.add_child(head)
	var head_l := UiTheme.make_label("%s · %s" % [name, title], 22, UiTheme.MOON)
	head.add_child(head_l)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)

	var rules_total := 0
	for r in dt.get_table("rules"):
		var rid := str(r.get("rule_id", ""))
		if rid.begins_with("R") and rid.length() >= 4 and rid[1].is_valid_int() and int(r.get("chapter", 0)) == chapter:
			rules_total += 1
	var rules_collected := 0
	if rm != null:
		rules_collected = rm.collected_rules(chapter).size()

	var prev_g := _prev_ghost(dt, chapter)
	var prev_sealed: bool = gs.is_sealed(prev_g) if gs != null and prev_g != "" else (chapter <= 1)
	# Demo 闸门：集合外区域即使章节链已解锁，区域面板也禁用前往；正式版放开 DEMO_OPEN_AREAS。
	var demo_open: bool = gs.is_demo_area_open(aid) if gs != null else true
	var locked := (chapter > 1 and not prev_sealed) or not demo_open

	var rules_key: String = dt.t("ui.region_panel.rules", "规则收录")
	var role_key: String = dt.t("ui.region_panel.role", "行当")
	var explore_key: String = dt.t("ui.region_panel.explore", "探索度")
	var sealed_key: String = dt.t("ui.region_panel.sealed", "封坛")
	var meta_text := "%s %s %d/%d · %s %s · %s %d/%d%s" % [
		explore_key, str(tier_names[tier]), visited.size(), total,
		role_key, role,
		rules_key, rules_collected, rules_total,
		" · " + sealed_key if sealed else "",
	]
	var meta := UiTheme.make_label(meta_text, 16, UiTheme.MIST)
	card.add_child(meta)

	if tavern != "":
		var conflict_tag: String = ("（" + dt.t("ui.tavern.conflict_hint", "夜话与规则簿记载相左") + "）") if conflict != "" else ""
		var tv := UiTheme.make_label(dt.t("ui.region_panel.tavern", "酒肆夜话") + "：%s%s" % [tavern, conflict_tag], 15, Color("#C8B89A"))
		card.add_child(tv)

	var btn_label: String = dt.t("ui.region_panel.locked", "未开放") if locked else dt.t("ui.region_panel.area", "前往")
	var btn := UiTheme.make_button(btn_label)
	btn.disabled = locked
	if not locked:
		btn.pressed.connect(func() -> void: area_selected.emit(aid))
	card.add_child(btn)


## 前一章主祟 ghost_id；第 1 章或查不到返回空串。
func _prev_ghost(dt: Node, chapter: int) -> String:
	if chapter <= 1:
		return ""
	for r in dt.get_table("areas"):
		if int(r.get("chapter", 0)) == chapter - 1:
			return str(r.get("ghost_id", ""))
	return ""


func _tier(n: int, total: int) -> int:
	return GameState.explore_tier(n, total)
