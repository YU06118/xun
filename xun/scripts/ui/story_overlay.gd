## 剧情回望（M6）：三页签——卷正文 / 分镜 / 结局。
## 由暂停菜单「剧情回望」打开；Esc 关闭并发 story_closed 给 Main。
## 数据读 GameState.story_system（章节/节点/结局/分镜/台词），正文缺失走系统兜底文案。
## 对话选项（天门问答）为本层最简选项面板：调用 resolve_ending_choice，好感/线索/出身/如实回答由玩法层写入 flags。

class_name StoryOverlay
extends CanvasLayer

signal story_closed

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

const TAB_CHAPTER := "chapter"
const TAB_STORYBOARD := "storyboard"
const TAB_ENDING := "ending"

## 打字机逐字间隔（秒）：序章 / 章节卡正文逐字打出的节奏。
const TYPE_INTERVAL := 0.028

var _built: bool = false
var _root: Control
var _dim: ColorRect
var _list_box: VBoxContainer
var _body: RichTextLabel
var _body_scroll: ScrollContainer
var _choice_box: HBoxContainer
var _title_label: Label
var _tab_buttons: Dictionary = {}
var _current_tab: String = TAB_CHAPTER
var _list_items: Array = []
var _selected_id: String = ""
var _ending_result: Label

# —— 新档开场序章播片（FB-009）——
var _prologue_mode: bool = false
var _prologue_slides: Array = []
var _prologue_index: int = 0
var _prologue_root: Control
var _prologue_title: Label
var _prologue_body: RichTextLabel
var _prologue_progress: Label
var _btn_prev: Button
var _btn_next: Button
var _btn_skip: Button
# 打字机状态：当前页全文 / 已打出字数 / 计时 / 是否仍在打字。
var _full_text: String = ""
var _typed_count: int = 0
var _type_timer: float = 0.0
var _typing: bool = false


func _ready() -> void:
	layer = 16
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	visible = false


func open() -> void:
	_ensure_built()
	_prologue_mode = false
	if _prologue_root != null:
		_prologue_root.visible = false
	visible = true
	_refresh()


## 开场序章播片：slides = [{title, text}, ...]；可翻回、可跳过，结束发 story_closed。
func open_prologue(slides: Array) -> void:
	_ensure_built()
	_prologue_mode = true
	_prologue_slides = slides.duplicate()
	_prologue_index = 0
	if _root != null:
		_root.visible = false
	_ensure_prologue_built()
	_prologue_root.visible = true
	visible = true
	_refresh_prologue()


func close() -> void:
	_prologue_mode = false
	visible = false


func is_open() -> bool:
	return visible


func is_prologue() -> bool:
	return _prologue_mode


func slide_count() -> int:
	return _prologue_slides.size()


func current_slide_index() -> int:
	return _prologue_index


## 当前页是否仍在打字（供测试 / 外部读取）。
func is_typing() -> bool:
	return _typing


## 当前页打字进度 0..1（供测试 / 外部读取）。
func typed_ratio() -> float:
	if _full_text.length() == 0:
		return 1.0
	return float(_typed_count) / float(_full_text.length())


## 补全当前页打字（不翻页）；打字中第一次推进走这里。
func complete_current_slide() -> void:
	if not _prologue_mode:
		return
	_typed_count = _full_text.length()
	_typing = false
	_prologue_body.text = _full_text
	_update_buttons()


## 供测试 / 外部直接翻页；打字中先补全当前页、不跳整页；到末页再翻下一页即结束。
func next_slide() -> void:
	if not _prologue_mode:
		return
	if _typing:
		complete_current_slide()
		return
	if _prologue_index >= _prologue_slides.size() - 1:
		_finish_prologue()
		return
	_prologue_index += 1
	_refresh_prologue()


func prev_slide() -> void:
	if not _prologue_mode:
		return
	_prologue_index = maxi(0, _prologue_index - 1)
	_refresh_prologue()


func skip_prologue() -> void:
	if not _prologue_mode:
		return
	_finish_prologue()


func _finish_prologue() -> void:
	_prologue_mode = false
	_typing = false
	if _prologue_root != null:
		_prologue_root.visible = false
	visible = false
	story_closed.emit()


