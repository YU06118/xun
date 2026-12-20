extends SceneTree
## 60FPS 锁帧验证（只读状态，不改源码）：
## 进入大世界 → 预热 15 帧 → 采样 2 秒平均帧率，打印 `[bench60]` 行；期望 60.0fps。
## 运行（PowerShell 7）：
##   $env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
##   & $godot --path <xun> --rendering-driver opengl3 --resolution 1280x720 --disable-vsync --script res://tests/bench_60fps.gd

var _main: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		print("[bench60] FAILED: main.tscn 无法加载")
		quit(1)
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(1.0).timeout
	_main.call("_on_start_requested")
	await create_timer(0.8).timeout
	for i in 15:
		await process_frame
	var frames: int = 0
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await process_frame
		frames += 1
	var secs: float = float(Time.get_ticks_msec() - t0) / 1000.0
	var fps: float = float(frames) / maxf(0.001, secs)
	print("[bench60] world_idle: %d frames in %.2fs -> %.1f fps (Engine.max_fps=%d, vsync=%d)" % [
		frames, secs, fps, Engine.max_fps, int(DisplayServer.window_get_vsync_mode())])
	quit(0 if fps >= 57.0 else 2)