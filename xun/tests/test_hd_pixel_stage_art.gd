## 《醺》第一章 Boss 三阶段场地背景 + 序章插画 规格断言（headless）。
## 校验：条目登记齐全、图集存在、帧尺寸一致、帧矩形落在图内、背景不透明、叠加层带透明。
## 运行：$G --headless --path <xun> --script res://tests/test_hd_pixel_stage_art.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0

# key → [atlas, frame_w, frame_h, expect_transparent]
const SPECS: Dictionary = {
	"battlescene.b1_attic_bg": ["res://assets/art/hd_pixel/battle/b1_attic_bg.png", 1600, 928, false],
	"battlescene.b1_roof_bg": ["res://assets/art/hd_pixel/battle/b1_roof_bg.png", 1600, 928, false],
	"battlescene.b1_moon_slam_overlay": ["res://assets/art/hd_pixel/battle/b1_moon_slam_overlay.png", 1600, 928, true],
	"prologue.dream": ["res://assets/art/hd_pixel/prologue/prologue_dream.png", 960, 512, false],
	"prologue.village": ["res://assets/art/hd_pixel/prologue/prologue_village.png", 960, 512, false],
	"prologue.gourd": ["res://assets/art/hd_pixel/prologue/prologue_gourd.png", 960, 512, false],
}


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _finish() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := "res://data/art/pixel_animations.json"
	_check("动画清单文件存在", FileAccess.file_exists(path))
	if not FileAccess.file_exists(path):
		_finish()
		return
	var fa := FileAccess.open(path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	fa.close()
	_check("动画清单可解析", parsed is Dictionary)
	if not (parsed is Dictionary):
		_finish()
		return
	var anims: Dictionary = (parsed as Dictionary).get("animations", {})

	for key in SPECS:
		var spec: Array = SPECS[key]
		var atlas: String = str(spec[0])
		var fw: int = spec[1]
		var fh: int = spec[2]
		var want_transparent: bool = spec[3]
		_check("条目已登记: " + key, anims.has(key))
		if not anims.has(key):
			continue
		var e: Dictionary = anims[key]
		_check("图集路径存在: " + key, atlas.begins_with("res://") and FileAccess.file_exists(atlas))
		var frame_size: Array = e.get("frame_size", [0, 0])
		_check("帧尺寸一致: " + key, int(frame_size[0]) == fw and int(frame_size[1]) == fh)
		var frames: Array = e.get("frames", [])
		_check("帧矩形非空: " + key, not frames.is_empty())
		if not frames.is_empty():
			var fr: Array = frames[0]
			_check("帧矩形落在图内: " + key, fr[0] >= 0 and fr[1] >= 0 and fr[2] == fw and fr[3] == fh)
		if ResourceLoader.exists(atlas):
			var img := Image.new()
			if img.load(ProjectSettings.globalize_path(atlas)) == OK:
				_check("图像尺寸匹配: " + key, img.get_width() == fw and img.get_height() == fh)
				var has_alpha := false
				var opaque_count := 0
				for y in range(0, fh, 12):
					for x in range(0, fw, 12):
						var a := img.get_pixel(x, y).a
						if a < 0.99:
							has_alpha = true
						if a > 0.5:
							opaque_count += 1
				if want_transparent:
					_check("叠加层含透明像素: " + key, has_alpha)
				else:
					_check("背景主体为不透明图: " + key, opaque_count > 100)

	# 一阶段酒池背景（代码常量直引，不走动画清单）
	var area01 := "res://assets/art/hd_pixel/battle/battle_area01_bg.png"
	_check("一阶段酒池背景图集存在", FileAccess.file_exists(area01))
	if FileAccess.file_exists(area01) and ResourceLoader.exists(area01):
		var img01 := Image.new()
		if img01.load(ProjectSettings.globalize_path(area01)) == OK:
			_check("酒池背景尺寸 1600×928", img01.get_width() == 1600 and img01.get_height() == 928)
			var op01 := 0
			for y in range(0, 928, 12):
				for x in range(0, 1600, 12):
					if img01.get_pixel(x, y).a > 0.5:
						op01 += 1
			_check("酒池背景主体不透明", op01 > 100)

	_finish()
