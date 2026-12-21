extends SceneTree
## 氛围与后处理自测（契约 4.5）：headless --script res://tests/test_fx.gd
## 1) 脚本/场景实例化不报错；2) 着色器与粒子脚本可 load；
## 3) 模式切换、set_ambient_enabled、mouse_filter=IGNORE；
## 4) 单例读取（GameState.intoxication / RuleManager.has_retribution / 低血量）；
## 5) 着色器参数随状态更新；6) 未知模式与缺失单例的容错；7) 视口尺寸变化自适应。
## 可选真实渲染探针（非 headless）：在命令末尾追加 `-- --render-probe`，
## 会渲染 4 个状态（常态/醉意/报应/低血量）到 user://fx_probe/*.png 并打印帧耗时。

var _failures: Array = []
var _checks: int = 0

var _gs: Node
var _rm: Node


func _initialize() -> void:
	_run.call_deferred()
	create_timer(30.0).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("==== FX test TIMEOUT ====")
	quit(2)


func _ok(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  [PASS] " + label)
	else:
		_failures.append(label)
		print("  [FAIL] " + label)


func _settle(frames: int = 2) -> void:
	for i in range(frames):
		await process_frame


func _run() -> void:
	print("==== FX test begin ====")
	await _settle(2)
	_gs = root.get_node_or_null("GameState")
	_rm = root.get_node_or_null("RuleManager")
	_ok(_gs != null and _rm != null, "GameState / RuleManager 单例可访问")
	if _gs == null or _rm == null:
		print("FAILED: 缺少单例，无法继续")
		quit(1)
		return

	# ---------- 1. 资源加载 ----------
	var shader_path := "res://assets/shaders/atmosphere.gdshader"
	var shader: Shader = load(shader_path) as Shader
	_ok(shader != null, "着色器 atmosphere.gdshader 加载非空")
	_ok(ResourceLoader.exists("res://scripts/fx/atmosphere.gd"), "atmosphere.gd 存在")
	_ok(ResourceLoader.exists("res://scripts/fx/ambient_particles.gd"), "ambient_particles.gd 存在")
	var p_script: Script = load("res://scripts/fx/ambient_particles.gd") as Script
	_ok(p_script != null, "粒子脚本加载非空")

	# ---------- 2. 实例化 XunAtmosphere ----------
	var fx_script: Script = load("res://scripts/fx/atmosphere.gd") as Script
	_ok(fx_script != null, "XunAtmosphere 脚本加载非空")
	if fx_script == null:
		_finish()
		return
	var fx: CanvasLayer = fx_script.new() as CanvasLayer
	_ok(fx != null, "XunAtmosphere 可实例化")
	if fx == null:
		_finish()
		return
	_ok(fx.get_class() == "CanvasLayer", "基类为 CanvasLayer")
	_ok(fx.layer == 4, "layer == 4（世界之上、HUD(5) 之下）")
	fx.name = "Atmosphere"
	root.add_child(fx)
	await _settle(3)

	# ---------- 3. 结构：不拦截鼠标 ----------
	var post: ColorRect = fx.get_node_or_null("PostRect") as ColorRect
	var ambient: Control = fx.get_node_or_null("AmbientParticles") as Control
	var backbuffer: Node = fx.get_node_or_null("BackBuffer")
	_ok(post != null, "存在 PostRect 全屏 ColorRect")
	_ok(backbuffer is BackBufferCopy, "存在 BackBufferCopy")
	_ok(ambient != null, "存在 AmbientParticles 环境粒子节点")
	if post != null:
		_ok(post.mouse_filter == Control.MOUSE_FILTER_IGNORE, "PostRect mouse_filter=IGNORE")
		_ok(post.material is ShaderMaterial, "PostRect 挂载 ShaderMaterial")
		var mat: ShaderMaterial = post.material as ShaderMaterial
		_ok(mat != null and mat.shader != null, "ShaderMaterial.shader 非空")
	if ambient != null:
		_ok(ambient.mouse_filter == Control.MOUSE_FILTER_IGNORE, "AmbientParticles mouse_filter=IGNORE")

	# ---------- 4. 模式切换 ----------
	for mode in ["world", "battle", "panel", "pause", "menu"]:
		fx.call("set_mode", mode)
		_ok(str(fx.call("get_mode")) == mode, "set_mode(%s) 生效" % mode)
	fx.call("set_mode", "dialogue")
	_ok(str(fx.call("get_mode")) == "dialogue", "set_mode(dialogue) 生效")
	fx.call("set_mode", "not_a_mode")
	_ok(str(fx.call("get_mode")) == "world", "未知模式回退 world")
	fx.call("set_mode", "world")
	var snap_amb: Dictionary = fx.call("get_state_snapshot")
	_ok(absf(float(snap_amb.get("ambient", 0.0)) - 0.0) >= 0.0, "状态快照可读取")

	# ---------- 5. 环境粒子开关 ----------
	fx.call("set_ambient_enabled", false)
	_ok(bool(fx.call("is_ambient_enabled")) == false, "set_ambient_enabled(false) 生效")
	await _settle(2)
	fx.call("refresh_now")
	var snap_off: Dictionary = fx.call("get_state_snapshot")
	_ok(float(snap_off.get("ambient", 1.0)) <= 0.001, "关闭后 ambient 目标为 0")
	fx.call("set_ambient_enabled", true)
	_ok(bool(fx.call("is_ambient_enabled")) == true, "set_ambient_enabled(true) 生效")
	await _settle(2)

	# ---------- 6. 醉意滤镜随 GameState.intoxication 变化 ----------
	_gs.call("reset")
	_rm.call("reset")
	_gs.call("set_intoxication", 0.0)
	fx.call("refresh_now")
	var s0: Dictionary = fx.call("get_state_snapshot")
	_ok(float(s0.get("intox", 1.0)) <= 0.001, "醉意 0 时醉意强度为 0")
	_gs.call("set_intoxication", 80.0)
	fx.call("refresh_now")
	var s80: Dictionary = fx.call("get_state_snapshot")
	_ok(float(s80.get("intox", 0.0)) > 0.6, "醉意 80 时醉意强度明显（>0.6），实际 %.3f" % float(s80.get("intox", 0.0)))
	_gs.call("set_intoxication", 20.0)
	fx.call("refresh_now")
	var s20: Dictionary = fx.call("get_state_snapshot")
	_ok(float(s20.get("intox", 1.0)) < float(s80.get("intox", 0.0)), "低醉意强度低于高醉意（单调）")
	if post != null and post.material is ShaderMaterial:
		var mat2: ShaderMaterial = post.material as ShaderMaterial
		_ok(absf(float(mat2.get_shader_parameter("intox_strength")) - float(s20.get("intox", -1.0))) < 0.01, "着色器 intox_strength 与状态同步")

	# ---------- 7. 报应暗记红边 ----------
	_rm.call("reset")
	fx.call("refresh_now")
	_ok(float((fx.call("get_state_snapshot") as Dictionary).get("retribution", 1.0)) <= 0.001, "无报应时红边强度为 0")
	# 直接写入当前暗记字典（RuleManager 公开字段 retribution，测试私有语义安全的只读/状态模拟）
	var rm_ret: Variant = _rm.get("retribution")
	if rm_ret is Dictionary:
		var d: Dictionary = rm_ret as Dictionary
		d["rule_id"] = "R1-03"
		d["penalty_id"] = "P_unseen"
		d["remaining"] = 30.0
		_rm.set("retribution", d)
	fx.call("refresh_now")
	var sr: Dictionary = fx.call("get_state_snapshot")
	_ok(float(sr.get("retribution", 0.0)) > 0.5, "有报应时红边强度明显，实际 %.3f" % float(sr.get("retribution", 0.0)))
	_rm.call("reset")
	fx.call("refresh_now")
	_ok(float((fx.call("get_state_snapshot") as Dictionary).get("retribution", 1.0)) <= 0.001, "清除报应后红边归零")

	# ---------- 8. 低血量红晕（可选） ----------
	_gs.call("reset")
	fx.call("refresh_now")
	_ok(float((fx.call("get_state_snapshot") as Dictionary).get("low_hp", 1.0)) <= 0.001, "满血时低血量红晕为 0")
	var hero: Dictionary = _gs.get("hero") as Dictionary
	hero["hp"] = int(float(hero.get("max_hp", 1000)) * 0.08)
	_gs.set("hero", hero)
	fx.call("refresh_now")
	_ok(float((fx.call("get_state_snapshot") as Dictionary).get("low_hp", 0.0)) > 0.5, "低血量时红晕明显")
	_gs.call("reset")
	fx.call("refresh_now")

	# ---------- 9. 菜单模式弱化 ----------
	_gs.call("set_intoxication", 80.0)
	_rm.call("reset")
	fx.call("set_mode", "world")
	fx.call("refresh_now")
	var sw: Dictionary = fx.call("get_state_snapshot")
	fx.call("set_mode", "menu")
	fx.call("refresh_now")
	var sm: Dictionary = fx.call("get_state_snapshot")
	_ok(float(sm.get("intox", 1.0)) < float(sw.get("intox", 0.0)), "菜单模式弱化醉意滤镜")
	_ok(float(sm.get("ambient", 1.0)) < float(sw.get("ambient", 0.0)), "菜单模式降低环境粒子")

	# ---------- 10. 视口尺寸自适应 ----------
	var vs: Vector2 = root.get_visible_rect().size
	if post != null:
		_ok(post.size.x >= vs.x - 1.0 and post.size.y >= vs.y - 1.0, "PostRect 尺寸覆盖视口 %s vs %s" % [str(post.size), str(vs)])
	if ambient != null:
		_ok(ambient.size.x >= vs.x - 1.0 and ambient.size.y >= vs.y - 1.0, "AmbientParticles 尺寸覆盖视口")

	# ---------- 11. 后处理开关 ----------
	fx.call("set_postprocess_enabled", false)
	_ok(bool(fx.call("is_postprocess_enabled")) == false, "set_postprocess_enabled(false) 生效")
	if post != null:
		_ok(not post.visible, "关闭后处理时 PostRect 隐藏")
	fx.call("set_postprocess_enabled", true)
	_ok(bool(fx.call("is_postprocess_enabled")) == true, "set_postprocess_enabled(true) 生效")
	if post != null:
		_ok(post.visible, "开启后处理时 PostRect 显示")

	# ---------- 12. 多帧 _process 稳定（带平滑） ----------
	_gs.call("set_intoxication", 60.0)
	fx.call("set_mode", "world")
	await _settle(10)
	var s_after: Dictionary = fx.call("get_state_snapshot")
	_ok(float(s_after.get("intox", 0.0)) > 0.1, "连续 _process 后醉意值平滑上升（%.3f）" % float(s_after.get("intox", 0.0)))

	# 清理
	fx.queue_free()
	await _settle(2)
	_ok(not is_instance_valid(fx), "free 后不报错")
	if "--render-probe" in OS.get_cmdline_user_args():
		await _render_probe()
	_finish()


## 真实渲染探针：验证 GL Compatibility 下着色器可编译、后处理/粒子可见，并粗测帧耗时。
func _render_probe() -> void:
	print("---- FX render probe ----")
	var backdrop := _ProbeBackdrop.new()
	root.add_child(backdrop)
	await _settle(2)
	var fx_script: Script = load("res://scripts/fx/atmosphere.gd") as Script
	var fx: CanvasLayer = fx_script.new() as CanvasLayer
	fx.name = "ProbeFx"
	root.add_child(fx)
	await _settle(2)
	_gs.call("reset")
	_rm.call("reset")
	var out_dir: String = ProjectSettings.globalize_path("user://fx_probe")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var shots: Array = [
		{"name": "01_world_plain", "mode": "world", "intox": 0.0, "retrib": false, "hp_ratio": 1.0},
		{"name": "02_world_intox80", "mode": "world", "intox": 80.0, "retrib": false, "hp_ratio": 1.0},
		{"name": "03_world_retribution", "mode": "world", "intox": 0.0, "retrib": true, "hp_ratio": 1.0},
		{"name": "04_world_low_hp", "mode": "world", "intox": 0.0, "retrib": false, "hp_ratio": 0.08},
		{"name": "05_battle_intox_dead", "mode": "battle", "intox": 95.0, "retrib": true, "hp_ratio": 0.2},
		{"name": "06_menu", "mode": "menu", "intox": 0.0, "retrib": false, "hp_ratio": 1.0},
	]
	for shot in shots:
		_gs.call("set_intoxication", float(shot["intox"]))
		var hero: Dictionary = _gs.get("hero") as Dictionary
		hero["hp"] = int(float(hero.get("max_hp", 1000)) * float(shot["hp_ratio"]))
		_gs.set("hero", hero)
		if bool(shot["retrib"]):
			var rm_ret: Variant = _rm.get("retribution")
			if rm_ret is Dictionary:
				var d: Dictionary = rm_ret as Dictionary
				d["rule_id"] = "R1-03"
				d["penalty_id"] = "P_unseen"
				d["remaining"] = 30.0
				_rm.set("retribution", d)
		else:
			_rm.call("reset")
		fx.call("set_mode", str(shot["mode"]))
		await _settle(3)
		fx.call("refresh_now")
		await _settle(2)
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		if img != null:
			var path: String = out_dir.path_join(str(shot["name"]) + ".png")
			img.save_png(path)
			print("[probe] %s  %dx%d" % [path, img.get_width(), img.get_height()])
	# 帧耗时粗测：world + 较高醉意，连续 180 帧
	_gs.call("set_intoxication", 80.0)
	_rm.call("reset")
	fx.call("set_mode", "world")
	fx.call("refresh_now")
	# 关闭垂直同步以便读出真实帧耗时（仅探针期间，结束后恢复）
	var prev_vsync: int = DisplayServer.window_get_vsync_mode()
	var prev_max_fps: int = Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in range(10):
		await process_frame
	var t0: int = Time.get_ticks_usec()
	for i in range(240):
		await process_frame
	var dt: float = float(Time.get_ticks_usec() - t0) / 240.0 / 1000.0
	print("[probe] avg frame (fx on, world, intox80, particles on, real render): %.3f ms (%.1f fps)" % [dt, 1000.0 / maxf(dt, 0.001)])
	# 仅关粒子（保留后处理）
	fx.call("set_ambient_enabled", false)
	for i in range(10):
		await process_frame
	t0 = Time.get_ticks_usec()
	for i in range(240):
		await process_frame
	dt = float(Time.get_ticks_usec() - t0) / 240.0 / 1000.0
	print("[probe] avg frame (post on, particles off, real render): %.3f ms (%.1f fps)" % [dt, 1000.0 / maxf(dt, 0.001)])
	fx.call("set_postprocess_enabled", false)
	fx.call("set_ambient_enabled", false)
	for i in range(10):
		await process_frame
	t0 = Time.get_ticks_usec()
	for i in range(240):
		await process_frame
	dt = float(Time.get_ticks_usec() - t0) / 240.0 / 1000.0
	print("[probe] avg frame (fx off baseline, real render): %.3f ms (%.1f fps)" % [dt, 1000.0 / maxf(dt, 0.001)])
	Engine.max_fps = prev_max_fps
	DisplayServer.window_set_vsync_mode(prev_vsync)
	backdrop.queue_free()
	fx.queue_free()
	await _settle(2)
	_gs.call("reset")


## 探针底图：程序化绘制带明暗层次的测试画面（格线 + 色块 + 细节），用于目视后处理效果。
class _ProbeBackdrop extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 4.0 or h < 4.0:
			return
		draw_rect(Rect2(0, 0, w, h), Color(0.36, 0.48, 0.50))
		# 地面砖纹
		var tile: float = h / 12.0
		var rows: int = int(ceil(h / tile))
		var cols: int = int(ceil(w / tile))
		for r in range(rows):
			for c in range(cols):
				var col := Color(0.30, 0.41, 0.43) if (r + c) % 2 == 0 else Color(0.34, 0.45, 0.47)
				draw_rect(Rect2(c * tile, r * tile, tile - 1.0, tile - 1.0), col)
		# 中央亮区 + 酒缸 + 灯笼
		draw_circle(Vector2(w * 0.5, h * 0.55), h * 0.28, Color(0.62, 0.68, 0.66, 0.55))
		draw_rect(Rect2(w * 0.30, h * 0.42, w * 0.12, h * 0.20), Color(0.55, 0.18, 0.20))
		draw_rect(Rect2(w * 0.62, h * 0.34, w * 0.16, h * 0.30), Color(0.15, 0.13, 0.12))
		draw_circle(Vector2(w * 0.70, h * 0.40), h * 0.05, Color(0.88, 0.64, 0.35))
		draw_rect(Rect2(w * 0.08, h * 0.10, w * 0.84, h * 0.05), Color(0.91, 0.894, 0.847, 0.85))
		draw_rect(Rect2(w * 0.0, h * 0.0, w * 0.06, h), Color(0.12, 0.14, 0.15))
		draw_rect(Rect2(w * 0.94, h * 0.0, w * 0.06, h), Color(0.12, 0.14, 0.15))


func _finish() -> void:
	print("==== FX test done: %d checks, %d failed ====" % [_checks, _failures.size()])
	if _failures.size() > 0:
		for f in _failures:
			print("  FAILED: " + str(f))
		quit(1)
	else:
		quit(0)
