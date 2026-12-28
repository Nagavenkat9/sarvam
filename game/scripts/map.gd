extends Control
# Level map: an old palm-leaf style map with drawn huts, river, hill fort, trees and mist
# over locked places. Hover for details, click to play.

const UiStyle = preload("res://scripts/ui_style.gd")

const PLACES := [
	{"id": 1, "name": "Let your boss shine", "mode": "Easy", "place": "Records office", "pos": Vector2(0.20, 0.30)},
	{"id": 2, "name": "Offer gain, don't beg", "mode": "Easy", "place": "Grain store", "pos": Vector2(0.36, 0.64)},
	{"id": 3, "name": "Show, don't argue", "mode": "Medium", "place": "Canal gate", "pos": Vector2(0.50, 0.40)},
	{"id": 4, "name": "Keep your plan quiet", "mode": "Medium", "place": "River ghat", "pos": Vector2(0.63, 0.70)},
	{"id": 5, "name": "Say less", "mode": "Hard", "place": "King's hall", "pos": Vector2(0.77, 0.27)},
	{"id": 6, "name": "Let them miss you", "mode": "Hard", "place": "Healer's hut", "pos": Vector2(0.86, 0.55)},
]
const FAINT_COUNT := 42
const MODE_COLORS := {
	"Easy": Color(0.55, 0.85, 0.5),
	"Medium": Color(1.0, 0.8, 0.4),
	"Hard": Color(0.75, 0.6, 0.95),
}
const INK := Color(0.24, 0.14, 0.07)
const INK_SOFT := Color(0.4, 0.28, 0.16)
const LEAF := Color(0.82, 0.7, 0.46)
const LEAF_DARK := Color(0.72, 0.59, 0.36)

var map_rect := Rect2(30, 96, 860, 580)
var faint_spots: Array[Vector2] = []
var hovered := 0
var toast_serial := 0

var info_title: Label
var info_place: Label
var info_best: Label
var info_status: Label
var info_hint: Label
var toast: Label
var back_btn: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiStyle.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_make_faint_spots()
	_build_ui()
	resized.connect(_layout)
	_layout()
	_show_info(0)
	Sound.play_music("menu_theme")

func _exit_tree() -> void:
	Sound.stop_music()

func _make_faint_spots() -> void:
	faint_spots.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var guard := 0
	while faint_spots.size() < FAINT_COUNT and guard < 5000:
		guard += 1
		var p := Vector2(rng.randf_range(0.04, 0.96), rng.randf_range(0.05, 0.95))
		var ok := true
		for place in PLACES:
			if p.distance_to(place.pos) < 0.09:
				ok = false
				break
		if ok:
			faint_spots.append(p)

func _layout() -> void:
	map_rect = Rect2(30, 96, maxf(400.0, size.x * 0.70 - 30.0), maxf(300.0, size.y - 140.0))
	queue_redraw()

func marker_pos(id: int) -> Vector2:
	for p in PLACES:
		if int(p.id) == id:
			return map_rect.position + Vector2(p.pos.x * map_rect.size.x, p.pos.y * map_rect.size.y)
	return Vector2.ZERO

func _place(id: int) -> Dictionary:
	for p in PLACES:
		if int(p.id) == id:
			return p
	return {}

func _build_ui() -> void:
	var title := UiStyle.label("The Kingdom of Veerapuram", 34, UiStyle.AMBER)
	title.add_theme_font_override("font", UiStyle.bold_font())
	title.position = Vector2(30, 14)
	add_child(title)
	var sub := UiStyle.label("Hover a place to see its rule, mode and best grade.", 16, UiStyle.DIM)
	sub.position = Vector2(32, 60)
	add_child(sub)

	back_btn = Button.new()
	back_btn.text = "Back to menu"
	back_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	back_btn.offset_left = -190
	back_btn.offset_right = -24
	back_btn.offset_top = 20
	back_btn.offset_bottom = 64
	back_btn.pressed.connect(_back)
	add_child(back_btn)

	# Right side: palm-leaf info panel.
	var panel := UiStyle.panel(Color(0.84, 0.73, 0.5, 0.97), Color(0.35, 0.24, 0.14), 20)
	panel.anchor_left = 0.74
	panel.anchor_right = 0.98
	panel.anchor_top = 0.14
	panel.anchor_bottom = 0.94
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	info_title = UiStyle.label("", 24, INK)
	info_title.add_theme_font_override("font", UiStyle.bold_font())
	info_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info_title)
	info_place = UiStyle.label("", 18, INK_SOFT)
	info_place.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info_place)
	info_best = UiStyle.label("", 18, INK_SOFT)
	v.add_child(info_best)
	info_status = UiStyle.label("", 19, INK)
	info_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info_status)
	info_hint = UiStyle.label("", 15, INK_SOFT)
	info_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info_hint)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	v.add_child(HSeparator.new())
	v.add_child(UiStyle.label("Modes", 15, INK_SOFT))
	for mode_name in ["Easy", "Medium", "Hard"]:
		var l := UiStyle.label(mode_name, 16, Color(0.2, 0.36, 0.16) if mode_name == "Easy" else (Color(0.55, 0.36, 0.08) if mode_name == "Medium" else Color(0.34, 0.2, 0.46)))
		v.add_child(l)
	v.add_child(UiStyle.label("42 places sleep under the mist.", 14, INK_SOFT))

	toast = UiStyle.label("", 20, UiStyle.AMBER)
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	toast.add_theme_constant_override("outline_size", 8)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.anchor_left = 0.05
	toast.anchor_right = 0.70
	toast.anchor_top = 0.93
	toast.anchor_bottom = 0.98
	toast.visible = false
	add_child(toast)

