extends Node3D

# VSlice-3D-7 白盒战斗表现占位：只做可读的圆环/扇面/毒瘴/命中闪点。
# 复杂视觉排版仍由 Hy 负责，这里不接外部素材、不做正式特效。

var _items: Array[Dictionary] = []

func spawn_ring(pos: Vector3, radius: float, color: Color, duration: float = 0.5) -> void:
	_add_disc(pos, radius, color, duration, "ring")

func spawn_zone(pos: Vector3, radius: float, color: Color, duration: float = 4.0) -> void:
	_add_disc(pos, radius, color, duration, "zone")

func spawn_slash(pos: Vector3, dir: Vector3, length: float, color: Color, duration: float = 0.28) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.06, maxf(length, 0.4))
	mi.mesh = bm
	var mat := _make_mat(color, 0.42)
	mi.material_override = mat
	mi.position = pos + Vector3(0.0, 0.55, 0.0) + dir.normalized() * length * 0.5
	mi.rotation.y = atan2(-dir.x, -dir.z)
	add_child(mi)
	_items.append({"node": mi, "mat": mat, "time": duration, "total": duration, "mode": "slash", "base": Vector3.ONE})

func spawn_pillar(pos: Vector3, radius: float, height: float, color: Color, duration: float = 0.45) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mi.mesh = cm
	var mat := _make_mat(color, 0.36)
	mi.material_override = mat
	mi.position = pos + Vector3(0.0, height * 0.5, 0.0)
	add_child(mi)
	_items.append({"node": mi, "mat": mat, "time": duration, "total": duration, "mode": "pillar", "base": Vector3.ONE})

func spawn_grab(pos: Vector3, dir: Vector3, length: float, color: Color, duration: float = 0.38) -> void:
	var fwd: Vector3 = dir.normalized()
	for side in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18, 0.18, maxf(length, 0.4))
		mi.mesh = bm
		var mat := _make_mat(color, 0.48)
		mi.material_override = mat
		var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
		mi.position = pos + Vector3(0.0, 0.9, 0.0) + fwd * length * 0.5 + right * side * 0.42
		mi.rotation.y = atan2(-fwd.x, -fwd.z)
		add_child(mi)
		_items.append({"node": mi, "mat": mat, "time": duration, "total": duration, "mode": "slash", "base": Vector3.ONE})

func spawn_hit(pos: Vector3, color: Color, duration: float = 0.22) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	mi.mesh = sm
	var mat := _make_mat(color, 0.62)
	mi.material_override = mat
	mi.position = pos + Vector3(0.0, 1.0, 0.0)
	add_child(mi)
	_items.append({"node": mi, "mat": mat, "time": duration, "total": duration, "mode": "hit", "base": Vector3.ONE})

func _add_disc(pos: Vector3, radius: float, color: Color, duration: float, mode: String) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.05
	mi.mesh = cm
	var mat := _make_mat(color, 0.24 if mode == "zone" else 0.32)
	mi.material_override = mat
	mi.position = Vector3(pos.x, 0.05, pos.z)
	add_child(mi)
	_items.append({"node": mi, "mat": mat, "time": duration, "total": duration, "mode": mode, "base": Vector3.ONE})

func _make_mat(color: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 1.1
	return m

func _process(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for item in _items:
		var node: Node3D = item["node"]
		if not is_instance_valid(node):
			continue
		var t: float = float(item["time"]) - delta
		item["time"] = t
		var total: float = maxf(float(item["total"]), 0.001)
		var k: float = clampf(t / total, 0.0, 1.0)
		var mat: StandardMaterial3D = item["mat"]
		match str(item["mode"]):
			"ring":
				node.scale = Vector3.ONE * (1.0 + (1.0 - k) * 0.55)
				mat.albedo_color.a = 0.34 * k
			"zone":
				var pulse: float = 0.20 + 0.10 * absf(sin(float(Time.get_ticks_msec()) * 0.006))
				mat.albedo_color.a = minf(pulse, 0.32) * minf(k * 4.0, 1.0)
			"slash":
				mat.albedo_color.a = 0.42 * k
				node.scale = Vector3(1.0, 1.0, 0.6 + 0.4 * k)
			"hit":
				node.scale = Vector3.ONE * (1.0 + (1.0 - k) * 0.8)
				mat.albedo_color.a = 0.62 * k
			"pillar":
				node.scale = Vector3(1.0 + (1.0 - k) * 0.25, 1.0, 1.0 + (1.0 - k) * 0.25)
				mat.albedo_color.a = 0.36 * k
		if t > 0.0:
			keep.append(item)
		else:
			node.queue_free()
	_items = keep

func clear_all() -> void:
	for item in _items:
		if is_instance_valid(item["node"]):
			item["node"].queue_free()
	_items.clear()
