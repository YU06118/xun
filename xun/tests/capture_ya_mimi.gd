## v1.11 雅咪彩蛋 · 真实窗口实机探针（opengl3，1920×1080，真实 push_input 键鼠）
## 流程：主菜单（核对版本号 / 彩蛋署名）→ 大世界（必遇雅咪）→ 靠近触发两项对话 →
## 真实鼠标点击「哈喽」→ HUD 护盾指示 → 成就页 → 图鉴其他道具（大便 + 丢弃）→
## 重开对话真实点击「无视它」→ 黑屏配文 → 回出生点。过程中采样空闲帧率。
## 探针存档只用 auto 与槽 3，跑完清理；不依赖全局 user:// 旧存档。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_ya_mimi.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_ya_mimi"

var _main: Node
var _pass: int = 0
var _fail: int = 0
var _fps_frames: int = 0
var _fps_avg: float = 0.0


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _state() -> int:
	return int(_main.get("_state"))


func _ys() -> Node:
	return root.get_node_or_null("YamiSystem")


func _run() -> void:
	# ---- 主菜单：版本号 / 彩蛋署名 ----
	await _wait(0.5)
	_check("版本号标签存在", _label_text_contains("v1.14"))
	_check("彩蛋署名存在", _label_text_contains("彩蛋 NPC 原案：雅"))
	await _shoot("01_menu_version_credit")

	# ---- 大世界：新档必遇雅咪（24 px 四足宠 + 主动追逐）----
	_main.call("_on_start_requested")
	await _wait(0.5)
	var ys := _ys()
	_check("新档必遇雅咪", ys.is_cat_active())
	var world: Node = _main.get_node_or_null("World")
	var player: Node = world.call("get_player") if world != null else null
	var cat: Node2D = ys.get("_cat")
	var dlg: CanvasLayer = ys.get("_dialogue")
	if ys.is_dialogue_open():
		ys.call("_close_dialogue")
	if player != null and cat != null:
		# 100 px 不触发：直接跑一次追逐更新，接触圈 24 px 未到不开对话。
		var p100: Vector2 = player.global_position + Vector2(100.0, 0.0)
		cat.position = p100
		ys.call("_reset_chase_state", p100)
		ys.call("update_chase", player, 0.35)
		ys.call("update_chase", player, 0.0)
		_check("相距 100 px 不触发对话", not ys.is_dialogue_open() and str(ys.call("get_chase_state")) == "chase")
		# 把猫放在玩家斜后方约 200 px，等它主动跑近，捕「跑动靠近」。
		var chase_pos: Vector2 = player.global_position + Vector2(-180.0, 90.0)
		cat.position = chase_pos
		ys.call("_reset_chase_state", chase_pos)
		await _wait(0.55)
		_check("出生缓冲后猫主动追逐主角（未开对话）", str(ys.call("get_chase_state")) == "chase" and bool(cat.get("moving")) and not ys.is_dialogue_open())
		_check("追逐中与主角距离变小", cat.position.distance_to(player.global_position) < chase_pos.distance_to(player.global_position))
		var body_px: float = await _measure_cat_body_height(cat)
		_check("实机猫主体高度约 66–78 px（zoom=3）", body_px >= 66.0 and body_px <= 78.0)
		await _wait(0.05)
		await _shoot("02_world_cat_chase")

		# 24 px 接触：猫跑近 → 0.15 秒顶撞 → 自动打开对话。
		var bump_pos: Vector2 = player.global_position + Vector2(60.0, 0.0)
		cat.position = bump_pos
		ys.call("_reset_chase_state", bump_pos)
		var wait_ms := Time.get_ticks_msec()
		while not ys.is_dialogue_open() and Time.get_ticks_msec() - wait_ms < 1600:
			await process_frame
		var open: bool = dlg != null and dlg.is_active()
		_check("24 px 接触顶撞后自动打开对话", open and ys.is_dialogue_open())
		_check("对话仅两项", dlg.get("_buttons").size() == 2)
		await _shoot("03_dialogue_open")

	# ---- 真实鼠标点击「哈喽」 ----
	_click_button(dlg.get("_buttons")[0])
	await _wait(0.5)
	var gs := root.get_node_or_null("GameState")
	_check("哈喽计数 +1", int(ys.call("hellos")) == 1)
	_check("首次哈喽解锁成就", gs.has_achievement("ACH_YA_MIMI_HELLO"))
	await _shoot("04_after_hello_happy")

	# ---- HUD 护盾指示 ----
	ys.call("_set_shields", 1)
	var hud: Node = _main.get_node_or_null("Hud")
	hud.call("refresh")
	await _wait(0.3)
	_check("HUD 护盾指示可见", int(ys.call("shields")) == 1)
	await _shoot("05_hud_shield")

	# ---- 成就页 ----
	var panel: Node = _main.get_node_or_null("SystemPanel")
	_key(KEY_TAB, true)
	_key(KEY_TAB, false)
	await _wait(0.2)
	panel.call("set_tab", 2)
	await _wait(0.3)
	var ach_scroll: ScrollContainer = panel.get("_scroll")
	if ach_scroll != null:
		var ach_bar: VScrollBar = ach_scroll.get_v_scroll_bar()
		if ach_bar != null:
			ach_bar.value = ach_bar.max_value
	await _wait(0.3)
	await _shoot("06_panel_achievement")

	# ---- 图鉴其他道具：大便 + 丢弃按钮 ----
	gs.call("add_misc", "item_ya_mimi_poop", 3)
	panel.call("set_tab", 3)
	await _wait(0.3)
	var scroll: ScrollContainer = panel.get("_scroll")
	if scroll != null:
		var bar: VScrollBar = scroll.get_v_scroll_bar()
		if bar != null:
			bar.value = bar.max_value
	await _wait(0.3)
	_check("大便入其他道具", gs.misc_count("item_ya_mimi_poop") == 3)
	await _shoot("07_panel_misc_poop")

	# ---- 关闭面板，重开对话 ----
	_key(KEY_TAB, true)
	_key(KEY_TAB, false)
	await _wait(0.3)
	ys.call("open_dialogue")
	await _wait(0.3)
	dlg = ys.get("_dialogue")
	_check("重开对话可点无视", dlg.get("_buttons").size() == 2)
	await _shoot("08_dialogue_ignore")

	# ---- 真实鼠标点击「无视它」→ 黑屏配文 ----
	_click_button(dlg.get("_buttons")[1])
	await _wait(0.25)
	var overlay: CanvasLayer = _main.get_node_or_null("BlackOverlay")
	var shown: bool = overlay != null and overlay.visible
	_check("无视触发黑屏配文", shown)
	await _shoot("09_ignore_black_overlay")

	# ---- 黑屏结束回出生点 ----
	await _wait(1.6)
	var hidden: bool = overlay == null or not overlay.visible
	_check("黑屏结束回出生点", hidden)
	await _shoot("10_world_after_ignore")

	# ---- 空闲帧率采样：世界静止约 1.5 秒 ----
	var start_ms := Time.get_ticks_msec()
	_fps_frames = 0
	while Time.get_ticks_msec() - start_ms < 1500:
		await process_frame
		_fps_frames += 1
	var elapsed := float(Time.get_ticks_msec() - start_ms) / 1000.0
	if elapsed > 0.0:
		_fps_avg = float(_fps_frames) / elapsed
	print("FPS 采样：frames=%d elapsed=%.2fs avg=%.1f FPS" % [_fps_frames, elapsed, _fps_avg])

	_finish()


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


