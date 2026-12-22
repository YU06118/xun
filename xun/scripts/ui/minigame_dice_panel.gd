## M5-S5 酒令大话骰面板（副玩法三件套之三）
## 按钮转发到 EXT-03 liar_dice.gd 纯逻辑；喊斋规则、清点、借款与利酒计数全部来自模块。
## 结算由中枢幂等回冲浮生钱（不穿负），欠债 / 利酒镜像到 flags；NPC 回合由面板内置简单 AI 驱动。

extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

## NPC 回合行动延迟（秒）；仅表现层节奏，规则判定归模块
const NPC_THINK_DELAY: float = 1.0

var _hub: MinigameHub = null

var _npc_buttons: Array = []
var _npc_list_box: VBoxContainer
var _bet_label: Label
var _dice_label: Label
var _bid_label: Label
var _turn_label: Label
var _status_label: Label
var _debt_label: Label
var _qty_picker: OptionButton
var _face_picker: OptionButton
var _start_btn: Button
var _bid_btn: Button
var _challenge_btn: Button
var _repay_btn: Button

var _selected_npc: String = ""
var _npc_timer: float = 0.0


func setup(hub: MinigameHub) -> void:
	_hub = hub


func _ready() -> void:
	_build()


func _build() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	_npc_list_box = VBoxContainer.new()
	_npc_list_box.add_theme_constant_override("separation", 6)
	box.add_child(_npc_list_box)

	_bet_label = UiTheme.make_label("", 19, UiTheme.PAPER_DIM)
	box.add_child(_bet_label)
	_dice_label = UiTheme.make_label("", 20, UiTheme.MOON)
	box.add_child(_dice_label)
	_bid_label = UiTheme.make_label("", 20, UiTheme.GOLD_BRIGHT)
	box.add_child(_bid_label)
	_turn_label = UiTheme.make_label("", 18, UiTheme.MIST)
	box.add_child(_turn_label)

	var pick_row := HBoxContainer.new()
	pick_row.add_theme_constant_override("separation", 12)
	box.add_child(pick_row)
	pick_row.add_child(UiTheme.make_label(_loc("mg.dice.quantity", "个数"), 18, UiTheme.PAPER_DIM))
	_qty_picker = OptionButton.new()
	for q in range(1, 11):
		_qty_picker.add_item(str(q))
	_qty_picker.select(0)
	pick_row.add_child(_qty_picker)
	pick_row.add_child(UiTheme.make_label(_loc("mg.dice.face", "点数"), 18, UiTheme.PAPER_DIM))
	_face_picker = OptionButton.new()
	for f in range(1, 7):
		_face_picker.add_item(str(f))
	_face_picker.select(2)
	pick_row.add_child(_face_picker)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	box.add_child(btn_row)
	_start_btn = UiTheme.make_button(_loc("mg.dice.start", "开局"), 22)
	_start_btn.pressed.connect(_on_start)
	btn_row.add_child(_start_btn)
	_bid_btn = UiTheme.make_button(_loc("mg.dice.bid", "喊价"), 22)
	_bid_btn.pressed.connect(_on_bid)
	btn_row.add_child(_bid_btn)
	_challenge_btn = UiTheme.make_accent_button(_loc("mg.dice.challenge", "开盅"), 22)
	_challenge_btn.pressed.connect(_on_challenge)
	btn_row.add_child(_challenge_btn)

	var repay_row := HBoxContainer.new()
	repay_row.add_theme_constant_override("separation", 16)
	box.add_child(repay_row)
	_repay_btn = UiTheme.make_button(_loc("mg.dice.repay", "还款"), 22)
	_repay_btn.pressed.connect(_on_repay)
	repay_row.add_child(_repay_btn)

	_status_label = UiTheme.make_label("", 19, UiTheme.PAPER_DIM)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status_label)
	_debt_label = UiTheme.make_label("", 17, UiTheme.MIST)
	box.add_child(_debt_label)


func refresh() -> void:
	if _hub == null:
		return
	_refresh_npc_list()
	_render()


func _npc_rows() -> Array:
	return _hub.dice.get_npc_table()


func _npc_row(npc_id: String) -> Dictionary:
	for row in _npc_rows():
		if str(row.get("npc_id", "")) == npc_id:
			return row
	return {}


