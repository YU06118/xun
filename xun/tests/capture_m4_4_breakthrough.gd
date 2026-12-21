## M4-4 大境界突破 · 真实窗口实机探针（opengl3，1920×1080，真实 push_input 键鼠）
## 流程：主菜单 → 大世界（喂经验到一酌 9 级封顶）→ 打开属性境界页核对突破区块（目标境 /
## 成功率 / 材料 / 按钮态）→ 真实点提交起确认弹窗 → 确认走通成功路径（落两盏 10 级）→
## 注入失败随机值复现失败路径（红反馈 + 冷却按钮禁用）→ 模拟战斗结算解除冷却（按钮恢复）。
## 探针存档只用槽 4，跑完清理；不依赖全局 user:// 旧存档。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_m4_4_breakthrough.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m4_4"
const PROBE_SLOT: int = 4

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node
var _pass: int = 0
var _fail: int = 0

# FPS 空闲采样
var _fps_frames: int = 0
var _fps_secs: float = 0.0
var _fps_measured: bool = false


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
	if _stage == "fps" and _stage_frame > 15:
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
			if _stage_frame >= 25:
				var gs := root.get_node_or_null("GameState")
				gs.debug_mode = true
				# 喂经验到一酌 9 级封顶（首次教学突破 100%）
				gs.realm_system.add_exp(gs, 1200)
				print("STEP[world] state=%d level=%d realm=%s 材料=%s" % [
					_state(), int(gs.level), str(gs.realm), str(gs.materials)])
				_check("开场喂经验到一酌 9 级", int(gs.level) == 9 and str(gs.realm) == "一酌")
				_next("panel")
		"panel":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1:
				_key(KEY_TAB, true)
			if _stage_frame == 3:
				_key(KEY_TAB, false)
			if _stage_frame == 6 and panel != null:
				panel.call("set_tab", 0)
			if _stage_frame == 16 and panel != null:
				var btn0 := panel.find_child("BreakthroughBtn", true, false)
				if btn0 != null:
					panel._scroll.ensure_control_visible(btn0)
			if _stage_frame >= 20:
				var gs := root.get_node_or_null("GameState")
				var btn := panel.find_child("BreakthroughBtn", true, false)
				if btn != null:
					panel._scroll.ensure_control_visible(btn)
				_check("突破按钮在位", btn != null)
				_check("封顶态按钮可用", btn != null and not bool(btn.disabled))
				_check("当前境界一酌", str(gs.realm) == "一酌")
				_capture("breakthrough_block")
				_next("confirm_open")
		"confirm_open":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 2:
				var btn := panel.find_child("BreakthroughBtn", true, false)
				if btn != null:
					panel._scroll.ensure_control_visible(btn)
			if _stage_frame == 5:
				var btn := panel.find_child("BreakthroughBtn", true, false)
				if btn != null:
					_click(btn)
					print("STEP[confirm_open] 点击突破按钮")
			if _stage_frame >= 12:
				var cbtn := panel.find_child("BreakthroughConfirmBtn", true, false)
				var cancel := panel.find_child("BreakthroughCancelBtn", true, false)
				_check("确认弹窗出现", cbtn != null)
				_check("取消按钮在位", cancel != null)
				_capture("breakthrough_confirm")
				_next("confirm_submit")
		"confirm_submit":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 3:
				var cbtn := panel.find_child("BreakthroughConfirmBtn", true, false)
				if cbtn != null:
					_click(cbtn)
					print("STEP[confirm_submit] 确认突破")
			if _stage_frame == 10 and panel != null:
				var status := panel.find_child("BreakthroughStatusLabel", true, false)
				if status != null:
					panel._scroll.ensure_control_visible(status)
			if _stage_frame >= 16:
				var gs := root.get_node_or_null("GameState")
				var panel2: Node = _main.get_node_or_null("SystemPanel")
				var status := panel2.find_child("BreakthroughStatusLabel", true, false)
				_check("成功后境界两盏", str(gs.realm) == "两盏")
				_check("成功后等级 10", int(gs.level) == 10)
				_check("成功后经验清零", int(gs.exp) == 0)
				_check("成功反馈标签在位", status != null)
				# P2-2：金色成功反馈下不再叠显红色未满级原因
				var red_reason := _find_reason_label(panel2, "未满级")
				_check("成功反馈未叠红色原因", red_reason == null)
				_capture("breakthrough_success")
				_next("failure")
		"failure":
			var gs := root.get_node_or_null("GameState")
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1:
				# 构造非首次封顶态：两盏 18 级；材料起始库存足量（he_sha/jiu_zao/tie_xie）
				gs.realm = "两盏"
				gs.level = 18
				gs.exp = 0
				# 注入高随机值 0.95（成功率 0.70）复现失败路径，走面板提交入口刷新反馈
				var res: Dictionary = panel.call("submit_breakthrough", 0.95)
				print("STEP[failure] 提交失败回执 ok=%s reason=%s rolled=%.2f" % [
					str(res.get("ok", false)), str(res.get("reason", "")), float(res.get("rolled", 0.0))])
			if _stage_frame == 10:
				var status := panel.find_child("BreakthroughStatusLabel", true, false)
				if status != null:
					panel._scroll.ensure_control_visible(status)
			if _stage_frame >= 14:
				var btn := panel.find_child("BreakthroughBtn", true, false)
				var status := panel.find_child("BreakthroughStatusLabel", true, false)
				_check("失败后冷却置位", bool(gs.break_cooldown))
				_check("失败后按钮禁用", btn != null and bool(btn.disabled))
				_check("失败境界不变两盏", str(gs.realm) == "两盏")
				_check("失败等级不变 18", int(gs.level) == 18)
				_check("失败反馈标签在位", status != null)
				_capture("breakthrough_failed")
				_next("cooldown_clear")
		"cooldown_clear":
			var gs := root.get_node_or_null("GameState")
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1:
				# 模拟一场战斗结算（胜 / 负均解除）；信号驱动面板清理旧失败反馈，不手动清状态
				gs.clear_breakthrough_cooldown()
			if _stage_frame >= 14:
				var btn := panel.find_child("BreakthroughBtn", true, false)
				if btn != null:
					panel._scroll.ensure_control_visible(btn)
				var status := panel.find_child("BreakthroughStatusLabel", true, false)
				_check("结算后冷却解除", not bool(gs.break_cooldown))
				_check("解除后按钮可用", btn != null and not bool(btn.disabled))
				_check("结算后旧失败反馈已清", status == null)
				_capture("breakthrough_cleared")
				_next("fps")
		"fps":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1 and panel != null:
				panel.call("close")
			if _stage_frame >= 150:
				_fps_measured = true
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


## 查找面板内文案包含指定子串的标签（用于核对突破拒绝原因是否叠显）；无则返回 null。
func _find_reason_label(panel: Node, substr: String) -> Label:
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
	# 探针只写槽 4，跑完清理
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.clear_slot(PROBE_SLOT)
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
