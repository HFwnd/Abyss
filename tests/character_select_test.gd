# M1.5 角色选择测试：选绋 / 选泠的资源装配、冲刺上限、格挡可用性、能量初始、重开保留角色。
# 运行：godot --headless --path . res://tests/character_select_test.tscn
extends Node

var passed := 0
var failed := 0


func _ready() -> void:
	await run()
	print("Results: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func run() -> void:
	await get_tree().process_frame
	_test_select_ui()
	await _test_fu_setup()
	await _test_ling_setup()
	await _test_restart_keeps_character()
	await _test_confirm_starts_run()
	# 还原默认角色，避免影响其他测试。
	GameState.current_character = &"ch01_fu"


func _test_select_ui() -> void:
	var packed: PackedScene = load("res://scenes/ui/character_select.tscn")
	assert_true(packed != null, "select_scene_loads")
	if packed == null:
		return
	var select := packed.instantiate()
	add_child(select)
	await get_tree().process_frame

	# 两张卡片：默认绋，切换后泠；越界循环。
	assert_true(select.selected_character() == &"ch01_fu", "select_default_fu")
	select.select_index(1)
	assert_true(select.selected_character() == &"ch02_ling", "select_switch_ling")
	select.select_index(2)
	assert_true(select.selected_character() == &"ch01_fu", "select_wraps_forward")
	select.select_index(-1)
	assert_true(select.selected_character() == &"ch02_ling", "select_wraps_backward")

	# 应用选择写 GameState，但不动局内资源。
	GameState.add_relic(&"test_relic")
	select.apply_selection()
	assert_true(GameState.current_character == &"ch02_ling", "apply_selection_writes_id")
	assert_true(GameState.relics.size() == 1, "apply_selection_keeps_run_state")
	GameState.relics.clear()

	select.queue_free()
	await get_tree().process_frame


func _test_fu_setup() -> void:
	GameState.current_character = &"ch01_fu"
	var room := await _spawn_room()
	if room == null:
		return
	var player: Player = room.get_node("Player")
	assert_true(player.character_id == &"ch01_fu", "fu_character_id")
	assert_true(player.movement.dash_count == 2, "fu_dash_count_2")
	assert_true(player.dashes == 2, "fu_dashes_initialized_2_2")
	assert_true(player.can_block(), "fu_can_block")
	assert_true(player.base_tint == Color.WHITE, "fu_no_tint")
	# 全局手感按角色配置：绋土狼 0.08 / 缓冲 0.10。
	assert_true(is_equal_approx(player.coyote_time, 0.08), "fu_coyote_0_08")
	assert_true(is_equal_approx(player.input_buffer, 0.10), "fu_input_buffer_0_10")
	assert_true(player.attack_set.get_attack(&"light_1") != null, "fu_attack_set_loaded")
	_cleanup_room(room)


func _test_ling_setup() -> void:
	GameState.current_character = &"ch02_ling"
	var room := await _spawn_room()
	if room == null:
		return
	var player: Player = room.get_node("Player")
	assert_true(player.character_id == &"ch02_ling", "ling_character_id")
	assert_true(player.movement.dash_count == 3, "ling_dash_count_3")
	assert_true(player.dashes == 3, "ling_dashes_initialized_3_3")
	assert_true(player.movement.dash_speed == 1050.0, "ling_dash_speed")
	assert_true(player.movement.dash_duration == 0.23, "ling_dash_duration")
	# 格挡不可进入；能量条初始 0。
	assert_true(not player.can_block(), "ling_cannot_block")
	assert_true(player.energy == 0.0, "ling_energy_initial_0")
	assert_true(player.stats.max_mp == 100.0, "ling_mp_100")
	# 占位美术复用 fu manifest + 冷色 tint。
	assert_true(player.manifest_path == "res://assets/characters/ch01_fu/animations/manifest.json",
			"ling_placeholder_manifest")
	assert_true(player.base_tint == Color(0.80, 0.88, 1.0), "ling_tint")
	# 泠土狼 0.12 / 缓冲 0.10（两人相同）。
	assert_true(is_equal_approx(player.coyote_time, 0.12), "ling_coyote_0_12")
	assert_true(is_equal_approx(player.input_buffer, 0.10), "ling_input_buffer_0_10")
	_cleanup_room(room)


func _test_restart_keeps_character() -> void:
	GameState.current_character = &"ch02_ling"
	# 重开路径：RunManager.start_run → GameState.reset_run；两者都不得清 current_character。
	GameState.reset_run()
	assert_true(GameState.current_character == &"ch02_ling", "reset_run_keeps_character")
	RunManager.start_run()
	assert_true(GameState.current_character == &"ch02_ling", "start_run_keeps_character")


## M1-2 闭环入口：confirm → start_run 生成 Act1 图并进入选路待命；
## 旧直跳已移除——confirm 不得切换场景（选完第一间房才进 m1_room）。
func _test_confirm_starts_run() -> void:
	RunManager.auto_reload_scene = false
	GameState.current_character = &"ch01_fu"
	var packed: PackedScene = load("res://scenes/ui/character_select.tscn")
	assert_true(packed != null, "confirm_scene_loads")
	if packed == null:
		return
	var select := packed.instantiate()
	add_child(select)
	await get_tree().process_frame
	var scene_before := get_tree().current_scene
	select.confirm()
	assert_true(select._confirmed, "confirm_flag_set")
	assert_true(RunManager.graph != null, "confirm_starts_run_graph")
	assert_true(RunManager.awaiting_route, "confirm_awaits_route")
	assert_eq(get_tree().current_scene, scene_before, "confirm_no_scene_switch")
	# 防重入：二次 confirm 不再重开（seed 不变）。
	var seed_after_first := RunManager.run_seed
	select.confirm()
	assert_eq(RunManager.run_seed, seed_after_first, "confirm_reentry_guard")
	select.queue_free()
	await get_tree().process_frame


# --- 助手 -----------------------------------------------------------------

func _spawn_room() -> Node:
	var packed: PackedScene = load("res://scenes/rooms/m0_room.tscn")
	if packed == null:
		assert_true(false, "room_scene_loads")
		return null
	var room := packed.instantiate()
	add_child(room)
	await get_tree().physics_frame
	return room


func _cleanup_room(room: Node) -> void:
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s (actual=%s expected=%s)" % [label, str(actual), str(expected)])