func _refresh_npc_list() -> void:
	for c in _npc_list_box.get_children():
		c.queue_free()
	_npc_buttons.clear()
	for row in _npc_rows():
		var npc_id := str(row.get("npc_id", ""))
		var locked: bool = not _hub.dice.can_continue(npc_id)
		var btn := UiTheme.make_button(str(row.get("display_name", npc_id)), 19)
		btn.name = "Npc_" + npc_id
		btn.disabled = locked
		btn.pressed.connect(_on_npc_pressed.bind(npc_id))
		_npc_list_box.add_child(btn)
		_npc_buttons.append(btn)
		if npc_id == _selected_npc:
			btn.modulate = Color(1.0, 0.92, 0.7)


func _on_npc_pressed(npc_id: String) -> void:
	_selected_npc = npc_id
	_refresh_npc_list()
	_status_label.text = ""


func _render() -> void:
	if _hub == null:
		return
	var state: Dictionary = _hub.dice.get_state()
	var active := bool(state.get("active", false))
	var npc_id := str(state.get("npc_id", ""))
	if npc_id == "":
		npc_id = _selected_npc
	var row := _npc_row(npc_id)
	if not row.is_empty():
		_bet_label.text = _fmt(_loc("mg.dice.bet", "赌注 {n}"), {"n": int(row.get("bet_coins", 10))})
	else:
		_bet_label.text = ""
	var dice: Array = state.get("player_dice", [])
	_dice_label.text = _loc("mg.dice.your_dice", "你的骰") + "：" + " ".join(dice.map(func(d: Variant): return str(d)))
	var bid: Dictionary = state.get("current_bid", {})
	if bid.is_empty():
		_bid_label.text = _fmt(_loc("mg.dice.bid_text", "{q} 个 {f} 点"), {"q": 0, "f": 0})
	else:
		_bid_label.text = _fmt(_loc("mg.dice.bid_text", "{q} 个 {f} 点"), {
			"q": int(bid.get("quantity", 0)), "f": int(bid.get("face", 0)),
		})
	var your_turn := bool(state.get("player_turn", true))
	_turn_label.text = _loc("mg.dice.turn_you", "轮到你") if your_turn else _loc("mg.dice.turn_npc", "轮到对方")
	_start_btn.disabled = active
	_bid_btn.disabled = not (active and your_turn)
	_challenge_btn.disabled = not (active and your_turn and not bid.is_empty())
	var debt := int(state.get("debt", 0))
	var wines := int(state.get("interest_wines_owed", 0))
	_repay_btn.disabled = debt <= 0 and wines <= 0
	if debt > 0 or wines > 0:
		_debt_label.text = _fmt(_loc("mg.dice.debt", "欠债 {n} 浮生钱 · 利酒 {m} 坛"), {"n": debt, "m": wines})
	else:
		_debt_label.text = ""


func _on_start() -> void:
	if _hub == null or _selected_npc == "":
		return
	var row := _npc_row(_selected_npc)
	if row.is_empty():
		_status_label.text = _loc("mg.dice.reject_unknown_npc", "对手不存在")
		return
	if not _hub.dice.can_continue(_selected_npc):
		_status_label.text = _loc("mg.dice.locked", "已输满三次，离桌吧")
		return
	var money: int = _hub.get_money()
	_hub.dice.set_player_coins(money)
	var r: Dictionary = _hub.dice.start_match(_selected_npc, int(row.get("bet_coins", 10)), "zhai")
	if not bool(r.get("ok", false)):
		_status_label.text = _dice_error(str(r.get("error", "")))
		return
	_npc_timer = 0.0
	_status_label.text = ""
	_refresh_npc_list()
	_render()


func _on_bid() -> void:
	if _hub == null:
		return
	var qty := _qty_picker.selected + 1
	var face := _face_picker.selected + 1
	var r: Dictionary = _hub.dice.make_bid(true, qty, face)
	if not bool(r.get("ok", false)):
		_status_label.text = _dice_error(str(r.get("error", "")))
		return
	_status_label.text = ""
	_render()


