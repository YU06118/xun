class_name WorldArea
extends Node2D
## 《醺》大世界·荒废古村（契约 4.2）
## 程序化绘制冷青灰 + 暗黄酒糟色调的古村：地面网格、土路、田埂、酒糟池、土地庙、枯井、
## 老槐树、祠堂与旧屋；实例化 player.tscn 于出生点，相机限位；NPC / 纸条 / 土地庙 /
## 酒糟池 / 田埂假人遭遇点交互，全部通过信号与 Main、UI、战斗模块解耦。
## 数据来源：areas / npcs / notes / dialogues / wines / rules（DataTables），缺失时使用默认值并 push_warning。

## 性能：2600×1800 大世界分层绘制——静态场景层（地面/建筑/池沿等）只绘制一次，
## 动态物件层每帧重绘（约 30Hz），前景氛围层（光柱/薄雾/树影/暗角）每帧重绘；
## 静态层贴图优先加载 assets/art/{tiles,props}/，缺失时回退到程序化精细绘制。

signal dialogue_requested(speaker: String, lines: Array)
signal battle_requested(config: Dictionary)
signal interact_hint_changed(text: String)
signal shrine_used
signal wine_available(wine_id: String)
signal drink_wine_requested(wine_id: String)
signal rule_note_read(rule_id: String, title: String, text: String)
signal enemy_killed_in_world
## M4-1：历练木桩领取经验回执（amount 为本次入账经验，result 为 RealmSystem.add_exp 返回）
signal dummy_exp_granted(amount: int, result: Dictionary)
## M3c：酿酒台交互请求（Main 收到后打开酿酒面板）
signal brew_requested()
## M5-S5：副玩法交互请求（kind: fishing / farming / dice；Main 收到后打开副玩法面板）
signal minigame_requested(kind: String)
## CH1-12：第一章到点翻夜（夜幕铃响）；Main 收到后播 ch01-n3 正文
signal chapter_night_bell
## 方案 A：酒糟池记名选角请求（由 Main 打开立名入村界面）。
signal register_name_requested

@export var area_id: String = "area_01"
## CH1-13：白盒调试交互点开关。默认 false：正式游玩隐藏行当/三件事/忌讳/残酿技/压祟句等调试占位点；
## 测试或调试时置 true 并调用 _rebuild_interactables() 重建即可。封印入口属正式玩法，不受此开关影响。
@export var debug_interactables: bool = false

# —— 绘制辅助与渲染分层 ——
const U := preload("res://scripts/world/world_paint_util.gd")
const HdPixel := preload("res://scripts/systems/hd_pixel.gd")
const S := preload("res://scripts/world/world_scene_painter.gd")
const HDW := preload("res://scripts/world/hd_pixel_world.gd")
const WORLD_LABEL_OVERLAY := preload("res://scripts/ui/world_label_overlay.gd")
const POOL_WATER_SHADER := preload("res://assets/shaders/pool_water.gdshader")
const PLATFORM_CANVAS := preload("res://scripts/world/platform_canvas.gd")
const XIN_COURTYARD := preload("res://scripts/world/world_xin_courtyard.gd")
const FONT_CANDIDATES: Array = [
	"C:/Windows/Fonts/STKAITI.TTF",
	"C:/Windows/Fonts/simkai.ttf",
	"C:/Windows/Fonts/STXINGKA.TTF",
]
const TEX_PATHS: Dictionary = {
	"tile_dirt": "res://assets/art/tiles/ground_dirt_a.png",
	"tile_mud": "res://assets/art/tiles/ground_mud_a.png",
	"tile_grass": "res://assets/art/tiles/ground_grass_a.png",
	"tile_moss": "res://assets/art/tiles/ground_moss_a.png",
	"tile_stone": "res://assets/art/tiles/ground_stone_a.png",
	"tile_water": "res://assets/art/tiles/water_ripple.png",
	"house_hall": "res://assets/art/props/house_hall.png",
	"house_a": "res://assets/art/props/house_a.png",
	"house_b": "res://assets/art/props/house_b.png",
	"house_c": "res://assets/art/props/house_c.png",
	"house_d": "res://assets/art/props/house_d.png",
	"shrine": "res://assets/art/props/shrine.png",
	"well": "res://assets/art/props/well.png",
	"tree_huai": "res://assets/art/props/tree_huai.png",
	"pool_edge": "res://assets/art/props/pool_edge.png",
	"scarecrow": "res://assets/art/props/scarecrow.png",
	"note_scroll": "res://assets/art/props/note_scroll.png",
	"lantern": "res://assets/art/props/lantern.png",
	"jar_wine": "res://assets/art/props/jar_wine.png",
	"basket": "res://assets/art/props/basket.png",
	"stump": "res://assets/art/props/stump.png",
	"npc_chen": "res://assets/art/chars/npc_chen.png",
	"npc_zhou": "res://assets/art/chars/npc_laozhou.png",
	"npc_qingyang": "res://assets/art/chars/npc_qingyang.png",
	"npc_baiwu": "res://assets/art/chars/npc_baiwu.png",
	"npc_ashou": "res://assets/art/chars/npc_ashou.png",
}


## 单层画布：加载后只调用对应静态绘制函数（静态层烘焙为单张贴图；动态/前景层每帧重绘）。
class WorldCanvas extends Node2D:
	var world: Node = null
	var mode: String = "static"
	var baked: Texture2D = null

	func _draw() -> void:
		if world == null:
			return
		match mode:
			"baked":
				if baked != null:
					draw_texture_rect(baked, Rect2(0.0, 0.0, world.world_width, world.world_height), false)
				else:
					world._paint_static_layer(self)
			"static":
				world._paint_static_layer(self)
			"dynamic":
				world._paint_dynamic_layer(self)
			"entities":
				world._paint_entities_layer(self)
			"front":
				world._paint_front_layer(self)


## 酒糟池水面画布：矩形节点挂 ShaderMaterial，椭圆遮罩与水体表现全部在 shader 内完成。
## 层级位于静态池面之上、动态环境/实体层之下；角色与名牌在其上方显示。
class PoolWaterCanvas extends Node2D:
	var world: Node = null

	## 池面矩形（节点本地坐标）：内切椭圆即水面范围，供 _draw 与测试共用。
	func get_bounds_rect() -> Rect2:
		if world == null:
			return Rect2()
		var rx: float = world._water_radii.x
		var ry: float = world._water_radii.y
		return Rect2(Vector2(-rx, -ry), Vector2(rx * 2.0, ry * 2.0))

	func _draw() -> void:
		if world == null:
			return
		draw_rect(get_bounds_rect(), Color.WHITE)


# —— 契约常量 ——
const PLAYER_SCENE_PATH := "res://scenes/player.tscn"
const INTERACT_RANGE := 90.0
const ENCOUNTER_TRIGGER_RADIUS := 72.0
const ENCOUNTER_COOLDOWN := 60.0
const ENCOUNTER_ENEMIES: Array = ["m1_1", "m1_1", "m1_1"]

# —— 默认配置（areas.csv 缺失时使用）——
const DEFAULT_WIDTH := 2600.0
const DEFAULT_HEIGHT := 1800.0
const DEFAULT_SPAWN := Vector2(700.0, 1100.0)
const DEFAULT_COLOR_BG := "#11171A"
const DEFAULT_COLOR_GROUND := "#2B3A3D"
const DEFAULT_COLOR_ACCENT := "#9A7A3F"

# —— 第一区默认布局（表缺失时使用）——
const SHRINE_DEFAULT := Vector2(880.0, 880.0)
const POOL_CENTER_DEFAULT := Vector2(1980.0, 760.0)
const POOL_RADIUS := Vector2(180.0, 130.0)
const WINE_POINT_DEFAULT := Vector2(1800.0, 760.0)
const WELL_DEFAULT := Vector2(1080.0, 620.0)
## 老井（纯氛围/规则旁证，探索保底点 well；出生点西侧空地，不压祠堂/土地庙碰撞体）
const OLD_WELL_DEFAULT := Vector2(560.0, 860.0)
const TREE_DEFAULT := Vector2(260.0, 1220.0)
const HALL_DEFAULT := Vector2(1350.0, 400.0)
## M3c 酿酒台默认位置（出生点西侧空地）
const BREW_STATION_DEFAULT := Vector2(500.0, 1060.0)
## M5-S5 副玩法点位（CH1-13 对齐第一章可视地标；M6 场景落地后再按真实点位替换）
## 钓鱼：酒糟池南岸；种田：自留地田块东埂；酒令骰：酒坊屋前空场
const FISHING_SPOT_DEFAULT := Vector2(1980.0, 915.0)
const FARMING_SPOT_DEFAULT := Vector2(780.0, 1420.0)
const DICE_SPOT_DEFAULT := Vector2(1560.0, 600.0)
const ENCOUNTER_SPOTS: Array = [Vector2(420.0, 1460.0), Vector2(2260.0, 1330.0), Vector2(330.0, 720.0)]
## M4-1：历练木桩位置（出生点南侧，靠近土地庙；白盒训练交互点，F 发放本级经验）
const DUMMY_POS: Vector2 = Vector2(860.0, 1180.0)
## CH1-09：老周酒篓拾取点（晒谷场东南缘，避开既有交互点与静态道具）
const LAOZHOU_BASKET_POS: Vector2 = Vector2(1230.0, 1190.0)
## FB-008：老槐树旁树桩（相对树干偏移）
const TREE_STUMP_OFFSET := Vector2(92.0, 12.0)
## FB-016：荒村石碑位置（与 _props_static 中 stele 占位一致）
const VILLAGE_STELE_POS := Vector2(896.0, 1524.0)
## FB-030：土地庙上香过场遮罩时长（秒）
const SHRINE_ANIM_DURATION := 0.8
## FB-019：主祟封印开放门槛：本章规则收录数 / 探索点位数下限；主线任务须已接取
const SEAL_MIN_RULES := 2
const SEAL_MIN_EXPLORE := 3
## FB-030：土地庙递进台词（第 1 / 2 / 3 次；第 4 次起沉默）
const SHRINE_LINES: Array = [
	"香火钱老子替你欠着。身上那点晦气，消了。",
	"又来了？拜一拜就走吧，别在庙里磨蹭。",
	"你到底要拜几回？香都快被你烧完了。",
]
const BOUNDARY_THICKNESS := 60.0
const EDGE_MARGIN := 32.0

# —— 世界配置 ——
var world_width: float = DEFAULT_WIDTH
var world_height: float = DEFAULT_HEIGHT
var _bg_color: Color = Color(0.067, 0.09, 0.102, 1.0)
var _ground_color: Color = Color(0.169, 0.227, 0.239, 1.0)
var _accent_color: Color = Color(0.604, 0.478, 0.247, 1.0)
var _spawn_point: Vector2 = DEFAULT_SPAWN

# —— 世界数据 ——
var _npcs: Array = []          # {npc_id,name,role,pos,dialogue_id,quest_id,speaker,lines}
var _notes: Array = []         # {note_id,rule_id,title,text,description,pos}
var _read_notes: Dictionary = {}   # note_id -> true
var _encounters: Array = []    # {id,pos,enemies,defeated,ready_at}
var _hidden: Array = []        # {hidden_id,name,kind,reveal_level,pos}（M3-3 隐藏物）
# CH1-08 真机回归：醉意档变化（饮酒/消退）后重建隐藏物交互点；_redraw_seq 记录请求重绘次数供测试断言
var _last_intox_tier: int = -1
var _redraw_seq: int = 0
var _shrine_pos: Vector2 = SHRINE_DEFAULT
var _pool_center: Vector2 = POOL_CENTER_DEFAULT
var _pool_radii: Vector2 = POOL_RADIUS
var _wine_pos: Vector2 = WINE_POINT_DEFAULT
var _wine_id: String = ""
var _well_pos: Vector2 = WELL_DEFAULT
var _well_pos: Vector2 = WELL_DEFAULT
var _old_well_pos: Vector2 = OLD_WELL_DEFAULT
var _tree_pos: Vector2 = TREE_DEFAULT
var _hall_pos: Vector2 = HALL_DEFAULT
## M3c 酿酒台位置
var _brew_pos: Vector2 = BREW_STATION_DEFAULT
## M5-S5 副玩法占位点
var _fishing_pos: Vector2 = FISHING_SPOT_DEFAULT
var _farming_pos: Vector2 = FARMING_SPOT_DEFAULT
var _dice_pos: Vector2 = DICE_SPOT_DEFAULT

# —— 装饰数据 ——
var _patches: Array = []
var _ripples: Array = []
var _bubbles: Array = []
var _fields: Array = []        # Rect2
var _roads: Array = []         # Array[Vector2]
var _houses: Array = []        # {pos,w,h,warm}
var _grass: Array = []         # {pos,lean,h,dry,seed}
var _pebbles: Array = []       # {pos,r,seed}
var _leaves: Array = []        # {pos,size,ang,tone}
var _cracks: Array = []        # {pts: PackedVector2Array, w: float}
var _props_static: Array = []  # {kind,pos,s,seed}
var _lamp_posts: Array = []    # {pos,phase}
var _ribbons: Array = []       # {pos,len,phase}
var _glow_spots: Array = []    # {pos,phase,r,speed,drift}
var _sun_shafts: Array = []    # {pos,len,w,alpha,phase}
var _mist_bands: Array = []     # {pos,phase,drift,rx,ry,alpha} 世界固定薄雾带（不跟随玩家）
var _foot_ripples: Array = []  # {pos,age,life} 池内踩踏生成的运行时涟漪
var _water_radii: Vector2 = Vector2(180.0, 130.0)

# —— 渲染分层 ——
var _textures: Dictionary = {}     # key -> Texture2D（贴图缺失则该键不存在 → 程序化回退）
var _layer_static: Node2D = null   # 静态场景层（烘焙成单张贴图，只绘制一次）
var _layer_dynamic: Node2D = null  # 动态环境层（水面/香火/灯笼/树影光斑）
var _layer_entities: Node2D = null # 动态物件层（排序后的 NPC/纸条/假人/高亮环，位于玩家之上）
var _layer_front: Node2D = null    # 前景氛围层（浮尘/光柱/薄雾/树影/暗角）
var _pool_water: Node2D = null     # 酒糟池水面（ShaderMaterial 节点，静态层之上、动态层之下）
var _platforms: Array = []          # 当前区域 world 场景平台表（HeightRules 标准化字典）
var _platform_canvas: Node2D = null # 平台白盒画布（静态层之上、实体层之下）
## 无月天井专属院子画布（仅 area_05_xin 可见）；普通区域为隐藏空节点。
var _xin_courtyard: Node2D = null
var height_system_enabled: bool = true  # B 方案高度系统开关；关闭时不加载平台、支撑高度恒为 0
var _pool_water_radii_cache: Vector2 = Vector2.ZERO  # 上次同步给池面矩形的半径，变化时补 queue_redraw
var _screen_label_layer: CanvasLayer = null  # 屏幕空间高清文字层（CanvasLayer 3）
var _screen_labels_ready: bool = false
var _static_tex: ImageTexture = null
var _static_bake_generation: int = 0 # 丢弃区域切换前尚未完成的旧静态烘焙
var _font_loaded: bool = false

# —— 运行时 ——
var _player: Node2D = null
var _boundary: StaticBody2D = null
var _interactables: Array = []
var _nearest: Dictionary = {}
var _hint: String = ""
var _world_active: bool = true
var _clock: float = 0.0
var _anim_time: float = 0.0
var _pending_encounter_id: String = ""
var _font: Font = null
var _redraw_accum: float = 0.0
var _warned_missing_player: bool = false
# FB-030：土地庙递进台词计数（持久化进 GameState.flags）与过场遮罩状态
var _shrine_anim_t: float = -1.0
var _shrine_layer: CanvasLayer = null
var _shrine_veil: ColorRect = null
# FB-016：石碑放大查看遮罩开合状态
var _stele_open: bool = false
var _stele_layer: CanvasLayer = null
var _stele_backdrop: ColorRect = null
# CH1-01/02：夜幕铃响与主线第 3/4 步最小流程
const NIGHT_BELL_TIME := 40.0        # 进村计时到点天黑响铃（秒）
const HIGH_ZONE_H := 40.0            # 「高处」判定：脚底高度达到一层平台（56px）即可
const Q1_VISITED_NPCS_MAX := 3       # 走访三户去重口径
var _night: bool = false
var _moon_at: float = -1.0
var _moon_announced: bool = false

# CH1-07/11：阿寿捉迷藏支线（q2_side）躲藏点；第三点「枯井边」复用老井交互点。
const ASHOU_QUEST_ID := "q2_side"
const ASHOU_HIDE_SPOTS: Array = [
	{"key": "ashou_hide_1", "label": "晒谷场", "pos": Vector2(2140.0, 1400.0), "event": "ashou_hide_1"},
	{"key": "ashou_hide_2", "label": "祠堂后", "pos": Vector2(1350.0, 250.0), "event": "ashou_hide_2"},
]
## 两次找到阿寿时的台词（下标与 ASHOU_HIDE_SPOTS 对齐）
const ASHOU_FOUND_LINES: Array = [
	["（阿寿从晒谷的草垛后探出脑袋）找到我啦！下一次可没这么容易被你逮着。"],
	["咦，你怎么又找来了……走吧，我带你去枯井那边。"],
]


func _ready() -> void:
	HdPixel.apply_nearest_filter(self)
	_ensure_input_actions()
	area_id = _start_area_id()
	_load_area_config()
	_load_platforms()
	_load_npcs()
	_load_notes()
	_load_encounters()
	_load_hidden()
	_build_decor()
	_build_layers()
	_build_boundary()
	_spawn_player()
	_setup_camera()
	_rebuild_interactables()
	_last_intox_tier = GameState.intox_tier() if has_node("/root/GameState") else -1
	_font = _load_font()
	_build_screen_labels()
	_update_hint()
	_queue_all_redraw()
	queue_redraw()


