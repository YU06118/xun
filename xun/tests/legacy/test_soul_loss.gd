extends SceneTree
## 失魂报应（P1_haunt / R1-03）自测（计划书 R1-03 · 真）。
## 运行：godot --headless --path <xun> --script res://tests/test_soul_loss.gd
## 覆盖：
##   1) 暗记阶段未爆发：倍率 1.0、红边在、灰屏关；
##   2) 倒计时归零爆发进入失魂：醉意 +15（clamp 100，发 intoxication_changed，不走酒量折算）、
##      受伤倍率 1.2、氛围灰屏；
##   3) 世界路径 player.take_damage 与战斗路径敌人打玩家，都只乘一次 1.2；
##   4) 土地庙消账：倍率回 1.0、灰屏恢复、HUD 角标消失；未爆暗记也可单独清；
##   5) 存取档持久化未爆暗记与已爆失魂，旧存档缺字段可正常读；reset 干净。

var _fails: Array = []
var _checks: int = 0

var _gs: Node
var _rm: Node
var _dt: Node
var _fx: CanvasLayer = null
var _hud: Node = null

var _intox_fired: bool = false


func _initialize() -> void:
	_run.call_deferred()
	create_timer(30.0).timeout.connect(_on_watchdog)


func _on_watchdog() -> void:
	print("==== SOUL LOSS test TIMEOUT ====")
	quit(2)


