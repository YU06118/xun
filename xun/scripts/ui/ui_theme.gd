class_name UiTheme
extends RefCounted

const HdPixelHud := preload("res://scripts/ui/hd_pixel_hud.gd")
## 《醺》UI 公共主题（仅 scripts/ui/** 内部复用，不依赖场景与 autoload）
## 配色：墨黑 #141414 / 冷青灰 #5C7A80 / 月白 #E8E4D8 / 酒红 #8C2F32 / 鎏金 #B08D57 / 雾灰 #9AA3A3
## 美术方向：深色漆器 + 宣纸 + 细金线双描边 + 四角云纹 + 渐变内阴影；标题行楷、正文楷/宋。
## 字体仅运行时从 Windows 系统字体目录加载（不打包字体文件），缺失时逐级回退，最终 ThemeDB 默认字体。

const INK := Color("#141414")
const TEAL := Color("#5C7A80")
const MOON := Color("#E8E4D8")
const WINE := Color("#8C2F32")
const GOLD := Color("#B08D57")
const MIST := Color("#9AA3A3")

## 同色系明暗阶与少量辅助色
const INK_DEEP := Color("#0B0C0D")
const INK_SOFT := Color("#1B1F20")
const LACQUER := Color("#171516")
const LACQUER_HI := Color("#2B2422")
const GOLD_BRIGHT := Color("#D9BE86")
const GOLD_DIM := Color("#7A6240")
const WINE_DEEP := Color("#5E1F22")
const WINE_BRIGHT := Color("#B4453F")
const BAMBOO := Color("#2E4A3C")
const LEES_GOLD := Color("#C9A14A")
const LAMP := Color("#E0A458")
const PAPER := Color("#D9D2BF")
const PAPER_DIM := Color("#A89F8A")
const CINNABAR := Color("#C0392B")

## 工程内嵌字体：霞鹜文楷 Regular v1.530（SIL OFL 1.1，许可见 assets/fonts/OFL-1.1-LXGWWenKai.txt）
const BUNDLED_FONT := "res://assets/fonts/LXGWWenKai-Regular.ttf"
## 系统字体候选（内嵌字体之后逐级回退绝对路径）
const TITLE_FONT_CANDIDATES: Array = [
	BUNDLED_FONT,
	"C:/Windows/Fonts/STXINGKA.TTF",
	"C:/Windows/Fonts/STKAITI.TTF",
	"C:/Windows/Fonts/simkai.ttf",
	"C:/Windows/Fonts/FZSTK.TTF",
]
const BODY_FONT_CANDIDATES: Array = [
	BUNDLED_FONT,
	"C:/Windows/Fonts/STKAITI.TTF",
	"C:/Windows/Fonts/simkai.ttf",
	"C:/Windows/Fonts/STSONG.TTF",
	"C:/Windows/Fonts/simsun.ttc",
	"C:/Windows/Fonts/FZYTK.TTF",
]
const BOLD_FONT_CANDIDATES: Array = [
	BUNDLED_FONT,
	"C:/Windows/Fonts/STZHONGS.TTF",
	"C:/Windows/Fonts/simhei.ttf",
	"C:/Windows/Fonts/msyhbd.ttc",
]

## UI 贴图约定路径（art 代理产出；缺失自动回退程序化 StyleBox）
const TEX_PANEL_INK := "res://assets/art/ui/panel_ink.png"
const TEX_BTN_NORMAL := "res://assets/art/ui/button_normal.png"
const TEX_BTN_HOVER := "res://assets/art/ui/button_hover.png"
const TEX_BTN_PRESSED := "res://assets/art/ui/button_pressed.png"
const TEX_VIGNETTE := "res://assets/art/ui/vignette.png"
const TEX_PAPER := "res://assets/art/ui/paper_note.png"

static var _font_loaded: bool = false
static var _font: Font = null
static var _title_font: Font = null
static var _title_loaded: bool = false
static var _body_font: Font = null
static var _body_loaded: bool = false
static var _bold_font: Font = null
static var _bold_loaded: bool = false
static var _tex_cache: Dictionary = {}
static var _tex_missing: Dictionary = {}


