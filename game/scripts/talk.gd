extends Control
# The conversation screen: type or hold V to speak, see replies, hear them when voiced.

signal won(npc_id: String)
signal closed
signal restarted(patience: int)
signal limit_hit(say: String)
signal expired

const UiStyle = preload("res://scripts/ui_style.gd")
const Mic = preload("res://scripts/mic.gd")
const CONSENT_TEXT := "Your voice is sent to our server and to Sarvam to understand your words. We do not save it."
const MOOD_COLORS := {
	"calm": Color(0.5, 0.5, 0.54),
	"happy": Color(0.45, 0.6, 0.45),
	"angry": Color(0.68, 0.38, 0.34),
	"sad": Color(0.4, 0.48, 0.62),
	"thinking": Color(0.62, 0.56, 0.38),
}

var npc: Node = null
var run_id := ""
var max_patience := 5
var patience := 5
var waiting := false
var state := {}   # npc_id -> {reply, heard, mood, hint, patience, won, lost, log}

var mic: Node
var voice_player: AudioStreamPlayer
var voice_serial := 0
var recording := false
var rec_time := 0.0

var portrait: ColorRect
var portrait_name: Label
var name_label: Label
var mood_label: Label
var lamps: Control
var hint_label: Label
var scroll: ScrollContainer
var history_box: VBoxContainer
var reply_name: Label
var reply_label: Label
var heard_label: Label
var note_label: Label
var rec_box: HBoxContainer
var rec_dot: Panel
var rec_label: Label
var input: LineEdit
var send_btn: Button
var speak_btn: Button
var restart_btn: Button
var continue_btn: Button
var consent: Control

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	mic = Mic.new()
	mic.name = "Mic"
	add_child(mic)
	mic.started.connect(_on_mic_started)
	mic.tick.connect(_on_mic_tick)
	mic.recorded.connect(_on_mic_recorded)
	mic.failed.connect(_on_mic_failed)
	mic.stopped.connect(_on_mic_stopped)
	voice_player = AudioStreamPlayer.new()
	voice_player.name = "Voice"
	add_child(voice_player)
	_build()
	_build_consent()

func _build() -> void:
	theme = UiStyle.make_theme()

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.04, 0.05, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	margin.add_child(row)

	# Left: the character box, name and mood.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	left.add_theme_constant_override("separation", 12)
	row.add_child(left)

	portrait = ColorRect.new()
	portrait.custom_minimum_size = Vector2(300, 340)
	portrait.color = MOOD_COLORS["calm"]
	left.add_child(portrait)
	portrait_name = _label("", 30, Color(0.12, 0.12, 0.14))
	portrait_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	portrait.add_child(portrait_name)
	name_label = _label("", 30, Color(0.95, 0.93, 0.88))
	left.add_child(name_label)
	mood_label = _label("Mood: calm", 20, Color(0.75, 0.75, 0.8))
	left.add_child(mood_label)
	left.add_child(_label("Grey box placeholder.\nThe model comes in step 6.", 15, Color(0.5, 0.5, 0.55)))

	# Right: patience, history, reply and input.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	right.add_child(top)
	top.add_child(_label("Patience", 20, Color(0.85, 0.85, 0.88)))
	lamps = preload("res://scripts/lamps.gd").new()
	lamps.custom_minimum_size = Vector2(250, 48)
	top.add_child(lamps)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	top.add_child(_label("Esc — leave", 16, Color(0.6, 0.6, 0.65)))

	hint_label = _label("", 19, Color(1.0, 0.78, 0.35))
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.visible = false
	right.add_child(hint_label)

	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	history_box = VBoxContainer.new()
	history_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_box.add_theme_constant_override("separation", 8)
	scroll.add_child(history_box)

	var reply_panel := _panel(Color(0.11, 0.11, 0.13, 0.95))
	right.add_child(reply_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	reply_panel.add_child(rv)
	reply_name = _label("", 22, Color(0.95, 0.85, 0.6))
	rv.add_child(reply_name)
	reply_label = _label("", 24, Color(0.96, 0.95, 0.92))
	reply_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reply_label.custom_minimum_size = Vector2(0, 64)
	rv.add_child(reply_label)
	heard_label = _label("", 16, Color(0.62, 0.62, 0.68))
	heard_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(heard_label)
	note_label = _label("", 18, Color(1.0, 0.78, 0.35))
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.visible = false
	rv.add_child(note_label)

	# Clear recording light: red dot and a running timer.
	rec_box = HBoxContainer.new()
	rec_box.add_theme_constant_override("separation", 8)
	rec_box.visible = false
	rv.add_child(rec_box)
	rec_dot = Panel.new()
	rec_dot.custom_minimum_size = Vector2(16, 16)
	rec_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dot_style := StyleBoxFlat.new()
	dot_style.bg_color = Color(1.0, 0.18, 0.18)
	dot_style.set_corner_radius_all(8)
	rec_dot.add_theme_stylebox_override("panel", dot_style)
	rec_box.add_child(rec_dot)
	rec_label = _label("Recording…", 19, Color(1.0, 0.4, 0.4))
	rec_box.add_child(rec_label)

	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 10)
	rv.add_child(input_row)
	input = LineEdit.new()
	input.placeholder_text = "Type your reply..."
	input.max_length = 300
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.custom_minimum_size = Vector2(0, 44)
	input.text_submitted.connect(_on_submit)
	input_row.add_child(input)
	send_btn = Button.new()
	send_btn.text = "Send"
	send_btn.custom_minimum_size = Vector2(90, 44)
	send_btn.pressed.connect(_on_send)
	input_row.add_child(send_btn)
	speak_btn = Button.new()
	speak_btn.text = "Hold to speak (V)"
	speak_btn.custom_minimum_size = Vector2(190, 44)
	speak_btn.focus_mode = Control.FOCUS_NONE
	speak_btn.button_down.connect(_on_speak_down)
	speak_btn.button_up.connect(_on_speak_up)
	input_row.add_child(speak_btn)

	var bottom := HBoxContainer.new()
	rv.add_child(bottom)
	bottom.add_child(_label("Hold V or hold the button to speak. You can type instead.", 15, Color(0.55, 0.55, 0.6)))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(sp2)
	restart_btn = Button.new()
	restart_btn.text = "Restart conversation"
	restart_btn.visible = false
	restart_btn.pressed.connect(_on_restart)
	bottom.add_child(restart_btn)
	continue_btn = Button.new()
	continue_btn.text = "Continue"
	continue_btn.visible = false
	continue_btn.pressed.connect(_on_continue)
	bottom.add_child(continue_btn)

