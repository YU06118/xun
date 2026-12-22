## E1 无面戏 / E2 吞火戏 系统测试（headless）
## 覆盖：等级档次数、用完拒绝、1.2s 前摇打断返还、戏谱留存（旧本相不丢/上一张戏法消失）、
## 反串 8 格 + 旧戏法只留最新 + 临时位 3、performable=0 拒绝、无配置拒绝、
## 脱战/结算清空、存档往返/坏值/旧档缺字段；火粮/收烬/回炉/上限/重置与持久化。
## 运行：$G --headless --path . --script res://tests/test_e1_e2_faces_fire.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _dt: Node = null


func _initialize() -> void:
	_dt = root.get_node_or_null("DataTables")
	if _dt == null:
		_dt = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(_dt)
	var ins: RefCounted = load("res://scripts/autoload/input_setup.gd").new()
	ins.ensure_actions()


func _process(_delta: float) -> bool:
	_run()
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return false


# ---- 工具 ----

func _fresh_gs(sect: String, level: int) -> Node:
	var gs: Node = load("res://scripts/autoload/game_state.gd").new()
	root.add_child(gs)
	gs.sect = sect
	gs.level = level
	return gs


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _run() -> void:
	_test_face_level_tiers()
	_test_face_unlock_gate()
	_test_face_reset_battle()
	_test_face_performable_gate()
	_test_face_windup_resolve()
	_test_face_out_of_changes()
	_test_face_interrupt_refund()
	_test_face_retention_basic()
	_test_face_retention_cap()
	_test_face_fanshuan()
	_test_face_temp_slots()
	_test_face_clear_battle()
	_test_face_persistence()
	_test_fire_unlock()
	_test_fire_grain()
	_test_fire_collect_ember()
	_test_fire_furnace()
	_test_fire_interrupt_refund()
	_test_fire_huilu_refund()
	_test_fire_persistence()
	_test_battle_hooks()
	_test_sanity_resource()
	_test_sanity_gate_and_refund()
	_test_sanity_persistence()
	_test_fire_focus_cap()
	_test_fire_focus_persistence()


# ---- E1 无面戏 ----

func _test_face_level_tiers() -> void:
	var gs := _fresh_gs("baixike", 1)
	var fs: Variant = gs.face_system
	_check("5 级换脸 0 次", int(fs.call("times_for_level", 5)) == 0)
	_check("10 级换脸 1 次", int(fs.call("times_for_level", 10)) == 1)
	_check("20 级换脸 2 次", int(fs.call("times_for_level", 20)) == 2)
	_check("30 级换脸 3 次", int(fs.call("times_for_level", 30)) == 3)
	_check("40 级换脸 4 次", int(fs.call("times_for_level", 40)) == 4)
	_check("50 级换脸 5 次", int(fs.call("times_for_level", 50)) == 5)
	_check("60 级封顶 5 次", int(fs.call("times_for_level", 60)) == 5)


func _test_face_unlock_gate() -> void:
	var gs := _fresh_gs("wushi", 30)
	var fs: Variant = gs.face_system
	_check("非百戏客未解锁", not bool(fs.call("is_unlocked")))
	gs.sect = "baixike"
	_check("百戏客解锁", bool(fs.call("is_unlocked")))


func _test_face_reset_battle() -> void:
	var gs := _fresh_gs("baixike", 30)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	_check("30 级本场次数 3", int(fs.changes_left) == 3)
	_check("初态无当前脸", fs.current.is_empty())
	_check("初态旧本相为空", fs.benxiang_list.is_empty())


func _test_face_performable_gate() -> void:
	var gs := _fresh_gs("baixike", 30)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	# 拆戏人 performable=0
	var r0: Dictionary = fs.call("begin_face_change", "chaixiren")
	_check("performable=0 拒绝换脸", not bool(r0.get("ok", false)) and str(r0.get("code", "")) == "not_performable")
	# 无脸谱配置的敌人
	var r1: Dictionary = fs.call("begin_face_change", "m1_2")
	_check("无脸谱行拒绝换脸", not bool(r1.get("ok", false)))
	# 配置完整性直接判定
	_check("空行无可演招式", not bool(fs.call("has_config", {})))
	_check("食面者行可演", bool(fs.call("is_performable", "shi_mian_zhe")))


