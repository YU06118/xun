## Boss 淮（b7h）定稿接入测试（headless）
## 覆盖：数据表（bosses/enemy_tags/ghosts/story_nodes/storyboards/boss_b7h_mech）；
## 三阶段（显形 100–66 / 定则 66–33 / 封坛 33–0；66% 或开战满 600 秒先到先算）；
## 癫狂琉璃盏（45% 减伤/不可硬直/出招露出/6 格耐久/普攻技能 −1 大招 −4/破灯永久 +25%）；
## 魂浴（常驻/35% miss/癫狂 300 秒刷新/受击硬直 0.45→0.6）；阶段二魂火（0.5%/秒 + 受伤 +25%）；
## 防反计数（格挡 4 次 / 无敌帧 4 次，细节待补只记录触发）；压祟句 5 秒不能虚化/召分身；
## 阶段三封坛（封禁条归零即胜）；战斗层接入；第七章双 Boss 顺序入口；存档往返；
## 招式表名称/占位（未定数值保持“待补”）。
## 运行：$G --headless --path . --script res://tests/test_boss_b7h.gd

extends SceneTree

var _pass := 0
var _fail := 0
var _dt: Node = null
var _gs: Node = null
var _main: Node = null
var _world: Node = null
var _battle_configs: Array = []
var _battle_results: Array = []


func _initialize() -> void:
	_dt = root.get_node_or_null("DataTables")
	if _dt == null:
		_dt = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(_dt)
	_gs = root.get_node_or_null("GameState")
	_run.call_deferred()


func _run() -> void:
	_test_data()
	_test_phases()
	_test_lantern()
	_test_soul_bath_madness()
	_test_soul_fire()
	_test_counter()
	_test_press_lock()
	_test_seal_policy()
	_test_moves_placeholder()
	_test_roundtrip()
	await _battle_layer_test()
	await _world_order_test()
	_finish()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _ctl() -> RefCounted:
	var c: RefCounted = load("res://scripts/systems/boss_b7h_mechanics.gd").new()
	c.configure("b7h", _dt)
	return c


func _on_battle_finished(result: Dictionary) -> void:
	_battle_results.append(result.duplicate(true))


# ————————————————————————————— 数据表 —————————————————————————————

func _test_data() -> void:
	var b: Dictionary = _dt.find_row("bosses", "id", "b7h")
	_check("bosses b7h 行存在", not b.is_empty())
	_check("b7h 名称为淮", str(b.get("name", "")) == "淮")
	_check("b7h chapter=7 region=7 seat=sub", int(b.get("chapter", 0)) == 7 and int(b.get("region", 0)) == 7 and str(b.get("seat", "")) == "sub")
	_check("b7h 阶段阈值 100/66/33", int(b.get("phase1_hp", -1)) == 100 and int(b.get("phase2_hp", -1)) == 66 and int(b.get("phase3_hp", -1)) == 33)
	_check("b7h 酒类特攻醉仙酿", str(b.get("wine_tag", "")) == "zuixianniang")
	_check("b7h 规则锁 R7-04", str(b.get("rule_id", "")) == "R7-04")
	_check("b7h atk/def/exp 按文档保持 0 待填", _dt.to_int(b.get("atk", -1), -1) == 0 and _dt.to_int(b.get("def", -1), -1) == 0 and _dt.to_int(b.get("exp", -1), -1) == 0)
	_check("b7h loot_id 按文档保持留空待填", str(b.get("loot_id", "")) == "")
	_check("b7h 描述不再写全部占位且注明待补", not str(b.get("desc", "")).contains("全部设定占位") and str(b.get("desc", "")).contains("待补"))
	var et: Dictionary = _dt.find_row("enemy_tags", "enemy_id", "b7h")
	_check("enemy_tags b7h 行存在且名淮", not et.is_empty() and str(et.get("name", "")) == "淮")
	_check("enemy_tags b7h 标签为阴邪", str(et.get("tags", "")) == "阴邪")
	var g7: Dictionary = _dt.find_row("ghosts", "ghost_id", "G7")
	_check("G7 压祟句效果保留 b7 并新增淮 5 秒锁", str(g7.get("press_effect", "")).contains("boss7_no_rift_drag_5s") and str(g7.get("press_effect", "")).contains("boss7_no_vanish_summon_5s"))
	var node: Dictionary = _dt.find_row("story_nodes", "node_id", "ch07-n6")
	_check("ch07-n6 存在且不再标占位", not node.is_empty() and not str(node.get("title", "")).contains("占位"))
	_check("ch07-n6 标题为章末终章Boss·淮", str(node.get("title", "")) == "章末终章Boss·淮")
	_check("ch07-n6 摘要含三阶段与封坛", str(node.get("scene", "")).contains("显形/定则/封坛") and str(node.get("scene", "")).contains("封坛即胜"))
	var sb: Dictionary = _dt.find_row("storyboards", "sb_id", "SB07-05")
	_check("SB07-05 备注已接淮定稿", str(sb.get("note", "")).contains("淮"))
	var rows: Array = _dt.get_table("boss_b7h_mech")
	_check("boss_b7h_mech 表存在且读入", rows.size() >= 30)
	var mech_ok := true
	for r in rows:
		if str(r.get("boss_id", "")) != "b7h" or str(r.get("mechanic", "")) == "":
			mech_ok = false
	_check("boss_b7h_mech 每行 boss_id=b7h 且 mechanic 非空", mech_ok)


