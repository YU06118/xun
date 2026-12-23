## 《醺》Demo 流程：加载页节奏 / 进度 / 淡出 / 防连跳回归（headless，实例化 LoadingPage）
## 覆盖：最短时长内单帧/连按不跳过；进度条随时间增长；入场淡入；最短时长后可推进。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_loading_page.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _page: CanvasLayer = null
var _finished_count: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var script := load("res://scripts/ui/loading_page.gd") as GDScript
	if script == null:
		_check("loading_page.gd 可加载", false)
		_finish()
		return
	_page = script.new() as CanvasLayer
	root.add_child(_page)
	_page.finished.connect(_on_finished)

	# 1) 打开后进度近 0；最短时长内立即推进，不应关闭、不应发出 finished。
	_page.open()
	_check("打开后进度未走完", _page.progress_ratio() < 0.5)
	_page.advance()
	await process_frame
	_check("最短时长内连按不跳过", bool(_page.call("is_open")) and _finished_count == 0)

	# 2) 走完最短时长后，进度接近 1；此时推进应关闭并发出 finished。
	await create_timer(_page.MIN_DURATION + 0.15).timeout
	_check("进度随时间增长到底", _page.progress_ratio() >= 0.99)
	_page.advance()
	await process_frame
	_check("最短时长后可推进关闭", not bool(_page.call("is_open")) and _finished_count == 1)

	# 3) 入场淡入：重新打开瞬间应偏透明，随后一帧变淡。
	_page.open()
	_check("入场初始偏透明", _page.fade_alpha() <= 0.01)
	await process_frame
	_check("入场淡入进行中", _page.fade_alpha() > 0.0)

	_finish()


func _on_finished() -> void:
	_finished_count += 1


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
