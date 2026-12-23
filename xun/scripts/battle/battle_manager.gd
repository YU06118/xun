class_name BattleManager
extends Node2D
## 战斗管理器（契约 4.3）：独立战斗场景的生成、结算、胜负与奖励。
## 流程：_ready 隐藏自身 → Main 调 start_battle(config) → 生成战斗玩家与敌人 →
## 玩家 attack_requested 结算伤害（醉意加成/防御减伤/暴击/等级压制/酒类特攻）→
## 全灭敌人胜利 / 玩家死亡失败 → battle_finished(result) → 隐藏自身等待下一次。
## 场地：1600×900 逻辑像素，按区域配色用 battle_scene_painter.gd 绘制精细夜景古村祠堂前
## （星空月轮、远山屋脊剪影、陈氏宗祠、灯笼暖光、透视石板庭院、酒坛水洼落叶、暗角），
## 叠加萤火/尘埃、挥砍弧光、命中剑气、击杀纸屑、攻击预警与带描边楷体伤害数字。

const EnemyScript = preload("res://scripts/battle/battle_enemy.gd")
const ScenePainter = preload("res://scripts/battle/battle_scene_painter.gd")
const EnemyPainter = preload("res://scripts/battle/battle_enemy_painter.gd")
const HeroPainter = preload("res://scripts/player/hero_painter.gd")
const BATTLE_LABEL_OVERLAY := preload("res://scripts/ui/battle_label_overlay.gd")
const B8Mechanics = preload("res://scripts/systems/boss_b8_mechanics.gd")
const B7hMechanics = preload("res://scripts/systems/boss_b7h_mechanics.gd")
const B1Mechanics = preload("res://scripts/systems/boss_b1_mechanics.gd")
const XinMechanics = preload("res://scripts/systems/boss_xin_mechanics.gd")
const HdPixel = preload("res://scripts/systems/hd_pixel.gd")
const HdBattleScene = preload("res://scripts/battle/hd_pixel_battle_scene.gd")

signal battle_finished(result: Dictionary)

const FIELD_POS := Vector2(0.0, 0.0)
const FIELD_SIZE := Vector2(1600.0, 900.0)
const PLAYER_SPAWN := Vector2(260.0, 450.0)
const ATTACK_ARC_DEG := 62.0     # 普攻扇形半角（度）
const BURN_TICK: float = 0.5     # 灼烧 DoT 结算拍长（秒）
# —— 真实短时 hitstop（冻结战斗模拟，结束/中止清理）——
const HITSTOP_HIT := 0.06        # 普通命中
const HITSTOP_CRIT := 0.09       # 暴击
# 普通格挡 0.05 / 精准格挡 0.09 的顿帧常量在 player.gd（BLOCK_HITSTOP / PERFECT_BLOCK_HITSTOP）。
# v1.14 技能自带霸体/减伤（skills.csv effect 文案落地；更高减伤与霸体 30% 取最高不叠加）
# tx_u1 金刚不坏：5 秒减伤 80%（受伤 ×0.20）；tixiu_a9 金钟：短时间霸体，表未给更高减伤，
# 按霸体默认 30% 减伤（受伤 ×0.70），时长 3 秒为可调参默认值，QA 已注明来源。
const SKILL_ARMOR_BUFFS := {
	"tx_u1": {"duration": 5.0, "dr_taken": 0.20},
	"tixiu_a9": {"duration": 3.0, "dr_taken": 0.70},
}

var _active: bool = false
var _finishing: bool = false
var _field_rect: Rect2 = Rect2(FIELD_POS, FIELD_SIZE)
var _enemies: Array = []
var _player: Node = null
var _player_layer: Node2D = null
var _enemy_layer: Node2D = null
var _fx_layer: Node2D = null
var _backdrop: Node2D = null
var _fx: Array = []              # 伤害飘字：{pos, text, color, age, duration, size, drift}
var _kills: int = 0
var _total_exp: int = 0
var _total_money: int = 0
var _drop_items: Array = []
var _boss_id: String = ""
var _area_id: String = "area_01"
## E3/E4 试炼 Boss 机制控制器（食面者 / 食火者）；非试炼关为空
var _trial: TrialBoss = null
## b7 专属机制控制器；非主线关底 Boss 为 null
var _special: BossSpecialMechanics = null
var _special_blades: Array = []
## b8 问天·天门一目专属机制控制器；其余 Boss 保持原战斗流程
var _b8: BossB8Mechanics = null
## b7h 第七章章末终章 Boss「淮」专属机制控制器；其余战斗为 null
var _b7h: BossB7hMechanics = null
## b1 千面假人专属三阶段机制控制器；其余 Boss 为 null
var _b1: RefCounted = null
var _b1_base_attack: int = 0
var _b1_base_cooldown: float = 0.0
# CH1-05：三阶段砸地预警圈（先画圈，0.6 秒后结算）与扫臂二段延迟命中
var _b1_slam_telegraphs: Array = []
var _b1_spin_followups: Array = []
## 第五章隐藏支线 Boss「鑫」专属机制控制器；其余战斗为 null
var _xin: RefCounted = null
var _battle_time: float = 0.0
var _burn_tick_timer: float = 0.0   # 灼烧 DoT 结算累计计时（0.5s 一拍）
var _bg_color: Color = Color("#141414")
var _ground_color: Color = Color("#2B2622")
var _accent_color: Color = Color("#8C2F32")
var _banner_label: Label = null
var _banner_ornament: Control = null
var _banner_timer: float = 0.0
var _banner_duration: float = 2.4
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_player_hp: int = -1
var _enemy_attack_seq: Dictionary = {}  # enemy instance id -> 本次战斗内的攻击序号（生成 move_id）
# —— B 方案高度分层（M2）：场地平台表与总开关；开关关闭时等价 v1.14 行为 ——
var _platforms: Array = []
var height_system_enabled: bool = true


## M7：经 AudioManager 按 manifest id 播放战斗音效；管理器缺失/缺文件静默返回。
func _sfx(id: String, volume_db: float = 0.0) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx_id"):
		am.call("play_sfx_id", id, volume_db)

# —— 表现层内部状态 ——
var _time: float = 0.0
var _title_font: Font = null
var _body_font: Font = null
var _sparks: Array = []          # 命中/击杀/挥砍粒子
var _ambient: Array = []         # 萤火/尘埃
var _cam: Camera2D = null
var _shake_time: float = 0.0
var _shake_strength: float = 0.0
var _hitstop_timer: float = 0.0   # >0 即战斗模拟冻结中（hitstop），倒计时结束自动恢复
var _phase_flash: float = 0.0
var _player_slash: Array = []    # 剑气记录 {pos, dir, age, duration, reach, crit}
var _banner_age: float = 0.0
var _battle_label_layer: CanvasLayer = null  # 屏幕空间高清名牌/伤害数字层


## 背景静态层：仅当战斗开始/区域切换时重绘一次。
class BackdropLayer extends Node2D:
	var mgr: Node = null
	var area_id: String = "area_01"
	var bg: Color = Color("#141414")
	var ground: Color = Color("#2B2622")
	var accent: Color = Color("#8C2F32")
	var baked: ImageTexture = null

	func _draw() -> void:
		if baked != null:
			# 静态背景已离屏烘焙为一张贴图，避免每帧重放全部矢量绘制（VQ-05 性能）
			draw_texture(baked, Vector2.ZERO)
		else:
			ScenePainter.draw_static(self, area_id, bg, ground, accent)


## 前景动态层：粒子、伤害数字、预警高亮、暗角。
class FxLayer extends Node2D:
	var mgr: Node = null

	func _draw() -> void:
		if mgr != null and is_instance_valid(mgr):
			mgr._draw_fx(self)


## Boss 横幅装饰：两侧墨带、金线、菱形纹与印章。
class BannerOrnament extends Control:
	var mgr: Node = null

	func _draw() -> void:
		if mgr != null and is_instance_valid(mgr):
			mgr._draw_banner_ornament(self)


func _ready() -> void:
	HdPixel.apply_nearest_filter(self)
	_rng.randomize()
	_title_font = HeroPainter.get_title_font()
	_body_font = HeroPainter.get_kai_font()
	_backdrop = BackdropLayer.new()
	_backdrop.name = "Backdrop"
	(_backdrop as BackdropLayer).mgr = self
	add_child(_backdrop)
	_player_layer = Node2D.new()
	_player_layer.name = "PlayerLayer"
	add_child(_player_layer)
	_enemy_layer = Node2D.new()
	_enemy_layer.name = "EnemyLayer"
	add_child(_enemy_layer)
	_fx_layer = FxLayer.new()
	_fx_layer.name = "FxLayer"
	(_fx_layer as FxLayer).mgr = self
	add_child(_fx_layer)
	_battle_label_layer = BATTLE_LABEL_OVERLAY.new() as CanvasLayer
	if _battle_label_layer != null:
		_battle_label_layer.name = "BattleLabelLayer"
		_battle_label_layer.set("mgr", self)
		_battle_label_layer.visible = false
		add_child(_battle_label_layer)
	_build_overlay()
	# 契约：_ready 隐藏自身，等 start_battle(config)
	visible = false
	set_process(false)


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "BattleOverlay"
	layer.layer = 6
	add_child(layer)
	# 横幅装饰（墨带 + 金线 + 菱形纹 + 朱印）
	_banner_ornament = BannerOrnament.new()
	_banner_ornament.name = "BannerOrnament"
	_banner_ornament.anchor_left = 0.0
	_banner_ornament.anchor_right = 1.0
	_banner_ornament.anchor_top = 0.0
	_banner_ornament.anchor_bottom = 0.0
	_banner_ornament.offset_left = 0.0
	_banner_ornament.offset_right = 0.0
	_banner_ornament.offset_top = 30.0
	_banner_ornament.offset_bottom = 158.0
	_banner_ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_banner_ornament as BannerOrnament).mgr = self
	_banner_ornament.modulate.a = 0.0
	_banner_ornament.visible = false
	layer.add_child(_banner_ornament)
	_banner_label = Label.new()
	_banner_label.name = "Banner"
	_banner_label.anchor_left = 0.0
	_banner_label.anchor_right = 1.0
	_banner_label.anchor_top = 0.0
	_banner_label.anchor_bottom = 0.0
	_banner_label.offset_top = 58.0
	_banner_label.offset_bottom = 132.0
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.add_theme_font_override("font", _title_font if _title_font != null else ThemeDB.fallback_font)
	_banner_label.add_theme_font_size_override("font_size", 44)
	_banner_label.add_theme_color_override("font_color", Color("#F0D9A4"))
	_banner_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.02, 0.85))
	_banner_label.add_theme_constant_override("shadow_offset_x", 3)
	_banner_label.add_theme_constant_override("shadow_offset_y", 4)
	_banner_label.add_theme_constant_override("shadow_outline_size", 8)
	_banner_label.add_theme_color_override("font_outline_color", Color(0.10, 0.04, 0.04, 0.96))
	_banner_label.add_theme_constant_override("outline_size", 12)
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


## 敌人侧信号守卫：已连接则跳过，避免重复接线产生多份回调。
func _ensure_enemy_signals(enemy) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy.has_signal("attack_landed") and not enemy.attack_landed.is_connected(_on_enemy_attack_landed):
		enemy.attack_landed.connect(_on_enemy_attack_landed)
	if enemy.has_signal("died") and not enemy.died.is_connected(_on_enemy_died):
		enemy.died.connect(_on_enemy_died)
	if enemy.has_signal("phase_changed") and not enemy.phase_changed.is_connected(_on_enemy_phase_changed):
		enemy.phase_changed.connect(_on_enemy_phase_changed)
	if enemy.has_signal("special_move_requested") and not enemy.special_move_requested.is_connected(_on_enemy_special_move):
		enemy.special_move_requested.connect(_on_enemy_special_move)


## v1.11 记仇一击中止战斗：清场、不计奖励/次数/门票；不发 battle_finished（由 Main 走黑屏传送流程）。
func abort_battle() -> void:
	_finishing = false
	_active = false
	_boss_id = ""
	_kills = 0
	_total_exp = 0
	_total_money = 0
	_drop_items = []
	_last_player_hp = -1
	_clear_battle()
	visible = false
	set_process(false)


## 开始一场战斗。config = {"enemies": Array[String], "boss": String, "area_id": String}
func start_battle(config: Dictionary) -> void:
	_clear_battle()
	_active = true
	_finishing = false
	_battle_time = 0.0
	_time = 0.0
	_burn_tick_timer = 0.0
	_kills = 0
	_total_exp = 0
	_total_money = 0
	_drop_items = []
	_fx.clear()
	_sparks.clear()
	_player_slash.clear()
	_last_player_hp = -1
	_boss_id = str(config.get("boss", "")).strip_edges()
	_area_id = str(config.get("area_id", "area_01")).strip_edges()
	if _area_id == "":
		_area_id = "area_01"
	_platforms.clear()
	if height_system_enabled:
		var raw_platforms: Variant = config.get("platforms", [])
		if raw_platforms is Array and not raw_platforms.is_empty():
			for raw in raw_platforms:
				var norm: Dictionary = HeightRules.normalize_platform(raw)
				if not norm.is_empty():
					_platforms.append(norm)
		else:
			_platforms = HeightRules.load_area_platforms(_area_id, "battle")
	var enemies_cfg: Array = []
	var raw_enemies: Variant = config.get("enemies", [])
	if raw_enemies is Array:
		enemies_cfg = raw_enemies
	_apply_area_theme(_area_id)
	_refresh_backdrop()
	_spawn_player()
	_spawn_enemies(enemies_cfg, _boss_id)
	_setup_trial_controller()
	_setup_special()
	_setup_b8()
	_setup_b7h()
	_setup_b1()
	_setup_xin()
	if _player == null or _enemies.is_empty():
		push_warning("[BattleManager] 战斗初始化失败：玩家或敌人缺失（boss=%s, enemies=%s）" % [_boss_id, str(enemies_cfg)])
		_active = false
		_clear_battle()
		visible = false
		if _battle_label_layer != null:
			_battle_label_layer.visible = false
		set_process(false)
		# 避免 Main 卡在战斗状态：延迟发一次失败结果
		call_deferred("_emit_fallback_failure")
		return
	_last_player_hp = int(GameState.hp)
	_prepare_ambient()
	visible = true
	if _battle_label_layer != null:
		_battle_label_layer.visible = true
	set_process(true)
	queue_redraw()
	if _fx_layer != null:
		_fx_layer.queue_redraw()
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
	# v13 基线未提供区域配色表（旧 areas 表已归档 legacy），战斗场景沿用默认夜景古村配色。
	var row: Dictionary = {}
	if DataTables.has_table("areas"):
		row = DataTables.get_row("areas", area_id, "area_id")
	if row.is_empty():
		return
	_bg_color = _parse_color(str(row.get("color_bg", "")), _bg_color)
	_ground_color = _parse_color(str(row.get("color_ground", "")), _ground_color)
	_accent_color = _parse_color(str(row.get("color_accent", "")), _accent_color)


func _parse_color(text: String, fallback: Color) -> Color:
	var t: String = text.strip_edges()
	if t == "" or not Color.html_is_valid(t):
		return fallback
	return Color.html(t)


func _refresh_backdrop() -> void:
	if _backdrop != null and _backdrop is BackdropLayer:
		var bd: BackdropLayer = _backdrop as BackdropLayer
		bd.area_id = _area_id
		bd.bg = _bg_color
		bd.ground = _ground_color
		bd.accent = _accent_color
		bd.queue_redraw()
		_bake_backdrop.call_deferred(bd)


## 关键 await 后复检：节点非空且仍在场景树/未释放。
func _backdrop_valid(bd) -> bool:
	return bd != null and is_instance_valid(bd)


## 将战斗静态背景离屏烘焙为 1600×900 贴图（只做一次）；headless/失败时回退直接绘制。
func _bake_backdrop(bd: BackdropLayer) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _backdrop_valid(bd):
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(int(FIELD_SIZE.x), int(FIELD_SIZE.y))
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	vp.gui_disable_input = true
	var tmp := BackdropLayer.new()
	tmp.area_id = bd.area_id
	tmp.bg = bd.bg
	tmp.ground = bd.ground
	tmp.accent = bd.accent
	vp.add_child(tmp)
	add_child(vp)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = null
	var vtex: Texture2D = vp.get_texture()
	if vtex != null:
		img = vtex.get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return
	if not _backdrop_valid(bd):
		return
	bd.baked = ImageTexture.create_from_image(img)
	bd.queue_redraw()


