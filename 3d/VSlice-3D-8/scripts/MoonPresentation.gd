extends Node3D

const GameConfig = preload("res://scripts/GameConfig.gd")

var boss = null

var _warning_fill: MeshInstance3D = null
var _warning_fill_mat: StandardMaterial3D = null
var _warning_ring: MeshInstance3D = null
var _warning_ring_mat: StandardMaterial3D = null
var _fall_orb: MeshInstance3D = null
var _fall_orb_mat: StandardMaterial3D = null
var _fall_trail: MeshInstance3D = null
var _fall_trail_mat: StandardMaterial3D = null
var _impact_ring: MeshInstance3D = null
var _impact_ring_mat: StandardMaterial3D = null
var _roof_trim: Array[MeshInstance3D] = []
var _roof_label: Label3D = null
var _beam_label: Label3D = null
var _beam_ground_bar: MeshInstance3D = null

func setup(boss_node) -> void:
	boss = boss_node
	_build()

func _mat(color: Color, emission: Color, energy: float, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.emission_enabled = energy > 0.0
	m.emission = emission
	m.emission_energy_multiplier = energy
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m

func _build() -> void:
	var fall: Vector3 = Vector3(GameConfig.MOON_FALL_POS.x, 0.0, GameConfig.MOON_FALL_POS.z)
	var radius: float = GameConfig.MOON_FALL_RADIUS

	_warning_fill_mat = _mat(Color(0.66, 0.78, 1.0), Color(0.58, 0.72, 1.0), 0.55, 0.16)
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.03
	disc.radial_segments = 48
	_warning_fill = MeshInstance3D.new()
	_warning_fill.name = "MoonGroundWarning"
	_warning_fill.mesh = disc
	_warning_fill.material_override = _warning_fill_mat
	_warning_fill.position = fall + Vector3(0.0, 0.045, 0.0)
	_warning_fill.visible = false
	add_child(_warning_fill)

	_warning_ring_mat = _mat(Color(0.88, 0.94, 1.0), Color(0.76, 0.86, 1.0), 1.1, 0.65)
	var ring := TorusMesh.new()
	ring.inner_radius = radius - 0.13
	ring.outer_radius = radius + 0.13
	ring.rings = 48
	ring.ring_segments = 6
	_warning_ring = MeshInstance3D.new()
	_warning_ring.name = "MoonGroundRing"
	_warning_ring.mesh = ring
	_warning_ring.material_override = _warning_ring_mat
	_warning_ring.position = fall + Vector3(0.0, 0.07, 0.0)
	_warning_ring.visible = false
	add_child(_warning_ring)

	_fall_orb_mat = _mat(Color(0.90, 0.94, 1.0), Color(0.78, 0.88, 1.0), 1.3, 0.92)
	var orb := CylinderMesh.new()
	orb.top_radius = 1.25
	orb.bottom_radius = 1.25
	orb.height = 0.24
	orb.radial_segments = 32
	_fall_orb = MeshInstance3D.new()
	_fall_orb.name = "MoonFallOrb"
	_fall_orb.mesh = orb
	_fall_orb.material_override = _fall_orb_mat
	_fall_orb.visible = false
	add_child(_fall_orb)

	_fall_trail_mat = _mat(Color(0.78, 0.88, 1.0), Color(0.70, 0.82, 1.0), 0.8, 0.34)
	var trail := CylinderMesh.new()
	trail.top_radius = 0.14
	trail.bottom_radius = 0.22
	trail.height = 1.0
	trail.radial_segments = 12
	_fall_trail = MeshInstance3D.new()
	_fall_trail.name = "MoonFallTrail"
	_fall_trail.mesh = trail
	_fall_trail.material_override = _fall_trail_mat
	_fall_trail.visible = false
	add_child(_fall_trail)

	_impact_ring_mat = _mat(Color(1.0, 0.96, 0.86), Color(0.92, 0.94, 1.0), 1.5, 0.85)
	var impact := TorusMesh.new()
	impact.inner_radius = radius - 0.18
	impact.outer_radius = radius + 0.18
	impact.rings = 48
	impact.ring_segments = 6
	_impact_ring = MeshInstance3D.new()
	_impact_ring.name = "MoonImpactRing"
	_impact_ring.mesh = impact
	_impact_ring.material_override = _impact_ring_mat
	_impact_ring.position = fall + Vector3(0.0, 0.09, 0.0)
	_impact_ring.visible = false
	add_child(_impact_ring)

	_build_roof_and_beam_marks()

func _build_roof_and_beam_marks() -> void:
	var hc: Vector3 = GameConfig.HALL_CENTER
	var hs: Vector3 = GameConfig.HALL_SIZE
	var top_y: float = GameConfig.HALL_TOP_Y + 0.05
	var trim_mat := _mat(Color(0.56, 0.34, 0.24), Color(0.78, 0.52, 0.28), 0.30, 1.0)
	var edges: Array = [
		[Vector3(hs.x, 0.10, 0.16), Vector3(hc.x, top_y, hc.z - hs.z * 0.5)],
		[Vector3(hs.x, 0.10, 0.16), Vector3(hc.x, top_y, hc.z + hs.z * 0.5)],
		[Vector3(0.16, 0.10, hs.z), Vector3(hc.x - hs.x * 0.5, top_y, hc.z)],
		[Vector3(0.16, 0.10, hs.z), Vector3(hc.x + hs.x * 0.5, top_y, hc.z)],
	]
	for edge in edges:
		var bm := BoxMesh.new()
		bm.size = edge[0]
		var mi := MeshInstance3D.new()
		mi.name = "RoofEdgeTrim"
		mi.mesh = bm
		mi.position = edge[1]
		mi.material_override = trim_mat
		add_child(mi)
		_roof_trim.append(mi)

	_roof_label = _sign_label("祠堂屋顶 · 千面假人", Vector3(hc.x - 4.4, GameConfig.HALL_TOP_Y + 0.55, hc.z + hs.z * 0.5 + 0.35), Color(0.96, 0.78, 0.56))

	var bp: Vector3 = GameConfig.BEAM_POS
	var bs: Vector3 = GameConfig.BEAM_SIZE
	var bar_mat := _mat(Color(0.92, 0.76, 0.34), Color(0.92, 0.76, 0.34), 0.45, 0.65)
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(bs.x, 0.03, 0.20)
	_beam_ground_bar = MeshInstance3D.new()
	_beam_ground_bar.name = "BeamDodgeStrip"
	_beam_ground_bar.mesh = bar_mesh
	_beam_ground_bar.material_override = bar_mat
	_beam_ground_bar.position = Vector3(bp.x, 0.04, bp.z + 1.25)
	add_child(_beam_ground_bar)

	_beam_label = _sign_label("房梁 · 二段跳躲月砸", Vector3(bp.x - 3.5, GameConfig.BEAM_TOP_Y + 0.80, bp.z + 0.85), Color(0.98, 0.88, 0.52))

func _sign_label(text: String, pos: Vector3, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 22
	l.pixel_size = 0.0042
	l.outline_size = 8
	l.outline_modulate = Color(0.04, 0.03, 0.03, 0.92)
	l.modulate = color
	l.position = pos
	add_child(l)
	return l

func tick(_delta: float) -> void:
	var active: bool = boss != null and is_instance_valid(boss) and bool(boss.activated) and not bool(boss.sealed) and not bool(boss.cleared) and not bool(boss.locked)
	var phase: String = str(boss.moon_phase) if active else "idle"
	if phase == "ascend" or phase == "rising":
		_show_rising(clampf(float(boss.moon_progress), 0.0, 1.0))
	elif phase == "impact":
		_show_impact()
	else:
		_hide_moon_fx()

func _show_rising(p: float) -> void:
	_impact_ring.visible = false
	_warning_fill.visible = true
	_warning_ring.visible = true
	_fall_orb.visible = true
	_fall_trail.visible = true
	_warning_fill_mat.albedo_color.a = 0.12 + 0.22 * p
	_warning_ring_mat.albedo_color.a = 0.55 + 0.35 * p
	_warning_ring.scale = Vector3.ONE * (1.0 - 0.10 * p)
	var fall: Vector3 = Vector3(GameConfig.MOON_FALL_POS.x, 0.0, GameConfig.MOON_FALL_POS.z)
	var arc: Vector3 = Vector3(-1.5 * sin(PI * p), 0.0, 1.1 * sin(PI * p))
	var start: Vector3 = fall + Vector3(0.0, GameConfig.MOON_RISE_HEIGHT_Y, 0.0)
	var end: Vector3 = fall + Vector3(0.0, 0.9, 0.0)
	var orb_pos: Vector3 = start.lerp(end, p) + arc
	_fall_orb.global_position = orb_pos
	_fall_orb_mat.emission_energy_multiplier = 0.8 + 1.4 * p
	var delta_v: Vector3 = orb_pos - start
	var len: float = delta_v.length()
	if len > 0.1:
		_fall_trail.global_position = start + delta_v * 0.5
		_fall_trail.quaternion = Quaternion(Vector3.UP, delta_v.normalized())
		var mesh := _fall_trail.mesh as CylinderMesh
		if mesh != null:
			mesh.height = len
		_fall_trail.visible = true
	else:
		_fall_trail.visible = false

func _show_impact() -> void:
	_hide_moon_fx()
	_impact_ring.visible = true
	_impact_ring.scale = Vector3.ONE * 1.22
	_impact_ring_mat.albedo_color.a = 0.85

func _hide_moon_fx() -> void:
	if _warning_fill != null:
		_warning_fill.visible = false
	if _warning_ring != null:
		_warning_ring.visible = false
	if _fall_orb != null:
		_fall_orb.visible = false
	if _fall_trail != null:
		_fall_trail.visible = false
	if _impact_ring != null:
		_impact_ring.visible = false