func _show_info(id: int) -> void:
	if id == 0:
		info_title.text = "The Kingdom of Veerapuram"
		info_place.text = "6 places lit · 42 under mist"
		info_best.text = ""
		info_status.text = "Levels 1, 2 and 3 are ready."
		info_status.add_theme_color_override("font_color", Color(0.5, 0.3, 0.08))
		info_hint.text = "Hover a place to see its rule, mode and best grade. Click to choose."
		return
	var p := _place(id)
	if p.is_empty():
		return
	info_title.text = str(p.name)
	info_place.text = str(p.place) + " — " + str(p.mode)
	info_place.add_theme_color_override("font_color", Color(0.2, 0.36, 0.16) if str(p.mode) == "Easy" else (Color(0.55, 0.36, 0.08) if str(p.mode) == "Medium" else Color(0.34, 0.2, 0.46)))
	var g := str(Game.best.get(id, ""))
	info_best.text = "Best grade: " + (g if g != "" else "—")
	var exists := Game.level_exists(id)
	var unlocked := Game.is_unlocked(id)
	if not exists:
		info_status.text = "Coming soon"
		if not unlocked:
			info_status.text += " — " + Game.unlock_text(id)
		info_status.add_theme_color_override("font_color", Color(0.32, 0.3, 0.4))
	elif not unlocked:
		info_status.text = "Locked — " + Game.unlock_text(id)
		info_status.add_theme_color_override("font_color", Color(0.55, 0.2, 0.12))
	else:
		info_status.text = "Play"
		info_status.add_theme_color_override("font_color", Color(0.16, 0.42, 0.18))
	info_hint.text = "Click to play." if (exists and unlocked) else "Click to see more."

# --- Palm-leaf drawing ---

