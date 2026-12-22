## B 方案高度分层（M2）战斗接入测试（headless）
## 覆盖：同层普攻命中、跳起躲地面近战、low_sweep / slam / anti_air 高度带、
## height_ok=false 不扣血、统一入口 legacy_all 回退与 move_id 查表、
## air_cast=0 离地拦截、敌人垂直字段默认值、地面怪不跨高平台、开关关闭放行。
## 运行：$G --headless --path <xun> --script res://tests/test_battle_height.gd

extends SceneTree

const EnemyScript = preload("res://scripts/battle/battle_enemy.gd")

var _pass: int = 0
var _fail: int = 0


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _initialize() -> void:
	_run.call_deferred()


## 清空玩家战斗状态与垂直高度（player.gd 高度字段未合入时按缺字段防御）。
func _reset_player(p: Node) -> void:
	p.hp = p.max_hp
	p.mp = p.max_mp
	p._invincible_timer = 0.0
	p._dodge_timer = 0.0
	p._air_dodge_timer = 0.0
	p._hit_stun = 0.0
	p._hit_flash = 0.0
	p.is_blocking = false
	p.block_stacks = 0.0
	p.set("z_height", 0.0)
	p.set("vz", 0.0)
	p.set("is_airborne", false)
	if "support_height" in p:
		p.set("support_height", 0.0)


func _set_player_height(p: Node, z: float, airborne: bool) -> void:
	p.set("z_height", z)
	p.set("vz", 0.0)
	p.set("is_airborne", airborne)
	if "support_height" in p:
		p.set("support_height", 0.0)


