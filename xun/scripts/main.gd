extends Node
## Main：游戏总控与状态机（契约 4.5）
## 负责创建 主菜单 / 大世界 / 战斗 / HUD / 系统面板 / 对话框 / 暂停菜单，
## 并按状态 MENU → WORLD → BATTLE / DIALOGUE / PANEL / PAUSE 切换。
## 模块之间只通过信号与本脚本交互，业务逻辑留在各自模块里。

const WORLD_SCENE := preload("res://scenes/world/area_01.tscn")
const BATTLE_SCENE := preload("res://scenes/battle/battle.tscn")
const MAIN_MENU_SCRIPT := preload("res://scripts/ui/main_menu.gd")
const HUD_SCRIPT := preload("res://scripts/ui/hud.gd")
const DIALOGUE_SCRIPT := preload("res://scripts/ui/dialogue_box.gd")
const PANEL_SCRIPT := preload("res://scripts/ui/system_panel.gd")
const BREW_PANEL_SCRIPT := preload("res://scripts/ui/brewing_panel.gd")
const MINIGAME_PANEL_SCRIPT := preload("res://scripts/ui/minigame_panel.gd")
const REGION_PANEL_SCRIPT := preload("res://scripts/ui/region_panel.gd")
const PAUSE_SCRIPT := preload("res://scripts/ui/pause_menu.gd")
const STORY_OVERLAY_SCRIPT := preload("res://scripts/ui/story_overlay.gd")
const LOADING_PAGE_SCRIPT := preload("res://scripts/ui/loading_page.gd")
const CHAR_CREATE_SCRIPT := preload("res://scripts/ui/character_create_panel.gd")
const FX_SCRIPT := preload("res://scripts/fx/atmosphere.gd")
const WineEffects = preload("res://scripts/systems/wine_effects.gd")

const AREA_ID := "area_01"
const FIRST_QUEST_ID := "q1_main"
const SECOND_QUEST_ID := "q2_side"
const SHRINE_HINT := "土地庙·上香：生命与灵力回满，报应暗记已消，已自动存档"
const WINE_VIOLATION_RULE := "R1-03"
const SYSTEM_LINE_START := "喂，醒醒。老子在你酒葫芦里。先别问名字，走两步，我看看你腿还在不在。"
const SYSTEM_LINE_FIRST_BATTLE := "手别抖。打它下巴。……哦，它全是脸。那就随便打。"
const SYSTEM_LINE_WINE_RULE := "……池子里的东西，你也真敢喝。规矩犯了，自己兜着，去土地庙消账。"
const SYSTEM_LINE_DEFEAT := "……行吧。先回村口喘口气，别急着送。"
const SYSTEM_LINE_SHRINE := "香火钱老子替你欠着。身上那点晦气，消了。"
## 计划书 §8.4：喝酒动作约 0.6 秒特写，期间不可移动、不可再次饮酒。
const DRINK_ACTION_TIME := 0.6
const SLOT_KEY_ACTIONS := ["item_1", "item_2", "item_3", "item_4"]

enum State { MENU, WORLD, BATTLE, DIALOGUE, PANEL, PAUSE, BREW, MINIGAME, REGION, STORY }

var _state: int = State.MENU
var _menu: CanvasLayer = null
var _world: Node2D = null
var _battle: Node2D = null
var _hud: CanvasLayer = null
var _dialogue: CanvasLayer = null
var _panel: CanvasLayer = null
var _brew_panel: CanvasLayer = null
var _minigame_panel: CanvasLayer = null
var _region_panel: CanvasLayer = null
var _pause: CanvasLayer = null
var _fx: CanvasLayer = null
## M6 剧情回望层（三页签）
var _story: CanvasLayer = null
## 新档开场加载页 / 序章播片（FB-009）
var _loading_page: CanvasLayer = null
## 开局建角页（Demo）；世界内酒糟池记名时打开，写档后绑定并接主线
var _character_create: CanvasLayer = null
var _intro_active: bool = false
## 开场流程开关；headless 下自动跳过（测试直调内部方法可置 true）
var intro_enabled: bool = true
## 章节正文演出开关；headless 下默认关闭（只记已播状态与节点推进，不切 State、不阻塞；测试可置 true 走内部方法）
var story_playback_enabled: bool = true
## ch01 章节节点演出队列：排队顺序播，前一段关闭后再开下一段
var _story_queue: Array = []
## 当前正在播放的章节正文演出（区别于序章 prologue）
var _chapter_story_active: bool = false

var _battle_config: Dictionary = {}
var _first_battle_shown: bool = false
var _first_panel_shown: bool = false
var _first_wine_shown: bool = false

# —— 喝酒动作状态（M3-2，§8.4）——
var _drink_active: bool = false
var _drink_slot: int = -1
var _drink_wine_id: String = ""
var _drink_timer: float = 0.0
var _drink_hp_at_start: int = 0
var _drink_interruptible: bool = false
## 最近一次饮酒结算回执（测试/探针读取品质与倍率；非业务存储）
var _last_drink_result: Dictionary = {}

## v1.11 雅咪黑屏演出层（记仇斩杀 / 无视记仇配文）
var _black_overlay: CanvasLayer = null
var _black_label: Label = null


func _ready() -> void:
	# 暂停时仍需接收 Esc 等按键，因此 Main 始终处理输入
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputSetup.ensure_actions()
	GameState.reset()
	QuestManager.reset()
	RuleManager.reset()
	_build_nodes()
	_connect_signals()
	_apply_persisted_settings()
	_enter_menu()


func _build_nodes() -> void:
	# 大世界与战斗场景（战斗场景 _ready 时自行隐藏）
	_world = WORLD_SCENE.instantiate() as Node2D
	_world.name = "World"
	add_child(_world)

	_battle = BATTLE_SCENE.instantiate() as Node2D
	_battle.name = "Battle"
	add_child(_battle)

	# 氛围与后处理（layer=4：世界/战斗之上、HUD(5) 之下）
	_fx = FX_SCRIPT.new() as CanvasLayer
	_fx.name = "Atmosphere"
	add_child(_fx)

	# UI 全部代码构建
	_menu = MAIN_MENU_SCRIPT.new() as CanvasLayer
	_menu.name = "MainMenu"
	add_child(_menu)

	_hud = HUD_SCRIPT.new() as CanvasLayer
	_hud.name = "Hud"
	add_child(_hud)

	_dialogue = DIALOGUE_SCRIPT.new() as CanvasLayer
	_dialogue.name = "DialogueBox"
	add_child(_dialogue)

	_panel = PANEL_SCRIPT.new() as CanvasLayer
	_panel.name = "SystemPanel"
	add_child(_panel)
	_panel.connect("minigame_open_requested", Callable(self, "_on_minigame_requested"))

	# M3c 酿酒面板（CanvasLayer，PROCESS_MODE_ALWAYS；打开时树暂停）
	_brew_panel = BREW_PANEL_SCRIPT.new() as CanvasLayer
	_brew_panel.name = "BrewingPanel"
	add_child(_brew_panel)
	_brew_panel.connect("panel_closed", Callable(self, "_close_brew"))

	# M5-S5 副玩法总面板（钓鱼 / 种田 / 酒令骰）
	_minigame_panel = MINIGAME_PANEL_SCRIPT.new() as CanvasLayer
	_minigame_panel.name = "MinigamePanel"
	add_child(_minigame_panel)
	_minigame_panel.connect("panel_closed", Callable(self, "_close_minigame"))
	if GameState.minigame_hub != null:
		_minigame_panel.setup(GameState.minigame_hub)
	# M5 区域面板（只读）
	_region_panel = REGION_PANEL_SCRIPT.new() as CanvasLayer
	_region_panel.name = "RegionPanel"
	add_child(_region_panel)
	_region_panel.connect("area_selected", Callable(self, "_on_region_selected"))
	_region_panel.connect("panel_closed", Callable(self, "_on_region_panel_closed"))

	_pause = PAUSE_SCRIPT.new() as CanvasLayer
	_pause.name = "PauseMenu"
	add_child(_pause)

	# M6 剧情回望（CanvasLayer，层 16，压在暂停层 15 之上）
	_story = STORY_OVERLAY_SCRIPT.new() as CanvasLayer
	_story.name = "StoryOverlay"
	add_child(_story)

	# 新档开场加载页（FB-009，层 17）
	_loading_page = LOADING_PAGE_SCRIPT.new() as CanvasLayer
	_loading_page.name = "LoadingPage"
	add_child(_loading_page)

	# 开局建角页（Demo，层 18）
	_character_create = CHAR_CREATE_SCRIPT.new() as CanvasLayer
	_character_create.name = "CharacterCreate"
	add_child(_character_create)


