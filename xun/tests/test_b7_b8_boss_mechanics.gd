## b7 梦外大将 / b8 上一世的自己 专属机制测试（headless）
## 覆盖：三阶段阈值（66/33）；b7 刀路弹幕生成/命中/侧移闪避、斥候与落脚点缩减、
## 压祟句禁撕隙、三阶段三抢点与眼形核心破坏通关；b8 镜像流派技能、四派轮换/残酿全开/缩圈、
## 十六式轮番与拆招回执、压祟句禁复制、封坛天门问答钩子；area_07/area_08 封印入口链路；
## 存档往返与坏档容错；新机制 CSV 与四语本地化齐全。
## 运行：$G --headless --path . --script res://tests/test_b7_b8_boss_mechanics.gd

extends SceneTree

var _pass := 0
var _fail := 0
var _dt: Node = null
var _main: Node = null
var _world: Node = null
var _player: Node = null
var _battle_configs: Array = []

const NEW_KEYS: Array[String] = [
	"boss.special.b7.name", "boss.special.b8.name", "boss.special.b7.scout",
	"boss.special.b7.foothold", "boss.special.b7.eye_core", "boss.special.b7.blade_path",
	"boss.special.b8.mirror", "boss.special.b8.volley", "boss.special.b8.gate_question",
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
	_test_b8_mirror()
	_test_b8_phase2()
	_test_b8_volley()
	_test_b8_press_lock()
	_test_b8_gate_hook()
	_test_data_mapping()
	_test_roundtrip_bad_save()
	_test_localization()
	await _world_link_test()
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
	# 命中：沿刀路中线；闪避：侧移出判定宽度
	var center := (blade.get("pos", Vector2.ZERO) as Vector2) + (blade.get("dir", Vector2.RIGHT) as Vector2) * 400.0
	var side := center + Vector2(0.0, float(blade.get("width", 46.0)))
	_check("刀路中线命中", bool(t.call("blade_hit_test", blade, center)))
	_check("侧移出宽度记为闪避", not bool(t.call("blade_hit_test", blade, side)))
	# 第二个周期再出一刀
	t.call("tick", 3.1, 90.0)
	_check("b7 第二周期再出刀路", (t.call("drain_blades") as Array).size() == 1)


# ————————————————————————————— b7 二阶段斥候/落脚点 —————————————————————————————

func _test_b7_scouts_footholds() -> void:
	var t := _ctl("b7")
	_check("b7 初始落脚点读 CSV 6", int(t.footholds) == 6)
	t.call("tick", 0.1, 50.0)  # 进二阶段
	t.call("tick", 6.1, 50.0)
	_check("撕隙后落脚点减少", int(t.footholds) == 5)
	var scouts: Array = t.call("drain_scouts")
	_check("撕隙放出梦外斥候", scouts.size() == 1 and str(scouts[0]) == "mengwai_chihou")
	# 多轮撕隙，落脚点保底 2 块
	for _i in range(8):
		t.call("tick", 6.1, 50.0)
		t.call("drain_scouts")
	_check("落脚点保底 2 块", int(t.footholds) == 2)
	t.call("notify_scout_killed")
	t.call("notify_scout_killed")
	_check("斥候击杀计数 2", int(t.scout_kills) == 2)


# ————————————————————————————— b7 压祟句锁 —————————————————————————————

func _test_b7_press_lock() -> void:
	var t := _ctl("b7")
	t.call("tick", 0.1, 50.0)
	t.call("apply_press_lock")
	_check("压祟句期间禁撕隙", not bool(t.call("can_rift_drag")))
	var before: int = int(t.footholds)
	t.call("tick", 6.1, 50.0)
	_check("锁定期落脚点不被拉走", int(t.footholds) == before)
	_check("锁定期不放斥候", (t.call("drain_scouts") as Array).is_empty())
	t.call("tick", 5.1, 50.0)
	_check("5 秒后解除撕隙锁", bool(t.call("can_rift_drag")))


# ————————————————————————————— b7 三阶段抢点/眼核 —————————————————————————————

func _test_b7_grab_core() -> void:
	var t := _ctl("b7")
	t.call("tick", 0.1, 20.0)  # 进三阶段
	_check("未抢点前核心未暴露", not bool(t.call("core_exposed")))
	_check("核心未暴露时不可击碎", not bool(t.call("damage_eye_core")))
	_check("抢点 1 次未满", not bool(t.call("grab_point")))
	_check("抢点 2 次未满", not bool(t.call("grab_point")))
	_check("抢点 3 次核心暴露", bool(t.call("grab_point")))
	_check("抢点计数 3", int(t.grabbed_points) == 3)
	_check("核心层数读 CSV 3", int(t.eye_core_hp) == 3)
	t.call("damage_eye_core")
	t.call("damage_eye_core")
	_check("击碎两层核心未破", not bool(t.eye_core_broken))
	t.call("damage_eye_core")
	_check("第三层击碎后核心破碎通关", bool(t.eye_core_broken))
	_check("核心破碎后再击无效", not bool(t.call("damage_eye_core")))


# ————————————————————————————— b8 一阶段镜像 —————————————————————————————

func _test_b8_mirror() -> void:
	var t := _ctl("b8")
	_check("b8 开场一阶段", int(t.phase) == 1)
	var snap := {"sect": "jianxiu", "skills": ["jianxiu_a1", "jianxiu_a2"], "wines": ["zhuojiu"]}
	t.call("tick", 0.1, 90.0, snap)
	_check("b8 镜像玩家流派", str(t.mirrored_sect) == "jianxiu")
	_check("b8 镜像已装备技能", (t.mirrored_skills as Array).size() == 2)
	_check("镜像开启", bool(t.mirror_enabled))
	t.call("tick", 0.1, 60.0)
	_check("b8 60% 以下进二阶段", int(t.phase) == 2)
	t.call("tick", 0.1, 30.0)
	_check("b8 30% 以下进三阶段", int(t.phase) == 3)


# ————————————————————————————— b8 二阶段轮换/残酿/缩圈 —————————————————————————————

func _test_b8_phase2() -> void:
	var t := _ctl("b8")
	t.call("tick", 0.1, 50.0)  # 二阶段
	var sects: Array = ["jianxiu", "jiuxiu", "tixiu", "pangmen"]
	t.call("tick", 8.1, 50.0)
	var first_sect := str(t.current_swapped_sect)
	_check("轮换后流派属基础四派", sects.has(first_sect))
	t.call("tick", 8.1, 50.0)
	_check("流派继续轮换", str(t.current_swapped_sect) != first_sect)
	_check("四种残酿能力全开", (t.open_wines as Array).size() == 4)
	var stage0: int = int(t.shrink_stage())
	t.call("tick", 10.1, 50.0)
	_check("场地按周期缩圈", int(t.shrink_stage()) == stage0 + 1)


# ————————————————————————————— b8 三阶段十六式 —————————————————————————————

func _test_b8_volley() -> void:
	var t := _ctl("b8")
	_check("十六式总数读 CSV 16", int(t.call("mech_param", "volley_total", "value", 0)) == 16)
	t.call("tick", 0.1, 20.0)  # 三阶段
	for _i in range(16):
		t.call("tick", 1.7, 20.0)
	_check("十六式轮番轰完", int(t.volley_index) == 16)
	t.call("notify_volley_disarmed")
	t.call("notify_volley_disarmed")
	t.call("notify_volley_disarmed")
	_check("拆招回执计数 3", int(t.volley_disarmed) == 3)


# ————————————————————————————— b8 压祟句禁复制 —————————————————————————————

func _test_b8_press_lock() -> void:
	var t := _ctl("b8")
	t.call("apply_press_lock")
	_check("压祟句期间禁复制", not bool(t.call("mirror_allowed")))
	var snap := {"sect": "jiuxiu", "skills": ["jiuxiu_a1"], "wines": []}
	t.call("tick", 0.1, 90.0, snap)
	_check("锁定期镜像关闭", not bool(t.mirror_enabled))
	_check("锁定期不复制流派", str(t.mirrored_sect) == "")
	t.call("tick", 5.1, 90.0, snap)
	_check("5 秒后恢复复制", bool(t.call("mirror_allowed")))


# ————————————————————————————— b8 封坛问答钩子 —————————————————————————————

func _test_b8_gate_hook() -> void:
	var t := _ctl("b8")
	t.call("notify_boss_defeated")
	_check("b8 封坛后挂天门问答标记", bool(t.gate_question_pending))
	var t7 := _ctl("b7")
	t7.call("notify_boss_defeated")
	_check("b7 不挂天门问答标记", not bool(t7.gate_question_pending))


# ————————————————————————————— 数据映射 —————————————————————————————

func _test_data_mapping() -> void:
	var a7: Dictionary = _dt.get_row("areas", "area_07", "area_id")
	var a8: Dictionary = _dt.get_row("areas", "area_08", "area_id")
	_check("area_07 映射 b7", str(a7.get("boss_id", "")) == "b7")
	_check("area_07 主祟 G7", str(a7.get("ghost_id", "")) == "G7")
	_check("area_08 映射 b8", str(a8.get("boss_id", "")) == "b8")
	_check("area_08 主祟 G8", str(a8.get("ghost_id", "")) == "G8")
	var b7: Dictionary = _dt.get_row("bosses", "b7", "id")
	var b8: Dictionary = _dt.get_row("bosses", "b8", "id")
	_check("b7 属第 7 章", int(b7.get("chapter", 0)) == 7)
	_check("b8 属第 8 章", int(b8.get("chapter", 0)) == 8)
	_check("b7 规则锁 R7-03", str(b7.get("rule_id", "")) == "R7-03")
	_check("b8 规则锁 R8-01", str(b8.get("rule_id", "")) == "R8-01")
	var g7: Dictionary = _dt.find_row("ghosts", "chapter", "7")
	var g8: Dictionary = _dt.find_row("ghosts", "chapter", "8")
	_check("G7 压祟句禁撕隙效果", str(g7.get("press_effect", "")) == "boss7_no_rift_drag_5s")
	_check("G8 压祟句禁复制效果", str(g8.get("press_effect", "")) == "boss8_no_copy_style_5s")
	# 新机制表覆盖 b7/b8
	var rows: Array = _dt.get_table("boss_special_mech")
	var b7_rows := rows.filter(func(r): return str(r.get("boss_id", "")) == "b7")
	var b8_rows := rows.filter(func(r): return str(r.get("boss_id", "")) == "b8")
	_check("机制表 b7 参数齐全（10 行）", b7_rows.size() == 10)
	_check("机制表 b8 参数齐全（8 行）", b8_rows.size() == 8)


# ————————————————————————————— 存档往返 / 坏档容错 —————————————————————————————

func _test_roundtrip_bad_save() -> void:
	var t := _ctl("b7")
	t.call("tick", 0.1, 20.0)
	t.call("grab_point")
	t.call("notify_scout_killed")
	var snap: Dictionary = t.to_dict()
	var fresh := _ctl("b7")
	fresh.from_dict(snap)
	_check("b7 往返抢点保留", int(fresh.grabbed_points) == 1)
	_check("b7 往返斥候击杀保留", int(fresh.scout_kills) == 1)
	_check("b7 往返阶段保留", int(fresh.phase) == 3)
	var t8 := _ctl("b8")
	t8.from_dict({"mirror_lock": 3.0, "volley_index": 9, "gate_question_pending": true})
	_check("b8 往返 volley 索引", int(t8.volley_index) == 9)
	_check("b8 往返问答标记", bool(t8.gate_question_pending))
	# 坏档：类型错/空串不崩，回落默认值
	var bad := _ctl("b7")
	bad.from_dict({"footholds": "bad", "eye_core_hp": null, "mirror_lock": "x", "phase": 99})
	_check("坏档落脚点回落默认", int(bad.footholds) == 6)
	_check("坏档阶段钳制到 3", int(bad.phase) == 3)
	var empty := _ctl("b8")
	empty.from_dict({})
	_check("空字典往返不崩", int(empty.volley_index) == 0)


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
	for area in ["area_07", "area_08"]:
		_world.call("switch_area", area)
		await create_timer(0.2).timeout
		var seal := _find_seal()
		var expect_boss := "b7" if area == "area_07" else "b8"
		_check("%s 存在主祟封印入口" % area, not seal.is_empty())
		_check("%s 封印指向 %s" % [area, expect_boss], str(seal.get("boss_id", "")) == expect_boss)
		if seal.is_empty():
			continue
		if _player != null:
			_player.global_position = seal["pos"] + Vector2(12.0, 12.0)
		_world.call("interact")
		await create_timer(0.2).timeout
		var last: Dictionary = _battle_configs[-1] if not _battle_configs.is_empty() else {}
		_check("%s 战斗回执带 boss=%s" % [area, expect_boss], str(last.get("boss", "")) == expect_boss)
		_check("%s 回执 area_id 一致" % area, str(last.get("area_id", "")) == area)


func _on_battle_requested(config: Dictionary) -> void:
	_battle_configs.append(config.duplicate(true))


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
