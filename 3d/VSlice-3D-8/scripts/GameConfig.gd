extends RefCounted


const DIFFICULTY_MODE: String = "normal"
const DIFFICULTY_LABEL: String = "普通"

const MOVE_SPEED: float = 5.5
const GRAVITY: float = 24.0
const JUMP_VELOCITY: float = 7.2
const DOUBLE_JUMP_VELOCITY: float = 10.2
const PLAYER_MAX_HP: int = 100
const PLAYER_HIT_STUN: float = 0.45
const PLAYER_HIT_FLASH: float = 0.16
const PLAYER_INVULN_ON_HIT: float = 0.55

const DODGE_SPEED: float = 14.0
const DODGE_DURATION: float = 0.22
const DODGE_COOLDOWN: float = 0.68
const DODGE_INVULN: float = 0.30

const ATTACK_COOLDOWN: float = 0.56
const ATTACK_RANGE: float = 2.10
const ATTACK_HALF_ANGLE_COS: float = 0.25
const ATTACK_DAMAGE: int = 20
const ATTACK_VISUAL_TIME: float = 0.24
const ATTACK_RECOVERY_TIME: float = 0.14
const ATTACK_RECOVERY_MOVE_MULT: float = 0.75
const ATTACK_HIT_Y_TOLERANCE: float = 1.8

const GROUND_SIZE_X: float = 64.0
const GROUND_SIZE_Z: float = 44.0
const BOUNDARY_X: float = 30.4
const BOUNDARY_Z: float = 20.4
const PLAYER_SPAWN_POS: Vector3 = Vector3(-24.0, 0.0, 16.5)
const ENTRY_CAM_YAW_DEG: float = -90.0
const SAFE_FALL_Y: float = -3.0

# 村口/村道区（南侧，64×44 回收坐标）
const CHEN_POS: Vector3 = Vector3(-13.5, 0.0, 16.0)
const NOTICE_POS: Vector3 = Vector3(-6.0, 0.0, 17.6)
# 西侧独立酒糟池区
const POOL_POS: Vector3 = Vector3(-22.0, 0.0, -5.5)
# 祠堂空壳内：供桌/长明灯/红纸人/吹灯点/封坛台（Boss 内院独立场景不变）
const ALTAR_POS: Vector3 = Vector3(11.5, 0.0, -13.0)
const LAMP_POS: Vector3 = Vector3(8.0, 0.0, -13.5)
const PAPER_FIGURE_POS: Vector3 = Vector3(23.5, 0.0, -13.0)
const BLOW_LAMP_POS: Vector3 = Vector3(18.5, 0.0, -17.0)
const SEAL_ALTAR_POS: Vector3 = Vector3(14.0, 0.0, -16.2)
const INTERACT_RADIUS_CHEN: float = 2.2
const INTERACT_RADIUS_NOTICE: float = 2.2
const INTERACT_RADIUS_POOL: float = 3.4
const INTERACT_RADIUS_ALTAR: float = 2.1
const INTERACT_RADIUS_LAMP: float = 2.1
const INTERACT_RADIUS_PAPER_FIGURE: float = 2.1
const INTERACT_RADIUS_BLOW_LAMP: float = 2.0
const INTERACT_RADIUS_SEAL_ALTAR: float = 2.4

const HALL_CENTER: Vector3 = Vector3(14.0, 1.8, -15.0)
const HALL_SIZE: Vector3 = Vector3(28.0, 3.6, 8.0)
const HALL_TOP_Y: float = 3.6
const BEAM_POS: Vector3 = Vector3(0.0, 1.85, 210.0)
const BEAM_SIZE: Vector3 = Vector3(20.0, 0.3, 3.0)
const BEAM_TOP_Y: float = 2.0

# Boss 独立四合院内院（与荒村分离的白盒场景）
const BOSS_ARENA_CENTER: Vector3 = Vector3(0.0, 0.0, 200.0)
const BOSS_ARENA_SIZE: Vector3 = Vector3(40.0, 0.4, 40.0)
const BOSS_ARENA_BOUNDS_HALF: Vector2 = Vector2(19.0, 19.0)
const BOSS_ARENA_ENTRY_POS: Vector3 = Vector3(0.0, 0.0, 184.0)
const BOSS_ARENA_GATE_POS: Vector3 = Vector3(0.0, 0.0, 218.0)
const BOSS_PLATFORM_POS: Vector3 = Vector3(0.0, 0.0, 198.0)
const BOSS_PLATFORM_SIZE: Vector3 = Vector3(8.0, 1.12, 8.0)
const BOSS_EAVE_POS: Vector3 = Vector3(0.0, 1.85, 210.0)
const BOSS_EAVE_SIZE: Vector3 = Vector3(20.0, 0.3, 3.0)
const BOSS_HOUSE_TOP_Y: float = 3.6
const BOSS_ARENA_MIN_X: float = -12.0
const BOSS_ARENA_MAX_X: float = 12.0
const BOSS_ARENA_MIN_Z: float = 184.0
const BOSS_ARENA_MAX_Z: float = 208.0

const MOON_SAFE_Y_TOLERANCE: float = 0.18
const MOON_GRAZE_MARGIN: float = 0.24
const MOON_GRAZE_Y_TOLERANCE: float = 0.48
const MOON_BYPASS_IFRAMES: bool = true
const MOON_GRAZE_MULT: float = 0.5

const BOSS_NAME: String = "千面假人"
const BOSS_MAX_HP: int = 300
const SEAL_MAX: int = 99
const PHASE2_HP_RATIO: float = 0.66
const PHASE3_HP_RATIO: float = 0.33
const BOSS_MOVE_SPEED: float = 2.2
const BOSS_RADIUS: float = 0.7
const BOSS_HEIGHT: float = 2.4
const BOSS_ACTIVATE_DELAY: float = 0.8
const FACE_INTERVAL: float = 0.45
const HIT_FLASH_TIME: float = 0.14
const BOSS_SPAWN_POS: Vector3 = Vector3(0.0, 0.0, 196.0)
const BOSS_ARENA_POS: Vector3 = Vector3(0.0, 0.0, 196.0)
const BOSS_ROOF_POS: Vector3 = Vector3(0.0, 3.6, 214.0)
const FACE_HIT_Y_TOLERANCE: float = 1.5

const XI_WINDUP: float = 0.62
const XI_DASH_DISTANCE: float = 5.0
const XI_DASH_TIME: float = 0.30
const XI_HIT_WIDTH: float = 0.95
const XI_DAMAGE: int = 14
const XI_RECOVER: float = 0.70

const NU_WINDUP: float = 1.15
const NU_RADIUS: float = 3.2
const NU_DAMAGE: int = 20
const NU_RECOVER: float = 0.85

const AI_WINDUP: float = 0.95
const AI_RANGE: float = 5.5
const AI_ARC_COS: float = 0.10
const AI_DAMAGE: int = 14
const AI_RECOVER: float = 0.80

const JU_WINDUP: float = 0.80
const JU_RADIUS: float = 2.8
const JU_DAMAGE: int = 8
const JU_RECOVER: float = 0.80

const XIAO_WINDUP: float = 0.90
const XIAO_SUMMON_COUNT: int = 1
const XIAO_MAX_ALIVE: int = 2
const XIAO_RECOVER: float = 0.70

const MINION_HP: int = 20
const MINION_SPEED: float = 2.2
const MINION_DAMAGE: int = 6
const MINION_ATTACK_RANGE: float = 1.4
const MINION_ATTACK_INTERVAL: float = 2.2
const MINION_ATTACK_WINDUP: float = 0.55

