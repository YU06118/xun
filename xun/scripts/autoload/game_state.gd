## GameState 自动加载
## 全局战斗数值、酒与醉意、复苏度与行当、境界属性、设置与 flags。
## M3a 补全：酒库存/槽位/醉意五档加成/酒量系数/中毒层数/战斗状态；
## to_dict/from_dict 把已知字段全部带上，旧档缺字段或类型错不崩。

extends Node

signal hp_changed(hp: float, max_hp: float)
signal mp_changed(mp: float, max_mp: float)
signal sanity_changed(sanity: float)
signal intox_changed(intox: float)
signal revive_changed(revive: int)
signal wine_slots_changed()
signal state_changed()
## M4-4：突破失败冷却被战斗结算解除后发出；面板据此清理旧失败反馈（规则层不依赖 UI）
signal breakthrough_cooldown_cleared()
## M4-1：等级 / 境界变化信号，供 HUD 与属性境界页刷新
signal level_changed(level: int)
signal realm_changed(realm: String)
## M4-2：属性点 / 属性变化信号，供属性境界页与 HUD 刷新
signal attr_points_changed(points: int)
signal attrs_changed()
signal stamina_changed(current: float, max_value: float)
signal stamina_denied
## from_dict 读档完成后发出；RuleManager/GhostManager/QuestManager 监听后从 flags 还原内存状态
signal state_restored()

# ---- 战斗数值（默认值，CSV 就绪后由数值系统覆盖）----
var max_hp: float = 3000.0
var hp: float = 3000.0
var max_mp: float = 100.0
var mp: float = 100.0
## 清明（v1.11 §6.4.1）：0–上限，初始 100，百戏客上限 125；随存档往返。
var sanity: float = 100.0
var attack: float = 120.0
var defense: float = 40.0
var speed: float = 220.0
var crit_rate: float = 0.05
var crit_dmg: float = 2.5
var dodge_rate: float = 0.0
var stamina: float = 100.0
var max_stamina: float = 100.0
var stamina_emitted: float = -1.0

# ---- 酒与醉意（M3a 补全）----
var wines: Dictionary = {}
var wine_slots: Array = ["zhuojiu", "qingmeiniang", "gaoliangshao", "shaodaozi"]
var wine_buffs: Dictionary = {}
var intox: float = 0.0
## 玩家中毒层数（最小实现：只做层数字段；DOT 由后续异常系统接入）
var poison_stacks: int = 0
## 是否处于战斗中（由 BattleManager 按敌人存活情况写入）
var in_battle: bool = false

# ---- 酿酒（M3c 补全）----
## 游戏内天数（最小占位；M5 接真实时间系统时替换推进入口）
var day: int = 1
## 酿酒材料库存：item_id -> 数量（type=material 的初始库存读 starting_inventory.csv）
var materials: Dictionary = {}
## 上品酒计数：wine_id -> 上品坛数（普通坛数记在 wines；喝酒优先消耗上品）
var wine_premium: Dictionary = {}
## 已记下的自酿配方 wine_id 列表
var known_recipes: Array = []
## 试错记方：wine_id -> 已试错次数（满 2 次自动记入 known_recipes）
var trial_fails: Dictionary = {}
## 在酿的一坛：{wine_id, fermented_days, stage, heat_hits: Array[bool]}；空字典表示无在酿
var active_brew: Dictionary = {}

# ---- 复苏度与行当（M3b 补全）----
var revive: int = 0
var ghost_states: Dictionary = {}
## 当前章节（规则簿/行当区块按区过滤；随存档往返）
var current_chapter: int = 1
## 祟醒保护：祟醒期间生命不低于 1（GhostManager 置位/复位）
var frenzy_protect: bool = false
var settings: Dictionary = {"intox_filter_scale": 1.0, "art_style_hd_pixel": true}

## 已确认可用的语言清单（M7 四语切换；简体/繁体/英文/日文）
const LOCALES: Array = ["zh_CN", "zh_TW", "en_US", "ja_JP"]
## 画质三档（M7）：低 / 中 / 高；旧档缺字段回落「中」
const QUALITY_TIERS: Array = ["low", "medium", "high"]
## 难度（7.7）：简单 / 普通 / 困难 / 地狱；旧档缺字段或非法值回落「普通」。「无伤」挑战档尚未接入。
const DIFFICULTIES: Array = ["easy", "normal", "hard", "hell"]
## Demo 阶段玩家可进入区域集合；正式版放开后移除本限制。序章 ch00 无独立区域。
const DEMO_OPEN_AREAS: Array[String] = ["area_01"]

# ---- 境界属性（M4 补全）----
var level: int = 1
var exp: int = 0
var realm: String = "一酌"
## M4-1 等级与境界规则系统（realm_system.gd）；状态仍存本脚本字段，随存档往返
var realm_system: RealmSystem
## M4-2 属性体系系统（stats_system.gd）；规则数值读 CSV，状态存本脚本字段
var stats_system: StatsSystem
## M4-3 天赋系统（talent_system.gd）；10 选 3、忘忧散一次换一，效果乘区/加成查询
var talent_system: TalentSystem
## M4-5 技能系统（skill_system.gd）；已学/上阵/流派状态存下方字段，随存档往返
var skill_system: SkillSystem
## 当前流派 id（classes.csv）；建角默认剑修
var sect: String = "jianxiu"
## 开局建角：姓名 / 性别 / 出身（世俗出身，区别于剧情隐藏出身 origin）。
var hero_name: String = ""
var hero_gender: String = ""
var hero_origin: String = ""
## 已学技能：skill_id -> 等级 1..5
var skill_learned: Dictionary = {}
## 上阵主动位：skill_id 列表，上限 3
var skill_loadout: Array = []
## M4-6 装备与法宝系统（equipment_system.gd）；五格装备 / 词条品阶 / 2·4 件套 / 法宝炼器蕴养器灵强化
var equipment_system: EquipmentSystem
## E1 无面戏系统（face_system.gd）；E2 吞火戏系统（fire_system.gd）；戏谱/烬谱/火粮状态随存档往返
var face_system: FaceSystem
var fire_system: FireSystem
## M5-S5 副玩法中枢（minigame_hub.gd）：钓鱼 / 种田 / 酒令骰模块实例、统计与奖励入账，随 minigames 存档段往返
var minigame_hub: MinigameHub
## M6 剧情系统（story_system.gd）：章节链 / 节点 / 四结局 / 二周目 / 隐藏出身；状态随存档往返
var story_system: StorySystem
## G-2 探索点 / 阈值奖励系统（explore_system.gd）：点位去重、档位解锁、奖励幂等结算、旧档折算与闸门
var explore_system: ExploreSystem
## 可用自由属性点：初始 10，每级 +5，60 级累计 305（§6.3 行779）
var attr_points: int = 10
## 已加点数：表41 中文属性名 -> 点数（酒量/气运键名沿用 M3a/M3c 既有口径）
var attrs: Dictionary = {}
## 消耗品库存：item_id -> 数量（type=consumable 初始库存读 starting_inventory.csv；M4-2 最小实现）
var consumables: Dictionary = {}
## 调试开关，默认关闭；面板「授予洗尘丹（调试）」按钮仅在开启时显示，不写存档
var show_debug_actions: bool = false
var talents: Array = []
## M4-3：已使用的忘忧散计数（随存档往返；库存余量见 consumables[wangyou_san]）
var talent_wangsan_used: int = 0
## M4-3：天赋是否已确认锁定（v1.3 行781：确认前可重选，确认后忘忧散一次换一）
var talent_confirmed: bool = false
## 调试开关：白盒道具入口仅在开关打开时显示；不随存档往返
var debug_mode: bool = false
## M4-4：突破失败冷却标记（下一场战斗结算后解除）；成功突破次数记账（随存档往返）
var break_cooldown: bool = false
var breakthrough_count: int = 0
var equipment: Dictionary = {}
var flags: Dictionary = {}
## v1.11 彩蛋节点：`ya_mimi` 子字典存哈喽/无视/护盾/已领节点/初遇标记；坏类型容错不崩。
var easter_egg: Dictionary = {}
## 已解锁成就稳定 ID 列表（账号层，随存档往返；Demo 骨架无独立账号库，落在这里）。
var unlocked_achievements: Array = []
## 其他道具库存：item_id -> 数量（type=other，如一坨大便；堆叠上限 99，无战斗效果）。
var misc: Dictionary = {}
## 上一次同步到的等级，用于升级差额发点，避免读档重复发放
var _sync_level: int = 1


