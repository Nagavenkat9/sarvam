extends Control
# The conversation screen. Typed text only for now (voice comes in step 4).

signal won(npc_id: String)
signal closed
signal restarted(patience: int)
signal limit_hit(say: String)
signal expired

const UiStyle = preload("res://scripts/ui_style.gd")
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
var input: LineEdit
var send_btn: Button
var restart_btn: Button
var continue_btn: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()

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
	send_btn.custom_minimum_size = Vector2(110, 44)
	send_btn.pressed.connect(_on_send)
	input_row.add_child(send_btn)

	var bottom := HBoxContainer.new()
	rv.add_child(bottom)
	bottom.add_child(_label("Typed text only for now. Voice comes in step 4.", 15, Color(0.55, 0.55, 0.6)))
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

func _label(text: String, size: int, color: Color) -> Label:
	return UiStyle.label(text, size, color)

func _panel(color: Color) -> PanelContainer:
	return UiStyle.panel(color)

# --- Opening and drawing ---

func open(npc_node: Node, run: String, max_p: int) -> void:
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
		restart_btn.visible = false
		continue_btn.visible = true
		note_label.text = "Agreed. Press Continue."
		note_label.visible = true
	elif st.lost:
		input.editable = false
		send_btn.disabled = true
		continue_btn.visible = false
		restart_btn.visible = true
		restart_btn.disabled = false
		note_label.text = "Patience is gone. Restart the conversation. Your clues are kept."
		note_label.visible = true
	else:
		input.editable = true
		send_btn.disabled = false
		restart_btn.visible = false
		continue_btn.visible = false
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
	waiting = true
	input.text = ""
	input.editable = false
	send_btn.disabled = true
	reply_label.text = npc.display_name + " is thinking…"
	var res: Dictionary = await Api.talk(run_id, npc.npc_id, text)
	waiting = false
	if not visible or npc == null:
		return
	if not res.ok:
		_refresh()
		if res.error == "limit":
			limit_hit.emit(res.say)
		elif res.error == "no_run":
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
	st.heard = str(d.get("heard", text))
	st.hint = str(d.get("hint", ""))
	st.won = bool(d.get("won", false))
	st.lost = bool(d.get("lost", false))
	st.log.append({"who": "you", "text": st.heard})
	st.log.append({"who": "npc", "text": st.reply})
	_refresh()
	if not st.won and not st.lost:
		input.grab_focus()

func _on_restart() -> void:
	if waiting or npc == null:
		return
	waiting = true
	restart_btn.disabled = true
	var res: Dictionary = await Api.retry(run_id, npc.npc_id)
	waiting = false
	if not visible or npc == null:
		return
	if not res.ok:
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
	visible = false
	won.emit(id)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if waiting or npc == null:
			return
		var st: Dictionary = state[npc.npc_id]
		if st.won:
			_on_continue()
			return
		visible = false
		closed.emit()
