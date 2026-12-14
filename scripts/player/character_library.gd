# 角色资源注册表：character_id → 数值 / 移动 / 招式 / 技能 / 美术 manifest / 显示名。
# Player._ready 按 GameState.current_character 从这里取资源；数值全部来自 data/*.tres，不在脚本里另写一套。
class_name CharacterLibrary
extends RefCounted

const CHARACTERS := {
	&"ch01_fu": {
		"name": "绋",
		"weapon": "巨剑",
		"stats": "res://data/fu_stats.tres",
		"movement": "res://data/fu_movement.tres",
		"attacks": "res://data/fu_attacks.tres",
		"skills": "res://data/fu_skills.tres",
		"manifest": "res://assets/characters/ch01_fu/animations/manifest.json",
		# 占位色：绋原色。
		"tint": Color(1.0, 1.0, 1.0),
		# 全局手感按角色配置（输入缓冲两人相同；土狼时间绋 0.08 / 泠 0.12）。
		"coyote_time": 0.08,
		"input_buffer": 0.10,
		# 完美闪避参数：绋 = 慢动作（不称子弹时间）。
		"dodge_duration": 0.35,
		"dodge_time_scale": 0.35,
	},
	&"ch02_ling": {
		"name": "泠",
		"weapon": "双短剑",
		"stats": "res://data/ling_stats.tres",
		"movement": "res://data/ling_movement.tres",
		"attacks": "res://data/ling_attacks.tres",
		"skills": "res://data/ling_skills.tres",
		# 占位，待主角美术替换：复用绋的 manifest，冷色 tint 区分。
		"manifest": "res://assets/characters/ch01_fu/animations/manifest.json",
		"tint": Color(0.80, 0.88, 1.0),
		"coyote_time": 0.12,
		"input_buffer": 0.10,
		# 泠完美闪避 = 子弹时间（冷色屏染，真实时长计时 ignore_time_scale）。
		"dodge_duration": 2.0,
		"dodge_time_scale": 0.15,
	},
}

## 角色卡片显示顺序（角色选择界面用）。
const ORDER: Array[StringName] = [&"ch01_fu", &"ch02_ling"]


static func get_config(id: StringName) -> Dictionary:
	return CHARACTERS.get(id, CHARACTERS[&"ch01_fu"])


static func load_stats(id: StringName) -> PlayerStatsData:
	return load(String(get_config(id).get("stats"))) as PlayerStatsData


static func load_movement(id: StringName) -> PlayerMovementData:
	return load(String(get_config(id).get("movement"))) as PlayerMovementData


static func load_attacks(id: StringName) -> AttackSet:
	return load(String(get_config(id).get("attacks"))) as AttackSet


static func load_skills(id: StringName) -> SkillSet:
	return load(String(get_config(id).get("skills"))) as SkillSet


static func manifest_path(id: StringName) -> String:
	return String(get_config(id).get("manifest"))


static func tint(id: StringName) -> Color:
	return get_config(id).get("tint") as Color


static func coyote_time(id: StringName) -> float:
	return float(get_config(id).get("coyote_time", 0.08))


static func input_buffer(id: StringName) -> float:
	return float(get_config(id).get("input_buffer", 0.10))


## 完美闪避时长 / time_scale（绋慢动作 0.35×0.35；泠子弹时间 2.0×0.15）。
static func dodge_duration(id: StringName) -> float:
	return float(get_config(id).get("dodge_duration", 0.35))


static func dodge_time_scale(id: StringName) -> float:
	return float(get_config(id).get("dodge_time_scale", 0.35))


static func display_name(id: StringName) -> String:
	return String(get_config(id).get("name"))


static func weapon_name(id: StringName) -> String:
	return String(get_config(id).get("weapon"))
