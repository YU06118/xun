## M4-3 天赋系统测试（headless）
## 覆盖：talents.csv 10 选 3、上限 3 拒绝第 4、重复拒绝、非法 id 拒绝、
## 忘忧散一次换一、无道具拒绝、各天赋效果生效（面板数值/战斗结算/醉意/酒效）、
## 存档往返、旧档/坏值容错。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --headless --path . --script res://tests/test_m4_3_talent.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	if root.get_node_or_null("DataTables") == null:
		var dt: Node = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(dt)


func _process(_delta: float) -> bool:
	_run()
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return false


# ---- 工具 ----

func _fresh_gs() -> Node:
	var gs: Node = load("res://scripts/autoload/game_state.gd").new()
	root.add_child(gs)
	return gs


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


# ---- 用例 ----

func _run() -> void:
	_test_table_loaded()
	_test_select_and_cap()
	_test_duplicate_and_unknown()
	_test_replace_with_wangsan()
	_test_replace_rejections()
	_test_unselect()
	_test_static_effects()
	_test_liquor_and_intox_effects()
	_test_t2_speed_window()
	_test_t9_dynamic_attack()
	_test_t10_cc_placeholder()
	_test_save_roundtrip()
	_test_tolerance()
	_test_instant_recalc()
	_test_confirm_gate()
	_test_sanitize_unknown()
	_test_coerce_dt_null()


## 1) talents.csv 10 行齐全，id/名称/效果/数值/描述非空
func _test_table_loaded() -> void:
	var gs := _fresh_gs()
	var ts = gs.talent_system
	var rows: Array = ts.rows()
	_check("天赋表共 10 行", rows.size() == 10)
	var expected := ["t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8", "t9", "t10"]
	for id in expected:
		var r: Dictionary = ts.row(id)
		_check("天赋 %s 行存在" % id, not r.is_empty())
		_check("天赋 %s 名称非空" % id, str(r.get("name", "")) != "")
		_check("天赋 %s 效果非空" % id, str(r.get("effect", "")) != "")
		_check("天赋 %s 描述非空" % id, str(r.get("desc", "")) != "")
	_check("天赋表 id 顺序与契约一致", expected.all(func(i): return ts.row(str(i)).has("id")))


## 2) 10 选 3：选满 3 个；第 4 个被拒且状态不变
func _test_select_and_cap() -> void:
	var gs := _fresh_gs()
	var ts = gs.talent_system
	_check("初始已选 0 个", ts.selected_count() == 0)
	var r1: Dictionary = ts.select("t1")
	_check("选入 t1 成功", bool(r1.get("ok", false)))
	var r2: Dictionary = ts.select("t2")
	_check("选入 t2 成功", bool(r2.get("ok", false)))
	var r3: Dictionary = ts.select("t3")
	_check("选入 t3 成功", bool(r3.get("ok", false)))
	_check("已选满 3 个", ts.selected_count() == 3)
	_check("已选列表含 t1/t2/t3", ts.has("t1") and ts.has("t2") and ts.has("t3"))
	var r4: Dictionary = ts.select("t4")
	_check("第 4 个被拒（slots_full）", not bool(r4.get("ok", false)) and str(r4.get("reason", "")) == "slots_full")
	_check("拒绝后仍是 3 个", ts.selected_count() == 3)
	_check("拒绝后 t4 未入槽", not ts.has("t4"))
	_check("剩余槽位为 0", ts.remaining_slots() == 0)
	_check("满员判定为 true", ts.is_full())


## 3) 重复选择拒绝；非法 id 拒绝
func _test_duplicate_and_unknown() -> void:
	var gs := _fresh_gs()
	var ts = gs.talent_system
	ts.select("t1")
	var dup: Dictionary = ts.select("t1")
	_check("重复选 t1 被拒（already_selected）", not bool(dup.get("ok", false)) and str(dup.get("reason", "")) == "already_selected")
	_check("重复拒绝后仍 1 个", ts.selected_count() == 1)
	var unknown: Dictionary = ts.select("t999")
	_check("非法 id 被拒（unknown）", not bool(unknown.get("ok", false)) and str(unknown.get("reason", "")) == "unknown")
	_check("非法拒绝后仍 1 个", ts.selected_count() == 1)
	_check("非法 id 未入槽", not ts.has("t999"))


