class_name PauseMenu
extends CanvasLayer
## 暂停菜单（契约 4.4.4）：漆器面板 + 行楷标题 + 卷轴槽位卡片；继续、存档（5 槽列表）、回标题、退出游戏。
## 信号：resume_requested、saved(slot)、loaded(slot)、quit_to_title_requested、quit_game_requested。
## 方法：open()、close()、is_open()。
## 说明：契约要求"点槽位保存/读取"，这里定为：左键点击槽位 = 保存到该槽；右键槽位（或 Shift+点击）= 读取该槽；
##       槽位同时带两个显式小按钮「存 / 读」，避免误操作。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const SLOT_COUNT: int = 5

signal resume_requested
signal saved(slot: String)
signal loaded(slot: String)
signal story_requested
signal quit_to_title_requested
signal quit_game_requested

var _built: bool = false
var _root: Control
var _dim: ColorRect
var _slot_rows: Array = []      # [{button, save_btn, load_btn, info_label}]
var _status_label: Label
var _msg_label: Label
var _resume_btn: Button
var _title_btn: Button
var _quit_btn: Button
var _hint: Label
var _filter_slider: HSlider
var _filter_label: Label
var _lang_btn: OptionButton
var _lang_title: Label
var _quality_btn: OptionButton
var _quality_title: Label
var _title_label: Label
var _filter_title: Label
var _volume_slider: HSlider
var _volume_label: Label
var _mute_btn: Button
var _volume_title: Label
var _ambient_slider: HSlider
var _ambient_label: Label
var _ambient_title: Label


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	visible = false


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.name = "PauseRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.02, 0.022, 0.74)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	var panel: PanelContainer = UiTheme.make_decor_panel_container(Color(0.060, 0.056, 0.052, 0.96), Color(UiTheme.GOLD, 0.86), 38, 28)
	panel.name = "PausePanel"
	panel.custom_minimum_size = Vector2(1040, 0)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	# 标题
	var title_row := HBoxContainer.new()
	v.add_child(title_row)
	var title := UiTheme.make_title_label(DataTables.t("pause.title", "暂 停"), 46, UiTheme.GOLD_BRIGHT)
	_title_label = title
	title.name = "PauseTitle"
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color(UiTheme.INK, 0.85))
	title_row.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(sp)
	_status_label = UiTheme.make_label("", 19, Color(UiTheme.GOLD, 0.9))
	_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(_status_label)

	var sep := UiTheme.make_divider(0, Color(UiTheme.GOLD, 0.55), true)
	sep.custom_minimum_size = Vector2(0, 12)
	v.add_child(sep)

	# 三列：左=系统按钮，右=存档槽
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	v.add_child(cols)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	left.custom_minimum_size = Vector2(250, 0)
	cols.add_child(left)

	_resume_btn = UiTheme.make_accent_button(DataTables.t("pause.resume", "继续游戏"), 26)
	_resume_btn.name = "ResumeButton"
	_resume_btn.custom_minimum_size = Vector2(250, 60)
	_resume_btn.add_theme_color_override("font_color", UiTheme.GOLD)
	_resume_btn.pressed.connect(_on_resume_pressed)
	left.add_child(_resume_btn)

	var story_btn := UiTheme.make_button(DataTables.t("story.title", "剧情回望"), 22)
	story_btn.name = "StoryButton"
	story_btn.custom_minimum_size = Vector2(250, 50)
	story_btn.pressed.connect(_on_story_pressed)
	left.add_child(story_btn)

	_title_btn = UiTheme.make_button(DataTables.t("pause.back_to_title", "回到标题"), 22)
	_title_btn.name = "TitleButton"
	_title_btn.custom_minimum_size = Vector2(250, 50)
	_title_btn.pressed.connect(_on_title_pressed)
	left.add_child(_title_btn)

	_quit_btn = UiTheme.make_button(DataTables.t("pause.quit", "退出游戏"), 22)
	_quit_btn.name = "QuitButton"
	_quit_btn.custom_minimum_size = Vector2(250, 50)
	_quit_btn.pressed.connect(_on_quit_pressed)
	left.add_child(_quit_btn)

	# 醉意滤镜强度（M3-3）：0–100%，改后立即生效并随存档持久化
	var filter_box := VBoxContainer.new()
	filter_box.add_theme_constant_override("separation", 6)
	filter_box.custom_minimum_size = Vector2(250, 0)
	left.add_child(filter_box)
	_filter_title = UiTheme.make_label(DataTables.t("settings.intox_filter", "醉意滤镜强度"), 18, Color(UiTheme.GOLD, 0.9))
	filter_box.add_child(_filter_title)
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 10)
	filter_box.add_child(filter_row)
	_filter_slider = HSlider.new()
	_filter_slider.name = "FilterScaleSlider"
	_filter_slider.min_value = 0.0
	_filter_slider.max_value = 100.0
	_filter_slider.step = 1.0
	_filter_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_row.add_child(_filter_slider)
	_filter_label = UiTheme.make_label("100%", 18, UiTheme.MOON)
	_filter_label.custom_minimum_size = Vector2(56, 0)
	filter_row.add_child(_filter_label)
	_filter_slider.value_changed.connect(_on_filter_scale_changed)

	# M7：语言切换（简中 / 繁中 / 英文 / 日文），写入 GameState.settings.language 随存档往返
	var lang_box := VBoxContainer.new()
	lang_box.add_theme_constant_override("separation", 6)
	lang_box.custom_minimum_size = Vector2(250, 0)
	left.add_child(lang_box)
	_lang_title = UiTheme.make_label(DataTables.t("settings.language", "语言"), 18, Color(UiTheme.GOLD, 0.9))
	lang_box.add_child(_lang_title)
	_lang_btn = OptionButton.new()
	_lang_btn.name = "LanguageSelect"
	_lang_btn.custom_minimum_size = Vector2(250, 44)
	for lang in GameState.LOCALES:
		_lang_btn.add_item(_locale_label(str(lang)), _lang_btn.item_count)
	_lang_btn.select(_locale_index(GameState.get_language()))
	_lang_btn.item_selected.connect(_on_language_selected)
	lang_box.add_child(_lang_btn)

	# M7：画质三档（低/中/高），写入 GameState.settings.quality_tier 随存档往返
	var quality_box := VBoxContainer.new()
	quality_box.add_theme_constant_override("separation", 6)
	quality_box.custom_minimum_size = Vector2(250, 0)
	left.add_child(quality_box)
	_quality_title = UiTheme.make_label(DataTables.t("settings.quality", "画质"), 18, Color(UiTheme.GOLD, 0.9))
	quality_box.add_child(_quality_title)
	_quality_btn = OptionButton.new()
	_quality_btn.name = "QualitySelect"
	_quality_btn.custom_minimum_size = Vector2(250, 44)
	for tier in GameState.QUALITY_TIERS:
		_quality_btn.add_item(_quality_label(str(tier)), _quality_btn.item_count)
	_quality_btn.select(_quality_index(GameState.get_quality_tier()))
	_quality_btn.item_selected.connect(_on_quality_selected)
	quality_box.add_child(_quality_btn)

	# M7：主音量滑条 + 静音开关；接口与持久化在 AudioManager，改动写入 GameState.settings
	var vol_box := VBoxContainer.new()
	vol_box.add_theme_constant_override("separation", 6)
	vol_box.custom_minimum_size = Vector2(250, 0)
	left.add_child(vol_box)
	_volume_title = UiTheme.make_label(DataTables.t("settings.master_volume", "主音量"), 18, Color(UiTheme.GOLD, 0.9))
	vol_box.add_child(_volume_title)
	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 10)
	vol_box.add_child(vol_row)
	_volume_slider = HSlider.new()
	_volume_slider.name = "MasterVolumeSlider"
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 100.0
	_volume_slider.step = 1.0
	_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_row.add_child(_volume_slider)
	_volume_label = UiTheme.make_label("100%", 18, UiTheme.MOON)
	_volume_label.custom_minimum_size = Vector2(56, 0)
	vol_row.add_child(_volume_label)
	_volume_slider.value_changed.connect(_on_volume_changed)
	_mute_btn = UiTheme.make_button(DataTables.t("settings.muted", "静音"), 22)
	_mute_btn.name = "MuteToggle"
	_mute_btn.custom_minimum_size = Vector2(250, 44)
	_mute_btn.pressed.connect(_on_mute_toggled)
	vol_box.add_child(_mute_btn)

	_ambient_title = UiTheme.make_label(DataTables.t("settings.ambient_volume", "环境音量"), 18, Color(UiTheme.GOLD, 0.9))
	vol_box.add_child(_ambient_title)
	var amb_row := HBoxContainer.new()
	amb_row.add_theme_constant_override("separation", 10)
	vol_box.add_child(amb_row)
	_ambient_slider = HSlider.new()
	_ambient_slider.name = "AmbientVolumeSlider"
	_ambient_slider.min_value = 0.0
	_ambient_slider.max_value = 100.0
	_ambient_slider.step = 1.0
	_ambient_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amb_row.add_child(_ambient_slider)
	_ambient_label = UiTheme.make_label("70%", 18, UiTheme.MOON)
	_ambient_label.custom_minimum_size = Vector2(56, 0)
	amb_row.add_child(_ambient_label)
	_ambient_slider.value_changed.connect(_on_ambient_changed)

	_hint = UiTheme.make_label("左键槽位：保存\n右键槽位 / Shift+左键：读取\n也可用槽位右侧「存」「读」", 16, Color(UiTheme.MIST, 0.85))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(250, 0)
	left.add_child(_hint)
	var sp2 := Control.new()
	sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sp2)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var rhead := UiTheme.make_title_label("存档 · 5 个手动槽（自动存档另存）", 24, UiTheme.MOON)
	rhead.add_theme_constant_override("outline_size", 3)
	rhead.add_theme_color_override("font_outline_color", Color(UiTheme.INK, 0.8))
	right.add_child(rhead)

	for i in range(SLOT_COUNT):
		right.add_child(_build_slot_row(i + 1))

	_msg_label = UiTheme.make_label("", 19, UiTheme.GOLD)
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_label.custom_minimum_size = Vector2(0, 28)
	v.add_child(_msg_label)

	# 只有按钮拦截鼠标；文字/面板不拦截
	_ignore_mouse_except_buttons(_root)
	# 滑条需要接收拖拽，恢复鼠标过滤
	if _filter_slider != null:
		_filter_slider.mouse_filter = Control.MOUSE_FILTER_STOP
	if _volume_slider != null:
		_volume_slider.mouse_filter = Control.MOUSE_FILTER_STOP
	if _ambient_slider != null:
		_ambient_slider.mouse_filter = Control.MOUSE_FILTER_STOP


