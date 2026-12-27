extends Node3D
# Level 2 grey-box: explore, find 3 clues, win Dhanraj, win Avva, see the grade.
# Steps run in order: EXPLORE -> TALK_MAIN -> FLIP -> GRADE.
# (The cutscene step comes in step 7.)

enum Step { EXPLORE, TALK_MAIN, FLIP, GRADE }

const LEVEL_ID := 2

# Placeholder Level 2 data until Person 2's content/level_02.json is copied in.
const CLUES := [
	{"id": "carts", "spot": "clue_carts", "title": "Carts", "text": "Three loaded carts stand at the river with nowhere to go."},
	{"id": "bridge", "spot": "clue_bridge", "title": "Bridge", "text": "The bridge is broken, and there is no one to mend it."},
	{"id": "ledger", "spot": "clue_ledger", "title": "Ledger", "text": "A page shows he loses money every day the carts wait."},
]
const NPCS := [
	{"id": "dhanraj", "spot": "npc_dhanraj", "part": "main", "name": "Seth Dhanraj", "greet": "What do you want?"},
	{"id": "avva", "spot": "npc_avva", "part": "flip", "name": "Avva", "greet": "Yes, child?"},
]

@onready var world: Node3D = $World
@onready var cam: Camera3D = $Camera
@onready var sun: DirectionalLight3D = $Sun
@onready var talk: Control = $UI/Talk
@onready var notes: Control = $UI/Notes
@onready var grade: Control = $UI/Grade

var hero: CharacterBody3D
var spawn_pos := Vector3.ZERO
var cam_offset := Vector3.ZERO
var run_id := ""
var patience := 5
var max_patience := 5
var step := Step.EXPLORE
var busy := false
var found := {}
var won := {}
var clues := {}
var npcs := {}

var prompt: Label
var toast: Label
var clue_card: PanelContainer
var clue_title: Label
var clue_text: Label
var overlay: Control
var overlay_msg: Label
var overlay_retry: Button
var overlay_quit: Button
var retry_call := Callable()
var toast_serial := 0
var card_serial := 0

func _ready() -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 15.0
	cam.rotation_degrees = Vector3(-35, 45, 0)
	sun.rotation_degrees = Vector3(-50, -35, 0)
	_build_ui()
	_spawn_hero()
	_spawn_things()
	talk.won.connect(_on_talk_won)
	talk.closed.connect(_on_talk_closed)
	talk.restarted.connect(_on_talk_restarted)
	talk.limit_hit.connect(_on_limit)
	talk.expired.connect(_restart_level)
	notes.closed.connect(_on_notes_closed)
	grade.play_again.connect(_restart_level)
	grade.quit.connect(func(): get_tree().quit())
	_begin()

# --- Setup ---

func _build_ui() -> void:
	var ui: CanvasLayer = $UI

	prompt = Label.new()
	prompt.add_theme_font_size_override("font_size", 24)
	prompt.add_theme_color_override("font_color", Color(1, 1, 1))
	prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	prompt.add_theme_constant_override("outline_size", 10)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.offset_left = -360
	prompt.offset_right = 360
	prompt.offset_top = -120
	prompt.offset_bottom = -76
	prompt.visible = false
	prompt.z_index = -1
	ui.add_child(prompt)

	toast = Label.new()
	toast.add_theme_font_size_override("font_size", 22)
	toast.add_theme_color_override("font_color", Color(1.0, 0.9, 0.65))
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	toast.add_theme_constant_override("outline_size", 10)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.offset_left = -420
	toast.offset_right = 420
	toast.offset_top = 24
	toast.offset_bottom = 96
	toast.visible = false
	toast.z_index = -1
	ui.add_child(toast)

	clue_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.12, 0.95)
	sb.border_color = Color(0.75, 0.6, 0.3)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(16)
	clue_card.add_theme_stylebox_override("panel", sb)
	clue_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	clue_card.offset_left = -340
	clue_card.offset_right = 340
	clue_card.offset_top = -260
	clue_card.offset_bottom = -130
	clue_card.visible = false
	clue_card.z_index = -1
	ui.add_child(clue_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	clue_card.add_child(cv)
	clue_title = Label.new()
	clue_title.add_theme_font_size_override("font_size", 22)
	clue_title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45))
	cv.add_child(clue_title)
	clue_text = Label.new()
	clue_text.add_theme_font_size_override("font_size", 21)
	clue_text.add_theme_color_override("font_color", Color(0.95, 0.94, 0.9))
	clue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(clue_text)

	# Overlay for connecting, errors and the daily limit.
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.visible = false
	ui.add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.04, 0.05, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.11, 0.11, 0.13, 0.98)
	psb.border_color = Color(0.35, 0.35, 0.4)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(8)
	psb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", psb)
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 18)
	panel.add_child(pv)
	overlay_msg = Label.new()
	overlay_msg.add_theme_font_size_override("font_size", 22)
	overlay_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(overlay_msg)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	pv.add_child(btns)
	overlay_retry = Button.new()
	overlay_retry.text = "Try again"
	overlay_retry.custom_minimum_size = Vector2(130, 44)
	overlay_retry.pressed.connect(_on_overlay_retry)
	btns.add_child(overlay_retry)
	overlay_quit = Button.new()
	overlay_quit.text = "Quit"
	overlay_quit.custom_minimum_size = Vector2(110, 44)
	overlay_quit.pressed.connect(func(): get_tree().quit())
	btns.add_child(overlay_quit)

