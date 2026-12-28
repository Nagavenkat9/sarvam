extends Control
# Main menu: title, Play, Language, Settings, Quit, and a background server wake-up.

const UiStyle = preload("res://scripts/ui_style.gd")
const Settings = preload("res://scripts/settings.gd")

const LANG_NAMES := {"en": "English", "te": "తెలుగు", "hi": "हिन्दी"}

var status_dot: Panel
var status_label: Label
var lang_btn: Button
var lang_panel: Control
var lang_buttons := {}
var settings_panel: Control
var health_busy := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiStyle.make_theme()
	_build()
	_wake_server()

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiStyle.WOOD_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Warm wood band behind the title with a turmeric line under it.
	var band := ColorRect.new()
	band.color = Color(0.27, 0.15, 0.085)
	band.anchor_right = 1.0
	band.anchor_bottom = 0.42
	add_child(band)
	var line := ColorRect.new()
	line.color = UiStyle.AMBER
	line.anchor_right = 1.0
	line.anchor_top = 0.42
	line.anchor_bottom = 0.42
	line.offset_bottom = 4
	add_child(line)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	center.add_child(v)

	var title := UiStyle.label("WHO BROKE YOU", 78, UiStyle.AMBER)
	title.add_theme_font_override("font", UiStyle.bold_font())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := UiStyle.label("A voice-driven game of power", 22, UiStyle.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 30)
	v.add_child(gap)

	var play_btn := _menu_button("Play")
	play_btn.pressed.connect(_on_play)
	v.add_child(play_btn)
	lang_btn = _menu_button("Language")
	lang_btn.pressed.connect(_open_lang)
	v.add_child(lang_btn)
	var settings_btn := _menu_button("Settings")
	settings_btn.pressed.connect(_open_settings)
	v.add_child(settings_btn)
	var quit_btn := _menu_button("Quit")
	quit_btn.pressed.connect(func(): get_tree().quit())
	v.add_child(quit_btn)

	# Small server status dot, bottom-left. Never blocks the menu.
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 8)
	status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	status.offset_left = 24
	status.offset_top = -44
	status.offset_right = 620
	status.offset_bottom = -16
	add_child(status)
	status_dot = Panel.new()
	status_dot.custom_minimum_size = Vector2(14, 14)
	status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.add_child(status_dot)
	status_label = UiStyle.label("Checking server…", 16, Color(0.75, 0.75, 0.8))
	status.add_child(status_label)
	_set_status(Color(0.85, 0.75, 0.4), "Checking server…")

	_build_lang_panel()
	settings_panel = Settings.new()
	settings_panel.name = "Settings"
	add_child(settings_panel)
	settings_panel.closed.connect(_refresh_lang)

func _menu_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(340, 56)
	b.add_theme_font_size_override("font_size", 24)
	return b

func _build_lang_panel() -> void:
	lang_panel = Control.new()
	lang_panel.name = "Language"
	lang_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lang_panel.visible = false
	add_child(lang_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.025, 0.015, 0.84)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lang_panel.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lang_panel.add_child(center)
	var panel := UiStyle.panel(UiStyle.WOOD, UiStyle.BORDER, 28)
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	var title := UiStyle.label("Language", 30, UiStyle.AMBER)
	title.add_theme_font_override("font", UiStyle.bold_font())
	v.add_child(title)
	v.add_child(UiStyle.label("Choose the language the characters speak.", 17, UiStyle.DIM))
	for code in ["te", "hi", "en"]:
		var b := Button.new()
		b.text = LANG_NAMES[code]
		b.custom_minimum_size = Vector2(0, 54)
		b.add_theme_font_size_override("font_size", 26)
		b.pressed.connect(_choose_lang.bind(code))
		v.add_child(b)
		lang_buttons[code] = b
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(120, 44)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.pressed.connect(func(): lang_panel.visible = false)
	v.add_child(back)
	_refresh_lang()

func _refresh_lang() -> void:
	lang_btn.text = "Language — " + str(LANG_NAMES.get(Game.lang, "English"))
	for code in lang_buttons:
		var col := UiStyle.AMBER if code == Game.lang else UiStyle.TEXT
		lang_buttons[code].add_theme_color_override("font_color", col)

func _choose_lang(code: String) -> void:
	Game.set_lang(code)
	_refresh_lang()
	lang_panel.visible = false

func _open_lang() -> void:
	lang_panel.visible = true

func _open_settings() -> void:
	settings_panel.open()

func _on_play() -> void:
	get_tree().change_scene_to_file("res://scenes/map.tscn")

# --- Server wake-up (background, never blocks the menu) ---

func _wake_server() -> void:
	if health_busy:
		return
	health_busy = true
	_set_status(Color(0.85, 0.75, 0.4), "Waking server…")
	var res: Dictionary = await Api.health()
	health_busy = false
	if not is_inside_tree():
		return
	if res.ok:
		var fake := bool(res.data.get("fake", false))
		_set_status(Color(0.35, 0.85, 0.45), "Server ready" + (" (fake mode)" if fake else ""))
	else:
		_set_status(Color(0.9, 0.35, 0.35), "Server offline — the game will try again when you play")

func _set_status(color: Color, text: String) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(7)
	status_dot.add_theme_stylebox_override("panel", sb)
	status_label.text = text

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and lang_panel.visible:
		get_viewport().set_input_as_handled()
		lang_panel.visible = false
