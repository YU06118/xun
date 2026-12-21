## 60FPS 与禁 vsync bench 实测（真实渲染窗口，opengl3，1920×1080）
## 段一：大世界干净空闲，锁 60fps + 垂直同步，采样 ≥120 帧，记录平均 fps 与 p95 帧时（ms）。
## 段二：禁用 vsync、不限帧，大世界采样 2 秒；段三：遭遇战（3×m1_1）采样 2 秒。
## 运行（PowerShell 7）：
##   $env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
##   & $godot --rendering-driver opengl3 --resolution 1920x1080 --path <xun> --script res://tests/bench_60fps.gd

extends SceneTree

var _main: Node = null


func _initialize() -> void:
	# 空闲段：锁 60、开 vsync；bench 段在采样前再解禁
	Engine.max_fps = 60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	_run.call_deferred()


## 采样一段：返回 {frames, secs, fps, p95_ms, max_ms}。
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


func _report(tag: String, sample: Dictionary) -> void:
	print("[bench] %s: %d frames in %.2fs -> %.1f fps, p95=%.2f ms, max=%.2f ms (max_fps=%d, vsync=%d)" % [
		tag, sample["frames"], sample["secs"], sample["fps"], sample["p95_ms"], sample["max_ms"],
		Engine.max_fps, int(DisplayServer.window_get_vsync_mode())])


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		print("[bench] FAILED: main.tscn 无法加载")
		quit(1)
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(1.0).timeout
	_main.call("_on_start_requested")
	await create_timer(0.8).timeout

	# —— 段一：大世界空闲（锁 60 / vsync 开） ——
	for i in 15:
		await process_frame
	var idle: Dictionary = await _sample(2.5)
	_report("world_idle_60", idle)

	# —— 段二：禁 vsync 大世界 bench ——
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 15:
		await process_frame
	var world_bench: Dictionary = await _sample(2.0)
	_report("world_bench_novsync", world_bench)

	# —— 段三：遭遇战 bench ——
	_main.call("_on_battle_requested", {
		"enemies": ["m1_1", "m1_1", "m1_1"],
		"boss": "",
		"area_id": "area_01",
	})
	await create_timer(0.6).timeout
	var battle: Node = _main.get_node_or_null("Battle")
	if battle != null and battle.has_method("get_enemies"):
		for e in battle.get_enemies():
			e.burn_stacks = 3
			e.burn_time = 4.0
	for i in 15:
		await process_frame
	var battle_bench: Dictionary = await _sample(2.0)
	_report("battle_bench_novsync", battle_bench)

	var ok: bool = idle["frames"] >= 120 and idle["fps"] >= 59.0 and idle["p95_ms"] <= 18.0
	print("[bench] RESULT idle_ok=%s (frames=%d fps=%.1f p95=%.2fms)" % [
		str(ok), idle["frames"], idle["fps"], idle["p95_ms"]])
	quit(0 if ok else 2)
