extends RefCounted


const GameConfig = preload("res://scripts/GameConfig.gd")

const EXPORT_VERSION: String = "VSlice-3D-1"
const PRIMARY_EXPORT_DIR: String = "res://export"
const FALLBACK_EXPORT_DIR: String = "user://export"
const LAYOUT_FILENAME: String = "layout.json"
const GLB_FILENAME: String = "whiteslice.glb"

const PHASE_ORDER: Array = [
	"TALK_CHEN",
	"READ_SIGN",
	"FIGHT_DUMMY",
	"GO_POOL",
	"UNLOCK_JUMP",
	"REACH_STAGE",
	"FIGHT_BOSS",
	"FINISHED",
	"DEAD",
]

static func export_all(main_scene: Node, primary_dir: String = PRIMARY_EXPORT_DIR, fallback_dir: String = FALLBACK_EXPORT_DIR) -> Dictionary:
	var layout_result: Dictionary = export_layout(main_scene, primary_dir, fallback_dir)
	var glb_result: Dictionary = export_glb(main_scene, primary_dir, fallback_dir)
	return {
		"layout": layout_result,
		"glb": glb_result,
	}

static func export_layout(_main_scene: Node, primary_dir: String = PRIMARY_EXPORT_DIR, fallback_dir: String = FALLBACK_EXPORT_DIR) -> Dictionary:
	var payload: Dictionary = build_layout(_main_scene)
	var json_text: String = JSON.stringify(payload, "\t", false)
	var primary_path: String = primary_dir.path_join(LAYOUT_FILENAME)
	var fallback_path: String = fallback_dir.path_join(LAYOUT_FILENAME)
	var primary_result: Dictionary = _try_write_text(primary_path, json_text)
	var final_result: Dictionary = {}
	var used_fallback: bool = false

	if bool(primary_result.get("ok", false)):
		final_result = primary_result
	else:
		var primary_error: String = str(primary_result.get("error", "unknown"))
		print("[UE导出] layout.json 主路径失败：%s；尝试回退到 %s" % [primary_error, fallback_path])
		var fallback_result: Dictionary = _try_write_text(fallback_path, json_text)
		if bool(fallback_result.get("ok", false)):
			final_result = fallback_result
			used_fallback = true
		else:
			var fallback_error: String = str(fallback_result.get("error", "unknown"))
			print("[UE导出] layout.json 导出失败（主路径：%s；回退：%s）" % [primary_error, fallback_error])
			return {
				"ok": false,
				"path": "",
				"primary_path": primary_path,
				"fallback_path": fallback_path,
				"used_fallback": false,
				"bytes": 0,
				"entities": 0,
				"error": "%s | %s" % [primary_error, fallback_error],
			}

	final_result["used_fallback"] = used_fallback
	final_result["entities"] = payload.get("entities", []).size()
	print("[UE导出] layout.json -> %s（实际路径：%s，%d bytes，%d 个实体）" % [
		str(final_result.get("path", "")),
		str(final_result.get("global_path", "")),
		int(final_result.get("bytes", 0)),
		int(final_result["entities"]),
	])
	return final_result

static func export_glb(main_scene: Node, primary_dir: String = PRIMARY_EXPORT_DIR, fallback_dir: String = FALLBACK_EXPORT_DIR) -> Dictionary:
	var primary_path: String = primary_dir.path_join(GLB_FILENAME)
	var fallback_path: String = fallback_dir.path_join(GLB_FILENAME)
	var primary_result: Dictionary = _try_write_glb(main_scene, primary_path)

	if bool(primary_result.get("ok", false)):
		primary_result["used_fallback"] = false
		print("[UE导出] whiteslice.glb -> %s（实际路径：%s，%d bytes）" % [
			str(primary_result.get("path", "")),
			str(primary_result.get("global_path", "")),
			int(primary_result.get("size_bytes", 0)),
		])
		return primary_result

	var primary_error: String = str(primary_result.get("error", "unknown"))
	print("[UE导出] whiteslice.glb 主路径失败：%s；尝试回退到 %s" % [primary_error, fallback_path])
	var fallback_result: Dictionary = _try_write_glb(main_scene, fallback_path)
	if bool(fallback_result.get("ok", false)):
		fallback_result["used_fallback"] = true
		print("[UE导出] whiteslice.glb -> %s（实际路径：%s，%d bytes）" % [
			str(fallback_result.get("path", "")),
			str(fallback_result.get("global_path", "")),
			int(fallback_result.get("size_bytes", 0)),
		])
		return fallback_result

	var fallback_error: String = str(fallback_result.get("error", "unknown"))
	print("[UE导出] whiteslice.glb 导出失败（主路径：%s；回退：%s）；不影响游戏运行，layout.json 结果保持不变，可改用编辑器导出 .glb 兜底。" % [
		primary_error,
		fallback_error,
	])
	return {
		"ok": false,
		"path": "",
		"primary_path": primary_path,
		"fallback_path": fallback_path,
		"used_fallback": false,
		"size_bytes": 0,
		"error": "%s | %s" % [primary_error, fallback_error],
	}

static func write_text_with_fallback(primary_path: String, fallback_path: String, content: String) -> Dictionary:
	var primary_result: Dictionary = _try_write_text(primary_path, content)
	if bool(primary_result.get("ok", false)):
		primary_result["used_fallback"] = false
		return primary_result
	var fallback_result: Dictionary = _try_write_text(fallback_path, content)
	if bool(fallback_result.get("ok", false)):
		fallback_result["used_fallback"] = true
		return fallback_result
	return {
		"ok": false,
		"path": "",
		"primary_path": primary_path,
		"fallback_path": fallback_path,
		"used_fallback": false,
		"bytes": 0,
		"error": "%s | %s" % [
			str(primary_result.get("error", "unknown")),
			str(fallback_result.get("error", "unknown")),
		],
	}

