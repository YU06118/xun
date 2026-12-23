## 《醺》v1.15 试玩反馈：大世界交互 / 碰撞问题回归（headless，实例化 main.tscn）
## 覆盖 FB-008 树桩、FB-010 房屋碰撞、FB-011 空地装饰、FB-013 老井、
## FB-014 平台白盒默认隐藏、FB-016 石碑放大、FB-019 封印门槛、FB-021 木桩一次性、
## FB-030 土地庙递进台词与过场遮罩。
## 运行：$G --headless --path <xun> --script res://tests/test_v115_fb_world_interact.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null
var _player: Node = null
var _dialogue_lines: Array = []
var _battle_configs: Array = []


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
	# 固定性：关闭 v1.11 雅咪彩蛋随机刷新（与 test_m3b_world 同口径）
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
		root.get_node("GameState").call("ya_mimi_node")["ya_mimi_start_met"] = true
	_main.call("_on_start_requested")
	await create_timer(0.6).timeout

	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return
	_player = _world.get_player()
	_check("玩家节点已生成", _player != null)
	_world.connect("dialogue_requested", Callable(self, "_on_dialogue"))
	_world.connect("battle_requested", Callable(self, "_on_battle"))

	await _test_stump()
	await _test_house_collisions()
	await _test_empty_area_props()
	await _test_well()
	await _test_platform_hidden()
	await _test_stele()
	await _test_seal_gate()
	await _test_dummy_once()
	await _test_shrine_progressive()
	_finish()


# —— FB-008：老槐树旁树桩可交互，F 给出说明文字 ————————————————————

func _test_stump() -> void:
	var stump := _find_item("stump")
	_check("FB-008 树桩交互点已注册", not stump.is_empty())
	if stump.is_empty():
		return
	_player.global_position = stump["pos"] + Vector2(12.0, 12.0)
	_dialogue_lines.clear()
	var acted: bool = bool(_world.call("interact"))
	await _close_dialogue()
	_check("FB-008 树桩 F 交互返回成功", acted)
	_check("FB-008 树桩弹出说明文字", not _dialogue_lines.is_empty() and str(_dialogue_lines[0]).contains("树桩"))


# —— FB-010：旧屋 / 祠堂矩形碰撞，不压出生点 ————————————————————————

func _test_house_collisions() -> void:
	var body: Node = _world.get_node_or_null("HouseCollisions")
	_check("FB-010 房屋碰撞节点已构建", body != null)
	if body == null:
		return
	var shapes: Array = body.get_children()
	var house_shapes: Array = []
	for c in shapes:
		if c is CollisionShape2D:
			house_shapes.append(c)
	_check("FB-010 四屋 + 祠堂共 5 个碰撞体", house_shapes.size() >= 5)
	# 出生点不得落在任何房屋碰撞矩形内
	var spawn: Vector2 = _player.global_position
	var inside := false
	for c in house_shapes:
		var shape: RectangleShape2D = c.shape as RectangleShape2D
		var rect := Rect2(c.position - shape.size * 0.5, shape.size)
		if rect.has_point(spawn):
			inside = true
	_check("FB-010 出生点不与房屋碰撞体重叠", not inside)

	# 重载重建后房屋碰撞不得丢失（reset_world/switch_area 都经 _rebuild_area_collisions）。
	_world.call("reset_world", true)
	var rebuilt: Node = _world.get_node_or_null("HouseCollisions")
	_check("重载重建后房屋碰撞节点仍存在", rebuilt != null)
	if rebuilt != null:
		var rebuilt_shapes: Array = []
		for c in rebuilt.get_children():
			if c is CollisionShape2D:
				rebuilt_shapes.append(c)
		_check("重载重建后四屋 + 祠堂共 5 个碰撞体", rebuilt_shapes.size() >= 5)


# —— FB-011：空地补装饰，不与已有交互点重叠 ————————————————————————

