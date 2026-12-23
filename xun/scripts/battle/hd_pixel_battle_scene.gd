extends RefCounted
## 《醺》HD 像素战斗场与 VFX 接入（P1，无 class_name，供 preload 引用）。
## 只在 HdPixel.is_enabled() 为真时走像素分支；关闭时回退旧矢量绘制。
## 图集与帧清单：res://data/art/pixel_animations.json（battlescene.* / vfx.*）。

const HdPixel := preload("res://scripts/systems/hd_pixel.gd")

const ANIM_PATH := "res://data/art/pixel_animations.json"
## 成图 2.10：第一章祠堂·酒糟池战斗场（1600×900 逻辑场，PNG 高度补到 928 以满足 32 倍数校验）
const BATTLE_AREA01_BG := "res://assets/art/hd_pixel/battle/battle_area01_bg.png"
## 成图 2.18：跳跃落地尘土
const VFX_LANDING_DUST := "vfx.landing_dust"

static var _anim_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func is_active() -> bool:
	return HdPixel.is_enabled()


# ---------------------------------------------------------------- 资源加载

static func _load_anims() -> Dictionary:
	if not _anim_cache.is_empty():
		return _anim_cache
	var txt := FileAccess.get_file_as_string(ANIM_PATH)
	if txt.strip_edges() != "":
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			_anim_cache = parsed.get("animations", {})
	return _anim_cache


static func get_anim(anim_id: String) -> Dictionary:
	return _load_anims().get(anim_id, {})


static func _tex_for(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			tex = res
	if tex == null:
		var abs := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs):
			var img := Image.new()
			if img.load(abs) == OK:
				tex = ImageTexture.create_from_image(img)
	_tex_cache[path] = tex
	return tex


## 按动画 id 取指定帧，在 center 处绘制；scale 为相对单元格尺寸的倍数，flip_h 水平翻转。
static func draw_anim(ci: CanvasItem, anim_id: String, center: Vector2, frame_index: int,
		scale: Vector2 = Vector2.ONE, flip_h: bool = false, alpha: float = 1.0) -> void:
	var anim := get_anim(anim_id)
	if anim.is_empty():
		return
	var tex := _tex_for(str(anim.get("atlas", "")))
	if tex == null:
		return
	var frames: Array = anim.get("frames", [])
	if frames.is_empty():
		return
	var fi: int = clampi(frame_index, 0, frames.size() - 1)
	var r: Array = frames[fi]
	var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	var anchor: Vector2 = Vector2(float(anim.get("anchor", [rect.size.x * 0.5, rect.size.y * 0.5])[0]),
		float(anim.get("anchor", [rect.size.x * 0.5, rect.size.y * 0.5])[1]))
	var dest := Rect2(center - anchor * scale, rect.size * scale)
	ci.draw_texture_rect_region(tex, dest, rect, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)),
		flip_h, false)


static func _frame_for_progress(anim_id: String, progress: float) -> int:
	var anim := get_anim(anim_id)
	var n: int = anim.get("frames", []).size()
	if n <= 0:
		return 0
	return clampi(int(roundf(clampf(progress, 0.0, 1.0) * float(n - 1))), 0, n - 1)


# ---------------------------------------------------------------- 战斗场静态绘制

