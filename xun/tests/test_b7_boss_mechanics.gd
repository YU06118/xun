## b7 梦外大将专属三阶段机制测试（headless）
## 覆盖：三阶段阈值（66/33）；一阶段刀路生成 / 命中 / 侧移闪避；二阶段斥候生成 / 地形拉走 /
## 落脚点减少 / 清斥候；三阶段抢点 3 次计数与大招三 / 客座第 5 章大招合格口径；眼形核心打碎→封坛；
## 压祟句 5 秒禁拉地形；存档往返与坏档容错；area_07 封印入口触发链；新机制 CSV 与四语本地化齐全。
## 运行：$G --headless --path . --script res://tests/test_b7_boss_mechanics.gd

extends SceneTree

var _pass := 0
var _fail := 0
var _dt: Node = null
var _main: Node = null
var _world: Node = null
var _player: Node = null
var _battle_configs: Array = []
var _battle_results: Array = []

const NEW_KEYS: Array[String] = [
	"boss.special.b7.name", "boss.special.b7.scout", "boss.special.b7.foothold",
	"boss.special.b7.eye_core", "boss.special.b7.blade_path",
	"world.boss_seal.hint", "world.boss_seal.sealed",
]


func _initialize() -> void:
	_dt = root.get_node_or_null("DataTables")
	if _dt == null:
		_dt = load("res://scripts/autoload/data_tables.gd").new()
		root.add_child(_dt)
	_run.call_deferred()


func _run() -> void:
	_test_b7_phases()
	_test_b7_blade_paths()
	_test_b7_scouts_footholds()
	_test_b7_press_lock()
	_test_b7_grab_core()
	_test_qualification_data()
	_test_roundtrip_bad_save()
	_test_data_mapping()
	_test_localization()
	await _world_link_test()
	await _battle_layer_seal_test()
	_finish()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _ctl(id: String) -> RefCounted:
	var c: RefCounted = load("res://scripts/systems/boss_special_mechanics.gd").new()
	c.configure(id, _dt)
	return c


# ————————————————————————————— b7 阶段阈值 —————————————————————————————

func _test_b7_phases() -> void:
	var t := _ctl("b7")
	_check("b7 开场一阶段", int(t.phase) == 1)
	_check("b7 阶段二阈值读 CSV 66", absf(float(t.phase2_pct) - 66.0) < 0.01)
	_check("b7 阶段三阈值读 CSV 33", absf(float(t.phase3_pct) - 33.0) < 0.01)
	t.call("tick", 0.1, 65.0)
	_check("b7 65% 以下进二阶段", int(t.phase) == 2)
	t.call("tick", 0.1, 32.0)
	_check("b7 32% 以下进三阶段", int(t.phase) == 3)
	t.call("tick", 0.1, 90.0)
	_check("b7 血量回到 90% 回一阶段", int(t.phase) == 1)


# ————————————————————————————— b7 一阶段刀路 —————————————————————————————

func _test_b7_blade_paths() -> void:
	var t := _ctl("b7")
	t.call("tick", 0.1, 90.0)
	var first: Array = t.call("drain_blades")
	_check("b7 开场未到周期不放刀路", first.is_empty())
	t.call("tick", 3.1, 90.0)
	var blades: Array = t.call("drain_blades")
	_check("b7 一个刀路周期后生成刀路", blades.size() == 1)
	var blade: Dictionary = blades[0]
	_check("刀路带方向/宽度/纵深", blade.has("dir") and blade.has("width") and blade.has("reach"))
	_check("刀路宽度读 CSV 46", absf(float(blade.get("width", 0.0)) - 46.0) < 0.01)
	# 命中：沿刀路中线；闪避：侧移出判定宽度；纵深外不命中
	var center := (blade.get("pos", Vector2.ZERO) as Vector2) + (blade.get("dir", Vector2.RIGHT) as Vector2) * 400.0
	var side := center + Vector2(0.0, float(blade.get("width", 46.0)))
	var beyond := center + (blade.get("dir", Vector2.RIGHT) as Vector2) * 1600.0
	_check("刀路中线命中", bool(t.call("blade_hit_test", blade, center)))
	_check("侧移出宽度记为闪避", not bool(t.call("blade_hit_test", blade, side)))
	_check("纵深尽头之外不命中", not bool(t.call("blade_hit_test", blade, beyond)))
	# 第二个周期再出一刀
	t.call("tick", 3.1, 90.0)
	_check("b7 第二周期再出刀路", (t.call("drain_blades") as Array).size() == 1)


