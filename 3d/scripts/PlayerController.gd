extends CharacterBody3D

const GameConfig = preload("res://scripts/GameConfig.gd")

signal player_hp_changed(current_hp: int, max_hp: int)
signal player_attacked(origin: Vector3, dir: Vector3)
signal player_died()

var max_hp: int = GameConfig.PLAYER_MAX_HP
var hp: int = GameConfig.PLAYER_MAX_HP
var controls_locked: bool = false
var double_jump_unlocked: bool = false
var double_jump_used: bool = false
var camera_ref: Camera3D = null
var camera_rig: Node3D = null

var facing_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var attack_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var attack_used_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var dodge_timer: float = 0.0
var dodge_cd_timer: float = 0.0
var dodge_dir: Vector3 = Vector3.ZERO
var invuln_timer: float = 0.0
var hit_stun_timer: float = 0.0
var attack_cd_timer: float = 0.0
var attack_visual_timer: float = 0.0
var flash_timer: float = 0.0
var jump_requested: bool = false
var attack_requested: bool = false
var dodge_requested: bool = false

var body_mesh: MeshInstance3D
var body_mat: StandardMaterial3D
var attack_vis_mesh: MeshInstance3D
var attack_vis_mat: StandardMaterial3D
var attack_pivot: Node3D
var dodge_ghost: MeshInstance3D
var dodge_ghost_mat: StandardMaterial3D
var ghost_timer: float = 0.0

var normal_color: Color = Color(0.28, 0.68, 0.82)
var hit_color: Color = Color(0.95, 0.20, 0.20)
var dodge_color: Color = Color(0.62, 0.92, 1.0)

func setup() -> void:
	collision_layer = GameConfig.LAYER_PLAYER
	collision_mask = GameConfig.LAYER_WORLD

	var col := CollisionShape3D.new()
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = 0.35
	cap_shape.height = 1.6
	col.shape = cap_shape
	col.position = Vector3(0.0, 0.8, 0.0)
	add_child(col)

	body_mesh = MeshInstance3D.new()
	var cap_mesh := CapsuleMesh.new()
	cap_mesh.radius = 0.35
	cap_mesh.height = 1.6
	body_mesh.mesh = cap_mesh
	body_mesh.position = Vector3(0.0, 0.8, 0.0)
	body_mat = _make_mat(normal_color)
	body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_mesh.material_override = body_mat
	add_child(body_mesh)

	var nose := MeshInstance3D.new()
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.22, 0.22, 0.22)
	nose.mesh = nose_mesh
	nose.position = Vector3(0.0, 1.05, -0.42)
	nose.material_override = _make_mat(Color(0.95, 0.92, 0.55))
	body_mesh.add_child(nose)

	attack_pivot = Node3D.new()
	attack_pivot.name = "AttackVisualPivot"
	add_child(attack_pivot)

	attack_vis_mesh = MeshInstance3D.new()
	var atk_mesh := BoxMesh.new()
	atk_mesh.size = Vector3(1.1, 0.28, 1.5)
	attack_vis_mesh.mesh = atk_mesh
	attack_vis_mesh.position = Vector3(0.0, 1.0, -GameConfig.ATTACK_RANGE * 0.55)
	attack_vis_mat = _make_mat(Color(0.9, 0.95, 1.0), Color(0.5, 0.8, 1.0), 1.0)
	attack_vis_mesh.material_override = attack_vis_mat
	attack_vis_mesh.visible = false
	attack_pivot.add_child(attack_vis_mesh)

func _ready() -> void:
	dodge_ghost = MeshInstance3D.new()
	var ghost_mesh := CapsuleMesh.new()
	ghost_mesh.radius = 0.35
	ghost_mesh.height = 1.6
	dodge_ghost.mesh = ghost_mesh
	dodge_ghost_mat = StandardMaterial3D.new()
	dodge_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dodge_ghost_mat.albedo_color = Color(dodge_color.r, dodge_color.g, dodge_color.b, 0.0)
	dodge_ghost_mat.emission_enabled = true
	dodge_ghost_mat.emission = dodge_color
	dodge_ghost_mat.emission_energy_multiplier = 1.2
	dodge_ghost.material_override = dodge_ghost_mat
	dodge_ghost.top_level = true
	dodge_ghost.visible = false
	add_child(dodge_ghost)

