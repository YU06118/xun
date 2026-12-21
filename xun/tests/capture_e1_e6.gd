## E1–E6 客座强化线 · 实机探针（opengl3，1920×1080）
## 流程：大世界 → 普通战（换脸 1 次 + 收烬 + 开炉）→ 食面者试炼 → 食火者试炼。
## 出图 docs/qa/screenshots_e1_e6/，PNG 仅本地不入库；探针不写正式存档槽。
## 运行：
##   xvfb-run -a -s "-screen 0 1920x1080x24" $G --path . --rendering-driver opengl3 \
##     --resolution 1920x1080 --script res://tests/capture_e1_e6.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_e1_e6"

var _frame: int = 0
var _stage: String = "boot"
var _stage_frame: int = 0
var _main: Node
var _shots: int = 0


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	_stage_frame += 1
	_step()
	return false


func _next(stage: String) -> void:
	_stage = stage
	_stage_frame = 0


func _battle() -> Node:
	return _main.get_node_or_null("Battle")


func _finish_battle() -> void:
	var b := _battle()
	if b != null:
		b.call("abort_battle")
	_main.call("_on_battle_finished", {
		"victory": true, "exp": 0, "money": 0, "enemies_killed": 2,
		"boss": "", "area_id": "area_01", "duration": 1.0,
	})


func _step() -> void:
	var gs := root.get_node_or_null("GameState")
	if gs == null:
		return
	match _stage:
		"boot":
			if _stage_frame >= 30:
				_main.call("_on_start_requested")
				_next("world")
		"world":
			if _stage_frame >= 25:
				gs.sect = "baixike"
				gs.level = 30
				gs.fire_system.set_focus("shihuo")
				_main.call("_on_battle_requested", {
					"enemies": ["m1_5", "m1_1"], "boss": "", "area_id": "area_01",
				})
				_next("normal")
		"normal":
			if _stage_frame >= 28:
				_seed_normal(gs)
				_refresh_hud()
				_next("normal_shot")
		"normal_shot":
			if _stage_frame >= 5:
				_save("01_face_fire_normal.png", "普通战：换脸 + 收烬 + 开炉")
				_next("trial1")
		"trial1":
			if _stage_frame >= 20:
				_finish_battle()
				_main.call("_on_battle_requested", {
					"enemies": [], "boss": "shi_mian_zhe", "area_id": "area_01",
				})
				_next("shimian")
		"shimian":
			if _stage_frame >= 25:
				var b := _battle()
				if b != null and b.get("_trial") != null:
					b._trial.call("add_bloated", 3)
				_refresh_hud()
				_next("shimian_shot")
		"shimian_shot":
			if _stage_frame >= 5:
				_save("02_shimian_phase2.png", "食面者二阶段 · 饱胀 3 层")
				var b := _battle()
				if b != null and b.get("_trial") != null:
					b._trial.call("add_bloated", 2)
				_refresh_hud()
				_next("shimian_shot2")
		"shimian_shot2":
			if _stage_frame >= 5:
				_save("03_shimian_choke.png", "食面者满层噎住")
				_next("trial2")
		"trial2":
			if _stage_frame >= 20:
				_finish_battle()
				_main.call("_on_battle_requested", {
					"enemies": [], "boss": "shi_huo_zhe", "area_id": "area_01",
				})
				_next("shihuo")
		"shihuo":
			if _stage_frame >= 25:
				var b := _battle()
				if b != null and b.get("_trial") != null:
					b._trial.call("add_furnace", 5)
				_refresh_hud()
				_next("shihuo_shot")
		"shihuo_shot":
			if _stage_frame >= 5:
				_save("04_shihuo_phase2.png", "食火者二阶段 · 炉火 5 层")
				var b := _battle()
				if b != null and b.get("_trial") != null:
					b._trial.call("add_furnace", 2)
				_refresh_hud()
				_next("shihuo_shot2")
		"shihuo_shot2":
			if _stage_frame >= 5:
				_save("05_shihuo_burst.png", "食火者满层胀炉")
				_next("done")
		"done":
			if _stage_frame >= 10:
				print("PROBE DONE shots=%d" % _shots)
				quit(0)


func _seed_normal(gs: Node) -> void:
	var fs: Variant = gs.face_system
	fs.call("reset_battle")
	fs.call("begin_face_change", "m1_1")
	fs.call("tick", 1.2)
	var fr: Variant = gs.fire_system
	fr.call("reset_battle")
	fr.call("add_grain", 3)
	fr.call("collect_ember", "m1_5")
	fr.call("begin_furnace")
	fr.call("tick", 1.2)


func _refresh_hud() -> void:
	var hud: Node = _main.get("_hud")
	if hud != null:
		hud.call("refresh")


func _save(name: String, tag: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(SHOT_DIR + "/" + name))
	_shots += 1
	print("SHOT %s [%s]" % [name, tag])
