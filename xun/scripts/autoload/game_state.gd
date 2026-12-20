extends Node
## GameState：全局状态（设计书 12.4 / 5.6 / 6.1 / 8.4）
## 保存：当前章节、玩家档案、已解锁能力、系统好感、醉意、背包、货币、统计。

const WineEffects = preload("res://scripts/systems/wine_effects.gd")

signal stat_changed(stat_name: String, value: Variant)
signal intoxication_changed(value: float)
signal ability_unlocked(ability_id: String)
signal system_affinity_changed(value: int)
signal hero_profile_changed
signal wine_buffs_changed
signal wine_slots_changed
signal settings_changed

const MAX_LEVEL := 60
const MAX_INTOXICATION := 100.0

# 醉意五档边界（设计书 8.4）
const IN_TOX_TIERS: Array = [
	{"id": "sober", "name": "清醒", "min": 0.0, "max": 19.999},
	{"id": "tipsy", "name": "微醺", "min": 20.0, "max": 39.999},
	{"id": "half", "name": "半醉", "min": 40.0, "max": 59.999},
	{"id": "drunk", "name": "大醉", "min": 60.0, "max": 84.999},
	{"id": "dead_drunk", "name": "醉生", "min": 85.0, "max": 100.0},
]

var chapter: int = 1
var hero: Dictionary = {}
var flags: Dictionary = {}
var unlocked_abilities: Array = ["double_jump"]  # 骨架演示：默认给二段跳，便于试玩
var system_affinity: int = 50
var intoxication: float = 0.0
var currency: int = 0
var inventory: Array = []
var stats: Dictionary = {
	"kills": 0,
	"deaths": 0,
	"rules_broken": 0,
	"chests_opened": 0,
	"wines_drunk": 0,
	"play_seconds": 0.0,
}
var world_time: float = 8.0 * 60.0 * 60.0  # 游戏内时间（秒），默认 08:00
var flags_dirty: bool = false
var in_battle: bool = false  # 战斗中由 BattleManager 接管醉意衰减（每 8 秒 −1）

# —— 酒效状态（M3-1，详见 scripts/systems/wine_effects.gd）——
var wine_buffs: Array = []        # 持续酒 buff：{id, wine_id, name, effect_type, value, duration, remaining}
var burn_next_stacks: int = 0     # 下一次普攻附带的灼烧层数（烧刀子）
var statuses: Dictionary = {}    # 负面状态：如 {"poison": true}；解毒/忘川醪清空

# —— 快捷栏 1–4（M3-2，计划书 §5.3 / §7.1 / §8.4）——
# 每槽：{wine_id, count, cooldown}；cooldown 为剩余冷却秒数，0 表示可饮。
const WINE_SLOT_COUNT := 4
var wine_slots: Array = []

# —— 界面设置（M3-3）——
# intox_filter_scale：醉意滤镜强度 0–1（默认 1.0）；0 时只保留边缘提示。
var settings: Dictionary = {"intox_filter_scale": 1.0}


func _ready() -> void:
	reset()


func reset() -> void:
	chapter = 1
	hero = {
		"name": "江余",
		"gender": "male",
		"origin": "village",
		"sect": "sword",
		"level": 1,
		"exp": 0,
		"exp_to_next": 100,
		"hp": 1000,
		"max_hp": 1000,
		"mp": 120,
		"max_mp": 120,
		"attack": 120,
		"defense": 40,
		"crit": 5.0,
		"dodge": 0.0,
		"speed": 220.0,
		"points": 10,
	}
	unlocked_abilities = ["double_jump"]
	system_affinity = 50
	intoxication = 0.0
	currency = 0
	inventory = []
	stats = {
		"kills": 0, "deaths": 0, "rules_broken": 0, "chests_opened": 0,
		"wines_drunk": 0, "play_seconds": 0.0,
	}
	flags = {}
	world_time = 8.0 * 60.0 * 60.0
	wine_buffs = []
	burn_next_stacks = 0
	statuses = {}
	wine_slots = _default_wine_slots()
	settings = {"intox_filter_scale": 1.0}


func _process(delta: float) -> void:
	stats["play_seconds"] = float(stats.get("play_seconds", 0.0)) + delta
	# 游戏内时间：一天 24 分钟（设计书 9.6：20–30 分钟）
	world_time = fmod(world_time + delta * 3600.0 / 24.0, 86400.0)
	# 醉意自然消退：脱战每 4 秒 −1（战斗中的每 8 秒 −1 由 BattleManager 处理）
	if not in_battle:
		tick_intoxication(delta)
	# 持续酒 buff 倒计时（脱离玩家节点也照常结算，headless 单测内同样跑）
	WineEffects.tick(delta)
	# 快捷栏槽位冷却倒计时
	tick_slot_cooldowns(delta)


