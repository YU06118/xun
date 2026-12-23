class_name GameHud
extends CanvasLayer
## HUD（契约 4.4.1）：左上 HP/MP 条 + 等级；左下酒葫芦醉意条（5 档刻度）+ 档位名；
## 右侧任务追踪（卷轴纸底）；底部交互提示（键帽）/ 菸劇字幕；右上 Toast 队列；顶部报应倒计时。
## 屏幕边缘暗角 / 醉意晕影 / 报应红边脉动。全部代码构建，所有 Control 的 mouse_filter 均为 IGNORE。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const HdPixelHud := preload("res://scripts/ui/hd_pixel_hud.gd")
const TIER_TICKS: Array = [20.0, 40.0, 60.0, 85.0, 100.0]
const TIER_NAMES: Array = ["微醺", "半醉", "大醉", "醉生"]
const TIER_COLORS: Array = [Color("#C9A14A"), Color("#D98B55"), Color("#C9604A"), Color("#D8453C")]

signal toast_shown(text: String, duration: float)

var _built: bool = false
var _signals_connected: bool = false
var _root: Control
var _overlay: Vignette
var _level_label: Label
var _name_label: Label
var _area_label: Label
var _portrait: TextureRect = null
var _hp_bar: StatBar
var _hp_text: Label
var _mp_bar: StatBar
var _mp_text: Label
var _sanity_text: Label
var _intox_bar: IntoxBar
var _intox_tier_label: Label
var _intox_value_label: Label
var _armor_label: Label
## v1.14 格挡值条（5 格）与破防喘气提示
var _guard_label: Label
var _block_box: HBoxContainer
var _block_segments: Array = []
var _stamina_row: HBoxContainer = null
var _stamina_bar: StatBar = null
var _stamina_text: Label = null
var _stamina_warn: Label = null
var _stamina_out_timer: float = 0.0
var _stamina_flash: float = 0.0
var _stamina_warn_left: float = 0.0
var _stamina_last_value: float = 100.0
## v1.11 雅咪护盾计数（0–2，不占背包）
var _shield_label: Label
var _gourd: GourdIcon
var _revive_cells: ReviveCells
var _intox_panel: PanelContainer = null
var _quest_panel: PanelContainer
var _quest_title: Label
var _quest_meta: Label
var _quest_obj_box: VBoxContainer
var _quest_sep: Control
var _toast_box: VBoxContainer
var _bottom_box: VBoxContainer
var _hint_panel: PanelContainer
var _hint_label: Label
var _hint_keycap: Keycap
var _sys_panel: PanelContainer
var _sys_label: Label
var _sys_gourd: SysGourd
var _ret_label: Label
var _ret_panel: RetributionBadge
var _slot_box: HBoxContainer
var _slots: Array = []
## M4-5：技能栏（3 主动位 + 1 大招位）
var _skill_bar: HBoxContainer = null
var _skill_chips: Array = []
## E1/E2：客座状态行（无面戏 / 吞火戏）
var _guest_label: Label = null
var _drink_panel: PanelContainer = null
var _drink_label: Label
var _drink_bar: StatBar
var _sys_left: float = 0.0
var _clock: float = 0.0


# ============================================================ 内绘控件

## 比例条（HP / MP）：金属包边、刻度、高光、内阴影、滞后残影。
class StatBar extends Control:
	var value: float = 0.0
	var max_value: float = 1.0
	var fill_color: Color = Color.WHITE
	var fill_color_dark: Color = Color(0.3, 0.05, 0.06, 1.0)
	var back_color: Color = Color(0.05, 0.05, 0.05, 0.86)
	var border_color: Color = Color(0.69, 0.55, 0.34, 0.6)
	var segment_count: int = 10
	var lag_ratio: float = 0.0
	var show_lag: bool = true

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 20)

	func set_values(v: float, m: float) -> void:
		value = v
		max_value = maxf(m, 1.0)
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		var r: float = clampf(value / max_value, 0.0, 1.0)
		if show_lag and lag_ratio > r + 0.001:
			lag_ratio = maxf(r, lag_ratio - delta * 0.35)
			queue_redraw()
		elif lag_ratio < r or is_zero_approx(lag_ratio - r):
			lag_ratio = r

	func _draw() -> void:
		if HdPixelHud.is_hd():
			_draw_hd()
			return
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var r: float = 2.0
		# 外框槽底（深色，内阴影）
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.015, 0.016, 0.018, 0.96))
		draw_rect(Rect2(r, r, w - r * 2.0, h - r * 2.0), back_color)
		draw_rect(Rect2(r, r, w - r * 2.0, 3.0), Color(0.0, 0.0, 0.0, 0.45))
		var ratio: float = clampf(value / max_value, 0.0, 1.0)
		var inner_w: float = w - r * 2.0
		var inner_h: float = h - r * 2.0
		# 滞后残影（受伤时金白色一瞬拖尾）
		if show_lag and lag_ratio > ratio + 0.004:
			var lw: float = maxf(inner_w * clampf(lag_ratio, 0.0, 1.0), 1.0)
			draw_rect(Rect2(r + lw - 8.0 if lw > 8.0 else r, r, 8.0 if lw > 8.0 else lw, inner_h), Color(0.95, 0.82, 0.58, 0.55))
		if ratio > 0.0:
			var fw: float = maxf(inner_w * ratio, 1.5)
			var x0: float = r
			# 主填充
			draw_rect(Rect2(x0, r, fw, inner_h), fill_color)
			# 下半部压暗（营造圆柱光感）
			draw_rect(Rect2(x0, r + inner_h * 0.58, fw, inner_h * 0.42), Color(fill_color_dark.r, fill_color_dark.g, fill_color_dark.b, 0.62))
			# 顶部高光带 + 最亮细线
			draw_rect(Rect2(x0, r, fw, maxf(inner_h * 0.26, 1.0)), Color(1.0, 1.0, 1.0, 0.22))
			draw_rect(Rect2(x0, r + 1.0, fw, 1.0), Color(1.0, 0.96, 0.88, 0.42))
			# 底部反光
			draw_rect(Rect2(x0, r + inner_h - 2.0, fw, 1.0), Color(fill_color.lightened(0.35), 0.5))
			# 端头亮点（满格发光）
			draw_rect(Rect2(x0 + fw - 2.0, r, 2.0, inner_h), Color(1.0, 0.95, 0.82, 0.75))
			# 斜向流光纹理
			for i in range(1, int(fw / 26.0) + 1):
				var sx: float = x0 + float(i) * 26.0
				if sx < x0 + fw - 3.0:
					draw_line(Vector2(sx, r + 1.0), Vector2(sx - 5.0, r + inner_h - 1.0), Color(0.0, 0.0, 0.0, 0.10), 1.0)
		# 刻度（内嵌细线）
		if segment_count > 1:
			for i in range(1, segment_count):
				var tx: float = r + inner_w * float(i) / float(segment_count)
				draw_line(Vector2(tx, r), Vector2(tx, h - r), Color(0.0, 0.0, 0.0, 0.42), 1.2)
				draw_line(Vector2(tx + 1.0, r), Vector2(tx + 1.0, h - r), Color(1.0, 0.95, 0.86, 0.06), 1.0)
		# 金属包边：外暗线 + 内亮线 + 四角钉
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.0, 0.0, 0.0, 0.85), false, 1.0)
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), border_color, false, 1.6)
		draw_rect(Rect2(2.0, 2.0, w - 4.0, h - 4.0), Color(1.0, 0.93, 0.78, 0.16), false, 1.0)
		draw_rect(Rect2(1.5, 1.5, w - 3.0, 1.0), Color(1.0, 0.95, 0.84, 0.35))
		draw_circle(Vector2(5.0, 5.0), 1.6, Color(UiTheme.GOLD_BRIGHT, 0.85))
		draw_circle(Vector2(w - 5.0, 5.0), 1.6, Color(UiTheme.GOLD_BRIGHT, 0.85))
		draw_circle(Vector2(5.0, h - 5.0), 1.6, Color(UiTheme.GOLD_BRIGHT, 0.85))
		draw_circle(Vector2(w - 5.0, h - 5.0), 1.6, Color(UiTheme.GOLD_BRIGHT, 0.85))

	## HD 像素分支：像素条框 + 平铺填充条（按语义色着色），刻度与残影保留。
	func _draw_hd() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var frame := HdPixelHud.bar_frame_stylebox()
		if frame != null:
			draw_style_box(frame, Rect2(0.0, 0.0, w, h))
		var ratio: float = clampf(value / max_value, 0.0, 1.0)
		var inner := Rect2(5.0, 3.0, w - 10.0, h - 6.0)
		if show_lag and lag_ratio > ratio + 0.004:
			var lw: float = maxf(inner.size.x * clampf(lag_ratio, 0.0, 1.0), 1.0)
			draw_rect(Rect2(inner.position + Vector2(lw - 8.0 if lw > 8.0 else 0.0, 0.0), Vector2(8.0 if lw > 8.0 else lw, inner.size.y)), Color(0.95, 0.82, 0.58, 0.55))
		if ratio > 0.0:
			var fw: float = maxf(inner.size.x * ratio, 1.5)
			var fill_tex: Texture2D = HdPixelHud.bar_fill_texture()
			if fill_tex != null:
				draw_texture_rect(fill_tex, Rect2(inner.position, Vector2(fw, inner.size.y)), true, fill_color)
			else:
				draw_rect(Rect2(inner.position, Vector2(fw, inner.size.y)), fill_color)
			draw_rect(Rect2(inner.position + Vector2(0.0, inner.size.y - 3.0), Vector2(fw, 3.0)), Color(fill_color_dark.r, fill_color_dark.g, fill_color_dark.b, 0.62))
		if segment_count > 1:
			for i in range(1, segment_count):
				var tx: float = 5.0 + (w - 10.0) * float(i) / float(segment_count)
				draw_line(Vector2(tx, 3.0), Vector2(tx, h - 3.0), Color(0.0, 0.0, 0.0, 0.42), 1.0)


