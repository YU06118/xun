## 探索点 / 阈值奖励系统（Demo G-2）
## 规则集中在本脚本：点位表 explore_points.csv、奖励档位 explore_rewards.csv；
## 进度去重、档位解锁、奖励幂等结算、旧档去重/折算、枯井与池底闸门。
## 状态存 GameState.flags.explore[area] = {"visited": Array, "rewards": Array}，随存档往返；
## 表缺失或读档坏类型回落容错，不抛异常。
## 依据：序章第一章剧情规划 v1.1 §3.6 表3（25 属性道具 / 50 全图标记 / 75 枯井洞府 / 100 糟魂酿+二段跳+守祠人）。

extends RefCounted
class_name ExploreSystem

## 点位被首次发现（重复发现不发）
signal point_discovered(area: String, point_id: String)
## 某档奖励刚达到阈值（未领取）
signal reward_unlocked(area: String, reward_key: String)
## 奖励已结算入账
signal reward_granted(area: String, reward_key: String, reward: Dictionary)

## 100% 残酿奖励 key（池底闸门口径）
const REWARD_RELIC: String = "relic_100"
## 75% 枯井洞府奖励 key（洞府开放口径）
const REWARD_DRY_WELL: String = "dry_well_cavern_75"

var _gs: Node = null
var _dt: Node = null


func _init(gs: Node = null, dt: Node = null) -> void:
	_gs = gs
	_dt = dt


# ---- 取数 ----

func _tables() -> Node:
	if _dt != null:
		return _dt
	var loop := Engine.get_main_loop()
	if loop == null:
		return null
	return loop.root.get_node_or_null("DataTables")


## 某区点位行（explore_points.csv）
func point_rows(area: String) -> Array[Dictionary]:
	var dt := _tables()
	if dt == null:
		return []
	var out: Array[Dictionary] = []
	for row in dt.get_table("explore_points"):
		if str(row.get("area_id", "")) == area:
			out.append(row)
	return out


## 某区点位 id 集合；表未覆盖该区（无任何行）返回 null，表示放行旧行为。
func _point_set(area: String) -> Dictionary:
	var rows := point_rows(area)
	if rows.is_empty():
		return {}
	var set: Dictionary = {}
	for row in rows:
		set[str(row.get("point_id", ""))] = true
	return set


func total_points(area: String) -> int:
	return point_rows(area).size()


## 奖励行（explore_rewards.csv），按阈值升序
func reward_rows() -> Array[Dictionary]:
	var dt := _tables()
	if dt == null:
		return []
	var rows: Array[Dictionary] = dt.get_table("explore_rewards")
	rows.sort_custom(func(a: Dictionary, b: Dictionary):
		return int(a.get("threshold_pct", 0)) < int(b.get("threshold_pct", 0)))
	return rows


func reward_row(reward_key: String) -> Dictionary:
	for row in reward_rows():
		if str(row.get("reward_key", "")) == reward_key:
			return row
	return {}


# ---- 存档段 ----

## 某区记录字典；类型错回落空字典。
func _area_dict(area: String) -> Dictionary:
	if _gs == null:
		return {}
	var exp: Variant = _gs.flags.get("explore", {})
	if not (exp is Dictionary):
		return {}
	var per: Variant = (exp as Dictionary).get(area, {})
	return per if per is Dictionary else {}


func _ensure_area(area: String) -> Dictionary:
	if not _gs.flags.has("explore") or not (_gs.flags["explore"] is Dictionary):
		_gs.flags["explore"] = {}
	var exp: Dictionary = _gs.flags["explore"]
	if not exp.has(area) or not (exp[area] is Dictionary):
		exp[area] = {"visited": [], "rewards": []}
	return exp[area]


## 已发现点位列表（去重副本）。
func visited_points(area: String) -> Array:
	var per := _area_dict(area)
	var visited: Array = per.get("visited", [])
	return visited.duplicate() if visited is Array else []


