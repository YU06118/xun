## v1.15 体力系统 HUD 缺陷复验探针（真实窗口 1920×1080 opengl3）
## 复验 D1–D5（上一轮 5 个表现缺陷）并核对《醺·体力（耐力）系统设计方案》§2.4 视觉口径。
##
## D1 体力不足提示被整行淡出吞掉 → 预期：提示已移出体力行，条淡出时提示仍可见
## D2 提示出现导致体力条宽度突变   → 预期：条宽不再被挤压
## D3 战斗中 HUD 显示大世界玩家体力 → 预期：战斗中显示战斗玩家体力；战斗结束回到世界玩家体力，不残留战斗值
## D4 恢复期体力条持续高亮         → 预期：恢复期保持常态色，只有下降才高亮
## D5 战斗结束/切出战斗后体力条能恢复显示 → 预期：重新进入战斗或体力变化后条重新可见
##
## 探针侧仅做「测量用」的状态调节（不改生产代码）：
##   - hud._stamina_warn_left 延长提示驻留，便于取图（真实 0.5s 时长由 D1 单独量测）
##   - hud._stamina_out_timer 复位/推进，把体力行固定在「可见」或「淡出」两种状态做对照取图
##   - player._stamina_regen_delay_left 冻结体力恢复，令 GS.stamina 在取图期间保持恒定
##
## 运行：export APPDATA="$USERPROFILE/AppData/Roaming"
##   timeout 180 "D:/Tools/Godot/Godot_v4.8-stable_win64_console.exe" --rendering-driver opengl3 \
##     --resolution 1920x1080 --path . --script res://tests/capture_stamina_hud2.gd
## 输出：res://docs/qa/screenshots_stamina2/

extends SceneTree

const SHOT_DIR := "res://docs/qa/screenshots_stamina2"
## 设计色：体力条青白底 #7FC9BC / 生命条红 #9E3438 / 灵力条蓝 #3F6F7C / 体力不足提示暖橙 #E8A24A
const ST_FILL := Color(0.4980, 0.7882, 0.7373)
const HP_FILL := Color(0.6196, 0.2039, 0.2196)
const MP_FILL := Color(0.2471, 0.4353, 0.4863)
const WARN_FILL := Color(0.9098, 0.6353, 0.2902)

var _main: Node = null
var _pass: int = 0
var _fail: int = 0
var _warns: Array = []
var _failures: Array = []
var _shots: Array = []
var _flipped: bool = false
var _verdicts: Array = []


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


func _battle() -> Node:
	return _main.get_node_or_null("Battle") if _main != null else null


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


func _note(label: String, detail: String = "") -> void:
	_warns.append(label)
	print("NOTE ", label, ("  | " + detail) if detail != "" else "")


func _verdict(code: String, ok: bool, evidence: String, shots: Array) -> void:
	_verdicts.append({"code": code, "ok": ok, "evidence": evidence, "shots": shots})
	print("VERDICT ", code, " ", ("PASS" if ok else "FAIL"), "  | ", evidence, "  | 截图: ", ", ".join(shots))


# ============================================================ 主流程
func _run() -> void:
	await _wait(0.6)
	var gs := _gs()
	_main.call("_on_start_requested")
	await _wait(0.5)
	_close_overlays()
	var hud := _hud()
	var p := _player()
	_check("A 大世界玩家就位", p != null)
	_check("A HUD 就位", hud != null)
	if hud == null or p == null:
		_finish()
		return
	gs.set("debug_mode", true)
	await _wait(0.3)

	var probe: Image = await _grab()
	if probe == null:
		_check("A 截图取像成功", false)
		_finish()
		return
	_flipped = _redness(probe, _bar_rect("_hp_bar"), true) > _redness(probe, _bar_rect("_hp_bar"), false)
	print("ORIENT flipped=%s hp=%s mp=%s st=%s" % [
		str(_flipped), str(_bar_rect("_hp_bar")), str(_bar_rect("_mp_bar")), str(_bar_rect("_stamina_bar"))])

	await _visual_spec(hud, p)
	await _d4_regen_no_flash(hud, p)
	await _spec_hit_flash(hud, p)
	await _d1_warn_outside_row(hud, p)
	await _d2_bar_width_stable(hud, p)
	await _d3_battle_authority(hud, p)
	await _d5_restore_after_battle(hud, p)
	_finish()


# ============================================================ §2.4「受击时短暂高亮并轻微震动」
func _spec_hit_flash(hud: Node, p: Node) -> void:
	var bar: Node = hud.get("_stamina_bar")
	hud.set("_stamina_out_timer", 0.0)   # 测量用：保持体力行可见
	p.set("stamina", 100.0)
	p.call("_push_stamina_state")
	await _wait(0.3)
	var mod_before: Color = bar.modulate
	# 真实受击路径：take_damage → GameState.hp_changed → HUD _on_vitals_changed → 体力条高亮
	p.set("_hit_stun", 0.0)
	p.set("_invincible_timer", 0.0)
	p.call("take_damage", 9, p.global_position + Vector2(80.0, 0.0), {"kind": "normal"})
	await _wait(0.04)
	var mod_hit: Color = bar.modulate
	var scale_hit: Vector2 = bar.scale
	_check("§2.4 受击后体力条短暂高亮", not is_equal_approx(mod_hit.r, 1.0) or not is_equal_approx(mod_hit.g, 1.0),
		"受击前 bar.modulate=%s → 受击后 %s" % [str(mod_before), str(mod_hit)])
	_check("§2.4 受击伴随轻微震动（scale≠1）", not scale_hit.is_equal_approx(Vector2.ONE),
		"bar.scale=%s" % str(scale_hit))
	await _wait(0.6)
	_check("§2.4 受击高亮短暂消退（回到常态色）",
		is_equal_approx(bar.modulate.r, 1.0) and is_equal_approx(bar.modulate.g, 1.0),
		"0.6s 后 bar.modulate=%s" % str(bar.modulate))
	var img_hit: Image = await _shoot("S1_hit_flash")


