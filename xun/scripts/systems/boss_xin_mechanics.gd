## BossXinMechanics 第五章隐藏支线 Boss「鑫」专属机制控制器
## 口径依据：《醺·第五章无月天井与隐藏Boss「鑫」设定稿》（v0.1，方案 A）。
## 数据驱动：阶段阈值读 bosses.csv xin 行（100/80/50）；机制参数读 boss_special_mech.csv boss_id=xin。
## 控制器只跑状态机与回执，不直接改战斗公式；伤害/受击/引雷落地由 BattleManager 接入。
## 已定规则：四阶段（刺剑 / 长直刀 / 斩马刀 / 第七次死亡收尾）、黄符叠层封顶 4、
## 二阶段硬化成 1 层符台、三阶段引雷避雷、第四阶段锁 1 点血与 7 次死亡计数。
## 未定数值（伤害/回血/流血/麻痹/引雷间隔/符台高度最终值）落可调配置，以实机战斗调优为准。

extends RefCounted
class_name BossXinMechanics

const XIN_ID := "xin"

## 四角硬化符台占位矩形（战斗场地 1600×900；世界层另用同比例院子布局）。
const PLATFORM_RECTS: Array = [
	Rect2(260.0, 560.0, 150.0, 70.0),
	Rect2(620.0, 560.0, 150.0, 70.0),
	Rect2(980.0, 560.0, 150.0, 70.0),
	Rect2(1340.0, 560.0, 150.0, 70.0),
]

var boss_id: String = ""
var chapter: int = 5
var _dt: Node = null
var _mech: Dictionary = {}

## 阶段 1 刺剑 / 2 长直刀 / 3 斩马刀 / 4 收尾结算。
var phase: int = 1
var phase2_pct: float = 80.0
var phase3_pct: float = 50.0
var fury_pct: float = 20.0

# —— 一阶段：刺剑 / 黄符 ——
var opening_block_only: float = 5.0       # 开场 5 秒内只能格挡
var opening_remaining: float = 0.0
var perfect_block_hp_pct: float = 1.0     # 完美格挡扣鑫 1% 血
var perfect_block_stagger: float = 5.0    # 完美格挡 5 秒僵直
var stagger_remaining: float = 0.0
var talisman_interval: float = 10.0        # 每约 10 秒一波落符
var talisman_max_stack: int = 4
var talisman_stacks: Array = [0, 0, 0, 0] # 四角固定叠层，不随机
var _talisman_timer: float = 0.0
var heal_on_hit_pct: float = 3.0          # 低于 80% 击中回血 = 本次伤害 3%
var no_execute_timer: float = 30.0        # 格挡失败后鑫 30 秒内不处决
var _no_execute_remaining: float = 0.0

# —— 二阶段：长直刀 / 积水 / 硬化符台 / 流血连击 ——
var rain_flood_delay: float = 15.0
var rain_timer: float = 0.0
var flooded: bool = false
var hardened_platform_height: int = 1
var talismans_hardened: bool = false
var bleed_execute_count: int = 5
var combo: int = 0
var combo_no_hit: float = 6.0
var _combo_no_hit_timer: float = 0.0
var block_cooldown: float = 13.0           # 认真：鑫格挡冷却 13 秒
var _xin_block_cooldown: float = 0.0

# —— 三阶段：斩马刀 / 雷电 / 麻痹 / 引雷 ——
var paralysis_time: float = 1.5
var paralysis_remaining: float = 0.0
var lightning_interval: float = 40.0
var _lightning_timer: float = 0.0
var fury_heal_pct: float = 5.0
var fury_block_cooldown: float = 9.0
var fury: bool = false

# —— 第四阶段：锁血 / 七次死亡 ——
var death_count_limit: int = 7
var death_count: int = 0
var settled: bool = false
var hp_locked: bool = true

## 上一拍 tick 产出的事件，供 BattleManager 落地表现。
var last_events: Dictionary = {}


func _init(data_tables: Node = null) -> void:
	_dt = data_tables


