# 背包界面（《设计文档》§14.4 v0.51）：B 打开，层级 20，独立全屏界面。
# 面板 x=60, y=90, 1800 × 900；左遗物 6 × 4（48 × 48、间距 8、空槽不可聚焦），
# 右详情 900 宽随焦点实时刷新；顶部七标签计数；底部装备 / 技能 / 祝福。
# 关闭：B / Esc / 手柄 B。
class_name InventoryScreen
extends UIOverlay

const TAGS: Array[String] = ["物理", "元素", "召唤", "神速", "庇护", "秘术", "锋锐"]
const PANEL_RECT := Rect2(60, 90, 1800, 900)

var _grid: GridContainer
var _detail_name: Label
var _detail_badge: Label
var _detail_desc: Label
var _detail_stats: Label
var _detail_bar: ColorRect
var _detail_hint: Label
var _tag_chips: Array[Label] = []
var _slot_buttons: Array[Button] = []
var _slot_relics: Array[LootTable.RelicDef] = []  # 与 _slot_buttons 一一对应（空槽不占位）
var _focus: UIFocus


func _init() -> void:
	super(20)


func _build(content: Control) -> void:
	UIScrim.attach(content, 0.7)

	var panel := PanelContainer.new()
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(false, Color(0.03, 0.04, 0.04, 0.9)))
	content.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	# 顶部：标题 + 右侧「Act N · 第 X 列」与主角名。
	column.add_child(_make_header())
	column.add_child(_make_tag_row())

	# 中部：网格 + 详情。
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 24)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(middle)
	middle.add_child(_make_grid_panel())
	middle.add_child(_make_detail_panel())

	# 底部：装备 / 技能 / 祝福栏。
	column.add_child(_make_bottom_row())

	_focus = UIFocus.new()
	add_child(_focus)
	_focus.focus_changed.connect(_on_focus_changed)
	_focus.confirm_pressed.connect(func(control: Control) -> void:
		if control is BaseButton:
			(control as BaseButton).pressed.emit()
	)
	_refresh_grid()
	_update_tag_counts()


func focusables() -> Array[Control]:
	var controls: Array[Control] = []
	for button in _slot_buttons:
		controls.append(button)
	return controls


# --- 头部 / 标签 / 底栏 ------------------------------------------------------

func _make_header() -> Control:
	var row := HBoxContainer.new()
	var title := UITheme.make_label("背包", UITheme.SIZE_H1)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var node := RunManager.current_node()
	var progress := "尚未开局"
	if node != null:
		progress = "Act %d · 第 %d 列" % [RunManager.act_index + 1, node.column + 1]
	var info := UITheme.make_label("%s · %s" % [progress, _character_name()],
		UITheme.SIZE_NOTE, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	row.add_child(info)
	return row


func _make_tag_row() -> Control:
	var tag_row := HBoxContainer.new()
	tag_row.add_theme_constant_override("separation", 8)
	for tag in TAGS:
		var chip := PanelContainer.new()
		var chip_style := UITheme.make_panel_style(false)
		chip_style.content_margin_left = 10
		chip_style.content_margin_right = 10
		chip_style.content_margin_top = 2
		chip_style.content_margin_bottom = 2
		chip.add_theme_stylebox_override("panel", chip_style)
		var chip_label := UITheme.make_label("%s 0" % tag, UITheme.SIZE_NOTE, UITheme.TEXT_DIM)
		chip.add_child(chip_label)
		tag_row.add_child(chip)
		_tag_chips.append(chip_label)
	return tag_row


func _make_bottom_row() -> Control:
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 24)
	var character := UITheme.make_icon_placeholder(Vector2(64, 64), UITheme.BORDER)
	bottom.add_child(character)
	var equip_text := "%s · 武器 %s · 技能 1 / 特殊" % [_character_name(), _weapon_name()]
	bottom.add_child(UITheme.make_label(equip_text, UITheme.SIZE_BODY, UITheme.TEXT))
	var boon_text := "祝福："
	for boon_id in GameState.boons:
		var boon := LootTable.get_boon(boon_id)
		boon_text += (boon.display_name if boon != null else String(boon_id)) + "  "
	if GameState.boons.is_empty():
		boon_text += "尚无"
	bottom.add_child(UITheme.make_label(boon_text, UITheme.SIZE_BODY, UITheme.TEXT_DIM))
	return bottom


# --- 网格与详情 ---------------------------------------------------------------

func _make_grid_panel() -> Control:
	var grid_panel := PanelContainer.new()
	grid_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	grid_panel.custom_minimum_size = Vector2(6 * 48 + 5 * 8 + UITheme.PADDING * 2, 48 * 4 + 8 * 3 + UITheme.PADDING * 2)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	grid_panel.add_child(_grid)
	return grid_panel


