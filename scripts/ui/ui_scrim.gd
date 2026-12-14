# 全屏压暗层（《设计文档》§14.1.1）：参数化 alpha（0.6 / 0.65 / 0.7 / 0.85）。
class_name UIScrim
extends ColorRect


func _init(alpha := UITheme.SCRIM.a) -> void:
	color = Color(UITheme.SCRIM.r, UITheme.SCRIM.g, UITheme.SCRIM.b, alpha)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


static func attach(parent: Control, alpha := UITheme.SCRIM.a) -> UIScrim:
	var scrim := UIScrim.new(alpha)
	parent.add_child(scrim)
	return scrim