func _draw() -> void:
	draw_rect(Rect2(0, 0, size.x, size.y), UiStyle.WOOD_DARK)
	# Leaf board with a dark border and faint veins.
	draw_rect(map_rect, LEAF)
	draw_rect(map_rect, Color(0.35, 0.24, 0.14), false, 4.0)
	draw_rect(map_rect.grow(-6.0), Color(0.45, 0.32, 0.18, 0.5), false, 1.0)
	var y := map_rect.position.y + 18.0
	while y < map_rect.end.y:
		draw_line(Vector2(map_rect.position.x + 8, y), Vector2(map_rect.end.x - 8, y), Color(0.45, 0.32, 0.18, 0.08), 1.0)
		y += 22.0

	# River curve.
	var river := PackedVector2Array()
	for i in 26:
		var tt := float(i) / 25.0
		river.append(map_rect.position + Vector2(0.44 + 0.22 * tt + 0.04 * sin(tt * 6.0), 0.02 + 0.96 * tt) * map_rect.size)
	draw_polyline(river, Color(0.2, 0.36, 0.42), 26.0, true)
	draw_polyline(river, Color(0.36, 0.6, 0.62), 18.0, true)
	draw_polyline(river, Color(0.62, 0.8, 0.78), 6.0, true)

	# Region washes: village green, fort hill brown.
	var village: Vector2 = map_rect.position + Vector2(0.26, 0.62) * map_rect.size
	draw_circle(village, map_rect.size.x * 0.2, Color(0.4, 0.52, 0.26, 0.22))
	var fort: Vector2 = map_rect.position + Vector2(0.8, 0.32) * map_rect.size
	draw_circle(fort, map_rect.size.x * 0.19, Color(0.55, 0.38, 0.2, 0.25))

	# Dotted paths between places.
	for i in PLACES.size() - 1:
		_draw_dotted(marker_pos(int(PLACES[i].id)), marker_pos(int(PLACES[i + 1].id)), Color(0.35, 0.24, 0.14, 0.55))

	# 42 faint spots under mist.
	for s in faint_spots:
		var fp: Vector2 = map_rect.position + s * map_rect.size
		draw_circle(fp, 3.5, Color(0.35, 0.26, 0.16, 0.35))
	for mc in [Vector2(0.15, 0.17), Vector2(0.55, 0.14), Vector2(0.85, 0.17), Vector2(0.15, 0.83), Vector2(0.5, 0.86), Vector2(0.85, 0.83)]:
		_draw_mist(map_rect.position + mc * map_rect.size, map_rect.size.x * 0.075, 0.2)

	# Drawn trees.
	for tp in [Vector2(0.1, 0.48), Vector2(0.27, 0.14), Vector2(0.42, 0.84), Vector2(0.58, 0.2), Vector2(0.7, 0.86), Vector2(0.93, 0.34), Vector2(0.16, 0.74), Vector2(0.66, 0.5), Vector2(0.3, 0.44)]:
		_draw_tree(map_rect.position + tp * map_rect.size, 0.8 + 0.25 * sin(tp.x * 20.0))

	# Places.
	var font := UiStyle.font()
	for p in PLACES:
		var id := int(p.id)
		var pos := marker_pos(id)
		var exists := Game.level_exists(id)
		var unlocked := Game.is_unlocked(id)
		var hover := id == hovered
		if hover:
			draw_arc(pos, 34.0, 0.0, TAU, 32, Color(0.95, 0.72, 0.25, 0.95), 4.0, true)
		_draw_place_icon(id, pos, exists and unlocked)
		# Number badge.
		draw_circle(pos + Vector2(22, -22), 11.0, Color(0.24, 0.14, 0.07))
		draw_string(font, pos + Vector2(16, -17), str(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.96, 0.88, 0.68))
		# Name and mode in ink.
		var name_w := 230.0
		var npos := pos + Vector2(-name_w / 2.0, 50.0)
		draw_string(font, npos, str(p.name), HORIZONTAL_ALIGNMENT_CENTER, name_w, 15, INK)
		var mpos := pos + Vector2(-name_w / 2.0, 67.0)
		var mcol := Color(0.2, 0.4, 0.16) if str(p.mode) == "Easy" else (Color(0.58, 0.36, 0.06) if str(p.mode) == "Medium" else Color(0.36, 0.2, 0.5))
		draw_string(font, mpos, str(p.mode), HORIZONTAL_ALIGNMENT_CENTER, name_w, 13, mcol)
		# Mist over locked or unbuilt places.
		if not exists or not unlocked:
			_draw_mist(pos + Vector2(0, -4), 34.0, 0.62 if not exists else 0.5)

func _draw_dotted(a: Vector2, b: Vector2, color: Color) -> void:
	var d := a.distance_to(b)
	var n := int(d / 12.0)
	for i in n:
		if i % 2 == 0:
			var p := a.lerp(b, float(i) / float(maxi(1, n)))
			draw_circle(p, 2.0, color)

func _draw_mist(pos: Vector2, radius: float, alpha: float) -> void:
	var blobs := [Vector2(0, 0), Vector2(-0.55, 0.15), Vector2(0.55, 0.12), Vector2(-0.25, -0.3), Vector2(0.3, -0.28), Vector2(0.0, 0.32)]
	for i in blobs.size():
		var b: Vector2 = blobs[i]
		draw_circle(pos + b * radius, radius * (0.62 + 0.1 * (i % 2)), Color(0.93, 0.94, 0.96, alpha * 0.55))

func _draw_tree(pos: Vector2, s: float) -> void:
	draw_line(pos, pos + Vector2(0, -12 * s), Color(0.32, 0.22, 0.12), 3.0)
	draw_circle(pos + Vector2(0, -20 * s), 9.0 * s, Color(0.3, 0.46, 0.22, 0.9))
	draw_circle(pos + Vector2(-6 * s, -16 * s), 6.0 * s, Color(0.36, 0.52, 0.26, 0.9))
	draw_circle(pos + Vector2(6 * s, -16 * s), 6.0 * s, Color(0.34, 0.5, 0.24, 0.9))

