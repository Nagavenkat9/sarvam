extends Control
# Pause menu shown on Esc while exploring.

signal resumed
signal restart
signal to_map

const UiStyle = preload("res://scripts/ui_style.gd")

var resume_btn: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiStyle.make_theme()
	visible = false
	_build()

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.025, 0.015, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UiStyle.panel(UiStyle.WOOD, UiStyle.BORDER, 28)
	panel.custom_minimum_size = Vector2(420, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var title := UiStyle.label("Paused", 34, UiStyle.AMBER)
	title.add_theme_font_override("font", UiStyle.bold_font())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	resume_btn = _button("Resume")
	resume_btn.pressed.connect(_resume)
	v.add_child(resume_btn)
	var restart_btn := _button("Restart level")
	restart_btn.pressed.connect(func(): _leave("restart"))
	v.add_child(restart_btn)
	var map_btn := _button("Back to map")
	map_btn.pressed.connect(func(): _leave("map"))
	v.add_child(map_btn)

func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_size_override("font_size", 22)
	return b

func open() -> void:
	visible = true
	resume_btn.grab_focus()

func _resume() -> void:
	Sound.play_sfx("button_click", -4.0)
	visible = false
	resumed.emit()

func _leave(what: String) -> void:
	Sound.play_sfx("button_click", -4.0)
	visible = false
	if what == "restart":
		restart.emit()
	else:
		to_map.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_resume()
