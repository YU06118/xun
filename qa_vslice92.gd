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


func _setup() -> void:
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


func _wait_angry_windup(boss: Node, max_frames: int) -> bool:
	for i in max_frames:
		await physics_frame
		if str(boss.call("get_state_name")) == "ANGRY_WINDUP":
			return true
	return false


func _run() -> void:
	await _setup()
	var boss: Node = _scene.get("_boss")
	var player: Node = _scene.get("_player")
	boss.set("_move_cursor", 1)
	var entered: bool = await _wait_angry_windup(boss, 600)
	_check("怒脸砸地可进入前摇", entered)
	if not entered:
		_finish()
		return
	var locked_center: Vector2 = boss.get("_slam_center")
	var boss_pos: Vector2 = boss.global_position
	var radius: float = float(boss.call("get_slam_radius"))
	var offset: float = locked_center.distance_to(boss_pos)
	_check("落点固定在 Boss 身前（非玩家坐标）", offset > 1.0 and offset <= 130.0)
	_check("预警圈已激活", bool(boss.call("is_slam_telegraph_active")))

	player.global_position = Vector2(300.0, 480.0)
	var hp_before: float = float(player.get("hp"))
	var center_drift: float = 0.0
	var state_t_prev: float = float(boss.get("_state_t"))
	var windup_monotonic: bool = true
	for i in 40:
		await physics_frame
		player.global_position = Vector2(300.0 + float(i) * 3.0, 480.0)
		if str(boss.call("get_state_name")) != "ANGRY_WINDUP":
			break
		center_drift = maxf(center_drift, boss.get("_slam_center").distance_to(locked_center))
		var st: float = float(boss.get("_state_t"))
		if st > state_t_prev + 0.001:
			windup_monotonic = false
		state_t_prev = st
	_check("预警圈坐标不随玩家移动（零漂移）", center_drift < 0.01)
	_check("前摇计时单调不重置", windup_monotonic)
	for i in 45:
		await physics_frame
	_check("玩家走出预警圈躲开砸地", absf(float(player.get("hp")) - hp_before) < 0.5)
	_check("砸地后预警圈已清除", not bool(boss.call("is_slam_telegraph_active")))

	boss.set("_move_cursor", 1)
	var entered2: bool = await _wait_angry_windup(boss, 600)
	_check("怒脸砸地可再次进入前摇", entered2)
	if entered2:
		var center2: Vector2 = boss.get("_slam_center")
		var drift2: float = 0.0
		var hp2: float = float(player.get("hp"))
		var t_prev: float = float(boss.get("_state_t"))
		var smooth: bool = true
		for i in 40:
			await physics_frame
			player.set("hp", player.call("get_max_hp"))
			boss.call("take_damage", 2.0)
			if str(boss.call("get_state_name")) != "ANGRY_WINDUP":
				break
			drift2 = maxf(drift2, boss.get("_slam_center").distance_to(center2))
			var st: float = float(boss.get("_state_t"))
			if st > t_prev + 0.001:
				smooth = false
			t_prev = st
		_check("狂打怒脸时落点不漂移（施法霸体）", drift2 < 0.01)
		_check("狂打怒脸时前摇不重置", smooth)
		player.global_position = center2 + Vector2(radius + 80.0, 0.0)
		var hp_slams: float = float(player.get("hp"))
		for i in 15:
			await physics_frame
		_check("二段跳/走位离开后砸地判定不命中", absf(float(player.get("hp")) - hp_slams) < 0.5)

	var dash_dir_before: Vector2 = Vector2.ZERO
	boss.set("_move_cursor", 0)
	boss.set("_face_grab_timer", 0.0)
	for i in 1200:
		await physics_frame
		player.set("hp", player.call("get_max_hp"))
		boss.set("_face_grab_timer", 0.0)
		var sname: String = str(boss.call("get_state_name"))
		if sname == "PLEASED_DASH":
			dash_dir_before = boss.get("_dash_dir")
			var hp3: float = float(player.get("hp"))
			for f in 20:
				await physics_frame
			_check("喜扑咬沿固定方向短冲（不无限追踪）", boss.get("_dash_dir").distance_to(dash_dir_before) < 0.01)
			break
	_check("喜扑咬方向已锁定", dash_dir_before.length() > 0.5)

	var sad_window_seen: bool = false
	boss.set("_move_cursor", 2)
	for i in 600:
		await physics_frame
		player.set("hp", player.call("get_max_hp"))
		if str(boss.call("get_state_name")) == "SAD_WINDOW":
			sad_window_seen = true
			_check("哀/惧停顿仍为输出窗", bool(boss.call("is_output_window")))
			break
	_check("哀/惧输出窗可触发", sad_window_seen)

	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