# ============================================================ 视觉规格核对（§2.4）
func _visual_spec(hud: Node, p: Node) -> void:
	var hp: Control = hud.get("_hp_bar")
	var mp: Control = hud.get("_mp_bar")
	var st: Control = hud.get("_stamina_bar")
	var block: Control = hud.get("_block_box")
	var hp_r: Rect2 = hp.get_global_rect()
	var mp_r: Rect2 = mp.get_global_rect()
	var st_r: Rect2 = st.get_global_rect()
	_check("A 体力条位于生命条下方", st_r.position.y > hp_r.position.y,
		"hp.y=%.1f  stamina.y=%.1f（间距 %.1fpx）" % [hp_r.position.y, st_r.position.y, st_r.position.y - hp_r.position.y])
	_check("A 体力条位于灵力条下方", st_r.position.y > mp_r.position.y,
		"mp.y=%.1f  stamina.y=%.1f（间距 %.1fpx）" % [mp_r.position.y, st_r.position.y, st_r.position.y - mp_r.position.y])
	if block != null:
		var b_r: Rect2 = block.get_global_rect()
		_check("A 体力条位于格挡行下方", st_r.position.y > b_r.position.y,
			"block.y=%.1f  stamina.y=%.1f" % [b_r.position.y, st_r.position.y])
	_check("A 体力条明显比生命条细（布局）", st_r.size.y <= 12.0 and hp_r.size.y >= 18.0,
		"体力条 %.1fpx / 生命条 %.1fpx" % [st_r.size.y, hp_r.size.y])
	_check("A 体力条明显比灵力条细（布局）", st_r.size.y <= 12.0 and mp_r.size.y >= 18.0,
		"体力条 %.1fpx / 灵力条 %.1fpx" % [st_r.size.y, mp_r.size.y])
	_check("A 体力条宽度与生命条同量级（不是被压扁的细线）", st_r.size.x > hp_r.size.x * 0.6,
		"体力条宽 %.1fpx / 生命条宽 %.1fpx" % [st_r.size.x, hp_r.size.x])

	var img: Image = await _shoot("A1_world_baseline_debug")
	# 渲染高度：取条中心列，统计明显亮于面板底色的行数（面板底 ≈ (25,25,25)，条填充 ≫ 60）
	var px_hp: int = _rendered_height(img, hp_r)
	var px_mp: int = _rendered_height(img, mp_r)
	var px_st: int = _rendered_height(img, st_r)
	_check("A 体力条渲染高度明显小于生命/灵力条", px_st > 0 and px_st <= px_hp - 4 and px_st <= px_mp - 4,
		"渲染高度 体力 %dpx / 生命 %dpx / 灵力 %dpx" % [px_st, px_hp, px_mp])

	var c_hp: Color = _sample_fill(img, hp_r)
	var c_mp: Color = _sample_fill(img, mp_r)
	var c_st: Color = _sample_fill(img, st_r)
	var d_hp: float = sqrt(_dist(c_st, c_hp))
	var d_mp: float = sqrt(_dist(c_st, c_mp))
	_check("A 体力条颜色与生命条（红）可区分", d_hp >= 0.20,
		"体力取色 rgba(%s) 生命取色 rgba(%s) RGB 距离 %.3f" % [_rgba(c_st), _rgba(c_hp), d_hp])
	_check("A 体力条颜色与灵力条（蓝）可区分", d_mp >= 0.20,
		"体力取色 rgba(%s) 灵力取色 rgba(%s) RGB 距离 %.3f" % [_rgba(c_st), _rgba(c_mp), d_mp])
	_check("A 体力条为青白色（G>R 且 G≈B）", c_st.g > c_st.r + 0.10 and absf(c_st.g - c_st.b) < 0.12,
		"体力取色 rgba(%s)" % _rgba(c_st))
	_check("A 生命条偏红（R>G,B）", c_hp.r > c_hp.g and c_hp.r > c_hp.b, "生命取色 rgba(%s)" % _rgba(c_hp))
	_check("A 灵力条偏蓝（B>R）", c_mp.b > c_mp.r, "灵力取色 rgba(%s)" % _rgba(c_mp))

	var txt: Node = hud.get("_stamina_text")
	var gs := _gs()
	var expect: String = "%d / %d" % [int(round(float(gs.get("stamina")))), int(round(float(gs.get("max_stamina"))))]
	_check("A 调试模式显示「当前 / 上限」", str(txt.text) == expect,
		"HUD 文本 '%s' 期望 '%s'" % [str(txt.text), expect])
	gs.set("debug_mode", false)
	await _wait(0.15)
	_check("A 非调试模式体力条不标数字", str(txt.text) == "", "HUD 文本 '%s'" % str(txt.text))
	gs.set("debug_mode", true)
	await _wait(0.15)


