extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GC := preload("res://scripts/GameConfig.gd")
const PC := preload("res://scripts/PrologueConfig.gd")
const PS := preload("res://scripts/PrologueSave.gd")

var passed: int = 0
var failed: int = 0
var out_dir: String = ""
var scene_root: Node = null

func _check(label: String, ok: bool) -> void:
	if ok:
		passed += 1
		print("  OK  " + label)
	else:
		failed += 1
		print("  FAIL " + label)

func _inside(inner: Rect2, outer: Rect2, pad: float = 0.0) -> bool:
	return inner.position.x >= outer.position.x - pad - 0.01 and inner.position.y >= outer.position.y - pad - 0.01 and inner.end.x <= outer.end.x + pad + 0.01 and inner.end.y <= outer.end.y + pad + 0.01

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame

func _shot(name: String) -> void:
	for i in range(4):
		await process_frame
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(out_dir + "/" + name + ".png")

func _key(code: int) -> void:
	var ke := InputEventKey.new()
	ke.keycode = code
	ke.pressed = true
	scene_root._unhandled_input(ke)
	ke.pressed = false
	scene_root._unhandled_input(ke)
	await _frames(2)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	PS.clear()
	out_dir = ProjectSettings.globalize_path("res://export")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var m: Node3D = MAIN_SCENE.instantiate()
	root.add_child(m)
	scene_root = m
	await _frames(4)
	var pro = m.prologue
	var sel = m.select_ui
	var hud = m.hud
	var sp = m.system_panel
	var screen := Rect2(0.0, 0.0, 1280.0, 720.0)
	_check("真实窗口 1280x720", DisplayServer.window_get_size() == Vector2i(1280, 720))
	_check("系统面板五页签已挂载", sp != null and sp.get("tab_index") == 0 and PC.PANEL_TABS.size() == 5)

	print("--- 1 开场 3 页翻页与淡入 ---")
	_check("开场 3 页且当前可跳过/回看", pro.opening_active and pro.opening_page_count == 3 and pro._opening_hint.text.contains("B") and pro._opening_hint.text.contains("Esc"))
	_check("开场文字板不越界", _inside(pro._opening_root.get_child(1).get_global_rect(), screen))
	_check("开场正文淡入可见", pro._opening_body.modulate.a > 0.5)
	await _shot("v5_opening")
	pro.advance_opening()
	await _frames(2)
	_check("翻到第 2 页", pro.opening_page == 1 and pro._opening_page_label.text == "2 / 3")
	pro.back_opening()
	await _frames(2)
	_check("B 回看第 1 页", pro.opening_page == 0)
	pro.debug_complete_opening()
	await _frames(2)
	_check("跳过开场后进入村口且任务追踪可见", not pro.opening_active and hud.goal_label.text == PC.GOAL_VILLAGE)

	print("--- 2 村口氛围与实体 ---")
	var glow = m.get_node_or_null("PoolAmberGlow")
	var gourd = m.get_node_or_null("YanjuGourd")
	_check("冷青灰环境 + 酒糟暗黄基础光", glow is OmniLight3D and glow.light_color.r > 0.8 and glow.light_color.g > 0.6 and glow.light_color.b < 0.4)
	_check("酒葫芦/烟团白盒占位可辨", gourd != null and gourd.get_child_count() >= 3 and m._prologue_smoke != null)
	_check("失忆村民与田埂假人白盒存在", m._interact_props.has("memory_villager") and m.prologue_dummy != null)
	_check("任务追踪在右上目标内且不越界", _inside(hud.goal_bg.get_global_rect(), screen) and hud.goal_label.text.contains("序章"))

	print("--- 3 菸劇绑定与烟团 ---")
	m.player.global_position = GC.POOL_POS + Vector3(0.0, 0.0, 3.0)
	await _frames(3)
	_check("池边按 F 提示", hud.f_prompt_label.text == PC.BIND_PROMPT)
	await _key(KEY_F)
	_check("绑定阶段菸劇嘴碎台词与烟团激活", pro.binding_active and pro.narrator_speaker == "菸劇" and pro.smoke_puff_active and m._prologue_smoke.visible)
	await _shot("v5_binding")
	for i in range(pro.binding_line_count()):
		await _key(KEY_F)
	_check("绑定完成提示按 Tab 查看系统面板", pro.pool_bound and not pro.binding_active and hud.goal_label.text == PC.GOAL_PANEL and PC.BIND_DONE_TEXT.contains("按 Tab"))

	print("--- 4 系统面板五页签占位 ---")
	await _key(KEY_TAB)
	_check("Tab 打开系统面板且演示计数 +1", sp.is_open and pro.panel_open_count == 1 and m.player.controls_locked)
	_check("五页签顺序正确且无第六页签", sp._tab_buttons.size() == 5 and PC.PANEL_TABS.size() == 5)
	_check("系统面板不越界、不遮挡血条/目标/键位", _inside(sp._panel.get_global_rect(), screen) and not sp._panel.get_global_rect().intersects(hud.hp_bg.get_global_rect()) and not sp._panel.get_global_rect().intersects(hud.goal_bg.get_global_rect()) and not sp._panel.get_global_rect().intersects(hud.keys_label.get_global_rect()))
	_check("属性境界含名字/流派/天赋/三格/技能占位", sp._content_label.text.contains("名字") and sp._content_label.text.contains("流派") and sp._content_label.text.contains("天赋") and sp._content_label.text.contains("复苏度 0/3") and sp._content_label.text.contains("上阵技能") and sp._content_label.text.contains("本派大招"))
	await _shot("v5_system_attrs")
	sp._tab_buttons[1].pressed.emit()
	await _frames(2)
	_check("任务页签读取真实任务文本", sp._content_label.text.contains(pro.task_text))
	for i in [2, 3]:
		sp._tab_buttons[i].pressed.emit()
		await _frames(2)
		_check("页签 %d 占位显示" % i, sp._content_label.text.contains("占位"))
	sp._tab_buttons[4].pressed.emit()
	await _frames(2)
	_check("规矩页签沿用规则簿 4 卡片且 R1-04 标黄", sp._rule_cards[3].visible and sp._rule_texts[3].text.contains("第二个月亮") and sp._rule_borders[3].color.r > 0.9 and sp._rule_borders[3].color.g > 0.7)
	await _shot("v5_system_rules")
	await _key(KEY_TAB)
	_check("Tab 可关闭系统面板且不锁死操作", not sp.is_open and not m.rulebook_open and not m.player.controls_locked)

	print("--- 5 选角全分区与鼠标可操作 ---")
	await _key(KEY_F)
	_check("选角面板打开", sel.is_open and hud.goal_label.text == PC.GOAL_SELECT)
	var pr: Rect2 = sel._panel.get_global_rect()
	_check("选角面板不越界", _inside(pr, screen))
	_check("选角区块全部在面板内", pr.encloses(sel._title_label.get_global_rect()) and pr.encloses(sel._body_label.get_global_rect()) and pr.encloses(sel._status_label.get_global_rect()) and pr.encloses(sel._hint_label.get_global_rect()) and pr.encloses(sel._name_edit.get_global_rect()))
	_check("性别/名字预设/出身/流派/外貌/天赋/属性按钮齐备", sel._gender_btns.size() == 2 and sel._name_btns.size() == 6 and sel._origin_btns.size() == 3 and sel._school_btns.size() == 4 and sel._appearance_btns.size() == 3 and sel._talent_btns.size() == 10 and sel._point_plus_btns.size() == 7)
	_check("隐藏出身与客座职业灰显不可点", sel._origin_btns[1].disabled and sel._origin_btns[2].disabled and sel._origin_btns[1].text.contains("未开放"))
	sel._gender_btns[1].pressed.emit()
	sel._school_btns[2].pressed.emit()
	sel._appearance_btns[1].pressed.emit()
	sel._name_btns[1].pressed.emit()
	_check("鼠标点击性别/流派/外貌/预设名生效", sel.gender_index == 1 and sel.school_index == 2 and sel.appearance_index == 1 and sel.name_index == 1)
	sel._talent_btns[0].pressed.emit()
	sel._talent_btns[4].pressed.emit()
	sel._talent_btns[7].pressed.emit()
	_check("鼠标选满 3/3 天赋高亮", sel.talent_pick.size() == 3 and sel._talent_count_label.text == "已选 3/3")
	sel._talent_btns[9].pressed.emit()
	_check("满 3 后不可再选且给出提示", sel.talent_pick.size() == 3 and last_status_contains(sel, "最多选"))
	for i in range(10):
		sel._point_plus_btns[0].pressed.emit()
	_check("鼠标加满 10 点后剩余 0 且 + 按钮禁用", sel.remaining_points() == 0 and sel._point_plus_btns[1].disabled and sel._point_remain_label.text == "剩余 0/10")
	await _shot("v5_select_blocks")
	sel._confirm_btn.pressed.emit()
	await _frames(3)
	_check("确认后应用玩家颜色与名字标签并进入主线", not sel.is_open and pro.mainline_started and pro.player_name == "谢无咎" and pro.get_hooks()["player_name_label"] == "谢无咎" and m.player.normal_color.is_equal_approx(PC.APPEARANCE[1]["color"]))
	_check("键位提示无 J/K 且含 Tab 系统面板", hud.keys_label.text.contains("Tab/B") and not hud.keys_label.text.contains("J ") and not hud.keys_label.text.contains("K "))

	print("--- 6 任务追踪与卡关提示 ---")
	pro.set_stuck_seconds_override(0.6)
	pro.reset_stuck_state()
	m.player.global_position = Vector3(4.6, 0.0, 3.2)
	await _frames(80)
	_check("45 秒徘徊触发菸劇方向提示", pro.stuck_hint_count == 1 and pro.narrator_speaker == "菸劇" and pro.narrator_text.contains("菸劇"))
	_check("卡关提示不遮挡血条/目标/键位", _inside(hud.narrator_bg.get_global_rect(), screen) and not hud.narrator_bg.get_global_rect().intersects(hud.hp_bg.get_global_rect()) and not hud.narrator_bg.get_global_rect().intersects(hud.goal_bg.get_global_rect()) and not hud.narrator_bg.get_global_rect().intersects(hud.keys_label.get_global_rect()))
	await _shot("v5_task_stuck")
	PS.clear()
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)

func last_status_contains(sel, part: String) -> bool:
	return str(sel.last_status).contains(part)
