extends SceneTree
## M3-1 十种酒效果引擎自检（计划书 §8.2 / §8.4）。
## 覆盖：十种酒逐一生效、上品 ×1.1、重复饮用刷新、buff 到期失效、解毒/忘川醪清空、
## to_dict/from_dict JSON 往返与旧档容错、reset 干净、战斗内攻击加成/灼烧 DoT/特攻口径。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <xun> --script res://tests/test_wine_effects.gd
## 说明：--script 模式下 autoload 不以全局名注册，GameState/DataTables 经 root.get_node 访问；
## WineEffects 脚本经 preload 动态引用，静态方法在脚本资源上调用。

const WineEffects = preload("res://scripts/systems/wine_effects.gd")

var _fails: Array = []
var _checks: int = 0
var _gs: Node = null
var _dt: Node = null
var _qm: Node = null


func _initialize() -> void:
	# 30s 看门狗：脚本挂死时自动退出 1，不卡 CI
	create_timer(28.0).timeout.connect(func(): quit(1))
	_run.call_deferred()


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_fails.append(label)
		print("[FAIL] ", label)
	else:
		print("[ OK ] ", label)


func _reset_state() -> void:
	_gs.reset()
	_gs.hero["max_hp"] = 1000
	_gs.hero["hp"] = 500
	_gs.hero["max_mp"] = 120
	_gs.hero["mp"] = 60
	_gs.hero["attack"] = 120
	_gs.hero["crit"] = 0.0
	_gs.hero["level"] = 1
	_gs.intoxication = 0.0


