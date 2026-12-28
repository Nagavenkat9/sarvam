extends Node
# Headless test for steps 4, 5 and 7. Needs game/tools/mock_server.py on port 8080.
# Run: godot --headless --path game res://tools/test_flow.tscn

var fails := 0
var level: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _run()
	print("TEST DONE fails=" + str(fails))
	get_tree().quit(1 if fails > 0 else 0)

func check(ok: bool, msg: String) -> void:
	if ok:
		print("PASS: " + msg)
	else:
		fails += 1
		print("FAIL: " + msg)

func wait_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func wait_until(cond: Callable, max_frames := 600) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()

func key(code: Key, pressed: bool, unicode := 0) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.unicode = unicode
	Input.parse_input_event(ev)

func click(view_pos: Vector2) -> void:
	# Mouse events arrive in window pixels; convert from UI (viewport) pixels.
	var pos: Vector2 = get_viewport().get_final_transform() * view_pos
	var move := InputEventMouseMotion.new()
	move.position = pos
	move.global_position = pos
	Input.parse_input_event(move)
	await get_tree().process_frame
	var down := InputEventMouseButton.new()
	down.position = pos
	down.global_position = pos
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	var up := InputEventMouseButton.new()
	up.position = pos
	up.global_position = pos
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame

func make_wav_b64() -> String:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 16000
	wav.stereo = false
	var pcm := PackedByteArray()
	pcm.resize(16000)
	wav.data = pcm
	wav.save_to_wav("user://test_tone.wav")
	var bytes := FileAccess.get_file_as_bytes("user://test_tone.wav")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_tone.wav"))
	return Marshalls.raw_to_base64(bytes)

