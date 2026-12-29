extends Node
# Offline playback regression. Uses only the existing game/audio/voices WAVs.
# godot --headless --path game res://tools/test_cutscene.tscn
const Player = preload("res://scripts/scene_play.gd")
var fails := 0
var ended := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", message)

func _ready() -> void:
	var cut := Player.new()
	var world := Node3D.new()
	add_child(world)
	add_child(cut)
	var music := AudioServer.get_bus_index("Music")
	Game.music_volume = 64
	Sound.apply_volumes()
	var normal := AudioServer.get_bus_volume_db(music)
	cut.voice_player.finished.connect(func():
		ended += 1
		check(not Sound.ducked and is_equal_approx(AudioServer.get_bus_volume_db(music), normal), "music restored at voice end")
	)
	Game.lang = "en"
	var shots: Array = []
	for level in [1, 2, 3]:
		var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/level_%02d.json" % level))
		shots.append_array(json.cutscene)
	check(shots.size() == 15, "expected 15 shots")
	for shot in shots:
		var id := str(shot.voice)
		var clip := cut._load_voice(id)
		check(clip != null, id + " missing")
		if clip == null:
			continue
		var count := ended
		cut.play([shot], null, world, [])
		check(cut.voice_player.playing and Sound.ducked, id + " voice and music")
		check(is_equal_approx(AudioServer.get_bus_volume_db(music), normal - 8), id + " music volume")
		var expected := maxf(float(shot.sec), clip.get_length() + 0.4)
		check(is_equal_approx(cut.wait_time, expected), id + " duration")
		await cut.finished
		check(ended == count + 1 and cut.wait_done >= expected, id + " finished exactly once before advancing")
		print(id, " voice=", clip.get_length(), " scheduled=", cut.wait_time, " elapsed=", cut.wait_done)
	for lang in ["te", "hi"]:
		Game.lang = lang
		# A later release may include this language. Only test fallback if absent.
		var path: String = Player.VOICE_DIR + str(shots[0].voice) + "_" + lang + ".wav"
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			continue
		var silent: Dictionary = shots[0].duplicate(true)
		silent.sec = 0.1
		cut.play([silent], null, world, [])
		var expected_text := str(silent.text.get(lang, ""))
		if expected_text.is_empty():
			expected_text = silent.text.en
		check(cut.sub_label.visible and cut.sub_label.text == expected_text, lang + " subtitle")
		check(not cut.voice_player.playing and not Sound.ducked and cut.wait_time == 0.1, lang + " no English voice")
		await cut.finished
	Game.lang = "en"
	check(cut._load_voice("missing_clip") == null and cut._load_voice("") == null, "absent voices")
	cut.play(shots, null, world, [])
	var original := cut.voice_player.get_stream_playback()
	cut.play(shots, null, world, [])
	check(cut.voice_player.get_stream_playback() == original, "duplicate play does not restart narration")
	cut.wait_done = cut.wait_time
	await get_tree().process_frame
	await get_tree().process_frame
	check(cut.voice_player.get_stream_playback() == original and cut.voice_player.playing, "audio outlasts frame timer")
	cut.skip_btn.pressed.emit()
	await cut.finished
	check(not cut.voice_player.playing and not Sound.ducked and cut.figures.is_empty(), "skip cleanup")
	cut.play(shots, null, world, [])
	cut.queue_free()
	await get_tree().process_frame
	check(not Sound.ducked, "exit during narration restores music")
	# Allow the mixer to release the interrupted line and sound effects before quitting.
	for player in Sound.sfx_players:
		player.stop()
	await get_tree().create_timer(0.3).timeout
	print("CUTSCENE TEST DONE fails=", fails, " voices=", ended)
	get_tree().quit(1 if fails else 0)
