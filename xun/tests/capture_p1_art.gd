extends SceneTree
## P1 第一批成图接入实机截图（真实渲染，非 headless）。
## 运行：godot --path xun --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_p1_art.gd
## 输出：res://docs/qa/hd_pixel/art_*.png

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

	# 1) 主菜单（成图 2.21）
	await _shoot("art_main_menu")

	# 2) 加载页（成图 2.9 暗化背景）
	var menu: Node = _main.get_node("MainMenu")
	menu.emit_signal("start_requested")
	await _wait(0.25)
	var lp: Node = _main.get("_loading_page")
	print("[capture_p1_art] loading visible=", lp != null and (lp as CanvasLayer).visible)
	await _shoot("art_loading")
	_skip_intro()
	await _wait(0.7)

	# 3) 大世界：出生点（主角成图图集 + HUD 头像）
	var world: Node = _main.get_node("World")
	var player: Node2D = world.call("get_player")
	await _shoot("art_world_spawn")

	# 4) 大世界：陈老栓旁（5 名 NPC 成图贴图）
	PlayerTestHelper.force_pos(player, Vector2(940.0, 1120.0))
	await _wait(0.5)
	_dismiss_dialogue()
	await _shoot("art_world_npc")
	PlayerTestHelper.force_pos(player, Vector2(700.0, 1100.0))
	await _wait(0.4)
	_dismiss_dialogue()

	# 5) 战斗：四类普通怪同场
	_main.call("_on_battle_requested", {"area_id": "area_01", "enemies": ["m1_1", "m1_2", "m1_3", "m1_4"], "boss": ""})
	await _wait(0.9)
	var mgr: Node = _main.get("_battle")
	if mgr != null:
		await _wait(0.3)
		await _shoot("art_battle_normal")

		# 6) 普攻挥砍（成图 2.11 剑气 5 帧）
		var bplayer: Node = mgr.get("_player")
		if bplayer != null and bplayer.has_method("try_attack"):
			bplayer.call("try_attack")
			await _wait(0.07)
			await _shoot("art_battle_slash")
			await _wait(0.35)

		# 7) 精英怪 稻草大王
		mgr.call("start_battle", {"area_id": "area_01", "enemies": ["m1_5"], "boss": ""})
		await _wait(0.8)
		await _shoot("art_battle_elite")

		# 8) Boss 千面假人三阶段（成图 2.6 / 2.7 / 2.8）
		mgr.call("start_battle", {"area_id": "area_01", "enemies": [], "boss": "b1"})
		await _wait(0.9)
		var boss: Node = null
		for e in mgr.call("get_enemies"):
			if bool(e.get("is_boss")):
				boss = e
		if boss != null:
			# 等 Boss 从右侧出生点走进场地中段再截，避开右上任务栏/操作提示遮挡
			var waited: float = 0.0
			while waited < 3.0 and (boss as Node2D).global_position.x > 1150.0:
				await _wait(0.1)
				waited += 0.1
			print("[capture_p1_art] boss pos=", (boss as Node2D).global_position, " waited=", waited)
		await _shoot("art_battle_boss_p1")
		if boss != null:
			boss.set("phase", 2)
			await _wait(0.25)
			await _shoot("art_battle_boss_p2")
			boss.set("phase", 3)
			await _wait(0.25)
			await _shoot("art_battle_boss_p3")

	await _wait(0.2)
	print("[capture_p1_art] done")
	quit(0)


class PlayerTestHelper:
	static func force_pos(player: Node, pos: Vector2) -> void:
		if player is Node2D:
			(player as Node2D).global_position = pos