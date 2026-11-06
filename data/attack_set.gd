# 一个角色的招式集合，便于从 Inspector 挂到 Player 上。
class_name AttackSet
extends Resource

@export var attacks: Array[AttackData] = []


func get_attack(id: StringName) -> AttackData:
	for attack in attacks:
		if attack != null and attack.id == id:
			return attack
	push_error("AttackSet: 找不到招式 %s" % id)
	return null
