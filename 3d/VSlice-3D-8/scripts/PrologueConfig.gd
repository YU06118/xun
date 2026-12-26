extends RefCounted


const GameConfig = preload("res://scripts/GameConfig.gd")

const SAVE_PATH: String = "user://vslice3d_prologue_save.json"
const SAVE_VERSION: int = 1
const SAVE_MAGIC: String = "vslice3d_prologue"
const STARTUP_FRESH_ON_LAUNCH: bool = true
const STARTUP_SAVE_POLICY: String = "clear_stale_save_and_start_from_prologue"
const RUN_VERSION: String = "VSlice-3D-7"
const MAIN_SCENE_PATH: String = "res://scenes/vslice3d_ch1_slice.tscn"

const OPENING_AUTO_UNLOCK_TIME: float = 10.0
const OPENING_PAGES: Array = [
	{
		"title": "序 · 醉梦",
		"lines": [
			"你不记得自己是怎么到这儿的。",
			"你躺在一口井边，井里没有水，只有一轮月亮。",
		],
	},
	{
		"title": "序 · 村口",
		"lines": [
			"风里有酒糟味。远处像是有人喊你的名字，又像没喊。",
			"你摸了摸腰间的酒葫芦——葫芦是空的。",
		],
	},
	{
		"title": "序 · 起身",
		"lines": [
			"先站起来。看看这是哪儿。",
			"前面有村口、老槐树、田埂，西边似乎有一口酒糟池。",
		],
	},
]
const OPENING_HINT: String = "F / Space 下一页 · B 上一页 · Esc 跳过"
const OPENING_PAGE_FORMAT: String = "%d / %d"

const MEMORY_VILLAGER_POS: Vector3 = Vector3(-18.0, 0.0, 17.2)
const MEMORY_VILLAGER_RADIUS: float = 2.0
const MEMORY_VILLAGER_PROMPT: String = "按 F 和失忆村民说话"
const MEMORY_VILLAGER_TITLE: String = "失忆村民"
const MEMORY_VILLAGER_TEXT: String = "昨天吃了什么？……想不起来了。\n你也是村里人？我瞧你面生。"
const DIALOGUE_CONFIRM_HINT: String = "按 F 确认 · Esc 关闭（不推进）"

const PROLOGUE_DUMMY_POS: Vector3 = Vector3(-9.5, 0.0, 12.0)
const PROLOGUE_DUMMY_RADIUS: float = 2.4
const PROLOGUE_DUMMY_PROMPT: String = "按 F 挑战田埂假人（最弱）"
const PROLOGUE_DUMMY_ACTIVE_PROMPT: String = "田埂假人（慢速近战 · 长前摇）"
const PROLOGUE_DUMMY_NAME: String = "田埂假人"
const PROLOGUE_DUMMY_DEFEAT_TEXT: String = "田埂假人散了。菸劇：就这？走了。"
const PROLOGUE_DUMMY_ACTIVATE_TEXT: String = "田埂假人醒了——它挥得慢，别站原地挨。"

const DUMMY_MAX_HP: int = 80
const DUMMY_DAMAGE: int = 8
const DUMMY_MOVE_SPEED: float = 1.7
const DUMMY_ATTACK_RANGE: float = 1.75
const DUMMY_ATTACK_ARC_COS: float = 0.2
const DUMMY_WINDUP: float = 1.10
const DUMMY_RECOVERY: float = 0.60
const DUMMY_COOLDOWN: float = 2.20
const DUMMY_STUN: float = 0.18
const DUMMY_FLASH: float = 0.12
const DUMMY_KNOCKBACK: float = 1.2
const DUMMY_RADIUS: float = 0.42
const DUMMY_HEIGHT: float = 1.5
const DUMMY_COLOR: Color = Color(0.52, 0.44, 0.36)
const DUMMY_ARMOR_COLOR: Color = Color(0.36, 0.30, 0.24)
const DUMMY_TELEGRAPH_COLOR: Color = Color(0.92, 0.62, 0.24)

