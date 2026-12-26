extends Control

const GameConfig = preload("res://scripts/GameConfig.gd")

const TIPSY_FEEDBACK_INTENSITY: float = 0.42

var hud = null
var ui_font: Font
var _state: Dictionary = {}
var _hit_flash: float = 0.0
var _block_spark: float = 0.0
var _dodge_pulse: float = 0.0
var _tipsy_show_timer: float = 0.0
var _text_flash_timer: float = 0.0
var _empty_x_timer: float = 0.0
var _empty_x_slot: int = -1
var _last_tipsy: int = 0
var _last_tipsy_seq: int = -1
var _last_empty_time: int = 0
var _tier_colors: Array[Color] = [
	Color(0.62, 0.48, 0.28, 0.92),
	Color(0.78, 0.64, 0.34, 0.94),
	Color(0.86, 0.54, 0.26, 0.95),
	Color(0.92, 0.36, 0.22, 0.96),
	Color(0.98, 0.24, 0.20, 0.98),
]

var _lt_bg: ColorRect
var _lt_level: Label
var _lt_mp_fill: ColorRect
var _lt_stam_fill: ColorRect
var _lt_stam_segs: Array[ColorRect] = []
var _shield_bg: ColorRect
var _shield_bar: ColorRect
var _shield_label: Label
var _qb_bg: ColorRect
var _qb_cells: Array[ColorRect] = []
var _qb_icons: Array[ColorRect] = []
var _qb_labels: Array[Label] = []
var _empty_x: Label
var _bl_bg: ColorRect
var _bl_title: Label
var _block_label: Label
var _block_pips: Array[ColorRect] = []
var _gourd_body: ColorRect
var _gourd_neck: ColorRect
var _gourd_fill: ColorRect
var _gourd_pointer: ColorRect
var _tipsy_bar_bg: ColorRect
var _tipsy_bar_fill: ColorRect
var _tipsy_bar_ptr: ColorRect
var _gourd_ticks: Array[ColorRect] = []
var _tier_rows: Array[ColorRect] = []
var _tier_labels: Array[Label] = []
var _gourd_label: Label
var _drink_label: Label
var _drink_bar: ColorRect
var _sk_bg: ColorRect
var _sk_title: Label
var _sk_labels: Array[Label] = []
var _sk_cd_bars: Array[ColorRect] = []
var _sk_cd_bgs: Array[ColorRect] = []
var _parry_edges: Array[ColorRect] = []
var _tipsy_edges: Array[ColorRect] = []
var _tipsy_ghosts: Array[ColorRect] = []
var _hit_overlay: ColorRect
var _spark_overlay: ColorRect
var _dodge_overlay: ColorRect
var _dodge_ring: Array[ColorRect] = []
var _dodge_text: Label
var _block_text: Label

func setup(hud_node) -> void:
	hud = hud_node
	ui_font = _build_font()
	_build()

func _build_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "SimSun",
		"Noto Sans CJK SC", "Source Han Sans SC", "DengXian", "sans-serif",
	])
	sf.allow_system_fallback = true
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return sf

func _rect(color: Color, x: float, y: float, r: float, b: float, parent: Node = null) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 0.0
	c.anchor_bottom = 0.0
	c.offset_left = x
	c.offset_top = y
	c.offset_right = r
	c.offset_bottom = b
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else self).add_child(c)
	return c

func _label(text: String, size: int, color: Color, x: float, y: float, r: float, b: float, parent: Node = null) -> Label:
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	if ui_font != null:
		l.add_theme_font_override("font", ui_font)
	l.anchor_left = 0.0
	l.anchor_top = 0.0
	l.anchor_right = 0.0
	l.anchor_bottom = 0.0
	l.offset_left = x
	l.offset_top = y
	l.offset_right = r
	l.offset_bottom = b
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else self).add_child(l)
	return l