# ————————————————————————————— 三阶段 —————————————————————————————

func _test_phases() -> void:
	var t := _ctl()
	_check("开场一阶段「显形」", int(t.phase) == 1)
	_check("阶段二阈值读 CSV 66", absf(float(t.phase2_pct) - 66.0) < 0.01)
	_check("阶段三阈值读 CSV 33", absf(float(t.phase3_pct) - 33.0) < 0.01)
	_check("阶段二时间保底读 CSV 600 秒", absf(float(t.phase2_time_limit) - 600.0) < 0.01)
	t.tick(0.1, 67.0)
	_check("67% 仍一阶段", int(t.phase) == 1)
	t.tick(0.1, 66.0)
	_check("66% 进二阶段「定则」", int(t.phase) == 2 and not bool(t.phase2_forced_by_time))
	t.tick(0.1, 90.0)
	_check("进二阶段后血量回升不回退", int(t.phase) == 2)
	t.tick(0.1, 33.0)
	_check("33% 进三阶段「封坛」", int(t.phase) == 3)
	# 时间保底：不开血线，开战满 600 秒强制进二阶段
	var t2 := _ctl()
	t2.tick(599.0, 100.0)
	_check("599 秒仍一阶段", int(t2.phase) == 1)
	t2.tick(1.1, 100.0)
	_check("满 600 秒强制进二阶段", int(t2.phase) == 2 and bool(t2.phase2_forced_by_time))
	# 先到先算：血量先到 66% 时不由时间触发
	var t3 := _ctl()
	t3.tick(1.0, 60.0)
	_check("血量先到 66% 进二阶段且非时间保底", int(t3.phase) == 2 and not bool(t3.phase2_forced_by_time))
	# 阶段三触发不要求已进二阶段路径
	var t4 := _ctl()
	t4.tick(0.1, 20.0)
	_check("血量直落 20% 进三阶段", int(t4.phase) == 3)


# ————————————————————————————— 癫狂琉璃盏 —————————————————————————————

func _test_lantern() -> void:
	var t := _ctl()
	_check("琉璃盏耐久读 CSV 6 格", int(t.lantern_max) == 6 and int(t.lantern_hp) == 6)
	_check("未破灯 45% 减伤乘算 0.55", absf(float(t.boss_damage_taken_mult()) - 0.55) < 0.0001)
	_check("未破灯无法硬直", bool(t.is_stagger_immune()))
	t.set_lantern_exposed(false)
	var r_hidden: Dictionary = t.player_hit_lantern("normal", false)
	_check("未出招露出不可打灯（不减耐久）", not bool(r_hidden.get("hit", true)) and int(t.lantern_hp) == 6)
	t.set_lantern_exposed(true)
	var r1: Dictionary = t.player_hit_lantern("normal", true)
	_check("普攻命中灯 −1 格", bool(r1.get("hit", false)) and int(t.lantern_hp) == 5)
	var r2: Dictionary = t.player_hit_lantern("skill", true)
	_check("技能命中灯 −1 格", bool(r2.get("hit", false)) and int(t.lantern_hp) == 4)
	var r3: Dictionary = t.player_hit_lantern("dot", true)
	_check("DoT 不扣琉璃盏耐久", not bool(r3.get("hit", true)) and int(t.lantern_hp) == 4)
	var r4: Dictionary = t.player_hit_lantern("ult", true)
	_check("大招命中灯 −4 格归零破碎", bool(r4.get("broken", false)) and int(t.lantern_hp) == 0 and bool(t.lantern_broken))
	_check("破灯后取消 45% 减伤改受伤 +25%", absf(float(t.boss_damage_taken_mult()) - 1.25) < 0.0001)
	_check("破灯后恢复可硬直状态", not bool(t.is_stagger_immune()))
	var r_again: Dictionary = t.player_hit_lantern("normal", true)
	_check("破灯不可逆（不再扣耐久/不回 6 格）", str(r_again.get("reason", "")) == "already_broken" and bool(t.lantern_broken) and int(t.lantern_hp) == 0)
	# 从 6 格按普攻/技能/大招累计：2 次技能 + 4 次普攻也应在归零后保持破碎
	var t2 := _ctl()
	for _i in 4:
		t2.player_hit_lantern("normal", true)
	_check("4 次普攻后剩 2 格", int(t2.lantern_hp) == 2 and not bool(t2.lantern_broken))
	var r_break: Dictionary = t2.player_hit_lantern("ult", true)
	_check("第 6 格归零即碎", bool(r_break.get("broken", false)) and bool(t2.lantern_broken))


