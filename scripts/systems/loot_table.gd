# 奖励抽取表：遗物 / 祝福池与稀有度权重（《游戏数据表.xlsx》「遗物」「祝福」「稀有度权重」）。
# 抽取按幕掷稀有度，再在该稀有度未拥有条目中随机；同批候选去重。
# 「品质提升」的结算规则数据表未定义，暂按策划口径「额外重掷一次稀有度取更高档」实现（待确认）。
class_name LootTable
extends RefCounted

const RARITIES: Array[String] = ["普通", "稀有", "史诗", "传奇"]

## 每幕稀有度权重（「稀有度权重」工作表；传奇 0% 为设计保留）。
const RARITY_WEIGHTS := [
	{"普通": 0.65, "稀有": 0.27, "史诗": 0.08, "传奇": 0.0},
	{"普通": 0.45, "稀有": 0.33, "史诗": 0.18, "传奇": 0.04},
	{"普通": 0.30, "稀有": 0.33, "史诗": 0.27, "传奇": 0.10},
]

## 遗物池：id → [名称, 稀有度, 标签, 触发, 效果, 最大层数]（「遗物」工作表）。
const RELIC_DATA := {
	&"RL-P01": ["锈蚀刀铭", "普通", "物理", "轻击第三段", "伤害 +25%", 1],
	&"RL-P02": ["双生齿", "稀有", "物理", "轻击第三段", "追加一次打击", 1],
	&"RL-P03": ["断罪之刃", "稀有", "物理", "对韧性破碎目标", "伤害 +50%", 1],
	&"RL-P04": ["巨力护腕", "普通", "物理", "常驻", "物伤 +10%", 1],
	&"RL-P05": ["血怒", "史诗", "物理", "受击后", "3 秒内物伤 +30%", 1],
	&"RL-P06": ["破军之证", "传奇", "物理", "击杀精英", "永久物伤 +5%，上限 5 层", 5],
	&"RL-E01": ["余烬瓶", "普通", "元素", "对灼烧目标", "伤害 +12%", 1],
	&"RL-E02": ["腐叶囊", "普通", "元素", "击杀", "留下毒池", 1],
	&"RL-E03": ["熔核", "稀有", "元素", "灼烧目标死亡", "爆炸", 1],
	&"RL-E04": ["噬骨藤", "稀有", "元素", "毒伤", "可暴击", 1],
	&"RL-E05": ["回响之潮", "传奇", "元素", "反应触发后", "3 秒内元素伤害 +40%", 1],
	&"RL-E06": ["元素棱镜", "史诗", "元素", "附魔时", "下一次元素攻击必定暴击", 1],
	&"RL-S01": ["回响铃", "稀有", "召唤", "常驻", "召唤上限 +1", 1],
	&"RL-S02": ["兽骨哨", "普通", "召唤", "召唤时", "召唤物伤害 +15%", 1],
	&"RL-S03": ["共生契", "稀有", "召唤", "常驻", "召唤物继承攻击 +10%", 1],
	&"RL-S04": ["亡兽之核", "史诗", "召唤", "召唤物死亡", "爆炸并回复 MP", 1],
	&"RL-S05": ["群兽印记", "普通", "召唤", "常驻", "召唤物攻速 +10%", 1],
	&"RL-S06": ["兽王冠", "传奇", "召唤", "常驻", "召唤物继承暴击", 1],
	&"RL-V01": ["疾风羽", "普通", "神速", "冲刺后", "2 秒移速 +15%", 1],
	&"RL-V02": ["无风之靴", "史诗", "神速", "常驻", "冲刺无敌 +0.06s，恢复 -20%", 1],
	&"RL-V03": ["残影", "普通", "神速", "冲刺时", "留下残影吸引仇恨", 1],
	&"RL-V04": ["连闪", "稀有", "神速", "常驻", "冲刺次数 +1", 1],
	&"RL-V05": ["疾风之证", "稀有", "神速", "冲刺后", "下一次攻击 +25%", 1],
	&"RL-V06": ["风神腿", "传奇", "神速", "冲刺攻击", "冲刺攻击伤害 +50%", 1],
	&"RL-B01": ["石壳", "普通", "庇护", "受击后", "1 秒内减伤 20%", 1],
	&"RL-B02": ["铁壁护符", "普通", "庇护", "常驻", "减伤 +5%", 1],
	&"RL-B03": ["再生壳", "稀有", "庇护", "受击后", "3 秒内回复 3% 生命", 1],
	&"RL-B04": ["守护之誓", "稀有", "庇护", "常驻", "护盾上限 +10%", 1],
	&"RL-B05": ["荆棘甲", "史诗", "庇护", "近战受击", "反伤 15%", 1],
	&"RL-B06": ["不朽之心", "传奇", "庇护", "致命伤害", "保留 1 HP（每局 1 次）", 1],
	&"RL-M01": ["咏唱戒", "稀有", "秘术", "常驻", "技能伤害 +10%", 1],
	&"RL-M02": ["咒文残页", "普通", "秘术", "技能命中后", "下一次技能伤害 +8%，可叠 2 层", 2],
	&"RL-M03": ["充能核心", "稀有", "秘术", "常驻", "SP 获取 +20%", 1],
	&"RL-M04": ["双咒", "史诗", "秘术", "技能命中", "20% 概率返还消耗的 MP", 1],
	&"RL-M05": ["秘法回路", "普通", "秘术", "常驻", "技能消耗 -10%", 1],
	&"RL-M06": ["禁咒", "传奇", "秘术", "大招", "大招伤害 +40%，消耗 +20%；SP 上限 +20", 1],
	&"RL-K01": ["处刑印记", "稀有", "锋锐", "对生命 <30% 目标", "伤害 +25%", 1],
	&"RL-K02": ["锐眼", "普通", "锋锐", "常驻", "暴击率 +5%", 1],
	&"RL-K03": ["致命一击", "稀有", "锋锐", "暴击时", "暴击伤害 +20%", 1],
	&"RL-K04": ["破甲刺", "普通", "锋锐", "常驻", "破韧 +15%", 1],
	&"RL-K05": ["猎杀本能", "史诗", "锋锐", "击杀", "暴击率 +2%，上限 10 层", 10],
	&"RL-K06": ["终末之刃", "传奇", "锋锐", "暴击", "暴击可处决生命 <15% 目标", 1],
}

