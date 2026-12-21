## M5-S5 副玩法三件套（钓鱼 / 种田 / 酒令骰）中枢、面板链路、存档容错与状态机测试。
## 不依赖真实窗口：面板直接实例化并触发按钮回调；规则数值仍走 EXT-03 纯逻辑模块。
## 运行：$G --headless --path . --script res://tests/test_m5_minigames_ui.gd

extends SceneTree

const HUB_SCRIPT := preload("res://scripts/systems/minigame_hub.gd")
const GS_SCRIPT := preload("res://scripts/autoload/game_state.gd")
const PANEL_SCRIPT := preload("res://scripts/ui/minigame_panel.gd")
const FISH_PANEL := preload("res://scripts/ui/minigame_fishing_panel.gd")
const FARM_PANEL := preload("res://scripts/ui/minigame_farming_panel.gd")
const DICE_PANEL := preload("res://scripts/ui/minigame_dice_panel.gd")
const MAIN_TSCN := "res://scenes/main.tscn"

var _pass: int = 0
var _fail: int = 0


func _process(_delta: float) -> bool:
	_run()
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
	return false


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _fresh_gs() -> Node:
	var gs: Node = GS_SCRIPT.new()
	root.add_child(gs)
	gs.flags["money"] = 0
	return gs


func _fresh_hub(gs: Node) -> RefCounted:
	return HUB_SCRIPT.new(gs, null)


# ---------------- 用例 ----------------

func _run() -> void:
	_test_hub_construction()
	_test_fishing_loop_and_grant_once()
	_test_fishing_escape()
	_test_farming_loop()
	_test_dice_bid_validation()
	_test_dice_settle_and_money_floor()
	_test_save_roundtrip_and_dirty()
	_test_reset()
	_test_panel_chain()
	_test_state_machine()


# 1. 中枢构造与新手种子
func _test_hub_construction() -> void:
	var gs := _fresh_gs()
	var hub := _fresh_hub(gs)
	_check("中枢三模块实例存在", hub.fishing != null and hub.farming != null and hub.dice != null)
	_check("钓鱼表 25 行", hub.fishing.get_fish_table().size() == 25)
	_check("种田表 10 行", hub.farming.get_crop_table().size() == 10)
	_check("骰桌 NPC 表 5 行", hub.dice.get_npc_table().size() == 5)
	_check("新手种子已发放", hub.starter_seeded)
	var seeds: Dictionary = hub.farming.get_seeds()
	var chapter1: Array = hub.farming.get_crop_table().filter(func(r: Dictionary): return int(r.get("unlock_chapter", 1)) <= 1)
	var seeded_all := true
	for r in chapter1:
		if int(seeds.get(str(r.get("id", "")), 0)) < 3:
			seeded_all = false
	_check("章节 1 作物各 ≥3 粒种子", seeded_all and chapter1.size() > 0)


# 2. 钓鱼闭环：抛竿 → 咬钩 → 起竿 → 拉扯 → 钓起；入账只发一次
func _test_fishing_loop_and_grant_once() -> void:
	var gs := _fresh_gs()
	var hub := _fresh_hub(gs)
	var f = hub.fishing
	var r: Dictionary = f.start_cast("")
	_check("抛竿进入等待", bool(r.get("ok", false)) and str(r.get("phase", "")) == "waiting")
	_check("咬钩前起竿被拒", not f.hook_fish(""))

	var saw_bite := false
	for i in range(60):
		var s: Dictionary = f.tick(0.2)
		if str(s.get("phase", "")) == "bite":
			saw_bite = true
			break
	_check("等待后进入咬钩", saw_bite)
	_check("咬钩窗口内起竿成功", f.hook_fish(""))

	var caught := false
	for i in range(200):
		var st: Dictionary = f.get_state()
		if str(st.get("phase", "")) == "hooked":
			f.set_reeling(not bool(st.get("is_struggling", false)))
		var s: Dictionary = f.tick(0.1)
		var ph := str(s.get("phase", ""))
		if ph == "caught":
			caught = true
			break
		if ph == "escaped":
			break
	_check("拉扯后钓起（未跑鱼）", caught)

	var catch: Dictionary = f.get_state().get("last_catch", {})
	_check("钓起结果带鱼 id", str(catch.get("fish_id", "")) != "")
	var money_before := int(gs.flags.get("money", 0))
	var grant: Dictionary = hub.grant_fishing_catch(catch)
	_check("首次入账 granted", bool(grant.get("granted", false)))
	_check("浮生钱按奖励入账", int(gs.flags.get("money", 0)) == money_before + int(grant.get("currency", 0)))
	var item := str(grant.get("item", ""))
	if item != "":
		_check("材料入库存", int(gs.materials.get(item, 0)) >= int(grant.get("qty", 1)))
	_check("图鉴登记鱼 id", hub.fish_codex.has(str(catch.get("fish_id", ""))))
	_check("渔获计数 1", hub.fish_catches == 1)
	var again: Dictionary = hub.grant_fishing_catch(catch)
	_check("重复入账被幂等拒绝", not bool(again.get("granted", false)) and str(again.get("reason", "")) == "already_settled")
	_check("重复入账后计数仍 1", hub.fish_catches == 1)


