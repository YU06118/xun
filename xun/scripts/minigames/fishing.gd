extends RefCounted

signal fish_caught(result: Dictionary)
signal fish_escaped(reason: String)

const MiniUtil = preload("res://scripts/minigames/minigame_rng.gd")
const CSV_PATH: String = "res://data/numbers/minigames_fishing.csv"
const RARITY_WEIGHTS: Dictionary = {"common": 50.0, "uncommon": 28.0, "rare": 14.0, "epic": 6.0, "legendary": 2.0}
const BITE_WINDOW: float = 0.7
const TENSION_MAX: float = 100.0
const TENSION_REEL_IDLE: float = 18.0
const TENSION_REEL_STRUGGLE: float = 70.0
const TENSION_SLACK_DECAY: float = 40.0
const PROGRESS_REEL_IDLE: float = 80.0
const PROGRESS_REEL_STRUGGLE: float = 6.0
const PROGRESS_SLACK_DECAY: float = 8.0
const STAMINA_DRAIN_STRUGGLE: float = 6.0
const STAMINA_DRAIN_REEL: float = 1.5
const MAX_DELTA: float = 0.5

var _rng: RandomNumberGenerator = null
var _fish_table: Array = []
var _phase: String = "idle"
var _fish_id: String = ""
var _progress: float = 0.0
var _tension: float = 0.0
var _stamina: float = 0.0
var _is_struggling: bool = false
var _reeling: bool = false
var _wait_elapsed: float = 0.0
var _wait_needed: float = 0.6
var _bite_window: float = 0.0
var _hook_time: float = 0.0
var _struggle_cycle: float = 2.4
var _bait_id: String = ""
var _last_catch: Dictionary = {}
var _last_escape_reason: String = ""
var _rng_seed: int = 0

func _init(load_data: bool = true, rng_seed: int = 0) -> void:
	init(load_data, rng_seed)

func init(load_data: bool = true, rng_seed: int = 0) -> void:
	_rng_seed = rng_seed
	_rng = MiniUtil.make_rng(rng_seed)
	_fish_table = []
	if load_data:
		_fish_table = _normalize_rows(MiniUtil.load_csv(CSV_PATH))
	_reset_state()

func _reset_state() -> void:
	_phase = "idle"
	_fish_id = ""
	_progress = 0.0
	_tension = 0.0
	_stamina = 0.0
	_is_struggling = false
	_reeling = false
	_wait_elapsed = 0.0
	_wait_needed = 0.6
	_bite_window = 0.0
	_hook_time = 0.0
	_struggle_cycle = 2.4
	_bait_id = ""
	_last_catch = {}
	_last_escape_reason = ""

func set_fish_table(rows: Array) -> void:
	_fish_table = _normalize_rows(rows)

func get_fish_table() -> Array:
	return _fish_table.duplicate(true)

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
		var row: Dictionary = {
			"id": id,
			"name": MiniUtil.to_str(r.get("name", "")),
			"rarity": MiniUtil.to_str(r.get("rarity", "common")),
			"struggle_power": maxf(0.1, MiniUtil.to_float(r.get("struggle_power", 1.0), 1.0)),
			"stamina": maxf(1.0, MiniUtil.to_float(r.get("stamina", 20.0), 20.0)),
			"reel_resist": maxf(0.1, MiniUtil.to_float(r.get("reel_resist", 1.0), 1.0)),
			"reward_currency": MiniUtil.to_int(r.get("reward_currency", 0), 0),
			"reward_item": MiniUtil.to_str(r.get("reward_item", "")),
			"reward_qty": maxi(1, MiniUtil.to_int(r.get("reward_qty", 1), 1)),
			"recipe_drop": MiniUtil.to_str(r.get("recipe_drop", "")),
			"weight_min": maxf(0.0, MiniUtil.to_float(r.get("weight_min", 0.0), 0.0)),
			"weight_max": maxf(0.0, MiniUtil.to_float(r.get("weight_max", 1.0), 1.0)),
			"habitat": MiniUtil.to_str(r.get("habitat", "")),
			"notes": MiniUtil.to_str(r.get("notes", "")),
		}
		if float(row["weight_max"]) < float(row["weight_min"]):
			row["weight_max"] = row["weight_min"]
		out.append(row)
	return out

