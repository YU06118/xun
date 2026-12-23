## 敌人战斗手感参数抽常量回归（headless）。
## 边界：攻击前摇/后摇/动作时长/突进参数必须落在命名常量（或 CSV），不允许散落在内联字面量。
## 运行：$G --headless --path . --script res://tests/test_enemy_combat_timing.gd

extends SceneTree

const EnemyScript = preload("res://scripts/battle/battle_enemy.gd")

var _pass: int = 0
var _fail: int = 0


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
	# 前摇 / 后摇 / 动作时长命名常量存在且为正
	_check("普通前摇常量 WINDUP_DEFAULT>0", float(EnemyScript.WINDUP_DEFAULT) > 0.0)
	_check("扫臂前摇常量 WINDUP_SPIN>0", float(EnemyScript.WINDUP_SPIN) > 0.0)
	_check("宽扫前摇常量 WINDUP_SWEEP>0", float(EnemyScript.WINDUP_SWEEP) > 0.0)
	_check("突进落地前摇常量 WINDUP_AFTER_CHARGE>0", float(EnemyScript.WINDUP_AFTER_CHARGE) > 0.0)
	_check("普通动作时长常量 ANIM_DEFAULT>0", float(EnemyScript.ANIM_DEFAULT) > 0.0)
	_check("重击动作时长常量 ANIM_HEAVY>0", float(EnemyScript.ANIM_HEAVY) > 0.0)
	_check("收招后摇常量 ENEMY_RECOVERY>0", float(EnemyScript.ENEMY_RECOVERY) > 0.0)
	_check("受击硬直常量 ENEMY_HITSTUN>0", float(EnemyScript.ENEMY_HITSTUN) > 0.0)
	# 突进调优常量
	_check("突进时长常量 CHARGE_DURATION>0", float(EnemyScript.CHARGE_DURATION) > 0.0)
	_check("突进速度倍率常量 CHARGE_SPEED_MULT>0", float(EnemyScript.CHARGE_SPEED_MULT) > 0.0)
	_check("突进最远距常量 CHARGE_RANGE_MAX>0", float(EnemyScript.CHARGE_RANGE_MAX) > 0.0)
	_check("突进冷却倍率常量 CHARGE_COOLDOWN_MULT>0", float(EnemyScript.CHARGE_COOLDOWN_MULT) > 0.0)
	_check("突进命中距离倍率常量 CHARGE_HIT_RANGE_MULT>0", float(EnemyScript.CHARGE_HIT_RANGE_MULT) > 0.0)

	# 实例默认值与常量一致，行为不随抽常量改变
	var e: Node2D = EnemyScript.new()
	e.configure({"id": "probe", "name": "probe", "kind": "normal", "max_hp": 100})
	_check("实例默认前摇对齐 WINDUP_DEFAULT", absf(float(e._windup_total) - float(EnemyScript.WINDUP_DEFAULT)) < 0.001)
	e.queue_free()
	_finish()
