extends Node3D


const GameConfig = preload("res://scripts/GameConfig.gd")
const Chapter1Config = preload("res://scripts/Chapter1Config.gd")

signal hit_player(damage: int, knock_dir: Vector3, kind: String, effect: String, bypass: bool)
signal died(enemy: Node)
signal summoned(origin: Vector3, kind: String)
signal awakened(enemy: Node)
signal hp_changed(enemy: Node, hp: int, max_hp: int, ratio: float)

var enemy_id: String = ""
var kind: String = "field_dummy"
var display_name: String = "小怪"
var params: Dictionary = {}

var hp: int = 10
var max_hp: int = 10
var damage: int = 0
var attack_range: float = 1.5
var move_speed: float = 1.6
var aggro_radius: float = 7.0
var leash_radius: float = 0.0
var auto_aggro_enabled: bool = true
var is_elite: bool = false

var active: bool = false
var activated: bool = false
var dead: bool = false
var combat_enabled: bool = true
var target: Node3D = null
var spawn_pos: Vector3 = Vector3.ZERO
var bounds_center: Vector3 = Vector3.ZERO
var bounds_half: Vector2 = Vector2(GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_Z)

var state: String = "DORMANT"
var state_timer: float = 0.0
var windup_total: float = 0.0
var windup_progress: float = 0.0
var cooldown_timer: float = 0.0
var flash_timer: float = 0.0
var summon_timer: float = 0.0
var summon_count: int = 0
var stun_timer: float = 0.0
var slam_ticks_left: int = 0
var slam_timer: float = 0.0
var revealed: bool = false
var dash_dir: Vector3 = Vector3.ZERO
var dash_hit: bool = false
var hit_taken_count: int = 0
var last_damage_taken: int = 0

var _body_mat: StandardMaterial3D = null
var _head_mat: StandardMaterial3D = null
var _body: MeshInstance3D = null
var _head: MeshInstance3D = null
var _arm: MeshInstance3D = null
var _telegraph: MeshInstance3D = null
var _telegraph_mat: StandardMaterial3D = null
var _label: Label3D = null
var _base_color: Color = Color(0.6, 0.5, 0.4)
var _head_color: Color = Color(0.8, 0.7, 0.5)

func setup(id: String, kind_: String, pos: Vector3, player_ref: Node3D) -> void:
	enemy_id = id
	kind = kind_
	target = player_ref
	params = Chapter1Config.KIND_PARAMS.get(kind, {})
	display_name = str(params.get("name", kind))
	max_hp = int(params.get("hp", 30))
	hp = max_hp
	damage = int(params.get("damage", 0))
	attack_range = float(params.get("range", 1.5))
	move_speed = float(params.get("speed", 1.6))
	aggro_radius = float(params.get("aggro", 7.0))
	leash_radius = float(params.get("leash", maxf(aggro_radius * 2.2, 8.0)))
	is_elite = bool(params.get("elite", false))
	_base_color = params.get("color", Color(0.6, 0.5, 0.4))
	_head_color = params.get("head", Color(0.8, 0.7, 0.5))
	spawn_pos = pos
	position = pos
	_build_visual()
	_build_telegraph()
	_build_label()
	state = "DORMANT"

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.0
	return m