func _make_mat(albedo: Color, emission_color: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_color
		m.emission_energy_multiplier = emission_energy
	return m

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_SPACE:
				jump_requested = true
			elif ke.keycode == KEY_SHIFT:
				dodge_requested = true
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			attack_dir = _camera_forward()
			attack_used_dir = attack_dir
			attack_requested = true

func _camera_forward() -> Vector3:
	if camera_rig != null and camera_rig.has_method("horizontal_forward"):
		var f: Vector3 = camera_rig.horizontal_forward()
		if f.length_squared() > 0.001:
			return f.normalized()
	if camera_ref != null:
		var f2: Vector3 = -camera_ref.global_transform.basis.z
		f2.y = 0.0
		if f2.length_squared() > 0.001:
			return f2.normalized()
	return Vector3(0.0, 0.0, -1.0)

func _physics_process(delta: float) -> void:
	dodge_cd_timer = max(0.0, dodge_cd_timer - delta)
	invuln_timer = max(0.0, invuln_timer - delta)
	hit_stun_timer = max(0.0, hit_stun_timer - delta)
	attack_cd_timer = max(0.0, attack_cd_timer - delta)
	attack_visual_timer = max(0.0, attack_visual_timer - delta)
	flash_timer = max(0.0, flash_timer - delta)
	ghost_timer = max(0.0, ghost_timer - delta)

	var cam_forward: Vector3 = _camera_forward()
	facing_dir = cam_forward
	body_mesh.rotation.y = atan2(-facing_dir.x, -facing_dir.z)

	if flash_timer > 0.0:
		body_mat.albedo_color = hit_color
	elif dodge_timer > 0.0:
		body_mat.albedo_color = dodge_color
	else:
		body_mat.albedo_color = normal_color

	var body_alpha: float = 0.5 if dodge_timer > 0.0 else 1.0
	body_mat.albedo_color.a = body_alpha
	body_mat.emission_enabled = true
	body_mat.emission = dodge_color if dodge_timer > 0.0 else normal_color
	body_mat.emission_energy_multiplier = 1.1 if dodge_timer > 0.0 else 0.0

	if dodge_ghost != null:
		dodge_ghost.visible = ghost_timer > 0.0
		if dodge_ghost.visible:
			dodge_ghost_mat.albedo_color.a = 0.45 * clamp(ghost_timer / 0.32, 0.0, 1.0)

	attack_vis_mesh.visible = attack_visual_timer > 0.0
	var vis_dir: Vector3 = attack_used_dir if attack_visual_timer > 0.0 else attack_dir
	if attack_pivot != null:
		attack_pivot.rotation.y = atan2(-vis_dir.x, -vis_dir.z)

	if controls_locked or hp <= 0:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= GameConfig.GRAVITY * delta
		else:
			velocity.y = -0.5
		jump_requested = false
		attack_requested = false
		dodge_requested = false
		move_and_slide()
		_clamp_inside_bounds()
		return

	if hit_stun_timer > 0.0:
		attack_requested = false
		dodge_requested = false
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		if not is_on_floor():
			velocity.y -= GameConfig.GRAVITY * delta
		move_and_slide()
		_clamp_inside_bounds()
		return

	if dodge_timer > 0.0:
		attack_requested = false
		dodge_timer -= delta
		velocity.x = dodge_dir.x * GameConfig.DODGE_SPEED
		velocity.z = dodge_dir.z * GameConfig.DODGE_SPEED
		if not is_on_floor():
			velocity.y -= GameConfig.GRAVITY * delta
		move_and_slide()
		_clamp_inside_bounds()
		return

	if is_on_floor():
		velocity.y = -0.5
		double_jump_used = false
	else:
		velocity.y -= GameConfig.GRAVITY * delta

	var input_vec := Vector2.ZERO
	if Input.is_key_pressed(KEY_W):
		input_vec.y += 1.0
	if Input.is_key_pressed(KEY_S):
		input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_D):
		input_vec.x += 1.0
	if Input.is_key_pressed(KEY_A):
		input_vec.x -= 1.0

	var cam_right: Vector3
	if camera_rig != null and camera_rig.has_method("horizontal_right"):
		cam_right = camera_rig.horizontal_right()
	elif camera_ref != null:
		var cr: Vector3 = camera_ref.global_transform.basis.x
		cr.y = 0.0
		cam_right = cr.normalized()
	else:
		cam_right = Vector3(1.0, 0.0, 0.0)

	var move_dir := Vector3.ZERO
	if input_vec.length_squared() > 0.001:
		move_dir = (cam_right * input_vec.x + cam_forward * input_vec.y).normalized()

	velocity.x = move_dir.x * GameConfig.MOVE_SPEED
	velocity.z = move_dir.z * GameConfig.MOVE_SPEED

	if jump_requested:
		jump_requested = false
		if is_on_floor():
			velocity.y = GameConfig.JUMP_VELOCITY
			double_jump_used = false
		elif double_jump_unlocked and not double_jump_used:
			velocity.y = GameConfig.DOUBLE_JUMP_VELOCITY
			double_jump_used = true

	if dodge_requested and dodge_cd_timer <= 0.0 and dodge_timer <= 0.0:
		dodge_requested = false
		dodge_dir = move_dir if move_dir.length_squared() > 0.001 else -cam_forward
		dodge_dir = dodge_dir.normalized()
		dodge_timer = GameConfig.DODGE_DURATION
		dodge_cd_timer = GameConfig.DODGE_COOLDOWN
		invuln_timer = max(invuln_timer, GameConfig.DODGE_INVULN)
		_start_dodge_ghost()
	elif dodge_requested:
		dodge_requested = false

	if attack_requested and attack_cd_timer <= 0.0:
		attack_requested = false
		attack_cd_timer = GameConfig.ATTACK_COOLDOWN
		attack_visual_timer = GameConfig.ATTACK_VISUAL_TIME
		attack_vis_mesh.visible = true
		player_attacked.emit(global_position, attack_used_dir)
	elif attack_requested:
		attack_requested = false

	move_and_slide()
	_clamp_inside_bounds()