func _test_face_windup_resolve() -> void:
	var gs := _fresh_gs("baixike", 30)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	var r: Dictionary = fs.call("begin_face_change", "shi_mian_zhe")
	_check("换脸闸门通过", bool(r.get("ok", false)))
	_check("前摇进行中", bool(fs.call("has_active_windup")))
	_check("次数已扣 1", int(fs.changes_left) == 2)
	fs.call("tick", 0.6)
	_check("0.6s 前摇未走完", bool(fs.call("has_active_windup")))
	fs.call("tick", 0.6)
	_check("1.2s 前摇走完结算", not bool(fs.call("has_active_windup")))
	_check("当前脸非空", not fs.current.is_empty())
	var row: Dictionary = fs.call("face_row_for", "shi_mian_zhe")
	_check("本相取自 CSV 固定值", str(fs.current.get("benxiang", "")) == str(row.get("benxiang", "")))
	_check("戏谱条目 2 个", fs.call("spectrum_entries").size() == 2)


func _test_face_out_of_changes() -> void:
	var gs := _fresh_gs("baixike", 10)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	var r1: Dictionary = fs.call("begin_face_change", "shi_mian_zhe")
	fs.call("tick", 1.2)
	_check("10 级首次换脸通过", bool(r1.get("ok", false)))
	var r2: Dictionary = fs.call("begin_face_change", "m1_1")
	_check("次数用完拒绝", not bool(r2.get("ok", false)) and str(r2.get("code", "")) == "no_changes")


func _test_face_interrupt_refund() -> void:
	var gs := _fresh_gs("baixike", 20)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	fs.call("begin_face_change", "shi_mian_zhe")
	_check("打断前次数 1", int(fs.changes_left) == 1)
	var ok: bool = bool(fs.call("interrupt_windup", "受击"))
	_check("打断前摇成功", ok)
	_check("打断返还次数", int(fs.changes_left) == 2)
	_check("打断后无前摇", not bool(fs.call("has_active_windup")))
	_check("打断后无当前脸", fs.current.is_empty())
	var ok2: bool = bool(fs.call("interrupt_windup", "重复打断"))
	_check("无前摇再打断返回 false", not ok2)


func _test_face_retention_basic() -> void:
	var gs := _fresh_gs("baixike", 30)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	fs.call("begin_face_change", "shi_mian_zhe")
	fs.call("tick", 1.2)
	var first_bx := str(fs.current.get("benxiang", ""))
	var first_xf := str(fs.current.get("xifa", ""))
	fs.call("begin_face_change", "m1_1")
	fs.call("tick", 1.2)
	_check("旧本相留在戏谱", fs.benxiang_list.size() == 1 and str(fs.benxiang_list[0].get("benxiang", "")) == first_bx)
	_check("旧脸戏法消失", str(fs.current.get("xifa", "")) != first_xf)
	_check("戏谱 3 条（当前 2 + 旧本相 1）", fs.call("spectrum_entries").size() == 3)


func _test_face_retention_cap() -> void:
	var gs := _fresh_gs("baixike", 50)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	var targets := ["shi_mian_zhe", "m1_1", "m1_3", "m3_1", "m3_3"]
	for t in targets:
		fs.call("begin_face_change", t)
		fs.call("tick", 1.2)
	_check("5 次换脸后旧本相封顶 4", fs.benxiang_list.size() == 4)
	_check("戏谱 6 格（当前 2 + 旧本相 4）", fs.call("spectrum_entries").size() == 6)


