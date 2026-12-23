class_name BattleEnemy
extends Node2D
## 战斗敌人节点（契约 4.3）：直线追击 + 间隔攻击 + 受击/血条/阶段。
## 美术：优先加载 assets/art/chars/enemy_*.png（单帧或 4×4 精灵表），
## 缺失时由 battle_enemy_painter.gd 精细程序化绘制（田埂假人/稻草大王/藕鬼/借皮客/哭丧傀/Boss 各具辨识度）。
## 说明：不依赖物理碰撞；由 BattleManager 创建、配置并连接信号。

signal died(enemy)
signal attack_landed(enemy)
signal phase_changed(enemy, phase)
signal special_move_requested(enemy, move_id)

const EnemyPainter = preload("res://scripts/battle/battle_enemy_painter.gd")

var enemy_id: String = ""
var display_name: String = "敌人"
var kind: String = "normal"          # normal / elite / boss
var level: int = 1
var max_hp: int = 100
var hp: int = 100
var attack: int = 10
var defense: int = 0
var speed: float = 90.0
var attack_range: float = 62.0
var attack_cooldown: float = 1.8
var exp_reward: int = 0
var drop_money: int = 0
var is_boss: bool = false
var phase: int = 1
var phase2_pct: float = 66.0
var phase3_pct: float = 33.0
var weak_wine: String = ""
var body_radius: float = 24.0
var body_color: Color = Color("#7A8A6A")
var plate_row: int = 0   # 多敌人时名字/血条错层行号（0/1/2），避免并排时互相压叠
var description: String = ""   # 怪物描述（monsters.csv description），供酒效阵营关键字兜底判定
var faction: String = "none"  # 阵营（ghost/yinxie/demon/beast/human/none），优先于关键字判定
var tags: Array = []          # v13 enemy_tags 表标签，供酒类特攻倍率判定
var burnable: int = 0          # E2：可否收烬（monsters.csv burnable）
var performable: int = 1       # E1：可否演（faces.csv/monsters.csv performable）
var trial_id: String = ""     # E3/E4：试炼 Boss id（空=普通怪/主线 Boss）
var trial: Variant = null      # TrialBoss 机制控制器（仅试炼关底挂接）
var foe: Variant = null         # E5/E6：GuestFoe 克制职业模板（首版模板挂接）
var burn_stacks: int = 0       # 灼烧层数（烧刀子 DoT）
var burn_time: float = 0.0     # 灼烧剩余秒数，再次命中刷新

# —— B 方案高度分层（M2）：垂直字段；默认全 0 / legacy_all，与旧行为一致 ——
var z_height: float = 0.0          # 脚底离基准地面高度（px）
var vz: float = 0.0                 # 垂直速度（上升为正）
var is_airborne: bool = false
var support_height: float = 0.0     # 当前支撑面高度（平台顶面或 0）
var body_height: float = 64.0       # 身体高度，供高度带重叠判定
var movement_mode: String = "ground" # ground / flyer / boss_jumper
var hover_height: float = 0.0       # flyer 悬浮目标高度
var attack_height_tag: String = HeightRules.TAG_LEGACY_ALL
var current_move_id: String = ""
var height_system_enabled: bool = true
var _default_move_id: String = ""
var _attack_move_profile: Dictionary = {}
var _platforms: Array = []

var target: Node2D = null
var bounds: Rect2 = Rect2(0, 0, 1600, 900)
var active: bool = true
var dead: bool = false

# —— CH1-05/06：招式池与行为差异 ——
var move_pool: Array = []            # 非空时按队列选招（b1：swipe/spin_swipe/slam）
var behavior: String = "basic"       # basic / reuse_basic / wide_sweep / charge
var is_summon: bool = false          # 召唤物标记（b1 二阶段献脸假人等）
var cast_lock: float = 0.0           # 施法锁定（砸地预警期间停步停攻）
var face_index: int = 0              # b1 五张脸轮换序号（受击轮换表现用）
var _move_cursor: int = 0
var _windup_total: float = WINDUP_DEFAULT
var _charge_timer: float = 0.0
var _charge_dir: Vector2 = Vector2.ZERO
# 惧·退避：后撤步（既有移动原语，不新增系统）
const RETREAT_DURATION := 0.45      # 单次退避时长（秒）
const RETREAT_SPEED_MULT := 1.6     # 退避相对移速倍率
var _retreat_timer: float = 0.0
var _retreat_dir: Vector2 = Vector2.ZERO

