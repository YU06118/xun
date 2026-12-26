extends SceneTree

const MAIN_SCENE := preload("res://scenes/vslice3d_ch1_slice.tscn")
const GameConfig := preload("res://scripts/GameConfig.gd")
const Chapter1Config := preload("res://scripts/Chapter1Config.gd")
const PrologueConfig := preload("res://scripts/PrologueConfig.gd")
const Chapter1Props := preload("res://scripts/Chapter1Props.gd")
const WhiteboxExporter := preload("res://scripts/WhiteboxExporter.gd")
const PrologueSave := preload("res://scripts/PrologueSave.gd")

var main: Node3D = null
var checks: int = 0
var fails: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(label: String, cond: bool) -> void:
	checks += 1
	if cond:
		print("  OK  ", label)
	else:
		fails.append(label)
		print("  FAIL", label)

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
		await process_frame

func _body_has_shape(body: Node) -> bool:
	for c in body.get_children():
		if c is CollisionShape3D and c.shape != null:
			return true
	return false

func _has_collision_shape(root: Node) -> bool:
	for c in root.get_children():
		if c is StaticBody3D:
			for cc in c.get_children():
				if cc is CollisionShape3D and cc.shape != null:
					return true
	return false

func _prop_root(id: String) -> Node:
	if main.chapter1 != null and main.chapter1._props.has(id):
		return main.chapter1._props[id]
	if main._interact_props.has(id):
		return main._interact_props[id]
	return null

func _blocked(center: Vector3, offset: Vector3, motion: Vector3) -> bool:
	return main.player.test_move(Transform3D(Basis.IDENTITY, center + offset), motion)

