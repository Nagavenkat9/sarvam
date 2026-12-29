extends Node
# Records the microphone while held. On release, turns the WAV into base64.
# The Mic bus is muted so the player never hears themselves.

signal started
signal tick(seconds: float)
signal recorded(wav_b64: String)
signal failed(say: String)
signal stopped

const Strings = preload("res://ui/xp_strings.gd")
const BUS := "Mic"
const MAX_SEC := 15.0
const MIN_SEC := 0.5
const TEMP_FILE := "user://mic_rec.wav"
const NO_MIC := "No microphone found. You can still type."
const TOO_SHORT := "Hold V while you speak."

var effect: AudioEffectRecord = null
var player: AudioStreamPlayer
var recording := false
var elapsed := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_bus()
	player = AudioStreamPlayer.new()
	player.name = "MicPlayer"
	player.bus = BUS
	add_child(player)

func _setup_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, "Master")
	# Muted so the player never hears themselves.
	AudioServer.set_bus_mute(idx, true)
	for i in AudioServer.get_bus_effect_count(idx):
		var fx := AudioServer.get_bus_effect(idx, i)
		if fx is AudioEffectRecord:
			effect = fx
			break
	if effect == null:
		effect = AudioEffectRecord.new()
		effect.format = AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(idx, effect)

func has_mic() -> bool:
	if effect == null:
		return false
	if AudioServer.get_driver_name() == "Dummy":
		return false
	# "Default" alone means no real input device is plugged in.
	for d in AudioServer.get_input_device_list():
		if str(d) != "Default":
			return true
	return false

func start() -> bool:
	if recording:
		return false
	if not has_mic():
		failed.emit(Strings.T("no_mic"))
		return false
	player.stream = AudioStreamMicrophone.new()
	player.play()
	effect.set_recording_active(true)
	recording = true
	elapsed = 0.0
	started.emit()
	return true

func stop() -> void:
	if not recording:
		return
	recording = false
	var wav: AudioStreamWAV = null
	if effect.is_recording_active():
		wav = effect.get_recording()
		effect.set_recording_active(false)
	player.stop()
	stopped.emit()
	_finish(wav)

func _finish(wav: AudioStreamWAV) -> void:
	if wav == null or wav.data.is_empty():
		failed.emit(Strings.T("no_mic"))
		return
	if wav.get_length() < MIN_SEC:
		failed.emit(Strings.T("mic_too_short"))
		return
	var err := wav.save_to_wav(TEMP_FILE)
	if err != OK:
		failed.emit(Strings.T("mic_save_failed"))
		return
	var bytes := FileAccess.get_file_as_bytes(TEMP_FILE)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_FILE))
	if bytes.is_empty():
		failed.emit(Strings.T("mic_save_failed"))
		return
	recorded.emit(Marshalls.raw_to_base64(bytes))

func cancel() -> void:
	if not recording:
		return
	recording = false
	effect.set_recording_active(false)
	player.stop()
	stopped.emit()

func _process(delta: float) -> void:
	if not recording:
		return
	elapsed += delta
	tick.emit(elapsed)
	if elapsed >= MAX_SEC:
		stop()

func _exit_tree() -> void:
	cancel()
