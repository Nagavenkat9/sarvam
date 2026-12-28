extends Node3D
# Shared level frame: loads a place and a level file by number, then runs
# CUTSCENE -> EXPLORE -> TALK_MAIN -> FLIP -> GRADE.

enum Step { CUTSCENE, EXPLORE, TALK_MAIN, FLIP, GRADE }

const LEVEL_ID := 2
# Default pixel size (light pixel look). Settings can pick strong, light or off.
const PIXEL_SIZE := Vector2i(960, 540)
const PIXEL_STRONG := Vector2i(480, 270)
const CAM_SIZE := 15.0
const CAM_TILT := Vector3(-35, 45, 0)
const PLACE_SCENES := {
	1: "res://scenes/places/office.tscn",
	2: "res://scenes/places/village.tscn",
	3: "res://scenes/places/gate.tscn",
}
const PuzzleStone = preload("res://scripts/puzzle_stone.gd")

# Built-in fallback data, used when a content file is missing or incomplete.
# The Level 2 cutscene matches content/level_02.json.
const CLUES := [
	{"id": "carts", "spot": "clue_carts", "title": "Carts", "text": "Three loaded carts stand at the river with nowhere to go."},
	{"id": "bridge", "spot": "clue_bridge", "title": "Bridge", "text": "The bridge is broken, and there is no one to mend it."},
	{"id": "ledger", "spot": "clue_ledger", "title": "Ledger", "text": "A page shows he loses money every day the carts wait."},
]
const NPCS := [
	{"id": "dhanraj", "spot": "npc_dhanraj", "part": "main", "name": "Seth Dhanraj", "greet": "What do you want?"},
	{"id": "avva", "spot": "npc_avva", "part": "flip", "name": "Avva", "greet": "Yes, child?"},
]
const CUTSCENE := [
	{"who": "farmer", "cam": "cam_1", "anim": "kneel", "sec": 5, "voice": "l2_c1", "text": {"en": "Seth, remember who carried your father's bier!", "hi": "", "te": ""}},
	{"who": "merchant", "cam": "cam_2", "anim": "turn_away", "sec": 4, "voice": "l2_c2", "text": {"en": "I remember. I paid you for it.", "hi": "", "te": ""}},
	{"who": "farmer", "cam": "cam_3", "anim": "sad", "sec": 4, "voice": "l2_c3", "text": {"en": "My children haven't eaten since yesterday.", "hi": "", "te": ""}},
	{"who": "merchant", "cam": "cam_4", "anim": "turn_away", "sec": 5, "voice": "l2_c4", "text": {"en": "Then you should have sown earlier.", "hi": "", "te": ""}},
	{"who": "hero", "cam": "cam_4", "anim": "idle", "sec": 4, "voice": "l2_c5", "text": {"en": "He heard every word. None of it was about him.", "hi": "", "te": ""}},
]
const LEVEL_1 := {
	"clues": [
		{"id": "slope", "spot": "clue_slope", "title": "Slope", "text": "The canal on the map runs uphill."},
		{"id": "old_map", "spot": "clue_old_map", "title": "Old map", "text": "The old maps show the correct levels for the canal."},
		{"id": "seal", "spot": "clue_seal", "title": "Seal", "text": "The plan carries the minister's name. His pride is at stake."},
	],
	"npcs": [
		{"id": "somayya", "spot": "npc_somayya", "part": "main", "name": "Minister Somayya", "greet": "What do you want?", "model": "minister"},
		{"id": "foreman", "spot": "npc_foreman", "part": "flip", "name": "Foreman", "greet": "Yes, child?", "model": "foreman"},
	],
	"cutscene": [
		{"who": "clerk", "cam": "cam_1", "anim": "point", "sec": 5, "voice": "l1_c1", "text": {"en": "Minister, your canal runs uphill here. I have corrected it.", "hi": "", "te": ""}},
		{"who": "minister", "cam": "cam_2", "anim": "angry", "sec": 4, "voice": "l1_c2", "text": {"en": "You say this before the whole court?", "hi": "", "te": ""}},
		{"who": "clerk", "cam": "cam_3", "anim": "happy", "sec": 4, "voice": "l1_c3", "text": {"en": "Anyone can see it. The old maps prove me right.", "hi": "", "te": ""}},
		{"who": "minister", "cam": "cam_4", "anim": "turn_away", "sec": 5, "voice": "l1_c4", "text": {"en": "Then let the old maps draft the next plan.", "hi": "", "te": ""}},
		{"who": "hero", "cam": "cam_4", "anim": "idle", "sec": 4, "voice": "l1_c5", "text": {"en": "Next morning, his desk was empty. The court moved on.", "hi": "", "te": ""}},
	],
}
const LEVEL_3 := {
	"clues": [
		{"id": "crack", "spot": "clue_crack", "title": "Crack", "text": "A wet line runs down the canal gate."},
		{"id": "clay", "spot": "clue_clay", "title": "Clay", "text": "Soft clay lies by the bank."},
		{"id": "pot", "spot": "clue_pot", "title": "Pot", "text": "A pot sits by the bank, ready to pour water."},
	],
	"npcs": [
		{"id": "karim", "spot": "npc_karim", "part": "main", "name": "Ustad Karim", "greet": "What do you want?", "model": "builder"},
		{"id": "tatayya", "spot": "npc_tatayya", "part": "flip", "name": "Tatayya", "greet": "Yes, child?", "model": "old_man"},
	],
	"cutscene": [
		{"who": "builder", "cam": "cam_1", "anim": "point", "sec": 5, "voice": "l3_c1", "text": {"en": "My rope is stronger. Look how thick it is.", "hi": "", "te": ""}},
		{"who": "old_man", "cam": "cam_2", "anim": "angry", "sec": 4, "voice": "l3_c2", "text": {"en": "Thick? Mine held a boat through the flood.", "hi": "", "te": ""}},
		{"who": "builder", "cam": "cam_3", "anim": "point", "sec": 4, "voice": "l3_c3", "text": {"en": "Mine has never snapped. Ask anyone at the gate.", "hi": "", "te": ""}},
		{"who": "old_man", "cam": "cam_4", "anim": "turn_away", "sec": 5, "voice": "l3_c4", "text": {"en": "You have never tied a real knot in your life.", "hi": "", "te": ""}},
		{"who": "hero", "cam": "cam_4", "anim": "idle", "sec": 4, "voice": "l3_c5", "text": {"en": "Night fell. The argument went on. The boat drifted away.", "hi": "", "te": ""}},
	],
}