## 4) 忘忧散一次换一：卸下 t1 换入 t4，扣 1 个忘忧散并记账
func _test_replace_with_wangsan() -> void:
	var gs := _fresh_gs()
	var ts = gs.talent_system
	ts.select("t1")
	ts.select("t2")
	ts.select("t3")
	gs.add_consumable(TalentSystem.WANGYOU_ID, 1)
	_check("换前忘忧散 1 个", gs.consumable_count(TalentSystem.WANGYOU_ID) == 1)
	var res: Dictionary = ts.replace("t1", "t4")
	_check("忘忧散换一成功", bool(res.get("ok", false)))
	_check("换下后 t1 离槽", not ts.has("t1"))
	_check("换上后 t4 入槽", ts.has("t4"))
	_check("换后仍是 3 个", ts.selected_count() == 3)
	_check("换后忘忧散扣到 0", gs.consumable_count(TalentSystem.WANGYOU_ID) == 0)
	_check("已用忘忧散记账 1", int(gs.get("talent_wangsan_used")) == 1)


## 5) 替换拒绝：无道具 / 被换者未选 / 新天赋非法 / 新天赋已在槽 / 同天赋；均不改状态
func _test_replace_rejections() -> void:
	var gs := _fresh_gs()
	var ts = gs.talent_system
	ts.select("t2")
	ts.select("t3")
	# 无道具
	var no_item: Dictionary = ts.replace("t2", "t5")
	_check("无忘忧散被拒（no_wangsan）", not bool(no_item.get("ok", false)) and str(no_item.get("reason", "")) == "no_wangsan")
	_check("无道具拒绝后 t2 仍在槽", ts.has("t2"))
	_check("无道具拒绝后 t5 未入槽", not ts.has("t5"))
	# 补 1 个道具继续测其余拒绝
	gs.add_consumable(TalentSystem.WANGYOU_ID, 1)
	var not_sel: Dictionary = ts.replace("t999", "t5")
	_check("被换者未选被拒（remove_not_selected）", not bool(not_sel.get("ok", false)) and str(not_sel.get("reason", "")) == "remove_not_selected")
	var unknown: Dictionary = ts.replace("t2", "t999")
	_check("新天赋非法被拒（unknown）", not bool(unknown.get("ok", false)) and str(unknown.get("reason", "")) == "unknown")
	var dup: Dictionary = ts.replace("t2", "t3")
	_check("新天赋已在槽被拒（add_already_selected）", not bool(dup.get("ok", false)) and str(dup.get("reason", "")) == "add_already_selected")
	var same: Dictionary = ts.replace("t2", "t2")
	_check("同天赋被拒（same_talent）", not bool(same.get("ok", false)) and str(same.get("reason", "")) == "same_talent")
	_check("各拒绝后仍是 2 个", ts.selected_count() == 2)
	_check("道具未被错误消耗", gs.consumable_count(TalentSystem.WANGYOU_ID) == 1)


## 6) 卸下：未满可直接卸下；卸未选天赋被拒
func _test_unselect() -> void:
	var gs := _fresh_gs()
	var ts = gs.talent_system
	ts.select("t1")
	ts.select("t2")
	var off: Dictionary = ts.unselect("t1")
	_check("卸下 t1 成功", bool(off.get("ok", false)))
	_check("卸下后 t1 离槽", not ts.has("t1"))
	_check("卸下后剩 1 个", ts.selected_count() == 1)
	var off_bad: Dictionary = ts.unselect("t999")
	_check("卸未选天赋被拒（remove_not_selected）", not bool(off_bad.get("ok", false)) and str(off_bad.get("reason", "")) == "remove_not_selected")


