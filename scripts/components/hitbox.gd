# 攻击盒：活跃帧内检测敌方 Hurtbox，每次激活对同一目标只结算一次。
class_name Hitbox
extends Area2D

signal hit_confirmed(target: Node, info: Dictionary)

@export var attack_power := 20.0
@export var source: Node2D

var active := false

var _attack: AttackData
var _hit_ids: Array[int] = []

@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	monitoring = false
	set_physics_process(false)


func activate(data: AttackData, facing: int, power: float) -> void:
	_attack = data
	attack_power = power
	_hit_ids.clear()

	var rect := _shape.shape as RectangleShape2D
	if rect != null:
		# sub_resource 在同场景多实例间共享，改尺寸前必须复制，避免互相污染。
		rect = rect.duplicate() as RectangleShape2D
		_shape.shape = rect
		rect.size = data.hitbox_size
	_shape.position = Vector2(data.hitbox_offset.x * facing, data.hitbox_offset.y)

	active = true
	set_deferred("monitoring", true)
	set_physics_process(true)


func deactivate() -> void:
	active = false
	set_deferred("monitoring", false)
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if not active or _attack == null:
		return

	for area in get_overlapping_areas():
		if not (area is Hurtbox):
			continue
		var hurtbox := area as Hurtbox
		var id := hurtbox.get_instance_id()
		if _hit_ids.has(id):
			continue
		_hit_ids.append(id)

		var result := DamageResolver.resolve(attack_power, _attack.damage_multiplier, hurtbox.resistance)
		var info := {
			"amount": result.amount,
			"crit": result.crit,
			"from_position": global_position,
			"attack": _attack,
			"attack_kind": _attack.attack_kind,
			"source": source,
			"hitstop": _attack.hitstop,
			"shake": _attack.shake_strength,
			"stagger_frames": _attack.stagger_frames,
			"knockback_px": _attack.knockback_px,
			"hits_air": _attack.hits_air,
		}
		if hurtbox.receive_hit(info):
			hit_confirmed.emit(hurtbox.get_parent(), info)
