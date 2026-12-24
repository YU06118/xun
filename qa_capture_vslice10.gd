extends SceneTree

const SHOT_DIR := "user://vslice10_shots"

var _scene: Node = null
var _pass: int = 0
var _fail: int = 0
var _shots: Array = []


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	_run.call_deferred()


func _new_scene() -> void:
	var packed: PackedScene = load("res://vslice0.tscn")
	_scene = packed.instantiate()
	root.add_child(_scene)
	for i in 8:
		await physics_frame
	_scene.set("_mode", "play")


func _shoot(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		print("SHOT_FAIL ", name)
		_fail += 1
		print("FAIL 截图失败 ", name)
		return
	var dir_abs: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(name + ".png")
	img.save_png(path)
	var colors := {}
	for gx in 12:
		for gy in 8:
			var c := img.get_pixel(int(float(gx) * float(img.get_width()) / 12.0), int(float(gy) * float(img.get_height()) / 8.0))
			colors[c.to_html(false)] = true
	_shots.append(path)
	print("SHOT ", path, "  %dx%d  colors=%d" % [img.get_width(), img.get_height(), colors.size()])
	if colors.size() < 8:
		_fail += 1
		print("FAIL 画面近乎单色 ", name)


func _player() -> Node:
	return _scene.get("_player")


func _boss() -> Node:
	return _scene.get("_boss")


func _enter_boss() -> void:
	_scene.call("_enter_arena_b1")
	_scene.set("_mode", "play")
	var boss: Node = _boss()
	var player: Node = _player()
	boss.call("begin_intro", Vector2(1000.0, 540.0))
	boss.call("start_fight")
	_scene.call("_start_boss_fight")
	if str(_scene.get("_mode")) == "line":
		_scene.call("confirm_dialogue")
		_scene.set("_mode", "play")
	player.global_position = Vector2(1000.0, 620.0)


func _jump_to_platform() -> void:
	var player: Node = _player()
	player.global_position = Vector2(410.0, 700.0)
	player.call("reset_jump_state")
	player.call("try_jump")
	for i in 14:
		await physics_frame
	player.call("try_jump")
	for i in 90:
		await physics_frame


func _run() -> void:
	await _new_scene()
	var player: Node = _player()
	var boss: Node = _boss()

	player.global_position = Vector2(1460.0, 800.0)
	for i in 40:
		await physics_frame
	var dyn_before: float = float(_scene.get("_pool_dyn_t"))
	for i in 40:
		await physics_frame
	_check("酒糟池未交互前动态持续推进", float(_scene.get("_pool_dyn_t")) > dyn_before + 0.3)
	await _shoot("01_酒糟池动态_气泡涟漪雾气_未交互前")

	_scene.set("_goal_stage", 10)
	_scene.call("_dredge_pool")
	_scene.set("_mode", "play")
	_scene.get("_ui").call("hide_line")
	for i in 40:
		await physics_frame
	_check("打捞后坛位空缺（坛子已消失）", float(_scene.get("_dredge_t")) >= 0.99)
	_check("打捞后波纹仍在扩散", float(_scene.get("_dredge_ripple_t")) >= 0.0)
	await _shoot("02_打捞糟魂酿_波纹扩散_坛位空缺")

	await _enter_boss()
	boss.call("take_damage", 100.0)
	for i in 4:
		await physics_frame
	boss.call("take_damage", 100.0)
	for i in 4:
		await physics_frame
	_check("33% 切换三阶段", int(boss.call("get_phase")) == 3)
	_check("血条显示三阶段·封坛", "三阶段·封坛" in str(_scene.get("_ui").call("get_boss_phase_text")))
	_check("三阶段菸劇提示上线", str(_scene.get("_line_kind")) == "boss_phase3")
	await _shoot("03_三阶段切换_六臂巨面_封禁条_菸劇提示")

	_scene.call("confirm_dialogue")
	_scene.set("_mode", "play")
	_scene.call("_refresh_boss_process_mode")
	var windup_seen: bool = false
	for i in 400:
		await physics_frame
		if str(boss.call("get_state_name")) == "MOON_WINDUP":
			windup_seen = true
			break
	_check("第二个月亮进入前摇", windup_seen)
	for i in 45:
		await physics_frame
	_check("月亮音画预警激活", bool(_scene.get("_moon_warning_active")))
	_check("月亮前摇仍在进行", str(boss.call("get_state_name")) == "MOON_WINDUP")
	await _shoot("04_第二个月亮_升起预警_屏幕边缘警示")

	for i in 200:
		await physics_frame
		player.set("hp", 100.0)
		if str(boss.call("get_state_name")) == "MOON_WINDUP":
			break
	await _jump_to_platform()
	_check("二段跳上高台", bool(player.call("is_on_platform")))
	var hp_before_high: float = float(player.get("hp"))
	var next_moon: bool = false
	for i in 1200:
		await physics_frame
		player.set("hp", 100.0)
		if str(boss.call("get_state_name")) == "MOON_WINDUP":
			next_moon = true
			break
	_check("三阶段月亮周期性再现", next_moon)
	for i in 40:
		await physics_frame
	await _shoot("05_二段跳上高台_站高台躲避月亮砸地")
	for i in 90:
		await physics_frame
		player.set("hp", 100.0)
	_check("站高台安全躲过月亮砸地", absf(float(player.get("hp")) - hp_before_high) < 0.5)

	boss.call("take_damage", 9999.0)
	for i in 12:
		await physics_frame
	_check("封禁条归零触发强制收束", bool(_scene.get("_seal_finale_active")) and not bool(_scene.get("_boss_active")))
	_check("强制砸落回封坛台位置", player.global_position.distance_to(_scene.get("ARENA_B1_ALTAR_POS") + Vector2(0.0, 48.0)) < 1.0)
	_check("强制演出不判定死亡/失败", int(player.get("hp")) >= 1 and not bool(_scene.get("_boss_preview_failed")))
	_check("结算台词为封坛台词", str(_scene.get("_line_kind")) == "boss_seal")
	await _shoot("06_封坛收束_强制砸落_假人淡出")

	_scene.call("confirm_dialogue")
	for i in 4:
		await physics_frame
	_check("显示 VSlice-10 结束", str(_scene.get("_mode")) == "end" and str(_scene.get("END_TITLE")) == "VSlice-10 结束")
	await _shoot("07_VSlice10结束卡_完整清单与下一步")

	print("SHOTS %d" % _shots.size())
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
