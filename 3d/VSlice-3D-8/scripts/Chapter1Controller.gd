extends Node3D


const GameConfig = preload("res://scripts/GameConfig.gd")
const Chapter1Config = preload("res://scripts/Chapter1Config.gd")
const Chapter1Props = preload("res://scripts/Chapter1Props.gd")
const PropFactory = preload("res://scripts/PropFactory.gd")
const ExplorationSystem = preload("res://scripts/ExplorationSystem.gd")
const Chapter1Enemy = preload("res://scripts/Chapter1Enemy.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")

signal enemy_hit_player(damage: int, knock_dir: Vector3, kind: String, effect: String, bypass: bool)
signal exploration_changed(percent: float, tier: int, done: int, total: int)
signal tier_reward_granted(tier_value: float)
signal cellar_changed(in_cellar: bool)

var main = null
var player = null
var hud = null
var camera_rig = null
var prologue = null

var exploration = null
var enemies: Array = []
var npc_talked: Dictionary = {"baiwu": false, "qingyang": false, "laozhou": false}
var quest_ashou_started: bool = false
var ashou_found: bool = false
var truth_told: bool = false
var truth_hidden: bool = false
var straw_king_defeated: bool = false
var groom_defeated: bool = false
var groom_reward_granted: bool = false
var attack_flat: int = 0
var well_unlocked: bool = false
var well_marked: bool = false
var brew_ready: bool = false
var in_cellar: bool = false
var combat_enabled: bool = false
var chapter1_finished: bool = false
var truth_fragment: bool = false
var temple_altar_marked: bool = false
var highlight_point_id: String = ""
var next_unexplored_id: String = ""

var poison_timer: float = 0.0
var fade_active: bool = false
var fade_phase: String = ""
var fade_timer: float = 0.0
var fade_alpha: float = 0.0
var fade_pending_cellar: bool = false
var transition_count: int = 0
var reward_count: int = 0
var last_damage_settled: bool = false
var last_attack_target: String = ""
var last_attack_damage: int = 0
var last_attack_hp_before: int = 0
var last_attack_hp_after: int = 0
var damage_settled_count: int = 0

var _base_max_hp: int = -1
var _speed_base: float = -1.0
var _npc_labels: Dictionary = {}
var _well_marker: Label3D = null
var _well_mat: StandardMaterial3D = null
var _fade_rect: ColorRect = null
var _fade_layer: CanvasLayer = null
var _groom: Chapter1Enemy = null
var _straw_king: Chapter1Enemy = null
var _summon_seq: int = 0
var _hud_shown: bool = false
var _props: Dictionary = {}
var _npc_bodies: Dictionary = {}
var _summon_links: Array = []

const CELLAR_IDS: Array[String] = ["ch1_cellar_exit"]
const INTERACT_IDS: Array[String] = [
	"ch1_old_tree", "ch1_well", "ch1_back_path", "ch1_memory_villager",
	"ch1_ashou", "ch1_baiwu", "ch1_qingyang", "ch1_laozhou",
	"ch1_straw_king", "ch1_cellar_exit",
]
const DIALOGUE_SOURCES: Array[String] = [
	"ch1_memory_villager", "ch1_ashou", "ch1_ashou_locked",
	"ch1_baiwu", "ch1_qingyang", "ch1_laozhou",
	"ch1_chen_wait", "ch1_chen_found", "ch1_chen_truth",
]
const NPC_DIALOGUE_IDS: Array[String] = ["baiwu", "qingyang", "laozhou"]

func setup(main_node, player_node, hud_node, camera_node, prologue_node) -> void:
	main = main_node
	player = player_node
	hud = hud_node
	camera_rig = camera_node
	prologue = prologue_node
	exploration = ExplorationSystem.new()
	_build_props()
	_build_npcs()
	_build_cellar()
	_build_enemies()
	_build_fade()