const SWEEP_WINDUP: float = 0.82
const SWEEP_RADIUS: float = 3.6
const SWEEP_DAMAGE: int = 16
const SWEEP_ACTIVE: float = 0.20
const SWEEP_RECOVER: float = 0.95

const OFFER_INTERVAL: float = 9.0
const OFFER_FIRST_DELAY: float = 4.0
const OFFER_MAX_ALIVE: int = 1
const OFFER_HEAL_RATIO: float = 0.02
const OFFER_HP: int = 20
const OFFER_SPEED: float = 2.1
const OFFER_REACH_DIST: float = 1.2
const OFFER_SPAWN_POINTS: Array[Vector3] = [
	Vector3(-6.0, 0.0, 196.0),
	Vector3(6.0, 0.0, 196.0),
	Vector3(0.0, 0.0, 204.0),
]

const GRAB_WINDUP: float = 0.75
const GRAB_DISTANCE: float = 3.6
const GRAB_TIME: float = 0.28
const GRAB_HIT_RADIUS: float = 1.8
const GRAB_MIN_INTERVAL: float = 10.0
const GRAB_MAX_INTERVAL: float = 14.0
const GRAB_FIRST_DELAY: float = 5.0
const GRAB_MISS_PAUSE: float = 1.3
const GRAB_HIT_PAUSE: float = 1.5
const REVERSE_DURATION: float = 3.2
const REVERSE_MASH_REQUIRED: int = 6

const MOON_ASCEND_TIME: float = 0.8
const MOON_FIRST_DELAY: float = 1.2
const MOON_WINDUP: float = 2.6
const MOON_IMPACT_TIME: float = 0.25
const MOON_OUTPUT_WINDOW: float = 2.8
const MOON_LOOP_PAUSE: float = 0.6
const MOON_DAMAGE: int = 12
# 第二个月亮：内院高空预警 + 固定落点（避开屋顶/屋檐），砸地判定按落点半径
const MOON_FALL_POS: Vector3 = Vector3(0.0, 0.0, 202.0)
const MOON_FALL_RADIUS: float = 4.0
const MOON_RISE_BASE_Y: float = 7.2
const MOON_RISE_HEIGHT_Y: float = 10.4
const MOON_EDGE_OFFSET: float = 0.8

const DUTY_TASK_COUNT: int = 3
const DUTY_REQUIRED: int = 3
const RECOVERY_MAX_PIPS: int = 3
const FRENZY_DURATION: float = 12.0
const FRENZY_WALK_SPEED: float = 5.5
const FRENZY_ARRIVE_DIST: float = 0.7
const FRENZY_BLOW_PLAY_DELAY: float = 0.6
const PRESSURE_VERSE_LOCK_TIME: float = 5.0
const PRESSURE_VERSE_BOSS_USES: int = 1
const PRESSURE_VERSE_PIP_GAIN: int = 1
const IN_ROLE_PIP_CAP: int = 2
const TABOO_PIP_GAIN: int = 1
const FRENZY_TIPSINESS_GAIN: int = 20
const TIPSINESS_MAX: int = 100

# ===== VSlice-3D-7 战斗深度最小闭环（数值按 v1.16 §7.3 / §7.9 / §7.10 / §8.2 / §8.4 / 附录E；技能耗蓝与冷却为白盒占位） =====
# 醉意五档：刻度 20 / 40 / 60 / 85 / 100
const TIPSY_TIER_THRESHOLDS: Array[int] = [0, 20, 40, 60, 85]
const TIPSY_TIER_NAMES: Array[String] = ["清醒", "微醺", "半醉", "大醉", "醉生"]
const TIPSY_TIER_ATTACK: Array[float] = [0.0, 0.08, 0.18, 0.30, 0.50]
const TIPSY_TIER_CRIT: Array[float] = [0.0, 0.0, 0.10, 0.0, 0.20]
const TIPSY_TIER_SPEED: Array[float] = [0.0, 0.05, 0.0, 0.0, 0.0]
const TIPSY_TIER_DESC: Array[String] = [
	"无加成",
	"攻击 +8% · 移速 +5%",
	"攻击 +18% · 暴击 +10%",
	"攻击 +30% · 3 秒霸体 · 可见部分隐藏物",
	"攻击 +50% · 暴击 +20% · 可见全部隐藏物",
]
const TIPSY_PARRY_TIER: int = 3
const TIPSY_PARRY_TIME: float = 3.0
const TIPSY_DECAY_IDLE: float = 4.0
const TIPSY_DECAY_COMBAT: float = 8.0
const TIPSY_HIDDEN_PARTIAL_TIER: int = 3
const TIPSY_HIDDEN_ALL_TIER: int = 4

# 快捷栏 1–4 四种酒（v1.16 §8.2 原表：浊酒/青梅酿/高粱烧/竹叶青）
const WINES: Array[Dictionary] = [
	{"slot": 1, "id": "zhuojiu", "name": "浊酒", "effect": "heal", "value": 0.25, "duration": 0.0, "tipsy": 12, "desc": "回复 25% 生命"},
	{"slot": 2, "id": "qingmeiniang", "name": "青梅酿", "effect": "mp", "value": 0.30, "duration": 0.0, "tipsy": 10, "desc": "回复 30% 灵力"},
	{"slot": 3, "id": "gaoliangshao", "name": "高粱烧", "effect": "attack", "value": 0.15, "duration": 20.0, "tipsy": 18, "desc": "20 秒内攻击 +15%"},
	{"slot": 4, "id": "zhuyeqing", "name": "竹叶青", "effect": "dodge", "value": 0.20, "duration": 15.0, "tipsy": 16, "desc": "15 秒内闪避 +20%"},
]
const WINE_DEFAULT_COUNT: int = 3
const WINE_INFINITE: bool = false
const WINE_REFILL_ON_RESTART: bool = true
const DRINK_TIME: float = 0.6
const DRINK_INTERRUPT_ON_HIT: bool = true
const DRINK_CONSUME_ON_INTERRUPT: bool = true
const LIQUOR_GAIN_REDUCTION_PER_POINT: float = 0.005
const LIQUOR_GAIN_REDUCTION_CAP: float = 0.50
const LIQUOR_HEAL_PER_POINT: float = 0.005
const WINE_LURE_TIME: float = 8.0
const ULT_PLACEHOLDER_ENABLED: bool = true
const ULT_PLACEHOLDER_DAMAGE: int = 0
const ULT_PLACEHOLDER_RADIUS: float = 4.5

# 格挡与格挡值（v1.16 §7.3 / 附录E）
const BLOCK_DAMAGE_REDUCTION: float = 0.70
const BLOCK_MOVE_MULT: float = 0.55
const BLOCK_MAX_PIPS: int = 5
const BLOCK_PIP_INTERVAL: float = 0.50
const BLOCK_DECAY_DELAY: float = 4.0
const BLOCK_DECAY_INTERVAL: float = 1.0
const BLOCK_BREAK_TIME: float = 2.5
const BLOCK_FRONT_DOT: float = 0.20
const PARRY_DAMAGE_TAKEN_MULT: float = 0.70
const DEFENSE_DAMAGE_TAKEN_MIN: float = 0.25
const UNBLOCKABLE_SOURCES: Array[String] = ["moon", "rule", "lost_soul", "frenzy"]