## 醉意条：5 档刻度 20 / 40 / 60 / 85 / 100；五段色带 + 游标 + 刻度数字；酒液随醉意由青转金再转酒红。
class IntoxBar extends Control:
	var value: float = 0.0
	var shown: float = 0.0
	var time: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 44)

	func _process(delta: float) -> void:
		time += delta
		if absf(shown - value) > 0.05:
			shown = lerpf(shown, value, clampf(delta * 8.0, 0.0, 1.0))
			queue_redraw()
		elif not is_equal_approx(shown, value):
			shown = value

	func _fill_color() -> Color:
		var t: float = clampf(value / 100.0, 0.0, 1.0)
		var low := Color("#5C7A80").lerp(Color("#C9A14A"), clampf(t * 2.2, 0.0, 1.0))
		return low.lerp(Color("#A8363A"), clampf((t - 0.5) * 2.1, 0.0, 1.0))

	func _draw() -> void:
		if HdPixelHud.is_hd():
			_draw_hd()
			return
		var w: float = maxf(size.x, 1.0)
		var bar_h: float = 24.0
		var r: float = 2.0
		var inner_w: float = w - r * 2.0
		# 槽底：墨漆 + 内阴影
		draw_rect(Rect2(0.0, 0.0, w, bar_h), Color(0.012, 0.013, 0.015, 0.96))
		draw_rect(Rect2(r, r, inner_w, bar_h - r * 2.0), Color(0.045, 0.05, 0.055, 0.92))
		draw_rect(Rect2(r, r, inner_w, 3.0), Color(0.0, 0.0, 0.0, 0.5))
		# 五档底色色带（极淡，标示档位）
		var bounds: Array = [0.0, 20.0, 40.0, 60.0, 85.0, 100.0]
		for i in range(5):
			var xa: float = r + inner_w * float(bounds[i]) / 100.0
			var xb: float = r + inner_w * float(bounds[i + 1]) / 100.0
			var tc: Color = TIER_COLORS[i] if i < TIER_COLORS.size() else UiTheme.GOLD
			draw_rect(Rect2(xa, r, xb - xa, bar_h - r * 2.0), Color(tc, 0.10 + 0.03 * float(i)))
		# 酒液填充
		var ratio: float = clampf(shown / 100.0, 0.0, 1.0)
		if ratio > 0.001:
			var fw: float = maxf(inner_w * ratio, 2.0)
			var fill := _fill_color()
			draw_rect(Rect2(r, r, fw, bar_h - r * 2.0), fill)
			# 下半压暗
			draw_rect(Rect2(r, r + (bar_h - r * 2.0) * 0.60, fw, (bar_h - r * 2.0) * 0.40), Color(fill.darkened(0.45), 0.65))
			# 顶部高光
			draw_rect(Rect2(r, r, fw, 4.0), Color(1.0, 1.0, 1.0, 0.20))
			draw_rect(Rect2(r, r + 1.0, fw, 1.0), Color(1.0, 0.96, 0.86, 0.42))
			# 酒面波动（游标左侧的小波峰）
			var wave_x: float = r + fw
			for k in range(3):
				var wy: float = r + 5.0 + float(k) * 4.5
				draw_circle(Vector2(wave_x - 5.0 - float(k) * 3.0, wy + sin(time * 2.4 + float(k)) * 0.8), 1.3, Color(1.0, 0.95, 0.82, 0.55))
			# 游标：细竖亮点 + 顶部小菱形
			draw_line(Vector2(wave_x - 1.0, r), Vector2(wave_x - 1.0, bar_h - r), Color(1.0, 0.95, 0.82, 0.9), 2.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(wave_x - 1.0, r - 4.0), Vector2(wave_x + 4.0, bar_h - 3.0),
				Vector2(wave_x - 1.0, bar_h), Vector2(wave_x - 6.0, bar_h - 3.0),
			]), Color(0.98, 0.88, 0.64, 0.95))
		# 档位刻度（带金钉与小三角）
		for tick_v in TIER_TICKS:
			var tv: float = float(tick_v)
			var tx: float = r + inner_w * tv / 100.0
			draw_line(Vector2(tx, r), Vector2(tx, bar_h - r), Color(0.91, 0.894, 0.847, 0.55), 1.5)
			draw_colored_polygon(PackedVector2Array([
				Vector2(tx, r + 1.0), Vector2(tx - 3.0, r + 5.0), Vector2(tx, r + 9.0), Vector2(tx + 3.0, r + 5.0),
			]), Color(0.90, 0.84, 0.70, 0.80))
		# 金属包边
		draw_rect(Rect2(0.0, 0.0, w, bar_h), Color(0.0, 0.0, 0.0, 0.85), false, 1.0)
		draw_rect(Rect2(1.0, 1.0, w - 2.0, bar_h - 2.0), Color(UiTheme.GOLD, 0.72), false, 1.6)
		draw_rect(Rect2(2.0, 2.0, w - 4.0, bar_h - 4.0), Color(1.0, 0.93, 0.78, 0.15), false, 1.0)
		draw_rect(Rect2(1.5, 1.5, w - 3.0, 1.0), Color(1.0, 0.96, 0.86, 0.35))
		draw_circle(Vector2(5.0, 5.0), 1.6, Color(UiTheme.GOLD_BRIGHT, 0.85))
		draw_circle(Vector2(w - 5.0, 5.0), 1.6, Color(UiTheme.GOLD_BRIGHT, 0.85))
		# 刻度数字（楷体）
		var f: Font = UiTheme.font_bold()
		if f != null:
			for tick_v in TIER_TICKS:
				var tv2: float = float(tick_v)
				var tx2: float = r + inner_w * tv2 / 100.0
				var label_text: String = str(int(tv2))
				var tw: float = f.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				var lx: float = clampf(tx2 - tw * 0.5, 0.0, w - tw)
				draw_string(f, Vector2(lx, bar_h + 16.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.68, 0.71, 0.70, 0.95))

	## HD 像素分支：像素条框 + 平铺酒液填充，档位刻度与数字保留。
	func _draw_hd() -> void:
		var w: float = maxf(size.x, 1.0)
		var bar_h: float = 24.0
		var r: float = 2.0
		var inner_w: float = w - r * 2.0
		var frame := HdPixelHud.bar_frame_stylebox()
		if frame != null:
			draw_style_box(frame, Rect2(0.0, 0.0, w, bar_h))
		var bounds: Array = [0.0, 20.0, 40.0, 60.0, 85.0, 100.0]
		for i in range(5):
			var xa: float = r + inner_w * float(bounds[i]) / 100.0
			var xb: float = r + inner_w * float(bounds[i + 1]) / 100.0
			var tc: Color = TIER_COLORS[i] if i < TIER_COLORS.size() else UiTheme.GOLD
			draw_rect(Rect2(xa, r, xb - xa, bar_h - r * 2.0), Color(tc, 0.10 + 0.03 * float(i)))
		var ratio: float = clampf(shown / 100.0, 0.0, 1.0)
		if ratio > 0.001:
			var fw: float = maxf(inner_w * ratio, 2.0)
			var fill := _fill_color()
			var fill_tex: Texture2D = HdPixelHud.bar_fill_texture()
			if fill_tex != null:
				draw_texture_rect(fill_tex, Rect2(r, r, fw, bar_h - r * 2.0), true, fill)
			else:
				draw_rect(Rect2(r, r, fw, bar_h - r * 2.0), fill)
		for tick_v in TIER_TICKS:
			var tv: float = float(tick_v)
			var tx: float = r + inner_w * tv / 100.0
			draw_line(Vector2(tx, r), Vector2(tx, bar_h - r), Color(0.91, 0.894, 0.847, 0.55), 1.0)
		var f: Font = UiTheme.font_bold()
		if f != null:
			for tick_v in TIER_TICKS:
				var tv2: float = float(tick_v)
				var tx2: float = r + inner_w * tv2 / 100.0
				var label_text: String = str(int(tv2))
				var tw: float = f.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				var lx: float = clampf(tx2 - tw * 0.5, 0.0, w - tw)
				draw_string(f, Vector2(lx, bar_h + 16.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.68, 0.71, 0.70, 0.95))


## 酒葫芦图标：葫芦内酒液随醉意上升，金线描边、红绳系腰、木塞、高光与晃动。
class GourdIcon extends Control:
	var fill_ratio: float = 0.0
	## 复苏度 ≥1：葫芦边缘渗酒渍（表 53 行 996）
	var stain: bool = false
	var time: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(58, 74)

	func _process(delta: float) -> void:
		if visible:
			time += delta
			queue_redraw()

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var cx: float = w * 0.5
		var r_big: float = w * 0.375
		var cy_big: float = h - r_big - 3.0
		var r_small: float = w * 0.255
		var cy_small: float = cy_big - r_big * 0.90 - r_small * 0.45
		var body := Color(0.10, 0.105, 0.10, 0.97)
		var body_hi := Color(0.30, 0.28, 0.22, 0.97)
		var gold := Color(0.76, 0.61, 0.38, 0.92)
		var gold_dim := Color(0.46, 0.36, 0.21, 0.9)
		# 投影
		draw_circle(Vector2(cx + 1.5, cy_big + 2.5), r_big * 1.02, Color(0.0, 0.0, 0.0, 0.45))
		# 葫芦身（带釉面渐层）
		for i in range(4):
			var t: float = float(i) / 3.0
			draw_circle(Vector2(cx, cy_big), r_big * (1.0 - t * 0.07), body.lerp(body_hi, t * 0.16))
		# 小肚
		draw_circle(Vector2(cx, cy_small), r_small, body)
		draw_circle(Vector2(cx - r_small * 0.18, cy_small - r_small * 0.18), r_small * 0.62, body.lerp(body_hi, 0.26))
		# 葫芦嘴（颈）
		draw_rect(Rect2(cx - w * 0.085, cy_small - r_small - h * 0.15, w * 0.17, h * 0.19), body)
		draw_rect(Rect2(cx - w * 0.085, cy_small - r_small - h * 0.15, w * 0.05, h * 0.19), body_hi)
		# 酒液（按比例填满大肚和小肚）
		var ratio: float = clampf(fill_ratio, 0.0, 1.0)
		if ratio > 0.02:
			var sway: float = sin(time * 1.6) * 1.2 * ratio
			# 小肚酒液
			if ratio > 0.62:
				var rr2: float = clampf((ratio - 0.62) / 0.38, 0.0, 1.0)
				draw_circle(Vector2(cx + sway * 0.5, cy_small + r_small * (1.0 - rr2) * 0.6), r_small * 0.72, Color(0.62, 0.22, 0.22, 0.85))
			# 大肚酒液：水平液面裁剪（用弧线）
			var liq_top: float = cy_big + r_big * (1.0 - ratio * 1.62)
			var liq_r: float = r_big * 0.78
			if ratio > 0.42:
				liq_top = cy_big - r_big * ((ratio - 0.42) / 0.58) * 0.55
			var pts := PackedVector2Array()
			var half_w: float = sqrt(maxf(liq_r * liq_r - 0.0, 1.0))
			pts.append(Vector2(cx - liq_r * 0.96 + sway, maxf(liq_top, cy_big - liq_r * 0.8)))
			pts.append(Vector2(cx + liq_r * 0.96 + sway, maxf(liq_top, cy_big - liq_r * 0.8)))
			for k in range(13):
				var a: float = float(k) / 12.0 * PI
				pts.append(Vector2(cx + cos(a) * liq_r + sway * 0.3, cy_big + sin(a) * liq_r))
			draw_colored_polygon(pts, Color(0.59, 0.19, 0.20, 0.88))
			# 液面高光弧
			var ly: float = maxf(liq_top, cy_big - liq_r * 0.8)
			draw_line(Vector2(cx - liq_r * 0.86 + sway, ly + 1.0), Vector2(cx + liq_r * 0.86 + sway, ly + 1.0), Color(0.95, 0.72, 0.56, 0.55), 1.8)
			draw_circle(Vector2(cx - liq_r * 0.34 + sway * 1.4, cy_big + r_big * 0.22), r_big * 0.20, Color(0.82, 0.40, 0.32, 0.30))
			# 气泡
			for i in range(3):
				var by: float = cy_big + r_big * 0.5 - fposmod(time * (6.0 + float(i) * 2.0) + float(i) * 9.0, r_big * 0.9)
				draw_circle(Vector2(cx + (float(i) - 1.0) * r_big * 0.32, by), 1.4, Color(0.95, 0.80, 0.62, 0.55))
		# 金线描边（双线）
		draw_arc(Vector2(cx, cy_big), r_big, 0.0, TAU, 40, gold, 2.4)
		draw_arc(Vector2(cx, cy_big), r_big - 3.0, 0.3, 2.2, 24, Color(gold, 0.28), 1.2)
		draw_arc(Vector2(cx, cy_small), r_small, 0.0, TAU, 30, gold, 2.2)
		# 腰绳（红绳 + 金结）
		var wy: float = cy_small + r_small * 0.82
		draw_line(Vector2(cx - r_small * 0.92, wy), Vector2(cx + r_small * 0.96, wy), Color(0.66, 0.16, 0.17, 0.96), 3.2)
		draw_line(Vector2(cx - r_small * 0.92, wy - 1.0), Vector2(cx + r_small * 0.96, wy - 1.0), Color(0.86, 0.36, 0.30, 0.55), 1.0)
		draw_circle(Vector2(cx + r_small * 0.55, wy), 2.6, Color(0.86, 0.68, 0.38, 0.95))
		draw_line(Vector2(cx + r_small * 0.60, wy + 2.0), Vector2(cx + r_small * 0.74, wy + 12.0), Color(0.66, 0.16, 0.17, 0.9), 2.0)
		# 釉面高光
		draw_arc(Vector2(cx - r_big * 0.26, cy_big - r_big * 0.24), r_big * 0.60, -2.5, -1.15, 12, Color(0.95, 0.93, 0.84, 0.36), 2.6)
		draw_circle(Vector2(cx - r_big * 0.46, cy_big - r_big * 0.40), r_big * 0.10, Color(1.0, 0.96, 0.86, 0.5))
		draw_arc(Vector2(cx - r_small * 0.28, cy_small - r_small * 0.26), r_small * 0.56, -2.4, -1.2, 10, Color(0.95, 0.93, 0.84, 0.30), 2.0)
		# 木塞 + 金环
		draw_rect(Rect2(cx - w * 0.115, cy_small - r_small - h * 0.20, w * 0.23, h * 0.085), Color(0.36, 0.25, 0.15, 0.98))
		draw_rect(Rect2(cx - w * 0.115, cy_small - r_small - h * 0.20, w * 0.23, h * 0.025), Color(0.60, 0.45, 0.28, 0.95))
		draw_rect(Rect2(cx - w * 0.13, cy_small - r_small - h * 0.155, w * 0.26, h * 0.03), gold_dim)
		# 满醉时顶部酒气
		if ratio > 0.80:
			var t_a: float = (ratio - 0.80) / 0.20
			for i in range(3):
				var ph: float = time * 1.3 + float(i) * 1.8
				var sx: float = cx + sin(ph) * 5.0
				var sy: float = cy_small - r_small - h * 0.22 - float(i) * 3.0
				draw_circle(Vector2(sx, sy - fposmod(time * 8.0 + float(i) * 6.0, 12.0)), 2.4 + float(i) * 0.4, Color(0.95, 0.80, 0.55, 0.20 * t_a))
		# 复苏度酒渍：暗红褐斑点压在葫芦两端外侧
		if stain:
			draw_circle(Vector2(cx - r_big * 0.74, cy_big + r_big * 0.10), r_big * 0.26, Color(0.38, 0.13, 0.10, 0.85))
			draw_circle(Vector2(cx + r_big * 0.74, cy_big - r_big * 0.10), r_big * 0.22, Color(0.38, 0.13, 0.10, 0.75))


