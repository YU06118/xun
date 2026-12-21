## 《醺》v1.11 彩蛋系统：一只传说中的雅咪（npc_ya_mimi）
## 职责：配置读取、状态读写（挂 GameState.easter_egg.ya_mimi）、随机刷新与冷却/事件锁、
## 哈喽/无视分支结算、雅咪护盾、记仇一击判定。
## 表现层（猫节点 / 对话框 / 黑屏配文）由本系统持有并按钩子驱动；业务只经信号与 Main 交互。
## 测试可注入 RNG 与时间：set_rng() / tick(seconds)；无保底字段。

extends Node

signal cat_spawned(pos: Vector2, coat: String)
signal cat_despawned()
signal dialogue_opened()
signal dialogue_closed()
signal shield_consumed()
signal achievement_unlocked(achievement_id: String)
signal revenge_kill_triggered()
signal toast(text: String, duration: float)
## 无视分支结算完成（由 Main 播黑屏配文并传送回出生点）。
signal ignore_resolved()

const CAT_SCRIPT := preload("res://scripts/systems/ya_mimi_cat.gd")
const DIALOGUE_SCRIPT := preload("res://scripts/systems/ya_mimi_dialogue.gd")

const POOP_ITEM := "item_ya_mimi_poop"
const ACH_HELLO := "ACH_YA_MIMI_HELLO"
const ACH_IGNORE := "ACH_YA_MIMI_IGNORE"

## 靠近触发对话的半径（世界坐标）。
const TRIGGER_RADIUS := 110.0
## 哈喽结算后雅咪停留时长（秒）。
const LINGER_AFTER_HELLO := 2.0

# ---- 配置（读 data/events/ya_mimi_config.json；缺失回落脚本默认）----
var _config: Dictionary = {
	"spawn_rate": 0.03,
	"explore_check_interval_sec": 90.0,
	"check_cooldown_sec": 60.0,
	"spawn_scope": "current_region_safe_points",
	"hello_shield_milestones": [26, 51],
	"ignore_poop_milestones": [10, 30, 60, 100],
	"ignore_achievement_milestone": 100,
	"boss_kill_rate_per_100": 0.01,
	"shield_cap": 2,
	"coat_pool": ["orange", "tortoiseshell", "tabby", "calico", "white", "black"],
}

# ---- 运行态（不随存档往返）----
var _world: Node = null
var _cat: Node2D = null
var _dialogue: CanvasLayer = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _check_lock: bool = false
var _cooldown_timer: float = 0.0
var _explore_timer: float = 0.0
var _last_coat: String = ""
var _revenge_armed: bool = false
var _linger_timer: float = 0.0
var _dialogue_open: bool = false
## 测试/探针强制开关：true 时下次检查必刷新（不写保底配置字段）。
var force_spawn: bool = false
## 测试注入掷点：>=0 时替代 RNG 掷点（成功路径传 0.0，失败路径传 0.99）。
var forced_roll: float = -1.0


func _ready() -> void:
	_load_config()
	_rng.randomize()


## ---- 配置 ----

func _load_config() -> void:
	var path := "res://data/events/ya_mimi_config.json"
	if not FileAccess.file_exists(path):
		return
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		return
	var text := fa.get_as_text()
	fa.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		for k in parsed:
			_config[k] = parsed[k]


func config() -> Dictionary:
	return _config.duplicate(true)


## ---- RNG / 时间注入 ----

func set_rng(rng: RandomNumberGenerator) -> void:
	if rng != null:
		_rng = rng


func seed_rng(seed: int) -> void:
	_rng.seed = seed


## ---- 状态读写（GameState.easter_egg.ya_mimi，坏类型容错）----

func _ym() -> Dictionary:
	return GameState.ya_mimi_node()


func hellos() -> int:
	return int(_ym().get("ya_mimi_hellos", 0))


func ignores() -> int:
	return int(_ym().get("ya_mimi_ignores", 0))


func shields() -> int:
	return int(_ym().get("ya_mimi_shields", 0))


func claimed_rewards() -> Array:
	return _ym().get("ya_mimi_claimed_rewards", [])


func start_met() -> bool:
	return bool(_ym().get("ya_mimi_start_met", false))


func _set_hellos(n: int) -> void:
	_ym()["ya_mimi_hellos"] = clampi(n, 0, 999999)


func _set_ignores(n: int) -> void:
	_ym()["ya_mimi_ignores"] = clampi(n, 0, 999999)


func _set_shields(n: int) -> void:
	var cap := int(_config.get("shield_cap", 2))
	_ym()["ya_mimi_shields"] = clampi(n, 0, cap)


