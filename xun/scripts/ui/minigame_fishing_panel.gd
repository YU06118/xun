## M5-S5 钓鱼面板（副玩法三件套之一）
## 按钮转发到 EXT-03 fishing.gd 纯逻辑；拉扯判定、概率、数值全部来自模块，面板不自行计算。
## 钓起 / 跑鱼结果由中枢幂等入账；面板内另有单次触发护栏，避免一竿重复发奖。

extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

var _hub: MinigameHub = null

var _phase_label: Label
var _fish_label: Label
var _result_label: Label
var _stat_label: Label
var _progress_bar: ProgressBar
var _tension_bar: ProgressBar
var _stamina_bar: ProgressBar
var _cast_btn: Button
var _hook_btn: Button
var _reel_btn: Button

var _prev_phase: String = "idle"
var _reward_granted: bool = false


func setup(hub: MinigameHub) -> void:
	_hub = hub


func _ready() -> void:
	_build()


func _build() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	_phase_label = UiTheme.make_label("", 22, UiTheme.GOLD_BRIGHT)
	box.add_child(_phase_label)
	_fish_label = UiTheme.make_label("", 20, UiTheme.MOON)
	box.add_child(_fish_label)

	var bar_box := HBoxContainer.new()
	bar_box.add_theme_constant_override("separation", 18)
	box.add_child(bar_box)
	_progress_bar = _make_bar(bar_box, _loc("mg.fish.progress", "进度"), Color(0.42, 0.78, 0.46))
	_tension_bar = _make_bar(bar_box, _loc("mg.fish.tension", "张力"), Color(0.78, 0.34, 0.32))
	_stamina_bar = _make_bar(bar_box, _loc("mg.fish.stamina", "体力"), Color(0.55, 0.72, 0.85))

	_result_label = UiTheme.make_label("", 19, UiTheme.PAPER_DIM)
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_result_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	box.add_child(btn_row)
	_cast_btn = UiTheme.make_button(_loc("mg.fish.cast", "抛竿"), 22)
	_cast_btn.pressed.connect(_on_cast)
	btn_row.add_child(_cast_btn)
	_hook_btn = UiTheme.make_button(_loc("mg.fish.hook", "起竿"), 22)
	_hook_btn.pressed.connect(_on_hook)
	btn_row.add_child(_hook_btn)
	_reel_btn = UiTheme.make_button(_loc("mg.fish.reeling", "按住收线"), 22)
	_reel_btn.button_down.connect(func(): _set_reeling(true))
	_reel_btn.button_up.connect(func(): _set_reeling(false))
	btn_row.add_child(_reel_btn)

	_stat_label = UiTheme.make_label("", 18, UiTheme.MIST)
	box.add_child(_stat_label)


func _make_bar(parent: HBoxContainer, title: String, color: Color) -> ProgressBar:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var l := UiTheme.make_label(title, 16, UiTheme.MIST)
	col.add_child(l)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(200.0, 22.0)
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.show_percentage = false
	bar.modulate = color
	col.add_child(bar)
	parent.add_child(col)
	return bar


func refresh() -> void:
	if _hub == null:
		return
	_render(_hub.fishing.get_state())


func _process(delta: float) -> void:
	if not visible or _hub == null:
		return
	var state: Dictionary = _hub.fishing.tick(delta)
	var phase := str(state.get("phase", "idle"))
	if phase != _prev_phase:
		_on_phase_changed(_prev_phase, phase, state)
		_prev_phase = phase
	_render(state)


func _on_phase_changed(_prev: String, phase: String, state: Dictionary) -> void:
	match phase:
		"caught":
			_grant_catch(state)
		"escaped":
			_reward_granted = false
			var reason := str(state.get("escape_reason", ""))
			_result_label.text = _escape_text(reason)
		"waiting", "bite", "hooked":
			_reward_granted = false


