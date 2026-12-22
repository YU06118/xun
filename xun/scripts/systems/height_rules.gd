class_name HeightRules
extends RefCounted
## 《醺》2.5D 高度分层（B 方案）纯逻辑核心。
## 不继承节点、不依赖场景树（DataTables 仅通过根节点查找）；headless 测试可直接调用。
## 坐标约定：逻辑坐标 (x, y) 仍是地图平面落点；z_height 为脚底离基准地面的高度（px）。
## 投影：screen_pos = (map_x, map_y - z_height)；层高 LAYER_HEIGHT=56，0/1/2 三层。

const LAYER_HEIGHT := 56.0
const MAX_LAYER := 2
const PLAYER_BODY_HEIGHT := 76.0     # 与 player.gd SPRITE_TARGET_HEIGHT 对齐
const NORMAL_BODY_HEIGHT := 64.0
const ELITE_BODY_HEIGHT := 76.0
const BOSS_BODY_HEIGHT := 110.0
const STEP_TOLERANCE := 8.0          # 支撑面查询允许的“上台阶”容差
const LAND_EPSILON := 1.0            # 下落穿越平台顶面的判定容差
const DEFAULT_GRAVITY := 1100.0      # 与 player.gd GRAVITY 一致；调用方传自身重力
const SHADOW_FADE_HEIGHT := 220.0
const SHADOW_MIN_SCALE := 0.45

const TAG_LEGACY_ALL := "legacy_all"
const TAG_GROUND_MELEE := "ground_melee"
const TAG_SLAM := "slam"
const TAG_LOW_SWEEP := "low_sweep"
const TAG_ANTI_AIR := "anti_air"
const TAG_AIR_ATTACK := "air_attack"

## 高度标签 -> 相对区间（相对攻击者当前 h；slam / anti_air 相对支撑面 support_h）。
const PROFILES: Dictionary = {
	TAG_GROUND_MELEE: {"rel_min": 0.0, "rel_max": 52.0},
	TAG_SLAM: {"rel_min": 0.0, "rel_max": 36.0},
	TAG_LOW_SWEEP: {"rel_min": 0.0, "rel_max": 88.0},
	TAG_ANTI_AIR: {"rel_min": 80.0, "rel_max": 180.0},
	TAG_AIR_ATTACK: {"rel_min": -36.0, "rel_max": 24.0},
}

## 以场地支撑面为基准的标签（其余标签以攻击者当前 z_height 为基准）。
const SUPPORT_RELATIVE_TAGS: Array = [TAG_SLAM, TAG_ANTI_AIR]


# ——————————————————————————————— 平台数据 ———————————————————————————————

