extends SceneTree

const Dice = preload("res://scripts/minigames/liar_dice.gd")

var _pass: int = 0
var _fail: int = 0

func _init() -> void:
	_run()
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)

func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)

func _rows() -> Array:
	return [
		{"npc_id":"npc_a","display_name":"掌柜","dice_count":5,"starting_coins":100,"bet_coins":10,"prefers_wild":0,"taunt_lines":"来啊"},
		{"npc_id":"npc_b","display_name":"船夫","dice_count":5,"starting_coins":80,"bet_coins":8,"prefers_wild":1,"taunt_lines":"别抖"},
		{"npc_id":"npc_c","display_name":"道人","dice_count":5,"starting_coins":120,"bet_coins":12,"prefers_wild":0,"taunt_lines":"天机"},
		{"npc_id":"npc_d","display_name":"赌客","dice_count":5,"starting_coins":150,"bet_coins":20,"prefers_wild":1,"taunt_lines":"跟不跟"},
	]

func _run() -> void:
	var d := Dice.new(false, 11)
	d.set_npc_table(_rows())
	d.set_player_coins(100)
	_check(not bool(d.start_match("unknown", 10).get("ok", true)), "unknown_npc_rejected")
	_check(not bool(d.start_match("npc_a", 0).get("ok", true)), "zero_bet_rejected")
	_check(not bool(d.start_match("npc_a", 10, "badmode").get("ok", true)), "bad_mode_rejected")
	var m := d.start_match("npc_a", 10, "zhai")
	_check(bool(m.get("ok", false)), "start_match_ok")
	_check((m.get("player_dice") as Array).size() == 5, "player_dice_5")
	_check((m.get("npc_dice") as Array).size() == 5, "npc_dice_5")
	_check(d.get_player_dice().size() == 5 and d.get_npc_dice().size() == 5, "get_dice_5")

	_check(not bool(d.make_bid(false, 3, 4).get("ok", true)), "bid_out_of_turn_rejected")
	_check(not bool(d.make_bid(true, 0, 4).get("ok", true)), "bid_qty_zero_rejected")
	_check(not bool(d.make_bid(true, 3, 7).get("ok", true)), "bid_face_7_rejected")
	var b := d.make_bid(true, 3, 4)
	_check(bool(b.get("ok", false)), "bid_ok")
	_check(not bool(d.is_player_turn()), "turn_switches_to_npc")
	_check(not bool(d.make_bid(false, 2, 6).get("ok", true)), "lower_quantity_rejected")
	_check(not bool(d.make_bid(false, 3, 3).get("ok", true)), "same_qty_lower_face_rejected")
	_check(bool(d.make_bid(false, 3, 5).get("ok", true)), "higher_face_accepted")

	var w := Dice.new(false, 22)
	w.set_npc_table(_rows())
	w.set_player_coins(100)
	w.start_match("npc_a", 10, "zhai")
	w.set_dice([1, 1, 2, 2, 3], [4, 4, 5, 5, 6])
	var bz := w.make_bid(true, 4, 2)
	_check(bool(bz.get("ok", false)), "zhai_bid_ok")
	var cr := w.challenge(false)
	_check(bool(cr.get("ok", false)), "challenge_ok")
	_check(int(cr.get("actual_count", 0)) == 2, "zhai_count_excludes_wild_ones")
	_check(str(cr.get("loser", "")) == "player", "false_bid_loser_is_bidder")
	_check(int(cr.get("coin_delta", 0)) == -10, "loser_loses_bet")
	_check(int(w.losses_vs("npc_a")) == 1, "losses_vs_increments")

	var w2 := Dice.new(false, 23)
	w2.set_npc_table(_rows())
	w2.set_player_coins(100)
	w2.start_match("npc_a", 10, "wild")
	w2.set_dice([1, 1, 2, 2, 3], [4, 4, 5, 5, 6])
	w2.make_bid(true, 4, 2)
	var cr2 := w2.challenge(false)
	_check(int(cr2.get("actual_count", 0)) == 4, "wild_count_includes_ones")
	_check(str(cr2.get("winner", "")) == "player", "true_bid_winner_is_bidder")
	_check(int(cr2.get("coin_delta", 0)) == 10, "winner_gains_bet")

	var bad_challenge := Dice.new(false, 24)
	bad_challenge.set_npc_table(_rows())
	bad_challenge.start_match("npc_a", 10, "zhai")
	_check(not bool(bad_challenge.challenge(true).get("ok", true)), "challenge_without_bid_rejected")

	var b1 := Dice.new(false, 31)
	b1.set_npc_table(_rows())
	b1.set_player_coins(5)
	var br := b1.borrow_coins(true, 20)
	_check(bool(br.get("ok", false)), "borrow_ok")
	_check(b1.get_debt() == 20, "debt_accumulates")
	_check(b1.get_interest_wines_owed() == 1, "interest_wine_per_borrow")
	_check(b1.get_player_coins() == 25, "borrow_adds_coins")

	var l := Dice.new(false, 41)
	l.set_npc_table(_rows())
	l.set_player_coins(200)
	for i in range(3):
		l.start_match("npc_a", 10, "zhai")
		l.set_dice([1, 2, 3, 4, 5], [1, 2, 3, 4, 5])
		l.make_bid(true, 6, 6)
		l.challenge(false)
	_check(l.losses_vs("npc_a") == 3, "three_losses_recorded")
	_check(not l.can_continue("npc_a"), "can_continue_false_after_3")
	_check(l.can_continue("npc_b"), "other_npc_still_continuable")

	var snap := l.to_dict()
	var l2 := Dice.new(false, 99)
	l2.from_dict(snap)
	_check(l2.get_debt() == l.get_debt(), "roundtrip_debt")
	_check(l2.get_interest_wines_owed() == l.get_interest_wines_owed(), "roundtrip_interest")
	_check(l2.losses_vs("npc_a") == 3, "roundtrip_losses")
	var l3 := Dice.new(false, 1)
	l3.from_dict({})
	_check(l3.can_continue("npc_a"), "from_dict_empty_safe")
	l3.from_dict({"debt":"bad","losses":42,"player_coins":-1})
	_check(l3.get_debt() == 0 and l3.get_player_coins() == 0, "from_dict_bad_types_safe")

	var real := Dice.new(true, 5)
	_check(real.get_npc_table().size() >= 4, "csv_npc_count_ge_4")
