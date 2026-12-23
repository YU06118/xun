class_name XunAtmosphere
extends CanvasLayer
## 《醺》氛围与后处理总成（视觉契约 4.5）。
##   1) 全屏 canvas_item 着色器 pass（layer 4，位于世界(2D)之上、HUD(5)之下）：
##      暗角 / 轻颗粒 / 宣纸纹 / 醉意（酒红重影+边缘模糊+双通道错位+酒色暖调+呼吸波动）/
##      报应暗记红边脉冲（RuleManager.has_retribution()）/ 低血量红晕（GameState.hp）。
##   2) 屏幕空间环境粒子（XunAmbientParticles）：浮尘 / 萤光 / 落叶 / 薄雾 / 斜射光。
## 不拦截任何鼠标输入；headless 下无报错；--script 模式下通过 /root 节点名访问单例。
##
## 接入（由 lead 在 main.gd 中）：
##   _fx = load("res://scripts/fx/atmosphere.gd").new()
##   _fx.name = "Atmosphere"
##   add_child(_fx)                     # 必须在世界/战斗之后、HUD 之前 add_child（或依赖 layer=4 排序）
##   _fx.call("set_mode", "menu")       # 状态切换时同步（menu/world/battle/panel/pause/dialogue）

const SHADER_PATH := "res://assets/shaders/atmosphere.gdshader"
const AMBIENT_SCRIPT_PATH := "res://scripts/fx/ambient_particles.gd"
const LAYER := 4

## 每种模式：后处理醉意系数、报应系数、低血量系数、失魂灰屏系数、环境粒子目标强度
const MODE_TABLE := {
	"menu": {"intox": 0.35, "retrib": 0.45, "low_hp": 0.0, "soul": 0.35, "ambient": 0.42},
	"world": {"intox": 1.0, "retrib": 1.0, "low_hp": 1.0, "soul": 1.0, "ambient": 1.0},
	"battle": {"intox": 1.0, "retrib": 1.0, "low_hp": 1.0, "soul": 1.0, "ambient": 0.85},
	"panel": {"intox": 0.30, "retrib": 0.55, "low_hp": 0.35, "soul": 0.55, "ambient": 0.20},
	"pause": {"intox": 0.25, "retrib": 0.45, "low_hp": 0.25, "soul": 0.45, "ambient": 0.22},
	"dialogue": {"intox": 0.55, "retrib": 0.65, "low_hp": 0.45, "soul": 0.65, "ambient": 0.45},
}

const VIGNETTE_STRENGTH := 0.38
## 颗粒/宣纸纹克制值：全屏噪点大幅压低，材质噪点只保留在地块图集内；中/高画质沿用此常量，低画质归零。
const GRAIN_STRENGTH := 0.005
const PAPER_STRENGTH := 0.004
const EXPOSURE := 1.0
## 五档基础滤镜强度（M3-3）：清醒 0 / 微醺 微暖 / 半醉 轻影 / 大醉 明显 / 醉生 满幅
const TIER_BASE_INTOX: Dictionary = {
	"sober": 0.0,
	"tipsy": 0.18,
	"half": 0.42,
	"drunk": 0.68,
	"comatose": 1.0,
}
## 画质三档参数（M7；沿用现有 atmosphere shader，仅参数/开关差异，不新增美术）
## ambient：环境粒子目标强度系数；grain/paper：颗粒/宣纸纹强度；post_scale：后处理醉意/报应/低血/失魂整体系数
const QUALITY_TABLE := {
	"low": {"ambient": 0.0, "grain": 0.0, "paper": 0.0, "post_scale": 0.55},
	"medium": {"ambient": 0.85, "grain": GRAIN_STRENGTH, "paper": PAPER_STRENGTH, "post_scale": 1.0},
	"high": {"ambient": 1.0, "grain": GRAIN_STRENGTH, "paper": PAPER_STRENGTH, "post_scale": 1.0},
}
## 边缘提示上限：滤镜系数拉到最低（0%）时仍保留的轻微暖边/暗角强度
const EDGE_HINT_MAX := 0.12
## 低血量阈值：hp/max_hp 低于 HIGH 开始泛红，低于 LOW 达到最大
const LOW_HP_HIGH := 0.34
const LOW_HP_LOW := 0.12
const LOW_HP_MAX := 0.75
## 各滤镜系数平滑逼近速度（手感参数，抽常量不在逐帧逻辑写死）
const APPROACH_INTOX := 2.6
const APPROACH_RETRIB := 4.5
const APPROACH_LOW_HP := 3.2
## 失魂灰屏：比报应红边稍慢，过渡更沉
const APPROACH_SOUL := 2.8
const APPROACH_AMBIENT := 3.0
const APPROACH_EDGE := 2.6

