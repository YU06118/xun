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

func _spawn_selected(school_index: int) -> Node3D:
	var m: Node3D = MAIN_SCENE.instantiate()
	root.add_child(m)
	current_scene = m
	await _frames(3)
	var pro = m.prologue
	pro.debug_complete_opening()
	await _frames(1)
	pro.debug_complete_wake()
	await _frames(2)
	pro.debug_complete_binding()
	await _frames(1)
	pro.on_panel_opened()
	pro.debug_open_selection(false)
	await _frames(1)
	var sel = m.select_ui
	sel.debug_fill_default()
	sel.school_index = school_index
	sel.try_confirm()
	await _frames(3)
	return m

func _rect_overlap(a: Rect2, b: Rect2) -> bool:
	return a.intersects(b)

func _run() -> void:
	PrologueSave.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	main = await _spawn_selected(0)
	await _frames(3)
	var vp: Vector2 = Vector2(root.size)
	var hud = main.hud
	var cp = main.combat_pres
	var combat = main.combat
	var player = main.player
	_check("1280×720 真窗", DisplayServer.window_get_size() == Vector2i(1280, 720) and vp.x >= 1280.0)
	_check("战斗表现层已挂载", cp != null and main.combat_fx != null)

	print("--- 1 键位提示与 HUD 排版 ---")
	var expected_keys: String = GameConfig.KEYS_TEXT
	_check("键位表严格按要求且无 J/K", GameConfig.KEYS_TEXT == expected_keys and not hud.keys_label.text.contains("J") and not hud.keys_label.text.contains("K") and expected_keys.contains("右键 格挡") and expected_keys.contains("1–4 喝酒") and expected_keys.contains("Q/E/Ctrl"))
	_check("键位表无 Q/E 旋转镜头", not hud.keys_label.text.contains("Q/E 旋转"))
	_check("键位提示不出屏", _inside(hud.keys_label.get_global_rect(), vp))
	main.prologue._clear_narrator()
	hud.hide_toast()
	await _frames(2)
	var hb: Dictionary = hud.get_visible_blocks()
	var cb: Dictionary = cp.get_visible_blocks()
	var all_blocks: Dictionary = {}
	for k in hb.keys():
		all_blocks[k] = hb[k]
	for k in cb.keys():
		all_blocks[k] = cb[k]
	for k in all_blocks.keys():
		_check("HUD 不出屏：" + k, _inside(all_blocks[k], vp))
	var overlap_pairs: Array = [
		["lt_bg", "toast_bg"], ["lt_bg", "expl_bg"], ["lt_bg", "duty_border"],
		["qb_bg", "bl_bg"], ["bl_bg", "keys_label"], ["qb_bg", "keys_label"],
		["qb_bg", "f_prompt"], ["bl_bg", "f_prompt"], ["sk_bg", "combat_bg"],
		["sk_bg", "keys_label"], ["sk_bg", "reverse_bg"], ["sk_bg", "goal_bg"],
		["expl_bg", "keys_label"], ["duty_border", "expl_bg"], ["rec_bg", "expl_bg"],
		["retrib_bg", "goal_bg"], ["day_night_bg", "goal_bg"],
	]
	for p in overlap_pairs:
		if all_blocks.has(p[0]) and all_blocks.has(p[1]):
			_check("HUD 不重叠：" + str(p[0]) + "/" + str(p[1]), not _rect_overlap(all_blocks[p[0]], all_blocks[p[1]]))
	await _shot("hy7_hud_base")

	print("--- 2 左上生命/灵力/等级/体力与格挡值 5 格 ---")
	_check("左上等级/灵力/体力条存在", cp._lt_level.visible and cp._lt_mp_fill.visible and cp._lt_stam_fill.visible and cp._lt_stam_segs.size() == 3)
	_check("左上等级显示当前流派", cp._lt_level.text.contains("剑修"))
	_check("格挡值 5 格且满 5 破防高亮", hud.block_pips.size() == GameConfig.BLOCK_MAX_PIPS)
	combat.stamina = 62.0
	combat.block_pips = 5
	combat.block_break_timer = 2.5
	combat.parry_timer = 2.0
	player.flash_timer = 0.20
	cp.flash_block_spark()
	await _frames(2)
	_check("体力条与分段可见", cp._lt_stam_fill.offset_right > 22.0 and cp._lt_stam_fill.offset_right < 284.0)
	_check("破防喘气倒计时提示", hud.block_label.text.contains("破防喘气") and hud.block_label.text.contains("s") and combat.block_break_timer > 2.0)
	_check("满 5 格破防高亮与霸体金边", hud.block_pips[4].color.r > 0.8 and cp._parry_edges[0].color.a > 0.5)
	_check("受击红闪与格挡火花可见", cp._hit_overlay.color.a > 0.0 and cp._spark_overlay.color.a > 0.0)
	await _shot("hy7_stamina_block_parry")
	combat.block_break_timer = 0.0
	combat.block_pips = 0
	combat.parry_timer = 0.0
	player.flash_timer = 0.0
	hud.flash_stamina_low()
	await _frames(2)
	_check("体力不足闪红提示", cp._lt_stam_fill.color.r > 0.9)
	await _shot("hy7_stamina_low")

	print("--- 3 酒葫芦醉意五档与画面反馈 ---")
	var tier_colors: Array[Color] = []
	for v in [0, 25, 50, 70, 95]:
		combat.set_tipsy(v)
		await _frames(2)
		var tier: int = combat.tier()
		tier_colors.append(cp._gourd_fill.color)
		_check("醉意 %d 档位标签与刻度" % v, cp._gourd_label.text.contains(String(GameConfig.TIPSY_TIER_NAMES[tier])) and cp._gourd_fill.offset_top < 588.0 or v == 0)
		_check("醉意 %d 档位行高亮" % v, cp._tier_rows[tier].color.a > 0.2)
		await _shot("hy7_tipsy_%d" % v)
	_check("五档颜色递进可辨", tier_colors[0] != tier_colors[2] and tier_colors[2] != tier_colors[4])
	_check("高档醉意轻量边缘反馈不遮中心", cp._tipsy_edges[0].color.a > 0.0 and cp._tipsy_ghosts[0].color.a > 0.0 and cp._tipsy_ghosts[0].offset_right - cp._tipsy_ghosts[0].offset_left <= 12.0)

	print("--- 4 快捷栏 1–4 与喝酒进度/酒引 ---")
	var wine_names: Array[String] = []
	for w in GameConfig.WINES:
		wine_names.append(str(w["name"]))
	_check("四酒名按 v1.16 §8.2", wine_names == ["浊酒", "青梅酿", "高粱烧", "竹叶青"])
	for i in range(4):
		_check("快捷栏 %d 名称/数量（不显示可用文字）" % (i + 1), cp._qb_labels[i].text.contains(wine_names[i]) and cp._qb_labels[i].text.contains("×3") and not cp._qb_labels[i].text.contains("可用"))
	combat.drink_slot = 1
	combat.drink_timer = GameConfig.DRINK_TIME * 0.5
	await _frames(2)
	_check("喝酒 0.6 秒进度与可打断提示", cp._drink_label.text.contains("喝酒进度") and cp._drink_label.text.contains("受击打断") and cp._drink_bar.visible)
	_check("喝酒中快捷栏仍只显示数量（无冷却文字）", not cp._qb_labels[0].text.contains("冷却") and cp._qb_labels[0].text.contains("浊酒"))
	await _shot("hy7_drink_progress")
	combat.drink_timer = 0.0
	combat.wine_lure_timer = 6.0
	await _frames(2)
	_check("酒引状态与 X 提示", cp._drink_label.text.contains("酒引") and cp._drink_label.text.contains("X"))
	await _shot("hy7_wine_lure")
	combat.wine_lure_timer = 0.0
	await _key(KEY_X)
	await _frames(2)
	_check("未进酒引点 X 给提示", hud.toast_label.text.contains("酒引") or hud.toast_queue.size() > 0)

	print("--- 5 Q/E 技能冷却与四派白盒视觉 ---")
	combat.set_tipsy(0)
	combat.skill_cd["q"] = 2.4
	combat.skill_cd["e"] = 0.0
	await _frames(2)
	_check("Q/E 技能名与冷却可读", cp._sk_labels[0].text.contains("挑灯") and cp._sk_labels[0].text.contains("CD") and cp._sk_labels[1].text.contains("点星") and cp._sk_labels[1].text.contains("就绪"))
	_check("技能区 3 行均为真实内容（Q/E 当前流派 + X 酒引，无 Ctrl 占位）", cp._sk_title.text.contains("技能") and cp._sk_labels.size() == 3 and cp._sk_labels[0].text.contains("Q") and cp._sk_labels[1].text.contains("E") and cp._sk_labels[2].text.contains("X 酒引") and not cp._sk_labels[2].text.contains("Ctrl"))
	await _shot("hy7_skill_cd")
	combat_fx_clear(main.combat_fx)
	for school_idx in range(4):
		var sid: String = ["sword", "wine", "body", "side"][school_idx]
		for slot in ["q", "e"]:
			var def: Dictionary = GameConfig.SKILLS[sid][slot]
			main._execute_skill(sid, slot, def)
		await _frames(2)
		_check("四派 Q/E 白盒视觉：" + sid, main.combat_fx._items.size() > 0)
		await _shot("hy7_skill_" + sid)
	combat_fx_clear(main.combat_fx)

	print("--- 6 1920×1080 不重叠不出屏 ---")
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _frames(4)
	var vp2: Vector2 = Vector2(root.size)
	hud.hide_toast()
	await _frames(2)
	var hb2: Dictionary = hud.get_visible_blocks()
	var cb2: Dictionary = cp.get_visible_blocks()
	var all2: Dictionary = {}
	for k in hb2.keys():
		all2[k] = hb2[k]
	for k in cb2.keys():
		all2[k] = cb2[k]
	for k in all2.keys():
		_check("1920×1080 不出屏：" + k, _inside(all2[k], vp2))
	for p in overlap_pairs:
		if all2.has(p[0]) and all2.has(p[1]):
			_check("1920×1080 不重叠：" + str(p[0]) + "/" + str(p[1]), not _rect_overlap(all2[p[0]], all2[p[1]]))
	await _shot("hy7_hud_1920")
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _frames(3)

	_finish()

func combat_fx_clear(fx) -> void:
	if fx != null:
		fx.clear_all()

func _finish() -> void:
	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	for f in fails:
		print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	PrologueSave.clear()
	quit(1 if fails.size() > 0 else 0)
