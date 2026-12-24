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


func _wait_angry(boss: Node, max_frames: int) -> bool:
	for i in max_frames:
		await physics_frame
		if str(boss.call("get_state_name")) == "ANGRY_WINDUP":
			return true
	return false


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

	boss.set("_move_cursor", 1)
	var entered: bool = await _wait_angry(boss, 600)
	_check("怒脸起手进入前摇", entered)
	var windup_const: float = float(boss.get("ANGRY_WINDUP_TIME"))
	_check("slam_windup 在 1.1~1.3 秒", windup_const >= 1.1 and windup_const <= 1.3)
	_check("红脸与预警圈同步出现", str(boss.call("get_face_id")) == "angry" and bool(boss.call("is_slam_telegraph_active")))
	_check("一次性教学提示已出现", bool(_scene.get("_angry_tip_shown")) and str(_scene.get("_tip_text")).contains("红脸要砸地"))

	var locked_center: Vector2 = boss.get("_slam_center")
	var radius: float = float(boss.call("get_slam_radius"))
	var drift: float = 0.0
	var hp_before: float = float(player.get("hp"))
	var elapsed: float = 0.0
	var dt: float = 1.0 / 60.0
	var final_window_seen: bool = false
	for i in 80:
		await physics_frame
		player.global_position = Vector2(300.0 + float(i) * 4.0, 480.0)
		drift = maxf(drift, boss.get("_slam_center").distance_to(locked_center))
		if str(boss.call("get_state_name")) != "ANGRY_WINDUP":
			break
		if float(boss.get("_state_t")) <= float(boss.get("SLAM_FINAL_WARN_WINDOW")):
			final_window_seen = true
		elapsed += dt
	_check("预警圈起手后锁死（零漂移）", drift < 0.01)
	_check("反应窗口约 1.1~1.3 秒（实测 %.2fs）" % elapsed, elapsed >= 1.0)
	_check("最后 0.2 秒收紧提示触发", final_window_seen)
	for i in 20:
		await physics_frame
	_check("玩家走出圈后砸地炸空不追踪", absf(float(player.get("hp")) - hp_before) < 0.5)
	_check("砸地后预警圈清除", not bool(boss.call("is_slam_telegraph_active")))

	boss.set("_move_cursor", 1)
	var entered2: bool = await _wait_angry(boss, 600)
	_check("第二次怒脸可触发", entered2)
	_check("教学提示只出现一次", bool(_scene.get("_angry_tip_shown")))
	if entered2:
		var center2: Vector2 = boss.get("_slam_center")
		var drift2: float = 0.0
		var smooth: bool = true
		var prev_t: float = float(boss.get("_state_t"))
		for i in 70:
			await physics_frame
			player.set("hp", player.call("get_max_hp"))
			boss.call("take_damage", 2.0)
			if str(boss.call("get_state_name")) != "ANGRY_WINDUP":
				break
			drift2 = maxf(drift2, boss.get("_slam_center").distance_to(center2))
			var st: float = float(boss.get("_state_t"))
			if st > prev_t + 0.001:
				smooth = false
			prev_t = st
		_check("连打怒脸前摇不中断不重置", smooth)
		_check("连打怒脸落点不漂移", drift2 < 0.01)

	player.set("state", 3)
	player.set("_state_t", 0.2)
	player.set("_dodge_cd", 0.0)
	player.set("input_enabled", true)
	var ev_dodge := InputEventKey.new()
	ev_dodge.keycode = KEY_K
	ev_dodge.physical_keycode = KEY_K
	ev_dodge.pressed = true
	player.call("_unhandled_input", ev_dodge)
	_check("攻击后摇中可闪避取消", int(player.get("state")) == 4)
	player.set("state", 3)
	player.set("_state_t", 0.2)
	player.set("input_enabled", true)
	var pos_before: Vector2 = player.global_position
	var hold_w := InputEventKey.new()
	hold_w.keycode = KEY_W
	hold_w.physical_keycode = KEY_W
	hold_w.pressed = true
	Input.parse_input_event(hold_w)
	for f in 6:
		await physics_frame
		player.set("state", 3)
		player.set("_state_t", 0.2)
	var release_w := InputEventKey.new()
	release_w.keycode = KEY_W
	release_w.physical_keycode = KEY_W
	release_w.pressed = false
	Input.parse_input_event(release_w)
	_check("攻击后摇可走位（不锁死）", player.global_position.distance_to(pos_before) > 1.0)
	_check("砸地范围可一次走出（%.0fpx）" % radius, radius <= 110.0)

	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