func _build() -> void:
	_lt_bg = _rect(Color(0.07, 0.08, 0.10, 0.80), 18.0, 74.0, 318.0, 122.0)
	_lt_level = _label("等级 1 · 未定流派", 11, Color(1.0, 0.92, 0.70), 22.0, 76.0, 314.0, 92.0)
	_rect(Color(0.14, 0.16, 0.20, 0.95), 22.0, 96.0, 314.0, 101.0)
	_lt_mp_fill = _rect(Color(0.36, 0.62, 0.92, 0.92), 22.0, 96.0, 22.0, 101.0)
	_label("灵力", 9, Color(0.72, 0.86, 1.0), 24.0, 92.0, 62.0, 103.0)
	_rect(Color(0.14, 0.16, 0.20, 0.95), 22.0, 108.0, 314.0, 114.0)
	_lt_stam_fill = _rect(Color(0.60, 0.88, 0.82, 0.92), 22.0, 108.0, 22.0, 114.0)
	_label("体力", 9, Color(0.80, 0.94, 0.90), 24.0, 104.0, 62.0, 116.0)
	for i in range(1, 4):
		var sx: float = 22.0 + 292.0 * float(i) / 4.0
		_lt_stam_segs.append(_rect(Color(0.05, 0.06, 0.08, 0.85), sx, 108.0, sx + 2.0, 114.0))
	_block_label = _label("", 10, Color(0.86, 0.90, 0.94), 22.0, 116.0, 204.0, 134.0)
	_block_pips.clear()
	for i in range(GameConfig.BLOCK_MAX_PIPS):
		var bx: float = 22.0 + float(i) * 52.0
		_block_pips.append(_rect(Color(0.18, 0.19, 0.21, 0.95), bx, 136.0, bx + 48.0, 144.0))
	_shield_label = _label("衰减", 9, Color(0.72, 0.86, 0.96), 210.0, 116.0, 246.0, 134.0)
	_shield_bg = _rect(Color(0.14, 0.16, 0.20, 0.95), 250.0, 120.0, 302.0, 127.0)
	_shield_bar = _rect(Color(0.72, 0.86, 0.96, 0.95), 250.0, 120.0, 302.0, 127.0)

	_qb_bg = _rect(Color(0.07, 0.08, 0.10, 0.80), 18.0, 394.0, 470.0, 438.0)
	_label("快捷栏 1–4", 10, Color(0.92, 0.88, 0.72), 22.0, 394.0, 140.0, 406.0)
	var wine_icon_colors: Array[Color] = [
		Color(0.86, 0.62, 0.26, 0.98),
		Color(0.58, 0.82, 0.48, 0.98),
		Color(0.92, 0.38, 0.24, 0.98),
		Color(0.42, 0.78, 0.72, 0.98),
	]
	_qb_icons.clear()
	for i in range(GameConfig.WINES.size()):
		var x: float = 22.0 + float(i) * 110.0
		_qb_cells.append(_rect(Color(0.16, 0.18, 0.22, 0.96), x, 408.0, x + 106.0, 434.0))
		_qb_icons.append(_rect(wine_icon_colors[i % wine_icon_colors.size()], x + 4.0, 413.0, x + 15.0, 429.0))
		_qb_labels.append(_label("", 10, Color(0.94, 0.90, 0.78), x + 19.0, 409.0, x + 104.0, 433.0))
	_empty_x = _label("✕", 18, Color(1.0, 0.34, 0.30), 22.0, 404.0, 128.0, 434.0)
	_empty_x.visible = false

	_bl_bg = _rect(Color(0.07, 0.08, 0.10, 0.80), 18.0, 442.0, 288.0, 650.0)
	_bl_title = _label("酒葫芦 · 醉意", 11, Color(0.96, 0.84, 0.54), 24.0, 444.0, 282.0, 460.0)
	_gourd_body = _rect(Color(0.22, 0.16, 0.12, 0.96), 30.0, 500.0, 86.0, 588.0)
	_gourd_neck = _rect(Color(0.22, 0.16, 0.12, 0.96), 44.0, 476.0, 72.0, 500.0)
	_gourd_fill = _rect(_tier_colors[0], 34.0, 588.0, 82.0, 588.0)
	_gourd_pointer = _rect(Color(1.0, 0.92, 0.66, 0.96), 88.0, 584.0, 92.0, 592.0)
	for i in range(1, GameConfig.TIPSY_TIER_THRESHOLDS.size()):
		var th: int = int(GameConfig.TIPSY_TIER_THRESHOLDS[i])
		var ty: float = 588.0 - 112.0 * (float(th) / 100.0)
		_gourd_ticks.append(_rect(Color(0.98, 0.92, 0.70, 0.92), 30.0, ty, 86.0, ty + 2.0))
	for i in range(GameConfig.TIPSY_TIER_NAMES.size()):
		var ry: float = 464.0 + float(i) * 19.0
		var row := _rect(Color(0.14, 0.15, 0.18, 0.92), 100.0, ry, 282.0, ry + 17.0)
		_tier_rows.append(row)
		var lo: int = int(GameConfig.TIPSY_TIER_THRESHOLDS[i])
		var hi: int = int(GameConfig.TIPSY_TIER_THRESHOLDS[i + 1]) if i + 1 < GameConfig.TIPSY_TIER_THRESHOLDS.size() else 100
		_tier_labels.append(_label("%s %d–%d" % [String(GameConfig.TIPSY_TIER_NAMES[i]), lo, hi], 10, Color(0.88, 0.90, 0.92), 104.0, ry, 280.0, ry + 17.0))
	_tipsy_bar_bg = _rect(Color(0.15, 0.16, 0.20, 0.96), 100.0, 562.0, 282.0, 574.0)
	_tipsy_bar_fill = _rect(_tier_colors[0], 100.0, 562.0, 100.0, 574.0)
	_tipsy_bar_ptr = _rect(Color(1.0, 0.94, 0.70, 0.98), 100.0, 559.0, 103.0, 577.0)
	_gourd_label = _label("醉意 0 · 清醒", 11, Color(0.96, 0.90, 0.72), 100.0, 578.0, 282.0, 598.0)
	_drink_label = _label("", 10, Color(0.86, 0.88, 0.90), 100.0, 614.0, 282.0, 632.0)
	_rect(Color(0.14, 0.15, 0.18, 0.95), 100.0, 634.0, 282.0, 642.0)
	_drink_bar = _rect(Color(0.96, 0.74, 0.32, 0.95), 100.0, 634.0, 100.0, 642.0)

	_sk_bg = _rect(Color(0.07, 0.08, 0.10, 0.80), 964.0, 392.0, 1234.0, 504.0)
	_sk_title = _label("技能 Q/E · 酒引 X", 11, Color(0.90, 0.93, 0.96), 968.0, 394.0, 1230.0, 410.0)
	for i in range(3):
		var sy: float = 412.0 + float(i) * 30.0
		_sk_labels.append(_label("", 11, Color(0.88, 0.92, 0.98), 968.0, sy, 1230.0, sy + 20.0))
		_sk_cd_bgs.append(_rect(Color(0.14, 0.16, 0.20, 0.95), 968.0, sy + 21.0, 1230.0, sy + 24.0))
		if i < 2:
			_sk_cd_bars.append(_rect(Color(0.92, 0.82, 0.44, 0.92), 968.0, sy + 21.0, 1230.0, sy + 24.0))

	_parry_edges.append(_rect(Color(1.0, 0.80, 0.28, 0.0), 0.0, 0.0, 6.0, 720.0))
	_parry_edges.append(_rect(Color(1.0, 0.80, 0.28, 0.0), 1274.0, 0.0, 1280.0, 720.0))
	_parry_edges.append(_rect(Color(1.0, 0.80, 0.28, 0.0), 0.0, 0.0, 1280.0, 6.0))
	_parry_edges.append(_rect(Color(1.0, 0.80, 0.28, 0.0), 0.0, 714.0, 1280.0, 720.0))
	_tipsy_edges.append(_rect(Color(0.94, 0.52, 0.22, 0.0), 0.0, 0.0, 14.0, 720.0))
	_tipsy_edges.append(_rect(Color(0.94, 0.52, 0.22, 0.0), 1266.0, 0.0, 1280.0, 720.0))
	_tipsy_ghosts.append(_rect(Color(0.98, 0.74, 0.42, 0.0), 14.0, 0.0, 24.0, 720.0))
	_tipsy_ghosts.append(_rect(Color(0.98, 0.74, 0.42, 0.0), 1256.0, 0.0, 1266.0, 720.0))
	_hit_overlay = _rect(Color(0.96, 0.16, 0.14, 0.0), 0.0, 0.0, 1280.0, 720.0)
	_spark_overlay = _rect(Color(1.0, 0.92, 0.56, 0.0), 500.0, 440.0, 780.0, 474.0)
	_dodge_overlay = _rect(Color(0.56, 0.90, 1.0, 0.0), 0.0, 0.0, 1280.0, 720.0)
	_dodge_ring.append(_rect(Color(0.82, 0.96, 1.0, 0.0), 0.0, 0.0, 1280.0, 10.0))
	_dodge_ring.append(_rect(Color(0.82, 0.96, 1.0, 0.0), 0.0, 710.0, 1280.0, 720.0))
	_dodge_ring.append(_rect(Color(0.82, 0.96, 1.0, 0.0), 0.0, 0.0, 10.0, 720.0))
	_dodge_ring.append(_rect(Color(0.82, 0.96, 1.0, 0.0), 1270.0, 0.0, 1280.0, 720.0))
	_dodge_text = _label("闪避", 22, Color(0.88, 0.98, 1.0), 560.0, 480.0, 720.0, 520.0)
	_dodge_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dodge_text.visible = false
	_block_text = _label("格挡", 22, Color(1.0, 0.94, 0.62), 560.0, 480.0, 720.0, 520.0)
	_block_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_block_text.visible = false

