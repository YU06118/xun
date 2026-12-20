class_name WorldArea
extends Node2D
## 《醺》大世界·荒废古村（契约 4.2）
## 程序化绘制冷青灰 + 暗黄酒糟色调的古村：地面网格、土路、田埂、酒糟池、土地庙、枯井、
## 老槐树、祠堂与旧屋；实例化 player.tscn 于出生点，相机限位；NPC / 纸条 / 土地庙 /
## 酒糟池 / 田埂假人遭遇点交互，全部通过信号与 Main、UI、战斗模块解耦。
## 数据来源：areas / npcs / notes / dialogues / wines / rules（DataTables），缺失时使用默认值并 push_warning。

signal dialogue_requested(speaker: String, lines: Array)
signal battle_requested(config: Dictionary)
signal interact_hint_changed(text: String)
signal shrine_used
signal wine_available(wine_id: String)
signal drink_wine_requested(wine_id: String)
signal rule_note_read(rule_id: String, title: String, text: String)
signal enemy_killed_in_world

@export var area_id: String = "area_01"

# —— 契约常量 ——
const PLAYER_SCENE_PATH := "res://scenes/player.tscn"
const INTERACT_RANGE := 90.0
const ENCOUNTER_TRIGGER_RADIUS := 72.0
const ENCOUNTER_COOLDOWN := 60.0
const ENCOUNTER_ENEMIES: Array = ["m1_scarecrow", "m1_scarecrow", "m1_scarecrow"]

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
const TREE_DEFAULT := Vector2(260.0, 1220.0)
const HALL_DEFAULT := Vector2(1350.0, 400.0)
const ENCOUNTER_SPOTS: Array = [Vector2(420.0, 1460.0), Vector2(2260.0, 1330.0), Vector2(330.0, 720.0)]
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
var _shrine_pos: Vector2 = SHRINE_DEFAULT
var _pool_center: Vector2 = POOL_CENTER_DEFAULT
var _pool_radii: Vector2 = POOL_RADIUS
var _wine_pos: Vector2 = WINE_POINT_DEFAULT
var _wine_id: String = "wine_crude"
var _well_pos: Vector2 = WELL_DEFAULT
var _tree_pos: Vector2 = TREE_DEFAULT
var _hall_pos: Vector2 = HALL_DEFAULT

# —— 装饰数据 ——
var _patches: Array = []
var _ripples: Array = []
var _bubbles: Array = []
var _fields: Array = []        # Rect2
var _roads: Array = []         # Array[Vector2]
var _houses: Array = []        # {pos,w,h,warm}
var _grass: Array = []         # {pos,lean}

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


func _ready() -> void:
	_ensure_input_actions()
	_load_area_config()
	_load_npcs()
	_load_notes()
	_load_encounters()
	_build_decor()
	_build_boundary()
	_spawn_player()
	_setup_camera()
	_rebuild_interactables()
	if has_node("/root/RuleManager"):
		RuleManager.enter_domain(area_id)
	_font = ThemeDB.fallback_font
	_update_hint()
	queue_redraw()


func _process(delta: float) -> void:
	if not _world_active:
		return
	_clock += delta
	_anim_time += delta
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
	_redraw_accum += delta
	if _redraw_accum >= 0.033:
		_redraw_accum = 0.0
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not _world_active:
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var pressed := false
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
	queue_redraw()


## 新游戏/读档重开时重置世界到初始：清除已读纸条、已击败遭遇点，玩家回出生点并恢复生命。
func reset_world() -> void:
	_read_notes.clear()
	for i in range(_encounters.size()):
		var enc: Dictionary = _encounters[i]
		enc["defeated"] = false
		enc["ready_at"] = 0.0
	_pending_encounter_id = ""
	_clock = 0.0
	_anim_time = 0.0
	_nearest = {}
	_set_hint("")
	if has_node("/root/GameState") and not GameState.hero.is_empty():
		GameState.hero["hp"] = int(GameState.hero.get("max_hp", 1000))
		GameState.hero["mp"] = int(GameState.hero.get("max_mp", 120))
	if _player != null:
		if _player.has_method("reset_state"):
			_player.call("reset_state", _spawn_point)
		else:
			_player.global_position = _spawn_point
		if _player.has_method("refill"):
			_player.call("refill")
		if _player.has_method("set_input_enabled"):
			_player.call("set_input_enabled", _world_active)
	if has_node("/root/GameState"):
		GameState.hero_profile_changed.emit()
	if has_node("/root/RuleManager"):
		RuleManager.enter_domain(area_id)
	_rebuild_interactables()
	_update_hint()
	queue_redraw()


## 触发最近可交互物（F 键走 _unhandled_input；测试/外部也可直接调用）。返回是否发生了交互。
func interact() -> bool:
	if not _world_active or _player == null:
		return false
	if _player.has_method("is_dead") and bool(_player.call("is_dead")):
		return false
	var target: Dictionary = _find_nearest()
	if target.is_empty():
		return false
	_nearest = target
	match str(target.get("kind", "")):
		"note":
			_interact_note(target)
		"npc":
			_interact_npc(target)
		"shrine":
			_interact_shrine()
		"wine":
			_interact_wine()
		"encounter":
			_interact_encounter(target)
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
	_tree_pos = _clamp_point(TREE_DEFAULT, 90.0)
	_hall_pos = _clamp_point(HALL_DEFAULT, 220.0)


