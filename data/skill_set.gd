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


## 静默查询：路线技能兜底用，缺失时返回 null 不刷 error。
func get_skill_silent(id: StringName) -> SkillData:
	for skill in skills:
		if skill != null and skill.id == id:
			return skill
	return null


## 静默查询：路线技能装配用，缺失时不刷 error。
func has_skill(id: StringName) -> bool:
	for skill in skills:
		if skill != null and skill.id == id:
			return true
	return false