func _mat(color: Color, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, emission: Color = Color.BLACK, energy: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _mat(color, emission, energy)
	parent.add_child(mi)
	return mi

func _table_prop(id: String, node_name: String) -> Node3D:
	var cfg: Dictionary = Chapter1Props.get_prop(id)
	if cfg.is_empty():
		push_error("Chapter1Props missing id: " + id)
		return null
	return PropFactory.build(self, cfg, node_name)

func _build_props() -> void:
	var tree: Node3D = _table_prop("old_tree", "Ch1_OldTree")
	_props["old_tree"] = tree
	if tree != null:
		var tree_label := _world_label(tree, "村口老槐树", 5.8, Color(0.86, 0.90, 0.80))
		_npc_labels["old_tree"] = tree_label

	var well: Node3D = _table_prop("well", "Ch1_Well")
	_props["well"] = well
	if well != null:
		for c in well.get_children():
			if c.has_meta("part_tag") and str(c.get_meta("part_tag")) == "hole":
				var hole_mi := c as MeshInstance3D
				if hole_mi != null:
					_well_mat = hole_mi.material_override as StandardMaterial3D
		_npc_labels["well"] = _world_label(well, "枯井 · 木板钉死", 1.35, Color(0.86, 0.84, 0.72))
		_npc_labels["well"].position.x = 2.6
		_well_marker = _world_label(well, "← 村东枯井（已标记）", 3.15, Color(0.98, 0.86, 0.46))
		_well_marker.position.x = -1.0
		_well_marker.visible = false

	var path: Node3D = _table_prop("back_path", "Ch1_BackPath")
	_props["back_path"] = path
	if path != null:
		_npc_labels["back_path"] = _world_label(path, "后山小径（雾封）", 2.0, Color(0.80, 0.84, 0.88))

	var yard: Node3D = _table_prop("yard", "Ch1_ThreshingYard")
	_props["yard"] = yard
	if yard != null:
		_npc_labels["yard"] = _world_label(yard, "晒谷场 · 稻草大王", 2.4, Color(0.96, 0.82, 0.52))

func _world_label(parent: Node3D, text: String, y: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 30
	l.pixel_size = 0.0052
	l.outline_size = 9
	l.outline_modulate = Color(0.05, 0.04, 0.03, 0.9)
	l.modulate = color
	l.position = Vector3(0.0, y, 0.0)
	l.visible = false
	parent.add_child(l)
	return l

func _npc_body(id: String, pos: Vector3, color: Color, head: Color, scale_y: float = 1.0) -> void:
	var root := Node3D.new()
	root.name = "Ch1_Npc_" + id
	root.position = pos
	add_child(root)
	_box(root, Vector3(0.56, 1.45 * scale_y, 0.44), Vector3(0.0, 0.725 * scale_y, 0.0), color)
	_box(root, Vector3(0.40, 0.40, 0.38), Vector3(0.0, 1.66 * scale_y, 0.0), head)
	var sb := StaticBody3D.new()
	sb.name = "Collision"
	sb.collision_layer = GameConfig.LAYER_WORLD
	sb.collision_mask = GameConfig.LAYER_WORLD
	root.add_child(sb)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.56, 1.9 * scale_y, 0.44)
	cs.shape = bs
	cs.position = Vector3(0.0, 0.95 * scale_y, 0.0)
	sb.add_child(cs)
	_npc_bodies[id] = root
	_npc_labels[id] = _world_label(root, "", 2.0, Color(0.94, 0.92, 0.82))

func _build_npcs() -> void:
	for npc in Chapter1Config.NPCS:
		var id: String = str(npc["id"])
		var body_color := Color(0.58, 0.52, 0.40)
		var head_color := Color(0.86, 0.78, 0.62)
		if id == "qingyang":
			body_color = Color(0.44, 0.50, 0.58)
			head_color = Color(0.84, 0.86, 0.88)
		elif id == "laozhou":
			body_color = Color(0.60, 0.44, 0.34)
			head_color = Color(0.90, 0.76, 0.60)
		_npc_body(id, npc["pos"], body_color, head_color)
		_npc_labels[id].text = str(npc["name"])
	var ashou_pos: Vector3 = Chapter1Config.ASHOU_POS
	_npc_body("ashou", ashou_pos, Color(0.82, 0.82, 0.86), Color(0.94, 0.94, 0.90), 0.66)
	_npc_labels["ashou"].text = "阿寿"
	var chen_root := Node3D.new()
	chen_root.name = "Ch1_ChenLabel"
	chen_root.position = GameConfig.CHEN_POS
	add_child(chen_root)
	_npc_labels["chen"] = _world_label(chen_root, "陈老栓", 2.15, Color(0.94, 0.84, 0.56))
	var mem_root := Node3D.new()
	mem_root.name = "Ch1_MemoryVillagerLabel"
	mem_root.position = PrologueConfig.MEMORY_VILLAGER_POS
	add_child(mem_root)
	_npc_labels["memory_villager"] = _world_label(mem_root, "失忆村民", 2.05, Color(0.76, 0.86, 0.90))

func _build_cellar() -> void:
	var root := Node3D.new()
	root.name = "Ch1_Cellar"
	add_child(root)

	var floor_body := StaticBody3D.new()
	floor_body.name = "CellarFloor"
	floor_body.position = Chapter1Config.CELLAR_ORIGIN + Vector3(0.0, -0.2, 0.0)
	floor_body.collision_layer = GameConfig.CAM_BLOCK_LAYER
	floor_body.collision_mask = GameConfig.LAYER_WORLD
	root.add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Chapter1Config.CELLAR_SIZE
	floor_mesh.mesh = fm
	floor_mesh.material_override = _mat(Color(0.14, 0.13, 0.15))
	floor_body.add_child(floor_mesh)
	var floor_col := CollisionShape3D.new()
	var fshape := BoxShape3D.new()
	fshape.size = Chapter1Config.CELLAR_SIZE
	floor_col.shape = fshape
	floor_body.add_child(floor_col)

	var h: float = Chapter1Config.CELLAR_WALL_HEIGHT
	var wall_color := Color(0.16, 0.15, 0.17)
	_add_cellar_wall(root, Vector3(14.6, h, 0.4), Chapter1Config.CELLAR_ORIGIN + Vector3(0.0, h * 0.5, -5.8), wall_color)
	_add_cellar_wall(root, Vector3(14.6, h, 0.4), Chapter1Config.CELLAR_ORIGIN + Vector3(0.0, h * 0.5, 5.8), wall_color)
	_add_cellar_wall(root, Vector3(0.4, h, 11.6), Chapter1Config.CELLAR_ORIGIN + Vector3(-6.8, h * 0.5, 0.0), wall_color)
	_add_cellar_wall(root, Vector3(0.4, h, 11.6), Chapter1Config.CELLAR_ORIGIN + Vector3(6.8, h * 0.5, 0.0), wall_color)

	var exit_root := Node3D.new()
	exit_root.position = Chapter1Config.CELLAR_EXIT_POS
	root.add_child(exit_root)
	_box(exit_root, Vector3(1.0, 0.12, 0.7), Vector3(0.0, 0.06, 0.0), Color(0.40, 0.34, 0.24))
	_box(exit_root, Vector3(0.16, 2.2, 0.16), Vector3(-0.45, 1.1, 0.0), Color(0.46, 0.38, 0.24))
	_box(exit_root, Vector3(0.16, 2.2, 0.16), Vector3(0.45, 1.1, 0.0), Color(0.46, 0.38, 0.24))
	_box(exit_root, Vector3(1.05, 0.14, 0.16), Vector3(0.0, 2.2, 0.0), Color(0.52, 0.42, 0.26))
	var exit_label := _world_label(exit_root, "梯子 · 按 F 爬出", 2.6, Color(0.94, 0.88, 0.70))
	exit_label.visible = true

	var altar := Node3D.new()
	altar.position = Chapter1Config.CELLAR_ALTAR_POS
	root.add_child(altar)
	_box(altar, Vector3(1.6, 0.9, 0.8), Vector3(0.0, 0.45, 0.0), Color(0.28, 0.18, 0.20))
	_box(altar, Vector3(0.9, 0.3, 0.5), Vector3(0.0, 1.05, 0.0), Color(0.72, 0.16, 0.18), Color(0.9, 0.24, 0.22), 0.5)
	_box(altar, Vector3(0.22, 1.2, 0.22), Vector3(-0.7, 1.4, -0.2), Color(0.40, 0.22, 0.20))
	_box(altar, Vector3(0.30, 0.30, 0.30), Vector3(-0.7, 2.0, -0.2), Color(1.0, 0.72, 0.34), Color(1.0, 0.62, 0.24), 0.9)
	var veil_label := _world_label(altar, "没送出去的红盖头（占位）", 2.5, Color(1.0, 0.72, 0.68))
	veil_label.visible = true
	var altar_body := StaticBody3D.new()
	altar_body.name = "CellarAltarCollision"
	altar_body.collision_layer = GameConfig.LAYER_WORLD
	altar_body.collision_mask = GameConfig.LAYER_WORLD
	altar.add_child(altar_body)
	var altar_cs := CollisionShape3D.new()
	var altar_bs := BoxShape3D.new()
	altar_bs.size = Vector3(1.6, 1.1, 0.8)
	altar_cs.shape = altar_bs
	altar_cs.position = Vector3(0.0, 0.55, 0.0)
	altar_body.add_child(altar_cs)
	_props["cellar_altar"] = altar

	var light_cfg: Dictionary = Chapter1Props.ISOLATED_REAL_LIGHTS[0]
	var light := OmniLight3D.new()
	light.name = str(light_cfg["node_name"])
	light.position = light_cfg["pos"]
	light.light_color = light_cfg["color"]
	light.light_energy = float(light_cfg["energy"])
	light.omni_range = float(light_cfg["range"])
	light.set_meta("isolated_zone", "cellar")
	root.add_child(light)

func _add_cellar_wall(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.collision_layer = GameConfig.LAYER_WORLD
	sb.collision_mask = GameConfig.LAYER_WORLD
	parent.add_child(sb)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(color)
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)

func _build_enemies() -> void:
	for spec in Chapter1Config.ENEMY_SPECS:
		var e: Chapter1Enemy = Chapter1Enemy.new()
		e.name = "Ch1Enemy_" + str(spec["id"])
		add_child(e)
		e.setup(str(spec["id"]), str(spec["kind"]), spec["pos"], player)
		e.set_bounds(Vector3.ZERO, Vector2(GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_Z))
		_wire_enemy(e)
		enemies.append(e)
		if str(spec["kind"]) == "straw_king":
			_straw_king = e

	_groom = Chapter1Enemy.new()
	_groom.name = "Ch1Enemy_groom"
	add_child(_groom)
	_groom.setup("ch1_groom", "groom", Chapter1Config.CELLAR_GROOM_POS, player)
	_groom.set_bounds(Chapter1Config.CELLAR_BOUNDS_CENTER, Chapter1Config.CELLAR_BOUNDS_HALF)
	_wire_enemy(_groom)

func _wire_enemy(e: Chapter1Enemy) -> void:
	e.hit_player.connect(_on_enemy_hit_player)
	e.died.connect(_on_enemy_died)
	e.summoned.connect(_on_enemy_summoned)

func _build_fade() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "Ch1Fade"
	_fade_layer.layer = 15
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.anchor_left = 0.0
	_fade_rect.anchor_top = 0.0
	_fade_rect.anchor_right = 1.0
	_fade_rect.anchor_bottom = 1.0
	_fade_rect.offset_left = 0.0
	_fade_rect.offset_top = 0.0
	_fade_rect.offset_right = 0.0
	_fade_rect.offset_bottom = 0.0
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.visible = false
	_fade_layer.add_child(_fade_rect)

func mainline_started() -> bool:
	return prologue != null and bool(prologue.mainline_started)

func exploration_percent() -> float:
	return exploration.percent()

func is_chapter1_ready() -> bool:
	return mainline_started()

func keeps_interaction_blocked() -> bool:
	return fade_active

func _dist_xz(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return sqrt(dx * dx + dz * dz)

func tick(delta: float) -> void:
	_update_fade(delta)
	_update_poison(delta)
	var ready: bool = mainline_started()
	if ready and not _hud_shown:
		_hud_shown = true
		_refresh_exploration_hud()
	for id in _npc_labels.keys():
		var l: Label3D = _npc_labels[id]
		if l == null or not is_instance_valid(l):
			continue
		var visible_now: bool = ready
		if id == "well":
			visible_now = ready
		if id == "yard":
			visible_now = ready and not straw_king_defeated
		if id == "back_path":
			visible_now = ready
		l.visible = visible_now
	if _well_marker != null:
		_well_marker.visible = well_marked and not well_unlocked
	if _well_mat != null:
		_well_mat.emission_enabled = true
		_well_mat.emission = Color(0.72, 0.62, 0.34)
		_well_mat.emission_energy_multiplier = 0.55 if well_unlocked else 0.0
	var well_label: Label3D = _npc_labels.get("well")
	if well_label != null:
		well_label.text = "枯井 · 按 F 进入" if well_unlocked else "枯井 · 木板钉死"
		well_label.modulate = Color(1.0, 0.88, 0.48) if well_unlocked else Color(0.86, 0.84, 0.72)
	for link in _summon_links:
		link["timer"] = float(link["timer"]) - delta
		var mi: MeshInstance3D = link["mesh"]
		if is_instance_valid(mi):
			var mat: StandardMaterial3D = mi.material_override as StandardMaterial3D
			if mat != null:
				mat.albedo_color.a = clampf(float(link["timer"]) / 1.2, 0.0, 1.0) * 0.85
			if float(link["timer"]) <= 0.0:
				mi.queue_free()
	for i in range(_summon_links.size() - 1, -1, -1):
		if float(_summon_links[i]["timer"]) <= 0.0:
			_summon_links.remove_at(i)
	_update_highlight(ready)

func _update_highlight(ready: bool) -> void:
	highlight_point_id = ""
	next_unexplored_id = ""
	if not ready or player == null:
		return
	var best_d: float = 8.0
	for p in Chapter1Config.EXPLORATION_POINTS:
		var id: String = str(p["id"])
		if exploration.is_explored(id):
			continue
		if next_unexplored_id == "":
			next_unexplored_id = id
		var d: float = _dist_xz(player.global_position, p["pos"])
		if d < best_d:
			best_d = d
			highlight_point_id = id

func set_combat_enabled(value: bool) -> void:
	if combat_enabled == value:
		return
	combat_enabled = value
	for e in enemies:
		if is_instance_valid(e):
			e.set_combat_enabled(value)
	if _groom != null and is_instance_valid(_groom):
		_groom.set_combat_enabled(value and in_cellar)

func _mark_point(id: String) -> bool:
	if not exploration.mark(id):
		return false
	_grant_rewards()
	_refresh_exploration_hud()
	var d: Dictionary = exploration.point_data(id)
	var hint: String = str(d.get("hint", ""))
	if hint != "" and hud != null:
		hud.show_toast(hint, 2.0)
	exploration_changed.emit(exploration.percent(), exploration.tier_level(), exploration.done_count(), exploration.total_count())
	return true

func _grant_rewards() -> void:
	for t in exploration.claim_rewards():
		reward_count += 1
		match int(t):
			25:
				_apply_stat_reward()
				if hud != null:
					hud.show_toast(Chapter1Config.TOAST_TIER_25, 2.6)
			50:
				well_marked = true
				if hud != null:
					hud.show_toast(Chapter1Config.TOAST_TIER_50, 2.6)
			75:
				well_unlocked = true
				if hud != null:
					hud.show_toast(Chapter1Config.TOAST_TIER_75, 2.8)
				_refresh_goal_hint()
			100:
				brew_ready = true
				if hud != null:
					hud.show_toast(Chapter1Config.TOAST_TIER_100, 3.0)
				_refresh_goal_hint()
			_:
				pass
		tier_reward_granted.emit(t)

func _apply_stat_reward() -> void:
	if player == null:
		return
	if _base_max_hp < 0:
		_base_max_hp = player.max_hp
	player.max_hp += Chapter1Config.REWARD_HP_BONUS
	player.hp = mini(player.hp + Chapter1Config.REWARD_HP_BONUS, player.max_hp)
	attack_flat += Chapter1Config.REWARD_ATTACK_BONUS
	if hud != null:
		hud.set_hp(player.hp, player.max_hp)
	if main != null and main.has_method("_on_player_hp_changed"):
		main._on_player_hp_changed(player.hp, player.max_hp)

func _refresh_exploration_hud() -> void:
	if hud == null:
		return
	hud.set_exploration(
		exploration.percent_int(),
		exploration.tier_level(),
		exploration.done_count(),
		exploration.total_count(),
		exploration.next_tier_label()
	)

func _refresh_goal_hint() -> void:
	if main != null and main.has_method("_update_goal"):
		main._update_goal()

func debug_fill_exploration() -> void:
	for id in exploration.point_ids():
		exploration.mark(str(id))
	_grant_rewards()
	_refresh_exploration_hud()
	exploration_changed.emit(exploration.percent(), exploration.tier_level(), exploration.done_count(), exploration.total_count())

func set_exploration_percent(value: float) -> void:
	exploration.reset_all()
	var target: float = clampf(value, 0.0, 100.0)
	for p in Chapter1Config.EXPLORATION_POINTS:
		if exploration.percent() >= target - 0.001:
			break
		exploration.mark(str(p["id"]))
	_grant_rewards()
	_refresh_exploration_hud()

func handles_interact_id(id: String) -> bool:
	return INTERACT_IDS.has(id) or id.begins_with("ch1_field_dummy:")

func can_enemy_auto_activate(e: Node) -> bool:
	if not mainline_started() or not combat_enabled or fade_active:
		return false
	if e == null or not is_instance_valid(e) or bool(e.get("dead")):
		return false
	if e.has_meta("summon"):
		return true
	if _groom != null and is_instance_valid(_groom) and _groom != e and bool(_groom.get("activated")) and not bool(_groom.get("dead")):
		return false
	for other in enemies:
		if other == e or not is_instance_valid(other) or bool(other.get("dead")):
			continue
		if bool(other.get("activated")):
			return false
	return true

func get_candidate() -> Dictionary:
	if not mainline_started() or player == null or fade_active:
		return {}
	if in_cellar:
		var dc: float = _dist_xz(player.global_position, Chapter1Config.CELLAR_EXIT_POS)
		if dc <= Chapter1Config.CELLAR_EXIT_RADIUS:
			return {"id": "ch1_cellar_exit", "prompt": "按 F 爬出枯井", "dist": dc}
		return {}
	var p: Vector3 = player.global_position
	var best: Dictionary = {}
	var best_dist: float = 999.0
	for entry in _candidate_specs():
		var id: String = str(entry.get("id", ""))
		var pos: Vector3 = entry.get("pos", Vector3.ZERO)
		var radius: float = float(entry.get("radius", 0.0))
		if radius <= 0.0:
			continue
		var d: float = _dist_xz(p, pos)
		if d > radius or d >= best_dist:
			continue
		best_dist = d
		best = {"id": id, "prompt": str(entry.get("prompt", "")), "dist": d}
	return best

func _candidate_specs() -> Array:
	var out: Array = []
	out.append({"id": "ch1_old_tree", "pos": Chapter1Config.OLD_TREE_POS, "radius": 2.0, "prompt": "按 F 看村口老槐树"})
	out.append({"id": "ch1_back_path", "pos": Chapter1Config.BACK_PATH_POS, "radius": 2.2, "prompt": "按 F 看后山小径"})
	var well_prompt: String = "按 F 下枯井地窖" if well_unlocked else "按 F 看枯井（木板钉死 · 需探索度 75%）"
	out.append({"id": "ch1_well", "pos": Chapter1Config.WELL_POS, "radius": Chapter1Config.WELL_INTERACT_RADIUS, "prompt": well_prompt})
	out.append({"id": "ch1_memory_villager", "pos": PrologueConfig.MEMORY_VILLAGER_POS, "radius": PrologueConfig.MEMORY_VILLAGER_RADIUS, "prompt": PrologueConfig.MEMORY_VILLAGER_PROMPT})
	var ashou_prompt: String = "按 F 和阿寿说话"
	if ashou_found:
		ashou_prompt = "按 F 再和阿寿说话"
	out.append({"id": "ch1_ashou", "pos": Chapter1Config.ASHOU_POS, "radius": Chapter1Config.ASHOU_RADIUS, "prompt": ashou_prompt})
	for npc in Chapter1Config.NPCS:
		var id: String = str(npc["id"])
		var prompt: String = str(npc["prompt"])
		if bool(npc_talked.get(id, false)):
			prompt = "按 F 再和%s说话" % str(npc["name"])
		out.append({"id": str(npc["interact"]), "pos": npc["pos"], "radius": float(npc["radius"]), "prompt": prompt})
	if _straw_king != null and not straw_king_defeated:
		var sp: String = "按 F 挑战稻草大王（精英）"
		if _straw_king.activated:
			sp = "稻草大王（精英 · 抓取连摔）"
		out.append({"id": "ch1_straw_king", "pos": _straw_king.global_position, "radius": 2.8, "prompt": sp})
	for e in enemies:
		if not is_instance_valid(e) or e.dead:
			continue
		if str(e.kind) != "field_dummy" or bool(e.activated):
			continue
		out.append({"id": "ch1_field_dummy:" + str(e.enemy_id), "pos": e.global_position, "radius": 2.4, "prompt": "按 F 挑战田埂假人（试打）"})
	return out

func interact(id: String) -> bool:
	if not mainline_started() or fade_active:
		return false
	match id:
		"ch1_old_tree":
			_mark_point("old_tree")
			return true
		"ch1_back_path":
			_mark_point("back_path")
			return true
		"ch1_well":
			return _interact_well()
		"ch1_cellar_exit":
			_begin_cellar_transition(false)
			return true
		"ch1_memory_villager":
			_mark_point("memory_villager")
			_open_dialogue("ch1_memory_villager", PrologueConfig.MEMORY_VILLAGER_TITLE, PrologueConfig.MEMORY_VILLAGER_TEXT, Chapter1Config.DIALOGUE_NPC_HINT)
			return true
		"ch1_ashou":
			return _interact_ashou()
		"ch1_baiwu", "ch1_qingyang", "ch1_laozhou":
			var npc_id: String = id.substr(4)
			var npc: Dictionary = _npc_data(npc_id)
			_open_dialogue(id, str(npc.get("title", "")), str(npc.get("text", "")), Chapter1Config.DIALOGUE_NPC_HINT)
			return true
		"ch1_straw_king":
			return _interact_straw_king()
	if id.begins_with("ch1_field_dummy:"):
		return _interact_field_dummy(id.substr("ch1_field_dummy:".length()))
	return false

func _interact_field_dummy(enemy_id: String) -> bool:
	for e in enemies:
		if not is_instance_valid(e) or str(e.enemy_id) != enemy_id or bool(e.dead):
			continue
		if bool(e.activated):
			return true
		if bool(e.activate(player)):
			if hud != null:
				hud.show_toast("田埂假人：按左键或 Q/E 试打（30 秒内可结束）", 2.4)
			return true
	return false

func _npc_data(id: String) -> Dictionary:
	for npc in Chapter1Config.NPCS:
		if str(npc["id"]) == id:
			return npc
	return {}

func _interact_well() -> bool:
	_mark_point("well")
	if not well_unlocked:
		if hud != null:
			hud.show_toast(Chapter1Config.TOAST_WELL_LOCKED % exploration.percent_int(), 2.4)
		return true
	_begin_cellar_transition(true)
	return true

func _interact_ashou() -> bool:
	if not bool(main.chen_talked):
		_open_dialogue("ch1_ashou_locked", Chapter1Config.DIALOGUE_ASHOU_LOCKED_TITLE, Chapter1Config.DIALOGUE_ASHOU_LOCKED_TEXT, Chapter1Config.DIALOGUE_NPC_HINT)
		if hud != null:
			hud.show_toast(Chapter1Config.TOAST_ASHOU_LOCKED, 2.0)
		return true
	_open_dialogue("ch1_ashou", Chapter1Config.DIALOGUE_ASHOU_TITLE, Chapter1Config.DIALOGUE_ASHOU_TEXT, Chapter1Config.DIALOGUE_NPC_HINT)
	return true

func _interact_straw_king() -> bool:
	if _straw_king == null or straw_king_defeated:
		return false
	if _straw_king.activated:
		return true
	if _straw_king.activate(player):
		if hud != null:
			hud.show_toast(Chapter1Config.TOAST_STRAW_CHALLENGE, 2.8)
	return true

func _open_dialogue(source: String, title: String, text: String, hint: String) -> void:
	if main != null and main.has_method("open_prologue_dialogue"):
		main.open_prologue_dialogue(source, title, text, hint)

func owns_dialogue(source: String) -> bool:
	return DIALOGUE_SOURCES.has(source)

func on_dialogue_confirmed(source: String) -> void:
	match source:
		"ch1_memory_villager":
			_mark_point("memory_villager")
		"ch1_ashou":
			if not ashou_found:
				ashou_found = true
				_mark_point("ashou")
				if hud != null:
					hud.show_toast(Chapter1Config.TOAST_ASHOU_FOUND, 2.6)
		"ch1_baiwu", "ch1_qingyang", "ch1_laozhou":
			var npc_id: String = source.substr(4)
			npc_talked[npc_id] = true
			_check_three_npcs()
		_:
			pass

func on_dialogue_cancelled(source: String) -> bool:
	if source == "ch1_chen_truth":
		truth_hidden = true
		if hud != null:
			hud.show_toast(Chapter1Config.TOAST_TRUTH_HIDDEN, 2.8)
		return true
	return false

func _check_three_npcs() -> void:
	for id in NPC_DIALOGUE_IDS:
		if not bool(npc_talked.get(id, false)):
			return
	if _mark_point("three_npcs") and hud != null:
		hud.show_toast(Chapter1Config.TOAST_NPC_THREE_DONE, 2.2)

func open_chen_followup() -> bool:
	if not mainline_started():
		return false
	if ashou_found and bool(main.recovered_broth_obtained) and not (truth_told or truth_hidden):
		_open_dialogue("ch1_chen_truth", Chapter1Config.DIALOGUE_CHEN_TRUTH_TITLE, Chapter1Config.DIALOGUE_CHEN_TRUTH_TEXT, Chapter1Config.DIALOGUE_TRUTH_HINT)
		return true
	if ashou_found:
		_open_dialogue("ch1_chen_found", Chapter1Config.DIALOGUE_CHEN_FOUND_TITLE, Chapter1Config.DIALOGUE_CHEN_FOUND_TEXT, Chapter1Config.DIALOGUE_CHEN_HINT)
		return true
	_open_dialogue("ch1_chen_wait", Chapter1Config.DIALOGUE_CHEN_WAIT_TITLE, Chapter1Config.DIALOGUE_CHEN_WAIT_TEXT, Chapter1Config.DIALOGUE_CHEN_HINT)
	return true

func on_chen_talked() -> void:
	quest_ashou_started = true
	_mark_point("chen")
	if hud != null:
		hud.show_toast(Chapter1Config.TOAST_CHEN_ASHOU_START, 2.6)

func on_notice_read() -> void:
	_mark_point("notice")

func on_pool_checked() -> void:
	_mark_point("pool")

func on_shrine_altar_interacted() -> void:
	if temple_altar_marked:
		return
	temple_altar_marked = true
	_mark_point("shrine_altar")

func on_truth_told() -> void:
	truth_told = true
	if hud != null:
		hud.show_toast(Chapter1Config.TOAST_TRUTH_TOLD, 3.0)

func handle_player_attack(origin: Vector3, dir: Vector3) -> String:
	last_damage_settled = false
	last_attack_target = ""
	last_attack_damage = 0
	if not mainline_started() or fade_active:
		return ""
	var dir_n: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if dir_n.length_squared() < 0.0001:
		dir_n = Vector3(0.0, 0.0, -1.0)
	dir_n = dir_n.normalized()
	var best = null
	var best_dist: float = 999.0
	var pool: Array = []
	pool.append_array(enemies)
	if _groom != null:
		pool.append(_groom)
	for e in pool:
		if not is_instance_valid(e) or e.dead:
			continue
		if not e.activated:
			if bool(e.params.get("manual_only", false)):
				continue
			if e.global_position.distance_to(player.global_position) > 2.6:
				continue
			e.activate(player)
		if in_cellar != (e == _groom):
			continue
		var tpos: Vector3 = e.global_position
		if main != null and main.has_method("attack_height_ok") and not bool(main.attack_height_ok(origin.y, tpos.y)):
			continue
		var to: Vector3 = Vector3(tpos.x - origin.x, 0.0, tpos.z - origin.z)
		var dist: float = to.length()
		if dist > GameConfig.ATTACK_RANGE or dist >= best_dist:
			continue
		if dist >= 0.05 and dir_n.dot(to / dist) < GameConfig.ATTACK_HALF_ANGLE_COS:
			continue
		best_dist = dist
		best = e
	if best == null:
		return ""
	if not bool(best.activated) and not bool(best.dead):
		best.activate(player)
	if not bool(best.active):
		return ""
	var knock: Vector3 = best.global_position - origin
	knock.y = 0.0
	if knock.length_squared() > 0.0001:
		knock = knock.normalized()
	else:
		knock = dir_n
	var hp_before: int = int(best.hp)
	var actual: int = int(best.take_damage(_attack_damage(), knock))
	if actual <= 0:
		return ""
	last_damage_settled = true
	last_attack_target = str(best.enemy_id)
	last_attack_damage = actual
	last_attack_hp_before = hp_before
	last_attack_hp_after = int(best.hp)
	damage_settled_count += 1
	return last_attack_target

func owns_enemy(e: Node) -> bool:
	if e == null or not is_instance_valid(e):
		return false
	return enemies.has(e) or e == _groom

func record_damage_settled(e: Node, amount: int, hp_before: int, hp_after: int) -> void:
	if not owns_enemy(e) or amount <= 0:
		return
	last_damage_settled = true
	last_attack_target = str(e.get("enemy_id"))
	if last_attack_target == "" and e == _groom:
		last_attack_target = "ch1_groom"
	last_attack_damage = amount
	last_attack_hp_before = hp_before
	last_attack_hp_after = hp_after
	damage_settled_count += 1

func _attack_damage() -> int:
	var base: int = GameConfig.ATTACK_DAMAGE
	if main != null and main.has_method("_player_hit_damage"):
		base = int(main._player_hit_damage())
	elif main != null and main.has_method("_player_attack_damage"):
		base = int(main._player_attack_damage())
	return maxi(1, base + attack_flat)

func get_combat_targets() -> Array:
	var out: Array = []
	for e in enemies:
		if not is_instance_valid(e) or bool(e.dead) or not bool(e.activated):
			continue
		if in_cellar:
			continue
		out.append(e)
	if in_cellar and _groom != null and is_instance_valid(_groom) and not bool(_groom.dead) and bool(_groom.activated):
		out.append(_groom)
	return out

func has_active_combat() -> bool:
	for e in enemies:
		if is_instance_valid(e) and not bool(e.dead) and bool(e.activated):
			return true
	if _groom != null and is_instance_valid(_groom) and not bool(_groom.dead) and bool(_groom.activated):
		return true
	return false

func _on_enemy_hit_player(damage: int, knock_dir: Vector3, kind: String, effect: String, bypass: bool) -> void:
	enemy_hit_player.emit(damage, knock_dir, kind, effect, bypass)

func _on_enemy_died(e: Node) -> void:
	if e == null or not is_instance_valid(e):
		return
	var kind: String = str(e.get("kind"))
	if kind == "straw_king":
		straw_king_defeated = true
		_mark_point("straw_king")
		if hud != null:
			hud.show_toast(Chapter1Config.TOAST_STRAW_DEFEATED, 2.8)
	elif kind == "groom":
		groom_defeated = true
		if not groom_reward_granted:
			groom_reward_granted = true
			if hud != null:
				hud.show_toast(Chapter1Config.TOAST_GROOM_DEFEATED, 3.0)

func _on_enemy_summoned(origin: Vector3, kind: String) -> void:
	var alive_summons: int = 0
	for e in enemies:
		if is_instance_valid(e) and not e.dead and bool(e.get_meta("summon", false)):
			alive_summons += 1
	if alive_summons >= 1:
		return
	_summon_seq += 1
	var e2: Chapter1Enemy = Chapter1Enemy.new()
	e2.name = "Ch1Enemy_summon_%d" % _summon_seq
	add_child(e2)
	var pos: Vector3 = origin + Vector3(1.4, 0.0, 1.0)
	pos.x = clampf(pos.x, -GameConfig.BOUNDARY_X + 0.5, GameConfig.BOUNDARY_X - 0.5)
	pos.z = clampf(pos.z, -GameConfig.BOUNDARY_Z + 0.5, GameConfig.BOUNDARY_Z - 0.5)
	e2.setup("ch1_summon_%d" % _summon_seq, kind, pos, player)
	e2.set_bounds(Vector3.ZERO, Vector2(GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_Z))
	e2.set_meta("summon", true)
	_wire_enemy(e2)
	enemies.append(e2)
	e2.set_combat_enabled(combat_enabled)
	e2.activate(player)
	var delta_pos: Vector3 = pos - origin
	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.08, maxf(delta_pos.length(), 0.1))
	beam.mesh = bm
	beam.position = (origin + pos) * 0.5 + Vector3(0.0, 1.1, 0.0)
	add_child(beam)
	beam.look_at(beam.global_position + delta_pos, Vector3.UP)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.98, 0.78, 0.44, 0.85)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.emission_enabled = true
	bmat.emission = Color(0.98, 0.72, 0.36)
	bmat.emission_energy_multiplier = 1.2
	beam.material_override = bmat
	_summon_links.append({"mesh": beam, "timer": 1.2})

