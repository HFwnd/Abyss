# 战斗 HUD：按新版《战斗UI界面模板.psd》布局。
# 左上：画像 + HP / MP / SP；右侧竖条：格挡 / 能量；左侧：Buff；左下：背包；右下：物品提示；右上：设置。
class_name CombatHUD
extends CanvasLayer

const FACE_NORMAL := preload("res://assets/ui/portraits/fu_face_normal_placeholder.png")
const FACE_HURT := preload("res://assets/ui/portraits/fu_face_hurt_placeholder.png")
const FACE_LOW := preload("res://assets/ui/portraits/fu_face_low_placeholder.png")
const FACE_DEAD := preload("res://assets/ui/portraits/fu_face_dead_placeholder.png")

const BLOCK_COLOR := Color(0.95, 0.55, 0.18)
const ENERGY_COLOR := Color(0.45, 0.78, 1.0)

@onready var hp_bar: StatBar = $Root/HPBar
@onready var mp_bar: StatBar = $Root/MPBar
@onready var sp_bar: StatBar = $Root/SPBar
@onready var vertical_bar: StatBar = $Root/VerticalBar
@onready var portrait_image: TextureRect = $Root/Portrait/Image
@onready var buff_bar: BuffBar = $Root/BuffBar
@onready var item_feed: Panel = $Root/ItemFeed
@onready var item_entries: VBoxContainer = $Root/ItemFeed/Entries
@onready var settings_button: Button = $Root/SettingsButton
@onready var backpack_button: Button = $Root/BackpackButton

var player: Player
var _current_character: StringName = &""
var _character_label: Label = null
var _hurt_timer := 0.0

# --- M1 补项（A2）：金币 / 冲刺 / 遗物行 / 附魔 / 护盾 ---
var gold_label: Label
var gold_panel: Panel
var _last_gold := -1
var dash_pips: DashPipsControl
var relic_row: HBoxContainer
var _relic_icons: Array[Panel] = []
var _plus_label: Label
var _last_relic_count := -1
var _new_relic_timer := 0.0
var enchant_bar: EnchantBarControl
var _shield_entry: ShieldBuffEntry


func _ready() -> void:
	add_to_group(&"combat_hud")
	_setup_character()
	_build_m1_additions()

	settings_button.pressed.connect(_on_settings_pressed)
	backpack_button.pressed.connect(_on_backpack_pressed)
	EventBus.feed.connect(show_message)
	EventBus.player_hurt.connect(_on_player_hurt)
	EventBus.player_died.connect(_on_player_died)

	player = GameState.player
	_update_portrait()


func _process(delta: float) -> void:
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	if GameState.current_character != _current_character:
		_setup_character()

	if player == null:
		player = GameState.player
		if player == null:
			return

	hp_bar.set_values(player.health.current_health, player.health.max_health)
	mp_bar.set_values(player.mp, player.stats.max_mp)
	sp_bar.set_values(player.sp, player.stats.max_sp)
	if _current_character == &"ch02_ling":
		# 泠能量条：解锁「能量条」后才显示（v0.64 解锁制），数值照常刷新。
		vertical_bar.visible = player.is_ability_unlocked(&"energy_bar")
		if vertical_bar.visible:
			vertical_bar.set_values(player.energy, player.stats.max_energy)
	else:
		# 绋的格挡条只在格挡中显示，数值为剩余格挡量。
		vertical_bar.visible = player.is_blocking
		vertical_bar.set_values(player.block_meter, player.stats.max_block)
	_update_portrait()
	_update_m1_additions()


# --- M1 补项（A2，《设计文档》§14.2）--------------------------------------

