# M0 敌人：深渊猎犬（冲锋型）。外观先用 skeleton 占位，后续换 ComfyUI 生成帧。
# 通用管线（动画 / 受击 / 死亡 / 预警 / 描边）在 EnemyBase，本文件只写猎犬自己的 AI。
class_name Hound
extends EnemyBase

enum AI { PATROL, CHASE, WINDUP, CHARGE, RECOVER, HURT, DEAD }

@export_group("猎犬 AI")
@export var chase_speed := 560.0
@export var chase_accel := 2600.0
@export var patrol_speed := 120.0
@export var patrol_accel := 900.0
@export var charge_speed := 900.0
@export var aggro_range := 1040.0
## 触发攻击的距离（正面水平距离）。
@export var attack_range := 300.0
@export var attack_cooldown := 1.2
@export var windup_time := 0.35
@export var charge_time := 0.30
@export var recover_time := 0.60
@export var recover_decel := 2200.0
@export var patrol_half_width := 160.0

var state: AI = AI.PATROL
var state_timer := 0.0
var cooldown_timer := 0.0
var home_x := 0.0
var patrol_dir := 1


func _init() -> void:
	# 基类导出参数的本类默认值。
	enemy_id = &"em01_hound"
	manifest_path = "res://assets/enemies/em01_hound/animations/manifest.json"


func _ready() -> void:
	super()
	home_x = global_position.x


func _tick_ai(delta: float) -> void:
	cooldown_timer = maxf(cooldown_timer - delta, 0.0)
	state_timer = maxf(state_timer - delta, 0.0)

	match state:
		AI.PATROL:
			_tick_patrol(delta)
		AI.CHASE:
			_tick_chase(delta)
		AI.WINDUP:
			_tick_windup()
		AI.CHARGE:
			_tick_charge()
		AI.RECOVER:
			_tick_recover(delta)
		AI.HURT:
			_tick_hurt(delta)
		AI.DEAD:
			# 死亡流程由 EnemyBase 接管，这里只是占位保持枚举完整。
			pass


func _tick_patrol(delta: float) -> void:
	_play(&"move")
	if global_position.x > home_x + patrol_half_width:
		patrol_dir = -1
	elif global_position.x < home_x - patrol_half_width:
		patrol_dir = 1
	facing = patrol_dir
	velocity.x = move_toward(velocity.x, patrol_dir * patrol_speed, patrol_accel * delta)

	if distance_to_target() <= aggro_range:
		_enter_chase()


func _tick_chase(delta: float) -> void:
	_play(&"move")
	if target == null:
		state = AI.PATROL
		return
	var dx := target.global_position.x - global_position.x
	facing = 1 if dx >= 0.0 else -1
	velocity.x = move_toward(velocity.x, facing * chase_speed, chase_accel * delta)

	if absf(dx) <= attack_range and cooldown_timer <= 0.0:
		state = AI.WINDUP
		state_timer = windup_time
		velocity.x = 0.0
		_show_telegraph()
		_play(&"telegraph", true)


func _tick_windup() -> void:
	velocity.x = 0.0
	var progress := 1.0 - state_timer / maxf(windup_time, 0.001)
	var pulse := 0.6 + 0.4 * absf(sin(progress * PI * 3.0))
	sprite.modulate.a = pulse
	if telegraph.visible:
		telegraph.modulate.a = pulse
	if state_timer <= 0.0:
		state = AI.CHARGE
		state_timer = charge_time
		telegraph.visible = false
		sprite.modulate = Color.WHITE
		hitbox.activate(_contact_data, facing, contact_damage)
		_play(&"attack", true)


func _tick_charge() -> void:
	velocity.x = facing * charge_speed
	if state_timer <= 0.0 or is_on_wall():
		hitbox.deactivate()
		state = AI.RECOVER
		state_timer = recover_time
		cooldown_timer = attack_cooldown


func _tick_recover(delta: float) -> void:
	decelerate(delta, recover_decel)
	if state_timer <= 0.0:
		_enter_chase()


func _tick_hurt(delta: float) -> void:
	decelerate(delta, hurt_decel)
	if state_timer <= 0.0:
		_enter_chase()


func _enter_chase() -> void:
	state = AI.CHASE
	telegraph.visible = false
	sprite.modulate = Color.WHITE
	_play(&"move")


func _on_stagger(info: Dictionary) -> void:
	# 先切受击状态，再应用基类击飞。
	state = AI.HURT
	state_timer = stagger_time
	hitbox.deactivate()
	telegraph.visible = false
	sprite.modulate = Color.WHITE
	super(info)
	_play(&"hurt", true)


func _on_death_started() -> void:
	state = AI.DEAD
