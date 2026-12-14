# EM01 深渊猎犬（表驱动）：状态机在 EnemyBase，本文件只写「怎么移动、选哪招」。
# 两招 = 撕咬突进(70) / 扑击(30)，帧与判定盒来自《敌人招式帧表》。
class_name Hound
extends EnemyBase

## EM01-A2 扑击只在水平距离 ≥ 260 时可选（表注：中距离起手）。
const POUNCE_MIN_DISTANCE := 260.0

@export_group("猎犬 AI")
@export var patrol_speed := 120.0
@export var patrol_accel := 900.0
@export var aggro_range := 1040.0
## 触发出招的正面水平距离。
@export var attack_range := 300.0
@export var patrol_half_width := 160.0


func _init() -> void:
	# 基类导出参数的本类默认值（数值以场景设置为准）。
	enemy_id = &"em01_hound"
	data_id = &"EM01"
	manifest_path = "res://assets/enemies/em01_hound/animations/manifest.json"


func _default_state() -> AIState:
	return AIState.PATROL


func _tick_state(delta: float) -> void:
	if state == AIState.PATROL:
		_tick_patrol(delta)
	else:
		_tick_chase(delta)


func _tick_patrol(delta: float) -> void:
	_play(&"move")
	if global_position.x > home_x + patrol_half_width:
		patrol_dir = -1
	elif global_position.x < home_x - patrol_half_width:
		patrol_dir = 1
	facing = patrol_dir
	velocity.x = move_toward(velocity.x, patrol_dir * patrol_speed, patrol_accel * delta)

	if distance_to_target() <= aggro_range:
		_enter_state(AIState.CHASE)


func _tick_chase(delta: float) -> void:
	_play(&"move")
	if target == null:
		_enter_state(AIState.PATROL)
		return
	var dx := target.global_position.x - global_position.x
	facing = 1 if dx >= 0.0 else -1
	velocity.x = move_toward(velocity.x, facing * move_speed, 2600.0 * delta)

	if absf(dx) <= attack_range:
		try_attack()


func _can_start_move(move: EnemyMoveData) -> bool:
	# 扑击：仅水平距离 ≥ 260 时可选，否则只会用撕咬突进。
	if move.id == "EM01-A2":
		return horizontal_distance_to_target() >= POUNCE_MIN_DISTANCE
	return true