func apply_poison(duration: float) -> void:
	if player == null:
		return
	if _speed_base < 0.0:
		_speed_base = player.speed_mult
	poison_timer = maxf(poison_timer, duration)
	player.speed_mult = _speed_base * Chapter1Config.POISON_SPEED_MULT

func _update_poison(delta: float) -> void:
	if poison_timer <= 0.0:
		return
	poison_timer = maxf(0.0, poison_timer - delta)
	if poison_timer <= 0.0 and _speed_base >= 0.0:
		if player != null:
			player.speed_mult = _speed_base
		_speed_base = -1.0

func _begin_cellar_transition(to_cellar: bool) -> void:
	if fade_active:
		return
	fade_active = true
	fade_phase = "out"
	fade_timer = 0.0
	fade_alpha = 0.0
	fade_pending_cellar = to_cellar
	transition_count += 1
	if _fade_rect != null:
		_fade_rect.visible = true
		_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	if player != null:
		player.controls_locked = true
		player.velocity = Vector3.ZERO
	if camera_rig != null and camera_rig.has_method("set_input_locked"):
		camera_rig.set_input_locked(true)

func _update_fade(delta: float) -> void:
	if not fade_active:
		return
	fade_timer += delta
	match fade_phase:
		"out":
			fade_alpha = clampf(fade_timer / maxf(Chapter1Config.FADE_OUT_TIME, 0.001), 0.0, 1.0)
			if fade_timer >= Chapter1Config.FADE_OUT_TIME:
				_apply_cellar_switch(fade_pending_cellar)
				fade_phase = "hold"
				fade_timer = 0.0
		"hold":
			fade_alpha = 1.0
			if fade_timer >= Chapter1Config.FADE_HOLD_TIME:
				fade_phase = "in"
				fade_timer = 0.0
		"in":
			fade_alpha = 1.0 - clampf(fade_timer / maxf(Chapter1Config.FADE_IN_TIME, 0.001), 0.0, 1.0)
			if fade_timer >= Chapter1Config.FADE_IN_TIME:
				_end_cellar_transition()
	if _fade_rect != null:
		_fade_rect.color = Color(0.0, 0.0, 0.0, fade_alpha)
		_fade_rect.visible = fade_alpha > 0.001

