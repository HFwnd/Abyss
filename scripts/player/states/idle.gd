extends State


func enter(_msg := {}) -> void:
	player.play_anim(&"idle", true)
	player.velocity.x = 0.0
	player.air_jumps_left = player.movement.max_air_jumps
	player.air_attack_available = true


func physics_update(delta: float) -> void:
	player.apply_gravity(delta)

	if player.jump_buffer > 0.0 and player.can_ground_jump():
		player.consume_jump_buffer()
		player.do_ground_jump()
		state_machine.change_state(&"JumpRise")
		return

	if player.wants_dash():
		state_machine.change_state(&"Dash")
		return

	if player.is_down_held() and player.is_on_floor():
		state_machine.change_state(&"Crouch")
		return

	if Input.is_action_pressed(&"block") and player.is_on_floor() and player.can_block():
		state_machine.change_state(&"Block")
		return

	if player.skill_buffer > 0.0 and player.consume_skill():
		state_machine.change_state(&"Skill", {"id": &"skill_1"})
		return

	if player.special_buffer > 0.0 and player.route_skill_available \
			and player.consume_special():
		state_machine.change_state(&"Skill", {"id": player.route_skill.id})
		return

	if player.heavy_buffer > 0.0 and player.consume_heavy():
		state_machine.change_state(&"Attack", {"id": &"heavy"})
		return

	if player.attack_buffer > 0.0 and player.consume_light():
		state_machine.change_state(&"Attack", {"id": player.next_light_id()})
		return

	if absf(player.input_axis()) > 0.01:
		state_machine.change_state(&"Run")
		return

	if not player.is_on_floor():
		state_machine.change_state(&"JumpFall")