func update(state: Dictionary) -> void:
	var prev_tipsy: int = int(_state.get("tipsy", 0))
	_state = state
	var tipsy_now: int = clampi(int(state.get("tipsy", 0)), 0, 100)
	var tipsy_seq: int = int(state.get("tipsy_change_seq", 0))
	if tipsy_now != prev_tipsy or int(state.get("tipsy_direction", 0)) != 0 or bool(state.get("tipsy_changing", false)) or (_last_tipsy_seq >= 0 and tipsy_seq != _last_tipsy_seq):
		_tipsy_show_timer = 2.2
	_last_tipsy_seq = tipsy_seq
	var empty_events: Array = state.get("empty_slot_events", [])
	if not empty_events.is_empty():
		var last_ev: Dictionary = empty_events[empty_events.size() - 1]
		var ev_time: int = int(last_ev.get("time", 0))
		if ev_time > _last_empty_time:
			_last_empty_time = ev_time
			_empty_x_timer = 1.2
			_empty_x_slot = clampi(int(last_ev.get("slot", 1)) - 1, 0, 3)
	_last_tipsy = tipsy_now
	_refresh()

func set_paused(is_paused: bool) -> void:
	_state["paused"] = is_paused
	_refresh()

func flash_hit() -> void:
	_hit_flash = 0.24

