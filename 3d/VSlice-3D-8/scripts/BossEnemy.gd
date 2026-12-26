extends CharacterBody3D

const GameConfig = preload("res://scripts/GameConfig.gd")
const LittleFake = preload("res://scripts/LittleFake.gd")

enum BossState { DORMANT, MANIFEST, RULE, SEAL, SEALED }
enum WindupType { NONE, XI_POUNCE, NU_SLAM, AI_WAVE, JU_SHOCK, XIAO_SUMMON, RULE_SWEEP, FACE_GRAB, MOON_RISE }

const STATE_NAMES: Array[String] = ["DORMANT", "MANIFEST", "RULE", "SEAL", "SEALED"]
const PHASE_NAMES: Array[String] = ["显形", "定则", "封坛"]
const WINDUP_NAMES: Array[String] = ["NONE", "XI_POUNCE", "NU_SLAM", "AI_WAVE", "JU_SHOCK", "XIAO_SUMMON", "RULE_SWEEP", "FACE_GRAB", "MOON_RISE"]

const FACE_IDS: Array[String] = ["xi", "nu", "ai", "ju", "xiao"]
const FACE_LABELS: Array[String] = ["喜脸", "怒脸", "哀脸", "惧脸", "笑脸"]
const FACE_COLORS: Array[Color] = [
	Color(0.95, 0.62, 0.18),
	Color(0.88, 0.18, 0.16),
	Color(0.20, 0.48, 0.86),
	Color(0.58, 0.30, 0.80),
	Color(0.90, 0.84, 0.30),
]

const MOON_PHASES: Array[String] = ["idle", "ascend", "rising", "impact", "recover"]

signal boss_activated()
signal boss_phase_changed(phase: int, state: int)
signal boss_hp_changed(current_hp: int, max_hp: int)
signal seal_bar_changed(current: int, max: int, ratio: float)
signal boss_face_changed(face_index: int, face_id: String, face_label: String)
signal boss_windup_started(windup_type: int, windup_time: float, range_value: float)
signal boss_attack_released(windup_type: int)
signal boss_hit_player(damage: int, knock_dir: Vector3, source: String)
signal boss_offering_spawned(minion)
signal boss_offering_resolved(minion, healed: int)
signal boss_face_reverse_applied(duration: float, mash_required: int)
signal boss_face_reverse_ended(torn_off: bool)
signal boss_face_lock_started(duration: float)
signal boss_face_lock_ended()
signal boss_moon_rising(duration: float)
signal boss_moon_slammed(damage: int)
signal boss_hit_flash(duration: float)
signal boss_sealed()

var display_name: String = GameConfig.BOSS_NAME
var boss_state: int = BossState.DORMANT
var phase: int = 1
var activated: bool = false
var sealed: bool = false
var cleared: bool = false
var vulnerable: bool = false
var max_hp: int = GameConfig.BOSS_MAX_HP
var hp: int = GameConfig.BOSS_MAX_HP
var seal_max: int = GameConfig.SEAL_MAX
var seal_hp: int = 0
var seal_ratio: float = 0.0
var face_index: int = -1
var face_id: String = ""
var face_label: String = ""
var windup_type: int = WindupType.NONE
var windup_name: String = "NONE"
var is_windup: bool = false
var windup_left: float = 0.0
var windup_total: float = 0.0
var windup_progress: float = 0.0
var windup_range: float = 0.0
var windup_arc_cos: float = 0.0
var windup_damage: int = 0
var flash_timer: float = 0.0
var flash_total: float = GameConfig.HIT_FLASH_TIME
var moon_phase: String = "idle"
var moon_rising: bool = false
var moon_windup_left: float = 0.0
var moon_progress: float = 0.0
var moon_slam_count: int = 0
var locked: bool = false
var face_lock_timer: float = 0.0
var face_lock_total: float = 0.0
var face_reverse_active: bool = false
var face_reverse_timer: float = 0.0
var face_reverse_total: float = 0.0
var reverse_mash_count: int = 0
var reverse_mash_required: int = 0
var offering_minions: Array[Dictionary] = []
var summon_minions: Array = []
var telegraph_kind: String = "none"
var telegraph_center: Vector3 = Vector3.ZERO
var telegraph_radius: float = 0.0
var telegraph_length: float = 0.0
var telegraph_dir: Vector3 = Vector3.ZERO
var last_height_event: Dictionary = {}

var _target: Node3D = null
var _stage: String = "idle"
var _stage_timer: float = 0.0
var _delay_timer: float = 0.0
var _recover_time: float = 0.0
var _face_cursor: int = 0
var _dash_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _dash_left: float = 0.0
var _dash_total: float = 0.0
var _hit_done: bool = false
var _area_center: Vector3 = Vector3.ZERO
var _offer_timer: float = 0.0
var _grab_timer: float = 0.0
var _offer_spawn_index: int = 0
var _summon_serial: int = 0
var _moon_judged: bool = false
var _offering_nodes: Array = []

var _built: bool = false
var _body_mesh: MeshInstance3D = null
var _body_mat: StandardMaterial3D = null
var _face_mesh: MeshInstance3D = null
var _face_mat: StandardMaterial3D = null
var _tele_circle: MeshInstance3D = null
var _tele_circle_mesh: CylinderMesh = null
var _tele_lane: MeshInstance3D = null
var _tele_lane_mesh: BoxMesh = null
var _tele_mat: StandardMaterial3D = null
var _face_plates: Array[MeshInstance3D] = []
var _face_mats: Array[StandardMaterial3D] = []
var _seal_rig: Node3D = null
var _moon_mesh: MeshInstance3D = null
var _moon_mat: StandardMaterial3D = null
var _moon_light: OmniLight3D = null
var _offering_line: MeshInstance3D = null
var _offering_line_mesh: BoxMesh = null
var _offering_line_mat: StandardMaterial3D = null

func setup() -> void:
	collision_layer = 0
	collision_mask = 0
	_build_visual()
	max_hp = GameConfig.BOSS_MAX_HP
	hp = max_hp
	reset_state()

func _build_visual() -> void:
	if _built:
		return
	_built = true
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = GameConfig.BOSS_DORMANT_COLOR
	_body_mesh = MeshInstance3D.new()
	_body_mesh.name = "BossBody"
	var cap := CapsuleMesh.new()
	cap.radius = GameConfig.BOSS_RADIUS
	cap.height = GameConfig.BOSS_HEIGHT
	_body_mesh.mesh = cap
	_body_mesh.position = Vector3(0.0, GameConfig.BOSS_HEIGHT * 0.5, 0.0)
	_body_mesh.material_override = _body_mat
	add_child(_body_mesh)

	_face_mat = StandardMaterial3D.new()
	_face_mat.albedo_color = Color(0.30, 0.30, 0.32)
	_face_mesh = MeshInstance3D.new()
	_face_mesh.name = "BossFace"
	var plate := BoxMesh.new()
	plate.size = Vector3(0.9, 0.9, 0.12)
	_face_mesh.mesh = plate
	_face_mesh.position = Vector3(0.0, 1.65, -(GameConfig.BOSS_RADIUS + 0.02))
	_face_mesh.material_override = _face_mat
	add_child(_face_mesh)

	_tele_mat = StandardMaterial3D.new()
	_tele_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tele_mat.albedo_color = Color(GameConfig.TELEGRAPH_COLOR.r, GameConfig.TELEGRAPH_COLOR.g, GameConfig.TELEGRAPH_COLOR.b, 0.42)
	_tele_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_tele_circle = MeshInstance3D.new()
	_tele_circle.name = "TelegraphCircle"
	_tele_circle_mesh = CylinderMesh.new()
	_tele_circle_mesh.top_radius = 0.5
	_tele_circle_mesh.bottom_radius = 0.5
	_tele_circle_mesh.height = 0.02
	_tele_circle.mesh = _tele_circle_mesh
	_tele_circle.material_override = _tele_mat
	_tele_circle.visible = false
	add_child(_tele_circle)

	_tele_lane = MeshInstance3D.new()
	_tele_lane.name = "TelegraphLane"
	_tele_lane_mesh = BoxMesh.new()
	_tele_lane_mesh.size = Vector3(1.0, 0.02, 1.0)
	_tele_lane.mesh = _tele_lane_mesh
	_tele_lane.material_override = _tele_mat
	_tele_lane.visible = false
	add_child(_tele_lane)
	_build_five_faces()
	_build_seal_rig()
	_build_moon_visual()
	_build_offering_line()

