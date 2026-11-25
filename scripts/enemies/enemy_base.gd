# 敌人共享基类：动画装配 / 受击反馈 / 死亡流程 / 三色预警 / 受击描边 / 接触判定。
# 子类只实现自己的 AI：重写 _tick_ai(delta)；受击与死亡走基类管线（参考 hound.gd）。
class_name EnemyBase
extends CharacterBody2D

enum Tier { NORMAL, ELITE, BOSS }

@export_group("身份")
@export var enemy_id: StringName = &"enemy"
@export var manifest_path := ""
@export var tier: Tier = Tier.NORMAL
@export_enum("Light", "Heavy", "Grab") var attack_kind: int = CombatTypes.AttackKind.LIGHT
@export_enum("Normal", "Hard", "Armor", "Invincible") var guard: int = CombatTypes.HurtGuard.NORMAL
@export var target: Node2D

@export_group("生存")
@export var max_health := 45
@export var contact_damage := 12
## 接触（攻击）判定盒尺寸与前偏移（x 按朝向镜像）。
@export var contact_hitbox_size := Vector2(64, 56)
@export var contact_hitbox_offset := Vector2(28, -30)
@export var contact_hitstop := 0.09
@export var contact_shake := 5.0
@export var gravity := 4000.0
@export var max_fall_speed := 1680.0

@export_group("受击")
@export var stagger_time := 0.25
## 受击击飞（x 为速度大小，按受击方向取反）。
@export var hurt_knockback := Vector2(180.0, -90.0)
## 受击期间水平减速度。
@export var hurt_decel := 1200.0

@export_group("死亡")
## 小怪死亡击飞（x 为速度大小，按击杀方向取反）。
@export var death_launch := Vector2(360.0, -700.0)
## 死亡击飞期间水平减速度。
@export var death_decel := 520.0
## 精英 / Boss 播完死亡动画后的停留时长。
@export var death_anim_delay := 0.8
@export var fade_delay := 0.3
@export var fade_time := 0.35

@export_group("表现")
## SpriteFrame 元数据缺失时的兜底偏移。
@export var sprite_fallback_offset := Vector2(0, -85)
## 打击数字 / 火花的锚点（相对原点）。
@export var feedback_anchor := Vector2(0, -60)
## 十字预警放在正前方的偏移（x 按朝向镜像）。
@export var telegraph_front_offset := Vector2(100, -70)

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health: Health = $Health
@onready var hitbox: Hitbox = $Hitbox
@onready var telegraph: Sprite2D = $Telegraph

var facing := 1
var is_dead := false

var _contact_data: AttackData
var _pending_death_info: Dictionary = {}
var _dead_landed := false
var _dead_fade_started := false
var _fade_tween: Tween
var _outline_material: ShaderMaterial


func _ready() -> void:
	add_to_group(&"enemy")
	var meta := SpriteFrameLoader.read_meta(manifest_path)
	sprite.sprite_frames = SpriteFrameLoader.build(manifest_path)
	sprite.offset = meta.get("offset", sprite_fallback_offset)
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

	# 接触攻击数据：全部来自导出参数，不再散落硬编码。
	_contact_data = AttackData.new()
	_contact_data.attack_kind = attack_kind
	_contact_data.damage_multiplier = 1.0
	_contact_data.hitbox_size = contact_hitbox_size
	_contact_data.hitbox_offset = contact_hitbox_offset
	_contact_data.hitstop = contact_hitstop
	_contact_data.shake_strength = contact_shake

	_apply_guard_outline()
	telegraph.visible = false
	_ensure_target()


func _physics_process(delta: float) -> void:
	# 复活检测：死亡期间血量被外部恢复为正数 → 复活，重新回到 AI 循环（正常游玩不会发生，供测试复位）。
	if is_dead and health.current_health > 0.0:
		_revive()
	if is_dead:
		# 死亡后由基类接管：击飞 / 落地 / 淡出，不再推进子类 AI。
		_tick_dead(delta)
	else:
		_ensure_target()
		_tick_ai(delta)

	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
	move_and_slide()
	sprite.flip_h = facing < 0


## 子类 AI 主循环：每物理帧调用一次，死亡后不再调用。
func _tick_ai(_delta: float) -> void:
	pass


# --- 通用辅助 -------------------------------------------------------------

func _ensure_target() -> void:
	if is_instance_valid(target):
		return
	target = get_tree().get_first_node_in_group(&"player")


func distance_to_target() -> float:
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


## 水平减速工具：受击 / 恢复 / 尸体滑行共用。
func decelerate(delta: float, amount: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, amount * delta)


