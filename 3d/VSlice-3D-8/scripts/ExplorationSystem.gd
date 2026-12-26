extends RefCounted


const Chapter1Config = preload("res://scripts/Chapter1Config.gd")

var explored: Dictionary = {}
var rewards: Dictionary = {}
var order: Array[String] = []
var mark_count: int = 0

func _init() -> void:
	reset_all()

func reset_all() -> void:
	explored.clear()
	rewards.clear()
	order.clear()
	mark_count = 0
	for p in Chapter1Config.EXPLORATION_POINTS:
		explored[str(p["id"])] = false
	for t in Chapter1Config.TIER_THRESHOLDS:
		rewards[str(int(t))] = false

func point_ids() -> Array[String]:
	var out: Array[String] = []
	for p in Chapter1Config.EXPLORATION_POINTS:
		out.append(str(p["id"]))
	return out

func point_data(id: String) -> Dictionary:
	for p in Chapter1Config.EXPLORATION_POINTS:
		if str(p["id"]) == id:
			return p
	return {}

func weight_of(id: String) -> int:
	var d: Dictionary = point_data(id)
	if d.is_empty():
		return 0
	return int(d.get("weight", 0))

func total_weight() -> int:
	return Chapter1Config.EXPLORATION_TOTAL

func is_explored(id: String) -> bool:
	return bool(explored.get(id, false))

func mark(id: String) -> bool:
	if not explored.has(id):
		return false
	if bool(explored[id]):
		return false
	explored[id] = true
	order.append(id)
	mark_count += 1
	return true

func weight_done() -> int:
	var sum: int = 0
	for p in Chapter1Config.EXPLORATION_POINTS:
		if bool(explored.get(str(p["id"]), false)):
			sum += int(p.get("weight", 0))
	return mini(sum, Chapter1Config.EXPLORATION_TOTAL)

func percent() -> float:
	return clampf(float(weight_done()) * 100.0 / float(maxi(Chapter1Config.EXPLORATION_TOTAL, 1)), 0.0, 100.0)

func percent_int() -> int:
	return int(round(percent()))

func done_count() -> int:
	return mark_count

func total_count() -> int:
	return Chapter1Config.EXPLORATION_POINTS.size()

func tier_level() -> int:
	var p: float = percent()
	var level: int = 0
	for i in range(Chapter1Config.TIER_THRESHOLDS.size()):
		if p >= Chapter1Config.TIER_THRESHOLDS[i] - 0.001:
			level = i + 1
	return level

func next_tier_value() -> float:
	for t in Chapter1Config.TIER_THRESHOLDS:
		if percent() < t - 0.001:
			return t
	return 100.0

func next_tier_label() -> String:
	var level: int = tier_level()
	if level >= Chapter1Config.TIER_THRESHOLDS.size():
		return "已满"
	return "下一档 %d%%" % int(Chapter1Config.TIER_THRESHOLDS[level])

func claim_rewards() -> Array[float]:
	var out: Array[float] = []
	var p: float = percent()
	for t in Chapter1Config.TIER_THRESHOLDS:
		var key: String = str(int(t))
		if p >= t - 0.001 and not bool(rewards.get(key, false)):
			rewards[key] = true
			out.append(t)
	return out

func reward_granted(value: float) -> bool:
	return bool(rewards.get(str(int(value)), false))

func built_points() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in Chapter1Config.EXPLORATION_POINTS:
		var id: String = str(p["id"])
		out.append({
			"id": id,
			"name": str(p.get("name", "")),
			"kind": str(p.get("kind", "")),
			"weight": int(p.get("weight", 0)),
			"pos": [float(p["pos"].x), float(p["pos"].y), float(p["pos"].z)],
			"radius": float(p.get("radius", 0.0)),
			"interact": str(p.get("interact", "")),
			"explored": is_explored(id),
			"hint": str(p.get("hint", "")),
		})
	return out

func pending_points() -> Array:
	var out: Array = []
	for p in Chapter1Config.EXPLORATION_POINTS:
		if not is_explored(str(p["id"])):
			out.append({"id": str(p["id"]), "name": str(p.get("name", "")), "weight": int(p.get("weight", 0))})
	return out

func get_hooks() -> Dictionary:
	return {
		"exploration_percent": percent(),
		"exploration_percent_int": percent_int(),
		"exploration_weight_done": weight_done(),
		"exploration_weight_total": total_weight(),
		"exploration_done_count": done_count(),
		"exploration_total_count": total_count(),
		"exploration_tier": tier_level(),
		"exploration_next_tier": next_tier_value(),
		"exploration_next_tier_label": next_tier_label(),
		"exploration_points": built_points(),
		"exploration_pending": pending_points(),
		"exploration_rewards": rewards.duplicate(true),
		"exploration_order": order.duplicate(),
	}
