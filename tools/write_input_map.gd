# 一次性工具：把运行时默认按键写进 project.godot 的 [input]，便于在编辑器里改键。
# 运行：godot --headless --path . --script res://tools/write_input_map.gd
extends SceneTree

const KEY_ACTIONS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE, KEY_UP, KEY_K],
	"dash": [KEY_SHIFT, KEY_L],
	"light": [KEY_J],
	"heavy": [], # 重击走长按普攻；此动作仅保留手柄 Y 作调试。
	"down": [KEY_S, KEY_DOWN],
	"skill": [KEY_U],
	"special": [KEY_I],
	"inventory": [KEY_B],
	"map": [KEY_M],
	"block": [KEY_Q],
	"interact": [KEY_E],
	"restart": [KEY_R],
	"debug_toggle": [KEY_F1],
	"debug_collisions": [KEY_F2],
	"debug_invuln": [KEY_F3],
	"debug_kill": [KEY_F4],
}

const PAD_ACTIONS := {
	"move_left": [JOY_BUTTON_DPAD_LEFT],
	"move_right": [JOY_BUTTON_DPAD_RIGHT],
	"jump": [JOY_BUTTON_A],
	"dash": [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_B],
	"light": [JOY_BUTTON_X],
	"heavy": [JOY_BUTTON_Y],
	"down": [JOY_BUTTON_DPAD_DOWN],
	"skill": [JOY_BUTTON_LEFT_SHOULDER],
	"special": [JOY_BUTTON_BACK],
}


func _initialize() -> void:
	for action in KEY_ACTIONS:
		var events: Array = []
		for key in KEY_ACTIONS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			events.append(event)
		for button in PAD_ACTIONS.get(action, []):
			var pad := InputEventJoypadButton.new()
			pad.button_index = button
			events.append(pad)
		ProjectSettings.set_setting("input/" + action, {"deadzone": 0.5, "events": events})

	var err := ProjectSettings.save()
	print("input map saved, err=%d" % err)
	quit(0 if err == OK else 1)