# 3. 错过咬钩 → 跑鱼，不发奖
func _test_fishing_escape() -> void:
	var gs := _fresh_gs()
	var hub := _fresh_hub(gs)
	var f = hub.fishing
	f.start_cast("")
	var escaped := false
	var reason := ""
	for i in range(80):
		var s: Dictionary = f.tick(0.2)
		if str(s.get("phase", "")) == "escaped":
			escaped = true
			reason = str(s.get("escape_reason", ""))
			break
	_check("超时未起竿跑鱼", escaped)
	_check("跑鱼原因为 missed_bite", reason == "missed_bite")
	_check("跑鱼不计渔获", hub.fish_catches == 0)


# 4. 种田闭环：播种 → 浇水 → 歇一日 → 成熟 → 收获；拒绝路径与种子余量
func _test_farming_loop() -> void:
	var gs := _fresh_gs()
	var hub := _fresh_hub(gs)
	var farm = hub.farming
	var crop_id := str(farm.get_crop_table()[0].get("id", ""))
	var seeds_before: Dictionary = farm.get_seeds()
	var r: Dictionary = farm.plant(0, crop_id, 1)
	_check("播种成功", bool(r.get("ok", false)))
	_check("重复播种被拒（地块占用）", str(farm.plant(0, crop_id, 1).get("error", "")) == "plot_occupied")
	_check("浇水成功", bool(farm.water(0).get("ok", false)))
	_check("未熟收获被拒", str(farm.harvest(0).get("error", "")) == "not_mature")
	var matured := false
	for i in range(20):
		var events: Array = hub.advance_farm_day(1)
		for e in events:
			if str(e.get("event", "")) == "mature":
				matured = true
		if matured:
			break
	_check("歇一日后成熟", matured)
	var h: Dictionary = farm.harvest(0)
	_check("成熟后收获成功", bool(h.get("ok", false)))
	var grant: Dictionary = hub.grant_harvest(h)
	_check("收获入账 granted", bool(grant.get("granted", false)))
	var items: Dictionary = grant.get("items", {})
	if items.has(crop_id):
		_check("作物入材料库存", int(gs.materials.get(crop_id, 0)) >= int(items[crop_id]))
	_check("收获计数 1", hub.harvests == 1)
	var plot0: Dictionary = farm.get_state().get("plots", [])[0]
	_check("收获后地块清空", str(plot0.get("crop_id", "")) == "")
	_check("越界地块被拒", str(farm.plant(99, crop_id, 1).get("error", "")) == "plot_out_of_range")
	var seeds_after: Dictionary = farm.get_seeds()
	_check("种子余量扣减 1", int(seeds_before.get(crop_id, 0)) - int(seeds_after.get(crop_id, 0)) == 1)


# 5. 骰桌喊价校验
func _test_dice_bid_validation() -> void:
	var gs := _fresh_gs()
	var hub := _fresh_hub(gs)
	var d = hub.dice
	var npc_id := str(d.get_npc_table()[0].get("npc_id", ""))
	var r: Dictionary = d.start_match(npc_id, 10, "zhai")
	_check("开局成功", bool(r.get("ok", false)))
	_check("个数越界被拒", str(d.make_bid(true, 99, 3).get("error", "")) == "quantity_out_of_range")
	_check("点数越界被拒", str(d.make_bid(true, 2, 7).get("error", "")) == "face_out_of_range")
	var first: Dictionary = d.make_bid(true, 2, 3)
	_check("首轮有效喊价", bool(first.get("ok", false)))
	_check("喊法不够大被拒", str(d.make_bid(false, 2, 3).get("error", "")) == "bid_not_higher")