@onready var viewport: SubViewport = $Viewport
@onready var cam: Camera3D = $Viewport/Camera
@onready var sun: DirectionalLight3D = $Viewport/Sun
@onready var screen: TextureRect = $UI/Screen
@onready var cutscene: Control = $UI/Cutscene
@onready var talk: Control = $UI/Talk
@onready var notes: Control = $UI/Notes
@onready var grade: Control = $UI/Grade
@onready var pause_menu: Control = $UI/Pause

var world: Node3D
var level_data := {}
var level_id := LEVEL_ID
var main_id := "dhanraj"
var flip_id := "avva"
var hero: CharacterBody3D
var spawn_pos := Vector3.ZERO
var cam_offset := Vector3.ZERO
var cam_pos := Vector3.ZERO
var run_id := ""
var patience := 5
var max_patience := 5
var step := Step.CUTSCENE
var busy := false
var found := {}
var won := {}
var clues := {}
var npcs := {}
var stone = null
var last_near: Node = null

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
	_setup_view()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = CAM_SIZE
	cam.rotation_degrees = CAM_TILT
	sun.rotation_degrees = Vector3(-32, -48, 0)
	sun.directional_shadow_max_distance = 80.0
	level_id = Game.current_level
	if not PLACE_SCENES.has(level_id):
		level_id = LEVEL_ID
	_load_place()
	level_data = _load_level()
	level_id = int(level_data.get("id", level_id))
	main_id = _find_part("main", "dhanraj")
	flip_id = _find_part("flip", "avva")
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
	grade.back_to_map.connect(_back_to_map)
	grade.quit.connect(func(): get_tree().quit())
	pause_menu.resumed.connect(_on_pause_resumed)
	pause_menu.restart.connect(_restart_level)
	pause_menu.to_map.connect(_back_to_map)
	Sound.play_music("village_loop")
	Sound.start_ambient("wind_loop", -16.0)
	if level_id == 2 or level_id == 3:
		Sound.start_ambient("water_loop", -14.0)
	Sound.start_birds()
	_start()

func _exit_tree() -> void:
	Sound.stop_all_ambient()
	Sound.stop_birds()
	Sound.duck_music(false)
	Sound.stop_music()

# --- Setup ---

func _setup_view() -> void:
	# Pixel size comes from Settings: strong 480x270, light 960x540, or off (full window).
	viewport.size = Game.pixel_size()
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.use_taa = false
	viewport.use_debanding = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	screen.texture = viewport.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if Game.pixel_mode != "off" else CanvasItem.TEXTURE_FILTER_LINEAR
	if not get_window().size_changed.is_connected(_on_window_resized):
		get_window().size_changed.connect(_on_window_resized)