## 把表行或平台字典标准化：{area_id, platform_id, scene, rect, layer, height, kind, one_way, visual, note}
## 接受已标准化（含 rect）的字典，或含 x/y/w/h/layer 的原始行；非法输入返回空字典。
static func normalize_platform(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var d: Dictionary = raw
	var rect_value: Variant = d.get("rect", null)
	var rect: Rect2
	if rect_value is Rect2:
		rect = rect_value as Rect2
	else:
		var x: float = _to_float(d.get("x", 0.0), 0.0)
		var y: float = _to_float(d.get("y", 0.0), 0.0)
		var w: float = _to_float(d.get("w", 0.0), 0.0)
		var h: float = _to_float(d.get("h", 0.0), 0.0)
		if w <= 0.0 or h <= 0.0:
			return {}
		rect = Rect2(x, y, w, h)
	var layer: int = clampi(int(_to_float(d.get("layer", 0), 0.0)), 0, MAX_LAYER)
	var top: float = layer * LAYER_HEIGHT
	if d.has("height") and d["height"] != null and str(d["height"]) != "":
		top = _to_float(d["height"], top)
	var one_way_raw: Variant = d.get("one_way", 1)
	var one_way: bool = true
	if one_way_raw is String:
		one_way = str(one_way_raw).strip_edges() != "0" and str(one_way_raw).strip_edges().to_lower() != "false"
	else:
		one_way = int(_to_float(one_way_raw, 1.0)) != 0
	return {
		"area_id": str(d.get("area_id", "")),
		"platform_id": str(d.get("platform_id", "")),
		"scene": str(d.get("scene", "")),
		"rect": rect,
		"layer": layer,
		"height": top,
		"kind": str(d.get("kind", "")),
		"one_way": one_way,
		"visual": str(d.get("visual", "")),
		"note": str(d.get("note", "")),
	}


## 当前支撑高度：脚下所有平台中，顶面不高于 current_h + STEP_TOLERANCE 的最高顶面；没有则 0。
static func support_height_at(platforms: Array, pos: Vector2, current_h: float) -> float:
	var best: float = 0.0
	for raw in platforms:
		var plat: Dictionary = normalize_platform(raw)
		if plat.is_empty():
			continue
		var rect: Rect2 = plat["rect"] as Rect2
		if not rect.has_point(pos):
			continue
		var top: float = float(plat["height"])
		if top <= current_h + STEP_TOLERANCE and top > best:
			best = top
	return best


## 返回位于 pos 且层数为 layer 的平台（没有返回空字典）。
static func get_platform_at(platforms: Array, pos: Vector2, layer: int) -> Dictionary:
	for raw in platforms:
		var plat: Dictionary = normalize_platform(raw)
		if plat.is_empty():
			continue
		if int(plat["layer"]) != layer:
			continue
		if (plat["rect"] as Rect2).has_point(pos):
			return plat
	return {}


## 垂直积分：单向平台模型。
## - 先按 vz -= gravity*delta、z += vz*delta 积分；
## - 仅下落（new_vz <= 0）时，若从平台顶面之上穿越顶面，则落在该顶面（多个候选取最高）；
## - 否则 z <= 0 落到基准地面 0；
## - 上升阶段可穿过平台底面，不阻挡跳跃。
## 返回 {z_height, vz, support, landed, platform_id}。
static func resolve_vertical(pos: Vector2, z_height: float, vz: float, delta: float, platforms: Array,
		gravity: float = DEFAULT_GRAVITY) -> Dictionary:
	var safe_delta: float = maxf(delta, 0.0)
	var new_vz: float = vz - gravity * safe_delta
	var new_z: float = z_height + new_vz * safe_delta
	var prev_z: float = z_height
	var landed: bool = false
	var land_h: float = 0.0
	var land_id: String = ""
	if new_vz <= 0.0 and safe_delta > 0.0:
		var best_top: float = -1.0
		for raw in platforms:
			var plat: Dictionary = normalize_platform(raw)
			if plat.is_empty():
				continue
			if not bool(plat["one_way"]):
				continue
			if not (plat["rect"] as Rect2).has_point(pos):
				continue
			var top: float = float(plat["height"])
			if top > 0.0 and top <= prev_z + LAND_EPSILON and new_z <= top and top > best_top:
				best_top = top
				land_id = str(plat["platform_id"])
		if best_top >= 0.0:
			landed = true
			land_h = best_top
			new_z = best_top
			new_vz = 0.0
		elif new_z <= 0.0:
			landed = true
			land_h = 0.0
			new_z = 0.0
			new_vz = 0.0
			land_id = ""
	var support: float = land_h if landed else support_height_at(platforms, pos, maxf(prev_z, new_z) + STEP_TOLERANCE)
	return {
		"z_height": new_z,
		"vz": new_vz,
		"support": support,
		"landed": landed,
		"platform_id": land_id,
	}


# ——————————————————————————————— 高度带命中 ———————————————————————————————

## 解析标签或配置行 -> {height_tag, rel_min, rel_max}；空值/未知标签回落 legacy_all。
static func resolve_profile(profile: Variant) -> Dictionary:
	var tag: String = ""
	var rel_min_raw: Variant = null
	var rel_max_raw: Variant = null
	if profile is String:
		tag = (profile as String).strip_edges()
	elif profile is Dictionary:
		var d: Dictionary = profile
		tag = str(d.get("height_tag", d.get("tag", ""))).strip_edges()
		rel_min_raw = d.get("rel_min", null)
		rel_max_raw = d.get("rel_max", null)
	if tag == "":
		tag = TAG_LEGACY_ALL
	if tag == TAG_LEGACY_ALL:
		return {"height_tag": TAG_LEGACY_ALL, "rel_min": null, "rel_max": null}
	var has_rel: bool = _is_number(rel_min_raw) and _is_number(rel_max_raw)
	if not has_rel and not PROFILES.has(tag):
		return {"height_tag": TAG_LEGACY_ALL, "rel_min": null, "rel_max": null}
	var rel_min: float
	var rel_max: float
	if has_rel:
		rel_min = _to_float(rel_min_raw, 0.0)
		rel_max = _to_float(rel_max_raw, 0.0)
	else:
		var def: Dictionary = PROFILES[tag]
		rel_min = float(def["rel_min"])
		rel_max = float(def["rel_max"])
	if rel_max < rel_min:
		var tmp: float = rel_min
		rel_min = rel_max
		rel_max = tmp
	return {"height_tag": tag, "rel_min": rel_min, "rel_max": rel_max}


## 该标签是否以场地支撑面为基准（砸地 / 对空）。调用方据此传入 support_h 而非攻击者 z_height。
static func is_support_relative(profile: Variant) -> bool:
	if profile is String:
		return SUPPORT_RELATIVE_TAGS.has((profile as String).strip_edges())
	if profile is Dictionary:
		return SUPPORT_RELATIVE_TAGS.has(str((profile as Dictionary).get("height_tag", "")).strip_edges())
	return false


## 高度带重叠判定：目标身体 [target_z, target_z + target_body_h] 与攻击带 [origin + rel_min, origin + rel_max] 是否相交。
## attack_origin_h：普通标签传攻击者当前 z_height；slam / anti_air 传支撑面 support_h。
## legacy_all 直接返回 true。
static func height_band_ok(attack_origin_h: float, profile: Variant, target_z: float, target_body_h: float) -> bool:
	var resolved: Dictionary = resolve_profile(profile)
	if str(resolved["height_tag"]) == TAG_LEGACY_ALL:
		return true
	var rel_min: float = float(resolved.get("rel_min", 0.0))
	var rel_max: float = float(resolved.get("rel_max", 0.0))
	var band_lo: float = attack_origin_h + rel_min
	var band_hi: float = attack_origin_h + rel_max
	var body_h: float = maxf(0.0, target_body_h)
	var target_lo: float = target_z
	var target_hi: float = target_z + body_h
	return band_lo <= target_hi and target_lo <= band_hi


## 普通怪 / 精英 / Boss 的默认身体高度。
static func body_height_for_kind(kind: String) -> float:
	match kind:
		"boss":
			return BOSS_BODY_HEIGHT
		"elite":
			return ELITE_BODY_HEIGHT
		_:
			return NORMAL_BODY_HEIGHT


# ——————————————————————————————— 视觉投影 ———————————————————————————————

## 逻辑脚底坐标 -> 屏幕/绘制坐标：s_y = map_y - z_height。
static func project_visual(foot: Vector2, z_height: float) -> Vector2:
	return Vector2(foot.x, foot.y - z_height)


## 影子缩放：离支撑面越高越小，下限 0.45。
static func shadow_scale(z_height: float, support_h: float) -> float:
	var diff: float = maxf(0.0, z_height - support_h)
	return clampf(1.0 - diff / SHADOW_FADE_HEIGHT, SHADOW_MIN_SCALE, 1.0)


# ——————————————————————————————— 数据表读取 ———————————————————————————————

static func _data_tables() -> Node:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	if loop == null or loop.root == null:
		return null
	return loop.root.get_node_or_null("DataTables")


## 从 DataTables 的 platforms 表按 area_id / scene 过滤并标准化；失败返回 [] 并 push_warning。
static func load_area_platforms(area_id: String, scene: String = "world") -> Array:
	var out: Array = []
	var dt: Node = _data_tables()
	if dt == null or not dt.has_method("get_table"):
		push_warning("[HeightRules] DataTables 不可用，platforms 表按空处理")
		return out
	var rows: Array = dt.call("get_table", "platforms")
	if rows.is_empty():
		push_warning("[HeightRules] platforms 表缺失或为空（area=%s, scene=%s）" % [area_id, scene])
		return out
	for raw in rows:
		if not (raw is Dictionary):
			continue
		var d: Dictionary = raw
		if str(d.get("area_id", "")).strip_edges() != area_id:
			continue
		if scene != "" and str(d.get("scene", "")).strip_edges() != scene:
			continue
		var plat: Dictionary = normalize_platform(d)
		if plat.is_empty():
			continue
		out.append(plat)
	return out


## 按 move_id 查 height_moves 表 -> {height_tag, rel_min, rel_max}；查不到回落 legacy_all。
static func move_profile(move_id: String) -> Dictionary:
	var mid: String = move_id.strip_edges()
	if mid == "":
		return {"height_tag": TAG_LEGACY_ALL, "rel_min": null, "rel_max": null}
	var dt: Node = _data_tables()
	if dt == null or not dt.has_method("get_table"):
		return {"height_tag": TAG_LEGACY_ALL, "rel_min": null, "rel_max": null}
	for raw in dt.call("get_table", "height_moves"):
		if not (raw is Dictionary):
			continue
		var d: Dictionary = raw
		if str(d.get("move_id", "")).strip_edges() != mid:
			continue
		var tag: String = str(d.get("height_tag", "")).strip_edges()
		if tag == "":
			return {"height_tag": TAG_LEGACY_ALL, "rel_min": null, "rel_max": null}
		return resolve_profile({
			"height_tag": tag,
			"rel_min": d.get("rel_min", null),
			"rel_max": d.get("rel_max", null),
		})
	return {"height_tag": TAG_LEGACY_ALL, "rel_min": null, "rel_max": null}


# ——————————————————————————————— 小工具 ———————————————————————————————

static func _is_number(v: Variant) -> bool:
	if v is int or v is float:
		return true
	if v is String and (v as String).strip_edges() != "" and (v as String).strip_edges().is_valid_float():
		return true
	return false


static func _to_float(v: Variant, fallback: float = 0.0) -> float:
	if v is int or v is float:
		return float(v)
	if v is String and (v as String).strip_edges().is_valid_float():
		return float((v as String).strip_edges())
	return fallback