extends CanvasLayer

const GameConfig = preload("res://scripts/GameConfig.gd")


var ui_font: Font
var keys_visible: bool = true
var system_hud_enabled: bool = false
var bind_narrator_active: bool = false
var _system_always_nodes: Array = []
var _system_dynamic_nodes: Array = []
var _gate_initialized: bool = false
var gate_sync_callback: Callable = Callable()
var toast_timer: float = 0.0
var toast_queue: Array[Dictionary] = []

var hp_bg: ColorRect
var hp_fill: ColorRect
var hp_label: Label
var goal_bg: ColorRect
var goal_label: Label
var boss_bg: ColorRect
var boss_fill: ColorRect
var boss_label: Label
var boss_title: String = ""
var boss_is_seal: bool = false
var duty_border: ColorRect
var duty_bg: ColorRect
var duty_label: Label
var rec_bg: ColorRect
var rec_label: Label
var rec_pips: Array[ColorRect] = []
var rec_water: ColorRect = null
var frenzy_bg: ColorRect
var frenzy_label: Label
var toast_bg: ColorRect
var toast_label: Label
var moon_bg: ColorRect
var moon_label: Label
var moon_fill: ColorRect
var pressure_bg: ColorRect
var pressure_label: Label
var reverse_bg: ColorRect
var reverse_label: Label
var reverse_fill: ColorRect
var reverse_edge_l: ColorRect
var reverse_edge_r: ColorRect
var f_prompt_label: Label
var wake_hint_label: Label
var dialogue_panel: ColorRect
var dialogue_label: Label
var dialogue_hint_label: Label
var keys_label: Label
var end_card_panel: ColorRect
var end_card_label: Label
var death_panel: ColorRect
var death_label: Label

var expl_bg: ColorRect
var expl_fill: ColorRect
var expl_label: Label

var rule_status_bg: ColorRect
var rule_status_label: Label
var tipsy_bg: ColorRect
var tipsy_label: Label
var tipsy_fill: ColorRect
var retrib_bg: ColorRect
var retrib_label: Label
var day_night_bg: ColorRect
var day_night_label: Label
var narrator_bg: ColorRect
var narrator_label: Label
var retrib_edge_l: ColorRect
var retrib_edge_r: ColorRect
var retrib_edge_t: ColorRect
var retrib_edge_b: ColorRect

var rule_count_collected: int = 0
var rule_count_total: int = 4
var exploration_percent: int = 0
var exploration_tier: int = 0
var exploration_done: int = 0
var exploration_total: int = 11
var exploration_next_label: String = ""
var rule_notice_timer: float = 0.0
var rule_notice_text: String = ""
var edge_strength: float = 0.0
var day_night_text: String = "白天"
var tipsiness_value: int = 0
var tipsiness_shake_active: bool = false
var recovery_pips: int = 0
var duty_done: int = 0
var duty_in_role: bool = false
var mark_layers: int = 0
var mark_timer: float = 0.0
var warn_stage: int = 0
var lost_soul_active: bool = false
var lost_soul_timer: float = 0.0
var narrator_speaker_text: String = ""
var narrator_text: String = ""
var narrator_tag: String = ""

var combat_bg: ColorRect
var combat_title: Label
var mp_fill: ColorRect
var mp_label: Label
var _mp_bg: ColorRect
var _stam_bg: ColorRect
var stam_fill: ColorRect
var stam_label: Label
var block_label: Label
var block_pips: Array[ColorRect] = []
var wine_labels: Array[Label] = []
var skill_labels: Array[Label] = []
var combat_state_label: Label
var stamina_flash_timer: float = 0.0
var combat_state: Dictionary = {}
var hud_stage: int = 0
var guide_label: Label
var guide_text: String = ""

func _ready() -> void:
	ui_font = _build_cjk_font()
	_build_ui()
	set_duty(0, GameConfig.DUTY_TASK_COUNT, false)
	set_recovery(0, false)
	reset_rule_ui()

func _build_cjk_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei UI",
		"Microsoft YaHei",
		"SimHei",
		"SimSun",
		"Noto Sans CJK SC",
		"Source Han Sans SC",
		"DengXian",
		"sans-serif",
	])
	sf.allow_system_fallback = true
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return sf

func _apply_font(ctrl: Control) -> void:
	if ui_font != null:
		ctrl.add_theme_font_override("font", ui_font)

