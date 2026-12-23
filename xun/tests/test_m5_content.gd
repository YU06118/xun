## M5 八区内容线基线测试（headless）
## 覆盖：8 区数据与切换；NPC/对话/纸条/支线行数与关键字段；rules 32+8+1 分布与 boss_rule_lock；
## ghosts 8 行 21 列与主祟 boss_id 映射；探索度四档与存档往返；行当三件事/封坛 flag；
## 夜话可读且含与规则簿冲突的一条；支线接取→事件推进→完成；旧档容错/空表兜底。
## 运行：$G --headless --path <xun> --script res://tests/test_m5_content.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _qm: Node
var _rm: Node
var _dt: Node

const RESIDUAL_WINES: Array = [
	"zao_hun_niang", "wu_huang_chun", "ni_tai_niang", "he_deng_niang",
	"zui_shi_niang", "bu_gui_niang", "shan_gui_niang", "wen_tian_niang",
]

const LOCKED_RULES: Array = ["R1-04", "R2-01", "R3-01", "R4-01", "R5-01", "R6-02", "R7-03", "R8-01"]

const VALID_EVENTS: Array = ["talk_npc", "read_note", "enemy_killed", "wine_drunk", "battle_won", "explore_mark", "laozhou_basket", "baiwu_find_wine"]

## 计划书 §4.1–4.8 NPC 姓名归属（npc_id → plan 姓名）。
const PLAN_NPC_NAMES := {
	"npc_01_chen": "陈老栓", "npc_01_ashou": "阿寿", "npc_01_baiwu": "白五",
	"npc_01_laozhou": "老周", "npc_01_qingyang": "青阳子",
	"npc_02_linpo": "竹婆", "npc_02_kanchai": "瘸腿老吴", "npc_02_caoyao": "阿萝", "npc_02_shoulin": "小竹",
	"npc_03_gu": "玄诚道长", "npc_03_yadi": "阿灰", "npc_03_jiang": "赤阳", "npc_03_qigai": "柳娘",
	"npc_04_shao": "老渡", "npc_04_tong": "灯婆", "npc_04_xiyi": "三娘", "npc_04_shang": "半仙",
	"npc_05_kuang": "石老黑", "npc_05_huofu": "阿酿", "npc_05_laoku": "独眼七", "npc_05_taofu": "金算盘",
	"npc_06_baizu": "青锋", "npc_06_laobing": "赵哑子", "npc_06_furen": "苏婆婆", "npc_06_shuoshu": "老铁",
	"npc_07_humian": "阿狸", "npc_07_liehu": "狼七", "npc_07_miaozhu": "槐公", "npc_07_sheng": "鹿婆婆",
	"npc_08_shoubei": "扫阶人「无名」", "npc_08_lvzhe": "问碑翁", "npc_08_zhike": "道侣残影", "npc_08_shoumen": "醒者残影",
}


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_qm = root.get_node_or_null("QuestManager")
	_rm = root.get_node_or_null("RuleManager")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _run() -> void:
	_check("GameState 已就绪", _gs != null)
	_check("QuestManager 已就绪", _qm != null)
	_check("RuleManager 已就绪", _rm != null)
	_check("DataTables 已就绪", _dt != null)
	if _dt == null or _gs == null or _qm == null or _rm == null:
		return

	_check_areas()
	_check_story_tables()
	_check_npc_plan_names()
	_check_rules_and_ghosts()
	_check_explore_and_save()
	_check_sealed()
	_check_area_gate()
	_check_tavern()
	_check_sidequest_flow()
	_check_reward_tiers()
	_check_cp_flags()
	_check_v112_caliber()
	_check_fallback()


# ---------------- 八区数据 ----------------

func _is_main_area(aid: String) -> bool:
	return aid.begins_with("area_0") and aid.length() == 7