func _ok(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  [PASS] " + label)
	else:
		_fails.append(label)
		print("  [FAIL] " + label)


## 醉意在脱战会自然衰减，断言留 0.02 容差。
func _close(a: float, b: float, tol: float = 0.02) -> bool:
	return absf(a - b) <= tol


func _settle(frames: int = 2) -> void:
	for i in range(frames):
		await process_frame


func _run() -> void:
	print("==== SOUL LOSS test begin ====")
	await _settle(2)
	_gs = root.get_node_or_null("GameState")
	_rm = root.get_node_or_null("RuleManager")
	_dt = root.get_node_or_null("DataTables")
	_ok(_gs != null and _rm != null and _dt != null, "GameState / RuleManager / DataTables 单例就绪")
	if _gs == null or _rm == null:
		_finish()
		return

	_gs.reset()
	_rm.reset()
	_gs.intoxication_changed.connect(_on_intox_changed)

	# ---------- 1. 初始干净 ----------
	_ok(not bool(_rm.call("has_active_penalty")), "初始无失魂态")
	_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.0), "初始受伤倍率 1.0")

	var fx_script: Script = load("res://scripts/fx/atmosphere.gd") as Script
	_ok(fx_script != null, "atmosphere.gd 可加载")
	if fx_script != null:
		_fx = fx_script.new() as CanvasLayer
		_fx.name = "SoulLossFx"
		root.add_child(_fx)
		await _settle(3)
		_fx.call("set_mode", "world")
		_fx.call("refresh_now")
	var snap: Dictionary = _fx.call("get_state_snapshot") if _fx != null else {}
	_ok(float(snap.get("soul_loss", 1.0)) <= 0.001, "初始灰屏强度为 0")
	_ok(bool(snap.get("raw_soul_loss", true)) == false, "初始 raw_soul_loss=false")

	# ---------- 2. 暗记阶段：未爆发，倍率 1.0，红边在、灰屏关 ----------
	var reported: bool = bool(_rm.call("report_violation", "R1-03"))
	_ok(reported, "report_violation(R1-03) 叠上暗记")
	_ok(bool(_rm.call("has_retribution")), "暗记存在（has_retribution=true）")
	_ok(not bool(_rm.call("has_active_penalty")), "暗记阶段未进入失魂态")
	_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.0), "暗记阶段受伤倍率仍 1.0")
	var rem: float = float(_rm.call("get_retribution_remaining"))
	_ok(rem > 175.0 and rem <= 180.0, "暗记倒计时约 180 秒（%.1f）" % rem)
	if _fx != null:
		_fx.call("refresh_now")
		var snap2: Dictionary = _fx.call("get_state_snapshot")
		_ok(float(snap2.get("retribution", 0.0)) > 0.5, "暗记红边强度明显（%.3f）" % float(snap2.get("retribution", 0.0)))
		_ok(float(snap2.get("soul_loss", 1.0)) <= 0.001, "暗记阶段灰屏仍为 0")

	# ---------- 3. 爆发：进入失魂态 ----------
	# 醉意压到 95，验证爆发 +15 后 clamp 到 100
	_gs.call("set_intoxication", 95.0)
	_intox_fired = false
	# 把暗记剩余时间清零，等 RuleManager._process 触发爆发
	var pending: Dictionary = _rm.get("retribution")
	if pending is Dictionary:
		pending["remaining"] = 0.0
		_rm.set("retribution", pending)
	await _settle(2)
	_ok(not bool(_rm.call("has_retribution")), "爆发后暗记已清空")
	_ok(bool(_rm.call("has_active_penalty")), "爆发后进入失魂态")
	_ok(str(_rm.call("get_active_penalty_id")) == "P1_haunt", "失魂 penalty_id=P1_haunt（实际 %s）" % str(_rm.call("get_active_penalty_id")))
	_ok(str(_rm.call("get_active_penalty_name")) == "失魂", "失魂名称=失魂（实际 %s）" % str(_rm.call("get_active_penalty_name")))
	_ok(_close(float(_gs.get("intoxication")), 100.0), "醉意 95 +15 后 clamp 到 100（实际 %.1f）" % float(_gs.get("intoxication")))
	_ok(_intox_fired, "爆发发了 intoxication_changed 信号")
	_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.2), "失魂态受伤倍率 1.2")
	if _fx != null:
		_fx.call("refresh_now")
		var snap3: Dictionary = _fx.call("get_state_snapshot")
		_ok(bool(snap3.get("raw_soul_loss", false)), "氛围读到 raw_soul_loss=true")
		_ok(float(snap3.get("soul_loss", 0.0)) > 0.5, "失魂灰屏强度明显（%.3f）" % float(snap3.get("soul_loss", 0.0)))
		_ok(float(snap3.get("retribution", 1.0)) <= 0.001, "爆发后暗记红边归零")

	# 再验下限：醉意 0 时爆发 +15
	_rm.call("reset")
	_gs.call("set_intoxication", 0.0)
	_rm.call("report_violation", "R1-03")
	var pending2: Dictionary = _rm.get("retribution")
	if pending2 is Dictionary:
		pending2["remaining"] = 0.0
		_rm.set("retribution", pending2)
	await _settle(2)
	_ok(_close(float(_gs.get("intoxication")), 15.0), "醉意 0 +15 = 15（实际 %.1f）" % float(_gs.get("intoxication")))
	_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.2), "二次爆发倍率 1.2")

	# ---------- 4. 世界路径受伤倍率（player.take_damage） ----------
	_gs.reset()
	_rm.reset()
	# 造失魂
	_rm.call("report_violation", "R1-03")
	var pending3: Dictionary = _rm.get("retribution")
	if pending3 is Dictionary:
		pending3["remaining"] = 0.0
		_rm.set("retribution", pending3)
	await _settle(2)
	var packed: PackedScene = load("res://scenes/player.tscn") as PackedScene
	_ok(packed != null, "player.tscn 可加载")
	var player: Variant = null
	if packed != null:
		player = packed.instantiate()
		root.add_child(player)
		await _settle(2)
		player.call("sync_from_game_state")
		player.hp = player.max_hp
		_gs.hero["hp"] = player.hp
		player._invincible_timer = 0.0
		player._dodge_timer = 0.0
		var hp_before: int = int(player.hp)
		player.call("take_damage", 100)
		var drop: int = hp_before - int(player.hp)
		_ok(drop == 120, "世界路径：失魂下 100 伤害按 1.2 倍扣 120（实际 %d）" % drop)
		_ok(int(_gs.hero["hp"]) == int(player.hp), "世界路径扣血同步 GameState.hero.hp")

	# ---------- 5. 战斗路径：敌人打玩家只乘一次 ----------
	var bm_packed: PackedScene = load("res://scenes/battle/battle.tscn") as PackedScene
	_ok(bm_packed != null, "battle.tscn 可加载")
	var bm: Node = null
	if bm_packed != null:
		bm = bm_packed.instantiate()
		root.add_child(bm)
		await _settle(2)
		# 玩家防御清 0，敌人攻击 100/防 0/同级 → 基础伤害 100
		_gs.hero["defense"] = 0
		var enemy_ids: Array = []
		var monsters: Array = _dt.call("get_table", "monsters")
		if not monsters.is_empty():
			enemy_ids = [str(monsters[0].get("monster_id", ""))]
		bm.call("start_battle", {"enemies": enemy_ids, "boss": "", "area_id": "area_01"})
		await _settle(2)
		_ok(bool(bm.call("is_active")), "战斗启动 is_active=true")
		var bp: Node = bm.call("get_player")
		var enemies_arr: Array = bm.call("get_enemies")
		_ok(bp != null and not enemies_arr.is_empty(), "战斗内有玩家与敌人")
		if bp != null and not enemies_arr.is_empty():
			var e: Node = enemies_arr[0]
			e.set_process(false)
			e.attack = 100
			e.defense = 0
			e.level = 1
			bp.global_position = e.global_position + Vector2(30.0, 0.0)
			bp._invincible_timer = 0.0
			bp._dodge_timer = 0.0
			bp.hp = bp.max_hp
			_gs.hero["hp"] = bp.hp
			var b_hp: int = int(bp.hp)
			bm.call("_on_enemy_attack_landed", e)
			var b_drop: int = b_hp - int(bp.hp)
			_ok(b_drop == 120, "战斗路径：失魂下基础 100 只乘一次 1.2 → 扣 120（实际 %d）" % b_drop)
			# 消账后倍率回 1.0
			var cleared: bool = bool(_rm.call("clear_retribution_at_shrine"))
			_ok(cleared, "土地庙消账返回 true")
			_ok(not bool(_rm.call("has_active_penalty")), "消账后失魂态清除")
			_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.0), "消账后受伤倍率回 1.0")
			bp.hp = bp.max_hp
			_gs.hero["hp"] = bp.hp
			bp._invincible_timer = 0.0
			bp._dodge_timer = 0.0
			var c_hp: int = int(bp.hp)
			bm.call("_on_enemy_attack_landed", e)
			var c_drop: int = c_hp - int(bp.hp)
			_ok(c_drop == 100, "战斗路径：消账后基础 100 不加倍（实际 %d）" % c_drop)
		bm.queue_free()
		await _settle(2)

	# ---------- 6. 消账后灰屏/HUD 恢复 ----------
	if _fx != null:
		_fx.call("refresh_now")
		var snap4: Dictionary = _fx.call("get_state_snapshot")
		_ok(float(snap4.get("soul_loss", 1.0)) <= 0.001, "消账后灰屏强度归零")
		_ok(bool(snap4.get("raw_soul_loss", true)) == false, "消账后 raw_soul_loss=false")

	# HUD 角标：失魂态显示「失魂」持续态，消账后隐藏
	_rm.call("reset")
	_gs.call("set_intoxication", 0.0)
	_rm.call("report_violation", "R1-03")
	var pending4: Dictionary = _rm.get("retribution")
	if pending4 is Dictionary:
		pending4["remaining"] = 0.0
		_rm.set("retribution", pending4)
	await _settle(2)
	_hud = load("res://scripts/ui/hud.gd").new()
	root.add_child(_hud)
	await _settle(2)
	var ret_label: Label = _hud.get("_ret_label")
	var ret_panel: Control = _hud.get("_ret_panel")
	_ok(ret_label != null and ret_label.visible, "失魂态 HUD 角标可见")
	_ok(ret_panel != null and bool(ret_panel.get("persistent")), "失魂态徽标为持续态 persistent=true")
	_ok(str(ret_label.text).contains("失魂"), "角标文字含「失魂」（实际 %s）" % str(ret_label.text))
	# 消账
	_rm.call("clear_retribution_at_shrine")
	await _settle(2)
	_ok(not ret_label.visible, "消账后 HUD 角标隐藏")
	_ok(not bool(ret_panel.get("persistent")), "消账后徽标退出持续态")
	_hud.queue_free()
	await _settle(1)

	# ---------- 7. 存取档持久化 + 旧档容错 ----------
	# 7a. 未爆暗记入档并读回
	_rm.call("reset")
	_rm.call("report_violation", "R1-03")
	var saved_pending: Dictionary = _rm.call("to_dict")
	_rm.call("reset")
	_rm.call("from_dict", saved_pending)
	_ok(bool(_rm.call("has_retribution")), "读档恢复未爆暗记")
	var rem2: float = float(_rm.call("get_retribution_remaining"))
	_ok(rem2 > 175.0 and rem2 <= 180.0, "读档暗记倒计时约 180 秒（%.1f）" % rem2)
	_ok(not bool(_rm.call("has_active_penalty")), "读档后无失魂态")

	# 7b. 已爆失魂入档并读回
	var pending5: Dictionary = _rm.get("retribution")
	if pending5 is Dictionary:
		pending5["remaining"] = 0.0
		_rm.set("retribution", pending5)
	await _settle(2)
	var saved_active: Dictionary = _rm.call("to_dict")
	_ok(saved_active.has("active_retribution"), "to_dict 含 active_retribution 字段")
	var active_row: Dictionary = saved_active.get("active_retribution", {})
	_ok(str(active_row.get("penalty_id", "")) == "P1_haunt", "存档记录失魂 penalty_id（实际 %s）" % str(active_row.get("penalty_id", "")))
	_rm.call("reset")
	_rm.call("from_dict", saved_active)
	_ok(bool(_rm.call("has_active_penalty")), "读档恢复失魂态")
	_ok(str(_rm.call("get_active_penalty_id")) == "P1_haunt", "读档失魂 penalty_id 一致")
	_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.2), "读档后受伤倍率 1.2")
	if _fx != null:
		_fx.call("refresh_now")
		var snap5: Dictionary = _fx.call("get_state_snapshot")
		_ok(bool(snap5.get("raw_soul_loss", false)), "读档后灰屏状态立即一致")

	# 7c. 旧存档缺字段：from_dict({}) 不报错且干净
	_rm.call("from_dict", {})
	_ok(not bool(_rm.call("has_active_penalty")), "旧档（缺字段）读入后无失魂态")
	_ok((_rm.get("retribution") as Dictionary).is_empty(), "旧档读入后暗记为空")
	_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.0), "旧档读入后倍率 1.0")

	# ---------- 7d. JSON 往返（模拟 SaveManager 真实读写：JSON.stringify → JSON.parse_string）----------
	_rm.call("reset")
	_rm.call("report_violation", "R1-03")
	var pend_json: Dictionary = _rm.get("retribution")
	if pend_json is Dictionary:
		pend_json["remaining"] = 42.5
		_rm.set("retribution", pend_json)
	var pending_src: Dictionary = _rm.call("to_dict")
	var parsed_pending: Variant = JSON.parse_string(JSON.stringify({"rules": pending_src}))
	_ok(parsed_pending is Dictionary, "未爆暗记 to_dict 可 JSON 往返")
	_rm.call("reset")
	if parsed_pending is Dictionary:
		_rm.call("from_dict", (parsed_pending as Dictionary).get("rules", {}))
	_ok(bool(_rm.call("has_retribution")) and not bool(_rm.call("has_active_penalty")), "JSON 往返后未爆暗记保留")
	var rem3: float = float(_rm.call("get_retribution_remaining"))
	_ok(rem3 > 38.0 and rem3 <= 42.5, "JSON 往返后暗记剩余时间有效（%.1f）" % rem3)
	var pending6: Dictionary = _rm.get("retribution")
	if pending6 is Dictionary:
		pending6["remaining"] = 0.0
		_rm.set("retribution", pending6)
	await _settle(2)
	_ok(bool(_rm.call("has_active_penalty")), "JSON 往返的暗记到期能正常爆发失魂")
	var active_src: Dictionary = _rm.call("to_dict")
	var parsed_active: Variant = JSON.parse_string(JSON.stringify({"rules": active_src}))
	_rm.call("reset")
	if parsed_active is Dictionary:
		_rm.call("from_dict", (parsed_active as Dictionary).get("rules", {}))
	_ok(bool(_rm.call("has_active_penalty")) and is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.2), "JSON 往返后失魂态与 1.2 倍率保留")

	# 7e. 脏存档字段（null / 非字典）容错
	_rm.call("from_dict", {"collected_rules": null, "retribution": null, "active_retribution": "x"})
	_ok(not bool(_rm.call("has_active_penalty")) and (_rm.get("retribution") as Dictionary).is_empty(), "脏存档字段（null/非字典）不报错且按空处理")

	# 7f. 非 P1_haunt 报应不吃失魂受伤倍率（交叉验证 P2-1 回归）
	_rm.call("reset")
	_rm.set("active_retribution", {"rule_id": "R2-01", "penalty_id": "P2_mist", "name": "迷向", "level": 1})
	_ok(bool(_rm.call("has_active_penalty")), "非失魂报应也可记录为持续态")
	_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.0), "非 P1_haunt 报应不吃 1.2 受伤倍率")
	_rm.call("reset")

	# 7g. 空状态消账：返回 false 且不发信号
	var cleared_signals: Array = []
	var cb: Callable = func(reason: Variant) -> void: cleared_signals.append(str(reason))
	_rm.connect("retribution_cleared", cb)
	var cleared_none: bool = bool(_rm.call("clear_retribution_at_shrine"))
	_rm.disconnect("retribution_cleared", cb)
	_ok(not cleared_none, "无暗记无失魂时上香消账返回 false")
	_ok(cleared_signals.is_empty(), "无暗记无失魂时上香不发 retribution_cleared")

	# 7h. 失魂态下再违规：叠新暗记，到期后失魂态保持/刷新
	_rm.call("report_violation", "R1-03")
	var p7: Dictionary = _rm.get("retribution")
	if p7 is Dictionary:
		p7["remaining"] = 0.0
		_rm.set("retribution", p7)
	await _settle(2)
	_ok(bool(_rm.call("has_active_penalty")) and not bool(_rm.call("has_retribution")), "首次失魂已激活")
	var intox_before: float = float(_gs.get("intoxication"))
	_ok(bool(_rm.call("report_violation", "R1-03")), "失魂态下再违规仍可叠新暗记")
	_ok(bool(_rm.call("has_retribution")) and bool(_rm.call("has_active_penalty")), "新暗记与旧失魂并存")
	var p8: Dictionary = _rm.get("retribution")
	if p8 is Dictionary:
		p8["remaining"] = 0.0
		_rm.set("retribution", p8)
	await _settle(2)
	_ok(not bool(_rm.call("has_retribution")) and bool(_rm.call("has_active_penalty")), "新暗记到期后失魂态保持/刷新")
	_ok(str(_rm.call("get_active_penalty_id")) == "P1_haunt", "刷新后失魂 penalty_id 仍为 P1_haunt")
	_ok(float(_gs.get("intoxication")) >= intox_before, "再次爆发醉意不低于爆发前（+15 生效或已到上限）")

	# 7i. 领域切换不丢已爆失魂态
	_rm.call("enter_domain", "area_01")
	_rm.call("leave_domain")
	_ok(bool(_rm.call("has_active_penalty")), "leave_domain 后失魂态保留")
	_rm.call("reset")

	# ---------- 8. reset 干净 ----------
	_rm.call("reset")
	_ok(not bool(_rm.call("has_active_penalty")), "reset 后无失魂态")
	_ok((_rm.get("retribution") as Dictionary).is_empty(), "reset 后暗记为空")
	_ok(is_equal_approx(float(_rm.call("get_damage_taken_multiplier")), 1.0), "reset 后倍率 1.0")

	# 清理
	if _fx != null:
		_fx.queue_free()
	await _settle(2)
	_finish()


func _on_intox_changed(value: float) -> void:
	_intox_fired = true


func _finish() -> void:
	print("==== SOUL LOSS test done: %d checks, %d failed ====" % [_checks, _fails.size()])
	if _fails.size() > 0:
		for f in _fails:
			print("  FAILED: " + f)
		quit(1)
	else:
		quit(0)
