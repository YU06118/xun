## 副玩法中枢（M5-S5）
## 持有钓鱼 / 种田 / 酒令大话骰三个 EXT-03 纯逻辑模块实例，负责：
## 奖励入账（浮生钱入 flags["money"]、食材/材料入 materials、酒方入 known_recipes、图鉴去重登记）、
## 累计统计、幂等结算（同一结果指纹只入账一次）、存档往返容错、新档发放新手种子。
## 规则数值一律读三个模块与 CSV，本脚本不算概率、不写死玩法数值。

extends RefCounted
class_name MinigameHub

const Fishing = preload("res://scripts/minigames/fishing.gd")
const Farming = preload("res://scripts/minigames/farming.gd")
const Dice = preload("res://scripts/minigames/liar_dice.gd")

## 已结算指纹上限，避免旧存档无限膨胀
const GRANTED_CAP: int = 256

## 新手种子：章节 1 作物各 5 粒
const STARTER_SEED_QTY: int = 5

## 副玩法成就稳定 ID（与 data/legacy/achievements.csv 对齐）
const ACH_DICE_STREAK: String = "ach_12"
const ACH_BORROW: String = "ach_13"
const ACH_FISH_CODEX: String = "ach_40"
const ACH_FARM_HARVEST: String = "ach_41"

var fishing: RefCounted = null
var farming: RefCounted = null
var dice: RefCounted = null

# ---- 累计统计（随存档往返）----
var fish_catches: int = 0
var fish_codex: Array = []
var harvests: int = 0
var dice_wins: int = 0
var dice_losses: int = 0
var dice_borrows: int = 0
## 当前连赢场次（负场清零），供 ach_12「酒令骰连赢 5 把」判定
var dice_streak: int = 0
var starter_seeded: bool = false

# ---- 幂等结算指纹 ----
var _granted_fishing: Array = []
var _granted_harvest: Array = []
var _granted_dice: Array = []
## 指纹自增序号：同参数的两次独立渔获/收成/对局不被误判重复入账
var _grant_seq: int = 0

var _gs = null
var _dt = null


func _init(gs = null, dt = null) -> void:
	_gs = gs
	_dt = dt
	fishing = Fishing.new(true, 0)
	farming = Farming.new(true, 6)
	dice = Dice.new(true, 0)
	seed_starter()


func setup(gs, dt) -> void:
	_gs = gs
	_dt = dt


# ---- 新手种子（新档 / reset / 旧档迁移补发；章节 1 作物各 5 粒，已有库存只补齐不清零）----
func seed_starter() -> void:
	if starter_seeded:
		return
	var seeds: Dictionary = farming.get_seeds()
	for row in farming.get_crop_table():
		if int(row.get("unlock_chapter", 1)) <= 1:
			var id := str(row.get("id", ""))
			if _int(seeds.get(id, 0)) < STARTER_SEED_QTY:
				farming.set_seed_stock(id, STARTER_SEED_QTY)
	starter_seeded = true


# ---- 钓鱼入账 ----
## catch 为 fishing._last_catch 结构；返回 {granted: bool, reason: String, ...}。
## 同一指纹重复调用只入账一次（幂等护栏，面板层另有单次触发防护）。
func grant_fishing_catch(catch: Dictionary) -> Dictionary:
	if catch.is_empty():
		return {"granted": false, "reason": "empty_catch"}
	var fp := _fingerprint([
		str(catch.get("fish_id", "")),
		str(catch.get("weight", 0.0)),
		str(catch.get("qty", 1)),
		str(catch.get("currency", 0)),
	])
	if _granted_fishing.has(fp):
		return {"granted": false, "reason": "already_settled"}
	var currency := _int(catch.get("currency", 0))
	var item := str(catch.get("item", ""))
	var qty := _int(catch.get("qty", 1))
	var recipe := str(catch.get("recipe_drop", ""))
	var fish_id := str(catch.get("fish_id", ""))
	if currency > 0:
		_add_money(currency)
	if item != "" and qty > 0:
		_add_material(item, qty)
	if recipe != "" and _gs != null and not _gs.known_recipes.has(recipe):
		_gs.known_recipes.append(recipe)
	if fish_id != "" and not fish_codex.has(fish_id):
		fish_codex.append(fish_id)
	fish_catches += 1
	_record(_granted_fishing, fp)
	_check_achievements()
	return {
		"granted": true,
		"fish_id": fish_id,
		"name": str(catch.get("name", "")),
		"rarity": str(catch.get("rarity", "common")),
		"currency": currency,
		"item": item,
		"qty": qty,
		"recipe_drop": recipe,
	}


