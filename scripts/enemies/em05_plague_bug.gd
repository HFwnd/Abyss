# EM05 腐爆虫：自爆型。两招 = 冲撞(80) / 自爆(20，280×280 中心判定)。
# 自爆命中或落空都立即自毁（不走击飞）；启动期可击杀打断（硬直不打断，死亡流程自然接管）。
# 状态机在 EnemyBase，本文件只写「怎么移动、选哪招」；正式美术已接入。
class_name PlagueBug
extends EnemyBase

## 冲撞触发距离（贴脸判定 + 200px 前冲足够够到）。
const RAM_DISTANCE := 120.0
## 自爆起爆距离。
const BLAST_DISTANCE := 200.0

@export_group("腐爆虫 AI")
@export var aggro_range := 1200.0


func _init() -> void:
	enemy_id = &"em05_plague_bug"
	data_id = &"EM05"
	manifest_path = "res://assets/enemies/em05_plague_bug/animations/manifest.json"


func _tick_state(delta: float) -> void:
	match state:
		AIState.IDLE, AIState.PATROL:
			_play(&"idle")
			velocity.x = 0.0
			if distance_to_target() <= aggro_range:
				_enter_state(AIState.CHASE)
		AIState.CHASE:
			_tick_chase(delta)
		_:
			pass


func _tick_chase(delta: float) -> void:
	if target == null:
		_enter_state(AIState.PATROL)
		return
	var dx := target.global_position.x - global_position.x
	facing = 1 if dx >= 0.0 else -1
	_play(&"move")
	velocity.x = move_toward(velocity.x, facing * move_speed, 3200.0 * delta)
	if horizontal_distance_to_target() <= BLAST_DISTANCE:
		try_attack()


func _can_start_move(move: EnemyMoveData) -> bool:
	match move.id:
		"EM05-A1":
			return horizontal_distance_to_target() <= RAM_DISTANCE
		"EM05-A2":
			return horizontal_distance_to_target() <= BLAST_DISTANCE
		_:
			return true


func _should_interrupt_move() -> bool:
	# 自爆启动期不被硬直打断；被击杀则由死亡流程打断。
	if current_move != null and current_move.id == "EM05-A2" and move_phase == MovePhase.STARTUP:
		return false
	return true


func _on_move_hit_confirmed(_target: Node, _info: Dictionary) -> void:
	# 自爆命中 → 立即自毁（不走击飞）。
	if current_move != null and current_move.id == "EM05-A2":
		die_instantly()


func _on_move_end(move: EnemyMoveData) -> void:
	# 自爆落空也自毁（recovery=0，招式结束即爆）。
	if move.id == "EM05-A2" and not is_dead:
		die_instantly()
