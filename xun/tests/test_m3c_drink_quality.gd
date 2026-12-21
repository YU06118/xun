## M3c 饮酒品质透传测试（headless，加载真实 main.tscn）
## 覆盖两条饮酒路径：世界酒池 _on_drink_wine_requested / 快捷栏 try_drink_slot→_settle_slot_drink。
## 核对：上品优先消耗、回执 premium=true 且效果值 ×1.10；普通回执 premium=false、效果值不乘。
## 运行：$G --headless --path <xun> --script res://tests/test_m3c_drink_quality.gd

extends SceneTree

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false

var _main: Node
var _world: Node
var _gs: Node

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	if _done:
		return false
	_frame += 1
	_stage_frame += 1
	_step()
	return false


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _step() -> void:
	match _stage:
		"boot":
			if _stage_frame >= 25:
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame == 1:
				_world = _main.get_node_or_null("World")
				_gs = root.get_node_or_null("GameState")
				# 备一坛上品浊酒（起始库存 zhuojiu=3，无上品）
				_gs.add_wine_premium("zhuojiu", 1)
			if _stage_frame >= 10:
				_next("pool_premium")
		# 世界酒池：喝上品浊酒
		"pool_premium":
			if _stage_frame == 1:
				_main.call("_on_drink_wine_requested", "zhuojiu")
			if _stage_frame >= 6:
				var res: Dictionary = _main.get("_last_drink_result")
				_check("酒池上品优先消耗", int(_gs.wine_premium.get("zhuojiu", 0)) == 0)
				_check("酒池库存扣 1（剩 2 普通）", int(_gs.wines.get("zhuojiu", 0)) == 2)
				_check("酒池回执标记上品", bool(res.get("premium", false)))
				_check("酒池上品效果值 ×1.10≈0.275", absf(float(res.get("value", 0.0)) - 0.275) < 1e-6)
				_next("slot_common")
		# 快捷栏：槽 0 浊酒，喝一坛普通
		"slot_common":
			if _stage_frame == 1:
				_main.call("try_drink_slot", 0)
			# 动作 0.6s，等待 _finish_drink 结算
			if _stage_frame >= 42:
				var res: Dictionary = _main.get("_last_drink_result")
				_check("快捷栏库存扣 1（剩 1 普通）", int(_gs.wines.get("zhuojiu", 0)) == 1)
				_check("快捷栏回执标记普通", not bool(res.get("premium", false)))
				_check("快捷栏普通效果值不乘≈0.25", absf(float(res.get("value", 0.0)) - 0.25) < 1e-6)
				_done = true
				_finish()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
