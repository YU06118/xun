## 《醺》第一章审查清单 CH1-12 回归测试（headless）
## 覆盖：① ch01 正文小节解析与节点→卡片映射；② 新档进村 headless 只记已播、不切 State、不阻塞、重复请求不重播；
## ③ 翻夜 n3 / 池酒 n4 / 封坛 n5 触发，chapter_completed 信号到达 main；④ 节点推进与存档往返保留；
## ⑤ playback 开关打开后走完整打开→关闭流程并恢复世界；⑥ 缺正文不崩不播空片；⑦ 序章 prologue 收尾分支不受影响。
## 运行：$G --headless --path <xun> --script res://tests/test_ch1_p1_ch01_story.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _main: Node = null
var _world: Node = null

# State 枚举（main.gd）：MENU=0, WORLD=1, BATTLE=2, DIALOGUE=3, PANEL=4, PAUSE=5, BREW=6, MINIGAME=7, REGION=8, STORY=9
const STATE_WORLD := 1
const STATE_STORY := 9

const CH1_NODES := ["ch01-n1", "ch01-n2", "ch01-n3", "ch01-n4", "ch01-n5"]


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
	# 开局后收雅咪猫，避免猫追人弹层干扰时序
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
		ys.call("_despawn_cat")
	_world = _main.get_node_or_null("World")
	_check("World 节点已构建", _world != null)
	if _world == null:
		_finish()
		return

	await _test_slide_mapping()
	await _test_headless_nonblocking()
	await _test_full_playback_flow()
	await _test_node_progress_and_roundtrip()
	await _test_intro_loading_guard()
	await _test_missing_text()
	await _test_prologue_branch()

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


func _ss() -> Variant:
	return _gs().get("story_system")


func _story() -> Node:
	return _main.get("_story")


func _played() -> Array:
	var v: Variant = _gs().flags.get("ch1_played_nodes", [])
	return v if v is Array else []


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


## 跳过当前演出（序章/章节翻页共用 overlay），等收尾状态回写。
func _skip_current_story() -> void:
	var story := _story()
	if story != null and bool(story.call("is_open")):
		story.call("skip_prologue")
	await _frames(2)


# ————————————————————————————— ① 节点 → 正文小节 / 卡片映射 —————————————————————————————

func _test_slide_mapping() -> void:
	var ss: Variant = _ss()
	var text: String = str(ss.call("chapter_text", "ch01"))
	var sections: Dictionary = _main.call("_parse_markdown_sections", text)
	_check("ch01 解析出题记 + 五个小节", sections.size() == 6)
	var expected_sections := [
		"题记", "一、村口醒来", "二、走访三户", "三、天黑响铃", "四、池底前人酒", "五、千面假人封坛",
	]
	for sec in expected_sections:
		_check("ch01 含小节「%s」" % sec, sections.has(sec))

	var nodes: Array = ss.call("chapter_nodes", "ch01")
	_check("ch01 节点 5 个", nodes.size() == 5)
	for row in nodes:
		var node_id := str(row.get("node_id", ""))
		var title := str(row.get("title", ""))
		var sec_title: String = _main.call("_section_title_for_node", sections, row)
		_check("%s 小节标题对齐节点「%s」" % [node_id, title], sec_title != "" and sec_title.ends_with(title))
		var slides: Array = _main.call("_build_chapter_slides", "ch01", node_id)
		_check("%s 生成非空卡片" % node_id, not slides.is_empty())
		if slides.is_empty():
			continue
		var body: Dictionary = slides[slides.size() - 1]
		_check("%s 正文卡片标题含「%s」" % [node_id, title], str(body.get("title", "")).contains(title))
	# n1 首页为题记卡片
	var n1_slides: Array = _main.call("_build_chapter_slides", "ch01", "ch01-n1")
	_check("n1 首页卡片为题记", n1_slides.size() >= 2 and str(n1_slides[0].get("title", "")) == "题记")
	# 未知节点不臆造内容
	var empty: Array = _main.call("_build_chapter_slides", "ch01", "ch99-nx")
	_check("未知节点返回空卡片数组", empty.is_empty())


# ————————————————————————————— ② headless 不阻塞 / 去重 ———————————————————————————————