# ————————————————————————————— b7 二阶段斥候 / 落脚点 —————————————————————————————

func _test_b7_scouts_footholds() -> void:
	var t := _ctl("b7")
	_check("b7 初始落脚点读 CSV 6", int(t.footholds) == 6)
	t.call("tick", 0.1, 50.0)  # 进二阶段
	_check("50% 进二阶段", int(t.phase) == 2)
	t.call("tick", 6.1, 50.0)
	_check("撕隙后落脚点减少 1 块", int(t.footholds) == 5)
	var scouts: Array = t.call("drain_scouts")
	_check("撕隙放出梦外斥候", scouts.size() == 1 and str(scouts[0]) == "mengwai_chihou")
	# 二阶段不再出一阶段刀路
	_check("二阶段不出刀路", (t.call("drain_blades") as Array).is_empty())
	# 多轮撕隙，落脚点保底 2 块
	for _i in range(8):
		t.call("tick", 6.1, 50.0)
		t.call("drain_scouts")
	_check("落脚点保底 2 块", int(t.footholds) == 2)
	t.call("notify_scout_killed")
	t.call("notify_scout_killed")
	_check("斥候击杀计数 2", int(t.scout_kills) == 2)
	# 保底后再撕隙不再拉走落脚点，但仍放斥候
	var before: int = int(t.footholds)
	t.call("tick", 6.1, 50.0)
	_check("保底后落脚点不再减少", int(t.footholds) == before)
	_check("保底后撕隙仍放斥候", (t.call("drain_scouts") as Array).size() == 1)


# ————————————————————————————— b7 压祟句锁 —————————————————————————————

func _test_b7_press_lock() -> void:
	var t := _ctl("b7")
	t.call("tick", 0.1, 50.0)
	t.call("apply_press_lock")
	_check("压祟句时长读 CSV 5 秒", absf(float(t.rift_drag_disabled) - 5.0) < 0.01)
	_check("压祟句期间禁撕隙", not bool(t.call("can_rift_drag")))
	# 锁定期内推进 2 秒：落脚点不动、不放斥候
	t.call("tick", 2.0, 50.0)
	_check("锁定期落脚点不被拉走", int(t.footholds) == 6)
	_check("锁定期不放斥候", (t.call("drain_scouts") as Array).is_empty())
	_check("2 秒后仍在锁定期", not bool(t.call("can_rift_drag")))
	# 再推进 3.1 秒，锁到期解除
	t.call("tick", 3.1, 50.0)
	_check("5 秒后解除撕隙锁", bool(t.call("can_rift_drag")))
	t.call("tick", 6.1, 50.0)
	_check("解锁后下一拍恢复撕隙拉走落脚点", int(t.footholds) == 5)
	_check("解锁后下一拍放出斥候", (t.call("drain_scouts") as Array).size() == 1)


# ————————————————————————————— b7 三阶段抢点 / 眼核 —————————————————————————————

func _test_b7_grab_core() -> void:
	var t := _ctl("b7")
	t.call("tick", 0.1, 20.0)  # 进三阶段
	_check("三阶段开场", int(t.phase) == 3)
	_check("未抢点前核心未暴露", not bool(t.call("core_exposed")))
	_check("核心未暴露时不可击碎", not bool(t.call("damage_eye_core")))
	_check("无效大招不计抢点", not bool(t.call("grab_point", false)))
	_check("无效大招不占计数", int(t.grabbed_points) == 0)
	_check("抢点 1 次未满", not bool(t.call("grab_point", true)))
	_check("抢点 2 次未满", not bool(t.call("grab_point", true)))
	_check("抢点 3 次核心暴露", bool(t.call("grab_point", true)))
	_check("抢点计数 3", int(t.grabbed_points) == 3)
	_check("核心层数读 CSV 3", int(t.eye_core_hp) == 3)
	t.call("damage_eye_core")
	t.call("damage_eye_core")
	_check("击碎两层核心未破", not bool(t.eye_core_broken))
	t.call("damage_eye_core")
	_check("第三层击碎后核心破碎通关", bool(t.eye_core_broken))
	_check("核心破碎即封坛成功", bool(t.sealed))
	_check("核心破碎后再击无效", not bool(t.call("damage_eye_core")))


