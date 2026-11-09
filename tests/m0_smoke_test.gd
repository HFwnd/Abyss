# M0 冒烟测试：场景加载、移动、攻击判定、伤害公式、死亡状态。
# 运行：
#   godot --headless --path . res://tests/m0_smoke_test.tscn
extends Node

var passed := 0
var failed := 0

var room: Node
var player: Player
var hound: Hound


func _ready() -> void:
	await run()
	print("Results: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func run() -> void:
	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/rooms/m0_room.tscn")
	assert_true(packed != null, "room_scene_loads")
	if packed == null:
		return

	room = packed.instantiate()
	add_child(room)
	await get_tree().process_frame
	await get_tree().physics_frame
	_test_input_map()

	player = room.get_node("Player") as Player
	assert_true(player != null, "player_exists")
	if player == null:
		return

	assert_eq(player.state_machine.current_name, &"Idle", "initial_state_idle")
	assert_eq(player.health.current_health, 100, "player_full_hp")

	var hounds := get_tree().get_nodes_in_group(&"enemy")
	assert_eq(hounds.size(), 4, "four_hounds")
	if not hounds.is_empty():
		hound = hounds[0] as Hound
		assert_true(hound != null, "hound_exists")
	for enemy in hounds:
		(enemy as Hound).set_physics_process(false)

	_test_damage_resolver()
	await _test_movement()
	await _test_jump_and_dash()
	await _test_dash_attack()
	await _test_air_attack_hover()
	await _test_air_dash_no_attack()
	await _test_dodge_slowmo()
	await _test_ling_bullet_time()
	await _test_air_attack_limit()
	await _test_camera_follow()
	await _test_attack_hits_hound()
	await _test_combo_chain()
	await _test_combo_turn()
	await _test_tap_light_input()
	await _test_hold_heavy_input()
	await _test_heavy_key_alias()
	await _test_attack_dash_cancel()
	await _test_air_attack_double_jump_cancel()
	await _test_guard_categories()
	await _test_player_attack_reactions()
	await _test_crouch_and_attack()
	await _test_down_slam_speed()
	await _test_knockdown_getup()
	await _test_invuln_opacity()
	_test_telegraph_front()
	await _test_enemy_death_launch()
	await _test_elite_death_animation()
	await _test_death()


func _test_input_map() -> void:
	var jump_codes := _key_codes(&"jump")
	assert_true(KEY_SPACE in jump_codes, "input_jump_space")
	assert_true(KEY_K in jump_codes, "input_jump_k")
	assert_true(KEY_UP in jump_codes, "input_jump_up")
	assert_true(not (KEY_W in jump_codes), "input_jump_no_w")
	assert_true(KEY_U in _key_codes(&"skill"), "input_skill_u")
	assert_true(KEY_I in _key_codes(&"special"), "input_special_i")
	assert_true(not (KEY_K in _key_codes(&"heavy")), "input_heavy_no_k")


func _key_codes(action: StringName) -> Array:
	var codes: Array = []
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			codes.append(event.physical_keycode)
	return codes


func _test_damage_resolver() -> void:
	var base := DamageResolver.resolve(20.0, 1.0, 0.0, 0.0)
	assert_eq(base.amount, 10, "damage_base")
	var resisted := DamageResolver.resolve(20.0, 1.0, 0.1, 0.0)
	assert_eq(resisted.amount, 9, "damage_resistance_10pct")
	var crit := DamageResolver.resolve(20.0, 1.0, 0.0, 1.0)
	assert_eq(crit.amount, 15, "damage_crit_1_5x")
	assert_true(crit.crit, "damage_crit_flag")


func _test_movement() -> void:
	Input.action_press(&"move_right")
	await _wait_physics(12)
	assert_true(player.velocity.x > 0.0, "run_velocity_positive")
	assert_eq(player.state_machine.current_name, &"Run", "state_run")
	Input.action_release(&"move_right")

	await _wait_physics(12)
	assert_true(absf(player.velocity.x) < 1.0, "run_stops")
	assert_eq(player.state_machine.current_name, &"Idle", "state_idle_after_release")


func _test_jump_and_dash() -> void:
	Input.action_press(&"jump")
	await _wait_physics(1)
	Input.action_release(&"jump")
	await _wait_physics(1)
	assert_true(player.velocity.y < 0.0, "jump_velocity_negative")
	assert_eq(player.state_machine.current_name, &"JumpRise", "state_jump_rise")

	for i in 90:
		await _wait_physics(1)
		if player.is_on_floor():
			break
	assert_true(player.is_on_floor(), "landed_after_jump")

	Input.action_press(&"dash")
	await _wait_physics(1)
	Input.action_release(&"dash")
	await _wait_physics(1)
	assert_eq(player.state_machine.current_name, &"Dash", "state_dash")
	assert_eq(player.dashes, 1, "dash_consumed")
	await _wait_physics(20)


func _test_dash_attack() -> void:
	player.global_position = Vector2(900, 960)
	player.velocity = Vector2.ZERO
	player.dashes = 2
	player.exhausted_timer = 0.0
	await _wait_physics(2)

	player.state_machine.change_state(&"Dash")
	await _wait_physics(2)
	player.attack_buffer = 0.1
	await _wait_physics(2)
	assert_eq(player.state_machine.current_name, &"Attack", "dash_attack_state")
	assert_eq(player.current_attack.id, &"dash_attack", "dash_attack_id")
	assert_true(absf(player.velocity.x) < 50.0, "dash_attack_stops")
	await _wait_physics(30)


func _test_air_attack_hover() -> void:
	player.global_position = Vector2(900, 760)
	player.velocity = Vector2(0, 300)
	await _wait_physics(1)
	player.state_machine.change_state(&"Attack", {"id": &"air_attack"})
	await _wait_physics(6)
	assert_true(absf(player.velocity.y) < 1.0, "air_attack_hover")
	await _wait_physics(30)
	assert_true(player.velocity.y > 0.0, "air_attack_falls_after")


func _test_air_dash_no_attack() -> void:
	player.global_position = Vector2(600, 400)
	player.velocity = Vector2(0, 200)
	player.dashes = 2
	player.exhausted_timer = 0.0
	await _wait_physics(2)

	player.state_machine.change_state(&"Dash")
	await _wait_physics(2)
	player.attack_buffer = 0.1
	await _wait_physics(2)
	assert_eq(player.state_machine.current_name, &"Dash", "air_dash_ignores_attack")
	assert_true(player.current_attack == null, "air_dash_no_dash_attack")

	# 空中冲刺结束后可以接空中平A；冲刺已重置空中平A次数。
	await _wait_physics(20)
	player.attack_buffer = 0.1
	await _wait_physics(2)
	assert_eq(player.current_attack.id, &"air_attack", "air_dash_then_air_attack")
	await _wait_physics(35)


func _test_dodge_slowmo() -> void:
	player.global_position = Vector2(900, 960)
	player.velocity = Vector2.ZERO
	player.dashes = 2
	player.exhausted_timer = 0.0
	await _wait_physics(1)

	player.state_machine.change_state(&"Dash")
	await _wait_physics(1)
	assert_eq(player.state_machine.current_name, &"Dash", "dodge_test_in_dash")

	var hp_before := player.health.current_health
	var dodged_hit := player.hurtbox.receive_hit({
		"amount": 10,
		"crit": false,
		"from_position": player.global_position + Vector2(20, 0),
	})
	assert_true(not dodged_hit, "dodge_ignores_damage")
	assert_eq(player.health.current_health, hp_before, "dodge_no_damage")

	await get_tree().process_frame
	assert_true(Engine.time_scale < 0.9, "dodge_slowmo_active")

	await get_tree().create_timer(0.7, true, false, true).timeout
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "dodge_slowmo_restores")
	Engine.time_scale = 1.0


