## 《醺》第一章审查清单 P1 回归测试（headless）
## CH1-08：隐藏物可见/领取/持久化 + q3_side 白五找酒专用事件；
## CH1-09：sq1_01 酒篓拾取、sq1_02 读纸条推进、NPC 接取入口、sq1_03 别名重定向到 q3_side。
## 运行：$G --headless --path <xun> --script res://tests/test_ch1_p1_baiwu_sidequests.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null
var _player: Node = null
var _last_speaker: String = ""
var _last_lines: Array = []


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
	# _on_start_requested 会 reset 新档 flag 触发必遇猫，须在开局后收猫并恢复 world_active，避免帧时序偶发遮挡 F 交互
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
	_world.connect("dialogue_requested", Callable(self, "_on_dialogue"))

	await _test_sq1_01_flow()
	await _test_sq1_02_flow()
	await _test_sq1_03_redirect()
	await _test_baiwu_wine_hidden()
	_test_completed_title_fallback()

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


func _on_dialogue(speaker: String, lines: Array) -> void:
	_last_speaker = speaker
	_last_lines = lines.duplicate()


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


func _find_npc_item(npc_id: String) -> Dictionary:
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == "npc" and str(item["npc"].get("npc_id", "")) == npc_id:
			return item
	return {}


func _find_hidden_item(hid: String) -> Dictionary:
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == "hidden" and str(item["hidden"].get("hidden_id", "")) == hid:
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


# ————————————————————————————— CH1-09 sq1_01 老周的酒篓 —————————————————————————————

func _test_sq1_01_flow() -> void:
	var qm := _qm()
	# 未接取：酒篓交互点不出现
	var basket_before := _find_interactable({"kind": "pickup"})
	_check("CH1-09 未接取 sq1_01 时酒篓不可拾取", basket_before.is_empty())

	var zhou := _find_npc_item("npc_01_laozhou")
	_check("CH1-09 找到老周", not zhou.is_empty())
	if not zhou.is_empty():
		_check("CH1-09 老周 quest_id 指向 sq1_01", str(zhou["npc"].get("quest_id", "")) == "sq1_01")
		await _interact(zhou)
	# 首次对话即完成「对话」第 0 步（accept 先于 talk_npc）
	_check("CH1-09 对话老周接取 sq1_01", qm.is_active("sq1_01"))
	_check("CH1-09 首次对话后步号 0→1", int(qm.get_step("sq1_01")) == 1)

	# 接取后酒篓交互点出现
	var basket := _find_interactable({"kind": "pickup"})
	_check("CH1-09 酒篓交互点已注册（sq1_01 进行中）", not basket.is_empty())
	# 真机回归：_rebuild_interactables 必须请求实体层重绘，否则酒篓只有 F 提示、没有补贴图
	var seq0: int = int(_world.call("get_redraw_seq"))
	_world.call("_rebuild_interactables")
	_check("CH1-09 重建交互点即请求重绘（酒篓补贴图可见）", int(_world.call("get_redraw_seq")) == seq0 + 1)
	if not basket.is_empty():
		var money_before: int = int(_gs().flags.get("money", 0))
		var exp_before: int = int(_gs().exp)
		await _interact(basket)
		var claimed: Dictionary = _gs().flags.get("pickup_claimed", {})
		_check("CH1-09 酒篓领取写入 flags", bool(claimed.get("laozhou_basket", false)))
		_check("CH1-09 酒篓推进 sq1_01 到回报步", int(qm.get_step("sq1_01")) == 2)
		# 重复拾取无效：交互点已消失
		var basket_again := _find_interactable({"kind": "pickup"})
		_check("CH1-09 酒篓领取后不再可交互", basket_again.is_empty())
		# 回报老周 → 完成
		await _interact(zhou)
		_check("CH1-09 回报老周完成 sq1_01", qm.is_completed("sq1_01"))
		var money_after: int = int(_gs().flags.get("money", 0))
		var exp_after: int = int(_gs().exp)
		_check("CH1-09 完成支线入账浮生钱 +20", money_after == money_before + 20)
		_check("CH1-09 完成支线入账经验 +10", exp_after == exp_before + 10)


# ————————————————————————————— CH1-09 sq1_02 青阳子辨纸条 —————————————————————————————

func _test_sq1_02_flow() -> void:
	var qm := _qm()
	var qing := _find_npc_item("npc_01_qingyang")
	_check("CH1-09 找到青阳子", not qing.is_empty())
	if not qing.is_empty():
		_check("CH1-09 青阳子 quest_id 指向 sq1_02", str(qing["npc"].get("quest_id", "")) == "sq1_02")
		await _interact(qing)
	_check("CH1-09 对话青阳子接取 sq1_02", qm.is_active("sq1_02"))
	_check("CH1-09 首次对话后步号 0→1", int(qm.get_step("sq1_02")) == 1)

	# 读两张告示纸条（read_note 推进第 2 步）
	var note1 := _find_interactable({"kind": "note"})
	_check("CH1-09 找到第一张纸条", not note1.is_empty())
	if not note1.is_empty():
		await _interact(note1)
		_check("CH1-09 读第一张纸条推进 sq1_02", int(qm.get_step("sq1_02")) == 2)
	var note2 := _find_interactable({"kind": "note"})
	if not note2.is_empty():
		await _interact(note2)
		_check("CH1-09 读第二张纸条不再误推进", int(qm.get_step("sq1_02")) == 2)

	# 回报道人 → 完成
	await _interact(qing)
	_check("CH1-09 回报青阳子完成 sq1_02", qm.is_completed("sq1_02"))


# ————————————————————————————— CH1-09 sq1_03 别名重定向到 q3_side —————————————————————————————

