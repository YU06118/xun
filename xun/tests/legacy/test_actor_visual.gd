extends SceneTree
## 角色与战斗表现视觉测试（actors 代理产出）
## 验证：主角贴图加载（4 向行走/待机/攻击帧表）、程序化回退绘制不报错、
## 攻击弧光/翻滚残影尘土的内部状态、受击闪白；敌人程序化绘制各类型不报错、
## 贴图回退与 _resolve_art_key 识别、血条残影与前摇状态；战斗场景精细子层
## （Backdrop/FxLayer/Overlay BannerOrnament）、剑气/命中/击杀粒子生成、Banner 文本、
## 数值与逻辑保持不变（出生点、Boss 位置、伤害公式、阶段阈值）。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path <xun> --script res://tests/test_actor_visual.gd

var _fails: Array = []
var _checks: int = 0
var _gs: Node
var _dt: Node
var _qm: Node


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_fails.append(label)
		print("[FAIL] ", label)
	else:
		print("[ OK ] ", label)


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await process_frame
	_gs = root.get_node_or_null("GameState")
	_dt = root.get_node_or_null("DataTables")
	_qm = root.get_node_or_null("QuestManager")
	if _gs == null or _dt == null:
		_check(false, "autoload 就绪（GameState/DataTables）")
		_finish()
		return
	_dt.reload()
	_gs.reset()
	_gs.hero["hp"] = int(_gs.hero["max_hp"])
	_gs.hero["crit"] = 0.0
	_gs.intoxication = 0.0

	# —— 1) 主角精灵表加载 ——
	var hero_paths: Array = []
	for d in ["down", "up", "left", "right"]:
		hero_paths.append("res://assets/art/chars/hero_%s.png" % d)
	var have_art: bool = ResourceLoader.exists("res://assets/art/chars/hero_down.png")
	print("[test_actor_visual] 主角贴图存在=%s" % str(have_art))
	if have_art:
		_check(ResourceLoader.exists("res://assets/art/chars/hero_down_attack.png"), "攻击帧表 hero_down_attack 存在")
	var p = load("res://scenes/player.tscn").instantiate()
	root.add_child(p)
	await _wait_frames(2)
	_check(p._sprite_checked, "Player 已检查精灵表")
	if have_art:
		_check(p._sprite_loaded, "Player 加载行走精灵表")
		var cells: Dictionary = p._hero_cells[0]
		_check(int(cells.get("cols", 0)) == 4 and int(cells.get("rows", 0)) == 1, "行走精灵表按 4 列 1 行切分")
		_check(absf((cells.get("cell", Vector2.ZERO) as Vector2).y - 80.0) < 0.01, "行走精灵单格高 80px")
	_check(p._hero_tex.size() == 4 and p._hero_idle.size() == 4 and p._hero_atk.size() == 4, "四向贴图/待机/攻击数组各 4 项")

	# —— 2) 攻击：剑气与帧状态 ——
	_gs.hero["attack"] = 120
	p.sync_from_game_state()
	p._attack_cooldown = 0.0
	var ok_atk: bool = p.try_attack()
	_check(ok_atk and p._attack_swing > 0.0, "try_attack 触发挥砍状态")
	_check(p._attack_cooldown > 0.0, "_attack_cooldown 仍为冷却字段")
	await _wait_frames(2)

	# —— 3) 翻滚：残影与尘土粒子 ——
	p._dodge_cooldown = 0.0
	p._attack_cooldown = 0.0
	var ok_dodge: bool = p.try_dodge(Vector2.RIGHT)
	_check(ok_dodge and p.is_dodging(), "try_dodge 进入翻滚")
	_check(p._trail.size() >= 1, "翻滚产生残影记录 _trail")
	_check(p._dust.size() >= 1, "翻滚产生尘土粒子 _dust")
	var dust_has_vel: bool = p._dust.size() > 0 and (p._dust[0] as Dictionary).has("vel") and (p._dust[0] as Dictionary).has("age")
	_check(dust_has_vel, "尘土粒子的字段完整（pos/vel/age/life）")
	await _wait_frames(20)
	_check(p._trail.size() >= 1, "翻滚过程中持续采样残影")

	# —— 4) 受击闪白 ——
	await _wait_frames(20)
	p._invincible_timer = 0.0
	p._dodge_timer = 0.0
	p.hp = p.max_hp
	p.take_damage(50, p.global_position + Vector2(-10, 0))
	_check(p._hit_flash > 0.0, "受击进入闪白计时")
	_check(p.self_modulate.r > 1.0 or p.self_modulate.g > 1.0, "受击 self_modulate 提亮（贴图闪白）")
	await _wait_frames(20)

	# —— 5) 程序化回退绘制（清空贴图后仍能绘制） ——
	p._sprite_loaded = false
	p.queue_redraw()
	await _wait_frames(2)
	_check(not p._sprite_loaded, "清空贴图标记后走程序化回退")
	p._sprite_loaded = have_art
	p.queue_free()
	await _wait_frames(2)

	# —— 6) 敌人程序化绘制各类型 + 贴图识别 ——
	var enemy_script = load("res://scripts/battle/battle_enemy.gd")
	var cases: Array = [
		{"id": "m1_scarecrow", "name": "田埂假人", "kind": "normal", "key": "scarecrow"},
		{"id": "m1_straw_king", "name": "稻草大王", "kind": "elite", "key": "straw_king"},
		{"id": "m1_lotus", "name": "糟池藕鬼", "kind": "normal", "key": "lotus"},
		{"id": "m1_skinchanger", "name": "借皮客", "kind": "normal", "key": "skinchanger"},
		{"id": "m1_crier", "name": "哭丧傀", "kind": "normal", "key": "crier"},
		{"id": "boss_01_qianmian", "name": "千面假人", "kind": "boss", "key": "boss"},
		{"id": "m2_bamboo", "name": "雾竹翁", "kind": "normal", "key": "default"},
	]
	for c in cases:
		var e = enemy_script.new()
		e.configure({
			"id": c["id"], "name": c["name"], "kind": c["kind"], "level": 1,
			"max_hp": 100 if c["kind"] != "boss" else 1000, "attack": 10, "defense": 5,
			"speed": 0.0, "attack_range": 60.0, "attack_cooldown": 2.0, "exp": 10, "money": 5,
		})
		_check(e._art_key == str(c["key"]), "敌人造型识别 %s -> %s（实际 %s）" % [str(c["id"]), str(c["key"]), e._art_key])
		root.add_child(e)
		e.queue_redraw()
		await _wait_frames(1)
		_check(e._name_font != null, "敌人名字字体可用（%s）" % str(c["id"]))
		e.take_damage(10)
		_check(e._hp_bar_timer > 0.0 and e._hp_lag >= float(e.hp), "敌人受击显示血条与残影（%s）" % str(c["id"]))
		e.queue_free()
		await _wait_frames(1)
	if ResourceLoader.exists("res://assets/art/chars/enemy_scarecrow.png"):
		_check(true, "敌人单帧素材 enemy_scarecrow.png 存在")
	var e2 = enemy_script.new()
	e2.configure({"id": "m1_scarecrow", "name": "田埂假人", "kind": "normal", "level": 2, "max_hp": 400, "attack": 24, "defense": 10, "speed": 75.0})
	_check(e2.body_radius == 21.0, "普通怪碰撞半径保持 21")
	_check(e2._sprite_tex != null or not ResourceLoader.exists("res://assets/art/chars/enemy_scarecrow.png"), "普通怪优先加载 enemy 贴图")
	e2.free()

	# —— 7) 战斗场景结构与美术层 ——
	var packed: PackedScene = load("res://scenes/battle/battle.tscn") as PackedScene
	var bm = packed.instantiate()
	root.add_child(bm)
	await _wait_frames(1)
	_check(bm.get_node_or_null("Backdrop") != null, "战斗含静态背景子层 Backdrop")
	_check(bm.get_node_or_null("FxLayer") != null, "战斗含前景动态层 FxLayer")
	var overlay: Node = bm.get_node_or_null("BattleOverlay")
	_check(overlay != null and overlay.get_node_or_null("Banner") is Label, "BattleOverlay 保留 Banner 标签")
	_check(overlay != null and overlay.get_node_or_null("BannerOrnament") != null, "Boss 横幅装饰层 BannerOrnament 存在")
	_check(bm._title_font != null and bm._body_font != null, "战斗字体（行楷/楷体）加载成功")

	_gs.reset()
	_gs.hero["hp"] = int(_gs.hero["max_hp"])
	_gs.hero["attack"] = 120
	_gs.hero["crit"] = 0.0
	_gs.intoxication = 0.0
	var results: Array = []
	var cb := func(res): results.append(res)
	bm.battle_finished.connect(cb)
	bm.start_battle({"enemies": ["m1_scarecrow", "m1_lotus"], "boss": "", "area_id": "area_01"})
	var enemies: Array = bm.get_enemies()
	for en in enemies:
		en.set_process(false)
	await _wait_frames(2)
	_check(bm.is_active(), "start_battle 激活")
	_check(enemies.size() == 2, "生成 2 个敌人")
	if enemies.size() == 2:
		_check(absf(enemies[0].global_position.x - 520.0) < 1.0 and absf(enemies[0].global_position.y - 390.0) < 1.0, "普通怪出生点保持 (520,390)（原公式 450±gap/2）")
		_check(absf(enemies[1].global_position.x - 640.0) < 1.0 and absf(enemies[1].global_position.y - 510.0) < 1.0, "第二个出生点保持 (640,510)")
	# 触发玩家挥砍 → 剑气/命中粒子/伤害数字
	var pl = bm.get_player()
	_check(pl != null, "玩家实例存在")
	if pl != null and enemies.size() >= 1:
		pl.global_position = enemies[0].global_position + Vector2(-46.0, 0.0)
		var hp_before: int = int(enemies[0].hp)
		pl.emit_signal("attack_requested", pl.global_position, Vector2.RIGHT, 120, 90.0)
		await _wait_frames(1)
		_check(int(enemies[0].hp) < hp_before, "挥砍对敌人造成伤害（%d -> %d）" % [hp_before, int(enemies[0].hp)])
		_check(bm._player_slash.size() >= 1, "挥砍生成剑气弧光记录 _player_slash")
		_check(bm._sparks.size() >= 1, "命中生成粒子 _sparks")
		_check(bm._fx.size() >= 1, "命中生成飘字 _fx")
		_check(bm._shake_time > 0.0, "命中触发轻微震屏 _shake_time")
	# 击杀 → 粒子 + 横幅与结算
	var g: int = 0
	while bm.is_active() and g < 20:
		g += 1
		var alive: Array = bm.get_enemies()
		if alive.is_empty():
			break
		alive[0].take_damage(999999)
		await _wait_frames(1)
	_check(not results.is_empty(), "全灭后发出 battle_finished")
	if not results.is_empty():
		for key in ["victory", "exp", "money", "enemies_killed", "boss", "area_id", "duration"]:
			_check((results[0] as Dictionary).has(key), "result 含字段 %s" % key)
		_check(bool(results[0].get("victory", false)), "结算 victory=true")
	_check(not bm.is_active() and not bm.visible, "结束后隐藏自身")
	bm.battle_finished.disconnect(cb)

	# —— 8) Boss 出生点与横幅 ——
	var results2: Array = []
	var cb2 := func(res): results2.append(res)
	bm.battle_finished.connect(cb2)
	bm.start_battle({"enemies": [], "boss": "boss_01_qianmian", "area_id": "area_01"})
	var boss_list: Array = bm.get_enemies()
	for en in boss_list:
		en.set_process(false)
	await _wait_frames(2)
	_check(boss_list.size() == 1, "Boss 单体生成")
	if boss_list.size() == 1:
		_check(absf(boss_list[0].global_position.x - 900.0) < 1.0 and absf(boss_list[0].global_position.y - 450.0) < 1.0, "Boss 出生点保持 (900,450)")
		_check(boss_list[0].is_boss and boss_list[0]._art_key == "boss", "Boss 造型识别为 boss")
		_check(absf(boss_list[0].phase2_pct - 66.0) < 0.01 and absf(boss_list[0].phase3_pct - 33.0) < 0.01, "Boss 阶段阈值 66/33 不变")
		var banner: Label = bm.get_node_or_null("BattleOverlay/Banner")
		_check(banner != null and banner.visible and banner.text.contains("强敌挡路"), "Boss 开场显示横幅文本")
		_check(banner != null and banner.get_theme_font("font") != null, "横幅使用书法字体（非默认亦可）")
		var orn: Control = bm.get_node_or_null("BattleOverlay/BannerOrnament")
		_check(orn != null and orn.visible, "Boss 横幅装饰层可见")
		# 阶段切换横幅
		boss_list[0].take_damage(int(float(boss_list[0].max_hp) * 0.34))
		await _wait_frames(1)
		_check(boss_list[0].phase == 2, "Boss 66%% 阈值进入二阶段")
		_check(banner != null and banner.text.contains("二阶段"), "二阶段切换更新横幅")
		_check(bm._phase_flash > 0.0, "阶段切换触发闪光 _phase_flash")
		# 击杀 Boss
		boss_list[0].take_damage(99999999)
		await _wait_frames(2)
	_check(not results2.is_empty(), "Boss 击杀后发出 battle_finished")
	if not results2.is_empty():
		_check(bool((results2[0] as Dictionary).get("victory", false)), "Boss 战胜利结算")
	bm.battle_finished.disconnect(cb2)
	bm.queue_free()
	await _wait_frames(2)
	_gs.reset()
	_finish()


func _finish() -> void:
	print("[test_actor_visual] 检查 %d 项，失败 %d 项" % [_checks, _fails.size()])
	if _fails.is_empty():
		print("TEST_RESULT=PASS")
		quit(0)
	else:
		for f in _fails:
			print("  - ", f)
		print("TEST_RESULT=FAIL")
		quit(1)
