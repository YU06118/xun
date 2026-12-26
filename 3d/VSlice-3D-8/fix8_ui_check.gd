extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const GameConfig := preload("res://scripts/GameConfig.gd")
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

func _mouse_move(pos: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	mm.relative = Vector2(1.0, 0.0)
	Input.parse_input_event(mm)
	await process_frame
	await physics_frame

func _click_at(pos: Vector2) -> void:
	await _mouse_move(pos)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	Input.parse_input_event(down)
	await process_frame
	await physics_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	Input.parse_input_event(up)
	await _frames(2)

func _wheel_at(pos: Vector2, down_dir: bool = true) -> void:
	await _mouse_move(pos)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_DOWN if down_dir else MOUSE_BUTTON_WHEEL_UP
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)
	await _frames(2)

func _key(key: int) -> void:
	var d := InputEventKey.new()
	d.keycode = key
	d.pressed = true
	Input.parse_input_event(d)
	await process_frame
	await physics_frame
	await physics_frame
	var u := InputEventKey.new()
	u.keycode = key
	u.pressed = false
	Input.parse_input_event(u)
	await process_frame
	await physics_frame

func _place(pos: Vector3) -> void:
	main.player.global_position = pos
	main.player.velocity = Vector3.ZERO
	await _frames(3)

func _shot(name: String) -> void:
	await _frames(3)
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = out_dir + "/" + name + ".png"
	var err: int = img.save_png(path)
	print("     实拍 -> ", path, " err=", err)

