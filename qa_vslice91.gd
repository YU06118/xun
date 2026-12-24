extends SceneTree

var _scene: Node = null
var _pass: int = 0
var _fail: int = 0
var _arrivals: Array = []
var _spawn_seen: Array = []
var _grab_states: Array = []
var _heal_events: Array = []
var _mask_active_seen: bool = false
var _mask_prompt_seen: bool = false
var _last_minion_count: int = 0
var _last_boss_hp: float = 0.0
var _frames: int = 0


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _initialize() -> void:
	_run.call_deferred()


func _step() -> void:
	_frames += 1
	if _scene == null:
		return
	var boss: Node = _scene.get("_boss")
	var player: Node = _scene.get("_player")
	var minions: Array = _scene.get("_offering_minions")
	if boss == null or player == null:
		return
	player.set("hp", player.call("get_max_hp"))
	var hp: float = float(boss.get("hp"))
	if hp > _last_boss_hp + 0.5:
		_heal_events.append({"frame": _frames, "from": _last_boss_hp, "to": hp})
	_last_boss_hp = hp
	if minions.size() > _last_minion_count:
		_spawn_seen.append(_frames)
	_last_minion_count = minions.size()
	var sname: String = str(boss.call("get_state_name"))
	if sname.begins_with("FACE_GRAB"):
		_grab_states.append(sname)
	if bool(player.call("is_face_masked")):
		_mask_active_seen = true
	if _scene.get("_ui") != null and bool(_scene.get("_ui").call("is_face_mask_prompt_visible")):
		_mask_prompt_seen = true


func _run() -> void:
	var packed: PackedScene = load("res://vslice0.tscn")
	_check("vslice0.tscn 可加载", packed != null)
	if packed == null:
		_finish()
		return
	_scene = packed.instantiate()
	root.add_child(_scene)
	for i in 6:
		await physics_frame
	_check("场景实例可运行", _scene != null and is_instance_valid(_scene))
	_scene.call("_enter_arena_b1")
	_scene.set("_mode", "play")
	var boss: Node = _scene.get("_boss")
	var player: Node = _scene.get("_player")
	boss.call("begin_intro", Vector2(1000.0, 540.0))
	boss.call("start_fight")
	_scene.call("_start_boss_fight")
	_check("进入 arena_b1 战斗", bool(_scene.get("_boss_active")) and bool(_scene.get("_in_arena_b1")))
	player.global_position = Vector2(1000.0, 620.0)
	_last_boss_hp = float(boss.get("hp"))
	boss.call("take_damage", 100.0)
	_check("进入二阶段", int(boss.call("get_phase")) == 2)
	_check("二阶段开场优先排入贴假脸扑抓（游标=4）", int(boss.get("_move_cursor")) == 4)
	print("PHASE2_ENTER_STATE ", boss.call("get_state_name"), " cursor=", boss.get("_move_cursor"), " hp=", boss.get("hp"))

	var pressed_frames: Array = []
	var mask_released_by_presses: bool = false
	var mask_released_by_timeout: bool = false
	var elapsed: float = 0.0
	var dt: float = 1.0 / 60.0
	var grab_hits: int = 0
	var grab_misses: int = 0
	var mask_t0: int = -1
	var mask_t1: int = -1
	for i in 4200:
		await physics_frame
		_step()
		elapsed += dt
		var sname: String = str(boss.call("get_state_name"))
		if sname == "FACE_GRAB_PAUSE":
			if not _scene.get("_last_grab_result_seen"):
				pass
		if bool(player.call("is_face_masked")) and mask_t0 < 0:
			mask_t0 = _frames
			for f in 5:
				await physics_frame
				_step()
				var direct := InputEventKey.new()
				direct.keycode = KEY_F
				direct.physical_keycode = KEY_F
				direct.pressed = true
				player.call("_unhandled_input", direct)
				await physics_frame
				_step()
			mask_released_by_presses = not bool(player.call("is_face_masked"))
			mask_t1 = _frames
			print("MASK_PRESS_TEST presses=", player.get("_face_mask_presses"), " active=", player.call("is_face_masked"), " mode=", _scene.get("_mode"), " input_enabled=", player.get("input_enabled"))
		if mask_t0 >= 0 and not mask_released_by_presses and not bool(player.call("is_face_masked")) and mask_t1 < 0:
			mask_released_by_timeout = true
			mask_t1 = _frames
		if elapsed > 48.0:
			break

	_check("二阶段连续生成至少 3 只献脸小假人", _spawn_seen.size() >= 3)
	_check("每只到达都触发回血（至少 3 次）", _heal_events.size() >= 3)
	for ev in _heal_events:
		var delta: float = float(ev["to"]) - float(ev["from"])
		var ratio: float = delta / 288.0
		print("HEAL from=", ev["from"], " to=", ev["to"], " delta=", delta, " ratio=", ratio)
		_check("单次回血在 3%~5% 区间", ratio >= 0.029 and ratio <= 0.051)
	_check("贴假脸扑抓状态可观测", _grab_states.size() > 0)
	_check("贴假脸命中后触发方向反转", _mask_active_seen)
	_check("屏幕显示连按 F/J 提示", _mask_prompt_seen)
	_check("连按 F 5 次提前解除", mask_released_by_presses)

	_scene.call("_reset_boss_phase_state")
	var remain: Array = _scene.get("_offering_minions")
	_check("击杀/重置后小假人清空", remain.is_empty())
	_check("击杀/重置后生成计时清零", is_equal_approx(float(_scene.get("_offering_spawn_t")), 0.0))

	print("SPAWN_FRAMES ", _spawn_seen)
	print("HEAL_EVENTS ", _heal_events.size())
	print("GRAB_STATE_FRAMES ", _grab_states.size())
	print("ELAPSED %.1f" % elapsed)
	_finish()


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
