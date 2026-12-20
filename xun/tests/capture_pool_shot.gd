extends SceneTree
## 酒糟池水面真实渲染截图（只读状态，不改源码）。
## 按启动分辨率自动命名：
##   1920x1080 -> pool_1080_1.png / pool_1080_2.png（不同时间点看波纹/反光变化）
##   1280x720  -> pool_720.png
## 加 --bench：采样 2 秒世界 idle 平均帧率并打印。
## 运行：
##   godot --path <xun> --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_pool_shot.gd
##   godot --path <xun> --rendering-driver opengl3 --resolution 1280x720 --disable-vsync --script res://tests/capture_pool_shot.gd -- --bench

const SHOT_DIR := "res://docs/qa/screenshots_v3"

var _main: Node = null
var _world: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "main.tscn 可加载")
	if packed == null:
		_finish(1)
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await _frames(4)

	# 进入大世界（走主菜单 start_requested 链路）
	_main.call("_on_start_requested")
	await _frames(3)
	_world = _main.get_node_or_null("World")
	_check(_world != null, "世界节点已创建")
	if _world == null:
		_finish(1)
		return

	var player: Node = _world.call("get_player")
	_check(player != null, "玩家已生成")
	var pool_center: Vector2 = _world.get("_pool_center")
	# 站到池子下方偏后，让池面完整进画面
	player.global_position = pool_center + Vector2(0.0, 90.0)
	var cam := player.get_node_or_null("Camera") as Camera2D
	if cam != null:
		cam.reset_smoothing()
	await create_timer(0.5).timeout
	await _frames(2)

	var h: int = root.get_texture().get_height()
	if h >= 1000:
		await _shoot("pool_1080_1")
		await create_timer(1.6).timeout
		await _shoot("pool_1080_2")
	else:
		await _shoot("pool_720")

	if OS.get_cmdline_user_args().has("--bench"):
		await _bench()

	_finish(0)


func _shoot(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("[shot] FAILED " + name)
		return
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	var path: String = SHOT_DIR.path_join(name + ".png")
	img.save_png(path)
	print("[shot] %s  %dx%d" % [path, img.get_width(), img.get_height()])


func _bench() -> void:
	# 预热
	for i in 20:
		await process_frame
	var frames: int = 0
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await process_frame
		frames += 1
	var secs: float = float(Time.get_ticks_msec() - t0) / 1000.0
	print("[bench] pool @%dx%d: %d frames in %.2fs -> %.1f fps" % [
		root.get_texture().get_width(), root.get_texture().get_height(), frames, secs, float(frames) / maxf(0.001, secs)])


func _check(cond: bool, label: String) -> void:
	if cond:
		print("[ OK ] ", label)
	else:
		print("[FAIL] ", label)
		_finish(1)


func _finish(code: int) -> void:
	quit(code)
