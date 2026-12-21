## M6 剧情与分镜测试（headless，依赖 autoload：DataTables / GameState / StorySystem）
## 断言：九卷章节数据与正文、44 分镜、四结局条件判定、触发去重、flags 存档往返与旧档容错、
## 节点顺序/推进/完结、解锁条件、结局文本非空、剧情层 UI 载入不报错、缺文件安全兜底。
## 运行：$G --headless --path <xun> --script res://tests/test_m6_story.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _story: Node
var _dt: Node


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_story = root.get_node_or_null("StorySystem")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _run() -> void:
	_check("StorySystem 已就绪", _story != null)
	_check("DataTables 已就绪", _dt != null)
	if _story == null:
		return
	_story.reset()

	# ---- 章节数据：9 条，正文文件存在非空 ----
	var chapters: Array = _story.chapters()
	_check("章节共 9 条", chapters.size() == 9)
	var expected_ids := ["chapter_00", "chapter_01", "chapter_02", "chapter_03", "chapter_04",
		"chapter_05", "chapter_06", "chapter_07", "chapter_08"]
	var actual_ids: Array = []
	for row in chapters:
		actual_ids.append(str(row.get("chapter_id", "")))
	_check("章节编号顺序正确", actual_ids == expected_ids)
	var body_ok := true
	for row in chapters:
		var rel := str(row.get("volume_file", ""))
		if rel == "" or not FileAccess.file_exists("res://data/story/" + rel):
			body_ok = false
			continue
		var fa := FileAccess.open("res://data/story/" + rel, FileAccess.READ)
		if fa == null or fa.get_as_text().strip_edges() == "":
			body_ok = false
		if fa != null:
			fa.close()
	_check("九卷正文文件存在且非空", body_ok)
	# 序章直接解锁，卷 01 未完成序章前锁定
	_check("序章默认解锁", _story.is_unlocked("chapter_00"))
	_check("卷 01 初始锁定", not _story.is_unlocked("chapter_01"))

	# ---- 节点：顺序、推进、完结、解锁 ----
	var nodes: Array = _story.nodes("chapter_01")
	_check("卷 01 共 9 个节点", nodes.size() == 9)
	var order_ok := true
	for i in range(nodes.size()):
		if int(nodes[i].get("order", 0)) != i + 1:
			order_ok = false
	_check("节点 order 递增", order_ok)
	var adv: Dictionary = _story.advance_node("chapter_01")
	_check("首次推进节点成功", bool(adv.get("ok", false)))
	_check("推进后未完结", not bool(adv.get("done", false)))
	for i in range(nodes.size() - 1):
		_story.advance_node("chapter_01")
	_check("卷 01 推进到末节点后完结", _story.is_completed("chapter_01"))
	_check("完成卷 01 后卷 02 解锁", _story.is_unlocked("chapter_02"))

	# ---- 分镜：44 张，编号唯一，覆盖八卷与四结局 ----
	var shots: Array = _story.storyboards()
	_check("分镜共 44 张", shots.size() == 44)
	var shot_ids: Dictionary = {}
	var dup := false
	for row in shots:
		var sid := str(row.get("shot_id", ""))
		if shot_ids.has(sid):
			dup = true
		shot_ids[sid] = true
	_check("分镜编号无重复", not dup)
	for prefix in ["S1-", "S2-", "S3-", "S4-", "S5-", "S6-", "S7-", "S8-", "E1-", "E2-", "E3-", "E4-"]:
		var has := false
		for sid in shot_ids:
			if str(sid).begins_with(prefix):
				has = true
		_check("分镜覆盖 " + prefix, has)

	# ---- 结局条件判定 ----
	var base_probe := {"truth_answered": true, "choice": "wake", "origin": "", "clues": [], "affinity": 0.0}
	var wake_ok: Dictionary = _story.check_ending("ending_wake", base_probe)
	_check("结局「醒」条件满足可判定", bool(wake_ok.get("ok", false)))
	var wake_no_truth: Dictionary = _story.check_ending("ending_wake", {"truth_answered": false, "choice": "wake"})
	_check("「醒」未如实回答不触发", not bool(wake_no_truth.get("ok", false)) and str(wake_no_truth.get("reason", "")) == "truth_required")
	var wake_wrong_choice: Dictionary = _story.check_ending("ending_wake", {"truth_answered": true, "choice": "stay"})
	_check("「醒」选择不符不触发", not bool(wake_wrong_choice.get("ok", false)) and str(wake_wrong_choice.get("reason", "")) == "choice_mismatch")

	var stay_ok: Dictionary = _story.check_ending("ending_stay", {"truth_answered": true, "choice": "stay"})
	_check("结局「留」条件满足", bool(stay_ok.get("ok", false)))
	var dream_ok: Dictionary = _story.check_ending("ending_newdream", {"truth_answered": true, "choice": "succeed"})
	_check("结局「新梦主」条件满足", bool(dream_ok.get("ok", false)))

	var true_weak: Dictionary = _story.check_ending("ending_true", {"truth_answered": true, "choice": "wake", "origin": "waker", "clues": ["lover", "waker"], "affinity": 79.0})
	_check("真结局好感不足不触发", not bool(true_weak.get("ok", false)) and str(true_weak.get("reason", "")) == "affinity_low")
	var true_missing_clue: Dictionary = _story.check_ending("ending_true", {"truth_answered": true, "choice": "wake", "origin": "waker", "clues": ["lover"], "affinity": 90.0})
	_check("真结局缺醒者线索不触发", not bool(true_missing_clue.get("ok", false)) and str(true_missing_clue.get("reason", "")) == "clue_waker")
	var true_full: Dictionary = _story.check_ending("ending_true", {
		"truth_answered": true, "choice": "wake", "origin": "waker",
		"clues": ["lover", "waker"], "affinity": 80.0})
	_check("真结局全条件满足可判定", bool(true_full.get("ok", false)))

	var unknown: Dictionary = _story.check_ending("ending_nope", {})
	_check("未知结局返回 unknown_ending", not bool(unknown.get("ok", false)) and str(unknown.get("reason", "")) == "unknown_ending")

	# ---- 结局触发：去重、入账、成就标记 ----
	_story.reset()
	var trig1: Dictionary = _story.trigger_ending("ending_wake", base_probe)
	_check("首次触发「醒」成功", bool(trig1.get("ok", false)))
	_check("触发后结局已解锁", _story.is_ending_unlocked("ending_wake"))
	var trig2: Dictionary = _story.trigger_ending("ending_wake", base_probe)
	_check("重复触发被拒绝", not bool(trig2.get("ok", false)) and str(trig2.get("reason", "")) == "already_triggered")
	if _gs != null:
		_check("结局 flag 写入 GameState", bool(_gs.flags.get("ending_unlocked_ending_wake", false)))
	var trig_true: Dictionary = _story.trigger_ending("ending_true", {
		"truth_answered": true, "choice": "wake", "origin": "waker",
		"clues": ["lover", "waker"], "affinity": 80.0})
	_check("真结局触发成功", bool(trig_true.get("ok", false)))
	if _gs != null and _gs.has_method("has_achievement"):
		_check("真结局成就入账", bool(_gs.has_achievement("ACH_ENDING_TRUE")))

	# ---- 存档往返与旧档容错 ----
	var snap: Dictionary = _story.to_dict()
	_story.reset()
	_check("reset 后无已解锁结局", _story.unlocked_endings().is_empty())
	_story.from_dict(snap)
	_check("往返后结局解锁一致", _story.is_ending_unlocked("ending_wake") and _story.is_ending_unlocked("ending_true"))
	_story.from_dict({})
	_check("空字典旧档容错不崩", _story.unlocked_endings().is_empty())
	_story.from_dict({"endings_unlocked": "bad_type", "node_pos": 42, "flags": "x"})
	_check("坏类型字段回落默认", _story.unlocked_endings().is_empty())

	# ---- 结局演出正文非空 ----
	var endings: Array = _story.endings()
	var ending_text_ok := true
	for row in endings:
		var rel := str(row.get("text_file", ""))
		if rel == "" or not FileAccess.file_exists("res://data/story/" + rel):
			ending_text_ok = false
			continue
		var fa := FileAccess.open("res://data/story/" + rel, FileAccess.READ)
		if fa == null or fa.get_as_text().strip_edges() == "":
			ending_text_ok = false
		if fa != null:
			fa.close()
	_check("四结局正文非空", ending_text_ok)

	# ---- 剧情层 UI 载入不报错 ----
	var overlay_script := load("res://scripts/ui/story_overlay.gd")
	_check("剧情层脚本可加载", overlay_script != null)
	if overlay_script != null:
		var overlay: CanvasLayer = overlay_script.new()
		root.add_child(overlay)
		overlay.call("open")
		_check("剧情层打开可见", bool(overlay.get("visible")))
		overlay.call("close")
		_check("剧情层关闭", not bool(overlay.get("visible")))
		overlay.queue_free()

	# ---- 缺文件安全兜底 ----
	var miss: Node = overlay_script.new() if overlay_script != null else null
	if miss != null:
		root.add_child(miss)
		var fallback: String = miss.call("_load_text", "texts/no_such_file.md")
		_check("缺失正文返回兜底文案", fallback.contains("缺失"))
		miss.queue_free()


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