## 7) 静态面板效果：t1 攻击 / t3 防御 / t4 生命 / t5 暴击 / t6 闪避
func _test_static_effects() -> void:
	# t1 力大无穷 攻击 +12%
	var g1 := _fresh_gs()
	var base_atk: float = g1.attack
	g1.talent_system.select("t1")
	g1.stats_system.recalc(g1)
	_check("t1 攻击 ×1.12", absf(g1.attack - base_atk * 1.12) < 0.01)
	# t3 铁骨头 防御 +15%
	var g3 := _fresh_gs()
	var base_def: float = g3.defense
	g3.talent_system.select("t3")
	g3.stats_system.recalc(g3)
	_check("t3 防御 ×1.15", absf(g3.defense - base_def * 1.15) < 0.01)
	# t4 血厚 生命 +20%
	var g4 := _fresh_gs()
	var base_hp: float = g4.max_hp
	g4.talent_system.select("t4")
	g4.stats_system.recalc(g4)
	_check("t4 生命 ×1.20", absf(g4.max_hp - base_hp * 1.20) < 0.01)
	# t5 眼尖 暴击率 +8%
	var g5 := _fresh_gs()
	var base_crit: float = g5.crit_rate
	g5.talent_system.select("t5")
	g5.stats_system.recalc(g5)
	_check("t5 暴击 +0.08", absf(g5.crit_rate - (base_crit + 0.08)) < 0.0001)
	# t6 灵巧 闪避 +6%
	var g6 := _fresh_gs()
	g6.talent_system.select("t6")
	g6.stats_system.recalc(g6)
	_check("t6 闪避 +0.06", absf(g6.dodge_rate - 0.06) < 0.0001)


## 8) t7 大酒量 / t8 千杯不醉：酒量点数、醉意增长乘区、酒回复乘区
func _test_liquor_and_intox_effects() -> void:
	var g0 := _fresh_gs()
	_check("无天赋酒量点数 0", g0.talent_system.liquor_points() == 0)
	var base_gain: float = g0.intox_gain_multiplier()
	var base_heal: float = g0.wine_heal_multiplier()
	_check("无天赋醉意增长乘区 1.0", absf(base_gain - 1.0) < 0.0001)
	# t7 大酒量 酒量 +20
	var g7 := _fresh_gs()
	g7.talent_system.select("t7")
	_check("t7 酒量点数 20", g7.talent_system.liquor_points() == 20)
	_check("t7 醉意增长乘区按酒量折算", absf(g7.intox_gain_multiplier() - (1.0 - 0.005 * 20)) < 0.0001)
	_check("t7 酒回复乘区 +10%", absf(g7.wine_heal_multiplier() - 1.10) < 0.0001)
	# t8 千杯不醉 醉意增长 −25%
	var g8 := _fresh_gs()
	g8.talent_system.select("t8")
	_check("t8 醉意增长乘区 0.75", absf(g8.talent_system.intox_gain_mult() - 0.75) < 0.0001)
	_check("t8 叠加酒量后醉意乘区 0.75", absf(g8.intox_gain_multiplier() - 0.75) < 0.0001)
	# t7+t8 叠加：酒量 20 折 0.9，再叠 t8 0.75
	var g78 := _fresh_gs()
	g78.talent_system.select("t7")
	g78.talent_system.select("t8")
	_check("t7+t8 醉意乘区 0.675", absf(g78.intox_gain_multiplier() - 0.675) < 0.0001)
	# 醉意入账：t8 下正增长按 0.75 折算
	var before: float = g8.intox
	g8.add_intox(100.0)
	_check("t8 醉意入账按乘区折算", absf(g8.intox - before - 75.0) < 0.01)


## 9) t2 手快：攻速 +12%，连击窗口 +0.3 秒
func _test_t2_speed_window() -> void:
	var g2 := _fresh_gs()
	_check("无天赋攻速乘区 1.0", absf(g2.talent_system.attack_speed_mult() - 1.0) < 0.0001)
	_check("无天赋连击窗口追加 0", absf(g2.talent_system.combo_window_add()) < 0.0001)
	g2.talent_system.select("t2")
	_check("t2 攻速 ×1.12", absf(g2.talent_system.attack_speed_mult() - 1.12) < 0.0001)
	_check("t2 连击窗口 +0.3 秒", absf(g2.talent_system.combo_window_add() - 0.3) < 0.0001)


