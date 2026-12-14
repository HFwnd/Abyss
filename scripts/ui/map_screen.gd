# 地图界面（《设计文档》§14.4 v0.51）：M 打开，层级 20，独立全屏界面。
# 无侧栏，图区 1800 × 820 / y=140，MapView 只读模式；关闭：M / Esc / 手柄 B（手柄 Esc 等价）。
class_name MapScreen
extends UIOverlay

const AREA_VIEW := Vector2(1800, 820)
const AREA_Y := 140.0

var _map_view: MapView


func _init() -> void:
	super(20)


func _build(content: Control) -> void:
	UIScrim.attach(content, 0.7)

	# 顶部：标题 + 右侧进度与主角名（共性要求）。
	var header := HBoxContainer.new()
	header.position = Vector2(60, 40)
	header.size = Vector2(1800, 60)
	var title := UITheme.make_label("地图", UITheme.SIZE_H1)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var node := RunManager.current_node()
	var progress := "尚未开局"
	if node != null:
		progress = "Act %d · 第 %d / %d 列" % [RunManager.act_index + 1, node.column + 1, RunManager.graph.column_count()]
	var info := UITheme.make_label("%s · %s" % [progress, _character_name()],
		UITheme.SIZE_NOTE, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(info)
	content.add_child(header)

	# 图区 1800 × 820 / y=140（查看模式尺寸）。
	_map_view = MapView.new()
	_map_view.position = Vector2(60, AREA_Y)
	_map_view.set_area_size(AREA_VIEW)
	content.add_child(_map_view)
	if RunManager.graph != null:
		_map_view.setup(RunManager.graph, MapView.Mode.VIEW, RunManager.current_node_id, RunManager.visited_path)


func _character_name() -> String:
	return GameState.character_display_name()


## M（map 动作）/ Esc / 手柄 B 关闭。
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"map"):
		get_viewport().set_input_as_handled()
		close()
		return
	super(event)