func _connect_signals() -> void:
	# 主菜单
	_menu.connect("start_requested", Callable(self, "_on_start_requested"))
	_menu.connect("continue_requested", Callable(self, "_on_continue_requested"))
	_menu.connect("quit_requested", Callable(self, "_on_quit_requested"))

	# 大世界
	_world.connect("dialogue_requested", Callable(self, "_on_dialogue_requested"))
	_world.connect("battle_requested", Callable(self, "_on_battle_requested"))
	_world.connect("interact_hint_changed", Callable(self, "_on_interact_hint_changed"))
	_world.connect("shrine_used", Callable(self, "_on_shrine_used"))
	_world.connect("drink_wine_requested", Callable(self, "_on_drink_wine_requested"))
	_world.connect("rule_note_read", Callable(self, "_on_rule_note_read"))
	_world.connect("dummy_exp_granted", Callable(self, "_on_dummy_exp_granted"))
	# M3c 酿酒台交互
	_world.connect("brew_requested", Callable(self, "_on_brew_requested"))
	# M5-S5 副玩法世界交互点
	_world.connect("minigame_requested", Callable(self, "_on_minigame_requested"))
	# CH1-12：翻夜铃响 → 播 ch01-n3 正文
	_world.connect("chapter_night_bell", Callable(self, "_on_chapter_night_bell"))
	# 方案 A：酒糟池记名选角 → 打开立名入村界面
	_world.connect("register_name_requested", Callable(self, "_on_register_name_requested"))

	# 战斗
	_battle.connect("battle_finished", Callable(self, "_on_battle_finished"))

	# UI
	_dialogue.connect("dialogue_finished", Callable(self, "_on_dialogue_finished"))
	_pause.connect("resume_requested", Callable(self, "_on_resume_requested"))
	_pause.connect("saved", Callable(self, "_on_saved"))
	_pause.connect("loaded", Callable(self, "_on_loaded"))
	_pause.connect("quit_to_title_requested", Callable(self, "_on_quit_to_title"))
	_pause.connect("quit_game_requested", Callable(self, "_on_quit_game"))
	_pause.connect("story_requested", Callable(self, "_on_story_requested"))
	_story.connect("story_closed", Callable(self, "_on_story_closed"))
	_loading_page.connect("finished", Callable(self, "_on_loading_finished"))
	_character_create.connect("confirmed", Callable(self, "_on_character_confirmed"))

	# 系统事件
	QuestManager.quest_completed.connect(Callable(self, "_on_quest_completed"))
	QuestManager.tracker_changed.connect(Callable(self, "_on_tracker_changed"))
	RuleManager.mark_added.connect(Callable(self, "_on_mark_added"))
	RuleManager.marks_cleared.connect(Callable(self, "_on_marks_cleared"))

	# CH1-12：章节封坛完成 → 播收尾节点（ch01-n5）；story_system 实例随存档复用，信号只连一次
	var _ss: Variant = GameState.get("story_system")
	if _ss != null and not _ss.chapter_completed.is_connected(Callable(self, "_on_chapter_completed")):
		_ss.chapter_completed.connect(Callable(self, "_on_chapter_completed"))

	# v1.11 雅咪彩蛋
	YamiSystem.toast.connect(Callable(self, "_on_yami_toast"))
	YamiSystem.achievement_unlocked.connect(Callable(self, "_on_yami_achievement"))
	YamiSystem.revenge_kill_triggered.connect(Callable(self, "_on_revenge_kill"))
	YamiSystem.ignore_resolved.connect(Callable(self, "_on_ignore_resolved"))


# ——————————————————————————————— 状态切换 ———————————————————————————————

func _enter_menu() -> void:
	_cancel_drink()
	_state = State.MENU
	get_tree().paused = false
	var am := _audio()
	if am != null and am.has_method("play_cue"):
		am.call("play_cue", "menu")
	_fx.call("set_mode", "menu")
	_hud.call("set_dimmed", false)
	_hud.call("set_intox_visible", true)
	_hud.visible = false
	_hud.set_interact_hint("")
	_pause.close()
	_panel.close()
	if _brew_panel != null:
		_brew_panel.call("close_panel")
	if _minigame_panel != null:
		_minigame_panel.call("close_panel")
	_dialogue.hide_box()
	_world.visible = false
	_world.call("set_world_active", false)
	# 回标题清掉残留剧情队列与活动标志，避免叠到下次开局（FB 流程回归）。
	_story_queue.clear()
	_chapter_story_active = false
	_intro_active = false
	_menu.open()


## 进入大世界：新游戏与读档共用（reset_world 会把玩家放回出生点并重新进入规则域）。
func _enter_world(fresh_game: bool) -> void:
	get_tree().paused = false
	_menu.close()
	_hud.visible = true
	_hud.call("set_dimmed", false)
	_hud.call("set_intox_visible", true)
	_hud.set_interact_hint("")
	_world.visible = true
	_world.call("reset_world")
	YamiSystem.bind_world(_world)
	YamiSystem.on_world_entered(fresh_game)
	# 方案 A：新档未记名不接主线；记名写档后（或已记名存档进入）才接 q1_main。
	if fresh_game and bool(GameState.flags.get("hero_registered", false)):
		QuestManager.accept(FIRST_QUEST_ID)
	_state = State.WORLD
	_world.call("set_world_active", true)
	var am := _audio()
	if am != null and am.has_method("play_cue"):
		am.call("play_cue", am.call("cue_for_area", _world_area_id(), false))
	_fx.call("set_mode", "world")
	_hud.call("refresh")
	# CH1-12：新档进村播 ch01-n1（首卡带题记）+ n2；已播节点由 flags 去重，读档不重播
	if fresh_game:
		_request_chapter_node("ch01", "ch01-n1")
		_request_chapter_node("ch01", "ch01-n2")


func _resume_world() -> void:
	_state = State.WORLD
	_world.call("set_world_active", true)
	_fx.call("set_mode", "world")
	# 对话/面板关闭后恢复左下醉意面板（FB-022：读木牌后整套 HUD 消失）
	_hud.call("set_intox_visible", true)
	_hud.call("refresh")


# ——————————————————————————————— 主菜单 ———————————————————————————————

