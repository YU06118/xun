## VSlice-9 极简 UI：血条 / Boss 血条（含阶段标记）与脸谱提示 / 贴假脸挣脱提示 / 当前目标 / 交互提示 / 角落键位表 / 单句对话 / 解锁与预演失败提示 / 只读规矩线索页 / 暂停条 / 结束卡
extends CanvasLayer

signal pause_resume
signal pause_restart
signal pause_quit

const FONT_NAMES := ["Microsoft YaHei", "微软雅黑", "SimHei", "PingFang SC", "Noto Sans CJK SC", "WenQuanYi Zen Hei"]
const HP_BAR_POS := Vector2(26.0, 22.0)
const HP_BAR_SIZE := Vector2(340.0, 26.0)
const BOSS_BAR_RECT := Rect2(360.0, 64.0, 560.0, 54.0)
const GOAL_POS := Vector2(850.0, 22.0)
const GOAL_SIZE := Vector2(406.0, 34.0)
const HINT_POS := Vector2(0.0, 662.0)
const HINT_SIZE := Vector2(1280.0, 36.0)
const LINE_PANEL_RECT := Rect2(160.0, 508.0, 960.0, 132.0)
const KEY_HELP_RECT := Rect2(922.0, 644.0, 342.0, 68.0)
const UNLOCK_PANEL_RECT := Rect2(370.0, 72.0, 540.0, 86.0)
const NOTES_PANEL_RECT := Rect2(340.0, 160.0, 600.0, 420.0)
const PAUSE_PANEL_RECT := Rect2(410.0, 292.0, 460.0, 124.0)
const UNLOCK_VISIBLE_SECONDS := 4.5
const KEY_HELP_ENTRIES := [
	"WASD/方向键 移动", "Space 跳跃/二段跳", "J/左键 攻击",
	"K/Shift 闪避", "F 交互", "Tab 规矩/线索",
	"R 重玩", "Esc 暂停/退出", "H 隐藏键位",
]

var _font: Font
var _hp_bar: HpBar
var _boss_bar: BossBar
var _goal: Label
var _hint: Label
var _key_help_panel: Panel
var _key_help_grid: GridContainer
var _line_panel: Panel
var _speaker_label: Label
var _line_label: Label
var _line_continue: Label
var _unlock_panel: Panel
var _unlock_main: Label
var _unlock_sub: Label
var _unlock_t := 0.0
var _face_mask_prompt: Label
var _notes_root: Control
var _notes_panel: Panel
var _notes_title: Label
var _notes_readonly: Label
var _notes_rows: Label
var _notes_footer: Label
var _pause_root: Control
var _pause_resume_btn: Button
var _pause_restart_btn: Button
var _pause_quit_btn: Button
var _end_root: Control
var _end_title: Label
var _end_sub: Label
var _end_next: Label
var _end_hint: Label


class HpBar extends Control:
	var hp := 100.0
	var max_hp := 100.0
	var font: Font

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r.grow(3.0), Color(0.02, 0.03, 0.04, 0.55))
		draw_rect(r, Color(0.16, 0.11, 0.10, 0.92))
		var ratio := 0.0
		if max_hp > 0.0:
			ratio = clampf(hp / max_hp, 0.0, 1.0)
		if ratio > 0.0:
			var fr := Rect2(Vector2(2.0, 2.0), Vector2((size.x - 4.0) * ratio, size.y - 4.0))
			draw_rect(fr, Color(0.74, 0.22, 0.16, 0.96))
			draw_rect(Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.42)), Color(0.90, 0.34, 0.24, 0.55))
		draw_rect(r, Color(0.83, 0.72, 0.48, 0.85), false, 2.0)
		if font != null:
			var text := "气血  %d / %d" % [int(round(hp)), int(round(max_hp))]
			draw_string(font, Vector2(12.0, size.y - 7.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1.0, 0.96, 0.88, 0.96))