## 祝福池：id → [名称, 路线, 类型, 适用对象, 触发, 效果, 稀有度]（「祝福」工作表）。
const BOON_DATA := {
	&"BL-P01": ["裂空", "物理伤害", "强化型", "技能 1", "施放时", "技能范围 +30%", "普通"],
	&"BL-P02": ["破势", "物理伤害", "强化型", "技能 1", "命中时", "对韧性破碎目标伤害 +25%", "稀有"],
	&"BL-P03": ["连锋", "物理伤害", "强化型", "技能 1", "三连击", "第三段追加一次打击", "稀有"],
	&"BL-P04": ["血勇", "物理伤害", "强化型", "技能 1", "受击后", "下一次技能伤害 +40%", "稀有"],
	&"BL-P06": ["处决", "物理伤害", "强化型", "技能 1", "对低血量目标", "对生命 <30% 目标伤害 +30%", "史诗"],
	&"BL-E01": ["余烬", "元素附魔", "强化型", "附魔", "附魔时", "附魔附带 2 秒灼烧", "普通"],
	&"BL-E02": ["霜结", "元素附魔", "强化型", "附魔", "附魔时", "附魔附带冻伤", "普通"],
	&"BL-E03": ["雷引", "元素附魔", "强化型", "附魔", "附魔时", "感电弹射一次", "稀有"],
	&"BL-E04": ["毒雾", "元素附魔", "强化型", "附魔", "附魔时", "命中后留下毒雾", "稀有"],
	&"BL-E06": ["回响", "元素附魔", "强化型", "附魔", "反应后", "元素反应伤害 +25%", "史诗"],
	&"BL-S01": ["兽群", "召唤师", "强化型", "召唤之书", "召唤时", "召唤物伤害 +20%", "普通"],
	&"BL-S02": ["共生", "召唤师", "强化型", "召唤之书", "召唤时", "召唤物继承攻击 +10%", "普通"],
	&"BL-S03": ["号令", "召唤师", "强化型", "召唤之书", "召唤时", "召唤物攻速 +20%", "稀有"],
	&"BL-S04": ["替身", "召唤师", "强化型", "召唤之书", "受击时", "召唤物替玩家承受一次伤害", "稀有"],
	&"BL-S06": ["献祭", "召唤师", "强化型", "召唤之书", "召唤物死亡时", "爆炸并回复玩家 MP", "史诗"],
	&"BL-G01": ["守潮", "格挡反击", "强化型", "格挡", "完美格挡时", "回复 10 MP", "普通"],
	&"BL-G02": ["铁壁", "格挡反击", "强化型", "格挡", "格挡时", "减伤 +5%", "普通"],
	&"BL-G03": ["反震", "格挡反击", "强化型", "格挡", "格挡成功时", "反弹 30% 伤害", "稀有"],
	&"BL-G04": ["蓄势", "格挡反击", "强化型", "格挡", "完美格挡后", "下一次攻击 +40%", "稀有"],
	&"BL-G06": ["不屈", "格挡反击", "强化型", "格挡", "致命伤害时", "保留 1 HP 并回复；每局 1 次", "史诗"],
	&"BL-C01": ["疾影", "连击位移", "强化型", "冲刺", "冲刺后", "下一次攻击 +20%", "普通"],
	&"BL-C02": ["残心", "连击位移", "强化型", "连击", "连段中", "每段 +3% 伤害", "普通"],
	&"BL-C03": ["无痕", "连击位移", "强化型", "冲刺", "冲刺时", "无敌 +0.03s", "稀有"],
	&"BL-C04": ["追风", "连击位移", "强化型", "连击", "空中攻击后", "可再接一次空中攻击", "稀有"],
	&"BL-C06": ["瞬狱", "连击位移", "强化型", "大招", "强化大招时", "额外追加一段斩击", "史诗"],
	&"BL-H01": ["坚壁", "护盾", "强化型", "护盾技能", "护盾存在时", "减伤 +5%", "普通"],
	&"BL-H02": ["溢流", "护盾", "强化型", "护盾技能", "点按 / 长按", "护盾上限 +20%", "普通"],
	&"BL-H03": ["反震", "护盾", "强化型", "护盾技能", "护盾反伤", "反伤比例 +15%（50% → 65%）", "稀有"],
	&"BL-H04": ["回充", "护盾", "强化型", "护盾技能", "护盾消失时", "回复 10 MP", "稀有"],
	&"BL-H05": ["舍身强化", "护盾", "强化型", "舍身攻击", "舍身攻击", "伤害 +20%", "史诗"],
}


