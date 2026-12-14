# M1 RunManager 测试：开局、选路、幕推进、通关、死亡重置、同 seed 复现。
# 运行：
#   godot --headless --path . res://tests/m1_run_manager_test.tscn
extends Node

const WALK_GUARD := 20

var passed := 0
var failed := 0
var _run_completed := false


func _ready() -> void:
	# 逻辑测试不切真实场景（M1-2）：enter_node 的场景切换由 run_room 组判定 + auto_reload_scene 双闸。
	RunManager.auto_reload_scene = false
	EventBus.run_completed.connect(func() -> void: _run_completed = true)
	_test_start_run()
	_test_enter_node()
	_test_full_run_three_acts()
	_test_determinism()
	_test_death_reset()
	_test_ensure_run_idempotent()
	_test_awaiting_route()
	print("Results: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _test_start_run() -> void:
	RunManager.start_run(12345)
	_assert_eq(RunManager.run_seed, 12345, "start_run: seed")
	_assert_eq(RunManager.act_index, 0, "start_run: act_index")
	_assert_true(RunManager.graph != null, "start_run: graph")
	if RunManager.graph == null:
		return
	_assert_eq(RunManager.graph.act_index, 0, "start_run: graph_act")
	_assert_eq(RunManager.current_node_id, RunManager.graph.start_id, "start_run: current")
	_assert_eq(RunManager.visited_path, [RunManager.graph.start_id], "start_run: visited")
	var start := RunManager.current_node()
	_assert_true(start != null, "start_run: node")
	if start == null:
		return
	_assert_eq(start.type, RunMapNode.Type.COMBAT, "start_run: start_combat")
	_assert_eq(start.column, 0, "start_run: start_column")


func _test_enter_node() -> void:
	RunManager.start_run(2026)
	var start := RunManager.current_node()
	var boss_id := RunManager.graph.boss_id

	_assert_false(RunManager.enter_node(-999), "enter_node: invalid_id")
	_assert_false(RunManager.enter_node(boss_id), "enter_node: boss_not_adjacent")
	_assert_eq(RunManager.current_node_id, start.id, "enter_node: state_kept")

	var first_next := int(start.next[0])
	_assert_true(RunManager.enter_node(first_next), "enter_node: valid_edge")
	_assert_eq(RunManager.current_node_id, first_next, "enter_node: current_moved")
	_assert_eq(RunManager.visited_path.size(), 2, "enter_node: visited_grows")
	_assert_eq(RunManager.current_node().column, start.column + 1, "enter_node: column_right")
	_assert_true(RunManager.visited_path.has(first_next), "enter_node: visited_has")


func _test_full_run_three_acts() -> void:
	_run_completed = false
	RunManager.start_run(777)
	for act in 3:
		_assert_eq(RunManager.act_index, act, "full_run: act_%d" % (act + 1))
		_assert_eq(RunManager.graph.act_index, act, "full_run: graph_act_%d" % (act + 1))
		_walk_to_boss("full_run: act_%d" % (act + 1))
		_assert_eq(RunManager.current_node().type, RunMapNode.Type.BOSS, "full_run: boss_%d" % (act + 1))
		RunManager.on_boss_defeated()
		if act < 2:
			# 幕推进改为插页确认后调用 advance_act（M1 UI）。
			_assert_eq(RunManager.act_index, act, "full_run: act_holds_%d" % (act + 1))
			RunManager.advance_act()
			_assert_eq(RunManager.act_index, act + 1, "full_run: act_advance_%d" % (act + 1))
			_assert_eq(RunManager.visited_path.size(), 1, "full_run: visited_reset_%d" % (act + 1))
	_assert_true(_run_completed, "full_run: run_completed")
	_assert_true(RunManager.is_run_over, "full_run: run_over")


func _test_determinism() -> void:
	for seed_value in [0, 42, 20261109]:
		var first := _walk_whole_run(seed_value)
		var second := _walk_whole_run(seed_value)
		_assert_true(first.graph_signature == second.graph_signature, "determinism_%d: graph" % seed_value)
		_assert_true(first.visited == second.visited, "determinism_%d: path" % seed_value)


func _test_death_reset() -> void:
	RunManager.start_run(99)
	var start := RunManager.current_node()
	_assert_true(RunManager.enter_node(int(start.next[0])), "death: walk_once")
	EventBus.player_died.emit()
	_assert_true(RunManager.is_run_over, "death: run_over")
	RunManager.ensure_run()
	_assert_false(RunManager.is_run_over, "death: reset_over_flag")
	_assert_eq(RunManager.act_index, 0, "death: reset_act")
	_assert_true(RunManager.graph != null, "death: reset_graph")
	_assert_eq(RunManager.visited_path.size(), 1, "death: reset_visited")
	_assert_eq(RunManager.current_node_id, RunManager.graph.start_id, "death: reset_current")


func _test_ensure_run_idempotent() -> void:
	RunManager.start_run(5)
	var seed_before := RunManager.run_seed
	var size_before := RunManager.visited_path.size()
	RunManager.ensure_run()
	_assert_eq(RunManager.run_seed, seed_before, "ensure: seed_kept")
	_assert_eq(RunManager.visited_path.size(), size_before, "ensure: visited_kept")


## 选路待命标志（M1-2）：开局 / 新幕 / 死亡重开 = true（起点非实际房间），
## enter_node 踏进房间 = false。
func _test_awaiting_route() -> void:
	RunManager.start_run(88)
	_assert_true(RunManager.awaiting_route, "awaiting: start_run")
	var start := RunManager.current_node()
	_assert_true(RunManager.enter_node(int(start.next[0])), "awaiting: enter")
	_assert_false(RunManager.awaiting_route, "awaiting: enter_clears")
	# 幕推进回到新起点：重新进入待命。
	_walk_to_boss("awaiting")
	RunManager.on_boss_defeated()
	RunManager.advance_act()
	_assert_true(RunManager.awaiting_route, "awaiting: advance_act")
	# 死亡重开：同样回到待命。
	EventBus.player_died.emit()
	RunManager.ensure_run()
	_assert_true(RunManager.awaiting_route, "awaiting: death_reset")


# --- 辅助 -------------------------------------------------------------------

## 沿首条出边走到 Boss 入口，然后进 Boss 房。
func _walk_to_boss(label: String) -> void:
	var guard := 0
	while not RunManager.current_node().next.has(RunManager.graph.boss_id):
		guard += 1
		if guard > WALK_GUARD:
			_fail("%s: walk_guard" % label)
			return
		if not RunManager.enter_node(int(RunManager.current_node().next[0])):
			_fail("%s: walk_edge" % label)
			return
	_assert_true(RunManager.enter_node(RunManager.graph.boss_id), "%s: enter_boss" % label)


func _walk_whole_run(seed_value: int) -> Dictionary:
	RunManager.start_run(seed_value)
	var signature := _signature(RunManager.graph)
	var visited: Array[int] = []
	for act in 3:
		var guard := 0
		while not RunManager.current_node().next.has(RunManager.graph.boss_id):
			guard += 1
			if guard > WALK_GUARD:
				_fail("walk_whole_run_%d: guard" % seed_value)
				return {"graph_signature": signature, "visited": visited}
			RunManager.enter_node(int(RunManager.current_node().next[0]))
			visited.append(RunManager.current_node_id)
		RunManager.enter_node(RunManager.graph.boss_id)
		visited.append(RunManager.graph.boss_id)
		RunManager.on_boss_defeated()
		if act < 2:
			RunManager.advance_act()
	return {"graph_signature": signature, "visited": visited}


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


func _assert_false(value: bool, label: String) -> void:
	_assert_true(not value, label)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, expected, actual])


func _fail(message: String) -> void:
	failed += 1
	push_error("FAIL %s" % message)
