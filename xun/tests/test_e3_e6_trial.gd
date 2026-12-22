## E3 食面者 / E4 食火者 / E5 拆戏人 / E6 熄炉人 测试（headless）
## 覆盖：试炼阶段与饱胀/炉火机制、噎住/胀炉/失衡、吐脸与护盾、饿火回执、
## 拆戏人/熄炉人资源层与克制乘区、技能冷却读 CSV、首版简化模板口径、数据齐全性。
## 运行：$G --headless --path . --script res://tests/test_e3_e6_trial.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _dt: Node = null


func _initialize() -> void:
	_dt = root.get_node_or_null("DataTables")
	if _dt == null:
		_dt = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(_dt)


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


func _trial(id: String) -> RefCounted:
	var t: RefCounted = load("res://scripts/systems/trial_boss.gd").new()
	t.configure(id, _dt)
	return t


func _foe(kind: String) -> RefCounted:
	var f: RefCounted = load("res://scripts/systems/guest_foe.gd").new()
	f.configure(kind, _dt)
	return f


func _run() -> void:
	_test_shimian_phases()
	_test_shimian_bloated_choke()
	_test_shimian_spit_shield()
	_test_shimian_mech_params()
	_test_shihuo_phases()
	_test_shihuo_furnace_burst()
	_test_shihuo_attack_speed()
	_test_shihuo_hungry_fire()
	_test_shihuo_hungry_reset()
	_test_chai_passives()
	_test_chai_resource_skill()
	_test_xi_passives()
	_test_xi_resource_skill()
	_test_data_integrity()


# ---- E3 食面者 ----

func _test_shimian_phases() -> void:
	var t := _trial("shi_mian_zhe")
	_check("食面者一阶段（100%）", int(t.phase) == 1)
	t.call("tick", 0.1, 60.0)
	_check("65% 以下进二阶段", int(t.phase) == 2)
	t.call("tick", 0.1, 25.0)
	_check("30% 以下进三阶段", int(t.phase) == 3)


func _test_shimian_bloated_choke() -> void:
	var t := _trial("shi_mian_zhe")
	t.call("tick", 0.1, 80.0)
	t.call("add_bloated", 3)
	_check("饱胀 3 层攻击 ×1.10", absf(float(t.call("attack_mult")) - 1.10) < 0.001)
	_check("饱胀 3 层受伤 ×1.10", absf(float(t.call("damage_taken_mult")) - 1.10) < 0.001)
	t.call("add_bloated", 2)
	_check("饱胀封顶 5", int(t.bloated) == 5)
	_check("满层触发噎住", str(t.status) == "choke")
	_check("噎住时长 8 秒", absf(float(t.status_timer) - 8.0) < 0.01)
	_check("噎住受伤 ×1.30", absf(float(t.call("damage_taken_mult")) - 1.30) < 0.001)
	_check("噎住滞地", bool(t.call("is_move_locked")))
	var summons: Array = t.call("drain_summons")
	_check("噎住吐 2 个纸扎戏子", summons.size() == 2 and str(summons[0]) == "zhi_za_xizi")
	# 抱脸命中记账
	var t2: RefCounted = _trial("shi_mian_zhe")
	t2.call("tick", 0.1, 60.0)
	var hit: Dictionary = t2.call("notify_grab_hit")
	_check("二阶段抱脸命中 +1 饱胀", bool(hit.get("ok", false)) and int(hit.get("bloated", 0)) == 1)
	# 抱脸被打断失衡
	t2.call("notify_grab_interrupted")
	_check("打断抱脸失衡 3 秒", str(t2.status) == "stagger" and absf(float(t2.status_timer) - 3.0) < 0.01)
	# 噎住结束饱胀清零
	t.call("tick", 8.1, 20.0)
	_check("噎住结束饱胀清零", str(t.status) == "" and int(t.bloated) == 0)


