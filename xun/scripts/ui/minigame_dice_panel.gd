extends Control
## M5 酒令大话骰面板：选对手 → 叫价/开盅 → 结算浮生钱；胜负与欠账记入中枢。
## 骰局规则与判定全部来自 EXT-03 liar_dice.gd；NPC 行为为本面板内置的简单 AI。

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const MiniUtil := preload("res://scripts/minigames/minigame_rng.gd")

var _hub: RefCounted = null
var _dice: RefCounted = null

var _selected_npc: String = ""
var _bid_qty: int = 1
var _bid_face: int = 2
var _ai_timer: float = 0.0
var _last_result: Dictionary = {}

var _npc_row: HBoxContainer
var _player_dice_label: Label
var _npc_dice_label: Label
var _bid_label: Label
var _result_label: Label
var _debt_label: Label
var _action_row: HBoxContainer
var _face_buttons: Dictionary = {}


func attach(hub: RefCounted) -> void:
	_hub = hub
	_dice = hub.dice
	# 把当前浮生钱同步进骰局池子；结算时再按 coin_delta 回冲（不为负）
	var gs: Node = hub.game_state
	if gs != null:
		_dice.set_player_coins(MiniUtil.to_int(gs.flags.get("money", 0), 0))
	_last_result = {}
	_refresh()


func _ready() -> void:
	_build()
	_refresh()


func _build() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	_npc_row = HBoxContainer.new()
	_npc_row.add_theme_constant_override("separation", 10)
	root.add_child(_npc_row)

	var dice_row := HBoxContainer.new()
	dice_row.add_theme_constant_override("separation", 16)
	root.add_child(dice_row)
	_player_dice_label = UiTheme.make_label("", 20, UiTheme.MOON)
	dice_row.add_child(_player_dice_label)
	_npc_dice_label = UiTheme.make_label("", 20, Color(UiTheme.MIST, 0.85))
	dice_row.add_child(_npc_dice_label)

	_bid_label = UiTheme.make_label("", 19, Color(UiTheme.GOLD, 0.9))
	root.add_child(_bid_label)

	var face_row := HBoxContainer.new()
	face_row.add_theme_constant_override("separation", 8)
	root.add_child(face_row)
	for face in range(1, 7):
		var fb: Button = UiTheme.make_button(str(face), 20)
		fb.custom_minimum_size = Vector2(64, 48)
		fb.pressed.connect(_on_face_pressed.bind(face))
		face_row.add_child(fb)
		_face_buttons[face] = fb

	var qty_row := HBoxContainer.new()
	qty_row.add_theme_constant_override("separation", 10)
	root.add_child(qty_row)
	var minus: Button = UiTheme.make_button("−", 20)
	minus.custom_minimum_size = Vector2(56, 48)
	minus.pressed.connect(_on_qty_minus)
	qty_row.add_child(minus)
	var qty_label: Label = UiTheme.make_label("", 20, UiTheme.GOLD_BRIGHT)
	qty_label.name = "QtyLabel"
	qty_label.custom_minimum_size = Vector2(90, 0)
	qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qty_row.add_child(qty_label)
	_face_buttons["qty_label"] = qty_label
	var plus: Button = UiTheme.make_button("＋", 20)
	plus.custom_minimum_size = Vector2(56, 48)
	plus.pressed.connect(_on_qty_plus)
	qty_row.add_child(plus)

	_action_row = HBoxContainer.new()
	_action_row.add_theme_constant_override("separation", 12)
	root.add_child(_action_row)
	var bid_btn: Button = UiTheme.make_accent_button(_t("mg.dice.bid", "喊价"), 20)
	bid_btn.custom_minimum_size = Vector2(170, 52)
	bid_btn.pressed.connect(_on_bid)
	_action_row.add_child(bid_btn)
	var challenge_btn: Button = UiTheme.make_button(_t("mg.dice.challenge", "开盅"), 20)
	challenge_btn.custom_minimum_size = Vector2(170, 52)
	challenge_btn.pressed.connect(_on_challenge)
	_action_row.add_child(challenge_btn)

	_debt_label = UiTheme.make_label("", 17, Color("#E07A6A"))
	root.add_child(_debt_label)
	_result_label = UiTheme.make_label("", 19, UiTheme.MOON)
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_result_label)


