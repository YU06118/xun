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

## 主动跟随：接触半径（主角 14 + 猫 8 + 2 容差）、分段速度、出生缓冲、顶撞前摇、瞬移与卡住兜底。
const CONTACT_RADIUS := 24.0
const CHASE_SPEED_FAR := 260.0
const CHASE_SPEED_MID := 180.0
const CHASE_SPEED_NEAR := 90.0
## 距离 > 160 用远距速度；48–160 用中距速度；< 48 用近距速度减速靠上。
const CHASE_FAR_DIST := 160.0
const CHASE_NEAR_DIST := 48.0
const SPAWN_BUFFER := 0.35
const BUMP_DURATION := 0.15
const TELEPORT_DISTANCE := 420.0
const TELEPORT_BEHIND_OFFSET := 36.0
const TELEPORT_COOLDOWN := 3.0
const STUCK_TIME := 1.2
const STUCK_MIN_MOVE := 8.0
## 状态机：SPAWN（显形）→ CHASE（追主角）→ BUMP（顶撞）→ DIALOGUE（原对话）→ LINGER / DESPAWN。
const CHASE_STATE_IDLE := "idle"
const CHASE_STATE_SPAWN := "spawn"
const CHASE_STATE_CHASE := "chase"
const CHASE_STATE_BUMP := "bump"
const CHASE_STATE_DIALOGUE := "dialogue"
const CHASE_STATE_LINGER := "linger"
const CHASE_STATE_IGNORE := "ignore"
const CHASE_STATE_DESPAWN := "despawn"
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
# ---- 追逐状态机运行态（每次刷新重置）----
var _chase_state: String = CHASE_STATE_IDLE
var _spawn_buffer_timer: float = 0.0
var _bump_timer: float = 0.0
var _teleport_cooldown_timer: float = 0.0
var _stuck_timer: float = 0.0
var _stuck_anchor: Vector2 = Vector2.ZERO
var _contact_done: bool = false
var _ignore_flow: bool = false
## 猫刷新时所在区域；update_chase 发现区域已切换则按原「切区消失」口径收起，避免跨区追逐。
var _spawn_area_id: String = ""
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
	_reset_chase_state(point)
	_cat.visible = true
	cat_spawned.emit(point, coat)


func _reset_chase_state(point: Vector2) -> void:
	_chase_state = CHASE_STATE_SPAWN
	_spawn_buffer_timer = SPAWN_BUFFER
	_bump_timer = 0.0
	_teleport_cooldown_timer = 0.0
	_stuck_timer = 0.0
	_stuck_anchor = point
	_contact_done = false
	_ignore_flow = false
	_linger_timer = 0.0
	_spawn_area_id = _current_world_area_id()
	if _cat != null:
		_cat.call("set_motion", Vector2.ZERO)
		_cat.call("set_bump_progress", -1.0)
		_cat.set("facing", 1)
		_cat.position = point


func _despawn_cat() -> void:
	if _cat != null:
		_cat.call("set_motion", Vector2.ZERO)
		_cat.call("set_bump_progress", -1.0)
		if _cat.visible:
			_cat.visible = false
			cat_despawned.emit()
	_chase_state = CHASE_STATE_DESPAWN
	_spawn_buffer_timer = 0.0
	_bump_timer = 0.0
	_teleport_cooldown_timer = 0.0
	_stuck_timer = 0.0
	_contact_done = false
	_ignore_flow = false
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
	_chase_state = CHASE_STATE_DIALOGUE
	if _cat != null:
		_cat.call("set_motion", Vector2.ZERO)
		_cat.call("set_bump_progress", -1.0)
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
	if _ignore_flow:
		_chase_state = CHASE_STATE_IGNORE
	elif _cat != null and _cat.visible:
		_chase_state = CHASE_STATE_LINGER
	else:
		_chase_state = CHASE_STATE_IDLE
	dialogue_closed.emit()


## ---- 主动跟随：SPAWN → CHASE → BUMP → DIALOGUE → LINGER / DESPAWN ----
## 由 Main 每帧转发。只在世界激活、猫可见、对话未打开、未进入无视流程时追逐。
func update_chase(player: Node, delta: float) -> void:
	if player == null or _cat == null or not _cat.visible:
		return
	# 切区兜底：Main 未单独转发 on_area_changed 时，按刷新区域差收起猫，避免跨区追人/弹对话。
	var current_area: String = _current_world_area_id()
	if current_area != "" and _spawn_area_id != "" and current_area != _spawn_area_id:
		_despawn_cat()
		return
	if _dialogue_open or _ignore_flow:
		_stop_cat_motion()
		return
	if _world == null or not bool(_world.get("_world_active")):
		_stop_cat_motion()
		return
	if _teleport_cooldown_timer > 0.0:
		_teleport_cooldown_timer = maxf(0.0, _teleport_cooldown_timer - delta)
	match _chase_state:
		CHASE_STATE_SPAWN:
			_stop_cat_motion()
			_spawn_buffer_timer -= delta
			if _spawn_buffer_timer <= 0.0:
				_spawn_buffer_timer = 0.0
				_chase_state = CHASE_STATE_CHASE
				_stuck_timer = 0.0
				_stuck_anchor = _cat.position
		CHASE_STATE_BUMP:
			_update_bump(player, delta)
		CHASE_STATE_CHASE:
			if _contact_done:
				_stop_cat_motion()
				return
			_update_chase_move(player, delta)
		_:
			_stop_cat_motion()


