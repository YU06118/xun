## M5 八区内容线 · 真实窗口实机探针（opengl3，1920×1080）
## 流程：主菜单 → 大世界（area_01）→ M 区域总览面板（八区卡片/行当/夜话/规则收录/封坛）→
## 切换 area_02 / area_04 → 走近 NPC 对话 → 触发一场主祟战（b1）。
## 截图落 res://docs/qa/screenshots_m5_content/（PNG 仅本地，不入 git）。
## 运行：xvfb-run -a -s "-screen 0 1920x1080x24" $G --path <xun> --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m5_content.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m5_content"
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
	match _stage:
		"boot":
			if _stage_frame >= 30:
				print("STEP[boot] 主菜单就绪 state=%d" % _state())
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame >= 25:
				gs.debug_mode = true
				gs.flags["money"] = 1000
				print("STEP[world] state=%d area=%s" % [_state(), str(gs.current_area_id())])
				_check("大世界进入成功", _state() == 1)
				_check("默认区域 area_01", gs.current_area_id() == "area_01")
				_capture("world_area01")
				_next("panel")
		"panel":
			if _stage_frame == 1:
				_main.call("_open_region")
			if _stage_frame >= 18:
				var panel: Node = _main.get_node_or_null("RegionPanel")
				_check("区域面板已打开", panel != null and bool(panel.call("is_open")))
				_capture("region_panel")
				_next("close_panel")
		"close_panel":
			if _stage_frame == 1:
				_main.call("_close_region")
			if _stage_frame >= 10:
				_next("switch_a02")
		"switch_a02":
			if _stage_frame == 1:
				var ok: bool = bool(_main.call("_switch_area", "area_02"))
				print("STEP[switch_a02] ok=%s" % str(ok))
				_check("切换到 area_02 成功", ok)
			if _stage_frame >= 15:
				_check("当前区域为 area_02", gs.current_area_id() == "area_02")
				_capture("world_area02")
				_next("switch_a04")
		"switch_a04":
			if _stage_frame == 1:
				var ok: bool = bool(_main.call("_switch_area", "area_04"))
				print("STEP[switch_a04] ok=%s" % str(ok))
				_check("切换到 area_04 成功", ok)
			if _stage_frame >= 15:
				_check("当前区域为 area_04", gs.current_area_id() == "area_04")
				_capture("world_area04")
				_next("dialogue")
		"dialogue":
			if _stage_frame == 2:
				var world: Node = _main.get("_world")
				if world != null:
					var npcs_var: Variant = world.get("_npcs")
					var npcs: Array = npcs_var if npcs_var is Array else []
					if not npcs.is_empty():
						var npc: Dictionary = npcs[0]
						var player: Node = world.call("get_player")
						if player != null:
							player.global_position = npc.get("pos", Vector2.ZERO)
						world.call("interact")
						print("STEP[dialogue] 走近 NPC %s" % str(npc.get("npc_id", "")))
			if _stage_frame >= 14:
				_check("NPC 对话面板弹出", _state() == 3)
				_capture("npc_dialogue")
				_next("close_dialogue")
		"close_dialogue":
			if _stage_frame == 1:
				var dlg: Node = _main.get("_dialogue")
				if dlg != null:
					dlg.call("hide_box")
				_main.call("_on_dialogue_finished")
			if _stage_frame >= 10:
				_next("boss")
		"boss":
			if _stage_frame == 2:
				_main.call("_on_battle_requested", {
					"enemies": ["m1_1"],
					"boss": "b1",
					"area_id": "area_01",
				})
				print("STEP[boss] 触发主祟战 b1")
			if _stage_frame >= 18:
				_check("进入主祟战状态", _state() == 2)
				_capture("boss_battle")
				_next("fps")
		"fps":
			if _stage_frame >= 150:
				_next("finish")
		"finish":
			if _stage_frame >= 5:
				_done = true
				_finish()


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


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
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.clear_slot(PROBE_SLOT)
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
