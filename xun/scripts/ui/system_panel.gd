class_name SystemPanel
extends CanvasLayer
## 系统面板（契约 4.4.2 / 计划书 5.3）：五页签「属性境界 / 任务 / 成就 / 图鉴 / 规矩」。
## 漆器大面板（双线金框 + 四角回纹 + 渐变暗影）、页签带金底水墨切换、卡片纸纹底与语义色边框、属性页数值条。
## Tab 键由 Main 调用 toggle()；open()、close()、is_open()。全部代码构建，不依赖 tscn。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const TABS: Array = ["属性境界", "任务", "成就", "图鉴", "规矩", "天赋", "技能", "装备法宝"]
const TAB_ATTR: int = 0
const TAB_QUEST: int = 1
const TAB_ACHIEVE: int = 2
const TAB_CODEX: int = 3
const TAB_RULES: int = 4
const TAB_TALENT: int = 5
const TAB_SKILL: int = 6
const TAB_EQUIP: int = 7

const MARK_ORDER: Array = ["unverified", "doubt", "followed", "crossed"]
const MARK_LABELS: Dictionary = {
	"unverified": "未验证",
	"doubt": "存疑",
	"followed": "照做",
	"crossed": "已划掉",
}
const GENDER_NAMES: Dictionary = {"male": "男", "female": "女"}
const ORIGIN_NAMES: Dictionary = {
	"village": "村里人家",
	"fallen": "没落世家",
	"orphan": "孤儿",
	"scholar": "书香门第",
	"awakener": "醒者的后手",
}
const SECT_NAMES: Dictionary = {"sword": "剑修", "wine": "酒修", "body": "体修", "occult": "旁门"}
const ABILITY_NAMES: Dictionary = {
	"double_jump": "二段跳",
	"wine_sense": "酒气感知",
	"yin_yang_eyes": "阴阳眼",
	"bullet_time": "子弹时间",
	"ultimate_1": "本派大招·一",
	"ultimate_2": "本派大招·二",
	"ultimate_3": "本派大招·三",
	"ultimate_4": "本派大招·四",
}
const QUEST_TYPE_NAMES: Dictionary = {"main": "主线", "side": "支线", "bounty": "悬赏"}
const ACHIEVE_CATEGORIES: Array = [
	{"id": "chapter", "name": "章节"},
	{"id": "combat", "name": "战斗"},
	{"id": "explore", "name": "探索"},
	{"id": "wine", "name": "酒意"},
	{"id": "system", "name": "系统"},
]
const BOSS_LOCK_COLOR := Color("#E8C860")
const WARN_COLOR := Color("#E07A6A")

## 原文标签：标注为「已划掉」时在文字上画一条删除线。
class RuleTextLabel extends Label:
	var struck: bool = false

	func _draw() -> void:
		# Label 不暴露父类 _draw 可调用；只追加删除线，文字本体由引擎绘制。
		if not struck:
			return
		var y: float = size.y * 0.5
		draw_line(Vector2(0.0, y), Vector2(size.x, y), Color(0.91, 0.894, 0.847, 0.75), 2.5)

signal tab_changed(tab_index: int)
signal opened
signal closed
## M5-S5：请求打开副玩法总面板（Main 收到后切 MINIGAME 状态）
signal minigame_open_requested

var _built: bool = false
var _is_open: bool = false
var _current_tab: int = 0
var _signals_connected: bool = false
var _rebuilding: bool = false
var _dirty: bool = false
var _rebuild_cooldown: float = 0.0

var _root: Control
var _panel: PanelContainer
var _tab_buttons: Array = []
var _scroll: ScrollContainer
var _content: VBoxContainer
var _ret_label: Label = null
## M4-3：满员替换流程中待换上的天赋 id（空串表示未进入替换选择）
var _replace_pick: String = ""
## M4-3：最近一次选择/替换结果提示（失败原因或成功文案）
var _talent_status: String = ""
## M4-3：上一次结果是否成功（成功金 / 失败红）
var _talent_status_ok: bool = false
## M4-5：技能页结果提示与成功标记
var _skill_status: String = ""
var _skill_status_ok: bool = false
## M4-4：突破提交结果提示（成功金 / 失败红）
var _breakthrough_status: String = ""
var _breakthrough_status_ok: bool = false
## M4-4：突破确认弹窗节点与闸门回执缓存
var _breakthrough_overlay: Control = null
var _breakthrough_ready_info: Dictionary = {}
## M4-6：装备/法宝操作结果提示（成功金 / 失败红）
var _equip_status: String = ""
var _equip_status_ok: bool = false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	_connect_signals()
	visible = false


# ============================================================ 构建骨架

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.name = "SystemPanelRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# 半透明墨黑遮罩 + 暗角压边
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.026, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var shade := PanelShade.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 132)
	margin.add_theme_constant_override("margin_right", 132)
	margin.add_theme_constant_override("margin_top", 64)
	margin.add_theme_constant_override("margin_bottom", 64)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(margin)

	_panel = UiTheme.make_decor_panel_container(Color(0.062, 0.058, 0.055, 0.96), Color(UiTheme.GOLD, 0.86), 34, 26)
	_panel.name = "SystemPanelBody"
	margin.add_child(_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_panel.add_child(v)

	# 标题行
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	var title := UiTheme.make_title_label("系 统 面 板", 40, UiTheme.GOLD_BRIGHT)
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color(UiTheme.INK, 0.85))
	head.add_child(title)
	var quote := UiTheme.make_label("菸劇：账本都在这，真假自己掂量。", 19, Color(UiTheme.MIST, 0.92))
	quote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quote.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(quote)
	var mg_btn := UiTheme.make_button(DataTables.t("mg.hub.entry", "酒肆小游戏"), 18)
	mg_btn.name = "MinigameEntry"
	mg_btn.custom_minimum_size = Vector2(150, 40)
	mg_btn.pressed.connect(func(): minigame_open_requested.emit())
	head.add_child(mg_btn)
	var close_btn := UiTheme.make_button("关闭（Esc）", 18)
	close_btn.name = "CloseButton"
	close_btn.custom_minimum_size = Vector2(150, 40)
	close_btn.pressed.connect(close)
	head.add_child(close_btn)

	# 页签行
	var tab_div := UiTheme.make_divider(0, Color(UiTheme.GOLD, 0.5), true)
	tab_div.custom_minimum_size = Vector2(0, 10)
	v.add_child(tab_div)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	v.add_child(tab_row)
	for i in range(TABS.size()):
		var tb := Button.new()
		tb.name = "Tab%d" % i
		var tab_text := str(TABS[i])
		if i == TAB_EQUIP:
			tab_text = DataTables.t("panel.tab_equip", tab_text)
		tb.text = tab_text
		UiTheme.style_button(tb, 24, false, 50.0)
		tb.custom_minimum_size = Vector2(176, 50)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(_on_tab_pressed.bind(i))
		tab_row.add_child(tb)
		_tab_buttons.append(tb)

	var sep := UiTheme.make_divider(0, Color(UiTheme.GOLD, 0.55), true)
	sep.custom_minimum_size = Vector2(0, 12)
	v.add_child(sep)

	# 内容滚动区
	_scroll = ScrollContainer.new()
	_scroll.name = "ContentScroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.custom_minimum_size = Vector2(0, 200)
	v.add_child(_scroll)

	_content = VBoxContainer.new()
	_content.name = "Content"
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	_scroll.add_child(_content)

	# 底部提示
	var footer := UiTheme.make_label("Tab / Esc 关闭　·　规矩页可点选标注，系统不替你判真假", 16, Color(UiTheme.MIST, 0.72))
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(footer)


## 面板后方的暗角/墨晕压边层（纯自绘）。
class PanelShade extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 8.0 or h < 8.0:
			return
		for i in range(10):
			var t: float = float(i) / 10.0
			var band: float = minf(w, h) * 0.03
			var a: float = 0.30 * (1.0 - t) * (1.0 - t)
			draw_rect(Rect2(i * band, i * band, w - 2.0 * i * band, h - 2.0 * i * band), Color(0.0, 0.0, 0.0, a), false, band + 1.0)
		# 顶部与底部细金线，呼应漆器边框
		draw_rect(Rect2(0.0, 0.0, w, 2.0), Color(0.45, 0.36, 0.22, 0.35))
		draw_rect(Rect2(0.0, h - 2.0, w, 2.0), Color(0.45, 0.36, 0.22, 0.35))


func _refresh_tab_styles() -> void:
	for i in range(_tab_buttons.size()):
		var tb: Button = _tab_buttons[i]
		var selected: bool = i == _current_tab
		UiTheme.style_button(tb, 24, selected, 50.0)
		if selected:
			tb.add_theme_color_override("font_color", UiTheme.INK_DEEP)
			tb.add_theme_color_override("font_hover_color", UiTheme.INK_DEEP)
			tb.add_theme_color_override("font_pressed_color", UiTheme.INK_DEEP)
			tb.add_theme_color_override("font_outline_color", Color(1.0, 0.94, 0.82, 0.35))
			var sel_n := UiTheme.make_sb(Color(0.80, 0.65, 0.40, 0.96), UiTheme.GOLD_BRIGHT, 2, 6, 14, 8)
			sel_n.border_width_top = 3
			sel_n.border_width_bottom = 2
			sel_n.shadow_color = Color(0.85, 0.68, 0.40, 0.30)
			sel_n.shadow_size = 8
			sel_n.shadow_offset = Vector2(0, 0)
			tb.add_theme_stylebox_override("normal", sel_n)
			tb.add_theme_stylebox_override("hover", sel_n)
			tb.add_theme_stylebox_override("pressed", sel_n)
			tb.add_theme_stylebox_override("disabled", sel_n)
		else:
			tb.add_theme_color_override("font_color", UiTheme.MOON)
			tb.add_theme_color_override("font_hover_color", UiTheme.GOLD_BRIGHT)
			tb.add_theme_color_override("font_pressed_color", UiTheme.INK_DEEP)
			var ns := UiTheme.make_sb(Color(0.075, 0.072, 0.068, 0.90), Color(UiTheme.GOLD, 0.38), 2, 6, 14, 8)
			ns.border_width_bottom = 2
			tb.add_theme_stylebox_override("normal", ns)
			tb.add_theme_stylebox_override("hover", UiTheme.make_sb(Color(0.17, 0.13, 0.10, 0.96), UiTheme.GOLD, 2, 6, 14, 8))
			tb.add_theme_stylebox_override("pressed", UiTheme.make_sb(Color(UiTheme.GOLD, 0.9), UiTheme.GOLD_BRIGHT, 2, 6, 14, 8))


# ============================================================ 对外接口

func open() -> void:
	_ensure_built()
	_is_open = true
	visible = true
	# 重开面板不回显上一次的失败 / 成功瞬态反馈
	clear_breakthrough_status()
	_dirty = false
	_refresh_tab_styles()
	_rebuild(true)
	UiTheme.play_ui_sfx(self, "sfx_ui_panel_open", -8.0)
	opened.emit()


func close() -> void:
	if not _is_open:
		visible = false
		return
	_is_open = false
	visible = false
	UiTheme.play_ui_sfx(self, "sfx_ui_panel_close", -8.0)
	_close_breakthrough_confirm()
	closed.emit()


func toggle() -> void:
	if _is_open:
		close()
	else:
		open()


func is_open() -> bool:
	return _is_open


## 切换到指定页签（0..4）。
func set_tab(tab_index: int) -> void:
	_current_tab = clampi(tab_index, 0, TABS.size() - 1)
	_refresh_tab_styles()
	if _is_open:
		_rebuild(true)


## 强制刷新当前页内容。
func refresh() -> void:
	if _is_open:
		_rebuild(false)


# ============================================================ 信号

func _connect_signals() -> void:
	if _signals_connected:
		return
	_signals_connected = true
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		for sig_name in ["intox_changed", "hp_changed", "mp_changed", "state_changed", "level_changed", "realm_changed", "attr_points_changed", "attrs_changed"]:
			_connect_node_signal(gs, str(sig_name), Callable(self, "_on_generic_signal"))
		_connect_node_signal(gs, "breakthrough_cooldown_cleared", Callable(self, "_on_breakthrough_cooldown_cleared"))
	var qm := get_node_or_null("/root/QuestManager")
	if qm != null:
		for sig_name in ["quest_started", "step_done", "quest_completed", "tracker_changed"]:
			_connect_node_signal(qm, str(sig_name), Callable(self, "_on_key_signal"))
	var rm := get_node_or_null("/root/RuleManager")
	if rm != null:
		_connect_node_signal(rm, "rule_collected", Callable(self, "_on_generic_signal"))
		_connect_node_signal(rm, "marks_cleared", Callable(self, "_on_generic_signal"))
		_connect_node_signal(rm, "mark_added", Callable(self, "_on_generic_signal"))


func _connect_node_signal(node: Node, sig: String, handler: Callable) -> void:
	if node == null or not node.has_signal(sig):
		return
	if not node.is_connected(sig, handler):
		node.connect(sig, handler)