class BossBar extends Control:
	var hp := 100.0
	var max_hp := 100.0
	var face_text := ""
	var face_color := Color(0.84, 0.76, 0.58)
	var phase_text := ""
	var phase_color := Color(0.94, 0.44, 0.34)
	var font: Font

	func _draw() -> void:
		if font == null:
			return
		var title := "千面假人"
		draw_string(font, Vector2(1.0, 19.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.02, 0.02, 0.02, 0.88))
		draw_string(font, Vector2(0.0, 18.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.96, 0.88, 0.68, 0.98))
		if phase_text != "":
			var title_w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			var px := title_w + 14.0
			draw_string(font, Vector2(px + 1.0, 19.0), phase_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.02, 0.02, 0.02, 0.88))
			draw_string(font, Vector2(px, 18.0), phase_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, phase_color)
		if face_text != "":
			var fw := font.get_string_size(face_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var shadow := Color(0.02, 0.02, 0.02, 0.88)
			draw_string(font, Vector2(size.x - fw + 1.0, 19.0), face_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, shadow)
			draw_string(font, Vector2(size.x - fw, 18.0), face_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, face_color)
		var bar := Rect2(0.0, 28.0, size.x, 22.0)
		draw_rect(bar.grow(3.0), Color(0.02, 0.03, 0.04, 0.62))
		draw_rect(bar, Color(0.12, 0.09, 0.11, 0.95))
		var ratio := 0.0
		if max_hp > 0.0:
			ratio = clampf(hp / max_hp, 0.0, 1.0)
		if ratio > 0.0:
			var fr := Rect2(bar.position + Vector2(2.0, 2.0), Vector2((bar.size.x - 4.0) * ratio, bar.size.y - 4.0))
			draw_rect(fr, Color(0.62, 0.23, 0.34, 0.96))
			draw_rect(Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.42)), Color(0.86, 0.42, 0.46, 0.55))
		for i in range(1, 4):
			var tx := bar.position.x + bar.size.x * float(i) / 4.0
			draw_line(Vector2(tx, bar.position.y + 2.0), Vector2(tx, bar.end.y - 2.0), Color(0.03, 0.03, 0.03, 0.45), 1.5)
		draw_rect(bar, Color(0.83, 0.72, 0.48, 0.88), false, 2.0)


func _ready() -> void:
	layer = 10
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(FONT_NAMES)
	_build()


