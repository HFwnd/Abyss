# 房间模板抽取池（M1 §A2，《设计文档》§7.3–7.5，《房间模板玩法层定义 v1》§4）。
# 纯逻辑、无场景依赖；模板数据取自《游戏数据表.xlsx》「房间模板」，
# 尺寸概率取自「关卡结构」。策划确认（2026-12-01）：
#   - 抽取按「玩家实际走的路径」逐房进行，反重复状态记在路径上；
#   - 「敌人组」按档位 S/M/T/L 分组（M1 全 hound，组内构成见 §7.4）；
#   - 档位池抽空时放宽「同敌人组 ≤3」，「同模板 ≤2」保持硬约束。
# 固定房（事件/宝藏 S-03、商店 SHOP-01、Boss BOSS-01）不参与随机与上限（§7.5）。
# 定义 §4 反重复三约束与兜底链：
#   ① 最近 5 房同模板降权 ×0.2（可放宽）② 同幕同模板 ≤2（硬，保底例外）
#   ③ 同幕同敌人组 ≤3（按组 id 计数，可放宽）；
#   兜底链 = 正常抽取 → 放宽①③ 重抽 → S-01 保底，全程 push_warning 日志。
class_name RoomTemplatePool
extends RefCounted

enum Tier { S, M, T, L }

const RECENT_WINDOW := 5
const RECENT_WEIGHT := 0.2
const MAX_TEMPLATE_PER_ACT := 2
const MAX_GROUP_PER_ACT := 3
## 保底模板（定义 §4 兜底链最后一环）。
const FALLBACK_ID := &"S-01"

## 模板表：档位 / 抽取权重 / 刷新点数（「房间模板」工作表）。
const TEMPLATES := {
	&"S-01": {"tier": Tier.S, "weight": 1.0, "spawn_points": 3},
	&"S-02": {"tier": Tier.S, "weight": 1.0, "spawn_points": 4},
	&"S-03": {"tier": Tier.S, "weight": 0.8, "spawn_points": 3},
	&"M-01": {"tier": Tier.M, "weight": 1.0, "spawn_points": 6},
	&"M-02": {"tier": Tier.M, "weight": 1.0, "spawn_points": 7},
	&"M-03": {"tier": Tier.M, "weight": 0.8, "spawn_points": 6},
	&"T-01": {"tier": Tier.T, "weight": 1.0, "spawn_points": 4},
	&"T-02": {"tier": Tier.T, "weight": 0.8, "spawn_points": 5},
	&"L-01": {"tier": Tier.L, "weight": 1.0, "spawn_points": 10},
	&"L-02": {"tier": Tier.L, "weight": 0.8, "spawn_points": 12},
	&"SHOP-01": {"tier": Tier.S, "weight": 0.0, "spawn_points": 0},
	&"BOSS-01": {"tier": Tier.L, "weight": 0.0, "spawn_points": 1},
}

const COMBAT_IDS: Array[StringName] = [
	&"S-01", &"S-02", &"M-01", &"M-02", &"M-03", &"T-01", &"T-02",
]
const ELITE_IDS: Array[StringName] = [&"L-01", &"L-02"]

## 固定映射（§7.3：商店 / Boss 为固定手工房，不参与随机；事件 / 宝藏唯一模板 S-03）。
const FIXED_IDS := {
	RunMapNode.Type.EVENT: &"S-03",
	RunMapNode.Type.TREASURE: &"S-03",
	RunMapNode.Type.SHOP: &"SHOP-01",
	RunMapNode.Type.BOSS: &"BOSS-01",
}

## 战斗房尺寸概率（「关卡结构」备注；同幕各列相同）。
const SIZE_PROBABILITIES := [
	{Tier.S: 0.6, Tier.M: 0.4},
	{Tier.S: 0.2, Tier.M: 0.7, Tier.T: 0.1},
	{Tier.M: 0.7, Tier.T: 0.3},
]

var act_index := 0
## 最近 RECENT_WINDOW 个模板 id（含固定房；跨幕保留）。
var _recent: Array[StringName] = []
## 当前幕内各模板已用次数。
var _template_counts := {}
## 当前幕内各档位（敌人组）已用次数。
var _group_counts := {}
## 当前幕内各敌人组 id 已用次数（定义 §4 约束③，按组 id 计数）。
var _enemy_group_counts := {}
## 放宽标志（定义 §4 兜底链）：true 时忽略「最近 5 降权」与「同敌人组 ≤3」。
var relaxed_recent := false
var relaxed_group_limit := false


func _init(p_act_index := 0) -> void:
	act_index = p_act_index


## 幕切换时调用：清空幕内计数与放宽标志；「最近 5 个模板」跨幕保留（§7.5 未限定幕内）。
func reset_act(p_act_index: int) -> void:
	act_index = p_act_index
	_template_counts.clear()
	_group_counts.clear()
	_enemy_group_counts.clear()
	relaxed_recent = false
	relaxed_group_limit = false


## 兜底链中间环节：放宽约束①③（同模板 ≤2 仍硬），记日志。
func relax(reason: String) -> void:
	relaxed_recent = true
	relaxed_group_limit = true
	push_warning("RoomTemplatePool: 放宽反重复约束①③（%s）" % reason)