var _hp_bar_timer: float = 0.0
var _hit_flash: float = 0.0
var _attack_timer: float = 0.0
var _windup_timer: float = -1.0
var _attack_anim: float = 0.0
var _knockback: Vector2 = Vector2.ZERO
var _walk_phase: float = 0.0
var _facing: float = -1.0
# —— Demo 手感：收招后摇 / 普通怪短受击硬直（Boss 按既有免疫/阶段规则）——
const ENEMY_RECOVERY := 0.20   # 招式落地后的收招停顿，期间不追击不出手
const ENEMY_HITSTUN := 0.15   # 普通怪受击硬直；Boss 不挂此硬直
# —— 攻击前摇 / 动作时长（抽常量；调优只改这里）——
const WINDUP_DEFAULT := 0.28   # 普通近战起手前摇（秒）
const WINDUP_SPIN := 0.55      # 轮转双臂扫击前摇（秒）
const WINDUP_SWEEP := 0.50     # 宽幅扫击前摇（秒）
const WINDUP_AFTER_CHARGE := 0.18  # 突进落地后接普攻的前摇（秒）
const ANIM_DEFAULT := 0.40     # 普通攻击动作时长（秒）
const ANIM_HEAVY := 0.45       # 重击/砸地动作时长（秒）
# —— 突进（charge）调优参数 ——
const CHARGE_DURATION := 0.32        # 突进持续时长（秒）
const CHARGE_SPEED_MULT := 3.0      # 突进相对移速倍率
const CHARGE_RANGE_MAX := 360.0     # 触发突进的最远距离（px）
const CHARGE_COOLDOWN_MULT := 0.8   # 突进后冷却折算倍率
const CHARGE_HIT_RANGE_MULT := 0.9  # 突进落地命中距离倍率（相对 attack_range）
var _recovery_timer: float = 0.0
var _hitstun_timer: float = 0.0
var _battle: Node = null       # 战斗管理器回指（hitstop 冻结判定用）

# —— 美术内部状态 ——
var _art_key: String = "default"
var _sprite_tex: Texture2D = null
var _sprite_cells: Dictionary = {}      # {cell: Vector2, cols: int, rows: int, sheet: bool}
var _time: float = 0.0
var _walking: bool = false
var _hp_lag: float = 100.0               # 血条延迟残影（受击后缓降）
var _hit_shake: float = 0.0
var _name_font: Font = null


func configure(data: Dictionary) -> void:
	enemy_id = str(data.get("id", ""))
	var row_name: String = str(data.get("name", ""))
	display_name = row_name if row_name != "" else (enemy_id if enemy_id != "" else "敌人")
	kind = str(data.get("kind", "normal"))
	if kind == "":
		kind = "normal"
	is_boss = kind == "boss"
	level = maxi(1, int(data.get("level", 1)))
	max_hp = maxi(1, int(data.get("max_hp", 100)))
	hp = max_hp
	attack = maxi(1, int(data.get("attack", 10)))
	defense = maxi(0, int(data.get("defense", 0)))
	speed = maxf(0.0, float(data.get("speed", 90.0)))
	attack_range = maxf(20.0, float(data.get("attack_range", 62.0)))
	attack_cooldown = maxf(0.2, float(data.get("attack_cooldown", 1.8)))
	exp_reward = maxi(0, int(data.get("exp", 0)))
	drop_money = maxi(0, int(data.get("money", 0)))
	weak_wine = str(data.get("weak_wine", ""))
	description = str(data.get("description", ""))
	faction = str(data.get("faction", "none"))
	tags = data.get("tags", [])
	if tags is not Array:
		tags = []
	burnable = int(data.get("burnable", 0))
	performable = int(data.get("performable", 1))
	trial_id = str(data.get("trial_id", ""))
	trial = data.get("trial", null)
	burn_stacks = 0
	burn_time = 0.0
	# 高度模式 / 体型高度（空值回退 kind 默认；Boss 默认 110）
	movement_mode = str(data.get("height_mode", "ground")).strip_edges()
	if movement_mode == "":
		movement_mode = "ground"
	var raw_body: Variant = data.get("body_height", "")
	if raw_body == null or str(raw_body).strip_edges() == "":
		body_height = HeightRules.body_height_for_kind(kind)
	else:
		body_height = HeightRules._to_float(raw_body, HeightRules.body_height_for_kind(kind))
	hover_height = HeightRules._to_float(data.get("hover_height", 0.0), 0.0)
	_default_move_id = str(data.get("move_id", "")).strip_edges()
	behavior = str(data.get("behavior", "basic")).strip_edges()
	if behavior == "":
		behavior = "basic"
	is_summon = bool(data.get("is_summon", false))
	_move_cursor = 0
	_charge_timer = 0.0
	_charge_dir = Vector2.ZERO
	cast_lock = 0.0
	face_index = 0
	if data.get("move_pool", null) is Array:
		move_pool = (data.get("move_pool", []) as Array).duplicate()
	else:
		move_pool = []
	# 垂直状态重置；spawn_h 由管理器随后按需覆盖
	z_height = 0.0
	vz = 0.0
	is_airborne = false
	support_height = 0.0
	current_move_id = ""
	attack_height_tag = HeightRules.TAG_LEGACY_ALL
	_attack_move_profile = {}
	_recovery_timer = 0.0
	_hitstun_timer = 0.0
	_battle = null
	var spawn_h: float = HeightRules._to_float(data.get("spawn_h", 0.0), 0.0)
	if spawn_h > 0.0:
		z_height = spawn_h
		support_height = spawn_h
	if is_boss:
		body_radius = 44.0
		# 阶段阈值（百分比，例如 66 / 33）
		phase2_pct = clampf(float(data.get("phase2_pct", 66.0)), 1.0, 99.0)
		phase3_pct = clampf(float(data.get("phase3_pct", 33.0)), 0.0, 98.0)
		if phase3_pct >= phase2_pct:
			phase3_pct = phase2_pct * 0.5
	elif kind == "elite":
		body_radius = 28.0
	else:
		body_radius = 21.0
	body_color = _pick_color()
	phase = 1
	dead = false
	active = true
	_hp_lag = float(hp)
	_hit_shake = 0.0
	_time = 0.0
	_art_key = _resolve_art_key()
	_load_sprite()
	_name_font = _load_kai_font()


