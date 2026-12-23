class_name PlayerCharacter
extends CharacterBody2D
## 《醺》玩家角色（契约 4.1）
## 俯视角移动：WASD 走位、空格翻滚（0.22s 位移 + 无敌帧，冷却 0.7s）、
## 鼠标左键普攻（0.35s 冷却，朝鼠标方向发 attack_requested）。
## v1.13：最小可行跳跃 + 离地高度/空中状态；空中翻滚（复用 dodge 键）；
## 通用格挡（block 键，按住正面减伤 70%）。
## v1.14：格挡值 5 格与破防喘气 2.5 秒；霸体免控减伤 30%（更高减伤取最高不叠加）；
## 普通受击硬直 0.45 秒，受击保护仅简单难度。
## 带 Camera 子节点；美术：优先加载 assets/art/chars/hero_{down,up,left,right}.png
## 四向精灵表（4 帧行走），缺失时回退到 hero_painter.gd 的精细程序化像素绘制
## （正常比例旧袍人物：发丝、衣褶、腰带、剑鞘、酒葫芦、四向五官）。
## 附加表现：攻击剑气弧光、翻滚残影与尘土、受击闪白、脚底多层影、无敌微光。

signal health_changed(hp: int, max_hp: int)
signal mana_changed(mp: int, max_mp: int)
signal stamina_changed(current: float, max_value: float)
signal stamina_denied
signal died
signal attack_requested(origin: Vector2, direction: Vector2, damage: int, reach: float)

const HeroPainter = preload("res://scripts/player/hero_painter.gd")
const HdPixel = preload("res://scripts/systems/hd_pixel.gd")
const HdHeroPainter = preload("res://scripts/player/hd_hero_painter.gd")
const HdBattleScene = preload("res://scripts/battle/hd_pixel_battle_scene.gd")

# —— 手感数值（契约 4.1 / 计划书 7.3）——
const DODGE_DURATION := 0.22
const DODGE_COOLDOWN := 0.7
const DODGE_SPEED := 560.0
const ATTACK_COOLDOWN := 0.35
const ATTACK_REACH := 90.0
# —— Demo 战斗手感：普攻分段（前摇 0.06 / 有效窗 0.10 / 后摇 0.19，总 0.35）——
const ATTACK_WINDUP := 0.06    # 前摇：起手判定前，不可取消
const ATTACK_ACTIVE := 0.10    # 有效窗：挥砍判定时段
const ATTACK_RECOVERY := 0.19 # 后摇：收招段，地面闪避可取消本段
const ATTACK_TOTAL := ATTACK_WINDUP + ATTACK_ACTIVE + ATTACK_RECOVERY
# —— 输入缓冲：普攻/翻滚/跳跃按下后保留 0.12s，超时丢弃，冷却/后摇结束后消费 ——
const INPUT_BUFFER_WINDOW := 0.12
# —— 精准格挡：真实抬盾后 0.14s 判定窗；窗内 0 伤害、不增格挡值、不硬直 ——
const PERFECT_BLOCK_WINDOW := 0.14
const PERFECT_BLOCK_HITSTOP := 0.09
const HIT_INVINCIBLE_TIME := 0.35
const HIT_FLASH_TIME := 0.16
const HIT_STUN_TIME := 0.45  # 普通受击硬直 0.45 秒（v1.14 计划书 7.3 / 附录 E）
const KNOCKBACK_SPEED := 300.0
const DEFAULT_SPEED := 220.0
# —— v1.13 跳跃 / 离地高度（7.3 跳跃可躲地面技能、跨矮沟）——
const JUMP_VELOCITY := 380.0
const GRAVITY := 1100.0
const MAX_JUMPS_BASE := 1          # 拿糟魂酿前单段跳（7.3）
const MAX_JUMPS_DOUBLE := 2       # 二段跳解锁后上限；工程暂无二段跳获取途径，钩子预留
# —— v1.13 空中翻滚（7.3 / 附录 E）——
const AIR_DODGE_DISTANCE := 72.0  # 约一个身位（人物高 76px）
const AIR_DODGE_DURATION := 0.22
const AIR_DODGE_AFTERIMAGE := 0.15  # 水墨残影时长（秒）
# —— v1.13 通用格挡（7.3 / 附录 E）——
const BLOCK_DAMAGE_TAKEN := 0.30   # 正面普通伤害 −70%（承受 30%）
const BLOCK_SPEED_MULT := 0.55     # 格挡移速 −45%
const BLOCK_HITSTOP := 0.05        # 挡下伤害顿帧（秒）；顿帧钩子，暂无全局 hitstop 管线
const BLOCK_FRONT_DOT := 0.17      # 正面弧 ≈ 80°：点积 ≥ 此值算正面
# —— v1.14 格挡值 / 破防喘气 / 霸体（7.3 / 7.6 / 附录 E）——
const BLOCK_MAX_STACKS := 5        # 格挡值上限 5 格
const BLOCK_MULTI_WINDOW := 0.5    # 同招多段去重窗口（秒）
const GUARD_BREAK_DURATION := 2.5   # 破防喘气持续秒数
const BLOCK_DECAY_DELAY := 4.0      # 停止格挡后开始衰减的延迟（秒）
const BLOCK_DECAY_INTERVAL := 1.0   # 格挡值衰减间隔（秒）
const BLOCK_DECAY_AMOUNT := 1       # 每个间隔扣除的格数
const SUPER_ARMOR_DAMAGE_TAKEN := 0.70  # 霸体默认受伤系数：减伤 30%（受伤 70%）

const STAMINA_MAX := 100.0
const STAMINA_REGEN_DELAY := 0.8
const STAMINA_REGEN_COMBAT := 18.0
const STAMINA_REGEN_IDLE := 30.0
const STAMINA_COST_DODGE := 20.0
const STAMINA_COST_AIR_DODGE := 25.0
const STAMINA_COST_JUMP := 10.0
const STAMINA_COST_DOUBLE_JUMP := 15.0
const STAMINA_COST_MULT_EASY := 0.8
# 难度无敌帧（7.7 表）：简单 0.40 / 普通 0.30 / 困难 0.22 / 地狱 0.16
const DIFFICULTY_IFRAMES := {"easy": 0.40, "normal": 0.30, "hard": 0.22, "hell": 0.16}
# —— 醉意派生 / 霸体（M3-3，计划书 §8.4）——
const SUPER_ARMOR_DURATION := 3.0   # 跨入大醉档获得 3 秒霸体
const DODGE_COMBO_WINDOW := 0.6     # 翻滚结束后派生可用窗口（秒）
const COMBO_DAMAGE_MULT := 1.25     # 醉步追斩倍率（在普攻结算上只乘一次）
const COMBO_REACH_MULT := 1.18      # 醉步追斩范围加成

# —— 美术常量 ——
const SPRITE_DIRS := ["down", "left", "right", "up"]
const SPRITE_FRAME_TIME := 0.10
const SPRITE_TARGET_HEIGHT := 76.0
const DUST_LIFE := 0.42
const DUST_SPAWN_INTERVAL := 0.026

# —— 外部可读状态 ——
var input_enabled: bool = true
## 角色状态：idle / frenzy（祟醒失控模板，M3b）
var state: String = "idle"
var hp: int = 1000
var max_hp: int = 1000
var mp: int = 120
var max_mp: int = 120
var attack_power: int = 120
var move_speed: float = DEFAULT_SPEED
var stamina: float = STAMINA_MAX
var max_stamina: float = STAMINA_MAX
var _stamina_regen_delay_left: float = 0.0

# —— 内部状态 ——
var _rm: Node = null
var _dead := false
var _dodge_timer := 0.0
var _dodge_cooldown := 0.0
var _dodge_dir := Vector2.ZERO
var _invincible_timer := 0.0
var _attack_cooldown := 0.0
var _attack_swing := 0.0
var _attack_dir := Vector2.DOWN
# —— 普攻阶段：none / windup / active / recovery ——
var _atk_phase: String = "none"
var _atk_phase_timer: float = 0.0
# —— 输入缓冲（动作 -> 剩余缓冲秒数；0 = 无缓冲）——
var _buffer_attack: float = 0.0
var _buffer_dodge: float = 0.0
var _buffer_jump: float = 0.0
var _buffer_dodge_dir: Vector2 = Vector2.ZERO
# —— 精准格挡：抬盾后剩余判定窗；回执最近一次受击是否为精准格挡 ——
var _block_raise_timer: float = 0.0
var last_hit_perfect: bool = false
var _perfect_block_fx_timer: float = 0.0
var _hit_flash := 0.0
var _hit_stun := 0.0
var _knockback_velocity := Vector2.ZERO
var _facing := Vector2.DOWN
# —— v1.13 跳跃 / 空中状态 ——
## 难度（7.7）：默认从 GameState.settings.difficulty 读取；显式赋值时以赋值为准（供测试/特殊模式覆盖）。
var difficulty: String:
	get:
		if _difficulty_override != "":
			return _difficulty_override
		var gs: Node = get_node_or_null("/root/GameState")
		if gs != null and gs.has_method("get_difficulty"):
			return str(gs.call("get_difficulty"))
		return "normal"
	set(value):
		_difficulty_override = str(value).strip_edges()
