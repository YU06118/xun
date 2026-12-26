extends Node3D

const GameConfig = preload("res://scripts/GameConfig.gd")

enum Mode { SUMMON, OFFERING }

signal hit_player(damage: int, knock_dir: Vector3, source: String)
signal reached_offering(fake)
signal died_signal(fake)

var fake_id: String = ""
var display_name: String = "小假人"
var mode: int = Mode.SUMMON
var target: Node3D = null
var boss: Node3D = null
var hp: int = GameConfig.MINION_HP
var max_hp: int = GameConfig.MINION_HP
var speed: float = GameConfig.MINION_SPEED
var damage: int = GameConfig.MINION_DAMAGE
var active: bool = false
var dead: bool = false
var paused: bool = false
var progress: float = 0.0
var heading: Vector3 = Vector3(0.0, 0.0, -1.0)
var is_windup: bool = false
var windup_left: float = 0.0
var windup_total: float = 0.0
var attack_interval_timer: float = 0.0
var hit_flash_timer: float = 0.0

var _start_dist: float = 1.0
var _body_mat: StandardMaterial3D = null
var _face_mat: StandardMaterial3D = null
var _normal_color: Color = Color(0.72, 0.70, 0.62)
var _offering_color: Color = Color(0.86, 0.48, 0.52)

func setup(mode_: int, pos_: Vector3, target_: Node3D, boss_: Node3D, hp_: int, speed_: float, damage_: int) -> void:
	mode = mode_
	target = target_
	boss = boss_
	max_hp = hp_
	hp = hp_
	speed = speed_
	damage = damage_
	position = pos_
	_build_visual()
	active = true
	dead = false
	paused = false
	if mode == Mode.OFFERING and boss != null:
		_start_dist = max(0.1, _dist_xz(pos_, boss.global_position))
	else:
		_start_dist = 1.0

func _build_visual() -> void:
	if _body_mat != null:
		return
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = _offering_color if mode == Mode.OFFERING else _normal_color
	_face_mat = StandardMaterial3D.new()
	_face_mat.albedo_color = Color(0.95, 0.88, 0.45) if mode == Mode.OFFERING else Color(0.78, 0.30, 0.26)

	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 1.2
	body.mesh = cap
	body.position = Vector3(0.0, 0.6, 0.0)
	body.material_override = _body_mat
	add_child(body)

	var face := MeshInstance3D.new()
	var plate := BoxMesh.new()
	plate.size = Vector3(0.34, 0.34, 0.08)
	face.mesh = plate
	face.position = Vector3(0.0, 0.95, -0.3)
	face.material_override = _face_mat
	add_child(face)

func _dist_xz(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return sqrt(dx * dx + dz * dz)

func _physics_process(delta: float) -> void:
	if not active or dead:
		return
	if hit_flash_timer > 0.0:
		hit_flash_timer = max(0.0, hit_flash_timer - delta)
		if _body_mat != null:
			_body_mat.albedo_color = Color(1, 1, 1) if hit_flash_timer > 0.0 else (_offering_color if mode == Mode.OFFERING else _normal_color)
	if paused:
		return

	if mode == Mode.OFFERING:
		_tick_offering(delta)
	else:
		_tick_summon(delta)

func _tick_offering(_delta: float) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var to_boss: Vector3 = boss.global_position - global_position
	to_boss.y = 0.0
	var dist: float = to_boss.length()
	progress = clamp(1.0 - (dist - GameConfig.OFFER_REACH_DIST) / max(0.1, _start_dist - GameConfig.OFFER_REACH_DIST), 0.0, 1.0)
	if dist <= GameConfig.OFFER_REACH_DIST:
		progress = 1.0
		active = false
		reached_offering.emit(self)
		return
	var dir: Vector3 = to_boss / dist
	heading = dir
	global_position += dir * speed * _delta

func _tick_summon(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var to_target: Vector3 = target.global_position - global_position
	to_target.y = 0.0
	var dist: float = to_target.length()
	var dir: Vector3 = to_target / dist if dist > 0.001 else heading
	if dist > 0.001:
		heading = dir
		rotation.y = atan2(-dir.x, -dir.z)
	if is_windup:
		windup_left = max(0.0, windup_left - delta)
		if windup_left <= 0.0:
			is_windup = false
			attack_interval_timer = GameConfig.MINION_ATTACK_INTERVAL
			if dist <= GameConfig.MINION_ATTACK_RANGE + 0.25:
				hit_player.emit(damage, dir, "minion")
		return
	attack_interval_timer = max(0.0, attack_interval_timer - delta)
	if dist <= GameConfig.MINION_ATTACK_RANGE:
		if attack_interval_timer <= 0.0:
			is_windup = true
			windup_total = GameConfig.MINION_ATTACK_WINDUP
			windup_left = windup_total
		return
	global_position += dir * speed * delta

func take_damage(amount: int, _knock_dir: Vector3 = Vector3.ZERO) -> int:
	if dead or not active or amount <= 0:
		return 0
	var actual: int = min(amount, hp)
	hp -= actual
	hit_flash_timer = 0.12
	if hp <= 0:
		dead = true
		active = false
		died_signal.emit(self)
	return actual

func set_paused(value: bool) -> void:
	paused = value

func get_mode_name() -> String:
	return "OFFERING" if mode == Mode.OFFERING else "SUMMON"