func _pick_color() -> Color:
	var key: String = enemy_id.to_lower()
	if key.contains("straw_king"):
		return Color("#A0522D")      # 稻草大王：赭红
	if key.contains("scarecrow"):
		return Color("#B89B6A")      # 田埂假人：稻草黄
	if key.contains("lotus"):
		return Color("#5C8A8A")      # 糟池藕鬼：青灰
	if key.contains("skinchanger"):
		return Color("#7A5C8A")      # 借皮客：紫
	if key.contains("crier"):
		return Color("#8A8A8A")      # 哭丧傀：灰白
	if is_boss:
		return Color("#8C2F32")      # Boss：酒红
	if kind == "elite":
		return Color("#B05A3C")
	return Color("#7A8A6A")


## 识别敌人造型类别（决定程序化绘制分支与贴图文件名）。
func _resolve_art_key() -> String:
	var key: String = (enemy_id + " " + display_name).to_lower()
	if is_boss or kind == "boss":
		return "boss"
	if key.contains("straw_king") or key.contains("strawking") or key.contains("稻草大王"):
		return "straw_king"
	if key.contains("scarecrow") or key.contains("假人"):
		return "scarecrow"
	if key.contains("lotus") or key.contains("藕"):
		return "lotus"
	if key.contains("skinchanger") or key.contains("skin") or key.contains("借皮"):
		return "skinchanger"
	if key.contains("crier") or key.contains("哭丧"):
		return "crier"
	if kind == "elite":
		return "elite"
	return "default"


func _load_kai_font() -> Font:
	for p in ["C:/Windows/Fonts/STKAITI.TTF", "C:/Windows/Fonts/simkai.ttf", "C:/Windows/Fonts/STXINGKA.TTF"]:
		if FileAccess.file_exists(p):
			var f := FontFile.new()
			if f.load_dynamic_font(p) == OK:
				return f
	return ThemeDB.fallback_font


func _load_sprite() -> void:
	_sprite_tex = null
	_sprite_cells = {}
	var candidates: Array = []
	match _art_key:
		"scarecrow":
			candidates = ["enemy_scarecrow_sheet.png", "enemy_scarecrow.png"]
		"straw_king":
			candidates = ["enemy_strawking_sheet.png", "enemy_straw_king_sheet.png", "enemy_strawking.png", "enemy_straw_king.png"]
		"lotus":
			candidates = ["enemy_lotus_sheet.png", "enemy_lotus.png"]
		"skinchanger":
			candidates = ["enemy_skinchanger_sheet.png", "enemy_skinchanger.png"]
		"crier":
			candidates = ["enemy_crier_sheet.png", "enemy_crier.png"]
		"boss":
			candidates = ["enemy_boss_%s_sheet.png" % enemy_id.to_lower(), "enemy_boss_%s.png" % enemy_id.to_lower(),
				"enemy_boss_sheet.png", "enemy_boss.png"]
	for c in candidates:
		var tex: Texture2D = _load_texture_safe("res://assets/art/chars/%s" % str(c))
		if tex != null:
			_sprite_tex = tex
			var w: float = float(tex.get_width())
			var h: float = float(tex.get_height())
			var sheet: bool = str(c).ends_with("_sheet.png")
			if not sheet and absf(w - h) <= maxf(2.0, w * 0.02) and w >= 192.0:
				# 方形大图按 4×4 精灵表处理
				sheet = true
			if sheet:
				var cols: int = 4
				var rows: int = 4
				_sprite_cells = {"cell": Vector2(w / float(cols), h / float(rows)), "cols": cols, "rows": rows, "sheet": true}
			else:
				_sprite_cells = {"cell": Vector2(w, h), "cols": 1, "rows": 1, "sheet": false}
			break


func _load_texture_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	var abs_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.new()
		if img.load(abs_path) == OK:
			return ImageTexture.create_from_image(img)
	return null


