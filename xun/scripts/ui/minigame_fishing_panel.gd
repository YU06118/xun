extends Control
## M5 钓鱼面板：抛竿 → 等待 → 咬钩起竿 → 拉扯收线；结果入中枢统计与库存。
## 状态机与判定全部来自 EXT-03 fishing.gd，面板只做展示与按钮转发。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const MiniUtil := preload("res://scripts/minigames/minigame_rng.gd")

var _hub: RefCounted = null
var _fishing: RefCounted = null

var _phase_label: Label
var _status_label: Label
var _stats_label: Label
var _result_label: Label
var _tension_bar: ProgressBar
var _progress_bar: ProgressBar
var _stamina_bar: ProgressBar
var _btn_cast: Button
var _btn_hook: Button
var _btn_reel: Button
## 上一次结果是否已入账（防止 tick 重复发奖励）
var _result_granted: bool = false


func attach(hub: RefCounted) -> void:
	_hub = hub
	_fishing = hub.fishing
	_result_granted = false
	_refresh()


func _ready() -> void:
	_build()
	_refresh()


func _process(delta: float) -> void:
	if not visible or _fishing == null:
		return
	var state: Dictionary = _fishing.get_state()
	var phase: String = str(state.get("phase", "idle"))
	if phase in ["waiting", "bite", "hooked"]:
		_fishing.tick(delta)
		state = _fishing.get_state()
		phase = str(state.get("phase", "idle"))
	if phase in ["caught", "escaped"] and not _result_granted:
		_grant_result(state)
	_refresh()


# ============================================================ 构建

func _build() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	_phase_label = UiTheme.make_label("", 22, UiTheme.GOLD_BRIGHT)
	root.add_child(_phase_label)

	_status_label = UiTheme.make_label("", 19, Color(UiTheme.MIST, 0.92))
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status_label)

	var bars := VBoxContainer.new()
	bars.add_theme_constant_override("separation", 6)
	root.add_child(bars)

	_tension_bar = _make_bar(bars, _t("mg.fishing.tension", "鱼线张力"))
	_progress_bar = _make_bar(bars, _t("mg.fishing.progress", "收线进度"))
	_stamina_bar = _make_bar(bars, _t("mg.fishing.stamina", "鱼体力"))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	root.add_child(actions)

	_btn_cast = UiTheme.make_accent_button(_t("mg.fishing.cast", "抛竿"), 22)
	_btn_cast.custom_minimum_size = Vector2(180, 56)
	_btn_cast.pressed.connect(_on_cast)
	actions.add_child(_btn_cast)

	_btn_hook = UiTheme.make_button(_t("mg.fishing.hook", "起竿"), 22)
	_btn_hook.custom_minimum_size = Vector2(180, 56)
	_btn_hook.pressed.connect(_on_hook)
	actions.add_child(_btn_hook)

	_btn_reel = UiTheme.make_button(_t("mg.fishing.reel_hold", "按住收线"), 22)
	_btn_reel.custom_minimum_size = Vector2(180, 56)
	_btn_reel.button_down.connect(_on_reel_down)
	_btn_reel.button_up.connect(_on_reel_up)
	actions.add_child(_btn_reel)

	_stats_label = UiTheme.make_label("", 18, Color(UiTheme.GOLD, 0.85))
	root.add_child(_stats_label)

	_result_label = UiTheme.make_label("", 19, UiTheme.MOON)
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_result_label)


func _make_bar(parent: VBoxContainer, label: String) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var lab := UiTheme.make_label(label, 17, Color(UiTheme.MIST, 0.85))
	lab.custom_minimum_size = Vector2(120, 0)
	row.add_child(lab)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(420, 22)
	row.add_child(bar)
	return bar


# ============================================================ 操作

func _on_cast() -> void:
	if _fishing == null:
		return
	UiTheme.play_click(self)
	_fishing.start_cast("")
	_result_granted = false
	_refresh()


func _on_hook() -> void:
	if _fishing == null:
		return
	UiTheme.play_click(self)
	_fishing.hook_fish()
	_refresh()