func _spawn_hero() -> void:
	var m := _marker("spawn_hero")
	spawn_pos = m.global_position if m != null else Vector3.ZERO
	cam_offset = cam.global_transform.basis.z * 30.0
	hero = preload("res://scenes/hero.tscn").instantiate()
	hero.cam = cam
	add_child(hero)
	hero.global_position = spawn_pos + Vector3(0, 0.1, 0)
	hero.near_changed.connect(_on_near_changed)
	cam.global_position = spawn_pos + cam_offset

func _spawn_things() -> void:
	var clue_scene: PackedScene = preload("res://scenes/clue.tscn")
	for c in CLUES:
		var m := _marker(c.spot)
		if m == null:
			continue
		var node := clue_scene.instantiate()
		node.clue_id = c.id
		node.title = c.title
		node.text = c.text
		add_child(node)
		node.global_position = m.global_position
		node.add_to_group("interactable")
		node.used.connect(_on_clue_used)
		clues[c.id] = node
	var npc_scene: PackedScene = preload("res://scenes/npc.tscn")
	for n in NPCS:
		var m := _marker(n.spot)
		if m == null:
			continue
		var node := npc_scene.instantiate()
		node.npc_id = n.id
		node.part = n.part
		node.display_name = n.name
		node.greet = n.greet
		add_child(node)
		node.global_position = m.global_position
		node.add_to_group("interactable")
		node.used.connect(_on_npc_used)
		npcs[n.id] = node

func _marker(marker_name: String) -> Marker3D:
	var m := world.get_node_or_null(marker_name) as Marker3D
	if m == null:
		var msg := "Level 2: marker missing: " + marker_name
		print(msg)
		push_warning(msg)
	return m

# --- Server start ---

func _begin() -> void:
	_show_overlay("Connecting to the server...", Callable(), false, false)
	var res: Dictionary = await Api.start_level(LEVEL_ID, Game.lang)
	if not res.ok:
		_show_overlay(res.say, _begin, true, true)
		return
	run_id = str(res.data.get("run_id", ""))
	patience = int(res.data.get("patience", 5))
	max_patience = patience
	step = Step.EXPLORE
	_hide_overlay()
	show_toast("Find 3 clues, then talk to Seth Dhanraj.", 4.0)

func _show_overlay(msg: String, retry: Callable, can_retry: bool, can_quit: bool) -> void:
	overlay_msg.text = msg
	retry_call = retry
	overlay_retry.visible = can_retry
	overlay_quit.visible = can_quit
	overlay.visible = true
	get_tree().paused = true

func _hide_overlay() -> void:
	overlay.visible = false
	get_tree().paused = false

func _on_overlay_retry() -> void:
	overlay.visible = false
	get_tree().paused = false
	if retry_call.is_valid():
		retry_call.call()