# --- 攻击预警 -------------------------------------------------------------

func _show_telegraph() -> void:
	# 十字闪光放在怪物正前方，而不是头顶。
	telegraph.position = Vector2(facing * telegraph_front_offset.x, telegraph_front_offset.y)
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


# --- 受击与无敌描边 ---------------------------------------------------------

func _apply_guard_outline() -> void:
	var color := Color.WHITE
	var alpha := 0.0
	match guard:
		CombatTypes.HurtGuard.HARD:
			color = Color(0.35, 0.65, 1.0)
			alpha = 1.0
		CombatTypes.HurtGuard.ARMOR:
			color = Color(1.0, 0.85, 0.2)
			alpha = 1.0
		CombatTypes.HurtGuard.INVINCIBLE:
			color = Color(0.8, 0.4, 1.0)
			alpha = 1.0
	_outline_material.set_shader_parameter("outline_color", color)
	_outline_material.set_shader_parameter("outline_alpha", alpha)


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


# --- 受击与死亡管线 ---------------------------------------------------------

func _on_lethal_hit(info: Dictionary) -> void:
	_pending_death_info = info


func _on_hit_received(info: Dictionary) -> void:
	if is_dead:
		return
	CombatFeedback.hit(get_parent(), global_position + feedback_anchor, info, sprite)
	if not bool(info.get("stagger", true)):
		# 硬体 / 霸体：不掉硬直，只闪对应颜色的描边光。
		_flash_guard()
		return
	_on_stagger(info)


## 受击硬直入口：默认应用击飞；子类可重写（先切自己的受击状态再调 super）。
func _on_stagger(info: Dictionary) -> void:
	var direction := signf(global_position.x - (info.from_position as Vector2).x)
	if direction == 0.0:
		direction = -float(facing)
	velocity = Vector2(direction * hurt_knockback.x, hurt_knockback.y)


func _on_died() -> void:
	# 粘性守卫：死亡流程只走一次；血量被外部恢复时会先经 _revive() 复活，再重新走这里。
	if is_dead:
		return
	is_dead = true
	hitbox.deactivate()
	hurtbox.enabled = false
	_outline_material.set_shader_parameter("outline_alpha", 0.0)
	sprite.modulate = Color.WHITE
	_play(&"death", true)
	EventBus.enemy_died.emit(enemy_id, global_position)

	var info: Dictionary = _pending_death_info.duplicate()
	_pending_death_info.clear()
	if not info.is_empty():
		# 致死一击也要出伤害数字与火花。
		CombatFeedback.numbers(get_parent(), global_position + feedback_anchor, info, sprite)

	if tier == Tier.NORMAL:
		# 小怪：击飞，不进入慢动作；落地后淡出。
		var from := info.get("from_position", global_position) as Vector2
		var direction := signf(global_position.x - from.x)
		if direction == 0.0:
			direction = -float(facing)
		velocity = Vector2(direction * death_launch.x, death_launch.y)
		_dead_landed = false
		_dead_fade_started = false
	else:
		# 精英 / Boss：不击飞，完整播完死亡动画后再淡出。
		velocity = Vector2.ZERO
		_death_anim_then_fade()

	_on_death_started()


## 死亡入口钩子：子类用它切换到自己的死亡状态（如 Hound.AI.DEAD）。
func _on_death_started() -> void:
	pass


func _tick_dead(delta: float) -> void:
	if tier != Tier.NORMAL:
		velocity.x = 0.0
		return
	decelerate(delta, death_decel)
	if not _dead_landed and is_on_floor() and velocity.y >= 0.0:
		_dead_landed = true
		velocity = Vector2.ZERO
		_fade_and_free()


func _death_anim_then_fade() -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"death"):
		await sprite.animation_finished
	await get_tree().create_timer(death_anim_delay).timeout
	if is_instance_valid(self):
		_fade_and_free()


func _fade_and_free() -> void:
	if _dead_fade_started or not is_dead:
		return
	_dead_fade_started = true
	_fade_tween = create_tween()
	_fade_tween.tween_interval(fade_delay)
	_fade_tween.tween_property(sprite, "modulate:a", 0.0, fade_time)
	_fade_tween.tween_callback(queue_free)


## 外部把血量恢复为正数视为复活：清死亡状态、恢复受击盒与外观（正常游玩不会触发）。
func _revive() -> void:
	is_dead = false
	_dead_landed = false
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_dead_fade_started = false
	hurtbox.enabled = true
	sprite.modulate = Color.WHITE
	_apply_guard_outline()