# ———————————————————— 抢点合格口径（对照 skills/classes 表） ————————————————————

func _skill_row(sid: String) -> Dictionary:
	return _dt.get_row("skills", sid, "id")


func _test_qualification_data() -> void:
	var jx_u3 := _skill_row("jx_u3")
	_check("剑修大招三在第 7 章解锁", _dt.to_int(jx_u3.get("unlock_chapter", 0), 0) == 7 and str(jx_u3.get("class", "")) == "jianxiu")
	var jx_u1 := _skill_row("jx_u1")
	_check("剑修大招一（第 5 章）非大招三", _dt.to_int(jx_u1.get("unlock_chapter", 0), 0) == 5)
	var sk_u1 := _skill_row("sk_u1")
	_check("司烬客客座第 5 章大招在表", str(sk_u1.get("class", "")) == "sijinke" and _dt.to_int(sk_u1.get("unlock_chapter", 0), 0) == 5)
	var bx_u1 := _skill_row("bx_u1")
	_check("百戏客客座第 5 章大招在表", str(bx_u1.get("class", "")) == "baixike" and _dt.to_int(bx_u1.get("unlock_chapter", 0), 0) == 5)
	var pm_u1 := _skill_row("pm_u1")
	_check("旁门大招一（基础流派第 5 章）非大招三", str(pm_u1.get("class", "")) == "pangmen" and _dt.to_int(pm_u1.get("unlock_chapter", 0), 0) == 5)
	# 控制器侧：三阶段外抢点无效
	var t := _ctl("b7")
	t.call("tick", 0.1, 50.0)
	_check("二阶段抢点回执无效", not bool(t.call("grab_point", true)))


# ————————————————————————————— 存档往返 / 坏档容错 —————————————————————————————

func _test_roundtrip_bad_save() -> void:
	var t := _ctl("b7")
	t.call("tick", 0.1, 20.0)
	t.call("grab_point", true)
	t.call("notify_scout_killed")
	var snap: Dictionary = t.to_dict()
	var fresh := _ctl("b7")
	fresh.from_dict(snap)
	_check("b7 往返抢点保留", int(fresh.grabbed_points) == 1)
	_check("b7 往返斥候击杀保留", int(fresh.scout_kills) == 1)
	_check("b7 往返阶段保留", int(fresh.phase) == 3)
	_check("b7 往返落脚点保留", int(fresh.footholds) == 6)
	_check("b7 往返封坛标记保留", bool(fresh.sealed) == bool(t.sealed))
	# 坏档：类型错 / 空串 / 越界阶段不崩，回落默认值
	var bad := _ctl("b7")
	bad.from_dict({"footholds": "bad", "eye_core_hp": null, "rift_drag_disabled": "x", "phase": 99})
	_check("坏档落脚点回落默认 6", int(bad.footholds) == 6)
	_check("坏档阶段钳制到 3", int(bad.phase) == 3)
	var empty := _ctl("b7")
	empty.from_dict({})
	_check("空字典往返不崩", int(empty.grabbed_points) == 0 and int(empty.phase) == 1)


# ————————————————————————————— 数据映射 —————————————————————————————

