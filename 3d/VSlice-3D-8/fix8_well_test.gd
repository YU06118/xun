extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const PrologueSave := preload("res://scripts/PrologueSave.gd")
const RunSave := preload("res://scripts/RunSave.gd")

var main: Node3D = null
var checks: int = 0
var fails: Array[String] = []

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

func _xz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _arr3_near(a: Variant, b: Array, tol: float = 0.006) -> bool:
	if not (a is Array) or a.size() != 3:
		return false
	for i in range(3):
		if absf(float(a[i]) - float(b[i])) > tol:
			return false
	return true

func _run() -> void:
	PrologueSave.clear()
	RunSave.clear()
	print("=== VSlice-3D-8 序章井体碰撞 / 出生点外移 / 绕井防卡住验收 ===")
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(5)
	var pro = main.prologue
	var player = main.player
	var well_pos: Vector3 = PrologueConfig.WAKE_WELL_POS

	print("--- 1 井体实心碰撞（StaticBody3D + CylinderShape3D，含顶面） ---")
	var wake_area: Node = main.find_child("WakeArea", true, false)
	_check("WakeArea 存在", wake_area != null)
	var well_body: StaticBody3D = wake_area.get_node_or_null("WakeWellCollision") as StaticBody3D if wake_area != null else null
	_check("井体为 StaticBody3D 节点 WakeWellCollision", well_body != null)
	var shape_node: CollisionShape3D = null
	if well_body != null:
		for c in well_body.get_children():
			if c is CollisionShape3D:
				shape_node = c
				break
	_check("井体有 CollisionShape3D 且形状为 CylinderShape3D", shape_node != null and shape_node.shape is CylinderShape3D)
	var cyl: CylinderShape3D = shape_node.shape as CylinderShape3D if shape_node != null else null
	_check("井碰撞半径=%.2f（视觉底半径%.2f，略大防贴边穿模）" % [GameConfig.WAKE_WELL_COLLISION_RADIUS, GameConfig.WAKE_WELL_VISUAL_RADIUS_BOTTOM], cyl != null and is_equal_approx(cyl.radius, GameConfig.WAKE_WELL_COLLISION_RADIUS) and cyl.radius > GameConfig.WAKE_WELL_VISUAL_RADIUS_BOTTOM)
	_check("井碰撞高度=%.2f（视觉井高%.2f/月亮顶1.20，含顶面）" % [GameConfig.WAKE_WELL_COLLISION_HEIGHT, GameConfig.WAKE_WELL_VISUAL_HEIGHT], cyl != null and is_equal_approx(cyl.height, GameConfig.WAKE_WELL_COLLISION_HEIGHT) and cyl.height >= 1.2)
	var expect_col_center := well_pos + Vector3(0.0, GameConfig.WAKE_WELL_COLLISION_HEIGHT * 0.5, 0.0)
	_check("井碰撞中心与井中心一致、底面落地顶面封口", well_body != null and well_body.position.distance_to(expect_col_center) < 0.001 and is_equal_approx(well_body.position.y - cyl.height * 0.5, 0.0))
	_check("井碰撞在 WORLD 层（玩家 mask 可碰撞）", well_body != null and (well_body.collision_layer & GameConfig.LAYER_WORLD) != 0 and (player.collision_mask & GameConfig.LAYER_WORLD) != 0)
	_check("井体未连接 body_entered（不触发自动弹框/传送）", well_body != null and well_body.get_signal_connection_list("body_entered").is_empty())
	var well_mesh: MeshInstance3D = wake_area.get_node_or_null("WakeWellMesh") as MeshInstance3D if wake_area != null else null
	var visual_ok: bool = well_mesh != null and well_mesh.mesh is CylinderMesh and is_equal_approx(well_mesh.mesh.top_radius, GameConfig.WAKE_WELL_VISUAL_RADIUS_TOP) and is_equal_approx(well_mesh.mesh.bottom_radius, GameConfig.WAKE_WELL_VISUAL_RADIUS_BOTTOM) and is_equal_approx(well_mesh.mesh.height, GameConfig.WAKE_WELL_VISUAL_HEIGHT)
	_check("视觉效果与碰撞共用同一组参数且中心对齐", visual_ok and is_equal_approx(well_mesh.position.y, GameConfig.WAKE_WELL_VISUAL_HEIGHT * 0.5))
	var floor_body: StaticBody3D = null
	for c in wake_area.get_children():
		if c is StaticBody3D and c.name != "WakeWellCollision" and is_equal_approx(c.position.y, -0.2):
			floor_body = c
			break
	_check("井边地面碰撞仍完整（地板+四面墙，未改动作锁/边界）", floor_body != null and floor_body.get_child_count() >= 2 and player.bounds_center.distance_to(PrologueConfig.WAKE_CENTER) < 0.001 and is_equal_approx(player.bounds_half.x, PrologueConfig.WAKE_BOUNDS_HALF.x) and is_equal_approx(player.bounds_half.y, PrologueConfig.WAKE_BOUNDS_HALF.y))

	print("--- 2 出生点外移到井沿外地面：安全距离/朝向/不重叠 ---")
	pro.debug_complete_opening()
	await _frames(20)
	_check("开场后进入井边阶段且从新出生点开始", pro.phase_name() == "PROLOGUE_WAKE" and player.global_position.distance_to(PrologueConfig.WAKE_SPAWN_POS) < 0.05)
	_check("玩家已落地（y≈0，不在井内/不悬空）", player.is_on_floor() and absf(player.global_position.y) < 0.05)
	var center_dist: float = _xz_dist(player.global_position, well_pos)
	var capsule_clearance: float = center_dist - GameConfig.WAKE_WELL_COLLISION_RADIUS - GameConfig.WAKE_PLAYER_CAPSULE_RADIUS
	var edge_clearance: float = center_dist - GameConfig.WAKE_WELL_COLLISION_RADIUS
	_check("出生点不在井碰撞体内（中心距%.3fm > 半径+胶囊%.2fm）" % [center_dist, GameConfig.WAKE_WELL_COLLISION_RADIUS + GameConfig.WAKE_PLAYER_CAPSULE_RADIUS], center_dist > GameConfig.WAKE_WELL_COLLISION_RADIUS + GameConfig.WAKE_PLAYER_CAPSULE_RADIUS)
	_check("出生胶囊与井碰撞安全距离 %.3fm 在 1.0~1.5m 内" % capsule_clearance, capsule_clearance >= GameConfig.WAKE_SPAWN_WELL_CLEARANCE_MIN and capsule_clearance <= GameConfig.WAKE_SPAWN_WELL_CLEARANCE_MAX and edge_clearance >= 1.0)
	_check("出生点与井中心水平距离≥1.0m 且朝向=-5.8°（面向光亮处，井在右前方）", is_equal_approx(PrologueConfig.WAKE_SPAWN_POS.z, 68.2) and is_equal_approx(PrologueConfig.WAKE_SPAWN_POS.x, 58.3) and is_equal_approx(PrologueConfig.WAKE_SPAWN_YAW_DEG, -5.8) and is_equal_approx(main.camera_rig.yaw, PrologueConfig.WAKE_CAM_YAW_DEG))
	var fwd: Vector3 = main.camera_rig.horizontal_forward()
	_check("出生朝向朝北偏东（朝向出口光亮处）", fwd.z < -0.95 and fwd.x > 0.0 and _xz_dist(PrologueConfig.WAKE_SPAWN_POS + fwd, PrologueConfig.WAKE_EXIT_POS) < _xz_dist(PrologueConfig.WAKE_SPAWN_POS, PrologueConfig.WAKE_EXIT_POS))
	_check("出生点坐标在井边活动边界内且远离南墙", absf(PrologueConfig.WAKE_SPAWN_POS.x - PrologueConfig.WAKE_CENTER.x) < PrologueConfig.WAKE_BOUNDS_HALF.x - 0.2 and PrologueConfig.WAKE_SPAWN_POS.z - PrologueConfig.WAKE_CENTER.z < PrologueConfig.WAKE_BOUNDS_HALF.y - 0.2 and PrologueConfig.WAKE_CENTER.z + 9.5 - 0.3 - PrologueConfig.WAKE_SPAWN_POS.z > GameConfig.WAKE_PLAYER_CAPSULE_RADIUS + 0.2)
	_check("出生点与出口距离 14~18m 且=%.2fm" % PrologueConfig.WAKE_SPAWN_EXIT_DISTANCE, PrologueConfig.WAKE_SPAWN_POS.distance_to(PrologueConfig.WAKE_EXIT_POS) >= 14.0 and PrologueConfig.WAKE_SPAWN_POS.distance_to(PrologueConfig.WAKE_EXIT_POS) <= 18.0 and absf(PrologueConfig.WAKE_SPAWN_POS.distance_to(PrologueConfig.WAKE_EXIT_POS) - PrologueConfig.WAKE_SPAWN_EXIT_DISTANCE) < 0.02)
	_check("未改慢走倍率/动作锁/自动进村触发圈与缓冲", is_equal_approx(GameConfig.PROLOGUE_WAKE_MOVE_MULT, 0.38) and is_equal_approx(player.move_speed_mult, 0.38) and not player.actions_enabled and is_equal_approx(PrologueConfig.WAKE_TRIGGER_RADIUS, 1.5) and is_equal_approx(PrologueConfig.WAKE_WAKEUP_BUFFER, 0.5) and PrologueConfig.WAKE_F_INTERACT == false)
	await _frames(30)
	_check("出生点静置不误触自动进村、无 F 提示", not pro.transition_active and pro.phase_name() == "PROLOGUE_WAKE" and main.hud.f_prompt_label.text == "")

	print("--- 3 不可穿井、不可掉井、不可站上井面 ---")
	player.global_position = Vector3(well_pos.x, 0.0, 68.2)
	player.velocity = Vector3.ZERO
	main.camera_rig.yaw = 0.0
	await _frames(8)
	var push_start_z: float = player.global_position.z
	_key_down(KEY_W)
	var max_push_y: float = 0.0
	var min_push_dist: float = 999.0
	for i in range(120):
		await physics_frame
		await process_frame
		max_push_y = maxf(max_push_y, player.global_position.y)
		min_push_dist = minf(min_push_dist, _xz_dist(player.global_position, well_pos))
	_key_up(KEY_W)
	await _frames(3)
	var push_end: Vector3 = player.global_position
	var combined_r: float = GameConfig.WAKE_WELL_COLLISION_RADIUS + GameConfig.WAKE_PLAYER_CAPSULE_RADIUS
	_check("正面直推井体确实移动后被挡住（z %.2f→%.2f）" % [push_start_z, push_end.z], push_start_z - push_end.z > 0.3 and push_end.z > well_pos.z)
	_check("全程未进入井碰撞体（最小中心距%.3fm ≥ %.2fm）" % [min_push_dist, combined_r], min_push_dist >= combined_r - 0.06)
	_check("未穿过井到北侧（z 始终 > 井中心 z+1.0）", push_end.z > well_pos.z + 1.0)
	_check("全程贴地未被顶起/站上井面（max y=%.3f < 0.08）" % max_push_y, max_push_y < 0.08 and player.is_on_floor())
	var jump_before: float = player.global_position.y
	_key_down(KEY_SPACE)
	await _frames(20)
	_key_up(KEY_SPACE)
	_check("井边动作锁仍生效：按 Space 不跳上井面", not player.actions_enabled and not player.jump_requested and absf(player.global_position.y - jump_before) < 0.06 and _xz_dist(player.global_position, well_pos) >= combined_r - 0.06)

	print("--- 4 从出生点沿井外侧慢走到光亮处自动进村（不卡井/不卡地面/不误触） ---")
	player.global_position = PrologueConfig.WAKE_SPAWN_POS
	player.velocity = Vector3.ZERO
	main.camera_rig.yaw = PrologueConfig.WAKE_CAM_YAW_DEG
	pro.wake_elapsed = 0.0
	await _frames(6)
	_check("回到出生点仍在井边且未触发", pro.phase_name() == "PROLOGUE_WAKE" and not pro.transition_active)
	_key_down(KEY_W)
	var triggered: bool = false
	var min_walk_dist: float = 999.0
	var max_walk_y: float = 0.0
	var trigger_frame: int = -1
	var trigger_pos: Vector3 = Vector3.ZERO
	for i in range(900):
		await physics_frame
		await process_frame
		min_walk_dist = minf(min_walk_dist, _xz_dist(player.global_position, well_pos))
		max_walk_y = maxf(max_walk_y, player.global_position.y)
		if pro.transition_active:
			triggered = true
			trigger_frame = i
			trigger_pos = player.global_position
			break
	_key_up(KEY_W)
	_check("按住 W 沿默认朝向前进，绕井外侧自动触发进村（第%d帧≈%.1fs）" % [trigger_frame, float(trigger_frame) / 60.0], triggered and trigger_frame >= 0 and trigger_frame < 750 and pro.phase == 2 and pro.transition_active)
	_check("行走全程未穿透井体（最小中心距%.3fm ≥ %.2fm）" % [min_walk_dist, combined_r], min_walk_dist >= combined_r - 0.06 and min_walk_dist < 2.2)
	_check("行走全程贴地未掉出地板/未站上井面（max y=%.3f）" % max_walk_y, max_walk_y < 0.08 and trigger_pos.y < 0.08)
	_check("触发位置在出口触发圈内（距出口%.2fm ≤ 1.5m）" % _xz_dist(trigger_pos, PrologueConfig.WAKE_EXIT_POS), _xz_dist(trigger_pos, PrologueConfig.WAKE_EXIT_POS) <= PrologueConfig.WAKE_TRIGGER_RADIUS + 0.05)
	_check("渐进引导三句随行走推进", pro._wake_guide_index >= 2)
	_check("自动触发后锁操作与相机（原语义未改）", player.controls_locked and pro.camera_input_locked and main.camera_rig.input_locked)
	await _frames(70)
	pro.tick(0.5)
	_check("过渡完成自动进入村口并回古村边界", pro.phase_name() == "VILLAGE_PROLOGUE" and player.global_position.distance_to(GameConfig.PLAYER_SPAWN_POS) < 0.3 and is_equal_approx(player.bounds_half.x, GameConfig.BOUNDARY_X))

	print("--- 5 Hy 字段与 F10 layout.json 同步 ---")
	var wh: Dictionary = pro.get_hooks()
	var info: Dictionary = pro.get_wake_well_info()
	_check("Prologue hooks 含出生点新坐标/朝向/井碰撞中心/半径/高度/标签位置", _arr3_near(wh.get("wake_spawn_pos", []), [58.3, 0.0, 68.2]) and is_equal_approx(float(wh.get("wake_spawn_yaw_deg", 0.0)), -5.8) and wh.get("wake_well_collision_radius", 0.0) == 1.45 and wh.get("wake_well_collision_height", 0.0) == 1.25 and wh.get("wake_well_collision_center", []).size() == 3 and wh.get("wake_well_label_pos", []).size() == 3)
	_check("井碰撞中心=(60,0.625,65.6)、标签位置=(60.0,2.1,65.6)", _arr3_near(info.get("collision_center", []), [60.0, 0.625, 65.6]) and _arr3_near(info.get("label_pos", []), [60.0, 2.1, 65.6]) and _arr3_near(info.get("well_pos", []), [60.0, 0.0, 65.6]))
	_check("安全距离字段在 1.0~1.5 内且与出生点一致", absf(float(info.get("spawn_well_capsule_clearance", 0.0)) - capsule_clearance) < 0.01 and float(info.get("spawn_well_capsule_clearance", 0.0)) >= 1.0 and float(info.get("spawn_well_capsule_clearance", 0.0)) <= 1.5 and info.get("spawn_forward", []).size() == 3)
	var ui_hooks: Dictionary = main.get_ui_hooks()
	_check("Main.get_ui_hooks().wake_well 同步", ui_hooks.has("wake_well") and ui_hooks.get("wake_well", {}).get("collision_radius", 0.0) == 1.45 and _arr3_near(ui_hooks.get("wake_well", {}).get("spawn_pos", []), [58.3, 0.0, 68.2]))
	var exp: Dictionary = main.export_ue_snapshot()
	_check("F10 导出成功", bool(exp.get("layout", {}).get("ok", false)))
	var layout_path: String = str(exp.get("layout", {}).get("path", ""))
	var layout: Dictionary = {}
	if layout_path != "" and FileAccess.file_exists(layout_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(layout_path))
		if typeof(parsed) == TYPE_DICTIONARY:
			layout = parsed
	var wake: Dictionary = layout.get("flow", {}).get("prologue", {}).get("wake", {})
	_check("layout.json flow.prologue.wake 含井体中心/半径/高度/出生点/朝向/标签位置", wake.get("spawn_pos", []) == [58.3, 0.0, 68.2] and absf(float(wake.get("spawn_yaw_deg", 999.0)) + 5.8) < 0.01 and wake.get("well_center", []) == [60.0, 0.625, 65.6] and is_equal_approx(float(wake.get("well_collision_radius", 0.0)), 1.45) and is_equal_approx(float(wake.get("well_collision_height", 0.0)), 1.25) and wake.get("well_label_pos", []) == [60.0, 2.1, 65.6] and bool(wake.get("no_body_entered", false)))
	var v8p: Dictionary = layout.get("flow", {}).get("v8", {}).get("prologue", {})
	_check("layout.json flow.v8.prologue 同步新坐标/朝向/井碰撞/安全距离", v8p.get("wake_spawn", []) == [58.3, 0.0, 68.2] and absf(float(v8p.get("wake_spawn_yaw_deg", 999.0)) + 5.8) < 0.01 and is_equal_approx(float(v8p.get("wake_well_collision_radius", 0.0)), 1.45) and is_equal_approx(float(v8p.get("wake_well_collision_height", 0.0)), 1.25) and v8p.get("wake_well_label_pos", []) == [60.0, 2.1, 65.6] and float(v8p.get("wake_spawn_well_capsule_clearance", 0.0)) >= 1.0)
	var cfg_pro: Dictionary = layout.get("config", {}).get("prologue", {})
	_check("layout.json config.prologue 集中参数同步", cfg_pro.get("wake_spawn_pos", []) == [58.3, 0.0, 68.2] and is_equal_approx(float(cfg_pro.get("wake_spawn_yaw_deg", 999.0)), -5.8) and is_equal_approx(float(cfg_pro.get("wake_well_collision_radius", 0.0)), 1.45) and is_equal_approx(float(cfg_pro.get("wake_well_collision_height", 0.0)), 1.25))

	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	PrologueSave.clear()
	RunSave.clear()
	quit(1 if fails.size() > 0 else 0)
