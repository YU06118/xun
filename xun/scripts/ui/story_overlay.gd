## StoryOverlay（M6 剧情与分镜阅览层）
## 代码绘制的墨色水墨风格层：卷正文逐页浏览、44 张分镜卡片、四结局 CG 式文字演出。
## 键鼠可操作，Esc 关闭；配色复用 UiTheme，字号按 1920×1080 高清文字基线。
## 数据全部读 StorySystem / data/story CSV，本脚本不写死大段正文。

class_name StoryOverlay
extends CanvasLayer

signal story_closed

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

enum Tab { CHAPTER, SHOT, ENDING }

var _root: Control
var _tab_bar: HBoxContainer
var _chapter_list: VBoxContainer
var _shot_list: VBoxContainer
var _ending_list: VBoxContainer
var _content: VBoxContainer
var _title_label: Label
var _last_body: Label = null

var _tab: int = Tab.CHAPTER
var _current_chapter: String = ""
var _current_shot: String = ""
var _current_ending: String = ""
var _story: Node = null


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_story = get_tree().root.get_node_or_null("StorySystem")
	_build()
	visible = false


func open() -> void:
	_refresh()
	visible = true


## 探针/外部切换页签：0 卷正文 / 1 分镜 / 2 结局。
func show_tab(tab: int) -> void:
	_tab = clampi(tab, 0, 2)
	_refresh()


func close() -> void:
	visible = false
	story_closed.emit()


func is_open() -> bool:
	return visible


## 当前正文文本（探针/外部读取用）。
func body_text() -> String:
	return "" if _last_body == null else str(_last_body.text)


# ---- 构建 ----

func _build() -> void:
	_root = Control.new()
	_root.name = "StoryRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.032, 0.96)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	_root.add_child(margin)

	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 18)
	margin.add_child(shell)

	# 顶部：标题 + 页签 + 关闭
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	shell.add_child(top)
	_title_label = UiTheme.make_title_label("剧情回望", 40, UiTheme.GOLD_BRIGHT)
	top.add_child(_title_label)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)

	_tab_bar = HBoxContainer.new()
	_tab_bar.add_theme_constant_override("separation", 10)
	top.add_child(_tab_bar)
	_add_tab_button(Tab.CHAPTER, "卷正文")
	_add_tab_button(Tab.SHOT, "分镜")
	_add_tab_button(Tab.ENDING, "结局")

	var close_btn := UiTheme.make_button("关闭（Esc）", 20)
	close_btn.custom_minimum_size = Vector2(160, 48)
	close_btn.pressed.connect(close)
	top.add_child(close_btn)

	# 左右分栏
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(cols)

	var left_panel := UiTheme.make_decor_panel_container(Color(0.05, 0.048, 0.046, 0.92), Color(UiTheme.GOLD, 0.4))
	left_panel.custom_minimum_size = Vector2(360, 0)
	cols.add_child(left_panel)
	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_child(left_scroll)
	var list_wrap := VBoxContainer.new()
	list_wrap.add_theme_constant_override("separation", 8)
	left_scroll.add_child(list_wrap)
	_chapter_list = VBoxContainer.new()
	_chapter_list.add_theme_constant_override("separation", 8)
	_shot_list = VBoxContainer.new()
	_shot_list.add_theme_constant_override("separation", 8)
	_ending_list = VBoxContainer.new()
	_ending_list.add_theme_constant_override("separation", 8)
	list_wrap.add_child(_chapter_list)
	list_wrap.add_child(_shot_list)
	list_wrap.add_child(_ending_list)

	var right_panel := UiTheme.make_decor_panel_container(Color(0.06, 0.057, 0.054, 0.94), Color(UiTheme.GOLD, 0.5))
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right_panel)
	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(right_scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 14)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.add_child(_content)

func _make_body(text: String) -> Label:
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_font_override("font", UiTheme.font_body())
	body.add_theme_font_size_override("font_size", 22)
	body.add_theme_color_override("font_color", UiTheme.PAPER)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_last_body = body
	return body


