## B 方案 M1：大世界平台数据与白盒画布测试（headless，实例化 main.tscn）
## 覆盖：area_01 平台表加载与标准化、支撑高度查询、PlatformCanvas 节点层级与数据、
## 玩家平台表注入（has_method 守卫，player.gd 尚未合入 set_platforms 时跳过并备注）、
## switch_area 重载平台并重新注入（不沿用旧区表）。
## 运行：$G --headless --path <xun> --script res://tests/test_world_platforms.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _skip: int = 0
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

	# —— 1. 平台表加载与标准化 ——
	var plats: Array = _world.get_platforms()
	_check("area_01 加载 3 个平台", plats.size() == 3)
	var layers: Array = []
	var all_valid := true
	for p in plats:
		layers.append(int(p["layer"]))
		if not (p["rect"] is Rect2) or not p.has("height"):
			all_valid = false
	layers.sort()
	_check("平台层为 1/1/2", layers == [1, 1, 2])
	_check("平台含 rect/height 字段", all_valid)

	# 0/1/2 物理高度层契约：层数必须落在 0..2，顶面高度 = 层 × 层高（56px）
	_check("高度层上限 MAX_LAYER=2", HeightRules.MAX_LAYER == 2)
	_check("层高 LAYER_HEIGHT=56", is_equal_approx(HeightRules.LAYER_HEIGHT, 56.0))
	var layer_ok := true
	var height_ok := true
	for p in plats:
		var ly: int = int(p["layer"])
		if ly < 0 or ly > HeightRules.MAX_LAYER:
			layer_ok = false
		if not is_equal_approx(float(p["height"]), ly * HeightRules.LAYER_HEIGHT):
			height_ok = false
	_check("全部平台层数 ∈ 0/1/2", layer_ok)
	_check("平台顶面高度 = 层 × 56", height_ok)

	# —— 2. 玩家注入（player.gd 尚未合入 set_platforms 时跳过并备注）——
	if _player != null and _player.has_method("set_platforms"):
		var pp: Array = _player.get("_platforms")
		_check("玩家已注入当前区域平台表（3 个）", pp != null and pp.size() == 3)
	else:
		_skip += 1
		print("SKIP 玩家 _platforms 注入：player.gd 尚未合入 set_platforms（has_method 守卫），待合入后重跑")

	# —— 2b. 真实世界玩家站上 1 层 / 2 层（生产路径：世界平台表 → 注入玩家 → resolve_vertical 落地）——
	if _player != null and _player.has_method("set_platforms"):
		_player.reset_state(Vector2(1170.0, 830.0))
		_player.notify_grounded(56.0)
		await create_timer(0.2).timeout
		_check("世界内玩家站上 1 层：支撑=56、离地=56",
			is_equal_approx(float(_player.support_height), 56.0) and is_equal_approx(float(_player.z_height), 56.0))
		# 1 层单跳上 2 层（w3 与 w2 重叠区）
		_player.reset_state(Vector2(1350.0, 800.0))
		_player.notify_grounded(56.0)
		await create_timer(0.1).timeout
		_player.try_jump()
		var landed2 := false
		for i in 120:
			await physics_frame
			if not bool(_player.is_airborne):
				landed2 = true
				break
		_check("世界内玩家 1 层单跳落上 2 层：支撑=112、离地=112",
			landed2 and is_equal_approx(float(_player.support_height), 112.0) and is_equal_approx(float(_player.z_height), 112.0))

	# —— 3. 支撑高度查询 ——
	_check("(1100,800) h=0 支撑=0", is_equal_approx(_world.get_support_height(Vector2(1100, 800), 0.0), 0.0))
	_check("(1100,800) h=56 支撑=56", is_equal_approx(_world.get_support_height(Vector2(1100, 800), 56.0), 56.0))
	_check("(1300,760) h=56 仅层1支撑=56", is_equal_approx(_world.get_support_height(Vector2(1300, 760), 56.0), 56.0))
	_check("(1300,760) h=112 支撑=112", is_equal_approx(_world.get_support_height(Vector2(1300, 760), 112.0), 112.0))
	_check("(0,0) 支撑=0", is_equal_approx(_world.get_support_height(Vector2(0.0, 0.0), 0.0), 0.0))
	_check("远处盲区支撑=0", is_equal_approx(_world.get_support_height(Vector2(-1000.0, -1000.0), 56.0), 0.0))

	# —— 4. PlatformCanvas 节点与层级 ——
	var canvas := _world.get_node_or_null("PlatformCanvas")
	_check("PlatformCanvas 节点存在", canvas != null)
	if canvas != null:
		var z: int = canvas.z_index
		_check("PlatformCanvas 层级介于静态层(-2)与实体层(2)之间", z > -2 and z < 2)
		_check("画布持有 3 个平台", canvas.get_platforms().size() == 3)
	# 白盒色块与调试交互点共用 debug_interactables 开关：默认隐藏
	_check("默认关闭平台白盒色块", bool(canvas.get("debug_draw_boxes")) == false)
	_world.set("debug_interactables", true)
	_world.call("_rebuild_interactables")
	_check("调试开关开启后平台白盒色块同步打开", bool(canvas.get("debug_draw_boxes")) == true)
	_world.set("debug_interactables", false)
	_world.call("_rebuild_interactables")
	_check("调试开关关闭后平台白盒色块同步隐藏", bool(canvas.get("debug_draw_boxes")) == false)

	# —— 5. 切区：重载平台并重新注入，不沿用旧区表 ——
	if root.has_node("GameState"):
		root.get_node("GameState").set_sealed("G1")
	var switched: bool = _world.switch_area("area_02")
	_check("切换到 area_02 成功", switched)
	_check("当前区域已切到 area_02", str(_world.get_area_id()) == "area_02")
	var after: Array = _world.get_platforms()
	_check("area_02 无 world 平台，表为空", after.is_empty())
	if _player != null and _player.has_method("set_platforms"):
		var pp2: Array = _player.get("_platforms")
		_check("玩家持有新区平台表且不沿用旧区", pp2 != null and pp2.size() == after.size())
	else:
		_skip += 1
		print("SKIP 切区后玩家平台表一致性：player.gd 尚未合入 set_platforms")

	# —— 6. 不存在区域不崩 ——
	var ghost: Array = HeightRules.load_area_platforms("area_xx_not_exist", "world")
	_check("不存在区域平台表为空且不崩", ghost.is_empty())

	_finish()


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
	print("RESULT pass=%d fail=%d skip=%d" % [_pass, _fail, _skip])