static func _try_write_text(path: String, content: String) -> Dictionary:
	var global_path: String = ProjectSettings.globalize_path(path)
	var dir_result: String = _ensure_dir(path.get_base_dir())
	if dir_result != "":
		return {
			"ok": false,
			"path": path,
			"global_path": global_path,
			"bytes": 0,
			"error": dir_result,
		}
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {
			"ok": false,
			"path": path,
			"global_path": global_path,
			"bytes": 0,
			"error": "无法打开写入 %s（FileAccess error=%d）" % [path, FileAccess.get_open_error()],
		}
	file.store_string(content)
	file.flush()
	file.close()
	if not FileAccess.file_exists(path):
		return {
			"ok": false,
			"path": path,
			"global_path": global_path,
			"bytes": 0,
			"error": "写入后文件不存在：%s" % path,
		}
	return {
		"ok": true,
		"path": path,
		"global_path": global_path,
		"bytes": content.to_utf8_buffer().size(),
		"error": "",
	}

static func _try_write_glb(main_scene: Node, path: String) -> Dictionary:
	var global_path: String = ProjectSettings.globalize_path(path)
	if main_scene == null or not is_instance_valid(main_scene):
		return {
			"ok": false,
			"path": path,
			"global_path": global_path,
			"size_bytes": 0,
			"error": "场景根节点无效，无法导出 GLB",
		}
	var dir_result: String = _check_dir_writable(path.get_base_dir())
	if dir_result != "":
		return {
			"ok": false,
			"path": path,
			"global_path": global_path,
			"size_bytes": 0,
			"error": dir_result,
		}
	var visual_root: Node3D = _build_glb_visual_root(main_scene)
	if visual_root == null:
		return {
			"ok": false,
			"path": path,
			"global_path": global_path,
			"size_bytes": 0,
			"error": "未找到可导出的可见白盒网格",
		}
	var gltf_doc: GLTFDocument = GLTFDocument.new()
	var gltf_state: GLTFState = GLTFState.new()
	var append_err: int = gltf_doc.append_from_scene(visual_root, gltf_state)
	if append_err != OK:
		visual_root.free()
		return {
			"ok": false,
			"path": path,
			"global_path": global_path,
			"size_bytes": 0,
			"error": "GLTFDocument.append_from_scene 失败（err=%d）" % append_err,
		}
	var write_err: int = gltf_doc.write_to_filesystem(gltf_state, global_path)
	visual_root.free()
	if write_err != OK:
		return {
			"ok": false,
			"path": path,
			"global_path": global_path,
			"size_bytes": 0,
			"error": "GLTFDocument.write_to_filesystem 失败（err=%d）" % write_err,
		}
	if not FileAccess.file_exists(path):
		return {
			"ok": false,
			"path": path,
			"global_path": global_path,
			"size_bytes": 0,
			"error": "GLB 写入后文件不存在",
		}
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 12 or bytes.slice(0, 4).get_string_from_ascii() != "glTF":
		return {
			"ok": false,
			"path": path,
			"global_path": global_path,
			"size_bytes": bytes.size(),
			"error": "GLB 文件魔数校验失败（size=%d）" % bytes.size(),
		}
	return {
		"ok": true,
		"path": path,
		"global_path": global_path,
		"size_bytes": bytes.size(),
		"error": "",
	}

static func _ensure_dir(dir_path: String) -> String:
	var dir_global: String = ProjectSettings.globalize_path(dir_path)
	var mk_err: int = DirAccess.make_dir_recursive_absolute(dir_global)
	if mk_err != OK and not DirAccess.dir_exists_absolute(dir_global):
		return "无法创建目录 %s（global=%s，err=%d）" % [dir_path, dir_global, mk_err]
	return ""

static func _check_dir_writable(dir_path: String) -> String:
	var dir_err: String = _ensure_dir(dir_path)
	if dir_err != "":
		return dir_err
	var probe_path: String = dir_path.path_join(".write_probe_%d.tmp" % Time.get_ticks_usec())
	var probe: FileAccess = FileAccess.open(probe_path, FileAccess.WRITE)
	if probe == null:
		return "目录不可写 %s（FileAccess error=%d）" % [dir_path, FileAccess.get_open_error()]
	probe.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(probe_path))
	return ""

static func _build_glb_visual_root(main_scene: Node) -> Node3D:
	var meshes: Array = []
	_collect_visible_meshes(main_scene, meshes)
	if meshes.is_empty():
		return null
	var visual_root: Node3D = Node3D.new()
	visual_root.name = "VSlice3D_1_Whitebox"
	var root_inverse: Transform3D = Transform3D.IDENTITY
	if main_scene is Node3D:
		root_inverse = (main_scene as Node3D).global_transform.affine_inverse()
	for i in range(meshes.size()):
		var mi: MeshInstance3D = meshes[i]
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var clone: MeshInstance3D = MeshInstance3D.new()
		var clean_name: String = str(mi.name).replace("@", "").replace("/", "_").replace(" ", "_")
		if clean_name.is_empty():
			clean_name = "mesh"
		clone.name = "%02d_%s" % [i, clean_name]
		clone.mesh = mi.mesh
		clone.material_override = mi.material_override
		clone.transform = root_inverse * mi.global_transform
		visual_root.add_child(clone)
	if visual_root.get_child_count() == 0:
		visual_root.free()
		return null
	return visual_root

static func _collect_visible_meshes(node: Node, out: Array) -> void:
	if node is CanvasLayer:
		return
	if node is Node3D and not (node as Node3D).visible:
		return
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append(node)
	for child in node.get_children():
		_collect_visible_meshes(child, out)

