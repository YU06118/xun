extends SceneTree
## M3-1 十种酒效果验收截图（只读状态，不改游戏源码）：
##   $env:APPDATA="$env:USERPROFILE\AppData\Roaming"
##   & $godot --path <xun> --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m3_01_wine.gd
## 输出：docs/qa/screenshots_v3/m3_01_wine_effects.png（世界饮酒：buff/醉意/toast）
##       docs/qa/screenshots_v3/m3_01_battle_burn.png（战斗：灼烧层数 + 伤害飘字）

const OUT_DIR := "res://docs/qa/screenshots_v3"

var _main = null
var _shots: Array = []
var _warnings: Array = []
var _t0: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _frame(player, focus: Vector2) -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam = player.get_node_or_null("Camera")
	if cam == null:
		return
	cam.position = focus - player.global_position
	cam.set("position_smoothing_enabled", false)


func _shoot(shot_name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("[m3-shot] FAILED " + shot_name)
		_warnings.append("截图失败：" + shot_name)
		return
	var dir_abs: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(shot_name + ".png")
	var err: int = img.save_png(path)
	if err != OK:
		print("[m3-shot] SAVE ERROR %s err=%d" % [path, err])
		_warnings.append("保存失败：" + shot_name)
		return
	_shots.append(shot_name)
	print("[m3-shot] %s  %dx%d" % [path, img.get_width(), img.get_height()])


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
	var ok: bool = bool(player.call("try_attack"))
	await process_frame
	await process_frame
	var alive: bool = is_instance_valid(enemy)
	if ok and alive:
		player.set("_attack_dir", dir)
		battle.call("_on_player_attack_requested", player.global_position, dir, int(player.call("get_attack_damage")), 90.0)
		await process_frame


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		print("[m3-shot] FATAL 无法加载 main.tscn")
		quit(1)
		return
	_main = scene.instantiate()
	root.add_child(_main)
	await _wait(1.3)
	var menu = _main.get_node("MainMenu")
	var world = _main.get_node("World")
	menu.emit_signal("start_requested")
	await _wait(0.9)
	var player = world.call("get_player")
	_frame(player, player.global_position)
	# 等开场字幕/Toast 自然消散
	await _wait(5.8)

	# 01 世界饮酒：站在酒糟池旁，先后喝下高粱烧（攻 +15%）与烧刀子（下一击 3 层灼烧）
	var encounters: Array = world.get("_encounters")
	var enc_pos: Vector2 = encounters[0]["pos"] if not encounters.is_empty() else Vector2(1400.0, 900.0)
	await _wait(0.3)
	_main.call("_on_drink_wine_requested", "wine_sorghum")
	await _wait(0.35)
	_main.call("_on_drink_wine_requested", "wine_shaodaozi")
	_frame(player, player.global_position)
	await _wait(0.35)
	await _shoot("m3_01_wine_effects")

	# 02 战斗灼烧：走到第一处遭遇点，开战；冻结敌人 AI 后挂灼烧并普攻出伤害飘字
	player.global_position = enc_pos + Vector2(0.0, 62.0)
	_frame(player, enc_pos)
	for i in range(20):
		if bool(_main.get_node("Battle").call("is_active")):
			break
		await _wait(0.1)
	await _wait(0.9)
	var battle = _main.get_node("Battle")
	var bplayer = battle.call("get_player")
	var enemies: Array = battle.call("get_enemies")
	print("[m3-shot] battle active=%s enemies=%d" % [str(battle.call("is_active")), enemies.size()])
	for e in enemies:
		if e != null and is_instance_valid(e):
			e.set_process(false)
	if enemies.size() >= 1:
		var target = enemies[0]
		bplayer.global_position = target.global_position - Vector2(72.0, 0.0)
		_frame(bplayer, (bplayer.global_position + target.global_position) * 0.5)
		await _wait(0.3)
		_main.call("_on_drink_wine_requested", "wine_shaodaozi")
		await _wait(0.2)
		await _attack_enemy(bplayer, battle, target)
		await _wait(0.08)
		print("[m3-shot] burn_stacks=%d" % int(target.get("burn_stacks")))
		await _shoot("m3_01_battle_burn")
	else:
		_warnings.append("战斗敌人未生成")

	print("[m3-shot] DONE shots=%d elapsed=%.1fs warnings=%s" % [_shots.size(), float(Time.get_ticks_msec() - _t0) / 1000.0, str(_warnings)])
	quit(0)
