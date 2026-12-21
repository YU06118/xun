## M4-5 四流派技能与 16 大招测试（headless）
## 覆盖：四派各 10 主动 + 4 大招数据齐全与名称对照、学习/跨派拒绝、上阵 3 位与跨派拒绝、
## 5 级倍率系数、升级闸门、大招章节解锁、酒引 + 灵力 + 冷却三条件、冷却受 cooldown_mult 影响、
## 8 秒酒引过期、存档往返与旧档容错、施放扣蓝/冷却/倍率；边界：空蓝/冷却中/未学/未解锁/酒引过期。
## 运行：$G --headless --path . --script res://tests/test_m4_5_skills.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0

const BASE_SECTS: Array = ["jianxiu", "jiuxiu", "tixiu", "pangmen"]


func _initialize() -> void:
	if root.get_node_or_null("DataTables") == null:
		var dt: Node = load("res://scripts/autoload/data_tables.gd").new()
		dt.name = "DataTables"
		root.add_child(dt)
	if root.get_node_or_null("GameState") == null:
		var gs: Node = load("res://scripts/autoload/game_state.gd").new()
		gs.name = "GameState"
		root.add_child(gs)
	if root.get_node_or_null("WineEffects") == null:
		var fx: Node = load("res://scripts/systems/wine_effects.gd").new()
		fx.name = "WineEffects"
		root.add_child(fx)


func _process(_delta: float) -> bool:
	_run()
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return false


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _fresh_gs() -> Node:
	var gs: Node = root.get_node_or_null("GameState")
	gs.reset()
	root.get_node_or_null("WineEffects").call("clear")
	return gs


func _ss(gs: Node) -> Variant:
	return gs.get("skill_system")


func _dt() -> Node:
	return root.get_node_or_null("DataTables")


func _fx() -> Node:
	return root.get_node_or_null("WineEffects")


func _run() -> void:
	_test_data_completeness()
	_test_learn_and_cross_sect()
	_test_loadout_slots()
	_test_level_ratio_and_upgrade()
	_test_ultimate_unlock_chapter()
	_test_cast_active_mp_cooldown()
	_test_cast_ultimate_guide_requirements()
	_test_cooldown_mult_wine()
	_test_guide_expiry()
	_test_save_roundtrip()
	_test_old_save_tolerance()
	_test_cast_edge_guards()


## 1) 数据：四派各 10 主动 + 4 大招，名称非空；等级倍率表 5 级
func _test_data_completeness() -> void:
	var rows: Array = _dt().get_table("skills")
	var by: Dictionary = {}
	for r in rows:
		var cid := str(r.get("class", ""))
		if not BASE_SECTS.has(cid):
			continue
		if not by.has(cid):
			by[cid] = {"active": 0, "ultimate": 0, "names_ok": true}
		by[cid][str(r.get("kind", ""))] += 1
		if str(r.get("name", "")).strip_edges() == "":
			by[cid]["names_ok"] = false
	var ult_total := 0
	for cid in BASE_SECTS:
		var c: Dictionary = by.get(cid, {"active": 0, "ultimate": 0, "names_ok": false})
		_check("%s 主动=10" % cid, int(c.get("active", 0)) == 10)
		_check("%s 大招=4" % cid, int(c.get("ultimate", 0)) == 4)
		_check("%s 名称非空" % cid, bool(c.get("names_ok", false)))
		ult_total += int(c.get("ultimate", 0))
	_check("基础四派大招总数=16", ult_total == 16)
	var lv: Array = _dt().get_table("skill_levels")
	_check("skill_levels 5 行", lv.size() == 5)
	var expect := [1.0, 1.2, 1.4, 1.65, 2.0]
	var ratios_ok := true
	for i in range(lv.size()):
		if absf(float(lv[i].get("mult_ratio", 0.0)) - expect[i]) > 0.001:
			ratios_ok = false
	_check("五级倍率 1.0/1.2/1.4/1.65/2.0", ratios_ok)


