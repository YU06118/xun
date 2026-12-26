extends CharacterBody3D


const GameConfig = preload("res://scripts/GameConfig.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")

signal dummy_activated()
signal dummy_hp_changed(current_hp: int, max_hp: int)
signal dummy_died()
signal dummy_hit_player(damage: int, knock_dir: Vector3)

var max_hp: int = PrologueConfig.DUMMY_MAX_HP
var hp: int = PrologueConfig.DUMMY_MAX_HP
var activated: bool = false
var dead: bool = false
var state: String = "DORMANT"
var target_player: Node3D = null
var spawn_position: Vector3 = Vector3.ZERO

var attack_cd_timer: float = 0.0
var windup_timer: float = 0.0
var windup_total: float = PrologueConfig.DUMMY_WINDUP
var windup_progress: float = 0.0
var recovery_timer: float = 0.0
var stun_timer: float = 0.0
var flash_timer: float = 0.0
var knock_velocity: Vector3 = Vector3.ZERO
var hit_emitted: bool = false
var last_hit_frame: int = -1

var body_mesh: MeshInstance3D
var body_mat: StandardMaterial3D
var head_mesh: MeshInstance3D
var col_shape: CollisionShape3D
var telegraph: MeshInstance3D
var telegraph_mat: StandardMaterial3D

func setup() -> void:
	spawn_position = position
	hp = max_hp
	collision_layer = 0
	collision_mask = 0

	col_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = PrologueConfig.DUMMY_RADIUS
	cap.height = PrologueConfig.DUMMY_HEIGHT
	col_shape.shape = cap
	col_shape.position = Vector3(0.0, PrologueConfig.DUMMY_HEIGHT * 0.5, 0.0)
	add_child(col_shape)

	body_mesh = MeshInstance3D.new()
	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = PrologueConfig.DUMMY_RADIUS
	cap_mesh.height = PrologueConfig.DUMMY_HEIGHT
	body_mesh.mesh = cap_mesh
	body_mesh.position = Vector3(0.0, PrologueConfig.DUMMY_HEIGHT * 0.5, 0.0)
	body_mat = _make_mat(PrologueConfig.DUMMY_COLOR)
	body_mesh.material_override = body_mat
	add_child(body_mesh)

	head_mesh = MeshInstance3D.new()
	var head_box := BoxMesh.new()
	head_box.size = Vector3(0.34, 0.3, 0.34)
	head_mesh.mesh = head_box
	head_mesh.position = Vector3(0.0, 1.18, 0.0)
	head_mesh.material_override = _make_mat(Color(0.72, 0.64, 0.50))
	body_mesh.add_child(head_mesh)

	telegraph = MeshInstance3D.new()
	telegraph.name = "DummyTelegraph"
	var disc := CylinderMesh.new()
	disc.top_radius = PrologueConfig.DUMMY_ATTACK_RANGE
	disc.bottom_radius = PrologueConfig.DUMMY_ATTACK_RANGE
	disc.height = 0.02
	disc.radial_segments = 32
	telegraph.mesh = disc
	telegraph_mat = _make_telegraph_mat()
	telegraph.material_override = telegraph_mat
	telegraph.position = Vector3(0.0, 0.03, 0.0)
	telegraph.visible = false
	add_child(telegraph)

	_set_state("DORMANT")