func _make_label(text: String, font_size: int, color: Color, rect: Array, align: int = HORIZONTAL_ALIGNMENT_CENTER, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	_set_rect(l, 0.0, 0.0, 0.0, 0.0, rect[0], rect[1], rect[2], rect[3])
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(l)
	add_child(l)
	return l

func _make_rect(color: Color, rect: Array) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	_set_rect(r, 0.0, 0.0, 0.0, 0.0, rect[0], rect[1], rect[2], rect[3])
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

func _build_ui() -> void:
	hp_bg = _make_rect(Color(0.08, 0.08, 0.08, 0.75), [18.0, 14.0, 318.0, 40.0])
	hp_fill = _make_rect(Color(0.82, 0.22, 0.22, 0.95), [22.0, 18.0, 314.0, 36.0])
	hp_label = _make_label("HP: 100 / 100", 15, Color(0.97, 0.95, 0.92), [24.0, 16.0, 312.0, 38.0])

	goal_bg = _make_rect(Color(0.06, 0.07, 0.09, 0.58), [660.0, 8.0, 1244.0, 96.0])
	goal_label = _make_label("", 16, Color(1.0, 0.95, 0.72), [672.0, 14.0, 1232.0, 90.0], HORIZONTAL_ALIGNMENT_LEFT, true)
	goal_label.clip_text = true

	boss_bg = _make_rect(Color(0.08, 0.08, 0.08, 0.78), [18.0, 44.0, 318.0, 70.0])
	boss_fill = _make_rect(Color(0.72, 0.20, 0.24, 0.95), [22.0, 48.0, 314.0, 66.0])
	boss_label = _make_label("", 14, Color(0.96, 0.92, 0.86), [22.0, 48.0, 314.0, 66.0])
	boss_bg.visible = false
	boss_fill.visible = false
	boss_label.visible = false

	duty_border = _make_rect(Color(0.36, 0.38, 0.42, 0.9), [326.0, 14.0, 470.0, 40.0])
	duty_bg = _make_rect(Color(0.09, 0.10, 0.12, 0.88), [328.0, 16.0, 468.0, 38.0])
	duty_label = _make_label("守祠人 0/3", 12, Color(0.95, 0.93, 0.86), [330.0, 16.0, 466.0, 38.0], HORIZONTAL_ALIGNMENT_CENTER)
	rec_bg = _make_rect(Color(0.09, 0.10, 0.12, 0.88), [474.0, 14.0, 686.0, 40.0])
	rec_label = _make_label("复苏度 0/3", 12, Color(0.95, 0.93, 0.86), [478.0, 16.0, 574.0, 38.0], HORIZONTAL_ALIGNMENT_LEFT)
	rec_pips.clear()
	for i in range(GameConfig.RECOVERY_MAX_PIPS):
		var px: float = 578.0 + float(i) * 34.0
		var pip := _make_rect(Color(0.18, 0.19, 0.21, 0.95), [px, 19.0, px + 28.0, 35.0])
		rec_pips.append(pip)
	rec_water = _make_rect(Color(0.22, 0.48, 0.62, 0.42), [476.0, 37.0, 476.0, 39.0])

	rule_status_bg = _make_rect(Color(0.09, 0.10, 0.12, 0.76), [700.0, 100.0, 980.0, 126.0])
	rule_status_label = _make_label("规则簿 Tab · 已收录 0/4", 12, Color(0.85, 0.90, 0.95), [706.0, 100.0, 974.0, 126.0], HORIZONTAL_ALIGNMENT_LEFT)
	tipsy_bg = _make_rect(Color(0.09, 0.10, 0.12, 0.88), [478.0, 110.0, 696.0, 136.0])
	tipsy_label = _make_label("醉意 0 · 清醒", 13, Color(0.92, 0.86, 0.72), [482.0, 109.0, 692.0, 128.0], HORIZONTAL_ALIGNMENT_LEFT)
	tipsy_fill = _make_rect(Color(0.62, 0.48, 0.28, 0.92), [482.0, 130.0, 482.0, 134.0])
	retrib_bg = _make_rect(Color(0.14, 0.07, 0.06, 0.82), [700.0, 130.0, 1244.0, 156.0])
	retrib_label = _make_label("报应暗记：无", 12, Color(0.92, 0.72, 0.62), [708.0, 130.0, 1238.0, 156.0], HORIZONTAL_ALIGNMENT_LEFT)
	day_night_bg = _make_rect(Color(0.09, 0.10, 0.12, 0.76), [1040.0, 100.0, 1244.0, 126.0])
	day_night_label = _make_label("时段：白天", 12, Color(0.98, 0.92, 0.70), [1048.0, 100.0, 1238.0, 126.0], HORIZONTAL_ALIGNMENT_LEFT)
	retrib_bg.visible = false
	retrib_label.visible = false
	narrator_bg = _make_rect(Color(0.05, 0.06, 0.08, 0.84), [300.0, 316.0, 980.0, 360.0])
	narrator_label = _make_label("", 16, Color(0.92, 0.95, 0.98), [312.0, 318.0, 968.0, 358.0], HORIZONTAL_ALIGNMENT_CENTER, true)
	narrator_bg.visible = false
	narrator_label.visible = false
	retrib_edge_l = _make_rect(Color(0.92, 0.18, 0.20, 0.0), [0.0, 0.0, 10.0, 720.0])
	retrib_edge_r = _make_rect(Color(0.92, 0.18, 0.20, 0.0), [1270.0, 0.0, 1280.0, 720.0])
	retrib_edge_t = _make_rect(Color(0.92, 0.18, 0.20, 0.0), [0.0, 0.0, 1280.0, 10.0])
	retrib_edge_b = _make_rect(Color(0.92, 0.18, 0.20, 0.0), [0.0, 710.0, 1280.0, 720.0])
	retrib_edge_l.visible = false
	retrib_edge_r.visible = false
	retrib_edge_t.visible = false
	retrib_edge_b.visible = false

	frenzy_bg = _make_rect(Color(0.34, 0.10, 0.08, 0.88), [18.0, 110.0, 408.0, 136.0])
	frenzy_label = _make_label("", 14, Color(1.0, 0.86, 0.72), [22.0, 110.0, 404.0, 136.0])
	frenzy_bg.visible = false
	frenzy_label.visible = false

	expl_bg = _make_rect(Color(0.09, 0.10, 0.12, 0.88), [18.0, 190.0, 420.0, 222.0])
	expl_fill = _make_rect(Color(0.36, 0.56, 0.32, 0.72), [20.0, 214.0, 20.0, 220.0])
	expl_label = _make_label("探索度 0% · 0/11 点 · 下一档 25%", 13, Color(0.90, 0.94, 0.86), [24.0, 190.0, 416.0, 212.0], HORIZONTAL_ALIGNMENT_LEFT)
	expl_bg.visible = false
	expl_fill.visible = false
	expl_label.visible = false

	toast_bg = _make_rect(Color(0.05, 0.06, 0.08, 0.74), [290.0, 140.0, 990.0, 184.0])
	toast_label = _make_label("", 20, Color(0.86, 1.0, 0.86), [300.0, 142.0, 980.0, 182.0], HORIZONTAL_ALIGNMENT_CENTER, true)
	toast_bg.visible = false
	toast_label.visible = false

	moon_bg = _make_rect(Color(0.08, 0.10, 0.20, 0.86), [340.0, 190.0, 940.0, 226.0])
	moon_label = _make_label("", 15, Color(0.88, 0.92, 1.0), [346.0, 191.0, 934.0, 218.0])
	moon_fill = _make_rect(Color(0.72, 0.78, 1.0, 0.95), [346.0, 220.0, 346.0, 224.0])
	moon_bg.visible = false
	moon_label.visible = false
	moon_fill.visible = false

	pressure_bg = _make_rect(Color(0.10, 0.16, 0.20, 0.84), [340.0, 232.0, 940.0, 260.0])
	pressure_label = _make_label("", 15, Color(0.80, 0.96, 1.0), [346.0, 234.0, 934.0, 258.0])
	pressure_bg.visible = false
	pressure_label.visible = false

	reverse_bg = _make_rect(Color(0.26, 0.08, 0.10, 0.88), [310.0, 266.0, 970.0, 306.0])
	reverse_label = _make_label("", 18, Color(1.0, 0.88, 0.84), [316.0, 268.0, 964.0, 292.0])
	reverse_fill = _make_rect(Color(1.0, 0.52, 0.42, 0.95), [316.0, 296.0, 316.0, 302.0])
	reverse_edge_l = _make_rect(Color(0.92, 0.18, 0.20, 0.58), [0.0, 0.0, 8.0, 720.0])
	reverse_edge_r = _make_rect(Color(0.92, 0.18, 0.20, 0.58), [1272.0, 0.0, 1280.0, 720.0])
	reverse_bg.visible = false
	reverse_label.visible = false
	reverse_fill.visible = false
	reverse_edge_l.visible = false
	reverse_edge_r.visible = false

	f_prompt_label = _make_label("", 18, Color(1.0, 0.9, 0.35), [320.0, 574.0, 960.0, 616.0], HORIZONTAL_ALIGNMENT_CENTER, true)
	wake_hint_label = _make_label("", 18, Color(1.0, 0.92, 0.62), [320.0, 574.0, 960.0, 616.0], HORIZONTAL_ALIGNMENT_CENTER, true)
	wake_hint_label.visible = false

	dialogue_panel = _make_rect(Color(0.04, 0.05, 0.07, 0.88), [260.0, 396.0, 1020.0, 562.0])
	dialogue_label = _make_label("", 18, Color(0.95, 0.95, 0.95), [278.0, 404.0, 1002.0, 524.0], HORIZONTAL_ALIGNMENT_LEFT, true)
	dialogue_hint_label = _make_label("", 14, Color(0.75, 0.82, 0.88), [278.0, 526.0, 1002.0, 554.0], HORIZONTAL_ALIGNMENT_RIGHT)
	dialogue_panel.visible = false
	dialogue_label.visible = false
	dialogue_hint_label.visible = false

	keys_label = _make_label(GameConfig.KEYS_TEXT, 11, Color(0.85, 0.88, 0.90), [16.0, 666.0, 1264.0, 714.0], HORIZONTAL_ALIGNMENT_LEFT, true)
	keys_label.clip_text = false
	keys_label.visible = false
	guide_label = _make_label("", 15, Color(1.0, 0.90, 0.62), [18.0, 632.0, 680.0, 674.0], HORIZONTAL_ALIGNMENT_LEFT, true)
	guide_label.visible = false

	end_card_panel = _make_rect(Color(0.03, 0.04, 0.06, 0.92), [240.0, 150.0, 1040.0, 566.0])
	end_card_label = _make_label(GameConfig.END_CARD_TEXT, 19, Color(0.95, 0.96, 0.92), [262.0, 168.0, 1018.0, 548.0], HORIZONTAL_ALIGNMENT_CENTER, true)
	end_card_panel.visible = false
	end_card_label.visible = false

	death_panel = _make_rect(Color(0.12, 0.02, 0.02, 0.90), [380.0, 285.0, 900.0, 435.0])
	death_label = _make_label(GameConfig.DEATH_TEXT, 22, Color(1.0, 0.78, 0.78), [400.0, 305.0, 880.0, 415.0])
	death_panel.visible = false
	death_label.visible = false

	# VSlice-3D-7 战斗面板：灵力/体力/格挡值/快捷栏 1–4/技能 Q/E/状态（与醉意、复苏度分开）
	combat_bg = _make_rect(Color(0.08, 0.09, 0.11, 0.90), [1000.0, 136.0, 1270.0, 388.0])
	combat_title = _make_label("战斗 · 未定流派", 13, Color(0.92, 0.94, 0.96), [1004.0, 138.0, 1266.0, 158.0], HORIZONTAL_ALIGNMENT_LEFT)
	mp_label = _make_label("灵力 100 / 100", 12, Color(0.72, 0.86, 1.0), [1004.0, 159.0, 1266.0, 176.0], HORIZONTAL_ALIGNMENT_LEFT)
	_mp_bg = _make_rect(Color(0.14, 0.16, 0.20, 0.95), [1004.0, 176.0, 1266.0, 180.0])
	mp_fill = _make_rect(Color(0.36, 0.62, 0.92, 0.92), [1004.0, 176.0, 1266.0, 180.0])
	stam_label = _make_label("体力 100 / 100", 12, Color(0.80, 0.94, 0.90), [1004.0, 183.0, 1266.0, 200.0], HORIZONTAL_ALIGNMENT_LEFT)
	_stam_bg = _make_rect(Color(0.14, 0.16, 0.20, 0.95), [1004.0, 200.0, 1266.0, 204.0])
	stam_fill = _make_rect(Color(0.60, 0.88, 0.82, 0.92), [1004.0, 200.0, 1266.0, 204.0])
	block_label = _make_label("格挡值 0 / 5", 12, Color(0.86, 0.90, 0.94), [1004.0, 207.0, 1266.0, 224.0], HORIZONTAL_ALIGNMENT_LEFT)
	block_pips.clear()
	for i in range(GameConfig.BLOCK_MAX_PIPS):
		var px: float = 1004.0 + float(i) * 51.0
		block_pips.append(_make_rect(Color(0.18, 0.19, 0.21, 0.95), [px, 226.0, px + 47.0, 234.0]))
	wine_labels.clear()
	for i in range(GameConfig.WINES.size()):
		var wy: float = 240.0 + float(i) * 20.0
		wine_labels.append(_make_label("", 11, Color(0.90, 0.86, 0.74), [1004.0, wy, 1266.0, wy + 18.0], HORIZONTAL_ALIGNMENT_LEFT))
	skill_labels.clear()
	skill_labels.append(_make_label("Q —", 12, Color(0.86, 0.92, 0.98), [1004.0, 322.0, 1266.0, 340.0], HORIZONTAL_ALIGNMENT_LEFT))
	skill_labels.append(_make_label("E —", 12, Color(0.86, 0.92, 0.98), [1004.0, 342.0, 1266.0, 360.0], HORIZONTAL_ALIGNMENT_LEFT))
	combat_state_label = _make_label("酒引 —", 11, Color(0.88, 0.90, 0.92), [1004.0, 362.0, 1266.0, 384.0], HORIZONTAL_ALIGNMENT_LEFT, true)
	_system_always_nodes = [
		hp_bg, hp_fill, hp_label, goal_bg, goal_label,
		duty_border, duty_bg, duty_label, rec_bg, rec_label, rec_water,
		rule_status_bg, rule_status_label, tipsy_bg, tipsy_label, tipsy_fill,
		retrib_bg, retrib_label, day_night_bg, day_night_label,
		expl_bg, expl_fill, expl_label, keys_label,
		f_prompt_label, wake_hint_label,
		combat_bg, combat_title, mp_label, mp_fill, _mp_bg, stam_label, stam_fill, _stam_bg,
		block_label, combat_state_label,
	]
	_system_always_nodes.append_array(rec_pips)
	_system_always_nodes.append_array(block_pips)
	_system_always_nodes.append_array(wine_labels)
	_system_always_nodes.append_array(skill_labels)
	_system_dynamic_nodes = [
		boss_bg, boss_fill, boss_label, narrator_bg, narrator_label,
		retrib_edge_l, retrib_edge_r, retrib_edge_t, retrib_edge_b,
		frenzy_bg, frenzy_label, toast_bg, toast_label,
		moon_bg, moon_label, moon_fill, pressure_bg, pressure_label,
		reverse_bg, reverse_label, reverse_fill, reverse_edge_l, reverse_edge_r,
		end_card_panel, end_card_label, death_panel, death_label,
	]

func _ensure_gate() -> void:
	if gate_sync_callback.is_valid():
		gate_sync_callback.call()

func set_bind_narrator_active(active: bool) -> void:
	bind_narrator_active = active
	if not system_hud_enabled and not bind_narrator_active:
		narrator_bg.visible = false
		narrator_label.visible = false

func set_system_hud_enabled(enabled: bool) -> void:
	if _gate_initialized and system_hud_enabled == enabled:
		return
	_gate_initialized = true
	system_hud_enabled = enabled
	for n in _system_always_nodes:
		if n != null:
			n.visible = enabled
	var cp := get_node_or_null("CombatPresentation") as CanvasItem
	if cp != null:
		cp.visible = enabled
	if not enabled:
		keys_visible = false
		hide_toast()
		for n in _system_dynamic_nodes:
			if n != null:
				n.visible = false
	else:
		apply_hud_stage(hud_stage)
	guide_label.visible = guide_text != "" and hud_stage == GameConfig.HUD_STAGE_0

func apply_hud_stage(stage: int) -> void:
	hud_stage = clampi(stage, 0, 4)
	if not system_hud_enabled:
		keys_label.visible = false
		guide_label.visible = guide_text != "" and hud_stage == GameConfig.HUD_STAGE_0
		return
	var s3: bool = hud_stage >= GameConfig.HUD_STAGE_3
	var s4: bool = hud_stage >= GameConfig.HUD_STAGE_4
	for n in [hp_bg, hp_fill, hp_label, goal_bg, goal_label, day_night_bg, day_night_label]:
		if n != null:
			n.visible = true
	rule_status_bg.visible = s3
	rule_status_label.visible = s3
	var show_role: bool = s3 and (duty_done > 0 or duty_in_role or recovery_pips > 0)
	duty_border.visible = show_role
	duty_bg.visible = show_role
	duty_label.visible = show_role
	rec_bg.visible = show_role
	rec_label.visible = show_role
	for p in rec_pips:
		p.visible = show_role
	if rec_water != null:
		rec_water.visible = show_role and recovery_pips > 0
	retrib_bg.visible = s4 and (mark_layers > 0 or lost_soul_active)
	retrib_label.visible = retrib_bg.visible
	expl_bg.visible = false
	expl_fill.visible = false
	expl_label.visible = false
	# VSlice-3D-8 去重：战斗数据统一由 CombatPresentation 单源显示
	combat_bg.visible = false
	combat_title.visible = false
	_mp_bg.visible = false
	_stam_bg.visible = false
	mp_fill.visible = false
	mp_label.visible = false
	stam_fill.visible = false
	stam_label.visible = false
	block_label.visible = false
	combat_state_label.visible = false
	for pip in block_pips:
		pip.visible = false
	for l in wine_labels:
		l.visible = false
	for l in skill_labels:
		l.visible = false
	tipsy_bg.visible = false
	tipsy_label.visible = false
	if tipsy_fill != null:
		tipsy_fill.visible = false
	keys_label.visible = false
	guide_label.visible = guide_text != "" and hud_stage == GameConfig.HUD_STAGE_0

func set_guide_text(text: String) -> void:
	guide_text = text
	if guide_label == null:
		return
	guide_label.text = text
	guide_label.visible = text != "" and hud_stage == GameConfig.HUD_STAGE_0

func _set_rect(ctrl: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> void:
	ctrl.anchor_left = al
	ctrl.anchor_top = at
	ctrl.anchor_right = ar
	ctrl.anchor_bottom = ab
	ctrl.offset_left = ol
	ctrl.offset_top = ot
	ctrl.offset_right = or_
	ctrl.offset_bottom = ob

func _process(delta: float) -> void:
	if dialogue_panel.visible:
		_layout_dialogue()
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_label.visible = false
			toast_bg.visible = false
			_next_toast()
	if rule_notice_timer > 0.0:
		rule_notice_timer = maxf(0.0, rule_notice_timer - delta)
		if rule_notice_timer <= 0.0:
			rule_notice_text = ""
			_refresh_rule_status_label()
	if stamina_flash_timer > 0.0:
		stamina_flash_timer = maxf(0.0, stamina_flash_timer - delta)

func _next_toast() -> void:
	if toast_queue.is_empty():
		toast_timer = 0.0
		return
	var item: Dictionary = toast_queue.pop_front()
	var text: String = str(item.get("text", ""))
	var duration: float = float(item.get("duration", 2.5))
	toast_label.text = text
	toast_label.visible = true
	toast_bg.visible = true
	toast_timer = maxf(duration, 0.05)

func set_hp(current_hp: int, max_hp: int) -> void:
	var ratio: float = clampf(float(current_hp) / float(max(max_hp, 1)), 0.0, 1.0)
	hp_fill.offset_right = 22.0 + 292.0 * ratio
	hp_label.text = "HP: %d / %d" % [current_hp, max_hp]

func set_goal(text: String) -> void:
	goal_label.text = text

func set_f_prompt(text: String) -> void:
	f_prompt_label.text = text
	f_prompt_label.visible = text != ""

func set_wake_hint(text: String) -> void:
	wake_hint_label.text = text
	wake_hint_label.visible = text != "" and system_hud_enabled

func show_dialogue(speaker: String, text: String) -> void:
	_ensure_gate()
	dialogue_panel.visible = true
	dialogue_label.visible = true
	dialogue_label.text = "%s\n%s" % [speaker, text]
	_layout_dialogue()

func show_dialogue_hint(hint: String) -> void:
	dialogue_hint_label.text = hint
	dialogue_hint_label.visible = hint != ""
	_layout_dialogue()

func _layout_dialogue() -> void:
	if dialogue_panel == null or not dialogue_panel.visible:
		return
	dialogue_label.update_minimum_size()
	var pad: float = 14.0
	var content_h: float = maxf(dialogue_label.get_minimum_size().y, 24.0)
	var hint_h: float = 28.0 if dialogue_hint_label.visible else 0.0
	var gap: float = 4.0 if hint_h > 0.0 else 0.0
	var top: float = maxf(190.0, 558.0 - (content_h + pad * 2.0 + hint_h + gap))
	dialogue_panel.offset_top = top
	dialogue_panel.offset_bottom = 558.0
	dialogue_label.offset_top = top + pad
	dialogue_label.offset_bottom = top + pad + content_h
	dialogue_hint_label.offset_top = top + pad + content_h + gap
	dialogue_hint_label.offset_bottom = top + pad + content_h + gap + hint_h

func hide_dialogue() -> void:
	dialogue_panel.visible = false
	dialogue_label.visible = false
	dialogue_label.text = ""
	dialogue_hint_label.text = ""
	dialogue_hint_label.visible = false

func show_toast(text: String, duration: float = 2.5) -> void:
	_ensure_gate()
	if not system_hud_enabled:
		return
	toast_queue.append({"text": text, "duration": maxf(duration, 0.05)})
	if not toast_label.visible:
		_next_toast()

func hide_toast() -> void:
	toast_queue.clear()
	toast_timer = 0.0
	toast_label.visible = false
	toast_bg.visible = false
	toast_label.text = ""

func toggle_keys() -> void:
	keys_label.visible = false

func show_end_card() -> void:
	_ensure_gate()
	if not system_hud_enabled:
		return
	hide_death()
	hide_toast()
	if expl_bg != null:
		expl_bg.visible = false
		expl_fill.visible = false
		expl_label.visible = false
	end_card_label.text = GameConfig.END_CARD_TEXT
	end_card_label.visible = true
	end_card_panel.visible = true

func hide_end_card() -> void:
	end_card_label.visible = false
	end_card_panel.visible = false

func show_death() -> void:
	_ensure_gate()
	if not system_hud_enabled:
		return
	hide_end_card()
	hide_toast()
	death_label.visible = true
	death_panel.visible = true

func hide_death() -> void:
	death_label.visible = false
	death_panel.visible = false

func set_boss_bar(title: String, current: int, maximum: int, ratio: float, is_seal: bool) -> void:
	boss_title = title
	boss_is_seal = is_seal
	var clamped: float = clampf(ratio, 0.0, 1.0)
	boss_fill.offset_right = 22.0 + 292.0 * clamped
	if is_seal:
		boss_fill.color = Color(0.88, 0.62, 0.18, 0.96)
	else:
		boss_fill.color = Color(0.72, 0.20, 0.24, 0.95)
	boss_label.text = "%s  %d / %d" % [title, current, maximum]

func show_boss_bar() -> void:
	_ensure_gate()
	if not system_hud_enabled:
		return
	boss_bg.visible = true
	boss_fill.visible = true
	boss_label.visible = true

func hide_boss_bar() -> void:
	boss_bg.visible = false
	boss_fill.visible = false
	boss_label.visible = false

func set_boss_hp(boss_label_text: String, current_hp: int, max_hp: int) -> void:
	var ratio: float = clampf(float(current_hp) / float(max(max_hp, 1)), 0.0, 1.0)
	set_boss_bar(boss_label_text, current_hp, max_hp, ratio, false)

func show_boss_hp() -> void:
	show_boss_bar()

func hide_boss_hp() -> void:
	hide_boss_bar()

func set_duty(done: int, total: int, in_role: bool) -> void:
	duty_done = done
	duty_in_role = in_role
	var t: int = max(total, 1)
	var d: int = clampi(done, 0, t)
	if in_role:
		duty_label.text = "守祠人 %d/%d · 入戏" % [d, t]
		duty_border.color = Color(0.95, 0.78, 0.30, 0.95)
		duty_bg.color = Color(0.16, 0.13, 0.07, 0.92)
		duty_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.66))
	else:
		duty_label.text = "守祠人 %d/%d" % [d, t]
		duty_border.color = Color(0.36, 0.38, 0.42, 0.90)
		duty_bg.color = Color(0.09, 0.10, 0.12, 0.88)
		duty_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86))

