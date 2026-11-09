class_name Player
extends CharacterBody2D

const FEI_DODGE_SLOWMO := 0.35
const FEI_DODGE_TIME_SCALE := 0.35
const LING_BULLET_TIME := 0.9
const LING_BULLET_TIME_SCALE := 0.15

@export var movement: PlayerMovementData
@export var attack_set: AttackSet
@export var manifest_path := "res://assets/characters/ch01_fei/animations/manifest.json"
@export var attack_power := 20.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var state_machine: StateMachine = $StateMachine
@onready var hitbox: Hitbox = $AttackPivot/Hitbox
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health: Health = $Health
@onready var camera: Camera2D = $Camera2D

var facing := 1
var dashes := 2
var dash_recharge := 0.0
var exhausted_timer := 0.0
var coyote_timer := 0.0
var invuln_timer := 0.0
var jump_buffer := 0.0
var attack_buffer := 0.0
var heavy_buffer := 0.0
var dash_buffer := 0.0
var _light_hold_time := 0.0
var _light_hold_fired := false
var _light_press_grounded := false
var air_jumps_left := 0
var air_attack_available := true
var is_dead := false
var debug_invulnerable := false
var _dodge_slowmo_active := false
var _pending_death_info: Dictionary = {}
var current_attack: AttackData


func _ready() -> void:
	var meta := SpriteFrameLoader.read_meta(manifest_path)
	sprite.sprite_frames = SpriteFrameLoader.build(manifest_path)
	sprite.offset = meta.get("offset", Vector2(0, -85))
	sprite.play(&"idle")

	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	hurtbox.health = health
	hurtbox.hit_received.connect(_on_hit_received)
	hurtbox.dodged.connect(_on_dodged)
	hurtbox.lethal_hit.connect(_on_lethal_hit)
	hitbox.source = self

	dashes = movement.dash_count
	air_jumps_left = movement.max_air_jumps

	GameState.register_player(self)
	GameState.register_camera(camera)
	add_to_group(&"player")
	state_machine.setup(self)


func _unhandled_input(event: InputEvent) -> void:
	if is_dead and event.is_action_pressed(&"restart"):
		# 先标记输入已处理，再重载场景；重载后当前节点会被释放。
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()
		HitFeedback.reset_time_scale()
		get_tree().reload_current_scene()


func _physics_process(delta: float) -> void:
	if is_dead:
		# 死亡后仍要推进 Dead 状态：击飞、落地、解除慢镜头。
		state_machine.physics_update(delta)
		move_and_slide()
		return

	_update_timers(delta)
	_update_buffers(delta)
	state_machine.physics_update(delta)
	move_and_slide()
	_update_facing_visual()

	if global_position.y > 2400.0:
		health.take_damage(health.current_health, false, global_position)


func _update_timers(delta: float) -> void:
	invuln_timer = maxf(invuln_timer - delta, 0.0)
	health.invulnerable = invuln_timer > 0.0 or debug_invulnerable
	# 受击无敌期间降低人物透明度。
	sprite.modulate.a = 0.5 if health.invulnerable else 1.0

	if is_on_floor():
		coyote_timer = movement.coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)

	if dashes < movement.dash_count:
		if exhausted_timer > 0.0:
			exhausted_timer = maxf(exhausted_timer - delta, 0.0)
		else:
			dash_recharge += delta
			if dash_recharge >= movement.dash_recharge_time:
				dash_recharge -= movement.dash_recharge_time
				dashes += 1


func _update_buffers(delta: float) -> void:
	jump_buffer = maxf(jump_buffer - delta, 0.0)
	attack_buffer = maxf(attack_buffer - delta, 0.0)
	heavy_buffer = maxf(heavy_buffer - delta, 0.0)
	dash_buffer = maxf(dash_buffer - delta, 0.0)

	if Input.is_action_just_pressed(&"jump"):
		jump_buffer = movement.input_buffer
	if Input.is_action_just_pressed(&"dash"):
		dash_buffer = movement.input_buffer

	# 轻击键：地面短按释放 = 轻击；地面长按到阈值 = 重击。
	# 空中按下立即出空中攻击（长按不影响），保持空连手感。
	if Input.is_action_just_pressed(&"light"):
		_light_hold_time = 0.0
		_light_hold_fired = false
		_light_press_grounded = is_on_floor()
		if not _light_press_grounded:
			attack_buffer = movement.input_buffer
	elif Input.is_action_pressed(&"light") and _light_press_grounded:
		_light_hold_time += delta
		if not _light_hold_fired and _light_hold_time >= movement.heavy_hold_time:
			_light_hold_fired = true
			heavy_buffer = movement.input_buffer
	if Input.is_action_just_released(&"light"):
		# 长按已出重击时，松开不追加轻击。
		if _light_press_grounded and not _light_hold_fired:
			attack_buffer = movement.input_buffer
		_light_press_grounded = false
		_light_hold_fired = false

	# 调试别名：独立重击键。设计口径为重击走长按普攻，K / Y 保留给手感调试。
	if Input.is_action_just_pressed(&"heavy"):
		heavy_buffer = movement.input_buffer


func _update_facing_visual() -> void:
	sprite.flip_h = facing < 0


# --- 移动辅助 -------------------------------------------------------------

func input_axis() -> float:
	return Input.get_axis(&"move_left", &"move_right")


func is_down_held() -> bool:
	return Input.is_action_pressed(&"down")


func handle_horizontal(delta: float, ratio := 1.0) -> void:
	var axis := input_axis()
	if absf(axis) > 0.01:
		facing = 1 if axis > 0.0 else -1
		velocity.x = move_toward(velocity.x, axis * movement.run_speed * ratio, movement.acceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, movement.deceleration * delta)