func _test_empty_area_props() -> void:
	var props: Array = _world.get("_props_static")
	_check("FB-011 装饰占位已生成", props != null and props.size() >= 30)
	# 新装饰点不得压在已有交互点（NPC / 纸条 / 遭遇点 / 功能位）60px 以内
	var avoid: Array = []
	for n in _world.get("_npcs"):
		avoid.append(n["pos"])
	for n2 in _world.get("_notes"):
		avoid.append(n2["pos"])
	for e in _world.get("_encounters"):
		avoid.append(e["pos"])
	avoid.append(_world.get("_shrine_pos"))
	avoid.append(_world.get("_well_pos"))
	avoid.append(_world.get("_tree_pos"))
	avoid.append(_world.get("_hall_pos"))
	var bad := 0
	for p in props:
		# 仅检查 FB-011 新增装饰（seed ≥ 29）；原有占位不参与避让判定
		if int(p.get("seed", 0)) < 29:
			continue
		var pos: Vector2 = p["pos"]
		for a in avoid:
			if pos.distance_to(a) < 60.0:
				bad += 1
	_check("FB-011 装饰不压已有交互点", bad == 0)


# —— FB-013：老井可交互，F 给氛围描述 ————————————————————————————————

func _test_well() -> void:
	var well := _find_item("well")
	_check("FB-013 老井交互点已注册", not well.is_empty())
	if well.is_empty():
		return
	_player.global_position = well["pos"] + Vector2(12.0, 12.0)
	_dialogue_lines.clear()
	var acted: bool = bool(_world.call("interact"))
	await _close_dialogue()
	_check("FB-013 老井 F 交互返回成功", acted)
	_check("FB-013 老井弹出井绳 / 井水 / 回声描述", not _dialogue_lines.is_empty() and str(_dialogue_lines[0]).contains("井"))


# —— FB-014：平台白盒默认隐藏，数据 / 分层保留 ——————————————————————

func _test_platform_hidden() -> void:
	var canvas: Node = _world.get_node_or_null("PlatformCanvas")
	_check("FB-014 PlatformCanvas 节点存在", canvas != null)
	if canvas == null:
		return
	_check("FB-014 白盒调试开关默认关闭", bool(canvas.get("debug_draw_boxes")) == false)
	var plats: Array = canvas.get_platforms()
	_check("FB-014 平台数据保留（3 个）", plats.size() == 3)
	_check("FB-014 支撑高度查询可用", is_equal_approx(_world.call("get_support_height", Vector2(1100, 800), 56.0), 56.0))


# —— FB-016：石碑放大查看，关闭后恢复 HUD / 输入 ————————————————————

func _test_stele() -> void:
	var stele := _find_item("stele")
	_check("FB-016 石碑交互点已注册", not stele.is_empty())
	if stele.is_empty():
		return
	# 田埂石碑（纸条 R1-04）仍是独立交互点，不得被误删
	var note_stone: Dictionary = _find_item("note")
	_check("FB-016 田埂石碑纸条交互点保留", not note_stone.is_empty())
	_player.global_position = stele["pos"] + Vector2(12.0, 12.0)
	_world.call("interact")
	_check("FB-016 打开石碑放大视图", bool(_world.get("_stele_open")))
	var layer: Node = _world.get_node_or_null("SteleZoom")
	_check("FB-016 放大遮罩可见", layer != null and layer.visible)
	# 再按 F 关闭视图，输入恢复
	_world.call("interact")
	_check("FB-016 关闭石碑放大视图", not bool(_world.get("_stele_open")))
	_check("FB-016 关闭后玩家输入恢复", bool(_player.get("input_enabled")))


# —— FB-019：主祟封印章节门槛 ————————————————————————————————————————

func _test_seal_gate() -> void:
	var seal := _find_item("boss_seal")
	_check("FB-019 主祟封印入口存在", not seal.is_empty())
	if seal.is_empty():
		return
	var gate: Dictionary = _world.call("_boss_seal_gate")
	_check("FB-019 新档默认未达标", not bool(gate.get("ok", false)))
	_check("FB-019 锁定提示列出未达标项", not gate.get("missing", []).is_empty())
	# 满足门槛：主线接取 + 收录两张纸条 + 标记三个探索点
	var qm := root.get_node_or_null("QuestManager")
	if qm != null:
		qm.accept("q1_main")
	var rm := root.get_node_or_null("RuleManager")
	if rm != null:
		rm.collect_rule("R1-01")
		rm.collect_rule("R1-02")
	var gs := root.get_node_or_null("GameState")
	if gs != null:
		gs.mark_explore("area_01", "fb19_n1")
		gs.mark_explore("area_01", "fb19_n2")
		gs.mark_explore("area_01", "fb19_n3")
	var gate2: Dictionary = _world.call("_boss_seal_gate")
	_check("FB-019 达标后封印开放", bool(gate2.get("ok", false)))
	_player.global_position = seal["pos"] + Vector2(12.0, 12.0)
	_battle_configs.clear()
	_world.call("interact")
	# 战斗请求会把世界置为 inactive；测试旁路战斗场景，显式恢复世界供后续断言。
	_world.call("set_world_active", true)
	_check("FB-019 达标后触发主祟战", not _battle_configs.is_empty())
	if not _battle_configs.is_empty():
		_check("FB-019 战斗回执指向 b1", str(_battle_configs[-1].get("boss", "")) == "b1")


