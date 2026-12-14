# 设置界面（《设计文档》§14.4 v0.52）：层级 21，独立界面，分类单选过滤。
# 从暂停「设置」或 HUD 设置按钮进入；from_pause = true 时暂停保持打开，关闭后回到暂停。
# 左列四个 200 × 48 分类按钮（选中 = 左侧 4px 米黄竖条 + 底色提亮），左右方向键 / LB·RB 循环切换；
# 右列只构建当前分类内容，切换时销毁重建；「返回」固定面板底部任何分类可达。
# 音量滑块线性百分比与 dB 互转，初始值显示真实音量；键位重映射点按进入「按任意键」，Esc 取消。
class_name SettingsScreen
extends UIOverlay

const PANEL_RECT := Rect2(360, 140, 1200, 800)

enum Category { AUDIO, VIDEO, CONTROLS, ASSIST }

const CATEGORY_NAMES: Array[String] = ["音频", "画面", "操作", "辅助"]

## true = 从暂停进入：关闭后回到暂停界面（暂停保持打开，由层级 20 承担）。
var from_pause := false

var current_category := Category.AUDIO

var _focus: UIFocus
var _category_buttons: Array[Button] = []
var _right: VBoxContainer
var _back_button: Button
var _controls: Array[Control] = []  # 当前分类的显式控件列表（含返回按钮）。
var _remap_rows: Array[Dictionary] = []
var _remap_listening := -1
var _remap_hint: Label


func _init() -> void:
	super(21)


func _build(content: Control) -> void:
	UIScrim.attach(content, 0.7)

	var panel := PanelContainer.new()
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	content.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var header := HBoxContainer.new()
	var title := UITheme.make_label("设置", UITheme.SIZE_H1)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(UITheme.make_label("Esc 返回上一层 · 左右键切换分类", UITheme.SIZE_NOTE, UITheme.TEXT_DIM,
		HORIZONTAL_ALIGNMENT_RIGHT))
	column.add_child(header)

	# 左分类列 200 + 右内容列 900。
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	var groups := VBoxContainer.new()
	groups.custom_minimum_size = Vector2(240, 0)
	groups.add_theme_constant_override("separation", 8)
	body.add_child(groups)
	for i in CATEGORY_NAMES.size():
		var button := Button.new()
		button.text = CATEGORY_NAMES[i]
		button.custom_minimum_size = Vector2(200, 48)
		button.pressed.connect(select_category.bind(i))
		groups.add_child(button)
		_category_buttons.append(button)

	_right = VBoxContainer.new()
	_right.custom_minimum_size = Vector2(900, 0)
	_right.add_theme_constant_override("separation", 10)
	body.add_child(_right)

	# 返回固定在面板底部，任何分类都可达。
	_back_button = Button.new()
	_back_button.text = "返回（Esc）"
	_back_button.custom_minimum_size = Vector2(240, 48)
	_back_button.pressed.connect(close)
	column.add_child(_back_button)

	_focus = UIFocus.new()
	add_child(_focus)
	_focus.horizontal_enabled = false  # 左右键让给分类切换，竖向在分类内移动焦点。
	_focus.tab_pressed.connect(_switch_category)
	_focus.confirm_pressed.connect(func(control: Control) -> void:
		if control is BaseButton:
			(control as BaseButton).pressed.emit()
	)

	select_category(Category.AUDIO)


## 切换分类：销毁右列旧内容重建，焦点绑定当前分类控件 + 返回按钮，落到第一项。
func select_category(category: int) -> void:
	current_category = category as Category
	_remap_listening = -1
	_refresh_category_styles()

	# 立即摘除旧内容（queue_free 延迟一帧会让新旧内容同帧共存）。
	for child in _right.get_children():
		_right.remove_child(child)
		child.queue_free()
	_controls.clear()
	_remap_rows.clear()

	match current_category:
		Category.AUDIO:
			_build_audio_content()
		Category.VIDEO:
			_build_video_content()
		Category.CONTROLS:
			_build_controls_content()
		Category.ASSIST:
			_right.add_child(UITheme.make_label("色弱 / UI 缩放 M2 开放", UITheme.SIZE_NOTE, UITheme.TEXT_DIM))

	_controls.append(_back_button)
	var focusables: Array[Control] = []
	focusables.assign(_controls)
	_focus.bind(focusables)
	if _controls.size() == 1:
		# 辅助分类无控件：焦点直接落返回按钮。
		_focus.focus(_controls.size() - 1)
	else:
		_focus.focus(0)


func _switch_category(direction: int) -> void:
	select_category(wrapi(current_category + direction, 0, CATEGORY_NAMES.size()))


func _refresh_category_styles() -> void:
	for i in _category_buttons.size():
		var selected := i == current_category
		var style := UITheme.make_panel_style(false)
		if selected:
			# 左侧 4px 米黄竖条 + 面板底色提亮 10%（§14.14：状态 = 颜色 + 图形 + 文字）。
			style.border_width_left = 4
			style.border_color = UITheme.BORDER_FOCUS
			style.bg_color = UITheme.PANEL_BG.lightened(0.10)
		style.content_margin_left = 12
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		_category_buttons[i].add_theme_stylebox_override("normal", style)
		_category_buttons[i].add_theme_color_override(
			"font_color", UITheme.TEXT if selected else UITheme.TEXT_DIM)