class RelicDef extends RefCounted:
	var id := &""
	var display_name := ""
	var rarity := "普通"
	var label := ""
	var trigger := ""
	var effect := ""
	var max_stacks := 1


class BoonDef extends RefCounted:
	var id := &""
	var display_name := ""
	var route := ""
	var type := ""
	var target := ""
	var trigger := ""
	var effect := ""
	var rarity := "普通"


static func get_relic(id: StringName) -> RelicDef:
	var row: Array = RELIC_DATA.get(id, [])
	if row.is_empty():
		return null
	var relic := RelicDef.new()
	relic.id = id
	relic.display_name = row[0]
	relic.rarity = row[1]
	relic.label = row[2]
	relic.trigger = row[3]
	relic.effect = row[4]
	relic.max_stacks = row[5]
	return relic


static func get_boon(id: StringName) -> BoonDef:
	var row: Array = BOON_DATA.get(id, [])
	if row.is_empty():
		return null
	var boon := BoonDef.new()
	boon.id = id
	boon.display_name = row[0]
	boon.route = row[1]
	boon.type = row[2]
	boon.target = row[3]
	boon.trigger = row[4]
	boon.effect = row[5]
	boon.rarity = row[6]
	return boon


## 掷稀有度。quality_boost 为精英房 / 宝箱房的「品质提升」：额外重掷一次取更高档。
static func roll_rarity(act_index: int, rng: RandomNumberGenerator, quality_boost := false) -> int:
	var first := _roll_rarity_once(act_index, rng)
	if quality_boost:
		var second := _roll_rarity_once(act_index, rng)
		return maxi(first, second)
	return first


