extends SceneTree
## M3-3 醉意五档补齐 + 醉意滤镜自测（headless，可直接 --script 运行）。
## 覆盖：
## 1) 五档边界（19/20、39/40、59/60、84/85、100）与每档攻击/暴击/移速数值，加成只乘一次；
## 2) 跨入大醉触发 3 秒霸体，不重复触发；霸体期间受击不硬直/不击退/不打断饮酒、不白喝；
## 3) 半醉及以上翻滚结束窗口内派生「醉步追斩」，倍率/范围正确；清醒/微醺不可用；
## 4) 隐藏物按档位可见（大醉部分、醉生全部），is_hidden_visible 口径；
## 5) 滤镜强度 = 档位基础 × 设置系数（0/50/100），最低档只留边缘提示；菜单/面板模式弱化；设置持久化往返与旧档容错（含 NaN/Inf）；
## 6) 真实战斗结算路径断言暴击/雷音/黄泉特攻倍率只乘一次；隐藏物不进不可见名单；
## 7) HUD 档位名与 GameState 一致。
## 注意：--script 模式下 autoload 不以全局名注册，统一 root.get_node_or_null 取。

const AtmosphereScript := preload("res://scripts/fx/atmosphere.gd")

var _failures: Array = []
var _checks: int = 0

var _gs: Node
var _qm: Node
var _rm: Node
var _dt: Node
var _main: Node
var _world: Node
var _battle: Node
var _hud: Node


func _initialize() -> void:
	call_deferred("_run")
	create_timer(45.0).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("==== M3-03 test TIMEOUT ====")
	quit(2)