func _process(delta: float) -> void:
	if not _world_active:
		return
	_update_shrine_anim(delta)
	_clock += delta
	_anim_time += delta
	_update_chapter1_clock()
	# CH1-08 真机回归：醉意档变化（饮酒/消退）时重建交互点，隐藏物才按档位注册/撤下并重绘补贴图
	if has_node("/root/GameState"):
		var tier: int = GameState.intox_tier()
		if tier != _last_intox_tier:
			_last_intox_tier = tier
			_rebuild_interactables()
	_keep_player_in_bounds()
	if _player == null:
		_set_hint("")
		_nearest = {}
	else:
		var dead: bool = _player.has_method("is_dead") and bool(_player.call("is_dead"))
		if dead:
			_set_hint("")
			_nearest = {}
		else:
			_check_auto_encounters()
			_update_hint()
	# 动态层与前景层按约 30Hz 重绘；静态层不重绘。
	_sync_pool_water()
	_update_foot_ripples(delta)
	_redraw_accum += delta
	if _redraw_accum >= 0.033:
		_redraw_accum = 0.0
		if _layer_dynamic != null:
			_layer_dynamic.queue_redraw()
		if _layer_front != null:
			_layer_front.queue_redraw()
	# HD 像素（P0）：相机位置吸附整数美术像素（只动渲染，不改玩家逻辑坐标）
	if _player != null:
		HdPixel.snap_camera(_player.get_node_or_null("Camera") as Camera2D)


func _unhandled_input(event: InputEvent) -> void:
	if not _world_active:
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var pressed := false
	if _stele_open and (key_event.physical_keycode == KEY_ESCAPE or key_event.keycode == KEY_ESCAPE):
		_close_stele()
		get_viewport().set_input_as_handled()
		return
	if InputMap.has_action("interact") and key_event.is_action_pressed("interact"):
		pressed = true
	elif key_event.physical_keycode == KEY_F or key_event.keycode == KEY_F:
		pressed = true
	if pressed:
		if interact():
			get_viewport().set_input_as_handled()


# ——————————————————————————————— 外部接口（契约 4.2）———————————————————————————————

## 返回世界里的玩家节点（类型为 PlayerCharacter；用 Node2D 声明避免跨模块类名强依赖）。
func get_player() -> Node2D:
	return _player


## 当前可交互点副本（白盒测试 / 调试用）。
func get_interactables() -> Array:
	return _interactables.duplicate(true)


# ---- M5 八区：区域 / 探索度 / 封坛 / 切换 ----

## 起始区域：读存档 current_area；缺省回落 @export。
func _start_area_id() -> String:
	if has_node("/root/GameState"):
		var sid := GameState.current_area_id()
		if sid != "":
			return sid
	return area_id


func get_area_id() -> String:
	return area_id


## 当前区域表行（areas.csv）；缺表返回空字典。
func get_area_data() -> Dictionary:
	if not has_node("/root/DataTables"):
		return {}
	return DataTables.get_row("areas", area_id, "area_id")


## 当前区域平台表副本（白盒测试 / 玩家查询用）。
func get_platforms() -> Array:
	return _platforms.duplicate(true)


## pos 处当前支撑高度；高度系统关闭或无平台时返回 0。
func get_support_height(pos: Vector2, current_h: float = 0.0) -> float:
	if not height_system_enabled or _platforms.is_empty():
		return 0.0
	return HeightRules.support_height_at(_platforms, pos, current_h)


## 探索度进度：{visited, total, ratio, tier, marks, unlocked_rewards, pending_rewards}；tier 0 未访 / 1 粗探 / 2 深访 / 3 尽览。
## total 以 explore_points.csv 点位表为准（G-2）；表未覆盖的区回落 areas.csv explore_points。
func explore_progress() -> Dictionary:
	var visited: Array = GameState.explore_visited(area_id) if has_node("/root/GameState") else []
	var total := 0
	if has_node("/root/GameState") and GameState.explore_system != null:
		total = GameState.explore_system.total_points(area_id)
	if total <= 0:
		var row := get_area_data()
		if not row.is_empty():
			total = DataTables.to_int(row.get("explore_points", 8), 8)
	var n := mini(visited.size(), total)
	var tier := GameState.explore_tier(n, total)
	var unlocked: Array = []
	var pending: Array = []
	if has_node("/root/GameState") and GameState.explore_system != null:
		var prog: Dictionary = GameState.explore_system.progress(area_id)
		unlocked = prog.get("unlocked_rewards", [])
		pending = prog.get("pending_rewards", [])
	return {
		"visited": n,
		"total": total,
		"ratio": clampf(float(n) / float(maxi(1, total)), 0.0, 1.0),
		"tier": tier,
		"marks": visited.duplicate(),
		"unlocked_rewards": unlocked,
		"pending_rewards": pending,
	}


## CH1-01：登记探索点（按 key 去重，表外 id 不入账）并上报 explore_mark 事件；返回是否首次计入。
func _mark_explore_once(mark: String) -> bool:
	if mark == "" or not has_node("/root/GameState"):
		return false
	var visited: Array = GameState.explore_visited(area_id)
	if visited.has(mark):
		return false
	var discovered: bool = GameState.explore_discover(area_id, mark)
	if not discovered:
		return false
	if has_node("/root/QuestManager"):
		QuestManager.report_event("explore_mark")
	return true


## CH1-01：旧档兼容——探索点为空的存档按已收录规则折算补齐，避免 Boss 门槛被锁死。
func _backfill_explore_from_rules() -> void:
	if not has_node("/root/GameState") or not has_node("/root/RuleManager"):
		return
	if not GameState.explore_visited(area_id).is_empty():
		return
	for r in RuleManager.collected_rules(-1):
		if not (r is Dictionary):
			continue
		var rid: String = str(r.get("rule_id", "")).strip_edges()
		if rid != "":
			GameState.mark_explore(area_id, "rule:" + rid)


## CH1-02：主线走访三户去重计数（按 npc_id 记入存档 flags）。
func _register_npc_visit(npc_id: String) -> void:
	if npc_id == "" or not has_node("/root/GameState"):
		return
	var arr: Array = []
	var raw: Variant = GameState.flags.get("q1_visited_npcs", [])
	if raw is Array:
		arr = (raw as Array).duplicate()
	if not arr.has(npc_id):
		arr.append(npc_id)
		GameState.flags["q1_visited_npcs"] = arr
	if has_node("/root/QuestManager") and QuestManager.is_active("q1_main"):
		# 第 2 步「走访三户」用专用事件 q1_visit_three，避免任意一次 talk_npc 就跳步
		if int(QuestManager.get_step("q1_main")) == 1 and arr.size() >= Q1_VISITED_NPCS_MAX:
			QuestManager.report_event("q1_visit_three")


## CH1-02：最小可玩的第 3、4 步——天黑响铃 → 躲进屋檐 → 第二个月亮升起 → 上高处。
func _update_chapter1_clock() -> void:
	if area_id != "area_01" or not has_node("/root/QuestManager"):
		return
	if not QuestManager.is_active("q1_main"):
		return
	var step: int = int(QuestManager.get_step("q1_main"))
	if not _night and _clock >= NIGHT_BELL_TIME:
		_night = true
		chapter_night_bell.emit()
		if step <= 2:
			_system_line("天黑了，村口响起一阵铃声——有人在喊你的名字，别应。快躲进屋里！", 4.0)
			_toast("天黑响铃：躲进任意屋檐下", 3.0)
		_queue_all_redraw()
	if step < 2 or _player == null or not is_instance_valid(_player):
		return
	var ppos: Vector2 = _player.global_position
	if step == 2:
		if _night and _near_house_front(ppos):
			var res: Dictionary = QuestManager.complete_step("q1_main", 2)
			if bool(res.get("ok", false)):
				_moon_at = _clock + 3.0
				_toast("你躲进屋里，铃声渐渐远了……", 2.6)
		return
	if step == 3:
		if _moon_at < 0.0:
			_moon_at = _clock + 3.0
		if _clock >= _moon_at and not _moon_announced:
			_moon_announced = true
			_system_line("第二个月亮升起来了。往高处跑！", 3.5)
			_toast("第二个月亮升起：前往祠堂旁白盒高台", 3.0)
		if _moon_announced and _player_on_high_ground():
			if _mark_explore_once("high_point"):
				QuestManager.report_event("q1_high_point")
				_toast("你爬上了高处，月光慢了下来。", 2.8)


## 屋前门廊判定：屋基（pos）正下方一条横带算「躲进屋檐下」。
func _near_house_front(pos: Vector2) -> bool:
	for h in _houses:
		var base: Vector2 = h.get("pos", Vector2.ZERO)
		var w: float = float(h.get("w", 184.0))
		if absf(pos.x - base.x) <= w * 0.5 + 24.0 and pos.y >= base.y - 12.0 and pos.y <= base.y + 96.0:
			return true
	return false


## 高处判定：玩家脚底离地（z_height）或所在支撑面达到一层平台高度。
func _player_on_high_ground() -> bool:
	if _player == null:
		return false
	var ph: float = float(_player.get("z_height"))
	var sup: float = float(_player.get("support_height"))
	return maxf(ph, sup) >= HIGH_ZONE_H


## 封当前区域主祟（Boss 胜利后调用；重复封坛幂等）。
func seal_current_boss() -> void:
	if not has_node("/root/GameState"):
		return
	var row := get_area_data()
	var gid := str(row.get("ghost_id", ""))
	if gid != "":
		GameState.set_sealed(gid)
		# CH1-03：主祟封坛胜利即完成当前章节（chapters.csv 的 unlock=chapter_done:chXX 与区域解锁同步）
		_report_chapter_sealed()
		# 第七章双 Boss 顺序：主祟封坛后重建交互点，望月台裂隙才出现淮的入口
		_rebuild_interactables()


## 当前区域章节（读 areas.csv，缺行回落 1）。
func _current_chapter() -> int:
	var row := get_area_data()
	var ch := int(row.get("chapter", 1))
	return ch if ch > 0 else 1


# ---- CH1-14：已读纸条 / 已击败遭遇点持久化（存 GameState.flags，随存档往返）----
## 键按 area_id 命名空间，避免不同区域的纸条/遭遇 id 撞串；条目格式 "area_id:id"。
const FLAG_READ_NOTES := "read_notes"
const FLAG_DEFEATED_ENCOUNTERS := "defeated_encounters"
## 章末二选一：是否把阿寿真相告知陈老栓。三态：null 未选 / true 告知 / false 瞒着。随存档往返。
const FLAG_ASHOU_TRUTH := "ashou_truth_told"


func _persist_read_notes() -> void:
	var ids: Array = []
	for nid in _read_notes.keys():
		ids.append(nid)
	_persist_keyed(FLAG_READ_NOTES, ids)


func _persist_defeated_encounters() -> void:
	var ids: Array = []
	for enc in _encounters:
		if bool(enc.get("defeated", false)):
			ids.append(enc.get("id", ""))
	_persist_keyed(FLAG_DEFEATED_ENCOUNTERS, ids)


## 合并式持久化：保留 flags 旧数组里所有非当前 area_id 前缀的条目，再追加当前区域条目并去重，
## 避免从 area_01 切到 area_02 后本区一次写入把其他区域的已读/已击败记录覆盖掉。
func _persist_keyed(flag_key: String, local_ids: Array) -> void:
	if not has_node("/root/GameState"):
		return
	var kept: Array = []
	var raw: Variant = GameState.flags.get(flag_key, [])
	if raw is Array:
		for entry in raw:
			var s := str(entry)
			var colon := s.find(":")
			var prefix := s if colon < 0 else s.substr(0, colon)
			if prefix != area_id:
				kept.append(s)
	for local_id in local_ids:
		var entry := "%s:%s" % [area_id, str(local_id)]
		if not kept.has(entry):
			kept.append(entry)
	GameState.flags[flag_key] = kept


## 从 flags 还原当前区域已读纸条；坏类型/空串丢弃。
func _restore_read_notes() -> void:
	if not has_node("/root/GameState"):
		return
	var raw: Variant = GameState.flags.get(FLAG_READ_NOTES, [])
	if not (raw is Array):
		return
	for entry in raw:
		var parts := str(entry).split(":", true, 1)
		if parts.size() == 2 and parts[0] == area_id and parts[1] != "":
			_read_notes[parts[1]] = true


## 从 flags 还原当前区域已击败遭遇点；defeated=true 后触发/交互/自动遭遇三路都跳过，ready_at 置 0 不影响。
func _restore_defeated_encounters() -> void:
	if not has_node("/root/GameState"):
		return
	var raw: Variant = GameState.flags.get(FLAG_DEFEATED_ENCOUNTERS, [])
	if not (raw is Array):
		return
	var ids: Array = []
	for entry in raw:
		var parts := str(entry).split(":", true, 1)
		if parts.size() == 2 and parts[0] == area_id and parts[1] != "":
			ids.append(parts[1])
	for enc in _encounters:
		if ids.has(str(enc.get("id", ""))):
			enc["defeated"] = true
			enc["ready_at"] = 0.0


## CH1-14：本章主线任务 id。按 quests 表 chapter 匹配当前章节；类型判定优先读行内
## type/category/quest_type/kind 字段，缺省回落 QuestManager.quest_type；同时排除 sidequests 表支线。
## 查不到返回空串——对应章节未配置主线时闸门不再卡「主线任务尚未接取」。
func _chapter_main_quest_id() -> String:
	var ch := _current_chapter()
	if not has_node("/root/DataTables"):
		return ""
	var side_ids: Dictionary = {}
	for row in DataTables.get_table("sidequests"):
		side_ids[str(row.get("id", ""))] = true
	var qm := get_node_or_null("/root/QuestManager")
	for row in DataTables.get_table("quests"):
		if int(row.get("chapter", 0)) != ch:
			continue
		var id := str(row.get("id", ""))
		if id == "" or side_ids.has(id):
			continue
		if _row_is_main(row, id, qm):
			return id
	return ""


func _row_is_main(row: Dictionary, id: String, qm: Node) -> bool:
	for field in ["type", "category", "quest_type", "kind"]:
		if row.has(field):
			var v := str(row.get(field, "")).strip_edges().to_lower()
			if v != "":
				return v in ["main", "主线", "story", "primary"]
	if qm != null:
		return str(qm.call("quest_type", id)) == "main"
	return id.contains("main")


## 前一章主祟 ghost_id（章节-1 对应区）；查不到返回空串。
func _prev_ghost(ch: int) -> String:
	if ch <= 1 or not has_node("/root/DataTables"):
		return ""
	for r in DataTables.get_table("areas"):
		if int(r.get("chapter", 0)) == ch - 1:
			return str(r.get("ghost_id", ""))
	return ""


## 区域开放闸门：area_01 默认开放；其余区需前一区主祟封坛。
func is_area_unlocked(area_id: String) -> bool:
	var row: Dictionary = {}
	if has_node("/root/DataTables"):
		row = DataTables.get_row("areas", area_id, "area_id")
	if row.is_empty():
		return false
	if not has_node("/root/GameState"):
		return true
	var ch := int(row.get("chapter", 1))
	return GameState.is_area_unlocked(area_id, _prev_ghost(ch))


## 切换区域。区域表缺行 / 同区 / 未开放返回 false；成功后写存档并重载配置、NPC、纸条。
func switch_area(target: String) -> bool:
	if target == "" or target == area_id:
		return false
	var row: Dictionary = {}
	if has_node("/root/DataTables"):
		row = DataTables.get_row("areas", target, "area_id")
	if row.is_empty():
		return false
	if not is_area_unlocked(target):
		return false
	area_id = target
	if has_node("/root/GameState"):
		GameState.set_current_area(target)
	_load_area_config()
	_load_platforms()
	_load_npcs()
	_load_notes()
	_load_hidden()
	_build_decor()
	if _player != null and _player.has_method("reset_state"):
		_player.call("reset_state", _spawn_point, false)
	_inject_platforms_to_player()
	_rebuild_area_collisions()
	_setup_camera()
	_rebuild_interactables()
	_refresh_xin_courtyard()
	_update_hint()
	_sync_pool_water()
	_refresh_static_layer()
	_queue_all_redraw()
	queue_redraw()
	return true


## 隐藏子区（无月天井）入口：不走章节封坛闸门，由旧门钥匙校验后进入。
func enter_hidden_area(target: String) -> bool:
	if target == "" or target == area_id:
		return false
	var row: Dictionary = {}
	if has_node("/root/DataTables"):
		row = DataTables.get_row("areas", target, "area_id")
	if row.is_empty():
		return false
	area_id = target
	if has_node("/root/GameState"):
		GameState.set_current_area(target)
	_load_area_config()
	_load_platforms()
	_load_npcs()
	_load_notes()
	_load_hidden()
	_build_decor()
	if _player != null and _player.has_method("reset_state"):
		_player.call("reset_state", _spawn_point, false)
	_inject_platforms_to_player()
	_rebuild_area_collisions()
	_setup_camera()
	_rebuild_interactables()
	_refresh_xin_courtyard()
	_update_hint()
	_sync_pool_water()
	_refresh_static_layer()
	_queue_all_redraw()
	queue_redraw()
	return true


## 「窖主钥匙」持有标记（第九窖奖励流程实装前以等价 flags 标记兜底）。
func has_jiaozhu_key() -> bool:
	if not has_node("/root/GameState"):
		return false
	return bool(GameState.flags.get("jiaozhu_key", false))


## 仅在无月天井区域显示院子画布；其余区域隐藏。
func _refresh_xin_courtyard() -> void:
	if _xin_courtyard == null:
		return
	var visible: bool = area_id == "area_05_xin"
	_xin_courtyard.visible = visible
	if visible:
		_xin_courtyard.call("setup", self)
	else:
		_xin_courtyard.queue_redraw()


