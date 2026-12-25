extends Node3D

const GameConfig = preload("res://scripts/GameConfig.gd")
const HudController = preload("res://scripts/HudController.gd")
const PlayerController = preload("res://scripts/PlayerController.gd")
const CameraRig = preload("res://scripts/CameraRig.gd")
const BossEnemy = preload("res://scripts/BossEnemy.gd")
const WhiteboxExporter = preload("res://scripts/WhiteboxExporter.gd")

# ============================================================
# VSlice-3D-2 双 Boss 顺序白盒最小闭环
# REACH_STAGE -> FIGHT_A -> TRANSITION(1.2s) -> FIGHT_B -> FINISHED
# 门禁：开局两只 Boss 全部休眠；靠近旧戏台界碑按 F 二次确认才激活 Boss A
# ============================================================

enum Phase { REACH_STAGE, FIGHT_A, TRANSITION, FIGHT_B, FINISHED, DEAD }

signal phase_changed(new_phase: int)
signal transition_started(pause_seconds: float)
signal transition_finished()

var phase: int = Phase.REACH_STAGE
var transition_timer: float = 0.0
var transition_total: float = GameConfig.BOSS_TRANSITION_PAUSE
var dialogue_open: bool = false
var dialogue_source: String = ""

var player: PlayerController = null
var camera_rig: CameraRig = null
var hud: HudController = null
var boss_a: BossEnemy = null
var boss_b: BossEnemy = null
var gate_body: StaticBody3D = null
var last_export_result: Dictionary = {}

func _ready() -> void:
	_build_environment()
	_build_world()
	_build_player_and_camera()
	_build_hud()
	_connect_signals()
	_set_initial_state()

func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.075, 0.085)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.66, 0.68)
	env.ambient_light_energy = 0.82
	env_node.environment = env
	add_child(env_node)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	light.light_energy = 1.25
	add_child(light)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-28.0, 145.0, 0.0)
	fill.light_color = Color(0.62, 0.76, 0.95)
	fill.light_energy = 0.35
	add_child(fill)

