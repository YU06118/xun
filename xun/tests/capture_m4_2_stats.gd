## M4-2 属性体系与加点 / 洗点 · 真实窗口实机探针（opengl3，1920×1080，真实 push_input 键鼠）
## 流程：主菜单 → 大世界（1 级、可用点 10 读数截图）→ 打开属性境界页 →
## 真实鼠标点「生命 +1」三次（核对生命上限/HUD 血条抬高、点数 7）→ 调试授予洗尘丹 →
## 点「洗点（洗尘丹）」全额返还（点数回 10、生命回到基准、丹药扣 1）→ 再授予丹药并重分两点（截图）。
## 探针存档只用槽 1，跑完清理；不依赖全局 user:// 旧存档。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_m4_2_stats.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m4_2"

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node
var _pass: int = 0
var _fail: int = 0

var _base_max_hp: float = 0.0
var _base_max_mp: float = 0.0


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
				_next("world_settle")
		"world_settle":
			if _stage_frame >= 25:
				var gs := root.get_node_or_null("GameState")
				# 探针开启调试授丹入口；正式画面默认关闭
				gs.show_debug_actions = true
				_base_max_hp = float(gs.max_hp)
				_base_max_mp = float(gs.max_mp)
				print("STEP[world] state=%d level=%d free_points=%d hp=%d/%d mp=%d/%d" % [
					_state(), int(gs.level), int(gs.attr_points), gs.hp, gs.max_hp, gs.mp, gs.max_mp])
				_check("开场为 1 级", int(gs.level) == 1)
				_check("开场可用点 10", int(gs.attr_points) == 10)
				_dump("before")
				_capture("01_before_allocate")
				_next("open_panel")
		"open_panel":
			var panel: Node = _main.get_node_or_null("SystemPanel")
			if _stage_frame == 1:
				_key(KEY_TAB, true)
			if _stage_frame == 3:
				_key(KEY_TAB, false)
			if _stage_frame == 6 and panel != null:
				panel.call("set_tab", 0)
			if _stage_frame >= 18:
				var gs := root.get_node_or_null("GameState")
				print("STEP[panel] 可用点=%d 洗尘丹=%d 生命=%d/%d" % [
					int(gs.attr_points), gs.consumable_count("xichen_dan"), gs.hp, gs.max_hp])
				_check("面板可用点显示 10", int(gs.attr_points) == 10)
				_capture("02_panel_before")
				_next("allocate")
		"allocate":
			# 真实鼠标点「生命 +1」三次；先滚到可视区，隔帧再点；每轮重新取节点（面板已重建）
			if _stage_frame == 2:
				_ensure_named("Alloc_hp")
			elif _stage_frame == 5:
				_click_named("Alloc_hp")
			elif _stage_frame == 9:
				_ensure_named("Alloc_hp")
			elif _stage_frame == 12:
				_click_named("Alloc_hp")
			elif _stage_frame == 16:
				_ensure_named("Alloc_hp")
			elif _stage_frame == 19:
				_click_named("Alloc_hp")
			if _stage_frame >= 24:
				var gs := root.get_node_or_null("GameState")
				print("STEP[allocate] 可用点=%d 生命=%d/%d 攻击=%d" % [
					int(gs.attr_points), gs.hp, gs.max_hp, gs.attack])
				_check("三次加点后可用点 7", int(gs.attr_points) == 7)
				_check("生命上限随加点抬高", float(gs.max_hp) > _base_max_hp)
				_check("生命加点记 3", int(gs.attrs.get("生命", 0)) == 3)
				_dump("after_allocate")
				_capture("03_after_allocate")
				_next("levelup_check")
		"levelup_check":
			# J1/J2：加点后升 1 级，攻击/生命上限保留加点部分（同会话不丢）
			var gs := root.get_node_or_null("GameState")
			if _stage_frame == 2:
				gs.add_exp(300)
			if _stage_frame >= 12:
				var base: Dictionary = gs.base_attrs()
				var expect_hp: float = float(base["hp"]) + 3.0 * gs.stats_system.attr_per_point("生命")
				var expect_atk: float = float(base["atk"])
				print("STEP[levelup] level=%d 生命=%d/%d 攻击=%d 基准生命=%d 基准攻击=%d" % [
					int(gs.level), gs.hp, gs.max_hp, gs.attack, base["hp"], base["atk"]])
				_check("升级后生命上限保留 3 点加点", absf(float(gs.max_hp) - expect_hp) < 0.01)
				_check("升级后攻击保留基准（无攻击加点）", absf(float(gs.attack) - expect_atk) < 0.01)
				_capture("03b_after_levelup")
				_next("grant_dan")
		"grant_dan":
			if _stage_frame == 2:
				_ensure_named("GiveDanButton")
			elif _stage_frame == 5:
				_click_named("GiveDanButton")
			if _stage_frame >= 12:
				var gs := root.get_node_or_null("GameState")
				print("STEP[grant_dan] 洗尘丹=%d" % gs.consumable_count("xichen_dan"))
				_check("调试授予洗尘丹 1 个", gs.consumable_count("xichen_dan") == 1)
				_next("wash")
		"wash":
			if _stage_frame == 2:
				_ensure_named("WashButton")
			elif _stage_frame == 5:
				_click_named("WashButton")
			if _stage_frame >= 14:
				var gs := root.get_node_or_null("GameState")
				var base_w: Dictionary = gs.base_attrs()
				var expect_points: int = gs.stats_system.expected_granted(int(gs.level))
				print("STEP[wash] 可用点=%d 生命=%d/%d 洗尘丹=%d 生命加点=%d 基准生命=%d" % [
					int(gs.attr_points), gs.hp, gs.max_hp, gs.consumable_count("xichen_dan"),
					int(gs.attrs.get("生命", 0)), base_w["hp"]])
				_check("洗后可用点=当前等级应发口径", int(gs.attr_points) == expect_points)
				_check("洗后生命加点清零", int(gs.attrs.get("生命", 0)) == 0)
				_check("洗后生命上限回到当前等级基准", absf(float(gs.max_hp) - float(base_w["hp"])) < 0.01)
				_check("洗后洗尘丹扣 1", gs.consumable_count("xichen_dan") == 0)
				_dump("after_wash")
				_capture("04_after_wash")
				_next("reallocate")
		"reallocate":
			if _stage_frame == 2:
				_ensure_named("GiveDanButton")
			elif _stage_frame == 5:
				_click_named("GiveDanButton")
			elif _stage_frame == 8:
				_ensure_named("Alloc_hp")
			elif _stage_frame == 11:
				_click_named("Alloc_hp")
			elif _stage_frame == 14:
				_ensure_named("Alloc_hp")
			elif _stage_frame == 17:
				_click_named("Alloc_hp")
			if _stage_frame >= 24:
				var gs := root.get_node_or_null("GameState")
				var expect_points: int = gs.stats_system.expected_granted(int(gs.level)) - 2
				print("STEP[reallocate] 可用点=%d 生命加点=%d 洗尘丹=%d" % [
					int(gs.attr_points), int(gs.attrs.get("生命", 0)), gs.consumable_count("xichen_dan")])
				_check("再用丹后重分两点", int(gs.attrs.get("生命", 0)) == 2)
				_check("重分后可用点=应发口径减 2", int(gs.attr_points) == expect_points)
				_capture("05_reallocate")
				_next("bottom")
		"bottom":
			# 滚到内容区底部，核对进阶/特色只读行
			var scroll := _find_by_name(_main, "ContentScroll")
			if scroll != null:
				var bar: VScrollBar = scroll.get_v_scroll_bar()
				if bar != null:
					scroll.scroll_vertical = int(bar.max_value)
			if _stage_frame >= 6:
				_capture("06_adv_special")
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


