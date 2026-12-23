## 《醺》Demo 流程：章末「告知陈老栓／瞒着」二选一 flag 回归（headless）
## 口径：flag `ashou_truth_told` 三态 null=未选 / true=告知 / false=瞒着，随存档往返；
## 只写持久 flag，不改阿寿已变假人、不复活、不归来。选项面板与告别台词原文归 G-1~3。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_ashou_truth.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null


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
	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return

	_test_default_unselected()
	_test_tell_roundtrip()
	_test_hide_overwrite()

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
	return root.get_node_or_null("GameState")


func _test_default_unselected() -> void:
	_check("未选时 flag 为 null", _world.get_ashou_truth() == null)


func _test_tell_roundtrip() -> void:
	var gs := _gs()
	_world.set_ashou_truth(true)
	_check("告知后 flag=true", _world.get_ashou_truth() == true)
	# 存档序列化/反序列化往返后 flag 保留
	var data: Dictionary = gs.to_dict()
	gs.from_dict(data)
	_check("往返后告知选择保留", _world.get_ashou_truth() == true)


func _test_hide_overwrite() -> void:
	_world.set_ashou_truth(false)
	_check("瞒着后 flag=false（覆盖旧值）", _world.get_ashou_truth() == false)
	# 该 flag 不改动阿寿支线状态：不复活、不归来
	var qm := root.get_node_or_null("QuestManager")
	_check("告知/瞒着不改动 q2_side 状态", qm != null and not qm.is_active("q2_side") and not qm.is_completed("q2_side"))


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