## Main 切换状态时调用：禁用/恢复玩家输入并暂停/恢复世界逻辑（动画、遭遇检测、提示刷新）。
func set_world_active(active: bool) -> void:
	_world_active = active
	if _player != null and _player.has_method("set_input_enabled"):
		var alive: bool = true
		if _player.has_method("is_dead"):
			alive = not bool(_player.call("is_dead"))
		_player.call("set_input_enabled", active and alive)
	if not active:
		_nearest = {}
		_set_hint("")
	else:
		_update_hint()


## 战斗结束回调（由 Main 调用）。胜利：移除当前遭遇点并上报 battle_won；失败：保留遭遇点并进入冷却。
func on_battle_finished(result: Dictionary) -> void:
	if not (result is Dictionary):
		result = {}
	var victory: bool = bool(result.get("victory", false))
	var enc: Dictionary = _find_encounter(_pending_encounter_id)
	_pending_encounter_id = ""
	if victory:
		if not enc.is_empty():
			enc["defeated"] = true
			enc["ready_at"] = _clock + ENCOUNTER_COOLDOWN
			_persist_defeated_encounters()
			_mark_explore_once("enc:" + str(enc.get("id", "")))
		if has_node("/root/QuestManager"):
			QuestManager.report_event("battle_won")
		enemy_killed_in_world.emit()
		if _player != null and _player.has_method("sync_from_game_state"):
			_player.call("sync_from_game_state")
	else:
		if not enc.is_empty():
			enc["ready_at"] = _clock + ENCOUNTER_COOLDOWN
	_rebuild_interactables()
	_update_hint()
	_queue_all_redraw()
	queue_redraw()


## 新游戏/读档重开时重置世界到初始：玩家回出生点并恢复生命；已读纸条 / 已击败遭遇点从 flags 恢复。
## preserve_vitals=true 用于读档恢复：保留存档里的 HP/MP，不回满（QA-02）。
## 新游戏时 GameState.reset() 已给满血，默认也无需回满。
func reset_world(preserve_vitals: bool = true) -> void:
	# M5：按存档当前区域重载配置 / NPC / 纸条（读档恢复旧档缺字段时回落 area_01）。
	area_id = _start_area_id()
	_load_area_config()
	_load_platforms()
	_load_npcs()
	_load_notes()
	_load_hidden()
	_build_decor()
	for i in range(_encounters.size()):
		var enc: Dictionary = _encounters[i]
		enc["defeated"] = false
		enc["ready_at"] = 0.0
	# CH1-14：读档从 flags 恢复已读纸条 / 已击败遭遇；新游戏 flags 为空，全部回到初始。
	_restore_defeated_encounters()
	_pending_encounter_id = ""
	_clock = 0.0
	_anim_time = 0.0
	_night = false
	_moon_at = -1.0
	_moon_announced = false
	# CH1-01：读档恢复旧档时按已收录规则折算补齐探索点，避免存档探索度为 0 被 Boss 门槛锁死
	if preserve_vitals:
		_backfill_explore_from_rules()
	_nearest = {}
	_set_hint("")
	if has_node("/root/GameState") and not preserve_vitals:
		GameState.heal(GameState.max_hp)
		GameState.restore_mp(GameState.max_mp)
	if _player != null:
		if _player.has_method("reset_state"):
			_player.call("reset_state", _spawn_point, preserve_vitals)
		else:
			_player.global_position = _spawn_point
		if _player.has_method("refill") and not preserve_vitals:
			_player.call("refill")
		if _player.has_method("set_input_enabled"):
			_player.call("set_input_enabled", _world_active)
	_inject_platforms_to_player()
	_rebuild_area_collisions()
	_setup_camera()
	if has_node("/root/GameState"):
		GameState.state_changed.emit()
	_rebuild_interactables()
	_refresh_xin_courtyard()
	_update_hint()
	_sync_pool_water()
	_refresh_static_layer()
	_queue_all_redraw()
	queue_redraw()
	# M7：按区域挂探索曲与环境音层（昼夜时钟尚未实现，night 预留 false）
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_cue"):
		am.call("play_cue", am.call("cue_for_area", area_id, false))


## 触发最近可交互物（F 键走 _unhandled_input；测试/外部也可直接调用）。返回是否发生了交互。
func interact() -> bool:
	if not _world_active or _player == null:
		return false
	if _player.has_method("is_dead") and bool(_player.call("is_dead")):
		return false
	# FB-016：石碑放大视图开合期间，F 优先关闭视图
	if _stele_open:
		_close_stele()
		return true
	var target: Dictionary = _find_nearest()
	if target.is_empty():
		return false
	_nearest = target
	match str(target.get("kind", "")):
		"note":
			_interact_note(target)
		"npc":
			_interact_npc(target)
		"hidden":
			_interact_hidden(target)
		"pickup":
			_interact_pickup(target)
		"ashou_hide":
			_interact_ashou_hide(target)
		"shrine":
			_interact_shrine()
		"wine":
			_interact_wine()
		"stump":
			_interact_stump()
		"well":
			_interact_old_well()
		"dry_well":
			_interact_dry_well()
		"stele":
			_interact_stele()
		"brew":
			_interact_brew()
		"minigame":
			_interact_minigame(target)
		"encounter":
			_interact_encounter(target)
		"dummy":
			_interact_dummy()
		"role_claim":
			_interact_role()
		"action":
			_interact_action(target)
		"taboo":
			_interact_taboo()
		"mechanic":
			_interact_mechanic()
		"press_line":
			_interact_press_line()
		"seal":
			_interact_seal()
		"name_register":
			_interact_name_register()
		"boss_seal":
			_interact_boss_seal(target)
		"boss_seal_sealed":
			pass
		"xin_door":
			_interact_xin_door()
		_:
			return false
	return true


func get_current_hint() -> String:
	return _hint


# ——————————————————————————————— 数据加载 ———————————————————————————————

func _load_area_config() -> void:
	var row: Dictionary = {}
	if has_node("/root/DataTables"):
		row = DataTables.get_row("areas", area_id, "area_id")
		if row.is_empty():
			row = DataTables.get_row("areas", area_id)
	if row.is_empty():
		push_warning("[WorldArea] 未找到区域数据 %s，使用默认配置" % area_id)
	else:
		world_width = maxf(640.0, DataTables.to_number(row.get("map_width", DEFAULT_WIDTH), DEFAULT_WIDTH))
		world_height = maxf(480.0, DataTables.to_number(row.get("map_height", DEFAULT_HEIGHT), DEFAULT_HEIGHT))
		_bg_color = _parse_color(row.get("color_bg", ""), Color.from_string(DEFAULT_COLOR_BG, Color(0.067, 0.09, 0.102)))
		_ground_color = _parse_color(row.get("color_ground", ""), Color.from_string(DEFAULT_COLOR_GROUND, Color(0.169, 0.227, 0.239)))
		_accent_color = _parse_color(row.get("color_accent", ""), Color.from_string(DEFAULT_COLOR_ACCENT, Color(0.604, 0.478, 0.247)))
		_spawn_point = Vector2(
			DataTables.to_number(row.get("spawn_x", DEFAULT_SPAWN.x), DEFAULT_SPAWN.x),
			DataTables.to_number(row.get("spawn_y", DEFAULT_SPAWN.y), DEFAULT_SPAWN.y)
		)
		_resolve_wine_id(str(row.get("signature_wine", "")))
	_spawn_point = _clamp_point(_spawn_point, 80.0)
	_shrine_pos = _clamp_point(SHRINE_DEFAULT, 90.0)
	_pool_center = _clamp_point(POOL_CENTER_DEFAULT, 230.0)
	_wine_pos = _clamp_point(WINE_POINT_DEFAULT, 70.0)
	_well_pos = _clamp_point(WELL_DEFAULT, 70.0)
	_old_well_pos = _clamp_point(OLD_WELL_DEFAULT, 70.0)
	_tree_pos = _clamp_point(TREE_DEFAULT, 90.0)
	_hall_pos = _clamp_point(HALL_DEFAULT, 220.0)
	_brew_pos = _clamp_point(BREW_STATION_DEFAULT, 70.0)
	_fishing_pos = _clamp_point(FISHING_SPOT_DEFAULT, 70.0)
	_farming_pos = _clamp_point(FARMING_SPOT_DEFAULT, 70.0)
	_dice_pos = _clamp_point(DICE_SPOT_DEFAULT, 70.0)


## 把当前区域平台表注入玩家；玩家尚未合入 set_platforms 时跳过（has_method 守卫）。
func _inject_platforms_to_player() -> void:
	if _player != null and _player.has_method("set_platforms"):
		_player.call("set_platforms", _platforms)


## 加载当前区域 world 场景平台表，并同步到平台白盒画布；开关关闭时清空。
func _load_platforms() -> void:
	_platforms = HeightRules.load_area_platforms(area_id, "world") if height_system_enabled else []
	if _platform_canvas != null and is_instance_valid(_platform_canvas):
		_platform_canvas.call("set_platforms", _platforms)
	_sync_platform_debug()


## 平台白盒色块与调试交互点共用同一开关：debug_interactables 关闭时一律不画、不注册。
func _sync_platform_debug() -> void:
	if _platform_canvas != null and is_instance_valid(_platform_canvas):
		_platform_canvas.call("set_debug_draw", debug_interactables)


func _resolve_wine_id(signature_wine: String) -> void:
	_wine_id = ""
	if not has_node("/root/DataTables"):
		return
	var rows: Array = DataTables.get_table("wines")
	if rows.is_empty():
		return
	var sig_row: Dictionary = {}
	for row in rows:
		if signature_wine != "" and str(row.get("name", "")) == signature_wine and sig_row.is_empty():
			sig_row = row
	if not sig_row.is_empty():
		_wine_id = str(sig_row.get("id", ""))
	else:
		# 区域表未给招牌酒时，默认取酒表首条（酿酒闭环玩法待 M3c 补）
		_wine_id = str(rows[0].get("id", ""))


func _load_npcs() -> void:
	_npcs.clear()
	var rows: Array = []
	if has_node("/root/DataTables"):
		rows = DataTables.get_table("npcs")
	var matched: Array = []
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		if str(row.get("area_id", "")).strip_edges() == area_id:
			matched.append(row)
	var defaults: Array = _default_npcs() if area_id == "area_01" else []
	if matched.is_empty():
		push_warning("[WorldArea] npcs 表缺少 %s 的 NPC，使用默认配置" % area_id)
		matched = defaults
	for i in range(matched.size()):
		var row: Dictionary = matched[i]
		var fallback_pos: Vector2 = Vector2(760.0 + 200.0 * float(i), 1000.0)
		if i < defaults.size():
			var def_row: Dictionary = defaults[i]
			fallback_pos = Vector2(DataTables.to_number(def_row.get("x", 760), 760.0), DataTables.to_number(def_row.get("y", 1000), 1000.0))
		var pos: Vector2 = _row_pos(row, fallback_pos, 50.0)
		var npc_id: String = str(row.get("npc_id", "npc_%d" % (i + 1)))
		var npc_name: String = str(row.get("name", "村民"))
		if npc_name.strip_edges() == "":
			npc_name = "村民"
		var dialogue_id: String = str(row.get("dialogue_id", "")).strip_edges()
		var resolved: Dictionary = _resolve_dialogue(dialogue_id, npc_name, npc_id, npc_name)
		_npcs.append({
			"npc_id": npc_id,
			"name": npc_name,
			"role": str(row.get("role", "")),
			"pos": pos,
			"dialogue_id": dialogue_id,
			"quest_id": str(row.get("quest_id", "")).strip_edges(),
			"speaker": str(resolved.get("speaker", npc_name)),
			"lines": resolved.get("lines", []),
		})


func _load_notes() -> void:
	_notes.clear()
	_read_notes.clear()
	_restore_read_notes()
	var rows: Array = []
	if has_node("/root/DataTables"):
		rows = DataTables.get_table("notes")
	var matched: Array = []
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		if str(row.get("area_id", "")).strip_edges() == area_id:
			matched.append(row)
	var defaults: Array = _default_notes() if area_id == "area_01" else []
	if matched.is_empty():
		push_warning("[WorldArea] notes 表缺少 %s 的纸条，使用默认配置" % area_id)
		matched = defaults
	for i in range(matched.size()):
		var row: Dictionary = matched[i]
		var fallback_pos: Vector2 = Vector2(700.0 + 240.0 * float(i), 1000.0)
		if i < defaults.size():
			var def_row: Dictionary = defaults[i]
			fallback_pos = Vector2(DataTables.to_number(def_row.get("x", 700), 700.0), DataTables.to_number(def_row.get("y", 1000), 1000.0))
		var pos: Vector2 = _row_pos(row, fallback_pos, 50.0)
		var rule_id: String = str(row.get("rule_id", "")).strip_edges()
		var title: String = str(row.get("title", "")).strip_edges()
		var text: String = str(row.get("text", "")).strip_edges()
		var desc: String = str(row.get("description", "")).strip_edges()
		if rule_id != "" and has_node("/root/RuleManager"):
			var rule_row: Dictionary = RuleManager.get_rule(rule_id)
			if not rule_row.is_empty() and str(rule_row.get("text", "")).strip_edges() != "":
				# 纸条与 rules.csv 同一条规则：有表时以 rules.csv 原文为准，避免两处不一致
				text = str(rule_row.get("text", "")).strip_edges()
		if title == "":
			title = "告示"
		if text == "":
			text = "（字迹已模糊，辨认不清。）"
		_notes.append({
			"note_id": str(row.get("note_id", "note_%d" % (i + 1))),
			"rule_id": rule_id,
			"title": title,
			"text": text,
			"description": desc,
			"pos": pos,
		})


func _load_encounters() -> void:
	_encounters.clear()
	for i in range(ENCOUNTER_SPOTS.size()):
		var spot: Vector2 = _clamp_point(ENCOUNTER_SPOTS[i], 110.0)
		_encounters.append({
			"id": "enc_%02d" % (i + 1),
			"pos": spot,
			"enemies": ENCOUNTER_ENEMIES.duplicate(),
			"defeated": false,
			"ready_at": 0.0,
		})


## 隐藏物（M3-3）：先读 DataTables 的 hidden_objects 表，缺省回落本地区域默认。
## reveal_level：1=大醉可见部分，2=醉生可见全部；可见口径见 GameState.is_hidden_visible。
func _load_hidden() -> void:
	_hidden.clear()
	var rows: Array = []
	if has_node("/root/DataTables") and DataTables.has_table("hidden_objects"):
		rows = DataTables.get_table("hidden_objects")
	var matched: Array = []
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		if str(row.get("area_id", "")).strip_edges() == area_id:
			matched.append(row)
	if matched.is_empty():
		matched = _default_hidden()
	for i in range(matched.size()):
		var row: Dictionary = matched[i]
		var fallback: Vector2 = Vector2(600.0 + 260.0 * float(i), 1000.0)
		var pos: Vector2 = _row_pos(row, fallback, 60.0)
		var reveal: int = DataTables.to_int(row.get("reveal_level", 1), 1)
		reveal = clampi(reveal, 1, 2)
		_hidden.append({
			"hidden_id": str(row.get("hidden_id", "hidden_%d" % (i + 1))),
			"name": str(row.get("name", "隐藏之物")),
			"kind": str(row.get("kind", "offering")),
			"reveal_level": reveal,
			"pos": pos,
		})


func _default_hidden() -> Array:
	if area_id != "area_01":
		return []
	return [
		{"hidden_id": "hidden_offering_01", "area_id": area_id, "name": "旧供果", "kind": "offering", "reveal_level": 1, "x": "420", "y": "900"},
		{"hidden_id": "hidden_offering_02", "area_id": area_id, "name": "墙根酒渍", "kind": "wine_point", "reveal_level": 1, "x": "1760", "y": "1180"},
		{"hidden_id": "hidden_wine_01", "area_id": area_id, "name": "井边藏酒", "kind": "wine_point", "reveal_level": 2, "x": "1080", "y": "560"},
	]


## 外部读取：全部隐藏物（含不可见）。
func get_hidden_objects() -> Array:
	return _hidden.duplicate(true)


## 当前醉意档可见的隐藏物（大醉=部分，醉生=全部）。
func get_visible_hidden() -> Array:
	var out: Array = []
	for h in _hidden:
		if GameState.is_hidden_visible(h):
			out.append(h)
	return out


## 隐藏物可见判定（测试口径）：obj.reveal_level <= 当前档位可见等级。
func is_hidden_visible(obj: Dictionary, tier_id: String = "") -> bool:
	return GameState.is_hidden_visible(obj, tier_id)


func _default_npcs() -> Array:
	if area_id != "area_01":
		return []
	return [
		{
			"npc_id": "npc_chen", "name": "陈老栓", "role": "老村长",
			"x": "920", "y": "1130", "area_id": area_id, "dialogue_id": "", "quest_id": "q1_main",
			"description": "老村长，托你找走丢的孙子。",
		},
		{
			"npc_id": "npc_shou", "name": "阿寿", "role": "诡异小孩",
			"x": "1220", "y": "980", "area_id": area_id, "dialogue_id": "", "quest_id": "",
			"description": "爱玩捉迷藏的孩子，总往枯井边跑。",
		},
		{
			"npc_id": "npc_bai", "name": "白五", "role": "外来人",
			"x": "1580", "y": "1180", "area_id": area_id, "dialogue_id": "", "quest_id": "",
			"description": "在找一坛没被酒糟腌过的酒。",
		},
		{
			"npc_id": "npc_qingyang", "name": "青阳子", "role": "游方道人",
			"x": "760", "y": "760", "area_id": area_id, "dialogue_id": "", "quest_id": "",
			"description": "认得墙上纸条的云游道人。",
		},
		{
			"npc_id": "npc_zhou", "name": "老周", "role": "货郎",
			"x": "1440", "y": "860", "area_id": area_id, "dialogue_id": "", "quest_id": "",
			"description": "担子空了一半的货郎。",
		},
	]


