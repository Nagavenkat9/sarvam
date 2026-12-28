extends Control
# Clue notebook: a page with three lines. Each found clue writes itself in.

signal closed

const UiStyle = preload("res://scripts/ui_style.gd")

var clues: Array = []
var found: Dictionary = {}
var rows: Array[Label] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()

func _build() -> void:
	theme = UiStyle.make_theme()

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.025, 0.015, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := UiStyle.panel(Color(0.24, 0.17, 0.09, 0.98), Color(0.6, 0.4, 0.2), 28)
	panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	v.add_child(_label("Clue Notebook", 32, Color(0.95, 0.88, 0.7)))
	v.add_child(_label("Tab or Esc to close", 15, Color(0.6, 0.56, 0.48)))
	v.add_child(HSeparator.new())
	for i in 3:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		v.add_child(row)
		row.add_child(_label(str(i + 1) + ".", 22, Color(0.75, 0.65, 0.45)))
		var l := _label("— empty —", 22, Color(0.55, 0.5, 0.42))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		rows.append(l)

func _label(text: String, size: int, color: Color) -> Label:
	return UiStyle.label(text, size, color)

func set_clues(clue_list: Array, found_map: Dictionary) -> void:
	clues = clue_list
	found = found_map
	_update()

func _update() -> void:
	for i in rows.size():
		if i < clues.size() and found.has(clues[i].id):
			rows[i].text = clues[i].text
			rows[i].add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
		else:
			rows[i].text = "— empty —"
			rows[i].add_theme_color_override("font_color", Color(0.55, 0.5, 0.42))

func open() -> void:
	_update()
	visible = true

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("notebook") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		visible = false
		closed.emit()
