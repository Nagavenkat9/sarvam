extends Node
# Dev preview for boot + desktop. Needs the mock server on 8081 (fake only).

var out_dir := "C:/Users/nagav/AppData/Local/Temp/opencode/"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _run()
	get_tree().quit()

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func shot(name: String) -> void:
	await frames(3)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir + name + ".png")
	print("shot: " + name)

func _run() -> void:
	get_window().size = Vector2i(1280, 720)
	await frames(5)
	var server := OS.get_environment("TEST_SERVER")
	if server == "":
		server = "http://localhost:8081"
	Game.set_server_url(server)
	var h: Dictionary = await Api.health()
	if not h.ok or not bool(h.data.get("fake", false)):
		print("REFUSING: not a fake server")
		return
	Game.set_pixel_mode("light")
	Game.set_lang("en")
	Game.best = {2: "A"}
	Game.welcome_seen = false

	var boot: Control = preload("res://scenes/boot.tscn").instantiate()
	add_child(boot)
	await frames(24)
	await shot("boot_a")
	boot.queue_free()
	await frames(3)

	var menu: Control = preload("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await frames(45)
	await shot("desk_a")
	menu.welcome_win.close()
	await frames(3)
	await shot("desk_clean")
	menu._open_start()
	await frames(4)
	await shot("desk_b")
	menu._close_start()
	menu._open_turnoff()
	await frames(4)
	await shot("desk_c")
	for c in menu.get_children():
		if c.has_method("_answer"):
			c._answer("cancel")
	await frames(3)
	menu._open_lang()
	await frames(4)
	await shot("desk_d")
	menu.lang_panel.visible = false
	menu._open_recycle()
	await frames(4)
	await shot("desk_e")
	menu.recycle_win.close()
	menu._open_notes()
	await frames(4)
	await shot("desk_f")
	menu.queue_free()
	await frames(3)
