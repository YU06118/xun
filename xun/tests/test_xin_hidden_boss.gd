## Boss「鑫」（第五章隐藏支线）接入测试（headless）
## 覆盖：数据表（bosses/enemy_tags/areas/achievements/story_nodes/boss_special_mech）；
## 四阶段阈值（100–80 刺剑 / 80–50 长直刀 / 50–0 斩马刀 / 第四阶段锁血收尾）；
## 完美格挡扣 1% 血 + 5 秒僵直；黄符叠层上限 4、二阶段硬化 1 层符台；
## 流血连击 5 刀处决、完美格挡清零；三阶段格挡麻痹 1.5 秒、引雷避雷；
## 第四阶段 7 次死亡计数（前 6 次满血重开、鑫状态保留，第 7 次收尾结算）；
## 入口钥匙校验；原有第五章主线 / 第九窖 / 酒尸配置未被改动；存档往返。
## 运行：$G --headless --path . --script res://tests/test_xin_hidden_boss.gd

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
	_test_talismans_platform()
	_test_block_combo()
	_test_lightning()
	_test_seven_deaths()
	_test_roundtrip()
	_test_original_chapter_intact()
	await _battle_layer_test()
	await _world_entry_test()
	_finish()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _ctl() -> RefCounted:
	var c: RefCounted = load("res://scripts/systems/boss_xin_mechanics.gd").new()
	c.configure("xin", _dt)
	return c


func _on_battle_finished(result: Dictionary) -> void:
	_battle_results.append(result.duplicate(true))


# ————————————————————————————— 数据表 —————————————————————————————

func _test_data() -> void:
	var b: Dictionary = _dt.find_row("bosses", "id", "xin")
	_check("bosses xin 行存在", not b.is_empty())
	_check("xin 名称为鑫", str(b.get("name", "")) == "鑫")
	_check("xin chapter=5 region=5 seat=sub", int(b.get("chapter", 0)) == 5 and int(b.get("region", 0)) == 5 and str(b.get("seat", "")) == "sub")
	_check("xin 阶段阈值 100/80/50", int(b.get("phase1_hp", -1)) == 100 and int(b.get("phase2_hp", -1)) == 80 and int(b.get("phase3_hp", -1)) == 50)
	_check("xin 不占主祟/残酿/行当字段", str(b.get("wine_tag", "")) == "" and str(b.get("rule_id", "")) == "" and str(b.get("loot_id", "")) == "")

	var tags: Dictionary = _dt.find_row("enemy_tags", "enemy_id", "xin")
	_check("enemy_tags xin 行存在", not tags.is_empty())

	var area: Dictionary = _dt.find_row("areas", "area_id", "area_05_xin")
	_check("areas area_05_xin 行存在", not area.is_empty())
	_check("天井区 boss_id=xin", str(area.get("boss_id", "")) == "xin")
	_check("天井区复用 G5 守窖人 / zui_shi_niang", str(area.get("ghost_id", "")) == "G5" and str(area.get("wine_id", "")) == "zui_shi_niang")

	var ach: Dictionary = _dt.find_row("achievements", "achievement_id", "ACH_XIN_SEVEN_DEATHS")
	_check("隐藏成就 ACH_XIN_SEVEN_DEATHS 存在", not ach.is_empty())

	var node: Dictionary = _dt.find_row("story_nodes", "node_id", "ch05-n6")
	_check("真相碎片节点 ch05-n6 存在", not node.is_empty())
	_check("ch05-n6 归属 ch05", str(node.get("chapter_id", "")) == "ch05")

	var mech_rows := 0
	for r in _dt.get_table("boss_special_mech"):
		if str(r.get("boss_id", "")) == "xin":
			mech_rows += 1
	_check("boss_special_mech 含 xin 参数行", mech_rows >= 10)


# ————————————————————————————— 四阶段阈值 —————————————————————————————

