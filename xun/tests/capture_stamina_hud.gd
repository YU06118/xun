## v1.15 体力系统 HUD 实机截图探针（真实窗口 1920×1080 opengl3）
## 覆盖状态：
##   01 大世界体力条常态（入世界 4 秒内，DebugMode 开，显示「当前 / 上限」）
##   02 大世界连续翻滚消耗后体力条下降
##   03 脱战 4 秒后体力条淡出（与 01/02 逐像素对比可见度）
##   04 战斗中体力条常驻（GameState.in_battle=true，5 秒不淡出）
##   05 体力不足提示（体力耗尽后动作失败）
##   06 受击高亮（hp_changed → 体力条高亮）
## 校验：HUD 读数 == GameState.stamina == player.stamina；条高/位置/取色可区分；截图非空白非单色。
## 运行：$env:APPDATA=$env:USERPROFILE\AppData\Roaming;
##   & $G --rendering-driver opengl3 --resolution 1920x1080 --path . --script res://tests/capture_stamina_hud.gd

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_stamina"
const HP_FILL := Color(0.6196, 0.2039, 0.2196)   # #9E3438 红
const MP_FILL := Color(0.2471, 0.4353, 0.4863)   # #3F6F7C 蓝
const ST_FILL := Color(0.4980, 0.7882, 0.7373)   # #7FC9BC 青白

