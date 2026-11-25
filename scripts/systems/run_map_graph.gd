# 一幕的节点地图数据：列结构、节点与有向边。
class_name RunMapGraph
extends RefCounted

## 0 = Act1，1 = Act2，2 = Act3。
var act_index := 0
var seed_value := 0
var start_id := -1
var boss_id := -1
## int -> RunMapNode
var nodes: Dictionary = {}
## Array[Array[int]]，每列包含的节点 id。
var columns: Array = []
## 每列的列类型（RunMapNode.Type 的 COMBAT / ELITE / EVENT / SHOP）。
var column_types: Array[int] = []


func get_node_data(id: int) -> RunMapNode:
	return nodes.get(id)


func column_count() -> int:
	return columns.size()


func nodes_in_column(index: int) -> Array:
	if index < 0 or index >= columns.size():
		return []
	return columns[index]
