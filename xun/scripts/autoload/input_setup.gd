class_name InputSetup
extends RefCounted
## 输入映射初始化：在代码里注册键位，避免 project.godot 手写事件序列出错。
## 设计书 12.2：move_* / attack / skill_1-3 / ultimate / dodge / item_1-4 / interact / system_panel / map / pause。


static func ensure_actions() -> void:
	var key_actions: Dictionary = {
		"move_up": KEY_W,
		"move_down": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"skill_1": KEY_Q,
		"skill_2": KEY_E,
		"skill_3": KEY_R,
		"ultimate": KEY_X,
		"dodge": KEY_SPACE,
		"item_1": KEY_1,
		"item_2": KEY_2,
		"item_3": KEY_3,
		"item_4": KEY_4,
		"interact": KEY_F,
		"system_panel": KEY_TAB,
		"map": KEY_M,
		"pause": KEY_ESCAPE,
		# E1/E2 客座职业机制：C 换脸 / V 开炉；不占常规技能键与快捷栏 1–4
		"face_change": KEY_C,
		"fire_furnace": KEY_V,
	}
	# 客座 3 个临时上阵位：Alt+Q / Alt+E / Alt+R（手柄 LT+X/Y/RB 预留）
	var guest_keys: Dictionary = {"guest_slot_1": KEY_Q, "guest_slot_2": KEY_E, "guest_slot_3": KEY_R}
	for action_name in guest_keys.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			var ev := InputEventKey.new()
			ev.physical_keycode = guest_keys[action_name]
			ev.alt_pressed = true
			InputMap.action_add_event(action_name, ev)
	for action_name in key_actions.keys():
		var action: String = action_name
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		if InputMap.action_get_events(action).is_empty():
			var ev := InputEventKey.new()
			ev.physical_keycode = key_actions[action]
			InputMap.action_add_event(action, ev)
	# 鼠标左键：普攻
	if not InputMap.has_action("attack"):
		InputMap.add_action("attack")
	if InputMap.action_get_events("attack").is_empty():
		var mouse_ev := InputEventMouseButton.new()
		mouse_ev.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("attack", mouse_ev)
