extends Node3D

const GameConfig = preload("res://scripts/GameConfig.gd")
const HudController = preload("res://scripts/HudController.gd")
const PlayerController = preload("res://scripts/PlayerController.gd")
const CameraRig = preload("res://scripts/CameraRig.gd")
const BossEnemy = preload("res://scripts/BossEnemy.gd")
const LittleFake = preload("res://scripts/LittleFake.gd")
const RuleSystem = preload("res://scripts/RuleSystem.gd")
const LostSoulEnemy = preload("res://scripts/LostSoulEnemy.gd")
const RulebookController = preload("res://scripts/RulebookController.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")
const PrologueController = preload("res://scripts/PrologueController.gd")
const CharacterSelectController = preload("res://scripts/CharacterSelectController.gd")
const SystemPanelController = preload("res://scripts/SystemPanelController.gd")
const PauseMenuController = preload("res://scripts/PauseMenuController.gd")
const PrologueDummy = preload("res://scripts/PrologueDummy.gd")
const WhiteboxExporter = preload("res://scripts/WhiteboxExporter.gd")
const Chapter1Config = preload("res://scripts/Chapter1Config.gd")
const Chapter1Props = preload("res://scripts/Chapter1Props.gd")
const PropFactory = preload("res://scripts/PropFactory.gd")
const Chapter1Controller = preload("res://scripts/Chapter1Controller.gd")
const MoonPresentation = preload("res://scripts/MoonPresentation.gd")
const RegionPresentation = preload("res://scripts/RegionPresentation.gd")
const CombatSystem = preload("res://scripts/CombatSystem.gd")
const CombatFx = preload("res://scripts/CombatFx.gd")
const JournalController = preload("res://scripts/JournalController.gd")
const TitleController = preload("res://scripts/TitleController.gd")
const RunSave = preload("res://scripts/RunSave.gd")
const CombatPresentation = preload("res://scripts/CombatPresentation.gd")
const WakePresentation = preload("res://scripts/WakePresentation.gd")
const LabelPresentation = preload("res://scripts/LabelPresentation.gd")

enum GamePhase { EXPLORE, FIGHT, FINISHED, DEAD }

const DUTY_TASK_NAMES: Array[String] = ["扫供桌", "添灯油", "摆正红纸人"]
const DUTY_TASK_IDS: Array[String] = ["altar", "lamp", "paper"]
const TOAST_CHEN_DONE: String = "陈老栓：先去看祠堂前的告示牌，再去西边酒糟池"
const TOAST_NOTICE_DONE: String = "记下了：守祠人三件事、忌讳吹灯、压祟句「脸不对，别看」"
const GOAL_FRENZY: String = "祟醒：失控走向长明灯（12 秒）"

signal game_phase_changed(new_phase: int)
signal boss_fight_started()
signal boss_sealed()
signal duty_changed(done: int, total: int, in_role: bool)
signal recovery_changed(pips: int)
signal frenzy_started()
signal frenzy_ended()
signal pressure_verse_used_signal()
signal face_reverse_changed(active: bool)
signal rule_collected(rule_id: String)
signal rule_violation(rule_id: String, reason: String)
signal retribution_mark_stacked(rule_id: String, timer: float)
signal retribution_mark_compressed(remaining: float)
signal retribution_warn_stage(stage: int)
signal lost_soul_started()
signal lost_soul_ended()
signal temple_cleared()
signal rulebook_toggled(open: bool)
signal time_phase_changed(new_time_phase: int)

var phase: int = GamePhase.EXPLORE
var dialogue_open: bool = false
var dialogue_source: String = ""
var dialogue_title_text: String = ""
var dialogue_body_text: String = ""
var dialogue_hint_text: String = ""
var mouse_mode_intended: int = Input.MOUSE_MODE_CAPTURED
var boss: BossEnemy = null
var player: PlayerController = null
var camera_rig: CameraRig = null
var hud: HudController = null
var last_export_result: Dictionary = {}
var rule_system: RuleSystem = null
var rulebook: RulebookController = null
var time_phase: int = GameConfig.TIME_PHASE_DAY
var rulebook_open: bool = false
var retribution_delay_override: float = -1.0
var lost_soul_enemies: Array = []
var lost_soul_summon_count: int = 0
var system_panel = null
var prologue: PrologueController = null
var select_ui: CharacterSelectController = null
var prologue_dummy: PrologueDummy = null
var pause_menu: PauseMenuController = null
var chapter1: Chapter1Controller = null
var master_volume_percent: float = 100.0
var pause_restart_pending: bool = false
var _prologue_smoke: MeshInstance3D = null

var chen_talked: bool = false
var notice_read: bool = false
var pool_checked: bool = false
var recovered_broth_obtained: bool = false
var duty_unlocked: bool = false
var duty_round: int = 0
var duty_tasks_done: int = 0
var duty_task_flags: Array[bool] = [false, false, false]
var in_role: bool = false
var in_role_trigger_count: int = 0
var recovery_pips: int = 0
var frenzy_active: bool = false
var frenzy_timer: float = 0.0
var frenzy_total: float = 0.0
var pressure_verse_unlocked: bool = false
var pressure_verse_used: bool = false
var taboo_settle_count: int = 0
var taboo_pip_gain_count: int = 0
var tipsiness: int = 0
var f_press_consumed: bool = false
var last_hit_target: String = ""
var guide_override_text: String = ""
var guide_override_timer: float = 0.0

var frenzy_return_pos: Vector3 = Vector3.ZERO
var frenzy_auto_walked_to_lamp: bool = false
var frenzy_blow_played: bool = false

var _frenzy_play_timer: float = 0.0
var _last_moon_phase: String = "idle"
var _interact_props: Dictionary = {}
var _beam_mat: StandardMaterial3D = null
var _last_interact_process_frame: int = -1
var _dialogue_seq: int = 0
var _settled_blow_seq: int = -1
var _dialogue_opened_process_frame: int = -1
var _env_node: WorldEnvironment = null
var _env: Environment = null
var _sun_light: DirectionalLight3D = null
var _fill_light: DirectionalLight3D = null
var _pool_glow: OmniLight3D = null
var _pool_surface_mat: StandardMaterial3D = null
var _real_lights: Array[OmniLight3D] = []
var _pool_rim_bodies: Array[StaticBody3D] = []
var _environment_ready: bool = false
var moon_pres = null
var region_pres = null
var label_pres = null
var combat: CombatSystem = null
var combat_fx: CombatFx = null
var journal: JournalController = null
var title_ui: TitleController = null
var window_mode_index: int = 0
var quality_index: int = GameConfig.SETTINGS_DEFAULT_QUALITY
var camera_shake: float = GameConfig.SETTINGS_DEFAULT_SHAKE
var combat_pres = null
var _hidden_props: Array[Node3D] = []
var _last_hidden_level: int = -1
var _last_tipsy_tier: int = -1
var _active_zones: Array[Dictionary] = []
var _active_dots: Array[Dictionary] = []
var hud_stage: int = 0
var _boss_arena_entered: bool = false
var tipsy_changing: bool = false
var tipsy_direction: int = 0
var tipsy_change_seq: int = 0
var tipsy_change_source: String = "none"
var _last_tipsy_seen: int = 0
var _last_tipsy_revision: int = 0

func _ready() -> void:
	rule_system = RuleSystem.new()
	_build_environment()
	_build_world()
	_build_combat_geometry()
	_build_boss_arena()
	_build_player_and_camera()
	_build_hud()
	_build_prologue()
	_build_chapter1()
	_build_pause_menu()
	_build_title()
	_connect_signals()
	_set_initial_state()
	var wake_pres = WakePresentation.new()
	wake_pres.name = "WakePresentation"
	add_child(wake_pres)
	wake_pres.setup(self)
	label_pres = LabelPresentation.new()
	label_pres.name = "LabelPresentation"
	add_child(label_pres)
	label_pres.setup(self)
	_sync_system_hud_visibility()

func _system_hud_bound() -> bool:
	if prologue == null:
		return false
	return bool(prologue.pool_bound) or (bool(prologue.confirmed) and bool(prologue.mainline_started) and not prologue.applied.is_empty())

func _sync_system_hud_visibility() -> void:
	if hud == null or prologue == null:
		return
	var bound: bool = _system_hud_bound()
	hud.set_bind_narrator_active(bound or bool(prologue.binding_active))
	hud.set_system_hud_enabled(bound)
	hud_stage = _compute_hud_stage()
	hud.apply_hud_stage(hud_stage)
	hud.set_guide_text(_guide_text())
	if prologue._name_label != null and is_instance_valid(prologue._name_label):
		prologue._name_label.visible = bound and bool(prologue.confirmed)

func _compute_hud_stage() -> int:
	if not _system_hud_bound():
		return GameConfig.HUD_STAGE_0
	if phase == GamePhase.FIGHT or frenzy_active:
		return GameConfig.HUD_STAGE_4
	if rule_system != null and (rule_system.mark_layers > 0 or rule_system.lost_soul_active):
		return GameConfig.HUD_STAGE_4
	if prologue != null and prologue.mainline_started and (duty_unlocked or recovered_broth_obtained or in_role):
		return GameConfig.HUD_STAGE_3
	return GameConfig.HUD_STAGE_2

func _guide_text() -> String:
	if guide_override_timer > 0.0 and guide_override_text != "":
		return guide_override_text
	if prologue == null or bool(prologue.pool_bound):
		return ""
	if prologue.phase_name() == "PROLOGUE_WAKE":
		return "引导：慢走，向光亮处走（动作尚未解锁）"
	if prologue.phase_name() == "PROLOGUE_INTRO":
		return "引导：F / Space 翻页，走进井边光亮处"
	if prologue.binding_active:
		return "引导：听菸劇把话说完"
	return "引导：" + str(prologue.task_text)

func _build_environment() -> void:
	_env_node = WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = GameConfig.DAY_BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = GameConfig.DAY_AMBIENT_COLOR
	_env.ambient_light_energy = GameConfig.DAY_AMBIENT_ENERGY
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = GameConfig.DAY_FOG_COLOR
	_env.fog_light_energy = 0.85
	_env.fog_density = 0.0
	_env.fog_depth_begin = GameConfig.FOG_DEPTH_BEGIN
	_env.fog_depth_end = GameConfig.FOG_DEPTH_END
	_env.fog_depth_curve = 1.0
	_env.fog_aerial_perspective = 0.0
	_env.fog_sky_affect = 0.0
	_env.glow_enabled = true
	_env.glow_intensity = GameConfig.GLOW_INTENSITY
	_env.glow_strength = GameConfig.GLOW_STRENGTH
	_env.glow_bloom = GameConfig.GLOW_BLOOM
	_env.glow_blend_mode = GameConfig.GLOW_BLEND_MODE
	_env.glow_hdr_threshold = GameConfig.GLOW_HDR_THRESHOLD
	_env.glow_hdr_scale = 2.0
	_env_node.environment = _env
	add_child(_env_node)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "MoonSunLight"
	_sun_light.rotation_degrees = Vector3(GameConfig.DAY_SUN_PITCH_DEG, -35.0, 0.0)
	_sun_light.light_energy = GameConfig.DAY_SUN_ENERGY
	_sun_light.shadow_enabled = true
	_sun_light.directional_shadow_max_distance = GameConfig.LIGHT_SHADOW_DISTANCE
	add_child(_sun_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "FillLight"
	_fill_light.rotation_degrees = Vector3(-28.0, 145.0, 0.0)
	_fill_light.light_color = GameConfig.DAY_FILL_COLOR
	_fill_light.light_energy = GameConfig.DAY_FILL_ENERGY
	_fill_light.shadow_enabled = false
	add_child(_fill_light)

	_build_real_lights()
	_environment_ready = true
	_apply_time_phase_visual()

func _build_real_lights() -> void:
	_real_lights.clear()
	for cfg in Chapter1Props.REAL_LIGHTS:
		var light := OmniLight3D.new()
		light.name = str(cfg.get("node_name", "RealLight_" + str(cfg.get("id", ""))))
		light.position = cfg.get("pos", Vector3.ZERO)
		light.light_color = cfg.get("color", Color(1.0, 0.7, 0.4))
		light.light_energy = float(cfg.get("energy", 0.8))
		light.omni_range = float(cfg.get("range", 8.0))
		light.omni_attenuation = 1.35
		light.shadow_enabled = bool(cfg.get("shadow", false))
		add_child(light)
		_real_lights.append(light)
		if str(cfg.get("id", "")) == "pool_glow":
			_pool_glow = light

func _apply_time_phase_visual() -> void:
	if _env == null:
		return
	var night: bool = time_phase == GameConfig.TIME_PHASE_NIGHT
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = GameConfig.FOG_DEPTH_BEGIN
	_env.fog_depth_end = GameConfig.FOG_DEPTH_END
	_env.fog_depth_curve = 1.0
	_env.fog_aerial_perspective = 0.0
	_env.fog_sky_affect = 0.0
	_env.glow_enabled = true
	_env.glow_intensity = GameConfig.GLOW_INTENSITY
	_env.glow_strength = GameConfig.GLOW_STRENGTH
	_env.glow_bloom = GameConfig.GLOW_BLOOM
	_env.glow_hdr_threshold = GameConfig.GLOW_HDR_THRESHOLD
	if night:
		_env.background_color = GameConfig.NIGHT_BG_COLOR
		_env.fog_light_color = GameConfig.NIGHT_FOG_COLOR
		_env.fog_light_energy = 0.95
		_env.ambient_light_color = GameConfig.NIGHT_AMBIENT_COLOR
		_env.ambient_light_energy = GameConfig.NIGHT_AMBIENT_ENERGY
		if _sun_light != null:
			_sun_light.rotation_degrees = Vector3(GameConfig.NIGHT_MOON_PITCH_DEG, -35.0, 0.0)
			_sun_light.light_color = GameConfig.NIGHT_MOON_COLOR
			_sun_light.light_energy = GameConfig.NIGHT_MOON_ENERGY
			_sun_light.shadow_enabled = true
			_sun_light.directional_shadow_max_distance = GameConfig.LIGHT_SHADOW_DISTANCE
		if _fill_light != null:
			_fill_light.light_color = GameConfig.NIGHT_FILL_COLOR
			_fill_light.light_energy = GameConfig.NIGHT_FILL_ENERGY
	else:
		_env.background_color = GameConfig.DAY_BG_COLOR
		_env.fog_light_color = GameConfig.DAY_FOG_COLOR
		_env.fog_light_energy = 0.85
		_env.ambient_light_color = GameConfig.DAY_AMBIENT_COLOR
		_env.ambient_light_energy = GameConfig.DAY_AMBIENT_ENERGY
		if _sun_light != null:
			_sun_light.rotation_degrees = Vector3(GameConfig.DAY_SUN_PITCH_DEG, -35.0, 0.0)
			_sun_light.light_color = GameConfig.DAY_SUN_COLOR
			_sun_light.light_energy = GameConfig.DAY_SUN_ENERGY
			_sun_light.shadow_enabled = true
			_sun_light.directional_shadow_max_distance = GameConfig.LIGHT_SHADOW_DISTANCE
		if _fill_light != null:
			_fill_light.light_color = GameConfig.DAY_FILL_COLOR
			_fill_light.light_energy = GameConfig.DAY_FILL_ENERGY
	for pid in ["bell", "temple", "fake"]:
		var prop: Node3D = _interact_props.get(pid)
		if prop == null:
			continue
		var idx: int = 2 if pid == "temple" else 1
		if prop.get_child_count() <= idx:
			continue
		var mi: MeshInstance3D = prop.get_child(idx) as MeshInstance3D
		if mi == null or not (mi.material_override is StandardMaterial3D):
			continue
		var mat: StandardMaterial3D = mi.material_override
		mat.emission_enabled = true
		if night:
			mat.emission = Color(0.95, 0.20, 0.16)
			mat.emission_energy_multiplier = 0.85
		else:
			mat.emission = Color(1.0, 0.66, 0.24)
			mat.emission_energy_multiplier = 0.0 if pid == "temple" else 0.25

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

func _add_prop(id: String, _pos: Vector3 = Vector3.ZERO, _parts: Array = []) -> Node3D:
	var cfg: Dictionary = Chapter1Props.get_prop(id)
	if cfg.is_empty():
		push_error("Chapter1Props missing id: " + id)
		return null
	var root: Node3D = PropFactory.build(self, cfg, "Interact_" + id)
	_interact_props[id] = root
	return root

func _build_ground_with_pool_hole() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "Ground"
	ground_body.position = Vector3(0.0, -0.2, 0.0)
	ground_body.collision_layer = GameConfig.CAM_BLOCK_LAYER
	ground_body.collision_mask = GameConfig.LAYER_WORLD
	add_child(ground_body)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(GameConfig.GROUND_SIZE_X, 0.4, GameConfig.GROUND_SIZE_Z)
	cs.shape = shape
	ground_body.add_child(cs)
	var half_x: float = GameConfig.GROUND_SIZE_X * 0.5
	var half_z: float = GameConfig.GROUND_SIZE_Z * 0.5
	var hx: float = Chapter1Props.POOL_HOLE_HALF
	var cx: float = GameConfig.POOL_POS.x
	var cz: float = GameConfig.POOL_POS.z
	var ground_color := Color(0.18, 0.235, 0.245)
	var slabs: Array = [
		[Vector3(GameConfig.GROUND_SIZE_X, 0.12, half_z - (cz + hx)), Vector3(0.0, -0.06, (cz + hx + half_z) * 0.5)],
		[Vector3(GameConfig.GROUND_SIZE_X, 0.12, (cz - hx) + half_z), Vector3(0.0, -0.06, (cz - hx - half_z) * 0.5)],
		[Vector3((cx - hx) + half_x, 0.12, hx * 2.0), Vector3((cx - hx - half_x) * 0.5, -0.06, cz)],
		[Vector3(half_x - (cx + hx), 0.12, hx * 2.0), Vector3((cx + hx + half_x) * 0.5, -0.06, cz)],
	]
	for i in range(slabs.size()):
		var mi := MeshInstance3D.new()
		mi.name = "GroundSlab_%d" % (i + 1)
		var bm := BoxMesh.new()
		bm.size = slabs[i][0]
		mi.mesh = bm
		mi.position = slabs[i][1]
		mi.material_override = _make_mat(ground_color)
		ground_body.add_child(mi)

func _build_pool() -> void:
	var center: Vector3 = GameConfig.POOL_POS
	var pool_root := Node3D.new()
	pool_root.name = "PoolShell"
	pool_root.position = center
	add_child(pool_root)
	var rim_color := Color(0.34, 0.31, 0.27)
	for seg in Chapter1Props.pool_rim_segments():
		var sb := StaticBody3D.new()
		sb.name = "PoolRimSegment_%d" % int(seg["index"])
		sb.position = Vector3(seg["pos"]) - center
		sb.rotation_degrees.y = float(seg["rot_y_deg"])
		sb.collision_layer = GameConfig.LAYER_WORLD
		sb.collision_mask = GameConfig.LAYER_WORLD
		sb.set_meta("standable", true)
		pool_root.add_child(sb)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = seg["size"]
		mi.mesh = bm
		mi.material_override = _make_mat(rim_color)
		sb.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = seg["size"]
		cs.shape = bs
		sb.add_child(cs)
		_pool_rim_bodies.append(sb)
	var basin := MeshInstance3D.new()
	basin.name = "PoolBasinWall"
	var basin_mesh := CylinderMesh.new()
	basin_mesh.top_radius = 1.45
	basin_mesh.bottom_radius = 1.30
	basin_mesh.height = 0.38
	basin_mesh.radial_segments = 16
	basin.mesh = basin_mesh
	basin.position = Vector3(0.0, -0.16, 0.0)
	basin.material_override = _make_mat(Color(0.11, 0.10, 0.10))
	pool_root.add_child(basin)
	var surface := MeshInstance3D.new()
	surface.name = "PoolSurface"
	var disc := CylinderMesh.new()
	disc.top_radius = 1.42
	disc.bottom_radius = 1.38
	disc.height = 0.04
	disc.radial_segments = 24
	surface.mesh = disc
	surface.position = Vector3(0.0, Chapter1Props.POOL_SURFACE_Y - 0.02, 0.0)
	if _pool_surface_mat == null:
		_pool_surface_mat = PropFactory.make_material(Color(0.17, 0.26, 0.28), Color(0.95, 0.55, 0.18), 0.35, 1.0)
	surface.material_override = _pool_surface_mat
	surface.set_meta("material_slot", Chapter1Props.POOL_SURFACE_MATERIAL_SLOT)
	pool_root.add_child(surface)

func _build_boundary_disguise() -> void:
	var root := Node3D.new()
	root.name = "BoundaryDisguise"
	add_child(root)
	for side_cfg in Chapter1Props.boundary_summary():
		var side_root := Node3D.new()
		side_root.name = "Boundary_" + str(side_cfg["side"])
		root.add_child(side_root)
		var collider := StaticBody3D.new()
		collider.name = "BoundaryCollider_" + str(side_cfg["side"])
		collider.position = side_cfg["collision_center"]
		collider.collision_layer = int(side_cfg["collision_layer"])
		collider.collision_mask = GameConfig.LAYER_WORLD
		side_root.add_child(collider)
		var ccs := CollisionShape3D.new()
		var cbs := BoxShape3D.new()
		cbs.size = side_cfg["collision_size"]
		ccs.shape = cbs
		collider.add_child(ccs)
		var n: int = int(side_cfg["segments"])
		var seg_len: float = float(side_cfg["length"]) / float(n)
		var heights: Array = side_cfg["heights"]
		var color: Color = side_cfg["color"]
		var alpha: float = float(side_cfg["alpha"])
		var fixed: float = float(side_cfg["fixed"])
		var axis_z: bool = str(side_cfg["axis"]) == "z"
		var mat := PropFactory.make_material(color, Color.BLACK, 0.0, alpha)
		for i in range(n):
			var h: float = float(heights[i % heights.size()])
			var along: float = -float(side_cfg["length"]) * 0.5 + seg_len * (float(i) + 0.5)
			var mi := MeshInstance3D.new()
			mi.name = "BoundarySeg_%s_%02d" % [str(side_cfg["side"]), i]
			var bm := BoxMesh.new()
			if axis_z:
				bm.size = Vector3(float(side_cfg["collision_thickness"]) * 0.7, h, seg_len * 0.98)
				mi.position = Vector3(fixed, h * 0.5, along)
			else:
				bm.size = Vector3(seg_len * 0.98, h, float(side_cfg["collision_thickness"]) * 0.7)
				mi.position = Vector3(along, h * 0.5, fixed)
			mi.mesh = bm
			mi.material_override = mat
			side_root.add_child(mi)

func _build_hall_shell() -> void:
	var hall_root := Node3D.new()
	hall_root.name = "Hall"
	add_child(hall_root)
	for entry in Chapter1Props.HALL_SHELL:
		var sb := StaticBody3D.new()
		sb.name = str(entry["id"])
		sb.position = entry["pos"]
		sb.collision_layer = int(entry["collision_layer"])
		sb.collision_mask = GameConfig.LAYER_WORLD
		sb.set_meta("cam_block", true)
		sb.set_meta("standable", true)
		hall_root.add_child(sb)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = entry["size"]
		mi.mesh = bm
		mi.material_override = _make_mat(entry["color"])
		sb.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = entry["size"]
		cs.shape = bs
		sb.add_child(cs)
	for beam_cfg in Chapter1Props.HALL_BEAMS:
		var mi := MeshInstance3D.new()
		mi.name = str(beam_cfg["id"])
		var bm := BoxMesh.new()
		bm.size = beam_cfg["size"]
		mi.mesh = bm
		mi.position = beam_cfg["pos"]
		mi.material_override = _make_mat(beam_cfg["color"])
		hall_root.add_child(mi)

func _build_roads() -> void:
	var root := Node3D.new()
	root.name = "Roads"
	add_child(root)
	for road in Chapter1Props.ROADS:
		var pts: Array = road["points"]
		var road_root := Node3D.new()
		road_root.name = str(road["id"])
		root.add_child(road_root)
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var delta: Vector2 = b - a
			var dist: float = delta.length()
			if dist < 0.01:
				continue
			var mi := MeshInstance3D.new()
			mi.name = "%s_seg_%02d" % [str(road["id"]), i]
			var bm := BoxMesh.new()
			bm.size = Vector3(float(road["width"]), 0.025, dist + 0.35)
			mi.mesh = bm
			mi.position = Vector3((a.x + b.x) * 0.5, 0.0125, (a.y + b.y) * 0.5)
			mi.rotation.y = atan2(delta.x, delta.y)
			mi.material_override = _make_mat(road["color"])
			road_root.add_child(mi)

func _build_world() -> void:
	var apron := MeshInstance3D.new()
	apron.name = "Apron"
	var apron_mesh := BoxMesh.new()
	apron_mesh.size = Vector3(GameConfig.GROUND_SIZE_X * 3.0, 0.4, GameConfig.GROUND_SIZE_Z * 3.0)
	apron.mesh = apron_mesh
	apron.position = Vector3(0.0, -0.6, 0.0)
	apron.material_override = _make_mat(Color(0.10, 0.135, 0.145))
	add_child(apron)

	_build_ground_with_pool_hole()
	_build_pool()
	_build_boundary_disguise()
	_build_hall_shell()

	var beam := _add_box_static(self, GameConfig.BEAM_SIZE, GameConfig.BEAM_POS, Color(0.46, 0.32, 0.20), 0.0, GameConfig.CAM_BLOCK_LAYER)
	beam.name = "Beam"
	var beam_mi := beam.get_child(0) as MeshInstance3D
	if beam_mi != null:
		_beam_mat = beam_mi.material_override as StandardMaterial3D

	for main_id in ["chen", "notice", "altar", "lamp", "paper", "blow_lamp", "seal_altar", "temple", "bell", "villager", "fake", "go_out", "call_name", "offering"]:
		_add_prop(main_id)
	for extra_id in ["verify_lantern_gate", "verify_lantern_yard", "verify_lantern_hall", "verify_lantern_temple", "verify_lantern_pool", "verify_scarecrow_yard", "verify_scarecrow_road", "stump_pool_large", "stump_pool_small", "stump_old_tree", "stump_yard", "stump_back_path", "haystack_yard_low", "haystack_yard_high"]:
		_add_prop(extra_id)
	_build_roads()

	boss = BossEnemy.new()
	boss.name = "Boss"
	boss.position = GameConfig.BOSS_SPAWN_POS
	boss.setup()
	add_child(boss)

func _build_combat_geometry() -> void:
	_hidden_props.clear()
	for i in range(GameConfig.HIDDEN_PLACEHOLDER_POSITIONS.size()):
		var pos: Vector3 = GameConfig.HIDDEN_PLACEHOLDER_POSITIONS[i]
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.35, 0.35, 0.35)
		mi.mesh = bm
		mi.position = pos
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.96, 0.80, 0.34, 0.65)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.98, 0.78, 0.30)
		mat.emission_energy_multiplier = 1.2
		mi.material_override = mat
		mi.name = "HiddenPlaceholder_%d" % (i + 1)
		mi.visible = false
		add_child(mi)
		_hidden_props.append(mi)

