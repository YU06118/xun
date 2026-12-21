## CombatFormula M4-7 战斗公式与 CSV 调参模块。
## 口径对照：v1.11 §6.7 战斗公式（行876–880）、§7.6 异常状态与克制（行921–925）、
## 附录 E 表73（行1531–1535）。所有可调数值读 data/numbers/combat_rules.csv；
## 表缺失 / 缺键时回落脚本默认值并 push_warning，不崩溃。
##
## 公式（§6.7 行876–877）：
##   普攻伤害 = 攻击 × 100% × (1 − 减伤率) × 暴击倍率 × 等级压制 × 克制倍率
##   技能伤害 = 攻击 × 技能倍率 × (1 − 减伤率) × 暴击倍率 × 等级压制 × 克制倍率
## 减伤率 = 防御 / (防御 + 同级标准防御 × 3)，上限 75%（行878）。
## 等级压制：每差 1 级 ±1.5%，上限 ±30%（行879）。
## 暴击倍率：基础 250%，装备/天赋可提到 400%（行880）。
## 酒类特攻：对应酒 +50%（§7.5 行913、§7.6 行925）。
## 伤害浮动/取整：计划书未写【待定】，默认浮动 0（无浮动），取整沿用四舍五入、下限 1 点。

class_name CombatFormula
extends RefCounted

const RULES_TABLE: String = "combat_rules"

## 脚本默认值（CSV 缺表/缺键时兜底），与 combat_rules.csv 首版数值一致。
const DEFAULTS: Dictionary = {
	"standard_def_base": 40.0,
	"standard_def_per_level": 7.5,
	"defense_reduction_cap": 0.75,
	"defense_standard_mult": 3.0,
	"level_penalty_per_level": 0.015,
	"level_penalty_cap": 0.30,
	"crit_base_mult": 2.5,
	"crit_dmg_cap": 4.0,
	"weak_wine_bonus": 0.50,
	"variance_pct": 0.0,
	"burn_max_stacks": 5,
	"burn_duration": 5.0,
	"burn_dps_per_stack": 0.015,
	"poison_max_stacks": 10,
	"poison_duration": 8.0,
	"poison_dps_per_stack": 0.008,
}

## 测试注入的规则覆盖（键 -> 值）；非测试代码不要写。
static var _override: Dictionary = {}
static var _cache: Dictionary = {}
static var _cache_ready: bool = false


# ---------------- 规则取值 ----------------

static func _resolve_dt() -> Node:
	var loop := Engine.get_main_loop()
	if loop == null:
		return null
	return loop.root.get_node_or_null("DataTables")


static func _ensure_cache() -> void:
	if _cache_ready:
		return
	_cache.clear()
	_cache_ready = true
	var dt := _resolve_dt()
	if dt == null:
		push_warning("[CombatFormula] DataTables 缺失，战斗规则回落脚本默认值")
		return
	for row in dt.get_table(RULES_TABLE):
		var key := str(row.get("key", ""))
		if key == "":
			continue
		_cache[key] = row.get("value", 0)


## 取规则值；覆盖 > CSV 缓存 > 脚本默认值。缺键不抛异常。
static func rule(key: String, fallback: float) -> float:
	if _override.has(key):
		return _num(_override[key], _num(DEFAULTS.get(key, fallback), fallback))
	_ensure_cache()
	if _cache.has(key):
		return _num(_cache[key], _num(DEFAULTS.get(key, fallback), fallback))
	if DEFAULTS.has(key):
		return _num(DEFAULTS[key], fallback)
	return fallback


## 测试用：注入整组规则覆盖；clear_rules_override() 还原。
static func set_rules_override(d: Dictionary) -> void:
	_override = d.duplicate(true)


static func clear_rules_override() -> void:
	_override.clear()
	_cache.clear()
	_cache_ready = false


# ---------------- 分项公式 ----------------

## 同级标准防御：1 级基准 + 每级线性增量（1 级 40，9 级约 100；§6.7 表47）。
static func standard_defense(level: int) -> float:
	var lv := maxi(1, level)
	var base := rule("standard_def_base", 40.0)
	var per := rule("standard_def_per_level", 7.5)
	return base + clampf(float(lv - 1), 0.0, 59.0) * per


