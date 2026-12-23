## 《醺》P1 核心 HUD 高清像素样式测试（headless）。
## HD 开启：核心面板/槽位套用 hd_pixel 九宫格像素贴图，图标与图集帧合法，关键数值显示正常；
## HD 关闭：回退旧样式（面板贴图不指向 hd_pixel 资产）。
## 运行：$G --headless --path <xun> --script res://tests/test_hd_pixel_hud.gd

extends SceneTree

const HdPixelHud := preload("res://scripts/ui/hd_pixel_hud.gd")
const HUD_SCRIPT := "res://scripts/ui/hud.gd"

var _pass: int = 0
var _fail: int = 0
var _gs: Node = null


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


func _initialize() -> void:
	_run.call_deferred()


func _panel_by_name(hud: Node, panel_name: String) -> PanelContainer:
	for c in hud.find_children("*", "PanelContainer", true, false):
		if c.name == panel_name:
			return c as PanelContainer
	return null


func _texture_path_of(panel: PanelContainer) -> String:
	var sb: StyleBox = panel.get_theme_stylebox("panel")
	if sb is StyleBoxTexture:
		var tex: Texture2D = (sb as StyleBoxTexture).texture
		if tex != null:
			return tex.resource_path
	return ""


func _run() -> void:
	_gs = root.get_node_or_null("GameState")
	_check("GameState 自动加载存在", _gs != null)
	if _gs == null:
		_finish()
		return

	# —— HD 开启：核心 HUD 套用像素样式 ——
	_gs.call("set_hd_pixel_enabled", true)
	_check("HD 开关读取为真", HdPixelHud.is_hd())
	var hud_script: GDScript = load(HUD_SCRIPT)
	var hud: Node = hud_script.new()
	root.add_child(hud)
	await process_frame
	await process_frame

	# 1. 核心面板使用 hd_pixel 九宫格贴图
	for pn in ["StatusPanel", "IntoxPanel", "QuestPanel", "SystemLinePanel", "HintPanel"]:
		var panel := _panel_by_name(hud, pn)
		_check("面板存在: " + pn, panel != null)
		if panel != null:
			var path := _texture_path_of(panel)
			_check("面板套像素九宫格: " + pn, path.contains("hd_pixel"))

	# 2. 槽位 / 状态条像素资源可加载
	_check("槽位九宫格贴图存在", HdPixelHud.slot_stylebox(false).texture != null)
	_check("选中槽位九宫格贴图存在", HdPixelHud.slot_stylebox(true).texture != null)
	_check("状态条框贴图存在", HdPixelHud.bar_frame_stylebox().texture != null)
	_check("状态条填充平铺贴图存在", HdPixelHud.bar_fill_texture() != null)
	for icon_id in ["hp", "mp", "stamina", "block", "intox", "skill", "slot", "wine"]:
		_check("像素图标可加载: " + icon_id, HdPixelHud.icon_texture(icon_id) != null)

	# 3. 自绘控件具备 HD 绘制分支
	for bar_var in ["_hp_bar", "_mp_bar", "_stamina_bar"]:
		var bar: Object = hud.get(bar_var)
		_check("状态条具备 HD 分支: " + bar_var, bar != null and bar.has_method("_draw_hd"))
	hud.set_drink_action(true, "测试酒", 0.5)
	var drink_bar: Object = hud.get("_drink_bar")
	_check("喝酒动作条具备 HD 分支", drink_bar != null and drink_bar.has_method("_draw_hd"))
	var drink_panel := _panel_by_name(hud, "DrinkActionPanel")
	_check("喝酒动作面板套像素九宫格", drink_panel != null and _texture_path_of(drink_panel).contains("hd_pixel"))
	_check("醉意条具备 HD 分支", hud.get("_intox_bar") != null and hud.get("_intox_bar").has_method("_draw_hd"))
	for slot in hud.get("_slots"):
		_check("快捷槽具备 HD 分支", slot.has_method("_draw_hd"))
	for chip in hud.get("_skill_chips"):
		_check("技能槽具备 HD 分支", chip.has_method("_draw_hd"))

	# 4. 关键数值显示正常（refresh 已跑通，文本非空）
	var hp_text: Label = hud.get("_hp_text")
	var mp_text: Label = hud.get("_mp_text")
	_check("气血数值文本正常", hp_text != null and hp_text.text.contains(" / "))
	_check("灵力数值文本正常", mp_text != null and mp_text.text.contains(" / "))
	var sanity_text: Label = hud.get("_sanity_text")
	_check("清明数值文本正常", sanity_text != null and sanity_text.text.contains(" / "))

	# 5. 主角头像：8 情绪变体存在、64×64、硬边 α、限色板不出现 255 纯色爆点
	_check_portraits()
	# 5b. 按现有血量/醉意/战斗状态选情绪（纯函数，不改 GameState/战斗代码）
	_check_emotion_selection()

	# 6. 动画清单：hud.* 条目合法、图集存在、帧尺寸一致
	_check_registry()

	# —— HD 关闭：回退旧样式 ——
	_gs.call("set_hd_pixel_enabled", false)
	_check("HD 开关关闭后 is_hd 为假", not HdPixelHud.is_hd())
	var hud2: Node = hud_script.new()
	root.add_child(hud2)
	await process_frame
	await process_frame
	for pn in ["StatusPanel", "IntoxPanel", "QuestPanel"]:
		var panel := _panel_by_name(hud2, pn)
		_check("回退后面板存在: " + pn, panel != null)
		if panel != null:
			var path := _texture_path_of(panel)
			_check("回退后不使用 hd_pixel 贴图: " + pn, not path.contains("hd_pixel"))

	_gs.call("set_hd_pixel_enabled", true)
	_finish()


