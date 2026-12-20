class_name WineEffects
extends RefCounted
## 《醺》十种酒效果引擎（计划书 §8.2 / §8.4）。
## 纯函数式静态类：不持有节点状态，所有运行时数据读写 GameState.wine_buffs /
## GameState.burn_next_stacks / GameState.statuses；世界与战斗两条路径共用同一套查询接口。
## 数据表：data/numbers/wines.csv（wine_id,name,category,price,heal_pct,mp_pct,intox_add,
## effect_type,effect_value,duration,description,quote）。
## 说明：本脚本可能作为 autoload 的预载依赖先编译，autoload 全局名此时不可见，
## 因此 GameState / DataTables 一律在运行时经 root 查找（见 _gs / _dt）。

# —— 数值常量（出处见注释）——
const QUALITY_TOP_MULTIPLIER := 1.1   # 上品品质倍率（§8.2）：回复百分比/buff 数值/灼烧层数均乘它
const BURN_STACKS_MAX := 9            # 灼烧叠加上限（烧刀子层数，防止无限叠层）
const BURN_DPS_PER_STACK := 2.0       # 每层灼烧每秒伤害（§8.2 灼烧）
const BURN_DURATION := 4.0            # 灼烧持续秒数；再次命中刷新时长（§8.2）
const BURN_TICK := 0.5                # 战斗 DoT 结算间隔（秒），BattleManager._process 内使用
const THUNDER_VS_YINXIE := 0.30       # 雷音酒：对阴邪类 +30%（§8.2）
const GHOST_SLAYER_BONUS := 0.50      # 黄泉酿：对鬼类 +50%（§8.2）
const COOLDOWN_MULT := 0.75           # 醉仙酿：技能冷却 ×0.75（§8.2；M4 技能系统接入，当前只暴露查询）
const DODGE_BONUS := 0.20             # 竹叶青：闪避 +20%（§8.2）
const DODGE_COOLDOWN_MULT := 0.8      # 闪避 buff 落地口径：翻滚冷却 ×0.8（§8.2 口径，见报告）
const DODGE_DURATION_MULT := 1.2      # 闪避 buff 落地口径：无敌/翻滚窗口 ×1.2（§8.2 口径，见报告）

# 敌人阵营：优先读 BattleEnemy.faction（monsters.csv / bosses.csv faction 列）；
# faction 为空或 none 时才回退到 enemy_id / name / description 关键字兜底。
const _YINXIE_KEYWORDS: Array = ["鬼", "魂", "傀", "尸", "魅", "魄", "祟", "妖", "邪", "蛊", "灵", "符"]
const _GHOST_KEYWORDS: Array = ["鬼", "魂", "傀", "尸", "魅", "魄", "祟", "亡灵"]


## 运行时取 GameState / DataTables autoload 节点（编译期全局名不可见，不能直接写）。
static func _gs() -> Node:
	return Engine.get_main_loop().root.get_node("GameState")


static func _dt() -> Node:
	return Engine.get_main_loop().root.get_node("DataTables")


