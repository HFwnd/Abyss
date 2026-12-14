# 节点地图组件（《设计文档》§14.9）：选路（可确认）与查看（只读）两种模式。
# 节点 64 × 64、列距 160、行距 110、连线 4px；状态全部「颜色 + 文字」双表达。
class_name MapView
extends Control

enum Mode { ROUTE, VIEW }

const NODE_SIZE := 64.0
const COL_SPACING := 160.0
const ROW_SPACING := 110.0
const LINE_WIDTH := 4.0
const AREA_SIZE := Vector2(1600, 760)

## 节点类型配色（占位：数据表未定义类型色，随美术 B2 图标到位后替换）。
const TYPE_COLORS := {
	RunMapNode.Type.COMBAT: Color(0.55, 0.30, 0.26),
	RunMapNode.Type.ELITE: Color(0.42, 0.30, 0.55),
	RunMapNode.Type.EVENT: Color(0.26, 0.38, 0.55),
	RunMapNode.Type.SHOP: Color(0.55, 0.48, 0.26),
	RunMapNode.Type.TREASURE: Color(0.50, 0.45, 0.30),
	RunMapNode.Type.BOSS: Color(0.62, 0.22, 0.18),
}
const TYPE_NAMES := {
	RunMapNode.Type.COMBAT: "战斗",
	RunMapNode.Type.ELITE: "精英",
	RunMapNode.Type.EVENT: "事件",
	RunMapNode.Type.SHOP: "商店",
	RunMapNode.Type.TREASURE: "宝藏",
	RunMapNode.Type.BOSS: "Boss",
}
const TYPE_GLYPHS := {
	RunMapNode.Type.COMBAT: "战",
	RunMapNode.Type.ELITE: "精",
	RunMapNode.Type.EVENT: "事",
	RunMapNode.Type.SHOP: "商",
	RunMapNode.Type.TREASURE: "宝",
	RunMapNode.Type.BOSS: "BOSS",
}

const COLOR_VISITED := Color(0.96, 0.92, 0.82)          # 已走：亮米黄
const COLOR_CANDIDATE := Color(0.96, 0.92, 0.82)        # 可选出边：米黄常亮
const COLOR_DIM_EDGE := Color(0.45, 0.45, 0.45, 0.35)   # 未走连线
const COLOR_UNREACHABLE := Color(0.4, 0.4, 0.4, 0.4)    # 不可达 40% 暗

signal route_confirmed(node_id: int)
signal close_requested()  # VIEW 模式按 Esc / M

var mode := Mode.VIEW
var graph: RunMapGraph
var current_id := -1
var visited_path: Array[int] = []
## 图区尺寸：查看 1800 × 820 / 选路 1600 × 760（《设计文档》§14.9）。
var area_size := AREA_SIZE
var _candidates: Array[int] = []
var _candidate_index := 0
var _pulse_time := 0.0
var _font: Font


## 选路 overlay 用默认尺寸；地图查看界面切换为 1800 × 820。
func set_area_size(size: Vector2) -> void:
	area_size = size
	custom_minimum_size = size
	queue_redraw()


## route 模式传 act 名与列进度由 draw 使用 RunManager 数据；此方法做基础装配。
func setup(p_graph: RunMapGraph, p_mode: int, p_current_id: int, p_visited: Array[int]) -> void:
	graph = p_graph
	mode = p_mode
	current_id = p_current_id
	visited_path = p_visited.duplicate()
	if mode == Mode.ROUTE and graph != null:
		var node := graph.get_node_data(current_id)
		if node != null:
			_candidates = node.next.duplicate()
			_candidate_index = 0
	else:
		# 查看模式：无候选、无焦点。
		_candidates.clear()
		_candidate_index = 0
	queue_redraw()


func candidate_ids() -> Array[int]:
	return _candidates.duplicate()


func focused_candidate() -> int:
	if _candidate_index < _candidates.size():
		return _candidates[_candidate_index]
	return -1


func _ready() -> void:
	custom_minimum_size = area_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_process(mode == Mode.ROUTE)