## 复苏度三格（M3b）：酒葫芦右侧挂三格；入戏描金边，祟醒随葫芦抖动。
## 口径：§5.3 行 713、§8.3.3 表 53 行 994–998。
class ReviveCells extends Control:
	var revive: int = 0
	var revive_max: int = 3
	var in_role: bool = false
	var frenzy: bool = false
	var _time: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(120, 54)

	func _process(delta: float) -> void:
		_time += delta
		if frenzy:
			queue_redraw()

	func _draw() -> void:
		var font := get_theme_default_font()
		var cell_w := 30.0
		var cell_h := 30.0
		var gap := 8.0
		var jit := Vector2.ZERO
		if frenzy:
			jit = Vector2(sin(_time * 40.0), cos(_time * 34.0)) * 4.0
		for i in revive_max:
			var cell := Rect2(jit.x + i * (cell_w + gap), jit.y, cell_w, cell_h)
			var filled := i < revive
			var c: Color = Color(0.55, 0.13, 0.13) if filled else Color(0.15, 0.14, 0.17)
			if frenzy:
				c = Color(0.72, 0.10, 0.10)
			draw_rect(cell, c, true)
			var border: Color = UiTheme.GOLD if in_role else Color(0.40, 0.36, 0.42)
			draw_rect(cell, border, false, 3.0 if in_role else 1.6)
		# 标签放在三格下方，避免与右侧醉意标题横向叠压
		draw_string(font, Vector2(jit.x, jit.y + cell_h + 20.0), "复苏",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.60, 0.56, 0.55))


## 菸劇字幕左侧小葫芦图标（剪影 + 金线 + 酒气）。
class SysGourd extends Control:
	var time: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(30, 38)

	func _process(delta: float) -> void:
		if visible:
			time += delta
			queue_redraw()

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var cx: float = w * 0.5
		var r_big: float = w * 0.36
		var cy_big: float = h - r_big - 3.0
		var r_small: float = w * 0.25
		var cy_small: float = cy_big - r_big * 0.95 - r_small * 0.35
		var gold := Color(0.78, 0.63, 0.40, 0.95)
		draw_circle(Vector2(cx, cy_big), r_big, Color(0.09, 0.09, 0.085, 0.98))
		draw_circle(Vector2(cx, cy_small), r_small, Color(0.12, 0.11, 0.10, 0.98))
		draw_rect(Rect2(cx - 2.5, cy_small - r_small - 7.0, 5.0, 8.0), Color(0.12, 0.11, 0.10, 0.98))
		draw_circle(Vector2(cx, cy_big + r_big * 0.2), r_big * 0.55, Color(0.55, 0.18, 0.19, 0.85))
		draw_arc(Vector2(cx, cy_big), r_big, 0.0, TAU, 24, gold, 1.8)
		draw_arc(Vector2(cx, cy_small), r_small, 0.0, TAU, 18, gold, 1.6)
		draw_line(Vector2(cx - r_small * 0.9, cy_small + r_small * 0.8), Vector2(cx + r_small * 0.9, cy_small + r_small * 0.8), Color(0.66, 0.16, 0.17, 0.95), 2.0)
		# 酒气
		for i in range(2):
			var ph: float = time * 1.2 + float(i) * 1.6
			var py: float = cy_small - r_small - 10.0 - fposmod(time * 5.0 + float(i) * 4.0, 8.0)
			draw_circle(Vector2(cx + sin(ph) * 3.0, py), 1.8, Color(0.92, 0.80, 0.58, 0.35))


## 键帽小徽标：画一个金边框的「F」键。
class Keycap extends Control:
	var key_text: String = "F"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(30, 30)

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var s: float = minf(w, h)
		var o := Vector2((w - s) * 0.5, (h - s) * 0.5)
		draw_rect(Rect2(o.x, o.y + 2.0, s, s), Color(0.0, 0.0, 0.0, 0.55))
		draw_rect(Rect2(o.x, o.y, s, s), Color(0.16, 0.14, 0.12, 0.98))
		draw_rect(Rect2(o.x + 1.0, o.y + 1.0, s - 2.0, s * 0.42), Color(1.0, 0.93, 0.80, 0.10))
		draw_rect(Rect2(o.x + 0.5, o.y + 0.5, s - 1.0, s - 1.0), Color(UiTheme.GOLD_BRIGHT, 0.92), false, 1.6)
		draw_rect(Rect2(o.x + 3.0, o.y + 3.0, s - 6.0, s - 6.0), Color(UiTheme.GOLD, 0.28), false, 1.0)
		var f: Font = UiTheme.font_bold()
		if f != null:
			var fs: int = int(s * 0.54)
			var tw: float = f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var asc: float = f.get_ascent(fs)
			draw_string(f, Vector2(o.x + (s - tw) * 0.5, o.y + s * 0.5 + asc * 0.5 - 1.5), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.86, 0.66, 0.98))


## 朱砂报应徽标：倒计时文字下方的红印底/脉冲边（自绘）。
## 快捷栏酒槽（1–4）：键帽编号、酒名、数量徽章；空槽/耗尽压灰；冷却中叠暗幕与剩余秒数。
class WineSlot extends Control:
	var key_text: String = "1"
	var wine_id: String = ""
	var wine_name: String = ""
	var count: int = 0
	var cooldown: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(100, 58)
		clip_contents = true

	func setup(p_key: String, p_wine_id: String, p_name: String, p_count: int, p_cd: float) -> void:
		key_text = p_key
		wine_id = p_wine_id
		wine_name = p_name
		count = p_count
		cooldown = maxf(0.0, p_cd)
		queue_redraw()

	func _draw() -> void:
		if HdPixelHud.is_hd():
			_draw_hd()
			return
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var empty: bool = wine_id == "" or count <= 0
		var cooling: bool = cooldown > 0.0
		# 槽底
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.015, 0.016, 0.018, 0.96))
		draw_rect(Rect2(2.0, 2.0, w - 4.0, h - 4.0), Color(0.055, 0.052, 0.048, 0.95))
		var border: Color = Color(UiTheme.GOLD, 0.70)
		if empty:
			border = Color(0.34, 0.33, 0.31, 0.55)
		elif cooling:
			border = Color(0.42, 0.36, 0.26, 0.70)
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), border, false, 1.6)
		var f: Font = UiTheme.font_bold()
		# 键帽编号（左上小方）
		var key_size: float = 18.0
		draw_rect(Rect2(4.0, 4.0, key_size, key_size), Color(0.12, 0.11, 0.10, 0.98))
		draw_rect(Rect2(4.0, 4.0, key_size, key_size), border, false, 1.2)
		if f != null:
			var kt: float = f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(f, Vector2(4.0 + (key_size - kt) * 0.5, 17.5), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.93, 0.84, 0.64, 0.98))
		# 酒名（单行截断，不压键帽）
		var label: String = wine_name if not empty else "空"
		if label.length() > 4:
			label = label.substr(0, 4) + "…"
		var name_color: Color = Color(0.86, 0.80, 0.68, 0.95)
		if empty:
			name_color = Color(0.50, 0.49, 0.46, 0.85)
		if f != null:
			draw_string(f, Vector2(28.0, 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, w - 50.0, 14, name_color)
		# 数量徽章（右上）
		var count_text: String = "×%d" % count if count > 0 else "—"
		if f != null:
			var cw: float = f.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(f, Vector2(w - cw - 6.0, 18.0), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, name_color)
		# 底部行：冷却剩余秒数（压在键帽下方，不叠酒名）
		if cooling:
			if f != null:
				var cd_text: String = "冷却 %.1fs" % cooldown
				draw_string(f, Vector2(28.0, 42.0), cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.80, 0.72, 0.55, 0.95))
		elif empty:
			if f != null:
				draw_string(f, Vector2(28.0, 42.0), "无酒", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.46, 0.45, 0.42, 0.8))

	## HD 像素分支：槽位九宫格 + 淡底酒坛图标，键帽/酒名/数量/冷却文案不动。
	func _draw_hd() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var empty: bool = wine_id == "" or count <= 0
		var cooling: bool = cooldown > 0.0
		var slot := HdPixelHud.slot_stylebox(not empty and not cooling)
		if slot != null:
			draw_style_box(slot, Rect2(0.0, 0.0, w, h))
		var icon: Texture2D = HdPixelHud.icon_texture("wine")
		if icon != null:
			draw_texture_rect(icon, Rect2((w - 64.0) * 0.5, (h - 64.0) * 0.5, 64.0, 64.0), false, Color(1, 1, 1, 0.22))
		var f: Font = UiTheme.font_bold()
		var border: Color = Color(UiTheme.GOLD, 0.70)
		if empty:
			border = Color(0.34, 0.33, 0.31, 0.55)
		elif cooling:
			border = Color(0.42, 0.36, 0.26, 0.70)
		var key_size: float = 18.0
		draw_rect(Rect2(4.0, 4.0, key_size, key_size), Color(0.12, 0.11, 0.10, 0.98))
		draw_rect(Rect2(4.0, 4.0, key_size, key_size), border, false, 1.2)
		if f != null:
			var kt: float = f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(f, Vector2(4.0 + (key_size - kt) * 0.5, 17.5), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.93, 0.84, 0.64, 0.98))
		var label: String = wine_name if not empty else "空"
		if label.length() > 4:
			label = label.substr(0, 4) + "…"
		var name_color: Color = Color(0.86, 0.80, 0.68, 0.95)
		if empty:
			name_color = Color(0.50, 0.49, 0.46, 0.85)
		if f != null:
			draw_string(f, Vector2(28.0, 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, w - 50.0, 14, name_color)
		var count_text: String = "×%d" % count if count > 0 else "—"
		if f != null:
			var cw: float = f.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(f, Vector2(w - cw - 6.0, 18.0), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, name_color)
		if cooling:
			if f != null:
				var cd_text: String = "冷却 %.1fs" % cooldown
				draw_string(f, Vector2(28.0, 42.0), cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.80, 0.72, 0.55, 0.95))
		elif empty:
			if f != null:
				draw_string(f, Vector2(28.0, 42.0), "无酒", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.46, 0.45, 0.42, 0.8))


