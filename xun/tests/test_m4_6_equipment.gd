## M4-6 装备法宝系统测试（headless）
## 覆盖：五格穿卸/替换、品阶与词条加成、2/4 件套判定、法宝 2–3 件上限、
## 炼器、蕴养、器灵觉醒、强化成功/失败掉 1 级不碎、旧档坏值容错、存档往返、
## 重算后面板数值落值、UI 文案键存在。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --headless --path . --script res://tests/test_m4_6_equipment.gd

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


func _check_float(label: String, actual: float, expect: float, tol: float = 0.01) -> void:
	_check("%s（实际 %.3f，期望 %.3f）" % [label, actual, expect], absf(actual - expect) < tol)


# ---- 用例 ----

func _run() -> void:
	_test_table_loaded()
	_test_slots_wear_unequip()
	_test_replace_same_slot()
	_test_rejections()
	_test_rank_affix_bonus()
	_test_set_two_four()
	_test_artifact_capacity()
	_test_refine()
	_test_nourish_and_spirit()
	_test_nourish_rejections()
	_test_enhance_success_fail()
	_test_enhance_max()
	_test_tolerance()
	_test_roundtrip()
	_test_recalc_panel()
	_test_locale_keys()


## 1) 七张表行数与契约一致
func _test_table_loaded() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	_check("普通装备表 19 行", es.equip_rows().size() == 19)
	_check("品阶表 5 行", es.rank_row("su") != {} and es.rank_row("jin") != {})
	_check("词条表可查", not es.affix_row("fx_atk_1").is_empty())
	_check("套装表 2 行", es.set_row("songlin") != {} and es.set_row("yanxia") != {})
	_check("法宝表 7 行", es.artifact_rows().size() == 7)
	_check("强化规则表可查", absf(es.rule("artifact_slot_max", 3.0) - 3.0) < 0.001)
	_check("法宝槽上限读 CSV", es.artifact_capacity() == 3)
	# P2-4：烟霞佩闪避值落在 dodge_add，暴击列应为 0
	var charm: Dictionary = es.equip_row("yx_charm")
	_check("烟霞佩闪避列=0.02", absf(float(charm.get("dodge_add", 0.0)) - 0.02) < 0.001)
	_check("烟霞佩暴击列=0", float(charm.get("crit_add", 0.0)) == 0.0)


## 2) 五格穿/卸：木剑入武器槽，卸下后空槽
func _test_slots_wear_unequip() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	var wear: Dictionary = es.equip("wp_wood_sword")
	_check("穿木剑成功", bool(wear.get("ok", false)))
	_check("武器槽已装木剑", str(es.slot_equipped("weapon").get("id", "")) == "wp_wood_sword")
	_check("已装备列表 1 件", es.equipped_ids().size() == 1)
	var off: Dictionary = es.unequip("weapon")
	_check("卸武器成功", bool(off.get("ok", false)))
	_check("武器槽变空", es.slot_equipped("weapon").is_empty())
	_check("卸下后 0 件", es.equipped_ids().is_empty())


## 3) 同槽替换：旧件回 bag，新件入槽
func _test_replace_same_slot() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	es.equip("wp_wood_sword")
	var rep: Dictionary = es.equip("wp_iron_sword")
	_check("换穿铁剑成功", bool(rep.get("ok", false)))
	_check("武器槽换成铁剑", str(es.slot_equipped("weapon").get("id", "")) == "wp_iron_sword")
	_check("旧木剑入 bag", es.bag_list().has("wp_wood_sword"))


## 4) 拒绝：未知 id / 重复穿戴 / 卸空槽
func _test_rejections() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	var unk: Dictionary = es.equip("ghost_sword")
	_check("未知装备被拒（unknown）", not bool(unk.get("ok", false)) and str(unk.get("reason", "")) == "unknown")
	es.equip("wp_wood_sword")
	var dup: Dictionary = es.equip("wp_wood_sword")
	_check("重复穿戴被拒（already_equipped）", not bool(dup.get("ok", false)) and str(dup.get("reason", "")) == "already_equipped")
	var off_bad: Dictionary = es.unequip("armor")
	_check("卸空槽被拒（empty_slot）", not bool(off_bad.get("ok", false)) and str(off_bad.get("reason", "")) == "empty_slot")
	_check("拒绝后仍是 1 件", es.equipped_ids().size() == 1)


