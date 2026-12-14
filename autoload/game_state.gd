# M0/M1 运行期状态。局外存档、菜单与解锁不在 M0 范围。
# 局内资源与构筑（金币 / 遗物 / 祝福 / 灵魂 / 钥匙 / 消耗品）为 M1 UI 与结算的数据源。
extends Node

## 敌人显示名（《游戏数据表.xlsx》「怪物」）。
const ENEMY_NAMES := {
	&"em01_hound": "深渊猎犬",
	&"em02_bone_archer": "骨弓手",
	&"em03_soul_bat": "噬魂蝠",
	&"em04_iron_guard": "铁壳守卫",
	&"em05_plague_bug": "腐爆虫",
	&"em06_soul_priest": "缚魂祭司",
}

## 主角显示名（HUD / 背包 / 地图 / 死亡结算统一读这里，禁止硬编码角色名）。
const CHARACTER_NAMES := {
	&"ch01_fu": "绋",
	&"ch02_ling": "泠",
}

## 当前角色（角色选择界面写入；重开 / reset_run 不清空）。
var current_character: StringName = &"ch01_fu"
## 当前路线（特殊键技能 2 按 current_route 查表；换路线只在开局，局内不变）。
var current_route: StringName = &"physical"
var debug_draw := false
var player: Node2D = null
var camera: Camera2D = null

# --- 局内资源 ---
var gold := 0
var souls := 0
var keys := 0
## 已获遗物 id 列表（scripts/systems/loot_table.gd 的 RELICS 键）。
var relics: Array[StringName] = []
## 已获祝福 id 列表。
var boons: Array[StringName] = []
## 消耗品持有量（商店规则 §10.5：药水上限 3、清除异常上限 2）。
var consumables := {&"potion": 0, &"cleanse": 0}
## 本局已触发的事件 id（§10.2 单局不重复）。
var used_event_ids: Array = []
## 跨房战斗资源快照（M1-2）：hp / mp / sp / energy / block_meter / unlocked，
## 清房时由 player.capture_run_vitals() 写入，新房间 player._ready 恢复；开局与重开为空（满状态）。
var player_vitals := {}

# --- HUD 占位数据源（战斗实装前由调试或后续里程碑写入）---
## 护盾：不设独立条，写入 Buff 栏条目（图标 + 剩余量 + 剩余秒数）。
var shield_amount := 0
var shield_time := 0.0
## 附魔：元素路线时右侧竖条改为元素色 + 剩余秒数；空字符串表示无附魔。
var enchant_element := ""
var enchant_time_left := 0.0

# --- 死因记录（死亡结算用）：由 player._on_died 写入 ---
## { enemy, move, amount, attack_kind, crit }
var death_info := {}

# --- 设置项（设置页读写）---
var damage_numbers_enabled := true
var screen_shake_scale := 1.0


func register_player(value: Node2D) -> void:
	player = value


func register_camera(value: Camera2D) -> void:
	camera = value


func enemy_display_name(source: Node) -> String:
	if source != null and "enemy_id" in source:
		return ENEMY_NAMES.get(source.enemy_id, String(source.enemy_id))
	return "未知敌人"


## 当前角色显示名（HUD / 背包 / 地图 / 死亡结算统一入口）。
func character_display_name(id: StringName = current_character) -> String:
	return CHARACTER_NAMES.get(id, String(id))


## 开新局时清空局内状态（RunManager.start_run 调用）。
func reset_run() -> void:
	gold = 0
	souls = 0
	keys = 0
	relics.clear()
	boons.clear()
	consumables = {&"potion": 0, &"cleanse": 0}
	used_event_ids.clear()
	player_vitals.clear()
	shield_amount = 0
	shield_time = 0.0
	enchant_element = ""
	enchant_time_left = 0.0
	death_info = {}


func add_relic(id: StringName) -> void:
	if not relics.has(id):
		relics.append(id)


func add_boon(id: StringName) -> void:
	if not boons.has(id):
		boons.append(id)
