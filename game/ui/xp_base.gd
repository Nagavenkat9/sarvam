extends RefCounted
# VeerOS kit base: colors, theme, fonts, box props, icon drawing, strings.
# Used by res://ui/xp_kit.gd (widgets and factory functions).

const Box = preload("res://ui/xp_box.gd")
const Icons = preload("res://ui/xp_icons.gd")
const Strings = preload("res://ui/xp_strings.gd")
const THEME_PATH := "res://ui/veer_theme.tres"
const FONT_REGULAR := "res://fonts/NotoSans-Regular.ttf"
const FONT_BOLD := "res://fonts/NotoSans-Bold.ttf"
const FONT_TELUGU := "res://fonts/NotoSansTelugu-Regular.ttf"
const FONT_HINDI := "res://fonts/NotoSansDevanagari-Regular.ttf"

const C_TITLE_TOP := Color("#0997FF")
const C_TITLE_MID := Color("#0053EE")
const C_TITLE_BOT := Color("#0144D0")
const C_FACE := Color("#ECE9D8")
const C_FACE_DARK := Color("#D4D0C8")
const C_BTN_BORDER := Color("#003C74")
const C_SEL := Color("#316AC5")
const C_TASKBAR := Color("#245EDC")
const C_START := Color("#3C9A3C")
const C_BALLOON := Color("#FFFFE1")
const C_PANEL_TOP := Color("#7BA2E7")
const C_PANEL_BOT := Color("#6375D6")
const C_TEXT := Color("#1A1A1A")
const C_DIM := Color("#5B5B5B")
const C_WHITE := Color("#FFFFFF")
const C_LINK := Color("#0A3D91")
const C_ORANGE := Color("#D9701A")
const C_GREEN := Color("#2E8B2E")
const C_RED := Color("#C62828")
const C_INPUT_BORDER := Color("#7F9DB9")
const C_HOVER_BLUE := Color("#E8F1FB")

static var _theme: Theme = null
static var _font: Font = null
static var _bold: Font = null
static var _bold_italic: Font = null
static var _tex_cache := {}

static func T(key: String) -> String:
	return Strings.T(key)

static func npc_name(name: String) -> String:
	return Strings.npc_name(name)

static func Tf(key: String, args: Array) -> String:
	return Strings.Tf(key, args)

# --- Theme and fonts ---

static func theme() -> Theme:
	if _theme == null:
		if ResourceLoader.exists(THEME_PATH):
			var res = load(THEME_PATH)
			if res is Theme:
				_theme = res
		if _theme == null:
			_theme = _build_theme()
		_font = _theme.default_font
	return _theme

static func font() -> Font:
	if _font == null:
		theme()
	if _font == null:
		_font = _make_font(FONT_REGULAR)
	return _font

static func bold_font() -> Font:
	if _bold == null:
		_bold = _make_font(FONT_BOLD)
	return _bold

static func bold_italic_font() -> Font:
	if _bold_italic == null:
		var fv := FontVariation.new()
		fv.base_font = _load_font(FONT_BOLD)
		if fv.base_font == null:
			fv.base_font = ThemeDB.fallback_font
		var extra: Array[Font] = []
		for p in [FONT_TELUGU, FONT_HINDI]:
			var f := _load_font(p)
			if f != null:
				extra.append(f)
		fv.fallbacks = extra
		fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.18, 1), Vector2.ZERO)
		_bold_italic = fv
	return _bold_italic

static func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Font:
			return res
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

static func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = _make_font(FONT_REGULAR)
	t.default_font_size = 14
	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_color", "LineEdit", C_TEXT)
	t.set_color("caret_color", "LineEdit", C_TEXT)
	t.set_color("font_selected_color", "LineEdit", Color.WHITE)
	t.set_color("selection_color", "LineEdit", C_SEL)
	t.set_color("font_placeholder_color", "LineEdit", Color("#787878"))
	t.set_stylebox("normal", "LineEdit", _flat_box(Color.WHITE, C_INPUT_BORDER, 1, 0, 5, 3))
	t.set_stylebox("focus", "LineEdit", _flat_box(Color.WHITE, Color("#316AC5"), 1, 0, 5, 3))
	t.set_stylebox("read_only", "LineEdit", _flat_box(Color("#ECE9D8"), C_INPUT_BORDER, 1, 0, 5, 3))
	t.set_stylebox("panel", "TooltipPanel", _flat_box(C_BALLOON, Color.BLACK, 1, 0, 6, 4))
	t.set_color("font_color", "TooltipLabel", Color.BLACK)
	t.set_font_size("font_size", "TooltipLabel", 13)
	return t