func _build_boss_arena() -> void:
	var c: Vector3 = GameConfig.BOSS_ARENA_CENTER
	var wall := Color(0.12, 0.11, 0.13)
	var house := Color(0.24, 0.18, 0.17)
	var trim := Color(0.34, 0.26, 0.20)
	_add_named_box("BossArenaFloor", Vector3(40.0, 0.4, 40.0), c + Vector3(0.0, -0.2, 0.0), Color(0.16, 0.15, 0.16), GameConfig.CAM_BLOCK_LAYER)
	_add_named_box("BossArenaWallN", Vector3(40.0, 6.0, 1.0), c + Vector3(0.0, 3.0, 20.0), wall, GameConfig.CAM_BLOCK_LAYER)
	_add_named_box("BossArenaWallW", Vector3(1.0, 6.0, 40.0), c + Vector3(-20.0, 3.0, 0.0), wall, GameConfig.CAM_BLOCK_LAYER)
	_add_named_box("BossArenaWallE", Vector3(1.0, 6.0, 40.0), c + Vector3(20.0, 3.0, 0.0), wall, GameConfig.CAM_BLOCK_LAYER)
	_add_named_box("BossArenaWallS1", Vector3(16.0, 6.0, 1.0), c + Vector3(-12.0, 3.0, -20.0), wall, GameConfig.CAM_BLOCK_LAYER)
	_add_named_box("BossArenaWallS2", Vector3(16.0, 6.0, 1.0), c + Vector3(12.0, 3.0, -20.0), wall, GameConfig.CAM_BLOCK_LAYER)
	# 三面房子（北/东/西），南面留门
	_add_named_box("BossArenaHouseN", Vector3(30.0, 3.6, 4.0), c + Vector3(0.0, 1.8, 16.0), house, GameConfig.CAM_BLOCK_LAYER)
	_add_named_box("BossArenaHouseW", Vector3(4.0, 3.6, 24.0), c + Vector3(-16.0, 1.8, 2.0), house, GameConfig.CAM_BLOCK_LAYER)
	_add_named_box("BossArenaHouseE", Vector3(4.0, 3.6, 24.0), c + Vector3(16.0, 1.8, 2.0), house, GameConfig.CAM_BLOCK_LAYER)
	# 中央高台（1.12 m）与北侧屋檐（2.0 m，可从高台单跳上）
	_add_named_box("BossArenaPlatform", GameConfig.BOSS_PLATFORM_SIZE, GameConfig.BOSS_PLATFORM_POS + Vector3(0.0, GameConfig.BOSS_PLATFORM_SIZE.y * 0.5, 0.0), trim, GameConfig.CAM_BLOCK_LAYER)
	_add_named_box("BossArenaEave", GameConfig.BOSS_EAVE_SIZE, GameConfig.BOSS_EAVE_POS, trim, GameConfig.CAM_BLOCK_LAYER)
	for i in range(4):
		var px: float = -12.0 + float(i) * 8.0
		_add_named_box("BossArenaPillar%d" % (i + 1), Vector3(0.35, 2.2, 0.35), c + Vector3(px, 1.1, 12.5), trim, GameConfig.CAM_BLOCK_LAYER)
	_add_named_box("BossArenaGateL", Vector3(0.5, 3.0, 0.5), c + Vector3(-4.0, 1.5, -20.0), trim, GameConfig.CAM_BLOCK_LAYER)
	_add_named_box("BossArenaGateR", Vector3(0.5, 3.0, 0.5), c + Vector3(4.0, 1.5, -20.0), trim, GameConfig.CAM_BLOCK_LAYER)
	var label := Label3D.new()
	label.name = "BossArenaLabel"
	label.text = "祠堂内院 · 高台/屋檐可躲月砸"
	label.position = c + Vector3(0.0, 2.6, -18.5)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 34
	label.modulate = Color(1.0, 0.86, 0.52)
	add_child(label)

func _add_named_box(id: String, size: Vector3, pos: Vector3, color: Color, layer: int) -> StaticBody3D:
	var body: StaticBody3D = _add_box_static(self, size, pos, color, 0.0, layer)
	body.name = id
	return body

func _build_player_and_camera() -> void:
	combat = CombatSystem.new()
	player = PlayerController.new()
	player.name = "Player"
	player.position = GameConfig.PLAYER_SPAWN_POS
	player.combat = combat
	player.setup()
	add_child(player)

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	camera_rig.setup(player)
	camera_rig.yaw = GameConfig.ENTRY_CAM_YAW_DEG
	player.camera_rig = camera_rig
	player.camera_ref = camera_rig.camera()

	combat_fx = CombatFx.new()
	combat_fx.name = "CombatFx"
	add_child(combat_fx)

func _build_hud() -> void:
	hud = HudController.new()
	hud.name = "Hud"
	add_child(hud)
	hud.set_hp(player.hp, player.max_hp)
	hud.gate_sync_callback = Callable(self, "_sync_system_hud_visibility")
	combat_pres = CombatPresentation.new()
	combat_pres.name = "CombatPresentation"
	hud.add_child(combat_pres)
	combat_pres.setup(hud)
	rulebook = RulebookController.new()
	rulebook.name = "Rulebook"
	add_child(rulebook)
	rulebook.bind_rule_system(rule_system)
	journal = JournalController.new()
	journal.name = "Journal"
	add_child(journal)
	journal.setup(self)

func _build_prologue() -> void:
	prologue = PrologueController.new()
	prologue.name = "Prologue"
	add_child(prologue)
	prologue.setup(self, player, hud, camera_rig)

	select_ui = CharacterSelectController.new()
	select_ui.name = "CharacterSelect"
	add_child(select_ui)
	select_ui.setup(self, player)
	prologue.attach_select(select_ui)

	system_panel = SystemPanelController.new()
	system_panel.name = "SystemPanel"
	add_child(system_panel)
	system_panel.setup(self)

	_add_prop("memory_villager")

	prologue_dummy = PrologueDummy.new()
	prologue_dummy.name = "PrologueDummy"
	prologue_dummy.position = PrologueConfig.PROLOGUE_DUMMY_POS
	prologue_dummy.setup()
	add_child(prologue_dummy)
	prologue.attach_dummy(prologue_dummy)
	prologue_dummy.dummy_hit_player.connect(_on_prologue_dummy_hit_player)
	prologue_dummy.dummy_died.connect(_on_prologue_dummy_died)
	prologue_dummy.dummy_hp_changed.connect(_on_prologue_dummy_hp_changed)

	var gourd := Node3D.new()
	gourd.name = "YanjuGourd"
	gourd.position = GameConfig.POOL_POS + Vector3(0.0, Chapter1Props.POOL_RIM_HEIGHT, 2.0)
	add_child(gourd)
	var gourd_mat := StandardMaterial3D.new()
	gourd_mat.albedo_color = Color(0.62, 0.40, 0.20)
	var gourd_body := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = Vector3(0.26, 0.32, 0.26)
	gourd_body.mesh = gbm
	gourd_body.position = Vector3(0.0, 0.22, 0.0)
	gourd_body.material_override = gourd_mat
	gourd.add_child(gourd_body)
	var neck := MeshInstance3D.new()
	var ncm := CylinderMesh.new()
	ncm.top_radius = 0.07
	ncm.bottom_radius = 0.09
	ncm.height = 0.14
	neck.mesh = ncm
	neck.position = Vector3(0.0, 0.45, 0.0)
	neck.material_override = gourd_mat
	gourd.add_child(neck)
	var puff_mat := StandardMaterial3D.new()
	puff_mat.albedo_color = Color(0.84, 0.88, 0.92, 0.55)
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var puff := MeshInstance3D.new()
	var pbm := BoxMesh.new()
	pbm.size = Vector3(0.22, 0.22, 0.22)
	puff.mesh = pbm
	puff.position = Vector3(0.0, 0.68, 0.0)
	puff.material_override = puff_mat
	puff.visible = false
	gourd.add_child(puff)
	_prologue_smoke = puff

func _build_pause_menu() -> void:
	pause_menu = PauseMenuController.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.setup(self)

func _build_title() -> void:
	title_ui = TitleController.new()
	title_ui.name = "Title"
	add_child(title_ui)
	title_ui.setup(self)

func _build_chapter1() -> void:
	chapter1 = Chapter1Controller.new()
	chapter1.name = "Chapter1"
	add_child(chapter1)
	chapter1.setup(self, player, hud, camera_rig, prologue)
	chapter1.enemy_hit_player.connect(_on_ch1_enemy_hit_player)
	region_pres = RegionPresentation.new()
	region_pres.name = "RegionPresentation"
	add_child(region_pres)
	region_pres.setup()
	moon_pres = MoonPresentation.new()
	moon_pres.name = "MoonPresentation"
	add_child(moon_pres)
	moon_pres.setup(boss)

func open_pause() -> void:
	if pause_menu == null or pause_menu.is_open:
		return
	if get_tree().paused:
		return
	if player != null:
		player.force_release_block()
	if camera_rig != null:
		camera_rig.set_input_locked(true)
	if combat_pres != null:
		combat_pres.set_paused(true)
	pause_menu.open()

func _on_pause_resumed() -> void:
	_refresh_modal_input_lock()
	if combat_pres != null:
		combat_pres.set_paused(false)

func _modal_requires_camera_lock() -> bool:
	if dialogue_open or rulebook_open:
		return true
	if journal != null and journal.is_open:
		return true
	if select_ui != null and select_ui.is_open:
		return true
	if pause_menu != null and pause_menu.is_open:
		return true
	if title_ui != null and title_ui.is_open:
		return true
	if prologue != null and prologue.camera_input_locked:
		return true
	if get_tree().paused:
		return true
	return false

func _refresh_modal_input_lock() -> void:
	var want_lock: bool = _modal_requires_camera_lock()
	if camera_rig != null and camera_rig.input_locked != want_lock:
		camera_rig.set_input_locked(want_lock)
	mouse_mode_intended = Input.MOUSE_MODE_VISIBLE if want_lock else Input.MOUSE_MODE_CAPTURED
	Input.mouse_mode = mouse_mode_intended

func is_paused() -> bool:
	return get_tree().paused

func restart_from_pause(reload: bool = true) -> void:
	restart_run(reload)

