# EM03 噬魂蝠：飞行单位（场景 gravity=0），悬浮正弦起伏。
# 两招 = 俯冲(60，空中朝玩家纵向俯冲) / 尖啸(40，3 发 P02 扇形 -15/0/+15)。
# 受击盒 flying=true：玩家攻击未标记 hits_air（如轻/重击）时免疫，空中攻击与下劈可命中。
# 状态机在 EnemyBase，本文件只写「怎么移动、选哪招」；正式美术已接入。
class_name SoulBat
extends EnemyBase

## 尖啸扇形三发角度（表注：扇形扩散）。
const FAN_ANGLES := [-15.0, 0.0, 15.0]
## 俯冲纵向速度。
const DIVE_VERTICAL_SPEED := 520.0

@export_group("噬魂蝠 AI")
@export var aggro_range := 960.0
## 俯冲触发水平距离（怪物表：攻击距离 320）。
@export var attack_range := 320.0
## 悬浮正弦起伏幅度(px) 与频率。
@export var hover_bob := 16.0
@export var hover_bob_speed := 2.0

var _hover_base_y := 0.0
var _time := 0.0


func _init() -> void:
	enemy_id = &"em03_soul_bat"
	data_id = &"EM03"
	manifest_path = "res://assets/enemies/em03_soul_bat/animations/manifest.json"


func _ready() -> void:
	super()
	# 悬浮基准取出生点高度（spawner 已把地面出生点上移 HOVER_HEIGHT）。
	_hover_base_y = global_position.y


func _tick_state(delta: float) -> void:
	_time += delta
	match state:
		AIState.IDLE, AIState.PATROL:
			# 悬浮：回正基准高度 + 正弦起伏（gravity=0，直接定位）。
			global_position.y = _hover_base_y + sin(_time * hover_bob_speed) * hover_bob
			_play(&"idle")
			velocity.x = 0.0
			if distance_to_target() <= aggro_range:
				_enter_state(AIState.CHASE)
		AIState.CHASE:
			_tick_hover_chase(delta)
		_:
			pass


func _tick_hover_chase(delta: float) -> void:
	if target == null:
		_enter_state(AIState.PATROL)
		return
	global_position.y = _hover_base_y + sin(_time * hover_bob_speed) * hover_bob
	var dx := target.global_position.x - global_position.x
	facing = 1 if dx >= 0.0 else -1
	if absf(dx) > attack_range:
		_play(&"move")
		velocity.x = move_toward(velocity.x, facing * move_speed, 1800.0 * delta)
	else:
		velocity.x = 0.0
		if not try_attack():
			_play(&"idle")


func _on_move_active(move: EnemyMoveData, hit_index: int) -> void:
	super(move, hit_index)
	# 俯冲：进入活跃段时朝玩家纵向俯冲（RECOVERY 由基类收纵向速度）。
	if move.id == "EM03-A1" and hit_index == 0 and target != null:
		var dy := target.global_position.y - global_position.y
		velocity.y = signf(dy) * DIVE_VERTICAL_SPEED


func _fire_move_projectile(move: EnemyMoveData) -> void:
	# 尖啸：一次发射 3 发 P02，角度 -15 / 0 / +15。
	if move.projectile_id == "":
		return
	var cfg := EnemyDataLibrary.get_projectile(StringName(move.projectile_id))
	if cfg.is_empty():
		push_warning("SoulBat: 投射物表没有 %s" % move.projectile_id)
		return
	var muzzle := global_position + Vector2(facing * maxf(move.hitbox_offset.x, 24.0), -44.0)
	for angle in FAN_ANGLES:
		_spawn_projectile(cfg, muzzle, Vector2(facing, 0), angle, move)
