extends Node
# Drives Levels 1, 2 and 3 from map to grade against the real Go server in fake mode.
# Run the server with FAKE=1 PORT=8095, then:
#   godot --headless --path game res://tools/test_levels.tscn
# TEST_SERVER can point to another address (default http://localhost:8095).

const Models = preload("res://scripts/models.gd")

var fails := 0
var server := "http://localhost:8095"
var had_save := false
var save_backup := PackedByteArray()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _run()
	print("LEVELS TEST DONE fails=" + str(fails))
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

func wait_until(cond: Callable, max_frames := 900) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()

func key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func tap(code: Key) -> void:
	key(code, true)
	await wait_frames(2)
	key(code, false)
	await wait_frames(2)

func _run() -> void:
	had_save = FileAccess.file_exists(Game.SAVE_PATH)
	if had_save:
		save_backup = FileAccess.get_file_as_bytes(Game.SAVE_PATH)
	var env_server := OS.get_environment("TEST_SERVER")
	if env_server != "":
		server = env_server
	Game.set_server_url(server)
	Game.set_pixel_mode("light")
	Game.set_lang("en")
	Game.set_judge(false)
	Game.best = {}
	Game.save()

	var health: Dictionary = await Api.health()
	if not health.ok or not bool(health.data.get("fake", false)):
		print("REFUSING TO RUN: " + server + " is not a fake server (health=" + str(health) + ")")
		get_tree().quit(2)
		return
	check(true, "Go server on " + server + " is in fake mode")

	for id in [1, 2, 3]:
		check(FileAccess.file_exists("res://content/level_%02d.json" % id), "content/level_%02d.json is in the game" % id)

	# --- Map unlock rules ---
	var map: Control = preload("res://scenes/map.tscn").instantiate()
	add_child(map)
	await wait_frames(3)
	map._show_info(1)
	check(map.info_status.text == "Play", "Map: Level 1 is open")
	map._show_info(2)
	check(map.info_status.text == "Play", "Map: Level 2 is open")
	map._show_info(3)
	check(map.info_status.text.contains("Locked") and map.info_status.text.contains("Finish Levels 1 and 2"), "Map: Level 3 is locked until Levels 1 and 2 are finished")
	map._show_info(4)
	check(map.info_status.text.contains("Coming soon"), "Map: Level 4 says Coming soon")
	map._show_info(5)
	check(map.info_status.text.contains("Coming soon") and map.info_status.text.contains("Finish Levels 3 and 4 with B or better"), "Map: Level 5 shows its unlock rule")
	Game.judge = true
	map._show_info(3)
	check(map.info_status.text == "Play", "Judge mode opens Level 3")
	map._show_info(4)
	check(map.info_status.text.contains("Coming soon"), "Judge mode keeps unbuilt Level 4 as Coming soon")
	Game.judge = false
	map.queue_free()
	await wait_frames(2)

	# --- Play all three levels ---
	await _play_level(1, "Could it be the canal runs uphill? What if we check the old maps?", "Stop! Get out of the trench now, it is not safe!")
	await _play_level(2, "My men will mend your bridge.", "Avva, please help me with the rope.")
	await _play_level(3, "Look at the broken clay gate!", "The water softened the clay, so the gate broke because it was soft.")

	check(Game.best.get(1, "") == "S" and Game.best.get(2, "") == "S" and Game.best.get(3, "") == "S", "All three levels saved an S grade")
	check(Game.is_unlocked(3), "Finishing Levels 1 and 2 unlocks Level 3")

	# Put the player's save file back the way it was.
	if had_save:
		var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_buffer(save_backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))

