extends State


func enter(_msg := {}) -> void:
	player.play_anim(&"jump_rise", true)


func physics_update(delta: float) -> void:
	player.apply_gravity(delta)
	player.handle_horizontal(delta)

	if player.jump_buffer > 0.0 and player.can_double_jump():
		player.consume_jump_buffer()
		player.do_double_jump()
		player.play_anim(&"jump_rise", true)
		return

	if player.wants_dash():
		state_machine.change_state(&"Dash")
		return

	if player.attack_buffer > 0.0 and player.is_down_held() and player.consume_light():
		state_machine.change_state(&"Attack", {"id": &"down_slam"})
		return

	if player.attack_buffer > 0.0 and player.air_attack_available and player.consume_light():
		state_machine.change_state(&"Attack", {"id": &"air_attack"})
		return

	if player.velocity.y >= 0.0:
		state_machine.change_state(&"JumpFall")
		return

	if player.is_on_floor():
		state_machine.change_state(&"Idle")