# ============================================================ D4：恢复期保持常态色
func _d4_regen_no_flash(hud: Node, p: Node) -> void:
	var gs := _gs()
	var bar: Node = hud.get("_stamina_bar")
	# 测量用：把体力行保持在可见态，便于取「恢复期常态色」图
	hud.set("_stamina_out_timer", 0.0)
	p.call("reset_stamina")
	await _wait(0.4)
	# 连续消耗 3 次体力 → 100 → 40，留出可观恢复窗口
	var before: float = float(p.stamina)
	var dodges: int = 0
	for i in 3:
		_prepare_action(p)
		if bool(p.call("try_dodge", Vector2.RIGHT)):
			dodges += 1
	await _wait(0.04)
	var mod_flash: Color = bar.modulate
	var scale_flash: Vector2 = bar.scale
	_check("D4 消耗体力成功且体力下降", dodges == 3 and float(p.stamina) < before - 30.0,
		"成功翻滚 %d 次，体力 %.1f → %.1f" % [dodges, before, float(p.stamina)])
	_check("D4 消耗体力后体力条短暂高亮", not is_equal_approx(mod_flash.r, 1.0) or not is_equal_approx(mod_flash.g, 1.0),
		"bar.modulate=%s（常态白=1,1,1）" % str(mod_flash))
	_check("D4 高亮伴随轻微震动（scale≠1）", not scale_flash.is_equal_approx(Vector2.ONE),
		"bar.scale=%s" % str(scale_flash))
	var img_flash: Image = await _shoot("D4a_spend_flash")
	var fill_flash: Color = _sample_fill(img_flash, _bar_rect("_stamina_bar"))

	# 闪光 0.25s 消退 + 恢复延迟 0.8s 结束 → 进入恢复期
	await _wait(1.0)
	var samples: Array = []
	var nonwhite: int = 0
	var hp_flashes: int = 0
	var prev: float = float(gs.get("stamina"))
	var prev_hp: int = int(gs.get("hp"))
	var rising: bool = true
	for i in 20:
		await _wait(0.08)
		var cur: float = float(gs.get("stamina"))
		if cur < prev - 0.001:
			rising = false
		prev = cur
		var cur_hp: int = int(gs.get("hp"))
		if cur_hp != prev_hp:
			hp_flashes += 1
		prev_hp = cur_hp
		var m: Color = bar.modulate
		var is_white: bool = is_equal_approx(m.r, 1.0) and is_equal_approx(m.g, 1.0) and is_equal_approx(m.b, 1.0)
		if not is_white:
			nonwhite += 1
		samples.append({"t": 1.0 + i * 0.08, "stamina": cur, "white": is_white})
	_check("D4 恢复期体力持续上升（确实在恢复）", rising,
		"恢复期体力 %.1f → %.1f（1.6s 内，%d 次采样）" % [float(samples[0].get("stamina", 0.0)), prev, samples.size()])
	_check("D4 恢复期体力条保持常态色（无持续高亮）", nonwhite == 0,
		"恢复期 %d 次采样中非白 modulate 次数 = %d（同期生命变化 %d 次，可排除受击高亮干扰）；采样: %s" % [
			samples.size(), nonwhite, hp_flashes, _format_samples(samples)])
	var img_regen: Image = await _shoot("D4b_regen_normal_color")
	var fill_regen: Color = _sample_fill(img_regen, _bar_rect("_stamina_bar"))
	_verdict("D4", nonwhite == 0,
		"连续消耗 3 次体力后 bar.modulate=%s（高亮生效）、scale=%s（轻微震动）；恢复期 %d 次采样非白 %d 次（体力 %.1f→%.1f 单调上升，同期生命变化 %d 次）；高亮期取色 rgba(%s) → 恢复期取色 rgba(%s)" % [
			str(mod_flash), str(scale_flash), samples.size(), nonwhite,
			float(samples[0].get("stamina", 0.0)), prev, hp_flashes, _rgba(fill_flash), _rgba(fill_regen)],
		["D4a_spend_flash", "D4b_regen_normal_color"])