func _test_shimian_spit_shield() -> void:
	var t := _trial("shi_mian_zhe")
	t.call("tick", 0.1, 25.0)
	_check("三阶段吐脸开护盾", bool(t.shielded))
	var summons: Array = t.call("drain_summons")
	_check("吐 3 个纸扎戏子", summons.size() == 3)


func _test_shimian_mech_params() -> void:
	var t := _trial("shi_mian_zhe")
	_check("抱脸周期读 CSV 12 秒", absf(float(t.call("mech_param", "face_grab", "cycle", 0.0)) - 12.0) < 0.01)
	_check("噎住时长读 CSV 8 秒", absf(float(t.call("mech_param", "choke", "duration", 0.0)) - 8.0) < 0.01)
	_check("吐脸数量读 CSV 3 个", int(t.call("mech_param", "spit_face", "count", 0)) == 3)


# ---- E4 食火者 ----

func _test_shihuo_phases() -> void:
	var t := _trial("shi_huo_zhe")
	_check("食火者一阶段（100%）", int(t.phase) == 1)
	t.call("tick", 0.1, 60.0)
	_check("70% 以下进二阶段", int(t.phase) == 2)
	t.call("tick", 0.1, 30.0)
	_check("35% 以下进三阶段", int(t.phase) == 3)


func _test_shihuo_furnace_burst() -> void:
	var t := _trial("shi_huo_zhe")
	t.call("tick", 0.1, 80.0)
	t.call("add_furnace", 5)
	_check("炉火 5 层受伤 ×1.10", absf(float(t.call("damage_taken_mult")) - 1.10) < 0.001)
	t.call("add_furnace", 2)
	_check("炉火封顶 7", int(t.furnace) == 7)
	_check("满层触发胀炉", str(t.status) == "burst")
	_check("胀炉时长 8 秒", absf(float(t.status_timer) - 8.0) < 0.01)
	_check("胀炉受伤 ×1.35", absf(float(t.call("damage_taken_mult")) - 1.35) < 0.001)
	_check("胀炉滞地", bool(t.call("is_move_locked")))
	t.call("tick", 8.1, 20.0)
	_check("胀炉结束炉火清零", str(t.status) == "" and int(t.furnace) == 0)
	var t2: RefCounted = _trial("shi_huo_zhe")
	var hit: Dictionary = t2.call("notify_firewood_hit")
	_check("抱薪命中 +1 炉火", bool(hit.get("ok", false)) and int(hit.get("furnace", 0)) == 1)
	t2.call("notify_firewood_interrupted")
	_check("打断抱薪失衡", str(t2.status) == "stagger")


func _test_shihuo_attack_speed() -> void:
	var t := _trial("shi_huo_zhe")
	t.call("add_furnace", 4)
	_check("炉火每层攻击 ×1.08", absf(float(t.call("attack_mult")) - (1.0 + 0.08 * 4)) < 0.001)
	_check("炉火每层攻速 ×1.05", absf(float(t.call("speed_mult")) - (1.0 + 0.05 * 4)) < 0.001)


func _test_shihuo_hungry_fire() -> void:
	var t := _trial("shi_huo_zhe")
	t.call("tick", 30.1, 80.0)
	var summons: Array = t.call("drain_summons")
	_check("30 秒无吞触发饿火回执", summons.has("__hungry_fire__"))


func _test_shihuo_hungry_reset() -> void:
	var t := _trial("shi_huo_zhe")
	t.call("add_furnace", 1)
	# 吞到火后 29 秒内不触发饿火
	t.call("tick", 29.0, 80.0)
	var s1: Array = t.call("drain_summons")
	_check("吞火后 29 秒内不触发饿火", not s1.has("__hungry_fire__"))
	# 再次抱薪吞火即复位饿火计时
	t.call("notify_firewood_hit")
	t.call("tick", 29.0, 80.0)
	var s2: Array = t.call("drain_summons")
	_check("再次吞火后 29 秒内不触发饿火", not s2.has("__hungry_fire__"))
	# 距上次吞火满 30 秒才触发
	t.call("tick", 1.1, 80.0)
	var s3: Array = t.call("drain_summons")
	_check("满 30 秒未吞触发饿火", s3.has("__hungry_fire__"))


