extends RefCounted
# Shared look: dark wood, turmeric and terracotta, with Noto fonts and Telugu/Hindi fallbacks.

const TEXT := Color(0.97, 0.93, 0.84)
const DIM := Color(0.74, 0.64, 0.52)
const AMBER := Color(0.98, 0.76, 0.3)
const TERRA := Color(0.8, 0.4, 0.24)
const WOOD_DARK := Color(0.13, 0.085, 0.055)
const WOOD := Color(0.2, 0.13, 0.08)
const WOOD_LIGHT := Color(0.3, 0.19, 0.11)
const BORDER := Color(0.55, 0.36, 0.2)

const FONT_REGULAR := "res://fonts/NotoSans-Regular.ttf"
const FONT_BOLD := "res://fonts/NotoSans-Bold.ttf"
const FONT_TELUGU := "res://fonts/NotoSansTelugu-Regular.ttf"
const FONT_HINDI := "res://fonts/NotoSansDevanagari-Regular.ttf"

static var _font: Font = null
static var _bold: Font = null

static func font() -> Font:
	if _font == null:
		_font = _make_font(FONT_REGULAR)
	return _font

static func bold_font() -> Font:
	if _bold == null:
		_bold = _make_font(FONT_BOLD)
	return _bold

static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Font:
			return res
	# Works even if the .ttf has not been imported by the editor yet.
	if FileAccess.file_exists(path):
		var ff := FontFile.new()
		if ff.load_dynamic_font(path) == OK:
			return ff
	return null

static func _make_font(path: String) -> Font:
	var base := _load_font(path)
	if base == null:
		base = ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = base
	var extra: Array[Font] = []
	for p in [FONT_TELUGU, FONT_HINDI]:
		var f := _load_font(p)
		if f != null:
			extra.append(f)
	fv.fallbacks = extra
	return fv

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 18
	t.set_stylebox("normal", "Button", _box(Color(0.25, 0.16, 0.095), Color(0.56, 0.38, 0.2)))
	t.set_stylebox("hover", "Button", _box(Color(0.36, 0.22, 0.12), AMBER))
	t.set_stylebox("pressed", "Button", _box(Color(0.55, 0.28, 0.16), AMBER))
	t.set_stylebox("disabled", "Button", _box(Color(0.15, 0.11, 0.08), Color(0.28, 0.22, 0.16)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.92, 0.72))
	t.set_color("font_pressed_color", "Button", AMBER)
	t.set_color("font_disabled_color", "Button", DIM)
	t.set_stylebox("normal", "LineEdit", _box(Color(0.11, 0.075, 0.05), BORDER, 8))
	t.set_stylebox("focus", "LineEdit", _box(Color(0.13, 0.085, 0.055), AMBER, 8))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.62, 0.52, 0.42))
	t.set_color("caret_color", "LineEdit", AMBER)
	t.set_stylebox("slider", "HSlider", _box(Color(0.11, 0.075, 0.05), BORDER, 4))
	t.set_stylebox("grabber_area", "HSlider", _box(TERRA, TERRA, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(AMBER, AMBER, 4))
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_hover_color", "CheckButton", Color(1.0, 0.92, 0.72))
	t.set_color("font_pressed_color", "CheckButton", TEXT)
	t.set_color("font_hover_pressed_color", "CheckButton", Color(1.0, 0.92, 0.72))
	t.set_color("font_color", "Label", TEXT)
	return t

static func panel(color := WOOD, border := BORDER, margin := 16) -> PanelContainer:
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

static func _box(color: Color, border: Color, margin := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(margin)
	return sb