func set_recovery(pips: int, in_role: bool) -> void:
	var p: int = clampi(pips, 0, rec_pips.size())
	recovery_pips = p
	duty_in_role = in_role
	apply_hud_stage(hud_stage)
	rec_label.text = "复苏度 %d/%d" % [p, rec_pips.size()]
	for i in range(rec_pips.size()):
		var pip: ColorRect = rec_pips[i]
		if i < p:
			if in_role:
				pip.color = Color(0.95, 0.74, 0.26, 0.98)
			else:
				pip.color = Color(0.88, 0.32, 0.26, 0.98)
		else:
			pip.color = Color(0.18, 0.19, 0.21, 0.95)
	if rec_water != null:
		rec_water.offset_right = 248.0 + 220.0 * (float(p) / float(max(rec_pips.size(), 1)))
		rec_water.visible = p > 0

func set_frenzy(active: bool, time_left: float = 0.0, total: float = 0.0) -> void:
	frenzy_bg.visible = active and system_hud_enabled
	frenzy_label.visible = active and system_hud_enabled
	if active:
		frenzy_label.text = "祟醒 %.1fs！失控走向长明灯（复苏度锁定）" % maxf(time_left, 0.0)
	else:
		frenzy_label.text = ""

func set_pressure_prompt(text: String, visible: bool) -> void:
	pressure_label.text = text if visible else ""
	pressure_bg.visible = visible and system_hud_enabled
	pressure_label.visible = visible and system_hud_enabled