func _ready() -> void:
	# 初始酒库存读 data/numbers/starting_inventory.csv；表缺失或为空时回落脚本默认占位（P2-2）
	_load_starting_inventory()
	if wines.is_empty():
		wines = {"zhuojiu": 3, "qingmeiniang": 2, "gaoliangshao": 2, "shaodaozi": 1}
	# M4-1：等级与境界规则系统；基准生命/攻击/防御按当前等级从 CSV 刷新（表缺失回落脚本默认值）
	var dt := get_tree().root.get_node_or_null("DataTables")
	realm_system = RealmSystem.new(self, dt)
	realm_system.level_changed.connect(func(lv: int): level_changed.emit(lv))
	realm_system.level_changed.connect(_on_realm_level_changed)
	realm_system.realm_changed.connect(func(rm: String): realm_changed.emit(rm))
	realm_system.realm_changed.connect(_on_realm_changed)
	realm_system.refresh_base_stats(self)
	# M4-2：属性体系系统；初始化 15 项属性为 0 并按境界基准 + 加点重算最终三围
	stats_system = StatsSystem.new(self, dt)
	stats_system.attr_changed.connect(func(_cn: String, _p: int): attrs_changed.emit())
	stats_system.points_changed.connect(func(p: int): attr_points_changed.emit(p))
	_reconcile_attrs()
	_sync_level = level
	# M4-3：天赋系统；已选 id 已在 talents 字段，效果由 stats_system 重算与醉意结算落点
	talent_system = TalentSystem.new(self, dt)
	talent_system.sanitize()
	# M4-5：技能系统；清洗表外/越界技能与上阵位
	skill_system = SkillSystem.new(self, dt)
	skill_system.sanitize()
	# M4-6：装备与法宝系统；旧档坏值清洗后重算三围（装备加成计入最终面板）
	equipment_system = EquipmentSystem.new(self, dt)
	equipment_system.sanitize()
	# E1/E2：无面戏 / 吞火戏系统；旧档缺字段时由各自 from_dict/sanitize 容错
	face_system = FaceSystem.new(self, dt)
	fire_system = FireSystem.new(self, dt)
	face_system.sanitize()
	fire_system.sanitize()
	# M5-S5：副玩法中枢；新档先发新手种子，旧档由 from_dict 回填
	minigame_hub = MinigameHub.new(self, dt)
	minigame_hub.seed_starter()
	# M6：剧情系统（章节链 / 结局 / 二周目）
	story_system = StorySystem.new(self, dt)
	# G-2：探索点 / 阈值奖励系统
	explore_system = ExploreSystem.new(self, dt)
	stats_system.recalc(self)


## 补齐 attrs 中缺失的表41 属性键为 0；既有键保留（兼容 M3a/M3c 直接写值的口径）
func _reconcile_attrs() -> void:
	if stats_system == null:
		return
	for cn in stats_system.attr_defs():
		if not attrs.has(cn):
			attrs[cn] = 0


# ---- 设置项（M7：语言 / 醉意滤镜 / 音频音量；存 settings 字典随存档往返）----

func get_setting(key: String, default: Variant = null) -> Variant:
	return settings.get(key, default)


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	state_changed.emit()


func get_intox_filter_scale() -> float:
	return clampf(float(settings.get("intox_filter_scale", 1.0)), 0.0, 1.0)


func set_intox_filter_scale(scale: float) -> void:
	settings["intox_filter_scale"] = clampf(scale, 0.0, 1.0)
	state_changed.emit()


## 高清像素画风开关（方案 B，P0）：默认开启；旧档缺字段或非布尔值回落开启。
## 关闭时回退旧绘制与旧镜头 zoom，保证任意阶段可回退。
func is_hd_pixel_enabled() -> bool:
	var v: Variant = settings.get("art_style_hd_pixel", true)
	if v is bool:
		return v
	return true


func set_hd_pixel_enabled(enabled: bool) -> void:
	settings["art_style_hd_pixel"] = enabled
	state_changed.emit()


## 当前语言；旧档缺字段回落简体中文。
func get_language() -> String:
	var lang := str(settings.get("language", "zh_CN"))
	return lang if LOCALES.has(lang) else "zh_CN"


func set_language(lang: String) -> void:
	var normalized := str(lang).strip_edges()
	settings["language"] = normalized if LOCALES.has(normalized) else "zh_CN"
	state_changed.emit()


## 当前画质档；旧档缺字段或非法值回落「中」。
func get_quality_tier() -> String:
	var tier := str(settings.get("quality_tier", "medium"))
	return tier if QUALITY_TIERS.has(tier) else "medium"


func set_quality_tier(tier: String) -> void:
	var normalized := str(tier).strip_edges()
	settings["quality_tier"] = normalized if QUALITY_TIERS.has(normalized) else "medium"
	state_changed.emit()


## 当前难度（7.7）；旧档缺 settings.difficulty 或值非法回落「普通」。
func get_difficulty() -> String:
	var value := str(settings.get("difficulty", "normal")).strip_edges()
	return value if DIFFICULTIES.has(value) else "normal"


func set_difficulty(value: String) -> void:
	var normalized := str(value).strip_edges()
	settings["difficulty"] = normalized if DIFFICULTIES.has(normalized) else "normal"
	state_changed.emit()