func restart_run(reload: bool = true, clear_save: bool = true) -> void:
	pause_restart_pending = true
	if clear_save:
		RunSave.clear()
	get_tree().paused = false
	if pause_menu != null:
		pause_menu.is_open = false
		pause_menu.visible = false
		pause_menu.mouse_mode_intended = Input.MOUSE_MODE_CAPTURED
	if camera_rig != null:
		camera_rig.set_input_locked(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	phase = GamePhase.EXPLORE
	dialogue_open = false
	dialogue_source = ""
	dialogue_title_text = ""
	dialogue_body_text = ""
	dialogue_hint_text = ""
	rulebook_open = false
	if system_panel != null:
		system_panel.close()
	if journal != null:
		journal.close()
	_reset_run_state_for_end(true)
	if combat != null:
		combat.reset()
		player.combat = combat
	if chapter1 != null:
		chapter1.reset_all()
	if prologue != null:
		prologue.wipe_save_for_restart()
		prologue.reset_all()
	if reload:
		get_tree().call_deferred("reload_current_scene")

func quit_from_pause() -> void:
	get_tree().paused = false
	get_tree().quit()

func get_mouse_sensitivity() -> float:
	if camera_rig == null:
		return 1.0
	return camera_rig.sensitivity_mult

func set_mouse_sensitivity(value: float) -> float:
	var v: float = clampf(value, 0.2, 3.0)
	v = snappedf(v, 0.1)
	if camera_rig != null:
		camera_rig.sensitivity_mult = v
	return v

func adjust_mouse_sensitivity(delta: float) -> float:
	return set_mouse_sensitivity(get_mouse_sensitivity() + delta)

func reset_mouse_sensitivity() -> float:
	return set_mouse_sensitivity(1.0)

func set_master_volume_percent(value: float) -> float:
	master_volume_percent = clampf(value, 0.0, 100.0)
	var linear: float = maxf(master_volume_percent / 100.0, 0.0001)
	AudioServer.set_bus_volume_db(0, linear_to_db(linear))
	return master_volume_percent

func get_master_volume_percent() -> float:
	return master_volume_percent

func force_release_block() -> void:
	if player != null:
		player.force_release_block()

func get_settings_state() -> Dictionary:
	return {
		"volume_percent": master_volume_percent,
		"sensitivity": get_mouse_sensitivity(),
		"window_mode_index": window_mode_index,
		"window_mode_name": GameConfig.SETTINGS_WINDOW_MODES[clampi(window_mode_index, 0, 2)],
		"quality_index": quality_index,
		"quality_name": GameConfig.SETTINGS_QUALITY_NAMES[clampi(quality_index, 0, 2)],
		"camera_shake": camera_shake,
		"keys_text": GameConfig.KEYS_TEXT,
		"codex_entry": "M 地图/背包/图鉴",
	}

func cycle_window_mode() -> void:
	window_mode_index = (window_mode_index + 1) % GameConfig.SETTINGS_WINDOW_MODES.size()
	match window_mode_index:
		0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

func cycle_quality() -> void:
	quality_index = (quality_index + 1) % GameConfig.SETTINGS_QUALITY_NAMES.size()
	match quality_index:
		0:
			get_viewport().scaling_3d_scale = 0.75
			Engine.max_fps = 30
		1:
			get_viewport().scaling_3d_scale = 1.0
			Engine.max_fps = 60
		_:
			get_viewport().scaling_3d_scale = 1.0
			Engine.max_fps = 0

func cycle_camera_shake() -> void:
	camera_shake = snappedf(camera_shake + 0.5, 0.1)
	if camera_shake > 2.0:
		camera_shake = 0.0

func has_run_save() -> bool:
	return RunSave.exists()

func save_run() -> bool:
	if phase == GamePhase.FIGHT or phase == GamePhase.DEAD:
		if hud != null:
			hud.show_toast("战斗中不能存档", 1.6)
		return false
	if prologue == null or prologue.applied.is_empty():
		if hud != null:
			hud.show_toast("尚未完成选角，不能存档", 1.6)
		return false
	var payload: Dictionary = {
		"version": GameConfig.SAVE_VERSION_RUN,
		"saved_at": Time.get_datetime_string_from_system(true),
		"selection": prologue.applied.duplicate(true),
		"progress": {
			"mainline_started": prologue.mainline_started,
			"chen_talked": chen_talked,
			"notice_read": notice_read,
			"pool_checked": pool_checked,
			"recovered_broth_obtained": recovered_broth_obtained,
			"duty_unlocked": duty_unlocked,
			"duty_tasks_done": duty_tasks_done,
			"duty_task_flags": duty_task_flags.duplicate(),
			"in_role": in_role,
			"recovery_pips": recovery_pips,
			"pressure_verse_unlocked": pressure_verse_unlocked,
			"time_phase": time_phase,
			"tipsiness": int(round(combat.tipsy)) if combat != null else tipsiness,
		},
		"chapter1": {
			"explored": chapter1.exploration.explored.duplicate(true) if chapter1 != null else {},
			"rewards": chapter1.exploration.rewards.duplicate(true) if chapter1 != null else {},
			"well_unlocked": chapter1.well_unlocked if chapter1 != null else false,
			"brew_ready": chapter1.brew_ready if chapter1 != null else false,
			"straw_king_defeated": chapter1.straw_king_defeated if chapter1 != null else false,
			"groom_defeated": chapter1.groom_defeated if chapter1 != null else false,
			"attack_flat": chapter1.attack_flat if chapter1 != null else 0,
			"ashou_found": chapter1.ashou_found if chapter1 != null else false,
			"truth_told": chapter1.truth_told if chapter1 != null else false,
		},
		"rules": _serialize_rules(),
		"boss": {
			"phase": boss.phase if boss != null else 1,
			"hp": boss.hp if boss != null else GameConfig.BOSS_MAX_HP,
			"sealed": boss.sealed if boss != null else false,
		},
		"player": {
			"hp": player.hp,
			"max_hp": player.max_hp,
			"pos": [player.global_position.x, player.global_position.y, player.global_position.z],
		},
	}
	var ok: bool = RunSave.save_dict(payload)
	if hud != null:
		hud.show_toast("已存档（单槽）" if ok else "存档失败", 1.8)
	return ok

func _serialize_rules() -> Dictionary:
	var out: Dictionary = {"collected": [], "annotations": {}, "triggered": []}
	if rule_system == null:
		return out
	for r in rule_system.rules:
		var id: String = str(r.get("id", ""))
		if bool(r.get("collected", false)):
			out["collected"].append(id)
		out["annotations"][id] = str(r.get("annotation", ""))
		if bool(r.get("triggered", false)):
			out["triggered"].append(id)
	return out

func load_run() -> bool:
	var d: Dictionary = RunSave.load_dict()
	if d.is_empty():
		if hud != null:
			hud.show_toast("没有可读取的存档", 1.6)
		return false
	var selection: Dictionary = d.get("selection", {})
	if selection.is_empty():
		return false
	restart_run(false, false)
	pause_restart_pending = false
	prologue.load_run_character(selection)
	var prog: Dictionary = d.get("progress", {})
	chen_talked = bool(prog.get("chen_talked", false))
	notice_read = bool(prog.get("notice_read", false))
	pool_checked = bool(prog.get("pool_checked", false))
	recovered_broth_obtained = bool(prog.get("recovered_broth_obtained", false))
	duty_unlocked = bool(prog.get("duty_unlocked", false))
	duty_tasks_done = int(prog.get("duty_tasks_done", 0))
	in_role = bool(prog.get("in_role", false))
	recovery_pips = int(prog.get("recovery_pips", 0))
	pressure_verse_unlocked = bool(prog.get("pressure_verse_unlocked", false))
	time_phase = int(prog.get("time_phase", GameConfig.TIME_PHASE_DAY))
	duty_task_flags = [false, false, false]
	var flags: Array = prog.get("duty_task_flags", [])
	for i in range(mini(3, flags.size())):
		duty_task_flags[i] = bool(flags[i])
	if combat != null:
		combat.set_tipsy(int(prog.get("tipsiness", 0)))
	var ch: Dictionary = d.get("chapter1", {})
	if chapter1 != null:
		chapter1.exploration.explored = ch.get("explored", {}).duplicate(true)
		chapter1.exploration.rewards = ch.get("rewards", {}).duplicate(true)
		chapter1.well_unlocked = bool(ch.get("well_unlocked", false))
		chapter1.brew_ready = bool(ch.get("brew_ready", false))
		chapter1.straw_king_defeated = bool(ch.get("straw_king_defeated", false))
		chapter1.groom_defeated = bool(ch.get("groom_defeated", false))
		chapter1.attack_flat = int(ch.get("attack_flat", 0))
		chapter1.ashou_found = bool(ch.get("ashou_found", false))
		chapter1.truth_told = bool(ch.get("truth_told", false))
		chapter1.combat_enabled = false
	var rules: Dictionary = d.get("rules", {})
	var collected_ids: Array = rules.get("collected", [])
	var triggered_ids: Array = rules.get("triggered", [])
	var annotations: Dictionary = rules.get("annotations", {})
	if rule_system != null:
		for r in rule_system.rules:
			var id: String = str(r.get("id", ""))
			r["collected"] = collected_ids.has(id)
			r["triggered"] = triggered_ids.has(id)
			r["annotation"] = str(annotations.get(id, GameConfig.RULEBOOK_ANNOTATIONS[0]))
	var pl: Dictionary = d.get("player", {})
	if player != null:
		player.max_hp = int(pl.get("max_hp", player.max_hp))
		player.hp = clampi(int(pl.get("hp", player.max_hp)), 1, player.max_hp)
		var pos: Array = pl.get("pos", [])
		if pos.size() == 3:
			player.global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
		player.controls_locked = false
		player.actions_enabled = true
		player.move_speed_mult = 1.0
	var bd: Dictionary = d.get("boss", {})
	if boss != null and bool(bd.get("sealed", false)):
		boss.phase = 3
		boss.hp = 0
		boss.seal_hp = 0
		boss.sealed = true
		boss.cleared = true
		boss.vulnerable = false
		phase = GamePhase.FINISHED
		player.controls_locked = true
		hud.set_goal(GameConfig.GOAL_FINISHED)
		hud.show_end_card()
		_sync_system_hud_visibility()
		return true
	hud.set_hp(player.hp, player.max_hp)
	hud.set_duty(duty_tasks_done, GameConfig.DUTY_TASK_COUNT, in_role)
	hud.set_recovery(recovery_pips, in_role)
	_apply_time_phase_visual()
	_refresh_rulebook_view()
	_update_rule_hud()
	_update_goal()
	_sync_system_hud_visibility()
	hud.show_toast("读档成功：回到荒村", 2.0)
	return true

func return_to_title() -> void:
	if pause_menu != null and pause_menu.is_open:
		pause_menu.is_open = false
		pause_menu.visible = false
		get_tree().paused = false
	if journal != null:
		journal.close()
	if title_ui != null:
		title_ui.open()

func open_settings_from_title() -> void:
	if title_ui != null:
		title_ui.close()
	open_pause()
	if pause_menu != null:
		pause_menu._on_settings()

func start_new_run_from_title() -> void:
	if title_ui != null:
		title_ui.close()
	restart_run(true)

func get_pause_hooks() -> Dictionary:
	var menu_hooks: Dictionary = pause_menu.get_hooks() if pause_menu != null else {}
	return {
		"paused": get_tree().paused,
		"pause_open": pause_menu.is_open if pause_menu != null else false,
		"pause_menu": menu_hooks,
		"mouse_sensitivity": get_mouse_sensitivity(),
		"sensitivity_min": 0.2,
		"sensitivity_max": 3.0,
		"sensitivity_step": 0.1,
		"sensitivity_default": 1.0,
		"master_volume_percent": master_volume_percent,
		"master_bus": "Master",
		"pause_restart_pending": pause_restart_pending,
		"settings": get_settings_state(),
		"save": {
			"path": GameConfig.SAVE_PATH_RUN,
			"single_slot": true,
			"exists": RunSave.exists(),
			"active_load_only": true,
		},
		"title": title_ui.get_hooks() if title_ui != null else {},
		"journal": journal.get_hooks() if journal != null else {},
		"callbacks": {
			"continue": "PauseMenuController.resume",
			"restart": "Main.restart_from_pause",
			"quit": "Main.quit_from_pause",
			"sensitivity_minus": "Main.adjust_mouse_sensitivity(-0.1)",
			"sensitivity_plus": "Main.adjust_mouse_sensitivity(+0.1)",
			"sensitivity_reset": "Main.reset_mouse_sensitivity",
			"volume": "Main.set_master_volume_percent",
			"save": "Main.save_run",
			"load": "Main.load_run",
			"title": "Main.return_to_title",
			"window_mode": "Main.cycle_window_mode",
			"quality": "Main.cycle_quality",
			"camera_shake": "Main.cycle_camera_shake",
			"settings": "Main.get_settings_state",
		},
		"freeze": ["player", "boss_ai", "boss_cooldown", "retribution_mark", "frenzy", "transition", "interaction", "camera"],
		"esc_policy": {
			"opening": "skip/advance（不弹暂停）",
			"dialogue": "关闭对话（不推进）",
			"rulebook": "关闭规则簿",
			"selection": "返回上一步/取消确认（不弹暂停）",
			"pause_open": "关闭暂停",
			"finished_or_dead": "沿用原语义（退出）",
			"normal_play": "打开暂停（不退出）",
		},
	}

func _on_prologue_dummy_hit_player(damage: int, knock_dir: Vector3) -> void:
	if player == null:
		return
	if phase == GamePhase.FINISHED or phase == GamePhase.DEAD:
		return
	player.take_damage(damage, knock_dir, false, "dummy", true)

func _on_prologue_dummy_died() -> void:
	if prologue != null:
		prologue.on_dummy_defeated()

func _on_prologue_dummy_hp_changed(current_hp: int, max_hp: int) -> void:
	if hud == null or prologue == null or prologue.mainline_started:
		return
	hud.show_toast("%s HP %d / %d" % [PrologueConfig.PROLOGUE_DUMMY_NAME, current_hp, max_hp], 0.9)

func _connect_signals() -> void:
	player.player_hp_changed.connect(_on_player_hp_changed)
	player.player_attacked.connect(_on_player_attacked)
	player.player_died.connect(_on_player_died)
	player.stamina_insufficient.connect(_on_stamina_insufficient)
	player.block_broken.connect(_on_block_broken)
	player.block_success.connect(_on_block_success)
	player.damage_avoided.connect(_on_damage_avoided)
	player.perfect_dodge.connect(_on_perfect_dodge)
	player.drink_interrupted.connect(_on_drink_interrupted)

	boss.boss_phase_changed.connect(_on_boss_phase_changed)
	boss.boss_hp_changed.connect(_on_boss_hp_changed)
	boss.seal_bar_changed.connect(_on_seal_bar_changed)
	boss.boss_face_changed.connect(_on_boss_face_changed)
	boss.boss_hit_player.connect(_on_boss_hit_player)
	boss.boss_offering_spawned.connect(_on_boss_offering_spawned)
	boss.boss_offering_resolved.connect(_on_boss_offering_resolved)
	boss.boss_face_reverse_applied.connect(_on_boss_face_reverse_applied)
	boss.boss_face_reverse_ended.connect(_on_boss_face_reverse_ended)
	boss.boss_face_lock_started.connect(_on_boss_face_lock_started)
	boss.boss_face_lock_ended.connect(_on_boss_face_lock_ended)
	boss.boss_moon_rising.connect(_on_boss_moon_rising)
	boss.boss_moon_slammed.connect(_on_boss_moon_slammed)
	boss.boss_sealed.connect(_on_boss_sealed)

	rule_system.rule_collected.connect(_on_rs_rule_collected)
	rule_system.annotation_changed.connect(_on_rs_annotation_changed)
	rule_system.violation_triggered.connect(_on_rs_violation_triggered)
	rule_system.mark_stacked.connect(_on_rs_mark_stacked)
	rule_system.mark_compressed.connect(_on_rs_mark_compressed)
	rule_system.warn_stage_changed.connect(_on_rs_warn_stage_changed)
	rule_system.lost_soul_started.connect(_on_rs_lost_soul_started)
	rule_system.lost_soul_ended.connect(_on_rs_lost_soul_ended)
	rule_system.temple_cleared.connect(_on_rs_temple_cleared)
	rule_system.narrator_changed.connect(_on_rs_narrator_changed)

func _set_initial_state() -> void:
	phase = GamePhase.EXPLORE
	dialogue_open = false
	dialogue_source = ""
	dialogue_title_text = ""
	dialogue_body_text = ""
	dialogue_hint_text = ""
	chen_talked = false
	notice_read = false
	pool_checked = false
	recovered_broth_obtained = false
	duty_unlocked = false
	duty_round = 0
	duty_tasks_done = 0
	duty_task_flags = [false, false, false]
	in_role = false
	in_role_trigger_count = 0
	recovery_pips = 0
	frenzy_active = false
	frenzy_timer = 0.0
	frenzy_total = 0.0
	pressure_verse_unlocked = false
	pressure_verse_used = false
	taboo_settle_count = 0
	taboo_pip_gain_count = 0
	tipsiness = 0
	f_press_consumed = false
	last_hit_target = ""
	frenzy_return_pos = Vector3.ZERO
	frenzy_auto_walked_to_lamp = false
	frenzy_blow_played = false
	_frenzy_play_timer = 0.0
	_last_moon_phase = "idle"
	_last_interact_process_frame = -1
	_dialogue_seq = 0
	_settled_blow_seq = -1
	_dialogue_opened_process_frame = -1
	time_phase = GameConfig.TIME_PHASE_DAY
	rulebook_open = false
	retribution_delay_override = -1.0
	lost_soul_summon_count = 0
	_clear_lost_soul_enemies()
	if rule_system != null:
		rule_system.reset_all()
		if retribution_delay_override > 0.0:
			rule_system.set_delay_override(retribution_delay_override)
	if rulebook != null:
		rulebook.reset_state()
		rulebook.bind_rule_system(rule_system)
	_apply_time_phase_visual()
	player.controls_locked = false
	player.double_jump_unlocked = false
	player.hp_floor = 0
	player.auto_walk_active = false
	player.face_reverse_active = false
	player.blocking = false
	player.block_requested = false
	player.block_needs_release = false
	player.block_rearm_cd = 0.0
	player.air_dodge_used = false
	if combat != null:
		combat.reset()
		player.combat = combat
	_active_zones.clear()
	_active_dots.clear()
	if combat_fx != null:
		combat_fx.clear_all()
	_last_hidden_level = -1
	_last_tipsy_tier = -1
	_boss_arena_entered = false
	tipsy_changing = false
	tipsy_direction = 0
	tipsy_change_seq = 0
	tipsy_change_source = "none"
	_last_tipsy_seen = 0
	_last_tipsy_revision = combat.tipsy_revision if combat != null else 0
	hud.set_hp(player.hp, player.max_hp)
	hud.set_goal(GameConfig.GOAL_START)
	hud.set_f_prompt("")
	hud.hide_dialogue()
	hud.hide_end_card()
	hud.hide_death()
	hud.hide_boss_bar()
	hud.hide_toast()
	hud.hide_center_widgets()
	hud.set_duty(0, GameConfig.DUTY_TASK_COUNT, false)
	hud.set_recovery(0, false)
	hud.reset_rule_ui()
	_refresh_rulebook_view()
	_update_rule_hud()
	if chapter1 != null:
		chapter1.reset_all()
	if prologue != null:
		prologue.reset_all()
		prologue.discard_stale_save_on_startup()
		if hud != null and player != null:
			hud.set_hp(player.hp, player.max_hp)
	if system_panel != null:
		system_panel.close()
	if journal != null:
		journal.close()
	if chapter1 != null and prologue != null and prologue.mainline_started and GameConfig.DEBUG_EXPLORATION_FAST_FORWARD:
		chapter1.set_exploration_percent(GameConfig.DEBUG_EXPLORATION_PERCENT)
	_refresh_modal_input_lock()
	_sync_system_hud_visibility()

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if guide_override_timer > 0.0:
		guide_override_timer = maxf(0.0, guide_override_timer - delta)
		if guide_override_timer <= 0.0:
			guide_override_text = ""
	_sync_system_hud_visibility()
	if prologue != null:
		prologue.tick(delta)
	if chapter1 != null:
		var ch1_ready: bool = prologue != null and prologue.mainline_started
		var ch1_combat: bool = ch1_ready and phase == GamePhase.EXPLORE and not dialogue_open and not rulebook_open and not frenzy_active
		chapter1.set_combat_enabled(ch1_combat)
		chapter1.tick(delta)
	if combat != null:
		var combat_active: bool = phase != GamePhase.FINISHED and phase != GamePhase.DEAD and not dialogue_open and not rulebook_open and not frenzy_active and not (prologue != null and prologue.blocks_interaction())
		var info: Dictionary = combat.tick(delta, _in_combat(), combat_active, player)
		var finished_slot: int = int(info.get("drink_finished", -1))
		if finished_slot > 0:
			_finish_drink(finished_slot)
		tipsiness = int(round(combat.tipsy))
		var prev_tipsy: int = _last_tipsy_seen
		var rev_now: int = combat.tipsy_revision
		var delta_tipsy: int = tipsiness - prev_tipsy
		tipsy_changing = rev_now != _last_tipsy_revision or delta_tipsy != 0
		tipsy_direction = signi(delta_tipsy)
		if tipsy_changing:
			tipsy_change_seq += 1
			tipsy_change_source = combat.tipsy_change_source if rev_now != _last_tipsy_revision else ("gain" if delta_tipsy > 0 else "decay")
		_last_tipsy_seen = tipsiness
		_last_tipsy_revision = rev_now
		_update_combat_hud()
		_update_hidden_placeholders()
		_tick_combat_zones(delta)
		_tick_combat_dots(delta)
	if frenzy_active:
		_tick_frenzy(delta)
	if rule_system != null:
		var rules_active: bool = phase == GamePhase.EXPLORE or phase == GamePhase.FIGHT
		rule_system.tick(delta, {"frenzy_active": frenzy_active, "rules_active": rules_active})
	if rulebook != null:
		rulebook.tick(delta)
	_update_explore_prompt()
	_update_fight_hud()
	_update_rule_hud()
	_update_presentation_pulse(delta)
	if _prologue_smoke != null and prologue != null:
		_prologue_smoke.visible = prologue.smoke_puff_active
		_prologue_smoke.position.y = 0.68 + 0.12 * sin(float(Time.get_ticks_msec()) * 0.006)

func _update_presentation_pulse(delta: float) -> void:
	if region_pres != null:
		region_pres.tick(chapter1 != null and chapter1.mainline_started(), player.global_position if player != null else Vector3.ZERO)
	if moon_pres != null:
		moon_pres.tick(delta)
	if _pool_glow != null:
		var brew_hot: bool = chapter1 != null and chapter1.brew_ready and not recovered_broth_obtained
		_pool_glow.light_energy = (1.55 + 0.65 * absf(sin(float(Time.get_ticks_msec()) * 0.006))) if brew_hot else 0.75
		_pool_glow.light_color = Color(1.0, 0.86, 0.38) if brew_hot else Color(0.95, 0.70, 0.28)
		if _pool_surface_mat != null:
			var pulse: float = absf(sin(float(Time.get_ticks_msec()) * 0.006))
			_pool_surface_mat.emission_energy_multiplier = (0.55 + 0.35 * pulse) if brew_hot else (0.30 + 0.14 * pulse)
	if _beam_mat != null:
		var beam_hot: bool = boss != null and boss.moon_rising and not boss.locked and not boss.sealed
		_beam_mat.emission_enabled = true
		_beam_mat.emission = Color(0.95, 0.80, 0.35)
		_beam_mat.emission_energy_multiplier = (0.55 + 0.45 * absf(sin(float(Time.get_ticks_msec()) * 0.008))) if beam_hot else 0.0
	var active_id: String = ""
	if phase == GamePhase.EXPLORE and not dialogue_open and not frenzy_active and duty_unlocked and not in_role:
		var cand_id: String = str(_get_interact_candidate().get("id", ""))
		if DUTY_TASK_IDS.has(cand_id):
			var cand_idx: int = DUTY_TASK_IDS.find(cand_id)
			if not duty_task_flags[cand_idx]:
				active_id = cand_id
	for task_id in ["altar", "lamp", "paper"]:
		var prop: Node3D = _interact_props.get(task_id)
		if prop == null or prop.get_child_count() == 0:
			continue
		var mi := prop.get_child(0) as MeshInstance3D
		if mi == null or not (mi.material_override is StandardMaterial3D):
			continue
		var mat: StandardMaterial3D = mi.material_override
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.78, 0.28)
		mat.emission_energy_multiplier = 0.45 if task_id == active_id else 0.0

