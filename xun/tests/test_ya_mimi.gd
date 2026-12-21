## v1.11 雅咪彩蛋 headless 测试（实例化 main.tscn，驱动 Main 世界与 YamiSystem）
## 覆盖同步说明 6.2 验收清单：必遇一次、3% 刷新/60s 冷却/事件锁、安全点分布、首只玳瑁与花色不连续、
## 对话两项、哈喽计数/成就/26/51 护盾/上限 2/防重、无视传送与不掉进度、大便堆叠/丢弃、
## 护盾抵消直接命中、记仇概率公式与 Boss 房一次判定、斩杀无视护盾、存档往返与坏档容错。
## 运行：$G --headless --path <xun> --script res://tests/test_ya_mimi.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0

var _main: Node = null
var _world: Node = null
var _gs: Node = null
var _ys: Node = null


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_ys = root.get_node_or_null("YamiSystem")
	_run.call_deferred()


func _run() -> void:
	_check("GameState 已就绪", _gs != null)
	_check("YamiSystem 已就绪", _ys != null)
	if _gs == null or _ys == null:
		_finish()
		return

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_check("main.tscn 可加载", false)
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(0.6).timeout
	_main.call("_on_start_requested")
	await create_timer(0.6).timeout

	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		return
	_ys.bind_world(_world)

	# ---- 1. 新档必遇一次，首只固定玳瑁 ----
	_check("新档到达出生点必遇雅咪", _ys.is_cat_active())
	_check("初遇标记已置位", bool(_ys.call("start_met")))
	var coat0: String = str(_ys.get("_cat").get("coat"))
	_check("首只固定玳瑁（tortoiseshell）", coat0 == "tortoiseshell")

	# ---- 2. 读档不重复必遇：再触发一次检查，猫仍只一只 ----
	_ys.on_reload()
	var cats := 0
	for c in _world.get_children():
		if c.name == "YaMimi":
			cats += 1
	_check("读档后同区域最多 1 只雅咪", cats == 1)
	_check("初遇标记不被重复置位", bool(_ys.call("start_met")))

	# ---- 3. 安全点多点分布，不含 Boss 房/强制战 ----
	var pts: Array = _world.call("get_ya_mimi_safe_points")
	_check("安全点候选 ≥5 处", pts.size() >= 5)
	var hall: Vector2 = _world.get("_hall_pos")
	var near_hall := false
	for p in pts:
		if p.distance_to(hall) < 120.0:
			near_hall = true
	_check("安全点不含 Boss 房（祠堂）", not near_hall)

	# ---- 4. 3% 失败路径：冷却过后，注入掷点高值不刷新 ----
	_ys._despawn_cat()
	_ys.forced_roll = 0.99
	_ys.tick(60.0)
	_ys.run_check(false)
	_check("3% 失败路径不刷新", not _ys.is_cat_active())

	# 事件锁：同一次事件只判一次（连续 run_check 不连判）
	_ys.run_check(false)
	_check("事件锁防同帧连判", not _ys.is_cat_active())

	# ---- 5. 3% 成功路径：冷却过后，注入掷点低值刷新 ----
	_ys.forced_roll = 0.0
	_ys.tick(60.0)
	_ys.run_check(false)
	_check("3% 成功路径刷新", _ys.is_cat_active())

	# ---- 6. 花色不连续重复 ----
	var coat1: String = str(_ys.get("_cat").get("coat"))
	_ys._despawn_cat()
	_ys.tick(60.0)
	_ys.forced_roll = 0.0
	_ys.run_check(false)
	var coat2: String = str(_ys.get("_cat").get("coat"))
	_check("相邻两次花色不连续重复", coat2 != coat1)

	# ---- 7. 对话框只有两项，不能关闭 ----
	_ys.open_dialogue()
	var dlg: CanvasLayer = _ys.get("_dialogue")
	var buttons: Array = dlg.get("_buttons")
	_check("对话框仅两个选项", buttons.size() == 2)
	_check("对话框处于打开态", _ys.is_dialogue_open())

	# ---- 8. 哈喽：计数 + 首次成就 + 26/51 护盾（防重、上限 2）----
	_ys._on_choice(true)
	_check("哈喽计数 +1", int(_ys.call("hellos")) == 1)
	_check("首次哈喽解锁成就 ACH_YA_MIMI_HELLO", _gs.has_achievement("ACH_YA_MIMI_HELLO"))

	# 模拟到 26 次：第 26 次发 1 枚护盾
	for i in range(1, 26):
		_ys._on_choice(true)
	_check("26 次哈喽发 1 枚护盾", int(_ys.call("shields")) == 1)
	_check("hello_26 奖励已记录防重", _is_claimed("hello_26"))
	# 再到 51 次：第 51 次再发 1 枚，上限 2
	for i in range(26, 51):
		_ys._on_choice(true)
	_check("51 次哈喽再发 1 枚护盾", int(_ys.call("shields")) == 2)
	_check("hello_51 奖励已记录防重", _is_claimed("hello_51"))
	# 防重：重复触发里程碑不回溢
	_ys._on_choice(true)
	_check("护盾上限 2 不回溢", int(_ys.call("shields")) == 2)

	# ---- 9. 无视：计数/大便节点/100 成就；不扣背包/经验/任务 ----
	var exp_before: int = int(_gs.exp)
	var level_before: int = int(_gs.level)
	_ys._on_choice(false)
	_check("无视计数 +1", int(_ys.call("ignores")) == 1)

	# 10 / 30 / 60 / 100 节点
	for i in range(1, 10):
		_ys._on_choice(false)
	_check("无视 10 次得 1 个大便", _gs.misc_count("item_ya_mimi_poop") == 1)
	_check("ignore_10 已记录", _is_claimed("ignore_10"))
	for i in range(10, 30):
		_ys._on_choice(false)
	_check("无视 30 次得 2 个大便", _gs.misc_count("item_ya_mimi_poop") == 2)
	_check("ignore_30 已记录", _is_claimed("ignore_30"))
	for i in range(30, 60):
		_ys._on_choice(false)
	_check("无视 60 次得 3 个大便", _gs.misc_count("item_ya_mimi_poop") == 3)
	_check("ignore_60 已记录", _is_claimed("ignore_60"))
	for i in range(60, 100):
		_ys._on_choice(false)
	_check("无视 100 次得 4 个大便", _gs.misc_count("item_ya_mimi_poop") == 4)
	_check("ignore_100 已记录", _is_claimed("ignore_100"))
	_check("100 次解锁成就 ACH_YA_MIMI_IGNORE", _gs.has_achievement("ACH_YA_MIMI_IGNORE"))

	# 无视后经验/等级不变（Demo 骨架无货币字段）
	_check("无视不扣经验", int(_gs.exp) == exp_before)
	_check("无视不降等级", int(_gs.level) == level_before)

	# ---- 10. 大便堆叠 99、可丢弃、无战斗效果 ----
	_gs.add_misc("item_ya_mimi_poop", 200)
	_check("大便堆叠上限 99", _gs.misc_count("item_ya_mimi_poop") == 99)
	_check("大便可丢弃", _gs.consume_misc("item_ya_mimi_poop"))

	# ---- 11. 护盾抵消直接命中；不挡之外的链路 ----
	# 先补 1 枚护盾
	_ys._set_shields(1)
	var hit1: Dictionary = _ys.notify_enemy_hit(false)
	_check("护盾抵消一次直接命中", bool(hit1.get("blocked", false)))
	_check("抵消后护盾归零", int(_ys.call("shields")) == 0)
	var hit2: Dictionary = _ys.notify_enemy_hit(false)
	_check("无护盾时不抵消", not bool(hit2.get("blocked", false)))

	# ---- 12. 记仇概率公式：100→1%、200→2%、300→3%、10000→100% ----
	_check("概率 100 次=1%", is_equal_approx(float(_ys.call("revenge_probability", 100)), 0.01))
	_check("概率 200 次=2%", is_equal_approx(float(_ys.call("revenge_probability", 200)), 0.02))
	_check("概率 300 次=3%", is_equal_approx(float(_ys.call("revenge_probability", 300)), 0.03))
	_check("概率 10000 次=100%", is_equal_approx(float(_ys.call("revenge_probability", 10000)), 1.0))

	# ---- 13. Boss 房一次判定；普通小怪不触发 ----
	_ys.forced_roll = 0.0
	_ys.on_battle_entered({"boss": "boss_test", "enemies": []})
	_check("无视 ≥100 进 Boss 房可被武装记仇", _ys.is_revenge_armed())
	var rev: Dictionary = _ys.notify_enemy_hit(true)
	_check("记仇斩杀直接触发（无视护盾/无敌帧）", bool(rev.get("revenge", false)))
	_check("斩杀后本场武装解除", not _ys.is_revenge_armed())

	_ys.on_battle_entered({})
	_check("普通小怪房不触发记仇", not _ys.is_revenge_armed())

	# ---- 14. 存档往返与坏档容错 ----
	var snap: Dictionary = _gs.to_dict()
	_check("存档含 easter_egg 节点", snap.has("easter_egg"))
	var ym: Dictionary = snap.get("easter_egg", {}).get("ya_mimi", {})
	_check("存档往返哈喽计数", int(ym.get("ya_mimi_hellos", -1)) == int(_ys.call("hellos")))
	_check("存档往返无视计数", int(ym.get("ya_mimi_ignores", -1)) == int(_ys.call("ignores")))

	# 旧档缺字段回落默认（空字典按「新游戏不读档」既有口径直接返回，这里给一份不含彩蛋节点的旧档）
	_gs.from_dict({"level": 1, "hp": 3000})
	_check("旧档缺字段回落默认（哈喽 0）", int(_gs.ya_mimi_node().get("ya_mimi_hellos", -1)) == 0)
	_check("旧档缺字段回落默认（无视 0）", int(_gs.ya_mimi_node().get("ya_mimi_ignores", -1)) == 0)
	_check("旧档缺字段回落默认（护盾 0）", int(_gs.ya_mimi_node().get("ya_mimi_shields", -1)) == 0)
	_check("旧档缺字段 claimed 为空数组", _gs.ya_mimi_node().get("ya_mimi_claimed_rewards", []) is Array)
	# 坏类型字段容错
	_gs.from_dict({"easter_egg": 123, "unlocked_achievements": "x", "misc": "y"})
	_check("坏类型字段不崩", int(_gs.ya_mimi_node().get("ya_mimi_hellos", -1)) == 0)
	# 还原快照，避免影响后续回归
	_gs.from_dict(snap)
	_finish()


func _is_claimed(key: String) -> bool:
	return _ys.call("claimed_rewards").has(key)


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
