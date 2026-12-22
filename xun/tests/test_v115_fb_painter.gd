## v1.15 试玩反馈大世界画面/氛围回归（FB-003/005/006/007/012/015/018/027）
## 覆盖可计算的断言：
##   - FB-018：祟醒失控态接通失魂灰屏通道（raw_frenzy / soul_loss），结束归零；四语失控提示文案齐全
##   - FB-027：醉意 100 通道强度与 shader 参数 >0
##   - FB-003/012：雾带为世界固定锚点（点位在世界边界内，不挂玩家坐标）
##   - FB-007：树冠遮挡系数随玩家位置变化（树根≈1、远处=0）
##   - FB-015：池内移动生成脚下涟漪，出池后过期清空
##   - FB-018：祟醒走位目标指向忌讳占位点
## 纯视觉观感（柔边边界、树影贴合、雾带/浮尘漂移幅度、满醉重影色差）需实机目视复核。
## 运行：$G --headless --path <xun> --script res://tests/test_v115_fb_painter.gd

extends SceneTree

const S := preload("res://scripts/world/world_scene_painter.gd")

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node = null
var _gm: Node = null
var _rm: Node = null
var _dt: Node = null


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_gm = root.get_node_or_null("GhostManager")
	_rm = root.get_node_or_null("RuleManager")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run.call_deferred()
	return false


func _run() -> void:
	_check("GameState 已就绪", _gs != null)
	_check("GhostManager 已就绪", _gm != null)
	_check("RuleManager 已就绪", _rm != null)
	_check("DataTables 已就绪", _dt != null)
	if _gs == null or _gm == null or _dt == null:
		return

	# ---- A. FB-018 / FB-027：氛围通道（独立实例化 atmosphere，避免依赖世界节点） ----
	var fx_script: Script = load("res://scripts/fx/atmosphere.gd")
	_check("atmosphere.gd 可加载", fx_script != null)
	if fx_script == null:
		return
	var fx: CanvasLayer = fx_script.new() as CanvasLayer
	root.add_child(fx)
	await process_frame
	fx.set_mode("world")
	fx.refresh_now()

	var snap: Dictionary = fx.get_state_snapshot()
	_check("初始灰屏强度为 0", float(snap.get("soul_loss", 1.0)) <= 0.001)
	_check("初始 raw_frenzy=false", bool(snap.get("raw_frenzy", true)) == false)

	# FB-027：醉意 100 → 醉意通道强度与 shader 参数都 >0
	_gs.intox = 100.0
	fx.refresh_now()
	snap = fx.get_state_snapshot()
	_check("醉意 100 通道强度 >0.5", float(snap.get("intox", 0.0)) > 0.5)
	var mat: ShaderMaterial = fx.get("_material") as ShaderMaterial
	if mat != null:
		_check("shader intox_strength >0.5", float(mat.get_shader_parameter("intox_strength")) > 0.5)

	# FB-018：祟醒失控 → 灰屏通道接通；结束 → 归零
	_gm.reset()
	_gm.start_frenzy(1)
	fx.refresh_now()
	snap = fx.get_state_snapshot()
	_check("祟醒 raw_frenzy=true", bool(snap.get("raw_frenzy", false)) == true)
	_check("祟醒灰屏强度 >0.5", float(snap.get("soul_loss", 0.0)) > 0.5)
	_gm.tick(12.0)
	fx.refresh_now()
	snap = fx.get_state_snapshot()
	_check("祟醒结束灰屏归零", float(snap.get("soul_loss", 1.0)) <= 0.001 and bool(snap.get("raw_frenzy", true)) == false)
	fx.queue_free()

	# ---- B. FB-018：失控提示文案四语齐全 ----
	var locales := ["zh_CN", "zh_TW", "en_US", "ja_JP"]
	for loc in locales:
		var rows: Array = _dt.get_table(loc)
		var text := ""
		for row in rows:
			if str(row.get("key", "")) == "ghost.frenzy_warning":
				text = str(row.get("text", ""))
		_check("ghost.frenzy_warning %s 非空" % loc, text.strip_edges() != "")

	# ---- C. 世界场景：雾带锚点 / 树冠遮挡系数 / 踩踏涟漪 / 走位目标 ----
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check("main.tscn 可加载", packed != null)
	if packed == null:
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	await create_timer(0.6).timeout
	# 关闭 v1.11 雅咪彩蛋随机刷新（同 test_m3b_world）
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
		_gs.call("ya_mimi_node")["ya_mimi_start_met"] = true
	main.call("_on_start_requested")
	await create_timer(0.6).timeout

	var world: Node = main.get_node_or_null("World")
	_check("World 节点已构建", world != null)
	if world == null:
		return
	# CH1-13：白盒调试占位点默认隐藏；本测试覆盖忌讳点，显式打开开关后重建
	world.debug_interactables = true
	world.call("_rebuild_interactables")

	# FB-003：雾带为世界固定锚点，点位落在世界边界内，不挂玩家坐标
	var bands: Array = world.get("_mist_bands")
	_check("雾带共 4 条", bands.size() == 4)
	for band in bands:
		var bp: Vector2 = band["pos"]
		_check("雾带锚点在世界边界内", bp.x > 0.0 and bp.x < float(world.world_width) and bp.y > 0.0 and bp.y < float(world.world_height))

	# FB-007：树冠遮挡系数按玩家位置渐变
	var foot: Vector2 = world.get("_tree_pos")
	_check("树根处遮挡系数≈1", S._tree_canopy_occlusion(foot, foot) > 0.99)
	_check("远处遮挡系数为 0", S._tree_canopy_occlusion(foot, foot + Vector2(400.0, 0.0)) == 0.0)
	_check("树下附近遮挡 >0.3", S._tree_canopy_occlusion(foot, foot + Vector2(40.0, 10.0)) > 0.3)

	# FB-015：池内移动生成脚下涟漪，出池后过期清空
	var player: Node2D = world.get_player()
	_check("玩家节点已生成", player != null)
	if player != null:
		player.global_position = world.get("_pool_center")
		player.set("velocity", Vector2(30.0, 0.0))
		world.call("_update_foot_ripples", 0.016)
		_check("池内移动生成脚下涟漪", world.get_foot_ripples().size() >= 1)
		player.global_position = Vector2(100.0, 100.0)
		world.call("_update_foot_ripples", 2.0)
		_check("出池后涟漪过期清空", world.get_foot_ripples().is_empty())

	# FB-018：走位目标指向忌讳占位点
	var taboo_pos := Vector2.ZERO
	for item in world.get_interactables():
		if str(item.get("kind", "")) == "taboo":
			taboo_pos = item["pos"]
	var target: Vector2 = world.call("get_frenzy_target_position")
	_check("祟醒走位目标=忌讳占位点", taboo_pos.distance_to(target) < 1.0)

	main.queue_free()
	_finish()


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