func _current_world_area_id() -> String:
	if _world != null and _world.has_method("get_area_id"):
		return str(_world.call("get_area_id"))
	return ""


func _stop_cat_motion() -> void:
	if _cat != null:
		_cat.call("set_motion", Vector2.ZERO)


func _update_chase_move(player: Node, delta: float) -> void:
	var p: Vector2 = player.global_position
	var to_player: Vector2 = p - _cat.position
	var dist: float = to_player.length()

	# 距离超过 420 px：瞬移到主角身后 36 px（冷却 3 秒）；带一小团墨雾。
	if dist > TELEPORT_DISTANCE and _teleport_cooldown_timer <= 0.0:
		_teleport_behind_player(player)
		return

	# 到 24 px 接触圈：停步、面向主角，进入 0.15 秒顶撞前摇。
	if dist <= CONTACT_RADIUS:
		_begin_bump(p)
		return

	# 远 / 中 / 近三段速度：260 / 180 / 90 px/s。
	var speed := CHASE_SPEED_FAR
	if dist < CHASE_NEAR_DIST:
		speed = CHASE_SPEED_NEAR
	elif dist <= CHASE_FAR_DIST:
		speed = CHASE_SPEED_MID

	var dir: Vector2 = to_player / dist
	var step: float = minf(speed * delta, maxf(0.0, dist - CONTACT_RADIUS))
	if step > 0.0:
		_cat.position += dir * step
		_cat.call("set_motion", dir * speed)
		if absf(dir.x) > 0.01:
			_cat.set("facing", 1 if dir.x > 0.0 else -1)
	else:
		_stop_cat_motion()

	# 卡住判定：1.2 秒内位移不足 8 px 触发同上瞬移；瞬移冷却 3 秒。
	_stuck_timer += delta
	if _cat.position.distance_to(_stuck_anchor) >= STUCK_MIN_MOVE:
		_stuck_anchor = _cat.position
		_stuck_timer = 0.0
	elif _stuck_timer >= STUCK_TIME and _teleport_cooldown_timer <= 0.0:
		_teleport_behind_player(player)
		return

	if _cat.position.distance_to(p) <= CONTACT_RADIUS:
		_begin_bump(p)


func _begin_bump(p: Vector2) -> void:
	_contact_done = true
	_chase_state = CHASE_STATE_BUMP
	_bump_timer = BUMP_DURATION
	_cat.call("set_motion", Vector2.ZERO)
	if absf(p.x - _cat.position.x) > 0.5:
		_cat.set("facing", 1 if p.x > _cat.position.x else -1)
	_cat.call("set_bump_progress", 0.0)


func _update_bump(player: Node, delta: float) -> void:
	_cat.call("set_motion", Vector2.ZERO)
	if player != null:
		var p: Vector2 = player.global_position
		if absf(p.x - _cat.position.x) > 0.5:
			_cat.set("facing", 1 if p.x > _cat.position.x else -1)
	_bump_timer -= delta
	var progress: float = 1.0 - clampf(_bump_timer / BUMP_DURATION, 0.0, 1.0)
	_cat.call("set_bump_progress", progress)
	if _bump_timer <= 0.0:
		_bump_timer = 0.0
		_cat.call("set_bump_progress", -1.0)
		_chase_state = CHASE_STATE_DIALOGUE
		open_dialogue()


func _teleport_behind_player(player: Node) -> void:
	var p: Vector2 = player.global_position
	var facing := Vector2.DOWN
	var raw: Variant = player.get("_facing")
	if raw is Vector2 and (raw as Vector2).length() > 0.01:
		facing = raw as Vector2
	var behind: Vector2 = p - facing.normalized() * TELEPORT_BEHIND_OFFSET
	_cat.position = behind
	_stuck_anchor = behind
	_stuck_timer = 0.0
	_teleport_cooldown_timer = TELEPORT_COOLDOWN
	_cat.call("set_motion", Vector2.ZERO)
	if _cat.has_method("play_teleport_puff"):
		_cat.call("play_teleport_puff")


func get_chase_state() -> String:
	return _chase_state


## 追逐参数只读快照（测试/探针核对用；不参与业务）。
func chase_config() -> Dictionary:
	return {
		"contact_radius": CONTACT_RADIUS,
		"speed_far": CHASE_SPEED_FAR,
		"speed_mid": CHASE_SPEED_MID,
		"speed_near": CHASE_SPEED_NEAR,
		"far_dist": CHASE_FAR_DIST,
		"near_dist": CHASE_NEAR_DIST,
		"spawn_buffer": SPAWN_BUFFER,
		"bump_duration": BUMP_DURATION,
		"teleport_distance": TELEPORT_DISTANCE,
		"teleport_behind_offset": TELEPORT_BEHIND_OFFSET,
		"teleport_cooldown": TELEPORT_COOLDOWN,
		"stuck_time": STUCK_TIME,
		"stuck_min_move": STUCK_MIN_MOVE,
	}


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
		_ignore_flow = true
		if _cat != null:
			_cat.set("expression", "angry")
			_cat.call("set_motion", Vector2.ZERO)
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
