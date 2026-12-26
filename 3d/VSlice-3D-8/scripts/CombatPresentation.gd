extends Control

const GameConfig = preload("res://scripts/GameConfig.gd")

const TIPSY_FEEDBACK_INTENSITY: float = 0.42

var hud = null
var ui_font: Font
var _state: Dictionary = {}
var _hit_flash: float = 0.0
var _block_spark: float = 0.0
var _dodge_pulse: float = 0.0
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
var _qb_bg: ColorRect
var _qb_cells: Array[ColorRect] = []
var _qb_labels: Array[Label] = []
var _bl_bg: ColorRect
var _bl_title: Label
var _block_label: Label
var _block_pips: Array[ColorRect] = []
var _gourd_body: ColorRect
var _gourd_neck: ColorRect
var _gourd_fill: ColorRect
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
var _parry_edges: Array[ColorRect] = []
var _tipsy_edges: Array[ColorRect] = []
var _tipsy_ghosts: Array[ColorRect] = []
var _hit_overlay: ColorRect
var _spark_overlay: ColorRect
var _dodge_overlay: ColorRect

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
	_lt_bg = _rect(Color(0.08, 0.09, 0.11, 0.90), 18.0, 138.0, 288.0, 222.0)
	_lt_level = _label("等级 1 · 未定流派", 12, Color(1.0, 0.92, 0.70), 22.0, 140.0, 284.0, 156.0)
	_rect(Color(0.14, 0.16, 0.20, 0.95), 22.0, 158.0, 284.0, 163.0)
	_lt_mp_fill = _rect(Color(0.36, 0.62, 0.92, 0.92), 22.0, 158.0, 22.0, 163.0)
	_label("灵力", 9, Color(0.72, 0.86, 1.0), 24.0, 154.0, 62.0, 165.0)
	_rect(Color(0.14, 0.16, 0.20, 0.95), 22.0, 172.0, 284.0, 178.0)
	_lt_stam_fill = _rect(Color(0.60, 0.88, 0.82, 0.92), 22.0, 172.0, 22.0, 178.0)
	_label("体力", 9, Color(0.80, 0.94, 0.90), 24.0, 167.0, 62.0, 179.0)
	for i in range(1, 4):
		var sx: float = 22.0 + 262.0 * float(i) / 4.0
		_lt_stam_segs.append(_rect(Color(0.05, 0.06, 0.08, 0.85), sx, 172.0, sx + 2.0, 178.0))
	_block_label = _label("格挡值 0 / 5", 11, Color(0.86, 0.90, 0.94), 22.0, 186.0, 284.0, 202.0)
	_block_pips.clear()
	for i in range(GameConfig.BLOCK_MAX_PIPS):
		var bx: float = 22.0 + float(i) * 52.0
		_block_pips.append(_rect(Color(0.18, 0.19, 0.21, 0.95), bx, 206.0, bx + 48.0, 214.0))

	_qb_bg = _rect(Color(0.08, 0.09, 0.11, 0.90), 18.0, 396.0, 470.0, 440.0)
	_label("快捷栏 1–4", 10, Color(0.92, 0.88, 0.72), 22.0, 396.0, 140.0, 408.0)
	for i in range(GameConfig.WINES.size()):
		var x: float = 22.0 + float(i) * 110.0
		_qb_cells.append(_rect(Color(0.15, 0.16, 0.19, 0.95), x, 410.0, x + 106.0, 436.0))
		_qb_labels.append(_label("", 10, Color(0.94, 0.90, 0.78), x + 4.0, 411.0, x + 104.0, 434.0))

	_bl_bg = _rect(Color(0.08, 0.09, 0.11, 0.90), 18.0, 444.0, 288.0, 650.0)
	_bl_title = _label("酒葫芦 · 醉意五档", 11, Color(0.96, 0.84, 0.54), 24.0, 446.0, 282.0, 462.0)
	_gourd_body = _rect(Color(0.22, 0.16, 0.12, 0.96), 30.0, 500.0, 86.0, 588.0)
	_gourd_neck = _rect(Color(0.22, 0.16, 0.12, 0.96), 44.0, 476.0, 72.0, 500.0)
	_gourd_fill = _rect(_tier_colors[0], 34.0, 588.0, 82.0, 588.0)
	for i in range(1, GameConfig.TIPSY_TIER_THRESHOLDS.size()):
		var th: int = int(GameConfig.TIPSY_TIER_THRESHOLDS[i])
		var ty: float = 588.0 - 112.0 * (float(th) / 100.0)
		_gourd_ticks.append(_rect(Color(0.98, 0.92, 0.70, 0.92), 30.0, ty, 94.0, ty + 2.0))
	for i in range(GameConfig.TIPSY_TIER_NAMES.size()):
		var ry: float = 470.0 + float(i) * 23.0
		var row := _rect(Color(0.14, 0.15, 0.18, 0.92), 100.0, ry, 282.0, ry + 20.0)
		_tier_rows.append(row)
		var lo: int = int(GameConfig.TIPSY_TIER_THRESHOLDS[i])
		var hi: int = int(GameConfig.TIPSY_TIER_THRESHOLDS[i + 1]) if i + 1 < GameConfig.TIPSY_TIER_THRESHOLDS.size() else 100
		_tier_labels.append(_label("%s %d–%d" % [String(GameConfig.TIPSY_TIER_NAMES[i]), lo, hi], 10, Color(0.88, 0.90, 0.92), 104.0, ry, 280.0, ry + 20.0))
	_gourd_label = _label("醉意 0 · 清醒", 11, Color(0.96, 0.90, 0.72), 24.0, 592.0, 282.0, 610.0)
	_drink_label = _label("喝酒 0.6s · 受击打断", 10, Color(0.86, 0.88, 0.90), 24.0, 612.0, 282.0, 628.0)
	_rect(Color(0.14, 0.15, 0.18, 0.95), 24.0, 632.0, 282.0, 640.0)
	_drink_bar = _rect(Color(0.96, 0.74, 0.32, 0.95), 24.0, 632.0, 24.0, 640.0)

	_sk_bg = _rect(Color(0.08, 0.09, 0.11, 0.90), 1000.0, 392.0, 1270.0, 520.0)
	_sk_title = _label("技能上阵 3 位（Q/E/Ctrl 占位）", 11, Color(0.90, 0.93, 0.96), 1004.0, 394.0, 1266.0, 410.0)
	for i in range(3):
		var sy: float = 412.0 + float(i) * 34.0
		_sk_labels.append(_label("", 11, Color(0.88, 0.92, 0.98), 1004.0, sy, 1266.0, sy + 22.0))
		_rect(Color(0.14, 0.16, 0.20, 0.95), 1004.0, sy + 24.0, 1266.0, sy + 28.0)
		if i < 2:
			_sk_cd_bars.append(_rect(Color(0.92, 0.82, 0.44, 0.92), 1004.0, sy + 24.0, 1266.0, sy + 28.0))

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

