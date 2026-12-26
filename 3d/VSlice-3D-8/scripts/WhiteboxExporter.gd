extends RefCounted

const GameConfig = preload("res://scripts/GameConfig.gd")
const RuleSystem = preload("res://scripts/RuleSystem.gd")

const EXPORT_VERSION: String = "VSlice-3D-8"
const ENTRY_SCENE_PATH: String = "res://scenes/vslice3d_ch1_slice.tscn"
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")
const Chapter1Config = preload("res://scripts/Chapter1Config.gd")
const Chapter1Props = preload("res://scripts/Chapter1Props.gd")
const PRIMARY_EXPORT_DIR: String = "res://export"
const FALLBACK_EXPORT_DIR: String = "user://export"
const LAYOUT_FILENAME: String = "layout.json"
const GLB_FILENAME: String = "whiteslice.glb"

static func export_all(main_scene: Node, primary_dir: String = PRIMARY_EXPORT_DIR, fallback_dir: String = FALLBACK_EXPORT_DIR) -> Dictionary:
	var layout_result: Dictionary = export_layout(main_scene, primary_dir, fallback_dir)
	var glb_result: Dictionary = export_glb(main_scene, primary_dir, fallback_dir)
	return {
		"layout": layout_result,
		"glb": glb_result,
	}

static func export_layout(main_scene: Node, primary_dir: String = PRIMARY_EXPORT_DIR, fallback_dir: String = FALLBACK_EXPORT_DIR) -> Dictionary:
	var payload: Dictionary = build_layout(main_scene)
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
	var primary_result: Dictionary = _try_write_glb(main_scene, primary_path, fallback_path)

	if bool(primary_result.get("ok", false)):
		print("[UE导出] whiteslice.glb -> %s（实际路径：%s，%d bytes）" % [
			str(primary_result.get("path", "")),
			str(primary_result.get("global_path", "")),
			int(primary_result.get("size_bytes", 0)),
		])
		return primary_result

	print("[UE导出] whiteslice.glb 导出失败（%s）；不影响游戏运行，layout.json 结果保持不变，可改用编辑器导出 .glb 兜底。" % str(primary_result.get("error", "unknown")))
	return primary_result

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

static func _try_write_glb(main_scene: Node, primary_path: String, fallback_path: String) -> Dictionary:
	var primary_global: String = ProjectSettings.globalize_path(primary_path)
	if main_scene == null or not is_instance_valid(main_scene):
		return {
			"ok": false,
			"path": "",
			"global_path": "",
			"used_fallback": false,
			"size_bytes": 0,
			"error": "场景根节点无效，无法导出 GLB",
		}
	var visual_root: Node3D = _build_glb_visual_root(main_scene)
	if visual_root == null:
		return {
			"ok": false,
			"path": "",
			"global_path": "",
			"used_fallback": false,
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
			"path": "",
			"global_path": "",
			"used_fallback": false,
			"size_bytes": 0,
			"error": "GLTFDocument.append_from_scene 失败（err=%d）" % append_err,
		}
	var tmp_dir: String = "user://export"
	var dir_err: String = _ensure_dir(tmp_dir)
	if dir_err != "":
		visual_root.free()
		return {
			"ok": false,
			"path": "",
			"global_path": "",
			"used_fallback": false,
			"size_bytes": 0,
			"error": dir_err,
		}
	var tmp_path: String = tmp_dir.path_join("_whiteslice_tmp.glb")
	var tmp_global: String = ProjectSettings.globalize_path(tmp_path)
	var write_err: int = gltf_doc.write_to_filesystem(gltf_state, tmp_global)
	visual_root.free()
	if write_err != OK or not FileAccess.file_exists(tmp_path):
		return {
			"ok": false,
			"path": "",
			"global_path": "",
			"used_fallback": false,
			"size_bytes": 0,
			"error": "GLTFDocument.write_to_filesystem 失败（err=%d）" % write_err,
		}
	var glb_bytes: PackedByteArray = FileAccess.get_file_as_bytes(tmp_path)
	DirAccess.remove_absolute(tmp_global)
	if glb_bytes.size() < 12 or glb_bytes.slice(0, 4).get_string_from_ascii() != "glTF":
		return {
			"ok": false,
			"path": "",
			"global_path": "",
			"used_fallback": false,
			"size_bytes": glb_bytes.size(),
			"error": "GLB 文件魔数校验失败（size=%d）" % glb_bytes.size(),
		}
	var primary_copy: Dictionary = _copy_glb_bytes(glb_bytes, primary_path, primary_global)
	if bool(primary_copy.get("ok", false)):
		primary_copy["used_fallback"] = false
		return primary_copy
	var fallback_global: String = ProjectSettings.globalize_path(fallback_path)
	var fallback_copy: Dictionary = _copy_glb_bytes(glb_bytes, fallback_path, fallback_global)
	if bool(fallback_copy.get("ok", false)):
		fallback_copy["used_fallback"] = true
		return fallback_copy
	return {
		"ok": false,
		"path": "",
		"global_path": "",
		"used_fallback": false,
		"size_bytes": glb_bytes.size(),
		"error": "%s | %s" % [str(primary_copy.get("error", "")), str(fallback_copy.get("error", ""))],
	}

static func _copy_glb_bytes(glb_bytes: PackedByteArray, path: String, global_path: String) -> Dictionary:
	var dir_err: String = _ensure_dir(path.get_base_dir())
	if dir_err != "":
		return {"ok": false, "path": path, "global_path": global_path, "size_bytes": 0, "error": dir_err}
	var out: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		return {"ok": false, "path": path, "global_path": global_path, "size_bytes": 0, "error": "无法写入 %s（err=%d）" % [path, FileAccess.get_open_error()]}
	out.store_buffer(glb_bytes)
	out.flush()
	out.close()
	if not FileAccess.file_exists(path):
		return {"ok": false, "path": path, "global_path": global_path, "size_bytes": 0, "error": "GLB 写入后文件不存在"}
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() != glb_bytes.size() or bytes.size() < 12 or bytes.slice(0, 4).get_string_from_ascii() != "glTF":
		return {"ok": false, "path": path, "global_path": global_path, "size_bytes": bytes.size(), "error": "GLB 复制后校验失败"}
	return {"ok": true, "path": path, "global_path": global_path, "size_bytes": bytes.size(), "error": ""}

static func _ensure_dir(dir_path: String) -> String:
	var dir_global: String = ProjectSettings.globalize_path(dir_path)
	var mk_err: int = DirAccess.make_dir_recursive_absolute(dir_global)
	if mk_err != OK and not DirAccess.dir_exists_absolute(dir_global):
		return "无法创建目录 %s（global=%s，err=%d）" % [dir_path, dir_global, mk_err]
	return ""

static func _build_glb_visual_root(main_scene: Node) -> Node3D:
	var meshes: Array = []
	_collect_visible_meshes(main_scene, meshes)
	if meshes.is_empty():
		return null
	var visual_root: Node3D = Node3D.new()
	visual_root.name = "VSlice3D_3_Whitebox"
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
		"flow_type": "prologue_selection_chapter1_combat_vslice8",
		"difficulty_mode": GameConfig.DIFFICULTY_MODE,
		"difficulty_label": GameConfig.DIFFICULTY_LABEL,
		"scene": ENTRY_SCENE_PATH,
		"exporter": "res://scripts/WhiteboxExporter.gd",
		"read_only_snapshot": true,
	}

static func _build_config() -> Dictionary:
	var cfg: Dictionary = {
		"difficulty_mode": GameConfig.DIFFICULTY_MODE,
		"difficulty_label": GameConfig.DIFFICULTY_LABEL,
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
		"attack_recovery_time": _r(GameConfig.ATTACK_RECOVERY_TIME),
		"attack_recovery_move_mult": _r(GameConfig.ATTACK_RECOVERY_MOVE_MULT),
		"attack_hit_y_tolerance": _r(GameConfig.ATTACK_HIT_Y_TOLERANCE),
		"ground_size_x": _r(GameConfig.GROUND_SIZE_X),
		"ground_size_z": _r(GameConfig.GROUND_SIZE_Z),
		"boundary_x": _r(GameConfig.BOUNDARY_X),
		"boundary_z": _r(GameConfig.BOUNDARY_Z),
		"player_spawn_pos": _v3(GameConfig.PLAYER_SPAWN_POS),
		"entry_cam_yaw_deg": _r(GameConfig.ENTRY_CAM_YAW_DEG),
		"safe_fall_y": _r(GameConfig.SAFE_FALL_Y),
		"chen_pos": _v3(GameConfig.CHEN_POS),
		"notice_pos": _v3(GameConfig.NOTICE_POS),
		"pool_pos": _v3(GameConfig.POOL_POS),
		"altar_pos": _v3(GameConfig.ALTAR_POS),
		"lamp_pos": _v3(GameConfig.LAMP_POS),
		"paper_figure_pos": _v3(GameConfig.PAPER_FIGURE_POS),
		"blow_lamp_pos": _v3(GameConfig.BLOW_LAMP_POS),
		"seal_altar_pos": _v3(GameConfig.SEAL_ALTAR_POS),
		"interact_radius_chen": _r(GameConfig.INTERACT_RADIUS_CHEN),
		"interact_radius_notice": _r(GameConfig.INTERACT_RADIUS_NOTICE),
		"interact_radius_pool": _r(GameConfig.INTERACT_RADIUS_POOL),
		"interact_radius_altar": _r(GameConfig.INTERACT_RADIUS_ALTAR),
		"interact_radius_lamp": _r(GameConfig.INTERACT_RADIUS_LAMP),
		"interact_radius_paper_figure": _r(GameConfig.INTERACT_RADIUS_PAPER_FIGURE),
		"interact_radius_blow_lamp": _r(GameConfig.INTERACT_RADIUS_BLOW_LAMP),
		"interact_radius_seal_altar": _r(GameConfig.INTERACT_RADIUS_SEAL_ALTAR),
		"hall_center": _v3(GameConfig.HALL_CENTER),
		"hall_size": _v3(GameConfig.HALL_SIZE),
		"hall_top_y": _r(GameConfig.HALL_TOP_Y),
		"beam_pos": _v3(GameConfig.BEAM_POS),
		"beam_size": _v3(GameConfig.BEAM_SIZE),
		"beam_top_y": _r(GameConfig.BEAM_TOP_Y),
		"moon_safe_y_tolerance": _r(GameConfig.MOON_SAFE_Y_TOLERANCE),
		"moon_graze_margin": _r(GameConfig.MOON_GRAZE_MARGIN),
		"moon_graze_y_tolerance": _r(GameConfig.MOON_GRAZE_Y_TOLERANCE),
		"moon_bypass_iframes": GameConfig.MOON_BYPASS_IFRAMES,
		"moon_graze_mult": _r(GameConfig.MOON_GRAZE_MULT),
		"boss_name": GameConfig.BOSS_NAME,
		"boss_max_hp": GameConfig.BOSS_MAX_HP,
		"seal_max": GameConfig.SEAL_MAX,
		"phase2_hp_ratio": _r(GameConfig.PHASE2_HP_RATIO),
		"phase3_hp_ratio": _r(GameConfig.PHASE3_HP_RATIO),
		"boss_move_speed": _r(GameConfig.BOSS_MOVE_SPEED),
		"boss_radius": _r(GameConfig.BOSS_RADIUS),
		"boss_height": _r(GameConfig.BOSS_HEIGHT),
		"boss_activate_delay": _r(GameConfig.BOSS_ACTIVATE_DELAY),
		"face_interval": _r(GameConfig.FACE_INTERVAL),
		"hit_flash_time": _r(GameConfig.HIT_FLASH_TIME),
		"boss_spawn_pos": _v3(GameConfig.BOSS_SPAWN_POS),
		"boss_arena_pos": _v3(GameConfig.BOSS_ARENA_POS),
		"boss_roof_pos": _v3(GameConfig.BOSS_ROOF_POS),
		"face_hit_y_tolerance": _r(GameConfig.FACE_HIT_Y_TOLERANCE),
		"xi_windup": _r(GameConfig.XI_WINDUP),
		"xi_dash_distance": _r(GameConfig.XI_DASH_DISTANCE),
		"xi_dash_time": _r(GameConfig.XI_DASH_TIME),
		"xi_hit_width": _r(GameConfig.XI_HIT_WIDTH),
		"xi_damage": GameConfig.XI_DAMAGE,
		"xi_recover": _r(GameConfig.XI_RECOVER),
		"nu_windup": _r(GameConfig.NU_WINDUP),
		"nu_radius": _r(GameConfig.NU_RADIUS),
		"nu_damage": GameConfig.NU_DAMAGE,
		"nu_recover": _r(GameConfig.NU_RECOVER),
		"ai_windup": _r(GameConfig.AI_WINDUP),
		"ai_range": _r(GameConfig.AI_RANGE),
		"ai_arc_cos": _r(GameConfig.AI_ARC_COS),
		"ai_damage": GameConfig.AI_DAMAGE,
		"ai_recover": _r(GameConfig.AI_RECOVER),
		"ju_windup": _r(GameConfig.JU_WINDUP),
		"ju_radius": _r(GameConfig.JU_RADIUS),
		"ju_damage": GameConfig.JU_DAMAGE,
		"ju_recover": _r(GameConfig.JU_RECOVER),
		"xiao_windup": _r(GameConfig.XIAO_WINDUP),
		"xiao_summon_count": GameConfig.XIAO_SUMMON_COUNT,
		"xiao_max_alive": GameConfig.XIAO_MAX_ALIVE,
		"xiao_recover": _r(GameConfig.XIAO_RECOVER),
		"minion_hp": GameConfig.MINION_HP,
		"minion_speed": _r(GameConfig.MINION_SPEED),
		"minion_damage": GameConfig.MINION_DAMAGE,
		"minion_attack_range": _r(GameConfig.MINION_ATTACK_RANGE),
		"minion_attack_interval": _r(GameConfig.MINION_ATTACK_INTERVAL),
		"minion_attack_windup": _r(GameConfig.MINION_ATTACK_WINDUP),
		"sweep_windup": _r(GameConfig.SWEEP_WINDUP),
		"sweep_radius": _r(GameConfig.SWEEP_RADIUS),
		"sweep_damage": GameConfig.SWEEP_DAMAGE,
		"sweep_active": _r(GameConfig.SWEEP_ACTIVE),
		"sweep_recover": _r(GameConfig.SWEEP_RECOVER),
		"offer_interval": _r(GameConfig.OFFER_INTERVAL),
		"offer_first_delay": _r(GameConfig.OFFER_FIRST_DELAY),
		"offer_max_alive": GameConfig.OFFER_MAX_ALIVE,
		"offer_heal_ratio": _r(GameConfig.OFFER_HEAL_RATIO),
		"offer_hp": GameConfig.OFFER_HP,
		"offer_speed": _r(GameConfig.OFFER_SPEED),
		"offer_reach_dist": _r(GameConfig.OFFER_REACH_DIST),
		"offer_spawn_points": _v3_array(GameConfig.OFFER_SPAWN_POINTS),
		"grab_windup": _r(GameConfig.GRAB_WINDUP),
		"grab_distance": _r(GameConfig.GRAB_DISTANCE),
		"grab_time": _r(GameConfig.GRAB_TIME),
		"grab_hit_radius": _r(GameConfig.GRAB_HIT_RADIUS),
		"grab_min_interval": _r(GameConfig.GRAB_MIN_INTERVAL),
		"grab_max_interval": _r(GameConfig.GRAB_MAX_INTERVAL),
		"grab_first_delay": _r(GameConfig.GRAB_FIRST_DELAY),
		"grab_miss_pause": _r(GameConfig.GRAB_MISS_PAUSE),
		"grab_hit_pause": _r(GameConfig.GRAB_HIT_PAUSE),
		"reverse_duration": _r(GameConfig.REVERSE_DURATION),
		"reverse_mash_required": GameConfig.REVERSE_MASH_REQUIRED,
		"moon_ascend_time": _r(GameConfig.MOON_ASCEND_TIME),
		"moon_first_delay": _r(GameConfig.MOON_FIRST_DELAY),
		"moon_windup": _r(GameConfig.MOON_WINDUP),
		"moon_impact_time": _r(GameConfig.MOON_IMPACT_TIME),
		"moon_output_window": _r(GameConfig.MOON_OUTPUT_WINDOW),
		"moon_loop_pause": _r(GameConfig.MOON_LOOP_PAUSE),
		"moon_damage": GameConfig.MOON_DAMAGE,
		"duty_task_count": GameConfig.DUTY_TASK_COUNT,
		"duty_required": GameConfig.DUTY_REQUIRED,
		"recovery_max_pips": GameConfig.RECOVERY_MAX_PIPS,
		"frenzy_duration": _r(GameConfig.FRENZY_DURATION),
		"frenzy_walk_speed": _r(GameConfig.FRENZY_WALK_SPEED),
		"frenzy_arrive_dist": _r(GameConfig.FRENZY_ARRIVE_DIST),
		"frenzy_blow_play_delay": _r(GameConfig.FRENZY_BLOW_PLAY_DELAY),
		"pressure_verse_lock_time": _r(GameConfig.PRESSURE_VERSE_LOCK_TIME),
		"pressure_verse_boss_uses": GameConfig.PRESSURE_VERSE_BOSS_USES,
		"pressure_verse_pip_gain": GameConfig.PRESSURE_VERSE_PIP_GAIN,
		"in_role_pip_cap": GameConfig.IN_ROLE_PIP_CAP,
		"taboo_pip_gain": GameConfig.TABOO_PIP_GAIN,
		"frenzy_tipsiness_gain": GameConfig.FRENZY_TIPSINESS_GAIN,
		"tipsiness_max": GameConfig.TIPSINESS_MAX,
		"rule_zone_id": GameConfig.RULE_ZONE_ID,
		"rule_zone_name": GameConfig.RULE_ZONE_NAME,
		"rulebook_key": "TAB",
		"rulebook_key_alt": "B",
		"rulebook_annotations": GameConfig.RULEBOOK_ANNOTATIONS,
		"rulebook_yellow_rule_ids": GameConfig.RULEBOOK_YELLOW_RULE_IDS,
		"rulebook_no_nav_arrows": GameConfig.RULEBOOK_NO_NAV_ARROWS,
		"rulebook_no_extra_tabs": GameConfig.RULEBOOK_NO_EXTRA_TABS,
		"retribution_delay_default": _r(GameConfig.RETRIBUTION_DELAY_DEFAULT),
		"retribution_delay_chapter1_min": _r(GameConfig.RETRIBUTION_DELAY_CHAPTER1_MIN),
		"retribution_delay_chapter1_max": _r(GameConfig.RETRIBUTION_DELAY_CHAPTER1_MAX),
		"retribution_delay_test_fast": _r(GameConfig.RETRIBUTION_DELAY_TEST_FAST),
		"retribution_pip2_delay_mult": _r(GameConfig.RETRIBUTION_PIP2_DELAY_MULT),
		"retribution_max_layers": GameConfig.RETRIBUTION_MAX_LAYERS,
		"retribution_recur_compress": _r(GameConfig.RETRIBUTION_RECUR_COMPRESS),
		"retribution_warn_stage1_time": _r(GameConfig.RETRIBUTION_WARN_STAGE1_TIME),
		"retribution_warn_stage2_time": _r(GameConfig.RETRIBUTION_WARN_STAGE2_TIME),
		"retribution_warn_stage3_time": _r(GameConfig.RETRIBUTION_WARN_STAGE3_TIME),
		"rule_violation_feedback_time": _r(GameConfig.RULE_VIOLATION_FEEDBACK_TIME),
		"lost_soul_duration": _r(GameConfig.LOST_SOUL_DURATION),
		"lost_soul_spawn_plan": GameConfig.LOST_SOUL_SPAWN_PLAN.duplicate(true),
		"lost_soul_jipi": {"hp": GameConfig.LOST_SOUL_JIPI_HP, "speed": _r(GameConfig.LOST_SOUL_JIPI_SPEED), "damage": GameConfig.LOST_SOUL_JIPI_DAMAGE, "range": _r(GameConfig.LOST_SOUL_JIPI_ATTACK_RANGE), "windup": _r(GameConfig.LOST_SOUL_JIPI_ATTACK_WINDUP), "interval": _r(GameConfig.LOST_SOUL_JIPI_ATTACK_INTERVAL)},
		"lost_soul_kusang": {"hp": GameConfig.LOST_SOUL_KUSANG_HP, "speed": _r(GameConfig.LOST_SOUL_KUSANG_SPEED), "damage": GameConfig.LOST_SOUL_KUSANG_DAMAGE, "summon_interval": _r(GameConfig.LOST_SOUL_KUSANG_SUMMON_INTERVAL), "max_summons": GameConfig.LOST_SOUL_KUSANG_MAX_SUMMONS},
		"lost_soul_villager": {"hp": GameConfig.LOST_SOUL_VILLAGER_HP, "speed": _r(GameConfig.LOST_SOUL_VILLAGER_SPEED), "damage": GameConfig.LOST_SOUL_VILLAGER_DAMAGE, "range": _r(GameConfig.LOST_SOUL_VILLAGER_ATTACK_RANGE), "windup": _r(GameConfig.LOST_SOUL_VILLAGER_ATTACK_WINDUP), "interval": _r(GameConfig.LOST_SOUL_VILLAGER_ATTACK_INTERVAL)},
		"lost_soul_summon": {"hp": GameConfig.LOST_SOUL_SUMMON_HP, "speed": _r(GameConfig.LOST_SOUL_SUMMON_SPEED), "damage": GameConfig.LOST_SOUL_SUMMON_DAMAGE, "range": _r(GameConfig.LOST_SOUL_SUMMON_ATTACK_RANGE), "windup": _r(GameConfig.LOST_SOUL_SUMMON_ATTACK_WINDUP), "interval": _r(GameConfig.LOST_SOUL_SUMMON_ATTACK_INTERVAL)},
		"interact_radius_temple": _r(GameConfig.INTERACT_RADIUS_TEMPLE),
		"interact_radius_rule_point": _r(GameConfig.INTERACT_RADIUS_RULE_POINT),
		"cam_distance_default": _r(GameConfig.CAM_DISTANCE_DEFAULT),
		"cam_distance_min": _r(GameConfig.CAM_DISTANCE_MIN),
		"cam_distance_max": _r(GameConfig.CAM_DISTANCE_MAX),
		"cam_pitch_default_deg": _r(GameConfig.CAM_PITCH_DEFAULT_DEG),
		"cam_pitch_min_deg": _r(GameConfig.CAM_PITCH_MIN_DEG),
		"cam_pitch_max_deg": _r(GameConfig.CAM_PITCH_MAX_DEG),
		"cam_rot_sensitivity": _r(GameConfig.CAM_ROT_SENSITIVITY),
		"cam_pitch_sensitivity": _r(GameConfig.CAM_PITCH_SENSITIVITY),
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
		"layer_world": GameConfig.LAYER_WORLD,
		"layer_player": GameConfig.LAYER_PLAYER,
		"layer_cam_block": GameConfig.LAYER_CAM_BLOCK,
		"cam_collision_mask": GameConfig.CAM_COLLISION_MASK,
		"cam_block_layer": GameConfig.CAM_BLOCK_LAYER,
		"face_ids": GameConfig.BOSS_FACE_IDS,
		"face_labels": GameConfig.BOSS_FACE_LABELS,
		"face_colors": _color_array(GameConfig.BOSS_FACE_COLORS),
		"phase2_hp_threshold": GameConfig.PHASE2_HP_THRESHOLD,
		"phase3_hp_threshold": GameConfig.PHASE3_HP_THRESHOLD,
		"preset_normal": _preset_dict(GameConfig.PRESET_NORMAL),
		"preset_practice": _preset_dict(GameConfig.PRESET_PRACTICE),
		"prologue": {
			"opening_auto_unlock_time": _r(PrologueConfig.OPENING_AUTO_UNLOCK_TIME),
			"opening_page_count": PrologueConfig.OPENING_PAGES.size(),
			"bind_radius": _r(PrologueConfig.BIND_RADIUS),
			"bind_line_count": PrologueConfig.BIND_LINES.size(),
			"stuck_hint_seconds": _r(PrologueConfig.STUCK_HINT_SECONDS),
			"stuck_hint_radius": _r(PrologueConfig.STUCK_HINT_RADIUS),
			"save_path": PrologueConfig.SAVE_PATH,
			"save_version": PrologueConfig.SAVE_VERSION,
			"startup_fresh_on_launch": PrologueConfig.STARTUP_FRESH_ON_LAUNCH,
			"startup_save_policy": PrologueConfig.STARTUP_SAVE_POLICY,
			"run_version": PrologueConfig.RUN_VERSION,
			"main_scene": PrologueConfig.MAIN_SCENE_PATH,
			"memory_villager_pos": _v3(PrologueConfig.MEMORY_VILLAGER_POS),
			"memory_villager_radius": _r(PrologueConfig.MEMORY_VILLAGER_RADIUS),
			"prologue_dummy_pos": _v3(PrologueConfig.PROLOGUE_DUMMY_POS),
			"prologue_dummy_radius": _r(PrologueConfig.PROLOGUE_DUMMY_RADIUS),
			"dummy_max_hp": PrologueConfig.DUMMY_MAX_HP,
			"dummy_damage": PrologueConfig.DUMMY_DAMAGE,
			"dummy_windup": _r(PrologueConfig.DUMMY_WINDUP),
			"dummy_cooldown": _r(PrologueConfig.DUMMY_COOLDOWN),
			"wake_spawn_pos": _v3(PrologueConfig.WAKE_SPAWN_POS),
			"wake_spawn_yaw_deg": _r(PrologueConfig.WAKE_SPAWN_YAW_DEG),
			"wake_exit_pos": _v3(PrologueConfig.WAKE_EXIT_POS),
			"wake_spawn_exit_distance": _r(PrologueConfig.WAKE_SPAWN_EXIT_DISTANCE),
			"wake_well_pos": _v3(PrologueConfig.WAKE_WELL_POS),
			"wake_well_visual_radius_top": _r(GameConfig.WAKE_WELL_VISUAL_RADIUS_TOP),
			"wake_well_visual_radius_bottom": _r(GameConfig.WAKE_WELL_VISUAL_RADIUS_BOTTOM),
			"wake_well_visual_height": _r(GameConfig.WAKE_WELL_VISUAL_HEIGHT),
			"wake_well_collision_radius": _r(GameConfig.WAKE_WELL_COLLISION_RADIUS),
			"wake_well_collision_height": _r(GameConfig.WAKE_WELL_COLLISION_HEIGHT),
			"wake_spawn_well_clearance_min": _r(GameConfig.WAKE_SPAWN_WELL_CLEARANCE_MIN),
			"wake_spawn_well_clearance_max": _r(GameConfig.WAKE_SPAWN_WELL_CLEARANCE_MAX),
			"wake_path_avoid_point": _v3(GameConfig.WAKE_PATH_AVOID_POINT),
		},
		"selection": {
			"point_total": PrologueConfig.POINT_TOTAL,
			"talent_pick_count": PrologueConfig.TALENT_PICK_COUNT,
			"genders": PrologueConfig.GENDERS.duplicate(),
			"name_presets": PrologueConfig.NAME_PRESETS.duplicate(),
			"name_random_pool": [],
			"name_gender_split": PrologueConfig.NAME_GENDER_SPLIT,
			"male_presets": PrologueConfig.MALE_NAME_PRESETS.duplicate(),
			"female_presets": PrologueConfig.FEMALE_NAME_PRESETS.duplicate(),
			"name_list_shared": false,
			"name_list_source": PrologueConfig.NAME_LIST_SOURCE,
			"name_source_file": PrologueConfig.NAME_SOURCE_FILE,
			"name_source_lines": PrologueConfig.NAME_SOURCE_LINES,
			"name_appendix_raw": PrologueConfig.NAME_APPENDIX_RAW,
			"name_gender_rule_status": PrologueConfig.NAME_RULE_STATUS,
			"name_custom_enabled": PrologueConfig.NAME_CUSTOM_ENABLED,
			"name_random_enabled": PrologueConfig.NAME_RANDOM_ENABLED,
			"name_source": "作者最新名单：男 晏清/朗润/昭晖/景行/温叙，女 栖梧/归朴/安澜/灵均/望舒；不支持自命名",
			"origin_count": PrologueConfig.ORIGINS.size(),
			"school_count": PrologueConfig.SCHOOLS.size(),
			"talent_count": PrologueConfig.TALENTS.size(),
			"attribute_count": PrologueConfig.ATTRIBUTES.size(),
			"appearance_count": PrologueConfig.APPEARANCE.size(),
			"panel_tabs": PrologueConfig.PANEL_TABS.duplicate(),
		},
		"combat7": _build_combat7_config(),
		"v8": {
			"prologue_wake_move_mult": _r(GameConfig.PROLOGUE_WAKE_MOVE_MULT),
			"prologue_wake_lock_actions": GameConfig.PROLOGUE_WAKE_LOCK_ACTIONS,
			"block_hold_decay_time": _r(GameConfig.BLOCK_HOLD_DECAY_TIME),
			"block_recover_time": _r(GameConfig.BLOCK_RECOVER_TIME),
			"block_rearm_delay": _r(GameConfig.BLOCK_REARM_DELAY),
			"block_min_effect": _r(GameConfig.BLOCK_MIN_EFFECT),
			"block_feedback_time": _r(GameConfig.BLOCK_FEEDBACK_TIME),
			"perfect_dodge_window": _r(GameConfig.PERFECT_DODGE_WINDOW),
			"hitstop_skill": _r(GameConfig.HITSTOP_SKILL),
			"hitstop_crit": _r(GameConfig.HITSTOP_CRIT),
			"hud_stage_fade_time": _r(GameConfig.HUD_STAGE_FADE_TIME),
			"boss_arena_center": _v3(GameConfig.BOSS_ARENA_CENTER),
			"boss_arena_bounds_half": [GameConfig.BOSS_ARENA_BOUNDS_HALF.x, GameConfig.BOSS_ARENA_BOUNDS_HALF.y],
			"boss_platform": _v3(GameConfig.BOSS_PLATFORM_POS),
			"boss_eave": _v3(GameConfig.BOSS_EAVE_POS),
			"save_path": GameConfig.SAVE_PATH_RUN,
			"save_version": GameConfig.SAVE_VERSION_RUN,
			"enemy_hp_debug_numbers": GameConfig.ENEMY_HP_LABEL_DEBUG_NUMBERS,
		},
	}
	cfg["whitebox_foundation"] = _json_safe(Chapter1Props.foundation_config())
	return cfg

