## M7 音频/四语 · 实机截图探针（opengl3，1920×1080）
## 流程：主菜单(简中) → 主菜单(切英文) → 大世界 → 暂停菜单语言项 → 普通战斗。
## 运行：xvfb-run -a -s "-screen 0 1920x1080x24" $G --path <xun> --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m7.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m7"

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	if _done:
		return false
	_frame += 1
	_stage_frame += 1
	_step()
	return false


func _step() -> void:
	match _stage:
		"boot":
			if _stage_frame >= 25:
				_capture("01_menu_zh")
				_next("menu_en")
		"menu_en":
			if _stage_frame == 1:
				var menu: Node = _main.get_node_or_null("MainMenu")
				if menu != null and menu.has_method("_on_language_selected"):
					menu.call("_on_language_selected", 2)  # en_US
			if _stage_frame >= 12:
				_capture("02_menu_en")
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame >= 25:
				_capture("03_world")
				_next("pause")
		"pause":
			if _stage_frame == 1:
				_main.call("_open_pause")
			if _stage_frame >= 14:
				_capture("04_pause_language")
				_main.call("_close_pause")
				_next("battle")
		"battle":
			if _stage_frame == 2:
				_main.call("_on_battle_requested", {"enemies": ["G1"], "boss": "", "area_id": "area_01"})
			if _stage_frame >= 26:
				_capture("05_battle")
				_next("finish")
		"finish":
			if _stage_frame >= 5:
				_done = true
				print("CAPTURE DONE")
				quit(0)


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _capture(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	var path := SHOT_DIR + "/%s.png" % name
	img.save_png(path)
	print("SHOT ", path)