func _run() -> void:
	level = preload("res://scenes/level.tscn").instantiate()
	add_child(level)
	await wait_frames(3)

	# --- Pixel filter ---
	var vp: SubViewport = level.viewport
	var scr: TextureRect = level.screen
	check(vp.size == Vector2i(480, 270), "SubViewport is 480x270")
	check(level.PIXEL_SIZE == Vector2i(480, 270), "PIXEL_SIZE constant is 480x270")
	check(scr.texture != null and scr.texture.get_size() == Vector2(480, 270), "Screen shows the SubViewport texture")
	check(scr.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Screen uses Nearest filtering")
	check(vp.msaa_3d == Viewport.MSAA_DISABLED and vp.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "Anti-aliasing is off")
	check(level.talk.get_viewport() != vp and level.grade.get_viewport() != vp, "Talk and grade UI are outside the SubViewport")
	check(level.cam.get_viewport() == vp, "Camera is inside the SubViewport")

	# --- Level file ---
	check(level.level_data.clues.size() == 3, "Level file gives 3 clues")
	check(level.level_data.npcs.size() == 2, "Level file gives 2 NPCs")
	check(level.level_data.cutscene.size() == 4, "Level file gives 4 cutscene steps")
	check(level.clues.has("bridge") and level.clues["bridge"].title == "Bridge", "Clue title comes from the level file")
	check(level.npcs["dhanraj"].display_name == "Seth Dhanraj", "NPC name comes from the level file")
	Game.lang = "te"
	check(level._pick({"en": "Hello", "te": ""}) == "Hello", "Empty language falls back to English")
	check(level._pick({"en": "Hello", "te": "నమస్తే"}) == "నమస్తే", "Filled language is used")
	check(level.cutscene._pick({"en": "Hello", "te": ""}) == "Hello", "Cutscene text falls back to English too")
	Game.lang = "en"

	# --- Cutscene ---
	check(level.step == level.Step.CUTSCENE, "Level starts with the cutscene")
	check(level.cutscene.visible and level.cutscene.playing, "Cutscene player is visible and playing")
	check(level.cutscene.sub_label.text == "Seth, remember who carried your father's bier!", "First subtitle comes from the JSON file")
	check(level.cutscene.figures.has("farmer"), "Missing figure becomes a grey capsule")
	check(level.hero.frozen, "Hero is frozen during the cutscene")
	var size0: float = level.cam.size
	await wait_frames(30)
	check(level.cam.size < size0, "Cutscene camera slowly pushes in")
	check(level.cutscene.top_bar.visible and level.cutscene.bottom_bar.visible, "Black bars are shown")

	# Esc skips the cutscene.
	key(KEY_ESCAPE, true)
	await wait_frames(2)
	key(KEY_ESCAPE, false)
	var started := await wait_until(func(): return level.step == level.Step.EXPLORE and level.run_id != "")
	check(started, "Esc skips the cutscene and the level connects to the server")
	check(not level.cutscene.visible, "Cutscene hides after skipping")
	check(not level.hero.frozen and level.hero.visible, "Hero is free after the cutscene")
	check(level.cam.size == level.CAM_SIZE, "Camera size is restored after the cutscene")

	# --- Camera snapping ---
	check(_cam_snapped(), "Camera is snapped to whole pixels")

	# --- Walking ---
	var p0: Vector3 = level.hero.global_position
	Input.action_press("move_right")
	await wait_frames(40)
	Input.action_release("move_right")
	await wait_frames(5)
	var p1: Vector3 = level.hero.global_position
	check(p0.distance_to(p1) > 0.3, "Hero walks with WASD")
	check(_cam_snapped(), "Camera stays snapped while walking")

	# --- Clue with E ---
	var bridge_marker: Marker3D = level.world.get_node("clue_bridge")
	level.hero.global_position = bridge_marker.global_position + Vector3(0, 0.1, 0)
	await wait_frames(10)
	check(level.hero.near == level.clues["bridge"], "Hero finds the bridge clue")
	check(level.prompt.visible and level.prompt.text.begins_with("E — "), "E prompt is shown")
	key(KEY_E, true)
	await wait_frames(2)
	key(KEY_E, false)
	var got_clue := await wait_until(func(): return level.found.has("bridge"))
	check(got_clue, "Pressing E reads the clue and sends it to the server")
	for cid in ["carts", "ledger"]:
		var cm: Marker3D = level.world.get_node("clue_" + cid)
		level.hero.global_position = cm.global_position + Vector3(0, 0.1, 0)
		await wait_frames(10)
		key(KEY_E, true)
		await wait_frames(2)
		key(KEY_E, false)
		var got := await wait_until(func(): return level.found.has(cid))
		check(got, "Pressing E reads the " + cid + " clue")
	check(level.found.size() == 3, "All 3 clues are found")

	# --- Talk screen with Dhanraj ---
	var npc_marker: Marker3D = level.world.get_node("npc_dhanraj")
	level.hero.global_position = npc_marker.global_position + Vector3(0, 0.1, 0)
	await wait_frames(10)
	check(level.hero.near == level.npcs["dhanraj"], "Hero finds Dhanraj")
	key(KEY_E, true)
	await wait_frames(2)
	key(KEY_E, false)
	await wait_frames(3)
	var talk: Control = level.talk
	check(talk.visible and get_tree().paused, "E opens the talk screen")
	check(talk.input.has_focus() and talk.input.text == "", "Text box starts focused and empty")
	check(talk.note_label.visible and talk.note_label.text.contains("No microphone"), "No microphone is reported, typing stays open")
	check(talk.input.editable and not talk.send_btn.disabled, "Typing still works without a microphone")

	# V with an empty focused box must not type a letter; first time shows consent.
	key(KEY_V, true, 118)
	await wait_frames(2)
	key(KEY_V, false)
	check(talk.input.text == "", "V does not type into an empty text box")
	check(talk.consent.visible, "First V shows the voice consent once")
	check(talk.consent.get_child(1).get_child(0).get_child(0).get_child(1).text == talk.CONSENT_TEXT, "Consent text is exact")

	# Click "Allow voice" with the mouse (clicks work outside the SubViewport).
	var ok_btn: Button = talk.consent.get_child(1).get_child(0).get_child(0).get_child(2).get_child(1)
	await click(ok_btn.get_global_rect().get_center())
	check(Game.voice_ok and not talk.consent.visible, "Mouse click allows voice")
	await wait_frames(2)

	# V again: allowed, but headless has no mic -> message, no letter typed.
	key(KEY_V, true, 118)
	await wait_frames(2)
	key(KEY_V, false)
	check(talk.input.text == "", "V still does not type when the box is empty")
	check(talk.note_label.text == "No microphone found. You can still type.", "No-mic message is shown on V")
	check(not talk.consent.visible, "Consent is not shown a second time")

	# Hold-to-speak button with the mouse.
	var speak_center: Vector2 = get_viewport().get_final_transform() * talk.speak_btn.get_global_rect().get_center()
	var down := InputEventMouseButton.new()
	down.position = speak_center
	down.global_position = speak_center
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	Input.parse_input_event(down)
	await wait_frames(2)
	check(talk.note_label.text == "No microphone found. You can still type.", "Hold-to-speak button reports no microphone")
	var up := InputEventMouseButton.new()
	up.position = speak_center
	up.global_position = speak_center
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	Input.parse_input_event(up)
	await wait_frames(2)

	# V with text already in the box types the letter v.
	talk.input.text = "gi"
	talk.input.grab_focus()
	talk.input.caret_column = 2
	await wait_frames(2)
	key(KEY_V, true, 118)
	await wait_frames(2)
	key(KEY_V, false)
	await wait_frames(2)
	check(talk.input.text == "giv", "V types a letter when the text box already has text (got '" + talk.input.text + "')")

	# Typed message: bad move, reply text shows, then reply voice is fetched and loaded.
	talk.input.text = "please help me"
	talk._on_send()
	var replied := await wait_until(func(): return talk.reply_label.text == "Your hunger is not my business.")
	check(replied, "Typed message gets a reply")
	check(talk.heard_label.text == "You said: please help me", "Heard text is shown")
	check(talk.patience == 4, "Patience drops on a bad move")
	var voiced := await wait_until(func(): return talk.voice_player.stream != null)
	check(voiced, "Reply voice is fetched from /voice/{id} and loaded")
	check(talk.voice_player.stream is AudioStreamWAV, "Reply voice is a WAV stream")

	# Voice message: send a WAV as base64 (the mic path in headless).
	var wav_b64 := make_wav_b64()
	check(wav_b64.length() > 100, "Test WAV encoded to base64")
	talk._send_voice(wav_b64)
	var won_main := await wait_until(func(): return talk.state["dhanraj"].won)
	check(won_main, "Voice message wins Dhanraj after the bridge clue")
	check(talk.state["dhanraj"].heard == "My men will mend your bridge.", "Voice heard text is shown")
	check(talk.reply_label.text == "By tomorrow evening? Then bring your sacks.", "Winning reply is shown")
	await wait_frames(20)
	check(talk.voice_player.stream != null, "Winning reply voice is fetched")
	# Closing the talk screen stops the voice.
	talk._on_continue()
	await wait_frames(2)
	check(not talk.visible and not talk.voice_player.playing and talk.voice_player.stream == null, "Voice stops when the talk screen closes")
	check(level.step == level.Step.FLIP, "Level moves to the flip step")

	# --- Avva (flip) ---
	var avva_marker: Marker3D = level.world.get_node("npc_avva")
	level.hero.global_position = avva_marker.global_position + Vector3(0, 0.1, 0)
	await wait_frames(10)
	key(KEY_E, true)
	await wait_frames(2)
	key(KEY_E, false)
	await wait_frames(3)
	check(talk.visible and talk.npc.npc_id == "avva", "Avva opens after Dhanraj is won")
	talk._send_voice(wav_b64)
	var won_flip := await wait_until(func(): return talk.state["avva"].won)
	check(won_flip, "Voice message wins Avva")
	await wait_frames(10)
	talk._on_continue()
	var graded := await wait_until(func(): return level.grade.visible, 900)
	check(graded, "Grade screen appears after the flip")
	check(level.grade.letter.text == "A", "Grade letter is A (got " + level.grade.letter.text + ")")
	check(level.won.has("dhanraj") and level.won.has("avva"), "Both characters are marked won")

	# --- Voice 404 is silent ---
	var bad: Dictionary = await Api.voice("missing")
	check(not bad.ok, "Missing voice returns ok=false silently")

	# --- Mic limits (unit checks on mic.gd) ---
	var m: Node = preload("res://scripts/mic.gd").new()
	add_child(m)
	check(not m.has_mic(), "Headless has no microphone")
	var events: Array = []
	m.recorded.connect(func(b): events.append(b))
	m.failed.connect(func(s): events.append("fail:" + s))
	var short_wav := AudioStreamWAV.new()
	short_wav.format = AudioStreamWAV.FORMAT_16_BITS
	short_wav.mix_rate = 16000
	short_wav.stereo = false
	var short_pcm := PackedByteArray()
	short_pcm.resize(3200)   # 0.1 s
	short_wav.data = short_pcm
	m._finish(short_wav)
	check(events.size() == 1 and events[0] == "fail:Hold V while you speak.", "Under 0.5 s is ignored with a short message")
	var long_wav := AudioStreamWAV.new()
	long_wav.format = AudioStreamWAV.FORMAT_16_BITS
	long_wav.mix_rate = 16000
	long_wav.stereo = false
	var long_pcm := PackedByteArray()
	long_pcm.resize(16000)   # 0.5 s
	long_wav.data = long_pcm
	m._finish(long_wav)
	check(events.size() == 2 and str(events[1]).begins_with("UklGR"), "WAV is turned into base64")
	m.recording = true
	m.elapsed = 0.0
	m._process(15.1)
	check(not m.recording, "Recording stops automatically at 15 seconds")
	m.queue_free()

	# --- Cutscene with missing pieces never crashes ---
	var cut: Control = level.cutscene
	var missing := [
		{"who": "ghost", "cam": "cam_9", "anim": "dance", "sec": 0.1, "voice": "nope", "text": {"en": "Still here.", "hi": "", "te": ""}},
		{"who": "farmer", "cam": "cam_1", "anim": "kneel", "sec": 0.1, "voice": "", "text": {"en": "", "hi": "", "te": ""}},
	]
	await cut.play(missing, level.cam, level.world, level.level_data.npcs)
	check(not cut.visible and not cut.playing, "Cutscene with missing camera, figure, anim and voice finishes without crashing")
	check(cut.figures.is_empty(), "Cutscene cleans up its figures")

func _cam_snapped() -> bool:
	var px: float = level.CAM_SIZE / float(level.PIXEL_SIZE.y)
	var b: Basis = level.cam.global_transform.basis
	var pos: Vector3 = level.cam.global_position
	var fx: float = absf(pos.dot(b.x) / px - roundf(pos.dot(b.x) / px))
	var fy: float = absf(pos.dot(b.y) / px - roundf(pos.dot(b.y) / px))
	return fx < 0.001 and fy < 0.001