static func _build_combat7_config() -> Dictionary:
	var wines: Array = []
	for w in GameConfig.WINES:
		wines.append(w.duplicate(true))
	var skills: Dictionary = {}
	for sid in GameConfig.SKILLS.keys():
		var one: Dictionary = {}
		var school: Dictionary = GameConfig.SKILLS[sid]
		for slot in school.keys():
			one[slot] = school[slot].duplicate(true)
		skills[sid] = one
	return {
		"tipsy_max": GameConfig.TIPSINESS_MAX,
		"tipsy_tier_thresholds": GameConfig.TIPSY_TIER_THRESHOLDS.duplicate(),
		"tipsy_tier_names": GameConfig.TIPSY_TIER_NAMES.duplicate(),
		"tipsy_tier_attack": GameConfig.TIPSY_TIER_ATTACK.duplicate(),
		"tipsy_tier_crit": GameConfig.TIPSY_TIER_CRIT.duplicate(),
		"tipsy_tier_speed": GameConfig.TIPSY_TIER_SPEED.duplicate(),
		"tipsy_tier_desc": GameConfig.TIPSY_TIER_DESC.duplicate(),
		"tipsy_parry_time": _r(GameConfig.TIPSY_PARRY_TIME),
		"tipsy_decay_idle": _r(GameConfig.TIPSY_DECAY_IDLE),
		"tipsy_decay_combat": _r(GameConfig.TIPSY_DECAY_COMBAT),
		"wines": wines,
		"wine_default_count": GameConfig.WINE_DEFAULT_COUNT,
		"wine_infinite": GameConfig.WINE_INFINITE,
		"wine_refill_on_restart": GameConfig.WINE_REFILL_ON_RESTART,
		"drink_time": _r(GameConfig.DRINK_TIME),
		"drink_interrupt_on_hit": GameConfig.DRINK_INTERRUPT_ON_HIT,
		"drink_consume_on_interrupt": GameConfig.DRINK_CONSUME_ON_INTERRUPT,
		"liquor_gain_reduction_per_point": _r(GameConfig.LIQUOR_GAIN_REDUCTION_PER_POINT),
		"liquor_gain_reduction_cap": _r(GameConfig.LIQUOR_GAIN_REDUCTION_CAP),
		"liquor_heal_per_point": _r(GameConfig.LIQUOR_HEAL_PER_POINT),
		"wine_lure_time": _r(GameConfig.WINE_LURE_TIME),
		"ult_placeholder_enabled": GameConfig.ULT_PLACEHOLDER_ENABLED,
		"ult_placeholder_damage": GameConfig.ULT_PLACEHOLDER_DAMAGE,
		"ult_placeholder_radius": _r(GameConfig.ULT_PLACEHOLDER_RADIUS),
		"block_damage_reduction": _r(GameConfig.BLOCK_DAMAGE_REDUCTION),
		"block_move_mult": _r(GameConfig.BLOCK_MOVE_MULT),
		"block_max_pips": GameConfig.BLOCK_MAX_PIPS,
		"block_pip_interval": _r(GameConfig.BLOCK_PIP_INTERVAL),
		"block_decay_delay": _r(GameConfig.BLOCK_DECAY_DELAY),
		"block_decay_interval": _r(GameConfig.BLOCK_DECAY_INTERVAL),
		"block_break_time": _r(GameConfig.BLOCK_BREAK_TIME),
		"block_hold_decay_time": _r(GameConfig.BLOCK_HOLD_DECAY_TIME),
		"block_recover_time": _r(GameConfig.BLOCK_RECOVER_TIME),
		"block_rearm_delay": _r(GameConfig.BLOCK_REARM_DELAY),
		"block_front_dot": _r(GameConfig.BLOCK_FRONT_DOT),
		"parry_damage_taken_mult": _r(GameConfig.PARRY_DAMAGE_TAKEN_MULT),
		"defense_damage_taken_min": _r(GameConfig.DEFENSE_DAMAGE_TAKEN_MIN),
		"player_hit_stun": _r(GameConfig.PLAYER_HIT_STUN),
		"stamina_max": _r(GameConfig.STAMINA_MAX),
		"stamina_cost_ground_dodge": _r(GameConfig.STAMINA_COST_GROUND_DODGE),
		"stamina_cost_air_dodge": _r(GameConfig.STAMINA_COST_AIR_DODGE),
		"stamina_cost_jump": _r(GameConfig.STAMINA_COST_JUMP),
		"stamina_cost_double_jump": _r(GameConfig.STAMINA_COST_DOUBLE_JUMP),
		"stamina_regen_delay": _r(GameConfig.STAMINA_REGEN_DELAY),
		"stamina_regen_combat": _r(GameConfig.STAMINA_REGEN_COMBAT),
		"stamina_regen_idle": _r(GameConfig.STAMINA_REGEN_IDLE),
		"mp_max": GameConfig.MP_MAX,
		"mp_regen_idle": _r(GameConfig.MP_REGEN_IDLE),
		"mp_regen_combat": _r(GameConfig.MP_REGEN_COMBAT),
		"crit_base": _r(GameConfig.CRIT_BASE),
		"crit_cap": _r(GameConfig.CRIT_CAP),
		"crit_damage_mult": _r(GameConfig.CRIT_DAMAGE_MULT),
		"dodge_rate_cap": _r(GameConfig.DODGE_RATE_CAP),
		"height_layer_y": [GameConfig.HEIGHT_LAYER_0_Y, GameConfig.HEIGHT_LAYER_1_Y, GameConfig.HEIGHT_LAYER_2_Y],
		"height_body": {
			"player": _r(GameConfig.HEIGHT_BODY_PLAYER),
			"normal": _r(GameConfig.HEIGHT_BODY_NORMAL),
			"elite": _r(GameConfig.HEIGHT_BODY_ELITE),
			"boss": _r(GameConfig.HEIGHT_BODY_BOSS),
		},
		"height_bands": {
			"ground_melee": [_r(GameConfig.HEIGHT_BANDS["ground_melee"].x), _r(GameConfig.HEIGHT_BANDS["ground_melee"].y)],
			"slam": [_r(GameConfig.HEIGHT_BANDS["slam"].x), _r(GameConfig.HEIGHT_BANDS["slam"].y)],
			"low_sweep": [_r(GameConfig.HEIGHT_BANDS["low_sweep"].x), _r(GameConfig.HEIGHT_BANDS["low_sweep"].y)],
			"anti_air": [_r(GameConfig.HEIGHT_BANDS["anti_air"].x), _r(GameConfig.HEIGHT_BANDS["anti_air"].y)],
			"air_attack": [_r(GameConfig.HEIGHT_BANDS["air_attack"].x), _r(GameConfig.HEIGHT_BANDS["air_attack"].y)],
			"legacy_all": [_r(GameConfig.HEIGHT_BANDS["legacy_all"].x), _r(GameConfig.HEIGHT_BANDS["legacy_all"].y)],
		},
		"height_layer_test_positions": [_v3(GameConfig.HEIGHT_LAYER_TEST_1_POS), _v3(GameConfig.HEIGHT_LAYER_TEST_2_POS)],
		"hidden_placeholder_positions": _v3_array(GameConfig.HIDDEN_PLACEHOLDER_POSITIONS),
		"skills": skills,
		"skill3_empty": GameConfig.SKILL3_EMPTY,
		"talent_mapping": PrologueConfig.TALENTS.duplicate(true),
		"attribute_mapping": PrologueConfig.ATTRIBUTES.duplicate(true),
		"boss_tuning": {
			"boss_max_hp": GameConfig.BOSS_MAX_HP,
			"seal_max": GameConfig.SEAL_MAX,
			"phase2_hp_ratio": _r(GameConfig.PHASE2_HP_RATIO),
			"phase3_hp_ratio": _r(GameConfig.PHASE3_HP_RATIO),
			"moon_damage": GameConfig.MOON_DAMAGE,
			"moon_fall_pos": _v3(GameConfig.MOON_FALL_POS),
			"moon_fall_radius": _r(GameConfig.MOON_FALL_RADIUS),
			"moon_height_tag": "slam",
			"sweep_height_tag": "low_sweep",
			"nu_slam_height_tag": "slam",
			"xi_pounce_height_tag": "legacy_all",
			"ai_wave_height_tag": "legacy_all",
			"grab_height_tag": "legacy_all",
		},
	}