## 初始库存表：type=wine 的行写入 wines，type=material 的行写入 materials（P2-2，数值入 CSV）
func _load_starting_inventory() -> void:
	var dt := get_tree().root.get_node_or_null("DataTables")
	if dt == null:
		return
	for row in dt.get_table("starting_inventory"):
		var item_id := str(row.get("item_id", ""))
		var n := int(row.get("count", 0))
		if item_id == "" or n <= 0:
			continue
		match str(row.get("type", "")):
			"wine":
				wines[item_id] = int(wines.get(item_id, 0)) + n
			"material":
				materials[item_id] = int(materials.get(item_id, 0)) + n
			"consumable":
				consumables[item_id] = int(consumables.get(item_id, 0)) + n


## 新游戏播种初始已知配方：brewing_recipes.csv initial_known=1（§1024 初始口径）
func _seed_initial_recipes() -> void:
	if get_tree() == null:
		return
	var dt := get_tree().root.get_node_or_null("DataTables")
	if dt == null:
		return
	for row in dt.get_table("brewing_recipes"):
		if int(row.get("initial_known", 0)) == 1:
			known_recipes.append(str(row.get("wine_id", "")))


func take_damage(amount: float) -> void:
	if amount < 0.0:
		amount = 0.0
	var after := hp - amount
	# 祟醒保护：12 秒内生命不低于 1（§3.5.9）
	if frenzy_protect and after < 1.0:
		after = 1.0
	hp = max(0.0, after)
	hp_changed.emit(hp, max_hp)
	state_changed.emit()


func heal(amount: float) -> void:
	if amount < 0.0:
		amount = 0.0
	hp = min(max_hp, hp + amount)
	hp_changed.emit(hp, max_hp)
	state_changed.emit()


func restore_mp(amount: float) -> void:
	if amount < 0.0:
		amount = 0.0
	mp = min(max_mp, mp + amount)
	mp_changed.emit(mp, max_mp)


## M4-5：扣灵力；不足返回 false 且不扣（技能/大招施放入口）
func spend_mp(amount: float) -> bool:
	if amount < 0.0:
		return false
	if mp < amount:
		return false
	mp = max(0.0, mp - amount)
	mp_changed.emit(mp, max_mp)
	state_changed.emit()
	return true


# ---- 清明（v1.11 §6.4.1）----

## 清明参数读 sanity.csv；表缺失/键缺失回落脚本默认值。
func sanity_param(key: String, fallback: float) -> float:
	var dt := get_tree().root.get_node_or_null("DataTables")
	if dt != null:
		var row: Dictionary = dt.find_row("sanity", "key", key)
		if not row.is_empty():
			return _num(row.get("value", fallback), fallback)
	return fallback


## 清明上限：百戏客 125，其余 100（v1.11 §6.4.1 / §6.4.3）。
func sanity_max() -> float:
	var key := "cap_baixike" if sect == "baixike" else "cap_base"
	return sanity_param(key, 125.0 if sect == "baixike" else 100.0)


## 换脸消耗清明（v1.11 §6.4.3 表：10 清明/次）。
func sanity_face_cost() -> int:
	return int(sanity_param("face_cost", 10.0))


## 换脸清明下限（v1.11 §6.4.3 表：低于 20 不可换）。
func sanity_face_min() -> int:
	return int(sanity_param("face_min", 20.0))


## 增减清明；夹到 0..上限。
func add_sanity(v: float) -> void:
	sanity = clampf(sanity + v, 0.0, sanity_max())
	sanity_changed.emit(sanity)
	state_changed.emit()


## 扣清明；不足返回 false 且不扣。
func spend_sanity(n: float) -> bool:
	if n < 0.0:
		return false
	if sanity < n:
		return false
	sanity = max(0.0, sanity - n)
	sanity_changed.emit(sanity)
	state_changed.emit()
	return true


func is_dead() -> bool:
	return hp <= 0.0


## 战斗结束后复位生命/灵力；M3a 口径：醉意与临时酒 buff 不在战斗结束时清空，
## 醉意按脱战/战斗自然消退，buff 剩余时长继续按真实 tick 走。
func reset_combat_stats() -> void:
	heal(max_hp)
	restore_mp(max_mp)
	state_changed.emit()


# ---- M4-1 等级与境界（委托 realm_system.gd）----

## 入池经验；返回 {leveled, level, exp}
func add_exp(amount: int) -> Dictionary:
	return realm_system.add_exp(self, amount)

## 是否达到突破条件（成功率/材料判定归 M4-4）
func can_breakthrough() -> bool:
	return realm_system.can_breakthrough(self)

## 占位突破接口（完整判定归 M4-4）；返回 {ok, realm, level}
func apply_breakthrough() -> Dictionary:
	return realm_system.apply_breakthrough(self)

## 突破闸门回执（M4-4）；返回 {ok, reason, next_realm, materials_required, success_rate, on_cooldown}
func breakthrough_ready() -> Dictionary:
	return realm_system.breakthrough_ready(self)

## 突破成功率（M4-4）
func breakthrough_success_rate() -> float:
	return realm_system.breakthrough_success_rate(self)

## 提交突破（M4-4）；rng/roll 注入用于确定性复现成功 / 失败两路
func attempt_breakthrough(rng = null, roll: float = -1.0) -> Dictionary:
	return realm_system.attempt_breakthrough(self, rng, roll)

## 战斗结算后解除突破冷却（胜 / 负均解除，M4-4）
func clear_breakthrough_cooldown() -> void:
	break_cooldown = false
	state_changed.emit()
	breakthrough_cooldown_cleared.emit()

## 当前等级基准生命/攻击/防御
func base_attrs() -> Dictionary:
	return realm_system.base_attrs(level)

## 当前小阶（初/中/后）
func sub_stage() -> String:
	return realm_system.sub_stage(level)

## 当前大境等级上限
func realm_level_cap() -> int:
	return realm_system.level_cap(realm)

## 当前是否已达本境上限（等待突破）
func is_at_cap() -> bool:
	return realm_system.is_at_cap(self)

## 本级经验预算（未封顶为本境每级经验；封顶为本境累计经验）
func exp_budget() -> float:
	return realm_system.exp_budget(self)


## 醉意档位：0 清醒 / 1 微醺 / 2 半醉 / 3 大醉 / 4 醉生（§8.4 阈值 20/40/60/85）
func intox_tier() -> int:
	if intox >= 85.0:
		return 4
	if intox >= 60.0:
		return 3
	if intox >= 40.0:
		return 2
	if intox >= 20.0:
		return 1
	return 0


## 档位攻击加成（§8.4）
func intox_atk_mult() -> float:
	match intox_tier():
		1: return 1.08
		2: return 1.18
		3: return 1.30
		4: return 1.50
		_: return 1.0