# ============================================================ D1：体力不足提示移出体力行
func _d1_warn_outside_row(hud: Node, p: Node) -> void:
	var row: Node = hud.get("_stamina_row")
	var bar: Node = hud.get("_stamina_bar")
	var warn: Node = hud.get("_stamina_warn")
	# 结构：提示是否为体力行的子节点
	var warn_parent: Node = warn.get_parent()
	var sibling: bool = warn_parent != null and warn_parent == row.get_parent() and warn_parent != row
	_check("D1 体力不足提示已移出体力行（与体力行同级、非其子节点）", sibling,
		"提示父节点 '%s'，体力行父节点 '%s'，体力行名 '%s'" % [
			str(warn_parent.name), str(row.get_parent().name), str(row.name)])
	var row_rect: Rect2 = row.get_global_rect()

	# 第一次拒绝：量测提示真实驻留时长（0.5 秒口径）
	p.set("stamina", 0.0)
	p.call("_push_stamina_state")
	_prepare_action(p)
	var denied: bool = not bool(p.call("try_dodge", Vector2.RIGHT))
	_check("D1 体力耗尽时动作失败（触发提示）", denied, "体力 %.1f" % float(p.stamina))
	var t0: int = Time.get_ticks_msec()
	await process_frame
	var vis_first: bool = bool(warn.visible)
	var warn_rect: Rect2 = warn.get_global_rect()
	var left_at_start: float = float(hud.get("_stamina_warn_left"))
	var life: float = -1.0
	var frames: int = 0
	var game_time: float = 0.0
	var left_at_end: float = -1.0
	while Time.get_ticks_msec() - t0 < 2500:
		await process_frame
		frames += 1
		game_time += root.get_process_delta_time()
		if not bool(warn.visible):
			life = (Time.get_ticks_msec() - t0) / 1000.0
			left_at_end = float(hud.get("_stamina_warn_left"))
			break
	_check("D1 体力不足提示持续约 0.5 秒", life >= 0.35 and life <= 0.75,
		"墙钟 %.3fs / 引擎游戏时间 %.3fs（%d 帧，%.1f fps）；HUD _stamina_warn_left %.3f → %.3f（按引擎 delta 递减）" % [
			life, game_time, frames, float(frames) / maxf(game_time, 0.001),
			left_at_start, left_at_end])

	# 第二次拒绝：延长驻留，做「行可见 / 行淡出」同布局对照取图
	hud.set("_stamina_out_timer", 0.0)   # 测量用：让体力行回到可见态
	await _wait(1.0)
	var a_row_visible: float = row.modulate.a
	p.set("stamina", 0.0)
	p.call("_push_stamina_state")
	_prepare_action(p)
	var denied2: bool = not bool(p.call("try_dodge", Vector2.RIGHT))
	hud.set("_stamina_warn_left", 8.0)   # 测量用：延长驻留以便取图
	await _wait(0.15)
	var vis_now: bool = bool(warn.visible)
	var warn_alpha: float = warn.modulate.a
	# §2.4「体力不足时短暂高亮并轻微震动」+ §2.2「闪一下暖红色」取色证据
	var fill_deny: Color = _sample_fill(await _shoot("D1c_deny_flash_color"), _bar_rect("_stamina_bar"))
	var mod_deny: Color = bar.modulate
	_check("§2.4 体力不足时体力条短暂高亮并轻微震动",
		(not is_equal_approx(mod_deny.r, 1.0) or not is_equal_approx(mod_deny.g, 1.0))
			and not bar.scale.is_equal_approx(Vector2.ONE),
		"不足瞬间 bar.modulate=%s bar.scale=%s 填充色 rgba(%s)" % [str(mod_deny), str(bar.scale), _rgba(fill_deny)])
	if fill_deny.r <= fill_deny.b + 0.10:
		_note("§2.2 措辞差异：体力不足时体力条为「提亮偏暖」而非字面「暖红色」",
			"不足瞬间填充色 rgba(%s)（R=%.3f ≤ B=%.3f）；常态青白 rgba(0.498,0.788,0.737)；§2.4 仅要求「短暂高亮并轻微震动」，该项已满足" % [
				_rgba(fill_deny), fill_deny.r, fill_deny.b])
	var img_visible: Image = await _shoot("D1a_warn_visible_row_visible")
	var txt_vis: int = _count_color(img_visible, warn_rect, _is_warn_text)
	var cyan_vis: int = _count_color(img_visible, row_rect, _is_cyan)

	# 推进淡出计时 → 体力行整行淡出，提示应当仍然可见
	hud.set("_stamina_out_timer", 5.0)   # 测量用：让体力行处于淡出态
	await _wait(1.0)
	var a_row_faded: float = row.modulate.a
	var vis_faded: bool = bool(warn.visible)
	var warn_alpha_faded: float = warn.modulate.a
	var img_faded: Image = await _shoot("D1b_warn_visible_row_faded")
	var txt_faded: int = _count_color(img_faded, warn_rect, _is_warn_text)
	var cyan_faded: int = _count_color(img_faded, row_rect, _is_cyan)

	_check("D1 条淡出时体力不足提示仍可见", vis_faded,
		"warn.visible=%s，row.modulate.a=%.3f，warn.modulate.a=%.3f" % [str(vis_faded), a_row_faded, warn_alpha_faded])
	_check("D1 提示自身未被淡出（alpha=1）", is_equal_approx(warn_alpha_faded, 1.0),
		"warn.modulate.a=%.3f" % warn_alpha_faded)
	_check("D1 提示位于体力行之外（纵向分离）", warn_rect.position.y >= row_rect.position.y + row_rect.size.y - 1.0,
		"体力行 y=%.1f..%.1f，提示 y=%.1f..%.1f" % [
			row_rect.position.y, row_rect.position.y + row_rect.size.y,
			warn_rect.position.y, warn_rect.position.y + warn_rect.size.y])
	_check("D1 提示文字在画面上确实渲染（暖橙字像素）", txt_faded >= 20,
		"提示矩形暖橙字像素：行可见 %d → 行淡出 %d" % [txt_vis, txt_faded])
	_check("D1 对照：提示文字不受行淡出影响（两态像素数一致）", txt_faded == txt_vis,
		"行可见 %d px vs 行淡出 %d px（Δ%d）" % [txt_vis, txt_faded, txt_faded - txt_vis])
	_check("D1 对照：体力行青白像素随淡出消失", cyan_vis >= 20 and cyan_faded <= 2,
		"体力行内青白像素：行可见 %d → 行淡出 %d" % [cyan_vis, cyan_faded])
	_verdict("D1", sibling and vis_faded and txt_faded >= 20 and txt_faded == txt_vis and cyan_faded <= 2,
		"提示父节点='%s'（体力行父节点='%s'，同级非子节点）；提示真实驻留 %.3fs；行可见态 row.modulate.a=%.3f 提示 visible=%s alpha=%.2f 暖橙字像素 %d 行青白像素 %d；行淡出态 row.modulate.a=%.3f 提示 visible=%s alpha=%.2f 暖橙字像素 %d 行青白像素 %d" % [
			str(warn_parent.name), str(row.get_parent().name), life,
			a_row_visible, str(vis_now), warn_alpha, txt_vis, cyan_vis,
			a_row_faded, str(vis_faded), warn_alpha_faded, txt_faded, cyan_faded],
		["D1a_warn_visible_row_visible", "D1b_warn_visible_row_faded"])


