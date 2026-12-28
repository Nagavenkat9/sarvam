extends Control
# VeerOS desktop: a daytime wide view of our own 3D village as wallpaper, desktop
# icons on the left, a taskbar with Start, open windows, server light, volume and
# a real clock, a two-column Start menu, and a first-run welcome window.

const Kit = preload("res://ui/xp_kit.gd")
const Settings = preload("res://scripts/settings.gd")

const LANG_NAMES := {"en": "English", "te": "తెలుగు", "hi": "हिन्दी"}
const ICON_DEFS := [
	{"id": "kingdom", "kind": "kingdom", "key": "my_kingdom"},
	{"id": "notes", "kind": "notes", "key": "clue_notes"},
	{"id": "voice", "kind": "voice", "key": "voice_settings"},
	{"id": "language", "kind": "language", "key": "language"},
	{"id": "recycle", "kind": "recycle", "key": "recycle_bin"},
]

var status_dot: Control
var status_label: Label
var lang_btn: Button
var lang_panel: Control
var lang_buttons := {}
var settings_panel: Control
var health_busy := false
var view: SubViewport
var cam: Camera3D
var t := 0.0

var wallpaper: TextureRect
var window_layer: Control
var taskbar: Control
var start_menu: Control
var start_catcher: Control
var desktop_icons := {}
var selected_icon := ""
var welcome_win: Control
var welcome_title: Label
var welcome_sub: Label
var welcome_hello: Label
var welcome_hint: Label
var play_btn: Button
var settings_btn: Button
var quit_btn: Button
var recycle_win: Control
var recycle_name: Label
var recycle_size: Label
var recycle_desc: Label
var recycle_empty_btn: Button
var notes_win: Control
var notes_text: Label
var recycle_balloon: Control
var status_balloon: Control
var lang_window: Control
var lang_desc: Label
var _status_color := Color("#E8C84A")
var _status_text := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = Kit.theme()
	_build()
	Sound.play_music("menu_theme")
	_wake_server()
	if not Game.welcome_seen:
		Game.welcome_seen = true
		Game.save()
		_show_welcome()

func _exit_tree() -> void:
	Sound.stop_music()

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_wallpaper()

	# Desktop icons on the left.
	for i in ICON_DEFS.size():
		var def: Dictionary = ICON_DEFS[i]
		var ic := Kit.desktop_icon(str(def.kind), Kit.T(str(def.key)), {"id": str(def.id)})
		ic.position = Vector2(14, 14 + i * 94)
		ic.size = Vector2(86, 88)
		var id := str(def.id)
		ic.chosen.connect(_on_icon_chosen)
		ic.activated.connect(_on_icon_activated)
		ic.focus_entered.connect(func(): _select_icon(id))
		add_child(ic)
		desktop_icons[id] = ic

	window_layer = Control.new()
	window_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(window_layer)

	_build_welcome()
	_build_recycle()
	_build_notes()

	start_catcher = Control.new()
	start_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	start_catcher.visible = false
	start_catcher.gui_input.connect(_on_catcher_input)
	add_child(start_catcher)

	start_menu = Kit.start_menu()
	start_menu.visible = false
	start_menu.item_selected.connect(_on_start_item)
	add_child(start_menu)

	taskbar = Kit.taskbar()
	add_child(taskbar)
	status_dot = taskbar.status_dot
	status_label = taskbar.status_label
	taskbar.start_pressed.connect(_toggle_start)
	taskbar.volume_pressed.connect(_on_volume_pressed)
	taskbar.status_pressed.connect(_on_status_pressed)
	taskbar.task_pressed.connect(_on_task_pressed)
	taskbar.set_status(Color("#E8C84A"), Kit.T("server_checking"))

	status_balloon = Kit.balloon()
	add_child(status_balloon)
	recycle_balloon = Kit.balloon()
	add_child(recycle_balloon)

	settings_panel = Settings.new()
	settings_panel.name = "Settings"
	add_child(settings_panel)
	settings_panel.closed.connect(_on_settings_closed)

	_build_lang_panel()
	_refresh_lang()
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if taskbar != null:
		taskbar.position = Vector2(0, size.y - 30)
		taskbar.size = Vector2(size.x, 30)
	if start_menu != null and start_menu.visible:
		start_menu.position = Vector2(0, size.y - 30 - start_menu.size.y)

