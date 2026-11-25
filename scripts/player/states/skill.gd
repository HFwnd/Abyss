# 技能状态：普通施放与蓄力施放共用。
extends State

var data: SkillData
var active_data: SkillData
var frame_accum := 0.0
var hitbox_on := false
var charging := false
var charge_time := 0.0
var _charge_ready := false


func enter(msg := {}) -> void:
	var id: StringName = msg.get("id", &"skill_1")
	if player.skill_set == null:
		state_machine.change_state(&"Idle")
		return
	data = player.skill_set.get_skill(id)
	if data == null:
		state_machine.change_state(&"Idle")
		return
	if not player.try_spend_mp(data.mp_cost):
		# MP 不足：不进施法，直接回到待机。
		state_machine.change_state(&"Idle")
		return

	active_data = data
	charging = data.charge_max_time > 0.0
	charge_time = 0.0
	_charge_ready = false
	frame_accum = 0.0
	hitbox_on = false
	player.current_attack = data
	player.hitbox.deactivate()
	player.velocity.x = 0.0

	if charging:
		player.play_anim(data.charge_animation, true)
	else:
		player.play_anim(data.animation, true)
		player.sprite.frame = 0


func exit() -> void:
	player.hitbox.deactivate()
	player.current_attack = null
	player.sprite.modulate = Color.WHITE


func physics_update(delta: float) -> void:
	player.apply_gravity(delta)
	player.velocity.x = move_toward(player.velocity.x, 0.0, player.movement.deceleration * delta)

	if charging:
		_update_charge(delta)
		return

	_update_cast(delta)


func _update_charge(delta: float) -> void:
	charge_time = minf(charge_time + delta, data.charge_max_time)
	player.play_anim(data.charge_animation)

	var ratio := charge_time / maxf(data.charge_max_time, 0.001)
	player.sprite.modulate = Color(1.0, 1.0 - 0.2 * ratio, 1.0 - 0.45 * ratio)
	if ratio >= 1.0 and not _charge_ready:
		_charge_ready = true
		CombatFeedback.charge_ready(
			player.get_parent(),
			player.global_position + Vector2(0, -44)
		)

	if not Input.is_action_pressed(&"special"):
		_start_cast()


func _start_cast() -> void:
	charging = false
	player.sprite.modulate = Color.WHITE
	active_data = data

	if data.charged_damage_multiplier > 0.0 \
			and charge_time >= data.charge_max_time - 0.001:
		var charged: SkillData = data.duplicate() as SkillData
		charged.damage_multiplier = data.charged_damage_multiplier
		charged.toughness_damage = data.charged_toughness_damage
		charged.hitstop = data.hitstop + 0.03
		charged.shake_strength = data.shake_strength + 1.0
		active_data = charged

	frame_accum = 0.0
	hitbox_on = false
	player.current_attack = active_data
	player.play_anim(data.animation, true)
	player.sprite.frame = 0


func _update_cast(delta: float) -> void:
	frame_accum += delta * 60.0
	var frame := int(frame_accum)
	var startup := active_data.startup_frames
	var active_end := startup + active_data.active_frames
	var total := active_data.total_frames()

	if frame >= startup and frame < active_end:
		if not hitbox_on:
			player.hitbox.activate(active_data, player.facing, player.attack_power)
			_spawn_vfx()
			hitbox_on = true
	elif hitbox_on:
		player.hitbox.deactivate()
		hitbox_on = false

	# 裂地斩可被冲刺取消（数据里按技能配置）。
	if active_data.dash_cancel and frame >= startup and player.wants_dash():
		state_machine.change_state(&"Dash")
		return

	if frame >= total:
		player.hitbox.deactivate()
		if player.is_on_floor():
			state_machine.change_state(&"Idle")
		else:
			state_machine.change_state(&"JumpFall")


func _spawn_vfx() -> void:
	var world: Node = player.get_parent()
	var at: Vector2 = player.global_position \
		+ Vector2(player.facing * active_data.hitbox_offset.x, active_data.hitbox_offset.y)
	CombatFeedback.attack_arc(world, at, player.facing, active_data.attack_kind)

	if data.id == &"skill_1":
		CombatFeedback.shockwave(
			world,
			player.global_position + Vector2(player.facing * 56.0, -8.0),
			player.facing
		)
