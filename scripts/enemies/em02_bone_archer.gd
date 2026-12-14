# EM02 骨弓手：远程风筝 480–880px。两招 = 骨箭(70) / 三连射(30)，均发射 P01（三连射每段独立）。
# 状态机在 EnemyBase，本文件只写「怎么移动、选哪招」；正式美术已接入。
class_name BoneArcher
extends EnemyBase

@export_group("骨弓手 AI")
@export var aggro_range := 1280.0
## 出招距离上限（怪物表：攻击距离 880）。
@export var attack_range := 880.0
## 保持的最小水平距离（低于则后撤）。
@export var keep_distance := 480.0


func _init() -> void:
	enemy_id = &"em02_bone_archer"
	data_id = &"EM02"
	manifest_path = "res://assets/enemies/em02_bone_archer/animations/manifest.json"


func _tick_state(delta: float) -> void:
	match state:
		AIState.IDLE, AIState.PATROL:
			# 站桩警戒。
			_play(&"idle")
			velocity.x = 0.0
			if distance_to_target() <= aggro_range:
				_enter_state(AIState.CHASE)
		AIState.CHASE:
			_tick_kite(delta)
		_:
			pass


## 风筝：太远接近、太近后撤、射程内站定出招。
func _tick_kite(delta: float) -> void:
	if target == null:
		_enter_state(AIState.PATROL)
		return
	var dx := target.global_position.x - global_position.x
	var dist := absf(dx)
	facing = 1 if dx >= 0.0 else -1
	if dist > attack_range:
		_play(&"move")
		velocity.x = move_toward(velocity.x, facing * move_speed, 1600.0 * delta)
	elif dist < keep_distance:
		_play(&"move")
		velocity.x = move_toward(velocity.x, -facing * move_speed, 1600.0 * delta)
	else:
		velocity.x = 0.0
		if not try_attack():
			_play(&"idle")