func _default_notes() -> Array:
	if area_id != "area_01":
		return []
	return [
		{
			"note_id": "note_village_gate", "area_id": area_id, "x": "540", "y": "1280",
			"rule_id": "R1-01", "title": "村口告示", "text": "白天别信活人，晚上别信假人。",
			"description": "褪色的黄纸贴在老槐树旁，落款已被雨冲掉。",
		},
		{
			"note_id": "note_hall_door", "area_id": area_id, "x": "1350", "y": "500",
			"rule_id": "R1-02", "title": "祠堂门板", "text": "天黑别出门，听到有人叫你名字也别应。",
			"description": "门板内侧用炭条写着，字迹歪斜。",
		},
		{
			"note_id": "note_pool_sign", "area_id": area_id, "x": "1690", "y": "900",
			"rule_id": "R1-03", "title": "酒糟池木牌", "text": "别喝别吃村里的东西。",
			"description": "木牌插在池边烂泥里，背面全是抓痕。",
		},
		{
			"note_id": "note_field_stone", "area_id": area_id, "x": "900", "y": "1500",
			"rule_id": "R1-04", "title": "田埂石碑", "text": "一进村看到第二个月亮，就往上跑。",
			"description": "半截石碑埋在田埂里，字口还很新。",
		},
	]


func _resolve_dialogue(dialogue_id: String, fallback_speaker: String, npc_id: String, npc_name: String) -> Dictionary:
	var lines: Array = []
	var speaker: String = fallback_speaker
	if dialogue_id != "" and has_node("/root/DataTables"):
		var visited: Dictionary = {}
		var current_id: String = dialogue_id
		while current_id != "" and not visited.has(current_id) and visited.size() < 4:
			visited[current_id] = true
			var row: Dictionary = DataTables.get_row("dialogues", current_id, "dialogue_id")
			if row.is_empty():
				break
			var row_speaker: String = str(row.get("speaker", "")).strip_edges()
			if row_speaker != "" and lines.is_empty():
				speaker = row_speaker
			var raw: String = str(row.get("lines", ""))
			for part in raw.split("|", false):
				var text: String = str(part).strip_edges()
				if text != "":
					lines.append(text)
			current_id = str(row.get("next_id", "")).strip_edges()
	if lines.is_empty():
		lines = _fallback_lines_for(npc_id, npc_name)
	if speaker.strip_edges() == "":
		speaker = "村民"
	return {"speaker": speaker, "lines": lines}


## CH1-10：按任务状态解析 NPC 台词（表 npc_state_lines）。
## 状态优先级：is_completed → completed；is_active → active，先精确 step 行，再回落 step=-1 通配行；否则 unstarted。
## 无任务 / 无 QuestManager / 缺表 / 缺行 / 台词为空时回落原 npc.speaker/lines。
func _resolve_npc_lines(npc: Dictionary) -> Dictionary:
	var fallback_speaker: String = str(npc.get("speaker", npc.get("name", "村民")))
	if fallback_speaker.strip_edges() == "":
		fallback_speaker = str(npc.get("name", "村民"))
	var fallback_lines: Array = (npc.get("lines", []) as Array).duplicate()
	var quest_id: String = str(npc.get("quest_id", "")).strip_edges()
	if quest_id == "" or not has_node("/root/DataTables"):
		return {"speaker": fallback_speaker, "lines": fallback_lines}
	var qm := get_node_or_null("/root/QuestManager")
	if qm == null:
		return {"speaker": fallback_speaker, "lines": fallback_lines}
	var rows: Array = DataTables.get_table("npc_state_lines")
	if rows.is_empty():
		return {"speaker": fallback_speaker, "lines": fallback_lines}
	var state: String = "unstarted"
	if bool(qm.is_completed(quest_id)):
		state = "completed"
	elif bool(qm.is_active(quest_id)):
		state = "active"
	var step: int = int(qm.get_step(quest_id))
	var npc_id: String = str(npc.get("npc_id", "")).strip_edges()
	var wildcard_row: Dictionary = {}
	for row in rows:
		if str(row.get("npc_id", "")).strip_edges() != npc_id:
			continue
		if str(row.get("quest_id", "")).strip_edges() != quest_id:
			continue
		if str(row.get("state", "")).strip_edges() != state:
			continue
		var row_step: int = int(row.get("step", -1))
		if state == "active" and row_step == step:
			return _parse_state_row(row, fallback_speaker, fallback_lines)
		if row_step == -1 and wildcard_row.is_empty():
			wildcard_row = row
	if not wildcard_row.is_empty():
		return _parse_state_row(wildcard_row, fallback_speaker, fallback_lines)
	return {"speaker": fallback_speaker, "lines": fallback_lines}


## 解析状态台词行；speaker 缺省回落原名，lines 按 | 拆分并 strip 丢弃空段，空行回落原台词。
func _parse_state_row(row: Dictionary, fallback_speaker: String, fallback_lines: Array) -> Dictionary:
	var speaker: String = str(row.get("speaker", "")).strip_edges()
	if speaker == "":
		speaker = fallback_speaker
	var lines: Array = []
	for part in str(row.get("lines", "")).split("|", false):
		var text: String = str(part).strip_edges()
		if text != "":
			lines.append(text)
	if lines.is_empty():
		lines = fallback_lines
	return {"speaker": speaker, "lines": lines}


func _fallback_lines_for(npc_id: String, npc_name: String) -> Array:
	var by_name: Dictionary = {
		"陈老栓": [
			"外乡人？你来得正好……我孙子昨晚跑出去，到现在没回来。",
			"村里人都不记得昨天吃了什么。你帮我找找，天黑前回来。",
		],
		"阿寿": [
			"嘘……我们在捉迷藏。",
			"你数到十再来找我。第三回，我在枯井那边等你。",
		],
		"白五": [
			"我在找一坛没被酒糟腌过的酒。",
			"你要是去酒糟池，帮我闻闻——那里的酒，都不对劲。",
		],
		"青阳子": [
			"村口那张告示，你读了么？字是死规矩，人却未必照做。",
			"白天别信活人，晚上别信假人。记住这句话，比符管用。",
		],
		"老周": [
			"货郎担子空了，酒也没剩几坛。",
			"你要是得了浮生钱，记得来照顾生意。",
		],
	}
	if by_name.has(npc_name):
		return (by_name[npc_name] as Array).duplicate()
	var by_id: Dictionary = {
		"npc_chen": "陈老栓", "npc_shou": "阿寿", "npc_bai": "白五",
		"npc_qingyang": "青阳子", "npc_zhou": "老周",
	}
	if by_id.has(npc_id) and by_name.has(str(by_id[npc_id])):
		return (by_name[str(by_id[npc_id])] as Array).duplicate()
	return ["……（%s 看了你一眼，没有说话。）" % npc_name]


func _row_pos(row: Dictionary, fallback: Vector2, margin: float) -> Vector2:
	var x_raw: String = str(row.get("x", "")).strip_edges()
	var y_raw: String = str(row.get("y", "")).strip_edges()
	var x: float = fallback.x
	var y: float = fallback.y
	if x_raw != "":
		x = DataTables.to_number(x_raw, fallback.x)
	if y_raw != "":
		y = DataTables.to_number(y_raw, fallback.y)
	return _clamp_point(Vector2(x, y), margin)


func _parse_color(value: Variant, fallback: Color) -> Color:
	var text: String = str(value).strip_edges()
	if text == "":
		return fallback
	return Color.from_string(text, fallback)


func _clamp_point(point: Vector2, margin: float) -> Vector2:
	return Vector2(
		clampf(point.x, margin, maxf(margin, world_width - margin)),
		clampf(point.y, margin, maxf(margin, world_height - margin))
	)


# ——————————————————————————————— 场景搭建 ———————————————————————————————

func _ensure_input_actions() -> void:
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact")
	if InputMap.action_get_events("interact").is_empty():
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_F
		InputMap.action_add_event("interact", ev)


func _build_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261220
	# 地面斑驳（程序化回退层用色，同时保留兼容字段）
	_patches.clear()
	for i in range(130):
		var px: float = rng.randf_range(60.0, world_width - 60.0)
		var py: float = rng.randf_range(60.0, world_height - 60.0)
		var size := Vector2(rng.randf_range(26.0, 120.0), rng.randf_range(16.0, 70.0))
		var roll: float = rng.randf()
		var col: Color
		if roll < 0.45:
			col = _ground_color.darkened(rng.randf_range(0.08, 0.28))
			col.a = 0.55
		elif roll < 0.8:
			col = _ground_color.lightened(rng.randf_range(0.04, 0.14))
			col.a = 0.5
		else:
			col = _accent_color.darkened(0.35)
			col.a = 0.16
		_patches.append({"pos": Vector2(px, py), "size": size, "color": col})
	# 酒糟池涟漪 / 气泡（动态层）
	_ripples.clear()
	for i in range(7):
		_ripples.append({
			"pos": Vector2(
				_pool_center.x + rng.randf_range(-_pool_radii.x * 0.55, _pool_radii.x * 0.55),
				_pool_center.y + rng.randf_range(-_pool_radii.y * 0.5, _pool_radii.y * 0.5)
			),
			"phase": rng.randf(),
		})
	_bubbles.clear()
	for i in range(12):
		_bubbles.append({
			"x": _pool_center.x + rng.randf_range(-_pool_radii.x * 0.72, _pool_radii.x * 0.72),
			"y": _pool_center.y + rng.randf_range(-_pool_radii.y * 0.35, _pool_radii.y * 0.55),
			"speed": rng.randf_range(0.18, 0.42),
			"phase": rng.randf(),
			"radius": rng.randf_range(3.0, 7.0),
		})
	# 田埂（几块晒谷/荒田）
	_fields.clear()
	_fields.append(Rect2(110.0, 1370.0, 640.0, 360.0))
	_fields.append(Rect2(1930.0, 1180.0, 610.0, 520.0))
	_fields.append(Rect2(2080.0, 70.0, 440.0, 260.0))
	_fields.append(Rect2(60.0, 300.0, 380.0, 300.0))
	# 土路
	_roads.clear()
	_roads.append([
		Vector2(-40.0, 1210.0), Vector2(300.0, 1180.0), Vector2(700.0, 1100.0), Vector2(940.0, 1130.0),
		Vector2(1250.0, 1080.0), Vector2(1580.0, 1010.0), Vector2(1800.0, 880.0), Vector2(1800.0, 780.0),
	])
	_roads.append([Vector2(1250.0, 1080.0), Vector2(1330.0, 820.0), Vector2(1350.0, 560.0), Vector2(1350.0, 500.0)])
	_roads.append([Vector2(940.0, 1130.0), Vector2(920.0, 1380.0), Vector2(900.0, 1500.0)])
	_roads.append([Vector2(1330.0, 820.0), Vector2(1560.0, 640.0)])
	_roads.append([Vector2(250.0, 1240.0), Vector2(420.0, 1460.0)])
	# 旧屋（脚点）
	_houses.clear()
	_houses.append({"pos": Vector2(540.0, 700.0), "w": 200.0, "h": 112.0, "warm": true})
	_houses.append({"pos": Vector2(1020.0, 1330.0), "w": 184.0, "h": 102.0, "warm": false})
	_houses.append({"pos": Vector2(1560.0, 520.0), "w": 210.0, "h": 116.0, "warm": true})
	_houses.append({"pos": Vector2(2300.0, 560.0), "w": 190.0, "h": 106.0, "warm": false})
	_build_scatter(rng)
	_build_props()
	_build_lights()


## 静态点缀：草丛/碎石/落叶/裂纹（避开交互点 60px 以上）。
func _build_scatter(rng: RandomNumberGenerator) -> void:
	# 交互点列表，用于避让
	var avoid: Array = []
	for n in _npcs:
		avoid.append(n["pos"])
	for n2 in _notes:
		avoid.append(n2["pos"])
	for e in _encounters:
		avoid.append(e["pos"])
	avoid.append(_shrine_pos)
	avoid.append(_wine_pos)
	avoid.append(_well_pos)
	avoid.append(_tree_pos)
	avoid.append(_hall_pos)
	avoid.append(_spawn_point)
	avoid.append(_pool_center)
	var houses_pos: Array = []
	for h in _houses:
		houses_pos.append(h["pos"])
	var ok := func(p: Vector2, margin: float) -> bool:
		for a in avoid:
			if p.distance_to(a) < margin:
				return false
		for a2 in houses_pos:
			if absf(p.x - (a2 as Vector2).x) < 150.0 and p.y > (a2 as Vector2).y - 230.0 and p.y < (a2 as Vector2).y + 26.0:
				return false
		# 远离出生点视线中心
		if p.distance_to(_spawn_point) < 70.0:
			return false
		return true
	# 草丛
	_grass.clear()
	var tries: int = 0
	while _grass.size() < 240 and tries < 2000:
		tries += 1
		var gp := Vector2(rng.randf_range(40.0, world_width - 40.0), rng.randf_range(40.0, world_height - 40.0))
		# 偏好草丛周边：用确定性掩码让分布不均匀
		var pref: float = U.h01(_grass.size() + tries * 13, 3)
		if pref < 0.35 and gp.distance_to(Vector2(260.0, 1240.0)) > 300.0 and gp.distance_to(Vector2(1980.0, 820.0)) > 260.0 and gp.distance_to(Vector2(880.0, 920.0)) > 220.0:
			continue
		if not ok.call(gp, 64.0):
			continue
		# 池水内不长草
		var pe: Vector2 = (gp - _pool_center) / Vector2(_water_radii.x + 46.0, _water_radii.y + 40.0)
		if pe.length() < 1.0:
			continue
		_grass.append({
			"pos": gp, "lean": rng.randf_range(-5.0, 5.0),
			"h": rng.randf_range(7.0, 15.0), "dry": rng.randf() > 0.42, "seed": 5000 + _grass.size(),
		})
	# 碎石
	_pebbles.clear()
	tries = 0
	while _pebbles.size() < 90 and tries < 1200:
		tries += 1
		var pp := Vector2(rng.randf_range(36.0, world_width - 36.0), rng.randf_range(36.0, world_height - 36.0))
		if not ok.call(pp, 48.0):
			continue
		var pe2: Vector2 = (pp - _pool_center) / Vector2(_water_radii.x + 20.0, _water_radii.y + 20.0)
		if pe2.length() < 1.0:
			continue
		_pebbles.append({"pos": pp, "r": rng.randf_range(2.2, 5.2), "seed": 6000 + _pebbles.size()})
	# 落叶
	_leaves.clear()
	for i in range(70):
		var lp := Vector2(rng.randf_range(40.0, world_width - 40.0), rng.randf_range(40.0, world_height - 40.0))
		if lp.distance_to(_tree_pos) > 320.0 and U.h01(i, 31) < 0.6:
			lp = _tree_pos + Vector2(rng.randf_range(-210.0, 210.0), rng.randf_range(-40.0, 110.0))
		_leaves.append({"pos": lp, "size": rng.randf_range(3.2, 5.6), "ang": rng.randf_range(0.0, TAU), "tone": int(rng.randf() * 3.0) % 3})
	# 裂纹（石板/土面上的细裂）
	_cracks.clear()
	for i in range(26):
		var cp := Vector2(rng.randf_range(80.0, world_width - 80.0), rng.randf_range(80.0, world_height - 80.0))
		if not ok.call(cp, 50.0):
			continue
		var pts := PackedVector2Array([cp])
		var cur := cp
		for k in range(4):
			cur += Vector2(rng.randf_range(6.0, 18.0), rng.randf_range(-5.0, 5.0))
			pts.append(cur)
		_cracks.append({"pts": pts, "w": rng.randf_range(1.0, 1.8)})


