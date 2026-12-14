# 地图选路浮层（《设计文档》§14.9 / §14.3）：层 25，MapView 选路模式。
# 必须选出边后才能继续；回车确认（v0.66 A）后调用 RunManager.enter_node。
class_name MapRouteOverlay
extends UIOverlay

var _map_view: MapView
var _confirmed := false


func _init() -> void:
	super(25)
	closable_by_cancel = false


func _build(content: Control) -> void:
	UIScrim.attach(content, 0.65)

	_map_view = MapView.new()
	_map_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_view.offset_left = (1920.0 - MapView.AREA_SIZE.x) * 0.5
	_map_view.offset_right = _map_view.offset_left + MapView.AREA_SIZE.x
	_map_view.offset_top = 180
	_map_view.offset_bottom = 180 + MapView.AREA_SIZE.y
	content.add_child(_map_view)
	_map_view.setup(RunManager.graph, MapView.Mode.ROUTE, RunManager.current_node_id, RunManager.visited_path)
	_map_view.route_confirmed.connect(_on_route_confirmed)

	var hint := UITheme.make_label("WASD / ↑↓ 选择 · 回车 确认（必须选出边）", UITheme.SIZE_BODY, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -70
	hint.offset_bottom = -30
	content.add_child(hint)


func _on_route_confirmed(node_id: int) -> void:
	if _confirmed:
		return
	_confirmed = true
	RunManager.enter_node(node_id)
	close()


## 必须选 1 条出边：Esc / B / M 一律吞掉，不提供关闭入口。
func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if not is_open:
		return
	var blocked := false
	if event.is_action_pressed(&"inventory") or event.is_action_pressed(&"map"):
		blocked = true
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		blocked = true
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		blocked = true
	if blocked:
		get_viewport().set_input_as_handled()
