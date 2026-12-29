extends Control
# Plays a cutscene list like a film: medium two-shots from the side, close-ups on the
# speaker at eye height, perspective camera, black bars, subtitles, slow push, Esc skips.

signal finished

const Kit = preload("res://ui/xp_kit.gd")
const Models = preload("res://scripts/models.gd")
const VOICE_DIR := "res://audio/voices/"
const VOICE_PADDING := 0.4
const KNOWN_ANIMS := ["idle", "walk", "talk", "kneel", "angry", "happy", "sad", "point", "turn_away", "give"]
const FALLBACK_COLORS := {
	"farmer": Color(0.55, 0.42, 0.24), "merchant": Color(0.55, 0.2, 0.18), "hero": Color(0.25, 0.35, 0.6),
	"clerk": Color(0.3, 0.45, 0.6), "minister": Color(0.3, 0.25, 0.55), "foreman": Color(0.7, 0.4, 0.22),
	"builder": Color(0.45, 0.5, 0.58), "old_man": Color(0.82, 0.76, 0.62), "old_woman": Color(0.9, 0.88, 0.82),
}

class Figure:
	extends Node3D
	var anim := "idle"
	var t := 0.0
	var base_y := 0.0
	var model: Node3D = null
	var anim_player: AnimationPlayer = null
	var use_code := true
	var fallback_color := Color(0.55, 0.55, 0.58)
	var base_yaw := 0.0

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
		base_yaw = rotation.y
		rotation.x = 0.0
		rotation.z = 0.0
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
				# Knees bent, body upright, hands joined in feeling.
				want_rot.x = 0.08 + sin(t * 1.4) * 0.02
				want_y = -0.36
			"sad":
				want_rot.x = 0.16
			"angry":
				want_rot.x = 0.08
				want_rot.z = sin(t * 18.0) * 0.06
			"happy":
				want_y = absf(sin(t * 6.0)) * 0.18
			"talk":
				want_rot.x = 0.06 + sin(t * 7.0) * 0.04
			"walk":
				want_rot.z = sin(t * 8.0) * 0.08
				want_y = absf(sin(t * 8.0)) * 0.06
			"point":
				want_rot.x = 0.12
			"turn_away":
				want_rot.y = PI
			"give":
				want_rot.x = 0.2
			_:
				want_rot.x = sin(t * 1.5) * 0.02
		rotation.x = lerpf(rotation.x, want_rot.x, minf(1.0, delta * 8.0))
		rotation.z = lerpf(rotation.z, want_rot.z, minf(1.0, delta * 8.0))
		if anim == "turn_away":
			rotation.y = lerp_angle(rotation.y, base_yaw + PI, minf(1.0, delta * 5.0))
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
var cast := {}
var voice_player: AudioStreamPlayer
var step_tween: Tween
var top_bar: ColorRect
var bottom_bar: ColorRect
var sub_label: Label
var progress: Kit.XpProgress
var shot_label: Label
var skip_btn: Button
var shot_index := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voice_player = AudioStreamPlayer.new()
	voice_player.finished.connect(Sound.duck_music.bind(false))
	add_child(voice_player)
	theme = Kit.theme()
	var player := Kit.window(Kit.T("media_title"), {
		"silver": true, "icon": "media", "pad": 0, "closable": false, "draggable": false,
	})
	add_child(player)
	player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Keep the live village visible through the player, with the original camera framing.
	player.frame.set_props(Kit.box_props({"top": Color.TRANSPARENT, "border": Color("#6688B5"), "border_w": 3}))
	player.content.add_theme_constant_override("separation", 0)
	top_bar = ColorRect.new()
	top_bar.color = Color.BLACK
	top_bar.custom_minimum_size.y = 24
	player.content.add_child(top_bar)
	var picture := Kit.spacer()
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	player.content.add_child(picture)

	bottom_bar = ColorRect.new()
	bottom_bar.color = Color.BLACK
	bottom_bar.custom_minimum_size.y = 68
	player.content.add_child(bottom_bar)
	sub_label = Kit.label("", 22, Color.WHITE)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom_bar.add_child(sub_label)
	sub_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sub_label.offset_left = 28
	sub_label.offset_right = -28
	sub_label.minimum_size_changed.connect(func():
		bottom_bar.custom_minimum_size.y = maxf(68, sub_label.get_minimum_size().y + 12)
	)

	var controls := Kit.box({"top": Color("#F4F9FF"), "bottom": Color("#ACC3DF"), "top_line": 1})
	controls.custom_minimum_size.y = 52
	player.content.add_child(controls)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	controls.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	row.add_child(Kit.icon("play", 24))
	shot_label = Kit.label("", 15, Kit.C_LINK, true)
	row.add_child(shot_label)
	progress = Kit.progress_blocks({"palette": "blue", "blocks": 60, "block_w": 6, "block_h": 12})
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.resized.connect(func():
		progress.block_w = (progress.size.x + progress.gap) / progress.blocks - progress.gap
		progress.queue_redraw()
	)
	row.add_child(progress)
	skip_btn = Kit.button(Kit.T("media_skip") + "  (Esc)", {"min_size": Vector2(136, 32), "font_size": 14})
	skip_btn.pressed.connect(_skip)
	row.add_child(skip_btn)