## 按名字递归查找按钮并做真实鼠标点击（滚动到可视区 → 移动 → 按下 → 松开）。
func _click_named(name: String) -> void:
	var btn := _find_panel_button(name)
	if btn == null:
		_fail += 1
		print("FAIL 按钮未找到：%s" % name)
		return
	_ensure_visible(btn)
	var center: Vector2 = btn.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = center
	motion.global_position = center
	Input.parse_input_event(motion)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = center
	press.global_position = center
	press.pressed = true
	Input.parse_input_event(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = center
	release.global_position = center
	release.pressed = false
	Input.parse_input_event(release)


## 只定位并滚动，不点击（隔帧后再走 _click_named）。
func _ensure_named(name: String) -> void:
	var btn := _find_panel_button(name)
	if btn == null:
		_fail += 1
		print("FAIL 按钮未找到：%s" % name)
		return
	_ensure_visible(btn)


func _find_panel_button(name: String) -> Control:
	var panel: Node = _main.get_node_or_null("SystemPanel")
	if panel == null:
		return null
	return _find_by_name(panel, name)


func _find_by_name(node: Node, name: String) -> Control:
	if node.name == name:
		return node as Control
	for c in node.get_children():
		var r := _find_by_name(c, name)
		if r != null:
			return r
	return null


## 递归找面板滚动容器，滚动内容区保证按钮在可视范围内再点击。
func _ensure_visible(btn: Control) -> void:
	var scroll := _find_by_name(_main, "ContentScroll")
	if scroll == null:
		return
	var btn_rect: Rect2 = btn.get_global_rect()
	var view_rect: Rect2 = scroll.get_global_rect()
	if btn_rect.end.y > view_rect.end.y:
		scroll.scroll_vertical += int(btn_rect.end.y - view_rect.end.y) + 24
	elif btn_rect.position.y < view_rect.position.y:
		scroll.scroll_vertical -= int(view_rect.position.y - btn_rect.position.y) + 24


func _dump(tag: String) -> void:
	var gs := root.get_node_or_null("GameState")
	if gs != null:
		print("STATE[%s] hp=%d/%d mp=%d/%d atk=%d def=%d spd=%d crit=%.3f dodge=%.3f free=%d" % [
			tag, gs.hp, gs.max_hp, gs.mp, gs.max_mp, gs.attack, gs.defense, gs.speed, gs.crit_rate,
			gs.dodge_rate, int(gs.attr_points)])
		print("ATTRS[%s] %s" % [tag, str(gs.attrs)])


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
		sm.clear_slot(1)
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