func _on_challenge() -> void:
	if _hub == null:
		return
	var r: Dictionary = _hub.dice.challenge(true)
	if not bool(r.get("ok", false)):
		_status_label.text = _dice_error(str(r.get("error", "")))
		return
	_hub.settle_dice(r)
	_show_result(r)
	_refresh_npc_list()
	_render()


func _on_repay() -> void:
	if _hub == null:
		return
	var r: Dictionary = _hub.repay_debt()
	if not bool(r.get("ok", false)):
		_status_label.text = _repay_error(str(r.get("reason", "")))
	else:
		_status_label.text = _fmt(_loc("mg.dice.repay_ok", "还款结清：浮生钱 {n} · 利酒 {m} 坛"), {
			"n": int(r.get("debt_paid", 0)), "m": int(r.get("wines_paid", 0)),
		})
	_refresh_npc_list()
	_render()


func _repay_error(reason: String) -> String:
	match reason:
		"no_debt": return _loc("mg.dice.repay_no_debt", "没有欠款")
		"insufficient_money": return _loc("mg.dice.repay_poor", "浮生钱不够还债")
	return reason


func _show_result(r: Dictionary) -> void:
	if str(r.get("winner", "")) == "player":
		_status_label.text = _fmt(_loc("mg.dice.win", "你赢了，浮生钱 +{n}"), {"n": int(r.get("coin_delta", 0))})
	else:
		_status_label.text = _fmt(_loc("mg.dice.lose", "你输了，浮生钱 -{n}"), {"n": absi(int(r.get("coin_delta", 0)))})
	if int(r.get("debt_delta", 0)) > 0:
		_status_label.text += "　" + _loc("mg.dice.interest", "利息一坛酒已记账")


func _process(delta: float) -> void:
	if not visible or _hub == null:
		return
	var state: Dictionary = _hub.dice.get_state()
	if not bool(state.get("active", false)) or bool(state.get("player_turn", true)):
		_npc_timer = 0.0
		return
	_npc_timer += delta
	if _npc_timer < NPC_THINK_DELAY:
		return
	_npc_timer = 0.0
	_npc_act()


func _npc_act() -> void:
	var bid: Dictionary = _hub.dice.get_current_bid()
	if bid.is_empty():
		# 首轮由 NPC 先喊：1 个 3 点
		var r: Dictionary = _hub.dice.make_bid(false, 1, 3)
		if not bool(r.get("ok", false)):
			_hub.dice.challenge(false)
		_render()
		return
	# 简单 AI：一半抬价、一半开盅；抬价先试个数 +1，再试同个数大点
	var total: int = _hub.dice.get_player_dice().size() + _hub.dice.get_npc_dice().size()
	var raise: bool = total % 2 == 0
	if raise:
		var q := int(bid.get("quantity", 0)) + 1
		var f := int(bid.get("face", 0))
		var r: Dictionary = _hub.dice.make_bid(false, q, f)
		if not bool(r.get("ok", false)):
			r = _hub.dice.make_bid(false, int(bid.get("quantity", 0)), f + 1)
		if not bool(r.get("ok", false)):
			_settle_npc_challenge()
	else:
		_settle_npc_challenge()
	_render()


func _settle_npc_challenge() -> void:
	var r: Dictionary = _hub.dice.challenge(false)
	if bool(r.get("ok", false)):
		_hub.settle_dice(r)
		_show_result(r)


func _dice_error(err: String) -> String:
	match err:
		"no_active_match": return _loc("mg.dice.no_match", "还没开局")
		"not_your_turn": return _loc("mg.dice.turn_npc", "轮到对方")
		"quantity_out_of_range": return _loc("mg.dice.reject_quantity", "个数越界")
		"face_out_of_range": return _loc("mg.dice.reject_face", "点数越界")
		"bid_not_higher": return _loc("mg.dice.reject_low", "喊法不够大")
		"no_bid_to_challenge": return _loc("mg.dice.reject_no_bid", "还没人喊价")
		"unknown_npc": return _loc("mg.dice.reject_unknown_npc", "对手不存在")
		"invalid_bet": return _loc("mg.dice.reject_bet", "赌注非法")
		"invalid_mode": return _loc("mg.dice.reject_mode", "模式非法")
	return err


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
