class_name BattleManager
extends Node2D
## 战斗管理器（契约 4.3）：独立战斗场景的生成、结算、胜负与奖励。
## 流程：_ready 隐藏自身 → Main 调 start_battle(config) → 生成战斗玩家与敌人 →
## 玩家 attack_requested 结算伤害（醉意加成/防御减伤/暴击/等级压制/酒类特攻）→
## 全灭敌人胜利 / 玩家死亡失败 → battle_finished(result) → 隐藏自身等待下一次。
## 场地：1600×900 逻辑像素，程序化绘制（取 area 配色，缺省用暗色水墨调）。

const EnemyScript = preload("res://scripts/battle/battle_enemy.gd")

signal battle_finished(result: Dictionary)

const FIELD_POS := Vector2(0.0, 0.0)
const FIELD_SIZE := Vector2(1600.0, 900.0)
const PLAYER_SPAWN := Vector2(260.0, 450.0)
const BASE_DEFENSE := 40.0       # 一酌基准防御（设计书 6.7）
const DEF_PER_LEVEL := 7.5       # 同级标准防御随等级的线性增量（1 级 40，9 级约 100）
const CRIT_MULT := 2.5           # 基础暴击倍率 250%
const ATTACK_ARC_DEG := 62.0     # 普攻扇形半角（度）
const BATTLE_INTOX_DECAY := 0.125  # 战斗中醉意每 8 秒 −1（设计书 8.4）

var _active: bool = false
var _finishing: bool = false
var _field_rect: Rect2 = Rect2(FIELD_POS, FIELD_SIZE)
var _enemies: Array = []
var _player: Node = null
var _player_layer: Node2D = null
var _enemy_layer: Node2D = null
var _fx: Array = []              # 伤害飘字：{pos, text, color, age, duration, size, drift}
var _kills: int = 0
var _total_exp: int = 0
var _total_money: int = 0
var _drop_items: Array = []
var _boss_id: String = ""
var _area_id: String = "area_01"
var _battle_time: float = 0.0
var _bg_color: Color = Color("#141414")
var _ground_color: Color = Color("#2B2622")
var _accent_color: Color = Color("#8C2F32")
var _banner_label: Label = null
var _banner_timer: float = 0.0
var _banner_duration: float = 2.4
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_player_hp: int = -1


func _ready() -> void:
	_rng.randomize()
	_player_layer = Node2D.new()
	_player_layer.name = "PlayerLayer"
	add_child(_player_layer)
	_enemy_layer = Node2D.new()
	_enemy_layer.name = "EnemyLayer"
	add_child(_enemy_layer)
	_build_overlay()
	# 契约：_ready 隐藏自身，等 start_battle(config)
	visible = false
	set_process(false)


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "BattleOverlay"
	layer.layer = 6
	add_child(layer)
	_banner_label = Label.new()
	_banner_label.name = "Banner"
	_banner_label.anchor_left = 0.0
	_banner_label.anchor_right = 1.0
	_banner_label.anchor_top = 0.0
	_banner_label.anchor_bottom = 0.0
	_banner_label.offset_top = 54.0
	_banner_label.offset_bottom = 124.0
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.add_theme_font_size_override("font_size", 38)
	_banner_label.add_theme_color_override("font_color", Color("#E8E4D8"))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.05, 0.95))
	_banner_label.add_theme_constant_override("outline_size", 10)
	_banner_label.modulate.a = 0.0
	_banner_label.visible = false
	layer.add_child(_banner_label)


func is_active() -> bool:
	return _active


func get_player() -> Node:
	return _player


## 额外调试/测试接口：返回当前存活敌人列表（副本）。
func get_enemies() -> Array:
	var out: Array = []
	for e in _enemies:
		if e != null and is_instance_valid(e) and not e.dead:
			out.append(e)
	return out


