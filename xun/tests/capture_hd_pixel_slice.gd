extends SceneTree
## 高清像素改版实机截图验收（P0 基准 → P1 第一章切片）。
## 运行（真实渲染，非 headless）：
##   godot --path xun --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_hd_pixel_slice.gd
## 输出目录：res://docs/qa/hd_pixel/

const OUT_DIR := "res://docs/qa/hd_pixel"

var _main: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shoot(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("[shot] FAILED " + name)
		return
	var dir_abs: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(name + ".png")
	img.save_png(path)
	print("[shot] %s  %dx%d" % [path, img.get_width(), img.get_height()])


func _skip_intro() -> void:
	# 跳过加载页与序章播片，直接进入大世界（截图为验收世界画面，不校验开场 UI）
	var lp: Node = _main.get("_loading_page")
	if lp != null and lp.has_method("close"):
		lp.call("close")
	if bool(_main.get("_intro_active")):
		_main.call("_finish_intro")


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = scene.instantiate()
	root.add_child(_main)
	await _wait(0.6)
	if root.has_node("YamiSystem"):
		(root.get_node("YamiSystem") as Node).set("forced_roll", 0.99)
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null and gs.has_method("ya_mimi_node"):
		(gs.call("ya_mimi_node") as Dictionary)["ya_mimi_start_met"] = true
	var menu: Node = _main.get_node("MainMenu")
	menu.emit_signal("start_requested")
	await _wait(0.4)
	_skip_intro()
	await _wait(0.8)

	var world: Node = _main.get_node("World")
	var player: Node2D = world.call("get_player")
	# P0：默认出生点大世界截图（白盒平台框应不可见、2 像素网格统一）
	await _shoot("p0_world_spawn")

	# P0：战斗场景截图（zoom 2.0）
	world.emit_signal("battle_requested", {"area_id": "area_01", "enemies": ["m1_1"]})
	await _wait(0.8)
	await _shoot("p0_battle")
	await _wait(0.2)
	print("[capture_hd_pixel_slice] done")
	quit(0)