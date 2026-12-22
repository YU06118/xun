extends RefCounted
## 《醺》P1 第一章敌人 / Boss 高清像素绘制（无 class_name，由 battle_enemy_painter.gd preload）。
## 只在 HdPixel.is_enabled() 为真时生效；开关关闭或未出图 id 一律回退旧程序化绘制。
## 动画清单：data/art/pixel_animations.json（enemy.* / boss.* 键）。
## 不改命中距离、AI、攻击循环、数值与 CSV；阶段二/三复用帧，阶段气场与裂纹由本绘制侧叠加，不整体缩放。

const HdPixel := preload("res://scripts/systems/hd_pixel.gd")

const ANIM_PATH := "res://data/art/pixel_animations.json"

static var _anims: Dictionary = {}
static var _tex: Dictionary = {}
static var _loaded: bool = false

## art_key → enemy id 兜底映射（未出图 id 按类别回退到本路线同类占位）。
const KEY_FALLBACK := {
	"scarecrow": "m1_1",
	"lotus": "m1_2",
	"skinchanger": "m1_3",
	"crier": "m1_4",
	"straw_king": "m1_5",
}


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var f := FileAccess.open(ANIM_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_anims = parsed.get("animations", {})


static func _texture(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	if t == null:
		# 未导入资源兜底：直接读盘生成 ImageTexture（与 battle_enemy.gd 同一套回退）。
		var abs := ProjectSettings.globalize_path(path.replace("res://", ""))
		var img := Image.new()
		if img.load(abs) == OK:
			t = ImageTexture.create_from_image(img)
	_tex[path] = t
	return t


static func _anim_id(enemy_id: String, key: String, is_boss: bool, phase: int, act: String) -> String:
	_ensure()
	if is_boss:
		if phase > 1:
			var pid := "boss.b1.phase%d.%s" % [phase, act]
			if _anims.has(pid):
				return pid
		var base := "boss.b1.%s" % act
		return base if _anims.has(base) else ""
	var eid := enemy_id
	if eid == "":
		eid = KEY_FALLBACK.get(key, "")
	if eid == "":
		return ""
	var id := "enemy.%s.%s" % [eid, act]
	if _anims.has(id):
		return id
	# 精英怪（如 m1_5 稻草大王）用 elite.* 前缀，尺寸档位 160×160，不占用 enemy.* 的 64×96 校验口径
	var elite_id := "elite.%s.%s" % [eid, act]
	return elite_id if _anims.has(elite_id) else ""


## 绘制入口；返回 true 表示已出图绘制，false 表示回退旧绘制。
## 参数对齐 battle_enemy_painter.draw_enemy；attack=攻击动作剩余时间，hit_flash=受击闪白。
static func draw_enemy(ci: CanvasItem, enemy_id: String, key: String, r: float, is_boss: bool,
		kind: String, phase: int, walk: float, windup: float, flash: float, time: float,
		facing: float, bob: float, attack: float, hit_flash: float) -> bool:
	if not HdPixel.is_enabled():
		return false
	_ensure()

	var act := "idle"
	if windup >= 0.0:
		act = "windup"
	elif attack > 0.0:
		act = "attack"
	elif hit_flash > 0.0:
		act = "hit"
	elif absf(walk) > 0.1:
		act = "walk"

	var eid := _anim_id(enemy_id, key, is_boss, phase, act)
	if eid == "":
		eid = _anim_id(enemy_id, key, is_boss, phase, "idle")
	if eid == "":
		return false
	var entry: Dictionary = _anims[eid]
	var atlas: String = entry.get("atlas", "")
	if atlas == "":
		return false
	var tex := _texture(atlas)
	if tex == null:
		return false

	var fw: int = int(entry["frame_size"][0])
	var fh: int = int(entry["frame_size"][1])
	var frames: Array = entry.get("frames", [])
	if frames.is_empty():
		return false
	var fps: float = float(entry.get("fps", 6))
	var loop: bool = bool(entry.get("loop", true))
	var idx := 0
	if loop:
		idx = int(time * fps) % frames.size()
	else:
		idx = frames.size() - 1
	var rect: Array = frames[idx]
	var src := Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))

	# 脚底锚点：局部坐标原点在敌人节点中心，脚底在 y = r*0.95（与旧绘制一致）。
	var foot_y := r * 0.95 - bob
	var dst := Rect2(Vector2(-fw / 2.0, foot_y - fh), Vector2(fw, fh))

	var tint := Color.WHITE
	if flash > 0.0:
		tint = Color.WHITE.lerp(Color(1.9, 1.75, 1.65), clampf(flash, 0.0, 1.0))
	if is_boss:
		# 阶段二/三：叠红气场与偏色，不整体缩放。
		if phase == 2:
			tint = tint.lerp(Color(1.25, 0.8, 0.8), 0.3)
		elif phase >= 3:
			tint = tint.lerp(Color(1.3, 0.9, 0.7), 0.5)
		var aura := Color(0.8, 0.25, 0.25, 0.12 if phase == 2 else 0.2)
		ci.draw_ellipse(Vector2(0.0, foot_y - fh * 0.5), fw * 0.7, fh * 0.55, aura)

	var flip_h := facing < 0.0
	ci.draw_texture_rect_region(tex, dst, src, tint, false, flip_h)
	return true