func _start_dodge_ghost() -> void:
	if dodge_ghost == null:
		return
	ghost_timer = 0.32
	dodge_ghost.visible = true
	dodge_ghost.global_position = global_position + Vector3(0.0, 0.8, 0.0)
	dodge_ghost.rotation.y = body_mesh.rotation.y
	dodge_ghost_mat.albedo_color.a = 0.45

func _clamp_inside_bounds() -> void:
	global_position.x = clamp(global_position.x, -GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_X)
	global_position.z = clamp(global_position.z, -GameConfig.BOUNDARY_Z, GameConfig.BOUNDARY_Z)
	if global_position.y < -3.0:
		global_position = GameConfig.PLAYER_SPAWN_POS
		velocity = Vector3.ZERO

func take_damage(amount: int, knock_dir: Vector3) -> void:
	if hp <= 0 or invuln_timer > 0.0:
		return
	hp = max(0, hp - amount)
	flash_timer = GameConfig.PLAYER_HIT_FLASH
	hit_stun_timer = GameConfig.PLAYER_HIT_STUN
	invuln_timer = GameConfig.PLAYER_INVULN_ON_HIT
	var kd: Vector3 = knock_dir
	kd.y = 0.0
	kd = kd.normalized()
	velocity.x = kd.x * 4.5
	velocity.z = kd.z * 4.5
	player_hp_changed.emit(hp, max_hp)
	if hp <= 0:
		player_died.emit()
