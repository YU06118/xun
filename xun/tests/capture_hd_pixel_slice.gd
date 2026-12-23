extends SceneTree
## 高清像素改版实机截图验收（P0 基准 → P1 第一章切片）。
## 运行（真实渲染，非 headless）：
##   godot --path xun --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_hd_pixel_slice.gd
## 输出目录：res://docs/qa/hd_pixel/
## P0 截图 p0_world_spawn / p0_battle 由 P0 提交产出，本脚本不再覆盖；
## P1 截图：p1_world_spawn / p1_world_hall / p1_battle_m1_1 / p1_battle_slash /
##          p1_battle_m1_2_3 / p1_battle_boss_b1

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


func _dismiss_dialogue() -> void:
	# 区域内的雅咪随机搭话会打断验收截图：若对话打开则收起并恢复世界状态
	var ys: Node = root.get_node_or_null("YamiSystem")
	if ys != null and bool(ys.get("_dialogue_open")):
		ys.call("_close_dialogue")
	var dlg: Node = _main.get("_dialogue")
	if dlg != null and dlg.has_method("hide_box"):
		dlg.call("hide_box")
	if int(_main.get("_state")) == 3:
		_main.call("_on_dialogue_finished")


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

	# —— P1 大世界：出生点（像素地块 + 道具 + 主角待机 + 像素 HUD） ——
	await _shoot("p1_world_spawn")

	# —— P1 大世界：祠堂 / 民房 / 老井地标（HD 静态层建筑像素图） ——
	PlayerTestHelper.force_pos(player, Vector2(1300.0, 480.0))
	await _wait(0.5)
	_dismiss_dialogue()
	await _shoot("p1_world_hall")
	PlayerTestHelper.force_pos(player, Vector2(700.0, 1100.0))
	await _wait(0.4)
	_dismiss_dialogue()

	# —— P1 战斗场：田埂假人 m1_1 ——
	_main.call("_on_battle_requested", {"area_id": "area_01", "enemies": ["m1_1"], "boss": ""})
	await _wait(0.8)
	var mgr: Node = _main.get("_battle")
	if mgr != null:
		await _shoot("p1_battle_m1_1")
		# 普攻挥砍：触发主角攻击，捕捉像素剑气与主角 attack 帧
		var bplayer: Node = mgr.get("_player")
		if bplayer != null and bplayer.has_method("try_attack"):
			bplayer.call("try_attack")
			await _wait(0.06)
			await _shoot("p1_battle_slash")
			await _wait(0.4)
		# —— P1 战斗场：糟池藕鬼 m1_2 + 借皮客 m1_3 ——
		mgr.call("start_battle", {"area_id": "area_01", "enemies": ["m1_2", "m1_3"], "boss": ""})
		await _wait(0.6)
		await _shoot("p1_battle_m1_2_3")
		# —— P1 Boss：千面假人 b1 ——
		mgr.call("start_battle", {"area_id": "area_01", "enemies": [], "boss": "b1"})
		await _wait(0.8)
		await _shoot("p1_battle_boss_b1")

	await _wait(0.2)
	print("[capture_hd_pixel_slice] done")
	quit(0)


class PlayerTestHelper:
	static func force_pos(player: Node, pos: Vector2) -> void:
		if player is Node2D:
			(player as Node2D).global_position = pos