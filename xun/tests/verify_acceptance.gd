extends SceneTree
## 验收脚本（只读状态，不改源码）：
##   1) 失魂真实渲染截图：1080p 下文档 soul_01_active.png（灰屏 + HUD 持续态角标）与 soul_02_cleared.png（土地庙消账后恢复）；
##   2) 帧率采样：常态世界 / 失魂灰屏 / 消账后，各 2 秒均值（加 --bench 才跑）。
## 运行：
##   godot --path <xun> --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/verify_acceptance.gd -- --bench
##   godot --path <xun> --rendering-driver opengl3 --resolution 1280x720 --disable-vsync --script res://tests/verify_acceptance.gd -- --bench

const SHOT_DIR := "res://docs/qa/screenshots_v3"

var _main: Node = null
var _world: Node = null
var _player: Node = null
var _fx: Node = null
var _hud: Node = null
var _rm: Node = null
var _gs: Node = null
var _fails: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _ok(cond: bool, label: String) -> void:
	print(("[ OK ] " if cond else "[FAIL] ") + label)
	if not cond:
		_fails.append(label)


func _nap(player) -> void:
	var cam = player.get_node_or_null("Camera")
	if cam != null:
		cam.set("position_smoothing_enabled", false)
		if cam.has_method("reset_smoothing"):
			cam.call("reset_smoothing")


func _frame(player, focus: Vector2) -> void:
	var cam = player.get_node_or_null("Camera")
	if cam == null:
		return
	cam.position = focus - player.global_position
	_nap(player)