## M4-5：技能筹码（主动/大招）。键帽 + 技能名 + 等级灵力副行；冷却压暗幕秒数；大招显示酒引。
class SkillChip extends Control:
	var key_text: String = "Q"
	var skill_id: String = ""
	var skill_name: String = ""
	var level: int = 0
	var mp_cost: int = 0
	var cooldown: float = 0.0
	var guide_remaining: float = 0.0
	var is_ready: bool = false
	var locked: bool = false
	var is_ult: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(104, 58)
		clip_contents = true

	func setup(p_key: String, p_id: String, p_name: String, p_level: int, p_mp: int,
			p_cd: float, p_guide: float, p_ready: bool, p_locked: bool, p_ult: bool) -> void:
		key_text = p_key
		skill_id = p_id
		skill_name = p_name
		level = p_level
		mp_cost = p_mp
		cooldown = maxf(0.0, p_cd)
		guide_remaining = maxf(0.0, p_guide)
		is_ready = p_ready
		locked = p_locked
		is_ult = p_ult
		queue_redraw()

	func _draw() -> void:
		if HdPixelHud.is_hd():
			_draw_hd()
			return
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var empty: bool = skill_id == ""
		var cooling: bool = cooldown > 0.0
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.015, 0.016, 0.018, 0.96))
		draw_rect(Rect2(2.0, 2.0, w - 4.0, h - 4.0), Color(0.055, 0.052, 0.048, 0.95))
		var border: Color = Color(UiTheme.GOLD, 0.70)
		if empty or locked:
			border = Color(0.34, 0.33, 0.31, 0.55)
		elif cooling:
			border = Color(0.42, 0.36, 0.26, 0.70)
		elif is_ult and is_ready:
			border = Color(UiTheme.WINE_BRIGHT, 0.9)
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), border, false, 1.6)
		var f: Font = UiTheme.font_bold()
		# 键帽
		var key_size: float = 18.0
		draw_rect(Rect2(4.0, 4.0, key_size, key_size), Color(0.12, 0.11, 0.10, 0.98))
		draw_rect(Rect2(4.0, 4.0, key_size, key_size), border, false, 1.2)
		if f != null:
			var kt: float = f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(f, Vector2(4.0 + (key_size - kt) * 0.5, 17.5), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.93, 0.84, 0.64, 0.98))
		# 技能名
		var label: String = skill_name if not empty else ("未解锁" if locked else "空")
		if label.length() > 4:
			label = label.substr(0, 4) + "…"
		var name_color: Color = Color(0.86, 0.80, 0.68, 0.95)
		if empty or locked:
			name_color = Color(0.50, 0.49, 0.46, 0.85)
		if f != null:
			draw_string(f, Vector2(28.0, 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, w - 50.0, 14, name_color)
		# 副行：等级/灵力，或大招酒引状态
		var sub: String = ""
		var sub_color: Color = Color(0.62, 0.60, 0.55, 0.9)
		if not empty:
			if is_ult:
				if guide_remaining > 0.0:
					sub = "酒引 %.1fs" % guide_remaining
					sub_color = Color(0.72, 0.86, 0.62, 0.95)
				else:
					sub = "需先饮酒"
					sub_color = Color(0.80, 0.60, 0.50, 0.95)
			else:
				sub = "Lv.%d · 灵 %d" % [level, mp_cost]
		if f != null and sub != "":
			draw_string(f, Vector2(28.0, 42.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, sub_color)
		# 冷却暗幕 + 秒数
		if cooling:
			draw_rect(Rect2(2.0, 2.0, w - 4.0, h - 4.0), Color(0.02, 0.02, 0.02, 0.62))
			if f != null:
				var cd_text: String = "%.1f" % cooldown
				var cw: float = f.get_string_size(cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
				draw_string(f, Vector2((w - cw) * 0.5, h * 0.62), cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.92, 0.82, 0.6, 0.98))

	## HD 像素分支：槽位九宫格 + 淡底技能图标，键帽/名称/副行/冷却暗幕不动。
	func _draw_hd() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		var empty: bool = skill_id == ""
		var cooling: bool = cooldown > 0.0
		var selected: bool = (not empty) and (not locked) and (not cooling) and (is_ult and is_ready)
		var slot := HdPixelHud.slot_stylebox(selected)
		if slot != null:
			draw_style_box(slot, Rect2(0.0, 0.0, w, h))
		var icon: Texture2D = HdPixelHud.icon_texture("skill")
		if icon != null:
			draw_texture_rect(icon, Rect2((w - 64.0) * 0.5, (h - 64.0) * 0.5, 64.0, 64.0), false, Color(1, 1, 1, 0.22))
		var f: Font = UiTheme.font_bold()
		var border: Color = Color(UiTheme.GOLD, 0.70)
		if empty or locked:
			border = Color(0.34, 0.33, 0.31, 0.55)
		elif cooling:
			border = Color(0.42, 0.36, 0.26, 0.70)
		elif is_ult and is_ready:
			border = Color(UiTheme.WINE_BRIGHT, 0.9)
		var key_size: float = 18.0
		draw_rect(Rect2(4.0, 4.0, key_size, key_size), Color(0.12, 0.11, 0.10, 0.98))
		draw_rect(Rect2(4.0, 4.0, key_size, key_size), border, false, 1.2)
		if f != null:
			var kt: float = f.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(f, Vector2(4.0 + (key_size - kt) * 0.5, 17.5), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.93, 0.84, 0.64, 0.98))
		var label: String = skill_name if not empty else ("未解锁" if locked else "空")
		if label.length() > 4:
			label = label.substr(0, 4) + "…"
		var name_color: Color = Color(0.86, 0.80, 0.68, 0.95)
		if empty or locked:
			name_color = Color(0.50, 0.49, 0.46, 0.85)
		if f != null:
			draw_string(f, Vector2(28.0, 18.0), label, HORIZONTAL_ALIGNMENT_LEFT, w - 50.0, 14, name_color)
		var sub: String = ""
		var sub_color: Color = Color(0.62, 0.60, 0.55, 0.9)
		if not empty:
			if is_ult:
				if guide_remaining > 0.0:
					sub = "酒引 %.1fs" % guide_remaining
					sub_color = Color(0.72, 0.86, 0.62, 0.95)
				else:
					sub = "需先饮酒"
					sub_color = Color(0.80, 0.60, 0.50, 0.95)
			else:
				sub = "Lv.%d · 灵 %d" % [level, mp_cost]
		if f != null and sub != "":
			draw_string(f, Vector2(28.0, 42.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, sub_color)
		if cooling:
			draw_rect(Rect2(2.0, 2.0, w - 4.0, h - 4.0), Color(0.02, 0.02, 0.02, 0.62))
			if f != null:
				var cd_text: String = "%.1f" % cooldown
				var cw: float = f.get_string_size(cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
				draw_string(f, Vector2((w - cw) * 0.5, h * 0.62), cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.92, 0.82, 0.6, 0.98))


## persistent=true 为已爆发的失魂持续态：石板灰蓝边框，弱脉动，无倒计时。
class RetributionBadge extends Control:
	var time: float = 0.0
	var persistent: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if visible:
			time += delta
			queue_redraw()

	func _draw() -> void:
		var w: float = maxf(size.x, 1.0)
		var h: float = maxf(size.y, 1.0)
		if w < 20.0 or h < 10.0:
			return
		var pulse: float = 0.5 + 0.5 * sin(time * 4.2)
		if persistent:
			# 失魂持续态：冷灰蓝底，弱脉动石板边
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.07, 0.08, 0.10, 0.78 + 0.06 * pulse))
			draw_rect(Rect2(0.0, 0.0, w, h * 0.45), Color(0.20, 0.24, 0.28, 0.16))
			var edge := Color(0.55, 0.60, 0.66, 0.50 + 0.25 * pulse)
			draw_rect(Rect2(0.0, 0.0, w, 2.0), edge)
			draw_rect(Rect2(0.0, h - 2.0, w, 2.0), edge)
			draw_rect(Rect2(0.0, 0.0, 3.0, h), Color(edge, 0.75))
			draw_rect(Rect2(w - 3.0, 0.0, 3.0, h), Color(edge, 0.75))
			draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), Color(0.62, 0.68, 0.74, 0.30 + 0.22 * pulse), false, 1.2)
			for side in [0, 1]:
				var ox: float = 8.0 if side == 0 else w - 26.0
				var oy: float = h * 0.5 - 9.0
				draw_rect(Rect2(ox, oy, 18.0, 18.0), Color(0.30, 0.34, 0.38, 0.85))
				draw_rect(Rect2(ox + 2.5, oy + 2.5, 13.0, 13.0), Color(0.82, 0.86, 0.90, 0.55), false, 1.4)
				draw_rect(Rect2(ox + 6.5, oy + 6.5, 5.0, 5.0), Color(0.86, 0.90, 0.94, 0.65))
			for i in range(5):
				var t: float = float(i) / 5.0
				draw_rect(Rect2(26.0 + t * 16.0, 0.0, 4.0, h), Color(0.40, 0.46, 0.52, 0.09 * (1.0 - t) * (0.6 + 0.4 * pulse)))
				draw_rect(Rect2(w - 26.0 - t * 16.0 - 4.0, 0.0, 4.0, h), Color(0.40, 0.46, 0.52, 0.09 * (1.0 - t) * (0.6 + 0.4 * pulse)))
			return
		# 未爆发暗记：朱砂红印
		# 墨底渐隐胶囊
		draw_rect(Rect2(0.0, 0.0, w, h), Color(0.09, 0.025, 0.025, 0.72 + 0.08 * pulse))
		draw_rect(Rect2(0.0, 0.0, w, h * 0.45), Color(0.30, 0.06, 0.06, 0.18))
		# 上下红边脉动
		var edge := Color(0.86, 0.28, 0.22, 0.55 + 0.40 * pulse)
		draw_rect(Rect2(0.0, 0.0, w, 2.0), edge)
		draw_rect(Rect2(0.0, h - 2.0, w, 2.0), edge)
		draw_rect(Rect2(0.0, 0.0, 3.0, h), Color(edge, 0.8))
		draw_rect(Rect2(w - 3.0, 0.0, 3.0, h), Color(edge, 0.8))
		draw_rect(Rect2(1.0, 1.0, w - 2.0, h - 2.0), Color(0.95, 0.55, 0.42, 0.35 + 0.3 * pulse), false, 1.2)
		# 左右朱砂印角（小方块回纹）
		for side in [0, 1]:
			var ox: float = 8.0 if side == 0 else w - 26.0
			var oy: float = h * 0.5 - 9.0
			draw_rect(Rect2(ox, oy, 18.0, 18.0), Color(0.75, 0.20, 0.16, 0.85))
			draw_rect(Rect2(ox + 2.5, oy + 2.5, 13.0, 13.0), Color(0.96, 0.90, 0.80, 0.55), false, 1.4)
			draw_rect(Rect2(ox + 6.5, oy + 6.5, 5.0, 5.0), Color(0.96, 0.90, 0.80, 0.65))
		# 两侧向内的红晕
		for i in range(5):
			var t: float = float(i) / 5.0
			draw_rect(Rect2(26.0 + t * 16.0, 0.0, 4.0, h), Color(0.70, 0.15, 0.14, 0.10 * (1.0 - t) * (0.6 + 0.4 * pulse)))
			draw_rect(Rect2(w - 26.0 - t * 16.0 - 4.0, 0.0, 4.0, h), Color(0.70, 0.15, 0.14, 0.10 * (1.0 - t) * (0.6 + 0.4 * pulse)))


## 屏幕边缘效果：常驻暗角 + 醉意酒色晕影/泛色 + 报应暗记红边脉动。
class Vignette extends Control:
	var time: float = 0.0
	var intoxication: float = 0.0
	var retribution: bool = false
	## 复苏度（格）：≥2 时屏幕边缘水痕加深（表 53 行 997）
	var revive_water: int = 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _edge(c: Color, depth_ratio: float, steps: int) -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 2.0 or h <= 2.0:
			return
		var depth: float = minf(w, h) * depth_ratio
		var band: float = depth / float(steps)
		for i in range(steps):
			var t: float = float(i) / float(steps)
			var a: float = c.a * (1.0 - t) * (1.0 - t)
			draw_rect(Rect2(i * band, i * band, w - 2.0 * i * band, h - 2.0 * i * band), Color(c.r, c.g, c.b, a), false, band + 1.0)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 2.0 or h <= 2.0:
			return
		# 常驻暗角（双层，外层更宽柔）
		_edge(Color(0.0, 0.0, 0.0, 0.44), 0.21, 14)
		_edge(Color(0.0, 0.0, 0.0, 0.26), 0.10, 10)
		# 顶部与底部轻微墨晕（画面压边）
		for i in range(5):
			var t: float = float(i) / 5.0
			draw_rect(Rect2(0.0, 0.0, w, h * 0.035 * (1.0 - t)), Color(0.0, 0.0, 0.0, 0.06 * (1.0 - t)))
			draw_rect(Rect2(0.0, h - h * 0.05 * (1.0 - t), w, h * 0.05 * (1.0 - t)), Color(0.0, 0.0, 0.0, 0.07 * (1.0 - t)))
		# 醉意高时酒色晕影（半醉及以上）
		if intoxication >= 40.0:
			var ratio: float = clampf((intoxication - 40.0) / 60.0, 0.0, 1.0)
			_edge(Color(0.545, 0.184, 0.196, 0.11 + 0.19 * ratio), 0.13 + 0.10 * ratio, 14)
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.42, 0.20, 0.12, 0.03 + 0.045 * ratio))
			# 醉意波纹（缓慢脉动的酒色外圈）
			var pulse: float = 0.5 + 0.5 * sin(time * 1.1)
			_edge(Color(0.62, 0.24, 0.20, 0.05 + 0.10 * ratio * pulse), 0.07 + 0.05 * ratio, 8)
		# 报应暗记：红边脉动
		if retribution:
			var pulse2: float = 0.5 + 0.5 * sin(time * 4.0)
			_edge(Color(0.62, 0.12, 0.14, 0.20 + 0.22 * pulse2), 0.12, 16)
			_edge(Color(0.85, 0.22, 0.18, 0.10 + 0.14 * pulse2), 0.06, 10)
			draw_rect(Rect2(0.0, 0.0, w, h), Color(0.55, 0.10, 0.12, 0.035 + 0.035 * pulse2))
		# 复苏度 2 格：屏幕边缘水痕加深（半透青蓝，比酒渍范围更大、更深）
		if revive_water >= 2:
			var water := Color(0.18, 0.34, 0.42, 0.32)
			var edge := 42.0
			draw_rect(Rect2(0, 0, w, edge), water, true)
			draw_rect(Rect2(0, h - edge, w, edge), water, true)
			draw_rect(Rect2(0, 0, edge, h), water, true)
			draw_rect(Rect2(w - edge, 0, edge, h), water, true)