func _ensure_prologue_built() -> void:
	if _prologue_root != null:
		return
	_prologue_root = Control.new()
	_prologue_root.name = "PrologueRoot"
	_prologue_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prologue_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_prologue_root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.022, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prologue_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prologue_root.add_child(center)

	var panel: PanelContainer = UiTheme.make_decor_panel_container(
		Color(0.060, 0.056, 0.052, 0.96), Color(UiTheme.GOLD, 0.86), 38, 28)
	panel.custom_minimum_size = Vector2(1080, 620)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	_prologue_title = UiTheme.make_title_label("", 30, UiTheme.GOLD_BRIGHT)
	v.add_child(_prologue_title)

	_prologue_body = RichTextLabel.new()
	_prologue_body.bbcode_enabled = false
	_prologue_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prologue_body.scroll_following = false
	_prologue_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_prologue_body)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	v.add_child(bottom)

	_btn_prev = UiTheme.make_button("上一页", 18)
	_btn_prev.custom_minimum_size = Vector2(130, 44)
	_btn_prev.pressed.connect(prev_slide)
	bottom.add_child(_btn_prev)

	_prologue_progress = UiTheme.make_label("", 17, UiTheme.MIST)
	_prologue_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prologue_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(_prologue_progress)

	_btn_next = UiTheme.make_accent_button("下一页", 18)
	_btn_next.custom_minimum_size = Vector2(130, 44)
	_btn_next.pressed.connect(next_slide)
	bottom.add_child(_btn_next)

	_btn_skip = UiTheme.make_button("跳过", 18)
	_btn_skip.custom_minimum_size = Vector2(110, 44)
	_btn_skip.pressed.connect(skip_prologue)
	bottom.add_child(_btn_skip)


func _refresh_prologue() -> void:
	if _prologue_slides.is_empty():
		return
	_prologue_index = clampi(_prologue_index, 0, _prologue_slides.size() - 1)
	var slide: Dictionary = _prologue_slides[_prologue_index]
	_prologue_title.text = str(slide.get("title", ""))
	_full_text = str(slide.get("text", ""))
	_typed_count = 0
	_type_timer = 0.0
	_typing = _full_text.length() > 0
	_prologue_body.text = ""
	_prologue_progress.text = "%d / %d" % [_prologue_index + 1, _prologue_slides.size()]
	_update_buttons()


## 打字逐字推进；仅序章 / 章节卡演出期间运行。
func _process(delta: float) -> void:
	if not _prologue_mode or not _typing:
		return
	_type_timer += delta
	while _type_timer >= TYPE_INTERVAL and _typed_count < _full_text.length():
		_type_timer -= TYPE_INTERVAL
		_typed_count += 1
	_prologue_body.text = _full_text.substr(0, _typed_count)
	if _typed_count >= _full_text.length():
		_typing = false
	_update_buttons()


## 按钮状态可读：首页禁用上一页；未打完显示「快进」，打完显示「下一页 / 完成」。
func _update_buttons() -> void:
	if _btn_prev == null or _btn_next == null:
		return
	_btn_prev.disabled = _prologue_index == 0
	if _typing:
		_btn_next.text = "快进"
	elif _prologue_index == _prologue_slides.size() - 1:
		_btn_next.text = "完成"
	else:
		_btn_next.text = "下一页"


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.name = "StoryRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.02, 0.022, 0.78)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	var panel: PanelContainer = UiTheme.make_decor_panel_container(
		Color(0.060, 0.056, 0.052, 0.96), Color(UiTheme.GOLD, 0.86), 38, 28)
	panel.custom_minimum_size = Vector2(1500, 900)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	# 标题行
	var head := HBoxContainer.new()
	v.add_child(head)
	_title_label = UiTheme.make_title_label(_t("story.title", "剧情回望"), 34, UiTheme.GOLD_BRIGHT)
	head.add_child(_title_label)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)

	# 页签
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	v.add_child(tabs)
	_add_tab(tabs, TAB_CHAPTER, _t("story.tab_chapter", "卷正文"))
	_add_tab(tabs, TAB_STORYBOARD, _t("story.tab_storyboard", "分镜"))
	_add_tab(tabs, TAB_ENDING, _t("story.tab_ending", "结局"))

	var sep := UiTheme.make_divider(0, Color(UiTheme.GOLD, 0.5), true)
	v.add_child(sep)

	# 左右两栏
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)

	var list_panel: PanelContainer = UiTheme.make_panel(Color(0.038, 0.036, 0.034, 0.7), Color(UiTheme.GOLD, 0.3), 1, 6, 14, 10)
	list_panel.custom_minimum_size = Vector2(330, 0)
	cols.add_child(list_panel)
	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_child(list_scroll)
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 6)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(_list_box)

	var body_panel: PanelContainer = UiTheme.make_panel(Color(0.030, 0.029, 0.028, 0.7), Color(UiTheme.GOLD, 0.25), 1, 6, 14, 10)
	body_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(body_panel)
	var body_col := VBoxContainer.new()
	body_col.add_theme_constant_override("separation", 10)
	body_panel.add_child(body_col)
	_body_scroll = ScrollContainer.new()
	_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_col.add_child(_body_scroll)
	var body_wrap := VBoxContainer.new()
	body_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.add_child(body_wrap)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = false
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.scroll_following = false
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.custom_minimum_size = Vector2(0, 760)
	body_wrap.add_child(_body)
	# 底部内边距：避免正文末行贴在滚动容器底边被裁切
	var body_pad := Control.new()
	body_pad.custom_minimum_size = Vector2(0, 16)
	body_wrap.add_child(body_pad)
	_choice_box = HBoxContainer.new()
	_choice_box.add_theme_constant_override("separation", 12)
	body_col.add_child(_choice_box)

	_ending_result = UiTheme.make_label("", 18, UiTheme.LAMP)
	_ending_result.visible = false
	v.add_child(_ending_result)