## 通用刷新入口：带默认值可接收 0–4 个信号参数（不绑定参数，绑定会排在信号参数之后造成错位）。
func _on_generic_signal(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
	if _is_open:
		_dirty = true


## 冷却被战斗结算解除：清理上一次失败反馈，避免旧红文案残留（信号驱动，规则层不依赖 UI）
func _on_breakthrough_cooldown_cleared(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
	clear_breakthrough_status()
	if _is_open:
		_dirty = false
		_rebuild(false)


func _on_key_signal(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
	if _is_open:
		_dirty = true
		_rebuild_cooldown = 0.0


func _on_mark_changed(_rule_id: Variant = null, _mark: Variant = null) -> void:
	if _is_open and _current_tab == TAB_RULES:
		_dirty = true
		_rebuild_cooldown = 0.0


func _process(delta: float) -> void:
	# 节流重绘：GameState 醉意消退会每帧发 intox_changed，不能每帧重建整页节点。
	if _is_open and _dirty and not _rebuilding:
		_rebuild_cooldown -= delta
		if _rebuild_cooldown <= 0.0:
			_dirty = false
			_rebuild(false)
			_rebuild_cooldown = 0.25
	elif _rebuild_cooldown > 0.0:
		_rebuild_cooldown -= delta
	# 规矩页顶部报应倒计时逐帧更新
	if _is_open and _current_tab == TAB_RULES and _ret_label != null and is_instance_valid(_ret_label):
		_update_ret_label()


func _on_tab_pressed(tab_index: int) -> void:
	UiTheme.play_ui_sfx(self, "sfx_ui_tab_switch", -8.0)
	if _current_tab == tab_index:
		return
	_current_tab = tab_index
	_refresh_tab_styles()
	_rebuild(true)
	tab_changed.emit(tab_index)


# ============================================================ 重绘入口

func _rebuild(reset_scroll: bool) -> void:
	if not _built:
		return
	_rebuilding = true
	_ret_label = null
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_refresh_tab_styles()
	match _current_tab:
		TAB_ATTR:
			_build_attr_tab()
		TAB_QUEST:
			_build_quest_tab()
		TAB_ACHIEVE:
			_build_achievement_tab()
		TAB_CODEX:
			_build_codex_tab()
		TAB_RULES:
			_build_rules_tab()
		TAB_TALENT:
			_build_talent_tab()
		TAB_SKILL:
			_build_skill_tab()
		TAB_EQUIP:
			_build_equipment_tab()
	if reset_scroll:
		_scroll.set_deferred("scroll_vertical", 0)
	_rebuilding = false


# ============================================================ 小控件

func _section_title(text: String, color: Color = UiTheme.GOLD) -> Label:
	var l := UiTheme.make_title_label(text, 28, color)
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_outline_color", Color(UiTheme.INK, 0.8))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 2)
	_content.add_child(sp)
	_content.add_child(l)
	var line := UiTheme.make_divider(0, Color(color, 0.62), true)
	line.custom_minimum_size = Vector2(0, 12)
	_content.add_child(line)
	return l


func _body_label(text: String, size: int = 20, color: Color = UiTheme.MOON) -> Label:
	var l := UiTheme.make_label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(l)
	return l


func _card(border: Color = Color(UiTheme.GOLD, 0.35), bg: Color = Color(0.03, 0.03, 0.03, 0.6)) -> VBoxContainer:
	var v: VBoxContainer = UiTheme.make_card(_content, border, bg, 20, 14)
	return v


func _pair_label(parent: Node, key: String, value: String) -> void:
	var k := UiTheme.make_label(key, 19, UiTheme.MIST)
	k.custom_minimum_size = Vector2(104, 0)
	parent.add_child(k)
	var val := UiTheme.make_label(value, 21, UiTheme.MOON)
	val.add_theme_font_override("font", UiTheme.font_bold())
	val.custom_minimum_size = Vector2(250, 0)
	val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(val)


# ============================================================ 页签：属性境界

func _build_attr_tab() -> void:
	var gs := get_node_or_null("/root/GameState")
	var level: int = 1
	var realm_text: String = "—"
	var stage_text: String = "—"
	var exp_text: String = "0"
	var budget_text: String = "0"
	var hp_text: String = "0 / 0"
	var mp_text: String = "0 / 0"
	var atk_raw: Variant = 0
	var def_raw: Variant = 0
	var spd_raw: Variant = 0
	var crit_raw: Variant = 0.0
	var dodge_raw: Variant = 0.0
	var points_raw: Variant = 0
	var money_raw: Variant = 0
	var attrs: Dictionary = {}
	var base: Dictionary = {}
	var intox: float = 0.0
	var intox_tier_name: String = "—"
	var affinity_tier: String = "—"
	var bonuses: Dictionary = {}
	if gs != null:
		level = int(gs.level)
		realm_text = str(gs.realm)
		stage_text = str(gs.sub_stage())
		exp_text = _fmt_raw(gs.exp)
		budget_text = _fmt_raw(gs.exp_budget())
		hp_text = "%s / %s" % [_fmt_raw(gs.hp), _fmt_raw(gs.max_hp)]
		mp_text = "%s / %s" % [_fmt_raw(gs.mp), _fmt_raw(gs.max_mp)]
		atk_raw = gs.attack
		def_raw = gs.defense
		spd_raw = gs.speed
		crit_raw = gs.crit_rate
		dodge_raw = gs.dodge_rate
		points_raw = gs.attr_points
		money_raw = gs.flags.get("money", 0)
		attrs = gs.attrs
		base = gs.base_attrs()
		intox = float(gs.intox)
		var tier: int = int(gs.intox_tier())
		var names: Array = ["清醒", "微醺", "半醉", "大醉", "醉生"]
		intox_tier_name = str(names[clampi(tier, 0, names.size() - 1)])
		if gs.has_method("affinity_tier"):
			affinity_tier = str(gs.call("affinity_tier"))
		bonuses = {
			"attack_pct": (gs.intox_atk_mult() - 1.0) * 100.0,
			"crit": gs.intox_crit_add() * 100.0,
		}

	_section_title("属性境界")

	# 基础档案（漆器卡片内两列键值对）
	var info_card := _card(Color(UiTheme.GOLD, 0.40), Color(0.045, 0.043, 0.040, 0.72))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 10)
	info_card.add_child(grid)

	var name_text: String = "逐火者"
	var pairs: Array = [
		["姓名", name_text],
		["境界", realm_text],
		["小阶", stage_text],
		["等级", "Lv.%d" % level],
		["本级经验", "%s / %s" % [exp_text, budget_text]],
		["生命", hp_text],
		["灵力", mp_text],
		["醉意", "%d（%s）" % [int(round(intox)), intox_tier_name]],
		["攻击", _fmt_raw(atk_raw)],
		["防御", _fmt_raw(def_raw)],
		["速度", _fmt_raw(spd_raw)],
		["暴击", _fmt_percent(crit_raw, true)],
		["闪避", _fmt_percent(dodge_raw, true)],
		["可用属性点", _fmt_raw(points_raw)],
		["浮生钱", _fmt_raw(money_raw)],
		["系统好感", affinity_tier],
	]
	for i in range(0, pairs.size(), 2):
		_pair_label(grid, str(pairs[i][0]), str(pairs[i][1]))
		if i + 1 < pairs.size():
			_pair_label(grid, str(pairs[i + 1][0]), str(pairs[i + 1][1]))
		else:
			_pair_label(grid, "", "")

	# M4-4：大境界突破区块（条件闸门 / 成功率 / 材料 / 按钮态）
	_build_breakthrough_card(gs)

	# 基准三围（按等级/境界，未叠加自由属性点；生命/灵力/攻击/防御/速度/暴击/闪避）
	_section_title("基准三围 · 按等级", UiTheme.TEAL)
	var base_card := _card(Color(UiTheme.GOLD, 0.30), Color(0.04, 0.04, 0.038, 0.66))
	var base_grid := GridContainer.new()
	base_grid.columns = 4
	base_grid.add_theme_constant_override("h_separation", 22)
	base_grid.add_theme_constant_override("v_separation", 10)
	base_card.add_child(base_grid)
	var base_pairs: Array = [
		["基准生命", _fmt_raw(base.get("hp", 0.0))],
		["基准灵力", _fmt_raw(base.get("mp", 0.0))],
		["基准攻击", _fmt_raw(base.get("atk", 0.0))],
		["基准防御", _fmt_raw(base.get("def", 0.0))],
		["基准速度", _fmt_raw(base.get("speed", 0.0))],
		["基准暴击", _fmt_percent(float(base.get("crit", 0.0)), true)],
		["基准闪避", _fmt_percent(float(base.get("dodge", 0.0)), true)],
	]
	for i in range(0, base_pairs.size(), 2):
		_pair_label(base_grid, str(base_pairs[i][0]), str(base_pairs[i][1]))
		if i + 1 < base_pairs.size():
			_pair_label(base_grid, str(base_pairs[i + 1][0]), str(base_pairs[i + 1][1]))
		else:
			_pair_label(base_grid, "", "")

	# 属性加点：七项基础可加点（真实按钮），四项进阶 + 四项特色只读（M4-2 表41）
	_build_attr_allocation(gs, int(points_raw))

	# 醉意档位与加成
	_section_title("醉意 · 当前档位", Color("#D0A070"))
	var tier_card := _card(Color(UiTheme.WINE, 0.55), Color(0.06, 0.04, 0.04, 0.72))
	var tier_bar := TierMeter.new()
	tier_bar.value = clampf(intox, 0.0, 100.0)
	tier_bar.custom_minimum_size = Vector2(0, 30)
	tier_card.add_child(tier_bar)
	var tier_line: String = "档位：%s　｜　醉意值：%d / 100" % [intox_tier_name, int(round(intox))]
	var tl := UiTheme.make_label(tier_line, 21, UiTheme.MOON)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_card.add_child(tl)
	var atk_pct: float = _to_float(bonuses.get("attack_pct", 0.0), 0.0)
	var crit_add: float = _to_float(bonuses.get("crit", 0.0), 0.0)
	var bonus_text: String = "当前加成：攻击 +%d%%　暴击 +%d%%" % [int(round(atk_pct)), int(round(crit_add))]
	if is_zero_approx(atk_pct) and is_zero_approx(crit_add):
		bonus_text = "当前加成：无（清醒）"
	var bl := UiTheme.make_label(bonus_text, 19, UiTheme.MIST)
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_card.add_child(bl)
	var tkl := UiTheme.make_label("档位刻度：清醒 0–19　微醺 20–39　半醉 40–59　大醉 60–84　醉生 85–100", 16, Color(UiTheme.MIST, 0.8))
	tkl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tkl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tier_card.add_child(tkl)

	# 已解锁能力
	_section_title("已解锁能力", UiTheme.TEAL)
	var abilities: Array = []
	if gs != null:
		var av: Variant = gs.get("unlocked_abilities")
		if av is Array:
			abilities = av
	if abilities.is_empty():
		_body_label("（尚未解锁任何能力）", 20, UiTheme.MIST)
	else:
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		flow.add_theme_constant_override("v_separation", 8)
		_content.add_child(flow)
		for ab in abilities:
			var ab_id: String = str(ab)
			var ab_name: String = str(ABILITY_NAMES.get(ab_id, ab_id))
			var chip := PanelContainer.new()
			var chip_sb := UiTheme.make_sb(Color(0.10, 0.16, 0.17, 0.92), Color(UiTheme.TEAL, 0.85), 1, 14, 16, 6)
			chip_sb.border_width_bottom = 2
			chip.add_theme_stylebox_override("panel", chip_sb)
			var chip_l := UiTheme.make_label(ab_name, 20, UiTheme.MOON)
			chip.add_child(chip_l)
			flow.add_child(chip)


# ============================================================ M4-4 大境界突破区

## 突破区块：当前境 → 目标境、成功率（含悟性加成）、材料需求 vs 持有量、按钮态与拒绝原因。
## 展示信息直接读境界行 / 材料映射 / 成功率，不依赖闸门回执（闸门拒绝时仍展示目标境、成功率与材料）；
## 按钮态复用既有漆器金框主题，不出现默认灰黑控件。
func _build_breakthrough_card(gs: Node) -> void:
	var ready: Dictionary = {}
	if gs != null:
		ready = gs.breakthrough_ready()
	var reason: String = str(ready.get("reason", "not_ready"))
	var can_ok: bool = bool(ready.get("ok", false))
	var realm_text: String = str(gs.realm) if gs != null else "—"

	# 展示用数据：境界行 / 目标境 / 材料映射 / 成功率（与闸门回执解耦）
	var row: Dictionary = {}
	var next_realm: String = ""
	var req: Dictionary = {}
	var rate: float = 0.0
	if gs != null:
		row = gs.realm_system.realm_row(realm_text)
		if not row.is_empty():
			next_realm = str(row.get("break_to", ""))
			req = gs.realm_system.breakthrough_materials(gs)
			rate = gs.realm_system.breakthrough_success_rate(gs)

	_section_title(DataTables.t("attr.breakthrough_title", "大境界突破"), UiTheme.GOLD)
	var card := _card(Color(UiTheme.GOLD, 0.38), Color(0.045, 0.043, 0.040, 0.70))

	if reason == "no_next_realm" or (next_realm == "" and row.is_empty()):
		var end_l := UiTheme.make_label(DataTables.t("attr.breakthrough_max_realm", "已至终境，无可突破"), 20, UiTheme.MIST)
		end_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(end_l)
		return

	# 当前境 → 目标境
	var route := HBoxContainer.new()
	route.add_theme_constant_override("separation", 12)
	card.add_child(route)
	var from_l := UiTheme.make_label(realm_text, 22, UiTheme.MOON)
	from_l.add_theme_font_override("font", UiTheme.font_bold())
	route.add_child(from_l)
	var arrow_l := UiTheme.make_label("→", 22, UiTheme.GOLD_BRIGHT)
	route.add_child(arrow_l)
	var to_l := UiTheme.make_label(next_realm, 22, UiTheme.GOLD_BRIGHT)
	to_l.add_theme_font_override("font", UiTheme.font_bold())
	route.add_child(to_l)

	# 成功率：首次教学突破「天机必成」；其余显示百分比 + 悟性加成
	var rate_text: String
	if realm_text == "一酌":
		rate_text = DataTables.t("attr.breakthrough_rate_first", "天机必成")
	else:
		var bonus: float = 0.0
		if gs != null and gs.stats_system != null:
			bonus = gs.stats_system.insight_breakthrough_bonus(gs)
		if bonus > 0.0001:
			rate_text = DataTables.t("attr.breakthrough_rate", "成功率 {rate}%").replace("{rate}", str(int(round(rate * 100.0))))
			rate_text += "（" + DataTables.t("attr.breakthrough_rate_insight", "悟性 +{bonus}%")\
				.replace("{bonus}", str(int(round(bonus * 100.0)))) + "）"
		else:
			rate_text = DataTables.t("attr.breakthrough_rate", "成功率 {rate}%").replace("{rate}", str(int(round(rate * 100.0))))
	var rate_l := UiTheme.make_label(rate_text, 21, UiTheme.MOON)
	rate_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(rate_l)

	# 材料需求 vs 持有量；不足项标语义色；映射缺省提示兜底说明
	if req.is_empty():
		var miss_l := UiTheme.make_label(DataTables.t("attr.breakthrough_missing_note", "材料清单未定稿，默认不校验材料"), 18, UiTheme.MIST)
		miss_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(miss_l)
	else:
		var mat_head := UiTheme.make_label(DataTables.t("attr.breakthrough_materials", "突破材料"), 18, UiTheme.MIST)
		card.add_child(mat_head)
		for mat_id in req:
			var need: int = int(req[mat_id])
			var held: int = gs.material_count(str(mat_id)) if gs != null else 0
			var name := _material_name(str(mat_id))
			var held_text: String = DataTables.t("attr.breakthrough_held", "持有 {held}/{need}")\
				.replace("{held}", str(held)).replace("{need}", str(need))
			var mat_l := UiTheme.make_label("· %s　%s" % [name, held_text], 19,
				WARN_COLOR if held < need else Color(UiTheme.MOON, 0.92))
			mat_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(mat_l)

	# 操作行：可突破 → 可用；拒绝态禁用并写明原因（原因独占一行，避免挤压成竖排）
	var op_row := HBoxContainer.new()
	op_row.add_theme_constant_override("separation", 14)
	card.add_child(op_row)
	var btn_text := DataTables.t("attr.breakthrough_btn", "突破")
	var btn := UiTheme.make_button(btn_text, 18)
	btn.name = "BreakthroughBtn"
	btn.custom_minimum_size = Vector2(176, 40)
	btn.disabled = not can_ok
	btn.pressed.connect(_on_breakthrough_pressed)
	op_row.add_child(btn)

	var reason_l := ""
	# 成功反馈优先：新境未满级的红色原因不与金色成功文案叠显；失败冷却原因仍保留
	if not can_ok and not _breakthrough_status_ok:
		match reason:
			"not_ready":
				var cap: int = gs.realm_level_cap() if gs != null else 0
				reason_l = DataTables.t("attr.breakthrough_not_ready", "未满级，需达到 Lv.{level}").replace("{level}", str(cap))
			"no_materials":
				reason_l = DataTables.t("attr.breakthrough_no_material", "材料不足")
			"on_cooldown":
				reason_l = DataTables.t("attr.breakthrough_on_cooldown", "冷却中，需再经历一场战斗")
			"quest_not_ready":
				reason_l = DataTables.t("attr.breakthrough_quest_not_ready", "突破任务尚未就绪")
			_:
				reason_l = "操作未生效"
	if reason_l != "":
		var rl := UiTheme.make_label(reason_l, 18, WARN_COLOR if reason != "on_cooldown" else Color("#D9BE86"))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(rl)

	# 最近一次突破结果反馈（成功金 / 失败红）
	if _breakthrough_status != "":
		var st_color: Color = UiTheme.GOLD_BRIGHT if _breakthrough_status_ok else WARN_COLOR
		var st := UiTheme.make_label(_breakthrough_status, 19, st_color)
		st.name = "BreakthroughStatusLabel"
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(st)


## 材料名查 loot.csv；未命中回落材料 id。
func _material_name(id: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt != null:
		for row in dt.get_table("loot"):
			if str(row.get("id", "")) == id:
				return str(row.get("name", id))
	return id


func _on_breakthrough_pressed() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var ready: Dictionary = gs.breakthrough_ready()
	if not bool(ready.get("ok", false)):
		_toast(_breakthrough_reason_text(str(ready.get("reason", ""))))
		return
	UiTheme.play_click(self)
	_open_breakthrough_confirm(ready)


## 确认弹窗：金框卡片 + 本次消耗材料与成功率复述；取消不扣材料。
func _open_breakthrough_confirm(ready: Dictionary) -> void:
	_close_breakthrough_confirm()
	_breakthrough_ready_info = ready
	var overlay := Control.new()
	overlay.name = "BreakthroughConfirmOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(overlay)
	_breakthrough_overlay = overlay

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.026, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 420)
	margin.add_theme_constant_override("margin_right", 420)
	margin.add_theme_constant_override("margin_top", 260)
	margin.add_theme_constant_override("margin_bottom", 260)
	overlay.add_child(margin)

	var panel := UiTheme.make_decor_panel_container(Color(0.062, 0.058, 0.055, 0.97), Color(UiTheme.GOLD, 0.86), 26, 20)
	margin.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var title := UiTheme.make_title_label(DataTables.t("attr.breakthrough_confirm_title", "确认突破"), 30, UiTheme.GOLD_BRIGHT)
	v.add_child(title)

	var next_realm := str(ready.get("next_realm", ""))
	var rate: float = float(ready.get("success_rate", 0.0))
	var realm_text: String = str(get_node_or_null("/root/GameState").realm) if get_node_or_null("/root/GameState") != null else ""
	var route_l := UiTheme.make_label("%s → %s" % [realm_text, next_realm], 22, UiTheme.MOON)
	v.add_child(route_l)
	var first: bool = realm_text == "一酌"
	var rate_line: String = DataTables.t("attr.breakthrough_rate_first", "天机必成") if first \
		else DataTables.t("attr.breakthrough_rate", "成功率 {rate}%").replace("{rate}", str(int(round(rate * 100.0))))
	var rate_l := UiTheme.make_label(rate_line, 20, UiTheme.MOON)
	v.add_child(rate_l)

	var req: Dictionary = ready.get("materials_required", {})
	if not req.is_empty():
		var mat_head := UiTheme.make_label(DataTables.t("attr.breakthrough_confirm_materials", "本次消耗材料"), 18, UiTheme.MIST)
		v.add_child(mat_head)
		for mat_id in req:
			var name := _material_name(str(mat_id))
			var n: int = int(req[mat_id])
			var mat_l := UiTheme.make_label("· %s ×%d" % [name, n], 19, Color(UiTheme.MOON, 0.92))
			v.add_child(mat_l)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	v.add_child(btn_row)
	var confirm_btn := UiTheme.make_accent_button(DataTables.t("attr.breakthrough_confirm", "确认突破"), 20)
	confirm_btn.name = "BreakthroughConfirmBtn"
	confirm_btn.custom_minimum_size = Vector2(180, 44)
	confirm_btn.pressed.connect(_on_breakthrough_confirm)
	btn_row.add_child(confirm_btn)
	var cancel_btn := UiTheme.make_button(DataTables.t("common.cancel", "取消"), 18)
	cancel_btn.name = "BreakthroughCancelBtn"
	cancel_btn.custom_minimum_size = Vector2(140, 44)
	cancel_btn.pressed.connect(_close_breakthrough_confirm)
	btn_row.add_child(cancel_btn)


func _close_breakthrough_confirm() -> void:
	if _breakthrough_overlay != null and is_instance_valid(_breakthrough_overlay):
		UiTheme.play_ui_sfx(self, "sfx_ui_cancel", -8.0)
		_breakthrough_overlay.queue_free()
	_breakthrough_overlay = null
	_breakthrough_ready_info = {}


## 提交突破（确认弹窗与探针注入随机值共用）；roll ≥ 0 时确定性复现成功 / 失败两路。
## 成功落新境；失败扣材料并置冷却；回执写回面板状态反馈（成功金 / 失败红）。
func submit_breakthrough(roll: float = -1.0) -> Dictionary:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return {}
	_close_breakthrough_confirm()
	var res: Dictionary = gs.attempt_breakthrough(null, roll)
	if bool(res.get("ok", false)):
		_breakthrough_status = DataTables.t("attr.breakthrough_success", "突破成功，已入「{realm}」")\
			.replace("{realm}", str(res.get("realm", "")))
		_breakthrough_status_ok = true
	else:
		_breakthrough_status = DataTables.t("attr.breakthrough_failed", "突破失败，材料已耗，需再经历一场战斗")
		_breakthrough_status_ok = false
	_toast(_breakthrough_status)
	_dirty = false
	_rebuild(false)
	return res


func _on_breakthrough_confirm() -> void:
	UiTheme.play_ui_sfx(self, "sfx_ui_confirm", -8.0)
	submit_breakthrough(-1.0)


## 清除上一次突破反馈（战斗结算解除冷却后调用，避免旧失败文案残留）
func clear_breakthrough_status() -> void:
	_breakthrough_status = ""
	_breakthrough_status_ok = false


func _breakthrough_reason_text(reason: String) -> String:	match reason:
		"no_next_realm": return DataTables.t("attr.breakthrough_max_realm", "已至终境，无可突破")
		"no_materials": return DataTables.t("attr.breakthrough_no_material", "材料不足")
		"on_cooldown": return DataTables.t("attr.breakthrough_on_cooldown", "冷却中，需再经历一场战斗")
		"quest_not_ready": return DataTables.t("attr.breakthrough_quest_not_ready", "突破任务尚未就绪")
		"not_ready": return DataTables.t("attr.breakthrough_not_ready", "未满级")
		_: return "操作未生效"


# ============================================================ M4-2 属性加点区

## 属性加点区：可用点 / 洗尘丹计数 + 七项基础加点按钮 + 进阶/特色只读行；洗点与调试授予按钮。
func _build_attr_allocation(gs: Node, free_points: int) -> void:
	var st: StatsSystem = gs.stats_system if gs != null else null
	var dan_count: int = gs.consumable_count("xichen_dan") if gs != null else 0

	_section_title("属性加点", UiTheme.GOLD)
	var card := _card(Color(UiTheme.GOLD, 0.35), Color(0.04, 0.04, 0.038, 0.66))

	# 头部：可用点 · 洗尘丹 · 洗点 / 调试授予
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	card.add_child(head)
	var free_l := UiTheme.make_label("%s：%d" % [DataTables.t("attr.free_points", "可用属性点"), free_points], 21, UiTheme.MOON)
	head.add_child(free_l)
	var dan_l := UiTheme.make_label("洗尘丹 ×%d" % dan_count, 19, UiTheme.MIST)
	head.add_child(dan_l)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var wash_btn := UiTheme.make_button(DataTables.t("attr.wash", "洗点（洗尘丹）"), 18)
	wash_btn.name = "WashButton"
	wash_btn.custom_minimum_size = Vector2(196, 40)
	wash_btn.disabled = (st == null) or st.allocated_total(gs) <= 0
	wash_btn.pressed.connect(_on_wash_pressed)
	head.add_child(wash_btn)
	# 调试授丹入口：默认隐藏，仅 GameState.show_debug_actions 开启时显示（探针/测试开启）
	if gs != null and gs.show_debug_actions:
		var give_btn := UiTheme.make_button(DataTables.t("attr.give_dan", "授予洗尘丹（调试）"), 17)
		give_btn.name = "GiveDanButton"
		give_btn.custom_minimum_size = Vector2(190, 40)
		give_btn.pressed.connect(_on_give_dan_pressed)
		head.add_child(give_btn)

	if st == null:
		_body_label("（属性规则表未加载）", 19, UiTheme.MIST)
		return

	var defs: Dictionary = st.attr_defs()
	var base_names: Array[String] = st.allocatable_names()
	var adv_names: Array[String] = []
	var special_names: Array[String] = []
	for cn in defs:
		if st.is_allocatable(cn):
			continue
		if str(defs[cn].get("category", "")) == "adv":
			adv_names.append(cn)
		else:
			special_names.append(cn)

	var base_lbl := UiTheme.make_label(DataTables.t("attr.group_base", "基础属性"), 18, UiTheme.GOLD_BRIGHT)
	card.add_child(base_lbl)
	for cn in base_names:
		card.add_child(_build_attr_row(gs, st, cn, free_points, true))

	var adv_lbl := UiTheme.make_label(DataTables.t("attr.group_adv", "进阶属性"), 18, UiTheme.TEAL)
	card.add_child(adv_lbl)
	for cn in adv_names:
		card.add_child(_build_attr_row(gs, st, cn, free_points, false))

	var special_lbl := UiTheme.make_label(DataTables.t("attr.group_special", "特色属性"), 18, UiTheme.MIST)
	card.add_child(special_lbl)
	for cn in special_names:
		card.add_child(_build_attr_row(gs, st, cn, free_points, false))


func _build_attr_row(gs: Node, st: StatsSystem, cn: String, free_points: int, allocatable: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var name_l := UiTheme.make_label(cn, 20, UiTheme.MOON)
	name_l.custom_minimum_size = Vector2(96, 0)
	row.add_child(name_l)

	var row_def: Dictionary = st.attr_row(cn)
	var per: float = st.attr_per_point(cn)
	var cap: float = st.attr_cap(cn)
	var unit := str(row_def.get("unit", "point"))
	var points: int = int(gs.attrs.get(cn, 0)) if gs != null else 0
	var info: String
	if allocatable:
		if unit == "point":
			# 点数型无比例/层数上限，999999 为表内占位，界面不甩出上限
			info = "当前 %s　每点 %s　加点 %d" % [
				_attr_current_text(gs, cn, unit), _fmt_per_point(per, unit), points]
		else:
			info = "当前 %s　每点 %s　加点 %d / %s" % [
				_attr_current_text(gs, cn, unit), _fmt_per_point(per, unit), points, _fmt_cap(cap, unit)]
	else:
		info = "当前 %s　每点 %s　上限 %s" % [
			_attr_current_text(gs, cn, unit), _fmt_per_point(per, unit), _fmt_cap(cap, unit)]
	var info_l := UiTheme.make_label(info, 19, Color(UiTheme.MIST, 0.9))
	info_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(info_l)

	if allocatable:
		var max_p: int = st.max_points(cn)
		var btn := UiTheme.make_button("+1", 18)
		btn.name = "Alloc_%s" % str(row_def.get("attr_id", cn))
		btn.custom_minimum_size = Vector2(72, 38)
		btn.disabled = free_points <= 0 or points >= max_p
		btn.pressed.connect(_on_allocate_pressed.bind(cn))
		row.add_child(btn)
	return row


func _attr_current_text(gs: Node, cn: String, unit: String) -> String:
	match cn:
		"生命": return _fmt_raw(gs.max_hp)
		"灵力": return _fmt_raw(gs.max_mp)
		"攻击": return _fmt_raw(gs.attack)
		"防御": return _fmt_raw(gs.defense)
		"速度": return _fmt_raw(gs.speed)
		"暴击": return _fmt_percent(gs.crit_rate, true)
		"闪避": return _fmt_percent(gs.dodge_rate, true)
		_:
			var v: float = gs.stats_system.derived_value(gs, cn)
			return _fmt_percent(v, unit == "ratio")


func _fmt_per_point(per: float, unit: String) -> String:
	if unit == "ratio":
		return "+%s%%" % _fmt_raw(per * 100.0)
	if unit == "layer":
		return "+%s 层" % _fmt_raw(per)
	return "+%s" % _fmt_raw(per)


func _fmt_cap(cap: float, unit: String) -> String:
	if unit == "ratio":
		return "%s%%" % _fmt_raw(cap * 100.0)
	if unit == "layer":
		return "%s 层" % _fmt_raw(cap)
	# point 属性 999999 为表内「不限」占位，不把大数字甩到界面上
	if cap >= 999999.0:
		return "不限"
	return _fmt_raw(cap)


func _on_allocate_pressed(cn: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or gs.stats_system == null:
		return
	var res: Dictionary = gs.stats_system.allocate(gs, cn, 1)
	if bool(res.get("ok", false)):
		UiTheme.play_click(self)
		_dirty = false
		_rebuild(false)
	else:
		_toast(_attr_reason_text(str(res.get("reason", ""))))


func _on_wash_pressed() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or gs.stats_system == null:
		return
	var res: Dictionary = gs.stats_system.wash(gs)
	if bool(res.get("ok", false)):
		UiTheme.play_click(self)
		_toast(DataTables.t("attr.wash_ok", "洗点完成，属性点已全额返还"))
		_dirty = false
		_rebuild(false)
	else:
		_toast(_attr_reason_text(str(res.get("reason", ""))))


func _on_give_dan_pressed() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	gs.add_consumable("xichen_dan", 1)
	UiTheme.play_click(self)
	_dirty = false
	_rebuild(false)


func _attr_reason_text(reason: String) -> String:
	match reason:
		"not_enough": return DataTables.t("attr.alloc_not_enough", "可用属性点不足")
		"over_cap": return DataTables.t("attr.alloc_over_cap", "已达该项上限")
		"not_allocatable", "attr_unknown": return DataTables.t("attr.alloc_not_allocatable", "该项不可加点")
		"no_item": return DataTables.t("attr.wash_no_item", "没有洗尘丹，无法洗点")
		"no_points": return DataTables.t("attr.wash_no_points", "尚未加点，无需洗点")
		_: return "操作未生效"


func _toast(text: String) -> void:
	var hud := get_node_or_null("/root/Hud")
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", text, 2.5)


## 属性页醉意档位刻度条（五段色带 + 游标）。
class TierMeter extends Control:
	var value: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 30)

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var bar_h: float = 14.0
		var bounds: Array = [0.0, 20.0, 40.0, 60.0, 85.0, 100.0]
		var cols: Array = [Color("#5C7A80"), Color("#8FA37A"), Color("#C9A14A"), Color("#C97A48"), Color("#A8363A")]
		for i in range(5):
			var xa: float = w * float(bounds[i]) / 100.0
			var xb: float = w * float(bounds[i + 1]) / 100.0 - 2.0
			var c: Color = cols[i]
			draw_rect(Rect2(xa, 4.0, maxf(xb - xa, 1.0), bar_h), Color(c, 0.88))
			draw_rect(Rect2(xa + 1.0, 5.0, maxf(xb - xa - 2.0, 1.0), 3.0), Color(1.0, 1.0, 1.0, 0.18))
		draw_rect(Rect2(0.0, 4.0, w, bar_h), Color(UiTheme.GOLD, 0.55), false, 1.0)
		# 游标
		var x: float = w * clampf(value / 100.0, 0.0, 1.0)
		draw_line(Vector2(x, 0.0), Vector2(x, bar_h + 8.0), Color(0.98, 0.94, 0.84, 0.95), 2.4)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, 0.0), Vector2(x + 5.0, 5.0), Vector2(x, 10.0), Vector2(x - 5.0, 5.0),
		]), Color(0.96, 0.86, 0.62, 0.98))
		# 刻度数字
		var f: Font = UiTheme.font_bold()
		if f != null:
			for tv in [0, 20, 40, 60, 85, 100]:
				var s: String = str(tv)
				var tw: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				var lx: float = clampf(w * float(tv) / 100.0 - tw * 0.5, 0.0, w - tw)
				draw_string(f, Vector2(lx, bar_h + 22.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.66, 0.69, 0.69, 0.95))


