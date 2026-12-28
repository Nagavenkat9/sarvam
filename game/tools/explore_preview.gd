extends Node
# Dev preview for the exploring taskbar, clue notepad popup and message box.
# Needs the mock server on 8081 (fake only).

var level: Node = null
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

func wait_until(cond: Callable, max_frames := 300) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await frames(1)
	return cond.call()

func start_level() -> void:
	level = preload("res://scenes/level.tscn").instantiate()
	add_child(level)
	await frames(30)
	await tap(KEY_ESCAPE)
	await wait_until(func(): return level.step == level.Step.EXPLORE and level.run_id != "", 300)
	await frames(10)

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
	Game.current_level = 2
	await start_level()
	# Near the bridge clue: prompt + hint balloon from the tray.
	var bm: Marker3D = level.world.get_node("clue_bridge")
	level.hero.global_position = bm.global_position + Vector3(0, 0.1, 0)
	await frames(12)
	level.show_toast("Find 3 clues, then talk to Seth Dhanraj.", 8.0)
	await frames(8)
	await shot("explore_a")
	# Find the clue: notepad popup + clue count.
	await tap(KEY_E)
	await wait_until(func(): return level.found.has("bridge"))
	await frames(10)
	await shot("explore_b")
	# Message box overlay.
	level._show_overlay("Can't reach the server. Is it running?", Callable(), true, true)
	await frames(6)
	await shot("explore_c")
	level._hide_overlay()
	await frames(4)
	get_tree().paused = false
	level.queue_free()
	await frames(4)
	# Telugu.
	Game.set_lang("te")
	await start_level()
	var bm2: Marker3D = level.world.get_node("clue_bridge")
	level.hero.global_position = bm2.global_position + Vector3(0, 0.1, 0)
	await frames(12)
	level.show_toast("3 సూచనలు కనుగొని, తర్వాత Seth Dhanraj తో మాట్లాడండి.", 8.0)
	await frames(8)
	await shot("explore_te")
	get_tree().paused = false
	level.queue_free()
	await frames(3)
