## M4-1 等级与境界 · 真实窗口实机探针（opengl3，1920×1080，真实 push_input 键鼠）
## 流程：主菜单 → 大世界（1 级读数截图）→ 定位历练木桩按 F 逐级到 9 级封顶（截图）→
## 打开属性境界页核对小阶/本级经验/上限/基准三围（截图）→ 占位突破到两盏 10 级（截图）。
## 探针存档只用槽 3，跑完清理；不依赖全局 user:// 旧存档。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_m4_1_realm.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m4_1"

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node
var _pass: int = 0
var _fail: int = 0
var _f_presses: int = 0


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	if _done:
		return false
	_frame += 1
	_stage_frame += 1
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
				_next("world_level1")
		"world_level1":
			if _stage_frame >= 25:
				var gs := root.get_node_or_null("GameState")
				print("STEP[level1] state=%d level=%d exp=%d realm=%s" % [
					_state(), int(gs.level), int(gs.exp), str(gs.realm)])
				_check("开场为 1 级", int(gs.level) == 1)
				_check("开场境界一酌", str(gs.realm) == "一酌")
				_dump("level1")
				_capture("level_1_world")
				_next("dummy_farm")
		"dummy_farm":
			var world: Node = _main.get_node_or_null("World")
			if world != null and world.get_player() != null:
				var dummy_pos: Vector2 = world.call("get_dummy_pos")
				world.get_player().global_position = dummy_pos
			if _stage_frame % 6 == 1:
				_key(KEY_F, true)
			if _stage_frame % 6 == 3:
				_key(KEY_F, false)
				_f_presses += 1
			var gs := root.get_node_or_null("GameState")
			var capped: bool = gs != null and bool(gs.is_at_cap())
			if capped or _stage_frame >= 260:
				print("STEP[capped] F 按压 %d 次 level=%d exp=%d realm=%s" % [
					_f_presses, int(gs.level), int(gs.exp), str(gs.realm)])
				_check("升到一酌上限 9 级", int(gs.level) == 9 and str(gs.realm) == "一酌")
				_next("settle_cap")
		"settle_cap":
			# 等 HUD / 玩家节点同步到 9 级后再截图，避免抓到升级当帧的旧读数
			if _stage_frame >= 18:
				var gs := root.get_node_or_null("GameState")
				_dump("capped")
				_capture("level_9_capped")
				_next("panel")
		"panel":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1:
				_key(KEY_TAB, true)
			if _stage_frame == 3:
				_key(KEY_TAB, false)
			if _stage_frame == 6 and panel != null:
				panel.call("set_tab", 0)
			if _stage_frame >= 18:
				var gs := root.get_node_or_null("GameState")
				print("STEP[panel] 境界=%s 小阶=%s 本级经验=%d 上限=%.1f 基准三围=%s" % [
					str(gs.realm), str(gs.sub_stage()), int(gs.exp), gs.exp_budget(),
					str(gs.base_attrs())])
				_check("面板显示小阶", str(gs.sub_stage()) != "")
				_check("面板经验上限为正", gs.exp_budget() > 0.0)
				_capture("panel_realm_attr")
				_next("breakthrough")
		"breakthrough":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1:
				if panel != null:
					_key(KEY_TAB, true)
			if _stage_frame == 3:
				_key(KEY_TAB, false)
			if _stage_frame == 6:
				var gs := root.get_node_or_null("GameState")
				var res: Dictionary = gs.apply_breakthrough()
				print("STEP[breakthrough] res=%s" % str(res))
				_check("占位突破成功", bool(res.get("ok", false)))
				_check("突破后境界两盏", str(gs.realm) == "两盏")
				_check("突破后等级 10", int(gs.level) == 10)
				_check("突破后经验清零", int(gs.exp) == 0)
			if _stage_frame >= 18:
				var gs := root.get_node_or_null("GameState")
				print("STEP[level10] level=%d exp=%d realm=%s 小阶=%s" % [
					int(gs.level), int(gs.exp), str(gs.realm), str(gs.sub_stage())])
				_dump("level10")
				_capture("level_10_breakthrough")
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


func _dump(tag: String) -> void:
	var gs := root.get_node_or_null("GameState")
	if gs != null:
		print("STATE[%s] hp=%d/%d mp=%d/%d atk=%d def=%d spd=%d crit=%.3f level=%d exp=%d realm=%s stage=%s" % [
			tag, gs.hp, gs.max_hp, gs.mp, gs.max_mp, gs.attack, gs.defense, gs.speed, gs.crit_rate,
			gs.level, gs.exp, str(gs.realm), str(gs.sub_stage())])
		var base: Dictionary = gs.base_attrs()
		print("BASE[%s] hp=%.1f mp=%.1f atk=%.1f def=%.1f speed=%.1f crit=%.3f dodge=%.3f" % [
			tag, base.get("hp", 0.0), base.get("mp", 0.0), base.get("atk", 0.0), base.get("def", 0.0),
			base.get("speed", 0.0), base.get("crit", 0.0), base.get("dodge", 0.0)])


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
	# 探针只写槽 3，跑完清理，不依赖全局旧存档
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.clear_slot(3)
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