static func _flat_box(bg: Color, border: Color, bw: int, radius: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	return sb

# --- Box helpers ---

static func box_props(d: Dictionary) -> Dictionary:
	var p := {}
	var r = d.get("r", 0)
	var rr := [0.0, 0.0, 0.0, 0.0]
	if r is Array:
		for i in mini(4, r.size()):
			rr[i] = float(r[i])
	else:
		for i in 4:
			rr[i] = float(r)
	p["r_tl"] = rr[0]
	p["r_tr"] = rr[1]
	p["r_br"] = rr[2]
	p["r_bl"] = rr[3]
	var top: Color = d.get("top", C_FACE)
	var bot: Color = d.get("bottom", top)
	p["col_top"] = top
	p["col_bottom"] = bot
	if d.has("mid"):
		p["col_mid"] = d["mid"]
		p["mid_pos"] = float(d.get("mid_pos", 0.5))
	else:
		p["col_mid"] = Color(0, 0, 0, 0)
	p["border_col"] = d.get("border", Color(0, 0, 0, 0))
	p["border_w"] = float(d.get("border_w", 1.0 if d.has("border") else 0.0))
	p["border2_col"] = d.get("border2", Color(0, 0, 0, 0))
	p["border2_w"] = float(d.get("border2_w", 1.0 if d.has("border2") else 0.0))
	p["glow_col"] = d.get("glow", Color(0, 0, 0, 0))
	p["glow_w"] = float(d.get("glow_w", 0.0))
	p["gloss_col"] = d.get("gloss", Color(1, 1, 1, 0.0))
	p["gloss_h"] = float(d.get("gloss_h", 0.0))
	p["gloss_radius"] = float(d.get("gloss_r", 0.0))
	p["focus"] = 1.0 if bool(d.get("focus", false)) else 0.0
	p["focus_inset"] = float(d.get("focus_inset", 3.0))
	p["focus_col"] = d.get("focus_col", Color(0, 0, 0, 1))
	p["top_line"] = float(d.get("top_line", 0.0))
	p["top_line_col"] = d.get("top_line_col", Color(1, 1, 1, 1))
	p["alpha"] = float(d.get("alpha", 1.0))
	p["dim"] = float(d.get("dim", 0.0))
	return p

static func box(d: Dictionary) -> Control:
	var b = Box.new()
	b.set_props(box_props(d))
	return b

static func draw_icon(ci: CanvasItem, kind: String, rect: Rect2, extra := {}) -> void:
	var ex := {"font": font(), "bold": bold_font()}
	for k in extra:
		ex[k] = extra[k]
	Icons.draw(ci, kind, rect, ex)

static func progress_palette(name: String) -> Array:
	match name:
		"blue":
			return [Color("#8FD0FF"), Color("#2A6FD8"), Color("#143A86")]
		"yellow":
			return [Color("#FFE97A"), Color("#E0A21E"), Color("#8A5A0A")]
		"red":
			return [Color("#FF9A8A"), Color("#D32F2F"), Color("#8E1B12")]
		"gold":
			return [Color("#FFF2A8"), Color("#E0A21E"), Color("#8A5A0A")]
		_:
			return [Color("#9BEA7A"), Color("#2E9E2E"), Color("#1B6B2C")]

static func play_sfx(sfx_name: String, db := -6.0) -> void:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var snd = (loop as SceneTree).root.get_node_or_null("Sound")
		if snd != null:
			snd.play_sfx(sfx_name, db)

# --- Simple factories ---

static func label(text: String, size := 14, color := C_TEXT, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", bold_font())
	return l

static func title_label(text: String) -> Label:
	var l := label(text, 13, Color.WHITE, true)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l

static func spacer(w := 0.0, h := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func dim_layer(alpha := 0.35, color := Color(0, 0, 0)) -> ColorRect:
	var d := ColorRect.new()
	d.color = Color(color.r, color.g, color.b, alpha)
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_STOP
	return d

static func text_box(opts := {}) -> LineEdit:
	var e := LineEdit.new()
	e.add_theme_font_override("font", font())
	e.add_theme_font_size_override("font_size", int(opts.get("size", 14)))
	e.custom_minimum_size = Vector2(float(opts.get("w", 0.0)), float(opts.get("h", 24.0)))
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if opts.has("placeholder"):
		e.placeholder_text = str(opts["placeholder"])
	if opts.has("max_length"):
		e.max_length = int(opts["max_length"])
	return e

static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func _check_tex(kind: String) -> ImageTexture:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var disabled := kind.ends_with("_disabled")
	var radio := kind.begins_with("radio")
	var on := kind.contains("checked") and not kind.contains("unchecked")
	var border := Color("#9A9A9A") if disabled else Color("#7F9DB9")
	var fill := Color("#E8E6DC") if disabled else Color("#FFFFFF")
	var mark := Color("#9A9A9A") if disabled else Color("#1E5FC4")
	if radio:
		for y in 16:
			for x in 16:
				var d: float = Vector2(x - 7.5, y - 7.5).length()
				if d <= 7.2:
					var c := fill
					if d > 6.1:
						c = border
					elif d > 5.0:
						c = fill.darkened(0.10)
					img.set_pixel(x, y, c)
		if on:
			for y in 16:
				for x in 16:
					var d: float = Vector2(x - 7.5, y - 7.5).length()
					if d <= 3.3:
						img.set_pixel(x, y, mark)
	else:
		for y in 16:
			for x in 16:
				if x >= 2 and x <= 13 and y >= 2 and y <= 13:
					var c := fill
					if x == 2 or x == 13 or y == 2 or y == 13:
						c = border
					elif x == 3 or y == 3:
						c = Color("#D4D0C8") if not disabled else Color("#DCDAD2")
					img.set_pixel(x, y, c)
		if on:
			for y in 16:
				for x in 16:
					var p := Vector2(x + 0.5, y + 0.5)
					var d1 := _seg_dist(p, Vector2(4.2, 8.4), Vector2(6.8, 11.2))
					var d2 := _seg_dist(p, Vector2(6.8, 11.2), Vector2(12.0, 4.6))
					if minf(d1, d2) <= 1.15:
						img.set_pixel(x, y, mark)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[kind] = tex
	return tex

static func _grabber_tex(kind: String) -> ImageTexture:
	var key := "grabber_" + kind
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img := Image.create(11, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var top := Color("#FFFFFF")
	var bot := Color("#C9DFF7")
	var edge := Color("#2B5C9E")
	if kind == "hover":
		top = Color("#FFFFFF")
		bot = Color("#9CCBF8")
		edge = Color("#0A3D91")
	elif kind == "disabled":
		top = Color("#F0F0F0")
		bot = Color("#C8C8C8")
		edge = Color("#8A8A8A")
	for y in 20:
		for x in 11:
			var dx: float = absf(x - 5.0)
			var dy: float = absf(y - 9.5)
			var inside := true
			if dx > 2.5 and dy > 6.5:
				inside = (dx - 2.5) * (dx - 2.5) + (dy - 6.5) * (dy - 6.5) <= 9.0
			if not inside:
				continue
			var is_edge: bool = x == 0 or x == 10 or y == 0 or y == 19
			if dx > 2.5 and dy > 6.5 and (dx - 2.5) * (dx - 2.5) + (dy - 6.5) * (dy - 6.5) > 5.5:
				is_edge = true
			var c: Color
			if is_edge:
				c = edge
			else:
				var t: float = float(y) / 19.0
				c = top.lerp(bot, t)
				if y >= 2 and y <= 6 and x >= 2 and x <= 8:
					c = c.lightened(0.2)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

static func check_box(text: String, opts := {}) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = text
	cb.focus_mode = Control.FOCUS_ALL
	cb.add_theme_font_override("font", font())
	cb.add_theme_font_size_override("font_size", int(opts.get("size", 13)))
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		cb.add_theme_color_override(cn, C_TEXT)
	cb.add_theme_color_override("font_disabled_color", Color("#8A8A8A"))
	cb.add_theme_constant_override("h_separation", 6)
	for st in ["normal", "pressed", "disabled"]:
		cb.add_theme_stylebox_override(st, _flat_box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 2, 4, 2))
	for st in ["hover", "hover_pressed"]:
		cb.add_theme_stylebox_override(st, _flat_box(C_HOVER_BLUE, C_INPUT_BORDER, 1, 2, 4, 2))
	cb.add_theme_stylebox_override("focus", _flat_box(Color.TRANSPARENT, C_SEL, 1, 2, 4, 2))
	cb.add_theme_icon_override("checked", _check_tex("checked"))
	cb.add_theme_icon_override("unchecked", _check_tex("unchecked"))
	cb.add_theme_icon_override("checked_disabled", _check_tex("checked_disabled"))
	cb.add_theme_icon_override("unchecked_disabled", _check_tex("unchecked_disabled"))
	return cb

static func radio_button(text: String, group: ButtonGroup, opts := {}) -> CheckBox:
	var cb := check_box(text, opts)
	cb.button_group = group
	for state in ["radio_checked", "radio_unchecked", "radio_checked_disabled", "radio_unchecked_disabled"]:
		cb.add_theme_icon_override(state, _check_tex(state))
	return cb

static func slider(opts := {}) -> HSlider:
	var s := HSlider.new()
	s.min_value = float(opts.get("min", 0.0))
	s.max_value = float(opts.get("max", 100.0))
	s.step = float(opts.get("step", 1.0))
	s.custom_minimum_size = Vector2(float(opts.get("w", 200.0)), 22.0)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_theme_icon_override("grabber", _grabber_tex("normal"))
	s.add_theme_icon_override("grabber_highlight", _grabber_tex("hover"))
	s.add_theme_icon_override("grabber_disabled", _grabber_tex("disabled"))
	var track := _flat_box(Color("#D8D6CC"), Color("#8A8A80"), 1, 2, 0, 2)
	var fill := _flat_box(Color("#4A9BE8"), Color("#1E5FB8"), 1, 2, 0, 2)
	var fill_hi := _flat_box(Color("#6FB4F5"), Color("#1E5FB8"), 1, 2, 0, 2)
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
	return s
