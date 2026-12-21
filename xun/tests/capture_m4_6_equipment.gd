## M4-6 装备法宝 · 真实窗口实机探针（opengl3，1920×1080，真实点击）
## 流程：主菜单 → 大世界 → 打开系统面板切到「装备法宝」页签 → 穿一件木剑核对槽位与反馈 →
## 补材料/钱，炼器听雾，蕴养一次、强化一次，核对法宝卡片与按钮在位。
## 探针只写槽 4，跑完清理；不依赖全局 user:// 旧存档。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_m4_6_equipment.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m4_6"
const PROBE_SLOT: int = 4

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node
var _pass: int = 0
var _fail: int = 0

var _fps_frames: int = 0
var _fps_secs: float = 0.0


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	Engine.max_fps = 60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	if _done:
		return false
	_frame += 1
	_stage_frame += 1
	if _stage == "fps" and _stage_frame > 15:
		_fps_frames += 1
		_fps_secs += delta
	_step()
	return false


func _state() -> int:
	return int(_main.get("_state"))


func _step() -> void:
	var gs := root.get_node_or_null("GameState")
	var panel: Node = _main.get_node_or_null("SystemPanel")
	match _stage:
		"boot":
			if _stage_frame >= 30:
				print("STEP[boot] 主菜单就绪 state=%d" % _state())
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame >= 25:
				gs.debug_mode = true
				# 补炼器主材/副材与浮生钱，供本探针演示
				gs.materials["wuzhu_xin"] = 1
				gs.materials["dao_sui"] = 5
				gs.flags["money"] = 1000
				print("STEP[world] state=%d level=%d realm=%s" % [_state(), int(gs.level), str(gs.realm)])
				_check("大世界进入成功", _state() == 1)
				_next("panel")
		"panel":
			if _stage_frame == 1:
				_key(KEY_TAB, true)
			if _stage_frame == 3:
				_key(KEY_TAB, false)
			if _stage_frame == 6 and panel != null:
				panel.call("set_tab", 6)
			if _stage_frame >= 18:
				_check("装备法宝页签按钮在位", panel.find_child("Tab6", true, false) != null)
				var gear_btn := panel.find_child("GearBtn_wp_wood_sword", true, false)
				_check("装备目录卡片在位（木剑）", gear_btn != null)
				_capture("equip_tab_empty")
				_next("wear")
		"wear":
			if _stage_frame == 2:
				var btn := panel.find_child("GearBtn_wp_wood_sword", true, false)
				if btn != null:
					panel._scroll.ensure_control_visible(btn)
					_click(btn)
					print("STEP[wear] 点击穿木剑")
			if _stage_frame >= 12:
				_check("木剑已入武器槽", str(gs.equipment_system.slot_equipped("weapon").get("id", "")) == "wp_wood_sword")
				_check("穿戴反馈在位", _find_label(panel, "已穿上") != null)
				_capture("equip_worn")
				_next("artifact")
		"artifact":
			if _stage_frame == 2:
				var refine := panel.find_child("RefineBtn_tingwu", true, false)
				if refine != null:
					panel._scroll.ensure_control_visible(refine)
					# 走面板处理器直调（等价按钮 pressed 回调），绕开长列表滚动裁切导致的鼠标落点问题
					panel.call("_on_artifact_action", "tingwu", "refine")
					print("STEP[artifact] 炼器听雾")
			if _stage_frame == 8:
				var nour := panel.find_child("ArtifactNourish_tingwu", true, false)
				if nour != null:
					panel.call("_on_artifact_action", "tingwu", "nourish")
					print("STEP[artifact] 蕴养听雾")
			if _stage_frame == 14:
				var enh := panel.find_child("ArtifactEnhance_tingwu", true, false)
				if enh != null:
					panel.call("_on_artifact_action", "tingwu", "enhance")
					print("STEP[artifact] 强化听雾")
			if _stage_frame >= 22:
				_check("听雾已入法宝槽", gs.equipment_system.artifact_has("tingwu"))
				_check("法宝蕴养按钮在位", panel.find_child("ArtifactNourish_tingwu", true, false) != null)
				_check("法宝强化按钮在位", panel.find_child("ArtifactEnhance_tingwu", true, false) != null)
				_check("法宝卸下按钮在位", panel.find_child("ArtifactUnequip_tingwu", true, false) != null)
				var inst: Dictionary = gs.equipment_system._artifact_inst("tingwu")
				print("STEP[artifact] 听雾 level=%d enhance=%d spirit=%s" % [
					int(inst.get("level", 1)), int(inst.get("enhance", 0)), str(inst.get("spirit", false))])
				_next("artifact_shot")
		"artifact_shot":
			var nour: Node = panel.find_child("ArtifactNourish_tingwu", true, false)
			if _stage_frame == 1 and nour != null:
				panel._scroll.call_deferred("ensure_control_visible", nour)
			if _stage_frame == 3:
				_capture("artifact_panel")
				_next("fps")
		"fps":
			if _stage_frame == 1 and panel != null:
				panel.call("close")
			if _stage_frame >= 150:
				_next("finish")
		"finish":
			if _stage_frame >= 5:
				_done = true
				_finish()


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _click(btn: Button) -> void:
	if btn == null:
		return
	var rect := btn.get_global_rect()
	var center := rect.get_center()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = center
	down.global_position = center
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = center
	up.global_position = center
	up.pressed = false
	Input.parse_input_event(up)


func _capture(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	var path := SHOT_DIR + "/%s.png" % name
	img.save_png(path)
	print("SHOT ", path)


func _find_label(panel: Node, substr: String) -> Label:
	if panel == null:
		return null
	for c in panel.find_children("*", "Label", true, false):
		var l := c as Label
		if l != null and str(l.text).contains(substr):
			return l
	return null


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	var fps: float = 0.0
	if _fps_secs > 0.001:
		fps = float(_fps_frames) / _fps_secs
	print("[probe] idle frames=%d secs=%.2f fps=%.1f (max_fps=%d)" % [
		_fps_frames, _fps_secs, fps, Engine.max_fps])
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.clear_slot(PROBE_SLOT)
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
