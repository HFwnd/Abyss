# 死亡结算（《设计文档》§14.12 v0.56）：scrim 85%；死因两行（敌人 / 幕列）。
# 内容容器顶部 y=120；按钮区脱离内容流，底部居中锚定（底边距屏幕 120）。
# 构筑回顾 + 解锁提示 + R 重开 / Esc 返回主菜单（主菜单 M2，M1 暂以重开兜底）。
class_name DeathSummary
extends UIOverlay

var _column: VBoxContainer
var _buttons_row: HBoxContainer


func _init() -> void:
	super(30)


func _build(content: Control) -> void:
	UIScrim.attach(content, 0.85)

	# 内容容器：x=360、宽 1200、顶部 y=120、底部预留按钮区。
	_column = VBoxContainer.new()
	_column.set_anchors_preset(Control.PRESET_FULL_RECT)
	_column.offset_left = 360
	_column.offset_right = -360
	_column.offset_top = 120
	_column.offset_bottom = -220
	_column.add_theme_constant_override("separation", 16)
	_column.alignment = BoxContainer.ALIGNMENT_BEGIN
	content.add_child(_column)

	var title := UITheme.make_label("殒命", UITheme.SIZE_H1, UITheme.DANGER, HORIZONTAL_ALIGNMENT_CENTER)
	title.custom_minimum_size = Vector2(0, 80)
	_column.add_child(title)

	# 死因两行（v0.55）：只显示敌人与幕列，不再展示招式与最后一击数值。
	# GameState.death_info 仍保留 move / attack_kind / amount / crit 字段供后续版本使用。
	var info := GameState.death_info
	var enemy_name: String = info.get("enemy", "未知敌人")

	# 角色行：统一读 GameState.CHARACTER_NAMES，显示当前角色名与武器。
	var character_line := UITheme.make_label(
		"%s · %s" % [GameState.character_display_name(), CharacterLibrary.weapon_name(GameState.current_character)],
		UITheme.SIZE_BODY, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var cause1 := UITheme.make_label("死于：%s" % enemy_name,
		UITheme.SIZE_BODY, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var cause2 := UITheme.make_label("幕：Act %d · 第 %d 列" % [RunManager.act_index + 1, _current_column() + 1],
		UITheme.SIZE_BODY, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	for line in [character_line, cause1, cause2]:
		line.custom_minimum_size = Vector2(0, 40)
		_column.add_child(line)

	# 构筑回顾：遗物图标行（最多 24）+ 七标签计数 + 祝福 + 金币 / 灵魂。
	_column.add_child(_make_spacer(40))
	var build_title := UITheme.make_label("本次构筑", UITheme.SIZE_H2, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	build_title.custom_minimum_size = Vector2(0, 48)
	_column.add_child(build_title)
	_column.add_child(_make_relic_row())
	var tag_text := _make_tag_summary()
	var tags_label := UITheme.make_label(tag_text, UITheme.SIZE_NOTE, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	tags_label.custom_minimum_size = Vector2(0, 32)
	_column.add_child(tags_label)
	var boon_text := _make_boon_summary()
	var boon_label := UITheme.make_label(boon_text, UITheme.SIZE_NOTE, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	boon_label.custom_minimum_size = Vector2(0, 32)
	boon_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(boon_label)
	var resources := UITheme.make_label("金币 %d · 灵魂 %d · 钥匙 %d" % [GameState.gold, GameState.souls, GameState.keys],
		UITheme.SIZE_BODY, UITheme.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	resources.custom_minimum_size = Vector2(0, 40)
	_column.add_child(resources)

	# 解锁提示（M1 无解锁系统）。
	_column.add_child(_make_spacer(40))
	var unlocks := UITheme.make_label("暂无新解锁", UITheme.SIZE_NOTE, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	unlocks.custom_minimum_size = Vector2(0, 32)
	_column.add_child(unlocks)

	# 底部按钮：脱离内容流，挂 content 底部居中锚定（底边距屏幕 120，窗口缩放不随内容移动）。
	_buttons_row = HBoxContainer.new()
	_buttons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons_row.add_theme_constant_override("separation", 48)
	_buttons_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_buttons_row.anchor_top = 1.0
	_buttons_row.anchor_bottom = 1.0
	_buttons_row.offset_top = -184
	_buttons_row.offset_bottom = -120
	content.add_child(_buttons_row)
	var restart_button := Button.new()
	restart_button.text = "重新开始（R）"
	restart_button.custom_minimum_size = Vector2(320, 64)
	restart_button.pressed.connect(_on_restart)
	_buttons_row.add_child(restart_button)
	var menu_button := Button.new()
	menu_button.text = "返回主菜单（Esc）"
	menu_button.custom_minimum_size = Vector2(320, 64)
	menu_button.pressed.connect(_on_restart)
	_buttons_row.add_child(menu_button)

	# 焦点默认重新开始。
	var focus := UIFocus.new()
	add_child(focus)
	var focusables: Array[Control] = [restart_button, menu_button]
	focus.bind(focusables)
	focus.focus(0)
	focus.confirm_pressed.connect(func(control: Control) -> void:
		control.emit_signal(&"pressed")
	)


func _make_spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


func _make_relic_row() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	var shown := mini(GameState.relics.size(), 24)
	for i in shown:
		var relic := LootTable.get_relic(GameState.relics[i])
		var color: Color = UITheme.rarity_color(relic.rarity if relic != null else "普通")
		var icon := UITheme.make_icon_placeholder(Vector2(32, 32), color)
		icon.tooltip_text = relic.display_name if relic != null else ""
		row.add_child(icon)
	if GameState.relics.is_empty():
		row.add_child(UITheme.make_label("无遗物", UITheme.SIZE_NOTE, UITheme.TEXT_DIM))
	return row


func _make_tag_summary() -> String:
	var counts := {}
	for id in GameState.relics:
		var relic := LootTable.get_relic(id)
		if relic != null:
			counts[relic.label] = int(counts.get(relic.label, 0)) + 1
	var parts: Array[String] = []
	for tag in ["物理", "元素", "召唤", "神速", "庇护", "秘术", "锋锐"]:
		var count := int(counts.get(tag, 0))
		if count > 0:
			parts.append("%s %d" % [tag, count])
	return "标签：%s" % (" / ".join(parts) if not parts.is_empty() else "无")


func _make_boon_summary() -> String:
	if GameState.boons.is_empty():
		return "祝福：无"
	var names: Array[String] = []
	for id in GameState.boons:
		var boon := LootTable.get_boon(id)
		names.append(boon.display_name if boon != null else String(id))
	return "祝福：%s" % "、".join(names)


func _current_column() -> int:
	var node := RunManager.current_node()
	return node.column if node != null else 0


func _on_restart() -> void:
	RunManager.start_run()
	close()


func _unhandled_input(event: InputEvent) -> void:
	# R 重开（需求单 A7）；Esc / 手柄 B = 返回主菜单（M2 未实装，暂以重开兜底）。
	if event.is_action_pressed(&"restart"):
		get_viewport().set_input_as_handled()
		_on_restart()
		return
	super(event)