## 开始一场战斗。config = {"enemies": Array[String], "boss": String, "area_id": String}
func start_battle(config: Dictionary) -> void:
	_clear_battle()
	_active = true
	_finishing = false
	_battle_time = 0.0
	_kills = 0
	_total_exp = 0
	_total_money = 0
	_drop_items = []
	_fx.clear()
	_last_player_hp = -1
	_boss_id = str(config.get("boss", "")).strip_edges()
	_area_id = str(config.get("area_id", "area_01")).strip_edges()
	if _area_id == "":
		_area_id = "area_01"
	var enemies_cfg: Array = []
	var raw_enemies: Variant = config.get("enemies", [])
	if raw_enemies is Array:
		enemies_cfg = raw_enemies
	_apply_area_theme(_area_id)
	_spawn_player()
	_spawn_enemies(enemies_cfg, _boss_id)
	if _player == null or _enemies.is_empty():
		push_warning("[BattleManager] 战斗初始化失败：玩家或敌人缺失（boss=%s, enemies=%s）" % [_boss_id, str(enemies_cfg)])
		_active = false
		_clear_battle()
		visible = false
		set_process(false)
		# 避免 Main 卡在战斗状态：延迟发一次失败结果
		call_deferred("_emit_fallback_failure")
		return
	_last_player_hp = DataTables.to_int(GameState.hero.get("hp", 0), 0)
	visible = true
	set_process(true)
	queue_redraw()
	if _boss_id != "":
		var boss_name: String = str(_enemies[0].display_name)
		_show_banner("强敌挡路 · %s" % boss_name)


func _emit_fallback_failure() -> void:
	var result: Dictionary = {
		"victory": false, "exp": 0, "money": 0, "enemies_killed": 0,
		"boss": _boss_id, "area_id": _area_id, "duration": 0.0,
	}
	battle_finished.emit(result)


func _apply_area_theme(area_id: String) -> void:
	_bg_color = Color("#141414")
	_ground_color = Color("#2B2622")
	_accent_color = Color("#8C2F32")
	var row: Dictionary = {}
	if DataTables.has_table("areas"):
		row = DataTables.get_row("areas", area_id, "area_id")
	if row.is_empty():
		push_warning("[BattleManager] areas 表缺少区域：%s，使用默认战斗配色" % area_id)
		return
	_bg_color = _parse_color(str(row.get("color_bg", "")), _bg_color)
	_ground_color = _parse_color(str(row.get("color_ground", "")), _ground_color)
	_accent_color = _parse_color(str(row.get("color_accent", "")), _accent_color)


func _parse_color(text: String, fallback: Color) -> Color:
	var t: String = text.strip_edges()
	if t == "" or not Color.html_is_valid(t):
		return fallback
	return Color.html(t)


func _spawn_player() -> void:
	var path: String = "res://scenes/player.tscn"
	if not ResourceLoader.exists(path):
		push_error("[BattleManager] 缺少玩家场景：" + path)
		return
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		push_error("[BattleManager] 无法加载玩家场景：" + path)
		return
	var p: Node = packed.instantiate()
	_player_layer.add_child(p)
	_player = p
	if p.has_method("set_input_enabled"):
		p.set_input_enabled(true)
	if p.has_method("reset_state"):
		p.reset_state(PLAYER_SPAWN)
	if p is Node2D:
		(p as Node2D).position = PLAYER_SPAWN
		(p as Node2D).visible = true
	if p.has_signal("attack_requested"):
		p.connect("attack_requested", _on_player_attack_requested)
	if p.has_signal("died"):
		p.connect("died", _on_player_died)
	if p.has_signal("health_changed"):
		p.connect("health_changed", _on_player_health_changed)
	_setup_camera(p)


