extends RefCounted


const GameConfig = preload("res://scripts/GameConfig.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")

const EXPLORATION_TOTAL: int = 100
const TIER_1: float = 25.0
const TIER_2: float = 50.0
const TIER_3: float = 75.0
const TIER_4: float = 100.0
const TIER_THRESHOLDS: Array[float] = [25.0, 50.0, 75.0, 100.0]
const TIER_NAMES: Array[String] = ["25% 属性道具", "50% 枯井方向标记", "75% 枯井入口", "100% 糟魂酿可打捞"]

# 分区锚点（64m×44m 荒村，VSlice-3D-8 白盒地基缩图）
const OLD_TREE_POS: Vector3 = Vector3(-26.5, 0.0, 12.5)
const WELL_POS: Vector3 = Vector3(25.0, 0.0, 9.0)
const BACK_PATH_POS: Vector3 = Vector3(-25.5, 0.0, -16.0)
const ASHOU_POS: Vector3 = Vector3(21.0, 0.0, 13.0)
const YARD_POS: Vector3 = Vector3(10.0, 0.0, 0.5)

const REGIONS: Array[Dictionary] = [
	{"id": "village_gate", "name": "村口/井边衔接区", "pos": Vector3(-22.0, 0.0, 15.5), "radius": 5.5},
	{"id": "village_road", "name": "村道（陈老栓/告示/失忆村民）", "pos": Vector3(-11.0, 0.0, 13.5), "radius": 7.5},
	{"id": "threshing_yard", "name": "晒谷场（精英稻草大王）", "pos": YARD_POS, "radius": 6.0},
	{"id": "wine_pool", "name": "西边酒糟池区", "pos": GameConfig.POOL_POS, "radius": 7.0},
	{"id": "shrine_arena", "name": "东/北侧祠堂 Boss 场地", "pos": Vector3(14.0, 0.0, -14.0), "radius": 10.0},
	{"id": "well_east", "name": "村东枯井", "pos": WELL_POS, "radius": 5.0},
	{"id": "back_path", "name": "后山小径（西北）", "pos": BACK_PATH_POS, "radius": 4.5},
	{"id": "cellar", "name": "枯井地窖", "pos": Vector3(0.0, 0.0, 120.0), "radius": 7.0},
]

