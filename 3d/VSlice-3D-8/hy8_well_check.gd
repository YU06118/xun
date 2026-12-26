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

func _inside(r: Rect2, vp: Vector2) -> bool:
	return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vp.x + 0.5 and r.end.y <= vp.y + 0.5

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame

func _shot(name: String) -> void:
	await _frames(3)
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = out_dir + "/" + name + ".png"
	var err: int = img.save_png(path)
	print("     实拍 -> ", path, " err=", err)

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
	var pro = main.prologue
	var player = main.player
	var cam: Camera3D = main.camera_rig._camera
	var info: Dictionary = pro.get_wake_well_info()
	var well_pos: Vector3 = PrologueConfig.WAKE_WELL_POS
	var col_r: float = GameConfig.WAKE_WELL_COLLISION_RADIUS
	var vis_h: float = GameConfig.WAKE_WELL_VISUAL_HEIGHT
	_check("真实窗口 1280×720", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0 and vp.y >= 720.0)

	print("--- 1 井体视觉与 DS 碰撞对齐、白月亮可辨、标签不压角色 ---")
	pro.debug_complete_opening()
	await _frames(30)
	_check("井边阶段与 DS 出生点/慢走锁", pro.phase_name() == "PROLOGUE_WAKE" and player.global_position.distance_to(PrologueConfig.WAKE_SPAWN_POS) < 0.05 and not player.actions_enabled and is_equal_approx(player.move_speed_mult, 0.38))
	_check("出生点在井沿外侧地面", _xz_dist(player.global_position, well_pos) >= col_r + GameConfig.WAKE_PLAYER_CAPSULE_RADIUS + 1.0 and absf(player.global_position.y) < 0.05)
	var rim: MeshInstance3D = main.find_child("WakeWellStoneRim", true, false) as MeshInstance3D
	var mouth: MeshInstance3D = main.find_child("WakeWellDryMouth", true, false) as MeshInstance3D
	_check("井沿石圈外半径与碰撞半径一致(%.2fm)" % col_r, rim != null and rim.mesh is TorusMesh and is_equal_approx((rim.mesh as TorusMesh).outer_radius, col_r) and is_equal_approx(rim.position.y, vis_h + 0.015))
	_check("无水井口暗环存在且低于石沿", mouth != null and mouth.mesh is TorusMesh and mouth.position.y < rim.position.y and (mouth.mesh as TorusMesh).inner_radius >= 0.8)
	var blocks_ok: bool = true
	for i in range(8):
		var blk: MeshInstance3D = main.find_child("WakeWellWallBlock%d" % (i + 1), true, false) as MeshInstance3D
		if blk == null or not (blk.mesh is BoxMesh):
			blocks_ok = false
			continue
		var outer: float = _xz_dist(blk.global_position, well_pos) + (blk.mesh as BoxMesh).size.z * 0.5
		if absf(outer - col_r) > 0.01:
			blocks_ok = false
	_check("8 块周向井壁外廓与碰撞半径对齐，呈实心井", blocks_ok)
	var moon_found: bool = false
	var wake_area: Node = main.find_child("WakeArea", true, false)
	if wake_area != null:
		for c in wake_area.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is SphereMesh:
				moon_found = (c as MeshInstance3D).visible and absf((c as MeshInstance3D).position.y - 0.78) < 0.05
	_check("井口白月亮仍可辨且未被遮挡隐藏", moon_found)
	var well_label: Label3D = pro._marker_labels.get("well") as Label3D
	var label_pos: Vector3 = well_label.global_position if well_label != null else Vector3.ZERO
	var lp: Array = info.get("label_pos", [0.0, 0.0, 0.0])
	var label_expected: Vector3 = Vector3(float(lp[0]), float(lp[1]), float(lp[2]))
	_check("井标签与 DS label_pos 一致且在井碰撞顶面之上", well_label != null and well_label.visible and label_pos.distance_to(label_expected) < 0.01 and label_pos.y > GameConfig.WAKE_WELL_COLLISION_HEIGHT)
	var player_top: Vector2 = cam.unproject_position(player.global_position + Vector3(0.0, 1.8, 0.0))
	var player_bottom: Vector2 = cam.unproject_position(player.global_position)
	var player_rect := Rect2(Vector2(minf(player_top.x, player_bottom.x), minf(player_top.y, player_bottom.y)), Vector2(absf(player_bottom.x - player_top.x), absf(player_bottom.y - player_top.y)))
	var label_screen: Vector2 = cam.unproject_position(label_pos)
	_check("井标签在视野内不压角色、不飘进井里", not cam.is_position_behind(label_pos) and _inside(Rect2(label_screen, Vector2.ZERO), vp) and not player_rect.intersects(Rect2(label_screen, Vector2.ZERO)) and _xz_dist(label_pos, well_pos) < 0.05)
	var stones_ok: bool = true
	var min_gap: float = 999.0
	for i in range(1, 10):
		var stone: MeshInstance3D = main.find_child("WakePathStone%d" % i, true, false) as MeshInstance3D
		if stone == null:
			stones_ok = false
			continue
		var gap: float = _xz_dist(stone.global_position, well_pos) - GameConfig.WAKE_WELL_VISUAL_RADIUS_BOTTOM - 0.58
		min_gap = minf(min_gap, gap)
		if gap < 0.0:
			stones_ok = false
	_check("脚印石从出生点绕井通向光亮处（最小间隙 %.2fm）" % min_gap, stones_ok and min_gap > 0.15)
	var guide: Label = main.hud.guide_label
	_check("序章小引导保持慢走文案且无系统 HUD", guide.visible and guide.text.contains("慢走，向光亮处走（动作尚未解锁）") and not main.hud.system_hud_enabled and not main.combat_pres._qb_bg.is_visible_in_tree())
	await _shot("hy8_well_01_spawn")

	print("--- 2 贴井视觉：无空气墙感、标签不压角色、仍无系统 HUD ---")
	player.global_position = Vector3(well_pos.x, 0.0, 68.2)
	player.velocity = Vector3.ZERO
	main.camera_rig.yaw = 0.0
	await _frames(12)
	var p_top: Vector2 = cam.unproject_position(player.global_position + Vector3(0.0, 1.8, 0.0))
	var p_bottom: Vector2 = cam.unproject_position(player.global_position)
	var p_rect := Rect2(Vector2(minf(p_top.x, p_bottom.x), minf(p_top.y, p_bottom.y)), Vector2(absf(p_bottom.x - p_top.x), absf(p_bottom.y - p_top.y)))
	_check("贴井后标签仍不压角色", not p_rect.intersects(Rect2(cam.unproject_position(label_pos), Vector2.ZERO)))
	_check("贴井后仍无系统 HUD 与 F 试探", not main.hud.system_hud_enabled and main.hud.f_prompt_label.text == "" and guide.text.contains("慢走，向光亮处走"))
	await _shot("hy8_well_02_blocked")
	_check("引导与实拍均在 1280×720 内", _inside(guide.get_global_rect(), vp))

	print("RESULT: %d passed, %d failed" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	quit(1 if fails.size() > 0 else 0)