func _check_portraits() -> void:
	var emotions := ["calm", "smile", "surprised", "angry", "drunk", "confused", "sad", "resolute"]
	_check("头像情绪映射表覆盖 8 种情绪", HdPixelHud.PORTRAIT_EMOTIONS.size() == 8)
	var calm_tex: Texture2D = HdPixelHud.portrait_texture("calm")
	_check("平静头像贴图可加载", calm_tex != null)
	var fallback: Texture2D = HdPixelHud.portrait_texture("not_a_mood")
	_check("未知情绪回退平静头像", fallback == calm_tex)
	var angry_tex: Texture2D = HdPixelHud.portrait_texture("angry")
	_check("愤怒头像贴图可加载且与平静不同", angry_tex != null and angry_tex != calm_tex)
	for emo in emotions:
		var rel := "res://assets/art/hd_pixel/ui/hero_portrait_%s.png" % emo
		_check("头像文件存在: " + emo, FileAccess.file_exists(rel))
		if not FileAccess.file_exists(rel):
			continue
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(rel)) != OK:
			_check("头像可解码: " + emo, false)
			continue
		var sz := img.get_size()
		_check("头像尺寸 64×64: " + emo, sz.x == 64 and sz.y == 64)
		var alpha_ok := true
		var channel_ok := true
		var opaque := 0
		for y in range(sz.y):
			for x in range(sz.x):
				var px := img.get_pixel(x, y)
				if px.a > 0.01 and px.a < 0.99:
					alpha_ok = false
				if px.r > 235.0 / 255.0 or px.g > 235.0 / 255.0 or px.b > 235.0 / 255.0:
					channel_ok = false
				if px.a > 0.5:
					opaque += 1
		_check("头像硬边 α（无半透明描边）: " + emo, alpha_ok)
		_check("头像限色板（无 255 爆点）: " + emo, channel_ok)
		_check("头像非空图（含不透明像素）: " + emo, opaque > 40)


func _check_emotion_selection() -> void:
	# 满气血/清醒/非战斗 → calm
	_check("平静状态选 calm", HdPixelHud.portrait_emotion(1000.0, 1000.0, 0.0, false) == "calm")
	# 高醉意 → drunk（醉意优先于低血/战斗）
	_check("高醉意选 drunk", HdPixelHud.portrait_emotion(200.0, 1000.0, 70.0, true) == "drunk")
	# 低气血、清醒、非战斗 → sad（受伤）
	_check("低气血选 sad", HdPixelHud.portrait_emotion(200.0, 1000.0, 0.0, false) == "sad")
	# 战斗中、气血充足 → resolute
	_check("战斗中气血充足选 resolute", HdPixelHud.portrait_emotion(800.0, 1000.0, 0.0, true) == "resolute")
	# 战斗中低气血 → sad（受伤优先于战斗姿态）
	_check("战斗中低气血选 sad", HdPixelHud.portrait_emotion(200.0, 1000.0, 0.0, true) == "sad")
	# 边界：气血比恰在受伤阈值以上、非战斗 → calm
	_check("气血比高于受伤阈值选 calm", HdPixelHud.portrait_emotion(350.0, 1000.0, 0.0, false) == "calm")


func _check_registry() -> void:
	var path := "res://data/art/pixel_animations.json"
	_check("动画清单文件存在", FileAccess.file_exists(path))
	if not FileAccess.file_exists(path):
		return
	var fa := FileAccess.open(path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(fa.get_as_text())
	fa.close()
	_check("动画清单可解析", parsed is Dictionary)
	if not (parsed is Dictionary):
		return
	var anims: Dictionary = (parsed as Dictionary).get("animations", {})
	var hud_keys := anims.keys().filter(func(k): return str(k).begins_with("hud."))
	_check("hud.* 动画条目非空", hud_keys.size() >= 13)
	for k in hud_keys:
		var e: Dictionary = anims[k]
		var atlas: String = str(e.get("atlas", ""))
		_check("图集路径存在: " + k, atlas.begins_with("res://") and FileAccess.file_exists(atlas))
		var frame_size: Array = e.get("frame_size", [0, 0])
		var frames: Array = e.get("frames", [])
		_check("帧尺寸与帧矩形一致: " + k, not frames.is_empty() and frames[0][2] == frame_size[0] and frames[0][3] == frame_size[1])
		if ResourceLoader.exists(atlas):
			var tex: Texture2D = load(atlas)
			if tex != null:
				var fr: Array = frames[0]
				_check("帧矩形落在图集内: " + k, fr[0] >= 0 and fr[1] >= 0 and fr[2] <= tex.get_width() and fr[3] <= tex.get_height())