const EXPLORATION_POINTS: Array[Dictionary] = [
	{
		"id": "old_tree", "name": "村口老槐树", "weight": 9, "kind": "inspect",
		"pos": OLD_TREE_POS, "radius": 2.0,
		"interact": "ch1_old_tree", "prompt": "按 F 看村口老槐树",
		"hint": "老槐树上刻着几行歪字：谁在夜里应了名字，谁就没回来。",
	},
	{
		"id": "chen", "name": "陈老栓（托付找阿寿）", "weight": 10, "kind": "npc",
		"pos": GameConfig.CHEN_POS, "radius": GameConfig.INTERACT_RADIUS_CHEN,
		"interact": "", "prompt": "",
		"hint": "陈老栓托你找孙子阿寿。",
	},
	{
		"id": "memory_villager", "name": "失忆村民", "weight": 9, "kind": "npc",
		"pos": PrologueConfig.MEMORY_VILLAGER_POS, "radius": PrologueConfig.MEMORY_VILLAGER_RADIUS,
		"interact": "ch1_memory_villager", "prompt": PrologueConfig.MEMORY_VILLAGER_PROMPT,
		"hint": "失忆村民：昨天吃了什么……想不起来了。",
	},
	{
		"id": "pool", "name": "酒糟池（查看）", "weight": 9, "kind": "gate",
		"pos": GameConfig.POOL_POS, "radius": GameConfig.INTERACT_RADIUS_POOL,
		"interact": "", "prompt": "",
		"hint": "池底沉着半截酒坛，酒气未聚时捞不上来。",
	},
	{
		"id": "shrine_altar", "name": "祠堂供桌", "weight": 9, "kind": "gate",
		"pos": GameConfig.ALTAR_POS, "radius": GameConfig.INTERACT_RADIUS_ALTAR,
		"interact": "", "prompt": "",
		"hint": "供桌上落着厚灰，红纸人面朝门口。",
	},
	{
		"id": "notice", "name": "祠堂告示牌", "weight": 9, "kind": "gate",
		"pos": GameConfig.NOTICE_POS, "radius": GameConfig.INTERACT_RADIUS_NOTICE,
		"interact": "", "prompt": "",
		"hint": "告示牌上写着村规与守祠人三件事。",
	},
	{
		"id": "well", "name": "村东枯井口", "weight": 10, "kind": "inspect",
		"pos": WELL_POS, "radius": 2.2,
		"interact": "ch1_well", "prompt": "按 F 看村东枯井",
		"hint": "井口被木板钉死，井下像有风。",
	},
	{
		"id": "back_path", "name": "后山小径", "weight": 9, "kind": "inspect",
		"pos": BACK_PATH_POS, "radius": 2.2,
		"interact": "ch1_back_path", "prompt": "按 F 看后山小径",
		"hint": "后山小径被雾封住了（第2章暂未开放）。",
	},
	{
		"id": "ashou", "name": "阿寿（捉迷藏）", "weight": 10, "kind": "npc",
		"pos": ASHOU_POS, "radius": 2.2,
		"interact": "ch1_ashou", "prompt": "按 F 和阿寿说话",
		"hint": "阿寿昨夜在枯井边玩捉迷藏。",
	},
	{
		"id": "three_npcs", "name": "白五 / 青阳子 / 老周", "weight": 10, "kind": "cluster",
		"pos": Vector3(-10.0, 0.0, 8.5), "radius": 0.0,
		"interact": "", "prompt": "",
		"hint": "村里三个闲人都搭过话了。",
	},
	{
		"id": "straw_king", "name": "精英 · 稻草大王", "weight": 6, "kind": "elite",
		"pos": YARD_POS, "radius": 2.8,
		"interact": "ch1_straw_king", "prompt": "按 F 挑战稻草大王（精英）",
		"hint": "晒谷场的稻草大王倒了。",
	},
]

const NPCS: Array[Dictionary] = [
	{
		"id": "baiwu", "name": "白五", "title": "白五",
		"pos": Vector3(-23.0, 0.0, 6.0), "radius": 2.2, "interact": "ch1_baiwu",
		"prompt": "按 F 和白五说话",
		"text": "白五：酒方我有，钱你有吗？\n（商店占位：本切片不开放买卖，只记一条线索。）\n「浊酒要用池底的糟，别用井水。」",
	},
	{
		"id": "qingyang", "name": "青阳子", "title": "青阳子",
		"pos": Vector3(-14.0, 0.0, 5.5), "radius": 2.0, "interact": "ch1_qingyang",
		"prompt": "按 F 和青阳子说话",
		"text": "青阳子：夜里有人叫你名字，应了就跟着走。\n（规则线索 R1-02：天黑别出门、别应名。）",
	},
	{
		"id": "laozhou", "name": "老周", "title": "老周",
		"pos": Vector3(9.5, 0.0, 13.5), "radius": 2.0, "interact": "ch1_laozhou",
		"prompt": "按 F 和老周说话",
		"text": "老周：酒糟池底下沉着东西，我看见了。\n可你得先把这村子探明白——酒气才肯聚。",
	},
]

const ENEMY_SPECS: Array[Dictionary] = [
	{"id": "ch1_field_dummy_a", "kind": "field_dummy", "pos": Vector3(4.5, 0.0, 5.5)},
	{"id": "ch1_field_dummy_b", "kind": "field_dummy", "pos": Vector3(13.5, 0.0, 8.0)},
	{"id": "ch1_lotus_ghost", "kind": "lotus_ghost", "pos": Vector3(-18.6, 0.0, -6.4)},
	{"id": "ch1_skin_thief", "kind": "skin_thief", "pos": Vector3(18.0, 0.0, 3.0)},
	{"id": "ch1_mourner", "kind": "mourner", "pos": Vector3(-28.0, 0.0, -7.5)},
	{"id": "ch1_straw_king", "kind": "straw_king", "pos": YARD_POS},
]

