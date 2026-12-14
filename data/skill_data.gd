# 主动技能数据：在 AttackData 基础上增加 MP 消耗与蓄力参数。
class_name SkillData
extends AttackData

@export_group("技能")
@export var mp_cost := 20
## 能量消耗（投剑突刺）：> 0 时施放需扣除等量能量，不足则不可释放。
@export var energy_cost := 0
## 未命中返还能量（投剑突刺）：施放全程未命中时返还该数值（含冲刺取消中断）。
@export var energy_refund_on_miss := 0.0
## 命中后接续的技能 id（投剑突刺：投剑命中 → 突刺第二段，免消耗重入）。
@export var followup_id: StringName = &""
## 施放期间是否可被冲刺取消。
@export var dash_cancel := false
## 命中后可接普攻（影袭：命中 → 消耗普攻缓存直接进连段）。
@export var light_followup := false

@export_group("蓄力")
## > 0 时按住特殊键蓄力，松开施放。
@export var charge_max_time := 0.0
## 蓄力期间循环播放的动画。
@export var charge_animation: StringName = &"block"
## 满蓄力时的伤害倍率与削韧；0 表示不启用。
@export var charged_damage_multiplier := 0.0
@export var charged_toughness_damage := 0