## 5) 品阶词条加成：木剑（素 1.00）攻击基础 8 + 词条锋锐 6 = 14
func _test_rank_affix_bonus() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	var su: Dictionary = es.rank_row("su")
	var jin: Dictionary = es.rank_row("jin")
	_check("素阶倍率 1.00", absf(float(su.get("base_mult", 0.0)) - 1.00) < 0.001)
	_check("金阶倍率 1.28", absf(float(jin.get("base_mult", 0.0)) - 1.28) < 0.001)
	es.equip("wp_wood_sword")
	var flat: Dictionary = es.flat_bonuses()
	_check_float("木剑扁平攻击加成 = 14", float(flat.get("atk", 0.0)), 14.0)
	_check("木剑不加防御", float(flat.get("def", 0.0)) == 0.0)
	# 空装备加区全 0、器灵乘区全 1
	var g0 := _fresh_gs()
	var empty_flat: Dictionary = g0.equipment_system.flat_bonuses()
	var empty_mult: Dictionary = g0.equipment_system.mult_bonuses()
	for k in EquipmentSystem.ATTR_KEYS:
		_check("空装备扁平 %s = 0" % k, absf(float(empty_flat.get(k, 0.0))) < 1e-6)
	for k in ["hp", "atk", "def"]:
		_check("空装备器灵乘区 %s = 1" % k, absf(float(empty_mult.get(k, 1.0)) - 1.0) < 1e-6)


## 6) 套装：2 件触发二件套，4 件触发四件套
func _test_set_two_four() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	var flat_sword_only: Dictionary = {}
	es.equip("sl_sword")
	flat_sword_only = es.flat_bonuses()
	es.equip("sl_coat")
	var summary2: Dictionary = es.set_summary()
	var info2: Dictionary = summary2.get("songlin", {})
	_check("两件松鳞计数 2", int(info2.get("count", 0)) == 2)
	_check("二件套激活", bool(info2.get("two_active", false)))
	_check("四件套未激活", not bool(info2.get("four_active", false)))
	var flat2: Dictionary = es.flat_bonuses()
	_check_float("二件套攻击 +12 入账（相对单件）", float(flat2.get("atk", 0.0)) - float(flat_sword_only.get("atk", 0.0)), 12.0, 0.05)
	es.equip("sl_hat")
	es.equip("sl_boots")
	var summary4: Dictionary = es.set_summary()
	var info4: Dictionary = summary4.get("songlin", {})
	_check("四件松鳞计数 4", int(info4.get("count", 0)) == 4)
	_check("四件套激活", bool(info4.get("four_active", false)))
	var flat4: Dictionary = es.flat_bonuses()
	_check("四件套生命 +300 入账（生命加成 ≥300）", float(flat4.get("hp", 0.0)) >= 300.0)


## 7) 法宝槽 2–3 件：带满 3 件后第 4 件被拒
func _test_artifact_capacity() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	_check("初始法宝 0 件", es.artifact_count() == 0)
	_check("上限 3 件", es.artifact_capacity() == 3)
	_check("入槽听雾成功", bool(es.equip_artifact("tingwu").get("ok", false)))
	_check("入槽泥丸成功", bool(es.equip_artifact("niwan").get("ok", false)))
	_check("入槽引路灯成功", bool(es.equip_artifact("yinlu_deng").get("ok", false)))
	_check("已满 3 件", es.artifact_count() == 3)
	var full: Dictionary = es.equip_artifact("xingjiu_shi")
	_check("第 4 件被拒（slots_full）", not bool(full.get("ok", false)) and str(full.get("reason", "")) == "slots_full")
	var dup: Dictionary = es.equip_artifact("tingwu")
	_check("重复法宝被拒（already_equipped）", not bool(dup.get("ok", false)) and str(dup.get("reason", "")) == "already_equipped")
	var unk: Dictionary = es.equip_artifact("ghost_art")
	_check("未知法宝被拒（unknown）", not bool(unk.get("ok", false)) and str(unk.get("reason", "")) == "unknown")
	var off: Dictionary = es.unequip_artifact("niwan")
	_check("卸下泥丸成功", bool(off.get("ok", false)))
	_check("卸下后 2 件", es.artifact_count() == 2)
	var off_bad: Dictionary = es.unequip_artifact("ghost_art")
	_check("卸未携带法宝被拒（not_equipped）", not bool(off_bad.get("ok", false)) and str(off_bad.get("reason", "")) == "not_equipped")


