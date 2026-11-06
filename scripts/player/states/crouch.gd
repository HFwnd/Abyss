extends State


func enter(_msg := {}) -> void:
	player.play_anim(&"crouch", true)
	player.velocity.x = 0.0
	player.air_jumps_left = player.movement.max_air_jumps
	player.air_attack_available = true


func physics_update(delta: float) -> void:
	player.apply_gravity(delta)
	player.velocity.x = move_toward(player.velocity.x, 0.0, player.movement.deceleration * delta)

	if not player.is_down_held():
		state_machine.change_state(&"Idle")
		return

	if player.jump_buffer > 0.0 and player.can_ground_jump():
		player.consume_jump_buffer()
		player.do_ground_jump()
		state_machine.change_state(&"JumpRise")
		return

	if player.attack_buffer > 0.0 and player.consume_light():
		state_machine.change_state(&"Attack", {"id": &"crouch_attack"})
		return