static func _build_entities() -> Array:
	var out: Array = []
	out.append(_box_entity("ground_apron", "apron", Vector3(0.0, -0.6, 0.0), Vector3(GameConfig.GROUND_SIZE_X * 3.0, 0.4, GameConfig.GROUND_SIZE_Z * 3.0), Vector3.ZERO, Color(0.10, 0.135, 0.145), 0.0, 0, 0, "场外暗色底板（仅装饰，无碰撞；不可见边界）"))
	out.append(_box_entity("ground", "ground", Vector3(0.0, -0.2, 0.0), Vector3(GameConfig.GROUND_SIZE_X, 0.4, GameConfig.GROUND_SIZE_Z), Vector3.ZERO, Color(0.18, 0.235, 0.245), 0.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD, "主场地地面 64m×44m，顶面 y=0；CAM_BLOCK 层供镜头避让；玩家活动边界 x±30.4 / z±20.4；酒糟池处视觉挖洞但碰撞保留整面", {
		"map_size": [_r(GameConfig.GROUND_SIZE_X), _r(GameConfig.GROUND_SIZE_Z)],
		"pool_visual_hole": {"center": _v3(GameConfig.POOL_POS), "half_size": Chapter1Props.POOL_HOLE_HALF},
	}))
	var ww_size: Vector3 = Vector3(0.36, 3.0, GameConfig.GROUND_SIZE_Z + 0.36)
	var we_size: Vector3 = Vector3(0.5, 3.0, GameConfig.GROUND_SIZE_Z + 0.5)
	var wn_size: Vector3 = Vector3(GameConfig.GROUND_SIZE_X + 0.8, 3.0, 0.8)
	var ws_size: Vector3 = Vector3(GameConfig.GROUND_SIZE_X + 0.4, 3.0, 0.4)
	out.append(_box_entity("wall_west", "wall", Vector3(-GameConfig.GROUND_SIZE_X * 0.5, 1.5, 0.0), ww_size, Vector3.ZERO, Color(0.30, 0.36, 0.22), 0.0, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD, "西侧边界碰撞墙（竹篱伪装，视觉段 boundary_west_seg_* 高 1.5~2.1m）；碰撞高 3.0m 防掉出；只挡玩家，不顶镜头", {
		"boundary_side": "west", "boundary_style": "bamboo_fence", "collision_height": 3.0, "visual_only_segments": "boundary_west_seg_*"}))
	out.append(_box_entity("wall_east", "wall", Vector3(GameConfig.GROUND_SIZE_X * 0.5, 1.5, 0.0), we_size, Vector3.ZERO, Color(0.36, 0.35, 0.33), 0.0, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD, "东侧边界碰撞墙（断墙伪装，视觉段 boundary_east_seg_* 高 1.5~2.5m）；碰撞高 3.0m 防掉出；只挡玩家，不顶镜头", {
		"boundary_side": "east", "boundary_style": "broken_wall", "collision_height": 3.0, "visual_only_segments": "boundary_east_seg_*"}))
	out.append(_box_entity("wall_north", "wall", Vector3(0.0, 1.5, -GameConfig.GROUND_SIZE_Z * 0.5), wn_size, Vector3.ZERO, Color(0.28, 0.30, 0.20), 0.0, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD, "北侧边界碰撞墙（田埂伪装，视觉段 boundary_north_seg_* 高 0.95~1.3m）；碰撞高 3.0m 防掉出；只挡玩家，不顶镜头", {
		"boundary_side": "north", "boundary_style": "field_ridge", "collision_height": 3.0, "visual_only_segments": "boundary_north_seg_*"}))
	out.append(_box_entity("wall_south", "wall", Vector3(0.0, 1.5, GameConfig.GROUND_SIZE_Z * 0.5), ws_size, Vector3.ZERO, Color(0.62, 0.70, 0.76), 0.0, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD, "南侧边界碰撞墙（雾墙伪装，半透明视觉段 boundary_south_seg_* 高 2.4~3.0m）；碰撞高 3.0m 防掉出；只挡玩家，不顶镜头", {
		"boundary_side": "south", "boundary_style": "fog_wall", "collision_height": 3.0, "visual_only_segments": "boundary_south_seg_*", "visual_alpha": 0.22}))

	out.append(_capsule_entity("chen_laoshuang", "npc", GameConfig.CHEN_POS, 0.4, 1.9, GameConfig.INTERACT_RADIUS_CHEN, Color(0.62, 0.52, 0.36), 0, "陈老栓：门禁第 1 步；按 F 对话，确认后 chen_talked=true；无碰撞/无触发器（纯 F + 距离判定）"))
	out.append(_box_entity("notice_board", "interactable", GameConfig.NOTICE_POS, Vector3(1.3, 1.4, 0.16), Vector3.ZERO, Color(0.76, 0.68, 0.50), GameConfig.INTERACT_RADIUS_NOTICE, 0, 0, "告示牌：门禁第 2 步（需 chen_talked）；确认后 notice_read=true；内容含三件事、忌讳吹灯、压祟句「脸不对，别看」"))
	out.append(_box_entity("wine_pool", "interactable", GameConfig.POOL_POS, Vector3(4.4, 0.56, 4.4), Vector3.ZERO, Color(0.20, 0.30, 0.34), GameConfig.INTERACT_RADIUS_POOL, 0, 0, "酒糟池：门禁第 3/4 步（需 notice_read）；第一次 F 查看→pool_checked；第二次 F 打捞→recovered_broth_obtained，解锁二段跳/行当守祠人/压祟句；下沉池体+八边形石沿可站", {
		"hollow_basin": true,
		"surface_y": Chapter1Props.POOL_SURFACE_Y,
		"surface_material_slot": Chapter1Props.POOL_SURFACE_MATERIAL_SLOT,
		"rim_top_y": Chapter1Props.POOL_RIM_HEIGHT,
		"rim_outer_radius": Chapter1Props.POOL_OUTER_RADIUS,
		"rim_inner_radius": Chapter1Props.POOL_INNER_RADIUS,
		"rim_segment_entity_prefix": "pool_rim_segment_",
		"surface_entity_id": "pool_surface",
		"future_model_path": "",
	}))
	out.append(_box_entity("seal_altar", "interactable", GameConfig.SEAL_ALTAR_POS, Vector3(1.3, 1.8, 0.9), Vector3.ZERO, Color(0.34, 0.30, 0.38), GameConfig.INTERACT_RADIUS_SEAL_ALTAR, 0, 0, "封坛台：需 recovered_broth_obtained；F 开对话→再 F 确认才开战（Esc 取消不开战）"))
	out.append(_box_entity("offering_table", "duty_task", GameConfig.ALTAR_POS, Vector3(1.6, 0.9, 0.7), Vector3.ZERO, Color(0.44, 0.28, 0.20), GameConfig.INTERACT_RADIUS_ALTAR, 0, 0, "供桌：守祠人三件事 1「扫供桌」；需 duty_unlocked；每轮仅 F 结算一次（布尔标记+按键确认锁+同帧防重），计 1/3；3/3 入戏后重复 F 只提示不加戏份；仅出戏或祟醒清零后重置可重做"))
	out.append(_box_entity("long_lamp", "duty_task", GameConfig.LAMP_POS, Vector3(0.46, 1.7, 0.46), Vector3.ZERO, Color(1.0, 0.76, 0.32), GameConfig.INTERACT_RADIUS_LAMP, 0, 0, "长明灯：守祠人三件事 2「添灯油」；需 duty_unlocked；每轮仅 F 结算一次，计 1/3；领取行当前不追溯；入戏后重复 F 只提示"))
	out.append(_box_entity("paper_figure", "duty_task", GameConfig.PAPER_FIGURE_POS, Vector3(0.5, 1.45, 0.26), Vector3.ZERO, Color(0.82, 0.22, 0.18), GameConfig.INTERACT_RADIUS_PAPER_FIGURE, 0, 0, "红纸人：守祠人三件事 3「摆正红纸人」；需 duty_unlocked；每轮仅 F 结算一次，计 1/3；3/3 → in_role=true（入戏），重复 F 只提示不加戏份"))
	out.append(_box_entity("blow_lamp_point", "taboo_point", GameConfig.BLOW_LAMP_POS, Vector3(0.4, 1.55, 0.4), Vector3.ZERO, Color(1.0, 0.70, 0.26), GameConfig.INTERACT_RADIUS_BLOW_LAMP, 0, 0, "吹灯忌讳点：未领取行当不结算不弹对话；F 开确认对话→F 确认才结算（Esc 取消不结算，每次确认只结算一次）；戏份>0 → 出戏清三件事 + 复苏度 +1（不受入戏保护）；戏份==0 → 只提示不加格；祟醒期间不结算；祟醒时玩家自动走到此点"))
	out.append(_box_entity("offering", "rule_trial", GameConfig.RULE_OFFERING_POS, Vector3(1.1, 0.76, 1.0), Vector3.ZERO, Color(0.48, 0.34, 0.20), GameConfig.INTERACT_RADIUS_RULE_POINT, 0, 0, "村里供品：规则 R1-03 试探点；按 F 吃供品即违规（任意时段），叠失魂暗记；无碰撞，仅 F + 距离"))
	out.append(_box_entity("day_night_bell", "rule_switch", GameConfig.DAY_NIGHT_BELL_POS, Vector3(1.1, 1.6, 0.72), Vector3.ZERO, Color(0.58, 0.30, 0.22), GameConfig.INTERACT_RADIUS_RULE_POINT, 0, 0, "更鼓：按 F 切换白天/夜晚（最小昼夜状态模拟，不做完整昼夜天气系统）"))
	out.append(_box_entity("rule_trial_villager", "rule_trial", GameConfig.RULE_VILLAGER_POS, Vector3(0.56, 1.9, 0.44), Vector3.ZERO, Color(0.62, 0.54, 0.40), GameConfig.INTERACT_RADIUS_RULE_POINT, 0, 0, "村民（活人）：R1-01 试探点；白天按 F 跟村民走→违规 day_trust_villager；夜晚跟活人安全（提示不踩线）"))
	out.append(_box_entity("rule_trial_fake", "rule_trial", GameConfig.RULE_FAKE_POS, Vector3(0.54, 1.85, 0.42), Vector3.ZERO, Color(0.72, 0.56, 0.58), GameConfig.INTERACT_RADIUS_RULE_POINT, 0, 0, "假人：R1-01 试探点；夜晚按 F 跟假人走→违规 night_trust_fake；白天跟假人安全（提示不踩线）"))
	out.append(_box_entity("rule_trial_go_out", "rule_trial", GameConfig.RULE_GO_OUT_POS, Vector3(1.9, 1.9, 0.32), Vector3.ZERO, Color(0.40, 0.30, 0.22), GameConfig.INTERACT_RADIUS_RULE_POINT, 0, 0, "村口门槛（出门）：R1-02 试探点；夜晚按 F 天黑出门→违规 night_go_out；白天安全"))
	out.append(_box_entity("rule_trial_call_name", "rule_trial", GameConfig.RULE_CALL_NAME_POS, Vector3(1.4, 1.5, 0.24), Vector3.ZERO, Color(0.30, 0.26, 0.24), GameConfig.INTERACT_RADIUS_RULE_POINT, 0, 0, "叫名应答点：R1-02 试探点；夜晚按 F 应答叫名→违规 night_answer_name；白天安全"))
	out.append(_box_entity("land_temple", "temple", GameConfig.LAND_TEMPLE_POS, Vector3(2.2, 1.18, 1.6), Vector3.ZERO, Color(0.42, 0.34, 0.26), GameConfig.INTERACT_RADIUS_TEMPLE, 0, 0, "土地庙：按 F 消掉未爆报应暗记（temple_cleared）；已爆发失魂不能消（只能硬吃或逃）；祟醒/对话/规则簿中无效；无碰撞，仅 F + 距离"))
	out.append(_box_entity("beam", "platform", GameConfig.BEAM_POS, GameConfig.BEAM_SIZE, Vector3.ZERO, Color(0.46, 0.32, 0.20), 0.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD, "房梁高台：顶面 y=2.4（BEAM_TOP_Y）；双跳可达；站上去可躲月砸并避免 R1-04 违规（安全判定见 flow.boss.phase3.moon_judge）；CAM_BLOCK 层", {
		"top_y": _r(GameConfig.BEAM_TOP_Y),
		"top_rect_xz": [GameConfig.BEAM_POS.x - GameConfig.BEAM_SIZE.x * 0.5, GameConfig.BEAM_POS.z - GameConfig.BEAM_SIZE.z * 0.5, GameConfig.BEAM_POS.x + GameConfig.BEAM_SIZE.x * 0.5, GameConfig.BEAM_POS.z + GameConfig.BEAM_SIZE.z * 0.5],
		"safe_y_tolerance": _r(GameConfig.MOON_SAFE_Y_TOLERANCE),
		"graze_margin": _r(GameConfig.MOON_GRAZE_MARGIN),
		"graze_y_tolerance": _r(GameConfig.MOON_GRAZE_Y_TOLERANCE),
		"double_jump_reach_y": 3.25,
	}))
	out.append(_box_entity("hall", "hall_shell_bounds", GameConfig.HALL_CENTER, GameConfig.HALL_SIZE, Vector3.ZERO, Color(0.27, 0.20, 0.19), 0.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD, "祠堂空壳总包围：外尺寸 28×8×3.6；实心盒已拆为四面墙+屋顶+两侧屋檐（hall_shell_* 实体）；南门洞宽 6.4m（x 10.8~17.2）；可进室内，祭坛/长明灯/红纸人/吹灯点/封坛台均在室内或门内", {
		"hollow": true,
		"walkable_interior": true,
		"top_y": _r(GameConfig.HALL_TOP_Y),
		"boss_roof_pos": _v3(GameConfig.BOSS_ROOF_POS),
		"door_center": _v3(Chapter1Props.HALL_DOOR_CENTER),
		"door_width": Chapter1Props.HALL_DOOR_WIDTH,
		"door_gap_x": [Chapter1Props.HALL_DOOR_GAP_MIN_X, Chapter1Props.HALL_DOOR_GAP_MAX_X],
		"inner_center": _v3(Chapter1Props.HALL_INNER_CENTER),
		"inner_size": _v3(Chapter1Props.HALL_INNER_SIZE),
		"wall_thickness": Chapter1Props.HALL_WALL_THICKNESS,
		"shell_entities": ["hall_shell_north", "hall_shell_south_w", "hall_shell_south_e", "hall_shell_west", "hall_shell_east", "hall_shell_roof", "hall_shell_eave_w", "hall_shell_eave_e"],
		"future_model_path": "",
	}))

	var boss_extra: Dictionary = {
		"display_name": GameConfig.BOSS_NAME,
		"dormant": true,
		"state": "DORMANT",
		"hp": GameConfig.BOSS_MAX_HP,
		"max_hp": GameConfig.BOSS_MAX_HP,
		"seal_max": GameConfig.SEAL_MAX,
		"phase": 1,
		"boss_states": ["DORMANT", "MANIFEST", "RULE", "SEAL", "SEALED"],
		"phase_names": ["显形", "定则", "封坛"],
		"faces": _faces_info(),
		"roof_pos": _v3(GameConfig.BOSS_ROOF_POS),
		"arena_pos": _v3(GameConfig.BOSS_ARENA_POS),
		"vulnerable": false,
		"notes": "千面假人：休眠期不可击无伤害；activate 后 0.8s 进入显形五脸循环；显形→定则→封坛按血量阈值（198/99）触发；封坛阶段封禁条=血量比例，归零即 boss_sealed（封坛成功）",
	}
	var boss_base: Dictionary = _capsule_entity("boss", "boss", GameConfig.BOSS_SPAWN_POS, GameConfig.BOSS_RADIUS, GameConfig.BOSS_HEIGHT, 0.0, GameConfig.BOSS_DORMANT_COLOR, 0, "千面假人：休眠期不可击无伤害；activate 后 0.8s 进入显形五脸循环；显形→定则→封坛按血量阈值（int(max_hp*0.66)=198 / int(max_hp*0.33)=99）触发；封坛阶段封禁条=血量比例，归零即 boss_sealed（封坛成功）", boss_extra)
	out.append(boss_base)

	out.append(_capsule_entity("memory_villager", "npc", PrologueConfig.MEMORY_VILLAGER_POS, 0.40, 1.80, PrologueConfig.MEMORY_VILLAGER_RADIUS, Color(0.62, 0.54, 0.40), 0, "序章失忆村民：靠近显示 F 提示，按 F 对话 1~2 句（不记得昨天吃了什么），确认后只记 memory_talked，不推进核心系统；无碰撞/无 body_entered", {
		"prologue_only": true,
		"requires_mainline": false,
	}))
	out.append(_capsule_entity("prologue_dummy", "enemy", PrologueConfig.PROLOGUE_DUMMY_POS, PrologueConfig.DUMMY_RADIUS, PrologueConfig.DUMMY_HEIGHT, PrologueConfig.PROLOGUE_DUMMY_RADIUS, PrologueConfig.DUMMY_COLOR, 0, "序章田埂假人：开局 DORMANT（layer/mask=0，无伤害）；靠近按 F 挑战才激活；慢速近战 + 1.1s 长前摇 + 2.2s 冷却；80 HP，可被普通攻击击杀；死亡清碰撞/判定/指示", {
		"dormant": true,
		"hp": PrologueConfig.DUMMY_MAX_HP,
		"damage": PrologueConfig.DUMMY_DAMAGE,
		"windup": _r(PrologueConfig.DUMMY_WINDUP),
		"cooldown": _r(PrologueConfig.DUMMY_COOLDOWN),
		"attack_range": _r(PrologueConfig.DUMMY_ATTACK_RANGE),
		"activation": "prologue_village 靠近 2.4m 按 F",
		"collision_layer_active": GameConfig.LAYER_WORLD,
	}))
	out.append(_capsule_entity("player", "player", GameConfig.PLAYER_SPAWN_POS, 0.35, 1.6, 0.0, Color(0.28, 0.68, 0.82), GameConfig.LAYER_PLAYER, "玩家：层 LAYER_PLAYER(2)，遮罩 LAYER_WORLD(1)；双跳默认锁定，糟魂酿解锁；落到 y<-3 回 PLAYER_SPAWN_POS；禁 J/K", {"collision_mask": GameConfig.LAYER_WORLD}))

	out.append(_box_entity("ch1_old_tree", "explore_point", Chapter1Config.OLD_TREE_POS, Vector3(3.0, 5.2, 2.8), Vector3.ZERO, Color(0.32, 0.24, 0.16), 2.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD, "村口老槐树：圆柱树干占位高 5m（底半径 0.62/顶半径 0.42），低面树冠；按 F 查看 → 探索点 old_tree（权重 9）；带碰撞并进 CAM_BLOCK 层防 SpringArm 穿树；无 body_entered", {
		"weight": 9, "region": "village_gate", "landmark": true, "landmark_height": 5.0,
		"collision_shape": "cyl", "collision_radius": 0.55, "collision_height": 5.0,
		"trunk_radius_bottom": 0.62, "trunk_radius_top": 0.42, "trunk_height": 5.0,
		"future_model_path": "",
	}))
	out.append(_box_entity("ch1_well", "explore_point", Chapter1Config.WELL_POS, Vector3(2.0, 0.56, 2.0), Vector3.ZERO, Color(0.34, 0.30, 0.26), Chapter1Config.WELL_INTERACT_RADIUS, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD, "村东枯井：井台高 0.56m 可站；探索点 well（权重 10）；<75% 提示木板钉死；≥75% 按 F 淡入淡出下地窖；地窖出口按 F 返回", {
		"unlock_percent": Chapter1Config.WELL_UNLOCK_PERCENT, "region": "well_east",
		"collision_parts": [[0.0, 0.28, -0.84, 2.0, 0.56, 0.32], [0.0, 0.28, 0.84, 2.0, 0.56, 0.32], [-0.84, 0.28, 0.0, 0.32, 0.56, 1.36], [0.84, 0.28, 0.0, 0.32, 0.56, 1.36]],
		"standable": true, "top_y": 0.56, "height_merge_point": "height_well_rim", "future_model_path": "",
	}))
	out.append(_box_entity("ch1_back_path", "explore_point", Chapter1Config.BACK_PATH_POS, Vector3(2.6, 1.7, 1.6), Vector3.ZERO, Color(0.42, 0.38, 0.28), 2.2, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD, "后山小径：门柱带碰撞；按 F 查看 → 探索点 back_path（权重 9）；第2章暂未开放占位；小径口树桩 stump_back_path 当路标", {
		"weight": 9, "region": "back_path", "collision_columns": [[-0.6, 0.85, -0.7, 0.24, 1.7, 0.24], [-0.6, 0.85, 0.7, 0.24, 1.7, 0.24]],
		"future_model_path": "",
	}))
	out.append(_box_entity("ch1_threshing_yard", "arena", Chapter1Config.YARD_POS, Vector3(4.2, 0.05, 4.2), Vector3.ZERO, Color(0.36, 0.34, 0.24), 0.0, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD, "晒谷场：精英稻草大王场地；地面分区占位，四角立柱带碰撞；草垛堆并入高度玩法（0.56/1.12m）", {
		"region": "threshing_yard", "ground_zone": true,
		"collision_columns": [[1.46, 0.55, 1.46, 0.24, 1.1, 0.24], [-1.46, 0.55, 1.46, 0.24, 1.1, 0.24], [-1.46, 0.55, -1.46, 0.24, 1.1, 0.24], [1.46, 0.55, -1.46, 0.24, 1.1, 0.24]],
		"future_model_path": "",
	}))
	out.append(_capsule_entity("ch1_npc_baiwu", "npc", Chapter1Config.NPCS[0]["pos"], 0.32, 1.85, 2.2, Color(0.58, 0.52, 0.40), 0, "白五：商店占位（本切片不开放买卖），按 F 给 1 条酒方线索；三个闲人全谈过才计探索点 three_npcs", {"npc_id": "baiwu", "region": "village_road"}))
	out.append(_capsule_entity("ch1_npc_qingyang", "npc", Chapter1Config.NPCS[1]["pos"], 0.32, 1.85, 2.0, Color(0.44, 0.50, 0.58), 0, "青阳子：按 F 给 1 条规则线索（R1-02 别应名）", {"npc_id": "qingyang", "region": "village_road"}))
	out.append(_capsule_entity("ch1_npc_laozhou", "npc", Chapter1Config.NPCS[2]["pos"], 0.32, 1.85, 2.0, Color(0.60, 0.44, 0.34), 0, "老周：按 F 给 1 条线索（酒糟池底沉东西，需先探完荒村）", {"npc_id": "laozhou", "region": "village_road"}))
	out.append(_capsule_entity("ch1_npc_ashou", "npc", Chapter1Config.ASHOU_POS, 0.24, 1.2, Chapter1Config.ASHOU_RADIUS, Color(0.82, 0.82, 0.86), 0, "阿寿：诡异小孩白盒占位；需 chen_talked；按 F 对话后 ashou_found=true 并计入探索点 ashou（权重 10）；不自动弹框", {"npc_id": "ashou", "region": "well_east"}))
	for spec in Chapter1Config.ENEMY_SPECS:
		var kind: String = str(spec["kind"])
		var prm: Dictionary = Chapter1Config.KIND_PARAMS.get(kind, {})
		out.append(_capsule_entity(str(spec["id"]), "enemy", spec["pos"], float(prm.get("radius", 0.42)), float(prm.get("height", 1.5)), 0.0, prm.get("color", Color(0.6, 0.5, 0.4)), 0, "%s：hp %d / 伤害 %d / 前摇 %.2fs / aggro %.1fm；不自动全图开战；死亡清理不残留" % [str(prm.get("name", kind)), int(prm.get("hp", 0)), int(prm.get("damage", 0)), float(prm.get("windup", 0.0)), float(prm.get("aggro", 0.0))], {
			"kind": kind,
			"hp": int(prm.get("hp", 0)),
			"damage": int(prm.get("damage", 0)),
			"windup": _r(float(prm.get("windup", 0.0))),
			"elite": bool(prm.get("elite", false)),
			"activation": "F_challenge_only" if bool(prm.get("elite", false)) else "aggro_radius",
			"dormant_on_start": true,
		}))
	out.append(_box_entity("ch1_cellar_floor", "cellar", Chapter1Config.CELLAR_ORIGIN + Vector3(0.0, -0.2, 0.0), Chapter1Config.CELLAR_SIZE, Vector3.ZERO, Color(0.14, 0.13, 0.15), 0.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD, "枯井地窖地面（同场景 z≈60 独立白盒区）：顶面 y=0；玩家进入后 bounds 切到地窖"))
	out.append(_capsule_entity("ch1_groom", "boss", Chapter1Config.CELLAR_GROOM_POS, 0.6, 2.2, 0.0, Color(0.30, 0.16, 0.18), 0, "隐藏 Boss 无脸新郎：地窖内靠近才激活；长前摇 1.1s 突进 18 伤害；可跳过（不影响主线）；击败掉「没送出去的红盖头」占位", {
		"hp": int(Chapter1Config.KIND_PARAMS["groom"].get("hp", 0)),
		"damage": int(Chapter1Config.KIND_PARAMS["groom"].get("damage", 0)),
		"skip_allowed": true,
		"reward": "没送出去的红盖头",
	}))
	out.append(_box_entity("ch1_cellar_altar", "interactable", Chapter1Config.CELLAR_ALTAR_POS, Vector3(1.6, 1.2, 0.8), Vector3.ZERO, Color(0.28, 0.18, 0.20), 0.0, 0, 0, "地窖祭台：红烛与红盖头占位（纯装饰，不可交互）"))
	out.append(_box_entity("boss_arena_platform", "boss_arena", GameConfig.BOSS_PLATFORM_POS + Vector3(0.0, GameConfig.BOSS_PLATFORM_SIZE.y * 0.5, 0.0), GameConfig.BOSS_PLATFORM_SIZE, Vector3.ZERO, Color(0.34, 0.26, 0.20), 0.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD, "Boss 内院中央高台 1.12m：可跳上躲 slam 月砸"))
	out.append(_box_entity("boss_arena_eave", "boss_arena", GameConfig.BOSS_EAVE_POS, GameConfig.BOSS_EAVE_SIZE, Vector3.ZERO, Color(0.34, 0.26, 0.20), 0.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD, "Boss 内院北侧屋檐 2.0m：高台单跳可上，月砸免伤"))
	out.append(_box_entity("boss_arena_house_n", "boss_arena", GameConfig.BOSS_ARENA_CENTER + Vector3(0.0, 1.8, 16.0), Vector3(30.0, 3.6, 4.0), Vector3.ZERO, Color(0.24, 0.18, 0.17), 0.0, GameConfig.CAM_BLOCK_LAYER, GameConfig.LAYER_WORLD, "内院北房；三面房子之一，南面留门"))
	out.append(_box_entity("boss_arena_gate", "boss_arena", GameConfig.BOSS_ARENA_CENTER + Vector3(0.0, 1.5, -20.0), Vector3(8.0, 3.0, 0.5), Vector3.ZERO, Color(0.30, 0.22, 0.18), 0.0, GameConfig.LAYER_WORLD, GameConfig.LAYER_WORLD, "内院南门门楣（入口 0,184）"))
	_apply_foundation_legacy_links(out)
	_append_foundation_entities(out)
	return out

static func _apply_foundation_legacy_links(out: Array) -> void:
	var links: Dictionary = {
		"chen": "chen_laoshuang",
		"notice": "notice_board",
		"altar": "offering_table",
		"lamp": "long_lamp",
		"paper": "paper_figure",
		"blow_lamp": "blow_lamp_point",
		"seal_altar": "seal_altar",
		"temple": "land_temple",
		"bell": "day_night_bell",
		"villager": "rule_trial_villager",
		"fake": "rule_trial_fake",
		"go_out": "rule_trial_go_out",
		"call_name": "rule_trial_call_name",
		"offering": "offering",
		"memory_villager": "memory_villager",
		"old_tree": "ch1_old_tree",
		"well": "ch1_well",
		"back_path": "ch1_back_path",
		"yard": "ch1_threshing_yard",
	}
	var by_id: Dictionary = {}
	for e in out:
		by_id[str(e.get("id", ""))] = e
	for prop in Chapter1Props.PROPS:
		var pid: String = str(prop.get("id", ""))
		if not links.has(pid):
			continue
		var eid: String = str(links[pid])
		if not by_id.has(eid):
			continue
		var ent: Dictionary = by_id[eid]
		ent["table_id"] = pid
		ent["prop_name"] = str(prop.get("name", ""))
		ent["future_model_path"] = str(prop.get("future_model_path", ""))
		ent["material_slot"] = str(prop.get("material_slot", ""))
		ent["verify_kind"] = str(prop.get("verify_kind", ""))
		ent["light_mode"] = str(prop.get("light_mode", ""))
		ent["cam_block"] = bool(prop.get("cam_block", false))
		ent["standable"] = bool(prop.get("standable", false))
		var layer: int = int(prop.get("collision_layer", GameConfig.LAYER_WORLD))
		if eid != "ch1_threshing_yard":
			ent["collision_layer"] = layer
			ent["collision_mask"] = GameConfig.LAYER_WORLD
		if prop.has("collision_size"):
			ent["collision_size"] = _v3(prop["collision_size"])
		if prop.has("collision_parts"):
			var parts_out: Array = []
			for cp in prop["collision_parts"]:
				parts_out.append({
					"shape": str(cp.get("shape", "box")),
					"size": _v3(cp.get("size", Vector3.ZERO)),
					"radius": _r(float(cp.get("radius", 0.0))),
					"height": _r(float(cp.get("height", 0.0))),
					"local_pos": _v3(cp.get("pos", Vector3.ZERO)),
				})
			ent["collision_parts"] = parts_out
		elif prop.has("collision_radius"):
			ent["collision_radius"] = _r(float(prop["collision_radius"]))
			ent["collision_height"] = _r(float(prop.get("collision_height", 0.0)))
		if prop.has("top_y"):
			ent["top_y"] = _r(float(prop["top_y"]))