## 2) 学习：本派可学；跨派拒绝；未知拒绝；重复学习拒绝
func _test_learn_and_cross_sect() -> void:
	var gs := _fresh_gs()
	var ss: Variant = _ss(gs)
	var ok: Dictionary = ss.call("learn", "jianxiu_a1")
	_check("本派主动学习成功", bool(ok.get("ok", false)))
	_check("学习后等级 1", int(ss.call("level_of", "jianxiu_a1")) == 1)
	var dup: Dictionary = ss.call("learn", "jianxiu_a1")
	_check("重复学习拒绝", not bool(dup.get("ok", false)))
	var cross: Dictionary = ss.call("learn", "jiuxiu_a1")
	_check("跨派学习拒绝", not bool(cross.get("ok", false)))
	var unknown: Dictionary = ss.call("learn", "no_such_skill")
	_check("未知技能拒绝", not bool(unknown.get("ok", false)))


## 3) 上阵：最多 3 位；满员拒绝；跨派拒绝；卸下生效
func _test_loadout_slots() -> void:
	var gs := _fresh_gs()
	var ss: Variant = _ss(gs)
	for sid in ["jianxiu_a1", "jianxiu_a2", "jianxiu_a3"]:
		ss.call("learn", sid)
	var r1: Dictionary = ss.call("equip", "jianxiu_a1")
	var r2: Dictionary = ss.call("equip", "jianxiu_a2")
	var r3: Dictionary = ss.call("equip", "jianxiu_a3")
	_check("三个主动依次上阵", bool(r1.get("ok", false)) and bool(r2.get("ok", false)) and bool(r3.get("ok", false)))
	_check("上阵位=3", ss.call("loadout").size() == 3)
	var r4: Dictionary = ss.call("equip", "jianxiu_a4")
	_check("第 4 位上阵拒绝", not bool(r4.get("ok", false)))
	var cross: Dictionary = ss.call("equip", "jiuxiu_a1")
	_check("跨派上阵拒绝", not bool(cross.get("ok", false)))
	var dup: Dictionary = ss.call("equip", "jianxiu_a1")
	_check("重复上阵拒绝", not bool(dup.get("ok", false)))
	ss.call("unequip", "jianxiu_a1")
	_check("卸下后上阵位=2", ss.call("loadout").size() == 2)
	_check("卸下后槽位可补", bool(ss.call("equip", "jianxiu_a1").get("ok", false)))


## 4) 等级倍率：1→5 级系数正确；升级逐级；5 级再升拒绝
func _test_level_ratio_and_upgrade() -> void:
	var gs := _fresh_gs()
	var ss: Variant = _ss(gs)
	ss.call("learn", "jianxiu_a1")
	var row: Dictionary = ss.call("row", "jianxiu_a1")
	var base: float = float(row.get("mult", 0.0))
	var expect := [1.0, 1.2, 1.4, 1.65, 2.0]
	for i in range(5):
		_check("Lv%d 系数 %.2f" % [i + 1, expect[i]], absf(float(ss.call("level_ratio", i + 1)) - expect[i]) < 1e-6)
	if int(ss.call("level_of", "jianxiu_a1")) == 1:
		ss.call("upgrade", "jianxiu_a1")
	_check("升级后等级 2", int(ss.call("level_of", "jianxiu_a1")) == 2)
	_check("Lv2 倍率=基础×1.2", absf(float(ss.call("effective_mult", "jianxiu_a1")) - base * 1.2) < 1e-4)
	for _i in range(3):
		ss.call("upgrade", "jianxiu_a1")
	_check("升到 5 级", int(ss.call("level_of", "jianxiu_a1")) == 5)
	_check("Lv5 倍率=基础×2.0", absf(float(ss.call("effective_mult", "jianxiu_a1")) - base * 2.0) < 1e-4)
	var cap: Dictionary = ss.call("upgrade", "jianxiu_a1")
	_check("5 级再升拒绝", not bool(cap.get("ok", false)))


## 5) 大招章节解锁：第 1 章锁定；第 5 章解锁第一招；current_ultimate 取已解锁最高章
func _test_ultimate_unlock_chapter() -> void:
	var gs := _fresh_gs()
	var ss: Variant = _ss(gs)
	gs.current_chapter = 1
	_check("第 1 章 jx_u1 锁定", not bool(ss.call("is_ultimate_unlocked", "jx_u1")))
	_check("第 1 章无可用大招", str(ss.call("current_ultimate")) == "")
	gs.current_chapter = 5
	_check("第 5 章 jx_u1 解锁", bool(ss.call("is_ultimate_unlocked", "jx_u1")))
	_check("第 5 章 current_ultimate=jx_u1", str(ss.call("current_ultimate")) == "jx_u1")
	gs.current_chapter = 8
	_check("第 8 章 current_ultimate=jx_u4（最高章）", str(ss.call("current_ultimate")) == "jx_u4")