func _run() -> void:
	await process_frame
	_dt = root.get_node_or_null("DataTables")
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	_check(_dt != null and _gs != null and _qm != null, "autoload 就绪（DataTables/GameState/QuestManager）")
	if _gs == null:
		_finish()
		return
	_dt.reload()
	_reset_state()

	# —— 1) 浊酒：回 25% 生命 ——
	var r1: Dictionary = WineEffects.apply_wine("wine_crude", null, 1.0)
	_check(int(r1.get("heal", 0)) == 250, "浊酒回复 25%% 生命（%d）" % int(r1.get("heal", 0)))
	_check(int(_gs.hero["hp"]) == 750, "浊酒后 HP 500 → 750")
	_check(not r1.get("applied", []).has("mp"), "浊酒不回灵力")

	# —— 2) 青梅酿：回 30% 灵力 ——
	_reset_state()
	var r2: Dictionary = WineEffects.apply_wine("wine_greenplum", null, 1.0)
	_check(int(r2.get("mp", 0)) == 36, "青梅酿回复 30%% 灵力（%d）" % int(r2.get("mp", 0)))
	_check(int(_gs.hero["mp"]) == 96, "青梅酿后 MP 60 → 96")

	# —— 3) 高粱烧：20s 攻击 +15%，到期失效；重复饮用刷新 ——
	_reset_state()
	var r3: Dictionary = WineEffects.apply_wine("wine_sorghum", null, 1.0)
	_check(WineEffects.attack_pct() == 15.0, "高粱烧攻击加成 +15%%（实际 %.1f）" % WineEffects.attack_pct())
	_check(WineEffects.has_buff("attack_pct"), "高粱烧登记为 attack_pct buff")
	# 推进 19.9s 仍在
	WineEffects.tick(19.9)
	_check(WineEffects.attack_pct() == 15.0, "19.9s 后高粱烧仍生效")
	# 再推进 1s 到期
	WineEffects.tick(1.0)
	_check(WineEffects.attack_pct() == 0.0, "到期后高粱烧失效（实际 %.1f）" % WineEffects.attack_pct())
	# 重复饮用：剩余时长刷新回 20s
	WineEffects.apply_wine("wine_sorghum", null, 1.0)
	WineEffects.tick(10.0)
	_check(WineEffects.attack_pct() == 15.0, "重复饮用刷新时长（10s 后仍 +15%）")
	var buffs: Array = WineEffects.active_buffs()
	_check(buffs.size() == 1 and str(buffs[0].get("id", "")) == "wine_sorghum", "同源 buff 只登记一条（实际 %d 条）" % buffs.size())

	# —— 4) 烧刀子：下一次普攻 3 层灼烧，取出后清零 ——
	_reset_state()
	var r4: Dictionary = WineEffects.apply_wine("wine_shaodaozi", null, 1.0)
	_check(int(r4.get("burn_next", 0)) == 3, "烧刀子登记 3 层灼烧（实际 %d）" % int(r4.get("burn_next", 0)))
	_check(WineEffects.take_burn_next_stacks() == 3, "take_burn_next_stacks 取出 3 层")
	_check(WineEffects.take_burn_next_stacks() == 0, "再次取出为 0（消耗型）")

	# —— 5) 竹叶青：15s 闪避 +20% ——
	_reset_state()
	WineEffects.apply_wine("wine_bamboo", null, 1.0)
	_check(WineEffects.dodge_pct() == 20.0, "竹叶青闪避加成 +20%%（实际 %.1f）" % WineEffects.dodge_pct())
	_check(WineEffects.has_buff("dodge"), "竹叶青登记为 dodge buff")
	WineEffects.tick(15.1)
	_check(WineEffects.dodge_pct() == 0.0, "15s 后竹叶青闪避失效")

	# —— 6) 女儿红：40% 生命 + 解毒（清空负面状态） ——
	_reset_state()
	_gs.statuses["poison"] = true
	var r6: Dictionary = WineEffects.apply_wine("wine_nverhong", null, 1.0)
	_check(int(r6.get("heal", 0)) == 400, "女儿红回复 40%% 生命（%d）" % int(r6.get("heal", 0)))
	_check(_gs.statuses.is_empty(), "女儿红清空负面状态（解毒）")

	# —— 7) 醉仙酿：20s 冷却 −25%（cooldown_mult 0.75） ——
	_reset_state()
	WineEffects.apply_wine("wine_zhuixian", null, 1.0)
	_check(is_equal_approx(WineEffects.cooldown_mult(), WineEffects.COOLDOWN_MULT), "醉仙酿 cooldown_mult=0.75（实际 %.2f）" % WineEffects.cooldown_mult())
	_check(WineEffects.has_buff("cooldown"), "醉仙酿登记为 cooldown buff")
	WineEffects.tick(20.1)
	_check(is_equal_approx(WineEffects.cooldown_mult(), 1.0), "到期后 cooldown_mult 回到 1.0")

	# —— 8) 雷音酒：30s 对阴邪类 +30% ——
	_reset_state()
	WineEffects.apply_wine("wine_leiyin", null, 1.0)
	var EnemyScript = load("res://scripts/battle/battle_enemy.gd")
	var neutral = EnemyScript.new()
	neutral.configure({"id": "m1_scarecrow", "name": "田埂假人", "level": 2, "description": "慢速近战，先假装挥锄头再真打"})
	var yinxie = EnemyScript.new()
	yinxie.configure({"id": "m3_paper", "name": "纸符人", "level": 3, "description": "身上贴满符，会贴符定身"})
	_check(is_equal_approx(WineEffects.thunder_bonus_vs(neutral), 0.0), "雷音酒对非阴邪 +0.0")
	_check(is_equal_approx(WineEffects.thunder_bonus_vs(yinxie), WineEffects.THUNDER_VS_YINXIE), "雷音酒对阴邪 +30%%（实际 %.2f）" % WineEffects.thunder_bonus_vs(yinxie))
	WineEffects.tick(30.1)
	_check(is_equal_approx(WineEffects.thunder_bonus_vs(yinxie), 0.0), "30s 后雷音酒特攻失效")
	yinxie.free()

	# —— 9) 黄泉酿：30s 对鬼类 +50% ——
	_reset_state()
	WineEffects.apply_wine("wine_huangquan", null, 1.0)
	var ghost = EnemyScript.new()
	ghost.configure({"id": "m2_turnback", "name": "回头鬼", "level": 3, "description": "玩家转身才现形"})
	_check(is_equal_approx(WineEffects.ghost_slayer_bonus_vs(ghost), WineEffects.GHOST_SLAYER_BONUS), "黄泉酿对鬼类 +50%%（实际 %.2f）" % WineEffects.ghost_slayer_bonus_vs(ghost))
	_check(is_equal_approx(WineEffects.ghost_slayer_bonus_vs(neutral), 0.0), "黄泉酿对非鬼 +0.0")
	ghost.free()
	neutral.free()

	# —— 10) 忘川醪：回满、醉意清零、清 buff/灼烧/状态 ——
	_reset_state()
	_gs.hero["hp"] = 10
	_gs.hero["mp"] = 10
	_gs.set_intoxication(50.0)
	_gs.statuses["poison"] = true
	_gs.burn_next_stacks = 3
	WineEffects.apply_wine("wine_sorghum", null, 1.0)
	var r10: Dictionary = WineEffects.apply_wine("wine_wangchuan", null, 1.0)
	_check(int(_gs.hero["hp"]) == 1000 and int(_gs.hero["mp"]) == 120, "忘川醪回满生命与灵力")
	_check(is_equal_approx(float(_gs.intoxication), 0.0), "忘川醪醉意清零")
	_check(WineEffects.active_buffs().is_empty(), "忘川醪清空酒 buff")
	_check(_gs.burn_next_stacks == 0, "忘川醪清空待普攻灼烧层数")
	_check(_gs.statuses.is_empty(), "忘川醪清空负面状态")
	_check(r10.get("applied", []).has("cleanse_full"), "结果字典标记 cleanse_full")

	# —— 11) 上品 ×1.1：数值放大，醉意增量不受影响 ——
	_reset_state()
	_gs.set_intoxication(20.0)
	var r11: Dictionary = WineEffects.apply_wine("wine_crude", null, 1.1)
	_check(int(r11.get("heal", 0)) == 275, "上品浊酒回复 floor(1000×25%%×1.1)=275（实际 %d）" % int(r11.get("heal", 0)))
	_check(is_equal_approx(float(_gs.intoxication), 20.0), "上品不改变醉意增量（实际 %.1f）" % float(_gs.intoxication))
	WineEffects.apply_wine("wine_sorghum", null, 1.1)
	_check(is_equal_approx(WineEffects.attack_pct(), 16.5), "上品高粱烧攻击 +16.5%%（实际 %.1f）" % WineEffects.attack_pct())
	var r11b: Dictionary = WineEffects.apply_wine("wine_shaodaozi", null, 1.1)
	_check(int(r11b.get("burn_next", 0)) == 3, "上品烧刀子层数向下取整 floor(3×1.1)=3（实际 %d）" % int(r11b.get("burn_next", 0)))

	# —— 12) to_dict/from_dict JSON 往返 + 旧档缺字段容错 ——
	_reset_state()
	WineEffects.apply_wine("wine_sorghum", null, 1.0)
	_gs.burn_next_stacks = 2
	_gs.statuses["poison"] = true
	var saved: Dictionary = _gs.to_dict()
	var roundtrip: Variant = JSON.parse_string(JSON.stringify(saved))
	_check(roundtrip is Dictionary, "存档 JSON 可解析")
	_gs.from_dict(roundtrip)
	_check(WineEffects.active_buffs().size() == 1, "JSON 往返后酒 buff 保留")
	_check(_gs.burn_next_stacks == 2, "JSON 往返后灼烧层数保留")
	_check(bool(_gs.statuses.get("poison", false)), "JSON 往返后负面状态保留")
	# 旧档（无新字段）：容错回默认
	_gs.from_dict({})
	_check(WineEffects.active_buffs().is_empty(), "旧档缺字段：酒 buff 回空")
	_check(_gs.burn_next_stacks == 0, "旧档缺字段：灼烧层数回 0")
	_check(_gs.statuses.is_empty(), "旧档缺字段：负面状态回空")

	# —— 13) reset() 干净 ——
	WineEffects.apply_wine("wine_sorghum", null, 1.0)
	WineEffects.apply_wine("wine_shaodaozi", null, 1.0)
	_gs.statuses["poison"] = true
	_gs.reset()
	_check(WineEffects.active_buffs().is_empty(), "reset() 清空酒 buff")
	_check(_gs.burn_next_stacks == 0, "reset() 清空灼烧层数")
	_check(_gs.statuses.is_empty(), "reset() 清空负面状态")

	# —— 14) 战斗内：攻击加成 / 灼烧 DoT / 特攻口径 ——
	await _battle_checks()

	_finish()