func _find_fish(fish_id: String) -> Dictionary:
	for row in _fish_table:
		if str(row.get("id", "")) == fish_id:
			return row
	return {}

func start_cast(bait_id: String = "") -> Dictionary:
	if _fish_table.is_empty():
		_reset_state()
		return {"ok": false, "error": "empty_fish_table", "phase": _phase}
	_reset_state()
	_bait_id = bait_id
	_phase = "waiting"
	_wait_needed = 0.4 + _rng.randf() * 0.6
	_wait_elapsed = 0.0
	var s := get_state()
	s["ok"] = true
	return s

func tick(delta: float) -> Dictionary:
	if delta <= 0.0:
		return get_state()
	var dt: float = minf(delta, MAX_DELTA)
	match _phase:
		"waiting":
			_wait_elapsed += dt
			if _wait_elapsed >= _wait_needed:
				_begin_bite()
		"bite":
			_bite_window -= dt
			if _bite_window <= 0.0:
				_phase = "escaped"
				_last_escape_reason = "missed_bite"
				fish_escaped.emit(_last_escape_reason)
		"hooked":
			_tick_hooked(dt)
		_:
			pass
	return get_state()

func _begin_bite() -> void:
	var pool := _select_pool()
	if pool.is_empty():
		_phase = "escaped"
		_last_escape_reason = "no_fish"
		return
	var picked := _weighted_pick(pool)
	_fish_id = str(picked.get("id", ""))
	_stamina = float(picked.get("stamina", 20.0))
	_struggle_cycle = clampf(2.4 / maxf(0.5, float(picked.get("struggle_power", 1.0))), 0.6, 2.4)
	_bite_window = BITE_WINDOW
	_phase = "bite"

func _select_pool() -> Array:
	if _bait_id == "":
		return _fish_table
	var filtered: Array = []
	for row in _fish_table:
		if str(row.get("habitat", "")) == _bait_id:
			filtered.append(row)
	if filtered.is_empty():
		return _fish_table
	return filtered

func _weighted_pick(pool: Array) -> Dictionary:
	var total := 0.0
	for row in pool:
		var w := float(RARITY_WEIGHTS.get(str(row.get("rarity", "common")), 1.0))
		total += maxf(0.01, w)
	var roll := _rng.randf() * total
	var acc := 0.0
	for row in pool:
		var w := float(RARITY_WEIGHTS.get(str(row.get("rarity", "common")), 1.0))
		acc += maxf(0.01, w)
		if roll <= acc:
			return row
	return pool[pool.size() - 1]

func _tick_hooked(dt: float) -> void:
	_hook_time += dt
	var power := 1.0
	var resist := 1.0
	var row := _find_fish(_fish_id)
	if not row.is_empty():
		power = float(row.get("struggle_power", 1.0))
		resist = float(row.get("reel_resist", 1.0))
	var tired := _stamina <= 0.0
	_is_struggling = (not tired) and (fmod(_hook_time, _struggle_cycle) < _struggle_cycle * 0.5)
	if _is_struggling:
		_stamina = maxf(0.0, _stamina - dt * (STAMINA_DRAIN_STRUGGLE + power * 3.0))
	if _reeling:
		if _is_struggling:
			_tension += dt * TENSION_REEL_STRUGGLE * resist
			_progress += dt * PROGRESS_REEL_STRUGGLE
		else:
			_tension += dt * TENSION_REEL_IDLE * resist
			_progress += dt * PROGRESS_REEL_IDLE
			_stamina = maxf(0.0, _stamina - dt * STAMINA_DRAIN_REEL)
	else:
		_tension = maxf(0.0, _tension - dt * TENSION_SLACK_DECAY)
		_progress = maxf(0.0, _progress - dt * PROGRESS_SLACK_DECAY)
	if _tension > TENSION_MAX:
		_phase = "escaped"
		_last_escape_reason = "line_snap"
		fish_escaped.emit(_last_escape_reason)
		return
	if _progress >= 100.0:
		_finish_catch(row)

