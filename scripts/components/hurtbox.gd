class_name Hurtbox
extends Area2D

signal hit_received(info: Dictionary)
signal dodged(info: Dictionary)
signal lethal_hit(info: Dictionary)
signal guarded(info: Dictionary)

@export var health: Health
@export var resistance := 0.0
@export var enabled := true
## 受击减免（0–1），用于格挡等状态。
@export_range(0.0, 1.0) var damage_reduction := 0.0
## 受击分类：普通 / 硬体（蓝）/ 霸体（黄）/ 无敌（紫）。
@export_enum("Normal", "Hard", "Armor", "Invincible") var guard: int = CombatTypes.HurtGuard.NORMAL


func receive_hit(info: Dictionary) -> bool:
	if not enabled or health == null:
		return false
	if health.current_health <= 0:
		return false
	if health.invulnerable:
		# 受击盒保持可探测，闪避窗口内命中在这里转成「完美闪避」事件。
		dodged.emit(info)
		return false
	if guard == CombatTypes.HurtGuard.INVINCIBLE:
		guarded.emit(info)
		return false

	if damage_reduction > 0.0:
		var reduced := maxi(1, int(round(float(info.get("amount", 0)) * (1.0 - damage_reduction))))
		info["amount"] = reduced

	var kind: int = int(info.get("attack_kind", CombatTypes.AttackKind.LIGHT))
	var stagger := true
	if guard == CombatTypes.HurtGuard.HARD and kind == CombatTypes.AttackKind.LIGHT:
		stagger = false
	elif guard == CombatTypes.HurtGuard.ARMOR \
			and (kind == CombatTypes.AttackKind.LIGHT or kind == CombatTypes.AttackKind.HEAVY):
		stagger = false
	info["stagger"] = stagger

	if health.current_health <= info.amount:
		# 先告诉宿主这是致死一击，再扣血；宿主用这个信息做死亡击飞。
		info["lethal"] = true
		lethal_hit.emit(info)
	if not health.take_damage(info.amount, info.crit, info.from_position):
		return false
	hit_received.emit(info)
	return true