func _process(delta: float) -> void:
	if not visible or _dice == null:
		return
	var state: Dictionary = _dice.get_state()
	if bool(state.get("active", false)) and not bool(state.get("player_turn", true)):
		_ai_timer += delta
		if _ai_timer >= 0.8:
			_ai_timer = 0.0
			_npc_act()


# ============================================================ 操作

func _on_face_pressed(face: int) -> void:
	UiTheme.play_click(self)
	_bid_face = face
	_refresh()


func _on_qty_minus() -> void:
	_bid_qty = maxi(1, _bid_qty - 1)
	_refresh()


func _on_qty_plus() -> void:
	var total: int = _dice.get_player_dice().size() + _dice.get_npc_dice().size()
	_bid_qty = mini(maxi(1, total), _bid_qty + 1)
	_refresh()


func _on_bid() -> void:
	if _dice == null:
		return
	UiTheme.play_click(self)
	var res: Dictionary = _dice.make_bid(true, _bid_qty, _bid_face)
	if not bool(res.get("ok", false)):
		_set_result(_bid_error(str(res.get("error", ""))), false)
	_refresh()


func _on_challenge() -> void:
	if _dice == null:
		return
	UiTheme.play_click(self)
	var res: Dictionary = _dice.challenge(true)
	if bool(res.get("ok", false)):
		_settle(res)
	else:
		_set_result(_bid_error(str(res.get("error", ""))), false)
	_refresh()


func _start_match(npc_id: String) -> void:
	var npc: Dictionary = _find_npc(npc_id)
	if npc.is_empty():
		return
	var bet: int = MiniUtil.to_int(npc.get("bet_coins", 10), 10)
	var res: Dictionary = _dice.start_match(npc_id, bet, "zhai")
	if bool(res.get("ok", false)):
		_selected_npc = npc_id
		_last_result = {}
		_result_label.text = ""
	else:
		_set_result(_bid_error(str(res.get("error", ""))), false)
	_refresh()


func _settle(result: Dictionary) -> void:
	_last_result = result
	var applied: Dictionary = _hub.settle_dice(result)
	var winner: String = str(result.get("winner", ""))
	var delta: int = MiniUtil.to_int(applied.get("coin_delta", 0), 0)
	var after: int = MiniUtil.to_int(applied.get("money_after", 0), 0)
	var actual: int = MiniUtil.to_int(result.get("actual_count", 0), 0)
	var qty: int = MiniUtil.to_int(result.get("bid_quantity", 0), 0)
	var face: int = MiniUtil.to_int(result.get("bid_face", 1), 1)
	var head: String = _t("mg.dice.win", "你赢了") if winner == "player" else _t("mg.dice.lose", "你输了")
	var sign: String = "+" if delta >= 0 else ""
	_set_result("%s　浮生钱 %s%d（余 %d）　喊 %d 个 %d，实出 %d" % [
		head, sign, delta, after, qty, face, actual], winner == "player")


# ============================================================ NPC 简单 AI

func _npc_act() -> void:
	var state: Dictionary = _dice.get_state()
	if not bool(state.get("active", false)):
		return
	var bid: Dictionary = state.get("current_bid", {})
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if bid.is_empty() or rng.randf() < 0.45:
		var cr: Dictionary = _dice.challenge(false)
		if bool(cr.get("ok", false)):
			_settle(cr)
		return
	var qty: int = MiniUtil.to_int(bid.get("quantity", 1), 1)
	var face: int = MiniUtil.to_int(bid.get("face", 1), 1)
	if face >= 6:
		qty += 1
		face = 2
	elif rng.randf() < 0.5:
		face += 1
	else:
		qty += 1
	var b: Dictionary = _dice.make_bid(false, qty, face)
	if not bool(b.get("ok", false)):
		var cr2: Dictionary = _dice.challenge(false)
		if bool(cr2.get("ok", false)):
			_settle(cr2)


# ============================================================ 刷新