# 体力（v1.15 方案 A / v1.16 §7.9）
const STAMINA_MAX: float = 100.0
const STAMINA_COST_GROUND_DODGE: float = 20.0
const STAMINA_COST_AIR_DODGE: float = 25.0
const STAMINA_COST_JUMP: float = 10.0
const STAMINA_COST_DOUBLE_JUMP: float = 15.0
const STAMINA_REGEN_DELAY: float = 0.8
const STAMINA_REGEN_COMBAT: float = 18.0
const STAMINA_REGEN_IDLE: float = 30.0

# 灵力占位（只做数值与消耗，不做完整技能池）
const MP_MAX: int = 100
const MP_REGEN_IDLE: float = 8.0
const MP_REGEN_COMBAT: float = 2.0

# 暴击/闪避/防御上限（v1.16 §6.2 / 附录E）
const CRIT_BASE: float = 0.05
const CRIT_CAP: float = 0.60
const CRIT_DAMAGE_MULT: float = 2.5
const DODGE_RATE_CAP: float = 0.30

# 3D 高度分层：0 / 1 / 2 层 = 0 / 0.56 / 1.12 m，由 CharacterBody3D 承担
const HEIGHT_LAYER_0_Y: float = 0.0
const HEIGHT_LAYER_1_Y: float = 0.56
const HEIGHT_LAYER_2_Y: float = 1.12
const HEIGHT_BODY_PLAYER: float = 0.76
const HEIGHT_BODY_NORMAL: float = 0.64
const HEIGHT_BODY_ELITE: float = 0.76
const HEIGHT_BODY_BOSS: float = 1.10
const HEIGHT_BANDS: Dictionary = {
	"legacy_all": Vector2(-99.0, 99.0),
	"ground_melee": Vector2(0.0, 0.52),
	"slam": Vector2(0.0, 0.36),
	"low_sweep": Vector2(0.0, 0.88),
	"anti_air": Vector2(0.80, 1.80),
	"air_attack": Vector2(-0.36, 0.24),
}
const HEIGHT_LAYER_TEST_1_POS: Vector3 = Vector3(34.0, 0.0, 23.0)
const HEIGHT_LAYER_TEST_2_POS: Vector3 = Vector3(28.0, 0.0, 23.0)
const HEIGHT_LAYER_TEST_SIZE: Vector3 = Vector3(2.2, 0.0, 2.2)
const HEIGHT_LAYER_TEST_RETIRED: bool = true
const HIDDEN_PLACEHOLDER_POSITIONS: Array[Vector3] = [
	Vector3(-28.0, 1.2, -2.0),
	Vector3(28.5, 1.2, 12.0),
	Vector3(3.0, 1.2, -4.0),
]

# 四流派 Q/E 最小技能（名称取 v1.16 §6.4 首版技能池；耗蓝/冷却/倍率为白盒占位，需作者确认）
const SKILLS: Dictionary = {
	"sword": {
		"q": {"slot": "q", "name": "挑灯", "kind": "cone", "mp": 20, "cd": 5.0, "damage": 1.30, "range": 3.4, "cone": 0.35, "qi_cost": true, "qi_bonus": 0.25, "desc": "消耗全部剑气强化斩（每层 +25%）"},
		"e": {"slot": "e", "name": "点星", "kind": "lance", "mp": 25, "cd": 7.0, "damage": 1.20, "range": 6.0, "cone": 0.92, "qi_gain": 1, "desc": "远程剑气，命中积 1 层剑气"},
	},
	"wine": {
		"q": {"slot": "q", "name": "温酒", "kind": "buff", "mp": 15, "cd": 10.0, "damage": 0.0, "buff": "attack", "buff_time": 10.0, "buff_by_tier": [0.0, 0.05, 0.10, 0.18, 0.25], "desc": "按醉意档位获得 10 秒攻击加成"},
		"e": {"slot": "e", "name": "泼酒", "kind": "cone", "mp": 20, "cd": 6.0, "damage_by_tier": [1.0, 1.2, 1.4, 1.7, 2.0], "range": 3.8, "cone": 0.30, "desc": "扇形酒浪，醉意越高伤害越高"},
	},
	"body": {
		"q": {"slot": "q", "name": "踏地", "kind": "area", "mp": 20, "cd": 7.0, "damage": 1.40, "radius": 3.6, "stun": 1.2, "desc": "范围震地并短暂控制"},
		"e": {"slot": "e", "name": "熊抱", "kind": "cone", "mp": 25, "cd": 9.0, "damage": 1.80, "range": 2.6, "cone": 0.55, "stun": 1.5, "parry": 2.0, "desc": "近身抓取控制，自身获得 2 秒霸体"},
	},
	"side": {
		"q": {"slot": "q", "name": "毒瘴", "kind": "zone", "mp": 20, "cd": 8.0, "damage": 0.35, "radius": 2.6, "range": 3.0, "duration": 4.0, "tick": 1.0, "desc": "前方毒瘴，每秒持续伤害"},
		"e": {"slot": "e", "name": "贴符", "kind": "lance", "mp": 18, "cd": 6.0, "damage": 1.10, "range": 6.5, "cone": 0.92, "dot": 0.25, "dot_time": 3.0, "desc": "远程符咒，附带持续伤害"},
	},
}
const SKILL_KEYS: Array[String] = ["q", "e", "ctrl"]
const SKILL3_EMPTY: bool = true

const PROMPT_BLOCK: String = "鼠标右键 格挡（地面 · 正面 -70%）"
const TOAST_BLOCKED: String = "格挡成功：正面伤害 -70%"
const TOAST_BLOCK_BREAK: String = "格挡值满 5 格：破防喘气 2.5 秒"
const TOAST_BLOCK_EXHAUSTED: String = "格挡耗尽：松开右键后重新长按"
const TOAST_PARRY: String = "大醉霸体：免控 · 受到伤害 -30%"
const TOAST_STAMINA_LOW: String = "体力不足"
const TOAST_WINE_EMPTY: String = "这坛酒已经喝完了"
const TOAST_WINE_START: String = "喝酒：0.6 秒动作，受击会打断"
const TOAST_WINE_DONE: String = "喝下%s：%s · 醉意 +%d"
const TOAST_WINE_INTERRUPTED: String = "喝酒被打断：酒白喝了"
const TOAST_TIPSY_TIER: String = "醉意 %d · %s：%s"
const TOAST_HIDDEN_PARTIAL: String = "大醉：能看见部分隐藏物（占位）"
const TOAST_HIDDEN_ALL: String = "醉生：能看见全部隐藏物（占位）"
const TOAST_SKILL_NO_SCHOOL: String = "先定下流派，才能用技能"
const TOAST_SKILL_MP: String = "灵力不足"
const TOAST_SKILL_CD: String = "技能还在冷却"
const TOAST_SKILL_BLOCKED: String = "当前状态不能放技能"
const TOAST_SKILL3_EMPTY: String = "技能 3 占位：本切片未实装"
const TOAST_ULT_NEED_LURE: String = "大招需要先喝酒进入酒引（X）"
const TOAST_ULT_PLACEHOLDER: String = "酒引大招占位：切片验证，不结算正式伤害"
const TOAST_HEIGHT_MISS: String = "高度不匹配：这一击没有命中"