func _build_consent() -> void:
	consent = Control.new()
	consent.name = "Consent"
	consent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	consent.visible = false
	add_child(consent)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	consent.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	consent.add_child(center)
	var panel := _panel(Color(0.12, 0.12, 0.15, 0.99))
	panel.custom_minimum_size = Vector2(640, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)
	v.add_child(_label("Use your voice?", 26, Color(1.0, 0.85, 0.55)))
	var body := _label(CONSENT_TEXT, 21, Color(0.95, 0.94, 0.9))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var type_btn := Button.new()
	type_btn.text = "Type instead"
	type_btn.custom_minimum_size = Vector2(150, 44)
	type_btn.pressed.connect(_on_consent_no)
	row.add_child(type_btn)
	var ok_btn := Button.new()
	ok_btn.text = "Allow voice"
	ok_btn.custom_minimum_size = Vector2(150, 44)
	ok_btn.pressed.connect(_on_consent_yes)
	row.add_child(ok_btn)

func _label(text: String, size: int, color: Color) -> Label:
	return UiStyle.label(text, size, color)

func _panel(color: Color) -> PanelContainer:
	return UiStyle.panel(color)

# --- Opening and drawing ---

func open(npc_node: Node, run: String, max_p: int) -> void:
	_stop_voice()
	mic.cancel()
	consent.visible = false
	npc = npc_node
	run_id = run
	max_patience = max_p
	if not state.has(npc.npc_id):
		state[npc.npc_id] = {
			"reply": npc.greet,
			"heard": "",
			"mood": "calm",
			"hint": "",
			"patience": max_p,
			"won": false,
			"lost": false,
			"log": [],
		}
	waiting = false
	visible = true
	input.text = ""
	_refresh()
	if not state[npc.npc_id].won and not state[npc.npc_id].lost:
		input.grab_focus()