# ============================================================ 字体

## 从候选列表加载字体；res:// 内嵌字体走 ResourceLoader（导入资源），系统绝对路径走动态加载。
## 全部候选失败时返回 null。
static func _load_first_font(candidates: Array) -> FontFile:
	for path_v in candidates:
		var path: String = str(path_v)
		if path.begins_with("res://"):
			var res: Resource = ResourceLoader.load(path)
			if res is FontFile:
				return res
			continue
		if not FileAccess.file_exists(path):
			continue
		var ff := FontFile.new()
		if ff.load_dynamic_font(path) == OK:
			return ff
	return null


## 行楷标题字体：STXINGKA → STKAITI → simkai → 默认。
static func font_title() -> Font:
	if _title_loaded:
		return _title_font
	_title_loaded = true
	var ff: FontFile = _load_first_font(TITLE_FONT_CANDIDATES)
	if ff != null:
		_title_font = ff
	else:
		_title_font = ThemeDB.fallback_font
	return _title_font


## 楷体/宋体正文字体：STKAITI → simkai → STSONG → simsun → 默认。
static func font_body() -> Font:
	if _body_loaded:
		return _body_font
	_body_loaded = true
	var ff: FontFile = _load_first_font(BODY_FONT_CANDIDATES)
	if ff != null:
		_body_font = ff
	else:
		_body_font = ThemeDB.fallback_font
	return _body_font


## 加粗字体（用于数值/强调）：系统有粗体则用粗体，否则给正文叠 0.55 加重描边。
static func font_bold() -> Font:
	if _bold_loaded:
		return _bold_font
	_bold_loaded = true
	var ff: FontFile = _load_first_font(BOLD_FONT_CANDIDATES)
	if ff != null:
		_bold_font = ff
		return _bold_font
	var base: Font = font_body()
	if base != null:
		var fv := FontVariation.new()
		fv.base_font = base
		fv.variation_embolden = 0.55
		_bold_font = fv
	else:
		_bold_font = ThemeDB.fallback_font
	return _bold_font


## 正文字体（语义保留：font() == font_body()）。
static func font() -> Font:
	return font_body()


## 兼容别名（契约 4.2 提到：world 侧若引用 UiTheme.kai_font()）。
static func kai_font() -> Font:
	return font_body()


# ============================================================ 贴图辅助