func has_point(area: String, point_id: String) -> bool:
	return visited_points(area).has(point_id)


# ---- 发现入账 ----

## 登记点位；首次入账返回 true，重复 / 表外返回 false。
## 点位表未覆盖的区（如第 7/8 章占位）放行旧口径：任意非空 id 去重入账。
func discover(area: String, point_id: String) -> bool:
	if area == "" or point_id == "" or _gs == null:
		return false
	var set := _point_set(area)
	if not set.is_empty() and not set.has(point_id):
		return false
	var per := _ensure_area(area)
	var visited: Array = per.get("visited", [])
	if visited.has(point_id):
		return false
	visited.append(point_id)
	per["visited"] = visited
	point_discovered.emit(area, point_id)
	return true


# ---- 进度与奖励 ----

## 进度汇总：visited/total/ratio/tier/unlocked_rewards/pending_rewards。
func progress(area: String) -> Dictionary:
	var visited := visited_points(area)
	var total := total_points(area)
	var ratio := 0.0
	if total > 0:
		ratio = float(visited.size()) / float(total)
	var unlocked: Array = []
	var pending: Array = []
	for row in reward_rows():
		var key := str(row.get("reward_key", ""))
		var threshold := float(row.get("threshold_pct", 0))
		if ratio * 100.0 >= threshold:
			unlocked.append(key)
			if not _reward_granted_list(area).has(key):
				pending.append(key)
				reward_unlocked.emit(area, key)
	return {
		"visited": visited.size(),
		"total": total,
		"ratio": ratio,
		"tier": _tier(visited.size(), total),
		"unlocked_rewards": unlocked,
		"pending_rewards": pending,
	}


## 奖励领取状态：{key, threshold_pct, title, grant_type, target, unlocked, granted}
func reward_state(area: String, reward_key: String) -> Dictionary:
	var row := reward_row(reward_key)
	if row.is_empty():
		return {"key": reward_key, "unlocked": false, "granted": false}
	var per := _area_dict(area)
	var rewards: Array = per.get("rewards", [])
	var granted := rewards.has(reward_key) if rewards is Array else false
	var total := total_points(area)
	var visited := visited_points(area).size()
	var ratio := 0.0 if total <= 0 else float(visited) / float(total)
	var threshold := float(row.get("threshold_pct", 0))
	return {
		"key": reward_key,
		"threshold_pct": int(row.get("threshold_pct", 0)),
		"title": str(row.get("title", "")),
		"grant_type": str(row.get("grant_type", "")),
		"target": str(row.get("target", "")),
		"unlocked": ratio * 100.0 >= threshold,
		"granted": granted,
	}


func _reward_granted_list(area: String) -> Array:
	var per := _area_dict(area)
	var rewards: Array = per.get("rewards", [])
	return rewards.duplicate() if rewards is Array else []


## 探索档位口径与 GameState.explore_tier 一致（0 未访 / 1 粗探 / 2 深访 / 3 尽览）；
## 内联避免系统脚本与 GameState 编译期循环引用。
func _tier(n: int, total: int) -> int:
	if total <= 0:
		return 0
	if n >= total:
		return 3
	var r := float(n) / float(total)
	if r >= 0.70:
		return 2
	if r >= 0.30:
		return 1
	return 0


func is_reward_granted(area: String, reward_key: String) -> bool:
	return _reward_granted_list(area).has(reward_key)