func _shoot(shot_name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("[shot] FAILED " + shot_name)
		_fails.append("截图失败 " + shot_name)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var path: String = ProjectSettings.globalize_path(SHOT_DIR).path_join(shot_name + ".png")
	img.save_png(path)
	print("[shot] %s  %dx%d" % [path, img.get_width(), img.get_height()])


func _bench(tag: String) -> void:
	for i in 15:
		await process_frame
	var frames: int = 0
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await process_frame
		frames += 1
	var secs: float = float(Time.get_ticks_msec() - t0) / 1000.0
	var fps: float = float(frames) / maxf(0.001, secs)
	print("[bench] %s: %d frames in %.2fs -> %.1f fps (Engine.max_fps=%d, vsync=%d)" % [
		tag, frames, secs, fps, Engine.max_fps, int(DisplayServer.window_get_vsync_mode())])


func _snapshot() -> Dictionary:
	if _fx != null and _fx.has_method("get_state_snapshot"):
		return _fx.call("get_state_snapshot")
	return {}


func _hud_state() -> Dictionary:
	if _hud == null:
		return {}
	var ret_label: Label = _hud.get("_ret_label")
	var ret_panel: Control = _hud.get("_ret_panel")
	return {
		"label_visible": ret_label != null and ret_label.visible,
		"label_text": str(ret_label.text) if ret_label != null else "",
		"persistent": bool(ret_panel.get("persistent")) if ret_panel != null else false,
	}


func _run() -> void:
	var bench: bool = OS.get_cmdline_user_args().has("--bench")
	print("[accept] buffer=%dx%d max_fps=%d" % [root.get_texture().get_width(), root.get_texture().get_height(), Engine.max_fps])
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_ok(false, "main.tscn 可加载")
		_finish()
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(1.2).timeout
	_main.call("_on_start_requested")
	await create_timer(0.9).timeout
	_world = _main.get_node_or_null("World")
	_fx = _main.get_node_or_null("Atmosphere")
	_hud = _main.get_node_or_null("Hud")
	_rm = root.get_node_or_null("RuleManager")
	_gs = root.get_node_or_null("GameState")
	_ok(_world != null and _fx != null and _hud != null and _rm != null and _gs != null, "World / Atmosphere / HUD / RuleManager / GameState 就绪")
	if _world == null or _rm == null or _gs == null or _fx == null:
		_finish()
		return
	_player = _world.call("get_player")
	# 取景：酒糟池边木牌 + 阿寿 + 酒糟池水面
	_player.global_position = Vector2(1700.0, 950.0)
	_frame(_player, Vector2(1840.0, 835.0))
	await create_timer(6.2).timeout
	_ok(not bool(_rm.call("has_active_penalty")) and not bool(_rm.call("has_retribution")), "开场干净：无暗记无失魂")
	_ok(_gs.get("intoxication") is float and float(_gs.get("intoxication")) <= 0.01, "开场醉意 0（实际 %.1f）" % float(_gs.get("intoxication")))
	var snap0: Dictionary = _snapshot()
	print("[accept] before: soul_loss=%.3f raw=%s label=%s" % [float(snap0.get("soul_loss", -1.0)), str(snap0.get("raw_soul_loss", "?")), str(_hud_state())])
	if bench:
		await _bench("world_normal")

	# 触发：饮酒违规 → 暗记 → 立即到期爆发
	var intox_before: float = float(_gs.get("intoxication"))
	_ok(bool(_rm.call("report_violation", "R1-03")), "report_violation(R1-03) 叠上暗记")
	var pend: Dictionary = _rm.get("retribution")
	if pend is Dictionary:
		pend["remaining"] = 0.0
		_rm.set("retribution", pend)
	await create_timer(0.8).timeout
	_ok(bool(_rm.call("has_active_penalty")), "暗记到期爆发进入失魂态")
	_ok(str(_rm.call("get_active_penalty_id")) == "P1_haunt", "失魂 penalty_id=P1_haunt")
	_ok(not bool(_rm.call("has_retribution")), "暗记已清空")
	_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.2), "受伤倍率 1.2")
	var intox_after: float = float(_gs.get("intoxication"))
	var intox_gain: float = intox_after - intox_before
	print("[accept] 醉意：%.2f → %.2f（+%.2f，期间自然衰减 4s−1）" % [intox_before, intox_after, intox_gain])
	_ok(intox_gain >= 13.0 and intox_gain <= 15.05, "醉意 +15（实际 +%.2f）" % intox_gain)
	await create_timer(2.8).timeout
	var snap1: Dictionary = _snapshot()
	var hud1: Dictionary = _hud_state()
	print("[accept] active: soul_loss=%.3f raw=%s hud=%s" % [float(snap1.get("soul_loss", -1.0)), str(snap1.get("raw_soul_loss", "?")), str(hud1)])
	_ok(bool(snap1.get("raw_soul_loss", false)) and float(snap1.get("soul_loss", 0.0)) > 0.9, "灰屏到位（soul_loss=%.3f）" % float(snap1.get("soul_loss", -1.0)))
	_ok(bool(hud1.get("label_visible", false)) and bool(hud1.get("persistent", false)) and str(hud1.get("label_text", "")).contains("失魂"), "HUD 持续态角标可见且含「失魂」")
	if bench:
		await _bench("soul_active")
	await _shoot("soul_01_active")

	# 土地庙上香消账
	var shrine_pos: Vector2 = _world.get("_shrine_pos")
	_player.global_position = shrine_pos + Vector2(0.0, 72.0)
	_frame(_player, shrine_pos + Vector2(0.0, -10.0))
	await create_timer(0.6).timeout
	print("[accept] shrine hint=" + str(_world.call("get_current_hint")))
	var intox_pre_clear: float = float(_gs.get("intoxication"))
	var interacted: bool = bool(_world.call("interact"))
	_ok(interacted, "在土地庙按 F（interact()=true）")
	await create_timer(0.4).timeout
	_ok(not bool(_rm.call("has_active_penalty")) and not bool(_rm.call("has_retribution")), "上香后失魂与暗记都已消账")
	_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.0), "消账后受伤倍率回 1.0")
	var intox_post_clear: float = float(_gs.get("intoxication"))
	_ok(intox_post_clear >= intox_pre_clear - 0.6, "消账不回退醉意（上香前 %.2f → 上香后 %.2f，仅自然衰减）" % [intox_pre_clear, intox_post_clear])
	await create_timer(2.6).timeout
	var snap2: Dictionary = _snapshot()
	var hud2: Dictionary = _hud_state()
	print("[accept] cleared: soul_loss=%.3f raw=%s hud=%s" % [float(snap2.get("soul_loss", -1.0)), str(snap2.get("raw_soul_loss", "?")), str(hud2)])
	_ok(not bool(snap2.get("raw_soul_loss", true)) and float(snap2.get("soul_loss", 1.0)) < 0.05, "消账后灰屏恢复（soul_loss=%.3f）" % float(snap2.get("soul_loss", -1.0)))
	_ok(not bool(hud2.get("label_visible", true)) and not bool(hud2.get("persistent", true)), "消账后 HUD 角标隐藏并退出持续态")
	if bench:
		await _bench("soul_cleared")
	# 消账后把镜头留在祠堂/土地庙一带便于看恢复后的原色
	_frame(_player, Vector2(880.0, 820.0))
	await create_timer(0.3).timeout
	await _shoot("soul_02_cleared")
	_finish()


func _finish() -> void:
	print("[accept] DONE fails=%d %s" % [_fails.size(), str(_fails)])
	quit(0 if _fails.is_empty() else 1)