## 读取贴图（带缓存，缺失静默返回 null 且不反复报错）。
static func texture_or_null(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if _tex_missing.has(path):
		return null
	if not ResourceLoader.exists(path):
		_tex_missing[path] = true
		return null
	var res: Resource = load(path)
	if res is Texture2D:
		_tex_cache[path] = res
		return res
	_tex_missing[path] = true
	return null


## 把贴图切成九宫格 StyleBoxTexture；texture_margin 为四边留边（像素）。
static func _nine_patch(path: String, margin: int, fallback_bg: Color, fallback_border: Color, fallback_width: int = 2, radius: int = 8, margin_h: int = 14, margin_v: int = 10) -> StyleBox:
	var tex: Texture2D = texture_or_null(path)
	if tex == null:
		return make_sb(fallback_bg, fallback_border, fallback_width, radius, margin_h, margin_v)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = float(margin)
	sb.texture_margin_right = float(margin)
	sb.texture_margin_top = float(margin)
	sb.texture_margin_bottom = float(margin)
	sb.content_margin_left = float(margin_h)
	sb.content_margin_right = float(margin_h)
	sb.content_margin_top = float(margin_v)
	sb.content_margin_bottom = float(margin_v)
	return sb


## 全屏暗角贴图（有则返回，无则返回 null，调用方可程序化回退）。
static func vignette_texture() -> Texture2D:
	return texture_or_null(TEX_VIGNETTE)


# ============================================================ StyleBox

## 基础 StyleBoxFlat：支持分边描边、阴影、圆角。opts 可含：
##   border_top/bottom/left/right: int；shadow_color；shadow_size；shadow_offset；
##   expand_left/right/top/bottom: float
static func make_sb(bg: Color, border: Color, width: int = 2, radius: int = 8, margin_h: int = 14, margin_v: int = 10) -> StyleBoxFlat:
	return make_sb_ex(bg, border, width, radius, margin_h, margin_v, {})


static func make_sb_ex(bg: Color, border: Color, width: int = 2, radius: int = 8, margin_h: int = 14, margin_v: int = 10, opts: Dictionary = {}) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	if opts.has("border_top"):
		sb.border_width_top = int(opts["border_top"])
	if opts.has("border_bottom"):
		sb.border_width_bottom = int(opts["border_bottom"])
	if opts.has("border_left"):
		sb.border_width_left = int(opts["border_left"])
	if opts.has("border_right"):
		sb.border_width_right = int(opts["border_right"])
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 4
	sb.content_margin_left = float(margin_h)
	sb.content_margin_right = float(margin_h)
	sb.content_margin_top = float(margin_v)
	sb.content_margin_bottom = float(margin_v)
	sb.anti_aliasing = true
	var shadow_color: Variant = opts.get("shadow_color", null)
	if shadow_color is Color:
		sb.shadow_color = shadow_color
		sb.shadow_size = int(opts.get("shadow_size", 8))
		sb.shadow_offset = opts.get("shadow_offset", Vector2(0, 3))
	sb.expand_margin_left = float(opts.get("expand_left", 0))
	sb.expand_margin_right = float(opts.get("expand_right", 0))
	sb.expand_margin_top = float(opts.get("expand_top", 0))
	sb.expand_margin_bottom = float(opts.get("expand_bottom", 0))
	return sb


## 漆器面板 StyleBox：优先九宫格贴图 panel_ink.png，缺失回退 StyleBoxFlat（带阴影）。
static func make_decor_panel(bg: Color = Color(0.075, 0.07, 0.07, 0.94), border: Color = Color(GOLD, 0.82), radius: int = 10, margin_h: int = 22, margin_v: int = 16, use_texture: bool = true) -> StyleBox:
	if use_texture:
		var tex_sb: StyleBox = _nine_patch(TEX_PANEL_INK, 32, bg, border, 2, radius, margin_h, margin_v)
		if tex_sb is StyleBoxTexture:
			return tex_sb
	return make_sb_ex(bg, border, 2, radius, margin_h, margin_v, {
		"shadow_color": Color(0.0, 0.0, 0.0, 0.55),
		"shadow_size": 14,
		"shadow_offset": Vector2(0, 5),
	})


# ============================================================ 装饰控件

## 四角云纹/回纹装饰层：叠加在面板上（鼠标忽略）。
class DecorFrame extends Control:
	var border_color: Color = Color(0.69, 0.553, 0.341, 0.85)
	var border_dim: Color = Color(0.69, 0.553, 0.341, 0.35)
	var radius: int = 10
	var show_inner_frame: bool = true
	var inset: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 24.0:
			return
		# 外层细线 + 第二层内描边（双线金框）
		draw_rect(Rect2(0.5, 0.5, w - 1.0, h - 1.0), border_color, false, 1.3)
		if show_inner_frame:
			draw_rect(Rect2(4.5, 4.5, w - 9.0, h - 9.0), Color(border_color, 0.30), false, 1.0)
		# 四角回纹（L 形双钩 + 小方钉）
		_draw_corner(Vector2(7.0, 7.0), 1.0, 1.0)
		_draw_corner(Vector2(w - 7.0, 7.0), -1.0, 1.0)
		_draw_corner(Vector2(7.0, h - 7.0), 1.0, -1.0)
		_draw_corner(Vector2(w - 7.0, h - 7.0), -1.0, -1.0)
		# 上下中点的菱形钉
		_draw_diamond(Vector2(w * 0.5, 6.0), 5.0, Color(border_color, 0.85))
		_draw_diamond(Vector2(w * 0.5, h - 6.0), 5.0, Color(border_color, 0.85))
		# 顶部高光带（漆面反光）
		draw_rect(Rect2(12.0, 2.5, w - 24.0, 1.0), Color(1.0, 0.96, 0.86, 0.10))

	func _draw_corner(origin: Vector2, sx: float, sy: float) -> void:
		var arm: float = 16.0
		draw_line(origin, Vector2(origin.x + sx * arm, origin.y), border_color, 1.6)
		draw_line(origin, Vector2(origin.x, origin.y + sy * arm), border_color, 1.6)
		var i0 := origin + Vector2(sx * 5.0, sy * 5.0)
		draw_line(i0, i0 + Vector2(sx * 8.0, 0.0), border_dim, 1.2)
		draw_line(i0, i0 + Vector2(0.0, sy * 8.0), border_dim, 1.2)
		draw_line(i0 + Vector2(sx * 8.0, 0.0), i0 + Vector2(sx * 8.0, sy * 5.0), border_dim, 1.2)
		draw_line(i0 + Vector2(0.0, sy * 8.0), i0 + Vector2(sx * 5.0, sy * 8.0), border_dim, 1.2)
		_draw_diamond(origin + Vector2(sx * 2.0, sy * 2.0), 2.6, border_color)

	func _draw_diamond(center: Vector2, r: float, c: Color) -> void:
		var pts := PackedVector2Array([
			center + Vector2(0, -r), center + Vector2(r, 0),
			center + Vector2(0, r), center + Vector2(-r, 0),
		])
		draw_colored_polygon(pts, c)


## 漆器面板容器：PanelContainer 主体 + 自绘角饰（在引擎绘制 StyleBox 之后叠加）。
class DecorPanel extends PanelContainer:
	var border_color: Color = Color(0.69, 0.553, 0.341, 0.85)
	var show_inner_frame: bool = true
	var corner_inset: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 九宫格贴图在 UI 尺寸下需要线性过滤，避免 Nearest 放大产生块状纹理
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 40.0:
			return
		# HD 像素画风：角饰由九宫格像素框承担，跳过旧版曲线回纹叠加。
		if HdPixelHud.is_hd():
			return
		var bc: Color = border_color
		var bd: Color = Color(bc, bc.a * 0.42)
		var inset: float = 3.0 + corner_inset
		if show_inner_frame:
			draw_rect(Rect2(inset + 3.0, inset + 3.0, w - (inset + 3.0) * 2.0, h - (inset + 3.0) * 2.0), Color(bc, bc.a * 0.34), false, 1.0)
		# 四角回纹
		_draw_corner(Vector2(inset + 4.0, inset + 4.0), 1.0, 1.0, bc, bd)
		_draw_corner(Vector2(w - inset - 4.0, inset + 4.0), -1.0, 1.0, bc, bd)
		_draw_corner(Vector2(inset + 4.0, h - inset - 4.0), 1.0, -1.0, bc, bd)
		_draw_corner(Vector2(w - inset - 4.0, h - inset - 4.0), -1.0, -1.0, bc, bd)
		# 上下中点小菱形
		_draw_diamond(Vector2(w * 0.5, inset + 3.0), 4.5, Color(bc, bc.a * 0.9))
		_draw_diamond(Vector2(w * 0.5, h - inset - 3.0), 4.5, Color(bc, bc.a * 0.9))
		# 顶部漆面高光
		draw_rect(Rect2(16.0, inset + 1.0, w - 32.0, 1.0), Color(1.0, 0.96, 0.88, 0.09))

	func _draw_corner(origin: Vector2, sx: float, sy: float, bc: Color, bd: Color) -> void:
		var arm: float = 15.0
		draw_line(origin, Vector2(origin.x + sx * arm, origin.y), bc, 1.6)
		draw_line(origin, Vector2(origin.x, origin.y + sy * arm), bc, 1.6)
		var i0 := origin + Vector2(sx * 5.0, sy * 5.0)
		draw_line(i0, i0 + Vector2(sx * 8.0, 0.0), bd, 1.2)
		draw_line(i0, i0 + Vector2(0.0, sy * 8.0), bd, 1.2)
		draw_line(i0 + Vector2(sx * 8.0, 0.0), i0 + Vector2(sx * 8.0, sy * 5.0), bd, 1.2)
		draw_line(i0 + Vector2(0.0, sy * 8.0), i0 + Vector2(sx * 5.0, sy * 8.0), bd, 1.2)
		_draw_diamond(origin + Vector2(sx * 2.0, sy * 2.0), 2.4, bc)

	func _draw_diamond(center: Vector2, r: float, c: Color) -> void:
		var pts := PackedVector2Array([
			center + Vector2(0, -r), center + Vector2(r, 0),
			center + Vector2(0, r), center + Vector2(-r, 0),
		])
		draw_colored_polygon(pts, c)


## 精致分隔线：中间菱形 + 两侧渐细线；返回 Control（自绘）。
static func make_divider(width: int = 320, color: Color = Color(GOLD, 0.6), ornament: bool = true) -> Control:
	var line := OrnamentDivider.new()
	line.color = color
	line.show_ornament = ornament
	line.custom_minimum_size = Vector2(float(width), 12.0)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


class OrnamentDivider extends Control:
	var color: Color = Color(0.69, 0.553, 0.341, 0.6)
	var show_ornament: bool = true

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 12)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var cy: float = size.y * 0.5
		if not show_ornament:
			draw_line(Vector2(0.0, cy), Vector2(w, cy), Color(color, color.a * 0.45), 1.0)
			return
		var mid: float = w * 0.5
		var gap: float = 16.0
		var half: float = maxf(mid - gap, 1.0)
		# 两侧三段渐细线
		for seg in range(3):
			var t: float = float(seg) / 3.0
			var alpha: float = color.a * (0.25 + 0.6 * t)
			var x_out: float = half * (1.0 - t * 0.64)
			var x_in: float = half * (1.0 - (t + 1.0) * 0.64) if t < 0.64 else 0.0
			var c := Color(color.r, color.g, color.b, alpha)
			draw_line(Vector2(mid - gap - x_out, cy), Vector2(mid - gap - maxf(x_in, 0.0), cy), c, 1.0)
			draw_line(Vector2(mid + gap + maxf(x_in, 0.0), cy), Vector2(mid + gap + x_out, cy), c, 1.0)
		# 中央菱形 + 左右小点
		var r: float = 4.2
		var pts := PackedVector2Array([
			Vector2(mid, cy - r), Vector2(mid + r * 1.5, cy),
			Vector2(mid, cy + r), Vector2(mid - r * 1.5, cy),
		])
		draw_colored_polygon(pts, color)
		draw_circle(Vector2(mid - 14.0, cy), 1.6, Color(color, color.a * 0.85))
		draw_circle(Vector2(mid + 14.0, cy), 1.6, Color(color, color.a * 0.85))


