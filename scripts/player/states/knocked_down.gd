extends State

var timer := 0.0


func enter(_msg := {}) -> void:
	player.play_anim(&"knockdown", true)
	player.hitbox.deactivate()
	player.velocity = Vector2.ZERO
	player.invuln_timer = maxf(player.invuln_timer, 0.8)
	timer = 0.5


func physics_update(delta: float) -> void:
	player.velocity = Vector2.ZERO
	player.apply_gravity(delta)
	timer -= delta
	if timer <= 0.0:
		state_machine.change_state(&"GetUp")
