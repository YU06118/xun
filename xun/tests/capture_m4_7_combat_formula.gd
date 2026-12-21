## M4-7 战斗公式与 CSV 调参 · 真实窗口实机探针（opengl3，1920×1080）
## 流程：主菜单 → 大世界 → 第一处遭遇点开战 → 冻结敌方 AI → 普攻目标若干次，
## 核对伤害生效、飘字出现、0 SCRIPT ERROR；采样空闲 / 战斗 FPS（目标 60）。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_m4_7_combat_formula.gd
## 截图输出：docs/qa/screenshots_m4_7/

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m4_7"
const PROBE_SLOT: int = 4

var _main: Node
var _pass: int = 0
var _fail: int = 0

var _idle_frames: int = 0
var _idle_secs: float = 0.0
var _battle_frames: int = 0
var _battle_secs: float = 0.0
var _phase: String = "boot"

var _t0: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	Engine.max_fps = 60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		print("[m4-7] FATAL 无法加载 main.tscn")
		quit(1)
		return
	_main = scene.instantiate()
	root.add_child(_main)
	_run.call_deferred()


func _process(delta: float) -> bool:
	if _phase == "idle":
		_idle_frames += 1
		_idle_secs += delta
	elif _phase == "battle":
		_battle_frames += 1
		_battle_secs += delta
	return false


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _frame(player: Node, focus: Vector2) -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam := player.get_node_or_null("Camera")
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
		print("[m4-7] FAILED 截图 " + shot_name)
		_fail += 1
		return
	var dir_abs: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(shot_name + ".png")
	var err: int = img.save_png(path)
	if err != OK:
		print("[m4-7] SAVE ERROR %s err=%d" % [path, err])
		_fail += 1
		return
	print("[m4-7] SHOT %s  %dx%d" % [path, img.get_width(), img.get_height()])


func _attack_enemy(player: Node, battle: Node, enemy: Node) -> void:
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
	if ok and is_instance_valid(enemy):
		player.set("_attack_dir", dir)
		battle.call("_on_player_attack_requested", player.global_position, dir,
			int(player.call("get_attack_damage")), 90.0)
		await process_frame


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _run() -> void:
	await _wait(1.3)
	var menu := _main.get_node("MainMenu")
	var world := _main.get_node("World")
	menu.emit_signal("start_requested")
	await _wait(0.9)
	var player: Node = world.call("get_player")
	_frame(player, player.global_position)
	await _wait(5.8)

	# 空闲 FPS 采样（开场世界闲逛状态）
	_phase = "idle"
	await _wait(1.2)
	_phase = ""

	# 走到第一处遭遇点触发战斗
	var encounters: Array = world.get("_encounters")
	var enc_pos: Vector2 = encounters[0]["pos"] if not encounters.is_empty() else Vector2(1400.0, 900.0)
	player.global_position = enc_pos + Vector2(0.0, 62.0)
	_frame(player, enc_pos)
	var battle: Node = _main.get_node("Battle")
	for i in range(20):
		if bool(battle.call("is_active")):
			break
		await _wait(0.1)
	await _wait(0.9)

	var active: bool = bool(battle.call("is_active"))
	_check("战斗已开启", active)
	var bplayer: Node = battle.call("get_player")
	var enemies: Array = battle.call("get_enemies")
	print("[m4-7] battle active=%s enemies=%d" % [str(active), enemies.size()])
	_check("战场敌人数量 ≥1", enemies.size() >= 1)
	if enemies.is_empty():
		_finish()
		return

	# 冻结敌方 AI，避免测试中敌人乱跑/反打
	for e in enemies:
		if e != null and is_instance_valid(e):
			e.set_process(false)

	var target: Node = enemies[0]
	print("[m4-7] target lv=%d atk=%d def=%d weak_wine=%s tags=%s hp=%d" % [
		int(target.get("level")), int(target.get("attack")), int(target.get("defense")),
		str(target.get("weak_wine")), str(target.get("tags")), int(target.get("hp"))])

	bplayer.global_position = target.global_position - Vector2(72.0, 0.0)
	_frame(bplayer, (bplayer.global_position + target.global_position) * 0.5)
	await _wait(0.3)

	_phase = "battle"
	await _shoot("battle_field")

	# 第一击：记录命中前后血量
	var hp_before: int = int(target.get("hp"))
	await _attack_enemy(bplayer, battle, target)
	await _wait(0.15)
	var hp_after: int = int(target.get("hp")) if is_instance_valid(target) else 0
	print("[m4-7] 第一击 hp %d -> %d (dead=%s)" % [hp_before, hp_after, str(not is_instance_valid(target) or bool(target.get("dead")))])
	_check("第一击造成伤害或击杀", hp_after < hp_before or (not is_instance_valid(target)) or bool(target.get("dead")))
	await _shoot("battle_hit_first")

	# 连续补刀（若目标存活），打满 3 次攻击窗口
	for i in range(2):
		if not is_instance_valid(target) or bool(target.get("dead")):
			break
		await _attack_enemy(bplayer, battle, target)
		await _wait(0.15)
	await _wait(0.3)
	await _shoot("battle_hit_after_combo")
	_phase = ""

	_finish()


func _finish() -> void:
	var idle_fps: float = 0.0
	var battle_fps: float = 0.0
	if _idle_secs > 0.001:
		idle_fps = float(_idle_frames) / _idle_secs
	if _battle_secs > 0.001:
		battle_fps = float(_battle_frames) / _battle_secs
	print("[m4-7] idle frames=%d secs=%.2f fps=%.1f" % [_idle_frames, _idle_secs, idle_fps])
	print("[m4-7] battle frames=%d secs=%.2f fps=%.1f" % [_battle_frames, _battle_secs, battle_fps])
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.clear_slot(PROBE_SLOT)
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE elapsed=%.1fs" % [float(Time.get_ticks_msec() - _t0) / 1000.0])
	quit(1 if _fail > 0 else 0)
