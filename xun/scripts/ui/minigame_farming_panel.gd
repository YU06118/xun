extends Control
## M5 种田面板：选地块 → 播种 → 浇水 → 歇一日生长 → 收获入库。
## 地块/种子/生长判定全部来自 EXT-03 farming.gd，面板只做展示与按钮转发。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const MiniUtil := preload("res://scripts/minigames/minigame_rng.gd")

var _hub: RefCounted = null
var _farming: RefCounted = null

var _selected_plot: int = 0
var _selected_crop: String = ""

var _day_label: Label
var _status_label: Label
var _plot_grid: GridContainer
var _seed_row: HBoxContainer
var _action_row: HBoxContainer
var _plot_buttons: Array = []
var _seed_buttons: Dictionary = {}


func attach(hub: RefCounted) -> void:
	_hub = hub
	_farming = hub.farming
	if _selected_plot >= _farming.get_state().get("plot_count", 6):
		_selected_plot = 0
	_refresh()


func _ready() -> void:
	_build()
	_refresh()


func _build() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	root.add_child(head)
	_day_label = UiTheme.make_label("", 20, UiTheme.GOLD_BRIGHT)
	head.add_child(_day_label)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_status_label = UiTheme.make_label("", 18, Color(UiTheme.MIST, 0.9))
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status_label)

	_plot_grid = GridContainer.new()
	_plot_grid.columns = 3
	_plot_grid.add_theme_constant_override("h_separation", 10)
	_plot_grid.add_theme_constant_override("v_separation", 10)
	root.add_child(_plot_grid)

	_seed_row = HBoxContainer.new()
	_seed_row.add_theme_constant_override("separation", 10)
	root.add_child(_seed_row)

	_action_row = HBoxContainer.new()
	_action_row.add_theme_constant_override("separation", 12)
	root.add_child(_action_row)

	_make_action(_action_row, "mg.farming.plant", "播种", _on_plant)
	_make_action(_action_row, "mg.farming.water", "浇水", _on_water)
	_make_action(_action_row, "mg.farming.advance", "歇一日", _on_advance)
	_make_action(_action_row, "mg.farming.harvest", "收获", _on_harvest)


func _make_action(parent: HBoxContainer, key: String, fallback: String, callable: Callable) -> void:
	var btn := UiTheme.make_button(_t(key, fallback), 20)
	btn.custom_minimum_size = Vector2(170, 52)
	btn.pressed.connect(callable)
	parent.add_child(btn)


# ============================================================ 操作

func _on_plant() -> void:
	if _farming == null or _selected_crop == "":
		_set_status(_t("mg.farming.no_seeds", "先选一种种子"), false)
		return
	UiTheme.play_click(self)
	var res: Dictionary = _farming.plant(_selected_plot, _selected_crop)
	if bool(res.get("ok", false)):
		_set_status(_t("mg.farming.planted", "已播种") + "：" + _crop_name(_selected_crop), true)
	else:
		_set_status(_plant_error(str(res.get("error", ""))), false)
	_refresh()


func _on_water() -> void:
	if _farming == null:
		return
	UiTheme.play_click(self)
	var res: Dictionary = _farming.water(_selected_plot)
	if bool(res.get("ok", false)):
		_set_status(_t("mg.farming.watered", "已浇水") + "（还需 %d 天）" % MiniUtil.to_int(res.get("required_days", 1), 1), true)
	else:
		_set_status(_water_error(str(res.get("error", ""))), false)
	_refresh()


func _on_advance() -> void:
	if _farming == null:
		return
	UiTheme.play_click(self)
	var events: Array = _farming.advance_day(1)
	if events.is_empty():
		_set_status(_t("mg.farming.not_mature", "还没成熟"), false)
	else:
		var names: Array = []
		for ev in events:
			names.append(str(ev.get("name", "")))
		_set_status(_t("mg.farming.matured", "成熟了") + "：" + "、".join(names), true)
	_refresh()


func _on_harvest() -> void:
	if _farming == null:
		return
	UiTheme.play_click(self)
	var res: Dictionary = _farming.harvest(_selected_plot)
	if bool(res.get("ok", false)):
		var applied: Dictionary = _hub.grant_harvest(res)
		var items: Dictionary = applied.get("items", {})
		var parts: Array = []
		for cid in items.keys():
			parts.append("%s ×%d" % [_crop_name(str(cid)), MiniUtil.to_int(items[cid], 0)])
		_set_status(_t("mg.farming.harvested", "收获入库") + "：" + "、".join(parts), true)
	else:
		_set_status(_harvest_error(str(res.get("error", ""))), false)
	_refresh()