func _test_ling_bullet_time() -> void:
	GameState.current_character = &"ch02_ling"
	player.global_position = Vector2(600, 960)
	player.velocity = Vector2.ZERO
	player.dashes = 2
	player.exhausted_timer = 0.0
	await _wait_physics(2)

	player.state_machine.change_state(&"Dash")
	await _wait_physics(1)
	player.hurtbox.receive_hit({
		"amount": 10,
		"crit": false,
		"from_position": player.global_position + Vector2(20, 0),
	})
	await get_tree().process_frame
	assert_true(Engine.time_scale < 0.2, "bullet_time_scale")

	await get_tree().create_timer(1.2, true, false, true).timeout
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "bullet_time_restores")
	Engine.time_scale = 1.0
	GameState.current_character = &"ch01_fei"


func _test_air_attack_limit() -> void:
	player.global_position = Vector2(600, 300)
	player.velocity = Vector2.ZERO
	player.air_attack_available = true
	await _wait_physics(2)

	player.state_machine.change_state(&"Attack", {"id": &"air_attack"})
	await _wait_physics(1)
	assert_true(not player.air_attack_available, "air_attack_consumed")

	player.do_double_jump()
	assert_true(player.air_attack_available, "double_jump_resets_air_attack")

	player.air_attack_available = false
	player.dashes = 2
	player.exhausted_timer = 0.0
	player.state_machine.change_state(&"Dash")
	await _wait_physics(1)
	assert_true(player.air_attack_available, "air_dash_resets_air_attack")

	player.global_position = Vector2(900, 960)
	player.state_machine.change_state(&"Idle")
	await _wait_physics(1)
	assert_true(player.air_attack_available, "landing_resets_air_attack")


