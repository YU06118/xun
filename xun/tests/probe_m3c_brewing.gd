## M3c 酿酒真实窗口探针（非 headless，opengl3，1920×1080，真实 push_input 键鼠）
## 流程：新游戏进入大世界 → 走到酿酒台按 F 开面板 → 真实鼠标点击选料（浊酒）→ 歇一日×2 发酵期满 →
## 入甑蒸馏 → 看火 → 火候三段停火（光标置中命中黄区）→ 出酒入库（上品）。
## 出酒后实测两条饮酒路径：世界酒池喝上品浊酒（回执 premium、效果值 ×1.10）、快捷栏喝一坛普通（不乘）。
## 截图：面板初态（选料）、火候中、出酒结果、酒池上品、快捷栏普通；存读档往返走槽 5，跑完清理槽 5，不碰其他槽位。
## 运行：
##   $env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
##   & $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/probe_m3c_brewing.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m3c"

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false

var _main: Node
var _world: Node
var _panel: Node
var _gs: Node
var _sm: Node

var _pass: int = 0
var _fail: int = 0
var _heat_round: int = 0
var _wine_before: int = 0
var _player_pos: Vector2 = Vector2.ZERO


func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))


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
			if _stage_frame >= 20:
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame == 1:
				_world = _main.get_node_or_null("World")
				_panel = _main.get_node_or_null("BrewingPanel")
				_gs = root.get_node_or_null("GameState")
				_sm = root.get_node_or_null("SaveManager")
				var p: Node = _world.call("get_player")
				var station: Vector2 = _world.call("get_brew_station_pos")
				p.global_position = station
				_player_pos = p.global_position
			if _stage_frame == 6:
				_capture("brew_station.png")
			if _stage_frame >= 10:
				_key(KEY_F, true)
			if _stage_frame == 11:
				_key(KEY_F, false)
			if _stage_frame >= 18:
				_next("open")
		"open":
			if _stage_frame >= 4:
				_check("F 进入酿酒状态", _state() == 6)
				_check("酿酒面板可见", bool(_panel.call("is_open")))
				_check("面板进程模式 ALWAYS", int(_panel.process_mode) == Node.PROCESS_MODE_ALWAYS)
				_check("打开面板时世界停用", not bool(_world.get("_world_active")))
				_capture("brew_select.png")
				_next("select")
		"select":
			if _stage_frame == 1:
				var btn := _find_btn("浊酒")
				if btn != null:
					print("PROBE 浊酒按钮矩形=", btn.get_global_rect())
					_mouse_click(btn)
			if _stage_frame >= 8:
				var active: Dictionary = _gs.active_brew
				_check("选料后在酿浊酒", str(active.get("wine_id", "")) == "zhuojiu")
				_next("ferment")
		"ferment":
			if _stage_frame == 1:
				_click_day()
			if _stage_frame == 4:
				_click_day()
			if _stage_frame == 7:
				_click_distill()
			if _stage_frame >= 12:
				_check("蒸馏后待火候", str(_gs.active_brew.get("stage", "")) == "distilled")
				_next("distilled")
		"distilled":
			if _stage_frame == 1:
				_click_heat()
			if _stage_frame >= 6:
				_capture("brew_heat.png")
				_next("heat")
		"heat":
			if _stage_frame == 1:
				_wine_before = int(_gs.wines.get("zhuojiu", 0))
			if _stage_frame % 4 == 1 and _heat_round < 3:
				_pin_center()
				_click_stop()
				_heat_round += 1
			if _heat_round >= 3 and _stage_frame >= 14:
				_next("result")
		"result":
			if _stage_frame >= 4:
				_check("出酒回到结果页", str(_panel.get("_page")) == "result")
				_check("浊酒入库存 +1", int(_gs.wines.get("zhuojiu", 0)) == _wine_before + 1)
				_check("三段全中记上品 1", int(_gs.wine_premium.get("zhuojiu", 0)) == 1)
				_capture("brew_result.png")
				_save_roundtrip()
				_next("close")
		"close":
			if _stage_frame == 1:
				_key(KEY_ESCAPE, true)
			if _stage_frame == 3:
				_key(KEY_ESCAPE, false)
			if _stage_frame >= 8:
				_check("Esc 回到世界状态", _state() == 1)
				_next("drink_pool")
		# 世界酒池：喝上品浊酒（真实信号触发；回执 premium、效果值 ×1.10）
		"drink_pool":
			if _stage_frame == 1:
				var wp: Vector2 = _world.call("get_wine_station_pos")
				var p: Node = _world.call("get_player")
				p.global_position = wp
			if _stage_frame == 4:
				_main.call("_on_drink_wine_requested", "zhuojiu")
			if _stage_frame >= 9:
				var res: Dictionary = _main.get("_last_drink_result")
				_check("酒池上品优先消耗", int(_gs.wine_premium.get("zhuojiu", 0)) == 0)
				_check("酒池库存扣 1", int(_gs.wines.get("zhuojiu", 0)) == 3)
				_check("酒池回执标记上品", bool(res.get("premium", false)))
				_check("酒池上品效果值 ≈0.275", absf(float(res.get("value", 0.0)) - 0.275) < 1e-6)
				_capture("brew_drink_premium.png")
				_next("drink_slot")
		# 快捷栏：槽 0 浊酒，动作走完结算一坛普通
		"drink_slot":
			if _stage_frame == 1:
				_main.call("try_drink_slot", 0)
			if _stage_frame >= 42:
				var res: Dictionary = _main.get("_last_drink_result")
				_check("快捷栏库存扣 1", int(_gs.wines.get("zhuojiu", 0)) == 2)
				_check("快捷栏回执标记普通", not bool(res.get("premium", false)))
				_check("快捷栏普通效果值 ≈0.25", absf(float(res.get("value", 0.0)) - 0.25) < 1e-6)
				_capture("brew_drink_common.png")
				_dump("probe_end")
				_done = true
				_finish()


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _find_btn(prefix: String) -> Button:
	var body: VBoxContainer = _panel.get("_body")
	if body == null:
		return null
	for b in body.find_children("*", "Button", true, false):
		if str((b as Button).text).begins_with(prefix):
			return b as Button
	return null