func _battle_checks() -> void:
	print("[test_wine_effects] 战斗结算检查开始")
	var packed: PackedScene = load("res://scenes/battle/battle.tscn") as PackedScene
	_check(packed != null, "battle.tscn 可加载")
	if packed == null:
		return
	var bm = packed.instantiate()
	root.add_child(bm)
	await process_frame
	await process_frame

	_reset_state()
	bm.start_battle({"enemies": ["m1_scarecrow"], "boss": "", "area_id": "area_01"})
	await process_frame
	await process_frame
	_check(bm.is_active(), "战斗启动成功")
	var enemies: Array = bm.get_enemies()
	_check(enemies.size() == 1, "生成 1 个敌人（实际 %d）" % enemies.size())
	if enemies.is_empty():
		bm.queue_free()
		return
	var enemy = enemies[0]
	enemy.set_process(false)  # 冻结敌人 AI，只验玩家结算
	var p = bm.get_player()
	_check(p != null and p.has_method("get_attack_damage"), "战斗玩家具备 get_attack_damage")

	# 基线伤害（无酒、无醉意、无暴击）
	p.global_position = enemy.global_position + Vector2(-46.0, 0.0)
	var hp0: int = int(enemy.hp)
	p.emit_signal("attack_requested", p.global_position, Vector2.RIGHT, int(p.get_attack_damage()), 90.0)
	var hp1: int = int(enemy.hp)
	var d0: int = hp0 - hp1
	_check(d0 > 0, "基线普攻命中敌人（%d 伤害）" % d0)

	# 高粱烧 +15%：第二次普攻伤害应明显高于基线
	WineEffects.apply_wine("wine_sorghum", p, 1.0)
	_check(int(p.get_attack_damage()) == int(round(120.0 * 1.15)), "世界/战斗玩家攻击已含酒攻 +15%%（基础 120 → %d）" % int(p.get_attack_damage()))
	var hp2: int = int(enemy.hp)
	p.emit_signal("attack_requested", p.global_position, Vector2.RIGHT, int(p.get_attack_damage()), 90.0)
	var hp3: int = int(enemy.hp)
	var d1: int = hp2 - hp3
	_check(d1 > d0, "酒攻加成后伤害高于基线（%d vs %d）" % [d1, d0])
	_check(absf(float(d1) - round(float(d0) * 1.15)) <= 2.0, "伤害差值符合 +15%% 口径（基线 %d，加成 %d）" % [d0, d1])

	# 烧刀子：命中挂 3 层灼烧，DoT 每 0.5s 结算
	WineEffects.apply_wine("wine_shaodaozi", p, 1.0)
	var hp4: int = int(enemy.hp)
	p.emit_signal("attack_requested", p.global_position, Vector2.RIGHT, int(p.get_attack_damage()), 90.0)
	_check(int(enemy.burn_stacks) == 3, "普攻附带 3 层灼烧（实际 %d 层）" % int(enemy.burn_stacks))
	var hp_after_hit: int = int(enemy.hp)
	# 推进 1.0s（两拍 DoT），敌人不应被 AI 杀掉
	for i in 70:
		await process_frame
	var hp5: int = int(enemy.hp)
	_check(hp5 < hp_after_hit, "灼烧 DoT 造成持续伤害（%d → %d）" % [hp_after_hit, hp5])
	var dot_total: int = hp_after_hit - hp5
	_check(dot_total >= 4, "1s 内灼烧 DoT 至少 4 点（每层每秒 2 点，实际 %d）" % dot_total)

	# 挥空返还：未命中时预留灼烧层数不清零，下一击命中才消耗（P1-1）
	enemy.burn_stacks = 0
	enemy.burn_time = 0.0
	enemy.max_hp = 9999
	enemy.hp = 9999
	WineEffects.apply_wine("wine_shaodaozi", p, 1.0)
	_check(_gs.burn_next_stacks == 3, "烧刀子登记 3 层待普攻灼烧（实际 %d）" % _gs.burn_next_stacks)
	var stacks_before: int = int(enemy.burn_stacks)
	p.global_position = enemy.global_position + Vector2(900.0, 0.0)
	p.emit_signal("attack_requested", p.global_position, Vector2.RIGHT, int(p.get_attack_damage()), 90.0)
	_check(_gs.burn_next_stacks == 3, "普攻挥空返还灼烧层数（未消耗，剩余 %d）" % _gs.burn_next_stacks)
	_check(int(enemy.burn_stacks) == stacks_before, "挥空不给敌人挂灼烧")
	p.global_position = enemy.global_position + Vector2(-46.0, 0.0)
	p.emit_signal("attack_requested", p.global_position, Vector2.RIGHT, int(p.get_attack_damage()), 90.0)
	_check(_gs.burn_next_stacks == 0, "命中后消耗预留灼烧层数")
	_check(int(enemy.burn_stacks) == stacks_before + 3, "命中敌人挂上 3 层灼烧（实际 %d 层）" % int(enemy.burn_stacks))

	# 黄泉酿对鬼类特攻：换一个鬼系敌人配置校验
	var ghost_row: Dictionary = _dt.get_row("monsters", "m2_turnback", "monster_id")
	if not ghost_row.is_empty():
		var ghost_env = _make_env(ghost_row)
		WineEffects.apply_wine("wine_huangquan", p, 1.0)
		_check(is_equal_approx(WineEffects.ghost_slayer_bonus_vs(ghost_env), 0.50), "黄泉酿对鬼类敌人 +50%（战斗节点字段判定）")
		ghost_env.free()

	# P2-1：faction 列优先判定，关键字仅兜底
	WineEffects.apply_wine("wine_leiyin", p, 1.0)
	var guard_row: Dictionary = _dt.get_row("monsters", "m6_guard", "monster_id")
	var monkey_row: Dictionary = _dt.get_row("monsters", "m4_watermonkey", "monster_id")
	if not guard_row.is_empty():
		var guard = _make_env(guard_row)
		_check(is_equal_approx(WineEffects.thunder_bonus_vs(guard), 0.0), "兵符守卫属 human，不吃雷音阴邪特攻")
		guard.free()
	if not monkey_row.is_empty():
		var monkey = _make_env(monkey_row)
		_check(is_equal_approx(WineEffects.thunder_bonus_vs(monkey), WineEffects.THUNDER_VS_YINXIE), "水猴子属 yinxie，吃雷音特攻")
		monkey.free()
	WineEffects.apply_wine("wine_huangquan", p, 1.0)
	var olddream_row: Dictionary = _dt.get_row("monsters", "m8_olddream", "monster_id")
	if not olddream_row.is_empty():
		var dream = _make_env(olddream_row)
		_check(is_equal_approx(WineEffects.ghost_slayer_bonus_vs(dream), WineEffects.GHOST_SLAYER_BONUS), "旧梦残影属 ghost，吃黄泉酿特攻")
		dream.free()

	bm.queue_free()
	await process_frame
	_reset_state()


func _make_env(row: Dictionary):
	var e = load("res://scripts/battle/battle_enemy.gd").new()
	e.configure({
		"id": str(row.get("monster_id", "")), "name": str(row.get("name", "")),
		"kind": str(row.get("kind", "normal")), "level": _dt.to_int(row.get("level", 1), 1),
		"max_hp": _dt.to_int(row.get("hp", 80), 80), "attack": _dt.to_int(row.get("attack", 14), 14),
		"defense": _dt.to_int(row.get("defense", 0), 0), "speed": _dt.to_number(row.get("speed", 90.0), 90.0),
		"description": str(row.get("description", "")), "faction": str(row.get("faction", "none")),
	})
	return e


func _finish() -> void:
	print("[test_wine_effects] 检查 %d 项，失败 %d 项" % [_checks, _fails.size()])
	if not _fails.is_empty():
		for f in _fails:
			print("  - ", f)
		print("TEST_RESULT=FAIL")
	else:
		print("TEST_RESULT=PASS")
	quit(0 if _fails.is_empty() else 1)