func _test_headless_nonblocking() -> void:
	_check("headless 下章节演出默认关闭", not bool(_main.get("story_playback_enabled")))
	_check("开场后状态为世界态", int(_main.get("_state")) == STATE_WORLD)
	_check("开场后世界保持激活", bool(_world.get("_world_active")))
	_check("headless 下演出层未打开", not bool(_story().call("is_open")))
	var played := _played()
	_check("进村节点 n1/n2 已记为已播（headless 只记状态）", played.has("ch01-n1") and played.has("ch01-n2"))
	# 重复请求 n1 不重复播、不重复入队
	_main.call("_request_chapter_node", "ch01", "ch01-n1")
	await _frames(2)
	played = _played()
	_check("重复请求 n1 不重复标记", played.size() == 2)
	_check("重复请求 n1 不入队", (_main.get("_story_queue") as Array).is_empty())
	# 节点推进：n1、n2 播完后 current_node 对齐 n2
	var cur: Dictionary = _ss().call("current_node", "ch01")
	_check("当前节点对齐 n2「走访三户」", str(cur.get("title", "")) == "走访三户")


# ————————————————————————————— ⑤ 完整打开→关闭流程 ———————————————————————————————

func _test_full_playback_flow() -> void:
	# 清空已播标记与队列，从干净状态走一遍完整流程
	_gs().flags["ch1_played_nodes"] = []
	_main.set("_story_queue", [])
	_main.set("_chapter_story_active", false)
	_ss().reset()
	_main.set("story_playback_enabled", true)

	# 进村：n1 → n2
	_main.call("_request_chapter_node", "ch01", "ch01-n1")
	_main.call("_request_chapter_node", "ch01", "ch01-n2")
	await _frames(2)
	_check("n1 演出已打开", bool(_story().call("is_open")))
	_check("演出期间状态为剧情态", int(_main.get("_state")) == STATE_STORY)
	_check("演出期间世界输入暂停", not bool(_world.get("_world_active")))
	_skip_current_story()
	_check("n2 演出接续打开", bool(_story().call("is_open")))
	_skip_current_story()

	# 翻夜铃响 → n3
	_world.emit_signal("chapter_night_bell")
	await _frames(2)
	_check("翻夜触发 n3 已播", _played().has("ch01-n3"))
	_check("n3 演出已打开", bool(_story().call("is_open")))
	_skip_current_story()

	# 首次酒糟池饮酒 → n4
	_main.call("_on_drink_wine_requested", "zhuojiu")
	await _frames(2)
	_check("池酒触发 n4 已播", _played().has("ch01-n4"))
	_check("n4 演出已打开", bool(_story().call("is_open")))
	_skip_current_story()

	# 封坛（重复调用幂等）→ chapter_completed → n5
	_world.call("seal_current_boss")
	_world.call("seal_current_boss")
	_check("ch01 已完成", bool(_ss().is_chapter_completed("ch01")))
	_check("封坛触发 n5 已播", _played().has("ch01-n5"))
	await _frames(2)
	_check("n5 收尾演出已打开", bool(_story().call("is_open")))
	_skip_current_story()

	# 收尾演出结束：恢复世界
	_check("n5 结束后状态回到世界态", int(_main.get("_state")) == STATE_WORLD)
	_check("n5 结束后世界恢复激活", bool(_world.get("_world_active")))
	_check("演出层已关闭", not bool(_story().call("is_open")))
	_check("队列已清空", (_main.get("_story_queue") as Array).is_empty())

	var played := _played()
	_check("五个节点全部已播", played.size() == 5)
	for node_id in CH1_NODES:
		_check("已播集合含 %s" % node_id, played.has(node_id))


# ————————————————————————————— ④ 节点推进 / 存档往返 ———————————————————————————————

func _test_node_progress_and_roundtrip() -> void:
	# 播完五节点后 current_node 对齐末节点 n5，node_pos 落在末位
	var cur: Dictionary = _ss().call("current_node", "ch01")
	_check("当前节点对齐 n5「千面假人封坛」", str(cur.get("title", "")) == "千面假人封坛")
	var pos := int(_ss().node_pos.get("ch01", -1))
	_check("node_pos 落在末位（4）", pos == 4)

	# 存档序列化 / 反序列化往返：已播节点与 node_pos 不丢
	var data: Dictionary = _gs().to_dict()
	_gs().from_dict(data)
	var ss2: Variant = _ss()
	var played: Array = _gs().flags.get("ch1_played_nodes", [])
	_check("读档后已播节点仍为 5 个", played.size() == 5)
	for node_id in CH1_NODES:
		_check("读档后已播集合含 %s" % node_id, played.has(node_id))
	var cur2: Dictionary = ss2.call("current_node", "ch01")
	_check("读档后当前节点仍对齐 n5", str(cur2.get("title", "")) == "千面假人封坛")
	var pos2 := int(ss2.node_pos.get("ch01", -1))
	_check("读档后 node_pos 仍为末位（4）", pos2 == 4)