func _mark_claimed(key: String) -> void:
	var arr: Array = claimed_rewards()
	if not arr.has(key):
		arr.append(key)
		_ym()["ya_mimi_claimed_rewards"] = arr.duplicate()


func _is_claimed(key: String) -> bool:
	return claimed_rewards().has(key)


## ---- 世界绑定与钩子 ----

## Main 进入世界后调用：绑定世界节点，建好猫节点与对话框层。
func bind_world(world: Node) -> void:
	_world = world
	if _cat == null:
		_cat = CAT_SCRIPT.new() as Node2D
		_cat.name = "YaMimi"
		_cat.visible = false
	if _cat.get_parent() == null and _world != null:
		_world.add_child(_cat)
	if _dialogue == null:
		_dialogue = DIALOGUE_SCRIPT.new() as CanvasLayer
		_dialogue.name = "YaMimiDialogue"
		_dialogue.layer = 6
		_dialogue.visible = false
		_dialogue.choice_made.connect(_on_choice)
	if _dialogue.get_parent() == null and _world != null:
		_world.add_child(_dialogue)


## 新档开场到达初始复活点：必遇一次（优先级高于 3%），只触发一次。
func on_world_entered(fresh_game: bool) -> void:
	_cooldown_timer = 0.0
	_explore_timer = 0.0
	if fresh_game and not start_met():
		_ym()["ya_mimi_start_met"] = true
		_spawn_cat(true)
		return
	run_check()


## 读档 / 复活 / 切换区域 / 休整：各触发一次检查。
func on_reload() -> void:
	run_check()


func on_rest() -> void:
	run_check()


func on_area_changed() -> void:
	_despawn_cat()
	run_check()


## 探索中周期检查；同时推进冷却计时。
func tick(delta: float) -> void:
	if _cat != null and _cat.visible:
		if _linger_timer > 0.0:
			_linger_timer -= delta
			if _linger_timer <= 0.0:
				_despawn_cat()
	_explore_timer += delta
	_cooldown_timer += delta
	var interval := float(_config.get("explore_check_interval_sec", 90.0))
	if _explore_timer >= interval:
		_explore_timer = 0.0
		run_check()


## 刷新检查：事件锁 + 60 秒冷却 + 3% 概率（无保底）。
func run_check(force: bool = false) -> void:
	if _check_lock:
		return
	if _cat != null and _cat.visible:
		return
	var cooldown := float(_config.get("check_cooldown_sec", 60.0))
	if _cooldown_timer < cooldown:
		return
	_check_lock = true
	_cooldown_timer = 0.0
	var roll := forced_roll if forced_roll >= 0.0 else _rng.randf()
	var will_spawn := force or force_spawn or roll < float(_config.get("spawn_rate", 0.03))
	if will_spawn:
		_spawn_cat(false)
	_check_lock = false


## ---- 刷新生成 ----

func _spawn_cat(forced_first: bool) -> void:
	if _world == null:
		return
	var point := _pick_safe_point()
	var coat: String = "tortoiseshell"
	if not forced_first:
		var pool: Array = _config.get("coat_pool", [])
		if not pool.is_empty():
			var choices: Array = []
			for c in pool:
				if str(c) != _last_coat:
					choices.append(c)
			if choices.is_empty():
				choices = pool
			coat = str(choices[_rng.randi_range(0, choices.size() - 1)])
	_last_coat = coat
	if _cat == null:
		return
	_cat.position = point
	_cat.set("coat", coat)
	_cat.set("expression", "idle")
	_cat.visible = true
	cat_spawned.emit(point, coat)


func _despawn_cat() -> void:
	if _cat != null and _cat.visible:
		_cat.visible = false
		cat_despawned.emit()
	if _dialogue != null and _dialogue_open:
		_close_dialogue()


## 从当前区域合法安全点抽取；委托世界提供候选，排除 Boss 房/强制战/规则锁/不可达点。
func _pick_safe_point() -> Vector2:
	var pts: Array = []
	if _world != null and _world.has_method("get_ya_mimi_safe_points"):
		pts = _world.call("get_ya_mimi_safe_points")
	if pts.is_empty():
		return Vector2(700.0, 1100.0)
	return pts[_rng.randi_range(0, pts.size() - 1)]


## ---- 对话框 ----

func open_dialogue() -> void:
	if _dialogue == null or _world == null:
		return
	_dialogue_open = true
	_world.call("set_world_active", false)
	_dialogue.set("coat", _cat.get("coat") if _cat != null else "tortoiseshell")
	_dialogue.set("expression", "idle")
	_dialogue.call("open")
	dialogue_opened.emit()