func _finish_catch(row: Dictionary) -> void:
	_phase = "caught"
	var wmin := float(row.get("weight_min", 0.0))
	var wmax := float(row.get("weight_max", 1.0))
	var weight := wmin + _rng.randf() * maxf(0.0, wmax - wmin)
	_last_catch = {
		"fish_id": _fish_id,
		"name": str(row.get("name", "")),
		"rarity": str(row.get("rarity", "common")),
		"currency": MiniUtil.to_int(row.get("reward_currency", 0), 0),
		"item": str(row.get("reward_item", "")),
		"qty": MiniUtil.to_int(row.get("reward_qty", 1), 1),
		"recipe_drop": str(row.get("recipe_drop", "")),
		"weight": weight,
	}
	fish_caught.emit(_last_catch.duplicate(true))

func hook_fish(fish_id: String = "") -> bool:
	if _phase != "bite" or _bite_window <= 0.0:
		return false
	if fish_id != "" and fish_id != _fish_id:
		return false
	_phase = "hooked"
	_progress = 0.0
	_tension = 0.0
	_hook_time = 0.0
	_reeling = false
	_is_struggling = false
	return true

func set_reeling(active: bool) -> void:
	_reeling = bool(active)

func get_state() -> Dictionary:
	return {
		"phase": _phase,
		"fish_id": _fish_id,
		"progress": _progress,
		"tension": _tension,
		"stamina": _stamina,
		"is_struggling": _is_struggling,
		"reeling": _reeling,
		"bite_window": _bite_window,
		"bait_id": _bait_id,
		"last_catch": _last_catch.duplicate(true),
		"escape_reason": _last_escape_reason,
	}

func to_dict() -> Dictionary:
	return {
		"phase": _phase,
		"fish_id": _fish_id,
		"progress": _progress,
		"tension": _tension,
		"stamina": _stamina,
		"is_struggling": _is_struggling,
		"reeling": _reeling,
		"wait_elapsed": _wait_elapsed,
		"wait_needed": _wait_needed,
		"bite_window": _bite_window,
		"hook_time": _hook_time,
		"struggle_cycle": _struggle_cycle,
		"bait_id": _bait_id,
		"last_catch": _last_catch.duplicate(true),
		"escape_reason": _last_escape_reason,
		"rng_seed": _rng_seed,
		"rng_state": _rng.state if _rng != null else 0,
	}

func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	var phase := str(data.get("phase", "idle"))
	if phase not in ["idle", "waiting", "bite", "hooked", "escaped", "caught"]:
		phase = "idle"
	_phase = phase
	_fish_id = str(data.get("fish_id", ""))
	_progress = clampf(MiniUtil.to_float(data.get("progress", 0.0), 0.0), 0.0, 100.0)
	_tension = clampf(MiniUtil.to_float(data.get("tension", 0.0), 0.0), 0.0, 200.0)
	_stamina = maxf(0.0, MiniUtil.to_float(data.get("stamina", 0.0), 0.0))
	_is_struggling = bool(data.get("is_struggling", false))
	_reeling = bool(data.get("reeling", false))
	_wait_elapsed = maxf(0.0, MiniUtil.to_float(data.get("wait_elapsed", 0.0), 0.0))
	_wait_needed = maxf(0.1, MiniUtil.to_float(data.get("wait_needed", 0.6), 0.6))
	_bite_window = maxf(0.0, MiniUtil.to_float(data.get("bite_window", 0.0), 0.0))
	_hook_time = maxf(0.0, MiniUtil.to_float(data.get("hook_time", 0.0), 0.0))
	_struggle_cycle = clampf(MiniUtil.to_float(data.get("struggle_cycle", 2.4), 2.4), 0.2, 10.0)
	_bait_id = str(data.get("bait_id", ""))
	_last_escape_reason = str(data.get("escape_reason", ""))
	if data.has("last_catch") and data["last_catch"] is Dictionary:
		_last_catch = (data["last_catch"] as Dictionary).duplicate(true)
	else:
		_last_catch = {}
	_rng_seed = MiniUtil.to_int(data.get("rng_seed", _rng_seed), _rng_seed)
	_rng = MiniUtil.make_rng(_rng_seed)
	if data.has("rng_state"):
		var st := MiniUtil.to_int(data.get("rng_state", 0), 0)
		if st > 0:
			_rng.state = st