var _difficulty_override: String = ""
var z_height: float = 0.0          # 离地高度（px），0 为贴地
var vz: float = 0.0                 # 垂直速度（上升为正）
var is_airborne: bool = false
var double_jump_unlocked: bool = false
var _jumps_used: int = 0
# —— B 方案 2.5D 高度分层（§3.2）——
var support_height: float = 0.0     # 当前脚下支撑面高度（px）
var _current_platform_id: String = ""
var body_height: float = 76.0       # 身体高度，与 SPRITE_TARGET_HEIGHT 对齐
var _platforms: Array = []          # 本区平台表（标准化字典数组）
var height_system_enabled: bool = true
# —— v1.13 空中翻滚 ——
var _air_dodge_used: bool = false  # 本轮离地是否已用过空中翻滚
var _air_dodge_timer: float = 0.0
var _air_dodge_dir := Vector2.ZERO
# —— v1.13 通用格挡 ——
var is_blocking: bool = false
var _block_hitstop_timer: float = 0.0
var _block_ring_timer: float = 0.0
var _air_afterimage_timer: float = 0.0
# —— v1.14 格挡值 / 破防喘气 ——
var block_stacks: int = 0               # 当前格挡值（0..5）
var guard_break_timer: float = 0.0      # >0 即破防喘气中
var _block_gain_windows: Dictionary = {}  # 招式 move_id -> 同招多段去重窗口剩余秒数
var _block_stop_timer: float = 0.0       # 停止格挡累计时长
var _block_decay_accum: float = 0.0      # 衰减间隔累计
var _guard_break_fx_timer: float = 0.0   # 喘气碎裂表现时长
var _land_dust_timer: float = 0.0        # 落地尘土表现时长（成图 2.18）
var face_swap_timer: float = 0.0         # CH1-05：千面假人「贴假脸」后方向反转剩余秒数
# —— 祟醒失控（M3b）——
var _frenzy: bool = false
var _frenzy_origin: Vector2 = Vector2.ZERO
var _frenzy_target: Vector2 = Vector2.ZERO
var _frenzy_action_done: bool = false
var _frenzy_behavior: String = ""
# —— 霸体 / 醉步派生（M3-3）——
var super_armor_timer: float = 0.0        # >0 即处于霸体（3 秒）
var _armor_dr_taken: float = 1.0         # 当前霸体来源受伤系数（多来源取最小值）
var last_attack_variant: String = ""      # 最近一次普攻的招式派生标识（""=普攻）
var _dodge_combo_window: float = 0.0      # 翻滚结束后的派生可用窗口
var _prev_tier_id: String = ""            # 上一醉意档（跨档触发霸体用）
var _was_dodging: bool = false
var _anim_time := 0.0
var _moving := false
var _trail: Array = []  # 闪避拖影 [{pos: Vector2, life: float, facing: int, dir: Vector2}]
var _warned_missing := false
var _walk_fx_time := 0.0
var _dust: Array = []   # 尘土粒子 [{pos, vel, life, age, radius, tint}]
var _dust_spawn_timer := 0.0
var _hero_tex: Array = []      # 四向行走精灵贴图（缺失为 null）
var _hero_cells: Array = []    # 每向 {cell: Vector2, cols: int, rows: int}
var _hero_idle: Array = []     # 四向待机贴图（可选）
var _hero_idle_cells: Array = []
var _hero_atk: Array = []      # 四向攻击贴图（可选）
var _hero_atk_cells: Array = []
var _sprite_checked := false
var _sprite_loaded := false


## 兜底键位注册（与 InputSetup 一致；仅在动作缺失时补上，不覆盖已有映射）
func _ensure_input_actions() -> void:
	var key_actions: Dictionary = {
		"move_up": KEY_W, "move_down": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
		"dodge": KEY_SPACE, "block": KEY_SHIFT, "press_line": KEY_C, "jump": KEY_K,
	}
	for action_name in key_actions.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			var ev := InputEventKey.new()
			ev.physical_keycode = key_actions[action_name]
			InputMap.action_add_event(action_name, ev)
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
	if InputMap.action_get_events("attack").is_empty():
		var mouse_ev := InputEventMouseButton.new()
		mouse_ev.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", mouse_ev)


func _ready() -> void:
	# 输入动作由 InputSetup 在代码中注册；若 Main 尚未调用则此处兜底，避免无按键映射
	_ensure_input_actions()
	_rm = get_node_or_null("/root/RuleManager")
	_load_hero_sprites()
	_load_from_state()
	if not GameState.hp_changed.is_connected(_on_state_changed):
		GameState.hp_changed.connect(_on_state_changed)
	if not GameState.state_changed.is_connected(_on_state_changed):
		GameState.state_changed.connect(_on_state_changed)
	# M3b：接入祟醒失控模板（GM 信号 → 自动走位/结束回原位）
	var gm := get_node_or_null("/root/GhostManager")
	if gm != null:
		if not gm.frenzy_action_requested.is_connected(_on_frenzy_started):
			gm.frenzy_action_requested.connect(_on_frenzy_started)
		if not gm.frenzy_ended.is_connected(_on_frenzy_ended):
			gm.frenzy_ended.connect(_on_frenzy_ended)
	queue_redraw()


func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	_tick_stamina(delta)
	if _dead:
		velocity = Vector2.ZERO
		_moving = false
		queue_redraw()
		return

	# —— 祟醒失控：玩家不可控，自动走向本区忌讳物执行一次动作（§3.5.9 行 283）——
	if _frenzy:
		_process_frenzy(delta)
		move_and_slide()
		queue_redraw()
		return

	# —— 读取输入（禁用输入时只保留翻滚收尾与物理/受击）——
	var input_dir := Vector2.ZERO
	if input_enabled:
		input_dir = Vector2(
			Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
			Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
		)
		if face_swap_timer > 0.0:
			# CH1-05：被贴假脸后左右方向反转（1.5 秒）
			input_dir.x = -input_dir.x
		# 输入缓冲：按下瞬间不可用则登记，冷却/后摇结束后由 _consume_buffer 消费；超时丢弃
		if Input.is_action_just_pressed("attack"):
			if _can_start_attack():
				try_attack()
			else:
				_buffer_attack = INPUT_BUFFER_WINDOW
		if Input.is_action_just_pressed("jump"):
			if _can_jump():
				try_jump()
			else:
				_buffer_jump = INPUT_BUFFER_WINDOW
		# 格挡：按住 block 进入姿态；松开收招（仅地面可格挡）
		_update_block_state(Input.is_action_pressed("block"))
		if Input.is_action_just_pressed("dodge"):
			var dd: Vector2 = input_dir.normalized() if input_dir.length() > 0.01 else _facing
			if is_airborne:
				if _can_air_dodge():
					try_air_dodge(dd)
				else:
					_buffer_dodge = INPUT_BUFFER_WINDOW
					_buffer_dodge_dir = dd
			else:
				if _can_dodge():
					try_dodge(dd)
				else:
					_buffer_dodge = INPUT_BUFFER_WINDOW
					_buffer_dodge_dir = dd
		_consume_buffer(delta)

	# —— 垂直高度积分：上升 / 下落 / 落地 ——
	_integrate_vertical(delta)

	# —— 位移：破防喘气 > 受击硬直 > 空中翻滚 > 地面翻滚 > 格挡走步 > 常规移动 ——
	if guard_break_timer > 0.0:
		velocity = Vector2.ZERO
		_moving = false
	elif _hit_stun > 0.0:
		velocity = _knockback_velocity
		_moving = false
	elif _air_dodge_timer > 0.0:
		# 空中翻滚：水平位移约一个身位，垂直速度 vz 不变（不碰 vz）
		velocity = _air_dodge_dir * (AIR_DODGE_DISTANCE / AIR_DODGE_DURATION)
		_moving = false
		if _trail.is_empty() or global_position.distance_to(_trail[_trail.size() - 1]["pos"]) > 7.0:
			_trail.append({"pos": global_position, "life": AIR_DODGE_AFTERIMAGE, "facing": _get_facing4(), "dir": _air_dodge_dir, "h": z_height})
	elif _dodge_timer > 0.0:
		velocity = _dodge_dir * DODGE_SPEED
		_moving = false
		# 记录拖影（携带朝向，供残影剪影/贴图使用）
		if _trail.is_empty() or global_position.distance_to(_trail[_trail.size() - 1]["pos"]) > 7.0:
			_trail.append({"pos": global_position, "life": DODGE_DURATION, "facing": _get_facing4(), "dir": _dodge_dir, "h": z_height})
		# 脚下扬尘
		_dust_spawn_timer -= delta
		if _dust_spawn_timer <= 0.0:
			_dust_spawn_timer = DUST_SPAWN_INTERVAL
			_spawn_dodge_dust(2)
	elif input_dir.length() > 0.01:
		var dir: Vector2 = input_dir.normalized()
		# 移速 = 基础移速 × 醉意档位移速系数（v13 口径；酒无移速 buff）× 格挡减速
		var speed_mult: float = GameState.intox_speed_mult()
		if is_blocking:
			speed_mult *= BLOCK_SPEED_MULT
		velocity = dir * move_speed * speed_mult
		if not is_blocking:
			_facing = dir
		_moving = true
		# 行走时偶尔踢起细尘
		_walk_fx_time -= delta
		if _walk_fx_time <= 0.0:
			_walk_fx_time = 0.16
			_spawn_walk_dust()
	else:
		velocity = Vector2.ZERO
		_moving = false

	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_SPEED * 5.0 * delta)
	move_and_slide()

	# —— B 方案：走出平台边缘：支撑面下降超过容差时转入下落，保留当前 z_height ——
	if height_system_enabled and not _platforms.is_empty() and not is_airborne:
		var new_support: float = HeightRules.support_height_at(_platforms, global_position, z_height)
		if new_support < z_height - 8.0:
			is_airborne = true
			vz = 0.0
		support_height = new_support

	# 朝向已由 WASD 移动方向 / 攻击方向设定；不再跟随鼠标指针
	queue_redraw()


