## M6 剧情回望 · 真实窗口实机探针（opengl3，1920×1080，真实点击/按键）
## 流程：主菜单 → 大世界 → 暂停 → 剧情回望（卷正文 / 分镜 / 结局三页签截图）→ Esc 关闭回暂停 → 回世界。
## 探针只在内存预置章节完成与一个已触发结局，不写存档槽。
## 运行：xvfb-run -a -s "-screen 0 1920x1080x24" $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m6_story.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m6_story"

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node
var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	Engine.max_fps = 60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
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


func _state() -> int:
	return int(_main.get("_state"))


func _step() -> void:
	var gs := root.get_node_or_null("GameState")
	var overlay: Node = _main.get_node_or_null("StoryOverlay")
	var pause: Node = _main.get_node_or_null("PauseMenu")
	match _stage:
		"boot":
			if _stage_frame >= 30:
				print("STEP[boot] 主菜单就绪 state=%d" % _state())
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame >= 25:
				gs.debug_mode = true
				# 探针预置：八章依次完成，结局触发一个，便于回望页展示已解锁状态
				for ch in ["ch01", "ch02", "ch03", "ch04", "ch05", "ch06", "ch07", "ch08"]:
					gs.story_system.complete_chapter(ch)
				gs.story_system.trigger_ending("ending_wake")
				print("STEP[world] state=%d chapters=%d endings=%d" % [
					_state(), gs.story_system.completed_chapters.size(),
					gs.story_system.triggered_endings.size()])
				_check("大世界进入成功", _state() == 1)
				_next("pause")
		"pause":
			if _stage_frame == 1:
				_main.call("_open_pause")
			if _stage_frame >= 8 and pause != null:
				var story_btn := pause.find_child("StoryButton", true, false)
				_check("暂停菜单「剧情回望」按钮在位", story_btn != null)
				if story_btn != null:
					_click(story_btn)
				_next("story_open")
		"story_open":
			if _stage_frame >= 6 and overlay != null:
				_check("剧情回望层已打开", bool(overlay.call("is_open")))
				_check("状态进入 STORY", _state() == 7)
				_next("tab_chapter")
		"tab_chapter":
			if _stage_frame >= 6:
				_capture("story_tab_chapter")
				overlay.call("_on_tab_pressed", "storyboard")
				_next("tab_storyboard")
		"tab_storyboard":
			if _stage_frame >= 6:
				_capture("story_tab_storyboard")
				overlay.call("_on_tab_pressed", "ending")
				_next("tab_ending")
		"tab_ending":
			if _stage_frame >= 6:
				_capture("story_tab_ending")
				_next("close")
		"close":
			if _stage_frame == 1:
				_key(KEY_ESCAPE, true)
			if _stage_frame == 3:
				_key(KEY_ESCAPE, false)
			if _stage_frame >= 8:
				_check("关闭后回到暂停状态", _state() == 5)
				_capture("story_back_pause")
				_next("resume")
		"resume":
			if _stage_frame == 1:
				_main.call("_on_resume_requested")
			if _stage_frame >= 8:
				_check("已回到大世界", _state() == 1)
				_capture("story_world")
				_next("finish")
		"finish":
			if _stage_frame >= 5:
				_done = true
				_finish()


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _click(btn: Button) -> void:
	if btn == null:
		return
	var rect := btn.get_global_rect()
	var center := rect.get_center()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = center
	down.global_position = center
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = center
	up.global_position = center
	up.pressed = false
	Input.parse_input_event(up)


func _capture(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	var path := SHOT_DIR + "/%s.png" % name
	img.save_png(path)
	print("SHOT ", path)


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