## 防御减伤率（§6.7 行878）：防御 / (防御 + 同级标准防御 × 倍数)，上限 cap。
## 防御或标准防御 ≤0 时减伤为 0，不除零。
static func defense_reduction(defense: float, standard_def: float) -> float:
	if defense <= 0.0 or standard_def <= 0.0:
		return 0.0
	var mult := rule("defense_standard_mult", 3.0)
	var cap := rule("defense_reduction_cap", 0.75)
	var reduction := defense / (defense + standard_def * mult)
	return clampf(reduction, 0.0, cap)


## 等级压制倍率（§6.7 行879）：每差 1 级 ±per_level，封顶 ±cap；返回 1 + 压制。
static func level_penalty_mult(attacker_level: int, defender_level: int) -> float:
	var per := rule("level_penalty_per_level", 0.015)
	var cap := rule("level_penalty_cap", 0.30)
	var diff := float(attacker_level - defender_level)
	return 1.0 + clampf(diff * per, -cap, cap)


## 暴击倍率（§6.7 行880）：夹在基础倍率与封顶倍率之间；未暴击由调用方取 1.0。
static func crit_multiplier(crit_dmg: float) -> float:
	var base := rule("crit_base_mult", 2.5)
	var cap := rule("crit_dmg_cap", 4.0)
	return clampf(crit_dmg, base, cap)


## 酒类特攻倍率（§7.5 行913、§7.6 行925）：目标弱点酒与当前饮用酒一致，或目标标签
## 命中攻击方当前标签，返回 1 + bonus；否则 1.0。
static func weak_wine_multiplier(target_weak_wine: String, active_wine: String,
		target_tags: Array, attacker_tags: Array) -> float:
	var bonus := rule("weak_wine_bonus", 0.50)
	if target_weak_wine != "" and active_wine != "" and target_weak_wine == active_wine:
		return 1.0 + bonus
	for t in target_tags:
		if attacker_tags.has(t):
			return 1.0 + bonus
	return 1.0


## 伤害浮动系数【待定】：计划书未写浮动口径，variance_pct 默认 0（无浮动）。
## roll ∈ [0,1]；开启浮动后在 1 ± variance_pct 之间取线性位置。
static func variance_factor(roll: float) -> float:
	var v := rule("variance_pct", 0.0)
	if v <= 0.0:
		return 1.0
	var r := clampf(roll, 0.0, 1.0)
	return 1.0 + (r * 2.0 - 1.0) * v


## 取整口径：四舍五入，伤害下限 1 点（与既有战斗结算一致）。
static func round_damage(value: float) -> int:
	return maxi(1, int(round(maxf(0.0, value))))


## 异常叠层：叠加后封顶 max_stack，下限 0（§7.6 各状态叠层上限）。
static func apply_stacks(current: int, add: int, max_stack: int) -> int:
	return mini(max_stack, maxi(0, current + add))


## DoT 单次伤害：攻击 × 层数 × 每层比例 × 拍长；下限 1 点。
static func dot_damage(attack: float, stacks: int, per_stack_ratio: float, tick: float) -> int:
	if stacks <= 0 or attack <= 0.0:
		return 0
	return maxi(1, int(round(attack * float(stacks) * per_stack_ratio * tick)))


# ---------------- 命中结算 ----------------

