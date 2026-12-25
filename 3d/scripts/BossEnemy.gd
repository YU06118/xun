extends CharacterBody3D

const GameConfig = preload("res://scripts/GameConfig.gd")
const PlayerController = preload("res://scripts/PlayerController.gd")

# ============================================================
# VSlice-3D-2 双 Boss 白盒实体（Boss A / Boss B 共用脚本）
# 表现层接口：BossKind / State / AttackType、前摇与范围参数、
# 受击闪白/硬直、死亡信号、血条数据（boss_hp_changed）。
# ============================================================

enum BossKind { A, B }
enum State { DORMANT, TRACK, WINDUP, RELEASE, RECOVERY, STUN, DEAD }
enum AttackType { NONE, SMASH, LUNGE, COMBO_SWEEP }

signal boss_activated(kind: int)
signal boss_hp_changed(kind: int, current_hp: int, max_hp: int)
signal boss_state_changed(kind: int, new_state: int)
signal boss_windup_started(kind: int, next_attack: int, windup: float, reach: float)
signal boss_attack_released(kind: int, released_attack: int)
signal boss_hit_player(kind: int, damage: int, knock_dir: Vector3)
signal boss_died(kind: int)

var boss_kind: int = BossKind.A
var boss_id: String = "boss_a_heavy"
var display_name: String = "Boss A"

var state: int = State.DORMANT
var attack_type: int = AttackType.NONE
var max_hp: int = GameConfig.BOSS_A_MAX_HP
var hp: int = GameConfig.BOSS_A_MAX_HP
var dead: bool = false
var activated: bool = false
var target_player: PlayerController = null

# 供表现层读取的当前参数
var is_windup: bool = false
var windup_total: float = 0.0
var windup_left: float = 0.0
var windup_progress: float = 0.0
var attack_range: float = 0.0
var attack_arc_cos: float = 1.0
var attack_damage: int = 0
var flash_timer: float = 0.0
var stun_timer: float = 0.0
var recovery_timer: float = 0.0
var attack_cd_timer: float = 0.0
var lunge_dir: Vector3 = Vector3.ZERO
var lunge_left: float = 0.0
var lunge_hit_done: bool = false
var lunge_speed: float = 0.0
var knock_velocity: Vector3 = Vector3.ZERO
var spawn_position: Vector3 = GameConfig.BOSS_A_SPAWN_POS

# 当前 Boss 档案（Boss A / Boss B 各自一套）
var move_speed: float = GameConfig.BOSS_A_MOVE_SPEED
var trigger_range: float = GameConfig.BOSS_A_TRIGGER_RANGE
var stand_range: float = 0.0
var attack_cooldown_time: float = GameConfig.BOSS_A_ATTACK_COOLDOWN
var stun_time: float = GameConfig.BOSS_A_STUN_TIME
var flash_time: float = GameConfig.BOSS_A_FLASH_TIME
var knockback_speed: float = GameConfig.BOSS_A_KNOCKBACK_SPEED
var recovery_time: float = GameConfig.BOSS_A_RECOVERY_TIME
var radius: float = GameConfig.BOSS_A_RADIUS
var height: float = GameConfig.BOSS_A_HEIGHT

var normal_color: Color = GameConfig.BOSS_A_NORMAL_COLOR
var dormant_color: Color = GameConfig.BOSS_A_DORMANT_COLOR
var recovery_color: Color = GameConfig.BOSS_A_RECOVERY_COLOR
var arm_color: Color = GameConfig.BOSS_A_ARM_COLOR
var dormant_arm_color: Color = GameConfig.BOSS_A_DORMANT_ARM_COLOR
var recovery_arm_color: Color = GameConfig.BOSS_A_RECOVERY_ARM_COLOR
var telegraph_color: Color = GameConfig.BOSS_A_TELEGRAPH_COLOR
var windup_color: Color = Color(0.95, 0.42, 0.12)
var flash_color: Color = Color(1.0, 1.0, 1.0)

var body_mesh: MeshInstance3D
var body_mat: StandardMaterial3D
var arm_mesh: MeshInstance3D
var arm_mat: StandardMaterial3D
var col_shape: CollisionShape3D
var telegraph_root: Node3D
var smash_indicator: MeshInstance3D
var smash_indicator_mat: StandardMaterial3D
var smash_ring: MeshInstance3D
var smash_ring_mat: StandardMaterial3D
var lunge_indicator: MeshInstance3D
var lunge_indicator_mat: StandardMaterial3D

