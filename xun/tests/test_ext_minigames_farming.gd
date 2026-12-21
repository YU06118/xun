extends SceneTree

const Farming = preload("res://scripts/minigames/farming.gd")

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
		{"id":"crop_a","name":"测试作物甲","grow_days":3,"seed_cost":2,"water_bonus_days":1,"yield_qty":4,"use_tag":"brew_aux","unlock_chapter":1,"notes":""},
		{"id":"crop_b","name":"测试作物乙","grow_days":5,"seed_cost":3,"water_bonus_days":2,"yield_qty":2,"use_tag":"herb","unlock_chapter":2,"notes":""},
	]

func _run() -> void:
	var f := Farming.new(false, 6)
	f.set_crop_table(_rows())
	_check(int(f.get_state().get("plot_count", 0)) == 6, "plot_count_6")
	_check(not bool(f.plant(6, "crop_a").get("ok", true)), "plant_index_6_rejected")
	_check(not bool(f.plant(-1, "crop_a").get("ok", true)), "plant_index_neg_rejected")
	_check(not bool(f.plant(0, "unknown").get("ok", true)), "plant_unknown_crop_rejected")
	_check(not bool(f.plant(0, "crop_a").get("ok", true)), "plant_no_seeds_rejected")
	f.add_seeds("crop_a", 4)
	var p := f.plant(0, "crop_a")
	_check(bool(p.get("ok", false)), "plant_ok")
	_check(not bool(f.plant(0, "crop_a").get("ok", true)), "plant_occupied_rejected")
	_check(str(f.get_plot(0).get("crop_id", "")) == "crop_a", "get_plot_crop")
	_check(f.get_plot(6).is_empty(), "get_plot_out_of_range_empty")
	_check(not bool(f.harvest(0).get("ok", true)), "harvest_immature_rejected")

	var w := f.water(0)
	_check(bool(w.get("ok", false)), "water_ok")
	_check(int(f.get_plot(0).get("water_count", 0)) == 1, "water_count_increments")
	_check(int(f.required_days(0)) == 2, "water_reduces_required_days")

	var ev := f.advance_day(1)
	_check(ev.is_empty(), "advance_day_not_mature_yet")
	ev = f.advance_day(1)
	_check(ev.size() == 1 and str(ev[0].get("crop_id", "")) == "crop_a", "advance_day_matures")
	_check(bool(f.get_plot(0).get("ready", false)), "plot_ready")
	var h := f.harvest(0)
	_check(bool(h.get("ok", false)), "harvest_mature_ok")
	var items: Dictionary = h.get("items", {})
	_check(int(items.get("crop_a", 0)) == 4, "harvest_yield")
	_check(str(f.get_plot(0).get("crop_id", "")) == "", "harvest_clears_plot")
	_check(not bool(f.water(0).get("ok", true)), "water_empty_plot_rejected")

	var g := Farming.new(false, 6)
	g.set_crop_table(_rows())
	g.add_seeds("crop_b", 3)
	g.plant(0, "crop_b")
	g.plant(5, "crop_b")
	g.advance_day(5)
	_check(bool(g.get_plot(0).get("ready", false)) and bool(g.get_plot(5).get("ready", false)), "multi_plot_mature")
	var all_ev := g.advance_day(1)
	_check(all_ev.is_empty(), "no_events_after_mature")

	var snap := g.to_dict()
	var g2 := Farming.new(false, 2)
	g2.set_crop_table(_rows())
	g2.from_dict(snap)
	_check(int(g2.get_state().get("plot_count", 0)) == 6, "roundtrip_plot_count")
	_check(str(g2.get_plot(0).get("crop_id", "")) == "crop_b", "roundtrip_plot_crop")
	_check(int(g2.get_state().get("day", 0)) == int(snap.get("day", 0)), "roundtrip_day")

	var g3 := Farming.new(false, 6)
	g3.from_dict({})
	_check(int(g3.get_state().get("plot_count", 0)) == 6, "from_dict_empty_safe")
	g3.from_dict({"plots":"bad","day":"oops","seeds":42})
	_check(int(g3.get_state().get("plot_count", 0)) == 6, "from_dict_bad_types_safe")

	var real := Farming.new(true, 6)
	_check(real.get_crop_table().size() >= 8, "csv_crop_count_ge_8")
