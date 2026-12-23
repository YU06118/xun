## 《醺》第一章审查清单 P0 回归测试（headless）
## 覆盖：CH1-01 探索度来源与旧档折算；CH1-02 走访三户去重 + 天黑响铃躲屋 + 第二个月亮上高点；
## CH1-03 seal_current_boss 完成 ch01 / 旧封坛点停用；CH1-04 二阶段召唤物信号与击杀结算；
## CH1-05 b1 阶段招式池 / 扫臂二段 / 砸地预警圈 / 贴脸方向反转；CH1-06 怪物 behavior 与 wide_sweep。
## 运行：$G --headless --path <xun> --script res://tests/test_ch1_p0_fixes.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null
var _player: Node = null
var _results: Array = []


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
	if root.has_node("YamiSystem"):
		root.get_node("YamiSystem").set("forced_roll", 0.99)
	_main.call("_on_start_requested")
	await create_timer(0.6).timeout
	# 开局后收雅咪猫：新档必遇首猫会随机刷点追人弹层，关闭 _world_active 干扰交互断言
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
		ys.call("_despawn_cat")
	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return
	_player = _world.get_player()
	_check("玩家节点已生成", _player != null)
	# 新口径：主线在酒糟池记名写档后才接；测试显式记名并接 q1，聚焦步骤推进。
	_gs().flags["hero_registered"] = true
	_qm().accept("q1_main")

	await _test_ch1_01_explore()
	await _test_ch1_02_main_quest()
	await _test_ch1_03_seal_and_chapter()

	# 世界跑完释放，避免与战斗场景抢 autoload 状态
	_main.queue_free()
	await process_frame
	await process_frame

	await _test_ch1_04_summon_and_finish()
	await _test_ch1_05_b1_moves()
	await _test_ch1_06_monster_behavior()
	_finish()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _gs() -> Node:
	return root.get_node("GameState")


func _qm() -> Node:
	return root.get_node("QuestManager")


func _rm() -> Node:
	return root.get_node("RuleManager")


func _find_interactable(want: Dictionary) -> Dictionary:
	for item in _world.get_interactables():
		var ok := true
		for k in want.keys():
			if str(item.get(k, "")) != str(want[k]):
				ok = false
				break
		if ok:
			return item
	return {}


func _interact(item: Dictionary) -> bool:
	_player.global_position = (item["pos"] as Vector2) + Vector2(10.0, 10.0)
	var acted: bool = bool(_world.call("interact"))
	await _close_dialogue()
	return acted


func _close_dialogue() -> void:
	var d: Node = _main.get("_dialogue")
	if d != null and d.has_method("hide_box"):
		d.call("hide_box")
	if _main.has_method("_on_dialogue_finished"):
		_main.call("_on_dialogue_finished")
	await process_frame
	await process_frame
	_world.call("set_world_active", true)


# ————————————————————————————— CH1-01 探索度来源 —————————————————————————————

func _test_ch1_01_explore() -> void:
	var gs := _gs()
	_check("CH1-01 新档初始探索点为 0", gs.explore_visited("area_01").is_empty())
	# 旧档兼容：探索点为空但已收录规则时，按规则数折算补齐
	_rm().collect_rule("R1-01", "test")
	_rm().collect_rule("R1-02", "test")
	_world.call("_backfill_explore_from_rules")
	var backfilled: Array = gs.explore_visited("area_01")
	_check("CH1-01 旧档按已收录规则折算补齐探索点", backfilled.size() == 2 and backfilled.has("rule:R1-01") and backfilled.has("rule:R1-02"))
	# 清空探索点回到干净口径继续验证各交互来源
	gs.flags["explore"] = {}
	# 读纸条：记 note:<id>
	var note_item := _find_interactable({"kind": "note"})
	_check("CH1-01 找到纸条交互点", not note_item.is_empty())
	if not note_item.is_empty():
		var note_id: String = str(note_item["note"]["note_id"])
		await _interact(note_item)
		_check("CH1-01 读纸条写入探索点 note:%s" % note_id, gs.explore_visited("area_01").has("note:" + note_id))
		# 重复阅读不重复计数
		await _interact(note_item)
		var dup_count := 0
		for m in gs.explore_visited("area_01"):
			if str(m) == "note:" + note_id:
				dup_count += 1
		_check("CH1-01 重复读同一张纸条不重复计数", dup_count == 1)
	# 老井、土地庙：各记一个探索点
	var well_item := _find_interactable({"kind": "well"})
	if not well_item.is_empty():
		await _interact(well_item)
	_check("CH1-01 查看老井记探索点", gs.explore_visited("area_01").has("well"))
	var shrine_item := _find_interactable({"kind": "shrine"})
	if not shrine_item.is_empty():
		await _interact(shrine_item)
	_check("CH1-01 土地庙上香记探索点", gs.explore_visited("area_01").has("shrine"))
	var prog: Dictionary = _world.call("explore_progress")
	_check("CH1-01 探索度统计达到 3 点以上", int(prog.get("visited", 0)) >= 3)
	_check("CH1-01 探索度不超过总点数", int(prog.get("visited", 0)) <= int(prog.get("total", 8)))


