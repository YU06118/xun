extends SceneTree
## 酒糟池水面 shader 自检（headless）：
## 1) shader 文件存在且可加载、代码非空；
## 2) 池面节点存在，ShaderMaterial 挂载正确，shader 与资源一致；
## 3) 节点位置 / 半径 uniform 与 _pool_center / _water_radii 一致；
## 4) 层级顺序正确：静态池面 < 池面 shader < 动态环境 < 实体 < 前景；
## 5) 静态/动态层仍可正常重绘，过程中无脚本报错。
## 运行：godot --headless --path <xun> --script res://tests/test_pool_shader.gd

const SHADER_PATH := "res://assets/shaders/pool_water.gdshader"
const SCENE_PATH := "res://scenes/world/area_01.tscn"

var _passes := 0
var _fails: Array = []
var _world: Node = null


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
	# 1) shader 资源存在且可加载
	_check(ResourceLoader.exists(SHADER_PATH), "shader 文件存在：%s" % SHADER_PATH)
	var shader_res: Shader = load(SHADER_PATH) as Shader
	_check(shader_res != null, "shader 资源可加载")
	if shader_res != null:
		_check(shader_res.code != "" and shader_res.code.length() > 100, "shader 代码非空（%d 字符）" % shader_res.code.length())

	# 2) 世界场景加载
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	_check(packed != null, "area_01.tscn 可加载")
	if packed == null:
		_finish()
		return
	_world = packed.instantiate()
	root.add_child(_world)
	await _frames(4)

	# 3) 池面节点与材质
	var water: Node2D = _world.call("get_pool_water")
	_check(water != null, "存在池面 shader 节点 PoolWater")
	if water == null:
		_finish()
		return
	_check(water.name == "PoolWater", "节点名为 PoolWater（实际 %s）" % water.name)
	var mat: ShaderMaterial = water.material as ShaderMaterial
	_check(mat != null, "池面节点挂载 ShaderMaterial")
	if mat != null:
		_check(mat.shader == shader_res, "材质使用的 shader 与资源一致")

	# 4) 位置 / 半径 / 时间 uniform 与池配置一致
	var center: Vector2 = _world.get("_pool_center")
	var radii: Vector2 = _world.get("_water_radii")
	_check(water.position.distance_to(center) < 0.01, "节点位置与 _pool_center 一致（%s ≈ %s）" % [water.position, center])
	# 独立几何口径：_draw 实际用的矩形来自 get_bounds_rect()，应与池配置 _pool_radii / _pool_center 对得上，
	# 不依赖 shader uniform 回读（uniform 回读只是同步校验，两边同源天然相等）。
	var pool_radii: Vector2 = _world.get("_pool_radii")
	_check(radii.distance_to(pool_radii) < 0.01, "_water_radii 与池配置 _pool_radii 一致（%s ≈ %s）" % [radii, pool_radii])
	if water.has_method("get_bounds_rect"):
		var bounds: Rect2 = water.call("get_bounds_rect")
		_check(bounds.size.distance_to(pool_radii * 2.0) < 0.01, "池面绘制矩形尺寸 = 2×池半径（实际 %s）" % str(bounds.size))
		_check((water.position + bounds.get_center()).distance_to(center) < 0.01, "池面绘制矩形中心与 _pool_center 重合")
	else:
		_check(false, "PoolWaterCanvas 提供 get_bounds_rect()")
	if mat != null:
		var u_center: Variant = mat.get_shader_parameter("pool_center")
		var u_radii: Variant = mat.get_shader_parameter("water_radii")
		var u_time: Variant = mat.get_shader_parameter("time")
		_check(u_center is Vector2 and (u_center as Vector2).distance_to(center) < 0.01,
			"uniform pool_center 与 _pool_center 一致（同步校验，%s ≈ %s）" % [u_center, center])
		_check(u_radii is Vector2 and (u_radii as Vector2).distance_to(radii) < 0.01,
			"uniform water_radii 与 _water_radii 一致（同步校验，%s ≈ %s）" % [u_radii, radii])
		_check(u_time is float and absf(float(u_time) - float(_world.get("_anim_time"))) < 0.05,
			"uniform time 跟随世界动画时钟（t=%.3f, anim=%.3f）" % [float(u_time), float(_world.get("_anim_time"))])

	# 5) 层级顺序：LayerStatic < PoolWater < LayerDynamic < LayerEntities < LayerFront
	var children: Array = _world.get_children()
	var idx: Dictionary = {}
	for i in range(children.size()):
		idx[children[i].name] = i
	_check(idx.has("LayerStatic") and idx.has("PoolWater") and idx.has("LayerDynamic")
		and idx.has("LayerEntities") and idx.has("LayerFront"), "五个层级节点齐全")
	if idx.size() >= 5:
		_check(idx["LayerStatic"] < idx["PoolWater"], "静态层在池面 shader 之下")
		_check(idx["PoolWater"] < idx["LayerDynamic"], "池面 shader 在动态环境层之下")
		_check(idx["LayerDynamic"] < idx["LayerEntities"], "动态环境层在实体层之下")
		_check(idx["LayerEntities"] < idx["LayerFront"], "实体层在前景层之下")
		var static_node: Node2D = _world.get("_layer_static")
		var dynamic_node: Node2D = _world.get("_layer_dynamic")
		_check(static_node != null and dynamic_node != null, "静态/动态层引用有效")
		if static_node != null and dynamic_node != null:
			_check(static_node.z_index < water.z_index, "静态层 z_index 低于池面节点（%d < %d）" % [static_node.z_index, water.z_index])
			_check(water.z_index <= dynamic_node.z_index, "池面节点 z_index 不高于动态层（%d ≤ %d）" % [water.z_index, dynamic_node.z_index])

	# 6) 动态层 / 静态层重绘不崩溃，重绘后引用与时钟仍有效
	if _world.get("_layer_dynamic") != null:
		_world.get("_layer_dynamic").queue_redraw()
	if _world.get("_layer_static") != null:
		_world.get("_layer_static").queue_redraw()
	var t_before: float = float(mat.get_shader_parameter("time")) if mat != null else 0.0
	await _frames(3)
	_check(is_instance_valid(water) and water.is_inside_tree(), "重绘后池面节点仍有效")
	_check(_world.get("_layer_static") != null and _world.get("_layer_dynamic") != null
		and _world.get("_layer_entities") != null and _world.get("_layer_front") != null, "重绘后静态/动态/实体/前景层引用仍有效")
	if mat != null:
		var t_after: float = float(mat.get_shader_parameter("time"))
		_check(t_after > t_before, "重绘后世界时钟推进且池面 time uniform 仍同步（%.3f → %.3f）" % [t_before, t_after])

	# 7) 半径在 build 后变化：池面绘制矩形与 uniform 应跟着 _water_radii 更新（P2-3 回归）
	var new_radii: Vector2 = radii + Vector2(10.0, -6.0)
	_world.set("_water_radii", new_radii)
	await _frames(2)
	if water.has_method("get_bounds_rect"):
		var bounds2: Rect2 = water.call("get_bounds_rect")
		_check(bounds2.size.distance_to(new_radii * 2.0) < 0.01, "半径变化后池面绘制矩形随 _water_radii 更新（实际 %s）" % str(bounds2.size))
	if mat != null:
		var u_radii2: Variant = mat.get_shader_parameter("water_radii")
		_check(u_radii2 is Vector2 and (u_radii2 as Vector2).distance_to(new_radii) < 0.01, "半径变化后 water_radii uniform 同步更新")

	root.remove_child(_world)
	_world.queue_free()
	_finish()


func _finish() -> void:
	print("[test_pool_shader] passed=%d failed=%d" % [_passes, _fails.size()])
	if _fails.is_empty():
		print("[test_pool_shader] ALL PASS")
		quit(0)
	else:
		print("[test_pool_shader] FAILURES: ", _fails)
		quit(1)