const BIND_RADIUS: float = GameConfig.INTERACT_RADIUS_POOL
const BIND_PROMPT: String = "按 F 听酒糟池里的声音"
const BIND_SELECT_PROMPT: String = "按 F 定下身份（选角）"
const BIND_PANEL_PROMPT: String = "按 Tab 打开系统面板看一眼（可关闭）"
const BIND_SPEAKER: String = "菸劇"
const BIND_LINES: Array = [
	"喂，醒醒。老子在你酒葫芦里。",
	"别看了，葫芦里没酒，酒在池子里，去捞。",
	"先别问这是哪儿。问就是醉梦——咳，老子什么也没说。",
	"行了，先把你这副皮囊定下来，老子才好跟着你走。",
]
const BIND_DONE_TEXT: String = "绑定完成：菸劇住进了你的酒葫芦。按 Tab 看看系统面板。"
const BIND_BLOCKED_PANEL_TEXT: String = "先按 Tab 打开系统面板看一眼，再回来定身份。"
const BIND_TASK_TEXT: String = "序章：按 Tab 打开系统面板看一眼"

const PANEL_TABS: Array = ["属性境界", "任务", "成就", "图鉴", "规矩"]
const PANEL_DEMO_DONE_TEXT: String = "系统面板看过了。回酒糟池按 F 定身份。"

const GENDERS: Array = ["男", "女"]

const MALE_NAME_PRESETS: Array = ["晏清", "朗润", "昭晖", "景行", "温叙"]
const FEMALE_NAME_PRESETS: Array = ["栖梧", "归朴", "安澜", "灵均", "望舒"]
const NAME_PRESETS: Array = ["晏清", "朗润", "昭晖", "景行", "温叙", "栖梧", "归朴", "安澜", "灵均", "望舒"]
const NAME_DEFAULT_MALE_INDEX: int = 0
const NAME_DEFAULT_FEMALE_INDEX: int = 0
const NAME_DEFAULT_MALE: String = "晏清"
const NAME_DEFAULT_FEMALE: String = "栖梧"
const NAME_SOURCE_FILE: String = "游戏计划书_v1.16_3D权威版.md（附录 A；作者最新名单已同步）"
const NAME_SOURCE_LINES: String = "v1.16 附录 A（旧五名已替换为作者最新男女十名）"
const NAME_APPENDIX_RAW: String = "主角可选名 | 男：晏清（默认预选）/ 朗润 / 昭晖 / 景行 / 温叙；女：栖梧（默认预选）/ 归朴 / 安澜 / 灵均 / 望舒；仅从上述十名选取，不支持自命名"
const NAME_RULE_STATUS: String = "confirmed_author_list"
const NAME_GENDER_SPLIT: bool = true
const NAME_LIST_SOURCE: String = "author_confirmed_gender_split"
const NAME_CUSTOM_ENABLED: bool = false
const NAME_RANDOM_ENABLED: bool = false

const ORIGINS: Array = [
	{"id": "standard", "name": "标准", "desc": "荒村出身，无额外加成", "selectable": true},
	{"id": "awakener", "name": "醒者的后手", "desc": "二周目开放（当前灰显，不可选）", "selectable": false},
	{"id": "guest", "name": "客座职业", "desc": "第 2 章后解锁（当前灰显，不可选）", "selectable": false},
]

const SCHOOLS: Array = [
	{
		"id": "sword",
		"name": "剑修",
		"desc": "攻 +6% · 暴击 +2%",
		"color": Color(0.86, 0.88, 0.94),
		"mods": {"attack_mult": 0.06, "crit_bonus": 0.02},
	},
	{
		"id": "wine",
		"name": "酒修",
		"desc": "生命 +5 · 醉意增长 -10%",
		"color": Color(0.92, 0.72, 0.34),
		"mods": {"hp_flat": 5, "tipsy_gain_mult": 0.90},
	},
	{
		"id": "body",
		"name": "体修",
		"desc": "受伤 -6% · 生命 +15",
		"color": Color(0.72, 0.48, 0.34),
		"mods": {"damage_taken_mult": 0.94, "hp_flat": 15},
	},
	{
		"id": "side",
		"name": "旁门",
		"desc": "闪避 +4% · 移速 +4%",
		"color": Color(0.56, 0.44, 0.72),
		"mods": {"dodge_bonus": 0.04, "speed_mult": 1.04},
	},
]

