extends Control
# Settings panel: volume, fullscreen, server address and Judge mode.

signal closed

const UiStyle = preload("res://scripts/ui_style.gd")

var music_slider: HSlider
var music_label: Label
var sound_slider: HSlider
var sound_label: Label
var full_check: CheckButton
var pixel_buttons := {}
var server_edit: LineEdit
var judge_check: CheckButton
var back_btn: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiStyle.make_theme()
	visible = false
	_build()

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.025, 0.015, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UiStyle.panel(UiStyle.WOOD, UiStyle.BORDER, 28)
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)
	var title := UiStyle.label("Settings", 32, UiStyle.AMBER)
	title.add_theme_font_override("font", UiStyle.bold_font())
	v.add_child(title)
	v.add_child(HSeparator.new())

	# Music and Sound volumes.
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 14)
	v.add_child(row1)
	var l1 := UiStyle.label("Music", 20, UiStyle.TEXT)
	l1.custom_minimum_size = Vector2(180, 0)
	row1.add_child(l1)
	music_slider = HSlider.new()
	music_slider.min_value = 0
	music_slider.max_value = 100
	music_slider.step = 1
	music_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	music_slider.value_changed.connect(_on_music)
	row1.add_child(music_slider)
	music_label = UiStyle.label("100%", 18, UiStyle.TEXT)
	music_label.custom_minimum_size = Vector2(60, 0)
	music_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row1.add_child(music_label)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 14)
	v.add_child(row2)
	var l2 := UiStyle.label("Sound", 20, UiStyle.TEXT)
	l2.custom_minimum_size = Vector2(180, 0)
	row2.add_child(l2)
	sound_slider = HSlider.new()
	sound_slider.min_value = 0
	sound_slider.max_value = 100
	sound_slider.step = 1
	sound_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sound_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sound_slider.value_changed.connect(_on_sound)
	row2.add_child(sound_slider)
	sound_label = UiStyle.label("100%", 18, UiStyle.TEXT)
	sound_label.custom_minimum_size = Vector2(60, 0)
	sound_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row2.add_child(sound_label)

	# Fullscreen.
	full_check = CheckButton.new()
	full_check.text = "Fullscreen"
	full_check.add_theme_font_size_override("font_size", 20)
	full_check.toggled.connect(_on_fullscreen)
	v.add_child(full_check)

	# Pixel look.
	v.add_child(UiStyle.label("Pixel look", 20, UiStyle.TEXT))
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 8)
	v.add_child(prow)
	for item in [["strong", "Strong 480×270"], ["light", "Light 960×540"], ["off", "Off (full window)"]]:
		var pb := Button.new()
		pb.text = item[1]
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 42)
		pb.add_theme_font_size_override("font_size", 16)
		pb.pressed.connect(_on_pixel.bind(item[0]))
		prow.add_child(pb)
		pixel_buttons[item[0]] = pb

	# Server address.
	v.add_child(UiStyle.label("Server address", 20, UiStyle.TEXT))
	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 10)
	v.add_child(row3)
	server_edit = LineEdit.new()
	server_edit.placeholder_text = Game.DEFAULT_SERVER
	server_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	server_edit.custom_minimum_size = Vector2(0, 44)
	server_edit.text_submitted.connect(_on_server_submit)
	server_edit.focus_exited.connect(_apply_server)
	row3.add_child(server_edit)
	var apply_btn := Button.new()
	apply_btn.text = "Apply"
	apply_btn.custom_minimum_size = Vector2(100, 44)
	apply_btn.pressed.connect(_apply_server)
	row3.add_child(apply_btn)
	v.add_child(UiStyle.label("Default: " + Game.DEFAULT_SERVER, 15, UiStyle.DIM))

	# Judge mode.
	judge_check = CheckButton.new()
	judge_check.text = "Judge mode"
	judge_check.add_theme_font_size_override("font_size", 20)
	judge_check.toggled.connect(_on_judge)
	v.add_child(judge_check)
	var jh := UiStyle.label("Unlocks every finished level. Levels not built yet still say Coming soon.", 15, UiStyle.DIM)
	jh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(jh)

	var rowb := HBoxContainer.new()
	rowb.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(rowb)
	back_btn = Button.new()
	back_btn.text = "Back"
	back_btn.custom_minimum_size = Vector2(140, 46)
	back_btn.pressed.connect(_close)
	rowb.add_child(back_btn)

func open() -> void:
	music_slider.set_value_no_signal(Game.music_volume)
	music_label.text = str(Game.music_volume) + "%"
	sound_slider.set_value_no_signal(Game.sound_volume)
	sound_label.text = str(Game.sound_volume) + "%"
	full_check.set_pressed_no_signal(Game.fullscreen)
	server_edit.text = Game.server_url
	judge_check.set_pressed_no_signal(Game.judge)
	_refresh_pixel()
	visible = true
	back_btn.grab_focus()

func _on_music(v: float) -> void:
	Game.set_music_volume(int(round(v)))
	music_label.text = str(Game.music_volume) + "%"

func _on_sound(v: float) -> void:
	Game.set_sound_volume(int(round(v)))
	sound_label.text = str(Game.sound_volume) + "%"
	Sound.play_sfx("button_click", -4.0)

func _on_fullscreen(on: bool) -> void:
	Game.set_fullscreen(on)

func _on_pixel(mode: String) -> void:
	Sound.play_sfx("button_click", -4.0)
	Game.set_pixel_mode(mode)
	_refresh_pixel()

func _refresh_pixel() -> void:
	for code in pixel_buttons:
		var col := UiStyle.AMBER if code == Game.pixel_mode else UiStyle.TEXT
		pixel_buttons[code].add_theme_color_override("font_color", col)

func _on_server_submit(_text: String) -> void:
	_apply_server()

func _apply_server() -> void:
	Game.set_server_url(server_edit.text)
	server_edit.text = Game.server_url

func _on_judge(on: bool) -> void:
	Game.set_judge(on)

func _close() -> void:
	Sound.play_sfx("button_click", -4.0)
	_apply_server()
	visible = false
	closed.emit()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