func _process(delta: float) -> void:
	_time += delta
	_walking = false
	if _hit_shake > 0.0:
		_hit_shake = maxf(0.0, _hit_shake - delta)
	# 血条残影缓降（受击后白色残影条慢慢追上）
	if _hp_lag > float(hp):
		_hp_lag = move_toward(_hp_lag, float(hp), maxf(1.0, float(max_hp)) * 0.9 * delta)
	else:
		_hp_lag = float(hp)
	if not active or dead:
		queue_redraw()
		return
	# hitstop：战斗模拟冻结，只保留绘制；倒计时由战斗管理器推进
	var battle := _resolve_battle()
	if battle != null and battle.has_method("is_hitstopped") and battle.is_hitstopped():
		queue_redraw()
		return
	# 普通怪短受击硬直：硬直期间不追击/不出手，击退惯性照常结算（Boss 不挂此硬直）
	if _hitstun_timer > 0.0:
		_hitstun_timer = maxf(0.0, _hitstun_timer - delta)
		_attack_timer = maxf(0.0, _attack_timer - delta)
		if _knockback.length() > 1.0:
			position += _knockback * delta
			_knockback = _knockback.move_toward(Vector2.ZERO, 1200.0 * delta)
			_clamp_to_bounds()
		_integrate_vertical(delta)
		queue_redraw()
		return
	# 收招后摇：招式落地后的停顿段，不追击不出手
	if _recovery_timer > 0.0:
		_recovery_timer = maxf(0.0, _recovery_timer - delta)
		_attack_timer = maxf(0.0, _attack_timer - delta)
		_integrate_vertical(delta)
		queue_redraw()
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if _hp_bar_timer > 0.0:
		_hp_bar_timer = maxf(0.0, _hp_bar_timer - delta)
	if _attack_anim > 0.0:
		_attack_anim = maxf(0.0, _attack_anim - delta)
	# 受击击退惯性
	if _knockback.length() > 1.0:
		position += _knockback * delta
		_knockback = _knockback.move_toward(Vector2.ZERO, 1200.0 * delta)
		_clamp_to_bounds()
	_integrate_vertical(delta)
	# CH1-05：施法锁定（砸地预警期间停步停攻）
	if cast_lock > 0.0:
		cast_lock = maxf(0.0, cast_lock - delta)
		queue_redraw()
		return
	# 攻击前摇（Boss 与小怪都有短暂的挥击预警）
	if _windup_timer >= 0.0:
		_windup_timer -= delta
		if _windup_timer <= 0.0:
			_windup_timer = -1.0
			_attack_timer = attack_cooldown
			_recovery_timer = ENEMY_RECOVERY
			attack_landed.emit(self)
		queue_redraw()
		return
	if target == null or not is_instance_valid(target) or not _target_alive():
		queue_redraw()
		return
	var to_target: Vector2 = target.global_position - global_position
	var dist: float = to_target.length()
	if absf(to_target.x) > 4.0:
		_facing = signf(to_target.x)
	# 惧·退避：后撤步拉开距离，结束后回到基础行为
	if behavior == "retreat":
		if _retreat_timer <= 0.0:
			_retreat_timer = RETREAT_DURATION
			_retreat_dir = -to_target / maxf(dist, 0.001)
		_retreat_timer -= delta
		position += _retreat_dir * speed * RETREAT_SPEED_MULT * delta
		_clamp_to_bounds()
		_walk_phase += delta * 12.0
		_walking = true
		if _retreat_timer <= 0.0:
			behavior = "basic"
		queue_redraw()
		return
	# CH1-06：丧家犬类扑咬——中距离蓄力突进
	if _charge_timer > 0.0:
		_charge_timer -= delta
		position += _charge_dir * speed * CHARGE_SPEED_MULT * delta
		_clamp_to_bounds()
		_walk_phase += delta * 14.0
		_walking = true
		if dist <= attack_range * CHARGE_HIT_RANGE_MULT or _charge_timer <= 0.0:
			_charge_timer = 0.0
			_windup_total = WINDUP_AFTER_CHARGE
			_windup_timer = WINDUP_AFTER_CHARGE
			_attack_anim = ANIM_HEAVY
			_setup_attack_profile("")
		queue_redraw()
		return
	if behavior == "charge" and _attack_timer <= 0.0 and dist > attack_range * 1.3 and dist <= CHARGE_RANGE_MAX:
		_charge_timer = CHARGE_DURATION
		_charge_dir = to_target / maxf(dist, 0.001)
		_attack_timer = attack_cooldown * CHARGE_COOLDOWN_MULT
		queue_redraw()
		return
	if dist > attack_range * 0.72:
		var dir: Vector2 = to_target / maxf(dist, 0.001)
		var step: Vector2 = dir * speed * delta
		# ground 敌人不主动跨上高于自身 z_height + 8 的平台：玩家在高层时停在边缘等待
		if movement_mode == "ground" and not _platforms.is_empty():
			var candidate: Vector2 = position + step
			var sup: float = HeightRules.support_height_at(_platforms, candidate, z_height)
			if sup > z_height + HeightRules.STEP_TOLERANCE:
				step = Vector2.ZERO
		position += step
		if step != Vector2.ZERO:
			_walk_phase += delta * 8.0
			_walking = true
		_clamp_to_bounds()
		to_target = target.global_position - global_position
		dist = to_target.length()
	# 进入攻击距离且冷却完毕：起手（停步后判定命中；b1 按阶段招式池选招）
	if dist <= attack_range and _attack_timer <= 0.0:
		var chosen: String = _pick_move_id()
		if chosen == "slam":
			# 砸地：交给 BattleManager 起预警圈，0.6 秒后结算
			current_move_id = "b1_slam"
			_attack_anim = ANIM_HEAVY
			_attack_timer = attack_cooldown
			special_move_requested.emit(self, "slam")
			queue_redraw()
			return
		_setup_attack_profile(chosen)
		_windup_total = WINDUP_DEFAULT
		if chosen == "spin_swipe":
			_windup_total = WINDUP_SPIN
		elif behavior == "wide_sweep":
			_windup_total = WINDUP_SWEEP
		_windup_timer = _windup_total
		_attack_anim = ANIM_DEFAULT
	queue_redraw()