## 饮酒结算入口。返回结果字典：applied（生效类型列表）、heal/mp（回复量）、
## buff（当前酒 buff 副本）、burn_next（剩余待普攻灼烧层数）、notes、error。
## player 可为 null：兜底直接写 GameState.hero；quality 为品质倍率（默认 1.0，上品 1.1）。
static func apply_wine(wine_id: String, player: Node = null, quality: float = 1.0) -> Dictionary:
	var result: Dictionary = {
		"applied": [],
		"heal": 0,
		"mp": 0,
		"buff": [],
		"burn_next": 0,
		"notes": [],
		"error": "",
	}
	var row: Dictionary = _dt().get_row("wines", wine_id, "wine_id")
	if row.is_empty():
		result["error"] = "酒表未收录：%s" % wine_id
		return result

	var q: float = clampf(quality, 0.5, 2.0)
	var effect_type: String = str(row.get("effect_type", ""))
	var wine_name: String = str(row.get("name", wine_id))
	var heal_pct: float = _dt().to_number(row.get("heal_pct", 0), 0.0)
	var mp_pct: float = _dt().to_number(row.get("mp_pct", 0), 0.0)
	var effect_value: float = _dt().to_number(row.get("effect_value", 0), 0.0)
	var duration: float = _dt().to_number(row.get("duration", 0), 0.0)

	match effect_type:
		"heal":
			# 浊酒：回复 25% 生命
			var amount: int = _restore(player, "hp", heal_pct, q)
			result["heal"] = amount
			result["applied"].append("heal")
		"mp":
			# 青梅酿：回复 30% 灵力
			var amount: int = _restore(player, "mp", mp_pct, q)
			result["mp"] = amount
			result["applied"].append("mp")
		"heal_cleanse":
			# 女儿红：回复 40% 生命并解毒（清空负面状态）
			var amount: int = _restore(player, "hp", heal_pct, q)
			result["heal"] = amount
			_clear_statuses()
			result["applied"].append("heal_cleanse")
			result["notes"].append("已解除负面状态")
		"cleanse_full":
			# 忘川醪：回满生命与灵力、醉意清零、清负面状态与酒 buff
			if player != null and player.has_method("refill"):
				player.call("refill")
			else:
				_gs().hero["hp"] = int(_gs().hero.get("max_hp", 0))
				_gs().hero["mp"] = int(_gs().hero.get("max_mp", 0))
				_gs().hero_profile_changed.emit()
			_gs().set_intoxication(0.0)
			_gs().wine_buffs.clear()
			_gs().burn_next_stacks = 0
			_clear_statuses()
			result["applied"].append("cleanse_full")
			result["notes"].append("醉意清零，生命灵力回满，酒 buff 与负面状态清空")
		"attack_pct":
			# 高粱烧：20s 攻击 +15%
			_add_buff(wine_id, wine_name, effect_type, effect_value * q, duration)
			result["applied"].append(effect_type)
		"dodge":
			# 竹叶青：15s 闪避 +20%
			_add_buff(wine_id, wine_name, effect_type, effect_value * q, duration)
			result["applied"].append(effect_type)
		"cooldown":
			# 醉仙酿：20s 技能冷却 −25%
			_add_buff(wine_id, wine_name, effect_type, effect_value * q, duration)
			result["applied"].append(effect_type)
		"thunder":
			# 雷音酒：30s 攻击带雷，对阴邪类 +30%
			_add_buff(wine_id, wine_name, effect_type, effect_value * q, duration)
			result["applied"].append(effect_type)
		"ghost_slayer":
			# 黄泉酿：30s 对鬼类 +50%
			_add_buff(wine_id, wine_name, effect_type, effect_value * q, duration)
			result["applied"].append(effect_type)
		"burn_next":
			# 烧刀子：下一次普攻附带 3 层灼烧（层数向下取整，可叠加，封顶 BURN_STACKS_MAX）
			var stacks: int = mini(BURN_STACKS_MAX, int(floor(effect_value * q)))
			_gs().burn_next_stacks = mini(BURN_STACKS_MAX, _gs().burn_next_stacks + stacks)
			result["burn_next"] = _gs().burn_next_stacks
			result["applied"].append(effect_type)
		_:
			result["error"] = "未知 effect_type：%s" % effect_type

	result["buff"] = _gs().wine_buffs.duplicate(true)
	return result


## 每帧由 GameState._process 调用：扣减 buff 剩余时间，到期移除；发出 wine_buffs_changed。
static func tick(delta: float) -> void:
	var gs: Node = _gs()
	if gs.wine_buffs.is_empty():
		return
	var changed := false
	for i in range(gs.wine_buffs.size() - 1, -1, -1):
		var b: Dictionary = gs.wine_buffs[i]
		b["remaining"] = float(b.get("remaining", 0.0)) - delta
		if float(b["remaining"]) <= 0.0:
			gs.wine_buffs.remove_at(i)
			changed = true
		if changed:
			gs.wine_buffs_changed.emit()


# ——————————————————————————————— 查询接口（全部实读 GameState） ———————————————————————————————

## 攻击加成百分比（如高粱烧 15）。多个同源 buff 不重复登记，按 id 刷新。
static func attack_pct() -> float:
	var total := 0.0
	for b in _gs().wine_buffs:
		if str(b.get("effect_type", "")) == "attack_pct":
			total += float(b.get("value", 0.0))
	return total


## 移速加成百分比。十种酒当前没有移速 buff；预留接口，恒为 0。
static func speed_pct() -> float:
	return 0.0


## 闪避加成百分比（竹叶青 20）。
static func dodge_pct() -> float:
	var b: Dictionary = _find_buff("dodge")
	return float(b.get("value", 0.0)) if not b.is_empty() else 0.0


## 技能冷却倍率：有醉仙酿 buff 返回 0.75，否则 1.0。供 M4 技能系统接入。
static func cooldown_mult() -> float:
	return COOLDOWN_MULT if has_buff("cooldown") else 1.0


## 暴击加成百分比。十种酒当前不提供暴击；预留接口，恒为 0。
static func crit_pct() -> float:
	return 0.0