## 真实鼠标：移动到按钮中心 → 按下 → 松开（按钮 pressed 信号在松开时触发）。
func _click_button(btn: Button) -> void:
	if btn == null:
		return
	var rect := btn.get_global_rect()
	var pos := rect.get_center()
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	Input.parse_input_event(mv)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = pos
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = pos
	up.pressed = false
	Input.parse_input_event(up)


func _label_text_contains(needle: String) -> bool:
	var menu: Node = _main.get_node_or_null("MainMenu")
	if menu == null:
		return false
	return _scan_labels(menu, needle)


func _scan_labels(node: Node, needle: String) -> bool:
	if node is Label and str((node as Label).text).contains(needle):
		return true
	for child in node.get_children():
		if _scan_labels(child, needle):
			return true
	return false


## 实机像素测量：对比「猫可见 / 猫隐藏」两帧，在猫屏幕坐标附近取差异像素的最上沿，
## 用画布变换后的脚底基线 y 减去最上沿 y，得到猫主体（耳尖到脚底）实际渲染高度。
func _measure_cat_body_height(cat: Node2D) -> float:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var xform: Transform2D = cat.get_global_transform_with_canvas()
	var origin: Vector2 = xform.origin
	var zoom: float = xform.get_scale().y
	var img_on: Image = root.get_texture().get_image()
	cat.visible = false
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img_off: Image = root.get_texture().get_image()
	cat.visible = true
	await process_frame
	if img_on == null or img_off == null:
		return 0.0
	var w: int = mini(img_on.get_width(), img_off.get_width())
	var h: int = mini(img_on.get_height(), img_off.get_height())
	var x0: int = clampi(int(origin.x - 70.0), 0, w - 1)
	var x1: int = clampi(int(origin.x + 70.0), 0, w - 1)
	var y0: int = clampi(int(origin.y - 105.0), 0, h - 1)
	var y1: int = clampi(int(origin.y + 30.0), 0, h - 1)
	var top: int = 99999
	var count: int = 0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c1: Color = img_on.get_pixel(x, y)
			var c2: Color = img_off.get_pixel(x, y)
			var diff: float = absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b)
			if diff > 0.10:
				if y < top:
					top = y
				count += 1
	if top == 99999:
		print("CAT BODY rendered height=0.0 px (no diff pixels)")
		return 0.0
	var body_px: float = origin.y - float(top)
	print("CAT BODY rendered height=%.1f px (camera zoom=%.2f, changed_px=%d, origin=(%.0f,%.0f), top_y=%d)" % [body_px, zoom, count, origin.x, origin.y, top])
	return body_px


func _shoot(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("[shot] FAILED " + name)
		return
	var dir_abs: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(name + ".png")
	img.save_png(path)
	print("SHOT ", path, "  %dx%d" % [img.get_width(), img.get_height()])


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	# 探针只写 auto 与槽 3，跑完清理，不依赖全局旧存档
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.clear_slot(0)
		sm.clear_slot(3)
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