## 静态小物件：酒坛堆、竹篮、树桩、界石、石碑、柴垛、石磨、水缸、晾衣绳、草垛、篱笆。
func _build_props() -> void:
	_props_static.clear()
	# 酒糟池边酒坛与竹篮
	_props_static.append({"kind": "jar", "pos": _pool_center + Vector2(-_water_radii.x - 52.0, _water_radii.y + 28.0), "s": 1.0, "seed": 1})
	_props_static.append({"kind": "jar", "pos": _pool_center + Vector2(-_water_radii.x - 40.0, _water_radii.y + 34.0), "s": 0.86, "seed": 2})
	_props_static.append({"kind": "jar", "pos": _wine_pos + Vector2(52.0, -12.0), "s": 0.9, "seed": 3})
	_props_static.append({"kind": "basket", "pos": _wine_pos + Vector2(-30.0, 6.0), "s": 0.8, "seed": 4})
	_props_static.append({"kind": "basket", "pos": _tree_pos + Vector2(72.0, 18.0), "s": 0.9, "seed": 5})
	# 祠堂前大香炉旁石灯已由绘制层处理；广场边水缸/磨盘
	_props_static.append({"kind": "vat", "pos": Vector2(1548.0, 500.0), "s": 1.0, "seed": 6})
	_props_static.append({"kind": "grindstone", "pos": Vector2(1136.0, 520.0), "s": 1.0, "seed": 7})
	# 旧屋周边：柴垛、树桩、竹篮
	_props_static.append({"kind": "firewood", "pos": Vector2(452.0, 590.0), "s": 1.0, "seed": 8})
	_props_static.append({"kind": "stump", "pos": Vector2(1108.0, 1252.0), "s": 0.9, "seed": 9})
	_props_static.append({"kind": "firewood", "pos": Vector2(1672.0, 600.0), "s": 1.0, "seed": 10})
	_props_static.append({"kind": "jar", "pos": Vector2(612.0, 712.0), "s": 0.85, "seed": 11})
	_props_static.append({"kind": "stump", "pos": Vector2(2408.0, 650.0), "s": 1.0, "seed": 12})
	_props_static.append({"kind": "basket", "pos": Vector2(988.0, 1392.0), "s": 0.86, "seed": 13})
	# 草丛里的石头与树桩
	_props_static.append({"kind": "stone", "pos": Vector2(190.0, 1340.0), "s": 1.0, "seed": 14})
	_props_static.append({"kind": "stone", "pos": Vector2(2380.0, 1060.0), "s": 1.1, "seed": 15})
	_props_static.append({"kind": "stone", "pos": Vector2(330.0, 560.0), "s": 1.0, "seed": 16})
	_props_static.append({"kind": "stump", "pos": Vector2(340.0, 1020.0), "s": 0.9, "seed": 17})
	# 田埂石碑、篱笆
	_props_static.append({"kind": "stele", "pos": Vector2(896.0, 1524.0), "s": 1.0, "seed": 18})
	_props_static.append({"kind": "fence", "pos": Vector2(430.0, 1384.0), "s": 1.0, "seed": 19})
	_props_static.append({"kind": "fence", "pos": Vector2(1958.0, 1466.0), "s": 1.0, "seed": 20})
	_props_static.append({"kind": "fence", "pos": Vector2(2320.0, 1064.0), "s": 1.0, "seed": 21})
	# 草垛（田边）
	_props_static.append({"kind": "haystack", "pos": Vector2(2140.0, 1420.0), "s": 1.0, "seed": 22})
	_props_static.append({"kind": "haystack", "pos": Vector2(540.0, 1468.0), "s": 0.86, "seed": 23})
	# 晾衣绳（村口老槐树旁居民空院）
	_props_static.append({"kind": "clothesline", "pos": Vector2(330.0, 1180.0), "s": 1.0, "seed": 24})
	# 土地庙前水缸与石灯
	_props_static.append({"kind": "vat", "pos": Vector2(790.0, 928.0), "s": 0.86, "seed": 25})
	_props_static.append({"kind": "stone", "pos": Vector2(600.0, 1024.0), "s": 0.9, "seed": 26})
	# M3c 酿酒台：灶釜 + 酒坛 + 晾架（程序化绘制见 world_scene_painter）
	_props_static.append({"kind": "brew_station", "pos": _brew_pos, "s": 1.0, "seed": 27})
	# FB-008：老槐树旁树桩（与 stump 交互物同位）
	_props_static.append({"kind": "stump", "pos": _tree_stump_pos(), "s": 0.95, "seed": 28})
	# 祠堂三件事可视物：供桌 / 长明灯 / 红纸人（与 action 交互点同位）
	_props_static.append({"kind": "altar_table", "pos": SHRINE_ACTION_POS[0], "s": 1.0, "seed": 37})
	_props_static.append({"kind": "oil_lamp", "pos": SHRINE_ACTION_POS[1], "s": 1.0, "seed": 38})
	_props_static.append({"kind": "paper_figure", "pos": SHRINE_ACTION_POS[2], "s": 1.0, "seed": 39})
	# 酒糟池封坛台可视地标（独立于主祟 Boss 封印节点）
	_props_static.append({"kind": "seal_altar", "pos": Vector2(1820.0, 870.0), "s": 1.0, "seed": 40})
	# FB-011：空旷田边补装饰（酒坛 / 竹篮 / 水缸 / 柴垛 / 石头 / 草垛），避让道路与已有交互点
	# 西南田
	_props_static.append({"kind": "jar", "pos": Vector2(250.0, 1440.0), "s": 0.86, "seed": 29})
	_props_static.append({"kind": "firewood", "pos": Vector2(620.0, 1410.0), "s": 0.92, "seed": 30})
	_props_static.append({"kind": "stone", "pos": Vector2(250.0, 1520.0), "s": 0.9, "seed": 31})
	_props_static.append({"kind": "basket", "pos": Vector2(300.0, 1560.0), "s": 0.82, "seed": 32})
	# 东南田
	_props_static.append({"kind": "vat", "pos": Vector2(2030.0, 1270.0), "s": 0.86, "seed": 33})
	_props_static.append({"kind": "jar", "pos": Vector2(2210.0, 1210.0), "s": 0.84, "seed": 34})
	_props_static.append({"kind": "basket", "pos": Vector2(2120.0, 1380.0), "s": 0.82, "seed": 35})
	_props_static.append({"kind": "firewood", "pos": Vector2(2400.0, 1400.0), "s": 0.9, "seed": 36})
	# 东北田
	_props_static.append({"kind": "stone", "pos": Vector2(2170.0, 170.0), "s": 0.95, "seed": 37})
	_props_static.append({"kind": "haystack", "pos": Vector2(2360.0, 200.0), "s": 0.86, "seed": 38})
	_props_static.append({"kind": "jar", "pos": Vector2(2250.0, 130.0), "s": 0.8, "seed": 39})
	# 西北田
	_props_static.append({"kind": "jar", "pos": Vector2(240.0, 430.0), "s": 0.84, "seed": 40})
	_props_static.append({"kind": "basket", "pos": Vector2(310.0, 500.0), "s": 0.8, "seed": 41})
	_props_static.append({"kind": "vat", "pos": Vector2(160.0, 500.0), "s": 0.82, "seed": 42})
	# 村中空地
	_props_static.append({"kind": "stone", "pos": Vector2(1000.0, 760.0), "s": 0.88, "seed": 43})
	_props_static.append({"kind": "basket", "pos": Vector2(960.0, 820.0), "s": 0.8, "seed": 44})
	_props_static.append({"kind": "firewood", "pos": Vector2(1160.0, 680.0), "s": 0.9, "seed": 45})


## 动态光源/氛围数据：灯柱、祈愿红布条、萤光点、斜射光柱。
func _build_lights() -> void:
	_lamp_posts.clear()
	_lamp_posts.append({"pos": _spawn_point + Vector2(86.0, -44.0), "phase": 0.4})
	_lamp_posts.append({"pos": Vector2(1180.0, 1036.0), "phase": 1.6})
	_lamp_posts.append({"pos": Vector2(1504.0, 1010.0), "phase": 2.7})
	_lamp_posts.append({"pos": Vector2(1708.0, 864.0), "phase": 3.5})
	_lamp_posts.append({"pos": Vector2(1010.0, 1230.0), "phase": 4.4})
	_lamp_posts.append({"pos": Vector2(1420.0, 580.0), "phase": 5.1})
	_ribbons.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7719
	for i in range(9):
		var off := Vector2(rng.randf_range(-120.0, 120.0), rng.randf_range(-226.0, -150.0))
		_ribbons.append({"pos": _tree_pos + off, "len": rng.randf_range(22.0, 38.0), "phase": rng.randf_range(0.0, TAU)})
	_glow_spots.clear()
	var anchors: Array = [
		_tree_pos + Vector2(-70.0, -30.0), _tree_pos + Vector2(60.0, -10.0), _tree_pos + Vector2(0.0, -90.0),
		_pool_center + Vector2(-120.0, -60.0), _pool_center + Vector2(100.0, -40.0), _pool_center + Vector2(40.0, 120.0),
		_shrine_pos + Vector2(-40.0, -70.0), _shrine_pos + Vector2(46.0, -60.0),
		_well_pos + Vector2(-30.0, -76.0), Vector2(880.0, 1520.0), Vector2(2250.0, 1330.0), Vector2(380.0, 760.0),
		Vector2(1800.0, 760.0), Vector2(1350.0, 500.0), Vector2(1500.0, 760.0), Vector2(640.0, 1320.0),
	]
	for i in range(anchors.size()):
		_glow_spots.append({
			"pos": anchors[i], "phase": rng.randf_range(0.0, TAU), "r": rng.randf_range(7.0, 12.0),
			"speed": rng.randf_range(0.8, 1.8), "drift": rng.randf_range(7.0, 16.0),
		})
	_sun_shafts.clear()
	_sun_shafts.append({"pos": Vector2(300.0, 690.0), "len": 210.0, "w": 22.0, "alpha": 0.075, "phase": 0.3})
	_sun_shafts.append({"pos": Vector2(120.0, 760.0), "len": 170.0, "w": 15.0, "alpha": 0.06, "phase": 1.5})
	_sun_shafts.append({"pos": Vector2(520.0, 640.0), "len": 190.0, "w": 18.0, "alpha": 0.065, "phase": 2.6})
	_sun_shafts.append({"pos": Vector2(1340.0, 340.0), "len": 200.0, "w": 20.0, "alpha": 0.06, "phase": 3.4})
	_sun_shafts.append({"pos": Vector2(170.0, 1180.0), "len": 200.0, "w": 20.0, "alpha": 0.06, "phase": 4.2})
	_sun_shafts.append({"pos": Vector2(1100.0, 700.0), "len": 170.0, "w": 16.0, "alpha": 0.05, "phase": 5.3})
	# 薄雾带：固定在世界各处，只做缓慢漂移，不再以玩家坐标为锚点（FB-003）
	_mist_bands.clear()
	var mist_anchors: Array = [
		[Vector2(620.0, 560.0), 420.0, 38.0, 0.050],
		[Vector2(1500.0, 760.0), 460.0, 44.0, 0.046],
		[Vector2(900.0, 1240.0), 400.0, 38.0, 0.050],
		[Vector2(2050.0, 1180.0), 380.0, 36.0, 0.044],
	]
	for i in range(mist_anchors.size()):
		var mb: Array = mist_anchors[i]
		_mist_bands.append({
			"pos": mb[0], "phase": rng.randf_range(0.0, TAU), "drift": rng.randf_range(18.0, 30.0),
			"rx": float(mb[1]), "ry": float(mb[2]), "alpha": float(mb[3]),
		})
	_water_radii = _pool_radii


## 加载 art 代理生成的贴图（缺失键不写入 → 对应绘制走程序化精细回退）。
func _load_textures() -> void:
	_textures.clear()
	for key in TEX_PATHS.keys():
		var path: String = str(TEX_PATHS[key])
		var res: Resource = null
		if ResourceLoader.exists(path):
			res = load(path)
		elif FileAccess.file_exists(path):
			# 未导入时直接读 PNG（headless 下也可用）
			var img := Image.new()
			if img.load(ProjectSettings.globalize_path(path)) == OK:
				res = ImageTexture.create_from_image(img)
		if res is Texture2D:
			_textures[key] = res


## 系统楷体（不打包字体文件；失败逐级回退）。
func _load_font() -> Font:
	if _font_loaded:
		return _font if _font != null else ThemeDB.fallback_font
	_font_loaded = true
	for path in FONT_CANDIDATES:
		if not FileAccess.file_exists(str(path)):
			continue
		var f := FontFile.new()
		if f.load_dynamic_font(str(path)) == OK:
			_font = f
			return _font
	_font = ThemeDB.fallback_font
	return _font


## 建立四层渲染节点：Static(静态场景，离屏烘焙成单张贴图) / Dynamic(环境动态) / Entities(排序物件+高亮) / Front(前景氛围)。
func _build_layers() -> void:
	_load_textures()
	var static_layer := WorldCanvas.new()
	static_layer.name = "LayerStatic"
	static_layer.world = self
	static_layer.mode = "static"   # 首帧先直接绘制；烘焙完成（约 2 帧）后切为 baked 单纹理
	static_layer.z_index = -2
	add_child(static_layer)
	_layer_static = static_layer

	# 酒糟池水面（ShaderMaterial）：静态池面之上、动态环境层之下；实体/名牌在其上方。
	var pool_water := PoolWaterCanvas.new()
	pool_water.name = "PoolWater"
	pool_water.world = self
	pool_water.position = _pool_center
	pool_water.z_index = -1
	var pool_mat := ShaderMaterial.new()
	pool_mat.shader = POOL_WATER_SHADER
	pool_water.material = pool_mat
	add_child(pool_water)
	_pool_water = pool_water
	_sync_pool_water()

	# 平台白盒画布：静态层之上、实体层之下；平台先于实体绘制，实体仍按地面 y 排序。
	var platform_canvas := PLATFORM_CANVAS.new()
	platform_canvas.name = "PlatformCanvas"
	platform_canvas.z_index = -1
	add_child(platform_canvas)
	_platform_canvas = platform_canvas
	platform_canvas.call("set_platforms", _platforms)
	_sync_platform_debug()

	# 无月天井院子（天坑 / 竹林 / 枯坟坑棺 / 地底庙 / 四角符位）；非该区域隐藏。
	var xin_courtyard := XIN_COURTYARD.new()
	xin_courtyard.name = "XinCourtyard"
	xin_courtyard.z_index = -1
	add_child(xin_courtyard)
	_xin_courtyard = xin_courtyard
	_refresh_xin_courtyard()

	var env_layer := WorldCanvas.new()
	env_layer.name = "LayerDynamic"
	env_layer.world = self
	env_layer.mode = "dynamic"
	env_layer.z_index = -1
	add_child(env_layer)
	_layer_dynamic = env_layer

	var ent_layer := WorldCanvas.new()
	ent_layer.name = "LayerEntities"
	ent_layer.world = self
	ent_layer.mode = "entities"
	ent_layer.z_index = 2
	add_child(ent_layer)
	_layer_entities = ent_layer

	var front_layer := WorldCanvas.new()
	front_layer.name = "LayerFront"
	front_layer.world = self
	front_layer.mode = "front"
	front_layer.z_index = 3
	add_child(front_layer)
	_layer_front = front_layer

	# FB-030：土地庙上香过场遮罩（半透明底 + 居中香案字样），默认隐藏，交互时淡入淡出。
	_shrine_layer = CanvasLayer.new()
	_shrine_layer.name = "ShrineVeil"
	_shrine_layer.layer = 11
	_shrine_layer.visible = false
	add_child(_shrine_layer)
	_shrine_veil = ColorRect.new()
	_shrine_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shrine_veil.color = Color(0.05, 0.06, 0.07, 0.0)
	_shrine_layer.add_child(_shrine_veil)
	var veil_label := Label.new()
	veil_label.text = "香 火 上 供"
	veil_label.add_theme_font_size_override("font_size", 20)
	veil_label.set_anchors_preset(Control.PRESET_CENTER)
	veil_label.position = Vector2(-60.0, -12.0)
	_shrine_layer.add_child(veil_label)

	# FB-016：石碑放大查看遮罩（暗色底 + 居中碑文面板），默认隐藏。
	_stele_layer = CanvasLayer.new()
	_stele_layer.name = "SteleZoom"
	_stele_layer.layer = 12
	_stele_layer.visible = false
	add_child(_stele_layer)
	_stele_backdrop = ColorRect.new()
	_stele_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stele_backdrop.color = Color(0.04, 0.05, 0.06, 0.82)
	_stele_layer.add_child(_stele_backdrop)
	_stele_backdrop.gui_input.connect(_on_stele_backdrop_input)
	_build_stele_panel()

	rebake_static.call_deferred()
	static_layer.queue_redraw()
	env_layer.queue_redraw()
	ent_layer.queue_redraw()
	front_layer.queue_redraw()


## 将静态场景层（地面/建筑/池沿/小物件等）离屏渲染为一张世界尺寸贴图。
## headless 下不渲染（返回 null → 静态层继续走直接绘制路径）。
func _bake_static_texture() -> ImageTexture:
	if DisplayServer.get_name() == "headless":
		return null
	var w: int = int(ceil(world_width))
	var h: int = int(ceil(world_height))
	if w < 8 or h < 8:
		return null
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	vp.gui_disable_input = true
	var canvas := WorldCanvas.new()
	canvas.world = self
	canvas.mode = "static"
	vp.add_child(canvas)
	add_child(vp)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = null
	var vtex: Texture2D = vp.get_texture()
	if vtex != null:
		img = vtex.get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


## 重新烘焙静态层。generation 防止快速连续切区时旧截图覆盖新地图。
func rebake_static() -> void:
	_static_bake_generation += 1
	await _rebake_static_generation(_static_bake_generation)


func _rebake_static_generation(generation: int) -> void:
	var tex: ImageTexture = await _bake_static_texture()
	if generation != _static_bake_generation:
		return
	if _layer_static == null or not is_instance_valid(_layer_static):
		return
	var canvas := _layer_static as WorldCanvas
	if tex != null:
		canvas.baked = tex
		canvas.mode = "baked"
		_static_tex = tex
	else:
		canvas.baked = null
		canvas.mode = "static"
		_static_tex = null
	canvas.queue_redraw()


## 区域/读档数据变化后立即解除旧缓存，先显示新静态绘制，再异步烘焙新地图。
func _refresh_static_layer() -> void:
	if _layer_static == null or not is_instance_valid(_layer_static):
		return
	_static_bake_generation += 1
	var generation := _static_bake_generation
	var canvas := _layer_static as WorldCanvas
	canvas.baked = null
	canvas.mode = "static"
	_static_tex = null
	canvas.queue_redraw()
	_rebake_static_generation.call_deferred(generation)


func _queue_all_redraw(include_static: bool = false) -> void:
	_redraw_seq += 1
	if include_static and _layer_static != null:
		_layer_static.queue_redraw()
	for child in get_children():
		if child is WorldCanvas and child != _layer_static:
			(child as Node2D).queue_redraw()


## 把池心/半径/动画时钟同步到池面 shader；节点位置与椭圆尺寸由池配置决定。
func _sync_pool_water() -> void:
	if _pool_water == null:
		return
	var mat: ShaderMaterial = _pool_water.material as ShaderMaterial
	if mat == null:
		return
	# 节点位置与绘制矩形只在建层时定一次；若池心/半径后续变化，补同步并重绘矩形。
	if _pool_water.position != _pool_center:
		_pool_water.position = _pool_center
	if _pool_water_radii_cache != _water_radii:
		_pool_water_radii_cache = _water_radii
		_pool_water.queue_redraw()
	mat.set_shader_parameter("pool_center", _pool_center)
	mat.set_shader_parameter("water_radii", _water_radii)
	mat.set_shader_parameter("time", _anim_time)


## 测试/外部读取：池面 shader 节点。
func get_pool_water() -> Node2D:
	return _pool_water


## 测试/外部读取：池内踩踏涟漪副本（FB-015）。
func get_foot_ripples() -> Array:
	return _foot_ripples.duplicate(true)


## 点是否落在酒糟池椭圆内。
func _point_in_pool(p: Vector2) -> bool:
	var q: Vector2 = (p - _pool_center) / _water_radii
	return q.length() <= 1.0



