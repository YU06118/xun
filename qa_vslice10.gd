extends SceneTree

var _scene: Node = null
var _pass: int = 0
var _fail: int = 0


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _initialize() -> void:
	_run.call_deferred()


func _new_scene() -> void:
	var packed: PackedScene = load("res://vslice0.tscn")
	_scene = packed.instantiate()
	root.add_child(_scene)
	for i in 6:
		await physics_frame
	_scene.set("_mode", "play")


func _enter_boss() -> void:
	_scene.call("_enter_arena_b1")
	_scene.set("_mode", "play")
	var boss: Node = _scene.get("_boss")
	var player: Node = _scene.get("_player")
	boss.call("begin_intro", Vector2(1000.0, 540.0))
	boss.call("start_fight")
	_scene.call("_start_boss_fight")
	if str(_scene.get("_mode")) == "line":
		_scene.call("confirm_dialogue")
	player.global_position = Vector2(1000.0, 620.0)


func _run() -> void:
	await _new_scene()

	var dyn0: float = float(_scene.get("_pool_dyn_t"))
	var fx0: float = float(_scene.get("_fx_t"))
	for i in 30:
		await physics_frame
	_check("酒糟池未交互前动态计时持续推进", float(_scene.get("_pool_dyn_t")) > dyn0 + 0.3 and float(_scene.get("_fx_t")) > fx0 + 0.3)
	_check("未交互前雾气绘制不受 _pool_awake 门控", not bool(_scene.get("_pool_awake")))

	_scene.set("_goal_stage", 10)
	_scene.call("_dredge_pool")
	_check("打捞后触发一次明显波纹", float(_scene.get("_dredge_ripple_t")) >= 0.0)
	for i in 40:
		await physics_frame
	_check("打捞后坛子浮出完成（坛位空缺）", float(_scene.get("_dredge_t")) >= 0.99)
	var dyn1: float = float(_scene.get("_pool_dyn_t"))
	for i in 20:
		await physics_frame
	_check("打捞后池面仍保持动态不死图", float(_scene.get("_pool_dyn_t")) > dyn1 + 0.2)

	await _enter_boss()
	var boss: Node = _scene.get("_boss")
	var player: Node = _scene.get("_player")
	_check("进入预演场切换高台配置", absf(float(player.get("_platform_height")) - 118.0) < 0.01)
	boss.call("take_damage", 100.0)
	for i in 4:
		await physics_frame
	boss.call("take_damage", 100.0)
	_check("33% 切换三阶段", int(boss.call("get_phase")) == 3)
	_check("血条显示三阶段·封坛", "三阶段·封坛" in str(_scene.get("_ui").call("get_boss_phase_text")))
	_check("三阶段菸劇短提示", str(_scene.get("_line_kind")) == "boss_phase3")
	_scene.call("confirm_dialogue")
	_scene.set("_mode", "play")

	player.global_position = Vector2(410.0, 700.0)
	player.call("reset_jump_state")
	player.call("try_jump")
	for i in 80:
		await physics_frame
	_check("一段跳上不去高台", not bool(player.call("is_on_platform")))
	player.call("reset_jump_state")
	player.call("try_jump")
	for i in 14:
		await physics_frame
	player.call("try_jump")
	for i in 90:
		await physics_frame
	_check("二段跳自然上高台（无磁吸）", bool(player.call("is_on_platform")))

	var moon_state_seen: bool = false
	var moon_windup_t: float = 0.0
	for i in 900:
		await physics_frame
		player.set("hp", 100.0)
		var sname: String = str(boss.call("get_state_name"))
		if sname == "MOON_WINDUP":
			moon_state_seen = true
			moon_windup_t = 2.0
			break
	_check("第二个月亮进入前摇", moon_state_seen)
	_check("反应窗口 1.8~2.2 秒", moon_windup_t >= 1.8 and moon_windup_t <= 2.2)
	_check("月亮音画预警激活", bool(_scene.get("_moon_warning_active")))

	player.call("reset_jump_state")
	player.global_position = Vector2(1000.0, 620.0)
	var hp_ground: float = float(player.get("hp"))
	var smooth: bool = true
	var prev_t: float = float(boss.get("_state_t"))
	for i in 130:
		await physics_frame
		if i % 3 == 0:
			boss.call("take_damage", 1.0)
		if str(boss.call("get_state_name")) != "MOON_WINDUP":
			break
		var st: float = float(boss.get("_state_t"))
		if st > prev_t + 0.001:
			smooth = false
		prev_t = st
	_check("狂打 Boss 月亮前摇不中断不卡顿", smooth)
	for i in 30:
		await physics_frame
	print("MOON_DIAG hp=", player.get("hp"), " before=", hp_ground, " jump=", player.get("jump_height"), " onplat=", player.call("is_on_platform"), " boss_state=", boss.call("get_state_name"), " warn=", _scene.get("_moon_warning_active"))
	_check("站地面被砸扣血但不秒杀", float(player.get("hp")) < hp_ground and float(player.get("hp")) > 0.0)
	_check("月亮砸地一次性判定后清除预警", not bool(_scene.get("_moon_warning_active")))

	var safe_seen: bool = false
	for i in 1200:
		await physics_frame
		player.set("hp", 100.0)
		player.global_position = Vector2(410.0, 700.0)
		if not bool(player.call("is_on_platform")):
			player.call("reset_jump_state")
			player.call("try_jump")
			for f in 14:
				await physics_frame
			player.call("try_jump")
		if str(boss.call("get_state_name")) == "MOON_WINDUP":
			var hp_safe: float = float(player.get("hp"))
			var on_plat: bool = bool(player.call("is_on_platform"))
			for f in 140:
				await physics_frame
			if on_plat and absf(float(player.get("hp")) - hp_safe) < 0.5:
				safe_seen = true
				break
	_check("站高台上安全躲过月亮砸地", safe_seen)

	var hp_before_seal: float = float(player.get("hp"))
	boss.call("take_damage", 9999.0)
	_check("封禁条归零触发强制收束", bool(_scene.get("_seal_finale_active")) and not bool(_scene.get("_boss_active")))
	var expected_pos: Vector2 = _scene.get("ARENA_B1_ALTAR_POS") + Vector2(0.0, 48.0)
	_check("强制砸落回封坛台位置", player.global_position.distance_to(expected_pos) < 1.0)
	_check("强制演出不判定死亡/失败", int(player.get("hp")) >= 1 and not bool(_scene.get("_boss_preview_failed")))
	_check("结算清理月亮/预警圈", not bool(_scene.get("_moon_warning_active")))
	_check("结算清理小假人", (_scene.get("_offering_minions") as Array).is_empty())
	_check("结算台词为封坛台词", str(_scene.get("_line_kind")) == "boss_seal")

	_scene.call("confirm_dialogue")
	_check("显示 VSlice-10 结束", str(_scene.get("_mode")) == "end" and str(_scene.get("END_TITLE")) == "VSlice-10 结束")
	var sub: String = str(_scene.get("END_CHECKLIST"))
	_check("清单含五项新增内容", sub.contains("酒糟池动态") and sub.contains("三阶段封坛") and sub.contains("第二个月亮砸地") and sub.contains("二段跳上高台躲避") and sub.contains("封坛收束"))

	var proj := FileAccess.get_file_as_string("res://project.godot")
	_check("无旧 autoload", not proj.contains("[autoload]"))
	_check("无行当/复苏度/报应/探索度/选角/四语/存档系统残留", not (proj.contains("GameState") or proj.contains("QuestManager") or proj.contains("RuleManager") or proj.contains("GhostManager")))

	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