static func build_layout(_main_scene: Node = null) -> Dictionary:
	var entry_mode: String = _entry_mode(_main_scene)
	return {
		"meta": _build_meta(entry_mode),
		"config": _build_config(entry_mode),
		"entities": _build_entities(entry_mode),
		"flow": _build_flow(entry_mode),
		"ue_notes": _build_ue_notes(),
	}

static func _entry_mode(main_scene: Node) -> String:
	if main_scene != null and bool(main_scene.get("direct_boss_entry")):
		return "boss_direct"
	return "full_flow"

static func _build_meta(entry_mode: String = "full_flow") -> Dictionary:
	var utc_now: String = Time.get_datetime_string_from_system(true)
	return {
		"unit": "meters",
		"units": "meters",
		"coordinate_system": "Godot Y-up, right-handed (-Z forward, +X right)",
		"rotation_unit": "degrees (Euler XYZ, Godot rotation_degrees order)",
		"generated_at": utc_now + "Z",
		"generated_at_unix": Time.get_unix_time_from_system(),
		"version": EXPORT_VERSION,
		"entry_mode": entry_mode,
		"entry_scene": "res://scenes/vslice3d_boss_entry.tscn" if entry_mode == "boss_direct" else "res://scenes/vslice3d_main.tscn",
		"exporter": "res://scripts/WhiteboxExporter.gd",
		"read_only_snapshot": true,
	}