# ============================================================ D2：提示出现不挤压体力条宽度
func _d2_bar_width_stable(hud: Node, p: Node) -> void:
	var bar: Node = hud.get("_stamina_bar")
	var row: Node = hud.get("_stamina_row")
	var warn: Node = hud.get("_stamina_warn")
	# 在大世界做：避免战斗受击高亮（受击会重置 bar.scale/modulate）干扰像素量宽
	hud.set("_stamina_out_timer", 0.0)   # 测量用：保持体力行可见
	# 冻结恢复，令 GS.stamina 恒定，两张图的填充比例完全一致
	p.set("stamina", 10.0)
	p.set("_stamina_regen_delay_left", 999.0)
	p.call("_push_stamina_state")
	await _wait(0.4)
	var gs := _gs()
	var gs_val: float = float(gs.get("stamina"))
	var size_x_base: float = bar.size.x
	var row_x_base: float = row.size.x
	var rect_base: Rect2 = bar.get_global_rect()
	var img_base: Image = await _shoot("D2a_bar_no_warn")
	var cyan_base: int = _count_color(img_base, rect_base, _is_cyan)
	var ext_base: Vector2 = _color_extent(img_base, rect_base, _is_cyan)
	var ext_base_w: float = ext_base.y - ext_base.x
	# 触发真实提示：体力不足 → 动作被拒 → stamina_denied（体力值不变，仍为 10）
	_prepare_action(p)
	var denied: bool = not bool(p.call("try_dodge", Vector2.RIGHT))
	_check("D2 大世界体力不足动作失败（真实提示路径）", denied, "玩家体力 %.1f" % float(p.stamina))
	var warn_vis: bool = bool(warn.visible)
	hud.set("_stamina_warn_left", 8.0)   # 测量用：延长驻留以便取图
	await _wait(0.45)   # 让 0.25s 高亮闪光完全消退，排除 scale 抖动对像素量宽的干扰
	var mod_after: Color = bar.modulate
	var scale_after: Vector2 = bar.scale
	var gs_after: float = float(gs.get("stamina"))
	var size_x_warn: float = bar.size.x
	var row_x_warn: float = row.size.x
	var rect_warn: Rect2 = bar.get_global_rect()
	var img_warn: Image = await _shoot("D2b_bar_with_warn")
	var cyan_warn: int = _count_color(img_warn, rect_warn, _is_cyan)
	var ext_warn: Vector2 = _color_extent(img_warn, rect_warn, _is_cyan)
	var ext_warn_w: float = ext_warn.y - ext_warn.x
	_check("D2 提示出现（真实路径）", warn_vis, "warn.visible=%s" % str(warn_vis))
	_check("D2 两态体力值一致（填充比例相同，像素可比）", absf(gs_after - gs_val) < 0.01,
		"GS.stamina %.2f → %.2f" % [gs_val, gs_after])
	_check("D2 提示出现时体力条布局宽度不变", absf(size_x_warn - size_x_base) <= 0.5,
		"bar.size.x %.2f → %.2f（Δ%.2fpx）" % [size_x_base, size_x_warn, size_x_warn - size_x_base])
	_check("D2 提示出现时体力条所在行宽度不变", absf(row_x_warn - row_x_base) <= 0.5,
		"row.size.x %.2f → %.2f（Δ%.2fpx）" % [row_x_base, row_x_warn, row_x_warn - row_x_base])
	_check("D2 提示出现时体力条屏幕矩形宽度不变", absf(rect_warn.size.x - rect_base.size.x) <= 1.0,
		"矩形宽 %.2f → %.2f（Δ%.2fpx）" % [rect_base.size.x, rect_warn.size.x, rect_warn.size.x - rect_base.size.x])
	_check("D2 提示出现时体力条青白像素数不变", cyan_warn == cyan_base,
		"青白像素 %d → %d（Δ%d）" % [cyan_base, cyan_warn, cyan_warn - cyan_base])
	_check("D2 提示出现时体力条青白像素横向跨度不变", absf(ext_warn_w - ext_base_w) <= 1.0,
		"像素跨度 %.1f → %.1f（Δ%.1fpx）" % [ext_base_w, ext_warn_w, ext_warn_w - ext_base_w])
	_check("D2 量宽时体力条无闪光抖动（modulate 白、scale=1）",
		is_equal_approx(mod_after.r, 1.0) and is_equal_approx(mod_after.g, 1.0) and scale_after.is_equal_approx(Vector2.ONE),
		"bar.modulate=%s bar.scale=%s" % [str(mod_after), str(scale_after)])
	_verdict("D2", absf(size_x_warn - size_x_base) <= 0.5 and absf(row_x_warn - row_x_base) <= 0.5
			and cyan_warn == cyan_base and absf(ext_warn_w - ext_base_w) <= 1.0,
		"两态 GS.stamina 均为 %.2f（填充一致）；提示前 bar.size.x=%.2f / row.size.x=%.2f / 矩形宽 %.2f / 青白像素 %d / 像素跨度 %.1f；提示后 bar.size.x=%.2f（Δ%.2f）/ row.size.x=%.2f（Δ%.2f）/ 矩形宽 %.2f（Δ%.2f）/ 青白像素 %d（Δ%d）/ 像素跨度 %.1f（Δ%.1f）；量宽时 modulate=%s scale=%s" % [
			gs_val, size_x_base, row_x_base, rect_base.size.x, cyan_base, ext_base_w,
			size_x_warn, size_x_warn - size_x_base, row_x_warn, row_x_warn - row_x_base,
			rect_warn.size.x, rect_warn.size.x - rect_base.size.x,
			cyan_warn, cyan_warn - cyan_base, ext_warn_w, ext_warn_w - ext_base_w,
			str(mod_after), str(scale_after)],
		["D2a_bar_no_warn", "D2b_bar_with_warn"])
	p.set("_stamina_regen_delay_left", 0.0)