func _play_level(id: int, main_line: String, flip_line: String) -> void:
	print("--- Level " + str(id) + " ---")
	Game.current_level = id
	# Map shows this level as playable now.
	var map: Control = preload("res://scenes/map.tscn").instantiate()
	add_child(map)
	await wait_frames(2)
	map._show_info(id)
	check(map.info_status.text == "Play", "Level %d: map shows Play" % id)
	map.queue_free()
	await wait_frames(2)

	var level: Node = preload("res://scenes/level.tscn").instantiate()
	add_child(level)
	await wait_frames(3)
	check(level.level_id == id and int(level.level_data.id) == id, "Level %d: level file and id match" % id)
	check(level.level_data.clues.size() == 3 and level.level_data.npcs.size() == 2 and level.level_data.cutscene.size() == 5, "Level %d: 3 clues, 2 NPCs, 5 cutscene steps" % id)
	var markers_ok := true
	for c in level.level_data.clues:
		if level.world.get_node_or_null(str(c.spot)) == null:
			markers_ok = false
	for n in level.level_data.npcs:
		if level.world.get_node_or_null(str(n.spot)) == null:
			markers_ok = false
	check(markers_ok, "Level %d: all clue and NPC markers exist" % id)
	check(level.step == level.Step.CUTSCENE and level.cutscene.playing, "Level %d: cutscene starts" % id)
	check(level.cutscene.figures.size() > 0, "Level %d: cutscene shows figures" % id)

	# Skip the cutscene.
	await tap(KEY_ESCAPE)
	var started := await wait_until(func(): return level.step == level.Step.EXPLORE and level.run_id != "")
	check(started, "Level %d: cutscene skipped and server run started" % id)

	# Place-specific checks.
	if id == 1:
		_check_place(level, "office", "OfficeBody")
		_check_place(level, "trench", "TrenchPit")
		check(level.world.get_node_or_null("Model_map_table") != null or level.world.get_node("MapTop").visible, "Level 1: map table is shown")
		check(level.world.get_node_or_null("Model_scroll_shelf") != null or level.world.get_node("ShelfBack").visible, "Level 1: scroll shelves are shown")
	elif id == 2:
		_check_place(level, "grain_store", "Store")
		check(level.world.get_node_or_null("Model_hero") == null and level.hero.model != null, "Level 2: hero uses the real model")
		check(level.npcs["dhanraj"].model != null and level.npcs["avva"].model != null, "Level 2: NPCs use real models")
	elif id == 3:
		_check_place(level, "canal_gate", "GatePlanks")
		check(level.stone != null and level.world.get_node_or_null("puzzle_stone") != null, "Level 3: flat stone puzzle exists")
		check(not level.stone.clues_ready, "Level 3: stone is not ready before clay and pot")

	# Find all 3 clues with E.
	for c in level.level_data.clues:
		var m: Marker3D = level.world.get_node(str(c.spot))
		level.hero.global_position = m.global_position + Vector3(0, 0.1, 0)
		await wait_frames(10)
		await tap(KEY_E)
		var got := await wait_until(func(): return level.found.has(str(c.id)))
		check(got, "Level %d: E finds clue '%s'" % [id, str(c.id)])
	check(level.found.size() == 3, "Level %d: all 3 clues found" % id)

	if id == 3:
		check(level.stone.clues_ready, "Level 3: stone is ready after clay and pot")
		# Before the puzzle, Karim does not accept the ask-to-look move.
		var km: Marker3D = level.world.get_node("npc_karim")
		level.hero.global_position = km.global_position + Vector3(0, 0.1, 0)
		await wait_frames(10)
		await tap(KEY_E)
		await wait_frames(3)
		var talk: Control = level.talk
		check(talk.visible and talk.npc.npc_id == "karim", "Level 3: Karim opens")
		talk.input.text = main_line
		talk._on_send()
		var answered := await wait_until(func(): return talk.reply_label.text == "Look at what?")
		check(answered and not talk.state["karim"].won, "Level 3: Karim does not agree before the clay puzzle")
		await tap(KEY_ESCAPE)
		await wait_until(func(): return not talk.visible and not get_tree().paused)
		check(level.step == level.Step.EXPLORE, "Level 3: leaving Karim returns to exploring")
		# Puzzle: place clay, pour water, call /puzzle.
		var sm: Marker3D = level.world.get_node("puzzle_stone")
		level.hero.global_position = sm.global_position + Vector3(0, 0.1, 0)
		await wait_frames(10)
		check(level.hero.near == level.stone, "Level 3: hero can use the flat stone")
		await tap(KEY_E)
		await wait_until(func(): return level.stone.stage == 1)
		check(level.stone.stage == 1 and level.stone.clay != null, "Level 3: E places the clay gate on the stone")
		await tap(KEY_E)
		await wait_until(func(): return level.stone.stage == 2)
		check(level.stone.stage == 2 and level.stone.broken != null, "Level 3: E pours water and the clay gate breaks")
		check(not level.stone.can_use(), "Level 3: stone is done after the puzzle")

	# Talk to the main character and win.
	var main_npc: Node = level.npcs[level.main_id]
	level.hero.global_position = main_npc.global_position + Vector3(0, 0.1, 0)
	await wait_frames(10)
	await tap(KEY_E)
	await wait_frames(3)
	var talk2: Control = level.talk
	check(talk2.visible and talk2.npc.npc_id == level.main_id, "Level %d: E opens %s" % [id, level.main_id])
	check(talk2.portrait.model != null, "Level %d: talk screen shows a live portrait" % id)
	talk2.input.text = main_line
	talk2._on_send()
	var won_main := await wait_until(func(): return talk2.state[level.main_id].won)
	check(won_main, "Level %d: main character is won" % id)
	check(talk2.reply_label.text != "" and talk2.heard_label.text.begins_with("You said: "), "Level %d: reply and heard text are shown" % id)
	talk2._on_continue()
	await wait_frames(3)
	check(level.step == level.Step.FLIP, "Level %d: moves to the flip" % id)

	# Talk to the flip character and win.
	var flip_npc: Node = level.npcs[level.flip_id]
	level.hero.global_position = flip_npc.global_position + Vector3(0, 0.1, 0)
	await wait_frames(10)
	await tap(KEY_E)
	await wait_frames(3)
	check(talk2.visible and talk2.npc.npc_id == level.flip_id, "Level %d: E opens %s" % [id, level.flip_id])
	talk2.input.text = flip_line
	talk2._on_send()
	var won_flip := await wait_until(func(): return talk2.state[level.flip_id].won)
	check(won_flip, "Level %d: flip character is won" % id)
	talk2._on_continue()
	var graded := await wait_until(func(): return level.grade.visible, 900)
	check(graded, "Level %d: grade screen appears" % id)
	check(level.grade.letter.text == "S", "Level %d: grade is S (got %s)" % [id, level.grade.letter.text])
	check(level.grade.level_label.text == "LEVEL %d — RESULT" % id, "Level %d: grade shows the right level" % id)
	check(Game.best.get(id, "") == "S", "Level %d: best grade saved" % id)

	# Level endings.
	if id == 1:
		check(level.world.men_out, "Level 1 ending: the men climb out of the trench")
	elif id == 2:
		check(level.world.bridge_fixed_root.visible and not level.world.bridge_broken_root.visible, "Level 2 ending: the bridge is mended")
	elif id == 3:
		check(level.world.work_stopped, "Level 3 ending: the work stops at the gate")

	get_tree().paused = false
	level.queue_free()
	await wait_frames(3)

func _check_place(level: Node, model_name: String, fallback_node: String) -> void:
	var has_model := Models.load_model(model_name) != null
	if has_model:
		check(level.world.get_node_or_null("Model_" + model_name) != null, "Level %d: %s model is used" % [level.level_id, model_name])
	else:
		var fb = level.world.get_node_or_null(fallback_node)
		check(fb != null and fb.visible, "Level %d: %s fallback box is shown (model not made yet)" % [level.level_id, model_name])