## 8) 炼器：主材 + 副材扣足，生成法宝；材料不足不扣、不生成
func _test_refine() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	# 材料不足
	var no_mat: Dictionary = es.refine_artifact("tingwu")
	_check("材料不足炼器被拒（no_material）", not bool(no_mat.get("ok", false)) and str(no_mat.get("reason", "")) == "no_material")
	_check("材料不足时法宝未生成", not es.artifact_has("tingwu"))
	# 补主材与副材
	gs.materials["wuzhu_xin"] = 1
	gs.materials["dao_sui"] = 1
	var ok: Dictionary = es.refine_artifact("tingwu")
	_check("炼器听雾成功", bool(ok.get("ok", false)))
	_check("听雾入槽", es.artifact_has("tingwu"))
	_check("主材已扣", gs.material_count("wuzhu_xin") == 0)
	_check("副材已扣", gs.material_count("dao_sui") == 0)
	var unk: Dictionary = es.refine_artifact("ghost_art")
	_check("未知法宝炼器被拒（unknown）", not bool(unk.get("ok", false)) and str(unk.get("reason", "")) == "unknown")
	# P1-1：满 3 件后炼器第 4 件被拒（slots_full），材料 / 金钱一件不扣
	var gf := _fresh_gs()
	var ef = gf.equipment_system
	ef.equip_artifact("tingwu")
	ef.equip_artifact("niwan")
	ef.equip_artifact("yinlu_deng")
	gf.materials["jiushi_dan"] = 1
	gf.materials["dao_sui"] = 1
	gf.flags["money"] = 1000
	var full: Dictionary = ef.refine_artifact("xingjiu_shi")
	_check("满员炼器被拒（slots_full）", not bool(full.get("ok", false)) and str(full.get("reason", "")) == "slots_full")
	_check("满员后法宝仍 3 件", ef.artifact_count() == 3)
	_check("满员炼器主材未扣", gf.material_count("jiushi_dan") == 1)
	_check("满员炼器副材未扣", gf.material_count("dao_sui") == 1)


## 9) 蕴养与器灵：听雾蕴养满级觉醒器灵；泥丸满级无器灵
func _test_nourish_and_spirit() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	es.equip_artifact("tingwu")
	es.equip_artifact("niwan")
	gs.flags["money"] = 1000
	gs.materials["dao_sui"] = 10
	# 听雾 1→5，满级觉醒
	var t: Dictionary = es._artifact_inst("tingwu")
	var steps := 0
	while not bool(t.get("spirit", false)) and steps < 10:
		var res: Dictionary = es.nourish("tingwu")
		if not bool(res.get("ok", false)):
			break
		steps += 1
		t = es._artifact_inst("tingwu")
	_check("听雾蕴养升到 5 级", int(t.get("level", 1)) == 5)
	_check("听雾器灵觉醒", bool(t.get("spirit", false)))
	# 泥丸 1→4，始终无器灵
	var n: Dictionary = es._artifact_inst("niwan")
	var nsteps := 0
	while int(n.get("level", 1)) < 4 and nsteps < 10:
		var r: Dictionary = es.nourish("niwan")
		if not bool(r.get("ok", false)):
			break
		nsteps += 1
		n = es._artifact_inst("niwan")
	_check("泥丸蕴养升到 4 级", int(n.get("level", 1)) == 4)
	_check("泥丸无器灵", not bool(n.get("spirit", false)))


## 10) 蕴养拒绝：满级 / 没钱 / 没材料 / 法宝不存在
func _test_nourish_rejections() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	es.equip_artifact("niwan")
	# 满级拒绝：直接把等级顶到 max_level
	var arr: Array = es.artifacts_list()
	arr[0]["level"] = 4
	es._set_artifacts(arr)
	var max: Dictionary = es.nourish("niwan")
	_check("满级蕴养被拒（max_level）", not bool(max.get("ok", false)) and str(max.get("reason", "")) == "max_level")
	# 没钱
	var g2 := _fresh_gs()
	var e2 = g2.equipment_system
	e2.equip_artifact("niwan")
	g2.flags["money"] = 0
	g2.materials["dao_sui"] = 5
	var no_money: Dictionary = e2.nourish("niwan")
	_check("浮生钱不足被拒（no_money）", not bool(no_money.get("ok", false)) and str(no_money.get("reason", "")) == "no_money")
	# 没材料
	var g3 := _fresh_gs()
	var e3 = g3.equipment_system
	e3.equip_artifact("niwan")
	g3.flags["money"] = 1000
	g3.materials.erase("dao_sui")
	var no_mat: Dictionary = e3.nourish("niwan")
	_check("灵材不足被拒（no_material）", not bool(no_mat.get("ok", false)) and str(no_mat.get("reason", "")) == "no_material")
	# 不存在
	var g4 := _fresh_gs()
	var e4 = g4.equipment_system
	var not_found: Dictionary = e4.nourish("ghost_art")
	_check("法宝不存在被拒（not_found）", not bool(not_found.get("ok", false)) and str(not_found.get("reason", "")) == "not_found")


