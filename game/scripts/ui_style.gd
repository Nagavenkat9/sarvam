extends RefCounted
# Shared look for the grey-box UI: dark panels, amber accent, readable buttons.

const TEXT := Color(0.96, 0.95, 0.92)
const DIM := Color(0.6, 0.6, 0.66)
const AMBER := Color(1.0, 0.82, 0.45)

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	t.set_stylebox("normal", "Button", _box(Color(0.2, 0.2, 0.24), Color(0.45, 0.45, 0.5)))
	t.set_stylebox("hover", "Button", _box(Color(0.28, 0.28, 0.33), Color(0.6, 0.6, 0.66)))
	t.set_stylebox("pressed", "Button", _box(Color(0.38, 0.32, 0.2), Color(0.8, 0.65, 0.35)))
	t.set_stylebox("disabled", "Button", _box(Color(0.14, 0.14, 0.16), Color(0.25, 0.25, 0.28)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	return t

static func panel(color: Color, border := Color(0.35, 0.35, 0.4), margin := 16) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(margin)
	p.add_theme_stylebox_override("panel", sb)
	return p

static func label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func _box(color: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	return sb