func _apply_cellar_switch(to_cellar: bool) -> void:
	in_cellar = to_cellar
	if to_cellar:
		if player != null:
			player.global_position = Chapter1Config.CELLAR_ENTRY_POS
			player.velocity = Vector3.ZERO
			player.bounds_center = Chapter1Config.CELLAR_BOUNDS_CENTER
			player.bounds_half = Chapter1Config.CELLAR_BOUNDS_HALF
			player.respawn_pos = Chapter1Config.CELLAR_ENTRY_POS
		if _groom != null and is_instance_valid(_groom) and not groom_defeated:
			_groom.reset_enemy()
			_groom.set_bounds(Chapter1Config.CELLAR_BOUNDS_CENTER, Chapter1Config.CELLAR_BOUNDS_HALF)
			_groom.set_combat_enabled(combat_enabled)
			_groom.activate(player)
			if hud != null:
				hud.show_toast(Chapter1Config.TOAST_GROOM_WAKE, 2.8)
		elif hud != null:
			hud.show_toast(Chapter1Config.TOAST_CELLAR_ENTER, 2.2)
	else:
		if player != null:
			player.global_position = Chapter1Config.WELL_POS + Vector3(0.0, 0.0, -1.8)
			player.velocity = Vector3.ZERO
			player.bounds_center = Vector3.ZERO
			player.bounds_half = Vector2(GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_Z)
			player.respawn_pos = GameConfig.PLAYER_SPAWN_POS
		if _groom != null and is_instance_valid(_groom) and not _groom.dead:
			_groom.active = false
			_groom.activated = false
			_groom.state = "DORMANT"
			_groom.reset_enemy()
		if hud != null:
			hud.show_toast(Chapter1Config.TOAST_CELLAR_EXIT, 2.0)
	cellar_changed.emit(in_cellar)

