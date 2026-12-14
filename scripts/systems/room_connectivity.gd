# M1 房间连通性校验（《房间模板玩法层定义 v1》§8）。
# 16px 子网格（每 tile 拆 2×2 子格）节点图 + BFS：
#   节点 = 「可站立子格」（脚下是实体/单向平台，头顶 6 子格≈2.5 tile 无实体）。
#   边   = 平地步（±1 子列同行）/ 跳跃爬升（近距 ≤4 tile 爬 ≤6 tile、中距 ≤8 tile 爬 ≤2 tile、
#          纯竖直爬 ≤8 tile）/ 走位下落（邻列落点，水平 ≤3 tile）。
# 定义 §8 的 A* 最短路在此实现为连通性 BFS（只判可达，不算代价），近似点记入收尾文档。
class_name RoomConnectivity
extends RefCounted

## 每 tile 拆分的子格数（2 → 16px/子格）。
const SUB := 2
## 头顶净空需求（子格）：角色判定盒 56×88 ≈ 2.75 tile 高，取 6 子格 = 3 tile。
const HEADROOM := 6
## 跳跃爬升边界（单位 tile）：近距水平 ≤4 → 爬升 ≤6；中距 ≤8 → 爬升 ≤2；纯竖直 ≤8。
const JUMP_NEAR_H := 4
const JUMP_NEAR_UP := 6
const JUMP_FAR_H := 8
const JUMP_FAR_UP := 2
const JUMP_UP_ONLY := 8
## 下落边边界：水平位移 ≤3 tile（单位 tile）。
const FALL_H := 3


## 主入口：校验房间网格能否从入口脚位走到出口脚位。
## grid: Dictionary[Vector2i, StringName]（RoomLayouts.build_grid 输出）；
## entry_tile/exit_tile: RoomLayouts.entry_foot_tile/exit_foot_tile 输出。
## 返回 {ok, reason, node_count, entry_node, exit_node}。
static func verify(grid: Dictionary, cols: int, rows: int,
		entry_tile: Vector2i, exit_tile: Vector2i) -> Dictionary:
	var result := {
		"ok": false, "reason": "", "node_count": 0,
		"entry_node": Vector2i(-1, -1), "exit_node": Vector2i(-1, -1),
	}
	var nodes := _walk_nodes(grid, cols, rows)
	result.node_count = nodes.size()
	if nodes.is_empty():
		result.reason = "无可站立节点"
		return result
	# 入口/出口脚位 tile → 最近可站立节点。
	var entry := _nearest_node(nodes, entry_tile)
	var exit := _nearest_node(nodes, exit_tile)
	if entry.x < 0:
		result.reason = "入口附近无可站立节点"
		return result
	if exit.x < 0:
		result.reason = "出口附近无可站立节点"
		return result
	result.entry_node = entry
	result.exit_node = exit
	var reached := _bfs(nodes, entry)
	if not reached.has(exit):
		result.reason = "出口不可达（BFS %d/%d 节点）" % [reached.size(), nodes.size()]
		return result
	# T 档以上入口方向校验（定义 §2：上入下出等）按脚位即节点天然满足；L 档掉落不要求可回爬（偏差点已记）。
	result.ok = true
	return result


## 距目标 tile 最近的可站立节点（tile → 子格中心换算后取欧氏最近）。
static func _nearest_node(nodes: Array[Vector2i], tile: Variant) -> Vector2i:
	var target := Vector2i(int(tile.x) * SUB + 1, int(tile.y) * SUB - 1)
	var best := Vector2i(-1, -1)
	var best_distance := 1 << 30
	for node in nodes:
		var distance := absi(node.x - target.x) + absi(node.y - target.y)
		if distance < best_distance:
			best_distance = distance
			best = node
	return best


## 枚举全部可站立子格节点（grid 值 = StringName 地形类别）。
static func _walk_nodes(grid: Dictionary, cols: int, rows: int) -> Array[Vector2i]:
	var nodes: Array[Vector2i] = []
	for col in cols:
		for row in rows:
			# 站立格自身必须为空（排除地面填充层内部的幽灵节点）。
			if grid.has(Vector2i(col, row)):
				continue
			var below = grid.get(Vector2i(col, row + 1))
			if below == null:
				continue
			# 地面 = 实体块或单向平台顶面。
			if below != RoomLayouts.KIND_SOLID and below != RoomLayouts.KIND_PLATFORM:
				continue
			for sub in SUB:
				var subcol := col * SUB + sub
				var subrow := row * SUB - 1
				# 头顶净空：上方 HEADROOM 子格不能是实体（单向平台可穿过）。
				var blocked := false
				for up in HEADROOM:
					var above = grid.get(Vector2i(col, row - (up / SUB) - 1))
					if above != null and above == RoomLayouts.KIND_SOLID:
						blocked = true
						break
				if not blocked:
					nodes.append(Vector2i(subcol, subrow))
	return nodes


## BFS 可达集合（节点 = Vector2i 子格坐标）。
static func _bfs(nodes: Array[Vector2i], start: Vector2i) -> Dictionary:
	var node_set := {}
	for node in nodes:
		node_set[node] = true
	var reached := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		for next: Vector2i in _neighbors(current, nodes, node_set):
			if not reached.has(next):
				reached[next] = true
				queue.append(next)
	return reached


