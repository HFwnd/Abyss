# 节点地图生成器：按《设计文档》§7.1 生成一幕的节点图。
# 纯逻辑、无场景依赖；先定列类型，再生成列内节点与连边，校验失败直接重生成。
class_name RunMapGenerator
extends RefCounted

const ACT_COLUMN_COUNTS := [6, 7, 8]
const ACT_COMBAT_COLUMNS := [3, 3, 3]
const ACT_ELITE_COLUMNS := [1, 1, 1]
const ACT_EVENT_COLUMNS := [1, 2, 2]
const ACT_SHOP_COLUMNS := [1, 1, 2]

const MAX_ATTEMPTS := 512

var _rng := RandomNumberGenerator.new()
var _next_id := 0


## 生成一幕节点地图。act_index：0 = Act1；同一 seed 结果稳定。
func generate(act_index: int, seed_value: int) -> RunMapGraph:
	assert(act_index >= 0 and act_index < ACT_COLUMN_COUNTS.size(), "act_index 越界")
	_rng.seed = seed_value

	for _attempt in MAX_ATTEMPTS:
		var column_types := _pick_column_types(act_index)
		if column_types.is_empty():
			continue
		var graph := _build_graph(act_index, seed_value, column_types)
		if _is_valid(graph):
			return graph

	push_error("RunMapGenerator: 第 %d 幕生成失败（seed %d）" % [act_index + 1, seed_value])
	return null


# --- 列类型 ---------------------------------------------------------------

func _pick_column_types(act_index: int) -> Array[int]:
	var column_count: int = ACT_COLUMN_COUNTS[act_index]
	var pool: Array[int] = []

	for _i in ACT_COMBAT_COLUMNS[act_index] - 1:
		pool.append(RunMapNode.Type.COMBAT)
	for _i in ACT_ELITE_COLUMNS[act_index]:
		pool.append(RunMapNode.Type.ELITE)
	for _i in ACT_EVENT_COLUMNS[act_index]:
		pool.append(RunMapNode.Type.EVENT)
	for _i in ACT_SHOP_COLUMNS[act_index]:
		pool.append(RunMapNode.Type.SHOP)

	_shuffle(pool)

	var types: Array[int] = []
	types.resize(column_count)
	types[0] = RunMapNode.Type.COMBAT
	for i in range(1, column_count):
		types[i] = pool[i - 1]

	if not _valid_column_types(types):
		var empty: Array[int] = []
		return empty
	return types


func _valid_column_types(types: Array[int]) -> bool:
	if types.is_empty() or types[0] != RunMapNode.Type.COMBAT:
		return false

	var column_count := types.size()
	var elite_position := -1
	var shop_positions: Array[int] = []

	for i in column_count:
		if types[i] == RunMapNode.Type.ELITE:
			if elite_position >= 0:
				return false
			elite_position = i
		elif types[i] == RunMapNode.Type.SHOP:
			shop_positions.append(i)

	# 精英列不早于第 3 列。
	if elite_position < 2:
		return false
	# 商店列不早于第 4 列、不晚于倒数第 2 列，且不连续。
	for position in shop_positions:
		if position < 3 or position > column_count - 2:
			return false
	for i in range(1, shop_positions.size()):
		if shop_positions[i] == shop_positions[i - 1] + 1:
			return false
	# 禁止连续 3 个同列类型。
	for i in range(2, column_count):
		if types[i] == types[i - 1] and types[i] == types[i - 2]:
			return false
	return true


func _shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap = items[i]
		items[i] = items[j]
		items[j] = swap


# --- 建图 -----------------------------------------------------------------

func _build_graph(act_index: int, seed_value: int, column_types: Array[int]) -> RunMapGraph:
	var graph := RunMapGraph.new()
	graph.act_index = act_index
	graph.seed_value = seed_value
	graph.column_types.clear()
	for column_type in column_types:
		graph.column_types.append(column_type)
	_next_id = 0

	# 每节点最多 2 条出边，所以下一列宽度不能超过上一列的 2 倍；
	# 生成时直接按容量限制列宽，避免无效尝试。
	var previous_width := 1
	for column_index in column_types.size():
		var ids := _build_column(graph, column_index, column_types[column_index], previous_width)
		graph.columns.append(ids)
		previous_width = ids.size()

	graph.start_id = int(graph.columns[0][0])
	_connect_columns(graph)
	_add_boss(graph)
	return graph


