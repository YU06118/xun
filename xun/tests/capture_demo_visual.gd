extends SceneTree
## Demo 序章 + 第一章 美术修复实机截图（真实渲染，非 headless）。
## 用法（两分辨率各跑一次，SHOT_DIR 区分输出目录）：
##   godot --path xun --rendering-driver opengl3 --resolution 1920x1080 \
##         --script res://tests/capture_demo_visual.gd
##   godot --path xun --rendering-driver opengl3 --resolution 1280x720 \
##         --script res://tests/capture_demo_visual.gd
## 输出：SHOT_DIR 下 world_spawn / world_dummy / world_npc / battle_normal /
##       battle_boss_p1 / battle_boss_p2 / battle_boss_p3.png

const ART_ROOT := "C:/Users/TDavid/AppData/Local/DoubaoWork/User Data/Default/.doubaowork/agent_mode/workspace/.sessions/38461253024314370/agents/s_000QZoQQKYO/artifacts/shots_final"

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


## 关闭开场序章 / 题记卡片 / 章节对话，避免遮挡实机画面（仅截图用，不改剧情流程代码）。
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
			_main.set("_state", 1)  # State.WORLD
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

	# 1) 大世界出生点（主角 HD 图集 + HUD 头像 + 世界地块/建筑）
	await _shoot("world_spawn")

	# 2) 训练木桩（独立假人造型，区别于稻草人敌人）
	player.global_position = Vector2(860.0, 1180.0)
	await _wait(0.5)
	_clear_overlays()
	await _shoot("world_dummy")

	# 3) 大世界 NPC 旁
	player.global_position = Vector2(940.0, 1120.0)
	await _wait(0.5)
	_clear_overlays()
	await _shoot("world_npc")

	# 4) 四类普通怪同场
	_main.call("_on_battle_requested", {"area_id": "area_01", "enemies": ["m1_1", "m1_2", "m1_3", "m1_4"], "boss": ""})
	await _wait(0.9)
	var mgr: Node = _main.get("_battle")
	if mgr != null:
		await _wait(0.3)
		var foes: Array = mgr.call("get_enemies")
		print("[shot] normal enemies=", foes.size(), " state=", int(_main.get("_state")))
		for e in foes:
			print("[shot]   enemy ", e.get("enemy_id"), " pos=", (e as Node2D).global_position)
		_clear_overlays()
		await _shoot("battle_normal")

		# 5) Boss 千面假人三阶段
		mgr.call("start_battle", {"area_id": "area_01", "enemies": [], "boss": "b1"})
		await _wait(0.9)
		var boss: Node = null
		for e in mgr.call("get_enemies"):
			if bool(e.get("is_boss")):
				boss = e
		if boss != null:
			var waited: float = 0.0
			while waited < 3.0 and (boss as Node2D).global_position.x > 1150.0:
				await _wait(0.1)
				waited += 0.1
			print("[shot] boss pos=", (boss as Node2D).global_position, " waited=", waited)
		await _shoot("battle_boss_p1")
		if boss != null:
			boss.set("phase", 2)
			await _wait(0.25)
			await _shoot("battle_boss_p2")
			boss.set("phase", 3)
			await _wait(0.25)
			await _shoot("battle_boss_p3")

	await _wait(0.2)
	print("[capture_demo_visual] done")
	quit(0)