func play(list: Array, camera: Camera3D, world_node: Node3D, npc_list: Array) -> void:
	if playing:
		await finished
		return
	cam = camera
	world = world_node
	npcs = npc_list
	steps = list
	playing = true
	skipped = false
	visible = true
	sub_label.text = ""
	Sound.play_sfx("crowd_murmur", -16.0)
	_stage_cast()
	if cam != null:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.near = 0.1
		cam.far = 120.0
	for i in steps.size():
		var s = steps[i]
		shot_index = i
		if skipped:
			break
		if s is Dictionary:
			await _play_step(s)
			if not is_inside_tree():
				return
	_cleanup()
	finished.emit()

func _marker_pos(marker_name: String) -> Vector3:
	if world == null or marker_name == "":
		return Vector3.ZERO
	var m := world.get_node_or_null(marker_name) as Node3D
	return m.global_position if m != null else Vector3.ZERO

func _stage_cast() -> void:
	cast.clear()
	var anchor_who := ""
	var anchor_pos := Vector3.ZERO
	for s in steps:
		if not (s is Dictionary):
			continue
		var w := str(s.get("who", ""))
		if w == "" or w == "hero":
			continue
		for n in npcs:
			if n is Dictionary and str(n.get("model", "")) == w:
				anchor_who = w
				anchor_pos = _marker_pos(str(n.get("spot", "")))
				break
		if anchor_who != "":
			break
	var others: Array = []
	for s in steps:
		if not (s is Dictionary):
			continue
		var w := str(s.get("who", ""))
		if w == "" or w == "hero" or others.has(w) or w == anchor_who:
			continue
		others.append(w)
	if anchor_who != "":
		cast[anchor_who] = {"pos": anchor_pos, "yaw": 0.0}
		for i in others.size():
			var w: String = others[i]
			var p := anchor_pos + Vector3(-1.6 - i * 1.3, 0.0, 0.15 + i * 0.1)
			cast[w] = {"pos": p, "yaw": atan2(anchor_pos.x - p.x, anchor_pos.z - p.z)}
		if others.size() > 0:
			var first: Vector3 = cast[others[0]].pos
			cast[anchor_who].yaw = atan2(first.x - anchor_pos.x, first.z - anchor_pos.z)
		var hp := anchor_pos + Vector3(1.5, 0.0, 1.6)
		cast["hero"] = {"pos": hp, "yaw": 0.0}
	else:
		# No NPC marker matched: stand each figure in front of its camera marker.
		for s in steps:
			if not (s is Dictionary):
				continue
			var w := str(s.get("who", ""))
			if w == "" or cast.has(w):
				continue
			var m := world.get_node_or_null(str(s.get("cam", ""))) as Node3D if world != null else null
			var p := Vector3.ZERO
			if m != null:
				var fwd := -m.global_transform.basis.z
				fwd.y = 0.0
				fwd = fwd.normalized()
				p = m.global_position + fwd * 2.2
				p.y = 0.0
			cast[w] = {"pos": p, "yaw": 0.0}

func _other_of(who: String) -> String:
	for k in cast:
		if k != who and k != "hero":
			return k
	if cast.has("hero") and who != "hero":
		return "hero"
	return ""