func _build_m1_additions() -> void:
	var root := $Root as Control

	# 金币：物品提示上方右对齐（32 图标 + 18px 数字），变化时放大 1.15 持续 0.6 s。
	gold_panel = Panel.new()
	gold_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gold_panel.offset_left = -194
	gold_panel.offset_top = -348
	gold_panel.offset_right = 0
	gold_panel.offset_bottom = -304
	gold_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_panel.add_theme_stylebox_override("panel", _feed_stylebox())
	root.add_child(gold_panel)
	var gold_box := HBoxContainer.new()
	gold_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	gold_box.offset_left = 8
	gold_box.offset_right = -10
	gold_box.alignment = BoxContainer.ALIGNMENT_END
	gold_box.add_theme_constant_override("separation", 8)
	gold_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_panel.add_child(gold_box)
	var gold_icon := UITheme.make_icon_placeholder(Vector2(32, 32), UITheme.ACCENT_GOLD)
	gold_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_box.add_child(gold_icon)
	gold_label = UITheme.make_label("0", UITheme.SIZE_NUMBER, UITheme.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	gold_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_box.add_child(gold_label)

	# 冲刺次数：画像右下（x 8, y 166），10 × 10 菱形 × 3–5，冷却中亮度 30%。
	dash_pips = DashPipsControl.new()
	dash_pips.position = Vector2(8, 166)
	dash_pips.size = Vector2(120, 14)
	dash_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dash_pips)

	# 遗物图标行：背包按钮上方单行 32 × 32，间距 4，最多 12 个，超出显示「+N」。
	relic_row = HBoxContainer.new()
	relic_row.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	relic_row.offset_left = 0
	relic_row.offset_top = -100
	relic_row.offset_bottom = -64
	relic_row.offset_right = 12 * 36 + 40
	relic_row.add_theme_constant_override("separation", 4)
	relic_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	relic_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(relic_row)
	_plus_label = UITheme.make_label("", UITheme.SIZE_NOTE, UITheme.TEXT)
	_plus_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	relic_row.add_child(_plus_label)

	# 附魔状态：右侧竖条位置，元素路线时替换格挡 / 能量条。
	enchant_bar = EnchantBarControl.new()
	enchant_bar.position = Vector2(424.5, 0)
	enchant_bar.size = Vector2(51.4, 159)
	enchant_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enchant_bar.visible = false
	root.add_child(enchant_bar)


func _update_m1_additions() -> void:
	# 金币。
	if GameState.gold != _last_gold:
		_last_gold = GameState.gold
		gold_label.text = str(GameState.gold)
		var tween := create_tween()
		gold_panel.pivot_offset = gold_panel.size * 0.5
		gold_panel.scale = Vector2.ONE * 1.15
		tween.tween_property(gold_panel, "scale", Vector2.ONE, 0.6)

	# 冲刺次数。
	if player != null:
		dash_pips.max_pips = maxi(3, mini(5, player.movement.dash_count))
		dash_pips.available = player.dashes
		dash_pips.queue_redraw()

	# 遗物图标行：新增遗物 0.6 s 高亮。
	if GameState.relics.size() != _last_relic_count:
		var gained_new := _last_relic_count >= 0 and GameState.relics.size() > _last_relic_count
		_last_relic_count = GameState.relics.size()
		_rebuild_relic_row()
		if gained_new:
			_new_relic_timer = 0.6
			_relic_icons.back().modulate = Color(1.6, 1.5, 1.2)
	if _new_relic_timer > 0.0:
		_new_relic_timer = maxf(_new_relic_timer - get_process_delta_time(), 0.0)
		if _new_relic_timer == 0.0 and not _relic_icons.is_empty():
			_relic_icons.back().modulate = Color.WHITE

	# 附魔状态：有附魔时替换右侧竖条；结束后恢复格挡 / 能量条（泠能量条需已解锁）。
	var has_enchant := not GameState.enchant_element.is_empty()
	enchant_bar.visible = has_enchant
	var ling_energy_shown: bool = _current_character == &"ch02_ling" \
			and player.is_ability_unlocked(&"energy_bar")
	vertical_bar.visible = not has_enchant \
		and (ling_energy_shown or player.is_blocking)
	if has_enchant:
		enchant_bar.set_state(GameState.enchant_element, GameState.enchant_time_left)

	# 护盾：写入 Buff 栏条目（图标 + 剩余量 + 剩余秒数）。
	if GameState.shield_amount > 0 and _shield_entry == null:
		_shield_entry = ShieldBuffEntry.new()
		_shield_entry.custom_minimum_size = Vector2(40, 56)
		buff_bar.add_child(_shield_entry)
	elif GameState.shield_amount <= 0 and _shield_entry != null:
		_shield_entry.queue_free()
		_shield_entry = null
	if _shield_entry != null:
		_shield_entry.set_state(GameState.shield_amount, GameState.shield_time)


