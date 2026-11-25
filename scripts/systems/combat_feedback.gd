# 命中反馈四件套的统一入口：hitstop、白闪、击退（由受击方处理）、震屏、伤害数字。
class_name CombatFeedback
extends RefCounted

const DAMAGE_NUMBER := preload("res://scenes/ui/damage_number.tscn")
const HIT_SPARK := preload("res://assets/vfx/vfx_hit_spark_01.png")
const SLASH_ARC := preload("res://assets/vfx/kenney_slash_arc.png")
const IMPACT_RING := preload("res://assets/vfx/kenney_impact_ring.png")


static func hit(world: Node, at: Vector2, info: Dictionary, sprite: CanvasItem) -> void:
	HitFeedback.hitstop(float(info.get("hitstop", 0.06)))
	EventBus.request_shake.emit(float(info.get("shake", 1.0)), 0.08)
	numbers(world, at, info, sprite)


# 只出白闪、火花和伤害数字，不加 hitstop / 震屏。用于致死一击和死亡演出。
static func numbers(world: Node, at: Vector2, info: Dictionary, sprite: CanvasItem) -> void:
	_flash(sprite)

	if world != null and world.is_inside_tree():
		_spawn_spark(world, at, bool(info.get("crit", false)))
		var number := DAMAGE_NUMBER.instantiate()
		world.add_child(number)
		number.global_position = at
		number.setup(int(info.get("amount", 0)), bool(info.get("crit", false)))

	EventBus.damage_dealt.emit(info.get("source"), int(info.get("amount", 0)), bool(info.get("crit", false)))


static func _spawn_spark(world: Node, at: Vector2, is_crit: bool) -> void:
	var spark := Sprite2D.new()
	spark.texture = HIT_SPARK
	spark.global_position = at
	spark.z_index = 50
	spark.rotation = randf_range(-0.25, 0.25)
	spark.scale = Vector2(0.7, 0.7)
	spark.modulate = Color(1.0, 0.86, 0.35) if is_crit else Color.WHITE
	spark.add_to_group(&"hit_spark")
	world.add_child(spark)

	var tween := spark.create_tween()
	tween.set_parallel(true)
	tween.tween_property(spark, "scale", Vector2(1.35, 1.35), 0.16)
	tween.tween_property(spark, "modulate:a", 0.0, 0.16)
	tween.chain().tween_callback(spark.queue_free)

	if is_crit:
		_spawn_ring(world, at, Color(1.0, 0.82, 0.3, 0.8))


static func _spawn_ring(world: Node, at: Vector2, color: Color) -> void:
	var ring := Sprite2D.new()
	ring.texture = IMPACT_RING
	ring.texture_filter = 2
	ring.global_position = at
	ring.z_index = 45
	ring.scale = Vector2(0.45, 0.45)
	ring.modulate = color
	world.add_child(ring)

	var tween := ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector2(1.0, 1.0), 0.2)
	tween.tween_property(ring, "modulate:a", 0.0, 0.2)
	tween.chain().tween_callback(ring.queue_free)


# 出招时的斩击弧；轻击偏白，重击偏金。
static func attack_arc(world: Node, at: Vector2, facing: int, kind: int) -> void:
	if world == null or not world.is_inside_tree():
		return
	var arc := Sprite2D.new()
	arc.texture = SLASH_ARC
	arc.texture_filter = 2
	arc.global_position = at
	arc.z_index = 40
	arc.flip_h = facing < 0
	arc.scale = Vector2(1.0, 1.0)
	arc.rotation = deg_to_rad(-10.0 * facing)
	arc.modulate = Color(1.0, 0.85, 0.35, 0.9) \
		if kind == CombatTypes.AttackKind.HEAVY else Color(1.0, 0.9, 0.9, 0.85)
	world.add_child(arc)

	var tween := arc.create_tween()
	tween.set_parallel(true)
	tween.tween_property(arc, "scale", Vector2(1.45, 1.45), 0.16)
	tween.tween_property(arc, "modulate:a", 0.0, 0.16)
	tween.chain().tween_callback(arc.queue_free)


# 裂地斩的地面冲击波：横向拉伸的冲击环。
static func shockwave(world: Node, at: Vector2, facing: int) -> void:
	if world == null or not world.is_inside_tree():
		return
	var ring := Sprite2D.new()
	ring.texture = IMPACT_RING
	ring.texture_filter = 2
	ring.global_position = at
	ring.z_index = 40
	ring.flip_h = facing < 0
	ring.scale = Vector2(0.35, 0.18)
	ring.modulate = Color(1.0, 0.72, 0.32, 0.95)
	world.add_child(ring)

	var tween := ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector2(1.5, 0.5), 0.22)
	tween.tween_property(ring, "modulate:a", 0.0, 0.22)
	tween.chain().tween_callback(ring.queue_free)


# 蓄力完成：青色小光环提示。
static func charge_ready(world: Node, at: Vector2) -> void:
	if world == null or not world.is_inside_tree():
		return
	var ring := Sprite2D.new()
	ring.texture = IMPACT_RING
	ring.texture_filter = 2
	ring.global_position = at
	ring.z_index = 45
	ring.scale = Vector2(0.2, 0.2)
	ring.modulate = Color(0.55, 0.85, 1.0, 0.9)
	world.add_child(ring)

	var tween := ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector2(0.65, 0.65), 0.18)
	tween.tween_property(ring, "modulate:a", 0.0, 0.18)
	tween.chain().tween_callback(ring.queue_free)


static func _flash(sprite: CanvasItem) -> void:
	if not is_instance_valid(sprite):
		return
	sprite.self_modulate = Color(5, 5, 5, 1)
	var tween := sprite.create_tween()
	tween.tween_property(sprite, "self_modulate", Color.WHITE, 0.09)
