# 敌人场景注册表：enemy_id（EM01–EM06）→ 场景路径。刷怪与召唤统一走这里。
class_name EnemyRegistry
extends RefCounted

const SCENES := {
	&"EM01": "res://scenes/enemies/hound.tscn",
	&"EM02": "res://scenes/enemies/em02_bone_archer.tscn",
	&"EM03": "res://scenes/enemies/em03_soul_bat.tscn",
	&"EM04": "res://scenes/enemies/em04_iron_guard.tscn",
	&"EM05": "res://scenes/enemies/em05_plague_bug.tscn",
	&"EM06": "res://scenes/enemies/em06_soul_priest.tscn",
}

## EM03 悬浮离地高度：地面出生点上移到悬浮层。
const HOVER_HEIGHT := 160.0


static func spawn(enemy_id: StringName, parent: Node, pos: Vector2, target: Node2D,
		elite_affix: StringName = &"") -> EnemyBase:
	var path: String = SCENES.get(enemy_id, "")
	if path.is_empty():
		push_warning("EnemyRegistry: 未登记的敌人 %s" % enemy_id)
		return null
	var scene: PackedScene = load(path)
	if scene == null:
		push_warning("EnemyRegistry: 场景加载失败 %s" % path)
		return null
	var enemy := scene.instantiate() as EnemyBase
	if enemy == null:
		return null
	enemy.position = pos
	if enemy_id == &"EM03":
		enemy.position.y -= HOVER_HEIGHT
	if elite_affix != &"":
		enemy.tier = EnemyBase.Tier.ELITE
	parent.add_child(enemy)
	enemy.target = target
	if elite_affix != &"":
		enemy.apply_affix(elite_affix)
	return enemy