static func _append_foundation_entities(out: Array) -> void:
	var layer_world: int = GameConfig.LAYER_WORLD
	var layer_cam: int = GameConfig.CAM_BLOCK_LAYER
	for entry in Chapter1Props.HALL_SHELL:
		out.append(_box_entity(str(entry["id"]), "hall_shell", entry["pos"], entry["size"], Vector3.ZERO, entry["color"], 0.0, int(entry["collision_layer"]), layer_world, "祠堂空壳构件：%s；CAM_BLOCK 层挡镜头防穿墙/穿屋顶" % str(entry["name"]), {
			"hollow_shell": true,
			"cam_block": true,
			"standable": true,
			"top_y": _r(float(entry["top_y"])),
			"future_model_path": "",
		}))
	for beam_cfg in Chapter1Props.HALL_BEAMS:
		out.append(_box_entity(str(beam_cfg["id"]), "hall_beam", beam_cfg["pos"], beam_cfg["size"], Vector3.ZERO, beam_cfg["color"], 0.0, 0, 0, "祠堂室内装饰梁（纯视觉，无碰撞）；不参与 Boss 月亮落点判定", {
			"visual_only": true, "future_model_path": "",
		}))
	for seg in Chapter1Props.pool_rim_segments():
		out.append(_box_entity("pool_rim_segment_%d" % int(seg["index"]), "pool_rim", seg["pos"], seg["size"], Vector3(0.0, float(seg["rot_y_deg"]), 0.0), seg["color"], 0.0, layer_world, layer_world, "酒糟池八边形石沿段 %d：顶面 y=0.56 可站，带 Box 碰撞；池水下沉 y=-0.35" % int(seg["index"]), {
			"pool_center": _v3(GameConfig.POOL_POS),
			"rim_top_y": Chapter1Props.POOL_RIM_HEIGHT,
			"standable": true,
			"cam_block": false,
			"collision_shape": "box",
			"future_model_path": "",
		}))
	out.append(_box_entity("pool_surface", "pool_surface", GameConfig.POOL_POS + Vector3(0.0, Chapter1Props.POOL_SURFACE_Y - 0.02, 0.0), Vector3(2.84, 0.04, 2.84), Vector3.ZERO, Color(0.17, 0.26, 0.28), 0.0, 0, 0, "酒糟池下沉池面：顶面 y=-0.35（低于地面 0.35m），独立材质槽 pool_surface，琥珀 emission 参与低强度 glow 与脉动；暂不做正式反光/涟漪", {
		"surface_y": Chapter1Props.POOL_SURFACE_Y,
		"material_slot": Chapter1Props.POOL_SURFACE_MATERIAL_SLOT,
		"shape_note": "半径 1.42 圆盘",
		"emission_color": [0.95, 0.55, 0.18],
		"emission_energy": 0.30,
		"pulse": true,
		"future_model_path": "",
	}))
	out.append(_box_entity("pool_basin_wall", "pool_basin", GameConfig.POOL_POS + Vector3(0.0, -0.16, 0.0), Vector3(2.9, 0.38, 2.9), Vector3.ZERO, Color(0.11, 0.10, 0.10), 0.0, 0, 0, "酒糟池下沉池壁视觉（圆台壳，无碰撞）", {"visual_only": true, "future_model_path": ""}))
	for prop in Chapter1Props.PROPS:
		var eid: String = str(prop.get("export_id", ""))
		if eid == "":
			continue
		var kind: String = str(prop.get("verify_kind", ""))
		var pos: Vector3 = prop["pos"]
		var col: Color = prop.get("color", Color(0.5, 0.5, 0.5))
		if kind == "stump":
			var rad: float = float(prop["model_diameter"]) * 0.5
			out.append(_box_entity(eid, "verify_stump", pos, Vector3(float(prop["model_diameter"]), float(prop["height"]), float(prop["model_diameter"])), Vector3.ZERO, col, 0.0, layer_world, layer_world, "树桩验证件：高 %.2fm / 直径 %.2fm / CylinderMesh 10 边纯色占位；CylinderShape3D 碰撞半径=模型半径×0.85=%.4f，顶面可站立；不挂玩法逻辑" % [float(prop["height"]), float(prop["model_diameter"]), float(prop["collision_radius"])], {
				"table_id": str(prop["id"]),
				"verify_kind": "stump",
				"model_radius": _r(rad),
				"model_diameter": _r(float(prop["model_diameter"])),
				"height": _r(float(prop["height"])),
				"top_y": _r(float(prop["height"])),
				"collision_shape": "cyl",
				"collision_radius": _r(float(prop["collision_radius"])),
				"collision_radius_factor": Chapter1Props.STUMP_COLLISION_RADIUS_FACTOR,
				"collision_height": _r(float(prop["collision_height"])),
				"collision_layer": layer_world,
				"collision_mask": layer_world,
				"standable": true,
				"cam_block": false,
				"material_slot": str(prop["material_slot"]),
				"mesh_radial_segments": Chapter1Props.STUMP_MESH_RADIAL_SEGMENTS,
				"future_model_path": str(prop.get("future_model_path", "")),
			}))
		elif kind == "lantern":
			out.append(_box_entity(eid, "verify_lantern", pos, Vector3(0.36, 2.2, 0.36), Vector3.ZERO, col, 0.0, layer_world, layer_world, "灯笼验证件：%s；%s" % [str(prop["name"]), "真光（绑定 OmniLight %s）" % str(prop.get("light_id", "")) if str(prop.get("light_mode", "")) == "real" else "假光（仅 emission + glow）"], {
				"table_id": str(prop["id"]),
				"verify_kind": "lantern",
				"light_mode": str(prop.get("light_mode", "")),
				"light_id": str(prop.get("light_id", "")),
				"collision_shape": "box",
				"collision_size": _v3(prop.get("collision_size", Vector3(0.18, 2.3, 0.18))),
				"collision_layer": layer_world,
				"collision_mask": layer_world,
				"cam_block": false,
				"material_slot": str(prop["material_slot"]),
				"future_model_path": str(prop.get("future_model_path", "")),
			}))
		elif kind == "scarecrow":
			out.append(_box_entity(eid, "verify_scarecrow", pos, Vector3(1.2, 1.8, 0.6), Vector3.ZERO, col, 0.0, layer_world, layer_world, "稻草人验证件：%s；立柱 Box 碰撞（0.30×1.84×0.30），不可穿模" % str(prop["name"]), {
				"table_id": str(prop["id"]),
				"verify_kind": "scarecrow",
				"collision_shape": "box",
				"collision_size": _v3(prop.get("collision_size", Vector3(0.30, 1.84, 0.30))),
				"collision_layer": layer_world,
				"collision_mask": layer_world,
				"cam_block": false,
				"material_slot": str(prop["material_slot"]),
				"future_model_path": str(prop.get("future_model_path", "")),
			}))
		elif eid.begins_with("haystack_"):
			out.append(_box_entity(eid, "height_merge", pos, Vector3(1.72, float(prop.get("top_y", 0.56)), 1.72), Vector3.ZERO, col, 0.0, layer_world, layer_world, "晒谷场草垛高度并入点：%s；顶面 y=%.2f 可站；替代已退役的东北角高度测试台" % [str(prop["name"]), float(prop.get("top_y", 0.56))], {
				"table_id": str(prop["id"]),
				"height_merge": true,
				"top_y": _r(float(prop.get("top_y", 0.56))),
				"collision_shape": "cyl" if eid == "haystack_yard_low" else "multi_cyl",
				"collision_radius": 0.80 if eid == "haystack_yard_low" else 0.82,
				"collision_height": _r(float(prop.get("top_y", 0.56))),
				"standable": true,
				"collision_layer": layer_world,
				"collision_mask": layer_world,
				"cam_block": false,
				"material_slot": str(prop["material_slot"]),
				"future_model_path": str(prop.get("future_model_path", "")),
			}))
	for b in Chapter1Props.BOUNDARY_DISGUISE:
		var side: String = str(b["side"])
		var n: int = int(b["segments"])
		var seg_len: float = float(b["length"]) / float(n)
		var heights: Array = b["heights"]
		var fixed: float = float(b["fixed"])
		var axis_z: bool = str(b["axis"]) == "z"
		var thick: float = float(b["collision_thickness"]) * 0.7
		for i in range(n):
			var h: float = float(heights[i % heights.size()])
			var along: float = -float(b["length"]) * 0.5 + seg_len * (float(i) + 0.5)
			var pos: Vector3 = Vector3(fixed, h * 0.5, along) if axis_z else Vector3(along, h * 0.5, fixed)
			var size: Vector3 = Vector3(thick, h, seg_len * 0.98) if axis_z else Vector3(seg_len * 0.98, h, thick)
			out.append(_box_entity("boundary_%s_seg_%02d" % [side, i], "boundary_disguise", pos, size, Vector3.ZERO, b["color"], 0.0, 0, 0, "边界伪装视觉段：%s（%s），高 %.2fm；碰撞由 %s 连续 3.0m 高碰撞墙负责防掉出" % [str(b["name"]), str(b["style"]), h, "wall_" + side], {
				"boundary_side": side,
				"boundary_style": str(b["style"]),
				"segment_height": _r(h),
				"alpha": _r(float(b["alpha"])),
				"visual_only": true,
				"collision_handled_by": "wall_" + side,
				"future_model_path": "",
			}))
	for road in Chapter1Props.ROADS:
		var pts: Array = road["points"]
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var delta: Vector2 = b - a
			var dist: float = delta.length()
			if dist < 0.01:
				continue
			var yaw: float = rad_to_deg(atan2(delta.x, delta.y))
			out.append(_box_entity("%s_seg_%02d" % [str(road["id"]), i], "road", Vector3((a.x + b.x) * 0.5, 0.0125, (a.y + b.y) * 0.5), Vector3(float(road["width"]), 0.025, dist + 0.35), Vector3(0.0, yaw, 0.0), road["color"], 0.0, 0, 0, "贴地土路占位段：%s；宽 %.1fm，无碰撞纯视觉；替代纯 Label3D 指路" % [str(road["name"]), float(road["width"])], {
				"road_id": str(road["id"]),
				"segment_index": i,
				"width": _r(float(road["width"])),
				"length": _r(dist + 0.35),
				"visual_only": true,
				"future_model_path": "",
			}))

static func _build_flow() -> Dictionary:
	return {
		"prologue": _flow_prologue(),
		"chapter1": _flow_chapter1(),
		"pause": _flow_pause(),
		"gates": _flow_gates(),
		"duty": _flow_duty(),
		"pressure_verse": _flow_pressure_verse(),
		"boss": _flow_boss(),
		"rules": _flow_rules(),
		"retribution": _flow_retribution(),
		"temple": _flow_temple(),
		"rulebook": _flow_rulebook(),
		"day_night": _flow_day_night(),
		"combat": _flow_combat(),
		"combat7": _flow_combat7(),
		"v8": _flow_v8(),
		"restart": _flow_restart(),
		"ui_texts": _flow_ui_texts(),
		"hooks": _flow_rule_hooks(),
	}

static func _flow_prologue() -> Dictionary:
	var pages: Array = []
	for i in range(PrologueConfig.OPENING_PAGES.size()):
		var p: Dictionary = PrologueConfig.OPENING_PAGES[i]
		var lines: Array = p.get("lines", [])
		pages.append({
			"page": i + 1,
			"title": str(p.get("title", "")),
			"lines": lines.duplicate(),
		})
	var bind_lines: Array = []
	for i in range(PrologueConfig.BIND_LINES.size()):
		bind_lines.append({
			"index": i + 1,
			"speaker": PrologueConfig.BIND_SPEAKER,
			"text": str(PrologueConfig.BIND_LINES[i]),
		})
	var origins: Array = []
	for o in PrologueConfig.ORIGINS:
		origins.append({
			"id": str(o["id"]),
			"name": str(o["name"]),
			"desc": str(o["desc"]),
			"selectable": bool(o.get("selectable", true)),
		})
	var schools: Array = []
	for s in PrologueConfig.SCHOOLS:
		schools.append({
			"id": str(s["id"]),
			"name": str(s["name"]),
			"desc": str(s["desc"]),
			"color": _color(s["color"]),
			"mods": s.get("mods", {}).duplicate(true),
		})
	var talents: Array = []
	for t in PrologueConfig.TALENTS:
		talents.append({
			"id": str(t["id"]),
			"name": str(t["name"]),
			"desc": str(t["desc"]),
			"effect": str(t["effect"]),
			"value": _r(float(t["value"])),
		})
	var attrs: Array = []
	for a in PrologueConfig.ATTRIBUTES:
		var item: Dictionary = {
			"id": str(a["id"]),
			"name": str(a["name"]),
			"per": str(a["per"]),
		}
		for k in a.keys():
			if str(k) not in ["id", "name", "per"]:
				item[str(k)] = _r(float(a[k]))
		attrs.append(item)
	var appearances: Array = []
	for a in PrologueConfig.APPEARANCE:
		appearances.append({
			"id": str(a["id"]),
			"name": str(a["name"]),
			"color": _color(a["color"]),
			"body_scale": _r(float(a["body_scale"])),
			"collision_changed": false,
		})
	return {
		"phase_enum": "PrologueController.Phase",
		"startup": {
			"fresh_on_launch": PrologueConfig.STARTUP_FRESH_ON_LAUNCH,
			"save_policy": PrologueConfig.STARTUP_SAVE_POLICY,
			"clear_stale_save": true,
			"resume_from_save": false,
			"initial_hp": GameConfig.PLAYER_MAX_HP,
			"pre_confirm_player_name": "",
			"run_version": PrologueConfig.RUN_VERSION,
			"main_scene": PrologueConfig.MAIN_SCENE_PATH,
		},
		"phases": [
			{"index": 0, "name": "PROLOGUE_INTRO", "goal": PrologueConfig.GOAL_WAKE, "locked": true},
			{"index": 1, "name": "PROLOGUE_WAKE", "goal": PrologueConfig.WAKE_GOAL, "locked": false},
			{"index": 2, "name": "TRANSITION_TO_VILLAGE", "goal": "序章：走向村口…", "locked": true},
			{"index": 3, "name": "VILLAGE_PROLOGUE", "goal": PrologueConfig.GOAL_STEP_A, "locked": false},
			{"index": 4, "name": "BOUND", "goal": PrologueConfig.GOAL_BIND, "locked": false},
			{"index": 5, "name": "SELECTING", "goal": PrologueConfig.GOAL_SELECT, "locked": true},
			{"index": 6, "name": "MAINLINE", "goal": PrologueConfig.GOAL_MAINLINE, "locked": false},
		],
		"wake": {
			"center": _v3(PrologueConfig.WAKE_CENTER),
			"spawn": _v3(PrologueConfig.WAKE_SPAWN_POS),
			"spawn_pos": _v3(PrologueConfig.WAKE_SPAWN_POS),
			"spawn_yaw_deg": _r(PrologueConfig.WAKE_SPAWN_YAW_DEG),
			"spawn_forward": [-sin(deg_to_rad(PrologueConfig.WAKE_SPAWN_YAW_DEG)), 0.0, -cos(deg_to_rad(PrologueConfig.WAKE_SPAWN_YAW_DEG))],
			"well": _v3(PrologueConfig.WAKE_WELL_POS),
			"well_center": _v3(PrologueConfig.WAKE_WELL_POS + Vector3(0.0, GameConfig.WAKE_WELL_COLLISION_HEIGHT * 0.5, 0.0)),
			"well_visual_center": _v3(PrologueConfig.WAKE_WELL_POS + Vector3(0.0, GameConfig.WAKE_WELL_VISUAL_HEIGHT * 0.5, 0.0)),
			"well_visual_radius_top": _r(GameConfig.WAKE_WELL_VISUAL_RADIUS_TOP),
			"well_visual_radius_bottom": _r(GameConfig.WAKE_WELL_VISUAL_RADIUS_BOTTOM),
			"well_visual_height": _r(GameConfig.WAKE_WELL_VISUAL_HEIGHT),
			"well_collision_center": _v3(PrologueConfig.WAKE_WELL_POS + Vector3(0.0, GameConfig.WAKE_WELL_COLLISION_HEIGHT * 0.5, 0.0)),
			"well_collision_radius": _r(GameConfig.WAKE_WELL_COLLISION_RADIUS),
			"well_collision_height": _r(GameConfig.WAKE_WELL_COLLISION_HEIGHT),
			"well_collision_shape": "CylinderShape3D",
			"well_collision_layer": GameConfig.LAYER_WORLD,
			"well_body_name": "WakeArea/WakeWellCollision",
			"well_label_pos": _v3(PrologueConfig.WAKE_WELL_POS + Vector3(0.0, PrologueConfig.WAKE_WELL_LABEL_HEIGHT, 0.0) + PrologueConfig.WAKE_WELL_LABEL_OFFSET),
			"well_label_anchor": _v3(PrologueConfig.WAKE_WELL_POS + Vector3(0.0, PrologueConfig.WAKE_WELL_LABEL_HEIGHT, 0.0)),
			"well_label_offset": _v3(PrologueConfig.WAKE_WELL_LABEL_OFFSET),
			"spawn_well_center_distance": _r(PrologueConfig.WAKE_SPAWN_POS.distance_to(PrologueConfig.WAKE_WELL_POS)),
			"spawn_well_edge_clearance": _r(PrologueConfig.WAKE_SPAWN_POS.distance_to(PrologueConfig.WAKE_WELL_POS) - GameConfig.WAKE_WELL_COLLISION_RADIUS),
			"spawn_well_capsule_clearance": _r(PrologueConfig.WAKE_SPAWN_POS.distance_to(PrologueConfig.WAKE_WELL_POS) - GameConfig.WAKE_WELL_COLLISION_RADIUS - GameConfig.WAKE_PLAYER_CAPSULE_RADIUS),
			"spawn_well_clearance_min": _r(GameConfig.WAKE_SPAWN_WELL_CLEARANCE_MIN),
			"spawn_well_clearance_max": _r(GameConfig.WAKE_SPAWN_WELL_CLEARANCE_MAX),
			"path_avoid_point": _v3(GameConfig.WAKE_PATH_AVOID_POINT),
			"path_stones_avoid_well": true,
			"exit_light": _v3(PrologueConfig.WAKE_EXIT_POS),
			"spawn_exit_distance": _r(PrologueConfig.WAKE_SPAWN_EXIT_DISTANCE),
			"exit_radius": _r(PrologueConfig.WAKE_EXIT_RADIUS),
			"exit_auto_radius": _r(PrologueConfig.WAKE_EXIT_AUTO_RADIUS),
			"trigger_radius": _r(PrologueConfig.WAKE_TRIGGER_RADIUS),
			"wakeup_buffer": _r(PrologueConfig.WAKE_WAKEUP_BUFFER),
			"auto_transition": PrologueConfig.WAKE_AUTO_TRANSITION,
			"f_interact": PrologueConfig.WAKE_F_INTERACT,
			"bounds_half": [_r(PrologueConfig.WAKE_BOUNDS_HALF.x), _r(PrologueConfig.WAKE_BOUNDS_HALF.y)],
			"line": PrologueConfig.WAKE_LINE,
			"goal": PrologueConfig.WAKE_GOAL,
			"hint": PrologueConfig.WAKE_AUTO_HINT,
			"well_label": PrologueConfig.WAKE_WELL_LABEL,
			"exit_label": PrologueConfig.WAKE_EXIT_LABEL,
			"separate_from_village": true,
			"moon_in_well": true,
			"no_body_entered": true,
			"collision_note": "StaticBody3D + CylinderShape3D 实心井体（含顶面），玩家不可穿井/掉井/站上井面；无 body_entered 信号",
		},
		"transition": {
			"from": "PROLOGUE_WAKE",
			"to": "VILLAGE_PROLOGUE",
			"fade_out": _r(PrologueConfig.FADE_OUT_TIME),
			"hold": _r(PrologueConfig.FADE_HOLD_TIME),
			"fade_in": _r(PrologueConfig.FADE_IN_TIME),
			"total": _r(PrologueConfig.FADE_OUT_TIME + PrologueConfig.FADE_HOLD_TIME + PrologueConfig.FADE_IN_TIME),
			"black_screen": true,
			"teleport_at": "hold_start（黑屏期间瞬移，不突兀）",
			"auto_on_enter_exit_radius": PrologueConfig.WAKE_AUTO_TRANSITION,
			"manual_f_interact": PrologueConfig.WAKE_F_INTERACT,
			"f_prompt": "",
			"locks": ["move", "attack", "dodge", "interact", "pressure_verse", "camera_rotation"],
			"single_trigger_guard": true,
		},
		"village_steps": {
			"count": 3,
			"steps": [
				{"step": 0, "id": "memory_villager", "mark": "①", "goal": PrologueConfig.GOAL_STEP_A, "done_flag": "memory_talked", "optional": true},
				{"step": 1, "id": "prologue_dummy", "mark": "②", "goal": PrologueConfig.GOAL_STEP_B, "done_flag": "dummy_defeated", "optional": true},
				{"step": 2, "id": "wine_pool", "mark": "③", "goal": PrologueConfig.GOAL_STEP_C, "done_flag": "pool_bound", "optional": false},
			],
			"pool_gate": "无门禁：跳过村民与田埂假人也可直接到酒糟池按 F 绑定（§2.3 不打怪也能逛完核心区域）",
			"no_auto_dialogue": true,
			"no_auto_combat": true,
		},
		"entity_markers": {
			"ids": PrologueConfig.ENTITY_MARKERS.duplicate(true),
			"highlight": "当前步骤目标金色高亮；其他带标记实体弱化灰；无标记实体正常色",
			"highlight_color": _color(PrologueConfig.MARK_HIGHLIGHT_COLOR),
			"dim_color": _color(PrologueConfig.MARK_DIM_COLOR),
			"normal_color": _color(PrologueConfig.MARK_NORMAL_COLOR),
			"labels": true,
			"hy_interface": "PrologueController.get_entity_markers() / get_hooks().entity_markers",
		},
		"opening": {
			"pages": pages,
			"page_count": pages.size(),
			"auto_unlock_seconds": _r(PrologueConfig.OPENING_AUTO_UNLOCK_TIME),
			"skip_key": "Esc",
			"next_keys": ["F", "Space", "Enter"],
			"back_key": "B",
			"no_external_art": true,
			"operable_within_seconds": _r(PrologueConfig.OPENING_AUTO_UNLOCK_TIME),
		},
		"explore": {
			"memory_villager": {
				"pos": _v3(PrologueConfig.MEMORY_VILLAGER_POS),
				"radius": _r(PrologueConfig.MEMORY_VILLAGER_RADIUS),
				"prompt": PrologueConfig.MEMORY_VILLAGER_PROMPT,
				"text": PrologueConfig.MEMORY_VILLAGER_TEXT,
				"advances_core_system": false,
			},
			"prologue_dummy": {
				"pos": _v3(PrologueConfig.PROLOGUE_DUMMY_POS),
				"radius": _r(PrologueConfig.PROLOGUE_DUMMY_RADIUS),
				"prompt": PrologueConfig.PROLOGUE_DUMMY_PROMPT,
				"max_hp": PrologueConfig.DUMMY_MAX_HP,
				"damage": PrologueConfig.DUMMY_DAMAGE,
				"move_speed": _r(PrologueConfig.DUMMY_MOVE_SPEED),
				"attack_range": _r(PrologueConfig.DUMMY_ATTACK_RANGE),
				"windup": _r(PrologueConfig.DUMMY_WINDUP),
				"recovery": _r(PrologueConfig.DUMMY_RECOVERY),
				"cooldown": _r(PrologueConfig.DUMMY_COOLDOWN),
				"dormant_until_f": true,
			},
		},
		"binding": {
			"pos": _v3(GameConfig.POOL_POS),
			"radius": _r(PrologueConfig.BIND_RADIUS),
			"prompt": PrologueConfig.BIND_PROMPT,
			"speaker": PrologueConfig.BIND_SPEAKER,
			"lines": bind_lines,
			"line_count": bind_lines.size(),
			"panel_demo": {
				"key": "Tab",
				"tabs": PrologueConfig.PANEL_TABS.duplicate(),
				"blocks_selection_until_opened": true,
			},
			"does_not_complete_chapter1_broth": true,
			"gates": {
				"auto_trigger": false,
				"f_only": true,
				"once_only": true,
			},
		},
		"selection": {
			"steps": PrologueConfig.SELECT_STEPS.duplicate(),
			"step_count": PrologueConfig.SELECT_STEP_COUNT,
			"mouse_only": PrologueConfig.SELECT_MOUSE_ONLY,
			"keyboard_navigation": false,
			"line_edit_allowed": false,
			"step_flow": [
				{"step": 1, "name": "名号出身", "fields": ["gender", "name", "origin"]},
				{"step": 2, "name": "流派衣衫", "fields": ["school", "appearance"]},
				{"step": 3, "name": "天赋", "fields": ["talents_10_choose_3"]},
				{"step": 4, "name": "属性", "fields": ["points_10_of_7"]},
				{"step": 5, "name": "确认", "fields": ["summary", "confirm", "prev", "reset", "cancel"]},
			],
			"input_lock": {
				"movement": true,
				"attack": true,
				"dodge": true,
				"pressure_verse": true,
				"camera_qe": true,
				"camera_mouse_motion": true,
				"camera_zoom": true,
				"mouse_mode": "MOUSE_MODE_VISIBLE",
				"restore_on_close": "MOUSE_MODE_CAPTURED + 相机输入解锁",
			},
			"esc": {
				"step1": "弹出取消/继续确认",
				"step2_5": "返回上一步（内容保留）",
				"popup_esc": "关闭弹窗继续选角",
				"cancel": "回到酒糟池边 BOUND，可重新按 F 进入；内容保留、不推进第1章",
			},
			"genders": PrologueConfig.GENDERS.duplicate(),
			"names": {
				"presets": PrologueConfig.NAME_PRESETS.duplicate(),
				"gender_split": PrologueConfig.NAME_GENDER_SPLIT,
				"male_presets": PrologueConfig.MALE_NAME_PRESETS.duplicate(),
				"female_presets": PrologueConfig.FEMALE_NAME_PRESETS.duplicate(),
				"shared_list": false,
				"list_source": PrologueConfig.NAME_LIST_SOURCE,
				"source_file": PrologueConfig.NAME_SOURCE_FILE,
				"source_lines": PrologueConfig.NAME_SOURCE_LINES,
				"appendix_raw": PrologueConfig.NAME_APPENDIX_RAW,
				"rule_status": PrologueConfig.NAME_RULE_STATUS,
				"custom_enabled": PrologueConfig.NAME_CUSTOM_ENABLED,
				"random_enabled": PrologueConfig.NAME_RANDOM_ENABLED,
				"random_pool": [],
				"source": "作者最新名单：男 晏清/朗润/昭晖/景行/温叙，女 栖梧/归朴/安澜/灵均/望舒；不支持自命名",
			},
			"origins": origins,
			"schools": schools,
			"talents": talents,
			"talent_pick_count": PrologueConfig.TALENT_PICK_COUNT,
			"attributes": attrs,
			"point_total": PrologueConfig.POINT_TOTAL,
			"appearances": appearances,
			"rules": {
				"reselect_before_confirm": true,
				"reselect_keeps_flow": true,
				"confirm_requires_full_points": true,
				"confirm_requires_three_talents": true,
				"locked_origins": ["醒者的后手（二周目开放）", "客座职业（第2章后解锁）"],
			},
		},
		"stuck_hint": {
			"seconds": _r(PrologueConfig.STUCK_HINT_SECONDS),
			"radius": _r(PrologueConfig.STUCK_HINT_RADIUS),
			"once_per_phase": true,
			"hints": PrologueConfig.STUCK_HINTS.duplicate(true),
		},
		"save": {
			"path": PrologueConfig.SAVE_PATH,
			"version": PrologueConfig.SAVE_VERSION,
			"fields": ["magic", "version", "prologue_done", "mainline_started", "selection", "applied", "progress", "saved_at_unix"],
			"multi_slot": false,
			"cloud": false,
			"write_rule": "仅玩家走完酒糟池绑定并在 5 步选角确认后才写入",
			"startup_rule": "启动时清除/忽略旧档，强制从序章开场翻页 → 井边醒来 → 自动进村 → 绑定 → 选角",
			"resume_rule": "禁止启动自动续接；R 重玩删档并彻底回序章重走选角",
		},
		"gates": {
			"auto_trigger": false,
			"no_body_entered": true,
			"no_auto_teaching": true,
			"opening_locks_controls": true,
			"selection_locks_controls": true,
			"selection_locks_camera": true,
			"chapter1_untouched_until_selection_confirmed": true,
		},
		"hooks": {
			"controller": "PrologueController.get_hooks()",
			"selection": "CharacterSelectController.get_hooks()",
			"dummy": "PrologueDummy.get_hooks()",
			"fields": PrologueConfig.HY_FIELDS.duplicate(),
		},
	}

