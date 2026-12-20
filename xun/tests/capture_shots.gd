extends SceneTree
## 渲染截图（集成验证用，非自动化测试）：用真实渲染跑 main.tscn，保存各状态截图。
## 运行：godot --path xun --rendering-driver opengl3 --resolution 1280x720 --script res://tests/capture_shots.gd

const OUT_DIR := "res://docs/qa/screenshots"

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


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = scene.instantiate()
	root.add_child(_main)
	await _wait(0.5)
	await _shoot("01_menu")

	var menu: Node = _main.get_node("MainMenu")
	menu.emit_signal("start_requested")
	await _wait(0.8)
	await _shoot("02_world_start")

	var world: Node = _main.get_node("World")
	var player: Node2D = world.call("get_player")
	# 走到村口告示纸条处并交互
	for note in world.get("_notes"):
		if str(note.get("note_id", "")) == "note_1_01":
			player.global_position = note["pos"] + Vector2(0, 32)
			break
	await _wait(0.4)
	world.call("interact")
	await _wait(0.5)
	await _shoot("03_note_dialogue")

	var dialogue: Node = _main.get_node("DialogueBox")
	for i in range(10):
		if not dialogue.call("is_active"):
			break
		dialogue.call("advance")
		await _wait(0.25)
	await _wait(0.2)

	# 走到酒糟池
	player.global_position = (world.get("_wine_pos") as Vector2) + Vector2(0, 40)
	await _wait(0.5)
	world.call("interact")
	await _wait(0.6)
	await _shoot("04_wine_pool")

	# 打开系统面板（规矩页）
	_main.call("_handle_tab")
	await _wait(0.3)
	var panel: Node = _main.get_node("SystemPanel")
	if panel.has_method("set_tab"):
		panel.call("set_tab", 4)
	await _wait(0.5)
	await _shoot("05_system_panel_rules")
	_main.call("_handle_tab")
	await _wait(0.3)

	# 触发第一场战斗
	var enc_pos: Vector2 = world.get("_encounters")[0]["pos"]
	player.global_position = enc_pos + Vector2(10, 10)
	await _wait(0.6)
	await _shoot("06_battle")

	# 战斗失败/结束后回世界截图略；关闭
	print("[shot] done")
	quit(0)