func _on_start_requested() -> void:
	if _state != State.MENU:
		return
	GameState.reset()
	QuestManager.reset()
	RuleManager.reset()
	GhostManager.reset()
	_first_battle_shown = false
	_first_panel_shown = false
	_first_wine_shown = false
	story_playback_enabled = not _is_headless()
	# 方案 A：选角在世界内酒糟池记名交互；开场不弹建角页，记名写档后才绑定并接主线。
	_begin_fresh_game()


## 新档进入世界并接序章 / 开场提示。
func _begin_fresh_game() -> void:
	_enter_world(true)
	if intro_enabled and not _is_headless():
		_begin_intro()
	else:
		_show_start_hints()


## 酒糟池记名交互：打开立名入村界面（纯叙事选角，不显示系统面板）。
func _on_register_name_requested() -> void:
	if _state != State.WORLD:
		return
	_cancel_drink()
	_world.call("set_world_active", false)
	_fx.call("set_mode", "panel")
	_hud.call("set_dimmed", true)
	_hud.call("set_interact_hint", "")
	_character_create.call("open")


## 记名选择写入 GameState；写档后才绑定菸劇、开一次面板、接主线。随存档往返。
func _on_character_confirmed(dict: Dictionary) -> void:
	GameState.hero_name = str(dict.get("name", ""))
	GameState.hero_gender = str(dict.get("gender", ""))
	GameState.hero_origin = str(dict.get("origin", ""))
	var picked_sect := str(dict.get("sect", ""))
	if picked_sect != "":
		GameState.sect = picked_sect
	GameState.flags["hero_registered"] = true
	# 绑定后菸劇第一次开口：直接叫所选名字或小子/丫头，不再用未命名称呼。
	_bind_yanyu_first_line()
	# 恢复世界后自动开一次系统面板（Tab 可关），再接主线。
	_world.call("set_world_active", true)
	_world.call("_rebuild_interactables")
	_open_panel()
	QuestManager.accept(FIRST_QUEST_ID)


## 绑定首次称呼：有名字叫名字；性别缺省按丫头/小子回落。
func _bind_yanyu_first_line() -> void:
	var nm := GameState.hero_name.strip_edges()
	var addr := nm if nm != "" else ("丫头" if GameState.hero_gender == "female" else "小子")
	_hud.call("show_system_line", "……醒了？%s。老子在你这葫芦里，甩不脱的那种。先别问我是谁。" % addr, 5.0)


## 开场提示（操作键位）；序章播片结束后才弹出。未记名不播菸劇开场台词。
func _show_start_hints() -> void:
	_hud.call("show_toast", "WASD 移动 · 左键 普攻 · 空格 翻滚 · F 交互 · Tab 系统面板 · Esc 暂停", 5.0)
	if bool(GameState.flags.get("hero_registered", false)):
		_hud.call("show_system_line", SYSTEM_LINE_START, 5.0)


## —— 新档开场：加载页 → 序章翻页播片（FB-009）——

func _begin_intro() -> void:
	_intro_active = true
	_world.call("set_world_active", false)
	_loading_page.call("open")


func _on_loading_finished() -> void:
	if not _intro_active:
		return
	var slides := _build_prologue_slides()
	if slides.is_empty():
		_finish_intro()
		return
	_story.call("open_prologue", slides)


func _finish_intro() -> void:
	_intro_active = false
	_story.call("close")
	_world.call("set_world_active", true)
	_state = State.WORLD
	_fx.call("set_mode", "world")
	_hud.call("refresh")
	_show_start_hints()
	# 序章播片结束后接续章节正文中排队的节点
	_play_next_story()


func _on_tracker_changed() -> void:
	if _hud != null:
		_hud.call("refresh")


## 解析序章正文（texts/ch00.md）为翻页卡片：每个 ## 小节一张，标题取小节名。
func _build_prologue_slides() -> Array:
	var out: Array = []
	var ss: Variant = GameState.get("story_system")
	var text: String = ""
	if ss != null:
		text = str(ss.call("chapter_text", "ch00"))
	if text.strip_edges() == "" or text.strip_edges() == "（正文缺失）":
		return out
	var current_title := ""
	var current_lines: Array[String] = []
	var fallback_title := "序章·葫芦初醒"
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("## "):
			if current_title != "":
				out.append({"title": current_title, "text": "\n".join(current_lines).strip_edges()})
			current_title = line.lstrip("#").strip_edges()
			current_lines = []
		elif line.begins_with("# "):
			fallback_title = line.lstrip("#").strip_edges()
		elif line != "":
			current_lines.append(line)
	if current_title != "":
		out.append({"title": current_title, "text": "\n".join(current_lines).strip_edges()})
	if out.is_empty():
		out.append({"title": fallback_title, "text": text})
	return out


# ——————————————————————————————— CH1-12 章节正文演出 ———————————————————————————————

## 已播节点记录键（存 GameState.flags，随存档往返；读档后不重播）
const FLAG_CH1_PLAYED_NODES := "ch1_played_nodes"

## 解析 markdown：## 小节名 → 正文（去标题井号）；返回 小节名 → 正文拼接。
func _parse_markdown_sections(text: String) -> Dictionary:
	var sections: Dictionary = {}
	var current_title := ""
	var current_lines: Array[String] = []
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("## "):
			if current_title != "":
				sections[current_title] = "\n".join(current_lines).strip_edges()
			current_title = line.lstrip("#").strip_edges()
			current_lines = []
		elif line.begins_with("# "):
			continue
		elif line != "":
			current_lines.append(line)
	if current_title != "":
		sections[current_title] = "\n".join(current_lines).strip_edges()
	return sections


## 章节节点行（story_system.chapter_nodes）；找不到返回空字典。
func _node_row(chapter_id: String, node_id: String) -> Dictionary:
	var ss: Variant = GameState.get("story_system")
	if ss == null:
		return {}
	for row in ss.call("chapter_nodes", chapter_id):
		if str(row.get("node_id", "")) == node_id:
			return row
	return {}


## 按小节名后缀对齐节点标题（CSV title「村口醒来」↔ md「一、村口醒来」）；找不到返回空串。
func _section_title_for_node(sections: Dictionary, node_row: Dictionary) -> String:
	var node_title := str(node_row.get("title", ""))
	if node_title == "":
		return ""
	for sec in sections.keys():
		if str(sec).ends_with(node_title):
			return str(sec)
	return ""


## 节点对应翻页卡片：n1 前置「题记」卡片；正文缺失或缺小节返回空数组（不播空片）。
func _build_chapter_slides(chapter_id: String, node_id: String) -> Array:
	var out: Array = []
	var ss: Variant = GameState.get("story_system")
	var text: String = ""
	if ss != null:
		text = str(ss.call("chapter_text", chapter_id))
	if text.strip_edges() == "" or text.strip_edges() == "（正文缺失）":
		return out
	var sections := _parse_markdown_sections(text)
	if sections.is_empty():
		return out
	if node_id == "ch01-n1" and sections.has("题记"):
		out.append({"title": "题记", "text": sections["题记"]})
	var node_row := _node_row(chapter_id, node_id)
	if node_row.is_empty():
		return out
	var sec_title := _section_title_for_node(sections, node_row)
	if sec_title != "":
		out.append({"title": sec_title, "text": sections[sec_title]})
	return out


func _chapter_played_list() -> Array:
	var v: Variant = GameState.flags.get(FLAG_CH1_PLAYED_NODES, [])
	return v if v is Array else []