## 11) 强化：成功 +1；失败掉 1 级不碎；法宝不消失
func _test_enhance_success_fail() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	es.equip_artifact("tingwu")
	# 0→1→2→3（初段 100%，roll 强制成功）
	for i in range(3):
		var ok: Dictionary = es.enhance("tingwu", 0.0)
		_check("强化 +%d 成功" % (i + 1), bool(ok.get("ok", false)) and bool(ok.get("success", false)))
	var inst3: Dictionary = es._artifact_inst("tingwu")
	_check("强化到 +3", int(inst3.get("enhance", 0)) == 3)
	# 目标 +4 成功率 0.80，roll=0.999 强制失败 → 掉回 +2，法宝仍在
	var fail: Dictionary = es.enhance("tingwu", 0.999)
	_check("中段强化失败回执", bool(fail.get("ok", false)) and not bool(fail.get("success", false)))
	var inst2: Dictionary = es._artifact_inst("tingwu")
	_check("失败掉 1 级到 +2", int(inst2.get("enhance", 0)) == 2)
	_check("失败后法宝未碎", es.artifact_has("tingwu"))


## 12) 强化上限：+10 后拒绝继续强化
func _test_enhance_max() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	es.equip_artifact("tingwu")
	var arr: Array = es.artifacts_list()
	arr[0]["enhance"] = 10
	es._set_artifacts(arr)
	var max: Dictionary = es.enhance("tingwu", 0.0)
	_check("+10 强化被拒（max_level）", not bool(max.get("ok", false)) and str(max.get("reason", "")) == "max_level")
	var inst: Dictionary = es._artifact_inst("tingwu")
	_check("拒强化后仍 +10", int(inst.get("enhance", 0)) == 10)


## 13) 旧档 / 坏值容错：表外 id 剔除、类型错回落、等级与强化夹取
func _test_tolerance() -> void:
	var g := _fresh_gs()
	g.from_dict({
		"equipment": {
			"slots": {"weapon": {"id": "ghost_id"}, "armor": {"id": "wp_wood_sword"}, "boots": "bad_type"},
			"artifacts": [
				{"id": "ghost_art"},
				{"id": "tingwu", "level": 99, "enhance": 50, "spirit": true},
				{"id": "duanqi", "level": 1, "enhance": 0, "spirit": true},
				25,
			],
			"bag": ["ghost_id", "wp_wood_sword", "wp_wood_sword"],
		},
	})
	var es = g.equipment_system
	_check("坏档未知槽位装备被剔除", es.slot_equipped("weapon").is_empty())
	_check("坏档合法装备保留", str(es.slot_equipped("armor").get("id", "")) == "wp_wood_sword")
	_check("坏档非法槽位类型被剔除", es.slot_equipped("boots").is_empty())
	_check("坏档法宝只保留合法 2 件", es.artifact_count() == 2)
	var inst: Dictionary = es._artifact_inst("tingwu")
	_check("坏档蕴养等级夹到 5", int(inst.get("level", 1)) == 5)
	_check("坏档强化夹到 10", int(inst.get("enhance", 0)) == 10)
	_check("满级器灵坏值保留", bool(inst.get("spirit", false)))
	# P2-2：低等级却带器灵标志的坏值应被清除，等级保留
	var dq: Dictionary = es._artifact_inst("duanqi")
	_check("低等级器灵坏值被清除", not bool(dq.get("spirit", false)))
	_check("低等级等级保留 1", int(dq.get("level", 1)) == 1)
	_check("坏档 bag 去重且剔表外", es.bag_list() == ["wp_wood_sword"])
	# 空字典读档不崩
	var g0 := _fresh_gs()
	g0.from_dict({})
	_check("空字典读档装备为空", g0.equipment_system.equipped_ids().is_empty() and g0.equipment_system.artifact_count() == 0)
	# equipment 类型错
	var g1 := _fresh_gs()
	g1.from_dict({"equipment": "不是字典"})
	_check("坏档类型错回落空结构", g1.equipment_system.equipped_ids().is_empty())


