extends SceneTree
## 《醺》视觉质检：真实渲染全套截图（契约 4.6 / v0.2 画质升级轮）
## 运行（分别跑 720p 与 1080p）：
##   $env:APPDATA="$env:USERPROFILE\AppData\Roaming"
##   $g='D:\Tools\Godot\Godot_v4.8-stable_win64_console.exe'; $x='D:\文档\游戏文件\游戏骨架\xun'
##   & $g --path $x --rendering-driver opengl3 --resolution 1280x720  --script res://tests/capture_visual_shots.gd
##   & $g --path $x --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_visual_shots.gd
## 输出：docs/qa/screenshots_v2/<720|1080>/*.png（目录按实际帧缓冲尺寸自动判定）
## 约束：只截图与读状态，不改任何游戏源码；为获得可控镜头，临时关闭相机平滑并暂停敌人 AI（set_process(false)）。
## 覆盖：主菜单 / 世界开场 / 祠堂·老槐树·土地庙·酒糟池 / 纸条对话 / 饮酒醉意·报应红边 / 大醉重影 /
##       系统面板五页签 / 暂停菜单 / 土地庙消账 / 战斗开场·命中·击杀 / Boss 千面假人横幅（含交手）。

const OUT_ROOT := "res://docs/qa/screenshots_v2"
const BOSS_ID := "boss_01_qianmian"

var _main = null
var _folder: String = "720"
var _shots: Array = []
var _warnings: Array = []
var _fallback_hits: int = 0
var _t0: int = 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	_run.call_deferred()


# ——————————————————————————————— 基础工具

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## 关闭相机平滑，便于定点取景（渲染结果不变）。
func _snap_camera(player) -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam = player.get_node_or_null("Camera")
	if cam != null:
		cam.set("position_smoothing_enabled", false)
		if cam.has_method("reset_smoothing"):
			cam.call("reset_smoothing")


## 定点取景：让相机中心落在 focus（通过 Camera2D.position 相对于玩家的偏移实现）。
func _frame(player, focus: Vector2) -> void:
	if player == null or not is_instance_valid(player):
		return
	var cam = player.get_node_or_null("Camera")
	if cam == null:
		return
	cam.position = focus - player.global_position
	_snap_camera(player)