func _build_column(
	graph: RunMapGraph,
	column_index: int,
	column_type: int,
	previous_width: int
) -> Array[int]:
	var width_cap := mini(3, previous_width * 2)
	var ids: Array[int] = []
	match column_type:
		RunMapNode.Type.COMBAT:
			# 起始列固定 1 个节点；其余战斗列 1–3 个节点。
			var count := 1 if column_index == 0 else _rng.randi_range(1, width_cap)
			for _i in count:
				ids.append(_add_node(graph, column_index, RunMapNode.Type.COMBAT))
		RunMapNode.Type.ELITE:
			ids.append(_add_node(graph, column_index, RunMapNode.Type.ELITE))
			if _rng.randi_range(0, 1) == 1:
				ids.append(_add_node(graph, column_index, RunMapNode.Type.COMBAT))
		RunMapNode.Type.EVENT:
			var event_width := _rng.randi_range(1, width_cap)
			if event_width == 1:
				ids.append(_add_node(graph, column_index, RunMapNode.Type.EVENT))
			elif event_width == 2:
				# 2 个事件节点，或 1 个事件节点 + 1 个宝藏。
				if _rng.randi_range(0, 1) == 1:
					ids.append(_add_node(graph, column_index, RunMapNode.Type.EVENT))
					ids.append(_add_node(graph, column_index, RunMapNode.Type.EVENT))
				else:
					ids.append(_add_node(graph, column_index, RunMapNode.Type.EVENT))
					ids.append(_add_node(graph, column_index, RunMapNode.Type.TREASURE))
			else:
				ids.append(_add_node(graph, column_index, RunMapNode.Type.EVENT))
				ids.append(_add_node(graph, column_index, RunMapNode.Type.EVENT))
				ids.append(_add_node(graph, column_index, RunMapNode.Type.TREASURE))
		RunMapNode.Type.SHOP:
			ids.append(_add_node(graph, column_index, RunMapNode.Type.SHOP))
			if _rng.randi_range(0, 1) == 1:
				ids.append(_add_node(graph, column_index, RunMapNode.Type.EVENT))
	return ids


func _add_node(graph: RunMapGraph, column_index: int, node_type: int) -> int:
	var node := RunMapNode.new(_next_id, column_index, node_type)
	_next_id += 1
	graph.nodes[node.id] = node
	return node.id


func _connect_columns(graph: RunMapGraph) -> void:
	for column_index in graph.columns.size() - 1:
		var previous: Array = graph.columns[column_index]
		var following: Array = graph.columns[column_index + 1]

		# 下一列每个节点至少一条入边。
		for next_id in following:
			var candidates: Array = []
			for previous_id in previous:
				if graph.nodes[previous_id].out_degree() < 2:
					candidates.append(previous_id)
			if candidates.is_empty():
				candidates = previous
			var chosen := int(candidates[_rng.randi_range(0, candidates.size() - 1)])
			var target := int(next_id)
			if not graph.nodes[chosen].next.has(target):
				graph.nodes[chosen].next.append(target)

		# 前一列每个节点至少一条出边。
		for previous_id in previous:
			var node: RunMapNode = graph.nodes[previous_id]
			if node.out_degree() == 0:
				var target := int(following[_rng.randi_range(0, following.size() - 1)])
				node.next.append(target)


func _add_boss(graph: RunMapGraph) -> void:
	var boss_column := graph.columns.size()
	var boss := RunMapNode.new(_next_id, boss_column, RunMapNode.Type.BOSS)
	_next_id += 1
	graph.nodes[boss.id] = boss
	graph.boss_id = boss.id
	for id in graph.columns[-1]:
		var node: RunMapNode = graph.nodes[id]
		node.next.append(boss.id)


# --- 校验 -----------------------------------------------------------------