func _build_five_faces() -> void:
	var symbol_pos: Array[Vector3] = [
		Vector3(0.0, -0.18, -0.08),
		Vector3(0.0, 0.20, -0.08),
		Vector3(0.0, -0.20, -0.08),
		Vector3(0.0, 0.06, -0.08),
		Vector3(0.0, -0.12, -0.08),
	]
	var symbol_size: Array[Vector3] = [
		Vector3(0.42, 0.07, 0.04),
		Vector3(0.46, 0.07, 0.04),
		Vector3(0.42, 0.07, 0.04),
		Vector3(0.28, 0.14, 0.04),
		Vector3(0.48, 0.08, 0.04),
	]
	var symbol_rot: Array[float] = [0.0, 18.0, -18.0, 0.0, 0.0]
	for i in range(5):
		var anchor := Node3D.new()
		anchor.name = "FaceAnchor" + str(i)
		var ang: float = deg_to_rad(-56.0 + float(i) * 28.0)
		anchor.position = Vector3(sin(ang) * 0.92, 1.92, -cos(ang) * 0.92)
		anchor.rotation.y = ang
		add_child(anchor)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = FACE_COLORS[i]
		mat.emission_enabled = true
		mat.emission = FACE_COLORS[i]
		mat.emission_energy_multiplier = 0.0
		var plate := MeshInstance3D.new()
		plate.name = "FacePlate" + str(i)
		var box := BoxMesh.new()
		box.size = Vector3(0.42, 0.42, 0.08)
		plate.mesh = box
		plate.material_override = mat
		anchor.add_child(plate)
		var sym := MeshInstance3D.new()
		var sym_box := BoxMesh.new()
		sym_box.size = symbol_size[i]
		sym.mesh = sym_box
		sym.position = symbol_pos[i]
		sym.rotation_degrees.z = symbol_rot[i]
		var sym_mat := StandardMaterial3D.new()
		sym_mat.albedo_color = Color(0.06, 0.05, 0.06)
		sym.material_override = sym_mat
		plate.add_child(sym)
		_face_plates.append(plate)
		_face_mats.append(mat)

func _build_seal_rig() -> void:
	_seal_rig = Node3D.new()
	_seal_rig.name = "SealSixArmRig"
	_seal_rig.visible = false
	add_child(_seal_rig)
	var giant_mat := StandardMaterial3D.new()
	giant_mat.albedo_color = Color(0.34, 0.14, 0.18)
	giant_mat.emission_enabled = true
	giant_mat.emission = Color(0.42, 0.16, 0.18)
	giant_mat.emission_energy_multiplier = 0.25
	var giant_face := MeshInstance3D.new()
	var giant_box := BoxMesh.new()
	giant_box.size = Vector3(1.5, 1.5, 0.24)
	giant_face.mesh = giant_box
	giant_face.position = Vector3(0.0, 2.4, -0.72)
	giant_face.material_override = giant_mat
	_seal_rig.add_child(giant_face)
	for i in range(6):
		var side: float = -1.0 if i < 3 else 1.0
		var tier: int = i % 3
		var arm := MeshInstance3D.new()
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.10
		shaft.bottom_radius = 0.12
		shaft.height = 1.9
		arm.mesh = shaft
		arm.position = Vector3(side * (0.95 + float(tier) * 0.12), 2.25 - float(tier) * 0.42, -0.35)
		arm.rotation_degrees.z = side * (-28.0 - float(tier) * 22.0)
		arm.material_override = _make_pure_mat(Color(0.44, 0.22, 0.22))
		_seal_rig.add_child(arm)
		var claw := MeshInstance3D.new()
		var claw_box := BoxMesh.new()
		claw_box.size = Vector3(0.24, 0.34, 0.24)
		claw.mesh = claw_box
		claw.position = Vector3(side * (1.75 + float(tier) * 0.12), 1.55 - float(tier) * 0.35, -0.45)
		claw.material_override = _make_pure_mat(Color(0.72, 0.60, 0.36))
		_seal_rig.add_child(claw)

func _make_pure_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m

func _build_moon_visual() -> void:
	_moon_mat = StandardMaterial3D.new()
	_moon_mat.albedo_color = Color(0.86, 0.90, 1.0)
	_moon_mat.emission_enabled = true
	_moon_mat.emission = Color(0.78, 0.86, 1.0)
	_moon_mat.emission_energy_multiplier = 0.9
	_moon_mesh = MeshInstance3D.new()
	_moon_mesh.name = "SecondMoon"
	var disc := CylinderMesh.new()
	disc.top_radius = 2.2
	disc.bottom_radius = 2.2
	disc.height = 0.32
	disc.radial_segments = 32
	_moon_mesh.mesh = disc
	_moon_mesh.material_override = _moon_mat
	_moon_mesh.top_level = true
	_moon_mesh.visible = false
	add_child(_moon_mesh)
	_moon_light = OmniLight3D.new()
	_moon_light.light_color = Color(0.76, 0.84, 1.0)
	_moon_light.omni_range = 14.0
	_moon_light.light_energy = 0.0
	_moon_light.top_level = true
	add_child(_moon_light)

func _build_offering_line() -> void:
	_offering_line_mesh = BoxMesh.new()
	_offering_line_mesh.size = Vector3(1.0, 0.05, 0.05)
	_offering_line_mat = StandardMaterial3D.new()
	_offering_line_mat.albedo_color = Color(1.0, 0.52, 0.48, 0.85)
	_offering_line_mat.emission_enabled = true
	_offering_line_mat.emission = Color(1.0, 0.42, 0.38)
	_offering_line_mat.emission_energy_multiplier = 0.7
	_offering_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_offering_line = MeshInstance3D.new()
	_offering_line.name = "OfferingLink"
	_offering_line.mesh = _offering_line_mesh
	_offering_line.material_override = _offering_line_mat
	_offering_line.top_level = true
	_offering_line.visible = false
	add_child(_offering_line)

func _ready() -> void:
	_refresh_visual()