## 14) 存档往返：槽位 / 法宝 / bag 一致
func _test_roundtrip() -> void:
	var gs := _fresh_gs()
	var es = gs.equipment_system
	es.equip("ar_cloth")
	es.equip("ac_mask")
	es.equip_artifact("tingwu")
	var data: Dictionary = gs.to_dict()
	_check("往返前 equipment 已入档", data.has("equipment"))
	var gs2 := _fresh_gs()
	gs2.from_dict(data)
	var es2 = gs2.equipment_system
	_check("往返后护甲保留", str(es2.slot_equipped("armor").get("id", "")) == "ar_cloth")
	_check("往返后饰品保留", str(es2.slot_equipped("accessory").get("id", "")) == "ac_mask")
	_check("往返后法宝保留", es2.artifact_has("tingwu"))
	var inst: Dictionary = es2._artifact_inst("tingwu")
	_check("往返后法宝等级/强化一致", int(inst.get("level", 1)) == 1 and int(inst.get("enhance", 0)) == 0)


## 15) 属性重算：装备与法宝加成真实落到面板
func _test_recalc_panel() -> void:
	# 布衣：基础生命 120 + 活血 120；防御 4
	var g1 := _fresh_gs()
	var base_hp1: float = g1.max_hp
	var base_def1: float = g1.defense
	g1.equipment_system.equip("ar_cloth")
	_check_float("穿布衣后生命 +240", g1.max_hp, base_hp1 + 240.0, 0.01)
	_check_float("穿布衣后防御 +4", g1.defense, base_def1 + 4.0, 0.01)
	g1.equipment_system.unequip("armor")
	_check_float("卸布衣后生命回落", g1.max_hp, base_hp1, 0.01)
	# 假人面具：闪避词条 0.02 + 面具闪避 0.02 = 0.04
	var g2 := _fresh_gs()
	var base_dodge: float = g2.dodge_rate
	g2.equipment_system.equip("ac_mask")
	_check_float("戴面具后闪避 +0.04（相对基准）", g2.dodge_rate - base_dodge, 0.04, 0.0001)
	# 法宝听雾：攻击基础 10（蕴养 1 级、强化 +0）
	var g3 := _fresh_gs()
	var base_atk: float = g3.attack
	g3.equipment_system.equip_artifact("tingwu")
	_check_float("带听雾后攻击 +10", g3.attack, base_atk + 10.0, 0.01)


## 16) UI 文案键在 zh_CN 表中存在且非空
func _test_locale_keys() -> void:
	var dt := root.get_node_or_null("DataTables")
	var keys := [
		"panel.tab_equip", "equip.section_gear", "equip.section_artifact", "equip.section_set",
		"equip.artifact_owned",
		"equip.slot_weapon", "equip.slot_armor", "equip.slot_helmet", "equip.slot_boots",
		"equip.slot_accessory", "equip.empty_slot", "equip.wear", "equip.unequip",
		"equip.rank", "equip.affix", "equip.set_name", "equip.set_bonus_2", "equip.set_bonus_4",
		"equip.nourish", "equip.enhance", "equip.refine", "equip.nourish_lv", "equip.enhance_lv",
		"equip.spirit", "equip.spirit_asleep", "equip.stat_atk", "equip.stat_def", "equip.stat_hp",
		"equip.stat_mp", "equip.stat_speed", "equip.stat_crit", "equip.stat_dodge",
		"equip.ok_wear", "equip.ok_unequip", "equip.ok_nourish", "equip.ok_spirit",
		"equip.ok_enhance", "equip.ok_enhance_fail", "equip.ok_refine", "equip.reason_unknown",
		"equip.reason_already_equipped", "equip.reason_empty_slot", "equip.reason_slots_full",
		"equip.reason_not_equipped", "equip.reason_no_material", "equip.reason_no_money",
		"equip.reason_max_level", "equip.reason_not_found", "equip.refine_cost", "equip.hint",
	]
	for k in keys:
		_check("文案键存在：%s" % k, dt != null and str(dt.t(k, "")) != "")
