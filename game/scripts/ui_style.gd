extends RefCounted
# Compatibility layer. The look now lives in res://ui/xp_kit.gd (VeerKit) and
# res://ui/veer_theme.tres. Kept so older helpers and tests keep working.

const Kit = preload("res://ui/xp_kit.gd")

const TEXT := Color("#1A1A1A")
const DIM := Color("#5B5B5B")
const AMBER := Color("#D9701A")
const TERRA := Color("#B85A2E")
const WOOD_DARK := Color("#ECE9D8")
const WOOD := Color("#ECE9D8")
const WOOD_LIGHT := Color("#D4D0C8")
const BORDER := Color("#7F9DB9")

const FONT_REGULAR := "res://fonts/NotoSans-Regular.ttf"
const FONT_BOLD := "res://fonts/NotoSans-Bold.ttf"
const FONT_TELUGU := "res://fonts/NotoSansTelugu-Regular.ttf"
const FONT_HINDI := "res://fonts/NotoSansDevanagari-Regular.ttf"

static func font() -> Font:
	return Kit.font()

static func bold_font() -> Font:
	return Kit.bold_font()

static func make_theme() -> Theme:
	return Kit.theme()

static func label(text: String, size: int, color: Color) -> Label:
	return Kit.label(text, size, color)

static func panel(color := WOOD, border := BORDER, margin := 16) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.set_content_margin_all(margin)
	p.add_theme_stylebox_override("panel", sb)
	return p
