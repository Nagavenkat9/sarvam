extends RefCounted
# Vector icons for the VeerOS kit. Every icon is drawn by code on a 48x48 grid
# and scaled to 48 px (desktop / big) or 16 px (small / tray / title bars).

const INK := Color(0.10, 0.10, 0.10)
const WHITE := Color(1, 1, 1)
const SHADOW := Color(0, 0, 0, 0.20)
const NONE := Color(0, 0, 0, 0)

static func draw(ci: CanvasItem, kind: String, rect: Rect2, extra := {}) -> void:
	var px: float = minf(rect.size.x, rect.size.y)
	if px <= 0.0:
		return
	var s: float = px / 48.0
	var o: Vector2 = rect.position + (rect.size - Vector2(px, px)) * 0.5
	var small := px <= 22.0
	var bold: Font = extra.get("bold", ThemeDB.fallback_font)
	var col_override: Color = extra.get("color", NONE)
	match kind:
		"pot":
			_pot(ci, o, s, small)
		"kingdom":
			_kingdom(ci, o, s, small)
		"notes":
			_notes(ci, o, s, small)
		"voice":
			_voice(ci, o, s, small)
		"language":
			_language(ci, o, s, small, bold)
		"recycle":
			_recycle(ci, o, s, small)
		"folder":
			_folder(ci, o, s, small, false)
		"folder_locked":
			_folder(ci, o, s, small, true)
		"lock":
			_lock(ci, o, s, small)
		"grade":
			_grade(ci, o, s, small)
		"user":
			_user(ci, o, s, small)
		"computer":
			_computer(ci, o, s, small)
		"settings":
			_settings(ci, o, s, small)
		"media":
			_media(ci, o, s, small)
		"messenger":
			_messenger(ci, o, s, small)
		"result":
			_result(ci, o, s, small)
		"error":
			_error(ci, o, s, small)
		"warn":
			_warn(ci, o, s, small)
		"info":
			_info(ci, o, s, small)
		"question", "help":
			_question(ci, o, s, small, bold)
		"tick":
			_tick(ci, o, s, small)
		"close":
			_close_x(ci, o, s)
		"minimize":
			_sb(ci, o, s, 11, 31, 26, 4, WHITE, 0, Color(0, 0, 0, 0.5), 1)
		"maximize":
			_sb(ci, o, s, 12, 12, 24, 24, NONE, 0, WHITE, 3)
			_sb(ci, o, s, 12, 12, 24, 5, WHITE, 0)
		"restore":
			_sb(ci, o, s, 10, 16, 20, 18, NONE, 0, WHITE, 2.5)
			_sb(ci, o, s, 16, 10, 22, 20, NONE, 0, WHITE, 2.5)
		"back":
			_round_arrow(ci, o, s, true, extra.get("disabled", false))
		"forward":
			_round_arrow(ci, o, s, false, extra.get("disabled", false))
		"up":
			_up(ci, o, s, small)
		"arrow_left":
			_chevron(ci, o, s, "left", col_override)
		"arrow_right":
			_chevron(ci, o, s, "right", col_override)
		"arrow_up":
			_chevron(ci, o, s, "up", col_override)
		"dropdown":
			_poly(ci, o, s, [Vector2(14, 19), Vector2(34, 19), Vector2(24, 31)], INK if col_override == NONE else col_override)
		"play":
			_poly(ci, o, s, [Vector2(16, 11), Vector2(38, 24), Vector2(16, 37)], Color("#0A2A6B") if col_override == NONE else col_override)
		"pause":
			var pc: Color = Color("#0A2A6B") if col_override == NONE else col_override
			_sb(ci, o, s, 14, 11, 7, 26, pc, 1)
			_sb(ci, o, s, 27, 11, 7, 26, pc, 1)
		"skip":
			var sc: Color = Color("#0A2A6B") if col_override == NONE else col_override
			_poly(ci, o, s, [Vector2(12, 12), Vector2(30, 24), Vector2(12, 36)], sc)
			_sb(ci, o, s, 32, 12, 5, 24, sc, 1)
		"mic":
			_mic(ci, o, s, small, WHITE if col_override == NONE else col_override)
		"mic_off":
			_mic(ci, o, s, small, WHITE)
			_line(ci, o, s, 10, 10, 38, 38, Color("#D32F2F"), 4.5)
		"send":
			_poly(ci, o, s, [Vector2(7, 22), Vector2(41, 9), Vector2(29, 41), Vector2(22, 27)], WHITE if col_override == NONE else col_override)
			_line(ci, o, s, 22, 27, 41, 9, Color(0, 0, 0, 0.25), 1.6)
		"volume":
			_speaker(ci, o, s, small, false, col_override)
		"mute":
			_speaker(ci, o, s, small, true, col_override)
		"power":
			_power(ci, o, s, WHITE if col_override == NONE else col_override)
		"restart":
			_restart(ci, o, s, WHITE if col_override == NONE else col_override)
		"bulb":
			_bulb(ci, o, s, small)
		"note":
			_note_small(ci, o, s)
		"clue", "search":
			_search(ci, o, s, small)
		"views":
			_views(ci, o, s)
		"server", "network":
			_server(ci, o, s, small)
		"trash":
			_trash(ci, o, s, small)
		"star":
			_star(ci, o, s, Vector2(24, 24), 17.0, 7.5, Color("#FFD23E"), Color("#8A5A0A"))
		"clock":
			_clock(ci, o, s)
		"dot":
			_circle(ci, o, s, 24, 24, 16, Color("#3C9A3C") if col_override == NONE else col_override)
		"check":
			_tick(ci, o, s, small)
		"computer_small":
			_computer(ci, o, s, true)
		_:
			_sb(ci, o, s, 8, 8, 32, 32, Color("#C8D8F0"), 4, Color("#3E4E68"), 1.5)

