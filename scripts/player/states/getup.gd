extends State

var timer := 0.0


func enter(_msg := {}) -> void:
	player.play_anim(&"getup", true)
	player.velocity = Vector2.ZERO
	player.invuln_timer = maxf(player.invuln_timer, 0.4)
	timer = 0.4


func physics_update(delta: float) -> void:
	player.velocity.x = 0.0
	player.apply_gravity(delta)
	timer -= delta
	if timer <= 0.0:
		state_machine.change_state(&"Idle")