## 10) t9 一醉方休：醉意 ≥60 攻击 +15%；低于 60 不加
func _test_t9_dynamic_attack() -> void:
	var g9 := _fresh_gs()
	g9.talent_system.select("t9")
	g9.intox = 50.0
	_check("醉意 50 动态攻击乘区 1.0", absf(g9.talent_system.dynamic_attack_mult(null) - 1.0) < 0.0001)
	g9.intox = 60.0
	_check("醉意 60 动态攻击 ×1.15", absf(g9.talent_system.dynamic_attack_mult(null) - 1.15) < 0.0001)
	g9.intox = 85.0
	_check("醉意 85 动态攻击 ×1.15", absf(g9.talent_system.dynamic_attack_mult(null) - 1.15) < 0.0001)


## 11) t10 醉打金枝：控制状态接入前为占位；识别眩晕/倒地标志后 +20%
func _test_t10_cc_placeholder() -> void:
	var ga := _fresh_gs()
	ga.talent_system.select("t10")
	var normal := {"tags": ["鬼"]}
	_check("普通敌人 t10 暂不加成（占位）", absf(ga.talent_system.dynamic_attack_mult(normal) - 1.0) < 0.0001)
	var stunned := {"stunned": true}
	_check("眩晕敌人 t10 ×1.20", absf(ga.talent_system.dynamic_attack_mult(stunned) - 1.20) < 0.0001)
	var downed := {"tags": ["倒地"]}
	_check("倒地敌人 t10 ×1.20（标签识别）", absf(ga.talent_system.dynamic_attack_mult(downed) - 1.20) < 0.0001)
	var other := {"downed": false, "tags": ["阴邪"]}
	_check("非控制敌人 t10 不加成", absf(ga.talent_system.dynamic_attack_mult(other) - 1.0) < 0.0001)


## 12) 存档往返：已选天赋 / 忘忧散记账 / 余量一致
func _test_save_roundtrip() -> void:
	var gs := _fresh_gs()
	gs.talent_system.select("t1")
	gs.talent_system.select("t2")
	gs.add_consumable(TalentSystem.WANGYOU_ID, 2)
	gs.talent_system.replace("t1", "t3")
	var data: Dictionary = gs.to_dict()
	var gs2 := _fresh_gs()
	gs2.from_dict(data)
	_check("往返已选天赋一致", gs2.talent_system.selected() == gs.talent_system.selected())
	_check("往返含 t2/t3", gs2.talent_system.has("t2") and gs2.talent_system.has("t3"))
	_check("往返 t1 已离槽", not gs2.talent_system.has("t1"))
	_check("往返已用忘忧散 1", int(gs2.get("talent_wangsan_used")) == 1)
	_check("往返忘忧散余量 1", gs2.consumable_count(TalentSystem.WANGYOU_ID) == 1)
	_check("往返已选数量 2", gs2.talent_system.selected_count() == 2)


## 13) 旧档/坏值容错：缺字段保留默认；未知 id 丢弃；重复去重；越界夹到 3；坏计数回落 0
func _test_tolerance() -> void:
	var g0 := _fresh_gs()
	g0.from_dict({})
	_check("空字典读档天赋为空", g0.talent_system.selected().is_empty())
	_check("空字典读档忘忧散记账 0", int(g0.get("talent_wangsan_used")) == 0)

	var g1 := _fresh_gs()
	g1.from_dict({"talents": ["bad_id", "t1", "t1", 5], "talent_wangsan_used": "abc"})
	_check("坏档未知 id 被丢弃", g1.talent_system.selected() == ["t1"])
	_check("坏档重复 id 去重", g1.talent_system.selected_count() == 1)
	_check("坏档忘忧散计数回落 0", int(g1.get("talent_wangsan_used")) == 0)

	var g2 := _fresh_gs()
	g2.from_dict({"talents": ["t1", "t2", "t3", "t4", "t5"]})
	_check("坏档越界夹到 3 个", g2.talent_system.selected_count() == TalentSystem.MAX_SELECTED)

	var g3 := _fresh_gs()
	g3.from_dict({"talents": "不是数组"})
	_check("坏档类型错保留空列表", g3.talent_system.selected().is_empty())


