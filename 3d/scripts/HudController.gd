extends CanvasLayer

const GameConfig = preload("res://scripts/GameConfig.gd")

var hp_fill: ColorRect
var hp_label: Label
var goal_label: Label
var f_prompt_label: Label
var dialogue_panel: ColorRect
var dialogue_label: Label
var dialogue_hint_label: Label
var toast_label: Label
var keys_label: Label
var end_card_panel: ColorRect
var end_card_label: Label
var death_panel: ColorRect
var death_label: Label

var toast_timer: float = 0.0
var toast_queue: Array[String] = []
var keys_visible: bool = true
var ui_font: Font

func _ready() -> void:
	ui_font = _build_cjk_font()
	_build_ui()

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

func _build_ui() -> void:
	var hp_bg := ColorRect.new()
	hp_bg.color = Color(0.08, 0.08, 0.08, 0.75)
	_set_rect(hp_bg, 0.0, 0.0, 0.0, 0.0, 18.0, 18.0, 318.0, 44.0)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hp_bg)

	hp_fill = ColorRect.new()
	hp_fill.color = Color(0.82, 0.22, 0.22, 0.95)
	_set_rect(hp_fill, 0.0, 0.0, 0.0, 0.0, 22.0, 22.0, 314.0, 40.0)
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hp_fill)

	hp_label = Label.new()
	hp_label.text = "HP: 100 / 100"
	hp_label.add_theme_font_size_override("font_size", 16)
	_set_rect(hp_label, 0.0, 0.0, 0.0, 0.0, 22.0, 22.0, 314.0, 40.0)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(hp_label)
	add_child(hp_label)

	goal_label = Label.new()
	goal_label.text = ""
	goal_label.add_theme_font_size_override("font_size", 20)
	goal_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
	_set_rect(goal_label, 1.0, 0.0, 1.0, 0.0, -620.0, 18.0, -18.0, 64.0)
	goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	goal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(goal_label)
	add_child(goal_label)

	toast_label = Label.new()
	toast_label.text = ""
	toast_label.add_theme_font_size_override("font_size", 24)
	toast_label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85))
	_set_rect(toast_label, 0.5, 0.0, 0.5, 0.0, -360.0, 78.0, 360.0, 130.0)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.visible = false
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(toast_label)
	add_child(toast_label)

	f_prompt_label = Label.new()
	f_prompt_label.text = ""
	f_prompt_label.add_theme_font_size_override("font_size", 22)
	f_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.35))
	_set_rect(f_prompt_label, 0.5, 1.0, 0.5, 1.0, -280.0, -146.0, 280.0, -104.0)
	f_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	f_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	f_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(f_prompt_label)
	add_child(f_prompt_label)

	dialogue_panel = ColorRect.new()
	dialogue_panel.color = Color(0.04, 0.05, 0.07, 0.88)
	_set_rect(dialogue_panel, 0.5, 1.0, 0.5, 1.0, -430.0, -278.0, 430.0, -164.0)
	dialogue_panel.visible = false
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dialogue_panel)

	dialogue_label = Label.new()
	dialogue_label.text = ""
	dialogue_label.add_theme_font_size_override("font_size", 21)
	dialogue_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	_set_rect(dialogue_label, 0.5, 1.0, 0.5, 1.0, -410.0, -268.0, 410.0, -202.0)
	dialogue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	dialogue_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(dialogue_label)
	add_child(dialogue_label)

	dialogue_hint_label = Label.new()
	dialogue_hint_label.text = ""
	dialogue_hint_label.add_theme_font_size_override("font_size", 15)
	dialogue_hint_label.add_theme_color_override("font_color", Color(0.75, 0.82, 0.88))
	_set_rect(dialogue_hint_label, 0.5, 1.0, 0.5, 1.0, -410.0, -198.0, 410.0, -168.0)
	dialogue_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dialogue_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialogue_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(dialogue_hint_label)
	add_child(dialogue_hint_label)

	keys_label = Label.new()
	keys_label.text = GameConfig.KEYS_TEXT
	keys_label.add_theme_font_size_override("font_size", 15)
	keys_label.add_theme_color_override("font_color", Color(0.85, 0.88, 0.90))
	_set_rect(keys_label, 0.0, 1.0, 0.0, 1.0, 16.0, -44.0, 1040.0, -12.0)
	keys_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	keys_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	keys_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(keys_label)
	add_child(keys_label)

	end_card_panel = ColorRect.new()
	end_card_panel.color = Color(0.03, 0.04, 0.06, 0.92)
	_set_rect(end_card_panel, 0.5, 0.5, 0.5, 0.5, -390.0, -170.0, 390.0, 170.0)
	end_card_panel.visible = false
	end_card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(end_card_panel)

	end_card_label = Label.new()
	end_card_label.text = ""
	end_card_label.visible = false
	end_card_label.add_theme_font_size_override("font_size", 21)
	end_card_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.92))
	_set_rect(end_card_label, 0.5, 0.5, 0.5, 0.5, -365.0, -145.0, 365.0, 145.0)
	end_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_card_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end_card_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	end_card_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(end_card_label)
	add_child(end_card_label)

	death_panel = ColorRect.new()
	death_panel.color = Color(0.12, 0.02, 0.02, 0.90)
	_set_rect(death_panel, 0.5, 0.5, 0.5, 0.5, -260.0, -75.0, 260.0, 75.0)
	death_panel.visible = false
	death_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(death_panel)

	death_label = Label.new()
	death_label.text = GameConfig.DEATH_TEXT
	death_label.visible = false
	death_label.add_theme_font_size_override("font_size", 24)
	death_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.78))
	_set_rect(death_label, 0.5, 0.5, 0.5, 0.5, -240.0, -55.0, 240.0, 55.0)
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	death_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(death_label)
	add_child(death_label)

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
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_label.visible = false
			_next_toast()

func _next_toast() -> void:
	if toast_queue.is_empty():
		return
	var text: String = toast_queue.pop_front()
	toast_label.text = text
	toast_label.visible = true
	toast_timer = 2.5

func set_hp(current_hp: int, max_hp: int) -> void:
	var ratio: float = clamp(float(current_hp) / float(max_hp), 0.0, 1.0)
	hp_fill.offset_right = 22.0 + 292.0 * ratio
	hp_label.text = "HP: %d / %d" % [current_hp, max_hp]

func set_goal(text: String) -> void:
	goal_label.text = text

func set_f_prompt(text: String) -> void:
	f_prompt_label.text = text
	f_prompt_label.visible = text != ""

func show_dialogue(speaker: String, text: String) -> void:
	dialogue_panel.visible = true
	dialogue_label.text = "%s\n%s" % [speaker, text]

func show_dialogue_hint(hint: String) -> void:
	dialogue_hint_label.text = hint

func hide_dialogue() -> void:
	dialogue_panel.visible = false
	dialogue_label.text = ""
	dialogue_hint_label.text = ""

func show_toast(text: String, duration: float = 2.5) -> void:
	toast_queue.append(text)
	toast_timer = 0.0
	_next_toast()

func show_end_card() -> void:
	end_card_label.text = GameConfig.END_CARD_TEXT
	end_card_label.visible = true
	end_card_panel.visible = true

func hide_end_card() -> void:
	end_card_label.visible = false
	end_card_panel.visible = false

func show_death() -> void:
	death_label.visible = true
	death_panel.visible = true

func hide_death() -> void:
	death_label.visible = false
	death_panel.visible = false

func toggle_keys() -> void:
	keys_visible = not keys_visible
	keys_label.visible = keys_visible