# --- Wallpaper: daytime wide view of the village ---

func _build_wallpaper() -> void:
	view = SubViewport.new()
	view.name = "WallpaperView"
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
	env.background_color = Color(0.45, 0.6, 0.8)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.72, 0.95)
	env.ambient_light_energy = 0.26
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.7, 0.85)
	env.fog_density = 0.0012
	env.fog_sun_scatter = 0.1
	env.fog_sky_affect = 0.0
	we.environment = env
	view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -48, 0)
	sun.light_color = Color(1, 0.9, 0.76)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.shadow_blur = 2.5
	sun.light_angular_distance = 2.0
	sun.shadow_opacity = 0.75
	sun.directional_shadow_max_distance = 80.0
	view.add_child(sun)
	var village: Node3D = preload("res://scenes/places/village.tscn").instantiate()
	view.add_child(village)
	for lbl in village.find_children("*", "Label3D", true, false):
		(lbl as Label3D).visible = false
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 25.5
	cam.far = 120.0
	cam.rotation_degrees = Vector3(-35, 45, 0)
	view.add_child(cam)
	_update_cam(0.0)
	wallpaper = TextureRect.new()
	wallpaper.texture = view.get_texture()
	wallpaper.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wallpaper.stretch_mode = TextureRect.STRETCH_SCALE
	wallpaper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wallpaper)

func _update_cam(time: float) -> void:
	if cam == null:
		return
	var target := Vector3(0.4 + sin(time * 0.07) * 0.7, 0.0, 0.4 + cos(time * 0.05) * 0.5)
	cam.position = target + cam.transform.basis.z * 30.0

func _process(delta: float) -> void:
	t += delta
	_update_cam(t)

# --- Desktop icons ---

func _on_icon_chosen(id: String) -> void:
	_select_icon(id)

func _select_icon(id: String) -> void:
	selected_icon = id
	for k in desktop_icons:
		(desktop_icons[k] as Control).set_selected(k == id)

func _on_icon_activated(id: String) -> void:
	Sound.play_sfx("button_click", -6.0)
	_activate(id)

func _activate(id: String) -> void:
	match id:
		"kingdom":
			_on_play()
		"notes":
			_open_notes()
		"voice":
			_open_settings(2)
		"language":
			_open_lang()
		"recycle":
			_open_recycle()

# --- Welcome window ---

func _build_welcome() -> void:
	welcome_win = Kit.window(Kit.T("welcome_hello"), {"size": Vector2(600, 336), "icon": "pot"})
	welcome_win.visible = false
	welcome_win.closed.connect(_update_tasks)
	window_layer.add_child(welcome_win)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	welcome_win.content.add_child(top)
	var logo := Kit.pot_logo(84.0)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(logo)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	welcome_title = Kit.label("WHO BROKE YOU", 34, Color("#0A3D91"), true)
	welcome_title.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.85))
	welcome_title.add_theme_constant_override("shadow_offset_x", 1)
	welcome_title.add_theme_constant_override("shadow_offset_y", 1)
	tv.add_child(welcome_title)
	welcome_sub = Kit.label(Kit.T("welcome_sub"), 14, Color("#4A5A78"))
	tv.add_child(welcome_sub)
	welcome_win.content.add_child(Kit.hline())
	welcome_hello = Kit.label(Kit.T("welcome_hello"), 14, Color("#1A1A1A"), true)
	welcome_win.content.add_child(welcome_hello)
	welcome_hint = Kit.label(Kit.T("first_run_hint"), 13, Kit.C_DIM)
	welcome_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	welcome_win.content.add_child(welcome_hint)
	var fill := Kit.spacer(0, 0)
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	welcome_win.content.add_child(fill)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	welcome_win.content.add_child(row)
	play_btn = Kit.button(Kit.T("play"), {"default": true, "min_size": Vector2(112, 30), "font_size": 14})
	play_btn.pressed.connect(_on_play)
	row.add_child(play_btn)
	lang_btn = Kit.button(Kit.T("language") + " — English", {"min_size": Vector2(156, 30)})
	lang_btn.pressed.connect(_open_lang)
	row.add_child(lang_btn)
	settings_btn = Kit.button(Kit.T("settings"), {"min_size": Vector2(96, 30)})
	settings_btn.pressed.connect(_open_settings)
	row.add_child(settings_btn)
	quit_btn = Kit.button(Kit.T("quit"), {"min_size": Vector2(76, 30)})
	quit_btn.pressed.connect(func(): get_tree().quit())
	row.add_child(quit_btn)

