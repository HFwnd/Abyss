# M1 节点地图生成器测试：规则校验、同 seed 确定性、跨 seed 多样性。
# 运行：
#   godot --headless --path . res://tests/m1_map_generator_test.tscn
extends Node

const ACT_COLUMN_COUNTS := [6, 7, 8]
const ACT_TYPE_COUNTS := [
	{
		RunMapNode.Type.COMBAT: 3,
		RunMapNode.Type.ELITE: 1,
		RunMapNode.Type.EVENT: 1,
		RunMapNode.Type.SHOP: 1,
	},
	{
		RunMapNode.Type.COMBAT: 3,
		RunMapNode.Type.ELITE: 1,
		RunMapNode.Type.EVENT: 2,
		RunMapNode.Type.SHOP: 1,
	},
	{
		RunMapNode.Type.COMBAT: 3,
		RunMapNode.Type.ELITE: 1,
		RunMapNode.Type.EVENT: 2,
		RunMapNode.Type.SHOP: 2,
	},
]
const SEEDS_PER_ACT := 500

var passed := 0
var failed := 0


func _ready() -> void:
	_test_all_acts()
	_test_determinism()
	_test_variety()
	print("Results: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _test_all_acts() -> void:
	var generator := RunMapGenerator.new()
	for act_index in ACT_COLUMN_COUNTS.size():
		for seed_value in SEEDS_PER_ACT:
			var graph := generator.generate(act_index, seed_value)
			_check_graph(graph, act_index, "act%d_seed%d" % [act_index + 1, seed_value])


func _test_determinism() -> void:
	for seed_value in [0, 1, 42, 20261109]:
		var first := RunMapGenerator.new().generate(1, seed_value)
		var second := RunMapGenerator.new().generate(1, seed_value)
		if first == null or second == null:
			_fail("determinism_%d: null graph" % seed_value)
			continue
		_assert_true(_signature(first) == _signature(second), "determinism_%d" % seed_value)


func _test_variety() -> void:
	var signatures := {}
	for seed_value in range(0, 20):
		var graph := RunMapGenerator.new().generate(0, seed_value)
		if graph != null:
			signatures[_signature(graph)] = true
	_assert_true(signatures.size() > 1, "variety_across_seeds")


func _check_graph(graph: RunMapGraph, act_index: int, label: String) -> void:
	if graph == null:
		_fail("%s: null graph" % label)
		return

	var column_count: int = ACT_COLUMN_COUNTS[act_index]
	_assert_eq(graph.columns.size(), column_count, "%s: column_count" % label)
	if graph.columns.size() != column_count:
		return
	_assert_eq(graph.column_types.size(), column_count, "%s: column_type_count" % label)
	_assert_true(graph.nodes.has(graph.start_id), "%s: start_exists" % label)
	_assert_true(graph.nodes.has(graph.boss_id), "%s: boss_exists" % label)
	if not graph.nodes.has(graph.start_id) or not graph.nodes.has(graph.boss_id):
		return

	var start: RunMapNode = graph.nodes[graph.start_id]
	_assert_eq(start.type, RunMapNode.Type.COMBAT, "%s: start_combat" % label)
	_assert_eq(start.column, 0, "%s: start_column" % label)
	_assert_eq(graph.columns[0].size(), 1, "%s: start_column_width" % label)

	var column_type_counts := {}
	for column_type in graph.column_types:
		column_type_counts[column_type] = int(column_type_counts.get(column_type, 0)) + 1
	for expected_type in ACT_TYPE_COUNTS[act_index]:
		_assert_eq(
			int(column_type_counts.get(expected_type, 0)),
			int(ACT_TYPE_COUNTS[act_index][expected_type]),
			"%s: column_type_%d_count" % [label, expected_type]
		)

	var elite_position := graph.column_types.find(RunMapNode.Type.ELITE)
	_assert_true(elite_position >= 2, "%s: elite_not_before_col3" % label)
	var shop_positions: Array[int] = []
	for i in column_count:
		if graph.column_types[i] == RunMapNode.Type.SHOP:
			shop_positions.append(i)
	for position in shop_positions:
		_assert_true(position >= 3, "%s: shop_not_before_col4" % label)
		_assert_true(position <= column_count - 2, "%s: shop_not_last_two" % label)
	for i in range(1, shop_positions.size()):
		_assert_true(shop_positions[i] != shop_positions[i - 1] + 1, "%s: shop_not_adjacent" % label)

	for column_index in column_count:
		var ids: Array = graph.columns[column_index]
		var width := ids.size()
		var column_type: int = graph.column_types[column_index]
		var node_counts := {}
		for id in ids:
			var node: RunMapNode = graph.nodes.get(id)
			_assert_true(node != null, "%s: node_exists_%d" % [label, int(id)])
			if node == null:
				continue
			_assert_eq(node.column, column_index, "%s: node_column_%d" % [label, int(id)])
			node_counts[node.type] = int(node_counts.get(node.type, 0)) + 1
		match column_type:
			RunMapNode.Type.COMBAT:
				_assert_true(width >= 1 and width <= 3, "%s: combat_width" % label)
				_assert_eq(
					int(node_counts.get(RunMapNode.Type.COMBAT, 0)),
					width,
					"%s: combat_nodes" % label
				)
			RunMapNode.Type.ELITE:
				_assert_true(width >= 1 and width <= 2, "%s: elite_width" % label)
				_assert_eq(int(node_counts.get(RunMapNode.Type.ELITE, 0)), 1, "%s: elite_nodes" % label)
				_assert_eq(
					int(node_counts.get(RunMapNode.Type.COMBAT, 0)),
					width - 1,
					"%s: elite_combat_nodes" % label
				)
			RunMapNode.Type.EVENT:
				var event_count := int(node_counts.get(RunMapNode.Type.EVENT, 0))
				var treasure_count := int(node_counts.get(RunMapNode.Type.TREASURE, 0))
				_assert_true(event_count >= 1 and event_count <= 2, "%s: event_width" % label)
				_assert_true(treasure_count <= 1, "%s: treasure_count" % label)
				_assert_eq(event_count + treasure_count, width, "%s: event_total" % label)
			RunMapNode.Type.SHOP:
				_assert_true(width >= 1 and width <= 2, "%s: shop_width" % label)
				_assert_eq(int(node_counts.get(RunMapNode.Type.SHOP, 0)), 1, "%s: shop_nodes" % label)
				_assert_eq(
					int(node_counts.get(RunMapNode.Type.EVENT, 0)),
					width - 1,
					"%s: shop_event_nodes" % label
				)
			_:
				_fail("%s: unknown_column_type" % label)

	var boss: RunMapNode = graph.nodes[graph.boss_id]
	_assert_eq(boss.type, RunMapNode.Type.BOSS, "%s: boss_type" % label)
	_assert_eq(boss.column, column_count, "%s: boss_column" % label)
	_assert_eq(boss.out_degree(), 0, "%s: boss_no_out" % label)
	for id in graph.columns[column_count - 1]:
		_assert_true(graph.nodes[id].next.has(graph.boss_id), "%s: last_to_boss" % label)

	var incoming := {}
	for id in graph.nodes:
		incoming[id] = 0
	for id in graph.nodes:
		var node: RunMapNode = graph.nodes[id]
		if node.type != RunMapNode.Type.BOSS:
			_assert_true(node.out_degree() >= 1 and node.out_degree() <= 2, "%s: out_degree" % label)
		for next_id in node.next:
			_assert_true(graph.nodes.has(next_id), "%s: edge_target" % label)
			incoming[next_id] = int(incoming.get(next_id, 0)) + 1
	_assert_eq(int(incoming.get(graph.start_id, 0)), 0, "%s: start_no_in" % label)
	for id in graph.nodes:
		if id != graph.start_id:
			_assert_true(int(incoming.get(id, 0)) >= 1, "%s: node_has_in" % label)
	for column_index in column_count - 1:
		_assert_true(
			graph.columns[column_index + 1].size() <= graph.columns[column_index].size() * 2,
			"%s: width_capacity" % label
		)

	var reachable := _reachable(graph)
	for id in graph.nodes:
		_assert_true(reachable.has(id), "%s: node_reachable" % label)

	_assert_true(_valid_paths(graph), "%s: no_three_same" % label)


func _reachable(graph: RunMapGraph) -> Dictionary:
	var seen := {graph.start_id: true}
	var stack: Array[int] = [graph.start_id]
	while not stack.is_empty():
		var id: int = stack.pop_back()
		for next_id in graph.nodes[id].next:
			var target := int(next_id)
			if not seen.has(target):
				seen[target] = true
				stack.append(target)
	return seen


func _valid_paths(graph: RunMapGraph) -> bool:
	var stack: Array = [[graph.start_id, -1, -1]]
	while not stack.is_empty():
		var state: Array = stack.pop_back()
		var node: RunMapNode = graph.nodes[int(state[0])]
		var previous_type := int(state[1])
		var before_previous_type := int(state[2])
		if node.type != RunMapNode.Type.BOSS:
			if node.type == previous_type and node.type == before_previous_type:
				return false
		for next_id in node.next:
			stack.append([next_id, node.type, previous_type])
	return true


func _signature(graph: RunMapGraph) -> String:
	var parts: Array[String] = [
		str(graph.act_index),
		str(graph.seed_value),
		str(graph.start_id),
		str(graph.boss_id),
		str(graph.column_types),
	]
	var ids: Array = graph.nodes.keys()
	ids.sort()
	for id in ids:
		var node: RunMapNode = graph.nodes[id]
		parts.append("%d:%d:%d:%s" % [node.id, node.column, node.type, str(node.next)])
	return "|".join(PackedStringArray(parts))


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