## 14) P1-1：选/卸/换天赋后立刻重算三围，不等到读档/升级/加点
func _test_instant_recalc() -> void:
	var g := _fresh_gs()
	var base_atk: float = g.attack
	var base_def: float = g.defense
	var base_hp: float = g.max_hp
	var base_crit: float = g.crit_rate

	g.talent_system.select("t1")
	_check("选 t1 后攻击即时落值 ×1.12", absf(g.attack - base_atk * 1.12) < 0.01)
	g.talent_system.select("t3")
	_check("选 t3 后防御即时落值 ×1.15", absf(g.defense - base_def * 1.15) < 0.01)
	g.talent_system.select("t4")
	_check("选 t4 后生命即时落值 ×1.20", absf(g.max_hp - base_hp * 1.20) < 0.01)

	g.talent_system.unselect("t1")
	_check("卸下 t1 后攻击恢复基准", absf(g.attack - base_atk) < 0.01)
	_check("卸下 t1 后防御仍含 t3", absf(g.defense - base_def * 1.15) < 0.01)

	g.add_consumable(TalentSystem.WANGYOU_ID, 1)
	g.talent_system.replace("t3", "t5")
	_check("换入 t5 后暴击即时 +0.08", absf(g.crit_rate - (base_crit + 0.08)) < 0.0001)
	_check("换下 t3 后防御恢复基准", absf(g.defense - base_def) < 0.01)


## 15) P2-4 确认闸门：未满不能确认；确认后直选/直卸锁定，忘忧散换一仍允许；存档往返保留锁定
func _test_confirm_gate() -> void:
	var g := _fresh_gs()
	var ts = g.talent_system
	_check("初始未确认", not ts.is_confirmed())

	ts.select("t1")
	var early: Dictionary = ts.confirm()
	_check("未满 3 个确认被拒（not_full）", not bool(early.get("ok", false)) and str(early.get("reason", "")) == "not_full")
	ts.select("t2")
	ts.select("t3")
	var ok: Dictionary = ts.confirm()
	_check("选满 3 个确认成功", bool(ok.get("ok", false)))
	_check("确认后锁定", ts.is_confirmed())

	var locked_sel: Dictionary = ts.select("t4")
	_check("锁定后直选被拒（locked）", not bool(locked_sel.get("ok", false)) and str(locked_sel.get("reason", "")) == "locked")
	var locked_off: Dictionary = ts.unselect("t1")
	_check("锁定后直卸被拒（locked）", not bool(locked_off.get("ok", false)) and str(locked_off.get("reason", "")) == "locked")
	_check("锁定后 t1 仍在槽", ts.has("t1"))

	g.add_consumable(TalentSystem.WANGYOU_ID, 1)
	var rep: Dictionary = ts.replace("t1", "t4")
	_check("锁定后忘忧散换一成功", bool(rep.get("ok", false)))
	_check("换后 t4 入槽", ts.has("t4"))

	var data: Dictionary = g.to_dict()
	var g2 := _fresh_gs()
	g2.from_dict(data)
	_check("往返后仍锁定", g2.talent_system.is_confirmed())
	_check("往返后已选 t2/t3/t4", g2.talent_system.has("t2") and g2.talent_system.has("t3") and g2.talent_system.has("t4"))

	var g3 := _fresh_gs()
	g3.from_dict({"talent_confirmed": "x"})
	_check("坏档 confirmed 容错为 false", not bool(g3.get("talent_confirmed")))


## 16) P2-6：sanitize 剔除表外未知 id 并去重
func _test_sanitize_unknown() -> void:
	var g := _fresh_gs()
	g.set("talents", ["ghost_id", "t1", "ghost_id"])
	g.talent_system.sanitize()
	_check("sanitize 剔除表外未知 id", g.talent_system.selected() == ["t1"])


## 17) P2-6：数据表缺失的降级路径，_coerce_talents 按 VALID_IDS 兜底，剔除表外 id
func _test_coerce_dt_null() -> void:
	var g := _fresh_gs()
	var dt := root.get_node_or_null("DataTables")
	if dt != null:
		root.remove_child(dt)
	var coerced: Array = g._coerce_talents(["ghost_id", "t1", "t1", 5])
	_check("降级路径未知 id 被剔除", coerced == ["t1"])
	if dt != null:
		root.add_child(dt)
