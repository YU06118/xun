class_name BattleEnemy
extends Node2D
## 战斗敌人节点（契约 4.3）：直线追击 + 间隔攻击 + 受击/血条/阶段，全部程序化绘制。
## 说明：不依赖物理碰撞；由 BattleManager 创建、配置并连接信号。

signal died(enemy)
signal attack_landed(enemy)
signal phase_changed(enemy, phase)

var enemy_id: String = ""
var display_name: String = "敌人"
var kind: String = "normal"          # normal / elite / boss
var level: int = 1
var max_hp: int = 100
var hp: int = 100
var attack: int = 10
var defense: int = 0
var speed: float = 90.0
var attack_range: float = 62.0
var attack_cooldown: float = 1.8
var exp_reward: int = 0
var drop_money: int = 0
var is_boss: bool = false
var phase: int = 1
var phase2_pct: float = 66.0
var phase3_pct: float = 33.0
var weak_wine: String = ""
var body_radius: float = 24.0
var body_color: Color = Color("#7A8A6A")

var target: Node2D = null
var bounds: Rect2 = Rect2(0, 0, 1600, 900)
var active: bool = true
var dead: bool = false

var _hp_bar_timer: float = 0.0
var _hit_flash: float = 0.0
var _attack_timer: float = 0.0
var _windup_timer: float = -1.0
var _attack_anim: float = 0.0
var _knockback: Vector2 = Vector2.ZERO
var _walk_phase: float = 0.0
var _facing: float = -1.0


func configure(data: Dictionary) -> void:
	enemy_id = str(data.get("id", ""))
	var row_name: String = str(data.get("name", ""))
	display_name = row_name if row_name != "" else (enemy_id if enemy_id != "" else "敌人")
	kind = str(data.get("kind", "normal"))
	if kind == "":
		kind = "normal"
	is_boss = kind == "boss"
	level = maxi(1, int(data.get("level", 1)))
	max_hp = maxi(1, int(data.get("max_hp", 100)))
	hp = max_hp
	attack = maxi(1, int(data.get("attack", 10)))
	defense = maxi(0, int(data.get("defense", 0)))
	speed = maxf(0.0, float(data.get("speed", 90.0)))
	attack_range = maxf(20.0, float(data.get("attack_range", 62.0)))
	attack_cooldown = maxf(0.2, float(data.get("attack_cooldown", 1.8)))
	exp_reward = maxi(0, int(data.get("exp", 0)))
	drop_money = maxi(0, int(data.get("money", 0)))
	weak_wine = str(data.get("weak_wine", ""))
	if is_boss:
		body_radius = 44.0
		# 阶段阈值（百分比，例如 66 / 33）
		phase2_pct = clampf(float(data.get("phase2_pct", 66.0)), 1.0, 99.0)
		phase3_pct = clampf(float(data.get("phase3_pct", 33.0)), 0.0, 98.0)
		if phase3_pct >= phase2_pct:
			phase3_pct = phase2_pct * 0.5
	elif kind == "elite":
		body_radius = 28.0
	else:
		body_radius = 21.0
	body_color = _pick_color()
	phase = 1
	dead = false
	active = true


func _pick_color() -> Color:
	var key: String = enemy_id.to_lower()
	if key.contains("scarecrow"):
		return Color("#B89B6A")      # 田埂假人：稻草黄
	if key.contains("lotus"):
		return Color("#5C8A8A")      # 糟池藕鬼：青灰
	if key.contains("skinchanger"):
		return Color("#7A5C8A")      # 借皮客：紫
	if key.contains("crier"):
		return Color("#8A8A8A")      # 哭丧傀：灰白
	if key.contains("straw_king"):
		return Color("#A0522D")      # 稻草大王：赭红
	if is_boss:
		return Color("#8C2F32")      # Boss：酒红
	if kind == "elite":
		return Color("#B05A3C")
	return Color("#7A8A6A")


func _process(delta: float) -> void:
	if not active or dead:
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if _hp_bar_timer > 0.0:
		_hp_bar_timer = maxf(0.0, _hp_bar_timer - delta)
	if _attack_anim > 0.0:
		_attack_anim = maxf(0.0, _attack_anim - delta)
	# 受击击退惯性
	if _knockback.length() > 1.0:
		position += _knockback * delta
		_knockback = _knockback.move_toward(Vector2.ZERO, 1200.0 * delta)
		_clamp_to_bounds()
	# 攻击前摇（Boss 与小怪都有短暂的挥击预警）
	if _windup_timer >= 0.0:
		_windup_timer -= delta
		if _windup_timer <= 0.0:
			_windup_timer = -1.0
			_attack_timer = attack_cooldown
			attack_landed.emit(self)
		queue_redraw()
		return
	if target == null or not is_instance_valid(target) or not _target_alive():
		queue_redraw()
		return
	var to_target: Vector2 = target.global_position - global_position
	var dist: float = to_target.length()
	if absf(to_target.x) > 4.0:
		_facing = signf(to_target.x)
	if dist > attack_range * 0.72:
		var dir: Vector2 = to_target / maxf(dist, 0.001)
		position += dir * speed * delta
		_walk_phase += delta * 8.0
		_clamp_to_bounds()
		to_target = target.global_position - global_position
		dist = to_target.length()
	# 进入攻击距离且冷却完毕：起手（停步 0.28 秒后判定命中）
	if dist <= attack_range and _attack_timer <= 0.0:
		_windup_timer = 0.28
		_attack_anim = 0.4
	queue_redraw()


