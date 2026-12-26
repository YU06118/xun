extends Node3D

const GameConfig = preload("res://scripts/GameConfig.gd")

var target: Node3D = null

var yaw: float = 0.0
var pitch_deg: float = GameConfig.CAM_PITCH_DEFAULT_DEG
var distance: float = GameConfig.CAM_DISTANCE_DEFAULT

var _pivot: Node3D = null
var _lateral: Node3D = null
var _spring: SpringArm3D = null
var _camera: Camera3D = null
var _follow_pos: Vector3 = Vector3.ZERO
var _smooth_distance: float = GameConfig.CAM_DISTANCE_DEFAULT
var input_locked: bool = false
var sensitivity_mult: float = 1.0
var _resume_guard: float = 0.0

func set_input_locked(locked: bool) -> void:
	input_locked = locked
	if locked:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_resume_guard = 0.18

func setup(target_node: Node3D) -> void:
	target = target_node
	_follow_pos = target.global_position + Vector3(0.0, GameConfig.CAM_HEIGHT_OFFSET, 0.0)
	global_position = _follow_pos
	_smooth_distance = distance

func _ready() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)

	_lateral = Node3D.new()
	_lateral.name = "Lateral"
	_pivot.add_child(_lateral)

	_spring = SpringArm3D.new()
	_spring.name = "SpringArm"
	_spring.spring_length = distance
	_spring.margin = GameConfig.CAM_SPRING_MARGIN
	_spring.collision_mask = GameConfig.CAM_COLLISION_MASK
	_lateral.add_child(_spring)

	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.current = true
	_camera.fov = GameConfig.CAM_FOV
	_camera.near = 0.08
	_camera.far = GameConfig.CAM_FAR
	_spring.add_child(_camera)

	_apply_rotation()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _notification(what: int) -> void:
	if input_locked:
		return
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func camera() -> Camera3D:
	return _camera

func _process(delta: float) -> void:
	if _resume_guard > 0.0:
		_resume_guard = maxf(0.0, _resume_guard - delta)
	if target == null:
		return

	var focus: Vector3 = target.global_position + Vector3(0.0, GameConfig.CAM_HEIGHT_OFFSET, 0.0)
	_follow_pos = _follow_pos.lerp(focus, 1.0 - exp(-GameConfig.CAM_FOLLOW_LAG * delta))
	global_position = _follow_pos

	_smooth_distance = lerp(_smooth_distance, distance, 1.0 - exp(-GameConfig.CAM_ZOOM_SMOOTH * delta))
	_apply_rotation()

func _apply_rotation() -> void:
	_pivot.rotation = Vector3(deg_to_rad(-pitch_deg), deg_to_rad(yaw), 0.0)
	_spring.spring_length = _smooth_distance

	var side: float = GameConfig.CAM_SHOULDER_OFFSET
	_lateral.position = Vector3(side, 0.0, 0.0)
	var converge: float = atan2(side, max(_smooth_distance, 0.001)) * GameConfig.CAM_AIM_CONVERGE
	_camera.rotation = Vector3(0.0, -converge, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return
	if event is InputEventMouseMotion and _resume_guard > 0.0:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom(-GameConfig.CAM_ZOOM_STEP)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom(GameConfig.CAM_ZOOM_STEP)
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		yaw -= mm.relative.x * GameConfig.CAM_ROT_SENSITIVITY * sensitivity_mult
		pitch_deg += mm.relative.y * GameConfig.CAM_PITCH_SENSITIVITY * sensitivity_mult
		pitch_deg = clamp(pitch_deg, GameConfig.CAM_PITCH_MIN_DEG, GameConfig.CAM_PITCH_MAX_DEG)
		yaw = wrapf(yaw, -180.0, 180.0)

func _zoom(amount: float) -> void:
	distance = clamp(distance + amount, GameConfig.CAM_DISTANCE_MIN, GameConfig.CAM_DISTANCE_MAX)

func horizontal_forward() -> Vector3:
	var f: Vector3 = -_camera.global_transform.basis.z
	f.y = 0.0
	if f.length_squared() < 0.0001:
		return Vector3(0.0, 0.0, -1.0)
	return f.normalized()

func horizontal_right() -> Vector3:
	var f: Vector3 = horizontal_forward()
	var r: Vector3 = f.cross(Vector3.UP)
	if r.length_squared() < 0.0001:
		return Vector3(1.0, 0.0, 0.0)
	return r.normalized()