func reset_state() -> void:
	activated = false
	sealed = false
	cleared = false
	vulnerable = false
	phase = 1
	boss_state = BossState.DORMANT
	max_hp = GameConfig.BOSS_MAX_HP
	hp = max_hp
	seal_max = GameConfig.SEAL_MAX
	seal_hp = 0
	seal_ratio = 0.0
	face_index = -1
	face_id = ""
	face_label = ""
	flash_timer = 0.0
	flash_total = GameConfig.HIT_FLASH_TIME
	moon_phase = "idle"
	moon_rising = false
	moon_windup_left = 0.0
	moon_progress = 0.0
	moon_slam_count = 0
	locked = false
	face_lock_timer = 0.0
	face_lock_total = 0.0
	face_reverse_active = false
	face_reverse_timer = 0.0
	face_reverse_total = 0.0
	reverse_mash_count = 0
	reverse_mash_required = 0
	_target = null
	_face_cursor = 0
	_delay_timer = 0.0
	_stage_timer = 0.0
	_offer_timer = GameConfig.OFFER_FIRST_DELAY
	_grab_timer = GameConfig.GRAB_FIRST_DELAY
	_offer_spawn_index = 0
	_summon_serial = 0
	_moon_judged = false
	_clear_all_minions()
	_cancel_action()
	position = GameConfig.BOSS_SPAWN_POS
	rotation = Vector3.ZERO
	_refresh_visual()
	boss_hp_changed.emit(hp, max_hp)
	seal_bar_changed.emit(0, seal_max, 0.0)

func activate(target: Node3D) -> void:
	if activated:
		return
	_target = target
	activated = true
	sealed = false
	cleared = false
	vulnerable = true
	phase = 1
	boss_state = BossState.MANIFEST
	max_hp = GameConfig.BOSS_MAX_HP
	hp = max_hp
	seal_max = GameConfig.SEAL_MAX
	seal_hp = 0
	seal_ratio = 0.0
	face_index = -1
	face_id = ""
	face_label = ""
	flash_timer = 0.0
	moon_phase = "idle"
	moon_rising = false
	moon_windup_left = 0.0
	moon_progress = 0.0
	moon_slam_count = 0
	locked = false
	face_lock_timer = 0.0
	face_lock_total = 0.0
	face_reverse_active = false
	face_reverse_timer = 0.0
	face_reverse_total = 0.0
	reverse_mash_count = 0
	reverse_mash_required = 0
	_face_cursor = 0
	_offer_timer = GameConfig.OFFER_FIRST_DELAY
	_grab_timer = GameConfig.GRAB_FIRST_DELAY
	_offer_spawn_index = 0
	_summon_serial = 0
	_moon_judged = false
	_clear_all_minions()
	_cancel_action()
	_stage = "idle"
	_delay_timer = GameConfig.BOSS_ACTIVATE_DELAY
	global_position = GameConfig.BOSS_SPAWN_POS
	velocity = Vector3.ZERO
	_refresh_visual()
	boss_activated.emit()
	boss_hp_changed.emit(hp, max_hp)
	boss_phase_changed.emit(phase, boss_state)

func get_state_name() -> String:
	return STATE_NAMES[clampi(boss_state, 0, STATE_NAMES.size() - 1)]

func get_phase_name() -> String:
	return PHASE_NAMES[clampi(phase, 1, 3) - 1]

func get_hp_ratio() -> float:
	return clampf(float(hp) / float(max(max_hp, 1)), 0.0, 1.0)

func get_seal_ratio() -> float:
	if seal_max <= 0:
		return 0.0
	return clampf(float(seal_hp) / float(seal_max), 0.0, 1.0)

func is_vulnerable() -> bool:
	return activated and not sealed and not cleared and vulnerable

func _phase2_threshold() -> int:
	return int(float(max_hp) * GameConfig.PHASE2_HP_RATIO)

func _phase3_threshold() -> int:
	return int(float(max_hp) * GameConfig.PHASE3_HP_RATIO)

func take_damage(amount: int, _knock_dir: Vector3 = Vector3.ZERO) -> int:
	if not is_vulnerable():
		return 0
	if amount <= 0:
		return 0
	var actual: int = min(amount, hp)
	hp -= actual
	flash_total = GameConfig.HIT_FLASH_TIME
	flash_timer = flash_total
	boss_hit_flash.emit(flash_total)
	if phase == 3:
		seal_hp = max(0, hp)
		seal_max = GameConfig.SEAL_MAX
		seal_ratio = get_seal_ratio()
		seal_bar_changed.emit(seal_hp, seal_max, seal_ratio)
	boss_hp_changed.emit(hp, max_hp)
	_check_phase_transitions()
	return actual

func _check_phase_transitions() -> void:
	if phase == 1 and hp <= _phase2_threshold():
		_enter_phase2()
	elif phase == 2 and hp <= _phase3_threshold():
		_enter_phase3()
	elif phase == 3 and hp <= 0:
		_seal_success()

func _enter_phase2() -> void:
	_clear_face()
	clear_summon_minions()
	_cancel_action()
	phase = 2
	boss_state = BossState.RULE
	face_index = -1
	face_id = ""
	face_label = "定则"
	vulnerable = true
	global_position.y = 0.0
	_face_cursor = 0
	_stage = "idle"
	_delay_timer = GameConfig.FACE_INTERVAL
	_stage_timer = 0.0
	_offer_timer = GameConfig.OFFER_FIRST_DELAY
	_grab_timer = GameConfig.GRAB_FIRST_DELAY
	_refresh_visual()
	boss_phase_changed.emit(phase, boss_state)
	boss_face_changed.emit(-1, "", "定则")

func _enter_phase3() -> void:
	clear_all_offering_minions()
	clear_summon_minions()
	if face_reverse_active:
		_end_face_reverse(false)
	_cancel_action()
	phase = 3
	boss_state = BossState.SEAL
	_clear_face()
	face_label = "封坛"
	seal_max = GameConfig.SEAL_MAX
	seal_hp = clampf(float(hp), 0.0, float(seal_max))
	seal_ratio = get_seal_ratio()
	global_position = GameConfig.BOSS_ROOF_POS
	velocity = Vector3.ZERO
	vulnerable = false
	moon_phase = "idle"
	moon_rising = false
	moon_windup_left = 0.0
	moon_progress = 0.0
	moon_slam_count = 0
	_moon_judged = false
	_stage_timer = GameConfig.MOON_FIRST_DELAY
	_refresh_visual()
	boss_phase_changed.emit(phase, boss_state)
	boss_face_changed.emit(-1, "", "封坛")
	seal_bar_changed.emit(seal_hp, seal_max, seal_ratio)
	boss_hp_changed.emit(hp, max_hp)

func _seal_success() -> void:
	hp = 0
	seal_hp = 0
	seal_ratio = 0.0
	sealed = true
	cleared = true
	vulnerable = false
	boss_state = BossState.SEALED
	if face_reverse_active:
		_end_face_reverse(false)
	clear_all_offering_minions()
	clear_summon_minions()
	_cancel_action()
	moon_phase = "idle"
	moon_rising = false
	moon_windup_left = 0.0
	moon_progress = 0.0
	_moon_judged = false
	_refresh_visual()
	seal_bar_changed.emit(0, seal_max, 0.0)
	boss_hp_changed.emit(0, max_hp)
	boss_sealed.emit()

