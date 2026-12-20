extends RefCounted
## 《醺》UI 公共主题（仅 scripts/ui/** 内部复用，不依赖场景与 autoload）
## 配色：墨黑 #141414 / 冷青灰 #5C7A80 / 月白 #E8E4D8 / 酒红 #8C2F32 / 鎏金 #B08D57 / 雾灰 #9AA3A3

const INK := Color("#141414")
const TEAL := Color("#5C7A80")
const MOON := Color("#E8E4D8")
const WINE := Color("#8C2F32")
const GOLD := Color("#B08D57")
const MIST := Color("#9AA3A3")

static var _font_loaded: bool = false
static var _font: Font = null


## 中文字体：优先 assets/fonts 下的 ttf/otf；没有则返回 null（调用方不覆盖，用 Godot 默认字体）。
static func font() -> Font:
	if _font_loaded:
		return _font
	_font_loaded = true
	var dir := DirAccess.open("res://assets/fonts")
	if dir == null:
		return null
	var candidates: Array = []
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			var ext: String = fname.get_extension().to_lower()
			if ext == "ttf" or ext == "otf" or ext == "ttc":
				candidates.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	candidates.sort()
	for cand in candidates:
		var res: Resource = load("res://assets/fonts/" + str(cand))
		if res is Font:
			_font = res
			break
	return _font


static func make_sb(bg: Color, border: Color, width: int = 2, radius: int = 8, margin_h: int = 14, margin_v: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(margin_h)
	sb.content_margin_right = float(margin_h)
	sb.content_margin_top = float(margin_v)
	sb.content_margin_bottom = float(margin_v)
	sb.anti_aliasing = true
	return sb


static func make_label(text: String, size: int = 20, color: Color = MOON) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	var f: Font = font()
	if f != null:
		l.add_theme_font_override("font", f)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 给 Label 加墨色描边，提升在场景上的可读性（HUD 用）。
static func add_outline(l: Label, size: int = 5, color: Color = Color(0.04, 0.04, 0.04, 0.9)) -> void:
	l.add_theme_constant_override("outline_size", size)
	l.add_theme_color_override("font_outline_color", color)


static func make_button(text: String, font_size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", MOON)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", MOON)
	b.add_theme_color_override("font_disabled_color", Color(MIST, 0.45))
	b.add_theme_stylebox_override("normal", make_sb(Color(INK, 0.88), Color(GOLD, 0.45), 2, 6, 14, 8))
	b.add_theme_stylebox_override("hover", make_sb(Color(0.17, 0.13, 0.10, 0.96), GOLD, 2, 6, 14, 8))
	b.add_theme_stylebox_override("pressed", make_sb(Color(GOLD, 0.92), GOLD, 2, 6, 14, 8))
	b.add_theme_stylebox_override("disabled", make_sb(Color(INK, 0.55), Color(MIST, 0.22), 2, 6, 14, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var f: Font = font()
	if f != null:
		b.add_theme_font_override("font", f)
	return b


static func make_panel(bg: Color = Color(INK, 0.88), border: Color = Color(GOLD, 0.5), width: int = 2, radius: int = 8, margin_h: int = 16, margin_v: int = 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", make_sb(bg, border, width, radius, margin_h, margin_v))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## 播放按钮点击音（AudioManager 存在时）；无音频资源也安全。
static func play_click(node: Node) -> void:
	if node == null or not node.is_inside_tree():
		return
	if node.has_node("/root/AudioManager"):
		var am: Node = node.get_node("/root/AudioManager")
		am.call("play_sfx", "res://assets/audio/sfx/ui_click.wav", -6.0)
