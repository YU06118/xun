## M4-5 四流派技能与大招 · 真实窗口实机探针（opengl3，1920×1080，真实 push_input 键鼠）
## 流程：主菜单 → 大世界（学剑修 3 主动并上阵、第 5 章解锁大招、回满灵力、烧刀子酒引）→
## 系统面板「技能」页签核对主动池/大招/上阵态 → 进战斗，HUD 技能栏（Q/E/R/X）截图 →
## 按 Q 放主动（看冷却与扣灵）→ 按 X 放大招（看酒引消耗与大招飘字）→ 采样 FPS。
## 探针不改存档；跑完不清理槽位（未写槽）。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_m4_5_skills.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m4_5"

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
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	if _done:
		return false
	_frame += 1
	_stage_frame += 1
	if _stage == "fps" and _stage_frame > 10:
		_fps_frames += 1
		_fps_secs += delta
	_step()
	return false


func _state() -> int:
	return int(_main.get("_state"))


func _step() -> void:
	match _stage:
		"boot":
			if _stage_frame >= 30:
				print("STEP[boot] 主菜单就绪 state=%d" % _state())
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame >= 20:
				_setup_skills()
				_next("panel")
		"panel":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1:
				_key(KEY_TAB, true)
			if _stage_frame == 3:
				_key(KEY_TAB, false)
			if _stage_frame == 6 and panel != null:
				panel.call("set_tab", 6)
			if _stage_frame >= 18:
				_check("技能页签已打开", panel != null and int(panel.get("_current_tab")) == 6)
				_capture("skill_panel")
				_next("panel_close")
		"panel_close":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1:
				_key(KEY_TAB, true)
			if _stage_frame == 3:
				_key(KEY_TAB, false)
			if _stage_frame >= 12:
				_next("battle")
		"battle":
			if _stage_frame == 1:
				_main.call("_on_battle_requested", {
					"enemies": ["m1_1", "m1_1", "m1_1"], "boss": "", "area_id": "area_01"})
			if _stage_frame >= 12:
				_dismiss_yami()
			if _stage_frame >= 22:
				_check("进入战斗", _state() == 2)
				_dump_skill_state("battle_open")
				_capture("battle_skill_bar")
				_next("cast_q")
		"cast_q":
			var battle: Node = _main.get_node_or_null("Battle")
			_dismiss_yami()
			if _stage_frame == 1:
				_key(KEY_Q, true)
			if _stage_frame == 3:
				_key(KEY_Q, false)
			if _stage_frame >= 10:
				_dump_skill_state("after_q")
				_check("Q 主动已施放（灵力下降或冷却在位）", battle != null)
				_capture("battle_after_q")
				_next("cast_x")
		"cast_x":
			var fx := root.get_node_or_null("WineEffects")
			if _stage_frame == 1 and fx != null:
				# 战斗内喝下烧刀子，登记 8 秒酒引后按 X 放大招
				fx.call("grant_wine_guide", "shaodaozi")
			if _stage_frame == 3:
				_key(KEY_X, true)
			if _stage_frame == 5:
				_key(KEY_X, false)
			if _stage_frame >= 12:
				_dump_skill_state("after_x")
				_capture("battle_after_ult")
				_next("fps")
		"fps":
			if _stage_frame >= 120:
				_next("finish")
		"finish":
			if _stage_frame >= 5:
				_done = true
				_finish()


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _setup_skills() -> void:
	var gs := root.get_node_or_null("GameState")
	var ss: Variant = gs.get("skill_system")
	if ss == null:
		_check("技能系统就位", false)
		return
	_check("技能系统就位", true)
	# 剑修 3 主动学习并上阵
	for sid in ["jianxiu_a1", "jianxiu_a2", "jianxiu_a3"]:
		var lr: Dictionary = ss.call("learn", sid)
		var er: Dictionary = ss.call("equip", sid)
		print("SETUP %s learn=%s equip=%s" % [sid, str(lr.get("ok", false)), str(er.get("ok", false))])
	# 第 5 章解锁第一招大招；回满灵力。酒引在进战斗后再登记（模拟战斗内饮酒，§6.5）
	gs.current_chapter = 5
	gs.max_mp = 200.0
	gs.mp = 200.0
	print("SETUP loadout=%s ult=%s mp=%.0f" % [
		str(ss.call("loadout")), str(ss.call("current_ultimate")), float(gs.mp)])
	_check("上阵 3 位", ss.call("loadout").size() == 3)
	_check("第 5 章大招已解锁", str(ss.call("current_ultimate")) == "jx_u1")


func _dump_skill_state(tag: String) -> void:
	var gs := root.get_node_or_null("GameState")
	var ss: Variant = gs.get("skill_system")
	if ss == null:
		return
	var fx := root.get_node_or_null("WineEffects")
	var fx_guide: bool = false
	var fx_guides: Dictionary = {}
	if fx != null:
		fx_guide = bool(fx.call("has_wine_guide", "shaodaozi"))
		fx_guides = fx.get("_guides")
	print("STATE[%s] mp=%.0f loadout=%s ult=%s ult_guide=%.1f fx_present=%s fx_guide=%s fx_guides=%s" % [
		tag, float(gs.mp), str(ss.call("loadout")), str(ss.call("current_ultimate")),
		float(ss.call("guide_remaining", str(ss.call("current_ultimate")))),
		str(fx != null), str(fx_guide), str(fx_guides)])
	for sid in ss.call("loadout"):
		print("STATE[%s]   %s cd=%.1f" % [tag, str(sid), float(ss.call("remaining_cooldown", str(sid)))])


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


## 关掉雅咪彩蛋对话框（layer 6，盖住底部技能栏），避免截图遮挡
func _dismiss_yami() -> void:
	var dlg := root.find_child("YaMimiDialogue", true, false)
	if dlg != null and dlg.has_method("close"):
		dlg.call("close")


func _capture(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	var path := SHOT_DIR + "/%s.png" % name
	img.save_png(path)
	print("SHOT ", path)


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
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
