extends Node
# Headless test for steps 4, 5, 7 and 8. Needs game/tools/mock_server.py on port 8080.
# Run: godot --headless --path game res://tools/test_flow.tscn

const UiStyle = preload("res://scripts/ui_style.gd")

var fails := 0
var level: Node
var test_server := "http://localhost:8080"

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
	# Keep the player's save file safe while the tests change settings and grades.
	var had_save := FileAccess.file_exists(Game.SAVE_PATH)
	var save_backup := PackedByteArray()
	if had_save:
		save_backup = FileAccess.get_file_as_bytes(Game.SAVE_PATH)
	# Tests use the mock server. Set TEST_SERVER to use another port (e.g. http://localhost:8081).
	test_server = OS.get_environment("TEST_SERVER")
	if test_server == "":
		test_server = Game.DEFAULT_SERVER
	Game.set_server_url(test_server)
	# Safety: never send test messages to a real server. Refuse unless /health says fake.
	var guard: Dictionary = await Api.health()
	if not guard.ok or not bool(guard.data.get("fake", false)):
		print("REFUSING TO RUN: " + test_server + " is not a fake or mock server (health=" + str(guard) + ")")
		get_tree().quit(2)
		return
	Game.set_pixel_mode("light")
	level = preload("res://scenes/level.tscn").instantiate()
	add_child(level)
	await wait_frames(3)

	# --- Pixel filter ---
	var vp: SubViewport = level.viewport
	var scr: TextureRect = level.screen
	check(vp.size == Vector2i(960, 540), "SubViewport is 960x540 by default (light pixel look)")
	check(level.PIXEL_SIZE == Vector2i(960, 540), "PIXEL_SIZE constant is 960x540")
	check(level.PIXEL_STRONG == Vector2i(480, 270), "PIXEL_STRONG constant is 480x270")
	check(scr.texture != null and scr.texture.get_size() == Vector2(960, 540), "Screen shows the SubViewport texture")
	check(scr.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Screen uses Nearest filtering")
	check(vp.msaa_3d == Viewport.MSAA_DISABLED and vp.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "Anti-aliasing is off")
	check(level.talk.get_viewport() != vp and level.grade.get_viewport() != vp, "Talk and grade UI are outside the SubViewport")
	check(level.cam.get_viewport() == vp, "Camera is inside the SubViewport")

	# --- Level file ---
	check(level.level_data.clues.size() == 3, "Level file gives 3 clues")
	check(level.level_data.npcs.size() == 2, "Level file gives 2 NPCs")
	check(level.level_data.cutscene.size() == 5, "Level file gives 5 cutscene steps")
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
	check(level.cam.projection == Camera3D.PROJECTION_PERSPECTIVE, "Cutscene uses a perspective camera")
	var d0: float = level.cam.global_position.distance_to(level.cutscene.figures["farmer"].global_position)
	await wait_frames(30)
	var d1: float = level.cam.global_position.distance_to(level.cutscene.figures["farmer"].global_position)
	check(d1 < d0, "Cutscene camera slowly pushes in")
	check(level.cutscene.top_bar.visible and level.cutscene.bottom_bar.visible, "Black bars are shown")

	# Esc skips the cutscene.
	key(KEY_ESCAPE, true)
	await wait_frames(2)
	key(KEY_ESCAPE, false)
	var started := await wait_until(func(): return level.step == level.Step.EXPLORE and level.run_id != "")
	check(started, "Esc skips the cutscene and the level connects to the server")
	check(not level.cutscene.visible, "Cutscene hides after skipping")
	check(not level.hero.frozen and level.hero.visible, "Hero is free after the cutscene")
	check(level.cam.size == level.CAM_SIZE and level.cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "Camera size and orthographic view are restored after the cutscene")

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

	# --- Pause menu on Esc while exploring ---
	key(KEY_ESCAPE, true)
	await wait_frames(2)
	key(KEY_ESCAPE, false)
	await wait_frames(3)
	check(level.pause_menu.visible and get_tree().paused, "Esc while exploring opens the pause menu")
	check(level.pause_menu.resume_btn.text == "Resume" and _find_button(level.pause_menu, "Restart level") != null and _find_button(level.pause_menu, "Back to map") != null, "Pause menu has Resume, Restart level and Back to map")
	check(not level.prompt.visible, "Prompt hides while paused")
	check(level.pause_menu.restart.get_connections().size() > 0 and level.pause_menu.to_map.get_connections().size() > 0, "Pause menu buttons are connected")
	key(KEY_ESCAPE, true)
	await wait_frames(2)
	key(KEY_ESCAPE, false)
	await wait_frames(3)
	check(not level.pause_menu.visible and not get_tree().paused, "Esc again resumes the game")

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
	check(level.grade.map_btn != null and level.grade.map_btn.text == "Back to map", "Grade screen has a Back to map button")
	check(level.grade.level_label.text == "LEVEL 2 — RESULT", "Grade screen shows the level number")
	check(level.grade.back_to_map.get_connections().size() > 0, "Grade Back to map is connected")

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

	await _run_step8()

	# Put the player's save file back the way it was.
	if had_save:
		var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_buffer(save_backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))