func _process(delta: float) -> void:
	if _unlock_t > 0.0:
		_unlock_t = maxf(0.0, _unlock_t - delta)
		if _unlock_t <= 0.0:
			_unlock_panel.visible = false


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_hp_bar = HpBar.new()
	_hp_bar.font = _font
	_hp_bar.position = HP_BAR_POS
	_hp_bar.size = HP_BAR_SIZE
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hp_bar)

	_boss_bar = BossBar.new()
	_boss_bar.font = _font
	_boss_bar.position = BOSS_BAR_RECT.position
	_boss_bar.size = BOSS_BAR_RECT.size
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.visible = false
	root.add_child(_boss_bar)

	_goal = _make_label(21, Color(0.95, 0.88, 0.70, 0.96))
	_goal.position = GOAL_POS
	_goal.size = GOAL_SIZE
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_goal.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.03, 0.92))
	_goal.add_theme_constant_override("outline_size", 6)
	_goal.text = "当前目标：靠近陈老栓，按 F 对话"
	root.add_child(_goal)

	_hint = Label.new()
	_hint.position = HINT_POS
	_hint.size = HINT_SIZE
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_override("font", _font)
	_hint.add_theme_font_size_override("font_size", 21)
	_hint.add_theme_color_override("font_color", Color(0.95, 0.88, 0.70, 0.96))
	_hint.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.03, 0.92))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint)

	# 右下角常驻精简键位表：半透明底、不接收鼠标、不挡中央提示/角色
	_key_help_panel = Panel.new()
	_key_help_panel.name = "KeyHelp"
	_key_help_panel.position = KEY_HELP_RECT.position
	_key_help_panel.size = KEY_HELP_RECT.size
	_key_help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var key_sb := StyleBoxFlat.new()
	key_sb.bg_color = Color(0.035, 0.045, 0.055, 0.58)
	key_sb.border_color = Color(0.78, 0.66, 0.40, 0.30)
	key_sb.set_border_width_all(1)
	key_sb.set_corner_radius_all(4)
	_key_help_panel.add_theme_stylebox_override("panel", key_sb)
	root.add_child(_key_help_panel)

	_key_help_grid = GridContainer.new()
	_key_help_grid.columns = 3
	_key_help_grid.position = Vector2(10.0, 7.0)
	_key_help_grid.size = Vector2(KEY_HELP_RECT.size.x - 20.0, KEY_HELP_RECT.size.y - 12.0)
	_key_help_grid.add_theme_constant_override("h_separation", 14)
	_key_help_grid.add_theme_constant_override("v_separation", 1)
	_key_help_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_help_panel.add_child(_key_help_grid)
	for entry in KEY_HELP_ENTRIES:
		var key_label := _make_label(12, Color(0.86, 0.82, 0.74, 0.88))
		key_label.text = String(entry)
		_key_help_grid.add_child(key_label)

	_unlock_panel = Panel.new()
	_unlock_panel.position = UNLOCK_PANEL_RECT.position
	_unlock_panel.size = UNLOCK_PANEL_RECT.size
	_unlock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unlock_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_unlock_panel.visible = false
	root.add_child(_unlock_panel)

	_unlock_main = _make_label(19, Color(0.98, 0.88, 0.62, 0.98))
	_unlock_main.position = Vector2(20.0, 12.0)
	_unlock_main.size = Vector2(500.0, 30.0)
	_unlock_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unlock_panel.add_child(_unlock_main)

	_unlock_sub = _make_label(14, Color(0.74, 0.70, 0.60, 0.92))
	_unlock_sub.position = Vector2(20.0, 48.0)
	_unlock_sub.size = Vector2(500.0, 24.0)
	_unlock_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unlock_panel.add_child(_unlock_sub)

	# VSlice-9 贴假脸提示：Boss 血条下方居中，命中后出现，撕掉/到期自动收起
	_face_mask_prompt = _make_label(22, Color(1.0, 0.74, 0.56, 0.98))
	_face_mask_prompt.position = Vector2(0.0, 128.0)
	_face_mask_prompt.size = Vector2(1280.0, 34.0)
	_face_mask_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_face_mask_prompt.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.02, 0.95))
	_face_mask_prompt.add_theme_constant_override("outline_size", 7)
	_face_mask_prompt.visible = false
	root.add_child(_face_mask_prompt)

	_line_panel = Panel.new()
	_line_panel.position = LINE_PANEL_RECT.position
	_line_panel.size = LINE_PANEL_RECT.size
	_line_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_line_panel.visible = false
	root.add_child(_line_panel)

	_speaker_label = _make_label(20, Color(0.88, 0.76, 0.48, 0.98))
	_speaker_label.position = Vector2(30.0, 12.0)
	_speaker_label.size = Vector2(880.0, 28.0)
	_line_panel.add_child(_speaker_label)

	_line_label = _make_label(23, Color(0.96, 0.93, 0.86, 0.98))
	_line_label.position = Vector2(30.0, 42.0)
	_line_label.size = Vector2(900.0, 42.0)
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_panel.add_child(_line_label)

	_line_continue = _make_label(15, Color(0.72, 0.68, 0.58, 0.85))
	_line_continue.position = Vector2(30.0, 94.0)
	_line_continue.size = Vector2(900.0, 24.0)
	_line_continue.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_line_continue.text = "按 F 继续 · Esc 关闭"
	_line_panel.add_child(_line_continue)

	_notes_root = Control.new()
	_notes_root.name = "NotesRoot"
	_notes_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_notes_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notes_root.visible = false
	root.add_child(_notes_root)

	var notes_dim := ColorRect.new()
	notes_dim.color = Color(0.012, 0.016, 0.022, 0.62)
	notes_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notes_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notes_root.add_child(notes_dim)

	_notes_panel = Panel.new()
	_notes_panel.position = NOTES_PANEL_RECT.position
	_notes_panel.size = NOTES_PANEL_RECT.size
	_notes_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notes_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_notes_root.add_child(_notes_panel)

	_notes_title = _make_label(26, Color(0.95, 0.88, 0.70, 0.98))
	_notes_title.position = Vector2(36.0, 24.0)
	_notes_title.size = Vector2(300.0, 36.0)
	_notes_title.text = "规矩 · 线索"
	_notes_panel.add_child(_notes_title)

	_notes_readonly = _make_label(15, Color(0.66, 0.63, 0.55, 0.90))
	_notes_readonly.position = Vector2(360.0, 32.0)
	_notes_readonly.size = Vector2(204.0, 24.0)
	_notes_readonly.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_notes_readonly.text = "只读记录"
	_notes_panel.add_child(_notes_readonly)

	_notes_rows = _make_label(21, Color(0.94, 0.90, 0.82, 0.98))
	_notes_rows.position = Vector2(56.0, 96.0)
	_notes_rows.size = Vector2(488.0, 232.0)
	_notes_rows.add_theme_constant_override("line_spacing", 16)
	_notes_rows.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_notes_panel.add_child(_notes_rows)

	_notes_footer = _make_label(15, Color(0.70, 0.66, 0.56, 0.88))
	_notes_footer.position = Vector2(36.0, 376.0)
	_notes_footer.size = Vector2(528.0, 24.0)
	_notes_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_notes_footer.text = "Tab / Esc 关闭"
	_notes_panel.add_child(_notes_footer)

	# 极简暂停/退出条：全局 Esc 在正常游玩中打开；继续 / 重玩 / 退出
	_pause_root = Control.new()
	_pause_root.name = "PauseRoot"
	_pause_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_root.visible = false
	root.add_child(_pause_root)

	var pause_dim := ColorRect.new()
	pause_dim.color = Color(0.012, 0.016, 0.020, 0.58)
	pause_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_root.add_child(pause_dim)

	var pause_panel := Panel.new()
	pause_panel.name = "PauseBar"
	pause_panel.position = PAUSE_PANEL_RECT.position
	pause_panel.size = PAUSE_PANEL_RECT.size
	pause_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_pause_root.add_child(pause_panel)

	var pause_title := _make_label(18, Color(0.88, 0.80, 0.62, 0.96))
	pause_title.position = Vector2(0.0, 12.0)
	pause_title.size = Vector2(PAUSE_PANEL_RECT.size.x, 26.0)
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.text = "暂停 · Esc 返回"
	pause_panel.add_child(pause_title)

	var pause_row := HBoxContainer.new()
	pause_row.position = Vector2(38.0, 58.0)
	pause_row.size = Vector2(PAUSE_PANEL_RECT.size.x - 76.0, 42.0)
	pause_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_row.add_theme_constant_override("separation", 16)
	pause_panel.add_child(pause_row)

	_pause_resume_btn = _make_pause_button("继续")
	_pause_resume_btn.pressed.connect(_on_pause_resume_pressed)
	pause_row.add_child(_pause_resume_btn)

	_pause_restart_btn = _make_pause_button("重玩")
	_pause_restart_btn.pressed.connect(_on_pause_restart_pressed)
	pause_row.add_child(_pause_restart_btn)

	_pause_quit_btn = _make_pause_button("退出")
	_pause_quit_btn.pressed.connect(_on_pause_quit_pressed)
	pause_row.add_child(_pause_quit_btn)

	_end_root = Control.new()
	_end_root.name = "EndRoot"
	_end_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_root.visible = false
	root.add_child(_end_root)

	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.016, 0.020, 0.84)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_root.add_child(dim)

	_end_title = _make_label(52, Color(0.93, 0.86, 0.68, 1.0))
	_end_title.position = Vector2(0.0, 54.0)
	_end_title.size = Vector2(1280.0, 78.0)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_end_title.text = "VSlice-9 结束"
	_end_root.add_child(_end_title)

	_end_sub = _make_label(15, Color(0.86, 0.81, 0.68, 0.95))
	_end_sub.position = Vector2(0.0, 132.0)
	_end_sub.size = Vector2(1280.0, 420.0)
	_end_sub.add_theme_constant_override("line_spacing", -1)
	_end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_sub.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_end_root.add_child(_end_sub)

	_end_next = _make_label(20, Color(0.86, 0.78, 0.58, 0.96))
	_end_next.position = Vector2(0.0, 566.0)
	_end_next.size = Vector2(1280.0, 30.0)
	_end_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_root.add_child(_end_next)

	_end_hint = _make_label(17, Color(0.62, 0.58, 0.50, 0.90))
	_end_hint.position = Vector2(0.0, 604.0)
	_end_hint.size = Vector2(1280.0, 26.0)
	_end_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_hint.text = "按 R 重玩 · Esc 退出"
	_end_root.add_child(_end_hint)


