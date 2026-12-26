extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const Chapter1Config := preload("res://scripts/Chapter1Config.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const PrologueSave := preload("res://scripts/PrologueSave.gd")

var main: Node3D = null
var checks: int = 0
var fails: Array[String] = []
var out_dir: String = "res://export"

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

func _inside(r: Rect2, vp: Vector2) -> bool:
	return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vp.x + 0.5 and r.end.y <= vp.y + 0.5

func _shot(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(out_dir + "/" + name + ".png")

func _press_r() -> void:
	var down := InputEventKey.new()
	down.keycode = KEY_R
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	await physics_frame
	var up := InputEventKey.new()
	up.keycode = KEY_R
	up.pressed = false
	Input.parse_input_event(up)
	for i in range(20):
		await process_frame
	await physics_frame

func _run() -> void:
	PrologueSave.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(4)
	var vp: Vector2 = Vector2(root.size)
	_check("1280×720 真窗", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0)
	var hud = main.hud
	var boss = main.boss
	var moon_fx = main.moon_pres
	var region_fx = main.region_pres
	_check("月亮/分区表现层已挂载", moon_fx != null and region_fx != null)

	print("--- 1 选角预设名 UI ---")
	var pro = main.prologue
	var sel = main.select_ui
	_check("打开选角面板", pro.debug_open_selection(false) and sel.is_open and sel.step == 0)
	await _frames(3)
	var preset_buttons: Array[String] = []
	for i in range(PrologueConfig.NAME_PRESETS.size()):
		var key: String = "name_%d" % i
		if sel._content_buttons.has(key):
			preset_buttons.append(str((sel._content_buttons[key] as Button).text))
	_check("Step1 显示 5 个预设名且严格按 v1.16 附录 A", preset_buttons == ["沈酩", "谢无咎", "陆玄醺", "顾长梦", "江余"] and preset_buttons == PrologueConfig.NAME_PRESETS and not preset_buttons.has("阿寿"))
	_check("自定义输入框/随机名按钮已移除", sel._name_edit == null and not sel._content_buttons.has("random_name") and not sel._content_buttons.has("name_custom"))
	var panel: Rect2 = sel._panel.get_global_rect()
	_check("选角 Step1 内容不溢出", _inside(panel, vp) and sel._content.get_minimum_size().y <= sel._content.size.y + 2.0)
	var default_btn: Button = sel._content_buttons["name_0"]
	_check("默认选中沈酩且高亮", sel.name_index == 0 and sel.name_text() == "沈酩" and default_btn.has_theme_stylebox_override("normal") and default_btn.get_theme_color("font_color") == PrologueConfig.MARK_HIGHLIGHT_COLOR)
	_check("随机名池数据保留但入口关闭", PrologueConfig.NAME_RANDOM_POOL == ["青禾", "阿盏", "苏晚", "阿酩", "陆青野"] and not PrologueConfig.NAME_RANDOM_POOL.has("阿寿") and not PrologueConfig.NAME_RANDOM_ENABLED)
	_check("当前名字提示含待选", sel._status_label.text == "" and not sel.confirmed_flag)
	await _shot("hy6_flash_select_step1")
	sel.debug_fill_default()
	var r: Dictionary = sel.try_confirm()
	await _frames(3)
	_check("确认后玩家名字/颜色标签更新", bool(r.get("ok", false)) and pro.player_name == "沈酩" and pro._name_label != null and pro._name_label.text == "沈酩" and pro._name_label.modulate != Color.WHITE)
	_check("进入主线后分区标识显示", main.prologue.debug_skip_to_mainline(false))
	await _frames(5)

	print("--- 2 月亮与屋顶视觉 ---")
	_check("月亮高悬于屋顶之上且水平避开祠堂/屋檐", GameConfig.MOON_RISE_BASE_Y - 0.16 > GameConfig.BOSS_HOUSE_TOP_Y and absf(GameConfig.MOON_FALL_POS.z - GameConfig.BEAM_POS.z) - GameConfig.BEAM_SIZE.z * 0.5 > 2.2)
	_check("房梁与屋顶提示白盒存在", moon_fx._roof_label != null and moon_fx._beam_label != null and moon_fx._roof_trim.size() == 4 and moon_fx._beam_ground_bar != null)
	_check("房梁提示不在角色头顶正中", absf(moon_fx._beam_label.position.x - GameConfig.BEAM_POS.x) > 2.0)
	_check("六臂巨面与月亮分层错开", Vector2(GameConfig.BOSS_ROOF_POS.x - GameConfig.MOON_FALL_POS.x, GameConfig.BOSS_ROOF_POS.z - GameConfig.MOON_FALL_POS.z).length() > 8.0)
	_check("分区表现层按 DS 新坐标生成", region_fx._label_nodes.size() == Chapter1Config.REGIONS.size() - 1 and region_fx._ring_nodes.size() > 10)
	var was_activated: bool = bool(boss.activated)
	boss.activated = true
	boss.moon_phase = "rising"
	boss.moon_rising = true
	boss.moon_progress = 0.62
	boss._update_presentation_visual()
	await _frames(3)
	var mp: Vector3 = boss._moon_mesh.global_position
	_check("月亮模型不穿祠堂屋顶/屋檐", mp.y - 0.16 > GameConfig.BOSS_HOUSE_TOP_Y and absf(mp.z - GameConfig.BEAM_POS.z) - GameConfig.BEAM_SIZE.z * 0.5 > 2.2)
	_check("地面圆形/环形预警与落点轨迹可见", moon_fx._warning_fill.visible and moon_fx._warning_ring.visible and moon_fx._fall_orb.visible and moon_fx._fall_trail.visible)
	_check("预警落点读 DS MOON_FALL_POS/RADIUS", is_equal_approx(moon_fx._warning_fill.position.x, GameConfig.MOON_FALL_POS.x) and is_equal_approx(moon_fx._warning_fill.position.z, GameConfig.MOON_FALL_POS.z) and is_equal_approx((moon_fx._warning_fill.mesh as CylinderMesh).top_radius, GameConfig.MOON_FALL_RADIUS))
	main.prologue._clear_narrator()
	hud.hide_toast()
	main.player.global_position = Vector3(0.0, 0.0, 8.0)
	main.camera_rig.yaw = 0.0
	main.camera_rig.pitch_deg = 0.0
	main.camera_rig.distance = 6.5
	main.camera_rig._smooth_distance = 6.5
	await _frames(6)
	await _shot("hy6_flash_moon_rising")
	boss.moon_phase = "impact"
	boss.moon_progress = 1.0
	await _frames(2)
	_check("砸地瞬间隐藏月亮与预警、仅留冲击白盒", not boss._moon_mesh.visible and not moon_fx._warning_fill.visible and not moon_fx._warning_ring.visible and not moon_fx._fall_orb.visible and moon_fx._impact_ring.visible)
	await _shot("hy6_flash_moon_impact")
	boss.moon_phase = "recover"
	await _frames(2)
	_check("砸地完成后无月亮/预警/冲击残影", not boss._moon_mesh.visible and not moon_fx._warning_fill.visible and not moon_fx._warning_ring.visible and not moon_fx._fall_orb.visible and not moon_fx._impact_ring.visible)
	boss.moon_phase = "idle"
	boss.moon_rising = false
	boss.activated = was_activated
	main.camera_rig.pitch_deg = GameConfig.CAM_PITCH_DEFAULT_DEG
	main.camera_rig.distance = GameConfig.CAM_DISTANCE_DEFAULT
	main.camera_rig._smooth_distance = GameConfig.CAM_DISTANCE_DEFAULT
	main.prologue._clear_narrator()

	print("--- 3 扩大荒村分区视觉与 1280×720 排版 ---")
	_check("分区标识在主线显示", region_fx._label_nodes[0].visible and region_fx._plate_nodes[0].visible)
	var region_texts: Array[String] = []
	for l in region_fx._label_nodes:
		region_texts.append(str(l.text))
	_check("八区中地面七区齐备且不含地窖", region_texts.size() == 7 and not region_texts.has("枯井地窖") and region_texts.has("村口/井边衔接区") and region_texts.has("西边酒糟池区") and region_texts.has("东/北侧祠堂 Boss 场地"))
	_check("关键实体地面分区圈可读", region_fx._ring_nodes.size() >= 17)
	var hud_rects: Dictionary = hud.get_visible_blocks()
	var must_inside: Array[String] = ["hp_bg", "goal_bg", "duty_border", "rec_bg", "rule_status_bg", "tipsy_bg", "retrib_bg", "day_night_bg", "expl_bg", "toast_bg", "moon_bg", "keys_label"]
	for k in must_inside:
		if hud_rects.has(k):
			_check("HUD 不出屏：" + k, _inside(hud_rects[k], vp))
	var pairs: Array = [["expl_bg", "keys_label"], ["expl_bg", "toast_bg"], ["duty_border", "expl_bg"], ["rec_bg", "expl_bg"], ["rule_status_bg", "expl_bg"], ["retrib_bg", "goal_bg"], ["day_night_bg", "goal_bg"]]
	for p in pairs:
		if hud_rects.has(p[0]) and hud_rects.has(p[1]):
			_check("HUD 不重叠：" + str(p[0]) + "/" + str(p[1]), not hud_rects[p[0]].intersects(hud_rects[p[1]]))
	_check("键位提示无 J/K", not hud.keys_label.text.contains("J") and not hud.keys_label.text.contains("K"))
	main.prologue._clear_narrator()
	hud.hide_toast()
	main.player.global_position = Vector3(-14.0, 0.0, 9.0)
	main.camera_rig.yaw = 0.0
	main.camera_rig.distance = 6.5
	main.camera_rig._smooth_distance = 6.5
	await _frames(6)
	await _shot("hy6_flash_map_gate")
	main.player.global_position = Vector3(2.0, 0.0, 2.0)
	main.camera_rig.yaw = 0.0
	await _frames(6)
	await _shot("hy6_flash_map_yard")
	main.player.global_position = Vector3(-12.0, 0.0, -1.0)
	main.camera_rig.yaw = 0.0
	await _frames(6)
	await _shot("hy6_flash_map_wine")
	main.player.global_position = Vector3(8.0, 0.0, 1.0)
	main.camera_rig.yaw = 0.0
	await _frames(6)
	await _shot("hy6_flash_map_shrine")
	main.player.global_position = Vector3(10.0, 0.0, 9.0)
	main.camera_rig.yaw = 0.0
	await _frames(6)
	await _shot("hy6_flash_map_well")
	main.camera_rig.distance = GameConfig.CAM_DISTANCE_DEFAULT
	main.camera_rig._smooth_distance = GameConfig.CAM_DISTANCE_DEFAULT

	print("--- 4 R 重玩后重新选角为待选初始态 ---")
	await _press_r()
	var m2: Node = current_scene
	_check("R 重载场景", m2 != null and is_instance_valid(m2) and m2 != main)
	if m2 == null or not is_instance_valid(m2) or m2 == main:
		_finish()
		return
	main = m2
	pro = main.prologue
	sel = main.select_ui
	_check("R 后玩家名标签清空", pro.player_name == "" and not pro.confirmed)
	pro.debug_complete_opening()
	await _frames(1)
	pro.debug_complete_wake()
	await _frames(2)
	pro.debug_complete_binding()
	await _frames(1)
	pro.on_panel_opened()
	_check("R 后重新打开选角", pro.debug_open_selection(false) and sel.is_open and sel.step == 0)
	await _frames(3)
	_check("重玩选角无上一局残留", sel.name_index == 0 and sel.custom_name == "" and sel.talent_pick.is_empty() and sel.appearance_index == 0 and sel.school_index == 0 and int(sel.remaining_points()) == 10 and not sel.confirmed_flag and sel._name_edit == null and sel.last_status == "")
	var btn0: Button = sel._content_buttons["name_0"]
	var btn1: Button = sel._content_buttons["name_1"]
	_check("重玩选角默认待选高亮在首项", btn0.has_theme_stylebox_override("normal") and not btn1.has_theme_stylebox_override("normal"))
	_check("重玩选角预设名严格按 v1.16 附录 A", not sel._content_buttons.has("name_custom") and str(sel._content_buttons["name_0"].text) == "沈酩" and str(sel._content_buttons["name_4"].text) == "江余")
	await _shot("hy6_flash_select_restart")
	sel.debug_fill_default()
	var r2: Dictionary = sel.try_confirm()
	await _frames(3)
	_check("重玩后重新确认正常", bool(r2.get("ok", false)) and pro.mainline_started and pro.player_name == "沈酩")
	await _shot("hy6_flash_after_confirm")

	_finish()

func _finish() -> void:
	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	PrologueSave.clear()
	quit(1 if fails.size() > 0 else 0)