## 档位暴击追加（§8.4）
func intox_crit_add() -> float:
	match intox_tier():
		2: return 0.10
		4: return 0.20
		_: return 0.0


## 当前暴击率：基础 crit_rate + 醉意档位追加，上限 60%（P1-1 接入伤害结算）
func current_crit_rate() -> float:
	return clampf(crit_rate + intox_crit_add(), 0.0, 0.60)


## 档位移速加成（§8.4：微醺 +5%；其余档位无移速加成）
func intox_speed_mult() -> float:
	match intox_tier():
		1: return 1.05
		_: return 1.0


## 隐藏物可见性（§8.4：大醉看部分=level 1；醉生看全部=level 2；占位接口，M3b 接隐藏物）
func can_see_hidden(level: int) -> bool:
	match intox_tier():
		3: return level <= 1
		4: return true
		_: return false


## 天赋酒量点数（t7 大酒量 酒量 +20）；系统缺失时回落 0
func _talent_liquor() -> int:
	if talent_system != null:
		return talent_system.liquor_points()
	return 0


## 酒量：每点醉意增长 −0.5%，下限 50%（§6.2）；t8 千杯不醉醉意增长 −25% 在乘区再叠一层
func intox_gain_multiplier() -> float:
	var points := float(attrs.get("酒量", 0)) + _talent_liquor()
	var base := clampf(1.0 - 0.005 * points, 0.5, 1.0)
	var mult := base
	if talent_system != null:
		mult *= talent_system.intox_gain_mult()
	return clampf(mult, 0.0, 1.0)


## 酒量：每点酒回复 +0.5%，上限 +50%（§6.2）
func wine_heal_multiplier() -> float:
	var points := float(attrs.get("酒量", 0)) + _talent_liquor()
	return clampf(1.0 + 0.005 * points, 1.0, 1.5)


func add_intox(v: float) -> void:
	# 醉意增长乘酒量系数；消退（v<0）不乘系数，避免酒量加成反向延缓退醉
	if v > 0.0:
		v *= intox_gain_multiplier()
	intox = clamp(intox + v, 0.0, 100.0)
	intox_changed.emit(intox)
	state_changed.emit()


## 不乘酒量系数的绝对醉意增减（祟醒结束「醉意加 20」口径：§3.5.9 表 15 / §8.3.3 表 53）
func add_intox_absolute(v: float) -> void:
	intox = clamp(intox + v, 0.0, 100.0)
	intox_changed.emit(intox)
	state_changed.emit()


func add_poison(n: int) -> void:
	poison_stacks = clamp(poison_stacks + n, 0, 10)


func clear_poison() -> void:
	poison_stacks = 0


func add_wine(id: String, n: int = 1) -> void:
	if id == "" or n <= 0:
		return
	wines[id] = int(wines.get(id, 0)) + n
	wine_slots_changed.emit()


## 上品酒计数 +n（与 wines 总数同步增加；出酒时由 Brewing 调用）
func add_wine_premium(id: String, n: int = 1) -> void:
	if id == "" or n <= 0:
		return
	wine_premium[id] = int(wine_premium.get(id, 0)) + n
	wine_slots_changed.emit()


## 消耗一坛酒：优先消耗上品；返回消耗品质（premium/common），无库存返回空串
func consume_wine(id: String) -> String:
	if int(wines.get(id, 0)) <= 0:
		return ""
	var left := int(wines[id]) - 1
	if left <= 0:
		wines.erase(id)
	else:
		wines[id] = left
	var quality := "common"
	if int(wine_premium.get(id, 0)) > 0:
		quality = "premium"
		var p_left := int(wine_premium[id]) - 1
		if p_left <= 0:
			wine_premium.erase(id)
		else:
			wine_premium[id] = p_left
	wine_slots_changed.emit()
	return quality


## 材料计数（容错：非数字回落 0）
func material_count(id: String) -> int:
	return int(_num(materials.get(id, 0), 0.0))


## 材料是否足量；不足返回 false 且不扣材料
func has_materials(req: Dictionary) -> bool:
	for mat_id in req:
		if material_count(str(mat_id)) < int(req[mat_id]):
			return false
	return true


## 扣材料；足量才扣，返回是否成功（失败回滚：不扣任何材料）
func consume_materials(req: Dictionary) -> bool:
	if not has_materials(req):
		return false
	for mat_id in req:
		var left := material_count(str(mat_id)) - int(req[mat_id])
		if left <= 0:
			materials.erase(str(mat_id))
		else:
			materials[str(mat_id)] = left
	return true


# ---- M4-2 消耗品库存（洗尘丹等）----

## 消耗品计数（容错：非数字回落 0）
func consumable_count(id: String) -> int:
	return int(_num(consumables.get(id, 0.0), 0.0))


## 增补消耗品 n 个
func add_consumable(id: String, n: int = 1) -> void:
	if id == "" or n <= 0:
		return
	consumables[id] = consumable_count(id) + n


## 消耗 1 个消耗品；无库存返回 false 且不扣
func consume_consumable(id: String) -> bool:
	if consumable_count(id) <= 0:
		return false
	var left := consumable_count(id) - 1
	if left <= 0:
		consumables.erase(id)
	else:
		consumables[id] = left
	return true


## 天赋选择/卸下/替换后立刻重算三围并刷新 HUD/面板（P1-1）；避免落到下一次读档/升级/加点才刷新
func recalc_after_talent_change() -> void:
	if stats_system != null:
		stats_system.recalc(self)
	hp = clamp(hp, 0.0, max_hp)
	mp = clamp(mp, 0.0, max_mp)
	hp_changed.emit(hp, max_hp)
	mp_changed.emit(mp, max_mp)
	attrs_changed.emit()
	state_changed.emit()


## M4-6：装备/法宝穿卸、炼器、蕴养、器灵、强化后立刻重算三围并刷新 HUD/面板
func recalc_after_equipment_change() -> void:
	if stats_system != null:
		stats_system.recalc(self)
	hp = clamp(hp, 0.0, max_hp)
	mp = clamp(mp, 0.0, max_mp)
	hp_changed.emit(hp, max_hp)
	mp_changed.emit(mp, max_mp)
	attrs_changed.emit()
	state_changed.emit()


## M4-1 升级回执：按新旧等级差额补发属性点，再按基准 + 加点重算三围（加点加成不在同会话丢失）；读档/突破不走这里，避免重复发放
func _on_realm_level_changed(new_level: int) -> void:
	if stats_system != null:
		stats_system.on_level_up(self, _sync_level, new_level)
		stats_system.recalc(self)
	_sync_level = new_level


## 突破回执：切换境界、等级落到新境下限后，重算基准 + 加点，保留已分配加成
func _on_realm_changed(_realm: String) -> void:
	if stats_system != null:
		stats_system.recalc(self)


