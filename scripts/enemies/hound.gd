# M0 敌人：深渊猎犬（冲锋型）。外观先用 skeleton 占位，后续换 ComfyUI 生成帧。
class_name Hound
extends CharacterBody2D

enum AI { PATROL, CHASE, WINDUP, CHARGE, RECOVER, HURT, DEAD }
enum Tier { NORMAL, ELITE, BOSS }

@export var manifest_path := "res://assets/enemies/em01_hound/animations/manifest.json"
@export var target: Node2D
@export var tier: Tier = Tier.NORMAL
@export_enum("Light", "Heavy", "Grab") var attack_kind: int = CombatTypes.AttackKind.LIGHT
@export_enum("Normal", "Hard", "Armor", "Invincible") var guard: int = CombatTypes.HurtGuard.NORMAL
@export var max_health := 45
@export var contact_damage := 12
@export var chase_speed := 560.0
@export var patrol_speed := 120.0
@export var charge_speed := 900.0
@export var aggro_range := 1040.0
@export var attack_cooldown := 1.2
@export var windup_time := 0.35
@export var charge_time := 0.30
@export var recover_time := 0.60
@export var stagger_time := 0.25
@export var gravity := 4000.0
@export var patrol_half_width := 160.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health: Health = $Health
@onready var hitbox: Hitbox = $Hitbox
@onready var telegraph: Sprite2D = $Telegraph

var facing := 1
var state: AI = AI.PATROL
var state_timer := 0.0
var cooldown_timer := 0.0
var home_x := 0.0
var patrol_dir := 1

var _contact_data: AttackData
var _pending_death_info: Dictionary = {}
var _dead_landed := false
var _dead_fade_started := false
var _outline_material: ShaderMaterial


func _ready() -> void:
	add_to_group(&"enemy")
	var meta := SpriteFrameLoader.read_meta(manifest_path)
	sprite.sprite_frames = SpriteFrameLoader.build(manifest_path)
	sprite.offset = meta.get("offset", Vector2(0, -85))
	_outline_material = ShaderMaterial.new()
	_outline_material.shader = preload("res://shaders/guard_outline.gdshader")
	sprite.material = _outline_material
	sprite.play(&"idle")

	health.max_health = max_health
	health.current_health = max_health
	health.died.connect(_on_died)
	hurtbox.health = health
	hurtbox.guard = guard
	hurtbox.hit_received.connect(_on_hit_received)
	hurtbox.lethal_hit.connect(_on_lethal_hit)
	hurtbox.guarded.connect(_on_guarded)
	hitbox.source = self
	home_x = global_position.x

	_contact_data = AttackData.new()
	_contact_data.attack_kind = attack_kind
	_contact_data.damage_multiplier = 1.0
	_contact_data.hitbox_size = Vector2(64, 56)
	_contact_data.hitbox_offset = Vector2(28, -30)
	_contact_data.hitstop = 0.09
	_contact_data.shake_strength = 5.0

	_apply_guard_outline()
	telegraph.visible = false

	if target == null:
		target = get_tree().get_first_node_in_group(&"player")
	if target == null:
		var players := get_tree().get_nodes_in_group(&"player")
		if not players.is_empty():
			target = players[0]


func _physics_process(delta: float) -> void:
	if target == null:
		var players := get_tree().get_nodes_in_group(&"player")
		if not players.is_empty():
			target = players[0]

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
			_tick_dead(delta)

	velocity.y = minf(velocity.y + gravity * delta, 1680.0)
	move_and_slide()
	sprite.flip_h = facing < 0


func _tick_patrol(delta: float) -> void:
	_play(&"move")
	if global_position.x > home_x + patrol_half_width:
		patrol_dir = -1
	elif global_position.x < home_x - patrol_half_width:
		patrol_dir = 1
	facing = patrol_dir
	velocity.x = move_toward(velocity.x, patrol_dir * patrol_speed, 900.0 * delta)

	if _player_distance() <= aggro_range:
		_enter_chase()


func _tick_chase(delta: float) -> void:
	_play(&"move")
	if target == null:
		state = AI.PATROL
		return
	var dx := target.global_position.x - global_position.x
	facing = 1 if dx >= 0.0 else -1
	velocity.x = move_toward(velocity.x, facing * chase_speed, 2600.0 * delta)

	if absf(dx) <= 300.0 and cooldown_timer <= 0.0:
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
	velocity.x = move_toward(velocity.x, 0.0, 2200.0 * delta)
	if state_timer <= 0.0:
		_enter_chase()


func _tick_hurt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
	if state_timer <= 0.0:
		_enter_chase()


func _enter_chase() -> void:
	state = AI.CHASE
	telegraph.visible = false
	sprite.modulate = Color.WHITE
	_play(&"move")


