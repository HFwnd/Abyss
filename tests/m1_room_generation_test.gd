# M1 房间生成验收测试（《房间模板玩法层定义 v1》§10）：
#   1) 1000 seed 抽取分布：Act1 战斗房 S:M ≈ 6:4（±5%）；
#   2) 全幕路径模拟：反重复约束（同模板 ≤2 硬；同敌人组 ≤3 除放宽；固定房不进随机池）；
#   3) 幕系数取整且每波总数 ≤ 刷新点数（expand_group 封顶）；
#   4) A* 连通性：12 模板穷举 + 1000 seed 随机抽取全通过；
#   5) 布局刷新点数 = 模板表 spawn_points；
#   6) 房间实例化冒烟：待机布阵 → 踩战斗踏板激活 → 清房 → 门开 + 金币结算；
#   7) v0.66：近战刷怪点可达性（verify_spawns 穷举）、墙体碰撞探针、
#      平台单向碰撞、踏板落锁（Boss 闸门）、出口触发恰好一次。
# 运行：
#   godot --headless --path . res://tests/m1_room_generation_test.tscn
extends Node

const SEEDS := 1000

var passed := 0
var failed := 0


func _ready() -> void:
	# 看门狗：90s 未结束强制退出（防脚本错误中止 _ready 后引擎空转挂死）。
	get_tree().create_timer(90.0).timeout.connect(func() -> void:
		push_error("TEST TIMEOUT: 强制退出（存在未捕获的运行时错误）")
		get_tree().quit(2))
	_test_act1_distribution()
	print("TEST: act1_distribution done (p=%d f=%d)" % [passed, failed])
	_test_full_act_constraints()
	print("TEST: full_act_constraints done (p=%d f=%d)" % [passed, failed])
	_test_fixed_ids_not_in_random_pool()
	print("TEST: fixed_ids done (p=%d f=%d)" % [passed, failed])
	_test_expansion_cap()
	print("TEST: expansion_cap done (p=%d f=%d)" % [passed, failed])
	_test_marker_counts()
	print("TEST: marker_counts done (p=%d f=%d)" % [passed, failed])
	_test_connectivity_exhaustive()
	print("TEST: connectivity_exhaustive done (p=%d f=%d)" % [passed, failed])
	_test_connectivity_random()
	print("TEST: connectivity_random done (p=%d f=%d)" % [passed, failed])
	_test_verify_spawns()
	print("TEST: verify_spawns done (p=%d f=%d)" % [passed, failed])
	await _test_room_smoke()
	print("TEST: room_smoke done (p=%d f=%d)" % [passed, failed])
	await _test_pedal_and_gate()
	print("TEST: pedal_and_gate done (p=%d f=%d)" % [passed, failed])
	await _test_platform_one_way()
	print("Results: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


## §10-①：Act1 尺寸概率分布（S 0.6 / M 0.4，±5%）。
func _test_act1_distribution() -> void:
	var s_count := 0
	var total := 0
	for run in SEEDS:
		var pool := RoomTemplatePool.new(0)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["dist", run])
		for _i in 3:
			var pick := pool.pick_combat_with_fallback(rng)
			if pick.id == &"":
				_fail("dist_act1: empty_pick run=%d" % run)
				return
			if int(RoomTemplatePool.TEMPLATES[pick.id].tier) == RoomTemplatePool.Tier.S:
				s_count += 1
			total += 1
	var ratio := float(s_count) / float(total)
	_assert_true(ratio >= 0.55 and ratio <= 0.65,
			"act1_S_ratio: %.3f not in [0.55, 0.65]" % ratio)