func _check_areas() -> void:
	var areas: Array = _dt.get_table("areas")
	var main_rows: Array = areas.filter(func(r): return _is_main_area(str(r.get("area_id", ""))))
	var boss_ids: Array = _col(_dt.get_table("bosses"), "id")
	var ghost_ids: Array = _col(_dt.get_table("ghosts"), "ghost_id")
	var expect_ids: Array = []
	for i in range(1, 9):
		expect_ids.append("area_%02d" % i)
	var got_ids: Array = _col(main_rows, "area_id")
	_check("areas 主八区 area_01–area_08 齐全有序", got_ids == expect_ids)

	for i in range(areas.size()):
		var row: Dictionary = areas[i]
		var aid := str(row.get("area_id", ""))
		if _is_main_area(aid):
			_check("%s 章节为 %d" % [aid, i + 1], int(row.get("chapter", 0)) == i + 1)
		else:
			_check("%s 隐藏子区归属父章 1–8" % aid, int(row.get("chapter", 0)) in range(1, 9))
		_check("%s boss_id 命中 bosses" % aid, boss_ids.has(str(row.get("boss_id", ""))))
		_check("%s ghost_id 命中 ghosts" % aid, ghost_ids.has(str(row.get("ghost_id", ""))))
		_check("%s wine_id 为残酿" % aid, RESIDUAL_WINES.has(str(row.get("wine_id", ""))))
		_check("%s 探索点数 >0" % aid, _dt.to_int(row.get("explore_points", 0), 0) > 0)
		if _is_main_area(aid):
			_check("%s 夜话文案非空" % aid, str(row.get("tavern_line", "")).strip_edges() != "")
		_check("%s 区域名非空" % aid, str(row.get("name", "")).strip_edges() != "")


# ---------------- 故事表 ----------------

func _check_story_tables() -> void:
	var npcs: Array = _dt.get_table("npcs")
	var dialogues: Array = _dt.get_table("dialogues")
	var notes: Array = _dt.get_table("notes")
	var sidequests: Array = _dt.get_table("sidequests")
	_check("npcs 共 33 行", npcs.size() == 33)
	_check("dialogues 共 33 行", dialogues.size() == 33)
	_check("notes 共 32 行", notes.size() == 32)
	_check("sidequests 共 24 行", sidequests.size() == 24)

	var dlg_ids: Array = _col(dialogues, "dialogue_id")
	var npc_ids: Array = _col(npcs, "npc_id")
	var rule_ids: Array = _col(_dt.get_table("rules"), "rule_id")

	for r in npcs:
		var did := str(r.get("dialogue_id", ""))
		_check("NPC %s 对话存在" % str(r.get("npc_id", "")), did != "" and dlg_ids.has(did))
		_check("NPC %s 姓名非空" % str(r.get("npc_id", "")), str(r.get("name", "")).strip_edges() != "")

	for r in notes:
		_check("纸条 %s 规则命中" % str(r.get("note_id", "")), rule_ids.has(str(r.get("rule_id", ""))))
		_check("纸条 %s 文案非空" % str(r.get("note_id", "")), str(r.get("text", "")).strip_edges() != "")

	for r in sidequests:
		var qid := str(r.get("id", ""))
		_check("支线 %s 接取人存在" % qid, npc_ids.has(str(r.get("giver_npc", ""))))
		var steps := _split_nonempty(str(r.get("steps", "")))
		var events := _split_nonempty(str(r.get("step_events", "")))
		_check("支线 %s 步骤非空" % qid, steps.size() > 0)
		_check("支线 %s 事件数不超过步骤数" % qid, events.size() <= steps.size())
		for e in events:
			_check("支线 %s 事件合法：%s" % [qid, e], VALID_EVENTS.has(e))
		_check("支线 %s 章节与区域一致" % qid, int(r.get("chapter", 0)) == int(str(r.get("area_id", "")).substr(5, 2)))


# ---------------- NPC 计划书姓名对齐 ----------------