func _test_data_mapping() -> void:
	var a7: Dictionary = _dt.get_row("areas", "area_07", "area_id")
	_check("area_07 映射 b7", str(a7.get("boss_id", "")) == "b7")
	_check("area_07 主祟 G7", str(a7.get("ghost_id", "")) == "G7")
	var b7: Dictionary = _dt.get_row("bosses", "b7", "id")
	_check("b7 属第 7 章", int(b7.get("chapter", 0)) == 7)
	_check("b7 规则锁 R7-03", str(b7.get("rule_id", "")) == "R7-03")
	var g7: Dictionary = _dt.find_row("ghosts", "chapter", "7")
	_check("G7 压祟句含 b7 禁撕隙效果（并挂 b7h 5 秒锁）", str(g7.get("press_effect", "")).contains("boss7_no_rift_drag_5s") and str(g7.get("press_effect", "")).contains("boss7_no_vanish_summon_5s"))
	_check("b7 主材掉落 id 在 loot 表", _dt.get_row("loot", "mengwai_suanpian", "id").size() > 0)
	_check("概率法宝天外铁 id 在 loot 表", _dt.get_row("loot", "tianwai_tie", "id").size() > 0)
	var rows: Array = _dt.get_table("boss_b7_mech")
	var b7_rows := rows.filter(func(r): return str(r.get("boss_id", "")) == "b7")
	_check("机制表 b7 参数齐全（10 行）", b7_rows.size() == 10)
	var mechanic_ok := true
	for r in b7_rows:
		if str(r.get("mechanic", "")) == "":
			mechanic_ok = false
	_check("机制表每行招式键非空", mechanic_ok)


# ————————————————————————————— 本地化齐全 —————————————————————————————

func _read_locale(fname: String) -> Dictionary:
	var map := {}
	var path := "res://data/localization/" + fname
	if not FileAccess.file_exists(path):
		return map
	var fa := FileAccess.open(path, FileAccess.READ)
	var text := fa.get_as_text()
	fa.close()
	var first := true
	for line in text.split("\n"):
		if first:
			first = false
			continue
		var trimmed := line.strip_edges()
		if trimmed == "":
			continue
		var cells := trimmed.split(",", true, 2)
		if cells.size() >= 2:
			map[cells[0].strip_edges()] = cells[1].strip_edges()
	return map


func _test_localization() -> void:
	for lang in ["zh_CN.csv", "en_US.csv", "ja_JP.csv", "zh_TW.csv"]:
		var m := _read_locale(lang)
		for k in NEW_KEYS:
			_check("%s 含键 %s" % [lang, k], m.has(k) and str(m.get(k, "")) != "")


# ————————————————————————————— 世界入口链路 —————————————————————————————

func _find_seal() -> Dictionary:
	for item in _world.get_interactables():
		if str(item.get("kind", "")) in ["boss_seal", "boss_seal_sealed"]:
			return item
	return {}


func _world_link_test() -> void:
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
	_player = _world.call("get_player")
	# 测试直达第七章：压上前六章主祟封坛位，绕过区域开放闸门
	var gs := root.get_node_or_null("GameState")
	if gs != null:
		for g in ["G1", "G2", "G3", "G4", "G5", "G6"]:
			gs.call("set_sealed", g)
	_world.call("switch_area", "area_07")
	await create_timer(0.2).timeout
	var seal := _find_seal()
	_check("area_07 存在主祟封印入口", not seal.is_empty())
	_check("area_07 封印指向 b7", str(seal.get("boss_id", "")) == "b7")
	if seal.is_empty():
		return
	if _player != null:
		_player.global_position = seal["pos"] + Vector2(12.0, 12.0)
	# FB-019：封印开放门槛——主线已接取 / 规则收录 ≥2 / 探索点 ≥3；未达标前 interact 只给锁定提示
	var qm := root.get_node_or_null("QuestManager")
	if qm != null:
		qm.accept("q1_main")
	var rm := root.get_node_or_null("RuleManager")
	if rm != null:
		rm.collect_rule("R1-01")
		rm.collect_rule("R1-02")
	if gs != null:
		gs.mark_explore("area_07", "fb19_n1")
		gs.mark_explore("area_07", "fb19_n2")
		gs.mark_explore("area_07", "fb19_n3")
	_world.call("interact")
	await create_timer(0.2).timeout
	var last: Dictionary = _battle_configs[-1] if not _battle_configs.is_empty() else {}
	_check("area_07 战斗回执带 boss=b7", str(last.get("boss", "")) == "b7")
	_check("area_07 回执 area_id 一致", str(last.get("area_id", "")) == "area_07")


