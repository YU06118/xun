extends RefCounted
## 《醺》高清像素画风（方案 B）渲染基准工具（P0）。
## 只服务表现层：开关、镜头 zoom、最近邻过滤、整数美术像素吸附。
## 不改高度判定 / 动作状态机 / 伤害结算 / 数据表 / 存档 / 任务 / 音频。
## 开关存于 GameState.settings["art_style_hd_pixel"]，默认开启；关闭时回退旧绘制与旧镜头。

const SETTING_KEY := "art_style_hd_pixel"
## HD 像素基准：镜头统一 2.0 倍整数缩放（1 个美术像素 = 2×2 屏幕像素）。
const HD_ZOOM := Vector2(2.0, 2.0)
## 旧版镜头（开关关闭时回退）。
const LEGACY_WORLD_ZOOM := Vector2(3.0, 3.0)
const LEGACY_BATTLE_ZOOM := Vector2(2.2, 2.2)


## 当前是否启用高清像素画风；无 GameState（纯脚本单测）时按默认开启处理。
static func is_enabled() -> bool:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var gs: Node = (loop as SceneTree).root.get_node_or_null("GameState")
		if gs != null and gs.has_method("is_hd_pixel_enabled"):
			return bool(gs.call("is_hd_pixel_enabled"))
	return true


## 大世界相机 zoom：启用 HD 像素为 2.0，关闭回退 3.0。
static func world_camera_zoom() -> Vector2:
	return HD_ZOOM if is_enabled() else LEGACY_WORLD_ZOOM


## 战斗相机 zoom：启用 HD 像素为 2.0，关闭回退 2.2。
static func battle_camera_zoom() -> Vector2:
	return HD_ZOOM if is_enabled() else LEGACY_BATTLE_ZOOM


## 把世界坐标吸附到整数美术像素（只用于渲染层，不改逻辑坐标）。
static func snap_vec(v: Vector2) -> Vector2:
	if not is_enabled():
		return v
	return Vector2(roundf(v.x), roundf(v.y))


## 渲染层整数吸附偏移：节点逻辑坐标与最近整数美术像素的差值。
## 玩家把自己 _draw 的整体绘制平移这个差值，逻辑 global_position 不变。
static func render_snap_offset(global_pos: Vector2) -> Vector2:
	if not is_enabled():
		return Vector2.ZERO
	return Vector2(roundf(global_pos.x) - global_pos.x, roundf(global_pos.y) - global_pos.y)


## 相机位置吸附整数美术像素；关闭 HD 像素时不处理。
static func snap_camera(cam: Camera2D) -> void:
	if cam == null or not is_instance_valid(cam) or not is_enabled():
		return
	cam.global_position = snap_vec(cam.global_position)


## 世界层/战斗层 CanvasItem 强制最近邻采样（关闭 mipmap 与线性过滤）。
static func apply_nearest_filter(item: CanvasItem) -> void:
	if item == null or not is_instance_valid(item) or not is_enabled():
		return
	item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## 白盒平台框是否允许绘制：HD 像素开启时正式画面一律不画（调试开关也不画）；关闭时沿用旧调试开关。
static func should_draw_whitebox(debug_flag: bool) -> bool:
	return debug_flag and not is_enabled()