func _on_window_resized() -> void:
	if Game.pixel_mode != "off":
		return
	viewport.size = Game.pixel_size()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cam_pos = hero.global_position + cam_offset if hero != null else cam_pos
	cam.global_position = _snap_cam(cam_pos)

func _load_place() -> void:
	var path: String = PLACE_SCENES.get(level_id, PLACE_SCENES[LEVEL_ID])
	var scene: PackedScene = load(path)
	world = scene.instantiate()
	world.name = "World"
	viewport.add_child(world)
	viewport.move_child(world, 0)

func _level_file() -> String:
	return "res://content/level_%02d.json" % level_id

func _fallback_data() -> Dictionary:
	if level_id == 1:
		return LEVEL_1
	if level_id == 3:
		return LEVEL_3
	return {"clues": CLUES, "npcs": NPCS, "cutscene": CUTSCENE}

func _load_level() -> Dictionary:
	var data := {}
	var path := _level_file()
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var parsed = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				data = parsed
			else:
				push_warning("Level file is not valid JSON. Using built-in data.")
	var fallback := _fallback_data()
	var clues_out: Array = []
	var raw_clues = data.get("clues", [])
	if raw_clues is Array and not raw_clues.is_empty():
		for c in raw_clues:
			if not (c is Dictionary):
				continue
			var cid := str(c.get("id", ""))
			if cid == "":
				continue
			clues_out.append({
				"id": cid,
				"spot": str(c.get("spot", "clue_" + cid)),
				"title": _pick(c.get("title", cid.capitalize())),
				"text": _pick(c.get("text", "")),
				"model": str(c.get("model", cid)),
			})
	if clues_out.is_empty():
		for c in fallback.clues:
			clues_out.append({"id": c.id, "spot": c.spot, "title": c.title, "text": c.text, "model": c.id})
	var npcs_out: Array = []
	var raw_npcs = data.get("npcs", [])
	if raw_npcs is Array and not raw_npcs.is_empty():
		for n in raw_npcs:
			if not (n is Dictionary):
				continue
			var nid := str(n.get("id", ""))
			if nid == "":
				continue
			var part := str(n.get("part", "main"))
			var greet := "What do you want?" if part == "main" else "Yes, child?"
			for p in fallback.npcs:
				if p.id == nid:
					greet = p.greet
			npcs_out.append({
				"id": nid,
				"spot": str(n.get("spot", "npc_" + nid)),
				"part": part,
				"name": _pick(n.get("name", nid.capitalize())),
				"greet": greet,
				"model": str(n.get("model", "")),
			})
	if npcs_out.is_empty():
		for n in fallback.npcs:
			npcs_out.append({"id": n.id, "spot": n.spot, "part": n.part, "name": n.name, "greet": n.greet, "model": str(n.get("model", ""))})
	var cut: Array = []
	var raw_cut = data.get("cutscene", [])
	if raw_cut is Array and not raw_cut.is_empty():
		cut = raw_cut
	else:
		cut = fallback.cutscene
	return {"id": data.get("id", level_id), "clues": clues_out, "npcs": npcs_out, "cutscene": cut}

func _pick(v) -> String:
	# Empty language falls back to English.
	if v is Dictionary:
		var s := str(v.get(Game.lang, ""))
		if s.strip_edges() == "":
			s = str(v.get("en", ""))
		return s
	return str(v)

func _find_part(part: String, fallback: String) -> String:
	for n in level_data.npcs:
		if str(n.get("part", "")) == part:
			return str(n.get("id", fallback))
	return fallback

func _npc_name(id: String) -> String:
	if npcs.has(id):
		return npcs[id].display_name
	for n in level_data.npcs:
		if str(n.get("id", "")) == id:
			return str(n.get("name", id))
	return id

func _build_ui() -> void:
	var ui: CanvasLayer = $UI

	prompt = Label.new()
	prompt.add_theme_font_size_override("font_size", 24)
	prompt.add_theme_color_override("font_color", Color(1, 0.96, 0.86))
	prompt.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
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
	toast.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	toast.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03))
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
	sb.bg_color = Color(0.17, 0.11, 0.07, 0.96)
	sb.border_color = Color(0.72, 0.48, 0.24)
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
	clue_text.add_theme_color_override("font_color", Color(0.97, 0.93, 0.84))
	clue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(clue_text)

	# Overlay for connecting, errors and the daily limit.
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.visible = false
	ui.add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.025, 0.015, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.17, 0.11, 0.07, 0.98)
	psb.border_color = Color(0.55, 0.36, 0.2)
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
	cam_pos = spawn_pos + cam_offset
	cam.global_position = _snap_cam(cam_pos)

