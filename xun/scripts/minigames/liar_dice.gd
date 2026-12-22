extends RefCounted

signal match_finished(result: Dictionary)

const MiniUtil = preload("res://scripts/minigames/minigame_rng.gd")
const CSV_PATH: String = "res://data/numbers/minigames_dice.csv"
const MAX_LOSSES: int = 3
const DEFAULT_COINS: int = 100

var _npc_table: Array = []
var _rng: RandomNumberGenerator = null
var _rng_seed: int = 0
var _default_mode: String = "zhai"
var _player_coins: int = DEFAULT_COINS
var _debt: int = 0
var _interest_wines_owed: int = 0
var _losses: Dictionary = {}
var _wins: Dictionary = {}
var _npc_coins: Dictionary = {}
var _active: bool = false
var _npc_id: String = ""
var _mode: String = "zhai"
var _bet_coins: int = 0
var _player_dice: Array = []
var _npc_dice: Array = []
var _current_bid: Dictionary = {}
var _player_turn: bool = true
var _last_result: Dictionary = {}

func _init(load_data: bool = true, rng_seed: int = 0) -> void:
	init(load_data, rng_seed)

func init(load_data: bool = true, rng_seed: int = 0) -> void:
	_rng_seed = rng_seed
	_rng = MiniUtil.make_rng(rng_seed)
	_npc_table = []
	if load_data:
		_npc_table = _normalize_rows(MiniUtil.load_csv(CSV_PATH))
	_reset_npc_coins()
	_clear_match()

func _reset_npc_coins() -> void:
	_npc_coins = {}
	for row in _npc_table:
		var id := str(row.get("npc_id", ""))
		if id != "" and not _npc_coins.has(id):
			_npc_coins[id] = int(row.get("starting_coins", 0))

func _clear_match() -> void:
	_active = false
	_npc_id = ""
	_mode = _default_mode
	_bet_coins = 0
	_player_dice = []
	_npc_dice = []
	_current_bid = {}
	_player_turn = true

func set_npc_table(rows: Array) -> void:
	_npc_table = _normalize_rows(rows)
	_reset_npc_coins()

func get_npc_table() -> Array:
	return _npc_table.duplicate(true)

func _normalize_rows(rows: Array) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for raw in rows:
		if not (raw is Dictionary):
			continue
		var r: Dictionary = raw as Dictionary
		var id := MiniUtil.to_str(r.get("npc_id", "")).strip_edges()
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		out.append({
			"npc_id": id,
			"display_name": MiniUtil.to_str(r.get("display_name", "")),
			"dice_count": clampi(MiniUtil.to_int(r.get("dice_count", 5), 5), 1, 10),
			"starting_coins": maxi(0, MiniUtil.to_int(r.get("starting_coins", 0), 0)),
			"bet_coins": maxi(1, MiniUtil.to_int(r.get("bet_coins", 10), 10)),
			"prefers_wild": bool(MiniUtil.to_int(r.get("prefers_wild", 0), 0) != 0),
			"taunt_lines": MiniUtil.to_str(r.get("taunt_lines", "")),
		})
	return out

func _find_npc(npc_id: String) -> Dictionary:
	for row in _npc_table:
		if str(row.get("npc_id", "")) == npc_id:
			return row
	return {}

func set_mode(mode: String) -> void:
	if mode in ["zhai", "wild"]:
		_default_mode = mode

func set_player_coins(amount: int) -> void:
	_player_coins = maxi(0, amount)

func get_player_coins() -> int:
	return _player_coins

func start_match(npc_id: String, bet_coins: int = 10, mode: String = "zhai") -> Dictionary:
	var npc := _find_npc(npc_id)
	if npc.is_empty():
		return {"ok": false, "error": "unknown_npc"}
	if bet_coins <= 0:
		return {"ok": false, "error": "invalid_bet"}
	if mode not in ["zhai", "wild"]:
		return {"ok": false, "error": "invalid_mode"}
	_clear_match()
	_active = true
	_npc_id = npc_id
	_mode = mode
	_bet_coins = bet_coins
	var count := int(npc.get("dice_count", 5))
	_player_dice = _roll_dice(count)
	_npc_dice = _roll_dice(count)
	_player_turn = true
	return {
		"ok": true,
		"npc_id": npc_id,
		"display_name": str(npc.get("display_name", "")),
		"mode": mode,
		"bet_coins": bet_coins,
		"dice_count": count,
		"player_turn": _player_turn,
		"player_dice": _player_dice.duplicate(),
		"npc_dice": _npc_dice.duplicate(),
	}

func _roll_dice(count: int) -> Array:
	var result: Array = []
	for i in range(count):
		result.append(_rng.randi_range(1, 6))
	return result

