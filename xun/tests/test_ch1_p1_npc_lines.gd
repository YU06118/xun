## 《醺》第一章 CH1-10 回归测试（headless）
## 覆盖：NPC 状态台词（未接取 / 进行中精确步 / 通配步 / 已完成）按任务状态选择；
## 进行中 / 已完成再次对话不重复接取、不重置步序；无任务 NPC 回落原台词；
## npc_state_lines 表行数与空段校验；走访 / 探索计数不被改动。
## 运行：$G --headless --path <xun> --script res://tests/test_ch1_p1_npc_lines.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null
var _player: Node = null
var _last_speaker: String = ""
var _last_lines: Array = []

const CHEN_UNSTARTED: Array = ["江余？你醒了就好。", "我那孙子昨天去晒谷场玩，到现在还没回来；村里老人都记不住事，我只记得要托你找他。", "村口、祠堂和枯井边都问问；记着，天黑了就别在屋外头待着。"]
const CHEN_ACTIVE_1: Array = ["三户人家都问过了？仔细听，他们说的话凑到一处才算数。", "日头偏西就早点回屋，别在田埂上多逗留。"]
const CHEN_ACTIVE_2: Array = ["听见铃声就别出声，屋里躲好。", "等第二个月亮起来，往高处去，别站在平地等。"]
const CHEN_ACTIVE_3: Array = ["第二个月亮升起来了，往祠堂旁的高台上去。", "月光慢下来之前，别回头看村里的路。"]
const CHEN_ACTIVE_WILD: Array = ["村子里的事一桩接一桩，你跟着脚步走就是。", "天黑前务必找屋檐待着。"]
const CHEN_COMPLETED: Array = ["天亮了就好，今天的日头实在。", "你赶路吧，村里的事别多问。"]

const ASHOU_UNSTARTED: Array = ["嘘——别出声，假人听见了会来找你。", "来玩捉迷藏吗？你数到十，我先躲。", "我藏过三次的地方：晒谷场、祠堂后面，还有村东枯井边。"]
const ASHOU_ACTIVE_1: Array = ["你数到十了没有？", "别偷看，我藏到晒谷场那边去了。"]
const ASHOU_ACTIVE_WILD: Array = ["再来一回，数完了再找我。", "田埂上站着的不一定是人，留神看脚底下的影子。"]
const ASHOU_COMPLETED: Array = ["这回我藏累了，不玩了。", "你走路留神，田埂上站着的不一定是人。"]

const BAIWU_UNSTARTED: Array = ["外乡人？这村子不对劲。", "我在找一坛没被酒糟泡过的酒，你要是见着，告诉我一声。", "送你一句：酒糟池边那块木牌，别只当它是吓小孩的。"]
const BAIWU_ACTIVE_1: Array = ["池边的酒都泡过酒糟，闻着就发苦。", "你多留意墙根和井边，没被糟过的酒不会留在明面上。"]
const BAIWU_ACTIVE_WILD: Array = ["找酒的事有眉目了就回来言语一声。", "别喝池子里的东西，那是留给走不了的人的。"]
const BAIWU_COMPLETED: Array = ["酒的事了结了，多谢。", "能从这村子走出去的，都不是头一回上路的人。"]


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
	# _on_start_requested 会 reset 新档 flag 触发必遇猫，须在开局后收猫并恢复 world_active，避免帧时序偶发遮挡 F 交互
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
		ys.call("_despawn_cat")
	_world = _main.get_node_or_null("World")
	if _world != null:
		_world.call("set_world_active", true)
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return
	_player = _world.get_player()
	_world.connect("dialogue_requested", Callable(self, "_on_dialogue"))

	await _test_table_rows()
	await _test_state_resolution()
	await _test_interact_dedup_fallback()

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


func _gs() -> Node:
	return root.get_node("GameState")


func _qm() -> Node:
	return root.get_node("QuestManager")


func _on_dialogue(speaker: String, lines: Array) -> void:
	_last_speaker = speaker
	_last_lines = lines.duplicate()


func _find_npc_item(npc_id: String) -> Dictionary:
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == "npc" and str(item["npc"].get("npc_id", "")) == npc_id:
			return item
	return {}


func _npc(npc_id: String) -> Dictionary:
	return _find_npc_item(npc_id)["npc"]


func _lines_eq(resolved: Variant, expected: Variant) -> bool:
	var lines: Array = resolved.get("lines", []) if resolved is Dictionary else (resolved as Array)
	var exp: Array = expected.get("lines", []) if expected is Dictionary else (expected as Array)
	if lines.size() != exp.size():
		return false
	for i in range(lines.size()):
		if str(lines[i]) != str(exp[i]):
			return false
	return true


func _complete_quest(quest_id: String, step_count: int) -> void:
	for s in range(step_count):
		var res: Dictionary = _qm().complete_step(quest_id, int(_qm().get_step(quest_id)))
		if not bool(res.get("ok", false)):
			break


func _interact(item: Dictionary) -> void:
	_player.global_position = (item["pos"] as Vector2) + Vector2(10.0, 10.0)
	_world.call("interact")
	await _close_dialogue()


