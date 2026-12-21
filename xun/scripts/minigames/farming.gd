extends RefCounted

signal plot_matured(plot_index: int, crop_id: String)
signal plot_harvested(plot_index: int, crop_id: String)

const MiniUtil = preload("res://scripts/minigames/minigame_rng.gd")
const CSV_PATH: String = "res://data/numbers/minigames_farming.csv"

var _crop_table: Array = []
var _plot_count: int = 6
var _plots: Array = []
var _seeds: Dictionary = {}
var _day: int = 1

func _init(load_data: bool = true, plot_count: int = 6) -> void:
	init(load_data, plot_count)

func init(load_data: bool = true, plot_count: int = 6) -> void:
	_plot_count = clampi(plot_count, 1, 99)
	_crop_table = []
	if load_data:
		_crop_table = _normalize_rows(MiniUtil.load_csv(CSV_PATH))
	_seeds = {}
	_day = 1
	_reset_plots()

func _reset_plots() -> void:
	_plots = []
	for i in range(_plot_count):
		_plots.append(_empty_plot())

func _empty_plot() -> Dictionary:
	return {"crop_id": "", "growth": 0, "water_count": 0, "ready": false}

func set_crop_table(rows: Array) -> void:
	_crop_table = _normalize_rows(rows)

func get_crop_table() -> Array:
	return _crop_table.duplicate(true)

func _normalize_rows(rows: Array) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for raw in rows:
		if not (raw is Dictionary):
			continue
		var r: Dictionary = raw as Dictionary
		var id := MiniUtil.to_str(r.get("id", "")).strip_edges()
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		out.append({
			"id": id,
			"name": MiniUtil.to_str(r.get("name", "")),
			"grow_days": clampi(MiniUtil.to_int(r.get("grow_days", 1), 1), 1, 7),
			"seed_cost": maxi(1, MiniUtil.to_int(r.get("seed_cost", 1), 1)),
			"water_bonus_days": maxi(0, MiniUtil.to_int(r.get("water_bonus_days", 0), 0)),
			"yield_qty": maxi(1, MiniUtil.to_int(r.get("yield_qty", 1), 1)),
			"use_tag": MiniUtil.to_str(r.get("use_tag", "food")),
			"unlock_chapter": maxi(1, MiniUtil.to_int(r.get("unlock_chapter", 1), 1)),
			"notes": MiniUtil.to_str(r.get("notes", "")),
		})
	return out

func _find_crop(crop_id: String) -> Dictionary:
	for row in _crop_table:
		if str(row.get("id", "")) == crop_id:
			return row
	return {}

func add_seeds(crop_id: String, count: int = 1) -> Dictionary:
	if crop_id == "" or count <= 0:
		return {"ok": false, "error": "invalid_arg"}
	_seeds[crop_id] = MiniUtil.to_int(_seeds.get(crop_id, 0), 0) + count
	return {"ok": true, "crop_id": crop_id, "count": _seeds[crop_id]}

func set_seed_stock(crop_id: String, count: int) -> void:
	if crop_id == "":
		return
	if count <= 0:
		_seeds.erase(crop_id)
	else:
		_seeds[crop_id] = count

func get_seeds() -> Dictionary:
	return _seeds.duplicate()

func get_plot(i: int) -> Dictionary:
	if i < 0 or i >= _plots.size():
		return {}
	return (_plots[i] as Dictionary).duplicate(true)

func required_days(plot_index: int) -> int:
	var p := get_plot(plot_index)
	if p.is_empty() or str(p.get("crop_id", "")) == "":
		return 0
	var crop := _find_crop(str(p.get("crop_id", "")))
	if crop.is_empty():
		return 0
	var base := int(crop.get("grow_days", 1))
	var bonus := int(crop.get("water_bonus_days", 0)) * int(p.get("water_count", 0))
	return maxi(1, base - bonus)

func plant(plot_index: int, crop_id: String, seed_count: int = 1) -> Dictionary:
	if plot_index < 0 or plot_index >= _plots.size():
		return {"ok": false, "error": "plot_out_of_range"}
	var crop := _find_crop(crop_id)
	if crop.is_empty():
		return {"ok": false, "error": "unknown_crop"}
	if seed_count <= 0:
		return {"ok": false, "error": "invalid_seed_count"}
	var have := MiniUtil.to_int(_seeds.get(crop_id, 0), 0)
	if have < seed_count:
		return {"ok": false, "error": "no_seeds"}
	var plot: Dictionary = _plots[plot_index]
	if str(plot.get("crop_id", "")) != "":
		return {"ok": false, "error": "plot_occupied"}
	_seeds[crop_id] = have - seed_count
	if int(_seeds[crop_id]) <= 0:
		_seeds.erase(crop_id)
	_plots[plot_index] = {"crop_id": crop_id, "growth": 0, "water_count": 0, "ready": false}
	return {"ok": true, "plot": plot_index, "crop_id": crop_id, "required_days": required_days(plot_index), "seeds_left": MiniUtil.to_int(_seeds.get(crop_id, 0), 0)}

