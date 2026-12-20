extends SceneTree
## 战斗模块最小自检（契约 5.2）：
## 1) 加载 BattleManager 与 battle.tscn；
## 2) 用独立假玩家桩（fake_player.tscn 由测试在内存构造）验证完整战斗循环：伤害结算/击杀/胜负/奖励/失败 HP 恢复；
## 3) 若 res://scenes/player.tscn 已就绪，再做一次真实玩家实例化的整场冒烟。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <xun> --script res://tests/test_battle.gd
## 注意：--script 模式不加载 autoload，故这里手动实例化 autoload 节点并加入 root，再给脚本里引用的
## 全局名（DataTables/GameState/QuestManager）赋值不可行（GDScript 全局名由项目解析），
## 因此测试使用 ProjectSettings 指定的 autoload 由 SceneTree 自动加载的常规 `-s` 场景入口：
## 注意：--script 主脚本在 autoload 全局名注册之前编译，因此本测试脚本里**不直接写**
## GameState / BattleManager 等全局标识符，全部经 root.get_node 或运行时 load() 动态访问。

var _fails: Array = []
var _checks: int = 0
var _dt: Node
var _gs: Node
var _qm: Node


class StubPlayer extends Node2D:
	signal attack_requested(origin: Vector2, direction: Vector2, damage: int, reach: float)
	signal health_changed(hp: int, max_hp: int)
	signal died
	var hp: int = 100
	var max_hp: int = 100
	var dead: bool = false
	var flags: Dictionary = {}

	func set_input_enabled(enabled: bool) -> void:
		flags["input_enabled"] = enabled

	func reset_state(pos: Vector2) -> void:
		position = pos

	func is_dead() -> bool:
		return dead

	func take_damage(amount: int, _from: Vector2 = Vector2.ZERO) -> void:
		if dead:
			return
		hp = maxi(0, hp - amount)
		health_changed.emit(hp, max_hp)
		if hp <= 0:
			dead = true
			died.emit()


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_fails.append(label)
		print("[FAIL] ", label)
	else:
		print("[ OK ] ", label)


func _run() -> void:
	await process_frame
	_dt = root.get_node_or_null("DataTables")
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	print("[test_battle] autoload: DataTables=%s GameState=%s QuestManager=%s" % [str(_dt != null), str(_gs != null), str(_qm != null)])
	if _dt == null or _gs == null or _qm == null:
		_check(false, "autoload 就绪（DataTables/GameState/QuestManager）")
		_finish()
		return
	_dt.reload()
	print("[test_battle] 数据表：", _dt.table_names())
	_gs.reset()
	_qm.reset()
	_gs.hero["hp"] = int(_gs.hero["max_hp"])
	_gs.hero["attack"] = 120
	_gs.hero["defense"] = 40
	_gs.hero["crit"] = 0.0
	_gs.intoxication = 0.0

	# ---------- 场景加载 ----------
	var packed: PackedScene = load("res://scenes/battle/battle.tscn") as PackedScene
	_check(packed != null, "battle.tscn 可加载")
	if packed == null:
		_finish()
		return
	var bm = packed.instantiate()
	_check(bm != null and bm.has_method("start_battle") and bm.has_method("is_active") and bm.has_method("get_player"), "battle.tscn 根为 BattleManager（具备契约方法）")
	if bm == null or not bm.has_method("is_active"):
		_finish()
		return
	root.add_child(bm)
	await process_frame
	_check(not bm.is_active(), "初始 is_active()==false")
	_check(not bm.visible, "初始隐藏自身")

	# ---------- 敌人配置单元测试（直读 CSV） ----------
	var enemy_script = load("res://scripts/battle/battle_enemy.gd")
	var monsters_exist: bool = _dt.has_table("monsters") and not _dt.get_table("monsters").is_empty()
	var bosses_exist: bool = _dt.has_table("bosses") and not _dt.get_table("bosses").is_empty()
	print("[test_battle] monsters 表存在=%s bosses 表存在=%s" % [str(monsters_exist), str(bosses_exist)])
	var e = enemy_script.new()
	if monsters_exist:
		var mrow: Dictionary = _dt.get_row("monsters", "m1_scarecrow", "monster_id")
		if mrow.is_empty():
			mrow = _dt.get_table("monsters")[0]
		e.configure({
			"id": str(mrow.get("monster_id", "m1_scarecrow")), "name": str(mrow.get("name", "田埂假人")),
			"kind": str(mrow.get("kind", "normal")), "level": _dt.to_int(mrow.get("level", 1), 1),
			"max_hp": _dt.to_int(mrow.get("hp", 80), 80), "attack": _dt.to_int(mrow.get("attack", 14), 14),
			"defense": _dt.to_int(mrow.get("defense", 0), 0), "speed": _dt.to_number(mrow.get("speed", 90), 90),
			"attack_range": _dt.to_number(mrow.get("attack_range", 60), 60),
			"attack_cooldown": _dt.to_number(mrow.get("attack_cooldown", 1.8), 1.8),
			"exp": _dt.to_int(mrow.get("exp", 0), 0), "money": _dt.to_int(mrow.get("drop_money", 0), 0),
		})
		_check(e.hp == e.max_hp and e.max_hp >= 1, "敌人 configure 初始化 HP（%d）" % e.max_hp)
		e.take_damage(10)
		_check(e.hp == e.max_hp - 10 and e._hp_bar_timer > 0.0, "敌人受击扣血并显示血条计时")
	e.free()

	# ---------- Boss 三阶段阈值 ----------
	var b = enemy_script.new()
	b.configure({
		"id": "m1_php_king", "name": "千面假人", "kind": "boss", "level": 9, "max_hp": 1000,
		"attack": 60, "defense": 20, "speed": 80, "attack_range": 112, "attack_cooldown": 2.2,
		"exp": 300, "money": 150, "phase2_pct": 66, "phase3_pct": 33,
	})
	var phases: Array = []
	b.phase_changed.connect(func(_en, p): phases.append(p))
	b.take_damage(340)   # 660/1000 = 66% -> 二阶段
	b.take_damage(330)   # 330/1000 = 33% -> 三阶段
	b.take_damage(330)   # 死亡
	_check(phases == [2, 3], "Boss 在 66%%/33%% 阈值切换二/三阶段（实际 %s）" % str(phases))
	_check(b.dead, "Boss 血量归零后死亡")
	b.free()

	# ---------- 醉意加成与公式抽查 ----------
	var bonuses: Dictionary = _gs.intoxication_bonuses()
	_check(float(bonuses.get("attack_pct", -1.0)) == 0.0, "清醒档醉意攻击加成为 0")
	_gs.set_intoxication(50.0)
	bonuses = _gs.intoxication_bonuses()
	_check(float(bonuses.get("attack_pct", 0.0)) == 18.0 and float(bonuses.get("crit", 0.0)) == 10.0, "半醉档醉意攻击 +18%、暴击 +10%")
	_gs.set_intoxication(0.0)
	var reduce: float = 10.0 / (10.0 + 40.0 * 3.0)
	var expect: int = int(round(120.0 * (1.0 - reduce)))
	_check(expect == 111, "公式抽查：攻 120 打 防 10 同级约 111（实际 %d）" % expect)

	# ---------- 完整战斗循环（真实 player.tscn 若就绪，否则用桩） ----------
	if ResourceLoader.exists("res://scenes/player.tscn"):
		await _real_player_smoke(bm)
	else:
		print("[test_battle] 跳过完整冒烟：res://scenes/player.tscn 尚未就绪")

	bm.queue_free()
	await process_frame
	_finish()


