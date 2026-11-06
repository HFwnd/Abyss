# 摄像机震屏。强度按像素计，衰减到 0 后复位。
extends Camera2D

var _strength := 0.0
var _time_left := 0.0


func _ready() -> void:
	EventBus.request_shake.connect(shake)


func shake(strength: float, duration: float) -> void:
	_strength = maxf(_strength, strength)
	_time_left = maxf(_time_left, duration)


func _process(delta: float) -> void:
	if _time_left <= 0.0:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		offset = Vector2.ZERO
		_strength = 0.0
		return
	offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _strength
