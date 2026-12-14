# M1 房间波次规划器（《房间模板玩法层定义 v1》§5–§6）。
# 纯逻辑、无场景依赖：敌人组展开（幕系数/封顶）与刷新点分配（点位类型匹配）。
# 幕系数（§5）：Act1 ×1.0 / Act2 ×1.3 / Act3 ×1.6，乘算向上取整，总数封顶模板刷新点数。
# 封顶裁剪顺序定义未指定：采用「等比缩减（保底 ≥1）→ 仍超按基数从小到大裁」，
# 每次裁剪产出日志行供策划复盘（收尾文档偏差点已注明）。
class_name RoomWavePlanner
extends RefCounted

## 幕系数（索引 = act_index）。
const ACT_COEFFICIENTS := [1.0, 1.3, 1.6]
## 精英数值占位（任务单备注：对齐「精英词缀」表前先这么用）。
const ELITE_HP_MULT := 2.2
const ELITE_DAMAGE_MULT := 1.5
const ELITE_SCALE_MULT := 1.25
## 次波防脸刷：激活时与玩家最小距离（§6）。
const MIN_NEXT_WAVE_DISTANCE := 200.0
## 次波登场提示时长（§6：一眼可知有新怪）。
const WAVE_ENTRANCE_FLASH := 0.5
## L 档精英登场演出时长（§6：期间玩家可动、精英无敌不索敌）。
const ELITE_INTRO_DURATION := 0.8
## 波间隔随机范围（§6：1.0–2.0s）。
const WAVE_GAP_MIN := 1.0
const WAVE_GAP_MAX := 2.0

## 模板档位（与 RoomTemplatePool.Tier 对齐；此处用字面量避免反向依赖）。
const TIER_T := 2


## 敌人组原型 → 点位偏好（§5 点位类型匹配表）。
static func archetype_of(enemy_id: StringName) -> StringName:
	match enemy_id:
		&"EM02":
			return &"ranged"
		&"EM03":
			return &"flying"
		&"EM06":
			return &"summon"
		_:
			# EM01/04/05：近战/冲锋/自爆 → 地面层点位。
			return &"melee"


## 敌人组展开：返回逐波成员数组 Array[Array[{enemy_id, elite, count}]]。
## act_index 决定幕系数；spawn_cap = 模板刷新点数（每波总数封顶）。
## logs 非空时收集裁剪日志行。
static func expand_group(group: Dictionary, act_index: int, spawn_cap: int,
		logs: Array[String] = []) -> Array:
	var coefficient: float = ACT_COEFFICIENTS[clampi(act_index, 0, ACT_COEFFICIENTS.size() - 1)]
	var waves: Array = []
	for wave: Array in group.get("waves", []):
		var expanded: Array = []
		var total := 0
		for member: Dictionary in wave:
			var base := int(member.get("count", 1))
			# 乘算向上取整（§5）。
			var count := maxi(int(ceilf(base * coefficient)), 1)
			expanded.append({
				"enemy_id": StringName(member.get("enemy_id", "EM01")),
				"elite": bool(member.get("elite", false)),
				"count": count,
				"base": base,
			})
			total += count
		if total > spawn_cap:
			expanded = _trim_to_cap(expanded, total, spawn_cap,
				String(group.get("id", "?")), logs)
		waves.append(expanded)
	return waves