func _play_step(s: Dictionary) -> void:
	var who := str(s.get("who", ""))
	var cam_name := str(s.get("cam", ""))
	var anim := str(s.get("anim", ""))
	var sec := float(s.get("sec", 3.0))
	var voice := str(s.get("voice", ""))
	var text := _pick(s.get("text", ""))
	if who == "":
		who = _other_of("")
	var speaker: Dictionary = cast.get(who, {"pos": Vector3.ZERO, "yaw": 0.0})
	var sp: Vector3 = speaker.pos
	var medium := cam_name == "cam_1" or cam_name == "cam_3"
	var other_who := _other_of(who)
	var other: Dictionary = cast.get(other_who, {})
	var op: Vector3 = other.get("pos", sp + Vector3(1.6, 0, 0))

	# Hide all figures, then show the speaker (and the listener in a medium shot).
	for key in figures:
		figures[key].visible = false
	var fig := _get_figure(who)
	fig.visible = true
	fig.global_position = sp
	fig.global_rotation = Vector3(0, float(speaker.yaw), 0)
	fig.base_y = sp.y
	var use_anim := anim
	if use_anim == "" or not KNOWN_ANIMS.has(use_anim):
		_missing("anim", anim if anim != "" else who)
		use_anim = "idle"
	fig.play(use_anim)
	if medium and other_who != "" and other_who != who:
		var ofig := _get_figure(other_who)
		ofig.visible = true
		ofig.global_position = op
		ofig.global_rotation = Vector3(0, float(other.yaw), 0)
		ofig.base_y = op.y
		ofig.play("idle")

	# Camera framing.
	var cam_start := Vector3.ZERO
	var cam_end := Vector3.ZERO
	var look := Vector3.ZERO
	var fov := 34.0
	if medium:
		var mid := (sp + op) * 0.5
		var pair := op - sp
		pair.y = 0.0
		if pair.length() < 0.1:
			pair = Vector3(1, 0, 0)
		var side := Vector3(-pair.z, 0, pair.x).normalized()
		if side.z < 0.0:
			side = -side
		cam_start = mid + side * 3.4 + Vector3(0, 1.45, 0)
		cam_end = cam_start - side * 0.45
		look = mid + Vector3(0, 1.0, 0)
		fov = 34.0
	else:
		var toward := op - sp
		toward.y = 0.0
		if toward.length() < 0.1:
			toward = Vector3(0, 0, 1)
		toward = toward.normalized()
		var side2 := Vector3(-toward.z, 0, toward.x).normalized()
		if side2.z < 0.0:
			side2 = -side2
		cam_start = sp + side2 * 1.55 + toward * 0.55 + Vector3(0, 1.42, 0)
		cam_end = cam_start - side2 * 0.25 - toward * 0.15
		look = sp + Vector3(0, 1.38, 0)
		fov = 30.0
	if cam != null:
		cam.position = cam_start
		if cam.position.distance_to(look) > 0.05:
			cam.look_at(look, Vector3.UP)
		cam.fov = fov

	var stream := _load_voice(voice)
	wait_time = sec
	if stream != null:
		wait_time = maxf(sec, stream.get_length() + VOICE_PADDING)
	wait_done = 0.0
	shot_label.text = "%d / %d" % [shot_index + 1, steps.size()]
	progress.set_value(shot_index, steps.size())
	sub_label.text = text
	sub_label.visible = text != ""
	if cam != null:
		if step_tween != null and step_tween.is_valid():
			step_tween.kill()
		step_tween = create_tween()
		step_tween.tween_property(cam, "position", cam_end, maxf(wait_time, 0.1)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if stream != null:
		voice_player.stream = stream
		voice_player.play()
		Sound.duck_music(voice_player.playing)
	# The audio clock can lag behind the frame timer. Only Esc may cut a line short.
	while not skipped and (wait_done < wait_time or voice_player.playing):
		await get_tree().process_frame
		if not is_inside_tree():
			return
		wait_done += get_process_delta_time()
		progress.set_value(shot_index + minf(wait_done / maxf(wait_time, 0.001), 1.0), steps.size())
	_stop_step()

func _stop_step() -> void:
	if voice_player.stream != null:
		voice_player.stop()
		voice_player.stream = null
		Sound.duck_music(false)
	if step_tween != null and step_tween.is_valid():
		step_tween.kill()

func _cleanup() -> void:
	playing = false
	visible = false
	for key in figures:
		if is_instance_valid(figures[key]):
			figures[key].queue_free()
	figures.clear()
	cast.clear()
	sub_label.text = ""
	if is_instance_valid(cam):
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL

func _exit_tree() -> void:
	if playing:
		skipped = true
		_stop_step()
		_cleanup()

func _skip() -> void:
	skipped = true

func _input(event: InputEvent) -> void:
	if not playing:
		return
	if event.is_action_pressed("ui_cancel"):
		_skip()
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

func _load_voice(voice: String) -> AudioStream:
	if voice == "":
		return null
	# Only subtitles fall back to English.
	var path := VOICE_DIR + voice + "_" + Game.lang + ".wav"
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is AudioStream:
			return res
	if FileAccess.file_exists(path):
		return AudioStreamWAV.load_from_file(path)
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