func _rebuild_relic_row() -> void:
	for icon in _relic_icons:
		icon.queue_free()
	_relic_icons.clear()
	var visible_relics := mini(GameState.relics.size(), 12)
	for i in visible_relics:
		var relic = LootTable.get_relic(GameState.relics[i])
		var color: Color = UITheme.rarity_color(relic.rarity if relic != null else "普通")
		var icon := UITheme.make_icon_placeholder(Vector2(32, 32), color)
		icon.tooltip_text = relic.display_name if relic != null else ""
		relic_row.add_child(icon)
		_relic_icons.append(icon)
		# 「+N」放在图标之后：移到行尾。
		relic_row.move_child(_plus_label, relic_row.get_child_count() - 1)
	var overflow := GameState.relics.size() - visible_relics
	_plus_label.text = "+%d" % overflow if overflow > 0 else ""


func _feed_stylebox() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.04, 0.94)
	style.set_border_width_all(2)
	style.border_color = UITheme.BORDER
	style.set_corner_radius_all(UITheme.CORNER)
	return style
func _setup_character() -> void:
	# 绋：右侧竖条显示格挡（橙色）；泠：显示能量（浅蓝）。
	_current_character = GameState.current_character
	if _current_character == &"ch02_ling":
		vertical_bar.label_text = "能量"
		vertical_bar.fill_color = ENERGY_COLOR
		# 泠能量条解锁「能量条」后才显示（v0.64 解锁制）；每帧由 _process 按解锁状态刷新。
		vertical_bar.visible = false
	else:
		vertical_bar.label_text = "格挡"
		vertical_bar.fill_color = BLOCK_COLOR
		vertical_bar.visible = false
	vertical_bar.refresh_visual()
	# 角色名 · 武器（GameState.CHARACTER_NAMES 统一读名，禁止硬编码）。
	if _character_label == null:
		_character_label = UITheme.make_label("", UITheme.SIZE_NOTE, UITheme.TEXT)
		_character_label.position = Vector2(8, 184)
		$Root.add_child(_character_label)
	_character_label.text = "%s · %s" % [
		GameState.character_display_name(_current_character),
		CharacterLibrary.weapon_name(_current_character),
	]


func _update_portrait() -> void:
	var texture: Texture2D = FACE_NORMAL
	if player != null:
		var ratio := player.health.current_health / maxf(player.health.max_health, 1.0)
		if player.is_dead:
			texture = FACE_DEAD
		elif _hurt_timer > 0.0:
			texture = FACE_HURT
		elif ratio <= 0.3:
			texture = FACE_LOW
	if portrait_image.texture != texture:
		portrait_image.texture = texture


func _on_player_hurt(_amount: int) -> void:
	_hurt_timer = 0.35
	_update_portrait()


func _on_player_died() -> void:
	_update_portrait()
	# 死亡结算会接管全屏反馈，隐藏右下角提示避免压在结算页上。
	item_feed.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"inventory"):
		UIDirector.open_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"map"):
		UIDirector.open_map()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		UIDirector.open_pause()
		get_viewport().set_input_as_handled()


# 右下角物品提示：显示 duration 秒后淡出。
func show_message(text: String, duration := 5.0) -> void:
	if item_entries == null or text.is_empty():
		return
	if player != null and player.is_dead:
		return
	item_feed.visible = true

	var entry := Label.new()
	entry.text = "· " + text
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.add_theme_font_size_override("font_size", 16)
	entry.add_theme_color_override("font_color", Color(0.92, 0.88, 0.74))
	entry.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	entry.add_theme_constant_override("outline_size", 2)
	item_entries.add_child(entry)

	var tween := create_tween()
	tween.tween_interval(duration)
	tween.tween_property(entry, "modulate:a", 0.0, 0.25)
	tween.tween_callback(func() -> void:
		item_entries.remove_child(entry)
		entry.queue_free()
		if item_entries.get_child_count() == 0:
			item_feed.visible = false
	)