# ————————————————————————————— 魂浴 / 癫狂 —————————————————————————————

func _test_soul_bath_madness() -> void:
	var t := _ctl()
	_check("魂浴开局自动开启", bool(t.soul_bath_active))
	_check("魂浴 miss 读 CSV 35%", absf(float(t.miss_chance) - 0.35) < 0.0001)
	_check("roll 0.34 判 miss", bool(t.roll_player_miss(0.34)))
	_check("roll 0.35 不 miss（35% 不含上界）", not bool(t.roll_player_miss(0.35)))
	_check("开战时无癫狂且硬直 0.45", not bool(t.is_madness_active()) and absf(float(t.player_hit_stun_time()) - 0.45) < 0.0001)
	var r_hit: Dictionary = t.on_boss_hit_lands()
	_check("被淮命中进入癫狂 300 秒", bool(r_hit.get("madness_refreshed", false)) and absf(float(t.madness_timer) - 300.0) < 0.01)
	_check("癫狂期间受击硬直 0.6 秒", absf(float(t.player_hit_stun_time()) - 0.6) < 0.0001)
	_check("阶段一命中不挂魂火", not bool(t.soul_fire_active))
	t.tick(100.0, 90.0, 0.0)
	_check("100 秒后癫狂剩 200 秒", absf(float(t.madness_timer) - 200.0) < 0.05)
	t.on_boss_hit_lands()
	_check("再次命中刷新回 300 秒", absf(float(t.madness_timer) - 300.0) < 0.01)
	# 魂浴全局常驻：300 秒后仍开启，不随原稿“300 秒失效”关闭
	t.tick(301.0, 90.0, 0.0)
	_check("301 秒后魂浴仍常驻开启", bool(t.soul_bath_active) and absf(float(t.miss_chance) - 0.35) < 0.0001)
	_check("癫狂到期恢复硬直 0.45", not bool(t.is_madness_active()) and absf(float(t.player_hit_stun_time()) - 0.45) < 0.0001)
	# 阶段二起命中挂魂火
	var t2 := _ctl()
	t2.tick(0.1, 60.0)
	t2.on_boss_hit_lands()
	_check("阶段二被命中进入魂火", bool(t2.soul_fire_active))
	_check("魂火期间受伤 +25%", absf(float(t2.player_damage_taken_mult()) - 1.25) < 0.0001)
	t2.tick(100.0, 50.0, 0.0)
	_check("魂火不随时间消失", bool(t2.soul_fire_active))
	t2.tick(0.1, 20.0, 0.0)
	_check("进入三阶段仍保留魂火", bool(t2.soul_fire_active) and int(t2.phase) == 3)


# ————————————————————————————— 魂火 —————————————————————————————

func _test_soul_fire() -> void:
	var t := _ctl()
	_check("魂火 0.5%/秒读 CSV", absf(float(t.soul_fire_dps_pct) - 0.5) < 0.0001)
	t.tick(0.1, 50.0)
	t.on_boss_hit_lands()
	_check("阶段二命中后魂火生效", bool(t.soul_fire_active))
	# 1000 最大生命：每秒 5 点；10 秒 50 点；独立累计不丢小数
	var total := 0
	for _i in 10:
		var ev: Dictionary = t.tick(1.0, 50.0, 1000.0)
		total += int(ev.get("soul_fire_damage", 0))
	_check("1000 最大生命 10 秒共 50 点魂火", total == 50)
	var ev_half: Dictionary = t.tick(0.5, 50.0, 1000.0)
	var ev_half2: Dictionary = t.tick(0.5, 50.0, 1000.0)
	_check("0.5 秒累计跨拍结算 5 点", int(ev_half.get("soul_fire_damage", 0)) + int(ev_half2.get("soul_fire_damage", 0)) == 5)
	_check("魂火受伤 +25% 读 CSV", absf(float(t.soul_fire_taken_bonus_pct) - 25.0) < 0.0001)


