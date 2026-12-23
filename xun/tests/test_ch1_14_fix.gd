## 《醺》第一章审查清单 CH1-14（P2）回归测试（headless）
## 覆盖：① 封印门槛按当前章节查主线，未配置主线的章节不被主线项锁死；
## ② 已读纸条 / 已击败遭遇点随 GameState.flags 存档往返，读档重置后不复活、不重复计探索；
## ③ HUD 主线优先追踪 + 支线折叠计数，步骤行不再重复 step/total，进度百分比与当前 step 一致。
## 运行：$G --headless --path <xun> --script res://tests/test_ch1_14_fix.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null
var _player: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_check("main.tscn 可加载", false)
		_finish()
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(0.6).timeout
	_main.call("_on_start_requested")
	await create_timer(0.6).timeout
	# 开局后再收雅咪猫并恢复 world_active，避免新档必遇猫追人弹层造成偶发干扰
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
		ys.call("_despawn_cat")
	_world = _main.get_node_or_null("World")
	if _world != null:
		_world.call("set_world_active", true)
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return
	_player = _world.get_player()
	_check("玩家节点已生成", _player != null)
	# 新口径：主线在酒糟池记名写档后才接；测试显式记名并接 q1，聚焦闸门/追踪断言。
	_gs().flags["hero_registered"] = true
	_qm().accept("q1_main")

	await _test_gate_main_quest()
	await _test_save_restore_state()
	await _test_hud_tracking()

	_main.queue_free()
	await process_frame
	await process_frame
	_finish()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _gs() -> Node:
	return root.get_node("GameState")


func _qm() -> Node:
	return root.get_node("QuestManager")


func _find_interactable(want: Dictionary) -> Dictionary:
	for item in _world.get_interactables():
		var ok := true
		for k in want.keys():
			if str(item.get(k, "")) != str(want[k]):
				ok = false
				break
		if ok:
			return item
	return {}


func _interact(item: Dictionary) -> bool:
	_player.global_position = (item["pos"] as Vector2) + Vector2(10.0, 10.0)
	var acted: bool = bool(_world.call("interact"))
	await _close_dialogue()
	return acted


func _close_dialogue() -> void:
	var d: Node = _main.get("_dialogue")
	if d != null and d.has_method("hide_box"):
		d.call("hide_box")
	if _main.has_method("_on_dialogue_finished"):
		_main.call("_on_dialogue_finished")
	await process_frame
	await process_frame
	_world.call("set_world_active", true)


# ————————————————————————————— CH1-14 ① 章节主线门槛 —————————————————————————————

func _test_gate_main_quest() -> void:
	var qm := _qm()
	# 第一章主线按 quests 表 chapter 匹配查得 q1_main
	var main_id: String = str(_world.call("_chapter_main_quest_id"))
	_check("CH1-14 第一章主线查得 q1_main", main_id == "q1_main")
	# q1_main 已接取：闸门不卡主线项
	var gate: Dictionary = _world.call("_boss_seal_gate")
	var missing: Array = gate.get("missing", [])
	_check("CH1-14 已接主线时闸门不报「主线任务尚未接取」", not missing.has("主线任务尚未接取"))
	# 清空任务状态：第一章未接主线应被闸门拦下
	qm.reset()
	gate = _world.call("_boss_seal_gate")
	missing = gate.get("missing", [])
	_check("CH1-14 未接主线时闸门报「主线任务尚未接取」", missing.has("主线任务尚未接取"))
	# 本章未配置主线（quests 表临时清空）：闸门不卡主线项，避免后续未配置章节永远锁死
	var dt := root.get_node_or_null("DataTables")
	var orig_quests: Variant = null
	if dt != null and dt.tables.has("quests"):
		orig_quests = dt.tables["quests"]
		var empty_quests: Array[Dictionary] = []
		dt.tables["quests"] = empty_quests
	gate = _world.call("_boss_seal_gate")
	missing = gate.get("missing", [])
	_check("CH1-14 未配置主线的章节不被主线项锁死", not missing.has("主线任务尚未接取"))
	if dt != null and orig_quests != null:
		dt.tables["quests"] = orig_quests
	# 复位任务状态，避免污染后续断言
	qm.reset()


# ————————————————————————————— CH1-14 ② 读档状态恢复 —————————————————————————————