func _test_camera_follow() -> void:
	var camera := player.get_node("Camera2D") as Camera2D
	player.global_position = Vector2(700, 960)
	await _wait_physics(60)
	var before := camera.get_screen_center_position().x

	player.global_position = Vector2(1700, 960)
	await _wait_physics(60)
	var after := camera.get_screen_center_position().x
	assert_true(after > before + 200.0, "camera_follows_player")


func _test_attack_hits_hound() -> void:
	if hound == null:
		return

	# 隔离上一次攻击的残留判定盒，并重置目标状态。
	player.state_machine.change_state(&"Idle")
	player.hitbox.deactivate()
	await _wait_physics(5)
	hound.health.current_health = hound.health.max_health
	hound.health.invulnerable = false
	hound.state = Hound.AI.PATROL
	hound.state_timer = 0.0
	hound.hurtbox.enabled = true
	hound.set_physics_process(false)
	hound.global_position = player.global_position + Vector2(40, 0)
	player.facing = 1
	var before := hound.health.current_health

	player.state_machine.change_state(&"Attack", {"id": &"light_1"})
	assert_eq(player.state_machine.current_name, &"Attack", "state_attack")
	assert_eq(player.current_attack.id, &"light_1", "attack_id_light_1")

	await _wait_physics(11)
	assert_true(hound.health.current_health < before, "attack_damages_hound")
	# 20 攻击力 × 0.8 轻击倍率 × 0.5 防御区 = 8
	assert_eq(before - hound.health.current_health, 8, "attack_damage_amount")
	assert_true(
		get_tree().get_nodes_in_group(&"damage_number").size() > 0,
		"damage_number_spawned"
	)
	assert_true(
		get_tree().get_nodes_in_group(&"hit_spark").size() > 0,
		"hit_spark_spawned"
	)

	await _wait_physics(20)
	assert_eq(player.state_machine.current_name, &"Idle", "attack_returns_idle")


