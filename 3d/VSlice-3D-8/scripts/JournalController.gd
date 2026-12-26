extends CanvasLayer

const GameConfig = preload("res://scripts/GameConfig.gd")
const Chapter1Config = preload("res://scripts/Chapter1Config.gd")

# VSlice-3D-8 最小地图/背包/图鉴：只做数据与可读白盒，不接正式美术。
# M 打开；1/2/3 或点击切页；Esc 关闭。

var main = null
var is_open: bool = false
var page: int = 0
var open_count: int = 0
var _bg: ColorRect
var _panel: ColorRect
var _title: Label
var _hint: Label
var _content: Control
var _tab_buttons: Array[Button] = []
var _font: Font

func setup(main_node) -> void:
	main = main_node

func _ready() -> void:
	layer = 18
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = _build_font()
	_build_ui()

func _build_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "sans-serif"])
	sf.allow_system_fallback = true
	return sf

func _rect(ctrl: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> void:
	ctrl.anchor_left = al
	ctrl.anchor_top = at
	ctrl.anchor_right = ar
	ctrl.anchor_bottom = ab
	ctrl.offset_left = ol
	ctrl.offset_top = ot
	ctrl.offset_right = or_
	ctrl.offset_bottom = ob

func _label(text: String, size: int, color: Color, rect: Array, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	_rect(l, 0.5, 0.5, 0.5, 0.5, rect[0], rect[1], rect[2], rect[3])
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(l)
	return l

func _button(text: String, cb: Callable, rect: Array) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _font)
	b.add_theme_font_size_override("font_size", 15)
	_rect(b, 0.5, 0.5, 0.5, 0.5, rect[0], rect[1], rect[2], rect[3])
	b.pressed.connect(cb)
	_panel.add_child(b)
	return b

func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.015, 0.02, 0.03, 0.78)
	_rect(_bg, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	_panel = ColorRect.new()
	_panel.color = Color(0.05, 0.06, 0.075, 0.98)
	_rect(_panel, 0.5, 0.5, 0.5, 0.5, -560.0, -330.0, 560.0, 330.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_title = _label("荒村图鉴 · 地图 / 背包 / 机制", 24, Color(1.0, 0.90, 0.66), [-530.0, -310.0, 300.0, -276.0])
	_hint = _label("M / Esc 关闭 ｜ 1 地图 ｜ 2 背包 ｜ 3 图鉴", 14, Color(0.72, 0.78, 0.84), [120.0, -306.0, 530.0, -278.0], HORIZONTAL_ALIGNMENT_RIGHT)
	_tab_buttons.clear()
	_tab_buttons.append(_button("地图", func(): set_page(0), [-530.0, -266.0, -390.0, -228.0]))
	_tab_buttons.append(_button("背包", func(): set_page(1), [-380.0, -266.0, -240.0, -228.0]))
	_tab_buttons.append(_button("图鉴", func(): set_page(2), [-230.0, -266.0, -90.0, -228.0]))
	_content = Control.new()
	_rect(_content, 0.5, 0.5, 0.5, 0.5, -530.0, -216.0, 530.0, 306.0)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_content)

func toggle() -> void:
	if is_open:
		close()
	else:
		open()

func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	open_count += 1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()

func close() -> void:
	is_open = false
	visible = false
	if get_tree().paused:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func set_page(p: int) -> void:
	page = clampi(p, 0, 2)
	refresh()

func refresh() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		c.queue_free()
	for i in range(_tab_buttons.size()):
		_tab_buttons[i].add_theme_color_override("font_color", Color(1.0, 0.86, 0.42) if i == page else Color(0.86, 0.90, 0.94))
	match page:
		0:
			_build_map()
		1:
			_build_backpack()
		2:
			_build_codex()

func _build_map() -> void:
	var left: float = 0.0
	var top: float = 0.0
	var w: float = 1040.0
	var h: float = 500.0
	var pct: int = 0
	if main != null and main.chapter1 != null:
		pct = int(round(main.chapter1.exploration_percent()))
	var info := Label.new()
	info.text = "探索度 %d%% · 25/50/75/100%% 档位奖励保留；未探索点只显示轮廓，不自动寻路" % pct
	info.add_theme_font_override("font", _font)
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", Color(0.92, 0.86, 0.62))
	_rect(info, 0.0, 0.0, 0.0, 0.0, left, top, w, top + 26.0)
	_content.add_child(info)
	var map_bg := ColorRect.new()
	map_bg.color = Color(0.10, 0.13, 0.15, 0.95)
	_rect(map_bg, 0.0, 0.0, 0.0, 0.0, left, top + 32.0, left + w, top + 32.0 + h - 40.0)
	_content.add_child(map_bg)
	var gw: float = GameConfig.GROUND_SIZE_X
	var gz: float = GameConfig.GROUND_SIZE_Z
	var ox: float = left + 8.0
	var oy: float = top + 40.0
	var iw: float = w - 16.0
	var ih: float = h - 56.0
	if main != null and main.chapter1 != null:
		var pts: Array = main.chapter1.exploration.built_points()
		for p in pts:
			var pos: Array = p.get("pos", [0.0, 0.0, 0.0])
			var x: float = ox + (float(pos[0]) / gw + 0.5) * iw
			var y: float = oy + (float(pos[2]) / gz + 0.5) * ih
			var explored: bool = bool(p.get("explored", false))
			var dot := ColorRect.new()
			dot.color = Color(0.42, 0.84, 0.58, 0.95) if explored else Color(0.30, 0.34, 0.38, 0.80)
			_rect(dot, 0.0, 0.0, 0.0, 0.0, x - 5.0, y - 5.0, x + 5.0, y + 5.0)
			_content.add_child(dot)
			var tag := Label.new()
			tag.text = str(p.get("name", "")) if explored else "？"
			tag.add_theme_font_override("font", _font)
			tag.add_theme_font_size_override("font_size", 11)
			tag.add_theme_color_override("font_color", Color(0.84, 0.92, 0.86) if explored else Color(0.52, 0.56, 0.60))
			_rect(tag, 0.0, 0.0, 0.0, 0.0, x + 7.0, y - 8.0, x + 150.0, y + 12.0)
			_content.add_child(tag)
	if main != null and main.player != null:
		var pp: Vector3 = main.player.global_position
		var px: float = ox + (pp.x / gw + 0.5) * iw
		var py: float = oy + (pp.z / gz + 0.5) * ih
		var me := ColorRect.new()
		me.color = Color(1.0, 0.82, 0.32, 0.98)
		_rect(me, 0.0, 0.0, 0.0, 0.0, px - 7.0, py - 7.0, px + 7.0, py + 7.0)
		_content.add_child(me)

func _build_backpack() -> void:
	var text: String = "背包（与快捷栏 1–4 同源，只显示数量）\n\n"
	if main != null and main.combat != null:
		for i in range(GameConfig.WINES.size()):
			var w: Dictionary = GameConfig.WINES[i]
			var n: int = int(main.combat.wine_counts[i]) if i < main.combat.wine_counts.size() else 0
			text += "%d  %s ×%d\n" % [int(w.get("slot", i + 1)), str(w.get("name", "")), n]
	text += "\n任务/材料：\n"
	if main != null:
		text += "· 糟魂酿：" + ("已打捞" if bool(main.recovered_broth_obtained) else "未获得") + "\n"
		if main.chapter1 != null:
			text += "· 没送出去的红盖头：" + ("已获得" if bool(main.chapter1.groom_defeated) else "未获得") + "\n"
	text += "· 酒方/材料：本切片不开放商店与炼器\n"
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rect(l, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1040.0, 500.0)
	_content.add_child(l)

func _build_codex() -> void:
	var text: String = "机制图鉴（触发 → 后果 → 解法）\n\n"
	text += "报应暗记：违反规则后叠 1 层暗记，延迟 150–180 秒爆发；预警 20/10/5 秒三段。\n"
	text += "  → 爆发后进入失魂：借皮客/哭丧傀/村民围攻 60 秒，醉意 +15，受伤 +20%。\n"
	text += "  → 解法：土地庙按 F 消账（未爆暗记）、别碰规则动作、失魂时跑或扛。\n\n"
	text += "祟醒：复苏度第 3 格触发 12 秒失控，自动走向本区忌讳物；结束复苏度清零、醉意 +20。\n"
	text += "  → 解法：土地庙供酒降 1 格；入戏时压祟句/残酿技最多停在 2 格。\n\n"
	text += "行当出戏：做错忌讳且当前戏份 > 0 → 清空戏份并复苏度 +1；戏份为 0 只提示。\n"
	text += "  → 解法：重做守祠人三件事重新入戏。\n\n"
	text += "格挡：正面普通伤害 −70%，长按渐衰到 0；背击/月砸/规则报应/失魂/祟醒不可挡。\n"
	text += "  → 解法：短按接招，或翻滚穿无敌帧；格挡值满 5 会破防 2.5 秒。\n\n"
	text += "高度带：ground_melee 0–0.52 / slam 0–0.36 / low_sweep 0–0.88 / anti_air 0.80–1.80。\n"
	text += "  → 解法：月砸与砸地跳离地面；横扫跳或翻滚；高台/屋檐优先。\n"
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rect(l, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1040.0, 500.0)
	_content.add_child(l)

func handle_key(ke: InputEventKey) -> bool:
	if not is_open or ke == null or not ke.pressed or ke.echo:
		return is_open
	match ke.keycode:
		KEY_ESCAPE, KEY_M:
			close()
			return true
		KEY_1:
			set_page(0)
			return true
		KEY_2:
			set_page(1)
			return true
		KEY_3:
			set_page(2)
			return true
	return true

func get_hooks() -> Dictionary:
	var pct: int = 0
	var point_count: int = 0
	var explored_count: int = 0
	if main != null and main.chapter1 != null and main.chapter1.exploration != null:
		pct = int(round(main.chapter1.exploration_percent()))
		var pts: Array = main.chapter1.exploration.built_points()
		point_count = pts.size()
		for p in pts:
			if bool(p.get("explored", false)):
				explored_count += 1
	var wine_rows: Array = []
	if main != null and main.combat != null:
		for i in range(GameConfig.WINES.size()):
			var w: Dictionary = GameConfig.WINES[i]
			var n: int = int(main.combat.wine_counts[i]) if i < main.combat.wine_counts.size() else 0
			wine_rows.append({"slot": int(w.get("slot", i + 1)), "name": str(w.get("name", "")), "count": n})
	return {
		"is_open": is_open,
		"page": page,
		"page_name": ["地图", "背包", "图鉴"][page],
		"open_count": open_count,
		"pages": ["地图", "背包", "图鉴"],
		"map_2_5d": true,
		"auto_pathfinding": false,
		"exploration_percent": pct,
		"map_point_count": point_count,
		"map_explored_count": explored_count,
		"wine_source": "combat.wine_counts / 快捷栏 1–4 同源",
		"backpack_wines": wine_rows,
		"codex_topics": ["报应暗记", "失魂", "祟醒", "行当出戏", "格挡渐衰", "高度带"],
		"mouse_mode": int(Input.mouse_mode),
	}
