extends CharacterBody3D

const GameConfig = preload("res://scripts/GameConfig.gd")

signal player_hp_changed(current_hp: int, max_hp: int)
signal player_attacked(origin: Vector3, dir: Vector3)
signal player_died()
signal stamina_insufficient()
signal block_broken()
signal block_success(pips: int)
signal damage_avoided()
signal perfect_dodge()
signal drink_interrupted()

var max_hp: int = GameConfig.PLAYER_MAX_HP
var hp: int = GameConfig.PLAYER_MAX_HP
var hp_floor: int = 0
var controls_locked: bool = false
var speed_mult: float = 1.0
var attack_cd_mult: float = 1.0
var damage_taken_mult: float = 1.0
var bounds_center: Vector3 = Vector3.ZERO
var bounds_half: Vector2 = Vector2(GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_Z)
var respawn_pos: Vector3 = GameConfig.PLAYER_SPAWN_POS
var double_jump_unlocked: bool = false
var double_jump_used: bool = false
var camera_ref: Camera3D = null
var camera_rig: Node3D = null
var combat: RefCounted = null

var face_reverse_active: bool = false
var auto_walk_active: bool = false
var auto_walk_target: Vector3 = Vector3.ZERO
var auto_walk_speed: float = GameConfig.FRENZY_WALK_SPEED
var auto_walk_arrived: bool = false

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
var attack_recovery_timer: float = 0.0
var flash_timer: float = 0.0
var jump_requested: bool = false
var attack_requested: bool = false
var attack_buffer_timer: float = 0.0
var dodge_requested: bool = false

var blocking: bool = false
var block_requested: bool = false
var block_needs_release: bool = false
var block_rearm_cd: float = 0.0
var air_dodge_used: bool = false
var actions_enabled: bool = true
var move_speed_mult: float = 1.0
var perfect_dodge_count: int = 0
var perfect_dodge_armed: bool = false
var last_perfect_dodge: Dictionary = {}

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
var drink_color: Color = Color(0.95, 0.74, 0.32)
var block_color: Color = Color(0.55, 0.85, 0.95)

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

	var guard := MeshInstance3D.new()
	var guard_mesh := BoxMesh.new()
	guard_mesh.size = Vector3(0.72, 0.86, 0.18)
	guard.mesh = guard_mesh
	guard.name = "BlockGuard"
	guard.position = Vector3(0.0, 0.95, -0.5)
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(block_color.r, block_color.g, block_color.b, 0.35)
	guard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	guard_mat.emission_enabled = true
	guard_mat.emission = block_color
	guard_mat.emission_energy_multiplier = 0.8
	guard.material_override = guard_mat
	guard.visible = false
	body_mesh.add_child(guard)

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
	if not actions_enabled or controls_locked:
		if event is InputEventKey:
			return
		if event is InputEventMouseButton:
			var mb0: InputEventMouseButton = event
			if mb0.button_index == MOUSE_BUTTON_RIGHT:
				block_requested = false
				if not mb0.pressed:
					block_needs_release = false
					if combat != null:
						combat.ack_block_input_released()
			return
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
			if not block_requested:
				attack_dir = _camera_forward()
				attack_used_dir = attack_dir
				attack_requested = true
				attack_buffer_timer = 0.65
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if not mb.pressed:
				block_requested = false
				block_needs_release = false
				if combat != null:
					combat.ack_block_input_released()
			elif not block_needs_release and block_rearm_cd <= 0.0 and (combat == null or combat.block_can_start()):
				block_requested = true
			else:
				block_requested = false

func force_release_block() -> void:
	var was_active: bool = blocking or block_requested or (combat != null and combat.blocking)
	blocking = false
	block_requested = false
	if combat != null:
		combat.blocking = false
		if was_active and combat.block_break_timer <= 0.0:
			combat.block_requires_release = true
			if combat.block_last_stop_reason == "":
				combat.block_last_stop_reason = "forced"
	if was_active:
		block_needs_release = true
		block_rearm_cd = maxf(block_rearm_cd, GameConfig.BLOCK_REARM_DELAY)

