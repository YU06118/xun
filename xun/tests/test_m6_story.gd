## M6 剧情系统基线测试（headless，不依赖场景/玩家节点）
## 覆盖：章节解锁链、节点推进顺序（首节点不跳过）、四结局真/假路径、真结局二周目+隐藏出身门槛、
## 成就 id 与 achievements.csv 对齐、二周目继承/重置白名单、存档往返与坏值容错、重复触发幂等、
## 正文缺失兜底、分镜条数与章分布、菸劇红线、对话/选项口径、禁用词表。
## 运行：$G --headless --path <xun> --script res://tests/test_m6_story.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _dt: Node


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _check(name: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS", name)
	else:
		_fail += 1
		print("FAIL", name)


func _fresh() -> StorySystem:
	return StorySystem.new(_gs, _dt)


## 写结局判定所需 flags；用完复位
func _set_flags(truthful: bool, origin: String, clue_lover: bool, clue_waker: bool, affinity: int, ngplus: bool) -> void:
	_gs.flags["answered_truthful"] = truthful
	_gs.flags["origin"] = origin
	_gs.flags["clue_lover"] = clue_lover
	_gs.flags["clue_waker"] = clue_waker
	_gs.flags["affinity"] = affinity
	_gs.flags["ngplus"] = ngplus


func _clear_flags() -> void:
	for k in ["answered_truthful", "origin", "clue_lover", "clue_waker", "affinity", "ngplus"]:
		_gs.flags.erase(k)


func _run() -> void:
	_check("GameState 已就绪", _gs != null)
	_check("DataTables 已就绪", _dt != null)
	if _gs == null or _dt == null:
		return
	_check("GameState 持有 story_system", _gs.get("story_system") != null)

	# ---------- 章节链 ----------
	var ss := _fresh()
	var chapters: Array = ss.chapters_ordered()
	_check("章节表 9 行（序章+八卷）", chapters.size() == 9)

	_check("ch00 解锁（start）", ss.is_chapter_unlocked("ch00"))
	_check("ch01 解锁（start）", ss.is_chapter_unlocked("ch01"))
	_check("ch02 初始未解锁", not ss.is_chapter_unlocked("ch02"))
	_check("ch03 初始未解锁", not ss.is_chapter_unlocked("ch03"))

	var r1 := ss.complete_chapter("ch01")
	_check("完成 ch01 成功", bool(r1.get("ok", false)))
	_check("ch02 完成 ch01 后解锁", ss.is_chapter_unlocked("ch02"))
	var r1_again := ss.complete_chapter("ch01")
	_check("重复完成 ch01 幂等（already）", bool(r1_again.get("ok", false)) and str(r1_again.get("reason", "")) == "already")
	var r_unknown := ss.complete_chapter("ch99")
	_check("未知章节完成被拒绝", not bool(r_unknown.get("ok", false)))
	var r_empty := ss.complete_chapter("")
	_check("空章节 id 被拒绝", not bool(r_empty.get("ok", false)))

	# ---------- 节点推进（首节点不跳过） ----------
	var nodes := ss.chapter_nodes("ch01")
	_check("ch01 节点 5 个", nodes.size() == 5)
	var first: Dictionary = ss.current_node("ch01")
	_check("首节点 order=1（不跳过）", int(first.get("order", 0)) == 1)
	var adv1: Dictionary = ss.advance_node("ch01")
	_check("推进一步成功", bool(adv1.get("ok", false)))
	var second: Dictionary = adv1.get("node", {})
	_check("第二步 order=2", int(second.get("order", 0)) == 2)
	# 推到末节点后再推进一次，finished=true 且 node 为空
	var guard := 0
	while not bool(adv1.get("finished", false)) and guard < 10:
		adv1 = ss.advance_node("ch01")
		guard += 1
	_check("末节点 finished=true", bool(adv1.get("finished", false)))
	_check("末节点 node 为空", adv1.get("node", {}).is_empty())
	var nodes_empty := ss.chapter_nodes("ch99")
	_check("未知章节节点为空", nodes_empty.is_empty())
	var adv_empty := ss.advance_node("ch99")
	_check("未知章节推进返回 no_nodes", str(adv_empty.get("reason", "")) == "no_nodes")

	# ---------- 结局判定：基础三结局 ----------
	var es := _fresh()
	_set_flags(true, "normal", false, false, 0, false)
	var c_wake := es.check_ending("wake")
	_check("如实回答+选醒来 → ending_wake", str(c_wake.get("ending", "")) == "ending_wake")
	var c_stay := es.check_ending("stay")
	_check("选留下 → ending_stay", str(c_stay.get("ending", "")) == "ending_stay")
	var c_new := es.check_ending("succeed")
	_check("选取代 → ending_newdream", str(c_new.get("ending", "")) == "ending_newdream")

	_set_flags(false, "normal", false, false, 0, false)
	var c_no_truth := es.check_ending("wake")
	_check("未如实回答 → 不判结局", str(c_no_truth.get("ending", "")) == "" and str(c_no_truth.get("reason", "")) == "not_truthful")
	var c_empty := es.check_ending("")
	_check("空选项 → empty_choice", str(c_empty.get("reason", "")) == "empty_choice")

	# ---------- 真结局门槛 ----------
	# 二周目未开：即使出身/线索/好感齐，也不判真结局
	_set_flags(true, "waker", true, true, 80, false)
	var c_no_ng := es.check_ending("wake")
	_check("非二周目不判真结局", str(c_no_ng.get("ending", "")) == "ending_wake")
	# 二周目但普通出身
	_set_flags(true, "normal", true, true, 80, true)
	var c_no_origin := es.check_ending("wake")
	_check("普通出身不判真结局", str(c_no_origin.get("ending", "")) == "ending_wake")
	# 二周目+隐藏出身但缺线索
	_set_flags(true, "waker", true, false, 80, true)
	var c_no_clue := es.check_ending("wake")
	_check("缺线索不判真结局", str(c_no_clue.get("ending", "")) == "ending_wake")
	# 二周目+隐藏出身+双线索但好感不足
	_set_flags(true, "waker", true, true, 70, true)
	var c_low_aff := es.check_ending("wake")
	_check("好感不足 80 不判真结局", str(c_low_aff.get("ending", "")) == "ending_wake")
	# 全满足
	_set_flags(true, "waker", true, true, 80, true)
	var c_true := es.check_ending("wake")
	_check("全满足 → ending_true", str(c_true.get("ending", "")) == "ending_true")

	# ---------- 触发结局 + 成就 id 对齐 ----------
	var ach_ids: Array = []
	for row in _dt.get_table("achievements"):
		ach_ids.append(str(row.get("achievement_id", "")))
	for row in _dt.get_table("endings"):
		var aid := str(row.get("achievement_id", ""))
		_check("结局 %s 成就 id 存在于 achievements.csv" % row.get("id", ""), ach_ids.has(aid))

	var t_true := es.trigger_ending("ending_true")
	_check("触发真结局成功", bool(t_true.get("ok", false)))
	_check("真结局成就 id=ACH_ENDING_TRUE", str(t_true.get("achievement_id", "")) == "ACH_ENDING_TRUE")
	_check("ACH_ENDING_TRUE 已写入 GameState", _gs.has_achievement("ACH_ENDING_TRUE"))
	var t_true_again := es.trigger_ending("ending_true")
	_check("重复触发真结局幂等（already）", str(t_true_again.get("reason", "")) == "already")
	var t_unknown := es.trigger_ending("ending_xxx")
	_check("未知结局触发被拒绝", not bool(t_unknown.get("ok", false)))
	var t_empty := es.trigger_ending("")
	_check("空结局 id 被拒绝", not bool(t_empty.get("ok", false)))

	var res := es.resolve_ending_choice("stay")
	_check("resolve_ending_choice 触发 ending_stay", bool(res.get("ok", false)) and str(res.get("ending_id", "")) == "ending_stay")
	var res_bad := es.resolve_ending_choice("succeed")
	_check("resolve 已触发结局幂等", bool(res_bad.get("ok", false)))

	# ---------- 二周目继承 / 重置 / 隐藏出身 ----------
	var ns := _fresh()
	var keep: Array = ns.ngplus_whitelist()
	for k in ["collection", "achievements", "wine_album", "read_texts", "recipes"]:
		_check("二周目保留白名单含 %s" % k, keep.has(k))
	var reset_list: Array = ns.ngplus_reset_list()
	for k in ["level", "attr_points", "talents", "equipment", "artifacts", "main_quest",
			"side_quest", "exploration", "rulebook", "residual", "role", "npc_state"]:
		_check("二周目重置清单含 %s" % k, reset_list.has(k))

	_check("隐藏出身初始锁定", not ns.is_waker_origin_unlocked())
	var lock_origin := ns.set_origin("waker")
	_check("锁定状态选 waker 被拒绝", not bool(lock_origin.get("ok", false)))
	ns.trigger_ending("ending_stay")
	_check("达成任意结局后隐藏出身解锁", ns.is_waker_origin_unlocked())
	var open_origin := ns.set_origin("waker")
	_check("解锁后选 waker 成功", bool(open_origin.get("ok", false)) and ns.origin == "waker")
	var ng := ns.start_ngplus()
	_check("start_ngplus 置二周目标记", bool(ng.get("ngplus", false)))

	# ---------- 存档往返 / 坏值容错 ----------
	var ss2 := _fresh()
	ss2.complete_chapter("ch01")
	ss2.trigger_ending("ending_wake")
	if ss2.is_waker_origin_unlocked():
		ss2.set_origin("waker")
	ss2.start_ngplus()
	var dump: Dictionary = ss2.to_dict()
	_check("to_dict 含 completed_chapters", dump.has("completed_chapters"))
	var ss3 := _fresh()
	ss3.from_dict(dump)
	_check("往返后 ch01 已完成", ss3.is_chapter_completed("ch01"))
	_check("往返后 ending_wake 已触发", ss3.is_ending_triggered("ending_wake"))
	_check("往返后出身保留", ss3.origin == "waker")
	_check("往返后二周目标记保留", ss3.ngplus)

	var ss4 := _fresh()
	ss4.from_dict({})
	_check("空字典 from_dict 回落默认", ss4.completed_chapters.is_empty() and ss4.origin == "normal")
	var ss5 := _fresh()
	ss5.from_dict({"completed_chapters": "bad", "triggered_endings": 7, "node_pos": "x",
		"ngplus": "not_bool", "answered_truthful": "x", "origin": "alien"})
	_check("坏类型回落不崩", ss5.completed_chapters.is_empty() and ss5.triggered_endings.is_empty())
	_check("坏布尔回落 false", not ss5.ngplus and not ss5.answered_truthful)
	_check("非法出身回落 normal", ss5.origin == "normal")
	ss5.reset()
	_check("reset 清空全部剧情状态", ss5.completed_chapters.is_empty() and ss5.triggered_endings.is_empty() and not ss5.ngplus)

	# ---------- 正文缺失兜底 ----------
	var miss_text := ss2.chapter_text("ch99")
	_check("缺失正文返回兜底文案", miss_text != "" and miss_text.contains("正文缺失"))
	var miss_ending := ss2.ending_text("ending_xxx")
	_check("缺失结局文本返回兜底", miss_ending.contains("正文缺失"))

	# ---------- 分镜条数与分布 ----------
	var sbs: Array = ss.storyboard_rows()
	_check("分镜表 45 张", sbs.size() == 45)
	var dist := {}
	for r in sbs:
		var p := str(r.get("parent", ""))
		dist[p] = dist.get(p, 0) + 1
	_check("章节分镜 33 张", dist.get("ch01", 0) + dist.get("ch02", 0) + dist.get("ch03", 0) +
		dist.get("ch04", 0) + dist.get("ch05", 0) + dist.get("ch06", 0) + dist.get("ch07", 0) + dist.get("ch08", 0) == 33)
	_check("结局分镜 12 张", dist.get("ending_wake", 0) + dist.get("ending_stay", 0) +
		dist.get("ending_newdream", 0) + dist.get("ending_true", 0) == 12)
	for eid in ["ending_wake", "ending_stay", "ending_newdream", "ending_true"]:
		var rows_e: Array = []
		var farewell: Array = []
		for r in sbs:
			if str(r.get("parent", "")) == eid:
				rows_e.append(r)
				if str(r.get("cp_farewell", "0")) == "1":
					farewell.append(r)
		_check("%s 分镜 3 张" % eid, rows_e.size() == 3)
		_check("%s CP 告别格 1 张" % eid, farewell.size() == 1)

	# ---------- 菸劇红线 / 台词口径 ----------
	var sls: Array = ss.system_line_rows()
	_check("菸劇台词表非空", sls.size() > 0)
	var dream_violation := false
	for r in sls:
		var ch := int(r.get("chapter", 0))
		if ch in [1, 2, 3, 4, 5, 6, 7] and "梦" in str(r.get("text", "")):
			dream_violation = true
	_check("第 1–7 章菸劇台词无「梦」字", not dream_violation)
	var affection_ok := true
	for r in sls:
		if str(r.get("affection", "0")) not in ["0", "1", "2", "3"]:
			affection_ok = false
	_check("菸劇好感档 0–3 合法", affection_ok)

	var nls: Array = ss.npc_line_rows()
	for ch in range(1, 9):
		var rows_ch: Array = []
		for r in nls:
			if int(r.get("chapter", 0)) == ch:
				rows_ch.append(r)
		var has_gender := false
		var has_origin := false
		for r in rows_ch:
			var kind := str(r.get("kind", ""))
			if kind in ["gender_male", "gender_female"]:
				has_gender = true
			if kind.begins_with("origin_"):
				has_origin = true
		_check("第 %d 章性别专属台词在位" % ch, has_gender)
		_check("第 %d 章出身专属台词在位" % ch, has_origin)

	# ---------- 结局选项口径 ----------
	for row in _dt.get_table("endings"):
		var choice := str(row.get("choice", ""))
		_check("结局 %s choice 合法" % str(row.get("id", "")), choice in ["wake", "stay", "succeed"])
	_check("结局表 4 行", _dt.get_table("endings").size() == 4)

	_clear_flags()


func _finish() -> void:
	print("\nRESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