const TALENT_PICK_COUNT: int = 3
const TALENTS: Array = [
	{"id": "power", "name": "力大无穷", "desc": "攻击 +12%", "effect": "attack_mult", "value": 0.12},
	{"id": "swift", "name": "手快", "desc": "攻速 +12%", "effect": "attack_cd_mult", "value": 0.88},
	{"id": "ironbone", "name": "铁骨头", "desc": "防御 +15%", "effect": "damage_taken_mult", "value": 0.85},
	{"id": "thickblood", "name": "血厚", "desc": "生命 +20%", "effect": "hp_mult", "value": 0.20},
	{"id": "sharpeye", "name": "眼尖", "desc": "暴击 +8%", "effect": "crit_bonus", "value": 0.08},
	{"id": "nimble", "name": "灵巧", "desc": "闪避 +6%", "effect": "dodge_bonus", "value": 0.06},
	{"id": "bigdrinker", "name": "大酒量", "desc": "酒量 +20", "effect": "liquor_capacity", "value": 20.0},
	{"id": "neverdrunk", "name": "千杯不醉", "desc": "醉意增长 -25%", "effect": "tipsy_gain_mult", "value": 0.75},
	{"id": "drunkpower", "name": "一醉方休", "desc": "醉意≥60 时攻击 +15%", "effect": "drunk_attack_bonus", "value": 0.15},
	{"id": "drunkgold", "name": "醉打金枝", "desc": "对眩晕/倒地伤害 +20%", "effect": "stunned_damage_bonus", "value": 0.20},
]

const POINT_TOTAL: int = 10
const ATTRIBUTES: Array = [
	{"id": "hp", "name": "生命", "per": "每点 +8 生命", "hp_flat": 8},
	{"id": "mp", "name": "灵力", "per": "每点 +5 灵力（面板占位）", "mp_flat": 5},
	{"id": "atk", "name": "攻击", "per": "每点 攻击 +1.5%", "attack_mult": 0.015},
	{"id": "def", "name": "防御", "per": "每点 受伤 -1.2%", "damage_taken_mult": -0.012},
	{"id": "spd", "name": "速度", "per": "每点 移速 +0.4%", "speed_mult": 0.004},
	{"id": "crit", "name": "暴击", "per": "每点 暴击 +0.8%（占位）", "crit_bonus": 0.008},
	{"id": "dodge", "name": "闪避", "per": "每点 闪避 +0.6%（占位）", "dodge_bonus": 0.006},
]

const APPEARANCE: Array = [
	{"id": "cool", "name": "青衫", "color": Color(0.28, 0.68, 0.82), "body_scale": 1.0},
	{"id": "warm", "name": "赭衣", "color": Color(0.78, 0.46, 0.32), "body_scale": 0.96},
	{"id": "pale", "name": "素白", "color": Color(0.82, 0.84, 0.80), "body_scale": 1.04},
]

const GOAL_WAKE: String = "序章：开场翻页（F / Space 继续 · Esc 跳过）"
const GOAL_VILLAGE: String = "序章：在村里转转（失忆村民 / 田埂假人 / 西边酒糟池）"
const GOAL_BIND: String = "序章：去西边酒糟池，按 F 听葫芦里的声音"
const GOAL_PANEL: String = "序章：按 Tab 打开系统面板看一眼"
const GOAL_SELECT: String = "序章：回酒糟池按 F 定下身份（选角）"
const GOAL_MAINLINE: String = GameConfig.GOAL_START
const MAINLINE_TASK_TEXT: String = "主线：先找陈老栓问清楚（第1章荒村）"

const TASK_BADGE: String = "序章"
const MAINLINE_BADGE: String = "第1章"

const WAKE_CENTER: Vector3 = Vector3(60.0, 0.0, 60.0)
const WAKE_SPAWN_POS: Vector3 = GameConfig.WAKE_SPAWN_POS
const WAKE_BOUNDS_HALF: Vector2 = Vector2(6.2, 8.6)
const WAKE_WELL_POS: Vector3 = Vector3(60.0, 0.0, 65.6)
const WAKE_WELL_LABEL_HEIGHT: float = 1.75
const WAKE_WELL_LABEL_OFFSET: Vector3 = Vector3(0.0, 0.35, 0.0)
const WAKE_EXIT_POS: Vector3 = Vector3(60.0, 0.0, 51.6)
const WAKE_SPAWN_EXIT_DISTANCE: float = 16.69
const WAKE_EXIT_RADIUS: float = 1.5
const WAKE_EXIT_AUTO_RADIUS: float = 1.5
const WAKE_TRIGGER_RADIUS: float = 1.5
const WAKE_WAKEUP_BUFFER: float = 0.5
const WAKE_AUTO_TRANSITION: bool = true
const WAKE_F_INTERACT: bool = false
const WAKE_CAM_YAW_DEG: float = GameConfig.WAKE_SPAWN_YAW_DEG
const WAKE_SPAWN_YAW_DEG: float = GameConfig.WAKE_SPAWN_YAW_DEG
const WAKE_LINE: String = "酒气先醒，人后醒。"
const WAKE_GUIDE_LINES: Array[Dictionary] = [
	{"dist": 0.0, "text": "井里没有水，只有一轮月亮。"},
	{"dist": 5.0, "text": "风里有酒糟味。前面像是有光。"},
	{"dist": 10.0, "text": "往光亮处走。慢一点，别急。"},
]
const WAKE_PROMPT: String = ""
const WAKE_AUTO_HINT: String = "慢走 · 走进光亮处自动前往村口"
const WAKE_GOAL: String = "序章·井边：慢走向光亮处（自动进村）"
const WAKE_HINT: String = "序章·井边：只可慢走，动作尚未解锁"
const WAKE_WELL_LABEL: String = "井 · 井里没有水"
const WAKE_EXIT_LABEL: String = "光亮处 → 村口（自动）"