func _realm_name_for_level(level: int) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt == null:
		return "—"
	var rows_v: Variant = dt.call("get_table", "realms")
	if not (rows_v is Array):
		return "—"
	for row_v in rows_v:
		if not (row_v is Dictionary):
			continue
		var row: Dictionary = row_v
		var lmin: int = _to_int(row.get("level_min", 0), 0)
		var lmax: int = _to_int(row.get("level_max", 0), 0)
		if lmax <= 0:
			continue
		if level >= lmin and level <= lmax:
			var nm: String = str(row.get("name", "")).strip_edges()
			return nm if nm != "" else "—"
	return "—"


# ============================================================ 页签：任务

func _build_quest_tab() -> void:
	var qm := get_node_or_null("/root/QuestManager")
	_section_title("当前追踪任务")
	var tracker_text: String = qm.call("get_tracker_text") if qm != null else ""
	if tracker_text == "":
		_body_label("（暂无追踪任务——去村里和菸劇说说话，接点活儿。）", 20, UiTheme.MIST)
	else:
		_body_label(tracker_text, 21, UiTheme.GOLD_BRIGHT)

	# 进行中的任务
	_section_title("进行中的任务", UiTheme.TEAL)
	var active: Array = qm.call("get_active") if qm != null else []
	if active.is_empty():
		_body_label("（没有进行中的任务）", 20, UiTheme.MIST)
	else:
		for quest in active:
			var qid: String = str(quest.get("id", ""))
			var title: String = str(quest.get("title", qid))
			var steps: Array = quest.get("steps_list", [])
			var step: int = _to_int(quest.get("step", 0), 0)
			var type_id: String = qm.call("quest_type", qid)
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 12)
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_content.add_child(line)
			var title_text: String = "%s　%s（%d/%d）" % [title, str(QUEST_TYPE_NAMES.get(type_id, "任务")), step, steps.size()]
			var tl := UiTheme.make_label(title_text, 21, UiTheme.MOON)
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.add_child(tl)
			# 目标步骤
			for i in range(steps.size()):
				var step_text: String = str(steps[i])
				if step_text == "":
					continue
				var done: bool = i < step
				var obj_text: String = ("✓　%s" if done else "○　%s") % step_text
				var ol := UiTheme.make_label(obj_text, 19, Color(UiTheme.MIST, 0.85) if done else UiTheme.MIST)
				ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				_content.add_child(ol)

	# 已完成
	var all: Array = qm.call("get_all") if qm != null else []
	var completed: Array = []
	for quest in all:
		if str(quest.get("status", "")) in ["completed", "claimed"]:
			completed.append(quest)
	if not completed.is_empty():
		_section_title("已完成", UiTheme.MIST)
		for quest in completed:
			var ctitle: String = str(quest.get("title", quest.get("id", "")))
			_body_label("✓　" + ctitle, 20, Color(UiTheme.MIST, 0.85))


