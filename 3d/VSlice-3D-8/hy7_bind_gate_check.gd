extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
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

func _key(k: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = k
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	await physics_frame
	await process_frame
	var up := InputEventKey.new()
	up.keycode = k
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame
	await physics_frame

func _inside(r: Rect2, vp: Vector2) -> bool:
	return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vp.x + 0.5 and r.end.y <= vp.y + 0.5

func _shot(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(out_dir + "/" + name + ".png")

func _no_system_hud(tag: String) -> void:
	var hud = main.hud
	var cp = main.combat_pres
	var pro = main.prologue
	var blocks: Dictionary = hud.get_visible_blocks()
	_check(tag + "：系统 HUD 门禁关闭", hud.system_hud_enabled == false and cp.visible == false)
	_check(tag + "：无系统 HUD 可见块（仅小引导/交互点 F 提示）", blocks.is_empty() or blocks.keys().all(func(k): return k in ["narrator_bg", "guide_label", "f_prompt"]) or (blocks.size() == 1 and (blocks.has("narrator_bg") or blocks.has("guide_label"))))
	_check(tag + "：无 HP/等级/灵力/体力/格挡/快捷栏", not hud.hp_label.visible and not cp._lt_level.is_visible_in_tree() and not cp._lt_mp_fill.is_visible_in_tree() and not cp._lt_stam_fill.is_visible_in_tree() and not hud.block_label.visible and not cp._qb_bg.is_visible_in_tree())
	_check(tag + "：无守祠人/复苏度/规则簿/探索度/时段", not hud.duty_bg.visible and not hud.rec_bg.visible and not hud.rule_status_bg.visible and not hud.expl_bg.visible and not hud.day_night_bg.visible)
	_check(tag + "：无醉意条/酒引/技能/键位角标", not hud.tipsy_bg.visible and not cp._gourd_body.is_visible_in_tree() and not cp._sk_bg.is_visible_in_tree() and not hud.keys_label.visible)
	var prebind_f_ok: bool = (not hud.f_prompt_label.visible) or hud.f_prompt_label.text in [PrologueConfig.MEMORY_VILLAGER_PROMPT, PrologueConfig.PROLOGUE_DUMMY_PROMPT, PrologueConfig.BIND_PROMPT]
	_check(tag + "：无井边自动提示/目标追踪；绑定前仅交互点可显示 F 提示", prebind_f_ok and not hud.wake_hint_label.visible and not hud.goal_bg.visible)
	_check(tag + "：无 Toast/旁白试探/对话/结束卡", not hud.toast_label.visible and not hud.toast_bg.visible and hud.toast_queue.is_empty() and not hud.narrator_bg.visible and not hud.dialogue_panel.visible and not hud.end_card_panel.visible and not hud.death_panel.visible)
	_check(tag + "：无默认名字/HP 132 已确认信息", (pro._name_label == null or not is_instance_valid(pro._name_label) or not pro._name_label.visible) and pro.player_name == "" and not pro.confirmed and main.player.max_hp == GameConfig.PLAYER_MAX_HP and not hud.hp_label.text.contains("132"))
	_check(tag + "：序章/暂停流程层不受影响", pause_openable())

func pause_openable() -> bool:
	var p = main.pause_menu
	return p != null

func _finish() -> void:
	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	PrologueSave.clear()
	quit(1 if fails.size() > 0 else 0)

func _run() -> void:
	PrologueSave.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(4)
	var vp: Vector2 = Vector2(root.size)
	var hud = main.hud
	var cp = main.combat_pres
	var pro = main.prologue
	_check("1280×720 真窗", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0)

	print("--- 1 序章开场翻页：系统 HUD 全隐藏 ---")
	_check("开场翻页 UI 显示", pro.opening_active and pro._opening_root.visible)
	_no_system_hud("开场")
	await _shot("hy7_bind_01_opening")

	print("--- 2 井边醒来：系统 HUD 全隐藏 ---")
	pro.debug_complete_opening()
	await _frames(3)
	_check("进入井边阶段", pro.phase_name() == "PROLOGUE_WAKE" and not pro._opening_root.visible)
	_no_system_hud("井边")
	await _shot("hy7_bind_02_well")

	print("--- 3 自动进村口：系统 HUD 全隐藏 ---")
	pro.debug_complete_wake()
	await _frames(4)
	_check("进入村口序章", pro.phase_name() == "VILLAGE_PROLOGUE" and not pro.transition_active)
	_no_system_hud("村口")
	await _key(KEY_TAB)
	await _frames(2)
	_check("绑定前按 Tab 无规则簿/系统面板", not main.rulebook_open and not main.system_panel.is_open)
	await _key(KEY_ESCAPE)
	await _frames(2)
	_check("绑定前 Esc 可手动呼出暂停菜单且无系统 HUD", main.pause_menu.is_open and paused and not hud.system_hud_enabled and (hud.get_visible_blocks().is_empty() or (hud.get_visible_blocks().size() == 1 and hud.get_visible_blocks().has("guide_label"))))
	await _key(KEY_ESCAPE)
	await _frames(2)
	_check("暂停关闭后仍保持系统 HUD 隐藏", not main.pause_menu.is_open and not paused and not hud.system_hud_enabled)
	await _shot("hy7_bind_03_village")

	print("--- 4 酒糟池按 F 触发绑定：菸劇开口短演出，HUD 仍隐藏 ---")
	pro.memory_talked = true
	pro.dummy_defeated = true
	main.player.global_position = GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0)
	await _frames(3)
	var blocks_pool: Dictionary = hud.get_visible_blocks()
	_check("绑定前仍无系统 HUD（仅小引导+池边 F 提示）", not hud.system_hud_enabled and blocks_pool.keys().all(func(k): return k in ["guide_label", "f_prompt"]) and (blocks_pool.has("f_prompt") or blocks_pool.has("guide_label")))
	await _key(KEY_F)
	await _frames(3)
	_check("酒糟池 F 触发绑定", pro.binding_active and pro.phase_name() == "BOUND" and not pro.pool_bound)
	_check("菸劇第一次开口短演出可见", hud.narrator_bg.visible and hud.narrator_label.visible and hud.narrator_tag == "bind")
	_check("绑定演出期间系统 HUD 仍隐藏", not hud.system_hud_enabled and not hud.hp_label.visible and not hud.keys_label.visible and not cp.visible)
	await _shot("hy7_bind_04_binding_line")

	print("--- 5 绑定完成：完整 VSlice-3D-7 HUD 浮现 ---")
	for i in range(4):
		await _key(KEY_F)
		await _frames(2)
	_check("pool_bound 由 DS 置真", pro.pool_bound and not pro.binding_active)
	_check("系统 HUD 显示（常驻键位条已隐藏）", hud.system_hud_enabled and cp.visible and hud.hp_label.visible and not hud.keys_label.visible)
	_check("绑定完成 Toast 浮现", hud.toast_label.visible and hud.toast_label.text.contains("绑定完成"))
	await _shot("hy7_bind_05_bound_hud")
	await _key(KEY_TAB)
	await _frames(2)
	_check("绑定后可 Tab 演示系统面板", main.rulebook_open and main.system_panel.is_open)
	await _key(KEY_TAB)
	await _frames(2)

	print("--- 6 选角确认后：完整 HUD 与玩家名字标签 ---")
	var opened: bool = pro.debug_open_selection(false)
	await _frames(2)
	_check("选角面板打开且仍锁输入", opened and main.select_ui.is_open and main.player.controls_locked)
	await _shot("hy7_bind_06_select")
	main.select_ui.debug_fill_default()
	var r: Dictionary = main.select_ui.try_confirm()
	await _frames(3)
	_check("选角确认生效", bool(r.get("ok", false)) and pro.confirmed and pro.mainline_started and pro.player_name == "沈酩")
	_check("玩家头顶名字标签出现", pro._name_label != null and is_instance_valid(pro._name_label) and pro._name_label.visible and pro._name_label.text == "沈酩")
	_check("Stage2 HUD 单源显示（HP/目标/时段 + 酒/醉意/灵力体力格挡）", hud.hp_bg.visible and hud.goal_bg.visible and hud.day_night_bg.visible and cp._qb_bg.visible and cp._gourd_body.visible and cp._lt_level.visible and not hud.keys_label.visible)
	_check("五档醉意刻度/四酒/格挡值 5 格/体力条", cp._tier_rows.size() == 5 and cp._qb_labels.size() == 4 and cp._block_pips.size() == 5 and cp._lt_stam_segs.size() == 3)
	_check("键位无 J/K 且常驻条已隐藏", hud.keys_label.text == GameConfig.KEYS_TEXT and not hud.keys_label.text.contains("J") and not hud.keys_label.text.contains("K") and not hud.keys_label.visible)
	main.combat.skill_cd["q"] = 2.4
	main.combat.wine_lure_timer = 6.0
	main.combat.drink_slot = 1
	main.combat.drink_timer = GameConfig.DRINK_TIME * 0.5
	main.combat.block_pips = 5
	main.combat.block_break_timer = 2.5
	main.combat.parry_timer = 2.0
	await _frames(2)
	_check("Q/E 冷却/喝酒进度/破防/霸体均可见", cp._sk_labels[0].text.contains("CD") and cp._drink_label.text.contains("喝酒进度") and cp._drink_bar.visible and cp._block_label.text.contains("破防喘气") and cp._parry_edges[0].color.a > 0.5)
	await _shot("hy7_bind_07_mainline_hud")
	main.combat.drink_timer = 0.0
	await _frames(2)
	_check("酒引提示可见", cp._drink_label.text.contains("酒引") and cp._drink_label.text.contains("X"))

	print("--- 7 R 重玩回序章：HUD 再次隐藏 ---")
	await _key(KEY_R)
	for i in range(20):
		await process_frame
		await physics_frame
	var m2: Node = current_scene
	_check("场景重载且回序章开场", m2 != null and is_instance_valid(m2) and m2 != main)
	if m2 == null or not is_instance_valid(m2) or m2 == main:
		_finish()
		return
	main = m2
	hud = main.hud
	cp = main.combat_pres
	pro = main.prologue
	_check("旧档已清、未绑定、未确认", not PrologueSave.exists() and not pro.pool_bound and not pro.confirmed and pro.player_name == "")
	_no_system_hud("R重玩")
	await _shot("hy7_bind_08_restart_hidden")

	print("--- 8 重玩后重新绑定：HUD 再显示 ---")
	pro.debug_complete_opening()
	await _frames(2)
	pro.debug_complete_wake()
	await _frames(3)
	pro.memory_talked = true
	pro.dummy_defeated = true
	main.player.global_position = GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0)
	await _frames(2)
	_no_system_hud("重玩村口")
	await _key(KEY_F)
	await _frames(2)
	for i in range(4):
		await _key(KEY_F)
		await _frames(2)
	_check("重玩后再次绑定成功", pro.pool_bound and hud.system_hud_enabled and cp.visible and hud.hp_label.visible and not hud.keys_label.visible)
	await _shot("hy7_bind_09_rebound_hud")

	_finish()
