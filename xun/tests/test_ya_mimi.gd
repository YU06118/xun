## v1.11 雅咪彩蛋 headless 测试（实例化 main.tscn，驱动 Main 世界与 YamiSystem）
## 覆盖同步说明 6.2 验收清单：必遇一次、3% 刷新/60s 冷却/事件锁、安全点分布、首只玳瑁与花色不连续、
## 对话两项、哈喽计数/成就/26/51 护盾/上限 2/防重、无视传送与不掉进度、大便堆叠/丢弃、
## 护盾抵消直接命中、记仇概率公式与 Boss 房一次判定、斩杀无视护盾、存档往返与坏档容错。
## 运行：$G --headless --path <xun> --script res://tests/test_ya_mimi.gd

extends SceneTree

const YamiCatScript := preload("res://scripts/systems/ya_mimi_cat.gd")

var _pass: int = 0
var _fail: int = 0

var _main: Node = null
var _world: Node = null
var _gs: Node = null
var _ys: Node = null
var _player: Node = null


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

	# ---- 15. 主动跟随与主动撞人（方案 A：24 px 四足宠 + 接触 24 px 顶撞开对话）----
	_player = _world.call("get_player")
	_check("玩家节点存在（追逐测试）", _player != null)
	if _player == null:
		_finish()
		return
	var cat: Node2D = _ys.get("_cat") as Node2D
	_check("世界猫存在且 portrait_mode=false", cat != null and not bool(cat.get("portrait_mode")))
	_check("世界猫高 24 px、含尾宽 32 px、阴影 14×4", cat != null and is_equal_approx(float(cat.call("world_height_px")), 24.0) and is_equal_approx(YamiCatScript.WORLD_WIDTH_WITH_TAIL, 32.0) and YamiCatScript.SHADOW_SIZE == Vector2(14.0, 4.0))
	_check("世界猫 HD 像素 zoom=2.0 屏高 48 px（44–52）", cat != null and float(cat.call("world_screen_height", 2.0)) >= 44.0 and float(cat.call("world_screen_height", 2.0)) <= 52.0)
	_check("世界猫不加入物理碰撞层", cat != null and not (cat is CollisionObject2D) and cat.get_child_count() == 0)
	# 对话头像继续走原坐姿大头，scale 保持 1.5
	var dlg_portrait: Node2D = (_ys.get("_dialogue") as CanvasLayer).get("_portrait") as Node2D
	_check("对话头像 portrait_mode=true 且 scale=1.5", dlg_portrait != null and bool(dlg_portrait.get("portrait_mode")) and (dlg_portrait.scale - Vector2(1.5, 1.5)).length() < 0.001)

	# 追逐常量
	var cc: Dictionary = _ys.call("chase_config")
	_check("接触半径 24 px", is_equal_approx(float(cc.get("contact_radius", 0.0)), 24.0))
	_check("远/中/近速度 260/180/90", is_equal_approx(float(cc.get("speed_far", 0.0)), 260.0) and is_equal_approx(float(cc.get("speed_mid", 0.0)), 180.0) and is_equal_approx(float(cc.get("speed_near", 0.0)), 90.0))
	_check("出生缓冲 0.35s / 顶撞 0.15s / 超距 420 / 身后 36 / 冷却 3s", is_equal_approx(float(cc.get("spawn_buffer", 0.0)), 0.35) and is_equal_approx(float(cc.get("bump_duration", 0.0)), 0.15) and is_equal_approx(float(cc.get("teleport_distance", 0.0)), 420.0) and is_equal_approx(float(cc.get("teleport_behind_offset", 0.0)), 36.0) and is_equal_approx(float(cc.get("teleport_cooldown", 0.0)), 3.0))
	_check("卡住判定 1.2s / 8 px", is_equal_approx(float(cc.get("stuck_time", 0.0)), 1.2) and is_equal_approx(float(cc.get("stuck_min_move", 0.0)), 8.0))

	# 重生缓冲：0.35 秒内不追逐、不判定撞击
	_player.global_position = Vector2(500.0, 500.0)
	_ys.call("_spawn_cat", true)
	cat = _ys.get("_cat") as Node2D
	var start_pos: Vector2 = _player.global_position + Vector2(200.0, 0.0)
	cat.position = start_pos
	_ys.call("_reset_chase_state", start_pos)
	_ys.call("update_chase", _player, 0.2)
	_check("出生缓冲内不追逐（位置不变）", cat.position.distance_to(start_pos) < 0.01 and str(_ys.call("get_chase_state")) == "spawn")
	_ys.call("update_chase", _player, 0.2)
	_check("出生缓冲结束进入 CHASE", str(_ys.call("get_chase_state")) == "chase")
	# 远距 260：200 px 时 0.1s 前进 26 px，向左追人并翻转 scale.x
	_ys.call("update_chase", _player, 0.1)
	var moved_pos: Vector2 = cat.position
	_check("远距 260 px/s 靠近主角（0.1s 约 26 px）", absf((start_pos.x - moved_pos.x) - 26.0) < 0.6 and moved_pos.distance_to(_player.global_position) < 200.0)
	_check("跑动时 moving=true 且按方向翻转 scale.x<0", bool(cat.get("moving")) and (cat.get("velocity") as Vector2).x < -200.0 and int(cat.get("facing")) == -1 and cat.scale.x < 0.0)

	# 100 px 距离调用追逐更新，不触发对话
	var p100: Vector2 = _player.global_position + Vector2(100.0, 0.0)
	cat.position = p100
	_ys.call("_reset_chase_state", p100)
	_ys.call("update_chase", _player, 0.35)
	_ys.call("update_chase", _player, 0.0)
	_check("100 px 不触发对话", not _ys.is_dialogue_open() and str(_ys.call("get_chase_state")) == "chase")
	# 中距 150 px 用 180 px/s；会逐步追近
	var p150: Vector2 = _player.global_position + Vector2(150.0, 0.0)
	cat.position = p150
	_ys.call("_reset_chase_state", p150)
	_ys.call("update_chase", _player, 0.35)
	_ys.call("update_chase", _player, 0.1)
	_check("中距 180 px/s 靠近（150→132）", absf(cat.position.distance_to(_player.global_position) - 132.0) < 0.6)
	# 近距 40 px 用 90 px/s 减速靠上，停在 24 px 接触圈并进入 BUMP
	var p40: Vector2 = _player.global_position + Vector2(40.0, 0.0)
	cat.position = p40
	_ys.call("_reset_chase_state", p40)
	_ys.call("update_chase", _player, 0.35)
	_ys.call("update_chase", _player, 0.1)
	_check("近距 90 px/s 减速靠上（40→31）", absf(cat.position.distance_to(_player.global_position) - 31.0) < 0.6)
	# 24 px 内接触：先 0.15s 顶撞，再开对话；顶撞期间停步
	var p20: Vector2 = _player.global_position + Vector2(20.0, 0.0)
	cat.position = p20
	_ys.call("_reset_chase_state", p20)
	_ys.call("update_chase", _player, 0.35)
	_ys.call("update_chase", _player, 0.0)
	_check("24 px 内进入 BUMP 不立刻开对话", str(_ys.call("get_chase_state")) == "bump" and not _ys.is_dialogue_open() and is_equal_approx(float(cat.get("bump_t")), 0.0))
	var bump_pos: Vector2 = cat.position
	_ys.call("update_chase", _player, 0.1)
	_check("顶撞前摇中停步且对话仍未打开", not _ys.is_dialogue_open() and cat.position.distance_to(bump_pos) < 0.01 and float(cat.get("bump_t")) > 0.0 and float(cat.get("bump_t")) < 1.0)
	_ys.call("update_chase", _player, 0.05)
	_check("顶撞 0.15s 跑完打开对话", _ys.is_dialogue_open() and str(_ys.call("get_chase_state")) == "dialogue")
	_check("对话打开后 world_active=false 且猫停步", not bool(_world.get("_world_active")) and not bool(cat.get("moving")))
	var dlg_pos: Vector2 = cat.position
	_ys.call("update_chase", _player, 1.0)
	_check("对话打开时 update_chase 不再移动", cat.position.distance_to(dlg_pos) < 0.01)
	_ys.call("_close_dialogue")
	# 世界非激活时停止移动
	cat.position = p100
	_ys.call("_reset_chase_state", p100)
	_ys.call("update_chase", _player, 0.35)
	_world.call("set_world_active", false)
	var inactive_pos: Vector2 = cat.position
	_ys.call("update_chase", _player, 1.0)
	_check("世界非激活时猫停止移动", cat.position.distance_to(inactive_pos) < 0.01 and not bool(cat.get("moving")))
	_world.call("set_world_active", true)

	# 超过 420 px：瞬移到主角身后 36 px，冷却 3 秒
	_player.set("_facing", Vector2.RIGHT)
	var far_pos: Vector2 = _player.global_position + Vector2(500.0, 0.0)
	cat.position = far_pos
	_ys.call("_reset_chase_state", far_pos)
	_ys.call("update_chase", _player, 0.35)
	_ys.call("update_chase", _player, 0.0)
	var behind_expected: Vector2 = _player.global_position - Vector2(36.0, 0.0)
	_check("超过 420 px 瞬移到主角身后约 36 px（30–42）", cat.position.distance_to(behind_expected) < 0.6 and cat.position.distance_to(_player.global_position) >= 30.0 and cat.position.distance_to(_player.global_position) <= 42.0)
	_check("瞬移冷却 3 秒", is_equal_approx(float(_ys.get("_teleport_cooldown_timer")), 3.0))
	# 冷却中不重复瞬移：手动放远，1 秒后仍靠移动而不是瞬移
	cat.position = far_pos + Vector2(100.0, 0.0)
	_ys.call("update_chase", _player, 1.0)
	_check("瞬移冷却中不重复瞬移", cat.position.distance_to(behind_expected) > 50.0 and float(_ys.get("_teleport_cooldown_timer")) > 1.5)
	# 卡住 1.2 秒兜底瞬移
	_ys.set("_teleport_cooldown_timer", 0.0)
	var stuck_pos: Vector2 = _player.global_position + Vector2(200.0, 0.0)
	cat.position = stuck_pos
	_ys.call("_reset_chase_state", stuck_pos)
	_ys.call("update_chase", _player, 0.35)
	_ys.set("_stuck_anchor", cat.position)
	_ys.set("_stuck_timer", 1.2)
	_ys.call("update_chase", _player, 0.0)
	_check("卡住 1.2 秒后瞬移到主角身后", cat.position.distance_to(behind_expected) < 0.6)
	# 切区兜底：刷新区域与当前区域不一致时按原切区口径收起，避免跨区追人/弹对话
	_ys.call("_spawn_cat", true)
	cat = _ys.get("_cat") as Node2D
	_ys.set("_spawn_area_id", "area_other")
	_ys.call("update_chase", _player, 0.0)
	_check("切区后自动收起猫（不跨区追逐）", not cat.visible and str(_ys.call("get_chase_state")) == "despawn")
	# 清理：把猫收起，还原玩家朝向，不影响后续回归
	_ys.call("_despawn_cat")
	_player.set("_facing", Vector2.DOWN)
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