func _close_dialogue() -> void:
	var d: Node = _main.get("_dialogue")
	if d != null and d.has_method("hide_box"):
		d.call("hide_box")
	if _main.has_method("_on_dialogue_finished"):
		_main.call("_on_dialogue_finished")
	await process_frame
	await process_frame
	_world.call("set_world_active", true)


# ————————————————————————————— 表结构校验 —————————————————————————————

func _test_table_rows() -> void:
	var dt := root.get_node_or_null("DataTables")
	_check("DataTables autoload 存在", dt != null)
	if dt == null:
		return
	var rows: Array = dt.get_table("npc_state_lines")
	_check("npc_state_lines 表 ≥13 行（实得 %d）" % rows.size(), rows.size() >= 13)
	var rows_ok := true
	for row in rows:
		var nid := str(row.get("npc_id", "")).strip_edges()
		var qid := str(row.get("quest_id", "")).strip_edges()
		var state := str(row.get("state", "")).strip_edges()
		var speaker := str(row.get("speaker", "")).strip_edges()
		var raw := str(row.get("lines", ""))
		if nid == "" or qid == "" or state == "" or speaker == "":
			rows_ok = false
			break
		var parts := raw.split("|", false)
		var has_empty := parts.is_empty()
		for p in parts:
			if str(p).strip_edges() == "":
				has_empty = true
		if has_empty:
			rows_ok = false
			break
	_check("npc_state_lines 每行 speaker/台词非空且无空段", rows_ok)


# ————————————————————————————— 状态台词矩阵 —————————————————————————————

func _test_state_resolution() -> void:
	var qm := _qm()

	# 陈老栓 q1_main：未接取 → 接取（第 0 步无精确行，回落通配）→ 第 1 步 → 第 2 步 → 第 3 步 → 完成
	var chen := _npc("npc_01_chen")
	qm.reset()
	var r_un: Dictionary = _world.call("_resolve_npc_lines", chen)
	_check("陈老栓 未接取→unstarted 台词", _lines_eq(r_un, CHEN_UNSTARTED) and str(r_un.get("speaker", "")) == "陈老栓")
	qm.start_quest("q1_main")
	var r_wild: Dictionary = _world.call("_resolve_npc_lines", chen)
	_check("陈老栓 第 0 步无精确行→active 通配台词", _lines_eq(r_wild, CHEN_ACTIVE_WILD))
	qm.complete_step("q1_main", 0)
	var r_a1: Dictionary = _world.call("_resolve_npc_lines", chen)
	_check("陈老栓 进行中第 1 步→精确台词", _lines_eq(r_a1, CHEN_ACTIVE_1))
	qm.complete_step("q1_main", 1)
	var r_a2: Dictionary = _world.call("_resolve_npc_lines", chen)
	_check("陈老栓 进行中第 2 步→精确台词", _lines_eq(r_a2, CHEN_ACTIVE_2))
	qm.complete_step("q1_main", 2)
	var r_a3: Dictionary = _world.call("_resolve_npc_lines", chen)
	_check("陈老栓 进行中第 3 步→精确台词", _lines_eq(r_a3, CHEN_ACTIVE_3))
	_complete_quest("q1_main", 4)
	var r_co: Dictionary = _world.call("_resolve_npc_lines", chen)
	_check("陈老栓 已完成→completed 台词", _lines_eq(r_co, CHEN_COMPLETED))
	_check("陈老栓 三态台词互不相同", not _lines_eq(r_un, r_a1) and not _lines_eq(r_a1, r_co) and not _lines_eq(r_un, r_co))

	# 阿寿 q2_side：未接取 → 接取（通配）→ 第 1 步精确 → 完成
	var ashou := _npc("npc_01_ashou")
	qm.reset()
	var a_un: Dictionary = _world.call("_resolve_npc_lines", ashou)
	_check("阿寿 未接取→unstarted 台词", _lines_eq(a_un, ASHOU_UNSTARTED))
	qm.start_quest("q2_side")
	var a_wild: Dictionary = _world.call("_resolve_npc_lines", ashou)
	_check("阿寿 第 0 步无精确行→active 通配台词", _lines_eq(a_wild, ASHOU_ACTIVE_WILD))
	qm.complete_step("q2_side", 0)
	var a_a1: Dictionary = _world.call("_resolve_npc_lines", ashou)
	_check("阿寿 进行中第 1 步→精确台词", _lines_eq(a_a1, ASHOU_ACTIVE_1))
	_complete_quest("q2_side", 4)
	var a_co: Dictionary = _world.call("_resolve_npc_lines", ashou)
	_check("阿寿 已完成→completed 台词", _lines_eq(a_co, ASHOU_COMPLETED))
	_check("阿寿 三态台词互不相同", not _lines_eq(a_un, a_a1) and not _lines_eq(a_a1, a_co) and not _lines_eq(a_un, a_co))

	# 白五 q3_side：未接取 → 接取（通配）→ 第 1 步精确 → 完成
	var baiwu := _npc("npc_01_baiwu")
	qm.reset()
	var b_un: Dictionary = _world.call("_resolve_npc_lines", baiwu)
	_check("白五 未接取→unstarted 台词", _lines_eq(b_un, BAIWU_UNSTARTED))
	qm.start_quest("q3_side")
	var b_wild: Dictionary = _world.call("_resolve_npc_lines", baiwu)
	_check("白五 第 0 步无精确行→active 通配台词", _lines_eq(b_wild, BAIWU_ACTIVE_WILD))
	qm.complete_step("q3_side", 0)
	var b_a1: Dictionary = _world.call("_resolve_npc_lines", baiwu)
	_check("白五 进行中第 1 步→精确台词", _lines_eq(b_a1, BAIWU_ACTIVE_1))
	_complete_quest("q3_side", 3)
	var b_co: Dictionary = _world.call("_resolve_npc_lines", baiwu)
	_check("白五 已完成→completed 台词", _lines_eq(b_co, BAIWU_COMPLETED))
	_check("白五 三态台词互不相同", not _lines_eq(b_un, b_a1) and not _lines_eq(b_a1, b_co) and not _lines_eq(b_un, b_co))


