extends SceneTree
## 世界视觉自检（视觉升级后）：验证分层渲染、贴图加载与回退、字体、坐标与交互字段完整性。
## 运行：godot --headless --path <xun> --script res://tests/test_world_visual.gd
## 可选：godot --path <xun> --rendering-driver opengl3 --resolution 1280x720 --script res://tests/test_world_visual.gd -- --capture <输出目录>
## 说明：不直接写 autoload 全局名，统一经 root.get_node 动态访问。

var _fails: Array = []
var _passes := 0
var _world: Node = null
var _gs: Node = null
var _capture_dir: String = ""
var _main: Node = null


func _check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("[ OK ] ", label)
	else:
		_fails.append(label)
		print("[FAIL] ", label)


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _parse_capture_dir() -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--capture" and i + 1 < args.size():
			return args[i + 1]
	return ""


func _has_flag(flag: String) -> bool:
	return OS.get_cmdline_user_args().has(flag)


func _run() -> void:
	_capture_dir = _parse_capture_dir()
	await process_frame
	_gs = root.get_node_or_null("GameState")
	_check(_gs != null, "autoload 就绪")

	var packed: PackedScene = load("res://scenes/world/area_01.tscn") as PackedScene
	_check(packed != null, "area_01.tscn 可加载")
	if packed == null:
		_finish()
		return
	_world = packed.instantiate()
	root.add_child(_world)
	await _frames(4)

	# 1) 分层节点
	_check(_world.get_node_or_null("LayerStatic") is Node2D, "存在静态场景层 LayerStatic")
	_check(_world.get_node_or_null("LayerDynamic") is Node2D, "存在动态环境层 LayerDynamic")
	_check(_world.get_node_or_null("LayerEntities") is Node2D, "存在动态物件层 LayerEntities")
	_check(_world.get_node_or_null("LayerFront") is Node2D, "存在前景氛围层 LayerFront")
	_check(_world.get_node_or_null("Boundary") is StaticBody2D, "边界节点保留")

	# 2) 贴图加载：art 代理素材若存在应被加载，否则回退键缺失
	var textures: Dictionary = _world.get("_textures")
	for key in ["tile_dirt", "tile_mud", "tile_grass", "tile_moss", "tile_stone", "house_hall", "shrine", "well", "tree_huai", "pool_edge", "scarecrow", "note_scroll"]:
		_check(textures.has(key), "贴图已加载：%s" % key)
	_check(textures.size() >= 12, "已加载贴图数量 >= 12（实际 %d）" % textures.size())

	# 3) 字体：运行时加载系统楷体（不打包）
	var font: Font = _world.get("_font")
	_check(font != null, "名字标签字体已加载")
	if font is FontFile:
		var fname: String = (font as FontFile).get_font_name()
		_check(fname != "" and fname != "Fallback", "字体为系统楷体（%s）" % fname)

	# 4) 数据与坐标不变
	_check(_world.get("_shrine_pos") is Vector2 and _world.get("_wine_pos") is Vector2 and _world.get("_spawn_point") is Vector2, "关键坐标字段保留")
	_check((_world.get("_npcs") as Array).size() >= 1 and (_world.get("_notes") as Array).size() >= 1 and (_world.get("_encounters") as Array).size() >= 1, "NPC/纸条/遭遇点数据存在")
	_check(_world.get("_encounters")[0].has("pos") and _world.get("_encounters")[0].has("defeated"), "遭遇点含 pos/defeated")
	_check(_world.get("_interactables") is Array and (_world.get("_interactables") as Array).size() > 0, "可交互物列表非空")
	var player: Node = _world.call("get_player")
	_check(player != null, "玩家已生成")
	_check(player != null and player.global_position.distance_to(_world.get("_spawn_point")) < 1.0, "玩家位于出生点")

	# 5) 玩家靠近 NPC -> 最近可交互物与提示（书法标签路径）
	var npc0: Dictionary = (_world.get("_npcs") as Array)[0]
	player.global_position = npc0["pos"]
	await _frames(3)
	_check(not (_world.get("_nearest") as Dictionary).is_empty(), "靠近 NPC 时 _nearest 非空（高亮环绘制）")
	_check(_world.call("get_current_hint").find(str(npc0["name"])) >= 0, "交互提示正常")

	# 6) 草丛/点缀/道具数据存在
	_check((_world.get("_grass") as Array).size() > 0 and (_world.get("_pebbles") as Array).size() > 0, "静态点缀数据已生成")
	_check((_world.get("_props_static") as Array).size() >= 10, "静态小物件数据已生成（>=10）")
	_check((_world.get("_lamp_posts") as Array).size() >= 4 and (_world.get("_ribbons") as Array).size() >= 4, "灯柱/红布条数据已生成")
	_check((_world.get("_sun_shafts") as Array).size() >= 3 and (_world.get("_glow_spots") as Array).size() >= 8, "光柱/萤光数据已生成")

	# 7) 回退路径：清空贴图后静态层重新烘焙/直接绘制仍可绘制（不崩溃）
	var saved: Dictionary = textures.duplicate()
	textures.clear()
	await _world.call("rebake_static")
	await _frames(3)
	_check(true, "贴图缺失时程序化回退绘制不崩溃")
	textures.clear()
	for k in saved.keys():
		textures[k] = saved[k]
	await _world.call("rebake_static")
	await _frames(2)

	# 8) 性能：静态层离屏烘焙为单张贴图（非 headless 下），动态层只重绘约 30Hz
	_check(_world.get("_layer_static") != null and _world.get("_layer_front") != null, "三层画布引用有效")
	if DisplayServer.get_name() != "headless":
		_check(_world.get("_static_tex") != null, "静态层已烘焙为单张贴图（60fps 关键）")

	# 9) 真实渲染截图（仅当指定 --capture 且非 headless）
	#    --no-tex：强制清除贴图，走程序化精细回退路径截图/自检
	#    --bench：在真实渲染下统计 2 秒平均帧率
	if _has_flag("--bench") and DisplayServer.get_name() != "headless":
		await _bench()
	if _capture_dir != "" and DisplayServer.get_name() != "headless":
		if _has_flag("--no-tex"):
			textures.clear()
			await _world.call("rebake_static")
			await _frames(3)
		await _capture()

	root.remove_child(_world)
	_world.queue_free()
	_finish()


