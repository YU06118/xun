extends Node3D

const GameConfig = preload("res://scripts/GameConfig.gd")
const Chapter1Config = preload("res://scripts/Chapter1Config.gd")

var main = null
var _small_labels: Array[Label3D] = []
var _landmark_lights: Array[OmniLight3D] = []

func setup(main_node) -> void:
	main = main_node
	_build_landmarks()

func _build_landmarks() -> void:
	var spots: Array = [
		[GameConfig.POOL_POS, Color(0.58, 0.86, 0.76), 0.70, 11.0, "酒糟池（西边）"],
		[Chapter1Config.YARD_POS, Color(1.0, 0.80, 0.42), 0.55, 13.0, "晒谷场（稻草大王）"],
		[Chapter1Config.WELL_POS, Color(0.62, 0.78, 0.98), 0.55, 10.0, "村东枯井"],
		[GameConfig.ALTAR_POS, Color(0.96, 0.52, 0.42), 0.60, 12.0, "祠堂供桌"],
		[Chapter1Config.OLD_TREE_POS, Color(0.70, 0.86, 0.60), 0.40, 9.0, "村口老槐树"],
	]
	for s in spots:
		var pos: Vector3 = s[0]
		var light := OmniLight3D.new()
		light.position = pos + Vector3(0.0, 2.2, 0.0)
		light.light_color = s[1]
		light.light_energy = float(s[2])
		light.omni_range = float(s[3])
		add_child(light)
		_landmark_lights.append(light)
		var lbl := Label3D.new()
		lbl.text = str(s[4])
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 20
		lbl.pixel_size = 0.0038
		lbl.outline_size = 8
		lbl.outline_modulate = Color(0.04, 0.04, 0.04, 0.92)
		lbl.modulate = s[1].lightened(0.25)
		lbl.position = pos + Vector3(0.0, 2.7, 0.0)
		add_child(lbl)
		_small_labels.append(lbl)

func _physics_process(delta: float) -> void:
	tick(delta)

func tick(_delta: float) -> void:
	if main == null or main.chapter1 == null or main.player == null:
		return
	var ppos: Vector3 = main.player.global_position
	var ready: bool = bool(main.chapter1.mainline_started())
	for i in range(_small_labels.size()):
		if is_instance_valid(_small_labels[i]):
			_small_labels[i].visible = ready and ppos.distance_to(_small_labels[i].position) < 22.0
	for light in _landmark_lights:
		if is_instance_valid(light):
			light.visible = ready
	var npc_labels = main.chapter1._npc_labels
	for k in npc_labels.keys():
		var l: Label3D = npc_labels[k]
		if is_instance_valid(l):
			l.visible = ready and ppos.distance_to(l.global_position) < 16.0
	var markers = main.prologue._marker_labels if main.prologue != null else {}
	for k in markers.keys():
		var m: Label3D = markers[k]
		if is_instance_valid(m) and m.visible:
			m.visible = ppos.distance_to(m.global_position) < 20.0
	for e in main.chapter1.enemies:
		if not is_instance_valid(e) or e.dead or e._label == null:
			continue
		var dist: float = ppos.distance_to(e.global_position)
		var is_target: bool = dist < 4.0
		var prio: int = int(e.get_hooks().get("label_priority", 20))
		var show: bool = is_target or (e.activated and dist < 14.0) or (prio >= 100 and dist < 18.0)
		if bool(e.get_meta("summon", false)):
			show = show and dist < 14.0
			if show and not str(e._label.text).contains("召唤"):
				e._label.text = "哭丧傀召唤 · " + str(e._label.text)
		e._label.visible = show and ready
