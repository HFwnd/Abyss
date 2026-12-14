# 敌人战斗数据库：加载 data/enemies/ 下的 JSON（招式帧表 / 投射物 / 敌人组），
# 提供 get_move / get_moves / get_projectile / get_group 等查询。数值一律来自 JSON，不在脚本内硬编码。
extends Node

const MOVES_PATH := "res://data/enemies/enemy_moves.json"
const PROJECTILES_PATH := "res://data/enemies/enemy_projectiles.json"
const GROUPS_PATH := "res://data/enemies/enemy_groups.json"

## StringName(招式 id) -> EnemyMoveData
var _moves := {}
## enemy_id("EM01") -> Array[EnemyMoveData]
var _moves_by_enemy := {}
## StringName(投射物 id) -> Dictionary
var _projectiles := {}
## StringName(组 id) -> Dictionary
var _groups := {}
## 精英词缀（「精英词缀」工作表）：name -> 效果说明。
const ELITE_AFFIXES := {
	&"狂暴": "攻速 +40%，移速 +20%",
	&"磐石": "生命 +80%，韧性 +100%",
	&"分裂": "死亡后分裂为 2 个小型体",
	&"荆棘": "近战接触反伤 15%",
	&"瞬影": "每 5 秒短距瞬移",
}


func _ready() -> void:
	_load_moves()
	_load_projectiles()
	_load_groups()


func _load_moves() -> void:
	var data := _read_json(MOVES_PATH)
	for row: Dictionary in data.get("moves", []):
		var move := EnemyMoveData.from_dict(row)
		_moves[StringName(move.id)] = move
		if not _moves_by_enemy.has(move.enemy_id):
			_moves_by_enemy[move.enemy_id] = []
		(_moves_by_enemy[move.enemy_id] as Array).append(move)


func _load_projectiles() -> void:
	var data := _read_json(PROJECTILES_PATH)
	for row: Dictionary in data.get("projectiles", []):
		_projectiles[StringName(row.get("id", ""))] = row


func _load_groups() -> void:
	var data := _read_json(GROUPS_PATH)
	for row: Dictionary in data.get("groups", []):
		_groups[StringName(row.get("id", ""))] = row


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("EnemyDataLibrary: 找不到数据文件 %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("EnemyDataLibrary: 无法打开 %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed == null or not parsed is Dictionary:
		push_error("EnemyDataLibrary: JSON 解析失败 %s" % path)
		return {}
	return parsed


# --- 查询接口 ---------------------------------------------------------------

func get_move(id: StringName) -> EnemyMoveData:
	return _moves.get(id)


func get_moves(enemy_id: StringName) -> Array[EnemyMoveData]:
	var result: Array[EnemyMoveData] = []
	for move: EnemyMoveData in _moves_by_enemy.get(String(enemy_id), []):
		result.append(move)
	return result


## 投射物原始行（speed / width / height / lifetime / pierce / homing 等）。
func get_projectile(id: StringName) -> Dictionary:
	return _projectiles.get(id, {})


func get_group(id: StringName) -> Dictionary:
	return _groups.get(id, {})


func get_group_ids() -> Array:
	return _groups.keys()


## 按幕 + 模板档加权随机选组；tier 传 "S" / "M" / "T" / "L"。
func roll_group(act_index: int, tier: String, rng: RandomNumberGenerator) -> Dictionary:
	var act_name := "Act%d" % (act_index + 1)
	var pool: Array[Dictionary] = []
	var total_weight := 0.0
	for group: Dictionary in _groups.values():
		if group.get("act") == act_name and group.get("tier") == tier:
			pool.append(group)
			total_weight += float(group.get("weight", 1.0))
	if pool.is_empty():
		return {}
	var roll := rng.randf() * total_weight
	var acc := 0.0
	for group in pool:
		acc += float(group.get("weight", 1.0))
		if roll < acc:
			return group
	return pool[pool.size() - 1]


## 精英随机 1 条词缀（单精英最多 2 条，同一词缀不重复；M1 先随机 1 条）。
func roll_elite_affix(rng: RandomNumberGenerator) -> StringName:
	var names := ELITE_AFFIXES.keys()
	return names[rng.randi_range(0, names.size() - 1)]
