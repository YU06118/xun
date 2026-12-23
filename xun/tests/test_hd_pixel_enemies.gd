## 《醺》P1 第一章敌人 / Boss 高清像素资产与接入检查（headless）。
## 覆盖：动画键齐全、图集存在且 32 倍数、帧在界内、尺寸档位、enemy id 映射、开关关闭回退。
## 运行：$G --headless --path <xun> --script res://tests/test_hd_pixel_enemies.gd

extends SceneTree

const HdPixel := preload("res://scripts/systems/hd_pixel.gd")
const HdEnemyPainter := preload("res://scripts/battle/hd_enemy_painter.gd")

const ANIM_PATH := "res://data/art/pixel_animations.json"

var _pass: int = 0
var _fail: int = 0
var _anims: Dictionary = {}
var _gs: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(_fail)


func _atlas_image(atlas: String) -> Image:
	var rel := atlas.replace("res://", "")
	var abs := ProjectSettings.globalize_path(rel)
	var img := Image.new()
	if img.load(abs) != OK:
		return null
	return img


func _check_entry(anim_id: String, expect_boss: bool) -> void:
	if not _anims.has(anim_id):
		_check("动画键存在：%s" % anim_id, false)
		return
	_check("动画键存在：%s" % anim_id, true)
	var e: Dictionary = _anims[anim_id]
	var atlas: String = e.get("atlas", "")
	if atlas == "":
		_check("图集路径非空：%s" % anim_id, false)
		return
	var img := _atlas_image(atlas)
	if img == null:
		_check("图集文件存在：%s" % atlas, false)
		return
	_check("图集文件存在：%s" % atlas, true)
	var aw := img.get_width()
	var ah := img.get_height()
	_check("图集宽高为 32 倍数：%s（%d×%d）" % [atlas, aw, ah], aw % 32 == 0 and ah % 32 == 0)

	var fw: int = int(e["frame_size"][0])
	var fh: int = int(e["frame_size"][1])
	_check("帧尺寸为 32 倍数：%s（%d×%d）" % [anim_id, fw, fh], fw % 32 == 0 and fh % 32 == 0)
	# 尺寸档位：普通怪 48×48 ~ 80×96；Boss 128×160 ~ 176×208。
	if expect_boss:
		_check("Boss 尺寸档位：%s（%d×%d）" % [anim_id, fw, fh],
			fw >= 128 and fw <= 176 and fh >= 160 and fh <= 208)
	else:
		_check("普通怪尺寸档位：%s（%d×%d）" % [anim_id, fw, fh],
			fw >= 48 and fw <= 80 and fh >= 48 and fh <= 96)

	var frames: Array = e.get("frames", [])
	var size_ok := true
	var bounds_ok := true
	for fr in frames:
		var x: int = fr[0]
		var y: int = fr[1]
		var w: int = fr[2]
		var h: int = fr[3]
		if w != fw or h != fh:
			size_ok = false
		if x < 0 or y < 0 or x + w > aw or y + h > ah:
			bounds_ok = false
	_check("帧尺寸与 frame_size 一致：%s" % anim_id, size_ok)
	_check("帧矩形落在图集界内：%s" % anim_id, bounds_ok)


