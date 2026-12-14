# 技能状态：普通施放与蓄力施放共用。
extends State

var data: SkillData
var active_data: SkillData
var frame_accum := 0.0
var hitbox_on := false
var charging := false
var charge_time := 0.0
var _charge_ready := false
## 本次施放是否已命中（影袭：命中后可接普攻）。
var _skill_hit := false


func enter(msg := {}) -> void:
	var id: StringName = msg.get("id", &"skill_1")
	# 免消耗重入（投剑突刺第二段）：第一段命中后接续，不再扣 MP / 能量。
	var free_cast: bool = msg.get("free_cast", false)
	# 先清残留：enter 失败路径提前回 Idle 时，exit 不能拿上一次的技能误算未命中返还。
	data = null
	if player.skill_set == null:
		state_machine.change_state(&"Idle")
		return
	if player.skill_set.has_skill(id):
		data = player.skill_set.get_skill(id)
	elif player.route_skill != null and player.route_skill.id == id:
		# 路线技能兜底第一级（route_skills.tres 槽位）。
		data = player.route_skill
	elif player.route_skill_set != null:
		# 路线技能兜底第二级（二段突刺等配套技能不在槽位，从路线表整表查）。
		data = player.route_skill_set.get_skill_silent(id)
	if data == null:
		state_machine.change_state(&"Idle")
		return
	if not free_cast:
		if not player.try_spend_mp(data.mp_cost):
			# MP 不足：不进施法，直接回到待机。
			state_machine.change_state(&"Idle")
			return
		if data.energy_cost > 0 and not player.try_spend_energy(data.energy_cost):
			# 能量不足（投剑突刺需解锁能量条且能量 ≥ 30）：同样不放。
			state_machine.change_state(&"Idle")
			return

	active_data = data
	charging = data.charge_max_time > 0.0
	charge_time = 0.0
	_charge_ready = false
	_skill_hit = false
	frame_accum = 0.0
	hitbox_on = false
	player.current_attack = data
	player.hitbox.deactivate()
	player.velocity.x = 0.0
	player.hitbox.hit_confirmed.connect(_on_skill_hit)

	if charging:
		player.play_anim(data.charge_animation, true)
	else:
		player.play_anim(data.animation, true)
		player.sprite.frame = 0


func exit() -> void:
	# 投剑突刺：施放全程未命中 → 返还部分能量（含冲刺取消中断；二段突刺无返还字段）。
	if data != null and data.energy_refund_on_miss > 0.0 and not _skill_hit:
		player.gain_energy(data.energy_refund_on_miss)
	# 守卫断连：enter 可能在 connect 之前因消耗不足提前回 Idle，此时不能报错。
	if player.hitbox.hit_confirmed.is_connected(_on_skill_hit):
		player.hitbox.hit_confirmed.disconnect(_on_skill_hit)
	player.hitbox.deactivate()
	player.current_attack = null
	# 恢复角色占位染色（泠冷色），不能写死 WHITE。
	player.sprite.modulate = player.base_tint


func _on_skill_hit(_target: Node, _info: Dictionary) -> void:
	_skill_hit = true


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

	# 横向位移：突进技能在 startup+active 全程匀速位移，结束帧立即停住；
	# 非突进技能照旧减速站定。
	# enter 后首个物理帧从 frame=1 起算，实际可移动 tick 共 lunge_frames-1 个，
	# 速度按此折算，保证总位移恰为 lunge_distance（影袭 200px）。
	var lunge_frames := startup + active_data.active_frames
	if active_data.lunge_distance > 0.0:
		if frame < lunge_frames:
			var lunge_time := maxf(float(lunge_frames - 1) / 60.0, 0.001)
			player.velocity.x = player.facing * active_data.lunge_distance / lunge_time
		else:
			player.velocity.x = 0.0
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, player.movement.deceleration * delta)

	# 判定盒：突进技能从第 0 帧激活，攻击盒随角色位移、判定窗口覆盖突进全程；
	# 其余技能照旧在启动帧结束后激活。
	var judge_start := 0 if active_data.lunge_distance > 0.0 else startup
	if frame >= judge_start and frame < active_end:
		if not hitbox_on:
			player.hitbox.activate(active_data, player.facing, player.attack_power)
			_spawn_vfx()
			hitbox_on = true
	elif hitbox_on:
		player.hitbox.deactivate()
		hitbox_on = false

	# 裂地斩 / 影袭可被冲刺取消（数据里按技能配置）。
	if active_data.dash_cancel and frame >= startup and player.wants_dash():
		state_machine.change_state(&"Dash")
		return

	# 影袭：命中后可接普攻（消耗普攻缓存直接进连段）。
	if active_data.light_followup and _skill_hit \
			and player.attack_buffer > 0.0 and player.consume_light():
		state_machine.change_state(&"Attack", {"id": player.next_light_id()})
		return

	# 命中后接续二段（投剑突刺：投剑命中 → 突刺，免消耗重入）；
	# 接续优先于本段收尾，未命中则照常收尾（exit 返还能量）。
	if active_data.followup_id != &"" and _skill_hit:
		state_machine.change_state(&"Skill", {
			"id": active_data.followup_id,
			"free_cast": true,
		})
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
