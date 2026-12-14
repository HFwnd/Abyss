# 焦点组导航（《设计文档》§14.1.4）：
# 方向键 / 摇杆移动（首延迟 0.25 s、之后每 0.08 s 一格），Tab / Shift+Tab 循环，LB·RB 切页，
# 确认 = E / 手柄 A / 鼠标左键。焦点态：1.1 倍 + 米黄边框（由控件自身样式响应 set_focused）。
class_name UIFocus
extends Node

signal confirm_pressed(control: Control)
signal tab_pressed(direction: int)  # +1 下一页 / -1 上一页
signal focus_changed(control: Control)  # 焦点移动（含绑定与循环），供详情面板实时刷新

const REPEAT_FIRST_DELAY := 0.25
const REPEAT_INTERVAL := 0.08
const FOCUS_SCALE := 1.1

var controls: Array[Control] = []
var index := -1
## false = 横向键不消费（交给宿主做分类切换等用途），竖向照常。
var horizontal_enabled := true

var _repeat_direction := 0
var _repeat_timer := 0.0
var _repeat_started := false


func bind(list: Array[Control]) -> void:
	controls = list.duplicate()
	focus(0 if not controls.is_empty() else -1)


func focus(new_index: int) -> void:
	if controls.is_empty():
		index = -1
		return
	index = clampi(new_index, 0, controls.size() - 1)
	_refresh_visuals()


func focused_control() -> Control:
	if index < 0 or index >= controls.size():
		return null
	return controls[index]


func move(direction: Vector2i) -> void:
	if controls.is_empty():
		return
	var new_index := index
	if direction.y < 0:
		new_index -= 1
	elif direction.y > 0:
		new_index += 1
	elif direction.x < 0:
		new_index -= 1
	elif direction.x > 0:
		new_index += 1
	if new_index != index:
		focus(wrapi(new_index, 0, controls.size()))


func _refresh_visuals() -> void:
	for i in controls.size():
		var control := controls[i]
		if control == null or not is_instance_valid(control):
			continue
		control.pivot_offset = control.size * 0.5
		var focused := i == index
		var target_scale := Vector2.ONE * (FOCUS_SCALE if focused else 1.0)
		control.scale = target_scale
		control.modulate.a = 1.0 if focused else 0.75
		if control.has_method(&"set_focused"):
			control.call(&"set_focused", focused)
	if index >= 0 and index < controls.size():
		focus_changed.emit(controls[index])


func _process(delta: float) -> void:
	if _repeat_direction == 0:
		return
	_repeat_timer -= delta
	if _repeat_timer <= 0.0:
		_repeat_timer = REPEAT_INTERVAL
		move(Vector2i(_repeat_direction, 0) if absi(_repeat_direction) == 1 else Vector2i(0, _repeat_direction))


func _unhandled_input(event: InputEvent) -> void:
	if controls.is_empty():
		return

	# 方向：按下启动连发，松开停止；横向禁用时透传给宿主。
	var direction := 0
	if event.is_action_pressed(&"ui_left"):
		direction = -1
	elif event.is_action_pressed(&"ui_right"):
		direction = 1
	elif event.is_action_pressed(&"ui_up"):
		direction = -2
	elif event.is_action_pressed(&"ui_down"):
		direction = 2
	if direction != 0:
		if absi(direction) == 1 and not horizontal_enabled:
			return
		get_viewport().set_input_as_handled()
		_repeat_direction = direction
		_repeat_timer = REPEAT_FIRST_DELAY
		move(Vector2i(direction, 0) if absi(direction) == 1 else Vector2i(0, direction))
		return
	if event.is_action_released(&"ui_left") or event.is_action_released(&"ui_right") \
			or event.is_action_released(&"ui_up") or event.is_action_released(&"ui_down"):
		_repeat_direction = 0
		return

	# Tab / Shift+Tab 循环（只动焦点，不切分类；分类切换走 LB / RB 的 tab_pressed）。
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		var step := 1 if not event.shift_pressed else -1
		focus(wrapi(index + step, 0, controls.size()))
		return

	# LB / RB 切页（手柄肩键）。
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			get_viewport().set_input_as_handled()
			tab_pressed.emit(-1)
			return
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			get_viewport().set_input_as_handled()
			tab_pressed.emit(1)
			return
		# 手柄 A 确认。
		if event.button_index == JOY_BUTTON_A:
			get_viewport().set_input_as_handled()
			_confirm()
			return

	# E 确认。
	if event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		_confirm()


func _confirm() -> void:
	var control := focused_control()
	if control != null:
		confirm_pressed.emit(control)


func stop_repeat() -> void:
	_repeat_direction = 0