func _is_valid(graph: RunMapGraph) -> bool:
	if not _valid_column_types(graph.column_types):
		return false
	if graph.columns.size() != graph.column_types.size():
		return false
	if graph.start_id != int(graph.columns[0][0]):
		return false
	if not _valid_columns(graph):
		return false
	if not _valid_degrees(graph):
		return false
	if not _valid_reachability(graph):
		return false
	if not _valid_paths(graph):
		return false
	return true


func _valid_columns(graph: RunMapGraph) -> bool:
	for column_index in graph.columns.size():
		var ids: Array = graph.columns[column_index]
		var width := ids.size()
		var column_type: int = graph.column_types[column_index]
		var type_counts := {}

		for id in ids:
			var node: RunMapNode = graph.nodes.get(id)
			if node == null or node.column != column_index:
				return false
			type_counts[node.type] = int(type_counts.get(node.type, 0)) + 1

		match column_type:
			RunMapNode.Type.COMBAT:
				if width < 1 or width > 3:
					return false
				if int(type_counts.get(RunMapNode.Type.COMBAT, 0)) != width:
					return false
				if column_index == 0 and width != 1:
					return false
			RunMapNode.Type.ELITE:
				if width < 1 or width > 2:
					return false
				if int(type_counts.get(RunMapNode.Type.ELITE, 0)) != 1:
					return false
				if int(type_counts.get(RunMapNode.Type.COMBAT, 0)) != width - 1:
					return false
			RunMapNode.Type.EVENT:
				var event_count := int(type_counts.get(RunMapNode.Type.EVENT, 0))
				var treasure_count := int(type_counts.get(RunMapNode.Type.TREASURE, 0))
				if event_count < 1 or event_count > 2:
					return false
				if treasure_count > 1 or event_count + treasure_count != width:
					return false
			RunMapNode.Type.SHOP:
				if width < 1 or width > 2:
					return false
				if int(type_counts.get(RunMapNode.Type.SHOP, 0)) != 1:
					return false
				if int(type_counts.get(RunMapNode.Type.EVENT, 0)) != width - 1:
					return false
			_:
				return false
	return true


func _valid_degrees(graph: RunMapGraph) -> bool:
	var incoming := {}
	for id in graph.nodes:
		incoming[id] = 0
	for id in graph.nodes:
		var node: RunMapNode = graph.nodes[id]
		for next_id in node.next:
			if not graph.nodes.has(next_id):
				return false
			incoming[next_id] = int(incoming.get(next_id, 0)) + 1

	for id in graph.nodes:
		var node: RunMapNode = graph.nodes[id]
		if node.type == RunMapNode.Type.BOSS:
			if node.out_degree() != 0:
				return false
		elif node.out_degree() < 1 or node.out_degree() > 2:
			return false

	if int(incoming.get(graph.start_id, 0)) != 0:
		return false
	for id in graph.nodes:
		if id != graph.start_id and int(incoming.get(id, 0)) < 1:
			return false

	# 每节点出边最多 2 条，下一列宽度不能超过上一列的 2 倍。
	for column_index in graph.columns.size() - 1:
		if graph.columns[column_index + 1].size() > graph.columns[column_index].size() * 2:
			return false

	# Boss 为列外独立节点，最后一列每个节点都通向 Boss。
	if graph.boss_id < 0 or not graph.nodes.has(graph.boss_id):
		return false
	var boss: RunMapNode = graph.nodes[graph.boss_id]
	if boss.type != RunMapNode.Type.BOSS or boss.column != graph.columns.size():
		return false
	for id in graph.columns[-1]:
		if not graph.nodes[id].next.has(graph.boss_id):
			return false
	return true


func _valid_reachability(graph: RunMapGraph) -> bool:
	var seen := {graph.start_id: true}
	var stack: Array[int] = [graph.start_id]
	while not stack.is_empty():
		var id: int = stack.pop_back()
		for next_id in graph.nodes[id].next:
			var target := int(next_id)
			if not seen.has(target):
				seen[target] = true
				stack.append(target)
	for id in graph.nodes:
		if not seen.has(id):
			return false
	return true


# 任意一条路径上不得连续 3 个同类房。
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
