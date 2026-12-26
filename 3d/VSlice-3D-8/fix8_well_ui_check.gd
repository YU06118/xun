extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const PrologueSave := preload("res://scripts/PrologueSave.gd")
const RunSave := preload("res://scripts/RunSave.gd")

var main: Node3D = null
var checks: int = 0
var fails: Array[String] = []
var out_dir: String = "export"

func _initialize() -> void:
	_run.call_deferred()

func _check(label: String, cond: bool) -> void:
	checks += 1
	if cond:
		print("  OK  ", label)
	else:
		fails.append(label)
		print("  FAIL", label)

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame

func _key_down(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)

func _key_up(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = false
	Input.parse_input_event(e)

func _shot(name: String) -> void:
	await _frames(3)
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = out_dir + "/" + name + ".png"
	var err: int = img.save_png(path)
	print("     实拍 -> ", path, " err=", err)

func _inside(r: Rect2, vp: Vector2) -> bool:
	return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vp.x + 0.5 and r.end.y <= vp.y + 0.5

func _xz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _run() -> void:
	PrologueSave.clear()
	RunSave.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://export"))
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(5)
	var vp: Vector2 = Vector2(root.size)
	_check("真实窗口 1280×720", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0 and vp.y >= 720.0)
	var pro = main.prologue
	var player = main.player
	var cam: Camera3D = main.camera_rig._camera
	var well_pos: Vector3 = PrologueConfig.WAKE_WELL_POS
	var combined_r: float = GameConfig.WAKE_WELL_COLLISION_RADIUS + GameConfig.WAKE_PLAYER_CAPSULE_RADIUS

	print("--- 1 序章开场跳过→井边出生：玩家在井沿外地面，井与月亮/标签/脚印石在画面内 ---")
	pro.debug_complete_opening()
	await _frames(30)
	_check("井边阶段、出生坐标为(58.3,0,68.2)、朝向-5.8°、落地", pro.phase_name() == "PROLOGUE_WAKE" and player.global_position.distance_to(PrologueConfig.WAKE_SPAWN_POS) < 0.05 and absf(player.global_position.y) < 0.05 and player.is_on_floor() and is_equal_approx(main.camera_rig.yaw, PrologueConfig.WAKE_CAM_YAW_DEG))
	var spawn_dist: float = _xz_dist(player.global_position, well_pos)
	_check("出生点不在井内：中心距%.3fm，胶囊安全距离%.3fm" % [spawn_dist, spawn_dist - combined_r], spawn_dist > combined_r + 1.0 and spawn_dist - combined_r <= 1.5)
	var player_screen: Vector2 = cam.unproject_position(player.global_position + Vector3(0.0, 0.9, 0.0))
	var well_screen: Vector2 = cam.unproject_position(well_pos + Vector3(0.0, 0.9, 0.0))
	_check("玩家与井体均在摄像机视野内（玩家%s，井%s）" % [str(player_screen.snapped(Vector2(1, 1))), str(well_screen.snapped(Vector2(1, 1)))], not cam.is_position_behind(player.global_position) and not cam.is_position_behind(well_pos) and _inside(Rect2(player_screen, Vector2.ZERO), vp) and _inside(Rect2(well_screen, Vector2.ZERO), vp))
	var well_label: Label3D = pro._marker_labels.get("well") as Label3D
	_check("井标签「井 · 井里没有水」可见且锚点在视野内", well_label != null and well_label.visible and well_label.is_visible_in_tree() and well_label.text.contains("井里没有水") and not cam.is_position_behind(well_label.global_position) and _inside(Rect2(cam.unproject_position(well_label.global_position), Vector2.ZERO), vp))
	var stones_ok: bool = true
	var min_stone_gap: float = 999.0
	for i in range(1, 10):
		var stone: MeshInstance3D = main.find_child("WakePathStone%d" % i, true, false) as MeshInstance3D
		if stone == null:
			stones_ok = false
			continue
		var gap: float = _xz_dist(stone.global_position, well_pos) - GameConfig.WAKE_WELL_VISUAL_RADIUS_BOTTOM - 0.58
		min_stone_gap = minf(min_stone_gap, gap)
		if gap < 0.0:
			stones_ok = false
	_check("9 块脚印石绕开井体且不重叠（最小间隙%.2fm）" % min_stone_gap, stones_ok and min_stone_gap > 0.15)
	_check("井边无 F 提示、动作仍锁、慢走倍率不变", main.hud.f_prompt_label.text == "" and not player.actions_enabled and is_equal_approx(player.move_speed_mult, 0.38))
	await _shot("fix8_well_01_spawn")

	print("--- 2 正面推向井体：被实心碰撞挡住，不穿井/不被顶起/不误触 ---")
	player.global_position = Vector3(well_pos.x, 0.0, 68.2)
	player.velocity = Vector3.ZERO
	main.camera_rig.yaw = 0.0
	await _frames(10)
	var z0: float = player.global_position.z
	_key_down(KEY_W)
	var max_y: float = 0.0
	var min_d: float = 999.0
	for i in range(120):
		await physics_frame
		await process_frame
		max_y = maxf(max_y, player.global_position.y)
		min_d = minf(min_d, _xz_dist(player.global_position, well_pos))
	_key_up(KEY_W)
	await _frames(4)
	var p_end: Vector3 = player.global_position
	_check("按住 W 推井：移动后被挡在井外（z %.2f→%.2f，最小中心距%.2fm）" % [z0, p_end.z, min_d], z0 - p_end.z > 0.3 and p_end.z > well_pos.z + 1.0 and min_d >= combined_r - 0.06)
	_check("未穿井、未掉井、未站上井面、未误触自动进村", max_y < 0.08 and player.is_on_floor() and not pro.transition_active and pro.phase_name() == "PROLOGUE_WAKE")
	await _shot("fix8_well_02_blocked")

	print("--- 3 从出生点沿默认朝向慢走绕井→光亮处自动进村 ---")
	player.global_position = PrologueConfig.WAKE_SPAWN_POS
	player.velocity = Vector3.ZERO
	main.camera_rig.yaw = PrologueConfig.WAKE_CAM_YAW_DEG
	pro.wake_elapsed = 0.0
	await _frames(8)
	_key_down(KEY_W)
	var triggered: bool = false
	var min_walk: float = 999.0
	var max_wy: float = 0.0
	var trig_frame: int = -1
	var near_exit_shot: bool = false
	for i in range(900):
		await physics_frame
		await process_frame
		min_walk = minf(min_walk, _xz_dist(player.global_position, well_pos))
		max_wy = maxf(max_wy, player.global_position.y)
		if not near_exit_shot and _xz_dist(player.global_position, PrologueConfig.WAKE_EXIT_POS) < 2.2 and not pro.transition_active:
			near_exit_shot = true
			await _shot("fix8_well_03_near_exit")
		if pro.transition_active:
			triggered = true
			trig_frame = i
			break
	_key_up(KEY_W)
	_check("实际按键慢走绕井到出口自动触发（第%d帧≈%.1fs）" % [trig_frame, float(trig_frame) / 60.0], triggered and trig_frame >= 0 and trig_frame < 750 and pro.transition_active and pro.phase == 2)
	_check("全程贴地、未穿透井体（最小中心距%.2fm、max y=%.3f）" % [min_walk, max_wy], min_walk >= combined_r - 0.06 and max_wy < 0.08)
	await _frames(75)
	pro.tick(0.5)
	_check("过渡完成正常进村（未卡地面/未误触分步）", pro.phase_name() == "VILLAGE_PROLOGUE" and player.global_position.distance_to(GameConfig.PLAYER_SPAWN_POS) < 0.3 and pro.village_step() == 0)

	print("RESULT: %d passed, %d failed" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	PrologueSave.clear()
	RunSave.clear()
	quit(1 if fails.size() > 0 else 0)