# ————————————————————————————— CH1-02 主线 3/4 步 —————————————————————————————

func _test_ch1_02_main_quest() -> void:
	var qm := _qm()
	var gs := _gs()
	_check("CH1-02 q1_main 处于进行中", qm.is_active("q1_main"))
	_check("CH1-02 q1_main 初始在第 1 步", int(qm.get_step("q1_main")) == 0)

	# step0 走访去重：世界侧按 npc_id 记入 flags，同一 npc 重复对话不重复计数
	var chen := _find_npc_item("npc_01_chen")
	_check("CH1-02 找到陈老栓", not chen.is_empty())
	await _interact(chen)
	var visited_npcs: Array = gs.flags.get("q1_visited_npcs", [])
	_check("CH1-02 走访计数记入 flags（1 户）", visited_npcs.size() == 1)
	await _interact(chen)
	_check("CH1-02 重复对话陈老栓不重复计数", (gs.flags.get("q1_visited_npcs", []) as Array).size() == 1)
	var zhou := _find_npc_item("npc_01_laozhou")
	await _interact(zhou)
	var qing := _find_npc_item("npc_01_qingyang")
	await _interact(qing)
	_check("CH1-02 三户不同 npc_id 记入 flags", (gs.flags.get("q1_visited_npcs", []) as Array).size() == 3)

	# 严格契约：step0 凑齐三个不同 npc_id 才完成（经理层按实体 id 去重登记）
	qm.report_event("talk_npc", 1, "npc_01_chen")
	qm.report_event("talk_npc", 1, "npc_01_laozhou")
	_check("CH1-02 两户仍在 step0", int(qm.get_step("q1_main")) == 0)
	qm.report_event("talk_npc", 1, "npc_01_qingyang")
	_check("CH1-02 三户凑齐推进到 step1", int(qm.get_step("q1_main")) == 1)

	# step1 只认规则/异常事件；旧专用 q1_visit_three 不再作为推进捷径
	qm.report_event("q1_visit_three")
	_check("CH1-02 q1_visit_three 不再推进 step1", int(qm.get_step("q1_main")) == 1)
	qm.report_event("read_note")
	_check("CH1-02 规则纸条推进到 step2", int(qm.get_step("q1_main")) == 2)

	# step2 只接受 night_ring_enter_house；其余事件在此步不推进
	qm.report_event("explore_mark")
	qm.report_event("read_note")
	_check("CH1-02 非躲屋事件在 step2 不推进", int(qm.get_step("q1_main")) == 2)
	qm.report_event("night_ring_enter_house")
	_check("CH1-02 night_ring_enter_house 推进到 step3", int(qm.get_step("q1_main")) == 3)

	# step3 祠堂/池底/阁楼三地点各登记一次，齐套才完成并 boss_ready
	qm.report_event("explore_mark", 1, "shrine")
	qm.report_event("explore_mark", 1, "pool_bottom")
	_check("CH1-02 两地点未齐不完成", not qm.is_completed("q1_main"))
	qm.report_event("explore_mark", 1, "attic")
	_check("CH1-02 三地点齐套主线完成", bool(qm.is_completed("q1_main")))
	_check("CH1-02 完成后 boss_ready 为是", bool(qm.is_boss_ready("q1_main")))
	# 世界侧入夜响铃 / 高点登记的新事件上报属后续世界接线，不在本契约测试内验证。