func _prepare_ambient() -> void:
	_ambient.clear()
	var prng := RandomNumberGenerator.new()
	prng.seed = 4207 + (abs(_area_id.hash()) % 131)
	# 萤火（贴近灯笼与树影/草丛，缓慢游走）
	for i in 26:
		var zone: int = i % 3
		var base := Vector2(prng.randf_range(60.0, 1540.0), prng.randf_range(300.0, 860.0))
		if zone == 0:
			base = Vector2(prng.randf_range(230.0, 520.0), prng.randf_range(300.0, 420.0))
		elif zone == 1:
			base = Vector2(prng.randf_range(1120.0, 1400.0), prng.randf_range(300.0, 420.0))
		_ambient.append({
			"kind": "firefly", "base": base,
			"phase": prng.randf_range(0.0, TAU), "speed": prng.randf_range(0.25, 0.6),
			"amp": prng.randf_range(14.0, 46.0), "size": prng.randf_range(1.4, 2.8),
			"warm": prng.randf() < 0.7,
		})
	# 浮尘/光点（全屏缓慢上浮/飘动，远处的偏小偏淡）
	for i in 40:
		_ambient.append({
			"kind": "dust",
			"base": Vector2(prng.randf_range(20.0, 1580.0), prng.randf_range(180.0, 880.0)),
			"phase": prng.randf_range(0.0, TAU), "speed": prng.randf_range(0.15, 0.45),
			"amp": prng.randf_range(6.0, 22.0), "size": prng.randf_range(0.8, 2.0),
			"warm": prng.randf() < 0.5,
		})
	# 偶发飘落的枯叶（沿斜向慢飘）
	for i in 7:
		_ambient.append({
			"kind": "leaf",
			"base": Vector2(prng.randf_range(100.0, 1500.0), prng.randf_range(40.0, 380.0)),
			"phase": prng.randf_range(0.0, TAU), "speed": prng.randf_range(0.55, 0.95),
			"amp": prng.randf_range(16.0, 34.0), "size": prng.randf_range(2.6, 4.6),
			"warm": prng.randf() < 0.45,
		})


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
	if p.has_method("set_platforms"):
		p.call("set_platforms", _platforms)
	if "height_system_enabled" in p:
		p.set("height_system_enabled", height_system_enabled)
	if p is Node2D:
		(p as Node2D).position = PLAYER_SPAWN
		(p as Node2D).visible = true
	if p.has_signal("attack_requested") and not p.is_connected("attack_requested", _on_player_attack_requested):
		p.connect("attack_requested", _on_player_attack_requested)
	if p.has_signal("died") and not p.is_connected("died", _on_player_died):
		p.connect("died", _on_player_died)
	if p.has_signal("health_changed") and not p.is_connected("health_changed", _on_player_health_changed):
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
	# HD 像素（P0）：战斗相机 zoom 统一 2.0；关闭开关回退 2.2
	cam.zoom = HdPixel.battle_camera_zoom()
	cam.position_smoothing_enabled = not HdPixel.is_enabled()
	cam.position_smoothing_speed = 8.0
	cam.offset = Vector2.ZERO
	cam.make_current()
	_cam = cam


func _enemy_bounds() -> Rect2:
	# 敌人活动区：避开顶部横幅与边框
	return Rect2(_field_rect.position.x + 24.0, _field_rect.position.y + 130.0, _field_rect.size.x - 48.0, _field_rect.size.y - 158.0)


func _enemy_tags(enemy_id: String) -> Array:
	if enemy_id == "" or not DataTables.has_table("enemy_tags"):
		return []
	var row: Dictionary = DataTables.get_row("enemy_tags", enemy_id, "enemy_id")
	if row.is_empty():
		return []
	var raw: String = str(row.get("tags", ""))
	var out: Array = []
	for part in raw.split(",", false):
		var t: String = part.strip_edges()
		if t != "":
			out.append(t)
	return out