## 沿父节点链查找战斗管理器（名为 Battle）；缓存回指，失效后重新解析。
func _resolve_battle() -> Node:
	if _battle != null and is_instance_valid(_battle):
		return _battle
	var n := get_parent()
	while n != null:
		if n.name == "Battle":
			_battle = n
			return n
		n = n.get_parent()
	_battle = null
	return null


## CH1-05：从招式池取下一招；池空回退默认招式。
func _pick_move_id() -> String:
	if move_pool.is_empty():
		return ""
	var picked: String = str(move_pool[_move_cursor % move_pool.size()]).strip_edges()
	_move_cursor += 1
	return picked


## b1 五脸 -> 既有 AI 原语接线：设置行为与招式池。
## charge 突进 / slam 砸地 / spin_swipe 扫臂 / retreat 退避 / summon 召唤（召唤由管理器周期排空）。
func apply_face_action(action: String) -> void:
	match action:
		"charge":
			behavior = "charge"
			move_pool = ["swipe"]
		"slam":
			behavior = "basic"
			move_pool = ["slam"]
		"spin_swipe":
			behavior = "wide_sweep"
			move_pool = ["spin_swipe"]
		"retreat":
			behavior = "retreat"
			move_pool = []
		"summon":
			behavior = "basic"
			move_pool = ["swipe"]
		_:
			behavior = "basic"
			move_pool = ["swipe"]


func _target_alive() -> bool:
	if target == null:
		return false
	if target.has_method("is_dead"):
		return not bool(target.is_dead())
	var maybe_hp: Variant = target.get("hp")
	if maybe_hp != null:
		return int(maybe_hp) > 0
	return true


func _clamp_to_bounds() -> void:
	position.x = clampf(position.x, bounds.position.x + body_radius, bounds.end.x - body_radius)
	position.y = clampf(position.y, bounds.position.y + body_radius, bounds.end.y - body_radius)


## 注入场地平台表（由 BattleManager 在 configure 后调用）；空表等价旧行为。
func set_platforms(platforms: Array) -> void:
	_platforms = platforms if platforms is Array else []


## boss_jumper 起跳辅助：由 Boss 机制/测试设置垂直速度；落地走同一套 resolve_vertical。
func start_jump(jump_vz: float) -> void:
	vz = jump_vz
	is_airborne = true


## 读取本次起手招式的高度带（current_move_id 查表，查不到回退 attack_height_tag）。
func resolve_attack_profile() -> Dictionary:
	if current_move_id != "":
		var by_move: Dictionary = HeightRules.move_profile(current_move_id)
		if str(by_move.get("height_tag", HeightRules.TAG_LEGACY_ALL)) != HeightRules.TAG_LEGACY_ALL:
			return by_move
	var tag: String = attack_height_tag.strip_edges()
	if tag == "":
		tag = HeightRules.TAG_LEGACY_ALL
	return HeightRules.resolve_profile(tag)


## 垂直积分：flyer 平滑悬浮；ground / boss_jumper 走 HeightRules.resolve_vertical 同一套单向平台模型。
func _integrate_vertical(delta: float) -> void:
	if not height_system_enabled:
		return
	if movement_mode == "flyer":
		z_height = move_toward(z_height, hover_height, 160.0 * delta)
		support_height = HeightRules.support_height_at(_platforms, global_position, z_height)
		return
	if not is_airborne and z_height <= support_height + HeightRules.STEP_TOLERANCE:
		support_height = HeightRules.support_height_at(_platforms, global_position, z_height)
		return
	var res: Dictionary = HeightRules.resolve_vertical(global_position, z_height, vz, delta, _platforms, HeightRules.DEFAULT_GRAVITY)
	z_height = float(res["z_height"])
	vz = float(res["vz"])
	support_height = float(res["support"])
	if bool(res["landed"]):
		z_height = support_height
		vz = 0.0
		is_airborne = false


func _setup_attack_profile(move_id: String = "") -> void:
	var mid: String = move_id if move_id != "" else _default_move_id
	if mid != "":
		current_move_id = mid
		if mid == "swipe" or mid == "spin_swipe" or mid == "slam":
			_attack_move_profile = HeightRules.resolve_profile(HeightRules.TAG_LEGACY_ALL)
			attack_height_tag = HeightRules.TAG_LEGACY_ALL
		else:
			_attack_move_profile = HeightRules.move_profile(mid)
			attack_height_tag = str(_attack_move_profile.get("height_tag", HeightRules.TAG_LEGACY_ALL))
	else:
		current_move_id = ""
		_attack_move_profile = {}
		attack_height_tag = HeightRules.TAG_LEGACY_ALL