func _end_cellar_transition() -> void:
	fade_active = false
	fade_phase = ""
	fade_alpha = 0.0
	if _fade_rect != null:
		_fade_rect.visible = false
		_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	if player != null:
		player.controls_locked = false
	if camera_rig != null and camera_rig.has_method("set_input_locked"):
		camera_rig.set_input_locked(false)

func on_boss_sealed() -> void:
	chapter1_finished = true
	truth_fragment = true
	groom_reward_granted = groom_reward_granted or groom_defeated
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			e.despawn()
	enemies.clear()
	if _groom != null and is_instance_valid(_groom) and not _groom.dead:
		_groom.despawn()
	combat_enabled = false
	if in_cellar:
		in_cellar = false
		if player != null:
			player.bounds_center = Vector3.ZERO
			player.bounds_half = Vector2(GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_Z)
			player.respawn_pos = GameConfig.PLAYER_SPAWN_POS

func on_player_died() -> void:
	set_combat_enabled(false)
	for e in enemies:
		if is_instance_valid(e):
			e.set_combat_enabled(false)
	if _groom != null and is_instance_valid(_groom):
		_groom.set_combat_enabled(false)

func reset_run_state() -> void:
	reset_all()

func reset_all() -> void:
	exploration.reset_all()
	npc_talked = {"baiwu": false, "qingyang": false, "laozhou": false}
	quest_ashou_started = false
	ashou_found = false
	truth_told = false
	truth_hidden = false
	straw_king_defeated = false
	groom_defeated = false
	groom_reward_granted = false
	attack_flat = 0
	well_unlocked = false
	well_marked = false
	brew_ready = false
	in_cellar = false
	combat_enabled = false
	chapter1_finished = false
	truth_fragment = false
	temple_altar_marked = false
	highlight_point_id = ""
	next_unexplored_id = ""
	poison_timer = 0.0
	fade_active = false
	fade_phase = ""
	fade_timer = 0.0
	fade_alpha = 0.0
	fade_pending_cellar = false
	transition_count = 0
	reward_count = 0
	_summon_seq = 0
	_speed_base = -1.0
	if _fade_rect != null:
		_fade_rect.visible = false
	if player != null:
		if _base_max_hp > 0:
			player.max_hp = _base_max_hp
			player.hp = mini(player.hp, player.max_hp)
		player.bounds_center = Vector3.ZERO
		player.bounds_half = Vector2(GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_Z)
		player.respawn_pos = GameConfig.PLAYER_SPAWN_POS
	_base_max_hp = -1
	for e in enemies:
		if is_instance_valid(e):
			if bool(e.get_meta("summon", false)):
				e.despawn()
			else:
				e.reset_enemy()
	if _groom != null and is_instance_valid(_groom):
		_groom.reset_enemy()
	_hud_shown = false
	if hud != null:
		hud.reset_exploration()

