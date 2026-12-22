extends RefCounted
## P1 主角 HD 像素绘制器（方案 B 高清像素切片）。
## 只服务表现层：按 player.gd 现有只读状态选择 pixel_animations.json 中的 hero.* 动画帧，
## 最近邻绘制、不旋转、不非整数缩放；关闭 art_style_hd_pixel 开关时不介入，回退旧 HeroPainter。
## 不改动作计时、判定、格挡、体力、受击硬直；脚本用 preload 引用，不设 class_name。

const HdPixel = preload("res://scripts/systems/hd_pixel.gd")

const MANIFEST_PATH := "res://data/art/pixel_animations.json"
# 与 player.gd _get_facing4 对齐：0 下 1 左 2 右 3 上
const FACING_NAMES := ["down", "left", "right", "up"]

static var _manifest: Dictionary = {}
static var _manifest_loaded := false
static var _atlases: Dictionary = {}


# ---------------------------------------------------------------- 清单加载
static func _ensure_manifest() -> void:
	if _manifest_loaded:
		return
	_manifest_loaded = true
	if not ResourceLoader.exists(MANIFEST_PATH):
		return
	var txt := FileAccess.get_file_as_string(MANIFEST_PATH)
	if txt == "":
		return
	var data: Variant = JSON.parse_string(txt)
	if data is Dictionary:
		_manifest = data.get("animations", {})


## HD 主角资产是否齐备（清单有 hero.* 条目且图集可读）。
static func has_assets() -> bool:
	_ensure_manifest()
	if _manifest.is_empty():
		return false
	for entry in _manifest.values():
		if str(entry.get("atlas", "")) != "":
			return true
	return false


static func _load_atlas(entry: Dictionary) -> Texture2D:
	var flip := str(entry.get("flip", "none"))
	var key := str(entry.get("atlas", "")) + "|" + flip
	if _atlases.has(key):
		return _atlases[key]

	var tex: Texture2D = null
	var path := str(entry.get("atlas", ""))
	var abs := ProjectSettings.globalize_path(path)
	var img := Image.new()
	if FileAccess.file_exists(abs) and img.load(abs) == OK:
		if flip == "horizontal":
			img.flip_x()
		tex = ImageTexture.create_from_image(img)
	else:
		var res: Resource = load(path)
		if res is Texture2D:
			tex = res as Texture2D
	_atlases[key] = tex
	return tex


# ---------------------------------------------------------------- 状态 → 动画
static func _pv(p: Node, name: String, def: Variant) -> Variant:
	var v: Variant = p.get(name)
	return def if v == null else v


static func _facing_name(p: Node) -> String:
	var f4: int = p.call("_get_facing4") if p.has_method("_get_facing4") else 0
	return FACING_NAMES[clampi(f4, 0, FACING_NAMES.size() - 1)]


static func _resolve_action(p: Node) -> String:
	if bool(_pv(p, "_dead", false)):
		return ""
	if float(_pv(p, "_hit_stun", 0.0)) > 0.0:
		return "hit"
	if float(_pv(p, "_dodge_timer", 0.0)) > 0.0 or float(_pv(p, "_air_dodge_timer", 0.0)) > 0.0:
		return "dodge"
	if bool(_pv(p, "is_blocking", false)) and float(_pv(p, "guard_break_timer", 0.0)) <= 0.0:
		return "block"
	if float(_pv(p, "_attack_swing", 0.0)) > 0.0:
		return "attack"
	if bool(_pv(p, "is_airborne", false)):
		return "jump"
	if bool(_pv(p, "_moving", false)):
		# 现有工程没有独立奔跑按键；按速度阈值区分走 / 跑（只读判断，不改移速）
		var threshold: float = float(_pv(p, "move_speed", 220.0)) * 1.05
		return "run" if (_pv(p, "velocity", Vector2.ZERO) as Vector2).length() > threshold else "walk"
	return "idle"


static func _resolve_frame(p: Node, action: String, entry: Dictionary) -> int:
	var frames: Array = entry.get("frames", [])
	var total: int = maxi(1, frames.size())
	var fps: float = float(entry.get("fps", 6.0))
	match action:
		"hit":
			var stun: float = float(_pv(p, "_hit_stun", 0.0))
			var stun_max: float = float(_pv(p, "HIT_STUN_TIME", 0.45))
			return 0 if stun > stun_max * 0.5 else 1
		"dodge":
			var dur: float = float(_pv(p, "DODGE_DURATION", 0.22))
			var remain: float = float(_pv(p, "_dodge_timer", 0.0))
			if remain <= 0.0:
				dur = float(_pv(p, "AIR_DODGE_DURATION", 0.22))
				remain = float(_pv(p, "_air_dodge_timer", 0.0))
			var ratio: float = clampf(remain / maxf(0.001, dur), 0.0, 1.0)
			return clampi(int(ratio * float(total)), 0, total - 1)
		"block":
			return int(float(_pv(p, "_anim_time", 0.0)) * fps) % total
		"attack":
			var swing: float = float(_pv(p, "_attack_swing", 0.0))
			var swing_max: float = float(_pv(p, "ATTACK_SWING_TIME", 0.18))
			var prog: float = 1.0 - clampf(swing / maxf(0.001, swing_max), 0.0, 1.0)
			return clampi(int(prog * float(total) * 1.15), 0, total - 1)
		"jump":
			var vz: float = float(_pv(p, "vz", 0.0))
			if vz > 60.0:
				return 0
			if vz < -60.0:
				return 2
			return 1
		_:
			return int(float(_pv(p, "_anim_time", 0.0)) * fps) % total


## 供测试/外部调用：返回当前状态对应的动画 id 与帧号。
static func select_animation(p: Node) -> Dictionary:
	_ensure_manifest()
	var action := _resolve_action(p)
	if action == "":
		return {"id": "", "frame": 0, "entry": {}}
	var anim_id := "hero.%s.%s" % [action, _facing_name(p)]
	var entry: Dictionary = _manifest.get(anim_id, {})
	var frame := _resolve_frame(p, action, entry)
	return {"id": anim_id, "frame": frame, "entry": entry}


# ---------------------------------------------------------------- 绘制
## 在 player.gd 绘制入口调用：foot 为脚底本地坐标（已含高度上移）。
static func draw_body(item: CanvasItem, foot: Vector2) -> void:
	if not HdPixel.is_enabled():
		return
	_ensure_manifest()
	if _manifest.is_empty():
		return
	var sel := select_animation(item)
	var entry: Dictionary = sel["entry"]
	if entry.is_empty():
		return
	var tex := _load_atlas(entry)
	if tex == null:
		return

	var frames: Array = entry.get("frames", [])
	var frame_idx: int = clampi(int(sel["frame"]), 0, frames.size() - 1)
	var r: Array = frames[frame_idx]
	var src := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	var anchor: Array = entry.get("anchor", [32, 88])
	var dst := Rect2(foot.x - float(anchor[0]), foot.y - float(anchor[1]), src.size.x, src.size.y)

	# 最近邻（P0 世界根节点已统一最近邻；这里再兜一层，避免单节点继承被覆盖）
	if item.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
		item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# 受击闪白近似：不改变 _hit_flash 计时，只调制绘制亮度
	var modulate := Color.WHITE
	var flash: float = float(_pv(item, "_hit_flash", 0.0))
	if flash > 0.0:
		var k: float = clampf(flash / maxf(0.001, float(_pv(item, "HIT_FLASH_TIME", 0.16))), 0.0, 1.0)
		modulate = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(0.86, 0.92, 0.94, 1.0), k)

	item.draw_texture_rect_region(tex, dst, src, modulate, false)