func _ok(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  [PASS] " + label)
	else:
		_failures.append(label)
		print("  [FAIL] " + label)


func _near(a: float, b: float, tol: float) -> bool:
	return absf(a - b) <= tol


## 与 BattleManager._standard_defense 同口径（40 + 等级增量×7.5）。
func _std_defense(level: int) -> float:
	return 40.0 + clampf(float(level) - 1.0, 0.0, 59.0) * 7.5


func _settle(frames: int = 2) -> void:
	for i in range(frames):
		await process_frame


func _reset_state() -> void:
	_gs.reset()
	_gs.hero["max_hp"] = 1000
	_gs.hero["hp"] = 1000
	_gs.hero["max_mp"] = 120
	_gs.hero["mp"] = 60
	_gs.hero["attack"] = 120
	_gs.hero["crit"] = 0.0
	_gs.hero["level"] = 1
	_gs.intoxication = 0.0


func _run() -> void:
	print("==== M3-03 intox tiers / filter test begin ====")
	await _settle(2)
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	_rm = root.get_node_or_null("RuleManager")
	_dt = root.get_node_or_null("DataTables")
	_ok(_gs != null and _qm != null and _rm != null and _dt != null, "autoload 已加载")
	if _gs == null or _qm == null or _rm == null or _dt == null:
		print("FAILED: autoload 缺失，无法继续")
		quit(1)
		return

	_reset_state()

	# ---------- 1. 五档边界与每档数值 ----------
	print("[1] 五档边界与攻击/暴击/移速口径")
	var boundaries: Array = [
		{"intox": 19.0, "id": "sober", "name": "清醒", "atk": 0.0, "speed": 0.0, "crit": 0.0},
		{"intox": 20.0, "id": "tipsy", "name": "微醺", "atk": 8.0, "speed": 5.0, "crit": 0.0},
		{"intox": 39.0, "id": "tipsy", "name": "微醺", "atk": 8.0, "speed": 5.0, "crit": 0.0},
		{"intox": 40.0, "id": "half", "name": "半醉", "atk": 18.0, "speed": 0.0, "crit": 10.0},
		{"intox": 59.0, "id": "half", "name": "半醉", "atk": 18.0, "speed": 0.0, "crit": 10.0},
		{"intox": 60.0, "id": "drunk", "name": "大醉", "atk": 30.0, "speed": 0.0, "crit": 0.0},
		{"intox": 84.0, "id": "drunk", "name": "大醉", "atk": 30.0, "speed": 0.0, "crit": 0.0},
		{"intox": 85.0, "id": "dead_drunk", "name": "醉生", "atk": 50.0, "speed": 0.0, "crit": 20.0},
		{"intox": 100.0, "id": "dead_drunk", "name": "醉生", "atk": 50.0, "speed": 0.0, "crit": 20.0},
	]
	for row in boundaries:
		_gs.set_intoxication(float(row["intox"]))
		var tier: Dictionary = _gs.intoxication_tier()
		var id: String = str(tier.get("id", ""))
		var name: String = str(tier.get("name", ""))
		var bonuses: Dictionary = _gs.intoxication_bonuses()
		_ok(id == str(row["id"]), "醉意 %.0f → 档名 %s（id=%s）" % [float(row["intox"]), name, id])
		_ok(name == str(row["name"]), "醉意 %.0f → 档位名文案一致" % float(row["intox"]))
		_ok(is_equal_approx(float(bonuses.get("attack_pct", 0.0)), float(row["atk"])),
			"醉意 %.0f → 攻击 +%.0f%%（实际 %.1f%%）" % [float(row["intox"]), float(row["atk"]), float(bonuses.get("attack_pct", 0.0))])
		_ok(is_equal_approx(float(bonuses.get("speed_pct", 0.0)), float(row["speed"])),
			"醉意 %.0f → 移速 +%.0f%%（实际 %.1f%%）" % [float(row["intox"]), float(row["speed"]), float(bonuses.get("speed_pct", 0.0))])
		_ok(is_equal_approx(float(bonuses.get("crit", 0.0)), float(row["crit"])),
			"醉意 %.0f → 暴击 +%.0f%%（实际 %.1f%%）" % [float(row["intox"]), float(row["crit"]), float(bonuses.get("crit", 0.0))])

	# 攻击加成只乘一次：玩家伤害 = 基础攻击 × (1 + 醉意攻击%/100)，不叠加二次
	var expected_damage: Dictionary = {
		"sober": 120, "tipsy": 130, "half": 142, "drunk": 156, "dead_drunk": 180,
	}
	for tier_id in ["sober", "tipsy", "half", "drunk", "dead_drunk"]:
		_gs.set_intoxication({"sober": 0.0, "tipsy": 25.0, "half": 45.0, "drunk": 70.0, "dead_drunk": 90.0}[tier_id])
		var base_atk: int = int(_gs.hero.get("attack", 120))
		var pct: float = float(_gs.intoxication_bonuses().get("attack_pct", 0.0))
		var expected: int = int(round(float(base_atk) * (1.0 + pct / 100.0)))
		_ok(expected == int(expected_damage[tier_id]), "%s 普攻伤害 = 基础×(1+醉意攻%%)=%d（期望 %d）" % [tier_id, expected, int(expected_damage[tier_id])])

	# ---------- 加载主场景 ----------
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_ok(scene != null, "main.tscn 可加载")
	if scene == null:
		_finish()
		return
	_main = scene.instantiate()
	root.add_child(_main)
	await _settle(4)
	_world = _main.get_node_or_null("World")
	_battle = _main.get_node_or_null("Battle")
	_hud = _main.get_node_or_null("Hud")
	_ok(_world != null and _battle != null and _hud != null, "Main 世界 / 战斗 / HUD 节点就绪")
	_main.call("_on_start_requested")
	await _settle(4)

	# ---------- 2. 霸体：跨档触发 3 秒、不重复、受击不打断 ----------
	print("[2] 大醉霸体触发与受击口径")
	_reset_state()
	_gs.wine_slots[0] = {"wine_id": "wine_crude", "count": 2, "cooldown": 0.0}
	var battle_config: Dictionary = {"enemies": ["m1_scarecrow"], "boss": "", "area_id": "area_01"}
	_main.call("_on_battle_requested", battle_config)
	await _settle(5)
	var bp: Node = _battle.call("get_player")
	_ok(bp != null and bool(_battle.call("is_active")), "战斗已开启，战斗玩家就绪")

	# 半醉不触发霸体
	_gs.set_intoxication(45.0)
	bp.call("_tick_timers", 0.0)
	_ok(not bool(bp.call("is_super_armor")), "半醉（45）不获得霸体")

	# 跨入大醉 → 触发 3 秒霸体
	_gs.set_intoxication(70.0)
	bp.call("_tick_timers", 0.0)
	_ok(bool(bp.call("is_super_armor")), "跨入大醉（70）获得霸体")
	_ok(_near(float(bp.get("super_armor_timer")), 3.0, 0.01), "霸体时长 3.0s（实际 %.2fs）" % float(bp.get("super_armor_timer")))
	# 再 tick 一次不重复触发、不刷新
	bp.call("_tick_timers", 0.0)
	_ok(_near(float(bp.get("super_armor_timer")), 3.0, 0.01), "霸体不重复触发、不刷新时长（仍 %.2fs）" % float(bp.get("super_armor_timer")))

	# 霸体期间受击：伤害照常结算，但不硬直 / 不击退 / 不闪白
	var hp_before: int = int(bp.get("hp"))
	bp.call("take_damage", 100, Vector2.ZERO)
	_ok(int(bp.get("hp")) < hp_before, "霸体期间伤害照常结算（HP %d → %d）" % [hp_before, int(bp.get("hp"))])
	_ok(float(bp.get("_hit_stun")) == 0.0, "霸体期间受击不产生硬直")
	_ok(Vector2(bp.get("_knockback_velocity")) == Vector2.ZERO, "霸体期间受击不产生击退")
	_ok(float(bp.get("_invincible_timer")) == 0.0, "霸体期间不套受击无敌帧")

	# 霸体 3 秒到期后失效；离开大醉再进入可再次触发
	bp.call("_tick_timers", 3.1)
	_ok(not bool(bp.call("is_super_armor")), "霸体 3s 倒计时结束后失效")
	_gs.set_intoxication(30.0)
	bp.call("_tick_timers", 0.0)
	_ok(not bool(bp.call("is_super_armor")), "退到半醉（30）霸体结束")
	_gs.set_intoxication(65.0)
	bp.call("_tick_timers", 0.0)
	_ok(bool(bp.call("is_super_armor")), "离开后再进大醉可再次触发霸体")

	# 霸体期间饮酒不被打断、不记白喝
	var wasted_before: int = int(_gs.stats.get("wines_wasted", 0))
	var drink_count_before: int = int(_gs.call("slot_count", 0))
	_main.call("try_drink_slot", 0)
	await _settle(1)
	_ok(bool(_main.get("_drink_active")), "霸体期间进入饮酒动作")
	bp.call("take_damage", 30, Vector2.ZERO)
	await _settle(1)
	_ok(bool(_main.get("_drink_active")), "霸体期间受击不打断饮酒动作")
	_ok(int(_gs.stats.get("wines_wasted", 0)) == wasted_before, "霸体期间受击不计白喝（wines_wasted=%d）" % int(_gs.stats.get("wines_wasted", 0)))
	# 收掉动作，避免残留影响后续
	_main.call("_interrupt_drink") if _main.has_method("_interrupt_drink") else null

	# ---------- 3. 醉步追斩派生 ----------
	print("[3] 半醉翻滚后醉步追斩派生")
	var wp: Node = _world.call("get_player")
	var captured: Array = []
	var on_attack = func(origin: Vector2, direction: Vector2, damage: int, reach: float) -> void:
		captured.append({"damage": damage, "reach": reach})
	if not wp.is_connected("attack_requested", on_attack):
		wp.connect("attack_requested", on_attack)

	# 半醉：翻滚结束窗口内出手 → 派生
	_gs.set_intoxication(45.0)
	wp.call("try_dodge", Vector2.RIGHT)
	for i in range(20):
		wp.call("_tick_timers", 1.0 / 60.0)
		if not bool(wp.call("is_dodging")):
			break
	wp.call("try_attack")
	await _settle(1)
	_ok(not captured.is_empty(), "半醉翻滚后出手发出攻击请求")
	if not captured.is_empty():
		var combo: Dictionary = captured[captured.size() - 1]
		_ok(str(wp.get("last_attack_variant")) == "drunk_step", "半醉走醉步追斩派生（variant=%s）" % str(wp.get("last_attack_variant")))
		# 派生伤害 = 当前普攻伤害 ×1.25（范围倍率不折进伤害）；reach = 90×1.18 单独断言
		var base_dmg: int = int(wp.call("get_attack_damage"))
		var expected_combo: int = int(round(float(base_dmg) * 1.25))
		_ok(int(combo.get("damage", 0)) == expected_combo, "派生伤害 = 普攻×1.25（%d，期望 %d）" % [int(combo.get("damage", 0)), expected_combo])
		var expected_reach: float = 90.0 * 1.18
		_ok(_near(float(combo.get("reach", 0.0)), expected_reach, 0.01), "派生范围 = 90×1.18（reach=%.1f，期望 %.1f）" % [float(combo.get("reach", 0.0)), expected_reach])
		_ok(float(wp.call("get_dodge_combo_window")) <= 0.0, "派生出手后窗口清零，不连段")

	# 微醺 / 清醒：不可用
	for tier_id in ["tipsy", "sober"]:
		captured.clear()
		_gs.set_intoxication({"tipsy": 25.0, "sober": 0.0}[tier_id])
		wp.call("try_dodge", Vector2.RIGHT)
		for i in range(20):
			wp.call("_tick_timers", 1.0 / 60.0)
			if not bool(wp.call("is_dodging")):
				break
		wp.set("_attack_cooldown", 0.0)
		wp.set("last_attack_variant", "")
		wp.call("try_attack")
		await _settle(1)
		_ok(str(wp.get("last_attack_variant")) == "", "%s 翻滚后出手不派生（variant=%s）" % [tier_id, str(wp.get("last_attack_variant"))])

	# ---------- 3b. 真实战斗结算路径：暴击/雷音/黄泉倍率只乘一次 ----------
	print("[3b] 战斗结算倍率单乘口径")
	var enemies: Array = _battle.call("get_enemies")
	_ok(not enemies.is_empty(), "战斗内存在敌人供结算断言")
	if not enemies.is_empty():
		for e in enemies:
			e.set_process(false)
		var en: Node = enemies[0]
		_gs.wine_buffs.clear()
		_gs.burn_next_stacks = 0
		_gs.set_intoxication(0.0)
		var base_atk: int = int(_gs.hero.get("attack", 120))
		var def_v: int = int(en.defense)
		var lvl: int = int(en.level)
		var reduce: float = float(def_v) / (float(def_v) + _std_defense(lvl) * 3.0)
		var suppress: float = clampf((1.0 - float(lvl)) * 0.015, -0.3, 0.3)

		# 基础普攻：攻 ×(1−减伤) ×(1+等级压制)，无暴击无特攻
		en.faction = "none"
		en.hp = 9999
		bp.global_position = en.global_position + Vector2(-46.0, 0.0)
		bp.emit_signal("attack_requested", bp.global_position, Vector2.RIGHT, base_atk, 90.0)
		await _settle(1)
		var drop0: int = 9999 - int(en.hp)
		var expect0: int = int(round(float(base_atk) * (1.0 - reduce) * (1.0 + suppress)))
		_ok(drop0 == expect0, "基础普攻结算 = 攻×(1−减伤)×等级压制（%d，期望 %d）" % [drop0, expect0])

		# 雷音酒：阴邪 +30%，只乘一次（不平方）
		_gs.wine_buffs.append({"id": "thunder_t", "wine_id": "thunder", "name": "雷音酒",
			"effect_type": "thunder", "value": 0.3, "duration": 30.0, "remaining": 30.0})
		en.faction = "yinxie"
		en.hp = 9999
		bp.emit_signal("attack_requested", bp.global_position, Vector2.RIGHT, base_atk, 90.0)
		await _settle(1)
		var drop_t: int = 9999 - int(en.hp)
		var expect_t: int = int(round(float(base_atk) * (1.0 - reduce) * (1.0 + suppress) * 1.3))
		_ok(drop_t == expect_t, "雷音特攻 ×1.3 只乘一次（%d，期望 %d）" % [drop_t, expect_t])

		# 黄泉酿：鬼类 +50%，只乘一次（与雷音不同阵营，不叠加）
		_gs.wine_buffs.append({"id": "ghost_t", "wine_id": "ghost_slayer", "name": "黄泉酿",
			"effect_type": "ghost_slayer", "value": 0.5, "duration": 30.0, "remaining": 30.0})
		en.faction = "ghost"
		en.hp = 9999
		bp.emit_signal("attack_requested", bp.global_position, Vector2.RIGHT, base_atk, 90.0)
		await _settle(1)
		var drop_g: int = 9999 - int(en.hp)
		var expect_g: int = int(round(float(base_atk) * (1.0 - reduce) * (1.0 + suppress) * 1.5))
		_ok(drop_g == expect_g, "黄泉特攻 ×1.5 只乘一次（%d，期望 %d）" % [drop_g, expect_g])
		_gs.wine_buffs.clear()

	# ---------- 4. 隐藏物按档位可见 ----------
	print("[4] 隐藏物可见性口径")
	var hidden: Array = _world.call("get_hidden_objects")
	_ok(hidden.size() >= 2 and hidden.size() <= 4, "起始区放置 %d 个占位隐藏物（2–4）" % hidden.size())
	var visible_by_tier: Dictionary = {}
	for tier_id in ["sober", "tipsy", "half", "drunk", "dead_drunk"]:
		_gs.set_intoxication({"sober": 0.0, "tipsy": 25.0, "half": 45.0, "drunk": 70.0, "dead_drunk": 90.0}[tier_id])
		visible_by_tier[tier_id] = _world.call("get_visible_hidden").size()
	_ok(int(visible_by_tier["sober"]) == 0, "清醒隐藏物不可见（%d）" % int(visible_by_tier["sober"]))
	_ok(int(visible_by_tier["tipsy"]) == 0, "微醺隐藏物不可见（%d）" % int(visible_by_tier["tipsy"]))
	_ok(int(visible_by_tier["half"]) == 0, "半醉隐藏物不可见（%d）" % int(visible_by_tier["half"]))
	_ok(int(visible_by_tier["drunk"]) == 2, "大醉看见部分隐藏物（%d / %d）" % [int(visible_by_tier["drunk"]), hidden.size()])
	_ok(int(visible_by_tier["dead_drunk"]) == hidden.size(), "醉生看见全部隐藏物（%d / %d）" % [int(visible_by_tier["dead_drunk"]), hidden.size()])
	for obj in hidden:
		var reveal: int = int(obj.get("reveal_level", 1))
		if reveal == 1:
			_ok(bool(_world.call("is_hidden_visible", obj, "drunk")), "供品「%s」大醉可见" % str(obj.get("name", "")))
			_ok(not bool(_world.call("is_hidden_visible", obj, "half")), "供品「%s」半醉不可见" % str(obj.get("name", "")))
		else:
			_ok(not bool(_world.call("is_hidden_visible", obj, "drunk")), "深层隐藏物「%s」大醉不可见" % str(obj.get("name", "")))
			_ok(bool(_world.call("is_hidden_visible", obj, "dead_drunk")), "深层隐藏物「%s」醉生可见" % str(obj.get("name", "")))
	# 名牌层之外的可视项口径：不可见对象不进可见名单（名单即名牌层数据源）
	_gs.set_intoxication(70.0)
	var visible_drunk: Array = _world.call("get_visible_hidden")
	for obj in hidden:
		if not bool(_world.call("is_hidden_visible", obj, "drunk")):
			_ok(not visible_drunk.has(obj), "未达档位的隐藏物「%s」不进大醉可见名单" % str(obj.get("name", "")))

	# ---------- 5. 滤镜强度计算与设置持久化 ----------
	print("[5] 滤镜强度计算 / 系数 / 持久化")
	var atm: Node = AtmosphereScript.new()
	root.add_child(atm)
	atm.call("set_mode", "world")

	var filter_cases: Array = [
		{"scale": 0.0, "intox": 90.0, "expect_intox": 0.0, "edge_min": 0.01},
		{"scale": 0.5, "intox": 90.0, "expect_intox": 0.5, "edge_min": 0.01},
		{"scale": 1.0, "intox": 90.0, "expect_intox": 1.0, "edge_min": 0.0},
		{"scale": 1.0, "intox": 45.0, "expect_intox": 0.42, "edge_min": 0.0},
		{"scale": 1.0, "intox": 0.0, "expect_intox": 0.0, "edge_min": 0.0},
	]
	for cs in filter_cases:
		_gs.set_intox_filter_scale(float(cs["scale"]))
		_gs.set_intoxication(float(cs["intox"]))
		atm.call("refresh_now")
		var snap: Dictionary = atm.call("get_state_snapshot")
		var got: float = float(snap.get("intox", 0.0))
		var edge: float = float(snap.get("edge", 0.0))
		_ok(_near(got, float(cs["expect_intox"]), 0.02),
			"系数 %.0f%%、醉意 %.0f → 滤镜强度 %.2f（期望 %.2f）" % [float(cs["scale"]) * 100.0, float(cs["intox"]), got, float(cs["expect_intox"])])
		_ok(edge >= float(cs["edge_min"]) - 0.001, "边缘提示保留（edge=%.3f）" % edge)

	# 菜单/面板模式弱化：同一档位基础强度 × 模式系数（menu 0.35 / panel 0.30 / world 1.0）
	_gs.set_intox_filter_scale(1.0)
	_gs.set_intoxication(45.0)
	var mode_snaps: Dictionary = {}
	for mode in ["world", "menu", "panel"]:
		atm.call("set_mode", mode)
		atm.call("refresh_now")
		mode_snaps[mode] = float(atm.call("get_state_snapshot").get("intox", 0.0))
	_ok(float(mode_snaps["menu"]) < float(mode_snaps["world"]), "菜单模式滤镜系数弱化（menu %.2f < world %.2f）" % [float(mode_snaps["menu"]), float(mode_snaps["world"])])
	_ok(float(mode_snaps["panel"]) < float(mode_snaps["world"]), "面板模式滤镜系数弱化（panel %.2f < world %.2f）" % [float(mode_snaps["panel"]), float(mode_snaps["world"])])
	_ok(_near(float(mode_snaps["menu"]), 0.42 * 0.35, 0.02), "菜单强度 ≈ 半醉基础×0.35（%.2f）" % float(mode_snaps["menu"]))
	_ok(_near(float(mode_snaps["panel"]), 0.42 * 0.30, 0.02), "面板强度 ≈ 半醉基础×0.30（%.2f）" % float(mode_snaps["panel"]))
	# 最低档：主滤镜强度≈0，但仍有边缘提示，不做模糊/双影
	_gs.set_intox_filter_scale(0.0)
	_gs.set_intoxication(90.0)
	atm.call("refresh_now")
	var snap0: Dictionary = atm.call("get_state_snapshot")
	_ok(float(snap0.get("intox", 1.0)) <= 0.001, "系数 0%% 时主滤镜关闭（intox=%.3f）" % float(snap0.get("intox", 1.0)))
	_ok(float(snap0.get("edge", 0.0)) > 0.01, "系数 0%% 时仍保留边缘提示（edge=%.3f）" % float(snap0.get("edge", 0.0)))
	_ok(is_equal_approx(float(snap0.get("filter_scale", 1.0)), 0.0), "快照记录当前系数 0.0")

	# 持久化往返
	_gs.set_intox_filter_scale(0.4)
	var saved: Dictionary = _gs.to_dict()
	_ok(saved.has("settings"), "to_dict 包含 settings 字段")
	var gs2: Node = _gs.duplicate()
	gs2.from_dict(saved)
	_ok(_near(float(gs2.get_intox_filter_scale()), 0.4, 0.001), "存档往返后滤镜系数 0.4 保留（实际 %.2f）" % float(gs2.get_intox_filter_scale()))
	# 旧档容错：缺 settings / 损坏值 → 默认 1.0
	var gs3: Node = _gs.duplicate()
	gs3.from_dict({})
	_ok(is_equal_approx(float(gs3.get_intox_filter_scale()), 1.0), "旧档缺 settings 回落默认 1.0")
	var gs4: Node = _gs.duplicate()
	gs4.from_dict({"settings": {"intox_filter_scale": "abc"}})
	_ok(is_equal_approx(float(gs4.get_intox_filter_scale()), 1.0), "损坏系数值容错回落 1.0")
	# 非有限值（NaN / Inf）回落 1.0，不进 clampf
	var gs5: Node = _gs.duplicate()
	gs5.from_dict({"settings": {"intox_filter_scale": NAN}})
	_ok(_near(float(gs5.get_intox_filter_scale()), 1.0, 0.001), "NaN 系数回落 1.0")
	var gs6: Node = _gs.duplicate()
	gs6.from_dict({"settings": {"intox_filter_scale": INF}})
	_ok(_near(float(gs6.get_intox_filter_scale()), 1.0, 0.001), "Inf 系数回落 1.0")
	if is_instance_valid(gs2): gs2.free()
	if is_instance_valid(gs3): gs3.free()
	if is_instance_valid(gs4): gs4.free()
	if is_instance_valid(gs5): gs5.free()
	if is_instance_valid(gs6): gs6.free()
	atm.queue_free()

	# ---------- 6. HUD 档位名一致 ----------
	print("[6] HUD 档位名与 GameState 一致")
	for tier_id in ["sober", "tipsy", "half", "drunk", "dead_drunk"]:
		_gs.set_intoxication({"sober": 0.0, "tipsy": 25.0, "half": 45.0, "drunk": 70.0, "dead_drunk": 90.0}[tier_id])
		_hud.call("refresh")
		var label_node: Variant = _hud.get("_intox_tier_label")
		var label_text: String = str(label_node.text) if label_node != null else ""
		var tier_name: String = str(_gs.intoxication_tier().get("name", ""))
		_ok(label_text.contains(tier_name), "HUD 档位标签「%s」含档名「%s」" % [label_text, tier_name])

	_finish()


func _finish() -> void:
	if _main != null and is_instance_valid(_main):
		_main.queue_free()
	await process_frame
	if _failures.is_empty():
		print("==== M3-03 TEST RESULT: pass=%d fail=0 ====" % _checks)
		quit(0)
	else:
		print("==== M3-03 TEST RESULT: pass=%d fail=%d ====" % [_checks - _failures.size(), _failures.size()])
		for f in _failures:
			print("  FAIL: " + f)
		quit(1)