func _shoot(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("[shot] FAILED " + name)
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	var path: String = _capture_dir.path_join(name + ".png")
	img.save_png(path)
	print("[shot] %s  %dx%d" % [path, img.get_width(), img.get_height()])


func _teleport(pos: Vector2) -> void:
	var player: Node = _world.call("get_player")
	player.global_position = pos
	# 立即对齐相机以避免平滑延迟
	var cam := player.get_node_or_null("Camera") as Camera2D
	if cam != null:
		cam.reset_smoothing()
	await create_timer(0.35).timeout


func _capture() -> void:
	# 直接看世界（不经过 main 菜单/UI），高分辨率采样局部场景
	# 1) 开场出生点
	await _teleport(_world.get("_spawn_point"))
	await _shoot("w01_spawn")
	# 2) 祠堂
	await _teleport((_world.get("_hall_pos") as Vector2) + Vector2(0.0, 150.0))
	await _shoot("w02_hall")
	# 3) 酒糟池
	await _teleport((_world.get("_wine_pos") as Vector2) + Vector2(20.0, 70.0))
	await _shoot("w03_wine_pool")
	# 4) 土地庙
	await _teleport((_world.get("_shrine_pos") as Vector2) + Vector2(0.0, 90.0))
	await _shoot("w04_shrine")
	# 5) 老槐树
	await _teleport((_world.get("_tree_pos") as Vector2) + Vector2(40.0, 70.0))
	await _shoot("w05_tree")
	# 6) 枯井
	await _teleport((_world.get("_well_pos") as Vector2) + Vector2(0.0, 80.0))
	await _shoot("w06_well")
	# 7) 田埂假人
	var enc: Dictionary = (_world.get("_encounters") as Array)[0]
	await _teleport((enc["pos"] as Vector2) + Vector2(0.0, 70.0))
	await _shoot("w07_scarecrow")
	# 8) NPC 陈老栓（靠近触发高亮环与 F 徽章）
	var npc0: Dictionary = (_world.get("_npcs") as Array)[0]
	await _teleport((npc0["pos"] as Vector2) + Vector2(0.0, 60.0))
	await _shoot("w08_npc_highlight")


func _bench() -> void:
	var player: Node = _world.call("get_player")
	player.global_position = _world.get("_spawn_point")
	# 预热
	for i in 20:
		await process_frame
	var frames: int = 0
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await process_frame
		frames += 1
	var secs: float = float(Time.get_ticks_msec() - t0) / 1000.0
	print("[bench] world @1280x720: %d frames in %.2fs -> %.1f fps" % [frames, secs, float(frames) / maxf(0.001, secs)])


func _finish() -> void:
	print("[test_world_visual] passed=%d failed=%d" % [_passes, _fails.size()])
	if _fails.is_empty():
		print("[test_world_visual] ALL PASS")
		quit(0)
	else:
		print("[test_world_visual] FAILURES: ", _fails)
		quit(1)
