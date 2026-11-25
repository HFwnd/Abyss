# 节点地图上的单个房间节点。
class_name RunMapNode
extends RefCounted

enum Type {
	COMBAT,
	ELITE,
	EVENT,
	SHOP,
	TREASURE,
	BOSS,
}

var id := 0
var column := 0
var type := Type.COMBAT
## 指向下一列节点的 id 列表；Boss 为空。
var next: Array[int] = []


func _init(p_id := 0, p_column := 0, p_type := Type.COMBAT) -> void:
	id = p_id
	column = p_column
	type = p_type


func out_degree() -> int:
	return next.size()
