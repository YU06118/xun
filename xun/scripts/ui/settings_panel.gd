## 共享设置面板（FB-002）：醉意滤镜强度 / 语言 / 画质 / 主音量 / 静音 / 环境音量。
## 从暂停菜单抽出，主菜单与暂停菜单各挂一份实例，设置逻辑只此一份：
## 语言/画质写 GameState.settings，音量/静音写 AudioManager，随后按当前状态回显。
## 不依赖场景节点；GameState / DataTables / AudioManager 缺失时静默回落。

class_name SettingsPanel
extends VBoxContainer

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

var _filter_slider: HSlider
var _filter_label: Label
var _filter_title: Label
var _lang_btn: OptionButton
var _lang_title: Label
var _quality_btn: OptionButton
var _quality_title: Label
var _volume_slider: HSlider
var _volume_label: Label
var _mute_btn: Button
var _volume_title: Label
var _ambient_slider: HSlider
var _ambient_label: Label
var _ambient_title: Label


func _ready() -> void:
	_build()


## 打开/刷新时把所有滑条与选项同步到 GameState / AudioManager 当前值。
func refresh() -> void:
	_refresh_filter()
	_refresh_volume()
	_refresh_l10n()


# ============================================================ 搭建

func _build() -> void:
	add_theme_constant_override("separation", 12)
	custom_minimum_size = Vector2(250, 0)

	# 醉意滤镜强度：0–100%，改后立即生效并随存档持久化
	var filter_box := VBoxContainer.new()
	filter_box.add_theme_constant_override("separation", 6)
	add_child(filter_box)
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

	# 语言切换（简中 / 繁中 / 英文 / 日文），写入 GameState.settings.language 随存档往返
	var lang_box := VBoxContainer.new()
	lang_box.add_theme_constant_override("separation", 6)
	add_child(lang_box)
	_lang_title = UiTheme.make_label(DataTables.t("settings.language", "语言"), 18, Color(UiTheme.GOLD, 0.9))
	lang_box.add_child(_lang_title)
	_lang_btn = OptionButton.new()
	_lang_btn.name = "LanguageSelect"
	_lang_btn.custom_minimum_size = Vector2(250, 44)
	for lang in GameState.LOCALES:
		_lang_btn.add_item(_locale_label(str(lang)), _lang_btn.item_count)
	_lang_btn.select(_locale_index(GameState.get_language()))
	_lang_btn.item_selected.connect(_on_language_selected)
	UiTheme.style_option_button(_lang_btn)
	lang_box.add_child(_lang_btn)

	# 画质三档（低/中/高），写入 GameState.settings.quality_tier 随存档往返
	var quality_box := VBoxContainer.new()
	quality_box.add_theme_constant_override("separation", 6)
	add_child(quality_box)
	_quality_title = UiTheme.make_label(DataTables.t("settings.quality", "画质"), 18, Color(UiTheme.GOLD, 0.9))
	quality_box.add_child(_quality_title)
	_quality_btn = OptionButton.new()
	_quality_btn.name = "QualitySelect"
	_quality_btn.custom_minimum_size = Vector2(250, 44)
	for tier in GameState.QUALITY_TIERS:
		_quality_btn.add_item(_quality_label(str(tier)), _quality_btn.item_count)
	_quality_btn.select(_quality_index(GameState.get_quality_tier()))
	_quality_btn.item_selected.connect(_on_quality_selected)
	UiTheme.style_option_button(_quality_btn)
	quality_box.add_child(_quality_btn)

	# 主音量滑条 + 静音开关；接口与持久化在 AudioManager，改动写入 GameState.settings
	var vol_box := VBoxContainer.new()
	vol_box.add_theme_constant_override("separation", 6)
	add_child(vol_box)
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
	restore_slider_input()


## 外层菜单把非按钮控件鼠标过滤置为忽略后，滑条需要恢复拖拽拦截。
func restore_slider_input() -> void:
	for s in [_filter_slider, _volume_slider, _ambient_slider]:
		if s != null:
			s.mouse_filter = Control.MOUSE_FILTER_STOP


# ============================================================ 滤镜

func _refresh_filter() -> void:
	if _filter_slider == null:
		return
	var gs := _node("/root/GameState")
	var scale: float = 1.0
	if gs != null and gs.has_method("get_intox_filter_scale"):
		scale = clampf(float(gs.call("get_intox_filter_scale")), 0.0, 1.0)
	_filter_slider.set_value_no_signal(roundf(scale * 100.0))
	_filter_label.text = "%d%%" % int(roundf(scale * 100.0))


func _on_filter_scale_changed(value: float) -> void:
	var scale: float = clampf(value / 100.0, 0.0, 1.0)
	var gs := _node("/root/GameState")
	if gs != null and gs.has_method("set_intox_filter_scale"):
		gs.call("set_intox_filter_scale", scale)
	_filter_label.text = "%d%%" % int(roundf(scale * 100.0))


# ============================================================ 音量 / 静音

func _refresh_volume() -> void:
	var am := _node("/root/AudioManager")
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
	var am := _node("/root/AudioManager")
	if am == null:
		return
	am.call("set_master_volume", clampf(value / 100.0, 0.0, 1.0))
	if _volume_label != null:
		_volume_label.text = "%d%%" % int(roundf(value))


func _on_ambient_changed(value: float) -> void:
	var am := _node("/root/AudioManager")
	if am == null:
		return
	am.call("set_ambient_volume", clampf(value / 100.0, 0.0, 1.0))
	if _ambient_label != null:
		_ambient_label.text = "%d%%" % int(roundf(value))


func _on_mute_toggled() -> void:
	var am := _node("/root/AudioManager")
	if am == null:
		return
	am.call("set_muted", not bool(am.call("is_muted")))
	_refresh_volume()


# ============================================================ 语言 / 画质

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
	var gs := _node("/root/GameState")
	if gs != null and gs.has_method("set_language"):
		gs.call("set_language", lang)
	var dt := _node("/root/DataTables")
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
	var gs := _node("/root/GameState")
	if gs != null and gs.has_method("set_quality_tier"):
		gs.call("set_quality_tier", tier)
	_refresh_l10n()


## 切换语言后刷新已构建的可见文案；未构建的控件在下次打开时用当前语言重建。
func _refresh_l10n() -> void:
	if _filter_title != null:
		_filter_title.text = DataTables.t("settings.intox_filter", "醉意滤镜强度")
	if _volume_title != null:
		_volume_title.text = DataTables.t("settings.master_volume", "主音量")
	if _ambient_title != null:
		_ambient_title.text = DataTables.t("settings.ambient_volume", "环境音量")
	if _mute_btn != null:
		var am0 := _node("/root/AudioManager")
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


# ============================================================ 取数

func _node(path: String) -> Node:
	var loop := Engine.get_main_loop()
	if loop == null or loop.root == null:
		return null
	return loop.root.get_node_or_null(path)
