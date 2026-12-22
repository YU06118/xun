## v1.14 战斗规则实机截图探针（xvfb + headless，1920×1080）
## 流程：主菜单 → 大世界 → 取玩家，依次摆拍：
##   1) HUD 格挡值条（3/5 格，格挡姿态）
##   2) 破防喘气：半跪姿态 + 酒气环碎裂 + 喘气状态提示
##   3) 霸体提示标签
## 输出：docs/qa/screenshots_v114/*.png（不入 git）。截图后校验非空白/非单色。
## 运行：xvfb-run -a $G --headless --path . --script res://tests/capture_v114_combat.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_v114"

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node = null
var _pass: int = 0
var _fail: int = 0
var _shots: Array = []


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	Engine.max_fps = 60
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


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _player() -> Node:
	var world := _main.get_node_or_null("World") if _main != null else null
	if world != null and world.has_method("get_player"):
		return world.call("get_player")
	return null


## 关掉开场自动弹出的区域总览 / 系统面板 / 对话 / 雅咪彩蛋，避免遮挡 HUD 与角色。
func _close_overlays() -> void:
	if _main == null:
		return
	for n in ["RegionPanel", "SystemPanel"]:
		var panel := _main.get_node_or_null(n)
		if panel != null and panel.has_method("close"):
			panel.call("close")
	var dlg := _main.get_node_or_null("DialogueBox")
	if dlg != null and dlg.has_method("hide_box"):
		dlg.call("hide_box")
	var yami := root.find_child("YaMimiDialogue", true, false)
	if yami != null and yami.has_method("close"):
		yami.call("close")


func _step() -> void:
	match _stage:
		"boot":
			if _stage_frame >= 30:
				print("STEP[boot] 主菜单就绪")
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame >= 10:
				var p := _player()
				if p != null:
					_check("大世界玩家就位", true)
					_close_overlays()
					_setup_block_gauge(p)
					_next("shot_gauge")
				elif _stage_frame >= 90:
					_check("大世界玩家就位", false)
					_next("finish")
		"shot_gauge":
			if _stage_frame == 1:
				_close_overlays()
			if _stage_frame >= 6:
				_capture("block_gauge")
				var p := _player()
				if p != null:
					_setup_guard_break(p)
				_next("shot_break")
		"shot_break":
			if _stage_frame == 1:
				_close_overlays()
			if _stage_frame >= 6:
				_capture("guard_break")
				var p := _player()
				if p != null:
					_setup_armor(p)
				_next("shot_armor")
		"shot_armor":
			if _stage_frame == 1:
				_close_overlays()
			if _stage_frame >= 6:
				_capture("super_armor")
				_next("finish")
		"finish":
			if _stage_frame >= 5:
				_done = true
				_finish()


func _setup_block_gauge(p: Node) -> void:
	p.guard_break_timer = 0.0
	p._guard_break_fx_timer = 0.0
	p.super_armor_timer = 0.0
	p._armor_dr_taken = 1.0
	p.block_stacks = 3
	p.is_blocking = true
	print("SETUP 格挡值 3/5 格挡姿态")


func _setup_guard_break(p: Node) -> void:
	p.super_armor_timer = 0.0
	p._armor_dr_taken = 1.0
	p.is_blocking = false
	p.block_stacks = 5
	p.guard_break_timer = 2.5
	p._guard_break_fx_timer = 2.5
	print("SETUP 破防喘气 2.5s")


func _setup_armor(p: Node) -> void:
	p.guard_break_timer = 0.0
	p._guard_break_fx_timer = 0.0
	p.block_stacks = 0
	p.is_blocking = false
	p.apply_super_armor(3.0, 0.70)
	print("SETUP 霸体 3s 减伤 30%")


func _capture(name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		_check("截图 " + name + " 有图像", false)
		return
	var dir_abs: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(name + ".png")
	var err: int = img.save_png(path)
	_check("截图 " + name + " 保存成功", err == OK)
	_shots.append({"name": name, "path": path, "img": img})
	print("SHOT ", path)


## 非空白校验：宽高 > 0 且画面存在多种亮度（非纯黑/纯白单色）。
func _verify_shots() -> void:
	for s in _shots:
		var img: Image = s["img"]
		var w: int = img.get_width()
		var h: int = img.get_height()
		var samples: Dictionary = {}
		var step: int = maxi(4, w / 40)
		for x in range(0, w, step):
			for y in range(0, h, step):
				var c: Color = img.get_pixel(x, y)
				var key: int = int(round(c.r * 8.0)) * 64 + int(round(c.g * 8.0)) * 8 + int(round(c.b * 8.0))
				samples[key] = int(samples.get(key, 0)) + 1
		var nonblank: bool = w > 100 and h > 100 and samples.size() >= 3
		_check("截图 " + s["name"] + " 非空白（%dx%d，色调 %d 种）" % [w, h, samples.size()], nonblank)


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	_verify_shots()
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