var _mode: String = "menu"
var _ambient_enabled: bool = true
var _post_enabled: bool = true
var _built: bool = false
var _post_rect: ColorRect = null
var _backbuffer: BackBufferCopy = null
var _particles: Control = null
var _material: ShaderMaterial = null
var _shader_ok: bool = false

# 平滑后的显示值
var _intox_shown: float = 0.0
var _retrib_shown: float = 0.0
var _low_hp_shown: float = 0.0
var _soul_shown: float = 0.0
var _ambient_shown: float = 0.0
var _edge_shown: float = 0.0
# 滤镜强度系数（0–1，读自 GameState.settings；默认 1.0）与当前档位基础强度
var _filter_scale: float = 1.0
var _filter_base: float = 0.0
## 画质档（读自 GameState.settings.quality_tier；缺省 medium）
var _quality_tier: String = "medium"

# 单例缓存（--script 下 autoload 不以全局名注册，统一用 root.get_node_or_null）
var _gs: Node = null
var _rm: Node = null
var _gm: Node = null
var _time: float = 0.0
## 诊断用：最近一次读取到的原始值
var _raw_intox: float = 0.0
var _raw_retrib: bool = false
var _raw_soul_loss: bool = false
var _raw_frenzy: bool = false
var _raw_hp_ratio: float = 1.0


func _init() -> void:
	# 在构造期就确定层级，避免任何时刻读到默认 layer=1（世界之上、HUD(5) 之下）
	layer = LAYER


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	set_process(true)
	# 立即应用一次当前模式，避免首帧闪回默认档
	_apply_mode_targets(0.0)


func _build() -> void:
	if _built:
		return
	_built = true
	_gs = get_node_or_null("/root/GameState")
	_rm = get_node_or_null("/root/RuleManager")
	_gm = get_node_or_null("/root/GhostManager")

	# 后备缓冲：保证 hint_screen_texture 读到下层（世界/战斗）已绘制画面
	_backbuffer = BackBufferCopy.new()
	_backbuffer.name = "BackBuffer"
	_backbuffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_backbuffer)

	_post_rect = ColorRect.new()
	_post_rect.name = "PostRect"
	_post_rect.color = Color(1, 1, 1, 1)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post_rect.focus_mode = Control.FOCUS_NONE
	add_child(_post_rect)

	_shader_ok = false
	if ResourceLoader.exists(SHADER_PATH):
		var shader: Shader = load(SHADER_PATH) as Shader
		if shader != null:
			_material = ShaderMaterial.new()
			_material.shader = shader
			_post_rect.material = _material
			_shader_ok = true
	if _shader_ok:
		_material.set_shader_parameter("vignette_strength", VIGNETTE_STRENGTH)
		_material.set_shader_parameter("grain_strength", GRAIN_STRENGTH)
		_material.set_shader_parameter("paper_strength", PAPER_STRENGTH)
		_material.set_shader_parameter("exposure", EXPOSURE)
		_material.set_shader_parameter("intox_strength", 0.0)
		_material.set_shader_parameter("edge_strength", 0.0)
		_material.set_shader_parameter("retribution_strength", 0.0)
		_material.set_shader_parameter("low_hp_strength", 0.0)
		_material.set_shader_parameter("soul_loss_strength", 0.0)
	else:
		# 着色器不可用时退化为透明空节点，不影响游戏与输入
		_post_rect.color = Color(0, 0, 0, 0)
		_post_rect.visible = false

	# 环境粒子（自绘；不依赖贴图）
	_particles = null
	if ResourceLoader.exists(AMBIENT_SCRIPT_PATH):
		var script: Script = load(AMBIENT_SCRIPT_PATH) as Script
		if script != null:
			var inst: Variant = script.new()
			if inst is Control:
				_particles = inst as Control
				_particles.name = "AmbientParticles"
				_particles.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_particles.process_mode = Node.PROCESS_MODE_ALWAYS
				_particles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				add_child(_particles)


# ============================================================ 公开接口

## 切换氛围模式："menu" / "world" / "battle" / "panel" / "pause"（亦接受 "dialogue"）。
## 未知模式按 "world" 处理。重复调用同一模式为幂等。
func set_mode(mode: String) -> void:
	var key: String = mode.to_lower()
	if not MODE_TABLE.has(key):
		key = "world"
	_mode = key
	if _particles != null and _particles.has_method("set_mode"):
		_particles.call("set_mode", _mode)
	_apply_mode_targets(0.0)