func _add_tab_button(tab: int, text: String) -> void:
	var b := UiTheme.make_button(text, 21)
	b.custom_minimum_size = Vector2(132, 46)
	b.pressed.connect(func():
		_tab = tab
		_refresh())
	_tab_bar.add_child(b)


# ---- 刷新 ----

func _refresh() -> void:
	_chapter_list.visible = _tab == Tab.CHAPTER
	_shot_list.visible = _tab == Tab.SHOT
	_ending_list.visible = _tab == Tab.ENDING
	_clear_content()
	match _tab:
		Tab.CHAPTER:
			_refresh_chapters()
		Tab.SHOT:
			_refresh_shots()
		Tab.ENDING:
			_refresh_endings()


func _clear_list(box: VBoxContainer) -> void:
	for child in box.get_children():
		child.queue_free()


func _clear_content() -> void:
	for child in _content.get_children():
		child.queue_free()


func _story_rows() -> Node:
	return _story


func _refresh_chapters() -> void:
	_clear_list(_chapter_list)
	var rows: Array = _story.chapters() if _story != null else []
	if _current_chapter == "" and not rows.is_empty():
		_current_chapter = str(rows[0].get("chapter_id", ""))
	for row in rows:
		var cid := str(row.get("chapter_id", ""))
		var unlocked: bool = _story.is_unlocked(cid) if _story != null else true
		var btn: Button = UiTheme.make_button("%s　%s" % [str(row.get("chapter_no", "")), str(row.get("title", cid))], 19)
		btn.custom_minimum_size = Vector2(320, 54)
		btn.disabled = not unlocked
		if not unlocked:
			btn.add_theme_color_override("font_color", Color(UiTheme.MIST, 0.6))
		btn.pressed.connect(func(): _show_chapter(cid))
		_chapter_list.add_child(btn)
	_show_chapter(_current_chapter)


func _refresh_shots() -> void:
	_clear_list(_shot_list)
	var rows: Array = _story.storyboards() if _story != null else []
	if _current_shot == "" and not rows.is_empty():
		_current_shot = str(rows[0].get("shot_id", ""))
	for row in rows:
		var sid := str(row.get("shot_id", ""))
		var btn := UiTheme.make_button("%s　%s" % [sid, str(row.get("scene", sid))], 18)
		btn.custom_minimum_size = Vector2(320, 50)
		btn.pressed.connect(func(): _show_shot(sid))
		_shot_list.add_child(btn)
	_show_shot(_current_shot)


func _refresh_endings() -> void:
	_clear_list(_ending_list)
	var rows: Array = _story.endings() if _story != null else []
	if _current_ending == "" and not rows.is_empty():
		_current_ending = str(rows[0].get("ending_id", ""))
	for row in rows:
		var eid := str(row.get("ending_id", ""))
		var unlocked: bool = _story.is_ending_unlocked(eid) if _story != null else false
		var badge := "〔已解锁〕" if unlocked else "〔未解锁〕"
		var btn := UiTheme.make_button("%s%s" % [badge, str(row.get("name", eid))], 19)
		btn.custom_minimum_size = Vector2(320, 54)
		btn.pressed.connect(func(): _show_ending(eid))
		_ending_list.add_child(btn)
	_show_ending(_current_ending)


# ---- 内容：卷正文 ----

func _show_chapter(chapter_id: String) -> void:
	if chapter_id == "":
		return
	_current_chapter = chapter_id
	var row: Dictionary = _story.chapter(chapter_id) if _story != null else {}
	if row.is_empty():
		return
	var head := UiTheme.make_title_label(str(row.get("title", chapter_id)), 30, UiTheme.MOON)
	_content.add_child(head)

	var summary := UiTheme.make_label(str(row.get("summary", "")), 19, Color(UiTheme.PAPER_DIM, 0.9))
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(summary)

	var nodes: Array = _story.nodes(chapter_id) if _story != null else []
	if not nodes.is_empty():
		var node_head := UiTheme.make_label("本场节点（%d）" % nodes.size(), 19, UiTheme.GOLD)
		_content.add_child(node_head)
		for node in nodes:
			var line := UiTheme.make_label("%d. %s · %s" % [
				int(node.get("order", 0)), str(node.get("scene", "")), str(node.get("speaker", ""))],
				17, Color(UiTheme.MOON, 0.85))
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_content.add_child(line)

	var text: String = _load_text(str(row.get("volume_file", "")))
	_content.add_child(_make_body(_clean_md(text)))