func _run() -> void:
	_gs = root.get_node_or_null("GameState")
	var f := FileAccess.open(ANIM_PATH, FileAccess.READ)
	if f == null:
		_check("动画清单文件存在：%s" % ANIM_PATH, false)
		_finish()
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if not parsed is Dictionary:
		_check("动画清单 JSON 可解析", false)
		_finish()
		return
	_check("动画清单 JSON 可解析", true)
	_anims = parsed.get("animations", {})
	_check("顶层 grid=32 / zoom=2.0", int(parsed.get("grid", 0)) == 32 and float(parsed.get("zoom", 0.0)) == 2.0)

	# —— 1. 普通怪动画键齐全 ——
	for eid in ["m1_1", "m1_2", "m1_3"]:
		for act in ["idle", "walk", "attack", "hit"]:
			_check_entry("enemy.%s.%s" % [eid, act], false)

	# —— 2. Boss b1 动画键齐全（三阶段映射） ——
	for act in ["idle", "walk", "windup", "attack"]:
		_check_entry("boss.b1.%s" % act, true)
	for ph in [2, 3]:
		for act in ["idle", "walk", "windup", "attack"]:
			_check_entry("boss.b1.phase%d.%s" % [ph, act], true)

	# —— 3. enemy id 映射（含类别兜底） ——
	_check("id 映射 m1_1 → enemy.m1_1.idle",
		HdEnemyPainter._anim_id("m1_1", "scarecrow", false, 1, "idle") == "enemy.m1_1.idle")
	_check("类别兜底 scarecrow → m1_1",
		HdEnemyPainter._anim_id("", "scarecrow", false, 1, "walk") == "enemy.m1_1.walk")
	_check("类别兜底 lotus → m1_2",
		HdEnemyPainter._anim_id("", "lotus", false, 1, "attack") == "enemy.m1_2.attack")
	_check("类别兜底 skinchanger → m1_3",
		HdEnemyPainter._anim_id("", "skinchanger", false, 1, "hit") == "enemy.m1_3.hit")
	_check("Boss 阶段二映射 boss.b1.phase2.attack",
		HdEnemyPainter._anim_id("b1", "boss", true, 2, "attack") == "boss.b1.phase2.attack")
	_check("Boss 阶段三映射 boss.b1.phase3.walk",
		HdEnemyPainter._anim_id("b1", "boss", true, 3, "walk") == "boss.b1.phase3.walk")
	_check("未出图 id 回退为空（不阻塞玩法）",
		HdEnemyPainter._anim_id("m9_9", "default", false, 1, "idle") == "")

	# —— 4. 实绘调用（在节点 _draw 上下文内触发） ——
	var probe := HDProbe.new()
	root.add_child(probe)

	probe.run(["m1_1", "scarecrow", 21.0, false, "normal", 1, 0.0, -1.0, 0.0, 1.0, -1.0, 0.0, 0.0, 0.0])
	await process_frame
	_check("HD 开启：m1_1 走像素绘制", probe.result["drew"])

	probe.run(["b1", "boss", 44.0, true, "boss", 2, 0.5, -1.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0])
	await process_frame
	_check("HD 开启：b1 阶段二走像素绘制", probe.result["drew"])

	probe.run(["m9_9", "default", 21.0, false, "normal", 1, 0.0, -1.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0])
	await process_frame
	_check("未出图 id 回退旧绘制（返回 false）", not probe.result["drew"])

	# —— 5. 开关关闭：HD 绘制不接管，回退旧表现 ——
	if _gs != null:
		_gs.call("set_hd_pixel_enabled", false)
		_check("开关关闭：HdPixel.is_enabled() 为假", not HdPixel.is_enabled())
		probe.run(["m1_1", "scarecrow", 21.0, false, "normal", 1, 0.0, -1.0, 0.0, 1.0, -1.0, 0.0, 0.0, 0.0])
		await process_frame
		_check("开关关闭：像素绘制不接管（返回 false）", not probe.result["drew"])
		# 旧程序化绘制路径须在节点 _draw 上下文内调用，本测试不直绘；回退路径由全量回归覆盖。
		_gs.call("set_hd_pixel_enabled", true)
		_check("恢复开关：HdPixel.is_enabled() 为真", HdPixel.is_enabled())
	else:
		_check("GameState 自动加载存在", false)

	_finish()


class HDProbe:
	extends Node2D

	const Painter := preload("res://scripts/battle/hd_enemy_painter.gd")

	var args: Array = []
	var result: Dictionary = {"drew": false}

	func run(a: Array) -> void:
		args = a
		result["drew"] = false
		queue_redraw()

	func _draw() -> void:
		result["drew"] = Painter.draw_enemy(self, args[0], args[1], args[2], args[3], args[4], args[5],
			args[6], args[7], args[8], args[9], args[10], args[11], args[12], args[13])