# ============================================================ 生命周期

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	_connect_signals()
	refresh()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_root = Control.new()
	_root.name = "HudRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_overlay = Vignette.new()
	_overlay.name = "Vignette"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_overlay)

	_build_status_panel()
	_build_intox_panel()
	_build_quest_panel()
	_build_toast_box()
	_build_bottom_box()
	_build_ret_label()
	_build_skill_bar()

	# 整个 HUD 不拦截鼠标
	_ignore_mouse_recursive(_root)


func _ignore_mouse_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse_recursive(child)


func _build_status_panel() -> void:
	var panel: PanelContainer = UiTheme.make_decor_panel_container(Color(0.058, 0.055, 0.052, 0.80), Color(UiTheme.GOLD, 0.72), 16, 12)
	HdPixelHud.apply_panel(panel, HdPixelHud.panel_stylebox())
	panel.name = "StatusPanel"
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = 22.0
	panel.offset_top = 18.0
	panel.offset_right = 466.0
	panel.offset_bottom = 18.0
	_root.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	panel.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	# P1 成图 2.2：主角平静头像（仅 HD 像素画风且贴图存在时显示；无头像槽位时不占位）
	if HdPixelHud.is_hd():
		# 情绪由现有血量/醉意/战斗状态在 refresh() 内选择；映射表见 HdPixelHud.PORTRAIT_EMOTIONS。
		var portrait_tex := HdPixelHud.portrait_texture("calm")
		if portrait_tex != null:
			_portrait = TextureRect.new()
			_portrait.name = "HeroPortrait"
			_portrait.texture = portrait_tex
			_portrait.custom_minimum_size = Vector2(56, 56)
			_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top.add_child(_portrait)
	# 等级徽章（金底墨字）
	var lv_chip := PanelContainer.new()
	lv_chip.add_theme_stylebox_override("panel", UiTheme.make_sb(Color(0.72, 0.58, 0.36, 0.92), Color(UiTheme.GOLD_BRIGHT, 0.9), 1, 4, 10, 1))
	# HD 像素画风下保留原金底墨字等级徽章：换成像素槽位底会让墨色字不可读
	lv_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(lv_chip)
	_level_label = UiTheme.make_label("Lv.1", 22, UiTheme.INK_DEEP)
	_level_label.add_theme_font_override("font", UiTheme.font_bold())
	_level_label.add_theme_color_override("font_shadow_color", Color(1.0, 0.95, 0.85, 0.22))
	_level_label.add_theme_constant_override("shadow_offset_x", 0)
	_level_label.add_theme_constant_override("shadow_offset_y", 1)
	lv_chip.add_child(_level_label)
	_name_label = UiTheme.make_title_label("—", 28, UiTheme.MOON)
	_name_label.add_theme_constant_override("outline_size", 3)
	_name_label.add_theme_color_override("font_outline_color", Color(UiTheme.INK, 0.75))
	_name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_name_label)
	var sp0 := Control.new()
	sp0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp0)
	# 右上角小回纹
	var crest := CrestMark.new()
	crest.custom_minimum_size = Vector2(22, 22)
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(crest)

	# M5：区域 + 探索度行
	var area_row := HBoxContainer.new()
	area_row.add_theme_constant_override("separation", 8)
	v.add_child(area_row)
	var area_tag := UiTheme.make_label(DataTables.t("ui.hud.area", "区域"), 16, Color("#B9C6B8"))
	area_tag.custom_minimum_size = Vector2(40, 0)
	area_row.add_child(area_tag)
	_area_label = UiTheme.make_label("—", 17, UiTheme.MOON)
	area_row.add_child(_area_label)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	v.add_child(hp_row)
	var hp_tag := UiTheme.make_label("气血", 17, Color("#E0B6A6"))
	hp_tag.custom_minimum_size = Vector2(40, 0)
	hp_tag.add_theme_font_override("font", UiTheme.font_bold())
	UiTheme.add_outline(hp_tag, 4)
	hp_row.add_child(hp_tag)
	_hp_bar = StatBar.new()
	_hp_bar.fill_color = Color("#9E3438")
	_hp_bar.fill_color_dark = Color("#4A1418")
	_hp_bar.border_color = Color(0.78, 0.62, 0.38, 0.85)
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp_bar.custom_minimum_size = Vector2(0, 20)
	hp_row.add_child(_hp_bar)
	_hp_text = UiTheme.make_label("0 / 0", 17, UiTheme.MOON)
	_hp_text.add_theme_font_override("font", UiTheme.font_bold())
	_hp_text.custom_minimum_size = Vector2(112, 0)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.add_outline(_hp_text, 4)
	hp_row.add_child(_hp_text)

	var mp_row := HBoxContainer.new()
	mp_row.add_theme_constant_override("separation", 8)
	v.add_child(mp_row)
	var mp_tag := UiTheme.make_label("灵力", 17, Color("#A8C8CE"))
	mp_tag.custom_minimum_size = Vector2(40, 0)
	mp_tag.add_theme_font_override("font", UiTheme.font_bold())
	UiTheme.add_outline(mp_tag, 4)
	mp_row.add_child(mp_tag)
	_mp_bar = StatBar.new()
	_mp_bar.fill_color = Color("#3F6F7C")
	_mp_bar.fill_color_dark = Color("#1B3A44")
	_mp_bar.border_color = Color(0.60, 0.74, 0.78, 0.85)
	_mp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mp_bar.custom_minimum_size = Vector2(0, 20)
	mp_row.add_child(_mp_bar)
	_mp_text = UiTheme.make_label("0 / 0", 17, UiTheme.MOON)
	_mp_text.add_theme_font_override("font", UiTheme.font_bold())
	_mp_text.custom_minimum_size = Vector2(112, 0)
	_mp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.add_outline(_mp_text, 4)
	mp_row.add_child(_mp_text)

	var sanity_row := HBoxContainer.new()
	sanity_row.add_theme_constant_override("separation", 8)
	v.add_child(sanity_row)
	var sanity_tag := UiTheme.make_label(DataTables.t("hud.sanity", "清明"), 17, Color("#C9B8D8"))
	sanity_tag.custom_minimum_size = Vector2(40, 0)
	sanity_tag.add_theme_font_override("font", UiTheme.font_bold())
	UiTheme.add_outline(sanity_tag, 4)
	sanity_row.add_child(sanity_tag)
	_sanity_text = UiTheme.make_label("0 / 0", 17, UiTheme.MOON)
	_sanity_text.add_theme_font_override("font", UiTheme.font_bold())
	_sanity_text.custom_minimum_size = Vector2(112, 0)
	_sanity_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.add_outline(_sanity_text, 4)
	sanity_row.add_child(_sanity_text)

	# v1.14 格挡值条（5 格）+ 破防喘气状态提示
	var block_row := HBoxContainer.new()
	block_row.add_theme_constant_override("separation", 8)
	v.add_child(block_row)
	var block_tag := UiTheme.make_label(DataTables.t("hud.block_gauge", "格挡"), 17, Color("#B9C6B8"))
	block_tag.custom_minimum_size = Vector2(40, 0)
	block_tag.add_theme_font_override("font", UiTheme.font_bold())
	UiTheme.add_outline(block_tag, 4)
	block_row.add_child(block_tag)
	_block_box = HBoxContainer.new()
	_block_box.add_theme_constant_override("separation", 3)
	block_row.add_child(_block_box)
	_block_segments.clear()
	for i in 5:
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(14.0, 16.0)
		_block_box.add_child(seg)
		_block_segments.append(seg)
	_guard_label = UiTheme.make_label("", 16, Color("#E8834A"))
	_guard_label.add_theme_font_override("font", UiTheme.font_bold())
	UiTheme.add_outline(_guard_label, 4)
	block_row.add_child(_guard_label)

	var stamina_row := HBoxContainer.new()
	stamina_row.add_theme_constant_override("separation", 8)
	v.add_child(stamina_row)
	var stamina_tag := UiTheme.make_label(DataTables.t("hud.stamina", "体力"), 15, Color("#9FD8CE"))
	stamina_tag.custom_minimum_size = Vector2(40, 0)
	stamina_tag.add_theme_font_override("font", UiTheme.font_bold())
	UiTheme.add_outline(stamina_tag, 4)
	stamina_row.add_child(stamina_tag)
	_stamina_bar = StatBar.new()
	_stamina_bar.fill_color = Color("#7FC9BC")
	_stamina_bar.fill_color_dark = Color("#2C4F4A")
	_stamina_bar.border_color = Color(0.62, 0.82, 0.78, 0.8)
	_stamina_bar.segment_count = 5
	_stamina_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stamina_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stamina_bar.custom_minimum_size = Vector2(0, 10)
	stamina_row.add_child(_stamina_bar)
	_stamina_text = UiTheme.make_label("", 15, UiTheme.MOON)
	_stamina_text.add_theme_font_override("font", UiTheme.font_bold())
	_stamina_text.custom_minimum_size = Vector2(112, 0)
	_stamina_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.add_outline(_stamina_text, 4)
	stamina_row.add_child(_stamina_text)
	_stamina_warn = UiTheme.make_label(DataTables.t("hud.stamina_deny", "体力不足"), 15, Color("#E8A24A"))
	_stamina_warn.add_theme_font_override("font", UiTheme.font_bold())
	UiTheme.add_outline(_stamina_warn, 4)
	_stamina_warn.visible = false
	_stamina_warn.custom_minimum_size = Vector2(48, 0)
	v.add_child(_stamina_warn)
	_stamina_row = stamina_row


## 状态面板右上角的小回纹徽记。
class CrestMark extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s: float = minf(size.x, size.y)
		if s < 8.0:
			return
		var c := Color(UiTheme.GOLD, 0.72)
		var o: Vector2 = (size - Vector2(s, s)) * 0.5
		draw_rect(Rect2(o.x, o.y, s, s), Color(c, 0.28), false, 1.4)
		draw_rect(Rect2(o.x + 4.0, o.y + 4.0, s - 8.0, s - 8.0), c, false, 1.4)
		draw_rect(Rect2(o.x + s * 0.5 - 2.5, o.y + s * 0.5 - 2.5, 5.0, 5.0), c)


func _build_intox_panel() -> void:
	var panel: PanelContainer = UiTheme.make_decor_panel_container(Color(0.058, 0.055, 0.052, 0.80), Color(UiTheme.GOLD, 0.72), 14, 10)
	HdPixelHud.apply_panel(panel, HdPixelHud.panel_stylebox())
	panel.name = "IntoxPanel"
	_intox_panel = panel
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 22.0
	panel.offset_right = 466.0
	panel.offset_top = -134.0
	panel.offset_bottom = -20.0
	_root.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	panel.add_child(outer)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	outer.add_child(row)

	_gourd = GourdIcon.new()
	_gourd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_gourd)

	_revive_cells = ReviveCells.new()
	_revive_cells.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_revive_cells)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(v)

	var head := HBoxContainer.new()
	v.add_child(head)
	_intox_tier_label = UiTheme.make_title_label("醉意 · 清醒", 24, UiTheme.MOON)
	_intox_tier_label.add_theme_constant_override("outline_size", 3)
	_intox_tier_label.add_theme_color_override("font_outline_color", Color(UiTheme.INK, 0.8))
	head.add_child(_intox_tier_label)
	# 霸体轻量提示（M3-3）：跨入大醉档的 3 秒内显示
	_armor_label = UiTheme.make_label("霸体", 18, Color("#E8C87A"))
	_armor_label.add_theme_font_override("font", UiTheme.font_bold())
	UiTheme.add_outline(_armor_label, 4)
	_armor_label.visible = false
	head.add_child(_armor_label)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_intox_value_label = UiTheme.make_label("0 / 100", 18, UiTheme.MIST)
	_intox_value_label.add_theme_font_override("font", UiTheme.font_bold())
	_intox_value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.add_outline(_intox_value_label, 4)
	head.add_child(_intox_value_label)

	_intox_bar = IntoxBar.new()
	_intox_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_intox_bar)

	_shield_label = UiTheme.make_label("", 16, Color("#7FC8D8"))
	_shield_label.add_theme_font_override("font", UiTheme.font_bold())
	UiTheme.add_outline(_shield_label, 4)
	v.add_child(_shield_label)

	# 快捷栏 1–4 酒槽（计划书 §5.3）
	_slot_box = HBoxContainer.new()
	_slot_box.add_theme_constant_override("separation", 6)
	outer.add_child(_slot_box)
	_slots.clear()
	for i in range(4):
		var slot := WineSlot.new()
		_slot_box.add_child(slot)
		_slots.append(slot)


