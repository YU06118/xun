extends Node3D

const GameConfig = preload("res://scripts/GameConfig.gd")
const Chapter1Config = preload("res://scripts/Chapter1Config.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")

var _label_nodes: Array[Label3D] = []
var _plate_nodes: Array[MeshInstance3D] = []
var _ring_nodes: Array[MeshInstance3D] = []

func setup() -> void:
	_build_regions()
	_build_entity_marks()

func _mat(color: Color, alpha: float, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.emission_enabled = emission_energy > 0.0
	m.emission = color
	m.emission_energy_multiplier = emission_energy
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m

func _color_for(id: String) -> Color:
	match id:
		"village_gate":
			return Color(0.72, 0.62, 0.42)
		"village_road":
			return Color(0.78, 0.68, 0.46)
		"threshing_yard":
			return Color(0.92, 0.74, 0.36)
		"wine_pool":
			return Color(0.55, 0.76, 0.68)
		"shrine_arena":
			return Color(0.82, 0.40, 0.38)
		"well_east":
			return Color(0.50, 0.68, 0.82)
		"back_path":
			return Color(0.62, 0.68, 0.74)
		_:
			return Color(0.66, 0.68, 0.64)

func _label_offset(id: String, radius: float) -> Vector3:
	match id:
		"village_gate":
			return Vector3(0.0, 0.28, -radius * 0.72)
		"village_road":
			return Vector3(0.0, 0.28, -radius * 0.82)
		"threshing_yard":
			return Vector3(0.0, 0.28, radius * 0.82)
		"wine_pool":
			return Vector3(0.0, 0.28, radius * 0.76)
		"shrine_arena":
			return Vector3(-radius * 0.72, 0.28, radius * 0.52)
		"well_east":
			return Vector3(0.0, 0.28, -radius * 0.78)
		"back_path":
			return Vector3(0.0, 0.28, radius * 0.78)
		_:
			return Vector3(0.0, 0.28, radius * 0.72)

func _build_regions() -> void:
	for entry in Chapter1Config.REGIONS:
		var id: String = str(entry["id"])
		if id == "cellar":
			continue
		var pos: Vector3 = entry["pos"]
		var radius: float = float(entry["radius"])
		var base: Color = _color_for(id)
		var plate_mesh := CylinderMesh.new()
		plate_mesh.top_radius = radius
		plate_mesh.bottom_radius = radius
		plate_mesh.height = 0.02
		plate_mesh.radial_segments = 40
		var plate := MeshInstance3D.new()
		plate.name = "RegionPlate_" + id
		plate.mesh = plate_mesh
		plate.material_override = _mat(base, 0.085)
		plate.position = pos + Vector3(0.0, 0.012, 0.0)
		add_child(plate)
		_plate_nodes.append(plate)

		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = maxf(radius - 0.07, 0.1)
		ring_mesh.outer_radius = radius + 0.07
		ring_mesh.rings = 40
		ring_mesh.ring_segments = 6
		var ring := MeshInstance3D.new()
		ring.name = "RegionRing_" + id
		ring.mesh = ring_mesh
		ring.material_override = _mat(base, 0.38, 0.28)
		ring.position = pos + Vector3(0.0, 0.028, 0.0)
		add_child(ring)
		_ring_nodes.append(ring)

		var label := Label3D.new()
		label.name = "RegionLabel_" + id
		label.text = str(entry["name"])
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 16
		label.pixel_size = 0.0032
		label.outline_size = 8
		label.outline_modulate = Color(0.04, 0.04, 0.04, 0.92)
		label.modulate = base.lightened(0.30)
		label.position = pos + _label_offset(id, radius)
		add_child(label)
		_label_nodes.append(label)

func _mark_ring(name: String, pos: Vector3, radius: float, color: Color) -> void:
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = maxf(radius - 0.08, 0.1)
	ring_mesh.outer_radius = radius + 0.08
	ring_mesh.rings = 28
	ring_mesh.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.name = "EntityMark_" + name
	mi.mesh = ring_mesh
	mi.material_override = _mat(color, 0.60, 0.40)
	mi.position = Vector3(pos.x, 0.042, pos.z)
	add_child(mi)
	_ring_nodes.append(mi)

func _build_entity_marks() -> void:
	_mark_ring("old_tree", Chapter1Config.OLD_TREE_POS, 1.45, Color(0.52, 0.76, 0.48))
	_mark_ring("chen", GameConfig.CHEN_POS, 1.10, Color(0.94, 0.80, 0.46))
	_mark_ring("notice", GameConfig.NOTICE_POS, 1.10, Color(0.94, 0.80, 0.46))
	_mark_ring("memory_villager", PrologueConfig.MEMORY_VILLAGER_POS, 1.05, Color(0.72, 0.86, 0.92))
	_mark_ring("yard", Chapter1Config.YARD_POS, 2.15, Color(0.96, 0.78, 0.36))
	_mark_ring("wine_pool", GameConfig.POOL_POS, 1.65, Color(0.76, 0.72, 0.34))
	_mark_ring("well", Chapter1Config.WELL_POS, 1.35, Color(0.56, 0.76, 0.94))
	_mark_ring("back_path", Chapter1Config.BACK_PATH_POS, 1.55, Color(0.70, 0.74, 0.80))
	_mark_ring("altar", GameConfig.ALTAR_POS, 1.15, Color(0.90, 0.44, 0.40))
	_mark_ring("boss_arena", GameConfig.BOSS_ARENA_POS, 2.40, Color(0.86, 0.36, 0.36))

func tick(ready: bool, player_pos: Vector3 = Vector3(9999.0, 0.0, 9999.0)) -> void:
	for n in _label_nodes:
		if is_instance_valid(n):
			n.visible = ready and n.global_position.distance_to(player_pos) < 34.0
	for n in _plate_nodes:
		if is_instance_valid(n):
			n.visible = ready
	for n in _ring_nodes:
		if is_instance_valid(n):
			n.visible = ready