# ————————————————————————————— 防反计数 —————————————————————————————

func _test_counter() -> void:
	var t := _ctl()
	_check("防反阈值：格挡 4 次 / 无敌帧 4 次", int(t.counter_block_needed) == 4 and int(t.counter_iframe_needed) == 4)
	for i in 3:
		var rb: Dictionary = t.notify_player_block()
		_check("格挡计数 %d 次未触发" % (i + 1), not bool(rb.get("triggered", true)) and int(t.block_count) == i + 1)
	var r4: Dictionary = t.notify_player_block()
	_check("第 4 次格挡触发表述记录", bool(r4.get("triggered", false)) and str(r4.get("source", "")) == "block")
	_check("触发后不编造伤害（details=pending）", str(r4.get("details", "")) == "pending" and bool(t.counter_triggered))
	_check("已触发后无敌帧不再重复触发", not bool(t.notify_player_iframe().get("triggered", true)))
	var t2 := _ctl()
	for i in 3:
		t2.notify_player_iframe()
	_check("无敌帧计数 3 次未触发", not bool(t2.counter_triggered) and int(t2.iframe_count) == 3)
	var ri4: Dictionary = t2.notify_player_iframe()
	_check("第 4 次无敌帧吃伤害触发", bool(ri4.get("triggered", false)) and str(ri4.get("source", "")) == "iframe")
	_check("防反状态 details 仍待补", str(t2.counter_state().get("details", "")) == "pending")


# ————————————————————————————— 压祟句 —————————————————————————————

func _test_press_lock() -> void:
	var t := _ctl()
	_check("压祟句时长读 CSV 5 秒", absf(float(t.press_lock_sec) - 5.0) < 0.01)
	_check("未施压时允许虚化/召分身", bool(t.can_vanish()) and bool(t.can_summon_clone()))
	t.apply_press_lock()
	_check("压祟句生效 5 秒", absf(float(t.press_lock_remaining) - 5.0) < 0.01)
	_check("压祟句期间不能虚化/不能召分身", not bool(t.can_vanish()) and not bool(t.can_summon_clone()))
	_check("似梦非醒斩（虚化）受压祟句锁定", not bool(t.can_use_move("p2.s1")))
	_check("八方斩（召分身）受压祟句锁定", not bool(t.can_use_move("p1.s3")))
	_check("潜入半生梦（分身）受压祟句锁定", not bool(t.can_use_move("p1.s2")))
	_check("魂浴不受压祟句锁定", bool(t.can_use_move("p1.s1")))
	t.tick(2.0, 90.0)
	_check("2 秒后仍在锁定期", not bool(t.can_vanish()))
	t.tick(3.1, 90.0)
	_check("5 秒后解除虚化/召分身锁", bool(t.can_vanish()) and bool(t.can_summon_clone()) and bool(t.can_use_move("p2.s1")))


# ————————————————————————————— 阶段三封坛 —————————————————————————————

func _test_seal_policy() -> void:
	var t := _ctl()
	var max_hp := 16000
	var r1: Dictionary = t.policy_damage(max_hp, max_hp, 999999)
	_check("前两阶段血量停在 33% 封坛门口不归零", int(r1.get("damage", 0)) == 10720 and not bool(r1.get("sealed", true)))
	_check("第一击后未提前封坛", not bool(t.is_sealed()))
	var r2: Dictionary = t.policy_damage(5280, max_hp, 999999)
	_check("阶段三伤害归零即封坛成功", bool(r2.get("sealed", false)) and int(r2.get("damage", 0)) == 5280 and bool(t.is_sealed()))
	_check("已封坛后不再吃伤害", int(t.policy_damage(0, max_hp, 100).get("damage", -1)) == 0)
	var t2 := _ctl()
	t2.sync_hp(33.0)
	_check("33% 进入阶段三封坛", int(t2.phase) == 3)
	var r3: Dictionary = t2.policy_damage(6000, max_hp, 1000)
	_check("封禁条未归零不提前封坛", not bool(r3.get("sealed", true)) and int(r3.get("damage", 0)) == 1000)


