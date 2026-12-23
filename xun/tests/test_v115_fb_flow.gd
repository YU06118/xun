## v1.15 反馈主线流程基线测试（headless）
## 覆盖 FB-009 开场加载页/序章播片；FB-022 对话结束后醉意面板恢复；FB-023 胜利结算文案；
## FB-029 喝酒浮层文案/位置与翻滚打断（白喝不扣量）；FB-031 talk_npc 推进主线任务。
## 运行：$G --headless --path <xun> --script res://tests/test_v115_fb_flow.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _main: Node
var _qm: Node
var _gs: Node
var _stage: int = 0
var _frames: int = 0
var _stage_frame: int = 0
var _wines_before: int = 0
var _wasted_before: int = 0


func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_qm = root.get_node_or_null("QuestManager")
	_gs = root.get_node_or_null("GameState")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_frames += 1
	match _stage:
		0:
			if _frames >= 10:
				_main.call("_on_start_requested")
				_stage = 1
		1:
			if _frames >= 4:
				# 新口径：主线在酒糟池记名写档后才接；测试显式记名并接 q1，聚焦流程推进。
				_gs.set_flag("hero_registered", true)
				_qm.accept("q1_main")
				_check_start_world()
				_stage = 2
		2:
			_main.call("_on_dialogue_requested", "陈老栓", ["测试对话"])
			_check_dialogue_open()
			_stage = 3
		3:
			if _frames >= 2:
				_main.call("_on_dialogue_finished")
				_stage_frame = _frames
				_stage = 4
		4:
			if _frames >= _stage_frame + 5:
				_check_dialogue_resumed()
				_check_quest_flow()
				_stage = 5
		5:
			_check_drink_flow()
			_stage = 6
		6:
			_check_victory_text()
			_check_prologue()
			_check_loading_page()
			_finish()
	return false


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	_done = true
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


# ——————————————————————————————— 各检查项 ———————————————————————————————

func _check_start_world() -> void:
	var state: int = int(_main.get("_state"))
	_check("FB-022 开场进入世界态", state == 1)
	var hud: Node = _main.get("_hud")
	_check("FB-022 开场醉意面板可见", hud != null and bool(hud.call("is_intox_visible")))
	_check("FB-031 主线 q1_main 已接取", _qm.is_active("q1_main"))


func _check_dialogue_open() -> void:
	var state: int = int(_main.get("_state"))
	_check("FB-022 对话进入对话态", state == 3)
	var hud: Node = _main.get("_hud")
	_check("FB-022 对话期间醉意面板隐藏", hud != null and not bool(hud.call("is_intox_visible")))


func _check_dialogue_resumed() -> void:
	var state: int = int(_main.get("_state"))
	_check("FB-022 对话结束回到世界态", state == 1)
	var hud: Node = _main.get("_hud")
	_check("FB-022 对话结束后醉意面板恢复可见", hud != null and bool(hud.call("is_intox_visible")))


func _check_quest_flow() -> void:
	# 严格契约：step0 需三个不同 npc_id 才完成；同一 npc 重复与未满三户均不推进
	_qm.report_event("talk_npc", 1, "npc_01_chen")
	_qm.report_event("talk_npc", 1, "npc_01_chen")
	_check("FB-031 重复同一 npc_id 不重复计数", _qm._quests["q1_main"].get("visited", []).size() == 1)
	_qm.report_event("talk_npc", 1, "npc_01_laozhou")
	_check("FB-031 两户仍在 step0", _qm.get_step("q1_main") == 0)
	_qm.report_event("talk_npc", 1, "npc_01_qingyang")
	_check("FB-031 三户凑齐推进到第 1 步", _qm.get_step("q1_main") == 1)
	# 错误事件不跳步
	_qm.report_event("enemy_killed")
	_check("FB-031 错误事件不跳步", _qm.get_step("q1_main") == 1)


func _check_drink_flow() -> void:
	var hud: Node = _main.get("_hud")
	_wines_before = int(_gs.wines.get("zhuojiu", 0))
	_wasted_before = int(_gs.flags.get("wasted_drinks", 0))
	_main.call("try_drink_slot", 0)
	_check("FB-029 饮酒动作已开始", bool(_main.get("_drink_active")))

	var panel: Node = hud.get_node_or_null("HudRoot/DrinkActionPanel")
	_check("FB-029 饮酒浮层存在", panel != null)
	if panel != null:
		_check("FB-029 饮酒浮层可见", panel.visible)
		# 顶部窄条，不再居中遮挡画面
		_check("FB-029 浮层位于顶部非居中", float(panel.anchor_top) < 0.5)
		var vbox: Node = panel.get_child(0)
		var label: Node = vbox.get_child(0)
		_check("FB-029 浮层文案只留酒名", str(label.text) == "浊酒")

	_main.call("_interrupt_drink_by_dodge")
	_check("FB-029 打断后饮酒动作结束", not bool(_main.get("_drink_active")))
	_check("FB-029 打断不扣酒量", int(_gs.wines.get("zhuojiu", 0)) == _wines_before)
	_check("FB-029 打断记一次白喝", int(_gs.flags.get("wasted_drinks", 0)) == _wasted_before + 1)


func _check_victory_text() -> void:
	var t1: String = str(_main.call("_victory_settlement_text", {"exp": 450, "money": 0, "drop_item": "dao_sui"}))
	_check("FB-023 结算提示列出经验", t1.contains("经验 +450"))
	_check("FB-023 结算提示列出掉落", t1.contains("稻草碎"))
	_check("FB-023 钱为 0 不列浮生钱", not t1.contains("浮生钱"))

	var t2: String = str(_main.call("_victory_settlement_text", {"exp": 0, "money": 0}))
	_check("FB-023 全 0 仍有胜利提示", t2 == "战斗胜利")

	var t3: String = str(_main.call("_victory_settlement_text", {"exp": 10, "money": 20}))
	_check("FB-023 有钱时列出浮生钱", t3.contains("浮生钱 +20"))


func _check_prologue() -> void:
	var slides: Array = _main.call("_build_prologue_slides")
	_check("FB-009 序章切出 3 页", slides.size() == 3)
	if slides.is_empty():
		return
	var story: Node = _main.get("_story")
	story.call("open_prologue", slides)
	_check("FB-009 进入序章播片模式", bool(story.call("is_prologue")))
	_check("FB-009 序章页数为 3", int(story.call("slide_count")) == 3)
	_check("FB-009 首页索引为 0", int(story.call("current_slide_index")) == 0)
	# 打字机口径：先补全当前页打字，再翻页（打字中第一次推进只补全不跳页）。
	story.call("complete_current_slide")
	story.call("next_slide")
	_check("FB-009 下一页索引为 1", int(story.call("current_slide_index")) == 1)
	story.call("prev_slide")
	_check("FB-009 上一页回到 0", int(story.call("current_slide_index")) == 0)
	story.call("skip_prologue")
	_check("FB-009 跳过退出播片", not bool(story.call("is_prologue")))
	_check("FB-009 播片关闭后不再可见", not bool(story.call("is_open")))


func _check_loading_page() -> void:
	var lp: Node = _main.get("_loading_page")
	_check("FB-009 加载页节点存在", lp != null)
	if lp == null:
		return
	lp.call("open")
	_check("FB-009 加载页打开", bool(lp.call("is_open")))
	lp.call("advance", true)
	_check("FB-009 加载页推进后关闭", not bool(lp.call("is_open")))
