# UI 主题 token 与样式工具（《设计文档》§14.1.2–14.1.4）。
# 所有局内界面共用：深灰底 + 2px 灰边框 + 米黄描边字；斜切 8px 由 B1 面板框贴图实现，
# B1 到位前用 StyleBoxFlat 圆角占位。新增界面禁止另起风格。
class_name UITheme
extends RefCounted

# --- 颜色 token ---
const PANEL_BG := Color(0.03, 0.04, 0.04, 0.96)
const SCRIM := Color(0, 0, 0, 0.65)
const BORDER := Color(0.45, 0.45, 0.45)
const BORDER_FOCUS := Color(0.96, 0.92, 0.82)
const TEXT := Color(0.96, 0.92, 0.82)
const TEXT_DIM := Color(0.62, 0.60, 0.54)
const ACCENT_GOLD := Color(0.85, 0.72, 0.35)
const DANGER := Color(0.78, 0.22, 0.18)
const OUTLINE := Color(0, 0, 0)

# --- 稀有度色 ---
const RARITY_COLORS := {
	&"普通": Color(0.72, 0.73, 0.70),
	&"稀有": Color(0.35, 0.65, 0.95),
	&"史诗": Color(0.68, 0.40, 0.90),
	&"传奇": Color(0.95, 0.72, 0.25),
}

# --- 字号（最小 16）---
const SIZE_H1 := 40
const SIZE_H2 := 28
const SIZE_BODY := 20
const SIZE_NOTE := 16
const SIZE_NUMBER := 18

const OUTLINE_SIZE := 2
const CORNER := 8  # 斜切角占位：圆角
const PADDING := 24


## 面板样式：panel_bg 0.96 + 2px 边框；focused 为米黄边框。
static func make_panel_style(focused := false, bg := PANEL_BG) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_border_width_all(2)
	style.border_color = BORDER_FOCUS if focused else BORDER
	style.set_corner_radius_all(CORNER)
	style.content_margin_left = PADDING
	style.content_margin_right = PADDING
	style.content_margin_top = PADDING
	style.content_margin_bottom = PADDING
	return style


## 描边文字标签：禁止无描边文字。
static func make_label(text: String, size: int, color := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", OUTLINE)
	label.add_theme_constant_override("outline_size", OUTLINE_SIZE + 1)
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## 主题色条（稀有度 / 装饰线）。
static func make_color_bar(color: Color, thickness := 4) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.custom_minimum_size = Vector2(0, thickness)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## 占位图标：数据表贴图未到时用稀有度色块 + 2px 描边表达。
static func make_icon_placeholder(size: Vector2, color: Color) -> Panel:
	var panel := Panel.new()
	panel.custom_minimum_size = size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = color.darkened(0.55)
	style.set_border_width_all(2)
	style.border_color = color
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	return panel


static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(StringName(rarity), RARITY_COLORS[&"普通"])
