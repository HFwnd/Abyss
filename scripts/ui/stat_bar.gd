# 连续填充的 HUD 资源条：只使用像素素材包的外框，填充由 Godot 绘制并做平滑过渡。
class_name StatBar
extends Control

enum Orientation { HORIZONTAL, VERTICAL }

const FRAME_H_W := 48.0
const FRAME_H_H := 11.0
const FRAME_V_W := 10.0
const FRAME_V_H := 29.0

@export var frame_texture: Texture2D
@export var orientation := Orientation.HORIZONTAL
@export var fill_color := Color(0.78, 0.22, 0.18)
@export var label_text := "HP"
@export var show_numbers := true
## 每秒向目标值靠近的插值权重，越大越快。
@export var transition_speed := 8.0

var current_value := 0.0
var max_value := 100.0
var display_ratio := 0.0
var target_ratio := 0.0

@onready var label: Label = $Label


func _ready() -> void:
	_refresh_label()
	set_process(false)


func set_values(value: float, maximum: float) -> void:
	var new_max := maxf(maximum, 1.0)
	if is_equal_approx(value, current_value) and is_equal_approx(maximum, max_value):
		return
	current_value = value
	max_value = new_max
	target_ratio = clampf(value / new_max, 0.0, 1.0)
	_refresh_label()
	set_process(true)


func refresh_visual() -> void:
	_refresh_label()
	queue_redraw()


func _process(delta: float) -> void:
	if is_equal_approx(display_ratio, target_ratio):
		display_ratio = target_ratio
		queue_redraw()
		set_process(false)
		return

	var weight := clampf(transition_speed * delta, 0.0, 1.0)
	display_ratio = lerpf(display_ratio, target_ratio, weight)
	if absf(display_ratio - target_ratio) < 0.002:
		display_ratio = target_ratio
	queue_redraw()


func _refresh_label() -> void:
	if label == null:
		return
	if show_numbers:
		label.text = "%s  %d / %d" % [label_text, int(round(current_value)), int(round(max_value))]
	else:
		label.text = label_text


func _draw() -> void:
	# 填充在下，边框贴图盖在上层。
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.045, 0.045, 0.95))
	if display_ratio > 0.0:
		if orientation == Orientation.HORIZONTAL:
			_draw_fill_horizontal()
		else:
			_draw_fill_vertical()
	if frame_texture != null:
		draw_texture_rect(frame_texture, Rect2(Vector2.ZERO, size), false)


func _draw_fill_horizontal() -> void:
	# 外框 48×11：留出 3 px 外框，内部按 42×5 比例填充；形状保持长方形。
	var inner := Rect2(
		size.x * 3.0 / FRAME_H_W,
		size.y * 3.0 / FRAME_H_H,
		size.x * 42.0 / FRAME_H_W,
		size.y * 5.0 / FRAME_H_H
	)
	var width := inner.size.x * display_ratio
	if width <= 0.0:
		return

	var fill := Rect2(inner.position, Vector2(width, inner.size.y))
	draw_rect(fill, fill_color)
	draw_line(
		Vector2(fill.position.x, fill.position.y + 1.0),
		Vector2(fill.end.x, fill.position.y + 1.0),
		fill_color.lightened(0.4), 2.0
	)
	draw_line(
		Vector2(fill.position.x + 1.0, fill.end.y - 2.0),
		Vector2(fill.end.x - 1.0, fill.end.y - 2.0),
		fill_color.darkened(0.35), 2.0
	)


func _draw_fill_vertical() -> void:
	# 外框 10×29：左右留 2 px，底部向上填充。
	var inner := Rect2(
		size.x * 2.0 / FRAME_V_W,
		size.y * 2.0 / FRAME_V_H,
		size.x * 6.0 / FRAME_V_W,
		size.y * 25.0 / FRAME_V_H
	)
	var height := inner.size.y * display_ratio
	if height <= 0.0:
		return
	var top := inner.end.y - height
	var fill := Rect2(inner.position.x, top, inner.size.x, height)
	draw_rect(fill, fill_color)
	draw_rect(Rect2(fill.position, Vector2(2.0, fill.size.y)), fill_color.lightened(0.4))
	draw_rect(
		Rect2(Vector2(fill.end.x - 2.0, fill.position.y), Vector2(2.0, fill.size.y)),
		fill_color.darkened(0.35)
	)