func _target_alive() -> bool:
	if target == null:
		return false
	if target.has_method("is_dead"):
		return not bool(target.is_dead())
	var maybe_hp: Variant = target.get("hp")
	if maybe_hp != null:
		return int(maybe_hp) > 0
	return true


func _clamp_to_bounds() -> void:
	position.x = clampf(position.x, bounds.position.x + body_radius, bounds.end.x - body_radius)
	position.y = clampf(position.y, bounds.position.y + body_radius, bounds.end.y - body_radius)


## 受到伤害；返回实际扣除的血量。暴击/减伤由 BattleManager 计算后传入最终值。
func take_damage(amount: int, from_position: Vector2 = Vector2.ZERO) -> int:
	if dead or not active:
		return 0
	var dmg: int = maxi(1, amount)
	hp = maxi(0, hp - dmg)
	_hp_bar_timer = 3.0
	_hit_flash = 0.14
	var away: Vector2 = global_position - from_position
	if away.length() > 0.001:
		var force: float = 120.0 if is_boss else 380.0
		_knockback += away.normalized() * force
	if is_boss and hp > 0:
		_update_phase()
	queue_redraw()
	if hp <= 0:
		dead = true
		active = false
		died.emit(self)
	return dmg


func _update_phase() -> void:
	if not is_boss or max_hp <= 0:
		return
	var pct: float = float(hp) / float(max_hp) * 100.0
	while phase < 3:
		var threshold: float = phase2_pct if phase == 1 else phase3_pct
		if pct <= threshold:
			phase += 1
			phase_changed.emit(self, phase)
		else:
			break


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var r: float = body_radius
	# 脚下阴影
	draw_set_transform(Vector2(0.0, r * 0.95), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, r * 1.05, Color(0.0, 0.0, 0.0, 0.45))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if dead:
		return
	var base: Color = body_color
	if _hit_flash > 0.0:
		base = base.lerp(Color(1.0, 1.0, 1.0), 0.78)
	match kind:
		"boss":
			draw_circle(Vector2.ZERO, r, Color("#2A1416"))
			draw_circle(Vector2.ZERO, r * 0.92, base)
			draw_arc(Vector2.ZERO, r + 5.0, 0.0, TAU, 48, Color("#B08D57"), 4.0)
			var horn_l := PackedVector2Array([Vector2(-r * 0.55, -r * 0.72), Vector2(-r * 0.88, -r * 1.45), Vector2(-r * 0.2, -r * 1.05)])
			draw_colored_polygon(horn_l, Color("#B08D57"))
			var horn_r := PackedVector2Array([Vector2(r * 0.55, -r * 0.72), Vector2(r * 0.88, -r * 1.45), Vector2(r * 0.2, -r * 1.05)])
			draw_colored_polygon(horn_r, Color("#B08D57"))
		"elite":
			draw_circle(Vector2.ZERO, r, base.darkened(0.28))
			draw_circle(Vector2.ZERO, r * 0.82, base)
			var crown := PackedVector2Array([
				Vector2(-r * 0.72, -r * 0.66), Vector2(-r * 0.78, -r * 1.35), Vector2(-r * 0.26, -r * 0.96),
				Vector2(0.0, -r * 1.48), Vector2(r * 0.26, -r * 0.96), Vector2(r * 0.78, -r * 1.35),
				Vector2(r * 0.72, -r * 0.66),
			])
			draw_colored_polygon(crown, Color("#D9A441"))
		_:
			draw_circle(Vector2.ZERO, r, base.darkened(0.22))
			draw_circle(Vector2.ZERO, r * 0.84, base)
	# 眼睛（随朝向微移）
	var eye_dx: float = _facing * r * 0.08
	draw_circle(Vector2(-r * 0.28 + eye_dx, -r * 0.14), r * 0.13, Color("#141414"))
	draw_circle(Vector2(r * 0.28 + eye_dx, -r * 0.14), r * 0.13, Color("#141414"))
	# 攻击前摇预警环
	if _windup_timer >= 0.0:
		var pulse: float = 0.5 + 0.5 * sin(_walk_phase * 3.0 + _windup_timer * 20.0)
		draw_arc(Vector2.ZERO, r + 9.0 + pulse * 5.0, 0.0, TAU, 40, Color(0.93, 0.76, 0.28, 0.9), 3.0)
	# 名字
	var title: String = display_name
	if is_boss:
		title += "（%s）" % ["一阶段", "二阶段", "三阶段"][clampi(phase - 1, 0, 2)]
	var name_size: int = 16 if is_boss else 10
	var name_color: Color = Color("#F2C14E") if is_boss else Color("#E8E4D8")
	var name_w: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	var name_pos: Vector2 = Vector2(-name_w * 0.5, -(r + 26.0))
	draw_string_outline(font, name_pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, 4, Color(0.0, 0.0, 0.0, 0.85))
	draw_string(font, name_pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, name_color)
	# 血条（受击后显示；Boss 常显）
	if (is_boss or _hp_bar_timer > 0.0) and max_hp > 0:
		var bar_w: float = 80.0 if is_boss else (44.0 if kind == "elite" else 34.0)
		var bar_h: float = 6.0 if is_boss else 4.0
		var bar_pos: Vector2 = Vector2(-bar_w * 0.5, -(r + 18.0))
		draw_rect(Rect2(bar_pos - Vector2(1.0, 1.0), Vector2(bar_w + 2.0, bar_h + 2.0)), Color(0.05, 0.05, 0.05, 0.9))
		var ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
		var fill_col: Color = Color("#E05555") if is_boss else (Color("#D9A441") if kind == "elite" else Color("#B84A4A"))
		draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), fill_col)
