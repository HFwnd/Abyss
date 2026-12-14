extends State

var timer := 0.0


func enter(_msg := {}) -> void:
	if not player.is_on_floor():
		if player.air_dashes_left <= 0:
			state_machine.change_state(&"JumpFall")
			return
		if not player.consume_dash():
			state_machine.change_state(&"JumpFall")
			return
		player.air_dashes_left -= 1
		# 空中冲刺重置空中平A。
		player.air_attack_available = true
	else:
		if not player.consume_dash():
			state_machine.change_state(&"Idle")
			return
	timer = player.movement.dash_duration
	# 子弹时间期间泠保持原本冲刺速度（不额外加速）；
	# velocity 存真实单位（子弹时间由积分边界统一缩放，不再 ×time_comp）。
	player.velocity = Vector2(player.facing * player.movement.dash_speed, 0.0)
	player.play_anim(&"dash", true)


func physics_update(delta: float) -> void:
	timer -= delta
	var progress := clampf(1.0 - timer / maxf(player.movement.dash_duration, 0.001), 0.0, 1.0)
	var speed: float = player.movement.dash_speed * lerpf(1.0, 0.65, progress)
	player.velocity.x = player.facing * speed
	player.velocity.y = 0.0

	# 空中不能闪避攻击；地面冲刺才接冲刺攻击。
	if player.is_on_floor() and player.attack_buffer > 0.0 and player.consume_light():
		player.velocity = Vector2.ZERO
		state_machine.change_state(&"Attack", {"id": &"dash_attack"})
		return

	if timer <= 0.0:
		if player.is_on_floor():
			state_machine.change_state(&"Idle")
		else:
			state_machine.change_state(&"JumpFall")
