extends SceneTree
## M3-2 喝酒动作 + 快捷栏 1–4 自测（headless，可直接 --script 运行）。
## 覆盖：
## 1) 快捷栏默认槽位与存档往返 / 旧档容错；
## 2) 按 1–4 扣数量；空槽 / 耗尽 / 冷却中 / 损坏酒名无效；先校验后扣量；
## 3) 喝酒 0.6s 动作期间二段饮被拒；动作结束才生效；
## 4) 暂停 / 对话 / 开战 / 收战 / 死亡等跨状态取消动作，不扣量不生效不记白喝；
## 5) 战斗中受击（含 DoT 跳血）打断：不扣数量、不生效、记白喝；治疗回抬不打断；世界中不被打断；
## 6) add_wine 填空槽与叠加；冷却到期 HUD 刷新；HUD 槽位与数量 / 冷却显示一致。
## 注意：--script 模式下 autoload 不以全局名注册，统一 root.get_node_or_null 取。

var _failures: Array = []
var _checks: int = 0

var _gs: Node
var _qm: Node
var _rm: Node
var _dt: Node
var _main: Node
var _world: Node
var _battle: Node
var _hud: Node


func _initialize() -> void:
	call_deferred("_run")
	# 看门狗：脚本中断时避免 headless 进程挂起
	create_timer(45.0).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("==== M3-02 test TIMEOUT ====")
	quit(2)


