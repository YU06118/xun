extends SceneTree
## 高清屏幕空间文字层验收截图（只读状态，不改游戏源码）：
##   $env:APPDATA="$env:USERPROFILE\AppData\Roaming"
##   & $godot --path <xun> --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_label_shots.gd
## 输出：docs/qa/screenshots_v3/labels_*.png
## 覆盖：大世界 NPC/纸条/酒糟池名牌（ScreenLabels，layer=3）、战斗小怪名牌+血条+伤害飘字、
##       Boss 名牌+血条+血量数字（BattleLabelLayer，layer=5）。

const OUT_DIR := "res://docs/qa/screenshots_v3"
const BOSS_ID := "boss_01_qianmian"

var _main = null
var _shots: Array = []
var _warnings: Array = []
var _t0: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _nap_camera(player) -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam = player.get_node_or_null("Camera")
	if cam != null:
		cam.set("position_smoothing_enabled", false)
		if cam.has_method("reset_smoothing"):
			cam.call("reset_smoothing")


func _frame(player, focus: Vector2) -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam = player.get_node_or_null("Camera")
	if cam == null:
		return
	cam.position = focus - player.global_position
	_nap_camera(player)


func _shoot(shot_name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("[label-shot] FAILED " + shot_name)
		_warnings.append("截图失败：" + shot_name)
		return
	var dir_abs: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(shot_name + ".png")
	var err: int = img.save_png(path)
	if err != OK:
		print("[label-shot] SAVE ERROR %s err=%d" % [path, err])
		_warnings.append("保存失败：" + shot_name)
		return
	_shots.append(shot_name)
	print("[label-shot] %s  %dx%d" % [path, img.get_width(), img.get_height()])


func _teleport(player, pos: Vector2, focus: Vector2, settle: float = 0.5) -> void:
	player.global_position = pos
	_frame(player, focus)
	await _wait(settle)


func _attack_enemy(player, battle, enemy) -> void:
	var dir: Vector2 = (enemy.global_position - player.global_position).normalized()
	if dir.length() < 0.5:
		dir = Vector2.RIGHT
	Input.warp_mouse(Vector2(root.size) * 0.5)
	await process_frame
	await process_frame
	player.set("_facing", dir)
	player.set("_attack_dir", dir)
	player.set("_attack_cooldown", 0.0)
	var hp_before: int = int(enemy.get("hp"))
	var ok: bool = bool(player.call("try_attack"))
	await process_frame
	await process_frame
	var alive: bool = is_instance_valid(enemy)
	var hp_after: int = int(enemy.get("hp")) if alive else 0
	if ok and alive and hp_after >= hp_before:
		player.set("_attack_dir", dir)
		battle.call("_on_player_attack_requested", player.global_position, dir, int(player.call("get_attack_damage")), 90.0)
		await process_frame


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		print("[label-shot] FATAL 无法加载 main.tscn")
		quit(1)
		return
	_main = scene.instantiate()
	root.add_child(_main)
	await _wait(1.3)
	var probe: Image = root.get_texture().get_image()
	if probe != null:
		print("[label-shot] buffer=%dx%d" % [probe.get_width(), probe.get_height()])
	var menu = _main.get_node("MainMenu")
	var world = _main.get_node("World")
	var dialogue = _main.get_node("DialogueBox")
	menu.emit_signal("start_requested")
	await _wait(0.9)
	var player = world.call("get_player")
	_frame(player, player.global_position)
	# 等开场 Toast / 菸劇字幕自然消散
	await _wait(5.8)

	# 01 NPC 名牌：陈老栓（约 780,960）附近取景
	await _teleport(player, Vector2(760.0, 1010.0), Vector2(820.0, 955.0), 0.55)
	print("[label-shot] hint=" + str(world.call("get_current_hint")))
	await _shoot("labels_01_world_npc")

	# 02 纸条名牌：村口告示（940,1150）
	await _teleport(player, Vector2(950.0, 1190.0), Vector2(960.0, 1140.0), 0.55)
	await _shoot("labels_02_world_note")

	# 03 酒糟池边木牌（1690,900）+ 水池
	var pool_center: Vector2 = world.get("_pool_center")
	await _teleport(player, Vector2(1700.0, 950.0), Vector2(1840.0, 835.0), 0.55)
	await _shoot("labels_03_world_pool_sign")

	# 04 遭遇点名牌：第一处田埂假人（开战前）
	var encounters: Array = world.get("_encounters")
	var enc_pos: Vector2 = encounters[0]["pos"]
	await _teleport(player, enc_pos + Vector2(0.0, 62.0), enc_pos + Vector2(0.0, 0.0), 0.3)
	await _shoot("labels_04_world_encounter")

	# 等自动开战
	for i in range(20):
		if bool(_main.get_node("Battle").call("is_active")):
			break
		await _wait(0.1)
	await _wait(0.9)
	var battle = _main.get_node("Battle")
	var bplayer = battle.call("get_player")
	_nap_camera(bplayer)
	var enemies: Array = battle.call("get_enemies")
	print("[label-shot] battle active=%s enemies=%d" % [str(battle.call("is_active")), enemies.size()])
	for e in enemies:
		if e != null and is_instance_valid(e):
			e.set_process(false)
	# 05 小怪名牌 + 受击血条 + 伤害飘字
	if enemies.size() >= 1:
		var target = enemies[0]
		bplayer.global_position = target.global_position - Vector2(72.0, 0.0)
		_frame(bplayer, (bplayer.global_position + target.global_position) * 0.5)
		await _wait(0.45)
		await _attack_enemy(bplayer, battle, target)
		await _wait(0.08)
		await _shoot("labels_05_battle_enemy_plate")
	for e in enemies:
		if e != null and is_instance_valid(e):
			e.call("take_damage", 999999, Vector2.ZERO)
	await _wait(1.1)

	# 06 Boss 名牌 + 血条 + 血量数字
	if int(_main.get("_state")) == 1:
		_main.call("_on_battle_requested", {"boss": BOSS_ID, "enemies": [], "area_id": "area_01"})
		await _wait(0.2)
		var bp2 = battle.call("get_player")
		bp2.global_position = Vector2(520.0, 470.0)
		await _wait(3.0)
		var boss = null
		for e in battle.call("get_enemies"):
			if e != null and is_instance_valid(e) and bool(e.get("is_boss")):
				boss = e
				break
		if boss != null:
			boss.set_process(false)
			bp2.global_position = boss.global_position - Vector2(90.0, 0.0)
			_frame(bp2, (bp2.global_position + boss.global_position) * 0.5 + Vector2(0.0, -30.0))
			await _wait(0.45)
			await _attack_enemy(bp2, battle, boss)
			bp2.global_position = boss.global_position - Vector2(90.0, 0.0)
			_frame(bp2, (bp2.global_position + boss.global_position) * 0.5 + Vector2(0.0, -50.0))
			await process_frame
			await _shoot("labels_06_battle_boss_plate")
			boss.call("take_damage", 999999, Vector2.ZERO)
			await _wait(0.8)
		else:
			_warnings.append("Boss 节点未找到")
	else:
		_warnings.append("战斗结束后未回到 WORLD 状态")

	print("[label-shot] DONE shots=%d elapsed=%.1fs warnings=%s" % [_shots.size(), float(Time.get_ticks_msec() - _t0) / 1000.0, str(_warnings)])
	quit(0)