const FADE_OUT_TIME: float = 0.38
const FADE_HOLD_TIME: float = 0.14
const FADE_IN_TIME: float = 0.40

const GOAL_STEP_A: String = "序章·自由探索：和失忆村民聊聊（可选）"
const GOAL_STEP_B: String = "序章·自由探索：去田埂按 F 试打田埂假人（可选）"
const GOAL_STEP_C: String = "序章：去西边酒糟池，按 F 听葫芦里的声音"
const PROMPT_STEP_LOCKED: String = ""
const STEP_LOCKED_MEMORY: String = ""
const STEP_LOCKED_DUMMY: String = ""

const MARK_HIGHLIGHT_COLOR: Color = Color(1.0, 0.86, 0.42)
const MARK_DIM_COLOR: Color = Color(0.60, 0.64, 0.70)
const MARK_NORMAL_COLOR: Color = Color(0.88, 0.92, 0.96)
const ENTITY_MARKERS: Array = [
	{"id": "memory_villager", "label": "失忆村民", "mark": "①", "phase": "VILLAGE_PROLOGUE", "step": 0, "color": Color(0.86, 0.78, 0.52)},
	{"id": "prologue_dummy", "label": "田埂假人（可试打）", "mark": "②", "phase": "VILLAGE_PROLOGUE", "step": 1, "color": Color(0.82, 0.56, 0.40)},
	{"id": "wine_pool", "label": "酒糟池（西边）", "mark": "③", "phase": "VILLAGE_PROLOGUE", "step": 2, "color": Color(0.36, 0.66, 0.78)},
	{"id": "chen", "label": "陈老栓", "mark": "", "phase": "VILLAGE_PROLOGUE", "step": -1, "color": Color(0.72, 0.66, 0.48)},
	{"id": "notice", "label": "告示牌", "mark": "", "phase": "VILLAGE_PROLOGUE", "step": -1, "color": Color(0.80, 0.74, 0.58)},
	{"id": "hall", "label": "祠堂方向", "mark": "", "phase": "VILLAGE_PROLOGUE", "step": -1, "color": Color(0.62, 0.54, 0.50)},
	{"id": "well", "label": "井 · 井里没有水", "mark": "", "phase": "PROLOGUE_WAKE", "step": -1, "color": Color(0.62, 0.70, 0.82)},
	{"id": "exit_light", "label": WAKE_EXIT_LABEL, "mark": "", "phase": "PROLOGUE_WAKE", "step": 0, "color": Color(1.0, 0.82, 0.46)},
]

const STUCK_HINT_SECONDS: float = 45.0
const STUCK_HINT_RADIUS: float = 3.0
const STUCK_HINTS: Dictionary = {
	"PROLOGUE_WAKE": "菸劇：往里看什么？亮处在井对面，走过去。",
	"VILLAGE_0": "菸劇：村里随便转，找村民搭话也行；想听老子说话，就去西边池子按 F。",
	"VILLAGE_1": "菸劇：田埂假人按 F 才开打，不想打就往西边池子走。",
	"VILLAGE_2": "菸劇：西边池子，按 F 听老子说话。",
	"BOUND": "菸劇：面板开了没？Tab 看一眼，回头池边按 F。",
	"SELECTING": "菸劇：磨蹭什么，鼠标点两下就完了。",
	"MAINLINE": "菸劇：村口那老头一直在瞅你，先去搭句话。",
}
const STUCK_HINT_COOLDOWN: float = 8.0