# 地面范围指示基准尺寸（按最大范围建网格，按 attack_range 缩放）
var disc_base_radius: float = maxf(GameConfig.BOSS_A_SMASH_RANGE, GameConfig.BOSS_B_COMBO_RANGE)
var lane_base_half_width: float = GameConfig.BOSS_B_LUNGE_RANGE
var lane_base_length: float = GameConfig.BOSS_B_LUNGE_DISTANCE

func setup(kind: int = BossKind.A) -> void:
	_apply_profile(kind)
	spawn_position = position
	hp = max_hp
	collision_layer = 0
	collision_mask = 0

	col_shape = CollisionShape3D.new()
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = radius
	cap_shape.height = height
	col_shape.shape = cap_shape
	col_shape.position = Vector3(0.0, height * 0.5, 0.0)
	add_child(col_shape)

	body_mesh = MeshInstance3D.new()
	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = radius
	cap_mesh.height = height
	body_mesh.mesh = cap_mesh
	body_mesh.position = Vector3(0.0, height * 0.5, 0.0)
	body_mat = _make_mat(dormant_color)
	body_mesh.material_override = body_mat
	add_child(body_mesh)

	var head := MeshInstance3D.new()
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.5, 0.34, 0.5) if kind == BossKind.A else Vector3(0.4, 0.28, 0.4)
	head.mesh = head_mesh
	head.position = Vector3(0.0, 0.42 if kind == BossKind.A else 0.33, 0.0)
	head.material_override = _make_mat(Color(0.52, 0.42, 0.30) if kind == BossKind.A else Color(0.34, 0.48, 0.52))
	body_mesh.add_child(head)

	arm_mesh = MeshInstance3D.new()
	var arm_mesh_data := BoxMesh.new()
	arm_mesh_data.size = Vector3(0.34, 0.34, 1.5) if kind == BossKind.A else Vector3(0.26, 0.26, 1.3)
	arm_mesh.mesh = arm_mesh_data
	arm_mesh.position = Vector3(0.0, 1.2 if kind == BossKind.A else 1.02, -0.85 if kind == BossKind.A else -0.74)
	arm_mat = _make_mat(dormant_arm_color)
	arm_mesh.material_override = arm_mat
	add_child(arm_mesh)

	_build_telegraph()
	_set_state(State.DORMANT)

func _apply_profile(kind: int) -> void:
	boss_kind = kind
	if kind == BossKind.B:
		boss_id = "boss_b_lunge"
		display_name = "Boss B"
		max_hp = GameConfig.BOSS_B_MAX_HP
		hp = max_hp
		move_speed = GameConfig.BOSS_B_MOVE_SPEED
		trigger_range = GameConfig.BOSS_B_TRIGGER_RANGE
		stand_range = GameConfig.BOSS_B_STAND_RANGE
		attack_cooldown_time = GameConfig.BOSS_B_ATTACK_COOLDOWN
		stun_time = GameConfig.BOSS_B_STUN_TIME
		flash_time = GameConfig.BOSS_B_FLASH_TIME
		knockback_speed = GameConfig.BOSS_B_KNOCKBACK_SPEED
		recovery_time = GameConfig.BOSS_B_RECOVERY_TIME
		radius = GameConfig.BOSS_B_RADIUS
		height = GameConfig.BOSS_B_HEIGHT
		normal_color = GameConfig.BOSS_B_NORMAL_COLOR
		dormant_color = GameConfig.BOSS_B_DORMANT_COLOR
		recovery_color = GameConfig.BOSS_B_RECOVERY_COLOR
		arm_color = GameConfig.BOSS_B_ARM_COLOR
		dormant_arm_color = GameConfig.BOSS_B_DORMANT_ARM_COLOR
		recovery_arm_color = GameConfig.BOSS_B_RECOVERY_ARM_COLOR
		telegraph_color = GameConfig.BOSS_B_TELEGRAPH_COLOR
		windup_color = Color(1.0, 0.72, 0.22)
	else:
		boss_id = "boss_a_heavy"
		display_name = "Boss A"
		max_hp = GameConfig.BOSS_A_MAX_HP
		hp = max_hp
		move_speed = GameConfig.BOSS_A_MOVE_SPEED
		trigger_range = GameConfig.BOSS_A_TRIGGER_RANGE
		stand_range = GameConfig.BOSS_A_SMASH_RANGE - 0.8
		attack_cooldown_time = GameConfig.BOSS_A_ATTACK_COOLDOWN
		stun_time = GameConfig.BOSS_A_STUN_TIME
		flash_time = GameConfig.BOSS_A_FLASH_TIME
		knockback_speed = GameConfig.BOSS_A_KNOCKBACK_SPEED
		recovery_time = GameConfig.BOSS_A_RECOVERY_TIME
		radius = GameConfig.BOSS_A_RADIUS
		height = GameConfig.BOSS_A_HEIGHT
		normal_color = GameConfig.BOSS_A_NORMAL_COLOR
		dormant_color = GameConfig.BOSS_A_DORMANT_COLOR
		recovery_color = GameConfig.BOSS_A_RECOVERY_COLOR
		arm_color = GameConfig.BOSS_A_ARM_COLOR
		dormant_arm_color = GameConfig.BOSS_A_DORMANT_ARM_COLOR
		recovery_arm_color = GameConfig.BOSS_A_RECOVERY_ARM_COLOR
		telegraph_color = GameConfig.BOSS_A_TELEGRAPH_COLOR
		windup_color = Color(0.95, 0.42, 0.12)