func _show_welcome() -> void:
	welcome_win.open()
	_center_window(welcome_win)
	_update_tasks()
	play_btn.grab_focus.call_deferred()

func _center_window(win: Control) -> void:
	win.position = ((size - Vector2(0, 30) - win.size) * 0.5).round()

# --- Recycle Bin ---

func _build_recycle() -> void:
	recycle_win = Kit.window(Kit.T("recycle_title"), {"size": Vector2(480, 248), "icon": "recycle"})
	recycle_win.visible = false
	recycle_win.closed.connect(_update_tasks)
	window_layer.add_child(recycle_win)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	recycle_win.content.add_child(row)
	var ic := Kit.icon("recycle", 48.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	row.add_child(v)
	recycle_name = Kit.label(Kit.T("recycle_item"), 14, Kit.C_TEXT, true)
	v.add_child(recycle_name)
	recycle_size = Kit.label(Kit.T("recycle_size"), 13, Kit.C_DIM)
	v.add_child(recycle_size)
	recycle_desc = Kit.label(Kit.T("recycle_desc"), 13, Kit.C_TEXT)
	recycle_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(recycle_desc)
	recycle_win.content.add_child(Kit.hline())
	var fill := Kit.spacer(0, 0)
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	recycle_win.content.add_child(fill)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 8)
	recycle_win.content.add_child(btns)
	recycle_empty_btn = Kit.button(Kit.T("recycle_empty"), {"default": true, "min_size": Vector2(156, 26)})
	recycle_empty_btn.pressed.connect(_on_empty_recycle)
	btns.add_child(recycle_empty_btn)
	var close_b := Kit.button(Kit.T("close"), {"min_size": Vector2(80, 26)})
	close_b.pressed.connect(func(): recycle_win.close())
	btns.add_child(close_b)

func _open_recycle() -> void:
	recycle_win.open()
	_center_window(recycle_win)
	_update_tasks()

func _on_empty_recycle() -> void:
	var gr := recycle_empty_btn.get_global_rect()
	recycle_balloon.popup(Kit.T("recycle_joke"), Rect2(gr.position - global_position, gr.size), {"icon": "recycle", "dir": "down", "seconds": 2.6, "max_w": 260.0})
	Sound.play_sfx("balloon", -5.0)

# --- Clue Notes on the desktop ---

func _build_notes() -> void:
	notes_win = Kit.window(Kit.T("notes_title"), {"size": Vector2(560, 380), "icon": "notes"})
	notes_win.visible = false
	notes_win.closed.connect(_update_tasks)
	window_layer.add_child(notes_win)
	var mb := Kit.menu_bar([["file", Kit.T("file")], ["edit", Kit.T("edit")], ["format", Kit.T("view")], ["help", Kit.T("help")]])
	notes_win.content.add_child(mb)
	var page := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color.WHITE
	psb.border_color = Kit.C_INPUT_BORDER
	psb.set_border_width_all(1)
	psb.set_content_margin_all(10)
	page.add_theme_stylebox_override("panel", psb)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notes_win.content.add_child(page)
	notes_text = Kit.label(Kit.T("notes_desktop_text"), 14, Kit.C_TEXT)
	notes_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(notes_text)
	var status := HBoxContainer.new()
	notes_win.content.add_child(status)
	status.add_child(Kit.label("Ln 1, Col 1", 12, Kit.C_DIM))
	var sp := Kit.spacer(0, 0)
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(sp)
	status.add_child(Kit.label("100%", 12, Kit.C_DIM))

func _open_notes() -> void:
	notes_win.open()
	_center_window(notes_win)
	_update_tasks()