func apply_face_lock(duration: float) -> void:
	if not activated or sealed or cleared:
		return
	if locked:
		return
	if duration <= 0.0:
		return
	locked = true
	face_lock_timer = duration
	face_lock_total = duration
	if face_reverse_active:
		_end_face_reverse(false)
	_cancel_action()
	if phase == 3:
		moon_phase = "idle"
		moon_rising = false
		moon_windup_left = 0.0
		moon_progress = 0.0
		_moon_judged = false
		global_position = GameConfig.BOSS_ARENA_POS
		velocity = Vector3.ZERO
		vulnerable = true
	else:
		vulnerable = true
	_set_minions_paused(true)
	_refresh_visual()
	boss_face_lock_started.emit(duration)

func _tick_face_lock(delta: float) -> void:
	face_lock_timer = max(0.0, face_lock_timer - delta)
	if face_lock_timer <= 0.0:
		_release_face_lock()

func _release_face_lock() -> void:
	locked = false
	face_lock_timer = 0.0
	_set_minions_paused(false)
	if phase == 3:
		global_position = GameConfig.BOSS_ROOF_POS
		velocity = Vector3.ZERO
		vulnerable = false
		moon_phase = "ascend"
		_stage_timer = GameConfig.MOON_ASCEND_TIME
		moon_rising = false
		moon_windup_left = 0.0
		moon_progress = 0.0
	else:
		_stage = "idle"
		_stage_timer = 0.0
		_delay_timer = GameConfig.FACE_INTERVAL
		vulnerable = true
	_refresh_visual()
	boss_face_lock_ended.emit()

func _apply_face_reverse() -> void:
	if face_reverse_active:
		return
	if _target != null and is_instance_valid(_target):
		var c = _target.get("combat")
		if c != null and float(c.get("parry_timer")) > 0.0:
			return
	face_reverse_active = true
	face_reverse_timer = GameConfig.REVERSE_DURATION
	face_reverse_total = GameConfig.REVERSE_DURATION
	reverse_mash_required = GameConfig.REVERSE_MASH_REQUIRED
	reverse_mash_count = 0
	_set_minions_paused(true)
	boss_face_reverse_applied.emit(GameConfig.REVERSE_DURATION, GameConfig.REVERSE_MASH_REQUIRED)

func mash_face_reverse() -> bool:
	if not face_reverse_active:
		return false
	reverse_mash_count += 1
	if reverse_mash_count >= reverse_mash_required:
		_end_face_reverse(true)
		return true
	return false

func _end_face_reverse(torn_off: bool) -> void:
	if not face_reverse_active:
		return
	face_reverse_active = false
	face_reverse_timer = 0.0
	_set_minions_paused(false)
	boss_face_reverse_ended.emit(torn_off)

func _physics_process(delta: float) -> void:
	if flash_timer > 0.0:
		flash_timer = max(0.0, flash_timer - delta)
	_refresh_visual()
	_update_presentation_visual()
	_prune_minions()
	_refresh_offering_snapshot()

	if not activated or sealed or cleared:
		return

	if locked:
		_tick_face_lock(delta)
		return

	if face_reverse_active:
		face_reverse_timer = max(0.0, face_reverse_timer - delta)
		if face_reverse_timer <= 0.0:
			_end_face_reverse(false)
		return

	match phase:
		1:
			_update_phase1(delta)
		2:
			_update_phase2(delta)
		3:
			_update_phase3(delta)
		_:
			pass
	_refresh_offering_snapshot()
	_update_presentation_visual()

func _update_phase1(delta: float) -> void:
	match _stage:
		"idle":
			_move_toward_target(delta)
			_delay_timer = max(0.0, _delay_timer - delta)
			if _delay_timer <= 0.0:
				_begin_face_windup()
		"windup":
			windup_left = max(0.0, windup_left - delta)
			windup_progress = 1.0 - windup_left / maxf(windup_total, 0.001)
			if windup_left <= 0.0:
				_release_face_attack()
		"dash":
			_tick_dash(delta)
		"recover":
			_move_toward_target(delta)
			_stage_timer = max(0.0, _stage_timer - delta)
			if _stage_timer <= 0.0:
				_stage = "idle"
				_delay_timer = GameConfig.FACE_INTERVAL
				_face_cursor = (_face_cursor + 1) % FACE_IDS.size()
		_:
			_stage = "idle"

func _update_phase2(delta: float) -> void:
	_offer_timer -= delta
	if _offer_timer <= 0.0:
		_offer_timer = GameConfig.OFFER_INTERVAL
		if _alive_offering_count() < GameConfig.OFFER_MAX_ALIVE:
			_spawn_offering()
	_grab_timer -= delta

	match _stage:
		"idle":
			_move_toward_target(delta)
			_delay_timer = max(0.0, _delay_timer - delta)
			if _delay_timer <= 0.0:
				if _grab_timer <= 0.0:
					_begin_grab_windup()
				else:
					_begin_sweep_windup()
		"windup":
			windup_left = max(0.0, windup_left - delta)
			windup_progress = 1.0 - windup_left / maxf(windup_total, 0.001)
			if windup_left <= 0.0:
				_release_phase2_attack()
		"dash":
			_tick_dash(delta)
		"active":
			_stage_timer = max(0.0, _stage_timer - delta)
			if _stage_timer <= 0.0:
				_clear_telegraph()
				_stage = "recover"
				_stage_timer = GameConfig.SWEEP_RECOVER
		"recover":
			_move_toward_target(delta)
			_stage_timer = max(0.0, _stage_timer - delta)
			if _stage_timer <= 0.0:
				_stage = "idle"
				_delay_timer = GameConfig.FACE_INTERVAL
		_:
			_stage = "idle"

func _update_phase3(delta: float) -> void:
	match moon_phase:
		"idle":
			_stage_timer = max(0.0, _stage_timer - delta)
			if _stage_timer <= 0.0:
				moon_phase = "ascend"
				_stage_timer = GameConfig.MOON_ASCEND_TIME
				moon_rising = false
				moon_windup_left = 0.0
				moon_progress = 0.0
		"ascend":
			_stage_timer = max(0.0, _stage_timer - delta)
			if _stage_timer <= 0.0:
				_begin_moon_rising()
		"rising":
			moon_windup_left = max(0.0, moon_windup_left - delta)
			windup_left = moon_windup_left
			windup_progress = 1.0 - moon_windup_left / maxf(windup_total, 0.001)
			moon_progress = windup_progress
			if moon_windup_left <= 0.0:
				_moon_impact()
		"impact":
			_stage_timer = max(0.0, _stage_timer - delta)
			if _stage_timer <= 0.0:
				_begin_moon_output()
		"recover":
			_stage_timer = max(0.0, _stage_timer - delta)
			if _stage_timer <= 0.0:
				_moon_return_roof()
		_:
			moon_phase = "idle"
			_stage_timer = GameConfig.MOON_LOOP_PAUSE

