## M3b 实机截图采集（真实窗口，opengl3，1920×1080）
## 流程：初态 → 领行当满 3 入戏 + 复苏 2 格（水痕）→ 忌讳推到 3 格触发祟醒 →
## 真实等待 12 秒失控结束 → 结束恢复。出图视口原图 1920×1080。
## 运行：
##   $env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
##   & $G --path . --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_m3b_revive_frenzy.gd
## 输出：docs/qa/screenshots_m3b/
## 探针不写任何存档槽；跑完直接退出。

extends SceneTree

const OUT_DIR := "docs/qa/screenshots_m3b"

var _main: Node
var _world: Node
var _player: Node
var _gm: Node
var _gs: Node
var _stage: int = 0
var _frames: int = 0
var _frenzy_elapsed: float = 0.0


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_gm = root.get_node_or_null("GhostManager")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))


func _process(delta: float) -> bool:
	_frames += 1
	match _stage:
		0:
			if _frames >= 10:
				_main.call("_on_start_requested")
				_world = _main.get_node_or_null("World")
				if _world != null:
					_player = _world.get_player()
				_next(1)
		1:
			if _frames >= 12:
				_hide_dialog()
				_save("01_revive_zero.png")
				_print_probe("初态")
				# 真实按键 F 领取行当（走 _unhandled_input → interact() 链路）
				_near("role_claim")
				_key(KEY_F, true)
				_key(KEY_F, false)
				_next(2)
		2:
			if _frames >= 3:
				var g: Dictionary = _gm.get_ghost(1)
				_gm.do_role_action(1, str(g.get("action_1", "")))
				_gm.do_role_action(1, str(g.get("action_2", "")))
				_gm.do_role_action(1, str(g.get("action_3", "")))
				# 入戏保护：残酿技封顶 2 格
				_gm.add_revive("mechanic", 1)
				_gm.add_revive("mechanic", 1)
				_next(3)
		3:
			if _frames >= 4:
				_hide_dialog()
				_save("02_in_role_revive_two.png")
				_print_probe("入戏 2 格")
				# 忌讳违规可推到第 3 格并触发祟醒
				_gm.add_revive("taboo", 1)
				_next(4)
		4:
			if _frames >= 5:
				_save("03_frenzy_active.png")
				_print_probe("祟醒中")
				_next(5)
		5:
			# 真实 12 秒失控等待（GM._process 倒计时，结束自动结算）
			_frenzy_elapsed += delta
			if _frenzy_elapsed >= 12.2:
				_next(6)
		6:
			if _frames >= 3:
				_save("04_frenzy_ended.png")
				_print_probe("结束恢复")
				quit(0)
	return false


func _next(stage: int) -> void:
	_stage = stage
	_frames = 0


func _hide_dialog() -> void:
	var dlg := _main.get_node_or_null("DialogueBox")
	if dlg != null and dlg.has_method("hide_box"):
		dlg.call("hide_box")
	elif dlg != null:
		dlg.visible = false


func _near(kind: String) -> void:
	if _world == null or _player == null:
		return
	for item in _world.get_interactables():
		if str(item.get("kind", "")) == kind:
			_player.global_position = item["pos"] + Vector2(12.0, 12.0)
			return


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _save(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + "/" + name))
	print("SHOT ", name)


func _print_probe(tag: String) -> void:
	var frenzy: bool = _gm.is_in_frenzy()
	print("[probe] %s revive=%d frenzy=%s intox=%.1f hp=%d state=%s" % [
		tag, _gm.get_revive(), str(frenzy), float(_gs.intox), int(_gs.hp),
		str(_player.state) if _player != null else "n/a"])