# ---- 内容：分镜 ----

func _show_shot(shot_id: String) -> void:
	if shot_id == "":
		return
	_current_shot = shot_id
	var rows: Array = _story.storyboards() if _story != null else []
	var row: Dictionary = {}
	for r in rows:
		if str(r.get("shot_id", "")) == shot_id:
			row = r
			break
	if row.is_empty():
		return
	var head := UiTheme.make_title_label("%s · %s" % [shot_id, str(row.get("title", ""))], 28, UiTheme.MOON)
	_content.add_child(head)
	_add_kv("所属", str(row.get("scene", "")))
	_add_kv("画面", str(row.get("desc", "")))
	_add_kv("台词", str(row.get("speaker_line", "")))
	_add_kv("音效", str(row.get("sfx", "")))
	_add_kv("时长", "%s 秒" % str(row.get("duration_sec", "")))
	_add_kv("镜头", str(row.get("camera", "")))
	var ref: String = str(row.get("text_ref", ""))
	if ref != "":
		var text: String = _load_text(ref)
		_content.add_child(_make_body(_clean_md(text)))


# ---- 内容：结局 ----

func _show_ending(ending_id: String) -> void:
	if ending_id == "":
		return
	_current_ending = ending_id
	var row: Dictionary = _story.ending(ending_id) if _story != null else {}
	if row.is_empty():
		return
	var unlocked: bool = _story.is_ending_unlocked(ending_id) if _story != null else false
	var head := UiTheme.make_title_label(str(row.get("name", ending_id)), 32,
		UiTheme.GOLD_BRIGHT if unlocked else Color(UiTheme.MIST, 0.8))
	_content.add_child(head)
	var badge := UiTheme.make_label("已解锁结局" if unlocked else "未解锁（条件未满足时不可触发）", 18,
		UiTheme.BAMBOO if unlocked else Color(UiTheme.MIST, 0.8))
	_content.add_child(badge)
	_add_kv("结局概述", str(row.get("summary", "")))
	var text: String = _load_text(str(row.get("text_file", "")))
	_content.add_child(_make_body(_clean_md(text)))


func _add_kv(label: String, value: String) -> void:
	if value == "":
		return
	var box := VBoxContainer.new()
	var k := UiTheme.make_label(label, 18, UiTheme.GOLD)
	var v := UiTheme.make_label(value, 20, UiTheme.PAPER)
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(k)
	box.add_child(v)
	_content.add_child(box)


# ---- 文本读取与容错 ----

func _load_text(rel: String) -> String:
	if rel == "":
		return "（正文缺失）"
	var path := "res://data/story/" + rel
	if not FileAccess.file_exists(path):
		return "（正文文件缺失：%s）" % rel
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		return "（正文读取失败：%s）" % rel
	var text := fa.get_as_text()
	fa.close()
	return text if text != "" else "（正文为空）"


## 轻量清理 Markdown 标记，保留换行与正文；不解析 bbcode。
func _clean_md(text: String) -> String:
	var out: Array = []
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		while line.begins_with("#"):
			line = line.substr(1).strip_edges()
		if line.begins_with("> "):
			line = line.substr(2)
		if line.begins_with("|"):
			continue
		line = line.replace("**", "").replace("`", "")
		if line.begins_with("- "):
			line = line.substr(2)
		out.append(line)
	return "\n".join(out)


# ---- 输入 ----

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
