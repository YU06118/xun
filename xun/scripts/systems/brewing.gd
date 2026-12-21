## 酿酒系统（M3c）
## 规则集中在本脚本：选料 → 发酵（按游戏内天数计）→ 蒸馏 → 火候三段黄区 → 出酒。
## 状态存 GameState（day / materials / wine_premium / known_recipes / trial_fails / active_brew），
## 随存档 to_dict/from_dict 往返；规则、文案、参数一律读 CSV，脚本不写死。
## 依据：v1.3 §8.5（行 1021–1025）、§8.2 自酿三酒（行 952–954、行 963）、气运容错（行 776）。

extends RefCounted
class_name Brewing

signal brew_started(wine_id: String)
signal brew_finished(result: Dictionary)

var _gs = null
var _dt = null


func _init(gs = null, dt = null) -> void:
	_gs = gs
	_dt = dt
	_sync_refs()
	init_known_recipes()


func _sync_refs() -> void:
	if _gs == null:
		var gs_node: Node = _root().get_node_or_null("GameState") if _root() != null else null
		_gs = gs_node
	if _dt == null:
		var dt_node: Node = _root().get_node_or_null("DataTables") if _root() != null else null
		_dt = dt_node


func _root() -> Node:
	var loop := Engine.get_main_loop()
	if loop == null:
		return null
	return loop.root


func _game_state():
	if _gs == null:
		_sync_refs()
	return _gs


func _data_tables():
	if _dt == null:
		_sync_refs()
	return _dt


# ---- 配置与配方读取 ----

## 读 brewing_config.csv 数值；表缺失或解析失败回落 fallback
func _config(key: String, fallback: float) -> float:
	var dt = _data_tables()
	if dt == null:
		return fallback
	var row: Dictionary = dt.find_row("brewing_config", "key", key)
	if row.is_empty():
		return fallback
	return float(row.get("value", fallback))


## 上品倍率（§1023：三次全中出上品，多 10% 效果）
func premium_multiplier() -> float:
	return _config("premium_mult", 1.10)


## 火候段数（§1023：三段火候）
func heat_segment_count() -> int:
	return int(_config("heat_segments", 3))


## 配方行；未命中返回空字典
func recipe_row(wine_id: String) -> Dictionary:
	var dt = _data_tables()
	if dt == null:
		return {}
	return dt.find_row("brewing_recipes", "wine_id", wine_id)


## 全部可自酿酒 id（自酿只允许浊酒/青梅酿/高粱烧，行 963、行 1025）
func recipe_ids() -> Array:
	var out: Array = []
	var dt = _data_tables()
	if dt == null:
		return out
	for row in dt.get_table("brewing_recipes"):
		out.append(str(row.get("wine_id", "")))
	return out


