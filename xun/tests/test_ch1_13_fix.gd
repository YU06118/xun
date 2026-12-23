## 《醺》第一章审查清单 CH1-13 回归测试（headless）
## 覆盖：debug_interactables 开关默认关闭（白盒调试点不注册、boss_seal 封印入口仍注册）；
## 开关打开后调试点注册且坐标对齐祠堂前广场 / 酒糟池沿；封印点绑定祠堂地标、不压碰撞体、
## 不再使用 world_width-320 硬编码；不误注册旧 kind=="seal" 点；关闭后调试点重新隐藏且封印保留。
## 运行：$G --headless --path <xun> --script res://tests/test_ch1_13_fix.gd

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

	await _test_default_hidden()
	await _test_debug_toggle_and_anchor()
	await _test_seal_bound_to_hall()
	await _test_toggle_back()

	_main.queue_free()
	await process_frame
	await process_frame
	_finish()


func _items() -> Array:
	return _world.get_interactables()


func _find(kind: String) -> Dictionary:
	for item in _items():
		if str(item.get("kind", "")) == kind:
			return item
	return {}


func _find_boss_seal() -> Dictionary:
	for item in _items():
		if str(item.get("kind", "")) in ["boss_seal", "boss_seal_sealed"]:
			return item
	return {}


func _find_minigame(kind: String) -> Dictionary:
	for item in _items():
		if str(item.get("kind", "")) == "minigame" and str(item.get("mg_kind", "")) == kind:
			return item
	return {}


# ————————————————————————————— 默认开关关闭 —————————————————————————————

func _test_default_hidden() -> void:
	_check("CH1-13 debug_interactables 默认关闭", bool(_world.get("debug_interactables")) == false)
	# 祠堂三件事 action 已是默认可视交互点；剩余调试点（行当/忌讳/残酿技/压祟句）仍默认隐藏
	var debug_kinds := ["role_claim", "taboo", "mechanic", "press_line"]
	for k in debug_kinds:
		_check("CH1-13 默认不注册白盒调试点 %s" % k, _find(k).is_empty())
	var action_count := 0
	for item in _items():
		if str(item.get("kind", "")) == "action":
			action_count += 1
	_check("CH1-13 祠堂三件事 action 默认注册（3 个）", action_count == 3)
	var seal := _find_boss_seal()
	_check("CH1-13 默认 boss_seal 封印入口仍注册", not seal.is_empty())
	_check("CH1-13 未误注册旧 kind==\"seal\" 点", _find("seal").is_empty())
	# 副玩法属正式入口，默认保留
	for mg in ["fishing", "farming", "dice"]:
		_check("CH1-13 副玩法入口 %s 保留" % mg, not _find_minigame(mg).is_empty())


# ————————————————————————————— 开关打开 + 地标对齐 —————————————————————————————

func _test_debug_toggle_and_anchor() -> void:
	_world.set("debug_interactables", true)
	_world.call("_rebuild_interactables")

	var role := _find("role_claim")
	var taboo := _find("taboo")
	var mechanic := _find("mechanic")
	var press := _find("press_line")
	_check("CH1-13 开关打开后 role_claim 注册", not role.is_empty())
	_check("CH1-13 开关打开后 taboo 注册", not taboo.is_empty())
	_check("CH1-13 开关打开后 mechanic 注册", not mechanic.is_empty())
	_check("CH1-13 开关打开后 press_line 注册", not press.is_empty())
	var action_count := 0
	for item in _items():
		if str(item.get("kind", "")) == "action":
			action_count += 1
	_check("CH1-13 三件事占位点共 3 个", action_count == 3)

	var hall: Vector2 = _world.get("_hall_pos")
	var pool: Vector2 = _world.get("_pool_center")
	# 祠堂前广场附近：领行当 / 三件事 / 忌讳
	var plaza_points: Array = [role, taboo]
	for item in _items():
		if str(item.get("kind", "")) == "action":
			plaza_points.append(item)
	for entry in plaza_points:
		if entry.is_empty():
			continue
		_check("CH1-13 调试点对齐祠堂前广场（%s）" % str(entry.get("kind", "")),
			(entry["pos"] as Vector2).distance_to(hall) <= 220.0)
	# 酒糟池沿：残酿技 / 压祟句
	for entry in [mechanic, press]:
		if entry.is_empty():
			continue
		_check("CH1-13 调试点对齐酒糟池沿（%s）" % str(entry.get("kind", "")),
			(entry["pos"] as Vector2).distance_to(pool) <= 220.0)


# ————————————————————————————— 封印点绑定祠堂地标 —————————————————————————————

func _test_seal_bound_to_hall() -> void:
	var seal := _find_boss_seal()
	_check("CH1-13 boss_seal 入口存在", not seal.is_empty())
	if seal.is_empty():
		return
	var pos: Vector2 = seal["pos"]
	var hall: Vector2 = _world.get("_hall_pos")
	_check("CH1-13 封印点绑定祠堂地标（距离合理）", pos.distance_to(hall) <= 160.0)
	var old_generic := Vector2(_world.world_width - 320.0, 460.0)
	_check("CH1-13 封印点不再使用 world_width-320 硬编码", not pos.is_equal_approx(old_generic))
	# 祠堂碰撞体：rect x[hall.x-190, hall.x+190]，y[hall.y-200, hall.y]（hall_h=200）
	var in_x := pos.x >= hall.x - 190.0 and pos.x <= hall.x + 190.0
	var in_y := pos.y >= hall.y - 200.0 and pos.y <= hall.y
	_check("CH1-13 封印点不在祠堂碰撞体内", not (in_x and in_y))


# ————————————————————————————— 开关关闭后复原 —————————————————————————————

func _test_toggle_back() -> void:
	_world.set("debug_interactables", false)
	_world.call("_rebuild_interactables")
	for k in ["role_claim", "taboo", "mechanic", "press_line"]:
		_check("CH1-13 关闭后白盒调试点 %s 重新隐藏" % k, _find(k).is_empty())
	var action_count2 := 0
	for item in _items():
		if str(item.get("kind", "")) == "action":
			action_count2 += 1
	_check("CH1-13 关闭后祠堂三件事 action 仍保留（3 个）", action_count2 == 3)
	var seal := _find_boss_seal()
	_check("CH1-13 关闭后封印入口仍保留", not seal.is_empty())
	_check("CH1-13 关闭后仍无旧 seal 点", _find("seal").is_empty())


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)
