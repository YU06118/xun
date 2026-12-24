extends Node3D

const GameConfig = preload("res://scripts/GameConfig.gd")
const HudController = preload("res://scripts/HudController.gd")
const PlayerController = preload("res://scripts/PlayerController.gd")
const DummyEnemy = preload("res://scripts/DummyEnemy.gd")

enum Phase {
	TALK_CHEN,
	READ_SIGN,
	FIGHT_DUMMY,
	GO_POOL,
	UNLOCK_JUMP,
	FINISHED,
	DEAD
}

var phase: Phase = Phase.TALK_CHEN
var dialogue_open: bool = false
var dialogue_source: String = ""
var chen_dialogue_step: int = 0
var chen_talk_completed: bool = false
var sign_read_completed: bool = false
var pool_activated: bool = false
var double_jump_toast_shown: bool = false
var platform_end_triggered: bool = false

var player: PlayerController = null
var camera: Camera3D = null
var hud: HudController = null
var dummy: DummyEnemy = null

var pool_mesh: MeshInstance3D = null
var pool_mat: StandardMaterial3D = null
var pool_base_y: float = 0.08
var pool_time: float = 0.0
var pool_fx_timer: float = 0.0
var pool_ripple_ring: MeshInstance3D = null
var pool_ripple_mat: StandardMaterial3D = null

var cam_offset: Vector3 = Vector3.ZERO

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
	env.background_color = Color(0.08, 0.10, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.62)
	env.ambient_light_energy = 0.75
	env_node.environment = env
	add_child(env_node)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	light.light_energy = 1.15
	add_child(light)