## 开关环境粒子（不影响后处理）。关闭时粒子平滑淡出。
func set_ambient_enabled(enabled: bool) -> void:
	_ambient_enabled = enabled


func is_ambient_enabled() -> bool:
	return _ambient_enabled


func get_mode() -> String:
	return _mode


## 可选：整体关闭/开启后处理（调试或低配画质）。默认开启。
func set_postprocess_enabled(enabled: bool) -> void:
	_post_enabled = enabled
	if _post_rect != null:
		_post_rect.visible = enabled and _shader_ok


func is_postprocess_enabled() -> bool:
	return _post_enabled and _shader_ok


## 供测试与调试读取的当前状态快照（显示值，平滑后）。
func get_state_snapshot() -> Dictionary:
	return {
		"mode": _mode,
		"ambient_enabled": _ambient_enabled,
		"post_enabled": is_postprocess_enabled(),
		"intox": _intox_shown,
		"retribution": _retrib_shown,
		"low_hp": _low_hp_shown,
		"soul_loss": _soul_shown,
		"ambient": _ambient_shown,
		"edge": _edge_shown,
		"filter_scale": _filter_scale,
		"filter_base": _filter_base,
		"raw_intox": _raw_intox,
		"raw_retribution": _raw_retrib,
		"raw_soul_loss": _raw_soul_loss,
		"raw_frenzy": _raw_frenzy,
		"raw_hp_ratio": _raw_hp_ratio,
	}


## 立即读取单例并刷新显示值（测试用；正常由 _process 驱动）。
func refresh_now() -> void:
	_read_singletons()
	_intox_shown = _target_intox()
	_retrib_shown = _target_retrib()
	_low_hp_shown = _target_low_hp()
	_soul_shown = _target_soul()
	_ambient_shown = _target_ambient()
	_edge_shown = _target_edge()
	_push_shader_values()
	if _particles != null and _particles.has_method("set_intensity"):
		_particles.call("set_intensity", _ambient_shown)


# ============================================================ 逐帧驱动

func _process(delta: float) -> void:
	_time += delta
	if _gs == null or not is_instance_valid(_gs):
		_gs = get_node_or_null("/root/GameState")
	if _rm == null or not is_instance_valid(_rm):
		_rm = get_node_or_null("/root/RuleManager")
	if _gm == null or not is_instance_valid(_gm):
		_gm = get_node_or_null("/root/GhostManager")
	_read_singletons()

	# 醉意跟随（稍慢，配合酒意晕开）；报应/低血量跟随更快；失魂灰屏过渡更沉
	_intox_shown = _approach(_intox_shown, _target_intox(), delta, APPROACH_INTOX)
	_retrib_shown = _approach(_retrib_shown, _target_retrib(), delta, APPROACH_RETRIB)
	_low_hp_shown = _approach(_low_hp_shown, _target_low_hp(), delta, APPROACH_LOW_HP)
	_soul_shown = _approach(_soul_shown, _target_soul(), delta, APPROACH_SOUL)
	_ambient_shown = _approach(_ambient_shown, _target_ambient(), delta, APPROACH_AMBIENT)
	_edge_shown = _approach(_edge_shown, _target_edge(), delta, APPROACH_EDGE)

	_push_shader_values()
	if _particles != null and _particles.has_method("set_intensity"):
		_particles.call("set_intensity", _ambient_shown)


func _read_singletons() -> void:
	_raw_intox = 0.0
	_filter_scale = 1.0
	if _gs != null and is_instance_valid(_gs):
		_raw_intox = clampf(float(_gs.intox), 0.0, 100.0)
		var settings: Dictionary = _gs.settings
		_filter_scale = clampf(float(settings.get("intox_filter_scale", 1.0)), 0.0, 1.0)
		var qt := str(settings.get("quality_tier", "medium"))
		_quality_tier = qt if XunAtmosphere.QUALITY_TABLE.has(qt) else "medium"
		var max_hp: float = maxf(1.0, float(_gs.max_hp))
		var hp: float = clampf(float(_gs.hp), 0.0, max_hp)
		_raw_hp_ratio = hp / max_hp
	else:
		_raw_hp_ratio = 1.0
	_raw_retrib = false
	if _rm != null and is_instance_valid(_rm) and _rm.has_method("has_retribution"):
		_raw_retrib = bool(_rm.call("has_retribution"))
	var penalty: bool = false
	if _rm != null and is_instance_valid(_rm) and _rm.has_method("has_active_penalty"):
		penalty = bool(_rm.call("has_active_penalty"))
	_raw_frenzy = false
	if _gm != null and is_instance_valid(_gm) and _gm.has_method("is_in_frenzy"):
		_raw_frenzy = bool(_gm.call("is_in_frenzy"))
	# 失魂灰屏：旧版规则失魂态 + 祟醒失控态都触发（FB-018）
	_raw_soul_loss = penalty or _raw_frenzy