func _on_reel_down() -> void:
	if _fishing == null:
		return
	_fishing.set_reeling(true)


func _on_reel_up() -> void:
	if _fishing == null:
		return
	_fishing.set_reeling(false)


func _grant_result(state: Dictionary) -> void:
	_result_granted = true
	if str(state.get("phase", "")) == "caught":
		_hub.grant_fishing_catch({"ok": true, "result": state.get("last_catch", {})})
	else:
		_hub.grant_fishing_catch({"ok": false, "result": {"reason": state.get("escape_reason", "")}})


# ============================================================ 刷新

func _refresh() -> void:
	if _fishing == null:
		return
	var state: Dictionary = _fishing.get_state()
	var phase: String = str(state.get("phase", "idle"))
	_phase_label.text = _phase_text(phase)

	var status := ""
	match phase:
		"waiting":
			status = _t("mg.fishing.status_wait", "等待咬钩……")
		"bite":
			status = _t("mg.fishing.status_bite", "咬钩了！快按「起竿」")
		"hooked":
			if bool(state.get("is_struggling", false)):
				status = _t("mg.fishing.status_struggle", "鱼在挣扎，松线！")
			else:
				status = _t("mg.fishing.status_reeling", "趁鱼松劲，收线！")
		"escaped":
			status = _t("mg.fishing.escaped", "脱钩") + "：" + _escape_text(str(state.get("escape_reason", "")))
		"caught":
			var last: Dictionary = state.get("last_catch", {})
			status = _t("mg.fishing.result_caught", "钓起") + "：" + str(last.get("name", ""))
	_status_label.text = status

	_tension_bar.value = clampf(MiniUtil.to_float(state.get("tension", 0.0), 0.0), 0.0, 100.0)
	_progress_bar.value = clampf(MiniUtil.to_float(state.get("progress", 0.0), 0.0), 0.0, 100.0)
	_stamina_bar.value = clampf(MiniUtil.to_float(state.get("stamina", 0.0), 0.0), 0.0, 100.0)

	_btn_cast.disabled = phase in ["waiting", "bite", "hooked"]
	_btn_hook.disabled = phase != "bite"
	_btn_reel.disabled = phase != "hooked"

	var stats: Dictionary = _hub.stats if _hub != null else {}
	var catches := MiniUtil.to_int(stats.get("catches", 0), 0)
	var catalog: Array = stats.get("catalog", [])
	var stats_fmt: String = _t("mg.fishing.stats", "渔获") + "：%d 条 · " + _t("mg.fishing.catalog", "图鉴") + " %d 种"
	_stats_label.text = stats_fmt % [catches, catalog.size()]

	var result_text := ""
	if phase == "caught":
		var last: Dictionary = state.get("last_catch", {})
		var money := MiniUtil.to_int(last.get("currency", 0), 0)
		var qty := MiniUtil.to_int(last.get("qty", 1), 1)
		result_text = "%s（%s）　浮生钱 +%d　×%d" % [
			str(last.get("name", "")), str(last.get("rarity", "")), money, qty]
	elif phase == "escaped":
		result_text = _escape_text(str(state.get("escape_reason", "")))
	_result_label.text = result_text


func _phase_text(phase: String) -> String:
	match phase:
		"waiting": return _t("mg.fishing.status_wait", "等待咬钩")
		"bite": return _t("mg.fishing.status_bite", "咬钩")
		"hooked": return _t("mg.fishing.status_hooked", "拉扯中")
		"caught": return _t("mg.fishing.result_caught", "钓起")
		"escaped": return _t("mg.fishing.escaped", "脱钩")
	return _t("mg.fishing.idle", "待竿")


func _escape_text(reason: String) -> String:
	match reason:
		"missed_bite": return _t("mg.fishing.esc_miss", "没咬住，跑了")
		"line_snap": return _t("mg.fishing.esc_snap", "鱼线崩断")
		"no_fish": return _t("mg.fishing.esc_nofish", "水里没鱼")
	return reason


func _t(key: String, fallback: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt != null and dt.has_method("t"):
		return dt.call("t", key, fallback)
	return fallback