# VSlice-3D-8：格挡渐衰 / 闪避成功 / 渐进 HUD / 序章慢走 / 技能手感 / 设置
const BLOCK_HOLD_DECAY_TIME: float = 2.0
const BLOCK_RECOVER_TIME: float = 2.0
const BLOCK_REARM_DELAY: float = 0.30
const BLOCK_MIN_EFFECT: float = 0.0
const BLOCK_FEEDBACK_TIME: float = 0.35
const PERFECT_DODGE_WINDOW: float = 0.18
const HITSTOP_SKILL: float = 0.06
const HITSTOP_CRIT: float = 0.09
const HITSTOP_BOSS: float = 0.10

const HUD_STAGE_0: int = 0
const HUD_STAGE_1: int = 1
const HUD_STAGE_2: int = 2
const HUD_STAGE_3: int = 3
const HUD_STAGE_4: int = 4
const HUD_STAGE_FADE_TIME: float = 0.35

const PROLOGUE_WAKE_MOVE_MULT: float = 0.38
const PROLOGUE_WAKE_LOCK_ACTIONS: bool = true

# ===== VSlice-3D-8 序章井边：井体碰撞与出生安全距离（集中 GameConfig） =====
const WAKE_WELL_VISUAL_RADIUS_TOP: float = 1.25
const WAKE_WELL_VISUAL_RADIUS_BOTTOM: float = 1.35
const WAKE_WELL_VISUAL_HEIGHT: float = 0.9
const WAKE_WELL_COLLISION_RADIUS: float = 1.45
const WAKE_WELL_COLLISION_HEIGHT: float = 1.25
const WAKE_PLAYER_CAPSULE_RADIUS: float = 0.35
const WAKE_SPAWN_POS: Vector3 = Vector3(58.3, 0.0, 68.2)
const WAKE_SPAWN_YAW_DEG: float = -5.8
const WAKE_PATH_AVOID_POINT: Vector3 = Vector3(57.2, 0.0, 65.2)
const WAKE_SPAWN_WELL_CLEARANCE_MIN: float = 1.0
const WAKE_SPAWN_WELL_CLEARANCE_MAX: float = 1.5

const JOURNAL_KEY: int = KEY_M
const SETTINGS_DEFAULT_SHAKE: float = 1.0
const SETTINGS_DEFAULT_QUALITY: int = 2
const SETTINGS_QUALITY_NAMES: Array[String] = ["最低", "中", "高"]
const SETTINGS_WINDOW_MODES: Array[String] = ["窗口", "全屏", "无边框全屏"]
const SAVE_PATH_RUN: String = "user://vslice3d8_run.json"
const SAVE_VERSION_RUN: int = 1
const TITLE_SCENE_NAME: String = "标题"

const ENEMY_HP_LABEL_DEBUG_NUMBERS: bool = false
const ENEMY_HP_TIER_FULL: float = 0.7
const ENEMY_HP_TIER_MID: float = 0.3

const RULE_ZONE_ID: String = "R1"
const RULE_ZONE_NAME: String = "第1区 · 荒村"
const RULEBOOK_KEY: int = KEY_TAB
const RULEBOOK_KEY_ALT: int = KEY_B
const RULEBOOK_TITLE: String = "规则簿 · 第1区 荒村"
const RULEBOOK_ANNOTATIONS: Array[String] = ["未验证", "存疑", "照做", "已划掉"]
const RULEBOOK_ANNOTATION_KEYS: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4]
const RULEBOOK_MOVE_UP_KEYS: Array[int] = [KEY_UP, KEY_W]
const RULEBOOK_MOVE_DOWN_KEYS: Array[int] = [KEY_DOWN, KEY_S]
const RULEBOOK_YELLOW_RULE_IDS: Array[String] = ["R1-04"]
const RULEBOOK_NO_NAV_ARROWS: bool = true
const RULEBOOK_NO_EXTRA_TABS: bool = true

const TIME_PHASE_DAY: int = 0
const TIME_PHASE_NIGHT: int = 1
const TIME_LABEL_DAY: String = "白天"
const TIME_LABEL_NIGHT: String = "夜晚"

const RETRIBUTION_DELAY_DEFAULT: float = 180.0
const RETRIBUTION_DELAY_CHAPTER1_MIN: float = 150.0
const RETRIBUTION_DELAY_CHAPTER1_MAX: float = 180.0
const RETRIBUTION_DELAY_TEST_FAST: float = 2.0
const RETRIBUTION_PIP2_DELAY_MULT: float = 0.5
const RETRIBUTION_MAX_LAYERS: int = 1
const RETRIBUTION_RECUR_COMPRESS: float = 30.0
const RETRIBUTION_WARN_STAGE1_TIME: float = 20.0
const RETRIBUTION_WARN_STAGE2_TIME: float = 10.0
const RETRIBUTION_WARN_STAGE3_TIME: float = 5.0
const RULE_VIOLATION_FEEDBACK_TIME: float = 0.8
const LOST_SOUL_DURATION: float = 60.0
const LOST_SOUL_SPAWN_PLAN: Array[Dictionary] = [
	{"kind": "jipi", "angle_deg": 0.0, "radius": 4.2},
	{"kind": "jipi", "angle_deg": 90.0, "radius": 4.2},
	{"kind": "kusang", "angle_deg": 180.0, "radius": 6.8},
	{"kind": "villager", "angle_deg": 225.0, "radius": 3.8},
	{"kind": "villager", "angle_deg": 315.0, "radius": 3.8},
]
const LOST_SOUL_JIPI_HP: int = 40
const LOST_SOUL_JIPI_SPEED: float = 2.8
const LOST_SOUL_JIPI_DAMAGE: int = 6
const LOST_SOUL_JIPI_ATTACK_RANGE: float = 1.7
const LOST_SOUL_JIPI_ATTACK_WINDUP: float = 0.65
const LOST_SOUL_JIPI_ATTACK_INTERVAL: float = 1.8
const LOST_SOUL_KUSANG_HP: int = 50
const LOST_SOUL_KUSANG_SPEED: float = 0.0
const LOST_SOUL_KUSANG_DAMAGE: int = 0
const LOST_SOUL_KUSANG_SUMMON_INTERVAL: float = 6.0
const LOST_SOUL_KUSANG_MAX_SUMMONS: int = 2
const LOST_SOUL_VILLAGER_HP: int = 30
const LOST_SOUL_VILLAGER_SPEED: float = 2.5
const LOST_SOUL_VILLAGER_DAMAGE: int = 4
const LOST_SOUL_VILLAGER_ATTACK_RANGE: float = 1.6
const LOST_SOUL_VILLAGER_ATTACK_WINDUP: float = 0.6
const LOST_SOUL_VILLAGER_ATTACK_INTERVAL: float = 2.0
const LOST_SOUL_SUMMON_HP: int = 12
const LOST_SOUL_SUMMON_SPEED: float = 2.4
const LOST_SOUL_SUMMON_DAMAGE: int = 3
const LOST_SOUL_SUMMON_ATTACK_RANGE: float = 1.5
const LOST_SOUL_SUMMON_ATTACK_WINDUP: float = 0.45
const LOST_SOUL_SUMMON_ATTACK_INTERVAL: float = 1.6