static func _regions_export() -> Array:
	var out: Array = []
	for r in Chapter1Config.REGIONS:
		out.append({
			"id": str(r["id"]),
			"name": str(r["name"]),
			"pos": _v3(r["pos"]),
			"radius": _r(float(r["radius"])),
		})
	return out

static func _point_region(id: String) -> String:
	match id:
		"old_tree":
			return "village_gate"
		"chen", "notice", "memory_villager", "three_npcs":
			return "village_road"
		"pool":
			return "wine_pool"
		"shrine_altar", "straw_king":
			return "shrine_arena" if id == "shrine_altar" else "threshing_yard"
		"well", "ashou":
			return "well_east"
		"back_path":
			return "back_path"
	return ""

static func _flow_chapter1() -> Dictionary:
	var pts: Array = []
	for p in Chapter1Config.EXPLORATION_POINTS:
		pts.append({
			"id": str(p["id"]),
			"name": str(p["name"]),
			"kind": str(p["kind"]),
			"weight": int(p["weight"]),
			"pos": _v3(p["pos"]),
			"interact_radius": _r(float(p["radius"])),
			"interact": str(p["interact"]),
			"prompt": str(p["prompt"]),
			"hint": str(p["hint"]),
			"region": _point_region(str(p["id"])),
		})
	var npcs: Array = []
	for n in Chapter1Config.NPCS:
		npcs.append({
			"id": str(n["id"]),
			"name": str(n["name"]),
			"pos": _v3(n["pos"]),
			"interact_radius": _r(float(n["radius"])),
			"interact": str(n["interact"]),
			"prompt": str(n["prompt"]),
			"text": str(n["text"]),
			"scope_note": "白盒占位：只给 1 条线索/规则或商店占位提示，不做完整商店/经济",
		})
	var enemies: Array = []
	for spec in Chapter1Config.ENEMY_SPECS:
		var kind: String = str(spec["kind"])
		var prm: Dictionary = Chapter1Config.KIND_PARAMS.get(kind, {})
		enemies.append({
			"id": str(spec["id"]),
			"kind": kind,
			"name": str(prm.get("name", kind)),
			"pos": _v3(spec["pos"]),
			"hp": int(prm.get("hp", 0)),
			"damage": int(prm.get("damage", 0)),
			"move_speed": _r(float(prm.get("speed", 0.0))),
			"attack_range": _r(float(prm.get("range", 0.0))),
			"windup": _r(float(prm.get("windup", 0.0))),
			"fake_windup": _r(float(prm.get("fake_windup", 0.0))),
			"recover": _r(float(prm.get("recover", 0.0))),
			"cooldown": _r(float(prm.get("cooldown", 0.0))),
			"aggro_radius": _r(float(prm.get("aggro", 0.0))),
			"elite": bool(prm.get("elite", false)),
			"activation": "F_challenge_only（稻草大王需靠近按 F；其余在 aggro 半径内且战斗开启才激活；无 body_entered 自动开战）" if bool(prm.get("elite", false)) else "aggro_radius（战斗开启时靠近才激活；不自动全图开战）",
			"cleanup": "死亡置 dead/active=false、隐藏血条与前摇指示；不残留受击/抓取判定",
		})
	var groom_prm: Dictionary = Chapter1Config.KIND_PARAMS.get("groom", {})
	var cellar_boss: Dictionary = {
		"id": "ch1_groom",
		"kind": "groom",
		"name": str(groom_prm.get("name", "无脸新郎")),
		"pos": _v3(Chapter1Config.CELLAR_GROOM_POS),
		"hp": int(groom_prm.get("hp", 0)),
		"damage": int(groom_prm.get("damage", 0)),
		"windup": _r(float(groom_prm.get("windup", 0.0))),
		"dash_range": _r(float(groom_prm.get("dash_range", 0.0))),
		"skip_allowed": true,
		"reward": "没送出去的红盖头（饰品占位）",
		"scope_note": "单阶段强化假人系：长前摇突进；不做多阶段机制",
	}
	var params: Array = []
	for k in Chapter1Config.KIND_PARAMS.keys():
		var d: Dictionary = Chapter1Config.KIND_PARAMS[k]
		params.append({
			"kind": str(k),
			"name": str(d.get("name", k)),
			"hp": int(d.get("hp", 0)),
			"damage": int(d.get("damage", 0)),
			"move_speed": _r(float(d.get("speed", 0.0))),
			"attack_range": _r(float(d.get("range", 0.0))),
			"windup": _r(float(d.get("windup", 0.0))),
			"fake_windup": _r(float(d.get("fake_windup", 0.0))),
			"recover": _r(float(d.get("recover", 0.0))),
			"cooldown": _r(float(d.get("cooldown", 0.0))),
			"aggro_radius": _r(float(d.get("aggro", 0.0))),
			"elite": bool(d.get("elite", false)),
		})
	return {
		"scope": "第1章 荒村假人最小垂直切片 + 白盒地基补丁（VSlice-3D-8）：主场地 64×44、坐标回收、物件碰撞与数据化、树桩 5 处与五件验证件、酒糟池下沉石沿、祠堂空壳可入室、土路/边界伪装/地标、深度雾/glow/昼夜/真光预算；保留序章/井边/绑定/分步选角/探索度/找阿寿/白盒NPC/四类小怪+精英/枯井地窖/糟魂酿/结束卡与重置、醉意/酒/格挡值/体力/高度并入/QE技能；不含第2章、8区全量、40小怪、商店经济炼器、客座职业、四结局",
		"map": {
			"ground_size_x": _r(GameConfig.GROUND_SIZE_X),
			"ground_size_z": _r(GameConfig.GROUND_SIZE_Z),
			"boundary_x": _r(GameConfig.BOUNDARY_X),
			"boundary_z": _r(GameConfig.BOUNDARY_Z),
			"regions": _regions_export(),
			"layout_note": "主场地缩为 64×44m（边界 ±30.4/±20.4）；村口/村道（南）· 晒谷场（中）· 酒糟池（西）· 祠堂空壳 Boss 场（东北，可进室内）· 枯井（东南）· 后山小径（西北）· 地窖（z≈60 独立区）；关键点按比例回收重排不堆叠，井边 WAKE_* 独立坐标保持不动",
			"whitebox_foundation": _json_safe(Chapter1Props.foundation_config()),
		},
		"moon_fall": {
			"pos": _v3(GameConfig.MOON_FALL_POS),
			"radius": _r(GameConfig.MOON_FALL_RADIUS),
			"rise_base_y": _r(GameConfig.MOON_RISE_BASE_Y),
			"rise_height_y": _r(GameConfig.MOON_RISE_HEIGHT_Y),
			"windup": _r(GameConfig.MOON_WINDUP),
			"hall_roof_top_y": _r(GameConfig.HALL_TOP_Y),
			"beam_top_y": _r(GameConfig.BEAM_TOP_Y),
			"no_roof_penetration": true,
		},
		"exploration": {
			"total": Chapter1Config.EXPLORATION_TOTAL,
			"points": pts,
			"point_count": pts.size(),
			"weight_sum": Chapter1Config.EXPLORATION_TOTAL,
			"thresholds": Chapter1Config.TIER_THRESHOLDS,
			"tier_names": Chapter1Config.TIER_NAMES,
			"rewards": [
				{"tier": 25, "type": "属性道具占位", "effect": "player.max_hp += 5 · attack_flat += 1", "hp_bonus": Chapter1Config.REWARD_HP_BONUS, "attack_bonus": Chapter1Config.REWARD_ATTACK_BONUS},
				{"tier": 50, "type": "方向标记/便利提示", "effect": "枯井 Label3D 方向标记可见 + 提示"},
				{"tier": 75, "type": "区域开放", "effect": "村东枯井入口开放（按 F 下地窖）"},
				{"tier": 100, "type": "打捞开放", "effect": "酒糟池可正式打捞糟魂酿（二段跳/守祠人/压祟句）"},
			],
			"hud": "HudController.set_exploration(percent, tier, done, total, next_label)",
			"no_auto_pathing": true,
		},
		"npcs": npcs,
		"chen_side": {
			"id": "chen_laoshuang",
			"pos": _v3(GameConfig.CHEN_POS),
			"interact_radius": _r(GameConfig.INTERACT_RADIUS_CHEN),
			"first_talk": "确认后 chen_talked=true 并托付找阿寿（计入探索点 chen）",
			"followup": ["WAITING_ASHOU", "ASHOU_FOUND", "TOLD / HIDDEN"],
			"truth_choice": {"confirm": "按 F 告知真相", "cancel": "Esc 瞒着不说", "option_placeholder_only": true},
		},
		"ashou": {
			"id": "ashou",
			"pos": _v3(Chapter1Config.EXPLORATION_POINTS[8]["pos"]),
			"interact_radius": _r(Chapter1Config.ASHOU_RADIUS),
			"requires": "chen_talked",
			"on_talk": ["ashou_found=true", "计入探索点 ashou"],
			"note": "诡异小孩白盒占位；不自动弹框",
		},
		"enemies": enemies,
		"enemy_params": params,
		"elite": {
			"id": "ch1_straw_king",
			"pos": _v3(Chapter1Config.EXPLORATION_POINTS[10]["pos"]),
			"activate": "靠近 2.8m 按 F 挑战（不自动开战）",
			"pattern": "抓取前摇 1.1s（可 Shift 闪避）→ 抓中连摔 2 下（每下 8，忽略无敌帧）",
			"reward": "「浊酒」酒方占位 + 探索点 straw_king",
		},
		"well": {
			"id": "ch1_well",
			"pos": _v3(Chapter1Config.EXPLORATION_POINTS[6]["pos"]),
			"interact_radius": _r(Chapter1Config.WELL_INTERACT_RADIUS),
			"unlock_percent": Chapter1Config.WELL_UNLOCK_PERCENT,
			"mark_percent": Chapter1Config.TIER_2,
			"locked_hint": Chapter1Config.TOAST_WELL_LOCKED,
			"enter": "F → 淡出淡入（0.28s/0.30s）→ 地窖；地窖内出口按 F 返回",
		},
		"cellar": {
			"origin": _v3(Chapter1Config.CELLAR_ORIGIN),
			"bounds_center": _v3(Chapter1Config.CELLAR_BOUNDS_CENTER),
			"bounds_half": [Chapter1Config.CELLAR_BOUNDS_HALF.x, Chapter1Config.CELLAR_BOUNDS_HALF.y],
			"entry_pos": _v3(Chapter1Config.CELLAR_ENTRY_POS),
			"exit_pos": _v3(Chapter1Config.CELLAR_EXIT_POS),
			"boss": cellar_boss,
			"skip_allowed": true,
			"affects_mainline": false,
		},
		"brew_gate": {
			"requires_percent": Chapter1Config.BREW_READY_PERCENT,
			"blocked_toast": Chapter1Config.TOAST_BREW_NOT_READY,
			"on_salvage": ["recovered_broth_obtained=true", "player.double_jump_unlocked=true", "duty_unlocked=true", "pressure_verse_unlocked=true"],
			"no_double_grant": true,
			"debug_fast_forward": {"const": "GameConfig.DEBUG_EXPLORATION_FAST_FORWARD", "percent": GameConfig.DEBUG_EXPLORATION_PERCENT, "api": "Main.debug_complete_exploration() / Main.debug_set_exploration_percent(p)"},
		},
		"end_card": GameConfig.END_CARD_TEXT,
		"end_card_fields": ["chapter1_finished", "truth_fragment", "exploration_percent", "straw_king_defeated", "groom_defeated", "well_unlocked", "brew_ready"],
		"restart": {
			"key": "R",
			"reset": ["探索度/探索点", "枯井解锁与地窖状态", "小怪/精英/无脸新郎", "糟魂酿打捞", "行当/复苏度/暗记/规则", "千面假人", "选角与UI"],
			"target": "序章井边（PrologueConfig.WAKE_SPAWN_POS）",
			"clears_pause": true,
			"reloads_scene": true,
		},
		"hooks": "Main.get_chapter1_hooks() / Chapter1Controller.get_hooks()",
	}

static func _flow_pause() -> Dictionary:
	return {
		"enabled": true,
		"esc_priority": [
			"opening（翻页/跳过，不弹暂停）",
			"dialogue（关闭，不推进）",
			"rulebook/system_panel（关闭）",
			"selection（返回上一步/取消确认，不弹暂停）",
			"pause_open（Esc 关闭暂停并恢复）",
			"normal_play（Esc 打开暂停，禁止直接退出）",
			"finished/dead（沿用原语义）",
		],
		"freeze": ["player_move", "attack", "dodge", "double_jump", "pressure_verse", "camera", "boss_ai", "boss_cooldown", "retribution_mark", "frenzy", "transition", "interaction"],
		"tree_paused": true,
		"mouse": {
			"open": "MOUSE_MODE_VISIBLE",
			"resume": "MOUSE_MODE_CAPTURED",
			"resume_guard_seconds": 0.18,
		},
		"buttons": {
			"continue": "关闭暂停并恢复",
			"restart": "解除暂停 + 删档 + reload_current_scene（回序章开场/井边并重走选角）",
			"save": "Main.save_run（单槽 user://vslice3d8_run.json；战斗中拒绝）",
			"load": "Main.load_run（只有主动读档才恢复，不自动跳过序章）",
			"settings": "PauseMenuController._on_settings",
			"title": "Main.return_to_title（释放暂停锁，显示标题层）",
			"quit": "解除暂停 + quit()",
		},
		"save": {
			"path": GameConfig.SAVE_PATH_RUN,
			"version": GameConfig.SAVE_VERSION_RUN,
			"single_slot": true,
			"active_load_only": true,
			"cannot_save_in_fight": true,
		},
		"title": {
			"items": ["开始游戏（新局）", "继续 / 读档", "设置", "退出游戏"],
			"start_resets": true,
			"save_on_start": false,
		},
		"settings": {
			"sensitivity": {"min": 0.2, "max": 3.0, "step": 0.1, "default": 1.0, "runtime_field": "CameraRig.sensitivity_mult"},
			"volume": {"bus": "Master", "min": 0, "max": 100, "default": 100},
			"window_mode": GameConfig.SETTINGS_WINDOW_MODES.duplicate(),
			"quality": GameConfig.SETTINGS_QUALITY_NAMES.duplicate(),
			"camera_shake": {"default": GameConfig.SETTINGS_DEFAULT_SHAKE, "step": 0.5, "max": 2.0},
			"controls_help": true,
			"keys_text": GameConfig.KEYS_TEXT,
			"codex_entry": "M 地图/背包/图鉴",
			"no_full_settings": false,
		},
		"block_release_on_open": true,
		"single_toggle_guard": true,
		"restart_clears_pause": true,
		"hooks": "Main.get_pause_hooks() / PauseMenuController.get_hooks()",
	}

static func _flow_rules() -> Dictionary:
	var items: Array = []
	for r in RuleSystem.RULES:
		items.append({
			"id": r.get("id", ""),
			"text": r.get("text", ""),
			"source": r.get("source", ""),
			"first_seen": r.get("first_seen", ""),
			"evidence": r.get("evidence", []),
			"judgement": r.get("judgement", ""),
			"cost": r.get("cost", ""),
			"collect_via": "chen_confirm" if r.get("id", "") in ["R1-03", "R1-04"] else "notice_confirm",
			"violation_feedback": ["画面边缘泛红", "规则簿对应条目闪烁", "菸劇台词", "不秒杀/不黑屏"],
		})
	return {
		"zone_id": GameConfig.RULE_ZONE_ID,
		"zone_name": GameConfig.RULE_ZONE_NAME,
		"count": items.size(),
		"rules": items,
		"collection": "R1-01/R1-02 由祠堂告示确认收录；R1-03/R1-04 由陈老栓对话确认收录；未收录条目不显示原文（仅显示尚未收录）",
		"judge_points": [
			{"rule_id": "R1-01", "action": "villager", "pos": _v3(GameConfig.RULE_VILLAGER_POS)}, {"rule_id": "R1-01", "action": "fake", "pos": _v3(GameConfig.RULE_FAKE_POS)},
			{"rule_id": "R1-02", "action": "go_out", "pos": _v3(GameConfig.RULE_GO_OUT_POS)}, {"rule_id": "R1-02", "action": "call_name", "pos": _v3(GameConfig.RULE_CALL_NAME_POS)},
			{"rule_id": "R1-03", "action": "offering", "pos": _v3(GameConfig.RULE_OFFERING_POS)},
			{"rule_id": "R1-04", "action": "boss_moon_slam_not_safe", "pos": "Boss 封坛阶段第二个月亮砸地时，月砸伤害 > 0 即判定"},
		],
	}

static func _flow_retribution() -> Dictionary:
	return {
		"max_layers": GameConfig.RETRIBUTION_MAX_LAYERS,
		"delay_default_seconds": _r(GameConfig.RETRIBUTION_DELAY_DEFAULT),
		"delay_chapter1_range": [GameConfig.RETRIBUTION_DELAY_CHAPTER1_MIN, GameConfig.RETRIBUTION_DELAY_CHAPTER1_MAX],
		"delay_test_fast": _r(GameConfig.RETRIBUTION_DELAY_TEST_FAST),
		"delay_override_field": "Main.retribution_delay_override / Main.set_retribution_delay_override(v)；默认 -1 使用 180s",
		"pip2_halving": "复苏度处于第 2 格时，本区报应延迟 ×0.5；已在计时中的暗记在复苏度升到第 2 格时剩余时间减半一次",
		"pip2_mult": _r(GameConfig.RETRIBUTION_PIP2_DELAY_MULT),
		"recurrence": "同一时间只叠 1 层；暗记未爆时再次违规不叠层，剩余时间压到 min(当前剩余, %ss)" % str(GameConfig.RETRIBUTION_RECUR_COMPRESS),
		"recur_compress_seconds": _r(GameConfig.RETRIBUTION_RECUR_COMPRESS),
		"violation_immediate": {"feedback_time": _r(GameConfig.RULE_VIOLATION_FEEDBACK_TIME), "edge_red": true, "rule_flash": true, "narrator_line": true, "instant_kill": false, "black_screen": false},
		"preburst_stages": [
			{"stage": 1, "remaining_le": _r(GameConfig.RETRIBUTION_WARN_STAGE1_TIME), "feedback": "画面边缘泛红"},
			{"stage": 2, "remaining_le": _r(GameConfig.RETRIBUTION_WARN_STAGE2_TIME), "feedback": "醉意条刻度抖动（tipsiness_shake_active / HUD tipsy_label）"},
			{"stage": 3, "remaining_le": _r(GameConfig.RETRIBUTION_WARN_STAGE3_TIME), "feedback": "菸劇说反常话「%s」" % GameConfig.NARRATOR_PREBURST_ANOMALY},
		],
		"burst_lost_soul": {
			"name": "失魂",
			"duration_seconds": _r(GameConfig.LOST_SOUL_DURATION),
			"not_instant_death": true,
			"can_flee_or_tank": true,
			"spawn_plan": GameConfig.LOST_SOUL_SPAWN_PLAN.duplicate(true),
			"spawn_total": GameConfig.LOST_SOUL_SPAWN_PLAN.size(),
			"enemy_behaviour": "借皮客/村民追玩家近战（前摇后命中，吃闪避无敌帧，可逃）；哭丧傀站远处每 6s 召唤 1 只小假人（最多 2 只同活）；60 秒后全部清场；失魂本身不直接扣血",
			"on_end": ["清空全部失魂刷怪", "lost_soul_active=false", "菸劇收场台词"],
		},
		"frenzy_interaction": "祟醒 12 秒期间不判规则违规、不叠暗记、不推进暗记倒计时；土地庙/试炼点交互被禁用",
		"reset": "玩家死亡/封坛成功/R 重玩清理暗记、预警阶段、失魂刷怪与计时；R 重玩重建场景",
	}

