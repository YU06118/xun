extends SceneTree
## P1 核心 HUD 像素样式自查截图（实机渲染，非 headless）。
## 运行：godot --path xun --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_p1_hud.gd

var _hud: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _run() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.call("set_hd_pixel_enabled", true)
	var hud_script: GDScript = load("res://scripts/ui/hud.gd")
	_hud = hud_script.new()
	root.add_child(_hud)
	await _wait(0.5)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img != null:
		var dir := ProjectSettings.globalize_path("res://docs/qa/hd_pixel")
		DirAccess.make_dir_recursive_absolute(dir)
		img.save_png(dir.path_join("p1_hd_hud.png"))
		print("[shot] p1_hd_hud.png %dx%d" % [img.get_width(), img.get_height()])
	else:
		print("[shot] FAILED")
	quit(0)