func _enemy_hooks() -> Array:
	var out: Array = []
	for e in enemies:
		if is_instance_valid(e):
			out.append(e.get_hooks())
	if _groom != null and is_instance_valid(_groom):
		out.append(_groom.get_hooks())
	return out

func _npc_states() -> Array:
	var out: Array = []
	for npc in Chapter1Config.NPCS:
		var id: String = str(npc["id"])
		out.append({
			"id": id,
			"name": str(npc["name"]),
			"pos": [float(npc["pos"].x), float(npc["pos"].y), float(npc["pos"].z)],
			"radius": float(npc["radius"]),
			"talked": bool(npc_talked.get(id, false)),
			"interact": str(npc["interact"]),
		})
	out.append({
		"id": "chen",
		"name": "陈老栓",
		"pos": [GameConfig.CHEN_POS.x, GameConfig.CHEN_POS.y, GameConfig.CHEN_POS.z],
		"radius": GameConfig.INTERACT_RADIUS_CHEN,
		"talked": bool(main.chen_talked) if main != null else false,
		"side_state": _chen_side_state(),
		"interact": "chen",
	})
	out.append({
		"id": "ashou",
		"name": "阿寿",
		"pos": [Chapter1Config.ASHOU_POS.x, Chapter1Config.ASHOU_POS.y, Chapter1Config.ASHOU_POS.z],
		"radius": float(Chapter1Config.ASHOU_RADIUS),
		"talked": ashou_found,
		"quest_started": quest_ashou_started,
		"interact": "ch1_ashou",
	})
	out.append({
		"id": "well",
		"name": "村东枯井",
		"pos": [Chapter1Config.WELL_POS.x, Chapter1Config.WELL_POS.y, Chapter1Config.WELL_POS.z],
		"radius": float(Chapter1Config.WELL_INTERACT_RADIUS),
		"unlocked": well_unlocked,
		"marked": well_marked,
		"interact": "ch1_well",
	})
	return out