func _run_step8() -> void:
	# The level UI is done; hide it so the menu and map get mouse input.
	get_tree().paused = false
	level.get_node("UI").visible = false

	# --- Content copy and fallback cutscene ---
	var root_content := ProjectSettings.globalize_path("res://").path_join("../content/level_02.json")
	if FileAccess.file_exists(root_content):
		var a := FileAccess.get_file_as_bytes("res://content/level_02.json")
		var b := FileAccess.get_file_as_bytes(root_content)
		check(a == b, "game/content/level_02.json is an exact copy of content/level_02.json")
	else:
		print("SKIP: top-level content/level_02.json not found")
	for lv in [1, 3]:
		var root_file := ProjectSettings.globalize_path("res://").path_join("../content/level_%02d.json" % lv)
		if FileAccess.file_exists(root_file):
			var ga := FileAccess.get_file_as_bytes("res://content/level_%02d.json" % lv)
			var gb := FileAccess.get_file_as_bytes(root_file)
			check(ga == gb, "game/content/level_%02d.json is an exact copy of content/level_%02d.json" % [lv, lv])
	check(FileAccess.file_exists("res://tools/sync.bat"), "sync.bat exists")
	var sync_text := FileAccess.get_file_as_string("res://tools/sync.bat")
	check(sync_text.contains("content") and sync_text.contains("voices") and sync_text.contains("xcopy"), "sync.bat copies content and voices")
	check(_cutscene_matches(level.CUTSCENE, level.level_data.cutscene), "Fallback cutscene matches the level file")
	check(level.level_data.cutscene.size() == 5, "Level file has 5 cutscene steps")
	var json1 = JSON.parse_string(FileAccess.get_file_as_string("res://content/level_01.json"))
	var json3 = JSON.parse_string(FileAccess.get_file_as_string("res://content/level_03.json"))
	if json1 is Dictionary:
		check(_cutscene_matches(level.LEVEL_1.cutscene, json1.cutscene), "Level 1 fallback cutscene matches its level file")
	if json3 is Dictionary:
		check(_cutscene_matches(level.LEVEL_3.cutscene, json3.cutscene), "Level 3 fallback cutscene matches its level file")

	# --- Fonts ---
	var font := UiStyle.font()
	check(font != null and font.has_char("A".unicode_at(0)), "UI font has Latin letters")
	var has_tel := false
	var has_hin := false
	for f in font.fallbacks:
		if f.has_char("త".unicode_at(0)) and f.has_char("హ".unicode_at(0)):
			has_tel = true
		if f.has_char("ह".unicode_at(0)) and f.has_char("ज्ञ".unicode_at(0)):
			has_hin = true
	check(has_tel, "UI font has a Telugu fallback font")
	check(has_hin, "UI font has a Devanagari fallback font")
	check(UiStyle.make_theme().default_font == font, "Theme uses the Noto font with fallbacks")
	for f in ["res://fonts/NotoSans-Regular.ttf", "res://fonts/NotoSans-Bold.ttf", "res://fonts/NotoSansTelugu-Regular.ttf", "res://fonts/NotoSansDevanagari-Regular.ttf", "res://fonts/OFL.txt", "res://CREDITS.md"]:
		check(FileAccess.file_exists(f), "Font file present: " + f.get_file())
	check(UiStyle.bold_font() != null and UiStyle.bold_font().has_char("A".unicode_at(0)), "Bold UI font loads")
	# --- Sound manager ---
	check(AudioServer.get_bus_index("Music") != -1 and AudioServer.get_bus_index("Sound") != -1, "Music and Sound buses exist")
	check(AudioServer.get_bus_index("Mic") != -1 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Mic")), "Mic bus is still muted")
	Sound.play_music("village_loop")
	check(Sound.current_music == "village_loop", "Sound manager plays village_loop music")
	Sound.play_sfx("clue_found")
	Sound.play_sfx("does_not_exist")
	Sound.start_ambient("water_loop")
	Sound.start_birds()
	Sound.duck_music(true)
	check(Sound.ducked, "Music can be ducked while someone speaks")
	Sound.duck_music(false)
	Sound.stop_all_ambient()
	Sound.stop_birds()
	Sound.stop_music()
	check(Sound.current_music == "", "Sound manager stops music")

	# --- Save, settings, unlock rules ---
	var old_best: Dictionary = Game.best.duplicate()
	var old_judge: bool = Game.judge
	Game.best = {}
	check(Game.is_unlocked(1) and Game.is_unlocked(2), "Easy levels 1 and 2 are always open")
	check(not Game.is_unlocked(3) and not Game.is_unlocked(4), "Medium levels need both easy levels")
	check(not Game.is_unlocked(5) and not Game.is_unlocked(6), "Hard levels need both medium levels")
	Game.best = {1: "C", 2: "D"}
	check(Game.is_unlocked(3) and Game.is_unlocked(4), "Finishing Levels 1 and 2 unlocks 3 and 4")
	check(not Game.is_unlocked(5) and not Game.is_unlocked(6), "Hard levels still locked after easy levels")
	Game.best = {1: "C", 2: "D", 3: "B", 4: "A"}
	check(Game.is_unlocked(5) and Game.is_unlocked(6), "B or better on 3 and 4 unlocks 5 and 6")
	Game.best = {1: "C", 2: "D", 3: "C", 4: "A"}
	check(not Game.is_unlocked(5) and not Game.is_unlocked(6), "C on a medium level does not unlock hard levels")
	Game.best = {}
	Game.judge = true
	check(Game.level_exists(1) and Game.level_exists(2) and Game.level_exists(3), "Levels 1, 2 and 3 exist")
	check(Game.is_unlocked(1) and Game.is_unlocked(2) and Game.is_unlocked(3), "Judge mode opens all three existing levels")
	check(not Game.level_exists(4) and not Game.is_unlocked(4), "Judge mode does not unlock levels that do not exist")
	Game.judge = old_judge
	Game.best = old_best
	Game.save()

	# Settings panel.
	var settings: Control = preload("res://scripts/settings.gd").new()
	add_child(settings)
	settings.open()
	check(settings.visible and settings.music_slider.value == Game.music_volume and settings.sound_slider.value == Game.sound_volume, "Settings opens with current Music and Sound volumes")
	settings.music_slider.value = 40
	check(Game.music_volume == 40 and settings.music_label.text == "40%", "Music slider updates Game")
	check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) - linear_to_db(0.4)) < 0.01, "Music volume is applied to the Music bus")
	settings.sound_slider.value = 70
	check(Game.sound_volume == 70 and settings.sound_label.text == "70%", "Sound slider updates Game")
	check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Sound")) - linear_to_db(0.7)) < 0.01, "Sound volume is applied to the Sound bus")
	settings.full_check.button_pressed = true
	check(Game.fullscreen, "Fullscreen toggle updates Game")
	settings.server_edit.text = "http://example.com:9000/"
	settings._apply_server()
	check(Game.server_url == "http://example.com:9000" and Api.base_url == "http://example.com:9000", "Server address updates Game and api.gd")
	settings.judge_check.button_pressed = true
	check(Game.judge, "Judge mode toggle updates Game")
	check(settings.pixel_buttons.has("strong") and settings.pixel_buttons.has("light") and settings.pixel_buttons.has("off"), "Settings has strong, light and off pixel choices")
	settings._on_pixel("strong")
	check(Game.pixel_mode == "strong" and Game.pixel_size() == Vector2i(480, 270), "Pixel strong is 480x270")
	settings._on_pixel("off")
	check(Game.pixel_mode == "off" and Game.pixel_size() == Vector2i(maxi(320, get_window().size.x), maxi(180, get_window().size.y)), "Pixel off uses the full window size")
	settings._on_pixel("strong")
	var closed_flag := [false]
	settings.closed.connect(func(): closed_flag[0] = true)
	settings._close()
	check(not settings.visible and closed_flag[0], "Settings closes")
	var cfg := ConfigFile.new()
	check(cfg.load(Game.SAVE_PATH) == OK, "Save file loads with ConfigFile")
	check(str(cfg.get_value("settings", "server", "")) == "http://example.com:9000", "Server address is saved")
	check(int(cfg.get_value("settings", "music", 0)) == 40, "Music volume is saved")
	check(int(cfg.get_value("settings", "sound", 0)) == 70, "Sound volume is saved")
	check(bool(cfg.get_value("settings", "judge", false)), "Judge mode is saved")
	check(bool(cfg.get_value("settings", "fullscreen", false)), "Fullscreen is saved")
	check(str(cfg.get_value("game", "lang", "")) == "en", "Language is saved")
	check(str(cfg.get_value("settings", "pixel", "")) == "strong", "Pixel mode is saved")
	# Loading the save file restores the settings.
	Game.music_volume = 100
	Game.sound_volume = 100
	Game.server_url = Game.DEFAULT_SERVER
	Game.judge = false
	Game.fullscreen = false
	Game.pixel_mode = "light"
	Game.load_save()
	check(Game.music_volume == 40 and Game.sound_volume == 70 and Game.server_url == "http://example.com:9000" and Game.judge and Game.fullscreen and Game.pixel_mode == "strong", "load_save restores settings from user://save.cfg")
	settings.queue_free()
	# api.gd uses the address from Settings.
	var wrong: Dictionary = await Api.health()
	check(not wrong.ok, "api.gd uses the server address from Settings")
	Game.set_server_url(test_server)
	Game.set_music_volume(100)
	Game.set_sound_volume(100)
	Game.set_fullscreen(false)
	Game.set_judge(false)
	Game.set_lang("en")
	Game.set_pixel_mode("light")
	check(Game.DEFAULT_SERVER == "http://localhost:8080", "Default server address is http://localhost:8080")
	check(Api.base_url == test_server, "api.gd uses the configured server address")
	var health: Dictionary = await Api.health()
	check(health.ok, "Configured address reaches the mock server")
	# Pixel modes on the level view.
	Game.set_pixel_mode("strong")
	level._setup_view()
	check(level.viewport.size == Vector2i(480, 270) and level.screen.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Pixel strong sets the view to 480x270")
	Game.set_pixel_mode("light")
	level._setup_view()
	check(level.viewport.size == Vector2i(960, 540) and level.screen.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Pixel light sets the view to 960x540")
	Game.set_pixel_mode("off")
	level._setup_view()
	check(level.viewport.size == Game.pixel_size() and level.screen.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "Pixel off uses the full window size and smooth filter")
	Game.set_pixel_mode("light")
	level._setup_view()

	# --- Menu ---
	var menu: Control = preload("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await wait_frames(2)
	check(_find_label(menu, "WHO BROKE YOU") != null, "Menu shows the title WHO BROKE YOU")
	check(_find_button(menu, "Play") != null and _find_button(menu, "Settings") != null and _find_button(menu, "Quit") != null, "Menu has Play, Settings and Quit")
	check(menu.lang_btn != null and menu.lang_btn.text.begins_with("Language"), "Menu has a Language button")
	check(menu.lang_buttons.has("te") and menu.lang_buttons["te"].text == "తెలుగు", "Telugu option is shown in Telugu script")
	check(menu.lang_buttons.has("hi") and menu.lang_buttons["hi"].text == "हिन्दी", "Hindi option is shown in Devanagari script")
	check(menu.lang_buttons.has("en") and menu.lang_buttons["en"].text == "English", "English option is shown in English")
	menu._open_lang()
	check(menu.lang_panel.visible, "Language panel opens")
	menu._choose_lang("te")
	check(Game.lang == "te" and menu.lang_btn.text.contains("తెలుగు") and not menu.lang_panel.visible, "Choosing Telugu updates language and button")
	var lang_cfg := ConfigFile.new()
	lang_cfg.load(Game.SAVE_PATH)
	check(str(lang_cfg.get_value("game", "lang", "")) == "te", "Chosen language is saved to user://")
	menu._choose_lang("hi")
	check(Game.lang == "hi" and menu.lang_btn.text.contains("हिन्दी"), "Choosing Hindi updates language and button")
	menu._choose_lang("en")
	check(Game.lang == "en" and menu.lang_btn.text.contains("English"), "Choosing English updates language and button")
	menu._open_settings()
	check(menu.settings_panel.visible, "Settings opens from the menu")
	menu.settings_panel._close()
	check(not menu.settings_panel.visible, "Settings closes back to the menu")
	var ready_dot := await wait_until(func(): return menu.status_label.text.begins_with("Server ready"), 300)
	check(ready_dot, "Menu status dot turns ready after /health (got '" + menu.status_label.text + "')")
	check(menu.status_dot != null and menu.status_dot.visible, "Menu shows a small status dot")
	menu.queue_free()
	await wait_frames(2)

	# --- Map ---
	var map: Control = preload("res://scenes/map.tscn").instantiate()
	add_child(map)
	await wait_frames(3)
	check(map.PLACES.size() == 6, "Map has 6 lit places")
	check(map.faint_spots.size() == 42, "Map has 42 faint spots under mist")
	var want := [
		[1, "Let your boss shine", "Easy"], [2, "Offer gain, don't beg", "Easy"],
		[3, "Show, don't argue", "Medium"], [4, "Keep your plan quiet", "Medium"],
		[5, "Say less", "Hard"], [6, "Let them miss you", "Hard"],
	]
	var names_ok := true
	for i in want.size():
		var p: Dictionary = map.PLACES[i]
		if int(p.id) != want[i][0] or str(p.name) != want[i][1] or str(p.mode) != want[i][2]:
			names_ok = false
	check(names_ok, "Map names and modes match PRD section 6")
	check(map._place_at(map.marker_pos(2)) == 2 and map._place_at(map.marker_pos(5)) == 5, "Map markers are clickable by position")
	# Hover with the mouse.
	var mpos: Vector2 = get_viewport().get_final_transform() * map.marker_pos(2)
	var motion := InputEventMouseMotion.new()
	motion.position = mpos
	motion.global_position = mpos
	Input.parse_input_event(motion)
	await wait_frames(3)
	check(map.hovered == 2, "Hovering a place selects it")
	check(map.info_title.text == "Offer gain, don't beg", "Hover shows the level name")
	check(map.info_place.text.contains("Grain store") and map.info_place.text.contains("Easy"), "Hover shows place and mode")
	check(map.info_best.text.begins_with("Best grade:"), "Hover shows the best grade")
	check(map.info_status.text == "Play", "Level 2 shows Play")
	# Clicking a locked place.
	Game.best = {}
	var cpos: Vector2 = get_viewport().get_final_transform() * map.marker_pos(3)
	var down := InputEventMouseButton.new()
	down.position = cpos
	down.global_position = cpos
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	Input.parse_input_event(down)
	await wait_frames(2)
	var up := InputEventMouseButton.new()
	up.position = cpos
	up.global_position = cpos
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	Input.parse_input_event(up)
	await wait_frames(3)
	check(map.hovered == 3 and map.toast.visible and map.toast.text == "Locked: Finish Levels 1 and 2", "Clicking locked Level 3 shows what is needed")
	check(map.info_status.text.contains("Locked") and map.info_status.text.contains("Finish Levels 1 and 2"), "Locked Level 3 says what is needed")
	check(Game.current_level == 2, "Clicking a locked place does not start a level")
	map.choose_place(5)
	check(map.toast.text == "Level 5 is coming soon.", "Level 5 says Coming soon")
	check(map.info_status.text.contains("Finish Levels 3 and 4 with B or better"), "Locked hard level shows what is needed")
	# Judge mode opens existing Level 3 but keeps unbuilt Level 4 as Coming soon.
	Game.judge = true
	map._show_info(3)
	check(map.info_status.text == "Play", "Judge mode shows Level 3 as Play")
	map.choose_place(4)
	check(map.toast.text == "Level 4 is coming soon." and map.info_status.text.contains("Coming soon"), "Judge mode does not make unbuilt levels playable")
	Game.judge = false
	Game.best = old_best
	map.queue_free()
	await wait_frames(2)

	# --- Models: missing files keep grey boxes (empty model folder) ---
	var no_dir := "user://no_models/"
	var grey_village = preload("res://scenes/places/village.tscn").instantiate()
	grey_village.model_dir = no_dir
	add_child(grey_village)
	await wait_frames(2)
	check(grey_village.get_node_or_null("Model_grain_store") == null and grey_village.get_node("Store").visible, "Missing grain_store model keeps the grey box")
	check(grey_village.get_node("HouseA").visible and grey_village.get_node("StepwellN").visible, "Missing house and stepwell models keep the grey boxes")
	check(grey_village.get_node("BridgeBroken/BridgeNear").visible and not grey_village.bridge_fixed_root.visible, "Missing bridge models keep the grey bridge")
	check(grey_village.door != null and grey_village.door.name == "Door", "Missing grain_store model keeps the grey door")
	grey_village.queue_free()
	var grey_npc = preload("res://scenes/npc.tscn").instantiate()
	grey_npc.display_name = "Grey"
	grey_npc.model_name = "merchant"
	grey_npc.model_dir = no_dir
	add_child(grey_npc)
	check(grey_npc.model == null and grey_npc.get_node("Body").visible and grey_npc.get_node("Head").visible, "NPC without a model keeps the grey box")
	grey_npc.queue_free()
	var grey_clue = preload("res://scenes/clue.tscn").instantiate()
	grey_clue.title = "Grey"
	grey_clue.model_name = "carts"
	grey_clue.model_dir = no_dir
	add_child(grey_clue)
	check(grey_clue.model != null and not grey_clue.get_node("Box").visible and not grey_clue.get_node("Post").visible, "Clue without a model shows its real object fallback")
	grey_clue.queue_free()
	await wait_frames(2)

	# --- Models: test .glb files in user://test_models/ ---
	await _test_models()

func _test_models() -> void:
	var dir := "user://test_models/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var names := ["house_tile_a", "house_tile_b", "grain_store", "bridge_broken", "bridge_fixed", "cart_bullock", "banyan", "stepwell", "porch_avva", "palm", "banana", "merchant", "old_woman", "carts", "farmer"]
	for n in names:
		_make_glb(dir + n + ".glb", n == "grain_store")
	var Models = preload("res://scripts/models.gd")
	var m = Models.load_model("merchant", dir)
	check(m is Node3D, "Models.load_model loads a .glb from a folder")
	if m != null:
		check(Models.top_of(m) > 0.5, "Models.top_of measures the model height")
		m.free()
	check(Models.load_model("does_not_exist", dir) == null, "Missing model returns null")

	# NPC with a model.
	var npc = preload("res://scenes/npc.tscn").instantiate()
	npc.display_name = "Test"
	npc.model_name = "merchant"
	npc.model_dir = dir
	add_child(npc)
	check(npc.model != null and not npc.get_node("Body").visible and not npc.get_node("Head").visible, "NPC shows its .glb instead of the grey box")
	check(npc.get_node("Name").position.y > 1.0, "NPC name tag sits above the model")
	npc.queue_free()

	# Clue with a model.
	var clue = preload("res://scenes/clue.tscn").instantiate()
	clue.title = "Test"
	clue.model_name = "carts"
	clue.model_dir = dir
	add_child(clue)
	check(clue.model != null and not clue.get_node("Box").visible and not clue.get_node("Post").visible, "Clue shows its .glb instead of the grey box")
	clue.mark_found()
	check(clue.found, "Clue with a model can be marked found")
	clue.queue_free()

	# Village with models.
	var village = preload("res://scenes/places/village.tscn").instantiate()
	village.model_dir = dir
	add_child(village)
	await wait_frames(3)
	check(village.get_node_or_null("Model_grain_store") != null and not village.get_node("Store").visible, "grain_store model replaces the grey store")
	check(village.door != null and village.door.name == "door", "grain_store door child is used")
	var y0: float = village.door.position.y
	village.open_store()
	await wait_until(func(): return village.door.position.y > y0 + 2.0, 180)
	check(village.door.position.y > y0 + 2.0, "grain_store door slides up when the store opens")
	check(village.get_node_or_null("Model_house_tile_a") != null and not village.get_node("HouseA").visible, "house_tile_a model replaces HouseA")
	check(village.get_node_or_null("Model_house_tile_b") != null and not village.get_node("HouseB").visible, "house_tile_b model replaces HouseB")
	check(village.get_node_or_null("Model_banyan") != null and not village.get_node("BanyanTrunk").visible, "banyan model replaces the grey banyan")
	check(village.get_node_or_null("Model_stepwell") != null and not village.get_node("StepwellN").visible, "stepwell model replaces the grey stepwell")
	check(village.get_node_or_null("Model_porch_avva") != null and not village.get_node("PorchRoof").visible, "porch_avva model replaces the grey porch")
	check(village.get_node_or_null("BridgeBroken/Model_bridge_broken") != null and not village.get_node("BridgeBroken/BridgeNear").visible, "bridge_broken model replaces the grey stubs")
	check(village.get_node_or_null("BridgeFixed/Model_bridge_fixed") != null and not village.get_node("BridgeFixed/Planks").visible, "bridge_fixed model replaces the grey planks")
	check(not village.bridge_fixed_root.visible and village.bridge_fixed_shape.disabled, "Fixed bridge starts hidden")
	village.fix_bridge()
	check(not village.bridge_broken_root.visible and village.bridge_fixed_root.visible and not village.bridge_fixed_shape.disabled and village.bridge_block_shape.disabled, "fix_bridge swaps the models and collisions")
	var carts := 0
	for i in 3:
		var cart: Node3D = village.get_node("Cart%d" % (i + 1))
		if cart.get_node_or_null("Model_cart_bullock") != null and not cart.get_node("Body").visible:
			carts += 1
	check(carts == 3, "cart_bullock model replaces all 3 grey carts")
	var z0: float = village.cart_cross.position.z
	village.cross_cart()
	await wait_until(func(): return village.cart_cross.position.z < z0 - 2.0, 300)
	check(village.cart_cross.position.z < z0 - 2.0, "Cart with model still crosses the bridge")
	check(village.get_node("Decor").get_node_or_null("Item_palm") != null and village.get_node("Decor").get_node_or_null("Item_banana") != null, "palm and banana models are used")
	var shape := village.get_node("Store/Body/Shape") as CollisionShape3D
	check(shape != null and shape.shape is BoxShape3D, "Store collision stays a simple box")
	var house_shape := village.get_node("HouseA/Body/Shape") as CollisionShape3D
	check(house_shape != null and house_shape.shape is BoxShape3D, "House collision stays a simple box")
	village.queue_free()
	await wait_frames(2)

	# Cutscene figure with a model.
	var cut = level.cutscene
	cut.model_dir = dir
	await cut.play([{"who": "farmer", "cam": "cam_1", "anim": "kneel", "sec": 0.1, "voice": "", "text": {"en": "Model test", "hi": "", "te": ""}}], level.cam, level.world, level.level_data.npcs)
	check(not cut.playing and cut.figures.is_empty(), "Cutscene with a model figure finishes and cleans up")
	cut.model_dir = "res://models/"

func _make_glb(path: String, with_door: bool) -> void:
	var root := Node3D.new()
	root.name = "Model"
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 2.0, 1.0)
	mi.mesh = box
	mi.position = Vector3(0, 1.0, 0)
	root.add_child(mi)
	mi.owner = root
	if with_door:
		var door := Node3D.new()
		door.name = "door"
		door.position = Vector3(0, 0.5, 0)
		root.add_child(door)
		door.owner = root
		var dm := MeshInstance3D.new()
		dm.name = "DoorMesh"
		dm.mesh = box
		dm.position = Vector3(0, 1.0, 0)
		door.add_child(dm)
		dm.owner = root
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_scene(root, state)
	doc.write_to_filesystem(state, path)
	root.free()

func _find_label(root: Node, text: String) -> Label:
	for n in root.find_children("*", "Label", true, false):
		if (n as Label).text == text:
			return n
	return null

func _find_button(root: Node, text: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		if (n as Button).text == text:
			return n
	return null

func _cutscene_matches(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		var x: Dictionary = a[i]
		var y: Dictionary = b[i]
		if str(x.get("who", "")) != str(y.get("who", "")):
			return false
		if str(x.get("cam", "")) != str(y.get("cam", "")):
			return false
		if str(x.get("anim", "")) != str(y.get("anim", "")):
			return false
		if absf(float(x.get("sec", 0)) - float(y.get("sec", 0))) > 0.001:
			return false
		if str(x.get("voice", "")) != str(y.get("voice", "")):
			return false
		var xt = x.get("text", {})
		var yt = y.get("text", {})
		if xt is Dictionary and yt is Dictionary:
			for lang in ["en", "hi", "te"]:
				if str(xt.get(lang, "")) != str(yt.get(lang, "")):
					return false
		elif str(xt) != str(yt):
			return false
	return true

func _cam_snapped() -> bool:
	var px: float = level.CAM_SIZE / float(level.viewport.size.y)
	var b: Basis = level.cam.global_transform.basis
	var pos: Vector3 = level.cam.global_position
	var fx: float = absf(pos.dot(b.x) / px - roundf(pos.dot(b.x) / px))
	var fy: float = absf(pos.dot(b.y) / px - roundf(pos.dot(b.y) / px))
	return fx < 0.001 and fy < 0.001