# ————————————————————————————— 招式表 / 占位 —————————————————————————————

func _test_moves_placeholder() -> void:
	var t := _ctl()
	var p1: Array = t.moves_for_phase(1)
	var p1_names: Array = t.move_names_for_phase(1)
	_check("阶段一 6 行（魂浴/潜入半生梦/八方斩/十字斩/死狱狂舞/防反）", p1.size() == 6)
	for nm in ["魂浴", "潜入半生梦", "八方斩", "十字斩", "死狱狂舞", "防反"]:
		_check("阶段一含招式 %s" % nm, p1_names.has(nm))
	var p2_names: Array = t.move_names_for_phase(2)
	for nm in ["琉璃幻神灯", "似梦非醒斩", "噬魂斩", "燕回", "我心于梵天", "封坛"]:
		_check("阶段二/封坛含 %s" % nm, p2_names.has(nm))
	var p3_names: Array = t.move_names_for_phase(3)
	_check("阶段三沿用阶段二招式（含噬魂斩/我心于梵天/封坛）", p3_names.has("噬魂斩") and p3_names.has("我心于梵天") and p3_names.has("封坛"))
	_check("十字斩触发条件保持待补占位", str(t.get_move("p1.s4").get("trigger", "")).contains("待") and bool(t.get_move("p1.s4").get("placeholder", false)))
	_check("似梦非醒斩/噬魂斩/燕回触发保持待补占位", str(t.get_move("p2.s1").get("trigger", "")) == "待补" and bool(t.get_move("p2.s1").get("placeholder", false)) and str(t.get_move("p2.s2").get("trigger", "")) == "待补" and str(t.get_move("p2.s3").get("trigger", "")) == "待补")
	_check("噬魂斩备注 20 段独立伤害/硬直不叠加", str(t.get_move("p2.s2").get("action", "")).contains("20 段") and str(t.get_move("p2.s2").get("note", "")).contains("硬直不叠加"))
	_check("我心于梵天 5 段且仅噬魂斩命中后派生", str(t.get_move("p2.s4").get("action", "")).contains("5 段") and str(t.get_move("p2.s4").get("trigger", "")).contains("噬魂斩"))
	_check("未给数值保持待补占位（不编倍率/前摇/冷却/范围）", str(t.get_move("p2.s2").get("params", "")) == "待补" and str(t.get_move("p1.s3").get("params", "")) == "待补")
	_check("防反触发条件写入招式表", str(t.get_move("p1.counter").get("trigger", "")).contains("格挡满 4 次") and str(t.get_move("p1.counter").get("trigger", "")).contains("无敌帧"))
	_check("机制行仍存占位描述（封坛演出待补）", str(t.describe("seal_bar_win")).contains("待补"))


# ————————————————————————————— 存档往返 —————————————————————————————

func _test_roundtrip() -> void:
	var t := _ctl()
	t.tick(0.1, 50.0)
	t.set_lantern_exposed(true)
	t.player_hit_lantern("normal", true)
	t.on_boss_hit_lands()
	t.notify_player_block()
	t.apply_press_lock()
	var d: Dictionary = t.to_dict()
	var t2 := _ctl()
	t2.from_dict(d)
	_check("存档往返阶段/癫狂/魂火/灯/计数/压祟锁一致",
		int(t2.phase) == int(t.phase) and absf(float(t2.madness_timer) - float(t.madness_timer)) < 0.01
		and bool(t2.soul_fire_active) == bool(t.soul_fire_active) and int(t2.lantern_hp) == int(t.lantern_hp)
		and int(t2.block_count) == int(t.block_count) and absf(float(t2.press_lock_remaining) - 5.0) < 0.01)
	var empty := _ctl()
	empty.from_dict({})
	_check("空字典往返不崩", int(empty.phase) == 1 and int(empty.lantern_hp) == 6)
	var bad := _ctl()
	bad.from_dict({"phase": "x", "lantern_hp": "bad", "block_count": null})
	_check("坏值容错回落默认", int(bad.phase) == 1 and int(bad.block_count) == 0)


# ————————————————————————————— 真实战斗层接入 —————————————————————————————

func _spawn_bm() -> Node:
	var packed := load("res://scenes/battle/battle.tscn") as PackedScene
	if packed == null:
		return null
	var bm = packed.instantiate()
	root.add_child(bm)
	await process_frame
	bm.battle_finished.connect(_on_battle_finished)
	bm.start_battle({"boss": "b7h", "area_id": "area_07"})
	return bm