func _setup_camera(p: Node) -> void:
	var cam: Camera2D = null
	var existing: Node = p.get_node_or_null("Camera")
	if existing is Camera2D:
		cam = existing as Camera2D
	if cam == null:
		# 玩家场景未带摄像机时自建一台跟随摄像机
		cam = Camera2D.new()
		cam.name = "BattleCamera"
		p.add_child(cam)
	cam.limit_left = int(_field_rect.position.x)
	cam.limit_top = int(_field_rect.position.y)
	cam.limit_right = int(_field_rect.end.x)
	cam.limit_bottom = int(_field_rect.end.y)
	cam.zoom = Vector2(2.2, 2.2)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	cam.make_current()


func _enemy_bounds() -> Rect2:
	# 敌人活动区：避开顶部横幅与边框
	return Rect2(_field_rect.position.x + 24.0, _field_rect.position.y + 130.0, _field_rect.size.x - 48.0, _field_rect.size.y - 158.0)


func _spawn_enemies(enemies_cfg: Array, boss_id: String) -> void:
	var datas: Array = []
	if boss_id != "":
		var row: Dictionary = {}
		if DataTables.has_table("bosses"):
			row = DataTables.get_row("bosses", boss_id, "boss_id")
		if row.is_empty():
			push_warning("[BattleManager] bosses 表缺少 Boss：%s，使用默认数值" % boss_id)
			row = {
				"boss_id": boss_id, "name": "守关者", "level": 1, "max_hp": 600, "attack": 30,
				"defense": 15, "speed": 70, "exp": 200, "drop_money": 100,
				"phase2_pct": 66, "phase3_pct": 33,
			}
		datas.append({
			"id": str(row.get("boss_id", boss_id)),
			"name": str(row.get("name", "守关者")),
			"kind": "boss",
			"level": DataTables.to_int(row.get("level", 1), 1),
			"max_hp": DataTables.to_int(row.get("max_hp", 600), 600),
			"attack": DataTables.to_int(row.get("attack", 30), 30),
			"defense": DataTables.to_int(row.get("defense", 10), 10),
			"speed": DataTables.to_number(row.get("speed", 70.0), 70.0),
			"attack_range": 112.0,
			"attack_cooldown": 2.2,
			"exp": DataTables.to_int(row.get("exp", 0), 0),
			"money": DataTables.to_int(row.get("drop_money", 0), 0),
			"phase2_pct": DataTables.to_number(row.get("phase2_pct", 66.0), 66.0),
			"phase3_pct": DataTables.to_number(row.get("phase3_pct", 33.0), 33.0),
			"weak_wine": str(row.get("weak_wine", "")),
		})
		var drop_item: String = str(row.get("drop_item", "")).strip_edges()
		if drop_item != "":
			_drop_items.append(drop_item)
	else:
		for mid in enemies_cfg:
			var id: String = str(mid).strip_edges()
			if id == "":
				continue
			var row2: Dictionary = {}
			if DataTables.has_table("monsters"):
				row2 = DataTables.get_row("monsters", id, "monster_id")
				if row2.is_empty():
					row2 = DataTables.get_row("monsters", id, "id")
			if row2.is_empty():
				push_warning("[BattleManager] monsters 表缺少敌人：%s，使用默认数值" % id)
				row2 = {
					"monster_id": id, "name": id, "kind": "normal", "level": 1, "hp": 80,
					"attack": 14, "defense": 0, "speed": 90, "attack_range": 60,
					"attack_cooldown": 1.8, "exp": 20, "drop_money": 8,
				}
			datas.append({
				"id": str(row2.get("monster_id", id)),
				"name": str(row2.get("name", id)),
				"kind": str(row2.get("kind", "normal")),
				"level": DataTables.to_int(row2.get("level", 1), 1),
				"max_hp": DataTables.to_int(row2.get("hp", 80), 80),
				"attack": DataTables.to_int(row2.get("attack", 14), 14),
				"defense": DataTables.to_int(row2.get("defense", 0), 0),
				"speed": DataTables.to_number(row2.get("speed", 90.0), 90.0),
				"attack_range": DataTables.to_number(row2.get("attack_range", 60.0), 60.0),
				"attack_cooldown": DataTables.to_number(row2.get("attack_cooldown", 1.8), 1.8),
				"exp": DataTables.to_int(row2.get("exp", 0), 0),
				"money": DataTables.to_int(row2.get("drop_money", 0), 0),
				"weak_wine": str(row2.get("weak_wine", "")),
			})
	var count: int = datas.size()
	if count == 0:
		return
	var spawn_bounds: Rect2 = _enemy_bounds()
	for i in range(count):
		var data: Dictionary = datas[i]
		var pos: Vector2
		if str(data.get("kind", "normal")) == "boss":
			pos = Vector2(900.0, 450.0)
		else:
			# 出生点靠近玩家一侧（相机视野内），避免进场后看不到敌人
			var gap: float = minf(120.0, 360.0 / maxf(1.0, float(count)))
			pos = Vector2(520.0 + float(i % 2) * 120.0, 450.0 + (float(i) - float(count - 1) * 0.5) * gap)
		pos.x = clampf(pos.x, spawn_bounds.position.x + 60.0, spawn_bounds.end.x - 60.0)
		pos.y = clampf(pos.y, spawn_bounds.position.y + 60.0, spawn_bounds.end.y - 60.0)
		var enemy = EnemyScript.new()
		enemy.name = "Enemy_%d" % i
		enemy.configure(data)
		enemy.position = pos
		enemy.target = _player
		enemy.bounds = spawn_bounds
		_enemy_layer.add_child(enemy)
		enemy.attack_landed.connect(_on_enemy_attack_landed)
		enemy.died.connect(_on_enemy_died)
		enemy.phase_changed.connect(_on_enemy_phase_changed)
		_enemies.append(enemy)


