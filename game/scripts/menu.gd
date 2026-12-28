extends Control
# Main menu: a slow camera over the live village at dusk, a cracked title and simple text buttons.

const UiStyle = preload("res://scripts/ui_style.gd")
const Settings = preload("res://scripts/settings.gd")

const LANG_NAMES := {"en": "English", "te": "తెలుగు", "hi": "हिन्दी"}
const CRACK_SHADER := """
shader_type canvas_item;
uniform vec3 ink : source_color = vec3(0.98, 0.78, 0.32);
uniform vec3 ink_hi : source_color = vec3(1.0, 0.93, 0.7);
uniform vec3 crack : source_color = vec3(0.16, 0.07, 0.03);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = UV * vec2(16.0, 3.2);
	float n1 = noise(p * 1.6 + 2.0);
	float n2 = noise(p * vec2(3.0, 1.4) + 9.0);
	float cr = smoothstep(0.045, 0.0, abs(n1 - 0.52));
	cr = max(cr, smoothstep(0.03, 0.0, abs(n2 - 0.5)) * 0.85);
	vec3 col = mix(ink, ink_hi, smoothstep(0.0, 0.3, c.a) * 0.25);
	col = mix(col, crack, cr * 0.9);
	COLOR = vec4(col, c.a);
}
"""
const SHADE_SHADER := """
shader_type canvas_item;
void fragment() {
	float y = UV.y;
	float a = 0.62 - 0.42 * smoothstep(0.0, 0.42, y) + 0.38 * smoothstep(0.55, 1.0, y);
	COLOR = vec4(0.04, 0.03, 0.04, clamp(a, 0.0, 0.85));
}
"""

var status_dot: Panel
var status_label: Label
var lang_btn: Button
var lang_panel: Control
var lang_buttons := {}
var settings_panel: Control
var health_busy := false
var view: SubViewport
var cam: Camera3D
var t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiStyle.make_theme()
	_build()
	Sound.play_music("menu_theme")
	_wake_server()

func _exit_tree() -> void:
	Sound.stop_music()

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_dusk_view()

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	var ssh := Shader.new()
	ssh.code = SHADE_SHADER
	sm.shader = ssh
	shade.material = sm
	add_child(shade)

	# Title: shadow + cracked lettering.
	var title_box := VBoxContainer.new()
	title_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title_box.offset_left = -560
	title_box.offset_right = 560
	title_box.offset_top = 42
	title_box.offset_bottom = 210
	title_box.add_theme_constant_override("separation", 2)
	add_child(title_box)
	var title_holder := Control.new()
	title_holder.custom_minimum_size = Vector2(0, 112)
	title_box.add_child(title_holder)
	var shadow := UiStyle.label("WHO BROKE YOU", 96, Color(0.05, 0.03, 0.02, 0.85))
	shadow.add_theme_font_override("font", UiStyle.bold_font())
	shadow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shadow.offset_left = 5
	shadow.offset_top = 6
	title_holder.add_child(shadow)
	var title := UiStyle.label("WHO BROKE YOU", 96, Color.WHITE)
	title.add_theme_font_override("font", UiStyle.bold_font())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tm := ShaderMaterial.new()
	var tsh := Shader.new()
	tsh.code = CRACK_SHADER
	tm.shader = tsh
	title.material = tm
	title_holder.add_child(title)
	var sub := UiStyle.label("A voice-driven game of power", 22, Color(0.9, 0.84, 0.72))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(sub)

	# Simple text buttons.
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 120
	add_child(center)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	center.add_child(v)
	var play_btn := _text_button("Play", 34)
	play_btn.pressed.connect(_on_play)
	v.add_child(play_btn)
	lang_btn = _text_button("Language", 30)
	lang_btn.pressed.connect(_open_lang)
	v.add_child(lang_btn)
	var settings_btn := _text_button("Settings", 30)
	settings_btn.pressed.connect(_open_settings)
	v.add_child(settings_btn)
	var quit_btn := _text_button("Quit", 30)
	quit_btn.pressed.connect(func(): get_tree().quit())
	v.add_child(quit_btn)

	# Small server status dot, bottom-left.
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
	status_label = UiStyle.label("Checking server…", 16, Color(0.8, 0.8, 0.85))
	status.add_child(status_label)
	_set_status(Color(0.85, 0.75, 0.4), "Checking server…")

	_build_lang_panel()
	settings_panel = Settings.new()
	settings_panel.name = "Settings"
	add_child(settings_panel)
	settings_panel.closed.connect(_refresh_lang)

func _build_dusk_view() -> void:
	view = SubViewport.new()
	view.name = "DuskView"
	view.size = Vector2i(960, 540)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = false
	view.use_debanding = false
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.12, 0.24)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.5, 0.78)
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.fog_enabled = true
	env.fog_light_color = Color(0.22, 0.26, 0.45)
	env.fog_density = 0.004
	we.environment = env
	view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-18, -55, 0)
	sun.light_color = Color(1.0, 0.58, 0.34)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	view.add_child(sun)
	var village: Node3D = preload("res://scenes/places/village.tscn").instantiate()
	view.add_child(village)
	for lbl in village.find_children("*", "Label3D", true, false):
		(lbl as Label3D).visible = false
	# Warm lamps lit for dusk.
	for lamp in [[Vector3(-1.5, 2.4, 3.8), 2.4, 7.0], [Vector3(6, 2.2, -9.2), 2.2, 6.0],
			[Vector3(-10.5, 2.2, -2.2), 1.8, 5.0], [Vector3(10.5, 2.2, -2.2), 1.8, 5.0],
			[Vector3(-3.0, 1.6, 6.8), 1.6, 5.0], [Vector3(0, 1.6, -3.0), 1.4, 4.0]]:
		var l := OmniLight3D.new()
		l.position = lamp[0]
		l.light_color = Color(1.0, 0.66, 0.36)
		l.light_energy = lamp[1]
		l.omni_range = lamp[2]
		l.shadow_enabled = false
		view.add_child(l)
	cam = Camera3D.new()
	cam.fov = 42.0
	cam.far = 120.0
	view.add_child(cam)
	cam.position = Vector3(12.5, 5.2, 1.5)
	cam.look_at(Vector3(0, 1.6, 0), Vector3.UP)
	var screen := TextureRect.new()
	screen.texture = view.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)

func _process(delta: float) -> void:
	if cam == null:
		return
	t += delta
	var ang := t * 0.045 + 0.6
	var radius := 14.5
	cam.position = Vector3(cos(ang) * radius, 6.4 + sin(t * 0.13) * 0.5, sin(ang) * radius + 1.0)
	cam.look_at(Vector3(0, 1.4, 0), Vector3.UP)

func _text_button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(380, 52)
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", UiStyle.TEXT)
	b.add_theme_color_override("font_hover_color", UiStyle.AMBER)
	b.add_theme_color_override("font_pressed_color", UiStyle.AMBER)
	b.add_theme_color_override("font_focus_color", UiStyle.TEXT)
	b.pressed.connect(func(): Sound.play_sfx("button_click", -4.0))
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
	Sound.play_sfx("button_click", -4.0)
	Game.set_lang(code)
	_refresh_lang()
	lang_panel.visible = false

func _open_lang() -> void:
	Sound.play_sfx("button_click", -4.0)
	lang_panel.visible = true

func _open_settings() -> void:
	Sound.play_sfx("button_click", -4.0)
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