# ============================================================ 页签：成就

func _build_achievement_tab() -> void:
	var dt := get_node_or_null("/root/DataTables")
	var gs := get_node_or_null("/root/GameState")
	var rows: Array = []
	if dt != null:
		var rv: Variant = dt.call("get_table", "achievements")
		if rv is Array:
			rows = rv
	var unlocked_total: int = 0
	for row_v in rows:
		if row_v is Dictionary and gs != null and bool(gs.call("has_achievement", str((row_v as Dictionary).get("achievement_id", "")))):
			unlocked_total += 1
	_section_title("成就（已达成 %d / %d）" % [unlocked_total, rows.size()])
	if rows.is_empty():
		_body_label("（暂无成就数据）", 20, UiTheme.MIST)
		return
	# 先按类别分桶
	var buckets: Dictionary = {}
	for row_v in rows:
		if not (row_v is Dictionary):
			continue
		var row: Dictionary = row_v
		var cat: String = str(row.get("category", "other")).strip_edges()
		if not buckets.has(cat):
			buckets[cat] = []
		buckets[cat].append(row)
	var known_ids: Array = []
	for cat_info in ACHIEVE_CATEGORIES:
		known_ids.append(str(cat_info["id"]))
	for cat_key in buckets.keys():
		if not known_ids.has(str(cat_key)):
			known_ids.append(str(cat_key))
	for cat_key_v in known_ids:
		var cat_key: String = str(cat_key_v)
		if not buckets.has(cat_key):
			continue
		var cat_name: String = cat_key
		for cat_info in ACHIEVE_CATEGORIES:
			if str(cat_info["id"]) == cat_key:
				cat_name = str(cat_info["name"])
				break
		var list: Array = buckets[cat_key]
		_section_title("%s（%d）" % [cat_name, list.size()], UiTheme.TEAL)
		for row_v in list:
			var row: Dictionary = row_v
			var ach_id := str(row.get("achievement_id", ""))
			var is_unlocked: bool = gs != null and bool(gs.call("has_achievement", ach_id))
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 12)
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_content.add_child(line)
			var box := Control.new()
			box.custom_minimum_size = Vector2(26, 26)
			box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			box.draw.connect(_draw_check.bind(box, is_unlocked))
			line.add_child(box)
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 0)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(v)
			var is_hidden := str(row.get("hidden", "0")).strip_edges() == "1"
			var mask_name := is_hidden and not is_unlocked
			var name_text := "%s　·　已达成" % str(row.get("name", "未命名成就")) if is_unlocked else "%s　·　未达成" % str(row.get("name", "未命名成就"))
			if mask_name:
				name_text = "隐藏成就　·　未达成"
			var name_l := UiTheme.make_label(name_text, 21, UiTheme.GOLD_BRIGHT if is_unlocked else Color(UiTheme.MIST, 0.9))
			name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(name_l)
			var desc: String = str(row.get("description", "")).strip_edges()
			var cond: String = str(row.get("condition", "")).strip_edges()
			if mask_name:
				desc = ""
				cond = ""
			var sub_text: String = desc
			if cond != "":
				sub_text = (desc + "　条件：" + cond) if desc != "" else ("条件：" + cond)
			if sub_text != "":
				var sub_l := UiTheme.make_label(sub_text, 17, Color(UiTheme.MIST, 0.7))
				sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				v.add_child(sub_l)


func _draw_check(box: Control, unlocked: bool) -> void:
	if unlocked:
		box.draw_rect(Rect2(4.0, 4.0, 18.0, 18.0), Color(UiTheme.GOLD, 0.9), false, 2.0)
		box.draw_line(Vector2(8.0, 13.0), Vector2(12.0, 17.0), UiTheme.GOLD_BRIGHT, 2.0)
		box.draw_line(Vector2(12.0, 17.0), Vector2(19.0, 9.0), UiTheme.GOLD_BRIGHT, 2.0)
	else:
		box.draw_rect(Rect2(4.0, 4.0, 18.0, 18.0), Color(UiTheme.MIST, 0.55), false, 2.0)


# ============================================================ 页签：图鉴

