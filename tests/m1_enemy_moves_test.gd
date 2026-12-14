# M1 敌人招式测试：数据层（12 招式 / 4 投射物 / 16 组）、attack_kind 映射、帧→秒、
# 判定盒、冷却 max 规则、逐怪特性（扑击条件 / 三连射 / 飞行免疫 / 盾 / 自爆 / 召唤上限）、
# 波次组结构、权重不重复、前冲位移。
# 运行：godot --headless --path . res://tests/m1_enemy_moves_test.tscn
extends Node

var passed := 0
var failed := 0


func _ready() -> void:
	await run()
	print("Results: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func run() -> void:
	await get_tree().process_frame
	_test_library_loads()
	_test_attack_kind_mapping()
	_test_hitbox_data()
	_test_frames_to_seconds()
	await _test_cooldown_max_rule()
	await _test_hound_pounce_condition()
	await _test_hound_lunge()
	await _test_lunge_displacement()
	await _test_select_move_no_repeat()
	_test_burst_triple_shot()
	await _test_bat_flying_immunity()
	await _test_guard_shield_and_break()
	await _test_bug_self_destruct()
	await _test_priest_summon_limit()
	_test_projectile_table()
	_test_groups_structure()
	_test_roll_group()


# --- 数据层 -----------------------------------------------------------------

func _test_library_loads() -> void:
	var all_moves: Array = EnemyDataLibrary.get_group_ids()
	# 《敌人组表》实有 15 组（Act1/2/3 × S/M/M2/T/L）。
	assert_true(all_moves.size() == 15, "groups_loaded_15")
	var em01 := EnemyDataLibrary.get_moves(&"EM01")
	assert_true(em01.size() == 2, "em01_two_moves")
	for enemy_id: StringName in [&"EM02", &"EM03", &"EM04", &"EM05", &"EM06"]:
		var moves := EnemyDataLibrary.get_moves(enemy_id)
		assert_true(moves.size() == 2, "%s_two_moves" % enemy_id)
	var total := 0
	for enemy_id: StringName in [&"EM01", &"EM02", &"EM03", &"EM04", &"EM05", &"EM06"]:
		total += EnemyDataLibrary.get_moves(enemy_id).size()
	assert_true(total == 12, "twelve_moves_total")
	for proj_id: StringName in [&"P01", &"P02", &"P03", &"P04"]:
		assert_true(not EnemyDataLibrary.get_projectile(proj_id).is_empty(), "%s_exists" % proj_id)


func _test_attack_kind_mapping() -> void:
	# §7：倍率 ≥ 1.4 或 类型 = 爆发 → Heavy，否则 Light。
	assert_true(EnemyDataLibrary.get_move(&"EM01-A1").attack_kind == CombatTypes.AttackKind.LIGHT,
			"em01_a1_light")
	assert_true(EnemyDataLibrary.get_move(&"EM01-A2").attack_kind == CombatTypes.AttackKind.LIGHT,
			"em01_a2_1.3_light")
	assert_true(EnemyDataLibrary.get_move(&"EM04-A2").attack_kind == CombatTypes.AttackKind.HEAVY,
			"em04_a2_1.4_heavy")
	assert_true(EnemyDataLibrary.get_move(&"EM05-A2").attack_kind == CombatTypes.AttackKind.HEAVY,
			"em05_a2_burst_heavy")
	assert_true(EnemyDataLibrary.get_move(&"EM06-A2").attack_kind == CombatTypes.AttackKind.LIGHT,
			"em06_a2_summon_light")


func _test_hitbox_data() -> void:
	var move := EnemyDataLibrary.get_move(&"EM01-A1")
	assert_true(move.hitbox_size == Vector2(120, 80), "em01_a1_hitbox_size")
	assert_true(move.hitbox_offset == Vector2(60, 0), "em01_a1_hitbox_offset")
	assert_true(move.lunge_distance == 120.0, "em01_a1_lunge")
	assert_true(is_equal_approx(move.attack_move_ratio, 0.9), "em01_a1_ratio_percent")
	var self_destruct := EnemyDataLibrary.get_move(&"EM05-A2")
	assert_true(self_destruct.hitbox_size == Vector2(280, 280), "em05_a2_blast_size")
	assert_true(self_destruct.hitbox_offset == Vector2.ZERO, "em05_a2_center_offset")


func _test_frames_to_seconds() -> void:
	# 帧统一 60fps：60 帧 = 1s。EM01-A1（表 v0.59）：21/10/26。
	var move := EnemyDataLibrary.get_move(&"EM01-A1")
	assert_true(move.startup_frames == 21 and move.active_frames == 10 and move.recovery_frames == 26,
			"em01_a1_frames_from_table")
	var hound := _spawn_scene("res://scenes/enemies/hound.tscn") as Hound
	if hound != null:
		assert_true(is_equal_approx(hound._frames_to_sec(60.0), 1.0), "frames_to_sec_60f")
		hound.queue_free()
		await _wait_physics(1)


# --- 冷却 max 规则 -----------------------------------------------------------

func _test_cooldown_max_rule() -> void:
	# 冷却额度在起手确定：max(招式冷却, 怪物攻击冷却)；实际起算在恢复结束。
	var hound := _spawn_scene("res://scenes/enemies/hound.tscn") as Hound
	if hound == null:
		return
	hound.attack_cooldown = 3.0
	hound.force_move_id = "EM01-A1"
	assert_true(hound.try_attack(), "try_attack_forced")
	# A1 招式冷却 2.2 < 怪物 3.0 → 取 3.0；冷却尚未起算（恢复结束才开始）。
	assert_true(is_equal_approx(hound.move_cooldown, 3.0), "cooldown_max_rule")
	assert_true(hound.cooldown_timer == 0.0, "cooldown_not_started_during_move")
	# 冷却期间（仍在 ATTACK）try_attack 拒绝再次出招。
	assert_true(not hound.try_attack(), "try_attack_on_cooldown")
	# 恢复结束（_finish_move）才开始计时。
	hound._finish_move()
	assert_true(is_equal_approx(hound.cooldown_timer, 3.0), "cooldown_starts_at_recovery_end")
	# 冷却期内 try_attack 拒绝。
	assert_true(not hound.try_attack(), "try_attack_blocked_by_cooldown")
	hound.queue_free()
	await _wait_physics(1)


# --- EM01 扑击条件与前冲 -----------------------------------------------------

func _test_hound_pounce_condition() -> void:
	var hound := _spawn_scene("res://scenes/enemies/hound.tscn") as Hound
	if hound == null:
		return
	var target := Node2D.new()
	add_child(target)
	hound.target = target
	var pounce := EnemyDataLibrary.get_move(&"EM01-A2")

	hound.global_position = Vector2.ZERO
	target.global_position = Vector2(250, 0)
	assert_true(not hound._can_start_move(pounce), "pounce_blocked_below_260")
	target.global_position = Vector2(280, 0)
	assert_true(hound._can_start_move(pounce), "pounce_allowed_above_260")
	# 撕咬突进不受距离限制。
	target.global_position = Vector2(100, 0)
	assert_true(hound._can_start_move(EnemyDataLibrary.get_move(&"EM01-A1")), "bite_always_usable")

	target.queue_free()
	hound.queue_free()
	await _wait_physics(1)


func _test_hound_lunge() -> void:
	# 前冲：ACTIVE 进入时 velocity = facing × 前冲距离 / 活跃时长（120 / (10/60) = 720）。
	var hound := _spawn_scene("res://scenes/enemies/hound.tscn") as Hound
	if hound == null:
		return
	# 注意：physics 必须开启，否则招式状态机不推进；ATTACK 期间通用状态机挡住子类位移。
	hound.force_move_id = "EM01-A1"
	assert_true(hound.try_attack(), "lunge_startup")
	for i in 40:
		await get_tree().physics_frame
		if hound.move_phase == EnemyBase.MovePhase.ACTIVE:
			break
	assert_true(hound.move_phase == EnemyBase.MovePhase.ACTIVE, "lunge_reached_active")
	assert_true(is_equal_approx(absf(hound.velocity.x), 720.0), "lunge_velocity_precise")
	assert_true(signf(hound.velocity.x) == float(hound.facing), "lunge_direction_matches_facing")
	hound.queue_free()
	await _wait_physics(1)


## 突进位移回归：起手 → 回到非 ATTACK 状态的总水平位移 ≤ 前冲 + 16px（恢复/切状态不得继承突进速度）。
## A1 恢复期（>0 帧）水平速度必须恒为 0。
func _test_lunge_displacement() -> void:
	# EM01（表 v0.59）：A1 前冲 120（≤136）、A2 前冲 170（≤186，扑击需目标距离 ≥260）。
	await _assert_move_displacement("res://scenes/enemies/hound.tscn",
			"EM01-A1", 136.0, 100.0, "EM01-A2", 186.0, 300.0)
	# EM03：A1 俯冲前冲 260（≤276）、A2 尖啸无前冲（≤16）。
	await _assert_move_displacement("res://scenes/enemies/em03_soul_bat.tscn",
			"EM03-A1", 276.0, 100.0, "EM03-A2", 16.0, 100.0)
	# EM04：A1 盾撞前冲 180（≤196）、A2 重砸前冲 60（≤76）。
	await _assert_move_displacement("res://scenes/enemies/em04_iron_guard.tscn",
			"EM04-A1", 196.0, 100.0, "EM04-A2", 76.0, 100.0)
	# EM05：A1 冲撞前冲 200（≤216）、A2 自爆无前冲且命中即死（≤16）。
	await _assert_move_displacement("res://scenes/enemies/em05_plague_bug.tscn",
			"EM05-A1", 216.0, 100.0, "EM05-A2", 16.0, 100.0)


func _assert_move_displacement(scene_path: String, move_a: String, limit_a: float, dx_a: float,
		move_b: String, limit_b: float, dx_b: float) -> void:
	var enemy := _spawn_scene(scene_path) as EnemyBase
	if enemy == null:
		return
	var target := Node2D.new()
	add_child(target)
	target.global_position = enemy.global_position + Vector2(dx_a, 0.0)
	enemy.target = target
	enemy.facing = 1

	# 第一招：起手（ATTACK）→ 回到非 ATTACK 状态的水平位移；恢复期水平速度恒为 0。
	enemy.force_move_id = move_a
	assert_true(enemy.try_attack(), "%s_start" % move_a)
	var x0 := enemy.global_position.x
	var saw_recovery := false
	for i in 120:
		await get_tree().physics_frame
		if enemy.state != EnemyBase.AIState.ATTACK:
			break
		if enemy.move_phase == EnemyBase.MovePhase.RECOVERY:
			saw_recovery = true
			assert_true(enemy.velocity.x == 0.0, "%s_recovery_zero_x" % move_a)
	assert_true(saw_recovery, "%s_recovery_reached" % move_a)
	var disp_a := absf(enemy.global_position.x - x0)
	print("DISP %s = %.1fpx (limit %.0fpx)" % [move_a, disp_a, limit_a])
	assert_true(disp_a <= limit_a, "%s_displacement_%.0fpx_exceeds_%.0fpx" % [move_a, disp_a, limit_a])

	# 第二招：清冷却后重复量测（EM05-A2 自爆会自毁，state 进 DEAD 后跳出）。
	enemy.cooldown_timer = 0.0
	target.global_position = enemy.global_position + Vector2(dx_b, 0.0)
	enemy.force_move_id = move_b
	var started := enemy.try_attack()
	assert_true(started, "%s_start" % move_b)
	if started:
		var x0b := enemy.global_position.x
		for i in 120:
			await get_tree().physics_frame
			if enemy.state != EnemyBase.AIState.ATTACK:
				break
		var disp_b := absf(enemy.global_position.x - x0b)
		print("DISP %s = %.1fpx (limit %.0fpx)" % [move_b, disp_b, limit_b])
		assert_true(disp_b <= limit_b, "%s_displacement_%.0fpx_exceeds_%.0fpx" % [move_b, disp_b, limit_b])

	target.queue_free()
	enemy.queue_free()
	await _wait_physics(1)


func _test_select_move_no_repeat() -> void:
	# 非唯一可用时不得连续重复：上一招是 A1 → 反复抽取永不返回 A1。
	var hound := _spawn_scene("res://scenes/enemies/hound.tscn") as Hound
	if hound == null:
		return
	hound._last_move_id = "EM01-A1"
	var never_a1 := true
	for i in 20:
		var move := hound._select_move()
		if move != null and move.id == "EM01-A1":
			never_a1 = false
	assert_true(never_a1, "select_move_excludes_last")
	# 唯一候选时仍可返回上一招：招式池只剩 A1。
	var only_bite: Array[EnemyMoveData] = [EnemyDataLibrary.get_move(&"EM01-A1")]
	hound.moves = only_bite
	hound._last_move_id = "EM01-A1"
	assert_true(hound._select_move().id == "EM01-A1", "sole_candidate_may_repeat")
	hound.queue_free()
	await _wait_physics(1)


# --- EM02 三连射 -------------------------------------------------------------

func _test_burst_triple_shot() -> void:
	var volley := EnemyDataLibrary.get_move(&"EM02-A2")
	assert_true(volley.hit_count == 3 and volley.hit_interval_frames == 8,
			"em02_a2_triple_shot_segments")
	assert_true(volley.projectile_id == "P01", "em02_a2_fires_p01")
	# 三连射总时长 = active + (count-1) × interval = 3 + 16 = 19 帧。
	var hound := _spawn_scene("res://scenes/enemies/hound.tscn") as Hound
	if hound != null:
		var total_frames := volley.active_frames \
				+ volley.hit_interval_frames * (volley.hit_count - 1)
		assert_true(total_frames == 19, "multi_segment_active_total")
		hound.queue_free()
		await _wait_physics(1)


# --- EM03 飞行免疫 -------------------------------------------------------------

func _test_bat_flying_immunity() -> void:
	var bat := _spawn_scene("res://scenes/enemies/em03_soul_bat.tscn") as EnemyBase
	if bat == null:
		return
	assert_true(bat.hurtbox.flying, "bat_hurtbox_flying")

	# 地面攻击（hits_air=false）：免疫，不扣血。
	var ground_attack := AttackData.new()
	ground_attack.damage_multiplier = 1.0
	var applied := bat.hurtbox.receive_hit({
		"amount": 10, "crit": false,
		"from_position": bat.global_position + Vector2(30, 0),
		"attack": ground_attack,
	})
	assert_true(not applied, "bat_immune_to_ground_attack")
	assert_true(bat.health.current_health == bat.health.max_health, "bat_no_damage_from_ground")

	# 空中攻击（hits_air=true）：正常命中。
	var air_attack := AttackData.new()
	air_attack.damage_multiplier = 1.0
	air_attack.hits_air = true
	applied = bat.hurtbox.receive_hit({
		"amount": 10, "crit": false,
		"from_position": bat.global_position + Vector2(30, 0),
		"attack": air_attack,
	})
	assert_true(applied, "bat_hittable_by_air_attack")
	assert_true(bat.health.current_health < bat.health.max_health, "bat_damaged_by_air_attack")
	bat.queue_free()
	await _wait_physics(1)


# --- EM04 盾与破韧 -------------------------------------------------------------

func _test_guard_shield_and_break() -> void:
	var guard := _spawn_scene("res://scenes/enemies/em04_iron_guard.tscn") as EnemyBase
	if guard == null:
		return
	assert_true(guard.shield_up, "guard_shield_up_initially")

	# 正面攻击减伤 50%：20 → 10。
	guard.facing = 1
	var before := guard.health.current_health
	guard.hurtbox.receive_hit({
		"amount": 20, "crit": false,
		"from_position": guard.global_position + Vector2(50, 0),
		"attack": null,
	})
	assert_true(guard.health.current_health == before - 10, "guard_front_reduction_50")

	# 背面攻击不受减免。
	before = guard.health.current_health
	guard.hurtbox.receive_hit({
		"amount": 20, "crit": false,
		"from_position": guard.global_position - Vector2(50, 0),
		"attack": null,
	})
	assert_true(guard.health.current_health == before - 20, "guard_back_no_reduction")

	# 破韧（韧性 60）：三段 toughness_damage 20 → 盾永久破碎。
	var strike := AttackData.new()
	strike.toughness_damage = 20
	for i in 3:
		guard.hurtbox.receive_hit({
			"amount": 1, "crit": false,
			"from_position": guard.global_position - Vector2(50, 0),
			"attack": strike,
		})
	assert_true(guard.toughness_broken, "guard_toughness_broken")
	assert_true(not guard.shield_up, "guard_shield_broken_permanent")

	# 破韧后正面也不减免。
	before = guard.health.current_health
	guard.hurtbox.receive_hit({
		"amount": 20, "crit": false,
		"from_position": guard.global_position + Vector2(50, 0),
		"attack": null,
	})
	assert_true(guard.health.current_health == before - 20, "guard_no_reduction_after_break")
	guard.queue_free()
	await _wait_physics(1)


# --- EM05 自爆 -----------------------------------------------------------------

func _test_bug_self_destruct() -> void:
	# 自爆命中即自毁：36 帧启动 + 4 帧活跃后 is_dead（不走击飞）。
	var bug := _spawn_scene("res://scenes/enemies/em05_plague_bug.tscn") as EnemyBase
	if bug == null:
		return
	var target := Node2D.new()
	add_child(target)
	target.global_position = bug.global_position + Vector2(100, 0)
	bug.target = target
	bug.force_move_id = "EM05-A2"
	assert_true(bug.try_attack(), "bug_starts_self_destruct")
	var died := false
	for i in 60:
		await get_tree().physics_frame
		if bug.is_dead:
			died = true
			break
	assert_true(died, "bug_self_destruct_kills_bug")
	# 自毁不走击飞：水平速度归零（重力仍会拉 y，属正常尸体行为）。
	assert_true(bug.velocity.x == 0.0, "bug_instant_death_no_launch")
	target.queue_free()
	bug.queue_free()
	await _wait_physics(1)

	# 启动期被击杀 = 打断（自爆启动期硬直不打断，但击杀必然打断）。
	var bug2 := _spawn_scene("res://scenes/enemies/em05_plague_bug.tscn") as EnemyBase
	if bug2 == null:
		return
	var target2 := Node2D.new()
	add_child(target2)
	target2.global_position = bug2.global_position + Vector2(100, 0)
	bug2.target = target2
	bug2.force_move_id = "EM05-A2"
	bug2.health.invulnerable = false
	assert_true(bug2.try_attack(), "bug2_starts_self_destruct")
	assert_true(bug2.move_phase == EnemyBase.MovePhase.STARTUP, "bug2_in_startup")
	bug2.health.take_damage(9999, false, bug2.global_position)
	await _wait_physics(1)
	assert_true(bug2.is_dead, "bug2_killed_interrupts_self_destruct")
	target2.queue_free()
	bug2.queue_free()
	await _wait_physics(1)


# --- EM06 召唤上限 -------------------------------------------------------------

func _test_priest_summon_limit() -> void:
	var priest := _spawn_scene("res://scenes/enemies/em06_soul_priest.tscn") as EnemyBase
	if priest == null:
		return
	var summon := EnemyDataLibrary.get_move(&"EM06-A2")
	assert_true(priest._can_start_move(summon), "priest_can_summon_below_limit")

	priest._do_summon(summon)
	await _wait_physics(2)
	assert_true(priest._alive_summons() == 2, "priest_summons_two_bats")
	assert_true(not priest._can_start_move(summon), "priest_summon_blocked_at_limit")
	# 满上限时只剩灵魂弹可用。
	assert_true(priest._can_start_move(EnemyDataLibrary.get_move(&"EM06-A1")), "priest_falls_back_to_bolt")

	for summon_bat in priest._summons.duplicate():
		if is_instance_valid(summon_bat):
			summon_bat.queue_free()
	priest._summons.clear()
	await _wait_physics(1)
	assert_true(priest._alive_summons() == 0, "priest_summons_gone")
	assert_true(priest._can_start_move(summon), "priest_can_summon_again")
	priest.queue_free()
	await _wait_physics(1)


# --- 投射物表 -----------------------------------------------------------------

func _test_projectile_table() -> void:
	var p01 := EnemyDataLibrary.get_projectile(&"P01")
	assert_true(float(p01.get("speed", 0)) == 720.0 and bool(p01.get("despawn_on_hit", false)),
			"p01_arrow_config")
	var p03 := EnemyDataLibrary.get_projectile(&"P03")
	assert_true(float(p03.get("speed", 0)) == 480.0, "p03_seismic_config")
	var p04 := EnemyDataLibrary.get_projectile(&"P04")
	assert_true(bool(p04.get("homing", false)) and float(p04.get("homing_deg_per_sec", 0)) == 90.0,
			"p04_homing_90_deg")
	# P03 贴地：场景投手负责 y = 地面 - 16，此处校验投射物尺寸 96×32。
	assert_true(Vector2(float(p03.get("width", 0)), float(p03.get("height", 0))) == Vector2(96, 32),
			"p03_size")


# --- 敌人组 -----------------------------------------------------------------

func _test_groups_structure() -> void:
	var group := EnemyDataLibrary.get_group(&"A1-M1")
	assert_true(not group.is_empty(), "a1_m1_loaded")
	var waves := group.get("waves", []) as Array
	assert_true(waves.size() == 2, "a1_m1_two_waves")
	var wave1 := waves[0] as Array
	assert_true((wave1[0] as Dictionary).get("enemy_id", "") == "EM01"
			and int((wave1[0] as Dictionary).get("count", 0)) == 3, "a1_m1_wave1_3_hounds")
	var wave2 := waves[1] as Array
	assert_true((wave2[0] as Dictionary).get("enemy_id", "") == "EM02"
			and int((wave2[0] as Dictionary).get("count", 0)) == 2, "a1_m1_wave2_2_archers")

	# L 组第 1 波固定精英。
	var elite_group := EnemyDataLibrary.get_group(&"A1-L1")
	var elite_waves := elite_group.get("waves", []) as Array
	var elite_wave := elite_waves[0] as Array
	assert_true(bool((elite_wave[0] as Dictionary).get("elite", false)), "a1_l1_first_wave_elite")

	# 组数（表实有 15 组）。
	var ids := EnemyDataLibrary.get_group_ids()
	assert_true(ids.size() == 15, "fifteen_groups")
	assert_true(ids.has(&"A3-L1"), "act3_groups_present")


func _test_roll_group() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 30:
		var group := EnemyDataLibrary.roll_group(0, "M", rng)
		if group.is_empty():
			assert_true(false, "roll_group_returns_group")
			return
		assert_true(String(group.get("act", "")) == "Act1" and String(group.get("tier", "")) == "M",
				"roll_group_matches_act_tier")


# --- 助手 -----------------------------------------------------------------

func _spawn_scene(path: String) -> Node:
	var packed: PackedScene = load(path)
	if packed == null:
		assert_true(false, "scene_loads_%s" % path)
		return null
	var node := packed.instantiate()
	add_child(node)
	return node


func _wait_physics(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame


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
