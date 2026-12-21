extends SceneTree

const Fishing = preload("res://scripts/minigames/fishing.gd")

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

func _sample_rows() -> Array:
	return [
		{"id":"test_common","name":"测试鲫鱼","rarity":"common","struggle_power":0.5,"stamina":5,"reel_resist":1.0,"reward_currency":10,"reward_item":"fish_common","reward_qty":1,"recipe_drop":"","weight_min":0.2,"weight_max":0.8,"habitat":"river","notes":""},
		{"id":"test_strong","name":"测试强鱼","rarity":"epic","struggle_power":3.0,"stamina":100,"reel_resist":2.0,"reward_currency":100,"reward_item":"fish_legend","reward_qty":1,"recipe_drop":"","weight_min":1.0,"weight_max":2.0,"habitat":"river","notes":""},
	]

func _to_bite(f) -> void:
	for i in range(50):
		if str(f.get_state().get("phase", "")) == "bite":
			return
		f.tick(0.2)

func _run() -> void:
	var samples := _sample_rows()
	var empty := Fishing.new(false, 1)
	var r := empty.start_cast()
	_check(not bool(r.get("ok", true)), "empty_table_cast_rejected")

	var f := Fishing.new(false, 42)
	f.set_fish_table(samples)
	var s := f.start_cast()
	_check(bool(s.get("ok", false)) and str(s.get("phase", "")) == "waiting", "start_cast_waiting")
	_check(not f.hook_fish("test_common"), "hook_before_bite_rejected")

	var saw_bite := false
	for i in range(50):
		s = f.tick(0.2)
		if str(s.get("phase", "")) == "bite":
			saw_bite = true
			break
	_check(saw_bite, "tick_reaches_bite")

	var f2 := Fishing.new(false, 42)
	f2.set_fish_table(samples)
	f2.start_cast()
	_to_bite(f2)
	_check(f2.hook_fish(""), "hook_in_window")
	_check(not f2.hook_fish(""), "hook_twice_rejected")

	var f3 := Fishing.new(false, 42)
	f3.set_fish_table(samples)
	f3.start_cast()
	_to_bite(f3)
	for i in range(10):
		f3.tick(0.2)
	_check(str(f3.get_state().get("phase", "")) == "escaped", "missed_bite_escapes")

	var good := Fishing.new(false, 7)
	good.set_fish_table([samples[0]])
	good.start_cast()
	_to_bite(good)
	_check(good.hook_fish("test_common"), "good_hook")
	var ticks := 0
	var caught := false
	while ticks < 40:
		var st := good.get_state()
		if str(st.get("phase", "")) == "caught":
			caught = true
			break
		if str(st.get("phase", "")) != "hooked":
			break
		good.set_reeling(not bool(st.get("is_struggling", false)))
		good.tick(0.2)
		ticks += 1
	_check(caught, "good_play_catches")
	_check(caught and ticks >= 5 and ticks <= 20, "good_play_ticks_5_20")
	var caught_state := good.get_state()
	var catch_data: Dictionary = caught_state.get("last_catch", {})
	_check(str(catch_data.get("fish_id", "")) == "test_common", "catch_reward_fish_id")
	_check(int(catch_data.get("currency", 0)) == 10, "catch_reward_currency")

	var bad := Fishing.new(false, 9)
	bad.set_fish_table([samples[1]])
	bad.start_cast()
	_to_bite(bad)
	_check(bad.hook_fish("test_strong"), "strong_hook")
	bad.set_reeling(true)
	var escaped := false
	for i in range(20):
		var st := bad.tick(0.2)
		if str(st.get("phase", "")) == "escaped":
			escaped = true
			break
	_check(escaped, "reckless_reeling_escapes")

	var d1 := Fishing.new(false, 123)
	d1.set_fish_table(samples)
	d1.start_cast("river")
	for i in range(6):
		d1.tick(0.2)
	var snap := d1.to_dict()
	var d2 := Fishing.new(false, 999)
	d2.from_dict(snap)
	_check(str(d2.get_state().get("phase", "")) == str(snap.get("phase", "")), "roundtrip_phase")
	_check(absf(float(d2.get_state().get("progress", 0.0)) - float(snap.get("progress", 0.0))) < 0.001, "roundtrip_progress")

	var d3 := Fishing.new(false, 1)
	d3.from_dict({})
	_check(str(d3.get_state().get("phase", "")) == "idle", "from_dict_empty_safe")
	d3.from_dict({"phase":"bogus","progress":"bad","tension":-5})
	_check(str(d3.get_state().get("phase", "")) == "idle", "from_dict_bad_phase_fallback")

	var real := Fishing.new(true, 5)
	_check(real.get_fish_table().size() >= 20, "csv_fish_count_ge_20")