func _build_codex_tab() -> void:
	var dt := get_node_or_null("/root/DataTables")
	var monsters: Array = []
	var wines: Array = []
	if dt != null:
		var mv: Variant = dt.call("get_table", "monsters")
		if mv is Array:
			monsters = mv
		var wv: Variant = dt.call("get_table", "wines")
		if wv is Array:
			wines = wv

	_section_title("怪物图鉴（%d）" % monsters.size())
	if monsters.is_empty():
		_body_label("（暂无怪物数据）", 20, UiTheme.MIST)
	else:
		for row_v in monsters:
			if not (row_v is Dictionary):
				continue
			var row: Dictionary = row_v
			var card := _card(Color(UiTheme.TEAL, 0.35), Color(0.03, 0.035, 0.035, 0.55))
			var head := HBoxContainer.new()
			head.add_theme_constant_override("separation", 12)
			card.add_child(head)
			var name_l := UiTheme.make_label(str(row.get("name", row.get("id", "无名"))), 23, UiTheme.MOON)
			head.add_child(name_l)
			var elite: bool = _to_int(row.get("elite", 0), 0) != 0
			var kind_name: String = "精英" if elite else "普通"
			var lv: int = _to_int(row.get("region", 0), 0)
			var tag_l := UiTheme.make_label("%s · Lv.%d" % [kind_name, lv], 17, UiTheme.MIST)
			tag_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tag_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			head.add_child(tag_l)
			var desc: String = str(row.get("desc", "")).strip_edges()
			if desc != "":
				var d := UiTheme.make_label(desc, 18, Color(UiTheme.MOON, 0.86))
				d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				card.add_child(d)
			var weak: String = str(row.get("wine_tag", "")).strip_edges()
			if weak != "":
				var weak_l := UiTheme.make_label("弱点 / 特攻酒：" + weak, 17, Color("#D9C48A"))
				weak_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				card.add_child(weak_l)

	_section_title("酒意图鉴（%d）" % wines.size())
	if wines.is_empty():
		_body_label("（暂无酒数据）", 20, UiTheme.MIST)
	else:
		for row_v in wines:
			if not (row_v is Dictionary):
				continue
			var row: Dictionary = row_v
			var card := _card(Color(UiTheme.WINE, 0.5), Color(0.04, 0.03, 0.03, 0.55))
			var head := HBoxContainer.new()
			head.add_theme_constant_override("separation", 12)
			card.add_child(head)
			var name_l := UiTheme.make_label(str(row.get("name", row.get("id", "无名"))), 23, UiTheme.MOON)
			head.add_child(name_l)
			var price: int = _to_int(row.get("price", 0), 0)
			var tag_text: String = "%s · %d 文" % [str(row.get("category", "酒")), price]
			var tag_l := UiTheme.make_label(tag_text, 17, UiTheme.MIST)
			tag_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tag_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			head.add_child(tag_l)
			var desc: String = str(row.get("desc", "")).strip_edges()
			if desc != "":
				var d := UiTheme.make_label(desc, 18, Color(UiTheme.MOON, 0.86))
				d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				card.add_child(d)
			var quote: String = str(row.get("quote", "")).strip_edges()
			if quote != "":
				var q := UiTheme.make_label("「" + quote + "」", 17, Color(UiTheme.MIST, 0.8))
				q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				card.add_child(q)

	_build_misc_section()


## v1.11 其他道具（misc）：无战斗效果、不可使用/出售/交任务，可丢弃；丢弃不影响成就与记仇。
func _build_misc_section() -> void:
	var gs := get_node_or_null("/root/GameState")
	var dt := get_node_or_null("/root/DataTables")
	var misc: Dictionary = {}
	if gs != null and gs.misc is Dictionary:
		misc = gs.misc
	if misc.is_empty():
		return
	_section_title("其他道具（%d）" % misc.size())
	for id_v in misc.keys():
		var item_id := str(id_v)
		var count: int = int(misc.get(item_id, 0))
		if count <= 0:
			continue
		var name := item_id
		var desc := ""
		if dt != null:
			var loot: Array = dt.call("get_table", "loot")
			for row in loot:
				if row is Dictionary and str(row.get("id", "")) == item_id:
					name = str(row.get("name", item_id))
					desc = str(row.get("desc", ""))
					break
		var loc_name := DataTables.t("item.%s.name" % item_id, name)
		var loc_desc := DataTables.t("item.%s.desc" % item_id, desc)
		var card := _card(Color(UiTheme.WINE, 0.5), Color(0.04, 0.03, 0.03, 0.55))
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 12)
		card.add_child(head)
		var name_l := UiTheme.make_label("%s ×%d" % [loc_name, count], 23, UiTheme.MOON)
		head.add_child(name_l)
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(sp)
		var drop_btn := UiTheme.make_button("丢弃", 17)
		drop_btn.custom_minimum_size = Vector2(90, 34)
		drop_btn.pressed.connect(_on_drop_misc.bind(item_id))
		head.add_child(drop_btn)
		if loc_desc != "":
			var d := UiTheme.make_label(loc_desc, 18, Color(UiTheme.MOON, 0.86))
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(d)


func _on_drop_misc(item_id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if gs.call("consume_misc", item_id):
		refresh()


func _monster_kind_name(kind: String) -> String:
	match kind:
		"normal":
			return "寻常"
		"elite":
			return "精英"
		"boss":
			return "Boss"
	return "未知"


# ============================================================ 页签：规矩

func _build_rules_tab() -> void:
	var rm := get_node_or_null("/root/RuleManager")
	var dt := get_node_or_null("/root/DataTables")
	var entries: Array = []
	var domain: String = ""
	if dt != null and dt.has_table("rules"):
		for row_v in dt.get_table("rules"):
			if not (row_v is Dictionary):
				continue
			var row: Dictionary = row_v
			var rid: String = str(row.get("rule_id", ""))
			if rid == "":
				continue
			var mark: String = "unverified"
			if rm != null and rm.has_method("is_collected") and bool(rm.call("is_collected", rid)):
				mark = "verified"
			entries.append({
				"rule_id": rid,
				"text": str(row.get("text", "")),
				"mark": mark,
				"is_boss_lock": _to_bool(row.get("boss_rule_lock", false)),
				"hidden_clause": _to_bool(row.get("hidden_clause", false)),
				"hidden_clause_text": str(row.get("hidden_clause_text", "")),
			})
	var domain_label: String = domain if domain != "" else "未进入任何规则域"
	var collected_count: int = 0
	for entry in entries:
		if str(entry.get("mark", "")) == "verified":
			collected_count += 1

	var summary: String = DataTables.t("rulebook.rules_summary", "本区规矩 · 共 {total} 条 · 已收录 {collected} 条")
	summary = summary.replace("{total}", str(entries.size())).replace("{collected}", str(collected_count))
	_section_title(summary)
	# 报应倒计时（有暗记时逐帧刷新）
	_ret_label = UiTheme.make_label("", 21, WARN_COLOR)
	_ret_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(_ret_label)
	_update_ret_label()
	_body_label("规则域：%s　｜　点选卡片里的标注即可改写：未验证 / 存疑 / 照做 / 已划掉。系统不替你判真假。" % domain_label, 17, Color(UiTheme.MIST, 0.8))

	if entries.is_empty():
		_body_label("（本区还没有收录任何规矩。去读读纸条、听听菸劇怎么说。）", 20, UiTheme.MIST)
		return

	for entry_v in entries:
		if not (entry_v is Dictionary):
			continue
		_add_rule_card(entry_v as Dictionary)


# ============================================================ 页签：天赋（M4-3）

func _build_talent_tab() -> void:
	var gs := get_node_or_null("/root/GameState")
	var ts: Variant = gs.get("talent_system") if gs != null else null
	var rows: Array = []
	var dt := get_node_or_null("/root/DataTables")
	if dt != null:
		rows = dt.get_table("talents")
	var used: int = 0
	var wangsan: int = 0
	if ts != null:
		used = ts.selected_count()
		wangsan = gs.consumable_count(TalentSystem.WANGYOU_ID)
	var max_sel := TalentSystem.MAX_SELECTED

	_section_title("%s（%s · %s）" % [
		DataTables.t("panel.tab_talent", "天赋"),
		DataTables.t("talent.slot", "已选 {used}/{max}").replace("{used}", str(used)).replace("{max}", str(max_sel)),
		DataTables.t("talent.wangsan", "忘忧散 {count}").replace("{count}", str(wangsan)),
	])

	# 摘要；确认锁定状态 / 确认按钮；白盒调试入口仅调试开关打开时显示（P2-3）
	var info_card := _card(Color(UiTheme.GOLD, 0.35), Color(0.04, 0.04, 0.038, 0.66))
	var avail: String = DataTables.t("talent.available", "剩余槽位 {left}/{max}").replace("{left}", str(max_sel - used)).replace("{max}", str(max_sel))
	var info_line := UiTheme.make_label(avail + "　｜　" + DataTables.t("talent.hint", "10 选 3"), 19, UiTheme.MIST)
	info_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_card.add_child(info_line)
	var confirmed: bool = ts != null and ts.is_confirmed()
	if confirmed:
		var lock_l := UiTheme.make_label(DataTables.t("talent.confirmed", "已锁定 · 忘忧散一次换一"), 18, UiTheme.GOLD_BRIGHT)
		lock_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_card.add_child(lock_l)
	elif used >= max_sel:
		var confirm_btn := UiTheme.make_button(DataTables.t("talent.confirm", "确认天赋"), 18)
		confirm_btn.custom_minimum_size = Vector2(230, 40)
		confirm_btn.name = "ConfirmTalentBtn"
		confirm_btn.pressed.connect(_on_confirm_talent)
		info_card.add_child(confirm_btn)
	if gs != null and bool(gs.get("debug_mode")):
		var give_btn := UiTheme.make_button(DataTables.t("talent.give_wangsan", "补充忘忧散 +1（调试）"), 18)
		give_btn.custom_minimum_size = Vector2(230, 40)
		give_btn.name = "GiveWangsanBtn"
		give_btn.pressed.connect(_on_give_wangsan)
		info_card.add_child(give_btn)

	if _talent_status != "":
		var st_color: Color = UiTheme.GOLD_BRIGHT if _talent_status_ok else WARN_COLOR
		var st := UiTheme.make_label(_talent_status, 19, st_color)
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_child(st)
	if _replace_pick != "":
		var pick_l := UiTheme.make_label(DataTables.t("talent.pick_to_replace", "已满员：先选要换上的天赋，再点一个已选天赋换下"), 18, UiTheme.GOLD_BRIGHT)
		pick_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pick_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_child(pick_l)

	for row_v in rows:
		if not (row_v is Dictionary):
			continue
		var row: Dictionary = row_v
		var id: String = str(row.get("id", ""))
		if id == "":
			continue
		var name: String = str(row.get("name", id))
		var eff: String = str(row.get("effect", ""))
		var desc: String = str(row.get("desc", ""))
		var selected: bool = ts != null and ts.has(id)
		var full: bool = ts != null and ts.is_full()
		var border: Color = UiTheme.GOLD if selected else Color(UiTheme.MIST, 0.35)
		var card := _card(border, Color(0.03, 0.03, 0.03, 0.6))
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 12)
		card.add_child(head)
		var badge := "● 已选" if selected else "○ 未选"
		var badge_l := UiTheme.make_label(badge, 17, UiTheme.GOLD_BRIGHT if selected else Color(UiTheme.MIST, 0.7))
		head.add_child(badge_l)
		var name_l := UiTheme.make_label(name, 23, UiTheme.MOON)
		head.add_child(name_l)
		var eff_l := UiTheme.make_label(eff, 19, Color("#D9C48A"))
		eff_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(eff_l)
		if desc != "":
			var desc_l := UiTheme.make_label(desc, 17, Color(UiTheme.MOON, 0.82))
			desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(desc_l)
		var btn := Button.new()
		if selected:
			if full:
				btn.text = DataTables.t("talent.replace", "换下")
			else:
				btn.text = DataTables.t("talent.unselect", "卸下")
		else:
			btn.text = DataTables.t("talent.replace", "替换") if full else DataTables.t("talent.select", "选择")
		UiTheme.style_button(btn, 18, selected, 38.0)
		btn.custom_minimum_size = Vector2(120, 38)
		btn.name = "TalentBtn_%s" % id
		btn.pressed.connect(_on_talent_pressed.bind(id))
		card.add_child(btn)


func _set_status(text: String, ok: bool) -> void:
	_talent_status = text
	_talent_status_ok = ok