func _make_mat(albedo: Color, emission_color: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_color
		m.emission_energy_multiplier = emission_energy
	return m

func _add_box_static(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_y_deg: float = 0.0, layer: int = GameConfig.LAYER_WORLD) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees.y = rot_y_deg
	sb.collision_layer = layer
	sb.collision_mask = GameConfig.LAYER_WORLD
	parent.add_child(sb)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _make_mat(color)
	sb.add_child(mi)

	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	return sb

func _build_world() -> void:
	# 24m×16m 灰/深青灰白盒地板 + 外沿地台
	var apron := MeshInstance3D.new()
	var apron_mesh := BoxMesh.new()
	apron_mesh.size = Vector3(GameConfig.GROUND_SIZE_X * 3.0, 0.4, GameConfig.GROUND_SIZE_Z * 3.0)
	apron.mesh = apron_mesh
	apron.position = Vector3(0.0, -0.6, 0.0)
	apron.material_override = _make_mat(Color(0.10, 0.135, 0.145))
	add_child(apron)

	_add_box_static(self, Vector3(GameConfig.GROUND_SIZE_X, 0.4, GameConfig.GROUND_SIZE_Z), Vector3(0.0, -0.2, 0.0), Color(0.18, 0.235, 0.245), 0.0, GameConfig.CAM_BLOCK_LAYER)

	var wall_color := Color(0.105, 0.135, 0.145)
	_add_box_static(self, Vector3(0.6, 0.5, GameConfig.GROUND_SIZE_Z), Vector3(-12.0, 0.25, 0.0), wall_color)
	_add_box_static(self, Vector3(0.6, 0.5, GameConfig.GROUND_SIZE_Z), Vector3(12.0, 0.25, 0.0), wall_color)
	_add_box_static(self, Vector3(GameConfig.GROUND_SIZE_X, 0.5, 0.6), Vector3(0.0, 0.25, -8.0), wall_color)
	_add_box_static(self, Vector3(GameConfig.GROUND_SIZE_X, 0.5, 0.6), Vector3(0.0, 0.25, 8.0), wall_color)

	# 旧戏台/田埂界碑：保留原位置/碰撞/交互半径，仅做基础可见白盒
	gate_body = _add_box_static(
		self,
		Vector3(0.42, 1.25, 0.42),
		GameConfig.BOSS_POINT_POS + Vector3(0.0, 0.62, 0.0),
		Color(0.58, 0.42, 0.24)
	)
	var gate_cap := MeshInstance3D.new()
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(0.76, 0.16, 0.76)
	gate_cap.name = "GateCap"
	gate_cap.mesh = cap_mesh
	gate_cap.position = Vector3(0.0, 0.70, 0.0)
	gate_cap.material_override = _make_mat(Color(0.78, 0.30, 0.18), Color(0.85, 0.35, 0.18), 0.35)
	gate_body.add_child(gate_cap)

	# Boss A：重砸/横扫型，出生在戏台一侧，开局休眠
	boss_a = BossEnemy.new()
	boss_a.name = "BossA"
	boss_a.position = GameConfig.BOSS_A_SPAWN_POS
	boss_a.setup(BossEnemy.BossKind.A)
	add_child(boss_a)

	# Boss B：突进/连击型，出生在场地另一侧，开局休眠；A 死亡转场结束才激活
	boss_b = BossEnemy.new()
	boss_b.name = "BossB"
	boss_b.position = GameConfig.BOSS_B_SPAWN_POS
	boss_b.setup(BossEnemy.BossKind.B)
	add_child(boss_b)

func _build_player_and_camera() -> void:
	player = PlayerController.new()
	player.position = GameConfig.PLAYER_SPAWN_POS
	player.setup()
	add_child(player)

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	camera_rig.setup(player)
	camera_rig.yaw = GameConfig.ENTRY_CAM_YAW_DEG
	player.camera_rig = camera_rig
	player.camera_ref = camera_rig.camera()

func _build_hud() -> void:
	hud = HudController.new()
	add_child(hud)
	hud.set_hp(player.hp, player.max_hp)

func _connect_signals() -> void:
	player.player_hp_changed.connect(_on_player_hp_changed)
	player.player_attacked.connect(_on_player_attacked)
	player.player_died.connect(_on_player_died)
	for boss_ref in [boss_a, boss_b]:
		boss_ref.boss_hp_changed.connect(_on_boss_hp_changed)
		boss_ref.boss_hit_player.connect(_on_boss_hit_player)
		boss_ref.boss_died.connect(_on_boss_died)

func _set_initial_state() -> void:
	phase = Phase.REACH_STAGE
	dialogue_open = false
	dialogue_source = ""
	transition_timer = 0.0
	transition_total = GameConfig.BOSS_TRANSITION_PAUSE
	player.controls_locked = false
	player.double_jump_unlocked = true
	boss_a.reset_state()
	boss_b.reset_state()
	hud.set_goal(GameConfig.GOAL_START)
	hud.set_f_prompt("")
	hud.hide_dialogue()
	hud.hide_end_card()
	hud.hide_death()
	hud.hide_boss_hp()
	hud.hide_toast()

func _process(delta: float) -> void:
	if dialogue_open:
		hud.set_f_prompt("")
		return

	if phase == Phase.FINISHED or phase == Phase.DEAD:
		hud.set_f_prompt("")
		return

	if phase == Phase.TRANSITION:
		hud.set_f_prompt("")
		transition_timer = max(0.0, transition_timer - delta)
		if transition_timer <= 0.0:
			_activate_boss_b()
		return

	_update_interact_prompt()

func _dist_xz(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return sqrt(dx * dx + dz * dz)

func _update_interact_prompt() -> void:
	var prompt: String = ""
	if phase == Phase.REACH_STAGE:
		if _dist_xz(player.global_position, GameConfig.BOSS_POINT_POS) <= GameConfig.INTERACT_RADIUS_BOSS_POINT:
			prompt = GameConfig.BOSS_POINT_PROMPT
	hud.set_f_prompt(prompt)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event
		if not ke.pressed or ke.echo:
			return
		if ke.keycode == KEY_F10:
			export_ue_snapshot()
			return
		if ke.keycode == KEY_R:
			get_tree().call_deferred("reload_current_scene")
			return
		if ke.keycode == KEY_H:
			hud.toggle_keys()
			return
		if ke.keycode == KEY_ESCAPE:
			if dialogue_open:
				_cancel_dialogue_by_esc()
			else:
				get_tree().quit()
			return
		if ke.keycode == KEY_F:
			if phase == Phase.FINISHED or phase == Phase.DEAD:
				return
			if dialogue_open:
				_confirm_dialogue_by_f()
			else:
				_try_world_interact()

func export_ue_snapshot() -> Dictionary:
	var result: Dictionary = WhiteboxExporter.export_all(self)
	last_export_result = result
	return result

func _try_world_interact() -> void:
	if phase != Phase.REACH_STAGE or dialogue_open:
		return
	if _dist_xz(player.global_position, GameConfig.BOSS_POINT_POS) <= GameConfig.INTERACT_RADIUS_BOSS_POINT:
		dialogue_open = true
		dialogue_source = "boss_point"
		player.controls_locked = true
		hud.set_f_prompt("")
		hud.show_dialogue("旧戏台界碑", GameConfig.BOSS_POINT_LINE)
		hud.show_dialogue_hint("按 F 确认开始 · Esc 关闭")

func _confirm_dialogue_by_f() -> void:
	if dialogue_source == "boss_point":
		dialogue_open = false
		dialogue_source = ""
		player.controls_locked = false
		hud.hide_dialogue()
		if phase == Phase.REACH_STAGE:
			_start_boss_a_fight()

func _cancel_dialogue_by_esc() -> void:
	dialogue_open = false
	dialogue_source = ""
	player.controls_locked = false
	hud.hide_dialogue()

func _start_boss_a_fight() -> void:
	phase = Phase.FIGHT_A
	transition_timer = 0.0
	boss_a.activate(player)
	hud.hide_toast()
	hud.set_goal(GameConfig.GOAL_FIGHT_BOSS_A)
	hud.set_boss_hp(boss_a.display_name, boss_a.hp, boss_a.max_hp)
	hud.show_boss_hp()
	hud.show_toast(GameConfig.BOSS_A_ACTIVATE_LINE, 2.0)
	phase_changed.emit(phase)

func _activate_boss_b() -> void:
	if phase != Phase.TRANSITION:
		return
	transition_timer = 0.0
	boss_b.activate(player)
	phase = Phase.FIGHT_B
	hud.hide_toast()
	hud.set_goal(GameConfig.GOAL_FIGHT_BOSS_B)
	hud.set_boss_hp(boss_b.display_name, boss_b.hp, boss_b.max_hp)
	hud.show_boss_hp()
	hud.show_toast(GameConfig.BOSS_B_ACTIVATE_LINE, 1.8)
	phase_changed.emit(phase)
	transition_finished.emit()

func _on_player_hp_changed(current_hp: int, max_hp: int) -> void:
	hud.set_hp(current_hp, max_hp)

func _on_player_attacked(origin: Vector3, dir: Vector3) -> void:
	if phase == Phase.FIGHT_A and boss_a != null and not boss_a.dead:
		_try_hit_target(boss_a, origin, dir)
	elif phase == Phase.FIGHT_B and boss_b != null and not boss_b.dead:
		_try_hit_target(boss_b, origin, dir)

func _try_hit_target(boss_ref: BossEnemy, origin: Vector3, dir: Vector3) -> void:
	var to_target: Vector3 = boss_ref.global_position - origin
	to_target.y = 0.0
	var dist: float = to_target.length()
	if dist > GameConfig.ATTACK_RANGE:
		return
	if dist < 0.05 or dir.normalized().dot(to_target.normalized()) >= GameConfig.ATTACK_HALF_ANGLE_COS:
		var damage: int = GameConfig.ATTACK_DAMAGE
		var knock: Vector3 = to_target.normalized() if dist > 0.05 else dir.normalized()
		boss_ref.take_damage(damage, knock)

func _on_boss_hp_changed(kind: int, current_hp: int, max_hp: int) -> void:
	if kind == BossEnemy.BossKind.A and phase == Phase.FIGHT_A:
		hud.set_boss_hp(boss_a.display_name, current_hp, max_hp)
	elif kind == BossEnemy.BossKind.B and phase == Phase.FIGHT_B:
		hud.set_boss_hp(boss_b.display_name, current_hp, max_hp)

func _on_boss_hit_player(kind: int, damage: int, knock_dir: Vector3) -> void:
	if kind == BossEnemy.BossKind.A:
		if phase == Phase.FIGHT_A and boss_a != null and boss_a.activated and not boss_a.dead:
			player.take_damage(damage, knock_dir)
	elif kind == BossEnemy.BossKind.B:
		if phase == Phase.FIGHT_B and boss_b != null and boss_b.activated and not boss_b.dead:
			player.take_damage(damage, knock_dir)

func _on_boss_died(kind: int) -> void:
	if kind == BossEnemy.BossKind.A:
		_on_boss_a_died()
	elif kind == BossEnemy.BossKind.B:
		_on_boss_b_died()

func _on_boss_a_died() -> void:
	if phase != Phase.FIGHT_A:
		return
	phase = Phase.TRANSITION
	transition_timer = GameConfig.BOSS_TRANSITION_PAUSE
	transition_total = GameConfig.BOSS_TRANSITION_PAUSE
	player.controls_locked = false
	hud.set_f_prompt("")
	hud.hide_boss_hp()
	hud.set_goal(GameConfig.GOAL_FIGHT_BOSS_B)
	hud.hide_toast()
	hud.show_toast(GameConfig.TRANSITION_TEXT, GameConfig.BOSS_TRANSITION_PAUSE)
	phase_changed.emit(phase)
	transition_started.emit(GameConfig.BOSS_TRANSITION_PAUSE)

func _on_boss_b_died() -> void:
	if phase != Phase.FIGHT_B:
		return
	phase = Phase.FINISHED
	player.controls_locked = true
	hud.set_f_prompt("")
	hud.hide_toast()
	hud.set_goal(GameConfig.GOAL_FINISHED)
	hud.hide_boss_hp()
	hud.show_end_card()
	phase_changed.emit(phase)

func _on_player_died() -> void:
	if phase == Phase.FINISHED or phase == Phase.DEAD:
		return
	phase = Phase.DEAD
	dialogue_open = false
	dialogue_source = ""
	player.controls_locked = true
	hud.hide_dialogue()
	hud.set_f_prompt("")
	hud.hide_toast()
	hud.hide_boss_hp()
	hud.show_death()
	phase_changed.emit(phase)

# --- 供 Hy 表现层读取的公开接口 ---
func get_active_boss() -> BossEnemy:
	if phase == Phase.FIGHT_A:
		return boss_a
	if phase == Phase.FIGHT_B:
		return boss_b
	return null

func get_phase_name() -> String:
	match phase:
		Phase.REACH_STAGE:
			return "REACH_STAGE"
		Phase.FIGHT_A:
			return "FIGHT_A"
		Phase.TRANSITION:
			return "TRANSITION"
		Phase.FIGHT_B:
			return "FIGHT_B"
		Phase.FINISHED:
			return "FINISHED"
		Phase.DEAD:
			return "DEAD"
	return "UNKNOWN"

func get_transition_progress() -> float:
	if phase != Phase.TRANSITION or transition_total <= 0.0:
		return 0.0
	return clamp(1.0 - transition_timer / transition_total, 0.0, 1.0)