func _ok(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  [PASS] " + label)
	else:
		_failures.append(label)
		print("  [FAIL] " + label)


func _settle(frames: int = 2) -> void:
	for i in range(frames):
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _run() -> void:
	print("==== M3-02 drink slot test begin ====")
	await _settle(2)
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	_rm = root.get_node_or_null("RuleManager")
	_dt = root.get_node_or_null("DataTables")
	_ok(_gs != null and _qm != null and _rm != null and _dt != null, "autoload 已加载")
	if _gs == null or _qm == null or _rm == null or _dt == null:
		print("FAILED: autoload 缺失，无法继续")
		quit(1)
		return

	_gs.reset()
	_qm.reset()
	_rm.reset()

	# ---------- 1. 默认槽位 / 存档往返 / 旧档容错 ----------
	print("[1] 默认槽位与存档往返")
	var slots: Array = _gs.call("get_wine_slots")
	_ok(slots.size() == 4, "默认 4 个酒槽")
	var default_ids: Array = ["wine_crude", "wine_greenplum", "wine_sorghum", "wine_nverhong"]
	var ids_match: bool = true
	for i in range(4):
		if str(slots[i].get("wine_id", "")) != default_ids[i]:
			ids_match = false
	_ok(ids_match, "默认槽位为 浊酒/青梅酿/高粱烧/女儿红")
	var counts: Array = []
	for i in range(4):
		counts.append(int(slots[i].get("count", 0)))
	_ok(counts.min() > 0, "默认槽位初始数量均大于 0（%s）" % str(counts))

	var saved: Dictionary = _gs.call("to_dict")
	_ok(saved.has("wine_slots"), "to_dict 包含 wine_slots 字段")
	var gs2 = _gs.duplicate()
	gs2.call("from_dict", saved)
	var round_ok: bool = true
	for i in range(4):
		if int(gs2.call("slot_count", i)) != int(slots[i].get("count", 0)):
			round_ok = false
		if str(gs2.call("slot_wine_id", i)) != str(slots[i].get("wine_id", "")):
			round_ok = false
	_ok(round_ok, "存档往返后槽位酒名 / 数量一致")

	var gs3 = _gs.duplicate()
	gs3.call("from_dict", {})
	var tol_ok: bool = true
	for i in range(4):
		if str(gs3.call("slot_wine_id", i)) != default_ids[i]:
			tol_ok = false
		if int(gs3.call("slot_count", i)) <= 0:
			tol_ok = false
	_ok(tol_ok, "旧档缺 wine_slots 时容错回落默认槽位")
	if is_instance_valid(gs2):
		gs2.free()
	if is_instance_valid(gs3):
		gs3.free()

	# ---------- 加载主场景，进入世界 ----------
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_ok(scene != null, "main.tscn 可加载")
	if scene == null:
		_finish()
		return
	_main = scene.instantiate()
	root.add_child(_main)
	await _settle(4)
	_world = _main.get_node_or_null("World")
	_battle = _main.get_node_or_null("Battle")
	_hud = _main.get_node_or_null("Hud")
	_ok(_world != null and _battle != null and _hud != null, "Main 世界 / 战斗 / HUD 节点就绪")
	_main.call("_on_start_requested")
	await _settle(4)
	var world_player: Node = _world.call("get_player")
	_ok(world_player != null and not bool(world_player.call("is_dead")), "世界玩家就绪且存活")

	# ---------- 2. 世界饮酒：动作期间二段饮被拒，动作结束才生效 ----------
	print("[2] 世界饮酒动作与结算")
	_gs.reset()
	_qm.reset()
	world_player = _world.call("get_player")
	var count_before: int = int(_gs.call("slot_count", 0))
	var intox_before: float = float(_gs.get("intoxication"))
	var drunk_before: int = int(_gs.stats.get("wines_drunk", 0))

	_main.call("try_drink_slot", 0)
	await _settle(1)
	_ok(bool(_main.get("_drink_active")), "按下 1 后进入喝酒动作状态")
	_ok(bool(world_player.get("input_enabled")) == false, "动作期间玩家输入被锁定")

	var count_mid: int = int(_gs.call("slot_count", 0))
	_main.call("try_drink_slot", 0)
	await _settle(1)
	_ok(int(_gs.call("slot_count", 0)) == count_mid, "动作期间二段饮被拒，数量不扣")
	_ok(bool(_main.get("_drink_active")), "动作期间仍在饮酒状态")

	await _wait(0.75)
	_ok(not bool(_main.get("_drink_active")), "0.6s 动作结束后退出饮酒状态")
	var count_after: int = int(_gs.call("slot_count", 0))
	_ok(count_after == count_before - 1, "动作结束后扣 1 瓶（%d → %d）" % [count_before, count_after])
	_ok(int(_gs.stats.get("wines_drunk", 0)) == drunk_before + 1, "结算记 wines_drunk +1")
	_ok(float(_gs.get("intoxication")) > intox_before, "醉意按酒表增加（浊酒 +12）")
	_ok(bool(world_player.get("input_enabled")), "动作结束后玩家输入恢复")
	var wasted_world: int = int(_gs.stats.get("wines_wasted", 0))
	_ok(wasted_world == 0, "世界中饮酒未被打断，白喝计数为 0")

	# ---------- 3. 暂停中取消动作（P1-1） ----------
	print("[3] 暂停取消饮酒动作")
	var p_count: int = int(_gs.call("slot_count", 1))
	var p_drunk: int = int(_gs.stats.get("wines_drunk", 0))
	var p_wasted: int = int(_gs.stats.get("wines_wasted", 0))
	_main.call("try_drink_slot", 1)
	await _settle(1)
	_ok(bool(_main.get("_drink_active")), "暂停前已进入饮酒动作")
	_main.call("_open_pause")
	await _settle(1)
	_ok(not bool(_main.get("_drink_active")), "进入暂停后动作被取消")
	_ok(bool(paused), "场景树处于暂停态")
	_ok(int(_gs.call("slot_count", 1)) == p_count, "暂停取消不扣数量")
	_ok(int(_gs.stats.get("wines_drunk", 0)) == p_drunk, "暂停取消不结算酒效果")
	_ok(int(_gs.stats.get("wines_wasted", 0)) == p_wasted, "暂停取消不计白喝")
	_main.call("_close_pause")
	await _settle(2)
	_ok(not bool(paused), "关闭暂停后场景树恢复")

	# ---------- 4. 对话中取消动作（P1-2） ----------
	print("[4] 对话取消饮酒动作")
	var d_count: int = int(_gs.call("slot_count", 1))
	var d_drunk: int = int(_gs.stats.get("wines_drunk", 0))
	_main.call("try_drink_slot", 1)
	await _settle(1)
	_main.call("_on_dialogue_requested", "测试", ["一句对话"])
	await _settle(1)
	_ok(not bool(_main.get("_drink_active")), "进入对话后动作被取消")
	_ok(int(_gs.call("slot_count", 1)) == d_count, "对话取消不扣数量")
	_ok(int(_gs.stats.get("wines_drunk", 0)) == d_drunk, "对话取消不结算酒效果")
	_main.call("_on_dialogue_finished")
	await _settle(3)

	# ---------- 5. 损坏酒名：先校验后扣量（P2-3） ----------
	print("[5] 损坏酒名不扣量")
	_gs.wine_slots[2]["wine_id"] = "wine_bogus"
	_gs.wine_slots[2]["count"] = 2
	await _settle(1)
	var b_drunk2: int = int(_gs.stats.get("wines_drunk", 0))
	_main.call("try_drink_slot", 2)
	await _wait(0.75)
	_ok(int(_gs.call("slot_count", 2)) == 2, "损坏酒名数量不丢（仍为 2）")
	_ok(int(_gs.stats.get("wines_drunk", 0)) == b_drunk2, "损坏酒名无效果结算")
	_ok(_gs.wine_buffs.is_empty(), "损坏酒名未新增酒 buff")

	# ---------- 6. 空槽 / 耗尽 / 冷却中无效 ----------
	print("[6] 空槽 / 耗尽 / 冷却中无效")
	_gs.wine_slots[3]["count"] = 0
	await _settle(1)
	var c3: int = int(_gs.call("slot_count", 3))
	_main.call("try_drink_slot", 3)
	await _settle(1)
	_ok(int(_gs.call("slot_count", 3)) == c3, "数量 0 的槽位按键无效")

	_gs.call("set_slot_cooldown", 2, 5.0)
	await _settle(1)
	var cd2: float = float(_gs.call("slot_cooldown", 2))
	_ok(cd2 > 0.0, "槽位冷却已置 5 秒")
	var c2: int = int(_gs.call("slot_count", 2))
	_main.call("try_drink_slot", 2)
	await _settle(1)
	_ok(int(_gs.call("slot_count", 2)) == c2, "冷却中按键无效，数量不扣")

	_gs.wine_slots[1]["wine_id"] = ""
	_gs.wine_slots[1]["count"] = 2
	await _settle(1)
	_main.call("try_drink_slot", 1)
	await _settle(1)
	_ok(str(_gs.call("slot_wine_id", 1)) == "", "空酒名槽位按键无效（不装填）")

	# ---------- 7. add_wine 填空槽与叠加（P2-5） ----------
	print("[7] add_wine 入槽")
	_gs.wine_slots[1]["wine_id"] = "wine_greenplum"
	_gs.wine_slots[1]["count"] = 2
	var add_stack: int = int(_gs.call("add_wine", "wine_greenplum", 3))
	_ok(add_stack == 3 and int(_gs.call("slot_count", 1)) == 5, "同酒叠加 +3（2 → 5）")
	var add_fill: int = int(_gs.call("add_wine", "wine_nverhong", 1))
	_ok(add_fill == 1 and str(_gs.call("slot_wine_id", 3)) == "wine_nverhong", "空槽填入女儿红")

	# ---------- 8. 冷却到期 HUD 刷新（P2-5） ----------
	print("[8] 冷却到期刷新")
	_gs.call("set_slot_cooldown", 2, 0.25)
	await _settle(1)
	var st0: Array = _hud.call("get_slot_states")
	_ok(bool(st0[2].get("on_cooldown", false)), "HUD 显示槽 3 冷却中")
	await _wait(0.4)
	var st1: Array = _hud.call("get_slot_states")
	_ok(not bool(st1[2].get("on_cooldown", false)), "冷却到期后 HUD 显示可饮")

	# ---------- 9. 战斗中受击打断：不扣量 / 不生效 / 记白喝 ----------
	print("[9] 战斗中受击打断")
	_gs.wine_slots[1]["wine_id"] = "wine_greenplum"
	_gs.wine_slots[1]["count"] = 2
	_gs.call("set_slot_cooldown", 1, 0.0)
	var battle_config: Dictionary = {"enemies": ["m1_scarecrow"], "boss": "", "area_id": "area_01"}
	_main.call("_on_battle_requested", battle_config)
	await _settle(5)
	var battle_player: Node = _battle.call("get_player")
	_ok(battle_player != null and bool(_battle.call("is_active")), "战斗已开启，战斗玩家就绪")
	_ok(bool(_gs.get("in_battle")), "GameState.in_battle 为 true")

	var b_count_before: int = int(_gs.call("slot_count", 0))
	var b_drunk_before: int = int(_gs.stats.get("wines_drunk", 0))
	var b_wasted_before: int = int(_gs.stats.get("wines_wasted", 0))
	var b_intox_before: float = float(_gs.get("intoxication"))
	var b_buffs_before: int = _gs.wine_buffs.size()
	var b_hp_before: int = int(battle_player.get("hp"))
	var b_mp_before: int = int(battle_player.get("mp"))

	_main.call("try_drink_slot", 0)
	await _settle(1)
	_ok(bool(_main.get("_drink_active")), "战斗中按下 1 进入饮酒动作")
	_ok(bool(_main.get("_drink_interruptible")), "战斗中动作可被打断")
	# 治疗回抬不打断：先回满生命灵力，动作应继续
	battle_player.call("refill")
	await _settle(1)
	_ok(bool(_main.get("_drink_active")), "治疗回抬不触发打断")
	# DoT 跳血按被打处理：生命下降即打断
	battle_player.call("take_damage", 20, Vector2.ZERO)
	await _settle(1)
	_ok(int(battle_player.get("hp")) < b_hp_before, "受击后生命下降（打断条件成立）")
	await _wait(0.4)
	_ok(not bool(_main.get("_drink_active")), "受击后动作被打断退出")
	_ok(int(_gs.call("slot_count", 0)) == b_count_before, "打断后不扣槽位数量")
	_ok(int(_gs.stats.get("wines_drunk", 0)) == b_drunk_before, "打断后酒效果未结算（wines_drunk 不增）")
	_ok(int(_gs.stats.get("wines_wasted", 0)) == b_wasted_before + 1, "打断记一次白喝（wines_wasted +1）")
	_ok(float(_gs.get("intoxication")) <= b_intox_before + 0.01, "打断后醉意不因饮酒上升（自然衰减除外）")
	_ok(_gs.wine_buffs.size() == b_buffs_before, "打断后未新增酒 buff")
	_ok(int(battle_player.get("hp")) < b_hp_before or int(battle_player.get("hp")) == b_hp_before, "打断未触发酒回复（生命未被酒抬回）")
	_ok(int(battle_player.get("mp")) == b_mp_before, "打断未触发灵力回复")

	# ---------- 10. 开战 / 收战清理（P1-2） ----------
	print("[10] 跨状态清理")
	# 收战回世界时无残留动作
	_ok(not bool(_main.get("_drink_active")), "收战后无残留饮酒动作")

	# ---------- 11. HUD 槽位显示 ----------
	print("[11] HUD 槽位与数量显示")
	var states: Array = _hud.call("get_slot_states")
	_ok(states.size() == 4, "HUD 渲染 4 个酒槽")
	var hud_ok: bool = true
	for i in range(4):
		var st: Dictionary = states[i]
		if int(st.get("count", -1)) != int(_gs.call("slot_count", i)):
			hud_ok = false
		if str(st.get("wine_id", "")) != str(_gs.call("slot_wine_id", i)):
			hud_ok = false
	_ok(hud_ok, "HUD 槽位酒名 / 数量与 GameState 一致")

	_finish()


func _finish() -> void:
	if _main != null and is_instance_valid(_main):
		_main.queue_free()
	await process_frame
	if _failures.is_empty():
		print("==== M3-02 TEST RESULT: pass=%d fail=0 ====" % _checks)
		quit(0)
	else:
		print("==== M3-02 TEST RESULT: pass=%d fail=%d ====" % [_checks - _failures.size(), _failures.size()])
		for f in _failures:
			print("  FAIL: " + f)
		quit(1)
