## 《醺》Demo 流程：主菜单 / 加载 / 建角英文切换缺键回归（headless）
## 覆盖：新增键在 en_US 表有译文（非空且不等于中文回落）；主菜单按钮文本走 t()。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_localization.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0

## 新增键：(key, 中文回落)。en 表必须给出不同译文。
const NEW_KEYS: Array = [
	["menu.start", "新的微醺"],
	["menu.continue", "继续"],
	["menu.quit", "退出"],
	["menu.continue_empty", "继续（暂无存档）"],
	["loading.subtitle", "荒村夜话"],
	["loading.pending", "加载中…"],
	["loading.continue", "按任意键继续"],
	["char.title", "立名入村"],
	["char.name", "姓名"],
	["char.gender", "性别"],
	["char.origin", "出身"],
	["char.sect", "教派"],
	["char.confirm", "踏入村口"],
	["char.gender_male", "男"],
	["char.gender_female", "女"],
	["char.origin_peasant", "农家"],
	["char.origin_hunter", "猎户"],
	["char.origin_merchant", "商贩"],
	["char.origin_scholar", "书生"],
	["char.sect_jianxiu", "剑修"],
	["char.sect_jiuxiu", "酒修"],
	["char.sect_tixiu", "体修"],
	["char.sect_pangmen", "旁门"],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var dt := root.get_node_or_null("DataTables")
	_check("DataTables 已加载", dt != null)
	if dt == null:
		_finish()
		return

	# 1) 切英文：每个新键必须在 en_US 表有译文，且不等于中文回落。
	dt.set_locale("en_US")
	for pair in NEW_KEYS:
		var key := str(pair[0])
		var cn := str(pair[1])
		var en: String = dt.t(key, cn)
		_check("en 译文非空: " + key, en.strip_edges() != "")
		_check("en 译文未回落中文: " + key, en.strip_edges() != cn.strip_edges())

	# 2) 主菜单按钮文本走 t()：英文下按钮文案不是中文硬编码。
	var menu_script := load("res://scripts/ui/main_menu.gd") as GDScript
	_check("主菜单脚本可加载", menu_script != null)
	if menu_script != null:
		var menu := menu_script.new() as CanvasLayer
		root.add_child(menu)
		var start_btn: Button = menu.find_child("StartButton", true, false) as Button
		_check("开始按钮存在", start_btn != null)
		if start_btn != null:
			_check("开始按钮英文生效", "新的微醺" not in start_btn.text)
		var quit_btn: Button = menu.find_child("QuitButton", true, false) as Button
		_check("退出按钮存在", quit_btn != null)
		if quit_btn != null:
			_check("退出按钮英文生效", "退出" != quit_btn.text.strip_edges())
		menu.queue_free()

	# 4) 英文切换不丢状态：locale 只影响译文，不清任务 / 探索 / flag / 封坛位。
	var gs := root.get_node_or_null("GameState")
	var qm := root.get_node_or_null("QuestManager")
	if gs != null and qm != null:
		qm.accept("q1_main")
		gs.mark_explore("area_01", "npc:npc_01_chen")
		gs.set_flag("demo_probe", 42)
		gs.set_sealed("G1")
		_check("英文态：主线任务仍接取", qm.is_active("q1_main"))
		_check("英文态：探索记录保留", gs.explore_visited("area_01").has("npc:npc_01_chen"))
		_check("英文态：flag 保留", int(gs.flags.get("demo_probe", 0)) == 42)
		_check("英文态：封坛位保留", gs.is_sealed("G1"))

	# 3) 切回中文：新键回落中文正确。
	dt.set_locale("zh_CN")
	for pair in NEW_KEYS:
		var key := str(pair[0])
		var cn := str(pair[1])
		var zh: String = dt.t(key, cn)
		_check("zh 译文回落: " + key, zh.strip_edges() == cn.strip_edges())
	if gs != null and qm != null:
		_check("中文态：主线任务仍接取", qm.is_active("q1_main"))
		_check("中文态：探索记录保留", gs.explore_visited("area_01").has("npc:npc_01_chen"))
		_check("中文态：flag 保留", int(gs.flags.get("demo_probe", 0)) == 42)
		_check("中文态：封坛位保留", gs.is_sealed("G1"))

	_finish()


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