static func _flow_temple() -> Dictionary:
	return {
		"id": "land_temple",
		"pos": _v3(GameConfig.LAND_TEMPLE_POS),
		"interact_radius": _r(GameConfig.INTERACT_RADIUS_TEMPLE),
		"trigger": "F_only（EXPLORE 或 FIGHT 靠近土地庙按 F；无碰撞、无 body_entered）",
		"clears_unburst_mark": true,
		"clears_burst_lost_soul": false,
		"burst_hint": GameConfig.TOAST_TEMPLE_BURST,
		"no_mark_hint": GameConfig.TOAST_TEMPLE_NONE,
		"cleared_hint": GameConfig.TOAST_TEMPLE_CLEARED,
		"fields": ["temple_clear_available", "temple_clear_count", "temple_last_result"],
		"scope_note": "本切片只做消未爆暗记；不做供酒降复苏度",
	}

static func _flow_rulebook() -> Dictionary:
	return {
		"key": "TAB",
		"key_alt": "B",
		"config_const": "GameConfig.RULEBOOK_KEY / RULEBOOK_KEY_ALT",
		"layer": "CanvasLayer layer=5 浮层（覆盖 HUD，不新增页签）",
		"fields_shown": ["原文", "出处", "首次出现位置", "玩家标注", "旁证线索", "报应记录（是否触发过报应及次数）"],
		"annotations": GameConfig.RULEBOOK_ANNOTATIONS,
		"annotation_keys": ["1", "2", "3", "4"],
		"selection_keys": ["W", "S", "Up", "Down"],
		"close_keys": ["Tab", "B", "Esc"],
		"yellow_rule_ids": GameConfig.RULEBOOK_YELLOW_RULE_IDS,
		"yellow_rule_note": "Boss 战前（EXPLORE 与 Boss 未封坛前）把 R1-04 标黄；封坛成功/死亡/重置后清空",
		"no_truth_labels": true,
		"system_records_only": "系统只记录是否触发过报应及触发次数，不替玩家标真/假、不自动修改玩家标注",
		"no_extra_tabs": GameConfig.RULEBOOK_NO_EXTRA_TABS,
		"no_nav_arrows": GameConfig.RULEBOOK_NO_NAV_ARROWS,
		"hint": GameConfig.RULEBOOK_NO_TRUTH_LABEL,
	}

static func _flow_day_night() -> Dictionary:
	return {
		"type": "最小白天/夜晚状态（不做完整昼夜天气系统）",
		"states": [GameConfig.TIME_LABEL_DAY, GameConfig.TIME_LABEL_NIGHT],
		"switch": {"id": "day_night_bell", "pos": _v3(GameConfig.DAY_NIGHT_BELL_POS), "key": "F", "prompt": GameConfig.PROMPT_BELL},
		"initial": GameConfig.TIME_LABEL_DAY,
		"rule_effects": {
			"R1-01": "白天跟村民走违规；夜晚跟假人走违规；相反组合安全仅提示",
			"R1-02": "夜晚出门或应答叫名违规；白天安全仅提示",
		},
	}

static func _flow_rule_hooks() -> Dictionary:
	return {
		"rule_list_and_collected": "Main.rule_system.rules / get_rule_hooks()['rule_list']、collected_count",
		"current_violation_rule_id": "Main.rule_system.last_violated_rule_id / violation_flash_rule_id / get_rule_hooks()",
		"mark_layers_and_timer": "Main.rule_system.mark_layers / mark_timer / mark_total / get_rule_hooks()",
		"preburst_stage": "Main.rule_system.warn_stage / warn_stage1_active / warn_stage2_active / warn_stage3_active / warn_anomaly_played",
		"lost_soul": "Main.get_lost_soul_state() / rule_system.lost_soul_active / lost_soul_timer / lost_soul_total / lost_soul_spawn_specs / Main.lost_soul_enemies",
		"temple": "Main.rule_system.can_temple_clear() / temple_clear_count / temple_last_result / get_rule_hooks()['temple_clear_available']",
		"rulebook": "Main.rulebook_open / rulebook.get_hooks() / Main.get_rule_hooks()['yellow_rule_ids']",
		"narrator": "Main.rule_system.narrator_speaker / narrator_line / narrator_tag / narrator_line_timer / narrator_history（HUD narrator_label）",
	}

static func _flow_gates() -> Dictionary:
	return {
		"trigger": "F_only",
		"no_body_entered": true,
		"no_auto_fight": true,
		"no_auto_guide": true,
		"esc_in_dialogue": "只关闭对话，不推进、不落任何状态",
		"dialogue_hint_confirm": GameConfig.DIALOGUE_CONFIRM_HINT,
		"order": [
			{"step": 1, "id": "chen_laoshuang", "title": "陈老栓", "pos": _v3(GameConfig.CHEN_POS), "interact_radius": _r(GameConfig.INTERACT_RADIUS_CHEN), "requires": "", "on_confirm": ["chen_talked=true"], "text": GameConfig.DIALOGUE_CHEN_TEXT},
			{"step": 2, "id": "notice_board", "title": "告示牌", "pos": _v3(GameConfig.NOTICE_POS), "interact_radius": _r(GameConfig.INTERACT_RADIUS_NOTICE), "requires": "chen_talked", "on_confirm": ["notice_read=true"], "text": GameConfig.DIALOGUE_NOTICE_TEXT},
			{"step": 3, "id": "wine_pool_view", "title": "酒糟池（查看）", "pos": _v3(GameConfig.POOL_POS), "interact_radius": _r(GameConfig.INTERACT_RADIUS_POOL), "requires": "notice_read", "on_confirm": ["pool_checked=true"], "text": GameConfig.DIALOGUE_POOL_VIEW_TEXT},
			{"step": 4, "id": "wine_pool_dig", "title": "酒糟池（打捞）", "pos": _v3(GameConfig.POOL_POS), "interact_radius": _r(GameConfig.INTERACT_RADIUS_POOL), "requires": "pool_checked", "on_confirm": ["recovered_broth_obtained=true", "player.double_jump_unlocked=true", "duty_unlocked=true", "pressure_verse_unlocked=true"], "toast": GameConfig.TOAST_BROTH_OBTAINED, "text": GameConfig.DIALOGUE_POOL_DIG_TEXT},
			{"step": 5, "id": "seal_altar_confirm", "title": "封坛台（开战）", "pos": _v3(GameConfig.SEAL_ALTAR_POS), "interact_radius": _r(GameConfig.INTERACT_RADIUS_SEAL_ALTAR), "requires": "recovered_broth_obtained", "on_confirm": ["phase=FIGHT", "boss.activate(player)"], "toast": GameConfig.TOAST_FIGHT_START, "text": GameConfig.DIALOGUE_SEAL_ALTAR_TEXT},
		],
		"blocked_toasts": {
			"notice_without_chen": GameConfig.TOAST_NEED_CHEN,
			"pool_without_notice": GameConfig.TOAST_NEED_NOTICE,
			"seal_altar_without_broth": GameConfig.TOAST_BROTH_NEEDED,
		},
		"phases": ["EXPLORE", "FIGHT", "FINISHED", "DEAD"],
		"world_interact_only_in": "EXPLORE",
	}

static func _flow_duty() -> Dictionary:
	return {
		"unlock": "recovered_broth_obtained",
		"lock_before_unlock": "未领取行当不结算忌讳与出戏，三件事不计戏份、不追溯（F 吹灯只提示不弹确认对话）",
		"task_count": GameConfig.DUTY_TASK_COUNT,
		"required": GameConfig.DUTY_REQUIRED,
		"tasks": [
			{"index": 0, "id": "altar", "name": "扫供桌", "pos": _v3(GameConfig.ALTAR_POS), "interact_radius": _r(GameConfig.INTERACT_RADIUS_ALTAR)},
			{"index": 1, "id": "lamp", "name": "添灯油", "pos": _v3(GameConfig.LAMP_POS), "interact_radius": _r(GameConfig.INTERACT_RADIUS_LAMP)},
			{"index": 2, "id": "paper", "name": "摆正红纸人", "pos": _v3(GameConfig.PAPER_FIGURE_POS), "interact_radius": _r(GameConfig.INTERACT_RADIUS_PAPER_FIGURE)},
		],
		"rule": "每轮每个交互点 F 只结算一次：布尔标记 duty_task_flags[idx] 置位 + duty_round 轮次 + 按键确认锁（每次 F 按下只结算一次，松开后才允许下一次）与同帧防重；戏份上限 3；duty_tasks_done 到 3 → in_role=true（入戏，in_role_trigger_count 仅首次递增），提示「%s」；3/3 后重复按 F 只提示「%s」，不加戏份、不重复发奖励、不反复触发入戏；只有出戏清零或祟醒清零才重置本轮交互点供重做满 3 层" % [GameConfig.TOAST_IN_ROLE, GameConfig.TOAST_DUTY_IN_ROLE_DONE],
		"repeat_after_in_role": {"toast": GameConfig.TOAST_DUTY_IN_ROLE_DONE, "effect": "无状态变化：不加戏份、不发奖励、不再触发入戏信号"},
		"in_role": {
			"done_required": GameConfig.DUTY_REQUIRED,
			"effect": "压祟句导致的复苏度最多停在 IN_ROLE_PIP_CAP 格（不触发祟醒）；入戏只保护本区残酿技/本区压祟句，做错忌讳不受保护、仍可推至第 3 格",
			"pip_cap": GameConfig.IN_ROLE_PIP_CAP,
		},
		"taboo": {
			"id": "blow_lamp_point",
			"name": "吹灯（忌讳）",
			"pos": _v3(GameConfig.BLOW_LAMP_POS),
			"interact_radius": _r(GameConfig.INTERACT_RADIUS_BLOW_LAMP),
			"confirm": "F 打开确认对话，再 F 确认才结算；Esc 取消不结算；每次确认由 _dialogue_seq 令牌保证只结算一次",
			"not_unlocked": GameConfig.TOAST_TABOO_NOT_UNLOCKED,
			"if_duty_done_gt_0": "出戏：三件事与 duty_tasks_done 清零、in_role=false、duty_round+1，recovery_pips +%d（可推至 3 触发祟醒）；同一次吹灯最多 +1 格" % GameConfig.TABOO_PIP_GAIN,
			"if_duty_done_eq_0": "只提示「%s」，绝不加复苏度；连续吹灯不叠加、不触发祟醒" % GameConfig.TOAST_TABOO_NO_PIP,
			"during_frenzy": "不结算不弹（祟醒期间世界交互被忽略，不判违规、不叠暗记、不出戏、复苏度锁定）",
			"text": GameConfig.DIALOGUE_BLOW_LAMP_TEXT,
			"hint": GameConfig.DIALOGUE_BLOW_LAMP_HINT,
		},
		"recovery": {
			"max_pips": GameConfig.RECOVERY_MAX_PIPS,
			"sources": ["压祟句（战斗中，+%d，入戏时封顶 %d 格）" % [GameConfig.PRESSURE_VERSE_PIP_GAIN, GameConfig.IN_ROLE_PIP_CAP], "吹灯忌讳（当前区戏份 > 0 时出戏，+%d）" % GameConfig.TABOO_PIP_GAIN],
			"cap": "上限 3 格；到第 3 格立即触发祟醒 12 秒",
			"land_temple_wine": "本切片无土地庙/供酒交互，不提供消格途径，不存在无限刷",
		},
		"frenzy": {
			"trigger": "recovery_pips 到 %d 立即进入祟醒" % GameConfig.RECOVERY_MAX_PIPS,
			"duration": _r(GameConfig.FRENZY_DURATION),
			"auto_walk_target": _v3(GameConfig.BLOW_LAMP_POS),
			"walk_speed": _r(GameConfig.FRENZY_WALK_SPEED),
			"arrive_dist": _r(GameConfig.FRENZY_ARRIVE_DIST),
			"blow_play_delay": _r(GameConfig.FRENZY_BLOW_PLAY_DELAY),
			"during": "玩家失控、不判违规、不叠暗记、不出戏、复苏度锁定；受击血量不低于 1（hp_floor=1）；期间禁止再做三件事与吹灯结算",
			"on_start": ["清零当前区戏份（三件事与 in_role 归零，duty_round+1，可重新做）", "记录返回点 frenzy_return_pos", "玩家失控：忽略输入，自动走向吹灯点；到点置 frenzy_auto_walked_to_lamp=true，延迟后置 frenzy_blow_played=true", "玩家 hp_floor=1：可被伤害但不死（hp 不低于 1）", "复苏度锁定、不结算忌讳"],
			"on_end": ["frenzy_active=false", "recovery_pips=0", "tipsiness（醉意）+%d（上限 %d）" % [GameConfig.FRENZY_TIPSINESS_GAIN, GameConfig.TIPSINESS_MAX], "确保当前区戏份清零（三件事与 in_role 归零）", "玩家回到 frenzy_return_pos，恢复操控", "hp_floor=0", "提示「%s」" % GameConfig.TOAST_FRENZY_END],
			"toasts": {"start": GameConfig.TOAST_FRENZY_START, "end": GameConfig.TOAST_FRENZY_END},
		},
	}

static func _flow_pressure_verse() -> Dictionary:
	return {
		"key": "C",
		"method": "Main.use_pressure_verse() -> bool",
		"usable_when": "phase==FIGHT 且非对话/非祟醒、pressure_verse_unlocked、未使用过",
		"unlock": "recovered_broth_obtained",
		"uses_per_fight": GameConfig.PRESSURE_VERSE_BOSS_USES,
		"lock_time": _r(GameConfig.PRESSURE_VERSE_LOCK_TIME),
		"pip_gain": GameConfig.PRESSURE_VERSE_PIP_GAIN,
		"in_role_pip_cap": GameConfig.IN_ROLE_PIP_CAP,
		"effect": ["pressure_verse_used=true（本场一次）", "boss.apply_face_lock(5.0)：取消前摇/攻击/月亮循环，5 秒不换脸不攻击不移动、可被击；阶段 3 落到竞技场地面可被击，结束后回到屋顶重新从升顶开始；锁定中再次调用不叠加", "recovery_pips +1（in_role 时最多停在 2 格）"],
		"reject_toasts": {
			"not_fight": GameConfig.TOAST_PRESSURE_VERSE_ONLY_FIGHT,
			"locked": GameConfig.TOAST_PRESSURE_VERSE_LOCKED,
			"used": GameConfig.TOAST_PRESSURE_VERSE_USED,
		},
		"toast": GameConfig.TOAST_PRESSURE_VERSE,
		"prompt": GameConfig.PROMPT_PRESSURE_VERSE,
		"end_toast": GameConfig.TOAST_PRESSURE_LOCK_END,
	}

static func _flow_boss() -> Dictionary:
	return {
		"name": GameConfig.BOSS_NAME,
		"states": ["DORMANT", "MANIFEST", "RULE", "SEAL", "SEALED"],
		"state_notes": {"DORMANT": "休眠：不可击、无动作、暗色", "MANIFEST": "显形：五脸轮换", "RULE": "定则：扫击/献脸/贴脸反转", "SEAL": "封坛：月亮循环/封禁条", "SEALED": "封坛成功：不再有任何伤害或动作"},
		"phases": [
			{"phase": 1, "name": "显形", "state": "MANIFEST"},
			{"phase": 2, "name": "定则", "state": "RULE"},
			{"phase": 3, "name": "封坛", "state": "SEAL"},
		],
		"activate": {"delay": _r(GameConfig.BOSS_ACTIVATE_DELAY), "hp": GameConfig.BOSS_MAX_HP, "note": "activate 后 0.8s 起进入显形循环"},
		"thresholds": {
			"ratio_phase2": _r(GameConfig.PHASE2_HP_RATIO),
			"ratio_phase3": _r(GameConfig.PHASE3_HP_RATIO),
			"phase2_hp": GameConfig.PHASE2_HP_THRESHOLD,
			"phase3_hp": GameConfig.PHASE3_HP_THRESHOLD,
			"formula": "int(max_hp * ratio)，扣血后立即判定",
			"normal": {"max_hp": 300, "phase2_hp": int(300.0 * GameConfig.PHASE2_HP_RATIO), "phase3_hp": int(300.0 * GameConfig.PHASE3_HP_RATIO)},
			"practice": {"max_hp": 240, "phase2_hp": int(240.0 * GameConfig.PHASE2_HP_RATIO), "phase3_hp": int(240.0 * GameConfig.PHASE3_HP_RATIO)},
		},
		"faces": _faces_info(),
		"face_cycle": "固定顺序 喜(xi)→怒(nu)→哀(ai)→惧(ju)→笑(xiao)→喜；每招 前摇→释放→后摇→间隔 0.45s→下一脸",
		"face_interval": _r(GameConfig.FACE_INTERVAL),
		"move_speed": _r(GameConfig.BOSS_MOVE_SPEED),
		"chase_note": "阶段 1/2 的 idle 与 recover 阶段以 BOSS_MOVE_SPEED 追向玩家（保持 1.6m），前摇/突进/锁定/反转期间不移动",
		"windup_types": ["NONE", "XI_POUNCE", "NU_SLAM", "AI_WAVE", "JU_SHOCK", "XIAO_SUMMON", "RULE_SWEEP", "FACE_GRAB", "MOON_RISE"],
		"hit_rule": {"face_hit_y_tolerance": _r(GameConfig.FACE_HIT_Y_TOLERANCE), "note": "喜/哀/贴脸抓 |dy|≤1.5；怒/惧/扫击/月砸只按 XZ 判定（月砸按房梁规则，忽略 Shift 无敌帧）"},
		"summon_minion": {"hp": GameConfig.MINION_HP, "speed": _r(GameConfig.MINION_SPEED), "damage": GameConfig.MINION_DAMAGE, "attack_range": _r(GameConfig.MINION_ATTACK_RANGE), "attack_interval": _r(GameConfig.MINION_ATTACK_INTERVAL), "attack_windup": _r(GameConfig.MINION_ATTACK_WINDUP), "note": "小假人仅在攻击前摇结束且玩家仍在 1.4m+0.25 内时命中；source=\"minion\""},
		"phase2": {
			"on_enter": ["清掉阶段一召唤小假人", "取消当前动作", "phase=2、state=RULE、face_index=-1、face_id=\"\"、face_label=\"定则\"", "发 boss_phase_changed(2, RULE) / boss_face_changed(-1, \"\", \"定则\")"],
			"sweep": {"windup": _r(GameConfig.SWEEP_WINDUP), "radius": _r(GameConfig.SWEEP_RADIUS), "damage": GameConfig.SWEEP_DAMAGE, "active": _r(GameConfig.SWEEP_ACTIVE), "recover": _r(GameConfig.SWEEP_RECOVER), "center_rule": "前摇开始锁定自身 XZ 为圆心；释放瞬间对半径内玩家造成伤害（仅 XZ）", "source": "sweep", "loop": "扫击循环（前摇→释放→active 0.20→recover→间隔 0.45s→下一次；贴脸抓计时到则优先贴脸抓）"},
			"offering": {"first_delay": _r(GameConfig.OFFER_FIRST_DELAY), "interval": _r(GameConfig.OFFER_INTERVAL), "max_alive": GameConfig.OFFER_MAX_ALIVE, "hp": GameConfig.OFFER_HP, "speed": _r(GameConfig.OFFER_SPEED), "heal": "max(1, int(max_hp*OFFER_HEAL_RATIO))，回血上限 int(max_hp*0.66)，不得回到阶段 1", "heal_ratio": _r(GameConfig.OFFER_HEAL_RATIO), "reach_dist": _r(GameConfig.OFFER_REACH_DIST), "spawn_points": _v3_array(GameConfig.OFFER_SPAWN_POINTS), "rule": "若存活献脸小假人 < OFFER_MAX_ALIVE 则从固定生成点轮流刷 1 只，直线跑向 Boss；不攻击；可被普攻击杀（HP 20，通常 1 下）；到达或被杀均发 boss_offering_resolved(minion, healed)（被杀 healed=0）", "signals": ["boss_offering_spawned(minion)", "boss_offering_resolved(minion, healed)"]},
			"face_grab": {"first_delay": _r(GameConfig.GRAB_FIRST_DELAY), "interval_min": _r(GameConfig.GRAB_MIN_INTERVAL), "interval_max": _r(GameConfig.GRAB_MAX_INTERVAL), "windup": _r(GameConfig.GRAB_WINDUP), "dash_distance": _r(GameConfig.GRAB_DISTANCE), "dash_time": _r(GameConfig.GRAB_TIME), "hit_radius": _r(GameConfig.GRAB_HIT_RADIUS), "miss_pause": _r(GameConfig.GRAB_MISS_PAUSE), "hit_pause": _r(GameConfig.GRAB_HIT_PAUSE), "rule": "前摇锁定方向，3.6m 突进 0.28s，命中（到突进线段 XZ 距离 ≤ 命中半径 且 |dy|≤1.5）则施加贴脸反转；未命中后仰 1.3s"},
			"face_reverse": {"duration": _r(GameConfig.REVERSE_DURATION), "mash_required": GameConfig.REVERSE_MASH_REQUIRED, "input": "只交换 A/D 左右移动", "mash": "每次按 F 调 boss.mash_face_reverse()；达到需求提前结束 torn_off=true；时长到自动结束 torn_off=false", "boss_rule": "反转期间 Boss 不发起新攻击（计时与献脸暂停、小假人暂停），结束后继续", "signals": ["boss_face_reverse_applied(duration, mash_required)", "boss_face_reverse_ended(torn_off)", "Main.face_reverse_changed(active)"]},
		},
		"phase3": {
			"on_enter": ["清掉所有献脸小假人", "取消当前动作与贴脸反转", "phase=3、state=SEAL、face_index=-1、face_id=\"\"、face_label=\"封坛\"", "seal_max=SEAL_MAX、seal_hp=hp、seal_ratio=hp/seal_max", "Boss 移至屋顶位 BOSS_ROOF_POS，vulnerable=false", "发 boss_phase_changed(3, SEAL) / boss_face_changed(-1, \"\", \"封坛\") / seal_bar_changed / boss_hp_changed"],
			"moon_loop": [
				{"phase": "idle", "time": _r(GameConfig.MOON_FIRST_DELAY), "note": "首次 1.2s；每轮结束后 0.6s（MOON_LOOP_PAUSE）"},
				{"phase": "ascend", "time": _r(GameConfig.MOON_ASCEND_TIME), "note": "升顶"},
				{"phase": "rising", "time": _r(GameConfig.MOON_WINDUP), "note": "月升前摇 2.6s：月亮在落点上空 %.1f→%.1fm 悬停升高（避开祠堂屋顶与房梁，不穿模）；发 boss_moon_rising(duration) 与 boss_windup_started(MOON_RISE, 2.6, MOON_FALL_RADIUS)；提示「%s」" % [GameConfig.MOON_RISE_BASE_Y, GameConfig.MOON_RISE_HEIGHT_Y, GameConfig.TOAST_MOON_RISING]},
				{"phase": "impact", "time": _r(GameConfig.MOON_IMPACT_TIME), "note": "砸地判定一次；发 boss_attack_released(MOON_RISE)、boss_hit_player(dmg, dir, \"moon\")（dmg>0 时）、boss_moon_slammed(dmg)"},
				{"phase": "recover", "time": _r(GameConfig.MOON_OUTPUT_WINDOW), "note": "输出窗：Boss 落到竞技场地面 BOSS_ARENA_POS，vulnerable=true 可被击；提示「%s」" % GameConfig.TOAST_MOON_OUTPUT},
			],
			"loop_pause": _r(GameConfig.MOON_LOOP_PAUSE),
			"moon_judge": {
				"fall_pos": _v3(GameConfig.MOON_FALL_POS),
				"fall_radius": _r(GameConfig.MOON_FALL_RADIUS),
				"rise_base_y": _r(GameConfig.MOON_RISE_BASE_Y),
				"rise_height_y": _r(GameConfig.MOON_RISE_HEIGHT_Y),
				"roof_pos": _v3(GameConfig.BOSS_ROOF_POS),
				"roof_clearance_note": "落点在祠堂屋顶/房梁之外（水平距离 > 落点半径 + 屋顶半尺寸），月亮模型只在落点上空 7.2~10.4m 升起，不与屋顶 y=3.6 / 房梁 y=2.4 相交",
				"beam": {"top_y": _r(GameConfig.BEAM_TOP_Y), "size": _v3(GameConfig.BEAM_SIZE), "pos": _v3(GameConfig.BEAM_POS), "top_rect_xz": [GameConfig.BEAM_POS.x - GameConfig.BEAM_SIZE.x * 0.5, GameConfig.BEAM_POS.z - GameConfig.BEAM_SIZE.z * 0.5, GameConfig.BEAM_POS.x + GameConfig.BEAM_SIZE.x * 0.5, GameConfig.BEAM_POS.z + GameConfig.BEAM_SIZE.z * 0.5]},
				"safe": "玩家 XZ 在房梁矩形向外扩 0.18m 内 且 脚下 y ≥ BEAM_TOP_Y-0.18 → 0 伤害，提示「%s」（房梁仍是二段跳躲避高台）" % GameConfig.TOAST_MOON_SAFE,
				"graze": "不在房梁上 且 XZ 距落点 (%s) 在 %.1f~%.1fm 之间 → round(MOON_DAMAGE*0.5)=%d，提示「%s」" % [str(GameConfig.MOON_FALL_POS), GameConfig.MOON_FALL_RADIUS, GameConfig.MOON_FALL_RADIUS + GameConfig.MOON_GRAZE_MARGIN, int(round(float(GameConfig.MOON_DAMAGE) * GameConfig.MOON_GRAZE_MULT)), GameConfig.TOAST_MOON_GRAZE],
				"hit": "不在房梁上 且 XZ 距落点 ≤ %.1fm → 吃满 MOON_DAMAGE=%d，提示「%s」" % [GameConfig.MOON_FALL_RADIUS, GameConfig.MOON_DAMAGE, GameConfig.TOAST_MOON_HIT],
				"outside": "距落点 > %.1fm → 0 伤害（落点冲击范围覆盖场地中央，不含屋顶/房梁）" % (GameConfig.MOON_FALL_RADIUS + GameConfig.MOON_GRAZE_MARGIN),
				"damage": GameConfig.MOON_DAMAGE,
				"graze_mult": _r(GameConfig.MOON_GRAZE_MULT),
				"graze_damage": int(round(float(GameConfig.MOON_DAMAGE) * GameConfig.MOON_GRAZE_MULT)),
				"bypass_iframes": GameConfig.MOON_BYPASS_IFRAMES,
				"toasts": {"safe": GameConfig.TOAST_MOON_SAFE, "graze": GameConfig.TOAST_MOON_GRAZE, "hit": GameConfig.TOAST_MOON_HIT},
			},
			"seal_bar": {"max": GameConfig.SEAL_MAX, "rule": "阶段 3 hp/seal_max 即封禁条比例；每次受击发 seal_bar_changed；归零即封坛成功（boss_sealed），不是击杀", "sealed": "hp=0、seal_hp=0、seal_ratio=0、sealed=true、cleared=true、state=SEALED、vulnerable=false；清掉全部小假人/前摇/月亮；此后无任何伤害或动作"},
			"output_window": {"vulnerable_on_ground": true, "vulnerable_on_roof": false, "vulnerable_during_rising": false},
		},
		"face_lock": {"method": "BossEnemy.apply_face_lock(duration)", "usable_phases": [1, 2, 3], "effect": "取消当前前摇/突进/贴脸/月亮，锁定期间不换脸、不攻击、不移动、不推进献脸/抓/月亮计时，小假人暂停，可被击；锁定中再次调用不叠加；5s 后恢复当前阶段循环（阶段 1 重复当前脸，阶段 2 恢复扫击/献脸/抓计时，阶段 3 回到屋顶重新从升顶开始）", "signals": ["boss_face_lock_started(duration)", "boss_face_lock_ended()"]},
		"signals": ["boss_activated()", "boss_phase_changed(phase, state)", "boss_hp_changed(current_hp, max_hp)", "seal_bar_changed(current, max, ratio)", "boss_face_changed(face_index, face_id, face_label)", "boss_windup_started(windup_type, windup_time, range_value)", "boss_attack_released(windup_type)", "boss_hit_player(damage, knock_dir, source)", "boss_offering_spawned(minion)", "boss_offering_resolved(minion, healed)", "boss_face_reverse_applied(duration, mash_required)", "boss_face_reverse_ended(torn_off)", "boss_face_lock_started(duration)", "boss_face_lock_ended()", "boss_moon_rising(duration)", "boss_moon_slammed(damage)", "boss_hit_flash(duration)", "boss_sealed()"],
		"hit_sources": ["xi", "nu", "ai", "ju", "minion", "sweep", "moon"],
	}