func flash_block_spark() -> void:
	_block_spark = 0.35
	_text_flash_timer = 0.45

func flash_dodge() -> void:
	_dodge_pulse = 0.48
	_text_flash_timer = 0.50

func _process(delta: float) -> void:
	var prev_hit: float = _hit_flash
	var prev_spark: float = _block_spark
	var prev_dodge: float = _dodge_pulse
	var prev_tipsy_show: float = _tipsy_show_timer
	var prev_text: float = _text_flash_timer
	var prev_empty: float = _empty_x_timer
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_block_spark = maxf(0.0, _block_spark - delta)
	_dodge_pulse = maxf(0.0, _dodge_pulse - delta)
	_tipsy_show_timer = maxf(0.0, _tipsy_show_timer - delta)
	_text_flash_timer = maxf(0.0, _text_flash_timer - delta)
	_empty_x_timer = maxf(0.0, _empty_x_timer - delta)
	if _hit_flash != prev_hit or _block_spark != prev_spark or _dodge_pulse != prev_dodge or _tipsy_show_timer != prev_tipsy_show or _text_flash_timer != prev_text or _empty_x_timer != prev_empty:
		_refresh()

func _refresh() -> void:
	if _lt_bg == null:
		return
	var paused: bool = bool(_state.get("paused", false))
	var show_panels: bool = not paused and (hud == null or hud.system_hud_enabled)
	if show_panels and hud != null:
		show_panels = not hud.dialogue_panel.visible and not hud.end_card_panel.visible and not hud.death_panel.visible
	var stage: int = 4
	if hud != null:
		stage = int(hud.get("hud_stage"))
	var s1: bool = show_panels and stage >= GameConfig.HUD_STAGE_1
	var s2: bool = show_panels and stage >= GameConfig.HUD_STAGE_2
	var s3: bool = show_panels and stage >= GameConfig.HUD_STAGE_3
	var tipsy_now: int = clampi(int(_state.get("tipsy", 0)), 0, 100)
	_lt_bg.visible = s1
	_lt_level.visible = s1
	_lt_mp_fill.visible = s1
	_lt_stam_fill.visible = s1
	for c in _lt_stam_segs:
		c.visible = s1
	var beff: float = clampf(float(_state.get("block_effect", 1.0)), 0.0, 1.0)
	var bp: int = int(_state.get("block_pips", 0))
	var blocking_now: bool = s1 and bool(_state.get("blocking", false)) and beff > 0.0001
	var bbreak: float = float(_state.get("block_break", 0.0))
	var b_requires: bool = bool(_state.get("block_requires_release", false))
	var b_stop: String = str(_state.get("block_stop_reason", ""))
	var show_block_section: bool = s1 and (blocking_now or bbreak > 0.0 or bp > 0 or b_requires)
	_lt_bg.offset_bottom = 158.0 if show_block_section else 122.0
	_block_label.visible = show_block_section
	for c in _block_pips:
		c.visible = show_block_section
	var show_decay: bool = blocking_now and beff > 0.001 and beff < 0.999
	_shield_bg.visible = show_decay
	_shield_bar.visible = show_decay
	_shield_label.visible = show_decay
	_qb_bg.visible = s2
	_bl_bg.visible = s2
	_sk_bg.visible = s2
	for c in _qb_cells:
		c.visible = s2
	for c in _qb_icons:
		c.visible = s2
	for l in _qb_labels:
		l.visible = s2
	var show_tiers: bool = s2 and _tipsy_show_timer > 0.0
	for c in _tier_rows:
		c.visible = show_tiers
	for l in _tier_labels:
		l.visible = show_tiers
	for c in _gourd_ticks:
		c.visible = show_tiers
	for c in _sk_labels:
		c.visible = s2
	_gourd_body.visible = s2
	_gourd_neck.visible = s2
	_gourd_fill.visible = s2 and tipsy_now > 0
	_gourd_pointer.visible = s2
	_tipsy_bar_bg.visible = s2
	_tipsy_bar_fill.visible = s2 and tipsy_now > 0
	_tipsy_bar_ptr.visible = s2
	for i in range(_sk_cd_bgs.size()):
		_sk_cd_bgs[i].visible = false
	_bl_title.visible = s2
	_gourd_label.visible = s2
	_drink_label.visible = s2 and (float(_state.get("drink_progress", 0.0)) > 0.0 or float(_state.get("wine_lure", 0.0)) > 0.0)
	_drink_bar.visible = s2 and float(_state.get("drink_progress", 0.0)) > 0.0
	_sk_title.visible = s2
	_empty_x.visible = s2 and _empty_x_timer > 0.0
	if _empty_x.visible:
		_empty_x.offset_left = 22.0 + float(_empty_x_slot) * 110.0
		_empty_x.offset_right = _empty_x.offset_left + 106.0

	_lt_level.text = "Lv1 · %s" % str(_state.get("school_name", "未定流派"))
	var mp_now: int = int(_state.get("mp", 0))
	var mp_max: int = maxi(int(_state.get("mp_max", 1)), 1)
	_lt_mp_fill.offset_right = 22.0 + 292.0 * clampf(float(mp_now) / float(mp_max), 0.0, 1.0)
	var st_now: float = float(_state.get("stamina", 0.0))
	var st_max: float = maxf(float(_state.get("stamina_max", 100.0)), 1.0)
	_lt_stam_fill.offset_right = 22.0 + 292.0 * clampf(st_now / st_max, 0.0, 1.0)
	_lt_stam_fill.color = Color(1.0, 0.44, 0.30, 0.98) if float(_state.get("stamina_flash", 0.0)) > 0.0 else Color(0.60, 0.88, 0.82, 0.92)
	for i in range(_block_pips.size()):
		_block_pips[i].color = Color(0.88, 0.72, 0.26, 0.98) if i < bp else Color(0.18, 0.19, 0.21, 0.95)
	var shield_col: Color = Color(0.94, 0.92, 0.72, 0.96) if beff > 0.66 else (Color(0.92, 0.66, 0.38, 0.96) if beff > 0.33 else Color(0.84, 0.30, 0.26, 0.96))
	_shield_bar.color = shield_col
	_shield_bar.offset_right = 250.0 + 52.0 * beff
	_shield_label.add_theme_color_override("font_color", shield_col)
	if bbreak > 0.0:
		_block_label.text = "破防喘气 %.1fs" % bbreak
		_block_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.42))
	elif blocking_now:
		_block_label.text = "格挡中 · 减伤 %d%%" % int(round(beff * GameConfig.BLOCK_DAMAGE_REDUCTION * 100.0))
		_block_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	elif b_requires:
		if b_stop == "decay" or beff <= 0.001:
			_block_label.text = "格挡耗尽 · 松开重按"
			_block_label.add_theme_color_override("font_color", Color(0.98, 0.62, 0.36))
		else:
			_block_label.text = "格挡已释放 · 松开重按"
			_block_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	else:
		_block_label.text = "格挡值 %d / %d" % [bp, GameConfig.BLOCK_MAX_PIPS]
		_block_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))

	var wines: Array = _state.get("wines", [])
	for i in range(_qb_labels.size()):
		if i < wines.size():
			var w: Dictionary = wines[i]
			var cnt: int = int(w.get("count", 0))
			var text: String = "%d %s %s" % [int(w.get("slot", i + 1)), str(w.get("name", "")), "∞" if GameConfig.WINE_INFINITE else "×%d" % cnt]
			_qb_labels[i].text = text
			_qb_labels[i].add_theme_color_override("font_color", Color(0.94, 0.90, 0.76) if cnt > 0 or GameConfig.WINE_INFINITE else Color(0.54, 0.55, 0.58))
		else:
			_qb_labels[i].text = ""

	var tipsy: int = tipsy_now
	var tier: int = 0
	for i in range(GameConfig.TIPSY_TIER_THRESHOLDS.size()):
		if tipsy >= int(GameConfig.TIPSY_TIER_THRESHOLDS[i]):
			tier = i
	var tcol: Color = _tier_colors[clampi(tier, 0, _tier_colors.size() - 1)]
	var fill_top: float = 588.0 - 112.0 * (float(tipsy) / 100.0)
	_gourd_fill.offset_top = fill_top
	var ptr_top: float = maxf(474.0, fill_top - 4.0)
	_gourd_pointer.offset_top = ptr_top
	_gourd_pointer.offset_bottom = ptr_top + 8.0
	_gourd_fill.color = Color(tcol.r, tcol.g, tcol.b, 0.72)
	_gourd_pointer.color = tcol.lightened(0.35)
	var bar_ratio: float = clampf(float(tipsy) / 100.0, 0.0, 1.0)
	_tipsy_bar_fill.offset_right = 100.0 + 182.0 * bar_ratio
	_tipsy_bar_fill.color = tcol
	_tipsy_bar_ptr.offset_left = 100.0 + 182.0 * bar_ratio
	_tipsy_bar_ptr.offset_right = 100.0 + 182.0 * bar_ratio + 3.0
	_tipsy_bar_ptr.color = tcol.lightened(0.35)
	_gourd_label.text = "醉意 %d · %s" % [tipsy, String(GameConfig.TIPSY_TIER_NAMES[tier])]
	_gourd_label.add_theme_color_override("font_color", tcol)
	for i in range(_tier_rows.size()):
		_tier_rows[i].color = Color(tcol.r, tcol.g, tcol.b, 0.24) if i == tier else Color(0.14, 0.15, 0.18, 0.92)
		_tier_labels[i].add_theme_color_override("font_color", Color(1.0, 0.94, 0.72) if i == tier else Color(0.74, 0.78, 0.82))

	var dp: float = clampf(float(_state.get("drink_progress", 0.0)), 0.0, 1.0)
	_drink_bar.offset_right = 100.0 + 182.0 * dp
	var lure: float = float(_state.get("wine_lure", 0.0))
	if dp > 0.0:
		_drink_label.text = "喝酒进度 %d%% · 受击打断" % int(round(dp * 100.0))
	elif lure > 0.0:
		_drink_label.text = "酒引 %.1fs · X" % lure
	else:
		_drink_label.text = ""

	var skills: Array = _state.get("skills", [])
	var scol: Color = _school_color(str(_state.get("school_id", "")))
	var locked_col: Color = Color(0.66, 0.70, 0.76)
	var has_skill_slots: bool = not skills.is_empty()
	for i in range(2):
		var bar: ColorRect = _sk_cd_bars[i]
		if i < skills.size():
			var s: Dictionary = skills[i]
			var cd: float = float(s.get("cd", 0.0))
			var cd_max: float = maxf(float(s.get("cd_max", 1.0)), 0.001)
			_sk_labels[i].text = "%s %s ｜ %s（%d 灵力）" % [str(s.get("key", "")), str(s.get("name", "")), ("CD %.1fs" % cd) if cd > 0.0 else "就绪", int(s.get("mp", 0))]
			_sk_labels[i].add_theme_color_override("font_color", scol)
			var ratio: float = 1.0 - clampf(cd / cd_max, 0.0, 1.0)
			bar.visible = s2
			_sk_cd_bgs[i].visible = s2
			bar.offset_right = 968.0 + 262.0 * ratio
			bar.color = scol if cd <= 0.0 else Color(0.46, 0.48, 0.52, 0.80)
		else:
			_sk_labels[i].text = ("Q · 待选流派解锁" if i == 0 else "E · 待选流派解锁") if not has_skill_slots else ""
			_sk_labels[i].add_theme_color_override("font_color", locked_col)
			bar.visible = false
			_sk_cd_bgs[i].visible = false
			bar.offset_right = 968.0
	if lure > 0.0:
		_sk_labels[2].text = "X 酒引：剩余 %.1fs" % lure
		_sk_labels[2].add_theme_color_override("font_color", Color(1.0, 0.86, 0.46))
	else:
		_sk_labels[2].text = "X 酒引：先喝酒（1–4）"
		_sk_labels[2].add_theme_color_override("font_color", locked_col)

	var parry: float = float(_state.get("parry", 0.0))
	var parry_a: float = (0.72 if parry > 0.0 else 0.0) if not paused else 0.0
	for e in _parry_edges:
		e.color.a = parry_a
	var edge_a: float = TIPSY_FEEDBACK_INTENSITY * (float(tier) / 4.0) * 0.42
	for e in _tipsy_edges:
		e.color.a = edge_a
	var ghost_a: float = 0.0 if tier < 2 else TIPSY_FEEDBACK_INTENSITY * 0.18 * (float(tier) - 1.0)
	for g in _tipsy_ghosts:
		g.color.a = ghost_a
	_hit_overlay.color.a = (0.24 if _hit_flash > 0.0 else clampf(float(_state.get("hit_flash", 0.0)) / 0.24, 0.0, 1.0) * 0.24) if not paused else 0.0
	_spark_overlay.color.a = clampf(_block_spark / 0.35, 0.0, 1.0) * 0.58 if not paused else 0.0
	var dodge_k: float = clampf(_dodge_pulse / 0.48, 0.0, 1.0)
	_dodge_overlay.color.a = (dodge_k * 0.14 + (0.06 if bool(_state.get("dodging", false)) else 0.0)) if not paused else 0.0
	for r in _dodge_ring:
		r.color.a = dodge_k * 0.85 if not paused else 0.0
	_dodge_text.visible = not paused and _text_flash_timer > 0.0 and _block_spark <= 0.0
	_block_text.visible = not paused and _text_flash_timer > 0.0 and _block_spark > 0.0

