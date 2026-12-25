extends RefCounted


const GameConfig = preload("res://scripts/GameConfig.gd")

const EXPORT_VERSION: String = "VSlice-3D-2"
const ENTRY_SCENE_PATH: String = "res://scenes/vslice3d_dual_boss.tscn"
const PRIMARY_EXPORT_DIR: String = "res://export"
const FALLBACK_EXPORT_DIR: String = "user://export"
const LAYOUT_FILENAME: String = "layout.json"
const GLB_FILENAME: String = "whiteslice.glb"

const PHASE_ORDER: Array = [
	"REACH_STAGE",
	"FIGHT_A",
	"TRANSITION",
	"FIGHT_B",
	"FINISHED",
	"DEAD",
]

# ============================================================
# UE 迁移只读预导出：不修改实体、碰撞、颜色、交互半径或玩法状态
# ============================================================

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
	visual_root.name = "VSlice3D_2_Whitebox"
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
	return {
		"meta": _build_meta(),
		"config": _build_config(),
		"entities": _build_entities(),
		"flow": _build_flow(),
		"ue_notes": _build_ue_notes(),
	}

static func _build_meta() -> Dictionary:
	var utc_now: String = Time.get_datetime_string_from_system(true)
	return {
		"unit": "meters",
		"units": "meters",
		"coordinate_system": "Godot Y-up, right-handed (-Z forward, +X right)",
		"rotation_unit": "degrees (Euler XYZ, Godot rotation_degrees order)",
		"generated_at": utc_now + "Z",
		"generated_at_unix": Time.get_unix_time_from_system(),
		"version": EXPORT_VERSION,
		"flow_type": "dual_boss_sequential",
		"scene": ENTRY_SCENE_PATH,
		"exporter": "res://scripts/WhiteboxExporter.gd",
		"read_only_snapshot": true,
	}