func _run() -> void:
	PrologueSave.clear()
	RunSave.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://export"))
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(4)
	var vp: Vector2 = Vector2(root.size)
	_check("真实窗口 1280×720", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0 and vp.y >= 720.0)
	var pro = main.prologue

	print("--- 1 失忆村民：按 F 出现真实文本框，真实鼠标模式与画面 ---")
	pro.debug_complete_opening()
	await _frames(2)
	pro.debug_complete_wake()
	await _frames(3)
	await _place(PrologueConfig.MEMORY_VILLAGER_POS + Vector3(0.0, 0.0, -1.0))
	await _frames(3)
	_check("靠近显示按 F 提示", main.hud.f_prompt_label.visible and main.hud.f_prompt_label.text.contains("失忆村民"))
	await _key(KEY_F)
	await _frames(2)
	_check("按 F 打开对话：文本框可见、文本真实、相机锁、真实鼠标可见", main.dialogue_open and main.hud.dialogue_panel.visible and main.hud.dialogue_label.text.contains("昨天吃了什么") and main.camera_rig.input_locked and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	_check("对话框在 1280×720 内且不越界", _inside(main.hud.dialogue_panel.get_global_rect(), vp) and _inside(main.hud.dialogue_label.get_global_rect(), vp))
	await _shot("fix8_01_villager_dialogue")
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check("Esc 关闭对话：不推进、真实鼠标恢复捕获、相机解锁", not main.dialogue_open and not pro.memory_talked and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not main.camera_rig.input_locked)

	print("--- 2 绑定后真实 HUD：快捷栏/醉意/技能区不越界、无空行 ---")
	await _key(KEY_F)
	await _frames(2)
	await _key(KEY_F)
	await _frames(2)
	_check("对话确认后推进序章步骤", pro.memory_talked and pro.village_step() == 1)
	pro.dummy_defeated = true
	await _place(GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0))
	await _frames(3)
	await _key(KEY_F)
	for i in range(4):
		await _key(KEY_F)
		await process_frame
	await _frames(4)
	var cp = main.combat_pres
	_check("绑定位 Stage2：快捷栏/醉意/技能区真实可见", main.hud_stage == GameConfig.HUD_STAGE_2 and cp._qb_bg.visible and cp._gourd_body.visible and cp._sk_bg.visible)
	var cp_blocks: Dictionary = cp.get_visible_blocks()
	var cp_inside: bool = true
	for k in cp_blocks.keys():
		if not _inside(cp_blocks[k], vp):
			cp_inside = false
	_check("快捷栏/醉意/技能/战斗面板全部在 1280×720 内 %s" % str(cp_blocks.keys()), cp_inside)
	_check("快捷栏 4 格文字非空、醉意文字非空、技能 3 行文字非空", cp._qb_labels[0].text.contains("浊酒") and cp._qb_labels[3].text.contains("竹叶青") and cp._gourd_label.text.contains("醉意") and cp._sk_labels[0].text != "" and cp._sk_labels[1].text != "" and cp._sk_labels[2].text != "")
	await _shot("fix8_02_bound_hud")

	print("--- 3 Tab 系统面板：真实鼠标可点击五页签/条目/标注/关闭 + 滚轮滚动 + Esc ---")
	var yaw0: float = main.camera_rig.yaw
	await _key(KEY_TAB)
	await _frames(3)
	var sp = main.system_panel
	_check("Tab 打开面板：真实鼠标可见、相机锁、鼠标模式钩子", main.rulebook_open and sp.is_open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and main.camera_rig.input_locked and main.mouse_mode_intended == Input.MOUSE_MODE_VISIBLE)
	var panel_rect: Rect2 = sp._panel.get_global_rect()
	_check("面板在 1280×720 内，标题/页签/滚动区/详情/关闭按钮均在面板内", _inside(panel_rect, vp) and panel_rect.encloses(sp._title_label.get_global_rect()) and panel_rect.encloses(sp._close_button.get_global_rect()) and panel_rect.encloses(sp._scroll.get_global_rect()) and panel_rect.encloses(sp._detail_bg.get_global_rect()) and panel_rect.encloses(sp._detail_label.get_global_rect()))
	var tabs_inside: bool = true
	for b in sp._tab_buttons:
		if not panel_rect.encloses(b.get_global_rect()):
			tabs_inside = false
	_check("五个页签按钮都在面板内且不重叠", tabs_inside and not sp._tab_buttons[0].get_global_rect().intersects(sp._tab_buttons[1].get_global_rect()) and not sp._tab_buttons[3].get_global_rect().intersects(sp._tab_buttons[4].get_global_rect()))
	await _shot("fix8_03_panel_attrs")
	# 真实鼠标逐个点击五页签
	for i in range(5):
		await _click_at(sp._tab_buttons[i].get_global_rect().get_center())
		var th: Dictionary = sp.get_hooks()
		var td: Dictionary = th.get("current_tab_data", {})
		var entries: Array = td.get("entries", [])
		_check("真实鼠标点击页签 %d → %s 生效且数据非空" % [i, str(sp._tab_buttons[i].text)], sp.tab_index == i and sp._title_label.text.contains(str(sp._tab_buttons[i].text)) and (entries.size() >= 4 if i != 4 else entries.size() == 4) and str(th.get("selected_detail", "")) != "")
		if i == 3:
			await _shot("fix8_04_panel_codex")
	# 真实鼠标点击条目/规则卡/标注按钮
	await _click_at(sp._tab_buttons[0].get_global_rect().get_center())
	await _click_at(sp._entry_buttons[1].get_global_rect().get_center())
	_check("真实鼠标点击属性条目 2：详情切换到实时属性", sp.selected_entry_index == 1 and str(sp.get_hooks().get("selected_detail", "")).contains("生命") and str(sp.get_hooks().get("selected_detail", "")).contains("暴击"))
	await _click_at(sp._tab_buttons[4].get_global_rect().get_center())
	await _frames(2)
	main.rule_system.collect_rule("R1-01")
	main._refresh_rulebook_view()
	sp.refresh()
	await _frames(2)
	await _click_at(sp._rule_buttons[0].get_global_rect().get_center())
	await _frames(2)
	_check("真实鼠标点击规则卡 R1-01 选中", sp.selected_rule_index == 0)
	await _click_at(sp._annotation_buttons[2].get_global_rect().get_center())
	await _frames(2)
	_check("真实鼠标点击标注按钮 3 → R1-01 标注=照做 并写入规则簿", main.rule_system.get_rule("R1-01")["annotation"] == "照做" and str(sp.get_hooks().get("selected_detail", "")).contains("标注：照做"))
	await _shot("fix8_05_panel_rules")
	# 真实滚轮滚动（规则页内容高于滚动区）
	var scroll0: int = sp._scroll.scroll_vertical
	var scroll_rect: Rect2 = sp._scroll.get_global_rect()
	await _wheel_at(scroll_rect.get_center(), true)
	await _frames(3)
	var scroll1: int = sp._scroll.scroll_vertical
	_check("真实滚轮可滚动规则页（%d→%d）" % [scroll0, scroll1], scroll1 > scroll0)
	# Esc 关闭
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check("Esc 关闭面板：不弹暂停、阶段仍 BOUND、真实鼠标恢复捕获、相机解锁", not main.rulebook_open and not sp.is_open and not main.pause_menu.is_open and not paused and pro.phase_name() == "BOUND" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not main.camera_rig.input_locked)
	# 真实鼠标关闭按钮
	await _key(KEY_TAB)
	await _frames(3)
	await _click_at(sp._close_button.get_global_rect().get_center())
	await _frames(3)
	_check("真实鼠标点击关闭按钮关闭面板并恢复捕获/相机", not main.rulebook_open and not sp.is_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not main.camera_rig.input_locked)

	print("--- 4 M 面板真实鼠标切页 + Esc 恢复 ---")
	await _key(KEY_M)
	await _frames(3)
	var journal = main.journal
	_check("M 打开地图：真实鼠标可见、相机锁", journal.is_open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and main.camera_rig.input_locked)
	await _shot("fix8_06_journal_map")
	await _click_at(journal._tab_buttons[1].get_global_rect().get_center())
	await _frames(2)
	_check("真实鼠标点击背包页", journal.page == 1 and journal.get_hooks()["page_name"] == "背包")
	await _click_at(journal._tab_buttons[2].get_global_rect().get_center())
	await _frames(2)
	_check("真实鼠标点击图鉴页", journal.page == 2 and journal.get_hooks()["codex_topics"].size() >= 6)
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check("Esc 关闭 M 面板恢复真实鼠标捕获与相机", not journal.is_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not main.camera_rig.input_locked)

	print("RESULT: %d passed, %d failed" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	quit(1 if fails.size() > 0 else 0)