func _refresh() -> void:
	var st: Dictionary = state[npc.npc_id]
	patience = int(st.patience)
	name_label.text = npc.display_name
	portrait_name.text = npc.display_name
	portrait.color = MOOD_COLORS.get(st.mood, MOOD_COLORS["calm"])
	mood_label.text = "Mood: " + str(st.mood)
	lamps.total = max_patience
	lamps.lit = int(st.patience)
	hint_label.text = str(st.hint)
	hint_label.visible = str(st.hint) != ""
	reply_name.text = npc.display_name
	reply_label.text = str(st.reply)
	heard_label.text = "You said: " + str(st.heard)
	heard_label.visible = str(st.heard) != ""
	_rebuild_log()
	if st.won:
		input.editable = false
		send_btn.disabled = true
		speak_btn.disabled = true
		restart_btn.visible = false
		continue_btn.visible = true
		note_label.text = "Agreed. Press Continue."
		note_label.visible = true
	elif st.lost:
		input.editable = false
		send_btn.disabled = true
		speak_btn.disabled = true
		continue_btn.visible = false
		restart_btn.visible = true
		restart_btn.disabled = false
		note_label.text = "Patience is gone. Restart the conversation. Your clues are kept."
		note_label.visible = true
	else:
		input.editable = not waiting
		send_btn.disabled = waiting
		speak_btn.disabled = waiting
		restart_btn.visible = false
		continue_btn.visible = false
		if not mic.has_mic():
			note_label.text = "No microphone found. You can still type."
			note_label.visible = true
		else:
			note_label.visible = false

func _rebuild_log() -> void:
	for child in history_box.get_children():
		history_box.remove_child(child)
		child.queue_free()
	var st: Dictionary = state[npc.npc_id]
	for entry in st.log:
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if entry.who == "you":
			l.text = "You said: " + str(entry.text)
			l.add_theme_font_size_override("font_size", 16)
			l.add_theme_color_override("font_color", Color(0.6, 0.6, 0.66))
		else:
			l.text = npc.display_name + ": " + str(entry.text)
			l.add_theme_font_size_override("font_size", 19)
			l.add_theme_color_override("font_color", Color(0.9, 0.9, 0.88))
		history_box.add_child(l)
	_scroll_to_bottom()

func _scroll_to_bottom() -> void:
	await get_tree().process_frame
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)

# --- Sending and buttons ---

func _set_busy(busy: bool) -> void:
	waiting = busy
	if busy:
		input.editable = false
		send_btn.disabled = true
		speak_btn.disabled = true

func _on_submit(_text: String) -> void:
	_on_send()

func _on_send() -> void:
	if waiting or npc == null:
		return
	var st: Dictionary = state[npc.npc_id]
	if st.won or st.lost:
		return
	var text := input.text.strip_edges()
	if text == "":
		return
	if mic.recording:
		mic.cancel()
	_set_busy(true)
	input.text = ""
	reply_label.text = npc.display_name + " is thinking…"
	_stop_voice()
	var res: Dictionary = await Api.talk(run_id, npc.npc_id, text)
	waiting = false
	if not visible or npc == null:
		return
	_after_reply(res, text)

func _send_voice(wav_b64: String) -> void:
	if waiting or npc == null or wav_b64 == "":
		return
	var st: Dictionary = state[npc.npc_id]
	if st.won or st.lost:
		return
	_set_busy(true)
	reply_label.text = npc.display_name + " is thinking…"
	_stop_voice()
	var res: Dictionary = await Api.talk_voice(run_id, npc.npc_id, wav_b64)
	waiting = false
	if not visible or npc == null:
		return
	_after_reply(res, "")

func _after_reply(res: Dictionary, typed: String) -> void:
	var st: Dictionary = state[npc.npc_id]
	if not res.ok:
		_refresh()
		if res.error == "limit":
			_stop_voice()
			limit_hit.emit(res.say)
		elif res.error == "no_run":
			_stop_voice()
			expired.emit()
		else:
			note_label.text = res.say
			note_label.visible = true
			input.grab_focus()
		return
	var d: Dictionary = res.data
	st.patience = int(d.get("patience", st.patience))
	st.mood = str(d.get("mood", "calm"))
	st.reply = str(d.get("reply", ""))
	st.heard = str(d.get("heard", typed))
	st.hint = str(d.get("hint", ""))
	st.won = bool(d.get("won", false))
	st.lost = bool(d.get("lost", false))
	st.log.append({"who": "you", "text": st.heard})
	st.log.append({"who": "npc", "text": st.reply})
	_refresh()
	# Show the text first, then fetch and play the voice.
	var voice_id := str(d.get("voice_id", ""))
	if voice_id != "":
		_play_voice(voice_id)
	if not st.won and not st.lost:
		input.grab_focus()