func _test_phases() -> void:
	var t := _ctl()
	_check("开局一阶段", int(t.phase) == 1)
	t.tick(0.1, 90.0)
	_check("90% 仍在一阶段", int(t.phase) == 1)
	t.tick(0.1, 79.0)
	_check("低于 80% 进二阶段", int(t.phase) == 2)
	t.tick(0.1, 49.0)
	_check("低于 50% 进三阶段", int(t.phase) == 3)
	t.tick(0.1, 15.0)
	_check("20% 以下进入暴走", t.fury)
	t.tick(0.1, 0.0)
	_check("三阶段打空进第四阶段", int(t.phase) == 4)
	_check("第四阶段锁血标记", t.hp_locked)


# ————————————————————————————— 黄符叠层与硬化符台 —————————————————————————————

func _test_talismans_platform() -> void:
	var t := _ctl()
	# 一阶段每 10 秒一波，四角各叠一层，封顶 4 层
	for w in range(4):
		t.tick(10.0, 90.0)
	for s in t.talisman_stacks:
		_check("黄符叠层封顶 4 层", int(s) == 4)
	# 进二阶段：全部湿透硬化成 1 层符台，不再新增
	t.tick(0.1, 79.0)
	_check("二阶段符台硬化", t.talismans_hardened)
	_check("硬化符台高度 1 层", int(t.hardened_platform_height) == 1)
	for w in range(3):
		t.tick(10.0, 70.0)
	for s in t.talisman_stacks:
		_check("二阶段不再新增黄符", int(s) == 4)


# ————————————————————————————— 格挡 / 完美格挡 / 流血连击 —————————————————————————————

func _test_block_combo() -> void:
	var t := _ctl()
	# 一阶段完美格挡：扣 1% 血 + 5 秒僵直
	t.notify_player_block(true)
	_check("一阶段完美格挡记扣血 1%", absf(float(t.last_events.get("perfect_block_damage_pct", 0.0)) - 1.0) < 0.01)
	_check("一阶段完美格挡僵直 5 秒", absf(float(t.stagger_remaining) - 5.0) < 0.01)

	# 二阶段：未格挡连击累加，满 5 刀处决；完美格挡清零
	t.tick(0.1, 79.0)
	for i in range(4):
		_check("连击累加（第 %d 刀）" % (i + 1), not t.notify_boss_hit_player())
	_check("连击到 4 未处决", int(t.combo) == 4)
	_check("第 5 刀命中触发处决", t.notify_boss_hit_player())
	_check("处决后连击保留 5", int(t.combo) == 5)
	t.notify_player_block(true)
	_check("二阶段完美格挡清零连击", int(t.combo) == 0)

	# 三阶段：成功格挡麻痹 1.5 秒；完美格挡不触发扣 1% 与僵直
	t.tick(0.1, 49.0)
	t.stagger_remaining = 0.0
	t.notify_player_block(false)
	_check("三阶段格挡麻痹 1.5 秒", absf(float(t.paralysis_remaining) - 1.5) < 0.01)
	t.last_events.clear()
	t.notify_player_block(true)
	_check("三阶段完美格挡不扣血", not t.last_events.has("perfect_block_damage_pct"))
	_check("三阶段完美格挡不僵直", absf(float(t.stagger_remaining)) < 0.01)


# ————————————————————————————— 引雷与符台避雷 —————————————————————————————

func _test_lightning() -> void:
	var t := _ctl()
	t.tick(0.1, 49.0)
	t.tick(0.1, 40.0)
	_check("三阶段初始未引雷", not bool(t.last_events.get("lightning_strike", false)))
	t.tick(40.0, 40.0)
	_check("每 40 秒引雷到积水", bool(t.last_events.get("lightning_strike", false)))
	var rects: Array = t.platform_rects()
	_check("符台矩形 4 个", rects.size() == 4)
	var on_platform: Vector2 = (rects[0] as Rect2).get_center()
	var off_platform := Vector2(100.0, 100.0)
	_check("站在硬化符台上避雷", t.is_on_platform(on_platform))
	_check("不在符台上不避雷", not t.is_on_platform(off_platform))


# ————————————————————————————— 第四阶段七次死亡 —————————————————————————————