func _is_chapter_played(node_id: String) -> bool:
	return _chapter_played_list().has(node_id)


func _mark_chapter_played(node_id: String) -> void:
	var arr := _chapter_played_list()
	if not arr.has(node_id):
		arr.append(node_id)
	GameState.flags[FLAG_CH1_PLAYED_NODES] = arr


## 把节点位置对齐到目标节点：首节点就位后再推进，不跳首段；读档后 node_pos 随存档保留。
func _advance_story_node_to(chapter_id: String, node_id: String) -> void:
	var ss: Variant = GameState.get("story_system")
	if ss == null:
		return
	var nodes: Array = ss.call("chapter_nodes", chapter_id)
	if nodes.is_empty():
		return
	var target := -1
	for i in range(nodes.size()):
		if str(nodes[i].get("node_id", "")) == node_id:
			target = i
			break
	if target < 0:
		return
	var pos := clampi(int(ss.node_pos.get(chapter_id, 0)), 0, nodes.size() - 1)
	while pos < target:
		var res: Dictionary = ss.call("advance_node", chapter_id)
		if not bool(res.get("ok", false)):
			break
		pos = clampi(int(ss.node_pos.get(chapter_id, pos)), 0, nodes.size() - 1)


## 请求播放章节节点；已播过的直接忽略。headless / 开关关闭时只记状态与节点推进，不切状态、不阻塞。
func _request_chapter_node(chapter_id: String, node_id: String) -> void:
	if chapter_id == "" or node_id == "":
		return
	if _is_chapter_played(node_id):
		return
	_mark_chapter_played(node_id)
	_advance_story_node_to(chapter_id, node_id)
	if not story_playback_enabled:
		return
	_story_queue.append({"chapter_id": chapter_id, "node_id": node_id})
	# 延迟到当前帧信号分发结束后再开片，避免覆盖战斗收尾 / 世界状态回写
	call_deferred("_play_next_story")


## 队列空闲时播下一个节点；已有演出在播、overlay 未关或队列空则直接返回。
func _play_next_story() -> void:
	if _chapter_story_active or _story == null:
		return
	# 开场加载页 / 序章播片期间不抢播：队列留到 _finish_intro 后按顺序播（真机：n1 曾被压在加载页后面丢掉）
	if _intro_active or (_loading_page != null and bool(_loading_page.call("is_open"))):
		return
	if bool(_story.call("is_open")):
		return
	if _story_queue.is_empty():
		return
	# 仅世界态可切到剧情态；战斗/对话/面板/暂停等态留队列，不抢播、不丢条目。
	if _state != State.WORLD:
		return
	var entry: Dictionary = _story_queue.pop_front()
	var slides := _build_chapter_slides(str(entry.get("chapter_id", "")), str(entry.get("node_id", "")))
	if slides.is_empty():
		_play_next_story()
		return
	_cancel_drink()
	_chapter_story_active = true
	_state = State.STORY
	_world.call("set_world_active", false)
	_fx.call("set_mode", "panel")
	_story.call("open_prologue", slides)


## 章节正文演出结束：恢复世界输入 / HUD / 氛围，再播队列里的下一段。
func _finish_chapter_story() -> void:
	_chapter_story_active = false
	_story.call("close")
	_world.call("set_world_active", true)
	_state = State.WORLD
	_fx.call("set_mode", "world")
	_hud.call("set_intox_visible", true)
	_hud.call("refresh")
	_play_next_story()


func _on_chapter_night_bell() -> void:
	_request_chapter_node("ch01", "ch01-n3")


func _on_chapter_completed(chapter_id: String) -> void:
	if chapter_id == "ch01":
		_request_chapter_node("ch01", "ch01-n5")


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _on_continue_requested() -> void:
	if _state != State.MENU:
		return
	var slot: String = SaveManager.latest_slot()
	if slot == "" or not SaveManager.load_game(slot):
		return
	# 读档后首提示重新复位，按当前存档进度再决定是否展示。
	_first_battle_shown = false
	_first_panel_shown = false
	_first_wine_shown = false
	_apply_persisted_settings()
	_ensure_tracked_quest()
	_enter_world(false)
	_hud.call("show_toast", "已读取存档：%s" % slot, 3.0)


func _on_quit_requested() -> void:
	_on_quit_game()


func _on_quit_game() -> void:
	get_tree().quit()


# ——————————————————————————————— 大世界信号 ———————————————————————————————

func _on_interact_hint_changed(text: String) -> void:
	if _hud != null:
		_hud.call("set_interact_hint", text)


func _on_dialogue_requested(speaker: String, lines: Array) -> void:
	if _state != State.WORLD:
		return
	_cancel_drink()
	_state = State.DIALOGUE
	_world.call("set_world_active", false)
	_fx.call("set_mode", "dialogue")
	_hud.call("set_interact_hint", "")
	_hud.call("set_intox_visible", false)
	_dialogue.call("show_dialogue", speaker, lines)


func _on_dialogue_finished() -> void:
	if _state != State.DIALOGUE:
		return
	# 推动对话的最后一次按键（空格/F/左键）不应被同帧的玩家输入立刻消费成翻滚或普攻（QA-03）
	_state = State.WORLD
	await get_tree().process_frame
	await get_tree().process_frame
	if _state == State.WORLD:
		_resume_world()


func _on_rule_note_read(_rule_id: String, _title: String, _text: String) -> void:
	# 规则收录由 RuleManager / HUD 自动提示；这里只做一次数据刷新
	_hud.call("refresh")


func _on_shrine_used() -> void:
	if _state != State.WORLD:
		return
	SaveManager.save_game(SaveManager.AUTO_SLOT)
	YamiSystem.on_rest()
	# FB-030：土地庙台词由 world_area 按上香次数递进播报（第 4 次起沉默），此处不再叠旧 toast / 静态字幕条
	_hud.call("refresh")


## M4-1：木桩领取经验回执；升级则提示新等级/境界，封顶则提示等待突破。
func _on_dummy_exp_granted(amount: int, result: Dictionary) -> void:
	if _state != State.WORLD:
		return
	if bool(result.get("leveled", false)):
		_hud.call("show_toast", "历练木桩：经验 +%d（%s · %d 级 · %s 阶）" % [
			amount, GameState.realm, int(GameState.level), GameState.sub_stage()], 3.0)
	else:
		_hud.call("show_toast", "历练木桩：经验 +%d（%s 已达上限，等待突破）" % [amount, GameState.realm], 3.0)
	_hud.call("refresh")


