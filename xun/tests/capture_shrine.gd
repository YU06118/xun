extends SceneTree
## 祠堂三件事（供桌/长明灯/红纸人）与封坛台实机截图（真实渲染，非 headless）。
## 用法：godot --path xun --rendering-driver opengl3 --resolution 1280x720 --script res://tests/capture_shrine.gd

const ART_ROOT := "C:/Users/TDavid/AppData/Local/DoubaoWork/User Data/Default/.doubaowork/agent_mode/workspace/.sessions/38461253024314370/agents/s_000QZoQQKYO/artifacts/shots_final"

const HALL_FRONT := Vector2(1350.0, 560.0)
const SEAL_ALTAR := Vector2(1820.0, 870.0)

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
	var tag := "%dx%d" % [img.get_width(), img.get_height()]
	var dir_abs: String = ProjectSettings.globalize_path(ART_ROOT.path_join(tag))
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(name + ".png")
	img.save_png(path)
	print("[shot] %s  %dx%d" % [path, img.get_width(), img.get_height()])


func _clear_overlays() -> void:
	if bool(_main.get("_intro_active")):
		_main.call("_finish_intro")
	var queue: Array = _main.get("_story_queue")
	if queue != null:
		queue.clear()
	if bool(_main.get("_chapter_story_active")):
		_main.call("_finish_chapter_story")
	else:
		var story: Node = _main.get("_story")
		if story != null and bool(story.call("is_open")):
			story.call("close")
			_main.set("_state", 1)
			var world: Node = _main.get_node_or_null("World")
			if world != null:
				world.call("set_world_active", true)
	var ys: Node = root.get_node_or_null("YamiSystem")
	if ys != null and bool(ys.get("_dialogue_open")):
		ys.call("_close_dialogue")
	var dlg: Node = _main.get("_dialogue")
	if dlg != null and dlg.has_method("hide_box"):
		dlg.call("hide_box")
	if int(_main.get("_state")) == 3:
		_main.call("_on_dialogue_finished")


func _skip_intro() -> void:
	var lp: Node = _main.get("_loading_page")
	if lp != null and lp.has_method("close"):
		lp.call("close")
	if bool(_main.get("_intro_active")):
		_main.call("_finish_intro")


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = scene.instantiate()
	root.add_child(_main)
	await _wait(0.8)
	if root.has_node("YamiSystem"):
		(root.get_node("YamiSystem") as Node).set("forced_roll", 0.99)
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null and gs.has_method("ya_mimi_node"):
		(gs.call("ya_mimi_node") as Dictionary)["ya_mimi_start_met"] = true
	var menu: Node = _main.get_node("MainMenu")
	menu.emit_signal("start_requested")
	await _wait(0.25)
	_skip_intro()
	await _wait(0.7)
	_clear_overlays()

	var world: Node = _main.get_node("World")
	var player: Node2D = world.call("get_player")

	player.global_position = HALL_FRONT + Vector2(70.0, 40.0)
	await _wait(0.5)
	_clear_overlays()
	await _shoot("world_shrine_actions")

	player.global_position = SEAL_ALTAR + Vector2(60.0, 30.0)
	await _wait(0.5)
	_clear_overlays()
	await _shoot("world_seal_altar")

	print("[capture_shrine] done")
	quit(0)