func set_reverse_prompt(active: bool, count: int = 0, required: int = 0, time_left: float = 0.0) -> void:
	reverse_bg.visible = active and system_hud_enabled
	reverse_label.visible = active and system_hud_enabled
	reverse_fill.visible = active and system_hud_enabled
	reverse_edge_l.visible = active and system_hud_enabled
	reverse_edge_r.visible = active and system_hud_enabled
	if active:
		reverse_label.text = "被贴脸了！左右反转 · 连按 F 撕假脸 %d/%d · 剩余 %.1fs" % [count, required, maxf(time_left, 0.0)]
		var ratio: float = clampf(float(count) / float(max(required, 1)), 0.0, 1.0)
		reverse_fill.offset_right = 316.0 + 648.0 * ratio
		var blink: float = 0.35 + 0.35 * absf(sin(float(Time.get_ticks_msec()) * 0.009))
		reverse_edge_l.color.a = blink
		reverse_edge_r.color.a = blink
	else:
		reverse_label.text = ""

func set_moon_hint(active: bool, time_left: float = 0.0, progress: float = 0.0) -> void:
	moon_bg.visible = active and system_hud_enabled
	moon_label.visible = active and system_hud_enabled
	moon_fill.visible = active and system_hud_enabled
	if active:
		moon_label.text = "R1-04 · 月亮要升了！二段跳上房梁躲月砸（剩余 %.1fs）" % maxf(time_left, 0.0)
		moon_fill.offset_right = 346.0 + 588.0 * clampf(progress, 0.0, 1.0)
	else:
		moon_label.text = ""