func _test_face_fanshuan() -> void:
	var gs := _fresh_gs("baixike", 30)
	var fs: Variant = gs.face_system
	fs.stage = "fanshuan"
	fs.call("reset_battle")
	_check("反串戏谱 8 格", int(fs.call("max_slots")) == 8)
	fs.call("begin_face_change", "shi_mian_zhe")
	fs.call("tick", 1.2)
	var a_xf := str(fs.current.get("xifa", ""))
	var a_bx := str(fs.current.get("benxiang", ""))
	fs.call("begin_face_change", "m1_1")
	fs.call("tick", 1.2)
	var b_xf := str(fs.current.get("xifa", ""))
	_check("反串保留上一张旧戏法", str(fs.old_xifa.get("xifa", "")) == a_xf)
	_check("旧本相留存", str(fs.benxiang_list[0].get("benxiang", "")) == a_bx)
	fs.call("begin_face_change", "m1_3")
	fs.call("tick", 1.2)
	_check("再换脸旧戏法被最新一张替换", str(fs.old_xifa.get("xifa", "")) == b_xf)
	_check("反串戏谱 5 条（当前 2 + 旧本相 2 + 旧戏法 1）", fs.call("spectrum_entries").size() == 5)


func _test_face_temp_slots() -> void:
	var gs := _fresh_gs("baixike", 30)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	fs.call("begin_face_change", "shi_mian_zhe")
	fs.call("tick", 1.2)
	_check("临时位恒 3", int(fs.call("temp_slot_count")) == 3)
	var entries: Array = fs.call("spectrum_entries")
	var r0: Dictionary = fs.call("equip_temp", 0, str(entries[0].get("key", "")))
	_check("临时位 0 装妥", bool(r0.get("ok", false)))
	var loadout: Array = fs.call("temp_loadout")
	_check("临时位载入 1 条", loadout.size() >= 1 and str(loadout[0]) != "")
	var r1: Dictionary = fs.call("equip_temp", 0, str(entries[0].get("key", "")))
	_check("重复装入拒绝", not bool(r1.get("ok", false)))
	var r2: Dictionary = fs.call("equip_temp", 3, "f0")
	_check("越界临时位拒绝", not bool(r2.get("ok", false)))
	var r3: Dictionary = fs.call("equip_temp", 1, "")
	_check("空条目拒绝", not bool(r3.get("ok", false)))


func _test_face_clear_battle() -> void:
	var gs := _fresh_gs("baixike", 30)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	fs.call("begin_face_change", "shi_mian_zhe")
	fs.call("tick", 1.2)
	fs.call("reset_battle")
	_check("结算清空当前脸", fs.current.is_empty())
	_check("结算清空旧本相", fs.benxiang_list.is_empty())
	_check("结算后次数回满", int(fs.changes_left) == 3)


func _test_face_persistence() -> void:
	var gs := _fresh_gs("baixike", 30)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	fs.call("begin_face_change", "shi_mian_zhe")
	fs.call("tick", 1.2)
	var dict: Dictionary = fs.call("to_dict")
	_check("存档含戏谱字段", dict.has("current") and dict.has("benxiang_list"))
	var gs2 := _fresh_gs("baixike", 30)
	var fs2: Variant = gs2.face_system
	fs2.call("from_dict", dict)
	_check("往返当前脸一致", str(fs2.current.get("face_id", "")) == str(fs.current.get("face_id", "")))
	fs2.call("from_dict", {})
	_check("旧档缺字段回落默认", fs2.current.is_empty())
	# 坏值清洗
	fs2.changes_left = 999
	fs2.current = {"benxiang": "", "xifa": ""}
	fs2.call("sanitize")
	_check("坏值次数夹取在安全余量内", int(fs2.changes_left) >= 0 and int(fs2.changes_left) <= 5)
	_check("空配置当前脸被清", fs2.current.is_empty())
	# GameState 层往返
	var wrap: Dictionary = gs.to_dict()
	_check("GameState 存档含 face_state", wrap.has("face_state"))
	var gs3 := _fresh_gs("baixike", 30)
	gs3.from_dict(wrap)
	_check("GameState 往返戏谱保留", not gs3.face_system.current.is_empty())