# ============================================================ 控件工厂

## 正文 Label（默认楷体、月白）。
static func make_label(text: String, size: int = 20, color: Color = MOON) -> Label:
	return _make_label_with_font(text, size, color, font_body())


## 标题 Label：行楷 + 细描边 + 墨影。
static func make_title_label(text: String, size: int = 40, color: Color = MOON) -> Label:
	var l: Label = _make_label_with_font(text, size, color, font_title())
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_color_override("font_outline_color", Color(INK, 0.55))
	l.add_theme_constant_override("outline_size", 2)
	return l


static func _make_label_with_font(text: String, size: int, color: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", f)
	l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.32))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 给 Label 加墨色描边，提升在场景上的可读性（HUD 用）。
static func add_outline(l: Label, size: int = 5, color: Color = Color(0.04, 0.04, 0.04, 0.9)) -> void:
	if l == null:
		return
	l.add_theme_constant_override("outline_size", size)
	l.add_theme_color_override("font_outline_color", color)


## 按钮样式集：漆器墨底 + 细金线 + 悬停金描边 + 按下金底。
static func style_button(b: Button, font_size: int = 22, accent: bool = false, height: float = 46.0) -> void:
	if b == null:
		return
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if height > 0.0:
		b.custom_minimum_size = Vector2(b.custom_minimum_size.x, height)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_font_override("font", font_body())
	b.add_theme_color_override("font_color", GOLD_BRIGHT if accent else MOON)
	b.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_pressed_color", INK_DEEP)
	b.add_theme_color_override("font_focus_color", MOON)
	b.add_theme_color_override("font_disabled_color", Color(MIST, 0.42))
	b.add_theme_color_override("font_hover_pressed_color", INK_DEEP)
	b.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.55))
	b.add_theme_constant_override("outline_size", 1)
	var tex_n: Texture2D = texture_or_null(TEX_BTN_NORMAL)
	var tex_h: Texture2D = texture_or_null(TEX_BTN_HOVER)
	var tex_p: Texture2D = texture_or_null(TEX_BTN_PRESSED)
	if tex_n != null and tex_h != null and tex_p != null:
		b.add_theme_stylebox_override("normal", _nine_patch(TEX_BTN_NORMAL, 16, Color(INK, 0.88), Color(GOLD, 0.45), 2, 6, 18, 8))
		b.add_theme_stylebox_override("hover", _nine_patch(TEX_BTN_HOVER, 16, Color(0.17, 0.13, 0.10, 0.96), GOLD, 2, 6, 18, 8))
		b.add_theme_stylebox_override("pressed", _nine_patch(TEX_BTN_PRESSED, 16, Color(GOLD, 0.92), GOLD, 2, 6, 18, 8))
	else:
		var base_bg: Color = Color(0.20, 0.155, 0.10, 0.95) if accent else Color(0.095, 0.082, 0.078, 0.94)
		var sb_n := make_sb(base_bg, Color(GOLD, 0.78 if accent else 0.50), 2, 6, 18, 8)
		sb_n.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
		sb_n.shadow_size = 4
		sb_n.shadow_offset = Vector2(0, 2)
		sb_n.border_width_top = 3 if accent else 2
		b.add_theme_stylebox_override("normal", sb_n)
		var sb_h := make_sb(Color(0.19, 0.145, 0.10, 0.97), GOLD_BRIGHT, 2, 6, 18, 8)
		sb_h.shadow_color = Color(0.69, 0.553, 0.341, 0.25)
		sb_h.shadow_size = 7
		sb_h.shadow_offset = Vector2(0, 0)
		b.add_theme_stylebox_override("hover", sb_h)
		var sb_p := make_sb(Color(GOLD, 0.95), GOLD_BRIGHT, 2, 6, 18, 8)
		sb_p.shadow_color = Color(0.69, 0.553, 0.341, 0.35)
		sb_p.shadow_size = 5
		b.add_theme_stylebox_override("pressed", sb_p)
	b.add_theme_stylebox_override("disabled", make_sb(Color(INK, 0.52), Color(MIST, 0.20), 1, 6, 18, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## OptionButton 漆器/鎏金风格：本体按钮态与下拉 PopupMenu 一并套主题。
## 与 make_button 同一套墨底/金线/悬停金描边口径，避免下拉框残留 Godot 默认灰框。
static func style_option_button(ob: OptionButton) -> void:
	if ob == null:
		return
	ob.focus_mode = Control.FOCUS_NONE
	ob.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ob.add_theme_font_override("font", font_body())
	ob.add_theme_font_size_override("font_size", 20)
	ob.add_theme_color_override("font_color", GOLD_BRIGHT)
	ob.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	ob.add_theme_color_override("font_pressed_color", INK_DEEP)
	ob.add_theme_color_override("font_disabled_color", Color(MIST, 0.42))
	ob.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.55))
	ob.add_theme_constant_override("outline_size", 1)
	var sb_n := make_sb(Color(0.095, 0.082, 0.078, 0.94), Color(GOLD, 0.50), 2, 6, 18, 8)
	sb_n.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	sb_n.shadow_size = 4
	sb_n.shadow_offset = Vector2(0, 2)
	ob.add_theme_stylebox_override("normal", sb_n)
	ob.add_theme_stylebox_override("hover", make_sb(Color(0.19, 0.145, 0.10, 0.97), GOLD_BRIGHT, 2, 6, 18, 8))
	ob.add_theme_stylebox_override("pressed", make_sb(Color(GOLD, 0.95), GOLD_BRIGHT, 2, 6, 18, 8))
	ob.add_theme_stylebox_override("disabled", make_sb(Color(INK, 0.52), Color(MIST, 0.20), 1, 6, 18, 8))
	ob.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var popup: PopupMenu = ob.get_popup()
	if popup == null:
		return
	popup.add_theme_font_override("font", font_body())
	popup.add_theme_font_size_override("font_size", 20)
	popup.add_theme_color_override("font_color", MOON)
	popup.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	popup.add_theme_color_override("font_disabled_color", Color(MIST, 0.42))
	popup.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.55))
	popup.add_theme_constant_override("outline_size", 1)
	popup.add_theme_constant_override("item_separation", 4)
	popup.add_theme_stylebox_override("panel", make_sb(Color(0.060, 0.056, 0.052, 0.97), Color(GOLD, 0.86), 2, 8, 16, 12))
	popup.add_theme_stylebox_override("hover", make_sb(Color(0.19, 0.145, 0.10, 0.97), GOLD_BRIGHT, 1, 6, 16, 8))
	popup.add_theme_stylebox_override("separator", make_sb(Color(0.04, 0.04, 0.04, 0.60), Color(GOLD, 0.30), 1, 2, 8, 4))