func _spawn_enemies(enemies_cfg: Array, boss_id: String) -> void:
	var datas: Array = []
	if boss_id != "":
		var row: Dictionary = {}
		if DataTables.has_table("bosses"):
			row = DataTables.get_row("bosses", boss_id, "id")
		if row.is_empty():
			push_warning("[BattleManager] bosses 表缺少 Boss：%s，使用默认数值" % boss_id)
			row = {
				"id": boss_id, "name": "守关者", "region": 1, "phase2_hp": 66, "phase3_hp": 33,
				"atk": 30, "def": 15, "exp": 200,
			}
		var region: int = DataTables.to_int(row.get("region", 1), 1)
		var boss_hp: int = 2000 + region * 2000  # v13 bosses.csv 未给绝对血量，按区域默认（遗留口径）
		datas.append({
			"id": str(row.get("id", boss_id)),
			"name": str(row.get("name", "守关者")),
			"kind": "boss",
			"level": region,
			"max_hp": boss_hp,
			"attack": DataTables.to_int(row.get("atk", 30), 30),
			"defense": DataTables.to_int(row.get("def", 10), 10),
			"speed": 70.0,
			"attack_range": 112.0,
			"attack_cooldown": 2.2,
			"exp": DataTables.to_int(row.get("exp", 0), 0),
			"money": 0,
			"phase2_pct": DataTables.to_number(row.get("phase2_hp", 66.0), 66.0),
			"phase3_pct": DataTables.to_number(row.get("phase3_hp", 33.0), 33.0),
			"weak_wine": str(row.get("wine_tag", "")),
			"description": str(row.get("desc", "")),
			"faction": "none",
			"tags": _enemy_tags(str(row.get("id", boss_id))),
			"trial_id": boss_id if boss_id in ["shi_mian_zhe", "shi_huo_zhe"] else "",
			"performable": 1 if boss_id == "shi_mian_zhe" else 0,
			"burnable": 1 if boss_id == "shi_huo_zhe" else 0,
		})
		var drop_item: String = str(row.get("loot_id", "")).strip_edges()
		if drop_item != "":
			_drop_items.append(drop_item)
	else:
		for mid in enemies_cfg:
			var id: String = str(mid).strip_edges()
			if id == "":
				continue
			var row2: Dictionary = {}
			if DataTables.has_table("monsters"):
				row2 = DataTables.get_row("monsters", id, "id")
			if row2.is_empty():
				push_warning("[BattleManager] monsters 表缺少敌人：%s，使用默认数值" % id)
				row2 = {
					"id": id, "name": id, "region": 1, "elite": 0, "hp": 80,
					"atk": 14, "def": 0, "exp": 20,
				}
			var elite: bool = DataTables.to_int(row2.get("elite", 0), 0) != 0
			datas.append({
				"id": str(row2.get("id", id)),
				"name": str(row2.get("name", id)),
				"kind": "elite" if elite else "normal",
				"level": DataTables.to_int(row2.get("region", 1), 1),
				"max_hp": DataTables.to_int(row2.get("hp", 80), 80),
				"attack": DataTables.to_int(row2.get("atk", 14), 14),
				"defense": DataTables.to_int(row2.get("def", 0), 0),
				"speed": 90.0,
				"attack_range": 108.0 if str(row2.get("behavior", "")) == "wide_sweep" else 62.0,
				"attack_cooldown": 2.6 if str(row2.get("behavior", "")) == "wide_sweep" else 1.8,
				"exp": DataTables.to_int(row2.get("exp", 0), 0),
				"money": 0,
				"weak_wine": str(row2.get("wine_tag", "")),
				"description": str(row2.get("desc", "")),
				"faction": "none",
				"tags": _enemy_tags(str(row2.get("id", id))),
				"burnable": int(row2.get("burnable", 0)),
				"performable": int(row2.get("performable", 1)),
				"height_mode": str(row2.get("height_mode", "ground")),
				"body_height": row2.get("body_height", ""),
				"behavior": str(row2.get("behavior", "basic")),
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
		enemy.set_platforms(_platforms)
		var spawn_h: float = HeightRules._to_float(data.get("spawn_h", 0.0), 0.0)
		if spawn_h > 0.0:
			enemy.set("z_height", spawn_h)
			enemy.set("support_height", spawn_h)
		enemy.plate_row = i % 3
		enemy.position = pos
		enemy.target = _player
		enemy.bounds = spawn_bounds
		_enemy_layer.add_child(enemy)
		_ensure_enemy_signals(enemy)
		_enemies.append(enemy)


func _process(delta: float) -> void:
	if not _active:
		return
	# hitstop：冻结战斗模拟（敌人/技能/客座/Boss 控制器/灼烧），FX 与镜头仍按真实 delta 推进
	var sim_delta := delta
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		sim_delta = 0.0
	_battle_time += delta
	_time += delta
	# 灼烧 DoT：每 0.5s 结算一次，敌人死亡即取消灼烧；hitstop 期间不累计拍长
	_burn_tick_timer += sim_delta
	while _burn_tick_timer >= BURN_TICK:
		_burn_tick_timer -= BURN_TICK
		_process_burns(BURN_TICK)
	# M4-5：技能冷却倒计时 + Q/E/R/X 施放
	var _ss: Variant = _skill_system()
	if _ss != null:
		_ss.call("tick", sim_delta)
	_handle_skill_inputs()
	# E1/E2：客座前摇推进 + 临时位/C/V 路由；E3/E4：试炼 Boss 机制推进
	_tick_guest_systems(sim_delta)
	_handle_guest_inputs()
	_tick_special(sim_delta)
	_tick_b8(sim_delta)
	_tick_b7h(sim_delta)
	_tick_b1(sim_delta)
	_tick_xin(sim_delta)
	# 飘字寿命
	if not _fx.is_empty():
		for i in range(_fx.size() - 1, -1, -1):
			var item: Dictionary = _fx[i]
			item["age"] = float(item["age"]) + delta
			if float(item["age"]) >= float(item["duration"]):
				_fx.remove_at(i)
	# 粒子与剑气寿命
	if not _sparks.is_empty():
		for i in range(_sparks.size() - 1, -1, -1):
			var s: Dictionary = _sparks[i]
			s["age"] = float(s["age"]) + delta
			if float(s["age"]) >= float(s["life"]):
				_sparks.remove_at(i)
				continue
			if s.has("vel"):
				s["vel"] = (s["vel"] as Vector2) * (1.0 - 2.4 * delta)
				s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * delta
			if s.has("gravity"):
				s["vel"] = (s["vel"] as Vector2) + Vector2(0.0, float(s["gravity"])) * delta
	if not _player_slash.is_empty():
		for i in range(_player_slash.size() - 1, -1, -1):
			var sl: Dictionary = _player_slash[i]
			sl["age"] = float(sl["age"]) + delta
			if float(sl["age"]) >= float(sl["duration"]):
				_player_slash.remove_at(i)
	# 横幅淡出
	if _banner_timer > 0.0:
		_banner_timer -= delta
		_banner_age += delta
		var ba: float = clampf(_banner_timer / 0.5, 0.0, 1.0)
		if _banner_label != null:
			_banner_label.modulate.a = ba
			if _banner_timer <= 0.0:
				_banner_label.visible = false
		if _banner_ornament != null:
			_banner_ornament.modulate.a = ba
			if _banner_timer <= 0.0:
				_banner_ornament.visible = false
			else:
				_banner_ornament.queue_redraw()
	# 阶段闪光衰减
	if _phase_flash > 0.0:
		_phase_flash = maxf(0.0, _phase_flash - delta * 1.8)
	# 镜头微震（受击/暴击/击杀/Boss 阶段切换）
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		if _cam != null and is_instance_valid(_cam):
			var k: float = _shake_time / 0.16
			_cam.offset = Vector2(sin(_time * 91.0), cos(_time * 73.0)) * _shake_strength * clampf(k, 0.0, 1.0)
		if _shake_time <= 0.0 and _cam != null and is_instance_valid(_cam):
			_cam.offset = Vector2.ZERO
	# 把玩家限制在场内
	if _player != null and is_instance_valid(_player) and _player is Node2D:
		var pn: Node2D = _player as Node2D
		pn.position.x = clampf(pn.position.x, _field_rect.position.x + 28.0, _field_rect.end.x - 28.0)
		pn.position.y = clampf(pn.position.y, _field_rect.position.y + 120.0, _field_rect.end.y - 40.0)
	# 保险：玩家死亡信号丢失时也能判负
	if _player != null and is_instance_valid(_player) and _player.has_method("is_dead"):
		if bool(_player.is_dead()) and not _finishing:
			_finish(false)
	# 动态前景重绘
	if _fx_layer != null and is_instance_valid(_fx_layer):
		_fx_layer.queue_redraw()
	# HD 像素（P0）：相机位置与震屏偏移吸附整数美术像素（只动渲染，不改逻辑坐标）
	if HdPixel.is_enabled():
		if _cam != null and is_instance_valid(_cam):
			_cam.offset = HdPixel.snap_vec(_cam.offset)
		HdPixel.snap_camera(_cam)


func _standard_defense(level: int) -> float:
	# M4-7：同级标准防御口径移交 CombatFormula（数值读 combat_rules.csv）
	return CombatFormula.standard_defense(level)


## 给敌人挂/刷新灼烧：层数封顶 BURN_MAX_STACKS，时长刷新为 BURN_DURATION。
func _apply_burn(enemy, stacks: int) -> void:
	enemy.burn_stacks = mini(WineEffects.BURN_MAX_STACKS, enemy.burn_stacks + stacks)
	enemy.burn_time = WineEffects.BURN_DURATION


## 灼烧 DoT 结算：每层每秒 BURN_DPS_PER_STACK，按 tick 折算；超时清层，死亡由 died 信号清理。
func _process_burns(tick: float) -> void:
	for enemy in _enemies.duplicate():
		if enemy == null or not is_instance_valid(enemy) or enemy.dead or not enemy.active:
			continue
		if enemy.burn_stacks <= 0:
			continue
		enemy.burn_time -= tick
		var burn_ratio := CombatFormula.rule("burn_dps_per_stack", WineEffects.BURN_DPS_PER_STACK)
		var dot: int = maxi(1, int(round(float(enemy.burn_stacks) * burn_ratio * tick)))
		# DoT 不触发受击闪白/击退，出小额灼烧伤害字（普通字号，非暴击大字）
		var applied: bool = _deal_player_damage(enemy, dot, enemy.global_position, false, "dot")
		if applied and not enemy.dead:
			_spawn_float_text(_float_spawn_pos(enemy, _rng.randf_range(-8.0, 8.0)), "%d" % dot, Color("#E8834A"), 12, 0.6, false)
		if not enemy.dead and enemy.burn_time <= 0.0:
			enemy.burn_stacks = 0
			enemy.burn_time = 0.0


## 玩家普攻结算：扇形范围内敌人受伤（契约 4.3 / 设计书 6.7；M4-7 公式走 CombatFormula）。
# —— B 方案高度分层（M2）辅助 ——

## 节点属性读取（Object.get 仅 1 参，缺省返回 fallback；兼容 player.gd 尚未合入高度字段的阶段）。
static func _node_get(n: Node, key: String, fallback: Variant) -> Variant:
	if n == null:
		return fallback
	var v: Variant = n.get(key)
	if v == null:
		return fallback
	return v


static func _node_float(n: Node, key: String, fallback: float) -> float:
	var v: Variant = _node_get(n, key, fallback)
	if v is int or v is float:
		return float(v)
	return fallback


func _player_height() -> float:
	if _player == null:
		return 0.0
	return float(_node_get(_player, "z_height", 0.0))


func _player_body_height() -> float:
	if _player == null:
		return HeightRules.PLAYER_BODY_HEIGHT
	var v: Variant = _node_get(_player, "body_height", null)
	if v == null or str(v).strip_edges() == "":
		return HeightRules.PLAYER_BODY_HEIGHT
	return float(v)


func _player_in_air() -> bool:
	if _player == null:
		return false
	if _player.has_method("is_in_air"):
		return bool(_player.call("is_in_air"))
	var z: float = float(_node_get(_player, "z_height", 0.0))
	var sup: float = float(_node_get(_player, "support_height", 0.0))
	return bool(_node_get(_player, "is_airborne", false)) or z > sup + 0.5


## 玩家普攻高度带：落地 ground_melee，离地 air_attack。
func _player_attack_profile() -> String:
	return "air_attack" if _player_in_air() else "ground_melee"


## 敌人招式高度带：优先 current_move_id 查 height_moves；查不到回退 attack_height_tag；默认 legacy_all。
func _resolve_enemy_profile(enemy) -> Dictionary:
	var mid: String = str(_node_get(enemy, "current_move_id", ""))
	if mid != "":
		var by_move: Dictionary = HeightRules.move_profile(mid)
		if str(by_move.get("height_tag", HeightRules.TAG_LEGACY_ALL)) != HeightRules.TAG_LEGACY_ALL:
			return by_move
	var tag: String = str(_node_get(enemy, "attack_height_tag", HeightRules.TAG_LEGACY_ALL)).strip_edges()
	if tag == "":
		tag = HeightRules.TAG_LEGACY_ALL
	return HeightRules.resolve_profile(tag)


func _on_player_attack_requested(origin: Vector2, direction: Vector2, damage: int, reach: float) -> void:
	if not _active or _finishing:
		return
	# CH1-05：贴假脸期间连按攻击即撕掉假脸（撕满计数复位后清方向反转）。
	if _boss_id == "b1" and _b1 != null and _player != null \
			and _player.has_method("is_face_swapped") and bool(_player.is_face_swapped()):
		if bool(_b1.call("tear_off_press")) and _player.has_method("clear_face_swap"):
			_player.call("clear_face_swap")
	var dir: Vector2 = direction.normalized() if direction.length() > 0.001 else Vector2.RIGHT
	var arc_cos: float = cos(deg_to_rad(ATTACK_ARC_DEG))
	var base_damage: int = damage
	if base_damage <= 0:
		base_damage = int(GameState.attack)
	if reach <= 0.0:
		reach = 90.0
	# 暴击率：优先读玩家接口（基础 crit_rate + 醉意暴击 + 酒暴击，已在 player.gd 汇总一次）；
	# 桩玩家没有该方法时回退到 GameState.current_crit_rate()，不重复叠加。
	var crit_chance: float
	if _player != null and _player.has_method("get_crit_chance"):
		crit_chance = float(_player.get_crit_chance()) / 100.0
	else:
		crit_chance = GameState.current_crit_rate()
	crit_chance = clampf(crit_chance, 0.0, 1.0)
	var player_level: int = GameState.level
	# 烧刀子：本次普攻预留的灼烧层数（命中至少一个敌人才消耗，挥空不清零）
	var burn_stacks: int = maxi(0, WineEffects.pending_burn())
	var active_wine: String = WineEffects.active_wine_id()
	var attacker_tags: Array = WineEffects.active_tags()
	var hit_any: bool = false
	var swing_hit: Dictionary = {}  # 本次挥砍已命中的敌人实例：同一挥砍同目标只命中一次
	for enemy in _enemies.duplicate():
		if enemy == null or not is_instance_valid(enemy) or enemy.dead or not enemy.active:
			continue
		var eid: int = enemy.get_instance_id()
		if swing_hit.has(eid):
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
		# 高度带过滤：2D 距离/扇形通过后再判垂直重叠；不通过跳过（后续伤害/灼烧/背击/特效不动）
		if height_system_enabled:
			var enemy_z: float = float(_node_get(enemy, "z_height", 0.0))
			var enemy_body: float = float(_node_get(enemy, "body_height", 64.0))
			if not HeightRules.height_band_ok(_player_height(), _player_attack_profile(), enemy_z, enemy_body):
				continue
		# b8 凝视锁定期：绕背偷袭判无效（背击失效）
		if _b8 != null and bool(enemy.is_boss) and not _b8_backstab_valid() and _b8_is_rear_hit(enemy, origin):
			continue
		# 普攻伤害 = 攻击 × (1 − 减伤率) × 等级压制 × 暴击倍率 × 克制倍率；
		# 醉意/酒 buff 与天赋动态加成汇总进 extra_mult（沿用既有乘区，不重复叠加）。
		var wine_mult: float = WineEffects.get_damage_multiplier(enemy.tags)
		var talent_mult := 1.0
		if GameState.get("talent_system") != null:
			talent_mult = GameState.talent_system.dynamic_attack_mult(enemy)
		var res: Dictionary = CombatFormula.calc_player_hit(
			float(base_damage), player_level, float(enemy.defense), enemy.level,
			crit_chance, GameState.crit_dmg,
			{
				"weak_wine_id": enemy.weak_wine,
				"active_wine_id": active_wine,
				"target_tags": enemy.tags,
				"attacker_tags": attacker_tags,
				"extra_mult": wine_mult * talent_mult,
			})
		var final_damage: int = res.damage
		var crit: bool = res.crit
		# 酒类特攻倍率（雷音阴邪 / 黄泉鬼类，按 enemy_tags 判定）已并入 CombatFormula 克制乘区
		# M4-3：天赋动态攻击加成（t9 醉意≥60 攻击 +15%；t10 对眩晕/倒地敌人 +20%，控制状态接入前占位）
		var hit_pos: Vector2 = enemy.global_position + Vector2(0.0, -float(_node_get(enemy, "z_height", 0.0)))
		var was_alive: bool = not enemy.dead
		var applied: bool = _deal_player_damage(enemy, final_damage, origin, true, "normal")
		if not applied:
			# b7h 魂浴 miss：已由结算层出 MISS 飘字，不挂灼烧/背击/命中特效
			hit_any = true
			continue
		swing_hit[eid] = true
		# 灼烧 DoT：命中存活敌人挂/刷新层数（层数上限由 WineEffects 常量约束）
		if burn_stacks > 0 and not enemy.dead:
			_apply_burn(enemy, burn_stacks)
		if _b8 != null and bool(enemy.is_boss):
			_b8_on_boss_hit(enemy, "normal")
		hit_any = true
		_spawn_hit_fx(hit_pos, dir, enemy.body_radius, crit, enemy.is_boss, float(enemy.defense))
		_shake(0.16 if crit else 0.10, 4.2 if crit else 2.4)
		# 真实短时 hitstop：普通命中 0.06 / 暴击 0.09（冻结战斗模拟，结束自动恢复）
		set_hitstop(HITSTOP_CRIT if crit else HITSTOP_HIT)
		if crit:
			_sfx("sfx_battle_crit_hit_01", -3.0)
			_spawn_float_text(_float_spawn_pos(enemy, _rng.randf_range(-10.0, 10.0)), "暴击 %d" % final_damage, Color("#F2C14E"), 18, 0.92, true)
		else:
			var hit_variants := ["sfx_battle_hit_light_01", "sfx_battle_hit_light_02", "sfx_battle_hit_light_03"]
			_sfx(str(hit_variants[_rng.randi() % hit_variants.size()]), -6.0)
			_spawn_float_text(_float_spawn_pos(enemy, _rng.randf_range(-10.0, 10.0)), "%d" % final_damage, Color("#F4EFE2"), 14, 0.78, false)
		if was_alive and enemy.dead:
			pass
	# 命中至少一个敌人后才消耗预留灼烧；挥空则层数留在 WineEffects，下一击继续可用
	if hit_any:
		WineEffects.consume_burn_on_attack()
	else:
		_sfx("sfx_battle_swing_whiff_01", -8.0)
	# 挥砍剑气（在命中结算之外也给一道出发弧光）
	_spawn_slash_fx(origin, dir, reach, hit_any)


# ————————————————————————————— M4-5 技能 / 大招施放 —————————————————————————————

func _skill_system() -> Variant:
	return GameState.get("skill_system")


# ————————————————————————————— E1/E2 客座系统钩子 —————————————————————————————

func _face_system() -> Variant:
	return GameState.get("face_system")


func _fire_system() -> Variant:
	return GameState.get("fire_system")


func _nearest_alive_enemy() -> Variant:
	var best: Variant = null
	var best_dist := 1e18
	for e in _enemies:
		if not is_instance_valid(e):
			continue
		if e.has_method("is_alive") and not bool(e.is_alive()):
			continue
		var d: float = _player.global_position.distance_to(e.global_position) if _player != null else 0.0
		if d < best_dist:
			best_dist = d
			best = e
	return best


## 客座前摇/烬谱推进；试炼 Boss 机制推进与待召唤物落地。
func _tick_guest_systems(delta: float) -> void:
	var fs: Variant = _face_system()
	if fs != null:
		fs.call("tick", delta)
	var fr: Variant = _fire_system()
	if fr != null:
		fr.call("tick", delta)
	if _trial == null:
		return
	var hp_pct := 100.0
	if not _enemies.is_empty() and is_instance_valid(_enemies[0]):
		hp_pct = float(_enemies[0].hp) / float(_enemies[0].max_hp) * 100.0
	_trial.call("tick", delta, hp_pct)
	var summons: Array = _trial.call("drain_summons")
	for sid in summons:
		var id := str(sid)
		if id == "__hungry_fire__":
			# 饿火 AOE 占位：全场火风逼近，实伤结算接 M5 动作/特效层
			push_warning("[BattleManager] 食火者饿火（占位）")
			continue
		_spawn_enemy_summon(id)


## 召唤物落地（试炼 Boss 吐纸人等）；首版按普通怪模板生成。
func _spawn_enemy_summon(enemy_id: String) -> void:
	if enemy_id == "":
		return
	var row: Dictionary = {}
	if DataTables.has_table("monsters"):
		row = DataTables.get_row("monsters", enemy_id, "id")
	if row.is_empty():
		# 召唤物（如纸扎戏子）不占 monsters 八区配额，走默认占位模板
		push_warning("[BattleManager] 召唤物缺表，走占位模板：%s" % enemy_id)
		row = {"id": enemy_id, "name": enemy_id, "region": 1, "hp": 200, "atk": 30, "def": 10, "exp": 40}
	var data := {
		"id": enemy_id,
		"name": str(row.get("name", enemy_id)),
		"kind": "normal",
		"level": DataTables.to_int(row.get("region", 1), 1),
		"max_hp": DataTables.to_int(row.get("hp", 60), 60),
		"attack": DataTables.to_int(row.get("atk", 12), 12),
		"defense": DataTables.to_int(row.get("def", 0), 0),
		"speed": 90.0,
		"attack_range": 62.0,
		"attack_cooldown": 1.8,
		"exp": DataTables.to_int(row.get("exp", 0), 0),
		"money": 0,
		"weak_wine": str(row.get("wine_tag", "")),
		"description": str(row.get("desc", "")),
		"faction": "none",
		"tags": _enemy_tags(enemy_id),
		"burnable": int(row.get("burnable", 0)),
		"performable": int(row.get("performable", 1)),
		"height_mode": str(row.get("height_mode", "ground")),
		"body_height": row.get("body_height", ""),
		"behavior": str(row.get("behavior", "basic")),
		"is_summon": true,
	}
	var enemy := EnemyScript.new()
	enemy.configure(data)
	enemy.set_platforms(_platforms)
	enemy.is_summon = true
	var spawn_bounds: Rect2 = _enemy_bounds()
	var boss = _b7h_boss_enemy()
	var center: Vector2 = boss.global_position if boss != null and is_instance_valid(boss) else spawn_bounds.get_center()
	var side: float = 1.0 if (_enemies.size() % 2 == 0) else -1.0
	var spawn_pos := Vector2(
		clampf(center.x + side * 96.0, spawn_bounds.position.x + 40.0, spawn_bounds.end.x - 40.0),
		clampf(center.y + (34.0 if side > 0.0 else -34.0), spawn_bounds.position.y + 40.0, spawn_bounds.end.y - 40.0)
	)
	enemy.position = spawn_pos
	enemy.target = _player
	enemy.bounds = spawn_bounds
	enemy.plate_row = _enemies.size() % 3
	_enemy_layer.add_child(enemy)
	# CH1-04：补齐信号连接与目标/边界，召唤物阵亡才能入账并从 _enemies 移除
	_ensure_enemy_signals(enemy)
	_enemies.append(enemy)


## C 换脸 / V 开炉 / Alt+Q/E/R 临时位路由；不占常规技能键与快捷栏 1–4。
func _handle_guest_inputs() -> void:
	if not _active or _finishing:
		return
	if _player == null or not is_instance_valid(_player):
		return
	var fs: Variant = _face_system()
	var fr: Variant = _fire_system()
	if Input.is_action_just_pressed("face_change") and fs != null:
		var target: Variant = _nearest_alive_enemy()
		var target_id := str(target.enemy_id) if target != null else ""
		var res: Dictionary = fs.call("begin_face_change", target_id)
		if not bool(res.get("ok", false)):
			push_warning("[BattleManager] 换脸拒绝：%s" % str(res.get("reason", "")))
	if Input.is_action_just_pressed("fire_furnace") and fr != null:
		var res: Dictionary = fr.call("begin_furnace")
		if not bool(res.get("ok", false)):
			push_warning("[BattleManager] 开炉拒绝：%s" % str(res.get("reason", "")))
	for i in range(3):
		if Input.is_action_just_pressed("guest_slot_%d" % (i + 1)):
			_cast_guest_slot(i)


func _cast_guest_slot(slot: int) -> void:
	var fs: Variant = _face_system()
	if fs != null and bool(fs.call("is_unlocked")):
		var loadout: Array = fs.call("temp_loadout")
		if slot < loadout.size() and str(loadout[slot]) != "":
			push_warning("[BattleManager] 戏谱临时位 %d 已上阵（实招接 M5 动作层）" % (slot + 1))
			return
	var fr: Variant = _fire_system()
	if fr != null and bool(fr.call("is_unlocked")):
		push_warning("[BattleManager] 烬谱临时位 %d 已上阵（实招接 M5 动作层）" % (slot + 1))


## 受击/打断客座前摇：返还次数与火粮。
func _interrupt_guest_windups(reason: String) -> void:
	var fs: Variant = _face_system()
	if fs != null:
		fs.call("interrupt_windup", reason)
	var fr: Variant = _fire_system()
	if fr != null:
		fr.call("interrupt_windup", reason)


## 试炼关底控制器挂接。
func _setup_trial_controller() -> void:
	_trial = null
	for e in _enemies:
		if str(e.trial_id) == "shi_mian_zhe" or str(e.trial_id) == "shi_huo_zhe":
			var ctrl := TrialBoss.new()
			ctrl.configure(str(e.trial_id), DataTables)
			e.trial = ctrl
			_trial = ctrl
			return


## b7 三阶段抢点合格判定：基础流派大招三（unlock_chapter=7）或客座职业第 5 章大招（guest unlock_chapter=5）。
func _is_b7_grab_ultimate(row: Dictionary, is_ult: bool) -> bool:
	if not is_ult:
		return false
	var cls := str(row.get("class", ""))
	var unlock := DataTables.to_int(row.get("unlock_chapter", 1), 1)
	var ctype := "base"
	if DataTables.has_table("classes"):
		var crow := DataTables.get_row("classes", cls, "id")
		if not crow.is_empty():
			ctype = str(crow.get("type", "base"))
	if ctype == "guest":
		return unlock == 5
	return unlock == 7


## CH1-05：千面假人受击轮换五张脸的文字反馈（一圈轮完提示一次）。
func _b1_face_feedback(enemy) -> void:
	if _b1 == null or enemy == null or not is_instance_valid(enemy):
		return
	if not bool(enemy.is_boss) or str(enemy.enemy_id) != "b1" or bool(enemy.dead):
		return
	if int(enemy.get("face_index")) == 0:
		_spawn_float_text(_float_spawn_pos(enemy, _rng.randf_range(-10.0, 10.0)), "又换了一张脸", Color("#C9A0E8"), 12, 0.7, false)


## 玩家命中敌人的伤害结算统一入口（普攻 / 技能 / 灼烧 DoT）。
## b7 三阶段封坛闭环：核心未破前 Boss 血条（封禁条）不归零、不提前胜利；
## 眼核暴露后命中转打眼核一层，本体不掉血；核心破碎即封坛收束。
func _deal_player_damage(enemy, amount: int, origin: Vector2, flash: bool = true, attack_kind: String = "normal") -> bool:
	if _xin != null and _is_xin_boss(enemy):
		return _deal_xin_player_damage(enemy, amount, origin, flash, attack_kind)
	if _b7h != null and _is_b7h_boss(enemy):
		return _deal_b7h_player_damage(enemy, amount, origin, flash, attack_kind)
	if _b1 != null and enemy != null and is_instance_valid(enemy) and bool(enemy.is_boss) and str(enemy.enemy_id) == "b1":
		return _deal_b1_player_damage(enemy, amount, origin, flash)
	if _special == null or not bool(enemy.is_boss):
		enemy.take_damage(amount, origin, flash)
		_b1_face_feedback(enemy)
		return true
	if int(_special.phase) != 3 or bool(_special.sealed):
		enemy.take_damage(amount, origin, flash)
		return true
	if bool(_special.core_exposed()):
		# 眼核已暴露：本次命中打眼核一层，本体不掉血
		if bool(_special.damage_eye_core()):
			_finish(true)
		return true
	# 核心未暴露：本体伤害压到血条 1 点，封禁条不归零
	var hp: int = int(enemy.hp)
	if hp > 1:
		enemy.take_damage(mini(amount, hp - 1), origin, flash)
	return true


func _is_xin_boss(enemy) -> bool:
	if _xin == null or enemy == null or not is_instance_valid(enemy) or not bool(enemy.is_boss):
		return false
	return _boss_id == "xin" or str(enemy.enemy_id) == "xin"


## 鑫：格挡（认真起不查朝向）→ 击中回血（3% / 暴走 5%）→ 第四阶段锁 1 点血。
## 完美格挡扣 1% 血与 5 秒僵直由控制器回执；完美格挡判定窗口接入前，真实格挡先记普通格挡。
func _deal_xin_player_damage(enemy, amount: int, origin: Vector2, flash: bool, attack_kind: String) -> bool:
	if _xin.xin_block_available():
		_xin.notify_xin_blocked()
		_spawn_float_text(_float_spawn_pos(enemy), "格挡", Color("#7FC8D8"), 14, 0.8, false)
		return true
	var scaled: int = maxi(1, int(round(float(maxi(1, amount)))))
	var heal: int = _xin.notify_boss_hit(scaled)
	if _xin.phase == 4:
		var hp4: int = int(enemy.hp)
		if hp4 > 1:
			enemy.take_damage(mini(scaled, hp4 - 1), origin, flash)
	else:
		enemy.take_damage(scaled, origin, flash)
	if heal > 0:
		enemy.hp = mini(int(enemy.max_hp), int(enemy.hp) + heal)
		_spawn_float_text(_float_spawn_pos(enemy), "回血 +%d" % heal, Color("#7FC8A9"), 12, 0.7, false)
	return true


## b7h 淮：魂浴 miss → 琉璃盏耐久（仅出招露出）→ 45% 减伤/破灯 +25% → 前两阶段血量停在 33% 门口 / 阶段三封坛。
## attack_kind: "normal" / "active" / "skill" / "ult" / "ultimate" / "dot"；dot 不扣琉璃盏耐久。
func _deal_b7h_player_damage(enemy, amount: int, origin: Vector2, flash: bool, attack_kind: String) -> bool:
	if _b7h.roll_player_miss(_rng.randf()):
		_spawn_float_text(_float_spawn_pos(enemy, _rng.randf_range(-10.0, 10.0)), "MISS", Color("#9FB8C8"), 13, 0.7, false)
		return false
	var lantern_event: Dictionary = {"hit": false, "broken": false, "hp": _b7h.lantern_hp}
	if attack_kind in ["normal", "skill", "active", "ult", "ultimate"]:
		lantern_event = _b7h.player_hit_lantern(attack_kind, _b7h.lantern_exposed)
	var scaled: int = maxi(1, int(round(float(maxi(1, amount)) * _b7h.boss_damage_taken_mult())))
	var policy: Dictionary = _b7h.policy_damage(int(enemy.hp), int(enemy.max_hp), scaled)
	var dmg: int = int(policy.get("damage", 0))
	if bool(lantern_event.get("broken", false)):
		_spawn_float_text(_float_spawn_pos(enemy), "琉璃盏破碎", Color("#F2C14E"), 16, 1.1, true)
	elif bool(lantern_event.get("hit", false)):
		_spawn_float_text(_float_spawn_pos(enemy), "琉璃盏 %d/%d" % [int(lantern_event.get("hp", 0)), _b7h.lantern_max], Color("#D8C58A"), 12, 0.7, false)
	if dmg <= 0:
		return false
	if bool(policy.get("sealed", false)):
		# 先置封坛标记再结算击杀，避免 _on_enemy_died → _finish 抢先清掉控制器引用
		_b7h.sealed = true
	var sealed_now: bool = bool(policy.get("sealed", false))
	enemy.take_damage(dmg, origin, flash)
	if sealed_now:
		_spawn_float_text(_float_spawn_pos(enemy), "封坛", Color("#F2C14E"), 18, 1.2, true)
	return true


## b1 千面假人：封禁条归零=封坛成功（非普通击杀）。前两阶段血条钳在阶段三门口；三阶段打空即 sealed。
func _deal_b1_player_damage(enemy, amount: int, origin: Vector2, flash: bool = true) -> bool:
	var policy: Dictionary = _b1.policy_damage(int(enemy.hp), int(enemy.max_hp), amount)
	var dmg: int = int(policy.get("damage", 0))
	if dmg <= 0:
		return false
	var sealed_now: bool = bool(policy.get("sealed", false))
	enemy.take_damage(dmg, origin, flash)
	if sealed_now:
		_b1.sealed = true
		_spawn_float_text(_float_spawn_pos(enemy), "封坛", Color("#F2C14E"), 18, 1.2, true)
	return true


# ————————————————————————————— b7 梦外大将专属机制钩子 —————————————————————————————

func _ghost_manager() -> Node:
	return get_tree().root.get_node_or_null("GhostManager") if is_inside_tree() else null


func _setup_special() -> void:
	_special = null
	_special_blades.clear()
	if _boss_id != "b7":
		return
	var ctl: BossSpecialMechanics = BossSpecialMechanics.new()
	ctl.configure(_boss_id, DataTables)
	# 压祟句本场已用：进战即施加机制锁（b7 禁撕隙拉落脚点）
	var gm := _ghost_manager()
	if gm != null and bool(gm.call("is_press_line_used", ctl.chapter)):
		ctl.apply_press_lock()
	_special = ctl


func _tick_special(delta: float) -> void:
	if _special == null:
		return
	var hp_pct := 100.0
	if not _enemies.is_empty() and is_instance_valid(_enemies[0]):
		hp_pct = float(_enemies[0].hp) / float(_enemies[0].max_hp) * 100.0
	_special.tick(delta, hp_pct)
	for blade in _special.drain_blades():
		blade["age"] = 0.0
		_special_blades.append(blade)
	for sid in _special.drain_scouts():
		_spawn_special_summon(str(sid))
	# 刀路寿命：贯穿场地后淡出
	for i in range(_special_blades.size() - 1, -1, -1):
		var b: Dictionary = _special_blades[i]
		b["age"] = float(b.get("age", 0.0)) + delta
		if float(b["age"]) > 1.4:
			_special_blades.remove_at(i)


## 召唤斥候落地；缺 monsters 表行时走占位模板（不占八区配额）。
func _spawn_special_summon(enemy_id: String) -> void:
	if enemy_id == "":
		return
	var row: Dictionary = {}
	if DataTables.has_table("monsters"):
		row = DataTables.get_row("monsters", enemy_id, "id")
	if row.is_empty():
		push_warning("[BattleManager] 机制召唤物缺表，走占位模板：%s" % enemy_id)
		row = {"id": enemy_id, "name": enemy_id, "region": 7, "hp": 2000, "atk": 30000, "def": 1000, "exp": 4000}
	var data := {
		"id": str(row.get("id", enemy_id)),
		"name": str(row.get("name", enemy_id)),
		"kind": "elite",
		"level": DataTables.to_int(row.get("region", 7), 7),
		"max_hp": DataTables.to_int(row.get("hp", 2000), 2000),
		"attack": DataTables.to_int(row.get("atk", 30000), 30000),
		"defense": DataTables.to_int(row.get("def", 1000), 1000),
		"speed": 90.0,
		"attack_range": 62.0,
		"attack_cooldown": 1.8,
		"exp": DataTables.to_int(row.get("exp", 4000), 4000),
		"money": 0,
		"weak_wine": str(row.get("wine_tag", "")),
		"description": str(row.get("desc", "")),
		"faction": "none",
		"tags": [],
	}
	var enemy = EnemyScript.new()
	enemy.name = "Enemy_summon"
	enemy.configure(data)
	var bounds := _enemy_bounds()
	var pos := Vector2(700.0, 450.0)
	pos.x = clampf(pos.x, bounds.position.x + 60.0, bounds.end.x - 60.0)
	enemy.position = pos
	enemy.target = _player
	enemy.bounds = bounds
	_enemy_layer.add_child(enemy)
	_ensure_enemy_signals(enemy)
	_enemies.append(enemy)




func _setup_b8() -> void:
	_b8 = null
	if _boss_id != "b8":
		return
	var ctl: BossB8Mechanics = BossB8Mechanics.new()
	ctl.configure(_boss_id, DataTables)
	# 压祟句本场已用：进战即施加 5 秒「不能涂改规则簿与改写答案」锁（R8-01 守瞳人压祟句）
	var gm := _ghost_manager()
	if gm != null and bool(gm.call("is_press_line_used", ctl.chapter)):
		ctl.apply_press_lock()
	_b8 = ctl


func _tick_b8(delta: float) -> void:
	if _b8 == null:
		return
	var hp_pct := 100.0
	if not _enemies.is_empty() and is_instance_valid(_enemies[0]):
		hp_pct = float(_enemies[0].hp) / float(_enemies[0].max_hp) * 100.0
	# 酒气感知/阴阳眼能力位待 M6 接入，现占位 false
	_b8.tick(delta, hp_pct, {"perception": false})
	# R8-03「醒了吗」：默认不答（静默合规）；玩家主动作答/错误输入才 answered=true（占位）
	if _b8.wake_question_active:
		_b8.answer_wake(false)
	for sid in _b8.drain_summons():
		_spawn_b8_summon(str(sid))


# ————————————————————————————— b7h 淮专属机制钩子 —————————————————————————————

func _setup_b7h() -> void:
	_b7h = null
	if _boss_id != "b7h":
		return
	var ctl: BossB7hMechanics = BossB7hMechanics.new()
	ctl.configure(_boss_id, DataTables)
	# 压祟句本场已用：进战即施加 5 秒「不能虚化/不能召分身」锁（G7 压祟句对淮）
	var gm := _ghost_manager()
	if gm != null and bool(gm.call("is_press_line_used", ctl.chapter)):
		ctl.apply_press_lock()
	_b7h = ctl


# ————————————————————————————— b1 千面假人专属机制钩子 —————————————————————————————

func _setup_b1() -> void:
	_b1 = null
	_b1_base_attack = 0
	_b1_base_cooldown = 0.0
	if _boss_id != "b1":
		return
	var ctl: RefCounted = B1Mechanics.new()
	ctl.configure(_boss_id, DataTables)
	_b1 = ctl
	var boss = _b7h_boss_enemy()
	if boss != null:
		_b1_base_attack = int(boss.attack)
		_b1_base_cooldown = float(boss.attack_cooldown)
		# CH1-05：阶段招式池接进 AI（一阶段无池=普通近战；二阶段挥击+扫臂；三阶段加砸地）
		_apply_b1_moves(boss)
		if not boss.special_move_requested.is_connected(_on_enemy_special_move):
			boss.special_move_requested.connect(_on_enemy_special_move)
		# 压祟句本场已用：进战即施加禁换脸锁（b1 五脸轮换被锁 5 秒）
		var gm := _ghost_manager()
		if gm != null and bool(gm.call("is_press_line_used", 1)):
			_b1.apply_press_lock()


## 测试/外部读取 b1 控制器状态。
func b1_controller() -> RefCounted:
	return _b1


func _tick_b1(delta: float) -> void:
	if _b1 == null:
		return
	var boss = _b7h_boss_enemy()
	var hp_pct := 100.0
	if boss != null and is_instance_valid(boss):
		hp_pct = float(boss.hp) / float(boss.max_hp) * 100.0
	_b1.call("tick", delta, hp_pct)
	# 五脸既有 AI 原语接线：把当前脸动作同步到 Boss 行为/招式池
	if boss != null and is_instance_valid(boss) and boss.has_method("apply_face_action"):
		boss.call("apply_face_action", str(_b1.call("current_ai_action")))
	# CH1-05：扫臂二段延迟命中
	for i in range(_b1_spin_followups.size() - 1, -1, -1):
		var f: Dictionary = _b1_spin_followups[i]
		f["time"] = float(f["time"]) - delta
		if float(f["time"]) > 0.0:
			_b1_spin_followups[i] = f
			continue
		_b1_spin_followups.remove_at(i)
		_resolve_b1_spin_followup(f)
	# CH1-05：砸地预警圈倒计时，到点结算
	for i in range(_b1_slam_telegraphs.size() - 1, -1, -1):
		var tg: Dictionary = _b1_slam_telegraphs[i]
		tg["t"] = float(tg["t"]) - delta
		if float(tg["t"]) > 0.0:
			_b1_slam_telegraphs[i] = tg
			continue
		_b1_slam_telegraphs.remove_at(i)
		_resolve_b1_slam(tg)
	for sid in _b1.call("drain_summons"):
		_spawn_enemy_summon(str(sid))
	for slam in _b1.call("drain_slams"):
		_on_b1_slam(slam)
	var heal: int = int(_b1.call("drain_heal"))
	if heal > 0 and boss != null and is_instance_valid(boss) and not bool(boss.dead):
		boss.heal(heal)
		_spawn_float_text(_float_spawn_pos(boss), "献脸回血 %d" % heal, Color("#E8C36A"), 14, 0.9, true)
	_apply_b1_enrage(boss)


## 三阶段狂暴：以进场时的本体攻击/冷却为基准按倍率重算；落回低阶段自动复位，避免重复叠乘。
func _apply_b1_enrage(boss) -> void:
	if _b1 == null or boss == null or _b1_base_attack <= 0:
		return
	var mult: float = float(_b1.attack_mult())
	boss.attack = int(round(float(_b1_base_attack) * mult))
	boss.attack_cooldown = _b1_base_cooldown * float(_b1.attack_cooldown_mult())
	_apply_b1_moves(boss)


## CH1-05：把控制器 phase_moves() 同步成 Boss 的实际选招池。
func _apply_b1_moves(boss) -> void:
	if _b1 == null or boss == null or not is_instance_valid(boss):
		return
	var want: Array = []
	if _b1.has_method("phase_moves"):
		for mv in _b1.call("phase_moves"):
			want.append(str(mv))
	if boss.move_pool == want:
		return
	boss.move_pool = want
	boss.set("_move_cursor", 0)


## CH1-05：三阶段砸地（第二个月亮）——先起预警圈，0.6 秒后结算。
func _on_b1_slam(slam: Dictionary) -> void:
	var boss = _b7h_boss_enemy()
	if boss == null or _player == null or not is_instance_valid(_player):
		return
	var radius: float = float(slam.get("radius", 320.0))
	var dmg: int = int(slam.get("damage", 180))
	var pos: Vector2 = boss.global_position
	var warn: float = maxf(0.1, float(slam.get("warn", 2.0)))
	_b1_slam_telegraphs.append({"pos": pos, "radius": radius, "damage": dmg, "t": warn, "total": warn})
	if is_instance_valid(boss):
		boss.set("cast_lock", maxf(float(boss.get("cast_lock")), warn))
	_scare_telegraph(pos, radius)
	queue_redraw()


func _resolve_b1_slam(tg: Dictionary) -> void:
	var pos: Vector2 = tg.get("pos", Vector2.ZERO)
	var radius: float = float(tg.get("radius", 320.0))
	var dmg: int = int(tg.get("damage", 180))
	_shake(0.22, 5.0)
	_spawn_impact_fx(pos, radius, true)
	if _player == null or not is_instance_valid(_player):
		return
	if bool(_player.has_method("is_dead")) and bool(_player.is_dead()):
		return
	if pos.distance_to(_player.global_position) > radius:
		return
	# 高度规则：slam 相对支撑面的贴地带（默认 0..36px）；玩家在安全高度（平台/二段跳高处）规避
	var pz: float = _node_float(_player, "z_height", 0.0)
	var psup: float = _node_float(_player, "support_height", 0.0)
	var pbody: float = _node_float(_player, "body_height", HeightRules.PLAYER_BODY_HEIGHT)
	if not HeightRules.height_band_ok(psup, HeightRules.TAG_SLAM, pz, pbody):
		return
	var src: Dictionary = {"kind": "slam", "move_id": "b1_slam", "height_tag": HeightRules.TAG_SLAM}
	_player.take_damage(dmg, pos, src)


## CH1-05：扫臂二段延迟命中（同一 move_id 0.5 秒内只计 1 格格挡）。
func _resolve_b1_spin_followup(f: Dictionary) -> void:
	var fe = f.get("enemy")
	if fe == null or not is_instance_valid(fe) or bool(fe.dead) or not bool(fe.active):
		return
	if _player == null or not is_instance_valid(_player) or (_player.has_method("is_dead") and bool(_player.is_dead())):
		return
	var center: Vector2 = f.get("center", Vector2.ZERO)
	var ppos: Vector2 = _player.global_position
	if center.distance_to(ppos) > float(f.get("radius", 200.0)):
		return
	var hit2: Dictionary = apply_enemy_hit_to_player(fe, str(f.get("move_id", "b1_spin_swipe")), {"kind": "normal", "height_tag": HeightRules.TAG_LEGACY_ALL})
	if bool(hit2.get("ok", false)):
		_spawn_impact_fx(ppos + Vector2(0.0, -8.0 - _player_height()), fe.body_radius, true)
		_shake(0.10, 2.8)


## CH1-05：AI 主动选到 slam 时触发同一套预警圈结算。
func _on_enemy_special_move(enemy, move_id: String) -> void:
	if not _active or _finishing:
		return
	if move_id != "slam" or _b1 == null or enemy == null or not is_instance_valid(enemy):
		return
	_on_b1_slam({"radius": float(_b1.get("slam_radius")), "damage": int(_b1.get("slam_damage")), "warn": float(_b1.slam_warn)})


## 砸地预警的听觉/文字提示（时间差留给 _resolve_b1_slam 结算）。
func _scare_telegraph(pos: Vector2, _radius: float) -> void:
	_spawn_float_text(pos + Vector2(0.0, -168.0), "砸地！", Color("#E05555"), 18, 0.6, true)
	_sfx("sfx_battle_boss_phase_01", -6.0)


## 测试/外部读取 b7h 控制器状态。
func b7h_controller() -> RefCounted:
	return _b7h


func _is_b7h_boss(enemy) -> bool:
	if _b7h == null or enemy == null or not is_instance_valid(enemy) or not bool(enemy.is_boss):
		return false
	return _boss_id == "b7h" or str(enemy.enemy_id) == "b7h"


func _b7h_boss_enemy():
	for e in _enemies:
		if e != null and is_instance_valid(e) and bool(e.is_boss):
			return e
	return null


## 每帧：阶段（66% / 600 秒先到先算）→ 琉璃盏露出 → 魂火 0.5%/秒独立 DoT → 阶段同步。
func _tick_b7h(delta: float) -> void:
	if _b7h == null:
		return
	var boss = _b7h_boss_enemy()
	var hp_pct := 100.0
	if boss != null and float(boss.max_hp) > 0.0:
		hp_pct = float(boss.hp) / float(boss.max_hp) * 100.0
	var pmax: float = 0.0
	if _player != null and is_instance_valid(_player):
		pmax = float(_node_get(_player, "max_hp", GameState.max_hp))
	if pmax <= 0.0:
		pmax = float(GameState.max_hp)
	# 琉璃盏平时藏腰间，只在出招（前摇/出手动作）露出时可被命中
	if boss != null:
		var windup: float = float(_node_get(boss, "_windup_timer", -1.0))
		var attack_anim: float = float(_node_get(boss, "_attack_anim", 0.0))
		_b7h.set_lantern_exposed(windup >= 0.0 or attack_anim > 0.0)
	var events: Dictionary = _b7h.tick(delta, hp_pct, pmax)
	if boss != null and int(boss.phase) != int(_b7h.phase):
		boss.set("phase", _b7h.phase)
		_on_enemy_phase_changed(boss, _b7h.phase)
	var dot: int = int(events.get("soul_fire_damage", 0))
	if dot > 0 and _player != null and is_instance_valid(_player):
		var dead: bool = bool(_player.call("is_dead")) if _player.has_method("is_dead") else false
		if not dead:
			var ppos: Vector2 = (_player as Node2D).global_position if _player is Node2D else Vector2.ZERO
			# 魂火：独立 DoT，无视无敌帧/格挡/硬直，持续到战斗结束
			_player.take_damage(dot, ppos, {"kind": "dot", "move_id": "b7h_soul_fire", "bypass_iframe": true, "no_hit_stun": true, "height_ok": true})
			_spawn_float_text(ppos + Vector2(0.0, -32.0 - _player_height()), "魂火 -%d" % dot, Color("#C86A6A"), 12, 0.6, false)


func _setup_xin() -> void:
	_xin = null
	if _boss_id != "xin":
		return
	var ctl: RefCounted = XinMechanics.new()
	ctl.configure(_boss_id, DataTables)
	_xin = ctl


## 测试/外部读取鑫控制器状态。
func xin_controller() -> RefCounted:
	return _xin


func _xin_boss_enemy():
	for e in _enemies:
		if e != null and is_instance_valid(e) and bool(e.is_boss):
			return e
	return null


## 每帧：四阶段推进 → 黄符叠层 / 积水硬化 / 引雷避雷 → 阶段同步。
func _tick_xin(delta: float) -> void:
	if _xin == null:
		return
	var boss = _xin_boss_enemy()
	var hp_pct := 100.0
	if boss != null and float(boss.max_hp) > 0.0:
		hp_pct = float(boss.hp) / float(boss.max_hp) * 100.0
	var events: Dictionary = _xin.tick(delta, hp_pct)
	if boss != null and int(boss.phase) != int(_xin.phase):
		boss.set("phase", _xin.phase)
		_on_enemy_phase_changed(boss, _xin.phase)
	# 引雷到积水：不在硬化符台上则受雷击（即死级伤害；麻痹/避雷数值以实机调优为准）
	if bool(events.get("lightning_strike", false)) and _player != null and is_instance_valid(_player):
		var ppos := (_player as Node2D).global_position
		if not _xin.is_on_platform(ppos):
			_player.take_damage(99999, ppos, {"kind": "rule_punish", "move_id": "xin_lightning", "bypass_iframe": true, "no_hit_stun": true, "height_ok": true})
			_spawn_float_text(ppos + Vector2(0.0, -32.0 - _player_height()), "雷殛", Color("#E8E2B8"), 14, 0.8, true)
	# 进入第四阶段：主角自动满血
	if bool(events.get("entering_phase4", false)):
		_heal_player_full()


func _heal_player_full() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var pmax: int = int(_node_get(_player, "max_hp", GameState.max_hp))
	if _player.has_method("heal"):
		_player.call("heal", pmax)
	else:
		_player.set("hp", pmax)
	GameState.hp = pmax
	GameState.hp_changed.emit(GameState.hp, GameState.max_hp)


## 客座职业（第二大招）名单；其余为本派流派大招四。
const _B8_GUEST_CLASSES: Array[String] = ["sijinke", "baixike", "chaixiren", "xiluren"]


## 取 b8 主祟本体（kind=boss）；召唤物为 elite，不计入。
func _b8_boss_enemy():
	for e in _enemies:
		if e != null and is_instance_valid(e) and bool(e.is_boss):
			return e
	return null


## 测试/外部读取 b8 控制器状态。
func b8_controller() -> RefCounted:
	return _b8


## 凝视期间背击是否有效（无控制器或控制器放行时为 true）。
func _b8_backstab_valid() -> bool:
	return _b8 == null or _b8.back_attack_valid()


## 攻击/技能命中 b8 主祟后的机制分发。
## source: "normal" / "active" / "ult"；ult_kind 仅大招传入（sect_ult_4 / guest_ult_2）。
func _b8_on_boss_hit(enemy, source: String, ult_kind: String = "") -> void:
	if _b8 == null or enemy == null:
		return
	var pos: Vector2 = enemy.global_position
	match _b8.phase:
		1:
			var bi := _b8.next_ball_index()
			if bi < 0:
				return
			var br: Dictionary = _b8.hit_ball(bi)
			if str(br.get("result", "")) == "true":
				_spawn_float_text(pos, "剥落%s" % _b8.label_eyelayer(), Color("#D8C58A"), 14, 0.9, true)
			else:
				_spawn_float_text(pos, "收名 · %s" % _b8.label_ball(), Color("#C86A6A"), 13)
		2:
			var pi := _b8.next_pillar_index()
			if pi < 0:
				return
			var pr: Dictionary = _b8.hit_pillar(pi)
			if str(pr.get("result", "")) == "correct":
				_spawn_float_text(pos, "封印松动", Color("#D8C58A"), 14, 0.9, true)
			else:
				_spawn_float_text(pos, "收名 · 缩圈", Color("#C86A6A"), 13)
		3:
			if source == "ult":
				if _b8.break_eyelayer(ult_kind):
					_spawn_float_text(pos, "击破%s（剩余 %d）" % [_b8.label_eyelayer(), _b8.eyelayers_left], Color("#E8C36A"), 14, 0.9, true)
			# 四层破完眼核显形后，命中走封坛收束；未显形前非合格方式不绕过眼睑
			if _b8.core_exposed and _b8.strike_core():
				_spawn_float_text(pos, _b8.label_eye_core() + "显形 · 封坛", Color("#F2C14E"), 16, 1.1, true)


## 判断本次命中是否落在主祟背后（凝视锁定期绕背偷袭判无效）。
func _b8_is_rear_hit(enemy, origin: Vector2) -> bool:
	if enemy == null:
		return false
	var e_facing: float = float(enemy.get("_facing", -1.0))
	if e_facing == 0.0:
		e_facing = -1.0
	var side: float = signf(origin.x - enemy.global_position.x)
	return side != 0.0 and side != e_facing


## 召唤物落地；缺怪物表行时走占位模板（不占八区配额）。
func _spawn_b8_summon(enemy_id: String) -> void:
	if enemy_id == "":
		return
	var row: Dictionary = {}
	if DataTables.has_table("monsters"):
		row = DataTables.get_row("monsters", enemy_id, "id")
	if row.is_empty():
		push_warning("[BattleManager] b8 召唤物缺表，走占位模板：%s" % enemy_id)
		row = {"id": enemy_id, "name": enemy_id, "region": 8, "hp": 2000, "atk": 30000, "def": 1000, "exp": 4000}
	var data := {
		"id": str(row.get("id", enemy_id)),
		"name": str(row.get("name", enemy_id)),
		"kind": "elite",
		"level": DataTables.to_int(row.get("region", 8), 8),
		"max_hp": DataTables.to_int(row.get("hp", 2000), 2000),
		"attack": DataTables.to_int(row.get("atk", 30000), 30000),
		"defense": DataTables.to_int(row.get("def", 1000), 1000),
		"speed": 90.0,
		"attack_range": 62.0,
		"attack_cooldown": 1.8,
		"exp": DataTables.to_int(row.get("exp", 4000), 4000),
		"money": 0,
		"weak_wine": str(row.get("wine_tag", "")),
		"description": str(row.get("desc", "")),
		"faction": "none",
		"tags": [],
	}
	var enemy = EnemyScript.new()
	enemy.name = "Enemy_summon"
	enemy.configure(data)
	var bounds := _enemy_bounds()
	var pos := Vector2(700.0, 450.0)
	pos.x = clampf(pos.x, bounds.position.x + 60.0, bounds.end.x - 60.0)
	enemy.position = pos
	enemy.target = _player
	enemy.bounds = bounds
	_enemy_layer.add_child(enemy)
	_ensure_enemy_signals(enemy)
	_enemies.append(enemy)






## 轮询 Q/E/R 主动位与 X 大招；输入动作在 InputSetup 已注册（§7.1）
func _handle_skill_inputs() -> void:
	if not _active or _finishing:
		return
	if _player == null or not is_instance_valid(_player):
		return
	if _player.has_method("is_dead") and bool(_player.is_dead()):
		return
	# v1.13/v1.14 格挡姿态 / 控制锁（受击硬直 / 破防喘气 / 眩晕 / 失魂）期间不能放技能
	if _player.has_method("can_use_skill") and not bool(_player.call("can_use_skill")):
		return
	if Input.is_action_just_pressed("skill_1"):
		cast_active_slot(0)
	elif Input.is_action_just_pressed("skill_2"):
		cast_active_slot(1)
	elif Input.is_action_just_pressed("skill_3"):
		cast_active_slot(2)
	elif Input.is_action_just_pressed("ultimate"):
		cast_ultimate()


## 施放上阵位主动技能（slot 0/1/2）；返回 skill_system.cast 回执
func cast_active_slot(slot: int) -> Dictionary:
	var ss: Variant = _skill_system()
	if ss == null:
		return {"ok": false, "reason": "技能系统缺失"}
	var sid: String = str(ss.call("slot_id", slot))
	if sid == "":
		return {"ok": false, "reason": "上阵位为空", "code": "empty"}
	return _cast_skill(sid)


## 施放当前可放的大招（本派已解锁章节中等级最高的一招）
func cast_ultimate() -> Dictionary:
	var ss: Variant = _skill_system()
	if ss == null:
		return {"ok": false, "reason": "技能系统缺失"}
	var sid: String = str(ss.call("current_ultimate"))
	if sid == "":
		return {"ok": false, "reason": "大招未解锁", "code": "locked"}
	return _cast_skill(sid)


## 集中施放入口：先过闸门（已学/冷却/灵力/酒引/解锁），扣蓝挂冷却后结算伤害。
## 伤害乘区与普攻一致；M4-7 会统一到 CombatFormula，本函数为可替换集中点。
func _cast_skill(skill_id: String) -> Dictionary:
	var ss: Variant = _skill_system()
	if ss == null:
		return {"ok": false, "reason": "技能系统缺失"}
	var row: Dictionary = ss.call("row", skill_id)
	# air_cast=0：离地不能施放；直接返回，不扣蓝、不挂冷却（不调用 ss.cast）
	var air_cast_raw: Variant = row.get("air_cast", 1)
	var air_cast: int = 1
	if air_cast_raw != null and str(air_cast_raw).strip_edges() != "":
		air_cast = int(air_cast_raw)
	if air_cast == 0 and _player_in_air():
		_show_skill_reason("需落地施放")
		return {"ok": false, "reason": "需落地施放", "code": "air_only"}
	var res: Dictionary = ss.call("cast", skill_id)
	if not bool(res.get("ok", false)):
		_show_skill_reason(str(res.get("reason", "")))
		return res
	_apply_skill_armor(skill_id, row)
	var is_ult := str(row.get("kind", "")) == "ultimate"
	# b7 三阶段：合格大招（基础四派大招三 / 客座第 5 章大招）抢回落脚点
	if _special != null and int(_special.phase) == 3:
		_special.grab_point(_is_b7_grab_ultimate(row, is_ult))
	var mult: float = float(res.get("mult", 1.0))
	_sfx("sfx_battle_skill_wind" if is_ult else "sfx_battle_skill_generic", -4.0)
	var origin := Vector2.ZERO
	var dir := Vector2.RIGHT
	if _player is Node2D:
		origin = (_player as Node2D).global_position
		var facing: Variant = _player.get("_facing") if _player != null else null
		if facing is Vector2 and (facing as Vector2).length() > 0.001:
			dir = facing as Vector2
	var reach := 260.0 if is_ult else 170.0
	var arc_cos: float = cos(deg_to_rad(ATTACK_ARC_DEG + 20.0))
	var skill_tag: String = str(row.get("height_tag", "")).strip_edges()
	if skill_tag == "":
		skill_tag = HeightRules.TAG_LEGACY_ALL
	for enemy in _enemies.duplicate():
		if enemy == null or not is_instance_valid(enemy) or enemy.dead or not enemy.active:
			continue
		# b8 凝视锁定期：绕背偷袭判无效
		if _b8 != null and bool(enemy.is_boss) and not _b8_backstab_valid() and _b8_is_rear_hit(enemy, origin):
			continue
		if height_system_enabled:
			var s_origin: float = _player_height()
			if HeightRules.is_support_relative(skill_tag):
				s_origin = float(_node_get(_player, "support_height", 0.0))
			var enemy_z: float = float(_node_get(enemy, "z_height", 0.0))
			var enemy_body: float = float(_node_get(enemy, "body_height", 64.0))
			if not HeightRules.height_band_ok(s_origin, skill_tag, enemy_z, enemy_body):
				continue
		if not is_ult:
			var to_e: Vector2 = enemy.global_position - origin
			var dist: float = to_e.length()
			if dist > reach + float(enemy.body_radius):
				continue
			var in_arc: bool = dist <= float(enemy.body_radius) + 30.0
			if not in_arc:
				in_arc = dir.dot(to_e / dist) >= arc_cos
			if not in_arc:
				continue
		var value: int = _skill_damage(enemy, mult)
		var was_alive: bool = not enemy.dead
		var applied: bool = _deal_player_damage(enemy, value, origin, true, "ult" if is_ult else "active")
		if not applied:
			continue
		if _b8 != null and bool(enemy.is_boss):
			var ult_kind := "guest_ult_2" if _B8_GUEST_CLASSES.has(str(row.get("class", ""))) else "sect_ult_4"
			_b8_on_boss_hit(enemy, "ult" if is_ult else "active", ult_kind)
		_spawn_hit_fx(enemy.global_position + Vector2(0.0, -float(_node_get(enemy, "z_height", 0.0))), dir, enemy.body_radius, false, enemy.is_boss, float(enemy.defense))
		if is_ult:
			_shake(0.22, 5.0)
			_spawn_float_text(_float_spawn_pos(enemy, _rng.randf_range(-10.0, 10.0)), "大招 %d" % value, Color("#E8C36A"), 18, 1.0, true)
		else:
			_spawn_float_text(_float_spawn_pos(enemy, _rng.randf_range(-8.0, 8.0)), "%d" % value, Color("#F4EFE2"), 14, 0.78, false)
		if was_alive and enemy.dead:
			pass
	return res


## v1.14：技能自带霸体/减伤下发到玩家（金刚不坏 / 金钟）。多来源减伤由玩家取最高值。
func _apply_skill_armor(skill_id: String, _row: Dictionary) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if not SKILL_ARMOR_BUFFS.has(skill_id):
		return
	var buff: Dictionary = SKILL_ARMOR_BUFFS[skill_id]
	if _player.has_method("apply_super_armor"):
		_player.call("apply_super_armor", float(buff.get("duration", 3.0)), float(buff.get("dr_taken", 0.70)))


## 技能伤害结算：走 M4-7 统一公式 CombatFormula（攻击 × 技能倍率 × 减伤 × 等级压制 × 暴击 × 克制 × extra）。
func _skill_damage(enemy, mult: float) -> int:
	var crit_chance: float
	if _player != null and _player.has_method("get_crit_chance"):
		crit_chance = clampf(float(_player.get_crit_chance()) / 100.0, 0.0, 1.0)
	else:
		crit_chance = clampf(GameState.current_crit_rate(), 0.0, 1.0)
	var wine_mult: float = WineEffects.get_damage_multiplier(enemy.tags)
	var talent_mult := 1.0
	if GameState.get("talent_system") != null:
		talent_mult = GameState.talent_system.dynamic_attack_mult(enemy)
	var res: Dictionary = CombatFormula.calc_player_hit(
		float(GameState.attack), GameState.level, float(enemy.defense), int(enemy.level),
		crit_chance, GameState.crit_dmg,
		{
			"skill_mult": mult,
			"weak_wine_id": enemy.weak_wine,
			"active_wine_id": WineEffects.active_wine_id(),
			"target_tags": enemy.tags,
			"attacker_tags": WineEffects.active_tags(),
			"extra_mult": wine_mult * talent_mult,
		})
	return int(res.damage)


func _show_skill_reason(reason: String) -> void:
	if reason == "" or _player == null or not is_instance_valid(_player) or not (_player is Node2D):
		return
	_spawn_float_text((_player as Node2D).global_position + Vector2(0.0, -40.0 - _player_height()), reason, Color("#E8834A"), 12, 0.8, false)


func _on_enemy_attack_landed(enemy) -> void:
	if not _active or _finishing:
		return
	if enemy == null or not is_instance_valid(enemy) or enemy.dead or not enemy.active:
		return
	if _player == null or not is_instance_valid(_player) or not (_player is Node2D):
		return
	var pn: Node2D = _player as Node2D
	var dist: float = pn.global_position.distance_to(enemy.global_position)
	var move_now: String = str(enemy.get("current_move_id"))
	var reach: float = float(enemy.attack_range) + 32.0
	# CH1-05/06：扫臂范围更大；稻草大王横扫范围更大
	if move_now == "spin_swipe":
		reach = 200.0
	elif str(enemy.get("behavior")) == "wide_sweep":
		reach = float(enemy.attack_range) + 60.0
	if dist > reach:
		return  # 前摇期间玩家翻滚离开则落空
	# 高度带过滤：2D 距离通过后、记仇/护盾之前判定；不命中直接返回，不消耗护盾、不扣血、不硬直
	var profile: Dictionary = _resolve_enemy_profile(enemy)
	var tag: String = str(profile.get("height_tag", HeightRules.TAG_LEGACY_ALL))
	if height_system_enabled:
		var e_origin: float = float(_node_get(enemy, "z_height", 0.0))
		if HeightRules.is_support_relative(profile):
			e_origin = float(_node_get(enemy, "support_height", 0.0))
		if not HeightRules.height_band_ok(e_origin, profile, _player_height(), _player_body_height()):
			return
	# v1.11：记仇一击（无视护盾/减伤/无敌帧/归魂符，不走普通受伤结算）；其次雅咪护盾抵消本次直接命中。
	var hit_res: Dictionary = YamiSystem.notify_enemy_hit(_boss_id != "")
	if bool(hit_res.get("revenge", false)):
		abort_battle()
		return
	if bool(hit_res.get("blocked", false)):
		_sfx("sfx_battle_block", -4.0)
		_spawn_float_text(pn.global_position + Vector2(0.0, -32.0 - _player_height()), "护盾", Color("#7FC8D8"), 15, 0.8, false)
		_spawn_impact_fx(pn.global_position + Vector2(0.0, -8.0 - _player_height()), enemy.body_radius, false)
		_shake(0.08, 2.0)
		return
	var first_move_id: String = _next_enemy_move_id(enemy)
	var hit: Dictionary = apply_enemy_hit_to_player(enemy, first_move_id, {"kind": "normal", "height_tag": tag})
	if not bool(hit.get("ok", false)):
		return
	# CH1-05：扫臂二段——0.32 秒后同半径再判定一次，复用同一 move_id
	if move_now == "spin_swipe":
		_b1_spin_followups.append({"enemy": enemy, "time": 0.32, "radius": 200.0, "center": enemy.global_position, "move_id": first_move_id})
	# CH1-05：千面假人「贴假脸」——命中后玩家左右方向反转约 5 秒（时长读控制器常量/CSV）
	if _boss_id == "b1" and move_now != "slam" and _player != null and _player.has_method("apply_face_swap"):
		var swap_dur: float = 5.0
		if _b1 != null:
			swap_dur = float(_b1.face_swap_duration)
		_player.call("apply_face_swap", swap_dur)
		if _b1 != null and _b1.has_method("apply_face_swapped"):
			_b1.call("apply_face_swapped")
		_spawn_float_text(pn.global_position + Vector2(0.0, -56.0 - _player_height()), "贴脸 · 方向错乱", Color("#C9A0E8"), 13, 1.0, false)
	# E1/E2：玩家受击打断客座前摇（打断返还次数/火粮）
	_interrupt_guest_windups("受击")
	var hurt_variants := ["sfx_battle_hurt_01", "sfx_battle_hurt_02", "sfx_battle_hurt_03"]
	_sfx(str(hurt_variants[_rng.randi() % hurt_variants.size()]), -3.0)
	# 敌方攻击命中玩家：落点冲击 + 轻震
	_spawn_impact_fx(pn.global_position + Vector2(0.0, -8.0 - _player_height()), enemy.body_radius, true)
	_shake(0.12, 3.4)


## 所有敌人/Boss 对玩家伤害的统一入口（M2）。旧机制不传 move_id 自动回退 legacy_all；
## source.height_ok 为 false 时直接不扣血。返回 {ok, damage, move_id, height_tag}。
func apply_enemy_hit_to_player(enemy, move_id: String, source: Dictionary = {}) -> Dictionary:
	if _player == null or not is_instance_valid(_player):
		return {"ok": false, "reason": "玩家缺失"}
	if bool(source.get("height_ok", true)) == false:
		return {"ok": false, "reason": "height_ok=false", "height_tag": str(source.get("height_tag", HeightRules.TAG_LEGACY_ALL))}
	var resolved_move: String = str(move_id).strip_edges()
	if resolved_move == "":
		resolved_move = str(source.get("move_id", "")).strip_edges()
	var tag: String = str(source.get("height_tag", "")).strip_edges()
	if tag == "":
		tag = HeightRules.TAG_LEGACY_ALL
	var res: Dictionary = CombatFormula.calc_enemy_hit(
		float(enemy.attack), enemy.level, GameState.defense, GameState.level)
	var dmg: int = res.damage
	var src: Dictionary = source.duplicate()
	src["kind"] = str(src.get("kind", "normal"))
	src["move_id"] = resolved_move
	src["height_tag"] = tag
	src["height_ok"] = true
	var b7h_context: bool = _is_b7h_boss(enemy)
	var b7h_iframed: bool = false
	if b7h_context:
		# 魂火期间受伤 +25%；被淮命中进入/刷新癫狂 300 秒（阶段二起同时挂魂火）；受击硬直 0.45→0.6 秒
		b7h_iframed = _player.has_method("is_iframe_active") and bool(_player.call("is_iframe_active"))
		if not b7h_iframed:
			_b7h.on_boss_hit_lands()
			dmg = maxi(1, int(round(float(dmg) * _b7h.player_damage_taken_mult())))
		src["hit_stun_time"] = _b7h.player_hit_stun_time()
	if _player.has_method("take_damage"):
		_player.take_damage(dmg, enemy.global_position, src)
	if b7h_context:
		var was_iframed: bool = b7h_iframed or bool(_node_get(_player, "last_hit_iframed", false))
		if was_iframed:
			# 防反：无敌帧吃下伤害计 1 次（“躲过”只认无敌帧）
			_b7h.notify_player_iframe()
		elif bool(_node_get(_player, "last_hit_blocked", false)):
			# 防反：成功格挡计 1 次（触发后细节待补，只做计数与触发回执）
			_b7h.notify_player_block()
	if _xin != null and _is_xin_boss(enemy):
		var xin_blocked: bool = bool(_node_get(_player, "last_hit_blocked", false))
		var xin_iframed: bool = _player.has_method("is_iframe_active") and bool(_player.call("is_iframe_active"))
		if xin_blocked:
			# 普通格挡：击飞/击退由表现层落地；完美格挡窗口接入前先记普通格挡
			_xin.notify_player_block(false)
		elif not xin_iframed:
			# 未格挡/未闪避：流血连击累加；一阶段格挡失败按 90% 最大生命承伤，满 5 刀处决
			if _xin.phase == 1:
				var pmax_x: int = int(_node_get(_player, "max_hp", GameState.max_hp))
				dmg = maxi(1, int(round(float(pmax_x) * 0.9)))
			if _xin.notify_boss_hit_player():
				dmg = 99999
	return {"ok": true, "damage": dmg, "move_id": resolved_move, "height_tag": tag}


## 每次敌方攻击命中生成一个 move_id；同一多段招式的后续段应复用同一 id（0.5 秒内只计 1 格）。
func _next_enemy_move_id(enemy) -> String:
	var key: String = str(enemy.get_instance_id())
	var seq: int = int(_enemy_attack_seq.get(key, 0)) + 1
	_enemy_attack_seq[key] = seq
	return "enemy:%s:%d" % [key, seq]


func _on_enemy_died(enemy) -> void:
	if not _active or _finishing:
		return
	_kills += 1
	if _special != null and enemy != null and not bool(enemy.is_boss):
		_special.notify_scout_killed()
	if _b1 != null and enemy != null and not bool(enemy.is_boss):
		_b1.call("notify_summon_killed")
	# b1 封禁条归零即封坛成功（非普通击杀）：Boss 阵亡路径同样置封坛标记，供结算判 sealed。
	if _b1 != null and enemy != null and bool(enemy.is_boss) and str(enemy.enemy_id) == "b1":
		_b1.sealed = true
	_total_exp += int(enemy.exp_reward)
	_total_money += int(enemy.drop_money)
	# E2：击杀可燃敌人收烬（火相固定 + 杀式随机）；回炉回执：击杀目标返还 1 层火粮
	var fr: Variant = _fire_system()
	if fr != null and bool(fr.call("is_unlocked")):
		if int(enemy.burnable) == 1:
			fr.call("collect_ember", str(enemy.enemy_id))
		fr.call("notify_target_killed")
	_spawn_kill_fx(enemy.global_position, enemy.body_radius, enemy.is_boss)
	_spawn_float_text(_float_spawn_pos(enemy), "击杀", Color("#E8C36A"), 15, 0.95, true)
	_shake(0.18, 4.6 if enemy.is_boss else 2.6)
	var was_boss: bool = bool(enemy.is_boss)
	if was_boss:
		# CH1-04：Boss 阵亡后清理仍在场的召唤物，战斗随 Boss 死亡直接进结算
		for i in range(_enemies.size() - 1, -1, -1):
			var other = _enemies[i]
			if other == null or not is_instance_valid(other):
				_enemies.remove_at(i)
				continue
			if other == enemy:
				continue
			if not bool(other.is_boss):
				other.active = false
				other.queue_free()
				_enemies.remove_at(i)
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
	if int(phase_num) == 2:
		_sfx("sfx_battle_boss_phase_01", -2.0)
	else:
		# 三阶段：阶段三鼓点层叠加狂暴层（boss_phase_02 + boss_phase_03）
		_sfx("sfx_battle_boss_phase_02", -2.0)
		_sfx("sfx_battle_boss_phase_03", -3.0)
	_show_banner("%s · %s！" % [str(enemy.display_name), phase_text])
	_spawn_float_text(_float_spawn_pos(enemy), phase_text, Color("#E05555"), 18, 1.3, true)
	_phase_flash = 1.0
	_shake(0.20, 5.0)


func _on_player_health_changed(hp: int, _max_hp: int) -> void:
	if not _active:
		return
	if _last_player_hp >= 0 and hp < _last_player_hp and _player != null and is_instance_valid(_player) and _player is Node2D:
		var lost: int = _last_player_hp - hp
		_spawn_float_text((_player as Node2D).global_position + Vector2(0.0, -32.0 - _player_height()), "-%d" % lost, Color("#FF6B6B"), 14, 0.85, false)
	_last_player_hp = hp


func _on_player_died() -> void:
	if not _active or _finishing:
		return
	if _xin != null:
		var outcome: Dictionary = _xin.notify_player_died()
		if bool(outcome.get("revive", false)):
			# 第四阶段：满血重开，鑫当前血量与阶段状态保留
			_heal_player_full()
			if _player != null and is_instance_valid(_player) and _player.has_method("reset_state"):
				_player.call("reset_state", PLAYER_SPAWN)
			return
		if bool(outcome.get("settled", false)):
			_finish(true)
			return
	_finish(false)


func _finish(victory: bool) -> void:
	if _finishing:
		return
	# CH1-04：结算前清掉已阵亡/无效的残留引用，避免召唤物尸体卡住胜利判定
	for i in range(_enemies.size() - 1, -1, -1):
		var dead_ref = _enemies[i]
		if dead_ref == null or not is_instance_valid(dead_ref) or bool(_node_get(dead_ref, "dead", false)):
			_enemies.remove_at(i)
	_b1_slam_telegraphs.clear()
	_b1_spin_followups.clear()
	# 鑫第四阶段收尾：第七次死亡后鑫停手，按收尾结算判胜，不走普通击杀封坛/掉落
	var xin_settled: bool = _xin != null and bool(_xin.settled)
	if xin_settled:
		victory = true
	# b7 封坛闭环：核心未破（未封坛）不判胜利，走失败重来路径；血条钳制在结算层已拦截提前归零
	elif victory and _special != null and not bool(_special.sealed):
		victory = false
	# b7h 淮：阶段三封禁条归零才封坛成功；未封坛不判胜利
	elif victory and _b7h != null and not bool(_b7h.sealed):
		victory = false
	# b1 千面假人：封禁条归零才封坛成功；未封坛不判胜利（封坛收尾由流程分支播回坛台演出）
	elif victory and _b1 != null and not bool(_b1.is_sealed()):
		victory = false
	_finishing = true
	if _special != null:
		_special.notify_boss_defeated()
	# 仅胜利才走 Boss 击败回执；失败不挂天门问答钩子、不落 Boss 掉落
	if _b8 != null and victory:
		_b8.notify_boss_defeated()
	if _b7h != null:
		_b7h.notify_boss_defeated()
	var result: Dictionary = {
		"victory": victory,
		"exp": _total_exp if victory and not xin_settled else 0,
		"money": _total_money if victory and not xin_settled else 0,
		"enemies_killed": _kills,
		"boss": _boss_id,
		"area_id": _area_id,
		"duration": snappedf(_battle_time, 0.01),
	}
	if xin_settled:
		result["xin_settled"] = true
	if _special != null and bool(_special.sealed):
		result["sealed"] = true
	if _b7h != null and victory and bool(_b7h.sealed):
		result["sealed"] = true
		# 第七章双 Boss 顺序：淮封坛后写档标记（战后去向待定，不在此推进剧情）
		GameState.flags["b7h_sealed"] = true
	if _b1 != null and victory and bool(_b1.is_sealed()):
		result["sealed"] = true
		# 封坛收尾阶段标记：流程分支据此播最后一砸回酒池封坛台的强制演出；战斗层不演世界事务
		result["b1_seal_stage"] = str(_b1.seal_stage())
	if _b8 != null and victory and bool(_b8.gate_question_pending):
		result["gate_question_pending"] = true
	if _b8 != null and victory and not (_b8.pending_drops as Array).is_empty():
		result["boss_drops"] = (_b8.pending_drops as Array).duplicate()
	_sfx("sfx_battle_victory" if victory else "sfx_battle_defeat", -2.0)
	if xin_settled:
		# 鑫收尾结算：不按普通击杀发奖；写隐藏成就与第五章真相碎片标记
		GameState.flags["xin_settled"] = true
		GameState.flags["xin_truth_fragment"] = true
		GameState.unlock_achievement("ACH_XIN_SEVEN_DEATHS")
	elif victory:
		if int(result["exp"]) > 0:
			GameState.add_exp(int(result["exp"]))
		if int(result["money"]) > 0:
			GameState.flags["money"] = int(GameState.flags.get("money", 0)) + int(result["money"])
		if _kills > 0:
			GameState.flags["kills"] = int(GameState.flags.get("kills", 0)) + _kills
			QuestManager.report_event("enemy_killed", _kills)
		for item_id in _drop_items:
			GameState.materials[str(item_id)] = int(GameState.materials.get(str(item_id), 0)) + 1
		if not _drop_items.is_empty():
			result["drop_item"] = str(_drop_items[0])
		# E3/E4 试炼通关回执：解锁反串/回炉升阶并切换对应系统阶段（设定稿 43/101）
		if _boss_id == "shi_mian_zhe":
			GameState.flags["fanshuan_unlocked"] = true
			var fs: Variant = _face_system()
			if fs != null:
				fs.stage = "fanshuan"
		elif _boss_id == "shi_huo_zhe":
			GameState.flags["huilu_unlocked"] = true
			var fr: Variant = _fire_system()
			if fr != null:
				fr.stage = "huilu"
	else:
		# 失败：玩家 HP 恢复到 max(1, max_hp*0.3) 写回 GameState（契约 4.3）
		var restored: int = maxi(1, int(round(GameState.max_hp * 0.3)))
		GameState.hp = restored
		GameState.hp_changed.emit(GameState.hp, GameState.max_hp)
		GameState.state_changed.emit()
	_active = false
	_clear_battle()
	if _battle_label_layer != null:
		_battle_label_layer.visible = false
	set_process(false)
	visible = false
	queue_redraw()
	battle_finished.emit(result)


func _clear_battle() -> void:
	# E1/E2：战斗结算清空戏谱/烬谱/临时位/前摇（脱战 10 秒口径由世界层计时器另接）
	var fs: Variant = _face_system()
	if fs != null:
		fs.call("reset_battle")
	var fr: Variant = _fire_system()
	if fr != null:
		fr.call("reset_battle")
	_trial = null
	_special_blades.clear()
	_b1_slam_telegraphs.clear()
	_b1_spin_followups.clear()
	_special = null
	_b7h = null
	_b1 = null
	_b1_base_attack = 0
	_b1_base_cooldown = 0.0
	_xin = null
	_platforms.clear()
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
	_sparks.clear()
	_player_slash.clear()
	_b8 = null
	_kills = 0
	_total_exp = 0
	_total_money = 0
	_drop_items = []
	_banner_timer = 0.0
	_shake_time = 0.0
	_shake_strength = 0.0
	_hitstop_timer = 0.0
	_enemy_attack_seq.clear()
	_phase_flash = 0.0
	_burn_tick_timer = 0.0
	# M4-5：脱战/战斗结束清空技能冷却与酒引
	var _ss: Variant = _skill_system()
	if _ss != null:
		_ss.call("reset_battle")
	if _battle_label_layer != null:
		_battle_label_layer.visible = false
	if _cam != null and is_instance_valid(_cam):
		_cam.offset = Vector2.ZERO
	_cam = null
	if _banner_label != null:
		_banner_label.visible = false
		_banner_label.modulate.a = 0.0
	if _banner_ornament != null:
		_banner_ornament.visible = false
		_banner_ornament.modulate.a = 0.0
	if _fx_layer != null:
		_fx_layer.queue_redraw()


func _show_banner(text: String) -> void:
	if _banner_label == null:
		return
	_banner_label.text = text
	_banner_label.visible = true
	_banner_label.modulate.a = 1.0
	_banner_timer = _banner_duration
	_banner_age = 0.0
	if _banner_ornament != null:
		_banner_ornament.visible = true
		_banner_ornament.modulate.a = 1.0
		_banner_ornament.queue_redraw()


## 伤害/击杀/阶段飘字的出字点：落在名牌（name_anchor）正上方，避免压住名字与血条。
func _float_spawn_pos(enemy, rand_x: float = 0.0) -> Vector2:
	var y_off: float = -float(enemy.body_radius) - 58.0 - float(_node_get(enemy, "z_height", 0.0))
	if enemy.has_method("get_plate_layout"):
		var layout: Dictionary = enemy.call("get_plate_layout")
		var name_anchor: Vector2 = layout.get("name_anchor", Vector2.ZERO)
		var name_size: int = int(layout.get("name_size", 11))
		y_off = name_anchor.y - float(name_size) - 10.0
	return (enemy as Node2D).to_global(Vector2(rand_x, y_off))


func _spawn_float_text(pos: Vector2, text: String, color: Color, font_size: int = 11, duration: float = 0.75, big: bool = false) -> void:
	if _fx.size() >= 48:
		_fx.pop_front()
	_fx.append({
		"pos": pos,
		"text": text,
		"color": color,
		"age": 0.0,
		"duration": duration,
		"size": font_size,
		"drift": Vector2(_rng.randf_range(-14.0, 14.0), -46.0),
		"big": big,
	})
	queue_redraw()


func _shake(duration: float, strength: float) -> void:
	_shake_time = maxf(_shake_time, duration)
	_shake_strength = maxf(_shake_strength, strength)


## 设置 hitstop（取最长，不相互缩短）；冻结战斗模拟倒计时，结束自动恢复。
func set_hitstop(duration: float) -> void:
	if duration > 0.0:
		_hitstop_timer = maxf(_hitstop_timer, duration)


## 是否处于 hitstop 冻结中。
func is_hitstopped() -> bool:
	return _hitstop_timer > 0.0


## 读取剩余 hitstop 秒数（测试/外部查询用）。
func hitstop_time_left() -> float:
	return _hitstop_timer


# ————————————————————————————— 战斗特效生成 —————————————————————————————

func _spawn_slash_fx(origin: Vector2, dir: Vector2, reach: float, hit_any: bool) -> void:
	if _player_slash.size() >= 8:
		_player_slash.pop_front()
	_player_slash.append({"pos": origin, "dir": dir, "age": 0.0, "duration": 0.24, "reach": reach, "hit": hit_any})
	# 剑气细屑
	for i in 7:
		var a: float = dir.angle() + _rng.randf_range(-1.0, 1.0)
		var sp: float = _rng.randf_range(60.0, 200.0)
		_sparks.append({
			"kind": "spark", "pos": origin + Vector2(cos(a), sin(a)) * reach * _rng.randf_range(0.5, 0.95),
			"vel": Vector2(cos(a), sin(a)) * sp + Vector2(0.0, -20.0),
			"age": 0.0, "life": _rng.randf_range(0.16, 0.34),
			"size": _rng.randf_range(1.0, 2.4), "color": Color(1.0, 0.92, 0.78, 0.9),
		})


func _spawn_hit_fx(pos: Vector2, dir: Vector2, radius: float, crit: bool, boss: bool, defense: float) -> void:
	# 命中弧光（白色月牙，沿挥砍方向的切向）
	if _sparks.size() > 160:
		_sparks = _sparks.slice(_sparks.size() - 120)
	var perp := Vector2(-dir.y, dir.x)
	var base_ang: float = dir.angle()
	_sparks.append({
		"kind": "crescent", "pos": pos, "age": 0.0, "life": 0.20 if not crit else 0.26,
		"angle": base_ang, "radius": radius + 10.0, "crit": crit,
	})
	# 火星/血墨/纸屑
	var count: int = 9 if not crit else 15
	if defense >= 20.0:
		# 高防（假人/稻草/傀儡）：偏稻草碎屑与尘土
		for i in count:
			var a: float = _rng.randf_range(0.0, TAU)
			var sp: float = _rng.randf_range(50.0, 190.0) * (1.25 if crit else 1.0)
			_sparks.append({
				"kind": "shard", "pos": pos + Vector2(_rng.randf_range(-radius * 0.5, radius * 0.5), _rng.randf_range(-radius * 0.7, radius * 0.4)),
				"vel": Vector2(cos(a), sin(a) * 0.8 - 0.35) * sp,
				"age": 0.0, "life": _rng.randf_range(0.28, 0.62),
				"size": _rng.randf_range(1.6, 3.4), "gravity": 150.0,
				"color": Color(0.82, 0.7, 0.42, 0.95) if i % 3 != 0 else Color(0.55, 0.45, 0.28, 0.9),
				"rot": _rng.randf_range(0.0, TAU),
			})
	else:
		for i in count:
			var a2: float = _rng.randf_range(0.0, TAU)
			var sp2: float = _rng.randf_range(70.0, 240.0) * (1.3 if crit else 1.0)
			_sparks.append({
				"kind": "spark", "pos": pos + Vector2(_rng.randf_range(-radius * 0.4, radius * 0.4), _rng.randf_range(-radius * 0.6, radius * 0.3)),
				"vel": Vector2(cos(a2), sin(a2) * 0.85 - 0.4) * sp2,
				"age": 0.0, "life": _rng.randf_range(0.2, 0.46),
				"size": _rng.randf_range(1.2, 2.8) * (1.2 if crit else 1.0),
				"color": Color(1.0, 0.88, 0.62, 0.95) if not crit else Color(1.0, 0.78, 0.4, 1.0),
			})
	# 受击闪光（中心白点）
	_sparks.append({"kind": "flash", "pos": pos, "age": 0.0, "life": 0.14 if not crit else 0.2,
		"size": (radius + 8.0) * (1.15 if crit else 0.85), "color": Color(1.0, 0.97, 0.88, 0.85)})
	if boss and defense >= 20.0:
		pass


func _spawn_impact_fx(pos: Vector2, radius: float, from_enemy: bool) -> void:
	if not from_enemy:
		return
	_sparks.append({"kind": "flash", "pos": pos, "age": 0.0, "life": 0.16, "size": radius + 14.0, "color": Color(1.0, 0.5, 0.42, 0.7)})
	for i in 6:
		var a: float = _rng.randf_range(0.0, TAU)
		_sparks.append({
			"kind": "spark", "pos": pos,
			"vel": Vector2(cos(a), sin(a) * 0.7 - 0.2) * _rng.randf_range(60.0, 170.0),
			"age": 0.0, "life": _rng.randf_range(0.18, 0.38),
			"size": _rng.randf_range(1.2, 2.4), "color": Color(0.9, 0.36, 0.32, 0.9),
		})


func _spawn_kill_fx(pos: Vector2, radius: float, boss: bool) -> void:
	# 击杀：水墨烟雾团 + 纸屑/稻草飞散 + 余烬
	var n_smoke: int = 8 if not boss else 18
	for i in n_smoke:
		var a: float = _rng.randf_range(0.0, TAU)
		var dist: float = _rng.randf_range(0.0, radius * 0.9)
		_sparks.append({
			"kind": "smoke", "pos": pos + Vector2(cos(a), sin(a) * 0.6) * dist,
			"vel": Vector2(cos(a), -absf(sin(a)) * 0.6 - 0.15) * _rng.randf_range(16.0, 46.0),
			"age": 0.0, "life": _rng.randf_range(0.5, 0.95),
			"size": _rng.randf_range(radius * 0.28, radius * 0.62), "color": Color(0.16, 0.17, 0.17, 0.55),
		})
	var n_paper: int = 12 if not boss else 34
	for i in n_paper:
		var b: float = _rng.randf_range(0.0, TAU)
		var sp: float = _rng.randf_range(70.0, 260.0) * (1.35 if boss else 1.0)
		var col: Color = Color(0.88, 0.82, 0.68, 0.95)
		if i % 5 == 0:
			col = Color(0.62, 0.2, 0.2, 0.95)   # 朱砂纸
		elif i % 3 == 0:
			col = Color(0.76, 0.64, 0.38, 0.95)  # 稻草
		_sparks.append({
			"kind": "shard", "pos": pos + Vector2(_rng.randf_range(-radius * 0.5, radius * 0.5), _rng.randf_range(-radius * 0.6, radius * 0.2)),
			"vel": Vector2(cos(b), sin(b) * 0.8 - 0.55) * sp,
			"age": 0.0, "life": _rng.randf_range(0.5, 1.05),
			"size": _rng.randf_range(2.0, 4.6) * (1.3 if boss else 1.0), "gravity": 210.0,
			"color": col, "rot": _rng.randf_range(0.0, TAU), "spin": _rng.randf_range(-6.0, 6.0),
		})
	for i in (5 if not boss else 14):
		var e: float = _rng.randf_range(0.0, TAU)
		_sparks.append({
			"kind": "spark", "pos": pos + Vector2(_rng.randf_range(-radius * 0.4, radius * 0.4), _rng.randf_range(-radius * 0.5, 0.0)),
			"vel": Vector2(cos(e), -absf(sin(e)) - 0.4) * _rng.randf_range(40.0, 120.0),
			"age": 0.0, "life": _rng.randf_range(0.35, 0.8),
			"size": _rng.randf_range(1.4, 2.6), "color": Color(0.95, 0.72, 0.36, 0.95),
		})
	_sparks.append({"kind": "flash", "pos": pos, "age": 0.0, "life": 0.22, "size": radius * 1.5, "color": Color(1.0, 0.92, 0.76, 0.65)})


# ————————————————————————————— 绘制：横幅装饰 —————————————————————————————

func _draw_banner_ornament(ctrl: Control) -> void:
	if _banner_label == null or _banner_ornament == null:
		return
	var size: Vector2 = ctrl.size
	if size.x <= 1.0 or size.y <= 1.0:
		return
	var cx: float = size.x * 0.5
	var cy: float = size.y * 0.52
	var appear: float = clampf(_banner_age / 0.25, 0.0, 1.0)
	var band_w: float = minf(size.x * 0.62, 760.0) * (0.6 + 0.4 * ease(appear, 0.4))
	# 墨色横幅底（中间浓两端淡的叠层）
	for i in 7:
		var f: float = float(i) / 6.0
		var w: float = band_w * (1.0 - f * 0.55)
		var h: float = 54.0 * (1.0 - f * 0.5)
		var a: float = 0.16 + f * 0.12
		ctrl.draw_rect(Rect2(cx - w * 0.5, cy - h * 0.5, w, h), Color(0.05, 0.035, 0.035, a))
	# 上下鎏金细线（中间亮、两端暗）
	for s in [-1.0, 1.0]:
		var yy: float = cy + s * 33.0
		ctrl.draw_line(Vector2(cx - band_w * 0.46, yy), Vector2(cx + band_w * 0.46, yy), Color(0.69, 0.55, 0.34, 0.85), 1.8, true)
		ctrl.draw_line(Vector2(cx - band_w * 0.3, yy + s * 3.0), Vector2(cx + band_w * 0.3, yy + s * 3.0), Color(0.69, 0.55, 0.34, 0.35), 1.0, true)
	# 两端菱形纹与朱砂印
	for s2 in [-1.0, 1.0]:
		var ex: float = cx + s2 * band_w * 0.46
		for k in 2:
			var dx: float = ex + s2 * (14.0 + float(k) * 16.0)
			var ds: float = 5.4 - float(k) * 1.6
			var pts := PackedVector2Array([Vector2(dx, cy - ds), Vector2(dx + ds, cy), Vector2(dx, cy + ds), Vector2(dx - ds, cy)])
			ctrl.draw_colored_polygon(pts, Color(0.69, 0.55, 0.34, 0.9 - float(k) * 0.3))
		# 朱砂小印（方章）
		var seal_x: float = cx + s2 * (band_w * 0.5 - 12.0)
		ctrl.draw_rect(Rect2(seal_x - 9.0, cy - 9.0, 18.0, 18.0), Color(0.55, 0.15, 0.16, 0.88))
		ctrl.draw_rect(Rect2(seal_x - 9.0, cy - 9.0, 18.0, 18.0), Color(0.78, 0.32, 0.3, 0.8), false, 1.2)
		ctrl.draw_line(Vector2(seal_x - 4.0, cy - 3.0), Vector2(seal_x + 4.0, cy + 3.0), Color(0.9, 0.8, 0.68, 0.85), 1.6, true)
		ctrl.draw_line(Vector2(seal_x + 4.0, cy - 3.0), Vector2(seal_x - 4.0, cy + 3.0), Color(0.9, 0.8, 0.68, 0.85), 1.6, true)
	# 顶部飘动的酒红细带
	for i in 10:
		var f2: float = float(i) / 9.0
		var wx: float = cx + (f2 - 0.5) * band_w * 0.86
		ctrl.draw_circle(Vector2(wx, cy - 36.0 - sin(f2 * PI) * 3.0), 1.3, Color(0.55, 0.18, 0.19, 0.6))


# ————————————————————————————— 绘制：前景动态层 —————————————————————————————

func _draw_fx(ci: Node2D) -> void:
	if not _active:
		return
	var t: float = _time
	var warm: Color = Color("#E0A458").lerp(_accent_color if _accent_color.get_luminance() > 0.2 else Color("#E0A458"), 0.3)
	# 1) 灯笼与门内暖光呼吸（叠加在静态光池上）
	var pulse: float = 0.86 + 0.14 * sin(t * 2.2)
	for lp in [Vector2(372.0, 350.0), Vector2(1302.0, 346.0), Vector2(800.0, 304.0)]:
		HeroPainter.ellipse(ci, lp, 170.0, 78.0, Color(warm.r, warm.g, warm.b, 0.055 * pulse), 28)
		HeroPainter.ellipse(ci, lp, 96.0, 44.0, Color(warm.r, warm.g, warm.b, 0.06 * pulse), 24)
	# 2) 环境：萤火、浮尘、落叶
	for a in _ambient:
		var kind: String = str(a["kind"])
		var base: Vector2 = a["base"]
		var ph: float = float(a["phase"])
		var speed: float = float(a["speed"])
		var amp: float = float(a["amp"])
		var sz: float = float(a["size"])
		var is_warm: bool = bool(a["warm"])
		if kind == "firefly":
			var p := base + Vector2(sin(t * speed * 1.7 + ph) * amp, cos(t * speed * 1.1 + ph * 1.3) * amp * 0.5)
			var tw: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 2.4 * speed * 2.0 + ph * 2.0))
			var c: Color = Color(0.95, 0.82, 0.42) if is_warm else Color(0.72, 0.9, 0.68)
			HeroPainter.ellipse(ci, p, sz * 4.2, sz * 4.2, Color(c.r, c.g, c.b, 0.10 * tw), 12)
			HeroPainter.ellipse(ci, p, sz * 2.0, sz * 2.0, Color(c.r, c.g, c.b, 0.22 * tw), 10)
			ci.draw_circle(p, sz, Color(c.r, c.g, c.b, 0.85 * tw))
		elif kind == "dust":
			var p2 := base + Vector2(sin(t * speed * 0.9 + ph) * amp, cos(t * speed * 0.6 + ph) * amp * 0.7 - fmod(t * speed * 12.0 + ph * 10.0, 24.0))
			var c2: Color = Color(0.95, 0.86, 0.66) if is_warm else Color(0.78, 0.86, 0.86)
			var a2: float = 0.16 + 0.2 * (0.5 + 0.5 * sin(t * 1.3 + ph))
			ci.draw_circle(p2, sz, Color(c2.r, c2.g, c2.b, a2))
		else:
			# 飘落枯叶
			var fall: float = fmod(t * speed * 46.0 + ph * 30.0, 900.0)
			var p3 := Vector2(base.x + sin(t * speed * 2.0 + ph) * amp + fall * 0.25, base.y + fall)
			var rot: float = t * speed * 2.2 + ph
			if HdPixel.is_enabled():
				var lf: int = int(fmod(t * speed * 6.0 + ph * 4.0, 4.0))
				HdBattleScene.draw_leaf(ci, p3, lf, rot, 0.82)
			else:
				var c3: Color = Color(0.60, 0.46, 0.24) if is_warm else Color(0.50, 0.24, 0.22)
				ci.draw_set_transform(p3, rot, Vector2(1.0, 0.5))
				HeroPainter.ellipse(ci, Vector2.ZERO, sz * 1.6, sz * 0.8, Color(c3.r, c3.g, c3.b, 0.82), 8)
				ci.draw_line(Vector2(-sz, 0.0), Vector2(sz, 0.0), Color(0.1, 0.07, 0.04, 0.4), 0.9, true)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 3) 敌人攻击预警高亮（地面扇形/圆形范围 + 收缩落点圈）
	for e in _enemies:
		if e == null or not is_instance_valid(e) or e.dead or not e.active:
			continue
		var wt: float = float(e.get("_windup_timer"))
		if wt < 0.0:
			continue
		var ep: Vector2 = e.global_position
		var er: float = float(e.attack_range)
		var k: float = 1.0 - clampf(wt / 0.28, 0.0, 1.0)
		# 攻击范围（椭圆透视）
		HeroPainter.ellipse(ci, ep, er, er * 0.42, Color(0.9, 0.36, 0.28, 0.07 + 0.09 * k), 34)
		HeroPainter.ellipse_line(ci, ep, er, er * 0.42, Color(0.98, 0.66, 0.34, 0.35 + 0.4 * k), 2.0, 38)
		# 收缩圈（提示落点时机）
		var cr: float = er * (1.5 - 0.7 * k)
		HeroPainter.ellipse_line(ci, ep, cr, cr * 0.42, Color(1.0, 0.84, 0.52, 0.25 + 0.5 * k), 2.6, 36)
		# 前摇期间 Boss 额外红色气浪（只画一圈，避免叠圈过密）
		if bool(e.get("is_boss")):
			HeroPainter.ellipse_line(ci, ep, er * (0.9 + 0.2 * k), er * 0.38, Color(0.95, 0.32, 0.3, 0.2 + 0.25 * k), 2.2, 32)
		# 灼烧状态：头顶橙红火光闪烁（烧刀子 DoT 表现）
		if int(e.get("burn_stacks")) > 0:
			var flick: float = 0.5 + 0.5 * sin(t * 26.0 + ep.x * 0.1)
			var flame_r: float = 9.0 + 4.0 * flick
			HeroPainter.ellipse(ci, ep + Vector2(0.0, -float(e.body_radius) - 13.0), flame_r, flame_r * 0.6,
				Color(0.95, 0.45, 0.18, 0.28 + 0.24 * flick), 12)
	# 4) 玩家挥砍剑气（与角色自身弧光叠加更强的扇面）
	for sl in _player_slash:
		var age: float = float(sl["age"])
		var dur: float = maxf(0.001, float(sl["duration"]))
		var pr: float = clampf(age / dur, 0.0, 1.0)
		var origin: Vector2 = sl["pos"]
		var sdir: Vector2 = sl["dir"]
		var reach: float = float(sl["reach"])
		if HdPixel.is_enabled():
			HdBattleScene.draw_slash_fx(ci, origin, sdir, pr, reach)
			continue
		var fade: float = pow(1.0 - pr, 1.5)
		var base_ang: float = sdir.angle()
		var half: float = deg_to_rad(58.0)
		var sweep: float = clampf(pr * 1.4, 0.0, 1.0)
		var a0: float = base_ang - half
		var a1: float = a0 + 2.0 * half * sweep
		# 外缘月白弧 + 内缘酒红弧
		ci.draw_arc(origin, reach * (0.92 + 0.06 * pr), a0 + 0.35, a1, 18, Color(1.0, 0.97, 0.9, 0.62 * fade), 4.0, true)
		ci.draw_arc(origin, reach * 0.8, a0 + 0.5, a1 - 0.08, 16, Color(0.86, 0.42, 0.36, 0.5 * fade), 5.0, true)
		ci.draw_arc(origin, reach * 0.66, a0 + 0.6, a1 - 0.16, 14, Color(0.95, 0.88, 0.76, 0.34 * fade), 2.0, true)
	# 5) 粒子特效（击杀烟雾、纸屑、火星、命中弧光/闪光）
	for sp in _sparks:
		var sage: float = float(sp["age"])
		var slife: float = maxf(0.001, float(sp["life"]))
		var k2: float = clampf(sage / slife, 0.0, 1.0)
		var spos: Vector2 = sp["pos"]
		var col: Color = sp.get("color", Color(1.0, 0.97, 0.9, 0.9))
		var sz2: float = float(sp.get("size", 2.0))
		if HdPixel.is_enabled() and str(sp["kind"]) in ["crescent", "spark"]:
			HdBattleScene.draw_hit_spark(ci, spos, k2, 1.0 - k2)
			continue
		match str(sp["kind"]):
			"crescent":
				# 命中白色月牙（切向弧光，快速显出后淡去）
				var ang: float = float(sp["angle"])
				var rad: float = float(sp["radius"]) * (0.86 + 0.3 * k2)
				var is_crit: bool = bool(sp.get("crit", false))
				var arc_half: float = deg_to_rad(64.0)
				var center_ang: float = ang
				ci.draw_arc(spos, rad, center_ang - arc_half, center_ang + arc_half, 16, Color(1.0, 0.98, 0.92, 0.92 * (1.0 - k2)), 6.0 if is_crit else 4.4, true)
				ci.draw_arc(spos, rad * 0.82, center_ang - arc_half * 0.8, center_ang + arc_half * 0.8, 14, Color(1.0, 0.86, 0.6, 0.55 * (1.0 - k2)), 2.6, true)
				if is_crit:
					ci.draw_arc(spos, rad * 1.12, center_ang - arc_half * 0.7, center_ang + arc_half * 0.7, 14, Color(0.95, 0.66, 0.34, 0.5 * (1.0 - k2)), 2.0, true)
			"flash":
				var fr: float = sz2 * (0.55 + 0.9 * k2)
				HeroPainter.ellipse(ci, spos, fr, fr * 0.92, Color(col.r, col.g, col.b, col.a * 0.25 * (1.0 - k2)), 22)
				HeroPainter.ellipse(ci, spos, fr * 0.55, fr * 0.5, Color(1.0, 0.98, 0.92, 0.55 * (1.0 - k2)), 18)
				# 十字星芒
				for d in [Vector2(1, 0), Vector2(0, 1)]:
					var dv: Vector2 = d
					ci.draw_line(spos - dv * fr * 0.9, spos + dv * fr * 0.9, Color(1.0, 0.96, 0.86, 0.5 * (1.0 - k2)), 1.8, true)
			"smoke":
				var sr: float = sz2 * (0.7 + 1.5 * k2)
				HeroPainter.ellipse(ci, spos, sr, sr * 0.74, Color(col.r, col.g, col.b, col.a * (1.0 - k2) * 0.8), 16)
				HeroPainter.ellipse(ci, spos + Vector2(-sr * 0.2, -sr * 0.2), sr * 0.52, sr * 0.4, Color(col.r + 0.08, col.g + 0.08, col.b + 0.08, col.a * (1.0 - k2) * 0.6), 12)
			"shard":
				var rot2: float = float(sp.get("rot", 0.0)) + float(sp.get("spin", 0.0)) * sage
				ci.draw_set_transform(spos, rot2, Vector2(1.0, 0.7))
				ci.draw_rect(Rect2(-sz2, -sz2 * 0.55, sz2 * 2.0, sz2 * 1.1), Color(col.r, col.g, col.b, col.a * (1.0 - k2 * k2)))
				ci.draw_rect(Rect2(-sz2, -sz2 * 0.55, sz2 * 2.0, sz2 * 1.1), Color(0.0, 0.0, 0.0, 0.25 * (1.0 - k2)), false, 0.8)
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"spark":
				var fade2: float = 1.0 - k2
				HeroPainter.ellipse(ci, spos, sz2 * 2.4, sz2 * 2.4, Color(col.r, col.g, col.b, 0.16 * fade2), 8)
				ci.draw_circle(spos, sz2 * (0.6 + 0.6 * fade2), Color(col.r, col.g, col.b, col.a * fade2))
				var vel: Vector2 = sp.get("vel", Vector2.ZERO)
				if vel.length() > 1.0:
					ci.draw_line(spos, spos - vel * 0.028, Color(col.r, col.g, col.b, 0.45 * fade2), 1.4, true)
	# 6) b7 一阶段直线刀路（空间裂缝）：冷色长条带，随年龄淡出
	for b in _special_blades:
		var bpos: Vector2 = b.get("pos", Vector2.ZERO)
		var bdir: Vector2 = (b.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var bw: float = float(b.get("width", 46.0))
		var breach: float = float(b.get("reach", 1600.0))
		var bage: float = float(b.get("age", 0.0))
		var bk: float = clampf(1.0 - bage / 1.4, 0.0, 1.0)
		var bend: Vector2 = bpos + bdir * breach
		ci.draw_line(bpos, bend, Color(0.62, 0.78, 0.95, 0.22 * bk), bw, true)
		ci.draw_line(bpos, bend, Color(0.86, 0.94, 1.0, 0.5 * bk), 2.0, true)
	# 7) CH1-05：Boss 砸地预警圈（红圈收缩 + 内圈填充，到点前可跑出圈）
	for tg in _b1_slam_telegraphs:
		var tpos: Vector2 = tg.get("pos", Vector2.ZERO)
		var trad: float = float(tg.get("radius", 320.0))
		var tt: float = float(tg.get("t", 0.0))
		var ttot: float = maxf(0.05, float(tg.get("total", 0.6)))
		var prog: float = clampf(1.0 - tt / ttot, 0.0, 1.0)
		var tg_pulse: float = 0.75 + 0.25 * sin(t * 18.0)
		HeroPainter.ellipse(ci, tpos, trad, trad * 0.58, Color(0.86, 0.22, 0.20, 0.10 + 0.12 * prog), 32)
		HeroPainter.ellipse_line(ci, tpos, trad * (1.0 - prog * 0.15), trad * 0.58 * (1.0 - prog * 0.15), Color(0.95, 0.32, 0.26, 0.55 * tg_pulse), 3.0, 28)
		HeroPainter.ellipse(ci, tpos, trad * prog, trad * 0.58 * prog, Color(0.95, 0.40, 0.30, 0.22), 24)
	# 7) 阶段切换闪光（酒红薄幕）
	if _phase_flash > 0.0:
		ci.draw_rect(Rect2(0.0, 0.0, 1600.0, 900.0), Color(0.55, 0.16, 0.16, 0.16 * _phase_flash))
	# 7) 伤害飘字由 BattleLabelLayer 在屏幕空间 1:1 高清绘制（见 scripts/ui/battle_label_overlay.gd）
	# 8) 暗角（压边，四周深、中央透）
	_draw_vignette(ci)


func _draw_float_texts(ci: Node2D) -> void:
	for item in _fx:
		var age: float = float(item["age"])
		var dur: float = maxf(0.001, float(item["duration"]))
		var t: float = clampf(age / dur, 0.0, 1.0)
		var p: Vector2 = item["pos"]
		var drift: Vector2 = item["drift"]
		# 先快后缓上浮
		var ease_t: float = 1.0 - pow(1.0 - t, 2.4)
		p += drift * ease_t
		var col: Color = item["color"]
		var alpha: float = 1.0 if t < 0.62 else clampf(1.0 - (t - 0.62) / 0.38, 0.0, 1.0)
		var big: bool = bool(item.get("big", false))
		var fs: int = int(item["size"])
		var txt: String = str(item["text"])
		var font: Font = _title_font if big and _title_font != null else (_body_font if _body_font != null else ThemeDB.fallback_font)
		# 出现瞬间放大回弹（暴击/大数字更明显）
		var pop: float = 1.0
		if age < 0.14:
			pop = 1.0 + (0.24 if big else 0.14) * (1.0 - age / 0.14)
		var draw_fs: int = maxi(8, int(round(float(fs) * pop)))
		var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_fs).x
		var pos2: Vector2 = Vector2(p.x - tw * 0.5, p.y)
		# 深色投影（右下偏移）
		ci.draw_string_outline(font, pos2 + Vector2(1.6, 2.2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_fs, 3, Color(0.0, 0.0, 0.0, 0.5 * alpha))
		# 墨黑描边
		ci.draw_string_outline(font, pos2, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_fs, 6 if big else 4, Color(0.04, 0.035, 0.035, 0.96 * alpha))
		# 字面（朱红/鎏金/月白）
		ci.draw_string(font, pos2, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, draw_fs, Color(col.r, col.g, col.b, alpha))
		# 暴击/大字的金色底光
		if big and alpha > 0.2:
			ci.draw_line(Vector2(p.x - tw * 0.42, p.y + 4.0), Vector2(p.x + tw * 0.42, p.y + 4.0), Color(col.r, col.g, col.b, 0.35 * alpha), 2.0, true)


func _draw_vignette(ci: Node2D) -> void:
	var w: float = 1600.0
	var h: float = 900.0
	var col := Color(0.015, 0.02, 0.022)
	var bands: int = 10
	var depth: float = 150.0
	for i in bands:
		var k: float = float(i) / float(bands)
		var a: float = 0.035 + k * 0.085
		var inset: float = depth * (1.0 - float(i + 1) / float(bands))
		var bw: float = depth / float(bands)
		ci.draw_rect(Rect2(0.0, 0.0, w, bw), Color(col.r, col.g, col.b, a * 0.9))
		ci.draw_rect(Rect2(0.0, h - bw, w, bw), Color(col.r, col.g, col.b, a))
		ci.draw_rect(Rect2(0.0, 0.0, bw, h), Color(col.r, col.g, col.b, a))
		ci.draw_rect(Rect2(w - bw, 0.0, bw, h), Color(col.r, col.g, col.b, a))
	# 四角更深的暗角（三角叠层）
	for corner in [[0.0, 0.0, 1.0, 1.0], [w, 0.0, -1.0, 1.0], [0.0, h, 1.0, -1.0], [w, h, -1.0, -1.0]]:
		var cx: float = float(corner[0])
		var cy: float = float(corner[1])
		var sx: float = float(corner[2])
		var sy: float = float(corner[3])
		for i in 5:
			var s: float = 1.0 - float(i) * 0.17
			var rw: float = 340.0 * s
			var rh: float = 260.0 * s
			var pts := PackedVector2Array([Vector2(cx, cy), Vector2(cx + sx * rw, cy), Vector2(cx, cy + sy * rh)])
			ci.draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.045 + float(i) * 0.022))
	# 底部酒红薄晕（烘托气氛）
	ci.draw_rect(Rect2(0.0, h - 36.0, w, 36.0), Color(0.30, 0.10, 0.10, 0.10))


# ————————————————————————————— 保留 _draw（背景由 Backdrop 子层负责，这里不绘制） —————————————————————————————

func _draw() -> void:
	pass