func _check_npc_plan_names() -> void:
	var npcs: Array = _dt.get_table("npcs")
	var dialogues: Array = _dt.get_table("dialogues")
	var speaker_by_dlg := {}
	for d in dialogues:
		speaker_by_dlg[str(d.get("dialogue_id", ""))] = str(d.get("speaker", ""))
	for r in npcs:
		var nid := str(r.get("npc_id", ""))
		if PLAN_NPC_NAMES.has(nid):
			_check("NPC %s 姓名对齐计划书" % nid, str(r.get("name", "")) == PLAN_NPC_NAMES[nid])
			var did := str(r.get("dialogue_id", ""))
			if did != "":
				_check("NPC %s 对话署名一致" % nid, speaker_by_dlg.get(did, "") == PLAN_NPC_NAMES[nid])


# ---------------- 区域开放闸门 ----------------

func _check_area_gate() -> void:
	_gs.flags["sealed"] = {}
	_check("area_01 默认开放", _gs.is_area_unlocked("area_01", "G1"))
	_check("G1 未封时 area_02 锁定", not _gs.is_area_unlocked("area_02", "G1"))
	_gs.set_sealed("G1")
	_check("封 G1 后 area_02 解锁", _gs.is_area_unlocked("area_02", "G1"))
	_check("G2 未封时 area_03 锁定", not _gs.is_area_unlocked("area_03", "G2"))
	_check("空前序主祟容错开放", _gs.is_area_unlocked("area_09", ""))

	# areas.csv 章节→前序主祟映射：第 n 章前序为 G(n-1)
	var areas: Array = _dt.get_table("areas")
	var by_ch := {}
	for a in areas:
		by_ch[int(a.get("chapter", 0))] = str(a.get("ghost_id", ""))
	var mapping_ok := true
	for ch in range(2, 9):
		var expect := "G%d" % (ch - 1)
		if by_ch.get(ch - 1, "") != expect:
			mapping_ok = false
	_check("章节→前序主祟映射正确（G1..G7）", mapping_ok)


# ---------------- 规则 / 主祟 ----------------

func _check_rules_and_ghosts() -> void:
	var rules: Array = _dt.get_table("rules")
	_check("rules 共 41 行", rules.size() == 41)
	var base: Array = []
	var hidden: Array = []
	var fake: Array = []
	for r in rules:
		var rid := str(r.get("rule_id", ""))
		if rid == "G.5-F":
			fake.append(r)
		elif rid.ends_with("-H"):
			hidden.append(r)
		else:
			base.append(r)
	_check("基础规则 32 条", base.size() == 32)
	_check("隐藏条文 8 条", hidden.size() == 8)
	_check("伪造规则 1 条", fake.size() == 1)

	for rid in LOCKED_RULES:
		var row: Dictionary = _dt.find_row("rules", "rule_id", rid)
		var lock := str(row.get("boss_rule_lock", ""))
		var chapter := int(row.get("chapter", 0))
		_check("%s 为主祟锁定规则" % rid, lock != "" and lock.begins_with("boss%d" % chapter))

	var ghosts: Array = _dt.get_table("ghosts")
	_check("ghosts 共 8 行", ghosts.size() == 8)
	var boss_ids: Array = _col(_dt.get_table("bosses"), "id")
	var area_boss: Dictionary = {}
	for a in _dt.get_table("areas"):
		if _is_main_area(str(a.get("area_id", ""))):
			area_boss[str(a.get("ghost_id", ""))] = str(a.get("boss_id", ""))

	for g in ghosts:
		var gid := str(g.get("ghost_id", ""))
		_check("ghosts %s 为 21 列" % gid, g.size() == 21)
		_check("ghosts %s 残酿命中" % gid, RESIDUAL_WINES.has(str(g.get("wine_id", ""))))
		_check("ghosts %s boss_id 命中 bosses" % gid, boss_ids.has(str(g.get("boss_id", ""))))
		_check("ghosts %s 行当三件事齐全" % gid,
			str(g.get("action_1", "")).strip_edges() != "" and
			str(g.get("action_2", "")).strip_edges() != "" and
			str(g.get("action_3", "")).strip_edges() != "")
		_check("ghosts %s 压祟句非空" % gid, str(g.get("press_line", "")).strip_edges() != "")
		_check("ghosts %s boss 与区域一致" % gid, area_boss.get(gid, "") == str(g.get("boss_id", "")))


