## 《醺》HD 氛围/后处理参数档位检查（headless）。
## 约束：手感/画面参数抽常量；低画质关颗粒/宣纸纹，中高画质保留克制强度；
## 环境粒子强度由画质档与模式共同驱动；不改醉意状态机。
## 运行：$G --headless --path <xun> --script res://tests/test_hd_pixel_atmosphere.gd

extends SceneTree

const Atmosphere := preload("res://scripts/fx/atmosphere.gd")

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
	quit(_fail)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 画质三档键齐全且参数为显式常量
	var tiers: Array = ["low", "medium", "high"]
	for tier in tiers:
		_check("画质档存在: " + tier, Atmosphere.QUALITY_TABLE.has(tier))
		var row: Dictionary = Atmosphere.QUALITY_TABLE.get(tier, {})
		for key in ["ambient", "grain", "paper", "post_scale"]:
			_check("档位参数齐全: %s.%s" % [tier, key], row.has(key))

	# 低画质：颗粒/宣纸纹关闭，环境粒子关闭
	var low: Dictionary = Atmosphere.QUALITY_TABLE["low"]
	_check("低画质关闭颗粒", float(low.get("grain", 1.0)) == 0.0)
	_check("低画质关闭宣纸纹", float(low.get("paper", 1.0)) == 0.0)
	_check("低画质关闭环境粒子", float(low.get("ambient", 1.0)) == 0.0)

	# 中/高画质：全屏颗粒/宣纸纹大幅压低（材质噪点只保留在地块图集内，不再全屏覆盖）
	for tier in ["medium", "high"]:
		var row: Dictionary = Atmosphere.QUALITY_TABLE[tier]
		_check("%s 全屏颗粒强度极低（≤0.008）" % tier, float(row.get("grain", 1.0)) <= 0.008)
		_check("%s 全屏宣纸纹强度极低（≤0.008）" % tier, float(row.get("paper", 1.0)) <= 0.008)
		_check("%s 环境粒子强度在 0~1" % tier, float(row.get("ambient", 1.0)) >= 0.0 and float(row.get("ambient", 1.0)) <= 1.0)

	# 默认常量即低颗粒：全屏颗粒/纸纹不在默认档留强噪点
	_check("默认颗粒常量极低（≤0.008）", Atmosphere.GRAIN_STRENGTH <= 0.008)
	_check("默认纸纹常量极低（≤0.008）", Atmosphere.PAPER_STRENGTH <= 0.008)

	# 模式表环境粒子系数齐全（menu/world/battle/panel/pause/dialogue）
	for mode in ["menu", "world", "battle", "panel", "pause", "dialogue"]:
		_check("模式含环境粒子系数: " + mode, Atmosphere.MODE_TABLE.has(mode))

	# 平滑逼近速度抽常量，不在逐帧逻辑里写死手感数字
	_check("醉意逼近速度为正", Atmosphere.APPROACH_INTOX > 0.0)
	_check("反打逼近速度为正", Atmosphere.APPROACH_RETRIB > 0.0)
	_check("低血逼近速度为正", Atmosphere.APPROACH_LOW_HP > 0.0)
	_check("残酿逼近速度为正", Atmosphere.APPROACH_SOUL > 0.0)
	_check("环境逼近速度为正", Atmosphere.APPROACH_AMBIENT > 0.0)
	_check("边缘逼近速度为正", Atmosphere.APPROACH_EDGE > 0.0)

	_finish()
