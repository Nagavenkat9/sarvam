extends Node
# Sound manager. Plays the WAV files in res://audio/sfx and res://audio/music by the
# names in sound/README.md when they exist; missing files are skipped silently.

const SFX_DIR := "res://audio/sfx/"
const MUSIC_DIR := "res://audio/music/"
const LOOP_MUSIC := ["village_loop", "tension_loop", "menu_theme"]
const LOOP_AMBIENT := ["water_loop", "wind_loop", "crickets_loop"]
const FOOTSTEPS := ["footstep_dirt_1", "footstep_dirt_2", "footstep_dirt_3", "footstep_dirt_4"]
const BIRDS := ["birds_1", "birds_2", "birds_3"]

var music_player: AudioStreamPlayer
var sfx_players: Array = []
var ambient_players := {}
var current_music := ""
var ducked := false
var birds_on := false
var bird_timer := 3.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	music_player = AudioStreamPlayer.new()
	music_player.name = "Music"
	music_player.bus = "Music"
	add_child(music_player)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		p.bus = "Sound"
		add_child(p)
		sfx_players.append(p)
	rng.seed = 11
	apply_volumes()

func _ensure_buses() -> void:
	for bus_name in ["Music", "Sound"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func _load_stream(dir: String, stream_name: String) -> AudioStream:
	var path := dir + stream_name + ".wav"
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is AudioStream:
			return res
	if FileAccess.file_exists(path):
		var wav := AudioStreamWAV.load_from_file(path)
		if wav != null:
			return wav
	return null

func apply_volumes() -> void:
	var m_idx := AudioServer.get_bus_index("Music")
	if m_idx != -1:
		var mv := clampf(float(Game.music_volume) / 100.0, 0.0, 1.0)
		AudioServer.set_bus_mute(m_idx, mv <= 0.001)
		var db := linear_to_db(maxf(mv, 0.001))
		if ducked:
			db -= 8.0
		AudioServer.set_bus_volume_db(m_idx, db)
	var s_idx := AudioServer.get_bus_index("Sound")
	if s_idx != -1:
		var sv := clampf(float(Game.sound_volume) / 100.0, 0.0, 1.0)
		AudioServer.set_bus_mute(s_idx, sv <= 0.001)
		AudioServer.set_bus_volume_db(s_idx, linear_to_db(maxf(sv, 0.001)))

func duck_music(on: bool) -> void:
	if ducked == on:
		return
	ducked = on
	apply_volumes()

# --- One-shot effects ---

func play_sfx(sfx_name: String, volume_db := 0.0, pitch := 1.0) -> void:
	var stream := _load_stream(SFX_DIR, sfx_name)
	if stream == null:
		return
	for p in sfx_players:
		var pl := p as AudioStreamPlayer
		if not pl.playing:
			pl.stream = stream
			pl.volume_db = volume_db
			pl.pitch_scale = pitch
			pl.play()
			return
	var first := sfx_players[0] as AudioStreamPlayer
	first.stream = stream
	first.volume_db = volume_db
	first.pitch_scale = pitch
	first.play()

func footstep() -> void:
	play_sfx(FOOTSTEPS[rng.randi_range(0, FOOTSTEPS.size() - 1)], -9.0, rng.randf_range(0.94, 1.06))

# --- Music ---

func play_music(music_name: String) -> void:
	if music_name == current_music and music_player.playing:
		return
	var stream := _load_stream(MUSIC_DIR, music_name)
	if stream == null:
		stop_music()
		return
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if LOOP_MUSIC.has(music_name):
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	current_music = music_name
	music_player.stream = stream
	music_player.volume_db = 0.0
	music_player.play()

func stop_music() -> void:
	current_music = ""
	music_player.stop()
	music_player.stream = null

# --- Ambience loops ---

func start_ambient(amb_name: String, volume_db := -12.0) -> void:
	if ambient_players.has(amb_name):
		return
	var stream := _load_stream(SFX_DIR, amb_name)
	if stream == null:
		return
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	var p := AudioStreamPlayer.new()
	p.name = "Amb_" + amb_name
	p.bus = "Sound"
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	p.play()
	ambient_players[amb_name] = p

func stop_ambient(amb_name: String) -> void:
	if ambient_players.has(amb_name):
		var p: AudioStreamPlayer = ambient_players[amb_name]
		p.stop()
		p.queue_free()
		ambient_players.erase(amb_name)

func stop_all_ambient() -> void:
	for k in ambient_players.keys():
		stop_ambient(k)

func start_birds() -> void:
	birds_on = true
	bird_timer = 2.0

func stop_birds() -> void:
	birds_on = false

func _process(delta: float) -> void:
	if not birds_on:
		return
	bird_timer -= delta
	if bird_timer <= 0.0:
		bird_timer = rng.randf_range(5.0, 10.0)
		play_sfx(BIRDS[rng.randi_range(0, BIRDS.size() - 1)], -14.0, rng.randf_range(0.92, 1.08))