## 池内移动才生成脚下涟漪；静止/出池只衰减旧涟漪；数量封顶，过期丢弃（FB-015）。
func _update_foot_ripples(delta: float) -> void:
	for i in range(_foot_ripples.size() - 1, -1, -1):
		var rip: Dictionary = _foot_ripples[i]
		rip["age"] = float(rip["age"]) + delta
		if float(rip["age"]) >= float(rip["life"]):
			_foot_ripples.remove_at(i)
	if _player == null:
		return
	var pos: Vector2 = _player.global_position
	if not _point_in_pool(pos):
		return
	var vel_v: Variant = _player.get("velocity")
	var vel: Vector2 = vel_v if vel_v is Vector2 else Vector2.ZERO
	if vel.length() <= 12.0:
		return
	var last: Dictionary = _foot_ripples[-1] if not _foot_ripples.is_empty() else {}
	if not last.is_empty() and last["pos"].distance_to(pos) < 18.0:
		return
	if _foot_ripples.size() >= 8:
		_foot_ripples.pop_front()
	_foot_ripples.append({"pos": pos, "age": 0.0, "life": 1.6})


func _paint_static_layer(ci: CanvasItem) -> void:
	if _font == null:
		_font = _load_font()
	# HD 像素开启且第一章：静态层走像素图集；其余区域 / 开关关闭回退旧绘制。
	if HDW.handles(area_id):
		HDW.paint_static(ci, self)
	else:
		S.paint_static(ci, self)


func _paint_dynamic_layer(ci: CanvasItem) -> void:
	if _font == null:
		_font = _load_font()
	S.paint_dynamic_env(ci, self)


func _paint_entities_layer(ci: CanvasItem) -> void:
	if _font == null:
		_font = _load_font()
	S.paint_entities(ci, self)
	_paint_pickup_hidden(ci)


## CH1-08/09：已注册的隐藏物 / 酒篓拾取点在实体层补可见表现（复用现有贴图；缺失走程序化剪影）。
## 测试/外部读取：实体层重绘请求计数（CH1-08/09 补贴图刷新断言用）。
func get_redraw_seq() -> int:
	return _redraw_seq


func _paint_pickup_hidden(ci: CanvasItem) -> void:
	for item in _interactables:
		var kind: String = str(item.get("kind", ""))
		var pos: Vector2 = item["pos"]
		if kind == "pickup":
			var tex: Texture2D = _textures.get("basket", null)
			if tex != null:
				var size := tex.get_size() * 0.9
				ci.draw_texture_rect(tex, Rect2(pos - size * Vector2(0.5, 58.0 / 64.0), size), false)
			else:
				U.shadow_ellipse(ci, pos + Vector2(1.0, 3.0), 26.0, 9.0, 0.42)
		elif kind == "hidden":
			var h: Dictionary = item.get("hidden", {})
			var hkind: String = str(h.get("kind", "offering"))
			var key: String = "jar_wine" if hkind == "wine_point" else "basket"
			var tex: Texture2D = _textures.get(key, null)
			if tex != null:
				var size := tex.get_size() * 0.8
				var anchor: Vector2 = Vector2(0.5, 88.0 / 96.0) if hkind == "wine_point" else Vector2(0.5, 58.0 / 64.0)
				ci.draw_texture_rect(tex, Rect2(pos - size * anchor, size), false)
			else:
				U.shadow_ellipse(ci, pos + Vector2(1.0, 3.0), 22.0, 8.0, 0.4)


func _paint_front_layer(ci: CanvasItem) -> void:
	if _font == null:
		_font = _load_font()
	S.paint_front(ci, self)


func _draw() -> void:
	# 所有场景绘制已迁移到分层画布子节点；本节点自身不绘制（避免每帧重绘整张世界）。
	pass



func _build_boundary() -> void:
	_boundary = StaticBody2D.new()
	_boundary.name = "Boundary"
	_boundary.collision_layer = 1
	_boundary.collision_mask = 0
	add_child(_boundary)
	var t: float = BOUNDARY_THICKNESS
	var defs: Array = [
		{"pos": Vector2(world_width * 0.5, -t * 0.5), "size": Vector2(world_width + t * 2.0, t)},
		{"pos": Vector2(world_width * 0.5, world_height + t * 0.5), "size": Vector2(world_width + t * 2.0, t)},
		{"pos": Vector2(-t * 0.5, world_height * 0.5), "size": Vector2(t, world_height)},
		{"pos": Vector2(world_width + t * 0.5, world_height * 0.5), "size": Vector2(t, world_height)},
	]
	for i in range(defs.size()):
		var info: Dictionary = defs[i]
		var shape := RectangleShape2D.new()
		shape.size = info["size"]
		var col := CollisionShape2D.new()
		col.name = "Wall%d" % i
		col.shape = shape
		col.position = info["pos"]
		_boundary.add_child(col)
	_build_house_collisions()


## 区域切换后同步重建地图边界与房屋碰撞，避免沿用旧尺寸/旧屋坐标。
func _rebuild_area_collisions() -> void:
	if _boundary != null and is_instance_valid(_boundary):
		remove_child(_boundary)
		_boundary.free()
	_boundary = null
	var house_body := get_node_or_null("HouseCollisions")
	if house_body != null:
		remove_child(house_body)
		house_body.free()
	_build_boundary()


## FB-010：旧屋与祠堂按脚点加矩形碰撞（StaticBody2D，layer 1 / mask 0，与边界墙一致）。
## 矩形略小于墙体，留出门前绕行空间；不压出生点与必经道路。
func _build_house_collisions() -> void:
	var body := StaticBody2D.new()
	body.name = "HouseCollisions"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for i in range(_houses.size()):
		var h: Dictionary = _houses[i]
		var pos: Vector2 = h["pos"]
		var hw: float = float(h["w"]) * 0.92
		var hh: float = float(h["h"]) * 0.88
		var shape := RectangleShape2D.new()
		shape.size = Vector2(hw, hh)
		var col := CollisionShape2D.new()
		col.name = "House%d" % i
		col.shape = shape
		col.position = Vector2(pos.x, pos.y - hh * 0.5)
		body.add_child(col)
	# 祠堂（大屋）：宽扁矩形覆盖墙体主体
	var hall_w := 380.0
	var hall_h := 200.0
	var hall_shape := RectangleShape2D.new()
	hall_shape.size = Vector2(hall_w, hall_h)
	var hall_col := CollisionShape2D.new()
	hall_col.name = "Hall"
	hall_col.shape = hall_shape
	hall_col.position = Vector2(_hall_pos.x, _hall_pos.y - hall_h * 0.5)
	body.add_child(hall_col)


func _spawn_player() -> void:
	if not ResourceLoader.exists(PLAYER_SCENE_PATH):
		if not _warned_missing_player:
			_warned_missing_player = true
			push_warning("[WorldArea] 缺少玩家场景 %s，玩家未生成" % PLAYER_SCENE_PATH)
		return
	var packed: PackedScene = load(PLAYER_SCENE_PATH) as PackedScene
	if packed == null:
		push_warning("[WorldArea] 玩家场景加载失败：%s" % PLAYER_SCENE_PATH)
		return
	var inst: Node = packed.instantiate()
	if inst == null:
		return
	if inst is Node2D:
		_player = inst as Node2D
		add_child(_player)
		_player.global_position = _spawn_point
		_inject_platforms_to_player()
	else:
		inst.queue_free()


func _setup_camera() -> void:
	if _player == null:
		return
	var cam := _player.get_node_or_null("Camera") as Camera2D
	if cam == null:
		push_warning("[WorldArea] 玩家节点缺少 Camera 子节点，无法设置相机限位")
		return
	# HD 像素（P0）：大世界相机 zoom 统一 2.0；关闭开关回退 3.0。整数像素吸附由 round 相机位置完成
	cam.zoom = HdPixel.world_camera_zoom()
	cam.position_smoothing_enabled = not HdPixel.is_enabled()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(ceil(world_width))
	cam.limit_bottom = int(ceil(world_height))
	cam.limit_smoothed = true
	if cam.is_inside_tree() and not cam.is_current():
		cam.make_current()
	cam.reset_smoothing()


func _keep_player_in_bounds() -> void:
	if _player == null:
		return
	var p: Vector2 = _player.global_position
	var clamped := Vector2(
		clampf(p.x, EDGE_MARGIN, world_width - EDGE_MARGIN),
		clampf(p.y, EDGE_MARGIN, world_height - EDGE_MARGIN)
	)
	if clamped.distance_to(p) > 0.01:
		_player.global_position = clamped


# ——————————————————————————————— 屏幕空间高清文字 ———————————————————————————————

func _build_screen_labels() -> void:
	if _screen_label_layer != null and is_instance_valid(_screen_label_layer):
		return
	var layer: CanvasLayer = WORLD_LABEL_OVERLAY.new() as CanvasLayer
	if layer == null:
		return
	layer.name = "ScreenLabels"
	layer.set("world", self)
	add_child(layer)
	_screen_label_layer = layer
	_screen_labels_ready = true


func screen_labels_enabled() -> bool:
	return _screen_labels_ready and _screen_label_layer != null and is_instance_valid(_screen_label_layer)


## 供 WorldLabelOverlay 每帧读取：世界坐标 + 文案 + 字号 + 颜色。
## 与 world_scene_painter 中 NPC/纸条/遭遇点的位置和动效保持一致；
## 字号改为屏幕逻辑像素（不再乘相机 zoom=3），由屏幕空间 1:1 绘制保证清晰度。
func get_screen_labels() -> Array:
	var out: Array = []
	var t: float = _anim_time
	for i in range(_npcs.size()):
		var npc: Dictionary = _npcs[i]
		var pos: Vector2 = npc["pos"]
		var bob: float = sin(t * 1.6 + float(i) * 1.1) * 1.4
		out.append({
			"text": str(npc.get("name", "村民")),
			"world_pos": pos + Vector2(0.0, -94.0 + bob * 0.4),
			"size": 28,
			"color": Color(0.93, 0.90, 0.82, 1.0),
		})
	for j in range(_notes.size()):
		var note: Dictionary = _notes[j]
		var npos: Vector2 = note["pos"]
		var read: bool = _read_notes.has(str(note.get("note_id", "")))
		out.append({
			"text": str(note.get("title", "告示")),
			"world_pos": npos + Vector2(0.0, -78.0),
			"size": 24,
			"color": Color(0.60, 0.63, 0.63, 0.90) if read else Color(0.93, 0.90, 0.82, 1.0),
		})
	# CH1-07：阿寿当前躲藏点名牌（仅任务进行中、轮到该点时显示）
	var ashou_spot: Dictionary = _ashou_current_spot()
	if not ashou_spot.is_empty():
		out.append({
			"text": "阿寿",
			"world_pos": ashou_spot["pos"] + Vector2(0.0, -94.0),
			"size": 28,
			"color": Color(0.93, 0.90, 0.82, 1.0),
		})
	for k in range(_encounters.size()):
		var enc: Dictionary = _encounters[k]
		var epos: Vector2 = enc["pos"]
		if bool(enc.get("defeated", false)):
			out.append({
				"text": "假人残骸",
				"world_pos": epos + Vector2(0.0, 30.0),
				"size": 24,
				"color": Color(0.58, 0.61, 0.59, 0.92),
			})
			continue
		var cooling: bool = _clock < float(enc.get("ready_at", 0.0))
		out.append({
			"text": "田埂假人",
			"world_pos": epos + Vector2(0.0, -102.0),
			"size": 26,
			"color": Color(0.60, 0.63, 0.61, 0.90) if cooling else Color(0.94, 0.64, 0.52, 1.0),
		})
	# 隐藏物：按醉意档可见（大醉部分、醉生全部），名称提示用暗金小字；已领取不再名牌
	for m in _hidden:
		if _hidden_is_claimed(str(m.get("hidden_id", ""))):
			continue
		if not GameState.is_hidden_visible(m):
			continue
		out.append({
			"text": str(m.get("name", "隐藏之物")),
			"world_pos": (m["pos"] as Vector2) + Vector2(0.0, -64.0),
			"size": 22,
			"color": Color(0.86, 0.74, 0.46, 0.92),
		})
	# M4-1：历练木桩名牌
	out.append({
		"text": "历练木桩",
		"world_pos": DUMMY_POS + Vector2(0.0, -100.0),
		"size": 26,
		"color": Color(0.86, 0.78, 0.58, 0.95),
	})
	return out


# ——————————————————————————————— 交互 ———————————————————————————————

func _rebuild_interactables() -> void:
	_interactables.clear()
	_sync_platform_debug()
	for i in range(_notes.size()):
		var note: Dictionary = _notes[i]
		_interactables.append({"kind": "note", "pos": note["pos"], "note": note, "key": "note:" + str(note["note_id"])})
	for i in range(_npcs.size()):
		var npc: Dictionary = _npcs[i]
		_interactables.append({"kind": "npc", "pos": npc["pos"], "npc": npc, "key": "npc:" + str(npc["npc_id"])})
	# CH1-07：阿寿捉迷藏当前躲藏点（仅任务进行中、轮到该点时注册，其余时候不出现、不可交互）
	var ashou_spot: Dictionary = _ashou_current_spot()
	if not ashou_spot.is_empty():
		_interactables.append({"kind": "ashou_hide", "pos": ashou_spot["pos"], "spot": ashou_spot, "key": str(ashou_spot["key"])})
	_interactables.append({"kind": "shrine", "pos": _shrine_pos, "key": "shrine"})
	_interactables.append({"kind": "wine", "pos": _wine_pos, "key": "wine"})
	# 方案 A：未记名时酒糟池边出「醒魄定形·记名」交互；写档后不再出现。
	if not _is_hero_registered():
		_interactables.append({"kind": "name_register", "pos": _wine_pos + Vector2(-120.0, -30.0), "key": "name_register"})
	# FB-008 老槐树旁树桩 / FB-013 老井 / FB-016 荒村石碑（纯查看类交互）
	_interactables.append({"kind": "stump", "pos": _tree_stump_pos(), "key": "stump:tree"})
	# 两口井拆分：well 为老井（纯氛围/规则旁证，探索保底点）；dry_well 为枯井（q2_side 第三躲藏点 + 75% 洞府入口）
	_interactables.append({"kind": "well", "pos": _old_well_pos, "key": "well"})
	_interactables.append({"kind": "dry_well", "pos": _well_pos, "key": "dry_well"})
	_interactables.append({"kind": "stele", "pos": VILLAGE_STELE_POS, "key": "stele:village"})
	# M3c 酿酒台
	_interactables.append({"kind": "brew", "pos": _brew_pos, "key": "brew"})
	# M5-S5 副玩法正式入口（钓鱼 / 种田 / 酒令骰；CH1-13 对齐可视地标）
	_interactables.append({"kind": "minigame", "mg_kind": "fishing", "pos": _fishing_pos, "key": "mg:fishing"})
	_interactables.append({"kind": "minigame", "mg_kind": "farming", "pos": _farming_pos, "key": "mg:farming"})
	_interactables.append({"kind": "minigame", "mg_kind": "dice", "pos": _dice_pos, "key": "mg:dice"})
	for i in range(_encounters.size()):
		var enc: Dictionary = _encounters[i]
		_interactables.append({"kind": "encounter", "pos": enc["pos"], "enc": enc, "key": "enc:" + str(enc["id"])})
	_interactables.append({"kind": "dummy", "pos": DUMMY_POS, "key": "dummy"})
	# CH1-08：醉意档可见且未领取的隐藏物注册为可交互点；未达标不可交互
	for h in _hidden:
		if _hidden_is_claimed(str(h.get("hidden_id", ""))):
			continue
		if not GameState.is_hidden_visible(h):
			continue
		_interactables.append({"kind": "hidden", "pos": h["pos"], "hidden": h, "key": "hidden:" + str(h["hidden_id"])})
	# CH1-09：老周酒篓仅在 sq1_01 进行中且未拾取时出现
	if has_node("/root/QuestManager") and QuestManager.is_active("sq1_01") and not _pickup_is_claimed("laozhou_basket"):
		_interactables.append({
			"kind": "pickup", "pos": LAOZHOU_BASKET_POS,
			"pickup": {"pickup_id": "laozhou_basket", "name": "老周的酒篓"},
			"key": "pickup:laozhou_basket",
		})
	# 祠堂三件事可视交互点（默认注册）；行当/忌讳/残酿技/压祟句仅调试开关开启时注册
	_build_shrine_actions()
	_build_m3b_debug_interactables()
	# M5：本区主祟 Boss 封印节点（areas.csv boss_id → bosses.csv）
	_build_boss_seal()
	# 第五章隐藏支线入口：第九窖最深处被酒坛封死的旧门（仅 area_05 出现）
	if area_id == "area_05":
		_interactables.append({"kind": "xin_door", "pos": Vector2(2340.0, 300.0), "key": "xin_door"})
	# CH1-08/09 真机回归：酒篓/隐藏物补贴图在实体层按 _interactables 绘制；重建后必须请求重绘，
	# 否则接取任务/醉意变化后只有名牌和 F 提示、看不到贴图。
	_queue_all_redraw()


## 祠堂三件事可视交互点：供桌 / 长明灯 / 红纸人，默认注册；复用 action 分发，
## 动作 ID 读 ghosts.csv（默认 sweep_altar / add_oil / fix_paper），不改任务规则原文。
const SHRINE_ACTION_POS: Array = [Vector2(1230.0, 455.0), Vector2(1470.0, 455.0), Vector2(1290.0, 520.0)]

func _build_shrine_actions() -> void:
	var ghost: Dictionary = {}
	var gm := _gm()
	if gm != null:
		ghost = gm.get_ghost(_current_chapter())
	var actions := [
		str(ghost.get("action_1", "sweep_altar")),
		str(ghost.get("action_2", "add_oil")),
		str(ghost.get("action_3", "fix_paper")),
	]
	for i in range(3):
		if actions[i] != "":
			_interactables.append({"kind": "action", "pos": SHRINE_ACTION_POS[i], "action_id": actions[i], "key": "action:" + actions[i]})


