extends SceneTree
## 60FPS 锁帧验证：进入大世界 → 预热 15 帧 → 采样 2 秒平均帧率；
## 再触发一场 3 敌人战斗并挂 3 层灼烧，预热后采样 2 秒；最后醉生档（intox=90）常驻全屏 shader 采样。
## 不限帧（Engine.max_fps=0）并禁用 vsync，记录每段帧数、平均 fps 与 p95 帧时（ms）。
## 运行（PowerShell 7，真实渲染窗口，不要加 --headless）：
##   $env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
##   & $godot --path <xun> --rendering-driver opengl3 --resolution 1280x720 --disable-vsync --script res://tests/bench_60fps.gd

var _main: Node = null


func _initialize() -> void:
	# 不限帧 + 禁用 vsync，避免引擎/垂直同步封顶导致帧率证据不足
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_run.call_deferred()


## 采样一段：返回 {frames, secs, fps, p95_ms}。帧时用 process_frame 间隔（微秒）。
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
	if not frame_times.is_empty():
		var idx: int = mini(frame_times.size() - 1, int(ceil(0.95 * float(frame_times.size() - 1))))
		p95 = frame_times[idx]
	return {"frames": frames, "secs": secs, "fps": fps, "p95_ms": p95}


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

	# —— 世界 idle 采样 ——
	for i in 15:
		await process_frame
	var world: Dictionary = await _sample(2.0)
	print("[bench60] world_idle: %d frames in %.2fs -> %.1f fps, p95=%.2f ms (max_fps=%d, vsync=%d)" % [
		world["frames"], world["secs"], world["fps"], world["p95_ms"],
		Engine.max_fps, int(DisplayServer.window_get_vsync_mode())])

	# —— 战斗 + 灼烧采样 ——
	_main.call("_on_battle_requested", {
		"enemies": ["m1_scarecrow", "m1_scarecrow", "m1_scarecrow"],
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
	var battle_res: Dictionary = await _sample(2.0)
	print("[bench60] battle_burn: %d frames in %.2fs -> %.1f fps, p95=%.2f ms (burn_stacks=3, burn_time=4.0)" % [
		battle_res["frames"], battle_res["secs"], battle_res["fps"], battle_res["p95_ms"]])

	# —— 醉生档（intox=90）全屏 shader 采样 ——
	var gs := root.get_node_or_null("GameState")
	if gs != null and gs.has_method("set_intoxication"):
		gs.call("set_intoxication", 90.0)
	for i in 15:
		await process_frame
	var drunk: Dictionary = await _sample(2.0)
	print("[bench60] intox90: %d frames in %.2fs -> %.1f fps, p95=%.2f ms (intoxication=90)" % [
		drunk["frames"], drunk["secs"], drunk["fps"], drunk["p95_ms"]])

	var ok: bool = world["fps"] >= 57.0 and battle_res["fps"] >= 57.0 and drunk["fps"] >= 57.0
	ok = ok and world["p95_ms"] <= 20.0 and battle_res["p95_ms"] <= 20.0 and drunk["p95_ms"] <= 20.0
	quit(0 if ok else 2)
