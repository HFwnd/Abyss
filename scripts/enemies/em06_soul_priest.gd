# EM06 缚魂祭司：远程召唤型，保持 320–800px。
# 两招 = 灵魂弹(70，P04 缓慢追踪) / 召唤亡魂(30，一次召 2 只 EM03，场上上限 2；满上限只能放灵魂弹)。
# 状态机在 EnemyBase，本文件只写「怎么移动、选哪招」；正式美术已接入。
class_name SoulPriest
extends EnemyBase

const SUMMON_ENEMY_ID := &"EM03"
const SUMMON_OFFSET_X := 60.0

@export_group("缚魂祭司 AI")
@export var aggro_range := 800.0
## 出招距离上限（怪物表：攻击距离 800）。
@export var attack_range := 800.0
## 保持的最小水平距离（低于则后撤）。
@export var keep_distance := 320.0
## 召唤物场上存活上限。
@export var summon_limit := 2

var _summons: Array[EnemyBase] = []


func _init() -> void:
	enemy_id = &"em06_soul_priest"
	data_id = &"EM06"
	manifest_path = "res://assets/enemies/em06_soul_priest/animations/manifest.json"


func _alive_summons() -> int:
	var alive := 0
	for summon in _summons:
		if is_instance_valid(summon) and not summon.is_dead:
			alive += 1
	return alive


func _can_start_move(move: EnemyMoveData) -> bool:
	# 满上限时召唤不可用 → 加权池只剩灵魂弹。
	if move.id == "EM06-A2":
		return _alive_summons() < summon_limit
	return true


func _tick_state(delta: float) -> void:
	match state:
		AIState.IDLE, AIState.PATROL:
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
		velocity.x = move_toward(velocity.x, facing * move_speed, 1000.0 * delta)
	elif dist < keep_distance:
		_play(&"move")
		velocity.x = move_toward(velocity.x, -facing * move_speed, 1000.0 * delta)
	else:
		velocity.x = 0.0
		if not try_attack():
			_play(&"idle")


func _do_summon(move: EnemyMoveData) -> void:
	if move.id != "EM06-A2":
		return
	# 一次召唤 2 只 EM03（_can_start_move 已保证场上 < 2）。
	for offset_x in [-SUMMON_OFFSET_X, SUMMON_OFFSET_X]:
		var bat := EnemyRegistry.spawn(SUMMON_ENEMY_ID, get_parent(),
				global_position + Vector2(offset_x, 0), target)
		if bat != null:
			_summons.append(bat)
