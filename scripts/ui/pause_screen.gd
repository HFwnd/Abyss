# 暂停界面（《设计文档》§14.4 v0.51）：Esc 打开，层级 20，独立全屏界面。
# 居中面板 720 × 560（x=600, y=260）；四个 480 × 64 按钮：继续 / 设置 / 图鉴（灰显）/ 放弃本局。
# 关闭：Esc / 手柄 B（继续游戏）；设置进入 21 层设置界面，本界面保持打开。
class_name PauseScreen
extends UIOverlay

const PANEL_RECT := Rect2(600, 260, 720, 560)
const ABANDON_CONFIRM_WINDOW := 3.0

var _focus: UIFocus
var _confirm_abandon := false
var _abandon_hint: Label


func _init() -> void:
	super(20)


func _build(content: Control) -> void:
	UIScrim.attach(content, 0.7)

	var panel := PanelContainer.new()
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	content.add_child(panel)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)

	var title := UITheme.make_label("暂停", UITheme.SIZE_H1, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	title.custom_minimum_size = Vector2(480, 64)
	column.add_child(title)

	var entries := [
		["继续", _on_resume],
		["设置", _on_open_settings],
		["图鉴（M2 开放）", Callable()],  # 灰显。
		["放弃本局", _on_abandon],
	]
	for entry in entries:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(480, 64)
		var callable: Callable = entry[1]
		if not callable.is_null():
			button.pressed.connect(callable)
		else:
			button.disabled = true
		column.add_child(button)

	_abandon_hint = UITheme.make_label("", UITheme.SIZE_BODY, UITheme.DANGER, HORIZONTAL_ALIGNMENT_CENTER)
	_abandon_hint.custom_minimum_size = Vector2(480, 32)
	column.add_child(_abandon_hint)

	_focus = UIFocus.new()
	add_child(_focus)
	var focusables: Array[Control] = []
	for child in column.get_children():
		if child is Button and not (child as Button).disabled:
			focusables.append(child)
	_focus.bind(focusables)
	_focus.focus(0)
	_focus.confirm_pressed.connect(func(control: Control) -> void:
		if control is BaseButton:
			(control as BaseButton).pressed.emit()
	)


func _on_resume() -> void:
	close()


func _on_open_settings() -> void:
	UIDirector.open_settings(true)


func _on_abandon() -> void:
	# 二次确认：第一次只亮提示，3 秒内再按才放弃。
	if not _confirm_abandon:
		_confirm_abandon = true
		_abandon_hint.text = "放弃本局将整局重置，确认吗？（3 秒内再按一次确认）"
		var timer := get_tree().create_timer(ABANDON_CONFIRM_WINDOW, true, false, true)
		timer.timeout.connect(func() -> void:
			_confirm_abandon = false
			if is_instance_valid(_abandon_hint):
				_abandon_hint.text = ""
		)
		return
	_confirm_abandon = false
	_abandon_hint.text = ""
	RunManager.start_run()
	close()