func _make_detail_panel() -> Control:
	var detail := PanelContainer.new()
	detail.custom_minimum_size = Vector2(900, 760)
	detail.add_theme_stylebox_override("panel", UITheme.make_panel_style())
	var detail_column := VBoxContainer.new()
	detail_column.add_theme_constant_override("separation", 10)
	detail.add_child(detail_column)
	_detail_bar = UITheme.make_color_bar(UITheme.BORDER, 4)
	detail_column.add_child(_detail_bar)
	_detail_name = UITheme.make_label("遗物详情", UITheme.SIZE_H2)
	detail_column.add_child(_detail_name)
	_detail_badge = UITheme.make_label("", UITheme.SIZE_NOTE, UITheme.TEXT_DIM)
	detail_column.add_child(_detail_badge)
	_detail_desc = UITheme.make_label("", UITheme.SIZE_BODY)
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_column.add_child(_detail_desc)
	_detail_stats = UITheme.make_label("", UITheme.SIZE_NOTE, UITheme.TEXT_DIM)
	detail_column.add_child(_detail_stats)
	_detail_hint = UITheme.make_label("", UITheme.SIZE_NOTE, UITheme.TEXT_DIM)
	detail_column.add_child(_detail_hint)
	return detail


## 重建 24 槽：空槽不可聚焦（不进入焦点列表）。
func _refresh_grid() -> void:
	for button in _slot_buttons:
		button.queue_free()
	_slot_buttons.clear()
	_slot_relics.clear()

	for i in 24:
		var has_relic := i < GameState.relics.size()
		var button := Button.new()
		button.custom_minimum_size = Vector2(48, 48)
		button.focus_mode = Control.FOCUS_NONE  # 空槽不可聚焦；有遗物由焦点列表接管。
		if has_relic:
			var relic := LootTable.get_relic(GameState.relics[i])
			if relic != null:
				_slot_relics.append(relic)
			else:
				_slot_relics.append(null)
			var color: Color = UITheme.rarity_color(relic.rarity if relic != null else "普通")
			var style := UITheme.make_panel_style(false)
			style.bg_color = color.darkened(0.55)
			style.border_color = color
			style.content_margin_left = 4
			style.content_margin_right = 4
			style.content_margin_top = 4
			style.content_margin_bottom = 4
			button.add_theme_stylebox_override("normal", style)
			button.text = relic.display_name.left(1) if relic != null else "?"
			button.focus_mode = Control.FOCUS_ALL
			button.pressed.connect(func() -> void: pass)
		else:
			var style := UITheme.make_panel_style(false, Color(0.05, 0.06, 0.06, 0.6))
			style.border_color = Color(UITheme.BORDER.r, UITheme.BORDER.g, UITheme.BORDER.b, 0.3)
			style.content_margin_left = 4
			style.content_margin_right = 4
			style.content_margin_top = 4
			style.content_margin_bottom = 4
			button.add_theme_stylebox_override("normal", style)
			button.text = ""
		_grid.add_child(button)
		if has_relic:
			_slot_buttons.append(button)

	if GameState.relics.is_empty():
		var hint := UITheme.make_label("尚未获得遗物", UITheme.SIZE_BODY, UITheme.TEXT_DIM,
			HORIZONTAL_ALIGNMENT_CENTER)
		hint.custom_minimum_size = Vector2(0, 48)
		_grid.add_child(hint)

	var focusables: Array[Control] = []
	focusables.assign(_slot_buttons)
	_focus.bind(focusables)


func _update_tag_counts() -> void:
	var counts := {}
	for id in GameState.relics:
		var relic := LootTable.get_relic(id)
		if relic != null:
			counts[relic.label] = int(counts.get(relic.label, 0)) + 1
	for i in TAGS.size():
		var count := int(counts.get(TAGS[i], 0))
		var text := "%s %d" % [TAGS[i], count]
		if count >= 5:
			text = "%s %d 已激活(5件)" % [TAGS[i], count]
			_tag_chips[i].add_theme_color_override("font_color", UITheme.BORDER_FOCUS)
		elif count >= 3:
			text = "%s %d 已激活(3件)" % [TAGS[i], count]
			_tag_chips[i].add_theme_color_override("font_color", UITheme.BORDER_FOCUS)
		else:
			_tag_chips[i].add_theme_color_override("font_color", UITheme.TEXT_DIM)
		_tag_chips[i].text = text


## 详情随焦点移动实时刷新（UIFocus.focus_changed）。
func _on_focus_changed(control: Control) -> void:
	var index := _slot_buttons.find(control)
	if index < 0 or index >= _slot_relics.size():
		return
	_show_detail(_slot_relics[index])


func _show_detail(relic: LootTable.RelicDef) -> void:
	if relic == null:
		return
	_detail_bar.color = UITheme.rarity_color(relic.rarity)
	_detail_name.text = relic.display_name
	_detail_badge.text = "%s · %s · 上限 %d 层" % [relic.label, relic.rarity, relic.max_stacks]
	_detail_desc.text = "触发：%s" % relic.trigger
	_detail_stats.text = "效果：%s" % relic.effect
	_detail_hint.text = ""


func _character_name() -> String:
	return GameState.character_display_name()


func _weapon_name() -> String:
	return CharacterLibrary.weapon_name(GameState.current_character)


## B（inventory 动作）/ Esc / 手柄 B 关闭。
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"inventory"):
		get_viewport().set_input_as_handled()
		close()
		return
	super(event)