## 敌人组 id 是否可用（同幕 ≤3；放宽标志开启时无条件可用）。
func can_use_group(group_id: StringName) -> bool:
	if relaxed_group_limit:
		return true
	return enemy_group_usage(group_id) < MAX_GROUP_PER_ACT


func enemy_group_usage(group_id: StringName) -> int:
	return int(_enemy_group_counts.get(group_id, 0))


## 房间生成侧滚动敌人组后回记计数（滚动时须先 can_use_group 检查）。
func record_group(group_id: StringName) -> void:
	_enemy_group_counts[group_id] = enemy_group_usage(group_id) + 1


func template_count(id: StringName) -> int:
	return int(_template_counts.get(id, 0))


func group_count(tier: int) -> int:
	return int(_group_counts.get(tier, 0))


func recent_templates() -> Array[StringName]:
	return _recent.duplicate()


## 抽取一个房间的模板 id。node_type 取 RunMapNode.Type；失败返回空 StringName。
func pick(node_type: int, rng: RandomNumberGenerator) -> StringName:
	match node_type:
		RunMapNode.Type.COMBAT:
			var tier := _draw_tier(rng)
			var ids := _tier_candidates(COMBAT_IDS, tier)
			if ids.is_empty():
				# 档位池抽空（策划确认的放宽点）：敌人组上限让位，模板上限仍硬。
				ids = _available_candidates(COMBAT_IDS)
			if ids.is_empty():
				push_error("RoomTemplatePool: 战斗模板池耗尽（act %d）" % (act_index + 1))
				return &""
			return _pick_random(ids, rng)
		RunMapNode.Type.ELITE:
			var ids := _available_candidates(ELITE_IDS)
			if ids.is_empty():
				push_error("RoomTemplatePool: 精英模板池耗尽（act %d）" % (act_index + 1))
				return &""
			return _pick_random(ids, rng)
		_:
			var fixed: StringName = FIXED_IDS.get(node_type, &"")
			if fixed == &"":
				push_error("RoomTemplatePool: 未知节点类型 %d" % node_type)
				return &""
			# 固定房只记录历史，不参与随机与上限（§7.5）。
			_record(fixed)
			return fixed


func _draw_tier(rng: RandomNumberGenerator) -> int:
	var probabilities: Dictionary = SIZE_PROBABILITIES[act_index]
	var roll := rng.randf()
	var acc := 0.0
	for tier: int in probabilities:
		acc += float(probabilities[tier])
		if roll < acc:
			return tier
	return int(probabilities.keys()[-1])


## 某档位下未触及「同模板 ≤2」的候选。
func _tier_candidates(pool: Array[StringName], tier: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in pool:
		if int(TEMPLATES[id].tier) == tier and template_count(id) < MAX_TEMPLATE_PER_ACT:
			ids.append(id)
	return ids


func _available_candidates(pool: Array[StringName]) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in pool:
		if template_count(id) < MAX_TEMPLATE_PER_ACT:
			ids.append(id)
	return ids


func _pick_random(ids: Array[StringName], rng: RandomNumberGenerator) -> StringName:
	var id := _weighted_pick(ids, rng)
	_record(id)
	_group_counts[TEMPLATES[id].tier] = group_count(TEMPLATES[id].tier) + 1
	return id


## 权重抽取：最近 RECENT_WINDOW 个模板权重 × RECENT_WEIGHT（§7.5）。
func _weighted_pick(ids: Array[StringName], rng: RandomNumberGenerator) -> StringName:
	var total := 0.0
	for id in ids:
		total += _effective_weight(id)
	var roll := rng.randf() * total
	var acc := 0.0
	for id in ids:
		acc += _effective_weight(id)
		if roll < acc:
			return id
	return ids[ids.size() - 1]


func _effective_weight(id: StringName) -> float:
	var weight: float = TEMPLATES[id].weight
	if not relaxed_recent and _recent.has(id):
		weight *= RECENT_WEIGHT
	return weight


## 兜底链完整入口（定义 §4）：正常抽取 → 放宽①③ 重抽 → S-01 保底。
## 返回 {id: StringName, relaxed: bool, reason: String}，id 空表示理论不可达的全面耗尽。
func pick_combat_with_fallback(rng: RandomNumberGenerator) -> Dictionary:
	# 第一轮：全部约束生效。
	var id := pick(RunMapNode.Type.COMBAT, rng)
	if id != &"":
		return {"id": id, "relaxed": false, "reason": ""}
	# 第二轮：放宽「最近 5 降权」与「同敌人组 ≤3」（同模板 ≤2 仍硬）。
	relax("战斗模板档位池抽空")
	id = pick(RunMapNode.Type.COMBAT, rng)
	if id != &"":
		return {"id": id, "relaxed": true, "reason": "放宽档位约束后抽取"}
	# 第三轮：S-01 保底（突破同模板 ≤2）。
	push_warning("RoomTemplatePool: 触发 S-01 保底（同模板上限也让位）")
	_record(FALLBACK_ID)
	_group_counts[Tier.S] = group_count(Tier.S) + 1
	return {"id": FALLBACK_ID, "relaxed": true, "reason": "S-01 保底"}


func _record(id: StringName) -> void:
	_recent.append(id)
	while _recent.size() > RECENT_WINDOW:
		_recent.pop_front()
	_template_counts[id] = template_count(id) + 1
