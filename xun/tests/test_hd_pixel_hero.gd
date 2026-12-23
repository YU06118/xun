## P1 主角 HD 像素切片回归：动画键齐全 / 图集存在 / 尺寸 32 倍数 / 帧在界内 /
## 状态 → 动画 id 映射 / 开关关闭回退。
## 运行：$G --headless --path <xun> --script res://tests/test_hd_pixel_hero.gd

extends SceneTree

const HdPixel := preload("res://scripts/systems/hd_pixel.gd")
const HdHeroPainter := preload("res://scripts/player/hd_hero_painter.gd")

const MANIFEST_PATH := "res://data/art/pixel_animations.json"
const ACTIONS := ["idle", "walk", "run", "jump", "dodge", "block", "hit", "attack"]
const DIRS := ["down", "up", "left", "right"]

var _pass: int = 0
var _fail: int = 0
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


func _load_manifest() -> Dictionary:
	if not ResourceLoader.exists(MANIFEST_PATH):
		return {}
	var txt := FileAccess.get_file_as_string(MANIFEST_PATH)
	if txt == "":
		return {}
	var data: Variant = JSON.parse_string(txt)
	return data if data is Dictionary else {}


func _run() -> void:
	_gs = root.get_node_or_null("GameState")
	_check("GameState 自动加载存在", _gs != null)

	# —— 1. 清单顶层字段 ——
	var manifest := _load_manifest()
	_check("清单可读", not manifest.is_empty())
	_check("清单顶层字段齐全", manifest.has("version") and manifest.has("grid") and
		manifest.has("art_base") and manifest.has("zoom") and manifest.has("animations"))
	var anims: Dictionary = manifest.get("animations", {})
	_check("HdHeroPainter 识别到主角资产", HdHeroPainter.has_assets())

	# —— 2. 动画键齐全：4 向 × 8 动作 ——
	for action in ACTIONS:
		for dir in DIRS:
			var id := "hero.%s.%s" % [action, dir]
			_check("动画键存在 %s" % id, anims.has(id))

	# —— 3. 图集存在 / 尺寸 32 倍数 / 帧在界内 / frame_size 一致 / 锚点 ——
	var atlas_images: Dictionary = {}
	for id in anims.keys():
		if not str(id).begins_with("hero."):
			continue
		var e: Dictionary = anims[id]
		var path := str(e.get("atlas", ""))
		var abs := ProjectSettings.globalize_path(path)
		_check("%s 图集文件存在" % id, FileAccess.file_exists(abs))
		if not atlas_images.has(path):
			var img := Image.new()
			if img.load(abs) == OK:
				atlas_images[path] = img
			else:
				atlas_images[path] = null
		var img: Image = atlas_images[path]
		if img != null:
			_check("%s 图集宽高为 32 整数倍" % id,
				img.get_width() % 32 == 0 and img.get_height() % 32 == 0)
			var fs: Array = e.get("frame_size", [])
			for r in e.get("frames", []):
				_check("%s 帧尺寸与 frame_size 一致" % id,
					int(r[2]) == int(fs[0]) and int(r[3]) == int(fs[1]))
				_check("%s 帧落在图集内" % id,
					int(r[0]) >= 0 and int(r[1]) >= 0 and
					int(r[0]) + int(r[2]) <= img.get_width() and
					int(r[1]) + int(r[3]) <= img.get_height())
		var anchor: Array = e.get("anchor", [])
		_check("%s 锚点脚底居中 [32,88]" % id,
			anchor.size() == 2 and int(anchor[0]) == 32 and int(anchor[1]) == 88)

	# right 向复用 left 图集并水平翻转
	for action in ACTIONS:
		var left: Dictionary = anims.get("hero.%s.left" % action, {})
		var right: Dictionary = anims.get("hero.%s.right" % action, {})
		_check("%s.right 复用 left 图集" % action,
			str(right.get("atlas", "")) == str(left.get("atlas", "")))
		_check("%s.right 标记水平翻转" % action, str(right.get("flip", "")) == "horizontal")

	# —— 4. 状态 → 动画 id 映射 ——
	var pscene: PackedScene = load("res://scenes/player.tscn") as PackedScene
	_check("player.tscn 可加载", pscene != null)
	if pscene == null:
		_finish()
		return
	var p: Node = pscene.instantiate()
	root.add_child(p)
	await process_frame

	_reset_player(p)
	_check("待机默认 hero.idle.down", HdHeroPainter.select_animation(p)["id"] == "hero.idle.down")

	# 走 / 跑：按速度阈值区分（只读判断）
	p.set("_moving", true)
	p.set("velocity", Vector2(60.0, 0.0))
	_check("低速移动 hero.walk.down", HdHeroPainter.select_animation(p)["id"] == "hero.walk.down")
	p.set("velocity", Vector2(400.0, 0.0))
	_check("高速移动 hero.run.down", HdHeroPainter.select_animation(p)["id"] == "hero.run.down")

	# 跳跃（离地）
	p.set("_moving", false)
	p.set("velocity", Vector2.ZERO)
	p.set("is_airborne", true)
	_check("离地 hero.jump.down", HdHeroPainter.select_animation(p)["id"] == "hero.jump.down")

	# 翻滚
	p.set("is_airborne", false)
	p.set("_dodge_timer", 0.1)
	_check("翻滚 hero.dodge.down", HdHeroPainter.select_animation(p)["id"] == "hero.dodge.down")

	# 格挡
	p.set("_dodge_timer", 0.0)
	p.set("is_blocking", true)
	_check("格挡 hero.block.down", HdHeroPainter.select_animation(p)["id"] == "hero.block.down")

	# 普攻
	p.set("is_blocking", false)
	p.set("_attack_swing", 0.1)
	_check("普攻 hero.attack.down", HdHeroPainter.select_animation(p)["id"] == "hero.attack.down")

	# 受击
	p.set("_attack_swing", 0.0)
	p.set("_hit_stun", 0.3)
	_check("受击 hero.hit.down", HdHeroPainter.select_animation(p)["id"] == "hero.hit.down")

	# 朝向映射
	p.set("_hit_stun", 0.0)
	p.set("_facing", Vector2.LEFT)
	_check("朝左 hero.idle.left", HdHeroPainter.select_animation(p)["id"] == "hero.idle.left")
	p.set("_facing", Vector2.RIGHT)
	_check("朝右 hero.idle.right", HdHeroPainter.select_animation(p)["id"] == "hero.idle.right")
	p.set("_facing", Vector2.UP)
	_check("朝上 hero.idle.up", HdHeroPainter.select_animation(p)["id"] == "hero.idle.up")
	p.set("_facing", Vector2.DOWN)
	_check("朝下 hero.idle.down", HdHeroPainter.select_animation(p)["id"] == "hero.idle.down")

	# —— 5. 开关关闭回退 ——
	if _gs != null:
		_gs.call("set_hd_pixel_enabled", false)
		_check("关闭开关 HdPixel.is_enabled()=false", not HdPixel.is_enabled())
		# 关闭时 draw_body 不介入（调用不抛异常即通过）
		HdHeroPainter.draw_body(p, Vector2.ZERO)
		_gs.call("set_hd_pixel_enabled", true)
		_check("重新开启 HdPixel.is_enabled()=true", HdPixel.is_enabled())

	p.queue_free()
	_finish()


func _reset_player(p: Node) -> void:
	p.set("_moving", false)
	p.set("velocity", Vector2.ZERO)
	p.set("is_airborne", false)
	p.set("_dodge_timer", 0.0)
	p.set("_air_dodge_timer", 0.0)
	p.set("is_blocking", false)
	p.set("_attack_swing", 0.0)
	p.set("_hit_stun", 0.0)
	p.set("guard_break_timer", 0.0)
	p.set("_facing", Vector2.DOWN)