## 封顶裁剪：等比缩减（每成员保底 1）→ 仍超按基数从小到大裁 → 不足按基数从大到小补。
static func _trim_to_cap(members: Array, total: int, cap: int,
		group_id: String, logs: Array[String]) -> Array:
	logs.append("WavePlanner: 组 %s 波次总数 %d > 刷新点 %d，等比裁剪" % [group_id, total, cap])
	var scale := float(cap) / float(total)
	var result: Array = []
	var used := 0
	for member: Dictionary in members:
		var count := clampi(int(floorf(member.count * scale)), 1, member.count)
		result.append({
			"enemy_id": member.enemy_id,
			"elite": member.elite,
			"count": count,
			"base": member.base,
		})
		used += count
	# 仍超（小 cap 场景）：基数小的成员先裁到 1。
	var order_by_base := _order_indices(result, func(a: Dictionary, b: Dictionary) -> bool:
		return a.base < b.base)
	for index in order_by_base:
		if used <= cap:
			break
		var member: Dictionary = result[index]
		var cut := mini(member.count - 1, used - cap)
		member.count -= cut
		used -= cut
	# 不足（floor 舍入）：基数大的成员优先补回到向上取整值。
	var order_by_count := _order_indices(result, func(a: Dictionary, b: Dictionary) -> bool:
		return a.count > b.count)
	var progress := true
	while used < cap and progress:
		progress = false
		for index in order_by_count:
			if used >= cap:
				break
			var member: Dictionary = result[index]
			var original := int(ceilf(member.base * scale))
			if member.count < original:
				member.count += 1
				used += 1
				progress = true
	return result


static func _order_indices(members: Array, less: Callable) -> Array[int]:
	var indices: Array[int] = []
	for i in members.size():
		indices.append(i)
	indices.sort_custom(func(a: int, b: int) -> bool:
		return less.call(members[a], members[b]))
	return indices


## 波次成员 → 刷新点分配（§5：不重复取样，1 点 1 怪）。
## markers: Array[Dictionary]（RoomLayouts 打点，精英登场位以 kind=&"far" 附在末尾）；
## entry_col 用于「地面远端」与「最远端」判定；template_tier 用 Tier 字面量（T=2 时启用分层）。
## 返回 [{marker_index, enemy_id, elite}]。
static func allocate_wave(members: Array, markers: Array, entry_col: int,
		rng: RandomNumberGenerator, template_tier: int = -1) -> Array:
	var assignment: Array = []
	var used: Array[int] = []
	var remaining: Array = []
	if markers.is_empty():
		# 无刷新点（BOSS-01 占位等）：无法分配，直接返回空（不开怪）。
		return assignment

	# ① 精英成员优先：锁定精英登场位（kind=&"far"，§3 L 档演出位），
	#    并把登场位从普通池中剔除，防止被非精英抢占。
	var elite_stage_indices: Array[int] = []
	for index in markers.size():
		if markers[index].get("kind", &"") == &"far":
			elite_stage_indices.append(index)
	var stage_cursor := 0
	for member: Dictionary in members:
		if not bool(member.get("elite", false)):
			remaining.append(member)
			continue
		for _i in int(member.get("count", 1)):
			if stage_cursor < elite_stage_indices.size():
				assignment.append({
					"marker_index": elite_stage_indices[stage_cursor],
					"enemy_id": member.enemy_id,
					"elite": true,
				})
				used.append(elite_stage_indices[stage_cursor])
				stage_cursor += 1
			else:
				remaining.append(member)

	# ② 非精英按原型分配。
	for member: Dictionary in remaining:
		var archetype := archetype_of(member.enemy_id)
		for _i in int(member.get("count", 1)):
			var index := _pick_point(archetype, used, markers, entry_col,
				template_tier, rng)
			if index < 0:
				# 展开已封顶 ≤ 点数，理论不可达；兜底复用首点并告警。
				push_warning("WavePlanner: 刷新点不足，复用首点（%s）" % member.enemy_id)
				index = 0
			used.append(index)
			assignment.append({
				"marker_index": index,
				"enemy_id": member.enemy_id,
				"elite": false,
			})
	return assignment


## 按原型挑一个未占用点位（返回 markers 下标，-1 = 无点可用）。
static func _pick_point(archetype: StringName, used: Array[int], markers: Array,
		entry_col: int, template_tier: int, rng: RandomNumberGenerator) -> int:
	var candidates := _candidates_for(archetype, used, markers, entry_col, template_tier)
	if candidates.is_empty():
		# 原型候选耗尽 → 任意未占用点（含 melee_ok 放宽后的全部余量）。
		candidates = _unused(used, markers.size())
		if candidates.is_empty():
			return -1
	return candidates[rng.randi_range(0, candidates.size() - 1)]