func _tick_timers(delta: float) -> void:
	_anim_time += delta
	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - delta)
	if _dodge_cooldown > 0.0:
		_dodge_cooldown = maxf(0.0, _dodge_cooldown - delta)
	if _air_dodge_timer > 0.0:
		_air_dodge_timer = maxf(0.0, _air_dodge_timer - delta)
	if _block_hitstop_timer > 0.0:
		_block_hitstop_timer = maxf(0.0, _block_hitstop_timer - delta)
	if _block_ring_timer > 0.0:
		_block_ring_timer = maxf(0.0, _block_ring_timer - delta)
	if _air_afterimage_timer > 0.0:
		_air_afterimage_timer = maxf(0.0, _air_afterimage_timer - delta)
	# —— v1.14 格挡值 / 破防喘气倒计时与衰减 ——
	if not _block_gain_windows.is_empty():
		for key in _block_gain_windows.keys():
			var remain: float = float(_block_gain_windows[key]) - delta
			if remain <= 0.0:
				_block_gain_windows.erase(key)
			else:
				_block_gain_windows[key] = remain
	if _guard_break_fx_timer > 0.0:
		_guard_break_fx_timer = maxf(0.0, _guard_break_fx_timer - delta)
	if _land_dust_timer > 0.0:
		_land_dust_timer = maxf(0.0, _land_dust_timer - delta)
	if face_swap_timer > 0.0:
		face_swap_timer = maxf(0.0, face_swap_timer - delta)
	if guard_break_timer > 0.0:
		guard_break_timer = maxf(0.0, guard_break_timer - delta)
		if guard_break_timer <= 0.0:
			# 喘气结束：清空格挡值与衰减累计，回到可操作状态
			block_stacks = 0
			_block_stop_timer = 0.0
			_block_decay_accum = 0.0
	else:
		_tick_block_decay(delta)
	if _invincible_timer > 0.0:
		_invincible_timer = maxf(0.0, _invincible_timer - delta)
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _attack_swing > 0.0:
		_attack_swing = maxf(0.0, _attack_swing - delta)
	# 普攻阶段推进：前摇 -> 有效窗 -> 后摇 -> 收招
	if _atk_phase != "none":
		_atk_phase_timer -= delta
		if _atk_phase_timer <= 0.0:
			_advance_attack_phase()
	# 精准格挡判定窗（只在持盾姿态内递减；松开再抬盾才重新开启）
	if _block_raise_timer > 0.0:
		_block_raise_timer = maxf(0.0, _block_raise_timer - delta)
	if _perfect_block_fx_timer > 0.0:
		_perfect_block_fx_timer = maxf(0.0, _perfect_block_fx_timer - delta)
	if _hit_stun > 0.0:
		_hit_stun = maxf(0.0, _hit_stun - delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	# —— 霸体倒计时（M3-3）——
	if super_armor_timer > 0.0:
		super_armor_timer = maxf(0.0, super_armor_timer - delta)
		if super_armor_timer <= 0.0:
			_armor_dr_taken = 1.0
	# —— 醉步派生窗口（翻滚结束后开启，半醉及以上可用）——
	if _dodge_combo_window > 0.0:
		_dodge_combo_window = maxf(0.0, _dodge_combo_window - delta)
	# 翻滚结束沿检测：本轮不再翻滚且上一轮在翻滚 → 打开派生窗口
	if _was_dodging and not is_dodging() and GameState.intox_tier() >= 2:
		# M4-3：t2 手快连击窗口 +0.3 秒
		var combo_add := 0.0
		var ts: Variant = GameState.get("talent_system")
		if ts != null:
			combo_add = ts.combo_window_add()
		_dodge_combo_window = DODGE_COMBO_WINDOW + combo_add
	_was_dodging = is_dodging()
	# 跨档进入大醉 → 触发一次 3 秒霸体（默认减伤 30%）；离开后再进可再次触发
	var cur_tier: int = GameState.intox_tier()
	if cur_tier == 3 and _prev_tier_id != "drunk":
		apply_super_armor(SUPER_ARMOR_DURATION, SUPER_ARMOR_DAMAGE_TAKEN)
	_prev_tier_id = "drunk" if cur_tier == 3 else ""
	# 受击闪白（程序化绘制用 _hit_flash 做白化；贴图模式额外用亮度提升近似闪白）
	if _hit_flash > 0.0:
		var k: float = clampf(_hit_flash / HIT_FLASH_TIME, 0.0, 1.0)
		self_modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.85, 1.7, 1.6), k)
	elif self_modulate != Color.WHITE:
		self_modulate = Color.WHITE
	# 闪避拖影寿命
	for i in range(_trail.size() - 1, -1, -1):
		_trail[i]["life"] = float(_trail[i]["life"]) - delta
		if float(_trail[i]["life"]) <= 0.0:
			_trail.remove_at(i)
	# 尘土粒子
	if not _dust.is_empty():
		for i in range(_dust.size() - 1, -1, -1):
			var d: Dictionary = _dust[i]
			d["age"] = float(d["age"]) + delta
			if float(d["age"]) >= float(d["life"]):
				_dust.remove_at(i)
				continue
			d["pos"] = (d["pos"] as Vector2) + (d["vel"] as Vector2) * delta
			d["vel"] = (d["vel"] as Vector2) * (1.0 - 2.2 * delta)


# ——————————————————————————————— 精灵表加载 ———————————————————————————————

func _load_hero_sprites() -> void:
	if _sprite_checked:
		return
	_sprite_checked = true
	_hero_tex.clear()
	_hero_cells.clear()
	_hero_idle.clear()
	_hero_idle_cells.clear()
	_hero_atk.clear()
	_hero_atk_cells.clear()
	_sprite_loaded = false
	for dir_name in SPRITE_DIRS:
		var tex: Texture2D = _load_texture_safe("res://assets/art/chars/hero_%s.png" % dir_name)
		_hero_tex.append(tex)
		_hero_cells.append(_infer_sheet(tex) if tex != null else {})
		if tex != null:
			_sprite_loaded = true
		var idle_tex: Texture2D = _load_texture_safe("res://assets/art/chars/hero_%s_idle.png" % dir_name)
		_hero_idle.append(idle_tex)
		_hero_idle_cells.append(_infer_sheet(idle_tex) if idle_tex != null else {})
		var atk_tex: Texture2D = _load_texture_safe("res://assets/art/chars/hero_%s_attack.png" % dir_name)
		_hero_atk.append(atk_tex)
		_hero_atk_cells.append(_infer_sheet(atk_tex) if atk_tex != null else {})


func _infer_sheet(tex: Texture2D) -> Dictionary:
	if tex == null:
		return {}
	var w: float = float(tex.get_width())
	var h: float = float(tex.get_height())
	var cols: int = 4
	var cell_w: float = w / float(cols)
	# 支持 4×1、4×4（按 64×80 或 48×64 单格）等排布，自动推断行数
	var rows: int = int(round(h / maxf(1.0, cell_w * 1.25)))
	if rows < 1 or absf(h / float(maxi(1, rows)) / maxf(1.0, cell_w * 1.25) - 1.0) > 0.14:
		rows = 1
	var cell_h: float = h / float(rows)
	return {"cell": Vector2(cell_w, cell_h), "cols": cols, "rows": rows}


func _load_texture_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	# 素材尚未被 Godot 导入时，直接读 PNG 兜底
	var abs_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.new()
		if img.load(abs_path) == OK:
			return ImageTexture.create_from_image(img)
	return null


# ——————————————————————————————— 外部接口 ———————————————————————————————

func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	if not enabled:
		_moving = false


## 注入本区平台表（标准化字典数组）；由大世界 / 战斗管理器在生成玩家后调用。
## 未离地时把支撑面同步为当前脚下最高平台。
func set_platforms(platforms: Array) -> void:
	_platforms = platforms.duplicate()
	if not is_airborne:
		support_height = HeightRules.support_height_at(_platforms, global_position, z_height)


## 读回当前平台表（调试 / 外部查询用）。
func get_platforms() -> Array:
	return _platforms


func is_dead() -> bool:
	return _dead


## 读回 GameState 的 hp/mp/属性（存档读取、升级后调用）
func sync_from_game_state() -> void:
	_load_from_state()
	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)


## 重置到指定位置并恢复可操作（失败回世界 / 世界重置用）。
## 生命从 GameState 读取；若为 0（刚死亡）则回满，避免原地复活即死。
func reset_state(pos: Vector2, preserve_vitals: bool = false) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	_dead = false
	input_enabled = true
	_dodge_timer = 0.0
	_dodge_cooldown = 0.0
	_invincible_timer = 0.0
	_attack_cooldown = 0.0
	_attack_swing = 0.0
	_atk_phase = "none"
	_atk_phase_timer = 0.0
	_buffer_attack = 0.0
	_buffer_dodge = 0.0
	_buffer_jump = 0.0
	_buffer_dodge_dir = Vector2.ZERO
	_block_raise_timer = 0.0
	last_hit_perfect = false
	_perfect_block_fx_timer = 0.0
	_hit_flash = 0.0
	_hit_stun = 0.0
	_knockback_velocity = Vector2.ZERO
	# v1.13 空中 / 格挡状态复位
	z_height = 0.0
	vz = 0.0
	is_airborne = false
	_jumps_used = 0
	_air_dodge_used = false
	_air_dodge_timer = 0.0
	# B 方案：支撑面 / 平台记录复位；平台表不清空（沿用本区或由外部重新注入）
	support_height = 0.0
	_current_platform_id = ""
	is_blocking = false
	_block_hitstop_timer = 0.0
	_block_ring_timer = 0.0
	_air_afterimage_timer = 0.0
	# v1.14 格挡值 / 破防喘气 / 霸体复位（复活 / 切场景 / 读档不跨战斗残留）
	block_stacks = 0
	guard_break_timer = 0.0
	_block_gain_windows.clear()
	_block_stop_timer = 0.0
	_block_decay_accum = 0.0
	_guard_break_fx_timer = 0.0
	_land_dust_timer = 0.0
	super_armor_timer = 0.0
	_armor_dr_taken = 1.0
	last_attack_variant = ""
	_dodge_combo_window = 0.0
	_prev_tier_id = ""
	_was_dodging = false
	reset_stamina()
	_trail.clear()
	_dust.clear()
	_dust_spawn_timer = 0.0
	_facing = Vector2.DOWN
	_moving = false
	self_modulate = Color.WHITE
	_frenzy = false
	state = "idle"
	_frenzy_action_done = false
	_load_from_state()
	if hp <= 0:
		# 新游戏/重置：回满；读档保真（preserve_vitals）时至少留 1 点，避免读档即死
		hp = max_hp if not preserve_vitals else 1
	_sync_state()
	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)
	queue_redraw()


func _spend_stamina(amount: float) -> bool:
	if _dead:
		return false
	var cost: float = amount * _stamina_cost_mult()
	if stamina < cost:
		stamina_denied.emit()
		_push_stamina_denied()
		return false
	stamina = maxf(0.0, stamina - cost)
	_stamina_regen_delay_left = STAMINA_REGEN_DELAY
	stamina_changed.emit(stamina, max_stamina)
	_push_stamina_state()
	return true