func _test_save_restore_state() -> void:
	var gs := _gs()
	# 预置其他区域的已读/已击败条目，验证本区 persist 合并保留而不是覆盖
	gs.flags["read_notes"] = ["area_02:note_2_01", "area_03:note_3_01"]
	gs.flags["defeated_encounters"] = ["area_02:enc_01", "area_03:enc_02"]
	# 读一张纸条
	var note_item := _find_interactable({"kind": "note"})
	_check("CH1-14 找到纸条交互点", not note_item.is_empty())
	var note_id := ""
	if not note_item.is_empty():
		note_id = str(note_item["note"]["note_id"])
		await _interact(note_item)
		_check("CH1-14 读纸条写入 _read_notes", bool(_world.get("_read_notes").has(note_id)))
		_check("CH1-14 纸条记入探索点 note:<id>", gs.explore_visited("area_01").has("note:" + note_id))
		_check("CH1-14 读纸条 persist 保留其他区域已读条目", gs.flags["read_notes"].has("area_02:note_2_01") and gs.flags["read_notes"].has("area_03:note_3_01"))
	# 模拟一场遭遇战胜利结算：标记击败并写入 flags
	var encounters: Array = _world.get("_encounters")
	_check("CH1-14 存在遭遇点", not encounters.is_empty())
	var enc_id := ""
	if not encounters.is_empty():
		var enc: Dictionary = encounters[0]
		enc_id = str(enc.get("id", ""))
		_world.set("_pending_encounter_id", enc_id)
		_world.call("on_battle_finished", {"victory": true})
		_check("CH1-14 遭遇点击败标记写入", bool(enc.get("defeated", false)))
		_check("CH1-14 遭遇 persist 保留其他区域已击败条目", gs.flags["defeated_encounters"].has("area_02:enc_01") and gs.flags["defeated_encounters"].has("area_03:enc_02"))
	# 存档序列化/反序列化往返后重置世界（模拟读档重建路径）
	var data: Dictionary = gs.to_dict()
	gs.from_dict(data)
	_world.call("reset_world", true)
	# 读档不卡碰撞/不锁输入：玩家回到出生点、输入启用、未阵亡，碰撞区随 reset_world 重建
	if _player != null:
		_check("CH1-14 读档后玩家输入未被锁", bool(_player.get("input_enabled")))
		var spawn: Vector2 = _world.get("_spawn_point")
		_check("CH1-14 读档后玩家回到出生点", _player.global_position.distance_to(spawn) < 32.0)
		_check("CH1-14 读档后玩家未阵亡", not bool(_player.call("is_dead")))
	_check("CH1-14 读档重置后其他区域条目仍在", gs.flags["read_notes"].has("area_02:note_2_01") and gs.flags["defeated_encounters"].has("area_02:enc_01"))
	# 已读纸条保留
	var read_notes: Dictionary = _world.get("_read_notes")
	_check("CH1-14 读档后已读纸条仍在", note_id != "" and read_notes.has(note_id))
	# 已击败遭遇点保留，不复活重打
	var enc2: Dictionary = {}
	for e in encounters:
		if str(e.get("id", "")) == enc_id:
			enc2 = e
	_check("CH1-14 读档后遭遇点仍为已击败", not enc2.is_empty() and bool(enc2.get("defeated", false)))
	# 已击败遭遇点不进入自动遭遇触发（冷却归零也不触发）
	if not enc2.is_empty():
		_player.global_position = enc2.get("pos", Vector2.ZERO)
	_world.set("_clock", 0.0)
	_world.call("_check_auto_encounters")
	_check("CH1-14 已击败遭遇点不再自动触发", str(_world.get("_pending_encounter_id")) == "")
	# 已击败遭遇点不进入 F 交互候选
	var nearest: Dictionary = _world.call("_find_nearest")
	var nearest_enc: Dictionary = nearest.get("enc", {})
	_check("CH1-14 已击败遭遇点不进入交互候选", str(nearest_enc.get("id", "")) != enc_id)
	# 探索去重：同一张纸条重复阅读不重复计数
	if note_id != "":
		await _interact(note_item)
		var dup := 0
		for m in gs.explore_visited("area_01"):
			if str(m) == "note:" + note_id:
				dup += 1
		_check("CH1-14 重复读同一张纸条不重复计探索点", dup == 1)
	# 清理本测试写入的 flags / 任务状态
	gs.flags["read_notes"] = []
	gs.flags["defeated_encounters"] = []
	gs.flags["explore"] = {}
	_qm().reset()


# ————————————————————————————— CH1-14 ③ HUD 多任务追踪 —————————————————————————————

func _test_hud_tracking() -> void:
	var qm := _qm()
	var hud_script: GDScript = load("res://scripts/ui/hud.gd")
	var hud: Node = hud_script.new()
	root.add_child(hud)
	await process_frame
	await process_frame
	qm.start_quest("q1_main")
	qm.start_quest("q2_side")
	qm.start_quest("q3_side")
	hud.call("refresh")
	await process_frame

	# 压祟句本场可用/已用状态位进入客座状态行
	var guest: Label = hud.get("_guest_label")
	_check("HUD 压祟句本场状态位可见", guest != null and guest.text.contains("压祟句"))

	var title: Label = hud.get("_quest_title")
	var meta: Label = hud.get("_quest_meta")
	var box: VBoxContainer = hud.get("_quest_obj_box")
	_check("CH1-14 HUD 追踪标题为主线", title != null and title.text == "初入荒村")
	var lines: Array = []
	for c in box.get_children():
		if c is Label:
			lines.append(str(c.text))
	var joined := " ".join(lines)
	_check("CH1-14 支线折叠计数可见", joined.contains("其他支线 ×2"))
	_check("CH1-14 支线标题列出", joined.contains("阿寿捉迷藏") and joined.contains("白五找酒"))
	# 步骤行不再重复 step/total
	var re := RegEx.new()
	re.compile(r"\d/\d")
	var has_step_total := false
	for l in lines:
		if re.search(l) != null:
			has_step_total = true
	_check("CH1-14 步骤行无重复 step/total", not has_step_total)
	# 百分比与当前 step 一致：q1_main 4 步、step=0 → 0%
	_check("CH1-14 meta 百分比与当前 step 一致", meta != null and meta.text.contains("0%"))
	# 4 个主线步骤行 + 1 行支线折叠
	_check("CH1-14 主线步骤行加支线折叠行共 5 行", lines.size() == 5)

	qm.reset()
	hud.queue_free()
	await process_frame


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
