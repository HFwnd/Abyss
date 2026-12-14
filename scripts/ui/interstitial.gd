# 幕间插页（《设计文档》§14.11）：全屏底图叠 70% 黑；幕名 72px + 碎片文本 24px。
# 前 3 s 防误触；任意键 0.2 s 淡出并推进下一幕；不显示数值与按钮。
class_name Interstitial
extends UIOverlay

## 幕名与碎片文本（《设计文档》§B1 主题草案 +「世界观碎片」LF01 / LF04 / LF11）。
const ACT_INFO := [
	{"name": "Act 1 · 苔藓废墟", "fragment": "绋被家族选为祭品的夜晚。"},
	{"name": "Act 2 · 织网者巢穴", "fragment": "深渊每次下潜都会重新排列。"},
	{"name": "Act 3 · 记忆缝合殿堂", "fragment": "缝合者试图修复破碎的灵魂。"},
]

const INPUT_LOCK_SECONDS := 3.0

var _act_index := 0
var _elapsed := 0.0
var _confirmed := false


func setup_act(p_act_index: int) -> void:
	_act_index = clampi(p_act_index, 0, ACT_INFO.size() - 1)


func _build(content: Control) -> void:
	UIScrim.attach(content, 0.7)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.01, 0.01, 0.015, 1.0)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	content.add_child(backdrop)
	# 插页底图 assets/ui/interstitial/ 美术未到，B1 出图后替换为 TextureRect。

	var info: Dictionary = ACT_INFO[_act_index]
	var act_name := UITheme.make_label(info.name, 72, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	act_name.set_anchors_preset(Control.PRESET_TOP_WIDE)
	act_name.offset_top = 380 - 60
	act_name.offset_bottom = 380 + 40
	content.add_child(act_name)

	var fragment := UITheme.make_label(info.fragment, UITheme.SIZE_BODY + 4, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	fragment.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fragment.offset_left = 360
	fragment.offset_right = -360
	fragment.offset_top = 500
	fragment.offset_bottom = 560
	content.add_child(fragment)

	var hint := UITheme.make_label("按任意键继续", UITheme.SIZE_NOTE, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -400
	hint.offset_top = -80
	hint.offset_right = -40
	hint.offset_bottom = -40
	content.add_child(hint)


func _process(delta: float) -> void:
	_elapsed += delta


func _unhandled_input(event: InputEvent) -> void:
	# 前 3 s 内不接受按键，防误触；之后任意键推进。
	if event is InputEventKey and not event.pressed:
		return
	if event is InputEventMouseButton and not event.pressed:
		return
	if _elapsed < INPUT_LOCK_SECONDS or _confirmed:
		return
	get_viewport().set_input_as_handled()
	_confirmed = true
	RunManager.advance_act()
	close()