func _begin_face_windup() -> void:
	var idx: int = _face_cursor % FACE_IDS.size()
	_set_face(idx)
	_hit_done = false
	match idx:
		0:
			_lock_dir_to_target()
			_recover_time = GameConfig.XI_RECOVER
			_set_telegraph("lane", _pos_xz(global_position) + _dash_dir * (GameConfig.XI_DASH_DISTANCE * 0.5), GameConfig.XI_HIT_WIDTH, GameConfig.XI_DASH_DISTANCE, _dash_dir)
			_start_windup(WindupType.XI_POUNCE, GameConfig.XI_WINDUP, GameConfig.XI_DASH_DISTANCE, 0.0, GameConfig.XI_DAMAGE)
		1:
			_area_center = _target_pos_xz()
			_recover_time = GameConfig.NU_RECOVER
			_set_telegraph("circle", _area_center, GameConfig.NU_RADIUS, 0.0, Vector3.ZERO)
			_start_windup(WindupType.NU_SLAM, GameConfig.NU_WINDUP, GameConfig.NU_RADIUS, 0.0, GameConfig.NU_DAMAGE)
		2:
			_lock_dir_to_target()
			_recover_time = GameConfig.AI_RECOVER
			_set_telegraph("sector", _pos_xz(global_position), GameConfig.AI_RANGE, 0.0, _dash_dir)
			_start_windup(WindupType.AI_WAVE, GameConfig.AI_WINDUP, GameConfig.AI_RANGE, GameConfig.AI_ARC_COS, GameConfig.AI_DAMAGE)
		3:
			_area_center = _pos_xz(global_position)
			_recover_time = GameConfig.JU_RECOVER
			_set_telegraph("circle", _area_center, GameConfig.JU_RADIUS, 0.0, Vector3.ZERO)
			_start_windup(WindupType.JU_SHOCK, GameConfig.JU_WINDUP, GameConfig.JU_RADIUS, 0.0, GameConfig.JU_DAMAGE)
		4:
			_recover_time = GameConfig.XIAO_RECOVER
			_set_telegraph("summon", _pos_xz(global_position), 1.2, 0.0, Vector3.ZERO)
			_start_windup(WindupType.XIAO_SUMMON, GameConfig.XIAO_WINDUP, 0.0, 0.0, 0)

func _release_face_attack() -> void:
	var wtype: int = windup_type
	is_windup = false
	windup_left = 0.0
	windup_progress = 1.0
	boss_attack_released.emit(wtype)
	match wtype:
		WindupType.XI_POUNCE:
			_stage = "dash"
			_dash_total = GameConfig.XI_DASH_TIME
			_dash_left = GameConfig.XI_DASH_TIME
			_hit_done = false
		WindupType.NU_SLAM:
			_clear_telegraph()
			_area_hit_at(_area_center, GameConfig.NU_RADIUS, GameConfig.NU_DAMAGE, "nu", "slam")
			_enter_recover(GameConfig.NU_RECOVER)
		WindupType.AI_WAVE:
			_clear_telegraph()
			_cone_hit()
			_enter_recover(GameConfig.AI_RECOVER)
		WindupType.JU_SHOCK:
			_clear_telegraph()
			_area_hit_at(_area_center, GameConfig.JU_RADIUS, GameConfig.JU_DAMAGE, "ju", "slam")
			_enter_recover(GameConfig.JU_RECOVER)
		WindupType.XIAO_SUMMON:
			_clear_telegraph()
			_summon_xiao()
			_enter_recover(GameConfig.XIAO_RECOVER)
		_:
			_clear_telegraph()
			_enter_recover(GameConfig.FACE_INTERVAL)

func _enter_recover(seconds: float) -> void:
	_stage = "recover"
	_stage_timer = seconds

func _set_face(idx: int) -> void:
	face_index = idx
	face_id = FACE_IDS[idx]
	face_label = FACE_LABELS[idx]
	_refresh_visual()
	boss_face_changed.emit(face_index, face_id, face_label)

func _clear_face() -> void:
	face_index = -1
	face_id = ""
	face_label = ""

func _begin_sweep_windup() -> void:
	_hit_done = false
	_area_center = _pos_xz(global_position)
	_recover_time = GameConfig.SWEEP_RECOVER
	_set_telegraph("circle", _area_center, GameConfig.SWEEP_RADIUS, 0.0, Vector3.ZERO)
	_start_windup(WindupType.RULE_SWEEP, GameConfig.SWEEP_WINDUP, GameConfig.SWEEP_RADIUS, 0.0, GameConfig.SWEEP_DAMAGE)

func _begin_grab_windup() -> void:
	_hit_done = false
	_lock_dir_to_target()
	_recover_time = GameConfig.GRAB_MISS_PAUSE
	_grab_timer = randf_range(GameConfig.GRAB_MIN_INTERVAL, GameConfig.GRAB_MAX_INTERVAL)
	_set_telegraph("lane", _pos_xz(global_position) + _dash_dir * (GameConfig.GRAB_DISTANCE * 0.5), GameConfig.GRAB_HIT_RADIUS, GameConfig.GRAB_DISTANCE, _dash_dir)
	_start_windup(WindupType.FACE_GRAB, GameConfig.GRAB_WINDUP, GameConfig.GRAB_DISTANCE, 0.0, 0)

func _release_phase2_attack() -> void:
	var wtype: int = windup_type
	is_windup = false
	windup_left = 0.0
	windup_progress = 1.0
	boss_attack_released.emit(wtype)
	match wtype:
		WindupType.RULE_SWEEP:
			_area_hit_at(_area_center, GameConfig.SWEEP_RADIUS, GameConfig.SWEEP_DAMAGE, "sweep", "low_sweep")
			_stage = "active"
			_stage_timer = GameConfig.SWEEP_ACTIVE
		WindupType.FACE_GRAB:
			_stage = "dash"
			_dash_total = GameConfig.GRAB_TIME
			_dash_left = GameConfig.GRAB_TIME
			_hit_done = false
		_:
			_clear_telegraph()
			_enter_recover(GameConfig.FACE_INTERVAL)

func _spawn_offering() -> void:
	var points: Array[Vector3] = GameConfig.OFFER_SPAWN_POINTS
	var pt: Vector3 = points[_offer_spawn_index % points.size()]
	_offer_spawn_index += 1
	var fake: Node3D = _spawn_minion(LittleFake.Mode.OFFERING, pt, GameConfig.OFFER_HP, GameConfig.OFFER_SPEED, 0)
	if fake == null:
		return
	_offering_nodes.append(fake)
	if locked:
		fake.set_paused(true)
	_refresh_offering_snapshot()
	boss_offering_spawned.emit(fake)

func _summon_xiao() -> void:
	for i in range(GameConfig.XIAO_SUMMON_COUNT):
		if _alive_summon_count() >= GameConfig.XIAO_MAX_ALIVE:
			break
		var angle: float = float(_summon_serial) * 1.1 + 0.7
		var off: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * 1.7
		var pos: Vector3 = global_position + off
		pos.y = 0.0
		pos.x = clampf(pos.x, -10.0, 10.0)
		pos.z = clampf(pos.z, -5.6, 6.6)
		_summon_serial += 1
		var fake: Node3D = _spawn_minion(LittleFake.Mode.SUMMON, pos, GameConfig.MINION_HP, GameConfig.MINION_SPEED, GameConfig.MINION_DAMAGE)
		if fake != null:
			summon_minions.append(fake)

func _spawn_minion(mode_: int, pos_: Vector3, hp_: int, speed_: float, damage_: int) -> Node3D:
	var parent: Node = get_parent()
	if parent == null:
		return null
	var fake: Node3D = LittleFake.new()
	if mode_ == LittleFake.Mode.OFFERING:
		fake.name = "OfferingFake"
	else:
		fake.name = "SummonFake"
	fake.setup(mode_, pos_, _target, self, hp_, speed_, damage_)
	parent.add_child(fake)
	fake.global_position = pos_
	fake.hit_player.connect(_on_minion_hit_player)
	fake.reached_offering.connect(_on_offering_reached)
	fake.died_signal.connect(_on_minion_died)
	return fake