func _tick_stamina(delta: float) -> void:
	if _dead:
		return
	if _stamina_regen_delay_left > 0.0:
		_stamina_regen_delay_left = maxf(0.0, _stamina_regen_delay_left - delta)
		return
	if stamina >= max_stamina:
		_push_stamina_state()
		return
	var rate: float = STAMINA_REGEN_COMBAT if GameState.in_battle else STAMINA_REGEN_IDLE
	var before: float = stamina
	stamina = minf(max_stamina, stamina + rate * delta)
	if not is_equal_approx(before, stamina):
		stamina_changed.emit(stamina, max_stamina)
		_push_stamina_state()


func get_stamina_ratio() -> float:
	return clampf(stamina / maxf(max_stamina, 1.0), 0.0, 1.0)


func reset_stamina() -> void:
	stamina = max_stamina
	_stamina_regen_delay_left = 0.0
	stamina_changed.emit(stamina, max_stamina)
	_push_stamina_state()


func _stamina_cost_mult() -> float:
	return STAMINA_COST_MULT_EASY if difficulty == "easy" else 1.0


func _is_battle_player() -> bool:
	var node: Node = get_parent()
	while node != null:
		if node.name == "Battle":
			return true
		node = node.get_parent()
	return false


func _stamina_authoritative() -> bool:
	return GameState.in_battle == _is_battle_player()


func _push_stamina_state() -> void:
	if not _stamina_authoritative():
		return
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if not is_equal_approx(float(gs.get("stamina")), stamina):
		gs.set("stamina", stamina)
	if not is_equal_approx(float(gs.get("max_stamina")), max_stamina):
		gs.set("max_stamina", max_stamina)
	var emitted: float = float(gs.get("stamina_emitted"))
	if gs.has_signal("stamina_changed") and not is_equal_approx(round(emitted), round(stamina)):
		gs.set("stamina_emitted", stamina)
		gs.stamina_changed.emit(stamina, max_stamina)


func _push_stamina_denied() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if gs.has_signal("stamina_denied"):
		gs.stamina_denied.emit()


func get_attack_damage() -> int:
	# 攻击加成 = 醉意档位攻击倍率 + 高粱烧攻击 buff（只在这一层乘一次，战斗管理器不重复叠加）
	var mult: float = GameState.intox_atk_mult()
	var fx := get_node_or_null("/root/WineEffects")
	if fx != null:
		mult += fx.get_damage_multiplier([]) - 1.0
	var value: float = float(attack_power) * mult
	return maxi(0, int(round(value)))


## 暴击率：基础 crit_rate + 醉意暴击追加（%），钳制 0..100。
func get_crit_chance() -> float:
	var crit: float = GameState.crit_rate * 100.0
	crit += GameState.intox_crit_add() * 100.0
	return clampf(crit, 0.0, 100.0)


## 普攻：朝当前 WASD 输入方向（无输入时沿当前朝向）发 attack_requested(origin, direction, damage, reach)。
## 返回是否成功出手（冷却中 / 死亡返回 false）。
## 半醉及以上、翻滚结束窗口内出手走「醉步追斩」派生：倍率/范围更高，其余结算流程一致。
## 普攻是否可立即起手（缓冲消费与直连输入共用此闸门）。
func _can_start_attack() -> bool:
	return not _dead and _attack_cooldown <= 0.0 and not _frenzy and not is_blocking and not is_control_locked()


## 地面翻滚是否可立即触发；前摇/有效窗进行中不可取消，仅后摇段可被翻滚取消。
func _can_dodge() -> bool:
	if _dead or _frenzy or is_blocking or is_control_locked():
		return false
	if _dodge_cooldown > 0.0 or _dodge_timer > 0.0:
		return false
	if _atk_phase == "windup" or _atk_phase == "active":
		return false
	return true


## 空中翻滚是否可立即触发。
func _can_air_dodge() -> bool:
	if _dead or _frenzy or not input_enabled or _is_control_locked():
		return false
	if not is_in_air() or _air_dodge_used:
		return false
	return true


## 跳跃是否可立即起跳。
func _can_jump() -> bool:
	if _dead or _frenzy or not input_enabled or is_blocking or is_control_locked():
		return false
	var max_jumps: int = MAX_JUMPS_DOUBLE if double_jump_unlocked else MAX_JUMPS_BASE
	return _jumps_used < max_jumps


## 消费缓冲：递减缓冲计时，过期丢弃；闸门打开则触发对应动作并清缓冲。
func _consume_buffer(delta: float) -> void:
	if _buffer_attack > 0.0:
		_buffer_attack = maxf(0.0, _buffer_attack - delta)
		if _buffer_attack > 0.0 and _can_start_attack():
			if try_attack():
				_buffer_attack = 0.0
	if _buffer_dodge > 0.0:
		_buffer_dodge = maxf(0.0, _buffer_dodge - delta)
		if _buffer_dodge > 0.0:
			if is_airborne:
				if _can_air_dodge() and try_air_dodge(_buffer_dodge_dir):
					_buffer_dodge = 0.0
			elif _can_dodge() and try_dodge(_buffer_dodge_dir):
				_buffer_dodge = 0.0
	if _buffer_jump > 0.0:
		_buffer_jump = maxf(0.0, _buffer_jump - delta)
		if _buffer_jump > 0.0 and _can_jump():
			if try_jump():
				_buffer_jump = 0.0


## 普攻阶段推进：前摇 -> 有效窗 -> 后摇 -> 收招。
func _advance_attack_phase() -> void:
	match _atk_phase:
		"windup":
			_atk_phase = "active"
			_atk_phase_timer = ATTACK_ACTIVE
		"active":
			_atk_phase = "recovery"
			_atk_phase_timer = ATTACK_RECOVERY
		"recovery":
			_atk_phase = "none"
			_atk_phase_timer = 0.0
		_:
			_atk_phase = "none"
			_atk_phase_timer = 0.0


## 当前普攻阶段（none / windup / active / recovery），供测试与取消规则读取。
func attack_phase() -> String:
	return _atk_phase


func try_attack() -> bool:
	if _dead or _attack_cooldown > 0.0 or _frenzy or is_blocking or is_control_locked():
		return false
	var combo: bool = _dodge_combo_window > 0.0 and GameState.intox_tier() >= 2
	var damage: int = get_attack_damage()
	var reach: float = ATTACK_REACH
	last_attack_variant = ""
	if combo:
		damage = int(round(float(damage) * COMBO_DAMAGE_MULT))
		reach *= COMBO_REACH_MULT
		last_attack_variant = "drunk_step"
		_dodge_combo_window = 0.0
	var dir: Vector2 = Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	)
	if dir.length() < 0.01:
		dir = _facing
	if dir.length() < 0.001:
		dir = Vector2.DOWN
	dir = dir.normalized()
	_facing = dir
	_attack_dir = dir
	# M4-3：t2 手快攻速 +12%（冷却按攻速倍率折算）
	var atk_speed_mult := 1.0
	var ts: Variant = GameState.get("talent_system")
	if ts != null:
		atk_speed_mult = ts.attack_speed_mult()
	_attack_cooldown = ATTACK_COOLDOWN / maxf(atk_speed_mult, 0.01)
	_atk_phase = "windup"
	_atk_phase_timer = ATTACK_WINDUP
	_attack_swing = ATTACK_TOTAL
	attack_requested.emit(global_position, dir, damage, reach)
	return true


## 翻滚：0.22s 位移 + 无敌帧，冷却 0.7s（从触发时计）。返回是否成功。
## 地面翻滚只能取消普攻后摇；前摇/有效窗进行中拒绝触发。
func try_dodge(direction: Vector2 = Vector2.ZERO) -> bool:
	if _dead or _dodge_cooldown > 0.0 or _dodge_timer > 0.0 or _frenzy or is_blocking or is_control_locked():
		return false
	if _atk_phase == "windup" or _atk_phase == "active":
		return false
	var dir: Vector2 = direction
	if dir.length() < 0.01:
		dir = _facing
	if dir.length() < 0.01:
		dir = Vector2.DOWN
	if not _spend_stamina(STAMINA_COST_DODGE):
		return false
	_dodge_dir = dir.normalized()
	# v13 竹叶青为闪避率 buff，不改翻滚时长/冷却（旧 duration/cooldown 倍率口径已移除）
	var dodge_duration: float = DODGE_DURATION
	var dodge_cooldown: float = DODGE_COOLDOWN
	_dodge_timer = dodge_duration
	_dodge_cooldown = dodge_cooldown
	_facing = _dodge_dir
	_hit_stun = 0.0
	_knockback_velocity = Vector2.ZERO
	# 取消普攻后摇（仅后摇段可达此处）
	if _atk_phase == "recovery":
		_atk_phase = "none"
		_atk_phase_timer = 0.0
		_attack_swing = 0.0
	_trail.append({"pos": global_position, "life": DODGE_DURATION, "facing": _get_facing4(), "dir": _dodge_dir, "h": z_height})
	_spawn_dodge_dust(4)
	return true


func is_dodging() -> bool:
	return _dodge_timer > 0.0


# ——————————————————————————————— v1.13 跳跃 / 空中状态 ———————————————————————————————

## 按难度取闪避无敌帧（7.7 表：0.40 / 0.30 / 0.22 / 0.16）。地面与空中翻滚共用此档。
func get_dodge_iframe() -> float:
	return float(DIFFICULTY_IFRAMES.get(difficulty, DIFFICULTY_IFRAMES["normal"]))


## 是否离地（空中）。站在平台上时 z_height 等于支撑面，不算在空中。
func is_in_air() -> bool:
	return is_airborne or z_height > support_height + 0.5


## 设置二段跳是否解锁（7.3：拿糟魂酿后二段跳；工程暂无获取途径，钩子预留）。
func set_double_jump_unlocked(unlocked: bool) -> void:
	double_jump_unlocked = unlocked


## 跳跃：地面起跳；二段跳解锁后空中可再跳一次。返回是否成功起跳。
func try_jump() -> bool:
	if _dead or _frenzy or not input_enabled or is_blocking or is_control_locked():
		return false
	var max_jumps: int = MAX_JUMPS_DOUBLE if double_jump_unlocked else MAX_JUMPS_BASE
	if _jumps_used >= max_jumps:
		return false
	var jump_cost: float = STAMINA_COST_JUMP if _jumps_used <= 0 else STAMINA_COST_DOUBLE_JUMP
	if not _spend_stamina(jump_cost):
		return false
	vz = JUMP_VELOCITY
	z_height = maxf(z_height, 0.0)
	is_airborne = true
	_jumps_used += 1
	return true


