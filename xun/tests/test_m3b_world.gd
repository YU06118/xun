## M3b 世界交互点接入测试（headless，实例化 main.tscn）
## 覆盖：行当/三件事/忌讳/残酿技/压祟句占位点接入 GhostManager；F 交互链路；
## 祟醒在世界内触发并由 player 接管走位，结束回原位。白盒占位点位置待 M5 场景落地替换。
## 口径依据：v1.3 §3.5.8 行 264–270、§3.5.9 行 274–283、§8.3.3 行 991–1002。
## 运行：$G --headless --path <xun> --script res://tests/test_m3b_world.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null
var _gm: Node = null
var _player: Node = null


func _initialize() -> void:
	_gm = root.get_node_or_null("GhostManager")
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
	# 固定性：关闭 v1.11 雅咪彩蛋刷新（_on_start_requested 会 reset 新档 flag 触发必遇猫，须在开局后再收猫）
	_main.call("_on_start_requested")
	await create_timer(0.6).timeout
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
		ys.call("_despawn_cat")

	_world = _main.get_node_or_null("World")
	if _world != null:
		_world.call("set_world_active", true)
	_check("World 节点已构建", _world != null)
	_check("GhostManager 已就绪", _gm != null)
	if _world == null or _gm == null:
		_finish()
		return
	# CH1-13：白盒调试占位点默认隐藏；本测试直接覆盖这些点，显式打开开关后重建
	_world.debug_interactables = true
	_world.call("_rebuild_interactables")
	_player = _world.get_player()
	_check("玩家节点已生成", _player != null)

	var items: Array = _world.get_interactables()
	var kinds: Array = []
	var action_count := 0
	for item in items:
		var kind := str(item.get("kind", ""))
		kinds.append(kind)
		if kind == "action":
			action_count += 1
	_check("存在领行当占位点", kinds.has("role_claim"))
	_check("存在忌讳占位点", kinds.has("taboo"))
	_check("存在残酿技占位点", kinds.has("mechanic"))
	_check("存在压祟句占位点", kinds.has("press_line"))
	_check("三件事占位点共 3 个", action_count == 3)

	# 祟醒走位目标 = 忌讳占位点
	var taboo_pos: Vector2 = _world.call("get_frenzy_target_position")
	_check("祟醒目标指向忌讳占位点", taboo_pos.distance_to(_find_pos("taboo")) < 1.0)

	# 领行当
	_near("role_claim")
	_check("F 领取行当成功", _world.interact())
	var ghost: Dictionary = _gm.get_ghost(1)
	_check("行当已领取", bool(ghost.get("role_claimed", false)))

	# 做第一件行当事
	_near("action", str(ghost.get("action_1", "")))
	_check("F 做第一件行当事", _world.interact())
	var after_action: Dictionary = _gm.get_ghost(1)
	_check("戏份 +1", int(after_action.get("scene_count", 0)) == 1)

	# 忌讳违规 → 复苏度 +1
	_near("taboo")
	_check("F 触犯忌讳", _world.interact())
	_check("忌讳后复苏度 1", _gm.get_revive() == 1)

	# 残酿技 → +1
	_near("mechanic")
	_check("F 触发残酿技", _world.interact())
	_check("残酿技后复苏度 2", _gm.get_revive() == 2)

	# 压祟句 → +1，到 3 格触发祟醒；本场标记后再用不涨格
	_near("press_line")
	var origin_before: Vector2 = _player.global_position
	_check("F 发动压祟句", _world.interact())
	_check("压祟句后复苏度 3 并触发祟醒", _gm.get_revive() == 3 and _gm.is_in_frenzy())
	_check("玩家进入失控态", str(_player.state) == "frenzy")
	_near("press_line")
	_world.interact()
	_check("失控中压祟句不再涨格", _gm.get_revive() == 3)

	# 结束失控：回原位、恢复可控、复苏清零
	_gm.tick(12.0)
	_check("满 12 秒结束失控", not _gm.is_in_frenzy())
	_check("玩家回到 idle 态", str(_player.state) == "idle")
	_check("结束后复苏度清零", _gm.get_revive() == 0)
	_check("失控结束回到原位", _player.global_position.distance_to(origin_before) <= 6.0)

	_finish()


func _find_pos(kind: String, action_id: String = "") -> Vector2:
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == kind and (action_id == "" or str(item.get("action_id", "")) == action_id):
			return item["pos"]
	return Vector2.ZERO


func _near(kind: String, action_id: String = "") -> void:
	if _player == null:
		return
	_player.global_position = _find_pos(kind, action_id) + Vector2(12.0, 12.0)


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