func _refresh() -> void:
	if _dice == null:
		return
	var state: Dictionary = _dice.get_state()

	# 对手按钮
	for child in _npc_row.get_children():
		child.queue_free()
	for npc in _dice.get_npc_table():
		var nid: String = str(npc.get("npc_id", ""))
		var can: bool = _dice.can_continue(nid)
		var btn: Button = UiTheme.make_button("%s　注 %d" % [str(npc.get("display_name", "")), MiniUtil.to_int(npc.get("bet_coins", 10), 10)], 18)
		btn.disabled = not can
		btn.custom_minimum_size = Vector2(220, 56)
		if nid == _selected_npc:
			UiTheme.style_button(btn, 18, true, 40.0)
		btn.pressed.connect(_on_npc_pressed.bind(nid))
		_npc_row.add_child(btn)

	# 骰子展示
	var pd: Array = _dice.get_player_dice()
	_player_dice_label.text = _t("mg.dice.your_dice", "你的骰子") + "：" + _dice_text(pd)
	var active: bool = bool(state.get("active", false))
	if active:
		var nd: Array = _dice.get_npc_dice()
		_npc_dice_label.text = _t("mg.dice.npc_dice", "对手骰子") + "：" + _dice_text(nd)
	else:
		_npc_dice_label.text = _t("mg.dice.npc_dice", "对手骰子") + "：？？？"

	# 喊价行
	var bid: Dictionary = state.get("current_bid", {})
	if bid.is_empty():
		_bid_label.text = _t("mg.dice.bid_hint", "还没人喊价，你来定")
	else:
		var bid_fmt: String = _t("mg.dice.current_bid", "当前喊价") + "：%d 个 %d"
		_bid_label.text = bid_fmt % [
			MiniUtil.to_int(bid.get("quantity", 0), 0), MiniUtil.to_int(bid.get("face", 1), 1)]

	# 表情按钮选中态
	for face in range(1, 7):
		var fb: Button = _face_buttons.get(face, null)
		if fb != null:
			UiTheme.style_button(fb, 20, face == _bid_face, 40.0)
	var ql: Label = _face_buttons.get("qty_label", null)
	if ql != null:
		ql.text = str(_bid_qty)

	# 欠账
	var debt: int = _dice.get_debt()
	var wines: int = _dice.get_interest_wines_owed()
	if debt > 0:
		var debt_fmt: String = _t("mg.dice.debt", "欠账") + " %d · " + _t("mg.dice.debt_wine", "利酒") + " %d 坛"
		_debt_label.text = debt_fmt % [debt, wines]
	else:
		_debt_label.text = ""

	# 操作按钮可用性
	var your_turn: bool = active and bool(state.get("player_turn", true))
	for child in _action_row.get_children():
		if child is Button:
			(child as Button).disabled = not your_turn


func _on_npc_pressed(npc_id: String) -> void:
	UiTheme.play_click(self)
	_start_match(npc_id)


func _find_npc(npc_id: String) -> Dictionary:
	for npc in _dice.get_npc_table():
		if str(npc.get("npc_id", "")) == npc_id:
			return npc
	return {}


func _dice_text(dice: Array) -> String:
	var parts: Array = []
	for d in dice:
		parts.append(str(MiniUtil.to_int(d, 1)))
	return " ".join(parts)


func _set_result(text: String, ok: bool) -> void:
	_result_label.text = text
	_result_label.add_theme_color_override("font_color", UiTheme.GOLD if ok else Color("#E07A6A"))


func _bid_error(err: String) -> String:
	match err:
		"no_active_match": return _t("mg.dice.no_match", "先选对手开局")
		"not_your_turn": return _t("mg.dice.not_turn", "还没轮到你")
		"quantity_out_of_range": return _t("mg.dice.qty_bad", "个数超出范围")
		"face_out_of_range": return _t("mg.dice.face_bad", "点数超出范围")
		"bid_not_higher": return _t("mg.dice.bid_low", "喊得比上家低")
		"no_bid_to_challenge": return _t("mg.dice.no_bid", "还没人喊价")
	return err


func _t(key: String, fallback: String) -> String:
	var dt := get_node_or_null("/root/DataTables")
	if dt != null and dt.has_method("t"):
		return dt.call("t", key, fallback)
	return fallback
