# M1 房间模板抽取测试：固定映射、尺寸概率分布、模板权重、反重复、同 seed 确定性。
# 运行：
#   godot --headless --path . res://tests/m1_room_template_pool_test.tscn
extends Node

const POOL_RUNS := 3000
const MAX_COMBAT_PER_ACT_PATH := 4

var passed := 0
var failed := 0


func _ready() -> void:
	_test_fixed_mapping()
	_test_size_distribution()
	_test_elite_weight()
	_test_recent_decay()
	_test_hard_caps()
	_test_determinism()
	_test_fixed_rooms_exempt_and_act_reset()
	print("Results: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _test_fixed_mapping() -> void:
	var pool := RoomTemplatePool.new(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	_assert_eq(pool.pick(RunMapNode.Type.EVENT, rng), &"S-03", "fixed: event")
	_assert_eq(pool.pick(RunMapNode.Type.TREASURE, rng), &"S-03", "fixed: treasure")
	_assert_eq(pool.pick(RunMapNode.Type.SHOP, rng), &"SHOP-01", "fixed: shop")
	_assert_eq(pool.pick(RunMapNode.Type.BOSS, rng), &"BOSS-01", "fixed: boss")
	# 固定房计入模板历史但不计敌人组。
	_assert_eq(pool.template_count(&"S-03"), 2, "fixed: event_count")
	_assert_eq(pool.template_count(&"SHOP-01"), 1, "fixed: shop_count")
	_assert_eq(pool.template_count(&"BOSS-01"), 1, "fixed: boss_count")
	for tier in RoomTemplatePool.Tier.size():
		_assert_eq(pool.group_count(tier), 0, "fixed: group_%d_untouched" % tier)


func _test_size_distribution() -> void:
	# 每个池抽 3 个战斗房（不会触及模板上限，档位频率不受反重复影响）。
	var expected := [
		{RoomTemplatePool.Tier.S: [0.55, 0.65], RoomTemplatePool.Tier.M: [0.35, 0.45]},
		{RoomTemplatePool.Tier.S: [0.15, 0.25], RoomTemplatePool.Tier.M: [0.65, 0.75], RoomTemplatePool.Tier.T: [0.05, 0.15]},
		{RoomTemplatePool.Tier.M: [0.65, 0.75], RoomTemplatePool.Tier.T: [0.25, 0.35]},
	]
	for act in expected.size():
		var counts := {}
		for run in POOL_RUNS:
			var pool := RoomTemplatePool.new(act)
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([act, run])
			for _pick in 3:
				var id := pool.pick(RunMapNode.Type.COMBAT, rng)
				if id == &"":
					_fail("size_act%d: empty_pick" % (act + 1))
					return
				var tier := int(RoomTemplatePool.TEMPLATES[id].tier)
				counts[tier] = int(counts.get(tier, 0)) + 1
		var total := POOL_RUNS * 3
		for tier: int in expected[act]:
			var ratio := float(counts.get(tier, 0)) / float(total)
			var bounds: Array = expected[act][tier]
			_assert_true(
				ratio >= bounds[0] and ratio <= bounds[1],
				"size_act%d_tier%d: %.3f not in %s" % [act + 1, tier, ratio, str(bounds)]
			)


func _test_elite_weight() -> void:
	var l01 := 0
	for run in POOL_RUNS:
		var pool := RoomTemplatePool.new(0)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["elite", run])
		if pool.pick(RunMapNode.Type.ELITE, rng) == &"L-01":
			l01 += 1
	# L-01 权重 1.0 / L-02 权重 0.8 → 期望 1.0 / 1.8 ≈ 0.556。
	var ratio := float(l01) / float(POOL_RUNS)
	_assert_true(ratio >= 0.50 and ratio <= 0.61, "elite_weight: %.3f not in [0.50, 0.61]" % ratio)


func _test_recent_decay() -> void:
	var tier_matches := 0
	var same_template := 0
	for run in POOL_RUNS:
		var pool := RoomTemplatePool.new(0)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(["decay", run])
		var first := pool.pick(RunMapNode.Type.COMBAT, rng)
		var second := pool.pick(RunMapNode.Type.COMBAT, rng)
		var first_tier := int(RoomTemplatePool.TEMPLATES[first].tier)
		var second_tier := int(RoomTemplatePool.TEMPLATES[second].tier)
		if first_tier == second_tier:
			tier_matches += 1
			if first == second:
				same_template += 1
	_assert_true(tier_matches > POOL_RUNS / 10, "decay: sample_size_%d" % tier_matches)
	if tier_matches <= POOL_RUNS / 10:
		return
	# 最近 5 个模板权重 ×0.2 → 同模板复现率应显著低于均匀（≈0.33）。
	var rate := float(same_template) / float(tier_matches)
	_assert_true(rate >= 0.03 and rate <= 0.35, "decay: rate_%.3f not in [0.03, 0.35]" % rate)


func _test_hard_caps() -> void:
	# 满编路径：每幕 4 战斗 + 1 精英，模板上限 2 必须始终成立。
	for act in 3:
		for run in POOL_RUNS / 3:
			var pool := RoomTemplatePool.new(act)
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(["caps", act, run])
			for _pick in MAX_COMBAT_PER_ACT_PATH:
				var id := pool.pick(RunMapNode.Type.COMBAT, rng)
				_assert_true(id != &"", "caps_act%d: empty_pick" % (act + 1))
				if id == &"":
					return
				_assert_true(pool.template_count(id) <= RoomTemplatePool.MAX_TEMPLATE_PER_ACT,
					"caps_act%d: template_%s_over" % [act + 1, id])
			var elite := pool.pick(RunMapNode.Type.ELITE, rng)
			_assert_true(elite != &"", "caps_act%d: elite_pick" % (act + 1))
			for tier in RoomTemplatePool.Tier.size():
				_assert_true(pool.group_count(tier) <= MAX_COMBAT_PER_ACT_PATH,
					"caps_act%d: group_%d_over" % [act + 1, tier])
			_assert_true(pool.recent_templates().size() <= RoomTemplatePool.RECENT_WINDOW,
				"caps_act%d: recent_window" % (act + 1))


func _test_determinism() -> void:
	var sequence := [
		RunMapNode.Type.COMBAT,
		RunMapNode.Type.COMBAT,
		RunMapNode.Type.ELITE,
		RunMapNode.Type.EVENT,
		RunMapNode.Type.COMBAT,
		RunMapNode.Type.SHOP,
		RunMapNode.Type.BOSS,
	]
	for seed_value in [0, 1, 42, 20261109]:
		var first := _pick_sequence(sequence, seed_value)
		var second := _pick_sequence(sequence, seed_value)
		_assert_eq(first, second, "determinism_%d" % seed_value)


func _test_fixed_rooms_exempt_and_act_reset() -> void:
	var pool := RoomTemplatePool.new(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for _pick in 4:
		pool.pick(RunMapNode.Type.EVENT, rng)
	_assert_eq(pool.template_count(&"S-03"), 4, "exempt: event_no_cap")
	pool.reset_act(1)
	_assert_eq(pool.template_count(&"S-03"), 0, "reset: template_counts")
	_assert_eq(pool.act_index, 1, "reset: act_index")
	_assert_true(pool.recent_templates().has(&"S-03"), "reset: recent_kept")


func _pick_sequence(sequence: Array, seed_value: int) -> Array:
	var pool := RoomTemplatePool.new(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var picked: Array = []
	for node_type in sequence:
		picked.append(pool.pick(node_type, rng))
	return picked


func _assert_true(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, expected, actual])


func _fail(message: String) -> void:
	failed += 1
	push_error("FAIL %s" % message)