const LAND_TEMPLE_POS: Vector3 = Vector3(-27.5, 0.0, 1.5)
const DAY_NIGHT_BELL_POS: Vector3 = Vector3(-18.0, 0.0, 12.5)
const RULE_VILLAGER_POS: Vector3 = Vector3(-3.5, 0.0, 12.8)
const RULE_FAKE_POS: Vector3 = Vector3(2.5, 0.0, 9.5)
const RULE_GO_OUT_POS: Vector3 = Vector3(-28.2, 0.0, 17.5)
const RULE_CALL_NAME_POS: Vector3 = Vector3(-10.5, 0.0, 8.0)
const RULE_OFFERING_POS: Vector3 = Vector3(4.0, 0.0, 17.5)
const INTERACT_RADIUS_TEMPLE: float = 2.2
const INTERACT_RADIUS_RULE_POINT: float = 1.8

const CAM_DISTANCE_DEFAULT: float = 4.8
const CAM_DISTANCE_MIN: float = 3.0
const CAM_DISTANCE_MAX: float = 6.5
const CAM_PITCH_DEFAULT_DEG: float = 12.0
const CAM_PITCH_MIN_DEG: float = -30.0
const CAM_PITCH_MAX_DEG: float = 55.0
const CAM_ROT_SENSITIVITY: float = 0.28
const CAM_PITCH_SENSITIVITY: float = 0.22
const CAM_ZOOM_STEP: float = 0.55
const CAM_ZOOM_SMOOTH: float = 12.0
const CAM_FOLLOW_LAG: float = 16.0
const CAM_SPRING_MARGIN: float = 0.45
const CAM_HEIGHT_OFFSET: float = 1.45
const CAM_SHOULDER_OFFSET: float = 0.72
const CAM_AIM_CONVERGE: float = 0.25
const CAM_FOV: float = 62.0
const CAM_LOOK_AHEAD: float = 1.1
const CAM_IDLE_FACE_SPEED: float = 6.0
const CAM_FAR: float = 120.0

const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_CAM_BLOCK: int = 4
const CAM_COLLISION_MASK: int = LAYER_CAM_BLOCK
const CAM_BLOCK_LAYER: int = LAYER_WORLD | LAYER_CAM_BLOCK

const FOG_DEPTH_BEGIN: float = 18.0
const FOG_DEPTH_END: float = 55.0
const GLOW_INTENSITY: float = 0.55
const GLOW_STRENGTH: float = 0.85
const GLOW_BLOOM: float = 0.06
const GLOW_HDR_THRESHOLD: float = 0.95
const GLOW_BLEND_MODE: int = 0
const MAX_REAL_OMNI_LIGHTS: int = 6
const MAIN_REAL_OMNI_LIGHT_BUDGET: int = 5
const LIGHT_SHADOW_DISTANCE: float = 40.0
const NIGHT_BG_COLOR: Color = Color(0.025, 0.035, 0.07)
const NIGHT_FOG_COLOR: Color = Color(0.025, 0.035, 0.07)
const NIGHT_AMBIENT_COLOR: Color = Color(0.29, 0.38, 0.60)
const NIGHT_AMBIENT_ENERGY: float = 0.48
const NIGHT_MOON_COLOR: Color = Color(0.66, 0.76, 1.0)
const NIGHT_MOON_ENERGY: float = 0.62
const NIGHT_MOON_PITCH_DEG: float = -32.0
const NIGHT_FILL_COLOR: Color = Color(0.42, 0.54, 0.86)
const NIGHT_FILL_ENERGY: float = 0.16
const DAY_BG_COLOR: Color = Color(0.075, 0.10, 0.11)
const DAY_FOG_COLOR: Color = Color(0.075, 0.10, 0.11)
const DAY_AMBIENT_COLOR: Color = Color(0.58, 0.64, 0.66)
const DAY_AMBIENT_ENERGY: float = 0.72
const DAY_SUN_COLOR: Color = Color(1.0, 0.95, 0.86)
const DAY_SUN_ENERGY: float = 1.15
const DAY_SUN_PITCH_DEG: float = -52.0
const DAY_FILL_COLOR: Color = Color(0.62, 0.76, 0.95)
const DAY_FILL_ENERGY: float = 0.30

const FACE_COLOR_XI: Color = Color(0.95, 0.62, 0.18)
const FACE_COLOR_NU: Color = Color(0.88, 0.18, 0.16)
const FACE_COLOR_AI: Color = Color(0.20, 0.48, 0.86)
const FACE_COLOR_JU: Color = Color(0.58, 0.30, 0.80)
const FACE_COLOR_XIAO: Color = Color(0.90, 0.84, 0.30)

const BOSS_FACE_IDS: Array[String] = ["xi", "nu", "ai", "ju", "xiao"]
const BOSS_FACE_LABELS: Array[String] = ["喜脸", "怒脸", "哀脸", "惧脸", "笑脸"]
const BOSS_FACE_COLORS: Array[Color] = [FACE_COLOR_XI, FACE_COLOR_NU, FACE_COLOR_AI, FACE_COLOR_JU, FACE_COLOR_XIAO]
const TELEGRAPH_COLOR: Color = Color(1.0, 0.42, 0.12)
const TELEGRAPH_COLOR_SAFE: Color = Color(0.35, 0.85, 0.55)
const TELEGRAPH_COLOR_MOON: Color = Color(0.86, 0.88, 1.0)
const BOSS_DORMANT_COLOR: Color = Color(0.15, 0.12, 0.14)
const BOSS_NORMAL_COLOR: Color = Color(0.42, 0.20, 0.24)
const BOSS_LOCKED_COLOR: Color = Color(0.24, 0.56, 0.66)
const BOSS_FLASH_COLOR: Color = Color(1.0, 1.0, 1.0)

const PRACTICE_PLAYER_HIT_STUN: float = 0.10
const PRACTICE_PLAYER_INVULN_ON_HIT: float = 0.75
const PRACTICE_DODGE_DURATION: float = 0.24
const PRACTICE_DODGE_COOLDOWN: float = 0.55
const PRACTICE_DODGE_INVULN: float = 0.40
const PRACTICE_ATTACK_COOLDOWN: float = 0.48
const PRACTICE_ATTACK_RANGE: float = 2.20
const PRACTICE_ATTACK_HALF_ANGLE_COS: float = 0.15
const PRACTICE_ATTACK_DAMAGE: int = 24
const PRACTICE_ATTACK_RECOVERY_TIME: float = 0.10
const PRACTICE_ATTACK_RECOVERY_MOVE_MULT: float = 0.85

const PRACTICE_BOSS_MAX_HP: int = 240
const PRACTICE_SEAL_MAX: int = 80
const PRACTICE_BOSS_MOVE_SPEED: float = 2.0

const PRACTICE_XI_WINDUP: float = 0.72
const PRACTICE_XI_DAMAGE: int = 10
const PRACTICE_NU_WINDUP: float = 1.30
const PRACTICE_NU_RADIUS: float = 3.0
const PRACTICE_NU_DAMAGE: int = 14
const PRACTICE_AI_WINDUP: float = 1.05
const PRACTICE_AI_DAMAGE: int = 10
const PRACTICE_JU_WINDUP: float = 0.90
const PRACTICE_JU_RADIUS: float = 2.6
const PRACTICE_JU_DAMAGE: int = 6
const PRACTICE_XIAO_WINDUP: float = 1.00
const PRACTICE_XIAO_MAX_ALIVE: int = 1
const PRACTICE_MINION_SPEED: float = 2.0
const PRACTICE_MINION_DAMAGE: int = 4