func _on_minion_hit_player(damage: int, knock_dir: Vector3, source: String) -> void:
	if not activated or sealed or cleared:
		return
	boss_hit_player.emit(damage, knock_dir, source)

func _on_offering_reached(fake) -> void:
	_offering_nodes.erase(fake)
	var healed: int = 0
	if activated and not sealed and not cleared and phase == 2:
		var heal_amt: int = max(1, int(float(max_hp) * GameConfig.OFFER_HEAL_RATIO))
		var cap_hp: int = _phase2_threshold()
		var new_hp: int = min(cap_hp, hp + heal_amt)
		healed = new_hp - hp
		if healed > 0:
			hp = new_hp
			boss_hp_changed.emit(hp, max_hp)
	_refresh_offering_snapshot()
	boss_offering_resolved.emit(fake, healed)
	if is_instance_valid(fake):
		fake.queue_free()

func _on_minion_died(fake) -> void:
	if fake == null:
		return
	var is_offering: bool = fake.mode == LittleFake.Mode.OFFERING
	if is_offering:
		_offering_nodes.erase(fake)
		_refresh_offering_snapshot()
		boss_offering_resolved.emit(fake, 0)
	else:
		summon_minions.erase(fake)
	if is_instance_valid(fake):
		fake.queue_free()

func _begin_moon_rising() -> void:
	moon_phase = "rising"
	moon_rising = true
	moon_windup_left = GameConfig.MOON_WINDUP
	moon_progress = 0.0
	_moon_judged = false
	windup_type = WindupType.MOON_RISE
	windup_name = WINDUP_NAMES[WindupType.MOON_RISE]
	is_windup = true
	windup_total = GameConfig.MOON_WINDUP
	windup_left = GameConfig.MOON_WINDUP
	windup_progress = 0.0
	windup_range = GameConfig.MOON_FALL_RADIUS
	windup_arc_cos = 0.0
	windup_damage = GameConfig.MOON_DAMAGE
	_set_telegraph("circle", Vector3(GameConfig.MOON_FALL_POS.x, 0.0, GameConfig.MOON_FALL_POS.z), GameConfig.MOON_FALL_RADIUS, 0.0, Vector3.ZERO)
	boss_moon_rising.emit(GameConfig.MOON_WINDUP)
	boss_windup_started.emit(WindupType.MOON_RISE, GameConfig.MOON_WINDUP, windup_range)

func _moon_impact() -> void:
	moon_phase = "impact"
	_stage_timer = GameConfig.MOON_IMPACT_TIME
	moon_rising = false
	moon_windup_left = 0.0
	moon_progress = 1.0
	is_windup = false
	windup_left = 0.0
	windup_progress = 1.0
	_clear_telegraph()
	_moon_judged = true
	boss_attack_released.emit(WindupType.MOON_RISE)
	moon_slam_count += 1
	var dmg: int = _compute_moon_damage()
	var knock: Vector3 = _moon_knock_dir()
	if dmg > 0:
		boss_hit_player.emit(dmg, knock, "moon")
	boss_moon_slammed.emit(dmg)

func _begin_moon_output() -> void:
	moon_phase = "recover"
	_stage_timer = GameConfig.MOON_OUTPUT_WINDOW
	global_position = GameConfig.BOSS_ARENA_POS
	velocity = Vector3.ZERO
	vulnerable = true
	moon_progress = 0.0
	moon_windup_left = 0.0

func _moon_return_roof() -> void:
	global_position = GameConfig.BOSS_ROOF_POS
	velocity = Vector3.ZERO
	vulnerable = false
	moon_phase = "idle"
	_stage_timer = GameConfig.MOON_LOOP_PAUSE
	moon_rising = false
	moon_windup_left = 0.0
	moon_progress = 0.0
	windup_type = WindupType.NONE
	windup_name = "NONE"
	windup_total = 0.0
	windup_left = 0.0
	windup_progress = 0.0
	is_windup = false

func _compute_moon_damage() -> int:
	if _target == null or not is_instance_valid(_target):
		return 0
	# 高度带 slam：只砸地面/0–0.36 m 的相对高度；站房梁或跳离地面即不扣血
	if not _height_ok_from("slam", 0.0):
		return 0
	var p: Vector3 = _target.global_position
	# 房梁是躲月砸的高台：站在房梁顶（高度够）即安全，不被落点半径扫到
	var half_x: float = GameConfig.BEAM_SIZE.x * 0.5
	var half_z: float = GameConfig.BEAM_SIZE.z * 0.5
	var dx: float = absf(p.x - GameConfig.BEAM_POS.x)
	var dz: float = absf(p.z - GameConfig.BEAM_POS.z)
	var on_beam: bool = dx <= half_x + GameConfig.MOON_SAFE_Y_TOLERANCE and dz <= half_z + GameConfig.MOON_SAFE_Y_TOLERANCE and p.y >= GameConfig.BEAM_TOP_Y - GameConfig.MOON_SAFE_Y_TOLERANCE
	if on_beam:
		return 0
	# 砸地判定只看落点半径（落点已避开祠堂屋顶/房梁）
	var dist: float = Vector2(p.x - GameConfig.MOON_FALL_POS.x, p.z - GameConfig.MOON_FALL_POS.z).length()
	if dist <= GameConfig.MOON_FALL_RADIUS:
		return GameConfig.MOON_DAMAGE
	if dist <= GameConfig.MOON_FALL_RADIUS + GameConfig.MOON_GRAZE_MARGIN:
		return int(round(float(GameConfig.MOON_DAMAGE) * GameConfig.MOON_GRAZE_MULT))
	return 0

func _height_ok(tag: String) -> bool:
	return _height_ok_from(tag, global_position.y)

func _height_ok_from(tag: String, base_y: float) -> bool:
	if _target == null or not is_instance_valid(_target):
		return false
	if tag == "legacy_all":
		last_height_event = {"tag": tag, "relative_y": 0.0, "min": -99.0, "max": 99.0, "ok": true}
		return true
	var band: Vector2 = GameConfig.HEIGHT_BANDS.get(tag, Vector2(-99.0, 99.0))
	var rel: float = _target.global_position.y - base_y
	var ok: bool = rel >= band.x - 0.0001 and rel <= band.y + 0.0001
	last_height_event = {
		"tag": tag,
		"relative_y": snappedf(rel, 0.0001),
		"min": band.x,
		"max": band.y,
		"ok": ok,
	}
	return ok

func _moon_knock_dir() -> Vector3:
	if _target == null or not is_instance_valid(_target):
		return Vector3(0.0, 0.0, 1.0)
	var p: Vector3 = _target.global_position
	var dir: Vector3 = Vector3(p.x - GameConfig.MOON_FALL_POS.x, 0.0, p.z - GameConfig.MOON_FALL_POS.z)
	if dir.length_squared() < 0.0001:
		return Vector3(0.0, 0.0, 1.0)
	return dir.normalized()

func _start_windup(wtype: int, time: float, range_value: float, arc_cos: float, dmg: int) -> void:
	windup_type = wtype
	windup_name = WINDUP_NAMES[wtype]
	is_windup = true
	windup_total = time
	windup_left = time
	windup_progress = 0.0
	windup_range = range_value
	windup_arc_cos = arc_cos
	windup_damage = dmg
	_stage = "windup"
	boss_windup_started.emit(wtype, time, range_value)