func _close_dialogue() -> void:
	_dialogue_open = false
	if _dialogue != null:
		_dialogue.call("close")
	if _world != null:
		_world.call("set_world_active", true)
	dialogue_closed.emit()


## 靠近检测（由 Main 每帧转发）。
func update_proximity(player: Node) -> void:
	if player == null or _cat == null or not _cat.visible or _dialogue_open:
		return
	if _world == null or not bool(_world.get("_world_active")):
		return
	var p: Vector2 = player.global_position
	if p.distance_to(_cat.position) <= TRIGGER_RADIUS:
		open_dialogue()


## ---- 选择结算 ----

func _on_choice(hello: bool) -> void:
	if hello:
		_set_hellos(hellos() + 1)
		# 首次哈喽解锁成就
		if GameState.unlock_achievement(ACH_HELLO):
			achievement_unlocked.emit(ACH_HELLO)
		# 26 / 51 各 1 枚护盾（防重、上限 2 不回溢）
		for m in _config.get("hello_shield_milestones", []):
			var key := "hello_%d" % int(m)
			if hellos() == int(m) and not _is_claimed(key):
				_mark_claimed(key)
				_set_shields(shields() + 1)
		if _cat != null:
			_cat.set("expression", "happy")
		_close_dialogue()
		_linger_timer = LINGER_AFTER_HELLO
	else:
		_set_ignores(ignores() + 1)
		# 10 / 30 / 60 / 100 各 1 个大便（防重）
		for m in _config.get("ignore_poop_milestones", []):
			var key := "ignore_%d" % int(m)
			if ignores() == int(m) and not _is_claimed(key):
				_mark_claimed(key)
				GameState.add_misc(POOP_ITEM, 1)
		# 100 次解锁成就
		if ignores() >= int(_config.get("ignore_achievement_milestone", 100)):
			if GameState.unlock_achievement(ACH_IGNORE):
				achievement_unlocked.emit(ACH_IGNORE)
		# 翻脸特写 → 黑屏配文 → 传送回初始复活点；由 Main 按演出回调收尾
		if _cat != null:
			_cat.set("expression", "angry")
		_close_dialogue()
		ignore_resolved.emit()


## ---- 护盾与记仇（战斗链路）----

## 记仇斩杀概率：P=min(1, floor(N/100)*boss_kill_rate_per_100)。
func revenge_probability(n: int) -> float:
	var rate := float(_config.get("boss_kill_rate_per_100", 0.01))
	return minf(1.0, floor(float(n) / 100.0) * rate)


## 进入 Boss 房：若无视 ≥100，按公式掷一次；本场最多一次。普通小怪不判定。
func on_battle_entered(config: Dictionary) -> void:
	_revenge_armed = false
	var boss_id := str(config.get("boss", "")).strip_edges()
	if boss_id == "":
		return
	if ignores() < int(_config.get("ignore_achievement_milestone", 100)):
		return
	var roll := forced_roll if forced_roll >= 0.0 else _rng.randf()
	if roll < revenge_probability(ignores()):
		_revenge_armed = true


## Boss 第一次成功命中：若已武装则直接斩杀（无视护盾/减伤/无敌帧/归魂符）。
## 返回 {revenge: bool}；其余命中先尝试消耗护盾。
## 仅敌方直接命中走这里；DOT 跳数/环境/陷阱/坠落/规则杀/剧情杀不经此链路。
func notify_enemy_hit(is_boss: bool) -> Dictionary:
	if _revenge_armed and is_boss:
		_revenge_armed = false
		revenge_kill_triggered.emit()
		return {"revenge": true}
	if shields() > 0:
		_set_shields(shields() - 1)
		shield_consumed.emit()
		_play_shield_sfx()
		return {"blocked": true}
	return {}


func is_revenge_armed() -> bool:
	return _revenge_armed


func consume_shield() -> bool:
	if shields() <= 0:
		return false
	_set_shields(shields() - 1)
	shield_consumed.emit()
	_play_shield_sfx()
	return true


func _play_shield_sfx() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if am.has_method("play_sfx"):
		am.call("play_sfx", "res://assets/audio/sfx/ya_mimi_shield.wav", 0.0)


## ---- 测试/探针读取 ----

func get_state() -> Dictionary:
	return {
		"hellos": hellos(),
		"ignores": ignores(),
		"shields": shields(),
		"claimed_rewards": claimed_rewards().duplicate(),
		"start_met": start_met(),
		"cat_active": _cat != null and _cat.visible,
		"revenge_armed": _revenge_armed,
	}


func is_cat_active() -> bool:
	return _cat != null and _cat.visible


func is_dialogue_open() -> bool:
	return _dialogue_open