func _make_label(font_size: int, color: Color) -> Label:
	var lb := Label.new()
	lb.add_theme_font_override("font", _font)
	lb.add_theme_font_size_override("font_size", font_size)
	lb.add_theme_color_override("font_color", color)
	lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lb


func _make_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.062, 0.072, 0.99)
	sb.border_color = Color(0.78, 0.66, 0.40, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	return sb


func _make_pause_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(104.0, 40.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", Color(0.94, 0.90, 0.82, 0.98))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.78, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.86, 0.62, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.94, 0.78, 1.0))
	btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.09, 0.10, 0.11, 0.96), Color(0.48, 0.40, 0.26, 0.75), 1))
	btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.14, 0.13, 0.12, 0.98), Color(0.82, 0.68, 0.40, 0.95), 1))
	btn.add_theme_stylebox_override("pressed", _make_button_style(Color(0.18, 0.15, 0.11, 0.98), Color(0.90, 0.74, 0.42, 1.0), 2))
	btn.add_theme_stylebox_override("focus", _make_button_style(Color(0.0, 0.0, 0.0, 0.0), Color(0.90, 0.74, 0.42, 0.95), 2))
	return btn


func _make_button_style(bg: Color, border: Color, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb


func _on_pause_resume_pressed() -> void:
	pause_resume.emit()


func _on_pause_restart_pressed() -> void:
	pause_restart.emit()


func _on_pause_quit_pressed() -> void:
	pause_quit.emit()


# —— 对外接口（由 vslice0.gd 调用）——

func set_hp(hp: float, max_hp: float) -> void:
	_hp_bar.max_hp = max_hp
	_hp_bar.hp = hp
	_hp_bar.queue_redraw()


func set_boss_bar_visible(show_bar: bool) -> void:
	_boss_bar.visible = show_bar


func set_boss_hp(hp: float, max_hp: float) -> void:
	_boss_bar.max_hp = max_hp
	_boss_bar.hp = hp
	_boss_bar.queue_redraw()


func set_boss_face(text: String, color: Color) -> void:
	_boss_bar.face_text = text
	_boss_bar.face_color = color
	_boss_bar.queue_redraw()


func set_boss_phase(text: String, color: Color = Color(0.94, 0.44, 0.34)) -> void:
	_boss_bar.phase_text = text
	_boss_bar.phase_color = color
	_boss_bar.queue_redraw()


func get_boss_phase_text() -> String:
	return _boss_bar.phase_text


func set_face_mask_prompt(show_prompt: bool, presses_left: int = 5) -> void:
	_face_mask_prompt.visible = show_prompt
	if show_prompt:
		_face_mask_prompt.text = "连按 F / J 撕掉假脸（还需 %d 次）" % maxi(1, presses_left)
	else:
		_face_mask_prompt.text = ""


func is_face_mask_prompt_visible() -> bool:
	return _face_mask_prompt.visible


func get_face_mask_prompt_text() -> String:
	return _face_mask_prompt.text


func is_boss_bar_visible() -> bool:
	return _boss_bar.visible


func get_boss_hp() -> float:
	return _boss_bar.hp


func get_boss_face_text() -> String:
	return _boss_bar.face_text


func set_goal(text: String) -> void:
	_goal.text = "当前目标：" + text


func set_hint(text: String) -> void:
	_hint.text = text


func set_key_help_visible(show_help: bool) -> void:
	_key_help_panel.visible = show_help


func is_key_help_visible() -> bool:
	return _key_help_panel.visible


func show_line(speaker: String, text: String) -> void:
	_speaker_label.text = speaker
	_speaker_label.visible = speaker != ""
	_line_label.text = text
	_line_panel.visible = true


func hide_line() -> void:
	_line_panel.visible = false


func show_unlock_notice(main_text: String, sub_text: String = "") -> void:
	_unlock_main.text = main_text
	_unlock_sub.text = sub_text
	_unlock_sub.visible = sub_text != ""
	_unlock_panel.visible = true
	_unlock_t = UNLOCK_VISIBLE_SECONDS


func hide_unlock_notice() -> void:
	_unlock_t = 0.0
	_unlock_panel.visible = false


func show_end(title: String, sub: String, next_line: String = "", hint_line: String = "按 R 重玩 · Esc 退出") -> void:
	_unlock_t = 0.0
	_unlock_panel.visible = false
	_boss_bar.visible = false
	_end_title.text = title
	_end_sub.text = sub
	_end_sub.visible = sub != ""
	_end_next.text = next_line
	_end_next.visible = next_line != ""
	_end_hint.text = hint_line
	_end_root.visible = true


func is_line_visible() -> bool:
	return _line_panel.visible


func is_unlock_visible() -> bool:
	return _unlock_panel.visible


func set_notes_visible(show_notes: bool) -> void:
	_notes_root.visible = show_notes


func set_notes_content(notice_read: bool, altar_read: bool, paper_read: bool, lamp_lit: bool, got_zhn: bool = false) -> void:
	var notice_state := "已读" if notice_read else "未读"
	var altar_state := "已读" if altar_read else "未读"
	var paper_state := "已读" if paper_read else "未读"
	var lamp_state := "已点亮" if lamp_lit else "未点亮"
	var zhn_line := "糟魂酿：已取得，二段跳已解锁" if got_zhn else "糟魂酿：未取得"
	_notes_rows.text = "村口告示　　　%s\n供桌线索　　　%s\n红纸人线索　　%s\n长明灯　　　　%s\n%s" % [notice_state, altar_state, paper_state, lamp_state, zhn_line]


func is_notes_visible() -> bool:
	return _notes_root.visible


func show_pause() -> void:
	_pause_root.visible = true
	if _pause_resume_btn != null:
		_pause_resume_btn.grab_focus()


func hide_pause() -> void:
	_pause_root.visible = false
	var focused := get_viewport().gui_get_focus_owner()
	if focused == _pause_resume_btn or focused == _pause_restart_btn or focused == _pause_quit_btn:
		focused.release_focus()


func is_pause_visible() -> bool:
	return _pause_root.visible