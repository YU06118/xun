extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const Chapter1Config := preload("res://scripts/Chapter1Config.gd")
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

func _spawn() -> Node3D:
	var m: Node3D = MAIN_SCENE.instantiate()
	root.add_child(m)
	current_scene = m
	await _frames(3)
	return m

func _select_default() -> void:
	var pro = main.prologue
	pro.debug_complete_opening()
	await _frames(1)
	pro.debug_complete_wake()
	await _frames(2)
	pro.debug_complete_binding()
	await _frames(1)
	pro.on_panel_opened()
	pro.debug_open_selection(true)
	await _frames(1)
	main.select_ui.try_confirm()
	await _frames(3)

func _run() -> void:
	RunSave.clear()
	print("=== VSlice-3D-8 序章/地图2倍/HUD/怪物/格挡/存档验收 ===")
	main = await _spawn()
	var pro = main.prologue
	var hud = main.hud
	_check("序章井边距离 14–18m", PrologueConfig.WAKE_SPAWN_POS.distance_to(PrologueConfig.WAKE_EXIT_POS) >= 14.0 and PrologueConfig.WAKE_SPAWN_POS.distance_to(PrologueConfig.WAKE_EXIT_POS) <= 18.0)
	_check("井边慢走移速显著降低", is_equal_approx(GameConfig.PROLOGUE_WAKE_MOVE_MULT, 0.38) and is_equal_approx(main.player.move_speed_mult, GameConfig.PROLOGUE_WAKE_MOVE_MULT))
	_check("井边动作锁：闪避/跳跃/攻击/格挡禁用", not main.player.actions_enabled)
	pro.debug_complete_opening()
	await _frames(2)
	var dodge0: float = main.player.dodge_timer
	await _key(KEY_SHIFT)
	await _key(KEY_SPACE)
	_check("井边按 Shift/Space 不触发闪避与跳跃", main.player.dodge_timer <= dodge0 and main.player.velocity.y <= 0.5)
	main.player.attack_requested = true
	main.player.block_requested = true
	await _frames(2)
	_check("井边攻击/格挡请求被清空", not main.player.attack_requested and not main.player.blocking)
	_check("井边黑线占位已移除（无 trail 节点）", main.find_child("WakeTrail", true, false) == null)

	print("--- 1 渐进对话与未绑定 HUD ---")
	_check("渐进引导首句已出现", pro._wake_line_shown and pro._wake_guide_index == 0 and pro.narrator_text != "")
	main.player.global_position = PrologueConfig.WAKE_SPAWN_POS + Vector3(0.0, 0.0, -6.0)
	await _frames(2)
	_check("走近后出现第二句引导", pro._wake_guide_index >= 1)
	_check("未绑定时系统 HUD 关闭", not hud.system_hud_enabled and not hud.hp_bg.visible and (main.combat_pres == null or not main.combat_pres.visible) and not hud.keys_label.visible)
	_check("未绑定时只显示小引导", hud.guide_label.visible and hud.guide_label.text.contains("引导"))
	_check("未绑定时不显示已选名字/HP132", pro.player_name == "" and main.player.max_hp == GameConfig.PLAYER_MAX_HP)
	pro.debug_complete_wake()
	await _frames(3)
	_check("进村后动作解锁", main.player.actions_enabled and is_equal_approx(main.player.move_speed_mult, 1.0))
	pro.debug_complete_binding()
	await _frames(2)
	_check("绑定后进入 HUD Stage2（基础+酒/醉意+技能区）", hud.system_hud_enabled and main.hud_stage == GameConfig.HUD_STAGE_2 and hud.hp_bg.visible and main.combat_pres._lt_bg.visible and main.combat_pres._qb_bg.visible and main.combat_pres._gourd_body.visible and main.combat_pres._sk_bg.visible)
	_check("绑定后快捷栏/醉意/技能区均有真实文字内容", main.combat_pres._qb_labels[0].visible and main.combat_pres._qb_labels[0].text.contains("浊酒") and main.combat_pres._gourd_label.visible and main.combat_pres._gourd_label.text.contains("醉意") and main.combat_pres._sk_labels[0].visible and main.combat_pres._sk_labels[0].text.contains("待选流派") and main.combat_pres._sk_labels[2].text.contains("X 酒引"))

	print("--- 2 选角仅附录 A 预设名 ---")
	_check("作者最新男女十名，按性别分列", PrologueConfig.NAME_GENDER_SPLIT and PrologueConfig.NAME_PRESETS.size() == 10 and PrologueConfig.MALE_NAME_PRESETS.size() == 5 and PrologueConfig.FEMALE_NAME_PRESETS.size() == 5)
	_check("自定义/随机名关闭", not PrologueConfig.NAME_CUSTOM_ENABLED and not PrologueConfig.NAME_RANDOM_ENABLED)
	pro.on_panel_opened()
	pro.debug_open_selection(true)
	await _frames(1)
	_check("选角无自定义按钮/输入框", not main.select_ui._content_buttons.has("name_custom") and main.select_ui._name_edit == null)
	main.select_ui.try_confirm()
	await _frames(3)
	_check("确认后保持 HUD Stage2（酒/醉意/技能区真实可见）", pro.mainline_started and main.hud_stage == GameConfig.HUD_STAGE_2 and main.combat_pres._qb_bg.visible and main.combat_pres._gourd_body.visible and main.combat_pres._sk_bg.visible)
	_check("常驻键位条删除、探索条隐藏", not hud.keys_label.visible and not hud.expl_bg.visible)
	_check("酒快捷栏只显示短名与数量", main.combat_pres._qb_labels[0].text.contains("浊酒") and not main.combat_pres._qb_labels[0].text.contains("回复") and not main.combat_pres._qb_labels[0].text.contains("可用"))

	print("--- 3 地图/背包/图鉴与 HUD 去重 ---")
	main.journal.open()
	await _frames(2)
	_check("M 打开地图/背包/图鉴", main.journal.is_open and main.journal.get_hooks().get("pages", []).size() == 3)
	_check("地图 2.5D 数据存在且不自动寻路", bool(main.journal.get_hooks().get("map_2_5d", false)) and not bool(main.journal.get_hooks().get("auto_pathfinding", true)))
	main.journal.set_page(1)
	_check("背包与快捷栏同源", main.journal.get_hooks().get("wine_source", "").contains("同源"))
	main.journal.set_page(2)
	_check("图鉴含报应/失魂/祟醒/出戏机制", main.journal.get_hooks().get("codex_topics", []).size() >= 6)
	main.journal.close()
	var empty_before: int = main.combat.empty_slot_events.size()
	main.combat.wine_counts[0] = 0
	main._try_drink(1)
	_check("空快捷栏使用触发失败事件且不扣数量", main.combat.empty_slot_events.size() == empty_before + 1 and main.combat.wine_counts[0] == 0)
	main.combat.wine_counts[0] = 3
	main.duty_unlocked = true
	main.emit_duty_changed()
	main.recovered_broth_obtained = true
	await _frames(2)
	_check("行当/技能进入 HUD Stage3", main.hud_stage == GameConfig.HUD_STAGE_3 and main.combat_pres._sk_bg.visible)
	_check("守祠人/复苏度默认隐形（未变化不加常驻）", not hud.duty_label.visible and not hud.rec_bg.visible)

	print("--- 4 格挡渐衰 / Esc 释放 / 闪避成功 ---")
	main.player.global_position = Vector3(0.0, 0.0, 0.0)
	main.player.velocity = Vector3.ZERO
	main.player.hp = 100
	main.player.invuln_timer = 0.0
	main.combat.block_pips = 0
	main.combat.block_break_timer = 0.0
	main.combat.block_effect = 1.0
	main.combat.block_hold_timer = 0.0
	await _frames(2)
	main.player.blocking = true
	main.combat.blocking = true
	main.combat.tick(GameConfig.BLOCK_HOLD_DECAY_TIME + 0.1, false, false, main.player)
	_check("长按格挡 3.5s 后减伤归零", main.combat.block_effect_mult() <= 0.01)
	main.player.facing_dir = Vector3(0.0, 0.0, -1.0)
	main.player.take_damage(20, Vector3(0.0, 0.0, 1.0), false, "test", true)
	_check("格挡渐衰到 0 后正面不再减伤", main.player.hp < 100)
	main.combat.blocking = false
	main.combat.tick(GameConfig.BLOCK_RECOVER_TIME + 0.1, false, false, main.player)
	_check("松开后格挡效果恢复", main.combat.block_effect_mult() >= 0.99)
	main.player.blocking = true
	main.player.block_requested = true
	main.open_pause()
	_check("长按格挡 + Esc 暂停强制释放", not main.player.blocking and not main.player.block_requested and main.pause_menu.is_open)
	main.pause_menu.resume()
	await _frames(1)
	main.player.dodge_timer = 0.1
	main.player.invuln_timer = 0.2
	main.player.perfect_dodge_armed = true
	main.player.hp = 100
	main.player.take_damage(10, Vector3(0.0, 0.0, 1.0), false, "test", true)
	_check("无敌帧内躲伤害触发闪避成功事件", main.player.perfect_dodge_count == 1 and main.combat.perfect_dodge_count == 1 and main.player.hp == 100)

	print("--- 5 怪物可击杀/仇恨隔离/约略血条/高度带 ---")
	var dummy: Node = null
	for e in main.chapter1.enemies:
		if is_instance_valid(e) and str(e.kind) == "field_dummy" and not bool(e.dead):
			dummy = e
			break
	_check("田埂假人距序章假人 > 4.5m（不跨区偷袭）", dummy != null and dummy.global_position.distance_to(PrologueConfig.PROLOGUE_DUMMY_POS) > 4.5)
	if dummy != null:
		main.player.global_position = dummy.global_position + Vector3(0.0, 0.0, 1.6)
		main.player.velocity = Vector3.ZERO
		main.chapter1.interact("ch1_field_dummy:" + str(dummy.enemy_id))
		await _frames(3)
		var hp0: int = int(dummy.get("hp"))
		main.chapter1.handle_player_attack(main.player.global_position, Vector3(0.0, 0.0, -1.0))
		_check("按 F 激活后普攻掉血", bool(dummy.get("activated")) and int(dummy.get("hp")) < hp0)
		var guard: int = 0
		while not bool(dummy.get("dead")) and guard < 30:
			main.chapter1.handle_player_attack(main.player.global_position, Vector3(0.0, 0.0, -1.0))
			guard += 1
		_check("普通怪可被左键普攻击杀（无需技能）", bool(dummy.get("dead")))
		_check("怪物血条只给约略档位，不给数字", str(dummy.hp_tier()) in ["完好", "受伤", "将碎"] and not str(dummy._label.text).contains("/"))
		main.player.global_position = Vector3(0.0, 2.0, 0.0)
		main.player.hp = 100
		var dummy2: Node = null
		for e in main.chapter1.enemies:
			if is_instance_valid(e) and str(e.kind) == "field_dummy" and not bool(e.dead):
				dummy2 = e
				break
		if dummy2 != null:
			dummy2.target = main.player
			dummy2._resolve_hit(9.0, 10, "", false)
			_check("高台/房梁高度超出怪物近战带不扣血", main.player.hp == 100)
	main.player.global_position = Vector3(0.0, 0.0, 0.0)

	print("--- 6 千面假人独立四合院与月亮高度 ---")
	main.phase = 0
	main.boss.reset_state()
	main._start_fight()
	await _frames(2)
	print("    BOSS_POS player=", main.player.global_position, " boss=", main.boss.global_position)
	_check("Boss 战传送到内院入口", main.player.global_position.distance_to(GameConfig.BOSS_ARENA_ENTRY_POS) < 0.5 and main.boss.global_position.distance_to(GameConfig.BOSS_ARENA_POS) < 0.5)
	_check("内院四合院/高台/屋檐节点存在", main.find_child("BossArenaPlatform", true, false) != null and main.find_child("BossArenaEave", true, false) != null and main.find_child("BossArenaHouseN", true, false) != null)
	main.boss._target = main.player
	main.player.global_position = Vector3(GameConfig.MOON_FALL_POS.x, 0.0, GameConfig.MOON_FALL_POS.z)
	_check("内院地面玩家吃月砸", main.boss._compute_moon_damage() == GameConfig.MOON_DAMAGE)
	main.player.global_position = Vector3(GameConfig.BOSS_PLATFORM_POS.x, GameConfig.BOSS_PLATFORM_SIZE.y, GameConfig.BOSS_PLATFORM_POS.z)
	_check("中央高台超出 slam 高度带免伤", main.boss._compute_moon_damage() == 0)
	main.player.global_position = Vector3(GameConfig.BEAM_POS.x, GameConfig.BEAM_TOP_Y, GameConfig.BEAM_POS.z)
	_check("屋檐超出 slam 高度带免伤", main.boss._compute_moon_damage() == 0)
	_check("Boss 阶段进入 HUD Stage4", main.hud_stage == GameConfig.HUD_STAGE_4)

	print("--- 7 存档/读档/设置/回标题 ---")
	main.phase = 0
	main.boss.reset_state()
	main.chen_talked = true
	main.notice_read = true
	main.recovered_broth_obtained = true
	main.duty_unlocked = true
	main.recovery_pips = 2
	var saved: bool = main.save_run()
	_check("单槽存档写入成功", saved and RunSave.exists())
	main.chen_talked = false
	main.notice_read = false
	main.recovered_broth_obtained = false
	main.duty_unlocked = false
	main.recovery_pips = 0
	var loaded: bool = main.load_run()
	await _frames(3)
	_check("读档恢复角色与进度（需主动读档）", loaded and main.prologue.mainline_started and main.chen_talked and main.notice_read and main.recovered_broth_obtained and main.recovery_pips == 2)
	var mode0: int = main.window_mode_index
	main.cycle_window_mode()
	_check("设置：窗口模式可切换", main.window_mode_index != mode0)
	var q0: int = main.quality_index
	main.cycle_quality()
	_check("设置：画质档位占位可切换", main.quality_index != q0)
	var sh0: float = main.camera_shake
	main.cycle_camera_shake()
	_check("设置：镜头晃动可调", not is_equal_approx(main.camera_shake, sh0))
	main.return_to_title()
	_check("回到标题层且暂停释放", main.title_ui.is_open and not paused)
	_check("标题不含自动读档（必须主动点）", not bool(main.title_ui.get_hooks().get("save_on_start", true)))
	RunSave.clear()

	await _frames(2)
	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	if not fails.is_empty():
		print("失败清单：")
		for f in fails:
			print("  - " + f)
		print("RESULT: FAIL")
	else:
		print("RESULT: ALL PASS")
	quit()