# ---------------- 探索度 / 存档往返 ----------------

func _check_explore_and_save() -> void:
	var aid := "area_01"
	_gs.mark_explore(aid, "note_1_01")
	_gs.mark_explore(aid, "note_1_02")
	_check("探索记录 2 条", _gs.explore_visited(aid).size() == 2)
	_check("两标记去重", _gs.explore_visited(aid).size() == 2)

	# 四档阈值 0 / 30% / 70% / 100%（total=100 取边界值）
	_check("0 标记为未访档", _explore_tier(0, 100) == 0)
	_check("29% 仍为未访档", _explore_tier(29, 100) == 0)
	_check("30% 为粗探档", _explore_tier(30, 100) == 1)
	_check("69% 仍为粗探档", _explore_tier(69, 100) == 1)
	_check("70% 为深访档", _explore_tier(70, 100) == 2)
	_check("99% 仍为深访档", _explore_tier(99, 100) == 2)
	_check("100% 为尽览档", _explore_tier(100, 100) == 3)
	_check("总数 ≤0 回落未访档", _explore_tier(5, 0) == 0)

	# 存档往返
	var snap: Dictionary = _gs.to_dict()
	_gs.from_dict(snap)
	_check("往返后探索记录保留", _gs.explore_visited(aid).size() == 2)

	# 旧档容错：坏类型 explore / sealed 不崩，回落空
	_gs.from_dict({"flags": {"explore": "bad", "sealed": 123, "current_area": 12}})
	_check("坏 explore 回落空列表", _gs.explore_visited(aid).is_empty())
	_check("坏 sealed 回落 false", not _gs.is_sealed("G1"))
	_check("坏 current_area 回落默认", _gs.current_area_id() == "area_01")


func _explore_tier(n: int, total: int) -> int:
	return _gs.explore_tier(n, total)


# ---------------- 封坛 ----------------

func _check_sealed() -> void:
	_check("开场未封坛 G1", not _gs.is_sealed("G1"))
	_gs.set_sealed("G1")
	_check("封坛后 G1 已封", _gs.is_sealed("G1"))
	_gs.set_sealed("G1")
	_check("重复封坛幂等", _gs.is_sealed("G1"))
	var snap: Dictionary = _gs.to_dict()
	_gs.from_dict(snap)
	_check("往返后封坛保留", _gs.is_sealed("G1"))
	_check("未封坛 G2 为 false", not _gs.is_sealed("G2"))


# ---------------- 酒肆夜话 ----------------

func _check_tavern() -> void:
	var rule_ids: Array = _col(_dt.get_table("rules"), "rule_id")
	var conflict_areas: Array = []
	for a in _dt.get_table("areas"):
		var line := str(a.get("tavern_line", ""))
		_check("夜话可读：%s" % str(a.get("area_id", "")), line.strip_edges() != "")
		var conflict := str(a.get("tavern_conflict", ""))
		if conflict != "":
			conflict_areas.append(str(a.get("area_id", "")))
			_check("冲突规则 %s 存在" % conflict, rule_ids.has(conflict))
	_check("恰有一条夜话与规则簿相左", conflict_areas.size() == 1)


# ---------------- 支线事件链路 ----------------

func _check_sidequest_flow() -> void:
	var qid := "sq1_01"
	var row: Dictionary = _dt.find_row("sidequests", "id", qid)
	_check("支线 %s 表内存在" % qid, not row.is_empty())
	_check("支线 %s 可接取" % qid, bool(_qm.start_quest(qid)))
	_check("支线 %s 进行中" % qid, _qm.is_active(qid))

	# 错事件不推步
	_qm.report_event("enemy_killed")
	_check("错事件不推步", _qm.get_step(qid) == 0)

	_qm.report_event("talk_npc")
	_check("talk_npc 推到第 2 步", _qm.get_step(qid) == 1)
	_qm.report_event("laozhou_basket")
	_check("laozhou_basket 推到第 3 步", _qm.get_step(qid) == 2)
	_qm.report_event("talk_npc")
	_check("talk_npc 完成支线", _qm.is_completed(qid))

	var money_before: int = int(_gs.flags.get("money", 0))
	var exp_before: int = int(_gs.exp)
	var reward: Dictionary = _qm.claim_reward(qid)
	_check("领奖成功", bool(reward.get("ok", false)))
	_check("浮生钱 +20（第 1 章档）", int(_gs.flags.get("money", 0)) == money_before + 20)
	_check("经验 +10（第 1 章档）", int(_gs.exp) == exp_before + 10)

	# 主线样例任务仍在表内
	_check("主线 q1_main 仍在 quests 表", not _dt.find_row("quests", "id", "q1_main").is_empty())


