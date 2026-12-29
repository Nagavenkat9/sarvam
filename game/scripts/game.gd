extends Node
# Global game state: language, settings, unlocked levels, best grades.
# Everything is saved to user://save.cfg with ConfigFile.

const SAVE_PATH := "user://save.cfg"
# Old default and test server addresses. A save that still has one moves to the default.
const OLD_SERVERS := ["http://localhost:8080", "http://localhost:8081", "http://localhost:8095", "http://localhost:5600"]
const DEFAULT_SERVER := "https://who-broke-you.onrender.com"
const LANGS := ["en", "te", "hi"]
const PIXEL_MODES := ["strong", "light", "off"]
# Levels with content in this build.
const EXISTS := [1, 2, 3]

var lang := "en"
var best := {}
var music_volume := 100
var sound_volume := 100
var fullscreen := false
var server_url := DEFAULT_SERVER
var judge := false
var pixel_mode := "light"   # strong 480x270, light 960x540, off full window
var voice_ok := false   # true after the player allows voice once
var welcome_seen := false   # true after the first-run welcome window has opened once
var current_level := 2

func _ready() -> void:
	load_save()
	apply_all()

# --- Saving ---

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	lang = str(cfg.get_value("game", "lang", lang))
	if not LANGS.has(lang):
		lang = "en"
	var saved = cfg.get_value("game", "best", {})
	if saved is Dictionary:
		best = {}
		for k in saved:
			best[int(k)] = str(saved[k])
	music_volume = int(cfg.get_value("settings", "music", music_volume))
	sound_volume = int(cfg.get_value("settings", "sound", sound_volume))
	fullscreen = bool(cfg.get_value("settings", "fullscreen", fullscreen))
	server_url = str(cfg.get_value("settings", "server", server_url))
	judge = bool(cfg.get_value("settings", "judge", judge))
	pixel_mode = str(cfg.get_value("settings", "pixel", pixel_mode))
	welcome_seen = bool(cfg.get_value("game", "welcome_seen", welcome_seen))
	if not PIXEL_MODES.has(pixel_mode):
		pixel_mode = "light"
	if server_url.strip_edges() == "" or OLD_SERVERS.has(server_url):
		server_url = DEFAULT_SERVER

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "lang", lang)
	cfg.set_value("game", "best", best)
	cfg.set_value("game", "welcome_seen", welcome_seen)
	cfg.set_value("settings", "music", music_volume)
	cfg.set_value("settings", "sound", sound_volume)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "server", server_url)
	cfg.set_value("settings", "judge", judge)
	cfg.set_value("settings", "pixel", pixel_mode)
	cfg.save(SAVE_PATH)

# --- Settings ---

func apply_all() -> void:
	apply_audio()
	apply_fullscreen()
	apply_server()

func apply_audio() -> void:
	var snd := get_node_or_null("/root/Sound")
	if snd != null:
		snd.apply_volumes()
		return
	for pair in [["Music", music_volume], ["Sound", sound_volume]]:
		var idx := AudioServer.get_bus_index(pair[0])
		if idx != -1:
			var v := clampf(float(pair[1]) / 100.0, 0.0, 1.0)
			AudioServer.set_bus_mute(idx, v <= 0.001)
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))

func apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)

func apply_server() -> void:
	Api.base_url = server_url

func set_lang(code: String) -> void:
	if LANGS.has(code):
		lang = code
		save()

func set_music_volume(v: int) -> void:
	music_volume = clampi(v, 0, 100)
	apply_audio()
	save()

func set_sound_volume(v: int) -> void:
	sound_volume = clampi(v, 0, 100)
	apply_audio()
	save()

func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply_fullscreen()
	save()

func set_server_url(url: String) -> void:
	var u := url.strip_edges()
	while u.ends_with("/"):
		u = u.substr(0, u.length() - 1)
	if u == "":
		u = DEFAULT_SERVER
	if not u.begins_with("http://") and not u.begins_with("https://"):
		u = "http://" + u
	server_url = u
	apply_server()
	save()

func set_judge(on: bool) -> void:
	judge = on
	save()

func set_pixel_mode(mode: String) -> void:
	if PIXEL_MODES.has(mode):
		pixel_mode = mode
		save()

func pixel_size() -> Vector2i:
	if pixel_mode == "strong":
		return Vector2i(480, 270)
	if pixel_mode == "off":
		var s := get_window().size
		return Vector2i(maxi(320, s.x), maxi(180, s.y))
	return Vector2i(960, 540)

# --- Grades and unlocking ---

func save_grade(level: int, grade: String) -> void:
	var old: String = str(best.get(level, ""))
	if old == "" or _rank(grade) > _rank(old):
		best[level] = grade
	save()

func _rank(grade: String) -> int:
	return "DCBAS".find(grade)

func level_exists(id: int) -> bool:
	return EXISTS.has(id)

func is_unlocked(id: int) -> bool:
	if judge and level_exists(id):
		return true
	if id == 1 or id == 2:
		return true
	if id == 3 or id == 4:
		return best.has(1) and best.has(2)
	if id == 5 or id == 6:
		return _rank(str(best.get(3, ""))) >= 2 and _rank(str(best.get(4, ""))) >= 2
	return false

func unlock_text(id: int) -> String:
	if id == 3 or id == 4:
		return "Finish Levels 1 and 2"
	if id == 5 or id == 6:
		return "Finish Levels 3 and 4 with B or better"
	return ""