static func _build_config(entry_mode: String = "full_flow") -> Dictionary:
	return {
		"move_speed": _r(GameConfig.MOVE_SPEED),
		"gravity": _r(GameConfig.GRAVITY),
		"jump_velocity": _r(GameConfig.JUMP_VELOCITY),
		"double_jump_velocity": _r(GameConfig.DOUBLE_JUMP_VELOCITY),
		"player_max_hp": GameConfig.PLAYER_MAX_HP,
		"player_hit_stun": _r(GameConfig.PLAYER_HIT_STUN),
		"player_hit_flash": _r(GameConfig.PLAYER_HIT_FLASH),
		"player_invuln_on_hit": _r(GameConfig.PLAYER_INVULN_ON_HIT),
		"dodge_speed": _r(GameConfig.DODGE_SPEED),
		"dodge_duration": _r(GameConfig.DODGE_DURATION),
		"dodge_cooldown": _r(GameConfig.DODGE_COOLDOWN),
		"dodge_invuln": _r(GameConfig.DODGE_INVULN),
		"attack_cooldown": _r(GameConfig.ATTACK_COOLDOWN),
		"attack_range": _r(GameConfig.ATTACK_RANGE),
		"attack_half_angle_cos": _r(GameConfig.ATTACK_HALF_ANGLE_COS),
		"attack_damage": GameConfig.ATTACK_DAMAGE,
		"attack_visual_time": _r(GameConfig.ATTACK_VISUAL_TIME),
		"dummy_max_hp": GameConfig.DUMMY_MAX_HP,
		"dummy_move_speed": _r(GameConfig.DUMMY_MOVE_SPEED),
		"dummy_windup_time": _r(GameConfig.DUMMY_WINDUP_TIME),
		"dummy_attack_range": _r(GameConfig.DUMMY_ATTACK_RANGE),
		"dummy_attack_damage": GameConfig.DUMMY_ATTACK_DAMAGE,
		"dummy_attack_cooldown": _r(GameConfig.DUMMY_ATTACK_COOLDOWN),
		"dummy_stun_time": _r(GameConfig.DUMMY_STUN_TIME),
		"dummy_flash_time": _r(GameConfig.DUMMY_FLASH_TIME),
		"dummy_knockback_speed": _r(GameConfig.DUMMY_KNOCKBACK_SPEED),
		"boss_max_hp": GameConfig.BOSS_MAX_HP,
		"boss_move_speed": _r(GameConfig.BOSS_MOVE_SPEED),
		"boss_trigger_range": _r(GameConfig.BOSS_TRIGGER_RANGE),
		"boss_attack_cooldown": _r(GameConfig.BOSS_ATTACK_COOLDOWN),
		"boss_stun_time": _r(GameConfig.BOSS_STUN_TIME),
		"boss_flash_time": _r(GameConfig.BOSS_FLASH_TIME),
		"boss_knockback_speed": _r(GameConfig.BOSS_KNOCKBACK_SPEED),
		"boss_smash_windup": _r(GameConfig.BOSS_SMASH_WINDUP),
		"boss_smash_range": _r(GameConfig.BOSS_SMASH_RANGE),
		"boss_smash_damage": GameConfig.BOSS_SMASH_DAMAGE,
		"boss_smash_arc_cos": _r(GameConfig.BOSS_SMASH_ARC_COS),
		"boss_lunge_windup": _r(GameConfig.BOSS_LUNGE_WINDUP),
		"boss_lunge_distance": _r(GameConfig.BOSS_LUNGE_DISTANCE),
		"boss_lunge_time": _r(GameConfig.BOSS_LUNGE_TIME),
		"boss_lunge_range": _r(GameConfig.BOSS_LUNGE_RANGE),
		"boss_lunge_damage": GameConfig.BOSS_LUNGE_DAMAGE,
		"boss_lunge_arc_cos": _r(GameConfig.BOSS_LUNGE_ARC_COS),
		"boss_recovery_time": _r(GameConfig.BOSS_RECOVERY_TIME),
		"boss_radius": _r(GameConfig.BOSS_RADIUS),
		"boss_height": _r(GameConfig.BOSS_HEIGHT),
		"boss_telegraph_color": _color(GameConfig.BOSS_TELEGRAPH_COLOR),
		"boss_telegraph_ring_width": _r(GameConfig.BOSS_TELEGRAPH_RING_WIDTH),
		"boss_telegraph_alpha_min": _r(GameConfig.BOSS_TELEGRAPH_ALPHA_MIN),
		"boss_telegraph_alpha_max": _r(GameConfig.BOSS_TELEGRAPH_ALPHA_MAX),
		"cam_distance_default": _r(GameConfig.CAM_DISTANCE_DEFAULT),
		"cam_distance_min": _r(GameConfig.CAM_DISTANCE_MIN),
		"cam_distance_max": _r(GameConfig.CAM_DISTANCE_MAX),
		"cam_pitch_default_deg": _r(GameConfig.CAM_PITCH_DEFAULT_DEG),
		"cam_pitch_min_deg": _r(GameConfig.CAM_PITCH_MIN_DEG),
		"cam_pitch_max_deg": _r(GameConfig.CAM_PITCH_MAX_DEG),
		"cam_rot_sensitivity": _r(GameConfig.CAM_ROT_SENSITIVITY),
		"cam_pitch_sensitivity": _r(GameConfig.CAM_PITCH_SENSITIVITY),
		"cam_key_rot_speed": _r(GameConfig.CAM_KEY_ROT_SPEED),
		"cam_zoom_step": _r(GameConfig.CAM_ZOOM_STEP),
		"cam_zoom_smooth": _r(GameConfig.CAM_ZOOM_SMOOTH),
		"cam_follow_lag": _r(GameConfig.CAM_FOLLOW_LAG),
		"cam_spring_margin": _r(GameConfig.CAM_SPRING_MARGIN),
		"cam_height_offset": _r(GameConfig.CAM_HEIGHT_OFFSET),
		"cam_shoulder_offset": _r(GameConfig.CAM_SHOULDER_OFFSET),
		"cam_aim_converge": _r(GameConfig.CAM_AIM_CONVERGE),
		"cam_fov": _r(GameConfig.CAM_FOV),
		"cam_look_ahead": _r(GameConfig.CAM_LOOK_AHEAD),
		"cam_idle_face_speed": _r(GameConfig.CAM_IDLE_FACE_SPEED),
		"interact_radius_npc": _r(GameConfig.INTERACT_RADIUS_NPC),
		"interact_radius_sign": _r(GameConfig.INTERACT_RADIUS_SIGN),
		"interact_radius_pool": _r(GameConfig.INTERACT_RADIUS_POOL),
		"interact_radius_boss_point": _r(GameConfig.INTERACT_RADIUS_BOSS_POINT),
		"ground_size_x": _r(GameConfig.GROUND_SIZE_X),
		"ground_size_z": _r(GameConfig.GROUND_SIZE_Z),
		"boundary_x": _r(GameConfig.BOUNDARY_X),
		"boundary_z": _r(GameConfig.BOUNDARY_Z),
		"platform_top_y": _r(GameConfig.PLATFORM_TOP_Y),
		"platform_edge_tolerance": _r(GameConfig.PLATFORM_EDGE_TOLERANCE),
		"layer_world": GameConfig.LAYER_WORLD,
		"layer_player": GameConfig.LAYER_PLAYER,
		"layer_cam_block": GameConfig.LAYER_CAM_BLOCK,
		"cam_collision_mask": GameConfig.CAM_COLLISION_MASK,
		"cam_block_layer": GameConfig.CAM_BLOCK_LAYER,
		"spawn_pos": _v3(GameConfig.SPAWN_POS),
		"entry_mode": entry_mode,
		"boss_entry_spawn_pos": _v3(GameConfig.BOSS_ENTRY_SPAWN_POS),
		"boss_entry_cam_yaw_deg": _r(GameConfig.BOSS_ENTRY_CAM_YAW_DEG),
		"sign_pos": _v3(GameConfig.SIGN_POS),
		"npc_pos": _v3(GameConfig.NPC_POS),
		"pool_pos": _v3(GameConfig.POOL_POS),
		"dummy_pos": _v3(GameConfig.DUMMY_POS),
		"platform_pos": _v3(GameConfig.PLATFORM_POS),
		"platform_size": _v3(GameConfig.PLATFORM_SIZE),
		"boss_point_pos": _v3(GameConfig.BOSS_POINT_POS),
		"boss_spawn_pos": _v3(GameConfig.BOSS_SPAWN_POS),
		"dodge": {
			"speed": _r(GameConfig.DODGE_SPEED),
			"duration": _r(GameConfig.DODGE_DURATION),
			"cooldown": _r(GameConfig.DODGE_COOLDOWN),
			"invuln": _r(GameConfig.DODGE_INVULN),
		},
		"attack": {
			"cooldown": _r(GameConfig.ATTACK_COOLDOWN),
			"range": _r(GameConfig.ATTACK_RANGE),
			"half_angle_cos": _r(GameConfig.ATTACK_HALF_ANGLE_COS),
			"damage": GameConfig.ATTACK_DAMAGE,
			"visual_time": _r(GameConfig.ATTACK_VISUAL_TIME),
		},
		"camera": {
			"distance_default": _r(GameConfig.CAM_DISTANCE_DEFAULT),
			"distance_min": _r(GameConfig.CAM_DISTANCE_MIN),
			"distance_max": _r(GameConfig.CAM_DISTANCE_MAX),
			"pitch_default_deg": _r(GameConfig.CAM_PITCH_DEFAULT_DEG),
			"pitch_min_deg": _r(GameConfig.CAM_PITCH_MIN_DEG),
			"pitch_max_deg": _r(GameConfig.CAM_PITCH_MAX_DEG),
			"rot_sensitivity": _r(GameConfig.CAM_ROT_SENSITIVITY),
			"pitch_sensitivity": _r(GameConfig.CAM_PITCH_SENSITIVITY),
			"key_rot_speed": _r(GameConfig.CAM_KEY_ROT_SPEED),
			"zoom_step": _r(GameConfig.CAM_ZOOM_STEP),
			"zoom_smooth": _r(GameConfig.CAM_ZOOM_SMOOTH),
			"follow_lag": _r(GameConfig.CAM_FOLLOW_LAG),
			"spring_margin": _r(GameConfig.CAM_SPRING_MARGIN),
			"height_offset": _r(GameConfig.CAM_HEIGHT_OFFSET),
			"shoulder_offset": _r(GameConfig.CAM_SHOULDER_OFFSET),
			"aim_converge": _r(GameConfig.CAM_AIM_CONVERGE),
			"fov": _r(GameConfig.CAM_FOV),
			"look_ahead": _r(GameConfig.CAM_LOOK_AHEAD),
			"idle_face_speed": _r(GameConfig.CAM_IDLE_FACE_SPEED),
		},
		"boss": {
			"max_hp": GameConfig.BOSS_MAX_HP,
			"move_speed": _r(GameConfig.BOSS_MOVE_SPEED),
			"trigger_range": _r(GameConfig.BOSS_TRIGGER_RANGE),
			"attack_cooldown": _r(GameConfig.BOSS_ATTACK_COOLDOWN),
			"stun_time": _r(GameConfig.BOSS_STUN_TIME),
			"flash_time": _r(GameConfig.BOSS_FLASH_TIME),
			"knockback_speed": _r(GameConfig.BOSS_KNOCKBACK_SPEED),
			"smash_windup": _r(GameConfig.BOSS_SMASH_WINDUP),
			"smash_range": _r(GameConfig.BOSS_SMASH_RANGE),
			"smash_damage": GameConfig.BOSS_SMASH_DAMAGE,
			"smash_arc_cos": _r(GameConfig.BOSS_SMASH_ARC_COS),
			"lunge_windup": _r(GameConfig.BOSS_LUNGE_WINDUP),
			"lunge_distance": _r(GameConfig.BOSS_LUNGE_DISTANCE),
			"lunge_time": _r(GameConfig.BOSS_LUNGE_TIME),
			"lunge_range": _r(GameConfig.BOSS_LUNGE_RANGE),
			"lunge_damage": GameConfig.BOSS_LUNGE_DAMAGE,
			"lunge_arc_cos": _r(GameConfig.BOSS_LUNGE_ARC_COS),
			"recovery_time": _r(GameConfig.BOSS_RECOVERY_TIME),
			"radius": _r(GameConfig.BOSS_RADIUS),
			"height": _r(GameConfig.BOSS_HEIGHT),
		},
		"interact_radius": {
			"npc": _r(GameConfig.INTERACT_RADIUS_NPC),
			"sign": _r(GameConfig.INTERACT_RADIUS_SIGN),
			"pool": _r(GameConfig.INTERACT_RADIUS_POOL),
			"boss_point": _r(GameConfig.INTERACT_RADIUS_BOSS_POINT),
		},
	}