func _build_quest_panel() -> void:
	_quest_panel = UiTheme.make_decor_panel_container(Color(0.060, 0.056, 0.050, 0.82), Color(UiTheme.GOLD, 0.70), 18, 14)
	HdPixelHud.apply_panel(_quest_panel, HdPixelHud.panel_stylebox())
	_quest_panel.name = "QuestPanel"
	_quest_panel.anchor_left = 1.0
	_quest_panel.anchor_right = 1.0
	_quest_panel.anchor_top = 0.0
	_quest_panel.anchor_bottom = 0.0
	_quest_panel.offset_left = -420.0
	_quest_panel.offset_right = -22.0
	_quest_panel.offset_top = 18.0
	_quest_panel.offset_bottom = 18.0
	_root.add_child(_quest_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	_quest_panel.add_child(v)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	v.add_child(header_row)
	var seal := SealTiny.new()
	seal.custom_minimum_size = Vector2(24, 24)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(seal)
	var header := UiTheme.make_title_label("任务追踪", 22, UiTheme.GOLD_BRIGHT)
	header.add_theme_constant_override("outline_size", 3)
	header.add_theme_color_override("font_outline_color", Color(UiTheme.INK, 0.7))
	header_row.add_child(header)
	var sp_h := Control.new()
	sp_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(sp_h)
	_quest_meta = UiTheme.make_label("", 15, Color(UiTheme.GOLD, 0.85))
	_quest_meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(_quest_meta)

	_quest_sep = UiTheme.make_divider(0, Color(UiTheme.GOLD, 0.55), true)
	_quest_sep.custom_minimum_size = Vector2(0, 10)
	v.add_child(_quest_sep)

	_quest_title = UiTheme.make_title_label("", 25, UiTheme.MOON)
	_quest_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_title.add_theme_constant_override("outline_size", 3)
	_quest_title.add_theme_color_override("font_outline_color", Color(UiTheme.INK, 0.75))
	v.add_child(_quest_title)

	_quest_obj_box = VBoxContainer.new()
	_quest_obj_box.add_theme_constant_override("separation", 3)
	v.add_child(_quest_obj_box)


## 任务追踪小朱砂印。
class SealTiny extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s: float = minf(size.x, size.y)
		if s < 8.0:
			return
		var o: Vector2 = (size - Vector2(s, s)) * 0.5
		draw_rect(Rect2(o.x, o.y, s, s), Color(0.72, 0.20, 0.17, 0.95))
		draw_rect(Rect2(o.x + 3.0, o.y + 3.0, s - 6.0, s - 6.0), Color(0.96, 0.90, 0.80, 0.62), false, 1.3)
		draw_rect(Rect2(o.x + s * 0.36, o.y + s * 0.36, s * 0.28, s * 0.28), Color(0.96, 0.90, 0.80, 0.72))


func _build_toast_box() -> void:
	_toast_box = VBoxContainer.new()
	_toast_box.name = "ToastBox"
	_toast_box.anchor_left = 1.0
	_toast_box.anchor_right = 1.0
	_toast_box.anchor_top = 0.0
	_toast_box.anchor_bottom = 0.0
	_toast_box.offset_left = -444.0
	_toast_box.offset_right = -22.0
	_toast_box.offset_top = 410.0
	_toast_box.offset_bottom = 410.0
	_toast_box.add_theme_constant_override("separation", 8)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toast_box)


func _build_bottom_box() -> void:
	_bottom_box = VBoxContainer.new()
	_bottom_box.name = "BottomBox"
	_bottom_box.anchor_left = 0.5
	_bottom_box.anchor_right = 0.5
	_bottom_box.anchor_top = 1.0
	_bottom_box.anchor_bottom = 1.0
	_bottom_box.offset_left = -540.0
	_bottom_box.offset_right = 540.0
	_bottom_box.offset_top = -250.0
	_bottom_box.offset_bottom = -24.0
	_bottom_box.alignment = BoxContainer.ALIGNMENT_END
	_bottom_box.add_theme_constant_override("separation", 10)
	_bottom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bottom_box)

	# 菸劇字幕条（左侧小葫芦 + 楷体）
	_sys_panel = PanelContainer.new()
	_sys_panel.name = "SystemLinePanel"
	_sys_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sys_panel.add_theme_stylebox_override("panel", UiTheme.make_sb(Color(0.05, 0.047, 0.043, 0.86), Color(UiTheme.GOLD, 0.62), 1, 6, 14, 8))
	HdPixelHud.apply_panel(_sys_panel, HdPixelHud.panel_stylebox())
	_sys_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bottom_box.add_child(_sys_panel)
	var sys_row := HBoxContainer.new()
	sys_row.add_theme_constant_override("separation", 10)
	sys_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sys_panel.add_child(sys_row)
	_sys_gourd = SysGourd.new()
	_sys_gourd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sys_row.add_child(_sys_gourd)
	_sys_label = UiTheme.make_label("", 23, UiTheme.MOON)
	_sys_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_sys_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sys_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.add_outline(_sys_label, 3, Color(0.03, 0.03, 0.03, 0.8))
	sys_row.add_child(_sys_label)
	var sys_tail := OrnamentTail.new()
	sys_tail.custom_minimum_size = Vector2(16, 16)
	sys_tail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sys_row.add_child(sys_tail)
	_sys_panel.visible = false

	# 交互提示（宣纸底 + 键帽 + 楷体）
	_hint_panel = PanelContainer.new()
	_hint_panel.name = "HintPanel"
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint_sb := UiTheme.make_sb(Color(0.055, 0.052, 0.046, 0.86), Color(UiTheme.GOLD, 0.55), 1, 6, 16, 8)
	hint_sb.border_width_top = 1
	hint_sb.border_width_bottom = 1
	hint_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	hint_sb.shadow_size = 8
	hint_sb.shadow_offset = Vector2(0, 3)
	_hint_panel.add_theme_stylebox_override("panel", hint_sb)
	HdPixelHud.apply_panel(_hint_panel, HdPixelHud.panel_stylebox())
	_hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bottom_box.add_child(_hint_panel)
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 10)
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_child(hint_row)
	_hint_keycap = Keycap.new()
	_hint_keycap.key_text = "F"
	_hint_keycap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_row.add_child(_hint_keycap)
	_hint_label = UiTheme.make_label("", 22, UiTheme.MOON)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.add_outline(_hint_label, 3, Color(0.03, 0.03, 0.03, 0.8))
	hint_row.add_child(_hint_label)
	_hint_panel.visible = false


## M4-5：技能栏构建（3 主动 Q/E/R + 1 大招 X），筹码一次性创建，每帧只刷新数据。
func _build_skill_bar() -> void:
	_skill_bar = HBoxContainer.new()
	_skill_bar.name = "SkillBar"
	_skill_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_skill_bar.offset_left = -280.0
	_skill_bar.offset_right = 280.0
	_skill_bar.offset_top = -156.0
	_skill_bar.offset_bottom = -108.0
	_skill_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_skill_bar.add_theme_constant_override("separation", 10)
	_skill_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_skill_bar)
	var keys: Array = ["Q", "E", "R"]
	for i in 3:
		var chip := SkillChip.new()
		chip.key_text = str(keys[i])
		_skill_bar.add_child(chip)
		_skill_chips.append(chip)
	var ult := SkillChip.new()
	ult.key_text = "X"
	ult.is_ult = true
	_skill_bar.add_child(ult)
	_skill_chips.append(ult)
	# E1/E2 客座状态行：随职业显示当前脸/戏谱格数、临时位、火粮/烬谱/返还次数
	_guest_label = UiTheme.make_label("", 13, Color("#D9C9A8"))
	_guest_label.name = "GuestStatusLabel"
	_guest_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_guest_label.offset_left = -320.0
	_guest_label.offset_right = 320.0
	_guest_label.offset_top = -196.0
	_guest_label.offset_bottom = -162.0
	_guest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guest_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_guest_label)


## 刷新技能栏数据；技能系统缺失时整条隐藏。
func _refresh_skill_bar() -> void:
	if _skill_bar == null:
		return
	var ss: Variant = GameState.get("skill_system")
	if ss == null:
		_skill_bar.visible = false
		return
	_skill_bar.visible = true
	for i in 3:
		var chip: SkillChip = _skill_chips[i]
		var sid: String = str(ss.call("slot_id", i))
		if sid == "":
			chip.setup(str(["Q", "E", "R"][i]), "", "", 0, 0, 0.0, 0.0, false, true, false)
			continue
		var row: Dictionary = ss.call("row", sid)
		var cd: float = float(ss.call("remaining_cooldown", sid))
		var ready: bool = bool(ss.call("can_cast", sid).get("ok", false))
		chip.setup(str(["Q", "E", "R"][i]), sid, str(row.get("name", sid)), int(ss.call("level_of", sid)),
			int(ss.call("mp_cost", sid)), cd, 0.0, ready, false, false)
	var ult: SkillChip = _skill_chips[3]
	var usid: String = str(ss.call("current_ultimate"))
	if usid == "":
		ult.setup("X", "", "", 0, 0, 0.0, 0.0, false, true, true)
		return
	var urow: Dictionary = ss.call("row", usid)
	var ucd: float = float(ss.call("remaining_cooldown", usid))
	var guide: float = float(ss.call("guide_remaining", usid))
	var uready: bool = bool(ss.call("can_cast", usid).get("ok", false))
	ult.setup("X", usid, str(urow.get("name", usid)), int(ss.call("level_of", usid)),
		int(ss.call("mp_cost", usid)), ucd, guide, uready, false, true)


## E1/E2 客座状态行：按当前职业显示戏谱/烬谱格数、临时位与火粮/返还次数。
func _refresh_guest() -> void:
	if _guest_label == null:
		return
	var parts: Array = []
	var fs: Variant = GameState.get("face_system")
	var fr: Variant = GameState.get("fire_system")
	# 压祟句本场可用/已用状态位（Boss 战一次；换场/重开由 reset_battle_marks 清掉）
	var gm := get_node_or_null("/root/GhostManager")
	if gm != null:
		var pl_name: String = DataTables.t("hud.press_line", "压祟句")
		var pl_state: String = "本场已用" if bool(gm.call("press_line_used_current")) else "可用"
		parts.append("%s：%s" % [pl_name, pl_state])
	if fs != null and bool(fs.call("is_unlocked")):
		var entries: int = fs.call("spectrum_entries").size()
		var loadout: Array = fs.call("temp_loadout")
		var used := 0
		for k in loadout:
			if str(k) != "":
				used += 1
		var name: String = DataTables.t("hud.guest.face", "无面戏")
		parts.append("%s：剩 %d 次 · 戏谱 %d 格 · 临时位 %d/3" % [
			name, int(fs.changes_left), entries, used])
	if fr != null and bool(fr.call("is_unlocked")):
		var entries: int = fr.call("spectrum_entries").size()
		var name: String = DataTables.t("hud.guest.fire", "吞火戏")
		parts.append("%s：火粮 %d/%d · 烬谱 %d 格 · 返还 %d" % [
			name, int(fr.grains), int(fr.grain_cap()), entries, int(fr.huilu_refunds_left)])
	_guest_label.text = " ｜ ".join(parts)
	_guest_label.visible = not parts.is_empty()


## 字幕条右侧收尾装饰（小菱形 + 短线）。
class OrnamentTail extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s: float = minf(size.x, size.y)
		if s < 6.0:
			return
		var c := Color(UiTheme.GOLD, 0.75)
		var cy: float = size.y * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(2.0, cy - 4.0), Vector2(7.0, cy), Vector2(2.0, cy + 4.0), Vector2(-3.0, cy)]), c)
		draw_line(Vector2(9.0, cy), Vector2(size.x, cy), Color(c, 0.45), 1.2)


func _build_ret_label() -> void:
	_ret_label = UiTheme.make_label("", 22, Color("#F0B4A2"))
	_ret_label.name = "RetributionLabel"
	_ret_label.add_theme_font_override("font", UiTheme.font_bold())
	_ret_label.anchor_left = 0.5
	_ret_label.anchor_right = 0.5
	_ret_label.anchor_top = 0.0
	_ret_label.anchor_bottom = 0.0
	_ret_label.offset_left = -400.0
	_ret_label.offset_right = 400.0
	_ret_label.offset_top = 18.0
	_ret_label.offset_bottom = 54.0
	_ret_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ret_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ret_label.add_theme_color_override("font_shadow_color", Color(0.25, 0.0, 0.0, 0.8))
	_ret_label.add_theme_constant_override("shadow_offset_x", 0)
	_ret_label.add_theme_constant_override("shadow_offset_y", 2)
	UiTheme.add_outline(_ret_label, 5, Color(0.16, 0.02, 0.02, 0.92))
	_ret_panel = RetributionBadge.new()
	_ret_panel.name = "RetributionBadge"
	_ret_panel.anchor_left = 0.5
	_ret_panel.anchor_right = 0.5
	_ret_panel.anchor_top = 0.0
	_ret_panel.anchor_bottom = 0.0
	_ret_panel.offset_left = -430.0
	_ret_panel.offset_right = 430.0
	_ret_panel.offset_top = 16.0
	_ret_panel.offset_bottom = 58.0
	_ret_panel.visible = false
	_root.add_child(_ret_panel)
	_root.add_child(_ret_label)
	_ret_label.visible = false