func hide_center_widgets() -> void:
	set_frenzy(false)
	set_pressure_prompt("", false)
	set_reverse_prompt(false)
	set_moon_hint(false)
	reverse_fill.visible = false
	reverse_edge_l.visible = false
	reverse_edge_r.visible = false

func reset_rule_ui() -> void:
	rule_count_collected = 0
	rule_count_total = 4
	rule_notice_timer = 0.0
	rule_notice_text = ""
	edge_strength = 0.0
	day_night_text = GameConfig.TIME_LABEL_DAY
	tipsiness_value = 0
	tipsiness_shake_active = false
	mark_layers = 0
	mark_timer = 0.0
	warn_stage = 0
	lost_soul_active = false
	lost_soul_timer = 0.0
	narrator_speaker_text = ""
	narrator_text = ""
	narrator_tag = ""
	_refresh_rule_status_label()
	set_day_night(day_night_text)
	set_tipsiness(0, false)
	set_retribution_status(0, 0.0, 0, false, 0.0)
	set_narrator("", "", "")
	set_retribution_edge(0.0)

func set_exploration(percent: int, tier: int, done: int, total: int, next_label: String = "") -> void:
	var p: int = clampi(percent, 0, 100)
	exploration_percent = p
	exploration_tier = tier
	exploration_done = maxi(done, 0)
	exploration_total = maxi(total, 1)
	exploration_next_label = next_label
	if expl_label == null:
		return
	expl_bg.visible = system_hud_enabled
	expl_fill.visible = system_hud_enabled
	expl_label.visible = system_hud_enabled
	var tier_text: String = "未达 25%"
	if tier >= 4:
		tier_text = "四档全开"
	elif tier == 3:
		tier_text = "75% 已开"
	elif tier == 2:
		tier_text = "50% 已开"
	elif tier == 1:
		tier_text = "25% 已开"
	expl_label.text = "探索度 %d%% · 荒村 %d/%d 点 · %s" % [p, exploration_done, exploration_total, tier_text]
	if next_label != "" and tier < 4:
		expl_label.text += " · " + next_label
	expl_fill.offset_right = 20.0 + 398.0 * (float(p) / 100.0)
	if tier >= 4:
		expl_fill.color = Color(0.94, 0.78, 0.32, 0.78)
	elif tier >= 3:
		expl_fill.color = Color(0.44, 0.68, 0.40, 0.74)
	else:
		expl_fill.color = Color(0.36, 0.56, 0.32, 0.72)
	expl_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.70) if p >= 100 else Color(0.90, 0.94, 0.86))