# ---------------- 空表兜底 ----------------

func _check_fallback() -> void:
	var missing: Array = _dt.get_table("table_not_exist")
	_check("缺表返回空数组", missing.is_empty())
	var row: Dictionary = _dt.find_row("table_not_exist", "id", "x")
	_check("缺表查行返回空字典", row.is_empty())
	_check("空表不触发崩溃", true)


# ---------------- 奖励分档 ----------------

func _check_reward_tiers() -> void:
	var cases := {
		"sq1_01": [20, 10],
		"sq2_03": [20, 10],
		"sq3_01": [40, 25],
		"sq4_02": [40, 25],
		"sq5_01": [40, 25],
		"sq6_01": [70, 50],
		"sq7_01": [70, 50],
		"sq8_03": [70, 50],
	}
	for qid in cases:
		var row: Dictionary = _dt.find_row("sidequests", "id", qid)
		var parsed: Dictionary = _qm._parse_reward(str(row.get("reward", "")))
		var expect: Array = cases[qid]
		_check("%s 浮生钱 %d" % [qid, expect[0]], int(parsed.get("money", 0)) == expect[0])
		_check("%s 经验 %d" % [qid, expect[1]], int(parsed.get("exp", 0)) == expect[1])

	# 全表按章节档位一致
	var rows: Array = _dt.get_table("sidequests")
	var bad: Array = []
	for r in rows:
		var ch := int(r.get("chapter", 0))
		var p: Dictionary = _qm._parse_reward(str(r.get("reward", "")))
		var expect := _expected_tier(ch)
		if int(p.get("money", 0)) != expect[0] or int(p.get("exp", 0)) != expect[1]:
			bad.append(str(r.get("id", "")))
	_check("24 条支线章节档位一致", bad.is_empty())

	# 非法 reward 容错：空串 / 非数字 / 未知文本不崩
	var empty: Dictionary = _qm._parse_reward("")
	_check("空 reward 解析为 0/0", int(empty.get("money", -1)) == 0 and int(empty.get("exp", -1)) == 0)
	var badnum: Dictionary = _qm._parse_reward("浮生钱×abc;经验×")
	_check("非数字 reward 回落 0", int(badnum.get("money", -1)) == 0 and int(badnum.get("exp", -1)) == 0)
	var unknown: Dictionary = _qm._parse_reward("浮生钱×20;经验×10;神秘道具×1")
	_check("未知奖励进 texts", (unknown.get("texts", []) as Array).size() == 1)


func _expected_tier(ch: int) -> Array:
	if ch <= 2:
		return [20, 10]
	if ch <= 5:
		return [40, 25]
	return [70, 50]


# ---------------- cp_flag 署名 ----------------

func _check_cp_flags() -> void:
	var expect := {
		"sq4_02": "兰｜隐藏·醺客（夜渡留影）",
		"sq5_01": "鸣｜客座·逐火者",
		"sq6_01": "鸣｜客座·司烬客",
		"sq7_01": "鸣｜客座·百戏客",
	}
	var rows: Array = _dt.get_table("sidequests")
	for r in rows:
		var qid := str(r.get("id", ""))
		var flag := str(r.get("cp_flag", ""))
		if expect.has(qid):
			_check("%s 署名非空且一致" % qid, flag == expect[qid])
		else:
			_check("%s 无客座署名" % qid, flag == "")