## 雷音酒特攻：敌人属阴邪类返回 0.30，否则 0.0。优先读 faction 列，关键字仅兜底。
static func thunder_bonus_vs(enemy) -> float:
	if not has_buff("thunder"):
		return 0.0
	var fac: String = _faction(enemy)
	if fac == "yinxie":
		return THUNDER_VS_YINXIE
	if fac != "" and fac != "none":
		return 0.0
	return THUNDER_VS_YINXIE if _is_yinxie(enemy) else 0.0


## 黄泉酿特攻：敌人属鬼类返回 0.50，否则 0.0。优先读 faction 列，关键字仅兜底。
static func ghost_slayer_bonus_vs(enemy) -> float:
	if not has_buff("ghost_slayer"):
		return 0.0
	var fac: String = _faction(enemy)
	if fac == "ghost":
		return GHOST_SLAYER_BONUS
	if fac != "" and fac != "none":
		return 0.0
	return GHOST_SLAYER_BONUS if _is_ghost(enemy) else 0.0


## 取出并清零待普攻灼烧层数（下一次普攻结算时调用一次）。
static func take_burn_next_stacks() -> int:
	var stacks: int = _gs().burn_next_stacks
	_gs().burn_next_stacks = 0
	return stacks


static func has_buff(effect_type: String) -> bool:
	return not _find_buff(effect_type).is_empty()


## 当前酒 buff 副本（HUD/测试用）。
static func active_buffs() -> Array:
	return _gs().wine_buffs.duplicate(true)


# ——————————————————————————————— 内部工具 ———————————————————————————————

static func _find_buff(effect_type: String) -> Dictionary:
	for b in _gs().wine_buffs:
		if str(b.get("effect_type", "")) == effect_type:
			return b
	return {}


static func _add_buff(wine_id: String, wine_name: String, effect_type: String, value: float, duration: float) -> void:
	var gs: Node = _gs()
	for b in gs.wine_buffs:
		if str(b.get("id", "")) == wine_id:
			# 同源重复饮用：刷新数值与剩余时长，不叠加登记
			b["value"] = value
			b["duration"] = duration
			b["remaining"] = duration
			gs.wine_buffs_changed.emit()
			return
	gs.wine_buffs.append({
		"id": wine_id,
		"wine_id": wine_id,
		"name": wine_name,
		"effect_type": effect_type,
		"value": value,
		"duration": duration,
		"remaining": duration,
	})
	gs.wine_buffs_changed.emit()


## 回复生命/灵力：百分比 × 品质倍率，向下取整；玩家节点优先走 heal/restore_mp，兜底写 GameState。
static func _restore(player: Node, kind: String, pct: float, q: float) -> int:
	if pct <= 0.0:
		return 0
	var gs: Node = _gs()
	var dt: Node = _dt()
	var max_key: String = "max_hp" if kind == "hp" else "max_mp"
	var cur_key: String = "hp" if kind == "hp" else "mp"
	var max_value: int = dt.to_int(gs.hero.get(max_key, 0), 0)
	var amount: int = int(floor(float(max_value) * pct / 100.0 * q))
	if amount <= 0:
		return 0
	var applied_to_player := false
	if player != null:
		if kind == "hp" and player.has_method("heal"):
			player.call("heal", amount)
			applied_to_player = true
		elif kind == "mp" and player.has_method("restore_mp"):
			player.call("restore_mp", amount)
			applied_to_player = true
	if not applied_to_player:
		var cur: int = dt.to_int(gs.hero.get(cur_key, 0), 0)
		gs.hero[cur_key] = clampi(cur + amount, 0, max_value)
		gs.hero_profile_changed.emit()
	return amount


static func _clear_statuses() -> void:
	_gs().statuses.clear()


static func _faction(enemy) -> String:
	if enemy == null:
		return ""
	var v: Variant = enemy.get("faction")
	return str(v) if v != null else ""


static func _enemy_text(enemy) -> String:
	if enemy == null:
		return ""
	var parts: Array = []
	for key in ["enemy_id", "display_name", "description"]:
		var v: Variant = enemy.get(key)
		if v != null:
			parts.append(str(v))
	return " ".join(parts).to_lower()


static func _is_yinxie(enemy) -> bool:
	var text: String = _enemy_text(enemy)
	if text == "":
		return false
	for kw in _YINXIE_KEYWORDS:
		if text.contains(kw):
			return true
	return false


static func _is_ghost(enemy) -> bool:
	var text: String = _enemy_text(enemy)
	if text == "":
		return false
	for kw in _GHOST_KEYWORDS:
		if text.contains(kw):
			return true
	return false
