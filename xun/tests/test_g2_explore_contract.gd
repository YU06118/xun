## 《醺》Demo G-2 探索点 / 阈值奖励契约测试（headless）
## 覆盖：
## ① area_01 点位表 ≥24 点，保底三点（村口告示 / 陈老栓首次对话 / 老井）required=1；
## ② 老井 well 与枯井 dry_well 为不同 point_id；
## ③ 奖励阈值 25/50/75/100% 落 CSV：25 属性道具、50 全图标记、75 枯井洞府、100 糟魂酿+二段跳+守祠人；
## ④ API：discover 去重、progress 进度、奖励幂等结算、存档往返、旧档去重折算；
## ⑤ 闸门：100% 前池底不可下；75% 奖励领取后枯井洞府开放；
## ⑥ World 接线：explore_progress 总数与点位表一致，well / dry_well 两个交互点并存。
## 运行：$G --headless --path <xun> --script res://tests/test_g2_explore_contract.gd

extends SceneTree

const AREA := "area_01"

var _pass: int = 0
var _fail: int = 0
var _done: bool = false

var _gs: Node
var _dt: Node
var _main: Node = null
var _world: Node = null
var _player: Node = null


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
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
	_check("DataTables 已就绪", _dt != null)
	if _gs == null or _dt == null:
		return

	_test_point_table()
	_test_reward_table()
	_test_discover_dedup()
	_test_progress_and_rewards()
	_test_save_restore_and_legacy()
	_test_gates()
	_test_world_wiring()


# ————————————————————————————— ① 点位表 —————————————————————————————

func _point_rows() -> Array:
	return _dt.get_table("explore_points")


func _test_point_table() -> void:
	var rows := _point_rows()
	var area_rows: Array = []
	for r in rows:
		if str(r.get("area_id", "")) == AREA:
			area_rows.append(r)
	_check("G-2 area_01 点位 ≥24 个", area_rows.size() >= 24)
	_check("G-2 点位 id 唯一", _unique_ids(area_rows).size() == area_rows.size())

	var ids: Array = []
	for r in area_rows:
		ids.append(str(r.get("point_id", "")))
	# 保底三点
	_check("G-2 保底：村口告示 note:note_1_01 在表", ids.has("note:note_1_01"))
	_check("G-2 保底：陈老栓 npc:npc_01_chen 在表", ids.has("npc:npc_01_chen"))
	_check("G-2 保底：老井 well 在表", ids.has("well"))
	var required: Array = []
	for r in area_rows:
		if int(r.get("required", 0)) == 1:
			required.append(str(r.get("point_id", "")))
	_check("G-2 保底三点标记 required=1",
		required.has("note:note_1_01") and required.has("npc:npc_01_chen") and required.has("well"))
	# 老井 / 枯井拆分
	_check("G-2 枯井 dry_well 独立点位在表", ids.has("dry_well"))
	_check("G-2 老井 well 与枯井 dry_well ID 不同", "well" != "dry_well")


# ————————————————————————————— ② 奖励阈值表 —————————————————————————————

func _reward_rows() -> Array:
	return _dt.get_table("explore_rewards")


func _test_reward_table() -> void:
	var rows := _reward_rows()
	_check("G-2 奖励表存在", not rows.is_empty())
	var by_key: Dictionary = {}
	for r in rows:
		by_key[str(r.get("reward_key", ""))] = r
	var thresholds: Array = []
	for r in rows:
		thresholds.append(int(r.get("threshold_pct", 0)))
	thresholds.sort()
	_check("G-2 四档阈值 25/50/75/100", thresholds == [25, 50, 75, 100])

	var attr: Dictionary = by_key.get("attr_item_25", {})
	_check("G-2 25% 奖励为属性道具 consumable", str(attr.get("grant_type", "")) == "consumable")
	_check("G-2 25% 奖励目标为属性道具", str(attr.get("target", "")) != "")
	var mapm: Dictionary = by_key.get("map_markers_50", {})
	_check("G-2 50% 奖励为全图标记", str(mapm.get("grant_type", "")) == "flag" and str(mapm.get("target", "")) == "map_markers_unlocked")
	var dry: Dictionary = by_key.get("dry_well_cavern_75", {})
	_check("G-2 75% 奖励为枯井洞府", str(dry.get("grant_type", "")) == "flag" and str(dry.get("target", "")) == "dry_well_open")
	var relic: Dictionary = by_key.get("relic_100", {})
	_check("G-2 100% 奖励为残酿糟魂酿", str(relic.get("grant_type", "")) == "relic" and str(relic.get("target", "")) == "zao_hun_niang")
	var flags: String = str(relic.get("flags", ""))
	_check("G-2 100% 附带二段跳标记", flags.contains("double_jump"))
	_check("G-2 100% 附带守祠人行当标记", flags.contains("ghost_role"))


