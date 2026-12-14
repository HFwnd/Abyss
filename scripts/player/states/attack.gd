extends State

var data: AttackData
var frame_accum := 0.0
var hitbox_on := false
var buffered: StringName = &""
var slam_landed := false
var slam_timer := 0.0


func enter(msg := {}) -> void:
	var id: StringName = msg.get("id", &"light_1")
	data = player.attack_set.get_attack(id)
	if data == null:
		state_machine.change_state(&"Idle")
		return

	player.current_attack = data
	player.hitbox.deactivate()
	player.velocity.x = 0.0
	# 泠的连段记忆：起手轻击时推进连段序号（light_3 走完归位 light_1）；闪避不重置。
	if data.id.begins_with(&"light"):
		player.combo_next = data.next_attack if data.next_attack != &"" else &"light_1"
	if data.slam_speed > 0.0:
		player.velocity.y = data.slam_speed
	if not player.is_on_floor() and (data.id == &"air_attack" or data.id == &"down_slam"):
		player.air_attack_available = false
	frame_accum = 0.0
	hitbox_on = false
	buffered = &""
	slam_landed = false
	slam_timer = 0.0
	player.play_anim(data.animation, true)
	player.sprite.frame = 0


func exit() -> void:
	player.hitbox.deactivate()
	player.current_attack = null


func physics_update(delta: float) -> void:
	frame_accum += delta * 60.0
	var frame := int(frame_accum)
	var startup := data.startup_frames
	var active_end := startup + data.active_frames
	var total := data.total_frames()

	if data.id == &"down_slam":
		_update_down_slam(delta)
		return

	# 空中攻击 → 下落攻击：攻击启动后按住下 + 按普攻即可派生。
	if not player.is_on_floor() and data.id == &"air_attack" \
			and frame >= startup and player.attack_buffer > 0.0 and player.is_down_held():
		if player.consume_light():
			state_machine.change_state(&"Attack", {"id": &"down_slam"})
			return

	# 横向位移：启动帧内匀速前冲；否则按攻击移速比例跟随输入。
	# velocity 存真实单位（子弹时间由积分边界统一缩放，不再 ×time_comp）。
	if frame < startup and data.lunge_distance > 0.0:
		var lunge_time := maxf(float(startup) / 60.0, 0.001)
		player.velocity.x = player.facing * data.lunge_distance / lunge_time
	elif data.attack_move_ratio > 0.0:
		var axis: float = player.input_axis()
		player.velocity.x = move_toward(
			player.velocity.x,
			axis * player.movement.run_speed * data.attack_move_ratio,
			player.movement.acceleration * delta
		)
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, player.movement.deceleration * delta)

	if player.is_on_floor():
		player.apply_gravity(delta)
	elif data.slam_speed > 0.0:
		player.velocity.y = data.slam_speed
	elif data.hover_in_air:
		player.velocity.y = 0.0
	else:
		player.apply_gravity(delta, data.air_gravity_scale)

	# 判定盒
	if frame >= startup and frame < active_end:
		if not hitbox_on:
			player.hitbox.activate(data, player.facing, player.attack_power)
			var arc_y := -18.0 if data.id == &"crouch_attack" else -52.0
			CombatFeedback.attack_arc(
				player.get_parent(),
				player.global_position + Vector2(player.facing * 70.0, arc_y),
				player.facing,
				data.attack_kind
			)
			hitbox_on = true
	elif hitbox_on:
		player.hitbox.deactivate()
		hitbox_on = false

	# 输入缓存
	if player.attack_buffer > 0.0:
		buffered = &"light"
	elif player.heavy_buffer > 0.0:
		buffered = &"heavy"

	# 冲刺取消
	if frame >= startup and player.wants_dash():
		state_machine.change_state(&"Dash")
		return

	# 连段 / 重击取消
	if data.cancel_frame > 0 and frame >= data.cancel_frame and buffered != &"":
		if buffered == &"light" and data.next_attack != &"":
			if player.consume_light():
				# 连段衔接时允许转向：按住另一方向再按 A，下一段朝新方向出。
				var turn_axis: float = player.input_axis()
				if absf(turn_axis) > 0.01:
					player.facing = 1 if turn_axis > 0.0 else -1
				state_machine.change_state(&"Attack", {"id": data.next_attack})
				return
		elif buffered == &"heavy":
			if player.consume_heavy():
				state_machine.change_state(&"Attack", {"id": &"heavy"})
				return

	# 空中攻击与下劈可被二段跳取消
	if not player.is_on_floor() and player.jump_buffer > 0.0 and player.can_double_jump():
		player.consume_jump_buffer()
		player.do_double_jump()
		state_machine.change_state(&"JumpRise")
		return

	if frame >= total:
		player.hitbox.deactivate()
		if player.is_on_floor():
			state_machine.change_state(&"Idle")
		else:
			state_machine.change_state(&"JumpFall")


# 下落攻击：空中不造成伤害；落地瞬间才开判定，随后快速恢复。
func _update_down_slam(delta: float) -> void:
	player.velocity.x = move_toward(
		player.velocity.x, 0.0, player.movement.deceleration * delta
	)

	if not player.is_on_floor():
		player.velocity.y = data.slam_speed
		player.hitbox.deactivate()
		hitbox_on = false

		# 空中仍可被冲刺或二段跳取消。
		if player.wants_dash():
			state_machine.change_state(&"Dash")
			return
		if player.jump_buffer > 0.0 and player.can_double_jump():
			player.consume_jump_buffer()
			player.do_double_jump()
			state_machine.change_state(&"JumpRise")
			return
		return

	player.velocity.y = 0.0

	if not slam_landed:
		slam_landed = true
		slam_timer = 0.0
		player.play_anim(data.animation, true)
		player.sprite.frame = 0
		player.hitbox.activate(data, player.facing, player.attack_power)
		var at: Vector2 = player.global_position + Vector2(player.facing * 40.0, -8.0)
		CombatFeedback.attack_arc(player.get_parent(), at, player.facing, data.attack_kind)
		CombatFeedback.shockwave(player.get_parent(), at, player.facing)
		hitbox_on = true

	slam_timer += delta * 60.0
	if hitbox_on and slam_timer >= float(data.active_frames):
		player.hitbox.deactivate()
		hitbox_on = false
	if slam_timer >= float(data.active_frames + data.recovery_frames):
		player.hitbox.deactivate()
		state_machine.change_state(&"Idle")