func _make_mat(albedo: Color, emission_color: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_color
		m.emission_energy_multiplier = emission_energy
	return m

func _add_box_static(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_y_deg: float = 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees.y = rot_y_deg
	sb.collision_layer = 1
	sb.collision_mask = 1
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
	_add_box_static(self, Vector3(GameConfig.GROUND_SIZE_X, 0.4, GameConfig.GROUND_SIZE_Z), Vector3(0.0, -0.2, 0.0), Color(0.20, 0.24, 0.26))

	var wall_color := Color(0.13, 0.16, 0.18)
	_add_box_static(self, Vector3(0.6, 2.4, GameConfig.GROUND_SIZE_Z), Vector3(-12.0, 1.2, 0.0), wall_color)
	_add_box_static(self, Vector3(0.6, 2.4, GameConfig.GROUND_SIZE_Z), Vector3(12.0, 1.2, 0.0), wall_color)
	_add_box_static(self, Vector3(GameConfig.GROUND_SIZE_X, 2.4, 0.6), Vector3(0.0, 1.2, -8.0), wall_color)
	_add_box_static(self, Vector3(GameConfig.GROUND_SIZE_X, 2.4, 0.6), Vector3(0.0, 1.2, 8.0), wall_color)

	_add_box_static(self, Vector3(1.0, 1.5, 0.18), GameConfig.SIGN_POS + Vector3(0.0, 0.75, 0.0), Color(0.62, 0.48, 0.28), 25.0)

	var npc_root := StaticBody3D.new()
	npc_root.position = GameConfig.NPC_POS
	npc_root.collision_layer = 1
	npc_root.collision_mask = 1
	add_child(npc_root)

	var npc_col := CollisionShape3D.new()
	var npc_cap := CapsuleShape3D.new()
	npc_cap.radius = 0.36
	npc_cap.height = 1.7
	npc_col.shape = npc_cap
	npc_col.position = Vector3(0.0, 0.85, 0.0)
	npc_root.add_child(npc_col)

	var npc_mesh := MeshInstance3D.new()
	var npc_cap_mesh := CapsuleMesh.new()
	npc_cap_mesh.radius = 0.36
	npc_cap_mesh.height = 1.7
	npc_mesh.mesh = npc_cap_mesh
	npc_mesh.position = Vector3(0.0, 0.85, 0.0)
	npc_mesh.material_override = _make_mat(Color(0.16, 0.19, 0.26))
	npc_root.add_child(npc_mesh)

	var npc_head := MeshInstance3D.new()
	var npc_head_mesh := BoxMesh.new()
	npc_head_mesh.size = Vector3(0.42, 0.36, 0.42)
	npc_head.mesh = npc_head_mesh
	npc_head.position = Vector3(0.0, 1.55, 0.0)
	npc_head.material_override = _make_mat(Color(0.55, 0.45, 0.36))
	npc_mesh.add_child(npc_head)

	var pool_root := Node3D.new()
	pool_root.position = GameConfig.POOL_POS
	add_child(pool_root)

	pool_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.5
	cyl.bottom_radius = 1.5
	cyl.height = 0.16
	pool_mesh.mesh = cyl
	pool_base_y = 0.08
	pool_mesh.position = Vector3(0.0, pool_base_y, 0.0)
	pool_mat = _make_mat(Color(0.62, 0.46, 0.12), Color(0.85, 0.62, 0.15), 0.18)
	pool_mesh.material_override = pool_mat
	pool_root.add_child(pool_mesh)

	pool_ripple_ring = MeshInstance3D.new()
	var ring_cyl := CylinderMesh.new()
	ring_cyl.top_radius = 1.55
	ring_cyl.bottom_radius = 1.55
	ring_cyl.height = 0.04
	pool_ripple_ring.mesh = ring_cyl
	pool_ripple_mat = _make_mat(Color(1.0, 0.88, 0.42, 0.85), Color(1.0, 0.8, 0.3), 1.4)
	pool_ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool_ripple_ring.material_override = pool_ripple_mat
	pool_ripple_ring.position = Vector3(0.0, 0.18, 0.0)
	pool_ripple_ring.visible = false
	pool_root.add_child(pool_ripple_ring)

	var pool_area := Area3D.new()
	pool_area.position = Vector3(0.0, 0.25, 0.0)
	pool_area.collision_layer = 0
	pool_area.collision_mask = 2
	pool_area.monitoring = true
	var pool_col := CollisionShape3D.new()
	var pool_shape := CylinderShape3D.new()
	pool_shape.radius = 1.5
	pool_shape.height = 0.5
	pool_col.shape = pool_shape
	pool_area.add_child(pool_col)
	pool_root.add_child(pool_area)

	var platform_root := _add_box_static(
		self,
		GameConfig.PLATFORM_SIZE,
		GameConfig.PLATFORM_POS + Vector3(0.0, GameConfig.PLATFORM_SIZE.y * 0.5, 0.0),
		Color(0.30, 0.36, 0.40)
	)

	var edge_marker := MeshInstance3D.new()
	var edge_mesh := BoxMesh.new()
	edge_mesh.size = Vector3(GameConfig.PLATFORM_SIZE.x - GameConfig.PLATFORM_EDGE_TOLERANCE, 0.04, GameConfig.PLATFORM_SIZE.z - GameConfig.PLATFORM_EDGE_TOLERANCE)
	edge_marker.mesh = edge_mesh
	edge_marker.position = Vector3(0.0, GameConfig.PLATFORM_SIZE.y * 0.5 + 0.02, 0.0)
	edge_marker.material_override = _make_mat(Color(0.42, 0.50, 0.56))
	platform_root.add_child(edge_marker)

	dummy = DummyEnemy.new()
	dummy.position = GameConfig.DUMMY_POS
	dummy.setup()
	add_child(dummy)

func _build_player_and_camera() -> void:
	player = PlayerController.new()
	player.position = GameConfig.SPAWN_POS
	player.setup()
	add_child(player)

	camera = Camera3D.new()
	camera.current = true
	camera.fov = 55.0
	var pitch_rad: float = deg_to_rad(GameConfig.CAM_PITCH_DEG)
	var cam_h: float = sin(pitch_rad) * GameConfig.CAM_DISTANCE
	var cam_back: float = cos(pitch_rad) * GameConfig.CAM_DISTANCE
	cam_offset = Vector3(0.0, cam_h, cam_back)
	camera.position = player.position + cam_offset
	add_child(camera)
	camera.look_at(player.position + Vector3(0.0, GameConfig.CAM_LOOK_HEIGHT, 0.0), Vector3.UP)
	player.camera_ref = camera

func _build_hud() -> void:
	hud = HudController.new()
	add_child(hud)
	hud.set_hp(player.hp, player.max_hp)

func _connect_signals() -> void:
	player.player_hp_changed.connect(_on_player_hp_changed)
	player.player_attacked.connect(_on_player_attacked)
	player.player_died.connect(_on_player_died)
	dummy.dummy_hit_player.connect(_on_dummy_hit_player)
	dummy.dummy_died.connect(_on_dummy_died)

func _set_initial_state() -> void:
	phase = Phase.TALK_CHEN
	dialogue_open = false
	dialogue_source = ""
	chen_dialogue_step = 0
	chen_talk_completed = false
	sign_read_completed = false
	pool_activated = false
	platform_end_triggered = false
	player.controls_locked = false
	player.double_jump_unlocked = false
	hud.set_goal(GameConfig.GOAL_TALK_CHEN)
	hud.set_f_prompt("")
	hud.hide_dialogue()

func _process(delta: float) -> void:
	_update_camera(delta)
	_update_pool_visual(delta)

	if dialogue_open:
		hud.set_f_prompt("")
		return

	if phase == Phase.FINISHED or phase == Phase.DEAD:
		hud.set_f_prompt("")
		return

	_update_interact_prompt()
	_check_platform_finish()

func _update_camera(delta: float) -> void:
	if player == null or camera == null:
		return
	var target_pos: Vector3 = player.global_position + cam_offset
	if target_pos.y < 1.2:
		target_pos.y = 1.2
	var weight: float = 1.0 - exp(-GameConfig.CAM_SMOOTH * delta)
	camera.global_position = camera.global_position.lerp(target_pos, weight)
	var look_target: Vector3 = player.global_position + Vector3(0.0, GameConfig.CAM_LOOK_HEIGHT, 0.0)
	camera.look_at(look_target, Vector3.UP)

func _update_pool_visual(delta: float) -> void:
	pool_time += delta
	pool_mesh.position.y = pool_base_y + sin(pool_time * 2.2) * 0.03
	pool_mesh.rotation.y += delta * 0.25
	var breath: float = 0.5 + 0.5 * sin(pool_time * 2.5)
	pool_mat.emission_energy_multiplier = 0.12 + 0.10 * breath

	if pool_fx_timer > 0.0:
		pool_fx_timer -= delta
		var t: float = clamp(pool_fx_timer / 1.5, 0.0, 1.0)
		pool_ripple_ring.visible = true
		var s: float = lerp(2.0, 0.9, t)
		pool_ripple_ring.scale = Vector3(s, 1.0, s)
		pool_ripple_mat.albedo_color = Color(1.0, 0.88, 0.42, clamp(t, 0.0, 1.0))
		pool_mat.emission_energy_multiplier = 0.25 + 1.35 * t
	else:
		if pool_ripple_ring != null:
			pool_ripple_ring.visible = false

func _dist_xz(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return sqrt(dx * dx + dz * dz)

func _update_interact_prompt() -> void:
	var prompt: String = ""
	if phase == Phase.TALK_CHEN and not chen_talk_completed:
		if _dist_xz(player.global_position, GameConfig.NPC_POS) <= GameConfig.INTERACT_RADIUS_NPC:
			prompt = "按 F 对话"
	elif phase == Phase.READ_SIGN and not sign_read_completed:
		if _dist_xz(player.global_position, GameConfig.SIGN_POS) <= GameConfig.INTERACT_RADIUS_SIGN:
			prompt = "按 F 查看告示牌"
	elif phase == Phase.GO_POOL and not pool_activated:
		if _dist_xz(player.global_position, GameConfig.POOL_POS) <= GameConfig.INTERACT_RADIUS_POOL:
			prompt = "按 F 查看酒糟池"
	hud.set_f_prompt(prompt)

func _check_platform_finish() -> void:
	if phase != Phase.UNLOCK_JUMP or platform_end_triggered:
		return
	var p: Vector3 = player.global_position
	var on_platform_top: bool = player.is_on_floor() and p.y >= GameConfig.PLATFORM_TOP_Y - 0.14
	var in_x: bool = abs(p.x - GameConfig.PLATFORM_POS.x) <= GameConfig.PLATFORM_SIZE.x * 0.5 + GameConfig.PLATFORM_EDGE_TOLERANCE
	var in_z: bool = abs(p.z - GameConfig.PLATFORM_POS.z) <= GameConfig.PLATFORM_SIZE.z * 0.5 + GameConfig.PLATFORM_EDGE_TOLERANCE
	if on_platform_top and in_x and in_z:
		platform_end_triggered = true
		phase = Phase.FINISHED
		player.controls_locked = true
		hud.set_f_prompt("")
		hud.show_toast(GameConfig.PLATFORM_LINE, 2.0)
		hud.show_end_card()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event
		if not ke.pressed or ke.echo:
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

func _try_world_interact() -> void:
	if phase == Phase.TALK_CHEN and not chen_talk_completed:
		if _dist_xz(player.global_position, GameConfig.NPC_POS) <= GameConfig.INTERACT_RADIUS_NPC:
			dialogue_open = true
			dialogue_source = "chen"
			chen_dialogue_step = 0
			player.controls_locked = true
			hud.set_f_prompt("")
			hud.show_dialogue("陈老栓", GameConfig.CHEN_LINE_1)
			hud.show_dialogue_hint("按 F 继续 · Esc 关闭")
	elif phase == Phase.READ_SIGN and not sign_read_completed:
		if _dist_xz(player.global_position, GameConfig.SIGN_POS) <= GameConfig.INTERACT_RADIUS_SIGN:
			dialogue_open = true
			dialogue_source = "sign"
			player.controls_locked = true
			hud.set_f_prompt("")
			hud.show_dialogue("村口告示牌", GameConfig.SIGN_TEXT)
			hud.show_dialogue_hint("按 F 关闭")
	elif phase == Phase.GO_POOL and not pool_activated:
		if _dist_xz(player.global_position, GameConfig.POOL_POS) <= GameConfig.INTERACT_RADIUS_POOL:
			pool_activated = true
			pool_fx_timer = 1.5
			dialogue_open = true
			dialogue_source = "pool"
			player.controls_locked = true
			hud.set_f_prompt("")
			hud.show_dialogue("酒糟池", GameConfig.POOL_LINE)
			hud.show_dialogue_hint("按 F 收起")
			player.double_jump_unlocked = true
			phase = Phase.UNLOCK_JUMP
			hud.set_goal(GameConfig.GOAL_PLATFORM)
			if not double_jump_toast_shown:
				double_jump_toast_shown = true
				hud.show_toast("已解锁二段跳", 2.5)

func _confirm_dialogue_by_f() -> void:
	if dialogue_source == "chen":
		if chen_dialogue_step == 0:
			chen_dialogue_step = 1
			hud.show_dialogue("陈老栓", GameConfig.CHEN_LINE_2)
			hud.show_dialogue_hint("按 F 结束对话 · Esc 关闭")
		else:
			chen_talk_completed = true
			dialogue_open = false
			dialogue_source = ""
			player.controls_locked = false
			hud.hide_dialogue()
			phase = Phase.READ_SIGN
			hud.set_goal(GameConfig.GOAL_READ_SIGN)
	elif dialogue_source == "sign":
		sign_read_completed = true
		dialogue_open = false
		dialogue_source = ""
		player.controls_locked = false
		hud.hide_dialogue()
		phase = Phase.FIGHT_DUMMY
		hud.set_goal(GameConfig.GOAL_FIGHT_DUMMY)
		dummy.activate(player)
	elif dialogue_source == "pool":
		dialogue_open = false
		dialogue_source = ""
		player.controls_locked = false
		hud.hide_dialogue()

func _cancel_dialogue_by_esc() -> void:
	dialogue_open = false
	dialogue_source = ""
	chen_dialogue_step = 0
	player.controls_locked = false
	hud.hide_dialogue()

func _on_player_hp_changed(current_hp: int, max_hp: int) -> void:
	hud.set_hp(current_hp, max_hp)

func _on_player_attacked(origin: Vector3, dir: Vector3) -> void:
	if phase != Phase.FIGHT_DUMMY or dummy == null or dummy.dead:
		return
	var to_dummy: Vector3 = dummy.global_position - origin
	to_dummy.y = 0.0
	var dist: float = to_dummy.length()
	if dist <= GameConfig.ATTACK_RANGE:
		if dist < 0.05 or dir.normalized().dot(to_dummy.normalized()) >= GameConfig.ATTACK_HALF_ANGLE_COS:
			dummy.take_damage(GameConfig.ATTACK_DAMAGE, to_dummy.normalized())

func _on_dummy_hit_player(damage: int, knock_dir: Vector3) -> void:
	if phase != Phase.FIGHT_DUMMY:
		return
	player.take_damage(damage, knock_dir)

func _on_dummy_died() -> void:
	if phase == Phase.FIGHT_DUMMY:
		phase = Phase.GO_POOL
		hud.set_goal(GameConfig.GOAL_GO_POOL)

func _on_player_died() -> void:
	phase = Phase.DEAD
	dialogue_open = false
	player.controls_locked = true
	hud.hide_dialogue()
	hud.set_f_prompt("")
	hud.show_death()