func get_bar_flags() -> Dictionary:
	var lt_rect: Array = []
	if _lt_bg != null:
		lt_rect = [_lt_bg.offset_left, _lt_bg.offset_top, _lt_bg.offset_right, _lt_bg.offset_bottom]
	var shield_rect: Array = []
	if _shield_bg != null:
		shield_rect = [_shield_bg.offset_left, _shield_bg.offset_top, _shield_bg.offset_right, _shield_bg.offset_bottom]
	var decay_width: float = 0.0
	if _shield_bar != null:
		decay_width = maxf(0.0, _shield_bar.offset_right - _shield_bar.offset_left)
	var ticks_visible: bool = false
	if not _gourd_ticks.is_empty():
		ticks_visible = _gourd_ticks[0].visible
	var pips_visible: bool = false
	if not _block_pips.is_empty():
		pips_visible = _block_pips[0].visible
	return {
		"block_section_visible": _block_label != null and _block_label.visible,
		"block_label_visible": _block_label != null and _block_label.visible,
		"block_pips_visible": pips_visible,
		"shield_bg_visible": _shield_bg != null and _shield_bg.visible,
		"decay_bar_visible": _shield_bar != null and _shield_bar.visible,
		"decay_bar_width": snappedf(decay_width, 0.1),
		"decay_bar_bounds": shield_rect,
		"extra_long_bar_visible": _shield_bg != null and _shield_bg.visible and (_shield_bg.offset_right - _shield_bg.offset_left) > 64.0,
		"lt_bg_rect": lt_rect,
		"lt_bg_height": (float(lt_rect[3]) - float(lt_rect[1])) if lt_rect.size() == 4 else 0.0,
		"tipsy_bar_bg_visible": _tipsy_bar_bg != null and _tipsy_bar_bg.visible,
		"tipsy_bar_fill_visible": _tipsy_bar_fill != null and _tipsy_bar_fill.visible,
		"gourd_fill_visible": _gourd_fill != null and _gourd_fill.visible,
		"tipsy_ticks_visible": ticks_visible,
		"tipsy_pointer_visible": _tipsy_bar_ptr != null and _tipsy_bar_ptr.visible,
		"empty_x_visible": _empty_x != null and _empty_x.visible,
		"block_label_text": str(_block_label.text) if _block_label != null else "",
	}

func _school_color(school_id: String) -> Color:
	match school_id:
		"sword":
			return Color(0.72, 0.86, 1.0)
		"wine":
			return Color(0.96, 0.74, 0.36)
		"body":
			return Color(0.92, 0.56, 0.42)
		"side":
			return Color(0.62, 0.88, 0.56)
		_:
			return Color(0.86, 0.92, 0.98)

func get_visible_blocks() -> Dictionary:
	var out: Dictionary = {}
	for pair in [["lt_bg", _lt_bg], ["qb_bg", _qb_bg], ["bl_bg", _bl_bg], ["sk_bg", _sk_bg], ["gourd_fill", _gourd_fill], ["drink_bar", _drink_bar]]:
		var n: ColorRect = pair[1]
		if n != null and n.visible:
			out[str(pair[0])] = n.get_global_rect()
	return out