# ---- E5 拆戏人 ----

func _test_chai_passives() -> void:
	var f := _foe("chaixiren")
	_check("拆戏人 performable=0 不可换脸", int(f.call("performable")) == 0)
	_check("纸人类受伤 ×0.85", absf(float(f.call("paper_taken_mult")) - 0.85) < 0.001)
	_check("对纸类造成 ×1.30", absf(float(f.call("paper_dealt_mult")) - 1.30) < 0.001)
	_check("非火系受伤倍率不减免", absf(float(f.call("fire_taken_mult")) - 1.0) < 0.001)


func _test_chai_resource_skill() -> void:
	var f := _foe("chaixiren")
	var r1: Dictionary = f.call("add_resource", 1, "paper")
	_check("纸脸资源叠饱胀", bool(r1.get("ok", false)) and int(f.bloated) == 1)
	var r2: Dictionary = f.call("add_resource", 1, "fire")
	_check("非纸脸不叠饱胀", not bool(r2.get("ok", false)) and str(r2.get("code", "")) == "no_match")
	f.call("add_resource", 4, "paper")
	_check("饱胀封顶 5", int(f.bloated) == 5)
	_check("满层噎住 3 秒", str(f.status) == "choke")
	_check("噎住受伤 ×1.30", absf(float(f.call("damage_taken_mult")) - 1.30) < 0.001)
	f.call("tick", 3.1)
	_check("噎住过期回落 ×1.0", absf(float(f.call("damage_taken_mult")) - 1.0) < 0.001)
	var sup: Dictionary = f.call("suppress")
	_check("撑嗝泄压成功", bool(sup.get("ok", false)) and int(f.bloated) == 3)
	# 技能冷却读 CSV
	_check("cx_a1 冷却 6 秒读表", absf(float(f.call("cooldown_base", "cx_a1")) - 6.0) < 0.01)
	var cast: Dictionary = f.call("cast", "cx_a1", {"target_kind": "paper"})
	_check("抱吞施放成功", bool(cast.get("ok", false)) and str(cast.get("effect", "")) == "grab")
	var gate: Dictionary = f.call("can_cast", "cx_a1")
	_check("冷却中拒绝再放", not bool(gate.get("ok", false)))
	# 大招散场：满 5 层 ×1.50 后噎住
	var f2 := _foe("chaixiren")
	f2.call("add_resource", 5, "paper")
	var ult: Dictionary = f2.call("cast", "cx_u2", {})
	_check("散场大招满层 ×1.50", bool(ult.get("ok", false)) and absf(float(ult.get("bonus", 1.0)) - 1.50) < 0.001)
	_check("散场后噎住", str(f2.status) == "choke")


# ---- E6 熄炉人 ----

func _test_xi_passives() -> void:
	var f := _foe("xiluren")
	_check("熄炉人 performable=0", int(f.call("performable")) == 0)
	_check("火系受伤 ×0.65", absf(float(f.call("fire_taken_mult")) - 0.65) < 0.001)
	_check("纸类受伤不减免", absf(float(f.call("paper_taken_mult")) - 1.0) < 0.001)