func _spawn_things() -> void:
	var clue_scene: PackedScene = preload("res://scenes/clue.tscn")
	for c in level_data.clues:
		var m := _marker(str(c.spot))
		if m == null:
			continue
		var node := clue_scene.instantiate()
		node.clue_id = str(c.id)
		node.title = str(c.title)
		node.text = str(c.text)
		node.model_name = str(c.get("model", c.id))
		add_child(node)
		node.global_position = m.global_position
		node.add_to_group("interactable")
		node.used.connect(_on_clue_used)
		clues[c.id] = node
	var npc_scene: PackedScene = preload("res://scenes/npc.tscn")
	for n in level_data.npcs:
		var m := _marker(str(n.spot))
		if m == null:
			continue
		var node := npc_scene.instantiate()
		node.npc_id = str(n.id)
		node.part = str(n.part)
		node.display_name = str(n.name)
		node.greet = str(n.greet)
		node.model_name = str(n.get("model", ""))
		add_child(node)
		node.global_position = m.global_position
		node.add_to_group("interactable")
		node.used.connect(_on_npc_used)
		npcs[n.id] = node
	# Level 3: the flat stone for the clay gate puzzle.
	var sm := world.get_node_or_null("puzzle_stone") as Marker3D
	if sm != null:
		stone = PuzzleStone.new()
		stone.name = "PuzzleStone"
		stone.stone_id = "clay_gate"
		add_child(stone)
		stone.global_position = sm.global_position
		stone.add_to_group("interactable")
		stone.used.connect(_on_stone_used)

func _marker(marker_name: String) -> Marker3D:
	var m := world.get_node_or_null(marker_name) as Marker3D
	if m == null:
		var msg := "Level %d: marker missing: %s" % [level_id, marker_name]
		print(msg)
		push_warning(msg)
	return m

# --- Cutscene, then server start ---

func _start() -> void:
	if level_data.cutscene.is_empty():
		_begin()
		return
	step = Step.CUTSCENE
	prompt.visible = false
	hero.frozen = true
	hero.visible = false
	for n in npcs.values():
		n.visible = false
	for c in clues.values():
		c.visible = false
	await cutscene.play(level_data.cutscene, cam, world, level_data.npcs)
	_end_cutscene()
	_begin()

func _end_cutscene() -> void:
	hero.frozen = false
	hero.visible = true
	for n in npcs.values():
		n.visible = true
	for c in clues.values():
		c.visible = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = CAM_SIZE
	cam.rotation_degrees = CAM_TILT
	cam_pos = hero.global_position + cam_offset
	cam.global_position = _snap_cam(cam_pos)
	step = Step.EXPLORE

func _begin() -> void:
	_show_overlay("Connecting to the server...", Callable(), false, false)
	var res: Dictionary = await Api.start_level(level_id, Game.lang)
	if not res.ok:
		_show_overlay(res.say, _begin, true, true)
		return
	run_id = str(res.data.get("run_id", ""))
	patience = int(res.data.get("patience", 5))
	max_patience = patience
	step = Step.EXPLORE
	_hide_overlay()
	show_toast("Find 3 clues, then talk to " + _npc_name(main_id) + ".", 4.0)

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

func _back_to_map() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/map.tscn")

func _on_limit(say: String) -> void:
	_show_overlay(say, Callable(), false, true)

func _handle_error(res: Dictionary) -> void:
	if res.error == "limit":
		_on_limit(res.say)
	elif res.error == "no_run":
		_restart_level()
	else:
		show_toast(res.say, 4.0)

# --- Pause menu ---

func _open_pause() -> void:
	prompt.visible = false
	pause_menu.open()
	get_tree().paused = true

func _on_pause_resumed() -> void:
	get_tree().paused = false
	_on_near_changed(hero.near)

# --- Clues, puzzle and people ---

func _on_near_changed(target: Node) -> void:
	if target != last_near:
		if last_near != null and is_instance_valid(last_near) and last_near.has_method("set_near"):
			last_near.set_near(false)
		last_near = target
		if target != null and target.has_method("set_near"):
			target.set_near(true)
	if target == null:
		prompt.visible = false
	else:
		prompt.text = "E — " + target.prompt()
		prompt.visible = true
		if target.has_method("turn_to") and hero != null:
			target.turn_to(hero.global_position)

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
	Sound.play_sfx("clue_found", -3.0)
	notes.set_clues(level_data.clues, found)
	_show_clue_card(clue.title, clue.text)
	if stone != null:
		stone.clues_ready = found.has("clay") and found.has("pot")
	_on_near_changed(hero.near)