## 饮酒：读 wines.csv 执行效果，并触发第一区 R1-03「别喝别吃村里的东西」的报应暗记。
func _on_drink_wine_requested(wine_id: String) -> void:
	if _state != State.WORLD:
		return
	var row: Dictionary = DataTables.get_row("wines", wine_id, "id")
	if row.is_empty():
		_hud.call("show_toast", "酒表里没有：%s" % wine_id, 2.5)
		return
	var wine_name: String = str(row.get("name", wine_id))
	var player: Node = _world.call("get_player")
	# 扣库存（优先上品）；无库存则不生效。品质透传到 WineEffects ctx.premium，上品效果 ×1.10
	var quality: String = GameState.consume_wine(wine_id)
	if quality == "":
		_hud.call("show_toast", "身上已无「%s」" % wine_name, 2.5)
		return
	# 十种酒数值与 buff 统一由 WineEffects 结算（回复/解毒/持续 buff/灼烧层数）
	var result: Dictionary = WineEffects.apply_wine_compat(wine_id, player, quality)
	if str(result.get("error", "")) != "":
		_hud.call("show_toast", str(result["error"]), 2.5)
		return
	_last_drink_result = result

	# 醉意（酒量属性在 GameState.add_intox 内自动折算；醉意增量不受品质影响）
	var intox_gain: float = DataTables.to_number(row.get("intox_gain", 0), 0.0)
	if intox_gain > 0.0:
		GameState.add_intox(intox_gain)

	GameState.flags["wines_drunk"] = int(GameState.flags.get("wines_drunk", 0)) + 1
	QuestManager.report_event("wine_drunk")
	var am := _audio()
	if am != null and am.has_method("play_sfx_id"):
		am.call("play_sfx_id", "sfx_battle_drink", -4.0)

	_hud.call("show_toast", "饮下「%s」：%s" % [wine_name, str(row.get("desc", ""))], 3.5)
	_hud.call("refresh")

	# 酒糟池的酒属“村里的东西”：饮用即触发 R1-03 判定，叠上报应暗记
	_report_wine_violation()
	# CH1-12：首次酒糟池饮酒 → 播 ch01-n4「池底前人酒」
	_request_chapter_node("ch01", "ch01-n4")


## 两条饮酒路径（酒池信号 / 快捷栏槽位）统一收口：R1-03 村里的东西入账暗记。
func _report_wine_violation() -> void:
	if RuleManager.report_violation(WINE_VIOLATION_RULE):
		if not _first_wine_shown:
			_first_wine_shown = true
			_hud.call("show_system_line", SYSTEM_LINE_WINE_RULE, 4.0)


# ——————————————————————————————— 快捷栏 1–4 喝酒动作（M3-2）———————————————————————————————

## 快捷栏饮酒入口（世界与战斗均可触发；战斗中同样走动作演出与打断判定）。
func try_drink_slot(slot: int) -> void:
	if _state != State.WORLD and _state != State.BATTLE:
		return
	if _drink_active:
		return  # 动作期间不可再次饮酒
	# 祟醒失控态：玩家不能控制，主动饮酒被拒绝（§3.5.9 行 283 / §8.3.3 行 1002）
	if _gm_in_frenzy():
		_hud.call("show_toast", "祟醒中，喝不了酒", 1.6)
		return
	var gate_player: Node = _current_player()
	if gate_player != null and gate_player.has_method("can_use_quick_slot") \
			and not bool(gate_player.call("can_use_quick_slot")):
		_hud.call("show_toast", "受击或破防喘气中，喝不了酒", 1.6)
		return
	if slot < 0 or slot >= GameState.WINE_SLOT_COUNT:
		return
	var wine_id: String = GameState.slot_wine_id(slot)
	if wine_id == "":
		_hud.call("show_toast", "这个槽位是空的", 1.6)
		return
	if GameState.slot_count(slot) <= 0:
		_hud.call("show_toast", "「%s」已饮尽" % _wine_name(wine_id), 1.6)
		return
	if GameState.slot_cooldown(slot) > 0.0:
		_hud.call("show_toast", "「%s」还在冷却" % _wine_name(wine_id), 1.6)
		return
	var player: Node = _current_player()
	if player == null:
		return
	_drink_active = true
	_drink_slot = slot
	_drink_wine_id = wine_id
	_drink_timer = DRINK_ACTION_TIME
	_drink_hp_at_start = _player_hp(player)
	_drink_interruptible = GameState.in_battle
	if player.has_method("set_input_enabled"):
		player.set_input_enabled(false)
	var am := _audio()
	if am != null and am.has_method("play_sfx_id"):
		am.call("play_sfx_id", "sfx_battle_wine_pour", -4.0)
	_hud.call("set_drink_action", true, _wine_name(wine_id), 1.0)


func _process(delta: float) -> void:
	if _state == State.WORLD:
		YamiSystem.tick(delta)
		YamiSystem.update_chase(_current_player(), delta)
		RuleManager.tick(delta)
		RuleManager.trigger_due()
	# 翻滚可打断饮酒（FB-029）：受击打断同口径，白喝不扣量，随后接翻滚
	if _drink_active and Input.is_action_just_pressed("dodge"):
		_interrupt_drink_by_dodge()
		return
	if not _drink_active:
		return
	# 暂停态兜底：进程树暂停时动作计时不走（进入暂停已在 _open_pause 取消动作）
	if get_tree().paused:
		return
	var player: Node = _current_player()
	if player == null or (player.has_method("is_dead") and bool(player.call("is_dead"))):
		_cancel_drink()
		return
	# 战斗中受击打断：生命下降即判白喝（§8.4）；世界中不受受击打断
	# 霸体期间受击不打断饮酒、不白喝（M3-3）
	var armored: bool = player.has_method("is_super_armor") and bool(player.call("is_super_armor"))
	if _drink_interruptible and not armored and _player_hp(player) < _drink_hp_at_start:
		_interrupt_drink()
		return
	_drink_timer -= delta
	var ratio: float = clampf(1.0 - _drink_timer / DRINK_ACTION_TIME, 0.0, 1.0)
	_hud.call("set_drink_action", true, _wine_name(_drink_wine_id), ratio)
	if _drink_timer <= 0.0:
		_finish_drink()


func _finish_drink() -> void:
	if not _drink_active:
		return
	var slot := _drink_slot
	var wine_id := _drink_wine_id
	var player: Node = _current_player()
	_drink_active = false
	_restore_player_input(player)
	_hud.call("set_drink_action", false, "", 0.0)
	if slot < 0 or wine_id == "":
		return
	# 先校验酒表行与效果类型，通过后才扣数量；校验失败不扣、不生效（P2-3）
	var validate_err: String = _validate_wine_row(wine_id)
	if validate_err != "":
		_hud.call("show_toast", validate_err, 2.5)
		return
	# 动作结束才结算（§8.4）：扣数量，效果统一走 WineEffects.apply_wine
	var quality: String = GameState.consume_slot_with_quality(slot)
	if quality == "":
		return
	_settle_slot_drink(wine_id, player, slot, quality)
	var am := _audio()
	if am != null and am.has_method("play_sfx_id"):
		am.call("play_sfx_id", "sfx_battle_drink", -4.0)


## 校验酒表行存在且 effect_type 非空；未知类型由 WineEffects.apply_wine 返回失败。
func _validate_wine_row(wine_id: String) -> String:
	var row: Dictionary = DataTables.get_row("wines", wine_id, "id")
	if row.is_empty():
		return "酒表里没有：%s" % wine_id
	if str(row.get("effect_type", "")) == "":
		return "酒效果类型未知：%s" % wine_id
	return ""


func _interrupt_drink() -> void:
	if not _drink_active:
		return
	var player: Node = _current_player()
	_drink_active = false
	_restore_player_input(player)
	_hud.call("set_drink_action", false, "", 0.0)
	# 白喝：酒不生效、不扣数量，记一次（§8.4）
	GameState.bump_wasted_drink()
	_hud.call("show_toast", "酒被打断，白喝了（%s）" % _wine_name(_drink_wine_id), 2.5)


## 翻滚打断饮酒（FB-029）：与受击打断同口径——白喝、不扣量、不生效；恢复输入后接翻滚。
func _interrupt_drink_by_dodge() -> void:
	var player: Node = _current_player()
	_interrupt_drink()
	if player != null and player.has_method("try_dodge"):
		player.call("try_dodge", Vector2.ZERO)