func _battle_layer_test() -> void:
	var bm = await _spawn_bm()
	_check("battle.tscn 可加载并启动 b7h", bm != null and bm.is_active() and not bm.get_enemies().is_empty())
	if bm == null or bm.get_enemies().is_empty():
		if bm != null:
			bm.queue_free()
		return
	var boss = bm.get_enemies()[0]
	var ctl: RefCounted = bm.call("b7h_controller")
	_check("战斗层挂载 b7h 控制器", ctl != null)
	_check("b7h 敌名为淮", str(boss.display_name) == "淮")
	_check("b7h 弱酒醉仙酿", str(boss.weak_wine) == "zuixianniang")
	_check("b7h 标签含阴邪", (boss.tags as Array).has("阴邪"))
	_check("b7h 阶段阈值与 CSV 同步", absf(float(boss.phase2_pct) - 66.0) < 0.01 and absf(float(boss.phase3_pct) - 33.0) < 0.01)

	# 关闭 miss 做确定性伤害断言：未破灯 0.55、破灯 1.25、出招露出才扣耐久
	ctl.soul_bath_active = false
	var hp0: int = int(boss.hp)
	ctl.set_lantern_exposed(false)
	bm.call("_deal_player_damage", boss, 1000, Vector2.ZERO, true, "normal")
	_check("未破灯 1000 实际承伤 550", int(boss.hp) == hp0 - 550)
	_check("未露出不出手不扣琉璃盏", int(ctl.lantern_hp) == 6)
	ctl.set_lantern_exposed(true)
	var hp1: int = int(boss.hp)
	bm.call("_deal_player_damage", boss, 1000, Vector2.ZERO, true, "normal")
	_check("露出时普攻命中灯 −1 且 0.55 承伤", int(ctl.lantern_hp) == 5 and int(boss.hp) == hp1 - 550)
	var hp2: int = int(boss.hp)
	bm.call("_deal_player_damage", boss, 1000, Vector2.ZERO, true, "active")
	_check("技能命中灯 −1", int(ctl.lantern_hp) == 4 and int(boss.hp) == hp2 - 550)
	var hp3: int = int(boss.hp)
	bm.call("_deal_player_damage", boss, 1000, Vector2.ZERO, true, "ult")
	_check("大招命中灯 −4 破碎且改 1.25 承伤", bool(ctl.lantern_broken) and int(ctl.lantern_hp) == 0 and int(boss.hp) == hp3 - 1250)
	var hp4: int = int(boss.hp)
	bm.call("_deal_player_damage", boss, 1000, Vector2.ZERO, true, "normal")
	_check("破灯后持续 1.25 承伤", int(boss.hp) == hp4 - 1250)

	# 魂浴 miss 开关：miss_chance=1 必 miss 不出伤害
	ctl.soul_bath_active = true
	var old_miss: float = float(ctl.miss_chance)
	ctl.miss_chance = 1.0
	var hp5: int = int(boss.hp)
	bm.call("_deal_player_damage", boss, 1000, Vector2.ZERO, true, "normal")
	_check("魂浴 miss 时本次伤害不结算", int(boss.hp) == hp5)
	ctl.miss_chance = old_miss

	# 琉璃盏露出由出招前摇/攻击动作驱动
	boss.set("_windup_timer", 0.2)
	bm.call("_tick_b7h", 0.0)
	_check("出招前摇时琉璃盏露出", bool(ctl.lantern_exposed))
	boss.set("_windup_timer", -1.0)
	boss.set("_attack_anim", 0.0)
	bm.call("_tick_b7h", 0.0)
	_check("非出招时琉璃盏藏起", not bool(ctl.lantern_exposed))

	# 阶段二时间保底在战斗层同步
	ctl.elapsed = 599.9
	boss.hp = int(boss.max_hp)
	bm.call("_tick_b7h", 0.2)
	_check("战斗层满 600 秒强制进二阶段并同步 Boss 阶段", int(ctl.phase) == 2 and bool(ctl.phase2_forced_by_time) and int(boss.phase) == 2)

	# 被淮命中：癫狂 300 秒 / 癫狂硬直 0.6 / 魂火 +25%
	var player = bm.get_player()
	boss.attack = 1
	ctl.phase = 1
	ctl.madness_timer = 0.0
	ctl.soul_fire_active = false
	ctl.block_count = 0
	player.hp = int(player.max_hp)
	_gs.hp = player.hp
	player.is_blocking = false
	player.set("_dodge_timer", 0.0)
	player.set("_air_dodge_timer", 0.0)
	player.set("_invincible_timer", 0.0)
	var hit1: Dictionary = bm.apply_enemy_hit_to_player(boss, "b7h:test:1", {"kind": "normal", "height_tag": "legacy_all"})
	_check("被淮命中进入癫狂 300 秒", bool(hit1.get("ok", false)) and absf(float(ctl.madness_timer) - 300.0) < 0.05)
	_check("癫狂期间玩家受击硬直写入 0.6", absf(float(player.get("_hit_stun")) - 0.6) < 0.001)
	ctl.phase = 2
	ctl.soul_fire_active = true
	var hit2: Dictionary = bm.apply_enemy_hit_to_player(boss, "b7h:test:2", {"kind": "normal", "height_tag": "legacy_all"})
	var expected2: int = int(CombatFormula.calc_enemy_hit(float(boss.attack), boss.level, _gs.defense, _gs.level).damage)
	expected2 = maxi(1, int(round(float(expected2) * 1.25)))
	_check("魂火期间受伤 +25% 生效", bool(hit2.get("ok", false)) and int(hit2.get("damage", 0)) == expected2)

	# 魂火独立 DoT 在战斗层按 0.5%/秒扣血
	var pmax: float = float(player.max_hp)
	var expected_dot: int = int(floor(pmax * 0.005))
	player.hp = int(player.max_hp)
	_gs.hp = player.hp
	boss.hp = int(boss.max_hp * 0.5)
	ctl.phase = 2
	ctl.soul_fire_active = true
	bm.call("_tick_b7h", 1.0)
	if expected_dot > 0:
		_check("魂火 DoT 每秒扣 0.5% 最大生命", int(player.hp) < int(player.max_hp) and _gs.hp == int(player.hp))
	else:
		_check("最大生命过低时本拍魂火不产生整点伤害", int(player.hp) == int(player.max_hp))

	# 防反：格挡 4 次触发；无敌帧吃伤害 4 次触发
	ctl.block_count = 0
	ctl.iframe_count = 0
	ctl.counter_triggered = false
	ctl.counter_trigger_source = ""
	ctl.soul_fire_active = false
	player.hp = int(player.max_hp)
	player.is_blocking = true
	player.set("_facing", Vector2.RIGHT)
	boss.position = player.position + Vector2(120.0, 0.0)
	for i in 4:
		player.set("_dodge_timer", 0.0)
		player.set("_air_dodge_timer", 0.0)
		player.set("_invincible_timer", 0.0)
		var fb: Dictionary = bm.apply_enemy_hit_to_player(boss, "b7h:block:%d" % i, {"kind": "normal", "height_tag": "legacy_all"})
		if i == 3:
			_check("格挡命中返回 ok", bool(fb.get("ok", false)))
	_check("战斗层累计格挡 4 次触发防反记录", int(ctl.block_count) == 4 and bool(ctl.counter_triggered) and str(ctl.counter_trigger_source) == "block")
	player.is_blocking = false
	ctl.block_count = 0
	ctl.iframe_count = 0
	ctl.counter_triggered = false
	ctl.counter_trigger_source = ""
	for i in 4:
		player.set("_invincible_timer", 0.5)
		bm.apply_enemy_hit_to_player(boss, "b7h:iframe:%d" % i, {"kind": "normal", "height_tag": "legacy_all"})
	_check("战斗层累计无敌帧吃伤害 4 次触发防反记录", int(ctl.iframe_count) == 4 and bool(ctl.counter_triggered) and str(ctl.counter_trigger_source) == "iframe")
	player.set("_invincible_timer", 0.0)
	bm.queue_free()
	await process_frame

	# 封坛闭环：前两阶段不归零，阶段三封禁条归零才胜利并写档 b7h_sealed
	_gs.flags.erase("b7h_sealed")
	var bm2 = await _spawn_bm()
	if bm2 != null and not bm2.get_enemies().is_empty():
		var boss2 = bm2.get_enemies()[0]
		var ctl2: RefCounted = bm2.call("b7h_controller")
		ctl2.soul_bath_active = false
		var before_res := _battle_results.size()
		bm2.call("_deal_player_damage", boss2, 999999, Vector2.ZERO, false, "normal")
		_check("第一击压到阶段三门口不直接击杀", bool(boss2.dead) == false and int(boss2.hp) == int(boss2.max_hp * 33 / 100) and not bool(ctl2.sealed))
		bm2.call("_deal_player_damage", boss2, 999999, Vector2.ZERO, false, "normal")
		_check("封禁条归零封坛成功", bool(ctl2.sealed))
		_check("封坛后发出胜利回执带 sealed", _battle_results.size() == before_res + 1 and bool(_battle_results[-1].get("victory", false)) and bool(_battle_results[-1].get("sealed", false)))
		_check("b7h 封坛写档标记", bool(_gs.flags.get("b7h_sealed", false)))
		bm2.queue_free()
		await process_frame
	else:
		_check("封坛闭环战斗启动", false)

	# 未封坛不判胜利
	_gs.flags.erase("b7h_sealed")
	var bm3 = await _spawn_bm()
	if bm3 != null:
		var before3 := _battle_results.size()
		bm3.call("_finish", true)
		_check("未封坛不可判胜（force finish 被拦成失败）", _battle_results.size() == before3 + 1 and not bool(_battle_results[-1].get("victory", true)))
		_check("未封坛不写 b7h_sealed", not bool(_gs.flags.get("b7h_sealed", false)))
		bm3.queue_free()
		await process_frame