## §10-②：模拟 Act1 完整路径（3 战斗 + 1 精英 + 固定房），约束零违反。
func _test_full_act_constraints() -> void:
	for run in SEEDS:
		var pool := RoomTemplatePool.new(0)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["act", run])
		# 3 个战斗房：滚动敌人组并回记（房间侧语义）。
		for _i in 3:
			var pick := pool.pick_combat_with_fallback(rng)
			var id: StringName = pick.id
			if id == &"":
				_fail("act_path: empty_pick run=%d" % run)
				return
			if not bool(pick.relaxed):
				# 未放宽时同模板 ≤2（S-01 保底例外在放宽分支里）。
				_assert_true(pool.template_count(id) <= 2,
						"act_path run=%d: %s count=%d > 2" % [run, id, pool.template_count(id)])
			# 敌人组滚动（简化：取该档第一组）。
			var tier_name: String = ["S", "M", "T", "L"][int(RoomTemplatePool.TEMPLATES[id].tier)]
			var group := EnemyDataLibrary.roll_group(0, tier_name, rng)
			if not group.is_empty():
				var group_id: StringName = group.id
				if pool.can_use_group(group_id):
					pool.record_group(group_id)
		# 1 个精英房。
		pool.pick(RunMapNode.Type.ELITE, rng)
		# 固定房照常走一遍（事件/商店/Boss）。
		pool.pick(RunMapNode.Type.EVENT, rng)
		pool.pick(RunMapNode.Type.SHOP, rng)
		pool.pick(RunMapNode.Type.BOSS, rng)
		# 组上限断言（放宽前 ≤3）。
		if not pool.relaxed_group_limit:
			for group_id: StringName in EnemyDataLibrary.get_group_ids():
				_assert_true(pool.enemy_group_usage(group_id) <= 3,
						"act_path run=%d: group %s usage=%d > 3" % [
							run, group_id, pool.enemy_group_usage(group_id)])


## 固定房 id 不得出现在随机池（S-03/SHOP-01/BOSS-01）。
func _test_fixed_ids_not_in_random_pool() -> void:
	var random_ids: Array[StringName] = []
	random_ids.append_array(RoomTemplatePool.COMBAT_IDS)
	random_ids.append_array(RoomTemplatePool.ELITE_IDS)
	for fixed: StringName in [RoomTemplatePool.FIXED_IDS[RunMapNode.Type.EVENT],
			RoomTemplatePool.FIXED_IDS[RunMapNode.Type.SHOP],
			RoomTemplatePool.FIXED_IDS[RunMapNode.Type.BOSS]]:
		_assert_true(not random_ids.has(fixed), "random_pool contains fixed %s" % fixed)


## §10-④：幕系数取整且每波总数 ≤ 刷新点数（expand_group 封顶）。
func _test_expansion_cap() -> void:
	var caps_by_tier := {
		"S": [3, 4], "M": [6, 7], "T": [4, 5], "L": [10, 12, 1],
	}
	var logs: Array[String] = []
	for act in 3:
		for group_id: StringName in EnemyDataLibrary.get_group_ids():
			var group := EnemyDataLibrary.get_group(group_id)
			if group.is_empty():
				continue
			var tier_name := String(group.get("tier", "S"))
			for cap: int in caps_by_tier.get(tier_name, [4]):
				var members := RoomWavePlanner.expand_group(group, act, cap, logs)
				_assert_true(not members.is_empty(),
						"expand act%d %s cap%d: empty" % [act + 1, group_id, cap])
				for wave: Array in members:
					var total := 0
					for member: Dictionary in wave:
						var count := int(member.count)
						_assert_true(count >= 1,
								"expand act%d %s cap%d: member %s count=%d < 1" % [
									act + 1, group_id, cap, member.enemy_id, count])
						total += count
					# cap ≥ 保底下限（成员数）时必须封顶；cap 更小则保底生效，总数 = 成员数。
					if cap >= wave.size():
						_assert_true(total <= cap,
								"expand act%d %s cap%d: wave total=%d > cap" % [
									act + 1, group_id, cap, total])
					else:
						_assert_true(total == wave.size(),
								"expand act%d %s cap%d: floor total=%d != members=%d" % [
									act + 1, group_id, cap, total, wave.size()])


## 布局刷新点数与模板表一致（战斗/精英模板）。
func _test_marker_counts() -> void:
	for id: StringName in RoomTemplatePool.COMBAT_IDS:
		_assert_eq(RoomLayouts.LAYOUTS[id].markers.size(),
				int(RoomTemplatePool.TEMPLATES[id].spawn_points), "markers:%s" % id)
	for id: StringName in RoomTemplatePool.ELITE_IDS:
		_assert_eq(RoomLayouts.LAYOUTS[id].markers.size(),
				int(RoomTemplatePool.TEMPLATES[id].spawn_points), "markers:%s" % id)
		_assert_true(RoomLayouts.LAYOUTS[id].has("elite_stage"), "elite_stage:%s" % id)


## §10-⑤：A* 连通性穷举 12 模板。
func _test_connectivity_exhaustive() -> void:
	for id: StringName in RoomTemplatePool.TEMPLATES:
		var built: Dictionary = RoomLayouts.build_grid(id)
		var result := RoomConnectivity.verify(built.grid, int(built.cols), int(built.rows),
				RoomLayouts.entry_foot_tile(id), RoomLayouts.exit_foot_tile(id))
		_assert_true(bool(result.ok), "astar:%s -> %s" % [id, result.reason])