func _process(delta: float) -> void:
	if not _active:
		return
	_battle_time += delta
	# 战斗中醉意每 8 秒 −1（契约 4.3；脱战消退由 GameState 处理）
	if GameState.intoxication > 0.0:
		GameState.set_intoxication(GameState.intoxication - BATTLE_INTOX_DECAY * delta)
	# 飘字寿命
	if not _fx.is_empty():
		for i in range(_fx.size() - 1, -1, -1):
			var item: Dictionary = _fx[i]
			item["age"] = float(item["age"]) + delta
			if float(item["age"]) >= float(item["duration"]):
				_fx.remove_at(i)
		queue_redraw()
	# 横幅淡出
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_label != null:
			_banner_label.modulate.a = clampf(_banner_timer / 0.5, 0.0, 1.0)
			if _banner_timer <= 0.0:
				_banner_label.visible = false
	# 把玩家限制在场内
	if _player != null and is_instance_valid(_player) and _player is Node2D:
		var pn: Node2D = _player as Node2D
		pn.position.x = clampf(pn.position.x, _field_rect.position.x + 28.0, _field_rect.end.x - 28.0)
		pn.position.y = clampf(pn.position.y, _field_rect.position.y + 120.0, _field_rect.end.y - 40.0)
	# 保险：玩家死亡信号丢失时也能判负
	if _player != null and is_instance_valid(_player) and _player.has_method("is_dead"):
		if bool(_player.is_dead()) and not _finishing:
			_finish(false)


func _standard_defense(level: float) -> float:
	return BASE_DEFENSE + clampf(level - 1.0, 0.0, 59.0) * DEF_PER_LEVEL