func _on_battle_requested(config: Dictionary) -> void:
	_battle_configs.append(config.duplicate(true))


func _on_battle_finished(result: Dictionary) -> void:
	_battle_results.append(result.duplicate(true))


# ————————————————————————————— 真实战斗层封坛闭环 —————————————————————————————

func _battle_layer_seal_test() -> void:
	var packed := load("res://scenes/battle/battle.tscn") as PackedScene
	if packed == null:
		_check("battle.tscn 可加载", false)
		return
	# 场景一：三阶段完整闭环（压到三阶段 → 未抢点不胜利 → 抢 3 点暴露 → 打碎核心 → sealed 回执）
	var bm = packed.instantiate()
	root.add_child(bm)
	await process_frame
	bm.battle_finished.connect(_on_battle_finished)
	bm.start_battle({"boss": "b7", "area_id": "area_07"})
	_check("b7 战斗启动", bm.is_active() and not bm.get_enemies().is_empty())
	if bm.get_enemies().is_empty():
		bm.queue_free()
		return
	var boss = bm.get_enemies()[0]
	var ctl = bm.get("_special")
	_check("b7 挂载专属控制器", ctl != null)
	boss.hp = int(boss.max_hp * 0.30)
	bm.call("_tick_special", 0.1)
	_check("血量压至三阶段", int(ctl.phase) == 3)
	# 未抢点前：大额伤害不胜利、核心未暴露、血条不归零
	var before := _battle_results.size()
	bm.call("_deal_player_damage", boss, 9999, Vector2.ZERO)
	_check("未破核心时血条不归零", int(boss.hp) >= 1)
	_check("未抢点前核心未暴露", not bool(ctl.core_exposed()))
	_check("未抢点前不发出胜利回执", _battle_results.size() == before and not bool(ctl.sealed))
	# 抢满 3 点
	for _i in 3:
		ctl.grab_point(true)
	_check("抢满 3 点后核心暴露", bool(ctl.core_exposed()))
	# 前两层眼核：本体不掉血、不封坛
	bm.call("_deal_player_damage", boss, 9999, Vector2.ZERO)
	bm.call("_deal_player_damage", boss, 9999, Vector2.ZERO)
	_check("眼核剩 1 层", int(ctl.eye_core_hp) == 1)
	_check("核心未碎前不封坛", not bool(ctl.sealed))
	_check("眼核未破时本体血条保留", int(boss.hp) >= 1)
	# 第三层击碎核心 → 封坛收束
	bm.call("_deal_player_damage", boss, 9999, Vector2.ZERO)
	_check("核心破碎 sealed=true", bool(ctl.sealed))
	_check("回执带 sealed 且胜利", not _battle_results.is_empty() and bool(_battle_results[-1].get("victory", false)) and bool(_battle_results[-1].get("sealed", false)))
	bm.queue_free()
	await process_frame

	# 场景二：核心未破，血条被压到 1 点也不直接胜利
	var bm2 = packed.instantiate()
	root.add_child(bm2)
	await process_frame
	bm2.battle_finished.connect(_on_battle_finished)
	bm2.start_battle({"boss": "b7", "area_id": "area_07"})
	if bm2.get_enemies().is_empty():
		bm2.queue_free()
		return
	var boss2 = bm2.get_enemies()[0]
	var ctl2 = bm2.get("_special")
	boss2.hp = int(boss2.max_hp * 0.30)
	bm2.call("_tick_special", 0.1)
	boss2.hp = 1
	var before2 := _battle_results.size()
	bm2.call("_deal_player_damage", boss2, 9999, Vector2.ZERO)
	_check("场景二：血条钳在 1 点", int(boss2.hp) == 1)
	_check("场景二：不发出胜利回执", _battle_results.size() == before2 and not bool(ctl2.sealed))
	bm2.queue_free()
	await process_frame


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