## §10-⑤：1000 seed 随机抽取连通性全通过。
func _test_connectivity_random() -> void:
	for run in SEEDS:
		var pool := RoomTemplatePool.new(run % 3)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["conn", run])
		var pick := pool.pick_combat_with_fallback(rng)
		if pick.id == &"":
			_fail("conn: empty_pick run=%d" % run)
			return
		var built: Dictionary = RoomLayouts.build_grid(pick.id)
		var result := RoomConnectivity.verify(built.grid, int(built.cols), int(built.rows),
				RoomLayouts.entry_foot_tile(pick.id), RoomLayouts.exit_foot_tile(pick.id))
		_assert_true(bool(result.ok), "conn run=%d %s -> %s" % [run, pick.id, result.reason])
	_test_fallback_chain()


## 兜底链直接演练：战斗模板总容量 = 7 模板 × ≤2 = 14 抽，连抽 20 次必然耗尽触发放宽/保底。
func _test_fallback_chain() -> void:
	var pool := RoomTemplatePool.new(2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261208
	var saw_relaxed := false
	for i in 20:
		var pick := pool.pick_combat_with_fallback(rng)
		if pick.id == &"":
			_fail("fallback: empty id at i=%d" % i)
			return
		if bool(pick.relaxed):
			saw_relaxed = true
		var built: Dictionary = RoomLayouts.build_grid(pick.id)
		var result := RoomConnectivity.verify(built.grid, int(built.cols), int(built.rows),
				RoomLayouts.entry_foot_tile(pick.id), RoomLayouts.exit_foot_tile(pick.id))
		_assert_true(bool(result.ok), "fallback i=%d %s -> %s" % [i, pick.id, result.reason])
	_assert_true(saw_relaxed, "fallback: chain never relaxed after 20 draws")


## §10-⑦（v0.66）：近战刷怪点可达性穷举——每个 melee_ok 点须能步行/走落抵达
## 任一 ground 打点或入口/出口踏脚 tile（不含跳跃）。
func _test_verify_spawns() -> void:
	for id: StringName in RoomTemplatePool.TEMPLATES.keys():
		var built: Dictionary = RoomLayouts.build_grid(id)
		var goals: Array[Vector2i] = [
			RoomLayouts.entry_foot_tile(id), RoomLayouts.exit_foot_tile(id),
		]
		var melee: Array[Vector2i] = []
		for marker: Dictionary in RoomLayouts.LAYOUTS[id].get("markers", []):
			var tile: Vector2i = marker.pos
			if marker.get("kind", &"ground") == &"ground":
				goals.append(tile)
			if bool(marker.get("melee_ok", false)):
				melee.append(tile)
		var result: Dictionary = RoomConnectivity.verify_spawns(
				built.grid, int(built.cols), int(built.rows), melee, goals)
		_assert_true(bool(result.ok), "verify_spawns %s: %s" % [id, str(result.failures)])


## §10-⑥：房间实例化冒烟（S-01 走完整战斗流）。
func _test_room_smoke() -> void:
	var scene: PackedScene = load("res://scenes/rooms/m1_room.tscn")
	var room := scene.instantiate()
	room.set("debug_template", "S-01")
	add_child(room)
	# 布阵完成：出生点 + 首波待机 + 战斗踏板就位。
	for _i in 5:
		await get_tree().physics_frame
	_assert_true(room.player != null, "smoke: player spawned")
	_assert_true(room.waves.size() >= 1, "smoke: waves rolled")
	_assert_eq(room.phase, M1Room.RoomPhase.ENTER, "smoke: phase_enter")
	_assert_true(room._pedal != null, "smoke: pedal exists")
	# 踩战斗踏板（v0.66 E）：传送玩家到踏板上方 → 物理 overlap 触发激活。
	room.player.global_position = Vector2(7.0 * M1Room.TILE + 16.0,
			float(int(room.layout.ground) - 3) * M1Room.TILE)
	for _i in 12:
		await get_tree().physics_frame
	_assert_eq(room.phase, M1Room.RoomPhase.COMBAT, "smoke: phase_combat")
	_assert_true(room._combat_started, "smoke: combat_started_by_pedal")
	_assert_true(room.enemies.get_child_count() >= 1, "smoke: enemies active")
	# v0.66 D：墙体碰撞探针——顶棚 / 左右墙有碰撞，门洞网格留空。
	var rects := _solid_rects(room)
	_assert_true(_any_rect_contains(rects, Vector2(48.0, 320.0)), "walls: left_wall_solid")
	_assert_true(_any_rect_contains(rects, Vector2(1872.0, 320.0)), "walls: right_wall_solid")
	_assert_true(_any_rect_contains(rects, Vector2(960.0, 16.0)), "walls: ceiling_row0")
	_assert_true(_any_rect_contains(rects, Vector2(960.0, 48.0)), "walls: ceiling_row1")
	_assert_true(not _any_rect_contains(rects, Vector2(48.0, 912.0)), "walls: entry_door_open")
	_assert_true(not _any_rect_contains(rects, Vector2(1856.0, 912.0)), "walls: exit_door_open")
	# 全灭 → 清房（门开 + 金币）。敌人死亡反馈会压低 Engine.time_scale（hitstop/慢镜），
	# 测试环境强制归一，避免补间淡出被拉长导致误判。
	Engine.time_scale = 1.0
	var cleared := {"hit": false}
	EventBus.room_cleared.connect(func() -> void: cleared.hit = true)
	for enemy in room.enemies.get_children():
		enemy.health.take_damage(99999)
	for _i in 240:
		await get_tree().physics_frame
		if room.phase == M1Room.RoomPhase.CLEAR and cleared.hit:
			break
	_assert_true(cleared.hit, "smoke: room_cleared emitted")
	_assert_eq(room.phase, M1Room.RoomPhase.CLEAR, "smoke: phase_clear")
	_assert_true(room.pickups.get_child_count() >= 1, "smoke: gold dropped")
	# v0.66 B：出口触发恰好一次（走进门洞 → room_exit_reached；重复进入不重复发）。
	var exits := {"hit": 0}
	EventBus.room_exit_reached.connect(func() -> void: exits.hit += 1)
	room._on_exit_body_entered(room.player)
	_assert_eq(exits.hit, 1, "exit: fired_once")
	room._on_exit_body_entered(room.player)
	_assert_eq(exits.hit, 1, "exit: no_refire")
	room.queue_free()
	await get_tree().process_frame


## Boss 房踏板 → 隔墙闸门落锁（v0.66 E）。
func _test_pedal_and_gate() -> void:
	var scene: PackedScene = load("res://scenes/rooms/m1_room.tscn")
	var room := scene.instantiate()
	room.set("debug_template", "BOSS-01")
	add_child(room)
	for _i in 5:
		await get_tree().physics_frame
	_assert_true(room._gate_lock != null, "gate: exists")
	_assert_true(room._gate_lock.disabled, "gate: open_at_start")
	_assert_eq(room.phase, M1Room.RoomPhase.ENTER, "gate: phase_enter")
	room._on_pedal_body_entered(room.player)
	# 闸门落锁走 set_deferred（物理回调安全）：等一帧生效后再断言。
	await get_tree().process_frame
	_assert_true(room._combat_started, "gate: combat_started")
	_assert_true(not room._gate_lock.disabled, "gate: locked_after_pedal")
	room.queue_free()
	await get_tree().process_frame


## 平台单向碰撞（v0.66 C）：S-02 通长平台必须 one-way。
func _test_platform_one_way() -> void:
	var scene: PackedScene = load("res://scenes/rooms/m1_room.tscn")
	var room := scene.instantiate()
	room.set("debug_template", "S-02")
	add_child(room)
	for _i in 5:
		await get_tree().physics_frame
	var one_way := 0
	for child in room.solids.get_children():
		if child is CollisionShape2D and child.one_way_collision:
			one_way += 1
	_assert_true(one_way >= 1, "platform: one_way_exists (S-02)")
	room.queue_free()
	await get_tree().process_frame


## 收集 solids 内所有碰撞矩形（世界坐标，solids 在原点）。
func _solid_rects(room: M1Room) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for child in room.solids.get_children():
		if child is CollisionShape2D and child.shape is RectangleShape2D:
			var shape: RectangleShape2D = child.shape
			rects.append(Rect2(child.position - shape.size * 0.5, shape.size))
	return rects


func _any_rect_contains(rects: Array[Rect2], point: Vector2) -> bool:
	for rect in rects:
		if rect.has_point(point):
			return true
	return false


func _assert_eq(actual, expected, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, str(expected), str(actual)])


func _assert_true(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func _fail(label: String) -> void:
	failed += 1
	push_error("FAIL %s" % label)