static func _build_config() -> Dictionary:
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
		"boss_a_max_hp": GameConfig.BOSS_A_MAX_HP,
		"boss_a_move_speed": _r(GameConfig.BOSS_A_MOVE_SPEED),
		"boss_a_trigger_range": _r(GameConfig.BOSS_A_TRIGGER_RANGE),
		"boss_a_attack_cooldown": _r(GameConfig.BOSS_A_ATTACK_COOLDOWN),
		"boss_a_stun_time": _r(GameConfig.BOSS_A_STUN_TIME),
		"boss_a_flash_time": _r(GameConfig.BOSS_A_FLASH_TIME),
		"boss_a_knockback_speed": _r(GameConfig.BOSS_A_KNOCKBACK_SPEED),
		"boss_a_smash_windup": _r(GameConfig.BOSS_A_SMASH_WINDUP),
		"boss_a_smash_range": _r(GameConfig.BOSS_A_SMASH_RANGE),
		"boss_a_smash_damage": GameConfig.BOSS_A_SMASH_DAMAGE,
		"boss_a_smash_arc_cos": _r(GameConfig.BOSS_A_SMASH_ARC_COS),
		"boss_a_recovery_time": _r(GameConfig.BOSS_A_RECOVERY_TIME),
		"boss_a_radius": _r(GameConfig.BOSS_A_RADIUS),
		"boss_a_height": _r(GameConfig.BOSS_A_HEIGHT),
		"boss_b_max_hp": GameConfig.BOSS_B_MAX_HP,
		"boss_b_move_speed": _r(GameConfig.BOSS_B_MOVE_SPEED),
		"boss_b_trigger_range": _r(GameConfig.BOSS_B_TRIGGER_RANGE),
		"boss_b_stand_range": _r(GameConfig.BOSS_B_STAND_RANGE),
		"boss_b_attack_cooldown": _r(GameConfig.BOSS_B_ATTACK_COOLDOWN),
		"boss_b_stun_time": _r(GameConfig.BOSS_B_STUN_TIME),
		"boss_b_flash_time": _r(GameConfig.BOSS_B_FLASH_TIME),
		"boss_b_knockback_speed": _r(GameConfig.BOSS_B_KNOCKBACK_SPEED),
		"boss_b_lunge_windup": _r(GameConfig.BOSS_B_LUNGE_WINDUP),
		"boss_b_lunge_distance": _r(GameConfig.BOSS_B_LUNGE_DISTANCE),
		"boss_b_lunge_time": _r(GameConfig.BOSS_B_LUNGE_TIME),
		"boss_b_lunge_range": _r(GameConfig.BOSS_B_LUNGE_RANGE),
		"boss_b_lunge_damage": GameConfig.BOSS_B_LUNGE_DAMAGE,
		"boss_b_lunge_arc_cos": _r(GameConfig.BOSS_B_LUNGE_ARC_COS),
		"boss_b_combo_windup": _r(GameConfig.BOSS_B_COMBO_WINDUP),
		"boss_b_combo_range": _r(GameConfig.BOSS_B_COMBO_RANGE),
		"boss_b_combo_damage": GameConfig.BOSS_B_COMBO_DAMAGE,
		"boss_b_combo_arc_cos": _r(GameConfig.BOSS_B_COMBO_ARC_COS),
		"boss_b_recovery_time": _r(GameConfig.BOSS_B_RECOVERY_TIME),
		"boss_b_radius": _r(GameConfig.BOSS_B_RADIUS),
		"boss_b_height": _r(GameConfig.BOSS_B_HEIGHT),
		"boss_transition_pause": _r(GameConfig.BOSS_TRANSITION_PAUSE),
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
		"interact_radius_boss_point": _r(GameConfig.INTERACT_RADIUS_BOSS_POINT),
		"ground_size_x": _r(GameConfig.GROUND_SIZE_X),
		"ground_size_z": _r(GameConfig.GROUND_SIZE_Z),
		"boundary_x": _r(GameConfig.BOUNDARY_X),
		"boundary_z": _r(GameConfig.BOUNDARY_Z),
		"layer_world": GameConfig.LAYER_WORLD,
		"layer_player": GameConfig.LAYER_PLAYER,
		"layer_cam_block": GameConfig.LAYER_CAM_BLOCK,
		"cam_collision_mask": GameConfig.CAM_COLLISION_MASK,
		"cam_block_layer": GameConfig.CAM_BLOCK_LAYER,
		"player_spawn_pos": _v3(GameConfig.PLAYER_SPAWN_POS),
		"entry_cam_yaw_deg": _r(GameConfig.ENTRY_CAM_YAW_DEG),
		"boss_point_pos": _v3(GameConfig.BOSS_POINT_POS),
		"boss_a_spawn_pos": _v3(GameConfig.BOSS_A_SPAWN_POS),
		"boss_b_spawn_pos": _v3(GameConfig.BOSS_B_SPAWN_POS),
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
		},
		"boss_a": {
			"id": "boss_a_heavy",
			"display_name": "Boss A",
			"archetype": "heavy_smash_sweep",
			"max_hp": GameConfig.BOSS_A_MAX_HP,
			"max_hp_approx": 120,
			"move_speed": _r(GameConfig.BOSS_A_MOVE_SPEED),
			"trigger_range": _r(GameConfig.BOSS_A_TRIGGER_RANGE),
			"attack_cooldown": _r(GameConfig.BOSS_A_ATTACK_COOLDOWN),
			"stun_time": _r(GameConfig.BOSS_A_STUN_TIME),
			"flash_time": _r(GameConfig.BOSS_A_FLASH_TIME),
			"knockback_speed": _r(GameConfig.BOSS_A_KNOCKBACK_SPEED),
			"smash_windup": _r(GameConfig.BOSS_A_SMASH_WINDUP),
			"smash_range": _r(GameConfig.BOSS_A_SMASH_RANGE),
			"smash_damage": GameConfig.BOSS_A_SMASH_DAMAGE,
			"smash_arc_cos": _r(GameConfig.BOSS_A_SMASH_ARC_COS),
			"recovery_time": _r(GameConfig.BOSS_A_RECOVERY_TIME),
			"radius": _r(GameConfig.BOSS_A_RADIUS),
			"height": _r(GameConfig.BOSS_A_HEIGHT),
			"normal_color": _color(GameConfig.BOSS_A_NORMAL_COLOR),
			"dormant_color": _color(GameConfig.BOSS_A_DORMANT_COLOR),
			"telegraph_color": _color(GameConfig.BOSS_A_TELEGRAPH_COLOR),
		},
		"boss_b": {
			"id": "boss_b_lunge",
			"display_name": "Boss B",
			"archetype": "lunge_combo",
			"max_hp": GameConfig.BOSS_B_MAX_HP,
			"max_hp_approx": 150,
			"move_speed": _r(GameConfig.BOSS_B_MOVE_SPEED),
			"trigger_range": _r(GameConfig.BOSS_B_TRIGGER_RANGE),
			"stand_range": _r(GameConfig.BOSS_B_STAND_RANGE),
			"attack_cooldown": _r(GameConfig.BOSS_B_ATTACK_COOLDOWN),
			"stun_time": _r(GameConfig.BOSS_B_STUN_TIME),
			"flash_time": _r(GameConfig.BOSS_B_FLASH_TIME),
			"knockback_speed": _r(GameConfig.BOSS_B_KNOCKBACK_SPEED),
			"lunge_windup": _r(GameConfig.BOSS_B_LUNGE_WINDUP),
			"lunge_distance": _r(GameConfig.BOSS_B_LUNGE_DISTANCE),
			"lunge_time": _r(GameConfig.BOSS_B_LUNGE_TIME),
			"lunge_range": _r(GameConfig.BOSS_B_LUNGE_RANGE),
			"lunge_damage": GameConfig.BOSS_B_LUNGE_DAMAGE,
			"lunge_arc_cos": _r(GameConfig.BOSS_B_LUNGE_ARC_COS),
			"combo_windup": _r(GameConfig.BOSS_B_COMBO_WINDUP),
			"combo_range": _r(GameConfig.BOSS_B_COMBO_RANGE),
			"combo_damage": GameConfig.BOSS_B_COMBO_DAMAGE,
			"combo_arc_cos": _r(GameConfig.BOSS_B_COMBO_ARC_COS),
			"recovery_time": _r(GameConfig.BOSS_B_RECOVERY_TIME),
			"radius": _r(GameConfig.BOSS_B_RADIUS),
			"height": _r(GameConfig.BOSS_B_HEIGHT),
			"normal_color": _color(GameConfig.BOSS_B_NORMAL_COLOR),
			"dormant_color": _color(GameConfig.BOSS_B_DORMANT_COLOR),
			"telegraph_color": _color(GameConfig.BOSS_B_TELEGRAPH_COLOR),
		},
		"transition": {
			"pause_seconds": _r(GameConfig.BOSS_TRANSITION_PAUSE),
			"black_screen": false,
			"toast_text": GameConfig.TRANSITION_TEXT,
			"from_phase": "FIGHT_A",
			"to_phase": "FIGHT_B",
		},
		"interact_radius": {
			"boss_point": _r(GameConfig.INTERACT_RADIUS_BOSS_POINT),
		},
	}