func _test_combo_chain() -> void:
	if hound != null:
		hound.global_position = Vector2(3000, 960)

	player.state_machine.change_state(&"Attack", {"id": &"light_1"})
	await _wait_physics(17)
	player.attack_buffer = 0.1
	await _wait_physics(2)
	assert_eq(player.current_attack.id, &"light_2", "combo_light_2")

	await _wait_physics(17)
	player.attack_buffer = 0.1
	await _wait_physics(2)
	assert_eq(player.current_attack.id, &"light_3", "combo_light_3")

	await _wait_physics(40)
	assert_eq(player.state_machine.current_name, &"Idle", "combo_returns_idle")


func _test_combo_turn() -> void:
	player.global_position = Vector2(900, 960)
	player.velocity = Vector2.ZERO
	player.facing = 1
	await _wait_physics(2)

	player.state_machine.change_state(&"Attack", {"id": &"light_1"})
	await _wait_physics(17)
	Input.action_press(&"move_left")
	player.attack_buffer = 0.1
	await _wait_physics(2)
	assert_eq(player.current_attack.id, &"light_2", "combo_turn_next_attack")
	assert_eq(player.facing, -1, "combo_turn_facing")
	Input.action_release(&"move_left")
	await _wait_physics(40)


func _reset_player_ground() -> void:
	Input.action_release(&"light")
	Input.action_release(&"heavy")
	player.global_position = Vector2(600, 960)
	player.velocity = Vector2.ZERO
	player.health.current_health = 100
	player.health.invulnerable = false
	player.invuln_timer = 0.0
	player.hurtbox.enabled = true
	player.dashes = player.movement.dash_count
	player.exhausted_timer = 0.0
	player.air_jumps_left = player.movement.max_air_jumps
	player.state_machine.change_state(&"Idle")
	await _wait_physics(2)


# 地面短按普攻：松开时才出轻击。
func _test_tap_light_input() -> void:
	await _reset_player_ground()
	Input.action_press(&"light")
	await _wait_physics(3)
	Input.action_release(&"light")
	await _wait_physics(2)
	assert_eq(player.state_machine.current_name, &"Attack", "tap_light_state")
	assert_true(player.current_attack != null, "tap_light_attack")
	if player.current_attack != null:
		assert_eq(player.current_attack.id, &"light_1", "tap_light_id")
	await _wait_physics(30)
	assert_eq(player.state_machine.current_name, &"Idle", "tap_light_returns_idle")


# 地面长按普攻到阈值：直接出重击；松开不追加轻击。
func _test_hold_heavy_input() -> void:
	await _reset_player_ground()
	Input.action_press(&"light")
	for i in 24:
		await _wait_physics(1)
		if player.current_attack != null and player.current_attack.id == &"heavy":
			break
	assert_eq(player.state_machine.current_name, &"Attack", "hold_heavy_state")
	assert_true(player.current_attack != null, "hold_heavy_attack")
	if player.current_attack != null:
		assert_eq(player.current_attack.id, &"heavy", "hold_heavy_id")
	Input.action_release(&"light")
	await _wait_physics(2)
	assert_true(
		player.current_attack != null and player.current_attack.id == &"heavy",
		"hold_heavy_release_no_light"
	)
	await _wait_physics(55)
	assert_eq(player.state_machine.current_name, &"Idle", "hold_heavy_returns_idle")


# K / Y 独立重击键保留为调试入口。
func _test_heavy_key_alias() -> void:
	await _reset_player_ground()
	Input.action_press(&"heavy")
	await _wait_physics(2)
	Input.action_release(&"heavy")
	assert_true(player.current_attack != null, "heavy_key_attack")
	if player.current_attack != null:
		assert_eq(player.current_attack.id, &"heavy", "heavy_key_id")
	await _wait_physics(55)
	assert_eq(player.state_machine.current_name, &"Idle", "heavy_key_returns_idle")


# 轻击启动后可被冲刺取消。
func _test_attack_dash_cancel() -> void:
	await _reset_player_ground()
	player.facing = 1
	player.state_machine.change_state(&"Attack", {"id": &"light_1"})
	await _wait_physics(10)
	Input.action_press(&"dash")
	await _wait_physics(2)
	Input.action_release(&"dash")
	assert_eq(player.state_machine.current_name, &"Dash", "attack_dash_cancel")
	await _wait_physics(30)
	assert_eq(player.state_machine.current_name, &"Idle", "attack_dash_cancel_returns_idle")