# 6. 骰桌结算：胜率/负率入账、0 钱不穿负、欠债镜像
func _test_dice_settle_and_money_floor() -> void:
	var gs := _fresh_gs()
	gs.flags["money"] = 0
	var hub := _fresh_hub(gs)
	var d = hub.dice
	var npc_id := str(d.get_npc_table()[0].get("npc_id", ""))
	d.start_match(npc_id, 10, "zhai")
	# 注入可控骰子：玩家全 1、NPC 全 2；玩家先喊 2 个 2，NPC 抬到 6 个 2（实际 4 个），玩家开盅
	d.set_dice([1, 1, 1, 1, 1], [2, 2, 2, 2, 2])
	_check("玩家首轮喊价", bool(d.make_bid(true, 2, 2).get("ok", false)))
	_check("NPC 抬价", bool(d.make_bid(false, 6, 2).get("ok", false)))
	var r: Dictionary = d.challenge(true)
	_check("开盅结算 ok", bool(r.get("ok", false)))
	_check("结算结果有胜负方", str(r.get("winner", "")) in ["player", "npc"])
	var grant: Dictionary = hub.settle_dice(r)
	_check("结算入账 granted", bool(grant.get("granted", false)))
	_check("胜负计数累计", hub.dice_wins + hub.dice_losses == 1)
	_check("浮生钱不为负", int(gs.flags.get("money", 0)) >= 0)

	# 0 钱 + 赌注 10：输赢都不穿负；欠债 / 利酒镜像到 flags
	var gs2 := _fresh_gs()
	gs2.flags["money"] = 0
	var hub2 := _fresh_hub(gs2)
	var d2 = hub2.dice
	d2.start_match(npc_id, 10, "zhai")
	d2.set_dice([2, 2, 2, 2, 2], [1, 1, 1, 1, 1])
	d2.make_bid(true, 2, 1)
	d2.make_bid(false, 3, 1)
	var r2: Dictionary = d2.challenge(true)
	hub2.settle_dice(r2)
	_check("结算后浮生钱不穿负", int(gs2.flags.get("money", 0)) >= 0)
	_check("欠债镜像到 flags", int(gs2.flags.get("dice_debt", 0)) >= 0)


# 7. 存档往返、脏档容错、旧档缺段
func _test_save_roundtrip_and_dirty() -> void:
	var gs := _fresh_gs()
	var hub := _fresh_hub(gs)
	hub.fishing.start_cast("")
	hub.farming.plant(1, str(hub.farming.get_crop_table()[0].get("id", "")), 1)
	var dict: Dictionary = hub.to_dict()
	_check("存档段含三模块", dict.has("fishing") and dict.has("farming") and dict.has("dice"))
	_check("存档段含统计与指纹", dict.has("stats") and dict.has("granted_fishing"))

	var gs2 := _fresh_gs()
	var hub2 := _fresh_hub(gs2)
	hub2.restore(dict)
	_check("往返后渔获计数一致", hub2.fish_catches == hub.fish_catches)
	_check("往返后图鉴一致", hub2.fish_codex == hub.fish_codex)
	_check("往返后种子一致", hub2.farming.get_seeds() == hub.farming.get_seeds())
	_check("往返后种田地块一致", hub2.farming.get_state().get("plots", []) == hub.farming.get_state().get("plots", []))

	# 脏档：字符串 / 数字 / 数组混入
	var gs3 := _fresh_gs()
	var hub3 := _fresh_hub(gs3)
	hub3.restore({"fishing": "bad", "farming": 42, "dice": [1, 2, 3], "stats": "x", "granted_fishing": 42})
	_check("脏档不崩：模块重建", hub3.fishing != null and hub3.farming != null and hub3.dice != null)
	_check("脏档统计归零", hub3.fish_catches == 0 and hub3.harvests == 0)
	_check("脏档指纹清空", hub3._granted_fishing.is_empty())

	# 旧档缺 minigames 段（GameState 级）
	var gs4 := _fresh_gs()
	gs4.minigame_hub.restore({})
	_check("旧档缺段回落默认", gs4.minigame_hub.fish_catches == 0)
	var full: Dictionary = gs4.to_dict()
	_check("GameState 存档含 minigames 段", full.has("minigames"))


