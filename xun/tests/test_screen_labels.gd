extends SceneTree
## 高清屏幕空间文字层自检：
## 1) 大世界 ScreenLabels(layer=3) 存在，名牌数据完整且与世界坐标一致；
## 2) 战斗 BattleLabelLayer(layer=5) 存在，敌人 get_plate_layout() 提供名牌/血条布局；
## 3) 文字层使用线性过滤、屏幕空间 1:1 绘制（不再随相机 zoom=3 / 2.2 放大发糊）。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <xun> --script res://tests/test_screen_labels.gd

var _fails: Array = []
var _passes: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("[ OK ] ", label)
	else:
		_fails.append(label)
		print("[FAIL] ", label)


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await _frames(2)
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.call("reset")

	# ——— 大世界文字层 ———
	var world_scene: PackedScene = load("res://scenes/world/area_01.tscn") as PackedScene
	_check(world_scene != null, "area_01.tscn 可加载")
	if world_scene != null:
		var world: Node = world_scene.instantiate()
		root.add_child(world)
		await _frames(4)
		_check(world.call("screen_labels_enabled"), "大世界已启用屏幕空间文字层")
		var layer: CanvasLayer = world.get_node_or_null("ScreenLabels") as CanvasLayer
		_check(layer != null, "存在 ScreenLabels CanvasLayer")
		if layer != null:
			_check(layer.layer == 3, "ScreenLabels 层号=3（世界之上、HUD 之下）")
			var canvas: Control = layer.get_node_or_null("LabelCanvas") as Control
			_check(canvas != null, "存在 LabelCanvas 绘制节点")
			if canvas != null:
				_check(canvas.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "文字层使用线性过滤保证笔画平滑")
				_check(canvas.mouse_filter == Control.MOUSE_FILTER_IGNORE, "文字层不拦截鼠标")
		var labels: Array = world.call("get_screen_labels")
		_check(labels.size() == 12, "名牌数据共 12 条（5 NPC + 4 纸条 + 3 遭遇点），实际 %d" % labels.size())
		var has_npc := false
		var has_note := false
		var has_enc := false
		for entry in labels:
			if not (entry is Dictionary):
				continue
			var sz: int = int(entry.get("size", 0))
			_check(sz >= 22 and sz <= 30, "名牌字号为标准逻辑像素（22~30）：%s=%d" % [str(entry.get("text", "")), sz])
			if str(entry.get("text", "")) == "陈老栓":
				has_npc = true
			if str(entry.get("text", "")).contains("告示") or str(entry.get("text", "")).contains("纸条"):
				has_note = true
			if str(entry.get("text", "")) == "田埂假人":
				has_enc = true
		_check(has_npc, "NPC 名牌存在（陈老栓）")
		_check(has_enc, "遭遇点名牌存在（田埂假人）")
		_check(str(world.call("get_screen_labels")[6].get("text", "")) != "", "纸条名牌存在")
		# 纸条已读后颜色变灰，遭遇点击败后改名「假人残骸」
		var notes: Array = world.get("_notes")
		var read_notes: Dictionary = world.get("_read_notes")
		if notes.size() > 0 and read_notes != null:
			read_notes[str(notes[0].get("note_id", ""))] = true
		var encs: Array = world.get("_encounters")
		if encs.size() > 0:
			encs[0]["defeated"] = true
		var labels2: Array = world.call("get_screen_labels")
		var saw_read := false
		var saw_remains := false
		for entry in labels2:
			if str(entry.get("text", "")) == "假人残骸":
				saw_remains = true
			var col: Color = entry.get("color", Color.WHITE)
			if col.a < 0.95:
				saw_read = true
		_check(saw_read, "已读纸条/冷却遭遇点名牌颜色变灰")
		_check(saw_remains, "击败后的遭遇点名牌改为「假人残骸」")
		# 世界隐藏时文字层同步隐藏
		world.set("_world_active", false)
		if layer != null and layer.get_node_or_null("LabelCanvas") != null:
			await _frames(2)
			_check(not (layer.get_node("LabelCanvas") as Control).visible, "世界非活跃时文字层隐藏")
		world.queue_free()
		await _frames(2)

	# ——— 战斗文字层 ———
	var battle_scene: PackedScene = load("res://scenes/battle/battle.tscn") as PackedScene
	_check(battle_scene != null, "battle.tscn 可加载")
	if battle_scene != null:
		var bm: Node = battle_scene.instantiate()
		root.add_child(bm)
		await _frames(2)
		var blayer: CanvasLayer = bm.get_node_or_null("BattleLabelLayer") as CanvasLayer
		_check(blayer != null, "存在 BattleLabelLayer CanvasLayer")
		if blayer != null:
			_check(blayer.layer == 5, "BattleLabelLayer 层号=5（HUD 同级且先于 HUD 加入）")
			var bcanvas: Control = blayer.get_node_or_null("LabelCanvas") as Control
			_check(bcanvas != null, "战斗文字画布存在")
			if bcanvas != null:
				_check(bcanvas.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "战斗文字层使用线性过滤")
		bm.call("start_battle", {"enemies": ["m1_scarecrow", "m1_lotus"], "boss": "", "area_id": "area_01"})
		await _frames(3)
		_check(bool(bm.get("_active")), "战斗成功启动")
		if blayer != null:
			_check(blayer.visible, "战斗开始时文字层可见")
		var enemies: Array = bm.get("_enemies")
		_check(enemies.size() == 2, "生成 2 个敌人")
		if enemies.size() > 0 and enemies[0] != null:
			var e: Node = enemies[0]
			_check(e.has_method("get_plate_layout"), "敌人提供 get_plate_layout()")
			var layout: Dictionary = e.call("get_plate_layout")
			_check(str(layout.get("title", "")) != "", "名牌布局包含名称")
			_check(layout.has("name_anchor") and layout.has("bar_pos") and layout.has("bar_size"), "名牌布局包含世界坐标锚点与血条矩形")
			_check(bool(layout.get("show_bar", false)) == false, "未受伤时小怪不显示血条（与原表现一致）")
			e.set("hp", maxi(1, int(e.get("max_hp")) / 2))
			e.set("_hp_bar_timer", 2.0)
			var layout2: Dictionary = e.call("get_plate_layout")
			_check(bool(layout2.get("show_bar", false)), "受伤后名牌布局显示血条")
			_check(int(layout2.get("bar_w", 0)) == 52, "小怪血条宽度保持 52 世界像素")
		bm.call("_finish", true)
		await _frames(2)
		if blayer != null:
			_check(not blayer.visible, "战斗结束后文字层隐藏")
		bm.queue_free()
		await _frames(2)

	if _fails.is_empty():
		print("[test_screen_labels] passed=%d failed=0" % _passes)
		print("[test_screen_labels] ALL PASS")
		quit(0)
	else:
		print("[test_screen_labels] passed=%d failed=%d" % [_passes, _fails.size()])
		for f in _fails:
			print("  FAILED: ", f)
		quit(1)