## 垂直高度积分：有平台表时走 HeightRules 单向平台落地；否则保持旧版重力落 0 层。
func _integrate_vertical(delta: float) -> void:
	if height_system_enabled and not _platforms.is_empty():
		# 静置站在平台上：不每帧积分下落
		if not is_airborne and is_zero_approx(vz) and z_height <= support_height + 0.5:
			return
		var result: Dictionary = HeightRules.resolve_vertical(
			global_position, z_height, vz, delta, _platforms, GRAVITY)
		if bool(result["landed"]):
			_land(float(result["support"]))
			_current_platform_id = str(result["platform_id"])
			z_height = float(result["z_height"])
		else:
			z_height = float(result["z_height"])
			vz = float(result["vz"])
			support_height = float(result["support"])
		return
	# 旧逻辑：高度系统关闭或无平台表，固定按 0 层落地
	if not is_airborne and z_height <= 0.0 and is_zero_approx(vz):
		return
	vz -= GRAVITY * delta
	z_height += vz * delta
	if z_height <= 0.0:
		_land()


## 落地：重置跳跃次数与空中翻滚次数（落地 / 抓边 / 站上平台共用此入口）。
## ground_h 为落地支撑面高度；无参调用等价 0 层，兼容旧测试。
func _land(ground_h: float = 0.0) -> void:
	var was_airborne: bool = is_airborne
	z_height = ground_h
	vz = 0.0
	is_airborne = false
	support_height = ground_h
	_jumps_used = 0
	_air_dodge_used = false
	_air_dodge_timer = 0.0
	_current_platform_id = ""
	if was_airborne:
		_land_dust_timer = 0.36


## 外部钩子：抓边 / 站上平台 / 落地平台时调用，重置空中翻滚与跳跃计数。
func notify_grounded(ground_h: float = 0.0) -> void:
	_land(ground_h)


# ——————————————————————————————— v1.13 空中翻滚 ———————————————————————————————

## 空中翻滚是否进行中。
func is_air_dodging() -> bool:
	return _air_dodge_timer > 0.0


## 本轮离地是否已用过空中翻滚。
func air_dodge_used() -> bool:
	return _air_dodge_used


## 控制锁别名（v1.14 起统一走 is_control_locked；保留旧名兼容既有调用）。
func _is_control_locked() -> bool:
	return is_control_locked()


## 空中翻滚：仅离地状态可触发；沿移动输入方向（无输入沿面朝方向）翻滚约一个身位，
## 不改变垂直速度 vz；每轮离地 1 次，二段跳不刷新；可取消空中普攻后摇。
## 不耗灵力 / 酒 / 复苏度，不占天赋位与技能位，开局即用。
func try_air_dodge(direction: Vector2 = Vector2.ZERO) -> bool:
	if _dead or _frenzy or not input_enabled:
		return false
	if not is_in_air():
		return false
	if _air_dodge_used:
		return false
	if _is_control_locked():
		return false
	if not _spend_stamina(STAMINA_COST_AIR_DODGE):
		return false
	var dir: Vector2 = direction
	if dir.length() < 0.01:
		dir = _facing
	if dir.length() < 0.01:
		dir = Vector2.DOWN
	_air_dodge_dir = dir.normalized()
	_air_dodge_used = true
	_air_dodge_timer = AIR_DODGE_DURATION
	_air_afterimage_timer = AIR_DODGE_AFTERIMAGE
	# 取消空中普攻后摇
	_attack_swing = 0.0
	# 垂直速度不变：此处不写 vz
	_facing = _air_dodge_dir
	# 空中翻滚无敌帧与地面闪避同难度档
	_invincible_timer = get_dodge_iframe()
	_trail.append({"pos": global_position, "life": AIR_DODGE_AFTERIMAGE, "facing": _get_facing4(), "dir": _air_dodge_dir, "h": z_height})
	_play_air_dodge_fx()
	return true


# ——————————————————————————————— v1.13 通用格挡 ———————————————————————————————

## 停止格挡后格挡值衰减：4 秒宽限后每 1 秒 −1 格（7.3）。
func _tick_block_decay(delta: float) -> void:
	if is_blocking:
		_block_stop_timer = 0.0
		_block_decay_accum = 0.0
		return
	if block_stacks <= 0:
		_block_stop_timer = 0.0
		_block_decay_accum = 0.0
		return
	_block_stop_timer += delta
	if _block_stop_timer < BLOCK_DECAY_DELAY:
		return
	_block_decay_accum += delta
	while _block_decay_accum >= BLOCK_DECAY_INTERVAL and block_stacks > 0:
		_block_decay_accum -= BLOCK_DECAY_INTERVAL
		block_stacks = maxi(0, block_stacks - BLOCK_DECAY_AMOUNT)
	if block_stacks <= 0:
		_block_decay_accum = 0.0


## 一次成功格挡登记 1 格格挡值；同一招式（move_id）多段在 0.5 秒窗口内只计 1 次，不同招式互不吞格。
func _register_block_stack(move_id: String = "") -> void:
	if guard_break_timer > 0.0:
		return
	var mid: String = move_id if move_id != "" else "_anonymous"
	if float(_block_gain_windows.get(mid, 0.0)) > 0.0:
		return
	block_stacks = mini(BLOCK_MAX_STACKS, block_stacks + 1)
	_block_gain_windows[mid] = BLOCK_MULTI_WINDOW
	if block_stacks >= BLOCK_MAX_STACKS:
		_enter_guard_break()


## 满 5 格破防：进入 2.5 秒半跪喘气，禁止一切动作；结束清空格挡值（在计时回调里清）。
func _enter_guard_break() -> void:
	guard_break_timer = GUARD_BREAK_DURATION
	_guard_break_fx_timer = GUARD_BREAK_DURATION
	is_blocking = false
	_block_stop_timer = 0.0
	_block_decay_accum = 0.0
	_play_guard_break_fx()


## 破防喘气是否进行中。
func is_guard_break() -> bool:
	return guard_break_timer > 0.0


## 控制锁：受击硬直 / 破防喘气 / 眩晕 / 失魂期间禁止主动动作（7.3 / 7.6）。
func is_control_locked() -> bool:
	if _hit_stun > 0.0 or guard_break_timer > 0.0:
		return true
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		var flags: Dictionary = gs.get("flags")
		if bool(flags.get("stunned", false)) or bool(flags.get("soul_loss", false)):
			return true
	return false


## 技能施放闸门：死亡 / 失控 / 格挡姿态 / 控制锁期间不可放技能。
func can_use_skill() -> bool:
	return not _dead and not _frenzy and not is_blocking and not is_control_locked()


## 快捷栏（饮酒道具）闸门：死亡 / 失控 / 控制锁期间不可使用。
func can_use_quick_slot() -> bool:
	return not _dead and not _frenzy and not is_control_locked()


## 下发霸体：duration 秒；damage_taken 为受伤系数（减伤 30% → 0.70，减伤 80% → 0.20）。
## 多来源叠加时取受伤系数最小值（即减伤最高者），不叠乘。
## CH1-05：千面假人「贴假脸」标记——duration 秒内左右移动输入反转。
func apply_face_swap(duration: float = 1.5) -> void:
	face_swap_timer = maxf(face_swap_timer, duration)
	queue_redraw()


func is_face_swapped() -> bool:
	return face_swap_timer > 0.0


## 撕掉假脸：清掉方向反转计时。
func clear_face_swap() -> void:
	face_swap_timer = 0.0
	queue_redraw()


func apply_super_armor(duration: float, damage_taken: float) -> void:
	if duration <= 0.0:
		return
	super_armor_timer = maxf(super_armor_timer, duration)
	_armor_dr_taken = minf(_armor_dr_taken, clampf(damage_taken, 0.0, 1.0))


## 当前受伤倍率（霸体减伤后）；非霸体态返回 1.0。
func get_incoming_damage_multiplier() -> float:
	if super_armor_timer > 0.0:
		return _armor_dr_taken
	return 1.0


## 是否满足格挡姿态条件：存活、非失控、输入可用、贴地、非空中翻滚、无硬直/喘气、
## 且不在普攻前摇/有效窗（格挡不能无前摇取消攻击有效窗）。
func can_block() -> bool:
	return not _dead and not _frenzy and input_enabled and not is_in_air() \
		and _air_dodge_timer <= 0.0 and not is_control_locked() \
		and _atk_phase != "windup" and _atk_phase != "active"


## 轮询格挡键：按下且可格挡 → 进入姿态（开启 0.14s 精准格挡判定窗）；松开 / 条件丢失 → 收招。
func _update_block_state(pressed: bool) -> void:
	if pressed and can_block():
		if not is_blocking:
			is_blocking = true
			_block_raise_timer = PERFECT_BLOCK_WINDOW
			_face_nearest_enemy()
	else:
		is_blocking = false
		_block_raise_timer = 0.0


## 格挡期间禁止主动技能释放（技能位轮询处调用）。
func is_block_active() -> bool:
	return is_blocking


## 面向最近敌人（格挡姿态）；无敌人节点时保持当前朝向。
func _face_nearest_enemy() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var best: Node2D = null
	var best_dist := INF
	for child in parent.get_children():
		if child == self or not (child is Node2D):
			continue
		if not (child.has_method("is_dead") or child.get("body_radius") != null or child.is_in_group("enemy")):
			continue
		if child.get("dead") == true or child.get("active") == false:
			continue
		# B 方案：高度差超过 120px 的敌人不参与面向（高台不自动面向低层目标）
		var enemy_z: Variant = child.get("z_height")
		if enemy_z != null and absf(float(enemy_z) - z_height) > 120.0:
			continue
		var d: float = global_position.distance_to((child as Node2D).global_position)
		if d < best_dist:
			best_dist = d
			best = child
	if best != null:
		var dir: Vector2 = (best.global_position - global_position)
		if dir.length() > 0.01:
			_facing = dir.normalized()


## 本次受伤是否可被格挡：规则报应 / 持续伤害 / Boss 红光不可格挡攻击无效。
## source 约定：{"kind": "normal"|"rule_punish"|"dot"|"red", "unblockable": bool}
func _is_blockable_source(source: Dictionary) -> bool:
	if bool(source.get("unblockable", false)):
		return false
	var kind: String = str(source.get("kind", "normal"))
	return kind == "normal"