static func _build_entities() -> Array:
	var entities: Array = []

	entities.append(_box_entity(
		"ground_apron", "ground",
		Vector3(0.0, -0.6, 0.0),
		Vector3(GameConfig.GROUND_SIZE_X * 3.0, 0.4, GameConfig.GROUND_SIZE_Z * 3.0),
		Vector3.ZERO,
		Color(0.10, 0.135, 0.145),
		0.0, 0, 0,
		"视觉外沿地台（纯 MeshInstance3D，无碰撞）"
	))

	entities.append(_box_entity(
		"ground", "ground",
		Vector3(0.0, -0.2, 0.0),
		Vector3(GameConfig.GROUND_SIZE_X, 0.4, GameConfig.GROUND_SIZE_Z),
		Vector3.ZERO,
		Color(0.18, 0.235, 0.245),
		0.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD,
		"24m×16m 可站灰/深青灰白盒地面；collision_layer=WORLD|CAM_BLOCK(%d)，兼作相机遮挡" % GameConfig.CAM_BLOCK_LAYER
	))

	var wall_color: Color = Color(0.105, 0.135, 0.145)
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

	var gate_entity: Dictionary = _box_entity(
		"boss_point", "interactable",
		GameConfig.BOSS_POINT_POS + Vector3(0.0, 0.62, 0.0),
		Vector3(0.42, 1.25, 0.42),
		Vector3.ZERO,
		Color(0.58, 0.42, 0.24),
		GameConfig.INTERACT_RADIUS_BOSS_POINT,
		GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD,
		"旧戏台/田埂界碑（双 Boss 激活门禁）；地面锚点 (%.2f,%.2f,%.2f)；顶部视觉红褐盖板 size=(0.76,0.16,0.76)（纯视觉无碰撞，颜色 0.78,0.30,0.18）；REACH_STAGE 靠近 %.2fm 显示 F 提示，第一次 F 打开确认短句，Esc 仅关闭不推进，第二次 F 确认后才激活 Boss A；禁止 body_entered 自动开战" % [
			GameConfig.BOSS_POINT_POS.x, GameConfig.BOSS_POINT_POS.y, GameConfig.BOSS_POINT_POS.z,
			GameConfig.INTERACT_RADIUS_BOSS_POINT,
		]
	)
	gate_entity["activates"] = "boss_a_heavy"
	entities.append(gate_entity)

	var boss_a_entity: Dictionary = _capsule_entity(
		"boss_a_heavy", "boss",
		GameConfig.BOSS_A_SPAWN_POS,
		GameConfig.BOSS_A_RADIUS, GameConfig.BOSS_A_HEIGHT,
		Vector3.ZERO,
		GameConfig.BOSS_A_NORMAL_COLOR,
		0.0,
		0, 0,
		"Boss A（重砸/横扫型）3D 白盒；开局完全休眠（DORMANT，无追踪/攻击/伤害/碰撞），经 boss_point 二次 F 确认后激活；HP=%d；胶囊中心 local y=%.2f；重砸/横扫前摇 %.2fs，地面圆盘/圆环范围 %.1fm、正面大扇形 arc_cos=%.2f、伤害 %d；受击闪白 %.2fs/短硬直 %.2fs；死亡清理判定后进入 1.2s 转场" % [
			GameConfig.BOSS_A_MAX_HP,
			GameConfig.BOSS_A_HEIGHT * 0.5,
			GameConfig.BOSS_A_SMASH_WINDUP,
			GameConfig.BOSS_A_SMASH_RANGE,
			GameConfig.BOSS_A_SMASH_ARC_COS,
			GameConfig.BOSS_A_SMASH_DAMAGE,
			GameConfig.BOSS_A_FLASH_TIME,
			GameConfig.BOSS_A_STUN_TIME,
		]
	)
	boss_a_entity["boss_kind"] = "A"
	boss_a_entity["dormant"] = true
	boss_a_entity["collision_layer_active"] = GameConfig.LAYER_WORLD
	boss_a_entity["collision_mask_active"] = GameConfig.LAYER_WORLD
	boss_a_entity["activation_entity"] = "boss_point"
	boss_a_entity["activation_order"] = 1
	boss_a_entity["hp"] = GameConfig.BOSS_A_MAX_HP
	boss_a_entity["telegraph_color"] = _color(GameConfig.BOSS_A_TELEGRAPH_COLOR)
	boss_a_entity["smash_windup"] = _r(GameConfig.BOSS_A_SMASH_WINDUP)
	boss_a_entity["smash_range"] = _r(GameConfig.BOSS_A_SMASH_RANGE)
	boss_a_entity["smash_damage"] = GameConfig.BOSS_A_SMASH_DAMAGE
	boss_a_entity["recovery_time"] = _r(GameConfig.BOSS_A_RECOVERY_TIME)
	entities.append(boss_a_entity)

	var boss_b_entity: Dictionary = _capsule_entity(
		"boss_b_lunge", "boss",
		GameConfig.BOSS_B_SPAWN_POS,
		GameConfig.BOSS_B_RADIUS, GameConfig.BOSS_B_HEIGHT,
		Vector3.ZERO,
		GameConfig.BOSS_B_NORMAL_COLOR,
		0.0,
		0, 0,
		"Boss B（突进/连击型）3D 白盒；开局完全休眠，Boss A 死亡并经过 %.1fs 白盒转场提示后才激活；HP=%d；胶囊中心 local y=%.2f；突进前摇 %.2fs、距离 %.1fm/%.2fs、命中范围 %.1fm、伤害 %d；随后接 0.45s 前摇范围 %.1fm 连击横扫（伤害 %d），再后摇 %.2fs + 冷却 %.2fs，不无限连发；中前摇可被 Shift 无敌帧规避" % [
			GameConfig.BOSS_TRANSITION_PAUSE,
			GameConfig.BOSS_B_MAX_HP,
			GameConfig.BOSS_B_HEIGHT * 0.5,
			GameConfig.BOSS_B_LUNGE_WINDUP,
			GameConfig.BOSS_B_LUNGE_DISTANCE,
			GameConfig.BOSS_B_LUNGE_TIME,
			GameConfig.BOSS_B_LUNGE_RANGE,
			GameConfig.BOSS_B_LUNGE_DAMAGE,
			GameConfig.BOSS_B_COMBO_RANGE,
			GameConfig.BOSS_B_COMBO_DAMAGE,
			GameConfig.BOSS_B_RECOVERY_TIME,
			GameConfig.BOSS_B_ATTACK_COOLDOWN,
		]
	)
	boss_b_entity["boss_kind"] = "B"
	boss_b_entity["dormant"] = true
	boss_b_entity["collision_layer_active"] = GameConfig.LAYER_WORLD
	boss_b_entity["collision_mask_active"] = GameConfig.LAYER_WORLD
	boss_b_entity["activation_entity"] = "boss_a_death_transition"
	boss_b_entity["activation_order"] = 2
	boss_b_entity["hp"] = GameConfig.BOSS_B_MAX_HP
	boss_b_entity["telegraph_color"] = _color(GameConfig.BOSS_B_TELEGRAPH_COLOR)
	boss_b_entity["lunge_windup"] = _r(GameConfig.BOSS_B_LUNGE_WINDUP)
	boss_b_entity["lunge_distance"] = _r(GameConfig.BOSS_B_LUNGE_DISTANCE)
	boss_b_entity["lunge_range"] = _r(GameConfig.BOSS_B_LUNGE_RANGE)
	boss_b_entity["lunge_damage"] = GameConfig.BOSS_B_LUNGE_DAMAGE
	boss_b_entity["combo_windup"] = _r(GameConfig.BOSS_B_COMBO_WINDUP)
	boss_b_entity["combo_range"] = _r(GameConfig.BOSS_B_COMBO_RANGE)
	boss_b_entity["combo_damage"] = GameConfig.BOSS_B_COMBO_DAMAGE
	boss_b_entity["recovery_time"] = _r(GameConfig.BOSS_B_RECOVERY_TIME)
	entities.append(boss_b_entity)

	entities.append(_capsule_entity(
		"player", "player",
		GameConfig.PLAYER_SPAWN_POS,
		0.35, 1.6,
		Vector3.ZERO,
		Color(0.28, 0.68, 0.82),
		0.0,
		GameConfig.LAYER_PLAYER, GameConfig.LAYER_WORLD,
		"玩家入口出生点（旧戏台界碑前）；胶囊中心 local y=0.8；HP=%d；鼠标左键唯一攻击，Shift 闪避（无敌 %.2fs / 冷却 %.2fs），Space 跳跃/二段跳；初始朝向相机 yaw=%.1f°" % [
			GameConfig.PLAYER_MAX_HP,
			GameConfig.DODGE_INVULN,
			GameConfig.DODGE_COOLDOWN,
			GameConfig.ENTRY_CAM_YAW_DEG,
		]
	))

	return entities