func _mode_value(key: String) -> float:
	var row: Dictionary = MODE_TABLE.get(_mode, MODE_TABLE["world"])
	return float(row.get(key, 1.0))


func _quality_row() -> Dictionary:
	return QUALITY_TABLE.get(_quality_tier, QUALITY_TABLE["medium"])


func _quality_post_scale() -> float:
	return float(_quality_row().get("post_scale", 1.0))


func get_quality_tier() -> String:
	return _quality_tier


func _tier_id() -> String:
	if _gs != null and is_instance_valid(_gs):
		var ids: Array = ["sober", "tipsy", "half", "drunk", "comatose"]
		var t: int = int(_gs.intox_tier())
		return str(ids[clampi(t, 0, ids.size() - 1)])
	return "sober"


func _target_intox() -> float:
	# 档位基础强度 × 用户设置系数（0–1）× 模式系数（菜单/面板弱化）× 画质档后处理系数
	var base: float = float(TIER_BASE_INTOX.get(_tier_id(), 0.0))
	_filter_base = base
	return clampf(base * _filter_scale * _mode_value("intox") * _quality_post_scale(), 0.0, 1.0)


func _target_edge() -> float:
	# 滤镜系数拉到最低（0%）时仍保留的边缘暖边/暗角；随档位轻量抬升，封顶 EDGE_HINT_MAX
	var base: float = float(TIER_BASE_INTOX.get(_tier_id(), 0.0))
	return clampf(minf(base, EDGE_HINT_MAX) * _mode_value("intox") * _quality_post_scale(), 0.0, 1.0)


func _target_retrib() -> float:
	if not _raw_retrib:
		return 0.0
	return clampf(_mode_value("retrib") * _quality_post_scale(), 0.0, 1.0)


func _target_soul() -> float:
	if not _raw_soul_loss:
		return 0.0
	return clampf(_mode_value("soul") * _quality_post_scale(), 0.0, 1.0)


func _target_low_hp() -> float:
	if _raw_hp_ratio <= 0.0:
		return 0.0
	var t: float = clampf((LOW_HP_HIGH - _raw_hp_ratio) / maxf(0.001, LOW_HP_HIGH - LOW_HP_LOW), 0.0, 1.0)
	# 平滑起步，避免阈值处突兀
	t = t * t * (3.0 - 2.0 * t)
	return clampf(t * LOW_HP_MAX * _mode_value("low_hp") * _quality_post_scale(), 0.0, 1.0)


func _target_ambient() -> float:
	if not _ambient_enabled:
		return 0.0
	return clampf(_mode_value("ambient") * float(_quality_row().get("ambient", 1.0)), 0.0, 1.0)


func _apply_mode_targets(_delta: float) -> void:
	# 模式切换后目标由 _process 平滑逼近；这里只把粒子脚本的当前强度同步过去，
	# 避免同一帧内残留旧模式的粒子权重。
	if _particles != null and _particles.has_method("set_intensity"):
		_particles.call("set_intensity", _ambient_shown)


func _approach(current: float, target: float, delta: float, speed: float) -> float:
	var t: float = 1.0 - exp(-maxf(0.0, speed) * delta)
	return lerpf(current, target, clampf(t, 0.0, 1.0))


func _push_shader_values() -> void:
	if _material == null or not _shader_ok:
		return
	# 画质档：低关颗粒/宣纸纹，中高保留默认强度
	_material.set_shader_parameter("grain_strength", float(_quality_row().get("grain", GRAIN_STRENGTH)))
	_material.set_shader_parameter("paper_strength", float(_quality_row().get("paper", PAPER_STRENGTH)))
	_material.set_shader_parameter("intox_strength", _intox_shown)
	_material.set_shader_parameter("retribution_strength", _retrib_shown)
	_material.set_shader_parameter("low_hp_strength", _low_hp_shown)
	_material.set_shader_parameter("soul_loss_strength", _soul_shown)
	_material.set_shader_parameter("edge_strength", _edge_shown)