func _ignore_mouse_except_buttons(node: Node) -> void:
	if node != _root and node != _dim and node is Control and not (node is Button):
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse_except_buttons(child)


func _build_slot_row(slot_index: int) -> PanelContainer:
	var slot: String = "slot_%d" % slot_index
	var row_panel := PanelContainer.new()
	var rp_sb := UiTheme.make_sb(Color(0.038, 0.036, 0.034, 0.78), Color(UiTheme.GOLD, 0.34), 1, 6, 10, 8)
	rp_sb.border_width_left = 3
	rp_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	rp_sb.shadow_size = 5
	rp_sb.shadow_offset = Vector2(0, 2)
	row_panel.add_theme_stylebox_override("panel", rp_sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row_panel.add_child(row)

	var slot_btn := Button.new()
	slot_btn.name = "Slot%d" % slot_index
	UiTheme.style_button(slot_btn, 20, false, 54.0)
	slot_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_btn.custom_minimum_size = Vector2(0, 54)
	slot_btn.add_theme_stylebox_override("normal", UiTheme.make_sb(Color(0.075, 0.07, 0.065, 0.92), Color(UiTheme.GOLD, 0.36), 1, 6, 16, 8))
	slot_btn.add_theme_stylebox_override("hover", UiTheme.make_sb(Color(0.16, 0.13, 0.10, 0.96), UiTheme.GOLD, 1, 6, 16, 8))
	slot_btn.add_theme_stylebox_override("pressed", UiTheme.make_sb(Color(0.80, 0.65, 0.40, 0.92), UiTheme.GOLD_BRIGHT, 1, 6, 16, 8))
	slot_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	slot_btn.gui_input.connect(_on_slot_gui_input.bind(slot_index))
	slot_btn.pressed.connect(_on_slot_pressed.bind(slot_index))
	row.add_child(slot_btn)

	var save_btn := UiTheme.make_button("存", 19)
	save_btn.name = "Save%d" % slot_index
	save_btn.custom_minimum_size = Vector2(58, 46)
	save_btn.pressed.connect(_on_save_slot.bind(slot))
	row.add_child(save_btn)

	var load_btn := UiTheme.make_button("读", 19)
	load_btn.name = "Load%d" % slot_index
	load_btn.custom_minimum_size = Vector2(58, 46)
	load_btn.pressed.connect(_on_load_slot.bind(slot))
	row.add_child(load_btn)

	_slot_rows.append({"button": slot_btn, "save_btn": save_btn, "load_btn": load_btn, "slot": slot})
	return row_panel


# ============================================================ 对外接口

func open() -> void:
	_ensure_built()
	_refresh_slots()
	_refresh_status()
	_refresh_filter()
	_refresh_volume()
	_refresh_l10n()
	_set_message("")
	visible = true


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


## 刷新槽位摘要（外部读档后可调用）。
func refresh() -> void:
	_ensure_built()
	_refresh_slots()
	_refresh_status()
	_refresh_filter()
	_refresh_volume()


## 同步滑条与文案到 GameState 设置（读档/打开菜单时调用）。
func _refresh_filter() -> void:
	if _filter_slider == null:
		return
	var gs := get_node_or_null("/root/GameState")
	var scale: float = 1.0
	if gs != null and gs.has_method("get_intox_filter_scale"):
		scale = clampf(float(gs.call("get_intox_filter_scale")), 0.0, 1.0)
	_filter_slider.set_value_no_signal(roundf(scale * 100.0))
	_filter_label.text = "%d%%" % int(roundf(scale * 100.0))


func _on_filter_scale_changed(value: float) -> void:
	var scale: float = clampf(value / 100.0, 0.0, 1.0)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_intox_filter_scale"):
		gs.call("set_intox_filter_scale", scale)
	_filter_label.text = "%d%%" % int(roundf(scale * 100.0))


# ============================================================ 音量 / 静音（M7）

## 同步主音量滑条与静音按钮到 AudioManager 当前设置。
func _refresh_volume() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	var vol: float = clampf(float(am.call("get_master_volume")), 0.0, 1.0)
	var amb: float = clampf(float(am.call("get_ambient_volume")), 0.0, 1.0)
	var muted: bool = bool(am.call("is_muted"))
	if _volume_slider != null:
		_volume_slider.set_value_no_signal(roundf(vol * 100.0))
	if _volume_label != null:
		_volume_label.text = "%d%%" % int(roundf(vol * 100.0))
	if _ambient_slider != null:
		_ambient_slider.set_value_no_signal(roundf(amb * 100.0))
	if _ambient_label != null:
		_ambient_label.text = "%d%%" % int(roundf(amb * 100.0))
	if _mute_btn != null:
		_mute_btn.text = DataTables.t("settings.muted_on", "已静音") if muted else DataTables.t("settings.muted", "静音")


func _on_volume_changed(value: float) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	am.call("set_master_volume", clampf(value / 100.0, 0.0, 1.0))
	if _volume_label != null:
		_volume_label.text = "%d%%" % int(roundf(value))


func _on_ambient_changed(value: float) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	am.call("set_ambient_volume", clampf(value / 100.0, 0.0, 1.0))
	if _ambient_label != null:
		_ambient_label.text = "%d%%" % int(roundf(value))


func _on_mute_toggled() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	am.call("set_muted", not bool(am.call("is_muted")))
	_refresh_volume()


# ============================================================ 语言切换（M7）

func _locale_label(lang: String) -> String:
	match lang:
		"zh_CN": return DataTables.t("settings.lang_zh_CN", "简体中文")
		"zh_TW": return DataTables.t("settings.lang_zh_TW", "繁體中文")
		"en_US": return DataTables.t("settings.lang_en_US", "English")
		"ja_JP": return DataTables.t("settings.lang_ja_JP", "日本語")
		_: return lang


func _locale_index(lang: String) -> int:
	var idx: int = GameState.LOCALES.find(lang)
	return idx if idx >= 0 else 0


func _on_language_selected(idx: int) -> void:
	if idx < 0 or idx >= GameState.LOCALES.size():
		return
	var lang: String = str(GameState.LOCALES[idx])
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_language"):
		gs.call("set_language", lang)
	var dt := get_node_or_null("/root/DataTables")
	if dt != null and dt.has_method("set_locale"):
		dt.call("set_locale", lang)
	_refresh_l10n()


func _quality_label(tier: String) -> String:
	match tier:
		"low": return DataTables.t("settings.quality_low", "低")
		"high": return DataTables.t("settings.quality_high", "高")
		_: return DataTables.t("settings.quality_medium", "中")


func _quality_index(tier: String) -> int:
	var idx: int = GameState.QUALITY_TIERS.find(tier)
	return idx if idx >= 0 else 1


func _on_quality_selected(idx: int) -> void:
	if idx < 0 or idx >= GameState.QUALITY_TIERS.size():
		return
	var tier: String = str(GameState.QUALITY_TIERS[idx])
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("set_quality_tier"):
		gs.call("set_quality_tier", tier)
	_refresh_l10n()


## 切换语言后刷新已构建的可见文案；未构建的控件在下次打开时用当前语言重建。
func _refresh_l10n() -> void:
	if _title_label != null:
		_title_label.text = DataTables.t("pause.title", "暂 停")
	if _resume_btn != null:
		_resume_btn.text = DataTables.t("pause.resume", "继续游戏")
	if _title_btn != null:
		_title_btn.text = DataTables.t("pause.back_to_title", "回到标题")
	if _quit_btn != null:
		_quit_btn.text = DataTables.t("pause.quit", "退出游戏")
	if _filter_title != null:
		_filter_title.text = DataTables.t("settings.intox_filter", "醉意滤镜强度")
	if _volume_title != null:
		_volume_title.text = DataTables.t("settings.master_volume", "主音量")
	if _ambient_title != null:
		_ambient_title.text = DataTables.t("settings.ambient_volume", "环境音量")
	if _mute_btn != null:
		var am0 := get_node_or_null("/root/AudioManager")
		var muted0 := am0 != null and bool(am0.call("is_muted"))
		_mute_btn.text = DataTables.t("settings.muted_on", "已静音") if muted0 else DataTables.t("settings.muted", "静音")
	if _lang_btn != null:
		for i in GameState.LOCALES.size():
			_lang_btn.set_item_text(i, _locale_label(str(GameState.LOCALES[i])))
		_lang_btn.select(_locale_index(GameState.get_language()))
	if _lang_title != null:
		_lang_title.text = DataTables.t("settings.language", "语言")
	if _quality_title != null:
		_quality_title.text = DataTables.t("settings.quality", "画质")
	if _quality_btn != null:
		for i in GameState.QUALITY_TIERS.size():
			_quality_btn.set_item_text(i, _quality_label(str(GameState.QUALITY_TIERS[i])))
		_quality_btn.select(_quality_index(GameState.get_quality_tier()))


# ============================================================ 槽位逻辑

func _refresh_slots() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	for entry in _slot_rows:
		var idx: int = int(str(entry["slot"]).replace("slot_", ""))
		var slot: String = str(entry["slot"])
		var has_it: bool = false
		var info: String = "空槽"
		if sm != null:
			has_it = bool(sm.call("has_save_named", slot))
			if has_it:
				var sum_v: Variant = sm.call("slot_summary", slot)
				if sum_v is Dictionary:
					var sum: Dictionary = sum_v
					var saved_at: String = str(sum.get("saved_at", ""))
					var name_str: String = str(sum.get("name", ""))
					var chapter: int = int(sum.get("chapter", 1))
					var level: int = int(sum.get("level", 1))
					info = "%s　第%d章 · Lv.%d%s" % [saved_at, chapter, level, ("　" + name_str) if name_str != "" else ""]
		var btn: Button = entry["button"]
		btn.text = "　槽位 %d　%s" % [idx, info]
		btn.add_theme_color_override("font_color", UiTheme.MOON if has_it else Color(UiTheme.MIST, 0.75))
		var load_btn: Button = entry["load_btn"]
		load_btn.disabled = not has_it


func _refresh_status() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		_status_label.text = ""
		return
	var chapter: int = int(gs.current_chapter)
	var level: int = int(gs.level)
	var money: int = int(gs.flags.get("money", 0))
	_status_label.text = "第%d章 · Lv.%d · %d 文" % [chapter, level, money]


func _set_message(text: String, color: Color = Color("#B08D57")) -> void:
	if _msg_label == null:
		return
	_msg_label.text = text
	_msg_label.add_theme_color_override("font_color", color)


func _on_slot_gui_input(event: InputEvent, slot_index: int) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			_on_load_slot("slot_%d" % slot_index)
			if _root != null:
				_root.accept_event()
		# Shift+左键读取交由按钮的 pressed 回调统一处理（_on_slot_pressed），避免一次点击读两次


func _on_slot_pressed(slot_index: int) -> void:
	# 左键点击槽位 = 保存到该槽
	if Input.is_key_pressed(KEY_SHIFT):
		_on_load_slot("slot_%d" % slot_index)
		return
	_on_save_slot("slot_%d" % slot_index)


func _on_save_slot(slot: String) -> void:
	UiTheme.play_click(self)
	var sm := get_node_or_null("/root/SaveManager")
	if sm == null:
		_set_message("存档系统不可用", Color("#E07A6A"))
		return
	var ok: bool = bool(sm.call("save_game", slot))
	if ok:
		_set_message("已保存到 %s" % slot)
		_refresh_slots()
		saved.emit(slot)
	else:
		_set_message("保存失败：%s" % slot, Color("#E07A6A"))


func _on_load_slot(slot: String) -> void:
	UiTheme.play_click(self)
	var sm := get_node_or_null("/root/SaveManager")
	if sm == null:
		_set_message("存档系统不可用", Color("#E07A6A"))
		return
	if not bool(sm.call("has_save", slot)):
		_set_message("%s 是空槽，无法读取" % slot, Color("#E07A6A"))
		return
	var ok: bool = bool(sm.call("load_game", slot))
	if ok:
		_set_message("已读取 %s" % slot)
		_refresh_slots()
		_refresh_status()
		loaded.emit(slot)
	else:
		_set_message("读取失败：%s" % slot, Color("#E07A6A"))


func _on_resume_pressed() -> void:
	UiTheme.play_click(self)
	resume_requested.emit()


func _on_story_pressed() -> void:
	UiTheme.play_click(self)
	story_requested.emit()


func _on_title_pressed() -> void:
	UiTheme.play_click(self)
	quit_to_title_requested.emit()


func _on_quit_pressed() -> void:
	UiTheme.play_click(self)
	quit_game_requested.emit()


## PauseMenu 不自行处理 Esc（由 Main 统一处理）；关闭面板时清掉提示。
func _on_visibility_changed() -> void:
	if not visible:
		_set_message("")