func _resolve_wine_id(signature_wine: String) -> void:
	_wine_id = "wine_crude"
	if not has_node("/root/DataTables"):
		return
	var rows: Array = DataTables.get_table("wines")
	if rows.is_empty():
		return
	var crude_row: Dictionary = {}
	var sig_row: Dictionary = {}
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		if str(row.get("wine_id", "")) == "wine_crude":
			crude_row = row
		if signature_wine != "" and str(row.get("name", "")) == signature_wine and sig_row.is_empty():
			sig_row = row
	# 骨架默认支持 wine_crude（浊酒）；若区域特攻酒在表内有其他 id，则用该行 id。
	if not sig_row.is_empty():
		_wine_id = str(sig_row.get("wine_id", "wine_crude"))
	elif not crude_row.is_empty():
		_wine_id = "wine_crude"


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
			var rule_row: Dictionary = RuleManager.get_rule_row(rule_id)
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


func _default_npcs() -> Array:
	if area_id != "area_01":
		return []
	return [
		{
			"npc_id": "npc_chen", "name": "陈老栓", "role": "老村长",
			"x": "920", "y": "1130", "area_id": area_id, "dialogue_id": "", "quest_id": "q1_01",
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
	# 地面斑驳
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
	# 枯草
	_grass.clear()
	for i in range(90):
		var gp := Vector2(rng.randf_range(70.0, world_width - 70.0), rng.randf_range(70.0, world_height - 70.0))
		_grass.append({"pos": gp, "lean": rng.randf_range(-5.0, 5.0)})
	# 酒糟池涟漪 / 气泡
	_ripples.clear()
	for i in range(6):
		_ripples.append({
			"pos": Vector2(
				_pool_center.x + rng.randf_range(-_pool_radii.x * 0.55, _pool_radii.x * 0.55),
				_pool_center.y + rng.randf_range(-_pool_radii.y * 0.5, _pool_radii.y * 0.5)
			),
			"phase": rng.randf(),
		})
	_bubbles.clear()
	for i in range(10):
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
	# 旧屋
	_houses.clear()
	_houses.append({"pos": Vector2(540.0, 700.0), "w": 200.0, "h": 112.0, "warm": true})
	_houses.append({"pos": Vector2(1020.0, 1330.0), "w": 184.0, "h": 102.0, "warm": false})
	_houses.append({"pos": Vector2(1560.0, 520.0), "w": 210.0, "h": 116.0, "warm": true})
	_houses.append({"pos": Vector2(2300.0, 560.0), "w": 190.0, "h": 106.0, "warm": false})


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
	else:
		inst.queue_free()


func _setup_camera() -> void:
	if _player == null:
		return
	var cam := _player.get_node_or_null("Camera") as Camera2D
	if cam == null:
		push_warning("[WorldArea] 玩家节点缺少 Camera 子节点，无法设置相机限位")
		return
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


# ——————————————————————————————— 交互 ———————————————————————————————

func _rebuild_interactables() -> void:
	_interactables.clear()
	for i in range(_notes.size()):
		var note: Dictionary = _notes[i]
		_interactables.append({"kind": "note", "pos": note["pos"], "note": note, "key": "note:" + str(note["note_id"])})
	for i in range(_npcs.size()):
		var npc: Dictionary = _npcs[i]
		_interactables.append({"kind": "npc", "pos": npc["pos"], "npc": npc, "key": "npc:" + str(npc["npc_id"])})
	_interactables.append({"kind": "shrine", "pos": _shrine_pos, "key": "shrine"})
	_interactables.append({"kind": "wine", "pos": _wine_pos, "key": "wine"})
	for i in range(_encounters.size()):
		var enc: Dictionary = _encounters[i]
		_interactables.append({"kind": "encounter", "pos": enc["pos"], "enc": enc, "key": "enc:" + str(enc["id"])})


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
		"shrine":
			hint = "F 土地庙·上香（回满/消账）"
		"wine":
			hint = "F 酒糟池·饮一瓢浊酒"
		"encounter":
			hint = "F 迎战田埂假人"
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
	if has_node("/root/RuleManager") and rule_id != "":
		RuleManager.collect_rule(rule_id, source)
	if has_node("/root/QuestManager"):
		QuestManager.report_event("read_note")
	var lines: Array = [text]
	if desc != "" and desc != text:
		lines.append(desc)
	var speaker: String = title if title != "" else "告示"
	dialogue_requested.emit(speaker, lines)
	rule_note_read.emit(rule_id, title, text)
	queue_redraw()


func _interact_npc(target: Dictionary) -> void:
	var npc: Dictionary = target["npc"]
	var speaker: String = str(npc.get("speaker", npc.get("name", "村民")))
	if speaker == "":
		speaker = str(npc.get("name", "村民"))
	var lines: Array = (npc.get("lines", []) as Array).duplicate()
	dialogue_requested.emit(speaker, lines)
	if has_node("/root/QuestManager"):
		QuestManager.report_event("talk_npc")
		var quest_id: String = str(npc.get("quest_id", ""))
		if quest_id != "":
			QuestManager.accept(quest_id)


func _interact_shrine() -> void:
	if has_node("/root/GameState"):
		GameState.set_flag("shrine_pos", _shrine_pos)
	if has_node("/root/RuleManager"):
		RuleManager.clear_retribution_at_shrine()
	if _player != null and _player.has_method("refill"):
		_player.call("refill")
	if has_node("/root/GameState"):
		if not GameState.hero.is_empty():
			GameState.hero["hp"] = int(GameState.hero.get("max_hp", 1000))
			GameState.hero["mp"] = int(GameState.hero.get("max_mp", 120))
		GameState.hero_profile_changed.emit()
	shrine_used.emit()
	queue_redraw()


func _interact_wine() -> void:
	var wine_id: String = _wine_id if _wine_id != "" else "wine_crude"
	wine_available.emit(wine_id)
	drink_wine_requested.emit(wine_id)


func _interact_encounter(target: Dictionary) -> void:
	var enc: Dictionary = target["enc"]
	if bool(enc.get("defeated", false)) or _clock < float(enc.get("ready_at", 0.0)):
		return
	if _pending_encounter_id != "":
		return
	_trigger_encounter(enc)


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


# ——————————————————————————————— 程序化绘制 ———————————————————————————————

func _draw() -> void:
	_font = ThemeDB.fallback_font
	_draw_ground()
	_draw_roads()
	_draw_fields()
	_draw_pool()
	_draw_buildings()
	_draw_shrine()
	_draw_well()
	_draw_tree()
	_draw_notes()
	_draw_encounters()
	_draw_npcs()
	_draw_highlight()
	_draw_border()


func _draw_ground() -> void:
	draw_rect(Rect2(0.0, 0.0, world_width, world_height), _bg_color)
	var inner := Rect2(22.0, 22.0, world_width - 44.0, world_height - 44.0)
	draw_rect(inner, _ground_color)
	# 地砖网格（冷青灰）
	var grid_col: Color = _ground_color.lightened(0.12)
	grid_col.a = 0.32
	var tile: float = 132.0
	var x: float = tile
	while x < world_width - 30.0:
		draw_line(Vector2(x, 26.0), Vector2(x, world_height - 26.0), grid_col, 2.0)
		x += tile
	var y: float = tile
	while y < world_height - 30.0:
		draw_line(Vector2(26.0, y), Vector2(world_width - 26.0, y), grid_col, 2.0)
		y += tile
	# 地砖错缝短线
	var seam_col: Color = _ground_color.darkened(0.18)
	seam_col.a = 0.4
	var row_index: int = 0
	y = tile
	while y < world_height - 30.0:
		var start_x: float = tile + (tile * 0.5 if row_index % 2 == 1 else 0.0)
		var sx: float = start_x
		while sx < world_width - 30.0:
			draw_line(Vector2(sx, y), Vector2(minf(sx, world_width - 26.0), y), seam_col, 1.5)
			sx += tile
		row_index += 1
		y += tile
	# 斑驳土色
	for i in range(_patches.size()):
		var patch: Dictionary = _patches[i]
		var pos: Vector2 = patch["pos"]
		var size: Vector2 = patch["size"]
		var col: Color = patch["color"]
		_draw_ellipse(pos, size.x * 0.5, size.y * 0.5, col)
	# 枯草
	var grass_col: Color = _accent_color.darkened(0.25)
	grass_col.a = 0.55
	for i in range(_grass.size()):
		var g: Dictionary = _grass[i]
		var gp: Vector2 = g["pos"]
		var lean: float = g["lean"]
		draw_line(gp, gp + Vector2(lean, -10.0), grass_col, 2.0)
		draw_line(gp + Vector2(3.0, 0.0), gp + Vector2(lean + 4.0, -7.0), grass_col, 1.5)
	# 晒谷场
	var yard := Vector2(1150.0, 1120.0)
	var yard_col: Color = _ground_color.lightened(0.14)
	yard_col.a = 0.75
	_draw_ellipse(yard, 150.0, 86.0, yard_col)
	draw_arc(yard, 150.0, 0.0, TAU, 40, _accent_color.darkened(0.3), 3.0, true)
	for i in range(6):
		draw_line(yard + Vector2(-110.0 + i * 34.0, -50.0), yard + Vector2(-110.0 + i * 34.0, 50.0), _accent_color.darkened(0.45), 2.0)


func _draw_roads() -> void:
	var edge: Color = _ground_color.darkened(0.3)
	var road: Color = _ground_color.lightened(0.08).lerp(_accent_color.darkened(0.2), 0.35)
	road.a = 0.92
	var center: Color = _accent_color.darkened(0.1)
	center.a = 0.22
	for i in range(_roads.size()):
		var pts: Array = _roads[i]
		if pts.size() < 2:
			continue
		var packed := PackedVector2Array()
		for p in pts:
			packed.append(p)
		draw_polyline(packed, edge, 88.0, true)
		draw_polyline(packed, road, 72.0, true)
		draw_polyline(packed, center, 4.0, true)


func _draw_fields() -> void:
	var base: Color = _ground_color.lerp(_accent_color, 0.22)
	var ridge: Color = _accent_color.darkened(0.35)
	ridge.a = 0.65
	for i in range(_fields.size()):
		var rect: Rect2 = _fields[i]
		draw_rect(rect, base)
		draw_rect(rect, _ground_color.darkened(0.3), false, 8.0)
		var row_y: float = rect.position.y + 26.0
		while row_y < rect.end.y - 10.0:
			draw_line(Vector2(rect.position.x + 10.0, row_y), Vector2(rect.end.x - 10.0, row_y), ridge, 4.0)
			# 田埂小土垄
			var cell_x: float = rect.position.x + 40.0
			while cell_x < rect.end.x - 20.0:
				draw_line(Vector2(cell_x, row_y - 4.0), Vector2(cell_x, row_y + 6.0), _ground_color.darkened(0.35), 3.0)
				cell_x += 90.0
			row_y += 30.0


func _draw_pool() -> void:
	var c: Vector2 = _pool_center
	var rx: float = _pool_radii.x
	var ry: float = _pool_radii.y
	# 外圈烂泥
	var mud: Color = _accent_color.darkened(0.55)
	mud.a = 0.95
	_draw_ellipse(c, rx + 28.0, ry + 24.0, mud)
	_draw_ellipse(c, rx + 14.0, ry + 12.0, Color(0.21, 0.17, 0.11, 1.0))
	# 酒糟池水（暗黄酒糟色）
	_draw_ellipse(c, rx, ry, Color(0.31, 0.24, 0.13, 1.0))
	_draw_ellipse(c + Vector2(0.0, 10.0), rx * 0.82, ry * 0.72, Color(0.23, 0.18, 0.1, 1.0))
	# 漂浮酒糟
	for i in range(9):
		var ang: float = TAU * float(i) / 9.0 + 0.4
		var dist: float = 0.55 + 0.22 * sin(float(i) * 1.7)
		var fp: Vector2 = c + Vector2(cos(ang) * rx * dist, sin(ang) * ry * dist)
		_draw_ellipse(fp, 18.0 + float(i % 3) * 6.0, 8.0 + float(i % 2) * 3.0, Color(0.55, 0.44, 0.22, 0.55))
	# 涟漪
	for i in range(_ripples.size()):
		var rip: Dictionary = _ripples[i]
		var phase: float = fmod(_anim_time * 0.32 + float(rip["phase"]), 1.0)
		var radius: float = 8.0 + phase * 44.0
		var alpha: float = (1.0 - phase) * 0.42
		draw_arc(rip["pos"], radius, 0.0, TAU, 20, Color(0.8, 0.64, 0.34, alpha), 2.0, true)
	# 气泡
	for i in range(_bubbles.size()):
		var bub: Dictionary = _bubbles[i]
		var phase2: float = fmod(_anim_time * float(bub["speed"]) + float(bub["phase"]), 1.0)
		var bp := Vector2(float(bub["x"]), float(bub["y"]) - phase2 * 46.0)
		var r: float = float(bub["radius"]) * (0.6 + 0.4 * phase2)
		draw_circle(bp, r, Color(0.78, 0.66, 0.38, 0.5 * (1.0 - phase2 * 0.5)))
		draw_arc(bp, r + 2.0, 0.0, TAU, 12, Color(0.9, 0.8, 0.52, 0.25), 1.5, true)
	# 池边木栈与酒坛（交互点）
	draw_rect(Rect2(_wine_pos.x - 110.0, _wine_pos.y - 15.0, 112.0, 30.0), Color(0.3, 0.22, 0.13, 1.0))
	for i in range(3):
		draw_line(
			Vector2(_wine_pos.x - 100.0 + i * 34.0, _wine_pos.y - 15.0),
			Vector2(_wine_pos.x - 100.0 + i * 34.0, _wine_pos.y + 15.0),
			Color(0.16, 0.12, 0.08, 1.0), 3.0
		)
	# 酒坛
	var jar := _wine_pos + Vector2(34.0, -18.0)
	_draw_ellipse(jar, 15.0, 19.0, Color(0.42, 0.3, 0.18, 1.0))
	_draw_ellipse(jar + Vector2(0.0, -15.0), 9.0, 5.0, Color(0.52, 0.4, 0.25, 1.0))
	draw_rect(Rect2(jar.x - 7.0, jar.y - 22.0, 14.0, 7.0), Color(0.7, 0.68, 0.6, 1.0))
	# 酒气（缓慢上升的淡黄雾）
	for i in range(4):
		var t: float = fmod(_anim_time * 0.18 + float(i) * 0.25, 1.0)
		var smoke_pos := Vector2(c.x - 60.0 + float(i) * 40.0, c.y - ry * 0.5 - t * 70.0)
		draw_circle(smoke_pos, 10.0 + t * 14.0, Color(0.82, 0.72, 0.45, 0.07 * (1.0 - t)))
	_draw_label("酒糟池", c + Vector2(0.0, -ry - 34.0), 18, Color(0.86, 0.76, 0.5, 1.0))


func _draw_buildings() -> void:
	# 祠堂（大屋）
	_draw_house(_hall_pos, 360.0, 150.0, Color(0.2, 0.23, 0.25, 1.0), Color(0.1, 0.12, 0.14, 1.0), true, "祠堂")
	# 两盏褪色红灯笼
	for side in [-1.0, 1.0]:
		var lp: Vector2 = _hall_pos + Vector2(120.0 * side, -62.0)
		_draw_ellipse(lp, 10.0, 14.0, Color(0.45, 0.14, 0.14, 0.85))
		draw_line(lp + Vector2(0.0, -14.0), lp + Vector2(0.0, -26.0), Color(0.18, 0.16, 0.15, 1.0), 2.0)
	# 旧屋
	for i in range(_houses.size()):
		var h: Dictionary = _houses[i]
		var wall: Color = Color(0.2, 0.25, 0.27, 1.0) if i % 2 == 0 else Color(0.23, 0.25, 0.26, 1.0)
		_draw_house(h["pos"], float(h["w"]), float(h["h"]), wall, Color(0.1, 0.12, 0.14, 1.0), bool(h["warm"]))


func _draw_house(foot: Vector2, w: float, h: float, wall: Color, roof: Color, warm: bool, plaque: String = "") -> void:
	# 地面阴影
	_draw_ellipse(foot + Vector2(0.0, 6.0), w * 0.56, 22.0, Color(0.0, 0.0, 0.0, 0.28))
	var left: float = foot.x - w * 0.5
	var top: float = foot.y - h
	# 墙
	draw_rect(Rect2(left, top, w, h), wall)
	# 墙面水渍与裂痕
	draw_rect(Rect2(left, top, w * 0.18, h), wall.darkened(0.16))
	draw_line(Vector2(left + w * 0.62, top + h * 0.2), Vector2(left + w * 0.56, foot.y - 10.0), wall.darkened(0.3), 2.0)
	draw_line(Vector2(left + w * 0.2, top + h * 0.55), Vector2(left + w * 0.3, top + h * 0.7), wall.darkened(0.25), 2.0)
	# 屋顶（出檐 + 屋脊）
	var roof_pts := PackedVector2Array([
		Vector2(left - 22.0, top + 4.0),
		Vector2(left + w * 0.2, top - h * 0.46),
		Vector2(left + w * 0.8, top - h * 0.46),
		Vector2(left + w + 22.0, top + 4.0),
	])
	draw_colored_polygon(roof_pts, roof)
	draw_line(Vector2(left - 22.0, top + 4.0), Vector2(left + w + 22.0, top + 4.0), roof.lightened(0.18), 4.0)
	draw_line(Vector2(left + w * 0.2, top - h * 0.46), Vector2(left + w * 0.8, top - h * 0.46), roof.lightened(0.28), 4.0)
	# 门
	var door_w: float = minf(44.0, w * 0.24)
	draw_rect(Rect2(foot.x - door_w * 0.5, foot.y - h * 0.62, door_w, h * 0.62), Color(0.07, 0.07, 0.08, 1.0))
	draw_rect(Rect2(foot.x - door_w * 0.5, foot.y - h * 0.62, door_w, h * 0.62), Color(0.34, 0.17, 0.15, 0.8), false, 3.0)
	# 窗
	for side in [-1.0, 1.0]:
		var wx: float = foot.x + side * w * 0.3 - 13.0
		var wy: float = top + h * 0.28
		if warm:
			# 白天有气无力的炊烟灯火：暗黄
			draw_rect(Rect2(wx, wy, 26.0, 22.0), Color(0.6, 0.48, 0.24, 0.8))
			draw_line(Vector2(wx + 13.0, wy), Vector2(wx + 13.0, wy + 22.0), wall.darkened(0.4), 2.0)
		else:
			draw_rect(Rect2(wx, wy, 26.0, 22.0), Color(0.06, 0.08, 0.09, 1.0))
		draw_rect(Rect2(wx, wy, 26.0, 22.0), wall.darkened(0.38), false, 2.0)
	if plaque != "":
		_draw_label(plaque, Vector2(foot.x, top + h * 0.18), 22, Color(0.85, 0.8, 0.66, 1.0), true)


func _draw_shrine() -> void:
	var foot: Vector2 = _shrine_pos
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 1.6)
	# 香火暖光
	draw_circle(foot + Vector2(0.0, -34.0), 96.0 + pulse * 8.0, Color(0.85, 0.62, 0.28, 0.06))
	_draw_ellipse(foot + Vector2(0.0, -34.0), 74.0 + pulse * 5.0, 54.0 + pulse * 4.0, Color(0.8, 0.58, 0.26, 0.07))
	_draw_ellipse(foot + Vector2(0.0, 4.0), 52.0, 16.0, Color(0.0, 0.0, 0.0, 0.3))
	# 石台
	draw_rect(Rect2(foot.x - 46.0, foot.y - 6.0, 92.0, 20.0), Color(0.34, 0.36, 0.36, 1.0))
	draw_rect(Rect2(foot.x - 38.0, foot.y - 14.0, 76.0, 10.0), Color(0.28, 0.3, 0.31, 1.0))
	# 庙身
	draw_rect(Rect2(foot.x - 30.0, foot.y - 58.0, 60.0, 46.0), Color(0.3, 0.31, 0.3, 1.0))
	draw_rect(Rect2(foot.x - 30.0, foot.y - 58.0, 12.0, 46.0), Color(0.22, 0.23, 0.23, 1.0))
	# 门洞与土地公牌位
	draw_rect(Rect2(foot.x - 11.0, foot.y - 44.0, 22.0, 32.0), Color(0.06, 0.05, 0.05, 1.0))
	draw_rect(Rect2(foot.x - 7.0, foot.y - 40.0, 14.0, 22.0), Color(0.55, 0.38, 0.2, 0.85))
	# 屋顶（翘檐）
	var roof_pts := PackedVector2Array([
		Vector2(foot.x - 62.0, foot.y - 50.0),
		Vector2(foot.x - 50.0, foot.y - 64.0),
		Vector2(foot.x - 26.0, foot.y - 84.0),
		Vector2(foot.x + 26.0, foot.y - 84.0),
		Vector2(foot.x + 50.0, foot.y - 64.0),
		Vector2(foot.x + 62.0, foot.y - 50.0),
	])
	draw_colored_polygon(roof_pts, Color(0.11, 0.12, 0.13, 1.0))
	draw_polyline(roof_pts, Color(0.42, 0.38, 0.3, 0.9), 3.0, true)
	# 红布条
	draw_line(Vector2(foot.x - 22.0, foot.y - 78.0), Vector2(foot.x - 24.0, foot.y - 60.0), Color(0.55, 0.16, 0.16, 0.9), 4.0)
	draw_line(Vector2(foot.x + 22.0, foot.y - 78.0), Vector2(foot.x + 24.0, foot.y - 60.0), Color(0.55, 0.16, 0.16, 0.9), 4.0)
	# 三炷香 + 青烟
	for i in range(3):
		var sx: float = foot.x - 14.0 + float(i) * 14.0
		var sy: float = foot.y - 20.0
		draw_line(Vector2(sx, sy), Vector2(sx, sy - 22.0), Color(0.4, 0.26, 0.16, 1.0), 2.5)
		draw_circle(Vector2(sx, sy - 23.0), 3.0, Color(0.95, 0.55, 0.25, 0.9))
		var t: float = fmod(_anim_time * 0.3 + float(i) * 0.27, 1.0)
		draw_circle(Vector2(sx + sin(t * 6.0 + float(i)) * 6.0, sy - 28.0 - t * 34.0), 4.0 + t * 5.0, Color(0.8, 0.82, 0.8, 0.16 * (1.0 - t)))
	_draw_label("土地庙", foot + Vector2(0.0, -108.0), 18, Color(0.9, 0.82, 0.66, 1.0))


func _draw_well() -> void:
	var c: Vector2 = _well_pos
	_draw_ellipse(c + Vector2(0.0, 8.0), 56.0, 24.0, Color(0.0, 0.0, 0.0, 0.3))
	_draw_ellipse(c, 50.0, 36.0, Color(0.36, 0.38, 0.38, 1.0))
	for i in range(10):
		var a: float = TAU * float(i) / 10.0
		var sp: Vector2 = c + Vector2(cos(a) * 44.0, sin(a) * 30.0)
		draw_circle(sp, 5.0, Color(0.26, 0.27, 0.27, 1.0))
	_draw_ellipse(c + Vector2(0.0, -2.0), 32.0, 21.0, Color(0.04, 0.05, 0.06, 1.0))
	# 断绳辘轳
	draw_line(c + Vector2(34.0, -26.0), c + Vector2(34.0, -74.0), Color(0.3, 0.22, 0.14, 1.0), 7.0)
	draw_line(c + Vector2(18.0, -66.0), c + Vector2(50.0, -66.0), Color(0.3, 0.22, 0.14, 1.0), 6.0)
	draw_line(c + Vector2(34.0, -66.0), c + Vector2(38.0, -30.0), Color(0.55, 0.5, 0.38, 0.9), 2.5)
	_draw_label("枯井", c + Vector2(0.0, -88.0), 15, Color(0.68, 0.7, 0.7, 1.0))


func _draw_tree() -> void:
	var foot: Vector2 = _tree_pos
	_draw_ellipse(foot + Vector2(0.0, 8.0), 120.0, 36.0, Color(0.0, 0.0, 0.0, 0.3))
	# 树干
	var trunk := PackedVector2Array([
		foot + Vector2(-34.0, 6.0), foot + Vector2(-22.0, -150.0),
		foot + Vector2(20.0, -150.0), foot + Vector2(36.0, 6.0),
	])
	draw_colored_polygon(trunk, Color(0.2, 0.17, 0.14, 1.0))
	draw_line(foot + Vector2(-8.0, -20.0), foot + Vector2(-4.0, -120.0), Color(0.1, 0.09, 0.08, 1.0), 4.0)
	# 树冠（冷青灰绿）
	var sway: float = sin(_anim_time * 0.7) * 5.0
	var canopy_color := Color(0.16, 0.24, 0.23, 1.0)
	var blobs: Array = [
		[Vector2(-100.0, -190.0), 82.0, 58.0], [Vector2(-30.0, -236.0), 92.0, 66.0],
		[Vector2(64.0, -214.0), 86.0, 62.0], [Vector2(104.0, -162.0), 66.0, 48.0],
		[Vector2(-58.0, -158.0), 72.0, 48.0], [Vector2(14.0, -172.0), 92.0, 56.0],
	]
	for i in range(blobs.size()):
		var b: Array = blobs[i]
		var bp: Vector2 = foot + Vector2(float(b[0].x) + sway * (0.4 + 0.1 * float(i)), float(b[0].y))
		_draw_ellipse(bp, float(b[1]), float(b[2]), canopy_color.lightened(0.04 * float(i % 3)))
	for i in range(5):
		var sp: Vector2 = foot + Vector2(-70.0 + float(i) * 36.0 + sway, -140.0 - float(i % 2) * 16.0)
		draw_line(sp, sp + Vector2(sin(_anim_time * 1.4 + float(i)) * 8.0, 44.0), Color(0.5, 0.14, 0.14, 0.75), 4.0)
	_draw_label("老槐树", foot + Vector2(0.0, 42.0), 15, Color(0.72, 0.78, 0.76, 1.0))


func _draw_notes() -> void:
	for i in range(_notes.size()):
		var note: Dictionary = _notes[i]
		var pos: Vector2 = note["pos"]
		var read: bool = _read_notes.has(str(note["note_id"]))
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 2.4 + float(i) * 1.3)
		_draw_ellipse(pos + Vector2(0.0, 2.0), 26.0, 9.0, Color(0.0, 0.0, 0.0, 0.3))
		if not read:
			draw_arc(pos + Vector2(0.0, -16.0), 34.0 + pulse * 5.0, 0.0, TAU, 24, Color(0.75, 0.6, 0.32, 0.35 + 0.3 * pulse), 2.5, true)
		var c: Vector2 = pos + Vector2(0.0, -30.0)
		var ang: float = -0.14 + float(i % 3) * 0.1
		var alpha: float = 0.55 if read else 1.0
		var paper := Color(0.91, 0.89, 0.85, alpha)
		var pts := PackedVector2Array([
			c + Vector2(-22.0, -28.0).rotated(ang), c + Vector2(22.0, -30.0).rotated(ang),
			c + Vector2(24.0, 26.0).rotated(ang), c + Vector2(-20.0, 28.0).rotated(ang),
		])
		draw_colored_polygon(pts, paper)
		var edge := Color(0.2, 0.18, 0.15, alpha)
		draw_line(pts[0], pts[1], edge, 2.0)
		draw_line(pts[1], pts[2], edge, 2.0)
		draw_line(pts[2], pts[3], edge, 2.0)
		draw_line(pts[3], pts[0], edge, 2.0)
		# 字迹线条
		var ink := Color(0.16, 0.15, 0.14, alpha * 0.9)
		for line_i in range(4):
			var y0: float = -14.0 + float(line_i) * 9.0
			var l: float = 30.0 if line_i < 3 else 18.0
			draw_line(c + Vector2(-12.0, y0).rotated(ang), c + Vector2(-12.0 + l, y0).rotated(ang), ink, 2.5)
		# 红印
		draw_rect(Rect2(c.x + 8.0, c.y + 12.0, 9.0, 9.0), Color(0.6, 0.18, 0.16, alpha))
		var title_col: Color = Color(0.62, 0.66, 0.66, 0.85) if read else Color(0.93, 0.9, 0.82, 1.0)
		_draw_label(str(note["title"]), pos + Vector2(0.0, -84.0), 15, title_col)