const SELECT_STEPS: Array = ["名号出身", "流派衣衫", "天赋", "属性", "确认"]
const SELECT_STEP_COUNT: int = 5
const SELECT_MOUSE_ONLY: bool = true
const SELECT_LOCK_INPUTS: bool = true
const SELECT_ESC_STEP1_POPUP: bool = true
const SELECT_ESC_BACK_STEP: bool = true
const SELECT_PANEL_TITLE: String = "选角 · 定下这副皮囊"
const SELECT_PANEL_HINT: String = "点击选择 · 上一步 / 下一步 · Esc 返回 / 取消"
const SELECT_CANCEL_TEXT: String = "取消选角？"
const SELECT_CANCEL_SUB: String = "回到酒糟池边；已选内容保留，不推进第1章。"
const SELECT_CANCEL_STAY: String = "继续选角"
const SELECT_CANCEL_EXIT: String = "退出选角"
const SELECT_PREV_TEXT: String = "上一步"
const SELECT_NEXT_TEXT: String = "下一步"
const SELECT_RESET_TEXT: String = "全部重选"
const SELECT_CONFIRM_TEXT: String = "确认定下身份"
const SELECT_POINTS_RESET_TEXT: String = "重置本步加点"
const SELECT_STEP_FORMAT: String = "第 %d / %d 步 · %s"
const SELECT_BLOCK_TALENTS: String = "天赋必须选满 3 项"
const SELECT_BLOCK_POINTS: String = "初始 10 点必须分配完"
const SELECT_BLOCK_NAME: String = "请从预设名中选择一个名字"
const SELECT_OK_TEXT: String = "皮囊定了。先去村口找陈老栓。"
const SELECT_RESELECT_TEXT: String = "已全部重选（未推进流程）"
const SELECT_STEP_NEED_TALENTS: String = "先选满 3 个天赋，再点下一步"
const SELECT_STEP_NEED_POINTS: String = "先把 10 点分配完，再点下一步"
const SELECT_STEP_NEED_NAME: String = "先从预设名中选择一个名字，再点下一步"
const SELECT_CANCELLED_TEXT: String = "已退出选角（内容保留，可回池边按 F 再来）"
const SELECT_BACK_TEXT: String = "返回上一步（内容保留）"
const SELECT_POPUP_OPEN_TEXT: String = "要退出选角吗？"

const HY_FIELDS: Array = [
	"opening_active", "opening_page", "opening_page_count", "opening_skipped", "opening_elapsed",
	"phase", "phase_name", "task_text", "task_badge", "mainline_started",
	"narrator_speaker", "narrator_text", "narrator_timer", "smoke_puff_active", "smoke_puff_timer",
	"panel_tabs", "panel_open_count", "panel_demo_done", "panel_open",
	"gender", "player_name", "origin", "school", "talents", "points", "remaining_points",
	"appearance", "body_scale", "confirmed", "reselect_count",
	"stuck_hint_count", "stuck_seconds", "stuck_phase",
	"save_exists", "save_payload", "resumed_from_save",
	"startup_from_fresh", "startup_save_discarded", "startup_save_policy",
	"run_version", "main_scene",
	"village_step", "village_step_name", "village_step_count",
	"transition_active", "transition_phase", "transition_alpha",
	"camera_input_locked", "mouse_mode",
	"entity_markers", "entity_labels_visible",
	"select_step", "select_step_name", "select_step_count", "select_mouse_only",
	"select_cancel_popup", "select_can_next", "select_next_block_reason",
	"binding_completed", "memory_dialogue_stage", "memory_dialogue_open",
	"memory_dialogue_title", "memory_dialogue_text", "memory_dialogue_lines",
	"system_panel_open", "system_panel_tab_index", "system_panel_tab_name", "system_panel_mouse_mode_required",
	"name_gender_split", "name_presets", "male_presets", "female_presets", "name_list_shared",
	"name_list_source", "name_source_file", "name_source_lines", "name_appendix_raw", "name_gender_rule_status",
	"name_default_male", "name_default_female", "name_selected_gender", "name_selected_confirmed",
	"name_confirmed", "name_unnamed", "name_custom_enabled", "name_random_enabled",
	"selected_name", "selected_gender", "applied_name", "player_name", "player_name_label", "name_applied_ok",
	"flow_stage", "flow_stage_name",
	"enemy_hp_ratios", "enemy_active_states", "enemy_label_priorities",
	"damage_settled", "last_attack_target", "last_attack_damage", "last_attack_hp_before", "last_attack_hp_after",
	"damage_settled_count",
	"wake_spawn_yaw_deg", "wake_spawn_forward", "wake_well_pos",
	"wake_well_collision_center", "wake_well_collision_radius", "wake_well_collision_height",
	"wake_well_label_pos", "wake_spawn_well_clearance", "wake_well",
]