# 空中攻击可被二段跳取消，并消耗一次空中跳跃。
func _test_air_attack_double_jump_cancel() -> void:
	await _reset_player_ground()
	player.global_position = Vector2(600, 500)
	player.velocity = Vector2.ZERO
	player.air_jumps_left = player.movement.max_air_jumps
	await _wait_physics(1)
	player.state_machine.change_state(&"Attack", {"id": &"air_attack"})
	await _wait_physics(3)
	Input.action_press(&"jump")
	await _wait_physics(2)
	Input.action_release(&"jump")
	assert_eq(player.state_machine.current_name, &"JumpRise", "air_attack_double_jump_cancel")
	assert_eq(player.air_jumps_left, 0, "air_attack_cancel_uses_air_jump")
	await _wait_physics(40)
	await _reset_player_ground()


func _hit_hound(target: Hound, kind: int, amount := 8) -> bool:
	target.health.current_health = target.health.max_health
	target.health.invulnerable = false
	target.state = Hound.AI.PATROL
	target.state_timer = 0.0
	target.hurtbox.enabled = true
	var applied := target.hurtbox.receive_hit({
		"amount": amount,
		"crit": false,
		"from_position": target.global_position + Vector2(30, 0),
		"attack_kind": kind,
	})
	HitFeedback.reset_time_scale()
	return applied


func _test_guard_categories() -> void:
	var scene: PackedScene = load("res://scenes/enemies/hound.tscn")
	var target := scene.instantiate() as Hound
	room.get_node("Enemies").add_child(target)
	target.set_physics_process(false)
	await _wait_physics(1)

	target.hurtbox.guard = CombatTypes.HurtGuard.NORMAL
	_hit_hound(target, CombatTypes.AttackKind.LIGHT)
	assert_eq(target.state, Hound.AI.HURT, "guard_normal_light_staggers")
	assert_eq(target.health.current_health, target.health.max_health - 8, "guard_normal_light_damage")

	target.hurtbox.guard = CombatTypes.HurtGuard.HARD
	_hit_hound(target, CombatTypes.AttackKind.LIGHT)
	assert_eq(target.state, Hound.AI.PATROL, "guard_hard_light_no_stagger")
	assert_eq(target.health.current_health, target.health.max_health - 8, "guard_hard_light_damage")

	_hit_hound(target, CombatTypes.AttackKind.HEAVY)
	assert_eq(target.state, Hound.AI.HURT, "guard_hard_heavy_staggers")

	target.hurtbox.guard = CombatTypes.HurtGuard.ARMOR
	_hit_hound(target, CombatTypes.AttackKind.LIGHT)
	assert_eq(target.state, Hound.AI.PATROL, "guard_armor_light_no_stagger")
	_hit_hound(target, CombatTypes.AttackKind.HEAVY)
	assert_eq(target.state, Hound.AI.PATROL, "guard_armor_heavy_no_stagger")

	target.hurtbox.guard = CombatTypes.HurtGuard.INVINCIBLE
	var applied := _hit_hound(target, CombatTypes.AttackKind.HEAVY)
	assert_true(not applied, "guard_invincible_no_hit")
	assert_eq(target.health.current_health, target.health.max_health, "guard_invincible_no_damage")

	target.queue_free()
	await _wait_physics(1)


func _player_hit_info(kind: int) -> Dictionary:
	return {
		"amount": 5,
		"crit": false,
		"from_position": player.global_position + Vector2(30, 0),
		"attack_kind": kind,
	}


func _reset_player_for_hit() -> void:
	player.global_position = Vector2(600, 960)
	player.velocity = Vector2.ZERO
	player.health.current_health = 100
	player.invuln_timer = 0.0
	player.health.invulnerable = false
	player.hurtbox.enabled = true
	player.state_machine.change_state(&"Idle")