func _draw_encounters() -> void:
	for i in range(_encounters.size()):
		var enc: Dictionary = _encounters[i]
		var pos: Vector2 = enc["pos"]
		var defeated: bool = bool(enc.get("defeated", false))
		var cooling: bool = _clock < float(enc.get("ready_at", 0.0))
		if defeated:
			_draw_ellipse(pos + Vector2(0.0, 4.0), 40.0, 12.0, Color(0.0, 0.0, 0.0, 0.3))
			_draw_ellipse(pos + Vector2(0.0, -4.0), 30.0, 14.0, Color(0.4, 0.33, 0.2, 0.9))
			draw_line(pos + Vector2(-30.0, -14.0), pos + Vector2(26.0, -30.0), Color(0.32, 0.26, 0.17, 1.0), 6.0)
			draw_line(pos + Vector2(-8.0, -6.0), pos + Vector2(22.0, -44.0), Color(0.32, 0.26, 0.17, 1.0), 4.0)
			_draw_label("假人残骸", pos + Vector2(0.0, 32.0), 14, Color(0.55, 0.58, 0.56, 0.9))
			continue
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 1.8 + float(i) * 1.7)
		var ring_col := Color(0.72, 0.4, 0.3, 0.12 + 0.08 * pulse)
		if cooling:
			ring_col = Color(0.5, 0.52, 0.5, 0.12)
		draw_arc(pos, ENCOUNTER_TRIGGER_RADIUS, 0.0, TAU, 32, ring_col, 3.0, true)
		_draw_ellipse(pos + Vector2(0.0, 6.0), 34.0, 11.0, Color(0.0, 0.0, 0.0, 0.32))
		var sway: float = sin(_anim_time * 1.1 + float(i)) * 3.0
		# 木桩与横杆
		draw_line(pos + Vector2(0.0, 4.0), pos + Vector2(sway, -76.0), Color(0.28, 0.2, 0.12, 1.0), 7.0)
		draw_line(pos + Vector2(-34.0, -48.0), pos + Vector2(34.0, -48.0), Color(0.28, 0.2, 0.12, 1.0), 6.0)
		# 稻草手臂
		for side in [-1.0, 1.0]:
			var arm_end: Vector2 = pos + Vector2(48.0 * side, -48.0 + 7.0 * sin(_anim_time * 2.0 + float(i) + side))
			draw_line(pos + Vector2(34.0 * side, -48.0), arm_end, Color(0.5, 0.42, 0.22, 1.0), 7.0)
			draw_line(arm_end, arm_end + Vector2(8.0 * side, 5.0), Color(0.42, 0.34, 0.18, 1.0), 3.0)
			draw_line(arm_end, arm_end + Vector2(4.0 * side, 9.0), Color(0.42, 0.34, 0.18, 1.0), 3.0)
		# 稻草身子
		var body := PackedVector2Array([
			pos + Vector2(-22.0, -44.0), pos + Vector2(22.0, -44.0),
			pos + Vector2(26.0, -4.0), pos + Vector2(-26.0, -4.0),
		])
		draw_colored_polygon(body, Color(0.48, 0.4, 0.21, 1.0))
		for k in range(4):
			draw_line(pos + Vector2(-20.0 + k * 12.0, -40.0), pos + Vector2(-22.0 + k * 13.0, -6.0), Color(0.34, 0.28, 0.15, 0.8), 2.0)
		# 麻布头
		draw_circle(pos + Vector2(sway, -60.0), 15.0, Color(0.68, 0.6, 0.44, 1.0))
		# 斗笠
		var hat := PackedVector2Array([
			pos + Vector2(-24.0 + sway, -66.0), pos + Vector2(sway, -88.0), pos + Vector2(24.0 + sway, -66.0),
		])
		draw_colored_polygon(hat, Color(0.36, 0.29, 0.17, 1.0))
		# 红纸符
		draw_rect(Rect2(pos.x - 5.0 + sway, pos.y - 66.0, 10.0, 14.0), Color(0.58, 0.17, 0.15, 0.95))
		# 红眼
		draw_circle(pos + Vector2(-5.0 + sway, -61.0), 2.2, Color(0.8, 0.25, 0.2, 1.0))
		draw_circle(pos + Vector2(5.0 + sway, -61.0), 2.2, Color(0.8, 0.25, 0.2, 1.0))
		var label_col: Color = Color(0.62, 0.64, 0.62, 0.9) if cooling else Color(0.86, 0.56, 0.48, 1.0)
		_draw_label("田埂假人", pos + Vector2(0.0, -104.0), 15, label_col)


