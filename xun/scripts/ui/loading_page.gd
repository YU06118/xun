## 开场加载页（FB-009）：新档进入大世界前的水墨过渡页。
## 全幅墨底 + 标题 + 一句小贴士；按任意键 / 点击继续，发出 finished。
## headless 下由 Main 跳过；本层只做展示与输入收口，不含业务结算。

class_name LoadingPage
extends CanvasLayer

signal finished

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
## P1 成图 2.9：荒废古村大世界全景（加载页暗化背景，1920×1080）
const BG_KEYART := "res://assets/art/keyart/loading_village.png"

## 小贴士池（骚话口径，与葫芦里的声音一致）；随机取一句。
const TIPS: Array[String] = [
	"进了村，天黑别出门，别人喊你名字别乱应。",
	"村里的东西别往嘴里送，别问为什么。",
	"听见铃声就回屋，看一眼，它们就记住你了。",
	"这地方没了记性，记不记得住，未必由你。",
	"老子在这地方混了不止一回，路子熟。",
]

var _root: Control
var _tip_label: Label
var _hint_label: Label
var _open: bool = false
var _tip_index: int = -1


func _ready() -> void:
	layer = 17
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()
	visible = false


func open() -> void:
	_ensure_built()
	_open = true
	visible = true
	# 随机取一句小贴士，避免每次开场同一句
	if TIPS.size() > 0:
		_tip_index = randi_range(0, TIPS.size() - 1)
		_tip_label.text = TIPS[_tip_index]


func close() -> void:
	_open = false
	visible = false


func is_open() -> bool:
	return _open


## 供测试 / 外部直接推进；与按键路径同口径。
func advance() -> void:
	if not _open:
		return
	close()
	finished.emit()


func _ensure_built() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.name = "LoadingRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.030, 0.030, 0.032, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	# 成图背景存在时铺底并压暗，保证标题/贴士可读；贴图缺失则保持纯墨底
	if ResourceLoader.exists(BG_KEYART):
		var bg_tex := load(BG_KEYART) as Texture2D
		if bg_tex != null:
			var bg_img := TextureRect.new()
			bg_img.texture = bg_tex
			bg_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			bg_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			bg_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_root.add_child(bg_img)
			var shade := ColorRect.new()
			shade.color = Color(0.018, 0.022, 0.028, 0.58)
			shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_root.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22)
	v.custom_minimum_size = Vector2(760, 0)
	center.add_child(v)

	var title := UiTheme.make_title_label("醺", 64, UiTheme.GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var sub := UiTheme.make_label("荒村夜话", 22, UiTheme.MIST)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

	_tip_label = UiTheme.make_label("", 19, UiTheme.MOON)
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_tip_label)

	_hint_label = UiTheme.make_label("按任意键继续", 17, Color(UiTheme.GOLD, 0.85))
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_hint_label)


func _input(event: InputEvent) -> void:
	if not _open:
		return
	var pressed := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed = mb.pressed
	elif event is InputEventKey:
		var k := event as InputEventKey
		pressed = k.pressed and not k.echo
	if pressed:
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		advance()
