extends RefCounted

const GameConfig = preload("res://scripts/GameConfig.gd")


static func build(parent: Node3D, cfg: Dictionary, node_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = cfg.get("pos", Vector3.ZERO)
	root.rotation_degrees.y = float(cfg.get("rot_y_deg", 0.0))
	root.set_meta("prop_id", str(cfg.get("id", "")))
	root.set_meta("future_model_path", str(cfg.get("future_model_path", "")))
	parent.add_child(root)
	for part in cfg.get("parts", []):
		var mi := _make_part_mesh(part)
		if part.has("tag"):
			mi.set_meta("part_tag", str(part["tag"]))
		root.add_child(mi)
	_add_collision(root, cfg)
	return root


static func _make_part_mesh(part: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var shape: String = str(part.get("shape", "box"))
	if shape == "cyl":
		var cm := CylinderMesh.new()
		cm.top_radius = float(part.get("radius_top", part.get("radius", 0.3)))
		cm.bottom_radius = float(part.get("radius_bottom", part.get("radius", 0.3)))
		cm.height = float(part.get("height", 1.0))
		cm.radial_segments = int(part.get("radial_segments", 10))
		cm.rings = 1
		mi.mesh = cm
	else:
		var bm := BoxMesh.new()
		bm.size = part.get("size", Vector3.ONE)
		mi.mesh = bm
	mi.position = part.get("pos", Vector3.ZERO)
	var mat := make_material(part.get("color", Color(0.5, 0.5, 0.5)), part.get("em", Color.BLACK), float(part.get("energy", 0.0)), float(part.get("alpha", 1.0)))
	mi.material_override = mat
	return mi


static func make_material(albedo: Color, emission: Color = Color.BLACK, energy: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var c: Color = albedo
	c.a = alpha
	m.albedo_color = c
	if alpha < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


static func _add_collision(root: Node3D, cfg: Dictionary) -> void:
	var parts: Array = cfg.get("collision_parts", [])
	var has_single: bool = cfg.has("collision_shape") or cfg.has("collision_size") or cfg.has("collision_radius")
	if parts.is_empty() and not has_single:
		return
	var sb := StaticBody3D.new()
	sb.name = "Collision"
	sb.collision_layer = int(cfg.get("collision_layer", GameConfig.LAYER_WORLD))
	sb.collision_mask = GameConfig.LAYER_WORLD
	sb.set_meta("cam_block", bool(cfg.get("cam_block", false)))
	sb.set_meta("standable", bool(cfg.get("standable", false)))
	sb.set_meta("collision_layer_name", "CAM_BLOCK_PROP" if int(cfg.get("collision_layer", GameConfig.LAYER_WORLD)) == GameConfig.CAM_BLOCK_LAYER else "PROP_SOLID")
	root.add_child(sb)
	if not parts.is_empty():
		for cp in parts:
			_add_shape(sb, cp)
		return
	var shape: String = str(cfg.get("collision_shape", "box"))
	var one: Dictionary = {}
	one["shape"] = shape
	one["pos"] = cfg.get("collision_offset", Vector3.ZERO)
	if shape == "cyl":
		one["radius"] = float(cfg.get("collision_radius", 0.3))
		one["height"] = float(cfg.get("collision_height", 1.0))
	else:
		one["size"] = cfg.get("collision_size", Vector3.ONE)
	_add_shape(sb, one)


static func _add_shape(sb: StaticBody3D, cp: Dictionary) -> void:
	var cs := CollisionShape3D.new()
	var shape: String = str(cp.get("shape", "box"))
	if shape == "cyl":
		var cyl := CylinderShape3D.new()
		cyl.radius = float(cp.get("radius", 0.3))
		cyl.height = float(cp.get("height", 1.0))
		cs.shape = cyl
	else:
		var box := BoxShape3D.new()
		box.size = cp.get("size", Vector3.ONE)
		cs.shape = box
	cs.position = cp.get("pos", Vector3.ZERO)
	sb.add_child(cs)