func _on_stone_used(puzzle_stone) -> void:
	if busy or run_id == "":
		return
	if not puzzle_stone.clues_ready:
		show_toast("Find the soft clay and the pot first.", 3.0)
		return
	if puzzle_stone.stage == 0:
		puzzle_stone.place_clay()
		show_toast("You place the soft clay on the stone.", 2.5)
		_on_near_changed(hero.near)
	elif puzzle_stone.stage == 1:
		busy = true
		var res: Dictionary = await Api.puzzle(run_id, str(puzzle_stone.stone_id))
		busy = false
		if not res.ok:
			_handle_error(res)
			return
		puzzle_stone.pour_water()
		Sound.play_sfx("clay_break", -2.0)
		show_toast("The clay gate breaks! Show " + _npc_name(main_id) + ".", 4.0)
		_on_near_changed(hero.near)

func _on_npc_used(npc: Node) -> void:
	if busy or run_id == "":
		return
	if won.has(npc.npc_id):
		show_toast(npc.display_name + " has already agreed.", 2.5)
		return
	if npc.part == "flip" and not won.has(main_id):
		show_toast(npc.display_name + " won't talk yet. Win over " + _npc_name(main_id) + " first.", 3.0)
		return
	step = Step.TALK_MAIN if npc.part == "main" else Step.FLIP
	prompt.visible = false
	if npc.has_method("turn_to"):
		npc.turn_to(hero.global_position)
	talk.open(npc, run_id, max_patience)
	get_tree().paused = true

func _main_win_text() -> String:
	if level_id == 1:
		return "Minister Somayya will look at the plan himself."
	if level_id == 3:
		return "Ustad Karim stares at the broken clay gate."
	return "The grain store door opens. " + _npc_name(flip_id) + " is waiting by her porch."

func _flip_win_text() -> String:
	if level_id == 1:
		return "The men climb out of the trench!"
	if level_id == 3:
		return "The work stops at the gate!"
	return "The first cart crosses the bridge!"

func _on_talk_won(npc_id: String) -> void:
	patience = talk.patience
	won[npc_id] = true
	get_tree().paused = false
	if npc_id == main_id:
		step = Step.FLIP
		Sound.play_sfx("good_move", -4.0)
		if world.has_method("on_main_won"):
			world.on_main_won()
		show_toast(_main_win_text(), 4.5)
		_on_near_changed(hero.near)
	elif npc_id == flip_id:
		step = Step.GRADE
		prompt.visible = false
		if world.has_method("on_flip_won"):
			world.on_flip_won()
		show_toast(_flip_win_text(), 3.0)
		await get_tree().create_timer(2.4).timeout
		_finish()

func _on_talk_closed() -> void:
	get_tree().paused = false
	step = Step.FLIP if won.has(main_id) else Step.EXPLORE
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
	Game.save_grade(level_id, str(res.data.get("grade", "D")))
	grade.show_grade(res.data, level_id)
	get_tree().paused = true

# --- Per-frame and input ---

func _process(delta: float) -> void:
	if hero == null or step == Step.CUTSCENE:
		return
	if hero.global_position.y < -3.0:
		hero.global_position = spawn_pos + Vector3(0, 0.2, 0)
		hero.velocity = Vector3.ZERO
	var target := hero.global_position + cam_offset
	cam_pos = cam_pos.lerp(target, 1.0 - exp(-6.0 * delta))
	cam.global_position = _snap_cam(cam_pos)

func _snap_cam(pos: Vector3) -> Vector3:
	# Snap the camera to whole pixels of the view so walking does not shimmer.
	var px := CAM_SIZE / float(maxi(1, viewport.size.y))
	var b := cam.global_transform.basis
	var x := roundf(pos.dot(b.x) / px) * px
	var y := roundf(pos.dot(b.y) / px) * px
	var z := pos.dot(b.z)
	return b.x * x + b.y * y + b.z * z

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("notebook") and not get_tree().paused and step != Step.GRADE and step != Step.CUTSCENE:
		notes.set_clues(level_data.clues, found)
		notes.open()
		prompt.visible = false
		get_tree().paused = true
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and not get_tree().paused and (step == Step.EXPLORE or step == Step.FLIP):
		_open_pause()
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