# ---- E2 吞火戏 ----

func _test_fire_unlock() -> void:
	var gs := _fresh_gs("sijinke", 30)
	var fr: Variant = gs.fire_system
	_check("司烬客未选噬火侧重未解锁", not bool(fr.call("is_unlocked")))
	fr.call("set_focus", "shihuo")
	_check("噬火侧重解锁吞火戏", bool(fr.call("is_unlocked")))


func _test_fire_grain() -> void:
	var gs := _fresh_gs("sijinke", 30)
	var fr: Variant = gs.fire_system
	fr.call("set_focus", "shihuo")
	_check("火粮默认 0", int(fr.grains) == 0)
	_check("噬火火粮上限 7", int(fr.grain_cap()) == 7)
	fr.call("add_grain", 3)
	_check("火粮累加到 3", int(fr.grains) == 3)
	fr.call("add_grain", 5)
	_check("火粮封顶 7", int(fr.grains) == 7)
	_check("扣火粮成功", bool(fr.call("spend_grain", 2)))
	_check("扣后火粮 5", int(fr.grains) == 5)
	_check("超扣失败", not bool(fr.call("spend_grain", 9)))


func _test_fire_collect_ember() -> void:
	var gs := _fresh_gs("sijinke", 30)
	var fr: Variant = gs.fire_system
	fr.call("set_focus", "shihuo")
	var r0: Dictionary = fr.call("collect_ember", "m1_1")
	_check("不可燃敌人拒绝收烬", not bool(r0.get("ok", false)) and str(r0.get("code", "")) == "not_burnable")
	var r1: Dictionary = fr.call("collect_ember", "m1_5")
	_check("可燃敌人收烬成功", bool(r1.get("ok", false)))
	_check("火相固定取自 CSV", str(fr.current.get("phase_name", "")) == "爆")
	var strikes: Array = _dt.get_table("fire_strikes")
	var strike_names: Array = []
	for s in strikes:
		strike_names.append(str(s.get("name", "")))
	_check("杀式取自随机池", strike_names.has(str(fr.current.get("strike_name", ""))))
	var r2: Dictionary = fr.call("collect_ember", "m3_3")
	_check("第二只可燃敌人收烬", bool(r2.get("ok", false)))
	_check("旧火相进烬谱", fr.phase_list.size() == 1)


func _test_fire_furnace() -> void:
	var gs := _fresh_gs("sijinke", 30)
	var fr: Variant = gs.fire_system
	fr.call("set_focus", "shihuo")
	fr.call("reset_battle")
	var r0: Dictionary = fr.call("begin_furnace")
	_check("无火粮拒绝开炉", not bool(r0.get("ok", false)) and str(r0.get("code", "")) == "no_grain")
	fr.call("add_grain", 2)
	_check("开炉次数按等级 3", int(fr.changes_left) == 3)
	var r1: Dictionary = fr.call("begin_furnace")
	_check("火粮充足开炉通过", bool(r1.get("ok", false)))
	_check("开炉扣 1 火粮", int(fr.grains) == 1)
	_check("开炉扣 1 次数", int(fr.changes_left) == 2)
	_check("开炉前摇进行中", bool(fr.call("has_active_windup")))
	fr.call("tick", 1.2)
	_check("前摇走完结束", not bool(fr.call("has_active_windup")))


func _test_fire_interrupt_refund() -> void:
	var gs := _fresh_gs("sijinke", 20)
	var fr: Variant = gs.fire_system
	fr.call("set_focus", "shihuo")
	fr.call("reset_battle")
	fr.call("add_grain", 1)
	fr.call("begin_furnace")
	_check("打断前火粮 0", int(fr.grains) == 0)
	var ok: bool = bool(fr.call("interrupt_windup", "受击"))
	_check("打断开炉前摇", ok)
	_check("打断返还火粮", int(fr.grains) == 1)
	_check("打断返还次数", int(fr.changes_left) == 2)