func _build_visual() -> void:
	var radius: float = float(params.get("radius", 0.42))
	var height: float = float(params.get("height", 1.5))
	var body_size := Vector3(radius * 2.0, height, radius * 1.7)
	if kind == "straw_king":
		body_size = Vector3(1.1, 1.5, 0.9)
	elif kind == "groom":
		body_size = Vector3(0.9, 1.6, 0.7)
	elif kind == "lotus_ghost":
		body_size = Vector3(0.62, 0.55, 0.62)
	elif kind == "mourner":
		body_size = Vector3(0.8, 1.75, 0.55)

	_body = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = body_size
	_body.mesh = bm
	_body.position = Vector3(0.0, body_size.y * 0.5, 0.0)
	if kind == "skin_thief":
		_base_color = params.get("color", Color(0.62, 0.56, 0.44))
	_body_mat = _mat(_disguise_color() if kind == "skin_thief" else _base_color)
	_body.material_override = _body_mat
	add_child(_body)

	_head = MeshInstance3D.new()
	var hm := BoxMesh.new()
	var head_size: float = maxf(0.26, radius * 0.9)
	hm.size = Vector3(head_size, head_size, head_size)
	_head.mesh = hm
	_head.position = Vector3(0.0, body_size.y + head_size * 0.62, -0.04)
	_head_mat = _mat(_head_color)
	_head.material_override = _head_mat
	add_child(_head)

	if kind == "field_dummy":
		_arm = MeshInstance3D.new()
		var hoe := BoxMesh.new()
		hoe.size = Vector3(0.10, 1.35, 0.10)
		_arm.mesh = hoe
		_arm.position = Vector3(0.44, 0.95, -0.22)
		_arm.material_override = _mat(Color(0.44, 0.32, 0.20))
		var blade := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.34, 0.12, 0.08)
		blade.mesh = bm2
		blade.position = Vector3(0.0, 0.66, -0.08)
		blade.material_override = _mat(Color(0.62, 0.62, 0.60))
		_arm.add_child(blade)
		add_child(_arm)
	elif kind == "lotus_ghost":
		_arm = MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.22, 0.22, 1.6)
		_arm.mesh = am
		_arm.position = Vector3(0.0, 0.35, -0.95)
		_arm.material_override = _mat(Color(0.72, 0.66, 0.48))
		_arm.visible = false
		add_child(_arm)
	elif kind == "straw_king":
		_arm = MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.24, 0.24, 1.5)
		_arm.mesh = sm
		_arm.position = Vector3(0.42, 1.1, -0.7)
		_arm.material_override = _mat(Color(0.74, 0.62, 0.32))
		add_child(_arm)

func _disguise_color() -> Color:
	return params.get("disguise_color", Color(0.60, 0.62, 0.58))

func _build_telegraph() -> void:
	_telegraph = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	var r: float = maxf(attack_range, 1.2)
	disc.top_radius = r
	disc.bottom_radius = r
	disc.height = 0.02
	disc.radial_segments = 28
	_telegraph.mesh = disc
	_telegraph_mat = StandardMaterial3D.new()
	var c: Color = GameConfig.TELEGRAPH_COLOR
	_telegraph_mat.albedo_color = Color(c.r, c.g, c.b, 0.0)
	_telegraph_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_telegraph_mat.emission_enabled = true
	_telegraph_mat.emission = c
	_telegraph_mat.emission_energy_multiplier = 0.6
	_telegraph.material_override = _telegraph_mat
	_telegraph.position = Vector3(0.0, 0.03, 0.0)
	_telegraph.visible = false
	add_child(_telegraph)

func _build_label() -> void:
	_label = Label3D.new()
	_label.name = "HpLabel"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 40
	_label.pixel_size = 0.006
	_label.outline_size = 9
	_label.outline_modulate = Color(0.05, 0.04, 0.03, 0.9)
	_label.modulate = Color(1.0, 0.86, 0.72)
	_label.position = Vector3(0.0, float(params.get("height", 1.5)) + 0.55, 0.0)
	_label.text = ""
	_label.visible = false
	add_child(_label)
	_update_label()

func activate(player_ref: Node3D = null) -> bool:
	if dead or activated:
		return false
	if player_ref != null:
		target = player_ref
	activated = true
	active = true
	cooldown_timer = 0.0
	if kind == "skin_thief":
		state = "DISGUISE"
	elif kind == "mourner":
		state = "CRY"
		summon_timer = float(params.get("summon_interval", 8.0))
	else:
		state = "CHASE"
	awakened.emit(self)
	return true

func set_combat_enabled(value: bool) -> void:
	combat_enabled = value

func set_bounds(center: Vector3, half: Vector2) -> void:
	bounds_center = center
	bounds_half = half

func reset_enemy() -> void:
	dead = false
	activated = false
	active = false
	state = "DORMANT"
	hp = max_hp
	state_timer = 0.0
	cooldown_timer = 0.0
	flash_timer = 0.0
	summon_timer = 0.0
	summon_count = 0
	stun_timer = 0.0
	slam_ticks_left = 0
	revealed = false
	hit_taken_count = 0
	last_damage_taken = 0
	auto_aggro_enabled = true
	global_position = spawn_pos
	rotation = Vector3.ZERO
	if _telegraph != null:
		_telegraph.visible = false
	if _arm != null and kind == "lotus_ghost":
		_arm.visible = false
	if _body_mat != null:
		_body_mat.albedo_color = _base_color
		_body_mat.emission_energy_multiplier = 0.0
	if _head_mat != null:
		_head_mat.albedo_color = _head_color
	if _body != null:
		_body.rotation = Vector3.ZERO
	if _label != null:
		_label.visible = false