func _add_tab(parent: HBoxContainer, tab: String, label: String) -> void:
	var btn := UiTheme.make_button(label, 20)
	btn.custom_minimum_size = Vector2(150, 48)
	btn.pressed.connect(_on_tab_pressed.bind(tab))
	parent.add_child(btn)
	_tab_buttons[tab] = btn


func _on_tab_pressed(tab: String) -> void:
	if _current_tab == tab:
		return
	_current_tab = tab
	_refresh()


func _refresh() -> void:
	for tab in _tab_buttons:
		var b: Button = _tab_buttons[tab]
		b.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT if tab == _current_tab else UiTheme.MOON)
	_refresh_list()


func _refresh_list() -> void:
	for c in _list_box.get_children():
		c.queue_free()
	_list_items.clear()
	match _current_tab:
		TAB_CHAPTER:
			_refresh_chapter_list()
		TAB_STORYBOARD:
			_refresh_storyboard_list()
		TAB_ENDING:
			_refresh_ending_list()
	if not _list_items.is_empty():
		_show_item(str(_list_items[0].get("id", "")))


func _ss():
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return null
	return gs.get("story_system")


func _refresh_chapter_list() -> void:
	var ss: Variant = _ss()
	if ss == null:
		return
	for row in ss.chapters_ordered():
		var id := str(row.get("id", ""))
		var title := "%s · %s" % [id, str(row.get("title", ""))]
		_list_items.append({"id": id, "title": title, "row": row})
		_append_list_button(id, title)


func _refresh_storyboard_list() -> void:
	var ss: Variant = _ss()
	if ss == null:
		return
	for row in ss.storyboard_rows():
		var id := str(row.get("sb_id", ""))
		var title := "%s · %s" % [id, str(row.get("note", ""))]
		_list_items.append({"id": id, "title": title, "row": row})
		_append_list_button(id, title)


func _refresh_ending_list() -> void:
	var ss: Variant = _ss()
	if ss == null:
		return
	for row in ss.ending_rows():
		var id := str(row.get("id", ""))
		var unlocked: bool = ss.is_ending_triggered(id)
		var title := "%s · %s%s" % [id, str(row.get("name", "")), _t("story.ending_unlocked", "（已解锁）") if unlocked else _t("story.ending_locked", "（未解锁）")]
		_list_items.append({"id": id, "title": title, "row": row})
		_append_list_button(id, title)


func _append_list_button(id: String, title: String) -> void:
	var btn := UiTheme.make_button(title, 18)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.clip_text = false
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 56)
	btn.pressed.connect(_on_item_pressed.bind(id))
	_list_box.add_child(btn)


func _on_item_pressed(id: String) -> void:
	_show_item(id)


func _show_item(id: String) -> void:
	_selected_id = id
	var item: Dictionary = {}
	for it in _list_items:
		if str(it.get("id", "")) == id:
			item = it
			break
	if item.is_empty():
		return
	match _current_tab:
		TAB_CHAPTER:
			_show_chapter(item["row"])
		TAB_STORYBOARD:
			_show_storyboard(item["row"])
		TAB_ENDING:
			_show_ending(item["row"])


func _show_chapter(row: Dictionary) -> void:
	var ss: Variant = _ss()
	var id := str(row.get("id", ""))
	var body: String = ss.chapter_text(id) if ss != null else "（正文缺失）"
	var tagline := str(row.get("tagline", ""))
	var truth := str(row.get("truth_note", ""))
	var parts: Array[String] = []
	parts.append(str(row.get("title", "")))
	if tagline != "":
		parts.append("〔题记〕" + tagline)
	if truth != "":
		parts.append("〔真相〕" + truth)
	parts.append("")
	parts.append(_clean_prose(body))
	_body.text = "\n".join(parts)


