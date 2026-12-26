extends Node3D

const GameConfig = preload("res://scripts/GameConfig.gd")

signal hit_player(damage: int, knock_dir: Vector3, source: String)
signal summon_requested(origin: Vector3, kind: String)

var kind: String = "villager"
var target: Node3D = null
var hp: int = 30
var max_hp: int = 30
var speed: float = 2.5
var damage: int = 4
var attack_range: float = 1.6
var attack_windup: float = 0.6
var attack_interval: float = 2.0
var active: bool = true
var dead: bool = false
var state_name: String = "chase"
var is_windup: bool = false
var windup_left: float = 0.0
var windup_total: float = 0.0
var cooldown_timer: float = 0.0
var summon_timer: float = 0.0
var summon_requests: int = 0
var heading: Vector3 = Vector3(0.0, 0.0, -1.0)
var _body_mat: StandardMaterial3D = null

func setup(kind_: String, target_: Node3D, pos_: Vector3) -> void:
	kind = kind_
	target = target_
	position = pos_
	match kind:
		"jipi":
			hp = GameConfig.LOST_SOUL_JIPI_HP
			speed = GameConfig.LOST_SOUL_JIPI_SPEED
			damage = GameConfig.LOST_SOUL_JIPI_DAMAGE
			attack_range = GameConfig.LOST_SOUL_JIPI_ATTACK_RANGE
			attack_windup = GameConfig.LOST_SOUL_JIPI_ATTACK_WINDUP
			attack_interval = GameConfig.LOST_SOUL_JIPI_ATTACK_INTERVAL
		"kusang":
			hp = GameConfig.LOST_SOUL_KUSANG_HP
			speed = GameConfig.LOST_SOUL_KUSANG_SPEED
			damage = GameConfig.LOST_SOUL_KUSANG_DAMAGE
			attack_range = 0.0
			attack_windup = 0.0
			attack_interval = 0.0
			summon_timer = GameConfig.LOST_SOUL_KUSANG_SUMMON_INTERVAL
		"summon":
			hp = GameConfig.LOST_SOUL_SUMMON_HP
			speed = GameConfig.LOST_SOUL_SUMMON_SPEED
			damage = GameConfig.LOST_SOUL_SUMMON_DAMAGE
			attack_range = GameConfig.LOST_SOUL_SUMMON_ATTACK_RANGE
			attack_windup = GameConfig.LOST_SOUL_SUMMON_ATTACK_WINDUP
			attack_interval = GameConfig.LOST_SOUL_SUMMON_ATTACK_INTERVAL
		_:
			hp = GameConfig.LOST_SOUL_VILLAGER_HP
			speed = GameConfig.LOST_SOUL_VILLAGER_SPEED
			damage = GameConfig.LOST_SOUL_VILLAGER_DAMAGE
			attack_range = GameConfig.LOST_SOUL_VILLAGER_ATTACK_RANGE
			attack_windup = GameConfig.LOST_SOUL_VILLAGER_ATTACK_WINDUP
			attack_interval = GameConfig.LOST_SOUL_VILLAGER_ATTACK_INTERVAL
	max_hp = hp
	active = true
	dead = false
	state_name = "idle" if kind == "kusang" else "chase"
	_build_visual()

func _build_visual() -> void:
	if _body_mat != null:
		return
	var color: Color = Color(0.63, 0.56, 0.42)
	var size: Vector3 = Vector3(0.52, 1.45, 0.42)
	if kind == "jipi":
		color = Color(0.56, 0.28, 0.32)
		size = Vector3(0.56, 1.55, 0.44)
	elif kind == "kusang":
		color = Color(0.78, 0.78, 0.84)
		size = Vector3(0.62, 1.75, 0.5)
	elif kind == "summon":
		color = Color(0.82, 0.32, 0.30)
		size = Vector3(0.34, 0.95, 0.3)
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = color
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	body.mesh = bm
	body.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.material_override = _body_mat
	add_child(body)
	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(size.x * 0.7, size.x * 0.7, size.z * 0.8)
	head.mesh = hm
	head.position = Vector3(0.0, size.y + size.x * 0.25, -size.z * 0.25)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.88, 0.84, 0.72) if kind == "villager" else (Color(0.92, 0.92, 0.96) if kind == "kusang" else Color(0.90, 0.52, 0.48))
	head.material_override = head_mat
	add_child(head)

func _dist_xz(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return sqrt(dx * dx + dz * dz)

func _clamp_inside() -> void:
	global_position.x = clampf(global_position.x, -GameConfig.BOUNDARY_X + 0.3, GameConfig.BOUNDARY_X - 0.3)
	global_position.z = clampf(global_position.z, -GameConfig.BOUNDARY_Z + 0.3, GameConfig.BOUNDARY_Z - 0.3)
	global_position.y = 0.0

func _physics_process(delta: float) -> void:
	if not active or dead:
		return
	if kind == "kusang":
		summon_timer -= delta
		if summon_timer <= 0.0:
			summon_timer = GameConfig.LOST_SOUL_KUSANG_SUMMON_INTERVAL
			summon_requests += 1
			summon_requested.emit(global_position, "summon")
		return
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
		state_name = "windup"
		windup_left = maxf(0.0, windup_left - delta)
		if windup_left <= 0.0:
			is_windup = false
			cooldown_timer = attack_interval
			state_name = "cooldown"
			var d2: float = _dist_xz(global_position, target.global_position)
			if d2 <= attack_range + 0.3 and absf(target.global_position.y - global_position.y) <= 1.8:
				hit_player.emit(damage, dir, kind)
		return
	cooldown_timer = maxf(0.0, cooldown_timer - delta)
	var vertical_ok: bool = absf(target.global_position.y - global_position.y) <= 1.6
	if dist <= attack_range and vertical_ok:
		state_name = "idle"
		if cooldown_timer <= 0.0:
			is_windup = true
			windup_left = attack_windup
			windup_total = attack_windup
			state_name = "windup"
		return
	if dist <= attack_range:
		state_name = "idle"
		return
	state_name = "chase"
	global_position += dir * speed * delta
	_clamp_inside()

func despawn() -> void:
	active = false
	queue_free()
