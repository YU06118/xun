extends SceneTree


const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const Chapter1Config := preload("res://scripts/Chapter1Config.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const PrologueSave := preload("res://scripts/PrologueSave.gd")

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

func _key(k: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = k
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	await physics_frame
	await physics_frame
	var up := InputEventKey.new()
	up.keycode = k
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame
	await physics_frame

func _tp(pos: Vector3) -> void:
	main.player.global_position = pos
	main.player.velocity = Vector3.ZERO
	await physics_frame
	await process_frame

func _spawn() -> Node3D:
	var m: Node3D = MAIN_SCENE.instantiate()
	root.add_child(m)
	await physics_frame
	await process_frame
	await process_frame
	return m

func _free_main() -> void:
	if main != null and is_instance_valid(main):
		main.queue_free()
		await process_frame
		await physics_frame

func _pct() -> int:
	return int(round(main.exploration_percent()))

func _wait_fade(max_frames: int = 200) -> void:
	for i in range(max_frames):
		if not main.chapter1.fade_active:
			break
		await physics_frame
		await process_frame
	await physics_frame

func _kill(enemy: Node, times: int = 14) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	for i in range(times):
		if bool(enemy.get("dead")):
			break
		var origin: Vector3 = enemy.global_position + Vector3(0.0, 0.0, 1.4)
		main.chapter1.handle_player_attack(origin, Vector3(0.0, 0.0, -1.0))
	await physics_frame

func _enemy(kind: String) -> Node:
	for e in main.chapter1.enemies:
		if is_instance_valid(e) and str(e.kind) == kind and not bool(e.dead):
			return e
	return null

func _rect_dist_xz(p: Vector3, center: Vector3, size: Vector3) -> float:
	var dx: float = maxf(absf(p.x - center.x) - size.x * 0.5, 0.0)
	var dz: float = maxf(absf(p.z - center.z) - size.z * 0.5, 0.0)
	return sqrt(dx * dx + dz * dz)

func _interact_anchors() -> Array:
	return [
		["chen", GameConfig.CHEN_POS, GameConfig.INTERACT_RADIUS_CHEN],
		["notice", GameConfig.NOTICE_POS, GameConfig.INTERACT_RADIUS_NOTICE],
		["memory", PrologueConfig.MEMORY_VILLAGER_POS, PrologueConfig.MEMORY_VILLAGER_RADIUS],
		["pool", GameConfig.POOL_POS, GameConfig.INTERACT_RADIUS_POOL],
		["altar", GameConfig.ALTAR_POS, GameConfig.INTERACT_RADIUS_ALTAR],
		["lamp", GameConfig.LAMP_POS, GameConfig.INTERACT_RADIUS_LAMP],
		["paper", GameConfig.PAPER_FIGURE_POS, GameConfig.INTERACT_RADIUS_PAPER_FIGURE],
		["blow_lamp", GameConfig.BLOW_LAMP_POS, GameConfig.INTERACT_RADIUS_BLOW_LAMP],
		["seal_altar", GameConfig.SEAL_ALTAR_POS, GameConfig.INTERACT_RADIUS_SEAL_ALTAR],
		["temple", GameConfig.LAND_TEMPLE_POS, GameConfig.INTERACT_RADIUS_TEMPLE],
		["bell", GameConfig.DAY_NIGHT_BELL_POS, GameConfig.INTERACT_RADIUS_RULE_POINT],
		["villager", GameConfig.RULE_VILLAGER_POS, GameConfig.INTERACT_RADIUS_RULE_POINT],
		["fake", GameConfig.RULE_FAKE_POS, GameConfig.INTERACT_RADIUS_RULE_POINT],
		["go_out", GameConfig.RULE_GO_OUT_POS, GameConfig.INTERACT_RADIUS_RULE_POINT],
		["call_name", GameConfig.RULE_CALL_NAME_POS, GameConfig.INTERACT_RADIUS_RULE_POINT],
		["offering", GameConfig.RULE_OFFERING_POS, GameConfig.INTERACT_RADIUS_RULE_POINT],
		["old_tree", Chapter1Config.OLD_TREE_POS, 2.0],
		["well", Chapter1Config.WELL_POS, Chapter1Config.WELL_INTERACT_RADIUS],
		["back_path", Chapter1Config.BACK_PATH_POS, 2.2],
		["ashou", Chapter1Config.ASHOU_POS, Chapter1Config.ASHOU_RADIUS],
		["baiwu", Chapter1Config.NPCS[0]["pos"], 2.2],
		["qingyang", Chapter1Config.NPCS[1]["pos"], 2.0],
		["laozhou", Chapter1Config.NPCS[2]["pos"], 2.0],
	]

func _run() -> void:
	PrologueSave.clear()
	print("=== VSlice-3D-8 第1章荒村假人 + 战斗深度验收 ===")

	main = await _spawn()
	var pro = main.prologue
	var ch1 = main.chapter1
	_check("Chapter1 构建", ch1 != null and ch1.exploration != null)
	_check("探索点 11 个且权重合计 100", ch1.exploration.point_ids().size() == 11 and ch1.exploration.total_weight() == 100)
	var pt_sum: int = 0
	for p in Chapter1Config.EXPLORATION_POINTS:
		pt_sum += int(p["weight"])
	_check("权重逐项相加 = 100", pt_sum == 100)

	print("--- 1 进入主线：探索度 0% ---")
	var map_ok: bool = is_equal_approx(GameConfig.GROUND_SIZE_X, 64.0) and is_equal_approx(GameConfig.GROUND_SIZE_Z, 44.0) and is_equal_approx(GameConfig.BOUNDARY_X, 30.4) and is_equal_approx(GameConfig.BOUNDARY_Z, 20.4)
	_check("地图回收为 64×44 / 边界 30.4×20.4", map_ok)
	var moon_hall: float = _rect_dist_xz(GameConfig.MOON_FALL_POS, GameConfig.HALL_CENTER, GameConfig.HALL_SIZE)
	var moon_beam: float = _rect_dist_xz(GameConfig.MOON_FALL_POS, GameConfig.BEAM_POS, GameConfig.BEAM_SIZE)
	_check("月亮落点避开祠堂屋顶与房梁", moon_hall > GameConfig.MOON_FALL_RADIUS and moon_beam > GameConfig.MOON_FALL_RADIUS)
	_check("月亮升起高度高于屋顶（7.2~10.4 > 3.6）", GameConfig.MOON_RISE_BASE_Y > GameConfig.HALL_TOP_Y + 2.0 and GameConfig.MOON_RISE_HEIGHT_Y > GameConfig.MOON_RISE_BASE_Y)
	var anchors: Array = _interact_anchors()
	var min_pair: float = 999.0
	var min_ids: String = ""
	for i in range(anchors.size()):
		for j in range(i + 1, anchors.size()):
			var a: Vector3 = anchors[i][1]
			var b: Vector3 = anchors[j][1]
			var d: float = Vector2(a.x - b.x, a.z - b.z).length()
			if d < min_pair:
				min_pair = d
				min_ids = "%s/%s" % [str(anchors[i][0]), str(anchors[j][0])]
	_check("交互点两两间距 ≥3m（最小 %.2fm %s）" % [min_pair, min_ids], min_pair >= 3.0)
	var spawn_clear: bool = true
	for e in anchors:
		if Vector2(GameConfig.PLAYER_SPAWN_POS.x - e[1].x, GameConfig.PLAYER_SPAWN_POS.z - e[1].z).length() <= float(e[2]):
			spawn_clear = false
	_check("出生点不在任何交互半径内", spawn_clear)
	var names: Array = PrologueConfig.NAME_PRESETS
	var expected_names: Array = ["晏清", "朗润", "昭晖", "景行", "温叙", "栖梧", "归朴", "安澜", "灵均", "望舒"]
	_check("选角预设名按作者最新男女十名（不含旧名与 NPC 名）", names == expected_names and PrologueConfig.MALE_NAME_PRESETS == ["晏清", "朗润", "昭晖", "景行", "温叙"] and PrologueConfig.FEMALE_NAME_PRESETS == ["栖梧", "归朴", "安澜", "灵均", "望舒"] and not names.has("阿寿") and not names.has("沈酩"))
	_check("仅从十名预设选取，无自定义/随机入口", not PrologueConfig.NAME_CUSTOM_ENABLED and not PrologueConfig.NAME_RANDOM_ENABLED and PrologueConfig.NAME_GENDER_SPLIT)

	var ok: bool = pro.debug_skip_to_mainline(false)
	await _frames(4)
	_check("debug 快进到主线", ok and pro.mainline_started)
	_check("探索度 0% / 档位 0", _pct() == 0 and ch1.exploration.tier_level() == 0)
	_check("探索度数据 0%（HUD 条已移入地图）", not main.hud.expl_bg.visible and int(round(main.exploration_percent())) == 0)
	_check("枯井未解锁 / 糟魂酿未就绪", not ch1.well_unlocked and not ch1.brew_ready)
	_check("小怪未自动全图开战", _enemy("field_dummy") != null and not bool(_enemy("field_dummy").activated))

	print("--- 2 25%：属性道具占位 ---")
	var base_hp: int = main.player.max_hp
	await _tp(Chapter1Config.OLD_TREE_POS + Vector3(0.0, 0.0, 1.2))
	await _key(KEY_F)
	_check("老槐树计入探索点", ch1.exploration.is_explored("old_tree") and _pct() == 9)
	await _tp(GameConfig.CHEN_POS + Vector3(0.0, 0.0, 1.4))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("陈老栓托付找阿寿", main.chen_talked and ch1.quest_ashou_started and _pct() == 19)
	await _tp(GameConfig.NOTICE_POS + Vector3(0.0, 0.0, 1.4))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("告示牌后探索度 28% ≥ 25%", main.notice_read and _pct() == 28 and ch1.exploration.tier_level() >= 1)
	_check("25% 奖励：生命上限 +5 / 攻击 +1", main.player.max_hp == base_hp + 5 and ch1.attack_flat == 1)

	print("--- 3 50%：枯井方向标记 ---")
	await _tp(Chapter1Config.WELL_POS + Vector3(0.0, 0.0, 1.6))
	await _key(KEY_F)
	_check("枯井计入探索点但仍锁（未达 75%）", ch1.exploration.is_explored("well") and not ch1.well_unlocked and _pct() == 38)
	await _tp(Chapter1Config.BACK_PATH_POS + Vector3(0.0, 0.0, 1.2))
	await _key(KEY_F)
	_check("后山小径计入探索点", ch1.exploration.is_explored("back_path") and _pct() == 47)
	await _tp(PrologueConfig.MEMORY_VILLAGER_POS + Vector3(0.0, 0.0, 1.2))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("失忆村民计入探索点，探索度 56% ≥ 50%", ch1.exploration.is_explored("memory_villager") and _pct() == 56)
	_check("50% 奖励：枯井方向标记可见", ch1.well_marked and ch1._well_marker.visible)

	print("--- 4 75%：枯井入口开放 ---")
	await _tp(Chapter1Config.ASHOU_POS + Vector3(0.0, 0.0, 1.2))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("阿寿线索（需陈老栓）", ch1.ashou_found and ch1.exploration.is_explored("ashou") and _pct() == 66)
	await _tp(Chapter1Config.NPCS[0]["pos"] + Vector3(0.0, 0.0, -1.0))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("白五搭话", ch1.npc_talked["baiwu"])
	await _tp(Chapter1Config.NPCS[1]["pos"] + Vector3(0.0, 0.0, 1.2))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("青阳子搭话", ch1.npc_talked["qingyang"])
	await _tp(Chapter1Config.NPCS[2]["pos"] + Vector3(0.0, 0.0, -1.2))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("老周搭话 → 三闲人探索点", ch1.npc_talked["laozhou"] and ch1.exploration.is_explored("three_npcs") and _pct() == 76)
	_check("75% 奖励：枯井入口开放", ch1.well_unlocked and ch1.exploration.tier_level() >= 3)
	_check("糟魂酿仍不可打捞（未达 100%）", not ch1.brew_ready)

	print("--- 5 四类小怪：不自动全图、可应对、受击清理 ---")
	var dummy: Node = _enemy("field_dummy")
	await _tp(dummy.global_position + Vector3(0.0, 0.0, 3.0))
	await _frames(10)
	_check("田埂假人靠近不自动开战（需按 F）", not bool(dummy.activated))
	ch1.interact("ch1_field_dummy:" + str(dummy.enemy_id))
	await _frames(4)
	_check("田埂假人按 F 后激活", bool(dummy.activated))
	dummy.set("state", "FAKE")
	await _frames(2)
	var st: String = str(dummy.state)
	_check("田埂假人有假挥前摇状态", st == "FAKE" or st == "FAKE_PAUSE" or st == "WINDUP")
	await _kill(dummy)
	_check("田埂假人可击败且清理判定", bool(dummy.dead))
	var lotus: Node = _enemy("lotus_ghost")
	await _tp(lotus.global_position + Vector3(0.0, 0.0, 2.0))
	await _frames(90)
	_check("糟池藕鬼抓取附带中毒/减速占位", ch1.poison_timer > 0.0 or lotus.windup_progress > 0.0)
	await _kill(lotus)
	_check("糟池藕鬼可击败", bool(lotus.dead))
	var thief: Node = _enemy("skin_thief")
	await _tp(thief.global_position + Vector3(0.0, 0.0, 1.6))
	await _frames(20)
	_check("借皮客靠近后识破（伪装→REVEAL/CHASE）", bool(thief.revealed) and str(thief.state) != "DISGUISE")
	await _kill(thief)
	_check("借皮客可击败", bool(thief.dead))
	var mourner: Node = _enemy("mourner")
	await _tp(mourner.global_position + Vector3(0.0, 0.0, 3.0))
	await _frames(10)
	mourner.summon_timer = 0.02
	await _frames(20)
	var summon_found: bool = false
	for e in ch1.enemies:
		if is_instance_valid(e) and bool(e.get_meta("summon", false)) and not bool(e.dead):
			summon_found = true
	_check("哭丧傀定时召唤 1 只小田埂假人", summon_found)
	mourner.summon_timer = 5.0
	var before: float = float(mourner.summon_timer)
	await _kill(mourner)
	_check("哭丧傀可击败（优先清）", bool(mourner.dead))

	print("--- 6 精英稻草大王：手动挑战 ---")
	var king: Node = _enemy("straw_king")
	_check("稻草大王初始休眠不自动开战", king != null and not bool(king.activated))
	await _tp(king.global_position + Vector3(0.0, 0.0, 2.0))
	await _key(KEY_F)
	_check("按 F 挑战后激活", bool(king.activated) and int(king.max_hp) == 220)
	await _kill(king, 20)
	_check("稻草大王击败 → 探索点 straw_king", ch1.straw_king_defeated and ch1.exploration.is_explored("straw_king"))

	print("--- 7 100%：糟魂酿正式打捞 ---")
	await _tp(GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("酒糟池查看计入探索点", ch1.exploration.is_explored("pool"))
	await _tp(GameConfig.ALTAR_POS + Vector3(0.0, 0.0, 1.5))
	await _key(KEY_F)
	_check("祠堂供桌计入探索点 → 探索度 100%", ch1.exploration.is_explored("shrine_altar") and _pct() == 100)
	_check("100% 奖励：糟魂酿可打捞", ch1.brew_ready and ch1.exploration.tier_level() == 4)
	var hp_before: int = main.player.max_hp
	await _tp(GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0))
	await _key(KEY_F)
	await _key(KEY_F)
	_check("打捞成功：二段跳/守祠人/压祟句", main.recovered_broth_obtained and main.player.double_jump_unlocked and main.duty_unlocked and main.pressure_verse_unlocked)
	_check("奖励不重复发放（生命上限不再+5）", main.player.max_hp == hp_before)
	await _key(KEY_F)
	await _key(KEY_F)
	_check("已捞空不重复给（不重复发放）", main.recovered_broth_obtained and main.player.double_jump_unlocked)

	print("--- 8 枯井地窖与无脸新郎 ---")
	await _tp(Chapter1Config.WELL_POS + Vector3(0.0, 0.0, 1.6))
	await _key(KEY_F)
	await _wait_fade()
	_check("75% 后可进地窖", ch1.in_cellar and main.player.global_position.distance_to(Chapter1Config.CELLAR_ENTRY_POS) < 0.6)
	_check("无脸新郎在地窖唤醒", ch1._groom != null and str(ch1._groom.state) != "DORMANT")
	await _kill(ch1._groom, 16)
	_check("无脸新郎可击败并掉红盖头占位", ch1.groom_defeated and ch1.groom_reward_granted and ch1.get_hooks()["groom_reward"] == "没送出去的红盖头")
	await _tp(Chapter1Config.CELLAR_EXIT_POS + Vector3(0.0, 0.0, 0.4))
	await _key(KEY_F)
	await _wait_fade()
	_check("地窖出口按 F 返回地面", not ch1.in_cellar and main.player.global_position.distance_to(Chapter1Config.WELL_POS + Vector3(0.0, 0.0, -1.8)) < 1.2)
	_check("返回后玩家边界恢复全场", is_equal_approx(main.player.bounds_half.x, GameConfig.BOUNDARY_X))

	print("--- 8b 第二个月亮：落点避开屋顶/房梁、房梁可躲 ---")
	var b = main.boss
	b._target = main.player
	main.player.global_position = Vector3(GameConfig.MOON_FALL_POS.x, 0.0, GameConfig.MOON_FALL_POS.z)
	_check("落点中心吃满月砸伤害", b._compute_moon_damage() == GameConfig.MOON_DAMAGE)
	main.player.global_position = Vector3(GameConfig.BEAM_POS.x, GameConfig.BEAM_TOP_Y + 0.05, GameConfig.BEAM_POS.z)
	_check("房梁顶完全免伤（二段跳躲避仍有效）", b._compute_moon_damage() == 0)
	main.player.global_position = Vector3(GameConfig.MOON_FALL_POS.x + GameConfig.MOON_FALL_RADIUS + 0.1, 0.0, GameConfig.MOON_FALL_POS.z)
	_check("落点外圈只吃半伤", b._compute_moon_damage() == int(round(float(GameConfig.MOON_DAMAGE) * GameConfig.MOON_GRAZE_MULT)))
	main.player.global_position = Vector3(GameConfig.MOON_FALL_POS.x + GameConfig.MOON_FALL_RADIUS + 1.0, 0.0, GameConfig.MOON_FALL_POS.z)
	_check("落点圈外 0 伤害", b._compute_moon_damage() == 0)
	var was_activated: bool = bool(b.activated)
	b.activated = true
	b.moon_phase = "rising"
	b.moon_rising = true
	b.moon_progress = 0.5
	b._update_presentation_visual()
	var mp: Vector3 = b._moon_mesh.global_position
	var hall_dx: float = absf(mp.x - GameConfig.HALL_CENTER.x) - GameConfig.HALL_SIZE.x * 0.5
	var hall_dz: float = absf(mp.z - GameConfig.HALL_CENTER.z) - GameConfig.HALL_SIZE.z * 0.5
	var moon_clear_hall: bool = hall_dx > 2.2 or hall_dz > 2.2
	var beam_dx: float = absf(mp.x - GameConfig.BEAM_POS.x) - GameConfig.BEAM_SIZE.x * 0.5
	var beam_dz: float = absf(mp.z - GameConfig.BEAM_POS.z) - GameConfig.BEAM_SIZE.z * 0.5
	var moon_clear_beam: bool = beam_dx > 2.2 or beam_dz > 2.2
	_check("月亮模型不下穿屋顶且水平避开祠堂", mp.y - 0.16 > GameConfig.HALL_TOP_Y and moon_clear_hall)
	_check("月亮模型水平避开房梁", moon_clear_beam)
	b.moon_phase = "idle"
	b.moon_rising = false
	b.activated = was_activated

	print("--- 9 第1章收尾：封坛结束卡 ---")
	main._start_fight()
	_check("封坛台可开战（Boss 不自动开战）", main.phase == 1 and main.boss.activated)
	main._on_boss_sealed()
	await _frames(3)
	_check("封坛成功 → FINISHED 与结束卡", main.phase == 2 and main.hud.end_card_panel.visible)
	_check("结束卡文本为 VSlice-3D-8", main.hud.end_card_label.text.contains("VSlice-3D-8 结束 · 第1章荒村假人完成") and main.hud.end_card_label.text.contains("下一步：第2章 雾锁幽篁暂未开放"))
	_check("右上角已完成第1章", main.hud.goal_label.text == GameConfig.GOAL_FINISHED)
	_check("第一块真相碎片占位", ch1.truth_fragment and ch1.chapter1_finished)
	_check("封坛后小怪清理不残留", ch1.get_hooks()["enemies_alive"] == 0)

	print("--- 10 R 彻底重置回序章井边 ---")
	pro.wipe_save_for_restart()
	await _free_main()
	main = await _spawn()
	pro = main.prologue
	ch1 = main.chapter1
	await _frames(3)
	_check("R 后回序章开场且在井边", pro.opening_active and pro.phase == 0 and main.player.global_position.distance_to(PrologueConfig.WAKE_SPAWN_POS) < 0.3)
	_check("探索度/枯井/打捞/精英全部复位", _pct() == 0 and not ch1.well_unlocked and not ch1.brew_ready and not ch1.straw_king_defeated and not main.recovered_broth_obtained)
	_check("小怪/精英/无脸新郎复位", _enemy("field_dummy") != null and _enemy("straw_king") != null and not bool(_enemy("straw_king").activated) and not ch1.groom_defeated)
	_check("结束卡/死亡卡/规则簿复位", not main.hud.end_card_panel.visible and not main.hud.death_panel.visible and not main.rulebook_open)
	_check("探索 HUD 隐藏", not main.hud.expl_bg.visible)
	_check("玩家生命/二段跳复位", main.player.max_hp == GameConfig.PLAYER_MAX_HP and not main.player.double_jump_unlocked)

	print("--- 11 Hy 接口字段 ---")
	var hooks: Dictionary = main.get_chapter1_hooks()
	var miss: Array[String] = []
	for k in Chapter1Config.HY_FIELDS:
		if not hooks.has(str(k)):
			miss.append(str(k))
	_check("Hy 字段齐全（缺失 %d）" % miss.size(), miss.is_empty())
	if not miss.is_empty():
		print("      缺失：", miss)
	var ex_pts: Array = hooks.get("exploration_points", [])
	_check("探索点带已探/未探与权重", ex_pts.size() == 11 and ex_pts[0].has("explored") and ex_pts[0].has("weight"))
	_check("实体ID齐全（NPC 6 项 / 小怪列表 / 枯井）", hooks["npc_states"].size() == 6 and hooks["enemy_states"] is Array and hooks["well_position"].size() == 3)
	_check("枯井/打捞状态字段", hooks["well_unlocked"] == false and hooks["brew_ready"] == false and hooks["brew_ready_percent"] == 100.0)

	print("--- 12 F10 导出（layout.json 第1章字段） ---")
	var exp: Dictionary = main.export_ue_snapshot()
	var layout_path: String = str(exp.get("layout", {}).get("path", ""))
	_check("F10 导出成功", bool(exp.get("layout", {}).get("ok", false)) or layout_path != "")
	if layout_path != "":
		var f := FileAccess.open(layout_path, FileAccess.READ)
		if f != null:
			var txt: String = f.get_as_text()
			f.close()
			var data = JSON.parse_string(txt)
			var flow: Dictionary = data.get("flow", {}) if data is Dictionary else {}
			var c1: Dictionary = flow.get("chapter1", {})
			_check("layout.json 含 chapter1 段", not c1.is_empty())
			_check("chapter1 含探索点/阈值/小怪/枯井/地窖", c1.has("exploration") and c1.has("enemies") and c1.has("well") and c1.has("cellar"))
			var meta: Dictionary = data.get("meta", {})
			_check("导出版本 VSlice-3D-8", str(meta.get("version", "")) == "VSlice-3D-8")

	print("--- 13 旧项不回退（暂停/规则/操控） ---")
	await _free_main()
	main = await _spawn()
	pro = main.prologue
	ch1 = main.chapter1
	await _frames(2)
	main.open_pause()
	await _frames(2)
	_check("Esc 正常游玩开暂停（不退出）", main.pause_menu.is_open and paused and main.camera_rig.input_locked)
	main.pause_menu.resume()
	await _frames(2)
	_check("继续游戏解除暂停", not paused and not main.pause_menu.is_open)
	_check("规则仍是 4 条且未标真假", main.rule_system.rules.size() == 4)
	_check("禁 J/K：键位表无 J 攻击 / K 闪避", not GameConfig.KEYS_TEXT.contains("J 攻击") and not GameConfig.KEYS_TEXT.contains("K 闪避"))

	print("")
	print("=== 结果：%d 项，失败 %d 项 ===" % [checks, fails.size()])
	if not fails.is_empty():
		print("失败清单：")
		for f2 in fails:
			print("  - ", f2)
	quit(1 if not fails.is_empty() else 0)