const PRACTICE_SWEEP_WINDUP: float = 0.95
const PRACTICE_SWEEP_DAMAGE: int = 12
const PRACTICE_OFFER_INTERVAL: float = 11.0
const PRACTICE_OFFER_FIRST_DELAY: float = 5.0
const PRACTICE_OFFER_HEAL_RATIO: float = 0.01
const PRACTICE_OFFER_SPEED: float = 1.9
const PRACTICE_GRAB_WINDUP: float = 0.85
const PRACTICE_GRAB_HIT_RADIUS: float = 1.6
const PRACTICE_GRAB_MIN_INTERVAL: float = 12.0
const PRACTICE_GRAB_MAX_INTERVAL: float = 16.0
const PRACTICE_GRAB_FIRST_DELAY: float = 6.0
const PRACTICE_REVERSE_DURATION: float = 2.8
const PRACTICE_REVERSE_MASH_REQUIRED: int = 4

const PRACTICE_MOON_WINDUP: float = 3.0
const PRACTICE_MOON_OUTPUT_WINDOW: float = 3.2
const PRACTICE_MOON_DAMAGE: int = 8

const PRESET_NORMAL: Dictionary = {
	"move_speed": 5.5,
	"gravity": 24.0,
	"jump_velocity": 7.2,
	"double_jump_velocity": 10.2,
	"player_max_hp": 100,
	"player_hit_stun": 0.16,
	"player_hit_flash": 0.16,
	"player_invuln_on_hit": 0.55,
	"dodge_speed": 14.0,
	"dodge_duration": 0.22,
	"dodge_cooldown": 0.68,
	"dodge_invuln": 0.34,
	"attack_cooldown": 0.56,
	"attack_range": 2.10,
	"attack_half_angle_cos": 0.25,
	"attack_damage": 20,
	"attack_visual_time": 0.24,
	"attack_recovery_time": 0.14,
	"attack_recovery_move_mult": 0.75,
	"attack_hit_y_tolerance": 1.8,
	"boss_max_hp": 300,
	"seal_max": 99,
	"phase2_hp_ratio": 0.66,
	"phase3_hp_ratio": 0.33,
	"boss_move_speed": 2.2,
	"boss_radius": 0.7,
	"boss_height": 2.4,
	"boss_activate_delay": 0.8,
	"face_interval": 0.45,
	"hit_flash_time": 0.14,
	"xi_windup": 0.62,
	"xi_dash_distance": 5.0,
	"xi_dash_time": 0.30,
	"xi_hit_width": 0.95,
	"xi_damage": 14,
	"xi_recover": 0.70,
	"nu_windup": 1.15,
	"nu_radius": 3.2,
	"nu_damage": 20,
	"nu_recover": 0.85,
	"ai_windup": 0.95,
	"ai_range": 5.5,
	"ai_arc_cos": 0.10,
	"ai_damage": 14,
	"ai_recover": 0.80,
	"ju_windup": 0.80,
	"ju_radius": 2.8,
	"ju_damage": 8,
	"ju_recover": 0.80,
	"xiao_windup": 0.90,
	"xiao_summon_count": 1,
	"xiao_max_alive": 2,
	"xiao_recover": 0.70,
	"minion_hp": 20,
	"minion_speed": 2.2,
	"minion_damage": 6,
	"minion_attack_range": 1.4,
	"minion_attack_interval": 2.2,
	"minion_attack_windup": 0.55,
	"sweep_windup": 0.82,
	"sweep_radius": 3.6,
	"sweep_damage": 16,
	"sweep_active": 0.20,
	"sweep_recover": 0.95,
	"offer_interval": 9.0,
	"offer_first_delay": 4.0,
	"offer_max_alive": 1,
	"offer_heal_ratio": 0.02,
	"offer_hp": 20,
	"offer_speed": 2.1,
	"grab_windup": 0.75,
	"grab_distance": 3.6,
	"grab_time": 0.28,
	"grab_hit_radius": 1.8,
	"grab_min_interval": 10.0,
	"grab_max_interval": 14.0,
	"grab_first_delay": 5.0,
	"grab_miss_pause": 1.3,
	"grab_hit_pause": 1.5,
	"reverse_duration": 3.2,
	"reverse_mash_required": 6,
	"moon_ascend_time": 0.8,
	"moon_first_delay": 1.2,
	"moon_windup": 2.6,
	"moon_impact_time": 0.25,
	"moon_output_window": 2.8,
	"moon_loop_pause": 0.6,
	"moon_damage": 12,
	"moon_graze_mult": 0.5,
	"moon_safe_y_tolerance": 0.18,
	"moon_graze_margin": 0.24,
	"moon_graze_y_tolerance": 0.48,
	"moon_bypass_iframes": true,
	"beam_top_y": 2.4,
	"beam_size": Vector3(6.0, 0.3, 1.8),
	"beam_pos": Vector3(8.0, 2.25, -4.5),
	"boss_roof_pos": Vector3(10.5, 3.6, -9.6),
	"boss_arena_pos": Vector3(10.0, 0.0, -6.5),
	"duty_task_count": 3,
	"duty_required": 3,
	"recovery_max_pips": 3,
	"frenzy_duration": 12.0,
	"frenzy_walk_speed": 5.5,
	"frenzy_arrive_dist": 0.7,
	"pressure_verse_lock_time": 5.0,
	"pressure_verse_boss_uses": 1,
	"pressure_verse_pip_gain": 1,
	"in_role_pip_cap": 2,
	"taboo_pip_gain": 1,
}

const PRESET_PRACTICE: Dictionary = {
	"move_speed": 5.5,
	"gravity": 24.0,
	"jump_velocity": 7.2,
	"double_jump_velocity": 10.2,
	"player_max_hp": 100,
	"player_hit_stun": 0.10,
	"player_hit_flash": 0.16,
	"player_invuln_on_hit": 0.75,
	"dodge_speed": 14.0,
	"dodge_duration": 0.24,
	"dodge_cooldown": 0.55,
	"dodge_invuln": 0.40,
	"attack_cooldown": 0.48,
	"attack_range": 2.20,
	"attack_half_angle_cos": 0.15,
	"attack_damage": 24,
	"attack_visual_time": 0.24,
	"attack_recovery_time": 0.10,
	"attack_recovery_move_mult": 0.85,
	"attack_hit_y_tolerance": 1.8,
	"boss_max_hp": 240,
	"seal_max": 80,
	"phase2_hp_ratio": 0.66,
	"phase3_hp_ratio": 0.33,
	"boss_move_speed": 2.0,
	"boss_radius": 0.7,
	"boss_height": 2.4,
	"boss_activate_delay": 0.8,
	"face_interval": 0.45,
	"hit_flash_time": 0.14,
	"xi_windup": 0.72,
	"xi_dash_distance": 5.0,
	"xi_dash_time": 0.30,
	"xi_hit_width": 0.95,
	"xi_damage": 10,
	"xi_recover": 0.70,
	"nu_windup": 1.30,
	"nu_radius": 3.0,
	"nu_damage": 14,
	"nu_recover": 0.85,
	"ai_windup": 1.05,
	"ai_range": 5.5,
	"ai_arc_cos": 0.10,
	"ai_damage": 10,
	"ai_recover": 0.80,
	"ju_windup": 0.90,
	"ju_radius": 2.6,
	"ju_damage": 6,
	"ju_recover": 0.80,
	"xiao_windup": 1.00,
	"xiao_summon_count": 1,
	"xiao_max_alive": 1,
	"xiao_recover": 0.70,
	"minion_hp": 20,
	"minion_speed": 2.0,
	"minion_damage": 4,
	"minion_attack_range": 1.4,
	"minion_attack_interval": 2.2,
	"minion_attack_windup": 0.55,
	"sweep_windup": 0.95,
	"sweep_radius": 3.6,
	"sweep_damage": 12,
	"sweep_active": 0.20,
	"sweep_recover": 0.95,
	"offer_interval": 11.0,
	"offer_first_delay": 5.0,
	"offer_max_alive": 1,
	"offer_heal_ratio": 0.01,
	"offer_hp": 20,
	"offer_speed": 1.9,
	"grab_windup": 0.85,
	"grab_distance": 3.6,
	"grab_time": 0.28,
	"grab_hit_radius": 1.6,
	"grab_min_interval": 12.0,
	"grab_max_interval": 16.0,
	"grab_first_delay": 6.0,
	"grab_miss_pause": 1.3,
	"grab_hit_pause": 1.5,
	"reverse_duration": 2.8,
	"reverse_mash_required": 4,
	"moon_ascend_time": 0.8,
	"moon_first_delay": 1.2,
	"moon_windup": 3.0,
	"moon_impact_time": 0.25,
	"moon_output_window": 3.2,
	"moon_loop_pause": 0.6,
	"moon_damage": 8,
	"moon_graze_mult": 0.5,
	"moon_safe_y_tolerance": 0.18,
	"moon_graze_margin": 0.24,
	"moon_graze_y_tolerance": 0.48,
	"moon_bypass_iframes": true,
	"beam_top_y": 2.4,
	"beam_size": Vector3(6.0, 0.3, 1.8),
	"beam_pos": Vector3(8.0, 2.25, -4.5),
	"boss_roof_pos": Vector3(10.5, 3.6, -9.6),
	"boss_arena_pos": Vector3(10.0, 0.0, -6.5),
	"duty_task_count": 3,
	"duty_required": 3,
	"recovery_max_pips": 3,
	"frenzy_duration": 12.0,
	"frenzy_walk_speed": 5.5,
	"frenzy_arrive_dist": 0.7,
	"pressure_verse_lock_time": 5.0,
	"pressure_verse_boss_uses": 1,
	"pressure_verse_pip_gain": 1,
	"in_role_pip_cap": 2,
	"taboo_pip_gain": 1,
}

