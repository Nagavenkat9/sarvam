extends Control
# My Kingdom: the level screen as a VeerOS file explorer window over the desktop
# wallpaper. Address bar C:\Veerapuram, blue task panel with collapsible Level Tasks
# and Details boxes, big level icons grouped as Easy, Medium and Hard with close
# thumbnails, padlocks, grade badges and one folder named 42 locked files.
# Single click selects, double click or Enter opens.

const Kit = preload("res://ui/xp_kit.gd")
const Wallpaper = preload("res://ui/xp_wallpaper.gd")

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
	"Easy": Color("#4FA83E"),
	"Medium": Color("#E0A21E"),
	"Hard": Color("#8A5AD8"),
}
const THUMB_DIR := "res://ui/thumbs/"

class LevelIcon extends Control:
	signal clicked(id: String)
	signal opened(id: String)
	signal hovered(id: String)
	signal unhovered(id: String)
	var level_id := ""
	var title := ""
	var thumb: Texture2D = null
	var locked := false
	var coming := false
	var grade := ""
	var folder := false
	var selected := false
	var hovered_now := false
	var label: Label
	var _font: Font
	var _bold: Font

	func _init(p_id: String, p_title: String, p_opts := {}) -> void:
		level_id = p_id
		title = p_title
		thumb = p_opts.get("thumb", null)
		locked = bool(p_opts.get("locked", false))
		coming = bool(p_opts.get("coming", false))
		grade = str(p_opts.get("grade", ""))
		folder = bool(p_opts.get("folder", false))
		_font = Kit.font()
		_bold = Kit.bold_font()
		custom_minimum_size = Vector2(214, 172)
		size = Vector2(214, 172)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		label = Label.new()
		label.text = p_title
		label.add_theme_font_override("font", _font)
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Color("#1A1A1A"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.position = Vector2(2, 136)
		label.size = Vector2(210, 34)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		mouse_entered.connect(func(): hovered_now = true; hovered.emit(level_id); queue_redraw())
		mouse_exited.connect(func(): hovered_now = false; unhovered.emit(level_id); queue_redraw())
		focus_entered.connect(func(): queue_redraw())
		focus_exited.connect(func(): queue_redraw())

	func set_selected(on: bool) -> void:
		selected = on
		label.add_theme_color_override("font_color", Color.WHITE if on else Color("#1A1A1A"))
		queue_redraw()

	func _draw() -> void:
		if selected:
			draw_rect(Rect2(0, 0, size.x, size.y), Kit.C_SEL)
			draw_rect(Rect2(0.5, 0.5, size.x - 1, size.y - 1), Color("#9DBBF0"), false, 1.0)
		elif hovered_now:
			draw_rect(Rect2(0, 0, size.x, size.y), Color("#E8F1FB"))
			draw_rect(Rect2(0.5, 0.5, size.x - 1, size.y - 1), Color("#B8D0EE"), false, 1.0)
		if has_focus():
			draw_rect(Rect2(2.5, 2.5, size.x - 5, size.y - 5), Color("#1A1A1A") if not selected else Color.WHITE, false, 1.0)
		var tr := Rect2(2, 2, 210, 130)
		if folder:
			draw_rect(Rect2(tr.position + Vector2(1, 2), tr.size), Color(0, 0, 0, 0.12))
			draw_rect(tr, Color.WHITE)
			draw_rect(tr, Color("#7F9DB9"), false, 1.0)
			Kit.draw_icon(self, "folder_locked", Rect2(tr.position + Vector2(73, 29), Vector2(64, 64)))
			return
		draw_rect(Rect2(tr.position + Vector2(1, 2), tr.size), Color(0, 0, 0, 0.14))
		draw_rect(tr, Color.WHITE)
		if thumb != null:
			draw_texture_rect(thumb, Rect2(tr.position + Vector2(3, 3), Vector2(204, 124)), false)
		else:
			draw_rect(Rect2(tr.position + Vector2(3, 3), Vector2(204, 124)), Color("#C8D8F0"))
		draw_rect(tr, Color("#7F9DB9"), false, 1.0)
		if locked or coming:
			draw_rect(Rect2(tr.position + Vector2(3, 3), Vector2(204, 124)), Color(0.08, 0.1, 0.16, 0.42))
			Kit.draw_icon(self, "lock", Rect2(tr.position + Vector2(89, 46), Vector2(36, 36)))
			if coming:
				draw_rect(Rect2(tr.position + Vector2(3, 106), Vector2(204, 22)), Color(0.06, 0.1, 0.2, 0.82))
				var txt := Kit.T("coming_soon")
				var fs := 12
				var tw := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(_font, tr.position + Vector2((210 - tw) * 0.5, 122), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		if grade != "":
			var br := Rect2(tr.position + Vector2(210 - 30, 2), Vector2(30, 30))
			Kit.draw_icon(self, "grade", br)
			var gw := _bold.get_string_size(grade, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(_bold, br.position + Vector2((30 - gw) * 0.5, 21), grade, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#5A3A08"))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				grab_focus()
				clicked.emit(level_id)
				if mb.double_click:
					opened.emit(level_id)
				accept_event()
		elif event is InputEventKey and event.pressed:
			var k := event as InputEventKey
			if k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
				opened.emit(level_id)
				accept_event()

class ToolButton extends Button:
	var bg: Control
	var icon_node: Control
	var label: Label
	var hovered := false
	var _down := false
	var _focused := false

	func _init(p_text: String, p_icon: String, p_opts := {}) -> void:
		text = ""
		flat = true
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(float(p_opts.get("w", 76.0)), 32.0)
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		bg = Kit.box({})
		bg.show_behind_parent = true
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		icon_node = Kit.icon(p_icon, 24.0, p_opts.get("extra", {}))
		add_child(icon_node)
		label = Kit.label(p_text, 13, Kit.C_TEXT)
		add_child(label)
		resized.connect(_layout)
		mouse_entered.connect(func(): hovered = true; _refresh())
		mouse_exited.connect(func(): hovered = false; _down = false; _refresh())
		button_down.connect(func(): _down = true; _refresh())
		button_up.connect(func(): _down = false; _refresh())
		focus_entered.connect(func(): _focused = true; _refresh())
		focus_exited.connect(func(): _focused = false; _refresh())
		pressed.connect(func(): Kit.play_sfx("button_click", -8.0))
		_refresh()

	func _ready() -> void:
		_layout()

	func _layout() -> void:
		if label.text != "":
			var tw: float = label.get_minimum_size().x
			var total: float = 24.0 + 4.0 + tw
			var x0: float = roundf((size.x - total) * 0.5)
			icon_node.position = Vector2(x0, roundf((size.y - 24.0) * 0.5))
			icon_node.size = Vector2(24, 24)
			label.position = Vector2(x0 + 28.0, 0)
			label.size = Vector2(tw + 2.0, size.y)
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		else:
			icon_node.position = Vector2(roundf((size.x - 24.0) * 0.5), roundf((size.y - 24.0) * 0.5))
			icon_node.size = Vector2(24, 24)

	func _refresh() -> void:
		var p := {}
		if disabled:
			p = {"top": Color(0, 0, 0, 0), "bottom": Color(0, 0, 0, 0), "border_w": 0.0}
		elif _down:
			p = {"top": Color("#D6D2C2"), "bottom": Color("#E6E3D6"), "border": Kit.C_BTN_BORDER, "border_w": 1.0, "r": 3}
		elif hovered or _focused:
			p = {"top": Color("#FFFFFF"), "bottom": Color("#ECEBE6"), "border": Kit.C_BTN_BORDER, "border_w": 1.0, "r": 3, "glow": Color("#FF9A3C"), "glow_w": 3.5}
		else:
			p = {"top": Color(0, 0, 0, 0), "bottom": Color(0, 0, 0, 0), "border_w": 0.0}
		bg.set_props(Kit.box_props(p))
		label.add_theme_color_override("font_color", Color("#8A8A8A") if disabled else Kit.C_TEXT)

class TaskBox extends VBoxContainer:
	var header_btn: Button
	var body: PanelContainer
	var title_text := ""
	var collapsed := false

	func _init(p_title: String) -> void:
		title_text = p_title
		add_theme_constant_override("separation", 0)
		header_btn = Button.new()
		header_btn.text = "▾  " + p_title
		header_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		header_btn.focus_mode = Control.FOCUS_ALL
		header_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		header_btn.custom_minimum_size = Vector2(0, 26)
		header_btn.add_theme_font_override("font", Kit.bold_font())
		header_btn.add_theme_font_size_override("font_size", 13)
		for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			header_btn.add_theme_color_override(cn, Color("#0A246A"))
		var hsb := StyleBoxFlat.new()
		hsb.bg_color = Color.WHITE
		hsb.border_color = Color("#9DB4D4")
		hsb.set_border_width_all(1)
		hsb.corner_radius_top_left = 4
		hsb.corner_radius_top_right = 4
		hsb.content_margin_left = 8
		hsb.content_margin_right = 8
		header_btn.add_theme_stylebox_override("normal", hsb)
		var hsb_h: StyleBoxFlat = hsb.duplicate()
		hsb_h.bg_color = Color("#F2F7FF")
		header_btn.add_theme_stylebox_override("hover", hsb_h)
		header_btn.add_theme_stylebox_override("pressed", hsb)
		header_btn.add_theme_stylebox_override("focus", hsb)
		header_btn.add_theme_stylebox_override("disabled", hsb)
		add_child(header_btn)
		body = PanelContainer.new()
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color("#F4F8FF")
		bsb.border_color = Color("#9DB4D4")
		bsb.border_width_left = 1
		bsb.border_width_right = 1
		bsb.border_width_bottom = 1
		bsb.corner_radius_bottom_left = 4
		bsb.corner_radius_bottom_right = 4
		bsb.content_margin_left = 10
		bsb.content_margin_right = 10
		bsb.content_margin_top = 8
		bsb.content_margin_bottom = 8
		body.add_theme_stylebox_override("panel", bsb)
		add_child(body)
		header_btn.pressed.connect(_toggle)

	func _toggle() -> void:
		collapsed = not collapsed
		body.visible = not collapsed
		header_btn.text = ("▸  " if collapsed else "▾  ") + title_text

class VSep extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(9, 0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_line(Vector2(4.5, 4), Vector2(4.5, size.y - 4), Color("#A0A0A0"), 1.0)
		draw_line(Vector2(5.5, 4), Vector2(5.5, size.y - 4), Color("#FFFFFF"), 1.0)

var faint_spots: Array[Vector2] = []
var hovered := 0
var selected_id := ""
var toast_serial := 0
var thumbs := {}
var wall_cam: Camera3D
var t := 0.0

var explorer_win: Control
var file_view: Control
var icons := {}
var icon_order: Array = []
var info_title: Label
var info_place: Label
var info_best: Label
var info_status: Label
var info_hint: Label
var toast: Label
var toast_balloon: Control
var back_btn: Button
var taskbar: Control
var status_balloon: Control
var _status_text := ""
var _health_busy := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = Kit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_make_faint_spots()
	_build_ui()
	resized.connect(_layout)
	_layout()
	_show_info(0)
	Sound.play_music("menu_theme")
	_wake_server()

func _exit_tree() -> void:
	Sound.stop_music()

func _process(delta: float) -> void:
	t += delta
	Wallpaper.update_cam(wall_cam, t)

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

func _place(id: int) -> Dictionary:
	for p in PLACES:
		if int(p.id) == id:
			return p
	return {}

func _unlock_text(id: int) -> String:
	if id == 3 or id == 4:
		return Kit.T("unlock_3")
	if id == 5 or id == 6:
		return Kit.T("unlock_5")
	return ""

func _load_thumb(id: int) -> Texture2D:
	if thumbs.has(id):
		return thumbs[id]
	var path := THUMB_DIR + "level_%d.png" % id
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			tex = res
	thumbs[id] = tex
	return tex

func _build_ui() -> void:
	# Desktop wallpaper behind the explorer window.
	var w: Dictionary = Wallpaper.build(self)
	wall_cam = w.cam

	explorer_win = Kit.window(Kit.T("explorer_title"), {"size": Vector2(1248, 620), "icon": "folder", "pad": 0})
	explorer_win.closed.connect(_back)
	add_child(explorer_win)
	explorer_win.content.add_theme_constant_override("separation", 0)

	# Menu bar.
	var menubar_wrap := MarginContainer.new()
	menubar_wrap.add_theme_constant_override("margin_left", 4)
	menubar_wrap.add_theme_constant_override("margin_top", 2)
	menubar_wrap.add_theme_constant_override("margin_bottom", 2)
	explorer_win.content.add_child(menubar_wrap)
	var mb := Kit.menu_bar([["file", Kit.T("file")], ["edit", Kit.T("edit")], ["view", Kit.T("view")], ["favorites", Kit.T("favorites")], ["tools", Kit.T("tools")], ["help", Kit.T("help")]])
	mb.item_clicked.connect(_on_menu)
	menubar_wrap.add_child(mb)

	# Toolbar: flat buttons with a border only on hover, larger icons and labels.
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 2)
	var tb_margin := MarginContainer.new()
	tb_margin.add_theme_constant_override("margin_left", 6)
	tb_margin.add_theme_constant_override("margin_top", 2)
	tb_margin.add_theme_constant_override("margin_bottom", 2)
	tb_margin.add_child(toolbar)
	explorer_win.content.add_child(tb_margin)
	back_btn = ToolButton.new(Kit.T("back"), "back", {"w": 76.0})
	back_btn.pressed.connect(_back)
	toolbar.add_child(back_btn)
	var fwd := ToolButton.new("", "forward", {"w": 36.0, "extra": {"disabled": true}})
	fwd.disabled = true
	toolbar.add_child(fwd)
	var folders_btn := ToolButton.new(Kit.T("folders"), "folder", {"w": 94.0})
	folders_btn.pressed.connect(func(): _toast(Kit.T("folders_toast")))
	toolbar.add_child(folders_btn)
	var helpb := ToolButton.new(Kit.T("help"), "help", {"w": 74.0})
	helpb.pressed.connect(_show_about)
	toolbar.add_child(helpb)
	explorer_win.content.add_child(Kit.hline())

	# Address bar with a small blue-grey drop-down button.
	var addr_row := HBoxContainer.new()
	addr_row.add_theme_constant_override("separation", 6)
	var addr_margin := MarginContainer.new()
	addr_margin.add_theme_constant_override("margin_left", 8)
	addr_margin.add_theme_constant_override("margin_right", 8)
	addr_margin.add_theme_constant_override("margin_top", 4)
	addr_margin.add_theme_constant_override("margin_bottom", 4)
	addr_margin.add_child(addr_row)
	explorer_win.content.add_child(addr_margin)
	var addr_lbl := Kit.label(Kit.T("address"), 13, Kit.C_DIM)
	addr_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	addr_row.add_child(addr_lbl)
	var addr_box := Control.new()
	addr_box.custom_minimum_size = Vector2(0, 24)
	addr_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	addr_row.add_child(addr_box)
	var ab_bg := Kit.box({"top": Color.WHITE, "bottom": Color.WHITE, "border": Kit.C_INPUT_BORDER, "border_w": 1.0, "r": 0})
	ab_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	addr_box.add_child(ab_bg)
	var ab_icon := Kit.icon("folder", 16.0)
	ab_icon.position = Vector2(5, 4)
	ab_icon.size = Vector2(16, 16)
	addr_box.add_child(ab_icon)
	var ab_text := Kit.label("C:\\Veerapuram", 14, Kit.C_TEXT)
	ab_text.position = Vector2(26, 0)
	ab_text.size = Vector2(400, 24)
	ab_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	addr_box.add_child(ab_text)
	var dd_btn := Kit.icon_button("dropdown", {"kind": "dropdown", "btn": 22.0, "px": 12.0})
	dd_btn.pressed.connect(func(): _toast(Kit.T("not_now")))
	addr_box.add_child(dd_btn)
	dd_btn.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	dd_btn.offset_left = -24
	dd_btn.offset_right = -2
	dd_btn.offset_top = -11
	dd_btn.offset_bottom = 11
	var go_btn := Kit.button("Go", {"default": true, "min_size": Vector2(44, 24)})
	go_btn.pressed.connect(func(): _toast(Kit.T("not_now")))
	addr_row.add_child(go_btn)
	explorer_win.content.add_child(Kit.hline())

	# Main area: blue task panel + white file view.
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 0)
	explorer_win.content.add_child(main)

	# Blue task panel with two collapsible white-header boxes.
	var panel_wrap := MarginContainer.new()
	panel_wrap.add_theme_constant_override("margin_left", 8)
	panel_wrap.add_theme_constant_override("margin_top", 8)
	panel_wrap.add_theme_constant_override("margin_bottom", 8)
	panel_wrap.add_theme_constant_override("margin_right", 0)
	main.add_child(panel_wrap)
	var task_panel := PanelContainer.new()
	task_panel.custom_minimum_size = Vector2(224, 0)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Kit.C_PANEL_BOT
	tsb.border_color = Color("#4A6BC8")
	tsb.set_border_width_all(1)
	tsb.set_corner_radius_all(6)
	tsb.set_content_margin_all(10)
	task_panel.add_theme_stylebox_override("panel", tsb)
	panel_wrap.add_child(task_panel)
	var tp_bg := Kit.box({"top": Kit.C_PANEL_TOP, "bottom": Kit.C_PANEL_BOT, "r": 6, "border": Color("#4A6BC8"), "border_w": 1.0, "border2": Color(1, 1, 1, 0.35), "border2_w": 1.0})
	tp_bg.show_behind_parent = true
	tp_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	task_panel.add_child(tp_bg)
	var tp_scroll := ScrollContainer.new()
	tp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tp_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	task_panel.add_child(tp_scroll)
	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 8)
	tp_scroll.add_child(pv)

	# Box 1: Level Tasks.
	var tasks_box := TaskBox.new(Kit.T("level_tasks"))
	pv.add_child(tasks_box)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	tasks_box.body.add_child(tv)
	var play_link := Button.new()
	play_link.text = Kit.T("play_this_level")
	play_link.flat = true
	play_link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	play_link.focus_mode = Control.FOCUS_ALL
	play_link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	play_link.add_theme_font_override("font", Kit.bold_font())
	play_link.add_theme_font_size_override("font_size", 13)
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		play_link.add_theme_color_override(cn, Color("#0A3D91"))
	for st in ["normal", "hover", "pressed", "focus"]:
		play_link.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	play_link.pressed.connect(_on_task_play)
	tv.add_child(play_link)
	var lesson_link := Button.new()
	lesson_link.text = Kit.T("read_lesson")
	lesson_link.flat = true
	lesson_link.alignment = HORIZONTAL_ALIGNMENT_LEFT
	lesson_link.focus_mode = Control.FOCUS_ALL
	lesson_link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lesson_link.add_theme_font_override("font", Kit.font())
	lesson_link.add_theme_font_size_override("font_size", 13)
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		lesson_link.add_theme_color_override(cn, Color("#0A3D91"))
	for st in ["normal", "hover", "pressed", "focus"]:
		lesson_link.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	lesson_link.pressed.connect(_on_task_lesson)
	tv.add_child(lesson_link)

	# Box 2: Details.
	var details_box := TaskBox.new(Kit.T("details"))
	pv.add_child(details_box)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 4)
	details_box.body.add_child(dv)
	info_title = Kit.label("", 14, Color("#0A246A"), true)
	info_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(info_title)
	info_place = Kit.label("", 13, Kit.C_TEXT)
	info_place.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(info_place)
	info_best = Kit.label("", 13, Kit.C_TEXT)
	dv.add_child(info_best)
	info_status = Kit.label("", 13, Color("#1B6B2C"), true)
	info_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(info_status)
	info_hint = Kit.label("", 12, Kit.C_DIM)
	info_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(info_hint)

	var fill := Kit.spacer(0, 0)
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(fill)
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.35)
	sep.custom_minimum_size = Vector2(0, 1)
	pv.add_child(sep)
	pv.add_child(Kit.label(Kit.T("modes"), 12, Color.WHITE, true))
	for mode_name in ["Easy", "Medium", "Hard"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		pv.add_child(row)
		var sw := ColorRect.new()
		sw.color = MODE_COLORS[mode_name]
		sw.custom_minimum_size = Vector2(12, 12)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sw)
		row.add_child(Kit.label(Kit.T(mode_name.to_lower()), 12, Color.WHITE))
	var mist := Kit.label(Kit.T("mist_note"), 12, Color("#E4ECFF"))
	mist.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(mist)
	var logo := Kit.pot_logo(40.0)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pv.add_child(logo)

	# White file view.
	var view_wrap := MarginContainer.new()
	view_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_wrap.add_theme_constant_override("margin_left", 8)
	view_wrap.add_theme_constant_override("margin_right", 8)
	view_wrap.add_theme_constant_override("margin_top", 8)
	view_wrap.add_theme_constant_override("margin_bottom", 8)
	main.add_child(view_wrap)
	file_view = PanelContainer.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color.WHITE
	fsb.border_color = Kit.C_INPUT_BORDER
	fsb.set_border_width_all(1)
	fsb.set_content_margin_all(0)
	file_view.add_theme_stylebox_override("panel", fsb)
	view_wrap.add_child(file_view)
	var fv_margin := MarginContainer.new()
	fv_margin.add_theme_constant_override("margin_left", 14)
	fv_margin.add_theme_constant_override("margin_right", 14)
	fv_margin.add_theme_constant_override("margin_top", 8)
	fv_margin.add_theme_constant_override("margin_bottom", 8)
	file_view.add_child(fv_margin)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fv_margin.add_child(grid)

	var groups := [
		["Easy", [1, 2]],
		["Medium", [3, 4]],
		["Hard", [5, 6]],
	]
	for g in groups:
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 4)
		grid.add_child(cell)
		cell.add_child(_group_header(Kit.T(str(g[0]).to_lower())))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.add_theme_constant_override("separation", 8)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.add_child(row)
		for id in g[1]:
			var icon := _make_level_icon(int(id))
			row.add_child(icon)
	var fcell := VBoxContainer.new()
	fcell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fcell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fcell.add_theme_constant_override("separation", 4)
	grid.add_child(fcell)
	fcell.add_child(_group_header(Kit.T("under_mist")))
	var frow := HBoxContainer.new()
	frow.alignment = BoxContainer.ALIGNMENT_BEGIN
	frow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fcell.add_child(frow)
	var folder_icon := LevelIcon.new("folder", Kit.T("locked_files"), {"folder": true, "locked": true})
	folder_icon.clicked.connect(_on_icon_clicked)
	folder_icon.opened.connect(_on_icon_opened)
	folder_icon.hovered.connect(_on_icon_hovered)
	folder_icon.unhovered.connect(_on_icon_unhovered)
	frow.add_child(folder_icon)
	icons["folder"] = folder_icon
	icon_order.append("folder")

	# Status bar.
	explorer_win.content.add_child(Kit.hline())
	var status := HBoxContainer.new()
	status.add_theme_constant_override("separation", 0)
	var st_margin := MarginContainer.new()
	st_margin.add_theme_constant_override("margin_left", 8)
	st_margin.add_theme_constant_override("margin_right", 8)
	st_margin.add_theme_constant_override("margin_top", 2)
	st_margin.add_theme_constant_override("margin_bottom", 2)
	st_margin.add_child(status)
	explorer_win.content.add_child(st_margin)
	var s1 := Kit.label(Kit.T("status_objects"), 12, Kit.C_TEXT)
	s1.custom_minimum_size = Vector2(110, 0)
	status.add_child(s1)
	status.add_child(VSep.new())
	var s2 := Kit.label(Kit.T("locked_files"), 12, Kit.C_TEXT)
	s2.custom_minimum_size = Vector2(150, 0)
	status.add_child(s2)
	var sp := Kit.spacer(0, 0)
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(sp)
	status.add_child(VSep.new())
	var s3 := Kit.label(Kit.T("status_drive"), 12, Kit.C_TEXT)
	s3.custom_minimum_size = Vector2(150, 0)
	status.add_child(s3)
	var s_icon := Kit.icon("pot", 14.0)
	s_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.add_child(s_icon)

	# Taskbar.
	taskbar = Kit.taskbar()
	add_child(taskbar)
	taskbar.start_pressed.connect(_back)
	taskbar.add_task("kingdom", Kit.T("explorer_title"), "folder", true)
	taskbar.task_pressed.connect(func(_id): pass)
	taskbar.volume_pressed.connect(func(): _toast(Kit.T("not_now")))
	taskbar.status_pressed.connect(_on_status_pressed)
	taskbar.set_status(Color("#E8C84A"), Kit.T("server_checking"))

	toast_balloon = Kit.balloon()
	add_child(toast_balloon)
	toast = toast_balloon.label
	toast.visible = false
	status_balloon = Kit.balloon()
	add_child(status_balloon)

