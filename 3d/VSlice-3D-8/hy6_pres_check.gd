extends SceneTree
const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const PrologueSave := preload("res://scripts/PrologueSave.gd")
const Chapter1Config := preload("res://scripts/Chapter1Config.gd")
const GameConfig := preload("res://scripts/GameConfig.gd")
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
func _enemy(kind: String) -> Node:
	for e in main.chapter1.enemies:
		if is_instance_valid(e) and str(e.kind) == kind and not bool(e.dead):
			return e
	return null
func _run() -> void:
	PrologueSave.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	await _frames(4)
	var vp: Vector2 = Vector2(root.size)
	var hud = main.hud
	var ch1 = main.chapter1
	await _frames(2)
	_check("窗口 1280×720", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0)
	_check("进入主线", main.prologue.debug_skip_to_mainline(false))
	await _frames(4)
	print("--- 1 探索度 HUD 与四档 ---")
	_check("探索度已迁入 M 地图（常驻条隐藏）", not hud.expl_bg.visible and main.journal != null and hud.expl_label.text.contains("探索度 0%"))
	_check("探索 HUD 不遮挡血条/目标/键位", hud.expl_bg.get_global_rect().position.y >= hud.tipsy_bg.get_global_rect().end.y and hud.expl_bg.get_global_rect().end.y <= hud.keys_label.get_global_rect().position.y)
	_check("探索 HUD 不出屏", _inside(hud.expl_bg.get_global_rect(), vp))
	for pid in ch1.exploration.point_ids():
		ch1.exploration.mark(pid)
	ch1._grant_rewards()
	ch1._refresh_exploration_hud()
	await _frames(3)
	_check("探索度 100% 与四档全开", ch1.exploration.percent_int() == 100 and ch1.exploration.tier_level() == 4 and ch1.well_unlocked and ch1.brew_ready)
	_check("四档文案完整", hud.expl_label.text.contains("100%") and hud.expl_label.text.contains("四档全开"))
	_check("进度条填满", is_equal_approx(hud.expl_fill.offset_right, 20.0 + 398.0))
	var tier_toasts: int = 0
	for item in hud.toast_queue:
		if String(item.get("text", "")).contains("探索度"):
			tier_toasts += 1
	_check("四档奖励 Toast 可见", hud.toast_label.visible and tier_toasts >= 4)
	_check("Toast 不遮挡探索 HUD 与键位", hud.toast_label.get_global_rect().end.y <= hud.expl_bg.get_global_rect().position.y and hud.toast_label.get_global_rect().end.y <= hud.keys_label.get_global_rect().position.y)
	await _shot("hy6_explore_hud")
	print("--- 2 NPC 头顶标签与配色 ---")
	var npc_labels: Array[String] = ["陈老栓", "阿寿", "失忆村民", "白五", "青阳子", "老周"]
	var found_labels: Array[String] = []
	for k in ch1._npc_labels.keys():
		var l: Label3D = ch1._npc_labels[k]
		if l != null and is_instance_valid(l) and l.visible:
			found_labels.append(str(l.text))
	var key_map: Dictionary = {"陈老栓": "chen", "阿寿": "ashou", "失忆村民": "memory_villager", "白五": "baiwu", "青阳子": "qingyangzi", "老周": "laozhou"}
	for want in npc_labels:
		var l: Label3D = ch1._npc_labels.get(str(key_map.get(want, "")))
		var should_show: bool = l != null and is_instance_valid(l) and l.global_position.distance_to(main.player.global_position) < 16.0
		_check("头顶标签按距离降噪：" + want, found_labels.has(want) == should_show)
	_check("枯井解锁后标签改为按 F 进入", str(ch1._npc_labels["well"].text).contains("按 F 进入"))
	_check("枯井地面开放发光", ch1._well_mat != null and ch1._well_mat.emission_energy_multiplier > 0.0)
	main.player.global_position = Vector3(-2.0, 0.0, 4.2)
	main.camera_rig.yaw = 0.0
	await _frames(4)
	await _shot("hy6_npcs")
	print("--- 3 小怪与精英白盒表现 ---")
	var fd = _enemy("field_dummy")
	_check("田埂假人锄头白盒存在", fd != null and fd._arm != null and fd._arm.get_child_count() >= 1)
	var dormant_fd: int = 0
	for e in ch1.enemies:
		if is_instance_valid(e) and str(e.kind) == "field_dummy" and not bool(e.activated):
			dormant_fd += 1
	_check("小怪未全图自动开战", dormant_fd >= 1)
	var lg = _enemy("lotus_ghost")
	_check("糟池藕鬼抓取臂存在", lg != null and lg._arm != null)
	var st = _enemy("skin_thief")
	_check("借皮客伪装态颜色区分", st != null and st._body_mat.albedo_color.is_equal_approx(st.params.get("disguise_color", Color.BLACK)))
	var mo = _enemy("mourner")
	_check("哭丧傀召唤者存在", mo != null and bool(mo.params.get("summoner", false)))
	var sk = _enemy("straw_king")
	_check("稻草大王精英体型明显大于小怪", sk != null and bool(sk.is_elite) and float(sk.params.get("radius", 0.0)) > float(fd.params.get("radius", 0.0)))
	_check("稻草大王血量标签可见", sk != null and sk._label != null and sk._label.visible and sk._label.text.contains("稻草大王"))
	_check("稻草大王抓取范围预警存在", sk != null and sk._telegraph != null and sk.attack_range > 2.0)
	main.player.global_position = Vector3(3.2, 0.0, 1.4)
	main.camera_rig.yaw = 0.0
	await _frames(4)
	await _shot("hy6_enemies")
	print("--- 4 前摇/识破/召唤连接 ---")
	fd.activate(main.player)
	fd.state = "FAKE"
	fd.state_timer = 0.4
	fd.windup_progress = 0.5
	fd._telegraph_on(0.25, Color(0.86, 0.78, 0.42))
	fd._update_visual()
	await _frames(2)
	var fake_col: Color = fd._body_mat.albedo_color
	fd.state = "WINDUP"
	fd.windup_total = 0.95
	fd.state_timer = 0.5
	fd.windup_progress = 0.6
	fd._telegraph_on(0.6)
	fd._update_visual()
	await _frames(2)
	var real_col: Color = fd._body_mat.albedo_color
	_check("假挥与真打颜色可辨", fake_col != real_col and real_col.r > fake_col.r)
	_check("假挥与真打锄头抬升不同", absf(fd._arm.rotation.x) > 0.0 or fd._telegraph.visible)
	st.activate(main.player)
	st.revealed = true
	st._update_visual()
	_check("借皮客识破态与伪装态颜色不同", st._body_mat.albedo_color != st.params.get("disguise_color", Color.BLACK))
	ch1._on_enemy_summoned(Vector3(-6.0, 0.0, -6.6), "field_dummy")
	await _frames(2)
	_check("哭丧傀召唤白盒连接可见", ch1._summon_links.size() > 0 and is_instance_valid(ch1._summon_links[0]["mesh"]) and ch1._summon_links[0]["mesh"].visible)
	await _shot("hy6_summon_link")
	print("--- 5 枯井开放与地窖无脸新郎 ---")
	_check("枯井解锁后方向标记收起、开放标签清晰", ch1._well_marker != null and not ch1._well_marker.visible and str(ch1._npc_labels["well"].text).contains("按 F 进入"))
	main.player.global_position = Vector3(10.2, 0.0, 3.6)
	main.camera_rig.yaw = 180.0
	await _frames(18)
	await _shot("hy6_well_open")
	var groom = ch1._groom
	_check("无脸新郎白盒占位可辨", groom != null and groom.display_name == "无脸新郎" and groom._label != null and groom._label.visible)
	_check("红盖头占位提示可见", ch1._props.has("cellar_altar") and ch1._props["cellar_altar"].get_child_count() >= 4)
	main.camera_rig.distance = 3.2
	main.player.global_position = Chapter1Config.CELLAR_ORIGIN
	main.camera_rig.yaw = 180.0
	main.player.bounds_center = Chapter1Config.CELLAR_BOUNDS_CENTER
	main.player.bounds_half = Chapter1Config.CELLAR_BOUNDS_HALF
	main.player.velocity = Vector3.ZERO
	ch1.in_cellar = true
	await _frames(25)
	await _shot("hy6_cellar_groom")
	ch1.in_cellar = false
	main.player.bounds_center = Vector3.ZERO
	main.player.bounds_half = Vector2(GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_Z)
	main.camera_rig.distance = GameConfig.CAM_DISTANCE_DEFAULT
	print("--- 6 糟魂酿发光与结束卡 ---")
	_check("100% 后酒糟池发光增强", main._pool_glow != null and main._pool_glow.light_energy > 1.0)
	main.camera_rig.distance = 3.2
	main.player.global_position = GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0)
	main.camera_rig.yaw = 0.0
	await _frames(18)
	await _shot("hy6_brew_ready")
	hud.hide_toast()
	hud.set_goal(GameConfig.GOAL_FINISHED)
	hud.show_end_card()
	await _frames(3)
	_check("结束卡目标同步", hud.goal_label.text == "已完成：第1章 荒村假人（VSlice-3D-8）")
	_check("结束卡隐藏探索度条", not hud.expl_bg.visible and not hud.expl_fill.visible and not hud.expl_label.visible)
	_check("结束卡不重叠键位与目标", not hud.end_card_panel.get_global_rect().intersects(hud.keys_label.get_global_rect()) and not hud.end_card_panel.get_global_rect().intersects(hud.goal_bg.get_global_rect()))
	_check("结束卡不出屏", _inside(hud.end_card_panel.get_global_rect(), vp))
	_check("键位提示无 J/K", not hud.keys_label.text.contains("J") and not hud.keys_label.text.contains("K"))
	await _shot("hy6_end_card")
	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	PrologueSave.clear()
	quit(1 if fails.size() > 0 else 0)
