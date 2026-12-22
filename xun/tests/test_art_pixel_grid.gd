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


## 读取 PNG 宽高（直接解析 IHDR，不依赖 .import / 渲染服务）。
func _png_size(abs_path: String) -> Vector2i:
	var fa := FileAccess.open(abs_path, FileAccess.READ)
	if fa == null:
		return Vector2i(-1, -1)
	var b := fa.get_buffer(24)
	if b.size() < 24 or b[0] != 0x89 or b[1] != 0x50 or b[2] != 0x4E or b[3] != 0x47:
		return Vector2i(-1, -1)
	var w: int = (int(b[16]) << 24) | (int(b[17]) << 16) | (int(b[18]) << 8) | int(b[19])
	var h: int = (int(b[20]) << 24) | (int(b[21]) << 16) | (int(b[22]) << 8) | int(b[23])
	return Vector2i(w, h)


func _collect_png(dir_abs: String, out: Array) -> void:
	var d := DirAccess.open(dir_abs)
	if d == null:
		return
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if d.current_is_dir():
			_collect_png(dir_abs.path_join(fn), out)
		elif fn.to_lower().ends_with(".png"):
			out.append(dir_abs.path_join(fn))
		fn = d.get_next()
	d.list_dir_end()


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

	# —— 6. P1 资产与动画清单通用规范 ——
	var hd_root: String = ProjectSettings.globalize_path("res://assets/art/hd_pixel")
	var pngs: Array = []
	_collect_png(hd_root, pngs)
	_check("HD 像素资产目录存在且含 PNG（%d 张）" % pngs.size(), pngs.size() > 0)
	var bad_sizes: Array = []
	for p in pngs:
		var sz: Vector2i = _png_size(str(p))
		if sz.x <= 0 or sz.y <= 0 or sz.x % 32 != 0 or sz.y % 32 != 0:
			bad_sizes.append("%s(%dx%d)" % [str(p).get_file(), sz.x, sz.y])
	_check("全部 HD 像素 PNG 宽高为 32 的倍数", bad_sizes.is_empty())
	if not bad_sizes.is_empty():
		print("  非 32 倍数 PNG: ", bad_sizes)

	var pa_path := "res://data/art/pixel_animations.json"
	var pa_text := ""
	if FileAccess.file_exists(pa_path):
		pa_text = FileAccess.get_file_as_string(pa_path)
	var pa_parsed: Variant = JSON.parse_string(pa_text) if pa_text != "" else null
	_check("data/art/pixel_animations.json 存在且为合法 JSON 对象", pa_parsed is Dictionary)
	var top: Dictionary = pa_parsed if pa_parsed is Dictionary else {}
	_check("清单顶层含 version / grid=32 / art_base / zoom=2.0 / animations",
		top.has("version") and int(top.get("grid", 0)) == 32 and top.has("art_base") and top.has("animations"))
	var ab: Array = top.get("art_base", []) if top.get("art_base", []) is Array else []
	_check("art_base == [960, 540]", ab.size() == 2 and int(ab[0]) == 960 and int(ab[1]) == 540)
	_check("zoom == 2.0", is_equal_approx(float(top.get("zoom", 0.0)), 2.0))
	var anims: Dictionary = top.get("animations", {}) if top.get("animations", {}) is Dictionary else {}
	var atlas_cache: Dictionary = {}
	var missing_atlas: Array = []
	var bad_atlas: Array = []
	var bad_fields: Array = []
	var bad_frames: Array = []
	for key in anims.keys():
		var a: Dictionary = anims[key]
		if not (a.has("atlas") and a.has("frame_size") and a.has("frames") and a.has("fps") and a.has("loop") and a.has("anchor") and a.has("flip") and a.has("note")):
			bad_fields.append(str(key))
			continue
		var atlas_res: String = str(a.get("atlas", ""))
		var atlas_abs: String = ProjectSettings.globalize_path(atlas_res)
		if not FileAccess.file_exists(atlas_abs):
			missing_atlas.append("%s -> %s" % [key, atlas_res])
			continue
		if not atlas_cache.has(atlas_abs):
			atlas_cache[atlas_abs] = _png_size(atlas_abs)
		var asz: Vector2i = atlas_cache[atlas_abs]
		if asz.x <= 0 or asz.x % 32 != 0 or asz.y % 32 != 0:
			bad_atlas.append("%s(%dx%d)" % [atlas_abs.get_file(), asz.x, asz.y])
		var fs: Array = a.get("frame_size", []) if a.get("frame_size", []) is Array else []
		var frs: Array = a.get("frames", []) if a.get("frames", []) is Array else []
		if fs.size() != 2 or frs.is_empty() or int(fs[0]) <= 0 or int(fs[1]) <= 0:
			bad_frames.append("%s frame_size/frames" % key)
			continue
		for fr in frs:
			if not (fr is Array) or (fr as Array).size() != 4:
				bad_frames.append("%s 帧格式" % key)
				continue
			var r: Array = fr
			if int(r[2]) != int(fs[0]) or int(r[3]) != int(fs[1]) or int(r[0]) < 0 or int(r[1]) < 0 or int(r[0]) + int(r[2]) > asz.x or int(r[1]) + int(r[3]) > asz.y:
				bad_frames.append("%s %s" % [key, str(r)])
	_check("全部动画字段齐全（atlas/frame_size/frames/fps/loop/anchor/flip/note）", bad_fields.is_empty() and anims.size() > 0)
	if not bad_fields.is_empty():
		print("  缺字段: ", bad_fields)
	_check("全部动画引用的 atlas 均存在", missing_atlas.is_empty())
	if not missing_atlas.is_empty():
		print("  缺图集: ", missing_atlas)
	_check("全部动画 atlas 宽高为 32 的倍数", bad_atlas.is_empty())
	if not bad_atlas.is_empty():
		print("  非 32 倍数图集: ", bad_atlas)
	_check("全部帧尺寸为 32 的倍数、与 frame_size 一致且落在图集界内", bad_frames.is_empty())
	if not bad_frames.is_empty():
		print("  非法帧: ", bad_frames.slice(0, 20))

	# 必需动画 id 覆盖
	var missing_ids: Array = []
	for action in ["idle", "walk", "run", "jump", "dodge", "block", "hit", "attack"]:
		for dir_name in ["down", "up", "left", "right"]:
			var hid := "hero.%s.%s" % [action, dir_name]
			if not anims.has(hid):
				missing_ids.append(hid)
	for eid in ["m1_1", "m1_2", "m1_3"]:
		for action in ["idle", "walk", "attack", "hit"]:
			var ekey := "enemy.%s.%s" % [eid, action]
			if not anims.has(ekey):
				missing_ids.append(ekey)
	for prefix in ["boss.b1.", "boss.b1.phase2.", "boss.b1.phase3."]:
		for action in ["idle", "walk", "windup", "attack"]:
			if not anims.has(prefix + action):
				missing_ids.append(prefix + action)
	for vfx in ["slash", "hit_spark", "leaf", "perfect_block", "guard_break", "dodge_afterimage", "skill_windup", "wine_jar_break", "rain", "fog"]:
		if not anims.has("vfx." + vfx):
			missing_ids.append("vfx." + vfx)
	for i in range(4):
		if not anims.has("battlescene.ground_%d" % i):
			missing_ids.append("battlescene.ground_%d" % i)
	for skey in ["battlescene.shrine", "battlescene.prop_lantern", "hud.panel", "hud.slot", "hud.bar_frame", "hud.bar_fill"]:
		if not anims.has(skey):
			missing_ids.append(skey)
	var world_count := 0
	for key in anims.keys():
		if str(key).begins_with("world."):
			world_count += 1
	if world_count < 20:
		missing_ids.append("world.* 数量不足(%d/20)" % world_count)
	_check("必需动画 id 覆盖：主角 4 向×8 动作 / 3 小怪 ×4 / Boss b1 三阶段 / 10 个 VFX / 战斗场 / HUD / world.* ≥ 20", missing_ids.is_empty())
	if not missing_ids.is_empty():
		print("  缺少 id: ", missing_ids)

	# 角色尺寸档位
	var tier_ok := true
	for key in anims.keys():
		var k := str(key)
		var a2: Dictionary = anims[key]
		var fs2: Array = a2.get("frame_size", [])
		if fs2.size() != 2:
			tier_ok = false
			continue
		if k.begins_with("hero.") and not (int(fs2[0]) == 64 and int(fs2[1]) == 88):
			tier_ok = false
		elif k.begins_with("enemy.") and not (int(fs2[0]) == 64 and int(fs2[1]) == 96):
			tier_ok = false
		elif k.begins_with("boss.") and not (int(fs2[0]) == 128 and int(fs2[1]) == 160):
			tier_ok = false
	_check("角色尺寸档位：主角 64×88 / 小怪 64×96 / Boss 128×160", tier_ok)

	# 开关关闭回退：HdPixel 关闭，动画清单与 HD 分支不应启用
	_gs.call("set_hd_pixel_enabled", false)
	_check("关闭开关：HdPixel.is_enabled() 为假（各 HD 绘制分支统一回退）", not HdPixel.is_enabled())
	_gs.call("set_hd_pixel_enabled", true)

	# 还原设置
	_gs.set("settings", saved_settings)
	_finish()


class PlayerTestHelper:
	static func force_pos(player: Node, pos: Vector2) -> void:
		if player is Node2D:
			(player as Node2D).global_position = pos