func _test_seven_deaths() -> void:
	var t := _ctl()
	t.tick(0.1, 90.0)
	t.tick(0.1, 79.0)
	t.tick(0.1, 49.0)
	t.tick(0.1, 15.0)
	t.tick(0.1, 0.0)
	_check("进入第四阶段", int(t.phase) == 4)
	# 前 6 次死亡：满血重开，死亡计数保留，鑫血量/阶段保留
	for i in range(6):
		var outcome: Dictionary = t.notify_player_died()
		_check("第 %d 次死亡可满血重开" % (i + 1), bool(outcome.get("revive", false)) and not bool(outcome.get("settled", false)))
		_check("第 %d 次死亡计数保留" % (i + 1), int(outcome.get("death_count", 0)) == i + 1)
	_check("六次后未收尾", not t.settled)
	var outcome7: Dictionary = t.notify_player_died()
	_check("第 7 次死亡触发收尾结算", bool(outcome7.get("settled", false)) and not bool(outcome7.get("revive", false)))
	_check("第 7 次死亡计数为 7", int(outcome7.get("death_count", 0)) == 7)
	_check("收尾后 settled 标记", t.settled)


# ————————————————————————————— 存档往返 —————————————————————————————

func _test_roundtrip() -> void:
	var t := _ctl()
	t.tick(0.1, 49.0)
	t.notify_boss_hit_player()
	t.tick(0.1, 0.0)
	var d: Dictionary = t.to_dict()
	var t2 := _ctl()
	t2.from_dict(d)
	_check("往返阶段/死亡/收尾/连击/硬化/符层一致",
		int(t2.phase) == int(t.phase) and int(t2.death_count) == int(t.death_count)
		and bool(t2.settled) == bool(t.settled) and int(t2.combo) == int(t.combo)
		and bool(t2.talismans_hardened) == bool(t.talismans_hardened)
		and t2.talisman_stacks.duplicate() == t.talisman_stacks.duplicate())
	var empty := _ctl()
	empty.from_dict({})
	_check("空字典回落一阶段", int(empty.phase) == 1 and int(empty.death_count) == 0)
	var bad := _ctl()
	bad.from_dict({"phase": "x", "death_count": "bad", "settled": null})
	_check("坏值容错回落默认", int(bad.phase) == 1 and int(bad.death_count) == 0)


# ————————————————————————————— 原有第五章配置未改动 —————————————————————————————

func _test_original_chapter_intact() -> void:
	var b5: Dictionary = _dt.find_row("bosses", "id", "b5")
	_check("原有 Boss b5 仍为酒尸", str(b5.get("name", "")) == "酒尸")
	_check("b5 章节/区域未变", int(b5.get("chapter", 0)) == 5 and int(b5.get("region", 0)) == 5)
	var g5: Dictionary = _dt.find_row("ghosts", "ghost_id", "G5")
	_check("G5 守窖人行当未变", str(g5.get("role", "")) == "守窖人")
	_check("G5 残酿仍为醉尸酿", str(g5.get("wine_id", "")) == "zui_shi_niang")
	var ch05: Dictionary = _dt.find_row("chapters", "id", "ch05")
	_check("ch05 残酿引用未变", str(ch05.get("wine_id", "")) == "zui_shi_niang")
	# 原有 Boss 行数未被挤占：b1–b8、b7h、两名试炼、xin 共 12 行
	var boss_ids: Array = []
	for r in _dt.get_table("bosses"):
		boss_ids.append(str(r.get("id", "")))
	_check("原有 b5/b7h/b8 仍在", boss_ids.has("b5") and boss_ids.has("b7h") and boss_ids.has("b8"))


# ————————————————————————————— 战斗层接入 —————————————————————————————

func _spawn_bm() -> Node:
	var packed := load("res://scenes/battle/battle.tscn") as PackedScene
	if packed == null:
		return null
	var bm = packed.instantiate()
	root.add_child(bm)
	await process_frame
	bm.battle_finished.connect(_on_battle_finished)
	bm.start_battle({"boss": "xin", "area_id": "area_05_xin"})
	return bm