## 正面判定：来攻方向（来源 − 玩家）与面朝方向点积达到正面弧。
func _is_frontal(from_position: Vector2) -> bool:
	var incoming: Vector2 = from_position - global_position
	if incoming.length() < 0.01:
		return true
	return incoming.normalized().dot(_facing) >= BLOCK_FRONT_DOT


# ---- M3b 祟醒失控模板 ----

func _on_frenzy_started(chapter: int, behavior: String) -> void:
	if _dead or _frenzy:
		return
	_frenzy = true
	state = "frenzy"
	_frenzy_behavior = behavior
	_frenzy_origin = global_position
	_frenzy_action_done = false
	_resolve_frenzy_target()
	input_enabled = false


func _resolve_frenzy_target() -> void:
	var world := _world_node()
	if world != null and world.has_method("get_frenzy_target_position"):
		_frenzy_target = world.get_frenzy_target_position()
	else:
		_frenzy_target = global_position


func _process_frenzy(_delta: float) -> void:
	if not _frenzy:
		return
	var dist: float = global_position.distance_to(_frenzy_target)
	if dist <= 14.0:
		velocity = Vector2.ZERO
		_moving = false
		if not _frenzy_action_done:
			_frenzy_action_done = true
			# 朝本区忌讳物执行一次动作（占位：发一次朝向目标的挥砍请求）
			var dir: Vector2 = (_frenzy_target - global_position)
			attack_requested.emit(global_position, dir.normalized() if dir.length() > 0.01 else Vector2.DOWN, 0, ATTACK_REACH)
	else:
		var dir: Vector2 = (_frenzy_target - global_position).normalized()
		velocity = dir * move_speed * 0.8
		_facing = dir
		_moving = true


func _on_frenzy_ended(_chapter: int) -> void:
	# 结束回到原位，战斗可继续（§3.5.9 行 283）
	global_position = _frenzy_origin
	velocity = Vector2.ZERO
	_frenzy = false
	state = "idle"
	input_enabled = not _dead
	_frenzy_action_done = false


func _world_node() -> Node:
	var p := get_parent()
	if p != null and p.has_method("get_frenzy_target_position"):
		return p
	return null


func is_invincible() -> bool:
	return _dodge_timer > 0.0 or _invincible_timer > 0.0


## 是否处于霸体（M3-3）：霸体期间受击不硬直/不击退/不打断饮酒，伤害照常。
func is_super_armor() -> bool:
	return super_armor_timer > 0.0


## 醉步派生剩余可用窗口（秒）；<=0 表示当前不能走派生。
func get_dodge_combo_window() -> float:
	return _dodge_combo_window


## 无敌帧/翻滚帧是否生效（b7h 淮防反计数用：躲过只认无敌帧）。
func is_iframe_active() -> bool:
	return _dodge_timer > 0.0 or _air_dodge_timer > 0.0 or _invincible_timer > 0.0


## 最近一次 take_damage 的结果回执（b7h 淮防反计数用：格挡 / 无敌帧吃伤害）。
var last_hit_blocked: bool = false
var last_hit_iframed: bool = false


## 受击：翻滚/受击保护中免疫；扣血、写回 GameState.hp、击退、闪白；死亡发 died。
## 受伤倍率由 RuleManager 提供；v1.3 基线恒为 1.0（失魂受伤倍率归后续 GhostManager 模块），世界与战斗两条路径都经此结算，只乘一次。
func take_damage(amount: int, from_position: Vector2 = Vector2.ZERO, source: Dictionary = {}) -> void:
	last_hit_blocked = false
	last_hit_iframed = false
	last_hit_perfect = false
	if _dead or amount <= 0:
		return
	# B 方案：高度带不通过直接放行，不扣血、不触发格挡 / 格挡值 / 受击硬直
	if not bool(source.get("height_ok", true)):
		return
	# b7h 魂火独立 DoT 等不可规避伤害可带 bypass_iframe，无视无敌帧照常结算
	if not bool(source.get("bypass_iframe", false)) and (_dodge_timer > 0.0 or _air_dodge_timer > 0.0 or _invincible_timer > 0.0):
		last_hit_iframed = true
		if _dodge_timer > 0.0 or _air_dodge_timer > 0.0:
			_play_dodge_chime()
		return
	if _rm == null or not is_instance_valid(_rm):
		_rm = get_node_or_null("/root/RuleManager")
	var multiplier: float = 1.0
	if _rm != null and _rm.has_method("get_damage_taken_multiplier"):
		multiplier = float(_rm.call("get_damage_taken_multiplier"))
	var applied: int = int(round(float(amount) * multiplier))
	var kind: String = str(source.get("kind", "normal"))
	# —— v1.13 格挡：正面普通攻击 −70%；背击 / 报应 / DoT / 红光不可格挡 ——
	# —— Demo 手感：抬盾后 0.14s 内为精准格挡（0 伤害、不增格挡值、不硬直、独立回执）——
	var blocked: bool = false
	var perfect: bool = false
	if is_blocking and _is_blockable_source(source) and _is_frontal(from_position):
		if _block_raise_timer > 0.0:
			# 精准格挡：不扣血、不登记格挡值、不产生受击硬直
			perfect = true
			applied = 0
			last_hit_perfect = true
			_block_ring_timer = PERFECT_BLOCK_HITSTOP
			_block_hitstop_timer = PERFECT_BLOCK_HITSTOP
			_perfect_block_fx_timer = PERFECT_BLOCK_HITSTOP
			_play_perfect_block_fx()
		else:
			applied = int(round(float(applied) * BLOCK_DAMAGE_TAKEN))
			blocked = true
			last_hit_blocked = true
			_register_block_stack(str(source.get("move_id", "")))
			_block_ring_timer = BLOCK_HITSTOP
			_block_hitstop_timer = BLOCK_HITSTOP
			_play_block_fx()
	# 祟醒失控：生命不低于 1，不硬直/击退，不掉到死亡（§3.5.9 行 283 / §8.3.3 行 1002）
	if GameState.frenzy_protect:
		hp = maxi(1, hp - applied)
		GameState.hp = hp
		GameState.hp_changed.emit(GameState.hp, GameState.max_hp)
		health_changed.emit(hp, max_hp)
		return
	# 霸体减伤：免控 + 受伤 ×霸体系数；规则报应不被霸体减免（7.3 / 7.6）
	var armored: bool = super_armor_timer > 0.0 and kind != "rule_punish"
	if armored:
		applied = int(round(float(applied) * get_incoming_damage_multiplier()))
	hp = clampi(hp - applied, 0, max_hp)
	if armored:
		# 霸体：伤害照常结算，不产生硬直/击退/受击闪白，也不打断饮酒动作（M3-3）
		GameState.hp = hp
		GameState.hp_changed.emit(GameState.hp, GameState.max_hp)
		health_changed.emit(hp, max_hp)
		if hp <= 0:
			_die()
		return
	# 格挡成功：不触发受击硬直，只扣伤害与顿帧（7.3）；精准格挡同样不硬直
	# 破防喘气期间受击不刷新硬直（7.6 破防喘气）
	if not blocked and not perfect and guard_break_timer <= 0.0 and not bool(source.get("no_hit_stun", false)):
		# 受击保护（受击后无敌帧）只在简单难度出现（7.7）；其他难度不给无敌帧
		if difficulty == "easy":
			_invincible_timer = HIT_INVINCIBLE_TIME
		_hit_flash = HIT_FLASH_TIME
		_hit_stun = maxf(0.0, float(source.get("hit_stun_time", HIT_STUN_TIME)))
		_attack_swing = 0.0
		self_modulate = Color(1.85, 1.7, 1.6)
		var push: Vector2 = global_position - from_position
		if push.length() > 0.01:
			_knockback_velocity = push.normalized() * KNOCKBACK_SPEED
	GameState.hp = hp
	GameState.hp_changed.emit(GameState.hp, GameState.max_hp)
	health_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()


func heal(amount: int) -> void:
	if _dead or amount <= 0:
		return
	GameState.heal(amount)
	hp = int(GameState.hp)
	_sync_state()
	health_changed.emit(hp, max_hp)


func restore_mp(amount: int) -> void:
	if amount <= 0:
		return
	GameState.restore_mp(amount)
	mp = int(GameState.mp)
	_sync_state()
	mana_changed.emit(mp, max_mp)


## 消耗法力：不足返回 false 且不扣。
func use_mp(amount: int) -> bool:
	if amount < 0 or mp < amount:
		return false
	mp -= amount
	GameState.mp = mp
	_sync_state()
	mana_changed.emit(mp, max_mp)
	return true


## 回满生命与法力并写回 GameState（土地庙 / 世界重置用）。
func refill() -> void:
	_dead = false
	hp = max_hp
	mp = max_mp
	GameState.heal(max_hp)
	GameState.restore_mp(max_mp)
	_sync_state()
	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)


func _die() -> void:
	if _dead:
		return
	_dead = true
	_moving = false
	velocity = Vector2.ZERO
	_knockback_velocity = Vector2.ZERO
	_hit_stun = 0.0
	_dodge_timer = 0.0
	# 死亡清格挡值 / 破防喘气 / 霸体，不残留到下一场战斗
	block_stacks = 0
	guard_break_timer = 0.0
	_block_gain_windows.clear()
	_block_stop_timer = 0.0
	_block_decay_accum = 0.0
	super_armor_timer = 0.0
	_armor_dr_taken = 1.0
	GameState.hp = 0
	GameState.hp_changed.emit(0, GameState.max_hp)
	var deaths: int = int(GameState.flags.get("deaths", 0))
	GameState.flags["deaths"] = deaths + 1
	health_changed.emit(hp, max_hp)
	died.emit()


## 写回 GameState 扁平字段
func _sync_state() -> void:
	GameState.hp = hp
	GameState.mp = mp


func _load_from_state() -> void:
	max_hp = maxi(1, int(GameState.max_hp))
	hp = clampi(int(GameState.hp), 0, max_hp)
	max_mp = maxi(0, int(GameState.max_mp))
	mp = clampi(int(GameState.mp), 0, max_mp)
	attack_power = maxi(0, int(GameState.attack))
	var spd: float = float(GameState.speed)
	move_speed = spd if spd > 0.0 else DEFAULT_SPEED


