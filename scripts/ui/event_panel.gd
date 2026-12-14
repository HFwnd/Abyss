# 事件房浮层（《设计文档》§14.8 / §10.4）：
# 底图占位 + 底部 1920 × 520 文本面板（panel_bg 0.88）；入场文本 → 2–3 选项 → 结果文本。
# 「离开」永远最后且不可置灰；概率直接写在选项文字上；不可选项灰显并注明原因。
class_name EventPanel
extends UIOverlay

var _event := {}
var _rng := RandomNumberGenerator.new()
var _result_stage := false

var _body_label: Label
var _option_rows: Array[Button] = []
var _continue_button: Button
var _panel: Panel


func setup_event(event: Dictionary, event_seed: int) -> void:
	_event = event
	_rng.seed = event_seed


func _build(content: Control) -> void:
	# 底图占位：assets/ui/events/ 美术未到，用暗色底 + 类型名表达（不另起风格）。
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.03, 0.92)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	content.add_child(backdrop)
	var type_label := UITheme.make_label(
		"%s · %s · %s" % [String(_event.get("id", "")), _event.get("name", ""), _event.get("type", "")],
		UITheme.SIZE_H2, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	type_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	type_label.offset_top = 200
	type_label.offset_bottom = 260
	content.add_child(type_label)

	# 底部文本面板 1920 × 520。
	_panel = Panel.new()
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_top = -520
	_panel.add_theme_stylebox_override("panel", _panel_style())
	content.add_child(_panel)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 240)
	margin.add_theme_constant_override("margin_right", 240)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	_body_label = UITheme.make_label(_event.get("body", ""), UITheme.SIZE_BODY)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.custom_minimum_size = Vector2(1440, 160)
	column.add_child(_body_label)

	_build_options(column)


func _build_options(column: VBoxContainer) -> void:
	var options: Array = _event.get("options", [])
	var focusables: Array[Control] = []
	for i in options.size():
		var option: Dictionary = options[i]
		var is_leave: bool = String(option.text).begins_with("C 离开") or String(option.text).contains("离去")
		var button := Button.new()
		button.text = option.text
		button.custom_minimum_size = Vector2(1440, 64)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", UITheme.SIZE_BODY)

		var disabled_reason := _disabled_reason(option)
		if disabled_reason != "" and not is_leave:
			button.disabled = true
			button.text = "%s（%s）" % [option.text, disabled_reason]
		button.pressed.connect(_on_option_pressed.bind(i))
		column.add_child(button)
		_option_rows.append(button)
		if not button.disabled:
			focusables.append(button)

	_continue_button = Button.new()
	_continue_button.text = "继续"
	_continue_button.custom_minimum_size = Vector2(1440, 64)
	_continue_button.visible = false
	_continue_button.pressed.connect(close)
	column.add_child(_continue_button)

	var focus := UIFocus.new()
	add_child(focus)
	focus.bind(focusables)
	focus.confirm_pressed.connect(func(control: Control) -> void:
		if control.has_method(&"emit_signal"):
			control.emit_signal(&"pressed")
	)


func _panel_style() -> StyleBoxFlat:
	var style := UITheme.make_panel_style(false, Color(0.03, 0.04, 0.04, 0.88))
	return style


## 不可选原因：代价不足（§14.8 灰显 + 注明原因）。
func _disabled_reason(option: Dictionary) -> String:
	var cost: Dictionary = option.get("cost", {})
	if cost.has("gold") and GameState.gold < int(cost.gold):
		return "需要金币 %d，当前 %d" % [int(cost.gold), GameState.gold]
	if cost.has("keys") and GameState.keys < int(cost.keys):
		return "需要钥匙 ×%d，当前 %d" % [int(cost.keys), GameState.keys]
	return ""


func _on_option_pressed(index: int) -> void:
	if _result_stage:
		return
	var option: Dictionary = _event.options[index]
	var used_event_id: StringName = _event.id
	if not GameState.used_event_ids.has(used_event_id):
		GameState.used_event_ids.append(used_event_id)

	# 代价先行：付不起的选项已被禁用。
	var cost: Dictionary = option.get("cost", {})
	if cost.has("gold"):
		GameState.gold -= int(cost.gold)
	if cost.has("keys"):
		GameState.keys -= int(cost.keys)

	# 概率结算（概率已写在选项文字上）。
	var chance: float = option.get("chance", 0.0)
	var success := chance <= 0.0 or _rng.randf() < chance
	var result_text: String = option.get("result", "")
	if not success:
		result_text = option.get("fail_result", "失败了。")
	_apply_effects(option.get("effects", []) if success else option.get("fail_effects", []))

	# 结果文本替换入场文本 + 继续。
	_body_label.text = result_text
	for row in _option_rows:
		row.visible = false
	_continue_button.visible = true
	_result_stage = true
	var focus := UIFocus.new()
	add_child(focus)
	var focusables: Array[Control] = [_continue_button]
	focus.bind(focusables)
	focus.confirm_pressed.connect(func(control: Control) -> void:
		control.emit_signal(&"pressed")
	)


## 事件效果结算（UI 里程碑可结算子集；战斗 / 武器进化 / 诅咒等未实装项仅记录）。
func _apply_effects(effects: Array) -> void:
	for effect: Dictionary in effects:
		if effect.has("gold"):
			GameState.gold += int(effect.gold)
		if effect.has("souls"):
			GameState.souls += int(effect.souls)
		if effect.has("keys"):
			GameState.keys += int(effect.keys)
		if effect.has("heal_pct"):
			if GameState.player != null and GameState.player.health != null:
				var heal := int(round(GameState.player.health.max_health * float(effect.heal_pct) / 100.0))
				GameState.player.health.heal(heal)
		if effect.has("hp_pct"):
			if GameState.player != null and GameState.player.health != null:
				var damage := int(round(GameState.player.health.max_health * absf(float(effect.hp_pct)) / 100.0))
				GameState.player.health.take_damage(damage)
		if effect.has("hp_flat"):
			if GameState.player != null and GameState.player.health != null:
				GameState.player.health.take_damage(int(absf(float(effect.hp_flat))))
		if effect.has("consumable"):
			var kind: StringName = &"potion"
			if effect.consumable == "random":
				kind = [&"potion", &"cleanse"][_rng.randi_range(0, 1)]
			var limit := 3 if kind == &"potion" else 2
			GameState.consumables[kind] = mini(int(GameState.consumables.get(kind, 0)) + 1, limit)
		if effect.has("relic_rarity"):
			var rng := RandomNumberGenerator.new()
			rng.seed = _rng.seed + int(_rng.randf() * 100000.0)
			var candidates := LootTable.roll_relic_candidates(_event.get("act", 0), rng, GameState.relics, 1)
			if not candidates.is_empty():
				GameState.add_relic(candidates[0].id)
				EventBus.feed.emit("事件奖励：%s" % candidates[0].display_name)
		if effect.has("curse"):
			EventBus.feed.emit("诅咒 %s 已记录（诅咒系统未实装）" % effect.curse)
		if effect.has("battle"):
			EventBus.feed.emit("战斗触发：%s（战斗房未实装）" % effect.battle)
		if effect.has("weapon_material"):
			EventBus.feed.emit("武器进化材料已记录（系统未实装）")
		if effect.has("cleanse_negative"):
			EventBus.feed.emit("负面状态清除已记录（系统未实装）")
