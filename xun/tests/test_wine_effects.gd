## v1.3 酒效基线测试（headless）
## 覆盖：十种酒效果分类、回复/临时 buff/灼烧待触发与消耗、解毒、冷却倍率、
## 特攻标签、上品倍率、酒引登记、buff 到期、快照往返、未知酒拒绝、酒表完整性。
## 运行：$G --headless --path <xun> --script res://tests/test_wine_effects.gd

extends SceneTree

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _fx: Node
var _dt: Node


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	_fx = root.get_node_or_null("WineEffects")
	_dt = root.get_node_or_null("DataTables")


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	_run()
	_finish()
	return false


func _run() -> void:
	_check("GameState 已就绪", _gs != null)
	_check("WineEffects 已就绪", _fx != null)
	_check("DataTables 已就绪", _dt != null)
	if _fx == null or _gs == null or _dt == null:
		return

	# 酒表完整性：十种酒齐全
	var rows: Array = _dt.get_table("wines")
	_check("酒表共 10 行", rows.size() == 10)
	var ids: Array = []
	for r in rows:
		ids.append(str(r.get("id", "")))
	_check("浊酒在册", "zhuojiu" in ids)
	_check("忘川醪在册", "wangchuanlao" in ids)

	# ---- 浊酒 heal_pct ----
	_reset()
	_gs.take_damage(float(_gs.max_hp) * 0.5)
	var r1: Dictionary = _fx.apply_wine("zhuojiu", {})
	_check("浊酒结算 ok", bool(r1.get("ok", false)))
	_check("浊酒效果类型 heal_pct", str(r1.get("effect_type", "")) == "heal_pct")
	_check("浊酒回复后生命过半", float(_gs.hp) > float(_gs.max_hp) * 0.5)

	# ---- 青梅酿 mp_pct ----
	_reset()
	_gs.mp = 10.0
	var r2: Dictionary = _fx.apply_wine("qingmeiniang", {})
	_check("青梅酿结算 ok", bool(r2.get("ok", false)))
	_check("青梅酿回灵力", float(_gs.mp) > 10.0)

	# ---- 高粱烧 atk_pct_temp ----
	_reset()
	var r3: Dictionary = _fx.apply_wine("gaoliangshao", {})
	_check("高粱烧结算 ok", bool(r3.get("ok", false)))
	var buffs: Dictionary = _fx.get_buffs()
	_check("高粱烧登记攻击 buff", buffs.has("atk_pct"))
	_check("高粱烧攻击值 0.15", absf(float(buffs["atk_pct"].get("value", 0.0)) - 0.15) < 0.001)
	_check("伤害倍率含高粱烧", _fx.get_damage_multiplier([]) > 1.0)

	# ---- 烧刀子 burn_next_attack ----
	_reset()
	var r4: Dictionary = _fx.apply_wine("shaodaozi", {})
	_check("烧刀子结算 ok", bool(r4.get("ok", false)))
	_check("烧刀子待触发灼烧 3 层", _fx.pending_burn() == 3)
	_check("触发时记录攻击力", float(_fx.pending_burn_atk()) > 0.0)
	_check("消耗灼烧层数", _fx.consume_burn_on_attack() == 3)
	_check("灼烧只触发一次", _fx.consume_burn_on_attack() == 0)

	# ---- 竹叶青 dodge_temp ----
	_reset()
	_fx.apply_wine("zhuyeqing", {})
	_check("竹叶青闪避加成 0.2", absf(_fx.dodge_bonus() - 0.2) < 0.001)

	# ---- 女儿红 heal_pct_cleanse：解毒 ----
	_reset()
	_gs.add_poison(3)
	var r6: Dictionary = _fx.apply_wine("nverhong", {})
	_check("女儿红结算 ok", bool(r6.get("ok", false)))
	_check("女儿红清毒", int(_gs.poison_stacks) == 0)

	# ---- 醉仙酿 cd_reduce_temp：冷却倍率 0.75 ----
	_reset()
	_check("无冷却 buff 倍率 1.0", absf(_fx.cooldown_mult() - 1.0) < 0.001)
	_fx.apply_wine("zuixianniang", {})
	_check("醉仙酿冷却倍率 0.75", absf(_fx.cooldown_mult() - 0.75) < 0.001)

	# ---- 雷音酒 thunder_temp：阴邪特攻 ----
	_reset()
	_fx.apply_wine("leiyinjiu", {})
	_check("雷音对阴邪特攻", _fx.get_damage_multiplier(["阴邪"]) > _fx.get_damage_multiplier(["鬼"]))
	_check("雷音对非阴邪不加成", absf(_fx.get_damage_multiplier(["鬼"]) - _fx.get_damage_multiplier([])) < 0.001)

	# ---- 黄泉酿 ghost_bonus_temp：鬼类特攻 ----
	_reset()
	_fx.apply_wine("huangquanniang", {})
	_check("黄泉对鬼类特攻", _fx.get_damage_multiplier(["鬼"]) > _fx.get_damage_multiplier(["阴邪"]))

	# ---- 忘川醪 clear_intox_full ----
	_reset()
	_gs.add_intox_absolute(60.0)
	_check("加醉意到 60", float(_gs.intox) >= 60.0)
	_fx.apply_wine("wangchuanlao", {})
	_check("忘川醪清空醉意", float(_gs.intox) == 0.0)
	_check("忘川醪回满生命", float(_gs.hp) >= float(_gs.max_hp))
	_check("忘川醪回满灵力", float(_gs.mp) >= float(_gs.max_mp))

	# ---- 上品倍率 1.10 ----
	_reset()
	var r11: Dictionary = _fx.apply_wine("gaoliangshao", {"premium": true})
	var pb: Dictionary = _fx.get_buffs()["atk_pct"]
	_check("上品效果值 ×1.10", absf(float(pb.get("value", 0.0)) - 0.165) < 0.001)
	_check("上品时长 ×1.10", absf(float(pb.get("duration", 0.0)) - 22.0) < 0.001)
	_check("上品回执标记 premium", bool(r11.get("premium", false)))

	# ---- 酒引：烧刀子对应大招 ----
	_reset()
	_fx.apply_wine("shaodaozi", {})
	_check("烧刀子登记酒引", _fx.has_wine_guide("shaodaozi"))
	_check("酒引剩余 ≈8 秒", absf(_fx.guide_remaining("shaodaozi") - 8.0) < 0.01)

	# ---- buff 到期移除 ----
	_reset()
	_fx.apply_wine("gaoliangshao", {})
	_fx.tick(25.0)
	_check("超时攻击 buff 到期移除", not _fx.get_buffs().has("atk_pct"))

	# ---- 快照往返 ----
	_reset()
	_fx.apply_wine("shaodaozi", {})
	var snap: Dictionary = _fx.save_state()
	_check("快照含 pending_burn", snap.has("pending_burn"))
	_fx.clear()
	_check("清空后无灼烧", _fx.pending_burn() == 0)
	_fx.load_state(snap)
	_check("快照还原灼烧层数", _fx.pending_burn() == 3)

	# ---- 未知酒拒绝 ----
	var r15: Dictionary = _fx.apply_wine("no_such_wine", {})
	_check("未知酒 ok=false", not bool(r15.get("ok", false)))


func _reset() -> void:
	_fx.clear()
	_gs.heal(float(_gs.max_hp))
	_gs.restore_mp(float(_gs.max_mp))
	_gs.clear_poison()
	_gs.add_intox_absolute(-float(_gs.intox))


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