func _stop_block_for_rearm(reason: String) -> void:
	var was_active: bool = blocking or block_requested or (combat != null and combat.blocking)
	blocking = false
	block_requested = false
	if combat != null:
		combat.blocking = false
		if was_active and combat.block_break_timer <= 0.0 and not combat.block_requires_release:
			combat.block_requires_release = true
			if combat.block_last_stop_reason == "" or reason != "":
				combat.block_last_stop_reason = reason if reason != "" else "decay"
	if was_active or (combat != null and combat.block_requires_release):
		block_needs_release = true
		block_rearm_cd = maxf(block_rearm_cd, GameConfig.BLOCK_REARM_DELAY)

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
	attack_recovery_timer = max(0.0, attack_recovery_timer - delta)
	attack_buffer_timer = maxf(0.0, attack_buffer_timer - delta)
	flash_timer = max(0.0, flash_timer - delta)
	ghost_timer = max(0.0, ghost_timer - delta)

	var cam_forward: Vector3 = _camera_forward()
	facing_dir = cam_forward
	body_mesh.rotation.y = atan2(-facing_dir.x, -facing_dir.z)

	var drinking: bool = combat != null and combat.drink_timer > 0.0
	if flash_timer > 0.0:
		body_mat.albedo_color = hit_color
	elif dodge_timer > 0.0:
		body_mat.albedo_color = dodge_color
	elif drinking:
		body_mat.albedo_color = drink_color
	elif blocking:
		body_mat.albedo_color = block_color.lerp(normal_color, 0.55)
	else:
		body_mat.albedo_color = normal_color

	var body_alpha: float = 0.5 if dodge_timer > 0.0 else 1.0
	body_mat.albedo_color.a = body_alpha
	body_mat.emission_enabled = true
	body_mat.emission = dodge_color if dodge_timer > 0.0 else normal_color
	body_mat.emission_energy_multiplier = 1.1 if dodge_timer > 0.0 else 0.0
	var guard: MeshInstance3D = body_mesh.get_node_or_null("BlockGuard") as MeshInstance3D
	if guard != null:
		guard.visible = blocking and hp > 0

	if dodge_ghost != null:
		dodge_ghost.visible = ghost_timer > 0.0
		if dodge_ghost.visible:
			dodge_ghost_mat.albedo_color.a = 0.45 * clamp(ghost_timer / 0.32, 0.0, 1.0)

	attack_vis_mesh.visible = attack_visual_timer > 0.0
	var vis_dir: Vector3 = attack_used_dir if attack_visual_timer > 0.0 else attack_dir
	if attack_pivot != null:
		attack_pivot.rotation.y = atan2(-vis_dir.x, -vis_dir.z)

	if block_rearm_cd > 0.0:
		block_rearm_cd = maxf(0.0, block_rearm_cd - delta)
	if block_needs_release and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		block_needs_release = false
		if combat != null:
			combat.ack_block_input_released()
	if combat != null and (combat.block_break_timer > 0.0 or combat.block_requires_release or (blocking and combat.block_effect_mult() <= 0.0001)):
		var stop_reason: String = "break" if combat.block_break_timer > 0.0 else ("decay" if combat.block_effect_mult() <= 0.0001 else combat.block_last_stop_reason)
		_stop_block_for_rearm(stop_reason)

	if auto_walk_active and hp > 0:
		blocking = false
		block_requested = false
		if combat != null:
			combat.blocking = false
		jump_requested = false
		attack_requested = false
		dodge_requested = false
		var to_target: Vector3 = auto_walk_target - global_position
		to_target.y = 0.0
		var dist: float = to_target.length()
		if dist <= 0.06:
			auto_walk_arrived = true
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			auto_walk_arrived = false
			var dir: Vector3 = to_target / dist
			velocity.x = dir.x * auto_walk_speed
			velocity.z = dir.z * auto_walk_speed
		if not is_on_floor():
			velocity.y -= GameConfig.GRAVITY * delta
		else:
			velocity.y = -0.5
		move_and_slide()
		_clamp_inside_bounds()
		return

	if controls_locked or hp <= 0:
		_stop_block_for_rearm("")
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

	if combat != null and combat.block_break_timer > 0.0:
		_stop_block_for_rearm("break")
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= GameConfig.GRAVITY * delta
		else:
			velocity.y = -0.5
		jump_requested = false
		dodge_requested = false
		if attack_buffer_timer <= 0.0:
			attack_requested = false
		move_and_slide()
		_clamp_inside_bounds()
		return

	if not actions_enabled:
		jump_requested = false
		attack_requested = false
		dodge_requested = false
		_stop_block_for_rearm("")

	if hit_stun_timer > 0.0:
		blocking = false
		if combat != null:
			combat.blocking = false
		dodge_requested = false
		if attack_buffer_timer <= 0.0:
			attack_requested = false
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 30.0 * delta)
		if not is_on_floor():
			velocity.y -= GameConfig.GRAVITY * delta
		move_and_slide()
		_clamp_inside_bounds()
		return

	if drinking:
		blocking = false
		if combat != null:
			combat.blocking = false
		velocity.x = 0.0
		velocity.z = 0.0
		jump_requested = false
		attack_requested = false
		dodge_requested = false
		if not is_on_floor():
			velocity.y -= GameConfig.GRAVITY * delta
		else:
			velocity.y = -0.5
		move_and_slide()
		_clamp_inside_bounds()
		return

	if dodge_timer > 0.0:
		attack_requested = false
		blocking = false
		if combat != null:
			combat.blocking = false
		dodge_timer -= delta
		velocity.x = dodge_dir.x * GameConfig.DODGE_SPEED
		velocity.z = dodge_dir.z * GameConfig.DODGE_SPEED
		move_and_slide()
		_clamp_inside_bounds()
		return

	if is_on_floor():
		velocity.y = -0.5
		double_jump_used = false
		air_dodge_used = false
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
	if face_reverse_active:
		input_vec.x = -input_vec.x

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

	var block_allowed: bool = block_requested and not block_needs_release and block_rearm_cd <= 0.0 and (combat == null or combat.block_can_start())
	blocking = block_allowed and is_on_floor() and attack_recovery_timer <= 0.0
	if combat != null:
		combat.blocking = blocking
		if blocking:
			combat.block_exhausted = false
	if blocking:
		attack_requested = false
		dodge_requested = false

	var tipsy_speed: float = combat.tipsy_speed_mult() if combat != null else 1.0
	var block_mult: float = GameConfig.BLOCK_MOVE_MULT if blocking else 1.0
	var move_mult: float = GameConfig.ATTACK_RECOVERY_MOVE_MULT if attack_recovery_timer > 0.0 else 1.0
	velocity.x = move_dir.x * GameConfig.MOVE_SPEED * move_mult * speed_mult * tipsy_speed * block_mult * move_speed_mult
	velocity.z = move_dir.z * GameConfig.MOVE_SPEED * move_mult * speed_mult * tipsy_speed * block_mult * move_speed_mult

	if jump_requested:
		jump_requested = false
		if is_on_floor():
			if _spend_stamina(GameConfig.STAMINA_COST_JUMP):
				velocity.y = GameConfig.JUMP_VELOCITY
				double_jump_used = false
		elif double_jump_unlocked and not double_jump_used:
			if _spend_stamina(GameConfig.STAMINA_COST_DOUBLE_JUMP):
				velocity.y = GameConfig.DOUBLE_JUMP_VELOCITY
				double_jump_used = true

	if dodge_requested and not blocking:
		var air: bool = not is_on_floor()
		var cost: float = GameConfig.STAMINA_COST_AIR_DODGE if air else GameConfig.STAMINA_COST_GROUND_DODGE
		var allowed: bool = true
		if air and air_dodge_used:
			allowed = false
		if not air and dodge_cd_timer > 0.0:
			allowed = false
		if allowed and _spend_stamina(cost):
			dodge_requested = false
			attack_recovery_timer = 0.0
			attack_visual_timer = 0.0
			dodge_dir = move_dir if move_dir.length_squared() > 0.001 else -cam_forward
			dodge_dir = dodge_dir.normalized()
			dodge_timer = GameConfig.DODGE_DURATION
			dodge_cd_timer = GameConfig.DODGE_COOLDOWN
			invuln_timer = max(invuln_timer, GameConfig.DODGE_INVULN)
			perfect_dodge_armed = true
			if air:
				air_dodge_used = true
			_start_dodge_ghost()
		else:
			dodge_requested = false
	else:
		dodge_requested = false

	if attack_requested and not blocking and attack_cd_timer <= 0.0 and attack_recovery_timer <= 0.0:
		attack_requested = false
		attack_buffer_timer = 0.0
		attack_cd_timer = GameConfig.ATTACK_COOLDOWN * attack_cd_mult
		attack_visual_timer = GameConfig.ATTACK_VISUAL_TIME
		attack_recovery_timer = GameConfig.ATTACK_VISUAL_TIME + GameConfig.ATTACK_RECOVERY_TIME
		attack_vis_mesh.visible = true
		player_attacked.emit(global_position, attack_used_dir)
	elif attack_requested and attack_buffer_timer <= 0.0:
		attack_requested = false

	move_and_slide()
	_clamp_inside_bounds()

