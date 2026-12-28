extends Node
# Dev preview for the talk screen. Needs the mock server on 8081 (fake only).
# Run: TEST_SERVER=http://localhost:8081 godot --path game res://tools/talk_preview.tscn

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
	level = preload("res://scenes/level.tscn").instantiate()
	add_child(level)
	await frames(30)
	await tap(KEY_ESCAPE)
	for i in 120:
		if level.step == level.Step.EXPLORE and level.run_id != "":
			break
		await frames(1)
	level.hero.global_position = level.npcs["dhanraj"].global_position + Vector3(0, 0.1, 0)
	await frames(10)
	await tap(KEY_E)
	await frames(20)
	await shot("talk_a")
	# Bad move: error box + shake.
	level.talk.input.text = "please help me"
	level.talk._on_send()
	for i in 120:
		if level.talk.reply_label.text == "Your hunger is not my business.":
			break
		await frames(1)
	await frames(10)
	await shot("talk_b")
	# Close error box, then win.
	if level.talk.err_box != null:
		level.talk.err_box._answer("ok")
	await frames(5)
	level.talk.input.text = "My men will mend your bridge."
	level.talk._on_send()
	for i in 120:
		if level.talk.state["dhanraj"].won:
			break
		await frames(1)
	await frames(15)
	await shot("talk_c")
	# Consent dialog.
	level.talk._on_continue()
	await frames(5)
	get_tree().paused = false
	level.queue_free()
	await frames(3)
