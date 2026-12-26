extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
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

func _send_mouse(button: MouseButton, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)
	await process_frame
	await physics_frame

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
	var sel = main.select_ui
	var hud = main.hud
	var cp = main.combat_pres
	_check("真实窗口 1280×720", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0 and vp.y >= 720.0)
	_check("初始启动无默认名字/头顶标签", pro.player_name == "" and pro._name_label == null)

	print("--- 1 右上目标与右下技能防裁切、留边距 ---")
	pro.debug_complete_opening()
	await _frames(2)
	pro.debug_complete_wake()
	await _frames(2)
	pro.debug_complete_binding()
	await _frames(4)
	hud.set_goal("序章：在村里转转（失忆村民 / 田埂假人 / 西边酒糟池）｜探索：先找失忆村民，再去酒糟池绑定菸劇")
	await _frames(2)
	var g_rect: Rect2 = hud.goal_bg.get_global_rect()
	var gl_rect: Rect2 = hud.goal_label.get_global_rect()
	_check("右上目标底板与文字留右边距不出屏", _inside(g_rect, vp) and _inside(gl_rect, vp) and g_rect.end.x <= 1250.0 and gl_rect.end.x <= 1240.0)
	_check("右上长目标自动换行不裁切", hud.goal_label.clip_text and hud.goal_label.autowrap_mode != TextServer.AUTOWRAP_OFF and hud.goal_label.get_minimum_size().y <= gl_rect.size.y + 1.0)
	var sk_rect: Rect2 = cp._sk_bg.get_global_rect()
	_check("右下技能面板完整且留右边距", _inside(sk_rect, vp) and sk_rect.end.x <= 1240.0 and sk_rect.position.x > 900.0)
	_check("右下技能 3 行均在面板内且无空占位", cp._sk_labels[0].text.contains("待选流派") and cp._sk_labels[1].text.contains("待选流派") and cp._sk_labels[2].text.contains("X 酒引") and not cp._sk_cd_bgs[0].visible and not cp._sk_cd_bgs[2].visible)
	_check("左上生命/灵力/体力/格挡紧凑成组且无多余长条", _inside(hud.hp_bg.get_global_rect(), vp) and _inside(cp._lt_bg.get_global_rect(), vp) and cp._lt_bg.offset_bottom <= 158.0 and not cp._shield_bg.visible and not cp._shield_bar.visible)
	_check("时段/规则簿右块不贴边不重叠", hud.day_night_bg.get_global_rect().end.x <= 1250.0 and not hud.day_night_bg.get_global_rect().intersects(g_rect))
	await _shot("hy8_crop_01_goal_long")

	print("--- 2 格挡衰减短条与耗尽隐藏 ---")
	await _send_mouse(MOUSE_BUTTON_RIGHT, true)
	await _frames(15)
	_check("格挡衰减时短条出现且宽度≤52px", cp._shield_bg.visible and cp._shield_bar.visible and cp._shield_bg.size.x <= 52.5 and cp._shield_bar.offset_right <= 302.5)
	await _shot("hy8_crop_02_block_decay")
	await _send_mouse(MOUSE_BUTTON_RIGHT, false)
	await _frames(4)
	main.combat.blocking = false
	main.combat.block_effect = 0.0
	main.combat.block_requires_release = true
	main.combat.block_exhausted = true
	main.combat.block_last_stop_reason = "decay"
	main.player.blocking = false
	main._update_combat_hud()
	await _frames(2)
	_check("格挡耗尽后护盾与衰减条立即隐藏、提示松开重按", not cp._shield_bg.visible and not cp._shield_bar.visible and cp._block_label.text.contains("松开重按"))

	print("--- 3 快捷栏全×0：醉意无红块、指针实时、空槽提示 ---")
	for i in range(main.combat.wine_counts.size()):
		main.combat.wine_counts[i] = 0
	main.combat.set_tipsy(0)
	main._update_combat_hud()
	await _frames(2)
	_check("快捷栏全×0正常显示且不改醉意", cp._qb_labels[0].text.contains("×0") and cp._qb_labels[3].text.contains("×0") and cp._gourd_label.text == "醉意 0 · 清醒")
	_check("醉意0无大块红色/满档填充、刻度平时隐藏", not cp._gourd_fill.visible and not cp._tipsy_bar_fill.visible and not cp._tier_rows[0].visible and cp._tipsy_bar_ptr.visible and cp._gourd_pointer.visible)
	main.combat.register_empty_slot(1)
	main._update_combat_hud()
	await _frames(2)
	_check("空槽点击红叉提示保留且醉意仍0", cp._empty_x.visible and int(round(main.combat.tipsy)) == 0 and cp._gourd_label.text == "醉意 0 · 清醒")
	await _shot("hy8_crop_03_wines_zero")

	print("--- 4 选角文案与名字同步（江余不残留沈酩） ---")
	pro.on_panel_opened()
	_check("打开选角面板", pro.debug_open_selection(false) and sel.is_open and sel.step == 0)
	var step1_text: String = ""
	for c in sel._content.get_children():
		if c is Label:
			step1_text += c.text + "\n"
	_check("Step1 文案无“不分男女”冲突句、标明附录A原文与待确认", not step1_text.contains("不分男女") and step1_text.contains("附录 A") and step1_text.contains("待作者确认"))
	_check("默认待选不误应用旧名", pro.player_name == "" and sel.name_text() == "沈酩" and not sel.confirmed_flag and (sel._content_buttons["name_0"] as Button).has_theme_color_override("font_color"))
	sel.debug_press("name_4")
	await _frames(1)
	_check("选中江余高亮", sel.name_text() == "江余" and (sel._content_buttons["name_4"] as Button).get_theme_color("font_color") == PrologueConfig.MARK_HIGHLIGHT_COLOR)
	await _shot("hy8_crop_04_select_step1")
	sel.debug_fill_default()
	sel.next_step()
	sel.debug_press("talent_0")
	sel.debug_press("talent_1")
	sel.debug_press("talent_2")
	sel.next_step()
	for i in range(10):
		sel.debug_press("plus_hp")
	sel.next_step()
	await _frames(1)
	var cres: Dictionary = sel.try_confirm()
	await _frames(4)
	_check("确认后头顶标签与面板名字均为江余（非沈酩）", bool(cres.get("ok", false)) and pro.player_name == "江余" and pro._name_label != null and pro._name_label.visible and pro._name_label.text == "江余" and str(main.system_panel._collect_all_data().get("meta", {}).get("player_name", "")) == "江余")
	await _shot("hy8_crop_05_name_applied")
	_check("UI 文案无 J/K", not GameConfig.KEYS_TEXT.contains("J") and not GameConfig.KEYS_TEXT.contains("K"))

	print("RESULT: %d passed, %d failed" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	quit(1 if fails.size() > 0 else 0)
