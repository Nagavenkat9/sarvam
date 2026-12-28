extends Node
# Takes the 1280x720 screenshots in tools/shots/ from a real window.
# Run with the Go server in fake mode on port 8095 (or set TEST_SERVER):
#   godot --path game res://tools/shots.tscn

const SHOTS_DIR := "res://tools/shots/"

var level: Node = null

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
	img.save_png(ProjectSettings.globalize_path(SHOTS_DIR + name + ".png"))
	print("shot: " + name)

func key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func tap(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(2)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOTS_DIR))
	get_window().size = Vector2i(1280, 720)
	await frames(5)
	var server := OS.get_environment("TEST_SERVER")
	if server == "":
		server = "http://localhost:8095"
	Game.set_server_url(server)
	Game.set_pixel_mode("light")
	Game.set_lang("en")
	Game.best = {2: "A"}
	Game.current_level = 2

	# Menu.
	var menu: Control = preload("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await frames(40)
	await shot("menu")
	menu.queue_free()
	await frames(3)

	# Map.
	var map: Control = preload("res://scenes/map.tscn").instantiate()
	add_child(map)
	await frames(5)
	map.hovered = 2
	map._show_info(2)
	map.queue_redraw()
	await shot("map")
	map.queue_free()
	await frames(3)

	# Level 2: cutscene, wide village, near the grain store, talk screen, grade.
	Game.current_level = 2
	level = preload("res://scenes/level.tscn").instantiate()
	add_child(level)
	await frames(35)
	await shot("cutscene")
	await tap(KEY_ESCAPE)
	await frames(80)
	# Wide view: stop the camera follow and zoom out over the village centre.
	level.set_process(false)
	level.cam.size = 25.0
	level.cam.global_position = level._snap_cam(Vector3(0, 0, 0) + level.cam_offset)
	await shot("level2_village")
	level.set_process(true)
	level.cam.size = level.CAM_SIZE
	level.hero.global_position = Vector3(-2.5, 0.1, 6.8)
	await frames(50)
	await shot("level2_store")
	# Talk screen with Dhanraj.
	level.hero.global_position = level.npcs["dhanraj"].global_position + Vector3(0, 0.1, 0)
	await frames(10)
	await tap(KEY_E)
	await frames(25)
	await shot("talk")
	await tap(KEY_ESCAPE)
	await frames(5)
	# Grade screen with sample data.
	level.grade.show_grade({
		"score": 88, "grade": "A",
		"parts": {"clues": 30, "tries": 18, "clever": 20, "flip": 20, "retry": 0},
		"best_line": "My men will mend your bridge",
		"lesson": "He never cared about your hunger. He cared about his carts.",
	}, 2)
	await frames(190)
	await shot("grade")
	get_tree().paused = false
	level.queue_free()
	await frames(5)

	# Level 1.
	Game.current_level = 1
	level = preload("res://scenes/level.tscn").instantiate()
	add_child(level)
	await frames(25)
	await tap(KEY_ESCAPE)
	await frames(80)
	await shot("level1")
	get_tree().paused = false
	level.queue_free()
	await frames(5)

	# Level 3.
	Game.current_level = 3
	level = preload("res://scenes/level.tscn").instantiate()
	add_child(level)
	await frames(25)
	await tap(KEY_ESCAPE)
	await frames(80)
	await shot("level3")
	get_tree().paused = false
	level.queue_free()
	await frames(3)