func reset_exploration() -> void:
	exploration_percent = 0
	exploration_tier = 0
	exploration_done = 0
	exploration_total = 11
	exploration_next_label = ""
	if expl_bg != null:
		expl_bg.visible = false
		expl_fill.visible = false
		expl_label.visible = false

func set_rule_count(collected: int, total: int) -> void:
	rule_count_collected = clampi(collected, 0, max(total, 1))
	rule_count_total = max(total, 1)
	_refresh_rule_status_label()

func show_rule_notice(text: String, duration: float = 2.0) -> void:
	_ensure_gate()
	if not system_hud_enabled:
		return
	rule_notice_text = text
	rule_notice_timer = maxf(duration, 0.05)
	_refresh_rule_status_label()

func _refresh_rule_status_label() -> void:
	if rule_status_label == null:
		return
	var base: String = "规则簿 Tab · 已收录 %d/%d" % [rule_count_collected, rule_count_total]
	if rule_notice_timer > 0.0 and rule_notice_text != "":
		rule_status_label.text = base + " · " + rule_notice_text
		rule_status_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	else:
		rule_status_label.text = base
		rule_status_label.add_theme_color_override("font_color", Color(0.85, 0.90, 0.95))

func set_day_night(label_text: String) -> void:
	day_night_text = label_text
	if day_night_label == null:
		return
	day_night_label.text = "时段：" + label_text
	if label_text == GameConfig.TIME_LABEL_NIGHT:
		day_night_label.add_theme_color_override("font_color", Color(0.72, 0.80, 1.0))
		day_night_bg.color = Color(0.06, 0.08, 0.15, 0.90)
	else:
		day_night_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.70))
		day_night_bg.color = Color(0.09, 0.10, 0.12, 0.88)

