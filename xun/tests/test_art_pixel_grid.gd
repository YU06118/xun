## 《醺》高清像素画风（方案 B）像素规范检查（P0 基准冻结）。
## 纯逻辑检查：art_style_hd_pixel 开关默认开/关闭回退、大世界与战斗相机 zoom=2.0、
## 世界层最近邻过滤、整数美术像素吸附、白盒平台框正式画面不绘制。
## 运行：$G --headless --path <xun> --script res://tests/test_art_pixel_grid.gd

extends SceneTree

const HdPixel := preload("res://scripts/systems/hd_pixel.gd")

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null
var _player: Node = null
var _gs: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(_fail)


func _run() -> void:
	_gs = root.get_node_or_null("GameState")
	_check("GameState 自动加载存在", _gs != null)
	if _gs == null:
		_finish()
		return

	# —— 1. 全局开关 art_style_hd_pixel ——
	_gs.set("settings", {"intox_filter_scale": 1.0, "art_style_hd_pixel": true})
	_check("开关默认开启（is_hd_pixel_enabled）", bool(_gs.call("is_hd_pixel_enabled")))
	_check("HdPixel.is_enabled() 读取开关为真", HdPixel.is_enabled())
	var saved_settings: Dictionary = (_gs.get("settings") as Dictionary).duplicate(true)
	_gs.set("settings", {"intox_filter_scale": 1.0})
	_check("旧档缺字段回落开启", bool(_gs.call("is_hd_pixel_enabled")))
	_gs.set("settings", saved_settings.duplicate(true))

	# —— 2. 镜头 zoom 基准 ——
	_check("HD 大世界相机 zoom = (2, 2)", HdPixel.world_camera_zoom().is_equal_approx(Vector2(2.0, 2.0)))
	_check("HD 战斗相机 zoom = (2, 2)", HdPixel.battle_camera_zoom().is_equal_approx(Vector2(2.0, 2.0)))
	var pscene: PackedScene = load("res://scenes/player.tscn") as PackedScene
	var pnode: Node = pscene.instantiate()
	var pcam: Camera2D = pnode.get_node_or_null("Camera") as Camera2D
	_check("player.tscn 相机默认 zoom = (2, 2)（整数放大）", pcam != null and pcam.zoom.is_equal_approx(Vector2(2.0, 2.0)))
	pnode.free()
	_check("工程基准分辨率 1920×1080 / 960×540 美术基准 ×2", int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)) == 1920 and int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)) == 1080)
	_check("stretch mode 保持 canvas_items", str(ProjectSettings.get_setting("display/window/stretch/mode", "")) == "canvas_items")
	_check("世界层默认纹理过滤为最近邻", int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter", 1)) == 0)

	# —— 3. 整数美术像素吸附工具 ——
	_check("snap_vec 吸附到整数美术像素", HdPixel.snap_vec(Vector2(10.4, 20.6)) == Vector2(10.0, 21.0))
	_check("render_snap_offset = 最近整数 - 逻辑坐标", (HdPixel.render_snap_offset(Vector2(10.25, 20.5)) - Vector2(-0.25, 0.5)).length() < 0.0001)
	# 关闭开关：吸附函数原样返回（回退旧表现）
	_gs.call("set_hd_pixel_enabled", false)
	_check("关闭开关：吸附原样返回", HdPixel.snap_vec(Vector2(10.4, 20.6)) == Vector2(10.4, 20.6))
	_check("关闭开关：世界/战斗相机回退 3.0 / 2.2", HdPixel.world_camera_zoom().is_equal_approx(Vector2(3.0, 3.0)) and HdPixel.battle_camera_zoom().is_equal_approx(Vector2(2.2, 2.2)))
	# 白盒旧调试开关只在关闭 HD 时允许
	_gs.call("set_hd_pixel_enabled", true)
	_check("HD 开启：白盒平台即使调试开关打开也不绘制", not HdPixel.should_draw_whitebox(true) and not HdPixel.should_draw_whitebox(false))
	_gs.call("set_hd_pixel_enabled", false)
	_check("HD 关闭：沿用旧调试开关", HdPixel.should_draw_whitebox(true) and not HdPixel.should_draw_whitebox(false))
	_gs.call("set_hd_pixel_enabled", true)

	# —— 4. 实机大世界：相机 zoom 2.0 / 最近邻 / 整数吸附 / 白盒关闭 ——
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check("main.tscn 可加载", packed != null)
	if packed == null:
		_finish()
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(0.5).timeout
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
	_gs.call("ya_mimi_node")["ya_mimi_start_met"] = true
	_main.call("_on_start_requested")
	await create_timer(0.5).timeout
	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return
	_player = _world.call("get_player")
	_check("玩家节点已生成", _player != null)
	var wcam: Camera2D = (_player as Node).get_node_or_null("Camera") as Camera2D
	_check("大世界相机 zoom = (2, 2)", wcam != null and wcam.zoom.is_equal_approx(Vector2(2.0, 2.0)))
	_check("大世界相机 HD 下关闭平滑（由整数吸附接管）", wcam != null and not wcam.position_smoothing_enabled)
	_check("世界根节点最近邻过滤", (_world as CanvasItem).texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	var canvas: Node = _world.get_node_or_null("PlatformCanvas")
	_check("PlatformCanvas 存在（平台数据接口保留）", canvas != null)
	if canvas != null:
		_check("白盒调试开关默认关闭", bool(canvas.get("debug_draw_boxes")) == false)

	# 整数吸附：玩家逻辑坐标保持浮点，相机渲染位置取整
	var logical: Vector2 = (_player as Node2D).global_position
	PlayerTestHelper.force_pos(_player, logical + Vector2(0.37, -0.42))
	await process_frame
	await process_frame
	var cam_snap: Vector2 = wcam.global_position
	_check("相机渲染位置落在整数美术像素", is_equal_approx(cam_snap.x, roundf(cam_snap.x)) and is_equal_approx(cam_snap.y, roundf(cam_snap.y)))
	var logical_after: Vector2 = (_player as Node2D).global_position
	_check("吸附不改变玩家逻辑坐标（仍为浮点）", absf(logical_after.x - roundf(logical_after.x)) > 0.01 or absf(logical_after.y - roundf(logical_after.y)) > 0.01)

	# 开关关闭回退：zoom 3.0、平滑恢复
	_gs.call("set_hd_pixel_enabled", false)
	_world.call("_setup_camera")
	_check("关闭开关回退旧大世界相机 zoom=(3,3)", wcam.zoom.is_equal_approx(Vector2(3.0, 3.0)))
	_check("关闭开关恢复相机平滑", wcam.position_smoothing_enabled)
	_gs.call("set_hd_pixel_enabled", true)
	_world.call("_setup_camera")
	_check("重新开启回到 zoom=(2,2)", wcam.zoom.is_equal_approx(Vector2(2.0, 2.0)))

	# —— 5. 实机战斗：相机 zoom 2.0 ——
	var bpacked: PackedScene = load("res://scenes/battle/battle.tscn") as PackedScene
	_check("battle.tscn 可加载", bpacked != null)
	if bpacked != null:
		var mgr: Node = bpacked.instantiate()
		root.add_child(mgr)
		mgr.call("start_battle", {"area_id": "area_01", "enemies": ["m1_1"]})
		await process_frame
		var bcam: Camera2D = mgr.get("_cam") as Camera2D
		_check("战斗相机 zoom = (2, 2)", bcam != null and bcam.zoom.is_equal_approx(Vector2(2.0, 2.0)))
		_check("战斗相机 HD 下关闭平滑", bcam != null and not bcam.position_smoothing_enabled)
		_check("战斗根节点最近邻过滤", (mgr as CanvasItem).texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
		_gs.call("set_hd_pixel_enabled", false)
		mgr.call("_setup_camera", mgr.get("_player"))
		_check("关闭开关回退旧战斗相机 zoom=(2.2,2.2) 并恢复平滑", bcam.zoom.is_equal_approx(Vector2(2.2, 2.2)) and bcam.position_smoothing_enabled)
		_gs.call("set_hd_pixel_enabled", true)
		mgr.call("_setup_camera", mgr.get("_player"))
		_check("重新开启回到战斗 zoom=(2,2)", bcam.zoom.is_equal_approx(Vector2(2.0, 2.0)))
		mgr.queue_free()
		await process_frame

	# 还原设置
	_gs.set("settings", saved_settings)
	_finish()


class PlayerTestHelper:
	static func force_pos(player: Node, pos: Vector2) -> void:
		if player is Node2D:
			(player as Node2D).global_position = pos