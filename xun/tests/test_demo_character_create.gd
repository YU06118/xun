## 《醺》Demo 流程：开局建角页与存档往返回归（headless）
## 覆盖：建角默认值 / 改选取值；姓名/性别/出身/教派随存档往返，读档不丢。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_character_create.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _panel: CanvasLayer = null
var _confirmed: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs := root.get_node_or_null("GameState")
	_check("GameState 已加载", gs != null)
	if gs == null:
		_finish()
		return

	# 1) 建角面板：默认选择可读取，改选后取值跟随。
	var script := load("res://scripts/ui/character_create_panel.gd") as GDScript
	_check("建角面板脚本可加载", script != null)
	if script == null:
		_finish()
		return
	_panel = script.new() as CanvasLayer
	root.add_child(_panel)
	_panel.confirmed.connect(_on_confirmed)
	_panel.open()

	var default_char: Dictionary = _panel.get_character()
	_check("默认教派为剑修", str(default_char.get("sect", "")) == "jianxiu")
	_check("默认性别已设定", str(default_char.get("gender", "")) != "")
	_check("默认出身已设定", str(default_char.get("origin", "")) != "")

	_panel.set_hero_name("阿檐")
	_panel.set_gender("female")
	_panel.set_origin("hunter")
	_panel.set_sect("jianxiu")
	var picked: Dictionary = _panel.get_character()
	_check("改选姓名写入", str(picked.get("name", "")) == "阿檐")
	_check("改选性别写入", str(picked.get("gender", "")) == "female")
	_check("改选出写入", str(picked.get("origin", "")) == "hunter")
	_check("改选教派写入", str(picked.get("sect", "")) == "jianxiu")

	# 2) 写入 GameState 并存档往返：读档后建角字段不丢。
	gs.hero_name = str(picked.get("name", ""))
	gs.hero_gender = str(picked.get("gender", ""))
	gs.hero_origin = str(picked.get("origin", ""))
	gs.sect = str(picked.get("sect", ""))
	var sm := root.get_node_or_null("SaveManager")
	_check("SaveManager 已加载", sm != null)
	if sm != null:
		sm.call("save_game", "slot_1")
		# 清空当前单例字段后从槽位读回，验证往返而非内存残留。
		gs.hero_name = ""
		gs.hero_gender = ""
		gs.hero_origin = ""
		sm.call("load_game", "slot_1")
		_check("姓名读档往返一致", gs.hero_name == "阿檐")
		_check("性别读档往返一致", gs.hero_gender == "female")
		_check("出身读档往返一致", gs.hero_origin == "hunter")
		_check("教派读档往返一致", gs.sect == "jianxiu")
		sm.call("clear_slot", 1)

	# 3) 面板确认信号携带当前选择。
	_panel.confirm()
	await process_frame
	_check("确认信号已触发", not _confirmed.is_empty())
	_check("确认信号携带教派", str(_confirmed.get("sect", "")) == "jianxiu")

	_finish()


func _on_confirmed(dict: Dictionary) -> void:
	_confirmed = dict.duplicate()


func _finish() -> void:
	_print_result()
	quit(1 if _fail > 0 else 0)


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _print_result() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