## 结算奖励；幂等。未达阈值 / 重复领取返回 {ok:false, reason}；成功返回 {ok:true, reason:"granted", reward}。
func grant_reward(area: String, reward_key: String) -> Dictionary:
	var row := reward_row(reward_key)
	if row.is_empty():
		return {"ok": false, "reason": "unknown_reward", "reward": {}}
	var st := reward_state(area, reward_key)
	if not bool(st.get("unlocked", false)):
		return {"ok": false, "reason": "threshold_not_met", "reward": st}
	if bool(st.get("granted", false)):
		return {"ok": false, "reason": "already_granted", "reward": st}

	var grant_type := str(row.get("grant_type", ""))
	var target := str(row.get("target", ""))
	var count := int(row.get("count", 1))
	var flags := str(row.get("flags", ""))
	match grant_type:
		"consumable":
			if _gs != null:
				var stock: Dictionary = _gs.consumables
				stock[target] = int(stock.get(target, 0)) + count
		"flag":
			if _gs != null:
				_gs.flags[target] = true
		"relic":
			if _gs != null:
				_gs.flags["relic:" + target] = true
				if flags.contains("double_jump"):
					_gs.flags["double_jump_unlocked"] = true
				if flags.contains("ghost_role"):
					_gs.flags["ghost_role_claimed"] = true
		_:
			pass

	var per := _ensure_area(area)
	var rewards: Array = per.get("rewards", [])
	if not rewards.has(reward_key):
		rewards.append(reward_key)
	per["rewards"] = rewards

	var reward := {
		"key": reward_key,
		"title": str(row.get("title", "")),
		"grant_type": grant_type,
		"target": target,
		"count": count,
		"flags": flags,
	}
	reward_granted.emit(area, reward_key, reward)
	return {"ok": true, "reason": "granted", "reward": reward}


# ---- 闸门 ----

## 75% 枯井洞府是否开放。
func is_dry_well_open(area: String) -> bool:
	return is_reward_granted(area, REWARD_DRY_WELL)


## 100% 残酿已捞后池底才可下；之前池面外围可逛，池底不可进入。
func can_enter_pool_bottom(area: String) -> bool:
	return is_reward_granted(area, REWARD_RELIC)


# ---- 旧档折算 / 存读档 ----

## 读档入口：清洗旧档 visited（去重、剔空、坏类型容错）；保留已领奖励。
## 表外旧口径 id（如规则折算点 rule:xxx、无前缀旧编号）不强制剔除，避免旧档进度被清空；
## 新入账的表外 id 由 discover() 拦截。达档状态由 progress 实时折算，旧档不自动补发道具。
func ingest_legacy(raw: Variant) -> void:
	if _gs == null:
		return
	if not (raw is Dictionary):
		raw = {}
	var src: Dictionary = raw as Dictionary
	if not _gs.flags.has("explore") or not (_gs.flags["explore"] is Dictionary):
		_gs.flags["explore"] = {}
	var exp: Dictionary = _gs.flags["explore"]
	for area_key in src:
		var area := str(area_key)
		var per_raw: Variant = src[area_key]
		if not (per_raw is Dictionary):
			continue
		var per_in: Dictionary = per_raw as Dictionary
		var visited_in: Array = per_in.get("visited", [])
		var visited: Array = []
		if visited_in is Array:
			for v in visited_in:
				var vid := str(v)
				if vid == "" or visited.has(vid):
					continue
				visited.append(vid)
		# 奖励 key 只保留奖励表内项，坏档奖励标记不继承
		var valid_rewards: Dictionary = {}
		for r in reward_rows():
			valid_rewards[str(r.get("reward_key", ""))] = true
		var rewards_in: Array = per_in.get("rewards", [])
		var rewards: Array = []
		if rewards_in is Array:
			for r in rewards_in:
				var rid := str(r)
				if rid != "" and valid_rewards.has(rid) and not rewards.has(rid):
					rewards.append(rid)
		exp[area] = {"visited": visited, "rewards": rewards}


## 存档段导出（与 flags.explore 同构；供 GameState to_dict 校验）。
func to_dict() -> Dictionary:
	if _gs == null:
		return {}
	var exp: Variant = _gs.flags.get("explore", {})
	return exp.duplicate(true) if exp is Dictionary else {}


## 清空探索记录（新游戏 / 测试用）。
func reset() -> void:
	if _gs != null:
		_gs.flags["explore"] = {}