## 第一章 area_01 夜景古村祠堂前战斗场。其它区域未出图，直接回退旧绘制。
static func draw_static(ci: CanvasItem, area_id: String, bg: Color, ground: Color, accent: Color) -> void:
	if area_id != "area_01":
		return
	if not is_active():
		return

	# P1 成图 2.10：整张战斗场背景（只画前 1600×900，底部 28px 为 32 倍数补齐区）
	var bg_tex := _tex_for(BATTLE_AREA01_BG)
	if bg_tex != null:
		ci.draw_texture_rect_region(bg_tex, Rect2(0.0, 0.0, 1600.0, 900.0), Rect2(0.0, 0.0, 1600.0, 900.0))
		return

	# 以下为成图缺失时的程序化回退（P1 占位版）
	# 夜空（平涂色带，不平滑渐变）
	ci.draw_rect(Rect2(0.0, 0.0, 1600.0, 250.0), Color("#141414"))
	ci.draw_rect(Rect2(0.0, 250.0, 1600.0, 70.0), Color("#213B40"))
	# 星点（固定位置，月白小像素）
	var stars: Array = [
		[96, 48], [220, 110], [352, 64], [480, 140], [610, 84], [742, 120], [880, 56],
		[1014, 104], [1150, 72], [1286, 132], [1412, 60], [1520, 116], [168, 178],
		[420, 196], [690, 172], [960, 188], [1230, 176], [1480, 190], [300, 220], [820, 226],
	]
	for s in stars:
		ci.draw_rect(Rect2(float(s[0]), float(s[1]), 2.0, 2.0), Color("#E8E4D8"))

	# 远山屋脊剪影（冷青深色阶梯块）
	ci.draw_rect(Rect2(0.0, 300.0, 1600.0, 44.0), Color("#101C1F"))
	var ridge: Array = [[60, 18], [260, 26], [520, 16], [820, 24], [1120, 18], [1380, 26]]
	for rb in ridge:
		ci.draw_rect(Rect2(float(rb[0]), 300.0 - float(rb[1]), 120.0, float(rb[1])), Color("#182A2E"))

	# 庭院石板地面（32 网格对齐）
	ci.draw_rect(Rect2(0.0, 360.0, 1600.0, 540.0), Color("#2B3438"))
	for row in 17:
		for col in 50:
			var tile_id: String = "battlescene.ground_%d" % ((col + row) % 4)
			var cell := Rect2(col * 32, 360.0 + row * 32, 32, 32)
			draw_anim(ci, tile_id, cell.get_center(), 0)

	# 宗祠立面（背景正中）
	draw_anim(ci, "battlescene.shrine", Vector2(800.0, 300.0), 0)

	# 两侧与庭院道具（锚点为单元格中心）
	var props: Array = [
		["battlescene.prop_lantern", Vector2(330.0, 300.0)],
		["battlescene.prop_lantern", Vector2(1270.0, 300.0)],
		["battlescene.prop_jar", Vector2(250.0, 400.0)],
		["battlescene.prop_jar", Vector2(1350.0, 395.0)],
		["battlescene.prop_puddle", Vector2(520.0, 470.0)],
		["battlescene.prop_puddle", Vector2(1050.0, 520.0)],
		["battlescene.prop_tablet", Vector2(180.0, 380.0)],
		["battlescene.prop_tree", Vector2(130.0, 330.0)],
		["battlescene.prop_leaves", Vector2(420.0, 600.0)],
		["battlescene.prop_leaves", Vector2(900.0, 660.0)],
		["battlescene.prop_leaves", Vector2(1180.0, 610.0)],
		["battlescene.prop_stone", Vector2(640.0, 540.0)],
		["battlescene.prop_stone", Vector2(700.0, 580.0)],
		["battlescene.prop_basket", Vector2(1230.0, 430.0)],
		["battlescene.prop_crate", Vector2(1400.0, 460.0)],
	]
	for p in props:
		draw_anim(ci, str(p[0]), p[1], 0)


# ---------------------------------------------------------------- 核心 VFX 绘制

## 普攻挥砍：progress 0→1 取像素帧；dir 决定朝向（水平翻转 + 角度）。
static func draw_slash_fx(ci: CanvasItem, origin: Vector2, dir: Vector2, progress: float, reach: float) -> void:
	if not is_active():
		return
	var fwd: Vector2 = dir.normalized() if dir.length() > 0.001 else Vector2.RIGHT
	var fi := _frame_for_progress("vfx.slash", progress)
	var scale: float = clampf(reach / 48.0, 0.6, 1.6)
	var flip_h: bool = fwd.x < 0.0
	ci.draw_set_transform(origin, fwd.angle(), Vector2(scale, scale))
	draw_anim(ci, "vfx.slash", Vector2.ZERO, fi, Vector2.ONE, flip_h, 1.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 命中火星：progress 0→1 取帧。
static func draw_hit_spark(ci: CanvasItem, pos: Vector2, progress: float, alpha: float = 1.0) -> void:
	if not is_active():
		return
	var fi := _frame_for_progress("vfx.hit_spark", progress)
	draw_anim(ci, "vfx.hit_spark", pos, fi, Vector2.ONE, false, alpha)


## 飘落枯叶：frame_index 由调用方按时间取，rot 为旋转角。
static func draw_leaf(ci: CanvasItem, pos: Vector2, frame_index: int, rot: float, alpha: float) -> void:
	if not is_active():
		return
	ci.draw_set_transform(pos, rot, Vector2.ONE)
	draw_anim(ci, "vfx.leaf", Vector2.ZERO, frame_index, Vector2.ONE, false, alpha)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 跳跃落地尘土（成图 2.18）：progress 0→1 取 4 帧，anchor [24,24] 对齐落地点。
static func draw_landing_dust(ci: CanvasItem, pos: Vector2, progress: float, alpha: float = 1.0) -> void:
	if not is_active():
		return
	var fi := _frame_for_progress(VFX_LANDING_DUST, progress)
	draw_anim(ci, VFX_LANDING_DUST, pos, fi, Vector2.ONE, false, alpha)
