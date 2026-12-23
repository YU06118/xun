extends SceneTree
## 新场地背景 / 序章插画的真实渲染预览（Godot opengl3，非离线合成）。
## 逐张把贴图贴到全屏 TextureRect，等两帧后截 viewport 存盘；不接战斗/剧情流程。
## 用法：
##   godot --path xun --rendering-driver opengl3 --resolution 1600x928 \
##         --script res://tests/capture_stage_art.gd -- battle
##   godot --path xun --rendering-driver opengl3 --resolution 960x540 \
##         --script res://tests/capture_stage_art.gd -- prologue

const ART_ROOT := "C:/Users/TDavid/AppData/Local/DoubaoWork/User Data/Default/.doubaowork/agent_mode/workspace/.sessions/38461253024314370/agents/s_000QZoQQKYO/artifacts/stage_shots"

const BATTLE: Array = [
	["battle_area01_bg", "res://assets/art/hd_pixel/battle/battle_area01_bg.png"],
	["b1_attic_bg", "res://assets/art/hd_pixel/battle/b1_attic_bg.png"],
	["b1_roof_bg", "res://assets/art/hd_pixel/battle/b1_roof_bg.png"],
	["b1_moon_slam_overlay", "res://assets/art/hd_pixel/battle/b1_moon_slam_overlay.png"],
]

const PROLOGUE: Array = [
	["prologue_dream", "res://assets/art/hd_pixel/prologue/prologue_dream.png"],
	["prologue_village", "res://assets/art/hd_pixel/prologue/prologue_village.png"],
	["prologue_gourd", "res://assets/art/hd_pixel/prologue/prologue_gourd.png"],
]

var _rect: TextureRect = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var mode := "battle"
	for arg in OS.get_cmdline_user_args():
		if arg in ["battle", "prologue"]:
			mode = arg
	var items: Array = BATTLE if mode == "battle" else PROLOGUE

	_rect = TextureRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(_rect)

	for item in items:
		var name: String = item[0]
		var path: String = item[1]
		_rect.texture = load(path)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		if img == null:
			print("[stage-shot] FAILED ", name)
			continue
		var tag := "%dx%d" % [img.get_width(), img.get_height()]
		var dir_abs := ProjectSettings.globalize_path(ART_ROOT.path_join(mode).path_join(tag))
		DirAccess.make_dir_recursive_absolute(dir_abs)
		var path_out := dir_abs.path_join(name + ".png")
		img.save_png(path_out)
		print("[stage-shot] %s  %dx%d" % [path_out, img.get_width(), img.get_height()])

	print("[capture_stage_art] done")
	quit(0)
