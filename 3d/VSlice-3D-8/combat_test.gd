extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const PrologueSave := preload("res://scripts/PrologueSave.gd")
const CombatSystem := preload("res://scripts/CombatSystem.gd")
const WhiteboxExporter := preload("res://scripts/WhiteboxExporter.gd")

var main: Node3D = null
var checks: int = 0
var fails: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(label: String, cond: bool) -> void:
	checks += 1
	if cond:
		print("  OK  ", label)
	else:
		fails.append(label)
		print("  FAIL", label)

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame

func _key(k: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = k
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	await physics_frame
	await physics_frame
	var up := InputEventKey.new()
	up.keycode = k
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame
	await physics_frame

func _right_mouse(pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = pressed
	e.position = Vector2(640.0, 360.0)
	Input.parse_input_event(e)
	await process_frame
	await physics_frame
	await physics_frame

func _spawn_selected(school_index: int, talent_ids: Array = [], pts: Dictionary = {}) -> Node3D:
	var m: Node3D = MAIN_SCENE.instantiate()
	root.add_child(m)
	current_scene = m
	await _frames(3)
	var pro = m.prologue
	pro.debug_complete_opening()
	await _frames(1)
	pro.debug_complete_wake()
	await _frames(2)
	pro.debug_complete_binding()
	await _frames(1)
	pro.on_panel_opened()
	pro.debug_open_selection(false)
	await _frames(1)
	var sel = m.select_ui
	if talent_ids.is_empty():
		sel.debug_fill_default()
	else:
		sel.talent_pick.assign(talent_ids)
		sel.points.clear()
		for a in PrologueConfig.ATTRIBUTES:
			sel.points[str(a["id"])] = 0
		for k in pts.keys():
			sel.points[k] = int(pts[k])
	sel.school_index = school_index
	sel.try_confirm()
	await _frames(3)
	return m

func _free_main() -> void:
	if main != null and is_instance_valid(main):
		main.queue_free()
		await process_frame
		await physics_frame
	main = null

func _enemy_of(kind: String) -> Node:
	for e in main.chapter1.enemies:
		if is_instance_valid(e) and str(e.kind) == kind and not bool(e.dead):
			return e
	return null

func _run() -> void:
	print("=== VSlice-3D-7 战斗深度最小闭环验收 ===")
	PrologueSave.clear()
	main = await _spawn_selected(0)
	var combat = main.combat
	var player = main.player
	var hud = main.hud
	_check("选角后战斗系统就绪", combat != null and player.combat == combat and hud != null)
	_check("Q/E 已归还技能：初始无技能冷却且灵力满", combat.mp == combat.max_mp and combat.skill_cooldown("q") <= 0.0)
	_check("HUD 战斗面板与 5 格格挡值可见", main.combat_pres != null and main.combat_pres._lt_bg.visible and main.combat_pres._block_pips.size() == GameConfig.BLOCK_MAX_PIPS and hud.wine_labels.size() == 4)
	_check("醉意与体力/格挡分栏显示", hud.tipsy_label != null and hud.tipsy_label.text.contains("醉意") and hud.stam_label.text.contains("体力"))

	print("--- 1 醉意五档：数值/档位/大醉霸体 ---")
	combat.set_tipsy(0)
	_check("清醒 0：无攻击加成", is_equal_approx(combat.tipsy_attack_mult(), 0.0) and combat.tier_name() == "清醒")
	combat.set_tipsy(25)
	_check("微醺 25：攻击 +8% 移速 +5%", is_equal_approx(combat.tipsy_attack_mult(), 0.08) and is_equal_approx(combat.tipsy_speed_mult(), 1.05))
	combat.set_tipsy(45)
	_check("半醉 45：攻击 +18% 暴击 +10%", is_equal_approx(combat.tipsy_attack_mult(), 0.18) and is_equal_approx(combat.tipsy_crit_bonus(), 0.10))
	combat.set_tipsy(65)
	_check("大醉 65：攻击 +30% 可见部分隐藏物", is_equal_approx(combat.tipsy_attack_mult(), 0.30) and combat.hidden_reveal_level() == 1)
	main._update_hidden_placeholders()
	_check("大醉：隐藏物占位只显示第 1 个", main._hidden_props[0].visible and not main._hidden_props[1].visible and not main._hidden_props[2].visible)
	combat.set_tipsy(90)
	_check("醉生 90：攻击 +50% 暴击 +20% 可见全部隐藏物", is_equal_approx(combat.tipsy_attack_mult(), 0.50) and is_equal_approx(combat.tipsy_crit_bonus(), 0.20) and combat.hidden_reveal_level() == 2)
	main._update_hidden_placeholders()
	_check("醉生：3 个隐藏物占位全部可见", main._hidden_props[0].visible and main._hidden_props[1].visible and main._hidden_props[2].visible)
	combat.set_tipsy(59)
	combat.parry_timer = 0.0
	combat.parry_tier_armed = false
	var ev: Dictionary = combat.add_tipsy(1)
	_check("进入大醉（60）立刻获得 3 秒霸体", bool(ev.get("changed", false)) and bool(ev.get("parry_granted", false)) and combat.parry_timer >= 2.9)
	combat.parry_timer = 0.0
	combat.add_tipsy(5)
	_check("霸体不因继续饮酒无限叠加", combat.parry_timer == 0.0)
	combat.set_tipsy(10)
	combat.tipsy_decay_acc = 0.0
	for i in range(4):
		combat.tick(4.0, false, true, player)
	_check("脱战每 4 秒醉意 -1（4 次后 10→6）", int(round(combat.tipsy)) == 6)
	combat.tick(8.0, true, true, player)
	_check("战斗每 8 秒醉意 -1", int(round(combat.tipsy)) == 5)

	print("--- 2 快捷栏 1–4：四种酒效果/数量/醉意 ---")
	combat.reset()
	combat.set_tipsy(0)
	player.max_hp = 100
	player.hp = 40
	var r1: Dictionary = combat.request_drink(1)
	_check("按 1 进入喝酒动作且消耗 1 瓶浊酒", bool(r1.get("ok", false)) and combat.drink_timer > 0.0 and combat.wine_counts[0] == GameConfig.WINE_DEFAULT_COUNT - 1)
	combat.tick(0.7, false, true, player)
	var s1: int = combat.consume_finished_drink()
	main._finish_drink(s1)
	_check("浊酒：回复 25% 生命", player.hp == 65)
	_check("浊酒：醉意 +12", int(round(combat.tipsy)) == 12)
	combat.mp = 0
	combat.request_drink(2)
	combat.tick(0.7, false, true, player)
	main._finish_drink(combat.consume_finished_drink())
	_check("青梅酿：回复 30% 灵力（含途中自然回复）", combat.mp >= 30 and combat.mp <= 36)
	combat.attack_buff_timer = 0.0
	combat.request_drink(3)
	combat.tick(0.7, false, true, player)
	main._finish_drink(combat.consume_finished_drink())
	_check("高粱烧：20 秒攻击 +15%", combat.attack_buff_timer >= 19.9 and is_equal_approx(combat.attack_buff_value, 0.15))
	combat.request_drink(4)
	combat.tick(0.7, false, true, player)
	main._finish_drink(combat.consume_finished_drink())
	_check("竹叶青：15 秒闪避 +20%", combat.dodge_buff_timer >= 14.9 and is_equal_approx(combat.dodge_buff_value, 0.20))
	_check("四酒醉意累加 12+10+18+16=56", int(round(combat.tipsy)) == 56)
	combat.wine_counts[0] = 0
	var empty: Dictionary = combat.request_drink(1)
	_check("数量为 0 时不能喝且提示 empty", not bool(empty.get("ok", false)) and str(empty.get("reason", "")) == "empty")
	combat.wine_counts[0] = 2
	combat.attack_buff_timer = 0.0
	combat.attack_buff_value = 0.0
	combat.dodge_buff_timer = 0.0
	combat.dodge_buff_value = 0.0
	combat.debug_force_no_dodge = true
	player.invuln_timer = 0.0
	player.hp = 80
	combat.request_drink(3)
	var before_count: int = combat.wine_counts[2]
	player.take_damage(10, Vector3(0.0, 0.0, 1.0), false, "test", true)
	_check("喝酒受击打断且酒已消耗（白喝）", combat.drink_timer == 0.0 and combat.wine_counts[2] == before_count and combat.attack_buff_timer == 0.0)
	_check("被打断不结算酒效果（攻击 buff 未生效）", combat.attack_buff_value == 0.0)
	combat.wine_lure_timer = GameConfig.WINE_LURE_TIME
	main._try_ultimate()
	_check("X 酒引大招：消耗 8 秒酒引并只走占位接口", combat.wine_lure_timer == 0.0)

	print("--- 3 右键格挡：正面 -70% / 背击不挡 / 5 格破防 ---")
	player.hp = 100
	player.max_hp = 100
	player.hit_stun_timer = 0.0
	player.invuln_timer = 0.0
	combat.block_pips = 0
	combat.block_gain_cd = 0.0
	combat.block_break_timer = 0.0
	combat.block_idle_timer = 0.0
	combat.block_decay_acc = 0.0
	player.global_position = Vector3(0.0, 0.0, 0.0)
	player.velocity = Vector3.ZERO
	await _frames(2)
	var rb := InputEventMouseButton.new()
	rb.button_index = MOUSE_BUTTON_RIGHT
	rb.pressed = true
	player._unhandled_input(rb)
	_check("鼠标右键映射为格挡请求", player.block_requested)
	player.block_requested = true
	await _frames(2)
	_check("按住鼠标右键进入格挡（仅地面）", player.blocking)
	player.facing_dir = Vector3(0.0, 0.0, -1.0)
	player.take_damage(20, Vector3(0.0, 0.0, 1.0), false, "test", true)
	_check("正面格挡：伤害 -70%（20→5，含铁骨头 0.85）", player.hp == 95 and combat.block_pips == 1)
	_check("格挡成功不触发受击硬直", player.hit_stun_timer == 0.0)
	player.invuln_timer = 0.0
	player.hp = 100
	player.take_damage(20, Vector3(0.0, 0.0, -1.0), false, "test", true)
	_check("背面攻击不能格挡（20×0.85=17）", player.hp == 83 and combat.block_pips == 1)
	_check("背击正常触发 0.45 秒受击硬直", player.hit_stun_timer > 0.4)
	player.block_requested = false
	await _frames(2)
	_check("松开右键退出格挡", not player.blocking)
	player.hit_stun_timer = 0.0
	combat.block_pips = 0
	var last_break: Dictionary = {}
	for i in range(GameConfig.BLOCK_MAX_PIPS):
		combat.block_gain_cd = 0.0
		last_break = combat.on_block_success()
	_check("格挡值满 5 格触发破防", bool(last_break.get("break", false)) and combat.block_pips == 5)
	_check("破防喘气 2.5 秒", combat.block_break_timer >= 2.49)
	combat.tick(2.6, false, false, player)
	_check("喘气结束清空格挡值", combat.block_break_timer == 0.0 and combat.block_pips == 0)
	player.hit_stun_timer = 0.0
	player.invuln_timer = 0.0
	player.hp = 100
	combat.set_tipsy(65)
	combat.parry_timer = GameConfig.TIPSY_PARRY_TIME
	player.take_damage(20, Vector3(0.0, 0.0, 1.0), false, "test", true)
	_check("霸体：受到伤害 -30% 且不受击硬直（20×0.85×0.7=12）", player.hp == 88 and player.hit_stun_timer == 0.0)
	player.hp = 100
	player.invuln_timer = 0.0
	player.take_damage(20, Vector3(0.0, 0.0, 1.0), false, "moon", false)
	_check("规则报应/月砸等不可格挡来源按原伤害结算", player.hp == 83)

	print("--- 4 体力方案 A：消耗/延迟/恢复/不足提示 ---")
	combat.set_tipsy(0)
	combat.stamina = 100.0
	combat.stamina_regen_delay = 0.0
	player.dodge_cd_timer = 0.0
	player.dodge_timer = 0.0
	player.hit_stun_timer = 0.0
	player.global_position = Vector3(0.0, 0.0, 0.0)
	player.velocity = Vector3.ZERO
	await _frames(2)
	await _key(KEY_SHIFT)
	_check("地面翻滚消耗 20 体力", combat.stamina <= 80.1 and combat.stamina >= 79.0 and player.dodge_timer > 0.0)
	combat.stamina = 50.0
	combat.stamina_regen_delay = 0.0
	combat.tick(1.0, true, false, player)
	_check("战斗内恢复 18/秒", is_equal_approx(combat.stamina, 68.0))
	combat.stamina = 50.0
	combat.stamina_regen_delay = 0.0
	combat.tick(1.0, false, false, player)
	_check("脱战恢复 30/秒", is_equal_approx(combat.stamina, 80.0))
	combat.stamina = 5.0
	combat.stamina_regen_delay = 0.0
	player.dodge_cd_timer = 0.0
	player.dodge_timer = 0.0
	await _key(KEY_SHIFT)
	_check("体力不足：地面翻滚不触发也不硬直", player.dodge_timer <= 0.0 and combat.stamina < 20.0)
	_check("体力不足：飘字提示已发出", hud.toast_label.text.contains("体力不足") or hud.toast_queue.size() > 0)
	combat.stamina = 5.0
	player.velocity = Vector3(0.0, 0.0, 0.0)
	player.hit_stun_timer = 0.0
	await _key(KEY_SPACE)
	_check("体力不足：一段跳不触发", player.velocity.y <= 0.5 and combat.stamina < 20.0)
	combat.stamina = 100.0
	player.global_position = Vector3(0.0, 3.0, 0.0)
	player.velocity = Vector3.ZERO
	player.air_dodge_used = false
	player.dodge_timer = 0.0
	await _key(KEY_SHIFT)
	_check("空中翻滚消耗 25 且每轮离地 1 次", player.air_dodge_used and combat.stamina <= 75.1 and combat.stamina >= 74.0)
	var air_st: float = combat.stamina
	await _key(KEY_SHIFT)
	_check("空中第二次翻滚被拒绝且不扣体力", combat.stamina >= air_st - 0.01)
	player.global_position = Vector3(0.0, 0.0, 0.0)
	player.velocity = Vector3.ZERO
	await _frames(3)

	print("--- 5 3D 高度带与月砸：房梁免伤/地面受击 ---")
	_check("slam 高度带 0–0.36", combat.height_band_ok("slam", 0.0, 0.36) and not combat.height_band_ok("slam", 0.0, 0.37))
	_check("low_sweep 高度带 0–0.88", combat.height_band_ok("low_sweep", 0.0, 0.88) and not combat.height_band_ok("low_sweep", 0.0, 0.89))
	_check("anti_air 高度带 0.80–1.80", combat.height_band_ok("anti_air", 0.0, 0.80) and not combat.height_band_ok("anti_air", 0.0, 0.79))
	_check("air_attack 高度带 -0.36–+0.24", combat.height_band_ok("air_attack", 1.0, 0.64) and not combat.height_band_ok("air_attack", 1.0, 1.30))
	_check("玩家地面普攻不命中 1.2 m 高目标", not main.attack_height_ok(0.0, 1.2) and main.attack_height_ok(0.0, 0.3))
	main.boss._target = player
	player.global_position = GameConfig.MOON_FALL_POS
	_check("月砸 slam：地面玩家受满伤", main.boss._compute_moon_damage() == GameConfig.MOON_DAMAGE)
	player.global_position = Vector3(GameConfig.BEAM_POS.x, GameConfig.BEAM_TOP_Y, GameConfig.BEAM_POS.z)
	_check("月砸 slam：房梁顶玩家不扣血", main.boss._compute_moon_damage() == 0)
	player.global_position = Vector3(GameConfig.MOON_FALL_POS.x, 1.0, GameConfig.MOON_FALL_POS.z)
	_check("月砸 slam：跳离地面（>0.36）不扣血", main.boss._compute_moon_damage() == 0)
	main.boss.global_position = Vector3(0.0, 0.0, 0.0)
	player.global_position = Vector3(0.0, 1.2, 0.0)
	_check("Boss 横扫 low_sweep：跳跃高度超出不判定", not main.boss._height_ok_from("low_sweep", 0.0))
	player.global_position = Vector3(0.0, 0.8, 0.0)
	_check("Boss 横扫 low_sweep：低空仍会被扫到", main.boss._height_ok_from("low_sweep", 0.0))
	player.global_position = Vector3(0.0, 0.0, 0.0)

	print("--- 6 四流派 Q/E 最小技能差异 ---")
	combat.skill_cd["q"] = 0.0
	combat.mp = combat.max_mp
	combat.sword_qi = 3
	var yaw0: float = main.camera_rig.yaw
	await _key(KEY_Q)
	_check("Q 不再旋转镜头", is_equal_approx(main.camera_rig.yaw, yaw0))
	_check("剑修 Q「挑灯」：消耗全部剑气并进入冷却（qi=%d cd=%.2f mp=%d）" % [combat.sword_qi, combat.skill_cooldown("q"), combat.mp], combat.sword_qi == 0 and combat.skill_cooldown("q") > 0.0 and combat.mp < combat.max_mp)
	_check("剑修技能名严格取自计划书技能池", str(GameConfig.SKILLS["sword"]["q"]["name"]) == "挑灯" and str(GameConfig.SKILLS["sword"]["e"]["name"]) == "点星")
	combat.skill_cd["e"] = 0.0
	combat.mp = combat.max_mp
	await _key(KEY_E)
	_check("剑修 E「点星」：远程剑气进入冷却", combat.skill_cooldown("e") > 0.0 and combat.mp == combat.max_mp - 25)
	combat.skill_cd["ctrl"] = 0.0
	await _key(KEY_CTRL)
	_check("技能 3 保留占位（不消耗灵力/不进入冷却）", combat.skill_cooldown("ctrl") == 0.0)
	await _free_main()

	main = await _spawn_selected(1)
	combat = main.combat
	player = main.player
	combat.set_tipsy(90)
	combat.mp = combat.max_mp
	await _key(KEY_Q)
	_check("酒修 Q「温酒」：高醉意获得 25% 攻击加成", is_equal_approx(combat.attack_buff_value, 0.25) and combat.attack_buff_timer >= 9.9)
	combat.skill_cd["e"] = 0.0
	combat.mp = combat.max_mp
	await _key(KEY_E)
	_check("酒修 E「泼酒」：冷却生效且随醉意提高倍率", combat.skill_cooldown("e") > 0.0 and float(GameConfig.SKILLS["wine"]["e"]["damage_by_tier"][4]) == 2.0)
	await _free_main()

	main = await _spawn_selected(2)
	combat = main.combat
	player = main.player
	var straw: Node = _enemy_of("straw_king")
	if straw == null:
		straw = _enemy_of("field_dummy")
	if straw != null:
		straw.activate(player)
		player.global_position = straw.global_position + Vector3(0.0, 0.0, 1.6)
	player.velocity = Vector3.ZERO
	combat.mp = combat.max_mp
	await _key(KEY_Q)
	_check("体修 Q「踏地」：范围震地并短暂控制", straw != null and (bool(straw.get("dead")) or float(straw.get("stun_timer")) > 0.0) and combat.skill_cooldown("q") > 0.0)
	combat.skill_cd["e"] = 0.0
	combat.mp = combat.max_mp
	await _key(KEY_E)
	_check("体修 E「熊抱」：自身获得 2 秒霸体", combat.parry_timer >= 1.9 and combat.skill_cooldown("e") > 0.0)
	await _free_main()

	main = await _spawn_selected(3)
	combat = main.combat
	player = main.player
	combat.mp = combat.max_mp
	main._active_zones.clear()
	await _key(KEY_Q)
	_check("旁门 Q「毒瘴」：生成持续伤害区域", main._active_zones.size() == 1 and combat.skill_cooldown("q") > 0.0)
	combat.skill_cd["e"] = 0.0
	combat.mp = combat.max_mp
	await _key(KEY_E)
	_check("旁门 E「贴符」：远程符咒进入冷却", combat.skill_cooldown("e") > 0.0)

	print("--- 7 选角 3 天赋 + 10 点属性实际生效 ---")
	await _free_main()
	main = await _spawn_selected(0, ["sharpeye", "bigdrinker", "drunkpower"], {"mp": 2, "crit": 5, "dodge": 3})
	combat = main.combat
	player = main.player
	_check("10 点属性映射灵力：100 + 2×5 = 110", combat.max_mp == 110 and combat.mp == 110)
	_check("眼尖 + 剑修 + 5 点暴击 = 19%（基础 5% 上限 60%）", is_equal_approx(combat.crit_chance(), 0.19))
	_check("3 点闪避 = 1.8%（上限 30%）", is_equal_approx(combat.dodge_chance(), 0.018))
	combat.set_tipsy(0)
	var gain: Dictionary = combat.add_tipsy(20)
	_check("大酒量 +20：醉意增长 -10%（20→18）", int(gain.get("gain", 0)) == 18)
	combat.set_tipsy(65)
	_check("一醉方休：醉意 ≥60 攻击 ×1.15 叠加档位 +30%", is_equal_approx(combat.attack_multiplier(), 1.30 * 1.15))
	var cs2 := CombatSystem.new()
	cs2.apply_bonuses({"stunned_damage_bonus": 0.20})
	_check("醉打金枝：对眩晕目标伤害 +20%", is_equal_approx(cs2.stunned_multiplier(), 1.20))
	_check("攻击属性映射：剑修 +6% → 普攻 21", main.prologue.attack_damage() == 21)
	var cs := CombatSystem.new()
	cs.apply_bonuses({"tipsy_gain_mult": 0.75})
	var qian: Dictionary = cs.add_tipsy(20)
	_check("千杯不醉：醉意增长 -25%（20→15）", int(qian.get("gain", 0)) == 15)

	print("--- 8 灵力消耗/冷却与受伤结算字段 ---")
	combat.mp = 100
	combat.skill_cd["q"] = 0.0
	await _key(KEY_Q)
	var dmg_probe: int = main._player_hit_damage()
	_check("技能耗灵力且命中结果事件写入 Hy", combat.mp <= 100 and combat.mp >= 70 and combat.skill_cooldown("q") > 0.0 and dmg_probe > 0 and not combat.last_attack_event.is_empty())
	combat.mp = 0
	combat._mp_frac = 0.0
	combat.skill_cd["q"] = 0.0
	await _key(KEY_Q)
	_check("灵力不足：技能不触发", combat.mp == 0 and combat.skill_cooldown("q") == 0.0)
	player.hp = 100
	player.invuln_timer = 0.0
	player.hit_stun_timer = 0.0
	player.blocking = false
	player.combat.blocking = false
	player.take_damage(20, Vector3(0.0, 0.0, 1.0), false, "test", true)
	_check("伤害结果事件：raw/final/blocked/parried/dodged 齐全", int(combat.last_damage_event.get("raw", 0)) == 20 and int(combat.last_damage_event.get("final", 0)) > 0 and combat.last_damage_event.has("blocked") and combat.last_damage_event.has("dodged"))

	print("--- 9 R 重置战斗状态（不回归） ---")
	combat.set_tipsy(88)
	combat.wine_counts[0] = 0
	combat.block_pips = 3
	combat.stamina = 12.0
	main.restart_run(false)
	await _frames(3)
	_check("R 重置醉意/格挡值/体力/酒数量", main.combat.tipsy == 0.0 and main.combat.block_pips == 0 and is_equal_approx(main.combat.stamina, GameConfig.STAMINA_MAX) and main.combat.wine_counts[0] == GameConfig.WINE_DEFAULT_COUNT)
	_check("R 重置回序章且不沿用战斗状态", not main.prologue.mainline_started and main.combat.drink_timer == 0.0 and main.player.blocking == false)

	print("--- 10 HUD/键位/旧项不回退 ---")
	_check("键位表无 J/K 且含右键格挡/Q/E 技能/1–4 酒", not GameConfig.KEYS_TEXT.contains("J") and not GameConfig.KEYS_TEXT.contains("K") and GameConfig.KEYS_TEXT.contains("右键 格挡") and GameConfig.KEYS_TEXT.contains("Q/E") and GameConfig.KEYS_TEXT.contains("1–4 喝酒"))
	_check("规范：格挡/体力/醉意/复苏度字段分开", GameConfig.BLOCK_MAX_PIPS == 5 and GameConfig.STAMINA_MAX == 100.0 and GameConfig.TIPSY_TIER_NAMES.size() == 5 and GameConfig.RECOVERY_MAX_PIPS == 3)
	_check("千面假人数值未被新系统改写（300 HP / 封禁条 99）", GameConfig.BOSS_MAX_HP == 300 and GameConfig.SEAL_MAX == 99)
	var f7: Dictionary = WhiteboxExporter._flow_combat7()
	_check("F10 导出含 combat7（醉意/酒/格挡/体力/高度带/技能/Hy 字段）", f7.has("tipsy") and f7.has("wine_quickbar") and f7.has("block") and f7.has("stamina") and f7.has("height") and f7.has("school_skills") and f7.has("hy_exposed_fields") and f7["hy_exposed_fields"].size() > 20)

	await _free_main()
	print("")
	print("检查项=%d  失败=%d" % [checks, fails.size()])
	if not fails.is_empty():
		print("失败清单：")
		for f in fails:
			print("  - " + f)
		print("RESULT: FAIL")
	else:
		print("RESULT: ALL PASS")
	quit()
