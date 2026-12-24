extends CharacterBody3D

const GameConfig = preload("res://scripts/GameConfig.gd")
const PlayerController = preload("res://scripts/PlayerController.gd")

signal dummy_hit_player(damage: int, knock_dir: Vector3)
signal dummy_died()

var hp: int = GameConfig.DUMMY_MAX_HP
var active: bool = false
var dead: bool = false
var target_player: PlayerController = null

var stun_timer: float = 0.0
var flash_timer: float = 0.0
var windup_timer: float = 0.0
var attack_cd_timer: float = 0.0
var knock_velocity: Vector3 = Vector3.ZERO

var body_mesh: MeshInstance3D
var body_mat: StandardMaterial3D
var arm_mesh: MeshInstance3D
var arm_mat: StandardMaterial3D
var attack_area: Area3D
var col_shape: CollisionShape3D

var normal_color: Color = Color(0.68, 0.62, 0.52)
var flash_color: Color = Color(1.0, 1.0, 1.0)
var windup_color: Color = Color(0.95, 0.48, 0.15)

func setup() -> void:
	collision_layer = GameConfig.LAYER_WORLD
	collision_mask = GameConfig.LAYER_WORLD

	col_shape = CollisionShape3D.new()
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = 0.42
	cap_shape.height = 1.7
	col_shape.shape = cap_shape
	col_shape.position = Vector3(0.0, 0.85, 0.0)
	add_child(col_shape)

	body_mesh = MeshInstance3D.new()
	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = 0.42
	cap_mesh.height = 1.7
	body_mesh.mesh = cap_mesh
	body_mesh.position = Vector3(0.0, 0.85, 0.0)
	body_mat = _make_mat(normal_color)
	body_mesh.material_override = body_mat
	add_child(body_mesh)

	var head_box := MeshInstance3D.new()
	var hb_mesh := BoxMesh.new()
	hb_mesh.size = Vector3(0.55, 0.22, 0.55)
	head_box.mesh = hb_mesh
	head_box.position = Vector3(0.0, 0.35, 0.0)
	head_box.material_override = _make_mat(Color(0.35, 0.26, 0.16))
	body_mesh.add_child(head_box)

	arm_mesh = MeshInstance3D.new()
	var arm_box := BoxMesh.new()
	arm_box.size = Vector3(0.28, 0.28, 1.1)
	arm_mesh.mesh = arm_box
	arm_mesh.position = Vector3(0.0, 1.05, -0.72)
	arm_mat = _make_mat(Color(0.55, 0.42, 0.34))
	arm_mesh.material_override = arm_mat
	add_child(arm_mesh)

	attack_area = Area3D.new()
	attack_area.position = Vector3(0.0, 0.9, -0.9)
	attack_area.monitoring = true
	attack_area.monitorable = true
	attack_area.collision_layer = 0
	attack_area.collision_mask = GameConfig.LAYER_PLAYER
	var atk_col := CollisionShape3D.new()
	var atk_shape := BoxShape3D.new()
	atk_shape.size = Vector3(1.4, 1.2, 1.8)
	atk_col.shape = atk_shape
	attack_area.add_child(atk_col)
	add_child(attack_area)

func _make_mat(albedo: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	return m

func activate(player_ref: PlayerController) -> void:
	if dead:
		return
	target_player = player_ref
	active = true

func _physics_process(delta: float) -> void:
	if dead:
		if not is_on_floor():
			velocity.y -= GameConfig.GRAVITY * delta
		else:
			velocity.y = -0.5
		move_and_slide()
		return

	if not is_on_floor():
		velocity.y -= GameConfig.GRAVITY * delta
	else:
		velocity.y = -0.5

	stun_timer = max(0.0, stun_timer - delta)
	flash_timer = max(0.0, flash_timer - delta)
	attack_cd_timer = max(0.0, attack_cd_timer - delta)

	if flash_timer > 0.0:
		body_mat.albedo_color = flash_color
		arm_mat.albedo_color = flash_color
	elif windup_timer > 0.0:
		body_mat.albedo_color = windup_color
		arm_mat.albedo_color = windup_color
	else:
		body_mat.albedo_color = normal_color
		arm_mat.albedo_color = Color(0.55, 0.42, 0.34)

	if not active:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if stun_timer > 0.0:
		velocity.x = knock_velocity.x
		velocity.z = knock_velocity.z
		knock_velocity = knock_velocity.move_toward(Vector3.ZERO, 18.0 * delta)
		move_and_slide()
		return

	if windup_timer > 0.0:
		windup_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		arm_mesh.position.y = lerp(1.05, 1.35, 1.0 - clamp(windup_timer / GameConfig.DUMMY_WINDUP_TIME, 0.0, 1.0))
		if windup_timer <= 0.0:
			arm_mesh.position.y = 1.05
			_do_attack_release()
		move_and_slide()
		return

	if target_player != null and target_player.hp > 0:
		var to_player: Vector3 = target_player.global_position - global_position
		to_player.y = 0.0
		var dist: float = to_player.length()
		var dir: Vector3 = to_player.normalized() if dist > 0.001 else Vector3.ZERO

		if dist <= GameConfig.DUMMY_ATTACK_RANGE and attack_cd_timer <= 0.0:
			windup_timer = GameConfig.DUMMY_WINDUP_TIME
			velocity.x = 0.0
			velocity.z = 0.0
			if dir.length_squared() > 0.001:
				rotation.y = atan2(-dir.x, -dir.z)
		else:
			if dist > 1.25:
				velocity.x = dir.x * GameConfig.DUMMY_MOVE_SPEED
				velocity.z = dir.z * GameConfig.DUMMY_MOVE_SPEED
			else:
				velocity.x = 0.0
				velocity.z = 0.0
			if dir.length_squared() > 0.001:
				rotation.y = atan2(-dir.x, -dir.z)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()

func _do_attack_release() -> void:
	attack_cd_timer = GameConfig.DUMMY_ATTACK_COOLDOWN
	if target_player == null or target_player.hp <= 0:
		return

	var hit: bool = false
	var bodies: Array[Node3D] = attack_area.get_overlapping_bodies()
	if bodies.has(target_player):
		hit = true
	else:
		var to_p: Vector3 = target_player.global_position - global_position
		to_p.y = 0.0
		if to_p.length() <= GameConfig.DUMMY_ATTACK_RANGE:
			hit = true

	if hit:
		var knock_dir: Vector3 = target_player.global_position - global_position
		knock_dir.y = 0.0
		dummy_hit_player.emit(GameConfig.DUMMY_ATTACK_DAMAGE, knock_dir.normalized())

func take_damage(amount: int, knock_dir: Vector3) -> void:
	if dead:
		return
	hp -= amount
	flash_timer = GameConfig.DUMMY_FLASH_TIME
	stun_timer = GameConfig.DUMMY_STUN_TIME
	windup_timer = 0.0
	arm_mesh.position.y = 1.05
	knock_velocity = knock_dir.normalized() * GameConfig.DUMMY_KNOCKBACK_SPEED

	if hp <= 0:
		_dead_cleanup()
		dummy_died.emit()

func _dead_cleanup() -> void:
	dead = true
	active = false
	hp = 0
	velocity = Vector3.ZERO
	knock_velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	if col_shape != null:
		col_shape.disabled = true
	if attack_area != null:
		attack_area.monitoring = false
		attack_area.monitorable = false
	body_mat.albedo_color = Color(0.22, 0.22, 0.22)
	arm_mat.albedo_color = Color(0.22, 0.22, 0.22)
	rotation.z = deg_to_rad(78.0)
	position.y = 0.25