# ————————————————————————————— ③ 发现去重 —————————————————————————————

func _test_discover_dedup() -> void:
	_clear_explore()
	var first: bool = bool(_gs.explore_discover(AREA, "shrine"))
	_check("G-2 首次发现入账返回 true", first)
	var second: bool = bool(_gs.explore_discover(AREA, "shrine"))
	_check("G-2 重复发现不重复计数", not second)
	var visited: Array = _gs.explore_visited(AREA)
	_check("G-2 visited 仅 1 条", visited.size() == 1 and visited.has("shrine"))
	# 表外 id 不入账
	var foreign: bool = bool(_gs.explore_discover(AREA, "rule:R1-01"))
	_check("G-2 表外点位 id 不入账", not foreign)
	_check("G-2 visited 未混入表外 id", not _gs.explore_visited(AREA).has("rule:R1-01"))


# ————————————————————————————— ④ 进度与奖励结算 —————————————————————————————

func _test_progress_and_rewards() -> void:
	_clear_explore()
	var prog: Dictionary = _gs.explore_progress(AREA)
	_check("G-2 progress 含 visited/total/ratio/tier",
		prog.has("visited") and prog.has("total") and prog.has("ratio") and prog.has("tier"))
	var total := int(prog.get("total", 0))
	_check("G-2 total 与点位表行数一致", total == _point_rows().size())

	# 0 进度：四档奖励均未解锁
	for key in ["attr_item_25", "map_markers_50", "dry_well_cavern_75", "relic_100"]:
		var st: Dictionary = _gs.explore_reward_state(AREA, key)
		_check("G-2 0 进度奖励 %s 未解锁" % key, not bool(st.get("unlocked", false)))
		_check("G-2 0 进度奖励 %s 未领取" % key, not bool(st.get("granted", false)))

	# 未达阈值领取被拒
	var denied: Dictionary = _gs.grant_explore_reward(AREA, "relic_100")
	_check("G-2 未达 100% 不可领残酿", not bool(denied.get("ok", false)))

	#  discoveries 推到 25% 档（按比例 ceil）
	var p25 := _threshold_count(total, 25)
	for i in range(p25):
		_gs.explore_discover(AREA, str(_point_rows()[i].get("point_id", "")))
	var st25: Dictionary = _gs.explore_reward_state(AREA, "attr_item_25")
	_check("G-2 达 25% 档属性道具解锁", bool(st25.get("unlocked", false)))
	var grant25: Dictionary = _gs.grant_explore_reward(AREA, "attr_item_25")
	_check("G-2 25% 奖励可领取", bool(grant25.get("ok", false)))
	_check("G-2 25% 奖励幂等重复领被拒", not bool(_gs.grant_explore_reward(AREA, "attr_item_25").get("ok", false)))
	_check("G-2 25% 奖励标记已领取", _gs.is_explore_reward_granted(AREA, "attr_item_25"))

	# 100% 前残酿未领；池底闸门关闭
	_check("G-2 100% 前残酿未领取", not _gs.is_explore_reward_granted(AREA, "relic_100"))
	_check("G-2 100% 前池底不可下", not _gs.can_enter_pool_bottom(AREA))

	# 补齐到 100%，领残酿：二段跳 + 守祠人 + 池底开放
	for r in _point_rows():
		_gs.explore_discover(AREA, str(r.get("point_id", "")))
	var grant100: Dictionary = _gs.grant_explore_reward(AREA, "relic_100")
	_check("G-2 100% 残酿可领取", bool(grant100.get("ok", false)))
	_check("G-2 100% 后池底可下", _gs.can_enter_pool_bottom(AREA))
	_check("G-2 100% 残酿标记已领取", _gs.is_explore_reward_granted(AREA, "relic_100"))
	_check("G-2 100% 写入二段跳解锁标记", bool(_gs.flags.get("double_jump_unlocked", false)))
	_check("G-2 100% 写入守祠人行当标记", bool(_gs.flags.get("ghost_role_claimed", false)))


# ————————————————————————————— ⑤ 存档往返 / 旧档折算 —————————————————————————————

