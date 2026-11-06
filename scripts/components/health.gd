class_name Health
extends Node

signal damaged(amount: int, is_crit: bool, from_position: Vector2)
signal died()

@export var max_health := 100
@export var invulnerable := false

var current_health := 0


func _ready() -> void:
	current_health = max_health


func take_damage(amount: int, is_crit := false, from_position := Vector2.ZERO) -> bool:
	if invulnerable or current_health <= 0:
		return false
	current_health = maxi(0, current_health - amount)
	damaged.emit(amount, is_crit, from_position)
	if current_health == 0:
		died.emit()
	return true


func heal(amount: int) -> void:
	current_health = mini(max_health, current_health + maxi(0, amount))


func ratio() -> float:
	return float(current_health) / float(maxi(1, max_health))