# —— FB-021：木桩经验一次性发放，重复交互只给提示 ————————————————————

func _test_dummy_once() -> void:
	var dummy := _find_item("dummy")
	_check("FB-021 木桩交互点已注册", not dummy.is_empty())
	if dummy.is_empty():
		return
	var gs := root.get_node_or_null("GameState")
	if gs == null:
		return
	_player.global_position = dummy["pos"] + Vector2(12.0, 12.0)
	var exp_before: int = int(gs.exp)
	_world.call("interact")
	_check("FB-021 首次领取经验", int(gs.exp) != exp_before or int(gs.level) != 1)
	_check("FB-021 领奖标记已持久化", bool(gs.flags.get("dummy_exp_claimed", false)))
	var exp_after: int = int(gs.exp)
	_world.call("interact")
	_check("FB-021 重复领取不再给经验", int(gs.exp) == exp_after)


# —— FB-030：土地庙递进台词 + 过场遮罩，次数持久化 ————————————————————

func _test_shrine_progressive() -> void:
	var shrine := _find_item("shrine")
	_check("FB-030 土地庙交互点已注册", not shrine.is_empty())
	if shrine.is_empty():
		return
	var gs := root.get_node_or_null("GameState")
	if gs == null:
		return
	var hud := _main.get_node_or_null("Hud")
	_player.global_position = shrine["pos"] + Vector2(12.0, 12.0)

	var expected := [
		"香火钱老子替你欠着。身上那点晦气，消了。",
		"又来了？拜一拜就走吧，别在庙里磨蹭。",
		"你到底要拜几回？香都快被你烧完了。",
	]
	for i in range(4):
		_world.call("interact")
		var count: int = int(gs.flags.get("shrine_used_count", 0))
		_check("FB-030 第 %d 次交互计数持久化" % (i + 1), count == i + 1)
		if hud != null:
			var label: Label = hud.get("_sys_label")
			if i < 3:
				_check("FB-030 第 %d 次台词递进" % (i + 1), label != null and str(label.text).contains(expected[i]))
			else:
				_check("FB-030 第 4 次起沉默不语", label == null or not str(label.text).contains("香火钱"))
	# 过场遮罩存在；动画结束后自动隐藏（手动推进定时器到收尾）
	var veil: Node = _world.get_node_or_null("ShrineVeil")
	_check("FB-030 上香过场遮罩已构建", veil != null)
	_world.call("_update_shrine_anim", 0.9)
	if veil != null:
		_check("FB-030 过场结束后遮罩隐藏", not veil.visible)


func _find_item(kind: String) -> Dictionary:
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == kind:
			return item
	return {}


## 对话类交互弹出后面板会把世界置为 inactive；关闭面板并恢复世界，便于后续断言。
func _close_dialogue() -> void:
	var d: Node = _main.get("_dialogue")
	if d != null and d.has_method("hide_box"):
		d.call("hide_box")
	if _main.has_method("_on_dialogue_finished"):
		_main.call("_on_dialogue_finished")
	# Main 恢复世界延后两帧；等帧走完再做下一次交互断言。
	await process_frame
	await process_frame
	# 测试旁路 UI 关闭流程：显式把世界重新激活（等价 Main._resume_world）。
	_world.call("set_world_active", true)


func _on_dialogue(speaker: String, lines: Array) -> void:
	_dialogue_lines.append_array(lines)


func _on_battle(config: Dictionary) -> void:
	_battle_configs.append(config.duplicate(true))


func _finish() -> void:
	_print_result()
	quit(1 if _fail > 0 else 0)


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _print_result() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