## 受到伤害；返回实际扣除的血量。暴击/减伤由 BattleManager 计算后传入最终值。
func take_damage(amount: int, from_position: Vector2 = Vector2.ZERO, flash: bool = true) -> int:
	if dead or not active:
		return 0
	var taken_mult := 1.0
	if trial != null and trial.has_method("damage_taken_mult"):
		taken_mult *= float(trial.call("damage_taken_mult"))
	if foe != null and foe.has_method("damage_taken_mult"):
		taken_mult *= float(foe.call("damage_taken_mult"))
	var dmg: int = maxi(1, int(round(float(maxi(1, amount)) * taken_mult)))
	hp = maxi(0, hp - dmg)
	_hp_bar_timer = 3.0
	# CH1-05：千面假人受击轮换五张脸（表现序号，由管理器播提示）
	if is_boss and enemy_id == "b1" and hp > 0:
		face_index = (face_index + 1) % 5
	if flash:
		_hit_flash = 0.14
		_hit_shake = 0.16
		var away: Vector2 = global_position - from_position
		if away.length() > 0.001:
			var force: float = 120.0 if is_boss else 380.0
			_knockback += away.normalized() * force
	# 普通怪短受击硬直；Boss 按既有免疫/阶段规则不挂硬直
	if not is_boss and hp > 0:
		_hitstun_timer = ENEMY_HITSTUN
	if is_boss and hp > 0:
		_update_phase()
	queue_redraw()
	if hp <= 0:
		dead = true
		active = false
		died.emit(self)
	return dmg


## 治疗（b1 献脸假人击破后 Boss 回血）；不超过最大生命。
func heal(amount: int) -> void:
	if dead or not active or amount <= 0:
		return
	hp = mini(max_hp, hp + amount)
	_hp_bar_timer = 3.0
	queue_redraw()


func _update_phase() -> void:
	if not is_boss or max_hp <= 0:
		return
	var pct: float = float(hp) / float(max_hp) * 100.0
	while phase < 3:
		var threshold: float = phase2_pct if phase == 1 else phase3_pct
		if pct <= threshold:
			phase += 1
			phase_changed.emit(self, phase)
		else:
			break


# ——————————————————————————————— 绘制 ———————————————————————————————

func _sprite_frame_index() -> int:
	var cols: int = int(_sprite_cells.get("cols", 1))
	var rows: int = int(_sprite_cells.get("rows", 1))
	if cols <= 1 or rows <= 1:
		return 0
	# 4×4 通用排布：0 行待机、1 行行走、2 行攻击、3 行受击
	var base_row: int = 0
	if _windup_timer >= 0.0 or _attack_anim > 0.0:
		base_row = 2
	elif _hit_flash > 0.0:
		base_row = 3
	elif _walking:
		base_row = 1
	var col: int = 0
	if base_row == 1:
		col = int(_walk_phase * 1.2) % cols
	elif base_row == 2:
		col = clampi(int((1.0 - clampf(_attack_anim / 0.4, 0.0, 1.0)) * float(cols)), 0, cols - 1)
	elif base_row == 3:
		col = 0
	return base_row * cols + col


func _draw_sprite(foot: Vector2, flash: float, bob: float) -> void:
	if _sprite_tex == null or _sprite_cells.is_empty():
		return
	var cols: int = int(_sprite_cells.get("cols", 1))
	var rows: int = int(_sprite_cells.get("rows", 1))
	var cell: Vector2 = _sprite_cells.get("cell", Vector2(_sprite_tex.get_width(), _sprite_tex.get_height()))
	var frame: int = _sprite_frame_index()
	var col: int = frame % cols
	var row: int = (frame / cols) % rows
	var src := Rect2(Vector2(float(col) * cell.x, float(row) * cell.y), cell)
	# 目标高度：普通怪约 body_radius*4.2，精英/Boss 更大
	var target_h: float = body_radius * (3.5 if is_boss else (4.4 if kind == "elite" else 4.2))
	var target_w: float = target_h * (cell.x / maxf(1.0, cell.y))
	var dst := Rect2(foot + Vector2(-target_w * 0.5, -target_h + body_radius * 0.92 - bob), Vector2(target_w, target_h))
	var tint := Color.WHITE
	if flash > 0.0:
		tint = Color.WHITE.lerp(Color(1.9, 1.75, 1.65), clampf(flash / 0.14, 0.0, 1.0))
	draw_texture_rect_region(_sprite_tex, dst, src, tint)


