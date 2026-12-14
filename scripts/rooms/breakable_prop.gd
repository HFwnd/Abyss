# 可破坏物（定义 §8）：木箱占位，可被玩家攻击打破，掉 3–5 金币。
# 复用 Hurtbox + Health 组件；不参与 A*、无实体碰撞（打不挡路，打碎掉钱）。
class_name BreakableProp
extends Node2D

const CRATE_SIZE := Vector2(44, 44)

## 打破后掉落的金币总额（经济表：普通敌 3–5 金）。
@export var gold_reward := 4

var _health: Health
var _hurtbox: Hurtbox


func _ready() -> void:
	_health = Health.new()
	_health.max_health = 10
	_health.current_health = 10
	add_child(_health)
	_health.died.connect(_on_broken)

	_hurtbox = Hurtbox.new()
	_hurtbox.name = "Hurtbox"
	_hurtbox.health = _health
	_hurtbox.resistance = 0.0
	_hurtbox.enabled = true
	# 与敌人 Hurtbox 同层（16）：玩家攻击可命中；敌人攻击 mask=8 不会误伤木箱。
	_hurtbox.collision_layer = 16
	_hurtbox.collision_mask = 0
	add_child(_hurtbox)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = CRATE_SIZE
	shape.shape = rect
	_hurtbox.add_child(shape)
	_hurtbox.hit_received.connect(_on_hit)


func _on_hit(_info: Dictionary) -> void:
	# 受击抖动反馈。
	var tween := create_tween()
	tween.tween_property(self, "rotation_degrees", 4.0, 0.05)
	tween.tween_property(self, "rotation_degrees", -3.0, 0.07)
	tween.tween_property(self, "rotation_degrees", 0.0, 0.06)


func _on_broken() -> void:
	# 掉金币：总额拆成 1–3 枚散开。
	var remaining := gold_reward
	var drops := mini(remaining, 3)
	for i in drops:
		var pick := GoldPickup.new(maxi(1, remaining / drops))
		pick.position = position + Vector2(randf_range(-20.0, 20.0), randf_range(-30.0, -10.0))
		get_parent().add_child(pick)
		remaining -= pick.value
	queue_free()


func _draw() -> void:
	# 木箱占位：棕色方块 + 木纹与边框。
	var half := CRATE_SIZE * 0.5
	draw_rect(Rect2(-half, CRATE_SIZE), Color(0.55, 0.4, 0.24))
	draw_rect(Rect2(-half, CRATE_SIZE), Color(0.32, 0.22, 0.12), false, 3.0)
	draw_line(Vector2(-half.x, -half.y), Vector2(half.x, half.y), Color(0.4, 0.28, 0.15), 3.0)
	draw_line(Vector2(half.x, -half.y), Vector2(-half.x, half.y), Color(0.4, 0.28, 0.15), 3.0)