func _test_xi_resource_skill() -> void:
	var f := _foe("xiluren")
	var h1: Dictionary = f.call("notify_fire_hit")
	_check("火系命中 +1 炉垢", bool(h1.get("ok", false)) and int(f.grime) == 1)
	var h2: Dictionary = f.call("notify_fire_hit")
	_check("2 秒冷却内不重复叠垢", not bool(h2.get("ok", false)))
	var r: Dictionary = f.call("add_resource", 1, "paper")
	_check("非火资源不叠炉垢", not bool(r.get("ok", false)))
	f.call("tick", 2.1)
	var h3: Dictionary = f.call("notify_fire_hit")
	_check("冷却结束可再叠垢", bool(h3.get("ok", false)))
	f.call("add_resource", 6, "fire")
	_check("炉垢封顶 7", int(f.grime) == 7)
	_check("满层闷炉", str(f.status) == "smother")
	_check("闷炉受伤 ×1.30", absf(float(f.call("damage_taken_mult")) - 1.30) < 0.001)
	f.call("tick", 3.1)
	_check("闷炉过期回落 ×1.0", absf(float(f.call("damage_taken_mult")) - 1.0) < 0.001)
	_check("xl_a1 冷却 6 秒读表", absf(float(f.call("cooldown_base", "xl_a1")) - 6.0) < 0.01)
	var cast: Dictionary = f.call("cast", "xl_a1", {"target_kind": "fire"})
	_check("抱薪施放成功", bool(cast.get("ok", false)) and str(cast.get("effect", "")) == "grab_fire")
	var f2 := _foe("xiluren")
	var ult: Dictionary = f2.call("cast", "xl_u1", {"zone_count": 3})
	_check("熄炉大招得护盾", bool(ult.get("ok", false)) and bool(f2.shield))


# ---- 数据齐全性 ----

func _test_data_integrity() -> void:
	var mech: Array = _dt.get_table("trial_bosses_mech")
	var bosses: Array = _dt.get_table("bosses")
	var classes: Array = _dt.get_table("classes")
	_check("试炼机制表 10 行", mech.size() == 10)
	var has_sm := false
	var has_sh := false
	for m in mech:
		if str(m.get("boss_id", "")) == "shi_mian_zhe":
			has_sm = true
		if str(m.get("boss_id", "")) == "shi_huo_zhe":
			has_sh = true
	_check("机制表含食面者", has_sm)
	_check("机制表含食火者", has_sh)
	var trial_seats := 0
	for b in bosses:
		if str(b.get("seat", "")) == "trial":
			trial_seats += 1
	_check("Boss 表 2 个试炼席位", trial_seats == 2)
	var chai_cls := false
	var xi_cls := false
	for c in classes:
		if str(c.get("id", "")) == "chaixiren":
			chai_cls = true
		if str(c.get("id", "")) == "xiluren":
			xi_cls = true
	_check("职业表含拆戏人", chai_cls)
	_check("职业表含熄炉人", xi_cls)
	var skills: Array = _dt.get_table("skills")
	var chai_active := 0
	var xi_active := 0
	var chai_ult := 0
	var xi_ult := 0
	for s in skills:
		var sid := str(s.get("id", ""))
		if sid.begins_with("cx_a"):
			chai_active += 1
		elif sid.begins_with("xl_a"):
			xi_active += 1
		elif sid.begins_with("cx_u"):
			chai_ult += 1
		elif sid.begins_with("xl_u"):
			xi_ult += 1
	_check("拆戏人 6 主动", chai_active == 6)
	_check("熄炉人 6 主动", xi_active == 6)
	_check("拆戏人 2 大招", chai_ult == 2)
	_check("熄炉人 2 大招", xi_ult == 2)
	var phases: Array = _dt.get_table("fire_phases")
	var strikes: Array = _dt.get_table("fire_strikes")
	_check("火相表 4 行", phases.size() == 4)
	_check("杀式表 4 行", strikes.size() == 4)
	var monsters: Array = _dt.get_table("monsters")
	var paper: Dictionary = {}
	for m in monsters:
		if str(m.get("id", "")) == "zhi_za_xizi":
			paper = m
	_check("纸扎戏子正式行进 monsters 表", not paper.is_empty())
	_check("纸扎戏子 performable=1", int(paper.get("performable", 0)) == 1)
	_check("纸扎戏子 burnable=0", int(paper.get("burnable", 1)) == 0)
	_check("试炼本地化键 食面者", _dt.call("t", "trial.face", "") != "")
	_check("试炼本地化键 食火者", _dt.call("t", "trial.fire", "") != "")