func _update_explore_prompt() -> void:
	hud.set_wake_hint("")
	if dialogue_open or frenzy_active or rulebook_open:
		hud.set_f_prompt("")
		return
	if chapter1 != null and chapter1.keeps_interaction_blocked():
		hud.set_f_prompt("")
		return
	if prologue != null and not prologue.mainline_started:
		if prologue.blocks_interaction():
			hud.set_f_prompt("")
		elif prologue.phase_name() == "PROLOGUE_WAKE":
			hud.set_f_prompt("")
			hud.set_wake_hint(PrologueConfig.WAKE_AUTO_HINT)
		else:
			var pc: Dictionary = prologue.get_candidate()
			hud.set_f_prompt(str(pc.get("prompt", "")))
		return
	if phase == GamePhase.EXPLORE:
		var cand: Dictionary = _get_interact_candidate()
		hud.set_f_prompt(str(cand.get("prompt", "")))
	elif phase == GamePhase.FIGHT and boss != null and boss.face_reverse_active:
		hud.set_f_prompt("连按 F 撕掉假脸！%d/%d · 剩余 %.1fs" % [boss.reverse_mash_count, boss.reverse_mash_required, maxf(boss.face_reverse_timer, 0.0)])
	elif phase == GamePhase.FIGHT and not frenzy_active and _near_temple():
		var temple_prompt: String = GameConfig.PROMPT_TEMPLE_NONE
		if rule_system != null:
			if rule_system.lost_soul_active:
				temple_prompt = GameConfig.PROMPT_TEMPLE_BURST
			elif rule_system.can_temple_clear():
				temple_prompt = GameConfig.PROMPT_TEMPLE_CLEAR
		hud.set_f_prompt(temple_prompt)
	else:
		hud.set_f_prompt("")

func _update_fight_hud() -> void:
	if phase != GamePhase.FIGHT or boss == null:
		return
	_update_boss_bar()
	var is_rising: bool = boss.moon_rising and not boss.locked and not boss.sealed
	hud.set_moon_hint(is_rising, boss.moon_windup_left, boss.moon_progress)
	var pressure_text: String = ""
	var pressure_visible: bool = false
	if not boss.sealed and not frenzy_active and not dialogue_open:
		if boss.locked:
			pressure_text = "压祟句生效中：千面假人 %.1fs 不能换脸" % maxf(boss.face_lock_timer, 0.0)
			pressure_visible = true
		elif pressure_verse_unlocked and not pressure_verse_used:
			pressure_text = GameConfig.PROMPT_PRESSURE_VERSE
			pressure_visible = true
	hud.set_pressure_prompt(pressure_text, pressure_visible)
	hud.set_reverse_prompt(boss.face_reverse_active, boss.reverse_mash_count, boss.reverse_mash_required, boss.face_reverse_timer)
	if boss.moon_phase != _last_moon_phase:
		if boss.moon_phase == "recover":
			hud.show_toast(GameConfig.TOAST_MOON_OUTPUT, 1.6)
		_last_moon_phase = boss.moon_phase

func _update_boss_bar() -> void:
	if hud == null or boss == null:
		return
	if boss.phase == 3:
		hud.set_boss_bar(_boss_bar_title(), boss.seal_hp, boss.seal_max, boss.get_seal_ratio(), true)
	else:
		hud.set_boss_bar(_boss_bar_title(), boss.hp, boss.max_hp, boss.get_hp_ratio(), false)

func _boss_bar_title() -> String:
	if boss.phase == 3:
		return "千面假人 · 封禁条"
	if boss.face_label != "":
		return "千面假人 · " + boss.face_label
	return "千面假人 · " + boss.get_phase_name()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke: InputEventKey = event
	if ke.keycode == KEY_F and not ke.pressed:
		f_press_consumed = false
		return
	if not ke.pressed or ke.echo:
		return
	if ke.keycode == KEY_F10:
		export_ue_snapshot()
		return
	if ke.keycode == KEY_R:
		restart_run(true)
		return
	if select_ui != null and select_ui.is_open:
		select_ui.handle_key(ke)
		return
	if prologue != null and prologue.handle_key(ke):
		return
	if rulebook_open:
		if ke.keycode == GameConfig.RULEBOOK_KEY or ke.keycode == GameConfig.RULEBOOK_KEY_ALT or ke.keycode == KEY_ESCAPE:
			_close_rulebook()
			return
		if system_panel != null and system_panel.handle_key(ke):
			return
		return
	if journal != null and journal.is_open:
		journal.handle_key(ke)
		_refresh_modal_input_lock()
		return
	if ke.keycode == KEY_H:
		hud.toggle_keys()
		return
	if ke.keycode == GameConfig.JOURNAL_KEY:
		if journal != null and journal.is_open:
			journal.close()
			_refresh_modal_input_lock()
		elif _system_hud_bound() and phase != GamePhase.FINISHED and phase != GamePhase.DEAD and not dialogue_open and not frenzy_active and not rulebook_open and not (select_ui != null and select_ui.is_open):
			if journal != null:
				journal.open()
				_refresh_modal_input_lock()
		return
	if ke.keycode == KEY_1:
		_try_drink(1)
		return
	if ke.keycode == KEY_2:
		_try_drink(2)
		return
	if ke.keycode == KEY_3:
		_try_drink(3)
		return
	if ke.keycode == KEY_4:
		_try_drink(4)
		return
	if ke.keycode == KEY_Q:
		_try_skill("q")
		return
	if ke.keycode == KEY_E:
		_try_skill("e")
		return
	if ke.keycode == KEY_CTRL:
		_try_skill("ctrl")
		return
	if ke.keycode == KEY_X:
		_try_ultimate()
		return
	if ke.keycode == GameConfig.RULEBOOK_KEY or ke.keycode == GameConfig.RULEBOOK_KEY_ALT:
		if phase != GamePhase.FINISHED and phase != GamePhase.DEAD and not frenzy_active and not dialogue_open and not (select_ui != null and select_ui.is_open) and not (journal != null and journal.is_open):
			_open_rulebook()
		return
	if ke.keycode == KEY_ESCAPE:
		if dialogue_open:
			_cancel_dialogue_by_esc()
			return
		if prologue != null and prologue.binding_active:
			return
		if phase == GamePhase.FINISHED or phase == GamePhase.DEAD:
			get_tree().quit()
			return
		open_pause()
		return
	if phase == GamePhase.FINISHED or phase == GamePhase.DEAD:
		return
	if ke.keycode == KEY_F:
		if dialogue_open:
			if frenzy_active:
				return
			_confirm_dialogue_by_f()
		elif frenzy_active:
			return
		elif phase == GamePhase.EXPLORE:
			_try_world_interact()
		elif phase == GamePhase.FIGHT:
			if boss != null and boss.face_reverse_active:
				boss.mash_face_reverse()
			else:
				_try_fight_temple_interact()
		return
	if ke.keycode == KEY_C:
		if dialogue_open or frenzy_active:
			return
		use_pressure_verse()
		return

func export_ue_snapshot() -> Dictionary:
	var result: Dictionary = WhiteboxExporter.export_all(self)
	last_export_result = result
	return result

func use_pressure_verse() -> bool:
	if phase != GamePhase.FIGHT:
		if phase == GamePhase.EXPLORE:
			hud.show_toast(GameConfig.TOAST_PRESSURE_VERSE_ONLY_FIGHT, 1.6)
		return false
	if dialogue_open or frenzy_active:
		return false
	if not pressure_verse_unlocked:
		hud.show_toast(GameConfig.TOAST_PRESSURE_VERSE_LOCKED, 1.8)
		return false
	if pressure_verse_used:
		hud.show_toast(GameConfig.TOAST_PRESSURE_VERSE_USED, 1.6)
		return false
	if boss == null or not boss.activated or boss.sealed:
		return false
	pressure_verse_used = true
	boss.apply_face_lock(GameConfig.PRESSURE_VERSE_LOCK_TIME)
	_add_recovery_pip("pressure_verse")
	hud.show_toast(GameConfig.TOAST_PRESSURE_VERSE, 2.4)
	_update_fight_hud()
	pressure_verse_used_signal.emit()
	return true

