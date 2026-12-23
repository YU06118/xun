## B 方案 M1/M2 玩家侧高度分层验收测试
## 运行：$G --headless --path <xun> --script res://tests/test_player_height.gd
## 覆盖：站平台可格挡、0 层单跳上 1 层、1 层单跳上 2 层、0 层二段跳上 2 层、
## 走出边缘下落（2 层落回 1 层 / 1 层落回 0 层）、空中翻滚不改 vz 且无敌帧同档、
## take_damage height_ok 闸门、height_system_enabled=false 回落旧行为。

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _p: Node = null
var _plats: Array = []

# 平台几何（data/world/platforms.csv, area_01/world）
# p_a1_w1: x[1060,1280] y[760,910] 层1(56)
# p_a1_w2: x[1280,1500] y[760,910] 层1(56)
# p_a1_w3: x[1200,1420] y[700,840] 层2(112)
const POS_W1 := Vector2(1170, 830)   # 仅 w1
const POS_OVERLAP := Vector2(1350, 800)  # w2 ∩ w3
const POS_W2_ONLY := Vector2(1450, 830)  # 仅 w2
const POS_OFF_W2 := Vector2(1550, 830)   # 出 w2 落 0 层
const POS_OFF_W3_ON_W2 := Vector2(1450, 800)  # 出 w3 仍在 w2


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


func _wait_seconds(sec: float) -> void:
	var frames: int = maxi(1, int(ceil(sec * 60.0)))
	for i in frames:
		await physics_frame


## 等待落地（最多 2 秒）；返回是否在超时前落地。
func _wait_land() -> bool:
	for i in 120:
		await physics_frame
		if not _p.is_airborne:
			return true
	return false


func _reset_player(pos: Vector2) -> void:
	_p.reset_state(pos)
	_p.set_platforms(_plats)
	_p._invincible_timer = 0.0
	_p._dodge_timer = 0.0
	_p._air_dodge_timer = 0.0
	_p._hit_stun = 0.0
	_p.hp = _p.max_hp
	_p.mp = _p.max_mp