func _make_mat(albedo: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.emission_enabled = true
	m.emission = albedo
	m.emission_energy_multiplier = 0.0
	return m

func _make_telegraph_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var c: Color = PrologueConfig.DUMMY_TELEGRAPH_COLOR
	m.albedo_color = Color(c.r, c.g, c.b, 0.18)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.7
	return m

func _set_state(next_state: String) -> void:
	state = next_state

func activate(player_ref: Node3D) -> bool:
	if dead or activated:
		return false
	activated = true
	target_player = player_ref
	hp = max_hp
	attack_cd_timer = 0.0
	windup_timer = 0.0
	recovery_timer = 0.0
	stun_timer = 0.0
	flash_timer = 0.0
	knock_velocity = Vector3.ZERO
	hit_emitted = false
	collision_layer = GameConfig.LAYER_WORLD
	collision_mask = GameConfig.LAYER_WORLD
	_set_state("TRACK")
	dummy_activated.emit()
	dummy_hp_changed.emit(hp, max_hp)
	return true

func reset_state() -> void:
	dead = false
	activated = false
	target_player = null
	hp = max_hp
	attack_cd_timer = 0.0
	windup_timer = 0.0
	windup_progress = 0.0
	recovery_timer = 0.0
	stun_timer = 0.0
	flash_timer = 0.0
	knock_velocity = Vector3.ZERO
	hit_emitted = false
	global_position = spawn_position
	rotation = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	if col_shape != null:
		col_shape.disabled = false
	if body_mesh != null:
		body_mesh.scale = Vector3.ONE
	if telegraph != null:
		telegraph.visible = false
	if body_mat != null:
		body_mat.albedo_color = PrologueConfig.DUMMY_COLOR
		body_mat.emission_energy_multiplier = 0.0
	_set_state("DORMANT")
	dummy_hp_changed.emit(hp, max_hp)

func _physics_process(delta: float) -> void:
	if dead or not activated:
		return
	attack_cd_timer = maxf(0.0, attack_cd_timer - delta)
	flash_timer = maxf(0.0, flash_timer - delta)
	stun_timer = maxf(0.0, stun_timer - delta)
	_update_visuals()

	if state == "STUN":
		velocity.x = knock_velocity.x
		velocity.z = knock_velocity.z
		knock_velocity = knock_velocity.move_toward(Vector3.ZERO, 14.0 * delta)
		_apply_gravity(delta)
		move_and_slide()
		if stun_timer <= 0.0:
			_set_state("TRACK")
		return

	if state == "RECOVERY":
		recovery_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		if recovery_timer <= 0.0:
			attack_cd_timer = PrologueConfig.DUMMY_COOLDOWN
			_set_state("TRACK")
		return

	if state == "WINDUP":
		windup_timer -= delta
		windup_progress = 1.0 - clampf(windup_timer / maxf(windup_total, 0.001), 0.0, 1.0)
		velocity.x = 0.0
		velocity.z = 0.0
		_face_target()
		_apply_gravity(delta)
		move_and_slide()
		if windup_timer <= 0.0:
			_release_attack()
		return

	_track_step(delta)

func _track_step(delta: float) -> void:
	if target_player == null:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		return
	if bool(target_player.get("hp") <= 0):
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity(delta)
		move_and_slide()
		return
	var to_p: Vector3 = target_player.global_position - global_position
	to_p.y = 0.0
	var dist: float = to_p.length()
	var dir: Vector3 = to_p.normalized() if dist > 0.001 else Vector3.ZERO
	if dist > PrologueConfig.DUMMY_ATTACK_RANGE * 0.88:
		velocity.x = dir.x * PrologueConfig.DUMMY_MOVE_SPEED
		velocity.z = dir.z * PrologueConfig.DUMMY_MOVE_SPEED
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if attack_cd_timer <= 0.0:
			if dir.length_squared() > 0.001:
				rotation.y = atan2(-dir.x, -dir.z)
			_apply_gravity(delta)
			move_and_slide()
			_start_windup()
			return
	if dir.length_squared() > 0.001:
		rotation.y = atan2(-dir.x, -dir.z)
	_apply_gravity(delta)
	move_and_slide()

func _start_windup() -> void:
	windup_total = PrologueConfig.DUMMY_WINDUP
	windup_timer = windup_total
	windup_progress = 0.0
	hit_emitted = false
	if telegraph != null:
		telegraph.visible = true
	if telegraph_mat != null:
		telegraph_mat.albedo_color.a = 0.16
	_set_state("WINDUP")

func _release_attack() -> void:
	if telegraph != null:
		telegraph.visible = false
	if not hit_emitted and target_player != null and bool(target_player.get("hp") > 0):
		var to_p: Vector3 = target_player.global_position - global_position
		to_p.y = 0.0
		var dist: float = to_p.length()
		if dist <= PrologueConfig.DUMMY_ATTACK_RANGE + 0.15:
			var dir: Vector3 = to_p.normalized() if dist > 0.001 else -global_transform.basis.z
			var facing: Vector3 = -global_transform.basis.z
			facing.y = 0.0
			facing = facing.normalized()
			if facing.dot(dir) >= PrologueConfig.DUMMY_ATTACK_ARC_COS:
				hit_emitted = true
				dummy_hit_player.emit(PrologueConfig.DUMMY_DAMAGE, dir)
	_set_state("RECOVERY")
	recovery_timer = PrologueConfig.DUMMY_RECOVERY
	velocity.x = 0.0
	velocity.z = 0.0

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GameConfig.GRAVITY * delta
	else:
		velocity.y = -0.5

func _face_target() -> void:
	if target_player == null:
		return
	var to_p: Vector3 = target_player.global_position - global_position
	to_p.y = 0.0
	if to_p.length_squared() > 0.001:
		rotation.y = atan2(-to_p.x, -to_p.z)

func take_damage(amount: int, knock_dir: Vector3) -> int:
	if dead or not activated:
		return 0
	if amount <= 0:
		return 0
	var actual: int = min(amount, hp)
	hp = max(0, hp - amount)
	flash_timer = PrologueConfig.DUMMY_FLASH
	if knock_dir.length_squared() > 0.0001:
		var kd: Vector3 = knock_dir
		kd.y = 0.0
		knock_velocity = kd.normalized() * PrologueConfig.DUMMY_KNOCKBACK
	dummy_hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()
		return actual
	if state != "WINDUP":
		stun_timer = PrologueConfig.DUMMY_STUN
		_set_state("STUN")
	return actual

func _die() -> void:
	dead = true
	activated = false
	state = "DEAD"
	collision_layer = 0
	collision_mask = 0
	if col_shape != null:
		col_shape.disabled = true
	if telegraph != null:
		telegraph.visible = false
	rotation_degrees = Vector3(82.0, rotation_degrees.y, 0.0)
	if body_mat != null:
		body_mat.albedo_color = Color(0.24, 0.24, 0.24)
		body_mat.emission_energy_multiplier = 0.0
	dummy_hp_changed.emit(hp, max_hp)
	dummy_died.emit()

func _update_visuals() -> void:
	if body_mat == null:
		return
	if flash_timer > 0.0:
		body_mat.albedo_color = Color(1.0, 1.0, 1.0)
		body_mat.emission = Color(1.0, 1.0, 1.0)
		body_mat.emission_energy_multiplier = 1.2 * clampf(flash_timer / maxf(PrologueConfig.DUMMY_FLASH, 0.001), 0.0, 1.0)
	elif state == "WINDUP":
		var c: Color = PrologueConfig.DUMMY_TELEGRAPH_COLOR
		body_mat.albedo_color = PrologueConfig.DUMMY_COLOR.lerp(c, 0.35 + 0.45 * windup_progress)
		body_mat.emission = c
		body_mat.emission_energy_multiplier = 0.2 + 0.9 * windup_progress
		if telegraph_mat != null:
			telegraph_mat.albedo_color.a = lerpf(0.16, 0.36, windup_progress)
	else:
		body_mat.albedo_color = PrologueConfig.DUMMY_COLOR
		body_mat.emission = PrologueConfig.DUMMY_COLOR
		body_mat.emission_energy_multiplier = 0.0

func get_hp_ratio() -> float:
	return clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)

func get_hooks() -> Dictionary:
	return {
		"name": PrologueConfig.PROLOGUE_DUMMY_NAME,
		"state": state,
		"activated": activated,
		"dead": dead,
		"hp": hp,
		"max_hp": max_hp,
		"hp_ratio": get_hp_ratio(),
		"position": [global_position.x, global_position.y, global_position.z],
		"spawn_position": [spawn_position.x, spawn_position.y, spawn_position.z],
		"windup": windup_total,
		"windup_left": windup_timer,
		"windup_progress": windup_progress,
		"attack_range": PrologueConfig.DUMMY_ATTACK_RANGE,
		"attack_damage": PrologueConfig.DUMMY_DAMAGE,
		"cooldown": PrologueConfig.DUMMY_COOLDOWN,
		"collision_layer": collision_layer,
		"collision_mask": collision_mask,
	}