# --- Reply voice ---

func _play_voice(voice_id: String) -> void:
	_stop_voice()
	var my := voice_serial
	var res: Dictionary = await Api.voice(voice_id)
	if my != voice_serial or not visible or not res.ok:
		return
	var bytes: PackedByteArray = res.bytes
	if bytes.size() < 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return
	var wav := AudioStreamWAV.load_from_buffer(bytes)
	if wav == null:
		return
	voice_player.stream = wav
	voice_player.play()

func _stop_voice() -> void:
	voice_serial += 1
	if voice_player != null:
		voice_player.stop()
		voice_player.stream = null

# --- Microphone ---

func _on_speak_down() -> void:
	if waiting or npc == null or mic.recording:
		return
	var st: Dictionary = state[npc.npc_id]
	if st.won or st.lost:
		return
	if consent.visible:
		return
	if not Game.voice_ok:
		_show_consent()
		return
	if not mic.has_mic():
		_show_note("No microphone found. You can still type.")
		return
	_stop_voice()
	mic.start()

func _on_speak_up() -> void:
	if mic.recording:
		mic.stop()

func _on_mic_started() -> void:
	recording = true
	rec_time = 0.0
	rec_box.visible = true
	rec_label.text = "Recording… 0.0 s / 15 s — release to send"
	note_label.visible = false

func _on_mic_tick(seconds: float) -> void:
	rec_label.text = "Recording… %.1f s / 15 s — release to send" % seconds

func _on_mic_stopped() -> void:
	recording = false
	rec_box.visible = false

func _on_mic_recorded(wav_b64: String) -> void:
	_send_voice(wav_b64)

func _on_mic_failed(say: String) -> void:
	_show_note(say)

func _show_note(say: String) -> void:
	note_label.text = say
	note_label.visible = true

func _show_consent() -> void:
	consent.visible = true
	input.release_focus()

func _on_consent_yes() -> void:
	Game.voice_ok = true
	consent.visible = false
	_show_note("Voice is on. Hold V or the button while you speak.")
	input.grab_focus()

func _on_consent_no() -> void:
	consent.visible = false
	input.grab_focus()

# --- Restart, continue, close ---

func _on_restart() -> void:
	if waiting or npc == null:
		return
	_stop_voice()
	mic.cancel()
	_set_busy(true)
	restart_btn.disabled = true
	var res: Dictionary = await Api.retry(run_id, npc.npc_id)
	waiting = false
	if not visible or npc == null:
		return
	if not res.ok:
		_refresh()
		restart_btn.disabled = false
		if res.error == "limit":
			limit_hit.emit(res.say)
		elif res.error == "no_run":
			expired.emit()
		else:
			note_label.text = res.say
			note_label.visible = true
		return
	var st: Dictionary = state[npc.npc_id]
	st.patience = int(res.data.get("patience", max_patience))
	st.lost = false
	st.won = false
	st.hint = ""
	st.mood = "calm"
	st.reply = npc.greet
	st.heard = ""
	st.log = []
	restarted.emit(st.patience)
	_refresh()
	input.grab_focus()

func _on_continue() -> void:
	if npc == null:
		return
	var st: Dictionary = state[npc.npc_id]
	if not st.won:
		return
	var id: String = npc.npc_id
	_stop_voice()
	mic.cancel()
	visible = false
	won.emit(id)

func _process(delta: float) -> void:
	if not visible or not recording:
		return
	rec_time += delta
	rec_dot.modulate.a = 0.35 + 0.65 * absf(sin(rec_time * 6.0))

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if key.echo:
		return
	if key.physical_keycode != KEY_V and key.keycode != KEY_V:
		return
	if key.pressed:
		if _v_types():
			return
		get_viewport().set_input_as_handled()
		_on_speak_down()
	elif mic.recording:
		get_viewport().set_input_as_handled()
		_on_speak_up()

func _v_types() -> bool:
	# V is a letter only when the text box is focused and already has text.
	return input.has_focus() and input.editable and input.text != ""

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if consent.visible:
			consent.visible = false
			input.grab_focus()
			return
		if waiting or npc == null:
			return
		var st: Dictionary = state[npc.npc_id]
		if st.won:
			_on_continue()
			return
		_stop_voice()
		mic.cancel()
		visible = false
		closed.emit()

func _exit_tree() -> void:
	_stop_voice()
