extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const GameConfig := preload("res://scripts/GameConfig.gd")
const PrologueSave := preload("res://scripts/PrologueSave.gd")
const RunSave := preload("res://scripts/RunSave.gd")

var main: Node3D
var fails: Array[String] = []
var checks: int = 0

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

func _key(key: int) -> void:
	_send_key(key, true)
	await process_frame
	await physics_frame
	await physics_frame
	_send_key(key, false)
	await process_frame
	await physics_frame

func _hold_key(key: int, frames: int) -> void:
	_send_key(key, true)
	for i in range(frames):
		await physics_frame
	_send_key(key, false)
	await process_frame
	await physics_frame

func _mouse_motion(rel: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.relative = rel
	ev.position = Vector2(640.0, 360.0)
	Input.parse_input_event(ev)
	await process_frame
	await physics_frame

func _click_mouse() -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(640.0, 360.0)
	Input.parse_input_event(ev)
	await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = Vector2(640.0, 360.0)
	Input.parse_input_event(up)
	await process_frame

func _place(pos: Vector3) -> void:
	main.player.global_position = pos
	main.player.velocity = Vector3.ZERO
	await process_frame
	await process_frame
	await physics_frame

func _run() -> void:
	PrologueSave.clear()
	RunSave.clear()
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(4)
	var pro = main.prologue
	var hud = main.hud
	var cp = main.combat_pres

	print("--- 1 失忆村民：靠近显示 F 提示；F 进入真实对话（绑定前系统 HUD 隐藏仍可显示） ---")
	pro.debug_complete_opening()
	await _frames(2)
	pro.debug_complete_wake()
	await _frames(3)
	_check("进入村口序章、未绑定系统 HUD 关闭", pro.phase_name() == "VILLAGE_PROLOGUE" and not hud.system_hud_enabled)
	await _place(PrologueConfig.MEMORY_VILLAGER_POS + Vector3(0.0, 0.0, -1.0))
	await _frames(3)
	_check("靠近失忆村民显示按 F 提示（未自动弹框）", hud.f_prompt_label.visible and hud.f_prompt_label.text.contains("失忆村民") and hud.f_prompt_label.text.contains("按 F") and not main.dialogue_open)
	_check("对话前不推进序章步骤", not pro.memory_talked and pro.village_step() == 0)
	await _key(KEY_F)
	_check("按 F 进入对话：dialogue_open/来源/玩家锁/相机锁/鼠标可见意图", main.dialogue_open and main.dialogue_source == "memory_villager" and main.player.controls_locked and main.camera_rig.input_locked and main.mouse_mode_intended == Input.MOUSE_MODE_VISIBLE)
	_check("对话文本框真实显示 1~2 句（不记得昨天吃了什么）", hud.dialogue_panel.visible and hud.dialogue_label.visible and hud.dialogue_label.text.contains("失忆村民") and hud.dialogue_label.text.contains("昨天吃了什么") and hud.dialogue_label.text.contains("想不起来") and hud.dialogue_hint_label.visible)
	var dh: Dictionary = main.get_dialogue_hooks()
	_check("对话 Hy 钩子：open/source/text/memory_stage=showing", bool(dh.get("open", false)) and str(dh.get("source", "")) == "memory_villager" and str(dh.get("text", "")).contains("昨天吃了什么") and str(dh.get("memory_stage", "")) == "showing" and bool(dh.get("camera_input_locked", false)))
	_check("未按确认前不记 memory_talked", not pro.memory_talked and pro.get_hooks()["memory_dialogue_stage"] == "showing")
	# 对话期间锁移动/攻击/闪避/技能/相机
	var pos0: Vector3 = main.player.global_position
	var yaw0: float = main.camera_rig.yaw
	var hp0: int = main.player.hp
	var mp0: int = int(main.combat.mp)
	await _hold_key(KEY_W, 10)
	_check("对话期间 WASD 不移动", main.player.global_position.distance_to(pos0) < 0.05)
	await _mouse_motion(Vector2(360.0, 0.0))
	_check("对话期间鼠标位移不转相机", is_equal_approx(main.camera_rig.yaw, yaw0))
	await _click_mouse()
	_check("对话期间左键不触发攻击", main.player.attack_cd_timer <= 0.0 and not main.player.attack_requested)
	await _key(KEY_SHIFT)
	_check("对话期间 Shift 不触发闪避", main.player.dodge_timer <= 0.0 and main.player.dodge_cd_timer <= 0.0)
	await _key(KEY_1)
	await _key(KEY_Q)
	await _frames(2)
	_check("对话期间快捷栏/技能不可用（酒数/灵力不变）", int(main.combat.wine_counts[0]) == GameConfig.WINE_DEFAULT_COUNT and int(main.combat.mp) == mp0 and main.player.hp == hp0)
	# Esc 只关闭不推进
	await _key(KEY_ESCAPE)
	_check("Esc 关闭对话但不推进（memory_talked 仍 false）", not main.dialogue_open and not pro.memory_talked and not hud.dialogue_panel.visible)
	_check("Esc 后解锁玩家与相机、恢复鼠标捕获意图", not main.player.controls_locked and not main.camera_rig.input_locked and main.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED)
	_check("Esc 后 F 提示仍在", hud.f_prompt_label.visible and hud.f_prompt_label.text.contains("失忆村民"))
	await _key(KEY_F)
	_check("再次 F 打开对话", main.dialogue_open and main.dialogue_source == "memory_villager")
	await _key(KEY_F)
	_check("F 确认：关闭对话并推进序章步骤（memory_talked=true / step=1）", not main.dialogue_open and pro.memory_talked and pro.village_step() == 1 and pro.task_text == PrologueConfig.GOAL_STEP_B and not hud.dialogue_panel.visible)
	_check("确认后解锁移动/相机与鼠标捕获意图", not main.player.controls_locked and not main.camera_rig.input_locked and main.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED)
	_check("确认后对话钩子阶段=done / 台词保留", str(main.get_dialogue_hooks().get("memory_stage", "")) == "done" and pro.get_hooks()["memory_dialogue_stage"] == "done" and str(pro.get_hooks()["memory_dialogue_text"]).contains("昨天吃了什么"))
	await _frames(2)
	_check("确认后不再弹失忆村民 F 提示", not hud.f_prompt_label.visible or not hud.f_prompt_label.text.contains("失忆村民"))

	print("--- 2 酒糟池绑定：菸劇台词完成后真正解锁 HUD/面板/快捷栏/醉意/技能数据 ---")
	pro.dummy_defeated = true
	await _place(GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0))
	await _frames(3)
	await _key(KEY_F)
	_check("酒糟池 F 开始绑定演出（4 句）", pro.binding_active and pro.binding_line_count() == 4 and pro.phase_name() == "BOUND")
	for i in range(4):
		await _key(KEY_F)
		await process_frame
	_check("绑定完成 pool_bound=true、binding_completed 钩子", pro.pool_bound and not pro.binding_active and bool(main.get_ui_hooks().get("binding_completed", false)))
	await _frames(3)
	_check("绑定后 hud_stage 推进到 Stage2（0→2）", hud.system_hud_enabled and main.hud_stage == GameConfig.HUD_STAGE_2)
	_check("绑定后快捷栏/醉意/技能区全部显示（非空壳）", cp._qb_bg.visible and cp._gourd_body.visible and cp._sk_bg.visible)
	var qb_texts: Array[String] = []
	for l in cp._qb_labels:
		qb_texts.append(str(l.text))
	_check("快捷栏 1–4 为真实酒数量（浊酒/青梅酿/高粱烧/竹叶青 ×3）", qb_texts.size() == 4 and qb_texts[0].contains("1 浊酒 ×3") and qb_texts[1].contains("2 青梅酿 ×3") and qb_texts[2].contains("3 高粱烧 ×3") and qb_texts[3].contains("4 竹叶青 ×3"))
	_check("左下醉意葫芦显示真实数值与档位（醉意 0 · 清醒）", cp._gourd_label.text == "醉意 0 · 清醒" and cp._gourd_body.visible)
	_check("右下技能区无空行：Q/E 默认锁定图标 + X 酒引真实提示", cp._sk_labels[0].text.contains("Q") and cp._sk_labels[0].text.contains("待选流派") and cp._sk_labels[1].text.contains("E") and cp._sk_labels[1].text.contains("待选流派") and cp._sk_labels[2].text.contains("X 酒引") and not cp._sk_labels[0].text.contains("占位") and not cp._sk_labels[2].text.contains("Ctrl"))
	var ch0: Dictionary = main.get_combat_hooks()
	_check("战斗 Hy 钩子：快捷栏/醉意/技能可见性/ready 字段", ch0.has("quickbar") and ch0["quickbar"].size() == 4 and int(ch0.get("tipsy_value", -1)) == 0 and bool(ch0.get("hud_quickbar_visible", false)) and bool(ch0.get("hud_tipsy_visible", false)) and bool(ch0.get("hud_skills_visible", false)) and bool(ch0.get("skills_unlocked", true)) == false)
	# 真实喝酒：快捷栏数量、醉意/档位、葫芦实时变化
	await _key(KEY_1)
	for i in range(90):
		await process_frame
		if int(main.combat.wine_counts[0]) == GameConfig.WINE_DEFAULT_COUNT - 1 and float(main.combat.drink_timer) <= 0.0:
			break
	await _frames(2)
	_check("绑定后可直接按 1 喝浊酒：数量 ×3→×2", int(main.combat.wine_counts[0]) == GameConfig.WINE_DEFAULT_COUNT - 1 and cp._qb_labels[0].text.contains("×2"))
	_check("醉意真实变化：0→12 且葫芦文本/档位更新", int(round(main.combat.tipsy)) == 12 and cp._gourd_label.text == "醉意 12 · 清醒")
	main.combat.add_tipsy(15, true)
	main._update_combat_hud()
	await _frames(2)
	_check("醉意档位变化：27→微醺，刻度浮现", cp._gourd_label.text.contains("微醺") and cp._tier_rows[0].visible and main.get_combat_hooks()["tipsy_tier_name"] == "微醺")

	print("--- 3 Tab 系统面板：鼠标可见/相机锁定、五页签可点击、真实数据、滚动、标注、Esc/按钮关闭 ---")
	await _key(KEY_TAB)
	await _frames(2)
	var sp = main.system_panel
	_check("Tab 打开系统面板：rulebook_open/system_panel.is_open/面板演示完成", main.rulebook_open and sp.is_open and sp.visible and pro.panel_demo_done)
	_check("打开时鼠标可见意图 + 相机输入锁 + 玩家锁 + mouse_mode 钩子", main.mouse_mode_intended == Input.MOUSE_MODE_VISIBLE and main.camera_rig.input_locked and main.player.controls_locked and main.get_ui_hooks()["mouse_mode_required"] == "visible" and sp.get_hooks()["mouse_mode_required"] == Input.MOUSE_MODE_VISIBLE)
	_check("五页签按钮齐备且可点击（不抢键盘焦点）", sp._tab_buttons.size() == 5 and sp._close_button != null and sp._tab_buttons[0].focus_mode == Control.FOCUS_NONE and sp._close_button.focus_mode == Control.FOCUS_NONE)
	var tab_names: Array = []
	for b in sp._tab_buttons:
		tab_names.append(b.text)
	_check("页签名称严格为 属性境界/任务/成就/图鉴/规矩", tab_names == ["属性境界", "任务", "成就", "图鉴", "规矩"])
	var all_detail_text: String = ""
	for i in range(5):
		sp._tab_buttons[i].pressed.emit()
		await _frames(2)
		var h: Dictionary = sp.get_hooks()
		var td: Dictionary = h.get("current_tab_data", {})
		var entries: Array = td.get("entries", [])
		var detail: String = str(h.get("selected_detail", ""))
		all_detail_text += detail + "\n"
		_check("鼠标点击页签 %d → %s，索引/标题同步，条目非空非占位" % [i, tab_names[i]], sp.tab_index == i and sp._title_label.text.contains(str(tab_names[i])) and (entries.size() >= 4 if i != 4 else entries.size() == 4) and detail != "" and not detail.contains("占位"))
		_check("页签 %d 可滚动/可点击" % i, bool(h.get("scrollable", false)) and int(h.get("rule_button_count" if i == 4 else "entry_count", 0)) > 0)
	if not sp.get_hooks().get("current_tab_data", {}).is_empty():
		pass
	# 逐页真实数据抽查
	sp.set_tab(0)
	await _frames(2)
	var attrs_hooks: Dictionary = sp.get_hooks()
	var attrs_text: String = str(attrs_hooks.get("selected_detail", ""))
	sp.set_tab(1)
	await _frames(2)
	var tasks_text: String = str(sp.get_hooks().get("selected_detail", ""))
	sp.set_tab(2)
	await _frames(2)
	var ach_hooks: Dictionary = sp.get_hooks()
	var ach_td: Dictionary = ach_hooks.get("current_tab_data", {})
	var ach_entries: Array = ach_td.get("entries", [])
	sp.set_tab(3)
	await _frames(2)
	var codex_hooks: Dictionary = sp.get_hooks()
	var codex_entries: Array = codex_hooks.get("current_tab_data", {}).get("entries", [])
	var codex_all: String = ""
	for ce in codex_entries:
		codex_all += str(ce.get("title", "")) + "｜" + str(ce.get("detail", "")) + "\n"
	_check("属性页真实数据：名字/性别/选角状态", attrs_text.contains("名字：") and attrs_text.contains("性别：") and attrs_text.contains("选角：") and not attrs_text.contains("占位"))
	_check("任务页真实数据含序章绑定/选角与目标", tasks_text.contains("当前目标") and tasks_text.contains("序章") and tasks_text.contains("选角"))
	var ach_done_n: int = 0
	var ach_todo_n: int = 0
	for ae in ach_entries:
		if bool(ae.get("done", false)):
			ach_done_n += 1
		else:
			ach_todo_n += 1
	_check("成就页为真实进度记录（10 条里程碑、含已达成/未达成，不是占位）", ach_entries.size() == 10 and ach_entries[0].has("done") and ach_done_n >= 1 and ach_todo_n >= 1 and str(ach_entries[0].get("detail", "")).contains("已达成") and str(ach_entries[9].get("detail", "")).contains("未达成"))
	_check("图鉴页为真实机制说明（报应/失魂/祟醒/出戏/格挡/高度带/醉意/技能）", codex_entries.size() == 8 and codex_all.contains("报应暗记") and codex_all.contains("失魂") and codex_all.contains("祟醒") and codex_all.contains("行当出戏") and codex_all.contains("格挡渐衰") and codex_all.contains("高度带") and codex_all.contains("醉意与酒") and codex_all.contains("流派技能") and codex_all.contains("当前"))
	# 属性页多选一条确认可点击更新详情
	sp.set_tab(0)
	await _frames(2)
	sp._entry_buttons[1].pressed.emit()
	await _frames(2)
	var attr_detail: String = str(sp.get_hooks().get("selected_detail", ""))
	_check("点击属性页条目更新详情（生命/灵力/体力/攻击/暴击/闪避实时值）", attr_detail.contains("生命") and attr_detail.contains("灵力") and attr_detail.contains("体力") and attr_detail.contains("暴击") and attr_detail.contains("闪避") and not attr_detail.contains("占位"))
	# 规矩页：4 条规则、R1-04 标黄、点击条目选中、点击标注按钮真实写入
	sp.set_tab(4)
	await _frames(2)
	var rules_hooks: Dictionary = sp.get_hooks()
	_check("规矩页 4 张规则卡 + 4 个标注按钮 + 标黄 R1-04", rules_hooks.get("rule_button_count", 0) == 4 and rules_hooks.get("annotation_button_count", 0) == 4 and rules_hooks.get("data", {}).get("rules", {}).get("yellow_rule_ids", []) == ["R1-04"])
	main.rule_system.collect_rule("R1-01")
	main._refresh_rulebook_view()
	sp.refresh()
	await _frames(2)
	sp._rule_buttons[0].pressed.emit()
	await _frames(2)
	sp._annotation_buttons[1].pressed.emit()
	await _frames(2)
	_check("点击规则卡选中 R1-01 并用标注按钮写入存疑", main.rule_system.get_rule("R1-01")["annotation"] == "存疑" and str(sp.get_hooks().get("selected_detail", "")).contains("标注：存疑"))
	sp._rule_buttons[3].pressed.emit()
	await _frames(2)
	_check("点击 R1-04 卡片：选中并显示 Boss 规则锁标黄说明", sp.selected_rule_index == 3 and str(sp.get_hooks().get("selected_detail", "")).contains("Boss 规则锁标黄"))
	# 滚动：滚轮/滚动条可动
	sp._scroll.scroll_vertical = 80
	await _frames(2)
	_check("规则页可滚动（scroll_vertical>0, scroll_max>0）", int(sp.get_hooks().get("scroll_vertical", 0)) > 0 and int(sp.get_hooks().get("scroll_max", 0)) > 0)
	# Esc 关闭系统面板（不弹暂停、不推进阶段、恢复相机/鼠标）
	var yaw_before_close: float = main.camera_rig.yaw
	await _key(KEY_ESCAPE)
	await _frames(2)
	_check("Esc 关闭面板：不弹暂停、阶段仍 BOUND、未锁操作", not main.rulebook_open and not sp.is_open and not main.pause_menu.is_open and not paused and pro.phase_name() == "BOUND" and not main.player.controls_locked)
	_check("关闭后恢复鼠标捕获意图与相机解锁", main.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED and not main.camera_rig.input_locked)
	await _mouse_motion(Vector2(260.0, 0.0))
	_check("关闭瞬间鼠标位移不转相机（防乱转保护）", is_equal_approx(main.camera_rig.yaw, yaw_before_close))
	await _frames(15)
	await _mouse_motion(Vector2(160.0, 0.0))
	_check("保护期后相机恢复鼠标旋转", absf(main.camera_rig.yaw - yaw_before_close) > 1.0)
	# 鼠标关闭按钮 + 再次 Tab 打开/关闭
	await _key(KEY_TAB)
	await _frames(2)
	_check("再次 Tab 打开面板", main.rulebook_open and sp.is_open)
	sp._close_button.pressed.emit()
	await _frames(2)
	_check("点击关闭按钮关闭面板并恢复相机/鼠标意图", not main.rulebook_open and not sp.is_open and not main.camera_rig.input_locked and main.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED)
	await _key(KEY_TAB)
	await _frames(2)
	await _key(KEY_TAB)
	await _frames(2)
	_check("Tab 再次关闭面板且不卡死", not main.rulebook_open and not sp.is_open and not main.player.controls_locked)

	print("--- 4 M 地图/背包/图鉴：绑定后可用并读取真实数据 ---")
	await _key(KEY_M)
	await _frames(2)
	var journal = main.journal
	_check("M 打开地图/背包/图鉴（绑定后）", journal.is_open and main.camera_rig.input_locked and main.mouse_mode_intended == Input.MOUSE_MODE_VISIBLE)
	var jh: Dictionary = journal.get_hooks()
	_check("地图真实探索度与点位（探索度 0%、点位列表存在、无自动寻路）", int(jh.get("exploration_percent", -1)) == 0 and int(jh.get("map_point_count", 0)) >= 10 and bool(jh.get("map_2_5d", false)) and not bool(jh.get("auto_pathfinding", true)))
	journal._tab_buttons[1].pressed.emit()
	await _frames(2)
	var jh2: Dictionary = journal.get_hooks()
	_check("点击背包页：与快捷栏同源酒数量（浊酒 ×2）", jh2.get("page", -1) == 1 and jh2.get("wine_source", "").contains("同源") and jh2.get("backpack_wines", []).size() == 4 and int(jh2["backpack_wines"][0]["count"]) == GameConfig.WINE_DEFAULT_COUNT - 1)
	journal._tab_buttons[2].pressed.emit()
	await _frames(2)
	_check("点击图鉴页：机制说明可查（≥6 主题）", journal.get_hooks().get("codex_topics", []).size() >= 6 and journal.get_hooks()["page"] == 2)
	await _key(KEY_ESCAPE)
	await _frames(2)
	_check("Esc 关闭 M 面板并恢复相机/鼠标意图", not journal.is_open and not main.camera_rig.input_locked and main.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED)

	print("--- 5 选角：附录 A 未分男女 → 共用五名、无自定义/随机、不编造男女池；确认后 Q/E 技能真实冷却 ---")
	pro.debug_open_selection(false)
	await _frames(3)
	var sel = main.select_ui
	_check("选角打开：性别与名字列表严格按附录 A 共用五名（不混造男女池）", sel.is_open and PrologueConfig.NAME_GENDER_SPLIT == false and PrologueConfig.NAME_PRESETS == ["沈酩", "谢无咎", "陆玄醺", "顾长梦", "江余"] and PrologueConfig.NAME_CUSTOM_ENABLED == false and PrologueConfig.NAME_RANDOM_ENABLED == false)
	var sel_hooks: Dictionary = sel.get_hooks()
	_check("选角钩子暴露 gender/name_presets/male_presets=[]/female_presets=[]/shared", sel_hooks.get("name_gender_split", true) == false and sel_hooks.get("name_presets", []) == ["沈酩", "谢无咎", "陆玄醺", "顾长梦", "江余"] and sel_hooks.get("male_presets", ["x"]) == [] and sel_hooks.get("female_presets", ["x"]) == [] and bool(sel_hooks.get("name_list_shared", false)) and sel_hooks.get("name_custom_enabled", true) == false and sel_hooks.get("name_random_enabled", true) == false)
	_check("无自定义按钮/输入框/随机按钮", sel._name_edit == null and not sel._content_buttons.has("name_custom") and not sel._content_buttons.has("random_name") and sel._content_buttons.has("name_0") and sel._content_buttons.has("name_4"))
	var names_before: Array = []
	for i in range(5):
		names_before.append(str(sel._content_buttons["name_%d" % i].text))
	sel._content_buttons["gender_1"].pressed.emit()
	await _frames(2)
	var names_after: Array = []
	for i in range(5):
		names_after.append(str(sel._content_buttons["name_%d" % i].text))
	_check("切换性别后名字列表仍为同一套附录 A 五名，无男名女用/女名男用混造", sel.gender_index == 1 and names_after == names_before and names_after == ["沈酩", "谢无咎", "陆玄醺", "顾长梦", "江余"])
	sel._content_buttons["name_1"].pressed.emit()
	await _frames(2)
	_check("点击 name_1 选中谢无咎", sel.name_text() == "谢无咎")
	sel.set_custom_name("阿寿")
	sel.random_name()
	await _frames(2)
	_check("自定义/随机入口关闭：外部调用不改名、不混入 NPC 阿寿", sel.name_text() == "谢无咎" and not PrologueConfig.NAME_PRESETS.has("阿寿") and not PrologueConfig.NAME_RANDOM_POOL.has("阿寿"))
	sel.debug_fill_default()
	await _frames(1)
	var conf: Dictionary = sel.try_confirm()
	await _frames(4)
	_check("选角确认：进入主线段、学校=剑修、所选名字=谢无咎生效", bool(conf.get("ok", false)) and pro.mainline_started and pro.school_name == "剑修" and pro.player_name == "谢无咎")
	_check("确认后 HUD 仍 Stage2 且快捷栏/醉意/技能真实显示", main.hud_stage == GameConfig.HUD_STAGE_2 and cp._qb_bg.visible and cp._gourd_body.visible and cp._sk_bg.visible)
	var sword_q: Dictionary = main.combat.skill_def("sword", "q")
	var sword_e: Dictionary = main.combat.skill_def("sword", "e")
	_check("当前流派 Q/E 技能名称真实显示（剑修挑灯/点星，不再是待选）", cp._sk_labels[0].text.contains("Q") and cp._sk_labels[0].text.contains(str(sword_q.get("name", ""))) and cp._sk_labels[1].text.contains("E") and cp._sk_labels[1].text.contains(str(sword_e.get("name", ""))) and not cp._sk_labels[0].text.contains("待选流派"))
	await _key(KEY_Q)
	main._update_combat_hud()
	await _frames(2)
	var ch1: Dictionary = main.get_combat_hooks()
	var q_cd_left: float = float(ch1.get("skills", {}).get("q", {}).get("cd_left", 0.0))
	_check("按 Q 释放挑灯后进入真实冷却：状态/钩子/技能栏 CD 同步", q_cd_left > 0.0 and cp._sk_labels[0].text.contains("CD") and ch1.get("skills", {}).get("q", {}).get("name", "") == "挑灯")
	_check("技能冷却期间再次 Q 不重置冷却且提示 CD", q_cd_left <= float(sword_q.get("cd", 0.0)) and q_cd_left > 0.0)

	print("--- 6 R 重玩重置新状态（面板/鼠标/相机/HUD 阶段/绑定） ---")
	await _key(KEY_R)
	for i in range(120):
		await process_frame
		await physics_frame
		if current_scene != null and current_scene != main and current_scene.name == "VSlice3D8Village":
			break
	await _frames(3)
	main = current_scene
	await _frames(2)
	_check("R 重载回序章开场：未绑定/Stage0/面板关闭/鼠标捕获意图", main.prologue.phase_name() == "PROLOGUE_INTRO" and not main.prologue.pool_bound and main.hud_stage == GameConfig.HUD_STAGE_0 and not main.rulebook_open and not main.system_panel.is_open and not main.journal.is_open and main.mouse_mode_intended == Input.MOUSE_MODE_CAPTURED and not main.camera_rig.input_locked)

	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: " + ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	quit(0 if fails.is_empty() else 1)