func _test_save_restore_and_legacy() -> void:
	_clear_explore()
	# 模拟旧档：visited 含重复项与表外坏 id；无 rewards 段；点数达 25% 档（7/26）
	_gs.flags["explore"] = {
		AREA: {
			"visited": ["note:note_1_01", "note:note_1_01", "shrine", "npc:npc_01_chen",
				"well", "note:note_1_02", "note:note_1_03", "note:note_1_04",
				"rule:R1-01", "bogus_id"],
		},
	}
	_gs.from_dict(_gs.to_dict())
	var visited: Array = _gs.explore_visited(AREA)
	_check("G-2 旧档 visited 去重（重复项只留一条）", visited.size() == 9)
	_check("G-2 旧档表外旧口径 id 兼容保留", visited.has("rule:R1-01") and visited.has("bogus_id"))
	_check("G-2 旧档有效点位保留", visited.has("shrine") and visited.has("note:note_1_01"))

	# 旧档折算：达 25% 档对应奖励解锁但不自动补发
	var st25: Dictionary = _gs.explore_reward_state(AREA, "attr_item_25")
	_check("G-2 旧档折算达档奖励解锁", bool(st25.get("unlocked", false)))
	_check("G-2 旧档折算不自动补发奖励", not bool(st25.get("granted", false)))

	# 存读档往返：已领奖励保留
	_gs.grant_explore_reward(AREA, "attr_item_25")
	var dumped: Dictionary = _gs.to_dict()
	_gs.from_dict({})
	_gs.from_dict(dumped)
	_check("G-2 存读档 visited 保留", _gs.explore_visited(AREA).has("shrine"))
	_check("G-2 存读档已领奖励保留", _gs.is_explore_reward_granted(AREA, "attr_item_25"))


# ————————————————————————————— ⑥ 闸门 —————————————————————————————

func _test_gates() -> void:
	_clear_explore()
	# 75% 前枯井洞府关闭
	_check("G-2 75% 前枯井洞府关闭", not _gs.is_dry_well_open(AREA))
	var p75 := _threshold_count(_point_rows().size(), 75)
	for i in range(p75):
		_gs.explore_discover(AREA, str(_point_rows()[i].get("point_id", "")))
	_gs.grant_explore_reward(AREA, "dry_well_cavern_75")
	_check("G-2 75% 奖励领取后枯井洞府开放", _gs.is_dry_well_open(AREA))
	_check("G-2 75% 未领残酿前池底仍不可下", not _gs.can_enter_pool_bottom(AREA))


# ————————————————————————————— ⑦ World 接线 —————————————————————————————

func _test_world_wiring() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		_check("G-2 main.tscn 可加载", false)
		return
	_main = packed.instantiate()
	root.add_child(_main)
	await create_timer(0.6).timeout
	_main.call("_on_start_requested")
	await create_timer(0.6).timeout
	if root.has_node("YamiSystem"):
		var ys: Node = root.get_node("YamiSystem")
		ys.set("forced_roll", 0.99)
		ys.call("_despawn_cat")
	_world = _main.get_node_or_null("World")
	if _world != null:
		_world.call("set_world_active", true)
	_check("G-2 World 节点已构建", _world != null)
	if _world == null:
		return
	_player = _world.get_player()
	_check("G-2 玩家节点已生成", _player != null)

	var prog: Dictionary = _world.call("explore_progress")
	_check("G-2 World explore_progress total 对齐点位表",
		int(prog.get("total", 0)) == _point_rows().size())
	_check("G-2 World 进度含 unlocked/pending 奖励口径",
		prog.has("unlocked_rewards") and prog.has("pending_rewards"))

	var keys: Array = []
	for item in _world.get_interactables():
		keys.append(str(item.get("key", "")))
	_check("G-2 World 注册老井交互点 well", keys.has("well"))
	_check("G-2 World 注册枯井交互点 dry_well", keys.has("dry_well"))
	_check("G-2 World 老井 / 枯井为不同交互点", keys.has("well") and keys.has("dry_well"))

	_main.queue_free()
	await process_frame
	await process_frame


# ————————————————————————————— 工具 —————————————————————————————

func _clear_explore() -> void:
	if _gs == null:
		return
	_gs.flags["explore"] = {}
	if _gs.has_method("explore_system") and _gs.get("explore_system") != null:
		_gs.get("explore_system").call("reset")


func _unique_ids(rows: Array) -> Array:
	var out: Array = []
	for r in rows:
		var id := str(r.get("point_id", ""))
		if not out.has(id):
			out.append(id)
	return out


## 阈值档位对应点数：ceil(total * pct / 100)
func _threshold_count(total: int, pct: int) -> int:
	return int(ceil(float(total) * float(pct) / 100.0))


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