func _chen_side_state() -> String:
	if truth_told:
		return "TOLD"
	if truth_hidden:
		return "HIDDEN"
	if ashou_found:
		return "ASHOU_FOUND"
	if quest_ashou_started:
		return "WAITING_ASHOU"
	return "NOT_STARTED"

func get_hooks() -> Dictionary:
	var ex: Dictionary = exploration.get_hooks()
	var alive: int = 0
	var kinds: Array = []
	var states: Array = []
	var hp_ratios: Dictionary = {}
	var active_states: Dictionary = {}
	var label_priorities: Dictionary = {}
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			alive += 1
			kinds.append(str(e.kind))
			states.append({
				"id": str(e.enemy_id), "kind": str(e.kind), "state": str(e.state), "hp": int(e.hp), "max_hp": int(e.max_hp),
				"hp_ratio": float(e.get_hp_ratio()), "active": bool(e.activated), "label_priority": 100 if bool(e.is_elite) else (60 if bool(e.activated) else 20),
			})
			hp_ratios[str(e.enemy_id)] = float(e.get_hp_ratio())
			active_states[str(e.enemy_id)] = bool(e.activated)
			label_priorities[str(e.enemy_id)] = 100 if bool(e.is_elite) else (60 if bool(e.activated) else 20)
	if _groom != null and is_instance_valid(_groom) and not _groom.dead:
		alive += 1
		kinds.append("groom")
		states.append({
			"id": "ch1_groom", "kind": "groom", "state": str(_groom.state), "hp": int(_groom.hp), "max_hp": int(_groom.max_hp),
			"hp_ratio": float(_groom.get_hp_ratio()), "active": bool(_groom.activated), "label_priority": 100 if bool(_groom.is_elite) else (60 if bool(_groom.activated) else 20),
		})
		hp_ratios["ch1_groom"] = float(_groom.get_hp_ratio())
		active_states["ch1_groom"] = bool(_groom.activated)
		label_priorities["ch1_groom"] = 100 if bool(_groom.is_elite) else (60 if bool(_groom.activated) else 20)
	var out: Dictionary = {
		"exploration_percent": ex["exploration_percent"],
		"exploration_percent_int": ex["exploration_percent_int"],
		"exploration_weight_done": ex["exploration_weight_done"],
		"exploration_weight_total": ex["exploration_weight_total"],
		"exploration_done_count": ex["exploration_done_count"],
		"exploration_total_count": ex["exploration_total_count"],
		"exploration_tier": ex["exploration_tier"],
		"exploration_next_tier": ex["exploration_next_tier"],
		"exploration_points": ex["exploration_points"],
		"exploration_pending": ex["exploration_pending"],
		"exploration_rewards": ex["exploration_rewards"],
		"exploration_highlight": highlight_point_id,
		"exploration_next_unexplored": next_unexplored_id,
		"exploration_reward_state": {
			"tier_25": bool(exploration.reward_granted(25.0)),
			"tier_50": bool(exploration.reward_granted(50.0)),
			"tier_75": bool(exploration.reward_granted(75.0)),
			"tier_100": bool(exploration.reward_granted(100.0)),
			"reward_count": reward_count,
			"attack_flat": attack_flat,
		},
		"npc_states": _npc_states(),
		"npc_baiwu_talked": bool(npc_talked.get("baiwu", false)),
		"npc_qingyang_talked": bool(npc_talked.get("qingyang", false)),
		"npc_laozhou_talked": bool(npc_talked.get("laozhou", false)),
		"chen_talked": bool(main.chen_talked) if main != null else false,
		"chen_side_state": _chen_side_state(),
		"ashou_found": ashou_found,
		"ashou_quest_started": quest_ashou_started,
		"truth_told": truth_told,
		"truth_hidden": truth_hidden,
		"ashou_position": [Chapter1Config.ASHOU_POS.x, Chapter1Config.ASHOU_POS.y, Chapter1Config.ASHOU_POS.z],
		"chen_position": [GameConfig.CHEN_POS.x, GameConfig.CHEN_POS.y, GameConfig.CHEN_POS.z],
		"well_position": [Chapter1Config.WELL_POS.x, Chapter1Config.WELL_POS.y, Chapter1Config.WELL_POS.z],
		"well_unlocked": well_unlocked,
		"well_marked": well_marked,
		"well_percent": exploration.percent(),
		"in_cellar": in_cellar,
		"cellar_entry": [Chapter1Config.CELLAR_ENTRY_POS.x, Chapter1Config.CELLAR_ENTRY_POS.y, Chapter1Config.CELLAR_ENTRY_POS.z],
		"cellar_exit": [Chapter1Config.CELLAR_EXIT_POS.x, Chapter1Config.CELLAR_EXIT_POS.y, Chapter1Config.CELLAR_EXIT_POS.z],
		"brew_ready": brew_ready,
		"brew_ready_percent": Chapter1Config.BREW_READY_PERCENT,
		"brew_blocked_toast": Chapter1Config.TOAST_BREW_NOT_READY,
		"straw_king_defeated": straw_king_defeated,
		"groom_defeated": groom_defeated,
		"groom_reward": "没送出去的红盖头" if groom_reward_granted else "",
		"enemy_count": enemies.size(),
		"enemies_alive": alive,
		"enemies": _enemy_hooks(),
		"enemy_kinds": kinds,
		"enemy_states": states,
		"enemy_hp_ratios": hp_ratios,
		"enemy_active_states": active_states,
		"enemy_label_priorities": label_priorities,
		"damage_settled": last_damage_settled,
		"last_attack_target": last_attack_target,
		"last_attack_damage": last_attack_damage,
		"last_attack_hp_before": last_attack_hp_before,
		"last_attack_hp_after": last_attack_hp_after,
		"damage_settled_count": damage_settled_count,
		"straw_king_state": str(_straw_king.state) if _straw_king != null and is_instance_valid(_straw_king) else "NONE",
		"groom_state": str(_groom.state) if _groom != null and is_instance_valid(_groom) else "NONE",
		"combat_enabled": combat_enabled,
		"chapter1_end_card": GameConfig.END_CARD_TEXT,
		"chapter1_end_shown": chapter1_finished,
		"truth_fragment": truth_fragment,
		"chapter1_finished": chapter1_finished,
		"cellar_transition": {
			"active": fade_active,
			"phase": fade_phase,
			"alpha": fade_alpha,
			"pending_cellar": fade_pending_cellar,
			"count": transition_count,
		},
		"poison_active": poison_timer > 0.0,
		"poison_timer": poison_timer,
		"attack_flat": attack_flat,
		"restart_target": "prologue_wake_spawn",
		"restart_requires_reselect": true,
		"debug_exploration_fast_forward": GameConfig.DEBUG_EXPLORATION_FAST_FORWARD,
		"map_size": {"ground_x": GameConfig.GROUND_SIZE_X, "ground_z": GameConfig.GROUND_SIZE_Z, "boundary_x": GameConfig.BOUNDARY_X, "boundary_z": GameConfig.BOUNDARY_Z},
		"map_regions": Chapter1Config.REGIONS.duplicate(true),
		"moon_fall": {
			"pos": [GameConfig.MOON_FALL_POS.x, GameConfig.MOON_FALL_POS.y, GameConfig.MOON_FALL_POS.z],
			"radius": GameConfig.MOON_FALL_RADIUS,
			"rise_base_y": GameConfig.MOON_RISE_BASE_Y,
			"rise_height_y": GameConfig.MOON_RISE_HEIGHT_Y,
			"beam_safe": true,
		},
	}
	return out
