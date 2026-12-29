class_name UITheme
extends RefCounted
## Unified "Marudham Gold & Obsidian Glass" design system tokens and StyleBox builders.

const BG_OBSIDIAN: Color = Color(0.039, 0.055, 0.078, 0.84)
const BG_PANEL: Color = Color(0.047, 0.067, 0.094, 0.92)
const BG_GLASS: Color = Color(0.065, 0.094, 0.128, 0.56)
const BG_GLASS_LIGHT: Color = Color(0.110, 0.149, 0.196, 0.68)

const BORDER_SUBTLE: Color = Color(1.0, 1.0, 1.0, 0.14)
const BORDER_BRIGHT: Color = Color(1.0, 1.0, 1.0, 0.30)

const GOLD: Color = Color(0.957, 0.725, 0.259, 1.0)       # #F4B942
const GOLD_HOVER: Color = Color(1.0, 0.816, 0.420, 1.0)   # #FFD06B
const TEAL: Color = Color(0.184, 0.831, 0.784, 1.0)       # #2FD4C8
const GREEN: Color = Color(0.204, 0.780, 0.431, 1.0)      # #34C76E
const RED: Color = Color(0.878, 0.290, 0.247, 1.0)        # #E04A3F
const AMBER: Color = Color(0.961, 0.588, 0.176, 1.0)

const TEXT_PRIMARY: Color = Color(0.957, 0.965, 0.976, 1.0)
const TEXT_MUTED: Color = Color(0.608, 0.667, 0.733, 1.0)
const TEXT_DARK: Color = Color(0.078, 0.059, 0.016, 1.0)


static func make_panel(bg: Color = BG_OBSIDIAN, border: Color = BORDER_SUBTLE, radius: int = 14, border_w: int = 1, pad_x: float = 16.0, pad_y: float = 12.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func make_pill(bg: Color = BG_GLASS, border: Color = BORDER_SUBTLE, radius: int = 999, border_w: int = 1, pad_x: float = 14.0, pad_y: float = 6.0) -> StyleBoxFlat:
	return make_panel(bg, border, radius, border_w, pad_x, pad_y)


static func make_circle(bg: Color, border: Color, radius: int, border_w: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


static func style_primary_button(btn: Button, font_size: int = 16, radius: int = 12) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", make_panel(GOLD, GOLD, radius, 0, 18.0, 11.0))
	btn.add_theme_stylebox_override("hover", make_panel(GOLD_HOVER, GOLD_HOVER, radius, 0, 18.0, 11.0))
	btn.add_theme_stylebox_override("pressed", make_panel(Color(0.84, 0.62, 0.18, 1.0), GOLD, radius, 0, 18.0, 11.0))
	btn.add_theme_color_override("font_color", TEXT_DARK)
	btn.add_theme_color_override("font_hover_color", TEXT_DARK)
	btn.add_theme_color_override("font_pressed_color", TEXT_DARK)
	btn.add_theme_font_size_override("font_size", font_size)


static func style_secondary_button(btn: Button, font_size: int = 15, radius: int = 12) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", make_panel(Color(0.08, 0.11, 0.16, 0.78), BORDER_SUBTLE, radius, 1, 16.0, 10.0))
	btn.add_theme_stylebox_override("hover", make_panel(Color(0.14, 0.19, 0.25, 0.90), Color(GOLD.r, GOLD.g, GOLD.b, 0.65), radius, 1, 16.0, 10.0))
	btn.add_theme_stylebox_override("pressed", make_panel(Color(0.18, 0.23, 0.30, 0.96), GOLD, radius, 1, 16.0, 10.0))
	btn.add_theme_color_override("font_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", GOLD)
	btn.add_theme_color_override("font_pressed_color", GOLD)
	btn.add_theme_font_size_override("font_size", font_size)


static func style_ghost_button(btn: Button, font_size: int = 14, radius: int = 10) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", make_panel(Color(1, 1, 1, 0.04), BORDER_SUBTLE, radius, 1, 12.0, 8.0))
	btn.add_theme_stylebox_override("hover", make_panel(Color(1, 1, 1, 0.11), BORDER_BRIGHT, radius, 1, 12.0, 8.0))
	btn.add_theme_stylebox_override("pressed", make_panel(Color(GOLD.r, GOLD.g, GOLD.b, 0.18), GOLD, radius, 1, 12.0, 8.0))
	btn.add_theme_color_override("font_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	btn.add_theme_font_size_override("font_size", font_size)


static func style_menu_item(btn: Button, primary: bool = false) -> void:
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(236.0, 48.0)
	if primary:
		style_primary_button(btn, 17, 12)
	else:
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_stylebox_override("normal", make_panel(Color(0.05, 0.07, 0.10, 0.62), Color(1, 1, 1, 0.10), 12, 1, 20.0, 10.0))
		btn.add_theme_stylebox_override("hover", make_panel(Color(0.11, 0.15, 0.21, 0.84), Color(GOLD.r, GOLD.g, GOLD.b, 0.72), 12, 1, 20.0, 10.0))
		btn.add_theme_stylebox_override("pressed", make_panel(Color(GOLD.r, GOLD.g, GOLD.b, 0.24), GOLD, 12, 1, 20.0, 10.0))
		btn.add_theme_color_override("font_color", TEXT_PRIMARY)
		btn.add_theme_color_override("font_hover_color", GOLD)
		btn.add_theme_font_size_override("font_size", 16)


static func fade_in(ctrl: CanvasItem, duration: float = 0.22) -> void:
	if ctrl == null:
		return
	ctrl.visible = true
	ctrl.modulate.a = 0.0
	var tw: Tween = ctrl.create_tween()
	tw.tween_property(ctrl, "modulate:a", 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func fade_out(ctrl: CanvasItem, duration: float = 0.18) -> void:
	if ctrl == null or not ctrl.visible:
		return
	var tw: Tween = ctrl.create_tween()
	tw.tween_property(ctrl, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: ctrl.visible = false)
