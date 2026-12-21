## M5 三副玩法接线测试（headless，加载真实 main.tscn）
## 覆盖：三面板可实例化/打开/关闭；钓鱼成功 + 脱钩两路；播种→浇水→生长→收获；
## 骰局叫价/开盅/胜负结算；奖励入账（钱不为负、物品计数）；存档往返恢复；旧档容错；
## 世界与系统面板入口存在；本地化文案键存在。
## 运行：$G --headless --path <xun> --script res://tests/test_m5_minigames_ui.gd

extends SceneTree

const MinigameHub = preload("res://scripts/systems/minigame_hub.gd")

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _done: bool = false

var _main: Node
var _world: Node
var _panel: Node
var _gs: Node

var _pass: int = 0
var _fail: int = 0

var _catches_before: int = 0
var _harvests_before: int = 0
var _dice_played_before: int = 0


func _initialize() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	if _done:
		return false
	_frame += 1
	_stage_frame += 1
	_step()
	return false


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _step() -> void:
	match _stage:
		"boot":
			if _stage_frame >= 25:
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame == 1:
				_world = _main.get_node_or_null("World")
				_panel = _main.get_node_or_null("MinigamePanel")
				_gs = root.get_node_or_null("GameState")
			if _stage_frame >= 6:
				_check_entry()
				_next("panel")
		"panel":
			if _stage_frame == 1:
				_main.call("_open_minigame", "fishing")
			if _stage_frame >= 5:
				_check("副玩法面板打开可见", bool(_panel.call("is_open")))
				_check("默认页为钓鱼", str(_panel.call("active_kind")) == "fishing")
				_check("面板进程模式 ALWAYS", int(_panel.process_mode) == Node.PROCESS_MODE_ALWAYS)
				_check("钓鱼内面板已挂载", _panel.get("_panels").has("fishing"))
				_check("种田内面板已挂载", _panel.get("_panels").has("farming"))
				_check("骰海内面板已挂载", _panel.get("_panels").has("dice"))
				_check_locale_keys()
				_next("fishing")
		"fishing":
			if _stage_frame == 1:
				_run_fishing()
			if _stage_frame >= 4:
				_next("farming")
		"farming":
			if _stage_frame == 1:
				_run_farming()
			if _stage_frame >= 4:
				_next("dice")
		"dice":
			if _stage_frame == 1:
				_run_dice()
			if _stage_frame >= 4:
				_next("save")
		"save":
			if _stage_frame == 1:
				_run_save_roundtrip()
			if _stage_frame >= 4:
				_run_old_save_tolerance()
				_next("close")
		"close":
			if _stage_frame == 1:
				_main.call("_close_minigame")
			if _stage_frame >= 5:
				_check("关闭后回到世界状态", int(_main.get("_state")) == 1)
				_check("面板已关闭", not bool(_panel.call("is_open")))
				_done = true
				_finish()


# ============================================================ 入口 / 本地化

func _check_entry() -> void:
	_check("世界节点存在", _world != null)
	_check("副玩法面板节点存在", _panel != null)
	if _world == null:
		return
	var interactables: Array = _world.get("_interactables")
	var kinds: Array = []
	for entry in interactables:
		if str(entry.get("kind", "")) == "minigame":
			kinds.append(str(entry.get("minigame", "")))
	_check("注册三个世界副玩法交互点", kinds.size() == 3)
	_check("钓鱼入口存在", kinds.has("fishing"))
	_check("种田入口存在", kinds.has("farming"))
	_check("骰桌入口存在", kinds.has("dice"))
	var sys_panel: Node = _main.get("_panel")
	_check("系统面板节点存在", sys_panel != null)
	if sys_panel != null:
		_check("系统面板含副玩法入口信号", sys_panel.has_signal("minigame_open_requested"))


func _check_locale_keys() -> void:
	var dt: Node = root.get_node_or_null("DataTables")
	if dt == null:
		_check("DataTables 自动加载存在", false)
		return
	var keys: Array = [
		"mg.hub.title", "mg.hub.close", "mg.hub.fishing", "mg.hub.farming", "mg.hub.dice",
		"mg.fishing.cast", "mg.fishing.hook", "mg.fishing.reel_hold", "mg.fishing.tension",
		"mg.farming.plant", "mg.farming.water", "mg.farming.advance", "mg.farming.harvest",
		"mg.dice.bid", "mg.dice.challenge", "mg.dice.win", "mg.dice.lose",
	]
	var missing: Array = []
	for k in keys:
		if str(dt.call("t", k, "")) == "":
			missing.append(k)
	_check("副玩法本地化键齐全（缺 %d）" % missing.size(), missing.is_empty())