func set_dice(player_dice: Array, npc_dice: Array) -> void:
	_player_dice = _normalize_dice(player_dice)
	_npc_dice = _normalize_dice(npc_dice)

func _normalize_dice(src: Array) -> Array:
	var out: Array = []
	for v in src:
		out.append(clampi(MiniUtil.to_int(v, 1), 1, 6))
	return out

func get_player_dice() -> Array:
	return _player_dice.duplicate()

func get_npc_dice() -> Array:
	return _npc_dice.duplicate()

func get_current_bid() -> Dictionary:
	return _current_bid.duplicate(true)

func is_player_turn() -> bool:
	return _player_turn

func make_bid(player: bool, quantity: int, face: int) -> Dictionary:
	if not _active:
		return {"ok": false, "error": "no_active_match"}
	if player != _player_turn:
		return {"ok": false, "error": "not_your_turn"}
	var total := _player_dice.size() + _npc_dice.size()
	if quantity < 1 or quantity > total:
		return {"ok": false, "error": "quantity_out_of_range"}
	if face < 1 or face > 6:
		return {"ok": false, "error": "face_out_of_range"}
	if not _current_bid.is_empty():
		var cq := MiniUtil.to_int(_current_bid.get("quantity", 0), 0)
		var cf := MiniUtil.to_int(_current_bid.get("face", 0), 0)
		if quantity < cq or (quantity == cq and face <= cf):
			return {"ok": false, "error": "bid_not_higher"}
	_current_bid = {"player": player, "quantity": quantity, "face": face}
	_player_turn = not player
	return {"ok": true, "player": player, "quantity": quantity, "face": face, "next_player_turn": _player_turn}

func _count_matching(face: int) -> int:
	var count := 0
	for d in _player_dice:
		var v := MiniUtil.to_int(d, 0)
		if v == face or (_mode == "wild" and face != 1 and v == 1):
			count += 1
	for d in _npc_dice:
		var v := MiniUtil.to_int(d, 0)
		if v == face or (_mode == "wild" and face != 1 and v == 1):
			count += 1
	return count

func challenge(challenger_is_player: bool) -> Dictionary:
	if not _active:
		return {"ok": false, "error": "no_active_match"}
	if challenger_is_player != _player_turn:
		return {"ok": false, "error": "not_your_turn"}
	if _current_bid.is_empty():
		return {"ok": false, "error": "no_bid_to_challenge"}
	var bidder_is_player := not challenger_is_player
	var quantity := MiniUtil.to_int(_current_bid.get("quantity", 0), 0)
	var face := MiniUtil.to_int(_current_bid.get("face", 1), 1)
	var actual := _count_matching(face)
	var bid_holds := actual >= quantity
	var player_lost := false
	if bid_holds:
		player_lost = challenger_is_player
	else:
		player_lost = bidder_is_player
	var winner := "npc" if player_lost else "player"
	var loser := "player" if player_lost else "npc"
	var bet := _bet_coins
	var coin_delta := 0
	var debt_delta := 0
	if player_lost:
		var shortfall := maxi(0, bet - _player_coins)
		if shortfall > 0:
			var br := borrow_coins(true, shortfall)
			debt_delta = MiniUtil.to_int(br.get("amount", 0), 0)
		_player_coins = maxi(0, _player_coins - bet)
		coin_delta = -bet
		var npc_before := MiniUtil.to_int(_npc_coins.get(_npc_id, 0), 0)
		_npc_coins[_npc_id] = npc_before + bet
		_losses[_npc_id] = MiniUtil.to_int(_losses.get(_npc_id, 0), 0) + 1
	else:
		var npc_before := MiniUtil.to_int(_npc_coins.get(_npc_id, 0), 0)
		var pay := mini(bet, npc_before)
		_npc_coins[_npc_id] = npc_before - pay
		_player_coins += pay
		coin_delta = pay
		_wins[_npc_id] = MiniUtil.to_int(_wins.get(_npc_id, 0), 0) + 1
	var result := {
		"ok": true,
		"winner": winner,
		"loser": loser,
		"actual_count": actual,
		"bid_quantity": quantity,
		"bid_face": face,
		"mode": _mode,
		"npc_id": _npc_id,
		"coin_delta": coin_delta,
		"debt_delta": debt_delta,
		"interest_wines_owed": _interest_wines_owed,
		"player_coins": _player_coins,
		"player_losses": MiniUtil.to_int(_losses.get(_npc_id, 0), 0),
		"can_continue": can_continue(_npc_id),
	}
	_last_result = result.duplicate(true)
	_clear_match()
	match_finished.emit(result.duplicate(true))
	return result