# ————————————————————————————— 真实交互：去重 / 回落 / 计数 —————————————————————————————

func _test_interact_dedup_fallback() -> void:
	var qm := _qm()
	var gs := _gs()
	qm.reset()
	qm.start_quest("q1_main")

	# 陈老栓：走访按 npc_id 去重，凑够三户才推进；首户 step 仍为 0；重复对话不重复计数
	var chen_item := _find_npc_item("npc_01_chen")
	_check("找到陈老栓交互点", not chen_item.is_empty())
	await _interact(chen_item)
	_check("首户走访后 q1_main 停在第 0 步", int(qm.get_step("q1_main")) == 0)
	_check("陈老栓记入走访 flags", (gs.flags.get("q1_visited_npcs", []) as Array).has("npc_01_chen"))
	_check("记 npc:npc_01_chen 探索点", gs.explore_visited("area_01").has("npc:npc_01_chen"))
	var visit_count := (gs.flags.get("q1_visited_npcs", []) as Array).size()
	await _interact(chen_item)
	_check("重复对话陈老栓走访计数不增加", (gs.flags.get("q1_visited_npcs", []) as Array).size() == visit_count)
	_check("重复对话陈老栓步序不重置", int(qm.get_step("q1_main")) == 0)

	# 再走访老周、青阳子两户凑够三户，q1_main 才推进到第 1 步。
	var zhou_item := _find_npc_item("npc_01_laozhou")
	await _interact(zhou_item)
	var qy_item := _find_npc_item("npc_01_qingyang")
	await _interact(qy_item)
	_check("走访三户后 q1_main 推进到第 1 步", int(qm.get_step("q1_main")) == 1)

	# 阿寿：首次交互接取 q2_side；重复交互不重置；完成后再交互保持完成态、不重复接取
	var ashou_item := _find_npc_item("npc_01_ashou")
	_check("找到阿寿交互点", not ashou_item.is_empty())
	await _interact(ashou_item)
	_check("首次交互后 q2_side 已接取并进行中", qm.is_active("q2_side"))
	var step_after_first := int(qm.get_step("q2_side"))
	await _interact(ashou_item)
	_check("重复交互不重置 q2_side 步序", int(qm.get_step("q2_side")) >= step_after_first)
	_check("重复交互后仍为进行中", qm.is_active("q2_side"))
	_complete_quest("q2_side", 4)
	_last_lines.clear()
	await _interact(ashou_item)
	_check("q2_side 完成后仍为完成态", qm.is_completed("q2_side"))
	_check("完成后再交互不重复接取", qm.start_quest("q2_side") == false)
	_check("完成后交互台词为 completed 态", _lines_eq(_last_lines, ASHOU_COMPLETED))

	# 白五：首次接取；完成后再交互保持完成态
	var baiwu_item := _find_npc_item("npc_01_baiwu")
	_check("找到白五交互点", not baiwu_item.is_empty())
	await _interact(baiwu_item)
	_check("首次交互后 q3_side 已接取并进行中", qm.is_active("q3_side"))
	_complete_quest("q3_side", 3)
	_last_lines.clear()
	await _interact(baiwu_item)
	_check("q3_side 完成后仍为完成态", qm.is_completed("q3_side"))
	_check("完成后再交互不重复接取", qm.start_quest("q3_side") == false)
	_check("完成后交互台词为 completed 态", _lines_eq(_last_lines, BAIWU_COMPLETED))

	# 无任务 NPC 回落原台词（dialogues.csv 原文）
	qm.reset()
	var zhou_fallback := _find_npc_item("npc_01_laozhou")
	_last_lines.clear()
	await _interact(zhou_fallback)
	_check("老周无任务回落原台词且非空", not _last_lines.is_empty())
	_check("老周回落台词为 dialogues.csv 原文", str(_last_lines[0]).contains("货郎老周"))


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
