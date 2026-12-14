# Boss 血条（《设计文档》§14.10）：层 6，底部居中 900 × 28（y=1000）。
# 双色条：暗红延迟条 0.4 s 追平 + 亮红当前条；阶段分隔 2px；转阶段闪烁 + 阶段文字 1.2 s。
# 精英显示 120 × 10 简化条跟随头顶。绘制由内部 Painter Control 承担（CanvasLayer 不可绘制）。
class_name BossHealthBar
extends CanvasLayer

const BAR_SIZE := Vector2(900, 28)
const BAR_Y := 1000.0

var _painter: BarPainter


func _ready() -> void:
	layer = 6
	_painter = BarPainter.new()
	_painter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_painter)


func show_boss(p_name: String, p_max_hp: int, p_phases := 2) -> void:
	_painter.show_boss(p_name, p_max_hp, p_phases)


func set_hp(value: int) -> void:
	_painter.set_hp(value)


func notify_phase(text: String) -> void:
	_painter.notify_phase(text)


func hide_bar() -> void:
	_painter.hide_bar()


func set_elite_ratio(enemy: Node2D, ratio: float) -> void:
	_painter.set_elite_ratio(enemy, ratio)


class BarPainter extends Control:
	const BAR_SIZE := Vector2(900, 28)
	const BAR_Y := 1000.0

	var boss_name := ""
	var max_hp := 1
	var current_hp := 1
	var phase_count := 2
	var _displayed_hp := 1
	var _phase_text := ""
	var _phase_timer := 0.0
	var _flash_timer := 0.0
	var _fade := 0.0
	var _visible_target := false
	var _font: Font
	var _elites := {}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_font = ThemeDB.fallback_font

	func show_boss(p_name: String, p_max_hp: int, p_phases := 2) -> void:
		boss_name = p_name
		max_hp = maxi(1, p_max_hp)
		current_hp = max_hp
		_displayed_hp = max_hp
		phase_count = maxi(1, p_phases)
		_visible_target = true

	func set_hp(value: int) -> void:
		current_hp = clampi(value, 0, max_hp)

	func notify_phase(text: String) -> void:
		_phase_text = text
		_phase_timer = 1.2
		_flash_timer = 0.3

	func hide_bar() -> void:
		_visible_target = false

	func set_elite_ratio(enemy: Node2D, ratio: float) -> void:
		if not is_instance_valid(enemy):
			return
		_elites[enemy] = clampf(ratio, 0.0, 1.0)

	func _process(delta: float) -> void:
		var speed := max_hp / 0.4
		if _displayed_hp > current_hp:
			_displayed_hp = maxf(current_hp, _displayed_hp - speed * delta)
		else:
			_displayed_hp = current_hp
		_phase_timer = maxf(_phase_timer - delta, 0.0)
		_flash_timer = maxf(_flash_timer - delta, 0.0)
		var target := 1.0 if _visible_target else 0.0
		_fade = move_toward(_fade, target, delta / 0.2)
		queue_redraw()

	func _draw() -> void:
		if _fade <= 0.0:
			return
		var origin := Vector2((1920.0 - BAR_SIZE.x) * 0.5, BAR_Y)
		var alpha := _fade

		# Boss 名 28px，血条上方 8px。
		var name_size := _font.get_string_size(boss_name, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.SIZE_H2)
		draw_string_outline(_font, origin + Vector2((BAR_SIZE.x - name_size.x) * 0.5, -8), boss_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.SIZE_H2, 3, Color(0, 0, 0, alpha))
		draw_string(_font, origin + Vector2((BAR_SIZE.x - name_size.x) * 0.5, -8), boss_name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.SIZE_H2, UITheme.TEXT * Color(1, 1, 1, alpha))

		# 底框 + 双色条。
		var flash := _flash_timer > 0.0
		var frame_color := Color(1.0, 0.95, 0.85) if flash else UITheme.BORDER
		draw_rect(Rect2(origin, BAR_SIZE), Color(0.10, 0.04, 0.04, 0.95 * alpha))
		var delayed_ratio := float(_displayed_hp) / float(max_hp)
		draw_rect(Rect2(origin + Vector2(2, 2), Vector2((BAR_SIZE.x - 4) * delayed_ratio, BAR_SIZE.y - 4)),
			Color(0.42, 0.10, 0.08, alpha))
		var ratio := float(current_hp) / float(max_hp)
		draw_rect(Rect2(origin + Vector2(2, 2), Vector2((BAR_SIZE.x - 4) * ratio, BAR_SIZE.y - 4)),
			Color(0.78, 0.22, 0.18, alpha))
		draw_rect(Rect2(origin, BAR_SIZE), frame_color * Color(1, 1, 1, alpha), false, 2.0)

		# 阶段分隔：2 阶段 50%；3 阶段 66% / 33%。
		var separators: Array[float] = []
		if phase_count == 3:
			separators = [2.0 / 3.0, 1.0 / 3.0]
		elif phase_count > 1:
			separators = [0.5]
		for s in separators:
			var x := origin.x + BAR_SIZE.x * s
			draw_line(Vector2(x, origin.y), Vector2(x, origin.y + BAR_SIZE.y), Color(0.96, 0.92, 0.82, alpha), 2.0)

		# 转阶段文字。
		if _phase_timer > 0.0 and not _phase_text.is_empty():
			var text_size := _font.get_string_size(_phase_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.SIZE_H2)
			var pos := origin + Vector2((BAR_SIZE.x - text_size.x) * 0.5, -56)
			draw_string_outline(_font, pos, _phase_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.SIZE_H2, 4, Color(0, 0, 0, alpha))
			draw_string(_font, pos, _phase_text, HORIZONTAL_ALIGNMENT_LEFT, -1, UITheme.SIZE_H2, UITheme.TEXT * Color(1, 1, 1, alpha))

		# 精英简化条 120 × 10，跟随头顶；失效引用自动移除。
		for enemy in _elites.keys():
			if not is_instance_valid(enemy):
				_elites.erase(enemy)
				continue
			var enemy_pos: Vector2 = (enemy as Node2D).get_global_transform_with_canvas().origin
			var elite_rect := Rect2(enemy_pos + Vector2(-60, -130), Vector2(120, 10))
			var elite_ratio: float = _elites[enemy]
			draw_rect(elite_rect, Color(0.10, 0.04, 0.04, 0.9 * alpha))
			draw_rect(Rect2(elite_rect.position + Vector2(1, 1), Vector2(118.0 * elite_ratio, 8)),
				Color(0.78, 0.22, 0.18, alpha))
			draw_rect(elite_rect, UITheme.BORDER * Color(1, 1, 1, alpha), false, 1.0)
