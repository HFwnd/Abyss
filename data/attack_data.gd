# 单招式的帧数据。逻辑帧统一按 60 fps，动画帧率只影响观感。
class_name AttackData
extends Resource

@export var id: StringName = &""
@export var display_name := ""
@export var animation: StringName = &"light_1"
## 攻击类型：轻击 / 重击 / 抓取。决定敌人受击盒的硬直与玩家的受击反应。
@export_enum("Light", "Heavy", "Grab") var attack_kind: int = CombatTypes.AttackKind.LIGHT

@export_group("帧数据（60 fps）")
@export var startup_frames := 8
@export var active_frames := 4
@export var recovery_frames := 12
## 从招式第 1 帧算起，允许接下一段的帧号；0 表示不可接。
@export var cancel_frame := 0

@export_group("伤害与判定")
@export var damage_multiplier := 1.0
@export var toughness_damage := 8
@export var hitbox_size := Vector2(104, 72)
## 相对角色中心（脚底上方 44 px）的前方偏移；x 会按朝向镜像。
@export var hitbox_offset := Vector2(64, 0)
@export var hitstop := 0.06
@export var shake_strength := 1.0
## 命中回能（《主角数值》表；0 = 不回能）。
@export var energy_gain := 0.0
## 命中回复 SP（泠「攻击回能」解锁后，普攻每段按《能量与SP》表回 SP；0 = 不回）。
@export var sp_gain := 0.0

@export_group("受击透传（《设计文档》§8.7）")
## 硬直帧数（敌人受击用）；随 info.stagger_frames 透传。
@export var stagger_frames := 0
## 击退距离（px）；随 info.knockback_px 透传。
@export var knockback_px := 0
## 能命中飞行单位（EM03）：false 时飞行敌人免疫该攻击。
@export var hits_air := false

@export_group("位移")
@export var lunge_distance := 0.0
@export var attack_move_ratio := 0.2

@export_group("连段")
@export var next_attack: StringName = &""

@export_group("空中")
@export var air_gravity_scale := 1.0
## 下劈专用：非 0 时攻击期间以该垂直速度快速下坠。
@export var slam_speed := 0.0
## 空中攻击是否悬停：为 true 时攻击期间竖直速度归零，结束后才坠落。
@export var hover_in_air := false


func total_frames() -> int:
	return startup_frames + active_frames + recovery_frames