const KIND_PARAMS: Dictionary = {
	"field_dummy": {
		"name": "田埂假人", "hp": 70, "speed": 1.6, "damage": 8, "range": 1.75,
		"fake_windup": 0.45, "windup": 0.95, "recover": 0.55, "cooldown": 2.4,
		"aggro": 3.4, "leash": 7.5, "manual_only": true, "radius": 0.42, "height": 1.5,
		"color": Color(0.52, 0.44, 0.36), "head": Color(0.72, 0.64, 0.50),
		"fake_swing": true, "stationary": false, "summoner": false, "elite": false,
		"fake_chance": 0.45, "delay_variant": 0.18,
	},
	"lotus_ghost": {
		"name": "糟池藕鬼", "hp": 55, "speed": 0.0, "damage": 6, "range": 2.6,
		"fake_windup": 0.0, "windup": 0.8, "recover": 0.7, "cooldown": 2.0,
		"aggro": 3.2, "leash": 6.0, "radius": 0.4, "height": 0.9,
		"color": Color(0.44, 0.38, 0.30), "head": Color(0.78, 0.72, 0.52),
		"fake_swing": false, "stationary": true, "summoner": false, "elite": false,
		"effect": "poison",
	},
	"skin_thief": {
		"name": "借皮客", "hp": 55, "speed": 2.5, "damage": 10, "range": 1.6,
		"fake_windup": 0.0, "windup": 0.5, "recover": 0.45, "cooldown": 1.6,
		"aggro": 4.0, "leash": 7.0, "radius": 0.42, "height": 1.6,
		"color": Color(0.62, 0.56, 0.44), "head": Color(0.88, 0.82, 0.68),
		"fake_swing": false, "stationary": false, "summoner": false, "elite": false,
		"disguise_speed": 1.0, "reveal_dist": 2.2, "reveal_time": 0.5,
		"disguise_color": Color(0.60, 0.62, 0.58), "reveal_color": Color(0.66, 0.28, 0.30),
	},
	"mourner": {
		"name": "哭丧傀", "hp": 45, "speed": 0.0, "damage": 0, "range": 0.0,
		"fake_windup": 0.0, "windup": 0.0, "recover": 0.0, "cooldown": 0.0,
		"aggro": 3.6, "leash": 6.5, "radius": 0.44, "height": 1.8,
		"color": Color(0.78, 0.78, 0.84), "head": Color(0.92, 0.92, 0.96),
		"fake_swing": false, "stationary": true, "summoner": true, "elite": false,
		"summon_interval": 8.0, "summon_kind": "field_dummy", "summon_max_alive": 1,
		"summon_total_max": 2, "interrupt_delay": 2.0,
	},
	"straw_king": {
		"name": "稻草大王", "hp": 220, "speed": 1.5, "damage": 14, "range": 2.8,
		"fake_windup": 0.0, "windup": 1.1, "recover": 1.1, "cooldown": 3.0,
		"aggro": 3.2, "leash": 10.5, "radius": 0.62, "height": 2.1,
		"color": Color(0.62, 0.52, 0.28), "head": Color(0.86, 0.74, 0.40),
		"fake_swing": false, "stationary": false, "summoner": false, "elite": true,
		"slam_ticks": 2, "slam_damage": 8, "slam_interval": 0.5, "grab_bypass": true,
		"manual_only": true,
	},
	"groom": {
		"name": "无脸新郎", "hp": 180, "speed": 2.0, "damage": 18, "range": 1.9,
		"fake_windup": 0.0, "windup": 1.1, "recover": 0.9, "cooldown": 2.6,
		"aggro": 9.0, "radius": 0.6, "height": 2.2,
		"color": Color(0.30, 0.16, 0.18), "head": Color(0.94, 0.90, 0.84),
		"fake_swing": false, "stationary": false, "summoner": false, "elite": true,
		"dash_speed": 12.0, "dash_time": 0.25, "dash_range": 5.2,
		"manual_only": true,
	},
}