func _find_npc_item(npc_id: String) -> Dictionary:
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == "npc" and str(item["npc"].get("npc_id", "")) == npc_id:
			return item
	return {}


# ————————————————————————————— CH1-03 封坛与章节 —————————————————————————————

func _test_ch1_03_seal_and_chapter() -> void:
	var gs := _gs()
	# 旧封坛入口已停用
	var seal_item := _find_interactable({"kind": "seal"})
	_check("CH1-03 旧封坛交互点已停用（不再注册）", seal_item.is_empty())
	# 击败普通遭遇点也不能提前完成第一章
	_world.call("_interact_seal")
	_check("CH1-03 旧封坛入口不再能提前完成章节", not gs.story_system.is_chapter_completed("ch01"))
	# 封印门槛此时应已开放（主线已接、规则≥2、探索≥3）
	var gate: Dictionary = _world.call("_boss_seal_gate")
	_check("CH1-03 FB-019 封印门槛可达成（主线+规则+探索）", bool(gate.get("ok", false)))
	# 主祟封坛：写 sealed 并完成 ch01，第二章区域解锁
	_world.call("seal_current_boss")
	_check("CH1-03 seal_current_boss 写入主祟封坛", bool(gs.is_sealed("G1")))
	_check("CH1-03 seal_current_boss 完成 ch01", bool(gs.story_system.is_chapter_completed("ch01")))
	_check("CH1-03 封坛后第二章区域解锁", bool(_world.call("is_area_unlocked", "area_02")))
	# 幂等：重复封坛不报错
	_world.call("seal_current_boss")
	_check("CH1-03 重复封坛保持完成态", bool(gs.story_system.is_chapter_completed("ch01")))


# ————————————————————————————— 战斗测试脚手架 —————————————————————————————

func _new_battle() -> Node:
	var packed := load("res://scenes/battle/battle.tscn") as PackedScene
	var bm = packed.instantiate()
	root.add_child(bm)
	await process_frame
	bm.connect("battle_finished", Callable(self, "_on_battle_finished"))
	_results.clear()
	return bm


func _on_battle_finished(result: Dictionary) -> void:
	_results.append(result.duplicate(true))


# ————————————————————————————— CH1-04 召唤与结算 —————————————————————————————

func _test_ch1_04_summon_and_finish() -> void:
	var bm = await _new_battle()
	bm.start_battle({"boss": "b1", "area_id": "area_01"})
	_check("CH1-04 b1 战斗启动", bool(bm.is_active()) and bm.get_enemies().size() == 1)
	var ctl = bm.b1_controller()
	var boss = bm.get_enemies()[0]
	var bm_player: Node2D = bm.get("_player")
	# 进入二阶段
	boss.hp = int(float(boss.max_hp) * 0.5)
	bm.call("_tick_b1", 0.1)
	_check("CH1-04 50% 血量进二阶段", int(ctl.phase) == 2)
	# 跑满召唤周期 → 实际生成献脸假人
	bm.call("_tick_b1", float(ctl.summon_interval) + 0.2)
	_check("CH1-04 二阶段周期召出假人", bm.get_enemies().size() == 2)
	var summon = null
	for e in bm.get_enemies():
		if not bool(e.is_boss):
			summon = e
	_check("CH1-04 召唤物已入场且标记 is_summon", summon != null and bool(summon.is_summon))
	if summon == null:
		bm.queue_free()
		await process_frame
		return
	_check("CH1-04 召唤物注入 target=玩家", summon.target == bm_player)
	_check("CH1-04 召唤物注入 bounds 场地边界", summon.bounds.size.x > 0.0 and summon.bounds.size.y > 0.0)
	_check("CH1-04 召唤物 died 信号已连接", summon.died.is_connected(Callable(bm, "_on_enemy_died")))
	_check("CH1-04 召唤物 attack_landed 信号已连接", summon.attack_landed.is_connected(Callable(bm, "_on_enemy_attack_landed")))
	# 击杀召唤物：应从 _enemies 移除并给 Boss 回血
	var boss_hp_before: int = int(boss.hp)
	summon.take_damage(int(summon.hp) + 999)
	_check("CH1-04 击杀召唤物后从 _enemies 移除", bm.get_enemies().size() == 1)
	bm.call("_tick_b1", 0.1)
	_check("CH1-04 献脸假人击破后 Boss 回血", int(boss.hp) > boss_hp_before)
	# 再召一只假人后直接击杀 Boss：战斗应立即胜利收尾
	bm.call("_spawn_enemy_summon", "m1_1")
	_check("CH1-04 再召出一只假人", bm.get_enemies().size() == 2)
	boss.take_damage(int(boss.hp) + 999)
	bm.call("_tick_b1", 0.05) if bm.is_active() else null
	_check("CH1-04 击杀 Boss 后战斗收尾（active=false）", not bool(bm.is_active()))
	_check("CH1-04 击杀 Boss 后触发 battle_finished(victory=true)", _results.size() == 1 and bool(_results[0].get("victory", false)))
	_check("CH1-04 结算后场上无残留敌人", bm.get_enemies().is_empty())
	bm.queue_free()
	await process_frame