func tick_intoxication(delta: float) -> void:
	if intoxication > 0.0:
		var decay: float = delta / 4.0
		set_intoxication(max(0.0, intoxication - decay), true)


func set_intoxication(value: float, silent: bool = false) -> void:
	var clamped: float = clampf(value, 0.0, MAX_INTOXICATION)
	if is_equal_approx(clamped, intoxication):
		return
	intoxication = clamped
	# silent=true 用于自然消退（每帧微小变化），不发信号，由读取方按帧轮询
	if not silent:
		intoxication_changed.emit(intoxication)


## 外部（饮酒/战斗结束/读档）设置醉意后强制刷新 UI 用。
func refresh_intoxication_ui() -> void:
	intoxication_changed.emit(intoxication)


func add_intoxication(amount: float) -> void:
	# 酒量降低醉意增长：每点 −0.5%，上限 50%（设计书 6.2）
	var tolerance: float = clampf(float(hero.get("wine_capacity", 0)) * 0.005, 0.0, 0.5)
	set_intoxication(intoxication + amount * (1.0 - tolerance))


func intoxication_tier() -> Dictionary:
	for tier in IN_TOX_TIERS:
		if intoxication >= float(tier["min"]) and intoxication <= float(tier["max"]):
			return tier
	return IN_TOX_TIERS[0]


func intoxication_tier_id() -> String:
	return str(intoxication_tier()["id"])


## 醉意加成（设计书 8.4 首版）
func intoxication_bonuses() -> Dictionary:
	var tier: String = intoxication_tier_id()
	match tier:
		"tipsy":
			return {"attack_pct": 8.0, "speed_pct": 5.0, "crit": 0.0}
		"half":
			return {"attack_pct": 18.0, "speed_pct": 0.0, "crit": 10.0}
		"drunk":
			return {"attack_pct": 30.0, "speed_pct": 0.0, "crit": 0.0}
		"dead_drunk":
			return {"attack_pct": 50.0, "speed_pct": 0.0, "crit": 20.0}
	return {"attack_pct": 0.0, "speed_pct": 0.0, "crit": 0.0}


## 统一档位查询入口（M3-3）：返回当前醉意档位字典（id/name/min/max）。
func get_intox_tier() -> Dictionary:
	return intoxication_tier()


## 隐藏物可见等级：0 不可见；1 大醉可见部分；2 醉生可见全部（计划书 §8.4）。
func intox_tier_level(tier_id: String = "") -> int:
	var tid: String = tier_id if tier_id != "" else intoxication_tier_id()
	match tid:
		"drunk":
			return 1
		"dead_drunk":
			return 2
	return 0


## 半醉及以上解锁醉步追斩派生（M4 技能系统的扩展入口，此处只判档位）。
func tier_allows_combo(tier_id: String = "") -> bool:
	var tid: String = tier_id if tier_id != "" else intoxication_tier_id()
	return tid in ["half", "drunk", "dead_drunk"]


## 隐藏物可见判定：obj 需含 reveal_level（1=大醉可见，2=醉生可见）。
func is_hidden_visible(obj: Dictionary, tier_id: String = "") -> bool:
	var reveal: int = int(obj.get("reveal_level", 1))
	return reveal <= intox_tier_level(tier_id)


## 醉意滤镜强度系数（0–1，默认 1.0）；非数值 / NaN / Inf 回落 1.0，越界钳制到 0–1（旧档容错）。
func get_intox_filter_scale() -> float:
	var v: Variant = settings.get("intox_filter_scale", 1.0)
	if v is int or v is float:
		var f: float = float(v)
		if not is_finite(f):
			return 1.0
		return clampf(f, 0.0, 1.0)
	return 1.0


func set_intox_filter_scale(value: float) -> void:
	settings["intox_filter_scale"] = clampf(value, 0.0, 1.0)
	settings_changed.emit(get_intox_filter_scale())


func change_affinity(delta: int) -> void:
	system_affinity = clampi(system_affinity + delta, 0, 100)
	system_affinity_changed.emit(system_affinity)


func affinity_tier() -> String:
	if system_affinity < 25:
		return "生分"
	if system_affinity < 50:
		return "凑合"
	if system_affinity < 80:
		return "熟络"
	return "交心"


func unlock_ability(ability_id: String) -> void:
	if not unlocked_abilities.has(ability_id):
		unlocked_abilities.append(ability_id)
		ability_unlocked.emit(ability_id)