static func _build_entities(entry_mode: String = "full_flow") -> Array:
	var entities: Array = []

	entities.append(_box_entity(
		"ground_apron", "ground",
		Vector3(0.0, -0.6, 0.0),
		Vector3(GameConfig.GROUND_SIZE_X * 3.0, 0.4, GameConfig.GROUND_SIZE_Z * 3.0),
		Vector3.ZERO,
		Color(0.17, 0.20, 0.23),
		0.0, 0, 0,
		"视觉外沿地台（纯 MeshInstance3D，无碰撞）"
	))

	entities.append(_box_entity(
		"ground", "ground",
		Vector3(0.0, -0.2, 0.0),
		Vector3(GameConfig.GROUND_SIZE_X, 0.4, GameConfig.GROUND_SIZE_Z),
		Vector3.ZERO,
		Color(0.20, 0.24, 0.26),
		0.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD,
		"24m×16m 可站地面；collision_layer=WORLD|CAM_BLOCK(%d)，兼作相机遮挡" % GameConfig.CAM_BLOCK_LAYER
	))

	var wall_color: Color = Color(0.13, 0.16, 0.18)
	entities.append(_box_entity(
		"wall_west", "wall",
		Vector3(-12.0, 0.25, 0.0),
		Vector3(0.6, 0.5, GameConfig.GROUND_SIZE_Z),
		Vector3.ZERO, wall_color, 0.0, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD,
		"西侧边界墙；玩家活动边界 BOUNDARY_X=%.2f 在墙内侧" % GameConfig.BOUNDARY_X
	))
	entities.append(_box_entity(
		"wall_east", "wall",
		Vector3(12.0, 0.25, 0.0),
		Vector3(0.6, 0.5, GameConfig.GROUND_SIZE_Z),
		Vector3.ZERO, wall_color, 0.0, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD,
		"东侧边界墙；玩家活动边界 BOUNDARY_X=%.2f 在墙内侧" % GameConfig.BOUNDARY_X
	))
	entities.append(_box_entity(
		"wall_north", "wall",
		Vector3(0.0, 0.25, -8.0),
		Vector3(GameConfig.GROUND_SIZE_X, 0.5, 0.6),
		Vector3.ZERO, wall_color, 0.0, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD,
		"北侧边界墙；玩家活动边界 BOUNDARY_Z=%.2f 在墙内侧" % GameConfig.BOUNDARY_Z
	))
	entities.append(_box_entity(
		"wall_south", "wall",
		Vector3(0.0, 0.25, 8.0),
		Vector3(GameConfig.GROUND_SIZE_X, 0.5, 0.6),
		Vector3.ZERO, wall_color, 0.0, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD,
		"南侧边界墙；玩家活动边界 BOUNDARY_Z=%.2f 在墙内侧" % GameConfig.BOUNDARY_Z
	))

	entities.append(_box_entity(
		"sign_village", "sign",
		GameConfig.SIGN_POS + Vector3(0.0, 0.75, 0.0),
		Vector3(1.0, 1.5, 0.18),
		Vector3(0.0, 25.0, 0.0),
		Color(0.62, 0.48, 0.28),
		GameConfig.INTERACT_RADIUS_SIGN,
		GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD,
		"村口告示牌；地面锚点 %.2f,%.2f,%.2f；靠近显示 F 提示，按 F 阅读并再按 F 关闭后推进到 FIGHT_DUMMY 并激活假人" % [
			GameConfig.SIGN_POS.x, GameConfig.SIGN_POS.y, GameConfig.SIGN_POS.z,
		]
	))

	entities.append(_capsule_entity(
		"npc_chen", "npc",
		GameConfig.NPC_POS,
		0.36, 1.7,
		Vector3.ZERO,
		Color(0.16, 0.19, 0.26),
		GameConfig.INTERACT_RADIUS_NPC,
		GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD,
		"陈老栓；胶囊体中心 local y=0.85；头部方块 size=(0.42,0.36,0.42) 挂在胶囊 local y=1.55、颜色 (0.55,0.45,0.36,1)；靠近按 F 两段对话"
	))

	entities.append(_cylinder_entity(
		"pool_wine", "pool",
		GameConfig.POOL_POS,
		1.5, 0.16,
		Color(0.62, 0.46, 0.12),
		GameConfig.INTERACT_RADIUS_POOL,
		0, GameConfig.LAYER_PLAYER,
		"酒糟池；圆柱视觉中心 local y=0.08，自发光 (0.85,0.62,0.15,0.18)；Area3D 仅作检测不自动触发；靠近按 F 查看后解锁二段跳"
	))

	entities.append(_box_entity(
		"platform", "platform",
		GameConfig.PLATFORM_POS + Vector3(0.0, GameConfig.PLATFORM_SIZE.y * 0.5, 0.0),
		GameConfig.PLATFORM_SIZE,
		Vector3.ZERO,
		Color(0.30, 0.36, 0.40),
		0.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD,
		"高台；地面锚点 %.2f,%.2f,%.2f，顶面 y=%.2f；顶面边缘标记 size=(%.2f,0.04,%.2f)、颜色 (0.42,0.50,0.56,1)；解锁二段跳后站上顶面进入 REACH_STAGE" % [
			GameConfig.PLATFORM_POS.x, GameConfig.PLATFORM_POS.y, GameConfig.PLATFORM_POS.z,
			GameConfig.PLATFORM_TOP_Y,
			GameConfig.PLATFORM_SIZE.x - GameConfig.PLATFORM_EDGE_TOLERANCE,
			GameConfig.PLATFORM_SIZE.z - GameConfig.PLATFORM_EDGE_TOLERANCE,
		]
	))

	entities.append(_capsule_entity(
		"dummy_field", "dummy",
		GameConfig.DUMMY_POS,
		0.42, 1.7,
		Vector3.ZERO,
		Color(0.68, 0.62, 0.52),
		0.0,
		GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD,
		"田埂假人；开局 active=false（不追踪/不攻击），告示牌关闭后 activate；HP=%d；胶囊中心 local y=0.85；头方块 0.55×0.22×0.55 色 (0.35,0.26,0.16,1)，臂 0.28×0.28×1.1 色 (0.55,0.42,0.34,1)" % GameConfig.DUMMY_MAX_HP
	))

	entities.append(_box_entity(
		"boss_point", "interactable",
		GameConfig.BOSS_POINT_POS + Vector3(0.0, 0.62, 0.0),
		Vector3(0.42, 1.25, 0.42),
		Vector3.ZERO,
		Color(0.58, 0.42, 0.24),
		GameConfig.INTERACT_RADIUS_BOSS_POINT,
		GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD,
		"旧戏台界碑（Boss 激活门禁）；地面锚点 (%.2f,%.2f,%.2f)；顶部视觉红褐盖板 size=(0.76,0.16,0.76)（纯视觉无碰撞，中心高于地面 1.32m，颜色 0.78,0.30,0.18）；F 打开确认短句，Esc 仅关闭不推进，再按 F 确认后才激活 Boss 并显示 Boss 血条；禁止 body_entered 自动开战" % [
			GameConfig.BOSS_POINT_POS.x, GameConfig.BOSS_POINT_POS.y, GameConfig.BOSS_POINT_POS.z,
		]
	))

	var boss_entity: Dictionary = _capsule_entity(
		"boss_thousand_face", "boss",
		GameConfig.BOSS_SPAWN_POS,
		GameConfig.BOSS_RADIUS, GameConfig.BOSS_HEIGHT,
		Vector3.ZERO,
		Color(0.34, 0.16, 0.18),
		0.0,
		0, 0,
		"千面假人 3D Boss 白盒；开局完全休眠（DORMANT，无追踪/攻击/伤害/碰撞），须经 boss_point 二次 F 确认后激活；HP=%d；胶囊中心 local y=%.2f；头方块 0.5×0.34×0.5 色 (0.52,0.42,0.30,1)，臂 0.34×0.34×1.5 色 (0.48,0.36,0.30,1)；重砸前摇 %.2fs/%.1fm，突进前摇 %.2fs/%.1fm" % [
			GameConfig.BOSS_MAX_HP,
			GameConfig.BOSS_HEIGHT * 0.5,
			GameConfig.BOSS_SMASH_WINDUP,
			GameConfig.BOSS_SMASH_RANGE,
			GameConfig.BOSS_LUNGE_WINDUP,
			GameConfig.BOSS_LUNGE_DISTANCE,
		]
	)
	boss_entity["dormant"] = true
	boss_entity["collision_layer_active"] = GameConfig.LAYER_WORLD
	boss_entity["collision_mask_active"] = GameConfig.LAYER_WORLD
	boss_entity["activation_entity"] = "boss_point"
	boss_entity["hp"] = GameConfig.BOSS_MAX_HP
	entities.append(boss_entity)

	var direct_entry: bool = entry_mode == "boss_direct"
	var player_spawn: Vector3 = GameConfig.BOSS_ENTRY_SPAWN_POS if direct_entry else GameConfig.SPAWN_POS
	var player_notes: String = "3D-1 独立入口出生点（旧戏台界碑前）；胶囊中心 local y=0.8；HP=%d；鼠标左键唯一攻击，Shift 闪避（无敌 %.2fs / 冷却 %.2fs），Space 跳跃/二段跳" % [
		GameConfig.PLAYER_MAX_HP,
		GameConfig.DODGE_INVULN,
		GameConfig.DODGE_COOLDOWN,
	]
	if not direct_entry:
		player_notes = "玩家出生点；胶囊中心 local y=0.8；HP=%d；鼠标左键唯一攻击，Shift 闪避（无敌 %.2fs / 冷却 %.2fs），Space 跳跃/二段跳" % [
			GameConfig.PLAYER_MAX_HP,
			GameConfig.DODGE_INVULN,
			GameConfig.DODGE_COOLDOWN,
		]
	entities.append(_capsule_entity(
		"player", "player",
		player_spawn,
		0.35, 1.6,
		Vector3.ZERO,
		Color(0.28, 0.68, 0.82),
		0.0,
		GameConfig.LAYER_PLAYER, GameConfig.LAYER_WORLD,
		player_notes
	))

	return entities