## 解析配方材料串 `id:count;id:count` -> {id: count}
func materials_of(row: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var raw := str(row.get("materials", ""))
	if raw.strip_edges() == "":
		return out
	for part in raw.split(";"):
		var kv := part.split(":")
		if kv.size() != 2:
			continue
		var mat_id := kv[0].strip_edges()
		var n := int(kv[1].strip_edges())
		if mat_id != "" and n > 0:
			out[mat_id] = n
	return out


## 配方发酵天数（游戏内天）
func required_days(wine_id: String) -> int:
	var row := recipe_row(wine_id)
	if row.is_empty():
		return 0
	return int(row.get("ferment_days", 0))


## 是否已记下配方
func is_known(wine_id: String) -> bool:
	var gs = _game_state()
	return gs != null and wine_id in gs.known_recipes


## 已记下的配方列表（只读副本）
func known_recipes() -> Array:
	var gs = _game_state()
	return (gs.known_recipes as Array).duplicate() if gs != null else []


## 初始已知配方：CSV initial_known=1；旧档已有记录时不覆盖
func init_known_recipes() -> void:
	var gs = _game_state()
	var dt = _data_tables()
	if gs == null or dt == null:
		return
	if not (gs.known_recipes as Array).is_empty():
		return
	for row in dt.get_table("brewing_recipes"):
		if int(row.get("initial_known", 0)) == 1:
			(gs.known_recipes as Array).append(str(row.get("wine_id", "")))


## 材料中文名（读 loot.csv；缺失回落 id）
func material_name(mat_id: String) -> String:
	var dt = _data_tables()
	if dt == null or mat_id == "":
		return mat_id
	var row: Dictionary = dt.find_row("loot", "id", mat_id)
	if row.is_empty():
		return mat_id
	return str(row.get("name", mat_id))


# ---- 选料 / 下单 ----

## 可行性判定；返回 {ok, reason_key, reason}。失败路径不扣材料、不写状态。
func can_brew(wine_id: String) -> Dictionary:
	var gs = _game_state()
	if gs == null:
		return {"ok": false, "reason_key": "brew.reason_no_active", "reason": _loc("brew.reason_no_active")}
	if not (gs.active_brew as Dictionary).is_empty():
		return {"ok": false, "reason_key": "brew.reason_busy", "reason": _loc("brew.reason_busy")}
	var row := recipe_row(wine_id)
	if row.is_empty():
		return {"ok": false, "reason_key": "brew.reason_unknown_wine", "reason": _loc("brew.reason_unknown_wine")}
	if not is_known(wine_id):
		return {"ok": false, "reason_key": "brew.reason_unknown_recipe", "reason": _loc("brew.reason_unknown_recipe")}
	if not gs.has_materials(materials_of(row)):
		return {"ok": false, "reason_key": "brew.reason_no_material", "reason": _loc("brew.reason_no_material")}
	return {"ok": true, "reason_key": "", "reason": ""}


## 下单酿一坛：校验通过后扣材料、进入发酵阶段；失败原样回滚
func start_brew(wine_id: String) -> Dictionary:
	var check := can_brew(wine_id)
	if not bool(check.get("ok", false)):
		return check
	var gs = _game_state()
	var row := recipe_row(wine_id)
	if not gs.consume_materials(materials_of(row)):
		return {"ok": false, "reason_key": "brew.reason_no_material", "reason": _loc("brew.reason_no_material")}
	gs.active_brew = {
		"wine_id": wine_id,
		"fermented_days": 0,
		"stage": "ferment",
		"heat_hits": [],
	}
	brew_started.emit(wine_id)
	return {"ok": true, "wine_id": wine_id}


# ---- 发酵（游戏内天数，M5 接真实时间系统时替换推进入口）----

## 推进一天；在酿的酒发酵天数 +1。返回当前天数
func advance_day() -> int:
	var gs = _game_state()
	if gs == null:
		return 1
	gs.day = int(gs.day) + 1
	var active: Dictionary = gs.active_brew
	if not active.is_empty() and str(active.get("stage", "")) == "ferment":
		active["fermented_days"] = int(active.get("fermented_days", 0)) + 1
		gs.active_brew = active
	return int(gs.day)


## 发酵进度；无在酿返回空字典
func ferment_status() -> Dictionary:
	var gs = _game_state()
	if gs == null:
		return {}
	var active: Dictionary = gs.active_brew
	if active.is_empty():
		return {}
	var wine_id := str(active.get("wine_id", ""))
	var required := required_days(wine_id)
	return {
		"wine_id": wine_id,
		"days": int(active.get("fermented_days", 0)),
		"required": required,
		"ready": int(active.get("fermented_days", 0)) >= required,
		"stage": str(active.get("stage", "")),
	}


## 发酵期满才可蒸馏
func can_distill() -> bool:
	var status := ferment_status()
	return not status.is_empty() and bool(status.get("ready", false)) and str(status.get("stage", "")) == "ferment"


## 蒸馏占位过场：期满后进入待火候阶段
func distill() -> Dictionary:
	if not can_distill():
		return {"ok": false, "reason_key": "brew.reason_not_ready", "reason": _loc("brew.reason_not_ready")}
	var gs = _game_state()
	var active: Dictionary = gs.active_brew
	active["stage"] = "distilled"
	gs.active_brew = active
	return {"ok": true}


# ---- 火候小游戏 ----

## 黄区口径：轨中心 0.5；基准半宽 + 气运 ×0.3%/点（行 776），钳在上下限内。
## 返回 {center, half, luck_points, base, min, max}
func heat_zone() -> Dictionary:
	var gs = _game_state()
	var luck := 0
	if gs != null:
		luck = int(gs.attrs.get("气运", 0))
	var cap := int(_config("luck_cap_points", 20))
	luck = clampi(luck, 0, cap)
	var base := _config("heat_base_half_width", 0.12)
	var min_w := _config("heat_min_half_width", 0.06)
	var max_w := _config("heat_max_half_width", 0.20)
	var per_point := _config("luck_per_point", 0.003)
	var half := clampf(base + per_point * luck, min_w, max_w)
	return {
		"center": 0.5,
		"half": half,
		"luck_points": luck,
		"base": base,
		"min": min_w,
		"max": max_w,
	}


## 判定 cursor（0–1）是否落在黄区内；边界按半宽闭区间
func in_heat_zone(cursor: float, half: float, center: float = 0.5) -> bool:
	return absf(cursor - center) <= half + 1e-6


## 一段火候：玩家按确认停在 cursor 位置；命中黄区计中一次。
## 三段记完进入 finished；返回 {ok, hit, segment, hits}
func stop_heat(cursor: float) -> Dictionary:
	var gs = _game_state()
	if gs == null:
		return {"ok": false, "reason_key": "brew.reason_no_active", "reason": _loc("brew.reason_no_active")}
	var active: Dictionary = gs.active_brew
	if active.is_empty() or str(active.get("stage", "")) not in ["distilled", "heat"]:
		return {"ok": false, "reason_key": "brew.reason_no_active", "reason": _loc("brew.reason_no_active")}
	var zone := heat_zone()
	var hits: Array = active.get("heat_hits", [])
	var segment := hits.size()
	if segment >= heat_segment_count():
		return {"ok": false, "reason_key": "brew.reason_busy", "reason": _loc("brew.reason_busy")}
	var hit := in_heat_zone(cursor, float(zone["half"]), float(zone["center"]))
	hits.append(hit)
	active["heat_hits"] = hits
	if hits.size() >= heat_segment_count():
		active["stage"] = "finished"
	else:
		active["stage"] = "heat"
	gs.active_brew = active
	return {"ok": true, "hit": hit, "segment": segment, "hits": hits.duplicate()}


# ---- 出酒 ----

## 结算在酿酒：三段全中 → 上品；否则普通。入库存（上品单独计数，喝酒优先消耗上品）。
func finish_brew() -> Dictionary:
	var gs = _game_state()
	if gs == null:
		return {"ok": false, "reason_key": "brew.reason_no_active", "reason": _loc("brew.reason_no_active")}
	var active: Dictionary = gs.active_brew
	if active.is_empty() or str(active.get("stage", "")) != "finished":
		return {"ok": false, "reason_key": "brew.reason_not_ready", "reason": _loc("brew.reason_not_ready")}
	var wine_id := str(active.get("wine_id", ""))
	var hits: Array = active.get("heat_hits", [])
	var quality := "premium"
	for h in hits:
		if not bool(h):
			quality = "common"
			break
	gs.add_wine(wine_id, 1)
	if quality == "premium":
		gs.add_wine_premium(wine_id, 1)
	var row := recipe_row(wine_id)
	var name := str(row.get("name", wine_id))
	gs.active_brew = {}
	var result := {"ok": true, "wine_id": wine_id, "quality": quality, "name": name}
	brew_finished.emit(result)
	return result


# ---- 试错记方（§1024：同一种配方试错两次后自动记下）----

## 试错一次该配方；满 brewing_config.trial_record_count 次自动记入已知。
## 返回 {ok, known_now, recorded, count}；未知酒种拒绝且不计次。
func attempt_trial(wine_id: String) -> Dictionary:
	var gs = _game_state()
	if gs == null:
		return {"ok": false, "reason_key": "brew.reason_no_active", "reason": _loc("brew.reason_no_active")}
	if recipe_row(wine_id).is_empty():
		return {"ok": false, "reason_key": "brew.reason_unknown_wine", "reason": _loc("brew.reason_unknown_wine")}
	if is_known(wine_id):
		return {"ok": true, "known_now": true, "recorded": false, "count": trial_count(wine_id)}
	var need := int(_config("trial_record_count", 2))
	var count := trial_count(wine_id) + 1
	gs.trial_fails[wine_id] = count
	var recorded := false
	if count >= need and not is_known(wine_id):
		(gs.known_recipes as Array).append(wine_id)
		recorded = true
	return {"ok": true, "known_now": recorded, "recorded": recorded, "count": count}


## 某配方已试错次数
func trial_count(wine_id: String) -> int:
	var gs = _game_state()
	if gs == null:
		return 0
	return int(gs.trial_fails.get(wine_id, 0))


# ---- 本地化 ----

func _loc(key: String) -> String:
	var dt = _data_tables()
	if dt == null:
		return key
	var row: Dictionary = dt.find_row("zh_CN", "key", key)
	if row.is_empty():
		return key
	var text := str(row.get("text", ""))
	return text if text != "" else key
