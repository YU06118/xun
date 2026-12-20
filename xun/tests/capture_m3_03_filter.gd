extends SceneTree
## M3-3 醉意滤镜截图：①清醒(0) ②醉生(90) 同场景对比 ③滤镜系数 0%（仅边缘提示）。
## 运行：
##   $env:APPDATA="$env:USERPROFILE\AppData\Roaming"
##   & $godot --path <xun> --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m3_03_filter.gd
## 输出：docs/qa/screenshots_v3/m3_03_*.png

const OUT_DIR := "res://docs/qa/screenshots_v3"

var _main = null
var _shots: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shoot(shot_name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("[m3-03-shot] FAILED " + shot_name)
		return
	var dir_abs: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(shot_name + ".png")
	var err: int = img.save_png(path)
	if err != OK:
		print("[m3-03-shot] SAVE ERROR %s err=%d" % [path, err])
		return
	_shots.append(shot_name)
	print("[m3-03-shot] %s  %dx%d" % [path, img.get_width(), img.get_height()])


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		print("[m3-03-shot] FATAL 无法加载 main.tscn")
		quit(1)
		return
	_main = scene.instantiate()
	root.add_child(_main)
	await _wait(1.2)
	var menu = _main.get_node("MainMenu")
	menu.emit_signal("start_requested")
	await _wait(1.0)
	var gs = root.get_node_or_null("GameState")
	var fx = _main.get_node_or_null("Atmosphere")

	# ① 清醒（0）：无醉意滤镜
	gs.call("set_intoxication", 0.0)
	await _wait(0.6)
	await _shoot("m3_03_world_sober")

	# ② 醉生（90）：暖调 + 重影 + 双影满幅
	gs.call("set_intoxication", 90.0)
	await _wait(1.3)
	if fx != null:
		var snap: Dictionary = fx.call("get_state_snapshot")
		print("[m3-03-shot] 醉生快照 intox=%.3f edge=%.3f scale=%.2f" % [snap["intox"], snap["edge"], snap["filter_scale"]])
	await _shoot("m3_03_world_dead_drunk")

	# ③ 滤镜系数 0%：主滤镜（模糊/重影/双影/暖调）关闭，仅保留边缘提示；等主滤镜完全沉降（3s）
	gs.call("set_intox_filter_scale", 0.0)
	await _wait(3.0)
	if fx != null:
		var snap: Dictionary = fx.call("get_state_snapshot")
		print("[m3-03-shot] 系数0 快照 intox=%.3f edge=%.3f scale=%.2f" % [snap["intox"], snap["edge"], snap["filter_scale"]])
	await _shoot("m3_03_filter_zero")

	print("[m3-03-shot] DONE shots=%d" % _shots.size())
	quit(0)