static func _build_flow(entry_mode: String = "full_flow") -> Dictionary:
	var goals_by_name: Dictionary = {
		"TALK_CHEN": GameConfig.GOAL_TALK_CHEN,
		"READ_SIGN": GameConfig.GOAL_READ_SIGN,
		"FIGHT_DUMMY": GameConfig.GOAL_FIGHT_DUMMY,
		"GO_POOL": GameConfig.GOAL_GO_POOL,
		"UNLOCK_JUMP": GameConfig.GOAL_PLATFORM,
		"REACH_STAGE": GameConfig.GOAL_BOSS_POINT,
		"FIGHT_BOSS": GameConfig.GOAL_FIGHT_BOSS,
		"FINISHED": GameConfig.GOAL_FINISHED,
		"DEAD": GameConfig.DEATH_TEXT,
	}
	var phases: Array = []
	for i in range(PHASE_ORDER.size()):
		var phase_name: String = str(PHASE_ORDER[i])
		phases.append({
			"index": i,
			"name": phase_name,
			"goal": str(goals_by_name.get(phase_name, "")),
		})

	var activation_order: Array = [
		{
			"order": 1,
			"id": "npc_chen",
			"trigger": "TALK_CHEN 阶段，玩家与陈老栓 XZ 距离 <= INTERACT_RADIUS_NPC(%.2f)m，显示 F 提示后按 F 两段对话" % GameConfig.INTERACT_RADIUS_NPC,
			"effect": "phase -> READ_SIGN",
		},
		{
			"order": 2,
			"id": "sign_village",
			"trigger": "READ_SIGN 阶段，玩家与告示牌 XZ 距离 <= INTERACT_RADIUS_SIGN(%.2f)m，按 F 查看告示，再按 F 关闭" % GameConfig.INTERACT_RADIUS_SIGN,
			"effect": "phase -> FIGHT_DUMMY；调用 dummy.activate(player)",
		},
		{
			"order": 3,
			"id": "dummy_field",
			"trigger": "仅在第 2 步后激活；HP=%d" % GameConfig.DUMMY_MAX_HP,
			"effect": "被击败后 phase -> GO_POOL",
		},
		{
			"order": 4,
			"id": "pool_wine",
			"trigger": "GO_POOL 阶段，玩家与酒糟池 XZ 距离 <= INTERACT_RADIUS_POOL(%.2f)m，按 F 查看" % GameConfig.INTERACT_RADIUS_POOL,
			"effect": "解锁二段跳；phase -> UNLOCK_JUMP；按 F 收起对话",
		},
		{
			"order": 5,
			"id": "platform",
			"trigger": "UNLOCK_JUMP 阶段，落在高台顶面（y >= PLATFORM_TOP_Y %.2f 且 XZ 在台面加容差内）" % GameConfig.PLATFORM_TOP_Y,
			"effect": "phase -> REACH_STAGE；目标改为旧戏台界碑",
		},
		{
			"order": 6,
			"id": "boss_point",
			"trigger": "REACH_STAGE 阶段，玩家与旧戏台界碑 XZ 距离 <= INTERACT_RADIUS_BOSS_POINT(%.2f)m，按 F 打开确认短句；Esc 仅关闭不推进；再按 F 确认" % GameConfig.INTERACT_RADIUS_BOSS_POINT,
			"effect": "phase -> FIGHT_BOSS；调用 boss.activate(player)；显示 Boss 血条；目标「%s」" % GameConfig.GOAL_FIGHT_BOSS,
		},
		{
			"order": 7,
			"id": "boss_thousand_face",
			"trigger": "仅在第 6 步后激活；打掉 HP=%d" % GameConfig.BOSS_MAX_HP,
			"effect": "phase -> FINISHED；清理 Boss 攻击判定/范围指示；右上角「%s」；弹出结束卡" % GameConfig.GOAL_FINISHED,
		},
		{
			"order": 8,
			"id": "player",
			"trigger": "玩家 HP <= 0",
			"effect": "phase -> DEAD；显示「%s」；玩家/Boss 停止交互；按 R 重玩" % GameConfig.DEATH_TEXT,
		},
	]

	return {
		"phase_enum": "Main.Phase",
		"entry_mode": entry_mode,
		"entry_phase": "REACH_STAGE" if entry_mode == "boss_direct" else "TALK_CHEN",
		"entry_goal": GameConfig.GOAL_BOSS_POINT if entry_mode == "boss_direct" else GameConfig.GOAL_TALK_CHEN,
		"phases": phases,
		"activation_order": activation_order,
		"gates": {
			"auto_trigger": false,
			"boss_dormant_until_f": true,
			"no_auto_combat": "禁止 body_entered 自动弹框/自动开战；所有交互统一为靠近显示 F 提示 + 按 F 触发",
			"startup_dormant": {
				"dummy": "active=false，直到 sign_village 关闭",
				"boss": "state=DORMANT，collision_layer/mask=0，不追踪/不攻击/无伤害判定，直到 boss_point 二次 F 确认",
			},
			"dialogue_esc": "对话中按 Esc 只关闭对话、不推进阶段；关闭后恢复玩家控制",
		},
		"boss_attacks": {
			"SMASH": {
				"windup": _r(GameConfig.BOSS_SMASH_WINDUP),
				"range": _r(GameConfig.BOSS_SMASH_RANGE),
				"damage": GameConfig.BOSS_SMASH_DAMAGE,
				"arc_cos": _r(GameConfig.BOSS_SMASH_ARC_COS),
				"telegraph": "地面圆盘 + 圆环（半径 %.2fm）" % GameConfig.BOSS_SMASH_RANGE,
			},
			"LUNGE": {
				"windup": _r(GameConfig.BOSS_LUNGE_WINDUP),
				"distance": _r(GameConfig.BOSS_LUNGE_DISTANCE),
				"duration": _r(GameConfig.BOSS_LUNGE_TIME),
				"hit_range": _r(GameConfig.BOSS_LUNGE_RANGE),
				"damage": GameConfig.BOSS_LUNGE_DAMAGE,
				"telegraph": "地面路径矩形（%.2fm×%.2fm）" % [GameConfig.BOSS_LUNGE_RANGE * 2.0, GameConfig.BOSS_LUNGE_DISTANCE],
			},
			"recovery": _r(GameConfig.BOSS_RECOVERY_TIME),
			"cooldown": _r(GameConfig.BOSS_ATTACK_COOLDOWN),
		},
		"restart": "按 R 调用 get_tree().reload_current_scene()：重置玩家/Boss 血量、激活门禁、攻击状态、计时器与 HUD 锁定",
	}

