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
	await get_tree().create_timer(0.9).timeout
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
	level.hero.global_position = level.npcs["dhanraj"].global_position + Vector3(0, 0.1, 0)
	await frames(10)
	await tap(KEY_E)
	await frames(15)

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
	Game.voice_ok = true
	await start_level()
	var talk: Control = level.talk
	await shot("talk_a")
	# Bad move: patience 4/5, error box + shake.
	talk.input.text = "please help me"
	talk._on_send()
	await wait_until(func(): return talk.reply_label.text == "Your hunger is not my business.")
	await frames(8)
	await shot("talk_b")
	if talk.err_box != null:
		talk.err_box._answer("ok")
	await frames(4)
	# More bad moves until patience is zero.
	for i in 3:
		talk.input.text = "please help me"
		talk._on_send()
		await wait_until(func(): return not talk.waiting and talk.reply_label.text == "Your hunger is not my business.")
		await frames(4)
		if talk.err_box != null:
			talk.err_box._answer("ok")
		await frames(4)
	talk.input.text = "please help me"
	talk._on_send()
	await wait_until(func(): return talk.state["dhanraj"].lost)
	await frames(8)
	await shot("talk_not_responding")
	# Try Again restarts the conversation with full patience.
	if talk.err_box != null:
		talk.err_box._answer("try")
	await wait_until(func(): return not talk.state["dhanraj"].lost and talk.state["dhanraj"].patience == 5)
	await frames(6)
	# Find the bridge clue on the server, then win.
	await Api.send_clue(level.run_id, "bridge")
	talk.input.text = "My men will mend your bridge."
	talk._on_send()
	await wait_until(func(): return talk.state["dhanraj"].won)
	await frames(12)
	await shot("talk_won")
	# Consent dialog.
	talk._show_consent()
	await frames(5)
	await shot("talk_consent")
	talk.consent.visible = false
	talk._on_continue()
	await frames(5)
	get_tree().paused = false
	level.queue_free()
	await frames(5)
	# Telugu chrome.
	Game.set_lang("te")
	await start_level()
	await shot("talk_te")
	level.talk._on_escape()
	await frames(4)
	get_tree().paused = false
	level.queue_free()
	await frames(3)
