# 全屏选择类界面基类（遗物三选一 / 祝福二选一，《设计文档》§14.5 / §14.6）。
# 必须选 1：Esc / B / M 无效；焦点默认中间（祝福为左），选中后 0.15 s 淡出并写 feed。
class_name UIChoiceOverlay
extends UIOverlay

var _cards: Array[UICard] = []
var _focus: UIFocus
var _result: Dictionary = {}


func _init(layer_value := 25) -> void:
	super(layer_value)
	closable_by_cancel = false


## title_text: 界面标题；card_data 列表交由子类生成；default_focus: 默认焦点下标。
func _build_choice(content: Control, title_text: String, card_data_list: Array, default_focus: int) -> void:
	UIScrim.attach(content, 0.6)

	var title := UITheme.make_label(title_text, UITheme.SIZE_H1, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 120
	title.offset_bottom = 180
	content.add_child(title)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 180
	content.add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _card_spacing())
	center.add_child(row)

	for card_data: Dictionary in card_data_list:
		var card := UICard.new()
		card.setup(card_data)
		row.add_child(card)
		_cards.append(card)

	_focus = UIFocus.new()
	_focus.name = &"Focus"
	add_child(_focus)
	var focusables: Array[Control] = []
	focusables.assign(_cards)
	_focus.bind(focusables)
	_focus.focus(default_focus)
	_focus.confirm_pressed.connect(_on_card_confirmed)
	for i in _cards.size():
		_cards[i].selected.connect(_on_card_confirmed.bind(_cards[i]))


func _card_spacing() -> float:
	return 48.0


func _on_card_confirmed(control: Control) -> void:
	var index := _cards.find(control)
	if index < 0:
		return
	_result = _pick(index)
	EventBus.feed.emit(_feed_text(index))
	_focus.stop_repeat()
	close()


## 子类实现：返回结算数据（写入 GameState / 供 feed）。
func _pick(index: int) -> Dictionary:
	return {}


func _feed_text(index: int) -> String:
	return ""


func picked_result() -> Dictionary:
	return _result


## 必须选 1：Esc / 手柄 B 由基类拦截；B / M 键与手柄相关键一律吞掉，禁止跳过。
func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if not is_open:
		return
	var blocked := false
	if event is InputEventKey and event.pressed and not event.echo:
		blocked = event.keycode in [KEY_B, KEY_M, KEY_ESCAPE]
	elif event is InputEventJoypadButton and event.pressed:
		blocked = event.button_index in [JOY_BUTTON_B, JOY_BUTTON_Y]
	if blocked:
		get_viewport().set_input_as_handled()