static func _build_ue_notes() -> Dictionary:
	return {
		"unit_scale": 100.0,
		"unit_conversion": "Godot 使用米，Unreal Engine 使用厘米：坐标 ×100。所有 position、size、radius、height、interact_radius 以及速度/距离参数在 UE 中需乘以 100。",
		"units_conversion": "Godot 米 → UE 厘米：坐标 ×100，所有 position、size、radius、height、interact_radius 与速度/距离参数均乘以 100。",
		"axis_conversion": "Godot 为 Y-up 右手系，UE 为 Z-up 左手系。轴向由 glTF 导入器（whiteslice.glb）或映射表处理：坐标 ×100 后，参考映射 UE(X,Y,Z) = (Godot_X*100, Godot_Z*100, Godot_Y*100)，并按导入器要求在 X 或 Y 上翻转一次以修正左右手系。",
		"gltf_import": "whiteslice.glb 是可选白盒视觉快照（glTF 2.0 binary，米/Y-up）；Unreal 的 glTF 导入器会自动完成 Y-up → Z-up 与米 → 厘米换算。GLB 仅作几何/布局参考，不包含玩法脚本与碰撞逻辑。",
		"fallback": "若 whiteslice.glb 导出失败或未生成，直接解析 layout.json 在 UE 中按实体尺寸/位置/颜色重建白盒；也可在 Godot 编辑器手动导出场景 .glb 作为兜底。",
		"rotation_note": "layout.json 中 rotation 为角度制 Euler XYZ；UE 侧按 Z-up 坐标系重算朝向（或直接以 glTF 导入后的旋转为准）。",
	}