func _spend_stamina(cost: float) -> bool:
	if combat == null:
		return true
	if not combat.spend_stamina(cost):
		stamina_insufficient.emit()
		return false
	return true

func _start_dodge_ghost() -> void:
	if dodge_ghost == null:
		return
	ghost_timer = 0.32
	dodge_ghost.visible = true
	dodge_ghost.global_position = global_position + Vector3(0.0, 0.8, 0.0)
	dodge_ghost.rotation.y = body_mesh.rotation.y
	dodge_ghost_mat.albedo_color.a = 0.45

func _clamp_inside_bounds() -> void:
	global_position.x = clamp(global_position.x, bounds_center.x - bounds_half.x, bounds_center.x + bounds_half.x)
	global_position.z = clamp(global_position.z, bounds_center.z - bounds_half.y, bounds_center.z + bounds_half.y)
	if global_position.y < GameConfig.SAFE_FALL_Y:
		global_position = respawn_pos
		velocity = Vector3.ZERO

func _is_front(knock_dir: Vector3) -> bool:
	if knock_dir.length_squared() < 0.0001:
		return true
	var to_attacker: Vector3 = -knock_dir.normalized()
	return facing_dir.dot(to_attacker) >= GameConfig.BLOCK_FRONT_DOT

func take_damage(amount: int, knock_dir: Vector3, bypass_invuln: bool = false, source: String = "", blockable: bool = true) -> void:
	if hp <= 0:
		return
	if invuln_timer > 0.0 and not bypass_invuln:
		if perfect_dodge_armed and dodge_timer > 0.0:
			perfect_dodge_armed = false
			perfect_dodge_count += 1
			last_perfect_dodge = {
				"source": source,
				"remaining_invuln": snappedf(invuln_timer, 0.001),
				"window": GameConfig.PERFECT_DODGE_WINDOW,
				"count": perfect_dodge_count,
			}
			perfect_dodge.emit()
			if combat != null:
				combat.register_perfect_dodge(source, invuln_timer)
		return
	if amount <= 0:
		return
	var can_block: bool = blockable and not GameConfig.UNBLOCKABLE_SOURCES.has(source)
	var dodged: bool = false
	if combat != null and can_block and not bypass_invuln and combat.roll_dodge():
		dodged = true
		invuln_timer = maxf(invuln_timer, 0.12)
		damage_avoided.emit()
		combat.record_damage_event(source, amount, 0, false, false, true)
		return
	var parried: bool = combat != null and combat.parry_timer > 0.0 and can_block
	var block_effect: float = combat.block_effect_mult() if combat != null else 1.0
	var was_blocking: bool = blocking and can_block and block_effect > 0.0 and _is_front(knock_dir)
	if combat != null and GameConfig.DRINK_INTERRUPT_ON_HIT and combat.drink_timer > 0.0:
		combat.interrupt_drink()
		drink_interrupted.emit()
	var mult: float = clampf(damage_taken_mult, GameConfig.DEFENSE_DAMAGE_TAKEN_MIN, 1.0)
	if parried:
		mult *= GameConfig.PARRY_DAMAGE_TAKEN_MULT
	if was_blocking:
		mult *= 1.0 - GameConfig.BLOCK_DAMAGE_REDUCTION * block_effect
	var final_amount: int = maxi(1, int(round(float(amount) * mult)))
	hp = max(hp_floor, hp - final_amount)
	flash_timer = GameConfig.PLAYER_HIT_FLASH

	if was_blocking:
		hit_stun_timer = 0.0
		invuln_timer = maxf(invuln_timer, 0.12)
		if combat != null:
			var result: Dictionary = combat.on_block_success()
			combat.register_block_success(final_amount, block_effect)
			block_success.emit(int(result.get("pip", 0)))
			if bool(result.get("break", false)):
				blocking = false
				block_requested = false
				block_needs_release = true
				block_rearm_cd = GameConfig.BLOCK_REARM_DELAY
				if combat != null:
					combat.blocking = false
				block_broken.emit()
	elif parried:
		hit_stun_timer = 0.0
		invuln_timer = maxf(invuln_timer, 0.15)
	else:
		hit_stun_timer = GameConfig.PLAYER_HIT_STUN
		invuln_timer = GameConfig.PLAYER_INVULN_ON_HIT
		var kd: Vector3 = knock_dir
		kd.y = 0.0
		if kd.length_squared() > 0.0001:
			kd = kd.normalized()
			velocity.x = kd.x * 4.5
			velocity.z = kd.z * 4.5
	if combat != null:
		combat.record_damage_event(source, amount, final_amount, was_blocking, parried, dodged)
	player_hp_changed.emit(hp, max_hp)
	if hp <= 0:
		player_died.emit()
