extends Control
# Level map: 6 lit places and 42 faint spots under mist. Hover for details, click to play.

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

	# Right side: hover details.
	var panel := UiStyle.panel(Color(0.11, 0.11, 0.14, 0.96), Color(0.4, 0.4, 0.46), 20)
	panel.anchor_left = 0.74
	panel.anchor_right = 0.98
	panel.anchor_top = 0.14
	panel.anchor_bottom = 0.94
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	info_title = UiStyle.label("", 24, UiStyle.AMBER)
	info_title.add_theme_font_override("font", UiStyle.bold_font())
	info_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info_title)
	info_place = UiStyle.label("", 18, UiStyle.TEXT)
	info_place.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info_place)
	info_best = UiStyle.label("", 18, UiStyle.TEXT)
	v.add_child(info_best)
	info_status = UiStyle.label("", 19, UiStyle.AMBER)
	info_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info_status)
	info_hint = UiStyle.label("", 15, UiStyle.DIM)
	info_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info_hint)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)
	v.add_child(HSeparator.new())
	v.add_child(UiStyle.label("Modes", 15, UiStyle.DIM))
	for mode_name in ["Easy", "Medium", "Hard"]:
		var l := UiStyle.label(mode_name, 16, MODE_COLORS[mode_name])
		v.add_child(l)
	v.add_child(UiStyle.label("42 places sleep under the mist.", 14, Color(0.55, 0.6, 0.68)))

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
		info_status.text = "Only Level 2 can be played now."
		info_status.add_theme_color_override("font_color", UiStyle.AMBER)
		info_hint.text = "Hover a place to see its rule, mode and best grade. Click to choose."
		return
	var p := _place(id)
	if p.is_empty():
		return
	info_title.text = str(p.name)
	info_place.text = str(p.place) + " — " + str(p.mode)
	info_place.add_theme_color_override("font_color", MODE_COLORS.get(str(p.mode), UiStyle.TEXT))
	var g := str(Game.best.get(id, ""))
	info_best.text = "Best grade: " + (g if g != "" else "—")
	var exists := Game.level_exists(id)
	var unlocked := Game.is_unlocked(id)
	if not exists:
		info_status.text = "Coming soon"
		if not unlocked:
			info_status.text += " — " + Game.unlock_text(id)
		info_status.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	elif not unlocked:
		info_status.text = "Locked — " + Game.unlock_text(id)
		info_status.add_theme_color_override("font_color", Color(0.9, 0.5, 0.45))
	else:
		info_status.text = "Play"
		info_status.add_theme_color_override("font_color", Color(0.55, 0.9, 0.55))
	info_hint.text = "Click to play." if (exists and unlocked) else "Click to see more."

func _draw() -> void:
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.06, 0.07, 0.09))
	draw_rect(map_rect, Color(0.13, 0.14, 0.12))
	draw_rect(map_rect, Color(0.35, 0.32, 0.24), false, 2.0)

	# Village, river and fort regions.
	var village: Vector2 = map_rect.position + Vector2(0.26, 0.62) * map_rect.size
	draw_circle(village, map_rect.size.x * 0.22, Color(0.2, 0.3, 0.18, 0.35))
	var fort: Vector2 = map_rect.position + Vector2(0.82, 0.32) * map_rect.size
	draw_circle(fort, map_rect.size.x * 0.2, Color(0.32, 0.22, 0.16, 0.4))

	# River curve.
	var river := PackedVector2Array()
	for i in 24:
		var t := float(i) / 23.0
		var rp: Vector2 = map_rect.position + Vector2(0.44 + 0.22 * t + 0.04 * sin(t * 6.0), 0.02 + 0.96 * t) * map_rect.size
		river.append(rp)
	draw_polyline(river, Color(0.2, 0.36, 0.48), 22.0, true)
	draw_polyline(river, Color(0.3, 0.5, 0.62), 10.0, true)

	# Paths between places.
	for i in PLACES.size() - 1:
		draw_line(marker_pos(int(PLACES[i].id)), marker_pos(int(PLACES[i + 1].id)), Color(0.6, 0.55, 0.4, 0.35), 3.0, true)

	# 42 faint spots under mist.
	for s in faint_spots:
		var fp: Vector2 = map_rect.position + s * map_rect.size
		draw_circle(fp, 5.0, Color(0.75, 0.8, 0.85, 0.22))
		draw_circle(fp, 2.0, Color(0.85, 0.88, 0.92, 0.3))
	for m in [Vector2(0.14, 0.16), Vector2(0.5, 0.14), Vector2(0.86, 0.16), Vector2(0.14, 0.84), Vector2(0.5, 0.86), Vector2(0.86, 0.84), Vector2(0.3, 0.5), Vector2(0.7, 0.5)]:
		var mp: Vector2 = map_rect.position + m * map_rect.size
		draw_circle(mp, map_rect.size.x * 0.10, Color(0.75, 0.82, 0.9, 0.05))

	# 6 lit places.
	var font := UiStyle.font()
	for p in PLACES:
		var id := int(p.id)
		var pos := marker_pos(id)
		var mode_col: Color = MODE_COLORS.get(str(p.mode), Color.WHITE)
		var exists := Game.level_exists(id)
		var unlocked := Game.is_unlocked(id)
		var hover := id == hovered
		draw_circle(pos, 30.0 if hover else 26.0, Color(mode_col.r, mode_col.g, mode_col.b, 0.18))
		var fill := mode_col if (exists and unlocked) else Color(mode_col.r * 0.55, mode_col.g * 0.55, mode_col.b * 0.55)
		draw_circle(pos, 17.0, fill)
		draw_arc(pos, 17.0, 0.0, TAU, 32, Color(0.08, 0.08, 0.1), 3.0, true)
		if hover:
			draw_arc(pos, 23.0, 0.0, TAU, 32, Color(1, 1, 1, 0.9), 3.0, true)
		elif exists and unlocked:
			draw_arc(pos, 21.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.45, 0.8), 2.0, true)
		var num := str(id)
		var nw := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, pos + Vector2(-nw / 2.0, 6.0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.08, 0.08, 0.1))
		var name_w := 230.0
		var npos := pos + Vector2(-name_w / 2.0, 42.0)
		draw_string_outline(font, npos, str(p.name), HORIZONTAL_ALIGNMENT_CENTER, name_w, 15, 6, Color(0.05, 0.05, 0.06))
		draw_string(font, npos, str(p.name), HORIZONTAL_ALIGNMENT_CENTER, name_w, 15, Color(0.95, 0.93, 0.88))
		var mpos := pos + Vector2(-name_w / 2.0, 60.0)
		draw_string_outline(font, mpos, str(p.mode), HORIZONTAL_ALIGNMENT_CENTER, name_w, 13, 5, Color(0.05, 0.05, 0.06))
		draw_string(font, mpos, str(p.mode), HORIZONTAL_ALIGNMENT_CENTER, name_w, 13, mode_col)

func _place_at(pos: Vector2) -> int:
	for p in PLACES:
		var id := int(p.id)
		if pos.distance_to(marker_pos(id)) <= 30.0:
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
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