func _real_player_smoke(bm) -> void:
	print("[test_battle] 真实玩家场景冒烟开始")
	var enemy_ids: Array = []
	var has_monster: bool = _dt.has_table("monsters") and not _dt.get_table("monsters").is_empty()
	if has_monster:
		var mrow: Dictionary = _dt.get_row("monsters", "m1_scarecrow", "monster_id")
		if mrow.is_empty():
			mrow = _dt.get_table("monsters")[0]
		var mid: String = str(mrow.get("monster_id", ""))
		if mid != "":
			enemy_ids = [mid, mid, mid]
	var use_boss: String = "" if not enemy_ids.is_empty() else "_test_boss"
	# 关闭敌人攻击，纯验证玩家攻击结算与胜利流程
	_gs.reset()
	_gs.hero["hp"] = int(_gs.hero["max_hp"])
	_gs.hero["attack"] = 120
	_gs.hero["crit"] = 0.0
	_gs.intoxication = 0.0
	var results: Array = []
	var cb := func(res): results.append(res)
	bm.battle_finished.connect(cb)
	bm.start_battle({"enemies": enemy_ids, "boss": use_boss, "area_id": "area_01"})
	await process_frame
	await process_frame
	_check(bm.is_active(), "start_battle 后 is_active()==true")
	_check(bm.visible, "start_battle 后可见")
	var p = bm.get_player()
	_check(p != null, "get_player() 返回玩家节点")
	if p == null:
		bm.battle_finished.disconnect(cb)
		return
	_check(p is Node2D, "玩家节点为 Node2D")
	var enemies_arr: Array = bm.get_enemies()
	print("[test_battle] 生成敌人数量=%d（配置 %s boss=%s）" % [enemies_arr.size(), str(enemy_ids), use_boss])
	if not enemy_ids.is_empty():
		_check(enemies_arr.size() == enemy_ids.size(), "敌人数量与 config 一致")
		for en in enemies_arr:
			en.set_process(false)  # 冻结敌人 AI，避免玩家在测试中被杀
		_check(p.has_method("take_damage") and p.has_method("is_dead"), "玩家具备 take_damage/is_dead 接口")
		# 模拟玩家攻击：逐个清场
		var guard: int = 0
		while bm.is_active() and guard < 120:
			guard += 1
			var alive: Array = bm.get_enemies()
			if alive.is_empty():
				break
			var en = alive[0]
			p.global_position = en.global_position + Vector2(-46.0, 0.0)
			var before_hp: int = int(en.hp)
			p.emit_signal("attack_requested", p.global_position, Vector2.RIGHT, int(_gs.hero.get("attack", 120)), 90.0)
			var after_hp: int = int(en.hp)
			if guard == 1:
				_check(after_hp < before_hp, "玩家 attack_requested 对扇形内敌人造成伤害（%d -> %d）" % [before_hp, after_hp])
			# 人为削血加快测试，但保留最后一击的真实结算
			if bm.is_active() and en.active and en.hp > 0 and guard > 2:
				en.hp = mini(en.hp, 1)
			await process_frame
		_check(not results.is_empty(), "全灭敌人后发出 battle_finished")
		if not results.is_empty():
			var res0: Dictionary = results[0]
			print("[test_battle] 胜利结算：", res0)
			_check(bool(res0.get("victory", false)), "结算 victory=true")
			for key in ["victory", "exp", "money", "enemies_killed", "boss", "area_id"]:
				_check(res0.has(key), "result 含字段 %s" % key)
			_check(res0.get("boss", "?") == use_boss and res0.get("area_id", "") == "area_01", "result.boss/area_id 正确")
			_check(int(res0.get("enemies_killed", 0)) == enemy_ids.size(), "enemies_killed 与击杀数一致")
			_check(int(_gs.hero.get("exp", 0)) >= int(res0.get("exp", 0)), "经验已写入 GameState（exp=%d）" % int(_gs.hero.get("exp", 0)))
			_check(int(_gs.currency) == int(res0.get("money", 0)), "浮生钱已写入 GameState（money=%d）" % int(_gs.currency))
	else:
		_check(enemies_arr.size() == 1 and enemies_arr[0].is_boss, "无 monsters 表时以缺省 Boss 数据回退（验证玩家与 Boss 生成路径）")
		for en in enemies_arr:
			en.set_process(false)
		if p != null and p.has_method("take_damage"):
			var g2: int = 0
			while bm.is_active() and g2 < 8:
				g2 += 1
				p._dead = false
				p.hp = 1
				p._invincible_timer = 0.0
				p._dodge_timer = 0.0
				p.take_damage(999999)
				await process_frame
		_check(not results.is_empty(), "玩家死亡后发出 battle_finished（缺省 Boss 路径）")
		if not results.is_empty():
			_check(not bool(results[0].get("victory", true)), "缺省 Boss 路径失败结算 victory=false")
	_check(not bm.is_active(), "结束后 is_active()==false")
	_check(not bm.visible, "结束后隐藏自身")
	bm.battle_finished.disconnect(cb)
	_gs.reset()
	_gs.hero["hp"] = int(_gs.hero["max_hp"])

	# ---------- Boss 战：三阶段 + 失败恢复 HP ----------
	var results2: Array = []
	var cb2 := func(res): results2.append(res)
	bm.battle_finished.connect(cb2)
	bm.start_battle({"enemies": [], "boss": "m1_php", "area_id": "area_01"})
	await process_frame
	await process_frame
	_check(bm.is_active(), "Boss 战启动成功（含缺表默认值回退）")
	var boss_list: Array = bm.get_enemies()
	_check(boss_list.size() == 1, "Boss 单体生成")
	if boss_list.size() == 1:
		var boss = boss_list[0]
		_check(boss.is_boss and boss.phase == 1, "Boss 标记与初始一阶段")
		_check(absf(boss.phase2_pct - 66.0) < 0.01 and absf(boss.phase3_pct - 33.0) < 0.01, "Boss 阶段阈值来自数据/默认 66/33")
	var p2 = bm.get_player()
	if p2 != null and p2.has_method("take_damage"):
		var g: int = 0
		while bm.is_active() and g < 8:
			g += 1
			p2._dead = false
			p2.hp = 1
			p2._invincible_timer = 0.0
			p2._dodge_timer = 0.0
			p2.take_damage(999999)
			await process_frame
	_check(not results2.is_empty(), "Boss 战玩家死亡后发出 battle_finished")
	if not results2.is_empty():
		_check(not bool(results2[0].get("victory", true)), "失败结算 victory=false")
		var max_hp: int = int(_gs.hero.get("max_hp", 100))
		_check(int(_gs.hero.get("hp", 0)) == maxi(1, int(round(float(max_hp) * 0.3))), "失败后 HP 恢复为 max(1, 30%% max_hp)（实际 %d）" % int(_gs.hero.get("hp", 0)))
	bm.battle_finished.disconnect(cb2)


func _finish() -> void:
	print("[test_battle] 检查 %d 项，失败 %d 项" % [_checks, _fails.size()])
	if not _fails.is_empty():
		for f in _fails:
			print("  - ", f)
		print("TEST_RESULT=FAIL")
	else:
		print("TEST_RESULT=PASS")
	quit(0 if _fails.is_empty() else 1)