# ============================================================ 刷新

func _refresh() -> void:
	if _farming == null:
		return
	var state: Dictionary = _farming.get_state()
	var day := MiniUtil.to_int(state.get("day", 1), 1)
	_day_label.text = _t("mg.farming.day", "第 %d 天") % day

	# 地块卡片
	for child in _plot_grid.get_children():
		child.queue_free()
	_plot_buttons.clear()
	var plot_count := MiniUtil.to_int(state.get("plot_count", 6), 6)
	for i in range(plot_count):
		var plot: Dictionary = _farming.get_plot(i)
		var crop_id := str(plot.get("crop_id", ""))
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(300, 86)
		btn.add_theme_constant_override("outline_size", 2)
		var selected := i == _selected_plot
		UiTheme.style_button(btn, 18, selected, 40.0)
		btn.text = _plot_text(i, plot)
		btn.pressed.connect(_on_plot_pressed.bind(i))
		_plot_grid.add_child(btn)
		_plot_buttons.append(btn)

	# 种子按钮
	for child in _seed_row.get_children():
		child.queue_free()
	_seed_buttons.clear()
	var seeds: Dictionary = state.get("seeds", {})
	var table: Array = _farming.get_crop_table()
	if table.is_empty():
		var none := UiTheme.make_label(_t("mg.farming.no_seeds", "暂无种子"), 18, Color(UiTheme.MIST, 0.7))
		_seed_row.add_child(none)
	else:
		for crop in table:
			var cid := str(crop.get("id", ""))
			var count := MiniUtil.to_int(seeds.get(cid, 0), 0)
			var btn := UiTheme.make_button("%s ×%d" % [str(crop.get("name", "")), count], 18)
			btn.disabled = count <= 0
			var selected := cid == _selected_crop
			if selected:
				UiTheme.style_button(btn, 18, true, 40.0)
			btn.pressed.connect(_on_seed_pressed.bind(cid))
			_seed_row.add_child(btn)
			_seed_buttons[cid] = btn

	# 选中作物不在种子里时清空
	if _selected_crop != "" and MiniUtil.to_int(seeds.get(_selected_crop, 0), 0) <= 0:
		_selected_crop = ""


func _plot_text(i: int, plot: Dictionary) -> String:
	var crop_id := str(plot.get("crop_id", ""))
	var title := _t("mg.farming.plot", "地块 %d") % (i + 1)
	if crop_id == "":
		return title + "\n" + _t("mg.farming.empty", "空地")
	var ready := bool(plot.get("ready", false))
	var growth := MiniUtil.to_int(plot.get("growth", 0), 0)
	var need: int = _farming.required_days(i)
	var stage := _t("mg.farming.ready", "已成熟") if ready else "%d/%d 天" % [growth, need]
	return title + "\n" + _crop_name(crop_id) + " · " + stage


func _on_plot_pressed(i: int) -> void:
	UiTheme.play_click(self)
	_selected_plot = i
	_refresh()


func _on_seed_pressed(crop_id: String) -> void:
	UiTheme.play_click(self)
	_selected_crop = crop_id
	_refresh()


func _crop_name(crop_id: String) -> String:
	for crop in _farming.get_crop_table():
		if str(crop.get("id", "")) == crop_id:
			return str(crop.get("name", ""))
	return crop_id


func _set_status(text: String, ok: bool) -> void:
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", UiTheme.GOLD if ok else Color("#E07A6A"))


func _plant_error(err: String) -> String:
	match err:
		"no_seeds": return _t("mg.farming.no_seeds", "种子不够")
		"plot_occupied": return _t("mg.farming.occupied", "这块地已经种了")
		"unknown_crop": return _t("mg.farming.unknown_crop", "不认识这种作物")
		"plot_out_of_range": return _t("mg.farming.bad_plot", "地块不存在")
	return err


func _water_error(err: String) -> String:
	match err:
		"empty_plot": return _t("mg.farming.empty", "空地没东西可浇")
		"already_mature": return _t("mg.farming.ready", "已经成熟了")
		"water_cap_reached": return _t("mg.farming.water_cap", "水浇够了")
	return err


func _harvest_error(err: String) -> String:
	match err:
		"empty_plot": return _t("mg.farming.empty", "空地没东西可收")
		"not_mature": return _t("mg.farming.not_mature", "还没成熟")
	return err


func _t(key: String, fallback: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt != null and dt.has_method("t"):
		return dt.call("t", key, fallback)
	return fallback
