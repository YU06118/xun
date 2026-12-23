## 《醺》Demo 流程：探索奖励四档门槛与跃迁回归（headless）
## 结构稿四档：≥25% 属性道具 / ≥50% 全图标记 / ≥75% 枯井洞府 / 100% 残酿+二段跳+守祠人。
## 运行：$G --headless --path <xun> --script res://tests/test_demo_explore_tier.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var gs := root.get_node_or_null("GameState")
	_check("GameState 已就绪", gs != null)
	if gs == null:
		_finish()
		return

	# ① 四档门槛（area_01 总量 24）
	_check("0/24 未达奖励档", gs.explore_reward_tier(0, 24) == 0)
	_check("5/24 未达第一档", gs.explore_reward_tier(5, 24) == 0)
	_check("6/24 达第一档(25%)", gs.explore_reward_tier(6, 24) == 1)
	_check("12/24 达第二档(50%)", gs.explore_reward_tier(12, 24) == 2)
	_check("18/24 达第三档(75%)", gs.explore_reward_tier(18, 24) == 3)
	_check("24/24 达第四档(100%)", gs.explore_reward_tier(24, 24) == 4)
	_check("总数 ≤0 回落未达档", gs.explore_reward_tier(5, 0) == 0)

	# ② 展示档 explore_tier 不受奖励档改动影响（0/30/70 阈值）
	_check("展示档 0/100 未访", gs.explore_tier(0, 100) == 0)
	_check("展示档 30/100 粗探", gs.explore_tier(30, 100) == 1)
	_check("展示档 70/100 深访", gs.explore_tier(70, 100) == 2)
	_check("展示档 100/100 尽览", gs.explore_tier(100, 100) == 3)

	_finish()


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
