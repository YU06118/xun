extends Node3D

const GameConfig = preload("res://scripts/GameConfig.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")

var main = null
var _decor: Array[Node] = []

func setup(main_node) -> void:
	main = main_node
	_hide_camera_occluder()
	_build_atmosphere()

func _hide_camera_occluder() -> void:
	var wake = main.find_child("WakeArea", true, false) if main != null else null
	if wake == null:
		return
	var south_z: float = PrologueConfig.WAKE_CENTER.z + 9.5
	for sb in wake.get_children():
		if not (sb is StaticBody3D):
			continue
		if absf(sb.position.z - south_z) > 0.4:
			continue
		for child in sb.get_children():
			if child is MeshInstance3D:
				child.visible = false

func _mat(color: Color, alpha: float, energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.emission_enabled = energy > 0.0
	m.emission = color
	m.emission_energy_multiplier = energy
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m

func _build_atmosphere() -> void:
	if main == null:
		return
	var root := Node3D.new()
	root.name = "WakePresentationDecor"
	main.add_child(root)
	_decor.append(root)

	var spawn_xz := Vector2(PrologueConfig.WAKE_SPAWN_POS.x, PrologueConfig.WAKE_SPAWN_POS.z)
	var avoid_xz := Vector2(GameConfig.WAKE_PATH_AVOID_POINT.x, GameConfig.WAKE_PATH_AVOID_POINT.z)
	var exit_xz := Vector2(PrologueConfig.WAKE_EXIT_POS.x, PrologueConfig.WAKE_EXIT_POS.z)
	var leg1: float = spawn_xz.distance_to(avoid_xz)
	var leg2: float = avoid_xz.distance_to(exit_xz)
	var total_len: float = maxf(leg1 + leg2, 0.001)
	var step_mat := _mat(Color(0.34, 0.36, 0.40), 0.85)
	for i in range(9):
		var t: float = lerpf(0.04, 0.93, float(i) / 8.0)
		var along: float = t * total_len
		var p: Vector2 = spawn_xz.lerp(avoid_xz, along / maxf(leg1, 0.001)) if along <= leg1 else avoid_xz.lerp(exit_xz, (along - leg1) / maxf(leg2, 0.001))
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.52
		mesh.bottom_radius = 0.58
		mesh.height = 0.06
		mesh.radial_segments = 16
		var mi := MeshInstance3D.new()
		mi.name = "WakePathStone%d" % (i + 1)
		mi.mesh = mesh
		mi.material_override = step_mat
		mi.position = Vector3(p.x, 0.03, p.y)
		root.add_child(mi)
		_decor.append(mi)

	_build_well_alignment(root)

	var glow := OmniLight3D.new()
	glow.position = PrologueConfig.WAKE_EXIT_POS + Vector3(0.0, 2.2, 0.0)
	glow.light_color = Color(1.0, 0.86, 0.56)
	glow.light_energy = 1.6
	glow.omni_range = 12.0
	root.add_child(glow)
	_decor.append(glow)

	var exit_ring := TorusMesh.new()
	exit_ring.inner_radius = 1.25
	exit_ring.outer_radius = 1.42
	exit_ring.rings = 32
	exit_ring.ring_segments = 6
	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "WakeExitRing"
	ring_mi.mesh = exit_ring
	ring_mi.material_override = _mat(Color(1.0, 0.82, 0.46), 0.75, 0.85)
	ring_mi.position = PrologueConfig.WAKE_EXIT_POS + Vector3(0.0, 0.06, 0.0)
	root.add_child(ring_mi)
	_decor.append(ring_mi)

	for i in range(4):
		var px: float = PrologueConfig.WAKE_CENTER.x + (-5.6 if i % 2 == 0 else 5.6)
		var pz: float = PrologueConfig.WAKE_CENTER.z + (-6.0 if i < 2 else 5.0)
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.28, 1.15, 0.28)
		post.mesh = bm
		post.material_override = _mat(Color(0.30, 0.28, 0.30), 0.95)
		post.position = Vector3(px, 0.575, pz)
		root.add_child(post)
		_decor.append(post)

func _solid_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	return m

func _build_well_alignment(root: Node3D) -> void:
	var well: Vector3 = PrologueConfig.WAKE_WELL_POS
	var r_col: float = GameConfig.WAKE_WELL_COLLISION_RADIUS
	var r_top: float = GameConfig.WAKE_WELL_VISUAL_RADIUS_TOP
	var h_vis: float = GameConfig.WAKE_WELL_VISUAL_HEIGHT
	var rim := TorusMesh.new()
	rim.inner_radius = r_top - 0.02
	rim.outer_radius = r_col
	rim.rings = 32
	rim.ring_segments = 8
	var rim_mi := MeshInstance3D.new()
	rim_mi.name = "WakeWellStoneRim"
	rim_mi.mesh = rim
	rim_mi.material_override = _solid_mat(Color(0.26, 0.28, 0.32))
	rim_mi.position = well + Vector3(0.0, h_vis + 0.015, 0.0)
	root.add_child(rim_mi)
	_decor.append(rim_mi)

	var mouth := TorusMesh.new()
	mouth.inner_radius = 0.88
	mouth.outer_radius = r_top - 0.02
	mouth.rings = 32
	mouth.ring_segments = 8
	var mouth_mi := MeshInstance3D.new()
	mouth_mi.name = "WakeWellDryMouth"
	mouth_mi.mesh = mouth
	mouth_mi.material_override = _solid_mat(Color(0.08, 0.09, 0.11))
	mouth_mi.position = well + Vector3(0.0, h_vis - 0.02, 0.0)
	root.add_child(mouth_mi)
	_decor.append(mouth_mi)

	var stone_mat := _solid_mat(Color(0.23, 0.25, 0.29))
	var block_mesh := BoxMesh.new()
	block_mesh.size = Vector3(0.28, h_vis, 0.18)
	var ring_r: float = r_col - 0.09
	for i in range(8):
		var ang: float = TAU * float(i) / 8.0
		var blk := MeshInstance3D.new()
		blk.name = "WakeWellWallBlock%d" % (i + 1)
		blk.mesh = block_mesh
		blk.material_override = stone_mat
		blk.position = well + Vector3(cos(ang) * ring_r, h_vis * 0.5, sin(ang) * ring_r)
		blk.rotation.y = ang + PI * 0.5
		root.add_child(blk)
		_decor.append(blk)