func _run() -> void:
	PrologueSave.clear()
	print("=== VSlice-3D-8 白盒地基补丁验收 ===")
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	await _frames(3)

	print("--- 1 缩图与坐标回收 ---")
	_check("主场地 64×44", is_equal_approx(GameConfig.GROUND_SIZE_X, 64.0) and is_equal_approx(GameConfig.GROUND_SIZE_Z, 44.0))
	_check("边界 30.4×20.4", is_equal_approx(GameConfig.BOUNDARY_X, 30.4) and is_equal_approx(GameConfig.BOUNDARY_Z, 20.4))
	_check("高度测试台已退役（无 HeightLayer1/2 节点）", main.get_node_or_null("HeightLayer1") == null and main.get_node_or_null("HeightLayer2") == null and GameConfig.HEIGHT_LAYER_TEST_RETIRED)
	_check("隐藏占位物保留 3 个", main._hidden_props.size() == 3)
	_check("老槐树 / 枯井 / 后山小径 / 晒谷场 / 酒糟池坐标回收", Chapter1Config.OLD_TREE_POS.distance_to(Vector3(-26.5, 0.0, 12.5)) < 0.01 and Chapter1Config.WELL_POS.distance_to(Vector3(25.0, 0.0, 9.0)) < 0.01 and Chapter1Config.BACK_PATH_POS.distance_to(Vector3(-25.5, 0.0, -16.0)) < 0.01 and Chapter1Config.YARD_POS.distance_to(Vector3(10.0, 0.0, 0.5)) < 0.01 and GameConfig.POOL_POS.distance_to(Vector3(-22.0, 0.0, -5.5)) < 0.01)
	_check("井边序章 WAKE_* 坐标保持独立", is_equal_approx(PrologueConfig.WAKE_CENTER.x, 60.0) and is_equal_approx(PrologueConfig.WAKE_CENTER.z, 60.0) and is_equal_approx(PrologueConfig.WAKE_WELL_POS.z, 65.6))

	print("--- 2 物件数据化与碰撞 ---")
	var table_total: int = Chapter1Props.PROPS.size()
	var all_roots: bool = true
	var all_collision: bool = true
	var missing_ids: String = ""
	for p in Chapter1Props.PROPS:
		var pid: String = str(p["id"])
		var root: Node = _prop_root(pid)
		if root == null:
			all_roots = false
			missing_ids += pid + ","
			continue
		if not _has_collision_shape(root):
			all_collision = false
			missing_ids += pid + "(no_col),"
	_check("配置表全部物件已生成（%d 项）" % table_total, all_roots and table_total >= 33)
	_check("配置表全部物件带 StaticBody3D + CollisionShape3D", all_collision)
	_check("配置表 20 个美术接口字段完整", Chapter1Props.PROP_FIELDS.size() == 20 and Chapter1Props.PROP_FIELDS.has("future_model_path") and Chapter1Props.PROP_FIELDS.has("collision_layer") and Chapter1Props.PROP_FIELDS.has("verify_kind"))
	var future_empty: bool = true
	for p in Chapter1Props.PROPS:
		if str(p.get("future_model_path", "")) != "":
			future_empty = false
	_check("未来模型路径全部留空占位", future_empty)
	_check("告示牌 / 供桌 / 长明灯 / 红纸人 / 封坛台 / 土地庙 / 更鼓 / 规则试探点带碰撞", _has_collision_shape(_prop_root("notice")) and _has_collision_shape(_prop_root("altar")) and _has_collision_shape(_prop_root("lamp")) and _has_collision_shape(_prop_root("paper")) and _has_collision_shape(_prop_root("seal_altar")) and _has_collision_shape(_prop_root("temple")) and _has_collision_shape(_prop_root("bell")) and _has_collision_shape(_prop_root("villager")) and _has_collision_shape(_prop_root("fake")) and _has_collision_shape(_prop_root("offering")))
	_check("陈老栓 / 失忆村民 / 村内 NPC 带碰撞", _has_collision_shape(_prop_root("chen")) and _has_collision_shape(_prop_root("memory_villager")) and _has_collision_shape(main.chapter1._npc_bodies["baiwu"]) and _has_collision_shape(main.chapter1._npc_bodies["qingyang"]) and _has_collision_shape(main.chapter1._npc_bodies["laozhou"]) and _has_collision_shape(main.chapter1._npc_bodies["ashou"]))
	_check("玩家走向老槐树被挡住", _blocked(Chapter1Config.OLD_TREE_POS, Vector3(1.8, 0.0, 0.0), Vector3(-1.4, 0.0, 0.0)))
	_check("玩家走向告示牌被挡住", _blocked(GameConfig.NOTICE_POS, Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -0.8)))
	_check("玩家走向土地庙被挡住", _blocked(GameConfig.LAND_TEMPLE_POS, Vector3(1.8, 0.0, 0.0), Vector3(-1.1, 0.0, 0.0)))
	_check("玩家走向供桌被挡住", _blocked(GameConfig.ALTAR_POS, Vector3(0.0, 0.0, 1.4), Vector3(0.0, 0.0, -1.1)))
	_check("玩家走向枯井井台被挡住", _blocked(Chapter1Config.WELL_POS, Vector3(0.0, 0.0, 1.8), Vector3(0.0, 0.0, -1.2)))

	print("--- 3 树桩 5 处与老槐树 ---")
	var stumps: Array = Chapter1Props.stumps()
	_check("树桩配置 5 处", stumps.size() == 5)
	var stumps_ok: bool = true
	var stump_positions: Array[Vector3] = []
	for s in stumps:
		var sid: String = str(s["id"])
		var cfg: Dictionary = Chapter1Props.get_prop(sid)
		var root: Node3D = _prop_root(sid)
		if root == null:
			stumps_ok = false
			continue
		stump_positions.append(cfg["pos"])
		var mesh_ok: bool = false
		var col_ok: bool = false
		for c in root.get_children():
			if c is MeshInstance3D and c.mesh is CylinderMesh:
				var cm: CylinderMesh = c.mesh
				mesh_ok = cm.radial_segments == 10 and is_equal_approx(cm.height, float(cfg["height"])) and is_equal_approx(cm.top_radius, float(cfg["model_radius"]))
			if c is StaticBody3D:
				for cc in c.get_children():
					if cc is CollisionShape3D and cc.shape is CylinderShape3D:
						var cs: CylinderShape3D = cc.shape
						col_ok = is_equal_approx(cs.radius, float(cfg["model_radius"]) * 0.85) and is_equal_approx(cs.height, float(cfg["height"])) and c.collision_layer == GameConfig.LAYER_WORLD
		if not (mesh_ok and col_ok):
			stumps_ok = false
	_check("树桩 5 处均为 CylinderMesh 10 边 + CylinderShape 半径=模型半径×0.85 + 世界层碰撞", stumps_ok)
	var stump_size_ok: bool = true
	for s in stumps:
		var h: float = float(s["height"])
		var d: float = float(s["model_diameter"])
		if h < 0.55 or h > 0.70 or d < 0.60 or d > 0.80 or not bool(s["standable"]):
			stump_size_ok = false
	_check("树桩规格高 0.55~0.70m / 直径 0.60~0.80m / 可站立", stump_size_ok)
	var min_stump_dist: float = 99.0
	for i in range(stump_positions.size()):
		for j in range(i + 1, stump_positions.size()):
			min_stump_dist = minf(min_stump_dist, stump_positions[i].distance_to(stump_positions[j]))
	_check("树桩 5 处坐标互不堆叠", stump_positions.size() == 5 and min_stump_dist > 1.5)
	_check("树桩位于池边 2 / 老槐树下 1 / 晒谷场边 1 / 后山小径口 1", Chapter1Props.get_prop("stump_pool_large")["pos"].distance_to(Vector3(-17.8, 0.0, -2.6)) < 0.01 and Chapter1Props.get_prop("stump_pool_small")["pos"].distance_to(Vector3(-24.4, 0.0, -1.0)) < 0.01 and Chapter1Props.get_prop("stump_old_tree")["pos"].distance_to(Vector3(-24.8, 0.0, 10.8)) < 0.01 and Chapter1Props.get_prop("stump_yard")["pos"].distance_to(Vector3(13.8, 0.0, 0.5)) < 0.01 and Chapter1Props.get_prop("stump_back_path")["pos"].distance_to(Vector3(-22.8, 0.0, -15.3)) < 0.01)
	_check("玩家走向树桩被挡住", _blocked(Chapter1Props.get_prop("stump_pool_large")["pos"], Vector3(1.2, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)))
	var tree_root: Node3D = _prop_root("old_tree")
	var tree_cyl_ok: bool = false
	var tree_col_ok: bool = false
	if tree_root != null:
		for c in tree_root.get_children():
			if c is MeshInstance3D and c.mesh is CylinderMesh:
				var tcm: CylinderMesh = c.mesh
				tree_cyl_ok = is_equal_approx(tcm.height, 5.0) and is_equal_approx(tcm.bottom_radius, 0.62) and is_equal_approx(tcm.top_radius, 0.42) and tcm.radial_segments >= 10
			if c is StaticBody3D:
				tree_col_ok = c.collision_layer == GameConfig.CAM_BLOCK_LAYER
				for cc in c.get_children():
					if cc is CollisionShape3D and cc.shape is CylinderShape3D:
						tree_col_ok = tree_col_ok and is_equal_approx(cc.shape.radius, 0.55) and is_equal_approx(cc.shape.height, 5.0)
	_check("老槐树圆柱树干高 5m + CylinderShape 碰撞 + CAM_BLOCK 层", tree_cyl_ok and tree_col_ok)

	print("--- 4 五件验证件占位接口 ---")
	_check("五件验证件槽 5 个", Chapter1Props.FIVE_VERIFY_SLOTS.size() == 5)
	var slot_names: Array[String] = []
	for s in Chapter1Props.FIVE_VERIFY_SLOTS:
		slot_names.append(str(s["slot"]))
	_check("槽位 = 灯笼/告示牌/稻草人/树桩/地面分区", slot_names.has("lantern") and slot_names.has("signboard") and slot_names.has("scarecrow") and slot_names.has("stump") and slot_names.has("ground_zone"))
	var lanterns: Array = Chapter1Props.lanterns()
	var real_lanterns: int = 0
	var fake_lanterns: int = 0
	for l in lanterns:
		if str(l.get("light_mode", "")) == "real":
			real_lanterns += 1
		else:
			fake_lanterns += 1
	_check("灯笼 5 盏：3 真光 + 2 假光", lanterns.size() == 5 and real_lanterns == 3 and fake_lanterns == 2)
	_check("告示牌复用 notice（verify_kind=signboard）", str(Chapter1Props.get_prop("notice")["verify_kind"]) == "signboard")
	_check("稻草人 2 个带碰撞", _has_collision_shape(_prop_root("verify_scarecrow_yard")) and _has_collision_shape(_prop_root("verify_scarecrow_road")))

	print("--- 5 酒糟池下沉与石沿 ---")
	var pool_shell: Node3D = main.get_node_or_null("PoolShell")
	var rim_count: int = 0
	var rim_col_ok: bool = true
	if pool_shell != null:
		for c in pool_shell.get_children():
			if c is StaticBody3D and str(c.name).begins_with("PoolRimSegment_"):
				rim_count += 1
				if c.collision_layer != GameConfig.LAYER_WORLD or not _body_has_shape(c):
					rim_col_ok = false
	_check("八边形石沿 8 段带可站碰撞", rim_count == 8 and rim_col_ok)
	var surface: MeshInstance3D = pool_shell.get_node_or_null("PoolSurface") if pool_shell != null else null
	var surface_top_y: float = surface.global_position.y + 0.02 if surface != null else 99.0
	_check("池面低于地面约 0.35m（池面 y≈-0.35）", surface != null and absf(surface_top_y - (-0.35)) < 0.02)
	_check("池面独立材质槽 pool_surface + 琥珀 emission", surface != null and str(surface.get_meta("material_slot", "")) == "pool_surface" and main._pool_surface_mat != null and main._pool_surface_mat.emission_enabled)
	_check("池光脉动节点 PoolAmberGlow 保留", main._pool_glow != null and str(main._pool_glow.name) == "PoolAmberGlow")
	_check("玩家走向池沿被挡住（不能穿进池体）", _blocked(GameConfig.POOL_POS, Vector3(0.0, 0.0, 3.0), Vector3(0.0, 0.0, -1.5)))
	_check("地面视觉在池周围留洞", main.get_node("Ground").get_child_count() == 5 and main.get_node("Ground").get_child(1) is MeshInstance3D)

	print("--- 6 祠堂空壳与相机阻挡层 ---")
	var hall_root: Node3D = main.get_node_or_null("Hall")
	var shell_count: int = 0
	var shell_cam_ok: bool = true
	if hall_root != null:
		for c in hall_root.get_children():
			if c is StaticBody3D and str(c.name).begins_with("hall_shell_"):
				shell_count += 1
				if c.collision_layer != GameConfig.CAM_BLOCK_LAYER:
					shell_cam_ok = false
	_check("祠堂拆为 8 个空壳碰撞体（5 墙 + 屋顶 + 2 屋檐），全部 CAM_BLOCK 层", shell_count == 8 and shell_cam_ok)
	_check("祠堂室内中空且无实心 Hall 盒", hall_root != null and hall_root.get_node_or_null("hall_shell_north") != null and hall_root.get_node_or_null("hall_shell_south_w") != null and hall_root.get_node_or_null("hall_shell_south_e") != null)
	_check("南门洞宽 6.4m（x 10.8~17.2）+ 中轴无墙挡", is_equal_approx(Chapter1Props.HALL_DOOR_WIDTH, 6.4) and is_equal_approx(Chapter1Props.HALL_DOOR_GAP_MIN_X, 10.8) and is_equal_approx(Chapter1Props.HALL_DOOR_GAP_MAX_X, 17.2) and not _blocked(Vector3(14.0, 0.0, -9.0), Vector3.ZERO, Vector3(0.0, 0.0, -2.6)))
	_check("祭坛/长明灯/红纸人/吹灯点/封坛台均在祠堂室内或门内", GameConfig.ALTAR_POS.x > 0.6 and GameConfig.ALTAR_POS.x < 27.4 and GameConfig.ALTAR_POS.z < -11.6 and GameConfig.LAMP_POS.z < -11.6 and GameConfig.PAPER_FIGURE_POS.z < -11.6 and GameConfig.BLOW_LAMP_POS.z < -11.6 and GameConfig.SEAL_ALTAR_POS.z < -11.6)
	_check("玩家走向祠堂南墙被挡住", _blocked(Vector3(5.0, 0.0, -9.5), Vector3.ZERO, Vector3(0.0, 0.0, -2.0)))
	_check("相机 far 收到 120m", is_equal_approx(main.camera_rig.camera().far, 120.0))
	main.prologue.debug_skip_to_mainline(false)
	await _frames(2)
	var rig = main.camera_rig
	main.player.global_position = Vector3(14.0, 0.0, -15.5)
	main.player.velocity = Vector3.ZERO
	rig._follow_pos = main.player.global_position + Vector3(0.0, GameConfig.CAM_HEIGHT_OFFSET, 0.0)
	rig.yaw = 180.0
	rig.pitch_deg = 15.0
	await _frames(10)
	var cam_north: Camera3D = rig.camera()
	_check("祠堂内相机朝北被 SpringArm 挡住，不穿北墙", rig._spring.get_hit_length() < rig.distance - 0.3 and cam_north.global_position.z > -18.4)
	main.player.global_position = Vector3(5.0, 0.0, -13.2)
	main.player.velocity = Vector3.ZERO
	rig._follow_pos = main.player.global_position + Vector3(0.0, GameConfig.CAM_HEIGHT_OFFSET, 0.0)
	rig.yaw = 0.0
	rig.pitch_deg = 15.0
	await _frames(10)
	var cam_south: Camera3D = rig.camera()
	_check("祠堂内相机朝南被 SpringArm 挡住，不穿南墙", rig._spring.get_hit_length() < rig.distance - 0.3 and cam_south.global_position.z < -11.55)

	print("--- 7 土路 / 边界伪装 / 地标 / 密度 ---")
	var roads: Node3D = main.get_node_or_null("Roads")
	var road_seg_count: int = 0
	var road_has_collision: bool = false
	if roads != null:
		for road in roads.get_children():
			for seg in road.get_children():
				if seg is StaticBody3D:
					road_has_collision = true
				if seg is MeshInstance3D:
					road_seg_count += 1
	_check("贴地土路 5 条共 30 段、无碰撞纯视觉", roads != null and roads.get_child_count() == 5 and road_seg_count == 30 and not road_has_collision)
	_check("主路连接出生点→老槐树→告示牌→晒谷场→祠堂门", Chapter1Props.ROADS[0]["id"] == "road_main" and Chapter1Props.ROADS[1]["id"] == "road_yard_hall" and (Chapter1Props.ROADS[1]["points"] as Array)[(Chapter1Props.ROADS[1]["points"] as Array).size() - 1] == Vector2(14.0, -10.2))
	var boundary: Node3D = main.get_node_or_null("BoundaryDisguise")
	var boundary_seg_count: int = 0
	var boundary_colliders: int = 0
	var boundary_collider_heights_ok: bool = true
	var boundary_alpha_ok: bool = false
	if boundary != null:
		for side in boundary.get_children():
			for c in side.get_children():
				if c is StaticBody3D:
					boundary_colliders += 1
					for cc in c.get_children():
						if cc is CollisionShape3D and cc.shape is BoxShape3D:
							if not is_equal_approx(cc.shape.size.y, 3.0):
								boundary_collider_heights_ok = false
				if c is MeshInstance3D:
					boundary_seg_count += 1
					if str(side.name) == "Boundary_south" and c.material_override is StandardMaterial3D:
						boundary_alpha_ok = c.material_override.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
	_check("边界伪装 4 侧 51 视觉段 + 4 道 3m 连续碰撞墙", boundary != null and boundary_seg_count == 51 and boundary_colliders == 4 and boundary_collider_heights_ok)
	_check("南雾墙半透明；西竹篱/北田埂/东断墙风格独立", boundary_alpha_ok and Chapter1Props.BOUNDARY_DISGUISE[0]["style"] == "bamboo_fence" and Chapter1Props.BOUNDARY_DISGUISE[1]["style"] == "field_ridge" and Chapter1Props.BOUNDARY_DISGUISE[2]["style"] == "broken_wall" and Chapter1Props.BOUNDARY_DISGUISE[3]["style"] == "fog_wall")
	_check("玩家撞边界碰撞墙被挡住", _blocked(Vector3(-31.0, 0.0, 0.0), Vector3.ZERO, Vector3(-2.0, 0.0, 0.0)))
	_check("地标清单含老槐树/祠堂屋顶/土地庙红光/酒糟池琥珀光 + 任一点可见 2 地标约束", Chapter1Props.LANDMARKS.size() == 4 and int(Chapter1Props.LANDMARKS[0]["min_visible_any_pos"]) == 2 and int(Chapter1Props.LANDMARKS[1]["min_visible_any_pos"]) == 2 and int(Chapter1Props.LANDMARKS[2]["min_visible_any_pos"]) == 2 and int(Chapter1Props.LANDMARKS[3]["min_visible_any_pos"]) == 2)
	_check("老槐树地标高度 5m / 祠堂顶 3.6m", is_equal_approx(float(Chapter1Props.LANDMARKS[0]["height"]), 5.0) and is_equal_approx(float(Chapter1Props.LANDMARKS[1]["height"]), 3.6))
	_check("草垛高度并入点：一层 0.56m / 双层 1.12m", is_equal_approx(float(Chapter1Props.get_prop("haystack_yard_low")["top_y"]), 0.56) and is_equal_approx(float(Chapter1Props.get_prop("haystack_yard_high")["top_y"]), 1.12))
	_check("玩家走向高草垛被挡住", _blocked(Chapter1Props.get_prop("haystack_yard_high")["pos"], Vector3(1.6, 0.0, 0.0), Vector3(-1.2, 0.0, 0.0)))
	_check("屋檐高度并入点 2.0m / 枯井井台 0.56m / 池沿 0.56m", is_equal_approx(float(Chapter1Props.HALL_SHELL[6]["top_y"]), 2.0) and is_equal_approx(float(Chapter1Props.get_prop("well")["top_y"]), 0.56) and is_equal_approx(Chapter1Props.POOL_RIM_HEIGHT, 0.56))

	print("--- 8 光照 / 雾 / glow / 昼夜 / 真光源预算 ---")
	var env: Environment = main._env
	_check("深度雾开启 18m→55m", env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH and is_equal_approx(env.fog_depth_begin, 18.0) and is_equal_approx(env.fog_depth_end, 55.0))
	_check("低强度 glow 开启", env.glow_enabled and is_equal_approx(env.glow_intensity, GameConfig.GLOW_INTENSITY) and is_equal_approx(env.glow_strength, GameConfig.GLOW_STRENGTH) and is_equal_approx(env.glow_hdr_threshold, GameConfig.GLOW_HDR_THRESHOLD))
	_check("主图真 OmniLight 5 盏（预算 ≤5）", main._real_lights.size() == 5 and main._real_lights.size() <= GameConfig.MAIN_REAL_OMNI_LIGHT_BUDGET)
	var light_names: Array[String] = []
	for l in main._real_lights:
		light_names.append(str(l.name))
	_check("真光源覆盖池/土地庙/祠堂门/晒谷场/村口", light_names.has("PoolAmberGlow") and light_names.has("TempleRedLight") and light_names.has("HallDoorLight") and light_names.has("YardWarmLight") and light_names.has("VillageGateLight"))
	var cellar_light: Node = main.chapter1.get_node_or_null("Ch1_Cellar/CellarRedLight")
	_check("酒窖红色 OmniLight 独立隔离（总真光 ≤6）", cellar_light != null and cellar_light is OmniLight3D and str(cellar_light.get_meta("isolated_zone", "")) == "cellar" and main._real_lights.size() + 1 <= GameConfig.MAX_REAL_OMNI_LIGHTS)
	_check("主光带阴影且阴影距离 40m", main._sun_light.shadow_enabled and is_equal_approx(main._sun_light.directional_shadow_max_distance, 40.0))
	var toggled_night: bool = main._do_toggle_time_phase(false)
	_check("夜场：背景/雾同色、冷环境光压低、月光低角度、阴影 40m", toggled_night and env.background_color.is_equal_approx(GameConfig.NIGHT_BG_COLOR) and env.fog_light_color.is_equal_approx(env.background_color) and env.ambient_light_energy <= 0.55 and env.ambient_light_color.is_equal_approx(GameConfig.NIGHT_AMBIENT_COLOR) and is_equal_approx(main._sun_light.light_energy, GameConfig.NIGHT_MOON_ENERGY) and is_equal_approx(main._sun_light.rotation_degrees.x, GameConfig.NIGHT_MOON_PITCH_DEG) and is_equal_approx(main._sun_light.directional_shadow_max_distance, 40.0))
	var toggled_day: bool = main._do_toggle_time_phase(false)
	_check("昼场：独立参数但同色系、主光/环境光恢复", toggled_day and env.background_color.is_equal_approx(GameConfig.DAY_BG_COLOR) and env.fog_light_color.is_equal_approx(GameConfig.DAY_FOG_COLOR) and is_equal_approx(env.ambient_light_energy, GameConfig.DAY_AMBIENT_ENERGY) and is_equal_approx(main._sun_light.light_energy, GameConfig.DAY_SUN_ENERGY))

	print("--- 9 WhiteboxExporter 与 Hy 接口 ---")
	var layout: Dictionary = WhiteboxExporter.build_layout(main)
	var wf: Dictionary = layout.get("config", {}).get("whitebox_foundation", {})
	var flow_wf: Dictionary = layout.get("flow", {}).get("chapter1", {}).get("map", {}).get("whitebox_foundation", {})
	_check("layout version=VSlice-3D-8", str(layout.get("meta", {}).get("version", "")) == "VSlice-3D-8")
	_check("config.whitebox_foundation 与 flow.chapter1.map.whitebox_foundation 同步", not wf.is_empty() and flow_wf.size() == wf.size() and int(wf.get("map_size", {}).get("x", 0)) == 64 and int(wf.get("map_size", {}).get("z", 0)) == 44)
	_check("Hy 接口：树桩 5 / 五件槽 5 / 真光源 5 / 池面槽 pool_surface", (wf.get("stumps", []) as Array).size() == 5 and (wf.get("five_verify_slots", []) as Array).size() == 5 and (wf.get("lighting", {}).get("real_omni_lights", []) as Array).size() == 5 and str(wf.get("pool_surface_material_slot", "")) == "pool_surface")
	var entities: Array = layout.get("entities", [])
	var ids: Dictionary = {}
	var duplicate_ids: Array[String] = []
	for e in entities:
		var eid: String = str(e.get("id", ""))
		if ids.has(eid):
			duplicate_ids.append(eid)
		ids[eid] = e
	var required_entities: Array[String] = ["ground", "wall_west", "wall_east", "wall_north", "wall_south", "hall", "wine_pool", "ch1_old_tree", "ch1_well", "ch1_back_path", "ch1_threshing_yard", "stump_pool_large", "stump_pool_small", "stump_old_tree", "stump_yard", "stump_back_path", "hall_shell_north", "hall_shell_south_w", "hall_shell_south_e", "hall_shell_west", "hall_shell_east", "hall_shell_roof", "hall_shell_eave_w", "hall_shell_eave_e", "pool_surface", "pool_rim_segment_0", "pool_rim_segment_7", "verify_lantern_gate", "verify_lantern_temple", "verify_scarecrow_yard", "haystack_yard_low", "haystack_yard_high", "road_main_seg_00", "boundary_west_seg_00", "boundary_north_seg_13", "boundary_east_seg_12", "boundary_south_seg_11"]
	var missing: Array[String] = []
	for rid in required_entities:
		if not ids.has(rid):
			missing.append(rid)
	_check("导出实体无丢失（%d 个实体，%d 项必查）" % [entities.size(), required_entities.size()], missing.is_empty() and entities.size() >= 150)
	_check("导出实体 ID 无重复", duplicate_ids.is_empty())
	var hall_ent: Dictionary = ids.get("hall", {})
	var hall_north_ent: Dictionary = ids.get("hall_shell_north", {})
	var pool_ent: Dictionary = ids.get("wine_pool", {})
	var stump_ent: Dictionary = ids.get("stump_pool_large", {})
	_check("导出祠堂为空壳 + 门洞 + 内空尺寸", bool(hall_ent.get("hollow", false)) and bool(hall_ent.get("walkable_interior", false)) and is_equal_approx(float(hall_ent.get("door_width", 0.0)), 6.4) and bool(hall_north_ent.get("cam_block", false)) and int(hall_north_ent.get("collision_layer", 0)) == GameConfig.CAM_BLOCK_LAYER)
	_check("导出酒糟池下沉/池面槽/石沿", bool(pool_ent.get("hollow_basin", false)) and is_equal_approx(float(pool_ent.get("surface_y", 0.0)), -0.35) and str(pool_ent.get("surface_material_slot", "")) == "pool_surface" and is_equal_approx(float(pool_ent.get("rim_top_y", 0.0)), 0.56))
	_check("导出树桩碰撞/可站/未来模型路径", bool(stump_ent.get("standable", false)) and is_equal_approx(float(stump_ent.get("collision_radius", 0.0)), 0.3315) and float(stump_ent.get("top_y", 0.0)) >= 0.55 and str(stump_ent.get("future_model_path", "x")) == "")
	_check("导出每项物件含 table_id/future_model_path/碰撞层", ids.has("notice_board") and str(ids["notice_board"].get("table_id", "")) == "notice" and ids["notice_board"].has("future_model_path") and int(ids["notice_board"].get("collision_layer", 0)) == GameConfig.LAYER_WORLD and int(ids["ch1_old_tree"].get("collision_layer", 0)) == GameConfig.CAM_BLOCK_LAYER)

	print("=== 结果：%d 项，失败 %d 项 ===" % [checks, fails.size()])
	if fails.is_empty():
		print("RESULT: ALL PASS")
	else:
		for f in fails:
			print("  FAILED: ", f)
	quit(0)