static func _build_flow() -> Dictionary:
	var goals_by_name: Dictionary = {
		"REACH_STAGE": GameConfig.GOAL_START,
		"FIGHT_A": GameConfig.GOAL_FIGHT_BOSS_A,
		"TRANSITION": GameConfig.GOAL_FIGHT_BOSS_B,
		"FIGHT_B": GameConfig.GOAL_FIGHT_BOSS_B,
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
			"id": "boss_point",
			"trigger": "REACH_STAGE 阶段，玩家与旧戏台界碑 XZ 距离 <= INTERACT_RADIUS_BOSS_POINT(%.2f)m，显示 F 提示后按 F 打开确认短句；Esc 仅关闭不推进；再按 F 确认" % GameConfig.INTERACT_RADIUS_BOSS_POINT,
			"effect": "phase -> FIGHT_A；调用 boss_a.activate(player)；显示 Boss A 血条（HP=%d）；目标「%s」；此时 Boss B 仍保持 DORMANT" % [GameConfig.BOSS_A_MAX_HP, GameConfig.GOAL_FIGHT_BOSS_A],
		},
		{
			"order": 2,
			"id": "boss_a_heavy",
			"trigger": "仅在 FIGHT_A 阶段激活；HP=%d；重砸/横扫前摇 %.2fs（范围 %.1fm，伤害 %d）" % [GameConfig.BOSS_A_MAX_HP, GameConfig.BOSS_A_SMASH_WINDUP, GameConfig.BOSS_A_SMASH_RANGE, GameConfig.BOSS_A_SMASH_DAMAGE],
			"effect": "被击败后清理碰撞/判定/范围指示，phase -> TRANSITION；隐藏 Boss A 血条；目标「%s」；显示 %.2fs 白盒转场提示（不黑屏）" % [GameConfig.GOAL_FIGHT_BOSS_B, GameConfig.BOSS_TRANSITION_PAUSE],
		},
		{
			"order": 3,
			"id": "transition",
			"trigger": "TRANSITION 阶段等待 BOSS_TRANSITION_PAUSE=%.2fs 计时结束，期间两只 Boss 均无伤害判定" % GameConfig.BOSS_TRANSITION_PAUSE,
			"effect": "调用 boss_b.activate(player)；phase -> FIGHT_B；显示 Boss B 血条（HP=%d）；目标保持「%s」" % [GameConfig.BOSS_B_MAX_HP, GameConfig.GOAL_FIGHT_BOSS_B],
		},
		{
			"order": 4,
			"id": "boss_b_lunge",
			"trigger": "仅在 FIGHT_B 阶段激活；HP=%d；突进前摇 %.2fs + 连击横扫前摇 %.2fs（均可被 Shift 无敌帧规避），后摇 %.2fs + 冷却 %.2fs" % [GameConfig.BOSS_B_MAX_HP, GameConfig.BOSS_B_LUNGE_WINDUP, GameConfig.BOSS_B_COMBO_WINDUP, GameConfig.BOSS_B_RECOVERY_TIME, GameConfig.BOSS_B_ATTACK_COOLDOWN],
			"effect": "被击败后清理碰撞/判定/范围指示，phase -> FINISHED；隐藏 Boss 血条与顶部 Toast；右上角「%s」；弹出结束卡" % GameConfig.GOAL_FINISHED,
		},
		{
			"order": 5,
			"id": "player",
			"trigger": "玩家 HP <= 0",
			"effect": "phase -> DEAD；隐藏对话/交互提示/Boss 血条/Toast，显示「%s」；按 R 重玩" % GameConfig.DEATH_TEXT,
		},
		{
			"order": 6,
			"id": "restart",
			"trigger": "非对话状态按 R（或结束卡/死亡面板按 R）",
			"effect": "reload_current_scene：重置两只 Boss 血量/状态/位置、转场计时、玩家血量、UI 锁定与所有面板",
		},
	]

	return {
		"phase_enum": "Main.Phase",
		"phases": phases,
		"activation_order": activation_order,
		"gates": {
			"auto_trigger": false,
			"boss_dormant_until_f": true,
			"no_auto_combat": "禁止 body_entered 自动弹框/自动开战；所有交互统一为靠近显示 F 提示 + 按 F 触发",
			"startup_dormant": {
				"boss_a": "state=DORMANT，collision_layer/mask=0，不追踪/不攻击/无伤害判定，直到 boss_point 二次 F 确认",
				"boss_b": "state=DORMANT，collision_layer/mask=0，不追踪/不攻击/无伤害判定，直到 Boss A 死亡后 %.2fs 转场结束" % GameConfig.BOSS_TRANSITION_PAUSE,
			},
			"dialogue_esc": "对话中按 Esc 只关闭对话、不推进阶段；关闭后恢复玩家控制",
			"transition": "Boss A 死亡后白盒转场 %.2fs，不黑屏、不隐藏场景" % GameConfig.BOSS_TRANSITION_PAUSE,
		},
		"boss_attacks": {
			"boss_a": {
				"SMASH": {
					"windup": _r(GameConfig.BOSS_A_SMASH_WINDUP),
					"range": _r(GameConfig.BOSS_A_SMASH_RANGE),
					"damage": GameConfig.BOSS_A_SMASH_DAMAGE,
					"arc_cos": _r(GameConfig.BOSS_A_SMASH_ARC_COS),
					"telegraph": "地面圆盘 + 圆环（半径 %.2fm）" % GameConfig.BOSS_A_SMASH_RANGE,
				},
				"recovery": _r(GameConfig.BOSS_A_RECOVERY_TIME),
				"cooldown": _r(GameConfig.BOSS_A_ATTACK_COOLDOWN),
			},
			"boss_b": {
				"LUNGE": {
					"windup": _r(GameConfig.BOSS_B_LUNGE_WINDUP),
					"distance": _r(GameConfig.BOSS_B_LUNGE_DISTANCE),
					"duration": _r(GameConfig.BOSS_B_LUNGE_TIME),
					"hit_range": _r(GameConfig.BOSS_B_LUNGE_RANGE),
					"damage": GameConfig.BOSS_B_LUNGE_DAMAGE,
					"telegraph": "地面路径矩形（%.2fm×%.2fm）" % [GameConfig.BOSS_B_LUNGE_RANGE * 2.0, GameConfig.BOSS_B_LUNGE_DISTANCE],
				},
				"COMBO_SWEEP": {
					"windup": _r(GameConfig.BOSS_B_COMBO_WINDUP),
					"range": _r(GameConfig.BOSS_B_COMBO_RANGE),
					"damage": GameConfig.BOSS_B_COMBO_DAMAGE,
					"arc_cos": _r(GameConfig.BOSS_B_COMBO_ARC_COS),
					"telegraph": "地面圆盘 + 圆环（半径 %.2fm）" % GameConfig.BOSS_B_COMBO_RANGE,
				},
				"recovery": _r(GameConfig.BOSS_B_RECOVERY_TIME),
				"cooldown": _r(GameConfig.BOSS_B_ATTACK_COOLDOWN),
			},
		},
		"ui_texts": {
			"goal_start": GameConfig.GOAL_START,
			"goal_fight_boss_a": GameConfig.GOAL_FIGHT_BOSS_A,
			"goal_fight_boss_b": GameConfig.GOAL_FIGHT_BOSS_B,
			"goal_finished": GameConfig.GOAL_FINISHED,
			"death": GameConfig.DEATH_TEXT,
			"end_card": GameConfig.END_CARD_TEXT,
			"keys": GameConfig.KEYS_TEXT,
		},
		"restart": "按 R 调用 get_tree().reload_current_scene()：重置 Boss A/B 血量、激活门禁、位置、状态、转场计时、玩家血量与 HUD 锁定",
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

static func _r(value: float) -> float:
	return snappedf(value, 0.0001)

static func _v3(value: Vector3) -> Array:
	return [_r(value.x), _r(value.y), _r(value.z)]

static func _color(value: Color) -> Array:
	return [_r(value.r), _r(value.g), _r(value.b), _r(value.a)]