## 玩家普攻结算：扇形范围内敌人受伤（契约 4.3 / 设计书 6.7）。
func _on_player_attack_requested(origin: Vector2, direction: Vector2, damage: int, reach: float) -> void:
	if not _active or _finishing:
		return
	var dir: Vector2 = direction.normalized() if direction.length() > 0.001 else Vector2.RIGHT
	var arc_cos: float = cos(deg_to_rad(ATTACK_ARC_DEG))
	var base_damage: int = damage
	if base_damage <= 0:
		base_damage = DataTables.to_int(GameState.hero.get("attack", 10), 10)
	if reach <= 0.0:
		reach = 90.0
	var bonuses: Dictionary = GameState.intoxication_bonuses()
	var attack_pct: float = float(bonuses.get("attack_pct", 0.0))
	var extra_crit: float = float(bonuses.get("crit", 0.0))
	var hero_crit: float = DataTables.to_number(GameState.hero.get("crit", 5.0), 5.0)
	var crit_chance: float = clampf(hero_crit + extra_crit, 0.0, 100.0)
	var player_level: int = DataTables.to_int(GameState.hero.get("level", 1), 1)
	var active_wine: String = str(GameState.get_flag("battle_active_wine", ""))
	for enemy in _enemies.duplicate():
		if enemy == null or not is_instance_valid(enemy) or enemy.dead or not enemy.active:
			continue
		var to_e: Vector2 = enemy.global_position - origin
		var dist: float = to_e.length()
		if dist > reach + float(enemy.body_radius):
			continue
		var in_arc: bool = dist <= float(enemy.body_radius) + 30.0
		if not in_arc:
			in_arc = dir.dot(to_e / dist) >= arc_cos
		if not in_arc:
			continue
		# 普攻伤害 = 攻击 × (1 + 醉意攻击加成) × (1 − 减伤率) × 暴击倍率 × 等级压制 × 克制倍率
		var crit: bool = _rng.randf() * 100.0 < crit_chance
		var reduce: float = clampf(float(enemy.defense) / (float(enemy.defense) + _standard_defense(float(enemy.level)) * 3.0), 0.0, 0.75)
		var suppress: float = clampf((float(player_level) - float(enemy.level)) * 0.015, -0.3, 0.3)
		var value: float = float(base_damage) * (1.0 + attack_pct / 100.0) * (1.0 - reduce) * (1.0 + suppress)
		if crit:
			value *= CRIT_MULT
		if active_wine != "" and enemy.weak_wine != "" and str(enemy.weak_wine) == active_wine:
			value *= 1.5  # 酒类特攻 +50%（设计书 7.5，骨架默认无酒引时不触发）
		var final_damage: int = maxi(1, int(round(value)))
		enemy.take_damage(final_damage, origin)
		if crit:
			_spawn_float_text(enemy.global_position + Vector2(_rng.randf_range(-10.0, 10.0), -float(enemy.body_radius) - 8.0), "暴击 %d" % final_damage, Color("#F2C14E"), 14)
		else:
			_spawn_float_text(enemy.global_position + Vector2(_rng.randf_range(-10.0, 10.0), -float(enemy.body_radius) - 8.0), "%d" % final_damage, Color("#F4EFE2"), 11)


func _on_enemy_attack_landed(enemy) -> void:
	if not _active or _finishing:
		return
	if enemy == null or not is_instance_valid(enemy) or enemy.dead or not enemy.active:
		return
	if _player == null or not is_instance_valid(_player) or not (_player is Node2D):
		return
	var pn: Node2D = _player as Node2D
	var dist: float = pn.global_position.distance_to(enemy.global_position)
	if dist > float(enemy.attack_range) + 32.0:
		return  # 前摇期间玩家翻滚离开则落空
	var player_level: int = DataTables.to_int(GameState.hero.get("level", 1), 1)
	var pdef: float = DataTables.to_number(GameState.hero.get("defense", 0.0), 0.0)
	var reduce: float = clampf(pdef / (pdef + _standard_defense(float(player_level)) * 3.0), 0.0, 0.75)
	var suppress: float = clampf((float(enemy.level) - float(player_level)) * 0.015, -0.3, 0.3)
	var dmg: int = maxi(1, int(round(float(enemy.attack) * (1.0 - reduce) * (1.0 + suppress))))
	if _player.has_method("take_damage"):
		_player.take_damage(dmg, enemy.global_position)