static func _box_entity(id: String, type: String, position: Vector3, size: Vector3, rotation_deg: Vector3, color: Color, interact_radius: float, collision_layer: int, collision_mask: int, notes: String) -> Dictionary:
	return {
		"id": id,
		"type": type,
		"shape": "box",
		"position": _v3(position),
		"rotation": _v3(rotation_deg),
		"size": _v3(size),
		"color": _color(color),
		"interact_radius": _r(interact_radius),
		"collision_layer": collision_layer,
		"collision_mask": collision_mask,
		"pivot": "center",
		"notes": notes,
	}

static func _capsule_entity(id: String, type: String, position: Vector3, radius: float, height: float, rotation_deg: Vector3, color: Color, interact_radius: float, collision_layer: int, collision_mask: int, notes: String) -> Dictionary:
	return {
		"id": id,
		"type": type,
		"shape": "capsule",
		"position": _v3(position),
		"rotation": _v3(rotation_deg),
		"radius": _r(radius),
		"height": _r(height),
		"color": _color(color),
		"interact_radius": _r(interact_radius),
		"collision_layer": collision_layer,
		"collision_mask": collision_mask,
		"pivot": "ground",
		"notes": notes,
	}

static func _cylinder_entity(id: String, type: String, position: Vector3, radius: float, height: float, color: Color, interact_radius: float, collision_layer: int, collision_mask: int, notes: String) -> Dictionary:
	return {
		"id": id,
		"type": type,
		"shape": "cylinder",
		"position": _v3(position),
		"rotation": _v3(Vector3.ZERO),
		"radius": _r(radius),
		"height": _r(height),
		"color": _color(color),
		"interact_radius": _r(interact_radius),
		"collision_layer": collision_layer,
		"collision_mask": collision_mask,
		"pivot": "ground",
		"notes": notes,
	}

static func _r(value: float) -> float:
	return snappedf(value, 0.0001)

static func _v3(value: Vector3) -> Array:
	return [_r(value.x), _r(value.y), _r(value.z)]

static func _color(value: Color) -> Array:
	return [_r(value.r), _r(value.g), _r(value.b), _r(value.a)]