## 按 boss_id 装载 bosses.csv 阈值与 boss_special_mech.csv 参数；缺表走兜底默认值。
func configure(id: String, data_tables: Node = null) -> void:
	boss_id = id
	if data_tables != null:
		_dt = data_tables
	_mech.clear()
	phase = 1
	chapter = 5
	phase2_pct = 80.0
	phase3_pct = 50.0
	fury_pct = 20.0
	if _dt != null:
		if _dt.has_table("bosses"):
			var boss_row: Dictionary = _dt.get_row("bosses", boss_id, "id")
			if not boss_row.is_empty():
				chapter = _dt.to_int(boss_row.get("chapter", chapter), chapter)
				phase2_pct = _dt.to_number(boss_row.get("phase2_hp", phase2_pct), phase2_pct)
				phase3_pct = _dt.to_number(boss_row.get("phase3_hp", phase3_pct), phase3_pct)
		if _dt.has_table("boss_special_mech"):
			for r in _dt.get_table("boss_special_mech"):
				if str(r.get("boss_id", "")).strip_edges() != boss_id:
					continue
				var m: String = str(r.get("mechanic", "")).strip_edges()
				if m == "":
					continue
				_mech[m] = {
					"value": r.get("value", ""),
					"unit": str(r.get("unit", "")),
					"desc": str(r.get("desc", "")),
				}
	# 从表值刷新参数（缺键回落定稿常量）
	opening_block_only = mech_param("opening_block_only", opening_block_only)
	opening_remaining = opening_block_only
	perfect_block_hp_pct = mech_param("perfect_block_hp_pct", perfect_block_hp_pct)
	perfect_block_stagger = mech_param("perfect_block_stagger", perfect_block_stagger)
	stagger_remaining = 0.0
	talisman_interval = mech_param("talisman_interval", talisman_interval)
	talisman_max_stack = maxi(1, int(round(mech_param("talisman_max_stack", talisman_max_stack))))
	talisman_stacks = [0, 0, 0, 0]
	_talisman_timer = 0.0
	heal_on_hit_pct = mech_param("heal_on_hit_pct", heal_on_hit_pct)
	no_execute_timer = mech_param("no_execute_timer", no_execute_timer)
	_no_execute_remaining = 0.0
	rain_flood_delay = mech_param("rain_flood_delay", rain_flood_delay)
	rain_timer = 0.0
	flooded = false
	hardened_platform_height = maxi(1, int(round(mech_param("hardened_platform_height", hardened_platform_height))))
	talismans_hardened = false
	bleed_execute_count = maxi(1, int(round(mech_param("bleed_execute_count", bleed_execute_count))))
	combo = 0
	combo_no_hit = mech_param("combo_reset_no_hit", combo_no_hit)
	_combo_no_hit_timer = 0.0
	block_cooldown = mech_param("block_cooldown", block_cooldown)
	_xin_block_cooldown = 0.0
	paralysis_time = mech_param("paralysis_time", paralysis_time)
	paralysis_remaining = 0.0
	lightning_interval = mech_param("lightning_interval", lightning_interval)
	_lightning_timer = lightning_interval
	fury_pct = mech_param("fury_hp_pct", fury_pct)
	fury_heal_pct = mech_param("fury_heal_pct", fury_heal_pct)
	fury_block_cooldown = mech_param("fury_block_cooldown", fury_block_cooldown)
	fury = false
	death_count_limit = maxi(1, int(round(mech_param("death_count_limit", death_count_limit))))
	death_count = 0
	settled = false
	hp_locked = true
	last_events = {}


func mech_param(key: String, fallback: float) -> float:
	if not _mech.has(key):
		return fallback
	var raw: Variant = _mech[key].get("value", fallback)
	if raw == null or str(raw).strip_edges() == "":
		return fallback
	return float(raw)


## 每帧推进；返回事件字典。hp_pct 为鑫当前血量百分比（100–0）。
func tick(delta: float, hp_pct: float) -> Dictionary:
	var events: Dictionary = {}
	last_events = events

	# 计时器衰减
	opening_remaining = maxf(0.0, opening_remaining - delta)
	stagger_remaining = maxf(0.0, stagger_remaining - delta)
	_no_execute_remaining = maxf(0.0, _no_execute_remaining - delta)
	paralysis_remaining = maxf(0.0, paralysis_remaining - delta)
	_xin_block_cooldown = maxf(0.0, _xin_block_cooldown - delta)

	# 连击：6 秒不受击清零
	if combo > 0:
		_combo_no_hit_timer += delta
		if _combo_no_hit_timer >= combo_no_hit:
			combo = 0
			_combo_no_hit_timer = 0.0

	# 阶段推进（先到先算）
	if phase == 1:
		if hp_pct <= phase2_pct:
			_enter_phase(2, events)
	elif phase == 2:
		if hp_pct <= phase3_pct:
			_enter_phase(3, events)
	elif phase == 3:
		fury = hp_pct < fury_pct
		if hp_pct <= 0.0:
			_enter_phase(4, events)

	# 一阶段：四角按 10 秒一波落符，封顶 4 层；进二阶段不再新增
	if phase == 1 and not settled:
		_talisman_timer += delta
		if _talisman_timer >= talisman_interval:
			_talisman_timer = 0.0
			for i in range(talisman_stacks.size()):
				talisman_stacks[i] = mini(talisman_max_stack, int(talisman_stacks[i]) + 1)
			events["talisman_wave"] = true

	# 二阶段：下雨约 15 秒后地面积水；黄符湿透硬化
	if phase >= 2 and not settled:
		rain_timer += delta
		if rain_timer >= rain_flood_delay:
			if not flooded:
				flooded = true
				events["flooded"] = true
			if not talismans_hardened:
				talismans_hardened = true
				events["hardened"] = true

	# 三阶段：每 40 秒引雷到积水；站硬化符台上规避
	if phase == 3 and not settled:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = lightning_interval
			events["lightning_strike"] = true

	return events


func _enter_phase(next: int, events: Dictionary) -> void:
	var old := phase
	phase = next
	events["phase_changed"] = next
	events["old_phase"] = old
	if next == 2:
		# 进二阶段：一阶段黄符全部湿透硬化，不再新增
		talismans_hardened = true
		events["hardened"] = true
		rain_timer = 0.0
	elif next == 3:
		_lightning_timer = lightning_interval
	elif next == 4:
		# 击败后第四阶段：主角满血由 BattleManager 回满；鑫锁 1 点血
		hp_locked = true
		events["entering_phase4"] = true


