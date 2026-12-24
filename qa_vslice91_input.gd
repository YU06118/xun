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


func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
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

	var masked: bool = false
	for i in 600:
		await physics_frame
		player.set("hp", player.call("get_max_hp"))
		if bool(player.call("is_face_masked")):
			masked = true
			break
	_check("真实窗口贴假脸命中", masked)
	if masked:
		for f in 5:
			_key(KEY_F, true)
			await physics_frame
			_key(KEY_F, false)
			await physics_frame
		var cleared: bool = not bool(player.call("is_face_masked"))
		_check("真实窗口连按 F 5 次提前解除（未被 UI/焦点吞掉）", cleared)
		print("FINAL_PRESSES ", player.get("_face_mask_presses"), " active=", player.call("is_face_masked"))
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
