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

func _send_key(key: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _send_mouse(button: int, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = Vector2(640.0, 360.0)
	ev.global_position = Vector2(640.0, 360.0)
	Input.parse_input_event(ev)
	await process_frame
	await physics_frame
	await physics_frame

func _advance_to_select() -> void:
	var pro = main.prologue
	pro.debug_complete_opening()
	await _frames(2)
	pro.debug_complete_wake()
	await _frames(3)
	pro.debug_complete_binding()
	await _frames(2)
	pro.on_panel_opened()
	pro.debug_open_selection(false)
	await _frames(2)

func _pick_name_and_confirm(index: int) -> bool:
	var sel = main.select_ui
	var ok_press: bool = sel.debug_press("name_%d" % index)
	await _frames(1)
	sel.next_step()
	await _frames(1)
	sel.next_step()
	await _frames(1)
	sel.toggle_talent(0)
	sel.toggle_talent(1)
	sel.toggle_talent(2)
	sel.next_step()
	await _frames(1)
	sel.add_point("hp")
	sel.add_point("hp")
	sel.add_point("hp")
	sel.add_point("hp")
	sel.add_point("atk")
	sel.add_point("atk")
	sel.add_point("atk")
	sel.add_point("spd")
	sel.add_point("spd")
	sel.add_point("spd")
	sel.next_step()
	await _frames(1)
	var res: Dictionary = sel.try_confirm()
	await _frames(3)
	return ok_press and bool(res.get("ok", false))

func _reset_block_test_state() -> void:
	main.combat.reset()
	main.player.combat = main.combat
	main.player.blocking = false
	main.player.block_requested = false
	main.player.block_needs_release = false
	main.player.block_rearm_cd = 0.0
	main.player.hit_stun_timer = 0.0
	main.player.invuln_timer = 0.0
	main.player.dodge_timer = 0.0
	main.player.dodge_cd_timer = 0.0
	main.player.damage_taken_mult = 1.0
	main.player.hp = 100
	main.player.max_hp = 100
	main.player.facing_dir = Vector3(0.0, 0.0, -1.0)
	main.player.global_position = Vector3(0.0, 0.0, 0.0)
	main.player.velocity = Vector3.ZERO
	main.player.actions_enabled = true
	main.player.controls_locked = false
	main.tipsy_changing = false
	main.tipsy_direction = 0
	main._last_tipsy_seen = 0
	main._last_tipsy_revision = main.combat.tipsy_revision
	main._update_combat_hud()

func _run() -> void:
	PrologueSave.clear()
	RunSave.clear()
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(4)
	var pro = main.prologue
	var sel = main.select_ui
	var cp = main.combat_pres
	var combat = main.combat
	var player = main.player

	print("--- 1 启动门禁与附录 A 原文核对 ---")
	var ui_names: Dictionary = main.get_ui_hooks().get("names", {})
	_check("首次启动不加载旧角色：名字为空且头顶标签未显示", pro.player_name == "" and pro._name_label == null and pro.opening_active)
	_check("附录 A 原文核对字段锁定 v1.16/v1.15 行号", PrologueConfig.NAME_SOURCE_LINES.contains("2474") and PrologueConfig.NAME_SOURCE_LINES.contains("2469") and PrologueConfig.NAME_APPENDIX_RAW.contains("开头五名可选") and PrologueConfig.NAME_APPENDIX_RAW.contains("阿寿") == false)
	_check("不编造男女两套名单：male/female 仍空，规则标记待作者确认", ui_names.get("male_presets", [1]).is_empty() and ui_names.get("female_presets", [1]).is_empty() and ui_names.get("rule_status", "") == "pending_author_confirmation" and ui_names.get("gender_split", true) == false)
	_check("主角预设为附录 A 五名且不含阿寿", PrologueConfig.NAME_PRESETS == ["沈酩", "谢无咎", "陆玄醺", "顾长梦", "江余"] and not PrologueConfig.NAME_PRESETS.has("阿寿"))
	_check("UI 不再写“附录 A 不分男女”", not str(sel._hint_label.text).contains("不分男女") if sel._hint_label != null else true)
	for c in sel._content.get_children():
		if c is Label and c.text.contains("不分男女"):
			_check("选角页无“不分男女”文案", false)
	_check("附录 A 来源与待确认状态暴露给 Hy", str(ui_names.get("source_lines", "")).contains("2474") and str(ui_names.get("rule_status", "")) == "pending_author_confirmation" and str(ui_names.get("appendix_raw", "")).contains("沈酩"))

	print("--- 2 选角名字真正应用、面板同步、R 重玩不残留 ---")
	await _advance_to_select()
	_check("选角默认预选沈酩仅作按钮，不写入玩家", pro.player_name == "" and sel.name_text() == "沈酩" and sel._content_buttons.has("name_0") and sel._content_buttons.has("name_4"))
	sel.debug_press("name_4")
	await _frames(1)
	_check("点击 name_4 后选角状态与文本同步为江余", sel.name_index == 4 and sel.name_text() == "江余" and sel.get_hooks().get("selected_name", "") == "江余")
	var filled: bool = sel.debug_fill_default()
	_check("debug_fill_default 不再把已选名字重置为沈酩", filled and sel.name_index == 4 and sel.name_text() == "江余")
	sel.next_step()
	await _frames(1)
	sel.next_step()
	await _frames(1)
	sel.next_step()
	await _frames(1)
	sel.next_step()
	await _frames(1)
	var cres: Dictionary = sel.try_confirm()
	await _frames(3)
	var ph: Dictionary = pro.get_hooks()
	var uh: Dictionary = main.get_ui_hooks()
	_check("确认后名字写入玩家、applied 与头顶 Label3D", bool(cres.get("ok", false)) and pro.player_name == "江余" and str(pro.applied.get("name", "")) == "江余" and pro._name_label != null and pro._name_label.visible and pro._name_label.text == "江余")
	_check("Hy：applied_name/player_name_label/name_applied_ok 同步", ph.get("applied_name", "") == "江余" and ph.get("player_name_label", "") == "江余" and ph.get("player_name_label_visible", false) and ph.get("name_applied_ok", false) and uh.get("applied_name", "") == "江余" and uh.get("name_applied_ok", false))
	var panel_data: Dictionary = main.system_panel._collect_all_data()
	_check("系统面板属性页读到江余而非沈酩", str(panel_data.get("meta", {}).get("player_name", "")) == "江余" and str(panel_data.get("attrs", [{}])[0].get("detail", "")).contains("名字：江余"))
	_check("选角 hooks 暴露名字/性别/名单来源", ph.get("selected_name", "") == "江余" and uh.get("selection", {}).get("name_list_source", "") == "appendix_a_single_row" and uh.get("selection", {}).get("selected_gender", "") != "")
	var run_saved: bool = main.save_run()
	_check("确认后写档且单槽记录江余", run_saved and RunSave.exists() and str(RunSave.load_dict().get("selection", {}).get("name", "")) == "江余")
	main.restart_run(false, true)
	await _frames(3)
	_check("R 重玩彻底清空存档/旧名字/头顶标签/选角", not PrologueSave.exists() and not RunSave.exists() and pro.player_name == "" and pro.confirmed == false and pro._name_label == null and pro.opening_active and sel.name_text() == "沈酩")
	await _advance_to_select()
	var ok2: bool = await _pick_name_and_confirm(3)
	_check("R 后重新选顾长梦并确认，头顶/面板更新", ok2 and pro.player_name == "顾长梦" and pro._name_label != null and pro._name_label.visible and pro._name_label.text == "顾长梦" and pro.get_hooks().get("name_applied_ok", false))
	_check("第二次选择不残留沈酩", pro.player_name != "沈酩" and pro._name_label.text != "沈酩")
	var saved_again: bool = main.save_run()
	_check("顾长梦局写入单槽存档", saved_again and RunSave.exists() and str(RunSave.load_dict().get("selection", {}).get("name", "")) == "顾长梦")
	main.restart_run(false, false)
	await _frames(3)
	_check("保留 RunSave 但新开局不自动读档：不沿用顾长梦", RunSave.exists() and pro.player_name == "" and pro._name_label == null and pro.opening_active and not pro.confirmed)
	var loaded: bool = main.load_run()
	await _frames(2)
	_check("只有主动读档才恢复名字顾长梦", loaded and pro.player_name == "顾长梦" and pro._name_label != null and pro._name_label.text == "顾长梦")
	RunSave.clear()
	PrologueSave.clear()
	main.restart_run(false, true)
	await _frames(3)
	await _advance_to_select()
	await _pick_name_and_confirm(4)
	_check("再次选江余并进入主线（准备 HUD/格挡自测）", pro.player_name == "江余" and pro.phase_name() == "MAINLINE" and main.hud_stage >= 2)
	pro._clear_narrator()
	main.hud.hide_toast()
	await _frames(3)

	print("--- 3 血条下方状态条清理与格挡耗尽强制退出 ---")
	_reset_block_test_state()
	await _frames(2)
	_check("未格挡时血条下方无多余横条/空占位", cp._lt_bg.offset_bottom == 122.0 and not cp._block_label.visible and not cp._block_pips[0].visible and not cp._shield_bg.visible and not cp._shield_bar.visible and not cp._shield_label.visible)
	var bars_idle: Dictionary = cp.get_bar_flags()
	_check("未格挡时标签不输出虚假减伤 70%", bars_idle.get("block_label_visible", true) == false and bars_idle.get("extra_long_bar_visible", true) == false and bars_idle.get("decay_bar_visible", true) == false and int(bars_idle.get("lt_bg_height", 999.0)) == 48)
	_check("衰减参数集中于 GameConfig：2.0s / 2.0s / 0.30s", is_equal_approx(GameConfig.BLOCK_HOLD_DECAY_TIME, 2.0) and is_equal_approx(GameConfig.BLOCK_RECOVER_TIME, 2.0) and is_equal_approx(GameConfig.BLOCK_REARM_DELAY, 0.30))
	await _send_mouse(MOUSE_BUTTON_RIGHT, true)
	await _frames(2)
	_check("右键进入格挡：减伤生效且仅显示短衰减条", player.blocking and combat.blocking and combat.block_effect_mult() > 0.95 and cp._block_label.visible and cp._block_label.text.contains("格挡中") and cp._block_label.text.contains("减伤"))
	await _frames(15)
	_check("格挡渐衰短条宽度 <= 52px 且非长空条", cp._shield_bg.visible and cp._shield_bar.visible and cp._shield_label.visible and float(cp.get_bar_flags().get("decay_bar_width", 999.0)) <= 52.1 and cp._shield_bg.offset_right - cp._shield_bg.offset_left <= 52.0 and not cp.get_bar_flags().get("extra_long_bar_visible", true))
	var held_before_exhaust: int = 0
	var elapsed_frames: int = 0
	while player.blocking and elapsed_frames < 150:
		await physics_frame
		await process_frame
		elapsed_frames += 1
	held_before_exhaust = elapsed_frames
	await _frames(2)
	var ch: Dictionary = main.get_combat_hooks()
	_check("长按超过衰减窗口后强制退出格挡（无需松开）", not player.blocking and not combat.blocking and combat.block_effect_mult() <= 0.05 and combat.block_requires_release and player.block_needs_release)
	_check("耗尽后 Hy 标记 requires_release/exhausted/can_restart=false", ch.get("block_requires_release", false) and ch.get("block_exhausted", false) and ch.get("block_can_restart", true) == false and str(ch.get("block_stop_reason", "")) == "decay" and ch.get("block_decay", {}).get("exhausted", false))
	_check("耗尽 HUD 提示松开重按、衰减条隐藏、不显示护盾生效", cp._block_label.visible and cp._block_label.text.contains("格挡耗尽") and not cp._shield_bar.visible and not cp._shield_bg.visible and player.blocking == false)
	player.hp = 100
	player.invuln_timer = 0.0
	player.hit_stun_timer = 0.0
	player.facing_dir = Vector3(0.0, 0.0, -1.0)
	player.take_damage(20, Vector3(0.0, 0.0, 1.0), false, "test", true)
	_check("耗尽后长按右键不再减伤（20 全额）", player.hp == 80)
	await _frames(45)
	_check("右键持续按住不会自动重新进入格挡", not player.blocking and not combat.blocking and not player.block_requested and player.block_needs_release)
	await _send_mouse(MOUSE_BUTTON_RIGHT, false)
	await _frames(3)
	_check("松开右键清除释放锁", not player.block_needs_release and not combat.block_requires_release and not combat.block_exhausted and not player.blocking)
	await _frames(24)
	await _send_mouse(MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	_check("松开并过 0.30s 冷却后重新按才能再次格挡", player.blocking and combat.blocking and combat.block_effect_mult() > 0.1)
	await _send_mouse(MOUSE_BUTTON_RIGHT, false)
	await _frames(2)

	print("--- 4 满 5 格破防强制退出、长按 Esc 强制释放 ---")
	_reset_block_test_state()
	await _frames(2)
	await _send_mouse(MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	combat.block_pips = GameConfig.BLOCK_MAX_PIPS - 1
	combat.block_gain_cd = 0.0
	player.hp = 100
	player.invuln_timer = 0.0
	player.hit_stun_timer = 0.0
	player.facing_dir = Vector3(0.0, 0.0, -1.0)
	player.take_damage(20, Vector3(0.0, 0.0, 1.0), false, "test", true)
	await _frames(2)
	_check("满 5 格破防：立即退出格挡并进入 2.5s 破防", combat.block_pips == 5 and combat.block_break_timer > 2.3 and not player.blocking and not combat.blocking and combat.block_requires_release and player.block_needs_release)
	_check("破防期间 HUD 显示破防短提示且不显示衰减条", cp._block_label.visible and cp._block_label.text.contains("破防") and not cp._shield_bar.visible and not cp._shield_bg.visible)
	await _frames(30)
	_check("破防仍按住右键不会重新格挡", not player.blocking and not combat.blocking and combat.block_requires_release)
	while combat.block_break_timer > 0.0:
		await physics_frame
		await process_frame
	await _frames(4)
	_check("破防结束但右键未松开仍不能格挡（需松开重按）", combat.block_break_timer == 0.0 and not player.blocking and combat.block_requires_release and not combat.block_can_start())
	await _send_mouse(MOUSE_BUTTON_RIGHT, false)
	await _frames(3)
	await _frames(24)
	await _send_mouse(MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	_check("破防结束后松开再按恢复格挡", player.blocking and combat.blocking)
	main.open_pause()
	await _frames(2)
	_check("长按格挡 + Esc 暂停立即强制释放并进入释放锁", main.pause_menu.is_open and not player.blocking and not combat.blocking and not player.block_requested and combat.block_requires_release and player.block_needs_release)
	await _frames(2)
	main.pause_menu.resume()
	await _frames(4)
	_check("暂停恢复后右键仍按住不会自动续上格挡", not player.blocking and not combat.blocking and combat.block_requires_release)
	await _send_mouse(MOUSE_BUTTON_RIGHT, false)
	await _frames(3)
	await _frames(24)
	await _send_mouse(MOUSE_BUTTON_RIGHT, true)
	await _frames(3)
	_check("暂停恢复后松开再按可重新格挡", player.blocking and combat.blocking)
	await _send_mouse(MOUSE_BUTTON_RIGHT, false)
	await _frames(2)

	print("--- 5 醉意与快捷栏数据：全 ×0 不异常满红/满档 ---")
	_reset_block_test_state()
	await _frames(2)
	combat.set_tipsy(0)
	for i in range(combat.wine_counts.size()):
		combat.wine_counts[i] = 0
	main._update_combat_hud()
	await _frames(2)
	var ch0: Dictionary = main.get_combat_hooks()
	var b0: Dictionary = cp.get_bar_flags()
	_check("快捷栏全 ×0 且醉意 0：文本与档位保持清醒", combat.tipsy == 0.0 and combat.tier() == 0 and combat.tier_name() == "清醒" and cp._gourd_label.text == "醉意 0 · 清醒" and ch0.get("tipsy_value", -1) == 0 and ch0.get("tipsy_tier_name", "") == "清醒")
	_check("快捷栏四个标签都显示 ×0", cp._qb_labels.size() == 4 and cp._qb_labels[0].text.contains("×0") and cp._qb_labels[1].text.contains("×0") and cp._qb_labels[2].text.contains("×0") and cp._qb_labels[3].text.contains("×0"))
	_check("醉意 0 不显示大块红色/满档填充与红边", not cp._gourd_fill.visible and not cp._tipsy_bar_fill.visible and cp._tipsy_bar_bg.visible and cp._tipsy_bar_ptr.visible and cp._tipsy_edges[0].color.a == 0.0 and not b0.get("gourd_fill_visible", true) and not b0.get("tipsy_bar_fill_visible", true) and int(cp._tipsy_bar_fill.offset_right) == 100)
	var seq_before: int = main.tipsy_change_seq
	for i in range(4):
		main._try_drink(i + 1)
		await _frames(1)
	_check("全 ×0 按 1–4 只登记空槽，不改醉意/不触发变化", combat.tipsy == 0.0 and combat.tier() == 0 and main.tipsy_change_seq == seq_before and not main.tipsy_changing and main.tipsy_direction == 0 and cp._empty_x.visible and not cp._gourd_fill.visible and not cp._tipsy_bar_fill.visible)
	_check("空槽事件与醉意变化字段分离暴露 Hy", main.get_combat_hooks().get("tipsy_changed_by_empty", true) == false and main.get_combat_hooks().get("tipsy_change_source", "") == "none" and not main.get_combat_hooks().get("empty_slot_events", []).is_empty())
	combat.wine_counts[0] = 1
	var seq_pre_drink: int = main.tipsy_change_seq
	main._try_drink(1)
	var guard: int = 0
	while guard < 600 and main.tipsy_change_seq == seq_pre_drink:
		await process_frame
		guard += 1
	var saw_change: bool = main.tipsy_changing
	var saw_gain_dir: bool = main.tipsy_direction > 0
	var saw_hud_fill: bool = cp._tipsy_bar_fill.visible and cp._gourd_fill.visible
	_check("喝酒后醉意才变化：值 12 / 档位清醒 / HUD 填充出现", combat.tipsy == 12.0 and combat.tier() == 0 and cp._gourd_label.text == "醉意 12 · 清醒" and saw_change and saw_gain_dir and saw_hud_fill and cp._tipsy_bar_fill.visible and cp._gourd_fill.visible)
	var ch12: Dictionary = main.get_combat_hooks()
	_check("Hy 暴露变化序列/方向/来源与档位", int(ch12.get("tipsy_change_seq", 0)) > seq_pre_drink and ch12.get("tipsy_change_source", "") == "gain" and ch12.get("tipsy_value", -1) == 12 and ch12.get("tipsy_tier", -1) == 0)
	_check("醉意 12 的填充未满档且非红色警告", cp._tipsy_bar_fill.offset_right < 100.0 + 182.0 * 0.2 and cp._gourd_fill.offset_top > 560.0 and cp._tipsy_edges[0].color.a == 0.0)
	for i in range(combat.wine_counts.size()):
		combat.wine_counts[i] = 0
	main._update_combat_hud()
	await _frames(2)
	_check("把剩余酒清零不清空/不改写当前醉意 12", combat.tipsy == 12.0 and combat.tier() == 0 and cp._gourd_label.text == "醉意 12 · 清醒" and cp._tipsy_bar_fill.visible and cp._tipsy_bar_fill.offset_right < 100.0 + 182.0 * 0.2)
	_check("HUD 条显隐字段同步给 Hy", cp.get_bar_flags().get("tipsy_bar_fill_visible", false) == true and cp.get_bar_flags().get("gourd_fill_visible", false) == true and main.get_combat_hooks().get("hud_bars", {}).has("decay_bar_visible"))

	print("--- 6 启动时清除旧档且不自动读档（新实例） ---")
	PrologueSave.save_dict({
		"version": PrologueConfig.RUN_VERSION,
		"prologue_done": true,
		"mainline_started": true,
		"selection": {"name": "沈酩", "gender": "男"},
		"applied": {"name": "沈酩", "gender": "男"},
		"progress": {},
		"saved_at_unix": 1,
	})
	RunSave.clear()
	main.queue_free()
	await _frames(3)
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(4)
	pro = main.prologue
	_check("旧 PrologueSave 启动时清除，不自动显示沈酩/132 血", not PrologueSave.exists() and pro.player_name == "" and pro.opening_active and not pro.confirmed and main.player.max_hp == GameConfig.PLAYER_MAX_HP and (pro._name_label == null or not pro._name_label.visible))
	PrologueSave.clear()
	RunSave.clear()
	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	quit(1 if fails.size() > 0 else 0)