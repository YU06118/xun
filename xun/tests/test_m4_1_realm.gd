## M4-1 等级与境界测试（headless）
## 覆盖：全局上限 60、各大境等级上限、多级连升、封顶溢出与存量结转、小阶自动晋阶边界、
## 基准三围端点（表 47）与七项基准、升级联动、突破占位接口、旧档/坏档容错、存档往返、
## refresh/recalc 口径区分、木桩交互点注册、战斗经验按 id 取表、与 M3 既有字段兼容。
## 运行：$G --headless --path . --script res://tests/test_m4_1_realm.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	# 确保 DataTables 在位（autoload 缺失时手动兜底）
	if root.get_node_or_null("DataTables") == null:
		var dt: Node = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(dt)


func _process(_delta: float) -> bool:
	_run()
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return false


# ---- 工具 ----

## 全新 GameState（挂到 root 触发 _ready，构建 realm_system 并读 CSV 刷新基准三围）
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
	_test_global_and_realm_caps()
	_test_realm_lookup()
	_test_sub_stage_boundaries()
	_test_base_attrs_endpoints()
	_test_exp_edge_cases()
	_test_derived_table_consistency()
	_test_level_up_sync()
	_test_breakthrough_placeholder()
	_test_save_roundtrip_and_tolerance()
	_test_refresh_vs_recalc()
	_test_dummy_interactable()
	_test_battle_exp_by_id()
	_test_m3_fields_compat()


## 1) 全局上限 60；七大境等级上限（表 40 / 表 73）
func _test_global_and_realm_caps() -> void:
	var gs := _fresh_gs()
	var rs: RealmSystem = gs.realm_system
	_check("全局等级上限 = 60", RealmSystem.LEVEL_MAX == 60)
	_check("一酌上限 9", rs.level_cap("一酌") == 9)
	_check("两盏上限 18", rs.level_cap("两盏") == 18)
	_check("三巡上限 27", rs.level_cap("三巡") == 27)
	_check("五斗上限 36", rs.level_cap("五斗") == 36)
	_check("七醉上限 45", rs.level_cap("七醉") == 45)
	_check("九问上限 54", rs.level_cap("九问") == 54)
	_check("开天门上限 60", rs.level_cap("开天门") == 60)
	_check("未知大境回落全局 60", rs.level_cap("不存在") == 60)


## 2) 等级锚点定位大境（含上下边界与跨境接缝）
func _test_realm_lookup() -> void:
	var gs := _fresh_gs()
	var rs: RealmSystem = gs.realm_system
	var anchors: Dictionary = {
		1: "一酌", 9: "一酌",
		10: "两盏", 18: "两盏",
		19: "三巡", 27: "三巡",
		28: "五斗", 36: "五斗",
		37: "七醉", 45: "七醉",
		46: "九问", 54: "九问",
		55: "开天门", 60: "开天门",
	}
	for level in anchors:
		_check("等级 %d 定位 %s" % [level, anchors[level]], rs.realm_for_level(level) == anchors[level])


## 3) 小阶自动晋阶：一酌 1–3 初 / 4–6 中 / 7–9 后；开天门 55–56 初 / 57–58 中 / 59–60 后
func _test_sub_stage_boundaries() -> void:
	var gs := _fresh_gs()
	var rs: RealmSystem = gs.realm_system
	var early: Array = [1, 2, 3, 55, 56]
	var mid: Array = [4, 5, 6, 57, 58]
	var late: Array = [7, 8, 9, 59, 60]
	for lv in early:
		_check("等级 %d 小阶=初" % lv, rs.sub_stage(lv) == "初")
	for lv in mid:
		_check("等级 %d 小阶=中" % lv, rs.sub_stage(lv) == "中")
	for lv in late:
		_check("等级 %d 小阶=后" % lv, rs.sub_stage(lv) == "后")