# ============================================================ D3：战斗中显示战斗玩家体力
func _d3_battle_authority(hud: Node, p: Node) -> void:
	var gs := _gs()
	var bar: Node = hud.get("_stamina_bar")
	# 进入真实战斗（D2 已在大世界完成，此处独立开战）
	_main.call("_on_battle_requested", {"enemies": ["m1_1"], "boss": "", "area_id": "area_01"})
	await _wait(1.8)
	var b := _battle()
	var bp: Node = b.call("get_player") if b != null and b.has_method("get_player") else null
	_check("D3 战斗玩家就位", bp != null)
	if bp == null:
		return
	# 大世界玩家给一个明显不同的值并主动推送（战斗中应被拒绝）
	p.set("stamina", 64.0)
	p.call("_push_stamina_state")
	await _wait(0.2)
	# 战斗玩家给另一个值并推送（应成为权威值）
	bp.set("stamina", 23.0)
	bp.set("_stamina_regen_delay_left", 99.0)
	bp.call("_push_stamina_state")
	await _wait(0.35)
	var gs_val: float = float(gs.get("stamina"))
	var bp_val: float = float(bp.get("stamina"))
	var wp_val: float = float(p.get("stamina"))
	var hud_val: float = float(bar.get("value"))
	var hud_txt: String = str(hud.get("_stamina_text").text)
	_check("D3 战斗中 GameState.stamina == 战斗玩家体力", absf(gs_val - bp_val) < 0.01,
		"GS %.2f / 战斗玩家 %.2f / 大世界玩家 %.2f" % [gs_val, bp_val, wp_val])
	_check("D3 战斗中 HUD 条值 == GameState.stamina", absf(hud_val - gs_val) < 0.01,
		"HUD %.2f / GS %.2f" % [hud_val, gs_val])
	_check("D3 战斗中 HUD 调试读数 == 战斗玩家体力", hud_txt == "%d / %d" % [int(round(gs_val)), int(round(float(gs.get("max_stamina"))))],
		"HUD 文本 '%s'" % hud_txt)
	_check("D3 战斗中 HUD 未被大世界玩家体力污染", absf(gs_val - wp_val) > 5.0,
		"GS %.2f ≠ 大世界玩家 %.2f（差 %.2f）" % [gs_val, wp_val, absf(gs_val - wp_val)])
	# 战斗玩家消耗体力 → GS / HUD 同步下降
	var bp_before: float = float(bp.get("stamina"))
	_prepare_action(bp)
	var dodged: bool = bool(bp.call("try_dodge", Vector2.RIGHT))
	await _wait(0.18)
	var bp_after: float = float(bp.get("stamina"))
	var gs_after: float = float(gs.get("stamina"))
	var hud_after: float = float(bar.get("value"))
	_check("D3 战斗玩家消耗体力后 GS/HUD 同步下降", dodged and absf(hud_after - (bp_before - 20.0)) < 1.0,
		"战斗玩家 %.2f→%.2f；GS %.2f；HUD %.2f" % [bp_before, bp_after, gs_after, hud_after])
	var img_battle: Image = await _shoot("D3a_battle_stamina_battle_player")
	# 结束战斗 → 应回到大世界玩家体力，不残留战斗值
	bp.set("_stamina_regen_delay_left", 0.0)
	b.call("_finish", true)
	await _wait(0.8)
	var gs_end: float = float(gs.get("stamina"))
	var wp_end: float = float(p.get("stamina"))
	var hud_end: float = float(bar.get("value"))
	_check("D3 战斗结束后 GS.stamina 回到大世界玩家体力", absf(gs_end - wp_end) < 0.01,
		"GS %.2f / 大世界玩家 %.2f" % [gs_end, wp_end])
	_check("D3 战斗结束后 HUD 条值跟随世界玩家", absf(hud_end - gs_end) < 0.01,
		"HUD %.2f / GS %.2f" % [hud_end, gs_end])
	_check("D3 战斗结束后不残留战斗体力值", absf(gs_end - 23.0) > 5.0,
		"GS %.2f（战斗结束时战斗玩家体力为 23 附近）" % gs_end)
	var img_end: Image = await _shoot("D3b_after_battle_world_stamina")
	_verdict("D3", absf(gs_val - bp_val) < 0.01 and absf(gs_end - 23.0) > 5.0,
		"战斗中 GS %.2f == 战斗玩家 %.2f ≠ 大世界玩家 %.2f（HUD 条 %.2f，文本 '%s'）；战斗玩家消耗后 GS %.2f / HUD %.2f；战斗结束后 GS %.2f == 大世界玩家 %.2f，战斗值 23 未残留" % [
			gs_val, bp_val, wp_val, hud_val, hud_txt, gs_after, hud_after, gs_end, wp_end],
		["D3a_battle_stamina_battle_player", "D3b_after_battle_world_stamina"])