static func _roll_rarity_once(act_index: int, rng: RandomNumberGenerator) -> int:
	var weights: Dictionary = RARITY_WEIGHTS[clampi(act_index, 0, RARITY_WEIGHTS.size() - 1)]
	var roll := rng.randf()
	var acc := 0.0
	for i in RARITIES.size():
		acc += float(weights.get(RARITIES[i], 0.0))
		if roll < acc:
			return i
	return 0


## 遗物三选一：按幕权重独立掷骰、同批去重、排除已拥有；稀有度无货时降档兜底。
static func roll_relic_candidates(
	act_index: int,
	rng: RandomNumberGenerator,
	owned: Array[StringName],
	count := 3,
	quality_boost := false
) -> Array[RelicDef]:
	var candidates: Array[RelicDef] = []
	var picked: Array[StringName] = []
	for _slot in count:
		var def := _roll_relic_one(act_index, rng, owned, picked, quality_boost)
		if def == null:
			break
		picked.append(def.id)
		candidates.append(def)
	return candidates


static func _roll_relic_one(
	act_index: int,
	rng: RandomNumberGenerator,
	owned: Array[StringName],
	picked: Array[StringName],
	quality_boost: bool
) -> RelicDef:
	# 稀有度从高到低兜底：目标档无货则向下降档。
	var rarity_index := roll_rarity(act_index, rng, quality_boost)
	while rarity_index >= 0:
		var pool: Array[StringName] = _relics_of_rarity(RARITIES[rarity_index], owned, picked)
		if not pool.is_empty():
			return get_relic(pool[rng.randi_range(0, pool.size() - 1)])
		rarity_index -= 1
	return null


static func _relics_of_rarity(
	rarity: String,
	owned: Array[StringName],
	picked: Array[StringName]
) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in RELIC_DATA:
		if RELIC_DATA[id][1] == rarity and not owned.has(id) and not picked.has(id):
			ids.append(id)
	return ids


## 祝福二选一：当前路线池去重；不足 2 个用未拥有的其他路线祝福补位。
static func roll_boon_candidates(
	route: String,
	rng: RandomNumberGenerator,
	owned: Array[StringName],
	count := 2
) -> Array[BoonDef]:
	var candidates: Array[BoonDef] = []
	var picked: Array[StringName] = []
	var route_pool: Array[StringName] = []
	var fallback_pool: Array[StringName] = []
	for id: StringName in BOON_DATA:
		if owned.has(id) or picked.has(id):
			continue
		if BOON_DATA[id][1] == route:
			route_pool.append(id)
		else:
			fallback_pool.append(id)

	for _slot in count:
		var pool := route_pool if not route_pool.is_empty() else fallback_pool
		if pool.is_empty():
			pool = fallback_pool
		if pool.is_empty():
			break
		var id: StringName = pool[rng.randi_range(0, pool.size() - 1)]
		picked.append(id)
		route_pool.erase(id)
		fallback_pool.erase(id)
		candidates.append(get_boon(id))
	return candidates