## 存档：已知字段全部序列化
func to_dict() -> Dictionary:
	return {
		"max_hp": max_hp,
		"hp": hp,
		"max_mp": max_mp,
		"mp": mp,
		"sanity": sanity,
		"attack": attack,
		"defense": defense,
		"speed": speed,
		"crit_rate": crit_rate,
		"crit_dmg": crit_dmg,
		"dodge_rate": dodge_rate,
		"wines": wines.duplicate(true),
		"wine_slots": wine_slots.duplicate(),
		"wine_buffs": wine_buffs.duplicate(true),
		"intox": intox,
		"poison_stacks": poison_stacks,
		"in_battle": in_battle,
		"revive": revive,
		"ghost_states": ghost_states.duplicate(true),
		"current_chapter": current_chapter,
		"frenzy_protect": frenzy_protect,
		"settings": settings.duplicate(true),
		"day": day,
		"materials": materials.duplicate(true),
		"wine_premium": wine_premium.duplicate(true),
		"known_recipes": known_recipes.duplicate(),
		"trial_fails": trial_fails.duplicate(true),
		"active_brew": active_brew.duplicate(true),
		"level": level,
		"exp": exp,
		"realm": realm,
		"attr_points": attr_points,
		"attrs": attrs.duplicate(true),
		"consumables": consumables.duplicate(true),
		"talents": talents.duplicate(),
		"talent_wangsan_used": talent_wangsan_used,
		"talent_confirmed": talent_confirmed,
		"sect": sect,
		"hero_name": hero_name,
		"hero_gender": hero_gender,
		"hero_origin": hero_origin,
		"skill_learned": skill_learned.duplicate(true),
		"skill_loadout": skill_loadout.duplicate(),
		"break_cooldown": break_cooldown,
		"breakthrough_count": breakthrough_count,
		"equipment": equipment.duplicate(true),
		"face_state": face_system.to_dict() if face_system != null else {},
		"fire_state": fire_system.to_dict() if fire_system != null else {},
		"story": story_system.to_dict() if story_system != null else {},
		"flags": flags.duplicate(true),
		"easter_egg": easter_egg.duplicate(true),
		"unlocked_achievements": unlocked_achievements.duplicate(),
		"misc": misc.duplicate(true),
		"minigames": minigame_hub.to_dict() if minigame_hub != null else {},
	}