func despawn() -> void:
	active = false
	dead = true
	queue_free()

func get_hp_ratio() -> float:
	return clampf(float(hp) / float(maxi(max_hp, 1)), 0.0, 1.0)

func _player_alive() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	return int(target.get("hp")) > 0

func _player_dist() -> float:
	if target == null or not is_instance_valid(target):
		return 999.0
	return _dist_xz(global_position, target.global_position)

func _dist_xz(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return sqrt(dx * dx + dz * dz)

func _face_target() -> void:
	if target == null or not is_instance_valid(target):
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	if to.length_squared() > 0.001:
		rotation.y = atan2(-to.x, -to.z)

func _move_toward(dir: Vector3, speed: float, delta: float) -> void:
	global_position += dir * speed * delta
	global_position.x = clampf(global_position.x, bounds_center.x - bounds_half.x, bounds_center.x + bounds_half.x)
	global_position.z = clampf(global_position.z, bounds_center.z - bounds_half.y, bounds_center.z + bounds_half.y)
	global_position.y = 0.0

func _telegraph_on(strength: float, color: Color = GameConfig.TELEGRAPH_COLOR) -> void:
	if _telegraph == null:
		return
	_telegraph.visible = true
	if _telegraph_mat != null:
		_telegraph_mat.emission = color
		_telegraph_mat.albedo_color = Color(color.r, color.g, color.b, clampf(0.10 + 0.30 * strength, 0.0, 0.42))
		_telegraph_mat.emission_energy_multiplier = 0.4 + 0.9 * strength

func _telegraph_off() -> void:
	if _telegraph != null:
		_telegraph.visible = false

func _can_auto_activate() -> bool:
	if not auto_aggro_enabled or bool(params.get("manual_only", false)):
		return false
	if has_meta("summon"):
		return true
	var parent: Node = get_parent()
	if parent != null and parent.has_method("can_enemy_auto_activate"):
		return bool(parent.call("can_enemy_auto_activate", self))
	return true

func _within_leash() -> bool:
	if leash_radius <= 0.0 or has_meta("summon"):
		return true
	if _dist_xz(global_position, spawn_pos) > leash_radius:
		return false
	if target != null and is_instance_valid(target) and _dist_xz(target.global_position, spawn_pos) > leash_radius:
		return false
	return true

func _physics_process(delta: float) -> void:
	if dead:
		return
	flash_timer = maxf(0.0, flash_timer - delta)
	stun_timer = maxf(0.0, stun_timer - delta)
	_update_visual()
	_update_label()
	if not activated:
		if combat_enabled and _player_alive() and _player_dist() <= aggro_radius and _can_auto_activate():
			activate()
		return
	if not active:
		return
	if not combat_enabled:
		return
	if not _within_leash():
		reset_enemy()
		return
	if stun_timer > 0.0:
		_telegraph_off()
		return
	if not _player_alive():
		_telegraph_off()
		state = "CHASE" if kind != "mourner" else "CRY"
		return
	_tick_ai(delta)

func _tick_ai(delta: float) -> void:
	cooldown_timer = maxf(0.0, cooldown_timer - delta)
	match kind:
		"mourner":
			_tick_mourner(delta)
		"straw_king":
			_tick_straw(delta)
		"groom":
			_tick_groom(delta)
		"lotus_ghost":
			_tick_lotus(delta)
		"skin_thief":
			_tick_skin(delta)
		_:
			_tick_field_dummy(delta)

func _tick_field_dummy(delta: float) -> void:
	var fake_windup: float = float(params.get("fake_windup", 0.45))
	var windup: float = float(params.get("windup", 0.95))
	match state:
		"FAKE":
			state_timer -= delta
			_face_target()
			windup_progress = 1.0 - clampf(state_timer / maxf(fake_windup, 0.001), 0.0, 1.0)
			_telegraph_on(windup_progress * 0.45, Color(0.86, 0.78, 0.42))
			if _body != null:
				_body.rotation.x = -0.35 * windup_progress
			if _arm != null:
				_arm.rotation.x = -0.55 * windup_progress
			if state_timer <= 0.0:
				if _body != null:
					_body.rotation.x = 0.0
				if _arm != null:
					_arm.rotation.x = 0.0
				_telegraph_off()
				state = "FAKE_PAUSE"
				state_timer = 0.16
		"FAKE_PAUSE":
			state_timer -= delta
			if state_timer <= 0.0:
				state = "WINDUP"
				windup_total = windup
				state_timer = windup_total
				windup_progress = 0.0
				_telegraph_on(0.15)
		"WINDUP":
			state_timer -= delta
			_face_target()
			windup_progress = 1.0 - clampf(state_timer / maxf(windup_total, 0.001), 0.0, 1.0)
			_telegraph_on(windup_progress)
			if _body != null:
				_body.rotation.x = -0.5 * windup_progress
			if _arm != null:
				_arm.rotation.x = -1.25 * windup_progress
			if state_timer <= 0.0:
				if _body != null:
					_body.rotation.x = 0.0
				if _arm != null:
					_arm.rotation.x = 0.0
				_resolve_hit(attack_range, damage, "", false)
				_telegraph_off()
				state = "RECOVER"
				state_timer = float(params.get("recover", 0.55))
		"RECOVER":
			state_timer -= delta
			if state_timer <= 0.0:
				cooldown_timer = float(params.get("cooldown", 2.4))
				state = "CHASE"
		_:
			var to: Vector3 = target.global_position - global_position
			to.y = 0.0
			var dist: float = to.length()
			var dir: Vector3 = to.normalized() if dist > 0.001 else Vector3(0.0, 0.0, -1.0)
			if dist > attack_range * 0.9:
				_move_toward(dir, move_speed, delta)
				_face_target()
			else:
				_face_target()
				if cooldown_timer <= 0.0:
					state = "FAKE" if bool(params.get("fake_swing", false)) else "WINDUP"
					if state == "FAKE":
						state_timer = fake_windup
					else:
						windup_total = windup
						state_timer = windup_total
					windup_progress = 0.0

func _tick_lotus(delta: float) -> void:
	var windup: float = float(params.get("windup", 0.8))
	match state:
		"WINDUP":
			state_timer -= delta
			_face_target()
			windup_progress = 1.0 - clampf(state_timer / maxf(windup_total, 0.001), 0.0, 1.0)
			_telegraph_on(windup_progress, Color(0.52, 0.74, 0.52))
			if _arm != null:
				_arm.visible = true
				_arm.scale = Vector3(1.0, 1.0, 0.35 + 1.0 * windup_progress)
			if state_timer <= 0.0:
				if _arm != null:
					_arm.visible = false
					_arm.scale = Vector3.ONE
				_resolve_hit(attack_range, damage, "poison", false)
				_telegraph_off()
				state = "RECOVER"
				state_timer = float(params.get("recover", 0.7))
		"RECOVER":
			state_timer -= delta
			if state_timer <= 0.0:
				cooldown_timer = float(params.get("cooldown", 2.0))
				state = "IDLE"
		_:
			if _player_dist() <= attack_range and cooldown_timer <= 0.0:
				_face_target()
				windup_total = windup
				state_timer = windup_total
				windup_progress = 0.0
				state = "WINDUP"
			else:
				state = "IDLE"

func _tick_skin(delta: float) -> void:
	var reveal_dist: float = float(params.get("reveal_dist", 2.2))
	var disguise_speed: float = float(params.get("disguise_speed", 1.0))
	var windup: float = float(params.get("windup", 0.5))
	match state:
		"DISGUISE":
			var to_d: Vector3 = target.global_position - global_position
			to_d.y = 0.0
			var dd: float = to_d.length()
			if dd > 0.001:
				_move_toward(to_d.normalized(), disguise_speed, delta)
				_face_target()
			if dd <= reveal_dist:
				_reveal()
		"REVEAL":
			state_timer -= delta
			_face_target()
			if state_timer <= 0.0:
				state = "CHASE"
		"WINDUP":
			state_timer -= delta
			_face_target()
			windup_progress = 1.0 - clampf(state_timer / maxf(windup_total, 0.001), 0.0, 1.0)
			_telegraph_on(windup_progress)
			if state_timer <= 0.0:
				_resolve_hit(attack_range, damage, "", false)
				_telegraph_off()
				state = "RECOVER"
				state_timer = float(params.get("recover", 0.45))
		"RECOVER":
			state_timer -= delta
			if state_timer <= 0.0:
				cooldown_timer = float(params.get("cooldown", 1.6))
				state = "CHASE"
		_:
			var to: Vector3 = target.global_position - global_position
			to.y = 0.0
			var dist: float = to.length()
			var dir: Vector3 = to.normalized() if dist > 0.001 else Vector3(0.0, 0.0, -1.0)
			if dist > attack_range * 0.9:
				_move_toward(dir, move_speed, delta)
				_face_target()
			else:
				_face_target()
				if cooldown_timer <= 0.0:
					windup_total = windup
					state_timer = windup_total
					windup_progress = 0.0
					state = "WINDUP"

func _reveal() -> void:
	if revealed:
		return
	revealed = true
	state = "REVEAL"
	state_timer = float(params.get("reveal_time", 0.5))
	_base_color = params.get("reveal_color", Color(0.66, 0.28, 0.30))
	if _body_mat != null:
		_body_mat.albedo_color = _base_color

func _tick_mourner(delta: float) -> void:
	state = "CRY"
	if _player_dist() > aggro_radius:
		return
	summon_timer -= delta
	if summon_timer <= 0.0:
		summon_timer = float(params.get("summon_interval", 8.0))
		summon_count += 1
		summoned.emit(global_position, str(params.get("summon_kind", "field_dummy")))
	if _body != null:
		_body.rotation.z = 0.06 * sin(float(Time.get_ticks_msec()) * 0.006)

func _tick_straw(delta: float) -> void:
	var windup: float = float(params.get("windup", 1.1))
	match state:
		"GRAB_WINDUP":
			state_timer -= delta
			_face_target()
			windup_progress = 1.0 - clampf(state_timer / maxf(windup_total, 0.001), 0.0, 1.0)
			_telegraph_on(windup_progress, Color(0.92, 0.44, 0.16))
			if _arm != null:
				_arm.rotation.x = -0.8 * windup_progress
			if state_timer <= 0.0:
				if _arm != null:
					_arm.rotation.x = 0.0
				_telegraph_off()
				if _player_dist() <= attack_range + 0.35:
					slam_ticks_left = int(params.get("slam_ticks", 2))
					slam_timer = float(params.get("slam_interval", 0.5))
					_resolve_hit(attack_range + 0.35, damage, "", true)
					state = "SLAM"
				else:
					state = "RECOVER"
					state_timer = float(params.get("recover", 1.1)) * 0.7
		"SLAM":
			slam_timer -= delta
			if slam_timer <= 0.0 and slam_ticks_left > 0:
				slam_timer = float(params.get("slam_interval", 0.5))
				slam_ticks_left -= 1
				_resolve_hit(attack_range + 0.6, int(params.get("slam_damage", 8)), "", true)
			if slam_ticks_left <= 0 and slam_timer <= 0.0:
				state = "RECOVER"
				state_timer = float(params.get("recover", 1.1))
		"RECOVER":
			state_timer -= delta
			if state_timer <= 0.0:
				cooldown_timer = float(params.get("cooldown", 3.0))
				state = "CHASE"
		_:
			var to: Vector3 = target.global_position - global_position
			to.y = 0.0
			var dist: float = to.length()
			var dir: Vector3 = to.normalized() if dist > 0.001 else Vector3(0.0, 0.0, -1.0)
			if dist > attack_range * 0.85:
				_move_toward(dir, move_speed, delta)
				_face_target()
			else:
				_face_target()
				if cooldown_timer <= 0.0:
					windup_total = windup
					state_timer = windup_total
					windup_progress = 0.0
					state = "GRAB_WINDUP"

func _tick_groom(delta: float) -> void:
	var windup: float = float(params.get("windup", 1.1))
	var dash_time: float = float(params.get("dash_time", 0.25))
	var dash_speed: float = float(params.get("dash_speed", 12.0))
	match state:
		"DASH_WINDUP":
			state_timer -= delta
			_face_target()
			windup_progress = 1.0 - clampf(state_timer / maxf(windup_total, 0.001), 0.0, 1.0)
			_telegraph_on(windup_progress, Color(0.88, 0.36, 0.42))
			if _body != null:
				_body.position.z = 0.12 * windup_progress
			if state_timer <= 0.0:
				var to: Vector3 = target.global_position - global_position
				to.y = 0.0
				dash_dir = to.normalized() if to.length_squared() > 0.001 else Vector3(0.0, 0.0, -1.0)
				if _body != null:
					_body.position.z = 0.0
				_telegraph_off()
				dash_hit = false
				state = "DASH"
				state_timer = dash_time
		"DASH":
			state_timer -= delta
			_move_toward(dash_dir, dash_speed, delta)
			if not dash_hit and _player_dist() <= 1.5:
				dash_hit = true
				_resolve_hit(1.5, damage, "", false)
			if state_timer <= 0.0:
				state = "RECOVER"
				state_timer = float(params.get("recover", 0.9))
		"RECOVER":
			state_timer -= delta
			if state_timer <= 0.0:
				cooldown_timer = float(params.get("cooldown", 2.6))
				state = "CHASE"
		_:
			var to2: Vector3 = target.global_position - global_position
			to2.y = 0.0
			var dist: float = to2.length()
			var dir2: Vector3 = to2.normalized() if dist > 0.001 else Vector3(0.0, 0.0, -1.0)
			if dist > float(params.get("dash_range", 5.2)):
				_move_toward(dir2, move_speed, delta)
				_face_target()
			elif cooldown_timer <= 0.0:
				_face_target()
				windup_total = windup
				state_timer = windup_total
				windup_progress = 0.0
				state = "DASH_WINDUP"
			else:
				_face_target()

func _resolve_hit(range_: float, dmg: int, effect: String, bypass: bool) -> void:
	if not _player_alive() or dmg <= 0:
		return
	var rel_y: float = target.global_position.y - global_position.y
	var tag: String = "slam" if kind == "straw_king" else ("low_sweep" if kind == "lotus_ghost" else "ground_melee")
	var band: Vector2 = GameConfig.HEIGHT_BANDS.get(tag, Vector2(0.0, 0.52))
	if rel_y < band.x - 0.0001 or rel_y > band.y + 0.0001:
		return
	if _player_dist() > range_:
		return
	var dir: Vector3 = target.global_position - global_position
	dir.y = 0.0
	if dir.length_squared() <= 0.0001:
		dir = -global_transform.basis.z
	dir = dir.normalized()
	hit_player.emit(dmg, dir, kind, effect, bypass)

func take_damage(amount: int, knock_dir: Vector3 = Vector3.ZERO) -> int:
	if dead or not active or amount <= 0:
		last_damage_taken = 0
		return 0
	var actual: int = mini(amount, hp)
	hp = maxi(0, hp - amount)
	last_damage_taken = actual
	flash_timer = 0.14
	hit_taken_count += 1
	if kind == "skin_thief" and not revealed:
		_reveal()
	if kind == "mourner":
		summon_timer += float(params.get("interrupt_delay", 2.0))
	if knock_dir.length_squared() > 0.0001:
		var kd: Vector3 = knock_dir
		kd.y = 0.0
		global_position += kd.normalized() * 0.22
	_update_label()
	hp_changed.emit(self, hp, max_hp, get_hp_ratio())
	if hp <= 0:
		_die()
	return actual

func apply_stun(seconds: float) -> void:
	if dead or not active or seconds <= 0.0:
		return
	stun_timer = maxf(stun_timer, seconds)
	_telegraph_off()

func is_stunned() -> bool:
	return stun_timer > 0.0

func _die() -> void:
	dead = true
	active = false
	state = "DEAD"
	_telegraph_off()
	if _label != null:
		_label.visible = false
	if _arm != null and kind == "lotus_ghost":
		_arm.visible = false
	if _body != null:
		_body.rotation_degrees = Vector3(84.0, _body.rotation_degrees.y, 0.0)
	if _body_mat != null:
		_body_mat.albedo_color = Color(0.22, 0.22, 0.22)
		_body_mat.emission_energy_multiplier = 0.0
	if _head_mat != null:
		_head_mat.albedo_color = Color(0.30, 0.28, 0.26)
	died.emit(self)

func _update_visual() -> void:
	if _body_mat == null:
		return
	if flash_timer > 0.0:
		_body_mat.albedo_color = Color(1.0, 1.0, 1.0)
		_body_mat.emission = Color(1.0, 1.0, 1.0)
		_body_mat.emission_energy_multiplier = 1.1
		return
	if dead:
		return
	var c: Color = _base_color
	if kind == "skin_thief" and not revealed:
		c = _disguise_color()
	_body_mat.albedo_color = c
	_body_mat.emission = c
	_body_mat.emission_energy_multiplier = 0.0
	if state == "GRAB_WINDUP" or state == "DASH_WINDUP" or state == "WINDUP":
		var hot: Color = GameConfig.TELEGRAPH_COLOR if kind != "groom" else Color(0.88, 0.36, 0.42)
		_body_mat.albedo_color = c.lerp(hot, 0.25 + 0.5 * windup_progress)
		_body_mat.emission = hot
		_body_mat.emission_energy_multiplier = 0.2 + 0.9 * windup_progress

func _update_label() -> void:
	if _label == null:
		return
	var show: bool = not dead and (activated or is_elite or kind == "groom")
	_label.visible = show
	if not show:
		return
	if not activated and is_elite:
		_label.text = "%s · 休眠（按 F 挑战）" % display_name
		_label.modulate = Color(0.82, 0.84, 0.88)
		return
	var ratio: float = get_hp_ratio()
	var tier_text: String = "完好"
	var col: Color = Color(1.0, 0.90, 0.74)
	if ratio <= GameConfig.ENEMY_HP_TIER_MID:
		tier_text = "将碎"
		col = Color(1.0, 0.62, 0.52)
	elif ratio <= GameConfig.ENEMY_HP_TIER_FULL:
		tier_text = "受伤"
		col = Color(1.0, 0.76, 0.54)
	if GameConfig.ENEMY_HP_LABEL_DEBUG_NUMBERS:
		_label.text = "%s %d/%d" % [display_name, hp, max_hp]
	else:
		_label.text = "%s · %s" % [display_name, tier_text]
	_label.modulate = col

func hp_tier() -> String:
	var ratio: float = get_hp_ratio()
	if ratio <= GameConfig.ENEMY_HP_TIER_MID:
		return "将碎"
	if ratio <= GameConfig.ENEMY_HP_TIER_FULL:
		return "受伤"
	return "完好"

func get_hooks() -> Dictionary:
	return {
		"id": enemy_id,
		"kind": kind,
		"name": display_name,
		"state": state,
		"active": active,
		"activated": activated,
		"dead": dead,
		"elite": is_elite,
		"hp": hp,
		"max_hp": max_hp,
		"hp_ratio": get_hp_ratio(),
		"hp_tier": hp_tier(),
		"last_damage_taken": last_damage_taken,
		"damage_settled": last_damage_taken > 0,
		"label_visible": _label != null and _label.visible,
		"label_priority": 100 if is_elite else (60 if activated else 20),
		"height_tag": "slam" if kind == "straw_king" else ("low_sweep" if kind == "lotus_ghost" else "ground_melee"),
		"fake_chance": float(params.get("fake_chance", 0.0)),
		"manual_only": bool(params.get("manual_only", false)),
		"aggro_radius": aggro_radius,
		"leash_radius": leash_radius,
		"position": [global_position.x, global_position.y, global_position.z],
		"spawn_position": [spawn_pos.x, spawn_pos.y, spawn_pos.z],
		"windup_total": windup_total,
		"windup_progress": windup_progress,
		"windup_left": maxf(0.0, state_timer),
		"attack_range": attack_range,
		"attack_damage": damage,
		"cooldown": float(params.get("cooldown", 0.0)),
		"summon_count": summon_count,
		"revealed": revealed,
		"hit_taken_count": hit_taken_count,
		"fake_swing": bool(params.get("fake_swing", false)),
	}
