## M5-S5 种田面板（副玩法三件套之二）
## 按钮转发到 EXT-03 farming.gd 纯逻辑；生长天数、浇水加成、产量全部来自模块与 CSV。
## 收获产物由中枢幂等入材料库存；未熟 / 空地 / 缺种等拒绝原因映射到面板文案。

extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

var _hub: MinigameHub = null

var _day_label: Label
var _seed_picker: OptionButton
var _plot_buttons: Array = []
var _status_label: Label
var _stock_label: Label
var _plant_btn: Button
var _water_btn: Button
var _advance_btn: Button
var _harvest_btn: Button

var _selected_plot: int = 0


func setup(hub: MinigameHub) -> void:
	_hub = hub


func _ready() -> void:
	_build()


func _build() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	_day_label = UiTheme.make_label("", 22, UiTheme.GOLD_BRIGHT)
	box.add_child(_day_label)

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 12)
	box.add_child(seed_row)
	seed_row.add_child(UiTheme.make_label(_loc("mg.farm.choose_seed", "选种子"), 19, UiTheme.PAPER_DIM))
	_seed_picker = OptionButton.new()
	_seed_picker.item_selected.connect(_on_seed_selected)
	seed_row.add_child(_seed_picker)

	var plot_grid := GridContainer.new()
	plot_grid.columns = 3
	plot_grid.add_theme_constant_override("h_separation", 12)
	plot_grid.add_theme_constant_override("v_separation", 10)
	box.add_child(plot_grid)
	for i in range(6):
		var btn := UiTheme.make_button("", 18)
		btn.name = "Plot%d" % i
		btn.pressed.connect(_on_plot_pressed.bind(i))
		plot_grid.add_child(btn)
		_plot_buttons.append(btn)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	box.add_child(btn_row)
	_plant_btn = UiTheme.make_button(_loc("mg.farm.plant", "播种"), 22)
	_plant_btn.pressed.connect(_on_plant)
	btn_row.add_child(_plant_btn)
	_water_btn = UiTheme.make_button(_loc("mg.farm.water", "浇水"), 22)
	_water_btn.pressed.connect(_on_water)
	btn_row.add_child(_water_btn)
	_advance_btn = UiTheme.make_button(_loc("mg.farm.advance", "歇一日"), 22)
	_advance_btn.pressed.connect(_on_advance)
	btn_row.add_child(_advance_btn)
	_harvest_btn = UiTheme.make_accent_button(_loc("mg.farm.harvest", "收获"), 22)
	_harvest_btn.pressed.connect(_on_harvest)
	btn_row.add_child(_harvest_btn)

	_status_label = UiTheme.make_label("", 19, UiTheme.PAPER_DIM)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status_label)
	_stock_label = UiTheme.make_label("", 17, UiTheme.MIST)
	_stock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_stock_label)


func refresh() -> void:
	if _hub == null:
		return
	_refresh_seed_picker()
	_refresh_plots()
	_refresh_stock()


func _crop_rows() -> Array:
	return _hub.farming.get_crop_table()


func _crop_name(crop_id: String) -> String:
	for row in _crop_rows():
		if str(row.get("id", "")) == crop_id:
			return str(row.get("name", crop_id))
	return crop_id


func _refresh_seed_picker() -> void:
	var seeds: Dictionary = _hub.farming.get_seeds()
	var prev := _selected_seed_id()
	_seed_picker.clear()
	var rows := _crop_rows()
	var pick := -1
	for i in range(rows.size()):
		var crop_id := str(rows[i].get("id", ""))
		var n := int(seeds.get(crop_id, 0))
		if n <= 0:
			continue
		_seed_picker.add_item("%s ×%d" % [str(rows[i].get("name", crop_id)), n])
		_seed_picker.set_item_metadata(_seed_picker.item_count - 1, crop_id)
		if crop_id == prev:
			pick = _seed_picker.item_count - 1
	if _seed_picker.item_count == 0:
		_seed_picker.add_item(_loc("mg.farm.reject_no_seeds", "种子不够"))
	else:
		_seed_picker.select(pick if pick >= 0 else 0)


func _selected_seed_id() -> String:
	if _seed_picker.item_count == 0:
		return ""
	var idx := _seed_picker.selected
	if idx < 0:
		idx = 0
	return str(_seed_picker.get_item_metadata(idx))


func _on_seed_selected(_idx: int) -> void:
	_status_label.text = ""


func _on_plot_pressed(i: int) -> void:
	_selected_plot = i
	_refresh_plots()


