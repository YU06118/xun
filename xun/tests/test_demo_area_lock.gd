## 《醺》Demo 流程：章节闸门与区域锁区回归（headless）
## 方案 A：Demo 开放集合只放 area_01（ch00 序章 / ch01 荒村）；集合外区域区域面板禁用前往，
## main 选中兜底拒绝切入。章节链解锁逻辑（StorySystem）保持不变。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_area_lock.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs := root.get_node_or_null("GameState")
	_check("GameState 已加载", gs != null)
	if gs == null:
		_finish()
		return

	# ① Demo 开放集合：area_01 开放，area_02+ 锁区。
	_check("area_01 在 Demo 开放集合", gs.is_demo_area_open("area_01"))
	_check("area_02 不在 Demo 开放集合", not gs.is_demo_area_open("area_02"))
	_check("area_05 不在 Demo 开放集合", not gs.is_demo_area_open("area_05"))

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
	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return

	await _test_region_reject_outside()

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


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


# ② main 选中集合外区域：兜底拒绝，当前区域不切换。
func _test_region_reject_outside() -> void:
	var gs: Node = root.get_node("GameState")
	var before: String = gs.current_area_id()
	_main.call("_open_region")
	await _frames(2)
	_main.call("_on_region_selected", "area_02")
	await _frames(2)
	_check("选中 area_02 后区域未切换", gs.current_area_id() == before)
	# 面板内集合外区域按钮应为禁用态（按钮嵌套在卡片容器内，递归收集）。
	var panel: Node = _main.get("_region_panel")
	var buttons: Array[Button] = []
	if panel != null:
		_collect_buttons(panel.get("_list"), buttons)
	var locked_count := 0
	var open_count := 0
	for b in buttons:
		if b.disabled:
			locked_count += 1
		else:
			open_count += 1
	_check("面板内 Demo 开放区域可前往", open_count >= 1)
	_check("面板内集合外区域已禁用", locked_count >= 1)
	_main.call("_close_region")
	await _frames(2)


func _collect_buttons(node: Node, out: Array[Button]) -> void:
	if node == null:
		return
	for child in node.get_children():
		if child is Button:
			out.append(child)
		_collect_buttons(child, out)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