func _shoot(shot_name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("[shot] FAILED " + shot_name)
		_warnings.append("截图失败：" + shot_name)
		return
	var dir_abs: String = ProjectSettings.globalize_path(OUT_ROOT + "/" + _folder)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(shot_name + ".png")
	var err: int = img.save_png(path)
	if err != OK:
		print("[shot] SAVE ERROR %s err=%d" % [path, err])
		_warnings.append("保存失败：" + shot_name)
		return
	_shots.append(shot_name)
	print("[shot] %s  %dx%d" % [path, img.get_width(), img.get_height()])


## 传送玩家并让相机对准 focus（缺省 = 玩家位置）。
func _teleport(player, pos: Vector2, focus: Vector2 = Vector2.INF, settle: float = 0.45) -> void:
	player.global_position = pos
	if focus != Vector2.INF:
		_frame(player, focus)
	else:
		_frame(player, pos)
	await _wait(settle)


func _fps(tag: String) -> void:
	print("[perf] %s fps=%.1f" % [tag, Engine.get_frames_per_second()])


## 真实帧率采样：统计 seconds 秒内实际渲染帧数（Engine.get_frames_drawn 差值），
## 比 Engine.get_frames_per_second() 的瞬时值更可靠（后者在刚截完图时会被压低）。
func _measure_fps(tag: String, seconds: float = 2.0) -> void:
	var f0: int = Engine.get_frames_drawn()
	var t0: int = Time.get_ticks_msec()
	await create_timer(seconds).timeout
	var frames: int = Engine.get_frames_drawn() - f0
	var dt: float = float(Time.get_ticks_msec() - t0) / 1000.0
	print("[perf] %s avg_fps=%.1f frames=%d over %.2fs" % [tag, float(frames) / maxf(dt, 0.001), frames, dt])


## 朝指定敌人普攻一次（真实 try_attack 路径）。若鼠标方向导致未命中，则调用 BattleManager
## 的真实结算入口补一次（仅截图脚本容错，不重复扣血：只在未命中时走）。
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
		_fallback_hits += 1


# ——————————————————————————————— 主流程

func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		print("[shot] FATAL 无法加载 main.tscn")
		quit(1)
		return
	_main = scene.instantiate()
	root.add_child(_main)
	await _wait(1.3)
	# 判定实际帧缓冲尺寸 → 分目录
	var probe: Image = root.get_texture().get_image()
	if probe != null:
		_folder = "1080" if probe.get_height() >= 1000 else "720"
		print("[shot] root_size=%s buffer=%dx%d folder=%s" % [str(root.size), probe.get_width(), probe.get_height(), _folder])

	var gs = root.get_node_or_null("GameState")
	var rm = root.get_node_or_null("RuleManager")
	var menu = _main.get_node("MainMenu")
	var world = _main.get_node("World")
	var dialogue = _main.get_node("DialogueBox")
	var panel = _main.get_node("SystemPanel")

	# ---------- 01 主菜单 ----------
	await _shoot("01_menu")

	# ---------- 进入世界 ----------
	menu.emit_signal("start_requested")
	await _wait(0.75)
	await _shoot("02_world_start")
	_fps("world")

	var player = world.call("get_player")
	_snap_camera(player)
	# 开场 Toast / 菸劇字幕（5s）自然消失后再拍地标，避免 HUD 遮挡评审
	await _measure_fps("world_idle")
	await _wait(5.7)

	# ---------- 03 祠堂 ----------
	var hall_pos: Vector2 = world.get("_hall_pos")
	await _teleport(player, hall_pos + Vector2(0.0, 70.0), hall_pos + Vector2(0.0, -55.0))
	print("[cap] hall hint=" + str(world.call("get_current_hint")))
	await _shoot("03_world_hall")

	# ---------- 04 老槐树 ----------
	var tree_pos: Vector2 = world.get("_tree_pos")
	await _teleport(player, tree_pos + Vector2(150.0, -130.0), tree_pos + Vector2(10.0, -95.0))
	print("[cap] tree hint=" + str(world.call("get_current_hint")))
	await _shoot("04_world_tree")

	# ---------- 05 土地庙 ----------
	var shrine_pos: Vector2 = world.get("_shrine_pos")
	await _teleport(player, shrine_pos + Vector2(0.0, 65.0), shrine_pos + Vector2(0.0, -46.0))
	print("[cap] shrine hint=" + str(world.call("get_current_hint")))
	await _shoot("05_world_shrine")

	# ---------- 06 纸条对话（村口告示 note_1_01） ----------
	var note_pos: Vector2 = Vector2(940.0, 1150.0)
	for note in world.get("_notes"):
		if str(note.get("note_id", "")) == "note_1_01":
			note_pos = note["pos"]
			break
	await _teleport(player, note_pos + Vector2(0.0, 32.0), Vector2.INF, 0.5)
	print("[cap] note hint=" + str(world.call("get_current_hint")))
	var interacted: bool = bool(world.call("interact"))
	print("[cap] note interact=%s active=%s" % [str(interacted), str(dialogue.call("is_active"))])
	await _wait(0.35)
	dialogue.call("advance")          # 逐字中 → 补全当前行
	await _wait(0.25)
	await _shoot("06_note_dialogue")
	for i in range(8):
		if not bool(dialogue.call("is_active")):
			break
		dialogue.call("advance")
		await _wait(0.3)
	await _wait(0.35)

	# ---------- 07 酒糟池（池面全景取景） ----------
	var pool_center: Vector2 = world.get("_pool_center")
	var wine_pos: Vector2 = world.get("_wine_pos")
	await _teleport(player, wine_pos + Vector2(0.0, 40.0), pool_center + Vector2(0.0, 10.0))
	print("[cap] pool hint=" + str(world.call("get_current_hint")) + " wine_pos=" + str(wine_pos))
	await _shoot("07_world_wine_pool")

	# ---------- 08 饮酒：醉意 + 报应红边 ----------
	var drank: bool = bool(world.call("interact"))
	print("[cap] drink interact=%s" % str(drank))
	await _wait(0.75)
	print("[cap] after drink intox=%s ret=%s" % [str(gs.get("intoxication")), str(rm.call("has_retribution"))])
	await _shoot("08_drink_intox_retribution")

	# ---------- 09 大醉：重影/模糊 + 报应红边（醉意 68 → 大醉档） ----------
	gs.call("set_intoxication", 68.0, false)
	await _wait(1.5)
	print("[cap] intox boosted=%s tier=%s" % [str(gs.get("intoxication")), str(gs.call("intoxication_tier"))])
	await _shoot("09_intox_drunken_blur")

	# ---------- 10~14 系统面板五页签 ----------
	_main.call("_handle_tab")
	await _wait(0.45)
	var tab_names: Array = ["10_panel_attr", "11_panel_quest", "12_panel_achieve", "13_panel_codex", "14_panel_rules"]
	for i in range(tab_names.size()):
		panel.call("set_tab", i)
		await _wait(0.45)
		await _shoot(str(tab_names[i]))
	_main.call("_handle_tab")
	await _wait(0.35)

	# ---------- 15 暂停菜单 ----------
	_main.call("_handle_escape")
	await _wait(0.45)
	await _shoot("15_pause_menu")
	_main.call("_handle_escape")
	await _wait(0.35)

	# ---------- 16 土地庙上香：消账 + 回满 ----------
	await _teleport(player, shrine_pos + Vector2(0.0, 65.0), shrine_pos + Vector2(0.0, -46.0), 0.5)
	var incense: bool = bool(world.call("interact"))
	print("[cap] shrine interact=%s ret=%s" % [str(incense), str(rm.call("has_retribution"))])
	await _wait(0.7)
	await _shoot("16_shrine_incense_cleared")
	# 清醉意，给战斗镜头干净底；等待 Toast/字幕消失与后处理过渡
	gs.call("set_intoxication", 0.0, false)
	await _wait(2.9)

	# ---------- 17 战斗开场（第一场：田埂假人 x3） ----------
	var encounters: Array = world.get("_encounters")
	var enc_pos: Vector2 = encounters[0]["pos"]
	await _teleport(player, enc_pos, Vector2.INF, 0.4)
	await _wait(0.55)
	var battle = _main.get_node("Battle")
	print("[cap] battle active=%s state=%s" % [str(battle.call("is_active")), str(_main.get("_state"))])
	var bplayer = battle.call("get_player")
	_snap_camera(bplayer)
	await _shoot("17_battle_start")
	_fps("battle")
	await _measure_fps("battle_idle", 1.5)
	await _wait(1.2)
	await _measure_fps("battle_idle_late", 2.0)

	# ---------- 18 命中 / 19 击杀（暂停敌人 AI 以获得可控画面） ----------
	var enemies: Array = battle.call("get_enemies")
	print("[cap] enemies=%d" % enemies.size())
	for e in enemies:
		if e != null and is_instance_valid(e):
			e.set_process(false)
	if enemies.size() >= 1:
		var target = enemies[0]
		bplayer.global_position = target.global_position - Vector2(70.0, 0.0)
		_frame(bplayer, bplayer.global_position)
		await _wait(0.4)
		await _attack_enemy(bplayer, battle, target)
		await _shoot("18_battle_hit")
	if enemies.size() >= 2:
		var target2 = enemies[1]
		target2.set("hp", 1)
		bplayer.global_position = target2.global_position - Vector2(70.0, 0.0)
		_frame(bplayer, bplayer.global_position)
		await _wait(0.4)
		await _attack_enemy(bplayer, battle, target2)
		await _shoot("19_battle_kill")
	# 收尾：击杀剩余敌人（真实 take_damage → died → 结算回世界）
	for e in battle.call("get_enemies"):
		if e != null and is_instance_valid(e):
			e.call("take_damage", 999999, Vector2.ZERO)
	await _wait(1.0)
	print("[cap] after battle state=%s active=%s fallback_hits=%d" % [str(_main.get("_state")), str(battle.call("is_active")), _fallback_hits])
	# 等胜利/任务 Toast 消散
	await _wait(4.6)

	# ---------- 20 Boss 千面假人横幅 ----------
	if int(_main.get("_state")) == 1:
		_main.call("_on_battle_requested", {"boss": BOSS_ID, "enemies": [], "area_id": "area_01"})
		await _wait(0.15)
		var bplayer2 = battle.call("get_player")
		bplayer2.global_position = Vector2(520.0, 450.0)
		_frame(bplayer2, bplayer2.global_position)
		await _wait(0.55)
		print("[cap] boss battle active=%s enemies=%d" % [str(battle.call("is_active")), (battle.call("get_enemies") as Array).size()])
		await _shoot("20_boss_banner")
		# ---------- 21 Boss 交手（横幅散去后，暂停 Boss AI 展示造型与命中表现） ----------
		await _wait(2.7)
		var boss = null
		for e in battle.call("get_enemies"):
			if e != null and is_instance_valid(e) and bool(e.get("is_boss")):
				boss = e
				break
		if boss != null:
			boss.set_process(false)
			bplayer2.global_position = boss.global_position - Vector2(80.0, 0.0)
			_frame(bplayer2, bplayer2.global_position)
			await _wait(0.4)
			await _attack_enemy(bplayer2, battle, boss)
			await _shoot("21_boss_hit")
			boss.call("take_damage", 999999, Vector2.ZERO)
			await _wait(1.0)
		else:
			_warnings.append("Boss 节点未找到，21_boss_hit 未截")
	else:
		_warnings.append("战斗结束后未回到 WORLD 状态，Boss 镜头未截")

	print("[shot] DONE folder=%s shots=%d elapsed=%.1fs fallback_hits=%d warnings=%s" % [_folder, _shots.size(), float(Time.get_ticks_msec() - _t0) / 1000.0, _fallback_hits, str(_warnings)])
	quit(0)