func _cancel_action() -> void:
	is_windup = false
	windup_type = WindupType.NONE
	windup_name = "NONE"
	windup_left = 0.0
	windup_total = 0.0
	windup_progress = 0.0
	windup_range = 0.0
	windup_arc_cos = 0.0
	windup_damage = 0
	_stage = "idle"
	_stage_timer = 0.0
	_dash_left = 0.0
	_dash_total = 0.0
	_hit_done = false
	_clear_telegraph()

func _tick_dash(delta: float) -> void:
	var prev: Vector3 = global_position
	var step_t: float = minf(delta, _dash_left)
	_dash_left = max(0.0, _dash_left - delta)
	var total_dist: float = GameConfig.XI_DASH_DISTANCE if windup_type == WindupType.XI_POUNCE else GameConfig.GRAB_DISTANCE
	if _dash_total > 0.0 and step_t > 0.0:
		global_position += _dash_dir * (total_dist / _dash_total * step_t)
		_clamp_ground()
	_check_dash_hit(prev, global_position)
	if _dash_left <= 0.0:
		_finish_dash()

func _check_dash_hit(seg_a: Vector3, seg_b: Vector3) -> void:
	if _hit_done:
		return
	if windup_type == WindupType.XI_POUNCE:
		if _player_in_lane(seg_a, seg_b, GameConfig.XI_HIT_WIDTH):
			_hit_done = true
			boss_hit_player.emit(GameConfig.XI_DAMAGE, _dash_dir, "xi")
	elif windup_type == WindupType.FACE_GRAB:
		if _player_in_lane(seg_a, seg_b, GameConfig.GRAB_HIT_RADIUS):
			_hit_done = true
			_dash_left = 0.0
			_apply_face_reverse()
			_finish_dash()

func _finish_dash() -> void:
	_clear_telegraph()
	is_windup = false
	windup_left = 0.0
	windup_progress = 1.0
	if windup_type == WindupType.FACE_GRAB:
		_stage = "recover"
		_stage_timer = GameConfig.GRAB_HIT_PAUSE if face_reverse_active else GameConfig.GRAB_MISS_PAUSE
	else:
		_stage = "recover"
		_stage_timer = _recover_time if _recover_time > 0.0 else GameConfig.XI_RECOVER

func _player_in_lane(seg_a: Vector3, seg_b: Vector3, half_width: float, height_tag: String = "legacy_all") -> bool:
	if _target == null or not is_instance_valid(_target):
		return false
	if not _height_ok(height_tag):
		return false
	var p: Vector3 = _target.global_position
	if absf(p.y - seg_a.y) > GameConfig.FACE_HIT_Y_TOLERANCE:
		return false
	var d: float = _dist_xz_point_segment(p, seg_a, seg_b)
	return d <= half_width

func _dist_xz_point_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var abx: float = b.x - a.x
	var abz: float = b.z - a.z
	var len2: float = abx * abx + abz * abz
	var t: float = 0.0
	if len2 > 0.000001:
		t = clampf(((p.x - a.x) * abx + (p.z - a.z) * abz) / len2, 0.0, 1.0)
	var cx: float = a.x + abx * t
	var cz: float = a.z + abz * t
	var dx: float = p.x - cx
	var dz: float = p.z - cz
	return sqrt(dx * dx + dz * dz)

func _area_hit_at(center: Vector3, radius: float, dmg: int, source: String, height_tag: String = "legacy_all") -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if not _height_ok(height_tag):
		return
	var p: Vector3 = _target.global_position
	var dx: float = p.x - center.x
	var dz: float = p.z - center.z
	var d: float = sqrt(dx * dx + dz * dz)
	if d <= radius:
		var knock: Vector3 = Vector3(dx, 0.0, dz)
		if d < 0.05:
			knock = _dash_dir if _dash_dir.length_squared() > 0.01 else Vector3(0.0, 0.0, 1.0)
		boss_hit_player.emit(dmg, knock, source)

func _cone_hit(height_tag: String = "legacy_all") -> void:
	if _target == null or not is_instance_valid(_target):
		return
	if not _height_ok(height_tag):
		return
	var p: Vector3 = _target.global_position
	if absf(p.y - global_position.y) > GameConfig.FACE_HIT_Y_TOLERANCE:
		return
	var dx: float = p.x - global_position.x
	var dz: float = p.z - global_position.z
	var d: float = sqrt(dx * dx + dz * dz)
	if d > GameConfig.AI_RANGE:
		return
	if d < 0.05:
		boss_hit_player.emit(GameConfig.AI_DAMAGE, _dash_dir, "ai")
		return
	var dot: float = (dx * _dash_dir.x + dz * _dash_dir.z) / d
	if dot >= GameConfig.AI_ARC_COS:
		boss_hit_player.emit(GameConfig.AI_DAMAGE, Vector3(dx / d, 0.0, dz / d), "ai")