func set_tipsiness(value: int, shake: bool) -> void:
	tipsiness_value = value
	tipsiness_shake_active = shake
	if tipsy_label == null:
		return
	var tier: int = 0
	for i in range(GameConfig.TIPSY_TIER_THRESHOLDS.size()):
		if value >= int(GameConfig.TIPSY_TIER_THRESHOLDS[i]):
			tier = i
	var tier_name: String = String(GameConfig.TIPSY_TIER_NAMES[tier])
	if shake:
		tipsy_label.text = "醉意 %d · %s · 刻度抖动" % [value, tier_name]
		tipsy_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.34))
		tipsy_bg.color = Color(0.18, 0.09, 0.07, 0.92)
	else:
		tipsy_label.text = "醉意 %d · %s" % [value, tier_name]
		tipsy_label.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
		tipsy_bg.color = Color(0.09, 0.10, 0.12, 0.88)
	if tipsy_fill != null:
		tipsy_fill.offset_right = 482.0 + 208.0 * clampf(float(value) / 100.0, 0.0, 1.0)
		match tier:
			1:
				tipsy_fill.color = Color(0.72, 0.60, 0.34, 0.92)
			2:
				tipsy_fill.color = Color(0.84, 0.52, 0.26, 0.94)
			3:
				tipsy_fill.color = Color(0.90, 0.36, 0.22, 0.95)
			4:
				tipsy_fill.color = Color(0.96, 0.24, 0.20, 0.98)
			_:
				tipsy_fill.color = Color(0.62, 0.48, 0.28, 0.92)

func flash_stamina_low() -> void:
	stamina_flash_timer = 0.5

func set_combat_state(state: Dictionary) -> void:
	combat_state = state
	if combat_bg == null:
		return
	var school_name: String = str(state.get("school_name", ""))
	combat_title.text = "战斗 · " + (school_name if school_name != "" else "未定流派")
	var mp_now: int = int(state.get("mp", 0))
	var mp_max: int = maxi(int(state.get("mp_max", 1)), 1)
	mp_label.text = "灵力 %d / %d" % [mp_now, mp_max]
	mp_fill.offset_right = 1004.0 + 262.0 * clampf(float(mp_now) / float(mp_max), 0.0, 1.0)
	var st_now: float = float(state.get("stamina", 0.0))
	var st_max: float = maxf(float(state.get("stamina_max", 100.0)), 1.0)
	stam_label.text = "体力 %d / %d" % [int(round(st_now)), int(round(st_max))]
	stam_fill.offset_right = 1004.0 + 262.0 * clampf(st_now / st_max, 0.0, 1.0)
	if stamina_flash_timer > 0.0:
		stam_fill.color = Color(1.0, 0.44, 0.30, 0.98)
		stam_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.48))
	else:
		stam_fill.color = Color(0.60, 0.88, 0.82, 0.92)
		stam_label.add_theme_color_override("font_color", Color(0.80, 0.94, 0.90))
	var pips: int = int(state.get("block_pips", 0))
	var break_t: float = float(state.get("block_break", 0.0))
	for i in range(block_pips.size()):
		block_pips[i].color = Color(0.88, 0.72, 0.26, 0.98) if i < pips else Color(0.18, 0.19, 0.21, 0.95)
	if break_t > 0.0:
		block_label.text = "破防喘气 %.1fs" % break_t
		block_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.42))
	else:
		block_label.text = "格挡值 %d / %d" % [pips, GameConfig.BLOCK_MAX_PIPS]
		block_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	var wines: Array = state.get("wines", [])
	for i in range(wine_labels.size()):
		if i < wines.size():
			var w: Dictionary = wines[i]
			var count_text: String = "∞" if GameConfig.WINE_INFINITE else "×%d" % int(w.get("count", 0))
			wine_labels[i].text = "%d %s %s" % [int(w.get("slot", i + 1)), str(w.get("name", "")), count_text]
			wine_labels[i].add_theme_color_override("font_color", Color(0.90, 0.86, 0.74) if int(w.get("count", 0)) > 0 or GameConfig.WINE_INFINITE else Color(0.52, 0.52, 0.54))
		else:
			wine_labels[i].text = ""
	var skills: Array = state.get("skills", [])
	for i in range(skill_labels.size()):
		if i < skills.size():
			var s: Dictionary = skills[i]
			var cd: float = float(s.get("cd", 0.0))
			if cd > 0.0:
				skill_labels[i].text = "%s %s  CD %.1fs" % [str(s.get("key", "")), str(s.get("name", "")), cd]
				skill_labels[i].add_theme_color_override("font_color", Color(0.60, 0.62, 0.66))
			else:
				skill_labels[i].text = "%s %s  就绪" % [str(s.get("key", "")), str(s.get("name", ""))]
				skill_labels[i].add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
		else:
			skill_labels[i].text = ""
	var states: Array[String] = []
	if float(state.get("drink_progress", 0.0)) > 0.0:
		states.append("喝酒中 %.1fs" % (GameConfig.DRINK_TIME * (1.0 - float(state.get("drink_progress", 0.0)))))
	if float(state.get("wine_lure", 0.0)) > 0.0:
		states.append("酒引 %.1fs（X）" % float(state.get("wine_lure", 0.0)))
	if float(state.get("parry", 0.0)) > 0.0:
		states.append("霸体 %.1fs" % float(state.get("parry", 0.0)))
	if int(state.get("sword_qi", 0)) > 0:
		states.append("剑气 %d" % int(state.get("sword_qi", 0)))
	if float(state.get("attack_buff", 0.0)) > 0.0:
		states.append("酒劲攻击 %.1fs" % float(state.get("attack_buff", 0.0)))
	if float(state.get("dodge_buff", 0.0)) > 0.0:
		states.append("酒劲闪避 %.1fs" % float(state.get("dodge_buff", 0.0)))
	if bool(state.get("blocking", false)):
		states.append("格挡 %d%%" % int(round(float(state.get("block_effect", 1.0)) * 100.0)))
	if states.is_empty():
		combat_state_label.text = "暴击 %d%% · 闪避 %d%%" % [int(round(float(state.get("crit_chance", 0.05)) * 100.0)), int(round(float(state.get("dodge_chance", 0.0)) * 100.0))]
		combat_state_label.add_theme_color_override("font_color", Color(0.74, 0.78, 0.82))
	else:
		combat_state_label.text = " ｜ ".join(PackedStringArray(states))
		combat_state_label.add_theme_color_override("font_color", Color(0.92, 0.86, 0.62))

