# 敌方投射物（P01–P04，参数来自《投射物表》enemy_projectiles.json）。
# Area2D layer=128 / mask=8：只检测玩家 Hurtbox。命中结算与 Hitbox 一致：
# amount = 怪物基础伤害 × 招式倍率（DamageResolver），info 透传 attack / stagger_frames / knockback_px。
class_name Projectile
extends Area2D

@export var source: Node2D

# 《投射物表》参数（setup 时由 EnemyDataLibrary 填入）。
var projectile_id := ""
var speed := 480.0
var size := Vector2(16, 16)
var lifetime := 2.0
var pierce := false
var homing := false
var homing_deg_per_sec := 0.0
var despawn_on_hit := true
## 屏外指示（本期只做「飞出相机不销毁」，HUD 箭头 TODO）。
var offscreen_indicator := false

var direction := Vector2.RIGHT
var base_damage := 0.0
var _move: EnemyMoveData
var _life_timer := 0.0
var _hit_ids: Array[int] = []

@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	area_entered.connect(_on_area_entered)


## cfg：EnemyDataLibrary.get_projectile(id) 的原始行；move：发射招式（提供倍率与 AttackData）。
func setup(cfg: Dictionary, move: EnemyMoveData, from: Node2D, damage: float,
		dir: Vector2, angle_deg := 0.0) -> void:
	projectile_id = String(cfg.get("id", ""))
	speed = float(cfg.get("speed", 480.0))
	size = Vector2(float(cfg.get("width", 16)), float(cfg.get("height", 16)))
	lifetime = float(cfg.get("lifetime", 2.0))
	pierce = bool(cfg.get("pierce", false))
	homing = bool(cfg.get("homing", false))
	homing_deg_per_sec = float(cfg.get("homing_deg_per_sec", 0))
	despawn_on_hit = bool(cfg.get("despawn_on_hit", true))
	offscreen_indicator = bool(cfg.get("offscreen_indicator", false))

	source = from
	_move = move
	base_damage = damage
	direction = dir.normalized().rotated(deg_to_rad(angle_deg))

	var rect := _shape.shape as RectangleShape2D
	if rect != null:
		# sub_resource 在同场景多实例间共享，改尺寸前必须复制。
		rect = rect.duplicate() as RectangleShape2D
		_shape.shape = rect
		rect.size = size
	queue_redraw()


func _physics_process(delta: float) -> void:
	# P04 灵魂弹：每秒最多转 homing_deg_per_sec 度朝玩家追踪。
	if homing and homing_deg_per_sec > 0.0:
		var target := get_tree().get_first_node_in_group(&"player") as Node2D
		if target != null:
			var desired := (target.global_position - global_position).angle()
			var current := direction.angle()
			var max_step := deg_to_rad(homing_deg_per_sec) * delta
			direction = direction.rotated(clampf(wrapf(desired - current, -PI, PI), -max_step, max_step))

	global_position += direction * speed * delta

	_life_timer += delta
	if _life_timer >= lifetime:
		# 飞出相机也不提前销毁，寿命到了才回收；HUD 屏外箭头 TODO。
		queue_free()


func _draw() -> void:
	# 占位渲染：随元素着色的实心矩形，正式美术到位后替换。
	var color := Color(0.85, 0.75, 0.4)
	if _move != null:
		match _move.element:
			"法术":
				color = Color(0.65, 0.45, 1.0)
			"物理":
				color = Color(0.8, 0.7, 0.5)
	draw_rect(Rect2(-size * 0.5, size), color)


func _on_area_entered(area: Area2D) -> void:
	if not (area is Hurtbox):
		return
	var hurtbox := area as Hurtbox
	var id := hurtbox.get_instance_id()
	if _hit_ids.has(id):
		return
	_hit_ids.append(id)

	if _move == null:
		return
	var attack := _move.attack_data
	var result := DamageResolver.resolve(base_damage, _move.damage_multiplier, hurtbox.resistance)
	var info := {
		"amount": result.amount,
		"crit": result.crit,
		"from_position": global_position,
		"attack": attack,
		"attack_kind": _move.attack_kind,
		"source": source,
		"hitstop": attack.hitstop,
		"shake": attack.shake_strength,
		"stagger_frames": attack.stagger_frames,
		"knockback_px": attack.knockback_px,
		"hits_air": attack.hits_air,
	}
	if hurtbox.receive_hit(info) and despawn_on_hit and not pierce:
		queue_free()