func _group_header(text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := Kit.label(text, 14, Color("#0A246A"), true)
	row.add_child(l)
	var line := ColorRect.new()
	line.color = Color("#B8C8E0")
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	return row

func _make_level_icon(id: int) -> Control:
	var exists := Game.level_exists(id)
	var unlocked := Game.is_unlocked(id)
	var g := str(Game.best.get(id, ""))
	var icon := LevelIcon.new(str(id), Kit.T("level_%d" % id), {
		"thumb": _load_thumb(id),
		"locked": (not exists) or (not unlocked),
		"coming": not exists,
		"grade": g,
	})
	icon.clicked.connect(_on_icon_clicked)
	icon.opened.connect(_on_icon_opened)
	icon.hovered.connect(_on_icon_hovered)
	icon.unhovered.connect(_on_icon_unhovered)
	icons[id] = icon
	icon_order.append(id)
	return icon

func _layout() -> void:
	if explorer_win != null:
		explorer_win.position = Vector2(16, 10)
		explorer_win.size = Vector2(maxf(900.0, size.x - 32.0), minf(620.0, size.y - 30.0 - 70.0))
	if taskbar != null:
		taskbar.position = Vector2(0, size.y - 30)
		taskbar.size = Vector2(size.x, 30)

# --- Hit testing and info panel ---

func marker_pos(id: int) -> Vector2:
	if icons.has(id):
		var ic: Control = icons[id]
		return ic.get_global_rect().get_center() - global_position
	return Vector2.ZERO

func _place_at(pos: Vector2) -> int:
	for key in icons:
		var ic: Control = icons[key]
		if ic.get_global_rect().has_point(global_position + pos):
			if key is int:
				return int(key)
			return 0
	return 0

func _show_info(id: int) -> void:
	if id == 0:
		info_title.text = Kit.T("kingdom_info")
		info_place.text = Kit.T("kingdom_places")
		info_best.text = ""
		info_status.text = Kit.T("level_ready")
		info_status.add_theme_color_override("font_color", Color("#1B6B2C"))
		info_hint.text = Kit.T("hover_hint")
		return
	var p := _place(id)
	if p.is_empty():
		return
	info_title.text = Kit.T("level_%d" % id)
	info_place.text = Kit.T("place_%d" % id) + " — " + Kit.T(str(p.mode).to_lower())
	info_place.add_theme_color_override("font_color", Kit.C_TEXT)
	var g := str(Game.best.get(id, ""))
	info_best.text = Kit.T("best_grade") + (g if g != "" else "—")
	var exists := Game.level_exists(id)
	var unlocked := Game.is_unlocked(id)
	if not exists:
		info_status.text = Kit.T("coming_soon")
		if not unlocked:
			info_status.text += " — " + _unlock_text(id)
		info_status.add_theme_color_override("font_color", Color("#4A5A78"))
	elif not unlocked:
		info_status.text = Kit.T("locked") + " — " + _unlock_text(id)
		info_status.add_theme_color_override("font_color", Color("#B03030"))
	else:
		info_status.text = Kit.T("play_status")
		info_status.add_theme_color_override("font_color", Color("#1B6B2C"))
	info_hint.text = Kit.T("click_play") if (exists and unlocked) else Kit.T("click_more")

func _show_folder_info() -> void:
	info_title.text = Kit.T("locked_files")
	info_place.text = "C:\\Veerapuram\\Mist"
	info_best.text = ""
	info_status.text = Kit.T("coming_soon")
	info_status.add_theme_color_override("font_color", Color("#4A5A78"))
	info_hint.text = Kit.T("mist_note")

# --- Selection, hover, open ---

func _select_icon(key: String) -> void:
	selected_id = key
	for k in icons:
		(icons[k] as Control).set_selected(str(k) == key)

func _on_icon_hovered(key: String) -> void:
	if key == "folder":
		hovered = 0
		_show_folder_info()
		return
	var id := int(key)
	if hovered != id:
		hovered = id
		_show_info(id)

func _on_icon_unhovered(key: String) -> void:
	if key == "folder":
		if selected_id == "folder":
			_show_folder_info()
		else:
			_show_info(hovered)
		return
	var id := int(key)
	if hovered == id:
		hovered = 0
		if selected_id == "folder":
			_show_folder_info()
		else:
			_show_info(0)

func _on_icon_clicked(key: String) -> void:
	Sound.play_sfx("button_click", -8.0)
	_select_icon(key)
	if key == "folder":
		hovered = 0
		_show_folder_info()
		return
	var id := int(key)
	hovered = id
	_show_info(id)
	if not Game.level_exists(id):
		_toast(Kit.Tf("toast_soon", [id]))
	elif not Game.is_unlocked(id):
		_toast(Kit.Tf("toast_locked", [_unlock_text(id)]))

func _on_icon_opened(key: String) -> void:
	if key == "folder":
		_toast(Kit.T("toast_mist"))
		return
	choose_place(int(key))

func choose_place(id: int) -> void:
	Sound.play_sfx("button_click", -4.0)
	hovered = id
	_select_icon(str(id))
	_show_info(id)
	if not Game.level_exists(id):
		_toast(Kit.Tf("toast_soon", [id]))
		return
	if not Game.is_unlocked(id):
		_toast(Kit.Tf("toast_locked", [_unlock_text(id)]))
		return
	Game.current_level = id
	get_tree().change_scene_to_file("res://scenes/level.tscn")

func _toast(text: String) -> void:
	toast_serial += 1
	var my := toast_serial
	toast.text = text
	toast.visible = true
	var anchor := Rect2(size.x - 70, size.y - 34, 20, 20)
	toast_balloon.popup(text, anchor, {"dir": "down", "seconds": 0.0, "max_w": 330.0})
	Sound.play_sfx("balloon", -6.0)
	await get_tree().create_timer(2.6).timeout
	if my == toast_serial and toast != null:
		toast.visible = false
		toast_balloon.hide_balloon()

# --- Task panel links ---

func _current_level_id() -> int:
	if selected_id != "" and selected_id != "folder":
		return int(selected_id)
	if hovered != 0:
		return hovered
	return 1

func _on_task_play() -> void:
	if selected_id == "folder":
		_toast(Kit.T("toast_mist"))
		return
	choose_place(_current_level_id())

func _on_task_lesson() -> void:
	var id := _current_level_id()
	var txt := Kit.Tf("rule_label", [Kit.T("level_%d" % id)]) + "\n" + Kit.T("place_%d" % id)
	Kit.message_box(self, Kit.T("read_lesson"), txt, {"icon": "info", "buttons": [["ok", Kit.T("ok"), true]], "width": 420})

# --- Menu, toolbar, taskbar ---

func _on_menu(id: String) -> void:
	match id:
		"file":
			_back()
		"help":
			_show_about()
		_:
			_toast(Kit.T("not_now"))

func _show_about() -> void:
	Kit.message_box(self, Kit.T("file_menu_about"), Kit.T("about_text"), {"icon": "info", "buttons": [["ok", Kit.T("ok"), true]], "width": 540})

func _back() -> void:
	Sound.play_sfx("button_click", -4.0)
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _wake_server() -> void:
	if _health_busy:
		return
	_health_busy = true
	_status_text = Kit.T("server_waking")
	if taskbar != null:
		taskbar.set_status(Color("#E8C84A"), Kit.T("server_waking"))
	var res: Dictionary = await Api.health()
	_health_busy = false
	if not is_inside_tree() or taskbar == null:
		return
	if res.ok:
		var fake := bool(res.data.get("fake", false))
		_status_text = Kit.T("server_fake") if fake else Kit.T("server_ready")
		taskbar.set_status(Color("#3CD23C"), Kit.T("server_ready"))
		taskbar.status_label.tooltip_text = _status_text
	else:
		_status_text = Kit.T("server_offline")
		taskbar.set_status(Color("#E53935"), Kit.T("server_offline"))

func _on_status_pressed() -> void:
	if _status_text == "":
		return
	if _status_text == Kit.T("server_offline"):
		_wake_server()
	var gr: Rect2 = taskbar.status_dot.get_global_rect()
	status_balloon.popup(_status_text, Rect2(gr.position - global_position, gr.size), {"icon": "server", "dir": "down", "seconds": 3.0, "max_w": 320.0})
	Sound.play_sfx("balloon", -6.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_LEFT or k.keycode == KEY_RIGHT or k.keycode == KEY_UP or k.keycode == KEY_DOWN:
			if icon_order.is_empty():
				return
			var idx := icon_order.find(selected_id)
			if idx == -1:
				idx = 0
			else:
				var step := 0
				if k.keycode == KEY_RIGHT:
					step = 1
				elif k.keycode == KEY_LEFT:
					step = -1
				elif k.keycode == KEY_DOWN:
					step = 2
				else:
					step = -2
				idx = (idx + step + icon_order.size()) % icon_order.size()
			var key = icon_order[idx]
			_select_icon(str(key))
			if key == "folder":
				hovered = 0
				_show_folder_info()
			else:
				hovered = int(key)
				_show_info(int(key))
			(icons[key] as Control).grab_focus()
			get_viewport().set_input_as_handled()