# --- Start menu ---

func _on_catcher_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_start()

func _toggle_start() -> void:
	if start_menu.visible:
		_close_start()
	else:
		_open_start()

func _open_start() -> void:
	start_catcher.visible = true
	start_menu.open_at(Vector2(0, size.y - 30 - start_menu.size.y), size)

func _close_start() -> void:
	start_menu.close()
	start_catcher.visible = false

func _on_start_item(id: String) -> void:
	_close_start()
	match id:
		"play", "play2", "search":
			_on_play()
		"notes", "documents":
			_open_notes()
		"voice":
			_open_settings(2)
		"language":
			_open_lang()
		"settings":
			_open_settings(0)
		"help":
			Kit.message_box(self, Kit.T("help_support"), Kit.T("help_text"), {"icon": "question", "buttons": [["ok", Kit.T("ok"), true]], "width": 440})
		"run":
			Kit.message_box(self, Kit.T("run"), Kit.T("run_joke"), {"icon": "info", "buttons": [["ok", Kit.T("ok"), true]], "width": 420})
		"turnoff":
			_open_turnoff()

func _open_turnoff() -> void:
	var mb = Kit.message_box(self, Kit.T("turnoff_title"), Kit.T("turnoff_text"), {
		"icon": "question",
		"grey": true,
		"width": 430,
		"buttons": [["off", Kit.T("turnoff_off"), true], ["restart", Kit.T("turnoff_restart"), false, true], ["cancel", Kit.T("cancel"), false]],
	})
	mb.answered.connect(func(id): if id == "off": get_tree().quit())

func _rebuild_start_menu() -> void:
	var idx := start_menu.get_index()
	remove_child(start_menu)
	start_menu.queue_free()
	start_menu = Kit.start_menu()
	start_menu.visible = false
	start_menu.item_selected.connect(_on_start_item)
	add_child(start_menu)
	move_child(start_menu, idx)

# --- Taskbar ---

func _update_tasks() -> void:
	if taskbar == null:
		return
	var defs := [
		["welcome", welcome_win, "welcome_hello", "pot"],
		["notes", notes_win, "clue_notes", "notes"],
		["recycle", recycle_win, "recycle_title", "recycle"],
	]
	for d in defs:
		var id: String = d[0]
		var w: Control = d[1]
		if w != null and w.visible:
			taskbar.add_task(id, Kit.T(str(d[2])), str(d[3]), false)
		else:
			taskbar.remove_task(id)

func _on_task_pressed(id: String) -> void:
	match id:
		"welcome":
			welcome_win.open()
		"notes":
			notes_win.open()
		"recycle":
			recycle_win.open()

func _on_volume_pressed() -> void:
	_open_settings(0)

func _on_status_pressed() -> void:
	var gr: Rect2 = taskbar.status_dot.get_global_rect()
	status_balloon.popup(_status_text, Rect2(gr.position - global_position, gr.size), {"icon": "server", "dir": "down", "seconds": 3.0, "max_w": 320.0})
	Sound.play_sfx("balloon", -6.0)

# --- Language dialog ---

func _build_lang_panel() -> void:
	lang_panel = Control.new()
	lang_panel.name = "Language"
	lang_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lang_panel.visible = false
	lang_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(lang_panel)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.14, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lang_panel.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lang_panel.add_child(center)
	lang_window = Kit.window(Kit.T("language"), {"size": Vector2(420, 236), "icon": "language"})
	lang_window.closed.connect(func(): lang_panel.visible = false)
	center.add_child(lang_window)
	lang_desc = Kit.label(Kit.T("choose_language"), 13, Kit.C_DIM)
	lang_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lang_window.content.add_child(lang_desc)
	for code in ["te", "hi", "en"]:
		var b := Kit.button(str(LANG_NAMES[code]), {"min_size": Vector2(0, 38), "font_size": 15})
		b.pressed.connect(_choose_lang.bind(code))
		lang_window.content.add_child(b)
		lang_buttons[code] = b
	_refresh_lang()