## 原型 → 候选点位（§5 表：近战地面 / 远程制高→远端 1/3 / 飞行悬空 / 召唤最远端）。
static func _candidates_for(archetype: StringName, used: Array[int], markers: Array,
		entry_col: int, template_tier: int) -> Array[int]:
	var unused := _unused(used, markers.size())
	match archetype:
		&"summon":
			# 召唤 → 战斗区最远端点位。
			var far := _farthest(unused, markers, entry_col)
			return [far] if far >= 0 else []
		&"ranged":
			# 远程 → 优先制高点；无高点用「地面远端」（距入口最远 1/3 区域）。
			var highs := _filter_kind(unused, markers, &"high")
			if highs.is_empty():
				highs = _far_third_ground(unused, markers, entry_col)
			return highs
		&"flying":
			# 飞行 → 悬空点优先，其次任意地面点（EnemyRegistry 出生抬升）。
			var hovers := _filter_flag(unused, markers, "hover")
			if hovers.is_empty():
				hovers = _filter_kind(unused, markers, &"ground")
			return hovers
		&"melee":
			# 近战 → 地面层点位；T 档下层优先（§5 上下分层）；不足时 melee_ok 高点兜底。
			var grounds := _filter_kind(unused, markers, &"ground")
			if template_tier == TIER_T:
				var lower := _filter_layer(grounds, markers, 0)
				if not lower.is_empty():
					grounds = lower
			if grounds.is_empty():
				grounds = _melee_ok_highs(unused, markers)
			return grounds
	return unused


static func _unused(used: Array[int], total: int) -> Array[int]:
	var result: Array[int] = []
	for index in total:
		if not used.has(index):
			result.append(index)
	return result


static func _filter_kind(indices: Array[int], markers: Array, kind: StringName) -> Array[int]:
	var result: Array[int] = []
	for index in indices:
		if markers[index].get("kind", &"ground") == kind:
			result.append(index)
	return result


static func _filter_layer(indices: Array[int], markers: Array, layer: int) -> Array[int]:
	var result: Array[int] = []
	for index in indices:
		if int(markers[index].get("layer", 0)) == layer:
			result.append(index)
	return result


static func _filter_flag(indices: Array[int], markers: Array, flag: String) -> Array[int]:
	var result: Array[int] = []
	for index in indices:
		if bool(markers[index].get(flag, false)):
			result.append(index)
	return result


static func _melee_ok_highs(indices: Array[int], markers: Array) -> Array[int]:
	var result: Array[int] = []
	for index in indices:
		var marker: Dictionary = markers[index]
		if marker.get("kind", &"ground") == &"high" and bool(marker.get("melee_ok", false)):
			result.append(index)
	return result


## 距入口最远的未占用点。
static func _farthest(indices: Array[int], markers: Array, entry_col: int) -> int:
	var best := -1
	var best_distance := -1.0
	for index in indices:
		var distance: float = absf(float(markers[index].pos.x - entry_col))
		if distance > best_distance:
			best_distance = distance
			best = index
	return best


## 「地面远端」：距入口最远 1/3 区域内的地面点（§5 远程兜底）。
static func _far_third_ground(indices: Array[int], markers: Array, entry_col: int) -> Array[int]:
	var ground := _filter_kind(indices, markers, &"ground")
	if ground.is_empty():
		ground = indices.duplicate()
	var max_distance := 0.0
	for index in ground:
		max_distance = maxf(max_distance, absf(float(markers[index].pos.x - entry_col)))
	var threshold := max_distance * 2.0 / 3.0
	var result: Array[int] = []
	for index in ground:
		if absf(float(markers[index].pos.x - entry_col)) >= threshold:
			result.append(index)
	return result if not result.is_empty() else ground
