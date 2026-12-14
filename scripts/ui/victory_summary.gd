# 胜利结算（M1-2）：终幕 Boss 击杀 → act_completed → 本界面（30 层，与死亡结算同层独立）。
# 简洁版：标题 + 角色行 + 构筑回顾（遗物 / 标签 / 祝福 / 资源）+ R 再来一局；
# 构筑回顾的详细展示与解锁提示在 M2 完善（死亡结算 DeathSummary 同源结构）。
class_name VictorySummary
extends UIOverlay

var _column: VBoxContainer


func _init() -> void:
	super(30)


func _build(content: Control) -> void:
	UIScrim.attach(content, 0.85)

	# 内容容器：x=360、宽 1200、顶部 y=140、底部预留按钮区。
	_column = VBoxContainer.new()
	_column.set_anchors_preset(Control.PRESET_FULL_RECT)
	_column.offset_left = 360
	_column.offset_right = -360
	_column.offset_top = 140
	_column.offset_bottom = -220
	_column.add_theme_constant_override("separation", 16)
	_column.alignment = BoxContainer.ALIGNMENT_BEGIN
	content.add_child(_column)

	var title := UITheme.make_label("深渊制霸", UITheme.SIZE_H1, UITheme.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.custom_minimum_size = Vector2(0, 80)
	_column.add_child(title)

	# 角色行：当前角色名与武器。
	var character_line := UITheme.make_label(
		"%s · %s" % [GameState.character_display_name(), CharacterLibrary.weapon_name(GameState.current_character)],
		UITheme.SIZE_BODY, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	character_line.custom_minimum_size = Vector2(0, 40)
	_column.add_child(character_line)

	# 构筑回顾：遗物图标行 + 七标签计数 + 祝福 + 金币 / 灵魂（复用死亡结算的汇总口径）。
	_column.add_child(_make_spacer(32))
	var build_title := UITheme.make_label("本次构筑", UITheme.SIZE_H2, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	build_title.custom_minimum_size = Vector2(0, 48)
	_column.add_child(build_title)
	_column.add_child(_make_relic_row())
	var tag_text := _make_tag_summary()
	var tags_label := UITheme.make_label(tag_text, UITheme.SIZE_NOTE, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	tags_label.custom_minimum_size = Vector2(0, 32)
	_column.add_child(tags_label)
	var boon_label := UITheme.make_label(_make_boon_summary(), UITheme.SIZE_NOTE, UITheme.TEXT_DIM,
		HORIZONTAL_ALIGNMENT_CENTER)
	boon_label.custom_minimum_size = Vector2(0, 32)
	boon_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(boon_label)
	var resources := UITheme.make_label("金币 %d · 灵魂 %d · 钥匙 %d" % [GameState.gold, GameState.souls, GameState.keys],
		UITheme.SIZE_BODY, UITheme.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	resources.custom_minimum_size = Vector2(0, 40)
	_column.add_child(resources)

	# 局外结算（灵魂入账等）属局外循环 M2，本版只提示。
	_column.add_child(_make_spacer(32))
	var hint := UITheme.make_label("局外结算将在后续版本开放", UITheme.SIZE_NOTE, UITheme.TEXT_DIM,
		HORIZONTAL_ALIGNMENT_CENTER)
	hint.custom_minimum_size = Vector2(0, 32)
	_column.add_child(hint)

	# 底部按钮：与死亡结算同款锚定（底边距屏幕 120）。
	var buttons_row := HBoxContainer.new()
	buttons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons_row.add_theme_constant_override("separation", 48)
	buttons_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	buttons_row.anchor_top = 1.0
	buttons_row.anchor_bottom = 1.0
	buttons_row.offset_top = -184
	buttons_row.offset_bottom = -120
	content.add_child(buttons_row)
	var restart_button := Button.new()
	restart_button.text = "再来一局（R）"
	restart_button.custom_minimum_size = Vector2(320, 64)
	restart_button.pressed.connect(_on_restart)
	buttons_row.add_child(restart_button)

	# 焦点默认再来一局。
	var focus := UIFocus.new()
	add_child(focus)
	var focusables: Array[Control] = [restart_button]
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


## R / 按钮：整局重开（roguelite）——start_run 发 act_started，选角场景之外直接弹新局选路。
func _on_restart() -> void:
	RunManager.start_run()
	close()


func _unhandled_input(event: InputEvent) -> void:
	# R = 再来一局；Esc / 手柄 B 暂以重开兜底（主菜单 M2）。
	if event.is_action_pressed(&"restart") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_restart()
		return
	super(event)