func _click_day() -> void:
	var b := _find_btn("歇一日")
	if b != null:
		_mouse_click(b)


func _click_distill() -> void:
	var b := _find_btn("入甑蒸馏")
	if b != null:
		_mouse_click(b)


func _click_heat() -> void:
	var b := _find_btn("看火")
	if b != null:
		_mouse_click(b)


func _pin_center() -> void:
	_panel.set("_cursor", 0.5)


func _click_stop() -> void:
	_pin_center()
	var b := _find_btn("停火")
	if b != null:
		_mouse_click(b)


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	root.push_input(ev)


func _mouse_click(btn: Control) -> void:
	var center: Vector2 = btn.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = center
	motion.global_position = center
	root.push_input(motion)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = center
	down.global_position = center
	root.push_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = center
	up.global_position = center
	root.push_input(up)


## 槽 5 存读档往返：已知配方/材料/上品计数/在酿状态比对；跑完清理槽 5
func _save_roundtrip() -> void:
	if _sm == null:
		_check("SaveManager 就绪", false)
		return
	var snap: Dictionary = _gs.to_dict()
	_check("槽 5 写入", bool(_sm.save(5, snap)))
	var loaded: Dictionary = _sm.load(5)
	_check("槽 5 读取非空", not loaded.is_empty())
	# 走真实还原路径 from_dict（JSON 数值经 coerce 归一），再比对存活字段
	_gs.from_dict(loaded)
	_check("读档已知配方一致", loaded.get("known_recipes", []) == _gs.known_recipes)
	_check("读档材料一致", _coerce_dict(_gs.materials) == _coerce_dict(loaded.get("materials", {})))
	_check("读档上品计数一致", _coerce_dict(_gs.wine_premium) == _coerce_dict(loaded.get("wine_premium", {})))
	_check("读档在酿已清空", (_gs.active_brew as Dictionary).is_empty())
	_sm.clear_slot(5)
	_check("槽 5 已清理", not _sm.has_save(5))


func _coerce_dict(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in d:
		out[str(k)] = int(d[k])
	return out


func _capture(name: String) -> void:
	var img := root.get_texture().get_image()
	var path := SHOT_DIR + "/" + name
	img.save_png(ProjectSettings.globalize_path(path))
	print("SHOT ", path)


func _dump(tag: String) -> void:
	print("STATE[%s] wines=%s premium=%s materials=%s known=%s trial=%s active=%s" % [
		tag, _gs.wines, _gs.wine_premium, _gs.materials,
		_gs.known_recipes, _gs.trial_fails, _gs.active_brew])


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