## 从 current 出发按步/跳/落规则可达的节点。
static func _neighbors(current: Vector2i, nodes: Array[Vector2i], node_set: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for node in nodes:
		if node == current:
			continue
		var dx := absi(node.x - current.x)
		var dy := current.y - node.y  # >0 = 目标更高（子格 y 向下）。
		if dx == 1 and dy == 0:
			result.append(node)  # 平地步。
		elif dy >= 0:
			# 跳跃爬升（tile 换算）。
			var dx_tiles := dx / float(SUB)
			var up_tiles := dy / float(SUB)
			var ok := up_tiles <= float(JUMP_UP_ONLY)
			if dx_tiles <= float(JUMP_NEAR_H):
				ok = ok and up_tiles <= float(JUMP_NEAR_UP)
			elif dx_tiles <= float(JUMP_FAR_H):
				ok = ok and up_tiles <= float(JUMP_FAR_UP)
			else:
				ok = false
			if ok:
				result.append(node)
		else:
			# 下落（dy < 0 = 目标更低）：水平 ≤3 tile 的邻列落点。
			var fall_h := -dy / float(SUB)
			var dx_tiles := dx / float(SUB)
			if dx_tiles <= float(FALL_H) and dx > 0:
				result.append(node)
	return result


# --- 刷怪点可达校验（修改单 2026-12-14 C / v0.66）----------------------------

## 以「平地步行 + 走落（无跳）」BFS 校验每个 melee_ok 点都能走到玩家区：
## 出发点 = melee_points（marker 脚底 tile）；目标 = 任一 ground 打点或入口踏脚 tile。
## melee_points / goal_tiles 内部统一归一化为站立支撑格。敌人不会跳，
## 走落 = 向下扫首个支撑面（单向平台同样承接落点，与运行时物理一致）。
## 返回 {ok: bool, failures: Array[Dictionary]}，failure = {point: Vector2i, reason: String}。
static func verify_spawns(grid: Dictionary, cols: int, rows: int,
		melee_points: Array[Vector2i], goal_tiles: Array[Vector2i]) -> Dictionary:
	var failures: Array[Dictionary] = []
	if melee_points.is_empty():
		return {"ok": true, "failures": failures}
	var goals := {}
	for tile: Vector2i in goal_tiles:
		var stand := _standing_tile(grid, tile)
		if stand.x >= 0:
			goals[stand] = true
	if goals.is_empty():
		for point: Vector2i in melee_points:
			failures.append({"point": point, "reason": "无可用目标 tile"})
		return {"ok": false, "failures": failures}
	for point: Vector2i in melee_points:
		var start := _standing_tile(grid, point)
		if start.x < 0:
			failures.append({"point": point, "reason": "起点无支撑"})
		elif not _walk_fall_reachable(grid, cols, rows, start, goals):
			failures.append({"point": point, "reason": "步行+走落不可达目标"})
	return {"ok": failures.is_empty(), "failures": failures}


## tile → 站立支撑格：自身有支撑用自身（marker 口径）；否则取下一行（脚位 tile 口径）。
static func _standing_tile(grid: Dictionary, tile: Vector2i) -> Vector2i:
	if _is_support(grid, tile):
		return tile
	var below := Vector2i(tile.x, tile.y + 1)
	if _is_support(grid, below):
		return below
	return Vector2i(-1, -1)


## 支撑面：实体块或单向平台顶面（敌人站立 / 落地均承接）。
static func _is_support(grid: Dictionary, cell: Vector2i) -> bool:
	var kind: Variant = grid.get(cell)
	return kind == RoomLayouts.KIND_SOLID or kind == RoomLayouts.KIND_PLATFORM


## 身体两格（支撑行上方 2 tile ≈ 猎犬 56px 高）不得被实体阻挡；平台不算阻挡。
static func _body_clear(grid: Dictionary, col: int, support_row: int) -> bool:
	for up in 2:
		if grid.get(Vector2i(col, support_row - 1 - up)) == RoomLayouts.KIND_SOLID:
			return false
	return true


## 步行 + 走落 BFS：从 start 可达集合是否命中任一 goal。
static func _walk_fall_reachable(grid: Dictionary, cols: int, rows: int,
		start: Vector2i, goals: Dictionary) -> bool:
	var reached := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		if goals.has(current):
			return true
		for dc: int in [-1, 1]:
			var col := current.x + dc
			if col < 0 or col >= cols:
				continue
			# 身体格被实体挡住 → 该列此高度不可通行（墙 / 台壁）。
			if not _body_clear(grid, col, current.y):
				continue
			if _is_support(grid, Vector2i(col, current.y)):
				# 平地步：同高度支撑面延伸。
				var step := Vector2i(col, current.y)
				if not reached.has(step):
					reached[step] = true
					queue.append(step)
				continue
			# 走落：脚下无支撑，向下扫首个支撑面落点（身体格也须合法，防落进 1 宽缝被夹）。
			var row := current.y + 1
			while row < rows and not _is_support(grid, Vector2i(col, row)):
				row += 1
			if row < rows and _body_clear(grid, col, row):
				var landed := Vector2i(col, row)
				if not reached.has(landed):
					reached[landed] = true
					queue.append(landed)
	return false