func apply_gravity(delta: float, scale := 1.0) -> void:
	var g := movement.gravity * scale
	if velocity.y > 0.0:
		g *= movement.fall_gravity_scale
	velocity.y = minf(velocity.y + g * delta, movement.max_fall_speed)


func can_ground_jump() -> bool:
	return is_on_floor() or coyote_timer > 0.0


func do_ground_jump() -> void:
	velocity.y = movement.jump_velocity
	coyote_timer = 0.0
	jump_buffer = 0.0
	air_jumps_left = movement.max_air_jumps


func can_double_jump() -> bool:
	return air_jumps_left > 0


func do_double_jump() -> void:
	air_jumps_left -= 1
	velocity.y = movement.double_jump_velocity
	jump_buffer = 0.0
	# 二段跳重置空中平A：允许空中 A → 二段跳 → 再 A。
	air_attack_available = true


# 空中受身：重击击飞后按跳键恢复，不消耗二段跳次数。
func do_air_recover() -> void:
	velocity = Vector2(velocity.x * 0.3, -420.0)
	invuln_timer = maxf(invuln_timer, 0.25)
	air_attack_available = true


func consume_jump_buffer() -> bool:
	if jump_buffer <= 0.0:
		return false
	jump_buffer = 0.0
	return true


func consume_light() -> bool:
	if attack_buffer <= 0.0:
		return false
	attack_buffer = 0.0
	return true


func consume_heavy() -> bool:
	if heavy_buffer <= 0.0:
		return false
	heavy_buffer = 0.0
	return true


func wants_dash() -> bool:
	return dash_buffer > 0.0 and dashes > 0 and exhausted_timer <= 0.0


func consume_dash() -> bool:
	if dashes <= 0 or exhausted_timer > 0.0:
		return false
	dashes -= 1
	dash_buffer = 0.0
	dash_recharge = 0.0
	if dashes == 0:
		exhausted_timer = movement.dash_exhausted_lock
	invuln_timer = maxf(invuln_timer, movement.dash_invuln_delay + movement.dash_invuln_time)
	return true


func wants_air_attack() -> bool:
	return attack_buffer > 0.0


func air_attack_id() -> StringName:
	return &"down_slam" if Input.is_action_pressed(&"down") else &"air_attack"


func play_anim(anim: StringName, restart := false) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim):
		return
	if restart or sprite.animation != anim:
		sprite.play(anim)
	elif not sprite.is_playing():
		sprite.play(anim)


# --- 受击与死亡 -----------------------------------------------------------

func _on_hit_received(info: Dictionary) -> void:
	if is_dead:
		return
	CombatFeedback.hit(get_parent(), global_position + Vector2(0, -72), info, sprite)
	EventBus.player_hurt.emit(int(info.amount))
	invuln_timer = movement.hurt_invuln

	var direction := 1.0
	if info.has("from_position"):
		direction = signf(global_position.x - (info.from_position as Vector2).x)
		if direction == 0.0:
			direction = -float(facing)

	var kind: int = int(info.get("attack_kind", CombatTypes.AttackKind.LIGHT))
	match kind:
		CombatTypes.AttackKind.HEAVY:
			# 重击：击飞；升级二段跳后可在空中受身。
			state_machine.change_state(&"Hurt", {
				"knockback": Vector2(direction * 280.0, -720.0),
				"can_recover": true,
			})
		CombatTypes.AttackKind.GRAB:
			# 抓取：控制住，抓取结束后击飞。
			invuln_timer = maxf(invuln_timer, 0.5)
			state_machine.change_state(&"Grabbed", {
				"direction": direction,
				"duration": 0.5,
			})
		_:
			# 轻击：只出僵直，不击飞。
			state_machine.change_state(&"Hurt", {
				"knockback": Vector2(direction * 180.0, 0.0),
				"can_recover": false,
			})


# 闪避窗口内被敌人攻击判定命中：绋触发短暂慢动作，泠触发子弹时间。
func _on_dodged(_info: Dictionary) -> void:
	if is_dead or _dodge_slowmo_active:
		return
	if state_machine.current_name != &"Dash":
		return

	_dodge_slowmo_active = true
	var is_ling := GameState.current_character == &"ch02_ling"
	var duration := LING_BULLET_TIME if is_ling else FEI_DODGE_SLOWMO
	var scale := LING_BULLET_TIME_SCALE if is_ling else FEI_DODGE_TIME_SCALE

	EventBus.time_slow_started.emit(duration, scale, is_ling)
	HitFeedback.dodge_slowmo(duration, scale)
	await get_tree().create_timer(duration, true, false, true).timeout
	_dodge_slowmo_active = false


func _on_damaged(_amount: int, _is_crit: bool, _from: Vector2) -> void:
	pass


func _on_lethal_hit(info: Dictionary) -> void:
	_pending_death_info = info


func _on_died() -> void:
	if is_dead:
		return
	is_dead = true

	var had_hit := not _pending_death_info.is_empty()
	var launch := Vector2.ZERO
	if had_hit:
		# 死亡前最后一段伤害也要出数字和火花。
		CombatFeedback.numbers(get_parent(), global_position + Vector2(0, -72), _pending_death_info, sprite)
		var from := _pending_death_info.get("from_position", global_position) as Vector2
		var direction := signf(global_position.x - from.x)
		if direction == 0.0:
			direction = -float(facing)
		launch = Vector2(direction * 420.0, -900.0)
		HitFeedback.death_slowmo(0.3)
	_pending_death_info.clear()

	EventBus.player_died.emit()
	state_machine.change_state(&"Dead", {"launch": launch})