func update(state: Dictionary) -> void:
	_state = state
	_refresh()

func flash_hit() -> void:
	_hit_flash = 0.24

func flash_block_spark() -> void:
	_block_spark = 0.28

func flash_dodge() -> void:
	_dodge_pulse = 0.32

func _process(delta: float) -> void:
	var prev_hit: float = _hit_flash
	var prev_spark: float = _block_spark
	var prev_dodge: float = _dodge_pulse
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_block_spark = maxf(0.0, _block_spark - delta)
	_dodge_pulse = maxf(0.0, _dodge_pulse - delta)
	if _hit_flash != prev_hit or _block_spark != prev_spark or _dodge_pulse != prev_dodge:
		_refresh()

func _refresh() -> void:
	if _lt_bg == null:
		return
	var show_panels: bool = hud == null or (not hud.dialogue_panel.visible and not hud.end_card_panel.visible and not hud.death_panel.visible)
	var stage: int = 4
	if hud != null:
		stage = int(hud.get("hud_stage"))
	var s1: bool = show_panels and stage >= GameConfig.HUD_STAGE_1
	var s2: bool = show_panels and stage >= GameConfig.HUD_STAGE_2
	var s3: bool = show_panels and stage >= GameConfig.HUD_STAGE_3
	_lt_bg.visible = s1
	_lt_level.visible = s1
	_lt_mp_fill.visible = s1
	_lt_stam_fill.visible = s1
	for c in _lt_stam_segs:
		c.visible = s1
	_block_label.visible = s1
	for c in _block_pips:
		c.visible = s1
	_qb_bg.visible = s2
	_bl_bg.visible = s2
	_sk_bg.visible = s3
	for c in _qb_cells:
		c.visible = s2
	for l in _qb_labels:
		l.visible = s2
	for c in _tier_rows:
		c.visible = s2
	for l in _tier_labels:
		l.visible = s2
	for c in _gourd_ticks:
		c.visible = s2
	for c in _sk_labels:
		c.visible = s3
	for c in _sk_cd_bars:
		c.visible = s3
	_gourd_body.visible = s2
	_gourd_neck.visible = s2
	_gourd_fill.visible = s2
	_bl_title.visible = s2
	_gourd_label.visible = s2
	_drink_label.visible = s2
	_drink_bar.visible = s2 and float(_state.get("drink_progress", 0.0)) > 0.0
	_sk_title.visible = s3
	_lt_level.text = "等级 1 · %s" % str(_state.get("school_name", "未定流派"))
	var mp_now: int = int(_state.get("mp", 0))
	var mp_max: int = maxi(int(_state.get("mp_max", 1)), 1)
	_lt_mp_fill.offset_right = 22.0 + 262.0 * clampf(float(mp_now) / float(mp_max), 0.0, 1.0)
	var st_now: float = float(_state.get("stamina", 0.0))
	var st_max: float = maxf(float(_state.get("stamina_max", 100.0)), 1.0)
	_lt_stam_fill.offset_right = 22.0 + 262.0 * clampf(st_now / st_max, 0.0, 1.0)
	_lt_stam_fill.color = Color(1.0, 0.44, 0.30, 0.98) if float(_state.get("stamina_flash", 0.0)) > 0.0 else Color(0.60, 0.88, 0.82, 0.92)
	var bp: int = int(_state.get("block_pips", 0))
	for i in range(_block_pips.size()):
		_block_pips[i].color = Color(0.88, 0.72, 0.26, 0.98) if i < bp else Color(0.18, 0.19, 0.21, 0.95)
	var bbreak: float = float(_state.get("block_break", 0.0))
	if bbreak > 0.0:
		_block_label.text = "破防喘气 %.1fs" % bbreak
		_block_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.42))
	else:
		_block_label.text = "格挡值 %d / %d · 减伤 %d%%" % [bp, GameConfig.BLOCK_MAX_PIPS, int(round(float(_state.get("block_effect", 1.0)) * GameConfig.BLOCK_DAMAGE_REDUCTION * 100.0))]
		_block_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))

	var drinks: bool = float(_state.get("drink_progress", 0.0)) > 0.0
	var wines: Array = _state.get("wines", [])
	for i in range(_qb_labels.size()):
		if i < wines.size():
			var w: Dictionary = wines[i]
			var cnt: int = int(w.get("count", 0))
			var usable: bool = cnt > 0 or GameConfig.WINE_INFINITE
			var text: String = "%d %s %s" % [int(w.get("slot", i + 1)), str(w.get("name", "")), "∞" if GameConfig.WINE_INFINITE else "×%d" % cnt]
			_qb_labels[i].text = text
			_qb_labels[i].add_theme_color_override("font_color", Color(0.94, 0.90, 0.76) if usable else Color(0.54, 0.55, 0.58))
		else:
			_qb_labels[i].text = ""

	var tipsy: int = clampi(int(_state.get("tipsy", 0)), 0, 100)
	var tier: int = 0
	for i in range(GameConfig.TIPSY_TIER_THRESHOLDS.size()):
		if tipsy >= int(GameConfig.TIPSY_TIER_THRESHOLDS[i]):
			tier = i
	var tcol: Color = _tier_colors[clampi(tier, 0, _tier_colors.size() - 1)]
	var fill_top: float = 588.0 - 112.0 * (float(tipsy) / 100.0)
	_gourd_fill.offset_top = fill_top
	_gourd_fill.color = tcol
	var short_desc: String = String(GameConfig.TIPSY_TIER_DESC[tier]).split(" · ")[0]
	_gourd_label.text = "醉意 %d · %s · %s" % [tipsy, String(GameConfig.TIPSY_TIER_NAMES[tier]), short_desc]
	_gourd_label.add_theme_color_override("font_color", tcol)
	for i in range(_tier_rows.size()):
		_tier_rows[i].color = Color(tcol.r, tcol.g, tcol.b, 0.24) if i == tier else Color(0.14, 0.15, 0.18, 0.92)
		_tier_labels[i].add_theme_color_override("font_color", Color(1.0, 0.94, 0.72) if i == tier else Color(0.74, 0.78, 0.82))

	var dp: float = clampf(float(_state.get("drink_progress", 0.0)), 0.0, 1.0)
	_drink_bar.offset_right = 24.0 + 258.0 * dp
	_drink_bar.visible = drinks
	var lure: float = float(_state.get("wine_lure", 0.0))
	if drinks:
		_drink_label.text = "喝酒进度 %d%% · 受击打断" % int(round(dp * 100.0))
	elif lure > 0.0:
		_drink_label.text = "酒引 %.1fs · 按 X 大招占位" % lure
	else:
		_drink_label.text = "喝酒 0.6s · 受击打断 ｜ X 需酒引"

	var skills: Array = _state.get("skills", [])
	var school_id: String = str(_state.get("school_id", ""))
	var scol: Color = _school_color(school_id)
	_sk_labels[0].add_theme_color_override("font_color", scol)
	_sk_labels[1].add_theme_color_override("font_color", scol)
	for i in range(2):
		if i < skills.size():
			var s: Dictionary = skills[i]
			var cd: float = float(s.get("cd", 0.0))
			var cd_max: float = maxf(float(s.get("cd_max", 1.0)), 0.001)
			_sk_labels[i].text = "%s %s ｜ %s（%d 灵力）" % [str(s.get("key", "")), str(s.get("name", "")), ("CD %.1fs" % cd) if cd > 0.0 else "就绪", int(s.get("mp", 0))]
			var ratio: float = 1.0 - clampf(cd / cd_max, 0.0, 1.0)
			_sk_cd_bars[i].offset_right = 1004.0 + 262.0 * ratio
			_sk_cd_bars[i].color = scol if cd <= 0.0 else Color(0.46, 0.48, 0.52, 0.80)
		else:
			_sk_labels[i].text = ""
			_sk_cd_bars[i].offset_right = 1004.0
	_sk_labels[2].text = "Ctrl 技能 3 · 占位未开放"

	var parry: float = float(_state.get("parry", 0.0))
	var parry_a: float = 0.72 if parry > 0.0 else 0.0
	for e in _parry_edges:
		e.color.a = parry_a
	var edge_a: float = TIPSY_FEEDBACK_INTENSITY * (float(tier) / 4.0) * 0.42
	for e in _tipsy_edges:
		e.color.a = edge_a
	var ghost_a: float = 0.0 if tier < 2 else TIPSY_FEEDBACK_INTENSITY * 0.18 * (float(tier) - 1.0)
	for g in _tipsy_ghosts:
		g.color.a = ghost_a
	var hit_a: float = 0.24 if _hit_flash > 0.0 else clampf(float(_state.get("hit_flash", 0.0)) / 0.24, 0.0, 1.0) * 0.24
	_hit_overlay.color.a = hit_a
	_spark_overlay.color.a = clampf(_block_spark / 0.28, 0.0, 1.0) * 0.55
	if bool(_state.get("dodging", false)):
		_dodge_pulse = 0.18
	_dodge_overlay.color.a = clampf(_dodge_pulse / 0.18, 0.0, 1.0) * 0.10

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
