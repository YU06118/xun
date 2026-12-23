## 《醺》P1 第一章战斗场 + 核心 VFX 回归校验。
## 覆盖：图集存在且宽高 32 倍数 / 帧在界内 / frame_size 一致 / VFX id 映射齐全 /
## HD 开启走像素分支、关闭回退；片段清单与主清单条目一致。
## 运行：$G --headless --path <xun> --script res://tests/test_hd_pixel_battlefx.gd

extends SceneTree

const HdPixel := preload("res://scripts/systems/hd_pixel.gd")
const HdBattleScene := preload("res://scripts/battle/hd_pixel_battle_scene.gd")

var _pass := 0
var _fail := 0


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


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 1) 主清单顶层字段
	var full_txt := FileAccess.get_file_as_string("res://data/art/pixel_animations.json")
	var full: Variant = JSON.parse_string(full_txt)
	_check("主清单可解析且顶层字段齐全（version/grid/art_base/zoom/animations）",
		full is Dictionary and full.has("version") and full.has("grid")
		and full.has("art_base") and full.has("zoom") and full.has("animations"))

	var anims: Dictionary = HdBattleScene._load_anims()
	_check("动画条目非空", not anims.is_empty())

	# 2) 必备 VFX 与场景条目
	var required_vfx := [
		"vfx.slash", "vfx.hit_spark", "vfx.perfect_block", "vfx.guard_break",
		"vfx.dodge_afterimage", "vfx.skill_windup", "vfx.wine_jar_break",
		"vfx.rain", "vfx.fog", "vfx.leaf",
	]
	for id in required_vfx:
		_check("VFX 条目存在: " + id, anims.has(id))

	var required_scene := [
		"battlescene.ground_0", "battlescene.ground_1", "battlescene.ground_2",
		"battlescene.ground_3", "battlescene.shrine", "battlescene.prop_lantern",
		"battlescene.prop_jar", "battlescene.prop_puddle", "battlescene.prop_tablet",
		"battlescene.prop_tree", "battlescene.prop_leaves",
	]
	for id in required_scene:
		_check("场景条目存在: " + id, anims.has(id))

	# 3) 图集尺寸 / 帧边界 / frame_size 一致性
	var bad: Array = []
	for id in anims:
		var e: Dictionary = anims[id]
		var atlas: String = str(e.get("atlas", ""))
		var abs := ProjectSettings.globalize_path(atlas)
		if not FileAccess.file_exists(abs):
			bad.append(id + " 图集缺失: " + atlas)
			continue
		var img := Image.new()
		if img.load(abs) != OK:
			bad.append(id + " 图集不可读: " + atlas)
			continue
		var w := img.get_width()
		var h := img.get_height()
		if w % 32 != 0 or h % 32 != 0:
			bad.append("%s 尺寸非 32 倍数 %d×%d" % [id, w, h])
		var fs: Array = e.get("frame_size", [])
		if fs.size() != 2:
			bad.append(id + " frame_size 非法")
			continue
		for r in e.get("frames", []):
			var x := float(r[0])
			var y := float(r[1])
			var rw := float(r[2])
			var rh := float(r[3])
			if int(rw) != int(fs[0]) or int(rh) != int(fs[1]):
				bad.append(id + " 帧尺寸与 frame_size 不符: " + str(r))
			if x < 0.0 or y < 0.0 or x + rw > w or y + rh > h:
				bad.append(id + " 帧越界: " + str(r))
	_check("图集宽高 32 倍数 / 帧在界内 / frame_size 一致", bad.is_empty())
	for b in bad:
		print("  BAD ", b)

	# 4) HD 开关分支：开启走像素分支，关闭回退旧绘制
	var gs := root.get_node_or_null("GameState")
	_check("GameState 自动加载存在", gs != null)
	if gs != null:
		gs.call("set_hd_pixel_enabled", true)
		_check("HD 开启：战斗场 HD 分支激活", HdBattleScene.is_active())
		var slash: Dictionary = HdBattleScene.get_anim("vfx.slash")
		_check("HD 开启：slash 动画可取", not slash.is_empty())
		var tex := HdBattleScene._tex_for(str(slash.get("atlas", "")))
		_check("HD 开启：slash 图集纹理可加载", tex != null)
		gs.call("set_hd_pixel_enabled", false)
		_check("HD 关闭：HD 分支停用（回退旧表现）", not HdBattleScene.is_active())
		gs.call("set_hd_pixel_enabled", true)

	# 5) 片段清单与主清单条目一致
	var frag_txt := FileAccess.get_file_as_string("res://docs/qa/hd_pixel/fragments/animations_battlefx.json")
	var frag_ok := false
	if frag_txt.strip_edges() != "":
		var frag: Variant = JSON.parse_string(frag_txt)
		if frag is Dictionary:
			var fa: Dictionary = frag.get("animations", {})
			frag_ok = fa.size() > 0
			# 合并后主清单包含多条路线条目：只校验本片段包含的键在主清单中逐字段一致
			for k in fa.keys():
				if not anims.has(k) or anims[k] != fa[k]:
					frag_ok = false
					print("FAIL 片段键与主清单不一致: ", k)
	_check("片段清单与主清单条目一致", frag_ok)

	_finish()