func _refresh_lang() -> void:
	if lang_btn != null:
		lang_btn.text = Kit.T("language") + " — " + str(LANG_NAMES.get(Game.lang, "English"))
	for code in lang_buttons:
		var b = lang_buttons[code]
		b.is_default = code == Game.lang
		b.add_theme_font_override("font", Kit.bold_font() if code == Game.lang else Kit.font())
		b._refresh()
	if lang_window != null:
		lang_window.set_title(Kit.T("language"))
	if lang_desc != null:
		lang_desc.text = Kit.T("choose_language")

func _choose_lang(code: String) -> void:
	Sound.play_sfx("button_click", -4.0)
	Game.set_lang(code)
	lang_panel.visible = false
	_apply_lang()
	_refresh_lang()

func _apply_lang() -> void:
	for def in ICON_DEFS:
		var ic = desktop_icons.get(str(def.id))
		if ic != null:
			ic.label.text = Kit.T(str(def.key))
	welcome_win.set_title(Kit.T("welcome_hello"))
	welcome_sub.text = Kit.T("welcome_sub")
	welcome_hello.text = Kit.T("welcome_hello")
	welcome_hint.text = Kit.T("first_run_hint")
	play_btn.text = Kit.T("play")
	settings_btn.text = Kit.T("settings")
	quit_btn.text = Kit.T("quit")
	taskbar.start_btn.text = Kit.T("start")
	recycle_win.set_title(Kit.T("recycle_title"))
	recycle_name.text = Kit.T("recycle_item")
	recycle_size.text = Kit.T("recycle_size")
	recycle_desc.text = Kit.T("recycle_desc")
	recycle_empty_btn.text = Kit.T("recycle_empty")
	notes_win.set_title(Kit.T("notes_title"))
	notes_text.text = Kit.T("notes_desktop_text")
	_rebuild_start_menu()
	_update_tasks()

func _open_lang() -> void:
	Sound.play_sfx("button_click", -6.0)
	_close_start()
	_refresh_lang()
	lang_panel.visible = true
	if lang_buttons.has(Game.lang):
		(lang_buttons[Game.lang] as Button).grab_focus.call_deferred()

func _open_settings(tab := 0) -> void:
	Sound.play_sfx("button_click", -6.0)
	_close_start()
	if settings_panel.has_method("open_tab"):
		settings_panel.open_tab(tab)
	else:
		settings_panel.open()

func _on_settings_closed() -> void:
	_refresh_lang()
	_update_tasks()

func _on_play() -> void:
	Sound.play_sfx("button_click", -6.0)
	get_tree().change_scene_to_file("res://scenes/map.tscn")

# --- Server wake-up (background, never blocks the desktop) ---

func _wake_server() -> void:
	if health_busy:
		return
	health_busy = true
	_set_status(Color("#E8C84A"), Kit.T("server_waking"))
	var res: Dictionary = await Api.health()
	health_busy = false
	if not is_inside_tree():
		return
	if res.ok:
		var fake := bool(res.data.get("fake", false))
		_set_status(Color("#3CD23C"), Kit.T("server_fake") if fake else Kit.T("server_ready"))
	else:
		_set_status(Color("#E53935"), Kit.T("server_offline"))

func _set_status(color: Color, text: String) -> void:
	_status_color = color
	_status_text = text
	if taskbar != null:
		taskbar.set_status(color, text)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if start_menu.visible:
			get_viewport().set_input_as_handled()
			_close_start()
		elif lang_panel.visible:
			get_viewport().set_input_as_handled()
			lang_panel.visible = false
		elif selected_icon != "":
			_select_icon("")
		return
	if event is InputEventKey and event.pressed and (event.keycode == KEY_DOWN or event.keycode == KEY_UP):
		if lang_panel.visible or settings_panel.visible or start_menu.visible:
			return
		var ids: Array = []
		for def in ICON_DEFS:
			ids.append(str(def.id))
		var idx := ids.find(selected_icon)
		if idx == -1:
			idx = 0 if event.keycode == KEY_DOWN else ids.size() - 1
		else:
			idx = (idx + (1 if event.keycode == KEY_DOWN else -1) + ids.size()) % ids.size()
		_select_icon(str(ids[idx]))
		(desktop_icons[str(ids[idx])] as Control).grab_focus()
		get_viewport().set_input_as_handled()
