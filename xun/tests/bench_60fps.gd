extends SceneTree
## 60FPS 锁帧验证：进入大世界 → 预热 15 帧 → 采样 2 秒平均帧率；
## 再触发一场 3 敌人战斗并挂 3 层灼烧，预热后采样 2 秒。两段都 ≥57fps 才退 0。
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

	# —— 世界 idle 采样 ——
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
	var b_frames: int = 0
	var b_t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - b_t0 < 2000:
		await process_frame
		b_frames += 1
	var b_secs: float = float(Time.get_ticks_msec() - b_t0) / 1000.0
	var b_fps: float = float(b_frames) / maxf(0.001, b_secs)
	print("[bench60] battle_burn: %d frames in %.2fs -> %.1f fps (burn_stacks=3, burn_time=4.0)" % [
		b_frames, b_secs, b_fps])

	# —— 醉生档（intox=90）全屏 shader 采样 ——
	var gs := root.get_node_or_null("GameState")
	if gs != null and gs.has_method("set_intoxication"):
		gs.call("set_intoxication", 90.0)
	for i in 15:
		await process_frame
	var i_frames: int = 0
	var i_t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - i_t0 < 2000:
		await process_frame
		i_frames += 1
	var i_secs: float = float(Time.get_ticks_msec() - i_t0) / 1000.0
	var i_fps: float = float(i_frames) / maxf(0.001, i_secs)
	print("[bench60] intox90: %d frames in %.2fs -> %.1f fps (intoxication=90)" % [
		i_frames, i_secs, i_fps])

	quit(0 if fps >= 57.0 and b_fps >= 57.0 and i_fps >= 57.0 else 2)