## 读档：缺字段保留默认；类型错/越界做容错，不抛异常
func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	max_hp = _num(d.get("max_hp", max_hp), max_hp)
	hp = clamp(_num(d.get("hp", hp), hp), 0.0, max_hp)
	max_mp = _num(d.get("max_mp", max_mp), max_mp)
	mp = clamp(_num(d.get("mp", mp), mp), 0.0, max_mp)
	attack = _num(d.get("attack", attack), attack)
	defense = _num(d.get("defense", defense), defense)
	speed = _num(d.get("speed", speed), speed)
	crit_rate = clamp(_num(d.get("crit_rate", crit_rate), crit_rate), 0.0, 1.0)
	crit_dmg = _num(d.get("crit_dmg", crit_dmg), crit_dmg)
	dodge_rate = clamp(_num(d.get("dodge_rate", dodge_rate), dodge_rate), 0.0, 1.0)

	if d.has("wines") and d["wines"] is Dictionary:
		wines = (d["wines"] as Dictionary).duplicate(true)
	if d.has("wine_slots") and d["wine_slots"] is Array:
		wine_slots = (d["wine_slots"] as Array).duplicate()
	if d.has("wine_buffs") and d["wine_buffs"] is Dictionary:
		wine_buffs = (d["wine_buffs"] as Dictionary).duplicate(true)
	intox = clamp(_num(d.get("intox", intox), intox), 0.0, 100.0)
	poison_stacks = clamp(int(_num(d.get("poison_stacks", poison_stacks), poison_stacks)), 0, 10)
	in_battle = bool(d.get("in_battle", in_battle))
	revive = clamp(int(_num(d.get("revive", revive), revive)), 0, 3)
	current_chapter = int(_num(d.get("current_chapter", current_chapter), current_chapter))
	frenzy_protect = bool(d.get("frenzy_protect", frenzy_protect))
	if d.has("ghost_states") and d["ghost_states"] is Dictionary:
		ghost_states = (d["ghost_states"] as Dictionary).duplicate(true)
	if d.has("settings") and d["settings"] is Dictionary:
		settings.merge((d["settings"] as Dictionary), true)

	# ---- 酿酒字段（M3c）：缺字段回落默认；类型错/越界容错，不崩 ----
	day = clampi(int(_num(d.get("day", day), day)), 1, 9999)
	if d.has("materials") and d["materials"] is Dictionary:
		materials = _coerce_int_dict(d["materials"] as Dictionary)
	if d.has("wine_premium") and d["wine_premium"] is Dictionary:
		wine_premium = _coerce_int_dict(d["wine_premium"] as Dictionary)
	if d.has("known_recipes") and d["known_recipes"] is Array:
		known_recipes = (d["known_recipes"] as Array).duplicate()
	if d.has("trial_fails") and d["trial_fails"] is Dictionary:
		trial_fails = _coerce_int_dict(d["trial_fails"] as Dictionary)
	if d.has("active_brew") and d["active_brew"] is Dictionary:
		active_brew = _coerce_active_brew(d["active_brew"] as Dictionary)
	else:
		active_brew = {}

	# M4-1：境界/等级/经验容错——未知境界回落一酌；等级夹在 1..60 并对齐当前境区间；经验非负
	if realm_system == null:
		realm_system = RealmSystem.new(self)
	var realm_row: Dictionary = realm_system.realm_row(str(d.get("realm", realm)))
	if realm_row.is_empty():
		realm = "一酌"
		realm_row = realm_system.realm_row(realm)
	else:
		realm = str(d.get("realm", realm))
	var lmin := int(realm_row.get("level_min", 1))
	var lmax := mini(int(realm_row.get("level_max", RealmSystem.LEVEL_MAX)), RealmSystem.LEVEL_MAX)
	level = clampi(int(_num(d.get("level", level), level)), lmin, lmax)
	var exp_total := int(_num(realm_row.get("exp_total", 0.0), 0.0))
	exp = clampi(int(_num(d.get("exp", exp), exp)), 0, exp_total)
	attr_points = clampi(int(_num(d.get("attr_points", attr_points), attr_points)), 0, 999999)
	if d.has("attrs") and d["attrs"] is Dictionary:
		attrs = _coerce_attrs(d["attrs"] as Dictionary)
	else:
		attrs = {}
	if d.has("consumables") and d["consumables"] is Dictionary:
		consumables = _coerce_int_dict(d["consumables"] as Dictionary)
	else:
		consumables = {}
	if d.has("talents") and d["talents"] is Array:
		talents = _coerce_talents(d["talents"] as Array)
	talent_wangsan_used = clampi(int(_num(d.get("talent_wangsan_used", talent_wangsan_used), talent_wangsan_used)), 0, 999999)
	var _cf: Variant = d.get("talent_confirmed", talent_confirmed)
	talent_confirmed = bool(_cf) if _cf is bool else (int(_num(_cf, 0.0)) != 0)
	# M4-5：流派 / 已学技能 / 上阵位容错——缺字段回落默认，坏类型丢弃；表外 id 末尾由 sanitize 清掉
	sect = str(d.get("sect", sect))
	hero_name = str(d.get("hero_name", hero_name))
	hero_gender = str(d.get("hero_gender", hero_gender))
	hero_origin = str(d.get("hero_origin", hero_origin))
	sanity = clampf(_num(d.get("sanity", sanity), sanity), 0.0, sanity_max())
	if d.has("skill_learned") and d["skill_learned"] is Dictionary:
		skill_learned = _coerce_skill_learned(d["skill_learned"] as Dictionary)
	else:
		skill_learned = {}
	if d.has("skill_loadout") and d["skill_loadout"] is Array:
		skill_loadout = _coerce_string_array(d["skill_loadout"] as Array)
	else:
		skill_loadout = []
	# M4-4：冷却标记 / 突破次数容错——类型错回落默认，非布尔按 0/1 折算，次数夹到非负
	var _cd: Variant = d.get("break_cooldown", break_cooldown)
	break_cooldown = bool(_cd) if _cd is bool else (int(_num(_cd, 0.0)) != 0)
	breakthrough_count = clampi(int(_num(d.get("breakthrough_count", breakthrough_count), breakthrough_count)), 0, 999999)
	if d.has("equipment") and d["equipment"] is Dictionary:
		equipment = (d["equipment"] as Dictionary).duplicate(true)
	# E1/E2：戏谱/烬谱/火粮容错还原；缺字段回落默认，坏类型由系统层清洗
	if face_system != null and d.has("face_state") and d["face_state"] is Dictionary:
		face_system.from_dict(d["face_state"] as Dictionary)
	if fire_system != null and d.has("fire_state") and d["fire_state"] is Dictionary:
		fire_system.from_dict(d["fire_state"] as Dictionary)
	# M6：剧情系统状态还原；旧档无 story 字段时回落默认
	if story_system == null:
		story_system = StorySystem.new(self, get_tree().root.get_node_or_null("DataTables"))
	story_system.from_dict(d.get("story", {}))
	if d.has("flags") and d["flags"] is Dictionary:
		flags = (d["flags"] as Dictionary).duplicate(true)
	# G-2：旧档探索段清洗折算（去重、剔表外坏 id、保留已领奖励）
	if explore_system == null:
		explore_system = ExploreSystem.new(self, get_tree().root.get_node_or_null("DataTables"))
	explore_system.ingest_legacy(flags.get("explore", {}))
	if d.has("easter_egg") and d["easter_egg"] is Dictionary:
		easter_egg = _coerce_easter_egg(d["easter_egg"] as Dictionary)
	else:
		easter_egg = {}
	if d.has("unlocked_achievements") and d["unlocked_achievements"] is Array:
		unlocked_achievements = _coerce_string_array(d["unlocked_achievements"] as Array)
	else:
		unlocked_achievements = []
	if d.has("misc") and d["misc"] is Dictionary:
		misc = _coerce_int_dict(d["misc"] as Dictionary)
	else:
		misc = {}
	# M5-S5：副玩法中枢容错回填；缺段 / 坏类型回落默认，种田天数与 GameState.day 同源
	if minigame_hub == null:
		minigame_hub = MinigameHub.new(self, null)
	minigame_hub.restore(d.get("minigames", {}))
	minigame_hub.sync_day(day)

	# 读档口径：只按还原后的等级/境界重算基准上限与攻防；当前生命/灵力保留存档值并夹到新上限，不强制回满
	realm_system.recalc_base_only(self)
	# M4-2：补齐缺失属性键、按基准 + 加点重算最终三围；等级同步到存档值，不再补发点数
	_reconcile_attrs()
	# M4-6：装备/法宝旧档清洗（表外 id 剔除、等级与强化夹取、器灵折算）后再重算
	if equipment_system != null:
		equipment_system.sanitize()
	if stats_system != null:
		stats_system.recalc(self)
	if skill_system != null:
		skill_system.sanitize()
	if face_system != null:
		face_system.sanitize()
	if fire_system != null:
		fire_system.sanitize()
	_sync_level = level
	hp = clamp(hp, 0.0, max_hp)
	mp = clamp(mp, 0.0, max_mp)

	hp_changed.emit(hp, max_hp)
	mp_changed.emit(mp, max_mp)
	intox_changed.emit(intox)
	revive_changed.emit(revive)
	state_changed.emit()
	state_restored.emit()


func _num(v, fallback: float) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return fallback


