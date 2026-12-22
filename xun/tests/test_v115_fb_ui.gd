## v1.15 试玩反馈本组 UI 修复测试（headless，不依赖场景节点接线）
## 覆盖：FB-001 下拉框漆器/鎏金风格、FB-002 主菜单设置入口复用共享面板、
##       FB-025 材料不足置灰并列出缺少材料/数量、FB-026 火候命中/失手反馈。
## 运行：$G --headless --path <xun> --script res://tests/test_v115_fb_ui.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _menu: Node
var _pause: Node
var _panel: Node


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("FAIL ", label)


func _run() -> void:
	_check("GameState 已就绪", _gs != null)
	if _gs == null:
		return
	_fb002_menu_settings()
	_fb001_option_style()
	_fb025_material_gate()
	_fb026_heat_feedback()


# ---- FB-002：主菜单设置入口复用共享 SettingsPanel ----

func _fb002_menu_settings() -> void:
	var menu_script := load("res://scripts/ui/main_menu.gd")
	_menu = menu_script.new()
	root.add_child(_menu)

	var settings_btn: Button = _menu.get("_settings_btn")
	_check("主菜单含「设置」按钮", settings_btn != null)
	var shared: Node = _menu.get("_settings")
	_check("主菜单挂共享设置面板", shared != null)
	var overlay: PanelContainer = _menu.get("_settings_overlay")
	_check("设置弹层存在", overlay != null)

	_menu.call("_on_settings_pressed")
	_check("点开设置弹层可见", overlay != null and overlay.visible)
	_menu.call("_on_settings_back")
	_check("返回后设置弹层关闭", overlay == null or not overlay.visible)

	var pause_script := load("res://scripts/ui/pause_menu.gd")
	_pause = pause_script.new()
	root.add_child(_pause)
	var pause_shared: Node = _pause.get("_settings")
	_check("暂停菜单复用同一份共享设置面板", pause_shared != null)


# ---- FB-001：OptionButton 本体与下拉 PopupMenu 套用漆器/鎏金主题 ----

func _fb001_option_style() -> void:
	var lang_btn: OptionButton = _menu.get("_lang_btn")
	_check("语言下拉框已构建", lang_btn != null)
	if lang_btn == null:
		return
	var popup: PopupMenu = lang_btn.get_popup()
	_check("下拉菜单 PopupMenu 存在", popup != null)
	_check("下拉框本体有鎏金描边样式", lang_btn.has_theme_stylebox_override("normal"))
	if popup != null:
		_check("下拉菜单有墨底描边样式", popup.has_theme_stylebox_override("panel"))
		_check("下拉菜单悬停项有样式", popup.has_theme_stylebox_override("hover"))


# ---- FB-025：材料不足置灰 + 列出缺少材料/数量；足量才允许开酿 ----

func _fb025_material_gate() -> void:
	# 清空背包材料（成品酒浊酒/青梅酿/高粱烧不算酿酒材料，不参与校验）
	_gs.materials.clear()
	var panel_script := load("res://scripts/ui/brewing_panel.gd")
	_panel = panel_script.new()
	root.add_child(_panel)
	_panel.call("open_panel")

	var btns := _select_buttons()
	var all_disabled := true
	for b in btns:
		if not (b as Button).disabled:
			all_disabled = false
	_check("无材料时配方全部置灰不可选", all_disabled)

	var labels: Array = _panel.get("_body").find_children("*", "Label", true, false)
	var shortfall_shown := false
	for l in labels:
		var text := str(l.text)
		if text.contains("0/2") or text.contains("0/1"):
			shortfall_shown = true
	_check("材料不足列出每种材料现有/需求数量", shortfall_shown)

	# 补足材料后重建设置页：浊酒配方应当可选
	for mat_id in ["jiu_zao", "dao_sui", "zhu_xie", "xiang_hui", "he_sha", "tie_xie", "shan_mao"]:
		_gs.materials[mat_id] = 2
	_panel.call("_refresh")
	var enabled := false
	for b in _select_buttons():
		if str(b.get_meta("wine_id", "")) == "zhuojiu" and not (b as Button).disabled:
			enabled = true
	_check("材料足量时配方可选", enabled)

	_panel.call("_on_select_button", "zhuojiu")
	var active: Dictionary = _gs.active_brew
	_check("足量材料允许封坛开酿", str(active.get("wine_id", "")) == "zhuojiu")


# ---- FB-026：火候停火命中/失手反馈 ----

func _fb026_heat_feedback() -> void:
	# 从发酵页推进到火候：歇一日×2 → 蒸馏 → 看火
	var brewing = _panel.get("_brewing")
	brewing.advance_day()
	brewing.advance_day()
	brewing.distill()
	_panel.set("_page", "heat")
	_panel.call("_refresh")

	_check("火候轨道已构建", _panel.get("_track") != null)
	var fb: Label = _panel.get("_feedback_label")
	_check("火候反馈标签已构建", fb != null)

	# 指针置中停火：命中黄区
	_panel.set("_cursor", 0.5)
	_panel.call("_on_confirm_heat")
	_check("正中黄区记为命中", _panel.get("_track") != null and _panel.get("_track").get("last_hit") == true)
	_check("停火给出命中文字反馈", fb != null and str(fb.text).length() > 0)

	# 指针偏出黄区停火：脱靶
	_panel.set("_cursor", 0.9)
	_panel.call("_on_confirm_heat")
	_check("偏出黄区记为失手", _panel.get("_track") != null and _panel.get("_track").get("last_hit") == false)


func _select_buttons() -> Array:
	var body: VBoxContainer = _panel.get("_body")
	return body.find_children("*", "Button", true, false) as Array


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