## M3b 白盒调试占位点：领行当、忌讳物、残酿技调试、压祟句调试；仅 debug_interactables=true 时注册。
func _build_m3b_debug_interactables() -> void:
	if not debug_interactables:
		return
	_interactables.append({"kind": "role_claim", "pos": Vector2(1350.0, 470.0), "key": "role_claim"})
	_interactables.append({"kind": "taboo", "pos": Vector2(1170.0, 490.0), "key": "taboo"})
	_interactables.append({"kind": "mechanic", "pos": Vector2(1790.0, 690.0), "key": "mechanic"})
	_interactables.append({"kind": "press_line", "pos": Vector2(2060.0, 905.0), "key": "press_line"})


## 本区主祟 Boss 封印节点（areas.csv boss_id → bosses.csv）；未封坛可 F 开战，已封坛显示占位。
func _build_boss_seal() -> void:
	var row := get_area_data()
	var boss_id := str(row.get("boss_id", "")).strip_edges()
	if boss_id == "":
		return
	var ghost_id := str(row.get("ghost_id", "")).strip_edges()
	var sealed := false
	# 鑫为隐藏可选 Boss，封印节点不挂章节主祟封坛状态（复用 G5 仅作区域归属）。
	if has_node("/root/GameState") and ghost_id != "" and boss_id != "xin":
		sealed = bool(GameState.is_sealed(ghost_id))
	var pos := _boss_seal_pos()
	var boss_row: Dictionary = {}
	if DataTables.has_table("bosses"):
		boss_row = DataTables.get_row("bosses", boss_id, "id")
	var boss_name := str(boss_row.get("name", boss_id))
	if sealed:
		_interactables.append({"kind": "boss_seal_sealed", "pos": pos, "boss_id": boss_id,
			"ghost_id": ghost_id, "key": "boss_seal_sealed:" + boss_id})
	else:
		_interactables.append({"kind": "boss_seal", "pos": pos, "boss_id": boss_id,
			"boss_name": boss_name, "ghost_id": ghost_id, "key": "boss_seal:" + boss_id})
	# 第七章双 Boss 顺序：梦外大将封坛后，望月台裂隙才出现终章 Boss 淮的入口；战后去向待定。
	if boss_id == "b7" and sealed:
		var b7h_sealed: bool = bool(GameState.flags.get("b7h_sealed", false))
		var b7h_row: Dictionary = {}
		if DataTables.has_table("bosses"):
			b7h_row = DataTables.get_row("bosses", "b7h", "id")
		var b7h_name: String = str(b7h_row.get("name", "淮"))
		var b7h_pos := pos + Vector2(0.0, 100.0)
		if b7h_sealed:
			_interactables.append({"kind": "boss_seal_sealed", "pos": b7h_pos, "boss_id": "b7h",
				"ghost_id": ghost_id, "key": "boss_seal_sealed:b7h"})
		else:
			_interactables.append({"kind": "boss_seal", "pos": b7h_pos, "boss_id": "b7h",
				"boss_name": b7h_name, "ghost_id": ghost_id, "key": "boss_seal:b7h"})


## CH1-13：本区主祟封印点坐标。第一章绑定祠堂前广场（祠堂正门前方可站立空地，不压祠堂碰撞体）；
## 其余章节暂无逐区地标配置，沿用世界右侧通用公式。
func _boss_seal_pos() -> Vector2:
	if area_id == "area_01":
		return _hall_pos + Vector2(0.0, 100.0)
	return Vector2(world_width - 320.0, 460.0)


## F 触发本区主祟 Boss 战（普通遭遇点之外的封印入口）。
func _interact_boss_seal(target: Dictionary) -> void:
	var boss_id := str(target.get("boss_id", ""))
	if boss_id == "" or _pending_encounter_id != "":
		return
	# FB-019：章节流程门槛——主线已接取、本章规则收录达标、探索点达到下限后才开放入口
	var gate := _boss_seal_gate()
	if not bool(gate.get("ok", false)):
		_toast("主祟封印未开放：%s" % "、".join(gate.get("missing", [])), 3.0)
		return
	battle_requested.emit({"enemies": [], "boss": boss_id, "area_id": area_id})


## FB-019：主祟封印开放门槛检查。返回 {ok, missing:[未达标项]}；任一未达标即不开放。
## CH1-14：主线按当前章节从 quests 表查询；本章未配置主线时不卡主线项。
func _boss_seal_gate() -> Dictionary:
	var missing: Array = []
	var main_id := _chapter_main_quest_id()
	var quest_ok := true
	if main_id != "":
		quest_ok = false
		if has_node("/root/QuestManager"):
			quest_ok = QuestManager.is_active(main_id) or QuestManager.is_completed(main_id)
	if not quest_ok:
		missing.append("主线任务尚未接取")
	var rules_ok := false
	if has_node("/root/RuleManager"):
		rules_ok = RuleManager.collected_rules(-1).size() >= SEAL_MIN_RULES
	if not rules_ok:
		missing.append("规则收录不足（至少读懂两张纸条）")
	var explore_ok: bool = int(explore_progress().get("visited", 0)) >= SEAL_MIN_EXPLORE
	if not explore_ok:
		missing.append("探索度不足（先在村里走走看看）")
	return {"ok": quest_ok and rules_ok and explore_ok, "missing": missing}


## 旧门交互：无钥匙给明确提示且不能进入；有钥匙进入无月天井。
func _interact_xin_door() -> void:
	if not has_jiaozhu_key():
		_set_hint("旧门被酒坛封死，门上刻着窖主的记号——需要窖主钥匙")
		return
	enter_hidden_area("area_05_xin")


## 祟醒走位目标（本区忌讳物占位点）；无忌讳点时回退祠堂前广场。
func get_frenzy_target_position() -> Vector2:
	for item in _interactables:
		if str(item.get("kind", "")) == "taboo":
			return item["pos"]
	return Vector2(1350, 470)


func _find_nearest() -> Dictionary:
	if _player == null:
		return {}
	var p: Vector2 = _player.global_position
	var best: Dictionary = {}
	var best_dist: float = INF
	for i in range(_interactables.size()):
		var item: Dictionary = _interactables[i]
		var kind: String = str(item.get("kind", ""))
		if kind == "encounter":
			var enc: Dictionary = item["enc"]
			if bool(enc.get("defeated", false)):
				continue
			if _clock < float(enc.get("ready_at", 0.0)):
				continue
		var pos: Vector2 = item["pos"]
		var dist: float = p.distance_to(pos)
		if dist <= INTERACT_RANGE and dist < best_dist:
			best_dist = dist
			best = item
	if best.is_empty():
		return {}
	var hint: String = ""
	match str(best["kind"]):
		"note":
			var note: Dictionary = best["note"]
			var read: bool = _read_notes.has(str(note["note_id"]))
			hint = ("F 重读《%s》" if read else "F 阅读《%s》") % str(note["title"])
		"npc":
			var npc: Dictionary = best["npc"]
			hint = "F 与 %s 交谈" % str(npc["name"])
		"hidden":
			var h: Dictionary = best["hidden"]
			hint = "F 查看「%s」" % str(h.get("name", "隐藏之物"))
		"pickup":
			var pk: Dictionary = best["pickup"]
			hint = "F 拾取「%s」" % str(pk.get("name", "遗失之物"))
		"ashou_hide":
			var spot: Dictionary = best["spot"]
			hint = "F 找阿寿（%s）" % str(spot.get("label", ""))
		"shrine":
			hint = "F 土地庙·上香（回满/消账/供酒 −1 复苏）"
		"wine":
			hint = "F 酒糟池·饮一瓢浊酒"
		"stump":
			hint = "F 查看树桩"
		"well":
			hint = "F 查看老井"
		"dry_well":
			if has_node("/root/QuestManager") and QuestManager.is_active(ASHOU_QUEST_ID) and int(QuestManager.get_step(ASHOU_QUEST_ID)) == 3:
				hint = "F 枯井边·跟随阿寿"
			elif has_node("/root/QuestManager") and QuestManager.is_completed(ASHOU_QUEST_ID):
				hint = "F 查看枯井（隐藏洞府入口）"
			else:
				hint = "F 查看枯井"
		"stele":
			hint = "F 查看石碑"
		"brew":
			hint = "F 酿酒台·开坛酿酒"
		"minigame":
			match str(best.get("mg_kind", "")):
				"farming": hint = "F 自留地·种田"
				"dice": hint = "F 酒肆骰桌·大话骰"
				_: hint = "F 河边·钓鱼"
		"encounter":
			hint = "F 迎战田埂假人"
		"dummy":
			hint = "F 历练木桩（训练用，本级经验）"
		"role_claim":
			hint = "F 领取本区行当"
		"action":
			hint = "F 做一件行当事"
		"taboo":
			hint = "F 触犯忌讳"
		"mechanic":
			hint = "F 残酿技（+1 复苏）"
		"press_line":
			hint = "F 压祟句（+1 复苏）"
		"boss_seal":
			var gate := _boss_seal_gate()
			if gate["ok"]:
				hint = "%s「%s」" % [DataTables.t("world.boss_seal.hint", "F 挑战主祟"), str(best.get("boss_name", ""))]
			else:
				hint = "主祟封印未开放（%s）" % "、".join(gate["missing"])
		"boss_seal_sealed":
			hint = DataTables.t("world.boss_seal.sealed", "主祟已封坛")
		"xin_door":
			hint = "F 推开旧门（无月天井）" if has_jiaozhu_key() else "旧门被酒坛封死，门上刻着窖主的记号——需要窖主钥匙"
	best["hint"] = hint
	return best


func _update_hint() -> void:
	if _player == null or not _world_active:
		_nearest = {}
		_set_hint("")
		return
	if _player.has_method("is_dead") and bool(_player.call("is_dead")):
		_nearest = {}
		_set_hint("")
		return
	var nearest: Dictionary = _find_nearest()
	if nearest.is_empty():
		_nearest = {}
		_set_hint("")
	else:
		_nearest = nearest
		_set_hint(str(nearest.get("hint", "")))


func _set_hint(text: String) -> void:
	if _hint == text:
		return
	_hint = text
	interact_hint_changed.emit(text)


func _interact_note(target: Dictionary) -> void:
	var note: Dictionary = target["note"]
	var note_id: String = str(note.get("note_id", ""))
	var rule_id: String = str(note.get("rule_id", ""))
	var title: String = str(note.get("title", ""))
	var text: String = str(note.get("text", ""))
	var desc: String = str(note.get("description", ""))
	var source: String = title if title != "" else note_id
	_read_notes[note_id] = true
	_persist_read_notes()
	if has_node("/root/RuleManager") and rule_id != "":
		RuleManager.collect_rule(rule_id, source)
	_mark_explore_once("note:" + note_id)
	if has_node("/root/QuestManager"):
		QuestManager.report_event("read_note")
	var lines: Array = [text]
	if desc != "" and desc != text:
		lines.append(desc)
	var speaker: String = title if title != "" else "告示"
	dialogue_requested.emit(speaker, lines)
	rule_note_read.emit(rule_id, title, text)
	_queue_all_redraw()
	queue_redraw()


# ————————————————————————————— CH1-08 隐藏物领取 —————————————————————————————

func _hidden_claimed_dict() -> Dictionary:
	if not has_node("/root/GameState"):
		return {}
	var raw: Variant = GameState.flags.get("hidden_claimed", {})
	return raw if raw is Dictionary else {}


func _hidden_is_claimed(hid: String) -> bool:
	if hid == "":
		return false
	return bool(_hidden_claimed_dict().get(hid, false))


func _mark_hidden_claimed(hid: String) -> void:
	if hid == "" or not has_node("/root/GameState"):
		return
	var dict: Dictionary = _hidden_claimed_dict()
	dict[hid] = true
	GameState.flags["hidden_claimed"] = dict


## CH1-08：领取隐藏物。醉意档未达标或已领取不可重复拿；hidden_wine_01 发专用事件推进 q3_side 第 2 步。
func _interact_hidden(target: Dictionary) -> void:
	var h: Dictionary = target.get("hidden", {})
	var hid: String = str(h.get("hidden_id", ""))
	if hid == "" or _hidden_is_claimed(hid):
		return
	if not GameState.is_hidden_visible(h):
		return
	_mark_hidden_claimed(hid)
	_mark_explore_once("hidden:" + hid)
	var kind: String = str(h.get("kind", "offering"))
	var name: String = str(h.get("name", "隐藏之物"))
	if kind == "wine_point" and hid == "hidden_wine_01":
		if has_node("/root/QuestManager"):
			QuestManager.report_event("baiwu_find_wine")
		dialogue_requested.emit(name, [
			"井边乱石后头压着一坛酒，泥封还完好，没被酒糟泡过。",
			"就是这坛——白五要找的酒。",
		])
		_toast("找到未被糟过的酒", 2.6)
	else:
		var line: String = "供果早干瘪了，表面一层灰白的霉，捡不到什么能用的。" if kind == "offering" else "墙根一圈暗褐色酒渍，渗进土里，闻着发酸。"
		dialogue_requested.emit(name, [line])
	_rebuild_interactables()
	_queue_all_redraw()
	queue_redraw()


# ————————————————————————————— CH1-09 支线拾取物（酒篓）—————————————————————————————

func _pickup_claimed_dict() -> Dictionary:
	if not has_node("/root/GameState"):
		return {}
	var raw: Variant = GameState.flags.get("pickup_claimed", {})
	return raw if raw is Dictionary else {}


func _pickup_is_claimed(pid: String) -> bool:
	if pid == "":
		return false
	return bool(_pickup_claimed_dict().get(pid, false))


func _mark_pickup_claimed(pid: String) -> void:
	if pid == "" or not has_node("/root/GameState"):
		return
	var dict: Dictionary = _pickup_claimed_dict()
	dict[pid] = true
	GameState.flags["pickup_claimed"] = dict


## CH1-09：拾取老周酒篓。仅 sq1_01 进行中且未拾取；领取发专用事件 laozhou_basket 推进第 2 步。
func _interact_pickup(target: Dictionary) -> void:
	var p: Dictionary = target.get("pickup", {})
	var pid: String = str(p.get("pickup_id", ""))
	if pid == "" or _pickup_is_claimed(pid):
		return
	if has_node("/root/QuestManager") and not QuestManager.is_active("sq1_01"):
		return
	_mark_pickup_claimed(pid)
	if has_node("/root/QuestManager"):
		QuestManager.report_event("laozhou_basket")
	dialogue_requested.emit(str(p.get("name", "遗失之物")), [
		"晒谷场的草窠里翻出老周那只酒篓，篓底还剩半坛自酿浊酒。",
	])
	_rebuild_interactables()
	_queue_all_redraw()
	queue_redraw()


func _interact_npc(target: Dictionary) -> void:
	var npc: Dictionary = target["npc"]
	var resolved: Dictionary = _resolve_npc_lines(npc)
	var speaker: String = str(resolved.get("speaker", npc.get("name", "村民")))
	if speaker == "":
		speaker = str(npc.get("name", "村民"))
	var lines: Array = (resolved.get("lines", []) as Array).duplicate()
	dialogue_requested.emit(speaker, lines)
	if has_node("/root/QuestManager"):
		var quest_id: String = str(npc.get("quest_id", ""))
		# 未接取且未完成才接取；进行中/已完成不再重复 accept
		if quest_id != "" and not QuestManager.is_active(quest_id) and not QuestManager.is_completed(quest_id):
			QuestManager.accept(quest_id)
		# 接取后再上报 talk_npc：本次对话即完成「对话」第一步
		QuestManager.report_event("talk_npc")
	# CH1-01/02：NPC 对话记探索点；「走访三户」按 npc_id 去重计数
	var npc_id: String = str(npc.get("npc_id", ""))
	_register_npc_visit(npc_id)
	_mark_explore_once("npc:" + npc_id)
	# CH1-08/09：接取/推进后刷新条件性交互点（酒篓等）
	_rebuild_interactables()
	# CH1-07：阿寿捉迷藏支线钩子（新逻辑全部在 _ashou_handle_talk 内）
	_ashou_handle_talk(npc_id)


func _ashou_find_npc(npc_id: String) -> Dictionary:
	for n in _npcs:
		if str(n.get("npc_id", "")) == npc_id:
			return n
	return {}


## CH1-07：阿寿对话钩子。仅认领 quest_id=q2_side 的 NPC；接取后推进第 0 步并提示第一个躲藏点。
func _ashou_handle_talk(npc_id: String) -> void:
	if npc_id == "" or not has_node("/root/QuestManager"):
		return
	var npc: Dictionary = _ashou_find_npc(npc_id)
	if str(npc.get("quest_id", "")) != ASHOU_QUEST_ID:
		return
	if has_node("/root/GameState") and not GameState.flags.has("ashou_hide_count"):
		GameState.set_flag("ashou_hide_count", 0)
	# 兜底：最终契约为 accept 后再 report_event("talk_npc")；若此时仍停在第 0 步，补发一次完成「答应捉迷藏」
	if QuestManager.is_active(ASHOU_QUEST_ID) and int(QuestManager.get_step(ASHOU_QUEST_ID)) == 0:
		QuestManager.report_event("talk_npc")
	if QuestManager.is_active(ASHOU_QUEST_ID) and int(QuestManager.get_step(ASHOU_QUEST_ID)) == 1:
		_toast("阿寿躲起来了，先去晒谷场找找他", 2.6)
	_rebuild_interactables()
	_update_hint()


## CH1-07：q2_side 当前应出现的躲藏点；任务未接 / 已到第三步（井边）/ 已完成时返回空。
func _ashou_current_spot() -> Dictionary:
	if not has_node("/root/QuestManager"):
		return {}
	if not QuestManager.is_active(ASHOU_QUEST_ID):
		return {}
	var step: int = int(QuestManager.get_step(ASHOU_QUEST_ID))
	if step < 1 or step > ASHOU_HIDE_SPOTS.size():
		return {}
	return ASHOU_HIDE_SPOTS[step - 1]


