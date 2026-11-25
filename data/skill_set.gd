# 一个角色的主动技能集合，便于从 Inspector 挂到 Player 上。
class_name SkillSet
extends Resource

@export var skills: Array[SkillData] = []


func get_skill(id: StringName) -> SkillData:
	for skill in skills:
		if skill != null and skill.id == id:
			return skill
	push_error("SkillSet: 找不到技能 %s" % id)
	return null