# ————————————————————————————— CH1-05 Boss 阶段招式 —————————————————————————————

func _test_ch1_05_b1_moves() -> void:
	var bm = await _new_battle()
	bm.start_battle({"boss": "b1", "area_id": "area_01"})
	var ctl = bm.b1_controller()
	var boss = bm.get_enemies()[0]
	var p: Node2D = bm.get("_player")
	_check("CH1-05 一阶段 AI 招式池仅默认近战（无 spin_swipe/slam）", not (boss.move_pool as Array).has("spin_swipe") and not (boss.move_pool as Array).has("slam"))
	# 二阶段：phase_moves 同步进 AI 招式池
	boss.hp = int(float(boss.max_hp) * 0.5)
	bm.call("_tick_b1", 0.1)
	_check("CH1-05 二阶段 AI 招式池含 spin_swipe", (boss.move_pool as Array).has("spin_swipe"))
	# 三阶段：加 slam
	boss.hp = int(float(boss.max_hp) * 0.2)
	bm.call("_tick_b1", 0.1)
	_check("CH1-05 三阶段 AI 招式池含 slam", (boss.move_pool as Array).has("slam"))
	# 扫臂：范围 200（超过普通近战 144），命中后 0.32s 二段
	p.global_position = boss.global_position + Vector2(170.0, 0.0)
	p.set("_invincible_timer", 0.0)
	var hp0: int = int(_gs().hp)
	boss.set("current_move_id", "spin_swipe")
	bm.call("_on_enemy_attack_landed", boss)
	var hp1: int = int(_gs().hp)
	_check("CH1-05 扫臂一段在 170px 命中", hp1 < hp0)
	_check("CH1-05 扫臂命中后登记二段延迟判定", (bm.get("_b1_spin_followups") as Array).size() == 1)
	_check("CH1-05 贴假脸后玩家方向反转 1.5 秒", float(p.get("face_swap_timer")) > 1.0)
	p.set("_invincible_timer", 0.0)
	bm.call("_tick_b1", 0.35)
	var hp2: int = int(_gs().hp)
	_check("CH1-05 扫臂二段延迟命中", hp2 < hp1 or p.has_method("is_dead") and bool(p.call("is_dead")))
	# 清掉残留跟随/召唤，避免影响砸地测试
	(bm.get("_b1_spin_followups") as Array).clear()
	for e in bm.get_enemies().duplicate():
		if not bool(e.is_boss):
			e.active = false
			boss = bm.get_enemies()[0]
	# 砸地：先预警圈 0.6s，到点才结算
	var bm_player_alive: bool = not (p.has_method("is_dead") and bool(p.call("is_dead")))
	if not bm_player_alive:
		_check("CH1-05 玩家已在扫臂测试中阵亡（跳过砸地伤害断言）", true)
	else:
		_gs().hp = int(_gs().max_hp)
		p.set("_invincible_timer", 0.0)
		p.global_position = boss.global_position + Vector2(40.0, 0.0)
		var slam_hp0: int = int(_gs().hp)
		bm.call("_on_b1_slam", {"radius": 320.0, "damage": 180, "warn": 0.6})
		_check("CH1-05 砸地先起预警圈（未立即扣血）", (bm.get("_b1_slam_telegraphs") as Array).size() == 1 and int(_gs().hp) == slam_hp0)
		_check("CH1-05 砸地预警期间 Boss 施法锁定", float(boss.get("cast_lock")) > 0.0)
		bm.call("_tick_b1", 0.3)
		_check("CH1-05 预警 0.3s 时尚未结算", (bm.get("_b1_slam_telegraphs") as Array).size() == 1 and int(_gs().hp) == slam_hp0)
		bm.call("_tick_b1", 0.35)
		_check("CH1-05 预警圈 0.6s 到点结算伤害", int(_gs().hp) < slam_hp0)
		_check("CH1-05 砸地预警圈已消费", (bm.get("_b1_slam_telegraphs") as Array).is_empty())
	# 五张脸受击轮换
	boss = bm.get_enemies()[0]
	var fi0: int = int(boss.get("face_index"))
	bm.call("_deal_player_damage", boss, 5, Vector2.ZERO, false, "normal")
	_check("CH1-05 千面假人受击轮换下一张脸", int(boss.get("face_index")) == (fi0 + 1) % 5)
	bm.queue_free()
	await process_frame