func _draw_npcs() -> void:
	var palette: Array = [
		Color(0.26, 0.31, 0.32, 1.0), Color(0.36, 0.22, 0.2, 1.0),
		Color(0.2, 0.25, 0.34, 1.0), Color(0.3, 0.36, 0.36, 1.0), Color(0.36, 0.3, 0.2, 1.0),
	]
	for i in range(_npcs.size()):
		var npc: Dictionary = _npcs[i]
		var pos: Vector2 = npc["pos"]
		var bob: float = sin(_anim_time * 1.6 + float(i) * 1.1) * 1.5
		var robe: Color = palette[i % palette.size()]
		_draw_ellipse(pos + Vector2(0.0, 4.0), 17.0, 6.5, Color(0.0, 0.0, 0.0, 0.36))
		# 袍身
		var foot := Vector2(pos.x, pos.y + bob)
		var robe_pts := PackedVector2Array([
			foot + Vector2(-11.0, -28.0), foot + Vector2(-14.0, 4.0),
			foot + Vector2(14.0, 4.0), foot + Vector2(11.0, -28.0),
		])
		draw_colored_polygon(robe_pts, robe)
		draw_colored_polygon(PackedVector2Array([
			foot + Vector2(-11.0, -28.0), foot + Vector2(-14.0, 4.0),
			foot + Vector2(-3.0, 4.0), foot + Vector2(-4.0, -28.0),
		]), robe.darkened(0.18))
		# 腰带
		draw_line(foot + Vector2(-13.0, -10.0), foot + Vector2(13.0, -10.0), Color(0.42, 0.2, 0.16, 0.9), 2.5)
		# 头
		var head := foot + Vector2(0.0, -37.0)
		draw_circle(head, 9.0, Color(0.82, 0.74, 0.62, 1.0))
		draw_circle(head + Vector2(0.0, -6.0), 8.6, Color(0.09, 0.09, 0.1, 1.0))
		# 身份小配件
		if str(npc.get("role", "")) == "老村长":
			draw_line(head + Vector2(-4.0, 2.0), head + Vector2(-2.0, 4.0), Color(0.1, 0.1, 0.1, 1.0), 2.0)
			draw_line(head + Vector2(4.0, 2.0), head + Vector2(2.0, 4.0), Color(0.1, 0.1, 0.1, 1.0), 2.0)
			draw_line(head + Vector2(-4.0, 13.0), head + Vector2(0.0, 24.0), Color(0.82, 0.8, 0.74, 0.9), 3.0)
		elif str(npc.get("role", "")) == "游方道人":
			draw_rect(Rect2(head.x - 7.0, head.y - 17.0, 14.0, 8.0), Color(0.25, 0.34, 0.36, 1.0))
			draw_line(foot + Vector2(16.0, 2.0), foot + Vector2(18.0, -44.0), Color(0.36, 0.3, 0.2, 1.0), 3.0)
			draw_line(foot + Vector2(18.0, -44.0), foot + Vector2(18.0, -62.0), Color(0.72, 0.68, 0.56, 1.0), 6.0)
		elif str(npc.get("role", "")) == "货郎":
			var hat_pts := PackedVector2Array([
				foot + Vector2(-20.0, -40.0), foot + Vector2(0.0, -52.0), foot + Vector2(20.0, -40.0),
			])
			draw_colored_polygon(hat_pts, Color(0.36, 0.3, 0.18, 1.0))
			draw_rect(Rect2(foot.x + 15.0, foot.y - 24.0, 16.0, 18.0), Color(0.3, 0.22, 0.14, 1.0))
		elif str(npc.get("role", "")) == "诡异小孩":
			draw_circle(head + Vector2(-7.0, -10.0), 4.0, Color(0.09, 0.09, 0.1, 1.0))
			draw_circle(head + Vector2(7.0, -10.0), 4.0, Color(0.09, 0.09, 0.1, 1.0))
		else:
			draw_line(head + Vector2(-5.0, 2.0), head + Vector2(-2.0, 2.0), Color(0.1, 0.1, 0.1, 1.0), 2.0)
			draw_line(head + Vector2(2.0, 2.0), head + Vector2(5.0, 2.0), Color(0.1, 0.1, 0.1, 1.0), 2.0)
		# 名字
		_draw_label(str(npc["name"]), pos + Vector2(0.0, -66.0), 15, Color(0.93, 0.9, 0.82, 1.0))
		# 任务提示
		if str(npc.get("quest_id", "")) != "":
			var qm: float = 0.5 + 0.5 * sin(_anim_time * 2.6 + float(i))
			var qpos := pos + Vector2(0.0, -88.0)
			var diamond := PackedVector2Array([
				qpos + Vector2(0.0, -9.0), qpos + Vector2(6.0, 0.0),
				qpos + Vector2(0.0, 9.0), qpos + Vector2(-6.0, 0.0),
			])
			draw_colored_polygon(diamond, Color(0.72, 0.56, 0.3, 0.75 + 0.25 * qm))
			draw_circle(qpos, 2.4, Color(0.12, 0.1, 0.08, 1.0))