func _warn_missing(msg: String) -> void:
	push_warning("PlayerCharacter: " + msg)


func _on_state_changed(_hp: float = 0.0, _max_hp: float = 0.0) -> void:
	# 读档 / 升级后同步上限与数值（这里跟随 GameState 扁平字段）
	_load_from_state()
	health_changed.emit(hp, max_hp)
	mana_changed.emit(mp, max_mp)


# ——————————————————————————————— v1.13 反馈钩子 ———————————————————————————————

## 格挡挡下伤害：墨色盾纹 / 酒气环（绘制读 _block_ring_timer）+ 短促金属声。
## 音频素材缺失时 play_sfx 静默返回；顿帧 _block_hitstop_timer=0.05s 为钩子，
## 全局 hitstop 管线尚未接入，后续模块读取此变量接管时间冻结。
func _play_block_fx() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_sfx("res://assets/audio/sfx/battle/block.wav", -6.0)


## 精准格挡反馈：差异音效（parry）+ 短震屏 + vfx.perfect_block 鎏金月白弧光。
## 素材/管理器缺失时静默返回，不报错。
func _play_perfect_block_fx() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_sfx("res://assets/audio/sfx/battle/parry.wav", -4.0)
	var battle := _battle_node()
	if battle != null and battle.has_method("_shake"):
		battle.call("_shake", PERFECT_BLOCK_HITSTOP, 3.2)


## 沿父节点链查找战斗管理器节点（名为 Battle）；纯世界/测试环境返回 null。
func _battle_node() -> Node:
	var node := get_parent()
	while node != null:
		if node.name == "Battle":
			return node
		node = node.get_parent()
	return null


## 空中翻滚出手：酒气环反馈（残影由 _trail 携带 0.15s 寿命）。
func _play_air_dodge_fx() -> void:
	pass


## 无敌帧吃掉伤害时：墨点破碎 + 短促“叮”声钩子（素材缺失静默）。
func _play_dodge_chime() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.play_sfx("res://assets/audio/sfx/battle/dodge_chime.wav", -4.0)


## v1.14 破防喘气：酒气环碎裂音（guard_break）+ 喘息音（gasp）；素材缺失静默。
func _play_guard_break_fx() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	am.play_sfx("res://assets/audio/sfx/battle/guard_break.wav", -3.0)
	am.play_sfx("res://assets/audio/sfx/battle/gasp.wav", -5.0)


# ——————————————————————————————— 粒子 ———————————————————————————————

func _spawn_dodge_dust(count: int) -> void:
	for i in count:
		var back: Vector2 = -_dodge_dir if _dodge_dir.length() > 0.001 else Vector2.DOWN
		var side := Vector2(-back.y, back.x)
		var pos: Vector2 = global_position + back * 12.0 + Vector2(0.0, 12.0) + side * randf_range(-9.0, 9.0)
		_dust.append({
			"pos": pos,
			"vel": back * randf_range(18.0, 46.0) + side * randf_range(-16.0, 16.0) + Vector2(0.0, -randf_range(6.0, 18.0)),
			"life": DUST_LIFE * randf_range(0.75, 1.15),
			"age": 0.0,
			"radius": randf_range(3.2, 6.2),
			"tint": Color(0.72, 0.68, 0.58),
		})


func _spawn_walk_dust() -> void:
	var side := Vector2(-_facing.y, _facing.x) if _facing.length() > 0.001 else Vector2.RIGHT
	_dust.append({
		"pos": global_position + Vector2(0.0, 13.0) - _facing * 8.0 + side * randf_range(-4.0, 4.0),
		"vel": Vector2(randf_range(-7.0, 7.0), -randf_range(2.0, 7.0)),
		"life": DUST_LIFE * 0.62,
		"age": 0.0,
		"radius": randf_range(1.8, 3.0),
		"tint": Color(0.62, 0.60, 0.54),
	})


# ——————————————————————————————— 绘制 ———————————————————————————————

func _get_facing4() -> int:
	# 0 下 1 左 2 右 3 上
	if absf(_facing.x) > absf(_facing.y):
		return 1 if _facing.x < 0.0 else 2
	return 3 if _facing.y < 0.0 else 0


func _sprite_frame(facing4: int) -> int:
	# 返回该方向精灵表的帧序号（0..帧数-1）
	var cells: Dictionary = _hero_cells[facing4] if facing4 < _hero_cells.size() else {}
	if cells.is_empty():
		return 0
	var cols: int = int(cells.get("cols", 4))
	var rows: int = int(cells.get("rows", 1))
	var total: int = maxi(1, cols * rows)
	var frame: int = 0
	if _attack_swing > 0.0:
		frame = mini(total - 1, 2)
	elif _dodge_timer > 0.0:
		frame = 0
	elif _moving:
		frame = int(_anim_time / SPRITE_FRAME_TIME) % total
	else:
		frame = 0
	return frame


func _draw_sprite(tex: Texture2D, cells: Dictionary, frame: int, foot: Vector2, modulate: Color, bob: float = 0.0) -> void:
	if tex == null or cells.is_empty():
		return
	var cols: int = int(cells.get("cols", 4))
	var rows: int = int(cells.get("rows", 1))
	var cell: Vector2 = cells.get("cell", Vector2(tex.get_width(), tex.get_height()))
	var col: int = frame % cols
	var row: int = (frame / cols) % rows
	var src := Rect2(Vector2(float(col) * cell.x, float(row) * cell.y), cell)
	# 以脚底为锚点，等比缩放到目标高度（保持像素比例）
	var scale_f: float = SPRITE_TARGET_HEIGHT / maxf(1.0, cell.y)
	var size: Vector2 = cell * scale_f
	var dst := Rect2(foot + Vector2(-size.x * 0.5, -size.y + 2.0 - bob), size)
	draw_texture_rect_region(tex, dst, src, modulate)


func _draw_shadow(foot: Vector2) -> void:
	# 多层柔和阴影：外圈淡、内圈实，贴合支撑面；离支撑面越高越小越淡
	var vis_z: float = z_height if height_system_enabled else 0.0
	var vis_support: float = support_height if height_system_enabled else 0.0
	var scale: float = HeightRules.shadow_scale(vis_z, vis_support)
	var alpha: float = clampf(scale, 0.45, 1.0)
	var base := foot + Vector2(0.0, 13.0)
	HeroPainter.ellipse(self, base, 22.0 * scale, 8.2 * scale, Color(0.0, 0.0, 0.0, 0.13 * alpha), 24)
	HeroPainter.ellipse(self, base, 17.0 * scale, 6.4 * scale, Color(0.0, 0.0, 0.0, 0.20 * alpha), 22)
	HeroPainter.ellipse(self, base + Vector2(0.0, 0.6), 12.5 * scale, 4.6 * scale, Color(0.0, 0.0, 0.0, 0.34 * alpha), 20)
	HeroPainter.ellipse(self, base + Vector2(0.0, 1.2), 7.0 * scale, 2.4 * scale, Color(0.0, 0.0, 0.0, 0.42 * alpha), 16)


