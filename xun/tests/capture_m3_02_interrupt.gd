extends SceneTree
## M3-2 战斗中饮酒被受击打断截图：白喝提示反馈。
## 运行：
##   $env:APPDATA="$env:USERPROFILE\AppData\Roaming"
##   & $godot --path <xun> --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m3_02_interrupt.gd
## 输出：docs/qa/screenshots_v3/m3_02_battle_interrupt.png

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
	var hud = _main.get_node("Hud")
	menu.emit_signal("start_requested")
	await _wait(0.9)
	var gs = root.get_node_or_null("GameState")

	# 开战
	var battle_config: Dictionary = {"enemies": ["m1_scarecrow"], "boss": "", "area_id": "area_01"}
	_main.call("_on_battle_requested", battle_config)
	await _wait(0.9)
	var battle = _main.get_node("Battle")
	var bplayer = battle.call("get_player")
	gs.wine_slots[0] = {"wine_id": "wine_crude", "count": 2, "cooldown": 0.0}
	hud.call("refresh")
	await _wait(0.3)

	# 饮酒动作中途受击 → 打断白喝
	_main.call("try_drink_slot", 0)
	await _wait(0.15)
	bplayer.call("take_damage", 20, Vector2.ZERO)
	await _wait(0.18)
	await _shoot("m3_02_battle_interrupt")

	print("[m3-02-shot] DONE shots=%d" % _shots.size())
	quit(0)
