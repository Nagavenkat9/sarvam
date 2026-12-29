extends Control
# Pause menu shown on Esc while exploring.

signal resumed
signal restart
signal to_map

const Kit = preload("res://ui/xp_kit.gd")
var win: Kit.XpWindow
var resume_btn: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	win = Kit.dialog(self, "VeerOS", {"size": Vector2(390, 300), "icon": "pause", "pad": 0})
	win.closed.connect(_resume)
	win.content.add_theme_constant_override("separation", 0)
	var header := Kit.box({"top": Color("#397CE8"), "bottom": Color("#1E4FB8")})
	header.custom_minimum_size.y = 66
	win.content.add_child(header)
	var user := HBoxContainer.new()
	user.add_theme_constant_override("separation", 14)
	header.add_child(user)
	user.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	user.add_child(Kit.icon("user", 42))
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 0)
	user.add_child(text)
	text.add_child(Kit.label(Kit.T("user_name"), 16, Color.WHITE, true))
	text.add_child(Kit.label(Kit.Tf("continue_level", [Game.current_level]), 13, Color("#E4F1FF")))

	var body := Kit.box({"top": Color.WHITE, "bottom": Color("#E0EEFF")})
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.content.add_child(body)
	var menu := VBoxContainer.new()
	body.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	menu.add_theme_constant_override("separation", 8)
	resume_btn = _action(menu, "resume", "forward", _resume)
	_action(menu, "restart_level", "restart", _leave.bind(restart))
	_action(menu, "back_to_map", "kingdom", _leave.bind(to_map))

func _action(menu: VBoxContainer, key: String, icon: String, action: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu.add_child(row)
	row.add_child(Kit.icon(icon, 32, {"color": Kit.C_LINK}))
	var button := Kit.button(Kit.T(key), {"font_size": 16, "default": key == "resume"})
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	row.add_child(button)
	return button

func open() -> void:
	win.open()
	show()
	resume_btn.grab_focus()

func _resume() -> void:
	_leave(resumed)

func _leave(action: Signal) -> void:
	hide()
	action.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Sound.play_sfx("button_click", -4.0)
		_resume()
