## M3c 酿酒面板接入测试（headless，加载真实 main.tscn）
## 流程：新游戏进入大世界 → 走到酿酒台按 F 开面板 → 选料（浊酒）→ 歇一日×2 发酵期满 →
## 蒸馏 → 看火 → 三段停火（光标置中命中黄区）→ 出酒入库（上品）→ Esc 关闭回到世界。
## 核对：面板可见且进程模式 ALWAYS、世界停用、玩家位置不变、出酒库存与上品计数、关闭恢复世界。
## 运行：$G --headless --path <xun> --script res://tests/test_m3c_brewing_panel.gd

extends SceneTree

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false

var _main: Node
var _world: Node
var _panel: Node
var _gs: Node

var _pass: int = 0
var _fail: int = 0
var _player_pos_before: Vector2 = Vector2.ZERO
var _wine_before: int = 0
var _heat_round: int = 0


func _initialize() -> void:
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
			if _stage_frame >= 25:
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame == 1:
				_world = _main.get_node_or_null("World")
				_panel = _main.get_node_or_null("BrewingPanel")
				_gs = root.get_node_or_null("GameState")
				var p: Node = _world.call("get_player")
				var station: Vector2 = _world.call("get_brew_station_pos")
				p.global_position = station
				_player_pos_before = p.global_position
			if _stage_frame >= 12:
				_key(KEY_F, true)
			if _stage_frame == 13:
				_key(KEY_F, false)
			if _stage_frame >= 20:
				_next("open")
		"open":
			if _stage_frame >= 4:
				_check("F 进入酿酒状态", _state() == 6)
				_check("酿酒面板可见", bool(_panel.call("is_open")))
				_check("面板进程模式 ALWAYS", int(_panel.process_mode) == Node.PROCESS_MODE_ALWAYS)
				var world_active: bool = bool(_world.get("_world_active"))
				_check("打开面板时世界停用", not world_active)
				_next("select")
		"select":
			if _stage_frame == 1:
				_click_select("zhuojiu")
			if _stage_frame >= 8:
				var active: Dictionary = _gs.active_brew
				_check("选料后在酿浊酒", str(active.get("wine_id", "")) == "zhuojiu")
				_check("选料阶段为发酵", str(active.get("stage", "")) == "ferment")
				_next("ferment")
		"ferment":
			if _stage_frame == 1:
				_press_day()
			if _stage_frame == 3:
				_press_day()
			if _stage_frame >= 8:
				var status: Dictionary = _panel.get("_brewing").ferment_status()
				_check("发酵 2 天期满", bool(status.get("ready", false)))
				_press_distill()
				_next("distilled")
		"distilled":
			if _stage_frame >= 6:
				_check("蒸馏后待火候", str(_gs.active_brew.get("stage", "")) == "distilled")
				_press_heat()
				_next("heat")
		"heat":
			if _stage_frame == 1:
				_wine_before = int(_gs.wines.get("zhuojiu", 0))
			_pin_center()
			if _stage_frame % 3 == 1:
				_press_stop_heat()
				_heat_round += 1
			if _heat_round >= 3 and _stage_frame >= 12:
				_next("result")
		"result":
			if _stage_frame >= 4:
				_check("出酒后回到结果页", str(_panel.get("_page")) == "result")
				_check("浊酒入库存 +1", int(_gs.wines.get("zhuojiu", 0)) == _wine_before + 1)
				_check("三段全中记上品 1", int(_gs.wine_premium.get("zhuojiu", 0)) == 1)
				_next("close")
		"close":
			if _stage_frame == 1:
				_key(KEY_ESCAPE, true)
			if _stage_frame == 3:
				_key(KEY_ESCAPE, false)
			if _stage_frame >= 10:
				_check("Esc 回到世界状态", _state() == 1)
				_check("面板已关闭", not bool(_panel.call("is_open")))
				var world_active: bool = bool(_world.get("_world_active"))
				_check("关闭后世界恢复", world_active)
				var p: Node = _world.call("get_player")
				_check("玩家位置未被面板改动", p.global_position.distance_to(_player_pos_before) < 1.0)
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


func _find_body_buttons() -> Array:
	var body: VBoxContainer = _panel.get("_body")
	return body.find_children("*", "Button", true, false)


func _find_btn(prefix: String) -> Button:
	for b in _find_body_buttons():
		if str((b as Button).text).begins_with(prefix):
			return b as Button
	return null


func _click_select(wine_id: String) -> void:
	for b in _find_body_buttons():
		if str(b.get_meta("wine_id", "")) == wine_id:
			b.emit_signal("pressed")
			return


func _press_day() -> void:
	var btn := _find_btn("歇一日")
	if btn != null:
		btn.emit_signal("pressed")


func _press_distill() -> void:
	var btn := _find_btn("入甑蒸馏")
	if btn != null:
		btn.emit_signal("pressed")


func _press_heat() -> void:
	var btn := _find_btn("看火")
	if btn != null:
		btn.emit_signal("pressed")


func _pin_center() -> void:
	_panel.set("_cursor", 0.5)


func _press_stop_heat() -> void:
	_pin_center()
	var btn := _find_btn("停火")
	if btn != null:
		btn.emit_signal("pressed")


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