func _test_fire_huilu_refund() -> void:
	var gs := _fresh_gs("sijinke", 30)
	var fr: Variant = gs.fire_system
	fr.call("set_focus", "shihuo")
	fr.stage = "huilu"
	fr.call("reset_battle")
	_check("回炉返还次数 2", int(fr.huilu_refunds_left) == 2)
	fr.call("notify_target_killed")
	_check("击杀回执返还 1 次", int(fr.huilu_refunds_left) == 1)
	fr.call("notify_target_killed")
	_check("第二次返还后剩余 0", int(fr.huilu_refunds_left) == 0)
	var grains_before := int(fr.grains)
	fr.call("notify_target_killed")
	_check("返还次数封顶不再返", int(fr.huilu_refunds_left) == 0 and int(fr.grains) == grains_before)


func _test_fire_persistence() -> void:
	var gs := _fresh_gs("sijinke", 30)
	var fr: Variant = gs.fire_system
	fr.call("set_focus", "shihuo")
	fr.call("reset_battle")
	fr.call("add_grain", 3)
	fr.call("collect_ember", "m1_5")
	var dict: Dictionary = fr.call("to_dict")
	_check("存档含火粮/烬谱", dict.has("grains") and dict.has("current"))
	var gs2 := _fresh_gs("sijinke", 30)
	var fr2: Variant = gs2.fire_system
	fr2.call("from_dict", dict)
	_check("往返火粮一致", int(fr2.grains) == 3)
	_check("往返烬谱一致", str(fr2.current.get("phase_id", "")) == str(fr.current.get("phase_id", "")))
	fr2.call("from_dict", {})
	_check("旧档缺字段回落默认", fr2.current.is_empty() and int(fr2.grains) == 0)
	fr2.grains = 99
	fr2.call("sanitize")
	_check("坏值火粮夹取上限", int(fr2.grains) == 5)
	var wrap: Dictionary = gs.to_dict()
	_check("GameState 存档含 fire_state", wrap.has("fire_state"))


func _test_battle_hooks() -> void:
	_check("换脸动作已注册", InputMap.has_action("face_change"))
	_check("开炉动作已注册", InputMap.has_action("fire_furnace"))
	_check("临时位 1 已注册", InputMap.has_action("guest_slot_1"))
	_check("临时位 2 已注册", InputMap.has_action("guest_slot_2"))
	_check("临时位 3 已注册", InputMap.has_action("guest_slot_3"))
	var gs := root.get_node_or_null("GameState")
	if gs == null:
		gs = _fresh_gs("baixike", 30)
	_check("GameState 挂接 face_system", gs.get("face_system") != null)
	_check("GameState 挂接 fire_system", gs.get("fire_system") != null)
	var face_name: String = _dt.call("t", "hud.guest.face", "")
	var fire_name: String = _dt.call("t", "hud.guest.fire", "")
	_check("客座状态本地化键存在", face_name != "" and fire_name != "")


# ---- 清明资源（v1.11 §6.4）----

func _test_sanity_resource() -> void:
	var gs := _fresh_gs("jianxiu", 1)
	_check("清明初始 100", int(round(gs.sanity)) == 100)
	_check("基础职业清明上限 100", int(gs.sanity_max()) == 100)
	gs.add_sanity(30)
	_check("清明加成后 100 封顶", int(round(gs.sanity)) == 100)
	_check("扣清明成功", bool(gs.spend_sanity(20)))
	_check("扣后清明 80", int(round(gs.sanity)) == 80)
	_check("超扣清明失败", not bool(gs.spend_sanity(999)))
	var gsb := _fresh_gs("baixike", 30)
	_check("百戏客清明上限 125", int(gsb.sanity_max()) == 125)