const PHASE2_HP_THRESHOLD: int = 198   # int(300 * 0.66)
const PHASE3_HP_THRESHOLD: int = 99    # int(300 * 0.33)

const GOAL_START: String = "探索：先找陈老栓问清楚（按 F 交谈）"
const GOAL_NOTICE: String = "探索：查看祠堂前的告示牌"
const GOAL_POOL: String = "探索：去西边酒糟池打捞糟魂酿"
const GOAL_POOL_DIG: String = "探索：再按 F 打捞池底的糟魂酿"
const GOAL_PREPARE: String = "准备：做守祠人三件事入戏，或到封坛台开战"
const GOAL_FIGHT: String = "战斗：封坛千面假人（显形 → 定则 → 封坛）"
const GOAL_FINISHED: String = "已完成：第1章 荒村假人（VSlice-3D-8）"
const DEATH_TEXT: String = "试玩结束，按 R 重试"
const KEYS_TEXT: String = "WASD 移动 | 左键 攻击 | 右键 格挡（长按渐衰） | Shift 闪避/空中翻滚 | Space 跳跃/二段跳 | Q/E/Ctrl 技能 | X 酒引 | 1–4 喝酒 | C 压祟句 | F 交互 | Tab 规则簿 | M 地图/背包/图鉴 | R 重玩 | Esc 暂停 | H 隐藏键位"
const END_CARD_TEXT: String = "VSlice-3D-8 结束 · 第1章荒村假人完成\n\n已完成：序章慢走与渐进引导 / 2 倍荒村与区域重排 / HUD 去重与渐进阶段 / 怪物可击杀与高度带 / 闪避成功与格挡渐衰 / 选角仅附录 A 预设名 / 暂停存读档设置 / 千面假人四合院内院封坛\n下一步：第2章 雾锁幽篁暂未开放\n\n按 R 重玩 · Esc 退出"

const DEBUG_EXPLORATION_FAST_FORWARD: bool = false
const DEBUG_EXPLORATION_PERCENT: float = 100.0

const PROMPT_CHEN: String = "按 F 与陈老栓交谈"
const PROMPT_NOTICE: String = "按 F 查看告示牌"
const PROMPT_POOL_VIEW: String = "按 F 查看酒糟池"
const PROMPT_POOL_DIG: String = "按 F 打捞糟魂酿"
const PROMPT_ALTAR: String = "按 F 扫供桌（守祠人三件事）"
const PROMPT_LAMP: String = "按 F 添灯油（守祠人三件事）"
const PROMPT_PAPER: String = "按 F 摆正红纸人（守祠人三件事）"
const PROMPT_BLOW_LAMP: String = "按 F 吹灯（忌讳）"
const PROMPT_SEAL_ALTAR: String = "按 F 开启封坛台（Boss 战）"

const DIALOGUE_CHEN_TITLE: String = "陈老栓"
const DIALOGUE_CHEN_TEXT: String = "后生，祠堂里的千面假人快压不住了。先记两条村规：别喝别吃村里的东西；一进村看到第二个月亮，就往上跑。再去祠堂前看告示牌，然后去西边酒糟池捞那坛糟魂酿，喝了才有力气。\n对了，我孙子阿寿昨夜跑出去没回来，你要是见着他，喊他回家。"
const DIALOGUE_NOTICE_TITLE: String = "祠堂告示"
const DIALOGUE_NOTICE_TEXT: String = "村规一：白天别信活人，晚上别信假人。\n村规二：天黑别出门，听到有人叫你名字也别应。\n守祠人三件事：扫供桌、添灯油、摆正红纸人。\n忌讳：不可把祠堂的灯吹灭。\n压祟句：脸不对，别看（开战后按 C，5 秒锁脸）。"
const DIALOGUE_POOL_VIEW_TITLE: String = "酒糟池"
const DIALOGUE_POOL_VIEW_TEXT: String = "酒糟池咕嘟冒泡，池底沉着半截酒坛。"
const DIALOGUE_POOL_DIG_TITLE: String = "糟魂酿"
const DIALOGUE_POOL_DIG_TEXT: String = "捞起一坛糟魂酿。喝下去，脚底像踩着没散尽的酒气。"
const DIALOGUE_BLOW_LAMP_TITLE: String = "吹灯（忌讳）"
const DIALOGUE_BLOW_LAMP_TEXT: String = "把祠堂的灯吹灭？这是守祠人的忌讳：当前戏份大于 0 会出戏并让复苏度加一格；戏份为 0 只提示、不加复苏度。"
const DIALOGUE_SEAL_ALTAR_TITLE: String = "封坛台"
const DIALOGUE_SEAL_ALTAR_TEXT: String = "千面假人在坛后沉睡。可先做守祠人三件事入戏，再开战后按 C 念压祟句「脸不对，别看」。"
const DIALOGUE_CONFIRM_HINT: String = "按 F 确认 · Esc 关闭（不推进）"
const DIALOGUE_BLOW_LAMP_HINT: String = "按 F 确认吹灯 · Esc 取消"
const DIALOGUE_SEAL_ALTAR_HINT: String = "按 F 确认开战 · Esc 取消"

