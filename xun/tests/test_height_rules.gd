## B 方案 M0：HeightRules 纯函数核心测试
## 运行：$G --headless --path <xun> --script res://tests/test_height_rules.gd
## 覆盖：支撑面、单向落地、从平台走落、层高可达性、高度带重叠、影子缩放、数据表加载。

extends SceneTree

var _pass: int = 0
var _fail: int = 0

const JUMP_VELOCITY := 380.0
const GRAVITY := 1100.0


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


func _plat(id: String, x: float, y: float, w: float, h: float, layer: int) -> Dictionary:
	return {"platform_id": id, "x": x, "y": y, "w": w, "h": h, "layer": layer, "one_way": 1}


## 模拟一次起跳（可选二段跳），返回 {max_h, end_h, landed, landed_on, steps}。
func _simulate(pos: Vector2, platforms: Array, start_h: float, double_jump: bool) -> Dictionary:
	var z: float = start_h
	var vz: float = JUMP_VELOCITY
	var max_h: float = z
	var jumps: int = 1
	var landed: bool = false
	var landed_on: String = ""
	var steps: int = 0
	var dt: float = 1.0 / 60.0
	while steps < 600:
		steps += 1
		if double_jump and jumps == 1 and vz <= 0.0 and (start_h + 59.0 - z) < 1.0:
			# 在第一段跳接近顶点时接二段跳
			vz = JUMP_VELOCITY
			jumps = 2
		var res: Dictionary = HeightRules.resolve_vertical(pos, z, vz, dt, platforms, GRAVITY)
		z = float(res["z_height"])
		vz = float(res["vz"])
		max_h = maxf(max_h, z)
		if bool(res["landed"]):
			landed = true
			landed_on = str(res["platform_id"])
			break
	return {"max_h": max_h, "end_h": z, "landed": landed, "landed_on": landed_on, "steps": steps}


