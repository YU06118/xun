extends SceneTree

# VSlice-3D-7 验收：启动清旧档 + R 重玩彻底重置 + 重新走选角 + 预设名
# 真机等价：R → 删档 → 重载场景 → 序章开场 → 井边 → 村口 → 绑定 → 选角（不得沿用旧名字/天赋/衣服/属性）

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const PrologueSave := preload("res://scripts/PrologueSave.gd")

var main: Node3D = null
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

func _press_r() -> void:
	var down := InputEventKey.new()
	down.keycode = KEY_R
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	await physics_frame
	var up := InputEventKey.new()
	up.keycode = KEY_R
	up.pressed = false
	Input.parse_input_event(up)
	for i in range(20):
		await process_frame
	await physics_frame

func _run() -> void:
	PrologueSave.clear()
	PrologueSave.save_dict({
		"prologue_done": true,
		"mainline_started": true,
		"selection": {
			"name": "沈酩",
			"gender": "男",
			"origin": "标准",
			"school": "剑修",
			"school_color": [0.86, 0.88, 0.94, 1.0],
			"talents": ["power", "swift", "ironbone"],
			"points": {"hp": 4, "attack": 3},
			"appearance": "青衫",
			"appearance_color": [0.28, 0.68, 0.82, 1.0],
			"body_scale": 1.0,
			"bonuses": {"hp_flat": 32},
		},
		"applied": {"max_hp": 132},
		"progress": {"memory_talked": false, "dummy_defeated": false, "pool_bound": true, "panel_demo_done": true},
	})
	_check("预置旧存档（沈酩/已确认/132 血/已绑定）", PrologueSave.exists())
	print("=== VSlice-3D-8 启动清档 / R 重玩 / 重新选角 / 预设名验收 ===")

	print("--- 1 启动先清旧档：从序章开场重走（不显示沈酩/132 血） ---")
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(3)
	var pro = main.prologue
	var sel = main.select_ui
	_check("场景已加载并进入当前场景", current_scene == main and pro != null and sel != null)
	_check("启动已清除旧存档", not PrologueSave.exists() or pro.startup_save_discarded)
	_check("启动不续接 MAINLINE，停在序章开场", pro.opening_active and pro.phase == 0 and not pro.mainline_started and not pro.resumed_from_save)
	_check("旧角色未生效（空名/未确认/空天赋加点/无名牌）", pro.player_name == "" and not pro.confirmed and pro.applied.is_empty() and pro.talents.is_empty() and pro.points.is_empty() and pro.get_hooks()["player_name_label"] == "")
	_check("选角前为基础 100/100 血量", main.player.max_hp == GameConfig.PLAYER_MAX_HP and main.player.hp == GameConfig.PLAYER_MAX_HP and main.hud.hp_label.text.contains("100"))
	_check("HUD 键位已同步 3D-8（右键/1–4/QE/体力格挡，常驻条已隐藏）", main.hud.keys_label.text == GameConfig.KEYS_TEXT and main.hud.keys_label.text.contains("右键 格挡") and main.hud.keys_label.text.contains("1–4 喝酒") and main.hud.keys_label.text.contains("Q/E") and main.hud.block_pips.size() == GameConfig.BLOCK_MAX_PIPS and not main.hud.keys_label.visible)
	_check("启动在井边且探索度 0 未进村", main.player.global_position.distance_to(PrologueConfig.WAKE_SPAWN_POS) < 0.3 and main.chapter1.exploration_percent() == 0.0)

	print("--- 2 先打一局：确认存档写入并带上旧选角 ---")
	pro.debug_skip_to_mainline(true)
	await _frames(2)
	var old_name: String = pro.player_name
	var old_hp: int = main.player.max_hp
	main.chapter1.debug_fill_exploration()
	await _frames(1)
	_check("旧局存档已写入", PrologueSave.exists())
	_check("旧局选角已应用（有名字/生命 >100/探索度 100）", old_name != "" and old_hp > GameConfig.PLAYER_MAX_HP and int(round(main.exploration_percent())) == 100)

	print("--- 3 按 R：删档 + 重载 + 回序章井边 ---")
	await _press_r()
	var m2: Node = current_scene
	_check("场景已重载（不是旧实例）", m2 != null and is_instance_valid(m2) and m2 != main)
	if m2 == null or not is_instance_valid(m2) or m2 == main:
		_finish()
		return
	main = m2
	pro = main.prologue
	sel = main.select_ui
	_check("最小存档已被清空", not PrologueSave.exists())
	_check("回到序章开场（不是 MAINLINE）", pro.opening_active and pro.phase == 0 and not pro.mainline_started)
	_check("回到井边出生点", main.player.global_position.distance_to(PrologueConfig.WAKE_SPAWN_POS) < 0.3)
	_check("旧选角结果已清空", pro.player_name == "" and pro.applied.is_empty() and pro.talents.is_empty() and not pro.confirmed)
	_check("玩家属性回默认（生命 100 / 双跳锁）", main.player.max_hp == GameConfig.PLAYER_MAX_HP and main.player.hp == GameConfig.PLAYER_MAX_HP and not main.player.double_jump_unlocked)
	_check("探索度/枯井/打捞/精英全部归零", int(round(main.exploration_percent())) == 0 and not main.chapter1.well_unlocked and not main.chapter1.brew_ready and not main.chapter1.straw_king_defeated)
	_check("结束卡/死亡卡隐藏", not main.hud.end_card_panel.visible and not main.hud.death_panel.visible)

	print("--- 4 重新走流程：选角必须重开且为默认值 ---")
	pro.debug_complete_opening()
	await _frames(1)
	pro.debug_complete_wake()
	await _frames(2)
	pro.debug_complete_binding()
	await _frames(1)
	pro.on_panel_opened()
	var opened: bool = pro.debug_open_selection(false)
	await _frames(1)
	_check("绑定后再次打开选角（未跳过）", opened and sel.is_open and pro.phase == 5)
	_check("名字回到默认预设（晏清）", sel.name_text() == String(PrologueConfig.MALE_NAME_PRESETS[0]) and sel.name_text() == "晏清")
	_check("天赋/加点/性别/流派/外貌全部默认", sel.talent_pick.is_empty() and sel.gender_index == 0 and sel.school_index == 0 and sel.appearance_index == 0 and int(sel.remaining_points()) == 10)
	_check("旧名字未被沿用", sel.name_text() != old_name or old_name == "晏清")

	print("--- 5 重新确认 → 新角色生效（不沿用旧值） ---")
	sel.debug_fill_default()
	var r: Dictionary = sel.try_confirm()
	await _frames(2)
	_check("确认成功并进入主线", bool(r.get("ok", false)) and pro.mainline_started and pro.confirmed)
	_check("新角色名是预设默认名", pro.player_name == "晏清")
	_check("存档按新角色重写", PrologueSave.exists() and pro.last_save_ok)

	print("--- 6 预设名（作者最新男女十名，不支持自命名/随机） ---")
	var presets: Array = PrologueConfig.NAME_PRESETS
	_check("十名预设等于作者最新名单", PrologueConfig.MALE_NAME_PRESETS == ["晏清", "朗润", "昭晖", "景行", "温叙"] and PrologueConfig.FEMALE_NAME_PRESETS == ["栖梧", "归朴", "安澜", "灵均", "望舒"] and presets == PrologueConfig.MALE_NAME_PRESETS + PrologueConfig.FEMALE_NAME_PRESETS)
	_check("预设名不含 NPC 阿寿", not presets.has("阿寿"))
	_check("仅从预设十名选取，无自定义/随机入口", not PrologueConfig.NAME_CUSTOM_ENABLED and not PrologueConfig.NAME_RANDOM_ENABLED and PrologueConfig.NAME_LIST_SOURCE == "author_confirmed_gender_split")
	var removed: Array = ["沈酩", "谢无咎", "陆玄醺", "顾长梦", "江余", "阿寿", "杜若", "无名", "谢三", "青禾", "阿盏", "苏晚"]
	var leaked: Array = []
	for n in removed:
		if presets.has(n):
			leaked.append(n)
	_check("被移除旧名不得再作主角预设（%s）" % str(leaked), leaked.is_empty())

	_finish()

func _finish() -> void:
	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	if not fails.is_empty():
		for f in fails:
			print("  ! ", f)
	print("RESULT: %s" % ("ALL PASS" if fails.is_empty() else "HAS FAILURES"))
	quit(1 if not fails.is_empty() else 0)