# ---- 种田入账 ----
## harvest 为 farming.harvest 返回结构；items 为 {crop_id: qty}。
func grant_harvest(harvest: Dictionary) -> Dictionary:
	if harvest.is_empty():
		return {"granted": false, "reason": "empty_harvest"}
	var items: Dictionary = harvest.get("items", {}) if harvest.get("items", {}) is Dictionary else {}
	if items.is_empty():
		return {"granted": false, "reason": "no_items"}
	var fp := _fingerprint([
		str(harvest.get("crop_id", "")),
		str(harvest.get("yield_qty", 1)),
		str(harvest.get("plot", -1)),
	])
	if _granted_harvest.has(fp):
		return {"granted": false, "reason": "already_settled"}
	for crop_id in items:
		var qty := _int(items[crop_id])
		if qty > 0:
			_add_material(str(crop_id), qty)
	harvests += 1
	_record(_granted_harvest, fp)
	_check_achievements()
	return {"granted": true, "items": items.duplicate(true), "use_tag": str(harvest.get("use_tag", "food"))}


# ---- 酒令骰结算入账 ----
## result 为 dice.challenge 返回结构；浮生钱回冲（不穿负），欠债 / 利酒镜像到 flags。
func settle_dice(result: Dictionary) -> Dictionary:
	if result.is_empty() or not bool(result.get("ok", false)):
		return {"granted": false, "reason": "invalid_result"}
	var fp := _fingerprint([
		str(result.get("npc_id", "")),
		str(result.get("winner", "")),
		str(result.get("coin_delta", 0)),
		str(result.get("actual_count", 0)),
		str(result.get("bid_quantity", 0)),
		str(result.get("bid_face", 0)),
	])
	if _granted_dice.has(fp):
		return {"granted": false, "reason": "already_settled"}
	var delta := _int(result.get("coin_delta", 0))
	if delta != 0:
		_add_money(delta)
	if str(result.get("winner", "")) == "player":
		dice_wins += 1
		dice_streak += 1
	else:
		dice_losses += 1
		dice_streak = 0
	if _gs != null:
		_gs.flags["dice_debt"] = dice.get_debt()
		_gs.flags["dice_interest_wines"] = dice.get_interest_wines_owed()
	if _int(result.get("debt_delta", 0)) > 0:
		dice_borrows += 1
	_record(_granted_dice, fp)
	_check_achievements()
	return {"granted": true, "winner": str(result.get("winner", "")), "coin_delta": delta}


# ---- 借款还款（浮生钱还清欠款；利酒逐坛从库存扣，不足部分保留挂账）----
func repay_debt() -> Dictionary:
	var debt: int = dice.get_debt()
	var owed: int = dice.get_interest_wines_owed()
	if debt <= 0 and owed <= 0:
		return {"ok": false, "reason": "no_debt"}
	var money: int = get_money()
	if money < debt:
		return {"ok": false, "reason": "insufficient_money", "need": debt, "have": money}
	if debt > 0:
		_add_money(-debt)
		dice.repay_debt(debt)
	var paid_wines := 0
	for i in range(owed):
		var wine_id := _first_wine_in_stock()
		if wine_id == "":
			break
		if _gs.consume_wine(wine_id) != "":
			paid_wines += 1
	dice.clear_interest_wines(paid_wines)
	if _gs != null:
		_gs.flags["dice_debt"] = dice.get_debt()
		_gs.flags["dice_interest_wines"] = dice.get_interest_wines_owed()
	return {
		"ok": true,
		"debt_paid": debt,
		"wines_paid": paid_wines,
		"wines_owed": dice.get_interest_wines_owed(),
	}


func get_money() -> int:
	return _money()


func _first_wine_in_stock() -> String:
	if _gs == null:
		return ""
	for id in _gs.wines:
		if _int(_gs.wines.get(id, 0)) > 0:
			return str(id)
	return ""


# ---- 天数同源 ----
## 读档后以 GameState.day 为准覆写种田内部天数；全局天数流逝系统尚未接（M5 后续），
## 面板「歇一日」是当前唯一推进口，farming.advance_day 仍按模块口径累加。
func sync_day(day: int) -> void:
	# 读档取较大值：种田天数不被 GameState.day 覆写回滚；全局天数流逝系统落地后并入同一天数源
	var d := maxi(1, _int(day))
	var fd: Dictionary = farming.to_dict()
	var farm_day := maxi(d, _int(fd.get("day", 1)))
	fd["day"] = farm_day
	farming.from_dict(fd)


func advance_farm_day(days: int) -> Array:
	if days <= 0:
		return []
	return farming.advance_day(days)


# ---- 存档往返 ----
func to_dict() -> Dictionary:
	return {
		"fishing": fishing.to_dict(),
		"farming": farming.to_dict(),
		"dice": dice.to_dict(),
		"stats": {
			"fish_catches": fish_catches,
			"fish_codex": fish_codex.duplicate(),
			"harvests": harvests,
			"dice_wins": dice_wins,
			"dice_losses": dice_losses,
			"dice_borrows": dice_borrows,
			"dice_streak": dice_streak,
			"starter_seeded": starter_seeded,
		},
		"granted_fishing": _granted_fishing.duplicate(),
		"granted_harvest": _granted_harvest.duplicate(),
		"granted_dice": _granted_dice.duplicate(),
	}