## 4) 基准三围端点（表 47）；七项基准键齐全；灵力/速度/暴击/闪避取规则默认基准
func _test_base_attrs_endpoints() -> void:
	var gs := _fresh_gs()
	var rs: RealmSystem = gs.realm_system
	var l1: Dictionary = rs.base_attrs(1)
	_check("1 级基准生命 3000", float(l1.get("hp", 0.0)) == 3000.0)
	_check("1 级基准攻击 120", float(l1.get("atk", 0.0)) == 120.0)
	_check("1 级基准防御 40", float(l1.get("def", 0.0)) == 40.0)
	_check("1 级基准灵力 100", float(l1.get("mp", 0.0)) == 100.0)
	_check("1 级基准速度 220", float(l1.get("speed", 0.0)) == 220.0)
	_check("1 级基准暴击 0.05", absf(float(l1.get("crit", 0.0)) - 0.05) < 0.0001)
	_check("1 级基准闪避 0", absf(float(l1.get("dodge", 0.0))) < 0.0001)
	for key in ["hp", "mp", "atk", "def", "speed", "crit", "dodge"]:
		_check("基准三围含键 %s" % key, l1.has(key))

	var l9: Dictionary = rs.base_attrs(9)
	_check("9 级基准生命 8000", float(l9.get("hp", 0.0)) == 8000.0)
	_check("9 级基准攻击 320", float(l9.get("atk", 0.0)) == 320.0)
	_check("9 级基准防御 100", float(l9.get("def", 0.0)) == 100.0)
	var l10: Dictionary = rs.base_attrs(10)
	_check("10 级基准生命 15000", float(l10.get("hp", 0.0)) == 15000.0)
	_check("10 级基准攻击 600", float(l10.get("atk", 0.0)) == 600.0)
	_check("10 级基准防御 200", float(l10.get("def", 0.0)) == 200.0)
	var l18: Dictionary = rs.base_attrs(18)
	_check("18 级基准生命 40000", float(l18.get("hp", 0.0)) == 40000.0)
	_check("18 级基准攻击 1600", float(l18.get("atk", 0.0)) == 1600.0)
	_check("18 级基准防御 500", float(l18.get("def", 0.0)) == 500.0)
	var l60: Dictionary = rs.base_attrs(60)
	_check("60 级基准生命 1.2 亿", float(l60.get("hp", 0.0)) == 120000000.0)
	_check("60 级基准攻击 500 万", float(l60.get("atk", 0.0)) == 5000000.0)
	_check("60 级基准防御 150 万", float(l60.get("def", 0.0)) == 1500000.0)


## 5) 经验边界：0 / 负 / 差 1 / 刚好满 / 存量结转 / 大额跨多级 / 封顶溢出 / 终境往返
func _test_exp_edge_cases() -> void:
	var gs := _fresh_gs()
	var rs: RealmSystem = gs.realm_system

	# 0 经验：不升级、不动状态
	var r0: Dictionary = rs.add_exp(gs, 0)
	_check("0 经验不升级", bool(r0.get("leveled", false)) == false)
	_check("0 经验等级仍 1", int(gs.level) == 1)
	_check("0 经验经验仍 0", int(gs.exp) == 0)

	# 负经验：不升级、不动状态
	var rn: Dictionary = rs.add_exp(gs, -5)
	_check("负经验不升级", bool(rn.get("leveled", false)) == false)
	_check("负经验等级仍 1", int(gs.level) == 1)
	_check("负经验经验仍 0", int(gs.exp) == 0)

	# 差 1：132 < 133.333，留在 1 级，残量 132
	var rd: Dictionary = rs.add_exp(gs, 132)
	_check("差 1 不升级", bool(rd.get("leveled", false)) == false)
	_check("差 1 等级仍 1", int(gs.level) == 1)
	_check("差 1 残量留存 132", int(gs.exp) == 132)

	# 存量结转：存量 60 + 入账 74 = 134，升 2 级，残量 1
	gs.exp = 60
	var rc: Dictionary = rs.add_exp(gs, 74)
	_check("存量结转触发升级", bool(rc.get("leveled", false)))
	_check("存量结转升到 2 级", int(gs.level) == 2)
	_check("存量结转残量为 1", int(gs.exp) == 1)

	# 刚好满：全新档入账 134，升 2 级
	var gs2 := _fresh_gs()
	var rf: Dictionary = gs2.realm_system.add_exp(gs2, 134)
	_check("刚好满触发升级", bool(rf.get("leveled", false)))
	_check("刚好满升到 2 级", int(gs2.level) == 2)

	# 大额跨多级：1200 一次性升满一酌到 9 级，封顶记满经验
	var gs3 := _fresh_gs()
	var rh: Dictionary = gs3.realm_system.add_exp(gs3, 1200)
	_check("大额跨多级升到 9 级", int(gs3.level) == 9)
	_check("大额跨多级封顶记满经验", int(gs3.exp) == 1200)

	# 封顶溢出：9 级再入账 5000，不升级、不结转下一境，经验仍记满
	var ro: Dictionary = gs3.realm_system.add_exp(gs3, 5000)
	_check("封顶溢出不升级", bool(ro.get("leveled", false)) == false)
	_check("封顶溢出等级仍 9", int(gs3.level) == 9)
	_check("封顶溢出经验仍满", int(gs3.exp) == 1200)

	# 终境往返：开天门为终境（exp_total「满级」占位，无下一级），入账不越过 60
	var gs4 := _fresh_gs()
	gs4.realm = "开天门"
	gs4.level = 60
	gs4.exp = 0
	var rt: Dictionary = gs4.realm_system.add_exp(gs4, 100000000)
	_check("终境入账不升级", bool(rt.get("leveled", false)) == false)
	_check("终境等级仍 60", int(gs4.level) == 60)
	_check("终境再入账仍 60", int(gs4.realm_system.add_exp(gs4, 99999).get("level", 60)) == 60)


