# 伤害计算唯一入口。M0 只实现基础区、暴击区、防御区与抗性区。
class_name DamageResolver
extends RefCounted

const DEFENSE_BASELINE := 0.5
const BASE_CRIT_RATE := 0.05
const BASE_CRIT_MULT := 1.5
const RESISTANCE_CAP := 0.75


static func resolve(
	attack_power: float,
	multiplier: float,
	resistance: float = 0.0,
	crit_rate: float = BASE_CRIT_RATE,
	crit_mult: float = BASE_CRIT_MULT
) -> Dictionary:
	var is_crit := randf() < crit_rate
	var damage := attack_power * multiplier * DEFENSE_BASELINE
	if is_crit:
		damage *= crit_mult
	damage *= 1.0 - clampf(resistance, 0.0, RESISTANCE_CAP)
	return {
		"amount": maxi(1, int(round(damage))),
		"crit": is_crit,
	}