func _restart_level() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_limit(say: String) -> void:
	_show_overlay(say, Callable(), false, true)

func _handle_error(res: Dictionary) -> void:
	if res.error == "limit":
		_on_limit(res.say)
	elif res.error == "no_run":
		_restart_level()
	else:
		show_toast(res.say, 4.0)

# --- Clues and people ---

func _on_near_changed(target: Node) -> void:
	if target == null:
		prompt.visible = false
	else:
		prompt.text = "E — " + target.prompt()
		prompt.visible = true

func _on_clue_used(clue: Node) -> void:
	if busy or run_id == "":
		return
	busy = true
	var res: Dictionary = await Api.send_clue(run_id, clue.clue_id)
	busy = false
	if not res.ok:
		_handle_error(res)
		return
	clue.mark_found()
	found[clue.clue_id] = true
	notes.set_clues(CLUES, found)
	_show_clue_card(clue.title, clue.text)
	_on_near_changed(hero.near)

func _on_npc_used(npc: Node) -> void:
	if busy or run_id == "":
		return
	if won.has(npc.npc_id):
		show_toast(npc.display_name + " has already agreed.", 2.5)
		return
	if npc.part == "flip" and not won.has("dhanraj"):
		show_toast("Avva won't talk yet. Win over Seth Dhanraj first.", 3.0)
		return
	step = Step.TALK_MAIN if npc.part == "main" else Step.FLIP
	prompt.visible = false
	talk.open(npc, run_id, max_patience)
	get_tree().paused = true

func _on_talk_won(npc_id: String) -> void:
	patience = talk.patience
	won[npc_id] = true
	get_tree().paused = false
	if npc_id == "dhanraj":
		step = Step.FLIP
		world.open_store()
		show_toast("The grain store door opens. Avva is waiting by her porch.", 4.5)
		_on_near_changed(hero.near)
	elif npc_id == "avva":
		step = Step.GRADE
		prompt.visible = false
		world.fix_bridge()
		world.cross_cart()
		show_toast("The first cart crosses the bridge!", 3.0)
		await get_tree().create_timer(2.4).timeout
		_finish()

func _on_talk_closed() -> void:
	get_tree().paused = false
	step = Step.FLIP if won.has("dhanraj") else Step.EXPLORE
	_on_near_changed(hero.near)

func _on_talk_restarted(p: int) -> void:
	patience = p

func _on_notes_closed() -> void:
	get_tree().paused = false
	_on_near_changed(hero.near)

func _finish() -> void:
	prompt.visible = false
	_show_overlay("Counting your score...", Callable(), false, false)
	var res: Dictionary = await Api.finish(run_id)
	if not res.ok:
		if res.error == "limit":
			_on_limit(res.say)
		elif res.error == "no_run":
			_restart_level()
		else:
			_show_overlay(res.say, _finish, true, true)
		return
	overlay.visible = false
	Game.save_grade(LEVEL_ID, str(res.data.get("grade", "D")))
	grade.show_grade(res.data)
	get_tree().paused = true

# --- Per-frame and input ---

func _process(delta: float) -> void:
	if hero == null:
		return
	if hero.global_position.y < -3.0:
		hero.global_position = spawn_pos + Vector3(0, 0.2, 0)
		hero.velocity = Vector3.ZERO
	var target := hero.global_position + cam_offset
	cam.global_position = cam.global_position.lerp(target, 1.0 - exp(-6.0 * delta))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("notebook") and not get_tree().paused and step != Step.GRADE:
		notes.set_clues(CLUES, found)
		notes.open()
		prompt.visible = false
		get_tree().paused = true
		get_viewport().set_input_as_handled()

# --- Small messages ---

func show_toast(text: String, seconds := 3.0) -> void:
	toast_serial += 1
	var my := toast_serial
	toast.text = text
	toast.visible = true
	await get_tree().create_timer(seconds).timeout
	if my == toast_serial:
		toast.visible = false

func _show_clue_card(title: String, text: String) -> void:
	card_serial += 1
	var my := card_serial
	clue_title.text = title
	clue_text.text = text
	clue_card.visible = true
	await get_tree().create_timer(6.0).timeout
	if my == card_serial:
		clue_card.visible = false
