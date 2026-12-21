## M5 副玩法中枢：持有钓鱼 / 种田 / 酒令大话骰三个 EXT-03 实例，
## 负责奖励入账（浮生钱、材料 / 鱼获计数）、跨局统计与存档往返。
## 纯逻辑层，不挂节点；由 GameState 构造并随存档序列化。
extends RefCounted

const Fishing = preload("res://scripts/minigames/fishing.gd")
const Farming = preload("res://scripts/minigames/farming.gd")
const Dice = preload("res://scripts/minigames/liar_dice.gd")
const MiniUtil = preload("res://scripts/minigames/minigame_rng.gd")

## 新档下发的新手种子：crop_id -> 数量
const STARTER_SEEDS: Dictionary = {
	"jiu_zao": 3,
	"dao_sui": 3,
	"zhu_xie": 3,
	"xiang_hui": 3,
}

var fishing: RefCounted
var farming: RefCounted
var dice: RefCounted
var stats: Dictionary = {}
var game_state: Node = null


func setup(gs: Node) -> void:
	game_state = gs
	fishing = Fishing.new(true, 7)
	farming = Farming.new(true, 6)
	dice = Dice.new(true, 13)
	_reset_stats()
	_grant_starter_seeds()


func get_fishing() -> RefCounted:
	return fishing


func get_farming() -> RefCounted:
	return farming


func get_dice() -> RefCounted:
	return dice


func get_stats() -> Dictionary:
	return stats.duplicate(true)


# ============================================================ 奖励入账

## 钓鱼入账：鱼获计数进虚拟库存，浮生钱进 flags.money；图鉴去重。
func grant_fishing_catch(catch_result: Dictionary) -> Dictionary:
	var applied: Dictionary = {"fish_id": "", "currency": 0, "qty": 0}
	if not bool(catch_result.get("ok", false)):
		return applied
	var res: Variant = catch_result.get("result", catch_result)
	if not (res is Dictionary):
		return applied
	var fish_id := str((res as Dictionary).get("fish_id", ""))
	applied["fish_id"] = fish_id
	var qty := MiniUtil.to_int((res as Dictionary).get("qty", (res as Dictionary).get("reward_qty", 1)), 1)
	applied["qty"] = qty
	if fish_id != "":
		stats["catches"] = MiniUtil.to_int(stats.get("catches", 0), 0) + 1
		var catalog: Variant = stats.get("catalog", [])
		var list: Array = []
		if catalog is Array:
			list = (catalog as Array)
		if not list.has(fish_id):
			list.append(fish_id)
		stats["catalog"] = list
		_add_material(fish_id, qty)
	var money := MiniUtil.to_int((res as Dictionary).get("currency", (res as Dictionary).get("currency_reward", 0)), 0)
	if money > 0:
		_add_money(money)
		applied["currency"] = money
	return applied


## 种田入账：收获作物进材料库存，收成次数 +1。
func grant_harvest(harvest: Dictionary) -> Dictionary:
	var applied: Dictionary = {"items": {}, "count": 0}
	if not bool(harvest.get("ok", false)):
		return applied
	var items: Variant = harvest.get("items", {})
	if items is Dictionary:
		for crop_id in (items as Dictionary).keys():
			var qty := MiniUtil.to_int((items as Dictionary)[crop_id], 0)
			if qty > 0:
				_add_material(str(crop_id), qty)
				applied["items"][str(crop_id)] = qty
	stats["harvests"] = MiniUtil.to_int(stats.get("harvests", 0), 0) + 1
	applied["count"] = MiniUtil.to_int(stats["harvests"], 0)
	return applied


