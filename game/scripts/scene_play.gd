extends Control
# Plays a cutscene list from the level file: camera, figure, anim, voice, subtitle.
# Esc skips. Missing cameras, figures, anims or voices never crash.

signal finished

const Models = preload("res://scripts/models.gd")
const VOICE_DIR := "res://audio/voices/"
const CAM_SIZE_START := 6.8
const CAM_SIZE_END := 5.8
const KNOWN_ANIMS := ["idle", "walk", "talk", "kneel", "angry", "happy", "sad", "point", "turn_away", "give"]
const FALLBACK_COLORS := {
	"farmer": Color(0.55, 0.42, 0.24),
	"merchant": Color(0.55, 0.2, 0.18),
	"hero": Color(0.25, 0.35, 0.6),
	"clerk": Color(0.3, 0.45, 0.6),
	"minister": Color(0.3, 0.25, 0.55),
	"foreman": Color(0.7, 0.4, 0.22),
	"builder": Color(0.45, 0.5, 0.58),
	"old_man": Color(0.82, 0.76, 0.62),
	"old_woman": Color(0.9, 0.88, 0.82),
}

# A grey capsule stand-in with a simple tilt or bend made in code.
class Figure:
	extends Node3D
	var anim := "idle"
	var t := 0.0
	var base_y := 0.0
	var model: Node3D = null
	var anim_player: AnimationPlayer = null
	var use_code := true
	var fallback_color := Color(0.55, 0.55, 0.58)

	func _ready() -> void:
		base_y = position.y
		if model != null:
			add_child(model)
			anim_player = _find_anim_player(model)
		else:
			_build_capsule()

	func _build_capsule() -> void:
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.35
		mesh.height = 1.7
		var mat := StandardMaterial3D.new()
		mat.albedo_color = fallback_color
		mat.roughness = 1.0
		mesh.material = mat
		var body := MeshInstance3D.new()
		body.mesh = mesh
		body.position = Vector3(0, 0.85, 0)
		add_child(body)

	func _find_anim_player(node: Node) -> AnimationPlayer:
		if node is AnimationPlayer:
			return node as AnimationPlayer
		for child in node.get_children():
			var found := _find_anim_player(child)
			if found != null:
				return found
		return null

	func play(anim_name: String) -> void:
		anim = anim_name
		t = 0.0
		rotation = Vector3.ZERO
		use_code = true
		if anim_player != null and anim_player.has_animation(anim_name):
			anim_player.play(anim_name)
			use_code = false

	func _process(delta: float) -> void:
		if not use_code:
			return
		t += delta
		var want_rot := Vector3.ZERO
		var want_y := sin(t * 2.0) * 0.01
		match anim:
			"kneel":
				want_rot.x = 0.75
				want_y = -0.12
			"sad":
				want_rot.x = 0.3
			"angry":
				want_rot.x = 0.15
				want_rot.z = sin(t * 18.0) * 0.07
			"happy":
				want_y = absf(sin(t * 6.0)) * 0.2
			"talk":
				want_rot.x = 0.08 + sin(t * 7.0) * 0.05
			"walk":
				want_rot.z = sin(t * 8.0) * 0.1
				want_y = absf(sin(t * 8.0)) * 0.07
			"point":
				want_rot.x = 0.25
			"turn_away":
				want_rot.y = PI
			"give":
				want_rot.x = 0.35
			_:
				want_rot.x = sin(t * 1.5) * 0.02
		rotation = rotation.lerp(want_rot, minf(1.0, delta * 8.0))
		position.y = lerpf(position.y, base_y + want_y, minf(1.0, delta * 8.0))

var cam: Camera3D
var world: Node3D
var model_dir := "res://models/"
var npcs: Array = []
var steps: Array = []
var playing := false
var skipped := false
var wait_time := 0.0
var wait_done := 0.0
var figures := {}
var voice_player: AudioStreamPlayer
var step_tween: Tween
var top_bar: ColorRect
var bottom_bar: ColorRect
var sub_label: Label
var hint_label: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voice_player = AudioStreamPlayer.new()
	add_child(voice_player)

	top_bar = ColorRect.new()
	top_bar.color = Color.BLACK
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.anchor_right = 1.0
	top_bar.anchor_bottom = 0.12
	add_child(top_bar)

	bottom_bar = ColorRect.new()
	bottom_bar.color = Color.BLACK
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.anchor_top = 0.88
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_bottom = 1.0
	add_child(bottom_bar)

	sub_label = Label.new()
	sub_label.add_theme_font_size_override("font_size", 26)
	sub_label.add_theme_color_override("font_color", Color(1, 1, 1))
	sub_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	sub_label.add_theme_constant_override("outline_size", 10)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_label.anchor_left = 0.08
	sub_label.anchor_right = 0.92
	sub_label.anchor_top = 0.74
	sub_label.anchor_bottom = 0.88
	sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sub_label)

	hint_label = Label.new()
	hint_label.text = "Esc — skip"
	hint_label.add_theme_font_size_override("font_size", 16)
	hint_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hint_label.add_theme_constant_override("outline_size", 6)
	hint_label.anchor_left = 0.82
	hint_label.anchor_right = 0.98
	hint_label.anchor_top = 0.02
	hint_label.anchor_bottom = 0.08
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_label)