# ————————————————————————————— ⑧ 真机回归：开场加载页/序章期间不抢播章节节点 —————————————————————————————

func _test_intro_loading_guard() -> void:
	# 真机窗口复现过：加载页还没按任意键，deferred 的 _play_next_story 就把 n1 播在加载页后面；
	# 随后序章 open_prologue 覆盖 n1，n1 丢失且序章结束被章节分支劫持。
	_gs().flags["ch1_played_nodes"] = []
	_main.set("_story_queue", [])
	_main.set("_chapter_story_active", false)
	_ss().reset()
	_main.set("story_playback_enabled", true)
	var lp: Node = _main.get("_loading_page")
	_main.set("_intro_active", true)
	lp.call("open")
	_main.call("_request_chapter_node", "ch01", "ch01-n1")
	_main.call("_request_chapter_node", "ch01", "ch01-n2")
	await _frames(3)
	_check("加载页期间 n1 不抢播", not bool(_story().call("is_open")))
	_check("加载页期间章节演出标记不置位", not bool(_main.get("_chapter_story_active")))
	_check("加载页期间节点留在队列里", (_main.get("_story_queue") as Array).size() == 2)
	lp.call("advance", true)
	await _frames(2)
	_check("加载页结束进入序章播片", bool(_story().call("is_open")) and bool(_story().call("is_prologue")))
	_check("序章期间章节演出标记不置位", not bool(_main.get("_chapter_story_active")))
	_check("序章有多张卡片", int(_story().call("slide_count")) >= 3)
	var pro_slides: int = int(_story().call("slide_count"))
	var next_btn: Button = _story().get("_btn_next")
	var skip_btn: Button = _story().get("_btn_skip")
	_story().call("complete_current_slide")
	_check("序章首页主按钮文案为下一页", next_btn != null and next_btn.text == "下一页")
	_story().set("_prologue_index", pro_slides - 1)
	_story().call("_refresh_prologue")
	_story().call("complete_current_slide")
	_check("序章末页主按钮文案为完成（不与跳过重名）", next_btn.text == "完成" and skip_btn.text == "跳过")
	_story().call("skip_prologue")
	await _frames(2)
	_check("序章结束后 n1 接续开播", bool(_story().call("is_open")) and bool(_main.get("_chapter_story_active")))
	_check("n1 有题记 + 村口醒来两张卡片", int(_story().call("slide_count")) == 2)
	_check("序章收尾后 intro_active 复位", not bool(_main.get("_intro_active")))
	await _skip_current_story()
	_check("n1 结束后 n2 接续开播", bool(_story().call("is_open")) and int(_story().call("slide_count")) == 1)
	await _skip_current_story()
	_check("n2 结束后回到世界态", int(_main.get("_state")) == STATE_WORLD and bool(_world.get("_world_active")))


# ————————————————————————————— ⑥ 缺正文不崩 / 不播空片 —————————————————————————————

func _test_missing_text() -> void:
	var empty: Array = _main.call("_build_chapter_slides", "ch99", "ch99-n1")
	_check("未知章节返回空卡片数组", empty.is_empty())
	var sections: Dictionary = _main.call("_parse_markdown_sections", "（正文缺失）")
	_check("缺正文解析为空小节表", sections.is_empty())
	# 空正文不产出卡片
	var slides: Array = _main.call("_build_chapter_slides", "ch01", "ch01-n9")
	_check("节点缺失时返回空卡片数组", slides.is_empty())


# ————————————————————————————— ⑦ 序章 prologue 分支不受影响 —————————————————————————————

func _test_prologue_branch() -> void:
	var story := _story()
	story.call("open_prologue", [{"title": "序章", "text": "测试序章翻页"}])
	_check("prologue 模式标记为真", bool(story.call("is_prologue")))
	# 走 story_closed 收尾：应进序章收尾分支（_finish_intro），不被章节分支劫持
	_main.call("_on_story_closed")
	_check("章节演出标记已复位", not bool(_main.get("_chapter_story_active")))
	_check("prologue 模式已关闭", not bool(story.call("is_prologue")))
	_check("收尾后状态回到世界态", int(_main.get("_state")) == STATE_WORLD)
	_check("收尾后世界恢复激活", bool(_world.get("_world_active")))


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