func _run() -> void:
	InputSetup.ensure_actions()
	_plats = HeightRules.load_area_platforms("area_01", "world")
	_check("platforms 表 area_01/world 加载 3 个平台", _plats.size() == 3)

	var packed: PackedScene = load("res://scenes/player.tscn")
	_check("player.tscn 可加载", packed != null)
	if packed == null:
		_finish()
		return
	_p = packed.instantiate()
	root.add_child(_p)
	await physics_frame
	await physics_frame

	# ———————————————— 1) 站在 1 层平台：不算空中，可格挡 ————————————————
	_reset_player(POS_W1)
	_p.notify_grounded(56.0)
	_check("站在 1 层平台：is_airborne=false", not _p.is_airborne)
	_check("站在 1 层平台：is_in_air=false", not _p.is_in_air())
	_check("站在 1 层平台：can_block() 成立", _p.can_block())
	_check("站在 1 层平台：支撑高度≈56", is_equal_approx(_p.support_height, 56.0))

	# ———————————————— 2) 0 层单跳落到 1 层 ————————————————
	_reset_player(POS_W1)
	var land1: bool = _p.try_jump()
	_check("0 层地面起跳成功", land1)
	land1 = await _wait_land()
	_check("2 秒内落地（1 层）", land1)
	_check("0 层单跳落到 1 层 z_height≈56", is_equal_approx(_p.z_height, 56.0))
	_check("落地后 is_airborne=false", not _p.is_airborne)
	_check("落地后支撑高度≈56", is_equal_approx(_p.support_height, 56.0))

	# ———————————————— 3) 1 层单跳上 2 层 ————————————————
	_reset_player(POS_OVERLAP)
	_p.notify_grounded(56.0)
	_p.try_jump()
	var land2: bool = await _wait_land()
	_check("2 秒内落地（2 层）", land2)
	_check("1 层单跳落到 2 层 z_height≈112", is_equal_approx(_p.z_height, 112.0))
	_check("2 层落地后支撑高度≈112", is_equal_approx(_p.support_height, 112.0))

	# ———————————————— 4) 0 层二段跳上 2 层 ————————————————
	_reset_player(POS_OVERLAP)
	_p.set_double_jump_unlocked(true)
	_p.try_jump()
	await _wait_seconds(0.32)  # 接近第一段顶点接二段跳
	var double_ok: bool = _p.try_jump()
	_check("空中二段跳成功", double_ok)
	var land3: bool = await _wait_land()
	_check("2 秒内落地（二段跳 2 层）", land3)
	_check("0 层二段跳落到 2 层 z_height≈112", is_equal_approx(_p.z_height, 112.0))
	_check("二段跳落地后支撑高度≈112", is_equal_approx(_p.support_height, 112.0))

	# ———————————————— 5a) 走出 1 层边缘，落回 0 层 ————————————————
	_reset_player(POS_W2_ONLY)
	_p.notify_grounded(56.0)
	_p.global_position = POS_OFF_W2
	await _wait_seconds(0.3)
	_check("走出 1 层边缘后离地", _p.is_airborne)
	var land4: bool = await _wait_land()
	_check("落回 0 层（2 秒内）", land4 and is_equal_approx(_p.z_height, 0.0))

	# ———————————————— 5b) 走出 2 层边缘，仍在 1 层平台上 → 落回 56 ————————————————
	_reset_player(POS_OVERLAP)
	_p.notify_grounded(112.0)
	_p.global_position = POS_OFF_W3_ON_W2
	await _wait_seconds(0.3)
	_check("走出 2 层边缘后离地", _p.is_airborne)
	var land5: bool = await _wait_land()
	_check("落到下方 1 层 z_height≈56", land5 and is_equal_approx(_p.z_height, 56.0))
	_check("落回 1 层后支撑高度≈56", is_equal_approx(_p.support_height, 56.0))

	# ———————————————— 6) 空中翻滚不改 vz；无敌帧与地面翻滚同档 ————————————————
	_reset_player(Vector2(300, 300))
	_p.try_jump()
	var vz_before: float = _p.vz
	var air_ok: bool = _p.try_air_dodge(Vector2.RIGHT)
	_check("空中可触发空中翻滚", air_ok)
	_check("空中翻滚不改变垂直速度 vz", is_equal_approx(_p.vz, vz_before))
	_check("空中翻滚无敌帧与地面同难度档（normal 0.30）",
		is_equal_approx(_p.get_dodge_iframe(), _p.DIFFICULTY_IFRAMES["normal"]))
	_p.notify_grounded()
	_check("地面翻滚无敌帧同档", is_equal_approx(_p.get_dodge_iframe(), 0.30))

	# ———————————————— 7) take_damage：height_ok 闸门 ————————————————
	_reset_player(Vector2(300, 300))
	_p.is_blocking = false
	var before: int = _p.hp
	_p.take_damage(100, Vector2(100, 0), {"kind": "normal", "height_ok": false})
	_check("height_ok=false 不扣血", _p.hp == before)
	_check("height_ok=false 不触发受击硬直", _p._hit_stun <= 0.0)
	_check("height_ok=false 不增加格挡值", _p.block_stacks == 0)
	_p.take_damage(100, Vector2(100, 0), {"kind": "normal", "height_ok": true})
	_check("height_ok=true 照常扣血", _p.hp < before)
	# 不传 height_ok 时默认放行
	_p._hit_stun = 0.0
	_p.hp = _p.max_hp
	before = _p.hp
	_p.take_damage(100, Vector2(100, 0), {"kind": "normal"})
	_check("不传 height_ok 照常扣血", _p.hp < before)

	# ———————————————— 8) height_system_enabled=false：行为同旧版，跳回落 0 ————————————————
	_reset_player(POS_W1)
	_p.height_system_enabled = false
	_p.try_jump()
	var land6: bool = await _wait_land()
	_check("关闭高度系统后跳回落 0 层", land6 and is_equal_approx(_p.z_height, 0.0))
	_check("关闭高度系统后支撑面保持 0", is_equal_approx(_p.support_height, 0.0))

	root.remove_child(_p)
	_p.queue_free()
	_finish()