static func _flow_combat() -> Dictionary:
	return {
		"controls": {
			"attack": "鼠标左键（唯一攻击键；右键不触发）",
			"dodge": "Shift（无敌帧 DODGE_INVULN）",
			"jump": "Space（二段跳默认锁定，糟魂酿解锁）",
			"interact": "F",
			"pressure_verse": "C",
			"restart": "R",
			"escape": "Esc（对话中只关闭；否则退出）",
			"keys_toggle": "H",
			"export": "F10",
			"removed_keys": ["J", "K"],
		},
		"player_attack_targeting": {
			"range": _r(GameConfig.ATTACK_RANGE),
			"half_angle_cos": _r(GameConfig.ATTACK_HALF_ANGLE_COS),
			"y_tolerance": _r(GameConfig.ATTACK_HIT_Y_TOLERANCE),
			"ruling": "在范围/朝向/高度内选最近的有效目标；Boss 仅 is_vulnerable() 时有效（阶段 3 屋顶/非 vulnerable 不算）；存活召唤小假人与献脸小假人均有效；命中 Boss 调 boss.take_damage(ATTACK_DAMAGE)，命中假人直接扣 ATTACK_DAMAGE",
			"last_hit_target_values": ["", "boss", "summon", "offering"],
			"damage": GameConfig.ATTACK_DAMAGE,
		},
		"player_take_damage": "PlayerController.take_damage(amount, knock_dir, bypass_invuln=false)；未无敌时生效并给 PLAYER_INVULN_ON_HIT 无敌；月砸 bypass_invuln=true；hp_floor（祟醒=1）保证祟醒期间不死；仅 hp≤0 且非祟醒发 player_died",
	}

static func _flow_combat7() -> Dictionary:
	var tiers: Array = []
	for i in range(GameConfig.TIPSY_TIER_NAMES.size()):
		tiers.append({
			"tier": i,
			"name": GameConfig.TIPSY_TIER_NAMES[i],
			"min": GameConfig.TIPSY_TIER_THRESHOLDS[i],
			"max": (GameConfig.TIPSY_TIER_THRESHOLDS[i + 1] - 1) if i + 1 < GameConfig.TIPSY_TIER_THRESHOLDS.size() else GameConfig.TIPSINESS_MAX,
			"attack_bonus": _r(GameConfig.TIPSY_TIER_ATTACK[i]),
			"crit_bonus": _r(GameConfig.TIPSY_TIER_CRIT[i]),
			"speed_bonus": _r(GameConfig.TIPSY_TIER_SPEED[i]),
			"desc": GameConfig.TIPSY_TIER_DESC[i],
			"parry_on_enter": i >= GameConfig.TIPSY_PARRY_TIER,
		})
	var wines: Array = []
	for w in GameConfig.WINES:
		wines.append({
			"slot": int(w["slot"]),
			"name": str(w["name"]),
			"effect": str(w["effect"]),
			"value": _r(float(w["value"])),
			"duration": _r(float(w["duration"])),
			"tipsy_gain": int(w["tipsy"]),
			"desc": str(w["desc"]),
		})
	var school_skills: Dictionary = {}
	for sid in GameConfig.SKILLS.keys():
		var school: Dictionary = GameConfig.SKILLS[sid]
		var one: Dictionary = {}
		for slot in ["q", "e"]:
			if not school.has(slot):
				continue
			var def: Dictionary = school[slot]
			var item: Dictionary = {
				"key": slot.to_upper(),
				"name": str(def.get("name", "")),
				"kind": str(def.get("kind", "")),
				"mp": int(def.get("mp", 0)),
				"cd": _r(float(def.get("cd", 0.0))),
				"height_tag": "slam" if (sid == "body" and slot == "q") else ("legacy_all" if sid == "side" or (sid == "sword" and slot == "e") else "ground_melee"),
				"desc": str(def.get("desc", "")),
			}
			if def.has("damage"):
				item["damage_mult"] = _r(float(def["damage"]))
			if def.has("damage_by_tier"):
				item["damage_by_tier"] = def["damage_by_tier"].duplicate()
			if def.has("buff_by_tier"):
				item["buff_by_tier"] = def["buff_by_tier"].duplicate()
			if def.has("stun"):
				item["stun"] = _r(float(def["stun"]))
			one[slot] = item
		school_skills[sid] = one
	return {
		"version": "VSlice-3D-7",
		"tipsy": {
			"value_range": [0, GameConfig.TIPSINESS_MAX],
			"thresholds": GameConfig.TIPSY_TIER_THRESHOLDS.duplicate(),
			"tiers": tiers,
			"decay_idle_seconds_per_point": _r(GameConfig.TIPSY_DECAY_IDLE),
			"decay_combat_seconds_per_point": _r(GameConfig.TIPSY_DECAY_COMBAT),
			"parry_time": _r(GameConfig.TIPSY_PARRY_TIME),
			"hidden_reveal_tier_partial": GameConfig.TIPSY_HIDDEN_PARTIAL_TIER,
			"hidden_reveal_tier_all": GameConfig.TIPSY_HIDDEN_ALL_TIER,
			"separate_from_recovery": true,
		},
		"wine_quickbar": wines,
		"drink_action": {
			"duration": _r(GameConfig.DRINK_TIME),
			"interrupt_on_hit": GameConfig.DRINK_INTERRUPT_ON_HIT,
			"consume_on_interrupt": GameConfig.DRINK_CONSUME_ON_INTERRUPT,
			"movement_locked": true,
			"block_attack_dodge_skill_locked": true,
		},
		"wine_lure": {
			"duration": _r(GameConfig.WINE_LURE_TIME),
			"required_for_ultimate_key": "X",
			"ultimate_placeholder": GameConfig.ULT_PLACEHOLDER_ENABLED,
			"ultimate_placeholder_damage": GameConfig.ULT_PLACEHOLDER_DAMAGE,
			"note": "本切片只做酒引状态/提示/接口；正式四派大招伤害未实装",
		},
		"block": {
			"mouse": "right",
			"ground_only": true,
			"front_damage_reduction": _r(GameConfig.BLOCK_DAMAGE_REDUCTION),
			"move_mult": _r(GameConfig.BLOCK_MOVE_MULT),
			"unblockable_sources": GameConfig.UNBLOCKABLE_SOURCES.duplicate(),
			"no_resource_cost": true,
			"no_attack_dodge_skill_while_blocking": true,
		},
		"block_value": {
			"max_pips": GameConfig.BLOCK_MAX_PIPS,
			"gain_per_success": 1,
			"multi_hit_interval": _r(GameConfig.BLOCK_PIP_INTERVAL),
			"decay_delay": _r(GameConfig.BLOCK_DECAY_DELAY),
			"decay_per_second": 1,
			"break_time": _r(GameConfig.BLOCK_BREAK_TIME),
			"break_locks": ["move", "attack", "block", "dodge", "skill"],
		},
		"parry": {
			"sources": ["大醉/醉生进入时 3 秒"],
			"damage_taken_mult": _r(GameConfig.PARRY_DAMAGE_TAKEN_MULT),
			"immune_control": true,
			"not_immune_to": ["规则报应", "失魂", "祟醒", "破防喘气"],
		},
		"stamina": {
			"max": _r(GameConfig.STAMINA_MAX),
			"cost_ground_dodge": _r(GameConfig.STAMINA_COST_GROUND_DODGE),
			"cost_air_dodge": _r(GameConfig.STAMINA_COST_AIR_DODGE),
			"cost_jump": _r(GameConfig.STAMINA_COST_JUMP),
			"cost_double_jump": _r(GameConfig.STAMINA_COST_DOUBLE_JUMP),
			"regen_delay": _r(GameConfig.STAMINA_REGEN_DELAY),
			"regen_combat": _r(GameConfig.STAMINA_REGEN_COMBAT),
			"regen_idle": _r(GameConfig.STAMINA_REGEN_IDLE),
			"insufficient": "动作不触发、不硬直、不打断格挡/技能前摇；体力条闪红 + 飘字 0.5 秒",
		},
		"height": {
			"layers_m": [GameConfig.HEIGHT_LAYER_0_Y, GameConfig.HEIGHT_LAYER_1_Y, GameConfig.HEIGHT_LAYER_2_Y],
			"bands_m": {
				"ground_melee": [0.0, 0.52],
				"slam": [0.0, 0.36],
				"low_sweep": [0.0, 0.88],
				"anti_air": [0.80, 1.80],
				"air_attack": [-0.36, 0.24],
			},
			"rule": "3D 距离与扇形 → 高度带 → 格挡/无敌帧/霸体 → 伤害；高度不通过不扣血、不触发格挡、不耗格挡值、不硬直",
			"verified_cases": [
				"千面假人封坛月砸 slam：房梁/高台玩家不扣血，地面玩家受击",
				"千面假人定则横扫 low_sweep：跳跃（相对高度 > 0.88）不扣血",
				"怒脸砸地 slam：跳离地面不扣血",
			],
		},
		"school_skills": school_skills,
		"skill3": {"key": "Ctrl", "implemented": false, "note": "占位，留空"},
		"talents_effective": ["力大无穷", "手快", "铁骨头", "血厚", "眼尖", "灵巧", "大酒量", "千杯不醉", "一醉方休", "醉打金枝"],
		"attributes_effective": ["生命", "灵力", "攻击", "防御", "速度", "暴击", "闪避"],
		"boss_tuning_note": "只调 GameConfig；加入格挡/体力/醉意/技能后仍以闪避/格挡/喝酒/压祟句可通关",
		"hy_exposed_fields": [
			"tipsy", "tipsy_tier", "tipsy_tier_name", "hidden_reveal_level",
			"stamina", "stamina_max", "stamina_ratio", "stamina_insufficient",
			"mp", "mp_max", "block_pips", "block_max", "block_break_timer",
			"blocking", "parry_timer", "drink_slot", "drink_timer", "drink_progress",
			"wine_lure_timer", "wine_counts", "skill_cd.q/e/ctrl", "skill_ready",
			"sword_qi", "attack_buff_timer", "dodge_buff_timer",
			"last_attack_event", "last_damage_event", "last_height_event", "last_tipsy_event",
			"boss_height_event", "school_id", "school_name",
		],
	}

static func _flow_v8() -> Dictionary:
	var wines: Array = []
	for w in GameConfig.WINES:
		wines.append({"slot": int(w["slot"]), "name": str(w["name"]), "count_only": true})
	var arena_entities: Array = [
		"BossArenaFloor", "BossArenaWallN", "BossArenaWallW", "BossArenaWallE",
		"BossArenaWallS1", "BossArenaWallS2", "BossArenaHouseN", "BossArenaHouseW",
		"BossArenaHouseE", "BossArenaPlatform", "BossArenaEave", "BossArenaGateL", "BossArenaGateR",
	]
	return {
		"version": "VSlice-3D-8",
		"map": {
			"size": [GameConfig.GROUND_SIZE_X, GameConfig.GROUND_SIZE_Z],
			"boundary": [GameConfig.BOUNDARY_X, GameConfig.BOUNDARY_Z],
			"scale": 2.0,
			"regions": Chapter1Config.REGIONS.duplicate(true),
		},
		"prologue": {
			"wake_spawn": _v3(PrologueConfig.WAKE_SPAWN_POS),
			"wake_spawn_yaw_deg": _r(PrologueConfig.WAKE_SPAWN_YAW_DEG),
			"wake_spawn_forward": [-sin(deg_to_rad(PrologueConfig.WAKE_SPAWN_YAW_DEG)), 0.0, -cos(deg_to_rad(PrologueConfig.WAKE_SPAWN_YAW_DEG))],
			"wake_exit": _v3(PrologueConfig.WAKE_EXIT_POS),
			"spawn_exit_distance": _r(PrologueConfig.WAKE_SPAWN_EXIT_DISTANCE),
			"wake_well_pos": _v3(PrologueConfig.WAKE_WELL_POS),
			"wake_well_collision_center": _v3(PrologueConfig.WAKE_WELL_POS + Vector3(0.0, GameConfig.WAKE_WELL_COLLISION_HEIGHT * 0.5, 0.0)),
			"wake_well_collision_radius": _r(GameConfig.WAKE_WELL_COLLISION_RADIUS),
			"wake_well_collision_height": _r(GameConfig.WAKE_WELL_COLLISION_HEIGHT),
			"wake_well_label_pos": _v3(PrologueConfig.WAKE_WELL_POS + Vector3(0.0, PrologueConfig.WAKE_WELL_LABEL_HEIGHT, 0.0) + PrologueConfig.WAKE_WELL_LABEL_OFFSET),
			"wake_spawn_well_capsule_clearance": _r(PrologueConfig.WAKE_SPAWN_POS.distance_to(PrologueConfig.WAKE_WELL_POS) - GameConfig.WAKE_WELL_COLLISION_RADIUS - GameConfig.WAKE_PLAYER_CAPSULE_RADIUS),
			"slow_move_mult": _r(GameConfig.PROLOGUE_WAKE_MOVE_MULT),
			"actions_locked_until_village": GameConfig.PROLOGUE_WAKE_LOCK_ACTIONS,
			"progressive_lines": PrologueConfig.WAKE_GUIDE_LINES.duplicate(true),
			"guide_only_before_binding": true,
			"memory_villager": {
				"pos": _v3(PrologueConfig.MEMORY_VILLAGER_POS),
				"radius": _r(PrologueConfig.MEMORY_VILLAGER_RADIUS),
				"prompt": PrologueConfig.MEMORY_VILLAGER_PROMPT,
				"title": PrologueConfig.MEMORY_VILLAGER_TITLE,
				"text": PrologueConfig.MEMORY_VILLAGER_TEXT,
				"lines": PrologueConfig.MEMORY_VILLAGER_TEXT.split("\n"),
				"hint": PrologueConfig.DIALOGUE_CONFIRM_HINT,
				"no_auto_popup": true,
				"input_locked_while_open": ["move", "attack", "dodge", "skills", "camera"],
				"esc_closes_without_advance": true,
				"confirm_advances_step": "memory_talked → village_step 0→1",
			},
			"binding_unlock": {
				"pos": _v3(GameConfig.POOL_POS),
				"lines": PrologueConfig.BIND_LINES.duplicate(),
				"done_text": PrologueConfig.BIND_DONE_TEXT,
				"pool_bound_field": "prologue.pool_bound",
				"binding_completed_field": "prologue.pool_bound && !prologue.binding_active",
				"post_binding": ["hud_stage=2", "system_panel(Tab)", "rulebook", "quickbar 1–4", "tipsy", "skills", "journal(M)", "codex", "exploration"],
			},
		},
		"hud_stage": {
			"stages": [
				{"stage": 0, "name": "未绑定：仅小引导与 F 提示", "shows": ["guide_label", "f_prompt"]},
				{"stage": 1, "name": "保留未使用（绑定直接进入 Stage2）", "shows": []},
				{"stage": 2, "name": "绑定后：基础+快捷栏/醉意/技能区+探索", "shows": ["hp", "mp", "stamina", "block_pips", "goal", "time", "wine_short", "tipsy_pointer", "skills_short", "default_locked_skill_icons", "map_exploration"]},
				{"stage": 3, "name": "主线行当/酿酒/入戏", "shows": ["duty_on_change", "recovery_on_change", "rule_hint"]},
				{"stage": 4, "name": "Boss/报应/祟醒", "shows": ["boss_bar", "retribution", "moon_hint", "reverse"]},
			],
			"mapping": "0 未绑定；2 绑定后立即；3 主线且行当/糟魂酿/入戏；4 Boss/暗记/失魂/祟醒",
			"dedup": {
				"wine": "combat.wine_counts 单一数据源；HUD 只短名+数量；详情在背包/图鉴",
				"skills": "GameConfig.SKILLS 单一数据源；未选流派显示默认锁定图标，确认后显示当前流派 Q/E 名+CD；详情在系统面板",
				"hp_mp_stamina_block": "HP 左上；MP/体力/格挡值只在右侧战斗面板",
				"exploration": "常驻条移除，迁入 M 地图",
			},
		},
		"system_panel": {
			"key": "Tab/B",
			"tabs": PrologueConfig.PANEL_TABS.duplicate(),
			"mouse_mode_required": "visible",
			"on_open": "Input.mouse_mode = MOUSE_MODE_VISIBLE; CameraRig.set_input_locked(true)",
			"on_close": "Input.mouse_mode = MOUSE_MODE_CAPTURED; 相机解锁并带 0.18s 恢复保护，避免鼠标甩镜",
			"close_keys": ["Esc", "Tab", "B", "关闭按钮"],
			"esc_no_pause_no_stage_advance": true,
			"real_data": {
				"属性境界": ["名字/性别/出身/外貌/选角进度", "实时生命/灵力/体力/攻击/暴击/闪避", "初始加点", "天赋", "当前流派 Q/E 技能与冷却", "行当/探索/规则/阶段"],
				"任务": ["当前序章阶段与目标", "序章①失忆村民 ②田埂假人 ③绑定/面板/选角", "第1章探索/规则/报应/守祠人"],
				"成就": "10 条真实里程碑（done true/false，无占位）",
				"图鉴": "8 个机制条目（报应暗记/失魂/祟醒/行当出戏/格挡渐衰/高度带/醉意与酒/流派技能，含实时数值）",
				"规矩": "R1-01..R1-04 收集/标注/报应状态；1–4 标注按钮；不标真假；R1-04 黄字",
			},
			"hy_fields": ["is_open", "tab_index", "tab_name", "tab_names", "selected_entry_index", "selected_rule_index", "selected_detail", "scroll_vertical", "scroll_max", "scrollable", "mouse_mode_required", "mouse_mode", "clickable", "data", "tabs_data", "current_tab_data"],
		},
		"dialogue": {
			"memory_villager": "Main.get_dialogue_hooks() / PrologueController.get_hooks().memory_dialogue_*",
			"fields": ["open", "source", "title", "text", "hint", "stage", "memory_stage", "memory_talked", "memory_text", "memory_lines", "controls_locked", "camera_input_locked", "mouse_mode", "mouse_mode_intended", "mouse_mode_required"],
		},
		"quickbar": {
			"wine_source": "combat.wine_counts",
			"quantity_only": true,
			"empty_slot_event": "CombatSystem.empty_slot_events",
			"wines": wines,
		},
		"tipsy": {
			"value_range": [0, GameConfig.TIPSINESS_MAX],
			"changing_field": "Main.tipsy_changing / Main.tipsy_direction",
			"hide_ticks_when_idle": true,
		},
		"retribution": {
			"fields": ["mark_layers", "mark_timer", "warn_stage", "lost_soul_active", "lost_soul_timer"],
			"default_visible_stage": 4,
			"codex_solution": "土地庙供酒消账；失魂时跑或扛；入戏压祟句/残酿技最多 2 格",
		},
		"recovery_duty": {
			"default_hidden": true,
			"show_on": ["变化", "入戏/出戏", "祟醒", "交互", "打开面板"],
		},
		"journal": {
			"key": "M",
			"pages": ["地图", "背包", "图鉴"],
			"map_2_5d": true,
			"auto_pathfinding": false,
			"backpack_same_source_as_quickbar": true,
			"codex_topics": ["报应暗记", "失魂", "祟醒", "行当出戏", "格挡渐衰", "高度带"],
		},
		"boss_arena": {
			"center": _v3(GameConfig.BOSS_ARENA_CENTER),
			"size": _v3(GameConfig.BOSS_ARENA_SIZE),
			"bounds_half": [GameConfig.BOSS_ARENA_BOUNDS_HALF.x, GameConfig.BOSS_ARENA_BOUNDS_HALF.y],
			"entry": _v3(GameConfig.BOSS_ARENA_ENTRY_POS),
			"platform": _v3(GameConfig.BOSS_PLATFORM_POS),
			"platform_size": _v3(GameConfig.BOSS_PLATFORM_SIZE),
			"eave": _v3(GameConfig.BOSS_EAVE_POS),
			"eave_size": _v3(GameConfig.BOSS_EAVE_SIZE),
			"roof": _v3(GameConfig.BOSS_ROOF_POS),
			"moon_fall": _v3(GameConfig.MOON_FALL_POS),
			"entity_ids": arena_entities,
			"seal_bar_zero_wins": true,
		},
		"monsters": {
			"hp_display": "约略档位（完好/受伤/将碎），不显示数字",
			"hp_tier_thresholds": [GameConfig.ENEMY_HP_TIER_MID, GameConfig.ENEMY_HP_TIER_FULL],
			"debug_numbers": GameConfig.ENEMY_HP_LABEL_DEBUG_NUMBERS,
			"activation": "普通怪靠近或受击唤醒；精英/Boss 必须 F/进区域，休眠完全无伤",
			"height_tags": {"field_dummy": "ground_melee", "lotus_ghost": "low_sweep", "straw_king": "slam", "skin_thief": "ground_melee", "mourner": "ground_melee"},
			"label_priority": "elite 100 / activated 60 / dormant 20",
			"fake_variants": "field_dummy fake_chance 0.45；straw_king 多段连摔；groom 突进；mourner 召唤；千面假人五脸",
		},
		"block": {
			"hold_decay_time": _r(GameConfig.BLOCK_HOLD_DECAY_TIME),
			"recover_time": _r(GameConfig.BLOCK_RECOVER_TIME),
			"rearm_delay": _r(GameConfig.BLOCK_REARM_DELAY),
			"damage_reduction_max": _r(GameConfig.BLOCK_DAMAGE_REDUCTION),
			"min_effect": _r(GameConfig.BLOCK_MIN_EFFECT),
			"forced_exit": "decay_exhausted_or_break_or_pause_requires_release_then_rearm",
			"feedback_event": "CombatSystem.last_block_event / HudController block_effect",
			"esc_releases": true,
		},
		"dodge": {
			"perfect_event": "PlayerController.perfect_dodge + CombatSystem.last_perfect_dodge",
			"window": _r(GameConfig.PERFECT_DODGE_WINDOW),
			"invuln": _r(GameConfig.DODGE_INVULN),
		},
		"skill_feedback": {
			"hitstop_skill": _r(GameConfig.HITSTOP_SKILL),
			"hitstop_crit": _r(GameConfig.HITSTOP_CRIT),
			"fields": ["last_hit_feedback", "last_attack_event", "last_damage_event"],
		},
		"names": {
			"presets": PrologueConfig.NAME_PRESETS.duplicate(),
			"gender_split": PrologueConfig.NAME_GENDER_SPLIT,
			"male_presets": PrologueConfig.MALE_NAME_PRESETS.duplicate(),
			"female_presets": PrologueConfig.FEMALE_NAME_PRESETS.duplicate(),
			"shared_list": false,
			"list_source": PrologueConfig.NAME_LIST_SOURCE,
			"source_file": PrologueConfig.NAME_SOURCE_FILE,
			"source_lines": PrologueConfig.NAME_SOURCE_LINES,
			"appendix_raw": PrologueConfig.NAME_APPENDIX_RAW,
			"rule_status": PrologueConfig.NAME_RULE_STATUS,
			"custom_enabled": PrologueConfig.NAME_CUSTOM_ENABLED,
			"random_enabled": PrologueConfig.NAME_RANDOM_ENABLED,
			"random_pool": [],
			"source": "作者最新名单：男 晏清/朗润/昭晖/景行/温叙，女 栖梧/归朴/安澜/灵均/望舒；不支持自命名",
		},
		"pause_settings_save": {
			"pause_items": ["继续游戏", "存档", "读档", "设置", "退出游戏", "回到标题界面"],
			"save_path": GameConfig.SAVE_PATH_RUN,
			"single_slot": true,
			"settings": ["主音量", "鼠标灵敏度", "窗口模式", "画质档位", "镜头晃动", "键位说明", "图鉴入口"],
			"title": ["开始游戏", "继续/读档", "设置", "退出游戏"],
			"callbacks": ["Main.save_run", "Main.load_run", "Main.return_to_title", "Main.cycle_window_mode", "Main.cycle_quality", "Main.cycle_camera_shake"],
			"active_load_only": true,
		},
		"temple_composite_ids": ["Hall", "Beam", "altar", "lamp", "paper", "blow_lamp", "seal_altar", "BossArenaHouseN", "BossArenaPlatform", "BossArenaEave"],
	}