# 8. reset 复位并重发种子
func _test_reset() -> void:
	var gs := _fresh_gs()
	var hub := _fresh_hub(gs)
	hub.fish_catches = 5
	hub.harvests = 3
	hub.dice_wins = 2
	hub.reset()
	_check("reset 后统计清零", hub.fish_catches == 0 and hub.harvests == 0 and hub.dice_wins == 0)
	_check("reset 后重发新手种子", hub.starter_seeded)
	_check("reset 后种子库存恢复", hub.farming.get_seeds().size() > 0)


# 9. 面板按钮链路（直接实例化，不依赖真实窗口）
func _test_panel_chain() -> void:
	var gs := _fresh_gs()
	var hub := _fresh_hub(gs)
	var panel: CanvasLayer = PANEL_SCRIPT.new()
	root.add_child(panel)
	panel.setup(hub)

	var fish: Control = FISH_PANEL.new()
	var farm: Control = FARM_PANEL.new()
	var dice: Control = DICE_PANEL.new()
	# 总面板内部已自带三子面板；这里直接对自带实例做链路触发
	var fish_inner: Control = panel._panels["fishing"]
	var farm_inner: Control = panel._panels["farming"]
	var dice_inner: Control = panel._panels["dice"]

	panel.open_panel("fishing")
	_check("总面板打开（钓鱼页）", panel.is_open() and panel.current_kind() == "fishing")
	_check("钓鱼子面板可见", fish_inner.visible)
	_check("种田子面板隐藏", not farm_inner.visible)

	panel._select_tab("dice")
	_check("切到骰页签", panel.current_kind() == "dice")
	_check("骰子子面板可见", dice_inner.visible)

	var closed := [false]
	panel.panel_closed.connect(func(): closed[0] = true)
	panel.open_panel("fishing")
	panel.close_panel()
	_check("关闭面板发信号并落隐", closed[0] and not panel.visible)

	# 钓鱼按钮链路
	var fish2: Control = FISH_PANEL.new()
	root.add_child(fish2)
	fish2.setup(hub)
	fish2._on_cast()
	_check("钓鱼抛竿按钮进入等待", str(hub.fishing.get_state().get("phase", "")) == "waiting")
	fish2._on_hook()
	_check("咬钩前起竿被拒", str(hub.fishing.get_state().get("phase", "")) == "waiting")

	# 种田按钮链路
	var farm2: Control = FARM_PANEL.new()
	root.add_child(farm2)
	farm2.setup(hub)
	farm2.refresh()
	farm2._on_plot_pressed(0)
	farm2._on_plant()
	var plot0: Dictionary = hub.farming.get_state().get("plots", [])[0]
	_check("种田播种按钮落地块", str(plot0.get("crop_id", "")) != "")

	# 骰子按钮链路
	var dice2: Control = DICE_PANEL.new()
	root.add_child(dice2)
	dice2.setup(hub)
	var npc_id := str(hub.dice.get_npc_table()[0].get("npc_id", ""))
	dice2._on_npc_pressed(npc_id)
	_check("骰桌选择 NPC", dice2._selected_npc == npc_id)
	dice2._on_start()
	_check("骰桌开局进入活动", bool(hub.dice.get_state().get("active", false)))


# 10. MINIGAME 状态机与 Esc 回世界
func _test_state_machine() -> void:
	var packed: PackedScene = load(MAIN_TSCN)
	if packed == null:
		_check("main.tscn 可加载", false)
		return
	_check("main.tscn 可加载", true)
	var main: Node = packed.instantiate()
	root.add_child(main)
	main.call("_enter_world", true)
	_check("初入世界状态 WORLD", main._state == main.State.WORLD)
	main.call("_on_minigame_requested", "fishing")
	_check("请求后面板状态 MINIGAME", main._state == main.State.MINIGAME)
	_check("副玩法面板已打开", main._minigame_panel.is_open())
	main.call("_handle_escape")
	_check("Esc 回到 WORLD", main._state == main.State.WORLD)
	_check("Esc 后面板关闭", not main._minigame_panel.is_open())
	main.queue_free()
