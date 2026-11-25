# Buff 栏：只显示实际存在的 buff，不留空槽位；按获得顺序从上到下排列。
class_name BuffBar
extends VBoxContainer


func add_buff(texture: Texture2D, duration: float) -> BuffIcon:
	var icon := _make_icon()
	add_child(icon)
	icon.setup(texture, duration)
	return icon


func clear_buffs() -> void:
	for child in get_children():
		child.queue_free()


# 用代码搭一个 BuffIcon（图标 + 剩余时间环由 BuffIcon._draw 绘制），不再依赖单独的场景文件。
func _make_icon() -> BuffIcon:
	var icon := BuffIcon.new()
	icon.custom_minimum_size = Vector2(40, 40)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rect := TextureRect.new()
	rect.name = &"Icon"
	rect.position = Vector2(5, 5)
	rect.size = Vector2(30, 30)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.add_child(rect)
	return icon
