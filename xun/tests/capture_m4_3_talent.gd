## M4-3 天赋 · 真实窗口实机探针（opengl3，1920×1080，真实 push_input 键鼠）
## 流程：主菜单 → 大世界（1 级）→ 打开系统面板切到天赋页（选择前截图）→
## 真实点选 3 个天赋（选满 3 截图）→ 补 1 忘忧散、换一（替换后截图）。
## 探针存档只用槽 1，跑完清理；不依赖全局 user:// 旧存档。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_m4_3_talent.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m4_3"
const PROBE_SLOT: int = 1

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node
var _pass: int = 0
var _fail: int = 0
# 待依次点选的天赋（选满 3）
var _pick_queue: Array = ["t1", "t2", "t3"]
var _pick_idx: int = 0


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
				_next("world")
		"world":
			if _stage_frame >= 25:
				var gs := root.get_node_or_null("GameState")
				gs.debug_mode = true
				print("STEP[world] state=%d level=%d realm=%s debug=%s" % [_state(), int(gs.level), str(gs.realm), str(gs.debug_mode)])
				_check("开场为 1 级", int(gs.level) == 1)
				_check("开场境界一酌", str(gs.realm) == "一酌")
				_next("panel")
		"panel":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1:
				_key(KEY_TAB, true)
			if _stage_frame == 3:
				_key(KEY_TAB, false)
			if _stage_frame == 6 and panel != null:
				panel.call("set_tab", 5)
			if _stage_frame >= 18:
				var gs := root.get_node_or_null("GameState")
				print("STEP[panel] 天赋已选 %d 个，忘忧散 %d" % [
					gs.talent_system.selected_count(), gs.consumable_count(TalentSystem.WANGYOU_ID)])
				_check("选择前已选 0 个", gs.talent_system.selected_count() == 0)
				_capture("talent_before_select")
				_next("pick")
		"pick":
			# 逐一点选；每次点击后等待若干帧让面板重建刷新
			if _pick_idx < _pick_queue.size():
				var panel: Node = _main.get_node_or_null("SystemPanel")
				if _stage_frame == 3:
					var btn := _find_talent_btn(panel, str(_pick_queue[_pick_idx]))
					if btn != null:
						panel._scroll.ensure_control_visible(btn)
					if btn != null:
						var rect := btn.get_global_rect()
						print("STEP[pick] 天赋 %s 按钮 rect=%s center=%s" % [str(_pick_queue[_pick_idx]), str(rect), str(rect.get_center())])
				if _stage_frame == 6:
					var btn := _find_talent_btn(panel, str(_pick_queue[_pick_idx]))
					if btn != null:
						_click(btn)
						print("STEP[pick] 点击天赋 %s" % str(_pick_queue[_pick_idx]))
				if _stage_frame >= 14:
					_pick_idx += 1
					_stage_frame = 0
			else:
				var gs := root.get_node_or_null("GameState")
				if _stage_frame >= 6:
					print("STEP[full3] 已选 %d 个：%s attack=%.2f defense=%.2f max_hp=%.1f crit=%.3f" % [
						gs.talent_system.selected_count(), str(gs.talent_system.selected()),
						gs.attack, gs.defense, gs.max_hp, gs.crit_rate])
					_check("选满 3 个", gs.talent_system.selected_count() == 3)
					_check("已含 t1/t2/t3", gs.talent_system.has("t1") and gs.talent_system.has("t2") and gs.talent_system.has("t3"))
					# P1-1：选后三围即时落值，不等读档/升级/加点（基准 120/40/3000/0.05）
					_check("t1 攻击即时 ×1.12 ≈134.4", absf(gs.attack - 134.4) < 0.01)
					_check("t3 防御即时 ×1.15 ≈46", absf(gs.defense - 46.0) < 0.01)
					_check("未选 t4 生命保持 3000", absf(gs.max_hp - 3000.0) < 0.01)
					_check("未选 t5 暴击保持 0.05", absf(gs.crit_rate - 0.05) < 0.0001)
					_capture("talent_full_3")
					_next("confirm")
		"confirm":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 6 and panel != null:
				var cbtn := panel.find_child("ConfirmTalentBtn", true, false)
				if cbtn != null:
					_click(cbtn)
					print("STEP[confirm] 点击确认天赋")
			if _stage_frame >= 14:
				var gs := root.get_node_or_null("GameState")
				_check("确认后天赋锁定", gs.talent_system.is_confirmed())
				_next("replace_give")
		"replace_give":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 6 and panel != null:
				var give := panel.find_child("GiveWangsanBtn", true, false)
				if give != null:
					_click(give)
					print("STEP[replace_give] 点击补充忘忧散")
			if _stage_frame >= 12:
				_next("replace_pick")
		"replace_pick":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 3 and panel != null:
				var btn := _find_talent_btn(panel, "t4")
				if btn != null:
					panel._scroll.ensure_control_visible(btn)
			if _stage_frame == 6 and panel != null:
				var btn := _find_talent_btn(panel, "t4")
				if btn != null:
					_click(btn)
					print("STEP[replace_pick] 点选要换上的 t4（进入替换选择）")
			if _stage_frame >= 14:
				_next("replace_swap")
		"replace_swap":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 3 and panel != null:
				var btn := _find_talent_btn(panel, "t1")
				if btn != null:
					panel._scroll.ensure_control_visible(btn)
			if _stage_frame == 6 and panel != null:
				var btn := _find_talent_btn(panel, "t1")
				if btn != null:
					_click(btn)
					print("STEP[replace_swap] 点下已选 t1 完成换一")
			if _stage_frame >= 14:
				var gs := root.get_node_or_null("GameState")
				print("STEP[after_replace] 已选 %d 个：%s 忘忧散余量=%d 已用=%d" % [
					gs.talent_system.selected_count(), str(gs.talent_system.selected()),
					gs.consumable_count(TalentSystem.WANGYOU_ID), int(gs.get("talent_wangsan_used"))])
				_check("替换后 t4 入槽", gs.talent_system.has("t4"))
				_check("替换后 t1 离槽", not gs.talent_system.has("t1"))
				_check("替换后仍是 3 个", gs.talent_system.selected_count() == 3)
				_check("替换后仍锁定", gs.talent_system.is_confirmed())
				_check("忘忧散换一扣到 0", gs.consumable_count(TalentSystem.WANGYOU_ID) == 0)
				_check("已用忘忧散记账 1", int(gs.get("talent_wangsan_used")) == 1)
				_capture("talent_after_replace")
				_next("finish")
		"finish":
			if _stage_frame >= 5:
				_done = true
				_finish()


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _find_talent_btn(panel: Node, id: String) -> Button:
	if panel == null:
		return null
	var btn := panel.find_child("TalentBtn_%s" % id, true, false)
	return btn as Button


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


## 真实鼠标点击：在按钮全局矩形中心派发左键按下/抬起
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


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	# 探针只写槽 1，跑完清理，不依赖全局旧存档
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.clear_slot(PROBE_SLOT)
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