func _dist_xz(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return sqrt(dx * dx + dz * dz)

func _interact_locked() -> bool:
	if f_press_consumed:
		return true
	return _last_interact_process_frame == Engine.get_process_frames()

func _lock_interact() -> void:
	f_press_consumed = true
	_last_interact_process_frame = Engine.get_process_frames()

func _get_interact_candidate() -> Dictionary:
	if phase != GamePhase.EXPLORE or dialogue_open or frenzy_active or rulebook_open:
		return {}
	if journal != null and journal.is_open:
		return {}
	if prologue != null and not prologue.mainline_started:
		return prologue.get_candidate()
	var p: Vector3 = player.global_position
	var best_id: String = ""
	var best_prompt: String = ""
	var best_dist: float = 999.0
	var entries: Array = [
		["chen", GameConfig.CHEN_POS, GameConfig.INTERACT_RADIUS_CHEN, GameConfig.PROMPT_CHEN],
		["notice", GameConfig.NOTICE_POS, GameConfig.INTERACT_RADIUS_NOTICE, GameConfig.PROMPT_NOTICE],
		["pool", GameConfig.POOL_POS, GameConfig.INTERACT_RADIUS_POOL, GameConfig.PROMPT_POOL_DIG if pool_checked else GameConfig.PROMPT_POOL_VIEW],
		["altar", GameConfig.ALTAR_POS, GameConfig.INTERACT_RADIUS_ALTAR, GameConfig.PROMPT_ALTAR],
		["lamp", GameConfig.LAMP_POS, GameConfig.INTERACT_RADIUS_LAMP, GameConfig.PROMPT_LAMP],
		["paper", GameConfig.PAPER_FIGURE_POS, GameConfig.INTERACT_RADIUS_PAPER_FIGURE, GameConfig.PROMPT_PAPER],
		["blow_lamp", GameConfig.BLOW_LAMP_POS, GameConfig.INTERACT_RADIUS_BLOW_LAMP, GameConfig.PROMPT_BLOW_LAMP],
		["seal_altar", GameConfig.SEAL_ALTAR_POS, GameConfig.INTERACT_RADIUS_SEAL_ALTAR, GameConfig.PROMPT_SEAL_ALTAR],
		["temple", GameConfig.LAND_TEMPLE_POS, GameConfig.INTERACT_RADIUS_TEMPLE, GameConfig.PROMPT_TEMPLE_CLEAR],
		["bell", GameConfig.DAY_NIGHT_BELL_POS, GameConfig.INTERACT_RADIUS_RULE_POINT, GameConfig.PROMPT_BELL],
		["villager", GameConfig.RULE_VILLAGER_POS, GameConfig.INTERACT_RADIUS_RULE_POINT, GameConfig.PROMPT_RULE_VILLAGER],
		["fake", GameConfig.RULE_FAKE_POS, GameConfig.INTERACT_RADIUS_RULE_POINT, GameConfig.PROMPT_RULE_FAKE],
		["go_out", GameConfig.RULE_GO_OUT_POS, GameConfig.INTERACT_RADIUS_RULE_POINT, GameConfig.PROMPT_RULE_GO_OUT],
		["call_name", GameConfig.RULE_CALL_NAME_POS, GameConfig.INTERACT_RADIUS_RULE_POINT, GameConfig.PROMPT_RULE_CALL_NAME],
		["offering", GameConfig.RULE_OFFERING_POS, GameConfig.INTERACT_RADIUS_RULE_POINT, GameConfig.PROMPT_RULE_OFFERING],
	]
	for e in entries:
		var d: float = _dist_xz(p, e[1])
		if d <= float(e[2]) and d < best_dist:
			best_dist = d
			best_id = str(e[0])
			best_prompt = str(e[3])
	if chapter1 != null and prologue != null and prologue.mainline_started:
		var c1: Dictionary = chapter1.get_candidate()
		if not c1.is_empty():
			var c1_dist: float = float(c1.get("dist", 999.0))
			if c1_dist < best_dist:
				best_dist = c1_dist
				best_id = str(c1.get("id", ""))
				best_prompt = str(c1.get("prompt", ""))
	if best_id == "pool" and pool_checked and not recovered_broth_obtained and chapter1 != null and not chapter1.brew_ready:
		best_prompt = "按 F 打捞糟魂酿（酒气未聚 · 探索度 %d%%）" % int(chapter1.exploration_percent())
	if pool_checked and recovered_broth_obtained and best_id == "pool":
		best_prompt = "酒糟池（已捞空）"
	if DUTY_TASK_IDS.has(best_id):
		var task_idx: int = DUTY_TASK_IDS.find(best_id)
		if duty_unlocked and in_role:
			best_prompt = "本轮已入戏/已完成（不再加戏份）"
		elif duty_unlocked and duty_task_flags[task_idx]:
			best_prompt = "本轮已完成：" + DUTY_TASK_NAMES[task_idx]
	elif best_id == "blow_lamp":
		if not duty_unlocked:
			best_prompt = "长明灯（未领取守祠人行当，不结算忌讳）"
		elif duty_tasks_done == 0:
			best_prompt = "按 F 吹灯（忌讳：未入戏/已出戏，不加复苏度）"
	elif best_id == "temple":
		if rule_system != null and rule_system.lost_soul_active:
			best_prompt = GameConfig.PROMPT_TEMPLE_BURST
		elif rule_system != null and rule_system.mark_layers > 0:
			best_prompt = GameConfig.PROMPT_TEMPLE_CLEAR
		else:
			best_prompt = GameConfig.PROMPT_TEMPLE_NONE
	elif best_id == "bell":
		best_prompt = GameConfig.PROMPT_BELL + "（当前 %s）" % _time_label()
	return {"id": best_id, "prompt": best_prompt, "dist": best_dist}

func _try_world_interact() -> void:
	if phase != GamePhase.EXPLORE or dialogue_open or frenzy_active or rulebook_open:
		return
	if chapter1 != null and chapter1.keeps_interaction_blocked():
		return
	if _interact_locked():
		return
	if prologue != null and not prologue.mainline_started:
		if prologue.try_interact():
			_lock_interact()
		return
	var cand: Dictionary = _get_interact_candidate()
	var id: String = str(cand.get("id", ""))
	if id == "":
		return
	if chapter1 != null and chapter1.handles_interact_id(id):
		if chapter1.interact(id):
			_lock_interact()
		return
	if id == "altar" and chapter1 != null:
		chapter1.on_shrine_altar_interacted()
	match id:
		"chen":
			if chen_talked and chapter1 != null and chapter1.open_chen_followup():
				_lock_interact()
				return
			_open_dialogue("chen", GameConfig.DIALOGUE_CHEN_TITLE, GameConfig.DIALOGUE_CHEN_TEXT, GameConfig.DIALOGUE_CONFIRM_HINT)
		"notice":
			if not chen_talked:
				hud.show_toast(GameConfig.TOAST_NEED_CHEN, 1.8)
				return
			_open_dialogue("notice", GameConfig.DIALOGUE_NOTICE_TITLE, GameConfig.DIALOGUE_NOTICE_TEXT, GameConfig.DIALOGUE_CONFIRM_HINT)
		"pool":
			if not notice_read:
				hud.show_toast(GameConfig.TOAST_NEED_NOTICE, 1.8)
				return
			if recovered_broth_obtained:
				hud.show_toast(GameConfig.TOAST_POOL_EMPTY, 1.6)
				return
			if not pool_checked:
				_open_dialogue("pool_view", GameConfig.DIALOGUE_POOL_VIEW_TITLE, GameConfig.DIALOGUE_POOL_VIEW_TEXT, GameConfig.DIALOGUE_CONFIRM_HINT)
			else:
				if chapter1 != null and not chapter1.brew_ready:
					hud.show_toast(Chapter1Config.TOAST_BREW_NOT_READY % int(chapter1.exploration_percent()), 2.6)
					return
				_open_dialogue("pool_dig", GameConfig.DIALOGUE_POOL_DIG_TITLE, GameConfig.DIALOGUE_POOL_DIG_TEXT, GameConfig.DIALOGUE_CONFIRM_HINT)
		"altar", "lamp", "paper":
			_do_duty_task(id, true)
		"blow_lamp":
			if not duty_unlocked:
				hud.show_toast(GameConfig.TOAST_TABOO_NOT_UNLOCKED, 2.0)
				return
			_open_dialogue("blow_lamp", GameConfig.DIALOGUE_BLOW_LAMP_TITLE, GameConfig.DIALOGUE_BLOW_LAMP_TEXT, GameConfig.DIALOGUE_BLOW_LAMP_HINT)
		"seal_altar":
			if not recovered_broth_obtained:
				hud.show_toast(GameConfig.TOAST_BROTH_NEEDED, 1.8)
				return
			_open_dialogue("seal_altar", GameConfig.DIALOGUE_SEAL_ALTAR_TITLE, GameConfig.DIALOGUE_SEAL_ALTAR_TEXT, GameConfig.DIALOGUE_SEAL_ALTAR_HINT)
		"temple":
			_do_temple_clear(true)
		"bell":
			_do_toggle_time_phase(true)
		"villager", "fake", "go_out", "call_name", "offering":
			_do_rule_trial(id, true)
		_:
			pass

func open_prologue_dialogue(source: String, title: String, text: String, hint: String) -> void:
	_open_dialogue(source, title, text, hint)

func _open_dialogue(source: String, title: String, text: String, hint: String) -> void:
	_dialogue_seq += 1
	_dialogue_opened_process_frame = Engine.get_process_frames()
	dialogue_open = true
	dialogue_source = source
	dialogue_title_text = title
	dialogue_body_text = text
	dialogue_hint_text = hint
	player.controls_locked = true
	hud.set_f_prompt("")
	hud.show_dialogue(title, text)
	hud.show_dialogue_hint(hint)
	_refresh_modal_input_lock()

func _close_dialogue() -> void:
	dialogue_open = false
	dialogue_source = ""
	hud.hide_dialogue()
	if player != null:
		player.controls_locked = (phase == GamePhase.FINISHED or phase == GamePhase.DEAD)
	_refresh_modal_input_lock()

func _confirm_dialogue_by_f() -> void:
	if not dialogue_open:
		return
	if Engine.get_process_frames() == _dialogue_opened_process_frame:
		return
	if frenzy_active:
		_close_dialogue()
		return
	var source: String = dialogue_source
	if chapter1 != null and chapter1.owns_dialogue(source):
		_close_dialogue()
		if source == "ch1_chen_truth":
			chapter1.on_truth_told()
		else:
			chapter1.on_dialogue_confirmed(source)
		return
	match source:
		"memory_villager":
			_close_dialogue()
			if prologue != null:
				prologue.on_memory_talked()
		"chen":
			_close_dialogue()
			chen_talked = true
			_collect_rule("R1-03")
			_collect_rule("R1-04")
			_update_goal()
			hud.show_toast(TOAST_CHEN_DONE, 2.2)
			if chapter1 != null:
				chapter1.on_chen_talked()
		"notice":
			_close_dialogue()
			notice_read = true
			_collect_rule("R1-01")
			_collect_rule("R1-02")
			_update_goal()
			hud.show_toast(TOAST_NOTICE_DONE, 2.4)
			if chapter1 != null:
				chapter1.on_notice_read()
		"pool_view":
			_close_dialogue()
			pool_checked = true
			_update_goal()
			hud.show_toast(GameConfig.TOAST_POOL_FOUND, 2.0)
			if chapter1 != null:
				chapter1.on_pool_checked()
		"pool_dig":
			_close_dialogue()
			if chapter1 != null and not chapter1.brew_ready:
				hud.show_toast(Chapter1Config.TOAST_BREW_NOT_READY % int(chapter1.exploration_percent()), 2.6)
				return
			recovered_broth_obtained = true
			player.double_jump_unlocked = true
			duty_unlocked = true
			pressure_verse_unlocked = true
			_update_goal()
			hud.show_toast(GameConfig.TOAST_BROTH_OBTAINED, 3.0)
		"blow_lamp":
			var seq: int = _dialogue_seq
			_close_dialogue()
			_settle_taboo(seq)
		"seal_altar":
			_close_dialogue()
			_start_fight()
		_:
			_close_dialogue()

func _cancel_dialogue_by_esc() -> void:
	var handled: bool = false
	if chapter1 != null and chapter1.owns_dialogue(dialogue_source):
		handled = chapter1.on_dialogue_cancelled(dialogue_source)
	_close_dialogue()
	if not handled:
		hud.show_toast(GameConfig.TOAST_ESCAPE_CLOSE, 1.4)

func _time_label() -> String:
	return GameConfig.TIME_LABEL_NIGHT if time_phase == GameConfig.TIME_PHASE_NIGHT else GameConfig.TIME_LABEL_DAY

func _near_temple() -> bool:
	if player == null:
		return false
	return _dist_xz(player.global_position, GameConfig.LAND_TEMPLE_POS) <= GameConfig.INTERACT_RADIUS_TEMPLE

func _rule_ctx() -> Dictionary:
	return {
		"recovery_pips": recovery_pips,
		"frenzy_active": frenzy_active,
		"rules_active": phase == GamePhase.EXPLORE or phase == GamePhase.FIGHT,
	}

func _collect_rule(rule_id: String) -> bool:
	if rule_system == null:
		return false
	var added: bool = rule_system.collect_rule(rule_id)
	if added:
		hud.show_rule_notice(GameConfig.TOAST_RULE_COLLECTED % rule_id, 2.2)
		rule_system.set_narrator(GameConfig.NARRATOR_RULE_COLLECTED % rule_id, "rule_collected", 2.2)
		_refresh_rulebook_view()
		_update_rule_hud()
	return added

func _judge_rule(rule_id: String, reason: String) -> Dictionary:
	if rule_system == null:
		return {"violated": false, "ignored": "no_system"}
	if frenzy_active:
		hud.show_toast(GameConfig.TOAST_RULE_BLOCKED_FRENZY, 1.6)
		return {"violated": false, "ignored": "frenzy"}
	var res: Dictionary = rule_system.judge_rule(rule_id, reason, _rule_ctx())
	if bool(res.get("violated", false)):
		_update_rule_hud()
		_refresh_rulebook_view()
	return res

func _do_rule_trial(action_id: String, from_input: bool = true) -> Dictionary:
	if phase != GamePhase.EXPLORE or dialogue_open or frenzy_active or rulebook_open:
		return {"violated": false, "ignored": "inactive"}
	var res: Dictionary = {"violated": false}
	match action_id:
		"villager":
			if time_phase == GameConfig.TIME_PHASE_DAY:
				res = _judge_rule("R1-01", "day_trust_villager")
			else:
				hud.show_toast(GameConfig.TOAST_RULE_SAFE_NIGHT_VILLAGER, 2.0)
		"fake":
			if time_phase == GameConfig.TIME_PHASE_NIGHT:
				res = _judge_rule("R1-01", "night_trust_fake")
			else:
				hud.show_toast(GameConfig.TOAST_RULE_SAFE_DAY_FAKE, 2.0)
		"go_out":
			if time_phase == GameConfig.TIME_PHASE_NIGHT:
				res = _judge_rule("R1-02", "night_go_out")
			else:
				hud.show_toast(GameConfig.TOAST_RULE_SAFE_DAY_OUT, 2.0)
		"call_name":
			if time_phase == GameConfig.TIME_PHASE_NIGHT:
				res = _judge_rule("R1-02", "night_answer_name")
			else:
				hud.show_toast(GameConfig.TOAST_RULE_SAFE_DAY_CALL, 2.0)
		"offering":
			res = _judge_rule("R1-03", "eat_offering")
		_:
			pass
	if from_input:
		_lock_interact()
	_update_rule_hud()
	return res

func _do_toggle_time_phase(from_input: bool = true) -> bool:
	if phase != GamePhase.EXPLORE or dialogue_open or frenzy_active or rulebook_open:
		return false
	time_phase = GameConfig.TIME_PHASE_NIGHT if time_phase == GameConfig.TIME_PHASE_DAY else GameConfig.TIME_PHASE_DAY
	_apply_time_phase_visual()
	hud.show_toast(GameConfig.TOAST_NIGHT_FALLS if time_phase == GameConfig.TIME_PHASE_NIGHT else GameConfig.TOAST_DAWN, 1.8)
	if from_input:
		_lock_interact()
	_update_rule_hud()
	_refresh_rulebook_view()
	time_phase_changed.emit(time_phase)
	return true

func _do_temple_clear(from_input: bool = true) -> Dictionary:
	if dialogue_open or frenzy_active or rulebook_open:
		return {"cleared": false, "reason": "inactive"}
	if phase != GamePhase.EXPLORE and phase != GamePhase.FIGHT:
		return {"cleared": false, "reason": "inactive"}
	var res: Dictionary = rule_system.clear_mark_at_temple()
	if bool(res.get("cleared", false)):
		hud.show_toast(GameConfig.TOAST_TEMPLE_CLEARED, 2.0)
		temple_cleared.emit()
	elif str(res.get("reason", "")) == "burst_cannot_clear":
		hud.show_toast(GameConfig.TOAST_TEMPLE_BURST, 2.2)
	else:
		hud.show_toast(GameConfig.TOAST_TEMPLE_NONE, 1.6)
	if from_input:
		_lock_interact()
	_update_rule_hud()
	_refresh_rulebook_view()
	return res

func _try_fight_temple_interact() -> void:
	if phase != GamePhase.FIGHT or dialogue_open or frenzy_active or rulebook_open:
		return
	if _interact_locked():
		return
	if _near_temple():
		_do_temple_clear(true)

func _open_rulebook() -> void:
	if not _system_hud_bound():
		guide_override_text = "尚未绑定菸劇"
		guide_override_timer = 1.8
		if hud != null:
			hud.set_guide_text(guide_override_text)
		return
	if rulebook == null or rulebook_open:
		return
	if dialogue_open or frenzy_active or (select_ui != null and select_ui.is_open) or (journal != null and journal.is_open):
		return
	_refresh_rulebook_view()
	rulebook_open = true
	rulebook.open()
	if player != null:
		player.controls_locked = true
	hud.set_f_prompt("")
	_update_rule_hud()
	if prologue != null:
		prologue.on_panel_opened()
	if system_panel != null:
		system_panel.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_modal_input_lock()
	rulebook_toggled.emit(true)

func _close_rulebook() -> void:
	if not rulebook_open and (rulebook == null or not rulebook.is_open):
		return
	rulebook_open = false
	if rulebook != null:
		rulebook.close()
	if system_panel != null:
		system_panel.close()
	if player != null:
		player.controls_locked = (phase == GamePhase.FINISHED or phase == GamePhase.DEAD)
	_update_rule_hud()
	if prologue != null:
		prologue.on_panel_closed()
	_refresh_modal_input_lock()
	rulebook_toggled.emit(false)

func _refresh_rulebook_view() -> void:
	if rulebook == null or rule_system == null:
		return
	var yellow: Array[String] = []
	if phase == GamePhase.EXPLORE or phase == GamePhase.FIGHT:
		if boss == null or not boss.sealed:
			for rid in GameConfig.RULEBOOK_YELLOW_RULE_IDS:
				yellow.append(rid)
	rulebook.set_yellow_rules(yellow)

func _update_rule_hud() -> void:
	if hud == null or rule_system == null:
		return
	hud.set_rule_count(rule_system.get_collected_count(), rule_system.rules.size())
	hud.set_day_night(_time_label())
	var shake: bool = rule_system.warn_stage2_active and rule_system.mark_layers > 0 and not rule_system.lost_soul_active
	hud.set_tipsiness(tipsiness, shake)
	hud.set_retribution_status(rule_system.mark_layers, rule_system.mark_timer, rule_system.warn_stage, rule_system.lost_soul_active, rule_system.lost_soul_timer)
	var strength: float = 0.0
	if rule_system.last_violation_feedback_timer > 0.0:
		strength = maxf(strength, 0.92)
	if rule_system.mark_layers > 0 and not frenzy_active:
		var pulse: float = 0.10 * absf(sin(float(Time.get_ticks_msec()) * 0.008))
		if rule_system.warn_stage >= 3:
			strength = maxf(strength, 0.55 + pulse)
		elif rule_system.warn_stage == 2:
			strength = maxf(strength, 0.42 + pulse)
		elif rule_system.warn_stage == 1:
			strength = maxf(strength, 0.26 + pulse * 0.5)
	if rule_system.lost_soul_active:
		strength = maxf(strength, 0.55 + 0.10 * absf(sin(float(Time.get_ticks_msec()) * 0.008)))
	hud.set_retribution_edge(strength)
	if dialogue_open or rulebook_open or phase == GamePhase.FINISHED or phase == GamePhase.DEAD:
		hud.set_narrator("", "", "")
	elif prologue != null and prologue.narrator_timer > 0.0 and prologue.narrator_text != "":
		hud.set_narrator(prologue.narrator_speaker, prologue.narrator_text, "bind" if prologue.binding_active else "prologue")
	else:
		hud.set_narrator(rule_system.narrator_speaker, rule_system.narrator_line, rule_system.narrator_tag)

func _spawn_lost_soul_enemy(kind: String, pos: Vector3) -> LostSoulEnemy:
	var enemy := LostSoulEnemy.new()
	enemy.name = "LostSoul_%s_%d" % [kind, lost_soul_enemies.size()]
	add_child(enemy)
	var clamped: Vector3 = Vector3(
		clampf(pos.x, -GameConfig.BOUNDARY_X + 0.5, GameConfig.BOUNDARY_X - 0.5),
		0.0,
		clampf(pos.z, -GameConfig.BOUNDARY_Z + 0.5, GameConfig.BOUNDARY_Z - 0.5)
	)
	enemy.setup(kind, player, clamped)
	enemy.hit_player.connect(_on_lost_soul_enemy_hit)
	if kind == "kusang":
		enemy.summon_requested.connect(_on_kusang_summon_requested)
	lost_soul_enemies.append(enemy)
	return enemy

func _spawn_lost_soul_enemies() -> void:
	_clear_lost_soul_enemies()
	if player == null or rule_system == null:
		return
	var origin: Vector3 = player.global_position
	for spec in rule_system.lost_soul_spawn_specs:
		var kind: String = str(spec.get("kind", "villager"))
		var ang: float = deg_to_rad(float(spec.get("angle_deg", 0.0)))
		var radius: float = float(spec.get("radius", 4.2))
		var pos: Vector3 = origin + Vector3(cos(ang) * radius, 0.0, sin(ang) * radius)
		_spawn_lost_soul_enemy(kind, pos)

func _clear_lost_soul_enemies() -> void:
	for e in lost_soul_enemies:
		if is_instance_valid(e):
			if e.has_method("despawn"):
				e.despawn()
			else:
				e.queue_free()
	lost_soul_enemies.clear()
	lost_soul_summon_count = 0

func _on_kusang_summon_requested(origin: Vector3, _kind: String) -> void:
	if rule_system == null or not rule_system.lost_soul_active:
		return
	if phase == GamePhase.FINISHED or phase == GamePhase.DEAD:
		return
	var summon_alive: int = 0
	for e in lost_soul_enemies:
		if is_instance_valid(e) and e.active and e.kind == "summon":
			summon_alive += 1
	if summon_alive >= GameConfig.LOST_SOUL_KUSANG_MAX_SUMMONS:
		return
	lost_soul_summon_count += 1
	_spawn_lost_soul_enemy("summon", origin + Vector3(1.3, 0.0, 0.9))

func _on_lost_soul_enemy_hit(damage: int, knock_dir: Vector3, _kind: String) -> void:
	if phase == GamePhase.FINISHED or phase == GamePhase.DEAD:
		return
	if rule_system == null or not rule_system.lost_soul_active:
		return
	if player == null or player.hp <= 0:
		return
	player.take_damage(damage, knock_dir, false, "lost_soul", false)

func _on_rs_rule_collected(rule_id: String) -> void:
	rule_collected.emit(rule_id)
	_refresh_rulebook_view()
	_update_rule_hud()

func _on_rs_annotation_changed(_rule_id: String, _annotation: String) -> void:
	_refresh_rulebook_view()

func _on_rs_violation_triggered(rule_id: String, reason: String) -> void:
	if rulebook != null:
		rulebook.flash_rule(rule_id, GameConfig.RULE_VIOLATION_FEEDBACK_TIME)
	rule_violation.emit(rule_id, reason)

func _on_rs_mark_stacked(rule_id: String, timer: float) -> void:
	retribution_mark_stacked.emit(rule_id, timer)

func _on_rs_mark_compressed(remaining: float) -> void:
	retribution_mark_compressed.emit(remaining)

func _on_rs_warn_stage_changed(stage: int) -> void:
	retribution_warn_stage.emit(stage)

func _on_rs_lost_soul_started() -> void:
	_spawn_lost_soul_enemies()
	lost_soul_started.emit()
	_update_rule_hud()
	_refresh_rulebook_view()

func _on_rs_lost_soul_ended() -> void:
	_clear_lost_soul_enemies()
	lost_soul_ended.emit()
	_update_rule_hud()

func _on_rs_temple_cleared() -> void:
	if rulebook != null:
		rulebook.flash_rule_id = ""
		rulebook.flash_timer = 0.0
	_update_rule_hud()
	_refresh_rulebook_view()

func _on_rs_narrator_changed(_speaker: String, _text: String, _tag: String) -> void:
	_update_rule_hud()

func get_lost_soul_state() -> Dictionary:
	var kinds: Array[String] = []
	var positions: Array = []
	for e in lost_soul_enemies:
		if is_instance_valid(e) and e.active:
			kinds.append(e.kind)
			positions.append({"kind": e.kind, "position": [e.global_position.x, e.global_position.y, e.global_position.z], "state": e.state_name})
	var timer: float = 0.0
	var total: float = 0.0
	var active: bool = false
	if rule_system != null:
		timer = rule_system.lost_soul_timer
		total = rule_system.lost_soul_total
		active = rule_system.lost_soul_active
	return {
		"active": active,
		"timer": timer,
		"total": total,
		"enemy_count": kinds.size(),
		"kinds": kinds,
		"positions": positions,
		"summon_count": lost_soul_summon_count,
	}

func get_rule_hooks() -> Dictionary:
	var out: Dictionary = {}
	if rule_system != null:
		out = rule_system.get_hooks()
	out["time_phase"] = time_phase
	out["is_night"] = time_phase == GameConfig.TIME_PHASE_NIGHT
	out["day_night_label"] = _time_label()
	out["rulebook_open"] = rulebook_open
	if rulebook != null:
		out["rulebook"] = rulebook.get_hooks()
		out["yellow_rule_ids"] = rulebook.yellow_rule_ids.duplicate()
		out["rulebook_selected_index"] = rulebook.selected_index
		out["rulebook_selected_rule_id"] = rulebook.get_selected_rule_id()
	else:
		out["rulebook"] = {}
		out["yellow_rule_ids"] = []
	out["lost_soul"] = get_lost_soul_state()
	out["retribution_delay_override"] = retribution_delay_override
	out["temple_clear_available"] = rule_system.can_temple_clear() if rule_system != null else false
	out["temple_clear_count"] = rule_system.temple_clear_count if rule_system != null else 0
	out["temple_last_result"] = rule_system.temple_last_result if rule_system != null else ""
	return out

func set_retribution_delay_override(value: float) -> void:
	retribution_delay_override = value
	if rule_system != null:
		rule_system.set_delay_override(value)

func set_warn_stage_times(stage1: float, stage2: float, stage3: float) -> void:
	if rule_system != null:
		rule_system.set_warn_stage_times(stage1, stage2, stage3)

func _reset_run_state_for_end(reset_boss: bool) -> void:
	dialogue_open = false
	dialogue_source = ""
	dialogue_title_text = ""
	dialogue_body_text = ""
	dialogue_hint_text = ""
	if hud != null:
		hud.hide_dialogue()
	rulebook_open = false
	if system_panel != null:
		system_panel.close()
	if journal != null:
		journal.close()
	_clear_lost_soul_enemies()
	if rule_system != null:
		rule_system.reset_all()
	if rulebook != null:
		rulebook.reset_state()
		rulebook.bind_rule_system(rule_system)
	chen_talked = false
	notice_read = false
	pool_checked = false
	recovered_broth_obtained = false
	duty_unlocked = false
	duty_round = 0
	duty_tasks_done = 0
	duty_task_flags = [false, false, false]
	in_role = false
	in_role_trigger_count = 0
	recovery_pips = 0
	recovery_changed.emit(0)
	frenzy_active = false
	frenzy_timer = 0.0
	frenzy_total = 0.0
	pressure_verse_unlocked = false
	pressure_verse_used = false
	taboo_settle_count = 0
	taboo_pip_gain_count = 0
	tipsiness = 0
	f_press_consumed = false
	_last_interact_process_frame = -1
	_frenzy_play_timer = 0.0
	_last_moon_phase = "idle"
	time_phase = GameConfig.TIME_PHASE_DAY
	retribution_delay_override = -1.0
	_apply_time_phase_visual()
	if player != null:
		player.controls_locked = true
		player.auto_walk_active = false
		player.auto_walk_arrived = false
		player.hp_floor = 0
		player.face_reverse_active = false
		player.double_jump_unlocked = false
		player.blocking = false
		player.block_requested = false
		player.air_dodge_used = false
	if combat != null:
		combat.interrupt_drink()
		combat.blocking = false
		combat.block_break_timer = 0.0
	_active_zones.clear()
	_active_dots.clear()
	if reset_boss and boss != null:
		boss.reset_state()
	if reset_boss and chapter1 != null:
		chapter1.reset_run_state()
	if hud != null:
		hud.set_duty(0, GameConfig.DUTY_TASK_COUNT, false)
		hud.set_recovery(0, false)
		hud.set_frenzy(false)
		hud.hide_center_widgets()
		hud.hide_boss_bar()
		hud.set_f_prompt("")
		hud.reset_rule_ui()
	if camera_rig != null and camera_rig.input_locked:
		camera_rig.set_input_locked(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_rulebook_view()
	_update_rule_hud()

func _do_duty_task(id: String, from_input: bool = false) -> void:
	if dialogue_open or frenzy_active:
		return
	if not duty_unlocked:
		hud.show_toast(GameConfig.TOAST_DUTY_NONE, 2.0)
		if from_input:
			_lock_interact()
		return
	if from_input and _interact_locked():
		return
	var idx: int = DUTY_TASK_IDS.find(id)
	if idx < 0 or idx >= GameConfig.DUTY_TASK_COUNT:
		return
	if in_role or duty_tasks_done >= GameConfig.DUTY_REQUIRED:
		duty_tasks_done = GameConfig.DUTY_REQUIRED
		hud.show_toast(GameConfig.TOAST_DUTY_IN_ROLE_DONE, 1.8)
		if from_input:
			_lock_interact()
		return
	if duty_task_flags[idx]:
		hud.show_toast(GameConfig.TOAST_DUTY_DONE_ALREADY, 1.6)
		if from_input:
			_lock_interact()
		return
	duty_task_flags[idx] = true
	duty_tasks_done = 0
	for f in duty_task_flags:
		if f:
			duty_tasks_done += 1
	if duty_tasks_done > GameConfig.DUTY_TASK_COUNT:
		duty_tasks_done = GameConfig.DUTY_TASK_COUNT
	if duty_tasks_done >= GameConfig.DUTY_REQUIRED and not in_role:
		in_role = true
		in_role_trigger_count += 1
		emit_duty_changed()
		hud.set_recovery(recovery_pips, in_role)
		hud.show_toast(GameConfig.TOAST_IN_ROLE, 2.2)
	else:
		emit_duty_changed()
		hud.show_toast(GameConfig.TOAST_DUTY_DONE % [duty_tasks_done, GameConfig.DUTY_TASK_COUNT, DUTY_TASK_NAMES[idx]], 2.0)
	if from_input:
		_lock_interact()
	_update_goal()

func emit_duty_changed() -> void:
	hud.set_duty(duty_tasks_done, GameConfig.DUTY_TASK_COUNT, in_role)
	duty_changed.emit(duty_tasks_done, GameConfig.DUTY_TASK_COUNT, in_role)

func _reset_duty_tasks(bump_round: bool = true) -> void:
	duty_task_flags = [false, false, false]
	duty_tasks_done = 0
	in_role = false
	if bump_round:
		duty_round += 1
	hud.set_recovery(recovery_pips, false)
	emit_duty_changed()

func _ensure_duty_cleared(bump_round: bool = true) -> bool:
	var had_progress: bool = in_role or duty_tasks_done > 0 or duty_task_flags[0] or duty_task_flags[1] or duty_task_flags[2]
	if had_progress:
		_reset_duty_tasks(bump_round)
	else:
		duty_tasks_done = 0
		in_role = false
	return had_progress

func _settle_taboo(seq: int = -1) -> void:
	if phase != GamePhase.EXPLORE or frenzy_active:
		return
	if not duty_unlocked:
		hud.show_toast(GameConfig.TOAST_TABOO_NOT_UNLOCKED, 2.0)
		return
	var token: int = seq if seq >= 0 else _dialogue_seq
	if _settled_blow_seq == token:
		return
	_settled_blow_seq = token
	taboo_settle_count += 1
	if duty_tasks_done > 0:
		_reset_duty_tasks()
		hud.show_toast(GameConfig.TOAST_TABOO_OUT_ROLE, 2.4)
		if _add_recovery_pip("taboo"):
			taboo_pip_gain_count += 1
	else:
		hud.show_toast(GameConfig.TOAST_TABOO_NO_PIP, 2.0)
	if seq >= 0:
		_lock_interact()

func _pip_cap_for(source: String) -> int:
	if source == "pressure_verse" and in_role:
		return mini(GameConfig.IN_ROLE_PIP_CAP, GameConfig.RECOVERY_MAX_PIPS)
	return GameConfig.RECOVERY_MAX_PIPS

func _add_recovery_pip(source: String) -> bool:
	if frenzy_active:
		return false
	if phase == GamePhase.FINISHED or phase == GamePhase.DEAD:
		return false
	if recovery_pips >= GameConfig.RECOVERY_MAX_PIPS:
		if not frenzy_active:
			_start_frenzy()
		return false
	var cap: int = _pip_cap_for(source)
	if recovery_pips >= cap:
		return false
	var gain: int = GameConfig.PRESSURE_VERSE_PIP_GAIN if source == "pressure_verse" else GameConfig.TABOO_PIP_GAIN
	var new_pips: int = mini(recovery_pips + maxi(gain, 1), cap)
	if new_pips == recovery_pips:
		return false
	recovery_pips = new_pips
	recovery_changed.emit(recovery_pips)
	hud.set_recovery(recovery_pips, in_role)
	if rule_system != null:
		rule_system.on_recovery_pips_changed(recovery_pips)
	if recovery_pips >= GameConfig.RECOVERY_MAX_PIPS:
		_start_frenzy()
	return true

func _start_frenzy() -> void:
	if frenzy_active:
		return
	if phase == GamePhase.FINISHED or phase == GamePhase.DEAD:
		return
	frenzy_active = true
	frenzy_total = GameConfig.FRENZY_DURATION
	frenzy_timer = frenzy_total
	frenzy_return_pos = player.global_position
	frenzy_auto_walked_to_lamp = false
	frenzy_blow_played = false
	_frenzy_play_timer = 0.0
	_ensure_duty_cleared(true)
	player.controls_locked = false
	player.hp_floor = 1
	player.auto_walk_target = GameConfig.BLOW_LAMP_POS
	player.auto_walk_speed = GameConfig.FRENZY_WALK_SPEED
	player.auto_walk_arrived = false
	player.auto_walk_active = true
	hud.set_frenzy(true, frenzy_timer, frenzy_total)
	hud.set_goal(GOAL_FRENZY)
	hud.show_toast(GameConfig.TOAST_FRENZY_START, 2.6)
	frenzy_started.emit()

func _tick_frenzy(delta: float) -> void:
	frenzy_timer = max(0.0, frenzy_timer - delta)
	if not frenzy_auto_walked_to_lamp:
		if player.auto_walk_arrived or _dist_xz(player.global_position, GameConfig.BLOW_LAMP_POS) <= GameConfig.FRENZY_ARRIVE_DIST:
			frenzy_auto_walked_to_lamp = true
			player.auto_walk_arrived = true
			_frenzy_play_timer = GameConfig.FRENZY_BLOW_PLAY_DELAY
	if frenzy_auto_walked_to_lamp and not frenzy_blow_played:
		_frenzy_play_timer = max(0.0, _frenzy_play_timer - delta)
		if _frenzy_play_timer <= 0.0:
			frenzy_blow_played = true
	hud.set_frenzy(true, frenzy_timer, frenzy_total)
	if frenzy_timer <= 0.0:
		_end_frenzy()

func _end_frenzy() -> void:
	if not frenzy_active:
		return
	frenzy_active = false
	frenzy_timer = 0.0
	frenzy_auto_walked_to_lamp = false
	frenzy_blow_played = false
	player.auto_walk_active = false
	player.auto_walk_arrived = false
	player.hp_floor = 0
	player.global_position = frenzy_return_pos
	player.velocity = Vector3.ZERO
	recovery_pips = 0
	recovery_changed.emit(0)
	if combat != null:
		var tr: Dictionary = combat.add_tipsy(GameConfig.FRENZY_TIPSINESS_GAIN, true)
		tipsiness = int(round(combat.tipsy))
		if bool(tr.get("changed", false)):
			hud.show_toast(GameConfig.TOAST_TIPSY_TIER % [tipsiness, combat.tier_name(), combat.tier_desc()], 2.0)
	_ensure_duty_cleared(false)
	f_press_consumed = false
	_last_interact_process_frame = -1
	hud.set_recovery(0, in_role)
	hud.set_frenzy(false)
	_update_goal()
	frenzy_ended.emit()
	hud.show_toast(GameConfig.TOAST_FRENZY_END, 2.2)

func _enter_boss_arena() -> void:
	if player == null:
		return
	player.force_release_block()
	player.global_position = GameConfig.BOSS_ARENA_ENTRY_POS
	player.velocity = Vector3.ZERO
	player.bounds_center = GameConfig.BOSS_ARENA_CENTER
	player.bounds_half = GameConfig.BOSS_ARENA_BOUNDS_HALF
	player.respawn_pos = GameConfig.BOSS_ARENA_ENTRY_POS
	if camera_rig != null:
		camera_rig.yaw = 180.0
		camera_rig.pitch_deg = 34.0
		camera_rig.distance = 3.2
		camera_rig._follow_pos = player.global_position + Vector3(0.0, GameConfig.CAM_HEIGHT_OFFSET, 0.0)
		camera_rig.global_position = camera_rig._follow_pos
		camera_rig._smooth_distance = 3.2
	if boss != null:
		boss.global_position = GameConfig.BOSS_ARENA_POS
	_boss_arena_entered = true
	hud.show_toast("进入祠堂内院：中央高台 / 北侧屋檐可躲月砸", 3.0)

func _start_fight() -> void:
	if phase != GamePhase.EXPLORE:
		return
	phase = GamePhase.FIGHT
	_close_dialogue()
	_enter_boss_arena()
	player.controls_locked = false
	_last_moon_phase = "idle"
	boss.activate(player)
	hud.set_goal(GameConfig.GOAL_FIGHT)
	hud.show_boss_bar()
	_update_boss_bar()
	hud.show_toast(GameConfig.TOAST_FIGHT_START, 2.4)
	_refresh_rulebook_view()
	_update_rule_hud()
	game_phase_changed.emit(phase)
	boss_fight_started.emit()

func _on_boss_phase_changed(p: int, _state: int) -> void:
	if phase != GamePhase.FIGHT:
		return
	_update_boss_bar()
	if p == 2:
		hud.show_toast(GameConfig.TOAST_PHASE2, 2.8)
	elif p == 3:
		hud.show_toast(GameConfig.TOAST_PHASE3, 3.0)

func _on_boss_hp_changed(_current_hp: int, _max_hp: int) -> void:
	if phase == GamePhase.FIGHT:
		_update_boss_bar()

func _on_seal_bar_changed(_current: int, _max: int, _ratio: float) -> void:
	if phase == GamePhase.FIGHT:
		_update_boss_bar()

func _on_boss_face_changed(_face_index: int, _face_id: String, _face_label: String) -> void:
	if phase == GamePhase.FIGHT:
		_update_boss_bar()

func _on_boss_hit_player(damage: int, knock_dir: Vector3, source: String) -> void:
	if phase != GamePhase.FIGHT or player == null:
		return
	if player.hp <= 0:
		return
	var bypass: bool = (source == "moon") and GameConfig.MOON_BYPASS_IFRAMES
	player.take_damage(damage, knock_dir, bypass, source, source != "moon")

func _on_boss_offering_spawned(_minion) -> void:
	if phase == GamePhase.FIGHT:
		hud.show_toast(GameConfig.TOAST_OFFERING_SPAWN, 2.2)

func _on_boss_offering_resolved(_minion, healed: int) -> void:
	if phase == GamePhase.FIGHT and healed > 0:
		hud.show_toast(GameConfig.TOAST_OFFERING_HEALED % healed, 2.0)

func _on_boss_face_reverse_applied(_duration: float, _mash_required: int) -> void:
	if player == null or phase != GamePhase.FIGHT:
		return
	player.face_reverse_active = true
	face_reverse_changed.emit(true)
	hud.show_toast(GameConfig.TOAST_REVERSE_APPLIED, 2.2)

func _on_boss_face_reverse_ended(torn_off: bool) -> void:
	if player != null:
		player.face_reverse_active = false
	face_reverse_changed.emit(false)
	if phase == GamePhase.FIGHT:
		hud.show_toast(GameConfig.TOAST_REVERSE_TORN if torn_off else GameConfig.TOAST_REVERSE_TIMEOUT, 1.8)

func _on_boss_face_lock_started(_duration: float) -> void:
	pass

func _on_boss_face_lock_ended() -> void:
	if phase == GamePhase.FIGHT:
		hud.show_toast(GameConfig.TOAST_PRESSURE_LOCK_END, 1.6)

func _on_boss_moon_rising(_duration: float) -> void:
	if phase == GamePhase.FIGHT:
		hud.show_toast(GameConfig.TOAST_MOON_RISING, 2.0)

func _on_boss_moon_slammed(damage: int) -> void:
	if phase != GamePhase.FIGHT:
		return
	if damage <= 0:
		hud.show_toast(GameConfig.TOAST_MOON_SAFE, 1.6)
	elif damage < GameConfig.MOON_DAMAGE:
		hud.show_toast(GameConfig.TOAST_MOON_GRAZE, 1.8)
	else:
		hud.show_toast(GameConfig.TOAST_MOON_HIT, 1.6)
	if damage > 0 and player != null and player.hp > 0 and not frenzy_active:
		_judge_rule("R1-04", "moon_not_on_beam")

func _on_boss_sealed() -> void:
	if phase != GamePhase.FIGHT:
		return
	if frenzy_active:
		_end_frenzy()
	phase = GamePhase.FINISHED
	_reset_run_state_for_end(false)
	if chapter1 != null:
		chapter1.on_boss_sealed()
	if player != null:
		player.controls_locked = true
	hud.set_f_prompt("")
	hud.hide_toast()
	hud.hide_boss_bar()
	hud.hide_center_widgets()
	hud.set_goal(GameConfig.GOAL_FINISHED)
	hud.show_end_card()
	game_phase_changed.emit(phase)
	boss_sealed.emit()

func _on_player_hp_changed(current_hp: int, max_hp: int) -> void:
	hud.set_hp(current_hp, max_hp)

func _on_player_died() -> void:
	if phase == GamePhase.FINISHED or phase == GamePhase.DEAD or frenzy_active:
		return
	phase = GamePhase.DEAD
	_reset_run_state_for_end(true)
	if chapter1 != null:
		chapter1.on_player_died()
	if player != null:
		player.controls_locked = true
	hud.set_f_prompt("")
	hud.hide_toast()
	hud.hide_boss_bar()
	hud.hide_center_widgets()
	hud.set_goal(prologue.task_text if prologue != null and not prologue.mainline_started else GameConfig.GOAL_START)
	hud.show_death()
	game_phase_changed.emit(phase)

func _on_player_attacked(origin: Vector3, dir: Vector3) -> void:
	if prologue != null and not prologue.mainline_started:
		last_hit_target = "prologue_dummy" if prologue.handle_player_attack(origin, dir) else ""
		if last_hit_target != "":
			_on_attack_landed(last_hit_target)
		return
	if phase == GamePhase.EXPLORE and chapter1 != null and prologue != null and prologue.mainline_started:
		last_hit_target = chapter1.handle_player_attack(origin, dir)
		if last_hit_target != "":
			_on_attack_landed(last_hit_target)
		return
	if phase != GamePhase.FIGHT:
		last_hit_target = ""
		return
	var dir_n: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if dir_n.length_squared() < 0.0001:
		dir_n = Vector3(0.0, 0.0, -1.0)
	dir_n = dir_n.normalized()
	var best_kind: String = ""
	var best_node = null
	var best_dist: float = 999.0
	if boss != null and boss.is_vulnerable() and not boss.sealed:
		var bpos: Vector3 = boss.global_position
		if _attack_target_valid(origin, dir_n, bpos):
			var bd: float = _dist_xz(origin, bpos)
			if bd < best_dist:
				best_dist = bd
				best_kind = "boss"
				best_node = boss
	if boss != null:
		for f in boss.summon_minions:
			if not is_instance_valid(f) or f.dead:
				continue
			var fpos: Vector3 = f.global_position
			if _attack_target_valid(origin, dir_n, fpos):
				var fd: float = _dist_xz(origin, fpos)
				if fd < best_dist:
					best_dist = fd
					best_kind = "summon"
					best_node = f
		for d in boss.offering_minions:
			var of = d.get("node")
			if not is_instance_valid(of) or of.dead:
				continue
			var opos: Vector3 = of.global_position
			if _attack_target_valid(origin, dir_n, opos):
				var od: float = _dist_xz(origin, opos)
				if od < best_dist:
					best_dist = od
					best_kind = "offering"
					best_node = of
	if best_kind == "" or best_node == null:
		last_hit_target = ""
		return
	var knock: Vector3 = best_node.global_position - origin
	knock.y = 0.0
	if knock.length_squared() > 0.0001:
		knock = knock.normalized()
	else:
		knock = dir_n
	if best_kind == "boss":
		var actual: int = boss.take_damage(_player_hit_damage(), knock)
		last_hit_target = "boss" if actual > 0 else ""
		if actual > 0:
			_on_attack_landed("boss")
	else:
		best_node.take_damage(_player_hit_damage(), knock)
		last_hit_target = best_kind
		_on_attack_landed(best_kind)

func _player_attack_damage() -> int:
	var base: int = GameConfig.ATTACK_DAMAGE
	if prologue != null:
		base = prologue.attack_damage()
	if combat != null:
		base = int(round(float(base) * combat.attack_multiplier()))
	return maxi(1, base)

func _player_hit_damage() -> int:
	var base: int = _player_attack_damage()
	if combat == null:
		return base
	var crit: bool = combat.roll_crit()
	var dmg: int = int(round(float(base) * (combat.crit_damage_mult() if crit else 1.0)))
	var tag: String = "air_attack" if (player != null and not player.is_on_floor()) else "ground_melee"
	combat.record_attack_event("", dmg, crit, tag, true, "normal")
	combat.record_hit_feedback(dmg, crit, "normal")
	return maxi(1, dmg)

func _on_attack_landed(target: String) -> void:
	if combat == null:
		return
	if _current_school_id() == "sword":
		combat.sword_qi = mini(5, combat.sword_qi + 1)
	if not combat.last_attack_event.is_empty():
		combat.last_attack_event["target"] = target

func _on_ch1_enemy_hit_player(damage: int, knock_dir: Vector3, kind: String, effect: String, bypass: bool) -> void:
	if player == null or phase != GamePhase.EXPLORE or frenzy_active:
		return
	if player.hp <= 0:
		return
	player.take_damage(damage, knock_dir, bypass, kind, effect != "poison")
	if effect == "poison" and chapter1 != null:
		chapter1.apply_poison(Chapter1Config.POISON_TIME)
	if kind == "straw_king" or kind == "groom":
		hud.set_f_prompt("")

func _in_combat() -> bool:
	if phase == GamePhase.FIGHT:
		return true
	if chapter1 != null and prologue != null and prologue.mainline_started and chapter1.has_active_combat():
		return true
	return false

func _can_combat_input() -> bool:
	if phase == GamePhase.FINISHED or phase == GamePhase.DEAD:
		return false
	if dialogue_open or rulebook_open or frenzy_active:
		return false
	if journal != null and journal.is_open:
		return false
	if select_ui != null and select_ui.is_open:
		return false
	if prologue != null and prologue.blocks_interaction():
		return false
	if player == null or player.hp <= 0 or player.controls_locked:
		return false
	if not player.actions_enabled:
		return false
	if combat == null or not combat.can_act():
		return false
	return true

func _current_school_id() -> String:
	if prologue != null and not prologue.applied.is_empty():
		var sid: String = str(prologue.applied.get("school_id", ""))
		if sid != "":
			return sid
	if prologue == null:
		return ""
	match prologue.school_name:
		"剑修":
			return "sword"
		"酒修":
			return "wine"
		"体修":
			return "body"
		"旁门":
			return "side"
	return ""

func _current_school_name() -> String:
	if prologue == null:
		return ""
	return prologue.school_name

func apply_combat_loadout(bonuses: Dictionary) -> void:
	if combat == null:
		return
	combat.apply_bonuses(bonuses)
	_update_combat_hud()

func _try_drink(slot: int) -> void:
	if combat == null or not _can_combat_input():
		return
	var r: Dictionary = combat.request_drink(slot)
	if not bool(r.get("ok", false)):
		match str(r.get("reason", "")):
			"empty":
				combat.register_empty_slot(slot)
				hud.show_toast(GameConfig.TOAST_WINE_EMPTY, 0.8)
			"break":
				hud.show_toast(GameConfig.TOAST_BLOCK_BREAK, 1.0)
			"drinking":
				hud.show_toast("正在喝酒", 0.8)
		return
	hud.show_toast(GameConfig.TOAST_WINE_START, 1.2)

func _finish_drink(slot: int) -> void:
	if combat == null or player == null:
		return
	var wine: Dictionary = combat.wine_by_slot(slot)
	if wine.is_empty():
		return
	var res: Dictionary = combat.apply_wine_effect(wine, player.max_hp, player.hp)
	var heal: int = int(res.get("heal", 0))
	if heal > 0:
		player.hp = mini(player.max_hp, player.hp + heal)
		player.player_hp_changed.emit(player.hp, player.max_hp)
	hud.show_toast(GameConfig.TOAST_WINE_DONE % [str(wine.get("name", "")), str(wine.get("desc", "")), int(res.get("tipsy", 0))], 2.0)
	if bool(res.get("parry", false)):
		hud.show_toast(GameConfig.TOAST_PARRY, 1.8)
	var ev: Dictionary = combat.last_tipsy_event
	if bool(ev.get("changed", false)):
		hud.show_toast(GameConfig.TOAST_TIPSY_TIER % [int(ev.get("value", 0)), combat.tier_name(), combat.tier_desc()], 2.0)
	_update_combat_hud()

func _try_skill(slot: String) -> void:
	if combat == null or player == null:
		return
	if not _can_combat_input():
		return
	var school: String = _current_school_id()
	if school == "":
		hud.show_toast(GameConfig.TOAST_SKILL_NO_SCHOOL, 1.6)
		return
	if player.blocking:
		hud.show_toast(GameConfig.TOAST_SKILL_BLOCKED, 1.2)
		return
	var r: Dictionary = combat.try_start_skill(school, slot)
	if not bool(r.get("ok", false)):
		match str(r.get("reason", "")):
			"empty":
				hud.show_toast(GameConfig.TOAST_SKILL3_EMPTY, 1.4)
			"no_school":
				hud.show_toast(GameConfig.TOAST_SKILL_NO_SCHOOL, 1.6)
			"state":
				hud.show_toast(GameConfig.TOAST_SKILL_BLOCKED, 1.2)
			"cd":
				hud.show_toast(GameConfig.TOAST_SKILL_CD, 1.0)
			"mp":
				hud.show_toast(GameConfig.TOAST_SKILL_MP, 1.2)
		return
	_execute_skill(school, slot, r.get("skill", {}))

func _skill_color(school: String) -> Color:
	match school:
		"sword":
			return Color(0.72, 0.86, 1.0)
		"wine":
			return Color(0.96, 0.74, 0.34)
		"body":
			return Color(0.92, 0.56, 0.32)
		"side":
			return Color(0.64, 0.46, 0.86)
	return Color(0.9, 0.9, 0.9)

func _skill_height_tag(school: String, slot: String) -> String:
	if school == "body" and slot == "q":
		return "slam"
	if school == "sword" and slot == "e":
		return "legacy_all"
	if school == "side":
		return "legacy_all"
	return "ground_melee"

func _collect_skill_targets() -> Array:
	var out: Array = []
	if boss != null and phase == GamePhase.FIGHT and boss.is_vulnerable() and not boss.sealed:
		out.append(boss)
	if chapter1 != null and prologue != null and prologue.mainline_started:
		out.append_array(chapter1.get_combat_targets())
	return out

func _execute_skill(school: String, slot: String, def: Dictionary) -> void:
	if combat_fx == null or player == null or combat == null:
		return
	var kind: String = str(def.get("kind", ""))
	var forward: Vector3 = Vector3(player.facing_dir.x, 0.0, player.facing_dir.z)
	if forward.length_squared() < 0.0001:
		forward = Vector3(0.0, 0.0, -1.0)
	forward = forward.normalized()
	var color: Color = _skill_color(school)
	var base: float = float(_player_attack_damage())
	var tag: String = _skill_height_tag(school, slot)
	if kind == "buff":
		var values: Array = def.get("buff_by_tier", [])
		var bonus: float = float(values[mini(combat.tier(), values.size() - 1)]) if not values.is_empty() else 0.0
		combat.attack_buff_value = maxf(combat.attack_buff_value, bonus)
		combat.attack_buff_timer = maxf(combat.attack_buff_timer, float(def.get("buff_time", 0.0)))
		combat_fx.spawn_ring(player.global_position, 1.6, color, 0.5)
		combat_fx.spawn_pillar(player.global_position, 0.70, 2.2, color, 0.45)
		hud.show_toast("%s：醉意 %s，攻击 +%d%%（%.0f 秒）" % [str(def.get("name", "")), combat.tier_name(), int(round(bonus * 100.0)), float(def.get("buff_time", 0.0))], 1.8)
		return
	if kind == "zone":
		var center: Vector3 = player.global_position + forward * float(def.get("range", 3.0)) * 0.7
		var zone_radius: float = float(def.get("radius", 2.6))
		var dps: float = base * float(def.get("damage", 0.0))
		_active_zones.append({
			"pos": center,
			"radius": zone_radius,
			"damage": dps,
			"timer": float(def.get("duration", 4.0)),
			"tick_acc": 0.0,
			"name": str(def.get("name", "")),
		})
		combat_fx.spawn_zone(center, zone_radius, color, float(def.get("duration", 4.0)))
		hud.show_toast("%s：毒瘴持续 %.0f 秒" % [str(def.get("name", "")), float(def.get("duration", 4.0))], 1.4)
		return
	var targets: Array = _collect_skill_targets()
	var hit_targets: Array = []
	for t in targets:
		if not is_instance_valid(t):
			continue
		var pos: Vector3 = t.global_position
		var to: Vector3 = Vector3(pos.x - player.global_position.x, 0.0, pos.z - player.global_position.z)
		var dist: float = to.length()
		var in_range: bool = false
		match kind:
			"area":
				in_range = dist <= float(def.get("radius", 3.6))
			"cone", "lance":
				if dist <= float(def.get("range", 3.0)):
					if dist < 0.05:
						in_range = true
					else:
						in_range = forward.dot(to / dist) >= float(def.get("cone", 0.2))
			_:
				in_range = false
		if not in_range:
			continue
		if not combat.height_band_ok(tag, player.global_position.y, pos.y):
			continue
		var mult: float = float(def.get("damage", 0.0))
		if school == "wine" and def.has("damage_by_tier"):
			var arr: Array = def.get("damage_by_tier", [])
			if not arr.is_empty():
				mult = float(arr[mini(combat.tier(), arr.size() - 1)])
		if school == "sword" and slot == "q":
			mult += float(def.get("qi_bonus", 0.25)) * float(combat.sword_qi)
		var dmg: int = int(round(base * mult))
		var crit: bool = combat.roll_crit()
		if crit:
			dmg = int(round(float(dmg) * combat.crit_damage_mult()))
		if t.has_method("is_stunned") and bool(t.is_stunned()):
			dmg = int(round(float(dmg) * combat.stunned_multiplier()))
		var knock: Vector3 = to.normalized() if dist > 0.05 else forward
		var actual: int = 0
		if t == boss:
			actual = int(boss.take_damage(dmg, knock))
		else:
			var hp_before: int = int(t.get("hp"))
			actual = int(t.take_damage(dmg, knock))
			if actual > 0 and def.has("stun") and float(def.get("stun", 0.0)) > 0.0 and t.has_method("apply_stun"):
				t.apply_stun(float(def.get("stun", 0.0)))
			if actual > 0 and chapter1 != null and chapter1.has_method("record_damage_settled"):
				chapter1.record_damage_settled(t, actual, hp_before, int(t.get("hp")))
		if actual <= 0:
			continue
		combat.record_attack_event(("boss" if t == boss else str(t.get("enemy_id"))), actual, crit, tag, true, "skill:" + str(def.get("name", "")))
		combat.record_hit_feedback(actual, crit, "skill:" + str(def.get("name", "")))
		combat_fx.spawn_hit(pos, color)
		hit_targets.append(t)
	if school == "sword" and slot == "q":
		combat.sword_qi = 0
	if school == "sword" and slot == "e" and not hit_targets.is_empty():
		combat.sword_qi = mini(5, combat.sword_qi + int(def.get("qi_gain", 1)))
	if float(def.get("parry", 0.0)) > 0.0:
		combat.parry_timer = maxf(combat.parry_timer, float(def.get("parry", 0.0)))
		hud.show_toast(GameConfig.TOAST_PARRY, 1.6)
	if kind == "area":
		combat_fx.spawn_ring(player.global_position, float(def.get("radius", 3.6)), color, 0.5)
	else:
		combat_fx.spawn_slash(player.global_position, forward, float(def.get("range", 3.0)), color, 0.30)
	if school == "body" and slot == "e":
		combat_fx.spawn_grab(player.global_position, forward, float(def.get("range", 1.8)), color, 0.38)
	elif school == "sword" and slot == "e":
		combat_fx.spawn_pillar(player.global_position + forward * 1.4, 0.22, 2.4, color, 0.40)
	elif school == "side" and slot == "e":
		combat_fx.spawn_pillar(player.global_position + forward * 1.2, 0.16, 1.7, color, 0.45)
	elif school == "wine" and slot == "q":
		combat_fx.spawn_pillar(player.global_position, 0.70, 2.2, color, 0.45)
	if def.has("dot") and not hit_targets.is_empty():
		_active_dots.append({
			"target": hit_targets[0],
			"damage": maxi(1, int(round(base * float(def.get("dot", 0.25))))),
			"timer": float(def.get("dot_time", 3.0)),
			"tick_acc": 0.0,
		})

func _try_ultimate() -> void:
	if combat == null or player == null or combat_fx == null:
		return
	if not _can_combat_input():
		return
	if not combat.has_wine_lure():
		hud.show_toast(GameConfig.TOAST_ULT_NEED_LURE, 1.6)
		return
	if not GameConfig.ULT_PLACEHOLDER_ENABLED:
		hud.show_toast(GameConfig.TOAST_ULT_PLACEHOLDER, 1.6)
		return
	combat.wine_lure_timer = 0.0
	combat_fx.spawn_ring(player.global_position, GameConfig.ULT_PLACEHOLDER_RADIUS, _skill_color(_current_school_id()), 0.8)
	if GameConfig.ULT_PLACEHOLDER_DAMAGE > 0:
		for t in _collect_skill_targets():
			if is_instance_valid(t) and _dist_xz(player.global_position, t.global_position) <= GameConfig.ULT_PLACEHOLDER_RADIUS:
				if t == boss:
					boss.take_damage(GameConfig.ULT_PLACEHOLDER_DAMAGE)
				else:
					t.take_damage(GameConfig.ULT_PLACEHOLDER_DAMAGE)
	hud.show_toast(GameConfig.TOAST_ULT_PLACEHOLDER, 2.2)

func _tick_combat_zones(delta: float) -> void:
	if _active_zones.is_empty() or combat == null:
		return
	var keep: Array[Dictionary] = []
	for z in _active_zones:
		var timer: float = float(z["timer"]) - delta
		z["timer"] = timer
		var acc: float = float(z["tick_acc"]) + delta
		z["tick_acc"] = acc
		if acc >= 1.0:
			z["tick_acc"] = acc - 1.0
			var center: Vector3 = z["pos"]
			var radius: float = float(z["radius"])
			for t in _collect_skill_targets():
				if not is_instance_valid(t):
					continue
				if _dist_xz(center, t.global_position) > radius:
					continue
				var dmg: int = maxi(1, int(round(float(z["damage"]))))
				var zone_actual: int = 0
				if t == boss:
					zone_actual = int(boss.take_damage(dmg))
				else:
					var zone_before: int = int(t.get("hp"))
					zone_actual = int(t.take_damage(dmg))
					if zone_actual > 0 and chapter1 != null and chapter1.has_method("record_damage_settled"):
						chapter1.record_damage_settled(t, zone_actual, zone_before, int(t.get("hp")))
				if zone_actual > 0:
					combat.record_attack_event(("boss" if t == boss else str(t.get("enemy_id"))), zone_actual, false, "ground_melee", true, "zone:" + str(z.get("name", "")))
		if timer > 0.0:
			keep.append(z)
	_active_zones = keep

func _tick_combat_dots(delta: float) -> void:
	if _active_dots.is_empty() or combat == null:
		return
	var keep: Array[Dictionary] = []
	for d in _active_dots:
		var timer: float = float(d["timer"]) - delta
		d["timer"] = timer
		var target = d["target"]
		if not is_instance_valid(target) or (target.has_method("get") and bool(target.get("dead"))):
			continue
		var acc: float = float(d["tick_acc"]) + delta
		d["tick_acc"] = acc
		if acc >= 1.0:
			d["tick_acc"] = acc - 1.0
			var dmg: int = maxi(1, int(d["damage"]))
			var dot_before: int = int(target.get("hp"))
			var dot_actual: int = int(target.take_damage(dmg))
			if dot_actual > 0:
				if chapter1 != null and chapter1.has_method("record_damage_settled"):
					chapter1.record_damage_settled(target, dot_actual, dot_before, int(target.get("hp")))
				combat.record_attack_event(("boss" if target == boss else str(target.get("enemy_id"))), dot_actual, false, "legacy_all", true, "dot")
		if timer > 0.0:
			keep.append(d)
	_active_dots = keep

func _update_combat_hud() -> void:
	if combat == null or hud == null or player == null:
		return
	var state: Dictionary = combat.get_hud_state(_current_school_id(), player.max_hp, player.hp)
	state["school_name"] = _current_school_name()
	state["hit_flash"] = player.flash_timer
	state["dodging"] = player.dodge_timer > 0.0
	state["stamina_flash"] = hud.stamina_flash_timer
	state["paused"] = get_tree().paused
	state["blocking"] = player.blocking and combat.block_effect_mult() > 0.0001
	state["block_effect"] = combat.block_effect_mult()
	state["block_requires_release"] = combat.block_requires_release
	state["block_needs_release"] = player.block_needs_release
	state["block_exhausted"] = combat.block_exhausted
	state["block_can_restart"] = combat.block_can_start() and not player.block_needs_release and player.block_rearm_cd <= 0.0
	state["block_stop_reason"] = combat.block_last_stop_reason
	state["block_rearm_remaining"] = player.block_rearm_cd
	state["tipsy_changing"] = tipsy_changing
	state["tipsy_direction"] = tipsy_direction
	state["tipsy_change_seq"] = tipsy_change_seq
	state["tipsy_change_source"] = tipsy_change_source
	state["empty_slot_events"] = combat.empty_slot_events.duplicate(true)
	hud.set_combat_state(state)
	if combat_pres != null:
		combat_pres.update(state)

func _update_hidden_placeholders() -> void:
	if combat == null:
		return
	var level: int = combat.hidden_reveal_level()
	if level == _last_hidden_level:
		return
	_last_hidden_level = level
	for i in range(_hidden_props.size()):
		var node: Node3D = _hidden_props[i]
		if not is_instance_valid(node):
			continue
		node.visible = level >= 2 or (level == 1 and i == 0)
	if level == 1:
		hud.show_toast(GameConfig.TOAST_HIDDEN_PARTIAL, 1.8)
	elif level == 2:
		hud.show_toast(GameConfig.TOAST_HIDDEN_ALL, 1.8)

func attack_height_ok(origin_y: float, target_y: float) -> bool:
	if combat == null:
		return absf(origin_y - target_y) <= GameConfig.ATTACK_HIT_Y_TOLERANCE
	var tag: String = "air_attack"
	if player != null and player.is_on_floor():
		tag = "ground_melee"
	return combat.height_band_ok(tag, origin_y, target_y)

func _on_stamina_insufficient() -> void:
	if hud == null:
		return
	hud.flash_stamina_low()
	hud.show_toast(GameConfig.TOAST_STAMINA_LOW, 0.5)

func _on_block_broken() -> void:
	if hud != null:
		hud.show_toast(GameConfig.TOAST_BLOCK_BREAK, 2.0)

func _on_block_success(_pips: int) -> void:
	if combat_pres != null:
		combat_pres.flash_block_spark()
	if combat_fx != null and player != null:
		combat_fx.spawn_hit(player.global_position, Color(1.0, 0.92, 0.56), 0.18)

func _on_damage_avoided() -> void:
	if hud != null:
		hud.show_toast("闪避", 0.5)

func _on_perfect_dodge() -> void:
	if hud != null:
		hud.show_toast("完美闪避！", 0.8)
	if combat_pres != null:
		combat_pres.flash_dodge()

func _on_drink_interrupted() -> void:
	if hud != null:
		hud.show_toast(GameConfig.TOAST_WINE_INTERRUPTED, 1.4)

func debug_refill_wines() -> void:
	if combat == null:
		return
	for i in range(combat.wine_counts.size()):
		combat.wine_counts[i] = GameConfig.WINE_DEFAULT_COUNT
	_update_combat_hud()

func get_combat_hooks() -> Dictionary:
	if combat == null:
		return {}
	var out: Dictionary = combat.get_hooks()
	out["school_id"] = _current_school_id()
	out["school_name"] = _current_school_name()
	out["in_combat"] = _in_combat()
	out["player_max_hp"] = player.max_hp if player != null else 0
	out["player_hp"] = player.hp if player != null else 0
	var skills: Dictionary = {}
	var school: String = _current_school_id()
	for slot in ["q", "e"]:
		var def: Dictionary = combat.skill_def(school, slot)
		if def.is_empty():
			continue
		skills[slot] = {
			"name": str(def.get("name", "")),
			"mp": int(def.get("mp", 0)),
			"cd": float(def.get("cd", 0.0)),
			"cd_left": combat.skill_cooldown(slot),
			"height_tag": _skill_height_tag(school, slot),
		}
	var hud_state: Dictionary = combat.get_hud_state(school, player.max_hp if player != null else 0, player.hp if player != null else 0)
	out["skills"] = skills
	out["skills_unlocked"] = school != ""
	out["quickbar"] = hud_state.get("wines", [])
	out["tipsy_value"] = int(hud_state.get("tipsy", 0))
	out["tipsy_tier"] = int(hud_state.get("tipsy_tier", 0))
	out["tipsy_tier_name"] = str(hud_state.get("tipsy_tier_name", ""))
	out["tipsy_tier_desc"] = str(hud_state.get("tipsy_desc", ""))
	out["skills_display"] = hud_state.get("skills", [])
	out["hud_stage"] = hud_stage
	out["hud_quickbar_labels"] = _hud_label_texts(combat_pres.get("_qb_labels") if combat_pres != null else [])
	out["hud_quickbar_visible"] = combat_pres != null and combat_pres.get("_qb_bg") != null and bool(combat_pres._qb_bg.visible)
	out["hud_tipsy_label"] = str(combat_pres.get("_gourd_label").text) if combat_pres != null and combat_pres.get("_gourd_label") != null else ""
	out["hud_tipsy_visible"] = combat_pres != null and combat_pres.get("_gourd_body") != null and bool(combat_pres._gourd_body.visible)
	out["hud_skill_labels"] = _hud_label_texts(combat_pres.get("_sk_labels") if combat_pres != null else [])
	out["hud_skills_visible"] = combat_pres != null and combat_pres.get("_sk_bg") != null and bool(combat_pres._sk_bg.visible)
	out["boss_height_event"] = boss.last_height_event.duplicate(true) if boss != null else {}
	out["keys_text"] = GameConfig.KEYS_TEXT
	out["hud_keys_text"] = hud.keys_label.text if hud != null else ""
	out["run_version"] = PrologueConfig.RUN_VERSION
	out["block_max_pips"] = GameConfig.BLOCK_MAX_PIPS
	out["tipsy_tier_names"] = GameConfig.TIPSY_TIER_NAMES.duplicate()
	out["wine_slot_count"] = GameConfig.WINES.size()
	out["wine_lure_key"] = "X"
	out["hud_stage"] = hud_stage
	out["guide_text"] = _guide_text()
	out["tipsy_changing"] = tipsy_changing
	out["tipsy_direction"] = tipsy_direction
	out["tipsy_change_seq"] = tipsy_change_seq
	out["tipsy_change_source"] = tipsy_change_source
	out["tipsy_changed_by_empty"] = false
	out["block_requires_release"] = combat.block_requires_release
	out["block_exhausted"] = combat.block_exhausted
	out["block_can_restart"] = combat.block_can_start() and player != null and not player.block_needs_release and player.block_rearm_cd <= 0.0
	out["block_stop_reason"] = combat.block_last_stop_reason
	out["block_rearm_remaining"] = snappedf(player.block_rearm_cd, 0.01) if player != null else 0.0
	out["block_needs_release"] = player.block_needs_release if player != null else false
	out["block_hold_decay_time"] = GameConfig.BLOCK_HOLD_DECAY_TIME
	out["block_recover_time"] = GameConfig.BLOCK_RECOVER_TIME
	out["block_rearm_delay"] = GameConfig.BLOCK_REARM_DELAY
	out["hud_bars"] = combat_pres.get_bar_flags() if combat_pres != null and combat_pres.has_method("get_bar_flags") else {}
	out["player_actions_enabled"] = player.actions_enabled if player != null else false
	out["player_move_speed_mult"] = player.move_speed_mult if player != null else 1.0
	out["perfect_dodge_count"] = player.perfect_dodge_count if player != null else 0
	out["last_perfect_dodge"] = player.last_perfect_dodge.duplicate(true) if player != null else {}
	out["boss_arena"] = {
		"center": GameConfig.BOSS_ARENA_CENTER,
		"entry": GameConfig.BOSS_ARENA_ENTRY_POS,
		"platform": GameConfig.BOSS_PLATFORM_POS,
		"eave": GameConfig.BOSS_EAVE_POS,
		"inside": _boss_arena_entered,
	}
	out["block_decay"] = {
		"hold_decay_time": GameConfig.BLOCK_HOLD_DECAY_TIME,
		"recover_time": GameConfig.BLOCK_RECOVER_TIME,
		"rearm_delay": GameConfig.BLOCK_REARM_DELAY,
		"effect": combat.block_effect,
		"effect_ratio": snappedf(combat.block_effect_mult(), 0.0001),
		"remaining_decay": snappedf(maxf(0.0, (1.0 - combat.block_effect) * GameConfig.BLOCK_HOLD_DECAY_TIME) if combat.blocking else 0.0, 0.01),
		"requires_release": combat.block_requires_release,
		"exhausted": combat.block_exhausted,
		"can_restart": combat.block_can_start() and player != null and not player.block_needs_release and player.block_rearm_cd <= 0.0,
		"stop_reason": combat.block_last_stop_reason,
		"rearm_remaining": snappedf(player.block_rearm_cd, 0.01) if player != null else 0.0,
		"exhaust_count": combat.block_exhaust_count,
		"break_count": combat.block_break_count,
		"last_event": combat.last_block_event.duplicate(true),
	}
	return out

func exploration_percent() -> float:
	if chapter1 == null:
		return 0.0
	return chapter1.exploration_percent()

func debug_set_exploration_percent(value: float) -> void:
	if chapter1 == null:
		return
	chapter1.set_exploration_percent(value)
	_update_goal()

func debug_complete_exploration() -> void:
	if chapter1 == null:
		return
	chapter1.debug_fill_exploration()
	_update_goal()

func get_chapter1_hooks() -> Dictionary:
	if chapter1 == null:
		return {}
	var out: Dictionary = chapter1.get_hooks()
	out["mainline_started"] = prologue != null and prologue.mainline_started
	out["player_attack_damage"] = _player_attack_damage()
	out["exploration_debug_fast_forward"] = GameConfig.DEBUG_EXPLORATION_FAST_FORWARD
	out["name_presets"] = PrologueConfig.NAME_PRESETS.duplicate()
	out["name_gender_split"] = PrologueConfig.NAME_GENDER_SPLIT
	out["name_custom_enabled"] = PrologueConfig.NAME_CUSTOM_ENABLED
	out["name_random_enabled"] = PrologueConfig.NAME_RANDOM_ENABLED
	out["male_presets"] = PrologueConfig.MALE_NAME_PRESETS.duplicate()
	out["female_presets"] = PrologueConfig.FEMALE_NAME_PRESETS.duplicate()
	out["name_random_pool"] = []
	out["name_list_shared"] = false
	out["name_list_source"] = PrologueConfig.NAME_LIST_SOURCE
	out["name_source_file"] = PrologueConfig.NAME_SOURCE_FILE
	out["name_source_lines"] = PrologueConfig.NAME_SOURCE_LINES
	out["name_appendix_raw"] = PrologueConfig.NAME_APPENDIX_RAW
	out["name_gender_rule_status"] = PrologueConfig.NAME_RULE_STATUS
	out["name_default_male"] = PrologueConfig.NAME_DEFAULT_MALE
	out["name_default_female"] = PrologueConfig.NAME_DEFAULT_FEMALE
	out["name_selected_gender"] = str(PrologueConfig.GENDERS[select_ui.gender_index]) if select_ui != null else ""
	out["selected_name"] = select_ui.name_text() if select_ui != null else ""
	out["name_selected_confirmed"] = prologue.player_name if prologue != null and prologue.confirmed else ""
	out["name_confirmed"] = prologue != null and prologue.confirmed
	out["name_unnamed"] = prologue == null or not prologue.confirmed
	out["name_applied"] = prologue.player_name if prologue != null and prologue.confirmed else ""
	out["flow_stage"] = prologue.flow_stage() if prologue != null else ""
	out["flow_stage_name"] = prologue.flow_stage_name() if prologue != null else ""
	out["system_panel_open"] = rulebook_open
	out["system_panel_tab_index"] = int(system_panel.tab_index) if system_panel != null else -1
	out["system_panel_tab_name"] = str(PrologueConfig.PANEL_TABS[int(system_panel.tab_index)]) if system_panel != null else ""
	out["mouse_mode_required"] = "visible" if _modal_requires_camera_lock() else "captured"
	out["mouse_mode"] = int(Input.mouse_mode)
	out["restart_api"] = "Main.restart_run(reload=true)"
	out["run_version"] = PrologueConfig.RUN_VERSION
	out["main_scene"] = PrologueConfig.MAIN_SCENE_PATH
	out["startup_from_fresh"] = PrologueConfig.STARTUP_FRESH_ON_LAUNCH
	out["startup_save_policy"] = PrologueConfig.STARTUP_SAVE_POLICY
	out["startup_save_discarded"] = prologue != null and prologue.startup_save_discarded
	out["prologue_phase"] = prologue.phase_name() if prologue != null else ""
	out["opening_active"] = prologue != null and prologue.opening_active
	out["keys_text"] = GameConfig.KEYS_TEXT
	return out

func _attack_target_valid(origin: Vector3, dir_n: Vector3, target_pos: Vector3) -> bool:
	if not attack_height_ok(origin.y, target_pos.y):
		return false
	var to: Vector3 = Vector3(target_pos.x - origin.x, 0.0, target_pos.z - origin.z)
	var dist: float = to.length()
	if dist > GameConfig.ATTACK_RANGE:
		return false
	if dist < 0.05:
		return true
	return dir_n.dot(to / dist) >= GameConfig.ATTACK_HALF_ANGLE_COS

func _update_goal() -> void:
	if hud == null:
		return
	if prologue != null and not prologue.mainline_started:
		hud.set_goal(prologue.task_text)
		return
	if phase == GamePhase.FINISHED:
		hud.set_goal(GameConfig.GOAL_FINISHED)
	elif phase == GamePhase.FIGHT:
		hud.set_goal(GameConfig.GOAL_FIGHT)
	elif frenzy_active:
		hud.set_goal(GOAL_FRENZY)
	elif recovered_broth_obtained:
		hud.set_goal(GameConfig.GOAL_PREPARE)
	elif pool_checked:
		if chapter1 != null and not chapter1.brew_ready:
			hud.set_goal(Chapter1Config.GOAL_EXPLORE % int(chapter1.exploration_percent()))
		else:
			hud.set_goal(GameConfig.GOAL_POOL_DIG)
	elif notice_read:
		hud.set_goal(GameConfig.GOAL_POOL)
	elif chen_talked:
		hud.set_goal(GameConfig.GOAL_NOTICE)
	else:
		hud.set_goal(GameConfig.GOAL_START)

func get_phase_name() -> String:
	return get_game_phase_name()

func get_game_phase_name() -> String:
	match phase:
		GamePhase.EXPLORE:
			return "EXPLORE"
		GamePhase.FIGHT:
			return "FIGHT"
		GamePhase.FINISHED:
			return "FINISHED"
		GamePhase.DEAD:
			return "DEAD"
	return "UNKNOWN"

func get_recovery_progress() -> Dictionary:
	return {
		"pips": recovery_pips,
		"max": GameConfig.RECOVERY_MAX_PIPS,
		"ratio": float(recovery_pips) / float(GameConfig.RECOVERY_MAX_PIPS),
		"in_role": in_role,
		"locked": frenzy_active,
		"timer": frenzy_timer,
		"total": frenzy_total,
		"tipsiness": int(round(combat.tipsy)) if combat != null else tipsiness,
		"duty_round": duty_round,
		"in_role_trigger_count": in_role_trigger_count,
		"taboo_settle_count": taboo_settle_count,
		"taboo_pip_gain_count": taboo_pip_gain_count,
	}

func _hud_label_texts(labels) -> Array:
	var out: Array = []
	if labels == null:
		return out
	for l in labels:
		if l != null and is_instance_valid(l):
			out.append(str(l.text))
	return out

func get_dialogue_hooks() -> Dictionary:
	var memory_stage: String = "idle"
	if dialogue_open and dialogue_source == "memory_villager":
		memory_stage = "showing"
	elif prologue != null and prologue.memory_talked:
		memory_stage = "done"
	return {
		"open": dialogue_open,
		"source": dialogue_source,
		"title": dialogue_title_text,
		"text": dialogue_body_text,
		"hint": dialogue_hint_text,
		"stage": ("showing" if dialogue_open else "closed"),
		"memory_stage": memory_stage,
		"memory_talked": prologue != null and prologue.memory_talked,
		"memory_text": PrologueConfig.MEMORY_VILLAGER_TEXT,
		"memory_lines": PrologueConfig.MEMORY_VILLAGER_TEXT.split("\n"),
		"controls_locked": player != null and player.controls_locked,
		"camera_input_locked": camera_rig != null and camera_rig.input_locked,
		"mouse_mode": int(Input.mouse_mode),
		"mouse_mode_intended": mouse_mode_intended,
		"mouse_mode_required": "visible" if dialogue_open else ("visible" if _modal_requires_camera_lock() else "captured"),
	}

func get_system_panel_hooks() -> Dictionary:
	if system_panel == null:
		return {"is_open": false, "tab_index": -1, "tabs": PrologueConfig.PANEL_TABS.duplicate()}
	return system_panel.get_hooks()

func get_ui_hooks() -> Dictionary:
	return {
		"memory_dialogue": get_dialogue_hooks(),
		"binding_completed": prologue != null and bool(prologue.pool_bound) and not bool(prologue.binding_active),
		"pool_bound": prologue != null and bool(prologue.pool_bound),
		"panel_demo_done": prologue != null and bool(prologue.panel_demo_done),
		"system_panel_open": rulebook_open,
		"system_panel": get_system_panel_hooks(),
		"system_panel_tab_index": int(system_panel.tab_index) if system_panel != null else -1,
		"system_panel_tab_name": str(PrologueConfig.PANEL_TABS[int(system_panel.tab_index)]) if system_panel != null else "",
		"mouse_mode": int(Input.mouse_mode),
		"mouse_mode_intended": mouse_mode_intended,
		"mouse_mode_required": "visible" if _modal_requires_camera_lock() else "captured",
		"camera_input_locked": camera_rig != null and camera_rig.input_locked,
		"hud_stage": hud_stage,
		"wake_well": prologue.get_wake_well_info() if prologue != null else {},
		"selection": select_ui.get_hooks() if select_ui != null else {},
		"names": {
			"gender_split": PrologueConfig.NAME_GENDER_SPLIT,
			"presets": PrologueConfig.NAME_PRESETS.duplicate(),
			"male_presets": PrologueConfig.MALE_NAME_PRESETS.duplicate(),
			"female_presets": PrologueConfig.FEMALE_NAME_PRESETS.duplicate(),
			"shared_list": false,
			"list_source": PrologueConfig.NAME_LIST_SOURCE,
			"appendix_raw": PrologueConfig.NAME_APPENDIX_RAW,
			"source_file": PrologueConfig.NAME_SOURCE_FILE,
			"source_lines": PrologueConfig.NAME_SOURCE_LINES,
			"rule_status": PrologueConfig.NAME_RULE_STATUS,
			"default_male": PrologueConfig.NAME_DEFAULT_MALE,
			"default_female": PrologueConfig.NAME_DEFAULT_FEMALE,
			"random_pool": [],
			"custom_enabled": PrologueConfig.NAME_CUSTOM_ENABLED,
			"random_enabled": PrologueConfig.NAME_RANDOM_ENABLED,
			"selected_gender": str(PrologueConfig.GENDERS[select_ui.gender_index]) if select_ui != null else "",
			"selected_name": select_ui.name_text() if select_ui != null else "",
			"selected_name_confirmed": prologue.player_name if prologue != null and prologue.confirmed else "",
			"confirmed": prologue != null and prologue.confirmed,
			"unnamed": prologue == null or not prologue.confirmed,
			"note": "作者最新名单：男 晏清/朗润/昭晖/景行/温叙，女 栖梧/归朴/安澜/灵均/望舒；不支持自命名",
		},
		"prologue": prologue.get_hooks() if prologue != null else {},
		"applied_name": prologue.player_name if prologue != null and prologue.confirmed else "",
		"name_unnamed": prologue == null or not prologue.confirmed,
		"flow_stage": prologue.flow_stage() if prologue != null else "",
		"flow_stage_name": prologue.flow_stage_name() if prologue != null else "",
		"damage_settled": chapter1.last_damage_settled if chapter1 != null else false,
		"last_attack_target": chapter1.last_attack_target if chapter1 != null else "",
		"last_attack_damage": chapter1.last_attack_damage if chapter1 != null else 0,
		"last_attack_hp_before": chapter1.last_attack_hp_before if chapter1 != null else 0,
		"last_attack_hp_after": chapter1.last_attack_hp_after if chapter1 != null else 0,
		"enemy_hp_ratios": chapter1.get_hooks().get("enemy_hp_ratios", {}) if chapter1 != null else {},
		"enemy_active_states": chapter1.get_hooks().get("enemy_active_states", {}) if chapter1 != null else {},
		"enemy_label_priorities": chapter1.get_hooks().get("enemy_label_priorities", {}) if chapter1 != null else {},
		"name_applied_ok": bool(prologue.get_hooks().get("name_applied_ok", false)) if prologue != null else false,
		"journal": journal.get_hooks() if journal != null else {},
		"combat": get_combat_hooks(),
	}