## 6) 派生表 realm_levels.csv 60 行自洽：境界归属、累计经验与源表一致
func _test_derived_table_consistency() -> void:
	var dt := root.get_node_or_null("DataTables")
	var rows: Array = dt.get_table("realm_levels")
	_check("派生表共 60 行", rows.size() == 60)
	var by_level: Dictionary = {}
	for row in rows:
		by_level[int(row.get("level", 0))] = row
	var total_checks: Dictionary = {9: 1200, 18: 16200, 27: 136200, 36: 1136200, 45: 9136200, 54: 69136200, 60: 69136200}
	for lv in total_checks:
		var row: Dictionary = by_level.get(lv, {})
		_check("等级 %d 累计经验 %d" % [lv, total_checks[lv]], int(row.get("exp_cumulative", 0)) == total_checks[lv])
	var anchor_hp: Dictionary = {1: 3000, 9: 8000, 10: 15000, 18: 40000, 60: 120000000}
	for lv in anchor_hp:
		var row: Dictionary = by_level.get(lv, {})
		_check("派生表等级 %d 基准生命 %d" % [lv, anchor_hp[lv]], int(row.get("hp", 0)) == anchor_hp[lv])
	# 等级连续 1..60，无缺行
	var continuous: bool = true
	for lv in range(1, 61):
		if not by_level.has(lv):
			continuous = false
	_check("派生表等级 1..60 连续", continuous)


## 7) 升级联动：新等级基准上限/攻防刷新；当前生命/灵力补满到新上限
func _test_level_up_sync() -> void:
	var gs := _fresh_gs()
	var rs: RealmSystem = gs.realm_system
	rs.add_exp(gs, 134)  # 1 → 2 级
	_check("联动后等级 2", int(gs.level) == 2)
	_check("联动后 max_hp 为 2 级基准 3625", float(gs.max_hp) == 3625.0)
	_check("联动后攻击为 2 级基准 145", float(gs.attack) == 145.0)
	_check("联动后防御为 2 级基准 48", float(gs.defense) == 48.0)
	_check("联动后当前生命补满", float(gs.hp) == float(gs.max_hp))
	_check("联动后当前灵力补满", float(gs.mp) == float(gs.max_mp))


## 8) 突破占位：一酌 9 级可占位突破到两盏 10 级，经验清零；终境不可突破
func _test_breakthrough_placeholder() -> void:
	var gs := _fresh_gs()
	var rs: RealmSystem = gs.realm_system
	_check("1 级不可突破", rs.can_breakthrough(gs) == false)
	# 升到 9 级
	rs.add_exp(gs, 1200)
	_check("9 级可突破", rs.can_breakthrough(gs))
	var rb: Dictionary = rs.apply_breakthrough(gs)
	_check("占位突破成功", bool(rb.get("ok", false)))
	_check("突破后境界两盏", str(gs.realm) == "两盏")
	_check("突破后等级 10", int(gs.level) == 10)
	_check("突破后经验清零", int(gs.exp) == 0)
	_check("突破后生命补满", float(gs.hp) == float(gs.max_hp))
	_check("突破后灵力补满", float(gs.mp) == float(gs.max_mp))
	# 终境不可突破
	gs.realm = "开天门"
	gs.level = 60
	_check("终境不可突破", rs.can_breakthrough(gs) == false)
	var rb2: Dictionary = rs.apply_breakthrough(gs)
	_check("终境突破被拒", bool(rb2.get("ok", false)) == false)


## 9) 存档往返一致；坏档/缺字段容错；读档不把 hp/mp 回满
func _test_save_roundtrip_and_tolerance() -> void:
	var gs := _fresh_gs()
	gs.realm_system.add_exp(gs, 134)
	gs.hp = 1234.0
	gs.mp = 66.0
	gs.intox = 30.0
	gs.revive = 1
	var data: Dictionary = gs.to_dict()

	var gs2 := _fresh_gs()
	gs2.from_dict(data)
	_check("往返等级一致", int(gs2.level) == int(gs.level))
	_check("往返经验一致", int(gs2.exp) == int(gs.exp))
	_check("往返境界一致", str(gs2.realm) == str(gs.realm))
	_check("往返生命保留 1234", float(gs2.hp) == 1234.0)
	_check("往返灵力保留 66", float(gs2.mp) == 66.0)
	_check("往返醉意保留 30", absf(float(gs2.intox) - 30.0) < 0.001)
	_check("往返复苏度保留 1", int(gs2.revive) == 1)

	# 坏档：类型错 / 越界 / 未知境界，回落安全默认不崩
	var gs3 := _fresh_gs()
	gs3.from_dict({"level": "abc", "exp": -5, "realm": "不存在的境界"})
	_check("坏档境界回落一酌", str(gs3.realm) == "一酌")
	_check("坏档等级夹到 1", int(gs3.level) == 1)
	_check("坏档经验夹到 0", int(gs3.exp) == 0)

	# 空字典：保留默认，不崩
	var gs4 := _fresh_gs()
	gs4.from_dict({})
	_check("空字典读档不崩", float(gs4.hp) >= 0.0 and int(gs4.level) >= 1)


