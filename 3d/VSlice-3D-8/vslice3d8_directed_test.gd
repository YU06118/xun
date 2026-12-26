extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const PrologueSave := preload("res://scripts/PrologueSave.gd")
const RunSave := preload("res://scripts/RunSave.gd")

var main: Node3D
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

func _key(key: int) -> void:
	var down := InputEventKey.new()
	down.keycode = key
	down.pressed = true
	Input.parse_input_event(down)
	await _frames(3)
	var up := InputEventKey.new()
	up.keycode = key
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(2)

func _click() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(640, 360)
	Input.parse_input_event(click)
	await _frames(3)
	var upclick := InputEventMouseButton.new()
	upclick.button_index = MOUSE_BUTTON_LEFT
	upclick.pressed = false
	upclick.position = Vector2(640, 360)
	Input.parse_input_event(upclick)
	await _frames(2)

func _advance_to_village() -> void:
	main.prologue.debug_complete_opening()
	await _frames(2)
	main.prologue.debug_complete_wake()
	await _frames(3)

func _run() -> void:
	PrologueSave.clear()
	RunSave.clear()
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(4)
	var pro = main.prologue
	var sel = main.select_ui
	var hud = main.hud
	var ui: Dictionary = main.get_ui_hooks()
	var names: Dictionary = ui.get("names", {})

	print("--- 1 名单与未选角状态 ---")
	_check("男名五名正确", PrologueConfig.MALE_NAME_PRESETS == ["晏清", "朗润", "昭晖", "景行", "温叙"])
	_check("女名五名正确", PrologueConfig.FEMALE_NAME_PRESETS == ["栖梧", "归朴", "安澜", "灵均", "望舒"])
	_check("旧名全部清除且无阿寿", not PrologueConfig.NAME_PRESETS.has("沈酩") and not PrologueConfig.NAME_PRESETS.has("谢无咎") and not PrologueConfig.NAME_PRESETS.has("陆玄醺") and not PrologueConfig.NAME_PRESETS.has("顾长梦") and not PrologueConfig.NAME_PRESETS.has("江余") and not PrologueConfig.NAME_PRESETS.has("阿寿"))
	_check("无自定义/随机入口", not PrologueConfig.NAME_CUSTOM_ENABLED and not PrologueConfig.NAME_RANDOM_ENABLED and PrologueConfig.NAME_GENDER_SPLIT and names.get("shared_list", true) == false)
	_check("未选角前无默认名与头顶标签", pro.player_name == "" and pro._name_label == null and ui.get("name_unnamed", false) == true and ui.get("flow_stage", "") == "OPENING")
	_check("未选角前属性未确认（基础100血）", main.player.max_hp == GameConfig.PLAYER_MAX_HP and main.player.hp == GameConfig.PLAYER_MAX_HP)

	print("--- 2 村口自由探索：未绑定 Tab 只提示、田埂假人按 F 才激活、酒糟池不依赖前置 ---")
	await _advance_to_village()
	_check("进入村口未绑定", pro.phase_name() == "VILLAGE_PROLOGUE" and not pro.pool_bound)
	_check("村口目标为自由探索", hud.goal_label.text == PrologueConfig.GOAL_STEP_A)
	await _key(KEY_TAB)
	_check("未绑定按 Tab 仅提示尚未绑定菸劇", not main.rulebook_open and not main.system_panel.is_open and hud.guide_label.text.contains("尚未绑定菸劇"))
	_check("HUD 仍 Stage0 且系统面板未开", main.hud_stage == GameConfig.HUD_STAGE_0)
	await _frames(120)
	_check("提示自动消失并恢复自由探索引导", not hud.guide_label.text.contains("尚未绑定菸劇") and hud.guide_label.text.contains("自由探索"))
	var d0: Node = _enemy("field_dummy")
	main.player.global_position = d0.global_position + Vector3(0.0, 0.0, 1.6)
	main.player.velocity = Vector3.ZERO
	await _frames(20)
	_check("靠近田埂假人不自动开战", not bool(d0.activated))
	_check("酒糟池不受未对话/未打假人门禁", pro.village_step() < 2)
	main.player.global_position = GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0)
	main.player.velocity = Vector3.ZERO
	await _frames(3)
	await _key(KEY_F)
	_check("直接到酒糟池按 F 开始绑定", pro.binding_active and pro.narrator_speaker == "菸劇")
	for i in range(4):
		await _key(KEY_F)
	_check("绑定完成未提前打捞", pro.pool_bound and not pro.binding_active and not main.recovered_broth_obtained)
	_check("HUD 按 hud_stage 渐进显示", main.hud_stage >= GameConfig.HUD_STAGE_1)

	print("--- 4 绑定未选角：Tab 面板显示未定名/选角进行中 ---")
	await _key(KEY_TAB)
	_check("Tab 打开系统面板演示", main.rulebook_open and pro.panel_demo_done)
	var sp: Dictionary = main.system_panel.get_hooks()
	var attrs_text: String = str(sp.get("selected_detail", ""))
	_check("属性页未定名且不出现确认值", attrs_text.contains("名字：未定名") and attrs_text.contains("选角进行中") and not attrs_text.contains("生命 100") and not attrs_text.contains("剑修"))
	await _key(KEY_TAB)
	_check("Tab 可关闭面板", not main.rulebook_open)
	await _frames(2)
	await _key(KEY_F)
	await _frames(2)
	var sel_hooks_before: Dictionary = sel.get_hooks()
	_check("选角默认预选男名晏清但未确认", sel.is_open and sel.name_text() == "晏清" and PrologueConfig.MALE_NAME_PRESETS.find(sel.name_text()) == 0 and sel_hooks_before.get("selected_name_confirmed", "") == "" and sel_hooks_before.get("name_confirmed", true) == false)
	_check("选角列表为男名五项", sel._content_buttons.has("name_0") and sel._content_buttons.has("name_4") and not sel._content_buttons.has("name_5") and str(sel._content_buttons["name_0"].text) == "晏清" and str(sel._content_buttons["name_4"].text) == "温叙")

	print("--- 5 切换性别与女名确认 ---")
	sel.debug_press("gender_1")
	await _frames(2)
	_check("切到女名默认预选栖梧", sel.gender_index == 1 and sel.name_text() == "栖梧" and str(sel._content_buttons["name_0"].text) == "栖梧" and str(sel._content_buttons["name_4"].text) == "望舒")
	sel.debug_press("name_2")
	await _frames(1)
	_check("点击女名安澜生效", sel.name_text() == "安澜" and sel.get_hooks().get("selected_name", "") == "安澜")
	sel.set_custom_name("阿寿")
	sel.random_name()
	await _frames(2)
	_check("自命名/随机调用不生效", sel.name_text() == "安澜")
	sel.debug_fill_default()
	await _frames(1)
	var conf: Dictionary = sel.try_confirm()
	await _frames(4)
	_check("确认后才写入玩家名与确认属性", bool(conf.get("ok", false)) and pro.player_name == "安澜" and pro.gender == "女" and pro.confirmed and pro._name_label != null and pro._name_label.text == "安澜" and main.get_ui_hooks().get("name_unnamed", true) == false)
	_check("确认后属性面板读到安澜", str(main.system_panel._collect_all_data().get("meta", {}).get("player_name", "")) == "安澜")

	print("--- 6 R 重玩清空旧选角与旧档 ---")
	main.restart_run(false, true)
	await _frames(4)
	pro = main.prologue
	sel = main.select_ui
	_check("R 后无名字无头顶标签且不沿用安澜", pro.player_name == "" and pro._name_label == null and not pro.confirmed and sel.name_text() == "晏清" and pro.opening_active)
	_check("R 后存档被清空", not PrologueSave.exists() and not RunSave.exists())

	print("--- 7 第1章田埂假人：F 激活、左键掉血、受击硬直中按键不丢 ---")
	main.prologue.debug_skip_to_mainline(true)
	await _frames(4)
	var ch1 = main.chapter1
	var dummy: Node = _enemy("field_dummy")
	_check("主线中田埂假人存在且未自动激活", dummy != null and not bool(dummy.activated))
	main.player.global_position = dummy.global_position + Vector3(0.0, 0.0, 1.5)
	main.player.velocity = Vector3.ZERO
	main.camera_rig.yaw = 0.0
	main.camera_rig._apply_rotation()
	await _frames(10)
	_check("主线靠近田埂假人仍不自动开战", not bool(dummy.activated))
	var clicked_activate: bool = ch1.interact("ch1_field_dummy:" + str(dummy.enemy_id))
	await _frames(4)
	_check("按 F 交互后田埂假人激活", clicked_activate and bool(dummy.activated))
	var hp0: int = int(dummy.hp)
	await _click()
	await _frames(3)
	var hp1: int = int(dummy.hp)
	_check("左键普攻使田埂假人掉血", hp1 < hp0 and int(dummy.last_damage_taken) >= 0)
	_check("伤害结算字段同步", bool(ch1.last_damage_settled) and str(ch1.last_attack_target) == str(dummy.enemy_id) and int(ch1.last_attack_damage) > 0 and int(ch1.last_attack_hp_after) == hp1)
	main.player.hit_stun_timer = 0.28
	main.player.attack_requested = false
	await _click()
	await _frames(36)
	var hp2: int = int(dummy.hp)
	_check("受击硬直中点击保留，恢复后再次造成伤害", hp2 < hp1)
	var hooks: Dictionary = main.get_ui_hooks()
	_check("Hy 暴露全量新字段", hooks.has("flow_stage") and hooks.has("name_unnamed") and hooks.has("enemy_hp_ratios") and hooks.has("enemy_active_states") and hooks.has("enemy_label_priorities") and hooks.has("damage_settled") and hooks.has("last_attack_target") and hooks.has("last_attack_damage") and hooks.has("last_attack_hp_before") and hooks.has("last_attack_hp_after"))
	_check("怪物血量比例/激活/标签优先级字段有值", hooks.get("enemy_hp_ratios", {}).has(str(dummy.enemy_id)) and bool(hooks.get("enemy_active_states", {}).get(str(dummy.enemy_id), false)) == true and hooks.get("enemy_label_priorities", {}).has(str(dummy.enemy_id)))

	print("--- 8 多怪隔离与围攻 ---")
	var thief: Node = _enemy("skin_thief")
	var king: Node = _enemy("straw_king")
	_check("田埂假人激活时其它怪不能自动激活", thief != null and king != null and not bool(thief.activated) and not bool(king.activated) and not bool(ch1.can_enemy_auto_activate(thief)) and not bool(ch1.can_enemy_auto_activate(king)))
	var lotus: Node = _enemy("lotus_ghost")
	var mourner: Node = _enemy("mourner")
	_check("其它小怪/精英初始休眠且不叠在田埂假人刷新点", lotus != null and mourner != null and not bool(lotus.activated) and not bool(mourner.activated) and dummy.global_position.distance_to(king.global_position) > 3.0 and dummy.global_position.distance_to(thief.global_position) > 3.0)
	await _frames(30)
	_check("等待后仍只有田埂假人被激活", bool(dummy.activated) and not bool(thief.activated) and not bool(lotus.activated) and not bool(king.activated))

	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: " + ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	PrologueSave.clear()
	RunSave.clear()
	quit(0 if fails.is_empty() else 1)

func _enemy(kind: String) -> Node:
	for e in main.chapter1.enemies:
		if is_instance_valid(e) and str(e.kind) == kind and not bool(e.dead):
			return e
	return null