## 6) 主动施放：扣灵力、挂冷却、倍率=有效倍率
func _test_cast_active_mp_cooldown() -> void:
	var gs := _fresh_gs()
	var ss: Variant = _ss(gs)
	ss.call("learn", "jianxiu_a1")
	ss.call("equip", "jianxiu_a1")
	gs.mp = 100.0
	var row: Dictionary = ss.call("row", "jianxiu_a1")
	var cost := int(row.get("mp_cost", 0))
	var res: Dictionary = ss.call("cast", "jianxiu_a1")
	_check("主动施放成功", bool(res.get("ok", false)))
	_check("灵力扣减=消耗", absf(float(gs.mp) - (100.0 - cost)) < 1e-4)
	_check("冷却已挂", float(ss.call("remaining_cooldown", "jianxiu_a1")) > 0.0)
	_check("回执倍率=有效倍率", absf(float(res.get("mult", 0.0)) - float(ss.call("effective_mult", "jianxiu_a1"))) < 1e-4)


## 7) 大招施放：解锁 + 酒引 + 灵力三条件齐备才成功；成功扣灵挂冷却
func _test_cast_ultimate_guide_requirements() -> void:
	var gs := _fresh_gs()
	var ss: Variant = _ss(gs)
	var fx := _fx()
	gs.current_chapter = 5
	gs.mp = 120.0
	var locked: Dictionary = ss.call("can_cast", "jx_u1")
	_check("无酒引时大招拒绝", not bool(locked.get("ok", false)))
	_check("拒绝原因 no_guide", str(locked.get("code", "")) == "no_guide")
	fx.call("grant_wine_guide", "shaodaozi")
	var ready: Dictionary = ss.call("can_cast", "jx_u1")
	_check("有酒引后闸门通过", bool(ready.get("ok", false)))
	var res: Dictionary = ss.call("cast", "jx_u1")
	_check("大招施放成功", bool(res.get("ok", false)))
	var cost := int(ss.call("mp_cost", "jx_u1"))
	_check("大招灵力扣减", absf(float(gs.mp) - (120.0 - cost)) < 1e-4)
	_check("大招冷却已挂", float(ss.call("remaining_cooldown", "jx_u1")) > 0.0)
	_check("大招回执倍率=15.0×等级", absf(float(res.get("mult", 0.0)) - 15.0) < 1e-4)


## 8) 冷却受醉仙酿 cooldown_mult 影响：有效冷却=基础×0.75
func _test_cooldown_mult_wine() -> void:
	var gs := _fresh_gs()
	var ss: Variant = _ss(gs)
	var fx := _fx()
	ss.call("learn", "jianxiu_a1")
	var base: float = ss.call("cooldown_base", "jianxiu_a1")
	_check("无 buff 冷却系数 1.0", absf(float(fx.call("cooldown_mult")) - 1.0) < 1e-6)
	_check("无 buff 有效冷却=基础", absf(float(ss.call("effective_cooldown", "jianxiu_a1")) - base) < 1e-4)
	fx.call("apply_wine", "zuixianniang")
	_check("醉仙酿冷却系数 0.75", absf(float(fx.call("cooldown_mult")) - 0.75) < 1e-6)
	_check("有 buff 有效冷却=基础×0.75", absf(float(ss.call("effective_cooldown", "jianxiu_a1")) - base * 0.75) < 1e-4)


## 9) 酒引 8 秒过期：倒计时走完后大招闸门转 no_guide
func _test_guide_expiry() -> void:
	var gs := _fresh_gs()
	var ss: Variant = _ss(gs)
	var fx := _fx()
	gs.current_chapter = 5
	fx.call("grant_wine_guide", "shaodaozi")
	_check("刚饮酒引在位", bool(fx.call("has_wine_guide", "shaodaozi")))
	fx.call("tick", 8.1)
	_check("8.1s 后酒引过期", not bool(fx.call("has_wine_guide", "shaodaozi")))
	var gate: Dictionary = ss.call("can_cast", "jx_u1")
	_check("过期后大招 no_guide", str(gate.get("code", "")) == "no_guide")


