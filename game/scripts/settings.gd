extends Control
# VeerOS Control Panel. The desktop voice shortcut opens the third tab.

signal closed

const Kit = preload("res://ui/xp_kit.gd")

var win: Kit.XpWindow
var tabs: Kit.XpTabs
var language := ""
var music_slider: HSlider
var music_label: Label
var sound_slider: HSlider
var sound_label: Label
var full_check: CheckBox
var pixel_buttons := {}
var voice_state: Label
var mic_state: Label
var server_edit: LineEdit
var judge_check: CheckBox
var back_btn: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

func _build() -> void:
	language = Game.lang
	win = Kit.dialog(self, Kit.T("settings_title"), {"icon": "settings", "size": Vector2(660, 410), "pad": 16})
	win.closed.connect(_close)
	tabs = Kit.tabs([Kit.T("tab_sound"), Kit.T("tab_display"), Kit.T("tab_voice"), Kit.T("tab_game")],
			{"tab_w": 122, "pad": 18})
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.content.add_child(tabs)
	_build_sound()
	_build_display()
	_build_voice()
	_build_game()
	back_btn = Kit.button(Kit.T("back"), {"min_size": Vector2(124, 34), "default": true, "font_size": 14})
	back_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	back_btn.pressed.connect(_close)
	win.content.add_child(back_btn)

func _page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	tabs.add_page(page)
	return page

func _heading(page: Control, icon: String, title: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	row.add_child(Kit.icon(icon, 30, {"color": Kit.C_LINK}))
	row.add_child(Kit.label(Kit.T(title), 17, Kit.C_LINK, true))

func _description(page: Control, key: String) -> void:
	var label := Kit.label(Kit.T(key), 14, Kit.C_DIM)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(label)

func _build_sound() -> void:
	var page := _page()
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override("separation", 16)
	music_slider = Kit.slider()
	music_slider.value_changed.connect(_on_music)
	music_label = Kit.label("", 16, Kit.C_LINK, true)
	sound_slider = Kit.slider()
	sound_slider.value_changed.connect(_on_sound)
	sound_label = Kit.label("", 16, Kit.C_LINK, true)
	_volume_row(page, "music", music_slider, music_label)
	page.add_child(Kit.hline())
	_volume_row(page, "sound", sound_slider, sound_label)

func _volume_row(page: Control, key: String, slider: HSlider, value: Label) -> void:
	_heading(page, "volume", key)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	page.add_child(row)
	slider.tick_count = 11
	row.add_child(slider)
	value.custom_minimum_size.x = 60
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)

func _build_display() -> void:
	var page := _page()
	full_check = Kit.check_box(Kit.T("fullscreen"), {"size": 15})
	full_check.toggled.connect(_on_fullscreen)
	page.add_child(full_check)
	page.add_child(Kit.hline())
	_heading(page, "computer", "pixel_look")
	var group := ButtonGroup.new()
	for code in Game.PIXEL_MODES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		page.add_child(row)
		var choice := Kit.radio_button(Kit.T("pixel_" + code), group, {"size": 14})
		choice.custom_minimum_size.x = 212
		choice.pressed.connect(_on_pixel.bind(code))
		row.add_child(choice)
		pixel_buttons[code] = choice
		var desc := Kit.label(Kit.T("pixel_" + code + "_desc"), 13, Kit.C_DIM)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(desc)

func _build_voice() -> void:
	var page := _page()
	_heading(page, "voice", "voice_settings")
	_description(page, "voice_help")
	page.add_child(Kit.hline())
	voice_state = Kit.label("", 15, Kit.C_LINK, true)
	page.add_child(voice_state)
	mic_state = Kit.label("", 14, Kit.C_DIM)
	mic_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(mic_state)
	var check := Kit.button(Kit.T("check_mic"), {"min_size": Vector2(220, 32), "font_size": 14})
	check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	check.pressed.connect(_check_mic)
	page.add_child(check)

func _check_mic() -> void:
	# Inspect device names only. Recording and consent stay in the conversation screen.
	mic_state.text = Kit.T("no_mic")
	if AudioServer.get_driver_name() != "Dummy":
		for device in AudioServer.get_input_device_list():
			if device != "Default":
				mic_state.text = Kit.T("mic_found")
				break

func _build_game() -> void:
	var page := _page()
	_heading(page, "network", "server_address")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	server_edit = Kit.text_box({"h": 34, "size": 15, "placeholder": Game.DEFAULT_SERVER})
	server_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	server_edit.text_submitted.connect(_on_server_submit)
	server_edit.focus_exited.connect(_apply_server)
	row.add_child(server_edit)
	var apply := Kit.button(Kit.T("apply"), {"min_size": Vector2(108, 34), "font_size": 14})
	apply.pressed.connect(_apply_server)
	row.add_child(apply)
	page.add_child(Kit.label(Kit.Tf("server_default", [Game.DEFAULT_SERVER]), 14, Kit.C_DIM))
	page.add_child(Kit.hline())
	judge_check = Kit.check_box(Kit.T("judge_mode"), {"size": 15})
	judge_check.toggled.connect(_on_judge)
	page.add_child(judge_check)
	_description(page, "judge_desc")

func open() -> void:
	open_tab(0)

func open_tab(index: int) -> void:
	# Desktop language changes can happen without reloading the menu scene.
	if win == null or language != Game.lang:
		for child in get_children():
			child.free()
		pixel_buttons.clear()
		_build()
	voice_state.text = Kit.Tf("voice_consent_state", [Kit.T("voice_allowed" if Game.voice_ok else "voice_not_asked")])
	_check_mic()
	music_slider.set_value_no_signal(Game.music_volume)
	music_label.text = str(Game.music_volume) + "%"
	sound_slider.set_value_no_signal(Game.sound_volume)
	sound_label.text = str(Game.sound_volume) + "%"
	full_check.set_pressed_no_signal(Game.fullscreen)
	server_edit.text = Game.server_url
	judge_check.set_pressed_no_signal(Game.judge)
	_refresh_pixel()
	tabs.select(index)
	win.open()
	show()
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
		pixel_buttons[code].set_pressed_no_signal(code == Game.pixel_mode)

func _on_server_submit(_text: String) -> void:
	_apply_server()

func _apply_server() -> void:
	Game.set_server_url(server_edit.text)
	server_edit.text = Game.server_url

func _on_judge(on: bool) -> void:
	Game.set_judge(on)

func _close() -> void:
	_apply_server()
	visible = false
	closed.emit()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Sound.play_sfx("button_click", -4.0)
		_close()