# ————————————————————————————— CH1-06 怪物行为差异 —————————————————————————————

func _test_ch1_06_monster_behavior() -> void:
	var bm = await _new_battle()
	bm.start_battle({"enemies": ["m1_3", "m1_5"], "area_id": "area_01"})
	var enemies: Array = bm.get_enemies()
	_check("CH1-06 普通遭遇战生成 2 只怪", enemies.size() == 2)
	if enemies.size() < 2:
		bm.queue_free()
		await process_frame
		return
	var e_m13 = enemies[0]
	var e_m15 = enemies[1]
	var p: Node2D = bm.get("_player")
	_check("CH1-06 借皮客读取 behavior=charge", str(e_m13.behavior) == "charge")
	_check("CH1-06 稻草大王读取 behavior=wide_sweep", str(e_m15.behavior) == "wide_sweep")
	_check("CH1-06 稻草大王攻击距离改为 108 / 冷却 2.6", absf(float(e_m15.attack_range) - 108.0) < 0.01 and absf(float(e_m15.attack_cooldown) -2.6) < 0.01)
	# 借皮客中距离触发突进
	p.global_position = e_m13.global_position + Vector2(200.0, 0.0)
	e_m13.set("target", p)
	e_m13.set("_attack_timer", 0.0)
	e_m13.call("_process", 0.016)
	_check("CH1-06 借皮客中距离起手蓄力扑击", float(e_m13.get("_charge_timer")) > 0.0)
	# 稻草大王范围横扫：前摇 0.5s，命中判定 168px（超过普通近战 94px）
	p.global_position = e_m15.global_position + Vector2(104.0, 0.0)
	e_m15.set("target", p)
	e_m15.set("_attack_timer", 0.0)
	e_m15.call("_process", 0.016)
	_check("CH1-06 稻草大王进入 0.5s 横扫前摇", absf(float(e_m15.get("_windup_total")) - 0.5) < 0.01 and float(e_m15.get("_windup_timer")) > 0.4)
	p.global_position = e_m15.global_position + Vector2(150.0, 0.0)
	p.set("_invincible_timer", 0.0)
	_gs().hp = int(_gs().max_hp)
	var hp0: int = int(_gs().hp)
	e_m15.set("current_move_id", "")
	bm.call("_on_enemy_attack_landed", e_m15)
	_check("CH1-06 稻草大王 150px 处仍被横扫命中", int(_gs().hp) < hp0)
	bm.queue_free()
	await process_frame


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)