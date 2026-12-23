## 《醺》Demo 流程：酒糟池记名选角与绑定顺序回归（headless）
## 方案 A 口径：选角在世界内酒糟池记名交互；写档后才绑定菸劇、开一次系统面板、接 q1_main；
## 选角前菸劇不开口、不接主线；已记名存档读档直接接主线。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_name_register.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null

# State 枚举（main.gd）：MENU=0, WORLD=1, BATTLE=2, DIALOGUE=3, PANEL=4, PAUSE=5
const STATE_WORLD := 1
const STATE_PANEL := 4


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_check("main.tscn 可加载", false)
		_finish()
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(0.6).timeout
	_main.call("_on_start_requested")
	await create_timer(0.6).timeout
	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return

	await _test_pre_register_state()
	await _test_register_then_bind()
	await _test_fresh_reset_unregisters()

	_main.queue_free()
	await process_frame
	await process_frame
	_finish()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _qm() -> Node:
	return root.get_node_or_null("QuestManager")


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _has_name_register() -> bool:
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == "name_register":
			return true
	return false


# ————————————————————————————— ① 记名前：不接主线、不绑定，酒糟池有记名点 —————————————————————————————

func _test_pre_register_state() -> void:
	var qm := _qm()
	_check("记名前 q1_main 未接取", qm != null and not qm.is_active("q1_main") and not qm.is_completed("q1_main"))
	_check("酒糟池存在记名交互点", _has_name_register())
	_check("开场后状态为世界态", int(_main.get("_state")) == STATE_WORLD)
	var gs := _gs()
	_check("记名标志未置位", gs != null and not bool(gs.flags.get("hero_registered", false)))


# ————————————————————————————— ② 记名确认：写档 → 绑定 → 开一次面板 → 接主线 —————————————————————————————

func _test_register_then_bind() -> void:
	# 世界酒糟池交互触发记名（等价 emit register_name_requested）
	_main.call("_on_register_name_requested")
	await _frames(2)
	var panel: Node = _main.get("_character_create")
	_check("记名面板已打开", panel != null and bool(panel.call("is_open")))
	panel.set_hero_name("阿檐")
	panel.set_gender("female")
	panel.set_origin("hunter")
	panel.confirm()
	await _frames(3)

	var gs := _gs()
	_check("姓名已写档", gs != null and gs.hero_name == "阿檐")
	_check("性别已写档", gs != null and gs.hero_gender == "female")
	_check("记名标志已置位", gs != null and bool(gs.flags.get("hero_registered", false)))

	var qm := _qm()
	_check("记名后 q1_main 已接取", qm != null and qm.is_active("q1_main"))

	# 绑定后自动开一次系统面板（Tab 可关）
	var sys_panel: Node = _main.get("_panel")
	_check("系统面板已自动打开一次", sys_panel != null and int(_main.get("_state")) == STATE_PANEL)

	# 记名后面板关闭，回到世界
	_main.call("_close_panel")
	await _frames(2)
	_check("面板关闭后回到世界态", int(_main.get("_state")) == STATE_WORLD)
	_check("记名交互点已消失", not _has_name_register())


# ————————————————————————————— ③ 回标题重开：新档复位为未记名 —————————————————————————————

func _test_fresh_reset_unregisters() -> void:
	_main.call("_enter_menu")
	await _frames(2)
	_main.call("_on_start_requested")
	await create_timer(0.6).timeout
	var gs := _gs()
	_check("新档复位为未记名", gs != null and not bool(gs.flags.get("hero_registered", false)))
	var qm := _qm()
	_check("新档未自动接 q1_main", qm != null and not qm.is_active("q1_main"))


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
