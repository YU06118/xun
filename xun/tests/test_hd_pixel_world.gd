## 《醺》P1 第一章荒废古村 高清像素世界接入检查。
## HD 开启时 area_01 走像素图集路径：图集存在、尺寸 32 倍数、帧在界内；
## 世界宽高 / 出生点 / 交互点数量 / 平台数据不变；开关关闭回退旧 painter；
## 其它区域 HD 开启但未出图时回退旧绘制，不空白、不报错。
## 运行：$G --headless --path <xun> --script res://tests/test_hd_pixel_world.gd

extends SceneTree

const HdPixel := preload("res://scripts/systems/hd_pixel.gd")
const HDW := preload("res://scripts/world/hd_pixel_world.gd")
const S := preload("res://scripts/world/world_scene_painter.gd")

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null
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


func _load_animations() -> Dictionary:
	var path := "res://data/art/pixel_animations.json"
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed.get("animations", {})
	return {}


func _atlas_size(res_path: String) -> Vector2i:
	if not ResourceLoader.exists(res_path):
		if FileAccess.file_exists(res_path):
			var img := Image.new()
			if img.load(ProjectSettings.globalize_path(res_path)) == OK:
				return img.get_size()
		return Vector2i(-1, -1)
	var res: Resource = load(res_path)
	if res is Texture2D:
		return (res as Texture2D).get_size()
	return Vector2i(-1, -1)