func _move_toward_target(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var to: Vector3 = _target.global_position - global_position
	to.y = 0.0
	var d: float = to.length()
	if d <= 1.6:
		return
	var step: float = GameConfig.BOSS_MOVE_SPEED * delta
	global_position += (to / d) * minf(step, d - 1.6)
	_clamp_ground()

func _clamp_ground() -> void:
	global_position.x = clampf(global_position.x, GameConfig.BOSS_ARENA_MIN_X, GameConfig.BOSS_ARENA_MAX_X)
	global_position.z = clampf(global_position.z, GameConfig.BOSS_ARENA_MIN_Z, GameConfig.BOSS_ARENA_MAX_Z)
	global_position.y = 0.0

func _lock_dir_to_target() -> void:
	var dir: Vector3 = Vector3(0.0, 0.0, -1.0)
	if _target != null and is_instance_valid(_target):
		dir = _target.global_position - global_position
		dir.y = 0.0
		if dir.length_squared() < 0.0001:
			dir = Vector3(0.0, 0.0, -1.0)
	_dash_dir = dir.normalized()

func _pos_xz(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.0, p.z)

func _target_pos_xz() -> Vector3:
	if _target != null and is_instance_valid(_target):
		return _pos_xz(_target.global_position)
	return _pos_xz(global_position)

func _set_telegraph(kind: String, center: Vector3, radius: float, length: float, dir: Vector3) -> void:
	telegraph_kind = kind
	telegraph_center = center
	telegraph_radius = radius
	telegraph_length = length
	telegraph_dir = dir
	_update_telegraph_visual()

func _clear_telegraph() -> void:
	telegraph_kind = "none"
	telegraph_center = Vector3.ZERO
	telegraph_radius = 0.0
	telegraph_length = 0.0
	telegraph_dir = Vector3.ZERO
	if _tele_circle != null:
		_tele_circle.visible = false
	if _tele_lane != null:
		_tele_lane.visible = false

func _update_telegraph_visual() -> void:
	if _tele_circle == null or _tele_lane == null:
		return
	_tele_circle.visible = false
	_tele_lane.visible = false
	match telegraph_kind:
		"circle", "sector", "summon":
			_tele_circle_mesh.top_radius = maxf(telegraph_radius, 0.1)
			_tele_circle_mesh.bottom_radius = maxf(telegraph_radius, 0.1)
			_tele_circle.global_position = Vector3(telegraph_center.x, 0.03, telegraph_center.z)
			_tele_circle.visible = true
		"lane":
			_tele_lane_mesh.size = Vector3(maxf(telegraph_length, 0.1), 0.02, maxf(telegraph_radius * 2.0, 0.1))
			_tele_lane.global_position = Vector3(telegraph_center.x, 0.03, telegraph_center.z)
			_tele_lane.rotation.y = atan2(-telegraph_dir.z, telegraph_dir.x)
			_tele_lane.visible = true
		"moon":
			_tele_lane_mesh.size = Vector3(maxf(telegraph_length, 0.1), 0.04, maxf(telegraph_radius * 2.0, 0.1))
			_tele_lane.global_position = Vector3(telegraph_center.x, 0.06, telegraph_center.z)
			_tele_lane.rotation.y = atan2(-telegraph_dir.z, telegraph_dir.x)
			_tele_lane.visible = true
		_:
			pass
	if telegraph_kind == "moon" or telegraph_kind == "summon" or telegraph_kind == "sector":
		_tele_mat.albedo_color = Color(GameConfig.TELEGRAPH_COLOR_MOON.r, GameConfig.TELEGRAPH_COLOR_MOON.g, GameConfig.TELEGRAPH_COLOR_MOON.b, 0.36)
	else:
		_tele_mat.albedo_color = Color(GameConfig.TELEGRAPH_COLOR.r, GameConfig.TELEGRAPH_COLOR.g, GameConfig.TELEGRAPH_COLOR.b, 0.42)

func _alive_summon_count() -> int:
	var n: int = 0
	for f in summon_minions:
		if is_instance_valid(f) and not f.dead:
			n += 1
	return n

func _alive_offering_count() -> int:
	var n: int = 0
	for f in _offering_nodes:
		if is_instance_valid(f) and not f.dead:
			n += 1
	return n

func _prune_minions() -> void:
	if not summon_minions.is_empty():
		summon_minions = summon_minions.filter(func(f): return is_instance_valid(f) and not f.dead)
	if not _offering_nodes.is_empty():
		_offering_nodes = _offering_nodes.filter(func(f): return is_instance_valid(f) and not f.dead)

func _refresh_offering_snapshot() -> void:
	offering_minions.clear()
	for f in _offering_nodes:
		if is_instance_valid(f) and not f.dead:
			offering_minions.append({
				"node": f,
				"position": f.global_position,
				"hp": f.hp,
				"progress": f.progress,
			})

func _set_minions_paused(value: bool) -> void:
	for f in summon_minions:
		if is_instance_valid(f):
			f.set_paused(value)
	for f in _offering_nodes:
		if is_instance_valid(f):
			f.set_paused(value)

func _free_minion_list(list: Array) -> void:
	for f in list:
		if is_instance_valid(f):
			f.active = false
			f.dead = true
			f.queue_free()
	list.clear()

func clear_summon_minions() -> void:
	_free_minion_list(summon_minions)

func clear_all_offering_minions() -> void:
	_free_minion_list(_offering_nodes)
	offering_minions.clear()

func _clear_all_minions() -> void:
	clear_summon_minions()
	clear_all_offering_minions()

func _refresh_visual() -> void:
	if not _built:
		return
	var body_color: Color = GameConfig.BOSS_NORMAL_COLOR
	if not activated or sealed or cleared:
		body_color = GameConfig.BOSS_DORMANT_COLOR
	elif flash_timer > 0.0:
		body_color = GameConfig.BOSS_FLASH_COLOR
	elif locked:
		body_color = GameConfig.BOSS_LOCKED_COLOR
	_body_mat.albedo_color = body_color
	if face_index >= 0 and face_index < FACE_COLORS.size():
		_face_mat.albedo_color = FACE_COLORS[face_index]
	elif not activated or sealed or cleared:
		_face_mat.albedo_color = Color(0.14, 0.13, 0.15)
	elif locked:
		_face_mat.albedo_color = GameConfig.BOSS_LOCKED_COLOR.lightened(0.25)
	else:
		_face_mat.albedo_color = Color(0.36, 0.36, 0.40)
	_face_mesh.visible = face_index >= 0 or not sealed
	if activated and not locked and phase < 3:
		var look: Vector3 = _dash_dir
		if _stage == "idle" and _target != null and is_instance_valid(_target):
			var to: Vector3 = _target.global_position - global_position
			to.y = 0.0
			if to.length_squared() > 0.0001:
				look = to.normalized()
		if look.length_squared() > 0.01:
			rotation.y = atan2(-look.x, -look.z)
	_update_presentation_visual()

func _update_presentation_visual() -> void:
	var show_faces: bool = activated and not sealed and not cleared and phase < 3
	for i in range(_face_plates.size()):
		var plate: MeshInstance3D = _face_plates[i]
		var mat: StandardMaterial3D = _face_mats[i]
		plate.visible = show_faces
		if not show_faces:
			continue
		var active_face: bool = (i == face_index) and not locked
		if locked:
			mat.albedo_color = GameConfig.BOSS_LOCKED_COLOR.darkened(0.35)
			mat.emission_energy_multiplier = 0.0
			plate.scale = Vector3.ONE
		elif active_face:
			mat.albedo_color = FACE_COLORS[i]
			mat.emission = FACE_COLORS[i]
			mat.emission_energy_multiplier = 0.85 if not is_windup else 1.4
			plate.scale = Vector3(1.28, 1.28, 1.28)
		else:
			mat.albedo_color = FACE_COLORS[i].darkened(0.62)
			mat.emission_energy_multiplier = 0.0
			plate.scale = Vector3.ONE
	if _seal_rig != null:
		_seal_rig.visible = activated and not sealed and not cleared and phase == 3
	if _moon_mesh != null and _moon_light != null:
		var moon_visible: bool = activated and not sealed and not cleared and not locked and (moon_phase == "ascend" or moon_phase == "rising")
		_moon_mesh.visible = moon_visible
		if moon_visible:
			var y: float = lerp(GameConfig.MOON_RISE_BASE_Y, GameConfig.MOON_RISE_HEIGHT_Y, clampf(moon_progress, 0.0, 1.0))
			_moon_mesh.global_position = Vector3(GameConfig.MOON_FALL_POS.x, y, GameConfig.MOON_FALL_POS.z)
			_moon_mat.emission_energy_multiplier = 0.6 + 1.4 * clampf(moon_progress, 0.0, 1.0)
			_moon_light.global_position = _moon_mesh.global_position + Vector3(0.0, -0.6, 0.0)
			_moon_light.light_energy = 0.8 + 2.2 * clampf(moon_progress, 0.0, 1.0)
		else:
			_moon_light.light_energy = 0.0
	if _offering_line != null:
		var link_from: Vector3 = Vector3.ZERO
		var found: bool = false
		for entry in offering_minions:
			var node = entry.get("node")
			if is_instance_valid(node) and node.active and not node.dead:
				link_from = Vector3(node.global_position.x, node.global_position.y + 0.9, node.global_position.z)
				found = true
				break
		_offering_line.visible = found and activated and not sealed
		if _offering_line.visible:
			var link_to: Vector3 = global_position + Vector3(0.0, 1.5, 0.0)
			var delta_v: Vector3 = link_to - link_from
			var dist: float = delta_v.length()
			_offering_line.global_position = (link_from + link_to) * 0.5
			_offering_line.scale = Vector3(maxf(dist, 0.05), 1.0, 1.0)
			_offering_line.rotation.y = atan2(-delta_v.z, delta_v.x)
			_offering_line_mat.albedo_color.a = 0.55 + 0.35 * absf(sin(float(Time.get_ticks_msec()) * 0.008))
