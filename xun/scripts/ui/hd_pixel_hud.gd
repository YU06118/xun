extends RefCounted
## 《醺》P1 核心 HUD 高清像素样式分支（方案 B）。
## 仅在 HdPixel.is_enabled() 为真时套用像素九宫格 / 像素图标；关闭时调用方保持旧样式原样。
## 不碰布局坐标、字号、颜色语义、数值刷新与交互；中文正文仍用现有字体。
## 资产根：assets/art/hd_pixel/ui/（前缀 hud_），贴图最近邻、整数倍显示。

const HdPixel := preload("res://scripts/systems/hd_pixel.gd")

const ATLAS_UI := "res://assets/art/hd_pixel/ui/"
const TEX_PANEL := ATLAS_UI + "hud_panel.png"
const TEX_SLOT := ATLAS_UI + "hud_slot.png"
const TEX_SLOT_SELECTED := ATLAS_UI + "hud_slot_selected.png"
const TEX_BAR_FRAME := ATLAS_UI + "hud_bar_frame.png"
const TEX_BAR_FILL := ATLAS_UI + "hud_bar_fill.png"
## P1 成图 2.2：主角平静头像（64×64）
const PORTRAIT_IDLE := ATLAS_UI + "hero_portrait_calm.png"

## 情绪选择阈值（纯规则，不读写 GameState/战斗状态）。
## 醉意 ≥ 此值 → drunk；气血比 < 此值 → sad（受伤）；其余战斗中 → resolute。
const INTOX_DRUNK := 60.0
const HP_WOUNDED := 0.34

## 主角情绪头像映射（情绪名 → 文件名）；未登记情绪按 calm 回退。
## 情绪状态字段由后续剧情/战斗分支接入；本轮只固化资源映射与默认 calm。
const PORTRAIT_EMOTIONS: Dictionary = {
	"calm": "hero_portrait_calm.png",
	"smile": "hero_portrait_smile.png",
	"surprised": "hero_portrait_surprised.png",
	"angry": "hero_portrait_angry.png",
	"drunk": "hero_portrait_drunk.png",
	"confused": "hero_portrait_confused.png",
	"sad": "hero_portrait_sad.png",
	"resolute": "hero_portrait_resolute.png",
}

static var _tex_cache: Dictionary = {}


## HD 像素画风是否启用（委托给系统开关）。
static func is_hd() -> bool:
	return HdPixel.is_enabled()


## 按路径取贴图（带缓存；缺失返回 null，调用方回退旧样式）。
static func texture(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = ResourceLoader.load(path)
	if res is Texture2D:
		_tex_cache[path] = res
		return res
	return null


## 取 HUD 像素图标（hp / mp / stamina / block / intox / skill / slot / wine）。
static func icon_texture(icon_id: String) -> Texture2D:
	return texture(ATLAS_UI + "hud_icon_" + icon_id + ".png")


## 按情绪取主角头像；未登记情绪回退平静头像；贴图缺失返回 null。
static func portrait_texture(emotion: String) -> Texture2D:
	var key := emotion.strip_edges().to_lower()
	if not PORTRAIT_EMOTIONS.has(key):
		key = "calm"
	return texture(ATLAS_UI + str(PORTRAIT_EMOTIONS[key]))

## 依据现有血量/醉意/战斗状态选情绪（纯函数；不新增 GameState 字段，不读战斗内部态）。
## 优先级：醉酒 > 受伤低血 > 战斗姿态 > 平静；无可用情绪时回退 calm。
static func portrait_emotion(hp: float, max_hp: float, intox: float, in_battle: bool) -> String:
	if intox >= INTOX_DRUNK:
		return "drunk"
	var ratio: float = hp / maxf(max_hp, 1.0)
	if ratio < HP_WOUNDED:
		return "sad"
	if in_battle:
		return "resolute"
	return "calm"


static func _nine_patch(path: String, margin: int, margin_h: int, margin_v: int) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = texture(path)
	sb.texture_margin_left = float(margin)
	sb.texture_margin_right = float(margin)
	sb.texture_margin_top = float(margin)
	sb.texture_margin_bottom = float(margin)
	sb.content_margin_left = float(margin_h)
	sb.content_margin_right = float(margin_h)
	sb.content_margin_top = float(margin_v)
	sb.content_margin_bottom = float(margin_v)
	return sb


## 核心面板九宫格（墨黑底 + 鎏金像素边 + 酒红角饰）；贴图缺失返回 null。
static func panel_stylebox() -> StyleBoxTexture:
	var sb := _nine_patch(TEX_PANEL, 32, 22, 16)
	return sb if sb.texture != null else null


## 槽位九宫格（技能槽 / 快捷栏槽 / 选中态）；贴图缺失返回 null。
static func slot_stylebox(selected: bool) -> StyleBoxTexture:
	var sb := _nine_patch(TEX_SLOT_SELECTED if selected else TEX_SLOT, 16, 10, 8)
	return sb if sb.texture != null else null


## 状态条像素框；贴图缺失返回 null。
static func bar_frame_stylebox() -> StyleBoxTexture:
	var sb := _nine_patch(TEX_BAR_FRAME, 8, 6, 3)
	return sb if sb.texture != null else null


## 状态条填充平铺条（月白底，运行时按语义色 modulate 着色）。
static func bar_fill_texture() -> Texture2D:
	return texture(TEX_BAR_FILL)


## 给 PanelContainer 套像素面板样式；HD 关闭或节点无效时保持旧样式不动。
static func apply_panel(panel: PanelContainer, style: StyleBox) -> void:
	if panel == null or not is_instance_valid(panel) or not is_hd() or style == null:
		return
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", style)