func borrow_coins(player: bool, amount: int) -> Dictionary:
	if amount <= 0:
		return {"ok": false, "error": "invalid_amount"}
	if player:
		_player_coins += amount
		_debt += amount
		_interest_wines_owed += 1
		return {"ok": true, "player": true, "amount": amount, "debt": _debt, "interest_wines_owed": _interest_wines_owed}
	if _npc_id == "":
		return {"ok": false, "error": "no_npc"}
	var before := MiniUtil.to_int(_npc_coins.get(_npc_id, 0), 0)
	_npc_coins[_npc_id] = before + amount
	return {"ok": true, "player": false, "npc_id": _npc_id, "amount": amount, "npc_coins": _npc_coins[_npc_id]}

func losses_vs(npc_id: String) -> int:
	return MiniUtil.to_int(_losses.get(npc_id, 0), 0)

func wins_vs(npc_id: String) -> int:
	return MiniUtil.to_int(_wins.get(npc_id, 0), 0)

func can_continue(npc_id: String = "") -> bool:
	var target := npc_id
	if target == "":
		target = _npc_id
	if target == "" and not _last_result.is_empty():
		target = str(_last_result.get("npc_id", ""))
	if target == "":
		return true
	return losses_vs(target) < MAX_LOSSES

func get_debt() -> int:
	return _debt

func get_interest_wines_owed() -> int:
	return _interest_wines_owed

## 还款：清还浮生钱欠款（中枢调用；不改既有借款 / 利息规则）
func repay_debt(amount: int) -> void:
	_debt = maxi(0, _debt - maxi(0, amount))

## 结清利酒挂账；返回实际结清坛数，库存不足的部分保留挂账
func clear_interest_wines(count: int) -> int:
	var cleared: int = mini(maxi(0, count), _interest_wines_owed)
	_interest_wines_owed -= cleared
	return cleared

func get_state() -> Dictionary:
	return {
		"active": _active,
		"npc_id": _npc_id,
		"mode": _mode,
		"bet_coins": _bet_coins,
		"player_turn": _player_turn,
		"current_bid": _current_bid.duplicate(true),
		"player_dice": _player_dice.duplicate(),
		"npc_dice": _npc_dice.duplicate(),
		"player_coins": _player_coins,
		"debt": _debt,
		"interest_wines_owed": _interest_wines_owed,
		"losses": _losses.duplicate(true),
		"wins": _wins.duplicate(true),
		"last_result": _last_result.duplicate(true),
	}

func to_dict() -> Dictionary:
	return {
		"player_coins": _player_coins,
		"debt": _debt,
		"interest_wines_owed": _interest_wines_owed,
		"losses": _losses.duplicate(true),
		"wins": _wins.duplicate(true),
		"npc_coins": _npc_coins.duplicate(true),
		"rng_seed": _rng_seed,
		"rng_state": _rng.state if _rng != null else 0,
		"default_mode": _default_mode,
		"last_result": _last_result.duplicate(true),
	}

func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	_player_coins = maxi(0, MiniUtil.to_int(data.get("player_coins", _player_coins), _player_coins))
	_debt = maxi(0, MiniUtil.to_int(data.get("debt", _debt), _debt))
	_interest_wines_owed = maxi(0, MiniUtil.to_int(data.get("interest_wines_owed", _interest_wines_owed), _interest_wines_owed))
	if data.has("losses") and data["losses"] is Dictionary:
		_losses = _coerce_count_dict(data["losses"] as Dictionary)
	if data.has("wins") and data["wins"] is Dictionary:
		_wins = _coerce_count_dict(data["wins"] as Dictionary)
	if data.has("npc_coins") and data["npc_coins"] is Dictionary:
		_npc_coins = _coerce_count_dict(data["npc_coins"] as Dictionary)
	if data.has("last_result") and data["last_result"] is Dictionary:
		_last_result = (data["last_result"] as Dictionary).duplicate(true)
	else:
		_last_result = {}
	var mode := str(data.get("default_mode", _default_mode))
	if mode in ["zhai", "wild"]:
		_default_mode = mode
	_rng_seed = MiniUtil.to_int(data.get("rng_seed", _rng_seed), _rng_seed)
	_rng = MiniUtil.make_rng(_rng_seed)
	if data.has("rng_state"):
		var st := MiniUtil.to_int(data.get("rng_state", 0), 0)
		if st > 0:
			_rng.state = st
	_clear_match()

func _coerce_count_dict(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in src:
		var key := str(k)
		if key == "":
			continue
		out[key] = maxi(0, MiniUtil.to_int(src[k], 0))
	return out