func _test_player_attack_reactions() -> void:
	# 轻击：只僵直，不击飞
	_reset_player_for_hit()
	await _wait_physics(2)
	player.hurtbox.receive_hit(_player_hit_info(CombatTypes.AttackKind.LIGHT))
	assert_eq(player.state_machine.current_name, &"Hurt", "player_light_stagger")
	assert_true(player.velocity.y >= -1.0, "player_light_no_launch")
	HitFeedback.reset_time_scale()
	await _wait_physics(25)

	# 重击：击飞 + 二段跳解锁后的空中受身
	_reset_player_for_hit()
	await _wait_physics(2)
	player.hurtbox.receive_hit(_player_hit_info(CombatTypes.AttackKind.HEAVY))
	assert_eq(player.state_machine.current_name, &"Hurt", "player_heavy_hurt")
	assert_true(player.velocity.y < 0.0, "player_heavy_launch")
	HitFeedback.reset_time_scale()
	await _wait_physics(2)
	player.jump_buffer = 0.1
	await _wait_physics(2)
	assert_eq(player.state_machine.current_name, &"JumpFall", "player_air_recover")
	await _wait_physics(40)

	# 抓取：控制结束后击飞
	_reset_player_for_hit()
	await _wait_physics(2)
	player.hurtbox.receive_hit(_player_hit_info(CombatTypes.AttackKind.GRAB))
	assert_eq(player.state_machine.current_name, &"Grabbed", "player_grab_hold")
	HitFeedback.reset_time_scale()
	await get_tree().create_timer(0.8, true, false, true).timeout
	assert_true(player.state_machine.current_name != &"Grabbed", "player_grab_releases")


func _test_crouch_and_attack() -> void:
	_reset_player_for_hit()
	await _wait_physics(2)
	Input.action_press(&"down")
	await _wait_physics(2)
	assert_eq(player.state_machine.current_name, &"Crouch", "crouch_entered")

	player.attack_buffer = 0.1
	await _wait_physics(2)
	assert_eq(player.current_attack.id, &"crouch_attack", "crouch_attack_started")
	Input.action_release(&"down")
	await _wait_physics(25)


func _test_down_slam_speed() -> void:
	player.global_position = Vector2(600, 400)
	player.velocity = Vector2.ZERO
	await _wait_physics(2)
	player.state_machine.change_state(&"Attack", {"id": &"down_slam"})
	await _wait_physics(1)
	assert_true(player.velocity.y >= 1300.0, "down_slam_fast_fall")
	await _wait_physics(40)


func _test_knockdown_getup() -> void:
	_reset_player_for_hit()
	await _wait_physics(2)
	player.hurtbox.receive_hit(_player_hit_info(CombatTypes.AttackKind.HEAVY))
	HitFeedback.reset_time_scale()

	var saw_knockdown := false
	for i in 120:
		await _wait_physics(1)
		if player.state_machine.current_name == &"KnockedDown":
			saw_knockdown = true
			break
	assert_true(saw_knockdown, "knockdown_entered")

	var saw_getup := false
	for i in 60:
		await _wait_physics(1)
		if player.state_machine.current_name == &"GetUp":
			saw_getup = true
			break
	assert_true(saw_getup, "getup_entered")

	var idle := false
	for i in 60:
		await _wait_physics(1)
		if player.state_machine.current_name == &"Idle":
			idle = true
			break
	assert_true(idle, "getup_returns_idle")


func _test_invuln_opacity() -> void:
	_reset_player_for_hit()
	await _wait_physics(2)
	player.hurtbox.receive_hit(_player_hit_info(CombatTypes.AttackKind.LIGHT))
	HitFeedback.reset_time_scale()
	await _wait_physics(1)
	assert_true(player.sprite.modulate.a < 0.9, "invuln_opacity_low")

	await _wait_physics(70)
	assert_true(is_equal_approx(player.sprite.modulate.a, 1.0), "invuln_opacity_restored")


