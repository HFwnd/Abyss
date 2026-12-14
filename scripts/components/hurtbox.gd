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
## 飞行单位：命中攻击未标记 hits_air 时视为落空（EM03 悬空免疫）。
@export var flying := false
## 动态减伤钩子：入参 info，返回 0–1 减伤值；有效时替换 damage_reduction（EM04 正面盾）。
var reduction_override: Callable


func receive_hit(info: Dictionary) -> bool:
	if not enabled or health == null:
		return false
	if health.current_health <= 0:
		return false
	if health.invulnerable:
		# 受击盒保持可探测，闪避窗口内命中在这里转成「完美闪避」事件。
		dodged.emit(info)
		return false
	var attack := info.get("attack") as AttackData
	if flying and attack != null and not attack.hits_air:
		# 飞行单位对不能打空的攻击免疫：走紫色格挡闪光，不扣血不硬直。
		guarded.emit(info)
		return false
	if guard == CombatTypes.HurtGuard.INVINCIBLE:
		guarded.emit(info)
		return false

	var reduction := damage_reduction
	if reduction_override.is_valid():
		reduction = clampf(float(reduction_override.call(info)), 0.0, 1.0)
	if reduction > 0.0:
		var reduced := maxi(1, int(round(float(info.get("amount", 0)) * (1.0 - reduction))))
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