func _make_mat(albedo: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.emission_enabled = true
	m.emission = albedo
	m.emission_energy_multiplier = 0.0
	return m

func _make_telegraph_mat(alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(telegraph_color.r, telegraph_color.g, telegraph_color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = telegraph_color
	m.emission_energy_multiplier = 0.8
	return m

func _build_telegraph() -> void:
	telegraph_root = Node3D.new()
	telegraph_root.name = "AttackTelegraph"
	telegraph_root.visible = false
	add_child(telegraph_root)

	smash_indicator = MeshInstance3D.new()
	smash_indicator.name = "AreaDisc"
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = disc_base_radius
	disc_mesh.bottom_radius = disc_base_radius
	disc_mesh.height = 0.02
	disc_mesh.radial_segments = 40
	smash_indicator.mesh = disc_mesh
	smash_indicator_mat = _make_telegraph_mat(GameConfig.BOSS_TELEGRAPH_ALPHA_MIN)
	smash_indicator.material_override = smash_indicator_mat
	smash_indicator.position = Vector3(0.0, GameConfig.BOSS_TELEGRAPH_DISC_Y, 0.0)
	telegraph_root.add_child(smash_indicator)

	smash_ring = MeshInstance3D.new()
	smash_ring.name = "AreaRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = disc_base_radius - GameConfig.BOSS_TELEGRAPH_RING_WIDTH
	ring_mesh.outer_radius = disc_base_radius
	ring_mesh.rings = 40
	ring_mesh.ring_segments = 6
	smash_ring.mesh = ring_mesh
	smash_ring_mat = _make_telegraph_mat(0.75)
	smash_ring.material_override = smash_ring_mat
	smash_ring.position = Vector3(0.0, GameConfig.BOSS_TELEGRAPH_RING_Y, 0.0)
	telegraph_root.add_child(smash_ring)

	lunge_indicator = MeshInstance3D.new()
	lunge_indicator.name = "LungeLane"
	var lane_mesh := BoxMesh.new()
	lane_mesh.size = Vector3(lane_base_half_width * 2.0, 0.02, lane_base_length)
	lunge_indicator.mesh = lane_mesh
	lunge_indicator_mat = _make_telegraph_mat(GameConfig.BOSS_TELEGRAPH_ALPHA_MIN)
	lunge_indicator.material_override = lunge_indicator_mat
	lunge_indicator.position = Vector3(0.0, GameConfig.BOSS_TELEGRAPH_LANE_Y, -lane_base_length * 0.5)
	telegraph_root.add_child(lunge_indicator)

func _show_telegraph(next_type: int) -> void:
	if telegraph_root == null:
		return
	var disc_scale: float = attack_range / maxf(disc_base_radius, 0.001)
	smash_indicator.scale = Vector3(disc_scale, 1.0, disc_scale)
	smash_ring.scale = Vector3(disc_scale, 1.0, disc_scale)
	var lane_scale_x: float = attack_range / maxf(lane_base_half_width, 0.001)
	lunge_indicator.scale = Vector3(lane_scale_x, 1.0, 1.0)
	var use_disc: bool = next_type == AttackType.SMASH or next_type == AttackType.COMBO_SWEEP
	smash_indicator.visible = use_disc
	smash_ring.visible = use_disc
	lunge_indicator.visible = next_type == AttackType.LUNGE
	telegraph_root.visible = true
	smash_indicator_mat.albedo_color.a = GameConfig.BOSS_TELEGRAPH_ALPHA_MIN
	smash_ring_mat.albedo_color.a = 0.55
	lunge_indicator_mat.albedo_color.a = GameConfig.BOSS_TELEGRAPH_ALPHA_MIN
	smash_indicator_mat.emission_energy_multiplier = 0.6
	smash_ring_mat.emission_energy_multiplier = 0.9
	lunge_indicator_mat.emission_energy_multiplier = 0.6

func _hide_telegraph() -> void:
	if telegraph_root != null:
		telegraph_root.visible = false

func _update_telegraph() -> void:
	if telegraph_root == null or not is_windup:
		_hide_telegraph()
		return
	var alpha: float = lerp(GameConfig.BOSS_TELEGRAPH_ALPHA_MIN, GameConfig.BOSS_TELEGRAPH_ALPHA_MAX, windup_progress)
	var glow: float = 0.6 + 1.0 * windup_progress
	if attack_type == AttackType.SMASH or attack_type == AttackType.COMBO_SWEEP:
		smash_indicator_mat.albedo_color.a = alpha
		smash_ring_mat.albedo_color.a = minf(0.95, 0.55 + 0.4 * windup_progress)
		smash_indicator_mat.emission_energy_multiplier = glow
		smash_ring_mat.emission_energy_multiplier = 0.9 + 1.2 * windup_progress
	elif attack_type == AttackType.LUNGE:
		lunge_indicator_mat.albedo_color.a = alpha + 0.06
		lunge_indicator_mat.emission_energy_multiplier = glow

func activate(player_ref: PlayerController) -> void:
	if dead or activated:
		return
	activated = true
	target_player = player_ref
	hp = max_hp
	flash_timer = 0.0
	stun_timer = 0.0
	recovery_timer = 0.0
	attack_cd_timer = 0.0
	attack_type = AttackType.NONE
	is_windup = false
	lunge_left = 0.0
	lunge_speed = 0.0
	lunge_hit_done = false
	knock_velocity = Vector3.ZERO
	velocity = Vector3.ZERO
	_apply_body_colors(false, false)
	collision_layer = GameConfig.LAYER_WORLD
	collision_mask = GameConfig.LAYER_WORLD
	_hide_telegraph()
	_set_state(State.TRACK)
	boss_activated.emit(boss_kind)
	boss_hp_changed.emit(boss_kind, hp, max_hp)

func reset_state() -> void:
	dead = false
	activated = false
	target_player = null
	hp = max_hp
	flash_timer = 0.0
	stun_timer = 0.0
	recovery_timer = 0.0
	attack_cd_timer = 0.0
	attack_type = AttackType.NONE
	is_windup = false
	windup_total = 0.0
	windup_left = 0.0
	windup_progress = 0.0
	attack_range = 0.0
	attack_arc_cos = 1.0
	attack_damage = 0
	lunge_dir = Vector3.ZERO
	lunge_left = 0.0
	lunge_speed = 0.0
	lunge_hit_done = false
	knock_velocity = Vector3.ZERO
	velocity = Vector3.ZERO
	global_position = spawn_position
	rotation = Vector3.ZERO
	rotation_degrees = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	_hide_telegraph()
	if col_shape != null:
		col_shape.disabled = false
	if body_mesh != null:
		body_mesh.scale = Vector3.ONE
	_apply_body_colors(true, false)
	_set_state(State.DORMANT)
	boss_hp_changed.emit(boss_kind, hp, max_hp)

func _apply_body_colors(is_dormant: bool, is_recovery: bool) -> void:
	if body_mat == null or arm_mat == null:
		return
	if is_dormant:
		body_mat.albedo_color = dormant_color
		body_mat.emission = dormant_color
		arm_mat.albedo_color = dormant_arm_color
		arm_mat.emission = dormant_arm_color
	elif is_recovery:
		body_mat.albedo_color = recovery_color
		body_mat.emission = recovery_color
		arm_mat.albedo_color = recovery_arm_color
		arm_mat.emission = recovery_arm_color
	else:
		body_mat.albedo_color = normal_color
		body_mat.emission = normal_color
		arm_mat.albedo_color = arm_color
		arm_mat.emission = arm_color
	body_mat.emission_energy_multiplier = 0.0
	arm_mat.emission_energy_multiplier = 0.0

func _set_state(next_state: int) -> void:
	state = next_state
	boss_state_changed.emit(boss_kind, state)

func _physics_process(delta: float) -> void:
	if dead:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = 0.0
		return

	if not activated:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = 0.0
		return

	flash_timer = max(0.0, flash_timer - delta)
	stun_timer = max(0.0, stun_timer - delta)
	attack_cd_timer = max(0.0, attack_cd_timer - delta)
	_update_visuals()

	if state == State.STUN:
		velocity.x = knock_velocity.x
		velocity.z = knock_velocity.z
		knock_velocity = knock_velocity.move_toward(Vector3.ZERO, 16.0 * delta)
		_apply_gravity(delta)
		move_and_slide()
		if stun_timer <= 0.0:
			_set_state(State.TRACK)
		return

	if state == State.RECOVERY:
		recovery_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		if recovery_timer <= 0.0:
			attack_cd_timer = attack_cooldown_time
			_set_state(State.TRACK)
		return

	if state == State.WINDUP:
		windup_left -= delta
		windup_progress = 1.0 - clamp(windup_left / maxf(windup_total, 0.001), 0.0, 1.0)
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		_face_player()
		move_and_slide()
		if windup_left <= 0.0:
			_release_attack()
		return

	if state == State.RELEASE:
		lunge_left -= delta
		velocity.x = lunge_dir.x * lunge_speed
		velocity.z = lunge_dir.z * lunge_speed
		_apply_gravity(delta)
		move_and_slide()
		_check_lunge_hit()
		if lunge_left <= 0.0:
			_end_lunge()
		return

	_track_step(delta)

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GameConfig.GRAVITY * delta
	else:
		velocity.y = -0.5

func _face_player() -> void:
	if target_player == null:
		return
	var to_p: Vector3 = target_player.global_position - global_position
	to_p.y = 0.0
	if to_p.length_squared() > 0.001:
		rotation.y = atan2(-to_p.x, -to_p.z)

func _track_step(delta: float) -> void:
	if target_player == null or target_player.hp <= 0:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		return

	var to_p: Vector3 = target_player.global_position - global_position
	to_p.y = 0.0
	var dist: float = to_p.length()
	var dir: Vector3 = to_p.normalized() if dist > 0.001 else Vector3.ZERO

	if boss_kind == BossKind.B:
		if dist <= trigger_range:
			if attack_cd_timer <= 0.0 and dist > 0.2:
				velocity.x = 0.0
				velocity.z = 0.0
				if dir.length_squared() > 0.001:
					rotation.y = atan2(-dir.x, -dir.z)
				_apply_gravity(delta)
				move_and_slide()
				_start_attack(AttackType.LUNGE)
				return
			if dist > stand_range:
				velocity.x = dir.x * move_speed
				velocity.z = dir.z * move_speed
			else:
				velocity.x = 0.0
				velocity.z = 0.0
		else:
			velocity.x = 0.0
			velocity.z = 0.0
	else:
		if dist <= trigger_range:
			if dist > stand_range:
				velocity.x = dir.x * move_speed
				velocity.z = dir.z * move_speed
			else:
				velocity.x = 0.0
				velocity.z = 0.0
			if attack_cd_timer <= 0.0 and dist <= GameConfig.BOSS_A_SMASH_RANGE:
				velocity.x = 0.0
				velocity.z = 0.0
				if dir.length_squared() > 0.001:
					rotation.y = atan2(-dir.x, -dir.z)
				_apply_gravity(delta)
				move_and_slide()
				_start_attack(AttackType.SMASH)
				return
		else:
			velocity.x = 0.0
			velocity.z = 0.0

	rotation.y = atan2(-dir.x, -dir.z) if dir.length_squared() > 0.001 else rotation.y
	_apply_gravity(delta)
	move_and_slide()

func _start_attack(next_type: int) -> void:
	attack_type = next_type
	is_windup = true
	if next_type == AttackType.SMASH:
		windup_total = GameConfig.BOSS_A_SMASH_WINDUP
		attack_range = GameConfig.BOSS_A_SMASH_RANGE
		attack_arc_cos = GameConfig.BOSS_A_SMASH_ARC_COS
		attack_damage = GameConfig.BOSS_A_SMASH_DAMAGE
	elif next_type == AttackType.LUNGE:
		windup_total = GameConfig.BOSS_B_LUNGE_WINDUP
		attack_range = GameConfig.BOSS_B_LUNGE_RANGE
		attack_arc_cos = GameConfig.BOSS_B_LUNGE_ARC_COS
		attack_damage = GameConfig.BOSS_B_LUNGE_DAMAGE
	else:
		windup_total = GameConfig.BOSS_B_COMBO_WINDUP
		attack_range = GameConfig.BOSS_B_COMBO_RANGE
		attack_arc_cos = GameConfig.BOSS_B_COMBO_ARC_COS
		attack_damage = GameConfig.BOSS_B_COMBO_DAMAGE
	windup_left = windup_total
	windup_progress = 0.0
	lunge_hit_done = false
	_show_telegraph(next_type)
	_set_state(State.WINDUP)
	boss_windup_started.emit(boss_kind, attack_type, windup_total, attack_range)

func _release_attack() -> void:
	is_windup = false
	_hide_telegraph()
	boss_attack_released.emit(boss_kind, attack_type)
	if attack_type == AttackType.SMASH:
		_check_area_hit()
		_enter_recovery()
	elif attack_type == AttackType.LUNGE:
		var to_p: Vector3 = Vector3.ZERO
		if target_player != null:
			to_p = target_player.global_position - global_position
			to_p.y = 0.0
		lunge_dir = to_p.normalized() if to_p.length_squared() > 0.001 else -global_transform.basis.z
		lunge_dir.y = 0.0
		lunge_dir = lunge_dir.normalized()
		lunge_speed = GameConfig.BOSS_B_LUNGE_DISTANCE / GameConfig.BOSS_B_LUNGE_TIME
		lunge_left = GameConfig.BOSS_B_LUNGE_TIME
		lunge_hit_done = false
		_set_state(State.RELEASE)
	else:
		_check_area_hit()
		_enter_recovery()

func _end_lunge() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if boss_kind == BossKind.B and not dead:
		_start_attack(AttackType.COMBO_SWEEP)
	else:
		_enter_recovery()

func _check_area_hit() -> void:
	if target_player == null or target_player.hp <= 0:
		return
	var to_p: Vector3 = target_player.global_position - global_position
	to_p.y = 0.0
	var dist: float = to_p.length()
	if dist > attack_range:
		return
	var dir: Vector3 = to_p.normalized() if dist > 0.001 else Vector3.ZERO
	var facing: Vector3 = -global_transform.basis.z
	facing.y = 0.0
	facing = facing.normalized()
	if facing.dot(dir) < attack_arc_cos:
		return
	boss_hit_player.emit(boss_kind, attack_damage, dir)

func _check_lunge_hit() -> void:
	if lunge_hit_done or target_player == null or target_player.hp <= 0:
		return
	var to_p: Vector3 = target_player.global_position - global_position
	to_p.y = 0.0
	var dist: float = to_p.length()
	if dist > attack_range:
		return
	var dir: Vector3 = to_p.normalized() if dist > 0.001 else lunge_dir
	lunge_hit_done = true
	boss_hit_player.emit(boss_kind, attack_damage, dir)

func _enter_recovery() -> void:
	attack_type = AttackType.NONE
	attack_range = 0.0
	attack_arc_cos = 1.0
	attack_damage = 0
	is_windup = false
	velocity.x = 0.0
	velocity.z = 0.0
	_hide_telegraph()
	recovery_timer = recovery_time
	_set_state(State.RECOVERY)

func take_damage(amount: int, knock_dir: Vector3) -> void:
	if dead or not activated:
		return
	hp = max(0, hp - amount)
	flash_timer = flash_time
	knock_velocity = knock_dir.normalized() * knockback_speed
	boss_hp_changed.emit(boss_kind, hp, max_hp)
	if hp <= 0:
		_die()
		return
	if state != State.WINDUP and state != State.RELEASE:
		stun_timer = stun_time
		_set_state(State.STUN)

func _die() -> void:
	dead = true
	activated = false
	attack_type = AttackType.NONE
	is_windup = false
	windup_total = 0.0
	windup_left = 0.0
	windup_progress = 0.0
	attack_range = 0.0
	attack_arc_cos = 1.0
	attack_damage = 0
	stun_timer = 0.0
	recovery_timer = 0.0
	attack_cd_timer = 0.0
	velocity = Vector3.ZERO
	knock_velocity = Vector3.ZERO
	lunge_dir = Vector3.ZERO
	lunge_left = 0.0
	lunge_speed = 0.0
	lunge_hit_done = true
	_hide_telegraph()
	collision_layer = 0
	collision_mask = 0
	rotation_degrees = Vector3(78.0, rotation_degrees.y, 0.0)
	if col_shape != null:
		col_shape.disabled = true
	if body_mat != null:
		body_mat.albedo_color = Color(0.22, 0.22, 0.22)
		body_mat.emission_energy_multiplier = 0.0
	if arm_mat != null:
		arm_mat.albedo_color = Color(0.22, 0.22, 0.22)
		arm_mat.emission_energy_multiplier = 0.0
	_set_state(State.DEAD)
	boss_hp_changed.emit(boss_kind, hp, max_hp)
	boss_died.emit(boss_kind)

func _update_visuals() -> void:
	if body_mat == null:
		return
	_update_telegraph()
	if flash_timer > 0.0:
		body_mat.albedo_color = flash_color
		arm_mat.albedo_color = flash_color
		body_mat.emission = flash_color
		arm_mat.emission = flash_color
		var flash_ratio: float = clamp(flash_timer / maxf(flash_time, 0.001), 0.0, 1.0)
		body_mat.emission_energy_multiplier = 1.5 * flash_ratio
		arm_mat.emission_energy_multiplier = 1.5 * flash_ratio
	elif is_windup:
		body_mat.albedo_color = normal_color.lerp(windup_color, 0.4 + 0.6 * windup_progress)
		arm_mat.albedo_color = normal_color.lerp(windup_color, 0.4 + 0.6 * windup_progress)
		body_mat.emission = windup_color
		arm_mat.emission = windup_color
		body_mat.emission_energy_multiplier = 0.2 + 1.0 * windup_progress
		arm_mat.emission_energy_multiplier = 0.3 + 1.2 * windup_progress
	else:
		var is_recovery: bool = state == State.RECOVERY
		body_mat.albedo_color = recovery_color if is_recovery else normal_color
		arm_mat.albedo_color = recovery_arm_color if is_recovery else arm_color
		body_mat.emission = body_mat.albedo_color
		arm_mat.emission = body_mat.albedo_color
		body_mat.emission_energy_multiplier = 0.0
		arm_mat.emission_energy_multiplier = 0.0
	if arm_mesh != null:
		if is_windup:
			if boss_kind == BossKind.A:
				arm_mesh.position.y = lerp(1.2, 1.85, windup_progress)
				arm_mesh.position.z = lerp(-0.85, -0.45, windup_progress)
			else:
				arm_mesh.position.y = lerp(1.02, 1.35, windup_progress)
				arm_mesh.position.z = lerp(-0.74, -0.25, windup_progress)
		elif state == State.RELEASE:
			arm_mesh.position.y = 0.95 if boss_kind == BossKind.A else 0.88
			arm_mesh.position.z = -1.35 if boss_kind == BossKind.A else -1.25
		else:
			arm_mesh.position.y = 1.2 if boss_kind == BossKind.A else 1.02
			arm_mesh.position.z = -0.85 if boss_kind == BossKind.A else -0.74

func get_hp_ratio() -> float:
	return clamp(float(hp) / float(max(max_hp, 1)), 0.0, 1.0)

func get_state_name() -> String:
	match state:
		State.DORMANT:
			return "DORMANT"
		State.TRACK:
			return "TRACK"
		State.WINDUP:
			return "WINDUP"
		State.RELEASE:
			return "RELEASE"
		State.RECOVERY:
			return "RECOVERY"
		State.STUN:
			return "STUN"
		State.DEAD:
			return "DEAD"
	return "UNKNOWN"