func _grant_catch(state: Dictionary) -> void:
	if _reward_granted:
		return
	var catch: Dictionary = state.get("last_catch", {})
	if catch.is_empty():
		return
	var grant: Dictionary = _hub.grant_fishing_catch(catch)
	_reward_granted = true
	if bool(grant.get("granted", false)):
		var rarity := _rarity_name(str(grant.get("rarity", "common")))
		_result_label.text = _fmt(_loc("mg.fish.caught", "{name}（{rarity}）浮生钱 +{money} ×{qty}"), {
			"name": str(grant.get("name", "")),
			"rarity": rarity,
			"money": int(grant.get("currency", 0)),
			"qty": int(grant.get("qty", 1)),
		})
	else:
		_result_label.text = str(grant.get("reason", ""))


func _on_cast() -> void:
	if _hub == null:
		return
	var r: Dictionary = _hub.fishing.start_cast("")
	if bool(r.get("ok", false)):
		_reward_granted = false
		_result_label.text = ""
		_render(r)


func _on_hook() -> void:
	if _hub == null:
		return
	_hub.fishing.hook_fish("")


func _set_reeling(active: bool) -> void:
	if _hub == null:
		return
	_hub.fishing.set_reeling(active)


func _render(state: Dictionary) -> void:
	if _hub == null:
		return
	var phase := str(state.get("phase", "idle"))
	_phase_label.text = _phase_text(phase)
	var fish_id := str(state.get("fish_id", ""))
	if fish_id != "":
		_fish_label.text = _fish_name(fish_id)
	else:
		_fish_label.text = ""
	_progress_bar.value = float(state.get("progress", 0.0))
	_tension_bar.value = float(state.get("tension", 0.0))
	_stamina_bar.value = float(state.get("stamina", 0.0))
	var codex: int = _hub.fish_codex.size()
	_stat_label.text = _fmt(_loc("mg.hub.fish_count", "渔获 {n} 条 · 图鉴 {m} 种"), {
		"n": _hub.fish_catches, "m": codex,
	})
	_cast_btn.disabled = phase in ["waiting", "bite", "hooked"]
	_hook_btn.disabled = phase != "bite"
	_reel_btn.disabled = phase != "hooked"


func _phase_text(phase: String) -> String:
	match phase:
		"waiting": return _loc("mg.fish.phase_waiting", "等待咬钩")
		"bite": return _loc("mg.fish.phase_bite", "咬钩了！提竿")
		"hooked": return _loc("mg.fish.phase_hooked", "拉扯中")
		"caught": return _loc("mg.fish.phase_caught", "钓起")
		"escaped": return _loc("mg.fish.phase_escaped", "跑鱼")
	return _loc("mg.fish.phase_idle", "待竿")


func _escape_text(reason: String) -> String:
	match reason:
		"missed_bite": return _loc("mg.fish.escaped_missed", "错过咬钩，鱼跑了")
		"line_snap": return _loc("mg.fish.escaped_snap", "张力崩断，线脱了")
		"no_fish": return _loc("mg.fish.escaped_nofish", "水里没鱼")
	return _loc("mg.fish.phase_escaped", "跑鱼")


func _rarity_name(rarity: String) -> String:
	match rarity:
		"uncommon": return _loc("mg.fish.rarity_uncommon", "少见")
		"rare": return _loc("mg.fish.rarity_rare", "稀有")
		"epic": return _loc("mg.fish.rarity_epic", "珍品")
		"legendary": return _loc("mg.fish.rarity_legendary", "传说")
	return _loc("mg.fish.rarity_common", "常见")


func _fish_name(fish_id: String) -> String:
	for row in _hub.fishing.get_fish_table():
		if str(row.get("id", "")) == fish_id:
			return str(row.get("name", fish_id))
	return fish_id


func _loc(key: String, fallback: String) -> String:
	var dt := _root_datatables()
	if dt == null:
		return fallback
	return dt.t(key, fallback)


func _fmt(text: String, vars: Dictionary) -> String:
	var out := text
	for k in vars:
		out = out.replace("{" + k + "}", str(vars[k]))
	return out


func _root_datatables() -> Node:
	var loop := Engine.get_main_loop()
	if loop == null:
		return null
	return loop.root.get_node_or_null("DataTables")