func _test_sq1_03_redirect() -> void:
	var qm := _qm()
	_check("CH1-09 q3_side 初始未接取", not qm.is_active("q3_side"))
	# 经别名接取：重定向到 q3_side，返回 true
	var started: bool = bool(qm.start_quest("sq1_03"))
	_check("CH1-09 sq1_03 接取重定向到 q3_side", started)
	_check("CH1-09 重定向后 q3_side 进行中", qm.is_active("q3_side"))
	_check("CH1-09 _quests 不写 sq1_03 本体", not bool(qm._quests.has("sq1_03")))
	_check("CH1-09 别名 id 经 is_active 命中", qm.is_active("sq1_03"))
	# 重复接取返回 false
	var again: bool = bool(qm.start_quest("sq1_03"))
	_check("CH1-09 重复接取 sq1_03 返回 false", not again)
	_check("CH1-09 未与 q3_side 双开", qm._quests.size() >= 1 and not qm._quests.has("sq1_03"))


# ————————————————————————————— CH1-08 白五找酒 + 隐藏物领取 —————————————————————————————

func _test_baiwu_wine_hidden() -> void:
	var qm := _qm()
	var gs := _gs()
	var baiwu := _find_npc_item("npc_01_baiwu")
	_check("CH1-08 找到白五", not baiwu.is_empty())
	if not baiwu.is_empty():
		_check("CH1-08 白五 quest_id 指向 q3_side", str(baiwu["npc"].get("quest_id", "")) == "q3_side")
		await _interact(baiwu)
	# q3_side 已在别名接取时进入；步号应为找酒步
	_check("CH1-08 q3_side 进入找酒步", int(qm.get_step("q3_side")) == 1)

	# 通用 explore_mark / read_note 不再误推进 q3_side
	qm.report_event("explore_mark")
	_check("CH1-08 explore_mark 不误推进 q3_side", int(qm.get_step("q3_side")) == 1)
	var note := _find_interactable({"kind": "note"})
	if not note.is_empty():
		await _interact(note)
	_check("CH1-08 read_note 不误推进 q3_side", int(qm.get_step("q3_side")) == 1)

	# 醉意档不足：隐藏物不可见、不可领
	var low_hidden := _find_interactable({"kind": "hidden"})
	_check("CH1-08 醉意档不足时隐藏物不可交互", low_hidden.is_empty())
	var wine_obj: Dictionary = {}
	for h in _world.call("get_hidden_objects"):
		if str(h.get("hidden_id", "")) == "hidden_wine_01":
			wine_obj = h
	_check("CH1-08 取到 hidden_wine_01 数据", not wine_obj.is_empty())
	if not wine_obj.is_empty():
		_check("CH1-08 低档位 hidden_wine_01 不可见", not bool(_world.call("is_hidden_visible", wine_obj)))

	# 醉生档（tier 4）满足 reveal_level 2；不手动 rebuild，验证醉意档变化后 _process 自动重建（真机回归）
	var seq_before: int = int(_world.call("get_redraw_seq"))
	gs.intox = 85.0
	await process_frame
	await process_frame
	_check("CH1-08 醉意升档自动重建并请求重绘（真机回归）", int(_world.call("get_redraw_seq")) > seq_before)
	var wine_item := _find_hidden_item("hidden_wine_01")
	_check("CH1-08 醉生档 hidden_wine_01 可见可交互", not wine_item.is_empty())
	if wine_item.is_empty():
		return
	# 档位回落：隐藏物自动撤下；再升档重新出现
	gs.intox = 0.0
	await process_frame
	await process_frame
	_check("CH1-08 醉意降档自动撤下 hidden_wine_01", _find_hidden_item("hidden_wine_01").is_empty())
	gs.intox = 85.0
	await process_frame
	await process_frame
	wine_item = _find_hidden_item("hidden_wine_01")
	_check("CH1-08 醉意再升档 hidden_wine_01 重新可交互", not wine_item.is_empty())
	if wine_item.is_empty():
		return
	await _interact(wine_item)
	var claimed: Dictionary = gs.flags.get("hidden_claimed", {})
	_check("CH1-08 领取藏酒写入 flags", bool(claimed.get("hidden_wine_01", false)))
	_check("CH1-08 藏酒上报 baiwu_find_wine 推进 q3_side", int(qm.get_step("q3_side")) == 2)
	# 重复领取无效：名牌/交互点消失
	var wine_again := _find_hidden_item("hidden_wine_01")
	_check("CH1-08 藏酒领取后不再可交互", wine_again.is_empty())
	# 回报白五 → 完成
	await _interact(baiwu)
	_check("CH1-08 回报白五完成 q3_side", qm.is_completed("q3_side"))


# ————————————————————————————— CH1-09 完成标题回退 sidequests 表 —————————————————————————————

func _test_completed_title_fallback() -> void:
	var dt: Node = root.get_node("DataTables")
	var row: Dictionary = dt.find_row("sidequests", "id", "sq1_01")
	_check("CH1-09 sidequests 表可取回 sq1_01 标题", str(row.get("title", "")) == "老周的酒篓")
	# 走 main 的完成回调：sidequest id 在 quests 表未命中时回退查 sidequests
	_main.call("_on_quest_completed", "sq1_01")
	var hud: Node = _main.get("_hud")
	var last_text: String = ""
	if hud != null and hud.get("_toast_box") != null and hud.get("_toast_box").get_child_count() > 0:
		var panel: Node = hud.get("_toast_box").get_child(-1)
		var row_box: Node = panel.get_child(0)
		if row_box.get_child_count() > 1:
			last_text = str(row_box.get_child(1).text)
	_check("CH1-09 完成 toast 取到 sidequest 标题", last_text.contains("老周的酒篓"))


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
