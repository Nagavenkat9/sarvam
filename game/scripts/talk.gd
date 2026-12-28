extends Control
# The conversation screen: an early-2000s instant messenger window over the softly
# blurred place. Type or hold V to speak, see replies, hear them when voiced.

signal won(npc_id: String)
signal closed
signal restarted(patience: int)
signal limit_hit(say: String)
signal expired

const Kit = preload("res://ui/xp_kit.gd")
const Mic = preload("res://scripts/mic.gd")
const Portrait = preload("res://scripts/portrait.gd")
const Lamps = preload("res://scripts/lamps.gd")
const CONSENT_TEXT := "Your voice is sent to our server and to Sarvam to understand your words. We do not save it."
const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur = 2.6;
uniform vec3 tint : source_color = vec3(0.08, 0.1, 0.16);
uniform float darkness = 0.34;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * blur;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb * 0.2;
	c += texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb * 0.1;
	c += texture(screen_tex, SCREEN_UV - vec2(px.x, 0.0)).rgb * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb * 0.1;
	c += texture(screen_tex, SCREEN_UV - vec2(0.0, px.y)).rgb * 0.1;
	c += texture(screen_tex, SCREEN_UV + px).rgb * 0.1;
	c += texture(screen_tex, SCREEN_UV - px).rgb * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(px.x, -px.y)).rgb * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(-px.x, px.y)).rgb * 0.1;
	COLOR = vec4(mix(c, tint, darkness), 1.0);
}
"""

class MicButton extends Button:
	var hovered := false
	var _down := false
	var recording := false

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(64, 64)
		tooltip_text = Kit.T("hold_to_speak")
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(func(): hovered = true; queue_redraw())
		mouse_exited.connect(func(): hovered = false; _down = false; queue_redraw())
		button_down.connect(func(): _down = true; queue_redraw())
		button_up.connect(func(): _down = false; queue_redraw())

	func _draw() -> void:
		var c := size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 1.0
		draw_circle(c + Vector2(0, 1.5), r, Color(0, 0, 0, 0.25))
		var top := Color("#8FE08A")
		var mid := Color("#3C9A3C")
		var bot := Color("#1E6B2A")
		var edge := Color("#144A1C")
		if disabled:
			top = Color("#E0E0E0")
			mid = Color("#B8B8B8")
			bot = Color("#909090")
			edge = Color("#6A6A6A")
		elif _down or recording:
			top = Color("#FF9A8A")
			mid = Color("#D9533F")
			bot = Color("#A82A1E")
			edge = Color("#6E140C")
		elif hovered:
			top = Color("#B4F5A8")
			mid = Color("#4FB84F")
			bot = Color("#2A7D34")
			edge = Color("#144A1C")
		draw_circle(c, r, edge)
		draw_circle(c, r - 2.0, bot)
		draw_circle(c, r - 4.0, mid)
		draw_circle(c + Vector2(0, -r * 0.18), r * 0.72, top.lerp(mid, 0.35))
		draw_circle(c + Vector2(0, -r * 0.36), r * 0.46, top)
		draw_arc(c, r - 6.0, PI * 1.1, PI * 1.9, 20, Color(1, 1, 1, 0.35), 2.0, true)
		Kit.draw_icon(self, "mic", Rect2(c - Vector2(26, 26), Vector2(52, 52)), {"color": Color.WHITE})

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

var win: Control
var portrait: Control
var name_label: Label
var mood_label: Label
var mood_dot: Control
var patience_label: Label
var lamps: Control
var hint_label: Label
var pm_label: Label
var scroll: ScrollContainer
var history_box: VBoxContainer
var reply_strip: PanelContainer
var reply_name: Label
var reply_label: Label
var heard_label: Label
var note_row: HBoxContainer
var note_icon: Control
var note_label: Label
var rec_box: HBoxContainer
var rec_dot: Control
var rec_label: Label
var level_meter: Control
var input: LineEdit
var send_btn: Button
var speak_btn: Button
var restart_btn: Button
var continue_btn: Button
var consent: Control
var consent_text_label: Label
var consent_yes_btn: Button
var consent_no_btn: Button
var err_box: Control = null
var tick_balloon: Control = null
var _shake_tween: Tween = null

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
	voice_player.finished.connect(func(): Sound.duck_music(false))
	_build()
	_build_consent()
	resized.connect(_layout)

func _build() -> void:
	theme = Kit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Softly blurred view of the real place behind the talk.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var blur := ColorRect.new()
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bm := ShaderMaterial.new()
	var bsh := Shader.new()
	bsh.code = BLUR_SHADER
	bm.shader = bsh
	blur.material = bm
	add_child(blur)

	win = Kit.window(Kit.T("talk_title"), {"size": Vector2(1000, 610), "icon": "messenger", "pad": 12})
	win.closed.connect(_on_close_requested)
	add_child(win)
	win.content.add_theme_constant_override("separation", 8)

	# --- Contact card header ---
	var header := PanelContainer.new()
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color("#E4EEFA")
	hsb.border_color = Kit.C_INPUT_BORDER
	hsb.set_border_width_all(1)
	hsb.set_corner_radius_all(3)
	hsb.set_content_margin_all(8)
	header.add_theme_stylebox_override("panel", hsb)
	win.content.add_child(header)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 12)
	header.add_child(hrow)
	portrait = Portrait.new()
	portrait.custom_minimum_size = Vector2(132, 150)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hrow.add_child(portrait)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	hrow.add_child(info)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	info.add_child(top_row)
	name_label = Kit.label("", 16, Color("#0A246A"), true)
	top_row.add_child(name_label)
	var sp0 := Kit.spacer(0, 0)
	sp0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(sp0)
	mood_dot = Kit.status_light(Color("#2E9E3E"), 12.0)
	mood_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(mood_dot)
	mood_label = Kit.label("Online", 13, Color("#2E9E3E"), true)
	top_row.add_child(mood_label)
	var sp1 := Kit.spacer(10, 0)
	top_row.add_child(sp1)
	top_row.add_child(Kit.label(Kit.T("esc_leave"), 12, Kit.C_DIM))
	var pat_row := HBoxContainer.new()
	pat_row.add_theme_constant_override("separation", 8)
	info.add_child(pat_row)
	var pat_lbl := Kit.label(Kit.T("patience"), 13, Kit.C_TEXT, true)
	pat_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pat_row.add_child(pat_lbl)
	lamps = Lamps.new()
	lamps.custom_minimum_size = Vector2(200, 24)
	lamps.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pat_row.add_child(lamps)
	patience_label = Kit.label("5 / 5", 13, Kit.C_DIM)
	patience_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pat_row.add_child(patience_label)
	hint_label = Kit.label("", 13, Color("#B25A00"))
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.visible = false
	info.add_child(hint_label)
	pm_label = Kit.label("", 13, Color("#4A5A78"))
	pm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(pm_label)
	var fill := Kit.spacer(0, 0)
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(fill)
	var sub := Kit.label("Veerapuram Messenger · 56k", 12, Color("#6A7A92"))
	info.add_child(sub)

	# --- Chat panel ---
	var chat := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color.WHITE
	csb.border_color = Kit.C_INPUT_BORDER
	csb.set_border_width_all(1)
	csb.set_content_margin_all(0)
	chat.add_theme_stylebox_override("panel", csb)
	chat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.content.add_child(chat)
	var chat_v := VBoxContainer.new()
	chat_v.add_theme_constant_override("separation", 0)
	chat.add_child(chat_v)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chat_v.add_child(scroll)
	var hist_margin := MarginContainer.new()
	hist_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hist_margin.add_theme_constant_override("margin_left", 10)
	hist_margin.add_theme_constant_override("margin_right", 10)
	hist_margin.add_theme_constant_override("margin_top", 8)
	hist_margin.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(hist_margin)
	history_box = VBoxContainer.new()
	history_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	history_box.add_theme_constant_override("separation", 6)
	hist_margin.add_child(history_box)

	reply_strip = PanelContainer.new()
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color("#EAF2FC")
	rsb.border_color = Kit.C_INPUT_BORDER
	rsb.border_width_top = 1
	rsb.set_content_margin_all(8)
	reply_strip.add_theme_stylebox_override("panel", rsb)
	chat_v.add_child(reply_strip)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 2)
	reply_strip.add_child(rv)
	reply_name = Kit.label("", 13, Color("#B03030"), true)
	rv.add_child(reply_name)
	reply_label = Kit.label("", 15, Kit.C_TEXT)
	reply_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reply_label.custom_minimum_size = Vector2(0, 40)
	rv.add_child(reply_label)
	heard_label = Kit.label("", 13, Kit.C_DIM)
	heard_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heard_label.visible = false
	rv.add_child(heard_label)
	note_row = HBoxContainer.new()
	note_row.add_theme_constant_override("separation", 6)
	note_row.visible = false
	rv.add_child(note_row)
	note_icon = Kit.icon("warn", 16.0)
	note_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	note_row.add_child(note_icon)
	note_label = Kit.label("", 13, Color("#B25A00"))
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note_label.visible = false
	note_row.add_child(note_label)

	# --- Input area ---
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	win.content.add_child(bottom)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	bottom.add_child(left)
	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 8)
	left.add_child(input_row)
	input = Kit.text_box({"placeholder": Kit.T("type_reply"), "max_length": 300, "h": 28.0})
	input.text_submitted.connect(_on_submit)
	input_row.add_child(input)
	send_btn = Kit.button(Kit.T("send"), {"default": true, "min_size": Vector2(88, 28)})
	send_btn.pressed.connect(_on_send)
	input_row.add_child(send_btn)
	rec_box = HBoxContainer.new()
	rec_box.add_theme_constant_override("separation", 8)
	rec_box.visible = false
	left.add_child(rec_box)
	rec_dot = Kit.status_light(Color("#E53935"), 12.0)
	rec_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rec_box.add_child(rec_dot)
	rec_label = Kit.label("Recording...", 13, Color("#C62828"), true)
	rec_box.add_child(rec_label)
	level_meter = Kit.level_meter(18.0)
	level_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rec_box.add_child(level_meter)
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 8)
	left.add_child(bottom_row)
	var hint := Kit.label(Kit.T("hold_hint"), 12, Kit.C_DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom_row.add_child(hint)
	restart_btn = Kit.button(Kit.T("restart_conv"), {"min_size": Vector2(150, 25)})
	restart_btn.visible = false
	restart_btn.pressed.connect(_on_restart)
	bottom_row.add_child(restart_btn)
	continue_btn = Kit.button(Kit.T("continue"), {"default": true, "min_size": Vector2(100, 25)})
	continue_btn.visible = false
	continue_btn.pressed.connect(_on_continue)
	bottom_row.add_child(continue_btn)
	var mic_col := VBoxContainer.new()
	mic_col.add_theme_constant_override("separation", 2)
	bottom.add_child(mic_col)
	speak_btn = MicButton.new()
	speak_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	speak_btn.button_down.connect(_on_speak_down)
	speak_btn.button_up.connect(_on_speak_up)
	mic_col.add_child(speak_btn)
	var mic_lbl := Kit.label(Kit.T("hold_v_short"), 11, Kit.C_DIM)
	mic_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mic_col.add_child(mic_lbl)

	tick_balloon = Kit.balloon({"icon": "tick"})
	add_child(tick_balloon)
	_layout()

func _layout() -> void:
	if win != null:
		win.position = ((size - win.size) * 0.5).round()

func _build_consent() -> void:
	consent = Control.new()
	consent.name = "Consent"
	consent.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	consent.visible = false
	consent.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(consent)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.08, 0.14, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	consent.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	consent.add_child(center)
	var w := Kit.window(Kit.T("consent_title"), {"size": Vector2(560, 214), "icon": "voice", "closable": false})
	center.add_child(w)
	consent_text_label = Kit.label(CONSENT_TEXT, 14, Kit.C_TEXT)
	consent_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	consent_text_label.custom_minimum_size = Vector2(500, 0)
	w.content.add_child(consent_text_label)
	var fill := Kit.spacer(0, 0)
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w.content.add_child(fill)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	w.content.add_child(row)
	consent_no_btn = Kit.button(Kit.T("consent_no"), {"min_size": Vector2(110, 25)})
	consent_no_btn.pressed.connect(_on_consent_no)
	row.add_child(consent_no_btn)
	consent_yes_btn = Kit.button(Kit.T("consent_yes"), {"default": true, "min_size": Vector2(110, 25)})
	consent_yes_btn.pressed.connect(_on_consent_yes)
	row.add_child(consent_yes_btn)

# --- Opening and drawing ---

func open(npc_node: Node, run: String, max_p: int) -> void:
	_stop_voice()
	mic.cancel()
	consent.visible = false
	if err_box != null and is_instance_valid(err_box):
		err_box.close()
	if tick_balloon != null:
		tick_balloon.hide_balloon()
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
	_layout()
	Sound.play_music("tension_loop")
	if npc.has_method("set_talking"):
		npc.set_talking(true)
	_refresh()
	if not state[npc.npc_id].won and not state[npc.npc_id].lost:
		input.grab_focus()

func _update_status(mood: String) -> void:
	var key := "status_online"
	var col := Color("#2E9E3E")
	if mood == "angry":
		key = "status_angry"
		col = Color("#D32F2F")
	elif mood == "sad":
		key = "status_away"
		col = Color("#D98A1E")
	mood_label.text = Kit.T(key)
	mood_label.add_theme_color_override("font_color", col)
	mood_dot.set_color(col)

func _set_note(text: String, icon_kind := "warn") -> void:
	note_label.text = text
	note_label.visible = text != ""
	note_row.visible = text != ""
	if note_icon != null and note_icon.kind != icon_kind:
		note_icon.kind = icon_kind
		note_icon.queue_redraw()

func _refresh() -> void:
	var st: Dictionary = state[npc.npc_id]
	patience = int(st.patience)
	name_label.text = npc.display_name
	win.set_title(Kit.T("talk_title") + " — " + npc.display_name)
	portrait.set_character(str(npc.model_name), str(st.mood))
	_update_status(str(st.mood))
	lamps.total = max_patience
	lamps.lit = int(st.patience)
	patience_label.text = "%d / %d" % [int(st.patience), max_patience]
	hint_label.text = str(st.hint)
	hint_label.visible = str(st.hint) != ""
	pm_label.text = "~ " + str(npc.greet)
	reply_name.text = npc.display_name
	reply_label.text = str(st.reply)
	heard_label.text = Kit.T("you_said") + str(st.heard)
	heard_label.visible = str(st.heard) != ""
	_rebuild_log()
	if st.won:
		input.editable = false
		send_btn.disabled = true
		speak_btn.disabled = true
		restart_btn.visible = false
		continue_btn.visible = true
		_set_note(Kit.T("agreed"), "tick")
	elif st.lost:
		input.editable = false
		send_btn.disabled = true
		speak_btn.disabled = true
		continue_btn.visible = false
		restart_btn.visible = true
		restart_btn.disabled = false
		_set_note(Kit.T("patience_gone"))
	else:
		input.editable = not waiting
		send_btn.disabled = waiting
		speak_btn.disabled = waiting
		restart_btn.visible = false
		continue_btn.visible = false
		if not mic.has_mic():
			_set_note(Kit.T("no_mic"))
		else:
			_set_note("")

func _add_log_row(who: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_you := who == "you"
	var nl := Kit.label(Kit.T("you_name") if is_you else npc.display_name + ":", 14, Color("#1A6B2A") if is_you else Color("#B03030"), true)
	nl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(nl)
	var tl := Kit.label(text, 14, Color("#1A1A1A"))
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tl)
	history_box.add_child(row)

func _rebuild_log() -> void:
	for child in history_box.get_children():
		history_box.remove_child(child)
		child.queue_free()
	var st: Dictionary = state[npc.npc_id]
	var entries: Array = st.log
	if entries.is_empty() and not waiting:
		var sl := Kit.label(Kit.Tf("chat_started", [npc.display_name]), 13, Color("#6A6A6A"))
		history_box.add_child(sl)
	var last := entries.size() - 1
	for i in entries.size():
		var entry: Dictionary = entries[i]
		if i == last and str(entry.who) == "npc" and str(entry.text) == str(st.reply) and not waiting:
			continue
		_add_log_row(str(entry.who), str(entry.text))
	if waiting:
		var tl := Kit.label(Kit.Tf("typing", [npc.display_name]), 13, Color("#6A6A6A"))
		tl.name = "Typing"
		history_box.add_child(tl)
	_scroll_to_bottom()

func _scroll_to_bottom() -> void:
	await get_tree().process_frame
	if scroll != null and is_instance_valid(scroll):
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)

# --- Sending and buttons ---

func _set_busy(busy: bool) -> void:
	waiting = busy
	if busy:
		input.editable = false
		send_btn.disabled = true
		speak_btn.disabled = true
		if npc != null:
			reply_label.text = Kit.Tf("typing", [npc.display_name])
			_rebuild_log()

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
			_set_note(res.say)
			_show_error(Kit.T("error_title"), res.say, [["ok", Kit.T("ok"), true]])
			input.grab_focus()
		return
	var d: Dictionary = res.data
	var old_p := int(st.patience)
	st.patience = int(d.get("patience", st.patience))
	st.mood = str(d.get("mood", "calm"))
	st.reply = str(d.get("reply", ""))
	st.heard = str(d.get("heard", typed))
	st.hint = str(d.get("hint", ""))
	st.won = bool(d.get("won", false))
	st.lost = bool(d.get("lost", false))
	st.log.append({"who": "you", "text": st.heard})
	st.log.append({"who": "npc", "text": st.reply})
	if st.patience < old_p:
		Sound.play_sfx("lamp_out", -3.0)
		Sound.play_sfx("bad_move", -5.0)
	elif st.won:
		Sound.play_sfx("good_move", -4.0)
	else:
		Sound.play_sfx("good_move", -9.0)
	if st.lost:
		Sound.play_music("lose_sting")
	_refresh()
	# Show the text first, then fetch and play the voice.
	var voice_id := str(d.get("voice_id", ""))
	if voice_id != "":
		_play_voice(voice_id)
	if st.won:
		_show_tick_balloon()
	elif st.lost:
		_shake()
		_show_error(Kit.T("error_title"), Kit.Tf("not_responding", [npc.display_name]), [["try", Kit.T("try_again"), true], ["close", Kit.T("close"), false]])
	elif st.patience < old_p:
		_shake()
		_show_error(Kit.T("patience_lost_title"), Kit.Tf("patience_lost_text", [npc.display_name]), [["ok", Kit.T("ok"), true]])
	if not st.won and not st.lost:
		input.grab_focus()

func _shake() -> void:
	if win == null:
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	var base := ((size - win.size) * 0.5).round()
	win.position = base
	_shake_tween = create_tween()
	for i in 6:
		var dx := 8.0 if i % 2 == 0 else -8.0
		_shake_tween.tween_property(win, "position", base + Vector2(dx, 0), 0.045)
	_shake_tween.tween_property(win, "position", base, 0.05)

func _show_error(title: String, text: String, buttons: Array) -> void:
	if err_box != null and is_instance_valid(err_box):
		err_box.queue_free()
	err_box = Kit.message_box(self, title, text, {"icon": "error", "buttons": buttons, "width": 440})
	err_box.answered.connect(_on_err_answered)
	Sound.play_sfx("error", -5.0)

func _on_err_answered(id: String) -> void:
	if id == "try":
		_on_restart()
	elif id == "close":
		if npc != null and state.has(npc.npc_id) and state[npc.npc_id].lost:
			_leave()

func _show_tick_balloon() -> void:
	if tick_balloon == null or npc == null:
		return
	var gr := reply_strip.get_global_rect()
	var local := Rect2(gr.position - global_position, gr.size)
	var anchor := Rect2(local.position + Vector2(local.size.x - 170, 0), Vector2(90, 24))
	tick_balloon.popup(Kit.Tf("agreed_balloon", [npc.display_name]), anchor, {"icon": "tick", "dir": "down", "seconds": 0.0, "max_w": 300.0})
	Sound.play_sfx("balloon", -5.0)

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
	Sound.duck_music(true)

func _stop_voice() -> void:
	voice_serial += 1
	if voice_player != null:
		voice_player.stop()
		voice_player.stream = null
	Sound.duck_music(false)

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
		_show_note(Kit.T("no_mic"))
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
	rec_label.text = Kit.Tf("recording", [0.0])
	_set_note("")
	if speak_btn != null and "recording" in speak_btn:
		speak_btn.recording = true
		speak_btn.queue_redraw()

func _on_mic_tick(seconds: float) -> void:
	rec_label.text = Kit.Tf("recording", [seconds])

func _on_mic_stopped() -> void:
	recording = false
	rec_box.visible = false
	if speak_btn != null and "recording" in speak_btn:
		speak_btn.recording = false
		speak_btn.queue_redraw()

func _on_mic_recorded(wav_b64: String) -> void:
	_send_voice(wav_b64)

func _on_mic_failed(say: String) -> void:
	_show_note(say)

func _show_note(say: String) -> void:
	_set_note(say)

func _show_consent() -> void:
	consent.visible = true
	input.release_focus()
	consent_yes_btn.grab_focus.call_deferred()

func _on_consent_yes() -> void:
	Game.voice_ok = true
	consent.visible = false
	_show_note(Kit.T("voice_on"))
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
			_set_note(res.say)
			_show_error(Kit.T("error_title"), res.say, [["ok", Kit.T("ok"), true]])
		return
	if err_box != null and is_instance_valid(err_box):
		err_box.close()
	if tick_balloon != null:
		tick_balloon.hide_balloon()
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
	Sound.play_music("tension_loop")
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
	if tick_balloon != null:
		tick_balloon.hide_balloon()
	if npc.has_method("set_talking"):
		npc.set_talking(false)
	Sound.play_music("village_loop")
	visible = false
	won.emit(id)

func _on_close_requested() -> void:
	_on_escape()

func _leave() -> void:
	if npc == null:
		return
	_stop_voice()
	mic.cancel()
	if tick_balloon != null:
		tick_balloon.hide_balloon()
	if err_box != null and is_instance_valid(err_box):
		err_box.close()
	if npc.has_method("set_talking"):
		npc.set_talking(false)
	Sound.play_music("village_loop")
	visible = false
	closed.emit()

func _process(delta: float) -> void:
	if not visible or not recording:
		return
	rec_time += delta
	rec_dot.modulate.a = 0.35 + 0.65 * absf(sin(rec_time * 6.0))
	if level_meter != null:
		var lv := 0.18 + 0.62 * absf(sin(rec_time * 8.5)) * (0.65 + 0.35 * sin(rec_time * 21.0))
		level_meter.set_level(lv)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_escape()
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

func _on_escape() -> void:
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
	_leave()

func _exit_tree() -> void:
	_stop_voice()
