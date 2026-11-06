extends Node2D

@onready var label: Label = $Label


func setup(amount: int, is_crit: bool) -> void:
	label.text = str(amount) + ("!" if is_crit else "")
	label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25) if is_crit else Color(1, 1, 1))
	label.position = Vector2(-18, -14)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 52.0, 0.5)
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.chain().tween_callback(queue_free)