func water(plot_index: int) -> Dictionary:
	if plot_index < 0 or plot_index >= _plots.size():
		return {"ok": false, "error": "plot_out_of_range"}
	var plot: Dictionary = _plots[plot_index]
	var crop_id := str(plot.get("crop_id", ""))
	if crop_id == "":
		return {"ok": false, "error": "empty_plot"}
	if bool(plot.get("ready", false)):
		return {"ok": false, "error": "already_mature"}
	var crop := _find_crop(crop_id)
	if crop.is_empty():
		return {"ok": false, "error": "unknown_crop"}
	var base := int(crop.get("grow_days", 1))
	var bonus := int(crop.get("water_bonus_days", 0))
	var count := MiniUtil.to_int(plot.get("water_count", 0), 0)
	var max_count := 0
	if bonus > 0:
		max_count = int(ceil(float(maxi(1, base - 1)) / float(bonus)))
	if count >= max_count:
		return {"ok": false, "error": "water_cap_reached"}
	plot["water_count"] = count + 1
	_plots[plot_index] = plot
	return {"ok": true, "plot": plot_index, "water_count": plot["water_count"], "required_days": required_days(plot_index)}

func advance_day(days: int = 1) -> Array:
	var events: Array = []
	if days <= 0:
		return events
	for i in range(_plots.size()):
		var plot: Dictionary = _plots[i]
		var crop_id := str(plot.get("crop_id", ""))
		if crop_id == "" or bool(plot.get("ready", false)):
			continue
		var before := int(plot.get("growth", 0))
		var after := before + days
		plot["growth"] = after
		var need := required_days(i)
		if after >= need and before < need:
			plot["ready"] = true
			var crop := _find_crop(crop_id)
			events.append({
				"event": "mature",
				"plot": i,
				"crop_id": crop_id,
				"name": str(crop.get("name", "")),
				"yield_qty": int(crop.get("yield_qty", 1)),
				"day": _day + days,
			})
			plot_matured.emit(i, crop_id)
		_plots[i] = plot
	_day += days
	return events

func harvest(plot_index: int) -> Dictionary:
	if plot_index < 0 or plot_index >= _plots.size():
		return {"ok": false, "error": "plot_out_of_range"}
	var plot: Dictionary = _plots[plot_index]
	if str(plot.get("crop_id", "")) == "":
		return {"ok": false, "error": "empty_plot"}
	if not bool(plot.get("ready", false)):
		return {"ok": false, "error": "not_mature"}
	var crop_id := str(plot.get("crop_id", ""))
	var crop := _find_crop(crop_id)
	var qty := int(crop.get("yield_qty", 1))
	var items := {}
	items[crop_id] = qty
	_plots[plot_index] = _empty_plot()
	plot_harvested.emit(plot_index, crop_id)
	return {"ok": true, "plot": plot_index, "crop_id": crop_id, "name": str(crop.get("name", "")), "items": items, "use_tag": str(crop.get("use_tag", "food")), "yield_qty": qty}

func get_state() -> Dictionary:
	var snapshot: Array = []
	for p in _plots:
		snapshot.append((p as Dictionary).duplicate(true))
	return {"day": _day, "plot_count": _plot_count, "plots": snapshot, "seeds": _seeds.duplicate(), "crop_table_size": _crop_table.size()}

func to_dict() -> Dictionary:
	var snapshot: Array = []
	for p in _plots:
		snapshot.append((p as Dictionary).duplicate(true))
	return {
		"day": _day,
		"plot_count": _plot_count,
		"plots": snapshot,
		"seeds": _seeds.duplicate(true),
		"crop_table": _crop_table.duplicate(true),
	}

func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	_day = maxi(1, MiniUtil.to_int(data.get("day", _day), _day))
	if data.has("plot_count"):
		_plot_count = clampi(MiniUtil.to_int(data.get("plot_count", _plot_count), _plot_count), 1, 99)
	if data.has("crop_table") and data["crop_table"] is Array:
		_crop_table = _normalize_rows(data["crop_table"] as Array)
	if _crop_table.is_empty():
		_crop_table = _normalize_rows(MiniUtil.load_csv(CSV_PATH))
	if data.has("plots") and data["plots"] is Array:
		var src: Array = data["plots"] as Array
		_plots = []
		for i in range(_plot_count):
			if i < src.size() and src[i] is Dictionary:
				var p: Dictionary = src[i] as Dictionary
				var crop_id := str(p.get("crop_id", ""))
				_plots.append({
					"crop_id": crop_id,
					"growth": maxi(0, MiniUtil.to_int(p.get("growth", 0), 0)),
					"water_count": maxi(0, MiniUtil.to_int(p.get("water_count", 0), 0)),
					"ready": bool(p.get("ready", false)),
				})
			else:
				_plots.append(_empty_plot())
	if data.has("seeds") and data["seeds"] is Dictionary:
		_seeds = {}
		var src_seeds: Dictionary = data["seeds"] as Dictionary
		for k in src_seeds:
			var v := maxi(0, MiniUtil.to_int(src_seeds[k], 0))
			if v > 0:
				_seeds[str(k)] = v