func _refresh_plots() -> void:
	var state: Dictionary = _hub.farming.get_state()
	var plots: Array = state.get("plots", [])
	_day_label.text = _fmt(_loc("mg.hub.day", "第 {n} 天"), {"n": int(state.get("day", 1))})
	for i in range(_plot_buttons.size()):
		var btn: Button = _plot_buttons[i]
		var plot: Dictionary = plots[i] if i < plots.size() else {}
		var crop_id := str(plot.get("crop_id", ""))
		if crop_id == "":
			btn.text = _loc("mg.farm.plot_empty", "空地")
		elif bool(plot.get("ready", false)):
			btn.text = _fmt(_loc("mg.farm.plot_ready", "{name} 已成熟"), {"name": _crop_name(crop_id)})
		else:
			var need: int = int(_hub.farming.required_days(i))
			btn.text = _fmt(_loc("mg.farm.plot_growing", "{name} 生长 {g}/{d}"), {
				"name": _crop_name(crop_id),
				"g": int(plot.get("growth", 0)),
				"d": need,
			})
		btn.disabled = crop_id == "" and false
		if i == _selected_plot:
			btn.modulate = Color(1.0, 0.92, 0.7)
		else:
			btn.modulate = Color.WHITE


func _refresh_stock() -> void:
	var seeds: Dictionary = _hub.farming.get_seeds()
	if seeds.is_empty():
		_stock_label.text = _loc("mg.farm.reject_no_seeds", "种子不够")
		return
	var parts: Array = []
	for crop_id in seeds:
		parts.append("%s×%d" % [_crop_name(str(crop_id)), int(seeds[crop_id])])
	_stock_label.text = "种子：" + "、".join(parts)


func _on_plant() -> void:
	if _hub == null:
		return
	var crop_id := _selected_seed_id()
	var r: Dictionary = _hub.farming.plant(_selected_plot, crop_id, 1)
	_status_label.text = _farm_result_text(r, _loc("mg.farm.plant", "播种"))
	refresh()


func _on_water() -> void:
	if _hub == null:
		return
	var r: Dictionary = _hub.farming.water(_selected_plot)
	_status_label.text = _farm_result_text(r, _loc("mg.farm.water", "浇水"))
	refresh()


func _on_advance() -> void:
	if _hub == null:
		return
	var events: Array = _hub.advance_farm_day(1)
	var matured := events.filter(func(e: Dictionary): return str(e.get("event", "")) == "mature")
	if matured.is_empty():
		_status_label.text = _loc("mg.farm.advance", "歇一日")
	else:
		var names := matured.map(func(e: Dictionary): return str(e.get("name", "")))
		_status_label.text = _fmt(_loc("mg.farm.plot_ready", "{name} 已成熟"), {"name": "、".join(names)})
	refresh()


func _on_harvest() -> void:
	if _hub == null:
		return
	var r: Dictionary = _hub.farming.harvest(_selected_plot)
	if not bool(r.get("ok", false)):
		_status_label.text = _farm_result_text(r, _loc("mg.farm.harvest", "收获"))
		refresh()
		return
	var grant: Dictionary = _hub.grant_harvest(r)
	if bool(grant.get("granted", false)):
		var items: Dictionary = grant.get("items", {})
		var parts: Array = []
		for crop_id in items:
			parts.append("%s×%d" % [_crop_name(str(crop_id)), int(items[crop_id])])
		_status_label.text = _fmt(_loc("mg.farm.harvest_ok", "收获入库：{name}×{n}"), {
			"name": str(r.get("name", "")), "n": int(r.get("yield_qty", 1)),
		}) + "（" + "、".join(parts) + "）"
	else:
		_status_label.text = str(grant.get("reason", ""))
	refresh()


func _farm_result_text(r: Dictionary, action: String) -> String:
	if bool(r.get("ok", false)):
		return action + " ✓"
	match str(r.get("error", "")):
		"plot_out_of_range": return _loc("mg.farm.reject_plot", "地块越界")
		"unknown_crop": return _loc("mg.farm.reject_unknown", "未知作物")
		"no_seeds": return _loc("mg.farm.reject_no_seeds", "种子不够")
		"plot_occupied": return _loc("mg.farm.reject_occupied", "这块地已经种了")
		"empty_plot": return _loc("mg.farm.reject_empty", "这块地是空的")
		"already_mature": return _fmt(_loc("mg.farm.plot_ready", "{name} 已成熟"), {"name": ""})
		"not_mature": return _loc("mg.farm.reject_not_mature", "还没熟，不能收")
		"water_cap_reached": return _loc("mg.farm.reject_water_cap", "浇水已到上限")
		"invalid_seed_count": return _loc("mg.farm.reject_unknown", "种子数量非法")
	return str(r.get("error", action))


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