func _on_backpack_pressed() -> void:
	UIDirector.open_inventory()


func _on_settings_pressed() -> void:
	UIDirector.open_settings(false)


# --- A2 内置小控件 ---------------------------------------------------------

## 冲刺次数菱形：10 × 10 × 3–5，冷却中亮度 30%（禁止纯颜色表达 → 冷却格加暗边框区分）。
class DashPipsControl extends Control:
	var max_pips := 3
	var available := 3

	func _draw() -> void:
		for i in max_pips:
			var center := Vector2(5 + i * 14, 5)
			var points := PackedVector2Array([
				center + Vector2(0, -5), center + Vector2(5, 0),
				center + Vector2(0, 5), center + Vector2(-5, 0),
			])
			var full := i < available
			var color := UITheme.ACCENT_GOLD if full else UITheme.TEXT_DIM * Color(1, 1, 1, 0.3)
			draw_colored_polygon(points, color)
			draw_polyline(points + PackedVector2Array([points[0]]),
				UITheme.BORDER_FOCUS if full else UITheme.BORDER * Color(1, 1, 1, 0.5), 1.0)


## 附魔状态条：右侧竖条位置，元素色填充 + 剩余秒数；元素色待附魔表定义前用占位色。
class EnchantBarControl extends Control:
	const ELEMENT_COLORS := {
		&"火": Color(0.85, 0.42, 0.20),
		&"冰": Color(0.55, 0.80, 0.95),
		&"雷": Color(0.98, 0.84, 0.30),
		&"毒": Color(0.50, 0.78, 0.38),
	}
	var element := ""
	var time_left := 0.0
	var _label: Label

	func _init() -> void:
		_label = UITheme.make_label("", UITheme.SIZE_NOTE, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_label)

	func set_state(p_element: String, p_time_left: float) -> void:
		element = p_element
		if element != _label.text.get_slice(" ", 0) or int(time_left) != int(p_time_left):
			_label.text = "%s %ds" % [element, int(ceil(p_time_left))]
		time_left = p_time_left
		queue_redraw()

	func _draw() -> void:
		var color: Color = ELEMENT_COLORS.get(StringName(element), UITheme.ACCENT_GOLD)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.045, 0.045, 0.95))
		var height := size.y * clampf(time_left / 10.0, 0.05, 1.0)
		draw_rect(Rect2(Vector2(2, size.y - height), Vector2(size.x - 4, height)), color)
		draw_rect(Rect2(Vector2.ZERO, size), UITheme.BORDER, false, 2.0)


## 护盾 Buff 条目：图标 + 剩余量 + 剩余秒数，写入 Buff 栏（不新增独立血条）。
class ShieldBuffEntry extends Control:
	var amount := 0
	var time_left := 0.0
	var _text_label: Label

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := UITheme.make_icon_placeholder(Vector2(30, 30), Color(0.72, 0.78, 0.95))
		icon.position = Vector2(5, 2)
		add_child(icon)
		_text_label = UITheme.make_label("", UITheme.SIZE_NOTE - 2, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		_text_label.position = Vector2(-2, 34)
		_text_label.size = Vector2(44, 18)
		add_child(_text_label)

	func set_state(p_amount: int, p_time: float) -> void:
		amount = p_amount
		time_left = p_time
		_text_label.text = "%d·%d" % [amount, int(ceil(time_left))]
		queue_redraw()

	func _draw() -> void:
		# 黄色剩余时间环（与 Buff 图标一致的表达方式）。
		draw_arc(Vector2(20, 17), 18.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(time_left / 8.0, 0.0, 1.0),
			24, UITheme.ACCENT_GOLD, 2.0)