func _on_talent_pressed(id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or gs.get("talent_system") == null:
		return
	var ts = gs.talent_system
	var selected: bool = ts.has(id)
	if selected:
		if ts.is_full():
			# 满员：该卡只能作为被换下对象；须先在未选卡里选定要换上的天赋
			if _replace_pick == "":
				_set_status(DataTables.t("talent.reason_slots_full", "天赋已满 3 个，需用忘忧散更换"), false)
				_rebuild(true)
				return
			var res: Dictionary = ts.replace(id, _replace_pick)
			if res.get("ok", false):
				_set_status("已用忘忧散换下「%s」，换上「%s」" % [_talent_name(id), _talent_name(_replace_pick)], true)
			else:
				_set_status(_talent_reason_text(str(res.get("reason", ""))), false)
			_replace_pick = ""
		else:
			var res: Dictionary = ts.unselect(id)
			if res.get("ok", false):
				_set_status("已卸下「%s」" % _talent_name(id), true)
			else:
				_set_status(_talent_reason_text(str(res.get("reason", ""))), false)
	else:
		if ts.is_full():
			# 满员：进入/取消替换选择，待换上目标记到 _replace_pick
			if _replace_pick == id:
				_replace_pick = ""
				_set_status("已取消替换选择", true)
			else:
				_replace_pick = id
				_set_status("", true)
		else:
			var res: Dictionary = ts.select(id)
			if res.get("ok", false):
				_set_status("已选「%s」" % _talent_name(id), true)
			else:
				_set_status(_talent_reason_text(str(res.get("reason", ""))), false)
	_rebuild(true)


func _on_give_wangsan() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	gs.add_consumable(TalentSystem.WANGYOU_ID, 1)
	_set_status("忘忧散 +1（白盒调试入口，正式获取归酒馆/悬赏）", true)
	_rebuild(true)


func _on_confirm_talent() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or gs.get("talent_system") == null:
		return
	var ts = gs.talent_system
	var res: Dictionary = ts.confirm()
	UiTheme.play_ui_sfx(self, "sfx_ui_confirm", -8.0)
	if res.get("ok", false):
		_set_status("天赋已确认锁定，后续更换需消耗忘忧散", true)
	else:
		_set_status(_talent_reason_text(str(res.get("reason", ""))), false)
	_rebuild(true)


func _talent_name(id: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt == null:
		return id
	var row: Dictionary = dt.find_row("talents", "id", id)
	return str(row.get("name", id))


func _talent_reason_text(reason: String) -> String:
	match reason:
		"unknown":
			return DataTables.t("talent.reason_unknown", "天赋不存在")
		"already_selected":
			return DataTables.t("talent.reason_already_selected", "该天赋已在槽位中")
		"slots_full":
			return DataTables.t("talent.reason_slots_full", "天赋已满 3 个，需用忘忧散更换")
		"no_wangsan":
			return DataTables.t("talent.reason_no_wangsan", "没有忘忧散，无法更换")
		"remove_not_selected":
			return DataTables.t("talent.reason_remove_not_selected", "该天赋未在已选槽位")
		"add_already_selected":
			return DataTables.t("talent.reason_add_already_selected", "要换上的天赋已在槽位中")
		"same_talent":
			return DataTables.t("talent.reason_same_talent", "不能与原天赋相同")
		"locked":
			return DataTables.t("talent.reason_locked", "天赋已确认锁定，只能用忘忧散更换")
		"not_full":
			return DataTables.t("talent.reason_not_full", "未选满 3 个，无法确认")
		_:
			return reason


# ============================================================ 页签：技能（M4-5）

func _build_skill_tab() -> void:
	var gs := get_node_or_null("/root/GameState")
	var ss: Variant = gs.get("skill_system") if gs != null else null
	var dt := get_node_or_null("/root/DataTables")
	var sect_id: String = str(gs.get("sect")) if gs != null else ""
	var sect_name := sect_id
	if dt != null:
		var cr: Dictionary = dt.find_row("classes", "id", sect_id)
		if not cr.is_empty():
			sect_name = str(cr.get("name", sect_id))
	var loadout: Array = ss.call("loadout") if ss != null else []
	_section_title("%s（%s · %s %d/3）" % [
		DataTables.t("panel.tab_skill", "技能"),
		sect_name,
		DataTables.t("skill.loadout", "上阵"),
		loadout.size(),
	])

	if _skill_status != "":
		var st_color: Color = UiTheme.GOLD_BRIGHT if _skill_status_ok else WARN_COLOR
		var st := UiTheme.make_label(_skill_status, 19, st_color)
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_child(st)

	# 司烬客侧重选择（暖烬 / 烬域 / 噬火）；火粮上限随侧重变（噬火 7，其余 5）。
	if sect_id == "sijinke":
		var fr: Variant = gs.get("fire_system") if gs != null else null
		if fr != null:
			_section_title(DataTables.t("focus.select", "司烬客侧重"), UiTheme.TEAL)
			var focus_row := HBoxContainer.new()
			focus_row.add_theme_constant_override("separation", 10)
			_content.add_child(focus_row)
			var focus_ids: Array = ["nuanjin", "jinyu", "shihuo"]
			for fid in focus_ids:
				var active: bool = str(fr.focus) == fid
				var btn := UiTheme.make_button(DataTables.t("focus." + fid, fid), 18)
				btn.custom_minimum_size = Vector2(130, 38)
				btn.name = "Focus_%s" % fid
				if active:
					btn.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
				btn.pressed.connect(_on_focus_pressed.bind(fid))
				focus_row.add_child(btn)
			var cap: int = int(fr.grain_cap())
			var cur_focus: String = str(fr.focus)
			var focus_name := DataTables.t("focus." + cur_focus, cur_focus) if cur_focus != "" else DataTables.t("focus.none", "未选择")
			var cap_l := UiTheme.make_label(DataTables.t("focus.grain_cap", "当前侧重 {focus} · 火粮上限 {cap} 层").replace("{focus}", focus_name).replace("{cap}", str(cap)), 17, Color("#D9C48A"))
			_content.add_child(cap_l)

	# 主动技能池
	_section_title(DataTables.t("skill.actives", "主动技能"), UiTheme.TEAL)
	var actives: Array = ss.call("active_rows") if ss != null else []
	for row_v in actives:
		if not (row_v is Dictionary):
			continue
		_row_skill_card(row_v as Dictionary, false)

	# 流派大招
	_section_title(DataTables.t("skill.ultimates", "流派大招"), UiTheme.WINE)
	var ults: Array = ss.call("ultimate_rows") if ss != null else []
	for row_v in ults:
		if not (row_v is Dictionary):
			continue
		_row_skill_card(row_v as Dictionary, true)


func _row_skill_card(row: Dictionary, is_ult: bool) -> void:
	var gs := get_node_or_null("/root/GameState")
	var ss: Variant = gs.get("skill_system") if gs != null else null
	var dt := get_node_or_null("/root/DataTables")
	var id: String = str(row.get("id", ""))
	if id == "" or ss == null:
		return
	var name: String = str(row.get("name", id))
	var learned: bool = bool(ss.call("is_learned", id))
	var lv: int = int(ss.call("level_of", id))
	var in_loadout: bool = ss.call("loadout").has(id)
	var unlocked: bool = bool(ss.call("is_ultimate_unlocked", id)) if is_ult else true
	var border: Color = UiTheme.GOLD if (in_loadout or (is_ult and unlocked)) else Color(UiTheme.MIST, 0.35)
	var card := _card(border, Color(0.03, 0.03, 0.03, 0.6))

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	card.add_child(head)
	var badge: String
	if is_ult:
		badge = "● 已解锁" if unlocked else "○ 未解锁"
	else:
		badge = "● 上阵" if in_loadout else ("● 已学" if learned else "○ 未学")
	var badge_l := UiTheme.make_label(badge, 17, UiTheme.GOLD_BRIGHT if (in_loadout or (is_ult and unlocked)) else Color(UiTheme.MIST, 0.7))
	head.add_child(badge_l)
	var name_l := UiTheme.make_label(name, 23, UiTheme.MOON)
	head.add_child(name_l)
	if not is_ult and learned:
		var lv_l := UiTheme.make_label("Lv.%d" % lv, 18, Color("#D9C48A"))
		head.add_child(lv_l)

	# 数值行：倍率 / 灵力 / 冷却 / 所需酒
	var mult: float = float(row.get("mult", 0.0))
	var mp: int = int(row.get("mp_cost", 0))
	var cd: float = float(row.get("cooldown", 0.0))
	var req_wine: String = str(row.get("req_wine", ""))
	var wine_name := ""
	if req_wine != "" and dt != null:
		var wr: Dictionary = dt.find_row("wines", "id", req_wine)
		if not wr.is_empty():
			wine_name = str(wr.get("name", req_wine))
	var stats: String = DataTables.t("skill.stats", "倍率 {mult}% · 灵力 {mp} · 冷却 {cd}s")
	stats = stats.replace("{mult}", str(int(round(mult * 100.0)))).replace("{mp}", str(mp)).replace("{cd}", str(cd))
	if wine_name != "":
		stats += "　·　" + DataTables.t("skill.req_wine", "需酒 {wine}").replace("{wine}", wine_name)
	var stats_l := UiTheme.make_label(stats, 18, Color("#D9C48A"))
	stats_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(stats_l)

	var eff: String = str(row.get("effect", ""))
	if eff != "":
		var eff_l := UiTheme.make_label(eff, 17, Color(UiTheme.MOON, 0.86))
		eff_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(eff_l)
	var desc: String = str(row.get("desc", ""))
	if desc != "":
		var desc_l := UiTheme.make_label(desc, 16, Color(UiTheme.MOON, 0.78))
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(desc_l)

	if is_ult:
		if not unlocked:
			var chap: int = int(row.get("unlock_chapter", 1))
			var lock_l := UiTheme.make_label(DataTables.t("skill.locked_chapter", "第 {n} 章残酿解锁").replace("{n}", str(chap)), 17, WARN_COLOR)
			lock_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(lock_l)
		else:
			var guide_l := UiTheme.make_label(DataTables.t("skill.guide_hint", "施放前须先喝下对应酒，获得 8 秒酒引"), 17, Color(0.72, 0.86, 0.62, 0.95))
			guide_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(guide_l)
		return

	# 主动技能操作按钮行
	var row_btn := HBoxContainer.new()
	row_btn.add_theme_constant_override("separation", 10)
	card.add_child(row_btn)
	if not learned:
		var learn_btn := UiTheme.make_button(DataTables.t("skill.learn", "学习"), 18)
		learn_btn.custom_minimum_size = Vector2(120, 38)
		learn_btn.name = "SkillLearn_%s" % id
		learn_btn.pressed.connect(_on_skill_pressed.bind("learn", id))
		row_btn.add_child(learn_btn)
	else:
		if in_loadout:
			var off_btn := UiTheme.make_button(DataTables.t("skill.unequip", "卸下"), 18)
			off_btn.custom_minimum_size = Vector2(120, 38)
			off_btn.name = "SkillUnequip_%s" % id
			off_btn.pressed.connect(_on_skill_pressed.bind("unequip", id))
			row_btn.add_child(off_btn)
		else:
			var eq_btn := UiTheme.make_button(DataTables.t("skill.equip", "上阵"), 18)
			eq_btn.custom_minimum_size = Vector2(120, 38)
			eq_btn.name = "SkillEquip_%s" % id
			eq_btn.pressed.connect(_on_skill_pressed.bind("equip", id))
			row_btn.add_child(eq_btn)
		var up_btn := UiTheme.make_button(DataTables.t("skill.upgrade", "升级"), 18)
		up_btn.custom_minimum_size = Vector2(120, 38)
		up_btn.name = "SkillUpgrade_%s" % id
		up_btn.pressed.connect(_on_skill_pressed.bind("upgrade", id))
		row_btn.add_child(up_btn)


func _set_skill_status(text: String, ok: bool) -> void:
	_skill_status = text
	_skill_status_ok = ok


func _on_skill_pressed(action: String, id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or gs.get("skill_system") == null:
		return
	var ss = gs.skill_system
	var res: Dictionary = {"ok": false, "reason": "未知操作"}
	match action:
		"learn":
			res = ss.call("learn", id)
		"equip":
			res = ss.call("equip", id)
		"unequip":
			ss.call("unequip", id)
			res = {"ok": true, "reason": ""}
		"upgrade":
			res = ss.call("upgrade", id)
	if bool(res.get("ok", false)):
		var action_text := {"learn": "已学会", "equip": "已上阵", "unequip": "已卸下", "upgrade": "已升级"}
		_set_skill_status("%s「%s」" % [str(action_text.get(action, "操作")), _skill_name(id)], true)
	else:
		_set_skill_status(str(res.get("reason", "")), false)
	_rebuild(true)


func _on_focus_pressed(fid: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or gs.get("fire_system") == null:
		return
	gs.fire_system.call("set_focus", fid)
	var focus_name := DataTables.t("focus." + fid, fid)
	_set_skill_status(DataTables.t("focus.changed", "已切换侧重：{focus}").replace("{focus}", focus_name), true)
	_rebuild(true)


func _skill_name(id: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt == null:
		return id
	var row: Dictionary = dt.find_row("skills", "id", id)
	return str(row.get("name", id))


func _update_ret_label() -> void:
	if _ret_label == null or not is_instance_valid(_ret_label):
		return
	var rm := get_node_or_null("/root/RuleManager")
	var has_ret: bool = false
	var remaining: float = 0.0
	if rm != null:
		has_ret = bool(rm.call("has_retribution"))
		remaining = 0.0
		if rm.has_method("get_retribution_remaining"):
			remaining = _to_float(rm.call("get_retribution_remaining"), 0.0)
	if has_ret:
		var secs: int = int(ceil(maxf(remaining, 0.0)))
		_ret_label.text = "报应暗记：约 %d 秒后爆发　—— 快去土地庙消账，或按规矩行事。" % secs
		_ret_label.add_theme_color_override("font_color", WARN_COLOR)
	else:
		_ret_label.text = "报应暗记：无"
		_ret_label.add_theme_color_override("font_color", Color(UiTheme.MIST, 0.75))


func _add_rule_card(entry: Dictionary) -> void:
	var rule_id: String = str(entry.get("rule_id", ""))
	var boss_lock: bool = _to_bool(entry.get("is_boss_lock", false))
	var hidden_clause: bool = _to_bool(entry.get("hidden_clause", false))
	var hidden_text: String = str(entry.get("hidden_clause_text", "")).strip_edges()

	var border := Color(UiTheme.GOLD, 0.35)
	var bg := Color(0.03, 0.03, 0.03, 0.6)
	if boss_lock:
		border = BOSS_LOCK_COLOR
		bg = Color(0.11, 0.095, 0.05, 0.78)
	var card := _card(border, bg)

	# 顶部：编号 / Boss 规则锁
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	card.add_child(head)
	var id_l := UiTheme.make_label(rule_id, 17, UiTheme.MIST)
	head.add_child(id_l)
	if boss_lock:
		var lock_l := UiTheme.make_label("⚑ Boss 规则锁 · 战前必读", 18, BOSS_LOCK_COLOR)
		head.add_child(lock_l)
	else:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(sp)

	# 原文
	var current_mark: String = str(entry.get("mark", "unverified"))
	if current_mark == "":
		current_mark = "unverified"
	var text_l := RuleTextLabel.new()
	text_l.text = str(entry.get("text", ""))
	text_l.struck = current_mark == "crossed"
	text_l.add_theme_font_size_override("font_size", 25)
	text_l.add_theme_color_override("font_color", Color(UiTheme.MOON, 0.72) if text_l.struck else UiTheme.MOON)
	var rf: Font = UiTheme.font()
	if rf != null:
		text_l.add_theme_font_override("font", rf)
	text_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_l.add_theme_constant_override("line_spacing", 6)
	card.add_child(text_l)

	# 出处
	var sources: Array = []
	var sv: Variant = entry.get("sources", [])
	if sv is Array:
		sources = sv
	if sources.is_empty():
		var raw_source: String = str(entry.get("source", "")).strip_edges()
		if raw_source != "":
			sources = Array(raw_source.split("；", false))
	var src_text: String = "—"
	if not sources.is_empty():
		var src_parts: PackedStringArray = PackedStringArray()
		for s in sources:
			var st: String = str(s).strip_edges()
			if st != "":
				src_parts.append(st)
		if src_parts.size() > 0:
			src_text = "；".join(src_parts)
	var src_l := UiTheme.make_label("出处：" + src_text, 19, Color(UiTheme.MOON, 0.85))
	src_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(src_l)

	# 旁证线索
	var clues: Array = []
	var cv: Variant = entry.get("clues", [])
	if cv is Array:
		clues = cv
	if clues.is_empty():
		var raw_clues: String = str(entry.get("clues", "")).strip_edges()
		if raw_clues != "":
			clues = Array(raw_clues.split("；", false))
	if not clues.is_empty():
		var clue_parts: PackedStringArray = PackedStringArray()
		for c in clues:
			var ct: String = str(c).strip_edges()
			if ct != "":
				clue_parts.append("· " + ct)
		if clue_parts.size() > 0:
			var clue_l := UiTheme.make_label("旁证：" + "\n".join(clue_parts), 18, Color(UiTheme.TEAL.lightened(0.25), 0.95))
			clue_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(clue_l)

	# 违反记录
	var violations: int = _to_int(entry.get("violations", 0), 0)
	var viol_text: String = "违反记录：%d 次" % violations
	if violations > 0:
		viol_text += "　（曾触发报应暗记）"
	var viol_l := UiTheme.make_label(viol_text, 18, WARN_COLOR if violations > 0 else Color(UiTheme.MIST, 0.85))
	card.add_child(viol_l)

	# 隐藏条文
	if hidden_clause and hidden_text != "":
		var hidden_panel := PanelContainer.new()
		var hsb := UiTheme.make_sb(Color(0.10, 0.08, 0.045, 0.88), Color(BOSS_LOCK_COLOR, 0.75), 1, 6, 14, 8)
		hsb.border_width_left = 3
		hidden_panel.add_theme_stylebox_override("panel", hsb)
		card.add_child(hidden_panel)
		var hv := VBoxContainer.new()
		hv.add_theme_constant_override("separation", 2)
		hidden_panel.add_child(hv)
		var hl := UiTheme.make_label("隐藏条文", 17, BOSS_LOCK_COLOR)
		hv.add_child(hl)
		var ht := UiTheme.make_label(hidden_text, 21, UiTheme.MOON)
		ht.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hv.add_child(ht)

	# 玩家标注
	var mark_row := HBoxContainer.new()
	mark_row.add_theme_constant_override("separation", 8)
	card.add_child(mark_row)
	var mark_tag := UiTheme.make_label("我的标注：", 18, UiTheme.MIST)
	mark_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark_row.add_child(mark_tag)
	for mark_v in MARK_ORDER:
		var mark: String = str(mark_v)
		var mb := _make_mark_button(str(MARK_LABELS.get(mark, mark)), mark == current_mark)
		mb.name = "Mark_%s_%s" % [rule_id, mark]
		mb.pressed.connect(_on_mark_pressed.bind(rule_id, mark))
		mark_row.add_child(mb)


func _make_mark_button(text: String, selected: bool) -> Button:
	var b := Button.new()
	b.text = text
	UiTheme.style_button(b, 18, selected, 38.0)
	b.custom_minimum_size = Vector2(92, 38)
	if selected:
		b.add_theme_color_override("font_color", UiTheme.INK_DEEP)
		b.add_theme_color_override("font_hover_color", UiTheme.INK_DEEP)
		b.add_theme_color_override("font_pressed_color", UiTheme.INK_DEEP)
		b.add_theme_color_override("font_outline_color", Color(1.0, 0.94, 0.82, 0.35))
		var s := UiTheme.make_sb(Color(0.80, 0.65, 0.40, 0.96), UiTheme.GOLD_BRIGHT, 1, 5, 10, 4)
		s.shadow_color = Color(0.85, 0.68, 0.40, 0.28)
		s.shadow_size = 6
		b.add_theme_stylebox_override("normal", s)
		b.add_theme_stylebox_override("hover", s)
		b.add_theme_stylebox_override("pressed", s)
	else:
		b.add_theme_color_override("font_color", UiTheme.MOON)
		b.add_theme_color_override("font_hover_color", UiTheme.GOLD_BRIGHT)
		b.add_theme_color_override("font_pressed_color", UiTheme.INK_DEEP)
	return b


func _on_mark_pressed(rule_id: String, mark: String) -> void:
	UiTheme.play_click(self)
	var rm := get_node_or_null("/root/RuleManager")
	if rm == null:
		return
	# v13 RuleManager 未提供逐规则标注 set_mark（标注为 legacy 功能，待 E/M4 模块补）；有则调用，无则跳过。
	if rm.has_method("set_mark"):
		rm.call("set_mark", rule_id, mark)
	# 直接重绘保证即时反馈
	_dirty = false
	_rebuild_cooldown = 0.25
	_rebuild(false)


# ============================================================ 小工具

func _get_row(table: String, id_value: String, id_column: String) -> Dictionary:
	var dt := get_node_or_null("/root/DataTables")
	if dt == null:
		return {}
	var res: Variant = dt.call("get_row", table, id_value, id_column)
	if res is Dictionary:
		return res
	return {}


func _fmt_text(value: Variant) -> String:
	if value == null:
		return "—"
	var text: String = str(value).strip_edges()
	return text if text != "" else "—"


func _fmt_raw(value: Variant) -> String:
	if value == null:
		return "—"
	if value is int:
		return str(int(value))
	if value is float:
		var f: float = float(value)
		if is_equal_approx(f, round(f)):
			return str(int(round(f)))
		return "%.1f" % f
	if value is String:
		var text: String = (value as String).strip_edges()
		return text if text != "" else "—"
	return str(value)


func _fmt_percent(value: Variant, is_at_most_one: bool) -> String:
	if value == null:
		return "—"
	if value is String:
		var text: String = (value as String).strip_edges()
		if text == "":
			return "—"
		if text.ends_with("%"):
			return text
		if not text.is_valid_float():
			return text
		value = text.to_float()
	if value is int or value is float:
		var f: float = float(value)
		if is_at_most_one and f < 1.0 and f > 0.0:
			f *= 100.0
		return "%d%%" % int(round(f))
	return str(value)


func _map_text(mapping: Dictionary, code: String) -> String:
	if code == "":
		return "—"
	if mapping.has(code):
		return str(mapping[code])
	return code


func _to_bool(value: Variant) -> bool:
	if value is bool:
		return bool(value)
	if value is int or value is float:
		return float(value) != 0.0
	var text: String = str(value).strip_edges().to_lower()
	return text == "true" or text == "1" or text == "yes" or text == "是"


func _to_float(value: Variant, default_value: float = 0.0) -> float:
	if value is int or value is float:
		return float(value)
	if value is String:
		var text: String = (value as String).strip_edges()
		if text.is_valid_float():
			return text.to_float()
	return default_value


func _to_int(value: Variant, default_value: int = 0) -> int:
	if value is int:
		return int(value)
	if value is float:
		return int(round(float(value)))
	if value is String:
		var text: String = (value as String).strip_edges()
		if text.is_valid_int():
			return text.to_int()
		if text.is_valid_float():
			return int(round(text.to_float()))
	return default_value


# ============================================================ 页签：装备法宝（M4-6）

func _build_equipment_tab() -> void:
	var gs := get_node_or_null("/root/GameState")
	var es: Variant = gs.get("equipment_system") if gs != null else null
	var dt := get_node_or_null("/root/DataTables")
	var used := 0
	var art_used := 0
	var art_max := 3
	if es != null:
		used = es.equipped_ids().size()
		art_used = es.artifact_count()
		art_max = es.artifact_capacity()
	var art_title: String = DataTables.t("equip.section_artifact", "法宝（{used}/{max}）")
	art_title = art_title.replace("{used}", str(art_used)).replace("{max}", str(art_max))
	_section_title("%s（%s %d/5 · %s）" % [
		DataTables.t("panel.tab_equip", "装备法宝"),
		DataTables.t("equip.section_gear", "装备"),
		used,
		art_title,
	])
	var hint_card := _card(Color(UiTheme.MIST, 0.25), Color(0.03, 0.03, 0.03, 0.5))
	var hint := UiTheme.make_label(DataTables.t("equip.hint", ""), 17, Color(UiTheme.MIST, 0.85))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_card.add_child(hint)

	if _equip_status != "":
		var st_color: Color = UiTheme.GOLD_BRIGHT if _equip_status_ok else WARN_COLOR
		var st := UiTheme.make_label(_equip_status, 19, st_color)
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_content.add_child(st)

	for slot in EquipmentSystem.SLOT_IDS:
		_build_equip_slot_row(es, str(slot))

	var rows: Array = []
	if dt != null:
		rows = dt.get_table("equipments")
	for row_v in rows:
		if row_v is Dictionary:
			_build_gear_card(es, row_v as Dictionary)

	var summary: Dictionary = es.set_summary() if es != null else {}
	if not summary.is_empty():
		_section_title(DataTables.t("equip.section_set", "套装"), UiTheme.TEAL)
		for sid in summary:
			var info: Dictionary = summary[sid]
			var card := _card(Color(UiTheme.TEAL, 0.35), Color(0.03, 0.03, 0.03, 0.55))
			var line := "%s　·　%d/5" % [str(info.get("name", sid)), int(info.get("count", 0))]
			var two := DataTables.t("equip.set_bonus_2", "二件套") + (" ✓" if bool(info.get("two_active", false)) else " —")
			var four := DataTables.t("equip.set_bonus_4", "四件套") + (" ✓" if bool(info.get("four_active", false)) else " —")
			var l := UiTheme.make_label(line + "　｜　" + two + "　｜　" + four, 19, UiTheme.MOON)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(l)

	_section_title(DataTables.t("equip.artifact_owned", "法宝"), UiTheme.GOLD)
	if es != null:
		for inst in es.artifacts_list():
			if inst is Dictionary:
				_build_artifact_card(es, inst as Dictionary)
	var art_rows: Array = []
	if dt != null:
		art_rows = dt.get_table("artifacts")
	for row_v in art_rows:
		if not (row_v is Dictionary):
			continue
		var row: Dictionary = row_v
		var aid := str(row.get("id", ""))
		if aid != "" and not es.artifact_has(aid):
			_build_refine_card(es, row)


func _build_equip_slot_row(es: Variant, slot: String) -> void:
	var inst: Dictionary = es.slot_equipped(slot) if es != null else {}
	var row: Dictionary = es.equip_row(str(inst.get("id", ""))) if es != null else {}
	var card := _card(Color(UiTheme.MIST, 0.30), Color(0.03, 0.03, 0.03, 0.5))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	card.add_child(head)
	var slot_l := UiTheme.make_label(_equip_slot_label(slot), 19, UiTheme.MIST)
	slot_l.custom_minimum_size = Vector2(96, 0)
	head.add_child(slot_l)
	if row.is_empty():
		var empty_l := UiTheme.make_label(DataTables.t("equip.empty_slot", "空槽"), 19, Color(UiTheme.MIST, 0.6))
		head.add_child(empty_l)
		return
	var name_l := UiTheme.make_label(str(row.get("name", "")), 21, UiTheme.MOON)
	head.add_child(name_l)
	var rank_row: Dictionary = es.rank_row(str(row.get("rank", "")))
	if not rank_row.is_empty():
		var rank_l := UiTheme.make_label("%s·%s" % [DataTables.t("equip.rank", "品阶"), str(rank_row.get("label", ""))], 17, Color("#D9C48A"))
		head.add_child(rank_l)
	var affix_names := _affix_names(str(row.get("affixes", "")))
	if affix_names != "":
		var aff_l := UiTheme.make_label(DataTables.t("equip.affix", "词条") + "：" + affix_names, 17, Color(UiTheme.TEAL.lightened(0.2)))
		aff_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(aff_l)
	var stat_line := _gear_stat_line(row)
	if stat_line != "":
		var stat_l := UiTheme.make_label(stat_line, 18, Color(UiTheme.MOON, 0.85))
		stat_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(stat_l)
	var btn := UiTheme.make_button(DataTables.t("equip.unequip", "卸下"), 18)
	btn.custom_minimum_size = Vector2(120, 38)
	btn.name = "EquipUnequip_%s" % slot
	btn.pressed.connect(_on_equip_unequip.bind(slot))
	card.add_child(btn)


func _build_gear_card(es: Variant, row: Dictionary) -> void:
	var id := str(row.get("id", ""))
	if id == "":
		return
	var equipped: bool = es != null and es.has_equipment(id)
	var border := UiTheme.GOLD if equipped else Color(UiTheme.MIST, 0.30)
	var card := _card(border, Color(0.03, 0.03, 0.03, 0.55))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	card.add_child(head)
	var badge := "●" if equipped else "○"
	var badge_l := UiTheme.make_label(badge, 17, UiTheme.GOLD_BRIGHT if equipped else Color(UiTheme.MIST, 0.7))
	head.add_child(badge_l)
	var name_l := UiTheme.make_label(str(row.get("name", id)), 21, UiTheme.MOON)
	head.add_child(name_l)
	var slot_l := UiTheme.make_label(_equip_slot_label(str(row.get("slot", ""))), 17, UiTheme.MIST)
	head.add_child(slot_l)
	var rank_row: Dictionary = es.rank_row(str(row.get("rank", ""))) if es != null else {}
	if not rank_row.is_empty():
		var rank_l := UiTheme.make_label(str(rank_row.get("label", "")), 17, Color("#D9C48A"))
		head.add_child(rank_l)
	var set_id := str(row.get("set_id", ""))
	if set_id != "":
		var srow: Dictionary = es.set_row(set_id) if es != null else {}
		if not srow.is_empty():
			var set_l := UiTheme.make_label(DataTables.t("equip.set_name", "套装「{name}」").replace("{name}", str(srow.get("name", set_id))), 17, Color("#D9C48A"))
			card.add_child(set_l)
	var stat_line := _gear_stat_line(row)
	if stat_line != "":
		var stat_l := UiTheme.make_label(stat_line, 18, Color(UiTheme.MOON, 0.85))
		stat_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(stat_l)
	var affix_names := _affix_names(str(row.get("affixes", "")))
	if affix_names != "":
		var aff_l := UiTheme.make_label(DataTables.t("equip.affix", "词条") + "：" + affix_names, 17, Color(UiTheme.TEAL.lightened(0.2)))
		aff_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(aff_l)
	var btn := UiTheme.make_button(DataTables.t("equip.unequip" if equipped else "equip.wear", "卸下" if equipped else "装备"), 18)
	btn.custom_minimum_size = Vector2(120, 38)
	btn.name = "GearBtn_%s" % id
	btn.pressed.connect(_on_equip_wear.bind(id) if not equipped else _on_gear_card_unequip.bind(id))
	card.add_child(btn)


func _build_artifact_card(es: Variant, inst: Dictionary) -> void:
	var aid := str(inst.get("id", ""))
	var row: Dictionary = es.artifact_row(aid) if es != null else {}
	if row.is_empty():
		return
	var card := _card(UiTheme.GOLD, Color(0.04, 0.035, 0.03, 0.6))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	card.add_child(head)
	var name_l := UiTheme.make_label(str(row.get("name", aid)), 21, UiTheme.MOON)
	head.add_child(name_l)
	var lv := int(_to_int(inst.get("level", 1), 1))
	var eh := int(_to_int(inst.get("enhance", 0), 0))
	var lv_l := UiTheme.make_label(DataTables.t("equip.nourish_lv", "蕴养 Lv.{lv}").replace("{lv}", str(lv)), 17, Color("#D9C48A"))
	head.add_child(lv_l)
	var eh_l := UiTheme.make_label(DataTables.t("equip.enhance_lv", "强化 +{lv}").replace("{lv}", str(eh)), 17, Color("#D9C48A"))
	head.add_child(eh_l)
	if bool(inst.get("spirit", false)):
		var sp_l := UiTheme.make_label(DataTables.t("equip.spirit", "器灵·{name}").replace("{name}", str(row.get("spirit_name", ""))), 17, UiTheme.GOLD_BRIGHT)
		card.add_child(sp_l)
	else:
		var sp_l := UiTheme.make_label(DataTables.t("equip.spirit_asleep", "器灵未觉醒"), 17, Color(UiTheme.MIST, 0.7))
		card.add_child(sp_l)
	var stat_line := _gear_stat_line(row)
	if stat_line != "":
		var stat_l := UiTheme.make_label(stat_line, 18, Color(UiTheme.MOON, 0.85))
		stat_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(stat_l)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	card.add_child(btns)
	var nour_btn := UiTheme.make_button(DataTables.t("equip.nourish", "蕴养"), 18)
	nour_btn.custom_minimum_size = Vector2(120, 38)
	nour_btn.name = "ArtifactNourish_%s" % aid
	nour_btn.pressed.connect(_on_artifact_action.bind(aid, "nourish"))
	btns.add_child(nour_btn)
	var enh_btn := UiTheme.make_button(DataTables.t("equip.enhance", "强化"), 18)
	enh_btn.custom_minimum_size = Vector2(120, 38)
	enh_btn.name = "ArtifactEnhance_%s" % aid
	enh_btn.pressed.connect(_on_artifact_action.bind(aid, "enhance"))
	btns.add_child(enh_btn)
	var un_btn := UiTheme.make_button(DataTables.t("equip.unequip", "卸下"), 18)
	un_btn.custom_minimum_size = Vector2(120, 38)
	un_btn.name = "ArtifactUnequip_%s" % aid
	un_btn.pressed.connect(_on_artifact_action.bind(aid, "unequip"))
	btns.add_child(un_btn)


func _build_refine_card(es: Variant, row: Dictionary) -> void:
	var aid := str(row.get("id", ""))
	if aid == "":
		return
	var card := _card(Color(UiTheme.MIST, 0.30), Color(0.03, 0.03, 0.03, 0.55))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	card.add_child(head)
	var name_l := UiTheme.make_label(str(row.get("name", aid)), 21, UiTheme.MOON)
	head.add_child(name_l)
	var desc := str(row.get("desc", ""))
	if desc != "":
		var desc_l := UiTheme.make_label(desc, 17, Color(UiTheme.MOON, 0.82))
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(desc_l)
	var mat := str(row.get("craft_material", ""))
	var n := int(_to_int(row.get("craft_count", 1), 1))
	var common: String = es.rule_str("refine_common_material", "dao_sui") if es != null else "dao_sui"
	var m: int = int(es.rule("refine_common_count", 1.0)) if es != null else 1
	var cost_l := UiTheme.make_label(DataTables.t("equip.refine_cost", "炼器消耗：主材 {mat}×{n} + 副材 {common}×{m}")\
		.replace("{mat}", mat).replace("{n}", str(n)).replace("{common}", common).replace("{m}", str(m)), 17, Color(UiTheme.MIST, 0.85))
	cost_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(cost_l)
	var btn := UiTheme.make_button(DataTables.t("equip.refine", "炼器"), 18)
	btn.custom_minimum_size = Vector2(120, 38)
	btn.name = "RefineBtn_%s" % aid
	btn.pressed.connect(_on_artifact_action.bind(aid, "refine"))
	card.add_child(btn)


# ---- 回调 ----

func _set_equip_status(text: String, ok: bool) -> void:
	_equip_status = text
	_equip_status_ok = ok


func _on_equip_wear(id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	var es: Variant = gs.get("equipment_system") if gs != null else null
	if es == null:
		return
	var res: Dictionary = es.equip(id)
	if res.get("ok", false):
		_set_equip_status(DataTables.t("equip.ok_wear", "已穿上「{name}」").replace("{name}", _gear_name(id)), true)
	else:
		_set_equip_status(_equip_reason(str(res.get("reason", ""))), false)
	_rebuild(true)


func _on_gear_card_unequip(id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	var es: Variant = gs.get("equipment_system") if gs != null else null
	if es == null:
		return
	for slot in EquipmentSystem.SLOT_IDS:
		if str(es.slot_equipped(str(slot)).get("id", "")) == id:
			es.unequip(str(slot))
			_set_equip_status(DataTables.t("equip.ok_unequip", "已卸下「{name}」").replace("{name}", _gear_name(id)), true)
			break
	_rebuild(true)


func _on_equip_unequip(slot: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	var es: Variant = gs.get("equipment_system") if gs != null else null
	if es == null:
		return
	var inst: Dictionary = es.slot_equipped(slot)
	var res: Dictionary = es.unequip(slot)
	if res.get("ok", false):
		_set_equip_status(DataTables.t("equip.ok_unequip", "已卸下「{name}」").replace("{name}", _gear_name(str(inst.get("id", "")))), true)
	else:
		_set_equip_status(_equip_reason(str(res.get("reason", ""))), false)
	_rebuild(true)


func _on_artifact_action(id: String, action: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	var es: Variant = gs.get("equipment_system") if gs != null else null
	if es == null:
		return
	match action:
		"nourish":
			var res: Dictionary = es.nourish(id)
			if res.get("ok", false):
				if bool(res.get("spirit", false)):
					var row: Dictionary = es.artifact_row(id)
					_set_equip_status(DataTables.t("equip.ok_spirit", "器灵「{name}」已觉醒").replace("{name}", str(row.get("spirit_name", ""))), true)
				else:
					_set_equip_status(DataTables.t("equip.ok_nourish", "蕴养至 Lv.{lv}").replace("{lv}", str(res.get("level", 1))), true)
			else:
				_set_equip_status(_equip_reason(str(res.get("reason", ""))), false)
		"enhance":
			var res: Dictionary = es.enhance(id)
			if res.get("ok", false):
				if bool(res.get("success", false)):
					_set_equip_status(DataTables.t("equip.ok_enhance", "强化至 +{lv}").replace("{lv}", str(res.get("level", 0))), true)
				else:
					_set_equip_status(DataTables.t("equip.ok_enhance_fail", "强化失败，掉 1 级（+{lv}）").replace("{lv}", str(res.get("level", 0))), false)
			else:
				_set_equip_status(_equip_reason(str(res.get("reason", ""))), false)
		"unequip":
			var res: Dictionary = es.unequip_artifact(id)
			if res.get("ok", false):
				_set_equip_status(DataTables.t("equip.ok_unequip", "已卸下「{name}」").replace("{name}", _artifact_name(id)), true)
			else:
				_set_equip_status(_equip_reason(str(res.get("reason", ""))), false)
		"refine":
			var res: Dictionary = es.refine_artifact(id)
			if res.get("ok", false):
				_set_equip_status(DataTables.t("equip.ok_refine", "炼器成功，得「{name}」").replace("{name}", _artifact_name(id)), true)
			else:
				_set_equip_status(_equip_reason(str(res.get("reason", ""))), false)
	_rebuild(true)


# ---- 文案辅助 ----

func _equip_slot_label(slot: String) -> String:
	match slot:
		"weapon":
			return DataTables.t("equip.slot_weapon", "武器")
		"armor":
			return DataTables.t("equip.slot_armor", "衣服")
		"helmet":
			return DataTables.t("equip.slot_helmet", "头盔")
		"boots":
			return DataTables.t("equip.slot_boots", "鞋")
		"accessory":
			return DataTables.t("equip.slot_accessory", "饰品")
	return slot


func _gear_name(id: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt == null:
		return id
	var row: Dictionary = dt.find_row("equipments", "id", id)
	return str(row.get("name", id)) if not row.is_empty() else id


func _artifact_name(id: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt == null:
		return id
	var row: Dictionary = dt.find_row("artifacts", "id", id)
	return str(row.get("name", id)) if not row.is_empty() else id


func _affix_names(ids: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt == null or ids.strip_edges() == "":
		return ""
	var parts: Array = []
	for part in ids.split(";"):
		var p := part.strip_edges()
		if p == "":
			continue
		var row: Dictionary = dt.find_row("affixes", "id", p)
		if not row.is_empty():
			parts.append(str(row.get("name", p)))
	return "、".join(parts)


func _gear_stat_line(row: Dictionary) -> String:
	var parts: Array = []
	_push_stat(parts, row.get("base_atk", 0.0), "equip.stat_atk")
	_push_stat(parts, row.get("base_def", 0.0), "equip.stat_def")
	_push_stat(parts, row.get("base_hp", 0.0), "equip.stat_hp")
	_push_stat(parts, row.get("base_mp", 0.0), "equip.stat_mp")
	_push_stat(parts, row.get("base_speed", 0.0), "equip.stat_speed")
	_push_stat(parts, row.get("crit_add", 0.0), "equip.stat_crit")
	_push_stat(parts, row.get("dodge_add", 0.0), "equip.stat_dodge")
	return "　｜　".join(parts)


func _push_stat(parts: Array, v: Variant, loc_key: String) -> void:
	var n := _to_float(v, 0.0)
	if n <= 0.0:
		return
	var shown := str(int(round(n))) if absf(n - round(n)) < 1e-6 else "%.2f" % n
	parts.append(DataTables.t(loc_key, "{v}").replace("{v}", shown))


func _equip_reason(reason: String) -> String:
	var max := 3
	var gs := get_node_or_null("/root/GameState")
	var es: Variant = gs.get("equipment_system") if gs != null else null
	if es != null:
		max = es.artifact_capacity()
	match reason:
		"unknown":
			return DataTables.t("equip.reason_unknown", "装备不存在")
		"already_equipped":
			return DataTables.t("equip.reason_already_equipped", "该装备已在身上")
		"empty_slot":
			return DataTables.t("equip.reason_empty_slot", "槽位为空")
		"slots_full":
			return DataTables.t("equip.reason_slots_full", "法宝槽位已满（{max} 件）").replace("{max}", str(max))
		"not_equipped":
			return DataTables.t("equip.reason_not_equipped", "法宝未携带")
		"no_material":
			return DataTables.t("equip.reason_no_material", "材料不足")
		"no_money":
			return DataTables.t("equip.reason_no_money", "浮生钱不足")
		"max_level":
			return DataTables.t("equip.reason_max_level", "已达上限")
		"not_found":
			return DataTables.t("equip.reason_not_found", "法宝不存在")
		_:
			return reason