static func _flow_restart() -> Dictionary:
	return {
		"key": "R",
		"behavior": "get_tree().call_deferred(\"reload_current_scene\")：删档并重建整个场景彻底重置（回序章开场/井边，重走绑定与选角；门禁/行当/复苏/压祟句/Boss/小假人/HUD），无 static 状态",
		"blocked_after": "FINISHED / DEAD 后禁交互，仅 R 重玩与 Esc 退出",
	}

static func _flow_ui_texts() -> Dictionary:
	return {
		"goals": {
			"start": GameConfig.GOAL_START,
			"notice": GameConfig.GOAL_NOTICE,
			"pool": GameConfig.GOAL_POOL,
			"pool_dig": GameConfig.GOAL_POOL_DIG,
			"prepare": GameConfig.GOAL_PREPARE,
			"fight": GameConfig.GOAL_FIGHT,
			"finished": GameConfig.GOAL_FINISHED,
		},
		"keys": GameConfig.KEYS_TEXT,
		"end_card": GameConfig.END_CARD_TEXT,
		"death": GameConfig.DEATH_TEXT,
		"dialogues": {
			"chen": {"title": GameConfig.DIALOGUE_CHEN_TITLE, "text": GameConfig.DIALOGUE_CHEN_TEXT},
			"notice": {"title": GameConfig.DIALOGUE_NOTICE_TITLE, "text": GameConfig.DIALOGUE_NOTICE_TEXT},
			"pool_view": {"title": GameConfig.DIALOGUE_POOL_VIEW_TITLE, "text": GameConfig.DIALOGUE_POOL_VIEW_TEXT},
			"pool_dig": {"title": GameConfig.DIALOGUE_POOL_DIG_TITLE, "text": GameConfig.DIALOGUE_POOL_DIG_TEXT},
			"blow_lamp": {"title": GameConfig.DIALOGUE_BLOW_LAMP_TITLE, "text": GameConfig.DIALOGUE_BLOW_LAMP_TEXT, "hint": GameConfig.DIALOGUE_BLOW_LAMP_HINT},
			"seal_altar": {"title": GameConfig.DIALOGUE_SEAL_ALTAR_TITLE, "text": GameConfig.DIALOGUE_SEAL_ALTAR_TEXT, "hint": GameConfig.DIALOGUE_SEAL_ALTAR_HINT},
		},
		"prompts": {
			"chen": GameConfig.PROMPT_CHEN,
			"notice": GameConfig.PROMPT_NOTICE,
			"pool_view": GameConfig.PROMPT_POOL_VIEW,
			"pool_dig": GameConfig.PROMPT_POOL_DIG,
			"altar": GameConfig.PROMPT_ALTAR,
			"lamp": GameConfig.PROMPT_LAMP,
			"paper": GameConfig.PROMPT_PAPER,
			"blow_lamp": GameConfig.PROMPT_BLOW_LAMP,
			"seal_altar": GameConfig.PROMPT_SEAL_ALTAR,
			"pressure_verse": GameConfig.PROMPT_PRESSURE_VERSE,
		},
		"toasts": {
			"broth_obtained": GameConfig.TOAST_BROTH_OBTAINED,
			"broth_needed": GameConfig.TOAST_BROTH_NEEDED,
			"need_chen": GameConfig.TOAST_NEED_CHEN,
			"need_notice": GameConfig.TOAST_NEED_NOTICE,
			"duty_none": GameConfig.TOAST_DUTY_NONE,
			"in_role": GameConfig.TOAST_IN_ROLE,
			"pressure_verse": GameConfig.TOAST_PRESSURE_VERSE,
			"frenzy_start": GameConfig.TOAST_FRENZY_START,
			"frenzy_end": GameConfig.TOAST_FRENZY_END,
			"taboo_out_role": GameConfig.TOAST_TABOO_OUT_ROLE,
			"taboo_no_pip": GameConfig.TOAST_TABOO_NO_PIP,
			"taboo_not_unlocked": GameConfig.TOAST_TABOO_NOT_UNLOCKED,
			"duty_in_role_done": GameConfig.TOAST_DUTY_IN_ROLE_DONE,
			"fight_start": GameConfig.TOAST_FIGHT_START,
			"phase2": GameConfig.TOAST_PHASE2,
			"phase3": GameConfig.TOAST_PHASE3,
			"offering_spawn": GameConfig.TOAST_OFFERING_SPAWN,
			"offering_healed": GameConfig.TOAST_OFFERING_HEALED,
			"reverse_applied": GameConfig.TOAST_REVERSE_APPLIED,
			"reverse_torn": GameConfig.TOAST_REVERSE_TORN,
			"reverse_timeout": GameConfig.TOAST_REVERSE_TIMEOUT,
			"moon_rising": GameConfig.TOAST_MOON_RISING,
			"moon_safe": GameConfig.TOAST_MOON_SAFE,
			"moon_graze": GameConfig.TOAST_MOON_GRAZE,
			"moon_hit": GameConfig.TOAST_MOON_HIT,
			"moon_output": GameConfig.TOAST_MOON_OUTPUT,
			"sealed": GameConfig.TOAST_SEALED,
		},
		"signals_main": ["game_phase_changed(new_phase)", "boss_fight_started()", "boss_sealed()", "duty_changed(done, total, in_role)", "recovery_changed(pips)", "frenzy_started()", "frenzy_ended()", "pressure_verse_used_signal()", "face_reverse_changed(active)"],
	}

static func _build_ue_notes() -> Dictionary:
	return {
		"purpose": "VSlice-3D-8 序章引导/失忆村民对话/绑定解锁/Tab 系统面板真实数据与鼠标/附录 A 共用预设名 + 第1章规则怪谈/延迟报应/土地庙/千面假人封坛",
		"hy_ui_fields": "Main.get_ui_hooks() / get_dialogue_hooks() / get_system_panel_hooks()：memory_dialogue{open,source,title,text,hint,stage,memory_stage,memory_talked,memory_text,memory_lines,controls_locked,camera_input_locked,mouse_mode,mouse_mode_intended,mouse_mode_required}、binding_completed、pool_bound、panel_demo_done、system_panel_open、system_panel_tab_index/name、system_panel{is_open,tab_index,tab_name,tab_names,selected_detail,scrollable,data,tabs_data,current_tab_data,mouse_mode_required}、mouse_mode、mouse_mode_intended、mouse_mode_required、camera_input_locked、hud_stage、wake_well、selection{selected_name,selected_gender,name_list_source,name_source_file,name_source_lines,name_appendix_raw,name_gender_rule_status}、applied_name、name_applied_ok、prologue{player_name,selected_name,selected_gender,applied_name,player_name_label,player_name_label_visible,name_applied_ok,name_applied_source,name_gender_rule_status}、names{gender_split,presets,male_presets:[],female_presets:[],shared_list,list_source,source_file,source_lines,appendix_raw,rule_status,random_pool,custom_enabled,random_enabled}、journal、combat{quickbar,tipsy_value,tipsy_tier,tipsy_tier_name,tipsy_changing,tipsy_direction,tipsy_change_seq,tipsy_change_source,tipsy_changed_by_empty,empty_slot_events,skills,skills_unlocked,skills_display,hud_quickbar_labels,hud_tipsy_label,hud_skill_labels,hud_*_visible,blocking,block_pips,block_effect,block_requires_release,block_exhausted,block_can_restart,block_stop_reason,block_rearm_remaining,block_decay{hold_decay_time,recover_time,rearm_delay,effect,remaining_decay,requires_release,exhausted,can_restart,stop_reason,rearm_remaining}、hud_bars{block_section_visible,block_label_visible,block_pips_visible,shield_bg_visible,decay_bar_visible,decay_bar_width,decay_bar_bounds,extra_long_bar_visible,lt_bg_rect,lt_bg_height,tipsy_bar_bg_visible,tipsy_bar_fill_visible,gourd_fill_visible,tipsy_ticks_visible,tipsy_pointer_visible,empty_x_visible}}",
		"hy_wake_fields": "PrologueController.get_hooks() / get_wake_well_info() / Main.get_ui_hooks().wake_well：wake_spawn_pos、wake_spawn_yaw_deg、wake_spawn_forward、wake_well_pos、wake_well_collision_center、wake_well_collision_radius、wake_well_collision_height、wake_well_label_pos、wake_spawn_well_clearance、wake_well{well_pos,collision_center,collision_radius,collision_height,collision_shape,collision_layer,visual_center,visual_radius_top,visual_radius_bottom,visual_height,spawn_pos,spawn_yaw_deg,spawn_forward,spawn_well_center_distance,spawn_well_edge_clearance,spawn_well_capsule_clearance,spawn_well_clearance_min,spawn_well_clearance_max,label_pos,path_avoid_point}；F10 layout.json 位于 flow.prologue.wake / flow.v8.prologue / config.prologue",
		"presentation_out_of_scope": "复杂视觉排版/新美术由 Hy 接手；本白盒仅保证功能可用、文案正确、字段可读、1280×720 不重叠",
		"telegraph": "telegraph_kind ∈ {none, lane, circle, sector, summon, moon}；lane 的 center 为线段中点、length 为全长、radius 为半宽、dir 为单位方向；circle/sector/summon 用 center+radius+dir（sector 另读 windup_arc_cos）；moon 的 center 为月光带中心、length=BEAM_SIZE.x、radius=BEAM_SIZE.z/2、dir=+X。telegraph 仅用于提示，真实判定按 flow.boss 中各招规则",
		"hy_fields": "BossEnemy 可读字段：boss_state、phase、face_index/face_id/face_label、hp/max_hp、seal_max/seal_hp/seal_ratio、windup_*、flash_timer/flash_total、moon_phase/moon_rising/moon_windup_left/moon_progress/moon_slam_count、locked/face_lock_timer/face_lock_total、face_reverse_active/face_reverse_timer/reverse_mash_count/reverse_mash_required、offering_minions[{node,position,hp,progress}]、summon_minions、telegraph_*",
		"hy_main_fields": "Main 可读字段：phase、chen_talked、notice_read、pool_checked、recovered_broth_obtained、duty_unlocked、duty_round、duty_tasks_done、duty_task_flags、in_role、in_role_trigger_count、recovery_pips、taboo_settle_count、taboo_pip_gain_count、tipsiness、frenzy_active、frenzy_timer、frenzy_total、frenzy_auto_walked_to_lamp、frenzy_blow_played、pressure_verse_unlocked、pressure_verse_used、f_press_consumed、last_hit_target、time_phase、rulebook_open、rule_system、rulebook、lost_soul_enemies",
		"hy_rule_fields": "rule_system: rules、last_violated_rule_id、last_violation_feedback_timer、violation_flash_rule_id、violation_count、mark_layers、mark_rule_id、mark_timer、mark_total、mark_pip2_halved、mark_compressed_count、warn_stage、warn_stage1/2/3_active、warn_anomaly_played、lost_soul_active、lost_soul_timer、lost_soul_total、lost_soul_spawn_specs、temple_clear_count、temple_last_result、narrator_line、narrator_tag、narrator_line_timer；rulebook: is_open、selected_index、yellow_rule_ids、flash_rule_id、flash_timer；HUD: retrib_edge_*、tipsy_label、retrib_label、rule_status_label、day_night_label、narrator_label",
		"difficulty": "默认普通难度（DIFFICULTY_MODE=\"normal\"）；PRESET_NORMAL 与默认常量逐项一致；PRESET_PRACTICE 与 PRACTICE_* 为练习/宽松参数（不做 UI 切换）；Boss 运行时读取默认常量，切换练习需改 GameConfig 默认值或按 PRESET_PRACTICE 覆写",
		"reuse": "碰撞层：LAYER_WORLD=1、LAYER_PLAYER=2、LAYER_CAM_BLOCK=4；地面/房梁/祠堂为 CAM_BLOCK_LAYER=5（镜头避让），四面矮墙为 LAYER_WORLD=1（不顶镜头）；交互道具/规则试探点/土地庙/更鼓/失魂刷怪均无碰撞层（无 body_entered）",
		"props": "全部为程序化白盒（BoxMesh/CapsuleMesh/CylinderMesh + StandardMaterial3D），无外部素材、无 autoload、无 Godot3 节点",
	}

static func _faces_info() -> Array:
	var out: Array = []
	var ids: Array[String] = GameConfig.BOSS_FACE_IDS
	var labels: Array[String] = GameConfig.BOSS_FACE_LABELS
	var colors: Array[Color] = GameConfig.BOSS_FACE_COLORS
	var wtypes: Array = ["XI_POUNCE", "NU_SLAM", "AI_WAVE", "JU_SHOCK", "XIAO_SUMMON"]
	var windups: Array = [GameConfig.XI_WINDUP, GameConfig.NU_WINDUP, GameConfig.AI_WINDUP, GameConfig.JU_WINDUP, GameConfig.XIAO_WINDUP]
	var dmgs: Array = [GameConfig.XI_DAMAGE, GameConfig.NU_DAMAGE, GameConfig.AI_DAMAGE, GameConfig.JU_DAMAGE, 0]
	var recovers: Array = [GameConfig.XI_RECOVER, GameConfig.NU_RECOVER, GameConfig.AI_RECOVER, GameConfig.JU_RECOVER, GameConfig.XIAO_RECOVER]
	var notes: Array = [
		"喜·扑咬：锁定朝向玩家方向，直线突进 5.0m（0.30s），命中=玩家到突进线段 XZ 距离 ≤0.95 且 |dy|≤1.5，击退；source=\"xi\"",
		"怒·砸地：锁定玩家当时 XZ 为圆心，前摇结束对半径 3.2m 内玩家造成伤害（仅 XZ）；source=\"nu\"",
		"哀·哭波：锁定朝向玩家方向，前方扇形：XZ 距离 ≤5.5 且 夹角 dot≥0.10 且 |dy|≤1.5；source=\"ai\"",
		"惧·震慑：自身为圆心，前摇结束对半径 2.8m 内玩家造成伤害（仅 XZ）；source=\"ju\"",
		"笑·叫人：释放时召唤 1 只小假人（同屏上限 2；慢速追玩家，前摇 0.55s 近战 1.4m）；无直接伤害",
	]
	for i in range(ids.size()):
		out.append({
			"index": i,
			"id": ids[i],
			"label": labels[i],
			"color": _color(colors[i]),
			"windup_type": wtypes[i],
			"windup": _r(float(windups[i])),
			"damage": int(dmgs[i]),
			"recover": _r(float(recovers[i])),
			"notes": notes[i],
		})
	return out

static func _box_entity(id: String, type: String, position: Vector3, size: Vector3, rotation_deg: Vector3, color: Color, interact_radius: float, collision_layer: int, collision_mask: int, notes: String, extras: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {
		"id": id,
		"type": type,
		"shape": "box",
		"position": _v3(position),
		"size": _v3(size),
		"radius": 0.0,
		"rotation_deg": _v3(rotation_deg),
		"color": _color(color),
		"interact_radius": _r(interact_radius),
		"collision_layer": collision_layer,
		"collision_mask": collision_mask,
		"notes": notes,
	}
	for k in extras.keys():
		d[k] = extras[k]
	return d

static func _capsule_entity(id: String, type: String, position: Vector3, radius: float, height: float, interact_radius: float, color: Color, collision_layer: int, notes: String, extras: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {
		"id": id,
		"type": type,
		"shape": "capsule",
		"pivot": "ground",
		"position": _v3(position),
		"size": [0.0, _r(height), 0.0],
		"radius": _r(radius),
		"height": _r(height),
		"rotation_deg": [0.0, 0.0, 0.0],
		"color": _color(color),
		"interact_radius": _r(interact_radius),
		"collision_layer": collision_layer,
		"collision_mask": 0,
		"notes": notes,
	}
	for k in extras.keys():
		d[k] = extras[k]
	return d

static func _r(value: float) -> float:
	return snappedf(value, 0.0001)

static func _v3(value: Vector3) -> Array:
	return [_r(value.x), _r(value.y), _r(value.z)]

static func _v3_array(values: Array) -> Array:
	var out: Array = []
	for v in values:
		out.append(_v3(v))
	return out

static func _color(value: Color) -> Array:
	return [_r(value.r), _r(value.g), _r(value.b), _r(value.a)]

static func _color_array(values: Array) -> Array:
	var out: Array = []
	for c in values:
		out.append(_color(c))
	return out

static func _json_safe(value: Variant) -> Variant:
	if value is Vector3:
		return _v3(value)
	if value is Vector2:
		return [_r(value.x), _r(value.y)]
	if value is Color:
		return _color(value)
	if value is Array:
		var out_arr: Array = []
		for item in value:
			out_arr.append(_json_safe(item))
		return out_arr
	if value is Dictionary:
		var out_dict: Dictionary = {}
		for k in value.keys():
			out_dict[str(k)] = _json_safe(value[k])
		return out_dict
	if value is float:
		return _r(value)
	return value

static func _preset_dict(preset: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in preset.keys():
		var v = preset[k]
		if v is Vector3:
			out[str(k)] = _v3(v)
		elif v is float:
			out[str(k)] = _r(v)
		else:
			out[str(k)] = v
	return out
