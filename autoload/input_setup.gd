# 默认输入映射。全部走 InputMap，后续可加键位重映射界面。
extends Node

const ACTIONS := {
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"jump": [KEY_SPACE, KEY_UP, KEY_K],
	&"dash": [KEY_SHIFT, KEY_L],
	&"light": [KEY_J],
	&"heavy": [], # 重击走长按普攻；此动作仅保留手柄 Y 作调试。
	&"down": [KEY_S, KEY_DOWN],
	&"skill": [KEY_U],
	&"special": [KEY_I],
	&"inventory": [KEY_B],
	&"map": [KEY_M],
	&"block": [KEY_Q],
	&"interact": [KEY_E],
	&"restart": [KEY_R],
	&"debug_toggle": [KEY_F1],
	&"debug_collisions": [KEY_F2],
	&"debug_invuln": [KEY_F3],
	&"debug_kill": [KEY_F4],
	&"debug_spawn": [KEY_F5],
	&"debug_force_move": [KEY_F6],
}

const PAD_ACTIONS := {
	&"move_left": [JOY_BUTTON_DPAD_LEFT],
	&"move_right": [JOY_BUTTON_DPAD_RIGHT],
	&"jump": [JOY_BUTTON_A],
	&"dash": [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_B],
	&"light": [JOY_BUTTON_X],
	&"heavy": [JOY_BUTTON_Y],
	&"down": [JOY_BUTTON_DPAD_DOWN],
	&"skill": [JOY_BUTTON_LEFT_SHOULDER],
	&"special": [JOY_BUTTON_BACK],
}


func _enter_tree() -> void:
	for action: StringName in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		if InputMap.action_get_events(action).is_empty():
			for key in ACTIONS[action]:
				var event := InputEventKey.new()
				event.physical_keycode = key
				InputMap.action_add_event(action, event)

	for action: StringName in PAD_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var has_pad := false
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadButton:
				has_pad = true
				break
		if has_pad:
			continue
		for button in PAD_ACTIONS[action]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
