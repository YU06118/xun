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
	var pro = main.prologue
	var cp = main.combat_pres
	_check("真实窗口 1280×720", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0 and vp.y >= 720.0)

	print("--- 1 失忆村民按 F 对话框可见 ---")
	pro.debug_complete_opening()
	await _frames(2)
	pro.debug_complete_wake()
	await _frames(3)
	await _place(PrologueConfig.MEMORY_VILLAGER_POS + Vector3(0.0, 0.0, -1.0))
	await _frames(3)
	_check("靠近失忆村民显示按 F 提示", main.hud.f_prompt_label.visible and main.hud.f_prompt_label.text.contains("失忆村民"))
	await _key(KEY_F)
	await _frames(2)
	var dlg: Rect2 = main.hud.dialogue_panel.get_global_rect()
	var guide: Rect2 = main.hud.guide_label.get_global_rect()
	_check("按 F 弹出可见对话框（1~2 句真实台词）", main.dialogue_open and main.hud.dialogue_panel.visible and main.hud.dialogue_label.text.contains("失忆村民") and main.hud.dialogue_label.text.contains("昨天吃了什么") and main.hud.dialogue_label.text.contains("想不起来"))
	_check("对话框自适应底板不越界", _inside(dlg, vp) and _inside(main.hud.dialogue_label.get_global_rect(), vp) and main.hud.dialogue_label.get_minimum_size().y <= main.hud.dialogue_label.size.y + 1.0)
	_check("对话框不挡角色头部与底部引导", dlg.position.y >= 360.0 and not dlg.intersects(guide))
	_check("对话期间隐藏战斗 HUD 且真实鼠标可见", not cp._qb_bg.is_visible_in_tree() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	await _shot("hy8_fix_01_villager_dialogue")
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check("Esc 只关闭对话不推进", not main.dialogue_open and not pro.memory_talked and not main.hud.dialogue_panel.visible)
	await _key(KEY_F)
	await _frames(2)
	await _key(KEY_F)
	await _frames(2)
	_check("F 确认关闭对话并推进序章步骤", pro.memory_talked and pro.village_step() == 1 and not main.hud.dialogue_panel.visible)

	print("--- 2 绑定后真实 HUD：无空黑条与空横线占位 ---")
	pro.dummy_defeated = true
	await _place(GameConfig.POOL_POS + Vector3(0.0, 0.0, 3.0))
	await _frames(3)
	await _key(KEY_F)
	for i in range(5):
		await _key(KEY_F)
		await process_frame
	await _frames(4)
	_check("绑定完成进入 Stage2 且 HUD 显示", pro.pool_bound and main.hud_stage == GameConfig.HUD_STAGE_2 and cp._qb_bg.visible and cp._gourd_body.visible and cp._sk_bg.visible)
	_check("快捷栏 1–4 图标+数量真实", cp._qb_icons.size() == 4 and cp._qb_icons[0].visible and cp._qb_icons[3].visible and cp._qb_labels[0].text.contains("浊酒 ×3") and cp._qb_labels[3].text.contains("竹叶青 ×3"))
	_check("醉意常驻横条与指针+真实数值（0 醉意不显示红块/填充）", cp._tipsy_bar_bg.visible and not cp._tipsy_bar_fill.visible and cp._tipsy_bar_ptr.visible and cp._gourd_pointer.visible and not cp._gourd_fill.visible and cp._gourd_label.text == "醉意 0 · 清醒")
	_check("无空 CD 底条横线、技能 3 行真实内容", not cp._sk_cd_bgs[0].visible and not cp._sk_cd_bgs[1].visible and not cp._sk_cd_bgs[2].visible and cp._sk_labels[0].text.contains("待选流派") and cp._sk_labels[1].text.contains("待选流派") and cp._sk_labels[2].text.contains("X 酒引") and not cp._sk_labels[2].text.contains("Ctrl"))
	var cp_blocks: Dictionary = cp.get_visible_blocks()
	var cp_inside: bool = true
	for k in cp_blocks.keys():
		if not _inside(cp_blocks[k], vp):
			cp_inside = false
	_check("战斗 HUD 各块不越界不重叠", cp_inside and not cp_blocks["qb_bg"].intersects(cp_blocks["bl_bg"]) and not cp_blocks["bl_bg"].intersects(cp_blocks["sk_bg"]))
	await _shot("hy8_fix_02_bound_hud")
	await _key(KEY_1)
	for i in range(90):
		await physics_frame
		if int(main.combat.wine_counts[0]) == GameConfig.WINE_DEFAULT_COUNT - 1 and float(main.combat.drink_timer) <= 0.0 and main.combat.tipsy > 0.0:
			break
	await _frames(2)
	_check("按 1 喝酒后快捷栏数量与醉意条真实变化", cp._qb_labels[0].text.contains("×2") and cp._gourd_label.text == "醉意 12 · 清醒" and cp._tipsy_bar_fill.offset_right > 100.0)
	main.combat.add_tipsy(15, true)
	main._update_combat_hud()
	await _frames(2)
	_check("醉意变化后五档刻度浮现", cp._gourd_label.text.contains("微醺") and cp._tier_rows[0].visible and cp._gourd_pointer.offset_top < 586.0)
	await _shot("hy8_fix_03_tipsy_changed")

	print("--- 3 Tab 系统面板鼠标可见、五页签可点、属性真实 ---")
	await _key(KEY_TAB)
	await _frames(3)
	var sp = main.system_panel
	_check("Tab 打开：真实鼠标可见、相机锁、五页签", sp.is_open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and main.camera_rig.input_locked and sp._tab_buttons.size() == 5)
	var attrs_text: String = ""
	for b in sp._entry_buttons:
		attrs_text += b.text + "\n"
	_check("属性页条目直接显示真实名字/性别/流派/天赋/属性（非空标题）", attrs_text.contains("沈酩") and attrs_text.contains("性别：男") and attrs_text.contains("剑修") and attrs_text.contains("天赋") and attrs_text.contains("生命 100/100"))
	await _shot("hy8_fix_04_panel_attrs")
	for i in range(5):
		await _click_at(sp._tab_buttons[i].get_global_rect().get_center())
		var th: Dictionary = sp.get_hooks()
		_check("真实鼠标点击页签 %d 生效且高亮" % i, sp.tab_index == i and sp._title_label.text.contains(str(PrologueConfig.PANEL_TABS[i])) and str(th.get("selected_detail", "")) != "")
		if i == 3:
			await _shot("hy8_fix_05_panel_codex")
	await _click_at(sp._tab_buttons[0].get_global_rect().get_center())
	await _click_at(sp._entry_buttons[1].get_global_rect().get_center())
	_check("真实鼠标点击属性条目详情刷新", sp.selected_entry_index == 1 and str(sp.get_hooks().get("selected_detail", "")).contains("暴击"))
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check("Esc 关闭面板恢复真实鼠标捕获与相机", not sp.is_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not main.camera_rig.input_locked)

	print("--- 4 选角男女名展示与附录 A 名单一致 ---")
	var sel = main.select_ui
	sel.reset_all()
	_check("打开选角面板", pro.debug_open_selection(false) and sel.is_open and sel.step == 0)
	await _frames(3)
	var male_names: Array[String] = []
	for i in range(PrologueConfig.NAME_PRESETS.size()):
		var b: Button = sel._content_buttons.get("name_%d" % i)
		if b != null:
			male_names.append(b.text)
	_check("无自定义/随机名入口且仅五预设名", sel._name_edit == null and not sel._content_buttons.has("name_custom") and not sel._content_buttons.has("random_name") and male_names.size() == 5)
	_check("五预设名按附录 A 原文且无阿寿", male_names == PrologueConfig.NAME_PRESETS and not male_names.has("阿寿"))
	await _shot("hy8_fix_06_select_male")
	await _click_at((sel._content_buttons["gender_1"] as Button).get_global_rect().get_center())
	await _frames(2)
	var female_names: Array[String] = []
	for i in range(PrologueConfig.NAME_PRESETS.size()):
		var b: Button = sel._content_buttons.get("name_%d" % i)
		if b != null:
			female_names.append(b.text)
	_check("切性别后名单与附录 A 共用五名一致、不混用不编造", sel.gender_index == 1 and female_names == male_names and not PrologueConfig.NAME_GENDER_SPLIT and sel.get_hooks()["current_gender_name_list"] == PrologueConfig.NAME_PRESETS)
	await _shot("hy8_fix_07_select_female")
	_check("选角默认选中高亮且不残留确认态", sel.name_index == 0 and not sel.confirmed_flag and (sel._content_buttons["name_0"] as Button).has_theme_color_override("font_color"))
	_check("UI 文案无 J/K", not GameConfig.KEYS_TEXT.contains("J") and not GameConfig.KEYS_TEXT.contains("K"))

	print("RESULT: %d passed, %d failed" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	quit(1 if fails.size() > 0 else 0)