## 10) 存档往返：流派/已学等级/上阵位一致
func _test_save_roundtrip() -> void:
	var gs := _fresh_gs()
	var ss: Variant = _ss(gs)
	ss.call("learn", "jianxiu_a1")
	ss.call("upgrade", "jianxiu_a1")
	ss.call("learn", "jianxiu_a2")
	ss.call("equip", "jianxiu_a1")
	ss.call("equip", "jianxiu_a2")
	var data: Dictionary = gs.to_dict()
	_check("存档含流派", data.has("sect"))
	_check("存档含已学", data.has("skill_learned"))
	_check("存档含上阵", data.has("skill_loadout"))
	var gs2 := _fresh_gs()
	gs2.from_dict(data)
	var ss2: Variant = _ss(gs2)
	_check("往返流派一致", str(gs2.get("sect")) == "jianxiu")
	_check("往返已学等级 2", int(ss2.call("level_of", "jianxiu_a1")) == 2)
	_check("往返上阵位含 a1/a2", ss2.call("loadout").has("jianxiu_a1") and ss2.call("loadout").has("jianxiu_a2"))


## 11) 旧档容错：缺字段回落默认；坏类型不崩；未知 id 清洗
func _test_old_save_tolerance() -> void:
	var gs := _fresh_gs()
	gs.from_dict({"level": 1})
	_check("缺字段流派默认剑修", str(gs.get("sect")) == "jianxiu")
	_check("缺字段已学为空", gs.get("skill_learned").is_empty())
	_check("缺字段上阵为空", gs.get("skill_loadout").is_empty())
	var gs2 := _fresh_gs()
	gs2.from_dict({"skill_learned": "bad", "skill_loadout": 123, "sect": 9})
	_check("坏类型已学回落空", gs2.get("skill_learned").is_empty())
	_check("坏类型上阵回落空", gs2.get("skill_loadout").is_empty())
	var gs3 := _fresh_gs()
	gs3.set("skill_learned", {"bogus_id": 3, "jianxiu_a1": 2})
	gs3.set("skill_loadout", ["bogus_id", "jianxiu_a1"])
	_ss(gs3).call("sanitize")
	_check("清洗丢弃未知技能", not gs3.get("skill_learned").has("bogus_id"))
	_check("清洗保留合法技能", gs3.get("skill_learned").has("jianxiu_a1"))
	_check("清洗上阵丢弃未知", not gs3.get("skill_loadout").has("bogus_id"))


## 12) 边界：空蓝、冷却中、未学、未解锁、酒引过期
func _test_cast_edge_guards() -> void:
	var gs := _fresh_gs()
	var ss: Variant = _ss(gs)
	# 未学
	var not_learned: Dictionary = ss.call("can_cast", "jianxiu_a2")
	_check("未学主动拒绝", not bool(not_learned.get("ok", false)))
	_check("未学 code=not_learned", str(not_learned.get("code", "")) == "not_learned")
	# 空蓝
	ss.call("learn", "jianxiu_a1")
	gs.mp = 0.0
	var no_mp: Dictionary = ss.call("can_cast", "jianxiu_a1")
	_check("空蓝拒绝", not bool(no_mp.get("ok", false)))
	_check("空蓝 code=no_mp", str(no_mp.get("code", "")) == "no_mp")
	# 冷却中
	gs.mp = 100.0
	ss.call("cast", "jianxiu_a1")
	var cooling: Dictionary = ss.call("can_cast", "jianxiu_a1")
	_check("冷却中拒绝", not bool(cooling.get("ok", false)))
	_check("冷却 code=cooldown", str(cooling.get("code", "")) == "cooldown")
	# 未解锁大招
	var gs2 := _fresh_gs()
	var ss2: Variant = _ss(gs2)
	gs2.current_chapter = 1
	var locked: Dictionary = ss2.call("can_cast", "jx_u1")
	_check("未解锁大招拒绝", not bool(locked.get("ok", false)))
	_check("未解锁 code=locked", str(locked.get("code", "")) == "locked")
	# 酒引过期（无 guide 直接拒绝）
	var gs3 := _fresh_gs()
	var ss3: Variant = _ss(gs3)
	gs3.current_chapter = 8
	var expired: Dictionary = ss3.call("can_cast", "jx_u4")
	_check("酒引缺失大招拒绝", not bool(expired.get("ok", false)))
	_check("酒引缺失 code=no_guide", str(expired.get("code", "")) == "no_guide")