const ENEMY_HP_LABEL_MIN_RATIO: float = 0.999

const WELL_INTERACT_RADIUS: float = 2.2
const CELLAR_ORIGIN: Vector3 = Vector3(0.0, 0.0, 120.0)
const CELLAR_SIZE: Vector3 = Vector3(14.0, 0.4, 12.0)
const CELLAR_WALL_HEIGHT: float = 3.0
const CELLAR_ENTRY_POS: Vector3 = Vector3(0.0, 0.0, 116.4)
const CELLAR_EXIT_POS: Vector3 = Vector3(0.0, 0.0, 115.6)
const CELLAR_BOUNDS_CENTER: Vector3 = Vector3(0.0, 0.0, 120.0)
const CELLAR_BOUNDS_HALF: Vector2 = Vector2(6.4, 5.4)
const CELLAR_GROOM_POS: Vector3 = Vector3(0.0, 0.0, 122.6)
const CELLAR_ALTAR_POS: Vector3 = Vector3(0.0, 0.0, 124.2)
const CELLAR_EXIT_RADIUS: float = 2.2
const FADE_OUT_TIME: float = 0.28
const FADE_HOLD_TIME: float = 0.06
const FADE_IN_TIME: float = 0.30

const WELL_UNLOCK_PERCENT: float = 75.0
const BREW_READY_PERCENT: float = 100.0
const REWARD_HP_BONUS: int = 5
const REWARD_ATTACK_BONUS: int = 1
const POISON_TIME: float = 3.0
const POISON_SPEED_MULT: float = 0.62
const ASHOU_RADIUS: float = 2.2

const TOAST_TIER_25: String = "探索度 25%：获得属性道具（生命上限 +5 · 攻击 +1）"
const TOAST_TIER_50: String = "探索度 50%：已标记村东枯井方向（便利提示）"
const TOAST_TIER_75: String = "探索度 75%：村东枯井入口已开（按 F 下井）"
const TOAST_TIER_100: String = "探索度 100%：酒气已聚，去西边酒糟池正式打捞糟魂酿"
const TOAST_WELL_LOCKED: String = "井口被木板钉死：荒村探索度不足 75%%（当前 %d%%）"
const TOAST_BREW_NOT_READY: String = "酒气未聚：先探完荒村（探索度 %d%% / 100%%）"
const TOAST_BREW_READY: String = "酒气已聚：按 F 打捞糟魂酿"
const TOAST_ASHOU_LOCKED: String = "阿寿不搭理你：先去村口找陈老栓问清楚"
const TOAST_ASHOU_FOUND: String = "线索：阿寿昨夜在枯井边玩「捉迷藏」"
const TOAST_STRAW_DEFEATED: String = "稻草大王倒了：获得「浊酒」酒方（占位）"
const TOAST_GROOM_DEFEATED: String = "无脸新郎散了：掉落饰品「没送出去的红盖头」（占位）"
const TOAST_CELLAR_ENTER: String = "下到枯井地窖：出口就在身后"
const TOAST_CELLAR_EXIT: String = "爬出枯井"
const TOAST_TRUTH_TOLD: String = "你说了。陈老栓坐在门槛上，很久没动。"
const TOAST_TRUTH_HIDDEN: String = "你把话咽了回去。陈老栓还在等阿寿回家。"
const TOAST_NPC_THREE_DONE: String = "村里三个闲人都搭过话了"
const TOAST_OLD_TREE: String = "老槐树上刻着几行歪字：谁在夜里应了名字，谁就没回来。"
const TOAST_BACK_PATH: String = "后山小径被雾封住了（第2章 雾锁幽篁 暂未开放）"
const TOAST_SHRINE_ALTAR: String = "祠堂供桌上落着厚灰，红纸人面朝门口。"
const TOAST_CHEN_ASHOU_START: String = "陈老栓：帮我找找阿寿，他昨夜没回家"
const TOAST_STRAW_CHALLENGE: String = "稻草大王醒了：它抓人后会连摔两下，前摇很长，Shift 闪开"
const TOAST_GROOM_WAKE: String = "无脸新郎站起来了：长前摇突进，Shift 闪避或直接出地窖"
const TOAST_WELL_MARK: String = "方向标记：村东 · 枯井（探索度 50% 便利提示）"