# --- 分类内容 ----------------------------------------------------------------

func _build_audio_content() -> void:
	# 音频：主 / BGM / SFX（总线缺失时创建）；初始值 = 真实音量的线性百分比。
	_ensure_audio_bus(&"BGM")
	_ensure_audio_bus(&"SFX")
	for bus_name in ["Master", "BGM", "SFX"]:
		var bus_index := AudioServer.get_bus_index(bus_name)
		var linear_percent := db_to_linear(AudioServer.get_bus_volume_db(bus_index)) * 100.0
		_right.add_child(_make_slider_row(bus_name, linear_percent, func(v: float) -> void:
			AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(v / 100.0, 0.0001)))
			AudioServer.set_bus_mute(bus_index, v <= 0.0)
		))


func _build_video_content() -> void:
	_right.add_child(_make_toggle_row("伤害数字", GameState.damage_numbers_enabled,
		func(value: bool) -> void: GameState.damage_numbers_enabled = value))
	_right.add_child(_make_slider_row("屏幕震动", GameState.screen_shake_scale * 100.0, func(v: float) -> void:
		GameState.screen_shake_scale = v / 100.0
	))


func _build_controls_content() -> void:
	_right.add_child(UITheme.make_label("键位重映射（点按后按新键，Esc 取消）", UITheme.SIZE_NOTE, UITheme.TEXT_DIM))
	for action in [&"jump", &"dash", &"light", &"interact", &"map", &"inventory"]:
		_right.add_child(_make_remap_row(action))
	_remap_hint = UITheme.make_label("", UITheme.SIZE_NOTE, UITheme.ACCENT_GOLD)
	_right.add_child(_remap_hint)


func _make_slider_row(label_text: String, initial_percent: float, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var label := UITheme.make_label(label_text, UITheme.SIZE_BODY)
	label.custom_minimum_size = Vector2(200, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.custom_minimum_size = Vector2(600, 24)
	slider.value = clampf(initial_percent, 0.0, 100.0)
	row.add_child(slider)
	var value_label := UITheme.make_label("%d%%" % int(slider.value), UITheme.SIZE_NOTE, UITheme.TEXT_DIM)
	value_label.custom_minimum_size = Vector2(60, 0)
	row.add_child(value_label)
	slider.value_changed.connect(func(v: float) -> void:
		on_change.call(v)
		value_label.text = "%d%%" % int(v)
	)
	_controls.append(slider)
	return row


func _make_toggle_row(label_text: String, initial: bool, on_toggle: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var label := UITheme.make_label(label_text, UITheme.SIZE_BODY)
	label.custom_minimum_size = Vector2(200, 0)
	row.add_child(label)
	var toggle := CheckButton.new()
	toggle.button_pressed = initial
	toggle.toggled.connect(on_toggle)
	row.add_child(toggle)
	_controls.append(toggle)
	return row


func _make_remap_row(action: StringName) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var label := UITheme.make_label(action, UITheme.SIZE_BODY)
	label.custom_minimum_size = Vector2(200, 0)
	row.add_child(label)
	var button := Button.new()
	button.custom_minimum_size = Vector2(220, 36)
	button.text = _current_key_text(action)
	button.pressed.connect(_on_remap_pressed.bind(action))
	row.add_child(button)
	_controls.append(button)
	_remap_rows.append({"action": action, "button": button})
	return row


func _ensure_audio_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		var index := AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, &"Master")


func _current_key_text(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return event.as_text_physical_keycode()
	return "未绑定"


func _on_remap_pressed(action: StringName) -> void:
	_remap_listening = -1
	for i in _remap_rows.size():
		if _remap_rows[i].action == action:
			_remap_listening = i
	_remap_hint.text = "按任意键绑定 %s（Esc 取消）" % action


func _unhandled_key_input(event: InputEvent) -> void:
	if _remap_listening < 0 or not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if event.keycode == KEY_ESCAPE and not event.echo:
		_remap_listening = -1
		_remap_hint.text = "已取消"
		return
	if not event.pressed or event.echo:
		return
	var action: StringName = _remap_rows[_remap_listening].action
	# 保留手柄绑定，替换键盘绑定。
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey:
			InputMap.action_erase_event(action, existing)
	var key := InputEventKey.new()
	key.physical_keycode = (event as InputEventKey).physical_keycode
	InputMap.action_add_event(action, key)
	_remap_rows[_remap_listening].button.text = key.as_text_physical_keycode()
	_remap_listening = -1
	_remap_hint.text = "已绑定 %s" % action


## 左 / 右键循环切换分类；Esc / 手柄 B 返回上一层（from_pause = true 时暂停仍开着）。
func _unhandled_input(event: InputEvent) -> void:
	# 重映射期间 Esc 交给取消逻辑。
	if _remap_listening >= 0:
		return
	if event.is_action_pressed(&"ui_left"):
		get_viewport().set_input_as_handled()
		_switch_category(-1)
		return
	if event.is_action_pressed(&"ui_right"):
		get_viewport().set_input_as_handled()
		_switch_category(1)
		return
	super(event)