# --- primitives ---

static func _sb(ci: CanvasItem, o: Vector2, s: float, x: float, y: float, w: float, h: float, col: Color, r: float = 0.0, border: Color = Color(0, 0, 0, 0), bw: float = 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.anti_aliasing = true
	sb.corner_radius_top_left = int(round(r * s))
	sb.corner_radius_top_right = int(round(r * s))
	sb.corner_radius_bottom_right = int(round(r * s))
	sb.corner_radius_bottom_left = int(round(r * s))
	if bw > 0.0 and border.a > 0.0:
		var bwi: int = maxi(1, int(round(bw * s)))
		sb.border_color = border
		sb.border_width_left = bwi
		sb.border_width_top = bwi
		sb.border_width_right = bwi
		sb.border_width_bottom = bwi
	ci.draw_style_box(sb, Rect2(o + Vector2(x, y) * s, Vector2(w, h) * s))

static func _gloss(ci: CanvasItem, o: Vector2, s: float, x: float, y: float, w: float, h: float, r: float, c_top: Color, c_bot: Color, border: Color = Color(0, 0, 0, 0), bw: float = 0.0) -> void:
	_sb(ci, o, s, x, y, w, h, c_bot, r, border, bw)
	var inset: float = maxf(1.0, bw)
	if w - inset * 2.0 > 2.0 and h - inset * 2.0 > 2.0:
		var rr: float = maxf(0.0, r - inset)
		_sb(ci, o, s, x + inset, y + inset, w - inset * 2.0, (h - inset * 2.0) * 0.52, c_top.lerp(c_bot, 0.25), rr)
		_sb(ci, o, s, x + inset, y + inset, w - inset * 2.0, (h - inset * 2.0) * 0.28, c_top, rr)

static func _circle(ci: CanvasItem, o: Vector2, s: float, x: float, y: float, r: float, col: Color, border: Color = Color(0, 0, 0, 0), bw: float = 0.0) -> void:
	_sb(ci, o, s, x - r, y - r, r * 2.0, r * 2.0, col, r, border, bw)

static func _gloss_circle(ci: CanvasItem, o: Vector2, s: float, x: float, y: float, r: float, c_top: Color, c_bot: Color, border: Color = Color(0, 0, 0, 0), bw: float = 0.0) -> void:
	_circle(ci, o, s, x, y, r, c_bot, border, bw)
	var inset: float = maxf(1.0, bw)
	_circle(ci, o, s, x, y - r * 0.12, r - inset * 1.6, c_top.lerp(c_bot, 0.3))
	_circle(ci, o, s, x, y - r * 0.34, r * 0.52, c_top)

static func _poly(ci: CanvasItem, o: Vector2, s: float, pts: Array, col: Color) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(o + p * s)
	ci.draw_colored_polygon(out, col)

static func _polyline(ci: CanvasItem, o: Vector2, s: float, pts: Array, col: Color, w: float, closed := false) -> void:
	var out := PackedVector2Array()
	for p in pts:
		out.append(o + p * s)
	if closed:
		out.append(o + pts[0] * s)
	ci.draw_polyline(out, col, maxf(1.0, w * s), true)

static func _line(ci: CanvasItem, o: Vector2, s: float, x1: float, y1: float, x2: float, y2: float, col: Color, w: float) -> void:
	ci.draw_line(o + Vector2(x1, y1) * s, o + Vector2(x2, y2) * s, col, maxf(1.0, w * s), true)

static func _arc(ci: CanvasItem, o: Vector2, s: float, x: float, y: float, r: float, a0: float, a1: float, col: Color, w: float) -> void:
	ci.draw_arc(o + Vector2(x, y) * s, r * s, a0, a1, 20, col, maxf(1.0, w * s), true)

static func _ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)

static func _soft_shadow(ci: CanvasItem, o: Vector2, s: float, x: float, y: float, w: float, h: float, r: float) -> void:
	if s < 0.5:
		return
	_sb(ci, o, s, x - 1.5, y + 1.5, w + 3.0, h + 3.0, Color(0, 0, 0, 0.10), r + 1.5)
	_sb(ci, o, s, x - 0.5, y + 1.0, w + 1.0, h + 2.0, Color(0, 0, 0, 0.12), r + 0.5)