## 单次命中完整结算。入参 p：
##   attacker_atk: float        攻击基数（已含醉意/天赋/酒 buff 加成）
##   attacker_level: int        攻击方等级
##   defender_defense: float    防御方防御
##   defender_level: int        防御方等级
##   skill_mult: float          技能倍率（普攻 1.0）
##   crit_chance: float         暴击率 0..1
##   crit_dmg: float            暴伤倍率（缺省取基础 2.5）
##   standard_defense: float    同级标准防御（缺省按 defender_level 推算）
##   weak_wine_id: String       目标弱点酒 id
##   active_wine_id: String     攻击方当前饮用酒 id
##   target_tags: Array         目标标签
##   attacker_tags: Array        攻击方当前标签
##   extra_mult: float          外部乘区（醉意/酒 buff/天赋等，由调用方汇总）
##   crit_roll: float           暴击注入判定 0..1（<0 表示随机）
##   variance_roll: float       浮动注入判定 0..1（<0 表示随机）
## 返回：{damage, crit, reduction, penalty_mult, crit_mult, weak_mult, variance_factor, raw}
static func calc_hit(p: Dictionary) -> Dictionary:
	var atk := _num(p.get("attacker_atk", 0.0), 0.0)
	var att_lv := int(p.get("attacker_level", 1))
	var def := _num(p.get("defender_defense", 0.0), 0.0)
	var def_lv := int(p.get("defender_level", 1))
	var skill_mult := _num(p.get("skill_mult", 1.0), 1.0)
	var crit_chance := clampf(_num(p.get("crit_chance", 0.0), 0.0), 0.0, 1.0)
	var crit_dmg := _num(p.get("crit_dmg", rule("crit_base_mult", 2.5)), rule("crit_base_mult", 2.5))

	var standard_def := _num(p.get("standard_defense", -1.0), -1.0)
	if standard_def < 0.0:
		standard_def = standard_defense(def_lv)

	var reduction := defense_reduction(def, standard_def)
	var penalty := level_penalty_mult(att_lv, def_lv)

	var crit_roll := _num(p.get("crit_roll", -1.0), -1.0)
	var crit: bool
	if crit_roll >= 0.0:
		crit = crit_roll < crit_chance
	else:
		crit = randf() < crit_chance
	var c_mult := crit_multiplier(crit_dmg) if crit else 1.0

	var weak := weak_wine_multiplier(
		str(p.get("weak_wine_id", "")), str(p.get("active_wine_id", "")),
		p.get("target_tags", []), p.get("attacker_tags", []))

	var extra := _num(p.get("extra_mult", 1.0), 1.0)
	var var_roll := _num(p.get("variance_roll", -1.0), -1.0)
	var vf := variance_factor(var_roll if var_roll >= 0.0 else randf())

	var raw := atk * skill_mult * (1.0 - reduction) * penalty * c_mult * weak * extra * vf
	var damage := round_damage(raw)
	return {
		"damage": damage,
		"crit": crit,
		"reduction": reduction,
		"penalty_mult": penalty,
		"crit_mult": c_mult,
		"weak_mult": weak,
		"variance_factor": vf,
		"raw": raw,
	}


## 玩家攻击结算便捷入口。opts 透传到 calc_hit（skill_mult/tags/extra_mult/roll 等）。
static func calc_player_hit(attacker_atk: float, attacker_level: int, defender_defense: float,
		defender_level: int, crit_chance: float, crit_dmg: float, opts: Dictionary = {}) -> Dictionary:
	var p: Dictionary = {
		"attacker_atk": attacker_atk,
		"attacker_level": attacker_level,
		"defender_defense": defender_defense,
		"defender_level": defender_level,
		"crit_chance": crit_chance,
		"crit_dmg": crit_dmg,
	}
	p.merge(opts, true)
	return calc_hit(p)


## 敌人攻击结算便捷入口：敌方不 roll 暴击（沿用既有口径）。
static func calc_enemy_hit(attacker_atk: float, attacker_level: int, defender_defense: float,
		defender_level: int, opts: Dictionary = {}) -> Dictionary:
	var p: Dictionary = {
		"attacker_atk": attacker_atk,
		"attacker_level": attacker_level,
		"defender_defense": defender_defense,
		"defender_level": defender_level,
		"crit_chance": 0.0,
		"crit_dmg": rule("crit_base_mult", 2.5),
	}
	p.merge(opts, true)
	return calc_hit(p)


## 把结算伤害落到目标节点；目标无 take_damage 方法时返回 0。
static func apply_damage(target: Node, damage: int, from_position: Vector2, flash: bool = true) -> int:
	if target == null or not is_instance_valid(target):
		return 0
	if target.has_method("take_damage"):
		return int(target.take_damage(damage, from_position, flash))
	return 0


static func _num(v, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback
