# 全屏界面基类（20 / 25 / 30 层共用约定，《设计文档》§14.1）：
# 打开时 time_scale = 0（引用计数，支持叠加），关闭后 0.1 s 内战斗输入不响应；
# 进入 0.15 s 淡入 + 上移 12px，退出 0.10 s 淡出。
class_name UIOverlay
extends CanvasLayer

## 当前打开的全屏界面数；归零后才恢复 time_scale 并延迟 0.1 s。
static var _open_count := 0

signal closed()

## 覆写：按 Esc / B 能否关闭（三选一等「必须选 1」界面为 false）。
var closable_by_cancel := true
var is_open := false

var root: Control
var _content: Control


func _init(layer_value := 25) -> void:
	layer = layer_value
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)


## 由子类在 _build() 中搭内容；默认先铺 scrim。
func open() -> void:
	if is_open:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		push_error("UIOverlay.open()：无法获取 SceneTree，界面未打开")
		return
	# UIDirector 直接 new() 出来的界面没有父节点。场景装配期间根节点会拒绝同步 add_child，
	# 统一延迟挂载一帧；Tween 用 SceneTree 创建，不依赖节点是否已入树。
	if not is_inside_tree():
		tree.root.add_child.call_deferred(self)
	is_open = true
	_open_count += 1
	Engine.time_scale = 0.0
	Input.flush_buffered_events()

	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(_content)
	_build(_content)

	# 进入动效：0.15 s 淡入 + 上移 12px（time_scale = 0，走 ignore_time_scale）。
	var tween := tree.create_tween().set_ignore_time_scale(true)
	_content.modulate.a = 0.0
	_content.position = Vector2(0, 12)
	tween.set_parallel(true)
	tween.tween_property(_content, "modulate:a", 1.0, 0.15)
	tween.tween_property(_content, "position", Vector2.ZERO, 0.15)


func close() -> void:
	if not is_open:
		return
	is_open = false
	_open_count = maxi(0, _open_count - 1)
	var tree: SceneTree = get_tree() if is_inside_tree() else Engine.get_main_loop() as SceneTree
	if tree == null:
		closed.emit()
		queue_free()
		return
	if _open_count == 0:
		# 关闭后 0.1 s 内战斗输入不响应：time_scale 保持 0，用真实时间延迟恢复。
		var timer := tree.create_timer(0.1, true, false, true)
		timer.timeout.connect(func() -> void:
			if _open_count == 0:
				Engine.time_scale = 1.0
		)
	var tween := tree.create_tween().set_ignore_time_scale(true)
	tween.tween_property(_content, "modulate:a", 0.0, 0.10)
	tween.tween_callback(func() -> void:
		closed.emit()
		queue_free()
	)


func _build(content: Control) -> void:
	pass


## 取消键（Esc / 手柄 B）统一入口；不可关闭的界面覆写 _can_cancel 返回 false。
func _can_cancel() -> bool:
	return closable_by_cancel


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	var cancel := false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			cancel = true
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		cancel = true
	if cancel and _can_cancel():
		get_viewport().set_input_as_handled()
		close()