func _on_enemy_died(enemy) -> void:
	if not _active or _finishing:
		return
	_kills += 1
	_total_exp += int(enemy.exp_reward)
	_total_money += int(enemy.drop_money)
	_spawn_float_text(enemy.global_position + Vector2(0.0, -float(enemy.body_radius) - 14.0), "击杀", Color("#D9A441"), 12, 0.9)
	_enemies.erase(enemy)
	if enemy != null and is_instance_valid(enemy):
		enemy.active = false
		enemy.queue_free()
	if _enemies.is_empty():
		_finish(true)


func _on_enemy_phase_changed(enemy, phase_num) -> void:
	if not _active or _finishing:
		return
	var phase_text: String = "二阶段" if int(phase_num) == 2 else "三阶段"
	_show_banner("%s · %s！" % [str(enemy.display_name), phase_text])
	_spawn_float_text(enemy.global_position + Vector2(0.0, -float(enemy.body_radius) - 32.0), phase_text, Color("#E05555"), 14, 1.3)


func _on_player_health_changed(hp: int, _max_hp: int) -> void:
	if not _active:
		return
	if _last_player_hp >= 0 and hp < _last_player_hp and _player != null and is_instance_valid(_player) and _player is Node2D:
		var lost: int = _last_player_hp - hp
		_spawn_float_text((_player as Node2D).global_position + Vector2(0.0, -32.0), "-%d" % lost, Color("#FF6B6B"), 11)
	_last_player_hp = hp


func _on_player_died() -> void:
	if not _active or _finishing:
		return
	_finish(false)


func _finish(victory: bool) -> void:
	if _finishing:
		return
	_finishing = true
	var result: Dictionary = {
		"victory": victory,
		"exp": _total_exp if victory else 0,
		"money": _total_money if victory else 0,
		"enemies_killed": _kills,
		"boss": _boss_id,
		"area_id": _area_id,
		"duration": snappedf(_battle_time, 0.01),
	}
	if victory:
		if int(result["exp"]) > 0:
			GameState.gain_exp(int(result["exp"]))
		if int(result["money"]) > 0:
			GameState.add_currency(int(result["money"]))
		if _kills > 0:
			GameState.stats["kills"] = int(GameState.stats.get("kills", 0)) + _kills
			GameState.stat_changed.emit("kills", GameState.stats["kills"])
			QuestManager.report_event("enemy_killed", _kills)
		for item_id in _drop_items:
			GameState.add_item(str(item_id), 1)
		if not _drop_items.is_empty():
			result["drop_item"] = str(_drop_items[0])
	else:
		# 失败：玩家 HP 恢复到 max(1, max_hp*0.3) 写回 GameState（契约 4.3）
		var max_hp: int = DataTables.to_int(GameState.hero.get("max_hp", 100), 100)
		var restored: int = maxi(1, int(round(float(max_hp) * 0.3)))
		GameState.hero["hp"] = restored
		GameState.hero_profile_changed.emit()
	_active = false
	_clear_battle()
	set_process(false)
	visible = false
	queue_redraw()
	battle_finished.emit(result)


func _clear_battle() -> void:
	if _player != null and is_instance_valid(_player):
		if _player.has_method("set_input_enabled"):
			_player.set_input_enabled(false)
		_player.queue_free()
	_player = null
	for e in _enemies:
		if e != null and is_instance_valid(e):
			e.active = false
			e.queue_free()
	_enemies.clear()
	# 清掉可能残留的层内子节点（含排队释放的旧节点）
	if _enemy_layer != null:
		for c in _enemy_layer.get_children():
			if c.is_queued_for_deletion():
				continue
			if c is Node2D:
				(c as Node2D).visible = false
			c.queue_free()
	if _player_layer != null:
		for c in _player_layer.get_children():
			if c.is_queued_for_deletion():
				continue
			if c is Node2D:
				(c as Node2D).visible = false
			c.queue_free()
	_fx.clear()
	_kills = 0
	_total_exp = 0
	_total_money = 0
	_drop_items = []
	_banner_timer = 0.0
	if _banner_label != null:
		_banner_label.visible = false
		_banner_label.modulate.a = 0.0


