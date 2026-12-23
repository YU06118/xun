## 《醺》Demo 流程：序章 / 章节卡打字机与快进回归（headless，实例化 StoryOverlay）
## 覆盖：打开进入打字中；打字中第一次推进只补全当前页、不跳整页；打完后翻页；跳过按钮直接结束。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_prologue_typewriter.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _overlay: CanvasLayer = null
var _closed_count: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var script := load("res://scripts/ui/story_overlay.gd") as GDScript
	if script == null:
		_check("story_overlay.gd 可加载", false)
		_finish()
		return
	_overlay = script.new() as CanvasLayer
	root.add_child(_overlay)
	_overlay.story_closed.connect(_on_closed)

	var slides := [
		{"title": "第一页", "text": "这是序章第一段需要逐字打出的正文。"},
		{"title": "第二页", "text": "这是序章第二段，翻页后重新进入打字。"},
	]
	_overlay.open_prologue(slides)
	_check("打开后处于打字中", _overlay.is_typing())
	_check("打字尚未完成", _overlay.typed_ratio() < 1.0)

	# 打字中第一次推进：只补全当前页，不翻页。
	_overlay.next_slide()
	await process_frame
	_check("打字中推进不跳整页", _overlay.current_slide_index() == 0)
	_check("当前页已补全", _overlay.typed_ratio() >= 0.99)
	_check("补全后不再打字", not _overlay.is_typing())

	# 打完后推进：翻到第二页，重新打字。
	_overlay.next_slide()
	await process_frame
	_check("补全后推进翻到第二页", _overlay.current_slide_index() == 1)
	_check("第二页重新进入打字中", _overlay.is_typing())

	# 跳过：直接结束并发 story_closed。
	_overlay.skip_prologue()
	await process_frame
	_check("跳过直接结束", not bool(_overlay.call("is_open")) and _closed_count == 1)

	_finish()


func _on_closed() -> void:
	_closed_count += 1


func _finish() -> void:
	_print_result()
	quit(1 if _fail > 0 else 0)


func _check(label: String, cond: bool) -> void:
	if cond:
		_pass += 1
		print("PASS ", label)
	else:
		_fail += 1
		print("FAIL ", label)


func _print_result() -> void:
	print("RESULT pass=%d fail=%d" % [_pass, _fail])
