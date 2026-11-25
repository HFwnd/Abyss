# Buff 图标：图标外圈黄色进度环表示剩余时间（参考绝区零）。
class_name BuffIcon
extends Control

var icon: Texture2D
var duration := 1.0
var remaining := 1.0
var _expired := false

@onready var icon_rect: TextureRect = $Icon


func setup(texture: Texture2D, seconds: float) -> void:
	icon = texture
	duration = maxf(seconds, 0.001)
	remaining = duration
	_expired = false
	if icon_rect != null:
		icon_rect.texture = texture
	queue_redraw()


func _process(delta: float) -> void:
	if _expired:
		return
	remaining = maxf(remaining - delta, 0.0)
	queue_redraw()
	if remaining <= 0.0:
		_expired = true
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.2)
		tween.tween_callback(queue_free)


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 2.0
	# 深色底盘 + 暗色环。
	draw_circle(center, radius - 1.0, Color(0.02, 0.03, 0.04, 0.82))
	draw_arc(center, radius, 0.0, TAU, 40, Color(0.08, 0.08, 0.08, 0.95), 3.0, true)

	# 黄色剩余时间环。
	var ratio := clampf(remaining / duration, 0.0, 1.0)
	if ratio > 0.0:
		draw_arc(
			center,
			radius,
			-PI * 0.5,
			-PI * 0.5 + TAU * ratio,
			40,
			Color(1.0, 0.82, 0.2, 1.0),
			3.0,
			true
		)