func _cancel_drink() -> void:
	if not _drink_active:
		return
	var player: Node = _current_player()
	_drink_active = false
	_restore_player_input(player)
	_hud.call("set_drink_action", false, "", 0.0)


func _restore_player_input(player: Node) -> void:
	if player != null and player.has_method("set_input_enabled"):
		var alive := true
		if player.has_method("is_dead"):
			alive = not bool(player.call("is_dead"))
		player.set_input_enabled(alive)


func _current_player() -> Node:
	if _state == State.BATTLE and _battle != null:
		return _battle.call("get_player")
	if _world != null:
		return _world.call("get_player")
	return null


func _gm() -> Node:
	return get_tree().root.get_node_or_null("GhostManager")


func _audio() -> Node:
	return get_tree().root.get_node_or_null("AudioManager")


func _world_area_id() -> String:
	if _world != null and "area_id" in _world:
		return str(_world.get("area_id"))
	return AREA_ID


## 读档/启动后把持久化的语言与音频设置落到 DataTables / AudioManager。
func _apply_persisted_settings() -> void:
	var lang := GameState.get_language()
	DataTables.set_locale(lang)
	var am := _audio()
	if am != null and am.has_method("apply_settings"):
		am.call("apply_settings")


func _gm_in_frenzy() -> bool:
	var gm := _gm()
	return gm != null and bool(gm.call("is_in_frenzy"))


func _player_hp(player: Node) -> int:
	if player == null:
		return 0
	var hp_v: Variant = player.get("hp")
	if hp_v == null:
		return 0
	return int(hp_v)


func _wine_name(wine_id: String) -> String:
	if wine_id == "":
		return ""
	var row: Dictionary = DataTables.get_row("wines", wine_id, "id")
	return str(row.get("name", wine_id))


## 饮酒结算：扣槽位数量 + WineEffects 统一结算（回复/解毒/buff/灼烧）+ 醉意 + 任务事件。
## 动作结束后才调用；被打断时不走这里（不扣数量、不生效）。
func _settle_slot_drink(wine_id: String, player: Node, slot: int, quality: String = "common") -> void:
	var row: Dictionary = DataTables.get_row("wines", wine_id, "id")
	if row.is_empty():
		_hud.call("show_toast", "酒表里没有：%s" % wine_id, 2.5)
		return
	var wine_name: String = str(row.get("name", wine_id))
	var result: Dictionary = WineEffects.apply_wine_compat(wine_id, player, quality)
	if str(result.get("error", "")) != "":
		_hud.call("show_toast", str(result["error"]), 2.5)
		return
	_last_drink_result = result
	var intox_gain: float = DataTables.to_number(row.get("intox_gain", 0), 0.0)
	if intox_gain > 0.0:
		GameState.add_intox(intox_gain)
	GameState.flags["wines_drunk"] = int(GameState.flags.get("wines_drunk", 0)) + 1
	QuestManager.report_event("wine_drunk")
	# 槽位冷却：v13 表无逐酒冷却字段，默认 0（计划书未给逐酒冷却）
	var cd: float = DataTables.to_number(row.get("cooldown", 0), 0.0)
	if cd > 0.0 and slot >= 0:
		GameState.set_slot_cooldown(slot, cd)
	_hud.call("show_toast", "饮下「%s」：%s" % [wine_name, str(row.get("desc", ""))], 3.5)
	_hud.call("refresh")
	# 与酒池路径统一收口：R1-03 村里的东西饮酒入账报应暗记（P1-②）
	_report_wine_violation()


# ——————————————————————————————— 战斗 ———————————————————————————————

## 胜利结算提示文案：经验 / 浮生钱 / 掉落逐项列出；为 0 的项不显示（FB-023）。
func _victory_settlement_text(result: Dictionary) -> String:
	var parts: Array[String] = []
	var exp := DataTables.to_int(result.get("exp", 0), 0)
	var money := DataTables.to_int(result.get("money", 0), 0)
	if exp > 0:
		parts.append("经验 +%d" % exp)
	if money > 0:
		parts.append("浮生钱 +%d" % money)
	var drop_id := str(result.get("drop_item", ""))
	if drop_id != "":
		var drop_row := DataTables.get_row("loot", drop_id, "id")
		var drop_name := str(drop_row.get("name", drop_id)) if not drop_row.is_empty() else drop_id
		parts.append("掉落：%s" % drop_name)
	if parts.is_empty():
		return "战斗胜利"
	return "战斗胜利（%s）" % "、".join(parts)


func _on_battle_requested(config: Dictionary) -> void:
	if _state != State.WORLD:
		return
	# 跨状态切换：取消进行中的饮酒动作，避免旧玩家基线/输入锁残留（P1-2）
	_cancel_drink()
	_battle_config = config.duplicate(true)
	YamiSystem.on_battle_entered(_battle_config)
	_state = State.BATTLE
	_world.call("set_world_active", false)
	_world.visible = false
	_fx.call("set_mode", "battle")
	_hud.call("set_interact_hint", "")
	GameState.in_battle = true
	var am := _audio()
	if am != null and am.has_method("play_cue"):
		var is_boss: bool = str(_battle_config.get("boss", "")).strip_edges() != ""
		var cue := "boss"
		var battle_idx: int = int(GameState.flags.get("battle_count", 0))
		if is_boss:
			var aid := str(_battle_config.get("area_id", _world_area_id()))
			var boss_cue := "boss_" + aid
			if am.call("cue_keys").has(boss_cue):
				cue = boss_cue
		else:
			cue = "battle_normal_b" if battle_idx % 2 == 1 else "battle_normal"
		GameState.flags["battle_count"] = battle_idx + 1
		am.call("play_cue", cue)
	if not _first_battle_shown:
		_first_battle_shown = true
		_hud.call("show_system_line", SYSTEM_LINE_FIRST_BATTLE, 4.0)
	_battle.call("start_battle", _battle_config)


func _on_battle_finished(result: Dictionary) -> void:
	if _state != State.BATTLE:
		return
	_cancel_drink()
	GameState.in_battle = false
	# M4-4：战斗结算（胜 / 负均解除）后解除突破失败冷却
	GameState.clear_breakthrough_cooldown()
	# 跨战复位：压祟句标记每场 Boss 一次，换场/重开清掉（§3.5.10 行 261 / §8.3.4 行 1004）
	GhostManager.reset_battle_marks()
	var victory: bool = bool(result.get("victory", false))
	_world.visible = true
	_world.call("on_battle_finished", result)
	if victory:
		# M5：主祟战胜利后封坛写档（普通遭遇 boss 位为空，不封坛）。
		# b7 封坛闭环：回执带 sealed 标记时，仅核心破碎封坛成功才写封档；无标记的旧 Boss 沿用胜利即封坛。
		if str(_battle_config.get("boss", "")) != "":
			var should_seal := true
			if result.has("sealed"):
				should_seal = bool(result.get("sealed", false))
			if should_seal:
				_world.call("seal_current_boss")
		_hud.call("show_toast", _victory_settlement_text(result), 3.5)
	else:
		# 失败：回世界并把玩家放回出生点（生命剩三成由 BattleManager 写回）
		var player: Node = _world.call("get_player")
		if player != null and player.has_method("reset_state"):
			player.call("reset_state", _spawn_position())
		_hud.call("show_system_line", SYSTEM_LINE_DEFEAT, 3.5)
	_state = State.WORLD
	_world.call("set_world_active", true)
	var am := _audio()
	if am != null and am.has_method("play_cue"):
		am.call("play_cue", am.call("cue_for_area", _world_area_id(), false))
	_fx.call("set_mode", "world")
	_hud.call("set_intox_visible", true)
	_hud.call("refresh")
	YamiSystem.on_area_changed()
	SaveManager.save_game(SaveManager.AUTO_SLOT)


