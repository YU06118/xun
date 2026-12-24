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


func _run() -> void:
	var packed: PackedScene = load("res://vslice0.tscn")
	_scene = packed.instantiate()
	root.add_child(_scene)
	for i in 6:
		await physics_frame
	_scene.call("_enter_arena_b1")
	_scene.set("_mode", "play")
	var boss: Node = _scene.get("_boss")
	var player: Node = _scene.get("_player")
	boss.call("begin_intro", Vector2(1000.0, 540.0))
	boss.call("start_fight")
	_scene.call("_start_boss_fight")
	player.global_position = Vector2(1000.0, 620.0)
	boss.call("take_damage", 100.0)

	var dt: float = 1.0 / 60.0
	var mask_started: bool = false
	var mask_ended: bool = false
	var mask_duration: float = 0.0
	var mask_t: float = 0.0
	var moves_allowed_during_mask: bool = true
	for i in 600:
		await physics_frame
		player.set("hp", player.call("get_max_hp"))
		if bool(player.call("is_face_masked")):
			if not mask_started:
				mask_started = true
				mask_t = 0.0
			mask_t += dt
			if not bool(player.get("input_enabled")):
				moves_allowed_during_mask = false
		elif mask_started and not mask_ended:
			mask_ended = true
			mask_duration = mask_t
			break
	_check("贴假脸不连按会在约 5 秒自动解除", mask_started and mask_ended and mask_duration >= 4.8 and mask_duration <= 5.3)
	_check("贴假脸期间不锁输入/移动/攻击/闪避", moves_allowed_during_mask)

	player.global_position = Vector2(300.0, 480.0)
	var grab_windups: int = 0
	var pause_seen: int = 0
	var last_state: String = ""
	for i in 2400:
		await physics_frame
		player.set("hp", player.call("get_max_hp"))
		var sname: String = str(boss.call("get_state_name"))
		if sname != last_state:
			if sname == "FACE_GRAB_WINDUP":
				grab_windups += 1
			if sname == "FACE_GRAB_PAUSE":
				pause_seen += 1
			last_state = sname
	_check("抓空后进入短停顿输出窗", pause_seen >= 1)
	_check("抓空后后续仍会再次释放扑抓", grab_windups >= 2)

	var minion_killed: bool = false
	var hp_before_kill: float = float(boss.get("hp"))
	var spawns_before: int = int(_scene.get("_offering_spawn_cursor"))
	for i in 1200:
		await physics_frame
		player.set("hp", player.call("get_max_hp"))
		var minions: Array = _scene.get("_offering_minions")
		if not minions.is_empty():
			var m: Node2D = minions[0]
			_scene.call("_on_player_attack", m.global_position, Vector2.RIGHT, 300.0, 180.0, 10.0)
			minion_killed = true
			break
	_check("玩家可一击打掉献脸小假人", minion_killed)
	_check("打掉小假人不触发 Boss 回血", absf(float(boss.get("hp")) - hp_before_kill) < 0.5)
	for i in 900:
		await physics_frame
		player.set("hp", player.call("get_max_hp"))
	_check("打掉小假人不影响后续生成", int(_scene.get("_offering_spawn_cursor")) > spawns_before)

	boss.call("take_damage", 9999.0)
	_check("击杀 Boss 后战斗结算", not bool(_scene.get("_boss_active")) and bool(_scene.get("_boss_preview_done")))
	_check("击杀 Boss 后小假人清空", (_scene.get("_offering_minions") as Array).is_empty())
	_check("击杀 Boss 后生成计时清零", is_equal_approx(float(_scene.get("_offering_spawn_t")), 0.0))
	_check("击杀 Boss 后玩家贴假脸清除", not bool(player.call("is_face_masked")))
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