## 骰局结算：coin_delta 回冲浮生钱（不为负），更新胜负 / 连赢 / 局数统计。
func settle_dice(result: Dictionary) -> Dictionary:
	var applied: Dictionary = {"coin_delta": 0, "money_after": _money(), "winner": ""}
	if not bool(result.get("ok", false)):
		return applied
	var winner := str(result.get("winner", ""))
	applied["winner"] = winner
	if winner != "":
		stats["dice_played"] = MiniUtil.to_int(stats.get("dice_played", 0), 0) + 1
		if winner == "player":
			stats["dice_wins"] = MiniUtil.to_int(stats.get("dice_wins", 0), 0) + 1
			stats["dice_streak"] = MiniUtil.to_int(stats.get("dice_streak", 0), 0) + 1
		else:
			stats["dice_losses"] = MiniUtil.to_int(stats.get("dice_losses", 0), 0) + 1
			stats["dice_streak"] = 0
	var delta := MiniUtil.to_int(result.get("coin_delta", 0), 0)
	if delta != 0:
		_apply_money_delta(delta)
		applied["coin_delta"] = delta
	applied["money_after"] = _money()
	return applied


# ============================================================ 存档往返

func to_dict() -> Dictionary:
	return {
		"fishing": fishing.to_dict(),
		"farming": farming.to_dict(),
		"dice": dice.to_dict(),
		"stats": stats.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	var f: Variant = data.get("fishing", {})
	if f is Dictionary:
		fishing.from_dict(f as Dictionary)
	var fm: Variant = data.get("farming", {})
	if fm is Dictionary:
		farming.from_dict(fm as Dictionary)
	var dc: Variant = data.get("dice", {})
	if dc is Dictionary:
		dice.from_dict(dc as Dictionary)
	var st: Variant = data.get("stats", {})
	if st is Dictionary:
		var sd: Dictionary = st as Dictionary
		stats["catches"] = MiniUtil.to_int(sd.get("catches", stats["catches"]), stats["catches"])
		var catalog: Variant = sd.get("catalog", [])
		if catalog is Array:
			stats["catalog"] = (catalog as Array).duplicate()
		else:
			stats["catalog"] = []
		stats["harvests"] = MiniUtil.to_int(sd.get("harvests", stats["harvests"]), stats["harvests"])
		stats["dice_wins"] = MiniUtil.to_int(sd.get("dice_wins", stats["dice_wins"]), stats["dice_wins"])
		stats["dice_losses"] = MiniUtil.to_int(sd.get("dice_losses", stats["dice_losses"]), stats["dice_losses"])
		stats["dice_streak"] = MiniUtil.to_int(sd.get("dice_streak", stats["dice_streak"]), stats["dice_streak"])
		stats["dice_played"] = MiniUtil.to_int(sd.get("dice_played", stats["dice_played"]), stats["dice_played"])


func reset() -> void:
	fishing = Fishing.new(true, 7)
	farming = Farming.new(true, 6)
	dice = Dice.new(true, 13)
	_reset_stats()
	_grant_starter_seeds()


# ============================================================ 内部

func _reset_stats() -> void:
	stats = {
		"catches": 0,
		"catalog": [],
		"harvests": 0,
		"dice_wins": 0,
		"dice_losses": 0,
		"dice_streak": 0,
		"dice_played": 0,
	}


func _grant_starter_seeds() -> void:
	for crop_id in STARTER_SEEDS.keys():
		farming.add_seeds(str(crop_id), MiniUtil.to_int(STARTER_SEEDS[crop_id], 0))


func _money() -> int:
	if game_state == null:
		return 0
	return MiniUtil.to_int(game_state.flags.get("money", 0), 0)


func _add_money(n: int) -> void:
	if game_state == null or n <= 0:
		return
	game_state.flags["money"] = _money() + n


func _apply_money_delta(delta: int) -> void:
	if game_state == null:
		return
	game_state.flags["money"] = maxi(0, _money() + delta)


func _add_material(id: String, qty: int) -> void:
	if game_state == null or id == "" or qty <= 0:
		return
	game_state.materials[id] = MiniUtil.to_int(game_state.materials.get(id, 0), 0) + qty