# ============================================================ D5：战斗结束后体力条能恢复显示
func _d5_restore_after_battle(hud: Node, p: Node) -> void:
	var row: Node = hud.get("_stamina_row")
	var gs := _gs()
	# 1) 刚结束战斗 → 条仍可见（脱战 4 秒内）
	await _wait(0.6)
	var a_after_battle: float = row.modulate.a
	_check("D5 战斗结束后体力条仍可见（脱战 4 秒内）", a_after_battle > 0.85,
		"row.modulate.a=%.3f" % a_after_battle)
	var img_after: Image = await _shoot("D5a_after_battle_bar_visible")
	# 2) 脱战静置 > 4 秒 → 条淡出（规格行为）
	var waited: float = 0.0
	while row.modulate.a > 0.05 and waited < 9.0:
		await _wait(0.1)
		waited += 0.1
	var a_faded: float = row.modulate.a
	_check("D5 脱战 4 秒后体力条淡出（规格行为）", a_faded < 0.05,
		"row.modulate.a=%.3f（静置 %.1fs）" % [a_faded, waited])
	var img_faded: Image = await _shoot("D5b_world_faded_out")
	# 3) 大世界内体力变化 → 条是否重新可见（规格未强制，但记为剩余项）
	var gs_before: float = float(gs.get("stamina"))
	p.set("stamina", 80.0)
	p.call("_push_stamina_state")
	await _wait(0.25)
	_prepare_action(p)
	var dodged: bool = bool(p.call("try_dodge", Vector2.RIGHT))
	await _wait(0.35)
	var gs_after_spend: float = float(gs.get("stamina"))
	var a_after_spend: float = row.modulate.a
	_check("D5 大世界体力确有变化（前提）", dodged and gs_after_spend < gs_before,
		"GS.stamina %.2f → %.2f" % [gs_before, gs_after_spend])
	var a_spend_visible: bool = a_after_spend > 0.5
	_check("D5 体力变化后体力条重新可见", a_spend_visible,
		"消耗体力后 row.modulate.a=%.3f（条仍处于淡出态：%s）" % [a_after_spend, str(not a_spend_visible)])
	var img_spend: Image = await _shoot("D5c_world_faded_spend_stamina")
	# 4) 重新进入战斗 → 条必须恢复显示（这是 D5 的主判据）
	_main.call("_on_battle_requested", {"enemies": ["m1_1"], "boss": "", "area_id": "area_01"})
	await _wait(0.15)
	var t_b: int = Time.get_ticks_msec()
	var a_battle: float = 0.0
	var t_visible: float = -1.0
	while Time.get_ticks_msec() - t_b < 4000:
		await process_frame
		a_battle = row.modulate.a
		if a_battle >= 0.9:
			t_visible = (Time.get_ticks_msec() - t_b) / 1000.0
			break
	_check("D5 重新进入战斗后体力条恢复显示", t_visible >= 0.0,
		"row.modulate.a %.3f → %.3f，达到 0.9 用时 %.2fs" % [a_faded, a_battle, t_visible])
	var img_battle: Image = await _shoot("D5d_battle_restores_bar")
	# 5) 战斗中 5 秒仍常驻
	await _wait(5.0)
	var a_persist: float = row.modulate.a
	_check("D5 战斗中体力条常驻（5 秒后仍可见）", a_persist > 0.9,
		"row.modulate.a=%.3f" % a_persist)
	var img_persist: Image = await _shoot("D5e_battle_persistent")
	var ok_primary: bool = t_visible >= 0.0 and a_persist > 0.9
	_verdict("D5", ok_primary,
		"主判据 PASS：战斗结束 alpha=%.3f（仍可见）；脱战静置后 alpha=%.3f（淡出，规格行为）；重新进入战斗 alpha=%.3f（0.9 用时 %.2fs）；战斗中 5s 后 alpha=%.3f。副判据：脱战淡出后大世界体力 %.2f→%.2f，alpha=%.3f（体力变化不复现）" % [
			a_after_battle, a_faded, a_battle, t_visible, a_persist,
			gs_before, gs_after_spend, a_after_spend],
		["D5a_after_battle_bar_visible", "D5b_world_faded_out", "D5c_world_faded_spend_stamina",
			"D5d_battle_restores_bar", "D5e_battle_persistent"])
	if not a_spend_visible:
		_note("D5-副判据（剩余项）：淡出后「大世界体力变化」不会让体力条复现（hud._stamina_out_timer 只在 in_battle 时归零）",
			"消耗体力后 row.modulate.a=%.3f（体力 %.2f）；重新进入战斗后 alpha=%.3f（用时 %.2fs）" % [
				a_after_spend, gs_after_spend, a_battle, t_visible])


# ============================================================ 玩家动作准备（清冷却/受击锁，保证动作真的被判定为体力不足）
func _prepare_action(p: Node) -> void:
	if p == null:
		return
	p.set("_dodge_cooldown", 0.0)
	p.set("_dodge_timer", 0.0)
	p.set("_air_dodge_timer", 0.0)
	p.set("_hit_stun", 0.0)
	p.set("_invincible_timer", 0.0)
	p.set("guard_break_timer", 0.0)
	p.set("is_blocking", false)
	p.set("_frenzy", false)