const DIALOGUE_ASHOU_TITLE: String = "阿寿"
const DIALOGUE_ASHOU_TEXT: String = "阿寿：嘘——我在跟井里的月亮捉迷藏。\n爷爷找不到我，你也别说。"
const DIALOGUE_ASHOU_LOCKED_TITLE: String = "阿寿"
const DIALOGUE_ASHOU_LOCKED_TEXT: String = "阿寿：你是谁？我不跟生人玩。\n（先去村口找陈老栓问清楚。）"
const DIALOGUE_CHEN_WAIT_TITLE: String = "陈老栓"
const DIALOGUE_CHEN_WAIT_TEXT: String = "陈老栓：阿寿还没回来？\n夜里别往村东枯井那边去，听见了吗。"
const DIALOGUE_CHEN_FOUND_TITLE: String = "陈老栓"
const DIALOGUE_CHEN_FOUND_TEXT: String = "陈老栓：你见着阿寿了？他在井边玩？\n那孩子……从小就爱躲。"
const DIALOGUE_CHEN_TRUTH_TITLE: String = "陈老栓"
const DIALOGUE_CHEN_TRUTH_TEXT: String = "陈老栓：阿寿到底怎么了，你说。\n（你在池底见过那张脸，和他孙子一模一样。）\n（说，还是不说？）"
const DIALOGUE_TRUTH_HINT: String = "按 F 告知真相 · Esc 瞒着不说"
const DIALOGUE_CHEN_HINT: String = GameConfig.DIALOGUE_CONFIRM_HINT
const DIALOGUE_NPC_HINT: String = GameConfig.DIALOGUE_CONFIRM_HINT

const GOAL_EXPLORE: String = "探索：探完荒村（探索度 %d%%）"
const GOAL_WELL_OPEN: String = "探索：村东枯井已开（按 F 下井 / 也可先探满 100%%）"
const GOAL_BREW: String = "探索：酒气已聚，去西边酒糟池按 F 打捞糟魂酿"
const GOAL_STRAW: String = "探索：晒谷场还有一只精英稻草大王（按 F 挑战）"

const HY_FIELDS: Array = [
	"exploration_percent", "exploration_weight_done", "exploration_weight_total",
	"exploration_done_count", "exploration_total_count", "exploration_tier",
	"exploration_next_tier", "exploration_points", "exploration_pending",
	"exploration_rewards", "exploration_reward_state",
	"exploration_highlight", "exploration_next_unexplored",
	"npc_states", "npc_baiwu_talked", "npc_qingyang_talked", "npc_laozhou_talked",
	"chen_talked", "chen_side_state", "ashou_found", "ashou_quest_started",
	"truth_told", "truth_hidden", "ashou_position", "chen_position", "well_position",
	"well_unlocked", "well_marked", "well_percent", "in_cellar", "cellar_entry", "cellar_exit",
	"brew_ready", "brew_ready_percent", "brew_blocked_toast",
	"straw_king_defeated", "groom_defeated", "groom_reward",
	"enemy_count", "enemies_alive", "enemies", "enemy_kinds", "enemy_states",
	"straw_king_state", "groom_state", "combat_enabled",
	"chapter1_end_card", "chapter1_end_shown", "truth_fragment", "chapter1_finished",
	"cellar_transition", "poison_active", "poison_timer", "attack_flat",
	"restart_target", "debug_exploration_fast_forward",
	"map_regions", "moon_fall", "map_size",
]

const END_CARD_TITLE: String = "VSlice-3D-8 结束 · 第1章荒村假人完成"
