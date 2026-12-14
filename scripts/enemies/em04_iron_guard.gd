# EM04 铁壳守卫：正面受击减伤 50%（盾），破韧后盾永久破碎（背击不受减免）。
# 两招 = 盾撞(60) / 重砸(40，生成 P03 贴地震波，可跳过)。
# 状态机在 EnemyBase，本文件只写「怎么移动、选哪招」；正式美术已接入。
class_name IronGuard
extends EnemyBase

## 正面减伤比例（怪物表：正面减伤 0.5）。
const SHIELD_REDUCTION := 0.5
## P03 贴地：震波中心 y = 地面 - 16。
const SEISMIC_GROUND_OFFSET := 16.0

@export_group("铁壳守卫 AI")
@export var aggro_range := 880.0
@export var attack_range := 140.0

## 盾是否还竖着：破韧后永久 false。
var shield_up := true


func _init() -> void:
	enemy_id = &"em04_iron_guard"
	data_id = &"EM04"
	manifest_path = "res://assets/enemies/em04_iron_guard/animations/manifest.json"


func _ready() -> void:
	super()
	hurtbox.reduction_override = Callable(self, "_shield_reduction")


## 动态减伤钩子：正面（攻击来源在 facing 一侧）且有盾时减伤 50%。
func _shield_reduction(info: Dictionary) -> float:
	if not shield_up:
		return 0.0
	var from := info.get("from_position", global_position) as Vector2
	if signf(from.x - global_position.x) == float(facing):
		return SHIELD_REDUCTION
	return 0.0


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
	if absf(dx) > attack_range:
		_play(&"move")
		velocity.x = move_toward(velocity.x, facing * move_speed, 1400.0 * delta)
	else:
		velocity.x = 0.0
		if not try_attack():
			_play(&"idle")


func _on_guard_broken() -> void:
	# 破韧：盾永久破碎。
	shield_up = false


func _fire_move_projectile(move: EnemyMoveData) -> void:
	# 重砸：P03 震地波，贴地飞行（y = 地面 - 16）。
	if move.projectile_id == "":
		return
	var cfg := EnemyDataLibrary.get_projectile(StringName(move.projectile_id))
	if cfg.is_empty():
		push_warning("IronGuard: 投射物表没有 %s" % move.projectile_id)
		return
	var muzzle := global_position + Vector2(facing * maxf(move.hitbox_offset.x, 24.0), 0.0)
	# 向下打射线找地面。
	var query := PhysicsRayQueryParameters2D.create(muzzle, muzzle + Vector2(0, 2000), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	var ground_y := global_position.y if hit.is_empty() else float(hit.position.y)
	muzzle.y = ground_y - SEISMIC_GROUND_OFFSET
	_spawn_projectile(cfg, muzzle, Vector2(facing, 0), 0.0, move)