func _process(_delta: float) -> void:
	# 脉冲用真实时间：time_scale = 0 时地图动画不停（§14.4 地图界面要求）。
	_pulse_time = float(Time.get_ticks_msec() % 1000) / 1000.0
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if mode != Mode.ROUTE or _candidates.is_empty():
		return
	var moved := 0
	if event.is_action_pressed(&"ui_up"):
		moved = -1
	elif event.is_action_pressed(&"ui_down"):
		moved = 1
	elif event is InputEventKey and event.pressed and not event.echo:
		# WASD 导航（v0.66 A）：显式判物理键，不复用 jump/down 动作（语义会漂移）。
		match event.physical_keycode:
			KEY_W, KEY_A:
				moved = -1
			KEY_S, KEY_D:
				moved = 1
	if moved != 0:
		get_viewport().set_input_as_handled()
		_candidate_index = clampi(_candidate_index + moved, 0, _candidates.size() - 1)
		queue_redraw()
		return
	# 确认（v0.66 A）：map_confirm = 回车 / 小键盘回车 / 手柄 A；interact(E) 与空格不再触发。
	if event.is_action_pressed(&"map_confirm"):
		get_viewport().set_input_as_handled()
		route_confirmed.emit(_candidates[_candidate_index])


func _node_position(node: RunMapNode) -> Vector2:
	var column_nodes: Array = graph.nodes_in_column(node.column)
	var row := column_nodes.find(node.id)
	var total_width := (graph.column_count() - 1) * COL_SPACING + NODE_SIZE
	var x := (area_size.x - total_width) * 0.5 + node.column * COL_SPACING
	var column_height := (column_nodes.size() - 1) * ROW_SPACING + NODE_SIZE
	var y := (area_size.y - column_height) * 0.5 + row * ROW_SPACING
	return Vector2(x, y)


func _on_visited_path(from_id: int, to_id: int) -> bool:
	for i in range(visited_path.size() - 1):
		if visited_path[i] == from_id and visited_path[i + 1] == to_id:
			return true
	return false


func _is_reachable(id: int) -> bool:
	# 已走路径上的或当前可选出的节点视为可达；其余按当前节点出边两跳内粗判。
	if visited_path.has(id) or id == current_id:
		return true
	var node := graph.get_node_data(current_id)
	if node != null and node.next.has(id):
		return true
	return false


func _draw() -> void:
	if graph == null:
		return
	_draw_progress()
	_draw_legend()

	var nodes_to_draw := {}
	for id in graph.nodes:
		nodes_to_draw[id] = graph.get_node_data(id)

	# 连线。
	for id in nodes_to_draw:
		var node: RunMapNode = nodes_to_draw[id]
		var from := _node_position(node) + Vector2(NODE_SIZE, NODE_SIZE) * 0.5
		for next_id in node.next:
			var next_node: RunMapNode = nodes_to_draw[next_id]
			var to := _node_position(next_node) + Vector2(NODE_SIZE, NODE_SIZE) * 0.5
			var color := COLOR_DIM_EDGE
			if _on_visited_path(id, next_id):
				color = COLOR_VISITED
			elif mode == Mode.ROUTE and id == current_id:
				color = COLOR_DIM_EDGE
			draw_line(from, to, color, LINE_WIDTH)

	# 节点。
	for id in nodes_to_draw:
		var node: RunMapNode = nodes_to_draw[id]
		_draw_node(node)

	# 选路焦点环。
	if mode == Mode.ROUTE and not _candidates.is_empty():
		var focus_node := graph.get_node_data(_candidates[_candidate_index])
		if focus_node != null:
			var pos := _node_position(focus_node)
			var center := pos + Vector2(NODE_SIZE, NODE_SIZE) * 0.5
			draw_arc(center, NODE_SIZE * 0.62, 0, TAU, 40, COLOR_VISITED, 3.0)
			draw_string_outline(_font, center + Vector2(-56, NODE_SIZE * 0.62 + 22), "回车 确认",
				HORIZONTAL_ALIGNMENT_CENTER, 96, UITheme.SIZE_NOTE, 3)