func has_ability(ability_id: String) -> bool:
	return unlocked_abilities.has(ability_id)


func set_flag(flag_name: String, value: Variant) -> void:
	flags[flag_name] = value
	flags_dirty = true
	stat_changed.emit(flag_name, value)


func get_flag(flag_name: String, default_value: Variant = null) -> Variant:
	return flags.get(flag_name, default_value)


func gain_exp(amount: int) -> void:
	hero["exp"] = int(hero.get("exp", 0)) + amount
	while int(hero["exp"]) >= int(hero.get("exp_to_next", 100)) and int(hero["level"]) < MAX_LEVEL:
		hero["exp"] = int(hero["exp"]) - int(hero["exp_to_next"])
		hero["level"] = int(hero["level"]) + 1
		hero["points"] = int(hero.get("points", 0)) + 5
		hero["max_hp"] = int(hero.get("max_hp", 1000)) + 200
		hero["max_mp"] = int(hero.get("max_mp", 120)) + 10
		hero["attack"] = int(hero.get("attack", 120)) + 12
		hero["defense"] = int(hero.get("defense", 40)) + 5
		hero["exp_to_next"] = int(float(hero.get("exp_to_next", 100)) * 1.25)
		hero["hp"] = hero["max_hp"]
		hero["mp"] = hero["max_mp"]
		stat_changed.emit("level", hero["level"])
	hero_profile_changed.emit()


func add_currency(amount: int) -> void:
	currency = max(0, currency + amount)
	stat_changed.emit("currency", currency)


func add_item(item_id: String, count: int = 1) -> void:
	for entry in inventory:
		if entry.get("id", "") == item_id:
			entry["count"] = int(entry.get("count", 0)) + count
			stat_changed.emit("inventory", inventory)
			return
	inventory.append({"id": item_id, "count": count})
	stat_changed.emit("inventory", inventory)


func count_item(item_id: String) -> int:
	for entry in inventory:
		if entry.get("id", "") == item_id:
			return int(entry.get("count", 0))
	return 0


# ——————————————————————————————— 快捷栏 1–4 ———————————————————————————————

## 默认槽位（计划书未给逐酒初始数量，首版取合理默认：浊酒/青梅酿/高粱烧/女儿红）。
func _default_wine_slots() -> Array:
	return [
		{"wine_id": "wine_crude", "count": 3, "cooldown": 0.0},
		{"wine_id": "wine_greenplum", "count": 2, "cooldown": 0.0},
		{"wine_id": "wine_sorghum", "count": 2, "cooldown": 0.0},
		{"wine_id": "wine_nverhong", "count": 1, "cooldown": 0.0},
	]


func get_wine_slots() -> Array:
	return wine_slots


func slot_wine_id(slot: int) -> String:
	if slot < 0 or slot >= wine_slots.size():
		return ""
	return str(wine_slots[slot].get("wine_id", ""))


func slot_count(slot: int) -> int:
	if slot < 0 or slot >= wine_slots.size():
		return 0
	return int(wine_slots[slot].get("count", 0))


func slot_cooldown(slot: int) -> float:
	if slot < 0 or slot >= wine_slots.size():
		return 0.0
	return float(wine_slots[slot].get("cooldown", 0.0))


func set_slot_cooldown(slot: int, seconds: float) -> void:
	if slot < 0 or slot >= wine_slots.size():
		return
	wine_slots[slot]["cooldown"] = maxf(0.0, seconds)
	wine_slots_changed.emit()


## 扣 1 瓶；数量为 0 或槽位非法返回 false，不扣。
func consume_slot(slot: int) -> bool:
	if slot < 0 or slot >= wine_slots.size():
		return false
	var c: int = int(wine_slots[slot].get("count", 0))
	if c <= 0:
		return false
	wine_slots[slot]["count"] = c - 1
	wine_slots_changed.emit()
	return true


## 入酒：同酒槽位叠加；没有则填首个空槽。返回实际入槽数量（满槽返回 0）。
func add_wine(wine_id: String, count: int = 1) -> int:
	if wine_id == "" or count <= 0:
		return 0
	for slot in wine_slots:
		if str(slot.get("wine_id", "")) == wine_id:
			slot["count"] = int(slot.get("count", 0)) + count
			wine_slots_changed.emit()
			return count
	for slot in wine_slots:
		if int(slot.get("count", 0)) <= 0:
			slot["wine_id"] = wine_id
			slot["count"] = count
			wine_slots_changed.emit()
			return count
	return 0