func _draw() -> void:
	if dead:
		return
	var r: float = body_radius
	var flash_k: float = 0.0
	if _hit_flash > 0.0:
		flash_k = clampf(_hit_flash / 0.14, 0.0, 1.0)
	var shake := Vector2.ZERO
	if _hit_shake > 0.0:
		var sk: float = _hit_shake / 0.16
		shake = Vector2(sin(_time * 78.0) * 2.6 * sk * (2.0 if is_boss else 1.0), cos(_time * 63.0) * 1.6 * sk)
	# 前摇蓄力抖动（小怪不抖，Boss 轻微蓄力后仰）
	if _windup_timer >= 0.0 and is_boss:
		var wk: float = 1.0 - clampf(_windup_timer / 0.28, 0.0, 1.0)
		shake += Vector2(sin(_time * 52.0) * (0.6 + 1.4 * wk), 0.0)
	var bob: float = 0.0
	if _walking:
		bob = absf(sin(_walk_phase)) * r * 0.08
	if _windup_timer >= 0.0:
		bob -= sin(clampf(1.0 - _windup_timer / 0.28, 0.0, 1.0) * PI) * r * 0.06
	# 人物随 z_height 上移；影子留在支撑面，按高度差缩小变淡
	var body_off: Vector2 = shake + Vector2(0.0, -z_height)
	var shadow_scale_k: float = HeightRules.shadow_scale(z_height, support_height)
	var shadow_center: Vector2 = Vector2(0.0, r * 0.9 - support_height)
	var shadow_col: Color = Color(0.0, 0.0, 0.0, 0.28 * shadow_scale_k)
	EnemyPainter.ellipse(self, shadow_center, r * 1.15 * shadow_scale_k, r * 0.38 * shadow_scale_k, shadow_col, 22)
	draw_set_transform(body_off, 0.0, Vector2.ONE)

	if _sprite_tex != null and not _sprite_cells.is_empty():
		# 贴图模式：精灵 + 通用前摇预警（影子已在支撑面补画）
		_draw_sprite(Vector2.ZERO, flash_k, bob)
		if _windup_timer >= 0.0:
			EnemyPainter._windup_arc(self, r, _windup_timer, _time, Color(0.93, 0.72, 0.30) if not is_boss else Color(0.95, 0.55, 0.38))
	else:
		EnemyPainter.draw_enemy(self, _art_key, r, is_boss, kind, phase, _walk_phase, _windup_timer, flash_k, _time, _facing, enemy_id, _attack_anim, _hit_flash)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 前摇：地面警示圈（贴图模式由上面补，程序化模式 painter 已画；此处再补一圈集中的"攻击范围"弧光）
	if _windup_timer >= 0.0:
		var wk2: float = 1.0 - clampf(_windup_timer / 0.28, 0.0, 1.0)
		var ring_r: float = r * (0.9 + 0.6 * wk2)
		# 向内收缩的高亮圈（提示落点时机）
		EnemyPainter.ellipse_line(self, Vector2(0.0, r * 0.86), ring_r, ring_r * 0.36,
			Color(0.98, 0.86, 0.5, 0.35 + 0.45 * wk2), 2.4, 26)

	_draw_name_and_bars(r)


func _visual_top(r: float) -> float:
	# 造型顶部（局部坐标 y，负值向上），用于把名字/血条/预警符号放在造型之外，避免遮挡
	if _sprite_tex != null and not _sprite_cells.is_empty():
		var target_h: float = r * (3.5 if is_boss else (4.4 if kind == "elite" else 4.2))
		return -target_h + r * 0.92
	match _art_key:
		"boss":
			return -r * 1.98
		"straw_king":
			return -r * 2.34
		"crier":
			return -r * 1.78
		"scarecrow":
			return -r * 1.62
		"lotus":
			return -r * 1.52
		"skinchanger":
			return -r * 1.62
		_:
			return -r * 1.48


## 名牌布局快照：世界空间的图形层（血条/预警三角）与屏幕空间文字层（BattleLabelOverlay）
## 共用同一份位置计算，避免高分辨率文字与血条错位。
func get_plate_layout() -> Dictionary:
	var r: float = body_radius
	var top_y: float = _visual_top(r) - z_height
	var title: String = display_name
	if is_boss:
		title += " · %s" % ["一阶段", "二阶段", "三阶段"][clampi(phase - 1, 0, 2)]
	var name_size: int = 14 if is_boss else 11
	var name_color: Color = Color("#F2D08E") if is_boss else Color("#E8E4D8")
	if _windup_timer >= 0.0:
		name_color = name_color.lerp(Color("#FFB454"), 0.5)
	var bar_w: float = 150.0 if is_boss else (64.0 if kind == "elite" else 52.0)
	var bar_h: float = 10.0 if is_boss else (6.0 if kind == "elite" else 5.0)
	var show_bar: bool = (is_boss or _hp_bar_timer > 0.0) and max_hp > 0
	var row_shift: float = float(plate_row) * 16.0
	var bar_pos: Vector2 = Vector2(-bar_w * 0.5, top_y - 12.0 - bar_h - row_shift)
	var name_baseline_y: float = bar_pos.y - (9.0 if is_boss else 7.0)
	if not show_bar:
		name_baseline_y = top_y - 10.0
	return {
		"is_boss": is_boss,
		"kind": kind,
		"title": title,
		"name_size": name_size,
		"name_color": name_color,
		"name_anchor": Vector2(0.0, name_baseline_y),
		"bar_w": bar_w,
		"bar_h": bar_h,
		"bar_size": Vector2(bar_w, bar_h),
		"bar_pos": bar_pos,
		"show_bar": show_bar,
		"row_shift": row_shift,
	}