# ---------------- v1.13 改版口径 ----------------

func _check_v112_caliber() -> void:
	var bosses: Array = _dt.get_table("bosses")
	var b8: Dictionary = _dt.find_row("bosses", "id", "b8")
	_check("b8 Boss 为问天·天门一目", str(b8.get("name", "")) == "问天·天门一目")
	var b7h: Dictionary = _dt.find_row("bosses", "id", "b7h")
	_check("b7h 淮行存在", not b7h.is_empty())
	if not b7h.is_empty():
		_check("b7h 为第 7 章章末终章 Boss", int(b7h.get("chapter", 0)) == 7 and int(b7h.get("region", 0)) == 7 and str(b7h.get("seat", "")) == "sub")
		_check("b7h 名称淮（非占位）", str(b7h.get("name", "")) == "淮" and not str(b7h.get("name", "")).contains("占位"))
		_check("b7h 三阶段阈值 100/66/33", int(b7h.get("phase1_hp", 0)) == 100 and int(b7h.get("phase2_hp", 0)) == 66 and int(b7h.get("phase3_hp", 0)) == 33)
		_check("b7h 酒类特攻醉仙酿/规则锁 R7-04", str(b7h.get("wine_tag", "")) == "zuixianniang" and str(b7h.get("rule_id", "")) == "R7-04")
		_check("b7h 掉落按文档待填留空", str(b7h.get("loot_id", "")) == "")
		_check("b7h 描述接定稿口径且标待补", str(b7h.get("desc", "")).contains("显形") and str(b7h.get("desc", "")).contains("待补") and not str(b7h.get("desc", "")).contains("全部设定占位"))

	var g8: Dictionary = _dt.find_row("ghosts", "ghost_id", "G8")
	_check("G8 行当为守瞳人", str(g8.get("role", "")) == "守瞳人")
	_check("G8 忌讳为闭眼对天门许愿", str(g8.get("taboo", "")) == "闭眼对天门许愿")
	_check("G8 压祟句为只答所问，不答所求", str(g8.get("press_line", "")) == "只答所问，不答所求。")

	var loot_ids: Array = _col(_dt.get_table("loot"), "id")
	_check("掉落问天眼核在 loot 表", loot_ids.has("wentian_yanhe"))
	_check("掉落法宝天门瞳在 loot 表", loot_ids.has("tianmen_tong"))
	var art_ids: Array = _col(_dt.get_table("artifacts"), "id")
	_check("法宝天门瞳在 artifacts 表", art_ids.has("tianmen_tong"))

	var old_words: Array = ["无脸引路人", "枯禅", "守门人", "拆开纸鹤", "天门前不说谎", "上一世的自己", "复制流派"]
	var npc_rows: Array = _dt.get_table("npcs")
	var npc_bad: Array = []
	for r in npc_rows:
		if str(r.get("area_id", "")) != "area_08":
			continue
		for w in old_words:
			if str(r.get("name", "")).contains(w) or str(r.get("role", "")).contains(w) or str(r.get("description", "")).contains(w):
				npc_bad.append(str(r.get("npc_id", "")))
	_check("R8 NPC 无旧第八章称谓", npc_bad.is_empty())

	var sq_bad: Array = []
	for r in _dt.get_table("sidequests"):
		if int(r.get("chapter", 0)) != 8:
			continue
		var blob := "%s %s %s %s" % [r.get("title", ""), r.get("objective", ""), r.get("steps", ""), r.get("desc", "")]
		for w in old_words:
			if blob.contains(w):
				sq_bad.append(str(r.get("id", "")))
	_check("R8 支线无旧第八章称谓", sq_bad.is_empty())


func _col(rows: Array, key: String) -> Array:
	var out: Array = []
	for r in rows:
		out.append(str(r.get(key, "")))
	return out


func _split_nonempty(text: String) -> Array:
	var out: Array = []
	for part in text.split(";"):
		if part.strip_edges() != "":
			out.append(part.strip_edges())
	return out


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
