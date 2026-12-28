extends Control
# The grade screen: a big letter stamps down, then the four score parts fill.

signal play_again
signal back_to_map
signal quit

const UiStyle = preload("res://scripts/ui_style.gd")

var letter: Label
var score_label: Label
var level_label: Label
var parts_box: VBoxContainer
var best_label: Label
var lesson_label: Label
var map_btn: Button
var stamp: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()

func _build() -> void:
	theme = UiStyle.make_theme()

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.025, 0.015, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := _panel(UiStyle.WOOD)
	panel.custom_minimum_size = Vector2(940, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 28)
	v.add_child(top)

	var seal := CenterContainer.new()
	seal.custom_minimum_size = Vector2(240, 220)
	top.add_child(seal)
	letter = Label.new()
	letter.text = "A"
	letter.add_theme_font_size_override("font_size", 190)
	letter.add_theme_color_override("font_color", UiStyle.AMBER)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.custom_minimum_size = Vector2(220, 200)
	letter.pivot_offset = Vector2(110, 100)
	seal.add_child(letter)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	top.add_child(right)
	level_label = _label("LEVEL 2 — RESULT", 16, Color(0.6, 0.6, 0.66))
	right.add_child(level_label)
	score_label = _label("", 34, Color(0.96, 0.95, 0.92))
	right.add_child(score_label)
	parts_box = VBoxContainer.new()
	parts_box.add_theme_constant_override("separation", 8)
	right.add_child(parts_box)

	v.add_child(HSeparator.new())
	v.add_child(_label("YOUR BEST LINE", 15, Color(0.6, 0.6, 0.66)))
	best_label = _label("", 22, Color(0.96, 0.95, 0.92))
	best_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(best_label)
	v.add_child(_label("THE LESSON", 15, Color(0.6, 0.6, 0.66)))
	lesson_label = _label("", 22, Color(1.0, 0.85, 0.55))
	lesson_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(lesson_label)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 12)
	v.add_child(buttons)
	map_btn = Button.new()
	map_btn.text = "Back to map"
	map_btn.custom_minimum_size = Vector2(160, 46)
	map_btn.pressed.connect(func(): Sound.play_sfx("button_click", -4.0); back_to_map.emit())
	buttons.add_child(map_btn)
	var again := Button.new()
	again.text = "Play again"
	again.custom_minimum_size = Vector2(150, 46)
	again.pressed.connect(func(): Sound.play_sfx("button_click", -4.0); play_again.emit())
	buttons.add_child(again)
	var quit_btn := Button.new()
	quit_btn.text = "Quit"
	quit_btn.custom_minimum_size = Vector2(110, 46)
	quit_btn.pressed.connect(func(): quit.emit())
	buttons.add_child(quit_btn)

func _label(text: String, size: int, color: Color) -> Label:
	return UiStyle.label(text, size, color)

func _panel(color: Color) -> PanelContainer:
	return UiStyle.panel(color, UiStyle.BORDER, 28)

func show_grade(data: Dictionary, level := 2) -> void:
	visible = true
	level_label.text = "LEVEL " + str(level) + " — RESULT"
	var g := str(data.get("grade", "D"))
	if g == "S" or g == "A" or g == "B":
		Sound.play_music("win_sting")
	else:
		Sound.play_music("lose_sting")
	Sound.play_sfx("seal_stamp", -2.0)
	if stamp != null and stamp.is_valid():
		stamp.kill()
	for child in parts_box.get_children():
		parts_box.remove_child(child)
		child.queue_free()
	score_label.text = ""
	best_label.text = ""
	lesson_label.text = ""
	letter.text = str(data.get("grade", "D"))
	letter.modulate.a = 0.0
	letter.scale = Vector2(3.2, 3.2)

	# Stamp the letter down like a royal seal.
	stamp = create_tween()
	stamp.set_parallel(true)
	stamp.tween_property(letter, "modulate:a", 1.0, 0.12)
	stamp.tween_property(letter, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await stamp.finished

	# Fill the four score parts one after another.
	var parts: Dictionary = data.get("parts", {})
	var rows := [
		["Clues", int(parts.get("clues", 0)), 30],
		["Tries", int(parts.get("tries", 0)), 25],
		["Cleverness", int(parts.get("clever", 0)), 25],
		["Flip", int(parts.get("flip", 0)), 20],
	]
	for r in rows:
		await _fill_row(r[0], r[1], r[2])
	var pen := int(parts.get("retry", 0))
	if pen != 0:
		parts_box.add_child(_label("Restarts: " + str(-abs(pen)), 18, Color(0.9, 0.55, 0.45)))
	score_label.text = "Score: " + str(int(data.get("score", 0))) + " / 100"
	best_label.text = "\"" + str(data.get("best_line", "")) + "\""
	lesson_label.text = str(data.get("lesson", ""))

func _fill_row(row_name: String, value: int, max_value: int) -> void:
	Sound.play_sfx("bar_fill", -8.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parts_box.add_child(row)
	var nl := _label(row_name, 19, Color(0.88, 0.88, 0.9))
	nl.custom_minimum_size = Vector2(120, 0)
	row.add_child(nl)
	var bar := ProgressBar.new()
	bar.max_value = max_value
	bar.value = 0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 24)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiStyle.AMBER
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = UiStyle.WOOD_LIGHT
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	row.add_child(bar)
	var vl := _label("0 / " + str(max_value), 18, Color(0.8, 0.8, 0.84))
	vl.custom_minimum_size = Vector2(84, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(vl)
	var tw := create_tween()
	tw.tween_property(bar, "value", float(value), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float): vl.text = str(int(round(v))) + " / " + str(max_value), 0.0, float(value), 0.35)
	await tw.finished