func _draw() -> void:
	# HD 像素（P0）：把整体绘制平移到最近整数美术像素（只动渲染，global_position 逻辑坐标不变）
	if HdPixel.is_enabled():
		draw_set_transform(HdPixel.render_snap_offset(global_position), 0.0, Vector2.ONE)
	var facing4: int = _get_facing4()
	var mov_phase: float = _anim_time * 9.0

	# 0) 尘土粒子（在人物与残影之下）
	for d in _dust:
		var lp: Vector2 = to_local(d["pos"] as Vector2)
		var ratio: float = float(d["age"]) / maxf(0.001, float(d["life"]))
		HeroPainter.draw_dust(self, lp, float(d["radius"]), ratio, d["tint"] as Color)

	# 1) 闪避拖影（旧袍残影 / 贴图半透明）；残影按记录时的高度一并上移
	for t in _trail:
		var life: float = clampf(float(t["life"]) / DODGE_DURATION, 0.0, 1.0)
		var gh: float = float(t.get("h", 0.0))
		var ghost_pos: Vector2 = to_local(t["pos"] as Vector2) - Vector2(0.0, gh)
		var tf4: int = int(t.get("facing", facing4))
		if HdPixel.is_enabled() and HdBattleScene.is_active():
			# P1 成图 2.15：翻滚残影 64×96 ×3 帧，逐级降透明
			var tf: int = clampi(int(roundf((1.0 - life) * 2.0)), 0, 2)
			HdBattleScene.draw_anim(self, "vfx.dodge_afterimage", ghost_pos + Vector2(0.0, -40.0), tf,
				Vector2.ONE, false, clampf(0.25 + life * 0.75, 0.0, 1.0))
		elif _sprite_loaded and tf4 < _hero_tex.size() and _hero_tex[tf4] != null:
			var ca: Color = Color(0.72, 0.86, 0.92, 0.44 * life * life)
			_draw_sprite(_hero_tex[tf4], _hero_cells[tf4], 0, ghost_pos + Vector2(0.0, 14.0), ca, 0.0)
		else:
			HeroPainter.draw_hero(self, tf4, mov_phase, false, 0.0, Vector2.DOWN, 0.0, _anim_time, Color(0.34, 0.42, 0.46, 0.42 * life * life))

	# 2) 脚底阴影（留在支撑面，随高度差缩放变淡）
	var vis_support: float = support_height if height_system_enabled else 0.0
	_draw_shadow(Vector2(0.0, -vis_support))

	# 3) 人物本体（行走上下轻摆 + 待机呼吸；脚底按 -z_height 上移）
	var bob := 0.0
	if _moving and _dodge_timer <= 0.0:
		bob = absf(sin(mov_phase)) * 2.2
	elif not _dead:
		bob = (0.5 + 0.5 * sin(_anim_time * 2.2)) * 0.5
	var vis_z: float = z_height if height_system_enabled else 0.0
	var foot := Vector2(0.0, -vis_z - bob)
	# v1.14 破防喘气：半跪姿态不再下移脚点（原 foot.y += 14.0 会把整个人往地底下压，只露半截身子）
	if guard_break_timer > 0.0:
		pass
	# HD 像素分支（P1）：开关开启且资产齐备时画像素帧；关闭时沿用下面旧精灵/HeroPainter 表现
	if HdPixel.is_enabled() and HdHeroPainter.has_assets():
		HdHeroPainter.draw_body(self, Vector2(0.0, -vis_z))
	elif _sprite_loaded and _hero_tex[facing4] != null:
		var tex: Texture2D = _hero_tex[facing4]
		var cells: Dictionary = _hero_cells[facing4]
		var frame: int = 0
		var cols: int = int(cells.get("cols", 4))
		if _attack_swing > 0.0 and facing4 < _hero_atk.size() and _hero_atk[facing4] != null:
			# 攻击：使用挥砍帧表（前摇/出手/收势），按挥砍进度切帧
			tex = _hero_atk[facing4]
			cells = _hero_atk_cells[facing4]
			cols = int(cells.get("cols", 4))
			var prog: float = 1.0 - clampf(_attack_swing / ATTACK_TOTAL, 0.0, 1.0)
			frame = clampi(int(prog * float(cols) * 1.15), 0, cols - 1)
		elif not _moving and _dodge_timer <= 0.0 and facing4 < _hero_idle.size() and _hero_idle[facing4] != null:
			# 待机：呼吸帧（慢速循环）
			tex = _hero_idle[facing4]
			cells = _hero_idle_cells[facing4]
			cols = int(cells.get("cols", 4))
			frame = int(_anim_time / 0.22) % cols
		else:
			frame = int(_anim_time / SPRITE_FRAME_TIME) % cols
		_draw_sprite(tex, cells, frame, foot, Color.WHITE, 0.0)
	else:
		var flash_k: float = clampf(_hit_flash / HIT_FLASH_TIME, 0.0, 1.0)
		var atk_t: float = clampf(_attack_swing / ATTACK_TOTAL, 0.0, 1.0) if _attack_swing > 0.0 else 0.0
		HeroPainter.draw_hero(self, facing4, mov_phase, _moving and _dodge_timer <= 0.0 and _hit_stun <= 0.0,
			atk_t, _attack_dir, flash_k, _anim_time)

	# 3.5) 死亡：残影与暗化已通过停止绘制身体表现，这里补一层落影
	if _dead:
		HeroPainter.ellipse(self, Vector2(0.0, 12.0), 26.0, 9.0, Color(0.05, 0.06, 0.07, 0.35), 22)

	# 4) 受击保护 / 翻滚无敌：月白双环微光
	if (_invincible_timer > 0.0 or _dodge_timer > 0.0 or _air_dodge_timer > 0.0) and not _dead:
		var pulse: float = 0.5 + 0.5 * sin(_anim_time * 16.0)
		var a: float = 0.16 + 0.10 * pulse
		HeroPainter.ellipse_line(self, Vector2(0.0, -32.0), 20.0 + pulse * 1.6, 32.0, Color(0.86, 0.92, 0.94, a), 1.6, 26)
		HeroPainter.ellipse(self, Vector2(0.0, -32.0), 18.0, 30.0, Color(0.82, 0.90, 0.92, 0.05), 22)

	# 5) 攻击剑气弧光（酒红扇面 + 月白刃光 + 飞白）
	if _attack_swing > 0.0 and not _dead:
		var prog: float = 1.0 - clampf(_attack_swing / ATTACK_TOTAL, 0.0, 1.0)
		HeroPainter.draw_slash(self, prog, _attack_dir, ATTACK_REACH * 0.95, 1.0)
		# 起手瞬间的酒红辉光
		var glow: float = clampf(1.0 - prog * 2.4, 0.0, 1.0)
		if glow > 0.01:
			var gp: Vector2 = _attack_dir * 26.0 + Vector2(0.0, -20.0)
			HeroPainter.ellipse(self, gp, 10.0 + 10.0 * (1.0 - glow), 8.0, Color(0.72, 0.26, 0.26, 0.16 * glow), 18)

	# 5.5) v1.13 格挡：墨色盾纹（面朝方向半弧）+ 酒气环；挡下瞬间 _block_ring_timer 提亮
	if is_blocking and not _dead:
		var block_pulse: float = 0.5 + 0.5 * sin(_anim_time * 10.0)
		var ring_a: float = 0.22 + 0.10 * block_pulse
		if _block_ring_timer > 0.0:
			ring_a = 0.55
		# 面朝方向盾纹半弧
		var fwd: Vector2 = _facing
		var side := Vector2(-fwd.y, fwd.x)
		var arc_center := Vector2(0.0, -30.0) + fwd * 10.0
		for i in 5:
			var ang: float = lerpf(-deg_to_rad(60.0), deg_to_rad(60.0), float(i) / 4.0)
			var dir_arc: Vector2 = fwd * cos(ang) + side * sin(ang)
			var p0: Vector2 = arc_center + dir_arc * 20.0
			draw_line(p0, p0 + dir_arc * 6.0, Color(0.16, 0.18, 0.22, ring_a), 2.0, true)
		HeroPainter.ellipse_line(self, Vector2(0.0, -30.0), 22.0, 34.0, Color(0.30, 0.34, 0.40, ring_a * 0.7), 1.4, 24)
		# 精准格挡：鎏金 + 月白弧光（vfx.perfect_block），判定窗内短显
		if _perfect_block_fx_timer > 0.0 and HdPixel.is_enabled() and HdBattleScene.is_active():
			var pb_prog: float = 1.0 - clampf(_perfect_block_fx_timer / PERFECT_BLOCK_HITSTOP, 0.0, 1.0)
			var pb_frame: int = HdBattleScene._frame_for_progress("vfx.perfect_block", pb_prog)
			HdBattleScene.draw_anim(self, "vfx.perfect_block", Vector2(0.0, -30.0), pb_frame, Vector2.ONE, false,
				clampf(_perfect_block_fx_timer / PERFECT_BLOCK_HITSTOP + 0.3, 0.0, 1.0))

	# 5.6) v1.14 破防喘气：酒气环碎裂表现（断环弧段 + 裂纹），随喘气时长淡出
	if guard_break_timer > 0.0 and not _dead:
		var brk_k: float = clampf(_guard_break_fx_timer / GUARD_BREAK_DURATION, 0.0, 1.0)
		var brk_elapsed: float = GUARD_BREAK_DURATION - _guard_break_fx_timer
		if HdPixel.is_enabled() and HdBattleScene.is_active() and brk_elapsed < 0.6:
			# P1 成图 2.14：格挡破防 64×96 ×5 帧，破防瞬间 0.6 秒内播完
			var gb_f: int = clampi(int(brk_elapsed / 0.6 * 5.0), 0, 4)
			HdBattleScene.draw_anim(self, "vfx.guard_break", Vector2(0.0, -36.0), gb_f, Vector2.ONE, false,
				clampf(1.0 - brk_elapsed / 0.6, 0.2, 1.0))
		var brk_a: float = 0.55 * brk_k
		var brk_center := Vector2(0.0, -28.0)
		# 四段断环（留出缺口表现碎裂）
		for seg in 4:
			var a0: float = deg_to_rad(seg * 90.0 + 12.0)
			var a1: float = deg_to_rad(seg * 90.0 + 72.0)
			var pts: PackedVector2Array = PackedVector2Array()
			for k in 7:
				var ang: float = lerpf(a0, a1, float(k) / 6.0)
				pts.append(brk_center + Vector2(cos(ang), sin(ang)) * 24.0)
			draw_polyline(pts, Color(0.36, 0.30, 0.34, brk_a), 1.8, true)
		# 裂纹放射线
		for c in 5:
			var cang: float = deg_to_rad(c * 72.0 + _anim_time * 20.0)
			var c0: Vector2 = brk_center + Vector2(cos(cang), sin(cang)) * 16.0
			var c1: Vector2 = brk_center + Vector2(cos(cang), sin(cang)) * (26.0 + 6.0 * brk_k)
			draw_line(c0, c1, Color(0.30, 0.26, 0.30, brk_a * 0.8), 1.2, true)
		# 喘气胸口起伏标记
		var breath: float = 0.5 + 0.5 * sin(_anim_time * 10.0)
		HeroPainter.ellipse(self, brk_center + Vector2(0.0, -6.0), 7.0 + breath * 1.5, 9.0,
			Color(0.72, 0.66, 0.62, 0.10 * brk_k), 16)

	# 5.7) P1 成图 2.18：跳跃落地尘土（HD 下用 48×48 ×4 帧图集，落地点脚底）
	if _land_dust_timer > 0.0 and not _dead and HdPixel.is_enabled() and HdBattleScene.is_active():
		var ld_elapsed: float = 0.36 - _land_dust_timer
		HdBattleScene.draw_landing_dust(self, Vector2(0.0, -support_height + 10.0), clampf(ld_elapsed / 0.36, 0.0, 1.0),
			clampf(1.0 - ld_elapsed / 0.36 * 0.35, 0.0, 1.0))

	# 6) 翻滚时脚下小尘圈 + 速度线
	if _dodge_timer > 0.0:
		var k: float = _dodge_timer / DODGE_DURATION
		var ring_r: float = 12.0 + (1.0 - k) * 12.0
		HeroPainter.ellipse_line(self, Vector2(0.0, 12.0), ring_r, ring_r * 0.42, Color(0.82, 0.78, 0.68, 0.42 * k), 2.0, 22)
		HeroPainter.ellipse_line(self, Vector2(0.0, 12.0), ring_r * 0.7, ring_r * 0.28, Color(0.92, 0.88, 0.78, 0.28 * k), 1.4, 18)
		var back: Vector2 = -_dodge_dir if _dodge_dir.length() > 0.001 else Vector2.DOWN
		var side2 := Vector2(-back.y, back.x)
		for i in 4:
			var off: float = (float(i) - 1.5) * 7.0
			var p0: Vector2 = back * (22.0 + float(i % 2) * 8.0) + side2 * off + Vector2(0.0, -16.0 - float(i % 3) * 6.0)
			draw_line(p0, p0 + back * (14.0 + 10.0 * k), Color(0.86, 0.84, 0.76, 0.25 * k), 1.6, true)