# ============================================================ 钓鱼

func _run_fishing() -> void:
	var hub: RefCounted = _gs.get("minigame_hub")
	_check("中枢已随 GameState 构造", hub != null)
	if hub == null:
		return
	var fh: RefCounted = hub.get_fishing()
	_catches_before = int(hub.get_stats().get("catches", 0))

	# 成功路径：抛竿 → 等咬钩 → 起竿 → 拉扯收线至钓起
	fh.start_cast("")
	var phase := "waiting"
	for i in range(80):
		var st: Dictionary = fh.tick(0.1)
		phase = str(st.get("phase", "waiting"))
		if phase == "bite" or phase == "escaped":
			break
	_check("咬钩进入起竿窗口", phase == "bite")
	if phase != "bite":
		return
	_check("起竿成功", bool(fh.hook_fish()))
	for i in range(160):
		var st: Dictionary = fh.get_state()
		phase = str(st.get("phase", "hooked"))
		if phase in ["caught", "escaped"]:
			break
		fh.set_reeling(not bool(st.get("is_struggling", false)))
		fh.tick(0.08)
	var end: Dictionary = fh.get_state()
	_check("拉扯后钓起入护", str(end.get("phase", "")) == "caught")
	if str(end.get("phase", "")) != "caught":
		return
	var last: Dictionary = end.get("last_catch", {})
	var applied: Dictionary = hub.grant_fishing_catch({"ok": true, "result": last})
	_check("鱼获入账计数 +1", int(hub.get_stats().get("catches", 0)) == _catches_before + 1)
	_check("鱼获非空", str(applied.get("fish_id", "")) != "")
	var qty := int(applied.get("qty", 1))
	_check("鱼获数量入库 ≥1", qty >= 1)

	# 失败路径：咬钩不起竿，错过窗口脱钩，不发奖励
	fh.start_cast("")
	for i in range(80):
		var st: Dictionary = fh.tick(0.1)
		if str(st.get("phase", "")) == "bite":
			break
	for i in range(80):
		var st: Dictionary = fh.tick(0.1)
		if str(st.get("phase", "")) == "escaped":
			break
	var esc: Dictionary = fh.get_state()
	_check("错过窗口脱钩", str(esc.get("phase", "")) == "escaped")
	_check("脱钩原因为错过咬钩", str(esc.get("escape_reason", "")) == "missed_bite")
	hub.grant_fishing_catch({"ok": false, "result": {"reason": str(esc.get("escape_reason", ""))}})
	_check("脱钩不增加渔获计数", int(hub.get_stats().get("catches", 0)) == _catches_before + 1)


# ============================================================ 种田

func _run_farming() -> void:
	var hub: RefCounted = _gs.get("minigame_hub")
	if hub == null:
		return
	var fm: RefCounted = hub.get_farming()
	_harvests_before = int(hub.get_stats().get("harvests", 0))

	var seeds: Dictionary = fm.get_seeds()
	var crop := ""
	for c in seeds.keys():
		if int(seeds[c]) > 0:
			crop = str(c)
			break
	_check("新档有可播种子", crop != "")
	if crop == "":
		return

	var plot0: Dictionary = fm.get_plot(0)
	_check("首块地初始为空", str(plot0.get("crop_id", "")) == "")

	var planted: Dictionary = fm.plant(0, crop, 1)
	_check("播种成功", bool(planted.get("ok", false)))
	var watered: Dictionary = fm.water(0)
	_check("浇水成功", bool(watered.get("ok", false)))
	var need := int(fm.required_days(0))
	_check("生长天数 ≥1", need >= 1)
	fm.advance_day(need)
	var ready_plot: Dictionary = fm.get_plot(0)
	_check("歇一日后作物成熟", bool(ready_plot.get("ready", false)))

	var hres: Dictionary = fm.harvest(0)
	_check("收获成功", bool(hres.get("ok", false)))
	if not bool(hres.get("ok", false)):
		return
	var yield_qty := int(hres.get("yield_qty", 1))
	var applied: Dictionary = hub.grant_harvest(hres)
	_check("收获入库计数 +1", int(hub.get_stats().get("harvests", 0)) == _harvests_before + 1)
	var mats: Dictionary = _gs.materials
	_check("作物入材料库存", int(mats.get(crop, 0)) >= yield_qty)
	_check("入账条目含作物", applied.get("items", {}).has(crop))