func set_retribution_status(p_mark_layers: int, p_mark_timer: float, p_warn_stage: int, p_lost_soul_active: bool, p_lost_soul_timer: float) -> void:
	mark_layers = p_mark_layers
	mark_timer = p_mark_timer
	warn_stage = p_warn_stage
	lost_soul_active = p_lost_soul_active
	lost_soul_timer = p_lost_soul_timer
	if retrib_label == null:
		return
	var show_retrib: bool = system_hud_enabled and hud_stage >= GameConfig.HUD_STAGE_4 and (p_mark_layers > 0 or p_lost_soul_active)
	retrib_bg.visible = show_retrib
	retrib_label.visible = show_retrib
	if p_lost_soul_active:
		retrib_label.text = "失魂 %.1fs ｜ 借皮客/哭丧傀/村民围攻" % maxf(p_lost_soul_timer, 0.0)
		retrib_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.50))
		retrib_bg.color = Color(0.20, 0.06, 0.06, 0.94)
	elif p_mark_layers > 0:
		retrib_label.text = "报应暗记 %.1fs ｜ 预警 %d/3" % [maxf(p_mark_timer, 0.0), p_warn_stage]
		retrib_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.42))
		retrib_bg.color = Color(0.16, 0.10, 0.06, 0.92)
	else:
		retrib_label.text = "报应暗记：无"
		retrib_label.add_theme_color_override("font_color", Color(0.84, 0.86, 0.88))
		retrib_bg.color = Color(0.09, 0.10, 0.12, 0.88)

func set_narrator(speaker: String, text: String, tag: String = "") -> void:
	_ensure_gate()
	narrator_speaker_text = speaker
	narrator_text = text
	narrator_tag = tag
	if narrator_label == null:
		return
	var show: bool = text != "" and (system_hud_enabled or (bind_narrator_active and tag == "bind"))
	narrator_bg.visible = show
	narrator_label.visible = show
	if not show:
		narrator_label.text = ""
		return
	var clean_text: String = text
	if speaker != "" and clean_text.begins_with(speaker + "："):
		clean_text = clean_text.substr(speaker.length() + 1)
	narrator_label.text = (speaker + "：" + clean_text) if speaker != "" else clean_text
	if tag == "preburst" or tag == "lost_soul_start":
		narrator_label.add_theme_color_override("font_color", Color(1.0, 0.76, 0.62))
	elif tag == "violation":
		narrator_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.70))
	elif tag == "temple":
		narrator_label.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0))
	else:
		narrator_label.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))

func set_retribution_edge(strength: float) -> void:
	edge_strength = clampf(strength, 0.0, 1.0)
	if retrib_edge_l == null:
		return
	var show: bool = edge_strength > 0.005 and system_hud_enabled
	retrib_edge_l.visible = show
	retrib_edge_r.visible = show
	retrib_edge_t.visible = show
	retrib_edge_b.visible = show
	if show:
		var alpha: float = clampf(0.10 + 0.62 * edge_strength, 0.0, 0.72)
		retrib_edge_l.color = Color(0.92, 0.18, 0.20, alpha)
		retrib_edge_r.color = Color(0.92, 0.18, 0.20, alpha)
		retrib_edge_t.color = Color(0.92, 0.18, 0.20, alpha * 0.75)
		retrib_edge_b.color = Color(0.92, 0.18, 0.20, alpha * 0.75)

func get_visible_blocks() -> Dictionary:
	var out: Dictionary = {}
	if hp_bg.visible:
		out["hp_bg"] = hp_bg.get_global_rect()
	if goal_bg.visible:
		out["goal_bg"] = goal_bg.get_global_rect()
	if boss_bg.visible:
		out["boss_bg"] = boss_bg.get_global_rect()
	if duty_border.visible:
		out["duty_border"] = duty_border.get_global_rect()
	if rec_bg.visible:
		out["rec_bg"] = rec_bg.get_global_rect()
	if rule_status_bg.visible:
		out["rule_status_bg"] = rule_status_bg.get_global_rect()
	if expl_bg.visible:
		out["expl_bg"] = expl_bg.get_global_rect()
	if tipsy_bg.visible:
		out["tipsy_bg"] = tipsy_bg.get_global_rect()
	if combat_bg.visible:
		out["combat_bg"] = combat_bg.get_global_rect()
	if retrib_bg.visible:
		out["retrib_bg"] = retrib_bg.get_global_rect()
	if day_night_bg.visible:
		out["day_night_bg"] = day_night_bg.get_global_rect()
	if narrator_bg.visible:
		out["narrator_bg"] = narrator_bg.get_global_rect()
	if frenzy_bg.visible:
		out["frenzy_bg"] = frenzy_bg.get_global_rect()
	if toast_bg.visible:
		out["toast_bg"] = toast_bg.get_global_rect()
	if moon_bg.visible:
		out["moon_bg"] = moon_bg.get_global_rect()
	if pressure_bg.visible:
		out["pressure_bg"] = pressure_bg.get_global_rect()
	if reverse_bg.visible:
		out["reverse_bg"] = reverse_bg.get_global_rect()
	if f_prompt_label.visible:
		out["f_prompt"] = f_prompt_label.get_global_rect()
	if dialogue_panel.visible:
		out["dialogue_panel"] = dialogue_panel.get_global_rect()
	if keys_label.visible:
		out["keys_label"] = keys_label.get_global_rect()
	if guide_label.visible:
		out["guide_label"] = guide_label.get_global_rect()
	if end_card_panel.visible:
		out["end_card_panel"] = end_card_panel.get_global_rect()
	if death_panel.visible:
		out["death_panel"] = death_panel.get_global_rect()
	return out