func _draw_highlight() -> void:
	if _nearest.is_empty() or not _world_active:
		return
	var pos: Vector2 = _nearest["pos"]
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 4.0)
	var ring_col: Color = _accent_color.lightened(0.15)
	ring_col.a = 0.5 + 0.35 * pulse
	draw_arc(pos + Vector2(0.0, -6.0), 46.0 + pulse * 4.0, 0.0, TAU, 28, ring_col, 3.0, true)
	var badge := pos + Vector2(0.0, -92.0)
	draw_circle(badge, 17.0, Color(0.08, 0.09, 0.09, 0.88))
	draw_arc(badge, 17.0, 0.0, TAU, 20, _accent_color.lightened(0.2), 2.5, true)
	if _font != null:
		draw_string(_font, badge + Vector2(-17.0, 7.0), "F", HORIZONTAL_ALIGNMENT_CENTER, 34.0, 20, Color(0.93, 0.88, 0.72, 1.0))


func _draw_border() -> void:
	# 世界四周压暗，强化冷青灰氛围
	var dark := Color(_bg_color.r * 0.5, _bg_color.g * 0.5, _bg_color.b * 0.5, 1.0)
	draw_rect(Rect2(0.0, 0.0, world_width, 22.0), dark)
	draw_rect(Rect2(0.0, world_height - 22.0, world_width, 22.0), dark)
	draw_rect(Rect2(0.0, 0.0, 22.0, world_height), dark)
	draw_rect(Rect2(world_width - 22.0, 0.0, 22.0, world_height), dark)


func _draw_ellipse(center: Vector2, rx: float, ry: float, color: Color, points: int = 24) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	var pts := PackedVector2Array()
	for i in range(points):
		var a: float = TAU * float(i) / float(points)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)


func _draw_label(text: String, center_pos: Vector2, font_size: int = 16, color: Color = Color(0.91, 0.89, 0.85, 1.0), with_bg: bool = true) -> void:
	if _font == null or text == "":
		return
	var width: float = maxf(60.0, float(text.length()) * float(font_size) * 1.06 + 18.0)
	if with_bg:
		var bg := Color(0.04, 0.06, 0.07, 0.62)
		draw_rect(Rect2(center_pos.x - width * 0.5, center_pos.y - float(font_size) * 0.62 - 4.0, width, float(font_size) + 10.0), bg)
	var baseline_y: float = center_pos.y + float(font_size) * 0.36
	draw_string(_font, Vector2(center_pos.x - width * 0.5, baseline_y), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)