## 属性字典容错：键转字符串、值转非负整数；表41 内的键按属性上限钳制，未知键保留
func _coerce_attrs(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in src:
		var key := str(k)
		if key == "":
			continue
		var v := clampi(int(_num(src[k], 0.0)), 0, 999999)
		if stats_system != null and stats_system.attr_defs().has(key):
			v = clampi(v, 0, stats_system.max_points(key))
		out[key] = v
	return out


## 天赋 id 列表容错：去重、丢弃表外未知 id、夹到 3 个上限；空列表保留默认
func _coerce_talents(src: Array) -> Array:
	var out: Array = []
	var dt := get_tree().root.get_node_or_null("DataTables")
	var known: Dictionary = {}
	if dt != null:
		for r in dt.get_table("talents"):
			known[str(r.get("id", ""))] = true
	# 表缺失降级路径：按契约 VALID_IDS 兜底，不保留表外未知 id（P2-6）
	if known.is_empty():
		for vid in TalentSystem.VALID_IDS:
			known[str(vid)] = true
	for v in src:
		var id := str(v)
		if id == "" or out.has(id):
			continue
		if not known.has(id):
			continue
		out.append(id)
	return out.slice(0, TalentSystem.MAX_SELECTED)


## 技能已学字典容错：键转字符串，等级夹到 1..5；非法条目丢弃
func _coerce_skill_learned(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in src:
		var key := str(k)
		if key == "":
			continue
		out[key] = clampi(int(_num(src[k], 0.0)), 1, 5)
	return out


## 库存/试错计数字典容错：键转字符串、值转非负整数；非法条目丢弃
func _coerce_int_dict(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in src:
		var key := str(k)
		if key == "":
			continue
		out[key] = clampi(int(_num(src[k], 0.0)), 0, 9999)
	return out


## 彩蛋节点容错：只保留 ya_mimi 子字典与约定字段；类型错回落默认。
func _coerce_easter_egg(src: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if src.has("ya_mimi") and src["ya_mimi"] is Dictionary:
		var ym: Dictionary = src["ya_mimi"]
		var ym_out: Dictionary = {}
		ym_out["ya_mimi_hellos"] = clampi(int(_num(ym.get("ya_mimi_hellos", 0), 0.0)), 0, 999999)
		ym_out["ya_mimi_ignores"] = clampi(int(_num(ym.get("ya_mimi_ignores", 0), 0.0)), 0, 999999)
		ym_out["ya_mimi_shields"] = clampi(int(_num(ym.get("ya_mimi_shields", 0), 0.0)), 0, 2)
		var start_met: Variant = ym.get("ya_mimi_start_met", false)
		ym_out["ya_mimi_start_met"] = bool(start_met) if start_met is bool else (int(_num(start_met, 0.0)) != 0)
		ym_out["ya_mimi_claimed_rewards"] = _coerce_string_array(ym.get("ya_mimi_claimed_rewards", []))
		out["ya_mimi"] = ym_out
	return out


## 字符串数组容错：去重、丢弃空串。
func _coerce_string_array(src: Array) -> Array:
	var out: Array = []
	for v in src:
		var s := str(v)
		if s != "" and not out.has(s):
			out.append(s)
	return out


# ---- v1.11 彩蛋 / 成就 / 其他道具 ----

## 雅咪彩蛋节点（缺字段自动补默认；坏类型容错不崩）。
func ya_mimi_node() -> Dictionary:
	if not easter_egg.has("ya_mimi") or not (easter_egg["ya_mimi"] is Dictionary):
		easter_egg["ya_mimi"] = {}
	var ym: Dictionary = easter_egg["ya_mimi"] as Dictionary
	if not ym.has("ya_mimi_hellos"):
		ym["ya_mimi_hellos"] = 0
	if not ym.has("ya_mimi_ignores"):
		ym["ya_mimi_ignores"] = 0
	if not ym.has("ya_mimi_shields"):
		ym["ya_mimi_shields"] = 0
	if not ym.has("ya_mimi_start_met"):
		ym["ya_mimi_start_met"] = false
	if not ym.has("ya_mimi_claimed_rewards"):
		ym["ya_mimi_claimed_rewards"] = []
	return ym


## 解锁成就；已解锁返回 false。
func unlock_achievement(id: String) -> bool:
	if id == "" or unlocked_achievements.has(id):
		return false
	unlocked_achievements.append(id)
	return true


func has_achievement(id: String) -> bool:
	return unlocked_achievements.has(id)


func misc_count(id: String) -> int:
	return int(_num(misc.get(id, 0.0), 0.0))


## 增补其他道具 n 个；堆叠上限 99。
func add_misc(id: String, n: int = 1) -> void:
	if id == "" or n <= 0:
		return
	misc[id] = clampi(misc_count(id) + n, 0, 99)


## 丢弃 1 个其他道具；无库存返回 false。
func consume_misc(id: String) -> bool:
	if misc_count(id) <= 0:
		return false
	var left := misc_count(id) - 1
	if left <= 0:
		misc.erase(id)
	else:
		misc[id] = left
	return true


## 在酿状态容错：字段类型错回落默认；阶段取值非法回落 ferment
func _coerce_active_brew(src: Dictionary) -> Dictionary:
	if src.is_empty():
		return {}
	var wine_id := str(src.get("wine_id", ""))
	if wine_id == "":
		return {}
	var stage := str(src.get("stage", "ferment"))
	if stage not in ["ferment", "distilled", "heat", "finished"]:
		stage = "ferment"
	var heat_hits: Array = []
	if src.has("heat_hits") and src["heat_hits"] is Array:
		for h in (src["heat_hits"] as Array):
			heat_hits.append(bool(h))
	return {
		"wine_id": wine_id,
		"fermented_days": clampi(int(_num(src.get("fermented_days", 0), 0.0)), 0, 9999),
		"stage": stage,
		"heat_hits": heat_hits,
	}


# ================= 旧 Demo 兼容层（表现层按 v13 口径重写后移除） =================
# 说明：以下槽位/标记方法仍被 main.gd 饮酒流程调用，底层走 v13 扁平字段；
# 待表现层直接读写 wine_slots/wines/flags 后可整体删除。

const WINE_SLOT_COUNT: int = 4
var _slot_cooldowns: Dictionary = {}


## 坏值清洗：清明夹到 0..上限（存档往返容错）。
func sanitize() -> void:
	sanity = clampf(sanity, 0.0, sanity_max())


func reset() -> void:
	max_hp = 3000.0
	hp = 3000.0
	max_mp = 100.0
	mp = 100.0
	sanity = sanity_param("initial", 100.0)
	attack = 120.0
	defense = 40.0
	speed = 220.0
	crit_rate = 0.05
	crit_dmg = 2.5
	dodge_rate = 0.0
	intox = 0.0
	poison_stacks = 0
	in_battle = false
	stamina = 100.0
	max_stamina = 100.0
	stamina_emitted = -1.0
	_slot_cooldowns.clear()
	flags = {}
	# M3c 酿酒状态复位：新游戏不带在酿/材料余料/上品计数/试错记录；材料按起始库存表重新装载
	materials.clear()
	wine_premium.clear()
	known_recipes.clear()
	_seed_initial_recipes()
	trial_fails.clear()
	active_brew = {}
	day = 1
	_load_starting_inventory()
	wines = {"zhuojiu": 3, "qingmeiniang": 2, "gaoliangshao": 2, "shaodaozi": 1}
	wine_slots = ["zhuojiu", "qingmeiniang", "gaoliangshao", "shaodaozi"]
	# M4-1/M4-2：新游戏重置等级、境界、经验、属性点与加点；读档不经过这里，不会重复发点
	level = 1
	exp = 0
	realm = "一酌"
	attr_points = 10
	attrs = {}
	consumables = {}
	break_cooldown = false
	breakthrough_count = 0
	easter_egg = {}
	unlocked_achievements = []
	misc = {}
	# M4-5：新游戏复位流派/已学/上阵位
	sect = "jianxiu"
	hero_name = ""
	hero_gender = ""
	hero_origin = ""
	skill_learned = {}
	skill_loadout = []
	equipment = {}
	if equipment_system != null:
		equipment_system.sanitize()
	# E1/E2：新游戏复位戏谱/烬谱/火粮与升阶标记
	if face_system != null:
		face_system.stage = "basic"
		face_system.reset_battle()
	if fire_system != null:
		fire_system.stage = "basic"
		fire_system.focus = ""
		fire_system.grains = 0
		fire_system.reset_battle()
	# M5-S5：副玩法中枢复位并重新发放新手种子
	if minigame_hub != null:
		minigame_hub.reset()
	if story_system != null:
		story_system.reset()
	if explore_system != null:
		explore_system.reset()
	_sync_level = 1
	_reconcile_attrs()
	if realm_system != null:
		realm_system.refresh_base_stats(self)
	if stats_system != null:
		stats_system.recalc(self)
	if skill_system != null:
		skill_system.sanitize()


func set_flag(k: String, v: Variant) -> void:
	flags[k] = v


## M5 八区：当前区域 / 探索度 / 封坛（存 flags，随存档往返；旧档缺字段容错）----

const AREA_DEFAULT: String = "area_01"

## 探索度四档阈值（占总探索点比例）：0 未到访 / 1 粗探 ≥30% / 2 深访 ≥70% / 3 尽览 100%。
const EXPLORE_TIER_LOW: float = 0.30
const EXPLORE_TIER_MID: float = 0.70


## 探索档位：0 未到访 / 1 粗探 / 2 深访 / 3 尽览；总数 ≤0 回落 0。
static func explore_tier(n: int, total: int) -> int:
	if total <= 0:
		return 0
	if n >= total:
		return 3
	var ratio := float(n) / float(total)
	if ratio >= EXPLORE_TIER_MID:
		return 2
	if ratio >= EXPLORE_TIER_LOW:
		return 1
	return 0

## 当前区域 id；旧档缺 current_area 或类型错回落 area_01。
func current_area_id() -> String:
	var v: Variant = flags.get("current_area", AREA_DEFAULT)
	if v is String and str(v) != "":
		return str(v)
	return AREA_DEFAULT


func set_current_area(area_id: String) -> void:
	if area_id != "":
		flags["current_area"] = area_id


## 某区域探索记录字典；类型错回落空字典。
func explore_dict(area_id: String) -> Dictionary:
	var exp: Variant = flags.get("explore", {})
	if not (exp is Dictionary):
		return {}
	var per: Variant = (exp as Dictionary).get(area_id, {})
	return per if per is Dictionary else {}


## 已探索标记列表（npc/note/隐藏物等去重记录）。
func explore_visited(area_id: String) -> Array:
	var visited: Array = explore_dict(area_id).get("visited", [])
	return visited.duplicate() if visited is Array else []


func mark_explore(area_id: String, mark: String) -> void:
	# 旧口径：规则折算 / 旧档兼容补录写入，不做点位表校验（backfill 路径保留）。
	if area_id == "" or mark == "":
		return
	if not flags.has("explore") or not (flags["explore"] is Dictionary):
		flags["explore"] = {}
	var exp: Dictionary = flags["explore"]
	if not exp.has(area_id) or not (exp[area_id] is Dictionary):
		exp[area_id] = {"visited": []}
	var per: Dictionary = exp[area_id]
	var visited: Array = per.get("visited", [])
	if not visited.has(mark):
		visited.append(mark)
	per["visited"] = visited


# ---- G-2 探索系统转发 API（World / main 接入口径）----

## 登记探索点；首次入账返回 true。点位表外 id 不入账（交互上报口径）。
func explore_discover(area_id: String, point_id: String) -> bool:
	return explore_system != null and explore_system.discover(area_id, point_id)


## 进度汇总：visited/total/ratio/tier/unlocked_rewards/pending_rewards。
func explore_progress(area_id: String) -> Dictionary:
	if explore_system == null:
		return {"visited": 0, "total": 0, "ratio": 0.0, "tier": 0, "unlocked_rewards": [], "pending_rewards": []}
	return explore_system.progress(area_id)


## 奖励领取状态：{key, threshold_pct, title, grant_type, target, unlocked, granted}
func explore_reward_state(area_id: String, reward_key: String) -> Dictionary:
	if explore_system == null:
		return {"key": reward_key, "unlocked": false, "granted": false}
	return explore_system.reward_state(area_id, reward_key)


## 结算奖励；幂等。返回 {ok, reason, reward}。
func grant_explore_reward(area_id: String, reward_key: String) -> Dictionary:
	if explore_system == null:
		return {"ok": false, "reason": "system_missing", "reward": {}}
	return explore_system.grant_reward(area_id, reward_key)


func is_explore_reward_granted(area_id: String, reward_key: String) -> bool:
	return explore_system != null and explore_system.is_reward_granted(area_id, reward_key)


## 75% 枯井洞府是否开放。
func is_dry_well_open(area_id: String) -> bool:
	return explore_system != null and explore_system.is_dry_well_open(area_id)


## 100% 残酿已捞后池底才可下。
func can_enter_pool_bottom(area_id: String) -> bool:
	return explore_system != null and explore_system.can_enter_pool_bottom(area_id)


## 主祟是否已封坛（Boss 胜利后写位；重复封坛幂等）。
func is_sealed(ghost_id: String) -> bool:
	if ghost_id == "":
		return false
	var sealed: Variant = flags.get("sealed", {})
	if not (sealed is Dictionary):
		return false
	return bool((sealed as Dictionary).get(ghost_id, false))


func set_sealed(ghost_id: String) -> void:
	if ghost_id == "":
		return
	if not flags.has("sealed") or not (flags["sealed"] is Dictionary):
		flags["sealed"] = {}
	(flags["sealed"] as Dictionary)[ghost_id] = true


## Demo 阶段该区域是否对玩家开放（区域面板/前往入口拦截用）。
func is_demo_area_open(area_id: String) -> bool:
	return DEMO_OPEN_AREAS.has(area_id)


## 区域开放闸门：area_01 默认开放；其余区需前一区主祟封坛后解锁。
## prev_ghost 由世界侧按章节-1 从 areas.csv 解析；空串视为无条件开放（容错坏数据）。
func is_area_unlocked(area_id: String, prev_ghost: String) -> bool:
	if area_id == AREA_DEFAULT:
		return true
	if prev_ghost == "":
		return true
	return is_sealed(prev_ghost)


func slot_wine_id(slot: int) -> String:
	if slot < 0 or slot >= wine_slots.size():
		return ""
	return str(wine_slots[slot])


func slot_count(slot: int) -> int:
	var id := slot_wine_id(slot)
	return int(wines.get(id, 0)) if id != "" else 0


func slot_cooldown(slot: int) -> float:
	return float(_slot_cooldowns.get(slot, 0.0))


func set_slot_cooldown(slot: int, cd: float) -> void:
	_slot_cooldowns[slot] = maxf(0.0, cd)


func consume_slot(slot: int) -> bool:
	return consume_slot_with_quality(slot) != ""

## 消耗槽位一坛酒（优先上品），返回品质 "premium"/"common"；无库存返回空串。
func consume_slot_with_quality(slot: int) -> String:
	var id := slot_wine_id(slot)
	if id == "" or slot_count(slot) <= 0:
		return ""
	return consume_wine(id)


func bump_wasted_drink() -> void:
	flags["wasted_drinks"] = int(flags.get("wasted_drinks", 0)) + 1


func is_hidden_visible(obj: Variant, _tier_id: String = "") -> bool:
	var level := 1
	if obj is Dictionary:
		level = int(obj.get("reveal_level", 1))
	return can_see_hidden(level)