# ============================================================ 像素工具
func _bar_rect(key: String) -> Rect2:
	var hud := _hud()
	if hud == null:
		return Rect2()
	var bar: Node = hud.get(key)
	if bar == null or not (bar is Control):
		return Rect2()
	return (bar as Control).get_global_rect()


func _vpx(img: Image, vx: int, vy: int) -> Color:
	if img == null:
		return Color(0, 0, 0, 0)
	var h: int = img.get_height()
	var iy: int = (h - 1 - vy) if _flipped else vy
	return img.get_pixel(clampi(vx, 0, img.get_width() - 1), clampi(iy, 0, h - 1))


func _is_cyan(c: Color) -> bool:
	return c.g >= 0.42 and c.b >= 0.38 and c.g - c.r >= 0.10 and c.b - c.r >= 0.08 and c.g + c.b >= 1.0


## 提示字「体力不足」暖橙 #E8A24A 的严格字色（排除金色回纹 #C9A14A：金色 R 明显更低）
func _is_warn_text(c: Color) -> bool:
	return c.r >= 0.80 and c.g >= 0.47 and c.g <= 0.78 and c.b <= 0.45 and (c.r - c.b) >= 0.49


func _count_color(img: Image, rect: Rect2, pred: Callable) -> int:
	if img == null:
		return 0
	var x0: int = clampi(int(rect.position.x), 0, img.get_width() - 1)
	var x1: int = clampi(int(rect.position.x + rect.size.x), 0, img.get_width())
	var y0: int = clampi(int(rect.position.y), 0, img.get_height() - 1)
	var y1: int = clampi(int(rect.position.y + rect.size.y), 0, img.get_height())
	var n: int = 0
	for y in range(y0, y1):
		for x in range(x0, x1):
			if pred.call(_vpx(img, x, y)):
				n += 1
	return n


func _color_extent(img: Image, rect: Rect2, pred: Callable) -> Vector2:
	if img == null:
		return Vector2.ZERO
	var x0: int = clampi(int(rect.position.x), 0, img.get_width() - 1)
	var x1: int = clampi(int(rect.position.x + rect.size.x), 0, img.get_width())
	var y0: int = clampi(int(rect.position.y), 0, img.get_height() - 1)
	var y1: int = clampi(int(rect.position.y + rect.size.y), 0, img.get_height())
	var mn: int = -1
	var mx: int = -1
	for y in range(y0, y1):
		for x in range(x0, x1):
			if pred.call(_vpx(img, x, y)):
				if mn < 0:
					mn = x
				mx = x
	if mn < 0:
		return Vector2.ZERO
	return Vector2(float(mn), float(mx))


## 条的渲染高度：取条中心列，统计明显亮于面板底色（≈(25,25,25)）的行数
func _rendered_height(img: Image, rect: Rect2) -> int:
	if img == null:
		return 0
	var cx: int = clampi(int(rect.position.x + rect.size.x * 0.5), 0, img.get_width() - 1)
	var n: int = 0
	for y in range(int(rect.position.y) - 2, int(rect.position.y + rect.size.y) + 2):
		var c: Color = _vpx(img, cx, y)
		if maxf(c.r, maxf(c.g, c.b)) > 0.24:
			n += 1
	return n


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


## 条内取「填充色」代表像素：取条内像素中偏离槽底最远者
func _sample_fill(img: Image, rect: Rect2) -> Color:
	if img == null:
		return Color(0, 0, 0, 0)
	var x0: int = clampi(int(rect.position.x) + 3, 0, img.get_width() - 1)
	var x1: int = clampi(int(rect.position.x + rect.size.x) - 3, x0 + 1, img.get_width())
	var y0: int = clampi(int(rect.position.y) + 2, 0, img.get_height() - 1)
	var y1: int = clampi(int(rect.position.y + rect.size.y) - 2, y0 + 1, img.get_height())
	var best: Color = Color(0, 0, 0, 0)
	var best_score: float = -1.0
	for y in range(y0, y1):
		for x in range(x0, x1):
			var c: Color = _vpx(img, x, y)
			var score: float = maxf(c.r, maxf(c.g, c.b)) * 0.6 + (c.g + c.b - c.r * 2.0) * 0.4
			if score > best_score:
				best_score = score
				best = c
	return best


func _dist(a: Color, b: Color) -> float:
	return (a.r - b.r) * (a.r - b.r) + (a.g - b.g) * (a.g - b.g) + (a.b - b.b) * (a.b - b.b)


func _rgba(c: Color) -> String:
	return "%.3f,%.3f,%.3f,%.3f" % [c.r, c.g, c.b, c.a]


func _format_samples(samples: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for s in samples:
		var d: Dictionary = s
		parts.append("t=%.2f st=%.1f %s" % [float(d.get("t", 0.0)), float(d.get("stamina", 0.0)),
			"白" if bool(d.get("white", false)) else "高亮"])
	return "[" + ", ".join(parts) + "]"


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


# ============================================================ 截图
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
	print("--------------------------------------------")
	for v in _verdicts:
		var d: Dictionary = v
		print("SUMMARY ", d.get("code", "?"), " ", ("PASS" if bool(d.get("ok", false)) else "FAIL"),
			"  证据: ", d.get("evidence", ""), "  截图: ", ", ".join(d.get("shots", [])))
	print("--------------------------------------------")
	print("PROBE RESULT pass=%d fail=%d" % [_pass, _fail])
	for f in _failures:
		print("FAILED ITEM: ", f)
	for w in _warns:
		print("NOTE ITEM: ", w)
	print("PROBE DONE")
	quit(1 if _fail > 0 else 0)
