# 事件数据表（首版 16 个，《游戏数据表.xlsx》「事件」+《设计文档》§10）。
# 选项文字已含概率与代价；chance = 0 表示确定性选项；effects 为 UI 里程碑可结算的子集，
# 战斗类 / 武器进化 / 诅咒等系统未实装的项在结果文本中注明，不擅自改数值。
class_name EventTable
extends RefCounted

const EVENTS := [
	{
		"id": &"EV-A1-01", "name": "腐朽祭坛", "act": 0, "type": "献祭",
		"body": "石坛上覆满苔藓，裂隙里还在渗着什么温热的东西。",
		"options": [
			{"text": "A 割开手掌：当前生命 -15% → 钥匙 ×1 + 金币 30", "chance": 0.0,
			 "effects": [{"hp_pct": -15}, {"keys": 1}, {"gold": 30}],
			 "result": "你割开手掌，血渗进苔藓。钥匙 ×1、金币 30。"},
			{"text": "B 祈祷（50%）：回复 50% 生命 / 50%：无所得", "chance": 0.5,
			 "effects": [{"heal_pct": 50}],
			 "result": "暖流涌过伤口，回复了 50% 生命。", "fail_result": "神明没有回应。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你收手离开。"},
		],
	},
	{
		"id": &"EV-A1-02", "name": "沉没的行囊", "act": 0, "type": "交易",
		"body": "半沉在泥水里的皮囊，锁扣还完好。",
		"options": [
			{"text": "A 用钥匙 ×1 → 金币 50 + 随机消耗品", "chance": 0.0, "cost": {"keys": 1},
			 "effects": [{"gold": 50}, {"consumable": "random"}],
			 "result": "行囊里是金币 50 和一件还干燥的消耗品。"},
			{"text": "B 徒手撬开（60%）：同上 / 40%：受 20 伤害", "chance": 0.6,
			 "effects": [{"gold": 50}, {"consumable": "random"}],
			 "fail_effects": [{"hp_flat": -20}],
			 "result": "锁扣应声而开。", "fail_result": "锁扣崩断划破了手，受 20 伤害。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你放下了行囊。"},
		],
	},
	{
		"id": &"EV-A1-03", "name": "裂缝中的低语", "act": 0, "type": "抉择",
		"body": "石壁的裂缝里有声音在叫你的名字。",
		"options": [
			{"text": "A 贴耳倾听 → 灵魂 +5", "chance": 0.0, "effects": [{"souls": 5}],
			 "result": "声音送给你 5 点灵魂。"},
			{"text": "B 砸开裂缝 → 金币 35", "chance": 0.0, "effects": [{"gold": 35}],
			 "result": "裂缝里掉出 35 金币。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你远离了裂缝。"},
		],
	},
	{
		"id": &"EV-A1-04", "name": "守夜人的残火", "act": 0, "type": "叙事",
		"body": "一堆还没熄的余烬，旁边有具保持坐姿的遗骸。",
		"options": [
			{"text": "A 取暖 → 回复 30% 生命", "chance": 0.0, "effects": [{"heal_pct": 30}],
			 "result": "余烬的暖意让你回复了 30% 生命。"},
			{"text": "B 取走火种 → 获得诅咒「蒙尘」+ 金币 90", "chance": 0.0,
			 "effects": [{"curse": "蒙尘"}, {"gold": 90}],
			 "result": "你带走了火种（90 金币），诅咒「蒙尘」缠上了你（诅咒系统未实装，已记录）。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你让余烬继续燃着。"},
		],
	},
	{
		"id": &"EV-A1-05", "name": "腐化试炼", "act": 0, "type": "试炼",
		"body": "地面上刻着一圈残缺的符文，踏入就会醒来。",
		"options": [
			{"text": "A 接受试炼 → 战斗（4 只深渊猎犬）→ 稀有遗物 ×1", "chance": 0.0,
			 "effects": [{"battle": "4 只深渊猎犬"}, {"relic_rarity": "稀有"}],
			 "result": "符文亮起（战斗房未实装，先发放稀有遗物 ×1）。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你退出了符文圈。"},
		],
	},
	{
		"id": &"EV-A1-06", "name": "深渊商贩", "act": 0, "type": "交易",
		"body": "一个裹着破布的身影蹲在路口，摊位上摆着说不清来历的东西。",
		"options": [
			{"text": "A 付金币 40 → 钥匙 ×1 + 生命上限 +10%", "chance": 0.0, "cost": {"gold": 40},
			 "effects": [{"keys": 1}],
			 "result": "钥匙到手；生命上限 +10%（上限系统未实装，仅记录）。"},
			{"text": "B 付金币 20 → 随机消耗品", "chance": 0.0, "cost": {"gold": 20},
			 "effects": [{"consumable": "random"}],
			 "result": "你换来一件消耗品。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "商贩缩回了阴影里。"},
		],
	},
	{
		"id": &"EV-A1-07", "name": "同类残骸", "act": 0, "type": "叙事",
		"body": "一具冒险者的遗骸，装备还算完整。",
		"options": [
			{"text": "A 搜刮 → 金币 60", "chance": 0.0, "effects": [{"gold": 60}],
			 "result": "你搜出 60 金币。"},
			{"text": "B 埋葬 → 灵魂 +3", "chance": 0.0, "effects": [{"souls": 3}],
			 "result": "遗骸安息了，深渊回赠 3 点灵魂。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你默默走开。"},
		],
	},
	{
		"id": &"EV-A1-08", "name": "褪色的路标", "act": 0, "type": "抉择",
		"body": "两块指往相反方向的路标，其中一块的字被人刮掉了。",
		"options": [
			{"text": "A 献酒祭路 → 回复 20% 生命 + 移除 1 个负面状态", "chance": 0.0,
			 "effects": [{"heal_pct": 20}, {"cleanse_negative": true}],
			 "result": "你回复了 20% 生命（负面状态系统未实装，仅记录）。"},
			{"text": "B 折断带走 → 金币 50", "chance": 0.0, "effects": [{"gold": 50}],
			 "result": "路标芯子里藏着 50 金币。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你按原路离开。"},
		],
	},
	{
		"id": &"EV-A2-01", "name": "蛛丝茧", "act": 1, "type": "献祭",
		"body": "半透明的茧挂满洞壁，其中一个还在动。",
		"options": [
			{"text": "A 剖开茧：生命 -15% → 钥匙 ×1 + 消耗品 ×1", "chance": 0.0,
			 "effects": [{"hp_pct": -15}, {"keys": 1}, {"consumable": "random"}],
			 "result": "茧里的东西值钥匙 ×1 和一件消耗品。"},
			{"text": "B 放火烧茧 → 金币 60；25% 惊动战斗（2 只骨弓手）", "chance": 0.75,
			 "effects": [{"gold": 60}],
			 "fail_effects": [{"battle": "2 只骨弓手"}],
			 "result": "金币 60 落地。", "fail_result": "火烧到了不该烧的地方（战斗房未实装，仅记录）。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你绕开了茧。"},
		],
	},
	{
		"id": &"EV-A2-02", "name": "织网者残蜕", "act": 1, "type": "试炼",
		"body": "一层巨大的蜕壳卡在岩缝里，周围垂着活动的丝线。",
		"options": [
			{"text": "A 挑战 → 战斗（1 只强化骨弓手 + 4 只噬魂蝠）→ 史诗遗物 ×1", "chance": 0.0,
			 "effects": [{"battle": "1 只强化骨弓手 + 4 只噬魂蝠"}, {"relic_rarity": "史诗"}],
			 "result": "丝线断裂（战斗房未实装，先发放史诗遗物 ×1）。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你退出了蜕壳间的走廊。"},
		],
	},
	{
		"id": &"EV-A2-03", "name": "缝合的祈祷者", "act": 1, "type": "献祭",
		"body": "一个把嘴缝起来的人跪在网前，喉咙里发出声音。",
		"options": [
			{"text": "A 献上血液 → 获得诅咒「血契」+ 回复满生命", "chance": 0.0,
			 "effects": [{"curse": "血契"}, {"heal_pct": 100}],
			 "result": "伤口愈合成缝线（诅咒系统未实装，已记录）；生命回满。"},
			{"text": "B 抚慰 → 回复 25% 生命", "chance": 0.0, "effects": [{"heal_pct": 25}],
			 "result": "祈祷者安静下来，你回复了 25% 生命。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你放轻脚步离开。"},
		],
	},
	{
		"id": &"EV-A2-04", "name": "幽蓝商队", "act": 1, "type": "交易",
		"body": "一支没有影子的商队，货物在冷光下泛蓝。",
		"options": [
			{"text": "A 用钥匙 ×1 开暗格 → 金币 80 + 消耗品", "chance": 0.0, "cost": {"keys": 1},
			 "effects": [{"gold": 80}, {"consumable": "random"}],
			 "result": "暗格里是 80 金币和一件消耗品。"},
			{"text": "B 付金币 60 → 钥匙 ×1", "chance": 0.0, "cost": {"gold": 60},
			 "effects": [{"keys": 1}],
			 "result": "商人递来一把冷得硌手的钥匙。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "商队消失在雾里。"},
		],
	},
	{
		"id": &"EV-A3-01", "name": "记忆碎片", "act": 2, "type": "叙事",
		"body": "一片折射着别人的记忆的碎镜悬浮在半空。",
		"options": [
			{"text": "A 触碰 → 灵魂 +8", "chance": 0.0, "effects": [{"souls": 8}],
			 "result": "别人的记忆涌来，化作 8 点灵魂。"},
			{"text": "B 打碎 → 金币 100", "chance": 0.0, "effects": [{"gold": 100}],
			 "result": "碎片落成 100 金币。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你移开了目光。"},
		],
	},
	{
		"id": &"EV-A3-02", "name": "缝合者试炼", "act": 2, "type": "试炼",
		"body": "缝合的裂口在等你亲手把它撕开。",
		"options": [
			{"text": "A 挑战 → 战斗（2 只缚魂祭司 + 3 只铁壳守卫）→ 史诗遗物 ×1", "chance": 0.0,
			 "effects": [{"battle": "2 只缚魂祭司 + 3 只铁壳守卫"}, {"relic_rarity": "史诗"}],
			 "result": "裂口敞开（战斗房未实装，先发放史诗遗物 ×1）。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "裂口在你身后重新缝合。"},
		],
	},
	{
		"id": &"EV-A3-03", "name": "残躯回响", "act": 2, "type": "献祭",
		"body": "巨大的残躯在深处搏动，回响穿过你的骨头。",
		"options": [
			{"text": "A 回应回响 → 获得诅咒「贪食」+ 史诗遗物 ×1", "chance": 0.0,
			 "effects": [{"curse": "贪食"}, {"relic_rarity": "史诗"}],
			 "result": "残躯注视了你（诅咒系统未实装，已记录）；史诗遗物 ×1。"},
			{"text": "B 屏息离去", "chance": 0.0, "effects": [], "result": "你屏住呼吸退了出去。"},
		],
	},
	{
		"id": &"EV-A3-04", "name": "终末商栈", "act": 2, "type": "交易",
		"body": "最后一座还亮着灯的商栈。",
		"options": [
			{"text": "A 用钥匙 ×3 → 武器进化材料（升 1 级）", "chance": 0.0, "cost": {"keys": 3},
			 "effects": [{"weapon_material": true}],
			 "result": "材料装箱（武器进化系统未实装，已记录）。"},
			{"text": "B 付金币 80 → 满血 + 钥匙 ×1", "chance": 0.0, "cost": {"gold": 80},
			 "effects": [{"heal_pct": 100}, {"keys": 1}],
			 "result": "商栈医师处理了你的伤，另给一把钥匙。"},
			{"text": "C 离开", "chance": 0.0, "effects": [], "result": "你吹灭了灯。"},
		],
	},
]


static func events_for_act(act_index: int) -> Array:
	var result: Array = []
	for event in EVENTS:
		if event.act == act_index:
			result.append(event)
	return result


## 按幕抽一个未用过的事件；单局去重（§10.2）；用尽时返回 null。
static func roll_event(act_index: int, rng: RandomNumberGenerator, used_ids: Array) -> Dictionary:
	var pool: Array = []
	for event in events_for_act(act_index):
		if not used_ids.has(event.id):
			pool.append(event)
	if pool.is_empty():
		return {}
	return pool[rng.randi_range(0, pool.size() - 1)]