## 玩家成功格挡回执。perfect=true 为完美格挡（实机完美格挡判定窗口接入前由测试/钩子驱动）。
func notify_player_block(perfect: bool) -> void:
	if settled:
		return
	if phase == 1:
		if perfect:
			# 完美格挡：扣 1% 血 + 5 秒僵直
			stagger_remaining = perfect_block_stagger
			last_events["perfect_block_damage_pct"] = perfect_block_hp_pct
		else:
			# 普通格挡：被击飞到院子（击退由 BattleManager 落地）
			last_events["block_knockback"] = true
	elif phase == 2:
		if perfect:
			combo = 0
			_combo_no_hit_timer = 0.0
			last_events["combo_reset"] = true
	elif phase == 3:
		# 成功格挡麻痹 1.5 秒，麻痹期不能再格挡；完美格挡不触发扣 1% 与僵直
		paralysis_remaining = paralysis_time
		last_events["paralysis"] = true


## 鑫格挡是否可用（二阶段「认真」起，不检查朝向；冷却 13 / 暴走 9 秒）。
func xin_block_available() -> bool:
	if phase < 2 or settled:
		return false
	return _xin_block_cooldown <= 0.0


## 记录鑫格挡了一次玩家攻击，进入冷却。
func notify_xin_blocked() -> void:
	_xin_block_cooldown = fury_block_cooldown if fury else block_cooldown


## 玩家攻击命中鑫；返回本次应回血的血量（0 表示不回血）。
func notify_boss_hit(damage: int) -> int:
	if settled or damage <= 0:
		return 0
	var ratio: float = 0.0
	if phase == 1:
		# 血量低于 80% 进入击中回血 3%
		ratio = heal_on_hit_pct
	elif phase == 3 and fury:
		ratio = fury_heal_pct
	if ratio <= 0.0:
		return 0
	return int(round(float(damage) * ratio / 100.0))


## 记一次玩家被鑫命中（流血连击累加）。返回是否触发 5 刀处决。
func notify_boss_hit_player() -> bool:
	if phase < 2 or settled:
		return false
	combo += 1
	_combo_no_hit_timer = 0.0
	return combo >= bleed_execute_count


## 玩家死亡回执（仅第四阶段接管死亡流程）。
## 返回 {revive, settled, death_count}：revive=true 满血重开、鑫血量/阶段保留；settled=true 第七次死亡收尾。
func notify_player_died() -> Dictionary:
	if phase != 4 or settled:
		return {"revive": false, "settled": false, "death_count": death_count}
	death_count += 1
	if death_count >= death_count_limit:
		settled = true
		return {"revive": false, "settled": true, "death_count": death_count}
	return {"revive": true, "settled": false, "death_count": death_count}


## 玩家位置是否站在硬化符台上（避雷判定）。
func is_on_platform(pos: Vector2) -> bool:
	if not talismans_hardened:
		return false
	for rect in PLATFORM_RECTS:
		if rect.has_point(pos):
			return true
	return false


func platform_rects() -> Array:
	return PLATFORM_RECTS.duplicate(true)


## 存档往返（与 b7h 口径一致；旧档/坏值容错回落默认）。
func to_dict() -> Dictionary:
	return {
		"phase": phase,
		"death_count": death_count,
		"settled": settled,
		"fury": fury,
		"combo": combo,
		"flooded": flooded,
		"talismans_hardened": talismans_hardened,
		"talisman_stacks": talisman_stacks.duplicate(),
		"hp_locked": hp_locked,
	}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	phase = clampi(_safe_int(d.get("phase", phase), phase), 1, 4)
	death_count = maxi(0, _safe_int(d.get("death_count", death_count), death_count))
	settled = _safe_bool(d.get("settled", settled), settled)
	fury = _safe_bool(d.get("fury", fury), fury)
	combo = maxi(0, _safe_int(d.get("combo", combo), combo))
	flooded = _safe_bool(d.get("flooded", flooded), flooded)
	talismans_hardened = _safe_bool(d.get("talismans_hardened", talismans_hardened), talismans_hardened)
	var stacks: Array = d.get("talisman_stacks", [0, 0, 0, 0])
	if stacks is Array and stacks.size() == 4:
		talisman_stacks = stacks.duplicate()
	else:
		talisman_stacks = [0, 0, 0, 0]
	hp_locked = _safe_bool(d.get("hp_locked", hp_locked), hp_locked)


func _safe_int(v: Variant, fallback: int) -> int:
	if v is int:
		return v
	if v is float:
		return int(v)
	if v is String and (v as String).is_valid_int():
		return int(v)
	return fallback


func _safe_bool(v: Variant, fallback: bool) -> bool:
	if v == null:
		return fallback
	if v is bool:
		return v
	if v is int:
		return v != 0
	if v is String:
		return (v as String) in ["true", "1", "yes"]
	return fallback