## 10) refresh_base_stats 与 recalc_base_only 区分：读档只重算上限，不动当前 hp/mp
func _test_refresh_vs_recalc() -> void:
	var gs := _fresh_gs()
	var rs: RealmSystem = gs.realm_system
	# 先升到 2 级，基准上限已变
	rs.add_exp(gs, 134)
	# 模拟读档：压低当前生命/灵力，只重算基准上限
	gs.hp = 50.0
	gs.mp = 20.0
	rs.recalc_base_only(gs)
	_check("recalc 后当前生命保留 50", float(gs.hp) == 50.0)
	_check("recalc 后当前灵力保留 20", float(gs.mp) == 20.0)
	_check("recalc 后 max_hp 为基准上限", float(gs.max_hp) == 3625.0)
	_check("recalc 后攻击为基准值", float(gs.attack) == 145.0)
	# 升级/突破口径：refresh 补满当前生命/灵力
	rs.refresh_base_stats(gs)
	_check("refresh 后生命补满", float(gs.hp) == float(gs.max_hp))
	_check("refresh 后灵力补满", float(gs.mp) == float(gs.max_mp))


## 11) 木桩交互点已注册到世界就近派发；定位到木桩旁触发 F 入账经验
func _test_dummy_interactable() -> void:
	var world_packed: PackedScene = load("res://scenes/world/area_01.tscn")
	_check("世界场景可加载", world_packed != null)
	var world: Node = world_packed.instantiate()
	root.add_child(world)

	var found: bool = false
	var ia: Array = world.get("_interactables")
	for item in ia:
		if str(item.get("kind", "")) == "dummy":
			found = true
	_check("木桩交互点已注册", found)
	var dummy_pos: Vector2 = world.call("get_dummy_pos")
	_check("木桩坐标在世界范围内", dummy_pos.x > 0.0 and dummy_pos.y > 0.0)

	var gs := root.get_node_or_null("GameState")
	_check("autoload GameState 在位", gs != null)
	if gs != null and world.get_player() != null:
		var before: int = int(gs.exp)
		world.get_player().global_position = dummy_pos
		var acted: bool = world.call("interact")
		_check("木桩 F 交互返回成功", acted)
		_check("木桩入账后经验变化", int(gs.exp) != before or int(gs.level) != 1)
	world.queue_free()


## 12) 战斗经验按敌人 id 取 monsters/bosses 表 CSV（by_id 数据口径）
func _test_battle_exp_by_id() -> void:
	var dt := root.get_node_or_null("DataTables")
	var m1: Dictionary = dt.get_row("monsters", "m1_1", "id")
	_check("m1_1 经验 150 取表", int(m1.get("exp", 0)) == 150)
	var b1: Dictionary = dt.get_row("bosses", "b1", "id")
	_check("b1 经验 1200 取表", int(b1.get("exp", 0)) == 1200)
	var missing: Dictionary = dt.get_row("monsters", "no_such_enemy", "id")
	_check("未知敌人返回空行", missing.is_empty())


## 13) 与 M3 既有字段（酒槽位/醉意/复苏度）往返不冲突
func _test_m3_fields_compat() -> void:
	var gs := _fresh_gs()
	gs.wines = {"zhuojiu": 2, "qingmeiniang": 1}
	gs.wine_slots = ["zhuojiu", "shaodaozi"]
	gs.intox = 42.5
	gs.revive = 2
	var data: Dictionary = gs.to_dict()
	var gs2 := _fresh_gs()
	gs2.from_dict(data)
	_check("M3 酒库存往返一致", int(gs2.wines.get("zhuojiu", 0)) == 2)
	_check("M3 酒槽位往返一致", gs2.wine_slots.size() == 2)
	_check("M3 醉意往返一致", absf(float(gs2.intox) - 42.5) < 0.001)
	_check("M3 复苏度往返一致", int(gs2.revive) == 2)
