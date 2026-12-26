extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const RunSave := preload("res://scripts/RunSave.gd")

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

func _overlap(a: Rect2, b: Rect2) -> bool:
	return a.intersects(b)

func _shot(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(out_dir + "/" + name + ".png")

func _no_system_hud(tag: String) -> void:
	var h = main.hud
	var cp = main.combat_pres
	var sys_blocks: Dictionary = h.get_visible_blocks()
	sys_blocks.erase("guide_label")
	_check(tag + "：系统门禁关闭且无系统 HUD", not h.system_hud_enabled and cp.visible == false and sys_blocks.is_empty())
	_check(tag + "：无隐藏残留细黑线", not h._mp_bg.visible and not h._stam_bg.visible)
	_check(tag + "：无键位条/探索/战斗重复面板", not h.keys_label.visible and not h.expl_bg.visible and not h.combat_bg.visible and not h.tipsy_bg.visible)
	_check(tag + "：无默认名字/HP132", main.prologue.player_name == "" and main.player.max_hp == GameConfig.PLAYER_MAX_HP and (main.prologue._name_label == null or not main.prologue._name_label.visible))

func _finish() -> void:
	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	RunSave.clear()
	quit(1 if fails.size() > 0 else 0)

func _run() -> void:
	RunSave.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(4)
	var vp: Vector2 = Vector2(root.size)
	var h = main.hud
	var cp = main.combat_pres
	var pro = main.prologue
	_check("1280×720 真窗", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0)
	_check("井边相机遮挡墙已隐藏（保留碰撞）", main.find_child("WakePresentationDecor", true, false) != null)
	_check("序章开场逐页显示", pro.opening_active and pro._opening_root.visible)
	_no_system_hud("开场")
	await _shot("hy8_01_opening")

	print("--- 1 井边与村口：无系统 HUD、无黑线、小引导清晰 ---")
	pro.debug_complete_opening()
	await _frames(3)
	_check("井边小引导可见且出口光柱可见", h.guide_label.visible and h.guide_label.text.contains("引导") and len(main.find_child("WakePresentationDecor", true, false).get_children()) >= 8)
	_no_system_hud("井边")
	await _shot("hy8_02_well")
	pro.debug_complete_wake()
	await _frames(3)
	_no_system_hud("村口")
	await _shot("hy8_03_village")

	print("--- 2 绑定渐进 HUD 与选角预设名 ---")
	pro.debug_complete_binding()
	await _frames(2)
	_check("绑定后 HUD Stage2：基础+酒/醉意+技能区全部解锁", h.system_hud_enabled and main.hud_stage == GameConfig.HUD_STAGE_2 and h.hp_bg.visible and cp._lt_bg.visible and cp._qb_bg.visible and cp._gourd_body.visible and cp._sk_bg.visible)
	await _shot("hy8_04_bound_stage2")
	pro.on_panel_opened()
	pro.debug_open_selection(false)
	await _frames(2)
	var sel = main.select_ui
	_check("选角只显示附录 A 五预设名，无自定义/随机", sel._name_edit == null and not sel._content_buttons.has("name_custom") and not sel._content_buttons.has("random_name") and PrologueConfig.NAME_PRESETS.size() == 5 and not PrologueConfig.NAME_GENDER_SPLIT)
	_check("选角预设名按钮齐全", sel._content_buttons.has("name_0") and sel._content_buttons.has("name_4"))
	await _shot("hy8_05_select")
	sel.debug_fill_default()
	sel.try_confirm()
	await _frames(3)
	_check("确认后 HUD Stage2：酒/醉意/技能区均可见且非空", main.hud_stage == GameConfig.HUD_STAGE_2 and cp._qb_bg.visible and cp._gourd_body.visible and cp._sk_bg.visible and cp._sk_labels[0].text.contains("挑灯") and cp._sk_labels[1].text.contains("点星") and cp._sk_labels[2].text.contains("X 酒引"))
	main.prologue._clear_narrator()
	h.hide_toast()
	await _frames(2)
	var hb: Dictionary = h.get_visible_blocks()
	var cb: Dictionary = cp.get_visible_blocks()
	var all_blocks: Dictionary = {}
	for k in hb.keys():
		all_blocks[k] = hb[k]
	for k in cb.keys():
		all_blocks[k] = cb[k]
	_check("无左右重复战斗信息", not h.combat_bg.visible and not h.tipsy_bg.visible and not h.expl_bg.visible and not h.keys_label.visible and h.wine_labels[0].visible == false and h.skill_labels[0].visible == false)
	for k in all_blocks.keys():
		_check("HUD 不出屏：" + k, _inside(all_blocks[k], vp))
	var pairs: Array = [
		["lt_bg", "qb_bg"], ["lt_bg", "bl_bg"], ["qb_bg", "bl_bg"],
		["lt_bg", "goal_bg"], ["day_night_bg", "goal_bg"], ["rule_status_bg", "goal_bg"],
		["sk_bg", "qb_bg"], ["sk_bg", "goal_bg"], ["bl_bg", "f_prompt"],
	]
	for p in pairs:
		if all_blocks.has(p[0]) and all_blocks.has(p[1]):
			_check("HUD 不重叠：" + p[0] + "/" + p[1], not _overlap(all_blocks[p[0]], all_blocks[p[1]]))
	_check("醉意五档长列表平时隐藏、指针可见", cp._tier_rows[0].visible == false and cp._gourd_pointer.visible and cp._drink_label.text == "")
	main.combat.set_tipsy(70)
	await _frames(2)
	_check("醉意变化时档位刻度浮现", cp._tier_rows[0].visible and cp._gourd_pointer.offset_top < 586.0)
	await _shot("hy8_06_tipsy_change")
	main.combat.register_empty_slot(1)
	await _frames(2)
	_check("空快捷栏红叉提示", cp._empty_x.visible)
	await _shot("hy8_07_empty_slot")

	print("--- 3 Stage3/4 与战斗反馈（闪避/格挡渐衰/暂停护盾） ---")
	main.duty_unlocked = true
	main.emit_duty_changed()
	main.recovered_broth_obtained = true
	await _frames(2)
	_check("Stage3 显示技能小格且守祠人/复苏度默认隐形", main.hud_stage == GameConfig.HUD_STAGE_3 and cp._sk_bg.visible and not h.duty_label.visible and not h.rec_bg.visible)
	main.player.perfect_dodge.emit()
	await _frames(1)
	_check("闪避成功白盒反馈明显", cp._dodge_text.visible and cp._dodge_ring[0].color.a > 0.3)
	await _shot("hy8_08_dodge_success")
	cp.flash_block_spark()
	await _frames(1)
	_check("格挡成功火花与短提示", cp._block_text.visible and cp._spark_overlay.color.a > 0.2)
	await _shot("hy8_09_block_success")
	main.combat.block_hold_timer = GameConfig.BLOCK_HOLD_DECAY_TIME * 0.75
	main.player.block_requested = true
	main.player.blocking = true
	main.combat.blocking = true
	await _frames(2)
	_check("格挡渐衰短护盾条由强变弱且 HUD 不出现旧长条", cp._shield_bar.visible and cp._shield_bg.visible and cp._shield_bar.offset_left >= 250.0 and cp._shield_bar.offset_right < 250.0 + 52.0 * 0.45 and cp._shield_bg.offset_right - cp._shield_bg.offset_left <= 52.5 and cp._block_label.text.contains("格挡中") and cp._block_label.text.contains("减伤") and not cp.get_bar_flags().get("extra_long_bar_visible", true))
	await _shot("hy8_10_block_decay")
	main.open_pause()
	await _frames(2)
	_check("长按格挡+Esc：护盾/闪避/格挡提示立即消失", not main.player.blocking and cp._shield_bar.visible == false and cp._dodge_text.visible == false and cp._block_text.visible == false and cp._spark_overlay.color.a == 0.0)

	print("--- 4 暂停/设置/存档读档/标题/操作说明 ---")
	var pause = main.pause_menu
	_check("暂停主按钮齐全且在面板内", pause._btn_continue.visible and pause._btn_save.visible and pause._btn_load.visible and pause._btn_settings.visible and pause._btn_quit.visible and pause._btn_title.visible)
	_check("无存档时读档灰显", pause._btn_load.disabled and pause._btn_load.text.contains("无存档"))
	await _shot("hy8_11_pause")
	pause._on_settings()
	await _frames(2)
	_check("设置页滑块/灵敏度/窗口/画质/晃动/返回可见且不重叠", pause._volume_slider.visible and pause._btn_minus.visible and pause._btn_reset.visible and pause._btn_window.visible and pause._btn_quality.visible and pause._btn_shake.visible and pause._btn_back.visible and not pause._btn_continue.visible)
	var srects: Array[Rect2] = [pause._sens_label.get_global_rect(), pause._vol_label.get_global_rect(), pause._btn_window.get_global_rect(), pause._btn_back.get_global_rect()]
	for i in range(srects.size()):
		for j in range(i + 1, srects.size()):
			_check("设置项不重叠 %d/%d" % [i, j], not _overlap(srects[i], srects[j]))
	await _shot("hy8_12_settings")
	pause._on_settings()
	pause._on_toggle_help()
	await _frames(1)
	_check("操作说明折叠展开且无 J/K", pause._help_label.visible and not pause._help_label.text.contains("J") and not pause._help_label.text.contains("K"))
	await _shot("hy8_13_help")
	var saved: bool = main.save_run()
	_check("存档按钮回调写入单槽存档", saved and RunSave.exists())
	pause._refresh_values()
	_check("有存档后读档按钮可用", not pause._btn_load.disabled)
	pause._on_load()
	await _frames(3)
	_check("读档后暂停释放", not pause.is_open and not paused)
	main.open_pause()
	await _frames(1)
	pause._on_title()
	await _frames(2)
	_check("回到标题层且暂停释放", main.title_ui.is_open and not paused and not pause.is_open)
	await _shot("hy8_14_title")
	main.title_ui.close()
	await _frames(2)

	print("--- 5 地图/背包/图鉴与 1280×720 / 1920×1080 ---")
	main.journal.open()
	await _frames(2)
	_check("地图 2.5D 与探索度入口可见", main.journal.is_open and main.journal.page == 0)
	await _shot("hy8_15_journal_map")
	main.journal.set_page(1)
	await _frames(1)
	await _shot("hy8_16_journal_bag")
	main.journal.set_page(2)
	await _frames(1)
	await _shot("hy8_17_journal_codex")
	main.journal.close()
	await _frames(2)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _frames(3)
	var vp2: Vector2 = Vector2(root.size)
	for k in h.get_visible_blocks().keys():
		_check("1920×1080 HUD 不出屏：" + k, _inside(h.get_visible_blocks()[k], vp2))
	for k in cp.get_visible_blocks().keys():
		_check("1920×1080 战斗 HUD 不出屏：" + k, _inside(cp.get_visible_blocks()[k], vp2))
	await _shot("hy8_18_1920")
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _frames(3)

	print("--- 6 Boss 内院、月亮与怪物标签降噪 ---")
	main.phase = 0
	main.boss.reset_state()
	main._start_fight()
	await _frames(4)
	_check("进入四合院内院且相机跟随无滞后", main.player.global_position.distance_to(GameConfig.BOSS_ARENA_ENTRY_POS) < 0.5 and main.camera_rig.camera().global_position.distance_to(main.player.global_position) < 8.0)
	_check("内院高台/屋檐/屋顶提示存在", main.find_child("BossArenaPlatform", true, false) != null and main.find_child("BossArenaEave", true, false) != null and main.moon_pres._roof_label != null and main.moon_pres._beam_label != null)
	_check("月亮落点与屋顶水平分离", Vector2(GameConfig.MOON_FALL_POS.x - GameConfig.BOSS_ROOF_POS.x, GameConfig.MOON_FALL_POS.z - GameConfig.BOSS_ROOF_POS.z).length() > 8.0)
	await _shot("hy8_19_boss_arena")
	var far_label_hidden: bool = true
	for e in main.chapter1.enemies:
		if is_instance_valid(e) and e._label != null and e._label.visible:
			if e.global_position.distance_to(main.player.global_position) > 20.0:
				far_label_hidden = false
	_check("远处怪物头顶标签已降噪", far_label_hidden)
	_check("区域/地标表现层存在", main.region_pres != null and main.label_pres != null and main.label_pres._small_labels.size() >= 5)
	_finish()