# ============================================================ 对外方法

## 右上角 Toast（排队，最多同时 5 条）：墨色底 + 金线 + 淡入淡出。
func show_toast(text: String, duration: float = 2.5) -> void:
	_ensure_built()
	if text.strip_edges() == "" or not is_inside_tree():
		return
	while _toast_box.get_child_count() >= 5:
		var oldest: Node = _toast_box.get_child(0)
		_toast_box.remove_child(oldest)
		oldest.queue_free()
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.make_sb(Color(0.052, 0.050, 0.046, 0.92), Color(UiTheme.GOLD, 0.68), 1, 6, 16, 9)
	sb.border_width_left = 3
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", sb)
	HdPixelHud.apply_panel(panel, HdPixelHud.panel_stylebox())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var mark := ToastMark.new()
	mark.custom_minimum_size = Vector2(8, 8)
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(mark)
	var lbl := UiTheme.make_label(text, 20, UiTheme.MOON)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.custom_minimum_size = Vector2(340, 0)
	row.add_child(lbl)
	panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	panel.position.x = 18.0
	_toast_box.add_child(panel)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)
	tw.tween_property(panel, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_interval(maxf(duration, 0.2))
	tw.tween_property(panel, "modulate:a", 0.0, 0.35)
	tw.tween_callback(panel.queue_free)


## Toast 左侧酒红小菱形标记。
class ToastMark extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	func _draw() -> void:
		var c := Color(UiTheme.WINE_BRIGHT, 0.95)
		var s: float = minf(size.x, size.y)
		if s < 4.0:
			return
		var cy: float = size.y * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, cy - 3.5), Vector2(3.5, cy), Vector2(0.0, cy + 3.5), Vector2(-3.5, cy)]), c)
		draw_circle(Vector2(0.0, cy), 1.2, Color(1.0, 0.85, 0.75, 0.9))


## 底部交互提示；空串 = 隐藏。
func set_interact_hint(text: String) -> void:
	_ensure_built()
	_hint_label.text = text
	var show_it: bool = text.strip_edges() != ""
	_hint_panel.visible = show_it
	# 若提示不是「按 F」类，也可显示 F 键帽（默认按键为 F）；含其它键名时同步键帽文字
	var key_text: String = "F"
	if text.contains("空格"):
		key_text = "空格"
	elif text.contains("左键"):
		key_text = "左键"
	_hint_keycap.key_text = key_text
	_hint_keycap.queue_redraw()


## 对话/暂停/面板等全屏 UI 打开时隐藏左下醉意条，避免被半透明底栏压住透出（VQ-02/VQ-11）。
func set_intox_visible(shown: bool) -> void:
	_ensure_built()
	if _intox_panel != null and is_instance_valid(_intox_panel):
		_intox_panel.visible = shown


func is_intox_visible() -> bool:
	if _intox_panel == null or not is_instance_valid(_intox_panel):
		return true
	return _intox_panel.visible


## 整块 HUD 压暗/恢复（暂停时用）。
func set_dimmed(dimmed: bool) -> void:
	_ensure_built()
	if _root != null:
		_root.modulate = Color(1.0, 1.0, 1.0, 0.25) if dimmed else Color.WHITE


## 菸劇字幕条（底部居中，定时自动消失）。
func show_system_line(text: String, duration: float = 3.0) -> void:
	_ensure_built()
	_sys_label.text = "菸劇　" + text
	_sys_panel.visible = true
	_sys_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tw := create_tween()
	tw.tween_property(_sys_panel, "modulate:a", 1.0, 0.18)
	_sys_left = maxf(duration, 0.2)


## 主动刷新全部 HUD 数值（信号连接时也会自动调用）。
func refresh() -> void:
	_ensure_built()
	var gs := get_node_or_null("/root/GameState")
	var level: int = 1
	var max_hp: float = 0.0
	var hp: float = 0.0
	var max_mp: float = 0.0
	var mp: float = 0.0
	var intox: float = 0.0
	var tier_name: String = "清醒"
	var tier_id: String = "sober"
	if gs != null:
		level = int(gs.level)
		max_hp = float(gs.max_hp)
		hp = float(gs.hp)
		max_mp = float(gs.max_mp)
		mp = float(gs.mp)
		intox = float(gs.intox)
		var tier: int = int(gs.intox_tier())
		var ids: Array = ["sober", "tipsy", "half", "drunk", "comatose"]
		var names: Array = ["清醒", "微醺", "半醉", "大醉", "醉生"]
		tier_id = str(ids[clampi(tier, 0, ids.size() - 1)])
		tier_name = str(names[clampi(tier, 0, names.size() - 1)])
	# 左上：等级 / 名字 / HP / MP
	_level_label.text = "Lv.%d" % level
	_name_label.text = "逐火者"
	# M5：区域名 + 探索度档位
	var area_name := "—"
	var explore_text := ""
	var dt := get_node_or_null("/root/DataTables")
	if gs != null and dt != null:
		var aid: String = gs.current_area_id()
		var row: Dictionary = dt.get_row("areas", aid, "area_id")
		if not row.is_empty():
			area_name = str(row.get("name", aid))
			var visited: Array = gs.explore_visited(aid)
			var total: int = dt.to_int(row.get("explore_points", 8), 8)
			var tier := _explore_tier(visited.size(), total)
			var tier_names: Array = [
				dt.t("ui.explore.tier.0", "未到访"),
				dt.t("ui.explore.tier.1", "粗探"),
				dt.t("ui.explore.tier.2", "深访"),
				dt.t("ui.explore.tier.3", "尽览"),
			]
			explore_text = "%s %d/%d" % [str(tier_names[tier]), visited.size(), total]
	_area_label.text = "%s · %s" % [area_name, explore_text]
	_hp_bar.set_values(hp, max_hp)
	_hp_text.text = "%d / %d" % [int(round(hp)), int(round(max_hp))]
	_refresh_portrait(hp, max_hp, intox, bool(gs.in_battle) if gs != null else false)
	_mp_bar.set_values(mp, max_mp)
	_mp_text.text = "%d / %d" % [int(round(mp)), int(round(max_mp))]
	if _sanity_text != null:
		var sanity: float = float(gs.sanity) if gs != null else 100.0
		var sanity_max_v: float = float(gs.sanity_max()) if gs != null else 100.0
		_sanity_text.text = "%d / %d" % [int(round(sanity)), int(round(sanity_max_v))]
		_sanity_text.add_theme_color_override("font_color", Color("#F07060") if sanity < 20.0 else UiTheme.MOON)
	# 左下：醉意
	_intox_bar.value = intox
	_intox_bar.queue_redraw()
	_intox_tier_label.text = "醉意 · %s" % tier_name
	_intox_value_label.text = "%d / 100" % int(round(intox))
	_gourd.fill_ratio = clampf(intox / 100.0, 0.0, 1.0)
	_gourd.queue_redraw()
	var tier_color := UiTheme.MOON
	match tier_id:
		"tipsy":
			tier_color = Color("#E2CE94")
		"half":
			tier_color = Color("#E2AA6E")
		"drunk":
			tier_color = Color("#E08A66")
		"comatose":
			tier_color = Color("#F07060")
	_intox_tier_label.add_theme_color_override("font_color", tier_color)
	# 任务追踪
	_refresh_quest()
	# 快捷栏酒槽
	_refresh_slots()
	# M4-5 技能栏
	_refresh_skill_bar()
	# E1/E2 客座状态行
	_refresh_guest()
	# 边缘效果
	_overlay.intoxication = intox


## 按现有血量/醉意/战斗状态刷新主角头像情绪；不新增 GameState 字段，不接战斗内部态。
func _refresh_portrait(hp: float, max_hp: float, intox: float, in_battle: bool) -> void:
	if _portrait == null:
		return
	var emotion: String = HdPixelHud.portrait_emotion(hp, max_hp, intox, in_battle)
	var tex: Texture2D = HdPixelHud.portrait_texture(emotion)
	if tex != null:
		_portrait.texture = tex


func _explore_tier(n: int, total: int) -> int:
	return GameState.explore_tier(n, total)


func _refresh_quest() -> void:
	if _quest_obj_box == null:
		return
	for child in _quest_obj_box.get_children():
		_quest_obj_box.remove_child(child)
		child.queue_free()
	var qm := get_node_or_null("/root/QuestManager")
	var active: Array = []
	if qm != null:
		active = qm.call("get_active")
	# CH1-14：主线优先追踪；其余支线折叠一行计数，不再只取 active[0]。
	var mains: Array = []
	var sides: Array = []
	for q in active:
		var qtype: String = qm.call("quest_type", str(q.get("id", ""))) if qm != null else ""
		if qtype == "main":
			mains.append(q)
		else:
			sides.append(q)
	var quest: Dictionary = {}
	if not mains.is_empty():
		quest = mains[0]
	elif not sides.is_empty():
		quest = sides[0]
		sides = sides.slice(1)
	if quest.is_empty():
		_quest_title.text = "（暂无追踪任务）"
		_quest_title.add_theme_color_override("font_color", UiTheme.MIST)
		_quest_meta.text = ""
		_quest_sep.visible = false
		return
	_quest_sep.visible = true
	_quest_title.add_theme_color_override("font_color", UiTheme.MOON)
	_quest_title.text = str(quest.get("title", "未命名任务"))
	var chapter: int = _to_int(quest.get("chapter", 1), 1)
	var type_id: String = qm.call("quest_type", str(quest.get("id", ""))) if qm != null else ""
	var steps: Array = quest.get("steps_list", [])
	var total: int = steps.size()
	var step: int = _to_int(quest.get("step", 0), 0)
	# step 为已完成步数（同时是当前步 0 基索引）；进度按已完成步数 / 总步数算百分比。
	var pct: int = 0 if total == 0 else int(round(100.0 * float(mini(step, total)) / float(total)))
	_quest_meta.text = "第%d章 · %s · %d%%" % [chapter, _quest_type_name(type_id), pct]
	for i in range(total):
		var text: String = str(steps[i])
		if text == "":
			continue
		var done: bool = i < step
		var mark: String = "✓" if done else "·"
		var line: String = "%s %s" % [mark, text]
		var lbl := UiTheme.make_label(line, 18, Color(UiTheme.MIST, 0.85) if done else UiTheme.MOON)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.add_outline(lbl, 4)
		_quest_obj_box.add_child(lbl)
	# 支线折叠行：列出其余支线标题并给计数。
	if not sides.is_empty():
		var side_titles: Array = []
		for s in sides:
			side_titles.append(str(s.get("title", str(s.get("id", "")))))
		var side_line: String = "其他支线 ×%d：%s" % [sides.size(), "、".join(side_titles)]
		var side_lbl := UiTheme.make_label(side_line, 16, Color(UiTheme.MIST, 0.8))
		side_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.add_outline(side_lbl, 4)
		_quest_obj_box.add_child(side_lbl)


## 刷新快捷栏 4 个酒槽（名称 / 数量 / 冷却剩余）。
func _refresh_slots() -> void:
	if _slots.is_empty():
		return
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	for i in range(_slots.size()):
		var wid: String = str(gs.call("slot_wine_id", i))
		var name: String = ""
		if wid != "":
			name = str(_get_row("wines", wid, "id").get("name", wid))
		var count: int = int(gs.call("slot_count", i))
		var cd: float = _to_float(gs.call("slot_cooldown", i), 0.0)
		(_slots[i] as WineSlot).setup(str(i + 1), wid, name, count, cd)


## 供测试读取槽位状态：[{wine_id, name, count, cooldown, on_cooldown}]
func get_slot_states() -> Array:
	var out: Array = []
	for slot in _slots:
		var s := slot as WineSlot
		out.append({
			"wine_id": s.wine_id,
			"name": s.wine_name,
			"count": s.count,
			"cooldown": s.cooldown,
			"on_cooldown": s.cooldown > 0.0,
		})
	return out


