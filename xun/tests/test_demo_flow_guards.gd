## 《醺》Demo 流程守卫回归（headless，实例化 main.tscn）
## 覆盖：① 回标题清剧情队列与活动标志，避免残留演出叠到下次开局；
## ② 章节叠片 state 守卫：战斗/对话等非世界态请求节点，留队列不抢播；
## ③ 首提示（首战/首面板/首饮酒）在读档（继续游戏 / 暂停读档）后复位。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_flow_guards.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null

# State 枚举（main.gd）：MENU=0, WORLD=1, BATTLE=2, DIALOGUE=3, PANEL=4, PAUSE=5, BREW=6, MINIGAME=7, REGION=8, STORY=9
const STATE_MENU := 0
const STATE_WORLD := 1
const STATE_BATTLE := 2
const STATE_PAUSE := 5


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
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
		ys.call("_despawn_cat")
	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return

	await _test_exit_to_title_clears_queue()
	await _test_story_state_guard()
	await _test_first_hints_reset_on_continue()
	await _test_first_hints_reset_on_load()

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


func _queue() -> Array:
	return _main.get("_story_queue") as Array


func _story() -> Node:
	return _main.get("_story")


# ————————————————————————————— ① 回标题清队列 / 活动标志 —————————————————————————————

func _test_exit_to_title_clears_queue() -> void:
	_main.set("_story_queue", [{"chapter_id": "ch01", "node_id": "ch01-n1"}])
	_main.set("_chapter_story_active", true)
	_main.set("_intro_active", true)
	_main.call("_enter_menu")
	await _frames(2)
	_check("回标题后剧情队列已清空", _queue().is_empty())
	_check("回标题后章节演出标志已复位", not bool(_main.get("_chapter_story_active")))
	_check("回标题后序章活动标志已复位", not bool(_main.get("_intro_active")))
	_check("回标题后状态回到菜单", int(_main.get("_state")) == STATE_MENU)


# ————————————————————————————— ② 章节叠片 state 守卫 —————————————————————————————

func _test_story_state_guard() -> void:
	# 先回到世界态，清掉已播标记与进度，准备一段待播节点
	root.get_node("GameState").flags["ch1_played_nodes"] = []
	var ss: Variant = root.get_node("GameState").get("story_system")
	if ss != null:
		ss.reset()
	_main.call("_enter_world", false)
	await _frames(2)
	_main.set("story_playback_enabled", true)
	_main.set("_chapter_story_active", false)
	_main.set("_story_queue", [])
	# 人为先切到战斗态（非世界态），再请求节点：deferred 开播应被守卫拦截，条目留队。
	_main.set("_state", STATE_BATTLE)
	_world.call("set_world_active", false)
	_main.call("_request_chapter_node", "ch01", "ch01-n1")
	await _frames(2)
	_check("战斗态不抢播章节演出", not bool(_main.get("_chapter_story_active")))
	_check("战斗态不打开演出层", not bool(_story().call("is_open")))
	_check("战斗态节点留在队列等待", _queue().size() == 1)
	# 回到世界态后，队列可被正常消化
	_main.set("_state", STATE_WORLD)
	_world.call("set_world_active", true)
	_main.call("_play_next_story")
	await _frames(2)
	_check("回世界态后章节演出正常打开", bool(_story().call("is_open")))
	# 跳过本段收尾，避免污染后续用例
	if bool(_story().call("is_open")):
		_story().call("skip_prologue")
	await _frames(2)


# ————————————————————————————— ③ 首提示：继续游戏读档复位 —————————————————————————————

func _test_first_hints_reset_on_continue() -> void:
	# 开局进世界后，把首提示标志当作"已展示"置位
	_main.set("_state", STATE_WORLD)
	_main.set("_first_battle_shown", true)
	_main.set("_first_panel_shown", true)
	_main.set("_first_wine_shown", true)
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("save_game", "auto")
	_main.call("_enter_menu")
	await _frames(2)
	_main.call("_on_continue_requested")
	await _frames(2)
	_check("继续游戏读档后首战提示复位", not bool(_main.get("_first_battle_shown")))
	_check("继续游戏读档后首面板提示复位", not bool(_main.get("_first_panel_shown")))
	_check("继续游戏读档后首饮酒提示复位", not bool(_main.get("_first_wine_shown")))


# ————————————————————————————— ③ 首提示：暂停菜单读档复位 —————————————————————————————

func _test_first_hints_reset_on_load() -> void:
	_main.set("_state", STATE_PAUSE)
	_main.set("_first_battle_shown", true)
	_main.set("_first_panel_shown", true)
	_main.set("_first_wine_shown", true)
	var sm := root.get_node_or_null("SaveManager")
	if sm != null:
		sm.call("save_game", "auto")
	_main.call("_on_loaded", "auto")
	await _frames(2)
	_check("暂停读档后首战提示复位", not bool(_main.get("_first_battle_shown")))
	_check("暂停读档后首面板提示复位", not bool(_main.get("_first_panel_shown")))
	_check("暂停读档后首饮酒提示复位", not bool(_main.get("_first_wine_shown")))


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
