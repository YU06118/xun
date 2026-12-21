## M6 剧情与分镜真实窗口探针（opengl3，1920×1080）
## 流程：主菜单 → 进入大世界 → 打开剧情回望层 → 卷正文 / 分镜 / 结局三页签截图 →
## 注入满足条件的探针触发「醒」结局 → 结局 CG 演出截图 → Esc 关闭回世界。
## 校验：层可见、正文非空、分镜 44、结局 4、关闭后世界恢复；记录 FPS 与脚本错误。
## 运行：& $G --rendering-driver opengl3 --path . --script res://tests/probe_m6_story.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m6"

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node
var _fps_samples: Array = []


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	if _done:
		return false
	_frame += 1
	_stage_frame += 1
	_fps_samples.append(Engine.get_frames_per_second())
	_step()
	return false


func _state() -> int:
	return int(_main.get("_state"))


func _overlay() -> Node:
	return _main.get_node_or_null("StoryOverlay")


func _step() -> void:
	match _stage:
		"boot":
			if _stage_frame >= 30:
				print("STEP[boot] 主菜单就绪 state=%d" % _state())
				_next("start")
		"start":
			if _stage_frame == 1:
				_main.call("_on_start_requested")
			if _stage_frame >= 30:
				print("STEP[start] 进入大世界 state=%d" % _state())
				_next("open")
		"open":
			if _stage_frame == 1:
				_main.call("open_story_overlay")
			if _stage_frame >= 20:
				var ov := _overlay()
				_check("剧情层已打开", ov != null and bool(ov.get("visible")))
				_check("卷正文载入", ov != null and str(ov.call("body_text")).strip_edges() != "")
				_capture("01_chapter_prologue")
				_next("shots")
		"shots":
			if _stage_frame == 1:
				_overlay().call("show_tab", 1)
			if _stage_frame >= 12:
				var story := root.get_node_or_null("StorySystem")
				_check("分镜共 44 张", story != null and story.storyboards().size() == 44)
				_capture("02_storyboard")
				_next("endings")
		"endings":
			if _stage_frame == 1:
				_overlay().call("show_tab", 2)
			if _stage_frame >= 12:
				var story := root.get_node_or_null("StorySystem")
				_check("结局共 4 条", story != null and story.endings().size() == 4)
				_capture("03_ending_locked")
				_next("unlock")
		"unlock":
			if _stage_frame == 1:
				var story := root.get_node_or_null("StorySystem")
				var trig: Dictionary = story.trigger_ending("ending_wake", {
					"truth_answered": true, "choice": "wake", "origin": "", "clues": [], "affinity": 0.0})
				_check("探针触发「醒」结局", bool(trig.get("ok", false)))
				_overlay().call("show_tab", 2)
			if _stage_frame >= 12:
				_capture("04_ending_unlocked")
				_next("close")
		"close":
			if _stage_frame == 1:
				_key(KEY_ESCAPE, true)
			if _stage_frame == 3:
				_key(KEY_ESCAPE, false)
			if _stage_frame >= 12:
				var ov := _overlay()
				_check("Esc 关闭剧情层", ov == null or not bool(ov.get("visible")))
				_check("回到大世界", _state() == 1)
				_capture("05_back_to_world")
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


func _capture(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	var path := SHOT_DIR + "/%s.png" % name
	img.save_png(path)
	print("SHOT ", path)


func _avg_fps() -> float:
	if _fps_samples.is_empty():
		return 0.0
	var total := 0.0
	for f in _fps_samples:
		total += float(f)
	return total / _fps_samples.size()


var _pass: int = 0
var _fail: int = 0


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("PROBE FPS 平均=%.1f 样本=%d" % [_avg_fps(), _fps_samples.size()])
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