func _battle_layer_test() -> void:
	var bm = await _spawn_bm()
	_check("battle.tscn 可加载并启动 xin", bm != null and bm.is_active() and not bm.get_enemies().is_empty())
	if bm == null or bm.get_enemies().is_empty():
		if bm != null:
			bm.queue_free()
		return
	var boss = bm.get_enemies()[0]
	var ctl: RefCounted = bm.call("xin_controller")
	_check("战斗层挂载鑫控制器", ctl != null)
	_check("鑫敌名为鑫", str(boss.display_name) == "鑫")
	_check("鑫阶段阈值与 CSV 同步", absf(float(boss.phase2_pct) - 80.0) < 0.01 and absf(float(boss.phase3_pct) - 50.0) < 0.01)

	# 进入第四阶段并模拟七次死亡：前 6 次满血重开，第 7 次收尾结算
	ctl.tick(0.1, 90.0)
	ctl.tick(0.1, 79.0)
	ctl.tick(0.1, 49.0)
	ctl.tick(0.1, 15.0)
	ctl.tick(0.1, 0.0)
	var player = bm.get_player()
	for i in range(6):
		if player != null and player.has_method("is_dead"):
			player.set("_dead", false)
		bm.call("_on_player_died")
	_check("六次死亡后仍未收尾", not bool(ctl.settled))
	var before := _battle_results.size()
	if player != null and player.has_method("is_dead"):
		player.set("_dead", false)
	bm.call("_on_player_died")
	_check("第 7 次死亡发出胜利收尾回执", _battle_results.size() == before + 1 and bool(_battle_results[-1].get("victory", false)) and bool(_battle_results[-1].get("xin_settled", false)))
	_check("收尾写真相碎片与隐藏成就", bool(_gs.flags.get("xin_settled", false)) and bool(_gs.flags.get("xin_truth_fragment", false)) and _gs.has_achievement("ACH_XIN_SEVEN_DEATHS"))
	bm.queue_free()
	await process_frame


# ————————————————————————————— 世界入口钥匙校验 —————————————————————————————

func _world_entry_test() -> void:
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
	# 放行章节闸门：把前序主祟全部封坛，避免 area_05 被拦
	if _gs != null:
		for g in ["G1", "G2", "G3", "G4", "G5", "G6", "G7", "G8"]:
			_gs.set_sealed(g)
		_world.call("switch_area", "area_05")
	await create_timer(0.2).timeout

	var door: Dictionary = {}
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == "xin_door":
			door = item
	_check("area_05 出现旧门交互点", not door.is_empty())

	var player = _world.call("get_player")
	if not door.is_empty() and player != null:
		player.global_position = door["pos"] + Vector2(10.0, 10.0)
	# 无钥匙：提示且不能进入
	_gs.flags.erase("jiaozhu_key")
	_world.call("_rebuild_interactables")
	_world.call("_update_hint")
	var hint_no_key: String = _world.call("get_current_hint")
	_check("无钥匙提示需要窖主钥匙", hint_no_key.contains("窖主钥匙"))
	_world.call("interact")
	await process_frame
	_check("无钥匙不能进入天井", str(_world.call("get_area_id")) == "area_05")

	# 有钥匙：进入无月天井
	_gs.flags["jiaozhu_key"] = true
	_world.call("_rebuild_interactables")
	_world.call("_update_hint")
	var hint_key: String = _world.call("get_current_hint")
	_check("有钥匙提示推开旧门", hint_key.contains("旧门"))
	_world.call("interact")
	await create_timer(0.2).timeout
	_check("有钥匙进入 area_05_xin", str(_world.call("get_area_id")) == "area_05_xin")
	var courtyard = _world.get_node_or_null("XinCourtyard")
	_check("天井院子画布可见", courtyard != null and bool(courtyard.visible))
	# 天井区 Boss 封印节点挂鑫
	var seal: Dictionary = {}
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == "boss_seal" and str(item.get("boss_id", "")) == "xin":
			seal = item
	_check("天井区出现鑫 Boss 封印节点", not seal.is_empty())

	if _main != null:
		_main.queue_free()
		await process_frame


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