const PROMPT_PRESSURE_VERSE: String = "按 C 念压祟句「脸不对，别看」（本场一次 · 5 秒锁脸）"
const TOAST_BROTH_OBTAINED: String = "获得糟魂酿：二段跳 / 行当守祠人 / 压祟句已解锁"
const TOAST_BROTH_NEEDED: String = "先到酒糟池打捞糟魂酿"
const TOAST_NEED_CHEN: String = "先去找陈老栓问清楚"
const TOAST_NEED_NOTICE: String = "先去看祠堂前的告示牌"
const TOAST_POOL_FOUND: String = "池底沉着东西，再按 F 打捞"
const TOAST_POOL_EMPTY: String = "酒糟池已经捞空了"
const TOAST_DUTY_NONE: String = "先到酒糟池打捞糟魂酿，领取守祠人行当"
const TOAST_DUTY_DONE_ALREADY: String = "本轮已完成，不再重复计数"
const TOAST_IN_ROLE: String = "入戏：守祠人三件事完成"
const TOAST_PRESSURE_VERSE: String = "压祟句：脸不对，别看！千面假人 5 秒不能换脸"
const TOAST_PRESSURE_VERSE_ONLY_FIGHT: String = "压祟句只能在 Boss 战中使用"
const TOAST_PRESSURE_VERSE_LOCKED: String = "尚未获得压祟句（先到酒糟池打捞糟魂酿）"
const TOAST_PRESSURE_VERSE_USED: String = "本场压祟句已经用过"
const TOAST_PRESSURE_LOCK_END: String = "压祟句结束：千面假人恢复行动"
const TOAST_FRENZY_START: String = "祟醒！失控 12 秒：走向长明灯（复苏度锁定）"
const TOAST_FRENZY_END: String = "祟醒结束：复苏度归零，醉意 +20"
const TOAST_TABOO_OUT_ROLE: String = "出戏：吹了长明灯，守祠人戏份清零，复苏度 +1"
const TOAST_TABOO_NO_PIP: String = "未入戏/已出戏：当前戏份为 0，吹灯不加复苏度"
const TOAST_TABOO_NOT_UNLOCKED: String = "尚未领取守祠人行当，不结算忌讳与出戏"
const TOAST_DUTY_IN_ROLE_DONE: String = "本轮已入戏/已完成，不再加戏份"
const TOAST_DUTY_DONE: String = "守祠人三件事 %d/%d：%s"
const TOAST_FIGHT_START: String = "千面假人醒了：看脸躲招，按 C 可念压祟句"
const TOAST_PHASE2: String = "定则：面具碎了！清掉献脸小假人，被贴脸时连按 F 撕掉"
const TOAST_PHASE3: String = "封坛：它爬上屋顶了！月亮升起时二段跳上房梁"
const TOAST_OFFERING_SPAWN: String = "献脸小假人来了！打掉它，别让它跑到 Boss 身边"
const TOAST_OFFERING_HEALED: String = "小假人献脸：Boss 回血 +%d"
const TOAST_REVERSE_APPLIED: String = "被贴脸了！左右反转，连按 F 撕掉假脸"
const TOAST_REVERSE_TORN: String = "撕掉了假脸！左右方向恢复"
const TOAST_REVERSE_TIMEOUT: String = "假脸自己脱落了，左右方向恢复"
const TOAST_MOON_RISING: String = "月亮要升了，往上跑！"
const TOAST_MOON_SAFE: String = "房梁挡住了月光"
const TOAST_MOON_GRAZE: String = "擦到月光了，只受一半伤害"
const TOAST_MOON_HIT: String = "被月光砸中了！"
const TOAST_MOON_OUTPUT: String = "它落下来了，快输出！"
const TOAST_SEALED: String = "封坛成功：千面假人被封回残酿坛"
const TOAST_ESCAPE_CLOSE: String = "已关闭对话（未推进）"

const PROMPT_TEMPLE_CLEAR: String = "按 F 土地庙消账（清除未爆暗记）"
const PROMPT_TEMPLE_NONE: String = "土地庙（当前没有未爆暗记）"
const PROMPT_TEMPLE_BURST: String = "土地庙（报应已爆发，无法消账，只能硬吃或逃）"
const PROMPT_BELL: String = "按 F 敲更鼓：切换白天/夜晚"
const PROMPT_RULE_VILLAGER: String = "按 F 跟村民走（试探 R1-01）"
const PROMPT_RULE_FAKE: String = "按 F 跟假人走（试探 R1-01）"
const PROMPT_RULE_GO_OUT: String = "按 F 天黑出门（试探 R1-02）"
const PROMPT_RULE_CALL_NAME: String = "按 F 应答叫名（试探 R1-02）"
const PROMPT_RULE_OFFERING: String = "按 F 吃村里的供品（试探 R1-03）"

const TOAST_TEMPLE_CLEARED: String = "土地庙消账：未爆暗记已清除"
const TOAST_TEMPLE_NONE: String = "身上没有未爆暗记"
const TOAST_TEMPLE_BURST: String = "报应已爆发，土地庙消不掉，只能硬吃或逃"
const TOAST_NIGHT_FALLS: String = "天黑了：村里响起了铃声"
const TOAST_DAWN: String = "天亮了"
const TOAST_RULE_SAFE_DAY_FAKE: String = "白天跟假人走没踩线（R1-01 只禁白天信活人、晚上信假人）"
const TOAST_RULE_SAFE_NIGHT_VILLAGER: String = "夜里活人不作数，这次没踩线（R1-01）"
const TOAST_RULE_SAFE_DAY_OUT: String = "天还亮着，出门不算踩线（R1-02 入夜才生效）"
const TOAST_RULE_SAFE_DAY_CALL: String = "白天没人叫你的名字，这次没踩线（R1-02 入夜才生效）"
const TOAST_RULE_COLLECTED: String = "新收录规则：%s"
const TOAST_RULE_BLOCKED_FRENZY: String = "祟醒中不判规则违规"

const NARRATOR_SPEAKER: String = "菸劇"
const NARRATOR_VIOLATION_DEFAULT: String = "踩线了。别急着喊冤，先记一笔。"
const NARRATOR_VIOLATION_LINES: Dictionary = {
	"R1-01": "白天信活人，晚上信假人……你耳朵是摆设？",
	"R1-02": "天黑了还往外跑、还答应？嫌命长。",
	"R1-03": "村里的东西也敢往嘴里塞，你是真饿。",
	"R1-04": "月亮都升起来了，你还在底下站着？",
}
const NARRATOR_PREBURST_ANOMALY: String = "往上看。"
const NARRATOR_LOST_SOUL_START: String = "失魂了。借皮客、哭丧傀、村里人都围过来了，跑或者扛，撑过这一段。"
const NARRATOR_LOST_SOUL_END: String = "散了。下回长点记性。"
const NARRATOR_TEMPLE_CLEAR: String = "土地庙的香火压住了。暗记消了，别再踩线。"
const NARRATOR_TEMPLE_NONE: String = "你身上干净，没什么可消的。"
const NARRATOR_TEMPLE_BURST: String = "已经爆发的报应，土地庙不收。自己扛着。"
const NARRATOR_RULE_COLLECTED: String = "记下了：%s。别当耳旁风。"

const RULEBOOK_KEYS_HINT: String = "W/S 或 上下键 选择 ｜ 1 未验证 ｜ 2 存疑 ｜ 3 照做 ｜ 4 已划掉 ｜ Tab/B/Esc 关闭"
const RULEBOOK_NO_TRUTH_LABEL: String = "系统只记录是否触发过报应，不替玩家下结论"
