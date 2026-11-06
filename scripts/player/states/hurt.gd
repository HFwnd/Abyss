extends State

var timer := 0.0
var can_recover := false
var _was_airborne := false


func enter(msg := {}) -> void:
	player.play_anim(&"hurt", true)
	player.hitbox.deactivate()
	player.velocity = msg.get("knockback", Vector2.ZERO)
	can_recover = bool(msg.get("can_recover", false))
	_was_airborne = false
	# 重击 / 抓取后的击飞给足受身与空中时间。
	timer = 1.0 if can_recover else player.movement.hurt_stagger


func physics_update(delta: float) -> void:
	# 重击击飞后，空中按跳键受身（需要二段跳已解锁）。
	if can_recover and not player.is_on_floor() and player.jump_buffer > 0.0 \
			and player.movement.max_air_jumps > 0:
		player.consume_jump_buffer()
		player.do_air_recover()
		state_machine.change_state(&"JumpFall")
		return

	if not player.is_on_floor():
		_was_airborne = true

	# 被击飞后落地：先倒地，再爬起。
	if can_recover and _was_airborne and player.is_on_floor() and player.velocity.y >= 0.0:
		state_machine.change_state(&"KnockedDown")
		return

	timer -= delta
	player.apply_gravity(delta)
	player.velocity.x = move_toward(player.velocity.x, 0.0, 900.0 * delta)

	if timer <= 0.0:
		if player.is_on_floor():
			state_machine.change_state(&"Idle")
		else:
			state_machine.change_state(&"JumpFall")