# ============================================================ 酒令大话骰

func _run_dice() -> void:
	var hub: RefCounted = _gs.get("minigame_hub")
	if hub == null:
		return
	var dc: RefCounted = hub.get_dice()
	_dice_played_before = int(hub.get_stats().get("dice_played", 0))

	dc.set_player_coins(100)
	var npcs: Array = dc.get_npc_table()
	_check("存在骰桌对手", npcs.size() > 0)
	if npcs.is_empty():
		return
	var npc_id := str(npcs[0].get("npc_id", ""))
	var match: Dictionary = dc.start_match(npc_id, 10, "zhai")
	_check("开局成功", bool(match.get("ok", false)))
	if not bool(match.get("ok", false)):
		return

	var bid: Dictionary = dc.make_bid(true, 2, 3)
	_check("玩家喊价成功", bool(bid.get("ok", false)))
	if not bool(bid.get("ok", false)):
		return
	var res: Dictionary = dc.challenge(false)
	_check("NPC 开盅结算", bool(res.get("ok", false)))
	if not bool(res.get("ok", false)):
		return

	var winner := str(res.get("winner", ""))
	_check("结算有胜负方", winner in ["player", "npc"])
	hub.settle_dice(res)
	var stats: Dictionary = hub.get_stats()
	_check("骰局计入对局数", int(stats.get("dice_played", 0)) == _dice_played_before + 1)
	var decided := int(stats.get("dice_wins", 0)) + int(stats.get("dice_losses", 0))
	_check("胜负合计与对局数一致", decided == _dice_played_before + 1)
	var money := int(_gs.flags.get("money", 0))
	_check("浮生钱不为负", money >= 0)
	var coins := int(dc.get_player_coins())
	_check("骰池余额不为负", coins >= 0)


# ============================================================ 存档往返 / 旧档容错

func _run_save_roundtrip() -> void:
	var hub: RefCounted = _gs.get("minigame_hub")
	if hub == null:
		return
	var dict: Dictionary = hub.to_dict()
	_check("存档含钓鱼段", dict.has("fishing"))
	_check("存档含种田段", dict.has("farming"))
	_check("存档含骰局段", dict.has("dice"))
	_check("存档含统计段", dict.has("stats"))

	var fresh: RefCounted = MinigameHub.new()
	fresh.setup(null)
	fresh.from_dict(dict)

	var fm: RefCounted = fresh.get_farming()
	_check("往返后地块数恢复", int(fm.get_state().get("plot_count", 0)) == 6)
	var fh: RefCounted = fresh.get_fishing()
	_check("往返后钓鱼实例可查状态", fh.get_state().has("phase"))
	var dc: RefCounted = fresh.get_dice()
	_check("往返后骰池余额恢复", int(dc.get_player_coins()) == int(hub.get_dice().get_player_coins()))
	var s0: Dictionary = hub.get_stats()
	var s1: Dictionary = fresh.get_stats()
	_check("往返后渔获计数恢复", int(s1.get("catches", 0)) == int(s0.get("catches", 0)))
	_check("往返后收成计数恢复", int(s1.get("harvests", 0)) == int(s0.get("harvests", 0)))
	_check("往返后骰局计数恢复", int(s1.get("dice_played", 0)) == int(s0.get("dice_played", 0)))

	# 与 GameState 层往返联动
	var gs_dict: Dictionary = _gs.to_dict()
	_check("GameState 存档带 minigames 段", gs_dict.has("minigames"))
	# 直接用中枢再读一次残缺档，验证 GameState.from_dict 调用口径不崩
	var mirror: RefCounted = MinigameHub.new()
	mirror.setup(null)
	mirror.from_dict(gs_dict.get("minigames", {}))
	_check("从 GameState 存档段恢复中枢", int(mirror.get_stats().get("catches", -1)) >= 0)


func _run_old_save_tolerance() -> void:
	var t: RefCounted = MinigameHub.new()
	t.setup(null)
	# 空档
	t.from_dict({})
	_check("空档不崩且统计归零", int(t.get_stats().get("catches", -1)) == 0)
	# 坏类型字段：字符串 / 数字 / 空字典混入，不抛异常
	t.from_dict({"fishing": "bad", "farming": 1, "dice": [], "stats": 3, "catalog": {}})
	_check("坏类型字段容错不崩", int(t.get_stats().get("harvests", -1)) == 0)
	var fm: RefCounted = t.get_farming()
	_check("容错后种田实例可用", fm.get_state().has("plot_count"))


# ============================================================ 收尾

func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
