extends Node
# Dev preview for the My Kingdom explorer. Needs the mock server on 8081 (fake only).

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
	Game.best = {1: "S", 2: "A"}
	var map: Control = preload("res://scenes/map.tscn").instantiate()
	add_child(map)
	await frames(20)
	map._on_icon_hovered("2")
	map._show_info(2)
	await shot("map_a")
	map._on_icon_clicked("3")
	await frames(4)
	await shot("map_b")
	map._on_icon_clicked("folder")
	await frames(4)
	await shot("map_c")
	map.queue_free()
	await frames(3)
	Game.set_lang("te")
	var map2: Control = preload("res://scenes/map.tscn").instantiate()
	add_child(map2)
	await frames(20)
	map2._on_icon_clicked("2")
	await frames(4)
	await shot("map_te")
	map2.queue_free()
	await frames(3)
