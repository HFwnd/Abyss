# 卡片基类：稀有度色条、图标、名称、徽章、描述、底部提示。
# 供遗物 / 祝福 / 商店货位复用；焦点态 1.1 倍 + 米黄边框由 UIFocus 调 set_focused。
class_name UICard
extends PanelContainer

signal selected()

var focused := false
var data := {}

var _name_label: Label
var _badge_label: Label
var _desc_label: Label
var _footer_label: Label
var _icon: Control
var _rarity_bar: ColorRect
var _normal_style: StyleBoxFlat
var _focus_style: StyleBoxFlat


## data: { rarity, icon_color, name, badge, description, footer, title_size }
func setup(card_data: Dictionary) -> void:
	data = card_data

	var rarity: String = card_data.get("rarity", "普通")
	var rarity_color: Color = card_data.get("rarity_color", UITheme.rarity_color(rarity))
	_normal_style = UITheme.make_panel_style(false)
	_focus_style = UITheme.make_panel_style(true)
	add_theme_stylebox_override("panel", _normal_style)
	custom_minimum_size = card_data.get("size", Vector2(420, 560))
	mouse_filter = Control.MOUSE_FILTER_STOP

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)

	# 顶部稀有度色条 6px。
	_rarity_bar = UITheme.make_color_bar(rarity_color, 6)
	column.add_child(_rarity_bar)

	# 中央图标（贴图未到用色块占位）。
	var icon_center := CenterContainer.new()
	icon_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_icon = UITheme.make_icon_placeholder(Vector2(96, 96), card_data.get("icon_color", rarity_color))
	icon_center.add_child(_icon)
	column.add_child(icon_center)

	_name_label = UITheme.make_label(card_data.get("name", ""), card_data.get("title_size", UITheme.SIZE_H2), UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_name_label)

	var badge_text: String = card_data.get("badge", "")
	if not badge_text.is_empty():
		_badge_label = UITheme.make_label(badge_text, UITheme.SIZE_NOTE, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
		column.add_child(_badge_label)

	_desc_label = UITheme.make_label(card_data.get("description", ""), UITheme.SIZE_BODY, UITheme.TEXT)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.custom_minimum_size = Vector2(0, 120)
	_desc_label.size_flags_vertical = Control.SIZE_SHRINK_END
	column.add_child(_desc_label)

	_footer_label = UITheme.make_label(card_data.get("footer", ""), UITheme.SIZE_NOTE, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(_footer_label)

	gui_input.connect(_on_gui_input)


func set_focused(value: bool) -> void:
	focused = value
	if _normal_style == null:
		return
	add_theme_stylebox_override("panel", _focus_style if value else _normal_style)
	if _icon != null:
		_icon.modulate = Color(1.15, 1.15, 1.05) if value else Color.WHITE


func set_footer(text: String) -> void:
	if _footer_label != null:
		_footer_label.text = text


func set_dimmed(value: bool) -> void:
	# 已售罄 / 不可选：整体灰显 + 注记。
	modulate = Color(0.55, 0.55, 0.55, 1.0) if value else Color.WHITE


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		selected.emit()
		get_viewport().set_input_as_handled()
