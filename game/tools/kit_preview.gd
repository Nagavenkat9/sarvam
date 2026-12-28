extends Control
# Dev preview of the VeerOS kit. Run: godot --path game res://tools/kit_preview.tscn

const Kit = preload("res://ui/xp_kit.gd")

func _ready() -> void:
	theme = Kit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#3A6EA5")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Icons row
	var row := HBoxContainer.new()
	row.position = Vector2(20, 16)
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for k in ["pot", "kingdom", "notes", "voice", "language", "recycle", "folder", "folder_locked", "lock", "grade", "user", "computer", "settings", "media", "messenger", "result", "error", "warn", "info", "question", "tick", "bulb", "search", "server", "trash", "star", "clock"]:
		row.add_child(Kit.icon(k, 48.0))
	var row2 := HBoxContainer.new()
	row2.position = Vector2(20, 74)
	row2.add_theme_constant_override("separation", 8)
	add_child(row2)
	for k in ["pot", "lock", "folder", "folder_locked", "error", "warn", "info", "question", "tick", "back", "forward", "up", "volume", "mute", "power", "restart", "bulb", "note", "search", "views", "server", "trash", "star", "clock", "play", "pause", "skip", "mic", "send", "close", "dropdown", "arrow_left", "arrow_right", "arrow_up"]:
		row2.add_child(Kit.icon(k, 16.0))

	# Window
	var win := Kit.window("My Kingdom", {"size": Vector2(560, 420), "icon": "folder"})
	win.position = Vector2(40, 110)
	add_child(win)
	var t := Kit.label("VeerOS kit preview", 16, Kit.C_TEXT, true)
	win.content.add_child(t)
	var tabs := Kit.tabs(["Score", "Lesson", "Sound"])
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.content.add_child(tabs)
	var p1 := VBoxContainer.new()
	p1.add_theme_constant_override("separation", 8)
	tabs.add_page(p1)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	p1.add_child(r1)
	r1.add_child(Kit.button("Normal"))
	r1.add_child(Kit.button("Default", {"default": true}))
	var dis := Kit.button("Disabled")
	dis.disabled = true
	r1.add_child(dis)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	p1.add_child(r2)
	r2.add_child(Kit.button("With focus"))
	r2.get_child(0).grab_focus.call_deferred()
	r2.add_child(Kit.icon_button("back", {"btn": 26.0}))
	r2.add_child(Kit.icon_button("forward", {"btn": 26.0}))
	r2.add_child(Kit.icon_button("up", {"btn": 26.0}))
	var s := Kit.slider({"w": 220.0})
	s.value = 60
	p1.add_child(s)
	var cb := Kit.check_box("Fullscreen")
	cb.button_pressed = true
	p1.add_child(cb)
	var g := ButtonGroup.new()
	p1.add_child(Kit.radio_button("Strong (480×270)", g))
	var rb := Kit.radio_button("Light (960×540)", g)
	rb.button_pressed = true
	p1.add_child(rb)
	var pr := Kit.progress_blocks({"blocks": 10, "block_w": 22.0, "block_h": 18.0})
	pr.set_filled(6.5)
	p1.add_child(pr)
	var e := Kit.text_box({"placeholder": "Type your reply..."})
	p1.add_child(e)
	var p2 := VBoxContainer.new()
	tabs.add_page(p2)
	p2.add_child(Kit.label("Lesson tab content.", 14))
	var p3 := VBoxContainer.new()
	tabs.add_page(p3)
	p3.add_child(Kit.label("Sound tab content.", 14))

	# Balloon
	var bal := Kit.balloon()
	add_child(bal)
	bal.popup("Find 3 clues, then talk to Seth Dhanraj.", Rect2(700, 300, 40, 30), {"icon": "bulb", "seconds": 0.0})

	# Start menu
	var sm := Kit.start_menu()
	add_child(sm)
	sm.open_at(Vector2(640, 240), Vector2(1280, 720))

	# Taskbar
	var tb := Kit.taskbar()
	tb.position = Vector2(0, 690)
	tb.size = Vector2(1280, 30)
	add_child(tb)
	tb.add_task("kingdom", "My Kingdom", "folder", true)
	tb.set_status(Color("#3CD23C"), "Server ready")

	# Seal + progress
	var seal := Kit.seal("A", 150.0)
	seal.position = Vector2(1090, 60)
	add_child(seal)

	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var out := OS.get_environment("PREVIEW_OUT")
	if out == "":
		out = "user://kit_preview.png"
	img.save_png(out)
	print("saved " + out)
	get_tree().quit()