## 喝酒动作特写浮层（§8.4：约 0.6 秒）；active=false 时隐藏。
func set_drink_action(active: bool, wine_name: String, ratio: float) -> void:
	_ensure_built()
	if _drink_panel == null:
		_drink_panel = PanelContainer.new()
		_drink_panel.name = "DrinkActionPanel"
		var sb := UiTheme.make_sb(Color(0.05, 0.045, 0.04, 0.92), Color(UiTheme.GOLD, 0.75), 1, 8, 14, 8)
		_drink_panel.add_theme_stylebox_override("panel", sb)
		HdPixelHud.apply_panel(_drink_panel, HdPixelHud.panel_stylebox())
		# 顶部居中窄条，不挡画面中央（FB-029）
		_drink_panel.anchor_left = 0.5
		_drink_panel.anchor_right = 0.5
		_drink_panel.anchor_top = 0.0
		_drink_panel.anchor_bottom = 0.0
		_drink_panel.offset_left = -130.0
		_drink_panel.offset_right = 130.0
		_drink_panel.offset_top = 108.0
		_drink_panel.offset_bottom = 162.0
		_drink_panel.custom_minimum_size = Vector2(260, 54)
		_root.add_child(_drink_panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		_drink_panel.add_child(v)
		_drink_label = UiTheme.make_label("", 20, UiTheme.MOON)
		_drink_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.add_outline(_drink_label, 3)
		v.add_child(_drink_label)
		_drink_bar = StatBar.new()
		_drink_bar.fill_color = Color("#7A4A2E")
		_drink_bar.fill_color_dark = Color("#3A1F12")
		_drink_bar.custom_minimum_size = Vector2(0, 14)
		v.add_child(_drink_bar)
	_drink_panel.visible = active
	if active:
		# 文案只留酒名（FB-029）
		_drink_label.text = wine_name if wine_name != "" else "……"
		_drink_bar.set_values(clampf(ratio, 0.0, 1.0), 1.0)


# ============================================================ 信号

func _connect_signals() -> void:
	if _signals_connected:
		return
	_signals_connected = true
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		_connect_node_signal(gs, "intox_changed", Callable(self, "_on_any_signal"))
		_connect_node_signal(gs, "hp_changed", Callable(self, "_on_any_signal"))
		_connect_node_signal(gs, "mp_changed", Callable(self, "_on_any_signal"))
		_connect_node_signal(gs, "state_changed", Callable(self, "_on_any_signal"))
		_connect_node_signal(gs, "wine_slots_changed", Callable(self, "_on_any_signal"))
		_connect_node_signal(gs, "stamina_changed", Callable(self, "_on_stamina_changed"))
		_connect_node_signal(gs, "stamina_denied", Callable(self, "_on_stamina_denied"))
		_connect_node_signal(gs, "hp_changed", Callable(self, "_on_vitals_changed"))
	var qm := get_node_or_null("/root/QuestManager")
	if qm != null:
		_connect_node_signal(qm, "quest_started", Callable(self, "_on_any_signal"))
		_connect_node_signal(qm, "step_done", Callable(self, "_on_any_signal"))
		_connect_node_signal(qm, "quest_completed", Callable(self, "_on_any_signal"))
		_connect_node_signal(qm, "tracker_changed", Callable(self, "_on_any_signal"))
	var rm := get_node_or_null("/root/RuleManager")
	if rm != null:
		_connect_node_signal(rm, "rule_collected", Callable(self, "_on_rule_collected"))
		_connect_node_signal(rm, "penalty_burst", Callable(self, "_on_penalty_burst"))
		_connect_node_signal(rm, "mark_added", Callable(self, "_on_mark_added"))
		_connect_node_signal(rm, "marks_cleared", Callable(self, "_on_marks_cleared"))


func _connect_node_signal(node: Node, sig: String, handler: Callable) -> void:
	if node == null or not node.has_signal(sig):
		return
	if not node.is_connected(sig, handler):
		node.connect(sig, handler)


## 通用刷新入口：带默认值，可接收 0–4 个信号参数。
func _on_any_signal(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
	refresh()


func _on_stamina_changed(current: Variant = null, _max_value: Variant = null) -> void:
	var value: float = float(current)
	if value < _stamina_last_value:
		_stamina_flash = 0.25
		_stamina_out_timer = 0.0
	_stamina_last_value = value


func _on_stamina_denied() -> void:
	_stamina_warn_left = 0.5
	_stamina_flash = 0.25
	_stamina_out_timer = 0.0
	if _stamina_warn != null:
		_stamina_warn.visible = true


func _on_vitals_changed(_a: Variant = null, _b: Variant = null) -> void:
	_stamina_flash = 0.25


func _update_stamina_bar(delta: float) -> void:
	if _stamina_bar == null or _stamina_row == null:
		return
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var current: float = float(gs.get("stamina"))
	var max_value: float = maxf(float(gs.get("max_stamina")), 1.0)
	_stamina_bar.set_values(current, max_value)
	if _stamina_text != null:
		if bool(gs.get("debug_mode")):
			_stamina_text.text = "%d / %d" % [int(round(current)), int(round(max_value))]
		else:
			_stamina_text.text = ""
	if bool(gs.get("in_battle")):
		_stamina_out_timer = 0.0
	else:
		_stamina_out_timer += delta
	var alpha_target: float = 1.0 if _stamina_out_timer < 4.0 else 0.0
	var alpha: float = _stamina_row.modulate.a
	_stamina_row.modulate.a = move_toward(alpha, alpha_target, delta * 1.8)
	if _stamina_flash > 0.0:
		_stamina_flash = maxf(0.0, _stamina_flash - delta)
		var amp: float = _stamina_flash / 0.25
		_stamina_bar.modulate = Color(1.0 + 0.55 * amp, 1.0 + 0.5 * amp, 1.0 + 0.25 * amp, 1.0)
		_stamina_bar.scale = Vector2(1.0 + 0.02 * amp, 1.0 + 0.06 * amp)
		_stamina_bar.pivot_offset = _stamina_bar.size * 0.5
	else:
		_stamina_bar.modulate = Color.WHITE
		_stamina_bar.scale = Vector2.ONE
	if _stamina_warn_left > 0.0:
		_stamina_warn_left = maxf(0.0, _stamina_warn_left - delta)
		if _stamina_warn_left <= 0.0 and _stamina_warn != null:
			_stamina_warn.visible = false


func _on_rule_collected(rule_id: Variant = null) -> void:
	var rid: String = str(rule_id)
	var row: Dictionary = _get_row("rules", rid, "rule_id")
	var text: String = str(row.get("text", ""))
	show_toast("规矩已收录：" + (text if text != "" else rid), 2.5)
	refresh()


func _on_penalty_burst(_rule_id: Variant = null, _penalty_id: Variant = null) -> void:
	show_toast("踩线了——报应暗记已叠，速按规矩行事。", 2.5)
	refresh()


func _on_mark_added(_rule_id: Variant = null, _due_sec: Variant = null) -> void:
	show_toast("规矩犯了，报应暗记已叠，去土地庙消账。", 2.5)
	refresh()


func _on_marks_cleared() -> void:
	show_toast("土地庙消账：报应已消", 2.5)
	refresh()


# ============================================================ 每帧

func _process(delta: float) -> void:
	if not _built or not visible:
		return
	_clock += delta
	_update_stamina_bar(delta)
	# 菸劇字幕倒计时
	if _sys_left > 0.0:
		_sys_left -= delta
		if _sys_left <= 0.0:
			_sys_panel.visible = false
	# 边缘效果 + 报应倒计时
	var gs := get_node_or_null("/root/GameState")
	var intox: float = 0.0
	if gs != null:
		intox = float(gs.intox)
	var rm := get_node_or_null("/root/RuleManager")
	var has_ret: bool = false
	var remaining: float = 0.0
	if rm != null:
		has_ret = bool(rm.call("has_retribution"))
		remaining = 0.0
		if rm.has_method("get_retribution_remaining"):
			remaining = _to_float(rm.call("get_retribution_remaining"), 0.0)
	_overlay.time = _clock
	_overlay.intoxication = intox
	_overlay.retribution = has_ret
	# M3b：复苏度三格 / 酒渍 / 祟醒抖动 / 2 格水痕
	var gm := get_node_or_null("/root/GhostManager")
	if gm != null:
		var rh: Dictionary = gm.call("get_revive_hud_state")
		_revive_cells.revive = int(rh.get("revive", 0))
		_revive_cells.revive_max = int(rh.get("max", 3))
		_revive_cells.in_role = bool(rh.get("in_role", false))
		_revive_cells.frenzy = bool(rh.get("frenzy", false))
		_gourd.stain = _revive_cells.revive >= 1
		_overlay.revive_water = _revive_cells.revive
	_revive_cells.queue_redraw()
	_overlay.queue_redraw()
	# 醉意自然消退不发信号（避免每帧重建面板），HUD 每帧直接同步醉意条与数值
	if _intox_bar != null and is_instance_valid(_intox_bar):
		if not is_equal_approx(float(_intox_bar.value), intox):
			_intox_bar.value = intox
			_intox_bar.queue_redraw()
		var tier_id: String = "sober"
		var tier_name: String = "清醒"
		if gs != null:
			var tier: int = int(gs.intox_tier())
			var ids: Array = ["sober", "tipsy", "half", "drunk", "comatose"]
			var names: Array = ["清醒", "微醺", "半醉", "大醉", "醉生"]
			tier_id = str(ids[clampi(tier, 0, ids.size() - 1)])
			tier_name = str(names[clampi(tier, 0, names.size() - 1)])
		_intox_tier_label.text = "醉意 · %s" % tier_name
		_intox_value_label.text = "%d / 100" % int(round(intox))
		_gourd.fill_ratio = clampf(intox / 100.0, 0.0, 1.0)
		_gourd.queue_redraw()
		var tier_color := UiTheme.MOON
		match tier_id:
			"tipsy":
				tier_color = Color("#E2CE94")
			"half":
				tier_color = Color("#E2AA6E")
			"drunk":
				tier_color = Color("#E08A66")
			"comatose":
				tier_color = Color("#F07060")
		_intox_tier_label.add_theme_color_override("font_color", tier_color)
	# 霸体提示（M3-3）：大醉跨档 3 秒内显示，其余时间隐藏
	var armor: bool = false
	var pl := _current_player()
	if pl != null and pl.has_method("is_super_armor"):
		armor = bool(pl.call("is_super_armor"))
	if _armor_label != null:
		_armor_label.visible = armor
		_armor_label.text = DataTables.t("hud.super_armor", "霸体")
	# v1.14 破防喘气提示 + 格挡值 5 格
	var guard: bool = false
	var stacks: int = 0
	if pl != null:
		if pl.has_method("is_guard_break"):
			guard = bool(pl.call("is_guard_break"))
		if "block_stacks" in pl:
			stacks = int(pl.get("block_stacks"))
	if _guard_label != null:
		_guard_label.visible = guard
		if guard:
			_guard_label.text = DataTables.t("hud.guard_break", "破防喘气")
	for i in _block_segments.size():
		var seg: ColorRect = _block_segments[i]
		var filled: bool = i < stacks
		seg.color = Color(0.62, 0.68, 0.78, 0.95) if filled else Color(0.16, 0.17, 0.20, 0.30)
	if _shield_label != null:
		var ys := get_node_or_null("/root/YamiSystem")
		var shields: int = int(ys.call("shields")) if ys != null else 0
		_shield_label.text = "%s  %d" % [DataTables.t("status.ya_mimi_shield.name", "雅咪的护盾"), shields]
		_shield_label.visible = shields > 0
	if has_ret:
		_ret_label.visible = true
		_ret_panel.visible = true
		_ret_panel.persistent = false
		var secs: int = int(ceil(maxf(remaining, 0.0)))
		_ret_label.text = "报应暗记：%d 秒　按规矩行事，或去土地庙消账" % secs
	else:
		_ret_label.visible = false
		_ret_panel.visible = false
		_ret_panel.persistent = false
	# M4-5：技能冷却/酒引每帧刷新
	_refresh_skill_bar()


# ============================================================ 小工具

## 当前玩家（战斗 / 世界）；找不到返回 null。
func _current_player() -> Node:
	var battle := _find_named("Battle")
	if battle != null and battle.has_method("get_player"):
		var bp: Node = battle.call("get_player")
		if bp != null:
			return bp
	var world := _find_named("World")
	if world != null and world.has_method("get_player"):
		var wp: Node = world.call("get_player")
		if wp != null:
			return wp
	return null


## Battle / World 挂在 Main 节点下（非 root 直挂），先查 root 再查父节点同级。
func _find_named(n: String) -> Node:
	var node := get_node_or_null("/root/" + n)
	if node != null:
		return node
	if get_parent() != null:
		return get_parent().get_node_or_null(n)
	return null


func _get_row(table: String, id_value: String, id_column: String) -> Dictionary:
	var dt := get_node_or_null("/root/DataTables")
	if dt == null:
		return {}
	var res: Variant = dt.call("get_row", table, id_value, id_column)
	if res is Dictionary:
		return res
	return {}


func _quest_type_name(type_id: String) -> String:
	match type_id:
		"main":
			return "主线"
		"side":
			return "支线"
		"bounty":
			return "悬赏"
	return "任务"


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