func play(list: Array, camera: Camera3D, world_node: Node3D, npc_list: Array) -> void:
	cam = camera
	world = world_node
	npcs = npc_list
	steps = list
	playing = true
	skipped = false
	visible = true
	sub_label.text = ""
	for s in steps:
		if skipped:
			break
		if s is Dictionary:
			await _play_step(s)
	_cleanup()
	finished.emit()

func _play_step(s: Dictionary) -> void:
	var who := str(s.get("who", ""))
	var cam_name := str(s.get("cam", ""))
	var anim := str(s.get("anim", ""))
	var sec := float(s.get("sec", 3.0))
	var voice := str(s.get("voice", ""))
	var text := _pick(s.get("text", ""))

	# 1. Cut to the camera in `cam`.
	var marker: Node3D = null
	if world != null and cam_name != "":
		marker = world.get_node_or_null(cam_name) as Node3D
		if marker == null:
			_missing("camera", cam_name)
	if cam != null and marker != null:
		cam.global_position = marker.global_position
		cam.global_rotation = marker.global_rotation

	# 2. Show `who` and play `anim`.
	for key in figures:
		figures[key].visible = false
	if who != "" and world != null:
		var fig: Figure = _get_figure(who)
		var spot := _spot_for(who, marker)
		fig.global_position = spot
		fig.base_y = spot.y
		fig.visible = true
		var use_anim := anim
		if use_anim == "" or not KNOWN_ANIMS.has(use_anim):
			_missing("anim", anim if anim != "" else who)
			use_anim = "idle"
		fig.play(use_anim)
		if cam != null:
			var look := spot + Vector3(0, 0.95, 0)
			if cam.global_position.distance_to(look) > 0.05:
				cam.look_at(look, Vector3.UP)

	# 3. Voice file, if it exists.
	var stream := _load_voice(voice)
	var length := 0.0
	if stream != null:
		length = stream.get_length()
	wait_time = maxf(sec, length)
	wait_done = 0.0

	# 4. Subtitle.
	sub_label.text = text
	sub_label.visible = text != ""

	# Slow camera push and voice start.
	if cam != null:
		cam.size = CAM_SIZE_START
		if step_tween != null and step_tween.is_valid():
			step_tween.kill()
		step_tween = create_tween()
		step_tween.tween_property(cam, "size", CAM_SIZE_END, maxf(wait_time, 0.1)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if stream != null:
		voice_player.stream = stream
		voice_player.play()

	# 5. Wait for the voice or `sec`, whichever is longer.
	while wait_done < wait_time and not skipped:
		await get_tree().process_frame
		wait_done += get_process_delta_time()
	voice_player.stop()
	voice_player.stream = null
	if step_tween != null and step_tween.is_valid():
		step_tween.kill()

func _cleanup() -> void:
	playing = false
	visible = false
	voice_player.stop()
	voice_player.stream = null
	if step_tween != null and step_tween.is_valid():
		step_tween.kill()
	for key in figures:
		figures[key].queue_free()
	figures.clear()
	sub_label.text = ""

func _input(event: InputEvent) -> void:
	if not playing:
		return
	if event.is_action_pressed("ui_cancel"):
		skipped = true
		get_viewport().set_input_as_handled()

func _get_figure(who: String) -> Figure:
	if not figures.has(who):
		var f := Figure.new()
		f.name = "Cut_" + who
		f.model = Models.load_model(who, model_dir)
		f.fallback_color = FALLBACK_COLORS.get(who, Color(0.55, 0.55, 0.58))
		world.add_child(f)
		figures[who] = f
	return figures[who]

func _spot_for(who: String, marker: Node3D) -> Vector3:
	# A real node or an NPC marker with this name, if one exists.
	var node := world.get_node_or_null(who) as Node3D
	if node != null:
		return node.global_position
	node = world.get_node_or_null("npc_" + who) as Node3D
	if node != null:
		return node.global_position
	for n in npcs:
		if n is Dictionary and str(n.get("model", "")) == who:
			var m := world.get_node_or_null(str(n.get("spot", ""))) as Node3D
			if m != null:
				return m.global_position
	# Otherwise stand in front of the camera.
	if marker != null:
		var fwd := -marker.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() > 0.01:
			fwd = fwd.normalized()
		var p := marker.global_position + fwd * 2.2
		p.y = 0.0
		return p
	return Vector3.ZERO

func _load_voice(voice: String) -> AudioStream:
	if voice == "":
		return null
	var names := [voice + "_" + Game.lang + ".wav"]
	if Game.lang != "en":
		names.append(voice + "_en.wav")
	for n in names:
		var path: String = VOICE_DIR + str(n)
		if ResourceLoader.exists(path):
			var res = load(path)
			if res is AudioStream:
				return res
		if FileAccess.file_exists(path):
			var wav := AudioStreamWAV.load_from_file(path)
			if wav != null:
				return wav
	return null

func _pick(v) -> String:
	if v is Dictionary:
		var s := str(v.get(Game.lang, ""))
		if s.strip_edges() == "":
			s = str(v.get("en", ""))
		return s
	return str(v)

func _missing(kind: String, item: String) -> void:
	var msg := "Cutscene: " + kind + " missing: " + item
	print(msg)
	push_warning(msg)