func _apply_guard_outline() -> void:
	var color := Color.WHITE
	var alpha := 0.0
	match guard:
		CombatTypes.HurtGuard.HARD:
			color = Color(0.35, 0.65, 1.0)
			alpha = 0.9
		CombatTypes.HurtGuard.ARMOR:
			color = Color(1.0, 0.85, 0.2)
			alpha = 0.95
		CombatTypes.HurtGuard.INVINCIBLE:
			color = Color(0.8, 0.4, 1.0)
			alpha = 1.0
	_outline_material.set_shader_parameter("outline_color", color)
	_outline_material.set_shader_parameter("outline_alpha", alpha)


func _show_telegraph() -> void:
	# 十字闪光放在怪物正前方，而不是头顶。
	telegraph.position = Vector2(facing * 100.0, -70.0)
	match attack_kind:
		CombatTypes.AttackKind.LIGHT:
			# 轻攻击：只有红色闪光。
			telegraph.visible = false
			sprite.modulate = Color(1.8, 0.4, 0.4)
		CombatTypes.AttackKind.HEAVY:
			# 重攻击：黄色十字闪光。
			telegraph.visible = true
			telegraph.modulate = Color(1.0, 0.85, 0.2, 1.0)
			sprite.modulate = Color(1.3, 1.2, 0.7)
		CombatTypes.AttackKind.GRAB:
			# 抓取：紫色十字闪光。
			telegraph.visible = true
			telegraph.modulate = Color(0.8, 0.35, 1.0, 1.0)
			sprite.modulate = Color(1.3, 0.8, 1.6)


func _player_distance() -> float:
	if target == null:
		return INF
	return global_position.distance_to(target.global_position)


func _play(anim: StringName, restart := false) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim):
		return
	if restart or sprite.animation != anim:
		sprite.play(anim)
	elif not sprite.is_playing():
		sprite.play(anim)


func _on_lethal_hit(info: Dictionary) -> void:
	_pending_death_info = info


func _on_hit_received(info: Dictionary) -> void:
	if state == AI.DEAD:
		return
	CombatFeedback.hit(get_parent(), global_position + Vector2(0, -60), info, sprite)
	if not bool(info.get("stagger", true)):
		_flash_guard()
		return
	state = AI.HURT
	state_timer = stagger_time
	hitbox.deactivate()
	telegraph.visible = false
	sprite.modulate = Color.WHITE

	var direction := signf(global_position.x - (info.from_position as Vector2).x)
	if direction == 0.0:
		direction = -float(facing)
	velocity = Vector2(direction * 180.0, -90.0)
	_play(&"hurt", true)


func _flash_guard() -> void:
	var color := Color.WHITE
	match guard:
		CombatTypes.HurtGuard.HARD:
			color = Color(0.5, 0.8, 2.2)
		CombatTypes.HurtGuard.ARMOR:
			color = Color(2.2, 1.8, 0.5)
		CombatTypes.HurtGuard.INVINCIBLE:
			color = Color(1.8, 0.7, 2.6)
	sprite.self_modulate = color
	var tween := create_tween()
	tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.14)


func _on_guarded(_info: Dictionary) -> void:
	# 无敌：紫色闪光，不扣血。
	sprite.self_modulate = Color(2.2, 0.9, 3.2)
	var tween := create_tween()
	tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.14)


func _on_died() -> void:
	if state == AI.DEAD:
		return
	state = AI.DEAD
	hitbox.deactivate()
	hurtbox.enabled = false
	sprite.modulate = Color.WHITE
	_play(&"death", true)
	EventBus.enemy_died.emit(&"em01_hound", global_position)

	var info: Dictionary = _pending_death_info.duplicate()
	_pending_death_info.clear()
	if not info.is_empty():
		# 致死一击也要出伤害数字与火花。
		CombatFeedback.numbers(get_parent(), global_position + Vector2(0, -60), info, sprite)

	if tier == Tier.NORMAL:
		# 小怪：击飞，不进入慢动作；落地后淡出。
		var from := info.get("from_position", global_position) as Vector2
		var direction := signf(global_position.x - from.x)
		if direction == 0.0:
			direction = -float(facing)
		velocity = Vector2(direction * 360.0, -700.0)
		_dead_landed = false
		_dead_fade_started = false
	else:
		# 精英 / Boss：不击飞，完整播完死亡动画后再淡出。
		velocity = Vector2.ZERO
		_death_anim_then_fade()


func _tick_dead(delta: float) -> void:
	if tier != Tier.NORMAL:
		velocity.x = 0.0
		return
	velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
	if not _dead_landed and is_on_floor() and velocity.y >= 0.0:
		_dead_landed = true
		velocity = Vector2.ZERO
		_fade_and_free()


func _death_anim_then_fade() -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"death"):
		await sprite.animation_finished
	await get_tree().create_timer(0.8).timeout
	if is_instance_valid(self):
		_fade_and_free()


func _fade_and_free() -> void:
	if _dead_fade_started:
		return
	_dead_fade_started = true
	var tween := create_tween()
	tween.tween_interval(0.3)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)