# ============================================================ v1.11 雅咪彩蛋

func _on_yami_toast(text: String, dur: float) -> void:
	if _hud != null:
		_hud.call("show_toast", text, dur)


func _on_yami_achievement(ach_id: String) -> void:
	var key := "ach.ya_mimi.hello.name" if ach_id == "ACH_YA_MIMI_HELLO" else "ach.ya_mimi.ignore.name"
	var name := DataTables.t(key, ach_id)
	var am := _audio()
	if am != null and am.has_method("play_sfx_id"):
		am.call("play_sfx_id", "sfx_ui_achievement", -4.0)
	if _hud != null:
		_hud.call("show_toast", "成就解锁：%s" % name, 3.0)


## 记仇一击：中止战斗 → 黑屏配文 1.2 秒 → 回出生点重置 Boss 房；不扣道具/钱/经验/次数。
func _on_revenge_kill() -> void:
	if _state != State.BATTLE:
		return
	_battle.call("abort_battle")
	_show_black_overlay(DataTables.t("npc.ya_mimi.revenge_text", "某处神秘黑暗势力终于动手了"))
	await get_tree().create_timer(1.2).timeout
	_hide_black_overlay()
	_respawn_at_spawn()
	_state = State.WORLD
	_world.call("set_world_active", true)
	_fx.call("set_mode", "world")
	_hud.call("set_intox_visible", true)
	_hud.call("refresh")


## 无视分支：翻脸特写后黑屏配文 1.5 秒 → 回出生点；玩家立即恢复操作。
func _on_ignore_resolved() -> void:
	if _state != State.WORLD:
		return
	_show_black_overlay(DataTables.t("npc.ya_mimi.ignore_text", "你惹到了某处神秘黑暗势力并被狠狠记仇了"))
	await get_tree().create_timer(1.5).timeout
	_hide_black_overlay()
	_respawn_at_spawn()
	_hud.call("refresh")


func _respawn_at_spawn() -> void:
	var player: Node = _world.call("get_player")
	if player != null and player.has_method("reset_state"):
		player.call("reset_state", _spawn_position(), false)


func _show_black_overlay(text: String) -> void:
	_ensure_black_overlay()
	_black_label.text = text
	_black_overlay.visible = true


func _hide_black_overlay() -> void:
	if _black_overlay != null:
		_black_overlay.visible = false


func _ensure_black_overlay() -> void:
	if _black_overlay != null:
		return
	_black_overlay = CanvasLayer.new()
	_black_overlay.name = "BlackOverlay"
	_black_overlay.layer = 20
	add_child(_black_overlay)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.color = Color(0.02, 0.02, 0.02, 0.98)
	_black_overlay.add_child(rect)
	_black_label = Label.new()
	_black_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_black_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_black_label.add_theme_font_size_override("font_size", 30)
	_black_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80))
	_black_overlay.add_child(_black_label)


func _spawn_position() -> Vector2:
	var aid: String = GameState.current_area_id()
	var row: Dictionary = DataTables.get_row("areas", aid, "area_id")
	if row.is_empty():
		row = DataTables.get_row("areas", AREA_ID, "area_id")
	return Vector2(
		DataTables.to_number(row.get("spawn_x", 700), 700.0),
		DataTables.to_number(row.get("spawn_y", 1100), 1100.0)
	)


# ——————————————————————————————— 任务 / 规则事件 ———————————————————————————————

func _on_quest_completed(quest_id: String) -> void:
	var row: Dictionary = DataTables.get_row("quests", quest_id, "id")
	if row.is_empty():
		row = DataTables.get_row("sidequests", quest_id, "id")
	var title: String = str(row.get("title", quest_id))
	var reward: Dictionary = QuestManager.claim_reward(quest_id)
	var reward_text: String = ""
	if bool(reward.get("ok", false)):
		var parsed: Dictionary = reward.get("reward", {})
		var parts: Array = []
		if int(parsed.get("money", 0)) > 0:
			parts.append("浮生钱 +%d" % int(parsed["money"]))
		if int(parsed.get("exp", 0)) > 0:
			parts.append("经验 +%d" % int(parsed["exp"]))
		for text in parsed.get("texts", []):
			if str(text) != "":
				parts.append(str(text))
		reward_text = "（奖励：%s）" % "、".join(parts) if not parts.is_empty() else ""
	_hud.call("show_toast", "任务完成：%s%s" % [title, reward_text], 3.5)
	if quest_id == FIRST_QUEST_ID:
		# 本场战斗的 battle_won 事件会先于新任务生效不被计入（QA-05）：延后到本帧结束再接取
		call_deferred("_accept_second_quest")


func _accept_second_quest() -> void:
	if QuestManager.accept(SECOND_QUEST_ID):
		_hud.call("show_toast", "接到新任务：阿寿捉迷藏", 3.0)


func _on_mark_added(rule_id: String, _due_sec: float) -> void:
	if _state == State.WORLD or _state == State.BATTLE:
		var row: Dictionary = DataTables.get_row("rules", rule_id, "rule_id")
		var text: String = str(row.get("text", rule_id))
		_hud.call("show_system_line", "……该来的来了。规矩犯了：%s" % text, 3.5)
	_hud.call("refresh")


func _on_marks_cleared() -> void:
	# 土地庙消账（含已爆发的失魂态）：刷新 HUD 角标；灰屏/倍率由 RuleManager 状态驱动
	_hud.call("refresh")


func _ensure_tracked_quest() -> void:
	# 追踪条目由 QuestManager.get_tracker_text 按首个进行中任务派生，读档后无需手动指定。
	pass


# ——————————————————————————————— 暂停菜单 ———————————————————————————————

func _open_pause() -> void:
	if _state != State.WORLD:
		return
	# 暂停即取消饮酒动作：不扣量、不生效、不记白喝；恢复后需重新按键（P1-1）
	_cancel_drink()
	_state = State.PAUSE
	_world.call("set_world_active", false)
	_fx.call("set_mode", "pause")
	_hud.call("set_dimmed", true)
	_hud.call("set_interact_hint", "")
	get_tree().paused = true
	_pause.call("open")


func _close_pause() -> void:
	if _state != State.PAUSE:
		return
	get_tree().paused = false
	_pause.call("close")
	_hud.call("set_dimmed", false)
	_resume_world()


func _on_resume_requested() -> void:
	_close_pause()


func _on_story_requested() -> void:
	if _state != State.PAUSE:
		return
	_state = State.STORY
	_story.call("open")


func _on_story_closed() -> void:
	# CH1-12：章节正文演出结束，恢复世界并续播队列
	if _chapter_story_active:
		_finish_chapter_story()
		return
	# 序章播片结束：回到可操作世界（FB-009）
	# StoryOverlay._finish_prologue 先复位 _prologue_mode 再发 story_closed，真机翻完/跳过序章时 is_prologue() 已是 false，
	# 所以同时判 _intro_active（真机回归：否则序章播完停在 _intro_active=true、世界不恢复操作）
	if _intro_active or bool(_story.call("is_prologue")):
		_finish_intro()
		return
	if _state != State.STORY:
		return
	_story.call("close")
	# 回到暂停菜单，不直接恢复世界
	_state = State.PAUSE