func _show_banner(text: String) -> void:
	if _banner_label == null:
		return
	_banner_label.text = text
	_banner_label.visible = true
	_banner_label.modulate.a = 1.0
	_banner_timer = _banner_duration


func _spawn_float_text(pos: Vector2, text: String, color: Color, font_size: int = 11, duration: float = 0.75) -> void:
	if _fx.size() >= 48:
		_fx.pop_front()
	_fx.append({
		"pos": pos,
		"text": text,
		"color": color,
		"age": 0.0,
		"duration": duration,
		"size": font_size,
		"drift": Vector2(_rng.randf_range(-14.0, 14.0), -42.0),
	})
	queue_redraw()


func _draw() -> void:
	if not _active:
		return
	var r: Rect2 = _field_rect
	var font: Font = ThemeDB.fallback_font
	# 底色与外框
	draw_rect(r.grow(40.0), _bg_color.darkened(0.3))
	draw_rect(r, _bg_color.lerp(_ground_color, 0.35))
	var inner: Rect2 = r.grow(-18.0)
	draw_rect(inner, _ground_color.darkened(0.12))
	# 地砖网格
	var step: float = 80.0
	var grid_col := Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.10)
	var gx: float = inner.position.x
	while gx <= inner.end.x:
		draw_line(Vector2(gx, inner.position.y), Vector2(gx, inner.end.y), grid_col, 1.5)
		gx += step
	var gy: float = inner.position.y
	while gy <= inner.end.y:
		draw_line(Vector2(inner.position.x, gy), Vector2(inner.end.x, gy), grid_col, 1.5)
		gy += step
	# 中央演武纹样（同心圆 + 十字，水墨感）
	var center: Vector2 = r.get_center()
	var ring_col := Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.24)
	draw_arc(center, 190.0, 0.0, TAU, 64, ring_col, 5.0)
	draw_arc(center, 130.0, 0.0, TAU, 64, ring_col, 2.5)
	draw_line(center + Vector2(-230.0, 0.0), center + Vector2(230.0, 0.0), ring_col, 2.0)
	draw_line(center + Vector2(0.0, -230.0), center + Vector2(0.0, 230.0), ring_col, 2.0)
	# 四角酒坛（纯装饰）
	for corner in [inner.position + Vector2(34.0, 34.0), Vector2(inner.end.x - 34.0, inner.position.y + 34.0), inner.end - Vector2(34.0, 34.0), Vector2(inner.position.x + 34.0, inner.end.y - 34.0)]:
		draw_circle(corner, 16.0, _ground_color.lightened(0.18))
		draw_arc(corner, 16.0, 0.0, TAU, 24, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.55), 3.0)
	# 边框
	draw_rect(inner, Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.6), false, 4.0)
	draw_rect(r, _bg_color.lightened(0.1), false, 10.0)
	# 伤害飘字
	for item in _fx:
		var age: float = float(item["age"])
		var dur: float = maxf(0.001, float(item["duration"]))
		var t: float = clampf(age / dur, 0.0, 1.0)
		var p: Vector2 = (item["pos"] as Vector2) + (item["drift"] as Vector2) * t
		var col: Color = item["color"]
		var alpha: float = 1.0 if t < 0.65 else clampf(1.0 - (t - 0.65) / 0.35, 0.0, 1.0)
		var fs: int = int(item["size"])
		var txt: String = str(item["text"])
		var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos2: Vector2 = p + Vector2(-tw * 0.5, 0.0)
		draw_string_outline(font, pos2, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.04, 0.04, 0.04, alpha))
		draw_string(font, pos2, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.r, col.g, col.b, alpha))