## 每帧推进槽位冷却；信号只在跨 0.1s 显示精度或到期清零时发出，避免每帧刷屏（P2-4）。
func tick_slot_cooldowns(delta: float) -> void:
	var notify := false
	for slot in wine_slots:
		var cd: float = float(slot.get("cooldown", 0.0))
		if cd <= 0.0:
			continue
		var before_tenth: int = int(floor(cd * 10.0))
		cd = maxf(0.0, cd - delta)
		slot["cooldown"] = cd
		var after_tenth: int = int(floor(cd * 10.0))
		if cd <= 0.0 or after_tenth != before_tenth:
			notify = true
	if notify:
		wine_slots_changed.emit()


## 记一次「白喝」：战斗中饮酒被打断，酒不生效、不扣数量（计划书 §8.4）。
func bump_wasted_drink() -> void:
	stats["wines_wasted"] = int(stats.get("wines_wasted", 0)) + 1
	stat_changed.emit("wines_wasted", stats["wines_wasted"])


func to_dict() -> Dictionary:
	return {
		"chapter": chapter,
		"hero": hero.duplicate(true),
		"flags": flags.duplicate(true),
		"unlocked_abilities": unlocked_abilities.duplicate(true),
		"system_affinity": system_affinity,
		"intoxication": intoxication,
		"currency": currency,
		"inventory": inventory.duplicate(true),
		"stats": stats.duplicate(true),
		"world_time": world_time,
		"wine_buffs": wine_buffs.duplicate(true),
		"burn_next_stacks": burn_next_stacks,
		"statuses": statuses.duplicate(true),
		"wine_slots": wine_slots.duplicate(true),
		"settings": settings.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	chapter = int(data.get("chapter", 1))
	hero = (data.get("hero", {}) as Dictionary).duplicate(true)
	flags = (data.get("flags", {}) as Dictionary).duplicate(true)
	unlocked_abilities = (data.get("unlocked_abilities", ["double_jump"]) as Array).duplicate(true)
	system_affinity = int(data.get("system_affinity", 50))
	intoxication = float(data.get("intoxication", 0.0))
	currency = int(data.get("currency", 0))
	inventory = (data.get("inventory", []) as Array).duplicate(true)
	stats = (data.get("stats", {}) as Dictionary).duplicate(true)
	world_time = float(data.get("world_time", 8.0 * 3600.0))
	# 旧档缺字段时容错回默认：酒 buff / 灼烧层数 / 负面状态
	var saved_buffs: Variant = data.get("wine_buffs", [])
	wine_buffs = (saved_buffs as Array).duplicate(true) if saved_buffs is Array else []
	var saved_burn: Variant = data.get("burn_next_stacks", 0)
	burn_next_stacks = int(float(saved_burn)) if saved_burn is int or saved_burn is float else 0
	var saved_status: Variant = data.get("statuses", {})
	statuses = (saved_status as Dictionary).duplicate(true) if saved_status is Dictionary else {}
	wine_slots = _load_wine_slots(data.get("wine_slots"))
	settings = _load_settings(data.get("settings"))
	hero_profile_changed.emit()
	wine_slots_changed.emit()
	stat_changed.emit("state_loaded", null)


## 旧档缺 wine_slots 或字段损坏时回落到默认槽位（容错）。
func _load_wine_slots(saved: Variant) -> Array:
	var defaults := _default_wine_slots()
	if not (saved is Array):
		return defaults
	var out: Array = []
	for i in range(WINE_SLOT_COUNT):
		var entry: Dictionary = defaults[i].duplicate(true)
		if i < (saved as Array).size() and saved[i] is Dictionary:
			var row: Dictionary = saved[i]
			var wid := str(row.get("wine_id", ""))
			if wid != "":
				entry["wine_id"] = wid
			var c: int = int(row.get("count", entry["count"]))
			entry["count"] = maxi(0, c)
			entry["cooldown"] = maxf(0.0, float(row.get("cooldown", 0.0)))
		out.append(entry)
	return out


## 旧档缺 settings 或字段损坏时回落到默认设置（容错）。
func _load_settings(saved: Variant) -> Dictionary:
	var defaults := {"intox_filter_scale": 1.0}
	if not (saved is Dictionary):
		return defaults.duplicate(true)
	var out: Dictionary = defaults.duplicate(true)
	var raw: Variant = saved.get("intox_filter_scale", 1.0)
	if raw is int or raw is float:
		var f: float = float(raw)
		if is_finite(f):
			out["intox_filter_scale"] = clampf(f, 0.0, 1.0)
	return out
