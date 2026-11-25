# 战斗 HUD：按新版《战斗UI界面模板.psd》布局。
# 左上：画像 + HP / MP / SP；右侧竖条：格挡 / 能量；左侧：Buff；左下：背包；右下：物品提示；右上：设置。
class_name CombatHUD
extends CanvasLayer

const CHARACTER_NAMES := {
	&"ch01_fu": "绋",
	&"ch02_ling": "泠",
}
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
var _hurt_timer := 0.0


func _ready() -> void:
	add_to_group(&"combat_hud")
	_setup_character()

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
		vertical_bar.visible = true
		vertical_bar.set_values(player.energy, player.stats.max_energy)
	else:
		# 绋的格挡条只在格挡中显示，数值为剩余格挡量。
		vertical_bar.visible = player.is_blocking
		vertical_bar.set_values(player.block_meter, player.stats.max_block)
	_update_portrait()


# 绋：右侧竖条显示格挡（橙色）；泠：显示能量（浅蓝）。
func _setup_character() -> void:
	_current_character = GameState.current_character
	if _current_character == &"ch02_ling":
		vertical_bar.label_text = "能量"
		vertical_bar.fill_color = ENERGY_COLOR
		vertical_bar.visible = true
	else:
		vertical_bar.label_text = "格挡"
		vertical_bar.fill_color = BLOCK_COLOR
		vertical_bar.visible = false
	vertical_bar.refresh_visual()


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
	show_message("%s 倒下了" % CHARACTER_NAMES.get(GameState.current_character, "绋"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"inventory"):
		_on_backpack_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"map"):
		show_message("地图系统尚未接入（M1）")
		get_viewport().set_input_as_handled()


# 右下角物品提示：显示 duration 秒后淡出。
func show_message(text: String, duration := 5.0) -> void:
	if item_entries == null or text.is_empty():
		return
	item_feed.visible = true

	var entry := Label.new()
	entry.text = "· " + text
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.add_theme_font_size_override("font_size", 12)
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
	show_message("背包系统尚未接入（M1）")


func _on_settings_pressed() -> void:
	show_message("设置界面尚未接入（M1）")