func _draw_name_and_bars(r: float) -> void:
	# 名字、Boss 血量数字与伤害飘字已迁到 BattleLabelOverlay（屏幕空间 1:1 绘制）；
	# 本函数只画世界空间图形：攻击预警三角与血条，位置读取同一份 get_plate_layout()。
	var layout: Dictionary = get_plate_layout()
	var show_bar: bool = bool(layout.get("show_bar", false))
	var bar_w: float = float(layout.get("bar_w", 52.0))
	var bar_h: float = float(layout.get("bar_h", 5.0))
	var bar_pos: Vector2 = layout.get("bar_pos", Vector2.ZERO)
	var name_anchor: Vector2 = layout.get("name_anchor", Vector2.ZERO)
	var name_size: int = int(layout.get("name_size", 11))
	# 攻击预警三角（放在名字之上，独立于造型不遮挡；属图形，仍随相机缩放）
	if _windup_timer >= 0.0:
		var pulse: float = 0.5 + 0.5 * sin(_time * 22.0 + _windup_timer * 18.0)
		var tip := Vector2(0.0, name_anchor.y - float(name_size) - 12.0 - pulse * 3.0)
		EnemyPainter.draw_windup_triangle(self, tip, 0.4 + 0.6 * pulse)

	# —— 血条：黑漆底 + 金线双框 + 分层填充 + 残影 + 高光 + 刻度 ——
	if show_bar:
		var ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
		var lag_ratio: float = clampf(_hp_lag / float(max_hp), 0.0, 1.0)
		# 外框（暗影 + 金/铜描边）
		draw_rect(Rect2(bar_pos - Vector2(2.4, 2.4), Vector2(bar_w + 4.8, bar_h + 4.8)), Color(0.03, 0.03, 0.04, 0.88))
		var border_col: Color = Color("#B08D57") if is_boss else Color(0.45, 0.38, 0.28, 0.85)
		draw_rect(Rect2(bar_pos - Vector2(2.4, 2.4), Vector2(bar_w + 4.8, bar_h + 4.8)), border_col, false, 1.4 if is_boss else 1.0)
		if is_boss:
			draw_rect(Rect2(bar_pos - Vector2(4.2, 4.2), Vector2(bar_w + 8.4, bar_h + 8.4)), Color(0.42, 0.2, 0.2, 0.85), false, 1.0)
		# 槽底
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.09, 0.08, 0.08, 0.95))
		# 残影（延迟掉血）
		if lag_ratio > ratio:
			draw_rect(Rect2(bar_pos, Vector2(bar_w * lag_ratio, bar_h)), Color(0.95, 0.88, 0.72, 0.7))
		# 填充（渐变：上亮下暗 + 末端高光）
		var fill_col: Color = Color("#C0393A") if is_boss else (Color("#D9A441") if kind == "elite" else Color("#9E3A3C"))
		if is_boss and phase >= 2:
			fill_col = fill_col.lerp(Color("#E05555"), 0.35 if phase == 2 else 0.7)
		var fill_w: float = bar_w * ratio
		if fill_w > 0.2:
			draw_rect(Rect2(bar_pos, Vector2(fill_w, bar_h)), fill_col.darkened(0.18))
			draw_rect(Rect2(bar_pos, Vector2(fill_w, bar_h * 0.5)), fill_col)
			draw_rect(Rect2(bar_pos + Vector2(0.0, 0.6), Vector2(fill_w, maxf(1.0, bar_h * 0.18))), fill_col.lightened(0.42))
			draw_rect(Rect2(bar_pos + Vector2(fill_w - 1.6, 0.0), Vector2(1.6, bar_h)), Color(1.0, 0.95, 0.85, 0.55))
		# 刻度（25/50/75%；Boss 额外画阶段阈值线 66/33）
		var ticks: Array = [0.25, 0.5, 0.75]
		if is_boss:
			ticks = [float(phase3_pct) / 100.0, 0.5, float(phase2_pct) / 100.0]
		for t in ticks:
			var tx: float = bar_pos.x + bar_w * float(t)
			draw_line(Vector2(tx, bar_pos.y + 0.4), Vector2(tx, bar_pos.y + bar_h - 0.4), Color(0.02, 0.02, 0.02, 0.65), 1.2, true)
			if is_boss:
				draw_line(Vector2(tx, bar_pos.y - 2.0), Vector2(tx, bar_pos.y + bar_h + 2.0), Color(0.9, 0.72, 0.4, 0.9), 1.4, true)
		# 两端菱形金饰（Boss）
		if is_boss:
			for s2 in [-1.0, 1.0]:
				var cx: float = bar_pos.x + (bar_w if s2 > 0.0 else 0.0)
				var cy: float = bar_pos.y + bar_h * 0.5
				draw_colored_polygon(PackedVector2Array([Vector2(cx, cy - 5.0), Vector2(cx + 5.0, cy), Vector2(cx, cy + 5.0), Vector2(cx - 5.0, cy)]), Color("#B08D57"))
				draw_colored_polygon(PackedVector2Array([Vector2(cx, cy - 2.4), Vector2(cx + 2.4, cy), Vector2(cx, cy + 2.4), Vector2(cx - 2.4, cy)]), Color("#8C2F32"))