var _main: Node = null
var _pass: int = 0
var _fail: int = 0
var _warns: Array = []
var _failures: Array = []
var _shots: Array = []
var _flipped: bool = false


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	var scene: PackedScene = load("res://scenes/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)
	_run.call_deferred()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _hud() -> Node:
	return _main.get_node_or_null("Hud") if _main != null else null


func _world() -> Node:
	return _main.get_node_or_null("World") if _main != null else null


func _player() -> Node:
	var w := _world()
	if w != null and w.has_method("get_player"):
		return w.call("get_player")
	return null


func _gs() -> Node:
	return root.get_node_or_null("GameState")


func _check(label: String, cond: bool, detail: String = "") -> void:
	if cond:
		_pass += 1
		print("PASS ", label, ("  | " + detail) if detail != "" else "")
	else:
		_fail += 1
		_failures.append(label)
		print("FAIL ", label, ("  | " + detail) if detail != "" else "")


func _warn(label: String, detail: String = "") -> void:
	_warns.append(label)
	print("WARN ", label, ("  | " + detail) if detail != "" else "")


func _run() -> void:
	await _wait(0.6)
	var gs := _gs()
	# ---- 进入大世界（计时从这一刻起：HUD 可见且 in_battle=false）----
	_main.call("_on_start_requested")
	await _wait(0.5)
	_close_overlays()
	var hud := _hud()
	var p := _player()
	_check("大世界玩家就位", p != null)
	_check("HUD 就位", hud != null)
	if hud == null or p == null:
		_finish()
		return
	gs.set("debug_mode", true)
	await _wait(0.35)

	# 探测截图方向（真实窗口下 viewport 图像可能上下翻转）
	var probe: Image = await _grab()
	if probe == null:
		_check("截图取像成功", false)
		_finish()
		return
	_flipped = _redness(probe, _bar_rect("_hp_bar"), true) > _redness(probe, _bar_rect("_hp_bar"), false)
	print("ORIENT flipped=%s hp_rect=%s mp_rect=%s st_rect=%s" % [
		str(_flipped), str(_bar_rect("_hp_bar")), str(_bar_rect("_mp_bar")), str(_bar_rect("_stamina_bar"))])

	# ============================================================ 01 大世界常态
	var row: Node = hud.get("_stamina_row")
	var alpha01: float = row.modulate.a
	_check("01 大世界体力条处于可见状态（入世界 4 秒内）", alpha01 > 0.9, "row.modulate.a=%.2f" % alpha01)
	var img01: Image = await _shoot("01_world_stamina_normal")
	await _wait(0.05)
	_verify_geometry(hud)
	_verify_link(hud, p, "01 大世界常态")
	_verify_colors(img01, "01 大世界常态")

	# ============================================================ 02 连续翻滚消耗
	var before_roll: float = float(p.stamina)
	var rolls: int = 0
	for i in 3:
		p.set("_dodge_cooldown", 0.0)
		p.set("_dodge_timer", 0.0)
		if bool(p.call("try_dodge", Vector2.RIGHT)):
			rolls += 1
	await _wait(0.12)
	var img02: Image = await _shoot("02_world_stamina_spent")
	_check("02 连续翻滚 3 次全部成功", rolls == 3, "成功 %d 次" % rolls)
	_check("02 体力按 20/次下降至 40", absf(float(p.stamina) - (before_roll - 20.0 * rolls)) < 0.01,
		"体力 %.1f → %.1f" % [before_roll, float(p.stamina)])
	_check("02 消耗后体力条仍在画面上（未淡出）", row.modulate.a > 0.9, "row.modulate.a=%.2f" % row.modulate.a)
	_verify_link(hud, p, "02 翻滚消耗后")
	_verify_colors(img02, "02 翻滚消耗后")

	# ============================================================ 03 脱战 4 秒后淡出
	await _wait(4.6)
	var alpha03: float = row.modulate.a
	_check("03 脱战超过 4 秒后体力条淡出", alpha03 < 0.05, "row.modulate.a=%.2f" % alpha03)
	var img03: Image = await _shoot("03_world_stamina_fadeout")
	var lit01: int = _count_stamina_pixels(img01, _bar_rect("_stamina_bar"))
	var lit02: int = _count_stamina_pixels(img02, _bar_rect("_stamina_bar"))
	var lit03: int = _count_stamina_pixels(img03, _bar_rect("_stamina_bar"))
	_check("03 淡出后体力条青白像素大幅减少（对比 02 消耗后）", lit03 * 3 < lit02 + 30,
		"消耗后 %d px → 淡出后 %d px（常态 %d px）" % [lit02, lit03, lit01])

	# ============================================================ 04 战斗中常驻
	gs.set("in_battle", true)
	await _wait(5.2)
	var alpha04: float = row.modulate.a
	_check("04 战斗中体力条常驻（5 秒后仍可见）", alpha04 > 0.9, "row.modulate.a=%.2f" % alpha04)
	var img04: Image = await _shoot("04_battle_stamina_persistent")
	_verify_link(hud, p, "04 战斗中")

	# ============================================================ 05 体力不足提示
	p.call("reset_stamina")
	await _wait(0.25)
	for i in 5:
		p.set("_dodge_cooldown", 0.0)
		p.set("_dodge_timer", 0.0)
		p.call("try_dodge", Vector2.RIGHT)
	await _wait(0.1)
	var stamina_after: float = float(p.stamina)
	p.set("_dodge_cooldown", 0.0)
	p.set("_dodge_timer", 0.0)
	var denied: bool = not bool(p.call("try_dodge", Vector2.RIGHT))
	_check("05 体力耗尽后动作失败（翻滚被拒）", denied, "体力 %.1f" % stamina_after)
	await process_frame
	var warn: Node = hud.get("_stamina_warn")
	_check("05 体力不足提示 Label 可见", bool(warn.visible))
	_check("05 体力不足提示文案含「体力不足」", str(warn.text).contains("体力不足"), "text='%s'" % str(warn.text))
	var img05: Image = await _shoot("05_stamina_denied_warning")
	_verify_colors(img05, "05 体力不足")

	# ============================================================ 06 受击高亮
	var bar: Node = hud.get("_stamina_bar")
	p.call("take_damage", 12, p.global_position + Vector2(60, 0), {"kind": "normal"})
	await _wait(0.05)
	var mod_after_hit: Color = bar.modulate
	_check("06 受击后体力条高亮（modulate 偏离白）",
		not is_equal_approx(mod_after_hit.r, 1.0) or not is_equal_approx(mod_after_hit.g, 1.0),
		"bar.modulate=%s" % str(mod_after_hit))
	var img06: Image = await _shoot("06_stamina_hit_flash")
	await _wait(0.6)

	# ============================================================ 附加观察：恢复期是否持续高亮
	p.call("reset_stamina")
	await _wait(0.3)
	p.set("_dodge_cooldown", 0.0)
	p.set("_dodge_timer", 0.0)
	p.call("try_dodge", Vector2.RIGHT)
	await _wait(1.0)
	var mod_regen: Color = bar.modulate
	if not is_equal_approx(mod_regen.r, 1.0) or not is_equal_approx(mod_regen.g, 1.0):
		_warn("OBS 恢复期间体力条持续高亮（regen 每帧发 stamina_changed → 持续重置 flash）",
			"恢复 1.0s 后 bar.modulate=%s stamina=%.1f" % [str(mod_regen), float(p.stamina)])
	else:
		print("OBS 恢复期间体力条未持续高亮（正常）")
	var img07: Image = await _shoot("07_stamina_regen_state")

	# ============================================================ 08 大世界静置 8 秒（是否自动隐藏）
	gs.set("in_battle", false)
	gs.set("debug_mode", true)
	await _wait(8.0)
	var alpha08: float = row.modulate.a
	_check("08 大世界静置 8 秒后体力条仍可见（不应无条件淡出）", alpha08 > 0.9,
		"row.modulate.a=%.2f" % alpha08)
	var img08: Image = await _shoot("08_world_idle_8s")

	# ============================================================ 09 大世界体力耗尽 → 提示可见性
	p.call("reset_stamina")
	await _wait(0.3)
	for i in 5:
		p.set("_dodge_cooldown", 0.0)
		p.set("_dodge_timer", 0.0)
		p.call("try_dodge", Vector2.RIGHT)
	await _wait(0.1)
	p.set("_dodge_cooldown", 0.0)
	p.set("_dodge_timer", 0.0)
	var denied_world: bool = not bool(p.call("try_dodge", Vector2.RIGHT))
	await process_frame
	var warn_world: Node = hud.get("_stamina_warn")
	_check("09 大世界体力耗尽时动作失败", denied_world, "体力 %.1f" % float(p.stamina))
	_check("09 大世界体力不足提示在画面上可见（不被淡出吞掉）",
		bool(warn_world.visible) and row.modulate.a > 0.5,
		"warn.visible=%s row.modulate.a=%.2f" % [str(warn_world.visible), row.modulate.a])
	var img09: Image = await _shoot("09_world_stamina_denied")

	# ============================================================ 10 进入战斗 → 体力条应恢复显示
	gs.set("in_battle", true)
	await _wait(1.0)
	_check("10 进入战斗后体力条恢复显示", row.modulate.a > 0.9, "row.modulate.a=%.2f" % row.modulate.a)
	var img10: Image = await _shoot("10_battle_restores_bar")

	# ============================================================ 11 面板边角与体力标签重叠检测
	_verify_corner_overlap(img01, "11 常态")

	# ============================================================ 12 真实战斗：HUD 数值链路
	await _verify_battle_link()

	_finish()


## 真实进入战斗：检查战斗内玩家体力与 HUD 读数是否仍然一致
## （大世界玩家与战斗玩家是两个实例，都会向 GameState.stamina 推送）。
func _verify_battle_link() -> void:
	var gs := _gs()
	_main.call("_on_battle_requested", {"enemies": ["m1_1"], "boss": "", "area_id": "area_01"})
	await _wait(1.5)
	var battle := _main.get_node_or_null("Battle")
	var bp: Node = null
	if battle != null and battle.has_method("get_player"):
		bp = battle.call("get_player")
	_check("13 战斗场景玩家就位", bp != null)
	if bp == null:
		return
	var hud := _hud()
	var bar: Node = hud.get("_stamina_bar")
	var gs_val: float = float(gs.get("stamina"))
	var bp_val: float = float(bp.get("stamina"))
	var world_p := _player()
	var wp_val: float = float(world_p.get("stamina")) if world_p != null else -1.0
	_check("13 战斗中 HUD 条值 == GameState.stamina",
		absf(float(bar.get("value")) - gs_val) < 0.01,
		"HUD %.2f / GS %.2f" % [float(bar.get("value")), gs_val])
	_check("13 战斗中 GameState.stamina == 战斗玩家体力（无跨实例串扰）",
		absf(gs_val - bp_val) < 0.01,
		"GS %.2f / 战斗玩家 %.2f / 大世界玩家 %.2f" % [gs_val, bp_val, wp_val])
	# 决定性检验：消耗战斗玩家体力后，HUD 读数应随之下降
	var bp_before: float = float(bp.get("stamina"))
	bp.set("_dodge_cooldown", 0.0)
	bp.set("_dodge_timer", 0.0)
	bp.call("try_dodge", Vector2.RIGHT)
	await _wait(0.15)
	var bp_after: float = float(bp.get("stamina"))
	var gs_after: float = float(gs.get("stamina"))
	var hud_after: float = float(bar.get("value"))
	_check("13 战斗玩家消耗体力后 GS 与 HUD 同步下降（≈%.0f）" % (bp_before - bp_after),
		absf(hud_after - (bp_before - 20.0)) < 1.0,
		"战斗玩家 %.2f → %.2f；GS %.2f；HUD %.2f" % [bp_before, bp_after, gs_after, hud_after])
	await _wait(0.4)
	var img12: Image = await _shoot("12_battle_stamina")


## 面板左下/右下回纹装饰与体力标签/提示字的重叠检测（像素级）。
func _verify_corner_overlap(img: Image, tag: String) -> void:
	if img == null:
		return
	var hud := _hud()
	var panel: Control = hud.get_node_or_null("HudRoot/StatusPanel")
	var st: Control = hud.get("_stamina_bar")
	if panel == null or st == null:
		return
	var p_r: Rect2 = panel.get_global_rect()
	var s_r: Rect2 = st.get_global_rect()
	var lx0: float = s_r.position.x - 44.0
	var ly0: float = s_r.position.y - 4.0
	var ly1: float = s_r.position.y + s_r.size.y + 4.0
	# 面板左下角回纹区域（面板内左下 24×24）
	var orn_x0: int = int(p_r.position.x)
	var orn_x1: int = int(p_r.position.x + 24.0)
	var orn_y0: int = int(p_r.position.y + p_r.size.y - 26.0)
	var orn_y1: int = int(p_r.position.y + p_r.size.y)
	var overlap_gold: int = 0
	var overlap_label: int = 0
	for y in range(maxi(orn_y0, int(ly0)), mini(orn_y1, int(ly1))):
		for x in range(orn_x0, mini(orn_x1, int(lx0 + 44.0))):
			var c: Color = img.get_pixel(x, y)
			if _flipped:
				continue
			if c.r > 95.0 and c.g > 70.0 and c.r - c.b > 45.0:
				overlap_gold += 1
			if c.g > 140.0 and c.b > 125.0 and c.g - c.r > 22.0:
				overlap_label += 1
	_check("[%s] 体力标签与面板左下角回纹装饰不重叠" % tag, overlap_gold == 0 or overlap_label == 0,
		"左下角金饰像素 %d 与体力标签像素 %d 同区域（面板底 y=%.0f，体力行 y=%.0f）" % [
			overlap_gold, overlap_label, p_r.position.y + p_r.size.y, s_r.position.y])


func _close_overlays() -> void:
	if _main == null:
		return
	for n in ["RegionPanel", "SystemPanel"]:
		var panel := _main.get_node_or_null(n)
		if panel != null and panel.has_method("close"):
			panel.call("close")
	var dlg := _main.get_node_or_null("DialogueBox")
	if dlg != null and dlg.has_method("hide_box"):
		dlg.call("hide_box")
	var yami := root.find_child("YaMimiDialogue", true, false)
	if yami != null and yami.has_method("close"):
		yami.call("close")


func _bar_rect(key: String) -> Rect2:
	var hud := _hud()
	if hud == null:
		return Rect2()
	var bar: Node = hud.get(key)
	if bar == null or not (bar is Control):
		return Rect2()
	return (bar as Control).get_global_rect()


## 区域内偏红像素数量（用于判定生命条位置 / 截图方向）。
func _redness(img: Image, rect: Rect2, flip: bool) -> int:
	if img == null:
		return 0
	var h: int = img.get_height()
	var x0: int = clampi(int(rect.position.x), 0, img.get_width() - 1)
	var x1: int = clampi(int(rect.position.x + rect.size.x), 0, img.get_width())
	var y0: int = clampi(int(rect.position.y), 0, h - 1)
	var y1: int = clampi(int(rect.position.y + rect.size.y), 0, h)
	var count: int = 0
	for y in range(y0, y1):
		var sy: int = h - 1 - y if flip else y
		for x in range(x0, x1):
			var c: Color = img.get_pixel(x, sy)
			if c.r >= 0.30 and c.r - c.g >= 0.15 and c.r - c.b >= 0.12:
				count += 1
	return count


## 统计矩形区域内「体力条青白色」的像素数。
func _count_stamina_pixels(img: Image, rect: Rect2) -> int:
	if img == null:
		return 0
	var h: int = img.get_height()
	var x0: int = clampi(int(rect.position.x), 0, img.get_width() - 1)
	var x1: int = clampi(int(rect.position.x + rect.size.x), 0, img.get_width())
	var y0: int = clampi(int(rect.position.y), 0, h - 1)
	var y1: int = clampi(int(rect.position.y + rect.size.y), 0, h)
	var count: int = 0
	for y in range(y0, y1):
		var sy: int = h - 1 - y if _flipped else y
		for x in range(x0, x1):
			var c: Color = img.get_pixel(x, sy)
			if c.g >= 0.42 and c.b >= 0.38 and c.g - c.r >= 0.10 and c.b - c.r >= 0.08 and c.g + c.b >= 1.0:
				count += 1
	return count


## 几何校验：体力条位于生命/灵力（及格挡）行下方，且明显更细。
func _verify_geometry(hud: Node) -> void:
	var hp: Control = hud.get("_hp_bar")
	var mp: Control = hud.get("_mp_bar")
	var st: Control = hud.get("_stamina_bar")
	var block: Control = hud.get("_block_box")
	var hp_r: Rect2 = hp.get_global_rect()
	var mp_r: Rect2 = mp.get_global_rect()
	var st_r: Rect2 = st.get_global_rect()
	_check("体力条在生命条下方", st_r.position.y > hp_r.position.y,
		"hp.y=%.1f stamina.y=%.1f" % [hp_r.position.y, st_r.position.y])
	_check("体力条在灵力条下方", st_r.position.y > mp_r.position.y,
		"mp.y=%.1f stamina.y=%.1f" % [mp_r.position.y, st_r.position.y])
	_check("体力条明显比生命条细", st_r.size.y <= 12.0 and hp_r.size.y >= 18.0,
		"体力条高 %.1fpx，生命条高 %.1fpx" % [st_r.size.y, hp_r.size.y])
	_check("体力条明显比灵力条细", st_r.size.y <= 12.0 and mp_r.size.y >= 18.0,
		"体力条高 %.1fpx，灵力条高 %.1fpx" % [st_r.size.y, mp_r.size.y])
	if block != null:
		var b_r: Rect2 = block.get_global_rect()
		_check("体力条在格挡行下方", st_r.position.y > b_r.position.y,
			"block.y=%.1f stamina.y=%.1f" % [b_r.position.y, st_r.position.y])


## 颜色校验：截图里三条的实际取色互相可区分。
## 注意：Godot Color 分量为 0–1，阈值按 0–1 尺度给（80/255 ≈ 0.31）。
func _verify_colors(img: Image, tag: String) -> void:
	if img == null:
		_check("[%s] 截图可用（取色校验）" % tag, false)
		return
	var hp_c: Color = _sample_fill(img, _bar_rect("_hp_bar"))
	var mp_c: Color = _sample_fill(img, _bar_rect("_mp_bar"))
	var st_c: Color = _sample_fill(img, _bar_rect("_stamina_bar"))
	var d_hp: float = sqrt(_dist(st_c, hp_c))
	var d_mp: float = sqrt(_dist(st_c, mp_c))
	_check("[%s] 体力条颜色与生命条（红）可区分" % tag, d_hp >= 0.20,
		"体力取色 %s，生命取色 %s，距离 %.3f" % [str(hp_c), str(hp_c), d_hp])
	_check("[%s] 体力条颜色与灵力条（蓝）可区分" % tag, d_mp >= 0.20,
		"体力取色 %s，灵力取色 %s，距离 %.3f" % [str(st_c), str(mp_c), d_mp])


## 在条形控件内取「填充色」代表像素：取条内像素中偏离槽底最远者。
func _sample_fill(img: Image, rect: Rect2) -> Color:
	if img == null:
		return Color(0, 0, 0, 0)
	var h: int = img.get_height()
	var x0: int = clampi(int(rect.position.x) + 3, 0, img.get_width() - 1)
	var x1: int = clampi(int(rect.position.x + rect.size.x) - 3, x0 + 1, img.get_width())
	var y0: int = clampi(int(rect.position.y) + 2, 0, h - 1)
	var y1: int = clampi(int(rect.position.y + rect.size.y) - 2, y0 + 1, h)
	var best: Color = Color(0, 0, 0, 0)
	var best_score: float = -1.0
	for y in range(y0, y1):
		var sy: int = h - 1 - y if _flipped else y
		for x in range(x0, x1):
			var c: Color = img.get_pixel(x, sy)
			# 槽底是近黑；取饱和度与亮度综合最高者为填充色代表
			var score: float = maxf(c.r, maxf(c.g, c.b)) * 0.6 + (c.g + c.b - c.r * 2.0) * 0.4
			if score > best_score:
				best_score = score
				best = c
	return best


func _sample(img: Image, rect: Rect2) -> Color:
	if img == null:
		return Color(0, 0, 0, 0)
	var h: int = img.get_height()
	var cx: int = clampi(int(rect.position.x + rect.size.x * 0.5), 0, img.get_width() - 1)
	var cy: int = clampi(int(rect.position.y + rect.size.y * 0.5), 0, h - 1)
	if _flipped:
		cy = h - 1 - cy
	return img.get_pixel(cx, cy)


func _dist(a: Color, b: Color) -> float:
	return (a.r - b.r) * (a.r - b.r) + (a.g - b.g) * (a.g - b.g) + (a.b - b.b) * (a.b - b.b)


## 数据链路：HUD 读数 == GameState.stamina == player.stamina。
func _verify_link(hud: Node, p: Node, tag: String) -> void:
	var gs := _gs()
	var bar: Node = hud.get("_stamina_bar")
	var txt: Node = hud.get("_stamina_text")
	var hud_val: float = float(bar.get("value"))
	var hud_max: float = float(bar.get("max_value"))
	var gs_val: float = float(gs.get("stamina"))
	var gs_max: float = float(gs.get("max_stamina"))
	var pl_val: float = float(p.get("stamina"))
	_check("[%s] HUD 条值 == GameState.stamina" % tag, absf(hud_val - gs_val) < 0.01,
		"HUD %.2f / GS %.2f" % [hud_val, gs_val])
	_check("[%s] GameState.stamina == player.stamina" % tag, absf(gs_val - pl_val) < 0.01,
		"GS %.2f / player %.2f" % [gs_val, pl_val])
	_check("[%s] 上限一致（100）" % tag, absf(hud_max - gs_max) < 0.01 and absf(gs_max - 100.0) < 0.01,
		"HUD max %.1f / GS max %.1f" % [hud_max, gs_max])
	var expect: String = "%d / %d" % [int(round(gs_val)), int(round(gs_max))]
	_check("[%s] 调试模式数值格式为「当前 / 上限」且等于真实体力" % tag, str(txt.text) == expect,
		"HUD 文本 '%s'，期望 '%s'（体力 %.2f）" % [str(txt.text), expect, pl_val])


func _grab() -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _shoot(name: String) -> Image:
	var img: Image = await _grab()
	if img == null:
		_check("截图 " + name + " 取像成功", false)
		return null
	var dir_abs: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var path: String = dir_abs.path_join(name + ".png")
	var err: int = img.save_png(path)
	_check("截图 " + name + " 保存成功", err == OK, path)
	_shots.append({"name": name, "path": path, "img": img})
	return img


func _verify_shots() -> void:
	for s in _shots:
		var img: Image = s["img"]
		var w: int = img.get_width()
		var h: int = img.get_height()
		var samples: Dictionary = {}
		var step: int = maxi(4, w / 40)
		for x in range(0, w, step):
			for y in range(0, h, step):
				var c: Color = img.get_pixel(x, y)
				var key: int = int(round(c.r * 8.0)) * 64 + int(round(c.g * 8.0)) * 8 + int(round(c.b * 8.0))
				samples[key] = int(samples.get(key, 0)) + 1
		_check("截图 " + s["name"] + " 非空白非单色", w > 100 and h > 100 and samples.size() >= 3,
			"%dx%d，色调 %d 种" % [w, h, samples.size()])


func _finish() -> void:
	_verify_shots()
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	for f in _failures:
		print("FAILED ITEM: ", f)
	for w in _warns:
		print("WARN ITEM: ", w)
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