func _draw_node(node: RunMapNode) -> void:
	var pos := _node_position(node)
	var rect := Rect2(pos, Vector2(NODE_SIZE, NODE_SIZE))
	var color: Color = TYPE_COLORS.get(node.type, UITheme.BORDER)
	var is_current := node.id == current_id
	var is_visited := visited_path.has(node.id)
	var is_candidate := _candidates.has(node.id) and mode == Mode.ROUTE
	var reachable := _is_reachable(node.id)

	var dim := COLOR_UNREACHABLE.a
	if reachable or is_current:
		dim = 1.0
	elif mode == Mode.ROUTE and (is_candidate or is_visited):
		dim = 1.0

	var node_center := rect.position + rect.size * 0.5
	var fill_rect := rect
	if is_current:
		# 当前节点：白色 1.2 倍脉冲（1.0 s 周期）。
		var pulse := 1.15 + 0.08 * sin(_pulse_time * TAU)
		var pulsed_size := NODE_SIZE * pulse
		fill_rect.position = node_center - Vector2(pulsed_size, pulsed_size) * 0.5
		fill_rect.size = Vector2(pulsed_size, pulsed_size)

	var fill_color := color * Color(1, 1, 1, dim)
	if is_current:
		fill_color = Color(0.85, 0.85, 0.85, 1.0)
	draw_rect(fill_rect, fill_color)

	# 边框：候选 = 米黄常亮；当前 = 白；已走 = 米黄；其余灰。
	var border_color := UITheme.BORDER
	if is_candidate:
		border_color = COLOR_CANDIDATE
	elif is_current:
		border_color = Color.WHITE
	elif is_visited:
		border_color = Color(COLOR_VISITED.r, COLOR_VISITED.g, COLOR_VISITED.b, 0.8)
	draw_rect(rect, border_color * Color(1, 1, 1, dim), false, 2.0)

	# 类型文字（禁止纯颜色表达）。
	var text: String = TYPE_GLYPHS.get(node.type, "?")
	var text_color := UITheme.TEXT * Color(1, 1, 1, maxf(dim, 0.6))
	var font_size := UITheme.SIZE_H2 if node.type != RunMapNode.Type.BOSS else 18
	var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var text_pos := node_center - text_size * 0.5 + Vector2(0, font_size * 0.35)
	draw_string_outline(_font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0))
	draw_string(_font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)


func _draw_progress() -> void:
	var act_label := "Act %d" % (graph.act_index + 1)
	if current_id >= 0:
		var node := graph.get_node_data(current_id)
		if node != null:
			act_label = "Act %d · 第 %d / %d 列" % [graph.act_index + 1, node.column + 1, graph.column_count()]
	draw_string_outline(_font, Vector2(24, 0), act_label, HORIZONTAL_ALIGNMENT_LEFT, -1,
		UITheme.SIZE_BODY, 3, Color(0, 0, 0))
	draw_string(_font, Vector2(24, 0), act_label, HORIZONTAL_ALIGNMENT_LEFT, -1,
		UITheme.SIZE_BODY, UITheme.TEXT)
	if mode == Mode.VIEW:
		var hint := "M / Esc 关闭"
		draw_string_outline(_font, Vector2(area_size.x - 140, 0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1,
			UITheme.SIZE_NOTE, 3, Color(0, 0, 0))
		draw_string(_font, Vector2(area_size.x - 140, 0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1,
			UITheme.SIZE_NOTE, UITheme.TEXT_DIM)


func _draw_legend() -> void:
	var types := [RunMapNode.Type.COMBAT, RunMapNode.Type.ELITE, RunMapNode.Type.EVENT,
		RunMapNode.Type.SHOP, RunMapNode.Type.TREASURE, RunMapNode.Type.BOSS]
	var origin := Vector2(area_size.x - 220, area_size.y - 110)
	for i in types.size():
		var column := i / 3
		var row := i % 3
		var pos := origin + Vector2(column * 110, row * 34)
		var color: Color = TYPE_COLORS.get(types[i], UITheme.BORDER)
		draw_rect(Rect2(pos, Vector2(16, 16)), color)
		draw_rect(Rect2(pos, Vector2(16, 16)), UITheme.BORDER, false, 1.0)
		var name: String = TYPE_NAMES.get(types[i], "")
		draw_string_outline(_font, pos + Vector2(22, 14), name, HORIZONTAL_ALIGNMENT_LEFT, -1,
			UITheme.SIZE_NOTE, 3, Color(0, 0, 0))
		draw_string(_font, pos + Vector2(22, 14), name, HORIZONTAL_ALIGNMENT_LEFT, -1,
			UITheme.SIZE_NOTE, UITheme.TEXT)
