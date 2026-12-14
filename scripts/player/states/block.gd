# 格挡状态：按住格挡键进入；格挡条持续减少，归零或松键后结束。
extends State


func enter(_msg := {}) -> void:
	player.is_blocking = true
	player.block_hold_time = 0.0
	player.hurtbox.damage_reduction = 0.75
	player.velocity.x = 0.0
	player.play_anim(&"block", true)


func exit() -> void:
	player.is_blocking = false
	player.hurtbox.damage_reduction = 0.0
	player.block_regen_cooldown = player.stats.block_regen_delay


func physics_update(delta: float) -> void:
	player.apply_gravity(delta)
	player.block_hold_time += delta
	player.velocity.x = move_toward(
		player.velocity.x, 0.0, player.movement.deceleration * delta
	)
	player.play_anim(&"block")

	if not Input.is_action_pressed(&"block"):
		state_machine.change_state(&"Idle")
		return

	player.block_meter = maxf(0.0, player.block_meter - player.stats.block_drain_rate * delta)
	if player.block_meter <= 0.0:
		state_machine.change_state(&"Idle")
