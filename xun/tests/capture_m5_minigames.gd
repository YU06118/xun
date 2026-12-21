## M5-S5 副玩法三件套 · 真实窗口实机探针（opengl3，1920×1080）
## 流程：主菜单 → 大世界 → 打开副玩法面板 → 完成一次钓鱼钓起、一次种田收获、一次骰桌开盅结算。
## 出图：docs/qa/screenshots_m5_minigames/（PNG 仅本地，不入 git）。
## llvmpipe 软件渲染，FPS 只作冒烟参考，不代表独显 60FPS。
## 运行：xvfb-run -a -s "-screen 0 1920x1080x24" $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m5_minigames.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_m5_minigames"

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false
var _main: Node
var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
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


func _hub() -> RefCounted:
	var gs := root.get_node_or_null("GameState")
	return gs.minigame_hub if gs != null else null


func _panel() -> CanvasLayer:
	return _main.get_node_or_null("MinigamePanel") as CanvasLayer


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _step() -> void:
	match _stage:
		"boot":
			if _stage_frame >= 30:
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame >= 20:
				var gs := root.get_node_or_null("GameState")
				gs.flags["money"] = 1000
				_check("大世界进入成功", int(_main.get("_state")) == 1)
				_main.call("_on_minigame_requested", "fishing")
				_check("进入副玩法面板", _panel() != null and _panel().is_open())
				_next("fish")
		"fish":
			_step_fish()
		"farm":
			_step_farm()
		"dice":
			_step_dice()
		"end":
			if _stage_frame >= 10:
				_finish()


func _step_fish() -> void:
	var hub := _hub()
	var panel := _panel()
	if hub == null or panel == null:
		_fail += 1
		_next("farm")
		return
	var f = hub.fishing
	if _stage_frame == 1:
		# 探针注入一条弱鱼，保证钓起路径出图（不改 CSV 与模块数值）
		f.set_fish_table([{
			"id": "probe_crucian", "name": "探针鲫鱼", "rarity": "common",
			"struggle_power": 0.4, "stamina": 6, "reel_resist": 1.0,
			"reward_currency": 12, "reward_item": "fish_common", "reward_qty": 1,
			"recipe_drop": "", "weight_min": 0.2, "weight_max": 0.8,
			"habitat": "river", "notes": "",
		}])
		panel._panels["fishing"]._on_cast()
	var st: Dictionary = f.get_state()
	match str(st.get("phase", "")):
		"bite":
			f.hook_fish("")
		"hooked":
			f.set_reeling(not bool(st.get("is_struggling", false)))
			f.tick(0.1)
		"caught":
			hub.grant_fishing_catch(st.get("last_catch", {}))
			_capture("01_fishing_caught")
			_check("钓鱼钓起", str(st.get("last_catch", {}).get("fish_id", "")) != "")
			_next("farm")
			return
		"escaped":
			_check("钓鱼未跑鱼", false)
			_next("farm")
			return
	if _stage_frame > 240:
		_check("钓鱼超时未跑鱼", false)
		_next("farm")


func _step_farm() -> void:
	var hub := _hub()
	var panel := _panel()
	if hub == null or panel == null:
		_fail += 1
		_next("dice")
		return
	var farm = hub.farming
	var fp: Control = panel._panels["farming"]
	if _stage_frame == 1:
		panel._select_tab("farming")
		fp.refresh()
		fp._on_plot_pressed(0)
	elif _stage_frame == 2:
		fp._on_plant()
		fp._on_water()
		_check("探针播种成功", str(farm.get_state().get("plots", [])[0].get("crop_id", "")) != "")
	elif _stage_frame == 4:
		_capture("02_farming_planted")
	elif _stage_frame >= 5:
		var plot0: Dictionary = farm.get_state().get("plots", [])[0]
		if str(plot0.get("crop_id", "")) != "" and not bool(plot0.get("ready", false)):
			fp._on_advance()
		elif bool(plot0.get("ready", false)) and _stage_frame == 6:
			_capture("03_farming_matured")
		elif bool(plot0.get("ready", false)) and _stage_frame == 8:
			fp._on_harvest()
			_check("种田收获成功", str(farm.get_state().get("plots", [])[0].get("crop_id", "")) == "")
		elif _stage_frame == 10:
			_capture("05_farming_harvested")
			_next("dice")
			return
	if _stage_frame > 120:
		_check("种田成熟超时", false)
		_next("dice")


func _step_dice() -> void:
	var hub := _hub()
	var panel := _panel()
	if hub == null or panel == null:
		_fail += 1
		_next("end")
		return
	var d = hub.dice
	var dp: Control = panel._panels["dice"]
	if _stage_frame == 1:
		panel._select_tab("dice")
		dp.refresh()
		var npc_id := str(d.get_npc_table()[0].get("npc_id", ""))
		dp._on_npc_pressed(npc_id)
		dp._on_start()
		_check("骰桌开局", bool(d.get_state().get("active", false)))
	elif _stage_frame == 2:
		# 可控骰子：玩家 1/2/3/4/5，NPC 2/3/4/5/6
		d.set_dice([1, 2, 3, 4, 5], [2, 3, 4, 5, 6])
		dp._qty_picker.select(1)
		dp._face_picker.select(2)
		dp._on_bid()
		d.make_bid(false, 3, 3)
		dp._on_challenge()
		_check("开盅结算 ok", not bool(d.get_state().get("active", false)))
	elif _stage_frame == 5:
		_capture("04_dice_settle")
		_next("end")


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
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	print("PROBE DONE")
	_done = true
	quit(1 if _fail > 0 else 0)
