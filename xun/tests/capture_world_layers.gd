extends SceneTree
## 0/1/2 高度层实机截图（真实渲染，非 headless）：主角站上 1 层平台与 2 层平台。
## 用法（非 headless，opengl3）：
##   godot --path xun --rendering-driver opengl3 --resolution 1280x720 \
##         --script res://tests/capture_world_layers.gd
## 输出：ART_ROOT/<res>/world_layer1.png、world_layer2.png

const ART_ROOT := "C:/Users/TDavid/AppData/Local/DoubaoWork/User Data/Default/.doubaowork/agent_mode/workspace/.sessions/38461253024314370/agents/s_000QZoQQKYO/artifacts/shots_final"

# 平台几何（data/world/platforms.csv, area_01/world）
# p_a1_w1: x[1060,1280] y[760,910] 层1(56)
# p_a1_w3: x[1200,1420] y[700,840] 层2(112)
const POS_L1 := Vector2(1170.0, 830.0)
const POS_L2 := Vector2(1310.0, 770.0)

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
	_dismiss_dialogue()


func _dismiss_dialogue() -> void:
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

	# 1) 站上 1 层平台（支撑 56px）
	player.reset_state(POS_L1)
	player.notify_grounded(56.0)
	await _wait(0.5)
	_clear_overlays()
	print("[shot] layer1 player z=", player.z_height, " support=", player.support_height)
	await _shoot("world_layer1")

	# 2) 站上 2 层平台（支撑 112px）
	player.reset_state(POS_L2)
	player.notify_grounded(112.0)
	await _wait(0.5)
	_clear_overlays()
	print("[shot] layer2 player z=", player.z_height, " support=", player.support_height)
	await _shoot("world_layer2")

	print("[capture_world_layers] done")
	quit(0)
