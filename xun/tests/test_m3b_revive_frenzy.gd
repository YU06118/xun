## M3b 复苏度三格 / GhostManager / 祟醒 12 秒失控模板（headless）
## 覆盖：三格增消与土地庙供酒降格、入戏保护封顶 2、祟醒触发与 12 秒结束结算、
## 中断口径（失控中锁定/不判违规/不叠暗记）、压祟句每场一次、存档往返、旧档容错、
## 与规则违规判定联动。既有 7 个 test_*.gd 不在本文件改动范围内。
## 口径依据：v1.3 全文 §3.5.8 行 264–270、§3.5.9 行 274–283、§8.3.3 行 991–1002。
## 运行：$G --headless --path <xun> --script res://tests/test_m3b_revive_frenzy.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gm: Node
var _gs: Node
var _rm: Node


func _initialize() -> void:
	_gm = root.get_node_or_null("GhostManager")
	_gs = root.get_node_or_null("GameState")
	_rm = root.get_node_or_null("RuleManager")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _run() -> void:
	_check("GhostManager 已就绪", _gm != null)
	_check("GameState 已就绪", _gs != null)
	_check("RuleManager 已就绪", _rm != null)
	if _gm == null or _gs == null or _rm == null:
		return

	# ---- A. 复位与初态：复苏度 0、不在失控态、镜像到 GameState ----
	_gm.reset()
	_check("复位后复苏度为 0", _gm.get_revive() == 0)
	_check("复位后不在祟醒态", not _gm.is_in_frenzy())
	_check("GameState.revive 镜像为 0", int(_gs.revive) == 0)
	_check("复位后保护标志关闭", not bool(_gs.frenzy_protect))

	# ---- B. 三格增消：残酿技 +1，土地庙供酒 -1 ----
	_gm.add_revive("mechanic", 1)
	_check("残酿技 +1 后复苏度为 1", _gm.get_revive() == 1)
	_gm.shrine_offering()
	_check("土地庙供酒 -1 后复苏度回到 0", _gm.get_revive() == 0)

	# ---- C. 入戏保护：本区残酿技/压祟句被封在 2 格，忌讳违规仍可推到 3 ----
	_gm.reset()
	_check("领行当成功", bool(_gm.claim_role(1)))
	var ghost: Dictionary = _gm.get_ghost(1)
	var actions: Array = [
		str(ghost.get("action_1", "")),
		str(ghost.get("action_2", "")),
		str(ghost.get("action_3", "")),
	]
	for aid in actions:
		if aid != "":
			var res: Dictionary = _gm.do_role_action(1, aid)
			_check("行当事 %s 做完" % aid, bool(res.get("ok", false)))
	var after_role: Dictionary = _gm.get_ghost(1)
	_check("三件事满 3 进入入戏", bool(after_role.get("in_role", false)))
	_gm.add_revive("mechanic", 1)
	_check("入戏保护：残酿技 +1 到 1 格", _gm.get_revive() == 1)
	_gm.add_revive("press_line", 1)
	_check("入戏保护：压祟句 +1 到 2 格", _gm.get_revive() == 2)
	_gm.add_revive("mechanic", 1)
	_check("入戏保护：残酿技不再推到第 3 格", _gm.get_revive() == 2)
	_gm.taboo_violation(1, str(ghost.get("taboo_event", "")))
	_check("忌讳违规可推到第 3 格并触发祟醒", _gm.get_revive() == 3 and _gm.is_in_frenzy())

	# ---- D. 祟醒 12 秒结束结算：复苏清零、醉意 +20（绝对）、清当前区戏份、保护关闭 ----
	var intox_before: float = float(_gs.intox)
	_gm.tick(11.9)
	_check("11.9 秒后仍在失控态", _gm.is_in_frenzy())
	_gm.tick(0.2)
	_check("满 12 秒后结束失控", not _gm.is_in_frenzy())
	_check("结束后复苏度清零", _gm.get_revive() == 0)
	_check("结束后保护标志关闭", not bool(_gs.frenzy_protect))
	var intox_after: float = float(_gs.intox)
	_check("结束醉意绝对 +20", intox_after == minf(100.0, intox_before + 20.0))
	var settled: Dictionary = _gm.get_ghost(1)
	_check("结束清当前区戏份", int(settled.get("scene_count", 0)) == 0)
	_check("结束清空本轮已做动作", (settled.get("actions_done", []) as Array).is_empty())
	_check("结束退出入戏", not bool(settled.get("in_role", false)))

	# ---- E. 中断口径：失控中复苏锁定、不判违规、不叠暗记、不可重复触发 ----
	_gm.start_frenzy(1)
	_check("失控态已开启", _gm.is_in_frenzy())
	var revive_in: int = _gm.get_revive()
	_gm.add_revive("taboo", 1)
	_check("失控中复苏度锁定不变", _gm.get_revive() == revive_in)
	_gm.add_revive("mechanic", 1)
	_check("失控中残酿技不涨格", _gm.get_revive() == revive_in)
	_gm.start_frenzy(1)
	_check("失控中重复触发不生效", _gm.is_in_frenzy())
	_rm.get_marks().clear()
	_gm.taboo_violation(1, str(ghost.get("taboo_event", "")))
	_check("失控中忌讳违规不叠暗记", _rm.get_marks().is_empty())
	_rm.on_event("whistle_blown", {"chapter": 1})
	_check("失控中 on_event 不叠暗记", _rm.get_marks().is_empty())
	_rm.report_violation("R1-01")
	_check("失控中 report_violation 拒绝入账", _rm.get_marks().is_empty())
	# 结束失控
	_gm.tick(12.0)
	_check("失控结束", not _gm.is_in_frenzy())

	# ---- F. 压祟句每场一次：标记后再用拒绝；跨战复位后可再用 ----
	_check("首次压祟句标记成功", bool(_gm.mark_press_line_used(1)))
	_check("本场压祟句已用过", not bool(_gm.mark_press_line_used(1)))
	_check("current 查询反映本场已用", bool(_gm.press_line_used_current()))
	_gm.reset_battle_marks()
	_check("复位后 current 查询为未用", not bool(_gm.press_line_used_current()))
	_check("跨战复位后压祟句可再标记", bool(_gm.mark_press_line_used(1)))
	_gm.reset_battle_marks()

	# ---- G. 存档往返 ----
	_gm.reset()
	_gm.claim_role(1)
	_gm.do_role_action(1, actions[0])
	_gm.add_revive("press_line", 1)
	_gm.add_revive("mechanic", 1)
	var snap: Dictionary = _gm.to_dict()
	_gm.reset()
	_gm.from_dict(snap)
	var restored: Dictionary = _gm.get_ghost(1)
	_check("往返后行当已领取", bool(restored.get("role_claimed", false)))
	_check("往返后戏份保留", int(restored.get("scene_count", 0)) == 1)
	_check("往返后已做动作保留", (restored.get("actions_done", []) as Array).size() == 1)
	_check("往返后复苏度保留", _gm.get_revive() == 2)
	_check("往返写回 GameState.flags", _gs.flags.get("ghosts", {}) == snap)

	# ---- H. 旧档容错：缺字段 / 类型错 / 越界均不崩 ----
	_gm.reset()
	_gm.from_dict({})
	_check("空字典容错后复苏度 0", _gm.get_revive() == 0)
	_gm.from_dict({"revive": "bad_value", "states": "bad", "press_line_used": "bad",
		"frenzy_chapter": "bad", "frenzy_left": "bad"})
	_check("类型错字段容错后默认值", _gm.get_revive() == 0 and not _gm.is_in_frenzy())
	_gm.from_dict({"revive": 999})
	_check("越界复苏度钳制到 3", _gm.get_revive() == 3)
	_gm.reset()

	# ---- I. 未领行当：忌讳违规不涨格、不结算 ----
	_gm.taboo_violation(1, str(ghost.get("taboo_event", "")))
	_check("未领行当忌讳不涨复苏度", _gm.get_revive() == 0)

	# ---- J. HUD 状态字典 ----
	_gm.reset()
	_gm.add_revive("mechanic", 1)
	var hud: Dictionary = _gm.get_revive_hud_state()
	_check("HUD 字典含格数", int(hud.get("revive", -1)) == 1)
	_check("HUD 字典含上限 3", int(hud.get("max", -1)) == 3)
	_check("HUD 字典含入戏标志", hud.has("in_role"))
	_check("HUD 字典含祟醒标志", hud.has("frenzy"))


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
