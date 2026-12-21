## M3c 酿酒面板 fps / bench（真实渲染窗口，opengl3，1920×1080）
## 段一：大世界空闲 + 酿酒面板空闲，锁 60fps / vsync 开，采样帧数、平均 fps、p95 帧时。
## 段二：禁 vsync 不限帧，大世界 / 酿酒面板各采样 2 秒。
## 运行：
##   $env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
##   & $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/bench_m3c.gd

extends SceneTree

var _main: Node = null


func _initialize() -> void:
	Engine.max_fps = 60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	_run.call_deferred()


func _sample(seconds: float) -> Dictionary:
	var frames: int = 0
	var frame_times: Array[float] = []
	var prev_usec: int = Time.get_ticks_usec()
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(seconds * 1000.0):
		await process_frame
		var now_usec: int = Time.get_ticks_usec()
		frame_times.append(float(now_usec - prev_usec) / 1000.0)
		prev_usec = now_usec
		frames += 1
	var secs: float = float(Time.get_ticks_msec() - t0) / 1000.0
	var fps: float = float(frames) / maxf(0.001, secs)
	frame_times.sort()
	var p95: float = 0.0
	var max_ms: float = 0.0
	if not frame_times.is_empty():
		var idx: int = mini(frame_times.size() - 1, int(ceil(0.95 * float(frame_times.size() - 1))))
		p95 = frame_times[idx]
		max_ms = frame_times[-1]
	return {"frames": frames, "secs": secs, "fps": fps, "p95_ms": p95, "max_ms": max_ms}


func _report(tag: String, s: Dictionary) -> void:
	print("[bench] %s: %d frames in %.2fs -> %.1f fps, p95=%.2f ms, max=%.2f ms (max_fps=%d, vsync=%d)" % [
		tag, s["frames"], s["secs"], s["fps"], s["p95_ms"], s["max_ms"],
		Engine.max_fps, int(DisplayServer.window_get_vsync_mode())])


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		print("[bench] FAILED: main.tscn 无法加载")
		quit(1)
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(1.0).timeout
	_main.call("_on_start_requested")
	await create_timer(0.8).timeout

	for i in 15:
		await process_frame
	var world_idle: Dictionary = await _sample(2.5)
	_report("world_idle_60", world_idle)

	# 打开酿酒面板，采样面板空闲
	_main.call("_open_brew")
	await create_timer(0.5).timeout
	var panel_idle: Dictionary = await _sample(1.5)
	_report("brew_panel_idle_60", panel_idle)

	# 禁 vsync bench
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 15:
		await process_frame
	var world_bench: Dictionary = await _sample(2.0)
	_report("world_bench_novsync", world_bench)
	var panel_bench: Dictionary = await _sample(2.0)
	_report("brew_panel_bench_novsync", panel_bench)

	var ok: bool = world_idle["frames"] >= 120 and world_idle["fps"] >= 59.0 and world_idle["p95_ms"] <= 18.0
	print("[bench] RESULT idle_ok=%s (world frames=%d fps=%.1f p95=%.2fms; panel frames=%d fps=%.1f p95=%.2fms)" % [
		str(ok), world_idle["frames"], world_idle["fps"], world_idle["p95_ms"],
		panel_idle["frames"], panel_idle["fps"], panel_idle["p95_ms"]])
	quit(0 if ok else 2)
