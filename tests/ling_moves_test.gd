# M1.5 泠招式测试：七招帧数据与「攻击帧表 · 双短剑」一致、影袭参数与运行时行为、
# 闪避回能 / SP、连段不重置、完美闪避子弹时间。
# 运行：godot --headless --path . res://tests/ling_moves_test.tscn
extends Node

var passed := 0
var failed := 0

var _slowmo_duration := 0.0
var _slowmo_scale := 1.0
var _slowmo_bullet := false


func _ready() -> void:
	await run()
	print("Results: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func run() -> void:
	await get_tree().process_frame
	_test_attack_frames()
	_test_hitbox_scale()
	_test_skill_data()
	await _test_ling_runtime()
	GameState.current_character = &"ch01_fu"


# --- 帧数据（《攻击帧表 · 双短剑》行） ---------------------------------------

func _test_attack_frames() -> void:
	var set_res: AttackSet = load("res://data/ling_attacks.tres")
	assert_true(set_res != null and set_res.attacks.size() == 7, "ling_seven_attacks")
	var expected := {
		&"light_1": [4, 2, 6, 8, 0.35, 3],
		&"light_2": [3, 2, 7, 8, 0.40, 3],
		&"light_3": [5, 3, 10, 13, 0.65, 7],
		&"heavy": [9, 4, 14, 0, 1.10, 14],
		&"air_attack": [4, 3, 8, 0, 0.45, 5],
		&"down_slam": [6, 5, 10, 0, 0.60, 9],
		&"dash_attack": [5, 3, 10, 0, 0.70, 5],
	}
	for id: StringName in expected.keys():
		var data := set_res.get_attack(id)
		assert_true(data != null, "%s_exists" % id)
		if data == null:
			continue
		var e: Array = expected[id]
		assert_true(data.startup_frames == int(e[0]) and data.active_frames == int(e[1]) \
				and data.recovery_frames == int(e[2]), "%s_frames" % id)
		if int(e[3]) > 0:
			assert_true(data.cancel_frame == int(e[3]), "%s_cancel_frame" % id)
		assert_true(is_equal_approx(data.damage_multiplier, float(e[4])), "%s_multiplier" % id)
		assert_true(data.toughness_damage == int(e[5]), "%s_toughness" % id)
	# 泠的攻击一律不可打飞行单位（与绋一致）。
	for data in set_res.attacks:
		assert_true(not data.hits_air, "%s_no_hits_air" % data.id)
	# 重击 / 下劈为 Heavy。
	assert_true(set_res.get_attack(&"heavy").attack_kind == CombatTypes.AttackKind.HEAVY,
			"heavy_attack_kind")
	assert_true(set_res.get_attack(&"down_slam").attack_kind == CombatTypes.AttackKind.HEAVY,
			"down_slam_attack_kind")
	# 普攻每段 SP（《能量与SP》表；解锁「攻击回能」后随能量一起回复）。
	var sp_expected := {
		&"light_1": 1.0, &"light_2": 1.0, &"light_3": 2.0, &"heavy": 3.0,
		&"air_attack": 1.0, &"down_slam": 2.0, &"dash_attack": 1.0,
	}
	for id: StringName in sp_expected.keys():
		assert_true(is_equal_approx(set_res.get_attack(id).sp_gain, float(sp_expected[id])),
				"%s_sp_gain" % id)


func _test_hitbox_scale() -> void:
	# hitbox 按 WP02 hitbox_scale 0.75 对绋同类判定盒等比缩放，偏移同比。
	var set_res: AttackSet = load("res://data/ling_attacks.tres")
	var light_1 := set_res.get_attack(&"light_1")
	assert_true(light_1.hitbox_size == Vector2(104, 72) * 0.75, "light_1_hitbox_scaled")
	assert_true(light_1.hitbox_offset == Vector2(64, 0) * 0.75, "light_1_offset_scaled")
	var heavy := set_res.get_attack(&"heavy")
	assert_true(heavy.hitbox_size == Vector2(152, 104) * 0.75, "heavy_hitbox_scaled")
	var down_slam := set_res.get_attack(&"down_slam")
	assert_true(down_slam.hitbox_offset == Vector2(0, 72) * 0.75, "down_slam_offset_scaled")


func _test_skill_data() -> void:
	var skills: SkillSet = load("res://data/ling_skills.tres")
	assert_true(skills != null and skills.skills.size() == 2, "ling_two_skills")
	var shadow := skills.get_skill(&"skill_1")
	assert_true(shadow != null, "shadow_strike_exists")
	if shadow != null:
		assert_true(shadow.display_name == "影袭", "shadow_strike_name")
		assert_true(shadow.startup_frames == 6 and shadow.active_frames == 3 \
				and shadow.recovery_frames == 10, "shadow_frames")
		assert_true(shadow.mp_cost == 15, "shadow_mp_cost_15")
		assert_true(is_equal_approx(shadow.damage_multiplier, 1.5), "shadow_multiplier")
		assert_true(shadow.toughness_damage == 15, "shadow_toughness_15")
		assert_true(shadow.lunge_distance == 200.0, "shadow_lunge_200")
		assert_true(shadow.dash_cancel, "shadow_dash_cancel")
		assert_true(shadow.light_followup, "shadow_light_followup")
		assert_true(shadow.energy_gain == 10.0, "shadow_energy_gain_10")
	# 蓄力横斩条目保留（物理路线共用），数值同 fu。
	var charge := skills.get_skill(&"charge_slash")
	assert_true(charge != null and charge.charge_max_time == 0.5, "charge_slash_kept")
	assert_true(is_equal_approx(charge.charged_damage_multiplier, 4.0), "charge_slash_charged")

	# 路线技能表（route_skills.tres）：投剑突刺两段（《招式》SK32 +《攻击帧表》《判定盒》）。
	var route_set: SkillSet = load("res://data/route_skills.tres")
	assert_true(route_set != null and route_set.skills.size() == 2, "route_two_skills")
	var throwing := route_set.get_skill(&"throwing_sword")
	assert_true(throwing != null, "throwing_sword_exists")
	if throwing != null:
		assert_true(throwing.display_name == "投剑突刺", "throwing_name")
		assert_true(throwing.energy_cost == 30, "throwing_energy_cost_30")
		assert_true(is_equal_approx(throwing.energy_refund_on_miss, 15.0), "throwing_refund_15")
		assert_true(throwing.followup_id == &"sword_thrust", "throwing_followup_thrust")
		assert_true(throwing.startup_frames == 8 and throwing.active_frames == 3 \
				and throwing.recovery_frames == 10, "throwing_frames_8_3_10")
		assert_true(is_equal_approx(throwing.damage_multiplier, 1.0), "throwing_mult_1_0")
		assert_true(throwing.toughness_damage == 10, "throwing_toughness_10")
		assert_true(throwing.hitbox_size == Vector2(80, 64), "throwing_hitbox_80x64")
	var thrust := route_set.get_skill(&"sword_thrust")
	assert_true(thrust != null, "sword_thrust_exists")
	if thrust != null:
		assert_true(thrust.mp_cost == 0 and thrust.energy_cost == 0, "thrust_free_cast")
		assert_true(thrust.followup_id == &"", "thrust_no_followup")
		assert_true(thrust.startup_frames == 6 and thrust.active_frames == 3 \
				and thrust.recovery_frames == 12, "thrust_frames_6_3_12")
		assert_true(is_equal_approx(thrust.damage_multiplier, 2.0), "thrust_mult_2_0")
		assert_true(thrust.toughness_damage == 30, "thrust_toughness_30")
		assert_true(thrust.hitbox_size == Vector2(112, 80), "thrust_hitbox_112x80")
		assert_true(is_equal_approx(thrust.lunge_distance, 40.0), "thrust_lunge_40")


# --- 运行时（泠可玩性） -------------------------------------------------------

func _test_ling_runtime() -> void:
	GameState.current_character = &"ch02_ling"
	var packed: PackedScene = load("res://scenes/rooms/m0_room.tscn")
	var room := packed.instantiate()
	add_child(room)
	await get_tree().physics_frame
	var player: Player = room.get_node("Player")

	# 影袭：施放扣 15 MP，突进全程匀速 200 / ((6+3-1)/60) = 1500 px/s（总位移恰 200）。
	var mp_before := player.mp
	var x0 := player.global_position.x
	player.state_machine.change_state(&"Skill", {"id": &"skill_1"})
	assert_true(player.state_machine.current_name == &"Skill", "skill_state_entered")
	assert_true(is_equal_approx(player.mp, mp_before - 15.0), "skill_mp_spent_15")
	await get_tree().physics_frame
	assert_true(is_equal_approx(player.velocity.x, 1500.0), "skill_lunge_velocity")
	# 突进与判定同步：启动帧内判定盒已激活（攻击盒随角色位移，覆盖全程）。
	assert_true(player.hitbox.active, "skill_hitbox_active_during_lunge")

	# 命中后可接普攻：模拟 hit_confirmed + 普攻缓存 → 直接进连段。
	player.hitbox.hit_confirmed.emit(player, {})
	player.attack_buffer = player.input_buffer
	for i in 30:
		await get_tree().physics_frame
		if player.state_machine.current_name == &"Attack":
			break
	assert_true(player.state_machine.current_name == &"Attack", "skill_hit_chains_light")
	assert_true(player.current_attack != null and player.current_attack.id == &"light_1",
			"skill_chains_light_1")

	# 影袭位移实测 200：等连段与技能走完回 Idle 后完整施放一次（无命中干扰）。
	for i in 90:
		await get_tree().physics_frame
		if player.state_machine.current_name == &"Idle":
			break
	assert_true(player.state_machine.current_name == &"Idle", "back_to_idle_after_chain")
	player.state_machine.change_state(&"Skill", {"id": &"skill_1"})
	x0 = player.global_position.x
	for i in 40:
		await get_tree().physics_frame
		if player.state_machine.current_name != &"Skill":
			break
	var moved := player.global_position.x - x0
	print("DISP skill_1 moved=%.1f" % moved)
	assert_true(absf(moved - 200.0) <= 16.0, "skill_lunge_displacement_200")
	for i in 60:
		await get_tree().physics_frame
		if player.state_machine.current_name == &"Idle":
			break

	# 路线技能（特殊键 / 技能 2）：默认 physical = 蓄力横斩（沿用角色技能表）。
	for route: StringName in [&"physical", &"element", &"summon", &"shield",
			&"combo", &"block_counter"]:
		assert_true(Player.ROUTE_SKILLS.has(route), "route_table_has_%s" % route)
	assert_true(player.route_skill != null and player.route_skill.id == &"charge_slash",
			"route_physical_charge_slash")
	assert_true(player.route_skill_available, "route_physical_available")

	# combo 路线 → 投剑突刺（v0.64 实装）：数据进表、槽位可用；
	# 但未解锁「能量条」时能量恒 0 < 30，按特殊键不可释放（SK32：能量条解锁后）。
	GameState.current_route = &"combo"
	player._setup_route_skill()
	assert_true(player.route_skill != null and player.route_skill.id == &"throwing_sword",
			"route_combo_throwing_sword")
	assert_true(player.route_skill_available, "route_combo_available")
	player.state_machine.change_state(&"Idle")
	player.special_buffer = player.input_buffer
	await get_tree().physics_frame
	assert_true(player.state_machine.current_name != &"Skill", "route_combo_locked_no_cast")

	# 解锁「能量条」+ 能量 30：可释放，施放扣 30 能量；投剑命中 → 接突刺二段（免消耗）。
	player.unlock_ability(&"energy_bar")
	player.energy = 30.0
	player.special_buffer = player.input_buffer
	await get_tree().physics_frame
	assert_true(player.state_machine.current_name == &"Skill", "route_combo_cast")
	assert_true(player.current_attack != null and player.current_attack.id == &"throwing_sword",
			"throwing_state_data")
	assert_true(is_equal_approx(player.energy, 0.0), "throwing_energy_spent_30")
	player.hitbox.hit_confirmed.emit(player, {})
	for i in 40:
		await get_tree().physics_frame
		if player.current_attack != null and player.current_attack.id == &"sword_thrust":
			break
	assert_true(player.current_attack != null and player.current_attack.id == &"sword_thrust",
			"thrust_followup_entered")
	assert_true(is_equal_approx(player.energy, 0.0), "thrust_free_cast_no_cost")
	# 突刺段走完（无返还字段）：能量仍 0。
	for i in 60:
		await get_tree().physics_frame
		if player.state_machine.current_name != &"Skill":
			break
	assert_true(player.state_machine.current_name != &"Skill", "thrust_finished")
	assert_true(is_equal_approx(player.energy, 0.0), "hit_no_refund")

	# 未命中：足额施放（扣 30）→ 走完投剑段 → 返还 15 能量。
	player.energy = 30.0
	player.special_buffer = player.input_buffer
	await get_tree().physics_frame
	assert_true(player.state_machine.current_name == &"Skill", "throwing_cast_again")
	for i in 60:
		await get_tree().physics_frame
		if player.state_machine.current_name != &"Skill":
			break
	assert_true(player.state_machine.current_name != &"Skill", "throwing_finished")
	assert_true(is_equal_approx(player.energy, 15.0), "throwing_miss_refund_15")

	# 恢复默认全关（解锁状态不留给后续默认行为测试）。
	player.unlocked_abilities.clear()
	player.energy = 0.0

	# block_counter 路线 → 无技能：槽位灰显。
	GameState.current_route = &"block_counter"
	player._setup_route_skill()
	assert_true(player.route_skill == null and not player.route_skill_available,
			"route_block_counter_none")

	# 还原默认路线（路线只在开局切换；测试不留全局副作用）。
	GameState.current_route = &"physical"
	player._setup_route_skill()
	assert_true(player.route_skill != null and player.route_skill_available,
			"route_restore_physical")
	player.special_buffer = 0.0

	# 泠手感配置：土狼 0.12 / 输入缓冲 0.10。
	assert_true(is_equal_approx(player.coyote_time, 0.12), "ling_coyote_0_12")
	assert_true(is_equal_approx(player.input_buffer, 0.10), "ling_input_buffer_0_10")

	# 攻击回能（v0.64 解锁制）：默认关——普攻命中不回能量也不回 SP。
	player.energy = 0.0
	player.sp = 0.0
	player.state_machine.change_state(&"Attack", {"id": &"light_1"})
	player.hitbox.hit_confirmed.emit(player, {})
	await get_tree().process_frame
	assert_true(is_equal_approx(player.energy, 0.0), "attack_regen_locked_no_energy")
	assert_true(is_equal_approx(player.sp, 0.0), "attack_regen_locked_no_sp")

	# 解锁「攻击回能」：普攻命中同时回能量 +4 与 SP +1（《能量与SP》表，不吃格挡系 CD）。
	player.unlock_ability(&"attack_regen")
	player.hitbox.hit_confirmed.emit(player, {})
	await get_tree().process_frame
	assert_true(is_equal_approx(player.energy, 4.0), "light_1_energy_gain_4")
	assert_true(is_equal_approx(player.sp, 1.0), "light_1_sp_gain_1")
	# 还原默认（攻击回能不留给后续闪避测试）。
	player.unlocked_abilities.erase(&"attack_regen")
	player.sp = 0.0

	# 连段记忆：进 Dash 不重置。
	player.combo_next = &"light_2"
	player.state_machine.change_state(&"Dash")
	await get_tree().physics_frame
	assert_true(player.combo_next == &"light_2", "dash_keeps_combo_index")
	assert_true(player.next_light_id() == &"light_2", "next_light_keeps_combo")

	# 泠格挡禁止：按住格挡键走 Idle 分流，也不得进入 Block（门槛在 can_block）。
	player.state_machine.change_state(&"Idle")
	await get_tree().physics_frame
	Input.action_press(&"block")
	for i in 3:
		await get_tree().physics_frame
	assert_true(player.state_machine.current_name != &"Block", "ling_block_blocked")
	Input.action_release(&"block")

	# 完美闪避 → 子弹时间 2.0s × 0.15 冷色；SP +10 常驻保留；能量条未解锁 → 不加能量。
	player.energy = 0.0
	player.sp = 0.0
	player.state_machine.change_state(&"Dash")
	assert_true(player.state_machine.current_name == &"Dash", "dash_state_entered")
	EventBus.time_slow_started.connect(_capture_slowmo)
	player._on_dodged({})
	await get_tree().process_frame
	EventBus.time_slow_started.disconnect(_capture_slowmo)
	assert_true(is_equal_approx(player.energy, 0.0), "dodge_energy_locked_no_gain")
	assert_true(is_equal_approx(player.sp, 10.0), "dodge_sp_10")
	assert_true(is_equal_approx(_slowmo_duration, 2.0), "ling_bullet_time_2_0s")
	assert_true(is_equal_approx(_slowmo_scale, 0.15), "ling_bullet_time_scale_0_15")
	assert_true(_slowmo_bullet, "ling_bullet_time_cold_tint")
	# 主角豁免：世界慢 0.15，泠反向补偿回真实时间（物理频率拉高防高速隧穿）。
	assert_true(HitFeedback.bullet_time_active, "bullet_time_state_active")
	assert_true(is_equal_approx(player.time_comp, 1.0 / 0.15), "ling_time_comp")
	assert_true(Engine.physics_ticks_per_second == 400, "bullet_time_physics_ticks_400")

	# 子弹时间期间：泠保持原本移速——跑步 420、冲刺 1050（不额外加速）。
	# 方案 B：velocity 存真实单位（积分边界统一缩放），断言直读真实值。
	player.set_physics_process(false)
	player.velocity.x = 0.0
	Input.action_press(&"move_right")
	for i in 8:
		player.handle_horizontal(1.0 / 60.0 * player.time_comp)
	Input.action_release(&"move_right")
	assert_true(is_equal_approx(player.velocity.x, 420.0),
			"bullet_time_run_speed_420")
	player.set_physics_process(true)
	# 重入 Dash：enter 同步设 velocity（常速 1050），不等物理帧避免衰减偏差。
	player.state_machine.change_state(&"Dash")
	assert_true(is_equal_approx(player.velocity.x, 1050.0),
			"bullet_time_dash_speed_1050")

	# 真实时间 2.0s 结束（HitFeedback 计时 ignore_time_scale）：time_scale 还原 1.0、
	# 物理频率还原 60、补偿系数还原 1.0。
	await get_tree().create_timer(2.3, true, false, true).timeout
	assert_true(is_equal_approx(Engine.time_scale, 1.0), "bullet_time_restores_realtime")
	assert_true(not HitFeedback.bullet_time_active, "bullet_time_state_restored")
	assert_true(Engine.physics_ticks_per_second == 60, "physics_ticks_restored_60")
	assert_true(is_equal_approx(player.time_comp, 1.0), "time_comp_restored")
	player.velocity.x = 0.0
	player.set_physics_process(false)
	Input.action_press(&"move_right")
	for i in 8:
		player.handle_horizontal(1.0 / 60.0)
	Input.action_release(&"move_right")
	assert_true(is_equal_approx(player.velocity.x, 420.0), "run_speed_restored_420")
	player.set_physics_process(true)

	# 解锁「能量条」后：闪避 +20 能量生效（v0.64 解锁制链路验证）。
	player.unlock_ability(&"energy_bar")
	player.energy = 0.0
	player.state_machine.change_state(&"Dash")
	player._on_dodged({})
	assert_true(is_equal_approx(player.energy, 20.0), "dodge_energy_20_unlocked")
	# 立即收尾子弹时间，不拖 2.3 s（后续无时间敏感断言）。
	HitFeedback.reset_time_scale()

	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 对照：绋的子弹时间参数不变。
	GameState.current_character = &"ch01_fu"
	var room2 := (load("res://scenes/rooms/m0_room.tscn") as PackedScene).instantiate()
	add_child(room2)
	await get_tree().physics_frame
	var fu: Player = room2.get_node("Player")
	_slowmo_duration = 0.0
	_slowmo_scale = 1.0
	_slowmo_bullet = false
	fu.state_machine.change_state(&"Dash")
	EventBus.time_slow_started.connect(_capture_slowmo)
	fu._on_dodged({})
	await get_tree().process_frame
	EventBus.time_slow_started.disconnect(_capture_slowmo)
	assert_true(is_equal_approx(_slowmo_duration, 0.35), "fu_dodge_slowmo_0_35")
	assert_true(is_equal_approx(_slowmo_scale, 0.35), "fu_dodge_scale_0_35")
	HitFeedback.reset_time_scale()
	room2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _capture_slowmo(duration: float, scale: float, bullet_time: bool) -> void:
	_slowmo_duration = duration
	_slowmo_scale = scale
	_slowmo_bullet = bullet_time


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s (actual=%s expected=%s)" % [label, str(actual), str(expected)])
