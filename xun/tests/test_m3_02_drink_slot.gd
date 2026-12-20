extends SceneTree
## M3-2 喝酒动作 + 快捷栏 1–4 自测（headless，可直接 --script 运行）。
## 覆盖：
## 1) 快捷栏默认槽位与存档往返 / 旧档容错；
## 2) 按 1–4 扣数量与冷却；空槽 / 耗尽 / 冷却中无效；
## 3) 喝酒 0.6s 动作期间二段饮被拒；动作结束才生效；
## 4) 战斗中受击打断：不扣数量、不生效、记白喝；世界中不被打断；
## 5) HUD 槽位与数量 / 冷却显示状态。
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

	# 存档往返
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

	# 旧档容错：缺 wine_slots 字段 → 回落默认槽位
	var gs3 = _gs.duplicate()
	gs3.call("from_dict", {})
	var tol_ok: bool = true
	for i in range(4):
		if str(gs3.call("slot_wine_id", i)) != default_ids[i]:
			tol_ok = false
		if int(gs3.call("slot_count", i)) <= 0:
			tol_ok = false
	_ok(tol_ok, "旧档缺 wine_slots 时容错回落默认槽位")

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
	# 重置后重新取玩家（reset 不换节点，保险起见）
	world_player = _world.call("get_player")
	var count_before: int = int(_gs.call("slot_count", 0))
	var intox_before: float = float(_gs.get("intoxication"))
	var drunk_before: int = int(_gs.stats.get("wines_drunk", 0))

	_main.call("try_drink_slot", 0)
	await _settle(1)
	_ok(bool(_main.get("_drink_active")), "按下 1 后进入喝酒动作状态")
	_ok(bool(world_player.get("input_enabled")) == false, "动作期间玩家输入被锁定")

	# 二段饮：动作期间再次按键，必须被拒
	var count_mid: int = int(_gs.call("slot_count", 0))
	_main.call("try_drink_slot", 0)
	await _settle(1)
	_ok(int(_gs.call("slot_count", 0)) == count_mid, "动作期间二段饮被拒，数量不扣")
	_ok(bool(_main.get("_drink_active")), "动作期间仍在饮酒状态")

	# 推进超过 0.6 秒动作时长
	await _wait(0.75)
	_ok(not bool(_main.get("_drink_active")), "0.6s 动作结束后退出饮酒状态")
	var count_after: int = int(_gs.call("slot_count", 0))
	_ok(count_after == count_before - 1, "动作结束后扣 1 瓶（%d → %d）" % [count_before, count_after])
	_ok(int(_gs.stats.get("wines_drunk", 0)) == drunk_before + 1, "结算记 wines_drunk +1")
	_ok(float(_gs.get("intoxication")) > intox_before, "醉意按酒表增加（浊酒 +12）")
	_ok(bool(world_player.get("input_enabled")), "动作结束后玩家输入恢复")

	# 世界中不被打断：白喝计数保持 0
	var wasted_world: int = int(_gs.stats.get("wines_wasted", 0))
	_ok(wasted_world == 0, "世界中饮酒未被打断，白喝计数为 0")

	# ---------- 3. 空槽 / 耗尽 / 冷却中无效 ----------
	print("[3] 空槽 / 耗尽 / 冷却中无效")
	# 槽 3 耗尽
	_gs.wine_slots[3]["count"] = 0
	await _settle(1)
	var c3: int = int(_gs.call("slot_count", 3))
	_main.call("try_drink_slot", 3)
	await _settle(1)
	_ok(int(_gs.call("slot_count", 3)) == c3, "数量 0 的槽位按键无效")

	# 槽 2 进入冷却
	_gs.call("set_slot_cooldown", 2, 5.0)
	await _settle(1)
	var cd2: float = float(_gs.call("slot_cooldown", 2))
	_ok(cd2 > 0.0, "槽位冷却已置 5 秒")
	var c2: int = int(_gs.call("slot_count", 2))
	_main.call("try_drink_slot", 2)
	await _settle(1)
	_ok(int(_gs.call("slot_count", 2)) == c2, "冷却中按键无效，数量不扣")

	# 空酒名槽位
	_gs.wine_slots[1]["wine_id"] = ""
	_gs.wine_slots[1]["count"] = 2
	await _settle(1)
	_main.call("try_drink_slot", 1)
	await _settle(1)
	_ok(str(_gs.call("slot_wine_id", 1)) == "", "空酒名槽位按键无效（不装填）")

	# ---------- 4. 战斗中受击打断：不扣数量 / 不生效 / 记白喝 ----------
	print("[4] 战斗中受击打断")
	_gs.wine_slots[1]["wine_id"] = "wine_greenplum"
	_gs.wine_slots[1]["count"] = 2
	_gs.call("set_slot_cooldown", 1, 0.0)
	# 开一场战斗
	var battle_config: Dictionary = {"enemies": ["m1_scarecrow"], "boss": "", "area_id": "area_01"}
	_main.call("_on_battle_requested", battle_config)
	await _settle(5)
	var battle_player: Node = _battle.call("get_player")
	_ok(battle_player != null and bool(_battle.call("is_active")), "战斗已开启，战斗玩家就绪")
	_ok(bool(_gs.get("in_battle")), "GameState.in_battle 为 true")

	var b_count_before: int = int(_gs.call("slot_count", 0))
	var b_drunk_before: int = int(_gs.stats.get("wines_drunk", 0))
	var b_wasted_before: int = int(_gs.stats.get("wines_wasted", 0))
	var b_hp_before: int = int(battle_player.get("hp"))

	_main.call("try_drink_slot", 0)
	await _settle(1)
	_ok(bool(_main.get("_drink_active")), "战斗中按下 1 进入饮酒动作")
	_ok(bool(_main.get("_drink_interruptible")), "战斗中动作可被打断")

	# 动作中途受击
	battle_player.call("take_damage", 20, Vector2.ZERO)
	await _settle(1)
	_ok(int(battle_player.get("hp")) < b_hp_before, "受击后生命下降（打断条件成立）")
	await _wait(0.4)
	_ok(not bool(_main.get("_drink_active")), "受击后动作被打断退出")
	_ok(int(_gs.call("slot_count", 0)) == b_count_before, "打断后不扣槽位数量")
	_ok(int(_gs.stats.get("wines_drunk", 0)) == b_drunk_before, "打断后酒效果未结算（wines_drunk 不增）")
	_ok(int(_gs.stats.get("wines_wasted", 0)) == b_wasted_before + 1, "打断记一次白喝（wines_wasted +1）")

	# ---------- 5. HUD 槽位显示 ----------
	print("[5] HUD 槽位与数量显示")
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
	var cd_state: bool = bool(states[2].get("on_cooldown", false))
	var cd_gs: bool = float(_gs.call("slot_cooldown", 2)) > 0.0
	_ok(cd_state == cd_gs, "HUD 冷却状态与 GameState 一致")

	_finish()


func _wait(seconds: float) -> void:
	var t := create_timer(seconds)
	await t.timeout


func _finish() -> void:
	if _failures.is_empty():
		print("==== M3-02 TEST RESULT: pass=%d fail=0 ====" % _checks)
		quit(0)
	else:
		print("==== M3-02 TEST RESULT: pass=%d fail=%d ====" % [_checks - _failures.size(), _failures.size()])
		for f in _failures:
			print("  FAIL: " + f)
		quit(1)