func _show_storyboard(row: Dictionary) -> void:
	var tags: Array[String] = []
	if str(row.get("half_page", "0")) == "1":
		tags.append(_t("story.sb_half", "开场半页"))
	if str(row.get("cross_page", "0")) == "1":
		tags.append(_t("story.sb_cross", "跨页共用"))
	if str(row.get("boss_closeup", "0")) == "1":
		tags.append(_t("story.sb_closeup", "Boss 特写"))
	if str(row.get("cp_farewell", "0")) == "1":
		tags.append(_t("story.sb_farewell", "CP 告别格"))
	var parts: Array[String] = []
	parts.append(str(row.get("sb_id", "")) + " · " + str(row.get("parent", "")))
	parts.append("〔标记〕" + ("、".join(tags) if not tags.is_empty() else "—"))
	parts.append("〔演出〕" + str(row.get("note", "")))
	parts.append("〔素材〕" + str(row.get("file_path", "")) + "（成图待补）")
	_body.text = "\n".join(parts)


func _show_ending(row: Dictionary) -> void:
	var ss: Variant = _ss()
	var id := str(row.get("id", ""))
	var unlocked: bool = ss != null and ss.is_ending_triggered(id)
	var parts: Array[String] = []
	parts.append(str(row.get("name", "")) + ("（已解锁）" if unlocked else "（未解锁）"))
	parts.append("〔条件〕" + str(row.get("summary", "")))
	var ach := str(row.get("achievement_id", ""))
	parts.append("〔成就〕" + ach)
	var text: String = ss.ending_text(id) if ss != null else "（正文缺失）"
	parts.append("")
	parts.append(_clean_prose(text))
	_body.text = "\n".join(parts)
	_build_ending_choices(row)


## 天门问答最简选项面板：第 8 章完成后可选；选项回调 resolve_ending_choice。
func _build_ending_choices(row: Dictionary) -> void:
	# 清掉旧选项按钮
	for c in _choice_box.get_children():
		c.queue_free()
	var ss: Variant = _ss()
	_ending_result.visible = false
	if ss == null:
		return
	# 仅在结局页展示选项；第 8 章未完成时提示未到问答
	if not ss.is_chapter_completed("ch08"):
		_body.text += "\n\n" + _t("story.question_locked", "通关第 8 章后天门问答开放。")
		return
	var wake_btn := UiTheme.make_accent_button(_t("story.choice_wake", "醒来"), 20)
	wake_btn.pressed.connect(_on_ending_choice.bind("wake"))
	var stay_btn := UiTheme.make_button(_t("story.choice_stay", "留下"), 20)
	stay_btn.pressed.connect(_on_ending_choice.bind("stay"))
	var succeed_btn := UiTheme.make_button(_t("story.choice_succeed", "取代仙人"), 20)
	succeed_btn.pressed.connect(_on_ending_choice.bind("succeed"))
	_choice_box.add_child(wake_btn)
	_choice_box.add_child(stay_btn)
	_choice_box.add_child(succeed_btn)


func _on_ending_choice(choice: String) -> void:
	var ss: Variant = _ss()
	if ss == null:
		return
	var res: Dictionary = ss.resolve_ending_choice(choice)
	_ending_result.visible = true
	if bool(res.get("ok", false)):
		_ending_result.text = _t("story.ending_triggered", "结局已触发：") + " " + str(res.get("ending_id", ""))
	else:
		_ending_result.text = _t("story.ending_blocked", "条件未满足：") + " " + str(res.get("reason", ""))
	_refresh_list()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _prologue_mode:
		_prologue_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ev := event as InputEventKey
		if ev.is_action_pressed("pause") or ev.keycode == KEY_ESCAPE:
			if get_viewport() != null and get_viewport().is_input_handled():
				return
			get_viewport().set_input_as_handled()
			story_closed.emit()


func _prologue_input(event: InputEvent) -> void:
	var advance := false
	var back := false
	var skip := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance = true
	elif event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.is_action_pressed("pause") or k.keycode == KEY_ESCAPE:
			skip = true
		elif k.keycode in [KEY_SPACE, KEY_ENTER, KEY_F, KEY_RIGHT, KEY_D]:
			advance = true
		elif k.keycode in [KEY_LEFT, KEY_A]:
			back = true
	if skip:
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		skip_prologue()
	elif advance:
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		next_slide()
	elif back:
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		prev_slide()


## 正文去 Markdown 标题井号（RichTextLabel 未开 bbcode，不渲染 # 标记）
func _clean_prose(text: String) -> String:
	var out: Array[String] = []
	for line in text.split("\n"):
		var s := line.strip_edges()
		if s.begins_with("#"):
			s = s.lstrip("#").strip_edges()
		out.append(s)
	return "\n".join(out)


func _t(key: String, fallback: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt != null:
		return str(dt.call("t", key, fallback))
	return fallback
