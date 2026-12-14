# 金币拾取物（定义 §7）：清房奖励散落的金币堆最小单位。
# 磁吸半径 120px，接触即入账 GameState.gold；纯距离判定，不依赖物理层。
# 代码自绘（金色菱形），美术替换时只换 _draw。
class_name GoldPickup
extends Node2D

## 磁吸半径（定义 §7）。
const MAGNET_RADIUS := 120.0
## 拾取判定距离。
const PICKUP_DISTANCE := 18.0
## 磁吸加速度。
const MAGNET_ACCEL := 2600.0

## 本枚金币面值。
var value := 1
## 磁吸速度（被吸时向玩家加速）。
var _magnet_velocity := Vector2.ZERO
var _collected := false


func _init(p_value := 1) -> void:
	value = p_value


func _ready() -> void:
	# 出生小弹跳：向随机方向弹出一点再落定（表现层）。
	var pop := Vector2(randf_range(-60.0, 60.0), randf_range(-90.0, -40.0))
	var tween := create_tween()
	tween.tween_property(self, "position", position + pop, 0.18) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position", position, 0.22) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _collected:
		return
	var player := GameState.player as Node2D
	if player == null:
		return
	var offset := player.global_position - global_position
	var distance := offset.length()
	if distance <= PICKUP_DISTANCE:
		collect()
		return
	if distance <= MAGNET_RADIUS:
		# 进入磁吸半径：向玩家加速。
		_magnet_velocity += offset.normalized() * MAGNET_ACCEL * delta
		global_position += _magnet_velocity * delta


## 入账并消失（测试可直接调用）。
func collect() -> void:
	if _collected:
		return
	_collected = true
	GameState.gold += value
	queue_free()


func _draw() -> void:
	# 金色菱形金币 + 高光点（占位美术）。
	var points := PackedVector2Array([
		Vector2(0, -7), Vector2(6, 0), Vector2(0, 7), Vector2(-6, 0),
	])
	draw_colored_polygon(points, Color(1.0, 0.85, 0.25))
	draw_circle(Vector2(-1.5, -2.5), 1.8, Color(1.0, 1.0, 0.85))
	draw_arc(Vector2.ZERO, 7.0, 0.0, TAU, 12, Color(0.72, 0.55, 0.1), 1.5, true)