func _run() -> void:
	# ———— 1) 支撑面查询 ————
	var plats: Array = [
		_plat("l1a", 100, 100, 200, 150, 1),
		_plat("l1b", 300, 100, 200, 150, 1),
		_plat("l2", 220, 60, 200, 140, 2),
	]
	_check("无平台处支撑高度=0", is_equal_approx(HeightRules.support_height_at(plats, Vector2(0, 0), 0.0), 0.0))
	_check("站在 0 层时平台不构成脚下支撑（support=0）", is_equal_approx(HeightRules.support_height_at(plats, Vector2(150, 150), 0.0), 0.0))
	_check("站在 1 层时支撑=56", is_equal_approx(HeightRules.support_height_at(plats, Vector2(150, 150), 56.0), 56.0))
	_check("0 层单跳高度不足以直接站上 2 层：support(65.6)=56 而非 112", is_equal_approx(HeightRules.support_height_at(plats, Vector2(240, 120), 65.6), 56.0))
	_check("站在 1 层时脚下支撑仍是 56（2 层不算脚下支撑）", is_equal_approx(HeightRules.support_height_at(plats, Vector2(240, 120), 56.0), 56.0))
	_check("站在 2 层时支撑高度=112", is_equal_approx(HeightRules.support_height_at(plats, Vector2(240, 120), 112.0), 112.0))
	_check("超出 STEP_TOLERANCE 不能跨层（support=0 时 112 不可达）", is_equal_approx(HeightRules.support_height_at([plats[2]], Vector2(240, 90), 0.0), 0.0))
	var at2: Dictionary = HeightRules.get_platform_at(plats, Vector2(240, 90), 2)
	_check("get_platform_at 返回 2 层平台", str(at2.get("platform_id", "")) == "l2")
	_check("get_platform_at 错层返回空", HeightRules.get_platform_at(plats, Vector2(240, 90), 1).is_empty())

	# ———— 2) 垂直积分：单跳上 1 层 ————
	var p1: Array = [_plat("p1", 100, 100, 200, 150, 1)]
	var single: Dictionary = _simulate(Vector2(200, 180), p1, 0.0, false)
	_check("0 层单跳顶点约 65.6px（离散积分容差 4px）", absf(float(single["max_h"]) - 65.6) < 4.0)
	_check("0 层单跳可落到 1 层（56）", bool(single["landed"]) and is_equal_approx(float(single["end_h"]), 56.0) and str(single["landed_on"]) == "p1")

	# 单向平台：上升阶段穿过底面不落地
	var rise_z: float = 30.0
	var rise_vz: float = JUMP_VELOCITY
	var rise_landed: bool = false
	var rose_above: bool = false
	for i in 20:
		var rr: Dictionary = HeightRules.resolve_vertical(Vector2(200, 180), rise_z, rise_vz, 1.0 / 60.0, p1, GRAVITY)
		rise_z = float(rr["z_height"])
		rise_vz = float(rr["vz"])
		if bool(rr["landed"]):
			rise_landed = true
			break
		if rise_z > 56.0:
			rose_above = true
	_check("上升阶段穿过平台底面不落地且越过顶面", not rise_landed and rose_above)

	# ———— 3) 层高可达性：1 层单跳上 2 层、0 层二段跳上 2 层 ————
	var l2only: Array = [_plat("l2", 220, 60, 200, 140, 2)]
	var from1: Dictionary = _simulate(Vector2(300, 120), plats, 56.0, false)
	_check("1 层单跳可落到 2 层（112）", bool(from1["landed"]) and is_equal_approx(float(from1["end_h"]), 112.0) and str(from1["landed_on"]) == "l2")
	var ground_l2_single: Dictionary = _simulate(Vector2(300, 120), l2only, 0.0, false)
	_check("0 层单跳上不了 2 层（落在 0 层）", bool(ground_l2_single["landed"]) and is_equal_approx(float(ground_l2_single["end_h"]), 0.0))
	var ground_l2_double: Dictionary = _simulate(Vector2(300, 120), l2only, 0.0, true)
	_check("0 层二段跳可落到 2 层（112）", bool(ground_l2_double["landed"]) and is_equal_approx(float(ground_l2_double["end_h"]), 112.0) and str(ground_l2_double["landed_on"]) == "l2")

	# ———— 4) 从平台走出边缘下落：2 层 → 1 层 / 2 层 → 0 层 ————
	var off_to1: Array = []
	var z2: float = 112.0
	var vz2: float = 0.0
	var landed1 := false
	for i in 600:
		var r: Dictionary = HeightRules.resolve_vertical(Vector2(450, 150), z2, vz2, 1.0 / 60.0, plats, GRAVITY)
		z2 = float(r["z_height"])
		vz2 = float(r["vz"])
		if bool(r["landed"]):
			landed1 = true
			break
	_check("2 层走出边缘可落到下方 1 层（56）", landed1 and is_equal_approx(z2, 56.0))
	var off_to0: Array = [_plat("l1", 100, 100, 100, 100, 1)]
	var z3: float = 56.0
	var vz3: float = 0.0
	var landed0 := false
	for i in 600:
		var r2: Dictionary = HeightRules.resolve_vertical(Vector2(300, 150), z3, vz3, 1.0 / 60.0, off_to0, GRAVITY)
		z3 = float(r2["z_height"])
		vz3 = float(r2["vz"])
		if bool(r2["landed"]):
			landed0 = true
			break
	_check("走出 1 层边缘落回地面 0", landed0 and is_equal_approx(z3, 0.0))
	var stay: Dictionary = HeightRules.resolve_vertical(Vector2(150, 150), 56.0, 0.0, 1.0 / 60.0, plats, GRAVITY)
	_check("站在平台上静置仍落在原平台（不误判为 0 层）", bool(stay["landed"]) and is_equal_approx(float(stay["z_height"]), 56.0))

	# ———— 5) 高度带 ————
	_check("legacy_all 恒命中", HeightRules.height_band_ok(0.0, "legacy_all", 500.0, 76.0))
	_check("空标签按 legacy_all 命中", HeightRules.height_band_ok(0.0, "", 500.0, 76.0))
	_check("未知标签回落 legacy_all 命中", HeightRules.height_band_ok(0.0, "no_such_tag", 300.0, 76.0))
	_check("ground_melee 命中地面目标", HeightRules.height_band_ok(0.0, "ground_melee", 0.0, 76.0))
	_check("ground_melee 打不到跳起目标（z=60>52）", not HeightRules.height_band_ok(0.0, "ground_melee", 60.0, 76.0))
	_check("ground_melee 低空（z=30）仍命中", HeightRules.height_band_ok(0.0, "ground_melee", 30.0, 76.0))
	_check("slam 命中地面目标", HeightRules.height_band_ok(0.0, "slam", 0.0, 76.0))
	_check("slam 打不到跳起目标（z=40>36）", not HeightRules.height_band_ok(0.0, "slam", 40.0, 76.0))
	_check("low_sweep 命中单跳顶点目标（z=65.6≤88）", HeightRules.height_band_ok(0.0, "low_sweep", 65.6, 76.0))
	_check("low_sweep 打不到跑到 2 层目标（z=112）", not HeightRules.height_band_ok(0.0, "low_sweep", 112.0, 76.0))
	_check("anti_air 不误伤地面目标（0~76 vs 80~180）", not HeightRules.height_band_ok(0.0, "anti_air", 0.0, 76.0))
	_check("anti_air 命中跳跃目标（z=65.6）", HeightRules.height_band_ok(0.0, "anti_air", 65.6, 76.0))
	_check("anti_air 命中 1 层站立目标（z=56）", HeightRules.height_band_ok(0.0, "anti_air", 56.0, 76.0))
	_check("air_attack 在攻击者高度附近命中（h=60, target z=56）", HeightRules.height_band_ok(60.0, "air_attack", 56.0, 76.0))
	_check("air_attack 打不到低层地面目标（h=120, target z=0）", not HeightRules.height_band_ok(120.0, "air_attack", 0.0, 76.0))
	_check("字典配置行：ground_melee 自定义 rel_min/rel_max（0~30）不命中 z=40", not HeightRules.height_band_ok(0.0, {"height_tag": "ground_melee", "rel_min": 0, "rel_max": 30}, 40.0, 76.0))
	_check("slam / anti_air 为支撑面相对标签", HeightRules.is_support_relative("slam") and HeightRules.is_support_relative("anti_air") and not HeightRules.is_support_relative("ground_melee"))
	_check("身体高度：普通 64 / 精英 76 / Boss 110", is_equal_approx(HeightRules.body_height_for_kind("normal"), 64.0) and is_equal_approx(HeightRules.body_height_for_kind("elite"), 76.0) and is_equal_approx(HeightRules.body_height_for_kind("boss"), 110.0))

	# ———— 6) 投影与影子 ————
	_check("project_visual 按 -z_height 上移", HeightRules.project_visual(Vector2(10, 20), 56.0) == Vector2(10, -36.0))
	_check("影子缩放：贴地 1.0", is_equal_approx(HeightRules.shadow_scale(56.0, 56.0), 1.0))
	_check("影子缩放：高度差 110 时约 0.5", absf(HeightRules.shadow_scale(110.0, 0.0) - 0.5) < 0.001)
	_check("影子缩放下限 0.45", is_equal_approx(HeightRules.shadow_scale(400.0, 0.0), 0.45))

	# ———— 7) 数据表加载 ————
	var world_plats: Array = HeightRules.load_area_platforms("area_01", "world")
	_check("platforms 表 area_01/world 加载 3 个平台", world_plats.size() == 3)
	var battle_plats: Array = HeightRules.load_area_platforms("area_01", "battle")
	_check("platforms 表 area_01/battle 加载 2 个平台", battle_plats.size() == 2)
	if not world_plats.is_empty():
		var first: Dictionary = world_plats[0]
		_check("标准化平台含 rect/layer/height", first.has("rect") and first["rect"] is Rect2 and int(first.get("layer", -1)) == 1 and is_equal_approx(float(first.get("height", 0.0)), 56.0))
	_check("不存在的区域返回空数组且不崩", HeightRules.load_area_platforms("no_such_area", "world").is_empty())
	_check("b7h 占位行无标签时回退 legacy_all", str(HeightRules.move_profile("b7h_placeholder").get("height_tag", "")) == "legacy_all")
	_check("未知 move_id 回退 legacy_all", str(HeightRules.move_profile("enemy:123:1").get("height_tag", "")) == "legacy_all")

	_finish()