func _draw_place_icon(id: int, pos: Vector2, lit: bool) -> void:
	var roof := Color(0.72, 0.32, 0.18) if lit else Color(0.55, 0.42, 0.3)
	var wall := Color(0.94, 0.86, 0.68) if lit else Color(0.78, 0.7, 0.56)
	var wood := Color(0.35, 0.22, 0.12)
	match id:
		1, 2, 6:
			# Hut: body, roof, door, small window.
			draw_rect(Rect2(pos.x - 16, pos.y - 6, 32, 18), wall)
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-22, -6), pos + Vector2(0, -24), pos + Vector2(22, -6)]), roof)
			draw_rect(Rect2(pos.x - 5, pos.y + 1, 10, 11), wood)
			draw_rect(Rect2(pos.x + 8, pos.y - 2, 5, 5), Color(0.4, 0.55, 0.7))
			if id == 2:
				draw_circle(pos + Vector2(-20, 8), 5.0, Color(0.9, 0.76, 0.4))
				draw_circle(pos + Vector2(-12, 10), 4.0, Color(0.84, 0.7, 0.36))
			if id == 6:
				draw_circle(pos + Vector2(22, -10), 8.0, Color(0.34, 0.5, 0.24))
				draw_line(pos + Vector2(22, -4), pos + Vector2(22, 8), wood, 3.0)
		3:
			# Canal gate: two pillars, beam and water.
			draw_rect(Rect2(pos.x - 20, pos.y - 18, 8, 34), Color(0.62, 0.56, 0.46))
			draw_rect(Rect2(pos.x + 12, pos.y - 18, 8, 34), Color(0.62, 0.56, 0.46))
			draw_rect(Rect2(pos.x - 24, pos.y - 24, 48, 8), roof)
			draw_rect(Rect2(pos.x - 11, pos.y - 14, 22, 24), Color(0.5, 0.34, 0.2))
			draw_line(pos + Vector2(-26, 18), pos + Vector2(26, 18), Color(0.25, 0.5, 0.55), 4.0)
		4:
			# Ghat steps and a small boat.
			for i in 3:
				draw_rect(Rect2(pos.x - 22 + i * 5, pos.y + 4 + i * 5, 44 - i * 10, 4), Color(0.72, 0.62, 0.46))
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-18, -6), pos + Vector2(18, -6), pos + Vector2(12, 4), pos + Vector2(-12, 4)]), Color(0.5, 0.34, 0.2))
			draw_line(pos + Vector2(0, -6), pos + Vector2(0, -24), wood, 2.0)
			draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -24), pos + Vector2(14, -16), pos + Vector2(0, -12)]), Color(0.92, 0.86, 0.7))
		5:
			# Hill fort: mound, wall, battlements and flag.
			draw_circle(pos + Vector2(0, 14), 30.0, Color(0.5, 0.42, 0.26, 0.75))
			draw_rect(Rect2(pos.x - 18, pos.y - 12, 36, 16), Color(0.66, 0.58, 0.46))
			for i in 4:
				draw_rect(Rect2(pos.x - 18 + i * 10, pos.y - 18, 6, 7), Color(0.66, 0.58, 0.46))
			draw_rect(Rect2(pos.x - 5, pos.y - 4, 10, 8), wood)
			draw_line(pos + Vector2(0, -18), pos + Vector2(0, -34), wood, 2.0)
			draw_colored_polygon(PackedVector2Array([pos + Vector2(0, -34), pos + Vector2(14, -29), pos + Vector2(0, -24)]), Color(0.8, 0.3, 0.2))

func _place_at(pos: Vector2) -> int:
	for p in PLACES:
		var id := int(p.id)
		if pos.distance_to(marker_pos(id)) <= 34.0:
			return id
	return 0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var id := _place_at(event.position)
		if id != hovered:
			hovered = id
			_show_info(id)
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var id := _place_at(mb.position)
			if id != 0:
				choose_place(id)

func choose_place(id: int) -> void:
	Sound.play_sfx("button_click", -4.0)
	hovered = id
	_show_info(id)
	queue_redraw()
	if not Game.level_exists(id):
		_toast("Level %d is coming soon." % id)
		return
	if not Game.is_unlocked(id):
		_toast("Locked: " + Game.unlock_text(id))
		return
	Game.current_level = id
	get_tree().change_scene_to_file("res://scenes/level.tscn")

func _toast(text: String) -> void:
	toast_serial += 1
	var my := toast_serial
	toast.text = text
	toast.visible = true
	await get_tree().create_timer(2.5).timeout
	if my == toast_serial and toast != null:
		toast.visible = false

func _back() -> void:
	Sound.play_sfx("button_click", -4.0)
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