## 容错：缺段 / 坏类型（字符串、数字、数组混入）回落默认，不抛异常。
func restore(data: Variant) -> void:
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	var fish_seg: Variant = d.get("fishing", {})
	if fish_seg is Dictionary:
		fishing.from_dict(fish_seg as Dictionary)
	else:
		fishing.init(true, 0)
	var farm_seg: Variant = d.get("farming", {})
	if farm_seg is Dictionary:
		farming.from_dict(farm_seg as Dictionary)
	else:
		farming.init(true, 6)
	var dice_seg: Variant = d.get("dice", {})
	if dice_seg is Dictionary:
		dice.from_dict(dice_seg as Dictionary)
	else:
		dice.init(true, 0)

	var stats: Variant = d.get("stats", {})
	if stats is Dictionary:
		var s: Dictionary = stats
		fish_catches = maxi(0, _int(s.get("fish_catches", 0)))
		harvests = maxi(0, _int(s.get("harvests", 0)))
		dice_wins = maxi(0, _int(s.get("dice_wins", 0)))
		dice_losses = maxi(0, _int(s.get("dice_losses", 0)))
		dice_borrows = maxi(0, _int(s.get("dice_borrows", 0)))
		dice_streak = maxi(0, _int(s.get("dice_streak", 0)))
		starter_seeded = bool(s.get("starter_seeded", false))
		var codex: Variant = s.get("fish_codex", [])
		fish_codex = _coerce_string_array(codex)
	else:
		fish_catches = 0
		harvests = 0
		dice_wins = 0
		dice_losses = 0
		dice_borrows = 0
		dice_streak = 0
		starter_seeded = false
		fish_codex = []

	_granted_fishing = _coerce_string_array(d.get("granted_fishing", []))
	_granted_harvest = _coerce_string_array(d.get("granted_harvest", []))
	_granted_dice = _coerce_string_array(d.get("granted_dice", []))

	# 旧档迁移：缺段 / 空段 / 坏类型回落默认后，按默认口径补发新手种子；已有库存只叠加不清零。
	if not starter_seeded:
		seed_starter()


## 新游戏复位：三模块重建、统计清零、重发新手种子；不清既有 materials / wines（归属 GameState）。
func reset() -> void:
	fishing = Fishing.new(true, 0)
	farming = Farming.new(true, 6)
	dice = Dice.new(true, 0)
	fish_catches = 0
	fish_codex = []
	harvests = 0
	dice_wins = 0
	dice_losses = 0
	dice_borrows = 0
	dice_streak = 0
	starter_seeded = false
	_granted_fishing = []
	_granted_harvest = []
	_granted_dice = []
	seed_starter()


# ---- 成就触发（条件读中枢累计统计；解锁走 GameState.unlock_achievement，已解锁不重复入账）----
func _check_achievements() -> void:
	if _gs == null:
		return
	var table_size: int = fishing.get_fish_table().size()
	if dice_streak >= 5:
		_unlock(ACH_DICE_STREAK)
	if dice_borrows >= 1:
		_unlock(ACH_BORROW)
	if table_size > 0 and fish_codex.size() >= table_size:
		_unlock(ACH_FISH_CODEX)
	if harvests >= 10:
		_unlock(ACH_FARM_HARVEST)


func _unlock(id: String) -> void:
	if _gs == null or id == "":
		return
	if not _gs.has_achievement(id):
		_gs.unlock_achievement(id)


# ---- 内部工具 ----

func _add_money(n: int) -> void:
	if _gs == null:
		return
	_gs.flags["money"] = maxi(0, _money() + n)


func _money() -> int:
	if _gs == null:
		return 0
	return maxi(0, _int(_gs.flags.get("money", 0)))


func _add_material(item_id: String, n: int) -> void:
	if _gs == null or item_id == "" or n <= 0:
		return
	_gs.materials[item_id] = _int(_gs.materials.get(item_id, 0)) + n


func _record(list: Array, fp: String) -> void:
	if list.has(fp):
		return
	list.append(fp)
	if list.size() > GRANTED_CAP:
		list.pop_front()


func _fingerprint(parts: Array) -> String:
	_grant_seq += 1
	return "s%d|%s" % [_grant_seq, "|".join(parts)]


func _coerce_string_array(src: Variant) -> Array:
	var out: Array = []
	if not (src is Array):
		return out
	for v in src:
		var s := str(v)
		if s != "" and not out.has(s):
			out.append(s)
	return out.slice(0, GRANTED_CAP)


func _int(v: Variant, fallback: int = 0) -> int:
	if v is int:
		return v
	if v is float:
		return int(v)
	if v is String and (v as String).is_valid_int():
		return int(v)
	return fallback