static func _text(ci: CanvasItem, o: Vector2, s: float, x: float, y: float, text: String, font: Font, size: float, col: Color) -> void:
	var fs: int = maxi(6, int(round(size * s)))
	ci.draw_string(font, o + Vector2(x, y) * s, text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, col)

# --- icons ---

static func _pot(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if small:
		_gloss(ci, o, s, 11, 15, 26, 27, 10, Color("#E08A55"), Color("#A64A22"), Color("#5E2810"), 2.0)
		_gloss(ci, o, s, 13, 8, 22, 8, 4, Color("#F0A06A"), Color("#B85A2E"), Color("#5E2810"), 2.0)
		_polyline(ci, o, s, [Vector2(25, 16), Vector2(21, 22), Vector2(27, 27), Vector2(22, 33), Vector2(26, 39)], Color("#3A1608"), 2.6)
		return
	_ellipse(ci, o + Vector2(24, 43.5) * s, 16.0 * s, 3.6 * s, Color(0, 0, 0, 0.16))
	_ellipse(ci, o + Vector2(24, 43.0) * s, 12.0 * s, 2.4 * s, Color(0, 0, 0, 0.12))
	_gloss(ci, o, s, 8, 15, 32, 27, 12, Color("#E69360"), Color("#A64A22"), Color("#5E2810"), 1.6)
	_gloss(ci, o, s, 11, 8, 26, 8, 4, Color("#F2A672"), Color("#B85A2E"), Color("#5E2810"), 1.6)
	_sb(ci, o, s, 12, 18, 5, 11, Color(1, 1, 1, 0.32), 2.5)
	_polyline(ci, o, s, [Vector2(25, 16), Vector2(21, 22), Vector2(27, 27), Vector2(22, 33), Vector2(26, 39), Vector2(23, 42)], Color("#3A1608"), 2.2)
	_polyline(ci, o, s, [Vector2(27, 27), Vector2(31, 29)], Color("#3A1608"), 1.6)
	_polyline(ci, o, s, [Vector2(22, 33), Vector2(18, 35)], Color("#3A1608"), 1.4)

static func _kingdom(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 3, 3, 42, 42, 9)
	_gloss(ci, o, s, 3, 3, 42, 42, 9, Color("#7CC4FF"), Color("#1E5FC4"), Color("#0E3A86"), 1.6)
	_ellipse(ci, o + Vector2(24, 38) * s, 15.0 * s, 4.2 * s, Color("#4FA83E"))
	_sb(ci, o, s, 15, 22, 5, 5, Color("#F6E3B4"), 0.5, Color("#7A5A22"), 1.0)
	_sb(ci, o, s, 21.5, 22, 5, 5, Color("#F6E3B4"), 0.5, Color("#7A5A22"), 1.0)
	_sb(ci, o, s, 28, 22, 5, 5, Color("#F6E3B4"), 0.5, Color("#7A5A22"), 1.0)
	_gloss(ci, o, s, 15, 26, 18, 12, 1, Color("#FBF0CF"), Color("#D9B36C"), Color("#7A5A22"), 1.2)
	_gloss_circle(ci, o, s, 24, 23, 6.6, Color("#F09A5A"), Color("#C85A22"), Color("#7A3412"), 1.2)
	_line(ci, o, s, 24, 16.5, 24, 11, Color("#FFD23E"), 1.6)
	_poly(ci, o, s, [Vector2(24, 11), Vector2(32, 13.2), Vector2(24, 15.6)], Color("#FFD23E"))
	_sb(ci, o, s, 21.5, 30, 5, 8, Color("#2A2A78"), 2.5, Color("#14144A"), 1.0)

static func _notes(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 3, 3, 42, 42, 9)
	_gloss(ci, o, s, 3, 3, 42, 42, 9, Color("#EAF4FF"), Color("#9CC4F0"), Color("#3B6EA8"), 1.6)
	_gloss(ci, o, s, 13, 8, 24, 32, 2, Color("#FFFFFF"), Color("#F0EEE2"), Color("#6B6B6B"), 1.2)
	_sb(ci, o, s, 15, 11, 20, 5, Color("#3B78D8"), 1)
	for i in 5:
		_circle(ci, o, s, 16.0 + i * 4.0, 9.0, 1.4, Color("#8A8A8A"))
	for i in 4:
		_line(ci, o, s, 17, 21 + i * 4, 33 if i < 3 else 28, 21 + i * 4, Color("#9DB6D8"), 1.6)
	_line(ci, o, s, 28, 36, 39, 25, Color("#8A5A0A"), 5.0)
	_line(ci, o, s, 28, 36, 39, 25, Color("#FFC83A"), 3.2)
	_poly(ci, o, s, [Vector2(26, 38), Vector2(28, 34), Vector2(30, 36)], Color("#3A2A1E"))

static func _voice(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 3, 3, 42, 42, 9)
	_gloss(ci, o, s, 3, 3, 42, 42, 9, Color("#9BE88A"), Color("#2F9E45"), Color("#1B6B2C"), 1.6)
	_gloss(ci, o, s, 18, 9, 12, 18, 6, Color("#FFFFFF"), Color("#D8D8D8"), Color("#5A5A5A"), 1.2)
	_line(ci, o, s, 21, 15, 27, 15, Color("#9A9A9A"), 1.2)
	_line(ci, o, s, 21, 19, 27, 19, Color("#9A9A9A"), 1.2)
	_arc(ci, o, s, 24, 24, 9.5, 0.0, PI, WHITE, 2.4)
	_line(ci, o, s, 24, 33.5, 24, 39, WHITE, 2.4)
	_line(ci, o, s, 18, 39, 30, 39, WHITE, 2.4)
	_arc(ci, o, s, 34, 19, 5.0, -0.65, 0.65, WHITE, 1.8)
	_arc(ci, o, s, 37, 19, 8.0, -0.65, 0.65, WHITE, 1.6)

static func _language(ci: CanvasItem, o: Vector2, s: float, small: bool, bold: Font) -> void:
	if not small:
		_soft_shadow(ci, o, s, 3, 3, 42, 42, 9)
	_gloss(ci, o, s, 3, 3, 42, 42, 9, Color("#93A9FF"), Color("#2A45B8"), Color("#182A78"), 1.6)
	_gloss_circle(ci, o, s, 21, 22, 12.5, Color("#7FD0FF"), Color("#1E6FD0"), Color("#0E3A86"), 1.4)
	_ellipse(ci, o + Vector2(16, 18) * s, 4.2 * s, 3.0 * s, Color("#58B85A"))
	_ellipse(ci, o + Vector2(25, 26) * s, 3.6 * s, 4.6 * s, Color("#58B85A"))
	_ellipse(ci, o + Vector2(26, 15) * s, 2.6 * s, 1.8 * s, Color("#58B85A"))
	_arc(ci, o, s, 21, 22, 12.5, -PI * 0.5, PI * 0.5, Color(1, 1, 1, 0.45), 1.2)
	_arc(ci, o, s, 21, 22, 12.5, PI * 0.5, PI * 1.5, Color(1, 1, 1, 0.45), 1.2)
	_line(ci, o, s, 9, 22, 33, 22, Color(1, 1, 1, 0.45), 1.2)
	_gloss(ci, o, s, 25, 26, 19, 14, 4, Color("#FFFFFF"), Color("#E8EEF8"), Color("#1A2F6B"), 1.4)
	_poly(ci, o, s, [Vector2(29, 39), Vector2(28, 45), Vector2(36, 39)], Color("#E8EEF8"))
	_text(ci, o, s, 34.5, 37.2, "A", bold, 13.0, Color("#1A2F6B"))

static func _recycle(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 3, 3, 42, 42, 9)
	_gloss(ci, o, s, 3, 3, 42, 42, 9, Color("#D7E2F2"), Color("#7F95B8"), Color("#3E5278"), 1.6)
	_poly(ci, o, s, [Vector2(15, 17), Vector2(33, 17), Vector2(30, 40), Vector2(18, 40)], Color(0.93, 0.96, 0.99, 0.92))
	_polyline(ci, o, s, [Vector2(15, 17), Vector2(18, 40), Vector2(30, 40), Vector2(33, 17)], Color("#4A5A78"), 1.4)
	_gloss(ci, o, s, 12, 13, 24, 6, 2.5, Color("#FFFFFF"), Color("#DCE6F2"), Color("#4A5A78"), 1.2)
	for x in [20.0, 24.0, 28.0]:
		_line(ci, o, s, x, 21, x, 37, Color("#8FA2C0"), 1.4)
	_circle(ci, o, s, 24, 25, 4.6, Color("#FFFFFF"), Color("#9AA6B8"), 1.0)
	_poly(ci, o, s, [Vector2(19.5, 22.5), Vector2(20.5, 17.5), Vector2(24, 20.5), Vector2(27.5, 17.5), Vector2(28.5, 22.5)], Color("#FFD23E"))
	_polyline(ci, o, s, [Vector2(19.5, 22.5), Vector2(20.5, 17.5), Vector2(24, 20.5), Vector2(27.5, 17.5), Vector2(28.5, 22.5)], Color("#8A5A0A"), 1.0, true)

static func _folder(ci: CanvasItem, o: Vector2, s: float, small: bool, locked: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 5, 11, 38, 30, 3)
	_sb(ci, o, s, 5, 11, 19, 10, Color("#E0A21E"), 2, Color("#8A5A0A"), 1.4)
	_gloss(ci, o, s, 5, 15, 38, 26, 3, Color("#F6C64E"), Color("#D99A1E"), Color("#8A5A0A"), 1.4)
	_gloss(ci, o, s, 5, 21, 38, 20, 3, Color("#FFE27A"), Color("#E9A92A"), Color("#8A5A0A"), 1.4)
	_sb(ci, o, s, 9, 24, 30, 3, Color(1, 1, 1, 0.35), 1.5)
	if locked:
		_arc(ci, o, s, 35, 31, 5.5, PI, TAU, Color("#C9D2DE"), 3.6)
		_line(ci, o, s, 29.5, 31, 29.5, 36, Color("#C9D2DE"), 3.6)
		_line(ci, o, s, 40.5, 31, 40.5, 36, Color("#C9D2DE"), 3.6)
		_gloss(ci, o, s, 26, 34, 18, 12, 3, Color("#FFE27A"), Color("#D99A1E"), Color("#7A4E08"), 1.4)
		_circle(ci, o, s, 35, 39, 2.0, Color("#5A3A08"))
		_sb(ci, o, s, 34, 39.5, 2, 4, Color("#5A3A08"), 0.5)

static func _lock(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if small:
		_arc(ci, o, s, 24, 22, 9.0, PI, TAU, Color("#C9D2DE"), 5.0)
		_line(ci, o, s, 15, 22, 15, 28, Color("#C9D2DE"), 5.0)
		_line(ci, o, s, 33, 22, 33, 28, Color("#C9D2DE"), 5.0)
		_gloss(ci, o, s, 10, 24, 28, 20, 4, Color("#FFE27A"), Color("#D99A1E"), Color("#7A4E08"), 2.0)
		_circle(ci, o, s, 24, 32, 3.0, Color("#5A3A08"))
		_sb(ci, o, s, 22.5, 33, 3, 6, Color("#5A3A08"), 0.5)
		return
	_arc(ci, o, s, 24, 20, 8.5, PI, TAU, Color("#8A96A8"), 5.5)
	_arc(ci, o, s, 24, 20, 8.5, PI, TAU, Color("#DCE4EE"), 3.2)
	_line(ci, o, s, 15.5, 20, 15.5, 26, Color("#8A96A8"), 5.5)
	_line(ci, o, s, 32.5, 20, 32.5, 26, Color("#8A96A8"), 5.5)
	_line(ci, o, s, 15.5, 20, 15.5, 26, Color("#DCE4EE"), 3.2)
	_line(ci, o, s, 32.5, 20, 32.5, 26, Color("#DCE4EE"), 3.2)
	_gloss(ci, o, s, 11, 22, 26, 20, 4, Color("#FFE97A"), Color("#D99A1E"), Color("#7A4E08"), 1.6)
	_circle(ci, o, s, 24, 30, 3.0, Color("#5A3A08"))
	_sb(ci, o, s, 22.5, 31, 3, 6, Color("#5A3A08"), 0.5)

static func _grade(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	for i in 12:
		var a := TAU * float(i) / 12.0
		_circle(ci, o, s, 24.0 + cos(a) * 15.0, 24.0 + sin(a) * 15.0, 4.6, Color("#E8B23A"), Color("#8A5A0A"), 1.0)
	_gloss_circle(ci, o, s, 24, 24, 14.5, Color("#FFF2A8"), Color("#E0A21E"), Color("#8A5A0A"), 1.4)
	_circle(ci, o, s, 24, 24, 10.5, Color("#FFF7D0"), Color("#C08A1E"), 1.2)

static func _user(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 3, 3, 42, 42, 9)
	_gloss(ci, o, s, 3, 3, 42, 42, 9, Color("#8FC4FF"), Color("#2A5FC8"), Color("#143A86"), 1.6)
	_gloss(ci, o, s, 11, 29, 26, 15, 7, Color("#F4F8FF"), Color("#C8D6EC"), Color("#4A5A78"), 1.4)
	_poly(ci, o, s, [Vector2(19, 30), Vector2(24, 37), Vector2(29, 30)], Color("#2A5FC8"))
	_circle(ci, o, s, 24, 19, 8.2, Color("#F2C49A"), Color("#8A5A3A"), 1.4)
	_poly(ci, o, s, [Vector2(15.8, 18.5), Vector2(17, 12), Vector2(22, 9.5), Vector2(29, 10.5), Vector2(32.2, 15), Vector2(32, 19), Vector2(29.5, 15.5), Vector2(24, 14), Vector2(18.5, 15.5)], Color("#3A2A1E"))

static func _computer(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 6, 9, 36, 25, 3)
	_gloss(ci, o, s, 6, 8, 36, 26, 3, Color("#E8F0FA"), Color("#9DB0C8"), Color("#3E4E68"), 1.4)
	_gloss(ci, o, s, 9, 11, 30, 20, 1, Color("#7FD0FF"), Color("#1E5FC4"), Color("#143A86"), 1.2)
	_sb(ci, o, s, 20, 34, 8, 5, Color("#8A9AB0"), 0, Color("#3E4E68"), 1.0)
	_gloss(ci, o, s, 13, 39, 22, 4, 2, Color("#DCE6F2"), Color("#9DB0C8"), Color("#3E4E68"), 1.2)

static func _settings(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 5, 8, 38, 32, 3)
	_gloss(ci, o, s, 5, 8, 38, 32, 3, Color("#F8F8F4"), Color("#D8D4C4"), Color("#3E4E68"), 1.4)
	_gloss(ci, o, s, 6.5, 9.5, 35, 8, 2, Color("#5BA8FF"), Color("#0A55D8"), Color("#0A3A9A"), 1.0)
	_line(ci, o, s, 12, 24, 36, 24, Color("#8A96A8"), 2.2)
	_line(ci, o, s, 12, 33, 36, 33, Color("#8A96A8"), 2.2)
	_gloss_circle(ci, o, s, 20, 24, 3.8, Color("#8FD0FF"), Color("#2A6FD8"), Color("#143A86"), 1.0)
	_gloss_circle(ci, o, s, 30, 33, 3.8, Color("#8FD0FF"), Color("#2A6FD8"), Color("#143A86"), 1.0)

static func _media(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 6, 10, 36, 28, 3)
	_gloss(ci, o, s, 6, 10, 36, 28, 3, Color("#3E4E78"), Color("#141C34"), Color("#080C18"), 1.4)
	_gloss(ci, o, s, 10, 16, 28, 16, 1, Color("#7FD0FF"), Color("#1E5FC4"), Color("#0E3A86"), 1.0)
	for i in 5:
		_sb(ci, o, s, 9 + i * 7, 11.5, 4, 3, Color("#E8EEF8"), 0.5)
		_sb(ci, o, s, 9 + i * 7, 33.5, 4, 3, Color("#E8EEF8"), 0.5)
	_poly(ci, o, s, [Vector2(20, 19), Vector2(30, 24), Vector2(20, 29)], WHITE)

static func _messenger(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 6, 10, 26, 18, 6)
	_gloss(ci, o, s, 5, 8, 26, 19, 6, Color("#9BE88A"), Color("#3C9A3C"), Color("#1B6B2C"), 1.4)
	_poly(ci, o, s, [Vector2(10, 26), Vector2(9, 33), Vector2(17, 26)], Color("#3C9A3C"))
	_gloss(ci, o, s, 17, 19, 26, 19, 6, Color("#8FC4FF"), Color("#2A6FD8"), Color("#143A86"), 1.4)
	_poly(ci, o, s, [Vector2(35, 37), Vector2(38, 44), Vector2(29, 37)], Color("#2A6FD8"))
	for i in 3:
		_circle(ci, o, s, 24.0 + i * 6.0, 28.5, 2.0, WHITE)

static func _result(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if not small:
		_soft_shadow(ci, o, s, 9, 7, 30, 34, 2)
	_gloss(ci, o, s, 9, 6, 30, 34, 2, Color("#FFFFFF"), Color("#F0EDE0"), Color("#6B6B6B"), 1.2)
	_sb(ci, o, s, 13, 11, 22, 4, Color("#3B78D8"), 1)
	for i in 3:
		_line(ci, o, s, 13, 20 + i * 4, 35 if i < 2 else 28, 20 + i * 4, Color("#9DB6D8"), 1.6)
	_gloss_circle(ci, o, s, 32, 33, 7.5, Color("#FFF2A8"), Color("#E0A21E"), Color("#8A5A0A"), 1.4)
	_poly(ci, o, s, [Vector2(27, 39), Vector2(25, 46), Vector2(30, 43)], Color("#D32F2F"))
	_poly(ci, o, s, [Vector2(37, 39), Vector2(39, 46), Vector2(34, 43)], Color("#D32F2F"))

static func _error(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	if small:
		_gloss_circle(ci, o, s, 24, 24, 20, Color("#FF8A7A"), Color("#D32F2F"), Color("#8E1B12"), 3.0)
		_line(ci, o, s, 16, 16, 32, 32, WHITE, 6.0)
		_line(ci, o, s, 32, 16, 16, 32, WHITE, 6.0)
		return
	_gloss_circle(ci, o, s, 24, 24, 19, Color("#FF9A8A"), Color("#D32F2F"), Color("#8E1B12"), 1.8)
	_line(ci, o, s, 16.5, 16.5, 31.5, 31.5, WHITE, 5.2)
	_line(ci, o, s, 31.5, 16.5, 16.5, 31.5, WHITE, 5.2)

static func _warn(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	_poly(ci, o, s, [Vector2(24, 5), Vector2(45, 41), Vector2(3, 41)], Color("#FFD23E"))
	_polyline(ci, o, s, [Vector2(24, 5), Vector2(45, 41), Vector2(3, 41)], Color("#8A5A0A"), 2.4, true)
	_line(ci, o, s, 24, 17, 24, 30, Color("#2A1A00"), 4.2)
	_circle(ci, o, s, 24, 35.5, 2.6, Color("#2A1A00"))

static func _info(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	_gloss_circle(ci, o, s, 24, 24, 19, Color("#8FC4FF"), Color("#2A6FD8"), Color("#143A86"), 1.8)
	_circle(ci, o, s, 24, 14.5, 2.8, WHITE)
	_sb(ci, o, s, 21.2, 20, 5.6, 15, WHITE, 2.4)

static func _question(ci: CanvasItem, o: Vector2, s: float, small: bool, bold: Font) -> void:
	_gloss_circle(ci, o, s, 24, 24, 19, Color("#8FC4FF"), Color("#2A6FD8"), Color("#143A86"), 1.8)
	_text(ci, o, s, 24, 33.5, "?", bold, 28.0, WHITE)

static func _tick(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	_gloss_circle(ci, o, s, 24, 24, 19, Color("#9BE88A"), Color("#2E9E3E"), Color("#1B6B2C"), 1.8)
	_polyline(ci, o, s, [Vector2(14, 25), Vector2(21, 32), Vector2(34, 17)], WHITE, 5.2)

static func _close_x(ci: CanvasItem, o: Vector2, s: float) -> void:
	_line(ci, o, s, 14.5, 15.5, 33.5, 34.5, Color(0, 0, 0, 0.35), 5.0)
	_line(ci, o, s, 33.5, 15.5, 14.5, 34.5, Color(0, 0, 0, 0.35), 5.0)
	_line(ci, o, s, 14, 15, 34, 35, WHITE, 4.2)
	_line(ci, o, s, 34, 15, 14, 35, WHITE, 4.2)

static func _round_arrow(ci: CanvasItem, o: Vector2, s: float, left: bool, disabled: bool) -> void:
	if disabled:
		_gloss_circle(ci, o, s, 24, 24, 19, Color("#D8D8D8"), Color("#A0A0A0"), Color("#6A6A6A"), 1.6)
		var gc := Color("#E8E8E8")
		if left:
			_polyline(ci, o, s, [Vector2(27, 15), Vector2(19, 24), Vector2(27, 33)], gc, 4.5)
		else:
			_polyline(ci, o, s, [Vector2(21, 15), Vector2(29, 24), Vector2(21, 33)], gc, 4.5)
		return
	if left:
		_gloss_circle(ci, o, s, 24, 24, 19, Color("#9BE88A"), Color("#2E9E3E"), Color("#1B6B2C"), 1.8)
		_polyline(ci, o, s, [Vector2(27, 14), Vector2(18, 24), Vector2(27, 34)], WHITE, 5.0)
	else:
		_gloss_circle(ci, o, s, 24, 24, 19, Color("#8FC4FF"), Color("#2A6FD8"), Color("#143A86"), 1.8)
		_polyline(ci, o, s, [Vector2(21, 14), Vector2(30, 24), Vector2(21, 34)], WHITE, 5.0)

static func _up(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	_gloss(ci, o, s, 4, 16, 40, 26, 3, Color("#FFE27A"), Color("#E9A92A"), Color("#8A5A0A"), 1.4)
	_sb(ci, o, s, 4, 12, 18, 9, Color("#E0A21E"), 2, Color("#8A5A0A"), 1.4)
	_gloss_circle(ci, o, s, 30, 26, 10, Color("#8FC4FF"), Color("#2A6FD8"), Color("#143A86"), 1.4)
	_polyline(ci, o, s, [Vector2(24.5, 29), Vector2(30, 22.5), Vector2(35.5, 29)], WHITE, 3.4)

static func _chevron(ci: CanvasItem, o: Vector2, s: float, dir: String, col: Color) -> void:
	var c: Color = INK if col == NONE else col
	if dir == "left":
		_polyline(ci, o, s, [Vector2(29, 12), Vector2(17, 24), Vector2(29, 36)], c, 5.0)
	elif dir == "right":
		_polyline(ci, o, s, [Vector2(19, 12), Vector2(31, 24), Vector2(19, 36)], c, 5.0)
	else:
		_polyline(ci, o, s, [Vector2(12, 29), Vector2(24, 17), Vector2(36, 29)], c, 5.0)

static func _mic(ci: CanvasItem, o: Vector2, s: float, small: bool, col: Color) -> void:
	_sb(ci, o, s, 18, 8, 12, 20, col, 6)
	_arc(ci, o, s, 24, 23, 10.5, 0.0, PI, col, 3.0)
	_line(ci, o, s, 24, 33.5, 24, 40, col, 3.0)
	_line(ci, o, s, 17, 40, 31, 40, col, 3.0)

static func _speaker(ci: CanvasItem, o: Vector2, s: float, small: bool, muted: bool, col: Color) -> void:
	var c: Color = WHITE if col == NONE else col
	_poly(ci, o, s, [Vector2(6, 19), Vector2(14, 19), Vector2(24, 10), Vector2(24, 38), Vector2(14, 29), Vector2(6, 29)], c)
	if muted:
		_line(ci, o, s, 29, 18, 41, 30, c, 3.6)
		_line(ci, o, s, 41, 18, 29, 30, c, 3.6)
	else:
		_arc(ci, o, s, 24, 24, 8.0, -0.75, 0.75, c, 2.8)
		_arc(ci, o, s, 24, 24, 14.0, -0.75, 0.75, c, 2.8)

static func _power(ci: CanvasItem, o: Vector2, s: float, col: Color) -> void:
	_arc(ci, o, s, 24, 26, 12.0, -PI * 0.38, PI * 1.38, col, 4.6)
	_line(ci, o, s, 24, 9, 24, 25, col, 4.6)

static func _restart(ci: CanvasItem, o: Vector2, s: float, col: Color) -> void:
	_arc(ci, o, s, 24, 25, 12.0, -PI * 0.85, PI * 0.75, col, 4.4)
	_poly(ci, o, s, [Vector2(27, 8), Vector2(38, 14), Vector2(27, 20)], col)

static func _bulb(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	for i in 5:
		var a := -PI * 0.5 + (i - 2) * 0.55
		_line(ci, o, s, 24.0 + cos(a) * 14.0, 20.0 + sin(a) * 14.0, 24.0 + cos(a) * 18.0, 20.0 + sin(a) * 18.0, Color("#FFD23E"), 2.4)
	_gloss_circle(ci, o, s, 24, 20, 10.5, Color("#FFF6A8"), Color("#FFC82E"), Color("#8A6A0A"), 1.6)
	_sb(ci, o, s, 19.5, 30, 9, 6, Color("#B8C0CE"), 1.5, Color("#4A5568"), 1.2)
	_sb(ci, o, s, 20.5, 36, 7, 4, Color("#8A96A8"), 1.5, Color("#4A5568"), 1.2)

static func _note_small(ci: CanvasItem, o: Vector2, s: float) -> void:
	_gloss(ci, o, s, 10, 6, 28, 36, 2, Color("#FFFFFF"), Color("#F0EEE2"), Color("#5A5A5A"), 1.4)
	_sb(ci, o, s, 12, 8, 24, 6, Color("#3B78D8"), 1)
	for i in 4:
		_line(ci, o, s, 14, 19 + i * 5, 34 if i < 3 else 27, 19 + i * 5, Color("#7F9DB9"), 1.8)

static func _search(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	_line(ci, o, s, 28, 28, 40, 40, Color("#8A5A0A"), 6.0)
	_line(ci, o, s, 28, 28, 40, 40, Color("#E0A21E"), 3.4)
	_gloss_circle(ci, o, s, 20, 20, 11.5, Color("#D8F0FF"), Color("#8FC4FF"), Color("#2A4A78"), 3.2)

static func _views(ci: CanvasItem, o: Vector2, s: float) -> void:
	for i in 2:
		for j in 2:
			_gloss(ci, o, s, 8 + i * 17, 8 + j * 17, 14, 14, 2, Color("#8FC4FF"), Color("#2A6FD8"), Color("#143A86"), 1.2)

static func _server(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	_gloss(ci, o, s, 7, 9, 34, 13, 2, Color("#E8F0FA"), Color("#9DB0C8"), Color("#3E4E68"), 1.4)
	_gloss(ci, o, s, 7, 26, 34, 13, 2, Color("#E8F0FA"), Color("#9DB0C8"), Color("#3E4E68"), 1.4)
	_circle(ci, o, s, 14, 15.5, 2.2, Color("#3CD23C"))
	_circle(ci, o, s, 14, 32.5, 2.2, Color("#3C9AFF"))
	_line(ci, o, s, 21, 15.5, 35, 15.5, Color("#5A6A82"), 1.6)
	_line(ci, o, s, 21, 32.5, 35, 32.5, Color("#5A6A82"), 1.6)

static func _trash(ci: CanvasItem, o: Vector2, s: float, small: bool) -> void:
	_gloss(ci, o, s, 11, 12, 26, 30, 3, Color("#E8EEF6"), Color("#9DB0C8"), Color("#3E4E68"), 1.4)
	_gloss(ci, o, s, 8, 8, 32, 6, 2, Color("#F4F8FF"), Color("#B8C6DA"), Color("#3E4E68"), 1.2)
	for x in [18.0, 24.0, 30.0]:
		_line(ci, o, s, x, 17, x, 37, Color("#6A7A92"), 1.8)

static func _star(ci: CanvasItem, o: Vector2, s: float, c: Vector2, r_out: float, r_in: float, col: Color, border: Color) -> void:
	var pts: Array = []
	for i in 10:
		var a := -PI * 0.5 + TAU * float(i) / 10.0
		var r := r_out if i % 2 == 0 else r_in
		pts.append(c + Vector2(cos(a) * r, sin(a) * r))
	_poly(ci, o, s, pts, col)
	_polyline(ci, o, s, pts, border, 1.4, true)

static func _clock(ci: CanvasItem, o: Vector2, s: float) -> void:
	_gloss_circle(ci, o, s, 24, 24, 19, Color("#FFFFFF"), Color("#D8E2F0"), Color("#3E4E68"), 1.8)
	_line(ci, o, s, 24, 24, 24, 13, Color("#1A2A4A"), 2.6)
	_line(ci, o, s, 24, 24, 33, 28, Color("#1A2A4A"), 2.6)
	_circle(ci, o, s, 24, 24, 2.2, Color("#D32F2F"))
