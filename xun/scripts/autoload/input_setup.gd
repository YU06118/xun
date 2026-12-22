class_name InputSetup
extends RefCounted
## 输入映射初始化：在代码里注册键位，避免 project.godot 手写事件序列出错。
## 设计书 7.1 / 12.2 M0：move_* / attack / skill_1-3 / ultimate / block / press_line /
## dodge / jump / item_1-4 / interact / system_panel / map / pause。
## 每个动作同时建键鼠与手柄事件；重复调用幂等，不重复添加事件。

# —— 键鼠默认键位（7.1 表；jump 未在 7.1 列明，默认 K，可在设置里重绑，待哲确认）——
const _KEY_ACTIONS: Dictionary = {
	"move_up": KEY_W,
	"move_down": KEY_S,
	"move_left": KEY_A,
	"move_right": KEY_D,
	"skill_1": KEY_Q,
	"skill_2": KEY_E,
	"skill_3": KEY_R,
	"ultimate": KEY_X,
	"block": KEY_SHIFT,
	"press_line": KEY_C,
	"dodge": KEY_SPACE,
	"jump": KEY_K,
	"item_1": KEY_1,
	"item_2": KEY_2,
	"item_3": KEY_3,
	"item_4": KEY_4,
	"interact": KEY_F,
	"system_panel": KEY_TAB,
	"map": KEY_M,
	"pause": KEY_ESCAPE,
	# E1/E2 客座职业机制：C 换脸 / V 开炉；不占常规技能键与快捷栏 1–4
	# 注意：C 同时是压祟句（press_line）默认键，两个动作都会触发，键位冲突待哲确认
	"face_change": KEY_C,
	"fire_furnace": KEY_V,
}

# —— 手柄默认按键（7.1 表，Godot 4 手柄常量）——
# A=0 B=1 X=2 Y=3 Back=4 Guide=5 Start=6 LStick=7 RStick=8 LB=9 RB=10
const _JOY_BUTTON_ACTIONS: Dictionary = {
	"attack": JOY_BUTTON_A,
	"skill_1": JOY_BUTTON_X,
	"skill_2": JOY_BUTTON_Y,
	"skill_3": JOY_BUTTON_RIGHT_SHOULDER,
	"ultimate": JOY_BUTTON_RIGHT_STICK,   # R3 按下右摇杆（v1.13：大招从 LB 改到 R3）
	"block": JOY_BUTTON_LEFT_SHOULDER,      # LB 格挡
	"dodge": JOY_BUTTON_B,
	"item_1": JOY_BUTTON_DPAD_UP,
	"item_2": JOY_BUTTON_DPAD_LEFT,
	"item_3": JOY_BUTTON_DPAD_DOWN,
	"item_4": JOY_BUTTON_DPAD_RIGHT,
	"system_panel": JOY_BUTTON_BACK,
	"map": JOY_BUTTON_START,
	"pause": JOY_BUTTON_GUIDE,
}

# —— 手柄轴事件：动作 -> [轴, 方向值] ——
# 左摇杆移动 / 右摇杆朝向 / LT 交互 / RT 压祟句
const _JOY_AXIS_ACTIONS: Dictionary = {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_up": [JOY_AXIS_LEFT_Y, -1.0],
	"move_down": [JOY_AXIS_LEFT_Y, 1.0],
	"aim_left": [JOY_AXIS_RIGHT_X, -1.0],
	"aim_right": [JOY_AXIS_RIGHT_X, 1.0],
	"aim_up": [JOY_AXIS_RIGHT_Y, -1.0],
	"aim_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"interact": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"press_line": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}


static func ensure_actions() -> void:
	for action_name in _KEY_ACTIONS.keys():
		_ensure_action(action_name)
		_add_key_event(action_name, int(_KEY_ACTIONS[action_name]))
	# 鼠标左键：普攻
	_ensure_action("attack")
	_add_mouse_event("attack", MOUSE_BUTTON_LEFT)
	for action_name in _JOY_BUTTON_ACTIONS.keys():
		_ensure_action(action_name)
		_add_joy_button_event(action_name, int(_JOY_BUTTON_ACTIONS[action_name]))
	for action_name in _JOY_AXIS_ACTIONS.keys():
		_ensure_action(action_name)
		var pair: Array = _JOY_AXIS_ACTIONS[action_name]
		_add_joy_axis_event(action_name, int(pair[0]), float(pair[1]))
	# 客座 3 个临时上阵位：Alt+Q / Alt+E / Alt+R（手柄 LT+X/Y/RB 预留）
	var guest_keys: Dictionary = {"guest_slot_1": KEY_Q, "guest_slot_2": KEY_E, "guest_slot_3": KEY_R}
	for action_name in guest_keys.keys():
		_ensure_action(action_name)
		_add_key_event(action_name, int(guest_keys[action_name]), true)


static func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


static func _add_key_event(action: String, keycode: int, alt_pressed: bool = false) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and ev.physical_keycode == keycode and ev.alt_pressed == alt_pressed:
			return  # 幂等：已存在同键事件
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.alt_pressed = alt_pressed
	InputMap.action_add_event(action, ev)


static func _add_mouse_event(action: String, button: int) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventMouseButton and ev.button_index == button:
			return
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


static func _add_joy_button_event(action: String, button: int) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and ev.button_index == button:
			return
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


static func _add_joy_axis_event(action: String, axis: int, axis_value: float) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and ev.axis == axis and is_equal_approx(float(ev.axis_value), axis_value):
			return
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = axis_value
	InputMap.action_add_event(action, ev)
