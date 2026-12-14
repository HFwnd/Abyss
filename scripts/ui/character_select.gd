# 角色选择界面（M1.5）：两张卡片（绋 / 泠），A/D 或方向键切换，回车 / 手柄 A 确认。
# 确认写 GameState.current_character 并 RunManager.start_run() 开局（M1-2）：
# 生成 Act1 节点图后由 UIDirector 弹地图选路浮层，选完第一间房才进入 m1_room。
# Esc：暂无外层菜单，本版不做返回。
class_name CharacterSelect
extends CanvasLayer

## 卡片主色（标志色块）：绋红 / 泠蓝。
const ACCENTS := [Color(0.85, 0.30, 0.30), Color(0.45, 0.65, 1.0)]
## 卡片副文案（表现定位，非数值）。
const DESCS := [
	"巨剑 · 格挡反击 · 重击范围",
	"双短剑 · 连击位移 · 高速连段",
]

var _selected := 0
var _cards: Array[Panel] = []
## 确认防重入（M1-2）：确认后等待场景切换，屏蔽后续输入。
var _confirmed := false


func _ready() -> void:
	# 加入流程宿主组：UIDirector 的触发流（选路 / 死亡结算 / 插页）只对
	# 真实流程场景放行，headless 测试场景不在组内，不受影响。
	add_to_group(&"run_flow_host")
	_build()
	_refresh()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.05, 0.06, 0.08, 0.96)
	root.add_child(scrim)

	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_top = 140
	column.offset_bottom = -140
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 40)
	root.add_child(column)

	var title := UITheme.make_label("选择角色", UITheme.SIZE_H1, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	title.custom_minimum_size = Vector2(0, 80)
	column.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	column.add_child(row)

	for i in CharacterLibrary.ORDER.size():
		var id: StringName = CharacterLibrary.ORDER[i]
		var card := Panel.new()
		card.custom_minimum_size = Vector2(400, 380)
		var style := StyleBoxFlat.new()
		style.set_border_width_all(2)
		style.border_color = UITheme.BORDER
		style.bg_color = Color(0.06, 0.07, 0.09, 0.94)
		style.set_corner_radius_all(UITheme.CORNER)
		card.add_theme_stylebox_override("panel", style)
		row.add_child(card)
		_cards.append(card)

		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 24
		box.offset_right = -24
		box.offset_top = 24
		box.offset_bottom = -24
		box.add_theme_constant_override("separation", 20)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(box)

		# 标志色块（占位剪影，不依赖主角正式美术）。
		var accent := ColorRect.new()
		accent.custom_minimum_size = Vector2(120, 120)
		accent.color = ACCENTS[i]
		accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(accent)

		var name_label := UITheme.make_label(
			GameState.character_display_name(id), UITheme.SIZE_H2, UITheme.TEXT,
			HORIZONTAL_ALIGNMENT_CENTER)
		name_label.custom_minimum_size = Vector2(0, 56)
		box.add_child(name_label)

		var weapon_label := UITheme.make_label(
			CharacterLibrary.weapon_name(id), UITheme.SIZE_BODY, UITheme.TEXT_DIM,
			HORIZONTAL_ALIGNMENT_CENTER)
		weapon_label.custom_minimum_size = Vector2(0, 40)
		box.add_child(weapon_label)

		var desc_label := UITheme.make_label(DESCS[i], UITheme.SIZE_NOTE, UITheme.TEXT_DIM,
			HORIZONTAL_ALIGNMENT_CENTER)
		desc_label.custom_minimum_size = Vector2(0, 40)
		box.add_child(desc_label)

	var hint := UITheme.make_label("A/D 或 ←/→ 切换   回车 / 手柄 A 确认", UITheme.SIZE_NOTE,
		UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	hint.custom_minimum_size = Vector2(0, 40)
	column.add_child(hint)


func _unhandled_input(event: InputEvent) -> void:
	if _confirmed:
		return
	if event.is_action_pressed(&"move_left"):
		select_index(_selected - 1)
	elif event.is_action_pressed(&"move_right"):
		select_index(_selected + 1)
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"jump"):
		confirm()
	# Esc：外层菜单（主菜单 M2）尚未接入，暂不做返回。


## 供测试与外层菜单调用：循环切换选中卡片。
func select_index(index: int) -> void:
	_selected = posmod(index, CharacterLibrary.ORDER.size())
	_refresh()


## 当前选中卡片对应的角色 id。
func selected_character() -> StringName:
	return CharacterLibrary.ORDER[_selected]


## 写入 GameState.current_character（不切场景，供测试复用）。
func apply_selection() -> void:
	GameState.current_character = selected_character()


## 确认：写入角色并开局（M1-2）——start_run 生成 Act1 节点图后，
## UIDirector 订阅 act_started 弹地图选路浮层；选完第一间房才切进 m1_room。
## 不写遗物 / 祝福 / 金币等局内资源（reset_run 已清）。
func confirm() -> void:
	if _confirmed:
		return
	_confirmed = true
	apply_selection()
	RunManager.start_run()


func _refresh() -> void:
	for i in _cards.size():
		var panel := _cards[i] as Panel
		var style := panel.get_theme_stylebox("panel")
		if style is StyleBoxFlat:
			var flat := style as StyleBoxFlat
			flat.border_color = ACCENTS[i] if i == _selected else UITheme.BORDER
			flat.set_border_width_all(6 if i == _selected else 2)
			flat.bg_color = Color(0.10, 0.12, 0.15, 0.96) if i == _selected \
					else Color(0.06, 0.07, 0.09, 0.94)