func _on_saved(slot: String) -> void:
	_hud.call("show_toast", "已存档：%s" % slot, 2.5)


func _on_loaded(slot: String) -> void:
	if _state != State.PAUSE:
		return
	get_tree().paused = false
	_pause.call("close")
	_hud.call("set_dimmed", false)
	_hud.call("set_intox_visible", true)
	# 读档后首提示重新复位，按当前存档进度再决定是否展示。
	_first_battle_shown = false
	_first_panel_shown = false
	_first_wine_shown = false
	# 读档后把玩家放回出生点，并按 GameState 重新同步生命/灵力
	_world.call("reset_world")
	_apply_persisted_settings()
	YamiSystem.on_reload()
	_ensure_tracked_quest()
	_state = State.WORLD
	_world.call("set_world_active", true)
	_fx.call("set_mode", "world")
	_hud.call("refresh")
	_hud.call("show_toast", "已读取存档：%s" % slot, 3.0)


func _on_quit_to_title() -> void:
	get_tree().paused = false
	_enter_menu()


# ——————————————————————————————— 输入（Tab / Esc / M）———————————————————————————————

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	# 已被上层（剧情回望/对话等）处理的事件不再路由，避免重复开关
	if get_viewport() != null and get_viewport().is_input_handled():
		return
	if not key_event.pressed or key_event.echo:
		return
	var is_tab: bool = key_event.is_action_pressed("system_panel") or key_event.keycode == KEY_TAB or key_event.physical_keycode == KEY_TAB
	var is_esc: bool = key_event.is_action_pressed("pause") or key_event.keycode == KEY_ESCAPE or key_event.physical_keycode == KEY_ESCAPE
	var is_map: bool = key_event.is_action_pressed("map") or key_event.keycode == KEY_M or key_event.physical_keycode == KEY_M
	for i in range(SLOT_KEY_ACTIONS.size()):
		if key_event.is_action_pressed(SLOT_KEY_ACTIONS[i]):
			try_drink_slot(i)
			get_viewport().set_input_as_handled()
			return
	if is_tab:
		_handle_tab()
		get_viewport().set_input_as_handled()
	elif is_esc:
		_handle_escape()
		get_viewport().set_input_as_handled()
	elif is_map:
		if _state == State.WORLD:
			_open_region()


func _handle_tab() -> void:
	if _state == State.WORLD:
		_open_panel()
	elif _state == State.PANEL:
		_close_panel()


func _handle_escape() -> void:
	match _state:
		State.WORLD:
			_open_pause()
		State.PANEL:
			_close_panel()
		State.BREW:
			_close_brew()
		State.MINIGAME:
			_close_minigame()
		State.REGION:
			_close_region()
		State.DIALOGUE:
			# 关闭对话（不触发 dialogue_finished，由这里恢复世界）
			_dialogue.call("hide_box")
			_on_dialogue_finished()
		State.PAUSE:
			_close_pause()
		State.STORY:
			# Esc 由剧情回望层自行处理，这里不重复关闭
			pass
		_:
			pass


func _open_panel() -> void:
	if _state != State.WORLD:
		return
	_cancel_drink()
	_state = State.PANEL
	_world.call("set_world_active", false)
	_fx.call("set_mode", "panel")
	_hud.call("set_dimmed", true)
	_hud.call("set_interact_hint", "")
	_panel.call("open")
	if not _first_panel_shown:
		_first_panel_shown = true
		_hud.call("show_toast", "系统面板：Tab 关闭 · 底部七页签可切换", 2.5)


func _close_panel() -> void:
	if _state != State.PANEL:
		return
	_panel.call("close")
	_hud.call("set_dimmed", false)
	_resume_world()


# ——————————————————————————————— M3c 酿酒面板 ———————————————————————————————

func _on_brew_requested() -> void:
	if _state != State.WORLD:
		return
	_open_brew()


func _open_brew() -> void:
	if _state != State.WORLD:
		return
	_cancel_drink()
	_state = State.BREW
	_world.call("set_world_active", false)
	_fx.call("set_mode", "panel")
	_hud.call("set_dimmed", true)
	_hud.call("set_interact_hint", "")
	_brew_panel.call("open_panel")


func _close_brew() -> void:
	if _state != State.BREW:
		return
	_state = State.WORLD
	_brew_panel.call("close_panel")
	_hud.call("set_dimmed", false)
	_resume_world()


# ——————————————————————————————— M5-S5 副玩法面板 ———————————————————————————————

func _on_minigame_requested(kind: String = "fishing") -> void:
	# 世界点位直接进；系统面板内点入口先关面板再进（参照酿酒面板流程），其余状态互斥拦截
	if _state == State.PANEL:
		_close_panel()
	elif _state != State.WORLD:
		return
	_open_minigame(kind)


func _open_minigame(kind: String) -> void:
	if _state != State.WORLD:
		return
	_cancel_drink()
	_state = State.MINIGAME
	_world.call("set_world_active", false)
	_fx.call("set_mode", "panel")
	_hud.call("set_dimmed", true)
	_hud.call("set_interact_hint", "")
	if GameState.minigame_hub != null:
		_minigame_panel.setup(GameState.minigame_hub)
	_minigame_panel.call("open_panel", kind)


func _close_minigame() -> void:
	if _state != State.MINIGAME:
		return
	_state = State.WORLD
	_minigame_panel.call("close_panel")
	_hud.call("set_dimmed", false)
	_resume_world()


# ——————————————————————————————— M5 区域面板 / 区域切换 ———————————————————————————————

func _open_region() -> void:
	if _state != State.WORLD:
		return
	_cancel_drink()
	_state = State.REGION
	_world.call("set_world_active", false)
	_fx.call("set_mode", "panel")
	_hud.call("set_dimmed", true)
	_hud.call("set_interact_hint", "")
	_region_panel.call("open")


func _close_region() -> void:
	if _state != State.REGION:
		return
	_region_panel.call("close")
	_hud.call("set_dimmed", false)
	_resume_world()


func _on_region_panel_closed() -> void:
	if _state == State.REGION and bool(_region_panel.call("is_open")):
		_close_region()


## 面板选中区域：世界侧校验区域表存在后切换；未开放/缺行回提示并留在本世界。
func _on_region_selected(area_id: String) -> void:
	if _state != State.REGION:
		return
	if _world == null:
		return
	# Demo 闸门：集合外区域拒绝切入（区域面板已禁用，这里兜底）。
	if not GameState.is_demo_area_open(area_id):
		_hud.call("show_toast", "该区域尚未开放", 2.0)
		return
	if bool(_world.call("switch_area", area_id)):
		GameState.set_current_area(area_id)
		_region_panel.call("refresh")
		_hud.call("refresh")
		SaveManager.save_game(SaveManager.AUTO_SLOT)
		_hud.call("show_toast", "已前往：%s" % area_id, 2.5)
	else:
		_hud.call("show_toast", "该区域尚未开放", 2.0)


## 供外部/测试切换区域；成功返回 true。
func _switch_area(area_id: String) -> bool:
	if _world == null:
		return false
	var ok: bool = bool(_world.call("switch_area", area_id))
	if ok:
		GameState.set_current_area(area_id)
		_hud.call("refresh")
		SaveManager.save_game(SaveManager.AUTO_SLOT)
	return ok