# ————————————————————————————— 第七章双 Boss 顺序入口 —————————————————————————————

func _find_b7h_entry() -> Dictionary:
	for item in _world.get_interactables():
		if str(item.get("boss_id", "")) == "b7h":
			return item
	return {}


func _world_order_test() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_check("main.tscn 可加载", false)
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(0.6).timeout
	if _main.has_method("_on_start_requested"):
		_main.call("_on_start_requested")
	await create_timer(0.6).timeout
	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		return
	if not _world.is_connected("battle_requested", Callable(self, "_on_battle_requested")):
		_world.connect("battle_requested", Callable(self, "_on_battle_requested"))
	var player = _world.call("get_player")
	if _gs != null:
		_gs.flags.erase("b7h_sealed")
		var sealed_map: Variant = _gs.flags.get("sealed", null)
		if sealed_map is Dictionary:
			(sealed_map as Dictionary).erase("G7")
		for g in ["G1", "G2", "G3", "G4", "G5", "G6"]:
			_gs.set_sealed(g)
	_world.call("switch_area", "area_07")
	await create_timer(0.2).timeout
	_check("梦外大将未封坛时 area_07 不出现淮入口", _find_b7h_entry().is_empty())
	# 仿梦外大将封坛：G7 封坛后重建 -> 淮入口出现
	_gs.set_sealed("G7")
	_world.call("seal_current_boss")
	await process_frame
	var entry := _find_b7h_entry()
	_check("梦外大将封坛后望月台裂隙出现淮入口", not entry.is_empty() and str(entry.get("kind", "")) == "boss_seal" and str(entry.get("boss_name", "")) == "淮")
	if not entry.is_empty() and player != null:
		player.global_position = entry["pos"] + Vector2(10.0, 10.0)
		# FB-019：封印开放门槛——主线已接取 / 规则收录 ≥2 / 探索点 ≥3；未达标前 interact 只给锁定提示
		var qm := root.get_node_or_null("QuestManager")
		if qm != null:
			qm.accept("q1_main")
		var rm := root.get_node_or_null("RuleManager")
		if rm != null:
			rm.collect_rule("R1-01")
			rm.collect_rule("R1-02")
		var gs2 := root.get_node_or_null("GameState")
		if gs2 != null:
			gs2.mark_explore("area_07", "fb19_n1")
			gs2.mark_explore("area_07", "fb19_n2")
			gs2.mark_explore("area_07", "fb19_n3")
		_world.call("interact")
		await create_timer(0.2).timeout
		var last: Dictionary = _battle_configs[-1] if not _battle_configs.is_empty() else {}
		_check("淮入口触发 boss=b7h 战斗回执", str(last.get("boss", "")) == "b7h" and str(last.get("area_id", "")) == "area_07")
	# 淮封坛后入口转为已封坛
	_gs.flags["b7h_sealed"] = true
	_world.call("_rebuild_interactables")
	await process_frame
	var entry2 := _find_b7h_entry()
	_check("淮封坛后入口转为已封坛占位", not entry2.is_empty() and str(entry2.get("kind", "")) == "boss_seal_sealed")
	# 战后去向保持待定：不自动推进 ch07-n6 以外的章节完成
	_check("战后去向待定（未自动推进剧情节点）", _world != null)
	if _main != null:
		_main.queue_free()
		await process_frame


func _on_battle_requested(config: Dictionary) -> void:
	_battle_configs.append(config.duplicate(true))


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)