func _run() -> void:
	_gs = root.get_node_or_null("GameState")
	_check("GameState 自动加载存在", _gs != null)
	if _gs == null:
		_finish()
		return

	_gs.call("set_hd_pixel_enabled", true)
	_check("HD 开关开启时 HdPixel.is_enabled() 为真", HdPixel.is_enabled())

	# —— 1. 图集存在 / 32 倍数 / 帧在界内 ——
	var anims := _load_animations()
	_check("pixel_animations.json 含 world.* 条目", anims.size() > 0)
	var world_keys := anims.keys().filter(func(k): return str(k).begins_with("world."))
	_check("world.* 动画条目数量 = 20", world_keys.size() == 20)

	var atlas_cache := {}
	var frames_ok := true
	var atlas_ok := true
	for key in world_keys:
		var a: Dictionary = anims[key]
		var atlas: String = str(a.get("atlas", ""))
		if not atlas_cache.has(atlas):
			atlas_cache[atlas] = _atlas_size(atlas)
		var sz: Vector2i = atlas_cache[atlas]
		if sz.x < 0 or sz.y < 0:
			atlas_ok = false
			print("FAIL 图集缺失: ", atlas)
			continue
		if sz.x % 32 != 0 or sz.y % 32 != 0:
			frames_ok = false
			print("FAIL 图集尺寸非 32 倍数: ", atlas, " ", sz)
		var fs: Array = a.get("frame_size", [0, 0])
		if int(fs[0]) % 32 != 0 or int(fs[1]) % 32 != 0:
			frames_ok = false
			print("FAIL frame_size 非 32 倍数: ", key, " ", fs)
		for frame in a.get("frames", []):
			var fr: Array = frame
			var x: int = int(fr[0])
			var y: int = int(fr[1])
			var fw: int = int(fr[2])
			var fh: int = int(fr[3])
			if fw != int(fs[0]) or fh != int(fs[1]):
				frames_ok = false
				print("FAIL 帧尺寸与 frame_size 不符: ", key)
			if x < 0 or y < 0 or x + fw > sz.x or y + fh > sz.y:
				frames_ok = false
				print("FAIL 帧越出图集: ", key, " ", fr, " atlas=", sz)
	_check("全部 world.* 图集存在且尺寸为 32 倍数", atlas_ok)
	_check("全部 world.* 帧落在图集界内且尺寸一致", frames_ok)

	# 地块图集单独校验（不在动画清单内）
	var tile_sz := _atlas_size("res://assets/art/hd_pixel/tiles/world_tiles.png")
	_check("地块图集存在", tile_sz.x > 0)
	_check("地块图集尺寸为 32 倍数", tile_sz.x > 0 and tile_sz.x % 32 == 0 and tile_sz.y % 32 == 0)

	# —— 2. 实机大世界：坐标 / 交互点 / 平台不变 ——
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check("main.tscn 可加载", packed != null)
	if packed == null:
		_finish()
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(0.5).timeout
	_main.call("_on_start_requested")
	await create_timer(0.5).timeout
	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return

	_check("当前区域为 area_01", _world.get_area_id() == "area_01")
	_check("世界宽高 2600×1800 不变", int(_world.world_width) == 2600 and int(_world.world_height) == 1800)
	var spawn: Vector2 = _world.get("_spawn_point")
	_check("出生点 (700,1100) 不变", spawn.is_equal_approx(Vector2(700.0, 1100.0)))

	var interactables: Array = _world.get_interactables()
	_check("交互点数量 > 0（未被 HD 绘制清空）", interactables.size() > 0)
	var platforms: Array = _world.get_platforms()
	_check("平台数据接口保留（get_platforms 可调用）", platforms != null)

	# 关键地标坐标与基线常量一致
	_check("祠堂坐标不变", (_world.get("_hall_pos") as Vector2).is_equal_approx(Vector2(1350.0, 400.0)))
	_check("土地庙坐标不变", (_world.get("_shrine_pos") as Vector2).is_equal_approx(Vector2(880.0, 880.0)))
	_check("枯井坐标不变（q2_side 第三步触发点）", (_world.get("_well_pos") as Vector2).is_equal_approx(Vector2(1080.0, 620.0)))
	_check("老槐树坐标不变", (_world.get("_tree_pos") as Vector2).is_equal_approx(Vector2(260.0, 1220.0)))
	# 老井 / 枯井是两个不同地标：老井为纯氛围查看点，枯井挂既有支线与隐藏洞府
	var old_well_pos: Variant = _world.get("_old_well_pos")
	_check("老井地标坐标已接入", old_well_pos != null and not (old_well_pos as Vector2).is_equal_approx(_world.get("_well_pos")))
	var kinds: Array = interactables.map(func(it): return str(it.get("kind", "")))
	_check("存在老井交互点（well：纯氛围 / 探索保底点）", kinds.has("well"))
	_check("存在枯井交互点（dry_well：q2_side 第三躲藏点 + 75% 洞府入口）", kinds.has("dry_well"))
	# 祠堂三件事默认可视交互点；行当/忌讳/残酿技/压祟句仍属调试占位
	var action_items: Array = interactables.filter(func(it): return str(it.get("kind", "")) == "action")
	_check("默认注册祠堂三件事 action 交互点（3 个）", action_items.size() == 3)
	_check("默认隐藏行当/忌讳/残酿技/压祟句调试点",
		not kinds.has("role_claim") and not kinds.has("taboo") and not kinds.has("mechanic") and not kinds.has("press_line"))
	var prop_kinds: Array = (_world.get("_props_static") as Array).map(func(p): return str(p.get("kind", "")))
	for pk in ["altar_table", "oil_lamp", "paper_figure", "seal_altar"]:
		_check("可视地标已接入：" + pk, prop_kinds.has(pk))

	# —— 2.5 HD 地形几何：田地边缘必须严格裁切，道路需覆盖连续宽度 ——
	var clipped: Rect2 = HDW._clip_tile_rect(Rect2(96.0, 1344.0, 32.0, 32.0), Rect2(110.0, 1370.0, 640.0, 360.0))
	_check("田地图块裁切到矩形边界", clipped.position.is_equal_approx(Vector2(110.0, 1370.0)) and clipped.size.is_equal_approx(Vector2(18.0, 6.0)))
	_check("道路中心线外 35px 仍覆盖", HDW._road_cell_covered(Vector2(64.0, 35.0), Vector2(0.0, 0.0), Vector2(128.0, 0.0)))
	_check("道路 37px 外不覆盖", not HDW._road_cell_covered(Vector2(64.0, 37.0), Vector2(0.0, 0.0), Vector2(128.0, 0.0)))

	# —— 2.51 实体排序：地面 y + z_height；高台上的实体排在台下实体之后 ——
	var s_probe := S.new()
	_check("实体排序比较器存在", s_probe.has_method("_entity_less"))
	_check("同 y 低 z 排在前", S._entity_less({"y": 100.0, "z": 0.0}, {"y": 100.0, "z": 10.0}))
	_check("同 y 高 z 不排在前", not S._entity_less({"y": 100.0, "z": 10.0}, {"y": 100.0, "z": 0.0}))
	_check("低地面实体排在前", S._entity_less({"y": 90.0, "z": 0.0}, {"y": 100.0, "z": 0.0}))
	_check("训练木桩独立绘制入口存在", s_probe.has_method("_draw_dummy_entity"))

	# —— 2.6 区域切换必须立即废弃旧静态缓存，并重新烘焙 ——
	var static_layer: Node = _world.get_node_or_null("LayerStatic")
	var bake_generation_before: int = int(_world.get("_static_bake_generation"))
	_gs.call("set_sealed", "G1")
	var changed_to_area_02: bool = bool(_world.call("switch_area", "area_02"))
	_check("解锁后可切换至 area_02", changed_to_area_02 and _world.get_area_id() == "area_02")
	_check("切区立即清空旧 baked 贴图", static_layer != null and static_layer.get("baked") == null and str(static_layer.get("mode")) == "static")
	_check("切区递增静态烘焙世代", int(_world.get("_static_bake_generation")) > bake_generation_before)
	_check("切区后边界与房屋碰撞仍存在", _world.get_node_or_null("Boundary") != null and _world.get_node_or_null("HouseCollisions") != null)
	var changed_back_to_area_01: bool = bool(_world.call("switch_area", "area_01"))
	_check("可切回 area_01 并重建缓存", changed_back_to_area_01 and _world.get_area_id() == "area_01" and int(_world.get("_static_bake_generation")) > bake_generation_before + 1)

	# —— 3. HD 路径转发与回退 ——
	_check("HD 开启：area_01 走 HD 像素路径", HDW.handles("area_01"))
	_check("HD 开启：area_02 未出图 → 回退旧绘制", not HDW.handles("area_02"))
	var s_inst := S.new()
	_check("旧场景 painter 静态入口仍可用（回退路径）", s_inst.has_method("paint_static"))

	_gs.call("set_hd_pixel_enabled", false)
	_check("HD 关闭：area_01 回退旧 painter", not HDW.handles("area_01"))
	_check("HD 关闭：is_enabled() 为假", not HdPixel.is_enabled())
	_gs.call("set_hd_pixel_enabled", true)
	_check("HD 重新开启：area_01 回到 HD 路径", HDW.handles("area_01"))

	_finish()