static func make_button(text: String, font_size: int = 22) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, font_size, false, 46.0)
	return b


## 宽幅漆器按钮（主菜单/强调动作用）。
static func make_accent_button(text: String, font_size: int = 26) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, font_size, true, 58.0)
	return b


static func make_panel(bg: Color = Color(INK, 0.88), border: Color = Color(GOLD, 0.5), width: int = 2, radius: int = 8, margin_h: int = 16, margin_v: int = 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", make_sb(bg, border, width, radius, margin_h, margin_v))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## 精致漆器 PanelContainer：九宫格贴图（缺失回退 StyleBox）+ 自绘四角装饰。
static func make_decor_panel_container(bg: Color = Color(0.075, 0.07, 0.07, 0.94), border: Color = Color(GOLD, 0.82), margin_h: int = 22, margin_v: int = 16) -> PanelContainer:
	var p := DecorPanel.new()
	p.border_color = border
	p.show_inner_frame = true
	p.add_theme_stylebox_override("panel", make_decor_panel(bg, border, 10, margin_h, margin_v, true))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## 卡片容器（用于系统面板各页）：漆器底 + 细金/青/酒红边框，按语义分色。
static func make_card(parent: Node, border: Color = Color(GOLD, 0.35), bg: Color = Color(0.045, 0.043, 0.042, 0.72), margin_h: int = 20, margin_v: int = 14) -> VBoxContainer:
	var panel := PanelContainer.new()
	var sb := make_sb(bg, border, 1, 8, margin_h, margin_v)
	sb.border_width_left = 3
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if parent != null:
		parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	return v


## 播放按钮点击音（AudioManager 存在时）；无音频资源也安全。
static func play_click(node: Node) -> void:
	play_ui_sfx(node, "sfx_ui_button_press", -6.0)


## 按 manifest id 播放 UI 音效；AudioManager 缺失/缺文件静默返回。
static func play_ui_sfx(node: Node, id: String, volume_db: float = -6.0) -> void:
	if node == null or not node.is_inside_tree():
		return
	var am: Node = node.get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if am.has_method("play_sfx_id"):
		am.call("play_sfx_id", id, volume_db)
	elif am.has_method("play_sfx"):
		am.call("play_sfx", "res://assets/audio/sfx/ui_click.wav", volume_db)


## 通用：把目标控件字体设为指定字体。
static func apply_font(ctrl: Control, f: Font = null) -> void:
	if ctrl == null:
		return
	var use_font: Font = f if f != null else font_body()
	if use_font != null:
		ctrl.add_theme_font_override("font", use_font)