func _test_telegraph_front() -> void:
	if hound == null:
		return
	hound.attack_kind = CombatTypes.AttackKind.HEAVY
	hound.facing = 1
	hound._show_telegraph()
	assert_true(hound.telegraph.visible, "telegraph_heavy_visible")
	assert_true(hound.telegraph.position.x > 0.0, "telegraph_front_right")

	hound.facing = -1
	hound._show_telegraph()
	assert_true(hound.telegraph.position.x < 0.0, "telegraph_front_left")

	hound.telegraph.visible = false
	hound.sprite.modulate = Color.WHITE
	hound.attack_kind = CombatTypes.AttackKind.LIGHT


func _test_enemy_death_launch() -> void:
	if hound == null:
		return
	hound.set_physics_process(true)
	hound.global_position = Vector2(800, 960)
	hound.state = Hound.AI.PATROL
	hound.tier = Hound.Tier.NORMAL
	hound.health.current_health = 5
	hound.health.invulnerable = false
	await _wait_physics(2)

	var numbers_before := get_tree().get_nodes_in_group(&"damage_number").size()
	var hit := hound.hurtbox.receive_hit({
		"amount": 10,
		"crit": false,
		"from_position": hound.global_position + Vector2(30, 0),
	})
	assert_true(hit, "enemy_lethal_hit_applied")
	await _wait_physics(1)
	assert_eq(hound.state, Hound.AI.DEAD, "enemy_state_dead")
	assert_true(hound.velocity.y < 0.0, "enemy_death_launch")
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "enemy_death_no_slowmo")
	assert_true(
		get_tree().get_nodes_in_group(&"damage_number").size() > numbers_before,
		"enemy_final_damage_number"
	)


func _test_elite_death_animation() -> void:
	var elite: Hound = null
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if enemy != hound:
			elite = enemy as Hound
			break
	if elite == null:
		return

	elite.set_physics_process(true)
	elite.tier = Hound.Tier.ELITE
	elite.global_position = Vector2(1000, 960)
	elite.state = Hound.AI.PATROL
	elite.health.current_health = 5
	elite.health.invulnerable = false
	await _wait_physics(2)

	elite.hurtbox.receive_hit({
		"amount": 10,
		"crit": false,
		"from_position": elite.global_position + Vector2(30, 0),
	})
	await _wait_physics(1)
	assert_eq(elite.state, Hound.AI.DEAD, "elite_state_dead")
	assert_true(absf(elite.velocity.x) < 1.0, "elite_no_launch")


func _test_death() -> void:
	player.global_position = Vector2(600, 960)
	player.velocity = Vector2.ZERO
	player.invuln_timer = 0.0
	player.health.invulnerable = false
	player.health.current_health = 5
	player.hurtbox.enabled = true
	await _wait_physics(2)
	player.health.invulnerable = false

	var numbers_before := get_tree().get_nodes_in_group(&"damage_number").size()
	var hit := player.hurtbox.receive_hit({
		"amount": 10,
		"crit": false,
		"from_position": player.global_position + Vector2(30, 0),
	})
	assert_true(hit, "player_lethal_hit_applied")
	await _wait_physics(1)
	assert_true(player.is_dead, "player_dead_flag")
	assert_eq(player.state_machine.current_name, &"Dead", "state_dead")
	assert_true(Engine.time_scale < 0.5, "player_death_slowmo")
	assert_true(player.velocity.y < 0.0 or player.global_position.y < 960.0, "player_death_launch")
	assert_true(
		get_tree().get_nodes_in_group(&"damage_number").size() > numbers_before,
		"player_final_damage_number"
	)

	await get_tree().create_timer(2.0, true, false, true).timeout
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "player_death_slowmo_ends_on_land")
	assert_true(player.is_on_floor(), "player_body_landed")
	Engine.time_scale = 1.0


func _wait_physics(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func assert_true(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, expected, actual])