## CH1-07：找到阿寿（前两次躲藏点）。校验任务步与点位一致后上报专用事件；错误步 / 重复交互不推进。
func _interact_ashou_hide(target: Dictionary) -> void:
	var spot: Dictionary = target.get("spot", {})
	if spot.is_empty() or not has_node("/root/QuestManager"):
		return
	if not QuestManager.is_active(ASHOU_QUEST_ID):
		return
	var step: int = int(QuestManager.get_step(ASHOU_QUEST_ID))
	var spot_idx: int = ASHOU_HIDE_SPOTS.find(spot)
	if spot_idx < 0 or step != spot_idx + 1:
		return
	dialogue_requested.emit("阿寿", ASHOU_FOUND_LINES[spot_idx].duplicate())
	QuestManager.report_event(str(spot["event"]))
	# 进度计数持久化进 GameState.flags（读档后可继续）
	if has_node("/root/GameState"):
		var count: int = int(GameState.flags.get("ashou_hide_count", 0))
		GameState.set_flag("ashou_hide_count", count + 1)
	if step == 1:
		_toast("去祠堂后面找找阿寿", 2.6)
	else:
		_toast("阿寿往枯井边去了，到井边找他", 2.6)
	_rebuild_interactables()
	_update_hint()


func _interact_shrine() -> void:
	var gs := GameState if has_node("/root/GameState") else null
	# FB-030：上香次数持久化（跨存档），台词按次数递进
	var count := 0
	if gs != null:
		count = int(gs.flags.get("shrine_used_count", 0))
		gs.set_flag("shrine_used_count", count + 1)
		gs.set_flag("shrine_pos", _shrine_pos)
	if has_node("/root/RuleManager"):
		RuleManager.clear_marks_at_shrine()
	# M3b：土地庙供一碗酒，复苏度 −1（§3.5.9 行 282 / §8.3.3 行 1000）
	var gm := _gm()
	if gm != null:
		gm.shrine_offering()
	if _player != null and _player.has_method("refill"):
		_player.call("refill")
	if gs != null:
		GameState.heal(GameState.max_hp)
		GameState.restore_mp(GameState.max_mp)
		GameState.state_changed.emit()
	# FB-030：第 4 次起沉默不语；过场遮罩只做视觉过渡，不冻结输入
	if count < SHRINE_LINES.size():
		_system_line(SHRINE_LINES[count], 3.0)
	_start_shrine_anim()
	shrine_used.emit()
	_mark_explore_once("shrine")
	_queue_all_redraw()
	queue_redraw()


## FB-030：土地庙过场遮罩淡入淡出（定时器驱动，无 await 链，不会卡死）。
func _start_shrine_anim() -> void:
	if _shrine_layer == null:
		return
	_shrine_anim_t = SHRINE_ANIM_DURATION
	_shrine_layer.visible = true


func _update_shrine_anim(delta: float) -> void:
	if _shrine_anim_t < 0.0:
		return
	_shrine_anim_t -= delta
	var progress := clampf(1.0 - maxf(0.0, _shrine_anim_t) / SHRINE_ANIM_DURATION, 0.0, 1.0)
	var alpha: float
	if progress < 0.3:
		alpha = progress / 0.3
	elif progress > 0.7:
		alpha = (1.0 - progress) / 0.3
	else:
		alpha = 1.0
	if _shrine_veil != null:
		_shrine_veil.color.a = alpha * 0.55
	if _shrine_anim_t <= 0.0:
		_shrine_anim_t = -1.0
		if _shrine_layer != null:
			_shrine_layer.visible = false


## FB-008：老槐树旁树桩（查看类）。
func _interact_stump() -> void:
	dialogue_requested.emit("老槐树", ["只是个快糟朽的树桩。木纹一捏就掉渣，底下还长了几片潮蘑。"])


## 枯井（重点地标）：q2_side 第三躲藏点触发点，同时是 75% 探索奖励（dry_well_cavern_75）打开的隐藏洞府入口。
## 台词随任务前 / 进行中 / 第三次 / 完成后变化；75% 未达时只提示井壁让枯藤封死，不记 dry_well 探索点。
func _interact_dry_well() -> void:
	var qm := QuestManager if has_node("/root/QuestManager") else null
	var active: bool = qm != null and qm.is_active(ASHOU_QUEST_ID)
	var step: int = int(qm.get_step(ASHOU_QUEST_ID)) if active else -1
	var open := is_dry_well_open()
	var lines: Array
	var entrance_shown: bool = false
	if active and step == 3:
		# 第三次：阿寿带路到枯井边，提示隐藏洞府入口
		lines = [
			"阿寿把你领到枯井边，踮脚指着井壁。",
			"井壁上有道暗缝，拨开枯藤就是一处洞府入口——村里人都不知道。",
		]
		qm.report_event("ashou_well")
		entrance_shown = true
	elif active:
		lines = ["井绳垂在黑沉沉的水里。阿寿说过，第三回在枯井边等你。"]
	elif qm != null and qm.is_completed(ASHOU_QUEST_ID):
		lines = ["井壁暗缝还开着，里头是一处藏了多年的洞府。"]
	else:
		lines = [
			"井绳磨得发亮，垂到黑沉沉的水里。",
			"俯身听了听，井底像有人隔着土壁应了一声，又什么都没有。",
		]
		if not open:
			lines.append("井壁让枯藤封死了，暗缝看不真切。")
	dialogue_requested.emit("枯井", lines)
	if entrance_shown:
		if has_node("/root/GameState"):
			GameState.set_flag("ashou_well_entrance_shown", true)
		_system_line("隐藏洞府入口：村东枯井边，井壁上的暗缝。", 3.5)
	if open:
		if _mark_explore_once("dry_well"):
			_system_line("井壁暗缝拨开枯藤，洞府入口就在脚下。", 3.2)
	_rebuild_interactables()
	_update_hint()


## G-2：75% 枯井洞府是否开放（转发 GameState 探索奖励状态）。
func is_dry_well_open() -> bool:
	return has_node("/root/GameState") and GameState.is_dry_well_open(area_id)


## G-2：100% 残酿已捞后池底才可下；之前池面外围可逛，池底不可进入（转发 GameState 闸门）。
func can_enter_pool_bottom() -> bool:
	return has_node("/root/GameState") and GameState.can_enter_pool_bottom(area_id)


## FB-013：老井（纯氛围/规则旁证，探索保底点 well）：不挂支线步骤、不报支线事件，台词只描村落余景。
func _interact_old_well() -> void:
	var lines: Array = [
		"井绳还系在辘轳上，木桶扣着，水色清亮。",
		"村里人往日就靠这口井洗菜淘米，如今井边只剩几丛荒草。",
	]
	dialogue_requested.emit("老井", lines)
	_mark_explore_once("well")
	_rebuild_interactables()
	_update_hint()


## FB-008：老槐树旁树桩坐标。
func _tree_stump_pos() -> Vector2:
	return _tree_pos + TREE_STUMP_OFFSET


## FB-016：荒村石碑放大查看；开合由 interact() 分流，关闭后恢复 HUD / 输入。
func _interact_stele() -> void:
	_open_stele()


func _open_stele() -> void:
	_stele_open = true
	if _stele_layer != null:
		_stele_layer.visible = true
	if _player != null and _player.has_method("set_input_enabled"):
		_player.call("set_input_enabled", false)


func _close_stele() -> void:
	_stele_open = false
	if _stele_layer != null:
		_stele_layer.visible = false
	if _player != null and _player.has_method("set_input_enabled"):
		_player.call("set_input_enabled", _world_active)


func _on_stele_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_stele()


## FB-016：石碑放大面板（标题 / 放大碑面 / 碑文细节 / 关闭提示）。
func _build_stele_panel() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(520.0, 340.0)
	panel.position = Vector2(-260.0, -170.0)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)
	var title := Label.new()
	title.text = "荒村石碑"
	title.add_theme_font_size_override("font_size", 22)
	vbox.add_child(title)
	var visual := Label.new()
	visual.text = "荒　村"
	visual.add_theme_font_size_override("font_size", 30)
	visual.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(visual)
	var body := Label.new()
	body.text = "碑上刻着两行字：入夜莫应声，见月便上山。\n碑角新磕了一道裂纹，苔痕压住下半截字。"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(body)
	var hint := Label.new()
	hint.text = "按 F 或点击遮罩关闭"
	hint.add_theme_font_size_override("font_size", 14)
	vbox.add_child(hint)
	_stele_layer.add_child(panel)


# ---- M3b 行当 / 忌讳 / 残酿技 / 压祟句 ----

func _interact_role() -> void:
	var gm := _gm()
	if gm == null:
		return
	if gm.claim_role(_current_chapter()):
		var ghost: Dictionary = gm.get_ghost(_current_chapter())
		_toast("领行当：%s · %s" % [str(ghost.get("role", "")), str(ghost.get("name", ""))], 3.0)
	else:
		_toast("行当已领取", 1.6)


func _interact_action(target: Dictionary) -> void:
	var gm := _gm()
	if gm == null:
		return
	var action_id := str(target.get("action_id", ""))
	var res: Dictionary = gm.do_role_action(_current_chapter(), action_id)
	if bool(res.get("ok", false)):
		var scene: int = int(res.get("scene_count", 0))
		if bool(res.get("in_role", false)):
			_toast("戏份满 3，已入戏（复苏度被入戏保护封顶 2 格）", 3.0)
		else:
			_toast("行当事做完一件，戏份 %d / 3" % scene, 2.2)
	else:
		var reason := str(res.get("reason", ""))
		if reason == "repeat":
			_toast("这件事本轮已经做过", 1.6)
		elif reason == "no_role":
			_toast("先领取行当再做事", 1.6)
		else:
			_toast("这件事做不了", 1.6)


func _interact_taboo() -> void:
	var gm := _gm()
	if gm == null:
		return
	var ghost: Dictionary = gm.get_ghost(_current_chapter())
	gm.taboo_violation(_current_chapter(), str(ghost.get("taboo_event", "")))
	_toast("触犯忌讳：%s（出戏，复苏度 +1）" % str(ghost.get("taboo", "")), 3.0)


func _interact_mechanic() -> void:
	var gm := _gm()
	if gm == null:
		return
	gm.add_revive("mechanic", _current_chapter())
	_toast("残酿技用过，复苏度 +1", 2.2)


func _interact_press_line() -> void:
	var gm := _gm()
	if gm == null:
		return
	if gm.mark_press_line_used(_current_chapter()):
		gm.add_revive("press_line", _current_chapter())
		_toast("压祟句用过，复苏度 +1（本场战斗一次）", 2.2)
	else:
		_toast("压祟句本场已经用过", 1.6)


## 章末二选一：读取阿寿真相是否已告知陈老栓。null=未选，true=告知，false=瞒着。
## 选择面板与两句告别台词原文归 G-1~3；本侧只落持久 flag 与读写入口，阿寿不复活、不归来。
func get_ashou_truth() -> Variant:
	if not has_node("/root/GameState"):
		return null
	return GameState.flags.get(FLAG_ASHOU_TRUTH, null)


## 写入告知/瞒着选择；重复选择覆盖旧值，随存档往返。
func set_ashou_truth(told: bool) -> void:
	if not has_node("/root/GameState"):
		return
	GameState.set_flag(FLAG_ASHOU_TRUTH, told)


## 是否已记名写档（方案 A：记名前不接主线、菸劇不开口）。
func _is_hero_registered() -> bool:
	return has_node("/root/GameState") and bool(GameState.flags.get("hero_registered", false))


## 方案 A：酒糟池「醒魄定形·记名」交互 → 上报 Main 打开立名入村界面。
func _interact_name_register() -> void:
	if _is_hero_registered():
		return
	register_name_requested.emit()


## CH1-03：旧封坛点已停用——章节完成统一由主祟 Boss 战胜后 seal_current_boss() 触发。
func _interact_seal() -> void:
	_toast("旧封坛点已停用：去挑战本区主祟，封印后再来封坛", 2.4)


## M6 章节完成钩子：Boss 封坛后调 StorySystem.complete_chapter；幂等，重复调用不报错。
func _report_chapter_sealed() -> Dictionary:
	if not has_node("/root/GameState"):
		return {"ok": false, "reason": "no_game_state"}
	var gs := GameState
	if gs.get("story_system") == null:
		return {"ok": false, "reason": "no_story_system"}
	var chapter_id := "ch%02d" % _current_chapter()
	return gs.story_system.complete_chapter(chapter_id)


func _gm() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("GhostManager")


func _hud() -> Node:
	if not is_inside_tree():
		return null
	# Hud 挂在 Main 节点下（非 root 直接子级），与 main.gd 取 HUD 口径一致。
	var main := get_tree().root.get_node_or_null("Main")
	if main == null:
		return null
	return main.get_node_or_null("Hud")


func _toast(text: String, duration: float = 2.5) -> void:
	var hud := _hud()
	if hud != null:
		hud.call("show_toast", text, duration)


## FB-030：菸劇字幕条（底部居中，定时自动消失）。
func _system_line(text: String, duration: float = 3.0) -> void:
	var hud := _hud()
	if hud != null:
		hud.call("show_system_line", text, duration)


func _interact_wine() -> void:
	if _wine_id == "":
		return
	_mark_explore_once("pool_edge")
	wine_available.emit(_wine_id)
	drink_wine_requested.emit(_wine_id)


## M3c：酿酒台交互 → 发信号交 Main 打开酿酒面板
func _interact_brew() -> void:
	_mark_explore_once("brew")
	brew_requested.emit()


## M5-S5：副玩法交互转发到 Main；kind 决定打开哪一页签。
func _interact_minigame(target: Dictionary) -> void:
	var kind := str(target.get("mg_kind", "fishing"))
	if kind not in ["fishing", "farming", "dice"]:
		kind = "fishing"
	_mark_explore_once(str(target.get("key", "mg:" + kind)))
	minigame_requested.emit(kind)


## 酿酒台位置（探针/表现层取用）
func get_brew_station_pos() -> Vector2:
	return _brew_pos


## v1.11 雅咪合法安全点：土地庙/道路/林间/屋檐下多点分布；排除 Boss 房、剧情强制战、规则锁点、池心与遭遇点。
func get_ya_mimi_safe_points() -> Array:
	var pts: Array = []
	pts.append(_spawn_point)
	pts.append(_shrine_pos)
	pts.append(_well_pos)
	pts.append(_tree_pos)
	pts.append(_brew_pos)
	for h in _houses:
		var hp: Vector2 = h["pos"]
		pts.append(hp + Vector2(0.0, 26.0))
	# 道路中段取点（每条路取 1/3、2/3 处）
	for road in _roads:
		if road.size() >= 3:
			pts.append(road[road.size() / 3])
			pts.append(road[2 * road.size() / 3])
	# 去重并夹回边界
	var seen: Dictionary = {}
	var out: Array = []
	for p in pts:
		var q := _clamp_point(p, 90.0)
		var key := "%d,%d" % [int(q.x), int(q.y)]
		if not seen.has(key):
			seen[key] = true
			out.append(q)
	return out


## 酒池位置（探针/表现层取用）
func get_wine_station_pos() -> Vector2:
	return _wine_pos


func _interact_encounter(target: Dictionary) -> void:
	var enc: Dictionary = target["enc"]
	if bool(enc.get("defeated", false)) or _clock < float(enc.get("ready_at", 0.0)):
		return
	if _pending_encounter_id != "":
		return
	_mark_explore_once(str(target.get("key", "enc:" + str(enc.get("id", "")))))
	_trigger_encounter(enc)


## M4-1：历练木桩训练点。F 发放当前大境本级经验（阈值读 realms.csv，经 RealmSystem 入池）；
## 封顶后再按不升级处理，回执由 dummy_exp_granted 上报给 Main 提示。
func _interact_dummy() -> void:
	if not has_node("/root/GameState"):
		return
	var gs := GameState
	# FB-021：木桩经验一次性发放（跨存档持久化）；重复交互只给提示，不再给经验
	if bool(gs.flags.get("dummy_exp_claimed", false)):
		_toast("已经领过了，木桩不会再长出经验", 2.0)
		return
	var row: Dictionary = gs.realm_system.realm_row(str(gs.realm))
	var per_level: float = gs.realm_system.exp_per_level(row)
	var amount: int = maxi(0, int(round(per_level)))
	var result: Dictionary = gs.add_exp(amount)
	gs.set_flag("dummy_exp_claimed", true)
	dummy_exp_granted.emit(amount, result)
	_update_hint()


## 供测试/探针定位木桩坐标。
func get_dummy_pos() -> Vector2:
	return DUMMY_POS


func _check_auto_encounters() -> void:
	if _pending_encounter_id != "" or _player == null:
		return
	var p: Vector2 = _player.global_position
	for i in range(_encounters.size()):
		var enc: Dictionary = _encounters[i]
		if bool(enc.get("defeated", false)):
			continue
		if _clock < float(enc.get("ready_at", 0.0)):
			continue
		var pos: Vector2 = enc["pos"]
		if p.distance_to(pos) <= ENCOUNTER_TRIGGER_RADIUS:
			_trigger_encounter(enc)
			return


func _trigger_encounter(enc: Dictionary) -> void:
	_pending_encounter_id = str(enc["id"])
	enc["ready_at"] = _clock + ENCOUNTER_COOLDOWN
	var enemies: Array = (enc.get("enemies", ENCOUNTER_ENEMIES) as Array).duplicate()
	battle_requested.emit({"enemies": enemies, "boss": "", "area_id": area_id})


func _find_encounter(enc_id: String) -> Dictionary:
	if enc_id == "":
		return {}
	for i in range(_encounters.size()):
		var enc: Dictionary = _encounters[i]
		if str(enc.get("id", "")) == enc_id:
			return enc
	return {}