func _run() -> void:
	var packed: PackedScene = load("res://scenes/battle/battle.tscn")
	_check("battle.tscn 可加载", packed != null)
	if packed == null:
		_finish()
		return
	var mgr: Node = packed.instantiate()
	root.add_child(mgr)
	mgr.call("start_battle", {"area_id": "area_01", "enemies": ["m1_1"]})
	var p: Node = mgr.get_player()
	_check("玩家已生成", p != null)
	var enemies: Array = mgr.get_enemies()
	_check("敌人已生成", enemies.size() >= 1)
	if p == null or enemies.is_empty():
		_finish()
		return
	var e: Node = enemies[0]
	p.position = Vector2(300.0, 450.0)
	e.position = Vector2(350.0, 450.0)

	# —— 1. 同层普攻命中（玩家 z=0，敌人 z=0） ——
	_reset_player(p)
	e.set("z_height", 0.0)
	e.set("support_height", 0.0)
	var hp_before: int = e.hp
	mgr.call("_on_player_attack_requested", p.position, Vector2.RIGHT, 50, 90.0)
	_check("同层普攻打中敌人", e.hp < hp_before)

	# —— 2. 跳起躲普通近战（ground_melee） ——
	e.attack_height_tag = "ground_melee"
	e.current_move_id = ""
	_reset_player(p)
	_set_player_height(p, 60.0, true)
	var hp1: int = p.hp
	mgr.call("_on_enemy_attack_landed", e)
	_check("离地玩家躲 ground_melee 不扣血", p.hp == hp1)
	_check("离地玩家躲 ground_melee 不硬直", float(p.get("_hit_stun")) == 0.0)
	_reset_player(p)
	_set_player_height(p, 0.0, false)
	hp1 = p.hp
	mgr.call("_on_enemy_attack_landed", e)
	_check("地面玩家被 ground_melee 打中", p.hp < hp1)

	# —— 3. low_sweep：低跳被扫到，二层玩家打不到 ——
	e.attack_height_tag = "low_sweep"
	_reset_player(p)
	_set_player_height(p, 65.6, true)  # 单跳顶点
	hp1 = p.hp
	mgr.call("_on_enemy_attack_landed", e)
	_check("low_sweep 命中低跳玩家（65.6）", p.hp < hp1)
	_reset_player(p)
	_set_player_height(p, 112.0, true)  # 二层：身体 112~188，带 0~88 不重叠
	hp1 = p.hp
	mgr.call("_on_enemy_attack_landed", e)
	_check("low_sweep 打不到二层玩家（112）", p.hp == hp1)

	# —— 4. slam：不伤空中玩家，命中地面玩家 ——
	e.attack_height_tag = "slam"
	_reset_player(p)
	_set_player_height(p, 40.0, true)
	hp1 = p.hp
	mgr.call("_on_enemy_attack_landed", e)
	_check("slam 不伤空中玩家（40）", p.hp == hp1)
	_reset_player(p)
	_set_player_height(p, 0.0, false)
	hp1 = p.hp
	mgr.call("_on_enemy_attack_landed", e)
	_check("slam 命中地面玩家", p.hp < hp1)

	# —— 5. anti_air：不伤地面玩家，命中空中玩家 ——
	e.attack_height_tag = "anti_air"
	_reset_player(p)
	_set_player_height(p, 0.0, false)
	hp1 = p.hp
	mgr.call("_on_enemy_attack_landed", e)
	_check("anti_air 不伤地面玩家（body 0~76）", p.hp == hp1)
	_reset_player(p)
	_set_player_height(p, 90.0, true)
	hp1 = p.hp
	mgr.call("_on_enemy_attack_landed", e)
	_check("anti_air 命中空中玩家（90）", p.hp < hp1)

	# —— 6. height_ok=false 直接不扣血 ——
	_reset_player(p)
	var blocked: Dictionary = mgr.call("apply_enemy_hit_to_player", e, "", {"height_ok": false})
	_check("height_ok=false 回执 ok=false", bool(blocked.get("ok", false)) == false)
	_check("height_ok=false 不扣血", p.hp == p.max_hp)

	# —— 7. 统一入口 legacy_all：move_id 空回退 legacy_all 并扣血 ——
	_reset_player(p)
	e.attack_height_tag = "legacy_all"
	e.current_move_id = ""
	var hit: Dictionary = mgr.call("apply_enemy_hit_to_player", e, "", {})
	_check("legacy_all 回执 ok=true", bool(hit.get("ok", false)))
	_check("legacy_all 实际扣血", int(hit.get("damage", 0)) > 0)
	_check("move_id 空回退 legacy_all", str(hit.get("height_tag", "")) == HeightRules.TAG_LEGACY_ALL)

	# —— 8. move_id 查表：height_moves 追加 test_slam=slam，空中玩家不中 ——
	var dt: Node = root.get_node_or_null("DataTables")
	_check("DataTables 已就绪", dt != null)
	if dt != null:
		var hmoves: Array = dt.get_table("height_moves")
		hmoves.append({"move_id": "test_slam", "owner_id": "test", "height_tag": "slam",
			"rel_min": "", "rel_max": "", "air_ok": "", "note": "test_battle_height 临时行"})
		e.current_move_id = "test_slam"
		e.attack_height_tag = "legacy_all"
		_reset_player(p)
		_set_player_height(p, 40.0, true)
		hp1 = p.hp
		mgr.call("_on_enemy_attack_landed", e)
		_check("move_id 查表 slam 不伤空中玩家", p.hp == hp1)
		hmoves.pop_back()

	# —— 9. 敌人垂直字段默认值 / height_mode 读取 ——
	var n1: Node = EnemyScript.new()
	n1.configure({"id": "t1", "kind": "normal"})
	_check("普通怪 body_height 默认 64", float(n1.body_height) == HeightRules.NORMAL_BODY_HEIGHT)
	_check("普通怪 movement_mode 默认 ground", n1.movement_mode == "ground")
	var n2: Node = EnemyScript.new()
	n2.configure({"id": "t2", "kind": "boss"})
	_check("Boss body_height 默认 110", float(n2.body_height) == HeightRules.BOSS_BODY_HEIGHT)
	var n3: Node = EnemyScript.new()
	n3.configure({"id": "t3", "kind": "normal", "height_mode": "flyer", "hover_height": 56.0})
	_check("flyer 模式读取", n3.movement_mode == "flyer")
	_check("flyer hover_height 读取", float(n3.hover_height) == 56.0)

	# —— 10. ground 敌人不跨上高于 z+8 的平台 ——
	var plat: Dictionary = HeightRules.normalize_platform({"x": 500.0, "y": 400.0, "w": 200.0, "h": 100.0, "layer": 1})
	_check("测试平台标准化成功", not plat.is_empty())
	if not plat.is_empty():
		n1.set_platforms([plat])
		n1.position = Vector2(300.0, 450.0)
		n1.target = p
		p.position = Vector2(600.0, 450.0)
		for i in 60:
			n1._process(0.016)
		var rect: Rect2 = plat["rect"] as Rect2
		_check("ground 敌人未进入高平台区", not rect.has_point(n1.position))

	# —— 11. height_system_enabled=false：不加载平台，高度过滤放行 ——
	var mgr2: Node = packed.instantiate()
	root.add_child(mgr2)
	mgr2.height_system_enabled = false
	mgr2.call("start_battle", {"area_id": "area_01", "enemies": ["m1_1"]})
	_check("开关关闭时不加载平台", mgr2._platforms.is_empty())
	var p2: Node = mgr2.get_player()
	var e2: Node = mgr2.get_enemies()[0]
	p2.position = Vector2(300.0, 450.0)
	e2.position = Vector2(350.0, 450.0)
	e2.attack_height_tag = "ground_melee"
	_reset_player(p2)
	_set_player_height(p2, 60.0, true)
	var hp2: int = p2.hp
	mgr2.call("_on_enemy_attack_landed", e2)
	_check("开关关闭时 ground_melee 放行打中空中玩家", p2.hp < hp2)

	# —— 12. 技能 air_cast=0：离地施放失败，不扣蓝不挂冷却 ——
	if dt != null:
		var skills: Array = dt.get_table("skills")
		var row: Dictionary = {}
		for r in skills:
			if str(r.get("air_cast", "1")).strip_edges() != "0":
				row = r
				break
		_check("存在可测技能行", not row.is_empty())
		if not row.is_empty():
			var sid: String = str(row.get("id", ""))
			var backup: Variant = row.get("air_cast", "1")
			row["air_cast"] = 0
			_reset_player(p)
			_set_player_height(p, 60.0, true)
			var mp_before: int = p.mp
			var res: Dictionary = mgr.call("_cast_skill", sid)
			_check("air_cast=0 离地施放返回失败", bool(res.get("ok", false)) == false)
			_check("提示“需落地施放”", str(res.get("reason", "")) == "需落地施放")
			_check("失败不扣蓝", p.mp == mp_before)
			row["air_cast"] = backup

	_finish()