func _test_sanity_gate_and_refund() -> void:
	var gs := _fresh_gs("baixike", 30)
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	# 清明 19：低于 20 拒绝换脸
	gs.sanity = 19.0
	var r_low: Dictionary = fs.call("begin_face_change", "shi_mian_zhe")
	_check("清明 <20 拒绝换脸", not bool(r_low.get("ok", false)) and str(r_low.get("code", "")) == "low_sanity")
	_check("拒绝未扣清明", int(round(gs.sanity)) == 19)
	# 边界 20：允许换脸，扣 10 清明
	gs.sanity = 20.0
	var r_ok: Dictionary = fs.call("begin_face_change", "shi_mian_zhe")
	_check("清明恰好 20 允许换脸", bool(r_ok.get("ok", false)))
	_check("换脸扣 10 清明", int(round(gs.sanity)) == 10)
	# 打断前摇：返还次数与清明
	var ok: bool = bool(fs.call("interrupt_windup", "受击"))
	_check("打断前摇成功", ok)
	_check("打断返还清明 10", int(round(gs.sanity)) == 20)
	_check("打断返还次数", int(fs.changes_left) == 3)


func _test_sanity_persistence() -> void:
	var gs := _fresh_gs("baixike", 30)
	gs.spend_sanity(27)
	_check("扣后清明 73", int(round(gs.sanity)) == 73)
	var wrap: Dictionary = gs.to_dict()
	_check("存档含清明字段", wrap.has("sanity"))
	var gs2 := _fresh_gs("baixike", 30)
	gs2.from_dict(wrap)
	_check("往返清明一致", int(round(gs2.sanity)) == 73)
	# 旧档缺 sanity 键：回落默认 100
	var gs4 := _fresh_gs("baixike", 30)
	gs4.from_dict({"sect": "baixike"})
	_check("缺 sanity 键清明回落 100", int(round(gs4.sanity)) == 100)
	# 坏值清洗
	var gs3 := _fresh_gs("baixike", 30)
	gs3.sanity = 999.0
	gs3.sanitize()
	_check("坏值清明夹取在 0..上限", int(round(gs3.sanity)) >= 0 and gs3.sanity <= gs3.sanity_max())


# ---- 司烬客侧重与火粮上限 ----

func _test_fire_focus_cap() -> void:
	var gs := _fresh_gs("sijinke", 30)
	var fr: Variant = gs.fire_system
	_check("未选侧重火粮上限 5", int(fr.grain_cap()) == 5)
	fr.call("set_focus", "shihuo")
	_check("噬火侧重火粮上限 7", int(fr.grain_cap()) == 7)
	fr.call("add_grain", 7)
	_check("噬火火粮攒满 7", int(fr.grains) == 7)
	# 切回非噬火：超出新上限立即夹到 5（不返还、不保留超额）
	fr.call("set_focus", "nuanjin")
	_check("切换侧重后超限收敛到 5", int(fr.grains) == 5)
	_check("暖烬侧重火粮上限 5", int(fr.grain_cap()) == 5)
	fr.call("set_focus", "jinyu")
	_check("烬域侧重火粮上限 5", int(fr.grain_cap()) == 5)


func _test_fire_focus_persistence() -> void:
	var gs := _fresh_gs("sijinke", 30)
	var fr: Variant = gs.fire_system
	fr.call("set_focus", "shihuo")
	fr.call("add_grain", 6)
	var dict: Dictionary = fr.call("to_dict")
	_check("存档含侧重字段", dict.has("focus"))
	var gs2 := _fresh_gs("sijinke", 30)
	var fr2: Variant = gs2.fire_system
	fr2.call("from_dict", dict)
	_check("往返侧重保留为噬火", str(fr2.focus) == "shihuo")
	_check("往返火粮一致", int(fr2.grains) == 6)
	# 非法侧重容错
	fr2.focus = "xyz"
	fr2.call("sanitize")
	_check("非法侧重清洗为空", str(fr2.focus) == "")
	var gs3 := _fresh_gs("sijinke", 30)
	var fr3: Variant = gs3.fire_system
	fr3.call("from_dict", {"focus": "xyz", "grains": 8})
	_check("旧档非法侧重回落空", str(fr3.focus) == "")
	_check("旧档火粮按新上限夹取", int(fr3.grains) == 5)
