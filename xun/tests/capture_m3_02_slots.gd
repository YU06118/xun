extends SceneTree
## M3-2 世界内快捷栏 1–4 截图：4 个酒槽（不同数量 / 一个冷却中）+ 喝酒动作特写瞬间。
## 运行：
##   $env:APPDATA="$env:USERPROFILE\AppData\Roaming"
##   & $godot --path <xun> --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m3_02_slots.gd
## 输出：docs/qa/screenshots_v3/m3_02_world_slots.png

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
		print("[m3-02-shot] FAILED " + shot_name)
		return
	var dir_abs: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(shot_name + ".png")
	var err: int = img.save_png(path)
	if err != OK:
		print("[m3-02-shot] SAVE ERROR %s err=%d" % [path, err])
		return
	_shots.append(shot_name)
	print("[m3-02-shot] %s  %dx%d" % [path, img.get_width(), img.get_height()])


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		print("[m3-02-shot] FATAL 无法加载 main.tscn")
		quit(1)
		return
	_main = scene.instantiate()
	root.add_child(_main)
	await _wait(1.2)
	var menu = _main.get_node("MainMenu")
	var world = _main.get_node("World")
	var hud = _main.get_node("Hud")
	menu.emit_signal("start_requested")
	await _wait(0.9)
	var gs = root.get_node_or_null("GameState")

	# 配置 4 槽：不同数量，槽 3 冷却中，槽 4 耗尽
	gs.wine_slots[0] = {"wine_id": "wine_crude", "count": 3, "cooldown": 0.0}
	gs.wine_slots[1] = {"wine_id": "wine_greenplum", "count": 1, "cooldown": 0.0}
	gs.wine_slots[2] = {"wine_id": "wine_sorghum", "count": 2, "cooldown": 1.6}
	gs.wine_slots[3] = {"wine_id": "wine_nverhong", "count": 0, "cooldown": 0.0}
	hud.call("refresh")
	await _wait(0.3)

	var player = world.call("get_player")
	var cam = player.get_node_or_null("Camera")
	if cam != null:
		cam.position = Vector2.ZERO
		cam.set("position_smoothing_enabled", false)

	# 按下 1 饮酒，截动作特写瞬间（0.6s 动作进行到约 0.25s）
	_main.call("try_drink_slot", 0)
	await _wait(0.25)
	await _shoot("m3_02_world_slots")

	print("[m3-02-shot] DONE shots=%d" % _shots.size())
	quit(0)
